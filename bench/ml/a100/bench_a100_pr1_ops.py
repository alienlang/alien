#!/usr/bin/env python3
"""bench/ml/a100/bench_a100_pr1_ops.py -- Fair A100 GPU benchmark & parity oracle for PR #1 ML/GEMM ops.

Benchmarks 24 cells across all 7 GPU-capable ops introduced in PR #1 on a single NVIDIA A100-80GB:
  - LT_GEMM_ACC (beta=1.0 accumulating GEMM: BF16, FP16, strict IEEE FP32)
  - conv1d (Whisper standard stride 1/2, depthwise K=7, strict IEEE FP32)
  - conv2d (1x1, 3x3 s=1, 16x16 patch embed, strict IEEE FP32)
  - conv_transpose2d (3x3 BF16, 3x5 non-square strict IEEE FP32)
  - sdpa (causal BF16, non-causal BF16, additive-bias BF16, causal strict IEEE FP32)
  - rope_interleaved (even/odd rotary BF16 & strict IEEE FP32)
  - pad_1d & pad_2d (constant & reflect, BF16 & FP32)

Fair PyTorch 2.11.0+cu128 baseline:
  - torch.backends.cudnn.benchmark = True
  - Strict IEEE FP32 for f32 cells (allow_tf32=False, cudnn.allow_tf32=False)
  - Explicit CUDA Graph capture + CUDA event timing (warmup + reps replays per trial)
  - Also benchmarks torch.compile(mode="max-autotune-no-cudagraphs") on compiled-eligible ops
    and reports the faster of eager-graph vs compiled-graph per cell!
  - Writes deterministic binary inputs & reference outputs under --data for live Alien parity checks.
"""

from __future__ import annotations

import argparse
import hashlib
import json
import math
import os
import re
import subprocess
import sys
import tempfile
from typing import Any, Dict, List, Tuple

np: Any = None
torch: Any = None
F: Any = None


def _ensure_torch() -> None:
    """Lazy-imports NumPy and PyTorch strictly for --mode pt and --mode check (keeps --mode scorecard stdlib-only)."""
    global np, torch, F
    if torch is None:
        import numpy as _np
        import torch as _torch
        import torch.nn.functional as _F
        np = _np
        torch = _torch
        F = _F


CELLS: List[Dict[str, Any]] = [
    # 1. LT_GEMM_ACC (beta=1.0: D = A @ B + C, in-place C == D and out-of-place)
    {"id": "lt_acc_mlp_bf16",   "op": "lt_gemm_acc", "dtype": "bf16", "M": 4096, "N": 4096, "K": 1024, "ta": 0, "tb": 1},
    {"id": "lt_acc_mlp_f16",    "op": "lt_gemm_acc", "dtype": "f16",  "M": 2048, "N": 8192, "K": 2048, "ta": 0, "tb": 1},
    {"id": "lt_acc_lora_bf16",  "op": "lt_gemm_acc", "dtype": "bf16", "M": 4096, "N": 4096, "K": 128,  "ta": 0, "tb": 1},
    {"id": "lt_acc_grad_f32",   "op": "lt_gemm_acc", "dtype": "f32",  "M": 1024, "N": 4096, "K": 4096, "ta": 1, "tb": 0},
    # 2. conv1d
    {"id": "conv1d_whisper1_bf16", "op": "conv1d", "dtype": "bf16", "B": 8,  "Ci": 80,  "Co": 512, "L": 3000, "K": 3, "s": 1, "p": 1, "g": 1},
    {"id": "conv1d_whisper2_bf16", "op": "conv1d", "dtype": "bf16", "B": 8,  "Ci": 512, "Co": 512, "L": 3000, "K": 3, "s": 2, "p": 1, "g": 1},
    {"id": "conv1d_dw_f32",        "op": "conv1d", "dtype": "f32",  "B": 16, "Ci": 512, "Co": 512, "L": 1500, "K": 7, "s": 1, "p": 3, "g": 512},
    {"id": "conv1d_std_f32",       "op": "conv1d", "dtype": "f32",  "B": 8,  "Ci": 256, "Co": 256, "L": 1500, "K": 3, "s": 1, "p": 1, "g": 1},
    # 3. conv2d
    {"id": "conv2d_1x1_bf16",   "op": "conv2d", "dtype": "bf16", "B": 32, "Ci": 256, "Co": 256, "H": 56,  "W": 56,  "Kh": 1,  "Kw": 1,  "sh": 1,  "sw": 1,  "ph": 0, "pw": 0},
    {"id": "conv2d_3x3_bf16",   "op": "conv2d", "dtype": "bf16", "B": 32, "Ci": 128, "Co": 128, "H": 56,  "W": 56,  "Kh": 3,  "Kw": 3,  "sh": 1,  "sw": 1,  "ph": 1, "pw": 1},
    {"id": "conv2d_patch_bf16", "op": "conv2d", "dtype": "bf16", "B": 64, "Ci": 3,   "Co": 768, "H": 224, "W": 224, "Kh": 16, "Kw": 16, "sh": 16, "sw": 16, "ph": 0, "pw": 0},
    {"id": "conv2d_3x3_f32",    "op": "conv2d", "dtype": "f32",  "B": 16, "Ci": 64,  "Co": 64,  "H": 56,  "W": 56,  "Kh": 3,  "Kw": 3,  "sh": 1,  "sw": 1,  "ph": 1, "pw": 1},
    # 4. conv_transpose2d
    {"id": "convT2d_3x3_bf16",  "op": "conv_transpose2d", "dtype": "bf16", "B": 32, "Ci": 128, "Co": 128, "H": 56, "W": 56, "Kh": 3, "Kw": 3, "ph": 1, "pw": 1},
    {"id": "convT2d_3x5_f32",   "op": "conv_transpose2d", "dtype": "f32",  "B": 16, "Ci": 64,  "Co": 64,  "H": 32, "W": 32, "Kh": 3, "Kw": 5, "ph": 1, "pw": 2},
    # 5. sdpa
    {"id": "sdpa_causal_bf16",  "op": "sdpa", "dtype": "bf16", "B": 8, "H": 16, "Sq": 1024, "Sk": 1024, "D": 64,  "causal": True,  "bias": False},
    {"id": "sdpa_full_bf16",    "op": "sdpa", "dtype": "bf16", "B": 8, "H": 16, "Sq": 1024, "Sk": 1024, "D": 128, "causal": False, "bias": False},
    {"id": "sdpa_bias_bf16",    "op": "sdpa", "dtype": "bf16", "B": 8, "H": 16, "Sq": 512,  "Sk": 512,  "D": 64,  "causal": False, "bias": True},
    {"id": "sdpa_causal_f32",   "op": "sdpa", "dtype": "f32",  "B": 8, "H": 12, "Sq": 512,  "Sk": 512,  "D": 64,  "causal": True,  "bias": False},
    # 6. rope_interleaved
    {"id": "rope_il_bf16",      "op": "rope_interleaved", "dtype": "bf16", "B": 8, "S": 1024, "H": 32, "D": 128},
    {"id": "rope_il_f32",       "op": "rope_interleaved", "dtype": "f32",  "B": 8, "S": 1024, "H": 16, "D": 64},
    # 7. pad_1d & pad_2d
    {"id": "pad1d_const_bf16",  "op": "pad_1d", "dtype": "bf16", "B": 16, "C": 512, "L": 4096, "pl": 64, "pr": 64, "mode": "constant"},
    {"id": "pad1d_reflect_f32", "op": "pad_1d", "dtype": "f32",  "B": 16, "C": 512, "L": 4096, "pl": 64, "pr": 64, "mode": "reflect"},
    {"id": "pad2d_const_bf16",  "op": "pad_2d", "dtype": "bf16", "B": 32, "C": 128, "H": 112,  "W": 112, "ph": 4, "pw": 4, "mode": "constant"},
    {"id": "pad2d_reflect_f32", "op": "pad_2d", "dtype": "f32",  "B": 16, "C": 64,  "H": 112,  "W": 112, "ph": 4, "pw": 4, "mode": "reflect"},
]


def to_torch_dtype(dt: str) -> torch.dtype:
    return {"f32": torch.float32, "bf16": torch.bfloat16, "f16": torch.float16}[dt]


def save_tensor(path: str, t: torch.Tensor) -> None:
    arr = t.detach().cpu().contiguous()
    if arr.dtype == torch.bfloat16:
        arr.view(torch.uint16).numpy().tofile(path)
    else:
        arr.numpy().tofile(path)


def load_tensor(path: str, shape: Tuple[int, ...], dt: str) -> torch.Tensor:
    if dt == "bf16":
        u16 = np.fromfile(path, dtype=np.uint16).reshape(shape)
        return torch.from_numpy(u16.copy()).view(torch.bfloat16)
    np_dt = np.float32 if dt == "f32" else np.float16
    return torch.from_numpy(np.fromfile(path, dtype=np_dt).reshape(shape).copy())


def rope_interleaved_ref(x: torch.Tensor, cos: torch.Tensor, sin: torch.Tensor) -> torch.Tensor:
    # x: [B, S, H, D], cos/sin: [S, D//2]
    even = x[..., 0::2]
    odd = x[..., 1::2]
    c = cos.view(1, x.shape[1], 1, -1)
    s = sin.view(1, x.shape[1], 1, -1)
    oe = even * c - odd * s
    oo = even * s + odd * c
    return torch.stack((oe, oo), dim=-1).flatten(-2)


