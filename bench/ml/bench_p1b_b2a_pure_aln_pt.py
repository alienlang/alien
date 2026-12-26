#!/usr/bin/env python3
"""Dual-Arch (A100 sm_80 + Hopper H100 sm_90/sm_90a) Pure-Alien Tier P1-B Batch 2A
Orchestrator, PyTorch CUDA-Graph Comparator (on-device CUDA events), and Live Float64
Relative-L2 Parity Verifier for all 29 canonical cells across 4 RecSys core suites:
  - recsys_cross  (7 cells: Low-Rank DCN-v2 + Dense Bilinear-FM)
  - recsys_mmoe   (8 cells: Fused Multi-Task MMoE/PLE Gate + Combine)
  - recsys_loss   (6 cells: Fused Multi-Task BCE & Focal Loss + Calibration)
  - listwise_attn (8 cells: Short-List Self-Attention & PMA Cross-Attention)
"""

import argparse
import hashlib
import json
import os
import re
import subprocess
import sys
from datetime import datetime, timezone
from pathlib import Path
from typing import Dict, List, Tuple

import numpy as np
import torch
import torch.nn.functional as F

CANONICAL_CELLS: Dict[str, List[str]] = {
    "recsys_cross": [
        "dcn_lr2_bf16_b4096_d1024_r128_fwd",
        "dcn_lr2_bf16_b4096_d1024_r128_train",
        "dcn_lr2_silu_bf16_b4096_d1024_r128_train",
        "dcn_lr2_bf16_b4096_d2048_r256_train",
        "bfm_bf16_b4096_d1024_r128_fwd",
        "bfm_bf16_b4096_d1024_r128_train",
        "bfm_f32_b4096_d1024_r128_train",
    ],
    "recsys_mmoe": [
        "mmoe_b4096_t4_e6_h512_bf16_fwd",
        "mmoe_b4096_t4_e6_h512_bf16_train",
        "mmoe_b4096_t7_e6_h512_bf16_fwd",
        "mmoe_b4096_t7_e6_h512_bf16_train",
        "mmoe_b2048_t15_e8_h512_bf16_fwd",
        "mmoe_b2048_t15_e8_h512_bf16_train",
        "mmoe_b2048_t7_e6_h512_f32_fwd",
        "mmoe_b2048_t7_e6_h512_f32_train",
    ],
    "recsys_loss": [
        "bce_f32_b4096_t7",
        "bce_bf16_b4096_t8",
        "bce_f32_b10240_t3",
        "focal_f32_b4096_t7",
        "focal_bf16_b4096_t8",
        "focal_f32_b10240_t3",
    ],
    "listwise_attn": [
        "self_20x20_d64_bf16_fwd",
        "self_20x20_d64_bf16_train",
        "self_15x15_d64_bf16_fwd",
        "self_15x15_d64_bf16_train",
        "self_20x20_d64_f32_train",
        "pma_16x128_d64_bf16_fwd",
        "pma_32x256_d128_bf16_fwd",
        "pma_32x256_d128_bf16_train",
    ],
}

DCN_SPECS = [
    ("dcn_lr2_bf16_b4096_d1024_r128_fwd", "bf16", "none", 4096, 1024, 128, 2, False),
    ("dcn_lr2_bf16_b4096_d1024_r128_train", "bf16", "none", 4096, 1024, 128, 2, True),
    ("dcn_lr2_silu_bf16_b4096_d1024_r128_train", "bf16", "silu", 4096, 1024, 128, 2, True),
    ("dcn_lr2_bf16_b4096_d2048_r256_train", "bf16", "none", 4096, 2048, 256, 2, True),
]
BFM_SPECS = [
    ("bfm_bf16_b4096_d1024_r128_fwd", "bf16", 4096, 1024, 128, False),
    ("bfm_bf16_b4096_d1024_r128_train", "bf16", 4096, 1024, 128, True),
    ("bfm_f32_b4096_d1024_r128_train", "f32", 4096, 1024, 128, True),
]
MMOE_SPECS = [
    ("mmoe_b4096_t4_e6_h512_bf16_fwd", "bf16", False, 4096, 4, 6, 512),
    ("mmoe_b4096_t4_e6_h512_bf16_train", "bf16", True, 4096, 4, 6, 512),
    ("mmoe_b4096_t7_e6_h512_bf16_fwd", "bf16", False, 4096, 7, 6, 512),
    ("mmoe_b4096_t7_e6_h512_bf16_train", "bf16", True, 4096, 7, 6, 512),
    ("mmoe_b2048_t15_e8_h512_bf16_fwd", "bf16", False, 2048, 15, 8, 512),
    ("mmoe_b2048_t15_e8_h512_bf16_train", "bf16", True, 2048, 15, 8, 512),
    ("mmoe_b2048_t7_e6_h512_f32_fwd", "f32", False, 2048, 7, 6, 512),
    ("mmoe_b2048_t7_e6_h512_f32_train", "f32", True, 2048, 7, 6, 512),
]
LOSS_SPECS = [
    ("bce_f32_b4096_t7", "f32", False, 4096, 7),
    ("bce_bf16_b4096_t8", "bf16", False, 4096, 8),
    ("bce_f32_b10240_t3", "f32", False, 10240, 3),
    ("focal_f32_b4096_t7", "f32", True, 4096, 7),
    ("focal_bf16_b4096_t8", "bf16", True, 4096, 8),
    ("focal_f32_b10240_t3", "f32", True, 10240, 3),
]
LA_SPECS = [
    ("self_20x20_d64_bf16_fwd", "bf16", False, 2048, 4, 20, 20, 64),
    ("self_20x20_d64_bf16_train", "bf16", True, 2048, 4, 20, 20, 64),
    ("self_15x15_d64_bf16_fwd", "bf16", False, 2048, 4, 15, 15, 64),
    ("self_15x15_d64_bf16_train", "bf16", True, 2048, 4, 15, 15, 64),
    ("self_20x20_d64_f32_train", "f32", True, 2048, 4, 20, 20, 64),
    ("pma_16x128_d64_bf16_fwd", "bf16", False, 2048, 4, 16, 128, 64),
    ("pma_32x256_d128_bf16_fwd", "bf16", False, 1024, 4, 32, 256, 128),
    ("pma_32x256_d128_bf16_train", "bf16", True, 1024, 4, 32, 256, 128),
]


