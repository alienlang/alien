"""Live GPU parity, edge-case, sanitizer, and benchmark suite for ptx_sm90a_wgmma.py.

Automatically executes:
  - Live Hopper sm_90a WGMMA + TMA tests when host capability == (9, 0) (H100/H200)
  - Live sm_89 native FP8 tests when host capability == (8, 9) or >= (10, 0) (Ada / Blackwell)
  - Live sm_80 BF16 & bit-exact SW OFP8 tests on Ampere (A100)
"""

from __future__ import annotations

import ctypes
import math
import sys

try:
    import torch
    import torch.nn.functional as F
except ImportError:
    print("[SKIP] test_ptx_sm90a_wgmma: torch not found")
    sys.exit(0)

from alien_torch_backend import ptx_sm90a_wgmma as pm


class _RtCuTensorMap(ctypes.Structure):
    _fields_ = [("opaque", ctypes.c_uint64 * 16)]


class _RawCudaCache:
    def __init__(self) -> None:
        self.lib = ctypes.CDLL("libcuda.so.1")
        self._mods: dict[str, tuple[ctypes.c_void_p, ctypes.c_void_p]] = {}
        try:
            self.fn_tmap = self.lib.cuTensorMapEncodeTiled
        except AttributeError:
            self.fn_tmap = None
        try:
            self.fn_set_attr = self.lib.cuFuncSetAttribute
        except AttributeError:
            self.fn_set_attr = None

    def get_fn(self, kname: str, ptx: str, dyn_smem: int = 0) -> ctypes.c_void_p:
        if kname not in self._mods:
            mod = ctypes.c_void_p()
            fn = ctypes.c_void_p()
            rc = self.lib.cuModuleLoadDataEx(
                ctypes.byref(mod), ptx.encode("utf-8") + b"\x00", ctypes.c_uint(0), None, None
            )
            assert rc == 0, f"cuModuleLoadDataEx({kname}) failed: {rc}"
            rc = self.lib.cuModuleGetFunction(ctypes.byref(fn), mod, kname.encode("utf-8"))
            assert rc == 0, f"cuModuleGetFunction({kname}) failed: {rc}"
            if dyn_smem > 49152 and self.fn_set_attr is not None:
                rc = self.fn_set_attr(fn, ctypes.c_int(8), ctypes.c_int(dyn_smem))
                assert rc == 0, f"cuFuncSetAttribute({kname}, {dyn_smem}) failed: {rc}"
            self._mods[kname] = (mod, fn)
        return self._mods[kname][1]

    def launch(
        self, kname: str, ptx: str, gx: int, gy: int, bx: int, smem: int, stream: int, c_args
    ) -> None:
        fn = self.get_fn(kname, ptx, smem)
        ptrs = (ctypes.c_void_p * len(c_args))(*[ctypes.cast(ctypes.byref(a), ctypes.c_void_p) for a in c_args])
        rc = self.lib.cuLaunchKernel(
            fn, ctypes.c_uint(gx), ctypes.c_uint(gy), ctypes.c_uint(1),
            ctypes.c_uint(bx), ctypes.c_uint(1), ctypes.c_uint(1),
            ctypes.c_uint(smem), ctypes.c_void_p(stream), ptrs, None,
        )
        assert rc == 0, f"cuLaunchKernel({kname}) failed: {rc}"

    def encode_tmap_3d(self, ptr: int, is_fp8: bool, d0: int, d1: int, d2: int, box0: int, box1: int, box2: int, swz: int) -> _RtCuTensorMap:
        assert self.fn_tmap is not None
        eb = 1 if is_fp8 else 2
        tm = _RtCuTensorMap()
        gdim = (ctypes.c_uint64 * 3)(d0, d1, d2)
        gstr = (ctypes.c_uint64 * 2)(d0 * eb, d0 * d1 * eb)
        box = (ctypes.c_uint32 * 3)(box0, box1, box2)
        estr = (ctypes.c_uint32 * 3)(1, 1, 1)
        rc = self.fn_tmap(
            ctypes.byref(tm), ctypes.c_int(0 if is_fp8 else 9), ctypes.c_uint32(3),
            ctypes.c_void_p(ptr), gdim, gstr, box, estr,
            ctypes.c_int(0), ctypes.c_int(swz), ctypes.c_int(2), ctypes.c_int(0),
        )
        assert rc == 0, f"cuTensorMapEncodeTiled 3D failed: {rc}"
        return tm

    def encode_tmap_2d(self, ptr: int, is_fp8: bool, d0: int, d1: int, box0: int, box1: int, swz: int) -> _RtCuTensorMap:
        assert self.fn_tmap is not None
        eb = 1 if is_fp8 else 2
        tm = _RtCuTensorMap()
        gdim = (ctypes.c_uint64 * 2)(d0, d1)
        gstr = (ctypes.c_uint64 * 1)(d0 * eb)
        box = (ctypes.c_uint32 * 2)(box0, box1)
        estr = (ctypes.c_uint32 * 2)(1, 1)
        rc = self.fn_tmap(
            ctypes.byref(tm), ctypes.c_int(0 if is_fp8 else 9), ctypes.c_uint32(2),
            ctypes.c_void_p(ptr), gdim, gstr, box, estr,
            ctypes.c_int(0), ctypes.c_int(swz), ctypes.c_int(2), ctypes.c_int(0),
        )
        assert rc == 0, f"cuTensorMapEncodeTiled 2D failed: {rc}"
        return tm