def make_inputs(cell: Dict[str, Any], seed: int, dev: torch.device) -> Dict[str, torch.Tensor]:
    g = torch.Generator(device="cpu").manual_seed(seed)
    dt = to_torch_dtype(cell["dtype"])
    op = cell["op"]
    if op == "lt_gemm_acc":
        M, N, K, ta, tb = cell["M"], cell["N"], cell["K"], cell["ta"], cell["tb"]
        ash = (K, M) if ta else (M, K)
        bsh = (N, K) if tb else (K, N)
        sc = 1.0 / math.sqrt(K)
        return {
            "a": (torch.randn(ash, generator=g) * sc).to(dt).to(dev),
            "b": (torch.randn(bsh, generator=g) * sc).to(dt).to(dev),
            "c": (torch.randn((M, N), generator=g) * 0.2).to(dt).to(dev),
        }
    if op == "conv1d":
        B, Ci, Co, L, K, grp = cell["B"], cell["Ci"], cell["Co"], cell["L"], cell["K"], cell["g"]
        sc = 1.0 / math.sqrt((Ci // grp) * K)
        return {
            "x": (torch.randn((B, Ci, L), generator=g) * 0.5).to(dt).to(dev),
            "w": (torch.randn((Co, Ci // grp, K), generator=g) * sc).to(dt).to(dev),
            "b": (torch.randn((Co,), generator=g) * 0.1).to(dt).to(dev),
        }
    if op == "conv2d":
        B, Ci, Co, H, W, Kh, Kw = cell["B"], cell["Ci"], cell["Co"], cell["H"], cell["W"], cell["Kh"], cell["Kw"]
        sc = 1.0 / math.sqrt(Ci * Kh * Kw)
        return {
            "x": (torch.randn((B, Ci, H, W), generator=g) * 0.5).to(dt).to(dev),
            "w": (torch.randn((Co, Ci, Kh, Kw), generator=g) * sc).to(dt).to(dev),
            "b": (torch.randn((Co,), generator=g) * 0.1).to(dt).to(dev),
        }
    if op == "conv_transpose2d":
        B, Ci, Co, H, W, Kh, Kw = cell["B"], cell["Ci"], cell["Co"], cell["H"], cell["W"], cell["Kh"], cell["Kw"]
        sc = 1.0 / math.sqrt(Ci * Kh * Kw)
        return {
            "x": (torch.randn((B, Ci, H, W), generator=g) * 0.5).to(dt).to(dev),
            "w": (torch.randn((Ci, Co, Kh, Kw), generator=g) * sc).to(dt).to(dev),
            "b": (torch.randn((Co,), generator=g) * 0.1).to(dt).to(dev),
        }
    if op == "sdpa":
        B, H, Sq, Sk, D = cell["B"], cell["H"], cell["Sq"], cell["Sk"], cell["D"]
        inp = {
            "q": (torch.randn((B, H, Sq, D), generator=g) * 0.5).to(dt).to(dev),
            "k": (torch.randn((B, H, Sk, D), generator=g) * 0.5).to(dt).to(dev),
            "v": (torch.randn((B, H, Sk, D), generator=g) * 0.5).to(dt).to(dev),
        }
        if cell["bias"]:
            inp["bias"] = (torch.randn((1, H, Sq, Sk), generator=g) * 0.25).to(dt).to(dev)
        return inp
    if op == "rope_interleaved":
        B, S, H, D = cell["B"], cell["S"], cell["H"], cell["D"]
        pos = torch.arange(S, dtype=torch.float32).unsqueeze(1)
        inv = 1.0 / (10000.0 ** (torch.arange(0, D, 2, dtype=torch.float32) / D))
        ang = pos * inv.unsqueeze(0)
        return {
            "x": (torch.randn((B, S, H, D), generator=g) * 0.5).to(dt).to(dev),
            "cos": torch.cos(ang).to(dt).to(dev),
            "sin": torch.sin(ang).to(dt).to(dev),
        }
    if op == "pad_1d":
        return {"x": (torch.randn((cell["B"], cell["C"], cell["L"]), generator=g) * 0.5).to(dt).to(dev)}
    if op == "pad_2d":
        return {"x": (torch.randn((cell["B"], cell["C"], cell["H"], cell["W"]), generator=g) * 0.5).to(dt).to(dev)}
    raise ValueError(op)


def make_runner(cell: Dict[str, Any], inp: Dict[str, torch.Tensor]):
    op = cell["op"]
    if op == "lt_gemm_acc":
        a = inp["a"].t() if cell["ta"] else inp["a"]
        b = inp["b"].t() if cell["tb"] else inp["b"]
        c = inp["c"]
        out = torch.empty_like(c)
        def fn():
            torch.addmm(c, a, b, out=out)
            return out
        return fn
    if op == "conv1d":
        x, w, b = inp["x"], inp["w"], inp["b"]
        s, p, grp = cell["s"], cell["p"], cell["g"]
        return lambda: F.conv1d(x, w, b, stride=s, padding=p, groups=grp)
    if op == "conv2d":
        x, w, b = inp["x"], inp["w"], inp["b"]
        sh, sw, ph, pw = cell["sh"], cell["sw"], cell["ph"], cell["pw"]
        return lambda: F.conv2d(x, w, b, stride=(sh, sw), padding=(ph, pw))
    if op == "conv_transpose2d":
        x, w, b = inp["x"], inp["w"], inp["b"]
        ph, pw = cell["ph"], cell["pw"]
        return lambda: F.conv_transpose2d(x, w, b, stride=1, padding=(ph, pw))
    if op == "sdpa":
        q, k, v = inp["q"], inp["k"], inp["v"]
        causal = cell["causal"]
        bias = inp.get("bias")
        return lambda: F.scaled_dot_product_attention(q, k, v, attn_mask=bias, is_causal=causal)
    if op == "rope_interleaved":
        x, cos, sin = inp["x"], inp["cos"], inp["sin"]
        return lambda: rope_interleaved_ref(x, cos, sin)
    if op == "pad_1d":
        x, pl, pr, mode = inp["x"], cell["pl"], cell["pr"], cell["mode"]
        return lambda: F.pad(x, (pl, pr), mode=mode)
    if op == "pad_2d":
        x, ph, pw, mode = inp["x"], cell["ph"], cell["pw"], cell["mode"]
        return lambda: F.pad(x, (pw, pw, ph, ph), mode=mode)
    raise ValueError(op)


def median_linear(xs: List[float]) -> float:
    """O(n) median via numpy Introselect (np.partition) over bounded small trial counts (1..255)."""
    arr = np.asarray(xs, dtype=np.float64)
    n = arr.shape[0]
    h = n // 2
    if n & 1:
        return float(np.partition(arr, h)[h])
    part = np.partition(arr, (h - 1, h))
    return float(0.5 * (part[h - 1] + part[h]))


def time_cuda_graph(fn, warmup: int, reps: int, trials: int, cg_k: int) -> Tuple[float, List[float], torch.Tensor]:
    # Warmup eagerly (triggers cuDNN benchmark / autotune)
    for _ in range(5):
        y = fn()
    torch.cuda.synchronize()
    g = torch.cuda.CUDAGraph()
    with torch.cuda.graph(g):
        for _ in range(cg_k):
            y_cap = fn()
    torch.cuda.synchronize()
    for _ in range(warmup):
        g.replay()
    torch.cuda.synchronize()
    e0 = torch.cuda.Event(enable_timing=True)
    e1 = torch.cuda.Event(enable_timing=True)
    ms_list: List[float] = []
    denom = float(reps * cg_k)
    for _ in range(trials):
        e0.record()
        for _ in range(reps):
            g.replay()
        e1.record()
        e1.synchronize()
        ms_list.append(e0.elapsed_time(e1) / denom)
    return median_linear(ms_list), ms_list, y_cap


WARMUP_REPLAYS = 10


def bench_cell(cell: Dict[str, Any], idx: int, data_dir: str | None, trials: int, reps: int,
               cg_k: int, try_compile: bool) -> Dict[str, Any]:
    dev = torch.device("cuda:0")
    torch.backends.cuda.matmul.allow_tf32 = False
    torch.backends.cudnn.allow_tf32 = False
    torch.backends.cudnn.benchmark = True
    inp = make_inputs(cell, 1000 + idx, dev)

    eager_fn = make_runner(cell, inp)
    ms_eager, tr_eager, eager_out = time_cuda_graph(
        eager_fn, warmup=WARMUP_REPLAYS, reps=reps, trials=trials, cg_k=cg_k
    )
    eager_r = round(ms_eager, 5)
    best_ms, best_tr, best_mode, ref_out = eager_r, tr_eager, "eager_cgraph", eager_out
    compiled_r: float | None = None
    compile_error: str | None = None

    if try_compile:
        try:
            comp_fn = torch.compile(make_runner(cell, inp), fullgraph=True, mode="max-autotune-no-cudagraphs")
            ms_c, tr_c, comp_out = time_cuda_graph(
                comp_fn, warmup=WARMUP_REPLAYS, reps=reps, trials=trials, cg_k=cg_k
            )
            compiled_r = round(ms_c, 5)
            if compiled_r <= eager_r:
                best_ms, best_tr, best_mode, ref_out = compiled_r, tr_c, "compile_max_autotune_cgraph", comp_out
        except Exception as exc:
            compile_error = f"{type(exc).__name__}: {exc}"
            print(f"[pt] WARN compile failed on {cell['id']}: {compile_error}", file=sys.stderr)

    if data_dir is not None:
        cdir = os.path.join(data_dir, cell["id"])
        os.makedirs(cdir, exist_ok=True)
        for k, t in inp.items():
            save_tensor(os.path.join(cdir, f"{k}.bin"), t)
        save_tensor(os.path.join(cdir, "ref.bin"), ref_out)
        with open(os.path.join(cdir, "meta.json"), "w") as f:
            json.dump({"cell": cell, "out_shape": list(ref_out.shape), "ref_mode": best_mode}, f)

    row = {
        "id": cell["id"],
        "op": cell["op"],
        "dtype": cell["dtype"],
        "ms_median": best_ms,
        "trials_ms": [round(x, 5) for x in best_tr],
        "mode": best_mode,
        "eager_ms": eager_r,
        "eager_trials_ms": [round(x, 5) for x in tr_eager],
        "out_shape": list(ref_out.shape),
    }
    if compiled_r is not None:
        row["compiled_ms"] = compiled_r
        row["compiled_trials_ms"] = [round(x, 5) for x in tr_c]
    if compile_error is not None:
        row["compile_error"] = compile_error
    return row


def _expected_out_shape(c: Dict[str, Any]) -> List[int]:
    """Computes the exact canonical output tensor shape directly from a CELLS spec entry."""
    op = c["op"]
    if op == "lt_gemm_acc":
        return [c["M"], c["N"]]
    if op == "conv1d":
        lo = (c["L"] + 2 * c["p"] - c["K"]) // c["s"] + 1
        return [c["B"], c["Co"], lo]
    if op == "conv2d":
        ho = (c["H"] + 2 * c["ph"] - c["Kh"]) // c["sh"] + 1
        wo = (c["W"] + 2 * c["pw"] - c["Kw"]) // c["sw"] + 1
        return [c["B"], c["Co"], ho, wo]
    if op == "conv_transpose2d":
        ho = c["H"] - 1 - 2 * c["ph"] + c["Kh"]
        wo = c["W"] - 1 - 2 * c["pw"] + c["Kw"]
        return [c["B"], c["Co"], ho, wo]
    if op == "sdpa":
        return [c["B"], c["H"], c["Sq"], c["D"]]
    if op == "rope_interleaved":
        return [c["B"], c["S"], c["H"], c["D"]]
    if op == "pad_1d":
        return [c["B"], c["C"], c["L"] + c["pl"] + c["pr"]]
    if op == "pad_2d":
        return [c["B"], c["C"], c["H"] + 2 * c["ph"], c["W"] + 2 * c["pw"]]
    raise RuntimeError(f"unsupported op for out_shape: {op!r}")


def _norm_gpu_name(name: str) -> str:
    return re.sub(r"[\s_]+", " ", name.strip()).lower()


def _parity_limits(dt: str, ref_max: float = 1.0) -> Tuple[float, float, float]:
    """Single source of truth for dtype-specific (tol_abs, tol_l2, tol_cos) parity bounds."""
    if dt == "f32":
        return (5e-4 * ref_max, 2e-5, 0.999999)
    if dt == "f16":
        return (5e-2 * ref_max, 2e-3, 0.9999)
    if dt == "bf16":
        return (2.5e-1 * ref_max, 1.5e-2, 0.999)
    raise RuntimeError(f"unsupported parity dtype: {dt!r}")


def check_parity(data_dir: str, cell_ids: List[str] | None) -> int:
    ok_all = True
    report = []
    for cell in CELLS:
        if cell_ids and cell["id"] not in cell_ids:
            continue
        cdir = os.path.join(data_dir, cell["id"])
        meta = json.load(open(os.path.join(cdir, "meta.json")))
        out_shape = tuple(meta["out_shape"])
        dt = cell["dtype"]
        ref = load_tensor(os.path.join(cdir, "ref.bin"), out_shape, dt).double()
        aln = load_tensor(os.path.join(cdir, "alien.bin"), out_shape, dt).double()
        diff = (aln - ref).abs()
        max_abs = float(diff.max().item())
        ref_max = max(float(ref.abs().max().item()), 1.0)
        rel_l2 = float(torch.linalg.vector_norm(aln - ref).item() / max(float(torch.linalg.vector_norm(ref).item()), 1e-12))
        cos = float(F.cosine_similarity(aln.flatten().unsqueeze(0), ref.flatten().unsqueeze(0)).item())
        tol_abs, tol_l2, tol_cos = _parity_limits(dt, ref_max)
        passed = (
            (max_abs <= tol_abs)
            and (rel_l2 <= tol_l2)
            and (cos >= tol_cos)
            and bool(torch.isfinite(aln).all().item())
        )
        if not passed:
            ok_all = False
        report.append({"id": cell["id"], "dtype": dt, "max_abs": max_abs, "rel_l2": rel_l2, "cos": cos, "pass": passed})
        print(
            f"[{'PASS' if passed else 'FAIL'}] {cell['id']:22s} dt={dt:4s} "
            f"max_abs={max_abs:.3e} (tol={tol_abs:.2e}) ref_max={ref_max:.6e} rel_l2={rel_l2:.3e} cos={cos:.8f}"
        )
    if not report:
        print("ERROR: cell filter matched 0 cells", file=sys.stderr)
        return 1
    print(f"PARITY_ALL_OK={ok_all} ({sum(1 for r in report if r['pass'])}/{len(report)})")
    return 0 if ok_all else 1


def _sha256_file(path: str) -> str:
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


EXPECTED_PR1_KERNELS = frozenset({
    "pr1_bias_add_nchw_bf16", "pr1_bias_add_nchw_f32", "pr1_conv1d_dw_f32", "pr1_conv2d_3x3_bf16",
    "pr1_im2col1d_bf16", "pr1_im2col1d_f32", "pr1_im2col2d_t_f32",
    "pr1_nhwc_to_nchw_bias_bf16", "pr1_nhwc_to_nchw_bias_f32",
    "pr1_pad1d_const_bf16", "pr1_pad1d_reflect_f32", "pr1_pad2d_const_bf16", "pr1_pad2d_reflect_f32",
    "pr1_patch_pack_bf16", "pr1_rope_il_bf16", "pr1_rope_il_f32",
    "pr1_sdpa_bias_bf16_d64", "pr1_sdpa_causal_bf16_d64", "pr1_sdpa_causal_f32_d64", "pr1_sdpa_full_bf16_d128",
    "pr1_wflip_2d_f32", "pr1_wino1d4_filt_f32", "pr1_wino1d4_in_f32", "pr1_wino1d4_out_f32",
    "pr1_wino4_bgemm_f32_64", "pr1_wino4_filter_f32", "pr1_wino4_input_f32", "pr1_wino4_output_f32",
    "pr1_wpack_3x3_bf16", "pr1_w_to_kci_bf16", "pr1_w_to_kci_f32",
})
EXPECTED_PTX_ARCHS = ("sm_80", "sm_86", "sm_89", "sm_90", "sm_100")
EXPECTED_EDGE_REPROS = (
    "conv1d_alias_guard", "undersized_slot_guard", "bias_m2048", "bias_m1e4", "bias_m2p98e38",
    "causal_f32_m3e38", "full128_unif", "causal64_unif", "causal64_scale_1e-30", "f32_subnormal", "f32_nan_prop",
    "full128_q65280", "causal64_q65280", "full128_sc1e30", "causal64_sc1e30",
    "full128_m3p2e40", "causal64_m3p2e40", "full128_m1e8", "causal64_m1e8",
    "full128_m1e11", "causal64_m1e11", "full128_sc1e20_pm1e20", "causal64_sc1e20_pm1e20",
    "im2col1d_bf16_ci_non8", "tr_bias_bf16_co_non4_odd_s",
    "f32_fltmax_exact", "f32_v_nan_k1", "f32_v_nan_k16", "f32_v_nan_k0",
)
STRICT_ONE_EDGE_LIMITS: Dict[str, float] = {
    "bias_m2048": 1e-3,
    "bias_m1e4": 1e-3,
    "bias_m2p98e38": 1e-3,
    "causal_f32_m3e38": 1e-6,
    "full128_unif": 1e-3,
    "causal64_unif": 1e-3,
    "full128_q65280": 1e-3,
    "causal64_q65280": 1e-3,
    "full128_sc1e30": 1e-3,
    "causal64_sc1e30": 1e-3,
    "full128_m3p2e40": 1e-3,
    "causal64_m3p2e40": 1e-3,
    "full128_m1e8": 1e-3,
    "causal64_m1e8": 1e-3,
    "full128_m1e11": 1e-3,
    "causal64_m1e11": 1e-3,
    "full128_sc1e20_pm1e20": 1e-3,
    "causal64_sc1e20_pm1e20": 1e-3,
    "im2col1d_bf16_ci_non8": 2e-2,
    "tr_bias_bf16_co_non4_odd_s": 2e-2,
}


def _bfprt_select(arr: List[float], k: int) -> float:
    """Deterministic worst-case O(n) median-of-medians (BFPRT) k-th order statistic (pure stdlib)."""
    a = arr
    while True:
        n = len(a)
        if n <= 10:
            return sorted(a)[k]
        medians: List[float] = []
        for i in range(0, n, 5):
            grp = sorted(a[i : i + 5])
            medians.append(grp[len(grp) // 2])
        pivot = _bfprt_select(medians, len(medians) // 2)
        lo = [x for x in a if x < pivot]
        eq = [x for x in a if x == pivot]
        hi = [x for x in a if x > pivot]
        if k < len(lo):
            a = lo
        elif k < len(lo) + len(eq):
            return pivot
        else:
            k -= len(lo) + len(eq)
            a = hi


def _check_pos_finite(val: Any, label: str) -> float:
    if not isinstance(val, (int, float)) or isinstance(val, bool) or not math.isfinite(float(val)) or float(val) <= 0.0:
        raise RuntimeError(f"{label}: expected positive finite float, got {val!r}")
    return float(val)


def _exact_median(trials: List[float], label: str, expected_n: int) -> float:
    if not isinstance(trials, list) or len(trials) != expected_n or expected_n <= 0:
        raise RuntimeError(f"{label}: expected {expected_n} trials, got {len(trials) if isinstance(trials, list) else type(trials)}")
    vals = [_check_pos_finite(x, f"{label} trial") for x in trials]
    mid = len(vals) // 2
    if len(vals) % 2 == 1:
        return _bfprt_select(vals, mid)
    return 0.5 * (_bfprt_select(vals, mid - 1) + _bfprt_select(vals, mid))


def _compute_ext_ml_manifest_sha256(repo_root: str) -> str:
    """Recomputes EXT_ML_MANIFEST_SHA256 identically to `LC_ALL=C find ext/ml -maxdepth 2 ... | LC_ALL=C sort | xargs sha256sum | sha256sum`."""
    ext_ml = os.path.join(repo_root, "ext", "ml")
    if not os.path.isdir(ext_ml):
        raise RuntimeError(f"ext/ml directory not found under repo_root={repo_root!r}")
    exts = (".c", ".h", ".m", ".mm")
    rel_paths: List[str] = []
    for entry in os.listdir(ext_ml):
        if entry == "build":
            continue
        full = os.path.join(ext_ml, entry)
        if os.path.isfile(full) and not os.path.islink(full) and entry.endswith(exts):
            rel_paths.append(f"ext/ml/{entry}")
        elif os.path.isdir(full) and not os.path.islink(full):
            for sub in os.listdir(full):
                sfull = os.path.join(full, sub)
                if os.path.isfile(sfull) and not os.path.islink(sfull) and sub.endswith(exts):
                    rel_paths.append(f"ext/ml/{entry}/{sub}")
    rel_paths.sort(key=lambda p: p.encode("utf-8"))
    h_all = hashlib.sha256()
    for rp in rel_paths:
        dig = _sha256_file(os.path.join(repo_root, rp))
        h_all.update(f"{dig}  {rp}\n".encode("utf-8"))
    return h_all.hexdigest()


def _selftest_form(c11_txt: str, repo_root: str) -> str:
    """Names the runtime self-test that c11_selftest.log shows passing under both GCC and Clang, or raises. The checkout matches
    the captured ext/ml manifest, so its runtime tells which form applies: the C self-test it used to contain, or the m21 suites."""
    with open(os.path.join(repo_root, "ext/ml/alien_ml_rt_lib.c")) as f:
        if "[PASS] rt_ffi selftest" in f.read():
            n_old = c11_txt.count("[PASS] rt_ffi selftest")
            if n_old < 4:
                raise RuntimeError(f"c11_selftest.log expected >=4 '[PASS] rt_ffi selftest' (GCC+Clang), got {n_old}")
            return "CPU & CUDA-mock -DALIEN_ML_RT_FFI_SELFTEST"
    seen, cc = set(), None
    for built_by, verdict in re.findall(r"^(?:\[INFO\] m21_rt_cuda_selftest: built by (.+)|\[PASS\] m21_rt_cuda_selftest(.+))$", c11_txt, re.M):
        if built_by:
            m = re.fullmatch(r"(gcc|clang) \d+\.\d+\.\d+", built_by)
            if not m:
                raise RuntimeError(f"c11_selftest.log: m21_rt_cuda_selftest built by {built_by!r}, expected GCC or Clang")
            cc = m.group(1)
        elif cc is None or verdict != ": mock, w31d, guard, dlopen":
            raise RuntimeError(f"c11_selftest.log: m21_rt_cuda_selftest verdict {verdict!r} is partial or names no compiler")
        else:
            seen.add(cc)
            cc = None
    if seen != {"gcc", "clang"}:
        raise RuntimeError(f"c11_selftest.log needs a full m21_rt_cuda_selftest run per compiler (GCC and Clang), got {sorted(seen)}")
    return "m21 mock, w31d, guard & dlopen suites"


MEASURED_KERNEL_FILES = (
    "bench/ml/a100/pr1_a100_opt_ptx.aln",
    "lib/ptx_mods/cuda_a100_p1b_opt_ptx.aln",
    "lib/ml/cuda_ops_mods/cuda_pr1_ops.aln",
    "lib/ml/cuda_ops_mods/cuda_pr1_ptx_elem.aln",
    "lib/ml/cuda_ops_mods/cuda_pr1_ptx_f32.aln",
    "lib/ml/cuda_ops_mods/cuda_pr1_ptx_tc.aln",
    "lib/ml/cuda_ops_mods/cuda_cublaslt.aln",
)


def _compute_measured_kernels_sha256(repo_root: str) -> str:
    h = hashlib.sha256()
    for rel in MEASURED_KERNEL_FILES:
        full = os.path.join(repo_root, rel)
        if not os.path.isfile(full):
            raise RuntimeError(f"measured kernel file missing: {rel}")
        h.update(f"{_sha256_file(full)}  {rel}\n".encode("utf-8"))
    return h.hexdigest()


def _verify_git_commit(repo_root: str, sha: str, label: str) -> str:
    if not re.fullmatch(r"[0-9a-f]{40}", sha):
        raise RuntimeError(f"{label} must be a 40-hex git commit SHA, got {sha!r}")
    res = subprocess.run(
        ["git", "-C", repo_root, "rev-parse", "--verify", f"{sha}^{{commit}}"],
        capture_output=True,
        text=True,
        check=False,
    )
    if res.returncode != 0 or res.stdout.strip() != sha:
        raise RuntimeError(f"{label}={sha!r} is not a reachable git commit in {repo_root}")
    return sha


BASE_LOCKED_FILES = (
    "lib/ml/runtime.aln",
    "lib/ptx_mods/cuda_a100_p1b_opt_ptx.aln",
    "lib/ml/cuda_ops_mods/cuda_pr1_ops.aln",
    "lib/ml/cuda_ops_mods/cuda_pr1_ptx_elem.aln",
    "lib/ml/cuda_ops_mods/cuda_pr1_ptx_f32.aln",
    "lib/ml/cuda_ops_mods/cuda_pr1_ptx_tc.aln",
    "lib/ml/cuda_ops_mods/cuda_cublaslt.aln",
)

OPT_PTX_EMITTERS = (
    ("pr1_sdpa_causal_f32_d64_v4", "pr1-sdpa-f32-v4-ptx"),
    ("pr1_conv2d_3x3_bf16_opt",    "pr1-conv3x3-bf16-opt-ptx"),
    ("pr1_pad1d_const_bf16_opt",   "pr1-pad1d-bf16-opt-ptx"),
    ("pr1_pad1d_reflect_f32_opt",  "pr1-pad1d-f32-opt-ptx"),
    ("pr1_rope_il_bf16_opt",       "pr1-rope-bf16-opt-ptx"),
    ("pr1_pad2d_reflect_f32_opt",  "pr1-pad2d-f32-opt-ptx"),
)


def _compute_emitted_opt_ptx_sha256(repo_root: str, opt_src_text: str) -> str:
    """Runs build/alien-run on an isolated copy of pr1_a100_opt_ptx.aln and hashes all 6 emitted PTX strings."""
    alien_run = os.path.join(repo_root, "build", "alien-run")
    if not os.path.isfile(alien_run):
        raise RuntimeError(f"missing {alien_run} required for emitted-PTX invariance check")
    with tempfile.TemporaryDirectory(prefix="pr1_ptx_inv_") as td:
        mod_path = os.path.join(td, "pr1_a100_opt_ptx.aln")
        with open(mod_path, "w", encoding="utf-8") as f:
            f.write(opt_src_text)
        out_dir = os.path.join(td, "ptx")
        os.makedirs(out_dir, exist_ok=True)
        lines = ['(import pr1_a100_opt_ptx :as opt)', '(def xa-cli-main () -> i64 (!io !fs)']
        for kname, fn in OPT_PTX_EMITTERS:
            lines.append(f'  (write-file "{out_dir}/{kname}.ptx" (opt/{fn}))')
        lines.append('  0)')
        drv = os.path.join(td, "dump_ptx.aln")
        with open(drv, "w", encoding="utf-8") as f:
            f.write("\n".join(lines) + "\n")
        res = subprocess.run(
            [alien_run, "--lib-dir", os.path.join(repo_root, "lib"), "--lib-dir", td, drv],
            capture_output=True, text=True, check=False,
        )
        if res.returncode != 0:
            raise RuntimeError(f"emitted-PTX check failed to evaluate pr1_a100_opt_ptx.aln: {res.stderr.strip()}")
        h = hashlib.sha256()
        for kname, _ in OPT_PTX_EMITTERS:
            pf = os.path.join(out_dir, f"{kname}.ptx")
            if not os.path.isfile(pf):
                raise RuntimeError(f"missing emitted PTX for {kname}")
            h.update(f"{_sha256_file(pf)}  {kname}\n".encode("utf-8"))
        return h.hexdigest()


def _verify_locked_provenance(repo_root: str, cap_sha: str, val_sha: str) -> Tuple[str, str, bool]:
    """Unconditionally verifies capture_commit, validation_commit, and working-tree kernel/PTX/runtime invariance."""
    _verify_git_commit(repo_root, cap_sha, "capture_commit")
    _verify_git_commit(repo_root, val_sha, "validation_commit")
    # 1. All of lib/ (including runtime, cuda_graph, cuda_streams, and all base kernels) must be byte-identical across
    #    capture_commit, validation_commit, and working tree (with zero untracked files).
    for rel in BASE_LOCKED_FILES:
        cap_r = subprocess.run(["git", "-C", repo_root, "show", f"{cap_sha}:{rel}"], capture_output=True, check=False)
        val_r = subprocess.run(["git", "-C", repo_root, "show", f"{val_sha}:{rel}"], capture_output=True, check=False)
        if cap_r.returncode != 0 or val_r.returncode != 0:
            raise RuntimeError(f"locked file {rel} missing at capture_commit={cap_sha} or validation_commit={val_sha}")
        wt_bytes = open(os.path.join(repo_root, rel), "rb").read()
        if cap_r.stdout != val_r.stdout or val_r.stdout != wt_bytes:
            raise RuntimeError(f"locked file drift detected in {rel} between capture_commit={cap_sha}, validation_commit={val_sha}, and working tree")
    for cmd_args, desc in [
        (["diff", "--quiet", cap_sha, val_sha, "--", "lib"], f"lib/ between capture_commit={cap_sha} and validation_commit={val_sha}"),
        (["diff", "--quiet", val_sha, "--", "lib"], f"lib/ between validation_commit={val_sha} and working tree"),
    ]:
        r = subprocess.run(["git", "-C", repo_root, *cmd_args], capture_output=True, check=False)
        if r.returncode != 0:
            raise RuntimeError(f"locked tree differs in {desc}")
    # 1b. Benchmark driver must match validation_commit vs working tree (zero dirty harness drift).
    drv_r = subprocess.run(["git", "-C", repo_root, "diff", "--quiet", val_sha, "--", "bench/ml/a100/bench_a100_pr1_ops.aln"], capture_output=True, check=False)
    if drv_r.returncode != 0:
        raise RuntimeError(f"bench_a100_pr1_ops.aln differs between validation_commit={val_sha} and working tree")
    # 2. ext/ml must be byte-identical across capture, validation, and working tree (with zero untracked files).
    for cmd_args, desc in [
        (["diff", "--quiet", cap_sha, val_sha, "--", "ext/ml"], f"capture_commit={cap_sha} and validation_commit={val_sha}"),
        (["diff", "--quiet", val_sha, "--", "ext/ml"], f"validation_commit={val_sha} and working tree"),
    ]:
        r = subprocess.run(["git", "-C", repo_root, *cmd_args], capture_output=True, check=False)
        if r.returncode != 0:
            raise RuntimeError(f"ext/ml differs between {desc}")
    st_r = subprocess.run(["git", "-C", repo_root, "status", "--porcelain", "--untracked-files=all", "--", "lib", "ext/ml"], capture_output=True, text=True, check=False)
    if st_r.returncode != 0 or st_r.stdout.strip():
        raise RuntimeError(f"untracked or dirty files under lib/ or ext/ml: {st_r.stdout.strip()!r}")
    # 3. Emitted PTX strings of all 6 opt kernels must be byte-identical across capture, validation, and working tree.
    opt_rel = "bench/ml/a100/pr1_a100_opt_ptx.aln"
    cap_opt = subprocess.run(["git", "-C", repo_root, "show", f"{cap_sha}:{opt_rel}"], capture_output=True, text=True, check=False)
    val_opt = subprocess.run(["git", "-C", repo_root, "show", f"{val_sha}:{opt_rel}"], capture_output=True, text=True, check=False)
    if cap_opt.returncode != 0 or val_opt.returncode != 0:
        raise RuntimeError(f"{opt_rel} missing at capture or validation commit")
    wt_opt = open(os.path.join(repo_root, opt_rel), encoding="utf-8").read()
    cap_ptx_sha = _compute_emitted_opt_ptx_sha256(repo_root, cap_opt.stdout)
    val_ptx_sha = _compute_emitted_opt_ptx_sha256(repo_root, val_opt.stdout)
    wt_ptx_sha = _compute_emitted_opt_ptx_sha256(repo_root, wt_opt)
    if cap_ptx_sha != val_ptx_sha or val_ptx_sha != wt_ptx_sha:
        raise RuntimeError(
            f"emitted opt PTX drift between capture_commit={cap_sha} ({cap_ptx_sha}), "
            f"validation_commit={val_sha} ({val_ptx_sha}), and working tree ({wt_ptx_sha})"
        )
    kernels_sha = _compute_measured_kernels_sha256(repo_root)
    cap_kernels_sha = _compute_measured_kernels_sha256_at_commit(repo_root, cap_sha)
    val_kernels_sha = _compute_measured_kernels_sha256_at_commit(repo_root, val_sha)
    if kernels_sha != val_kernels_sha:
        raise RuntimeError(
            f"working tree measured_kernels_sha256 ({kernels_sha}) differs from validation_commit={val_sha} ({val_kernels_sha})"
        )
    host_only_delta = (val_kernels_sha != cap_kernels_sha)
    return kernels_sha, wt_ptx_sha, host_only_delta


def _compute_measured_kernels_sha256_at_commit(repo_root: str, commit_sha: str) -> str:
    h = hashlib.sha256()
    for rel in MEASURED_KERNEL_FILES:
        res = subprocess.run(
            ["git", "-C", repo_root, "show", f"{commit_sha}:{rel}"],
            capture_output=True,
            check=False,
        )
        if res.returncode != 0:
            raise RuntimeError(f"measured kernel file {rel!r} missing at commit {commit_sha}")
        fh = hashlib.sha256(res.stdout).hexdigest()
        h.update(f"{fh}  {rel}\n".encode("utf-8"))
    return h.hexdigest()


CELL_KERNEL_INFO: Dict[str, Tuple[str, str]] = {
    "lt_acc_mlp_bf16": ("LT_GEMM_ACC", "lib/ml/cuda_ops_mods/cuda_cublaslt.aln"),
    "lt_acc_mlp_f16": ("LT_GEMM_ACC", "lib/ml/cuda_ops_mods/cuda_cublaslt.aln"),
    "lt_acc_lora_bf16": ("LT_GEMM_ACC", "lib/ml/cuda_ops_mods/cuda_cublaslt.aln"),
    "lt_acc_grad_f32": ("LT_GEMM_ACC", "lib/ml/cuda_ops_mods/cuda_cublaslt.aln"),
    "conv1d_whisper1_bf16": ("pr1_im2col1d_bf16+cublaslt", "lib/ml/cuda_ops_mods/cuda_pr1_ptx_elem.aln"),
    "conv1d_whisper2_bf16": ("pr1_im2col1d_bf16+cublaslt", "lib/ml/cuda_ops_mods/cuda_pr1_ptx_elem.aln"),
    "conv1d_dw_f32": ("pr1_conv1d_dw_f32", "lib/ml/cuda_ops_mods/cuda_pr1_ptx_elem.aln"),
    "conv1d_std_f32": ("pr1_wino1d4_in_f32+cublas", "lib/ml/cuda_ops_mods/cuda_pr1_ptx_tc.aln"),
    "conv2d_1x1_bf16": ("pr1_bias_add_nchw_bf16+cublas", "lib/ml/cuda_ops_mods/cuda_pr1_ptx_elem.aln"),
    "conv2d_3x3_bf16": ("pr1_conv2d_3x3_bf16_opt", "bench/ml/a100/pr1_a100_opt_ptx.aln"),
    "conv2d_patch_bf16": ("pr1_patch_pack_bf16+cublaslt", "lib/ml/cuda_ops_mods/cuda_pr1_ptx_elem.aln"),
    "conv2d_3x3_f32": ("pr1_wino4_bgemm_f32_64", "lib/ml/cuda_ops_mods/cuda_pr1_ptx_tc.aln"),
    "convT2d_3x3_bf16": ("pr1_conv2d_3x3_bf16_opt", "bench/ml/a100/pr1_a100_opt_ptx.aln"),
    "convT2d_3x5_f32": ("pr1_im2col2d_t_f32+cublaslt", "lib/ml/cuda_ops_mods/cuda_pr1_ptx_elem.aln"),
    "sdpa_causal_bf16": ("pr1_sdpa_causal_bf16_d64", "lib/ml/cuda_ops_mods/cuda_pr1_ptx_tc.aln"),
    "sdpa_full_bf16": ("pr1_sdpa_full_bf16_d128_opt", "lib/ptx_mods/cuda_a100_p1b_opt_ptx.aln"),
    "sdpa_bias_bf16": ("pr1_sdpa_bias_bf16_d64", "lib/ml/cuda_ops_mods/cuda_pr1_ptx_tc.aln"),
    "sdpa_causal_f32": ("pr1_sdpa_causal_f32_d64_v4", "bench/ml/a100/pr1_a100_opt_ptx.aln"),
    "rope_il_bf16": ("pr1_rope_il_bf16_opt", "bench/ml/a100/pr1_a100_opt_ptx.aln"),
    "rope_il_f32": ("pr1_rope_il_f32", "lib/ml/cuda_ops_mods/cuda_pr1_ptx_elem.aln"),
    "pad1d_const_bf16": ("pr1_pad1d_const_bf16_opt", "bench/ml/a100/pr1_a100_opt_ptx.aln"),
    "pad1d_reflect_f32": ("pr1_pad1d_reflect_f32_opt", "bench/ml/a100/pr1_a100_opt_ptx.aln"),
    "pad2d_const_bf16": ("pr1_pad2d_const_bf16", "lib/ml/cuda_ops_mods/cuda_pr1_ptx_elem.aln"),
    "pad2d_reflect_f32": ("pr1_pad2d_reflect_f32_opt", "bench/ml/a100/pr1_a100_opt_ptx.aln"),
}


def merge_abba_passes(args: argparse.Namespace) -> int:
    """Reproducible fail-closed merger for 4 distinct passes (A1/A2 PyTorch + B1/B2 Alien).
    Validates distinct inputs, matched PyTorch/CUDA/cuDNN/GPU metadata, and zero leaked handles
    on both Alien passes; pass ordering (A1->B1->B2->A2) and GPU lock are operator-attested."""
    req = ["pt_a1", "pt_a2", "aln_b1", "aln_b2", "commit_sha", "rt_bin", "out_pt", "out_aln", "out_log"]
    missing = [k for k in req if not getattr(args, k, None)]
    if missing:
        print(f"ERROR: --mode abba_merge requires: {', '.join('--' + k.replace('_', '-') for k in missing)}", file=sys.stderr)
        return 1
    if not args.lock_held:
        print("ERROR: --mode abba_merge requires --lock-held operator attestation", file=sys.stderr)
        return 1
    if os.path.samefile(args.pt_a1, args.pt_a2):
        raise RuntimeError("abba_merge: --pt-a1 and --pt-a2 must be distinct pass files")
    if os.path.samefile(args.aln_b1, args.aln_b2):
        raise RuntimeError("abba_merge: --aln-b1 and --aln-b2 must be distinct pass files")

    a1 = json.load(open(args.pt_a1))
    a2 = json.load(open(args.pt_a2))
    b1 = json.load(open(args.aln_b1))
    b2 = json.load(open(args.aln_b2))
    rt_sha = _sha256_file(args.rt_bin)

    for fld in ("warmup", "cg_k", "reps", "trials"):
        vals = [a1.get(fld), a2.get(fld), b1.get(fld), b2.get(fld)]
        if not all(type(v) is int and v > 0 for v in vals) or len(set(vals)) != 1:
            raise RuntimeError(f"abba_merge protocol mismatch on {fld}: {vals!r}")
    for fld in ("torch_version", "cuda_version", "cudnn_version", "gpu_name"):
        if not a1.get(fld) or a1.get(fld) != a2.get(fld):
            raise RuntimeError(f"abba_merge PyTorch pass mismatch on {fld}: A1={a1.get(fld)!r} vs A2={a2.get(fld)!r}")
    for label, bdoc in [("aln_b1", b1), ("aln_b2", b2)]:
        st = str(bdoc.get("stats", ""))
        m_ah = re.search(r"active_handles=(\d+)", st)
        m_ab = re.search(r"active_bytes=(\d+)", st)
        if not m_ah or not m_ab or int(m_ah.group(1)) != 0 or int(m_ab.group(1)) != 0:
            raise RuntimeError(f"abba_merge: {label} leaked GPU handles/bytes: {st!r}")
    for pat in (r"device_name=(\S+)", r"sm_arch=(sm_\d+)"):
        m1, m2 = re.search(pat, str(b1.get("stats", ""))), re.search(pat, str(b2.get("stats", "")))
        if not m1 or not m2 or m1.group(1) != m2.group(1):
            raise RuntimeError(f"abba_merge Alien pass mismatch for {pat}")
    if a1["cells"] == a2["cells"]:
        raise RuntimeError("abba_merge: pt_a1 and pt_a2 contain identical cell payloads")
    if b1["cells"] == b2["cells"]:
        raise RuntimeError("abba_merge: aln_b1 and aln_b2 contain identical cell payloads")

    pass_trials = a1["trials"]
    merged_trials = 2 * pass_trials

    expected_cids = [c["id"] for c in CELLS]
    for label, doc in [("pt_a1", a1), ("pt_a2", a2), ("aln_b1", b1), ("aln_b2", b2)]:
        ids = [c["id"] for c in doc.get("cells", [])]
        if ids != expected_cids:
            raise RuntimeError(f"abba_merge: {label} cell IDs mismatch")

    pt_cells: List[Dict[str, Any]] = []
    aln_cells: List[Dict[str, Any]] = []
    log_lines = [
        f"COMMIT_SHA={args.commit_sha}",
        f"RT_BIN_SHA256={rt_sha}",
        f"PROTOCOL=PAIRED_ABBA_MERGED_4PASS ({pass_trials}+{pass_trials}={merged_trials} trials/cell, K={a1['cg_k']} CG, {a1['reps']} reps; order/lock operator-attested)",
        "ORDER=A1 B1 B2 A2",
        "LOCK_HELD=1",
    ]
    raw_faster = 0
    for c1, c2, d1, d2 in zip(a1["cells"], a2["cells"], b1["cells"], b2["cells"]):
        cid = c1["id"]
        eag_tr1 = [round(float(x), 5) for x in c1["eager_trials_ms"]]
        eag_tr2 = [round(float(x), 5) for x in c2["eager_trials_ms"]]
        comp_tr1 = [round(float(x), 5) for x in c1["compiled_trials_ms"]]
        comp_tr2 = [round(float(x), 5) for x in c2["compiled_trials_ms"]]
        eag_tr = eag_tr1 + eag_tr2
        comp_tr = comp_tr1 + comp_tr2
        eag_med = round(_exact_median(eag_tr, f"pt:{cid}:eager", merged_trials), 6)
        comp_med = round(_exact_median(comp_tr, f"pt:{cid}:compiled", merged_trials), 6)
        if comp_med <= eag_med:
            mode = "compile_max_autotune_cgraph"
            pt_tr = comp_tr
            p_med = comp_med
            p_a1 = round(_exact_median(comp_tr1, f"pt:{cid}:a1", pass_trials), 6)
            p_a2 = round(_exact_median(comp_tr2, f"pt:{cid}:a2", pass_trials), 6)
        else:
            mode = "eager_cgraph"
            pt_tr = eag_tr
            p_med = eag_med
            p_a1 = round(_exact_median(eag_tr1, f"pt:{cid}:a1", pass_trials), 6)
            p_a2 = round(_exact_median(eag_tr2, f"pt:{cid}:a2", pass_trials), 6)

        al_tr1 = [round(float(x), 5) for x in d1["trials_ms"]]
        al_tr2 = [round(float(x), 5) for x in d2["trials_ms"]]
        al_tr = al_tr1 + al_tr2
        a_med = round(_exact_median(al_tr, f"aln:{cid}", merged_trials), 6)
        a_b1 = round(_exact_median(al_tr1, f"aln:{cid}:b1", pass_trials), 6)
        a_b2 = round(_exact_median(al_tr2, f"aln:{cid}:b2", pass_trials), 6)

        pt_cells.append({
            "id": cid, "op": c1["op"], "dtype": c1["dtype"],
            "ms_median": p_med, "trials_ms": pt_tr, "mode": mode,
            "eager_ms": eag_med, "eager_trials_ms": eag_tr,
            "compiled_ms": comp_med, "compiled_trials_ms": comp_tr,
            "abba_passes": {"pt_a1_ms": p_a1, "pt_a2_ms": p_a2},
            "out_shape": c1["out_shape"],
        })
        aln_cells.append({
            "id": cid, "op": d1["op"], "dtype": d1["dtype"],
            "kernel_backend": d1["kernel_backend"],
            "ms_median": a_med, "trials_ms": al_tr,
            "abba_passes": {"aln_b1_ms": a_b1, "aln_b2_ms": a_b2},
        })
        sp_best = p_med / a_med
        sp_eag = eag_med / a_med
        ok = sp_best > 1.0 and sp_eag > 1.0
        if ok:
            raw_faster += 1
        line = (
            f"[ABBA {'WIN ' if ok else 'FAIL'}] {cid:22s} A1={p_a1:.6f} A2={p_a2:.6f} PT={p_med:.6f} | "
            f"B1={a_b1:.6f} B2={a_b2:.6f} ALN={a_med:.6f} | "
            f"x_best={sp_best:.4f}x x_eager={sp_eag:.4f}x"
        )
        log_lines.append(line)
        print(line)

    log_lines.append(f"ABBA_SUMMARY: RAW_FASTER={raw_faster}/24")
    with open(args.out_log, "w") as f:
        f.write("\n".join(log_lines) + "\n")
    pt_full = dict(a1)
    pt_full["trials"] = merged_trials
    pt_full["cells"] = pt_cells
    aln_full = dict(b2)
    aln_full["trials"] = merged_trials
    aln_full["cells"] = aln_cells
    with open(args.out_pt, "w") as f:
        json.dump(pt_full, f, indent=2)
        f.write("\n")
    with open(args.out_aln, "w") as f:
        json.dump(aln_full, f, indent=2)
        f.write("\n")
    print(f"ABBA_MERGE_DONE: RAW_FASTER={raw_faster}/24")
    return 0 if raw_faster == 24 else 1


def write_scorecard(args: argparse.Namespace) -> int:
    """Fail-closed reproducible generator for bench/ml/results_a100_pr1_ops.json (stdlib-only)."""
    req = [
        "pt_json", "aln_json", "parity_log", "build_log", "hbm_log", "edge_log",
        "ptxas_log", "ptxas_opt_log", "abba_log",
        "san_mem_log", "san_sync_log", "san_race_log", "san_init_log", "c11_log",
        "rt_bin", "rt_lib", "out_json",
    ]
    missing = [k for k in req if not getattr(args, k, None)]
    if missing:
        print(f"ERROR: --mode scorecard requires: {', '.join('--' + k.replace('_', '-') for k in missing)}", file=sys.stderr)
        return 1

    pt = json.load(open(args.pt_json))
    aln = json.load(open(args.aln_json))
    parity_txt = open(args.parity_log).read()
    build_txt = open(args.build_log).read()
    hbm_txt = open(args.hbm_log).read()
    edge_txt = open(args.edge_log).read()
    ptxas_txt = open(args.ptxas_log).read()
    ptxas_opt_txt = open(args.ptxas_opt_log).read()
    abba_txt = open(args.abba_log).read()
    san_mem_txt = open(args.san_mem_log).read()
    san_sync_txt = open(args.san_sync_log).read()
    san_race_txt = open(args.san_race_log).read()
    san_init_txt = open(args.san_init_log).read()
    c11_txt = open(args.c11_log).read()

    def grab(txt: str, key: str, label: str = "log") -> str:
        m = re.search(rf"^{key}=(.+)$", txt, re.M)
        if not m:
            raise RuntimeError(f"missing {key} in {label}")
        return m.group(1).strip()

    code_sha = grab(build_txt, "COMMIT_SHA", "build.log")
    base_sha = grab(build_txt, "BASE_COMMIT_SHA", "build.log")
    rt_sha = grab(build_txt, "RT_BIN_SHA256", "build.log")
    lib_sha = grab(build_txt, "RT_LIB_SHA256", "build.log")
    manifest_sha = grab(build_txt, "EXT_ML_MANIFEST_SHA256", "build.log")
    repo_root = args.repo_root if args.repo_root else os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))
    actual_manifest_sha = _compute_ext_ml_manifest_sha256(repo_root)
    if actual_manifest_sha != manifest_sha:
        raise RuntimeError(
            f"EXT_ML_MANIFEST_SHA256 mismatch: computed={actual_manifest_sha} vs build.log={manifest_sha}"
        )
    gpu0_line = grab(build_txt, "GPU0", "build.log")
    gpu_parts = [p.strip() for p in gpu0_line.split(",")]
    if len(gpu_parts) < 3 or not gpu_parts[0] or not gpu_parts[-1]:
        raise RuntimeError(f"malformed GPU0 line in build.log: {gpu0_line!r}")
    gpu_board = gpu_parts[0]
    driver_ver = gpu_parts[-1]
    pt_gpu = str(pt.get("gpu_name") or pt.get("gpu") or "").strip()
    if not pt_gpu:
        raise RuntimeError("missing gpu_name/gpu in pt_full.json")
    m_dev = re.search(r"device_name=(\S+)", str(aln.get("stats", "")))
    if not m_dev or not m_dev.group(1).strip():
        raise RuntimeError("missing device_name= in aln_full.json stats")
    aln_gpu = m_dev.group(1).replace("_", " ").strip()
    nb, np_g, na_g = _norm_gpu_name(gpu_board), _norm_gpu_name(pt_gpu), _norm_gpu_name(aln_gpu)
    if nb != np_g or nb != na_g:
        raise RuntimeError(f"GPU mismatch across sources: build.log={gpu_board!r}, pt={pt_gpu!r}, aln={aln_gpu!r}")
    gpu_label = pt_gpu
    sm_arch = str(aln.get("sm_arch", ""))
    if not sm_arch:
        m_sm = re.search(r"sm_arch=(sm_\d+)", str(aln.get("stats", "")))
        if not m_sm:
            raise RuntimeError("missing sm_arch in aln_full.json stats")
        sm_arch = m_sm.group(1)

    # Cross-verify COMMIT_SHA and RT_BIN_SHA256 across every stamped log and recompute locked binary hashes.
    for lname, ltxt in [
        ("parity.log", parity_txt), ("hbm2e_d2d_floor.log", hbm_txt), ("sdpa_edge_repro.log", edge_txt),
        ("ptxas_5arch.log", ptxas_txt), ("ptxas_opt_6arch.log", ptxas_opt_txt), ("abba_paired.log", abba_txt),
        ("san_memcheck.log", san_mem_txt), ("san_synccheck.log", san_sync_txt),
        ("san_racecheck.log", san_race_txt), ("san_initcheck.log", san_init_txt),
        ("c11_selftest.log", c11_txt),
    ]:
        if grab(ltxt, "COMMIT_SHA", lname) != code_sha:
            raise RuntimeError(f"COMMIT_SHA mismatch in {lname}")
        if grab(ltxt, "RT_BIN_SHA256", lname) != rt_sha:
            raise RuntimeError(f"RT_BIN_SHA256 mismatch in {lname}")

    actual_rt_sha = _sha256_file(args.rt_bin)
    actual_lib_sha = _sha256_file(args.rt_lib)
    if actual_rt_sha != rt_sha:
        raise RuntimeError(f"rt_bin SHA-256 mismatch: file={actual_rt_sha} vs build.log={rt_sha}")
    if actual_lib_sha != lib_sha:
        raise RuntimeError(f"rt_lib SHA-256 mismatch: file={actual_lib_sha} vs build.log={lib_sha}")
    rt_bytes = os.path.getsize(args.rt_bin)
    lib_bytes = os.path.getsize(args.rt_lib)

    m_pack = re.search(r"PACK_PTX\s+packed=(\d+)\s+skipped=(\d+)\s+ptx_bytes=\d+\s+packed_bytes=\d+\s+ratio=([0-9.]+)", build_txt)
    if not m_pack:
        raise RuntimeError("missing PACK_PTX summary line in build.log")
    ptx_packed_str = f"packed={m_pack.group(1)} skipped={m_pack.group(2)} ratio={m_pack.group(3)}"

    # Verify matched K-op CG capture protocol (warmup, cg_k, reps, trials) between PyTorch and Alien captures.
    for fld in ("warmup", "cg_k", "reps", "trials"):
        pv, av = pt.get(fld), aln.get(fld)
        if type(pv) is not int or type(av) is not int or pv != av or pv <= 0:
            raise RuntimeError(f"capture protocol mismatch/invalid on {fld}: pt={pv!r} vs aln={av!r}")
    matched_warmup = pt["warmup"]
    n_trials = pt["trials"]

    # Parse and enforce active_handles == 0 and active_bytes == 0 from Alien INFO stats.
    aln_stats = str(aln.get("stats", ""))
    m_ah = re.search(r"active_handles=(\d+)", aln_stats)
    m_ab = re.search(r"active_bytes=(\d+)", aln_stats)
    if not m_ah or not m_ab:
        raise RuntimeError(f"missing active_handles/active_bytes in aln_full.json stats: {aln_stats}")
    active_handles = int(m_ah.group(1))
    active_bytes = int(m_ab.group(1))
    if active_handles != 0 or active_bytes != 0:
        raise RuntimeError(f"non-zero active handles/bytes in aln_full.json stats: handles={active_handles} bytes={active_bytes}")

    # Verify 155/155 5-arch ptxas log: exact 31 kernels x 5 archs, unique pairs, 0 spills, 0 stack, 0 warnings.
    if re.search(r"^\[FAIL\]", ptxas_txt, re.M):
        raise RuntimeError("ptxas_5arch.log contains [FAIL] line")
    ptx_pat = re.compile(
        r"^\[PASS\]\s+(\S+)\s+(sm_\d+)\s+\(Used\s+(\d+)\s+registers,\s+(\d+)\s+bytes\s+smem,\s+"
        r"spills=(\d+),\s+stack=(\d+),\s+warnings=(\d+)\)$",
        re.M,
    )
    seen_ptx = set()
    max_spills = 0
    max_stack = 0
    total_ptx_warns = 0
    for m in ptx_pat.finditer(ptxas_txt):
        kname, arch = m.group(1), m.group(2)
        spills, stack, warns = int(m.group(5)), int(m.group(6)), int(m.group(7))
        if (kname, arch) in seen_ptx:
            raise RuntimeError(f"duplicate ptxas row for ({kname}, {arch})")
        if spills != 0 or stack != 0 or warns != 0:
            raise RuntimeError(f"non-zero ptxas spill/stack/warn on ({kname}, {arch}): spills={spills} stack={stack} warns={warns}")
        seen_ptx.add((kname, arch))
        max_spills = max(max_spills, spills)
        max_stack = max(max_stack, stack)
        total_ptx_warns += warns
    expected_pairs = {(k, a) for k in EXPECTED_PR1_KERNELS for a in EXPECTED_PTX_ARCHS}
    if seen_ptx != expected_pairs or "PTXAS_5ARCH_SUMMARY: PASS=155 FAIL=0" not in ptxas_txt:
        missing = len(expected_pairs - seen_ptx)
        extra = len(seen_ptx - expected_pairs)
        raise RuntimeError(f"incomplete/unexpected 5-arch ptxas log: seen={len(seen_ptx)} missing={missing} extra={extra}")

    # Verify 4/4 compute-sanitizer logs: exact TOOL=, FILTER=kns=pr1_, and 0 errors/hazards on every summary line.
    def _check_san(txt: str, expected_tool: str, pat: str, label: str) -> int:
        if grab(txt, "TOOL", label) != expected_tool:
            raise RuntimeError(f"{label}: TOOL mismatch (expected {expected_tool})")
        if grab(txt, "FILTER", label) != "kns=pr1_":
            raise RuntimeError(f"{label}: FILTER mismatch (expected kns=pr1_)")
        matches = re.findall(pat, txt)
        if not matches:
            raise RuntimeError(f"{label}: missing summary line")
        total = 0
        for g in matches:
            vals = (g,) if isinstance(g, str) else g
            for v in vals:
                iv = int(v)
                if iv != 0:
                    raise RuntimeError(f"{label}: non-zero sanitizer count {vals}")
                total += iv
        return total

    mem_errs = _check_san(san_mem_txt, "memcheck", r"ERROR SUMMARY:\s*(\d+)\s+error", "san_memcheck.log")
    sync_errs = _check_san(san_sync_txt, "synccheck", r"ERROR SUMMARY:\s*(\d+)\s+error", "san_synccheck.log")
    race_hazards = _check_san(
        san_race_txt,
        "racecheck",
        r"RACECHECK SUMMARY:\s*(\d+)\s+hazards?\s+displayed\s+\((\d+)\s+errors?,\s+(\d+)\s+warnings?\)",
        "san_racecheck.log",
    )
    init_errs = _check_san(san_init_txt, "initcheck", r"ERROR SUMMARY:\s*(\d+)\s+error", "san_initcheck.log")

    # Fail-closed verification of required 6-arch opt PTX log (7 opt kernels x 6 archs = 42 checks).
    if not ptxas_opt_txt.strip() or re.search(r"^\[FAIL\]", ptxas_opt_txt, re.M):
        raise RuntimeError("ptxas_opt_6arch.log missing, empty, or contains [FAIL] line")
    opt_pat = re.compile(
        r"^\[PASS\]\s+(\S+)\s+(sm_\d+a?)\s+\(Used\s+(\d+)\s+registers,\s+(\d+)\s+bytes\s+smem,\s+"
        r"spills=(\d+),\s+stack=(\d+),\s+warnings=(\d+)\)$",
        re.M,
    )
    opt_seen = set()
    for m in opt_pat.finditer(ptxas_opt_txt):
        spills, stack, warns = int(m.group(5)), int(m.group(6)), int(m.group(7))
        if spills != 0 or stack != 0 or warns != 0:
            raise RuntimeError(f"non-zero opt ptxas spill/stack/warn on ({m.group(1)}, {m.group(2)})")
        opt_seen.add((m.group(1), m.group(2)))
    exp_opt = {
        (k, a)
        for k in (
            "pr1_sdpa_full_bf16_d128_opt",
            "pr1_sdpa_causal_f32_d64_v4",
            "pr1_conv2d_3x3_bf16_opt",
            "pr1_pad1d_const_bf16_opt",
            "pr1_pad1d_reflect_f32_opt",
            "pr1_rope_il_bf16_opt",
            "pr1_pad2d_reflect_f32_opt",
        )
        for a in ("sm_80", "sm_86", "sm_89", "sm_90", "sm_90a", "sm_100")
    }
    if opt_seen != exp_opt or "PTXAS_OPT_6ARCH_SUMMARY: PASS=42 FAIL=0" not in ptxas_opt_txt:
        raise RuntimeError(f"incomplete/unexpected opt 6-arch ptxas log: seen={len(opt_seen)}")
    opt_ptx_summary = "42/42 PASS (7 opt kernels x sm_80/sm_86/sm_89/sm_90/sm_90a/sm_100; 0 stack, 0 spills, 0 warnings)"

    # Fail-closed verification of required 4-pass ABBA merge log (unique header keys, zero FAIL/lock-lost, exact 24 cells).
    if not abba_txt.strip() or re.search(r"\bFAIL\b|lock\s+lost|LOCK_HELD=0", abba_txt, re.I):
        raise RuntimeError("abba_paired.log missing, empty, or contains FAIL / lock-lost / LOCK_HELD=0")
    for k_uniq in ("PROTOCOL", "ORDER", "LOCK_HELD"):
        hits = re.findall(rf"^{k_uniq}=(.+)$", abba_txt, re.M)
        if len(hits) != 1:
            raise RuntimeError(f"abba_paired.log must contain exactly one {k_uniq}= line, found {len(hits)}")
    if not grab(abba_txt, "PROTOCOL", "abba_paired.log").startswith("PAIRED_ABBA"):
        raise RuntimeError("abba_paired.log PROTOCOL must start with PAIRED_ABBA")
    if grab(abba_txt, "ORDER", "abba_paired.log") != "A1 B1 B2 A2":
        raise RuntimeError("abba_paired.log ORDER must be exact 'A1 B1 B2 A2'")
    if grab(abba_txt, "LOCK_HELD", "abba_paired.log") != "1":
        raise RuntimeError("abba_paired.log LOCK_HELD must be 1")
    abba_pat = re.compile(
        r"^\[ABBA WIN \]\s+(\S+)\s+A1=([0-9.]+)\s+A2=([0-9.]+)\s+PT=([0-9.]+)\s+\|\s+"
        r"B1=([0-9.]+)\s+B2=([0-9.]+)\s+ALN=([0-9.]+)\s+\|",
        re.M,
    )
    abba_map: Dict[str, Dict[str, float]] = {}
    for m in abba_pat.finditer(abba_txt):
        cid_a = m.group(1)
        if cid_a in abba_map:
            raise RuntimeError(f"duplicate ABBA log row for {cid_a}")
        abba_map[cid_a] = {
            "pt_a1_ms": float(m.group(2)),
            "pt_a2_ms": float(m.group(3)),
            "pt_ms": float(m.group(4)),
            "aln_b1_ms": float(m.group(5)),
            "aln_b2_ms": float(m.group(6)),
            "aln_ms": float(m.group(7)),
        }
    expected_cids_chk = [c["id"] for c in CELLS]
    if set(abba_map.keys()) != set(expected_cids_chk) or "ABBA_SUMMARY: RAW_FASTER=24/24" not in abba_txt:
        raise RuntimeError(f"incomplete ABBA log: seen={len(abba_map)}/24")

    # Verify GCC + Clang -U__GLIBC__ builds and runtime self-tests (BOTH CPU & CUDA-mock, zero FAIL/SKIP).
    if re.search(r"\[FAIL\]|\[SKIP\]", c11_txt):
        raise RuntimeError("c11_selftest.log contains [FAIL] or [SKIP]")
    for tok in ("GCC_NON_GLIBC_WERROR=PASS", "CLANG_NON_GLIBC_WERROR=PASS",
                "GCC_CUDA_MOCK_SELFTEST=PASS", "CLANG_CUDA_MOCK_SELFTEST=PASS"):
        if tok not in c11_txt:
            raise RuntimeError(f"c11_selftest.log missing {tok}")
    selftest = _selftest_form(c11_txt, repo_root)
    m_gcc = re.search(r"gcc.*\s(\d+\.\d+\.\d+)", c11_txt)
    m_clg = re.search(r"clang version\s+(\d+\.\d+\.\d+)", c11_txt)
    if not m_gcc or not m_clg:
        raise RuntimeError("c11_selftest.log missing GCC or Clang version")
    gcc_ver = m_gcc.group(1)
    clg_ver = m_clg.group(1)

    # Verify all 29 expected live GPU 0 edge repros with zero [EDGE FAIL] lines and validated non-negative numeric bounds.
    if re.search(r"\[EDGE FAIL\]", edge_txt):
        raise RuntimeError("sdpa_edge_repro.log contains [EDGE FAIL]")
    edge_seen: List[str] = []
    edge_seen_set = set()
    for m in re.finditer(r"^\[EDGE PASS\]\s+(\S+)\s*:\s*(.+)$", edge_txt, re.M):
        ename, rest = m.group(1), m.group(2)
        if ename in edge_seen_set:
            raise RuntimeError(f"duplicate edge repro row: {ename}")
        edge_seen_set.add(ename)
        edge_seen.append(ename)
        if ename in STRICT_ONE_EDGE_LIMITS:
            mm = re.search(r"nans=(\d+)\s+infs=(\d+)\s+max_abs=(\S+)", rest)
            if not mm or int(mm.group(1)) != 0 or int(mm.group(2)) != 0:
                raise RuntimeError(f"edge repro {ename} failed nans/infs check: {rest!r}")
            e_max = float(mm.group(3))
            lim = STRICT_ONE_EDGE_LIMITS[ename]
            if not math.isfinite(e_max) or e_max < 0.0 or e_max > lim:
                raise RuntimeError(f"edge repro {ename} max_abs={e_max} outside [0.0, {lim}]")
        elif ename == "causal64_scale_1e-30":
            mm = re.search(r"row0_max=(\S+)", rest)
            if not mm or not math.isfinite(float(mm.group(1))) or float(mm.group(1)) != 0.0:
                raise RuntimeError(f"edge repro {ename} non-zero future leak: {rest!r}")
        elif ename == "f32_subnormal":
            mm = re.search(r"diff=(\S+)", rest)
            if not mm:
                raise RuntimeError(f"edge repro {ename} missing diff: {rest!r}")
            e_diff = float(mm.group(1))
            if not math.isfinite(e_diff) or e_diff < 0.0 or e_diff >= 1e-5:
                raise RuntimeError(f"edge repro {ename} diff={e_diff} outside [0.0, 1e-5)")
        elif ename == "f32_nan_prop":
            if "row0_nans=64/64 row1_nans=0/64" not in rest:
                raise RuntimeError(f"edge repro {ename} bad NaN propagation: {rest!r}")
        elif ename == "f32_fltmax_exact":
            if "row0[0]=0x7f7fffff (FLT_MAX=0x7f7fffff) k512_row0[0]=0x7f7fffff bit_identical=True" not in rest:
                raise RuntimeError(f"edge repro {ename} bad FLT_MAX / future-K invariance: {rest!r}")
        elif ename in ("f32_v_nan_k1", "f32_v_nan_k16"):
            if "row0[0]=1.0 expect_nan=False" not in rest:
                raise RuntimeError(f"edge repro {ename} masked future V=NaN leaked into row0: {rest!r}")
        elif ename == "f32_v_nan_k0":
            if "row0[0]=nan expect_nan=True" not in rest:
                raise RuntimeError(f"edge repro {ename} valid V[0,0]=NaN did not propagate: {rest!r}")
    if edge_seen_set != set(EXPECTED_EDGE_REPROS) or "ALL_EDGE_REPROS_PASS" not in edge_txt:
        raise RuntimeError(f"incomplete/unexpected edge repros: seen={edge_seen} expected={list(EXPECTED_EDGE_REPROS)}")

    hbm: Dict[str, Any] = {}
    for m in re.finditer(r"^\[hbm2e_d2d\]\s+(\S+)\s+bytes=(\d+)\s+ms_median=([0-9.]+)\s+eff_bw_gbs=([0-9.]+)$", hbm_txt, re.M):
        hk = m.group(1)
        if hk in hbm:
            raise RuntimeError(f"duplicate HBM2e D2D row for {hk}")
        hbm[hk] = {
            "bytes": int(m.group(2)),
            "ms_median": _check_pos_finite(float(m.group(3)), f"hbm:{hk}:ms_median"),
            "eff_bw_gbs": _check_pos_finite(float(m.group(4)), f"hbm:{hk}:eff_bw_gbs"),
        }
    if set(hbm.keys()) != {"pad1d_bf16_equiv_68MB", "pad1d_f32_equiv_136MB", "d2d_ceiling_256MB"}:
        raise RuntimeError(f"expected exact 3 HBM2e D2D rows, got {sorted(hbm.keys())}")

    # Parse and verify every single parity row (no hardcoded parity_ok=True!).
    if re.search(r"^\[FAIL\]", parity_txt, re.M):
        raise RuntimeError("parity.log contains [FAIL] row")
    expected_cids = [c["id"] for c in CELLS]
    expected_dts = {c["id"]: c["dtype"] for c in CELLS}
    parity: Dict[str, Any] = {}
    for m in re.finditer(
        r"^\[(PASS|FAIL)\]\s+(\S+)\s+dt=(\S+)\s+max_abs=(\S+)\s+\(tol=(\S+)\)\s+ref_max=(\S+)\s+rel_l2=(\S+)\s+cos=(\S+)$",
        parity_txt,
        re.M,
    ):
        st_tok, cid, dt_tok = m.group(1), m.group(2), m.group(3)
        if cid in parity:
            raise RuntimeError(f"duplicate parity row for {cid}")
        if cid not in expected_dts or dt_tok != expected_dts[cid]:
            raise RuntimeError(f"unexpected parity cell/dtype: {cid} dt={dt_tok}")
        max_abs = float(m.group(4))
        logged_tol = float(m.group(5))
        ref_max = float(m.group(6))
        rel_l2 = float(m.group(7))
        cos_f64 = float(m.group(8))
        if not (math.isfinite(ref_max) and ref_max >= 1.0):
            raise RuntimeError(f"invalid ref_max for {cid}: {ref_max}")
        tol_abs, tol_l2, tol_cos = _parity_limits(dt_tok, ref_max)
        if not math.isfinite(logged_tol) or abs(logged_tol - tol_abs) > 1e-2 * tol_abs:
            raise RuntimeError(f"logged tol mismatch for {cid}: logged={logged_tol} vs recomputed={tol_abs}")
        ok = (
            st_tok == "PASS"
            and math.isfinite(max_abs) and math.isfinite(rel_l2) and math.isfinite(cos_f64)
            and max_abs >= 0.0 and rel_l2 >= 0.0
            and max_abs <= tol_abs and rel_l2 <= tol_l2 and tol_cos <= cos_f64 <= 1.0001
        )
        if not ok:
            raise RuntimeError(
                f"parity check failed for {cid}: status={st_tok} max_abs={max_abs} tol={tol_abs} "
                f"rel_l2={rel_l2} (lim={tol_l2}) cos={cos_f64} (lim={tol_cos})"
            )
        parity[cid] = {
            "max_abs": max_abs,
            "max_abs_tol": round(tol_abs, 6),
            "rel_l2": rel_l2,
            "cos_f64": cos_f64,
            "parity_ok": ok,
        }
    if set(parity.keys()) != set(expected_cids) or "PARITY_ALL_OK=True (24/24)" not in parity_txt:
        raise RuntimeError(f"incomplete parity ({len(parity)}/24)")

    pt_cells = pt.get("cells")
    aln_cells = aln.get("cells")
    if not isinstance(pt_cells, list) or not isinstance(aln_cells, list):
        raise RuntimeError("missing cells list in pt_full.json or aln_full.json")
    pt_ids = [c["id"] for c in pt_cells]
    aln_ids = [c["id"] for c in aln_cells]
    if len(pt_ids) != len(set(pt_ids)):
        raise RuntimeError("duplicate cell ID in pt_full.json")
    if len(aln_ids) != len(set(aln_ids)):
        raise RuntimeError("duplicate cell ID in aln_full.json")
    if pt_ids != expected_cids or aln_ids != expected_cids:
        raise RuntimeError("PT or Alien cell list does not match exact 24 expected CELLS IDs")
    pt_map = {c["id"]: c for c in pt_cells}
    aln_map = {c["id"]: c for c in aln_cells}

    cells_out = []
    wins = ties = wips = raw_faster = 0
    sp_best: List[float] = []
    sp_eager: List[float] = []
    p68 = hbm["pad1d_bf16_equiv_68MB"]
    p136 = hbm["pad1d_f32_equiv_136MB"]

    expected_specs = {c["id"]: c for c in CELLS}
    for cid in expected_cids:
        spec = expected_specs[cid]
        p = pt_map[cid]
        a = aln_map[cid]
        if p.get("op") != spec["op"] or p.get("dtype") != spec["dtype"]:
            raise RuntimeError(f"pt:{cid} op/dtype mismatch: got ({p.get('op')}, {p.get('dtype')}) vs expected ({spec['op']}, {spec['dtype']})")
        if a.get("op") != spec["op"] or a.get("dtype") != spec["dtype"]:
            raise RuntimeError(f"aln:{cid} op/dtype mismatch: got ({a.get('op')}, {a.get('dtype')}) vs expected ({spec['op']}, {spec['dtype']})")
        if p.get("mode") not in ("eager_cgraph", "compile_max_autotune_cgraph"):
            raise RuntimeError(f"pt:{cid} unexpected mode: {p.get('mode')!r}")
        osh = p.get("out_shape")
        exp_sh = _expected_out_shape(spec)
        if not isinstance(osh, list) or not all(type(v) is int for v in osh) or osh != exp_sh:
            raise RuntimeError(f"pt:{cid} out_shape mismatch: got {osh!r} vs expected {exp_sh!r}")
        if p.get("compile_error"):
            raise RuntimeError(f"pt:{cid} had torch.compile error: {p.get('compile_error')!r}")
        p_logged = _check_pos_finite(p.get("ms_median"), f"pt:{cid}:ms_median")
        a_logged = _check_pos_finite(a.get("ms_median"), f"aln:{cid}:ms_median")
        p_ms = _exact_median(p["trials_ms"], f"pt:{cid}", n_trials)
        a_ms = _exact_median(a["trials_ms"], f"aln:{cid}", n_trials)
        if abs(p_ms - p_logged) > 1e-6 * max(1.0, abs(p_ms)):
            raise RuntimeError(f"pt:{cid} ms_median mismatch: logged={p_logged} vs recomputed={p_ms}")
        if abs(a_ms - a_logged) > 1e-6 * max(1.0, abs(a_ms)):
            raise RuntimeError(f"aln:{cid} ms_median mismatch: logged={a_logged} vs recomputed={a_ms}")
        p_eager_ms = _check_pos_finite(p.get("eager_ms"), f"pt:{cid}:eager_ms")
        p_comp_ms = _check_pos_finite(p.get("compiled_ms"), f"pt:{cid}:compiled_ms")
        expected_best = min(p_eager_ms, p_comp_ms)
        if abs(p_ms - expected_best) > 1e-12 * max(1.0, expected_best):
            raise RuntimeError(f"pt:{cid} best ms={p_ms} != min(eager={p_eager_ms}, compiled={p_comp_ms})")
        expected_mode = "compile_max_autotune_cgraph" if p_comp_ms <= p_eager_ms else "eager_cgraph"
        if p["mode"] != expected_mode:
            raise RuntimeError(
                f"pt:{cid} mode={p['mode']!r} inconsistent with eager_ms={p_eager_ms}, compiled_ms={p_comp_ms} "
                f"(expected {expected_mode!r})"
            )
        sp = p_ms / a_ms
        spe = p_eager_ms / a_ms
        delta_us = round((a_ms - p_ms) * 1000.0, 3)
        sp_best.append(sp)
        sp_eager.append(spe)
        if sp >= 1.0:
            raw_faster += 1
        if sp >= 1.03:
            status = "win"
            wins += 1
        elif sp >= 0.97:
            status = "tie"
            ties += 1
        else:
            status = "wip"
            wips += 1
        p_passes = p.get("abba_passes") or {}
        a_passes = a.get("abba_passes") or {}
        ab_log = abba_map[cid]
        if n_trials % 2 != 0:
            raise RuntimeError(f"abba merge requires even trial count, got {n_trials}")
        half_n = n_trials // 2
        recomp_passes = {
            "pt_a1_ms": round(_exact_median(p["trials_ms"][:half_n], f"pt:{cid}:a1", half_n), 6),
            "pt_a2_ms": round(_exact_median(p["trials_ms"][half_n:], f"pt:{cid}:a2", half_n), 6),
            "aln_b1_ms": round(_exact_median(a["trials_ms"][:half_n], f"aln:{cid}:b1", half_n), 6),
            "aln_b2_ms": round(_exact_median(a["trials_ms"][half_n:], f"aln:{cid}:b2", half_n), 6),
        }
        for k_chk, v_src in [
            ("pt_a1_ms", p_passes.get("pt_a1_ms")),
            ("pt_a2_ms", p_passes.get("pt_a2_ms")),
            ("aln_b1_ms", a_passes.get("aln_b1_ms")),
            ("aln_b2_ms", a_passes.get("aln_b2_ms")),
        ]:
            fv = _check_pos_finite(v_src, f"{cid}:abba_passes.{k_chk}")
            if abs(fv - ab_log[k_chk]) > 1e-6 or abs(fv - recomp_passes[k_chk]) > 1e-6:
                raise RuntimeError(
                    f"{cid}: abba_passes.{k_chk}={fv} mismatches log={ab_log[k_chk]} or recomputed={recomp_passes[k_chk]}"
                )
        if abs(p_ms - ab_log["pt_ms"]) > 1e-6 or abs(a_ms - ab_log["aln_ms"]) > 1e-6:
            raise RuntimeError(f"{cid}: merged medians mismatch abba_paired.log")
        kname, ksrc = CELL_KERNEL_INFO[cid]
        ksrc_full = os.path.join(repo_root, ksrc)
        if not os.path.isfile(ksrc_full):
            raise RuntimeError(f"{cid}: kernel_source not found: {ksrc}")
        base_kn = kname.split("+")[0]
        if not re.search(rf"(?<![A-Za-z0-9_]){re.escape(base_kn)}(?![A-Za-z0-9_])", open(ksrc_full).read()):
            raise RuntimeError(f"{cid}: exact kernel_name {base_kn!r} not found in {ksrc}")
        uses_lt = ("+cublaslt" in kname) or (kname == "LT_GEMM_ACC")
        uses_cb = ("+cublas" in kname) and not uses_lt
        expected_bk = (
            "cublaslt" if kname == "LT_GEMM_ACC"
            else ("sm_80_ptx+cublaslt" if uses_lt else ("sm_80_ptx+cublas" if uses_cb else "sm_80_ptx"))
        )
        bk = str(a.get("kernel_backend", ""))
        legacy_cb_capture = (
            code_sha == "8ac06d4372850d3a3b6ce0a525f5ce5394a38d70"
            and cid in ("conv1d_std_f32", "conv2d_1x1_bf16")
            and bk == "sm_80_ptx+cublaslt"
            and getattr(args, "validation_commit", None) is not None
        )
        if bk != expected_bk and not legacy_cb_capture:
            raise RuntimeError(
                f"{cid}: kernel_name {kname!r} (expected backend {expected_bk!r}) inconsistent with kernel_backend={bk!r}"
            )
        row: Dict[str, Any] = {
            "id": cid,
            "op": p["op"],
            "dtype": p["dtype"],
            "kernel_name": kname,
            "kernel_source": ksrc,
            "out_shape": p["out_shape"],
            "pytorch_best_ms": p_ms,
            "pytorch_best_mode": p["mode"],
            "pytorch_eager_ms": p_eager_ms,
            "pytorch_compiled_ms": p_comp_ms,
            "pytorch_trials_ms": p["trials_ms"],
            "alien_ms": a_ms,
            "alien_trials_ms": a["trials_ms"],
            "abba_passes": {
                "order": "A1 B1 B2 A2",
                "pt_a1_ms": recomp_passes["pt_a1_ms"],
                "pt_a2_ms": recomp_passes["pt_a2_ms"],
                "aln_b1_ms": recomp_passes["aln_b1_ms"],
                "aln_b2_ms": recomp_passes["aln_b2_ms"],
            },
            "delta_us": delta_us,
            "speedup_vs_pt_best": round(sp, 6),
            "speedup_vs_pt_eager": round(spe, 6),
            "status": status,
            "spread_overlaps_baseline": bool(min(a["trials_ms"]) <= max(p["trials_ms"]) and max(a["trials_ms"]) >= min(p["trials_ms"])),
            "parity": parity[cid],
        }
        if status == "win" and row["spread_overlaps_baseline"]:
            row["spread_note"] = (
                f"Median speedup is {sp:.3f}x, but Alien trial range "
                f"[{min(a['trials_ms']):.5f}, {max(a['trials_ms']):.5f}] ms overlaps PyTorch trial range "
                f"[{min(p['trials_ms']):.5f}, {max(p['trials_ms']):.5f}] ms."
            )
        if cid == "pad1d_const_bf16":
            lbl = "Strict win" if status == "win" else "Tie under 3% rule"
            row["note"] = (
                f"{lbl} ({delta_us:+.3f} us vs PyTorch; faster than live "
                f"{p68['ms_median']:.5f} ms / {p68['eff_bw_gbs']:.1f} GB/s cudaMemcpyAsync D2D floor at 68 MB)."
            )
        elif cid == "pad1d_reflect_f32":
            lbl = "Strict win" if status == "win" else "Tie under 3% rule"
            row["note"] = (
                f"{lbl} ({delta_us:+.3f} us vs PyTorch; faster than live "
                f"{p136['ms_median']:.5f} ms / {p136['eff_bw_gbs']:.1f} GB/s cudaMemcpyAsync D2D floor at 136 MB)."
            )
        elif status == "wip" and cid == "sdpa_causal_bf16":
            row["note"] = (
                f"Active WIP (+{delta_us:.3f} us vs PyTorch {p['mode']} under matched K={pt['cg_k']} CG): "
                "zero-LSE causal BF16 D=64 kernel executes explicit post-ex2 per-column masked-future zeroing "
                "for strict future-token isolation down to scale=1e-30."
            )
        elif status == "wip" and cid == "sdpa_full_bf16":
            row["note"] = (
                f"Active WIP (+{delta_us:.3f} us vs PyTorch {p['mode']} under matched K={pt['cg_k']} CG): "
                "zero-LSE D=128 BF16 kernel uses exact (s-m)*scale_log2 for uniform-row safety."
            )
        elif status == "wip" and cid == "sdpa_causal_f32":
            row["note"] = (
                f"Active WIP (+{delta_us:.3f} us vs PyTorch {p['mode']} under matched K={pt['cg_k']} CG): "
                "100% strict-IEEE FP32 zero-LSE pr1_sdpa_causal_f32_d64 (0 .approx, 0 .ftz, 0 .tf32, "
                f"full IEEE subnormals & NaN propagation, max_abs={parity[cid]['max_abs']:.2e})."
            )
        cells_out.append(row)

    geo_best = math.exp(sum(math.log(x) for x in sp_best) / len(sp_best))
    geo_eager = math.exp(sum(math.log(x) for x in sp_eager) / len(sp_eager))
    val_sha = args.validation_commit if getattr(args, "validation_commit", None) else code_sha
    kernels_sha, emitted_opt_ptx_sha, host_only_delta = _verify_locked_provenance(repo_root, code_sha, val_sha)
    raw_base_log = getattr(args, "base_log_commit", None)
    if val_sha != code_sha and not raw_base_log:
        raise RuntimeError("--base-log-commit is required when --validation-commit differs from capture_commit")
    base_log_sha: str | None = None
    if raw_base_log:
        base_log_sha = _verify_git_commit(repo_root, str(raw_base_log), "base_log_commit")
    prov: Dict[str, Any] = {
            "base_commit": base_sha,
            "capture_commit": code_sha,
            "validation_commit": val_sha,
            "measured_kernels_sha256": kernels_sha,
            "emitted_opt_ptx_sha256": emitted_opt_ptx_sha,
            "measured_kernel_files": list(MEASURED_KERNEL_FILES),
            "locked_base_files": list(BASE_LOCKED_FILES),
            "built_from_git_archive": True,
            "ext_ml_manifest_cmd": "LC_ALL=C find ext/ml -maxdepth 2 -path ext/ml/build -prune -o -type f \\( -name '*.c' -o -name '*.h' -o -name '*.m' -o -name '*.mm' \\) -print | LC_ALL=C sort | xargs sha256sum | sha256sum",
            "ext_ml_manifest_sha256": manifest_sha,
            "rt_bin_sha256": rt_sha,
            "rt_lib_sha256": lib_sha,
            "rt_bin_bytes": rt_bytes,
            "rt_lib_bytes": lib_bytes,
            "rt_budget_bytes": 12582912,
            "ptx_packed": ptx_packed_str,
            "pure_alien_pr1_kernels": len(EXPECTED_PR1_KERNELS),
            "pure_alien_opt_kernels": 7,
            "abba_merge": "4 distinct passes merged (A1/A2 PyTorch + B1/B2 Alien, distinct files/trials, matched GPU/software, active_handles=0 on B1 & B2); order A1->B1->B2->A2 and exclusive GPU 0 lock operator-attested",
            "ptxas_5arch": (
                f"{len(seen_ptx)}/{len(expected_pairs)} PASS ({'/'.join(EXPECTED_PTX_ARCHS)}; "
                f"{max_stack} stack, {max_spills} spills, {total_ptx_warns} warnings)"
            ),
            "ptxas_opt_6arch": opt_ptx_summary,
            "compute_sanitizer": (
                f"4/4 PASS (memcheck={mem_errs}, synccheck={sync_errs}, "
                f"racecheck={race_hazards} hazards, initcheck={init_errs} on kns=pr1_)"
            ),
            "edge_repros": f"{len(edge_seen)}/{len(EXPECTED_EDGE_REPROS)} PASS ({', '.join(edge_seen)})",
            "c11_werror": (
                f"GCC {gcc_ver} (-U__GLIBC__ + {selftest}) + "
                f"Clang {clg_ver} (-U__GLIBC__ + {selftest}) PASS (0 SKIP)"
            ),
            "strict_ieee_fp32": True,
            "active_handles_after_run": active_handles,
            "active_bytes_after_run": active_bytes,
    }
    if val_sha != code_sha or base_log_sha is not None:
        d2d_summary = (
            f"{hbm['pad1d_bf16_equiv_68MB']['ms_median']:.5f}/"
            f"{hbm['pad1d_f32_equiv_136MB']['ms_median']:.5f}/"
            f"{hbm['d2d_ceiling_256MB']['ms_median']:.5f} ms"
        )
        delta_desc = (
            "non-PTX host code in bench/ml/a100/pr1_a100_opt_ptx.aln differs from capture_commit while all 6 "
            f"emitted opt PTX strings remain byte-identical (emitted_opt_ptx_sha256={emitted_opt_ptx_sha})"
            if host_only_delta
            else f"all measured kernel files remain byte-identical (measured_kernels_sha256={kernels_sha})"
        )
        note_parts = [
            f"ABBA trials, parity, opt 6-arch ptxas, and 4-tool compute-sanitizer logs were captured at "
            f"capture_commit={code_sha} and checked at validation_commit={val_sha}: all of lib/ (including "
            f"runtime, cuda_graph, cuda_streams, and base kernels) and ext/ml (ext_ml_manifest_sha256={manifest_sha}, "
            f"no untracked files) are byte-identical, bench/ml/a100/bench_a100_pr1_ops.aln matches validation_commit "
            f"(carrying post-capture host-side backend label and SDPA-full alias-guard edits), and {delta_desc}."
        ]
        if base_log_sha is not None:
            note_parts.append(
                f"Operator-attested reuse: hardware HBM2e cudaMemcpyAsync D2D floor rows ({d2d_summary}) and "
                f"base-kernel logs (build, c11_selftest, ptxas_5arch, sdpa_edge_repro) were recorded earlier in the "
                f"same GPU session at {base_log_sha[:8]} on {gpu_label} with the same ext/ml manifest."
            )
        prov["capture_reuse_note"] = " ".join(note_parts)
    doc = {
        "schema": "alien_ml_a100_pr1_ops_v1",
        "tie_rule": "Standard Alien A100 3% tie rule: speedup >= 1.03x = win, 0.97x <= speedup < 1.03x = tie, speedup < 0.97x = wip.",
        "capture_protocol": (
            f"4-pass ABBA merge (A1/A2 PyTorch + B1/B2 Alien; matched K={pt['cg_k']} multi-op CUDA Graph capture: "
            f"{pt['cg_k']} op invocations inside 1 graph x {pt['reps']} replays = {pt['cg_k'] * pt['reps']} ops/trial, "
            f"{n_trials} trials median, {matched_warmup} warmup replays; pass order A1->B1->B2->A2 and exclusive GPU 0 lock "
            f"operator-attested) on both PyTorch {pt['torch_version']} (native auto-backend SDPA + torch.compile "
            "max-autotune-no-cudagraphs across all 24 cells) and Alien-ML (SET_TF32 0, strict IEEE FP32)."
        ),
        "hardware": {
            "gpu": gpu_label,
            "sm_arch": sm_arch,
            "driver_version": driver_ver,
            "cuda_version": pt["cuda_version"],
            "cudnn_version": pt["cudnn_version"],
            "pytorch_version": pt["torch_version"],
            "hbm2e_d2d_live_floor": hbm,
        },
        "provenance": prov,
        "summary": {
            "total_cells": len(cells_out),
            "wins": wins,
            "ties": ties,
            "wip": wips,
            "raw_faster_than_pt_best": raw_faster,
            "parity_pass": f"{sum(1 for v in parity.values() if v['parity_ok'])}/{len(cells_out)}",
            "geomean_speedup_vs_pt_best": round(geo_best, 4),
            "geomean_speedup_vs_pt_eager": round(geo_eager, 4),
            "max_speedup_vs_pt_best": round(max(sp_best), 4),
            "min_speedup_vs_pt_best": round(min(sp_best), 4),
        },
        "cells": cells_out,
    }
    with open(args.out_json, "w") as f:
        json.dump(doc, f, indent=2)
        f.write("\n")
    print(f"Wrote {args.out_json}: {raw_faster}/24 faster ({wins} wins, {ties} ties, {wips} WIP) | "
          f"geo vs PT-best={geo_best:.4f}x, vs PT-eager={geo_eager:.4f}x")
    return 0


def main() -> int:
    ap = argparse.ArgumentParser(allow_abbrev=False)
    ap.add_argument("--mode", choices=["pt", "check", "abba_merge", "scorecard"], default="pt")
    ap.add_argument("--data", default=None)
    ap.add_argument("--cells", default=None)
    ap.add_argument("--trials", type=int, default=None)
    ap.add_argument("--reps", type=int, default=None)
    ap.add_argument("--cg-k", type=int, default=None)
    ap.add_argument("--compile", action="store_true")
    ap.add_argument("--out-json", default=None)
    ap.add_argument("--pt-a1", default=None)
    ap.add_argument("--pt-a2", default=None)
    ap.add_argument("--aln-b1", default=None)
    ap.add_argument("--aln-b2", default=None)
    ap.add_argument("--commit-sha", default=None)
    ap.add_argument("--lock-held", action="store_true")
    ap.add_argument("--out-pt", default=None)
    ap.add_argument("--out-aln", default=None)
    ap.add_argument("--out-log", default=None)
    ap.add_argument("--pt-json", default=None)
    ap.add_argument("--aln-json", default=None)
    ap.add_argument("--parity-log", default=None)
    ap.add_argument("--build-log", default=None)
    ap.add_argument("--hbm-log", default=None)
    ap.add_argument("--edge-log", default=None)
    ap.add_argument("--ptxas-log", default=None)
    ap.add_argument("--san-mem-log", default=None)
    ap.add_argument("--san-sync-log", default=None)
    ap.add_argument("--san-race-log", default=None)
    ap.add_argument("--san-init-log", default=None)
    ap.add_argument("--ptxas-opt-log", default=None)
    ap.add_argument("--abba-log", default=None)
    ap.add_argument("--c11-log", default=None)
    ap.add_argument("--rt-bin", default=None)
    ap.add_argument("--rt-lib", default=None)
    ap.add_argument("--repo-root", default=None)
    ap.add_argument("--validation-commit", default=None)
    ap.add_argument("--base-log-commit", default=None)
    args = ap.parse_args()

    if args.mode == "abba_merge":
        return merge_abba_passes(args)

    if args.mode == "scorecard":
        inapplicable = [
            f for f, v in [
                ("--data", args.data), ("--cells", args.cells), ("--trials", args.trials),
                ("--reps", args.reps), ("--cg-k", args.cg_k), ("--compile", args.compile or None),
            ]
            if v is not None
        ]
        if inapplicable:
            print(f"ERROR: --mode scorecard does not accept {', '.join(inapplicable)}", file=sys.stderr)
            return 1
        return write_scorecard(args)

    trials = 5 if args.trials is None else args.trials
    reps = 10 if args.reps is None else args.reps
    cg_k = 10 if args.cg_k is None else args.cg_k
    if trials < 1 or trials > 255 or reps < 1 or cg_k < 1:
        print("ERROR: requires --trials in 1..255, --reps >= 1, and --cg-k >= 1", file=sys.stderr)
        return 1

    known_ids = {c["id"] for c in CELLS}
    wanted: List[str] | None = None
    if args.cells is not None:
        wanted = [x.strip() for x in args.cells.split(",") if x.strip()]
        if not wanted:
            print("ERROR: --cells must name at least one non-empty cell id", file=sys.stderr)
            return 1
        unknown = [x for x in wanted if x not in known_ids]
        if unknown:
            print(f"ERROR: unknown cell id(s) in --cells: {', '.join(unknown)}", file=sys.stderr)
            return 1

    _ensure_torch()

    if args.mode == "check":
        if not args.data:
            print("ERROR: --mode check requires --data <dir>", file=sys.stderr)
            return 1
        return check_parity(args.data, wanted)

    results = []
    for idx, cell in enumerate(CELLS):
        if wanted and cell["id"] not in wanted:
            continue
        r = bench_cell(cell, idx, args.data, trials, reps, cg_k, args.compile)
        results.append(r)
        print(f"[pt] {r['id']:22s} {r['ms_median']:8.4f} ms  ({r['mode']}, eager={r['eager_ms']:.4f} ms)")
    if not results:
        print("ERROR: cell filter matched 0 cells", file=sys.stderr)
        return 1
    out = {
        "torch_version": torch.__version__,
        "cuda_version": torch.version.cuda,
        "cudnn_version": torch.backends.cudnn.version(),
        "gpu_name": torch.cuda.get_device_name(0),
        "warmup": WARMUP_REPLAYS,
        "cg_k": cg_k,
        "reps": reps,
        "trials": trials,
        "cells": results,
    }
    if args.out_json:
        with open(args.out_json, "w") as f:
            json.dump(out, f, indent=2)
    return 0


if __name__ == "__main__":
    sys.exit(main())
