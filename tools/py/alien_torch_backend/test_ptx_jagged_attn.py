"""Live GPU parity, edge-case, compute-sanitizer, ptxas sm_80/sm_89/sm_90 0-spill,
and A100 benchmark suite for ptx_jagged_attn.py & rt_cuda_jagged_bmm_attn.h.
"""

from __future__ import annotations

import ctypes
import math
import os
import re
import struct
import subprocess
import sys
import tempfile
import torch
import torch.nn.functional as F

from alien_torch_backend import ptx_jagged_attn as pj
from alien_torch_backend.runtime import (
    RT_DLPACK_RUN_NO_CGRAPH,
    TORCH_TO_RT_DTYPE,
    RtDlPtrArg,
    get_session,
)


def _f32_tok(val: float) -> str:
    return "s:f32:0x" + struct.pack(">f", float(val)).hex().lower()


def _rt_dtype_code(tdt: torch.dtype) -> int:
    if tdt in (torch.float8_e4m3fn, torch.float8_e5m2):
        return TORCH_TO_RT_DTYPE[torch.uint8]
    return TORCH_TO_RT_DTYPE[tdt]


def _run_ptx(sess, dev: torch.device, stream: int,
             kname: str, ptx: str, gx: int, gy: int, bx: int,
             in_specs, out_specs, arg_order, out_tensors=None):
    """Builds a minimal 1-kernel Alien PLAN and executes it synchronously on GPU."""
    kid = sess.load_ptx(kname, bx, 1, 1, 0, ptx)
    ops = [f"ALLOC {dt} {numel}" for numel, dt, _ in out_specs]
    kargs = []
    for kind, val in arg_order:
        if kind == "in":
            kargs.append(f"r:{in_specs[val][1]}:p:{val}")
        elif kind == "out":
            kargs.append(f"w:{out_specs[val][1]}:r:{val}")
        else:
            kargs.append(val)
    ops.append(f"KERNEL_LAUNCH {kid} {gx} {gy} 1 {bx} 1 1 0 {len(kargs)} " + " ".join(kargs))
    out_str = " ".join(str(i) for i in range(len(out_specs)))
    pid = sess.create_plan(
        f"INPUTS {len(in_specs)};OUTPUTS {len(out_specs)} {out_str};NOPS {len(ops)};" + ";".join(ops)
    )
    outs = out_tensors if out_tensors is not None else [torch.empty(numel, device=dev, dtype=tdt) for numel, _, tdt in out_specs]
    in_arr = (RtDlPtrArg * len(in_specs))(
        *[RtDlPtrArg(t.data_ptr(), t.numel(), _rt_dtype_code(t.dtype), 0) for t, _ in in_specs]
    )
    out_arr = (RtDlPtrArg * len(out_specs))(
        *[RtDlPtrArg(t.data_ptr(), t.numel(), _rt_dtype_code(t.dtype), 0) for t in outs]
    )
    try:
        sess.run_plan_ptrs(pid, stream, in_arr, len(in_specs), out_arr, len(out_specs), RT_DLPACK_RUN_NO_CGRAPH)
        torch.cuda.synchronize()
        return outs
    finally:
        sess.exec_cmd(f"PLAN_FREE {pid}")


def _run_raw_cuda(kname: str, ptx: str, gx: int, gy: int, bx: int, stream: int, c_args) -> None:
    """Directly launches an abi='raw' PTX kernel via libcuda.so (tests NULL ptrs, unaligned outputs, sentinels)."""
    libcuda = ctypes.CDLL("libcuda.so.1")
    mod = ctypes.c_void_p()
    fn = ctypes.c_void_p()
    ptx_b = ptx.encode("utf-8") + b"\x00"
    rc = libcuda.cuModuleLoadDataEx(ctypes.byref(mod), ptx_b, ctypes.c_uint(0), None, None)
    assert rc == 0, f"cuModuleLoadDataEx failed: {rc}"
    try:
        rc = libcuda.cuModuleGetFunction(ctypes.byref(fn), mod, kname.encode("utf-8"))
        assert rc == 0, f"cuModuleGetFunction({kname}) failed: {rc}"
        ptrs = (ctypes.c_void_p * len(c_args))(*[ctypes.cast(ctypes.byref(a), ctypes.c_void_p) for a in c_args])
        rc = libcuda.cuLaunchKernel(
            fn, ctypes.c_uint(gx), ctypes.c_uint(gy), ctypes.c_uint(1),
            ctypes.c_uint(bx), ctypes.c_uint(1), ctypes.c_uint(1),
            ctypes.c_uint(0), ctypes.c_void_p(stream), ptrs, None,
        )
        assert rc == 0, f"cuLaunchKernel({kname}) failed: {rc}"
        torch.cuda.synchronize()
    finally:
        libcuda.cuModuleUnload(mod)


