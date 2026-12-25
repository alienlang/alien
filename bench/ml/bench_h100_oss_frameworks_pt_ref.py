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
import struct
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
        write_bin(f"{fix_dir}/fa_qkv_d{dh}.bin", (torch.randn((128, qkv_d), generator=g, dtype=torch.float32) * 0.3).to(torch.bfloat16))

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

    gen_b2_extreme_fixtures(fix_dir)
    print(f"WAVE_B_OP_FIXTURES_GENERATED: {fix_dir}", flush=True)

def gen_b2_extreme_fixtures(fix_dir: str):
    # Wave B2 extreme-range fixtures: sum4+RMSNorm (2^64, 2^-80, zero+Inf, NaN), SwiGLU (-100, 2^126), GQA v2 V=2^126 overflow & exact cancellation
    write_bin(f"{fix_dir}/sum4_ext_2p64.bin", torch.full((1, 4096), 2.0 ** 64, dtype=torch.bfloat16))
    write_bin(f"{fix_dir}/sum4_ext_2m80.bin", torch.full((1, 4096), 2.0 ** -80, dtype=torch.bfloat16))
    write_bin(f"{fix_dir}/sum4_ext_zero.bin", torch.zeros((1, 4096), dtype=torch.bfloat16))
    s_nan = torch.ones((1, 4096), dtype=torch.bfloat16)
    s_nan[0, 0] = float("nan")
    write_bin(f"{fix_dir}/sum4_ext_nan.bin", s_nan)
    write_bin(f"{fix_dir}/sum4_ext_w1.bin", torch.ones((4096,), dtype=torch.bfloat16))
    write_bin(f"{fix_dir}/sum4_ext_winf.bin", torch.full((4096,), float("inf"), dtype=torch.bfloat16))
    g_pat = torch.tensor([-100.0, -150.0, -195.0, -250.0, 0.0, 2.0, -2.0, -80.0], dtype=torch.bfloat16).repeat(4, 128)
    u_pat = torch.tensor([2.0 ** 126, 2.0 ** 126, 2.0 ** 126, 2.0 ** 126, 1.0, 1.0, 1.0, 2.0 ** 100], dtype=torch.bfloat16).repeat(4, 128)
    write_bin(f"{fix_dir}/sw_ext_gu.bin", torch.cat([g_pat, u_pat], dim=1))
    write_bin(f"{fix_dir}/sw_ext_g.bin", g_pat)
    write_bin(f"{fix_dir}/sw_ext_u.bin", u_pat)
    # W4 & W8 extreme SwiGLU fixtures: x = 1.0, gate rows = -100.0 (q=-1, sc=100/512), up rows = 2^126 (q=+1, sc=2^117)
    x_sw = torch.ones((32, 512), dtype=torch.bfloat16)
    wq_sw = torch.empty((256, 64), dtype=torch.uint32)
    wq_sw[:128, :] = 0x77777777
    wq_sw[128:, :] = 0x99999999
    sc_sw = torch.empty((256, 4), dtype=torch.bfloat16)
    sc_sw[:128, :] = torch.tensor(100.0 / 512.0, dtype=torch.bfloat16)
    sc_sw[128:, :] = torch.tensor(2.0 ** 117, dtype=torch.bfloat16)
    write_bin(f"{fix_dir}/sw_ext_x.bin", x_sw)
    write_bin(f"{fix_dir}/sw_ext_w4_wq.bin", wq_sw)
    write_bin(f"{fix_dir}/sw_ext_w4_sc.bin", sc_sw)
    w8_sw = torch.empty((256, 512), dtype=torch.int8)
    w8_sw[:128, :] = -1
    w8_sw[128:, :] = 1
    sc8_sw = torch.empty((256,), dtype=torch.bfloat16)
    sc8_sw[:128] = torch.tensor(100.0 / 512.0, dtype=torch.bfloat16)
    sc8_sw[128:] = torch.tensor(2.0 ** 117, dtype=torch.bfloat16)
    write_bin(f"{fix_dir}/sw_ext_w8_wq.bin", w8_sw)
    write_bin(f"{fix_dir}/sw_ext_w8_sc.bin", sc8_sw)
    for dh, hq, hkv in ((64, 8, 2), (128, 6, 2)):
        write_bin(f"{fix_dir}/gqa_ext_kc_d{dh}.bin", torch.zeros((2, hkv, 64, dh), dtype=torch.bfloat16))
        write_bin(f"{fix_dir}/gqa_ext_vc_d{dh}.bin", torch.full((2, hkv, 64, dh), 2.0 ** 126, dtype=torch.bfloat16))
        vc = torch.zeros((2, hkv, 64, dh), dtype=torch.bfloat16)
        vc[:, :, 0, 0] = 2.0 ** 126
        vc[:, :, 56, 0] = -(2.0 ** 126)
        vc[:, :, 0, 1] = 2.0 ** 126
        vc[:, :, 57, 1] = -(2.0 ** 126)
        write_bin(f"{fix_dir}/gqa_cancel_vc_d{dh}.bin", vc)
        # Adversarial GQA v2 fixtures: nonuniform-score cancellation, deep-score [-90]*2^126
        qa = torch.zeros((2, (hq + 2 * hkv) * dh), dtype=torch.bfloat16)
        for h in range(hq):
            qa[:, h * dh] = 1.0
        write_bin(f"{fix_dir}/gqa_adv_qkv_d{dh}.bin", qa)
        knu = torch.zeros((2, hkv, 64, dh), dtype=torch.bfloat16)
        knu[:, :, 8, 0] = 4.0 * math.sqrt(dh)
        knu[:, :, 16, 0] = 8.0 * math.sqrt(dh)
        knu[:, :, 25, 0] = 12.0 * math.sqrt(dh)
        write_bin(f"{fix_dir}/gqa_nu_kc_d{dh}.bin", knu)
        kdp = torch.zeros((2, hkv, 2, dh), dtype=torch.bfloat16)
        kdp[:, :, 1, 0] = -90.0 * math.sqrt(dh)
        vdp = torch.zeros((2, hkv, 2, dh), dtype=torch.bfloat16)
        vdp[:, :, 1, :] = 2.0 ** 126
        write_bin(f"{fix_dir}/gqa_deep_kc_d{dh}.bin", kdp)
        write_bin(f"{fix_dir}/gqa_deep_vc_d{dh}.bin", vdp)
        # Near-equal-score extreme-V fixture: dot=[0, 2^-17, 256], V=[-2^126, +2^126, 0] (erased by f32 s-ma)
        knq = torch.zeros((2, hkv, 64, dh), dtype=torch.bfloat16)
        knq[:, :, 8, 0] = 2.0 ** -17
        knq[:, :, 16, 0] = 256.0
        vnq = torch.zeros((2, hkv, 64, dh), dtype=torch.bfloat16)
        vnq[:, :, 0, :] = -(2.0 ** 126)
        vnq[:, :, 8, :] = 2.0 ** 126
        write_bin(f"{fix_dir}/gqa_neareq_kc_d{dh}.bin", knq)
        write_bin(f"{fix_dir}/gqa_neareq_vc_d{dh}.bin", vnq)
        # Non-power-of-two exact cancellation (S=64 cached for d64, S=72 streaming for d128):
        # scores [0, 0, 1] at tokens 0, 8 (same warp), 16; V = +/-(1 + 2^-7)*2^126 (breaks under fma.rn.f64).
        s_ext = 64 if dh == 64 else 72
        knp = torch.zeros((2, hkv, s_ext, dh), dtype=torch.bfloat16)
        knp[:, :, 16, 0] = float(math.sqrt(dh))
        vnp = torch.zeros((2, hkv, s_ext, dh), dtype=torch.bfloat16)
        v_npo2 = (1.0 + 2.0 ** -7) * (2.0 ** 126)
        vnp[:, :, 0, :] = v_npo2
        vnp[:, :, 8, :] = -v_npo2
        write_bin(f"{fix_dir}/gqa_npo2_kc_d{dh}.bin", knp)
        write_bin(f"{fix_dir}/gqa_npo2_vc_d{dh}.bin", vnp)
        kmv = torch.zeros((2, hkv, 64, dh), dtype=torch.bfloat16); kmv[:, :, 15::16, 0] = -64.0
        write_bin(f"{fix_dir}/tc_maxv_kc_d{dh}.bin", kmv); write_bin(f"{fix_dir}/tc_maxv_vc_d{dh}.bin", torch.full((2, hkv, 64, dh), 0x7F7F, dtype=torch.uint16).view(torch.bfloat16))
        dsub = 400.0 if dh == 64 else 564.0; ksub = torch.zeros((2, hkv, 72, dh), dtype=torch.bfloat16); ksub[:, :, 16:32, 0] = -dsub; ksub[:, :, 64:, 0] = dsub; write_bin(f"{fix_dir}/tc_sub_kc_d{dh}.bin", ksub); qnt = torch.zeros((2, (hq + 2 * hkv) * dh), dtype=torch.bfloat16); knt = torch.zeros((2, hkv, 16, dh), dtype=torch.bfloat16); vnt = torch.zeros((2, hkv, 16, dh), dtype=torch.bfloat16); qnt[:, 0:hq * dh:dh] = 1.0; qnt[:, 1:hq * dh:dh] = 1.0; knt[:, :, :, 0] = 50331648.0; knt[:, :, 0, 1] = 8.0; knt[:, :, 1:, 1] = 12.0; vnt[:, :, 0, :] = 1.0; write_bin(f"{fix_dir}/tc_nt_qkv_d{dh}.bin", qnt); write_bin(f"{fix_dir}/tc_nt_kc_d{dh}.bin", knt); write_bin(f"{fix_dir}/tc_nt_vc_d{dh}.bin", vnt)
        if dh == 64:
            vni = torch.zeros((2, hkv, 64, 64), dtype=torch.bfloat16); vni[0, :, 0, :] = float("nan"); vni[1, :, 0, :] = float("inf"); kss = torch.zeros((2, hkv, 64, 64), dtype=torch.bfloat16); kss[:, :, 0, 0] = 2.0 ** 127; kss[:, :, 1:, 0] = -(2.0 ** 127); vss = torch.ones((2, hkv, 64, 64), dtype=torch.bfloat16); vss[:, :, 0, :] = 0.0
            write_bin(f"{fix_dir}/tc_sub_vc_d64.bin", torch.full((2, hkv, 72, 64), -2.5, dtype=torch.bfloat16)); write_bin(f"{fix_dir}/tc_naninf_vc_d64.bin", vni); write_bin(f"{fix_dir}/tc_sscale_kc_d64.bin", kss); write_bin(f"{fix_dir}/tc_sscale_vc_d64.bin", vss)
        else:
            kt72, vt72 = torch.zeros((2, hkv, 72, 128), dtype=torch.bfloat16), torch.full((2, hkv, 72, 128), -1.0, dtype=torch.bfloat16)
            kt72[:, :, :64, 0], kt72[:, :, 64:, 0] = -8.0 * math.sqrt(128), 8.0 * math.sqrt(128); vt72[:, :, 64:, 0::2], vt72[:, :, 64:, 1::2] = 3.5, -2.25
            write_bin(f"{fix_dir}/tc_s72_tail_kc_d128.bin", kt72); write_bin(f"{fix_dir}/tc_s72_tail_vc_d128.bin", vt72)
            khs = torch.zeros((2, hkv, 64, 128), dtype=torch.bfloat16); khs[:, :, 0, 0] = 2.0; kss1 = torch.zeros((2, hkv, 65, 128), dtype=torch.bfloat16); kss1[:, :, :64, 0] = -(2.0 ** 127); kss1[:, :, 64, 0] = 2.0 ** 127; vss1 = torch.ones((2, hkv, 65, 128), dtype=torch.bfloat16); vss1[:, :, 64, :] = 0.0; write_bin(f"{fix_dir}/tc_hscale_kc_d128.bin", khs); write_bin(f"{fix_dir}/tc_sscale_kc_d128.bin", kss1); write_bin(f"{fix_dir}/tc_sscale_vc_d128.bin", vss1)
            write_bin(f"{fix_dir}/bc128_ext_v.bin", torch.full((128, 256), 2.0 ** 126, dtype=torch.bfloat16)); write_bin(f"{fix_dir}/bc128_maxv_v.bin", torch.full((128, 256), 0x7F7F, dtype=torch.uint16).view(torch.bfloat16))
            g2 = torch.Generator().manual_seed(42); q256, k256, v256 = (torch.randn((256, 768), generator=g2, dtype=torch.float32) * 0.4).to(torch.bfloat16), (torch.randn((256, 256), generator=g2, dtype=torch.float32) * 0.4).to(torch.bfloat16), (torch.randn((256, 256), generator=g2, dtype=torch.float32) * 0.4).to(torch.bfloat16); qh, kh = torch.zeros((128, 768), dtype=torch.bfloat16), torch.zeros((128, 256), dtype=torch.bfloat16); qh[:, 0::128] = 1.0; kh[0, 0::128] = 2.0; kbs = torch.zeros((128, 256), dtype=torch.bfloat16); kbs[0, 0::128] = 2.0 ** 127; kbs[1:, 0::128] = -(2.0 ** 127); vbs = torch.ones((128, 256), dtype=torch.bfloat16); vbs[0, :] = 0.0; vbn = torch.zeros((128, 256), dtype=torch.bfloat16); vbn[0, :128] = float("nan"); vbn[0, 128:] = float("inf"); qbnt = torch.zeros((128, 768), dtype=torch.bfloat16); qbnt[:, 0::128] = 1.0; qbnt[:, 1::128] = 1.0; kbnt = torch.zeros((128, 256), dtype=torch.bfloat16); kbnt[:, 0::128] = 50331648.0; kbnt[0, 1::128] = 8.0; kbnt[1:, 1::128] = 12.0; vbnt = torch.zeros((128, 256), dtype=torch.bfloat16); vbnt[0, :] = 1.0; r64nt = torch.cat([qbnt, kbnt, vbnt], dim=1); write_bin(f"{fix_dir}/bc128_s256_q.bin", q256); write_bin(f"{fix_dir}/bc128_s256_k.bin", k256); write_bin(f"{fix_dir}/bc128_s256_v.bin", v256); write_bin(f"{fix_dir}/bc128_hs_q.bin", qh); write_bin(f"{fix_dir}/bc128_hs_k.bin", kh); write_bin(f"{fix_dir}/bc128_ss_k.bin", kbs); write_bin(f"{fix_dir}/bc128_ss_v.bin", vbs); write_bin(f"{fix_dir}/bc128_ni_v.bin", vbn); write_bin(f"{fix_dir}/bc128_nt_q.bin", qbnt); write_bin(f"{fix_dir}/bc128_nt_k.bin", kbnt); write_bin(f"{fix_dir}/bc128_nt_v.bin", vbnt); write_bin(f"{fix_dir}/r64_nt_qkv.bin", r64nt); write_bin(f"{fix_dir}/r64_id_cos.bin", torch.ones((128, 64), dtype=torch.float32))
        # Huge exact BF16-input dots differing by 1 (6262818231812096 vs 6262818231812097, S=64 d64 / S=72 d128):
        # erased if scaled before subtracting max.
        qbd = torch.zeros((2, (hq + 2 * hkv) * dh), dtype=torch.bfloat16)
        for h in range(hq):
            qbd[:, h * dh] = 2.0 ** 26
            qbd[:, h * dh + 1] = 1.0
        kbd = torch.zeros((2, hkv, s_ext, dh), dtype=torch.bfloat16)
        kbd[:, :, :, 0] = -(2.0 ** 26)
        kbd[:, :, 0, 0] = (89.0 / 64.0) * (2.0 ** 26)
        kbd[:, :, 1, 0] = (89.0 / 64.0) * (2.0 ** 26)
        kbd[:, :, 1, 1] = 1.0
        vbd = torch.zeros((2, hkv, s_ext, dh), dtype=torch.bfloat16)
        vbd[:, :, 0, :] = -1.0
        vbd[:, :, 1, :] = 1.0
        write_bin(f"{fix_dir}/gqa_bigdot_qkv_d{dh}.bin", qbd)
        write_bin(f"{fix_dir}/gqa_bigdot_kc_d{dh}.bin", kbd)
        write_bin(f"{fix_dir}/gqa_bigdot_vc_d{dh}.bin", vbd)
        # Direct FP64->BF16 RNE midpoint anti-double-rounding fixture (S=64 cached d64, S=72 streaming d128):
        # sum(V)/S = 1.0 + 2^-8 + 2^-20/S -> FP64->FP32->BF16 double-rounds to 0x3f80; direct RNE gives 0x3f81.
        kmd = torch.zeros((2, hkv, s_ext, dh), dtype=torch.bfloat16)
        vmd = torch.zeros((2, hkv, s_ext, dh), dtype=torch.bfloat16)
        vmd[:, :, 0, :] = float(s_ext)
        vmd[:, :, 1, :] = float(s_ext) / 256.0
        vmd[:, :, 2, :] = 2.0 ** -20
        write_bin(f"{fix_dir}/gqa_mid_kc_d{dh}.bin", kmd)
        write_bin(f"{fix_dir}/gqa_mid_vc_d{dh}.bin", vmd)
        # Parallel binary64 reduction-order witnesses:
        # 1) Dot XOR warp-butterfly order: lanes 0, 1, 2 (k = 0, nd, 2*nd where nd = dh//32) hold [2^60, -2^60, 1],
        #    V[0]=+1, V[1]=-1 -> butterfly mask 2 absorbs 1 into 2^60 before mask 1 cancels -> 0x0000 (vs sequential 0x3b08/0x3aa8).
        nd_lane = dh // 32
        qdo = torch.zeros((2, (hq + 2 * hkv) * dh), dtype=torch.bfloat16)
        for h in range(hq):
            qdo[:, h * dh] = 1.0
            qdo[:, h * dh + nd_lane] = 1.0
            qdo[:, h * dh + 2 * nd_lane] = 1.0
        kdo = torch.zeros((2, hkv, s_ext, dh), dtype=torch.bfloat16)
        kdo[:, :, 0, 0] = 2.0 ** 60
        kdo[:, :, 0, nd_lane] = -(2.0 ** 60)
        kdo[:, :, 0, 2 * nd_lane] = 1.0
        vdo = torch.zeros((2, hkv, s_ext, dh), dtype=torch.bfloat16)
        vdo[:, :, 0, :] = 1.0
        vdo[:, :, 1, :] = -1.0
        write_bin(f"{fix_dir}/gqa_dotord_qkv_d{dh}.bin", qdo)
        write_bin(f"{fix_dir}/gqa_dotord_kc_d{dh}.bin", kdo)
        write_bin(f"{fix_dir}/gqa_dotord_vc_d{dh}.bin", vdo)
        # 2) Value 8-warp strided bucket order: uniform K=0, V[0]=+2^126, V[1]=1, V[8]=-2^126 -> warp 0 cancels (0,8) -> 1/S (0x3c80/0x3c64 vs sequential 0x0000).
        vvo = torch.zeros((2, hkv, s_ext, dh), dtype=torch.bfloat16)
        vvo[:, :, 0, :] = 2.0 ** 126
        vvo[:, :, 1, :] = 1.0
        vvo[:, :, 8, :] = -(2.0 ** 126)
        write_bin(f"{fix_dir}/gqa_valord_vc_d{dh}.bin", vvo)
        # 3) Value left-to-right 8-warp sm[0..7] merge witness: uniform K=0, V[0]=+2^126, V[1]=1, V[4]=-2^126 ->
        #    ((+2^126 + 1) + 0 + 0) + (-2^126) = 0x0000 (distinguishes sequential sm[0..7] fold from paired (0,4)+(1,5) which gives 0x3c80/0x3c64).
        vvm = torch.zeros((2, hkv, s_ext, dh), dtype=torch.bfloat16)
        vvm[:, :, 0, :] = 2.0 ** 126
        vvm[:, :, 1, :] = 1.0
        vvm[:, :, 4, :] = -(2.0 ** 126)
        write_bin(f"{fix_dir}/gqa_valmerge_vc_d{dh}.bin", vvm)
    # Constant max-finite BF16 V=0x7f7f with S=327680 unequal scores (would overflow to +Inf under f32 denominator)
    qm = torch.zeros((1, 3 * 64), dtype=torch.bfloat16)
    qm[0, 0] = 1.0
    km = torch.full((1, 1, 327680, 64), 0.0, dtype=torch.bfloat16)
    km[:, :, :, 0] = -16.8 * 8.0
    km[:, :, :8, 0] = 0.0
    vmax = torch.tensor([0x7F7F], dtype=torch.uint16).view(torch.bfloat16).item()
    vm = torch.full((1, 1, 327680, 64), vmax, dtype=torch.bfloat16)
    write_bin(f"{fix_dir}/gqa_vmax_qkv_d64.bin", qm)
    write_bin(f"{fix_dir}/gqa_vmax_kc_d64.bin", km)
    write_bin(f"{fix_dir}/gqa_vmax_vc_d64.bin", vm)

