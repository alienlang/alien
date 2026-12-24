#!/usr/bin/env python3
"""bench/ml/bench_h100_oss_frameworks_pt_ref.py -- Public PyPI OSS PyTorch Rival & Float64 Op-Oracle for Wave B.

Benchmark-rival exemption only (zero Alien execution). Verifies all Wave B W8A16, BF16,
WGMMA, and W4A16 standalone per-kernel op-oracles in true torch.float64 + bitwise uint16
under python3 -I -O, generates shared-layer fixed-KV fixtures for Llama-3 {1B, 3B, 8B} x
{bf16, w8a16, w4a16} x {s128, s512, b1, b8, b32}, and executes verbatim public PyPI PyTorch
CUDA Graph comparators:
  - bf16:  pytorch_native_cg, pytorch_compile_cg
  - w8a16: pytorch_native_cg, pytorch_dequant_mm_cg, pytorch_gptfast_postscale_cg
  - w4a16: pytorch_native_cg, pytorch_dequant_mm_cg, pytorch_int4pack_compile_cg (decode)
"""

import argparse
import hashlib
import json
import math
import os
import statistics
import sys
import time

import numpy as np
import torch
import torch.nn.functional as F

MODELS = {
    "llama3_1b": {"L": 16, "D": 2048, "Hq": 32, "Hkv": 8, "Dh": 64, "FFN": 8192},
    "llama3_3b": {"L": 28, "D": 3072, "Hq": 24, "Hkv": 8, "Dh": 128, "FFN": 8192},
    "llama3_8b": {"L": 32, "D": 4096, "Hq": 32, "Hkv": 8, "Dh": 128, "FFN": 14336},
}

CELLS = {
    "s128": ("prefill", 1, 128),
    "s512": ("prefill", 1, 512),
    "b1":   ("decode",  1,  64),
    "b8":   ("decode",  8,  64),
    "b32":  ("decode", 32,  64),
}


def sha256_file(path: str) -> str:
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def write_bin(path: str, t: torch.Tensor) -> None:
    os.makedirs(os.path.dirname(path), exist_ok=True)
    tc = t.detach().contiguous().cpu()
    if tc.dtype == torch.bfloat16:
        raw = tc.view(torch.uint16).numpy().tobytes()
    else:
        raw = tc.numpy().tobytes()
    with open(path, "wb") as f:
        f.write(raw)


def read_bin(path: str, shape, dtype: torch.dtype, device: str = "cuda") -> torch.Tensor:
    with open(path, "rb") as f:
        raw = f.read()
    if dtype == torch.bfloat16:
        arr = np.frombuffer(raw, dtype=np.uint16).copy()
        return torch.from_numpy(arr).view(torch.bfloat16).reshape(shape).to(device)
    np_dt = {
        torch.float32: np.float32,
        torch.int32: np.int32,
        torch.int8: np.int8,
        torch.uint8: np.uint8,
        torch.uint32: np.uint32,
    }[dtype]
    arr = np.frombuffer(raw, dtype=np_dt).copy()
    return torch.from_numpy(arr).reshape(shape).to(device)