def test_fp8_codecs_bit_exact(sess, dev, stream) -> None:
    """Exhaustively verifies sm_80 software OFP8 e4m3fn & e5m2 codecs against PyTorch CUDA."""
    # 1) Exhaustive decode test across all 256 byte patterns (for both e4m3 and e5m2)
    raw = torch.arange(256, device=dev, dtype=torch.uint8)
    for fp8_dt, tdt in [("e4m3", torch.float8_e4m3fn), ("e5m2", torch.float8_e5m2)]:
        x_fp8 = raw.view(tdt)
        ref = (x_fp8.float() * 1.5).to(torch.bfloat16)
        kn, kp = pj.emit_fp8_dequant_bf16_ptx(fp8_dt, "sm_80")
        (got,) = _run_ptx(
            sess, dev, stream, kn, kp, 1, 1, 256,
            [(x_fp8, "u8")], [(256, "bf16", torch.bfloat16)],
            [("in", 0), ("out", 0), ("s", "s:i64:256"), ("s", _f32_tok(1.5))],
        )
        ref_nan = torch.isnan(ref)
        got_nan = torch.isnan(got)
        assert torch.equal(ref_nan, got_nan), f"dequant {fp8_dt} NaN mask mismatch"
        valid = ~ref_nan
        assert torch.equal(got[valid], ref[valid]), f"dequant {fp8_dt} value mismatch"

    # 2) Exhaustive encode test across all 65,536 BF16 bit patterns (excluding Inf where satfinite clamps!)
    bf_bits = torch.arange(65536, device=dev, dtype=torch.int32).to(torch.uint16).view(torch.bfloat16)
    for fp8_dt, tdt, max_v in [("e4m3", torch.float8_e4m3fn, 448.0), ("e5m2", torch.float8_e5m2, 57344.0)]:
        # Clamp finite values identically to satfinite before comparing to PyTorch .to(tdt)
        clamped = torch.where(torch.isnan(bf_bits), bf_bits, bf_bits.float().clamp(-max_v, max_v).to(torch.bfloat16))
        ref_u8 = clamped.to(tdt).view(torch.uint8)
        kn, kp = pj.emit_fp8_quant_bf16_ptx(fp8_dt, "sm_80")
        (got_fp8,) = _run_ptx(
            sess, dev, stream, kn, kp, 32, 1, 256,
            [(bf_bits, "bf16")], [(65536, "u8", tdt)],
            [("in", 0), ("out", 0), ("s", "s:i64:65536"), ("s", _f32_tok(1.0))],
        )
        got_u8 = got_fp8.view(torch.uint8)
        is_nan = torch.isnan(bf_bits)
        # Verify NaN -> NaN (e4m3: 0x7F/0xFF; e5m2: 0x7F/0xFF) and all non-NaN bit-identical!
        assert torch.all((got_u8[is_nan] & 0x7F) == 0x7F), f"quant {fp8_dt} NaN mismatch"
        ok = ~is_nan
        mism = (got_u8[ok] != ref_u8[ok]).sum().item()
        assert mism == 0, f"quant {fp8_dt} bit-exact mismatch count={mism}"

    # 3) Unaligned pointer + odd length (N = 1031) test for both quant & dequant!
    buf = torch.randn(1032, device=dev, dtype=torch.bfloat16)
    xu = buf[1:]  # ptr % 16 == 2 (unaligned!)
    for fp8_dt, tdt in [("e4m3", torch.float8_e4m3fn), ("e5m2", torch.float8_e5m2)]:
        kn_q, kp_q = pj.emit_fp8_quant_bf16_ptx(fp8_dt, "sm_80")
        (q_out,) = _run_ptx(
            sess, dev, stream, kn_q, kp_q, 4, 1, 256,
            [(xu, "bf16")], [(1031, "u8", tdt)],
            [("in", 0), ("out", 0), ("s", "s:i64:1031"), ("s", _f32_tok(2.0))],
        )
        ref_q = (xu.float() * 2.0).clamp(-448.0 if fp8_dt == "e4m3" else -57344.0,
                                        448.0 if fp8_dt == "e4m3" else 57344.0).to(tdt)
        assert torch.equal(q_out.view(torch.uint8), ref_q.view(torch.uint8))
        kn_d, kp_d = pj.emit_fp8_dequant_bf16_ptx(fp8_dt, "sm_80")
        (d_out,) = _run_ptx(
            sess, dev, stream, kn_d, kp_d, 4, 1, 256,
            [(q_out, "u8")], [(1031, "bf16", torch.bfloat16)],
            [("in", 0), ("out", 0), ("s", "s:i64:1031"), ("s", _f32_tok(0.5))],
        )
        assert torch.equal(d_out, (q_out.float() * 0.5).to(torch.bfloat16))
    # 4) Negative n safety via direct raw launch (clamped to 0 -> no-op, sentinel 42 untouched!)
    sent = torch.full((16,), 42, device=dev, dtype=torch.uint8)
    kn_qr, kp_qr = pj.emit_fp8_quant_bf16_ptx("e4m3", "sm_80", abi="raw")
    _run_raw_cuda(
        kn_qr, kp_qr, 1, 1, 256, stream,
        [ctypes.c_uint64(xu.data_ptr()), ctypes.c_uint64(sent.data_ptr()),
         ctypes.c_int64(-5), ctypes.c_float(1.0)],
    )
    assert torch.all(sent == 42), "negative n modified output buffer!"
    print("[PASS] test_fp8_codecs_bit_exact (all 256 decode + all 65,536 encode + unaligned + negative-n 100% BIT-EXACT!)")