def require(cond: bool, msg: str):
    if not cond:
        raise RuntimeError(msg)

def f64_to_bf16_u16_rne(val: float) -> int:
    # Direct IEEE round-to-nearest-even from float64 to BF16 uint16 (zero intermediate FP32 double-rounding).
    require(math.isfinite(val), f"expected finite float64, got {val}")
    if val == 0.0:
        return 0x8000 if math.copysign(1.0, val) < 0.0 else 0x0000
    bits = struct.unpack("<Q", struct.pack("<d", val))[0]
    sign = (bits >> 63) & 1
    exp = ((bits >> 52) & 0x7FF) - 1023
    sig = (1 << 52) | (bits & ((1 << 52) - 1))
    if exp >= -126:
        shift = 45  # keep 8 bits (1 hidden + 7 frac)
        q = sig >> shift
        rem = sig & ((1 << shift) - 1)
        half = 1 << (shift - 1)
        if rem > half or (rem == half and (q & 1) == 1):
            q += 1
            if q == 256:
                q = 128
                exp += 1
        require(exp <= 127, f"BF16 overflow for {val}")
        return (sign << 15) | ((exp + 127) << 7) | (q & 0x7F)
    shift = 45 + (-126 - exp)
    if shift >= 60:
        return sign << 15
    q = sig >> shift
    rem = sig & ((1 << shift) - 1)
    half = 1 << (shift - 1)
    if rem > half or (rem == half and (q & 1) == 1):
        q += 1
    if q >= 128:
        return (sign << 15) | (1 << 7)
    return (sign << 15) | (q & 0x7F)