def make_w4_pair(in_f: int, out_f: int, seed: int):
    g = torch.Generator(device="cpu").manual_seed(seed)
    w = torch.randn((out_f, in_f), generator=g, dtype=torch.float32) * (0.5 / math.sqrt(in_f))
    grp = 128
    wg = w.view(out_f, in_f // grp, grp)
    sc = (wg.abs().amax(dim=-1) / 7.0).clamp(min=1e-6).to(torch.bfloat16)
    q = torch.round(wg / sc.float().unsqueeze(-1)).clamp(-8, 7).to(torch.int32)
    qu = (q + 8).view(out_f, in_f // 8, 8).to(torch.int64)
    packed = torch.zeros((out_f, in_f // 8), dtype=torch.int64)
    for b in range(8):
        packed |= (qu[:, :, b] & 0xF) << (4 * b)
    wq = packed.to(torch.uint32)
    return wq, sc


def make_w8_pair(in_f: int, out_f: int, seed: int):
    g = torch.Generator(device="cpu").manual_seed(seed)
    w = torch.randn((out_f, in_f), generator=g, dtype=torch.float32) * (0.5 / math.sqrt(in_f))
    sc = (w.abs().amax(dim=-1) / 127.0).clamp(min=1e-6).to(torch.bfloat16)
    q = torch.round(w / sc.float().unsqueeze(-1)).clamp(-127, 127).to(torch.int8)
    return q, sc


def pt_dequant_w4_bf16(wq_u32: torch.Tensor, sc_bf16: torch.Tensor) -> torch.Tensor:
    out_f, k8 = wq_u32.shape
    k = k8 * 8
    w_i32 = wq_u32.view(torch.int32)
    shifts = torch.arange(0, 32, 4, device=wq_u32.device, dtype=torch.int32)
    qu = ((w_i32.unsqueeze(-1) >> shifts) & 0xF).reshape(out_f, k // 128, 128)
    return ((qu - 8).to(torch.bfloat16) * sc_bf16.unsqueeze(-1)).reshape(out_f, k).contiguous()


def w4_to_int4pack(wq_u32: torch.Tensor, sc_bf16: torch.Tensor):
    out_f, k8 = wq_u32.shape
    k = k8 * 8
    w_i32 = wq_u32.view(torch.int32)
    shifts = torch.arange(0, 32, 4, device=wq_u32.device, dtype=torch.int32)
    qu = ((w_i32.unsqueeze(-1) >> shifts) & 0xF).reshape(out_f, k)
    q_u8 = (((qu[:, 0::2] & 0xF) << 4) | (qu[:, 1::2] & 0xF)).to(torch.uint8).contiguous()
    w_pack = torch._convert_weight_to_int4pack(q_u8, 8)
    sc_t = sc_bf16.transpose(0, 1).contiguous()
    sz = torch.stack([sc_t, torch.zeros_like(sc_t)], dim=-1).contiguous()
    return w_pack, sz


def ref_w8_linear(x_bf16, wq_i8, sc_bf16, res_bf16=None):
    w_bf = wq_i8.to(torch.bfloat16) * sc_bf16.unsqueeze(1)
    acc = (x_bf16.to(torch.float64) @ w_bf.to(torch.float64).t()).to(torch.bfloat16)
    if res_bf16 is not None:
        return (acc.to(torch.float64) + res_bf16.to(torch.float64)).to(torch.bfloat16)
    return acc


def ref_bf16_linear(x_bf16, w_bf16, res_bf16=None):
    acc = (x_bf16.to(torch.float64) @ w_bf16.to(torch.float64).t()).to(torch.bfloat16)
    if res_bf16 is not None:
        return (acc.to(torch.float64) + res_bf16.to(torch.float64)).to(torch.bfloat16)
    return acc


def ref_swiglu(g_bf16, u_bf16):
    g64 = g_bf16.to(torch.float64)
    u64 = u_bf16.to(torch.float64)
    return ((g64 / (1.0 + torch.exp(-g64))) * u64).to(torch.bfloat16)


def check_parity(got: torch.Tensor, ref: torch.Tensor, label: str,
                 min_cos: float = 0.9999, max_rel_l2: float = 0.005,
                 bitwise_exact: bool = False):
    if bitwise_exact:
        gu = got.detach().contiguous().cpu().view(torch.uint16)
        ru = ref.detach().contiguous().cpu().view(torch.uint16)
        n_diff = int((gu != ru).sum().item())
        if n_diff != 0:
            raise AssertionError(f"[FAIL] {label}: bitwise mismatch n_diff={n_diff}")
        print(f"  [PASS] {label:26s} BITWISE_EXACT (uint16 diff=0)", flush=True)
        return
    g = got.detach().float().cpu().reshape(-1).double()
    r = ref.detach().float().cpu().reshape(-1).double()
    if not torch.isfinite(g).all().item():
        raise AssertionError(f"[FAIL] {label}: non-finite in got")
    if not torch.isfinite(r).all().item():
        raise AssertionError(f"[FAIL] {label}: non-finite in ref")
    diff = (g - r).norm().item()
    rn = r.norm().item()
    gn = g.norm().item()
    if rn == 0.0 and gn == 0.0:
        cos, rel = 1.0, 0.0
    else:
        cos = float(torch.dot(g, r).item() / max(gn * rn, 1e-30))
        rel = float(diff / max(rn, 1e-30))
    max_abs = float((g - r).abs().max().item())
    ok = (cos >= min_cos) and (rel <= max_rel_l2)
    tag = "PASS" if ok else "FAIL"
    print(f"  [{tag}] {label:26s} cos={cos:.6f} rel_l2={rel:.6f} max_abs={max_abs:.6e}", flush=True)
    if not ok:
        raise AssertionError(f"{label} parity failed: cos={cos}, rel_l2={rel}")


def gen_op_fixtures(fix_dir: str):
    os.makedirs(fix_dir, exist_ok=True)
    g = torch.Generator(device="cpu").manual_seed(777)

    # 1. W8 M=1 (K=384, odd N=33, residual cancel, extreme 2^120 overflow, fused SwiGLU)
    wq1, sc1 = make_w8_pair(384, 33, 101)
    x1 = torch.randn((1, 384), generator=g, dtype=torch.bfloat16)
    r1 = torch.randn((1, 33), generator=g, dtype=torch.bfloat16)
    write_bin(f"{fix_dir}/w8_m1_x.bin", x1)
    write_bin(f"{fix_dir}/w8_m1_wq.bin", wq1)
    write_bin(f"{fix_dir}/w8_m1_sc.bin", sc1)
    write_bin(f"{fix_dir}/w8_m1_res.bin", r1)

    # Extreme overflow: X=2^120, W=127, K=4096, sc=2^-120 -> finite 127*4096
    write_bin(f"{fix_dir}/w8_ov_x.bin", torch.full((1, 4096), float(2.0 ** 120), dtype=torch.bfloat16))
    write_bin(f"{fix_dir}/w8_ov_wq.bin", torch.full((16, 4096), 127, dtype=torch.int8))
    write_bin(f"{fix_dir}/w8_ov_sc.bin", torch.full((16,), float(2.0 ** -120), dtype=torch.bfloat16))

    # K=16, N=1, M=3, scale=+Inf and -Inf (must NOT evaluate 0*Inf=NaN)
    write_bin(f"{fix_dir}/w8_inf_x.bin", torch.ones((3, 16), dtype=torch.bfloat16))
    write_bin(f"{fix_dir}/w8_inf_wq.bin", torch.ones((1, 16), dtype=torch.int8))
    write_bin(f"{fix_dir}/w8_inf_sc_pos.bin", torch.tensor([float("inf")], dtype=torch.bfloat16))
    write_bin(f"{fix_dir}/w8_inf_sc_neg.bin", torch.tensor([float("-inf")], dtype=torch.bfloat16))

    # W8 M=1 fused SwiGLU (FFN=33, K=384)
    wqs, scs = make_w8_pair(384, 66, 102)
    write_bin(f"{fix_dir}/w8_sw_wq.bin", wqs)
    write_bin(f"{fix_dir}/w8_sw_sc.bin", scs)

    # W8 BM8 (M=8, N=33, K=512, SK=4) + BM32 (M=35, N=33, K=16 & K=384)
    wq8, sc8 = make_w8_pair(512, 33, 103)
    x8 = torch.randn((8, 512), generator=g, dtype=torch.bfloat16)
    r8 = torch.randn((8, 33), generator=g, dtype=torch.bfloat16)
    write_bin(f"{fix_dir}/w8_bm8_x.bin", x8)
    write_bin(f"{fix_dir}/w8_bm8_wq.bin", wq8)
    write_bin(f"{fix_dir}/w8_bm8_sc.bin", sc8)
    write_bin(f"{fix_dir}/w8_bm8_res.bin", r8)

    wq32k16, sc32k16 = make_w8_pair(16, 33, 104)
    x35k16 = torch.randn((35, 16), generator=g, dtype=torch.bfloat16)
    write_bin(f"{fix_dir}/w8_k16_x.bin", x35k16)
    write_bin(f"{fix_dir}/w8_k16_wq.bin", wq32k16)
    write_bin(f"{fix_dir}/w8_k16_sc.bin", sc32k16)

    wq35, sc35 = make_w8_pair(384, 33, 105)
    x35 = torch.randn((35, 384), generator=g, dtype=torch.bfloat16)
    r35 = torch.randn((35, 33), generator=g, dtype=torch.bfloat16)
    write_bin(f"{fix_dir}/w8_m35_x.bin", x35)
    write_bin(f"{fix_dir}/w8_m35_wq.bin", wq35)
    write_bin(f"{fix_dir}/w8_m35_sc.bin", sc35)
    write_bin(f"{fix_dir}/w8_m35_res.bin", r35)

    # W8 & BF16 WGMMA 128x128 (M=128, N=256, K=512, SK=4)
    wqwg, scwg = make_w8_pair(512, 256, 106)
    xwg = torch.randn((128, 512), generator=g, dtype=torch.bfloat16)
    rwg = torch.randn((128, 256), generator=g, dtype=torch.bfloat16)
    wbfwg = (torch.randn((256, 512), generator=g, dtype=torch.float32) * (0.5 / math.sqrt(512))).to(torch.bfloat16)
    write_bin(f"{fix_dir}/wg_x.bin", xwg)
    write_bin(f"{fix_dir}/wg_res.bin", rwg)
    write_bin(f"{fix_dir}/w8_wg_wq.bin", wqwg)
    write_bin(f"{fix_dir}/w8_wg_sc.bin", scwg)
    write_bin(f"{fix_dir}/bf_wg_w.bin", wbfwg)

    # BF16 M=1 (N=33, K=384) + SwiGLU (FFN=33, K=384) + BM8 (M=8, N=33, K=512) + BM32 (M=35, N=33, K=384)
    wbf1 = (torch.randn((33, 384), generator=g, dtype=torch.float32) * (0.5 / math.sqrt(384))).to(torch.bfloat16)
    wbfsw = (torch.randn((66, 384), generator=g, dtype=torch.float32) * (0.5 / math.sqrt(384))).to(torch.bfloat16)
    wbf8 = (torch.randn((33, 512), generator=g, dtype=torch.float32) * (0.5 / math.sqrt(512))).to(torch.bfloat16)
    write_bin(f"{fix_dir}/bf_m1_w.bin", wbf1)
    write_bin(f"{fix_dir}/bf_sw_w.bin", wbfsw)
    write_bin(f"{fix_dir}/bf_bm8_w.bin", wbf8)

    # W8 dequant (all 256 signed int8 values [-128..127] across 16 rows x 16 cols) + nslice/kslice
    all256 = torch.arange(-128, 128, dtype=torch.int8).reshape(16, 16)
    sc256 = torch.linspace(-2.5, 3.25, 16, dtype=torch.bfloat16)
    write_bin(f"{fix_dir}/w8_deq_wq.bin", all256)
    write_bin(f"{fix_dir}/w8_deq_sc.bin", sc256)
    wq_sl, sc_sl = make_w8_pair(64, 16, 107)
    write_bin(f"{fix_dir}/w8_sl_wq.bin", wq_sl)
    write_bin(f"{fix_dir}/w8_sl_sc.bin", sc_sl)

    # Turbo v5 RMSNorm + Add+RMSNorm (D=2048, D=3072, D=4096)
    for d_sz in (2048, 3072, 4096):
        write_bin(f"{fix_dir}/rms_x_{d_sz}.bin", torch.randn((4, d_sz), generator=g, dtype=torch.bfloat16))
        write_bin(f"{fix_dir}/rms_p_{d_sz}.bin", torch.randn((4, d_sz), generator=g, dtype=torch.bfloat16))
        write_bin(f"{fix_dir}/rms_w_{d_sz}.bin", (torch.randn((d_sz,), generator=g, dtype=torch.float32) * 0.25 + 1.0).to(torch.bfloat16))

    # Turbo v5 FlashDecode fast/gqa (Dh=64 G=4 & Dh=128 G=3) + sm_90a FA3 prefill (S=128)
    for dh, hq, hkv in ((64, 8, 2), (128, 6, 2)):
        qkv_d = (hq + 2 * hkv) * dh
        write_bin(f"{fix_dir}/fd_qkv_d{dh}.bin", (torch.randn((2, qkv_d), generator=g, dtype=torch.float32) * 0.3).to(torch.bfloat16))
        write_bin(f"{fix_dir}/fd_kc_d{dh}.bin", (torch.randn((2, hkv, 64, dh), generator=g, dtype=torch.float32) * 0.3).to(torch.bfloat16))
        write_bin(f"{fix_dir}/fd_vc_d{dh}.bin", (torch.randn((2, hkv, 64, dh), generator=g, dtype=torch.float32) * 0.3).to(torch.bfloat16))
        inv = 1.0 / (500000.0 ** (torch.arange(0, dh, 2, dtype=torch.float64) / dh))
        ang = torch.outer(torch.arange(128, dtype=torch.float64), inv)
        write_bin(f"{fix_dir}/fd_cos_d{dh}.bin", torch.cos(ang).to(torch.float32))
        write_bin(f"{fix_dir}/fd_sin_d{dh}.bin", torch.sin(ang).to(torch.float32))
        write_bin(f"{fix_dir}/fa_q_d{dh}.bin", (torch.randn((128, hq * dh), generator=g, dtype=torch.float32) * 0.3).to(torch.bfloat16))
        write_bin(f"{fix_dir}/fa_k_d{dh}.bin", (torch.randn((128, hkv * dh), generator=g, dtype=torch.float32) * 0.3).to(torch.bfloat16))
        write_bin(f"{fix_dir}/fa_v_d{dh}.bin", (torch.randn((128, hkv * dh), generator=g, dtype=torch.float32) * 0.3).to(torch.bfloat16))

    # Extreme-range RMSNorm (2^64 overflow, 2^-80 underflow, zero-row W=+Inf), slow-path D=4112 Add+RMSNorm, and FA3 -3.2e31 causal scores
    write_bin(f"{fix_dir}/rms_ext_2p64_x.bin", torch.full((1, 2048), 2.0 ** 64, dtype=torch.bfloat16))
    write_bin(f"{fix_dir}/rms_ext_2m80_x.bin", torch.full((1, 2048), 2.0 ** -80, dtype=torch.bfloat16))
    write_bin(f"{fix_dir}/rms_ext_zero_x.bin", torch.zeros((1, 2048), dtype=torch.bfloat16))
    write_bin(f"{fix_dir}/rms_ext_w_one.bin", torch.ones((2048,), dtype=torch.bfloat16))
    write_bin(f"{fix_dir}/rms_ext_w_inf.bin", torch.full((2048,), float("inf"), dtype=torch.bfloat16))
    write_bin(f"{fix_dir}/arms_slow_x.bin", torch.randn((1, 4112), generator=g, dtype=torch.bfloat16))
    write_bin(f"{fix_dir}/arms_slow_p.bin", torch.randn((1, 4112), generator=g, dtype=torch.bfloat16))
    wq4wg, sc4wg = make_w4_pair(512, 256, 84)
    write_bin(f"{fix_dir}/w4_wg_wq.bin", wq4wg)
    write_bin(f"{fix_dir}/w4_wg_sc.bin", sc4wg)
    write_bin(f"{fix_dir}/arms_slow_w.bin", (torch.randn((4112,), generator=g, dtype=torch.float32) * 0.25 + 1.0).to(torch.bfloat16))
    write_bin(f"{fix_dir}/fa3_neg_q.bin", torch.full((64, 64), 2.0e15, dtype=torch.bfloat16))
    write_bin(f"{fix_dir}/fa3_neg_k.bin", torch.full((64, 64), -2.0e15, dtype=torch.bfloat16))
    write_bin(f"{fix_dir}/fa3_neg_v.bin", (torch.randn((64, 64), generator=g, dtype=torch.float32) * 0.5).to(torch.bfloat16))
    print(f"WAVE_B_OP_FIXTURES_GENERATED: {fix_dir}", flush=True)


def require(cond: bool, msg: str):
    if not cond:
        raise RuntimeError(msg)


def verify_sm90_op_outputs(fix_dir: str, out_dir: str):
    xwg = read_bin(f"{fix_dir}/wg_x.bin", (128, 512), torch.bfloat16, "cpu")
    rwg = read_bin(f"{fix_dir}/wg_res.bin", (128, 256), torch.bfloat16, "cpu")
    wqwg = read_bin(f"{fix_dir}/w8_wg_wq.bin", (256, 512), torch.int8, "cpu")
    scwg = read_bin(f"{fix_dir}/w8_wg_sc.bin", (256,), torch.bfloat16, "cpu")
    wq4wg = read_bin(f"{fix_dir}/w4_wg_wq.bin", (256, 64), torch.uint32, "cpu")
    sc4wg = read_bin(f"{fix_dir}/w4_wg_sc.bin", (256, 4), torch.bfloat16, "cpu")
    w4_deq = pt_dequant_w4_bf16(wq4wg, sc4wg)
    wbfwg = read_bin(f"{fix_dir}/bf_wg_w.bin", (256, 512), torch.bfloat16, "cpu")
    check_parity(read_bin(f"{out_dir}/w8_wg_nr.bin", (128, 256), torch.bfloat16, "cpu"), ref_w8_linear(xwg, wqwg, scwg), "w8_wgmma_nores", 0.99999, 0.001)
    check_parity(read_bin(f"{out_dir}/w8_wg_r.bin", (128, 256), torch.bfloat16, "cpu"), ref_w8_linear(xwg, wqwg, scwg, rwg), "w8_wgmma_res", 0.99999, 0.001)
    check_parity(read_bin(f"{out_dir}/w8_wg_sk.bin", (128, 256), torch.bfloat16, "cpu"), ref_w8_linear(xwg, wqwg, scwg, rwg), "w8_wgmma_sk4_res", 0.99999, 0.001)
    check_parity(read_bin(f"{out_dir}/w4_wg_nr.bin", (128, 256), torch.bfloat16, "cpu"), ref_bf16_linear(xwg, w4_deq), "w4_wgmma_nores", 0.99999, 0.001)
    check_parity(read_bin(f"{out_dir}/w4_wg_r.bin", (128, 256), torch.bfloat16, "cpu"), ref_bf16_linear(xwg, w4_deq, rwg), "w4_wgmma_res", 0.99999, 0.001)
    check_parity(read_bin(f"{out_dir}/w4_wg_sk.bin", (128, 256), torch.bfloat16, "cpu"), ref_bf16_linear(xwg, w4_deq, rwg), "w4_wgmma_sk4_res", 0.99999, 0.001)
    check_parity(read_bin(f"{out_dir}/bf_wg_nr.bin", (128, 256), torch.bfloat16, "cpu"), ref_bf16_linear(xwg, wbfwg), "bf16_wgmma_nores", 0.99999, 0.001)
    check_parity(read_bin(f"{out_dir}/bf_wg_r.bin", (128, 256), torch.bfloat16, "cpu"), ref_bf16_linear(xwg, wbfwg, rwg), "bf16_wgmma_res", 0.99999, 0.001)
    check_parity(read_bin(f"{out_dir}/bf_wg_sk.bin", (128, 256), torch.bfloat16, "cpu"), ref_bf16_linear(xwg, wbfwg, rwg), "bf16_wgmma_sk4_res", 0.99999, 0.001)
    for dh, hq, hkv in ((64, 8, 2), (128, 6, 2)):
        qf = read_bin(f"{fix_dir}/fa_q_d{dh}.bin", (128, hq, dh), torch.bfloat16, "cpu").to(torch.float64)
        kf = read_bin(f"{fix_dir}/fa_k_d{dh}.bin", (128, hkv, dh), torch.bfloat16, "cpu").to(torch.float64).repeat_interleave(hq // hkv, dim=1)
        vf = read_bin(f"{fix_dir}/fa_v_d{dh}.bin", (128, hkv, dh), torch.bfloat16, "cpu").to(torch.float64).repeat_interleave(hq // hkv, dim=1)
        sc = 1.0 / math.sqrt(dh)
        logits = torch.einsum("qhd,khd->hqk", qf, kf) * sc
        mask = torch.triu(torch.ones((128, 128), dtype=torch.bool), diagonal=1)
        logits = logits.masked_fill(mask.unsqueeze(0), float("-inf"))
        ref_fa = torch.einsum("hqk,khd->qhd", torch.softmax(logits, dim=-1), vf).reshape(128, hq * dh).to(torch.bfloat16)
        check_parity(read_bin(f"{out_dir}/fa3_d{dh}.bin", (128, hq * dh), torch.bfloat16, "cpu"), ref_fa, f"fa3_wgmma_d{dh}", 0.99995, 0.005)
    vn = read_bin(f"{fix_dir}/fa3_neg_v.bin", (64, 64), torch.bfloat16, "cpu").to(torch.float64)
    ref_neg = torch.stack([vn[:i + 1].mean(dim=0) for i in range(64)], dim=0).to(torch.bfloat16)
    check_parity(read_bin(f"{out_dir}/fa3_neg_score.bin", (64, 64), torch.bfloat16, "cpu"), ref_neg, "fa3_neg_score_lt_m1e30", 0.99995, 0.005)


def verify_op_outputs(fix_dir: str, out_dir: str, arch: str):
    require(arch in ("sm_80", "sm_90a"), f"verify-op requires explicit --arch sm_80 or sm_90a, got: {arch!r}")
    x1 = read_bin(f"{fix_dir}/w8_m1_x.bin", (1, 384), torch.bfloat16, "cpu")
    wq1 = read_bin(f"{fix_dir}/w8_m1_wq.bin", (33, 384), torch.int8, "cpu")
    sc1 = read_bin(f"{fix_dir}/w8_m1_sc.bin", (33,), torch.bfloat16, "cpu")
    r1 = read_bin(f"{fix_dir}/w8_m1_res.bin", (1, 33), torch.bfloat16, "cpu")

    check_parity(read_bin(f"{out_dir}/w8_m1_nr.bin", (1, 33), torch.bfloat16, "cpu"), ref_w8_linear(x1, wq1, sc1), "w8_m1_nores", 0.99999, 0.001)
    check_parity(read_bin(f"{out_dir}/w8_m1_r.bin", (1, 33), torch.bfloat16, "cpu"), ref_w8_linear(x1, wq1, sc1, r1), "w8_m1_res", 0.99999, 0.001)

    ov = read_bin(f"{out_dir}/w8_ov.bin", (1, 16), torch.bfloat16, "cpu").float()
    require(bool(torch.isfinite(ov).all().item()), f"w8_ov non-finite: {ov}")
    exp_ov = 127.0 * 4096.0
    require(bool((ov - exp_ov).abs().max().item() / exp_ov < 0.02), f"w8_ov mismatch: {ov}")
    print(f"  [PASS] {'w8_m1_extreme_2p120':26s} val={ov[0,0].item():.1f} exp={exp_ov:.1f}", flush=True)

    inf_p = read_bin(f"{out_dir}/w8_inf_pos.bin", (3, 1), torch.bfloat16, "cpu")
    inf_n = read_bin(f"{out_dir}/w8_inf_neg.bin", (3, 1), torch.bfloat16, "cpu")
    require(bool((inf_p == float("inf")).all().item()), f"w8_inf_pos failed: {inf_p}")
    require(bool((inf_n == float("-inf")).all().item()), f"w8_inf_neg failed: {inf_n}")
    print(f"  [PASS] {'w8_k16_scale_pm_inf':26s} +Inf and -Inf exact (zero NaN)", flush=True)

    wqs = read_bin(f"{fix_dir}/w8_sw_wq.bin", (66, 384), torch.int8, "cpu")
    scs = read_bin(f"{fix_dir}/w8_sw_sc.bin", (66,), torch.bfloat16, "cpu")
    gu_w8 = ref_w8_linear(x1, wqs, scs)
    check_parity(read_bin(f"{out_dir}/w8_m1_sw.bin", (1, 33), torch.bfloat16, "cpu"), ref_swiglu(gu_w8[:, :33], gu_w8[:, 33:]), "w8_m1_swiglu", 0.99999, 0.002)

    x8 = read_bin(f"{fix_dir}/w8_bm8_x.bin", (8, 512), torch.bfloat16, "cpu")
    wq8 = read_bin(f"{fix_dir}/w8_bm8_wq.bin", (33, 512), torch.int8, "cpu")
    sc8 = read_bin(f"{fix_dir}/w8_bm8_sc.bin", (33,), torch.bfloat16, "cpu")
    r8 = read_bin(f"{fix_dir}/w8_bm8_res.bin", (8, 33), torch.bfloat16, "cpu")
    check_parity(read_bin(f"{out_dir}/w8_bm8_nr.bin", (8, 33), torch.bfloat16, "cpu"), ref_w8_linear(x8, wq8, sc8), "w8_bm8_nores", 0.99999, 0.001)
    check_parity(read_bin(f"{out_dir}/w8_bm8_r.bin", (8, 33), torch.bfloat16, "cpu"), ref_w8_linear(x8, wq8, sc8, r8), "w8_bm8_res", 0.99999, 0.001)
    check_parity(read_bin(f"{out_dir}/w8_bm8_sk.bin", (8, 33), torch.bfloat16, "cpu"), ref_w8_linear(x8, wq8, sc8, r8), "w8_bm8_sk4_res", 0.99999, 0.001)

    x35k16 = read_bin(f"{fix_dir}/w8_k16_x.bin", (35, 16), torch.bfloat16, "cpu")
    wq32k16 = read_bin(f"{fix_dir}/w8_k16_wq.bin", (33, 16), torch.int8, "cpu")
    sc32k16 = read_bin(f"{fix_dir}/w8_k16_sc.bin", (33,), torch.bfloat16, "cpu")
    check_parity(read_bin(f"{out_dir}/w8_bm32_k16.bin", (35, 33), torch.bfloat16, "cpu"), ref_w8_linear(x35k16, wq32k16, sc32k16), "w8_bm32_m35_n33_k16", 0.99999, 0.001)

    x35 = read_bin(f"{fix_dir}/w8_m35_x.bin", (35, 384), torch.bfloat16, "cpu")
    wq35 = read_bin(f"{fix_dir}/w8_m35_wq.bin", (33, 384), torch.int8, "cpu")
    sc35 = read_bin(f"{fix_dir}/w8_m35_sc.bin", (33,), torch.bfloat16, "cpu")
    r35 = read_bin(f"{fix_dir}/w8_m35_res.bin", (35, 33), torch.bfloat16, "cpu")
    check_parity(read_bin(f"{out_dir}/w8_bm32_nr.bin", (35, 33), torch.bfloat16, "cpu"), ref_w8_linear(x35, wq35, sc35), "w8_bm32_m35_nores", 0.99999, 0.001)
    check_parity(read_bin(f"{out_dir}/w8_bm32_r.bin", (35, 33), torch.bfloat16, "cpu"), ref_w8_linear(x35, wq35, sc35, r35), "w8_bm32_m35_res", 0.99999, 0.001)
    check_parity(read_bin(f"{out_dir}/w8_bm32_sk.bin", (35, 33), torch.bfloat16, "cpu"), ref_w8_linear(x35, wq35, sc35, r35), "w8_bm32_m35_sk4_res", 0.99999, 0.001)

    # Bitwise exact W8 dequant + nslice + kslice
    all256 = read_bin(f"{fix_dir}/w8_deq_wq.bin", (16, 16), torch.int8, "cpu")
    sc256 = read_bin(f"{fix_dir}/w8_deq_sc.bin", (16,), torch.bfloat16, "cpu")
    ref_deq = all256.to(torch.bfloat16) * sc256.unsqueeze(1)
    check_parity(read_bin(f"{out_dir}/w8_deq.bin", (16, 16), torch.bfloat16, "cpu"), ref_deq, "w8_deq_all256", bitwise_exact=True)
    wq_sl = read_bin(f"{fix_dir}/w8_sl_wq.bin", (16, 64), torch.int8, "cpu")
    sc_sl = read_bin(f"{fix_dir}/w8_sl_sc.bin", (16,), torch.bfloat16, "cpu")
    ref_sl_full = wq_sl.to(torch.bfloat16) * sc_sl.unsqueeze(1)
    check_parity(read_bin(f"{out_dir}/w8_deq_nsl.bin", (8, 64), torch.bfloat16, "cpu"), ref_sl_full[4:12, :], "w8_deq_nslice", bitwise_exact=True)
    check_parity(read_bin(f"{out_dir}/w8_deq_ksl.bin", (16, 32), torch.bfloat16, "cpu"), ref_sl_full[:, 16:48], "w8_deq_kslice", bitwise_exact=True)

    # Turbo v5 FP32 RMSNorm & Add+RMSNorm oracles (true FP64 reference)
    def ref_rms64(x_, w_):
        xf = x_.to(torch.float64)
        inv = torch.rsqrt((xf * xf).mean(dim=-1, keepdim=True) + 1e-5)
        return (xf * inv * w_.to(torch.float64)).to(torch.bfloat16)

    for d_sz, lbl in ((2048, "rms_f32_d2048"), (4096, "rms_f32_d4096")):
        xr = read_bin(f"{fix_dir}/rms_x_{d_sz}.bin", (4, d_sz), torch.bfloat16, "cpu")
        wr = read_bin(f"{fix_dir}/rms_w_{d_sz}.bin", (d_sz,), torch.bfloat16, "cpu")
        check_parity(read_bin(f"{out_dir}/{lbl}.bin", (4, d_sz), torch.bfloat16, "cpu"), ref_rms64(xr, wr), lbl, 0.99999, 0.002)

    for d_sz, tag in ((3072, "arms_d3072"), (4096, "arms_d4096")):
        xh = read_bin(f"{fix_dir}/rms_x_{d_sz}.bin", (4, d_sz), torch.bfloat16, "cpu")
        xp = read_bin(f"{fix_dir}/rms_p_{d_sz}.bin", (4, d_sz), torch.bfloat16, "cpu")
        wr = read_bin(f"{fix_dir}/rms_w_{d_sz}.bin", (d_sz,), torch.bfloat16, "cpu")
        ref_ho = (xh.float() + xp.float()).to(torch.bfloat16)
        check_parity(read_bin(f"{out_dir}/{tag}_ho.bin", (4, d_sz), torch.bfloat16, "cpu"), ref_ho, f"{tag}_hout", bitwise_exact=True)
        check_parity(read_bin(f"{out_dir}/{tag}_xn.bin", (4, d_sz), torch.bfloat16, "cpu"), ref_rms64(ref_ho, wr), f"{tag}_xn", 0.99999, 0.002)

    # Turbo v5 FlashDecode fast & GQA oracles (true FP64 reference)
    for dh, hq, hkv in ((64, 8, 2), (128, 6, 2)):
        qkv_d = (hq + 2 * hkv) * dh
        qkv = read_bin(f"{fix_dir}/fd_qkv_d{dh}.bin", (2, qkv_d), torch.bfloat16, "cpu")
        kc = read_bin(f"{fix_dir}/fd_kc_d{dh}.bin", (2, hkv, 64, dh), torch.bfloat16, "cpu").to(torch.float64)
        vc = read_bin(f"{fix_dir}/fd_vc_d{dh}.bin", (2, hkv, 64, dh), torch.bfloat16, "cpu").to(torch.float64)
        cs0 = read_bin(f"{fix_dir}/fd_cos_d{dh}.bin", (128, dh // 2), torch.float32, "cpu")[0].to(torch.float64)
        sn0 = read_bin(f"{fix_dir}/fd_sin_d{dh}.bin", (128, dh // 2), torch.float32, "cpu")[0].to(torch.float64)
        q0 = qkv[:, :hq * dh].view(2, hq, dh).to(torch.float64)
        q_lo, q_hi = q0[..., :dh // 2], q0[..., dh // 2:]
        qr = torch.cat([q_lo * cs0 - q_hi * sn0, q_hi * cs0 + q_lo * sn0], dim=-1).to(torch.bfloat16).to(torch.float64)
        gqa = hq // hkv
        kc_r = kc.repeat_interleave(gqa, dim=1)
        vc_r = vc.repeat_interleave(gqa, dim=1)
        sc = 1.0 / math.sqrt(dh)
        att = torch.softmax(torch.einsum("bhd,bhsd->bhs", qr, kc_r) * sc, dim=-1)
        ref_o = torch.einsum("bhs,bhsd->bhd", att, vc_r).reshape(2, hq * dh).to(torch.bfloat16)
        check_parity(read_bin(f"{out_dir}/fdec_fast_d{dh}.bin", (2, hq * dh), torch.bfloat16, "cpu"), ref_o, f"fdec_fast_d{dh}", 0.99995, 0.005)
        check_parity(read_bin(f"{out_dir}/fdec_gqa_d{dh}.bin", (2, hq * dh), torch.bfloat16, "cpu"), ref_o, f"fdec_gqa_d{dh}", 0.99995, 0.005)

    # BF16 core oracles
    wbf1 = read_bin(f"{fix_dir}/bf_m1_w.bin", (33, 384), torch.bfloat16, "cpu")
    wbfsw = read_bin(f"{fix_dir}/bf_sw_w.bin", (66, 384), torch.bfloat16, "cpu")
    wbf8 = read_bin(f"{fix_dir}/bf_bm8_w.bin", (33, 512), torch.bfloat16, "cpu")
    check_parity(read_bin(f"{out_dir}/bf_m1_nr.bin", (1, 33), torch.bfloat16, "cpu"), ref_bf16_linear(x1, wbf1), "bf16_m1_nores", 0.99999, 0.001)
    check_parity(read_bin(f"{out_dir}/bf_m1_r.bin", (1, 33), torch.bfloat16, "cpu"), ref_bf16_linear(x1, wbf1, r1), "bf16_m1_res", 0.99999, 0.001)
    gu_bf = ref_bf16_linear(x1, wbfsw)
    check_parity(read_bin(f"{out_dir}/bf_m1_sw.bin", (1, 33), torch.bfloat16, "cpu"), ref_swiglu(gu_bf[:, :33], gu_bf[:, 33:]), "bf16_m1_swiglu", 0.99999, 0.002)
    check_parity(read_bin(f"{out_dir}/bf_bm8_nr.bin", (8, 33), torch.bfloat16, "cpu"), ref_bf16_linear(x8, wbf8), "bf16_bm8_nores", 0.99999, 0.001)
    check_parity(read_bin(f"{out_dir}/bf_bm8_r.bin", (8, 33), torch.bfloat16, "cpu"), ref_bf16_linear(x8, wbf8, r8), "bf16_bm8_res", 0.99999, 0.001)
    check_parity(read_bin(f"{out_dir}/bf_bm8_sk.bin", (8, 33), torch.bfloat16, "cpu"), ref_bf16_linear(x8, wbf8, r8), "bf16_bm8_sk4_res", 0.99999, 0.001)
    check_parity(read_bin(f"{out_dir}/bf_bm32_nr.bin", (35, 33), torch.bfloat16, "cpu"), ref_bf16_linear(x35, wbf1), "bf16_bm32_m35_nores", 0.99999, 0.001)
    check_parity(read_bin(f"{out_dir}/bf_bm32_r.bin", (35, 33), torch.bfloat16, "cpu"), ref_bf16_linear(x35, wbf1, r35), "bf16_bm32_m35_res", 0.99999, 0.001)
    check_parity(read_bin(f"{out_dir}/bf_bm32_sk.bin", (35, 33), torch.bfloat16, "cpu"), ref_bf16_linear(x35, wbf1, r35), "bf16_bm32_m35_sk4_res", 0.99999, 0.001)

    # Extreme-range RMSNorm (2^64, 2^-80, zero-row W=+Inf) + slow-path D=4112 Add+RMSNorm
    r64 = read_bin(f"{out_dir}/rms_ext_2p64.bin", (1, 2048), torch.bfloat16, "cpu").float()
    require(bool(torch.isfinite(r64).all().item() and (r64 - 1.0).abs().max().item() < 0.02), f"rms_ext_2p64 mismatch: {r64[0, :4]}")
    print(f"  [PASS] {'rms_ext_2p64':26s} val={r64[0,0].item():.4f} exp=1.0000", flush=True)
    r80 = read_bin(f"{out_dir}/rms_ext_2m80.bin", (1, 2048), torch.bfloat16, "cpu").float()
    require(bool(torch.isfinite(r80).all().item() and (r80 - 1.0).abs().max().item() < 0.02), f"rms_ext_2m80 mismatch: {r80[0, :4]}")
    print(f"  [PASS] {'rms_ext_2m80':26s} val={r80[0,0].item():.4f} exp=1.0000", flush=True)
    rz = read_bin(f"{out_dir}/rms_ext_zero_winf.bin", (1, 2048), torch.bfloat16, "cpu").float()
    require(bool(torch.isfinite(rz).all().item() and rz.abs().max().item() == 0.0), f"rms_ext_zero_winf failed: {rz[0, :4]}")
    print(f"  [PASS] {'rms_ext_zero_winf':26s} exact zero (zero NaN)", flush=True)
    xs = read_bin(f"{fix_dir}/arms_slow_x.bin", (1, 4112), torch.bfloat16, "cpu")
    ps = read_bin(f"{fix_dir}/arms_slow_p.bin", (1, 4112), torch.bfloat16, "cpu")
    ws = read_bin(f"{fix_dir}/arms_slow_w.bin", (4112,), torch.bfloat16, "cpu")
    ref_sho = (xs.float() + ps.float()).to(torch.bfloat16)
    check_parity(read_bin(f"{out_dir}/arms_slow_ho.bin", (1, 4112), torch.bfloat16, "cpu"), ref_sho, "arms_slow_d4112_ho", bitwise_exact=True)
    check_parity(read_bin(f"{out_dir}/arms_slow_xn.bin", (1, 4112), torch.bfloat16, "cpu"), ref_rms64(ref_sho, ws), "arms_slow_d4112_xn", 0.99999, 0.002)

    n_pass = 39
    if arch == "sm_90a":
        verify_sm90_op_outputs(fix_dir, out_dir)
        n_pass += 12
    print(f"ALL_{n_pass}_WAVE_B_OP_ORACLES_PASSED", flush=True)


def gen_wave_b_fixtures(fix_dir: str, models_csv: str, precs_csv: str, cells_csv: str):
    models = [m.strip() for m in models_csv.split(",") if m.strip()]
    precs = [p.strip() for p in precs_csv.split(",") if p.strip()]
    cells = [c.strip() for c in cells_csv.split(",") if c.strip()]
    for m_idx, mname in enumerate(models):
        cfg = MODELS[mname]
        D, Hq, Hkv, Dh, FFN = cfg["D"], cfg["Hq"], cfg["Hkv"], cfg["Dh"], cfg["FFN"]
        qkv_out = (Hq + 2 * Hkv) * Dh
        gu_out = 2 * FFN
        base_seed = 1000 + m_idx * 100

        # RoPE cos/sin tables [512, Dh/2] f32
        pos = torch.arange(512, dtype=torch.float32)
        inv_f = 1.0 / (500000.0 ** (torch.arange(0, Dh, 2, dtype=torch.float32) / Dh))
        ang = torch.outer(pos, inv_f)
        write_bin(f"{fix_dir}/{mname}/cos.bin", torch.cos(ang).contiguous())
        write_bin(f"{fix_dir}/{mname}/sin.bin", torch.sin(ang).contiguous())

        for c_idx, cname in enumerate(cells):
            phase, B, S = CELLS[cname]
            M = B if phase == "decode" else B * S
            gc = torch.Generator(device="cpu").manual_seed(base_seed + 50 + c_idx)
            cdir = f"{fix_dir}/{mname}/inputs/{cname}"
            write_bin(f"{cdir}/x0.bin", (torch.randn((M, D), generator=gc, dtype=torch.float32) * 0.1).to(torch.bfloat16))
            if phase == "decode":
                write_bin(f"{cdir}/kc.bin", (torch.randn((B, Hkv, S, Dh), generator=gc, dtype=torch.float32) * 0.1).to(torch.bfloat16))
                write_bin(f"{cdir}/vc.bin", (torch.randn((B, Hkv, S, Dh), generator=gc, dtype=torch.float32) * 0.1).to(torch.bfloat16))

        for prec in precs:
            pdir = f"{fix_dir}/{mname}/{prec}"
            write_bin(f"{pdir}/ln1.bin", torch.ones((D,), dtype=torch.bfloat16))
            write_bin(f"{pdir}/ln2.bin", torch.ones((D,), dtype=torch.bfloat16))
            if prec == "bf16":
                gb = torch.Generator(device="cpu").manual_seed(base_seed + 10)
                write_bin(f"{pdir}/qkv_w.bin", (torch.randn((qkv_out, D), generator=gb, dtype=torch.float32) * (0.5 / math.sqrt(D))).to(torch.bfloat16))
                write_bin(f"{pdir}/wo_w.bin", (torch.randn((D, D), generator=gb, dtype=torch.float32) * (0.5 / math.sqrt(D))).to(torch.bfloat16))
                write_bin(f"{pdir}/gu_w.bin", (torch.randn((gu_out, D), generator=gb, dtype=torch.float32) * (0.5 / math.sqrt(D))).to(torch.bfloat16))
                write_bin(f"{pdir}/dn_w.bin", (torch.randn((D, FFN), generator=gb, dtype=torch.float32) * (0.5 / math.sqrt(FFN))).to(torch.bfloat16))
            elif prec == "w8a16":
                for tag, inf, outf, sd in [("qkv", D, qkv_out, 1), ("wo", D, D, 2), ("gu", D, gu_out, 3), ("dn", FFN, D, 4)]:
                    wq, sc = make_w8_pair(inf, outf, base_seed + 20 + sd)
                    write_bin(f"{pdir}/{tag}_wq.bin", wq)
                    write_bin(f"{pdir}/{tag}_sc.bin", sc)
            else:
                for tag, inf, outf, sd in [("qkv", D, qkv_out, 1), ("wo", D, D, 2), ("gu", D, gu_out, 3), ("dn", FFN, D, 4)]:
                    wq, sc = make_w4_pair(inf, outf, base_seed + 30 + sd)
                    write_bin(f"{pdir}/{tag}_wq.bin", wq)
                    write_bin(f"{pdir}/{tag}_sc.bin", sc)
    print(f"WAVE_B_FIXTURES_READY: {fix_dir} models={models} precs={precs} cells={cells}", flush=True)


def compute_fixtures_sha256(fix_dir: str, model: str, prec: str, cell: str, is_dec: bool) -> str:
    pdir = f"{fix_dir}/{model}/{prec}"
    cdir = f"{fix_dir}/{model}/inputs/{cell}"
    items = [
        ("cos.bin", f"{fix_dir}/{model}/cos.bin"),
        ("ln1.bin", f"{pdir}/ln1.bin"),
        ("ln2.bin", f"{pdir}/ln2.bin"),
        ("sin.bin", f"{fix_dir}/{model}/sin.bin"),
        ("x0.bin", f"{cdir}/x0.bin"),
    ]
    if is_dec:
        items += [("kc.bin", f"{cdir}/kc.bin"), ("vc.bin", f"{cdir}/vc.bin")]
    if prec == "bf16":
        items += [("dn_w.bin", f"{pdir}/dn_w.bin"), ("gu_w.bin", f"{pdir}/gu_w.bin"),
                  ("qkv_w.bin", f"{pdir}/qkv_w.bin"), ("wo_w.bin", f"{pdir}/wo_w.bin")]
    else:
        items += [("dn_sc.bin", f"{pdir}/dn_sc.bin"), ("dn_wq.bin", f"{pdir}/dn_wq.bin"),
                  ("gu_sc.bin", f"{pdir}/gu_sc.bin"), ("gu_wq.bin", f"{pdir}/gu_wq.bin"),
                  ("qkv_sc.bin", f"{pdir}/qkv_sc.bin"), ("qkv_wq.bin", f"{pdir}/qkv_wq.bin"),
                  ("wo_sc.bin", f"{pdir}/wo_sc.bin"), ("wo_wq.bin", f"{pdir}/wo_wq.bin")]
    lines = [f"{sha256_file(fp)}  {nm}" for nm, fp in items]
    return hashlib.sha256("\n".join(lines).encode()).hexdigest()


def load_bench_weights(pdir: str, prec: str, arm: str, D: int, qkv_out: int, gu_out: int, FFN: int):
    if prec == "bf16":
        return {
            "qkv": read_bin(f"{pdir}/qkv_w.bin", (qkv_out, D), torch.bfloat16),
            "o": read_bin(f"{pdir}/wo_w.bin", (D, D), torch.bfloat16),
            "gu": read_bin(f"{pdir}/gu_w.bin", (gu_out, D), torch.bfloat16),
            "dn": read_bin(f"{pdir}/dn_w.bin", (D, FFN), torch.bfloat16),
        }
    if prec == "w8a16":
        return {
            "qkv": (read_bin(f"{pdir}/qkv_wq.bin", (qkv_out, D), torch.int8), read_bin(f"{pdir}/qkv_sc.bin", (qkv_out,), torch.bfloat16)),
            "o": (read_bin(f"{pdir}/wo_wq.bin", (D, D), torch.int8), read_bin(f"{pdir}/wo_sc.bin", (D,), torch.bfloat16)),
            "gu": (read_bin(f"{pdir}/gu_wq.bin", (gu_out, D), torch.int8), read_bin(f"{pdir}/gu_sc.bin", (gu_out,), torch.bfloat16)),
            "dn": (read_bin(f"{pdir}/dn_wq.bin", (D, FFN), torch.int8), read_bin(f"{pdir}/dn_sc.bin", (D,), torch.bfloat16)),
        }
    raw = {
        "qkv": (read_bin(f"{pdir}/qkv_wq.bin", (qkv_out, D // 8), torch.uint32), read_bin(f"{pdir}/qkv_sc.bin", (qkv_out, D // 128), torch.bfloat16)),
        "o": (read_bin(f"{pdir}/wo_wq.bin", (D, D // 8), torch.uint32), read_bin(f"{pdir}/wo_sc.bin", (D, D // 128), torch.bfloat16)),
        "gu": (read_bin(f"{pdir}/gu_wq.bin", (gu_out, D // 8), torch.uint32), read_bin(f"{pdir}/gu_sc.bin", (gu_out, D // 128), torch.bfloat16)),
        "dn": (read_bin(f"{pdir}/dn_wq.bin", (D, FFN // 8), torch.uint32), read_bin(f"{pdir}/dn_sc.bin", (D, FFN // 128), torch.bfloat16)),
    }
    if arm in ("pytorch_native_cg", "pytorch_int4pack_compile_cg"):
        return {k: w4_to_int4pack(wa, sa) for k, (wa, sa) in raw.items()}
    return raw


def build_layer_fn(prec: str, arm: str, phase: str, cfg: dict, B: int, S: int, M: int,
                   ln1, ln2, cs_pt, sn_pt, k_c, v_c, weights: dict):
    D, Hq, Hkv, Dh = cfg["D"], cfg["Hq"], cfg["Hkv"], cfg["Dh"]
    sc_attn = 1.0 / math.sqrt(Dh)

    def lin(xin, tag):
        if prec == "bf16":
            return torch.mm(xin, weights[tag].t())
        if prec == "w8a16":
            w, s = weights[tag]
            if arm == "pytorch_native_cg":
                return torch._weight_int8pack_mm(xin, w, s)
            if arm == "pytorch_gptfast_postscale_cg":
                return torch.mm(xin, w.to(torch.bfloat16).t()) * s
            return torch.mm(xin, (w.to(torch.bfloat16) * s.unsqueeze(1)).t())
        if arm in ("pytorch_native_cg", "pytorch_int4pack_compile_cg"):
            wp, sz = weights[tag]
            return torch._weight_int4pack_mm(xin, wp, 128, sz)
        wa, sa = weights[tag]
        return torch.mm(xin, pt_dequant_w4_bf16(wa, sa).t())

    def layer(h):
        xn = F.rms_norm(h, (D,), ln1, 1e-5)
        qkv = lin(xn, "qkv")
        q = qkv[:, :Hq * Dh].view(M, Hq, Dh)
        q1, q2 = q[..., :Dh // 2], q[..., Dh // 2:]
        q = torch.cat([q1 * cs_pt.unsqueeze(1) - q2 * sn_pt.unsqueeze(1),
                       q2 * cs_pt.unsqueeze(1) + q1 * sn_pt.unsqueeze(1)], dim=-1)
        if phase == "decode":
            ao = F.scaled_dot_product_attention(q.unsqueeze(2), k_c, v_c, scale=sc_attn, enable_gqa=True).squeeze(2).reshape(B, D)
        else:
            k = qkv[:, Hq * Dh:(Hq + Hkv) * Dh].view(M, Hkv, Dh)
            v = qkv[:, (Hq + Hkv) * Dh:].view(M, Hkv, Dh)
            k1, k2 = k[..., :Dh // 2], k[..., Dh // 2:]
            k = torch.cat([k1 * cs_pt.unsqueeze(1) - k2 * sn_pt.unsqueeze(1),
                           k2 * cs_pt.unsqueeze(1) + k1 * sn_pt.unsqueeze(1)], dim=-1)
            ao = F.scaled_dot_product_attention(
                q.transpose(0, 1).unsqueeze(0), k.transpose(0, 1).unsqueeze(0), v.transpose(0, 1).unsqueeze(0),
                is_causal=True, scale=sc_attn, enable_gqa=True).squeeze(0).transpose(0, 1).reshape(S, D)
        h = h + lin(ao, "o")
        xn2 = F.rms_norm(h, (D,), ln2, 1e-5)
        gu = lin(xn2, "gu")
        g, u = gu.chunk(2, dim=-1)
        return h + lin(F.silu(g) * u, "dn")

    use_compile = arm in ("pytorch_compile_cg", "pytorch_dequant_mm_cg", "pytorch_gptfast_postscale_cg", "pytorch_int4pack_compile_cg")
    if use_compile:
        torch._dynamo.reset()
        return torch.compile(layer, options={"max_autotune": False})
    return layer


def run_pt_bench(args):
    torch.backends.cuda.matmul.allow_tf32 = False
    torch.backends.cudnn.allow_tf32 = False
    cfg = MODELS[args.model]
    L, D, Hq, Hkv, Dh, FFN = cfg["L"], cfg["D"], cfg["Hq"], cfg["Hkv"], cfg["Dh"], cfg["FFN"]
    qkv_out, gu_out = (Hq + 2 * Hkv) * Dh, 2 * FFN
    phase, B, S = CELLS[args.cell]
    is_dec = phase == "decode"
    M = B if is_dec else B * S
    nl = args.nl if args.nl > 0 else L
    fix_sha = compute_fixtures_sha256(args.fixtures, args.model, args.prec, args.cell, is_dec)

    pdir = f"{args.fixtures}/{args.model}/{args.prec}"
    cdir = f"{args.fixtures}/{args.model}/inputs/{args.cell}"
    x0 = read_bin(f"{cdir}/x0.bin", (M, D), torch.bfloat16)
    cos_all = read_bin(f"{args.fixtures}/{args.model}/cos.bin", (512, Dh // 2), torch.float32)
    sin_all = read_bin(f"{args.fixtures}/{args.model}/sin.bin", (512, Dh // 2), torch.float32)
    cs_pt = (cos_all[0:1].expand(M, -1) if is_dec else cos_all[:S]).to(torch.bfloat16).contiguous()
    sn_pt = (sin_all[0:1].expand(M, -1) if is_dec else sin_all[:S]).to(torch.bfloat16).contiguous()
    k_c = read_bin(f"{cdir}/kc.bin", (B, Hkv, S, Dh), torch.bfloat16) if is_dec else None
    v_c = read_bin(f"{cdir}/vc.bin", (B, Hkv, S, Dh), torch.bfloat16) if is_dec else None
    ln1 = read_bin(f"{pdir}/ln1.bin", (D,), torch.bfloat16)
    ln2 = read_bin(f"{pdir}/ln2.bin", (D,), torch.bfloat16)
    weights = load_bench_weights(pdir, args.prec, args.arm, D, qkv_out, gu_out, FFN)
    layer_fn = build_layer_fn(args.prec, args.arm, phase, cfg, B, S, M, ln1, ln2, cs_pt, sn_pt, k_c, v_c, weights)

    y_out = torch.empty((M, D), device="cuda", dtype=torch.bfloat16)

    def full_fn():
        h = x0
        for _ in range(nl):
            h = layer_fn(h)
        y_out.copy_(h)

    for _ in range(3):
        full_fn()
    torch.cuda.synchronize()
    cg = torch.cuda.CUDAGraph()
    with torch.cuda.graph(cg):
        full_fn()
    torch.cuda.synchronize()

    # Poisoned-output replay proof (saved immediately from poisoned replay, before timing)
    y_out.fill_(float("nan"))
    cg.replay()
    torch.cuda.synchronize()
    require(bool(torch.isfinite(y_out).all().item()), "PyTorch CG replay left NaN/Inf in y_out")
    if args.out_y:
        write_bin(args.out_y, y_out)
    y_sha = sha256_file(args.out_y) if args.out_y else ""

    l2 = torch.empty((64 * 1024 * 1024,), device="cuda", dtype=torch.float32)
    repeat = 2 if is_dec else 1
    ev_s, ev_e = torch.cuda.Event(enable_timing=True), torch.cuda.Event(enable_timing=True)
    for _ in range(2):
        l2.zero_()
        cg.replay()
    torch.cuda.synchronize()

    t_start_ns = time.monotonic_ns()
    reps_ms = []
    for _ in range(8):
        l2.zero_()
        ev_s.record()
        for _ in range(repeat):
            cg.replay()
        ev_e.record()
        torch.cuda.synchronize()
        reps_ms.append(round(ev_s.elapsed_time(ev_e) / repeat, 6))
    t_end_ns = time.monotonic_ns()

    med = float(statistics.median(reps_ms))
    uuid_str = "GPU-" + str(torch.cuda.get_device_properties(0).uuid)
    rec = {
        "model": args.model,
        "precision": args.prec,
        "cell": args.cell,
        "arm": args.arm,
        "nl": nl,
        "repeat": repeat,
        "graphed": True,
        "poisoned_replay_ok": True,
        "tf32_disabled_ack": True,
        "pinned_gpu_uuid_sha256": hashlib.sha256(uuid_str.encode()).hexdigest(),
        "gpu_name": torch.cuda.get_device_name(0),
        "torch_version": torch.__version__,
        "cuda_version": torch.version.cuda or "",
        "triton_version": __import__("triton").__version__,
        "python_version": f"{sys.version_info.major}.{sys.version_info.minor}.{sys.version_info.micro}",
        "fixtures_sha256": fix_sha,
        "y_sha256": y_sha,
        "y_bytes": int(M * D * 2),
        "reps_ms": reps_ms,
        "median_ms": round(med, 6),
        "t_start_ns": t_start_ns,
        "t_end_ns": t_end_ns,
    }
    if args.out_json:
        os.makedirs(os.path.dirname(args.out_json) or ".", exist_ok=True)
        with open(args.out_json, "w") as f:
            json.dump(rec, f, indent=2)
    print(f"PT_WB_OK {args.model}/{args.prec}/{args.cell} arm={args.arm} median={med:.4f}ms reps={reps_ms}", flush=True)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--mode", required=True, choices=["gen-op", "verify-op", "gen-fixtures", "bench"])
    ap.add_argument("--arch", default="", choices=["", "sm_80", "sm_90a"])
    ap.add_argument("--fixtures", default="fix_wb")
    ap.add_argument("--out-dir", default="out_op")
    ap.add_argument("--models", default="llama3_1b,llama3_3b,llama3_8b")
    ap.add_argument("--precs", default="bf16,w8a16,w4a16")
    ap.add_argument("--cells", default="s128,s512,b1,b8,b32")
    ap.add_argument("--model", default="llama3_8b")
    ap.add_argument("--prec", default="bf16")
    ap.add_argument("--cell", default="b1")
    ap.add_argument("--arm", default="pytorch_native_cg")
    ap.add_argument("--nl", type=int, default=0)
    ap.add_argument("--out-json", default="")
    ap.add_argument("--out-y", default="")
    args = ap.parse_args()
    if args.mode == "gen-op":
        gen_op_fixtures(args.fixtures)
    elif args.mode == "verify-op":
        if args.arch not in ("sm_80", "sm_90a"):
            ap.error("--mode verify-op requires explicit --arch sm_80 or --arch sm_90a")
        verify_op_outputs(args.fixtures, args.out_dir, args.arch)
    elif args.mode == "gen-fixtures":
        gen_wave_b_fixtures(args.fixtures, args.models, args.precs, args.cells)
    else:
        run_pt_bench(args)


if __name__ == "__main__":
    main()