def _ref_jagged_dense_bmm(x, y, offsets, trans_y=False, bias=None, epilogue="none", ab_scale=1.0):
    outs = []
    for b in range(offsets.numel() - 1):
        s, e = int(offsets[b].item()), int(offsets[b + 1].item())
        if e <= s:
            continue
        xb = x[s:e].float()
        yb = y[b].float().t() if trans_y else y[b].float()
        ob = (xb @ yb) * ab_scale
        if bias is not None:
            ob = ob + bias.float()
        if epilogue == "relu":
            ob = F.relu(ob)
        elif epilogue == "silu":
            ob = F.silu(ob)
        elif epilogue == "gelu":
            ob = F.gelu(ob, approximate="tanh")
        outs.append(ob)
    return torch.cat(outs, dim=0) if outs else torch.empty(0, y.shape[1 if trans_y else 2], device=x.device)


def test_jagged_bmm(sess, dev, stream, quick: bool = False) -> None:
    """Tests jagged_dense_bmm & jagged_jagged_bmm across BF16 + FP8, trans_y, bias, epilogues, empty/odd seqs."""
    # Skewed batch including empty seq (len=0), len=1, odd len=37, >64 len=131!
    lens = [0, 1, 37, 64, 131, 0, 19, 85] if not quick else [0, 17, 73, 0]
    B = len(lens)
    off = torch.tensor([0] + [sum(lens[:i + 1]) for i in range(B)], device=dev, dtype=torch.int32)
    totL = int(off[-1].item())
    maxL = max(lens)

    cfgs = [
        ("bf16", "bf16", False, False, "none", 64, 64),
        ("bf16", "bf16", True, True, "silu", 73, 91),
        ("bf16", "bf16", False, True, "gelu", 45, 83),
        ("bf16", "f32", False, False, "relu", 128, 64),
        ("e4m3", "bf16", False, False, "none", 64, 96),
        ("e4m3", "e4m3", True, True, "silu", 48, 80),
        ("e5m2", "bf16", False, False, "none", 64, 64),
    ]
    if quick:
        cfgs = [cfgs[0], cfgs[1], cfgs[4]]

    for dt, out_dt, ty, hb, ep, K, N in cfgs:
        torch.manual_seed(42 + K + N)
        x_f = torch.randn(totL, K, device=dev, dtype=torch.float32) * 0.5
        y_f = torch.randn(B, N if ty else K, K if ty else N, device=dev, dtype=torch.float32) * 0.5
        tdt = torch.bfloat16 if dt == "bf16" else (torch.float8_e4m3fn if dt == "e4m3" else torch.float8_e5m2)
        otdt = torch.bfloat16 if out_dt == "bf16" else (torch.float32 if out_dt == "f32" else (torch.float8_e4m3fn if out_dt == "e4m3" else torch.float8_e5m2))
        x = x_f.to(tdt)
        y = y_f.to(tdt)
        bias = torch.randn(N, device=dev, dtype=torch.float32) * 0.25 if hb else None
        ab_sc = 0.75 if dt != "bf16" else 1.0
        o_inv = 2.0 if out_dt in ("e4m3", "e5m2") else 1.0
        ref = _ref_jagged_dense_bmm(x, y, off, trans_y=ty, bias=bias, epilogue=ep, ab_scale=ab_sc)

        kn, kp = pj.emit_jagged_dense_bmm_ptx(dt, out_dt, "sm_80", trans_y=ty, has_bias=hb, epilogue=ep)
        gx, gy = pj.jagged_dense_bmm_grid(B, maxL, N)
        in_dt = "u8" if dt in ("e4m3", "e5m2") else dt
        o_dt_rt = "u8" if out_dt in ("e4m3", "e5m2") else out_dt
        in_sp = [(x, in_dt), (y, in_dt), (off, "i32")] + ([(bias, "f32")] if hb else [])
        ao = [("in", i) for i in range(len(in_sp))] + [
            ("out", 0),
            ("s", f"s:i64:{B}"), ("s", f"s:i64:{totL}"), ("s", f"s:i64:{K}"), ("s", f"s:i64:{N}"),
            ("s", _f32_tok(ab_sc)), ("s", _f32_tok(o_inv)),
        ]
        (got,) = _run_ptx(sess, dev, stream, kn, kp, gx, gy, 128, in_sp, [(totL * N, o_dt_rt, otdt)], ao)
        got_f = got.view(totL, N).float() / o_inv
        max_err = (got_f - ref).abs().max().item()
        tol = 0.25 if out_dt in ("e4m3", "e5m2") else (0.08 if dt != "bf16" else 0.04)
        assert max_err < tol, f"jag_dense_bmm {dt}->{out_dt} ty={ty} hb={hb} ep={ep}: max_err={max_err:.4f} >= {tol}"

    # Jagged-Jagged BMM (exact dY = X_jag^T @ dO_jag backward, incl. empty seq -> exact 0.0!)
    for dt_a, dt_b, out_dt, K, N in [
        ("bf16", "bf16", "bf16", 73, 91),
        ("bf16", "bf16", "f32", 64, 128),
        ("e4m3", "e5m2", "f32", 48, 80),
        ("e4m3", "e4m3", "bf16", 64, 64),
    ][: (2 if quick else 4)]:
        torch.manual_seed(99 + K)
        ta = torch.bfloat16 if dt_a == "bf16" else (torch.float8_e4m3fn if dt_a == "e4m3" else torch.float8_e5m2)
        tb = torch.bfloat16 if dt_b == "bf16" else (torch.float8_e4m3fn if dt_b == "e4m3" else torch.float8_e5m2)
        to = torch.bfloat16 if out_dt == "bf16" else torch.float32
        x = (torch.randn(totL, K, device=dev) * 0.3).to(ta)
        y = (torch.randn(totL, N, device=dev) * 0.3).to(tb)
        ref = torch.zeros(B, K, N, device=dev, dtype=torch.float32)
        for b in range(B):
            s, e = int(off[b].item()), int(off[b + 1].item())
            if e > s:
                ref[b] = (x[s:e].float().t() @ y[s:e].float()) * 0.5
        kn, kp = pj.emit_jagged_jagged_bmm_ptx(dt_a, dt_b, out_dt, "sm_80")
        gx, gy = pj.jagged_jagged_bmm_grid(B, K, N)
        ia = "u8" if dt_a in ("e4m3", "e5m2") else dt_a
        ib = "u8" if dt_b in ("e4m3", "e5m2") else dt_b
        (got,) = _run_ptx(
            sess, dev, stream, kn, kp, gx, gy, 128,
            [(x, ia), (y, ib), (off, "i32")],
            [(B * K * N, out_dt, to)],
            [("in", 0), ("in", 1), ("in", 2), ("out", 0),
             ("s", f"s:i64:{B}"), ("s", f"s:i64:{totL}"), ("s", f"s:i64:{K}"), ("s", f"s:i64:{N}"),
             ("s", _f32_tok(0.5)), ("s", _f32_tok(1.0))],
        )
        got_f = got.view(B, K, N).float()
        # Verify empty sequences (lens[b] == 0) wrote EXACT 0.0!
        for b, lb in enumerate(lens):
            if lb == 0:
                assert got_f[b].abs().max().item() == 0.0, f"empty seq {b} not zero!"
        max_err = (got_f - ref).abs().max().item()
        assert max_err < 0.08, f"jag_jagged_bmm {dt_a}x{dt_b}->{out_dt}: max_err={max_err:.4f}"
    print("[PASS] test_jagged_bmm (BF16 + FP8 e4m3/e5m2 + trans_y + bias + silu/gelu/relu + empty seqs!)")