def bf16_ulp_dist(got_u16: torch.Tensor, ref_u16: int) -> int:
    def to_ord(u: torch.Tensor) -> torch.Tensor:
        i = u.to(torch.int32)
        return torch.where((i & 0x8000) != 0, -(i & 0x7FFF), i)
    r_ord = -(ref_u16 & 0x7FFF) if (ref_u16 & 0x8000) else ref_u16
    return int((to_ord(got_u16) - r_ord).abs().max().item())

def check_bf16_ulp(got: torch.Tensor, exp_f64: float, name: str, max_ulp: int = 1):
    require(bool(torch.isfinite(got).all().item()), f"{name} non-finite")
    ref_u16 = f64_to_bf16_u16_rne(exp_f64)
    got_u16 = got.view(torch.uint16)
    ulp = bf16_ulp_dist(got_u16, ref_u16)
    g0 = int(got_u16.reshape(-1)[0].item())
    require(ulp <= max_ulp, f"{name} exceeded {max_ulp} BF16 ULP: got=0x{g0:04x} ({got.reshape(-1)[0].item():.6e}) ref=0x{ref_u16:04x} ({exp_f64:.6e}) max_ulp={ulp}")
    print(f"  [PASS] {name:26s} got=0x{g0:04x} ref=0x{ref_u16:04x} ulp={ulp} (<= {max_ulp} BF16 ULP)", flush=True)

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