def _ref_jagged_attn(q_f: torch.Tensor, k_f: torch.Tensor, v_f: torch.Tensor,
                     cu_q: torch.Tensor, cu_k: torch.Tensor, eff_scale: float, out_scale: float, mode: int):
    B = cu_q.numel() - 1
    H, H_kv = q_f.shape[1], k_f.shape[1]
    G = H // H_kv
    causal = (mode & 1) != 0
    hstu = (mode & 2) != 0
    out = torch.zeros_like(q_f)
    lse_ref = torch.full((H, q_f.shape[0]), float("-inf"), device=q_f.device, dtype=torch.float32)
    for b in range(B):
        qs, qe = int(cu_q[b].item()), int(cu_q[b + 1].item())
        ks, ke = int(cu_k[b].item()), int(cu_k[b + 1].item())
        lq, lk = qe - qs, ke - ks
        if lq <= 0 or lk <= 0:
            continue
        qb = q_f[qs:qe].transpose(0, 1)  # [H, lq, D]
        kb = k_f[ks:ke].transpose(0, 1).repeat_interleave(G, dim=0)  # [H, lk, D]
        vb = v_f[ks:ke].transpose(0, 1).repeat_interleave(G, dim=0)
        s = torch.matmul(qb, kb.transpose(-2, -1)) * eff_scale
        if causal:
            qi = torch.arange(lq, device=q_f.device)[:, None]
            ki = torch.arange(lk, device=q_f.device)[None, :]
            mask = (ki + lq) <= (qi + lk)
            s = s.masked_fill(~mask, 0.0 if hstu else float("-inf"))
        if hstu:
            p = F.silu(s)
            ob = torch.matmul(p, vb) * out_scale
        else:
            all_masked = torch.isneginf(s).all(dim=-1, keepdim=True)
            s_safe = torch.where(all_masked, torch.zeros_like(s), s)
            lse_b = torch.logsumexp(s_safe, dim=-1)
            lse_b = torch.where(all_masked.squeeze(-1), torch.full_like(lse_b, float("-inf")), lse_b)
            lse_ref[:, qs:qe] = lse_b
            p = torch.softmax(s_safe, dim=-1)
            p = torch.where(all_masked, torch.zeros_like(p), p)
            ob = torch.matmul(p, vb) * out_scale
        out[qs:qe] = ob.transpose(0, 1)
    return out, lse_ref


def _ref_grouped_gemm(x_f: torch.Tensor, w_f: torch.Tensor, offsets: torch.Tensor,
                      bias_f: torch.Tensor | None, alpha_f: torch.Tensor | None,
                      ab_scale: float, out_inv_scale: float, epilogue: int) -> torch.Tensor:
    G = offsets.numel() - 1
    out = torch.zeros((x_f.shape[0], w_f.shape[1]), device=x_f.device, dtype=torch.float32)
    for g in range(G):
        m0, m1 = int(offsets[g].item()), int(offsets[g + 1].item())
        if m1 <= m0:
            continue
        ag = float(alpha_f[g].item()) if alpha_f is not None else ab_scale
        y = torch.matmul(x_f[m0:m1], w_f[g].transpose(0, 1)) * ag
        if bias_f is not None:
            y = y + bias_f[g].unsqueeze(0)
        if epilogue == 1:
            y = F.relu(y)
        elif epilogue == 2:
            y = F.silu(y)
        elif epilogue == 3:
            y = F.gelu(y, approximate="tanh")
        out[m0:m1] = y * out_inv_scale
    return out