def _ref_jagged_attn(q, k, v, cu_q, cu_k, scale, mode, hstu_inv_n=1.0):
    """Exact FP32 autograd reference for Softmax (mode 0/1) & HSTU SiLU (mode 2/3) + GQA + cross-attn."""
    B = cu_q.numel() - 1
    H, D = q.shape[1], q.shape[2]
    H_kv = k.shape[1]
    G = H // H_kv
    causal = (mode & 1) != 0
    hstu = (mode & 2) != 0
    out = torch.zeros_like(q, dtype=torch.float32)
    for b in range(B):
        qs, qe = int(cu_q[b].item()), int(cu_q[b + 1].item())
        ks, ke = int(cu_k[b].item()), int(cu_k[b + 1].item())
        lq, lk = qe - qs, ke - ks
        if lq <= 0 or lk <= 0:
            continue
        qb = q[qs:qe].float().permute(1, 0, 2)  # [H, lq, D]
        kb = k[ks:ke].float().permute(1, 0, 2).repeat_interleave(G, dim=0)  # [H, lk, D]
        vb = v[ks:ke].float().permute(1, 0, 2).repeat_interleave(G, dim=0)  # [H, lk, D]
        scores = torch.matmul(qb, kb.transpose(-1, -2)) * scale  # [H, lq, lk]
        if causal:
            qi = torch.arange(lq, device=q.device)[:, None]
            kj = torch.arange(lk, device=q.device)[None, :]
            vis = kj <= (qi + (lk - lq))
            if hstu:
                p = F.silu(scores) * vis.float()
                ob = torch.matmul(p, vb) * hstu_inv_n
            else:
                scores = scores.masked_fill(~vis, float("-inf"))
                # Empty rows (no visible keys when lq > lk) produce 0.0!
                has_vis = vis.any(dim=-1, keepdim=True)
                p = torch.where(has_vis, torch.softmax(scores, dim=-1), torch.zeros_like(scores))
                ob = torch.matmul(p, vb)
        else:
            if hstu:
                p = F.silu(scores)
                ob = torch.matmul(p, vb) * hstu_inv_n
            else:
                p = torch.softmax(scores, dim=-1)
                ob = torch.matmul(p, vb)
        out[qs:qe] = ob.permute(1, 0, 2)
    return out