def _save_t(t: torch.Tensor, path: Path) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    tc = t.detach().cpu().contiguous()
    if tc.dtype == torch.bfloat16:
        path.write_bytes(tc.view(torch.uint16).numpy().tobytes())
    else:
        path.write_bytes(tc.numpy().tobytes())


def _load_t(path: Path, shape: Tuple[int, ...], dtype: torch.dtype) -> torch.Tensor:
    raw = path.read_bytes()
    if dtype == torch.bfloat16:
        arr = np.frombuffer(raw, dtype=np.uint16).copy()
        return torch.from_numpy(arr).view(torch.bfloat16).reshape(shape)
    np_dt = {torch.float32: np.float32, torch.float16: np.float16}[dtype]
    arr = np.frombuffer(raw, dtype=np_dt).copy()
    return torch.from_numpy(arr).reshape(shape)


def _rel_l2(got: torch.Tensor, ref: torch.Tensor) -> float:
    g = got.detach().cpu().to(torch.float64).reshape(-1)
    r = ref.detach().cpu().to(torch.float64).reshape(-1)
    if not torch.isfinite(g).all() or not torch.isfinite(r).all():
        return float("inf")
    denom = torch.linalg.norm(r).item()
    num = torch.linalg.norm(g - r).item()
    return num / max(denom, 1e-12)


def _boot_ci(aln: List[float], pt: List[float], n_boot: int = 1000) -> Tuple[float, float, float, str]:
    rng = np.random.default_rng(1337)
    a = np.asarray(aln, dtype=np.float64)
    p = np.asarray(pt, dtype=np.float64)
    ratio = float(np.median(p) / np.median(a))
    ratios = np.empty(n_boot, dtype=np.float64)
    for i in range(n_boot):
        sa = rng.choice(a, size=len(a), replace=True)
        sp = rng.choice(p, size=len(p), replace=True)
        ratios[i] = np.median(sp) / np.median(sa)
    lo = float(np.percentile(ratios, 2.5))
    hi = float(np.percentile(ratios, 97.5))
    status = "WIN" if lo > 1.0 else ("ACTIVE_WIP" if hi < 1.0 else "TIE")
    return ratio, lo, hi, status


def _time_cg(fn, warmup: int, trials: int, reps: int, cap_stream: torch.cuda.Stream) -> Tuple[List[float], Tuple[torch.Tensor, ...]]:
    """Warm up, capture, and time fn() on cap_stream; then zero captured outputs, replay once, and return verified outputs."""
    torch.cuda.synchronize()
    with torch.cuda.stream(cap_stream):
        for _ in range(5):
            fn()
        cap_stream.synchronize()
        g = torch.cuda.CUDAGraph()
        with torch.cuda.graph(g, stream=cap_stream):
            cap_outs = fn()
        cap_stream.synchronize()
        for _ in range(warmup):
            g.replay()
        cap_stream.synchronize()
        ev0 = torch.cuda.Event(enable_timing=True)
        ev1 = torch.cuda.Event(enable_timing=True)
        out: List[float] = []
        for _ in range(trials):
            ev0.record(cap_stream)
            for _ in range(reps):
                g.replay()
            ev1.record(cap_stream)
            cap_stream.synchronize()
            out.append(ev0.elapsed_time(ev1) * 1000.0 / reps)
        # Prove the captured CUDA graph itself produces the contracted outputs: zero buffers, replay once, snapshot.
        with torch.no_grad():
            for t in cap_outs:
                t.zero_()
        cap_stream.synchronize()
        g.replay()
        cap_stream.synchronize()
        replayed = tuple(t.detach().cpu().clone() for t in cap_outs)
    torch.cuda.synchronize()
    return out, replayed


def _torch_dt(dts: str) -> torch.dtype:
    return {"f32": torch.float32, "bf16": torch.bfloat16, "f16": torch.float16}[dts]