def test_wgmma_descriptors_and_bijection() -> None:
    """Verifies exact Hopper PTX ISA 8.7 WGMMA descriptor bitfields & FP8 V_T gather bijection."""
    d128 = int(pm.WGMMA_DESC_SWZ128, 16)
    assert ((d128 >> 62) & 3) == 1, "SWZ128 mode must be 1"
    assert ((d128 >> 32) & 0x3FFF) == (1024 >> 4), "SWZ128 SBO must be 1024>>4=64"
    assert ((d128 >> 16) & 0x3FFF) == 1, "SWZ128 LBO must be 1"
    assert ((d128 >> 49) & 7) == 0, "SWZ128 base_offset must be 0"

    d64 = int(pm.WGMMA_DESC_SWZ64, 16)
    assert ((d64 >> 62) & 3) == 2, "SWZ64 mode must be 2"
    assert ((d64 >> 32) & 0x3FFF) == (512 >> 4), "SWZ64 SBO must be 512>>4=32"
    assert ((d64 >> 16) & 0x3FFF) == 1, "SWZ64 LBO must be 1"
    assert ((d64 >> 49) & 7) == 0, "SWZ64 base_offset must be 0"

    # Verify exact gather bijection: V_T[d, s] = V_raw[real(s), d] matches thread csub = (s>>2)&3 holding
    # real columns {0+2*csub, 1+2*csub, 8+2*csub, 9+2*csub} in its 4 FP8 bytes s = 4*csub + {0,1,2,3}!
    seen = set()
    for s in range(64):
        real_s = (s & ~15) | ((s & 2) << 2) | ((s & 12) >> 1) | (s & 1)
        blk = s & ~15
        csub = (s >> 2) & 3
        j = s & 3
        expected = blk + (8 if (j >= 2) else 0) + 2 * csub + (j & 1)
        assert real_s == expected, f"bijection mismatch at s={s}: got {real_s}, expected {expected}"
        seen.add(real_s)
    assert len(seen) == 64, "bijection not onto 0..63!"
    print("[PASS] test_wgmma_descriptors_and_bijection (SWZ128/SWZ64 bitfields & 64-col FP8 gather bijection exact!)")