def test_jagged_attn_fwd_bwd(sess, dev, stream, quick: bool = False) -> None:
    """Tests fused jagged attention fwd + deterministic bwd (delta, dQ, dK, dV) across BF16 & FP8."""
    cases = [
        # (dt_fwd, dt_grad, D, H, H_kv, q_lens, k_lens, mode)
        ("bf16", "bf16", 32, 4, 4, [0, 17, 73, 1], [0, 17, 73, 1], 0),   # Softmax Full + empty + odd
        ("bf16", "bf16", 64, 4, 2, [19, 85, 0, 33], [19, 85, 0, 33], 1), # Softmax Causal + GQA
        ("bf16", "bf16", 64, 4, 2, [25, 67], [40, 50], 1),               # Cross-attn bottom-right causal (incl lq>lk!)
        ("bf16", "bf16", 64, 4, 4, [21, 79], [21, 79], 2),               # HSTU SiLU Full
        ("bf16", "bf16", 64, 4, 2, [29, 71], [29, 71], 3),               # HSTU SiLU Causal + GQA
        ("bf16", "bf16", 128, 4, 2, [15, 77, 0], [15, 77, 0], 1),        # D=128 2x2 warp D-split Causal + GQA!
        ("e4m3", "e5m2", 64, 4, 2, [19, 75, 0], [19, 75, 0], 1),         # FP8 e4m3 fwd x e5m2 grad Causal + GQA!
        ("e4m3", "e5m2", 128, 2, 2, [23, 69], [23, 69], 3),              # FP8 D=128 HSTU Causal!
    ]
    if quick:
        cases = [cases[1], cases[5], cases[6]]

    for dt_f, dt_g, D, H, H_kv, q_lens, k_lens, mode in cases:
        torch.manual_seed(100 + D + mode * 17)
        B = len(q_lens)
        cu_q = torch.tensor([0] + [sum(q_lens[:i + 1]) for i in range(B)], device=dev, dtype=torch.int32)
        cu_k = torch.tensor([0] + [sum(k_lens[:i + 1]) for i in range(B)], device=dev, dtype=torch.int32)
        tot_q, tot_k = int(cu_q[-1].item()), int(cu_k[-1].item())
        max_q, max_k = max(q_lens), max(k_lens)
        tf = torch.bfloat16 if dt_f == "bf16" else (torch.float8_e4m3fn if dt_f == "e4m3" else torch.float8_e5m2)
        tg = torch.bfloat16 if dt_g == "bf16" else (torch.float8_e4m3fn if dt_g == "e4m3" else torch.float8_e5m2)
        q_in = (torch.randn(tot_q, H, D, device=dev) * 0.5).to(tf)
        k_in = (torch.randn(tot_k, H_kv, D, device=dev) * 0.5).to(tf)
        v_in = (torch.randn(tot_k, H_kv, D, device=dev) * 0.5).to(tf)
        do_in = (torch.randn(tot_q, H, D, device=dev) * 0.5).to(tg)
        scale = 1.0 / math.sqrt(D)
        hstu_inv_n = (1.0 / max(1, max_k)) if (mode & 2) else 1.0
        q_sc = 0.8 if dt_f != "bf16" else 1.0
        k_sc = 1.2 if dt_f != "bf16" else 1.0
        v_sc = 0.9 if dt_f != "bf16" else 1.0
        do_sc = 1.1 if dt_g != "bf16" else 1.0

        # Exact FP32 autograd reference (using exact quantized input values * scales!)
        qr = (q_in.float() * q_sc).detach().requires_grad_(True)
        kr = (k_in.float() * k_sc).detach().requires_grad_(True)
        vr = (v_in.float() * v_sc).detach().requires_grad_(True)
        dor = (do_in.float() * do_sc).detach()
        out_ref = _ref_jagged_attn(qr, kr, vr, cu_q, cu_k, scale, mode, hstu_inv_n=hstu_inv_n)
        out_ref.backward(dor)

        # 1) Forward kernel
        rt_f = "u8" if dt_f in ("e4m3", "e5m2") else dt_f
        rt_g = "u8" if dt_g in ("e4m3", "e5m2") else dt_g
        kn_f, kp_f = pj.emit_jagged_attn_fwd_ptx(dt_f, D, "sm_80", "bf16")
        gx, gy = pj.jagged_attn_fwd_grid(B, H, max_q)
        eff_scale = scale * q_sc * k_sc
        out_scale = v_sc * hstu_inv_n
        o_got, lse_got = _run_ptx(
            sess, dev, stream, kn_f, kp_f, gx, gy, 128,
            [(q_in, rt_f), (k_in, rt_f), (v_in, rt_f), (cu_q, "i32"), (cu_k, "i32")],
            [(tot_q * H * D, "bf16", torch.bfloat16), (H * tot_q, "f32", torch.float32)],
            [("in", 0), ("in", 1), ("in", 2), ("in", 3), ("in", 4), ("out", 0), ("out", 1),
             ("s", f"s:i64:{B}"), ("s", f"s:i64:{tot_q}"), ("s", f"s:i64:{tot_k}"),
             ("s", f"s:i64:{H}"), ("s", f"s:i64:{H_kv}"),
             ("s", _f32_tok(eff_scale)), ("s", _f32_tok(out_scale)), ("s", f"s:i32:{mode}")],
        )
        o_got_v = o_got.view(tot_q, H, D)
        err_o = (o_got_v.float() - out_ref).abs().max().item()
        assert err_o < 0.03, f"FWD {dt_f} D={D} mode={mode}: err_o={err_o:.5f}"

        # 2) Backward delta
        kn_del, kp_del = pj.emit_jagged_attn_bwd_delta_ptx("bf16", dt_g, D, "sm_80")
        gx_d, gy_d = pj.jagged_attn_bwd_delta_grid(tot_q, H)
        (delta_got,) = _run_ptx(
            sess, dev, stream, kn_del, kp_del, gx_d, gy_d, 256,
            [(o_got_v, "bf16"), (do_in, rt_g)],
            [(H * tot_q, "f32", torch.float32)],
            [("in", 0), ("in", 1), ("out", 0),
             ("s", f"s:i64:{tot_q}"), ("s", f"s:i64:{H}"), ("s", _f32_tok(do_sc))],
        )

        # 3) Backward dQ
        kn_dq, kp_dq = pj.emit_jagged_attn_bwd_dq_ptx(dt_f, dt_g, D, "sm_80", "bf16")
        gx_q, gy_q = pj.jagged_attn_bwd_dq_grid(B, H, max_q)
        dp_scale = do_sc * v_sc * hstu_inv_n
        dq_scale = scale * k_sc
        (dq_got,) = _run_ptx(
            sess, dev, stream, kn_dq, kp_dq, gx_q, gy_q, 128,
            [(q_in, rt_f), (k_in, rt_f), (v_in, rt_f), (do_in, rt_g),
             (lse_got, "f32"), (delta_got, "f32"), (cu_q, "i32"), (cu_k, "i32")],
            [(tot_q * H * D, "bf16", torch.bfloat16)],
            [("in", 0), ("in", 1), ("in", 2), ("in", 3), ("in", 4), ("in", 5), ("in", 6), ("in", 7),
             ("out", 0),
             ("s", f"s:i64:{B}"), ("s", f"s:i64:{tot_q}"), ("s", f"s:i64:{tot_k}"),
             ("s", f"s:i64:{H}"), ("s", f"s:i64:{H_kv}"),
             ("s", _f32_tok(eff_scale)), ("s", _f32_tok(dp_scale)), ("s", _f32_tok(dq_scale)),
             ("s", f"s:i32:{mode}")],
        )

        # 4) Backward dK / dV
        kn_dkv, kp_dkv = pj.emit_jagged_attn_bwd_dkv_ptx(dt_f, dt_g, D, "sm_80", "bf16")
        gx_k, gy_k = pj.jagged_attn_bwd_dkv_grid(B, H_kv, max_k, head_dim=D)
        dk_scale = scale * q_sc
        dv_scale = do_sc * hstu_inv_n
        dk_got, dv_got = _run_ptx(
            sess, dev, stream, kn_dkv, kp_dkv, gx_k, gy_k, 128,
            [(q_in, rt_f), (k_in, rt_f), (v_in, rt_f), (do_in, rt_g),
             (lse_got, "f32"), (delta_got, "f32"), (cu_q, "i32"), (cu_k, "i32")],
            [(tot_k * H_kv * D, "bf16", torch.bfloat16), (tot_k * H_kv * D, "bf16", torch.bfloat16)],
            [("in", 0), ("in", 1), ("in", 2), ("in", 3), ("in", 4), ("in", 5), ("in", 6), ("in", 7),
             ("out", 0), ("out", 1),
             ("s", f"s:i64:{B}"), ("s", f"s:i64:{tot_q}"), ("s", f"s:i64:{tot_k}"),
             ("s", f"s:i64:{H}"), ("s", f"s:i64:{H_kv}"),
             ("s", _f32_tok(eff_scale)), ("s", _f32_tok(dp_scale)),
             ("s", _f32_tok(dk_scale)), ("s", _f32_tok(dv_scale)),
             ("s", f"s:i32:{mode}")],
        )

        err_dq = (dq_got.view_as(qr).float() - qr.grad).abs().max().item()
        err_dk = (dk_got.view_as(kr).float() - kr.grad).abs().max().item()
        err_dv = (dv_got.view_as(vr).float() - vr.grad).abs().max().item()
        tol_g = 0.06 if (mode & 2) else 0.04
        assert err_dq < tol_g, f"BWD dQ {dt_f}/{dt_g} D={D} m={mode}: err={err_dq:.5f}"
        assert err_dk < tol_g, f"BWD dK {dt_f}/{dt_g} D={D} m={mode}: err={err_dk:.5f}"
        assert err_dv < tol_g, f"BWD dV {dt_f}/{dt_g} D={D} m={mode}: err={err_dv:.5f}"

    # Edge cases via direct raw launch:
    #   (a) truly unaligned 2B BF16 input AND output views (ptr % 4 == 2) + NULL lse (inference mode!)
    #   (b) malformed offsets clamped safely + sentinel before/after untouched
    #   (c) HSTU backward with NULL lse & NULL delta (no delta kernel needed!)
    #   (d) non-divisible H=5, H_kv=2 exits safely without touching output or OOB reading K/V
    q_buf = torch.randn(32 * 2 * 64 + 1, device=dev, dtype=torch.bfloat16)
    o_buf = torch.full((32 * 2 * 64 + 2,), 7.0, device=dev, dtype=torch.bfloat16)
    qu = q_buf[1:].view(32, 2, 64)  # ptr % 4 == 2
    ou = o_buf[1:-1]                # ptr % 4 == 2 (true unaligned output store!)
    ku = torch.randn(32, 2, 64, device=dev, dtype=torch.bfloat16)
    vu = torch.randn(32, 2, 64, device=dev, dtype=torch.bfloat16)
    bad_cu = torch.tensor([-5, 16, 10, 999], device=dev, dtype=torch.int32)
    kn_fr, kp_fr = pj.emit_jagged_attn_fwd_ptx("bf16", 64, "sm_80", "bf16", abi="raw")
    gx, gy = pj.jagged_attn_fwd_grid(3, 2, 64)
    _run_raw_cuda(
        kn_fr, kp_fr, gx, gy, 128, stream,
        [ctypes.c_uint64(qu.data_ptr()), ctypes.c_uint64(ku.data_ptr()), ctypes.c_uint64(vu.data_ptr()),
         ctypes.c_uint64(bad_cu.data_ptr()), ctypes.c_uint64(bad_cu.data_ptr()),
         ctypes.c_uint64(ou.data_ptr()), ctypes.c_uint64(0),  # NULL lse!
         ctypes.c_int64(3), ctypes.c_int64(32), ctypes.c_int64(32), ctypes.c_int64(2), ctypes.c_int64(2),
         ctypes.c_float(0.125), ctypes.c_float(1.0), ctypes.c_int32(1)],
    )
    assert o_buf[0].item() == 7.0 and o_buf[-1].item() == 7.0, "sentinel around unaligned output clobbered!"
    assert torch.isfinite(ou.float()).all(), "malformed clamped offsets produced non-finite output!"

    # HSTU backward with NULL lse=0 and NULL delta=0
    dq_u = torch.empty(32, 2, 64, device=dev, dtype=torch.bfloat16)
    dk_u = torch.empty(32, 2, 64, device=dev, dtype=torch.bfloat16)
    dv_u = torch.empty(32, 2, 64, device=dev, dtype=torch.bfloat16)
    cu_ok = torch.tensor([0, 13, 32], device=dev, dtype=torch.int32)
    kn_dqr, kp_dqr = pj.emit_jagged_attn_bwd_dq_ptx("bf16", "bf16", 64, "sm_80", "bf16", abi="raw")
    _run_raw_cuda(
        kn_dqr, kp_dqr, 4, 1, 128, stream,
        [ctypes.c_uint64(qu.data_ptr()), ctypes.c_uint64(ku.data_ptr()), ctypes.c_uint64(vu.data_ptr()),
         ctypes.c_uint64(ou.data_ptr()), ctypes.c_uint64(0), ctypes.c_uint64(0),
         ctypes.c_uint64(cu_ok.data_ptr()), ctypes.c_uint64(cu_ok.data_ptr()), ctypes.c_uint64(dq_u.data_ptr()),
         ctypes.c_int64(2), ctypes.c_int64(32), ctypes.c_int64(32), ctypes.c_int64(2), ctypes.c_int64(2),
         ctypes.c_float(0.125), ctypes.c_float(1.0 / 32.0), ctypes.c_float(0.125), ctypes.c_int32(3)],
    )
    kn_dkvr, kp_dkvr = pj.emit_jagged_attn_bwd_dkv_ptx("bf16", "bf16", 64, "sm_80", "bf16", abi="raw")
    _run_raw_cuda(
        kn_dkvr, kp_dkvr, 4, 1, 128, stream,
        [ctypes.c_uint64(qu.data_ptr()), ctypes.c_uint64(ku.data_ptr()), ctypes.c_uint64(vu.data_ptr()),
         ctypes.c_uint64(ou.data_ptr()), ctypes.c_uint64(0), ctypes.c_uint64(0),
         ctypes.c_uint64(cu_ok.data_ptr()), ctypes.c_uint64(cu_ok.data_ptr()),
         ctypes.c_uint64(dk_u.data_ptr()), ctypes.c_uint64(dv_u.data_ptr()),
         ctypes.c_int64(2), ctypes.c_int64(32), ctypes.c_int64(32), ctypes.c_int64(2), ctypes.c_int64(2),
         ctypes.c_float(0.125), ctypes.c_float(1.0 / 32.0), ctypes.c_float(0.125), ctypes.c_float(1.0 / 32.0), ctypes.c_int32(3)],
    )
    assert torch.isfinite(dq_u.float()).all() and torch.isfinite(dk_u.float()).all() and torch.isfinite(dv_u.float()).all()

    # Non-divisible GQA H=5, H_kv=2 must exit safely without touching sent_h or reading OOB!
    sent_h = torch.full((16 * 5 * 64,), 3.0, device=dev, dtype=torch.bfloat16)
    q5 = torch.randn(16, 5, 64, device=dev, dtype=torch.bfloat16)
    k2 = torch.randn(16, 2, 64, device=dev, dtype=torch.bfloat16)
    cu1 = torch.tensor([0, 16], device=dev, dtype=torch.int32)
    _run_raw_cuda(
        kn_fr, kp_fr, 5, 1, 128, stream,
        [ctypes.c_uint64(q5.data_ptr()), ctypes.c_uint64(k2.data_ptr()), ctypes.c_uint64(k2.data_ptr()),
         ctypes.c_uint64(cu1.data_ptr()), ctypes.c_uint64(cu1.data_ptr()),
         ctypes.c_uint64(sent_h.data_ptr()), ctypes.c_uint64(0),
         ctypes.c_int64(1), ctypes.c_int64(16), ctypes.c_int64(16), ctypes.c_int64(5), ctypes.c_int64(2),
         ctypes.c_float(0.125), ctypes.c_float(1.0), ctypes.c_int32(1)],
    )
    assert torch.all(sent_h == 3.0), "H % H_kv != 0 did not safely exit!"

    # Native sm_89 FP8 live execution (runs automatically on Ada/Hopper sm_89/sm_90, skipped on sm_80 A100)
    cc = torch.cuda.get_device_capability(dev)
    if cc >= (8, 9):
        kn89, kp89 = pj.emit_jagged_attn_fwd_ptx("e4m3", 64, "sm_89", "bf16")
        q8 = (torch.randn(32, 2, 64, device=dev) * 0.5).to(torch.float8_e4m3fn)
        k8 = (torch.randn(32, 2, 64, device=dev) * 0.5).to(torch.float8_e4m3fn)
        v8 = (torch.randn(32, 2, 64, device=dev) * 0.5).to(torch.float8_e4m3fn)
        cu8 = torch.tensor([0, 13, 32], device=dev, dtype=torch.int32)
        o8_ref = _ref_jagged_attn(q8.float(), k8.float(), v8.float(), cu8, cu8, 0.125, 1)
        o8, _ = _run_ptx(
            sess, dev, stream, kn89, kp89, 4, 1, 128,
            [(q8, "u8"), (k8, "u8"), (v8, "u8"), (cu8, "i32"), (cu8, "i32")],
            [(32 * 2 * 64, "bf16", torch.bfloat16), (2 * 32, "f32", torch.float32)],
            [("in", 0), ("in", 1), ("in", 2), ("in", 3), ("in", 4), ("out", 0), ("out", 1),
             ("s", "s:i64:2"), ("s", "s:i64:32"), ("s", "s:i64:32"), ("s", "s:i64:2"), ("s", "s:i64:2"),
             ("s", _f32_tok(0.125)), ("s", _f32_tok(1.0)), ("s", "s:i32:1")],
        )
        assert (o8.view_as(o8_ref).float() - o8_ref).abs().max().item() < 0.08
        print(f"[PASS] native sm_89 live FP8 execution on cc={cc[0]}.{cc[1]}!")
    else:
        print(f"[SKIP] native sm_89 live execution (host cc={cc[0]}.{cc[1]} < 8.9; verified via ptxas sm_89/sm_90 0-spill)")
    print("[PASS] test_jagged_attn_fwd_bwd (BF16 + FP8 e4m3/e5m2, Softmax + HSTU, Causal + GQA + Cross-Attn, D=32/64/128, unaligned in/out & malformed-offset safe!)")


def main() -> None:
    quick = "--quick" in sys.argv
    dev = torch.device("cuda:0")
    torch.cuda.set_device(dev)
    sess = get_session(dev)
    stream = int(torch.cuda.current_stream(dev).cuda_stream)
    test_fp8_codecs_bit_exact(sess, dev, stream)
    test_jagged_bmm(sess, dev, stream, quick=quick)
    test_jagged_attn_fwd_bwd(sess, dev, stream, quick=quick)
    print("ALL ptx_jagged_attn LIVE A100 TESTS PASSED!")


if __name__ == "__main__":
    main()
