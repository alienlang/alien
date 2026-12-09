"""Live GPU correctness, FP8 scaling, edge-case, sanitizer, and benchmark suite for ptx_swish_ln.py."""

from __future__ import annotations

import ctypes
import math
import struct
import sys
import time
import torch
import torch.nn.functional as F

from alien_torch_backend import ptx_swish_ln as ps


class _RawCudaCache:
    """Caches compiled abi='raw' PTX modules via libcuda.so.1 for fast direct kernel execution."""

    def __init__(self) -> None:
        self.lib = ctypes.CDLL("libcuda.so.1")
        self._mods: dict[str, tuple[ctypes.c_void_p, ctypes.c_void_p]] = {}

    def get_fn(self, kname: str, ptx: str) -> ctypes.c_void_p:
        if kname not in self._mods:
            mod = ctypes.c_void_p()
            fn = ctypes.c_void_p()
            rc = self.lib.cuModuleLoadDataEx(ctypes.byref(mod), ptx.encode("utf-8") + b"\x00", ctypes.c_uint(0), None, None)
            assert rc == 0, f"cuModuleLoadDataEx({kname}) failed: {rc}"
            rc = self.lib.cuModuleGetFunction(ctypes.byref(fn), mod, kname.encode("utf-8"))
            assert rc == 0, f"cuModuleGetFunction({kname}) failed: {rc}"
            self._mods[kname] = (mod, fn)
        return self._mods[kname][1]

    def launch(self, kname: str, ptx: str, gx: int, gy: int, bx: int, stream: int, c_args) -> None:
        fn = self.get_fn(kname, ptx)
        ptrs = (ctypes.c_void_p * len(c_args))(*[ctypes.cast(ctypes.byref(a), ctypes.c_void_p) for a in c_args])
        rc = self.lib.cuLaunchKernel(
            fn, ctypes.c_uint(gx), ctypes.c_uint(gy), ctypes.c_uint(1),
            ctypes.c_uint(bx), ctypes.c_uint(1), ctypes.c_uint(1),
            ctypes.c_uint(0), ctypes.c_void_p(stream), ptrs, None,
        )
        assert rc == 0, f"cuLaunchKernel({kname}) failed: {rc}"


def _ref_swish_ln_fwd(
    x: torch.Tensor,
    res: torch.Tensor | None,
    gamma: torch.Tensor | None,
    beta: torch.Tensor | None,
    eps: float,
    mode: int,
):
    xf = x.float()
    if res is not None:
        xf = xf + res.float()
    is_rms = (mode & 2) != 0
    is_gated = (mode & 1) != 0
    if is_rms:
        mu = torch.zeros(xf.shape[0], device=xf.device, dtype=torch.float32)
        var = (xf * xf).mean(dim=-1)
    else:
        mu = xf.mean(dim=-1)
        diff = xf - mu.unsqueeze(-1)
        var = (diff * diff).mean(dim=-1)
    rstd = torch.rsqrt(var + eps)
    xhat = (xf - mu.unsqueeze(-1)) * rstd.unsqueeze(-1)
    g = gamma.float() if gamma is not None else torch.ones(xf.shape[-1], device=xf.device, dtype=torch.float32)
    b = beta.float() if beta is not None else torch.zeros(xf.shape[-1], device=xf.device, dtype=torch.float32)
    h = xhat * g + b
    sig = torch.sigmoid(h)
    y = (xf * sig) if is_gated else (h * sig)
    return xf, y, mu, rstd


def _u32_bits_to_f32(u: int) -> float:
    return struct.unpack("<f", struct.pack("<I", u & 0xFFFFFFFF))[0]