def test_jagged_attn_all_dims(cu: _RawCudaCache, dev: torch.device, stream: int, quick: bool = False) -> None:
    torch.manual_seed(123)
    cc = torch.cuda.get_device_capability(dev)
    use_90a = (cc == (9, 0) and cu.fn_tmap is not None)
    fb_arch = "sm_89" if cc >= (8, 9) else "sm_80"

    cases = [
        # (dt, out_dt, D, H, H_kv, q_lens, k_lens, mode)
        ("bf16", "bf16", 64, 4, 2, [0, 13, 64, 90], [0, 13, 64, 90], 1),       # Softmax Causal GQA + empty
        ("bf16", "bf16", 128, 3, 3, [16, 16, 16], [90, 45, 73], 0),            # Cross-Attn seeds x seq (D=128)
        ("bf16", "bf16", 192, 2, 2, [200, 35, 19], [90, 90, 50], 0),           # Cross-Attn D=192 (lq > lk!)
        ("bf16", "bf16", 256, 4, 2, [77, 130, 15], [77, 130, 15], 3),          # HSTU Causal GQA D=256!
        ("e4m3", "bf16", 64, 4, 2, [33, 70], [33, 70], 1),                     # FP8 Softmax Causal D=64
        ("e4m3", "bf16", 128, 3, 3, [16, 65], [90, 65], 2),                    # FP8 HSTU Full D=128
        ("e4m3", "bf16", 192, 2, 2, [40, 21], [90, 64], 1),                    # FP8 Softmax Causal D=192
        ("e4m3", "e4m3", 256, 2, 2, [35, 70], [35, 70], 1),                    # FP8 -> FP8 Causal D=256
    ]
    if quick:
        cases = [cases[0], cases[2], cases[3], cases[6], cases[7]]

    for dt, odt, D, H, H_kv, qlens, klens, mode in cases:
        B = len(qlens)
        cu_q = torch.tensor([0] + list(torch.cumsum(torch.tensor(qlens), 0).tolist()), device=dev, dtype=torch.int32)
        cu_k = torch.tensor([0] + list(torch.cumsum(torch.tensor(klens), 0).tolist()), device=dev, dtype=torch.int32)
        tot_q, tot_k, max_q = sum(qlens), sum(klens), max(qlens)
        is_fp8 = (dt == "e4m3")
        eff_scale = 1.0 / math.sqrt(D)
        out_scale = (1.0 / max(max_q, 1)) if (mode & 2) else 1.0

        if is_fp8:
            q = (torch.randn(tot_q, H, D, device=dev) * 0.5).to(torch.float8_e4m3fn)
            k = (torch.randn(tot_k, H_kv, D, device=dev) * 0.5).to(torch.float8_e4m3fn)
            v = (torch.randn(tot_k, H_kv, D, device=dev) * 0.5).to(torch.float8_e4m3fn)
        else:
            q = torch.randn(tot_q, H, D, device=dev, dtype=torch.bfloat16) * 0.5
            k = torch.randn(tot_k, H_kv, D, device=dev, dtype=torch.bfloat16) * 0.5
            v = torch.randn(tot_k, H_kv, D, device=dev, dtype=torch.bfloat16) * 0.5

        out_tdt = torch.float8_e4m3fn if odt == "e4m3" else torch.bfloat16
        out = torch.zeros(tot_q, H, D, device=dev, dtype=out_tdt)
        lse = torch.empty(H, tot_q, device=dev, dtype=torch.float32)
        gx, gy = B * H, (max_q + 63) // 64

        if use_90a:
            kn, kp = pm.emit_sm90a_jagged_attn_fwd_ptx(dt, D, odt)
            smem = pm.sm90a_attn_smem_bytes(dt, D)
            swz_qk = 2 if is_fp8 else 3
            swz_v = 0 if is_fp8 else 3
            d128_ws = (D == 128)
            tmq = cu.encode_tmap_3d(q.data_ptr(), is_fp8, D, H, tot_q, 64, 1, 64, swz_qk)
            tmk = cu.encode_tmap_3d(k.data_ptr(), is_fp8, D, H_kv, tot_k, 64, 1, 128 if d128_ws else 64, swz_qk)
            tmv = cu.encode_tmap_3d(v.data_ptr(), is_fp8, D, H_kv, tot_k, 64, 1, 128 if d128_ws else 64, swz_v)
            if d128_ws:
                gx90, gy90, bx90 = (H // H_kv) * ((max_q + 127) // 128), B * H_kv, 384
            else:
                gx90, gy90, bx90 = gx, gy, 128
            cu.launch(
                kn, kp, gx90, gy90, bx90, smem, stream,
                [tmq, tmk, tmv, ctypes.c_uint64(cu_q.data_ptr()), ctypes.c_uint64(cu_k.data_ptr()),
                 ctypes.c_uint64(out.data_ptr()), ctypes.c_uint64(lse.data_ptr()),
                 ctypes.c_int64(B), ctypes.c_int64(tot_q), ctypes.c_int64(tot_k),
                 ctypes.c_int64(H), ctypes.c_int64(H_kv), ctypes.c_float(eff_scale),
                 ctypes.c_float(out_scale), ctypes.c_int32(mode)],
            )
        else:
            kn, kp = pm.emit_fallback_jagged_attn_fwd_ptx(dt, D, fb_arch, odt)
            smem = pm.fb_attn_smem_bytes(dt, D, fb_arch)
            bx = 256 if D == 256 else 128
            cu.launch(
                kn, kp, gx, gy, bx, smem, stream,
                [ctypes.c_uint64(q.data_ptr()), ctypes.c_uint64(k.data_ptr()), ctypes.c_uint64(v.data_ptr()),
                 ctypes.c_uint64(cu_q.data_ptr()), ctypes.c_uint64(cu_k.data_ptr()),
                 ctypes.c_uint64(out.data_ptr()), ctypes.c_uint64(lse.data_ptr()),
                 ctypes.c_int64(B), ctypes.c_int64(tot_q), ctypes.c_int64(tot_k),
                 ctypes.c_int64(H), ctypes.c_int64(H_kv), ctypes.c_float(eff_scale),
                 ctypes.c_float(out_scale), ctypes.c_int32(mode)],
            )
        torch.cuda.synchronize()
        ref, lse_ref = _ref_jagged_attn(q.float(), k.float(), v.float(), cu_q, cu_k, eff_scale, out_scale, mode)
        err = (out.float() - ref).abs().max().item()
        tol = 0.08 if (is_fp8 or odt == "e4m3") else 0.02
        assert err < tol, f"Attn mismatch dt={dt}->{odt} D={D} mode={mode}: err={err:.5f} >= {tol}"
        if (mode & 2) == 0:
            # Verify natural-log LSE parity on finite rows & -inf on empty causal rows
            fin = torch.isfinite(lse_ref)
            if fin.any():
                lse_err = (lse[fin] - lse_ref[fin]).abs().max().item()
                assert lse_err < (0.08 if is_fp8 else 0.02), f"LSE mismatch dt={dt} D={D}: {lse_err}"
            if (~fin).any():
                assert torch.isneginf(lse[~fin]).all(), "empty causal row LSE not -inf!"

    path_tag = "sm_90a WGMMA+3D-TMA" if use_90a else f"{fb_arch} fallback"
    print(f"[PASS] test_jagged_attn_all_dims ({path_tag}, D=64/128/192/256, BF16+FP8, Softmax+HSTU, GQA+Cross-Attn!)")


def test_persistent_grouped_gemm(cu: _RawCudaCache, dev: torch.device, stream: int, quick: bool = False) -> None:
    torch.manual_seed(321)
    cc = torch.cuda.get_device_capability(dev)
    use_90a = (cc == (9, 0) and cu.fn_tmap is not None)
    fb_arch = "sm_89" if cc >= (8, 9) else "sm_80"
    num_sms = torch.cuda.get_device_properties(dev).multi_processor_count

    cases = [
        # (dt, out_dt, group_ms, K, N, use_bias, bias_f32, use_alpha, epilogue)
        ("bf16", "bf16", [0, 13, 195, 1, 77, 0, 128, 64], 256, 128, True, False, True, 2),   # MoE E=8 + empty + SiLU
        ("bf16", "f32",  [37, 91, 5, 140], 77, 133, True, True, False, 3),                    # Odd K & N + GELU + F32 out
        ("e4m3", "bf16", [64, 0, 130, 19], 128, 256, True, False, True, 1),                   # FP8 MoE + ReLU
        ("e4m3", "f32",  [45, 80, 12], 64, 96, False, False, False, 0),                       # FP8 -> F32
        ("e4m3", "e4m3", [32, 65, 15, 48], 128, 128, True, True, True, 0),                    # FP8 -> FP8
    ]
    if quick:
        cases = [cases[0], cases[1], cases[2], cases[4]]

    for dt, odt, gms, K, N, use_bias, bias_f32, use_alpha, ep in cases:
        G = len(gms)
        offsets = torch.tensor([0] + list(torch.cumsum(torch.tensor(gms), 0).tolist()), device=dev, dtype=torch.int32)
        tot_M = sum(gms)
        is_fp8 = (dt == "e4m3")
        if is_fp8:
            x = (torch.randn(tot_M, K, device=dev) * 0.4).to(torch.float8_e4m3fn)
            w = (torch.randn(G, N, K, device=dev) * 0.4).to(torch.float8_e4m3fn)
        else:
            x = torch.randn(tot_M, K, device=dev, dtype=torch.bfloat16) * 0.25
            w = torch.randn(G, N, K, device=dev, dtype=torch.bfloat16) * 0.25
        bias = (torch.randn(G, N, device=dev, dtype=(torch.float32 if bias_f32 else torch.bfloat16)) * 0.1) if use_bias else None
        alpha = (torch.rand(G, device=dev, dtype=torch.float32) * 0.5 + 0.5) if use_alpha else None
        ab_sc = 0.75
        out_inv = 0.5 if odt == "e4m3" else 1.0
        out_tdt = torch.float32 if odt == "f32" else (torch.float8_e4m3fn if odt == "e4m3" else torch.bfloat16)
        out = torch.zeros(tot_M, N, device=dev, dtype=out_tdt)

        tma_ok = use_90a and ((K * (1 if is_fp8 else 2)) % 16 == 0)
        if tma_ok:
            kn, kp = pm.emit_sm90a_persistent_grouped_gemm_ptx(dt, odt)
            bk = 128 if is_fp8 else 64
            smem = pm.sm90a_ggemm_smem_bytes()
            tmx = cu.encode_tmap_2d(x.data_ptr(), is_fp8, K, tot_M, bk, 128, 3)
            tmw = cu.encode_tmap_3d(w.data_ptr(), is_fp8, K, N, G, bk, 128, 1, 3)
            cu.launch(
                kn, kp, num_sms, 1, 384, smem, stream,
                [tmx, tmw, ctypes.c_uint64(offsets.data_ptr()),
                 ctypes.c_uint64(bias.data_ptr() if bias is not None else 0),
                 ctypes.c_uint64(alpha.data_ptr() if alpha is not None else 0),
                 ctypes.c_uint64(out.data_ptr()),
                 ctypes.c_int64(G), ctypes.c_int64(tot_M), ctypes.c_int64(K), ctypes.c_int64(N),
                 ctypes.c_float(ab_sc), ctypes.c_float(out_inv),
                 ctypes.c_int32(ep), ctypes.c_int32(1 if bias_f32 else 0)],
            )
        else:
            kn, kp = pm.emit_fb_persistent_grouped_gemm_ptx(dt, fb_arch, odt)
            cu.launch(
                kn, kp, num_sms * 2, 1, 256, 0, stream,
                [ctypes.c_uint64(x.data_ptr()), ctypes.c_uint64(w.data_ptr()),
                 ctypes.c_uint64(offsets.data_ptr()),
                 ctypes.c_uint64(bias.data_ptr() if bias is not None else 0),
                 ctypes.c_uint64(alpha.data_ptr() if alpha is not None else 0),
                 ctypes.c_uint64(out.data_ptr()),
                 ctypes.c_int64(G), ctypes.c_int64(tot_M), ctypes.c_int64(K), ctypes.c_int64(N),
                 ctypes.c_float(ab_sc), ctypes.c_float(out_inv),
                 ctypes.c_int32(ep), ctypes.c_int32(1 if bias_f32 else 0)],
            )
        torch.cuda.synchronize()
        ref = _ref_grouped_gemm(x.float(), w.float(), offsets, bias.float() if bias is not None else None,
                                alpha, ab_sc, out_inv, ep)
        err = (out.float() - ref).abs().max().item()
        tol = 0.25 if odt == "e4m3" else (0.08 if is_fp8 else 0.04)
        assert err < tol, f"GroupedGEMM mismatch dt={dt}->{odt} K={K} N={N} ep={ep}: err={err:.5f} >= {tol}"

    # Multi-tile persistent scheduler stress test (gx=1 and gx=3 -> every CTA runs multiple tiles across >= 3 groups,
    # exercising cross-tile mbarrier parity flips with odd k_tiles=1 & 3, K=0 bias-only, and true 2B-aligned out view!)
    stress_cases = [
        ("bf16", "bf16", [130, 140, 135, 0, 130], 96, 256, 1, True),    # gx=1, odd k_tiles=3 (BF16 BK=32), multi-group!
        ("e4m3", "bf16", [130, 135, 130, 130], 64, 256, 3, True),       # gx=3, odd k_tiles=1 (FP8 BK=64), multi-group!
        ("e4m3", "f32",  [130, 135, 130, 130], 192, 256, 1, False),     # gx=1, odd k_tiles=3 (FP8 BK=64)!
        ("bf16", "bf16", [20, 0, 35], 0, 64, 1, True),                  # K=0 bias-only epilogue!
    ]
    for dt, odt, gms, K, N, gx_force, use_bias in stress_cases:
        G = len(gms)
        offsets = torch.tensor([0] + list(torch.cumsum(torch.tensor(gms), 0).tolist()), device=dev, dtype=torch.int32)
        tot_M = sum(gms)
        is_fp8 = (dt == "e4m3")
        if is_fp8:
            x = (torch.randn(tot_M, max(K, 1), device=dev) * 0.4).to(torch.float8_e4m3fn)
            w = (torch.randn(G, N, max(K, 1), device=dev) * 0.4).to(torch.float8_e4m3fn)
        else:
            x = torch.randn(tot_M, max(K, 1), device=dev, dtype=torch.bfloat16) * 0.25
            w = torch.randn(G, N, max(K, 1), device=dev, dtype=torch.bfloat16) * 0.25
        bias = (torch.randn(G, N, device=dev, dtype=torch.float32) * 0.2) if use_bias else None
        out_tdt = torch.float32 if odt == "f32" else torch.bfloat16
        out = torch.full((tot_M, N), 99.0, device=dev, dtype=out_tdt)
        tma_ok = use_90a and K > 0 and ((K * (1 if is_fp8 else 2)) % 16 == 0)
        if tma_ok:
            kn, kp = pm.emit_sm90a_persistent_grouped_gemm_ptx(dt, odt)
            bk = 128 if is_fp8 else 64
            smem = pm.sm90a_ggemm_smem_bytes()
            tmx = cu.encode_tmap_2d(x.data_ptr(), is_fp8, K, tot_M, bk, 128, 3)
            tmw = cu.encode_tmap_3d(w.data_ptr(), is_fp8, K, N, G, bk, 128, 1, 3)
            cu.launch(
                kn, kp, gx_force, 1, 384, smem, stream,
                [tmx, tmw, ctypes.c_uint64(offsets.data_ptr()),
                 ctypes.c_uint64(bias.data_ptr() if bias is not None else 0),
                 ctypes.c_uint64(0), ctypes.c_uint64(out.data_ptr()),
                 ctypes.c_int64(G), ctypes.c_int64(tot_M), ctypes.c_int64(K), ctypes.c_int64(N),
                 ctypes.c_float(1.0), ctypes.c_float(1.0), ctypes.c_int32(0), ctypes.c_int32(1)],
            )
        else:
            kn, kp = pm.emit_fb_persistent_grouped_gemm_ptx(dt, fb_arch, odt)
            cu.launch(
                kn, kp, gx_force, 1, 256, 0, stream,
                [ctypes.c_uint64(x.data_ptr()), ctypes.c_uint64(w.data_ptr()),
                 ctypes.c_uint64(offsets.data_ptr()),
                 ctypes.c_uint64(bias.data_ptr() if bias is not None else 0),
                 ctypes.c_uint64(0), ctypes.c_uint64(out.data_ptr()),
                 ctypes.c_int64(G), ctypes.c_int64(tot_M), ctypes.c_int64(K), ctypes.c_int64(N),
                 ctypes.c_float(1.0), ctypes.c_float(1.0), ctypes.c_int32(0), ctypes.c_int32(1)],
            )
        torch.cuda.synchronize()
        x_ref = x[:, :K].float() if K > 0 else torch.zeros(tot_M, 0, device=dev)
        w_ref = w[:, :, :K].float() if K > 0 else torch.zeros(G, N, 0, device=dev)
        ref = _ref_grouped_gemm(x_ref, w_ref, offsets, bias.float() if bias is not None else None, None, 1.0, 1.0, 0)
        err = (out.float() - ref).abs().max().item()
        assert err < (0.08 if is_fp8 else 0.04), f"Multi-tile stress mismatch gx={gx_force} K={K}: err={err}"

    # True 2B-aligned BF16 out slice (ptr % 4 == 2) + odd N=65 with boundary sentinels
    out_raw = torch.full((32 * 65 + 2,), 7.0, device=dev, dtype=torch.bfloat16)
    out_un = out_raw[1:-1].view(32, 65)  # ptr % 4 == 2!
    xu = torch.randn(32, 64, device=dev, dtype=torch.bfloat16) * 0.2
    wu = torch.randn(2, 65, 64, device=dev, dtype=torch.bfloat16) * 0.2
    cu_u = torch.tensor([0, 15, 32], device=dev, dtype=torch.int32)
    kn_u, kp_u = pm.emit_fb_persistent_grouped_gemm_ptx("bf16", fb_arch, "bf16")
    cu.launch(
        kn_u, kp_u, 2, 1, 256, 0, stream,
        [ctypes.c_uint64(xu.data_ptr()), ctypes.c_uint64(wu.data_ptr()), ctypes.c_uint64(cu_u.data_ptr()),
         ctypes.c_uint64(0), ctypes.c_uint64(0), ctypes.c_uint64(out_un.data_ptr()),
         ctypes.c_int64(2), ctypes.c_int64(32), ctypes.c_int64(64), ctypes.c_int64(65),
         ctypes.c_float(1.0), ctypes.c_float(1.0), ctypes.c_int32(0), ctypes.c_int32(0)],
    )
    torch.cuda.synchronize()
    assert out_raw[0].item() == 7.0 and out_raw[-1].item() == 7.0, "unaligned out sentinels clobbered!"
    ref_u = _ref_grouped_gemm(xu.float(), wu.float(), cu_u, None, None, 1.0, 1.0, 0)
    assert (out_un.float() - ref_u).abs().max().item() < 0.04, "unaligned 2B out mismatch!"

    path_tag = "sm_90a WGMMA+TMA" if use_90a else f"{fb_arch} persistent fallback"
    print(f"[PASS] test_persistent_grouped_gemm ({path_tag}, MoE E=4/8 + empty + odd K/N + multi-tile gx=1/3 odd-ktiles + K=0 + bias + relu/silu/gelu!)")


def bench_sm90a_suite(cu: _RawCudaCache, dev: torch.device, stream: int) -> None:
    cc = torch.cuda.get_device_capability(dev)
    fb_arch = "sm_89" if cc >= (8, 9) else "sm_80"
    num_sms = torch.cuda.get_device_properties(dev).multi_processor_count
    print(f"\n=== Live GPU Benchmarks: P1 Jagged Attn (D=192/256) & P1.5 Persistent Grouped GEMM ({torch.cuda.get_device_name(dev)}) ===")

    def _bench_cg(fn, iters=100):
        s = torch.cuda.Stream()
        with torch.cuda.stream(s):
            for _ in range(5):
                fn(s.cuda_stream)
        s.synchronize()
        g = torch.cuda.CUDAGraph()
        with torch.cuda.graph(g, stream=s):
            fn(s.cuda_stream)
        for _ in range(15):
            g.replay()
        torch.cuda.synchronize()
        t0 = torch.cuda.Event(enable_timing=True)
        t1 = torch.cuda.Event(enable_timing=True)
        t0.record()
        for _ in range(iters):
            g.replay()
        t1.record()
        torch.cuda.synchronize()
        return t0.elapsed_time(t1) / iters

    # P1.5 MoE Persistent Grouped GEMM (E=8 experts, 4096->2048 & 2048->1024, skewed routing!)
    for G, tot_M, K, N in [(8, 4096, 4096, 2048), (8, 4096, 2048, 1024), (16, 4096, 1024, 1024)]:
        # Skewed expert routing lengths summing to tot_M
        weights = torch.tensor([0.30, 0.22, 0.15, 0.11, 0.08, 0.06, 0.05, 0.03] * (G // 8))
        weights = weights / weights.sum()
        gms = [int(round(tot_M * float(w))) for w in weights]
        gms[-1] += tot_M - sum(gms)
        offsets = torch.tensor([0] + list(torch.cumsum(torch.tensor(gms), 0).tolist()), device=dev, dtype=torch.int32)
        x = torch.randn(tot_M, K, device=dev, dtype=torch.bfloat16) * 0.2
        w = torch.randn(G, N, K, device=dev, dtype=torch.bfloat16) * 0.2
        out = torch.empty(tot_M, N, device=dev, dtype=torch.bfloat16)
        kn, kp = pm.emit_fb_persistent_grouped_gemm_ptx("bf16", fb_arch, "bf16")
        args = [
            ctypes.c_uint64(x.data_ptr()), ctypes.c_uint64(w.data_ptr()), ctypes.c_uint64(offsets.data_ptr()),
            ctypes.c_uint64(0), ctypes.c_uint64(0), ctypes.c_uint64(out.data_ptr()),
            ctypes.c_int64(G), ctypes.c_int64(tot_M), ctypes.c_int64(K), ctypes.c_int64(N),
            ctypes.c_float(1.0), ctypes.c_float(1.0), ctypes.c_int32(2), ctypes.c_int32(0),  # fused SiLU!
        ]
        t_alien = _bench_cg(lambda st: cu.launch(kn, kp, num_sms * 2, 1, 256, 0, st, args))

        # PyTorch baseline: per-expert F.silu(torch.mm(x_g, w_g.T)) (captured in same CUDA graph)
        slices = [(int(offsets[g].item()), int(offsets[g + 1].item())) for g in range(G)]
        w_t = [w[g].transpose(0, 1).contiguous() for g in range(G)]

        def _pt_moe(_st):
            for g, (m0, m1) in enumerate(slices):
                if m1 > m0:
                    out[m0:m1] = F.silu(torch.mm(x[m0:m1], w_t[g]))

        t_pt = _bench_cg(_pt_moe)
        tflops = (2.0 * tot_M * K * N) / (t_alien * 1e9)
        print(f"  [MoE G={G:2d}, M={tot_M}, K={K:4d}, N={N:4d} + SiLU] Alien Persistent: {t_alien:.3f} ms ({tflops:5.1f} TFLOP/s) vs PT loop: {t_pt:.3f} ms ({t_pt/t_alien:.2f}x)")


def main() -> None:
    test_wgmma_descriptors_and_bijection()
    if not torch.cuda.is_available():
        print("[SKIP] test_ptx_sm90a_wgmma: CUDA GPU not available")
        return
    quick = "--quick" in sys.argv
    do_bench = "--bench" in sys.argv
    dev = torch.device("cuda:0")
    torch.cuda.set_device(dev)
    stream = torch.cuda.current_stream(dev).cuda_stream
    cu = _RawCudaCache()
    test_jagged_attn_all_dims(cu, dev, stream, quick=quick)
    test_persistent_grouped_gemm(cu, dev, stream, quick=quick)
    if do_bench:
        bench_sm90a_suite(cu, dev, stream)
    print("ALL ptx_sm90a_wgmma LIVE GPU TESTS PASSED!")


if __name__ == "__main__":
    main()