def prepare_and_time_pt(data_dir: Path, trials: int, reps: int) -> Tuple[Dict[str, List[float]], Dict[str, Dict[str, torch.Tensor]]]:
    cap_stream = torch.cuda.Stream()
    pt_samples: Dict[str, List[float]] = {}
    pt_refs: Dict[str, Dict[str, torch.Tensor]] = {}
    gen = torch.Generator(device="cuda").manual_seed(20261220)

    # 1. recsys_cross (TF32 enabled matching canonical bench_a100_recsys_cross)
    torch.backends.cuda.matmul.allow_tf32 = True
    torch.backends.cudnn.allow_tf32 = True
    for cell, dts, gate, bb, dd, rr, ll, train in DCN_SPECS:
        dt = _torch_dt(dts)
        cdir = data_dir / cell
        x0 = (torch.randn((bb, dd), device="cuda", generator=gen) * 0.25).to(dt).detach().requires_grad_(train)
        us = [(torch.randn((dd, rr), device="cuda", generator=gen) * 0.04).to(dt).detach().requires_grad_(train) for _ in range(ll)]
        vs = [(torch.randn((rr, dd), device="cuda", generator=gen) * 0.04).to(dt).detach().requires_grad_(train) for _ in range(ll)]
        bs = [(torch.randn((dd,), device="cuda", generator=gen) * 0.05).to(dt).detach().requires_grad_(train) for _ in range(ll)]
        gs = [(torch.randn((bb, dd), device="cuda", generator=gen) * 0.5).to(dt).detach().requires_grad_(train) for _ in range(ll)] if gate != "none" else []
        dy = (torch.randn((bb, dd), device="cuda", generator=gen) * 0.1).to(dt) if train else None
        _save_t(x0, cdir / "x0.bin")
        for l in range(ll):
            _save_t(us[l], cdir / f"u_{l}.bin")
            _save_t(vs[l], cdir / f"v_{l}.bin")
            _save_t(bs[l], cdir / f"b_{l}.bin")
            if gate != "none":
                _save_t(gs[l], cdir / f"g_{l}.bin")
        if train:
            _save_t(dy, cdir / "d_out.bin")

        params = [x0] + us + vs + bs + gs

        def fwd_core(x0_, *rest):
            x = x0_
            for l in range(ll):
                z = (x @ rest[l]) @ rest[ll + l] + rest[2 * ll + l]
                prod = x0_ * z
                if gate == "silu":
                    x = x + F.silu(rest[3 * ll + l]) * prod
                elif gate == "sigmoid":
                    x = x + torch.sigmoid(rest[3 * ll + l]) * prod
                else:
                    x = x + prod
            return x

        def step():
            if train:
                y = fwd_core(*params)
                grads = torch.autograd.grad(y, params, dy)
                return (y,) + grads
            with torch.no_grad():
                return (fwd_core(*params),)

        samples, outs = _time_cg(step, 25, trials, reps, cap_stream)
        ref = {"out": outs[0]}
        if train:
            ref["dx0"] = outs[1]
            for l in range(ll):
                ref[f"l{l}_du"] = outs[2 + l]
                ref[f"l{l}_dv"] = outs[2 + ll + l]
                ref[f"l{l}_db"] = outs[2 + 2 * ll + l]
                if gate != "none":
                    ref[f"l{l}_dg"] = outs[2 + 3 * ll + l]
        pt_refs[cell] = ref
        pt_samples[cell] = samples

    for cell, dts, bb, dd, rr, train in BFM_SPECS:
        dt = _torch_dt(dts)
        cdir = data_dir / cell
        x = (torch.randn((bb, dd), device="cuda", generator=gen) * 0.25).to(dt).detach().requires_grad_(train)
        v = (torch.randn((dd, rr), device="cuda", generator=gen) * 0.05).to(dt).detach().requires_grad_(train)
        dy = (torch.randn((bb, rr), device="cuda", generator=gen) * 0.1).to(dt) if train else None
        _save_t(x, cdir / "x.bin")
        _save_t(v, cdir / "v.bin")
        if train:
            _save_t(dy, cdir / "d_out.bin")

        def step():
            if train:
                xv = x @ v
                y = 0.5 * (xv * xv - (x * x) @ (v * v))
                dx, dv = torch.autograd.grad(y, (x, v), dy)
                return y, dx, dv
            with torch.no_grad():
                xv = x @ v
                return (0.5 * (xv * xv - (x * x) @ (v * v)),)

        samples, outs = _time_cg(step, 25, trials, reps, cap_stream)
        ref = {"out": outs[0]}
        if train:
            ref["dx"] = outs[1]
            ref["dv"] = outs[2]
        pt_refs[cell] = ref
        pt_samples[cell] = samples

    # Strict FP32 for MMoE, Loss, Listwise Attn
    torch.backends.cuda.matmul.allow_tf32 = False
    torch.backends.cudnn.allow_tf32 = False

    # 2. recsys_mmoe (returns exact FP32 gate_probs inside the timed CUDA graph, matching Alien's output contract)
    for cell, dts, train, bb, tt, ee, hh in MMOE_SPECS:
        dt = _torch_dt(dts)
        cdir = data_dir / cell
        ex = (torch.randn((bb, ee, hh), device="cuda", generator=gen) * 0.3).to(dt).detach().requires_grad_(train)
        gl = (torch.randn((bb, tt, ee), device="cuda", generator=gen) * 0.6).to(dt).detach().requires_grad_(train)
        do = (torch.randn((bb, tt, hh), device="cuda", generator=gen) * 0.2).to(dt) if train else None
        _save_t(ex, cdir / "experts.bin")
        _save_t(gl, cdir / "gate_logits.bin")
        if train:
            _save_t(do, cdir / "d_out.bin")

        def step():
            if train:
                w_f32 = F.softmax(gl.float(), dim=-1)
                out = torch.bmm(w_f32.to(dt), ex)
                de, dg = torch.autograd.grad(out, (ex, gl), do)
                return out, w_f32, de, dg
            with torch.no_grad():
                w_f32 = F.softmax(gl.float(), dim=-1)
                return torch.bmm(w_f32.to(dt), ex), w_f32

        samples, outs = _time_cg(step, 25, trials, reps, cap_stream)
        ref = {"out": outs[0], "gate_probs": outs[1]}
        if train:
            ref["d_experts"] = outs[2]
            ref["d_gate_logits"] = outs[3]
        pt_refs[cell] = ref
        pt_samples[cell] = samples

    # 3. recsys_loss (assembles exact contracted task_stats [T,4] and total_loss [1] inside the timed CUDA graph)
    for cell, dts, focal, bb, tt in LOSS_SPECS:
        dt = _torch_dt(dts)
        cdir = data_dir / cell
        z = (torch.randn((bb, tt), device="cuda", generator=gen) * 1.1).to(dt).detach().requires_grad_(True)
        y = (torch.rand((bb, tt), device="cuda", generator=gen) > 0.7).to(dt)
        rw = (torch.rand((bb,), device="cuda", generator=gen) > 0.1).to(torch.float32) * (0.5 + torch.rand((bb,), device="cuda", generator=gen))
        tw = 0.5 + torch.rand((tt,), device="cuda", generator=gen)
        _save_t(z, cdir / "logits.bin")
        _save_t(y, cdir / "labels.bin")
        _save_t(rw, cdir / "row_w.bin")
        _save_t(tw, cdir / "task_w.bin")
        rw2 = rw[:, None]

        def step():
            zf = z.float()
            yf = y.float()
            bce = F.binary_cross_entropy_with_logits(zf, yf, reduction="none")
            p = torch.sigmoid(zf)
            loss_elem = ((p - yf).abs() ** 2) * bce if focal else bce
            w_loss = (loss_elem * rw2).sum(dim=0)
            w_pred = (p.detach() * rw2).sum(dim=0)
            w_pos = (yf * rw2).sum(dim=0)
            w_sum_raw = rw.sum()
            w_sum = w_sum_raw.clamp_min(1e-12)
            tot = (tw * (w_loss / w_sum)).sum().reshape(1)
            raw_sum = (tw * w_loss).sum()
            g = torch.autograd.grad(raw_sum, (z,))[0]
            stats = torch.stack([w_loss, w_pred, w_pos, w_sum_raw.expand(tt)], dim=1).reshape(-1)
            return g, stats, tot

        samples, outs = _time_cg(step, 25, trials, reps * 2, cap_stream)
        pt_refs[cell] = {
            "d_logits": outs[0],
            "task_stats": outs[1],
            "total_loss": outs[2],
        }
        pt_samples[cell] = samples

    # 4. listwise_attn
    for cell, dts, train, b, h, lq, lk, d in LA_SPECS:
        dt = _torch_dt(dts)
        cdir = data_dir / cell
        scale = d ** -0.5
        q = (torch.randn((b, h, lq, d), device="cuda", generator=gen) * 0.35).to(dt).detach().requires_grad_(train)
        k = (torch.randn((b, h, lk, d), device="cuda", generator=gen) * 0.35).to(dt).detach().requires_grad_(train)
        v = (torch.randn((b, h, lk, d), device="cuda", generator=gen) * 0.35).to(dt).detach().requires_grad_(train)
        bi = torch.arange(b, device="cuda")[:, None]
        ki = torch.arange(lk, device="cuda")[None, :]
        valid_k = (lk // 4) + ((bi * 17) % ((lk * 3) // 4 + 1))
        m_raw = (ki < valid_k).to(torch.float32)
        do = (torch.randn((b, h, lq, d), device="cuda", generator=gen) * 0.2).to(dt) if train else None
        _save_t(q, cdir / "q.bin")
        _save_t(k, cdir / "k.bin")
        _save_t(v, cdir / "v.bin")
        _save_t(m_raw, cdir / "mask.bin")
        if train:
            _save_t(do, cdir / "do.bin")

        lk_pad = ((lk + 7) // 8) * 8
        am_buf = torch.empty((b, lk_pad), device="cuda", dtype=dt)
        z_dt = torch.tensor(0.0, device="cuda", dtype=dt)
        ni_dt = torch.tensor(float("-inf"), device="cuda", dtype=dt)

        def step():
            torch.where(m_raw > 0.0, z_dt, ni_dt, out=am_buf[:, :lk])
            amask_exp = am_buf[:, :lk].view(b, 1, 1, lk).expand(b, h, lq, lk)
            if train:
                o, lse = torch.ops.aten._scaled_dot_product_efficient_attention(
                    q, k, v, amask_exp, True, 0.0, False, scale=scale
                )[:2]
                lse_c = lse[..., :lq].contiguous()
                dq, dk, dv = torch.autograd.grad(o, (q, k, v), do, retain_graph=False)
                return o, lse_c, dq, dk, dv
            with torch.no_grad():
                o, lse = torch.ops.aten._scaled_dot_product_efficient_attention(
                    q, k, v, amask_exp, True, 0.0, False, scale=scale
                )[:2]
                return o, lse[..., :lq].contiguous()

        samples, outs = _time_cg(step, 25, trials, reps, cap_stream)
        with torch.no_grad():
            amask_f32 = torch.where(m_raw > 0.0, 0.0, float("-inf")).view(b, 1, 1, lk)
            scores_f32 = torch.matmul(q.float(), k.float().transpose(-2, -1)) * scale + amask_f32
            lse_oracle = torch.logsumexp(scores_f32, dim=-1).detach().cpu()
        lse_graph = outs[1]
        lse_oracle_err = _rel_l2(lse_graph, lse_oracle)
        lse_oracle_max_abs = float((lse_graph.double() - lse_oracle.double()).abs().max().item())
        if not np.isfinite(lse_oracle_err) or lse_oracle_err > 0.005 or not np.isfinite(lse_oracle_max_abs) or lse_oracle_max_abs > 0.05:
            raise RuntimeError(
                f"PYTORCH GRAPH LSE ORACLE FAIL [{cell}]: rel_l2={lse_oracle_err:.6f} max_abs={lse_oracle_max_abs:.6f}"
            )
        ref = {"o": outs[0], "lse": lse_graph}
        if train:
            ref["dq"] = outs[2]
            ref["dk"] = outs[3]
            ref["dv"] = outs[4]
        pt_refs[cell] = ref
        pt_samples[cell] = samples

    return pt_samples, pt_refs


def verify_parity(data_dir: Path, pt_refs: Dict[str, Dict[str, torch.Tensor]]) -> Dict[str, Dict[str, float]]:
    out: Dict[str, Dict[str, float]] = {}
    for cell, ref_map in pt_refs.items():
        cdir = data_dir / cell
        actual_files = sorted(p.name for p in cdir.glob("alien_*.bin"))
        expected_files = sorted(f"alien_{name}.bin" for name in ref_map.keys())
        if actual_files != expected_files:
            raise RuntimeError(
                f"PARITY FILE SET MISMATCH [{cell}]: actual={actual_files} expected={expected_files}"
            )
        cell_p: Dict[str, float] = {}
        for name, ref_t in ref_map.items():
            fpath = cdir / f"alien_{name}.bin"
            got = _load_t(fpath, tuple(ref_t.shape), ref_t.dtype)
            err = _rel_l2(got, ref_t)
            tol = 0.03 if ref_t.dtype == torch.bfloat16 else 0.005
            if not np.isfinite(err) or err > tol:
                raise RuntimeError(f"PARITY FAIL [{cell}/{name}]: rel_l2={err:.6f} > tol={tol}")
            if name == "lse":
                max_abs = float((got.double() - ref_t.double()).abs().max().item())
                if not np.isfinite(max_abs) or max_abs > 0.05:
                    raise RuntimeError(f"PARITY FAIL [{cell}/{name}]: max_abs={max_abs:.6f} > tol=0.05")
            cell_p[name] = round(err, 6)
        out[cell] = cell_p
    return out


def _shim_env(rt_bin: str, shim_dir: Path) -> Dict[str, str]:
    shim_dir.mkdir(parents=True, exist_ok=True)
    wanted = ("libcuda.so", "libcublasLt.so", "libcublas.so", "libnvidia-ptxjitcompiler.so")
    search_dirs: List[str] = []
    try:
        for line in Path("/proc/self/maps").read_text().splitlines():
            tok = line.split()[-1]
            if tok.startswith("/") and any(w in tok for w in wanted):
                p = Path(tok)
                if p.is_file():
                    dst = shim_dir / p.name
                    if not dst.exists():
                        os.symlink(str(p), str(dst))
                    d = str(p.parent)
                    if d not in search_dirs:
                        search_dirs.append(d)
    except Exception:
        pass
    for d in search_dirs + ["/usr/lib64", "/usr/local/nvidia/lib64", "/usr/lib64/nvidia"]:
        dp = Path(d)
        if not dp.is_dir():
            continue
        for w in wanted:
            for p in dp.glob(w + "*"):
                dst = shim_dir / p.name
                if not dst.exists():
                    try:
                        os.symlink(str(p.resolve()), str(dst))
                    except OSError:
                        pass
    env = dict(os.environ)
    env["ALIEN_ML_RT_BIN"] = rt_bin
    env["ALIEN_ML_PLAN_CG_PATCH"] = "1"
    env["ALIEN_ML_LT_TUNE_MIN_HITS"] = "1"
    env["LD_LIBRARY_PATH"] = str(shim_dir)
    return env


CANONICAL_SOURCE_FILES = frozenset({
    "lib/ml/cuda_bfm_tc.aln",
    "lib/ml/cuda_listwise_attn.aln",
    "lib/ml/cuda_listwise_attn_tc.aln",
    "lib/ml/cuda_recsys_cross.aln",
    "lib/ml/cuda_recsys_loss.aln",
    "lib/ml/cuda_recsys_mmoe.aln",
})

CANONICAL_CLOSURE_FILES = frozenset(CANONICAL_SOURCE_FILES | {
    "bench/ml/bench_p1b_b2a_pure_aln.aln",
    "bench/ml/bench_p1b_b2a_pure_aln_pt.py",
    "bench/ml/test_p1b_b2a_pure_aln_cert.aln",
})


def _check_repo_path(repo_root: Path, rel: str) -> Path:
    p = repo_root / rel
    if p.is_file() or not rel.startswith("lib/"):
        return p
    parent, name = rel.rsplit("/", 1)
    hits = sorted((repo_root / parent).glob(f"*_mods/{name}"))
    return hits[0] if len(hits) == 1 else p


CANONICAL_BINARY_FILES = frozenset({
    "alien-ml-rt",
    "bench_p1b_b2a_pure_aln",
})

_SHA256_RE = re.compile(r"\A[0-9a-f]{64}\Z")


def _check_sha256_hex(label: str, val: object) -> str:
    if not isinstance(val, str) or not _SHA256_RE.fullmatch(val):
        raise RuntimeError(f"Manifest {label} is not a valid 64-hex lowercase SHA-256 digest: {val!r}")
    return val


def _verify_manifest(
    manifest: dict,
    runner_sha: str,
    repo_root: Path | None = None,
    bins_dir: Path | None = None,
    mode: str = "auto",
) -> None:
    """Validate manifest canonical sets, digest syntax, runner SHA, recomputed digests, binary digests, and disk files.

    Modes:
      - "checkout": requires repo_root with ALL 9 canonical closure files present and matching SHA-256 on disk.
      - "bundle": skips repo source tree check (for remote execution bundles) and strictly verifies binary_files in bins_dir.
      - "auto": enters checkout mode if repo_root is supplied and contains .git or any canonical closure file
        (never fails open if one file is deleted); otherwise enters bundle mode and requires bins_dir binary verification.
    """
    if mode not in ("auto", "checkout", "bundle"):
        raise RuntimeError(f"Invalid manifest verification mode: {mode!r}")
    _check_sha256_hex("live runner_sha", runner_sha)
    if _check_sha256_hex("runner_sha256", manifest.get("runner_sha256")) != runner_sha:
        raise RuntimeError(f"Manifest runner_sha256 mismatch: manifest={manifest.get('runner_sha256')} live={runner_sha}")
    files = manifest.get("files")
    cfiles = manifest.get("closure_files")
    bfiles = manifest.get("binary_files")
    if not isinstance(files, dict) or not isinstance(cfiles, dict) or not isinstance(bfiles, dict):
        raise RuntimeError("Manifest missing files / closure_files / binary_files maps")
    if set(files.keys()) != CANONICAL_SOURCE_FILES:
        raise RuntimeError(f"Manifest files set mismatch: got={len(files)} expected={len(CANONICAL_SOURCE_FILES)}")
    if set(cfiles.keys()) != CANONICAL_CLOSURE_FILES:
        raise RuntimeError(f"Manifest closure_files set mismatch: got={len(cfiles)} expected={len(CANONICAL_CLOSURE_FILES)}")
    if set(bfiles.keys()) != CANONICAL_BINARY_FILES:
        raise RuntimeError(f"Manifest binary_files set mismatch: got={sorted(bfiles.keys())} expected={sorted(CANONICAL_BINARY_FILES)}")
    if manifest.get("source_count") != len(files) or manifest.get("closure_count") != len(cfiles):
        raise RuntimeError("Manifest source_count / closure_count mismatch")
    for k, v in files.items():
        _check_sha256_hex(f"files[{k}]", v)
        if _check_sha256_hex(f"closure_files[{k}]", cfiles.get(k)) != v:
            raise RuntimeError(f"Manifest source file {k} missing or mismatched in closure_files")
    for k, v in cfiles.items():
        _check_sha256_hex(f"closure_files[{k}]", v)
    for k, v in bfiles.items():
        _check_sha256_hex(f"binary_files[{k}]", v)
    if cfiles.get("bench/ml/bench_p1b_b2a_pure_aln_pt.py") != runner_sha:
        raise RuntimeError("Manifest closure_files runner hash does not match live runner SHA-256")
    hs = hashlib.sha256()
    for rel in sorted(files.keys()):
        hs.update(f"{rel}:{files[rel]}\n".encode())
    if hs.hexdigest() != _check_sha256_hex("source_manifest_sha256", manifest.get("source_manifest_sha256")):
        raise RuntimeError(f"Manifest source_manifest_sha256 mismatch: expected={hs.hexdigest()} got={manifest.get('source_manifest_sha256')}")
    hc = hashlib.sha256()
    for rel in sorted(cfiles.keys()):
        hc.update(f"{rel}:{cfiles[rel]}\n".encode())
    if hc.hexdigest() != _check_sha256_hex("closure_manifest_sha256", manifest.get("closure_manifest_sha256")):
        raise RuntimeError(f"Manifest closure_manifest_sha256 mismatch: expected={hc.hexdigest()} got={manifest.get('closure_manifest_sha256')}")
    hb = hashlib.sha256()
    for rel in sorted(bfiles.keys()):
        hb.update(f"{rel}:{bfiles[rel]}\n".encode())
    if hb.hexdigest() != _check_sha256_hex("binary_manifest_sha256", manifest.get("binary_manifest_sha256")):
        raise RuntimeError(f"Manifest binary_manifest_sha256 mismatch: expected={hb.hexdigest()} got={manifest.get('binary_manifest_sha256')}")

    in_checkout = (
        repo_root is not None
        and (
            (repo_root / ".git").exists()
            or ((repo_root / "lib").is_dir() and (repo_root / "bench").is_dir())
            or any(_check_repo_path(repo_root, rel).is_file() for rel in CANONICAL_CLOSURE_FILES)
        )
    )
    eff_mode = ("checkout" if in_checkout else "bundle") if mode == "auto" else mode
    if eff_mode == "checkout":
        if repo_root is None:
            raise RuntimeError("Checkout verification mode requires repo_root")
        for rel, exp in cfiles.items():
            p = _check_repo_path(repo_root, rel)
            if not p.is_file():
                raise RuntimeError(f"Manifest closure file missing on disk: {p}")
            got = hashlib.sha256(p.read_bytes()).hexdigest()
            if got != exp:
                raise RuntimeError(f"Live disk hash mismatch for {rel}: got={got} manifest={exp}")
    if bins_dir is not None:
        for bname, exp in bfiles.items():
            bp = bins_dir / bname
            if not bp.is_file():
                raise RuntimeError(f"Manifest binary missing in bins_dir: {bp}")
            got = hashlib.sha256(bp.read_bytes()).hexdigest()
            if got != exp:
                raise RuntimeError(f"Live binary hash mismatch for {bname}: got={got} manifest={exp}")
    elif eff_mode == "bundle":
        raise RuntimeError("Bundle verification mode requires bins_dir to verify pinned executables")


def run_full_suite(bins_dir: Path, out_json: Path | None = None, trials: int = 15, reps: int = 25) -> dict:
    import tempfile

    rt_bin = str(bins_dir / "alien-ml-rt")
    aln_bin = str(bins_dir / "bench_p1b_b2a_pure_aln")
    manifest_p = bins_dir / "b2a_manifest.json"
    if not manifest_p.exists():
        raise RuntimeError(f"Missing b2a_manifest.json in {bins_dir}")
    manifest = json.loads(manifest_p.read_text())
    runner_sha = hashlib.sha256(Path(__file__).read_bytes()).hexdigest()
    cand_root = Path(__file__).resolve().parents[2] if len(Path(__file__).resolve().parents) >= 3 else None
    _verify_manifest(manifest, runner_sha, repo_root=cand_root, bins_dir=bins_dir, mode="auto")
    with tempfile.TemporaryDirectory() as td_s:
        td = Path(td_s)
        data_dir = td / "b2a_data"
        data_dir.mkdir(parents=True, exist_ok=True)
        pt_samples, pt_refs = prepare_and_time_pt(data_dir, trials, reps)

        aln_json = data_dir / "alien_b2a.json"
        env = _shim_env(rt_bin, td / "shim_libs")
        cmd = [aln_bin, "--data", str(data_dir), "--out", str(aln_json),
               "--warmup", "25", "--trials", str(trials), "--reps", str(reps)]
        res = subprocess.run(cmd, env=env, capture_output=True, text=True)
        print(res.stdout, flush=True)
        if res.returncode != 0:
            raise RuntimeError(f"bench_p1b_b2a_pure_aln failed rc={res.returncode}: {res.stderr}")

        aln_doc = json.loads(aln_json.read_text())
        by_cell_list = [r["cell"] for r in aln_doc["rows"]]
        pt_cell_list = list(pt_samples.keys())
        expected_b2a = [c for cells in CANONICAL_CELLS.values() for c in cells]
        if (len(by_cell_list) != 29 or len(set(by_cell_list)) != 29 or set(by_cell_list) != set(expected_b2a)
                or len(pt_cell_list) != 29 or set(pt_cell_list) != set(expected_b2a)
                or set(pt_refs.keys()) != set(expected_b2a)):
            raise RuntimeError(f"Batch 2A canonical cell set mismatch: aln={len(by_cell_list)} pt={len(pt_cell_list)} expected=29")
        parity = verify_parity(data_dir, pt_refs)

    by_cell = {r["cell"]: r for r in aln_doc["rows"]}
    suites_out: Dict[str, List[dict]] = {}
    tot_w = tot_t = tot_wip = 0
    for suite, cells in CANONICAL_CELLS.items():
        srows = []
        for c in cells:
            ar = by_cell[c]
            if ar["suite"] != suite:
                raise RuntimeError(f"Misfiled Batch 2A row {c}: got suite={ar['suite']} expected={suite}")
            ps = [float(x) for x in pt_samples[c]]
            asamp = [float(x) for x in ar["samples_us"]]
            decl_tr = int(ar["trials"])
            if (decl_tr < 1 or len(asamp) != decl_tr or len(ps) != decl_tr
                    or not all(np.isfinite(x) and x > 0.0 for x in asamp)
                    or not all(np.isfinite(x) and x > 0.0 for x in ps)):
                raise RuntimeError(f"Invalid timing samples for {suite}/{c}")
            ratio, lo, hi, status = _boot_ci(asamp, ps)
            tot_w += (status == "WIN")
            tot_t += (status == "TIE")
            tot_wip += (status == "ACTIVE_WIP")
            row = {
                "cell": c,
                "arch": ar["arch"],
                "kernel_backend": ar["kernel_backend"],
                "pt_backend": "aten._scaled_dot_product_efficient_attention" if suite == "listwise_attn" else "eager_cudagraph",
                "trials": int(ar["trials"]),
                "reps": int(ar["reps"]),
                "alien_us": round(ar["median_us"], 3),
                "alien_p95_us": round(ar["p95_us"], 3),
                "pt_cudagraph_us": round(float(np.median(ps)), 3),
                "pt_p95_us": round(float(np.percentile(ps, 95)), 3),
                "speedup_vs_pt": round(ratio, 3),
                "ci95_lo": round(lo, 3),
                "ci95_hi": round(hi, 3),
                "status": status,
                "parity_rel_l2": parity[c],
                "alien_samples_us": [round(x, 3) for x in ar["samples_us"]],
                "pt_samples_us": [round(x, 3) for x in ps],
            }
            srows.append(row)
            p_max = max(parity[c].values())
            print(f"[{suite:13s}] {c:40s} | aln={row['alien_us']:7.2f} | pt={row['pt_cudagraph_us']:7.2f} | {row['speedup_vs_pt']:5.3f}x [{lo:.3f},{hi:.3f}] {status:10s} | max_l2={p_max:.5f}", flush=True)
        suites_out[suite] = srows

    prov = dict(manifest)
    prov["runner_sha256"] = runner_sha

    props = torch.cuda.get_device_properties(0)
    cc = f"sm_{props.major}{props.minor}"
    pt_ver = torch.__version__
    doc = {
        "schema": "alien_ml_p1b_b2a_pure_aln_v1",
        "date_utc": datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
        "benchmark_status": "provisional_offline_host_pytorch",
        "gpu": props.name,
        "compute_capability": cc,
        "sm_count": int(props.multi_processor_count),
        "total_memory_gib": round(props.total_memory / (1024 ** 3), 2),
        "gpu_uuid": str(getattr(props, "uuid", "")),
        "pytorch": pt_ver.split("+")[0],
        "pytorch_build_note": "offline host PyTorch build (pinned public PyPI wheel rerun required for upstream release)",
        "cuda": torch.version.cuda,
        "provenance": prov,
        "protocol": (
            "Matched queued async on-device CUDA-event CUDA-Graph replay timing on both Alien (rt-plan-run-async + PLAN_CG_PATCH + exact PLAN_INFO dcap=0 & drep=reps*trials assertion + ml.cuda_streams) "
            "and PyTorch (torch.cuda.Event on dedicated capture stream, eager PyTorch CUDA Graphs without torch.compile); 15 trials x 25 reps (50 reps for recsys_loss) recorded explicitly on every row "
            "(1000-sample bootstrap 95% CI, raw per-trial samples + unified linear-interpolated p95 preserved; "
            "WIN iff ci95_lo > 1.0, TIE iff ci95_lo <= 1.0 <= ci95_hi, ACTIVE_WIP iff ci95_hi < 1.0); "
            "whole-tensor float64 relative-L2 parity verified on identical binary input tensors for all 104 output tensors across all 29 cells directly from post-replay zeroed-buffer CUDA-Graph outputs (listwise_attn uses fused aten._scaled_dot_product_efficient_attention with stride-8-aligned mask on all 8 cells with zero math fallback, returning in-graph FP32 lse verified by both rel_l2 <= 0.005 and max_abs <= 0.05 plus cross-check against an independent FP32 logsumexp oracle, "
            "asserting exact equality between dumped alien_*.bin files and parity reference keys)."
        ),
        "summary": {
            "total_cells": tot_w + tot_t + tot_wip,
            "wins": tot_w,
            "ties": tot_t,
            "active_wip": tot_wip,
            "win_rate": f"{tot_w}/{tot_w + tot_t + tot_wip} ({100.0 * tot_w / (tot_w + tot_t + tot_wip):.1f}%)",
        },
        "suites": suites_out,
    }
    if out_json is not None:
        out_json.write_text(json.dumps(doc, indent=2, allow_nan=False) + "\n")
    print(f"=== B2A SUMMARY ({props.name} / {cc}): {doc['summary']['win_rate']} WIN, {tot_t} TIE, {tot_wip} ACTIVE_WIP (29/29 LIVE PARITY PASS) ===", flush=True)
    print("===VERBATIM_B2A_JSON_START===", flush=True)
    print(json.dumps(doc, allow_nan=False), flush=True)
    print("===VERBATIM_B2A_JSON_END===", flush=True)
    return doc


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--bins-dir", required=True)
    ap.add_argument("--out", default="")
    ap.add_argument("--trials", type=int, default=15)
    ap.add_argument("--reps", type=int, default=25)
    args = ap.parse_args()
    out_p = Path(args.out) if args.out else None
    run_full_suite(Path(args.bins_dir), out_p, args.trials, args.reps)


if __name__ == "__main__":
    main()