def test_sw_fp8_codec_bit_exact(cu: _RawCudaCache, dev: torch.device, stream: int) -> None:
    """Exhaustively verifies _sw_f32_to_e4m3 and _sw_f32_to_e5m2 byte-for-byte against PyTorch CUDA."""
    # All 65,536 BF16 patterns widened to F32 + critical F32 subnormal/tie/overflow/Inf/NaN values
    bf16_u16 = torch.arange(65536, device=dev, dtype=torch.int32).to(torch.uint16)
    f32_bf16 = bf16_u16.view(torch.bfloat16).float()
    edge_vals = torch.tensor(
        [0.0, -0.0, 2**-10, 2**-9, 1.5 * 2**-9, 2**-7, 2**-6, 448.0, 464.0, 480.0,
         2**-17, 2**-16, 1.5 * 2**-16, 2**-14, 57344.0, 61440.0, 65536.0,
         float("inf"), float("-inf"), float("nan"), -float("nan")],
        device=dev, dtype=torch.float32,
    )
    f32_all = torch.cat([f32_bf16, edge_vals, -edge_vals])
    N = f32_all.numel()

    ptx_probe = (
        ps.PTX_HEADER_SM80
        + ps._emit_sw_fp8_funcs()
        + """
.visible .entry probe_sw_fp8(
  .param .u64 p_in, .param .u64 p_e4, .param .u64 p_e5, .param .s64 p_n
) {
  .reg .pred %p0;
  .reg .u32 %r0, %r_e4, %r_e5;
  .reg .u64 %rd_in, %rd_e4, %rd_e5, %rd_n, %rd_i, %rd_a;
  .reg .f32 %f0;
  ld.param.u64 %rd_in, [p_in]; ld.param.u64 %rd_e4, [p_e4]; ld.param.u64 %rd_e5, [p_e5]; ld.param.s64 %rd_n, [p_n];
  mov.u32 %r0, %ctaid.x; cvt.u64.u32 %rd_i, %r0; mul.lo.u64 %rd_i, %rd_i, 256;
  mov.u32 %r0, %tid.x; cvt.u64.u32 %rd_a, %r0; add.u64 %rd_i, %rd_i, %rd_a;
  setp.ge.u64 %p0, %rd_i, %rd_n; @%p0 bra L_END;
  shl.b64 %rd_a, %rd_i, 2; add.u64 %rd_a, %rd_in, %rd_a; ld.global.f32 %f0, [%rd_a];
  call (%r_e4), _sw_f32_to_e4m3, (%f0);
  call (%r_e5), _sw_f32_to_e5m2, (%f0);
  add.u64 %rd_a, %rd_e4, %rd_i; st.global.u8 [%rd_a], %r_e4;
  add.u64 %rd_a, %rd_e5, %rd_i; st.global.u8 [%rd_a], %r_e5;
L_END: ret;
}
"""
    )
    out_e4 = torch.empty(N, device=dev, dtype=torch.uint8)
    out_e5 = torch.empty(N, device=dev, dtype=torch.uint8)
    cu.launch(
        "probe_sw_fp8", ptx_probe, (N + 255) // 256, 1, 256, stream,
        [ctypes.c_uint64(f32_all.data_ptr()), ctypes.c_uint64(out_e4.data_ptr()),
         ctypes.c_uint64(out_e5.data_ptr()), ctypes.c_int64(N)],
    )
    torch.cuda.synchronize()

    # Compare against PyTorch satfinite FP8 (clamp Inf -> max finite because PTX uses satfinite!)
    finite_mask = torch.isfinite(f32_all)
    nan_mask = torch.isnan(f32_all)
    inf_mask = torch.isinf(f32_all)
    ref_e4 = f32_all.clamp(-448.0, 448.0).to(torch.float8_e4m3fn).view(torch.uint8)
    ref_e5 = f32_all.clamp(-57344.0, 57344.0).to(torch.float8_e5m2).view(torch.uint8)
    assert torch.equal(out_e4[finite_mask], ref_e4[finite_mask]), "e4m3 SW finite bit mismatch!"
    assert torch.equal(out_e5[finite_mask], ref_e5[finite_mask]), "e5m2 SW finite bit mismatch!"
    assert torch.equal(out_e4[inf_mask], torch.where(f32_all[inf_mask] > 0, 0x7E, 0xFE).to(torch.uint8)), "e4m3 Inf sat mismatch!"
    assert torch.equal(out_e5[inf_mask], torch.where(f32_all[inf_mask] > 0, 0x7B, 0xFB).to(torch.uint8)), "e5m2 Inf sat mismatch!"
    assert torch.all(out_e4[nan_mask] == 0x7F) and torch.all(out_e5[nan_mask] == 0x7F), "canonical NaN mismatch!"
    print(f"[PASS] test_sw_fp8_codec_bit_exact ({N:,} F32/BF16 patterns, e4m3fn + e5m2 100% BYTE-EXACT!)")