def verify_b2_op_outputs(fix_dir: str, out_dir: str, arch: str) -> int:
    def ref_rms64(x_, w_):
        xf = x_.to(torch.float64)
        inv = torch.rsqrt((xf * xf).mean(dim=-1, keepdim=True) + 1e-5)
        return (xf * inv * w_.to(torch.float64)).to(torch.bfloat16)

    xr2 = read_bin(f"{fix_dir}/rms_x_2048.bin", (4, 2048), torch.bfloat16, "cpu")
    check_parity(read_bin(f"{out_dir}/sw_fast.bin", (4, 1024), torch.bfloat16, "cpu"),
                 ref_swiglu(xr2[:, :1024], xr2[:, 1024:]), "swiglu_fast", 0.99995, 0.004)
    xr4 = read_bin(f"{fix_dir}/rms_x_4096.bin", (4, 4096), torch.bfloat16, "cpu")
    pr4 = read_bin(f"{fix_dir}/rms_p_4096.bin", (4, 4096), torch.bfloat16, "cpu")
    wr4 = read_bin(f"{fix_dir}/rms_w_4096.bin", (4096,), torch.bfloat16, "cpu")
    check_parity(read_bin(f"{out_dir}/sw_pair_fast.bin", (4, 4096), torch.bfloat16, "cpu"),
                 ref_swiglu(xr4, pr4), "swiglu_pair_fast", 0.99995, 0.004)
    ref_s4 = ((xr4.float() + pr4.float()) + (xr4.float() + pr4.float()) + xr4.float()).to(torch.bfloat16)
    check_parity(read_bin(f"{out_dir}/sum4_rms_ho.bin", (4, 4096), torch.bfloat16, "cpu"), ref_s4, "sum4_rms_ho", 0.99999, 0.001)
    check_parity(read_bin(f"{out_dir}/sum4_rms_xn.bin", (4, 4096), torch.bfloat16, "cpu"), ref_rms64(ref_s4, wr4), "sum4_rms_xn", 0.99999, 0.002)

    for dh, hq, hkv in ((64, 8, 2), (128, 6, 2)):
        qkv_d = (hq + 2 * hkv) * dh
        qkv = read_bin(f"{fix_dir}/fd_qkv_d{dh}.bin", (2, qkv_d), torch.bfloat16, "cpu")
        kc = read_bin(f"{fix_dir}/fd_kc_d{dh}.bin", (2, hkv, 64, dh), torch.bfloat16, "cpu").to(torch.float64)
        vc = read_bin(f"{fix_dir}/fd_vc_d{dh}.bin", (2, hkv, 64, dh), torch.bfloat16, "cpu").to(torch.float64)
        cs0 = read_bin(f"{fix_dir}/fd_cos_d{dh}.bin", (128, dh // 2), torch.float32, "cpu")[37].to(torch.float64)
        sn0 = read_bin(f"{fix_dir}/fd_sin_d{dh}.bin", (128, dh // 2), torch.float32, "cpu")[37].to(torch.float64)
        q0 = qkv[:, :hq * dh].view(2, hq, dh).to(torch.float64)
        qr = torch.cat([q0[..., :dh // 2] * cs0 - q0[..., dh // 2:] * sn0,
                        q0[..., dh // 2:] * cs0 + q0[..., :dh // 2] * sn0], dim=-1).to(torch.bfloat16).to(torch.float64)
        att = torch.softmax(torch.einsum("bhd,bhsd->bhs", qr, kc.repeat_interleave(hq // hkv, dim=1)) / math.sqrt(dh), dim=-1)
        ref_o = torch.einsum("bhs,bhsd->bhd", att, vc.repeat_interleave(hq // hkv, dim=1)).reshape(2, hq * dh).to(torch.bfloat16)
        check_parity(read_bin(f"{out_dir}/fdec_gqa_v2_d{dh}.bin", (2, hq * dh), torch.bfloat16, "cpu"), ref_o, f"fdec_gqa_v2_d{dh}", 0.99995, 0.005)
        check_parity(read_bin(f"{out_dir}/fdec_tc_gqa_d{dh}.bin", (2, hq * dh), torch.bfloat16, "cpu"), ref_o, f"fdec_tc_gqa_d{dh}", 0.99995, 0.005)

    xwg = read_bin(f"{fix_dir}/wg_x.bin", (128, 512), torch.bfloat16, "cpu")
    rwg = read_bin(f"{fix_dir}/wg_res.bin", (128, 256), torch.bfloat16, "cpu")
    wq8 = read_bin(f"{fix_dir}/w8_wg_wq.bin", (256, 512), torch.int8, "cpu")
    sc8 = read_bin(f"{fix_dir}/w8_wg_sc.bin", (256,), torch.bfloat16, "cpu")
    wq4 = read_bin(f"{fix_dir}/w4_wg_wq.bin", (256, 64), torch.uint32, "cpu")
    sc4 = read_bin(f"{fix_dir}/w4_wg_sc.bin", (256, 4), torch.bfloat16, "cpu")
    w4_deq = pt_dequant_w4_bf16(wq4, sc4)
    gu4_8 = ref_bf16_linear(xwg[:8], w4_deq)
    check_parity(read_bin(f"{out_dir}/w4_bm8_sw.bin", (8, 128), torch.bfloat16, "cpu"),
                 ref_swiglu(gu4_8[:, :128], gu4_8[:, 128:]), "w4_bm8_swiglu", 0.99995, 0.004)
    n_b2 = 9

    if arch == "sm_90a":
        x32, r32 = xwg[:32], rwg[:32]
        gu8_32 = ref_w8_linear(x32, wq8, sc8)
        gu4_32 = ref_bf16_linear(x32, w4_deq)
        check_parity(read_bin(f"{out_dir}/dec_w8_nr.bin", (32, 256), torch.bfloat16, "cpu"), gu8_32, "dec_w8_m64n64_nores", 0.99999, 0.001)
        check_parity(read_bin(f"{out_dir}/dec_w8_r.bin", (32, 256), torch.bfloat16, "cpu"), ref_w8_linear(x32, wq8, sc8, r32), "dec_w8_m64n64_res", 0.99999, 0.001)
        check_parity(read_bin(f"{out_dir}/dec_w8_sk.bin", (32, 256), torch.bfloat16, "cpu"), ref_w8_linear(x32, wq8, sc8, r32), "dec_w8_m64n64_sk4", 0.99999, 0.001)
        check_parity(read_bin(f"{out_dir}/dec_w8_sw.bin", (32, 128), torch.bfloat16, "cpu"), ref_swiglu(gu8_32[:, :128], gu8_32[:, 128:]), "dec_w8_m64n64_swiglu", 0.99995, 0.004)
        check_parity(read_bin(f"{out_dir}/dec_w4_nr.bin", (32, 256), torch.bfloat16, "cpu"), gu4_32, "dec_w4_m64n64_nores", 0.99999, 0.001)
        check_parity(read_bin(f"{out_dir}/dec_w4_r.bin", (32, 256), torch.bfloat16, "cpu"), ref_bf16_linear(x32, w4_deq, r32), "dec_w4_m64n64_res", 0.99999, 0.001)
        check_parity(read_bin(f"{out_dir}/dec_w4_sk.bin", (32, 256), torch.bfloat16, "cpu"), ref_bf16_linear(x32, w4_deq, r32), "dec_w4_m64n64_sk4", 0.99999, 0.001)
        check_parity(read_bin(f"{out_dir}/dec_w4_sw.bin", (32, 128), torch.bfloat16, "cpu"), ref_swiglu(gu4_32[:, :128], gu4_32[:, 128:]), "dec_w4_m64n64_swiglu", 0.99995, 0.004)
        for dh, hq, hkv in ((64, 8, 2), (128, 6, 2)):
            qkv = read_bin(f"{fix_dir}/fa_qkv_d{dh}.bin", (128, (hq + 2 * hkv) * dh), torch.bfloat16, "cpu")
            cs = read_bin(f"{fix_dir}/fd_cos_d{dh}.bin", (128, dh // 2), torch.float32, "cpu").to(torch.float64).unsqueeze(1)
            sn = read_bin(f"{fix_dir}/fd_sin_d{dh}.bin", (128, dh // 2), torch.float32, "cpu").to(torch.float64).unsqueeze(1)
            q = qkv[:, :hq * dh].view(128, hq, dh).to(torch.float64)
            k = qkv[:, hq * dh:(hq + hkv) * dh].view(128, hkv, dh).to(torch.float64)
            v = qkv[:, (hq + hkv) * dh:].view(128, hkv, dh).to(torch.float64).repeat_interleave(hq // hkv, dim=1)
            qr = torch.cat([q[..., :dh // 2] * cs - q[..., dh // 2:] * sn, q[..., dh // 2:] * cs + q[..., :dh // 2] * sn], dim=-1).to(torch.bfloat16).to(torch.float64)
            kr = torch.cat([k[..., :dh // 2] * cs - k[..., dh // 2:] * sn, k[..., dh // 2:] * cs + k[..., :dh // 2] * sn], dim=-1).to(torch.bfloat16).to(torch.float64).repeat_interleave(hq // hkv, dim=1)
            logits = torch.einsum("qhd,khd->hqk", qr, kr) / math.sqrt(dh)
            logits = logits.masked_fill(torch.triu(torch.ones((128, 128), dtype=torch.bool), diagonal=1).unsqueeze(0), float("-inf"))
            ref_fa = torch.einsum("hqk,khd->qhd", torch.softmax(logits, dim=-1), v).reshape(128, hq * dh).to(torch.bfloat16)
            check_parity(read_bin(f"{out_dir}/fa3_r64_d{dh}.bin", (128, hq * dh), torch.bfloat16, "cpu"), ref_fa, f"fa3_rope64_d{dh}", 0.99995, 0.005)
        check_parity(read_bin(f"{out_dir}/dec_w4_part_sk3.bin", (20, 160), torch.bfloat16, "cpu"),
                     ref_bf16_linear(xwg[:20], w4_deq[:160]), "dec_w4_partial_sk3", 0.99999, 0.001)
        qkv96 = read_bin(f"{fix_dir}/fa_qkv_d64.bin", (128, 12 * 64), torch.bfloat16, "cpu")[:96]
        cs96 = read_bin(f"{fix_dir}/fd_cos_d64.bin", (128, 32), torch.float32, "cpu")[:96].to(torch.float64).unsqueeze(1)
        sn96 = read_bin(f"{fix_dir}/fd_sin_d64.bin", (128, 32), torch.float32, "cpu")[:96].to(torch.float64).unsqueeze(1)
        q96 = qkv96[:, :512].view(96, 8, 64).to(torch.float64)
        k96 = qkv96[:, 512:640].view(96, 2, 64).to(torch.float64)
        v96 = qkv96[:, 640:].view(96, 2, 64).to(torch.float64).repeat_interleave(4, dim=1)
        qr96 = torch.cat([q96[..., :32] * cs96 - q96[..., 32:] * sn96, q96[..., 32:] * cs96 + q96[..., :32] * sn96], dim=-1).to(torch.bfloat16).to(torch.float64)
        kr96 = torch.cat([k96[..., :32] * cs96 - k96[..., 32:] * sn96, k96[..., 32:] * cs96 + k96[..., :32] * sn96], dim=-1).to(torch.bfloat16).to(torch.float64).repeat_interleave(4, dim=1)
        lg96 = (torch.einsum("qhd,khd->hqk", qr96, kr96) / 8.0).masked_fill(torch.triu(torch.ones((96, 96), dtype=torch.bool), diagonal=1).unsqueeze(0), float("-inf"))
        ref96 = torch.einsum("hqk,khd->qhd", torch.softmax(lg96, dim=-1), v96).reshape(96, 512).to(torch.bfloat16)
        check_parity(read_bin(f"{out_dir}/fa3_r64_d64_s96.bin", (96, 512), torch.bfloat16, "cpu"), ref96, "fa3_rope64_d64_s96", 0.99995, 0.005)
        gubf = ref_bf16_linear(x32, read_bin(f"{fix_dir}/bf_wg_w.bin", (256, 512), torch.bfloat16, "cpu"))
        check_parity(read_bin(f"{out_dir}/dec_bf64_sw.bin", (32, 128), torch.bfloat16, "cpu"), ref_swiglu(gubf[:, :128], gubf[:, 128:]), "dec_bf16_m64n64_sw", 0.99995, 0.005)
        check_parity(read_bin(f"{out_dir}/dec_bf128_sw.bin", (32, 128), torch.bfloat16, "cpu"), ref_swiglu(gubf[:, :128], gubf[:, 128:]), "dec_bf16_m64n128_sw", 0.99995, 0.005)
        for sl, fnm in ((128, "fa3_bc128_d128.bin"), (96, "fa3_bc128_d128_s96.bin")):
            qb = read_bin(f"{fix_dir}/fa_q_d128.bin", (128, 6 * 128), torch.bfloat16, "cpu")[:sl].view(sl, 6, 128).to(torch.float64)
            kb = read_bin(f"{fix_dir}/fa_k_d128.bin", (128, 2 * 128), torch.bfloat16, "cpu")[:sl].view(sl, 2, 128).to(torch.float64).repeat_interleave(3, dim=1)
            vb = read_bin(f"{fix_dir}/fa_v_d128.bin", (128, 2 * 128), torch.bfloat16, "cpu")[:sl].view(sl, 2, 128).to(torch.float64).repeat_interleave(3, dim=1)
            msk = torch.triu(torch.ones((sl, sl), dtype=torch.bool), diagonal=1).unsqueeze(0)
            lg = (torch.einsum("qhd,khd->hqk", qb, kb) / math.sqrt(128.0)).masked_fill(msk, float("-inf"))
            rfo = torch.einsum("hqk,khd->qhd", torch.softmax(lg, dim=-1), vb).reshape(sl, 6 * 128).to(torch.bfloat16)
            check_parity(read_bin(f"{out_dir}/{fnm}", (sl, 6 * 128), torch.bfloat16, "cpu"), rfo, fnm[:-4], 0.99995, 0.005)
        n_b2 += 16
    n_b2 += verify_b2_extreme_outputs(fix_dir, out_dir, arch)
    return n_b2

def verify_b2_extreme_outputs(fix_dir: str, out_dir: str, arch: str) -> int:
    for nm, exp_v in (("sum4_ext_2p64", 1.0), ("sum4_ext_2m80", 1.0), ("sum4_ext_zero_winf", 0.0)):
        got = read_bin(f"{out_dir}/{nm}.bin", (1, 4096), torch.bfloat16, "cpu").float()
        require(bool(torch.isfinite(got).all().item()), f"{nm} non-finite")
        require(bool((got - exp_v).abs().max().item() <= 0.02), f"{nm} expected {exp_v}, got min={got.min().item()} max={got.max().item()}")
        print(f"  [PASS] {nm:26s} min={got.min().item():.4f} max={got.max().item():.4f}", flush=True)
    got_nan = read_bin(f"{out_dir}/sum4_ext_nan.bin", (1, 4096), torch.bfloat16, "cpu").float()
    require(bool(torch.isnan(got_nan).all().item()), f"sum4_ext_nan failed NaN propagation: non-nan count={int((~torch.isnan(got_nan)).sum().item())}")
    print(f"  [PASS] {'sum4_ext_nan':26s} all 4096 elements NaN", flush=True)
    eg = read_bin(f"{fix_dir}/sw_ext_gu.bin", (4, 2048), torch.bfloat16, "cpu")
    ref_swe = ref_swiglu(eg[:, :1024], eg[:, 1024:])
    for nm, fn in (("swiglu_fast_ext_tail", "sw_fast_ext.bin"), ("swiglu_pair_ext_tail", "sw_pair_ext.bin")):
        got_swe = read_bin(f"{out_dir}/{fn}", (4, 1024), torch.bfloat16, "cpu")
        require(bool(torch.isfinite(got_swe).all().item()), f"{nm} non-finite")
        require(bool((got_swe.to(torch.float64)[:, 0] - ref_swe.to(torch.float64)[:, 0]).abs().max().item() < 1e-5),
                f"{nm}(-100,2^126) mismatch: got={got_swe[0,0].item()} ref={ref_swe[0,0].item()}")
        check_parity(got_swe, ref_swe, nm, 0.99995, 0.004)
    x_sw = read_bin(f"{fix_dir}/sw_ext_x.bin", (32, 512), torch.bfloat16, "cpu")
    wq_sw = read_bin(f"{fix_dir}/sw_ext_w4_wq.bin", (256, 64), torch.uint32, "cpu")
    sc_sw = read_bin(f"{fix_dir}/sw_ext_w4_sc.bin", (256, 4), torch.bfloat16, "cpu")
    gu_sw = ref_bf16_linear(x_sw, pt_dequant_w4_bf16(wq_sw, sc_sw))
    ref_sw8 = ref_swiglu(gu_sw[:8, :128], gu_sw[:8, 128:])
    got_sw8 = read_bin(f"{out_dir}/w4_bm8_sw_ext.bin", (8, 128), torch.bfloat16, "cpu")
    require(bool(torch.isfinite(got_sw8).all().item() and (got_sw8.to(torch.float64) - ref_sw8.to(torch.float64)).abs().max().item() < 1e-5),
            f"w4_bm8_sw_ext mismatch: got={got_sw8[0,0].item()} ref={ref_sw8[0,0].item()}")
    print(f"  [PASS] {'w4_bm8_swiglu_ext_tail':26s} got={got_sw8[0,0].item():.6f} ref={ref_sw8[0,0].item():.6f}", flush=True)
    for dh, hq in ((64, 8), (128, 6)):
        exp_g = float(torch.tensor(2.0 ** 126, dtype=torch.bfloat16).item())
        for pref in ("fdec_gqa_v2", "fdec_tc_gqa"):
            got_g = read_bin(f"{out_dir}/{pref}_ext_d{dh}.bin", (2, hq * dh), torch.bfloat16, "cpu").to(torch.float64)
            require(bool(torch.isfinite(got_g).all().item()), f"{pref}_ext_d{dh} non-finite")
            rel_e = float((got_g - exp_g).abs().max().item() / exp_g)
            require(rel_e <= 0.02, f"{pref}_ext_d{dh} rel_err={rel_e}")
            print(f"  [PASS] {f'{pref}_ext_d{dh}':26s} rel_err={rel_e:.5f} (V=2^126 finite)", flush=True)
            got_c = read_bin(f"{out_dir}/{pref}_cancel_d{dh}.bin", (2, hq * dh), torch.bfloat16, "cpu").view(torch.uint16).to(torch.int32)
            require(bool((got_c == 0x0000).all().item()), f"{pref}_cancel_d{dh} got min=0x{int(got_c.min().item()):04x} max=0x{int(got_c.max().item()):04x}")
            print(f"  [PASS] {f'{pref}_cancel_d{dh}':26s} BITWISE_EXACT 0x0000 (isolated pair cancellation)", flush=True)
        got_nu = read_bin(f"{out_dir}/fdec_gqa_v2_nu_cancel_d{dh}.bin", (2, hq * dh), torch.bfloat16, "cpu").view(torch.uint16).to(torch.int32)
        require(bool((got_nu == 0x0000).all().item()),
                f"fdec_gqa_v2_nu_cancel_d{dh} expected bitwise 0x0000, got min=0x{int(got_nu.min().item()):04x} max=0x{int(got_nu.max().item()):04x}")
        print(f"  [PASS] {f'fdec_gqa_v2_nu_cancel_d{dh}':26s} BITWISE_EXACT 0x0000 (nonuniform max cancellation)", flush=True)
        k1 = float(read_bin(f"{fix_dir}/gqa_deep_kc_d{dh}.bin", (2, 2, 2, dh), torch.bfloat16, "cpu")[0, 0, 1, 0].item())
        exp_dp = math.exp(k1 / math.sqrt(dh)) * (2.0 ** 126) / (1.0 + math.exp(k1 / math.sqrt(dh)))
        check_bf16_ulp(read_bin(f"{out_dir}/fdec_gqa_v2_deep_d{dh}.bin", (2, hq * dh), torch.bfloat16, "cpu"), exp_dp, f"fdec_gqa_v2_deep_d{dh}", 1)
        sc_nq = 1.0 / math.sqrt(dh)
        w0_nq, w8_nq = math.exp(-256.0 * sc_nq), math.exp(((2.0 ** -17) - 256.0) * sc_nq)
        exp_nq = (w8_nq - w0_nq) * (2.0 ** 126) / (1.0 + w8_nq + 62.0 * w0_nq)
        check_bf16_ulp(read_bin(f"{out_dir}/fdec_gqa_v2_neareq_d{dh}.bin", (2, hq * dh), torch.bfloat16, "cpu"), exp_nq, f"fdec_gqa_v2_neareq_d{dh}", 1)
        got_np = read_bin(f"{out_dir}/fdec_gqa_v2_npo2_cancel_d{dh}.bin", (2, hq * dh), torch.bfloat16, "cpu").view(torch.uint16).to(torch.int32)
        require(bool((got_np == 0x0000).all().item()),
                f"fdec_gqa_v2_npo2_cancel_d{dh} expected bitwise 0x0000, got min=0x{int(got_np.min().item()):04x} max=0x{int(got_np.max().item()):04x}")
        print(f"  [PASS] {f'fdec_gqa_v2_npo2_cancel_d{dh}':26s} BITWISE_EXACT 0x0000 (non-pow2 pair cancellation)", flush=True)
        w0_bd = math.exp(-1.0 / math.sqrt(dh))
        exp_bd = (1.0 - w0_bd) / (1.0 + w0_bd)
        got_bd = read_bin(f"{out_dir}/fdec_gqa_v2_bigdot_d{dh}.bin", (2, hq * dh), torch.bfloat16, "cpu")
        check_bf16_ulp(got_bd, exp_bd, f"fdec_gqa_v2_bigdot_d{dh}", 0 if dh == 64 else 1)
        s_ext = 64 if dh == 64 else 72
        exp_mid = (float(s_ext) + float(s_ext) / 256.0 + 2.0 ** -20) / float(s_ext)
        got_mid = read_bin(f"{out_dir}/fdec_gqa_v2_mid_d{dh}.bin", (2, hq * dh), torch.bfloat16, "cpu")
        check_bf16_ulp(got_mid, exp_mid, f"fdec_gqa_v2_mid_d{dh}", 0)
        got_do = read_bin(f"{out_dir}/fdec_gqa_v2_dotorder_d{dh}.bin", (2, hq * dh), torch.bfloat16, "cpu").view(torch.uint16).to(torch.int32)
        require(bool((got_do == 0x0000).all().item()),
                f"fdec_gqa_v2_dotorder_d{dh} expected bitwise 0x0000 (XOR warp-butterfly order), got min=0x{int(got_do.min().item()):04x} max=0x{int(got_do.max().item()):04x}")
        print(f"  [PASS] {f'fdec_gqa_v2_dotorder_d{dh}':26s} BITWISE_EXACT 0x0000 (XOR butterfly dot order)", flush=True)
        got_vo = read_bin(f"{out_dir}/fdec_gqa_v2_valorder_d{dh}.bin", (2, hq * dh), torch.bfloat16, "cpu")
        check_bf16_ulp(got_vo, 1.0 / float(s_ext), f"fdec_gqa_v2_valorder_d{dh}", 0)
        got_vmg = read_bin(f"{out_dir}/fdec_gqa_v2_valmerge_d{dh}.bin", (2, hq * dh), torch.bfloat16, "cpu").view(torch.uint16).to(torch.int32)
        require(bool((got_vmg == 0x0000).all().item()),
                f"fdec_gqa_v2_valmerge_d{dh} expected bitwise 0x0000 (sequential sm[0..7] 8-warp fold), got min=0x{int(got_vmg.min().item()):04x} max=0x{int(got_vmg.max().item()):04x}")
        print(f"  [PASS] {f'fdec_gqa_v2_valmerge_d{dh}':26s} BITWISE_EXACT 0x0000 (left-to-right 8-warp sm[0..7] fold)", flush=True)
    for dh, hq in ((64, 8), (128, 6)):
        gmv = read_bin(f"{out_dir}/fdec_tc_gqa_maxv_d{dh}.bin", (2, hq * dh), torch.bfloat16, "cpu").view(torch.uint16).to(torch.int32)
        require(bool((gmv == 0x7F7F).all().item()), f"fdec_tc_gqa_maxv_d{dh} got min=0x{int(gmv.min().item()):04x}"); print(f"  [PASS] {f'fdec_tc_gqa_maxv_d{dh}':26s} BITWISE_EXACT 0x7f7f", flush=True)
    gt72, rt72 = read_bin(f"{out_dir}/fdec_tc_gqa_s72_tail_d128.bin", (2, 6, 128), torch.bfloat16, "cpu").to(torch.float64), torch.empty((2, 6, 128), dtype=torch.float64); rt72[:, :, 0::2], rt72[:, :, 1::2] = 3.5, -2.25
    require(bool(torch.isfinite(gt72).all().item() and (gt72 - rt72).abs().max().item() < 0.05), f"fdec_tc_gqa_s72_tail_d128 err={(gt72 - rt72).abs().max().item()}")
    gsz = read_bin(f"{out_dir}/fdec_tc_gqa_subnorm_zero_d128.bin", (2, 768), torch.bfloat16, "cpu").view(torch.uint16).to(torch.int32); require(bool((gsz == 0).all().item()), f"subnorm_zero max=0x{int(gsz.max().item()):04x}")
    gsn = read_bin(f"{out_dir}/fdec_tc_gqa_subnorm_neg_d64.bin", (2, 512), torch.bfloat16, "cpu").to(torch.float64); require(bool(torch.isfinite(gsn).all().item() and (gsn + 2.5).abs().max().item() < 0.05), f"subnorm_neg err={(gsn + 2.5).abs().max().item()}")
    ghs = read_bin(f"{out_dir}/fdec_tc_gqa_huge_scale_d128.bin", (2, 768), torch.bfloat16, "cpu").view(torch.uint16).to(torch.int32); require(bool((ghs == 0).all().item()), f"huge_scale max=0x{int(ghs.max().item()):04x}")
    gni = read_bin(f"{out_dir}/fdec_tc_gqa_nan_inf_d64.bin", (2, 512), torch.bfloat16, "cpu").to(torch.float32); require(bool(torch.isnan(gni[0]).all().item() and torch.isposinf(gni[1]).all().item()), "nan_inf failed")
    gss64, gss128 = read_bin(f"{out_dir}/fdec_tc_gqa_small_scale_d64.bin", (2, 512), torch.bfloat16, "cpu").to(torch.float64), read_bin(f"{out_dir}/fdec_tc_gqa_small_scale_d128.bin", (2, 768), torch.bfloat16, "cpu").to(torch.float64); exp64, exp65 = 63.0 * math.exp(-4.0) / (1.0 + 63.0 * math.exp(-4.0)), 64.0 * math.exp(-4.0) / (1.0 + 64.0 * math.exp(-4.0)); require(bool(torch.isfinite(gss64).all().item() and (gss64 - exp64).abs().max().item() < 0.01 and torch.isfinite(gss128).all().item() and (gss128 - exp65).abs().max().item() < 0.01), f"small_scale err64={(gss64 - exp64).abs().max().item()} err128={(gss128 - exp65).abs().max().item()}")
    gnt64, gnt128 = read_bin(f"{out_dir}/fdec_tc_gqa_neartie_d64.bin", (2, 512), torch.bfloat16, "cpu").view(torch.uint16).to(torch.int32), read_bin(f"{out_dir}/fdec_tc_gqa_neartie_d128.bin", (2, 768), torch.bfloat16, "cpu").view(torch.uint16).to(torch.int32); got_vm = read_bin(f"{out_dir}/fdec_gqa_v2_vmax_d64.bin", (1, 64), torch.bfloat16, "cpu").view(torch.uint16).to(torch.int32); require(bool((gnt64 == 0x3D1F).all().item() and (gnt128 == 0x3D1F).all().item() and (got_vm == 0x7F7F).all().item()), f"neartie/vmax failed nt64=0x{int(gnt64.min().item()):04x} nt128=0x{int(gnt128.min().item()):04x}"); print("  [PASS] R6 TC GQA subnorm/huge/small/neartie(0x3d1f)/NaN/+Inf + vmax_d64 passed", flush=True); cnt = 45
    if arch == "sm_90a":
        for nm, fn, want in (("fa3_bc128_ext_d128", "fa3_bc128_ext_d128.bin", 0x7E80), ("fa3_bc128_maxv_d128", "fa3_bc128_maxv_d128.bin", 0x7F7F)):
            check_bf16_ulp(read_bin(f"{out_dir}/{fn}", (128, 768), torch.bfloat16, "cpu"), float(torch.tensor(want, dtype=torch.uint16).view(torch.bfloat16).item()), nm, 2)
        q256, k256, v256 = read_bin(f"{fix_dir}/bc128_s256_q.bin", (256, 6, 128), torch.bfloat16, "cpu").to(torch.float64), read_bin(f"{fix_dir}/bc128_s256_k.bin", (256, 2, 128), torch.bfloat16, "cpu").to(torch.float64), read_bin(f"{fix_dir}/bc128_s256_v.bin", (256, 2, 128), torch.bfloat16, "cpu").to(torch.float64)
        k256r, v256r = k256.repeat_interleave(3, dim=1), v256.repeat_interleave(3, dim=1); sc256 = torch.einsum("qhd,khd->hqk", q256, k256r) * (1.0 / math.sqrt(128.0))
        sc256.masked_fill_(torch.triu(torch.ones((256, 256), dtype=torch.bool), 1), float("-inf")); r256 = torch.einsum("hqk,khd->qhd", torch.softmax(sc256, dim=-1), v256r).reshape(256, 768)
        check_parity(read_bin(f"{out_dir}/fa3_bc128_s256_d128.bin", (256, 768), torch.bfloat16, "cpu"), r256, "fa3_bc128_s256_d128", 0.9999, 0.005)
        bhs, bss, bni, bnt, rnt = read_bin(f"{out_dir}/fa3_bc128_huge_scale_d128.bin", (128, 768), torch.bfloat16, "cpu").view(torch.uint16).to(torch.int32), read_bin(f"{out_dir}/fa3_bc128_small_scale_d128.bin", (128, 768), torch.bfloat16, "cpu").to(torch.float64), read_bin(f"{out_dir}/fa3_bc128_nan_inf_d128.bin", (128, 768), torch.bfloat16, "cpu").to(torch.float32), read_bin(f"{out_dir}/fa3_bc128_neartie_d128.bin", (128, 768), torch.bfloat16, "cpu").view(torch.uint16).to(torch.int32), read_bin(f"{out_dir}/fa3_r64_neartie_d128.bin", (128, 768), torch.bfloat16, "cpu").view(torch.uint16).to(torch.int32); require(bool((bhs == 0).all().item() and (bss[63] - exp64).abs().max().item() < 0.01 and torch.isnan(bni[:, :384]).all().item() and torch.isposinf(bni[:, 384:]).all().item() and (bnt[15] == 0x3D1F).all().item() and (rnt[15] == 0x3D1F).all().item()), f"fa3 r6 failed bnt=0x{int(bnt[15].min().item()):04x} rnt=0x{int(rnt[15].min().item()):04x}")
        cnt += 8; ref_sw32 = ref_swiglu(gu_sw[:, :128], gu_sw[:, 128:])
        for nm, fn in (("dec_w4_swiglu_ext_tail", "dec_w4_sw_ext.bin"), ("dec_w8_swiglu_ext_tail", "dec_w8_sw_ext.bin")):
            got_sw32 = read_bin(f"{out_dir}/{fn}", (32, 128), torch.bfloat16, "cpu")
            require(bool(torch.isfinite(got_sw32).all().item() and (got_sw32.to(torch.float64) - ref_sw32.to(torch.float64)).abs().max().item() < 1e-5), f"{nm} mismatch")
            print(f"  [PASS] {nm:26s} got={got_sw32[0,0].item():.6f} ref={ref_sw32[0,0].item():.6f}", flush=True)
        cnt += 2
    return cnt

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

    n_pass = 39 + verify_b2_op_outputs(fix_dir, out_dir, arch)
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