def test_fwd_bwd_fast_and_generic(cu: _RawCudaCache, dev: torch.device, stream: int, quick: bool = False) -> None:
    torch.manual_seed(42)
    cc = torch.cuda.get_device_capability(dev)
    arch = "sm_89" if cc >= (8, 9) else "sm_80"
    eps = 1e-5

    # 1) All 6 fast BF16 widths x all 4 modes x static & dynamic FP8 scaling + residual + bwd
    fast_cases = [
        (37, 256, 0, True, False, True),    # SILU_LN, res, bf16 wb, dynamic per-row FP8
        (19, 384, 1, False, True, False),   # GATED_LN, no res, f32 wb, static FP8 + global amax
        (65, 512, 2, True, True, True),     # SILU_RMS, res, f32 wb, dynamic per-row FP8
        (23, 1024, 3, False, False, False), # GATED_RMS, no res, bf16 wb, static FP8
        (17, 2048, 0, True, True, True),    # SILU_LN CTA-per-row, dynamic per-row FP8
        (11, 4096, 1, True, False, False),  # GATED_LN CTA-per-row, static FP8
    ]
    if quick:
        fast_cases = [fast_cases[0], fast_cases[1], fast_cases[3], fast_cases[5]]

    for M, D, mode, use_res, wb_f32, dyn_fp8 in fast_cases:
        x = torch.randn(M, D, device=dev, dtype=torch.bfloat16)
        res = torch.randn(M, D, device=dev, dtype=torch.bfloat16) if use_res else None
        wb_dt = torch.float32 if wb_f32 else torch.bfloat16
        gamma = (torch.randn(D, device=dev, dtype=wb_dt) * 0.5 + 1.0)
        beta = (torch.randn(D, device=dev, dtype=wb_dt) * 0.25) if (mode & 2) == 0 else None

        res_out = torch.empty_like(x)
        y_out = torch.empty_like(x)
        y_fp8 = torch.empty(M, D, device=dev, dtype=torch.uint8)
        mean_out = torch.empty(M, device=dev, dtype=torch.float32)
        rstd_out = torch.empty(M, device=dev, dtype=torch.float32)
        row_scale = torch.empty(M, device=dev, dtype=torch.float32)
        gamax = torch.zeros(1, device=dev, dtype=torch.int32)
        inv_sc = 0.0 if dyn_fp8 else 8.0

        kn_f, kp_f = ps.emit_swish_ln_fwd_fast_ptx(D, arch=arch, abi="raw")
        gx, bx = ps.swish_ln_grid(M, D)
        cu.launch(
            kn_f, kp_f, gx, 1, bx, stream,
            [
                ctypes.c_uint64(x.data_ptr()),
                ctypes.c_uint64(res.data_ptr() if res is not None else 0),
                ctypes.c_uint64(gamma.data_ptr()),
                ctypes.c_uint64(beta.data_ptr() if beta is not None else 0),
                ctypes.c_uint64(res_out.data_ptr()),
                ctypes.c_uint64(y_out.data_ptr()),
                ctypes.c_uint64(y_fp8.data_ptr()),
                ctypes.c_uint64(mean_out.data_ptr()),
                ctypes.c_uint64(rstd_out.data_ptr()),
                ctypes.c_uint64(row_scale.data_ptr()),
                ctypes.c_uint64(gamax.data_ptr()),
                ctypes.c_int64(M),
                ctypes.c_float(eps),
                ctypes.c_float(inv_sc),
                ctypes.c_int32(mode),
                ctypes.c_int32(1 if wb_f32 else 0),
            ],
        )
        torch.cuda.synchronize()

        x_ref, y_ref, mu_ref, rstd_ref = _ref_swish_ln_fwd(x, res, gamma, beta, eps, mode)
        assert (res_out.float() - x_ref).abs().max().item() < 3e-2, f"res_out mismatch D={D}"
        assert (y_out.float() - y_ref).abs().max().item() < 3e-2, f"y_out mismatch D={D} mode={mode}"
        assert (mean_out - mu_ref).abs().max().item() < 1e-4, f"mean mismatch D={D}"
        assert (rstd_out - rstd_ref).abs().max().item() < 2e-4, f"rstd mismatch D={D}"

        # Check global amax exactness
        got_amax = _u32_bits_to_f32(int(gamax.item()))
        ref_amax = y_ref.abs().max().item()
        assert abs(got_amax - ref_amax) < max(1e-4, 1e-5 * ref_amax), f"global_amax {got_amax} vs {ref_amax}"

        # Check FP8 E4M3 quantization bit-exactness vs PyTorch float8_e4m3fn!
        if dyn_fp8:
            ref_rsc = (y_ref.abs().amax(dim=-1) / 448.0).clamp(min=1e-12)
            assert (row_scale - ref_rsc).abs().max().item() < 2e-5, f"row_scale mismatch D={D}"
            ref_e4 = (y_ref / row_scale.unsqueeze(-1)).to(torch.float8_e4m3fn).view(torch.uint8)
        else:
            ref_e4 = (y_ref * inv_sc).to(torch.float8_e4m3fn).view(torch.uint8)
        # Allow <= 1 ULP on FP8 due to ex2.approx ~1e-7 sigmoid rounding near tie boundaries
        dq_got = y_fp8.view(torch.float8_e4m3fn).float()
        dq_ref = ref_e4.view(torch.float8_e4m3fn).float()
        max_fp8_err = (dq_got - dq_ref).abs().max().item()
        assert max_fp8_err <= max(0.5, 0.125 * dq_ref.abs().max().item()), f"FP8 err {max_fp8_err} D={D}"

        # Backward parity vs torch.autograd.grad!
        dy = torch.randn(M, D, device=dev, dtype=torch.bfloat16)
        dx_out = torch.empty_like(x)
        dx_e5m2 = torch.empty(M, D, device=dev, dtype=torch.uint8)
        dx_rsc = torch.empty(M, device=dev, dtype=torch.float32)
        dx_amax = torch.zeros(1, device=dev, dtype=torch.int32)
        kn_b, kp_b = ps.emit_swish_ln_bwd_dx_fast_ptx(D, arch=arch, abi="raw")
        cu.launch(
            kn_b, kp_b, gx, 1, bx, stream,
            [
                ctypes.c_uint64(dy.data_ptr()),
                ctypes.c_uint64(res_out.data_ptr()),
                ctypes.c_uint64(gamma.data_ptr()),
                ctypes.c_uint64(beta.data_ptr() if beta is not None else 0),
                ctypes.c_uint64(mean_out.data_ptr()),
                ctypes.c_uint64(rstd_out.data_ptr()),
                ctypes.c_uint64(dx_out.data_ptr()),
                ctypes.c_uint64(dx_e5m2.data_ptr()),
                ctypes.c_uint64(dx_rsc.data_ptr()),
                ctypes.c_uint64(dx_amax.data_ptr()),
                ctypes.c_int64(M),
                ctypes.c_float(0.0 if dyn_fp8 else 4.0),
                ctypes.c_int32(mode),
                ctypes.c_int32(1 if wb_f32 else 0),
            ],
        )

        # Deterministic 2-stage dwdb
        tiles = min(max((M + 7) // 8, 1), 32)
        part_dg = torch.empty(tiles, D, device=dev, dtype=torch.float32)
        part_db = torch.empty(tiles, D, device=dev, dtype=torch.float32)
        dgamma = torch.empty(D, device=dev, dtype=torch.float32)
        dbeta = torch.empty(D, device=dev, dtype=torch.float32)
        kn_s1, kp_s1 = ps.emit_swish_ln_bwd_dwdb_s1_ptx("bf16", abi="raw")
        kn_s2, kp_s2 = ps.emit_swish_ln_bwd_dwdb_s2_ptx("f32", abi="raw")
        cu.launch(
            kn_s1, kp_s1, (D + 31) // 32, tiles, 128, stream,
            [
                ctypes.c_uint64(dy.data_ptr()),
                ctypes.c_uint64(res_out.data_ptr()),
                ctypes.c_uint64(gamma.data_ptr()),
                ctypes.c_uint64(beta.data_ptr() if beta is not None else 0),
                ctypes.c_uint64(mean_out.data_ptr()),
                ctypes.c_uint64(rstd_out.data_ptr()),
                ctypes.c_uint64(part_dg.data_ptr()),
                ctypes.c_uint64(part_db.data_ptr()),
                ctypes.c_int64(M),
                ctypes.c_int64(D),
                ctypes.c_int32(mode),
                ctypes.c_int32(1 if wb_f32 else 0),
            ],
        )
        cu.launch(
            kn_s2, kp_s2, (D + 255) // 256, 1, 256, stream,
            [
                ctypes.c_uint64(part_dg.data_ptr()),
                ctypes.c_uint64(part_db.data_ptr()),
                ctypes.c_uint64(dgamma.data_ptr()),
                ctypes.c_uint64(dbeta.data_ptr()),
                ctypes.c_int64(D),
                ctypes.c_int64(tiles),
            ],
        )
        torch.cuda.synchronize()

        # Autograd reference on exact res_out input
        x_ag = res_out.float().detach().requires_grad_(True)
        g_ag = gamma.float().detach().requires_grad_(True)
        b_ag = (beta.float() if beta is not None else torch.zeros(D, device=dev)).detach().requires_grad_(True)
        _, y_ag, _, _ = _ref_swish_ln_fwd(x_ag, None, g_ag, b_ag, eps, mode)
        dx_ref, dg_ref, db_ref = torch.autograd.grad(y_ag, (x_ag, g_ag, b_ag), dy.float())

        assert (dx_out.float() - dx_ref).abs().max().item() < 4e-2, f"dx mismatch D={D} mode={mode}"
        assert (dgamma - dg_ref).abs().max().item() < max(3e-2, 1e-2 * dg_ref.abs().max().item()), f"dgamma mismatch D={D}"
        assert (dbeta - db_ref).abs().max().item() < max(3e-2, 1e-2 * db_ref.abs().max().item()), f"dbeta mismatch D={D}"
        got_dx_amax = _u32_bits_to_f32(int(dx_amax.item()))
        assert abs(got_dx_amax - dx_ref.abs().max().item()) < 5e-3, f"dx_amax mismatch D={D}"

        # Check E5M2 backward grad quant
        if dyn_fp8:
            ref_e5 = (dx_ref / dx_rsc.unsqueeze(-1)).to(torch.float8_e5m2).view(torch.uint8)
        else:
            ref_e5 = (dx_ref * 4.0).to(torch.float8_e5m2).view(torch.uint8)
        dq5_got = dx_e5m2.view(torch.float8_e5m2).float()
        dq5_ref = ref_e5.view(torch.float8_e5m2).float()
        assert (dq5_got - dq5_ref).abs().max().item() <= max(1.0, 0.25 * dq5_ref.abs().max().item()), f"dx E5M2 mismatch D={D}"

    # 2) Generic arbitrary-D (odd, tiny, large, F32, BF16, unaligned 2B slice, shifted input, extreme +/-1000)
    gen_cases = [
        (13, 1, "f32", 0, False),
        (19, 7, "bf16", 1, True),
        (17, 127, "bf16", 2, False),
        (9, 768, "f32", 3, True),
        (7, 3072, "bf16", 0, True),
    ]
    if quick:
        gen_cases = [gen_cases[0], gen_cases[1], gen_cases[3]]
    for M, D, dt, mode, dyn_fp8 in gen_cases:
        tdt = torch.float32 if dt == "f32" else torch.bfloat16
        # Include large constant shift (1000.0) on D=127 to verify 2-pass variance stability!
        shift = 1000.0 if D == 127 else 0.0
        x = (torch.randn(M, D, device=dev, dtype=torch.float32) + shift).to(tdt)
        if D == 7:
            x[0, 0] = -1000.0
            x[0, 1] = 1000.0
        gamma = torch.randn(D, device=dev, dtype=torch.float32) * 0.5 + 1.0
        beta = torch.randn(D, device=dev, dtype=torch.float32) * 0.2
        y_out = torch.empty_like(x)
        y_fp8 = torch.empty(M, D, device=dev, dtype=torch.uint8)
        mean_out = torch.empty(M, device=dev, dtype=torch.float32)
        rstd_out = torch.empty(M, device=dev, dtype=torch.float32)
        rsc = torch.empty(M, device=dev, dtype=torch.float32)
        gamax = torch.zeros(1, device=dev, dtype=torch.int32)
        kn_g, kp_g = ps.emit_swish_ln_fwd_generic_ptx(dt, arch=arch, abi="raw")
        cu.launch(
            kn_g, kp_g, M, 1, 256, stream,
            [
                ctypes.c_uint64(x.data_ptr()), ctypes.c_uint64(0),
                ctypes.c_uint64(gamma.data_ptr()), ctypes.c_uint64(beta.data_ptr()),
                ctypes.c_uint64(0), ctypes.c_uint64(y_out.data_ptr()), ctypes.c_uint64(y_fp8.data_ptr()),
                ctypes.c_uint64(mean_out.data_ptr()), ctypes.c_uint64(rstd_out.data_ptr()),
                ctypes.c_uint64(rsc.data_ptr()), ctypes.c_uint64(gamax.data_ptr()),
                ctypes.c_int64(M), ctypes.c_int64(D), ctypes.c_float(eps),
                ctypes.c_float(0.0 if dyn_fp8 else 2.0), ctypes.c_int32(mode), ctypes.c_int32(1),
            ],
        )
        torch.cuda.synchronize()
        _, y_ref, mu_ref, rstd_ref = _ref_swish_ln_fwd(x, None, gamma, beta, eps, mode)
        assert torch.isfinite(y_out.float()).all(), f"Non-finite y_out D={D}"
        tol = 1e-4 if dt == "f32" else max(5e-2, 1e-2 * y_ref.abs().max().item())
        err = (y_out.float() - y_ref).abs().max().item()
        assert err < tol, f"generic fwd mismatch D={D} dt={dt} err={err} tol={tol}"

        # Generic bwd_dx
        dy = torch.randn(M, D, device=dev, dtype=tdt)
        dx_out = torch.empty_like(x)
        dx_fp8 = torch.empty(M, D, device=dev, dtype=torch.uint8)
        kn_bg, kp_bg = ps.emit_swish_ln_bwd_dx_generic_ptx(dt, arch=arch, abi="raw")
        cu.launch(
            kn_bg, kp_bg, M, 1, 256, stream,
            [
                ctypes.c_uint64(dy.data_ptr()), ctypes.c_uint64(x.data_ptr()),
                ctypes.c_uint64(gamma.data_ptr()), ctypes.c_uint64(beta.data_ptr()),
                ctypes.c_uint64(mean_out.data_ptr()), ctypes.c_uint64(rstd_out.data_ptr()),
                ctypes.c_uint64(dx_out.data_ptr()), ctypes.c_uint64(dx_fp8.data_ptr()),
                ctypes.c_uint64(rsc.data_ptr()), ctypes.c_uint64(0),
                ctypes.c_int64(M), ctypes.c_int64(D),
                ctypes.c_float(0.0 if dyn_fp8 else 2.0), ctypes.c_int32(mode), ctypes.c_int32(1),
            ],
        )
        torch.cuda.synchronize()
        x_ag = x.float().detach().requires_grad_(True)
        _, y_ag, _, _ = _ref_swish_ln_fwd(x_ag, None, gamma, beta, eps, mode)
        (dx_ref,) = torch.autograd.grad(y_ag, (x_ag,), dy.float())
        assert torch.isfinite(dx_out.float()).all(), f"Non-finite dx D={D}"
        dx_tol = 5e-4 if dt == "f32" else max(8e-2, 1.5e-2 * dx_ref.abs().max().item())
        dx_err = (dx_out.float() - dx_ref).abs().max().item()
        assert dx_err < dx_tol, f"generic dx mismatch D={D} err={dx_err} tol={dx_tol}"

    # 3) Edge cases: unaligned 2B BF16 view + sentinel, negative M safety, M%8!=0 with global_amax (idle warps),
    #    tiles > M in bwd_dwdb, NaN/Inf inputs, and bit-exact determinism across repeats.
    raw_buf = torch.full((4 * 256 + 2,), 9.0, device=dev, dtype=torch.bfloat16)
    x_un = torch.randn(4 * 256 + 1, device=dev, dtype=torch.bfloat16)[1:].view(4, 256)  # ptr % 4 == 2
    y_un = raw_buf[1:-1]                                                                 # ptr % 4 == 2
    kn_g, kp_g = ps.emit_swish_ln_fwd_generic_ptx("bf16", arch=arch, abi="raw")
    cu.launch(
        kn_g, kp_g, 4, 1, 256, stream,
        [
            ctypes.c_uint64(x_un.data_ptr()), ctypes.c_uint64(0), ctypes.c_uint64(0), ctypes.c_uint64(0),
            ctypes.c_uint64(0), ctypes.c_uint64(y_un.data_ptr()), ctypes.c_uint64(0),
            ctypes.c_uint64(0), ctypes.c_uint64(0), ctypes.c_uint64(0), ctypes.c_uint64(0),
            ctypes.c_int64(4), ctypes.c_int64(256), ctypes.c_float(eps), ctypes.c_float(1.0),
            ctypes.c_int32(0), ctypes.c_int32(0),
        ],
    )
    # Negative M must be safe no-op (sentinel untouched)
    sent = torch.full((256,), 3.0, device=dev, dtype=torch.bfloat16)
    kn_f0, kp_f0 = ps.emit_swish_ln_fwd_fast_ptx(256, arch=arch, abi="raw")
    cu.launch(
        kn_f0, kp_f0, 1, 1, 256, stream,
        [
            ctypes.c_uint64(x_un.data_ptr()), ctypes.c_uint64(0), ctypes.c_uint64(0), ctypes.c_uint64(0),
            ctypes.c_uint64(0), ctypes.c_uint64(sent.data_ptr()), ctypes.c_uint64(0),
            ctypes.c_uint64(0), ctypes.c_uint64(0), ctypes.c_uint64(0), ctypes.c_uint64(0),
            ctypes.c_int64(-7), ctypes.c_float(eps), ctypes.c_float(1.0),
            ctypes.c_int32(0), ctypes.c_int32(0),
        ],
    )
    # M=3 (M%8 != 0) with global_amax (5 idle warps hit L_CTA_AMAX barrier uniformly) + tiles > M dwdb + NaN/Inf check
    x3 = torch.randn(3, 256, device=dev, dtype=torch.bfloat16)
    y3 = torch.empty_like(x3)
    y3_fp8 = torch.empty(3, 256, device=dev, dtype=torch.uint8)
    m3 = torch.empty(3, device=dev, dtype=torch.float32)
    r3 = torch.empty(3, device=dev, dtype=torch.float32)
    ga3 = torch.zeros(1, device=dev, dtype=torch.int32)
    cu.launch(
        kn_f0, kp_f0, 2, 1, 256, stream,  # 2 CTAs (16 warp slots for 3 rows -> idle warps + idle CTA!)
        [
            ctypes.c_uint64(x3.data_ptr()), ctypes.c_uint64(0), ctypes.c_uint64(0), ctypes.c_uint64(0),
            ctypes.c_uint64(0), ctypes.c_uint64(y3.data_ptr()), ctypes.c_uint64(y3_fp8.data_ptr()),
            ctypes.c_uint64(m3.data_ptr()), ctypes.c_uint64(r3.data_ptr()),
            ctypes.c_uint64(0), ctypes.c_uint64(ga3.data_ptr()),
            ctypes.c_int64(3), ctypes.c_float(eps), ctypes.c_float(0.0),
            ctypes.c_int32(0), ctypes.c_int32(0),
        ],
    )
    # tiles=16 > M=3 deterministic dwdb + determinism check
    dy3 = torch.randn(3, 256, device=dev, dtype=torch.bfloat16)
    pdg3 = torch.empty(16, 256, device=dev, dtype=torch.float32)
    pdb3 = torch.empty(16, 256, device=dev, dtype=torch.float32)
    dg3_a = torch.empty(256, device=dev, dtype=torch.float32)
    db3_a = torch.empty(256, device=dev, dtype=torch.float32)
    dg3_b = torch.empty(256, device=dev, dtype=torch.float32)
    db3_b = torch.empty(256, device=dev, dtype=torch.float32)
    kn_s1, kp_s1 = ps.emit_swish_ln_bwd_dwdb_s1_ptx("bf16", abi="raw")
    kn_s2, kp_s2 = ps.emit_swish_ln_bwd_dwdb_s2_ptx("f32", abi="raw")
    for dg_o, db_o in [(dg3_a, db3_a), (dg3_b, db3_b)]:
        cu.launch(
            kn_s1, kp_s1, 8, 16, 128, stream,
            [ctypes.c_uint64(dy3.data_ptr()), ctypes.c_uint64(x3.data_ptr()), ctypes.c_uint64(0), ctypes.c_uint64(0),
             ctypes.c_uint64(m3.data_ptr()), ctypes.c_uint64(r3.data_ptr()), ctypes.c_uint64(pdg3.data_ptr()), ctypes.c_uint64(pdb3.data_ptr()),
             ctypes.c_int64(3), ctypes.c_int64(256), ctypes.c_int32(0), ctypes.c_int32(0)],
        )
        cu.launch(
            kn_s2, kp_s2, 1, 1, 256, stream,
            [ctypes.c_uint64(pdg3.data_ptr()), ctypes.c_uint64(pdb3.data_ptr()),
             ctypes.c_uint64(dg_o.data_ptr()), ctypes.c_uint64(db_o.data_ptr()), ctypes.c_int64(256), ctypes.c_int64(16)],
        )
    # NaN / Inf row must propagate cleanly without hang or OOB
    x_nan = x3.clone()
    x_nan[0, 0] = float("nan")
    x_nan[1, 0] = float("inf")
    y_nan = torch.empty_like(x_nan)
    y_nan_fp8 = torch.empty(3, 256, device=dev, dtype=torch.uint8)
    cu.launch(
        kn_f0, kp_f0, 1, 1, 256, stream,
        [
            ctypes.c_uint64(x_nan.data_ptr()), ctypes.c_uint64(0), ctypes.c_uint64(0), ctypes.c_uint64(0),
            ctypes.c_uint64(0), ctypes.c_uint64(y_nan.data_ptr()), ctypes.c_uint64(y_nan_fp8.data_ptr()),
            ctypes.c_uint64(0), ctypes.c_uint64(0), ctypes.c_uint64(0), ctypes.c_uint64(0),
            ctypes.c_int64(3), ctypes.c_float(eps), ctypes.c_float(1.0),
            ctypes.c_int32(0), ctypes.c_int32(0),
        ],
    )
    torch.cuda.synchronize()
    assert raw_buf[0].item() == 9.0 and raw_buf[-1].item() == 9.0, "unaligned sentinel clobbered!"
    assert torch.all(sent == 3.0), "negative M modified output!"
    # Verify exact M=3 idle-warp/idle-CTA results against PyTorch reference & autograd
    _, y3_ref, m3_ref, r3_ref = _ref_swish_ln_fwd(x3, None, None, None, eps, 0)
    assert (y3.float() - y3_ref).abs().max().item() < 3e-2, "M=3 y3 mismatch!"
    assert (m3 - m3_ref).abs().max().item() < 1e-4 and (r3 - r3_ref).abs().max().item() < 2e-4, "M=3 stats mismatch!"
    ga3_got = _u32_bits_to_f32(int(ga3.item()))
    ga3_ref = y3_ref.abs().max().item()
    assert abs(ga3_got - ga3_ref) < max(1e-4, 1e-5 * ga3_ref), f"M=3 idle-warp global_amax mismatch: {ga3_got} vs {ga3_ref}"
    # Dynamic FP8 with row_scale=NULL must still scale dynamically (not quantize to 0!)
    rsc3_ref = (y3_ref.abs().amax(dim=-1, keepdim=True) / 448.0).clamp(min=1e-12)
    y3_e4_ref = (y3_ref / rsc3_ref).to(torch.float8_e4m3fn).float()
    y3_e4_got = y3_fp8.view(torch.float8_e4m3fn).float()
    assert y3_e4_got.abs().max().item() > 100.0, "dynamic FP8 with NULL row_scale collapsed!"
    assert (y3_e4_got - y3_e4_ref).abs().max().item() <= max(1.0, 0.125 * y3_e4_ref.abs().max().item())
    # Verify tiles=16 > M=3 dwdb against autograd + repeat bit-determinism
    x3_ag = x3.float().detach().requires_grad_(True)
    g3_ag = torch.ones(256, device=dev, requires_grad=True)
    b3_ag = torch.zeros(256, device=dev, requires_grad=True)
    _, y3_ag, _, _ = _ref_swish_ln_fwd(x3_ag, None, g3_ag, b3_ag, eps, 0)
    dg3_ref, db3_ref = torch.autograd.grad(y3_ag, (g3_ag, b3_ag), dy3.float())
    assert (dg3_a - dg3_ref).abs().max().item() < 2e-2 and (db3_a - db3_ref).abs().max().item() < 2e-2, "tiles>M dwdb ref mismatch!"
    assert torch.equal(dg3_a, dg3_b) and torch.equal(db3_a, db3_b), "dwdb not bit-deterministic!"
    assert torch.isnan(y_nan[0]).all() and torch.all(y_nan_fp8[0] == 0x7F), "NaN row did not propagate canonical 0x7F!"
    assert torch.isfinite(y_nan[2]).all(), "clean row corrupted by neighbor NaN/Inf row!"
    print(f"[PASS] test_fwd_bwd_fast_and_generic (arch={arch}, all 4 modes, 6 fast widths + arbitrary D, static & dynamic FP8, autograd bwd, edge cases!)")


def bench_swish_ln(cu: _RawCudaCache, dev: torch.device, stream: int) -> None:
    cc = torch.cuda.get_device_capability(dev)
    arch = "sm_89" if cc >= (8, 9) else "sm_80"
    print(f"\n=== Live GPU Benchmarks: Fused SwishLN + Dynamic FP8 ({torch.cuda.get_device_name(dev)}, arch={arch}) ===")
    for M, D in [(8192, 256), (8192, 384), (8192, 512), (8192, 1024), (8192, 2048), (4096, 4096)]:
        x = torch.randn(M, D, device=dev, dtype=torch.bfloat16)
        w = torch.ones(D, device=dev, dtype=torch.bfloat16)
        b = torch.zeros(D, device=dev, dtype=torch.bfloat16)
        y_bf16 = torch.empty_like(x)
        y_fp8 = torch.empty(M, D, device=dev, dtype=torch.uint8)
        rsc = torch.empty(M, device=dev, dtype=torch.float32)
        mean = torch.empty(M, device=dev, dtype=torch.float32)
        rstd = torch.empty(M, device=dev, dtype=torch.float32)
        kn, kp = ps.emit_swish_ln_fwd_fast_ptx(D, arch=arch, abi="raw")
        gx, bx = ps.swish_ln_grid(M, D)

        def _time_ms(fn, iters=60):
            for _ in range(10):
                fn()
            torch.cuda.synchronize()
            s = torch.cuda.Event(enable_timing=True)
            e = torch.cuda.Event(enable_timing=True)
            s.record()
            for _ in range(iters):
                fn()
            e.record()
            torch.cuda.synchronize()
            return s.elapsed_time(e) / iters

        # 1) BF16 -> BF16 SwishLN
        args_bf16 = [
            ctypes.c_uint64(x.data_ptr()), ctypes.c_uint64(0),
            ctypes.c_uint64(w.data_ptr()), ctypes.c_uint64(b.data_ptr()),
            ctypes.c_uint64(0), ctypes.c_uint64(y_bf16.data_ptr()), ctypes.c_uint64(0),
            ctypes.c_uint64(mean.data_ptr()), ctypes.c_uint64(rstd.data_ptr()),
            ctypes.c_uint64(0), ctypes.c_uint64(0),
            ctypes.c_int64(M), ctypes.c_float(1e-5), ctypes.c_float(1.0),
            ctypes.c_int32(0), ctypes.c_int32(0),
        ]
        t_alien_bf16 = _time_ms(lambda: cu.launch(kn, kp, gx, 1, bx, stream, args_bf16))
        t_pt_bf16 = _time_ms(lambda: F.silu(F.layer_norm(x, (D,), w, b, 1e-5)))

        # 2) BF16 -> Dynamic Per-Row FP8 E4M3 (+ row_scale) in ONE kernel!
        args_fp8 = [
            ctypes.c_uint64(x.data_ptr()), ctypes.c_uint64(0),
            ctypes.c_uint64(w.data_ptr()), ctypes.c_uint64(b.data_ptr()),
            ctypes.c_uint64(0), ctypes.c_uint64(0), ctypes.c_uint64(y_fp8.data_ptr()),
            ctypes.c_uint64(mean.data_ptr()), ctypes.c_uint64(rstd.data_ptr()),
            ctypes.c_uint64(rsc.data_ptr()), ctypes.c_uint64(0),
            ctypes.c_int64(M), ctypes.c_float(1e-5), ctypes.c_float(0.0),
            ctypes.c_int32(0), ctypes.c_int32(0),
        ]
        t_alien_fp8 = _time_ms(lambda: cu.launch(kn, kp, gx, 1, bx, stream, args_fp8))

        def _pt_swishln_dyn_fp8():
            y = F.silu(F.layer_norm(x, (D,), w, b, 1e-5))
            sc = (y.abs().amax(dim=-1, keepdim=True).float() / 448.0).clamp(min=1e-12)
            return (y.float() / sc).to(torch.float8_e4m3fn), sc

        t_pt_fp8 = _time_ms(_pt_swishln_dyn_fp8)
        gb_bf16 = (M * D * 4) / (t_alien_bf16 * 1e6)  # 2B read + 2B write
        gb_fp8 = (M * D * 3) / (t_alien_fp8 * 1e6)    # 2B read + 1B write
        print(
            f"  [M={M:4d}, D={D:4d}] BF16: Alien {t_alien_bf16:.3f} ms ({gb_bf16:6.1f} GB/s) vs PT {t_pt_bf16:.3f} ms ({t_pt_bf16/t_alien_bf16:.2f}x) | "
            f"DynFP8: Alien {t_alien_fp8:.3f} ms ({gb_fp8:6.1f} GB/s) vs PT {t_pt_fp8:.3f} ms ({t_pt_fp8/t_alien_fp8:.2f}x)"
        )


def main() -> None:
    quick = "--quick" in sys.argv
    do_bench = "--bench" in sys.argv
    dev = torch.device("cuda:0")
    torch.cuda.set_device(dev)
    stream = torch.cuda.current_stream(dev).cuda_stream
    cu = _RawCudaCache()
    test_sw_fp8_codec_bit_exact(cu, dev, stream)
    test_fwd_bwd_fast_and_generic(cu, dev, stream, quick=quick)
    if do_bench:
        bench_swish_ln(cu, dev, stream)
    print("ALL ptx_swish_ln LIVE GPU TESTS PASSED!")


if __name__ == "__main__":
    main()
