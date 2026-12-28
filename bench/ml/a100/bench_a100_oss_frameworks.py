#!/usr/bin/env python3
"""A100-80GB open-source GPU framework baselines vs Alien-ML (OSS-GPU-BENCH).

Matched Llama-3 1B / 3B / 8B inference on one NVIDIA A100-SXM4-80GB against three upstream
open-source GPU stacks, each on its strongest native path:

  * JAX + XLA (jax[cuda12]): jax.jit of the whole prefill forward and the whole decode step
    (unrolled layers, donated KV caches updated in place, cuDNN or XLA attention, whichever is
    faster per cell), BF16 and strict IEEE FP32 (jax.default_matmul_precision("highest")).
  * ONNX Runtime (onnxruntime-gpu) CUDAExecutionProvider: ORT_ENABLE_ALL, the com.microsoft LLM
    contrib ops (GroupQueryAttention with fused RoPE and a shared past/present KV buffer,
    SkipSimplifiedLayerNormalization), IO binding of device-resident inputs and outputs, and
    enable_cuda_graph for every timed shape (one gpu_graph_id per shape), TF32 disabled.
  * Upstream llama.cpp (ggml-cuda, sm_80): llama-bench (prefill, B=1 decode at KV depth 512) and
    llama-batched-bench (B=8/32 decode), flash attention on, all layers offloaded, CUDA graphs on.
    16-bit cells take the faster of F16 and BF16 GGUFs; Q8_0 / Q4_0 pair with Alien W8A16 / W4A16.

Modes (all GPU work runs on the single visible device):
  jax-bench | ort-bench | llamacpp-bench   one trial (one process) -> --out-json
  jax-parity | ort-parity | llamacpp-parity
        run the framework on the shared deterministic parity fixture (w_*.f32 written by
        bench_a100_pt_infer.py --mode dump-parity) and compare its logits with Alien-ML's
        (aln_*.f32 written by bench_a100_pt_vs_aln_infer.aln --mode parity): cosine >= 0.9999 for
        FP32, >= 0.999 for BF16 / quantized, finite logits, top-1 agreement up to genuine near-ties.
  merge   aggregate 3 Alien-ML runs + 3 trials per framework + parity into the scorecard JSON.

Timing: every framework cell takes `reps` windows of `iters` back-to-back steps after warmup, one
device synchronization per window (the same back-to-back protocol as Alien-ML's CUDA-event pair
around N graph replays); a trial reports the median window. llama.cpp cells use the tools' own
per-test timings. Scorecard medians, p95, min and max are over the 3 independent trials.
"""

from __future__ import annotations

import argparse
import datetime
import gc
import hashlib
import json
import math
import os
import re
import shutil
import statistics
import subprocess
import sys
import time
from dataclasses import dataclass
from typing import Any, Callable, Dict, List, Optional, Tuple

import numpy as np

A100_HBM_PEAK_GBS = 2039.0
A100_TC_BF16_PEAK_TFLOPS = 312.0
A100_FP32_PEAK_TFLOPS = 19.5
GPU_NAME = "NVIDIA A100-SXM4-80GB"
TIE_PCT = 3.0
FRAMEWORKS = ("jax", "onnxruntime", "llamacpp", "vllm")
PREC_ALL = ("bf16", "f32", "w8a16", "w4a16")


@dataclass(frozen=True)
class LlamaCfg:
    name: str
    d: int
    n_layers: int
    n_heads: int
    n_kv_heads: int
    ffn: int
    vocab: int
    tied: bool
    theta: float = 500000.0
    eps: float = 1e-5

    @property
    def dh(self) -> int:
        return self.d // self.n_heads

    @property
    def q_dim(self) -> int:
        return self.n_heads * self.dh

    @property
    def kv_dim(self) -> int:
        return self.n_kv_heads * self.dh

    @property
    def qkv_dim(self) -> int:
        return self.q_dim + 2 * self.kv_dim


MODELS: Dict[str, LlamaCfg] = {
    "llama3_1b": LlamaCfg("llama3_1b", 2048, 16, 32, 8, 8192, 128256, True),
    "llama3_3b": LlamaCfg("llama3_3b", 3072, 28, 24, 8, 8192, 128256, True),
    "llama3_8b": LlamaCfg("llama3_8b", 4096, 32, 32, 8, 14336, 128256, False),
}

PARITY_MODELS: Dict[str, LlamaCfg] = {
    "parity_1b_dh64": LlamaCfg("parity_1b_dh64", 2048, 2, 32, 8, 8192, 2048, False),
    "parity_3b_dh128": LlamaCfg("parity_3b_dh128", 3072, 2, 24, 8, 8192, 2048, False),
    "parity_8b_dh128": LlamaCfg("parity_8b_dh128", 4096, 2, 32, 8, 14336, 2048, False),
}

# (case, modes Alien-ML dumps, includes S=128 prefill + B=8 decode)
PARITY_SUITE: List[Tuple[str, List[str], bool]] = [
    ("parity_1b_dh64", ["f32", "bf16", "w8a16", "w4a16"], True),
    ("parity_3b_dh128", ["f32", "bf16"], False),
    ("parity_8b_dh128", ["bf16"], False),
]

PARITY_PLEN = 16
PARITY_NDEC = 8
PARITY_MAXSEQ = 160


# ---------------------------------------------------------------------------
# Shared helpers: workload accounting, timing, statistics, environment
# ---------------------------------------------------------------------------

def prefill_flops(cfg: LlamaCfg, s: int) -> float:
    """Prefill FLOPs (B=1, causal attention, lm_head on the last token), as in the Alien-ML bench."""
    lin = 2.0 * s * cfg.d * (cfg.qkv_dim + cfg.d + 3 * cfg.ffn)
    attn = 2.0 * s * s * cfg.n_heads * cfg.dh
    return cfg.n_layers * (lin + attn) + 2.0 * cfg.d * cfg.vocab


def decode_flops(cfg: LlamaCfg, b: int, ctx: int) -> float:
    """Decode-step FLOPs for b rows attending ctx+1 keys."""
    lin = 2.0 * cfg.d * (cfg.qkv_dim + cfg.d + 3 * cfg.ffn)
    attn = 4.0 * cfg.n_heads * cfg.dh * (ctx + 1)
    return b * (cfg.n_layers * (lin + attn) + 2.0 * cfg.d * cfg.vocab)


def decode_bytes(cfg: LlamaCfg, prec: str, b: int, ctx: int) -> float:
    """Algorithmic HBM bytes per decode step (weights + KV), as in the Alien-ML bench."""
    wb = {"f32": 4.0, "bf16": 2.0, "w8a16": 1.0, "w4a16": 0.53125}[prec]
    ab = 4.0 if prec == "f32" else 2.0
    lin = cfg.n_layers * cfg.d * (cfg.qkv_dim + cfg.d + 3 * cfg.ffn)
    norms = (2 * cfg.n_layers + 1) * cfg.d
    kv = b * cfg.n_layers * 2.0 * cfg.n_kv_heads * (ctx + 1) * cfg.dh * ab
    return lin * wb + (norms + cfg.vocab * cfg.d) * ab + kv


def time_windows(step: Callable[[], None], sync: Callable[[], None],
                 warmup: int, iters: int, reps: int) -> List[float]:
    """Runs warmup steps, then reps windows of iters back-to-back steps; returns ms per step."""
    for _ in range(warmup):
        step()
    sync()
    out: List[float] = []
    for _ in range(reps):
        t0 = time.perf_counter()
        for _ in range(iters):
            step()
        sync()
        out.append((time.perf_counter() - t0) * 1000.0 / iters)
    return out


def percentile(vals: List[float], q: float) -> float:
    """Linear-interpolated percentile (numpy 'linear' method) of a non-empty list."""
    return float(np.percentile(np.asarray(vals, dtype=np.float64), q))


def agg(vals: List[float]) -> Dict[str, Any]:
    """Median / p95 / min / max summary of independent trial values (ms)."""
    return {
        "median_ms": round(float(statistics.median(vals)), 4),
        "p95_ms": round(percentile(vals, 95.0), 4),
        "min_ms": round(float(min(vals)), 4),
        "max_ms": round(float(max(vals)), 4),
        "trials_ms": [round(float(v), 4) for v in vals],
    }


def cell_record(ms_reps: List[float], extra: Optional[Dict[str, Any]] = None) -> Dict[str, Any]:
    """One trial's cell: the median window plus all windows."""
    rec = {"ms": round(float(statistics.median(ms_reps)), 4), "windows_ms": [round(v, 4) for v in ms_reps],
           "config": os.environ.get("OSS_BENCH_CONFIG", "default")}
    if extra:
        rec.update(extra)
    return rec


def prefill_cos_sin(max_seq: int, dh: int, theta: float) -> Tuple[np.ndarray, np.ndarray]:
    """NeoX RoPE tables [max_seq, dh/2] in float32 (same formula as the PyTorch / Alien-ML benches)."""
    half = dh // 2
    idx = np.arange(half, dtype=np.float32)
    inv = np.exp(-math.log(theta) * idx / np.float32(half)).astype(np.float32)
    ang = np.outer(np.arange(max_seq, dtype=np.float32), inv).astype(np.float32)
    return np.cos(ang).astype(np.float32), np.sin(ang).astype(np.float32)


def run_cmd(argv: List[str], timeout: int = 3600, env: Optional[Dict[str, str]] = None) -> str:
    """Runs a command, failing hard on a non-zero exit; returns stdout."""
    p = subprocess.run(argv, capture_output=True, text=True, timeout=timeout, env=env)
    if p.returncode != 0:
        raise RuntimeError(f"command failed ({p.returncode}): {' '.join(argv)}\n{p.stderr[-4000:]}")
    return p.stdout


def driver_version() -> str:
    """NVIDIA driver version from nvidia-smi, or 'unknown'."""
    try:
        out = run_cmd(["nvidia-smi", "--query-gpu=driver_version", "--format=csv,noheader"], timeout=60)
        return out.strip().splitlines()[0].strip()
    except Exception:
        return "unknown"


def write_json(path: str, obj: Any) -> None:
    """Writes pretty JSON atomically."""
    tmp = path + ".tmp"
    with open(tmp, "w") as f:
        json.dump(obj, f, indent=1, sort_keys=False)
        f.write("\n")
    os.replace(tmp, path)


def tiled_random(n: int, seed: int) -> np.ndarray:
    """Cheap deterministic N(0, 0.02^2)-like float32 data: a random base block tiled to n values.

    Benchmark kernels are data-independent, so synthetic perf weights only need finite, varied values.
    The base length is prime so rows of any width see different data."""
    rng = np.random.default_rng(seed)
    base = (rng.standard_normal(1048573).astype(np.float32) * np.float32(0.02))
    reps = -(-n // base.size)
    return np.tile(base, reps)[:n]


# ---------------------------------------------------------------------------
# Parity fixture IO (shared deterministic weights) and exact Alien-ML quantization
# ---------------------------------------------------------------------------

def read_fixture_tensor(cdir: str, name: str, shape: Tuple[int, ...]) -> np.ndarray:
    """Reads the chunked float32 tensor w_<name>.c<i>.f32 written by the PyTorch parity dump."""
    parts = []
    i = 0
    while os.path.exists(os.path.join(cdir, f"w_{name}.c{i}.f32")):
        parts.append(np.fromfile(os.path.join(cdir, f"w_{name}.c{i}.f32"), dtype=np.float32))
        i += 1
    if not parts:
        raise FileNotFoundError(f"missing fixture tensor {name} in {cdir}")
    arr = np.concatenate(parts)
    if arr.size != int(np.prod(shape)):
        raise ValueError(f"fixture tensor {name}: {arr.size} elements, expected {shape}")
    return arr.reshape(shape)


def load_fixture(cfg: LlamaCfg, cdir: str) -> Dict[str, np.ndarray]:
    """Loads all parity weights ([N, K] row-major linears, float32) plus the RoPE tables."""
    ws: Dict[str, np.ndarray] = {
        "tok_emb": read_fixture_tensor(cdir, "tok_emb", (cfg.vocab, cfg.d)),
        "norm_w": read_fixture_tensor(cdir, "norm_w", (cfg.d,)),
        "lm_head": read_fixture_tensor(cdir, "lm_head", (cfg.vocab, cfg.d)),
        "rope_cos": read_fixture_tensor(cdir, "rope_cos", (PARITY_MAXSEQ, cfg.dh // 2)),
        "rope_sin": read_fixture_tensor(cdir, "rope_sin", (PARITY_MAXSEQ, cfg.dh // 2)),
    }
    for l in range(cfg.n_layers):
        p = f"l{l}."
        ws[p + "attn_norm"] = read_fixture_tensor(cdir, p + "attn_norm", (cfg.d,))
        ws[p + "wqkv"] = read_fixture_tensor(cdir, p + "wqkv", (cfg.qkv_dim, cfg.d))
        ws[p + "wo"] = read_fixture_tensor(cdir, p + "wo", (cfg.d, cfg.d))
        ws[p + "mlp_norm"] = read_fixture_tensor(cdir, p + "mlp_norm", (cfg.d,))
        ws[p + "wgu"] = read_fixture_tensor(cdir, p + "wgu", (2 * cfg.ffn, cfg.d))
        ws[p + "wdown"] = read_fixture_tensor(cdir, p + "wdown", (cfg.d, cfg.ffn))
    return ws


def to_bf16_f32(x: np.ndarray) -> np.ndarray:
    """Rounds float32 to bfloat16 (round-to-nearest-even) and widens back to float32."""
    import ml_dtypes
    return x.astype(ml_dtypes.bfloat16).astype(np.float32)


def alien_quant_codes(w: np.ndarray, mode: str) -> Tuple[np.ndarray, np.ndarray]:
    """Alien-ML / PyTorch-reference quantization of BF16-rounded weights [N, K].

    w8a16: per-row scale = absmax/127, codes in [-127, 127].
    w4a16: per-128-group scale = absmax/7, codes q in [1, 15] (value (q-8)*scale).
    Returns (codes int, scales float32 [N, groups])."""
    wb = to_bf16_f32(w)
    if mode == "w8a16":
        scale = np.maximum(np.abs(wb).max(axis=1, keepdims=True), np.float32(1e-8)) / np.float32(127.0)
        q = np.clip(np.round(wb / scale), -127, 127).astype(np.int8)
        return q, scale.astype(np.float32)
    n, k = wb.shape
    g = wb.reshape(n, k // 128, 128)
    scale = np.maximum(np.abs(g).max(axis=-1, keepdims=True), np.float32(1e-8)) / np.float32(7.0)
    q = np.clip(np.round(g / scale) + 8.0, 1.0, 15.0).astype(np.uint8).reshape(n, k)
    return q, scale.reshape(n, k // 128).astype(np.float32)


def parity_prompts() -> Dict[str, Any]:
    """Deterministic parity token streams shared with the PyTorch and Alien-ML parity suites."""
    p16 = [1 + ((i * 13 + 7) % 1024) for i in range(PARITY_PLEN)]
    p128 = [1 + ((i * 13 + 7) % 1024) for i in range(128)]
    dec = [1 + (((PARITY_PLEN + j) * 13 + 7) % 1024) for j in range(PARITY_NDEC)]
    b8 = [[1 + (((b * 41 + i) * 13 + 7) % 1024) for i in range(PARITY_PLEN)] for b in range(8)]
    b8_dec = [1 + (((PARITY_PLEN + b * 29 + 5) * 17 + 3) % 1024) for b in range(8)]
    return {"p16": p16, "p128": p128, "dec": dec, "b8": b8, "b8_dec": b8_dec}


def read_logits(path: str, rows: int, vocab: int) -> Optional[np.ndarray]:
    """Reads a float32 logits dump [rows, vocab], or None when missing / truncated."""
    if not os.path.exists(path) or os.path.getsize(path) != rows * vocab * 4:
        return None
    return np.fromfile(path, dtype=np.float32).reshape(rows, vocab)


def log_softmax_centered(x: np.ndarray) -> np.ndarray:
    """Row-wise log-softmax minus its row mean (a logits row and a full log-prob row map to the same vector)."""
    x = x.astype(np.float64)
    m = x.max(axis=-1, keepdims=True)
    ls = x - m - np.log(np.exp(x - m).sum(axis=-1, keepdims=True))
    return ls - ls.mean(axis=-1, keepdims=True)


def compare_rows(ref: np.ndarray, got: np.ndarray, centered: bool = False) -> Dict[str, Any]:
    """Per-row cosine / max-abs / top-1 agreement (a top-1 miss counts only outside near-ties). centered compares
    mean-centered log-softmax rows, for engines that expose full-vocabulary log-probs instead of logits."""
    ref64 = log_softmax_centered(ref) if centered else ref.astype(np.float64)
    got64 = got.astype(np.float64)
    if centered:
        got64 = got64 - got64.mean(axis=-1, keepdims=True)
    finite = bool(np.isfinite(got64).all())
    cos = []
    top1 = 0
    non_tie_ok = True
    for r, g in zip(ref64, got64):
        den = float(np.linalg.norm(r) * np.linalg.norm(g))
        cos.append(float(np.dot(r, g) / den) if den > 0.0 else 0.0)
        if int(np.argmax(r)) == int(np.argmax(g)):
            top1 += 1
        else:
            srt = np.sort(r)
            margin = float(srt[-1] - srt[-2])
            if margin > 2.0 * float(np.max(np.abs(r - g))):
                non_tie_ok = False
    return {
        "min_cosine": round(min(cos), 7) if finite else 0.0,
        "max_abs": round(float(np.max(np.abs(ref64 - got64))), 6) if finite else 1e30,
        "top1": f"{top1}/{len(cos)}",
        "non_tie_top1_ok": non_tie_ok,
        "finite": finite,
    }


def parity_gate(mode: str) -> float:
    """Cosine threshold vs Alien-ML for one precision."""
    return 0.9999 if mode == "f32" else 0.999


def check_case_outputs(cdir: str, cfg: LlamaCfg, mode: str, outs: Dict[str, np.ndarray],
                       has_ext: bool, centered: bool = False) -> Dict[str, Any]:
    """Compares one framework's parity outputs with Alien-ML's dumps (and PyTorch's, informational)."""
    v = cfg.vocab
    aln = {
        "prefill16": read_logits(os.path.join(cdir, f"aln_prefill_{mode}.f32"), 1, v),
        "decode8": read_logits(os.path.join(cdir, f"aln_decode_{mode}.f32"), PARITY_NDEC, v),
    }
    pt = {
        "prefill16": read_logits(os.path.join(cdir, f"pt_prefill_{mode}.f32"), 1, v),
        "decode8": read_logits(os.path.join(cdir, f"pt_decode_{mode}.f32"), PARITY_NDEC, v),
    }
    if has_ext:
        aln["prefill128"] = read_logits(os.path.join(cdir, f"aln_prefill128_{mode}.f32"), 1, v)
        aln["b8_decode"] = read_logits(os.path.join(cdir, f"aln_b8_{mode}.f32"), 8, v)
        pt["prefill128"] = read_logits(os.path.join(cdir, f"pt_prefill128_{mode}.f32"), 1, v)
        pt["b8_decode"] = read_logits(os.path.join(cdir, f"pt_b8_{mode}.f32"), 8, v)
    gate = parity_gate(mode)
    rec: Dict[str, Any] = {"cosine_gate": gate, "parts": {},
                           "metric": "centered log-softmax cosine" if centered else "logits cosine"}
    ok = True
    for part, ref in aln.items():
        got = outs.get(part)
        if got is None:
            continue
        if ref is None:
            rec["parts"][part] = {"error": "missing Alien-ML dump"}
            ok = False
            continue
        cmp_aln = compare_rows(ref, got.reshape(ref.shape), centered)
        part_ok = cmp_aln["finite"] and cmp_aln["min_cosine"] >= gate and cmp_aln["non_tie_top1_ok"]
        entry = {"vs_alien": cmp_aln, "ok": part_ok}
        if pt.get(part) is not None:
            entry["vs_pytorch_ref"] = compare_rows(pt[part], got.reshape(ref.shape), centered)
        rec["parts"][part] = entry
        ok = ok and part_ok
    rec["ok"] = ok and bool(rec["parts"])
    return rec


# ---------------------------------------------------------------------------
# JAX / XLA
# ---------------------------------------------------------------------------

def jax_mods():
    """Imports JAX lazily (only JAX modes need it)."""
    import jax
    import jax.numpy as jnp
    from jax import lax
    return jax, jnp, lax


def jax_dtype(prec: str):
    """JAX dtype for a precision."""
    _, jnp, _ = jax_mods()
    return jnp.float32 if prec == "f32" else jnp.bfloat16


def jax_random_params(cfg: LlamaCfg, prec: str, seed: int) -> Dict[str, Any]:
    """Device-resident synthetic weights, linears stored [K, N] for x @ W."""
    jax, jnp, _ = jax_mods()
    dt = jax_dtype(prec)
    key = jax.random.PRNGKey(seed)
    state = {"key": key}

    def rnd(shape, std=0.02, base=0.0):
        state["key"], sub = jax.random.split(state["key"])
        return (base + jax.random.normal(sub, shape, jnp.float32) * std).astype(dt)

    emb = rnd((cfg.vocab, cfg.d))
    layers = []
    for _ in range(cfg.n_layers):
        layers.append({
            "an": rnd((cfg.d,), 0.05, 1.0), "wqkv": rnd((cfg.d, cfg.qkv_dim)), "wo": rnd((cfg.d, cfg.d)),
            "mn": rnd((cfg.d,), 0.05, 1.0), "wgu": rnd((cfg.d, 2 * cfg.ffn)), "wdown": rnd((cfg.ffn, cfg.d)),
        })
    lm = emb if cfg.tied else rnd((cfg.vocab, cfg.d))
    return {"emb": emb, "layers": layers, "norm": rnd((cfg.d,), 0.05, 1.0), "lm": lm}


def jax_fixture_params(cfg: LlamaCfg, ws: Dict[str, np.ndarray], prec: str) -> Dict[str, Any]:
    """Device weights from the parity fixture (cast like Alien-ML: f32 -> bf16 round-to-nearest-even)."""
    _, jnp, _ = jax_mods()
    dt = jax_dtype(prec)

    def put(x):
        return jnp.asarray(x, dtype=jnp.float32).astype(dt)

    layers = []
    for l in range(cfg.n_layers):
        p = f"l{l}."
        layers.append({
            "an": put(ws[p + "attn_norm"]), "wqkv": put(ws[p + "wqkv"].T), "wo": put(ws[p + "wo"].T),
            "mn": put(ws[p + "mlp_norm"]), "wgu": put(ws[p + "wgu"].T), "wdown": put(ws[p + "wdown"].T),
        })
    return {"emb": put(ws["tok_emb"]), "layers": layers, "norm": put(ws["norm_w"]), "lm": put(ws["lm_head"])}


def jax_rms(x, w, eps):
    """RMSNorm in float32, cast back, then scaled (PyTorch-reference numerics)."""
    _, jnp, lax = jax_mods()
    xf = x.astype(jnp.float32)
    inv = lax.rsqrt(jnp.mean(xf * xf, axis=-1, keepdims=True) + eps)
    return (xf * inv).astype(x.dtype) * w


def jax_rope(x, cos, sin):
    """NeoX split-half RoPE; x [B, S, N, Dh], cos/sin [S, Dh/2] float32."""
    _, jnp, _ = jax_mods()
    half = x.shape[-1] // 2
    xf = x.astype(jnp.float32)
    x0, x1 = xf[..., :half], xf[..., half:]
    c = cos[None, :, None, :]
    s = sin[None, :, None, :]
    return jnp.concatenate([x0 * c - x1 * s, x0 * s + x1 * c], axis=-1).astype(x.dtype)


def jax_layer(cfg: LlamaCfg, lw, x, cos, sin, attn):
    """One Llama-3 block; attn(q, k, v) -> [B, S, H, Dh] owns KV handling. Returns (x, k, v)."""
    jax, jnp, _ = jax_mods()
    b, s, _ = x.shape
    f32 = jnp.float32
    h = jax_rms(x, lw["an"], cfg.eps)
    qkv = h @ lw["wqkv"]
    q = qkv[..., :cfg.q_dim].reshape(b, s, cfg.n_heads, cfg.dh)
    k = qkv[..., cfg.q_dim:cfg.q_dim + cfg.kv_dim].reshape(b, s, cfg.n_kv_heads, cfg.dh)
    v = qkv[..., cfg.q_dim + cfg.kv_dim:].reshape(b, s, cfg.n_kv_heads, cfg.dh)
    q = jax_rope(q, cos, sin)
    k = jax_rope(k, cos, sin)
    o = attn(q, k, v).reshape(b, s, cfg.q_dim).astype(x.dtype)
    x = (x.astype(f32) + (o @ lw["wo"]).astype(f32)).astype(x.dtype)
    h2 = jax_rms(x, lw["mn"], cfg.eps)
    gu = h2 @ lw["wgu"]
    g, u = gu[..., :cfg.ffn], gu[..., cfg.ffn:]
    sw = (jax.nn.silu(g.astype(f32)) * u.astype(f32)).astype(x.dtype)
    x = (x.astype(f32) + (sw @ lw["wdown"]).astype(f32)).astype(x.dtype)
    return x, k, v


def jax_make_prefill(cfg: LlamaCfg, impl: str, s: int):
    """jit-compiled full prefill forward (causal flash attention) returning last-token logits [1, V]."""
    jax, jnp, _ = jax_mods()
    cos_np, sin_np = prefill_cos_sin(s, cfg.dh, cfg.theta)

    def fwd(params, ids):
        cos, sin = jnp.asarray(cos_np), jnp.asarray(sin_np)
        x = params["emb"][ids]

        def attn(q, k, v):
            return jax.nn.dot_product_attention(q, k, v, is_causal=True, implementation=impl)

        for lw in params["layers"]:
            x, _, _ = jax_layer(cfg, lw, x, cos, sin, attn)
        h = jax_rms(x[:, -1, :], params["norm"], cfg.eps)
        return h @ params["lm"].T

    return jax.jit(fwd)


def jax_make_decode(cfg: LlamaCfg, impl: str, smax: int):
    """jit-compiled decode step: writes K/V at pos into donated caches, attends pos+1 keys."""
    jax, jnp, lax = jax_mods()
    cos_np, sin_np = prefill_cos_sin(smax, cfg.dh, cfg.theta)

    def step(params, kcs, vcs, toks, pos):
        cos_t, sin_t = jnp.asarray(cos_np), jnp.asarray(sin_np)
        cos = lax.dynamic_slice_in_dim(cos_t, pos, 1, axis=0)
        sin = lax.dynamic_slice_in_dim(sin_t, pos, 1, axis=0)
        x = params["emb"][toks][:, None, :]
        bsz = toks.shape[0]
        lens = jnp.full((bsz,), pos + 1, dtype=jnp.int32)
        nk, nv = [], []
        for l, lw in enumerate(params["layers"]):
            box = {}

            def attn(q, k, v, l=l, box=box):
                kc = lax.dynamic_update_slice(kcs[l], k.astype(kcs[l].dtype), (0, pos, 0, 0))
                vc = lax.dynamic_update_slice(vcs[l], v.astype(vcs[l].dtype), (0, pos, 0, 0))
                box["k"], box["v"] = kc, vc
                return jax.nn.dot_product_attention(q, kc, vc, key_value_seq_lengths=lens, implementation=impl)

            x, _, _ = jax_layer(cfg, lw, x, cos, sin, attn)
            nk.append(box["k"])
            nv.append(box["v"])
        h = jax_rms(x[:, 0, :], params["norm"], cfg.eps)
        return h @ params["lm"].T, nk, nv

    return jax.jit(step, donate_argnums=(1, 2))


def jax_time_prefill(cfg: LlamaCfg, params, prec: str, s: int, a: argparse.Namespace) -> Dict[str, Any]:
    """Times every applicable attention implementation for one prefill length; keeps the fastest."""
    jax, jnp, _ = jax_mods()
    impls = ["cudnn", "xla"] if prec != "f32" else ["xla"]
    ids = jnp.asarray(np.arange(1, s + 1, dtype=np.int32)[None, :])
    tried: Dict[str, Any] = {}
    for impl in impls:
        try:
            t0 = time.perf_counter()
            fn = jax_make_prefill(cfg, impl, s)
            fn(params, ids).block_until_ready()
            compile_s = time.perf_counter() - t0
            box = {}

            def step():
                box["o"] = fn(params, ids)

            reps = time_windows(step, lambda: box["o"].block_until_ready(), a.warmup, a.iters, a.reps)
            tried[impl] = cell_record(reps, {"first_call_compile_s": round(compile_s, 3)})
        except Exception as e:  # an implementation the backend cannot run for this shape
            tried[impl] = {"error": str(e).splitlines()[0][:200]}
    return pick_best(tried)


def pick_best(tried: Dict[str, Any]) -> Dict[str, Any]:
    """Selects the fastest successful variant; keeps every variant for the record."""
    ok = {k: v for k, v in tried.items() if "ms" in v}
    if not ok:
        return {"error": "no variant ran", "variants": tried}
    best = min(ok, key=lambda k: ok[k]["ms"])
    rec = dict(ok[best])
    rec["variant"] = best
    rec["variants"] = {k: (v["ms"] if "ms" in v else v.get("error")) for k, v in tried.items()}
    return rec


def jax_time_decode(cfg: LlamaCfg, params, prec: str, b: int, a: argparse.Namespace) -> Dict[str, Any]:
    """Times the decode step at KV depth ctx (attending ctx+1 keys) for one batch size."""
    jax, jnp, _ = jax_mods()
    dt = jax_dtype(prec)
    smax = a.ctx_len + 16
    toks = jnp.asarray((np.arange(b, dtype=np.int32) * 7 + 3) % cfg.vocab)
    pos = jnp.asarray(a.ctx_len, dtype=jnp.int32)
    tried: Dict[str, Any] = {}
    for impl in (["cudnn", "xla"] if prec != "f32" else ["xla"]):
        try:
            shape = (b, smax, cfg.n_kv_heads, cfg.dh)
            st = {"k": [jnp.zeros(shape, dt) for _ in range(cfg.n_layers)],
                  "v": [jnp.zeros(shape, dt) for _ in range(cfg.n_layers)]}
            t0 = time.perf_counter()
            fn = jax_make_decode(cfg, impl, smax)
            out, st["k"], st["v"] = fn(params, st["k"], st["v"], toks, pos)
            out.block_until_ready()
            compile_s = time.perf_counter() - t0

            def step():
                st["o"], st["k"], st["v"] = fn(params, st["k"], st["v"], toks, pos)

            reps = time_windows(step, lambda: st["o"].block_until_ready(), a.warmup, a.iters, a.reps)
            tried[impl] = cell_record(reps, {"first_call_compile_s": round(compile_s, 3)})
            del st
        except Exception as e:
            tried[impl] = {"error": str(e).splitlines()[0][:200]}
        gc.collect()
    return pick_best(tried)


def jax_bench(a: argparse.Namespace) -> Dict[str, Any]:
    """One JAX trial over every requested model / precision / cell."""
    jax, jnp, _ = jax_mods()
    jax.config.update("jax_default_matmul_precision", "highest")
    res: Dict[str, Any] = {"framework": "jax", "versions": jax_versions(), "runs": {}}
    for m in a.models.split(","):
        cfg = MODELS[m]
        res["runs"][m] = {}
        for prec in [p for p in a.dtypes.split(",") if p in ("bf16", "f32")]:
            prec_ctx = jax.default_matmul_precision("highest" if prec == "f32" else "default")
            with prec_ctx:
                params = jax_random_params(cfg, prec, a.seed)
                cell: Dict[str, Any] = {"prefill": {}, "decode": {}}
                for s in a.prefill_lens:
                    cell["prefill"][f"s{s}"] = jax_time_prefill(cfg, params, prec, s, a)
                    log(f"[JAX] {m} {prec} prefill S={s}: {cell['prefill'][f's{s}'].get('ms')}")
                for b in a.decode_batches:
                    cell["decode"][f"b{b}"] = jax_time_decode(cfg, params, prec, b, a)
                    log(f"[JAX] {m} {prec} decode B={b}: {cell['decode'][f'b{b}'].get('ms')}")
            res["runs"][m][prec] = cell
            del params
            jax.clear_caches()
            gc.collect()
    return res


def jax_versions() -> Dict[str, str]:
    """JAX / jaxlib / plugin versions."""
    import jax
    import jaxlib
    out = {"jax": jax.__version__, "jaxlib": jaxlib.__version__}
    try:
        import importlib.metadata as md
        out["jax_cuda12_plugin"] = md.version("jax-cuda12-plugin")
        out["cudnn_wheel"] = md.version("nvidia-cudnn-cu12")
        out["cublas_wheel"] = md.version("nvidia-cublas-cu12")
    except Exception:
        pass
    return out


def jax_parity_forward(cfg: LlamaCfg, params, prec: str):
    """jit forward for parity: S new tokens at start into caches [B, Smax, KVH, Dh] (masked attention)."""
    jax, jnp, lax = jax_mods()
    cos_np, sin_np = prefill_cos_sin(PARITY_MAXSEQ, cfg.dh, cfg.theta)

    def fwd(params, ids, kcs, vcs, start):
        bsz, s = ids.shape
        cos = lax.dynamic_slice_in_dim(jnp.asarray(cos_np), start, s, axis=0)
        sin = lax.dynamic_slice_in_dim(jnp.asarray(sin_np), start, s, axis=0)
        qpos = start + jnp.arange(s)[:, None]
        mask = (jnp.arange(PARITY_MAXSEQ)[None, :] <= qpos)[None, None, :, :]
        x = params["emb"][ids]
        nk, nv = [], []
        for l, lw in enumerate(params["layers"]):
            box = {}

            def attn(q, k, v, l=l, box=box):
                kc = lax.dynamic_update_slice(kcs[l], k, (0, start, 0, 0))
                vc = lax.dynamic_update_slice(vcs[l], v, (0, start, 0, 0))
                box["k"], box["v"] = kc, vc
                return jax.nn.dot_product_attention(q, kc, vc, mask=mask, implementation="xla")

            x, _, _ = jax_layer(cfg, lw, x, cos, sin, attn)
            nk.append(box["k"])
            nv.append(box["v"])
        h = jax_rms(x[:, -1, :], params["norm"], cfg.eps)
        return (h @ params["lm"].T).astype(jnp.float32), nk, nv

    return jax.jit(fwd)


def jax_parity_case(cfg: LlamaCfg, ws: Dict[str, np.ndarray], prec: str, has_ext: bool) -> Dict[str, np.ndarray]:
    """Runs prefill16 + 8 teacher-forced decode steps (+ S=128 prefill and B=8 decode) in JAX."""
    jax, jnp, _ = jax_mods()
    pr = parity_prompts()
    with jax.default_matmul_precision("highest" if prec == "f32" else "default"):
        params = jax_fixture_params(cfg, ws, prec)
        fwd = jax_parity_forward(cfg, params, prec)
        dt = jax_dtype(prec)

        def caches(bsz):
            shape = (bsz, PARITY_MAXSEQ, cfg.n_kv_heads, cfg.dh)
            return [jnp.zeros(shape, dt) for _ in range(cfg.n_layers)], [jnp.zeros(shape, dt) for _ in range(cfg.n_layers)]

        kc, vc = caches(1)
        lg, kc, vc = fwd(params, jnp.asarray([pr["p16"]], jnp.int32), kc, vc, 0)
        outs = {"prefill16": np.asarray(lg)}
        rows = []
        for j, tk in enumerate(pr["dec"]):
            lg, kc, vc = fwd(params, jnp.asarray([[tk]], jnp.int32), kc, vc, PARITY_PLEN + j)
            rows.append(np.asarray(lg)[0])
        outs["decode8"] = np.stack(rows)
        if has_ext:
            kc, vc = caches(1)
            lg, _, _ = fwd(params, jnp.asarray([pr["p128"]], jnp.int32), kc, vc, 0)
            outs["prefill128"] = np.asarray(lg)
            kc, vc = caches(8)
            _, kc, vc = fwd(params, jnp.asarray(pr["b8"], jnp.int32), kc, vc, 0)
            lg, _, _ = fwd(params, jnp.asarray([[t] for t in pr["b8_dec"]], jnp.int32), kc, vc, PARITY_PLEN)
            outs["b8_decode"] = np.asarray(lg)
    return outs


# ---------------------------------------------------------------------------
# ONNX Runtime (CUDAExecutionProvider)
# ---------------------------------------------------------------------------

class OnnxBuilder:
    """Minimal ONNX graph builder streaming initializers into one external-data file."""

    def __init__(self, ext_dir: str, ext_name: str, write_data: bool = True):
        import onnx
        self.onnx = onnx
        self.nodes: List[Any] = []
        self.inits: List[Any] = []
        self.inputs: List[Any] = []
        self.outputs: List[Any] = []
        self.ext_name = ext_name
        self.ext_path = os.path.join(ext_dir, ext_name)
        self.fh = open(self.ext_path, "wb") if write_data else None
        self.offset = 0
        self.counter = 0
        self.index: Dict[str, Tuple[int, int, Tuple[int, ...], int]] = {}

    def name(self, base: str) -> str:
        """Returns a fresh value name."""
        self.counter += 1
        return f"{base}_{self.counter}"

    def node(self, op: str, ins: List[str], n_out: int = 1, domain: str = "", outs: Optional[List[str]] = None,
             **attrs: Any) -> List[str]:
        """Appends a node; returns its output names."""
        outs = outs or [self.name(op.lower()) for _ in range(n_out)]
        self.nodes.append(self.onnx.helper.make_node(op, ins, outs, domain=domain or None, **attrs))
        return outs

    def init(self, name: str, arr: np.ndarray, onnx_type: int) -> str:
        """Adds an external-data initializer (4 KiB aligned) holding arr's raw bytes."""
        if self.fh is not None:
            pad = (-self.offset) % 4096
            if pad:
                self.fh.write(b"\0" * pad)
                self.offset += pad
            raw = np.ascontiguousarray(arr).tobytes()
            self.fh.write(raw)
            self.index[name] = (self.offset, len(raw), tuple(arr.shape), onnx_type)
            self.offset += len(raw)
        t = self.onnx.TensorProto()
        t.name = name
        t.data_type = onnx_type
        t.dims.extend(list(arr.shape))
        off, ln, _, _ = self.index[name]
        t.data_location = self.onnx.TensorProto.EXTERNAL
        for k, v in (("location", self.ext_name), ("offset", str(off)), ("length", str(ln))):
            e = t.external_data.add()
            e.key, e.value = k, v
        self.inits.append(t)
        return name

    def const(self, arr: np.ndarray) -> str:
        """Adds a small inline constant initializer."""
        nm = self.name("const")
        self.inits.append(self.onnx.numpy_helper.from_array(arr, nm))
        return nm

    def save(self, path: str, inputs: List[Any], outputs: List[Any]) -> None:
        """Writes the model proto (opset 21 + com.microsoft) next to the external data file."""
        oh = self.onnx.helper
        g = oh.make_graph(self.nodes, "llama3", inputs, outputs, self.inits)
        model = oh.make_model(g, opset_imports=[oh.make_opsetid("", 21), oh.make_opsetid("com.microsoft", 1)])
        model.ir_version = 10
        with open(path, "wb") as f:
            f.write(model.SerializeToString())

    def close(self) -> None:
        """Flushes the external data file."""
        if self.fh is not None:
            self.fh.close()
            self.fh = None


def ort_np_dtype(prec: str):
    """(numpy dtype, ONNX element type) for an ORT precision."""
    import ml_dtypes
    if prec == "f32":
        return np.float32, 1
    if prec == "f16":
        return np.float16, 10
    return ml_dtypes.bfloat16, 16


class OrtWeights:
    """Weight source for the ORT graph builder: random tiled perf data or the parity fixture."""

    def __init__(self, cfg: LlamaCfg, prec: str, fixture: Optional[Dict[str, np.ndarray]], seed: int):
        self.cfg, self.prec, self.fx, self.seed = cfg, prec, fixture, seed
        self.npdt, self.otype = ort_np_dtype(prec)
        self.k = 0

    def mat_kn(self, fx_name: str, n: int, k: int) -> np.ndarray:
        """A linear weight in ONNX MatMul layout [K, N]."""
        self.k += 1
        if self.fx is not None:
            return self.fx[fx_name].T.astype(np.float32).astype(self.npdt)
        return tiled_random(n * k, self.seed + self.k).reshape(k, n).astype(self.npdt)

    def vec(self, fx_name: str, n: int) -> np.ndarray:
        """A norm weight [n]."""
        self.k += 1
        if self.fx is not None:
            return self.fx[fx_name].astype(np.float32).astype(self.npdt)
        return (1.0 + tiled_random(n, self.seed + self.k)).astype(self.npdt)

    def emb(self, fx_name: str) -> np.ndarray:
        """Embedding or lm_head table [V, d]."""
        self.k += 1
        cfg = self.cfg
        if self.fx is not None:
            return self.fx[fx_name].astype(np.float32).astype(self.npdt)
        return tiled_random(cfg.vocab * cfg.d, self.seed + self.k).reshape(cfg.vocab, cfg.d).astype(self.npdt)


def ort_write_weights(g: OnnxBuilder, w: OrtWeights, smax: int) -> Dict[str, Any]:
    """Writes every initializer once; returns the name table shared by prefill and decode graphs."""
    cfg = w.cfg
    names: Dict[str, Any] = {"layers": []}
    names["emb"] = g.init("tok_emb", w.emb("tok_emb"), w.otype)
    for l in range(cfg.n_layers):
        p = f"l{l}."
        names["layers"].append({
            "an": g.init(p + "an", w.vec(p + "attn_norm", cfg.d), w.otype),
            "wqkv": g.init(p + "wqkv", w.mat_kn(p + "wqkv", cfg.qkv_dim, cfg.d), w.otype),
            "wo": g.init(p + "wo", w.mat_kn(p + "wo", cfg.d, cfg.d), w.otype),
            "mn": g.init(p + "mn", w.vec(p + "mlp_norm", cfg.d), w.otype),
            "wgu": g.init(p + "wgu", w.mat_kn(p + "wgu", 2 * cfg.ffn, cfg.d), w.otype),
            "wdown": g.init(p + "wdown", w.mat_kn(p + "wdown", cfg.d, cfg.ffn), w.otype),
        })
    names["norm"] = g.init("norm_w", w.vec("norm_w", cfg.d), w.otype)
    if cfg.tied and w.fx is None:
        names["lm_t"] = None
    else:
        names["lm_t"] = g.init("lm_head_t", np.ascontiguousarray(w.emb("lm_head").T), w.otype)
    if w.fx is not None:
        cos, sin = w.fx["rope_cos"], w.fx["rope_sin"]
    else:
        cos, sin = prefill_cos_sin(smax, cfg.dh, cfg.theta)
    names["cos"] = g.init("rope_cos", cos.astype(w.npdt), w.otype)
    names["sin"] = g.init("rope_sin", sin.astype(w.npdt), w.otype)
    return names


def ort_attn_gqa(g: OnnxBuilder, cfg: LlamaCfg, nm: Dict[str, Any], l: int, qkv: str, phase: str, otype: int,
                 ins: List[Any], outs: List[Any]) -> str:
    """GroupQueryAttention (packed QKV, fused NeoX RoPE); decode graphs expose past/present K/V."""
    oh = g.onnx.helper
    past = ["", ""]
    present = [f"present_key_{l}", f"present_value_{l}"]
    if phase == "decode":
        past = [f"past_key_{l}", f"past_value_{l}"]
        for pn in past:
            ins.append(oh.make_tensor_value_info(pn, otype, ["batch", cfg.n_kv_heads, "past_seq", cfg.dh]))
        for pn in present:
            outs.append(oh.make_tensor_value_info(pn, otype, ["batch", cfg.n_kv_heads, "total_seq", cfg.dh]))
    return g.node("GroupQueryAttention",
                  [qkv, "", "", past[0], past[1], "seqlens_k", "total_sequence_length", nm["cos"], nm["sin"]],
                  domain="com.microsoft", outs=[g.name("attn")] + present,
                  num_heads=cfg.n_heads, kv_num_heads=cfg.n_kv_heads, do_rotary=1, rotary_interleaved=0)[0]


def ort_attn_composed(g: OnnxBuilder, cfg: LlamaCfg, cs: Tuple[str, str, str], qkv: str) -> str:
    """Causal GQA attention from standard ONNX ops for a static prefill length (the FP32 CUDA path:
    ORT has no FP32 CUDA GroupQueryAttention kernel). cs = (cos [S,1,half], sin, causal mask [S,S])."""
    cos, sin, mask = cs
    half = cfg.dh // 2
    q, k, v = g.node("Split", [qkv, g.const(np.array([cfg.q_dim, cfg.kv_dim, cfg.kv_dim], np.int64))], n_out=3,
                     axis=-1)

    def heads(t: str, n: int) -> str:
        return g.node("Reshape", [t, g.const(np.array([0, 0, n, cfg.dh], np.int64))])[0]

    def rope(t: str) -> str:
        x0, x1 = g.node("Split", [t, g.const(np.array([half, half], np.int64))], n_out=2, axis=-1)
        y0 = g.node("Sub", [g.node("Mul", [x0, cos])[0], g.node("Mul", [x1, sin])[0]])[0]
        y1 = g.node("Add", [g.node("Mul", [x0, sin])[0], g.node("Mul", [x1, cos])[0]])[0]
        return g.node("Concat", [y0, y1], axis=-1)[0]

    def expand(t: str) -> str:
        grp = cfg.n_heads // cfg.n_kv_heads
        t5 = g.node("Reshape", [t, g.const(np.array([0, 0, cfg.n_kv_heads, 1, cfg.dh], np.int64))])[0]
        t5 = g.node("Expand", [t5, g.const(np.array([1, 1, 1, grp, 1], np.int64))])[0]
        return g.node("Reshape", [t5, g.const(np.array([0, 0, cfg.n_heads, cfg.dh], np.int64))])[0]

    qh = g.node("Transpose", [rope(heads(q, cfg.n_heads))], perm=[0, 2, 1, 3])[0]
    kh = g.node("Transpose", [expand(rope(heads(k, cfg.n_kv_heads)))], perm=[0, 2, 3, 1])[0]
    vh = g.node("Transpose", [expand(heads(v, cfg.n_kv_heads))], perm=[0, 2, 1, 3])[0]
    sc = g.node("Mul", [g.node("MatMul", [qh, kh])[0], g.const(np.array(1.0 / math.sqrt(cfg.dh), np.float32))])[0]
    pr = g.node("Softmax", [g.node("Add", [sc, mask])[0]], axis=-1)[0]
    o = g.node("Transpose", [g.node("MatMul", [pr, vh])[0]], perm=[0, 2, 1, 3])[0]
    return g.node("Reshape", [o, g.const(np.array([0, 0, cfg.q_dim], np.int64))])[0]


def ort_static_rope(g: OnnxBuilder, cfg: LlamaCfg, cos_t: np.ndarray, sin_t: np.ndarray, s: int
                    ) -> Tuple[str, str, str]:
    """Inline FP32 RoPE tables [S,1,half] and the causal mask for a static prefill length."""
    mask = np.triu(np.full((s, s), -np.inf, np.float32), 1)
    return (g.const(np.ascontiguousarray(cos_t[:s, None, :], np.float32)),
            g.const(np.ascontiguousarray(sin_t[:s, None, :], np.float32)), g.const(mask))


def ort_graph(g: OnnxBuilder, cfg: LlamaCfg, nm: Dict[str, Any], otype: int, phase: str,
              logits_f32: bool, static: Optional[Tuple[str, str, str]] = None) -> Tuple[List[Any], List[Any]]:
    """Builds the Llama-3 graph. phase: 'prefill' (no past, last-token logits) or 'decode'
    (past_key/past_value inputs, present outputs that may share the past buffers). static selects the
    standard-op FP32 attention for one fixed prefill length."""
    oh = g.onnx.helper
    tp = g.onnx.TensorProto
    ins = [oh.make_tensor_value_info("input_ids", tp.INT64, ["batch", "seq"])]
    if static is None:
        ins += [oh.make_tensor_value_info("seqlens_k", tp.INT32, ["batch"]),
                oh.make_tensor_value_info("total_sequence_length", tp.INT32, [])]
    outs: List[Any] = []
    x = g.node("Gather", [nm["emb"], "input_ids"])[0]
    h = g.node("SimplifiedLayerNormalization", [x, nm["layers"][0]["an"]], axis=-1, epsilon=cfg.eps,
               stash_type=1)[0]
    resid = x
    for l, lw in enumerate(nm["layers"]):
        qkv = g.node("MatMul", [h, lw["wqkv"]])[0]
        if static is None:
            att = ort_attn_gqa(g, cfg, nm, l, qkv, phase, otype, ins, outs)
        else:
            att = ort_attn_composed(g, cfg, static, qkv)
        o = g.node("MatMul", [att, lw["wo"]])[0]
        h2, _, _, resid = g.node("SkipSimplifiedLayerNormalization", [o, resid, lw["mn"]], domain="com.microsoft",
                                 outs=[g.name("h2"), "", "", g.name("res")], epsilon=cfg.eps)
        gu = g.node("MatMul", [h2, lw["wgu"]])[0]
        gate, up = g.node("Split", [gu, g.const(np.array([cfg.ffn, cfg.ffn], np.int64))], n_out=2, axis=-1)
        sw = g.node("Mul", [g.node("Mul", [gate, g.node("Sigmoid", [gate])[0]])[0], up])[0]
        dn = g.node("MatMul", [sw, lw["wdown"]])[0]
        last = l == cfg.n_layers - 1
        if last and (phase == "prefill" or logits_f32):  # parity graphs also prefill through 'decode'
            sl = [g.const(np.array([-1], np.int64)), g.const(np.array([2 ** 62], np.int64)),
                  g.const(np.array([1], np.int64))]
            dn = g.node("Slice", [dn] + sl)[0]
            resid = g.node("Slice", [resid] + sl)[0]
        gamma = nm["norm"] if last else nm["layers"][l + 1]["an"]
        h, _, _, resid = g.node("SkipSimplifiedLayerNormalization", [dn, resid, gamma], domain="com.microsoft",
                                outs=[g.name("h"), "", "", g.name("res")], epsilon=cfg.eps)
    ort_logits(g, cfg, nm, h, otype, logits_f32, outs)
    return ins, outs


def ort_logits(g: OnnxBuilder, cfg: LlamaCfg, nm: Dict[str, Any], h: str, otype: int, logits_f32: bool,
               outs: List[Any]) -> None:
    """lm_head (tied tables reuse the embedding) -> logits [B, V], optionally cast to float32."""
    oh = g.onnx.helper
    tp = g.onnx.TensorProto
    if nm["lm_t"] is None:
        lg = g.node("MatMul", [h, g.node("Transpose", [nm["emb"]], perm=[1, 0])[0]])[0]
    else:
        lg = g.node("MatMul", [h, nm["lm_t"]])[0]
    lg = g.node("Squeeze", [lg, g.const(np.array([1], np.int64))])[0]
    out_t = otype
    if logits_f32:
        lg = g.node("Cast", [lg], to=tp.FLOAT)[0]
        out_t = tp.FLOAT
    g.node("Identity", [lg], outs=["logits"])
    outs.insert(0, oh.make_tensor_value_info("logits", out_t, ["batch", cfg.vocab]))


def ort_build(cfg: LlamaCfg, prec: str, wdir: str, fixture: Optional[Dict[str, np.ndarray]], smax: int,
              logits_f32: bool, seed: int, static_lens: Tuple[int, ...] = ()) -> Dict[str, str]:
    """Writes weights once, then prefill.onnx + decode.onnx (GQA path) or one static prefill_s<S>.onnx per
    length (FP32 standard-op path); returns the model paths."""
    os.makedirs(wdir, exist_ok=True)
    w = OrtWeights(cfg, prec, fixture, seed)
    g = OnnxBuilder(wdir, "weights.bin")
    nm = ort_write_weights(g, w, smax)
    g.close()
    cos_t, sin_t = (fixture["rope_cos"], fixture["rope_sin"]) if fixture is not None else \
        prefill_cos_sin(smax, cfg.dh, cfg.theta)
    jobs = [("prefill", 0), ("decode", 0)] if prec != "f32" else [("prefill", s) for s in static_lens]
    paths = {}
    for phase, s in jobs:
        gp = OnnxBuilder(wdir, "weights.bin", write_data=False)
        gp.index = g.index
        gp.inits.extend(g.inits)
        static = ort_static_rope(gp, cfg, cos_t, sin_t, s) if s else None
        ins, outs = ort_graph(gp, cfg, nm, w.otype, phase, logits_f32, static)
        key = phase if not s else f"prefill_s{s}"
        paths[key] = os.path.join(wdir, f"{key}.onnx")
        gp.save(paths[key], ins, outs)
    return paths


def ort_session(path: str, cuda_graph: bool):
    """CUDA EP session: ORT_ENABLE_ALL, TF32 off, optional CUDA graphs."""
    import onnxruntime as ort
    if hasattr(ort, "preload_dlls"):
        ort.preload_dlls()  # CUDA / cuDNN / cuBLAS from the nvidia-* wheels
    so = ort.SessionOptions()
    so.graph_optimization_level = ort.GraphOptimizationLevel.ORT_ENABLE_ALL
    so.log_severity_level = 3
    prov = {"device_id": "0", "use_tf32": "0", "enable_cuda_graph": "1" if cuda_graph else "0"}
    t0 = time.perf_counter()
    sess = ort.InferenceSession(path, so, providers=[("CUDAExecutionProvider", prov)])
    if "CUDAExecutionProvider" not in sess.get_providers():
        raise RuntimeError("CUDAExecutionProvider unavailable")
    return sess, time.perf_counter() - t0


def ort_dev_value(arr: np.ndarray):
    """Device-resident OrtValue holding arr."""
    import onnxruntime as ort
    return ort.OrtValue.ortvalue_from_numpy(arr, "cuda", 0)


def ort_dev_empty(shape: List[int], otype: int):
    """Zero-filled device-resident OrtValue of an ONNX element type (bf16 / f16 / f32)."""
    import onnxruntime as ort
    ov = ort.OrtValue.ortvalue_from_shape_and_type(shape, otype, "cuda", 0)
    if int(np.prod(shape)) > 0:
        host = {1: np.float32, 10: np.float16, 16: np.uint16}[otype]
        try:
            ov.update_inplace(np.zeros(shape, dtype=host))
        except Exception:
            pass  # contents are only read beyond seqlens_k after being written
    return ov


def ort_bind_common(sess, ids: np.ndarray, seqlens: np.ndarray, total: int):
    """IO binding with device ids / seqlens and the host-side total_sequence_length scalar."""
    import onnxruntime as ort
    io = sess.io_binding()
    keep = [ort_dev_value(ids)]
    io.bind_ortvalue_input("input_ids", keep[0])
    if "seqlens_k" in [i.name for i in sess.get_inputs()]:
        keep += [ort_dev_value(seqlens), ort.OrtValue.ortvalue_from_numpy(np.array(total, np.int32))]
        io.bind_ortvalue_input("seqlens_k", keep[1])
        io.bind_ortvalue_input("total_sequence_length", keep[2])
    return io, keep


def ort_time_bound(sess, io, graph_id: int, a: argparse.Namespace) -> List[float]:
    """Replays one bound shape (its own CUDA graph id) back-to-back with no per-run host sync."""
    import onnxruntime as ort
    ro = ort.RunOptions()
    ro.add_run_config_entry("gpu_graph_id", str(graph_id))
    ro.add_run_config_entry("disable_synchronize_execution_providers", "1")

    def step():
        sess.run_with_iobinding(io, ro)

    return time_windows(step, io.synchronize_outputs, a.warmup, a.iters, a.reps)


def ort_bench_prefill(paths: Dict[int, str], cfg: LlamaCfg, otype: int, a: argparse.Namespace) -> Dict[str, Any]:
    """Prefill cells (B=1): one CUDA-graph session per distinct model file, one graph id per length."""
    out: Dict[str, Any] = {}
    sessions: Dict[str, Any] = {}
    sess = None
    for gid, s in enumerate(a.prefill_lens, start=1):
        if paths[s] not in sessions:
            sess = None
            sessions.clear()  # one live session (one weight copy) at a time
            gc.collect()
            sessions[paths[s]] = ort_session(paths[s], True)
        sess, build_s = sessions[paths[s]]
        ids = np.arange(1, s + 1, dtype=np.int64)[None, :]
        io, keep = ort_bind_common(sess, ids, np.array([s - 1], np.int32), s)
        lg = ort_dev_empty([1, cfg.vocab], otype)
        io.bind_ortvalue_output("logits", lg)
        try:
            out[f"s{s}"] = cell_record(ort_time_bound(sess, io, gid, a), {"session_build_s": round(build_s, 3)})
        except Exception as e:
            out[f"s{s}"] = {"error": str(e).splitlines()[0][:200]}
        log(f"[ORT] {cfg.name} prefill S={s}: {out[f's{s}'].get('ms', out[f's{s}'].get('error'))}")
        del io, keep, lg
    sess = None
    sessions.clear()
    gc.collect()
    return out


def ort_bench_decode(path: str, cfg: LlamaCfg, otype: int, a: argparse.Namespace) -> Dict[str, Any]:
    """Decode cells at KV depth ctx: GQA with past/present sharing one device buffer, CUDA graph per B."""
    sess, build_s = ort_session(path, True)
    out: Dict[str, Any] = {}
    smax = a.ctx_len + 16
    for gid, b in enumerate(a.decode_batches, start=1):
        ids = ((np.arange(b, dtype=np.int64) * 7 + 3) % cfg.vocab)[:, None]
        io, keep = ort_bind_common(sess, ids, np.full((b,), a.ctx_len, np.int32), a.ctx_len + 1)
        kv = []
        for l in range(cfg.n_layers):
            for kind in ("key", "value"):
                ov = ort_dev_empty([b, cfg.n_kv_heads, smax, cfg.dh], otype)
                io.bind_ortvalue_input(f"past_{kind}_{l}", ov)
                io.bind_ortvalue_output(f"present_{kind}_{l}", ov)
                kv.append(ov)
        lg = ort_dev_empty([b, cfg.vocab], otype)
        io.bind_ortvalue_output("logits", lg)
        try:
            out[f"b{b}"] = cell_record(ort_time_bound(sess, io, gid, a), {"session_build_s": round(build_s, 3)})
        except Exception as e:
            out[f"b{b}"] = {"error": str(e).splitlines()[0][:200]}
        log(f"[ORT] {cfg.name} decode B={b}: {out[f'b{b}'].get('ms', out[f'b{b}'].get('error'))}")
        del io, keep, kv, lg
    del sess
    gc.collect()
    return out


def ort_bench(a: argparse.Namespace) -> Dict[str, Any]:
    """One ONNX Runtime trial: builds each model once per precision, then times every cell."""
    import onnxruntime as ort
    res: Dict[str, Any] = {"framework": "onnxruntime", "versions": {"onnxruntime": ort.__version__}, "runs": {}}
    try:
        import onnx
        res["versions"]["onnx"] = onnx.__version__
    except Exception:
        pass
    for m in a.models.split(","):
        cfg = MODELS[m]
        res["runs"][m] = {}
        for prec in [p for p in a.dtypes.split(",") if p in ("bf16", "f32")]:
            wdir = os.path.join(a.work, f"ort_{m}_{prec}")
            otype = ort_np_dtype(prec)[1]
            t0 = time.perf_counter()
            paths = ort_build(cfg, prec, wdir, None, max(a.ctx_len + 16, max(a.prefill_lens)), False, a.seed,
                              tuple(a.prefill_lens))
            log(f"[ORT] built {m} {prec} in {time.perf_counter() - t0:.1f}s")
            per_s = {s: paths.get("prefill", paths.get(f"prefill_s{s}", "")) for s in a.prefill_lens}
            cell = {"prefill": ort_bench_prefill(per_s, cfg, otype, a), "decode": {}}
            if "decode" in paths:  # FP32 has no CUDA GroupQueryAttention kernel: no native KV-cache decode
                cell["decode"] = ort_bench_decode(paths["decode"], cfg, otype, a)
            res["runs"][m][prec] = cell
            shutil.rmtree(wdir, ignore_errors=True)
    return res


def ort_parity_case(cfg: LlamaCfg, ws: Dict[str, np.ndarray], prec: str, has_ext: bool, work: str
                    ) -> Dict[str, np.ndarray]:
    """Runs the parity token streams through the ORT graphs (non-shared KV, float32 logits)."""
    wdir = os.path.join(work, f"ortpar_{cfg.name}_{prec}")
    paths = ort_build(cfg, prec, wdir, ws, PARITY_MAXSEQ, True, 0, (PARITY_PLEN, 128))
    if prec == "f32":
        return ort_parity_static(cfg, paths, has_ext, wdir)
    pre, _ = ort_session(paths["prefill"], False)
    dec, _ = ort_session(paths["decode"], False)
    pr = parity_prompts()

    def run(sess, ids: List[List[int]], seqlens: List[int], total: int, past: Optional[List[Any]]):
        io, keep = ort_bind_common(sess, np.asarray(ids, np.int64), np.asarray(seqlens, np.int32), total)
        if past is not None:
            for l in range(cfg.n_layers):
                io.bind_ortvalue_input(f"past_key_{l}", past[2 * l])
                io.bind_ortvalue_input(f"past_value_{l}", past[2 * l + 1])
        for o in sess.get_outputs():
            io.bind_output(o.name, "cuda" if o.name != "logits" else "cpu")
        sess.run_with_iobinding(io)
        vals = io.get_outputs()
        names = [o.name for o in sess.get_outputs()]
        lg = vals[names.index("logits")].numpy()
        pres = [vals[names.index(f"present_{k}_{l}")] for l in range(cfg.n_layers) for k in ("key", "value")
                if f"present_{k}_{l}" in names]
        return lg, pres

    outs: Dict[str, np.ndarray] = {}
    lg, past = ort_prefill_with_past(run, dec, cfg, [pr["p16"]], prec)
    outs["prefill16"] = lg
    rows = []
    for j, tk in enumerate(pr["dec"]):
        t = PARITY_PLEN + j
        lg, past = run(dec, [[tk]], [t], t + 1, past)
        rows.append(lg[0])
    outs["decode8"] = np.stack(rows)
    if has_ext:
        outs["prefill128"], _ = run(pre, [pr["p128"]], [127], 128, None)
        _, past8 = ort_prefill_with_past(run, dec, cfg, pr["b8"], prec)
        outs["b8_decode"], _ = run(dec, [[t] for t in pr["b8_dec"]], [PARITY_PLEN] * 8, PARITY_PLEN + 1, past8)
    del pre, dec
    shutil.rmtree(wdir, ignore_errors=True)
    return outs


def ort_parity_static(cfg: LlamaCfg, paths: Dict[str, str], has_ext: bool, wdir: str) -> Dict[str, np.ndarray]:
    """FP32 parity through the static standard-op prefill graphs (S=16, and S=128 when available)."""
    pr = parity_prompts()
    outs: Dict[str, np.ndarray] = {}
    for key, ids, s in (("prefill16", pr["p16"], PARITY_PLEN), ("prefill128", pr["p128"], 128)):
        if key == "prefill128" and not has_ext:
            continue
        sess, _ = ort_session(paths[f"prefill_s{s}"], False)
        outs[key] = sess.run(["logits"], {"input_ids": np.asarray([ids], np.int64)})[0]
        del sess
    shutil.rmtree(wdir, ignore_errors=True)
    return outs


def ort_prefill_with_past(run, dec, cfg: LlamaCfg, ids: List[List[int]], prec: str):
    """Prefills through the decode graph with a zero-length past so present K/V come back as OrtValues."""
    b = len(ids)
    s = len(ids[0])
    otype = ort_np_dtype(prec)[1]
    past = [ort_dev_empty([b, cfg.n_kv_heads, 0, cfg.dh], otype) for _ in range(2 * cfg.n_layers)]
    return run(dec, ids, [s - 1] * b, s, past)



# ---------------------------------------------------------------------------
# llama.cpp (ggml-cuda): GGUF export, upstream tools, parity driver
# ---------------------------------------------------------------------------

def gguf_mods():
    """Imports gguf-py lazily."""
    import gguf
    return gguf


def gguf_header(w, cfg: LlamaCfg, ftype: int) -> None:
    """Llama architecture metadata plus a synthetic SentencePiece vocabulary of cfg.vocab tokens
    (prompts are fed as token ids, so the vocabulary only has to load)."""
    gg = gguf_mods()
    w.add_context_length(8192)
    w.add_embedding_length(cfg.d)
    w.add_block_count(cfg.n_layers)
    w.add_feed_forward_length(cfg.ffn)
    w.add_head_count(cfg.n_heads)
    w.add_head_count_kv(cfg.n_kv_heads)
    w.add_rope_freq_base(cfg.theta)
    w.add_layer_norm_rms_eps(cfg.eps)
    w.add_rope_dimension_count(cfg.dh)
    w.add_vocab_size(cfg.vocab)
    w.add_file_type(ftype)
    toks = ["<unk>", "<s>", "</s>"] + [f"<0x{i:02X}>" for i in range(256)]
    toks += [f"tok{i}" for i in range(cfg.vocab - len(toks))]
    types = [2, 3, 3] + [6] * 256 + [1] * (cfg.vocab - 259)
    w.add_tokenizer_model("llama")
    w.add_token_list(toks)
    w.add_token_scores([0.0] * cfg.vocab)
    w.add_token_types(types)
    w.add_bos_token_id(1)
    w.add_eos_token_id(2)
    w.add_add_bos_token(False)
    _ = gg


def gguf_permute_rows(n_rows: int, n_head: int) -> np.ndarray:
    """Row order mapping NeoX split-half Q/K rows to llama.cpp's interleaved RoPE (convert_hf_to_gguf)."""
    idx = np.arange(n_rows)
    return idx.reshape(n_head, 2, n_rows // n_head // 2).swapaxes(1, 2).reshape(n_rows)


def pack_q8_0(codes: np.ndarray, scales: np.ndarray) -> np.ndarray:
    """GGML Q8_0 blocks (fp16 d + 32 int8) from per-row Alien codes / scales; returns uint8 [N, K/32*34]."""
    n, k = codes.shape
    nb = k // 32
    d = np.repeat(scales.reshape(n, 1), nb, axis=1).astype(np.float16)
    out = np.empty((n, nb, 34), dtype=np.uint8)
    out[:, :, 0:2] = d.view(np.uint8).reshape(n, nb, 2)
    out[:, :, 2:] = codes.astype(np.int8).reshape(n, nb, 32).view(np.uint8)
    return out.reshape(n, nb * 34)


def pack_q4_0(codes: np.ndarray, scales: np.ndarray) -> np.ndarray:
    """GGML Q4_0 blocks (fp16 d + 16 nibble bytes) from Alien codes q in [1, 15] with per-128 scales."""
    n, k = codes.shape
    nb = k // 32
    d = np.repeat(scales, 4, axis=1).astype(np.float16)
    q = codes.astype(np.uint8).reshape(n, nb, 32)
    out = np.empty((n, nb, 18), dtype=np.uint8)
    out[:, :, 0:2] = d.view(np.uint8).reshape(n, nb, 2)
    out[:, :, 2:] = (q[:, :, :16] & 0x0F) | ((q[:, :, 16:] & 0x0F) << 4)
    return out.reshape(n, nb * 18)


def gguf_fixture_tensors(cfg: LlamaCfg, ws: Dict[str, np.ndarray], mode: str) -> List[Tuple[str, np.ndarray, Any]]:
    """GGUF tensors from the parity fixture: BF16 for the 16-bit mode, packed Q8_0 / Q4_0 linears built
    from Alien-ML's exact quantization codes otherwise (embedding / lm_head stay BF16, as in Alien-ML)."""
    import ml_dtypes
    gg = gguf_mods()
    qt = gg.GGMLQuantizationType

    def bf(x):
        return (x.astype(np.float32).astype(ml_dtypes.bfloat16).view(np.uint16), qt.BF16)

    def lin(w):
        if mode in ("bf16", "f32"):
            return bf(w)
        codes, scales = alien_quant_codes(w, mode)
        if mode == "w8a16":
            return pack_q8_0(codes, scales), qt.Q8_0
        return pack_q4_0(codes, scales), qt.Q4_0

    out: List[Tuple[str, np.ndarray, Any]] = [("token_embd.weight",) + bf(ws["tok_emb"])]
    qperm = gguf_permute_rows(cfg.q_dim, cfg.n_heads)
    kperm = gguf_permute_rows(cfg.kv_dim, cfg.n_kv_heads)
    for l in range(cfg.n_layers):
        p, b = f"l{l}.", f"blk.{l}."
        wqkv = ws[p + "wqkv"]
        wq, wk, wv = wqkv[:cfg.q_dim], wqkv[cfg.q_dim:cfg.q_dim + cfg.kv_dim], wqkv[cfg.q_dim + cfg.kv_dim:]
        out.append((b + "attn_norm.weight", ws[p + "attn_norm"].astype(np.float32), qt.F32))
        out.append((b + "attn_q.weight",) + lin(wq[qperm]))
        out.append((b + "attn_k.weight",) + lin(wk[kperm]))
        out.append((b + "attn_v.weight",) + lin(wv))
        out.append((b + "attn_output.weight",) + lin(ws[p + "wo"]))
        out.append((b + "ffn_norm.weight", ws[p + "mlp_norm"].astype(np.float32), qt.F32))
        out.append((b + "ffn_gate.weight",) + lin(ws[p + "wgu"][:cfg.ffn]))
        out.append((b + "ffn_up.weight",) + lin(ws[p + "wgu"][cfg.ffn:]))
        out.append((b + "ffn_down.weight",) + lin(ws[p + "wdown"]))
    out.append(("output_norm.weight", ws["norm_w"].astype(np.float32), qt.F32))
    out.append(("output.weight",) + bf(ws["lm_head"]))
    return out


def gguf_write(path: str, cfg: LlamaCfg, tensors: List[Tuple[str, Any, Any]], ftype: int) -> None:
    """Streams a GGUF file: header + tensor infos first, then each tensor (callables are materialized lazily)."""
    gg = gguf_mods()
    w = gg.GGUFWriter(path, "llama")
    gguf_header(w, cfg, ftype)
    for name, arr, qtype in tensors:
        a = arr() if callable(arr) else arr
        shape = a.shape
        w.add_tensor_info(name, shape, a.dtype, a.nbytes, raw_dtype=None if qtype in (gg.GGMLQuantizationType.F32,) else qtype)
        del a
    w.write_header_to_file()
    w.write_kv_data_to_file()
    w.write_ti_data_to_file()
    for name, arr, _ in tensors:
        w.write_tensor_data(arr() if callable(arr) else arr)
    w.close()


def gguf_perf_tensors(cfg: LlamaCfg, seed: int) -> List[Tuple[str, Any, Any]]:
    """Synthetic BF16 GGUF tensors for the timed models (lazy callables keep host memory flat)."""
    import ml_dtypes
    qt = gguf_mods().GGMLQuantizationType
    ctr = {"k": seed}

    def mat(n, k):
        ctr["k"] += 1
        s = ctr["k"]
        return lambda: tiled_random(n * k, s).reshape(n, k).astype(ml_dtypes.bfloat16).view(np.uint16)

    def vec(n):
        ctr["k"] += 1
        s = ctr["k"]
        return lambda: (1.0 + tiled_random(n, s)).astype(np.float32)

    out: List[Tuple[str, Any, Any]] = [("token_embd.weight", mat(cfg.vocab, cfg.d), qt.BF16)]
    for l in range(cfg.n_layers):
        b = f"blk.{l}."
        out += [(b + "attn_norm.weight", vec(cfg.d), qt.F32), (b + "attn_q.weight", mat(cfg.q_dim, cfg.d), qt.BF16),
                (b + "attn_k.weight", mat(cfg.kv_dim, cfg.d), qt.BF16),
                (b + "attn_v.weight", mat(cfg.kv_dim, cfg.d), qt.BF16),
                (b + "attn_output.weight", mat(cfg.d, cfg.d), qt.BF16), (b + "ffn_norm.weight", vec(cfg.d), qt.F32),
                (b + "ffn_gate.weight", mat(cfg.ffn, cfg.d), qt.BF16), (b + "ffn_up.weight", mat(cfg.ffn, cfg.d), qt.BF16),
                (b + "ffn_down.weight", mat(cfg.d, cfg.ffn), qt.BF16)]
    out.append(("output_norm.weight", vec(cfg.d), qt.F32))
    if not cfg.tied:
        out.append(("output.weight", mat(cfg.vocab, cfg.d), qt.BF16))
    return out


def llama_bin(a: argparse.Namespace, tool: str) -> str:
    """Path of an upstream llama.cpp tool in the CUDA build."""
    p = os.path.join(a.llama_cpp, "build", "bin", tool)
    if not os.path.exists(p):
        raise FileNotFoundError(f"[SKIP] llama.cpp tool not found: {tool}")
    return p


def llama_make_models(a: argparse.Namespace, cfg: LlamaCfg, gdir: str) -> Dict[str, str]:
    """BF16 GGUF via gguf-py, then F16 / Q8_0 / Q4_0 via llama-quantize --pure (embedding and lm_head
    kept 16-bit like Alien-ML's quantized modes). Reuses files a previous trial left in gdir."""
    gg = gguf_mods()
    os.makedirs(gdir, exist_ok=True)
    paths = {k: os.path.join(gdir, f"{cfg.name}_{k}.gguf") for k in ("bf16", "f16", "q8_0", "q4_0")}
    if not os.path.exists(paths["bf16"]):
        gguf_write(paths["bf16"] + ".tmp", cfg, gguf_perf_tensors(cfg, a.seed), gg.LlamaFileType.MOSTLY_BF16)
        os.replace(paths["bf16"] + ".tmp", paths["bf16"])
    quant = llama_bin(a, "llama-quantize")
    for key, qname in (("f16", "F16"), ("q8_0", "Q8_0"), ("q4_0", "Q4_0")):
        if os.path.exists(paths[key]):
            continue
        extra = [] if key == "f16" else ["--pure", "--output-tensor-type", "f16", "--token-embedding-type", "f16"]
        run_cmd([quant] + extra + [paths["bf16"], paths[key] + ".tmp", qname, str(os.cpu_count() or 8)], timeout=1800)
        os.replace(paths[key] + ".tmp", paths[key])
    return paths


def llama_bench_json(a: argparse.Namespace, model: str, extra: List[str]) -> List[Dict[str, Any]]:
    """Runs llama-bench (all layers on GPU, flash attention on) and returns its JSON records."""
    argv = [llama_bin(a, "llama-bench"), "-m", model, "-ngl", "999", "-fa", "1", "-r", str(a.llama_reps), "-o", "json"]
    out = run_cmd(argv + extra, timeout=3600)
    return json.loads(out[out.index("["):])


def llama_batched(a: argparse.Namespace, model: str, batches: List[int]) -> Dict[int, float]:
    """Runs llama-batched-bench (npp=ctx, ntg=n_gen per sequence) and returns ms per decode step for each B."""
    ntg = a.llama_ntg
    nctx = max(batches) * (a.ctx_len + ntg + 16)
    argv = [llama_bin(a, "llama-batched-bench"), "-m", model, "-ngl", "999", "-fa", "on", "-c", str(nctx),
            "-b", "2048", "-ub", "512", "-npp", str(a.ctx_len), "-ntg", str(ntg),
            "-npl", ",".join(str(b) for b in batches), "--output-format", "jsonl"]
    out = run_cmd(argv, timeout=3600)
    res: Dict[int, float] = {}
    for line in out.splitlines():
        line = line.strip()
        if line.startswith("{") and "t_tg" in line:
            r = json.loads(line)
            res[int(r["pl"])] = 1000.0 * float(r["t_tg"]) / float(r["tg"])
    return res


def llama_cells(a: argparse.Namespace, model: str) -> Dict[str, Any]:
    """Prefill + decode cells for one GGUF in one trial; per-cell windows are llama-bench repetitions."""
    out: Dict[str, Any] = {"prefill": {}, "decode": {}}
    recs = llama_bench_json(a, model, ["-p", ",".join(str(s) for s in a.prefill_lens), "-n", "0"])
    for r in recs:
        s = int(r["n_prompt"])
        ms = [1000.0 * s / float(t) for t in r.get("samples_ts", [r["avg_ts"]])]
        out["prefill"][f"s{s}"] = cell_record(ms, {"tool": "llama-bench"})
    recs = llama_bench_json(a, model, ["-p", "0", "-n", str(a.llama_ntg), "-d", str(a.ctx_len)])
    for r in recs:
        ms = [1000.0 / float(t) for t in r.get("samples_ts", [r["avg_ts"]])]
        out["decode"]["b1"] = cell_record(ms, {"tool": "llama-bench", "n_depth": a.ctx_len})
    bb = [b for b in a.decode_batches]
    for _ in range(a.reps):
        for b, ms in llama_batched(a, model, bb).items():
            out["decode"].setdefault(f"bb{b}", []).append(ms)
    for b in bb:
        w = out["decode"].pop(f"bb{b}", [])
        rec = cell_record(w, {"tool": "llama-batched-bench", "n_depth": a.ctx_len})
        key = f"b{b}"
        if key not in out["decode"] or rec["ms"] < out["decode"][key]["ms"]:
            out["decode"][key] = rec
    return out


def llama_versions(a: argparse.Namespace) -> Dict[str, str]:
    """llama.cpp commit and build number."""
    v: Dict[str, str] = {}
    try:
        v["llama_cpp_commit"] = run_cmd(["git", "-C", a.llama_cpp, "rev-parse", "HEAD"], timeout=60).strip()
        v["llama_cpp_date"] = run_cmd(["git", "-C", a.llama_cpp, "log", "-1", "--format=%cs"], timeout=60).strip()
    except Exception:
        v["llama_cpp_commit"] = "unknown"
    return v


def llama_bench(a: argparse.Namespace) -> Dict[str, Any]:
    """One llama.cpp trial: F16 and BF16 for the 16-bit cells (fastest kept), Q8_0 and Q4_0 for W8 / W4."""
    res: Dict[str, Any] = {"framework": "llamacpp", "versions": llama_versions(a), "runs": {}}
    for m in a.models.split(","):
        cfg = MODELS[m]
        paths = llama_make_models(a, cfg, os.path.join(a.work, "gguf"))
        res["runs"][m] = {}
        for prec, keys in (("bf16", ("f16", "bf16")), ("w8a16", ("q8_0",)), ("w4a16", ("q4_0",))):
            if prec not in a.dtypes.split(","):
                continue
            per = {k: llama_cells(a, paths[k]) for k in keys}
            cell: Dict[str, Any] = {"prefill": {}, "decode": {}}
            for phase in ("prefill", "decode"):
                for c in per[keys[0]][phase]:
                    tried = {k: per[k][phase][c] for k in keys if c in per[k][phase]}
                    cell[phase][c] = pick_best(tried)
                    log(f"[LLAMA.CPP] {m} {prec} {phase} {c}: {cell[phase][c].get('ms')} ({cell[phase][c].get('variant')})")
            res["runs"][m][prec] = cell
        if not a.keep_gguf:
            shutil.rmtree(os.path.join(a.work, "gguf"), ignore_errors=True)
    return res


LLAMA_PARITY_C = r"""
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "llama.h"
/* Feeds token ids straight into llama.cpp (CUDA, flash attention) and dumps float32 logits:
   prefill16, 8 teacher-forced decode steps, prefill128, B=8 (8 sequences) decode. */
static int put(const char *dir, const char *name, const float *x, size_t n) {
    char p[4096]; snprintf(p, sizeof p, "%s/%s", dir, name);
    FILE *f = fopen(p, "wb"); if (!f) return 1;
    size_t w = fwrite(x, sizeof(float), n, f); fclose(f); return w != n;
}
static int run(struct llama_context *ctx, struct llama_batch *b, const int *ids, int n, int pos0, int seq0,
               int per_seq) {
    b->n_tokens = n;
    for (int i = 0; i < n; ++i) {
        b->token[i] = ids[i]; b->pos[i] = per_seq ? pos0 : pos0 + i; b->n_seq_id[i] = 1;
        b->seq_id[i][0] = per_seq ? seq0 + i : seq0; b->logits[i] = per_seq ? 1 : (i == n - 1);
    }
    return llama_decode(ctx, *b);
}
int main(int argc, char **argv) {
    if (argc != 4) return 2;
    int V = atoi(argv[3]);
    llama_backend_init();
    struct llama_model_params mp = llama_model_default_params(); mp.n_gpu_layers = 999;
    struct llama_model *m = llama_model_load_from_file(argv[1], mp); if (!m) return 3;
    struct llama_context_params cp = llama_context_default_params();
    cp.n_ctx = 2048; cp.n_batch = 512; cp.n_ubatch = 512; cp.n_seq_max = 8; cp.kv_unified = true;
    cp.flash_attn_type = LLAMA_FLASH_ATTN_TYPE_ENABLED;
    struct llama_context *ctx = llama_init_from_model(m, cp); if (!ctx) return 4;
    struct llama_batch b = llama_batch_init(512, 0, 8);
    int p16[16], p128[128], dec[8], b8[8][16], b8d[8];
    for (int i = 0; i < 128; ++i) p128[i] = 1 + ((i * 13 + 7) % 1024);
    for (int i = 0; i < 16; ++i) p16[i] = p128[i];
    for (int j = 0; j < 8; ++j) dec[j] = 1 + (((16 + j) * 13 + 7) % 1024);
    for (int s = 0; s < 8; ++s) { for (int i = 0; i < 16; ++i) b8[s][i] = 1 + (((s * 41 + i) * 13 + 7) % 1024);
        b8d[s] = 1 + (((16 + s * 29 + 5) * 17 + 3) % 1024); }
    float *rows = malloc(sizeof(float) * (size_t)V * 8);
    if (run(ctx, &b, p16, 16, 0, 0, 0)) return 5;
    if (put(argv[2], "prefill16.f32", llama_get_logits_ith(ctx, -1), V)) return 6;
    for (int j = 0; j < 8; ++j) {
        if (run(ctx, &b, &dec[j], 1, 16 + j, 0, 0)) return 7;
        memcpy(rows + (size_t)j * V, llama_get_logits_ith(ctx, -1), sizeof(float) * V);
    }
    if (put(argv[2], "decode8.f32", rows, (size_t)V * 8)) return 8;
    llama_memory_clear(llama_get_memory(ctx), true);
    if (run(ctx, &b, p128, 128, 0, 0, 0)) return 9;
    if (put(argv[2], "prefill128.f32", llama_get_logits_ith(ctx, -1), V)) return 10;
    llama_memory_clear(llama_get_memory(ctx), true);
    for (int s = 0; s < 8; ++s) if (run(ctx, &b, b8[s], 16, 0, s, 0)) return 11;
    if (run(ctx, &b, b8d, 8, 16, 0, 1)) return 12;
    for (int s = 0; s < 8; ++s) memcpy(rows + (size_t)s * V, llama_get_logits_ith(ctx, s), sizeof(float) * V);
    if (put(argv[2], "b8_decode.f32", rows, (size_t)V * 8)) return 13;
    free(rows); llama_batch_free(b); llama_free(ctx); llama_model_free(m); llama_backend_free();
    return 0;
}
"""


def llama_parity_driver(a: argparse.Namespace) -> str:
    """Compiles the token-id parity driver against the llama.cpp build (libllama)."""
    src = os.path.join(a.work, "llama_parity.c")
    exe = os.path.join(a.work, "llama_parity")
    with open(src, "w") as f:
        f.write(LLAMA_PARITY_C)
    lib = os.path.join(a.llama_cpp, "build", "bin")
    run_cmd(["cc", "-O2", "-std=c11", src, "-I", os.path.join(a.llama_cpp, "include"),
             "-I", os.path.join(a.llama_cpp, "ggml", "include"), "-L", lib, "-lllama", f"-Wl,-rpath,{lib}",
             "-o", exe], timeout=300)
    return exe


def llama_parity_case(a: argparse.Namespace, exe: str, cfg: LlamaCfg, ws: Dict[str, np.ndarray], mode: str
                      ) -> Dict[str, np.ndarray]:
    """Writes the fixture GGUF for one mode, runs the driver, and loads its logits."""
    gg = gguf_mods()
    d = os.path.join(a.work, f"llpar_{cfg.name}_{mode}")
    os.makedirs(d, exist_ok=True)
    path = os.path.join(d, "model.gguf")
    ftype = {"bf16": gg.LlamaFileType.MOSTLY_BF16, "w8a16": gg.LlamaFileType.MOSTLY_Q8_0,
             "w4a16": gg.LlamaFileType.MOSTLY_Q4_0}[mode]
    gguf_write(path, cfg, gguf_fixture_tensors(cfg, ws, mode), ftype)
    run_cmd([exe, path, d, str(cfg.vocab)], timeout=600)
    v = cfg.vocab
    outs = {"prefill16": read_logits(os.path.join(d, "prefill16.f32"), 1, v),
            "decode8": read_logits(os.path.join(d, "decode8.f32"), PARITY_NDEC, v),
            "prefill128": read_logits(os.path.join(d, "prefill128.f32"), 1, v),
            "b8_decode": read_logits(os.path.join(d, "b8_decode.f32"), 8, v)}
    shutil.rmtree(d, ignore_errors=True)
    return {k: x for k, x in outs.items() if x is not None}


# ---------------------------------------------------------------------------
# vLLM (CUDA graphs + FlashAttention backend, V1 engine)
# ---------------------------------------------------------------------------

def vllm_config_dir(cfg: LlamaCfg, d: str, max_pos: int) -> str:
    """Writes a Hugging Face LlamaForCausalLM config (NeoX RoPE, theta 500000, no RoPE scaling) into d."""
    os.makedirs(d, exist_ok=True)
    conf = {"architectures": ["LlamaForCausalLM"], "model_type": "llama", "hidden_size": cfg.d,
            "intermediate_size": cfg.ffn, "num_attention_heads": cfg.n_heads, "num_key_value_heads": cfg.n_kv_heads,
            "num_hidden_layers": cfg.n_layers, "vocab_size": cfg.vocab, "head_dim": cfg.dh, "rope_theta": cfg.theta,
            "rms_norm_eps": cfg.eps, "tie_word_embeddings": cfg.tied, "torch_dtype": "bfloat16",
            "max_position_embeddings": max_pos, "hidden_act": "silu", "bos_token_id": 1, "eos_token_id": 2}
    with open(os.path.join(d, "config.json"), "w") as f:
        json.dump(conf, f)
    return d


def vllm_engine(path: str, max_len: int, max_logprobs: int = 20, load_format: str = "dummy"):
    """vLLM engine on the strongest default path (CUDA graphs on, FlashAttention backend, no tokenizer)."""
    from vllm import LLM
    return LLM(model=path, load_format=load_format, dtype="bfloat16", skip_tokenizer_init=True, max_model_len=max_len,
               gpu_memory_utilization=0.85, max_num_seqs=64, enable_prefix_caching=False, seed=0,
               max_logprobs=max_logprobs)


def vllm_generate(llm, prompts: List[List[int]], max_tokens: int, logprobs: Optional[int] = None):
    """Greedy generate from token-id prompts; returns the request outputs."""
    from vllm import SamplingParams
    from vllm.inputs import TokensPrompt
    sp = SamplingParams(max_tokens=max_tokens, min_tokens=max_tokens, ignore_eos=True, temperature=0.0,
                        detokenize=False, logprobs=logprobs)
    return llm.generate([TokensPrompt(prompt_token_ids=p) for p in prompts], sp, use_tqdm=False)


def vllm_model_cells(cfg: LlamaCfg, a: argparse.Namespace) -> Dict[str, Any]:
    """One model's bf16 cells: prefill = one max_tokens=1 request; decode step = (T(1+n) - T(1)) / n for B
    requests of ctx prompt tokens, both medians over reps."""
    d = vllm_config_dir(cfg, os.path.join(a.work, f"vllm_{cfg.name}"), 4096)
    llm = vllm_engine(d, max(a.ctx_len + a.llama_ntg + 16, max(a.prefill_lens) + 16))
    cell: Dict[str, Any] = {"prefill": {}, "decode": {}}
    for s in a.prefill_lens:
        ids = [list(range(1, s + 1))]

        def step():
            vllm_generate(llm, ids, 1)

        cell["prefill"][f"s{s}"] = cell_record(time_windows(step, lambda: None, a.warmup, 1, a.llama_reps))
        log(f"[VLLM] {cfg.name} bf16 prefill S={s}: {cell['prefill'][f's{s}']['ms']}")
    n = a.llama_ntg
    for b in a.decode_batches:
        prompts = [[1 + ((r * 977 + i * 13) % (cfg.vocab - 2)) for i in range(a.ctx_len)] for r in range(b)]
        for _ in range(2):
            vllm_generate(llm, prompts, 1 + n)
        win = []
        for _ in range(a.reps):
            t0 = time.perf_counter()
            vllm_generate(llm, prompts, 1)
            t1 = time.perf_counter()
            vllm_generate(llm, prompts, 1 + n)
            t2 = time.perf_counter()
            win.append(1000.0 * ((t2 - t1) - (t1 - t0)) / n)
        cell["decode"][f"b{b}"] = cell_record(win, {"n_depth": a.ctx_len, "n_gen": n})
        log(f"[VLLM] {cfg.name} bf16 decode B={b}: {cell['decode'][f'b{b}']['ms']}")
    del llm
    gc.collect()
    return cell


def vllm_bench(a: argparse.Namespace) -> Dict[str, Any]:
    """One vLLM trial; each model runs in its own process so every engine releases the GPU."""
    import importlib.metadata as md
    res: Dict[str, Any] = {"framework": "vllm", "versions": {"vllm": md.version("vllm"), "torch": md.version("torch")},
                           "runs": {}}
    models = a.models.split(",")
    if len(models) == 1:
        res["runs"][models[0]] = {"bf16": vllm_model_cells(MODELS[models[0]], a)}
        return res
    for m in models:
        out = os.path.join(a.work, f"vllm_{m}.json")
        argv = [sys.executable, os.path.abspath(__file__)] + [x for x in sys.argv[1:]]
        argv[argv.index("--models") + 1] = m
        argv[argv.index("--out-json") + 1] = out
        run_cmd(argv, timeout=3600)
        res["runs"].update(json.load(open(out))["runs"])
    return res


def vllm_fixture_dir(cfg: LlamaCfg, ws: Dict[str, np.ndarray], d: str) -> str:
    """Hugging Face safetensors checkpoint of the parity fixture (BF16, HF NeoX RoPE layout: no permutation)."""
    import torch
    from safetensors.torch import save_file
    vllm_config_dir(cfg, d, PARITY_MAXSEQ)

    def bf(x):
        return torch.from_numpy(np.ascontiguousarray(x, np.float32)).to(torch.bfloat16)

    t = {"model.embed_tokens.weight": bf(ws["tok_emb"]), "model.norm.weight": bf(ws["norm_w"]),
         "lm_head.weight": bf(ws["lm_head"])}
    for l in range(cfg.n_layers):
        p, h = f"l{l}.", f"model.layers.{l}."
        q = ws[p + "wqkv"]
        t[h + "self_attn.q_proj.weight"] = bf(q[:cfg.q_dim])
        t[h + "self_attn.k_proj.weight"] = bf(q[cfg.q_dim:cfg.q_dim + cfg.kv_dim])
        t[h + "self_attn.v_proj.weight"] = bf(q[cfg.q_dim + cfg.kv_dim:])
        t[h + "self_attn.o_proj.weight"] = bf(ws[p + "wo"])
        t[h + "mlp.gate_proj.weight"] = bf(ws[p + "wgu"][:cfg.ffn])
        t[h + "mlp.up_proj.weight"] = bf(ws[p + "wgu"][cfg.ffn:])
        t[h + "mlp.down_proj.weight"] = bf(ws[p + "wdown"])
        t[h + "input_layernorm.weight"] = bf(ws[p + "attn_norm"])
        t[h + "post_attention_layernorm.weight"] = bf(ws[p + "mlp_norm"])
    save_file(t, os.path.join(d, "model.safetensors"))
    return d


def vllm_rows(outs, vocab: int) -> np.ndarray:
    """Full-vocabulary log-softmax rows from vLLM logprobs (logprobs=V), centered so they compare with logits."""
    rows = []
    for o in outs:
        lp = o.outputs[0].logprobs[0]
        r = np.full(vocab, np.nan, np.float64)
        for tok, v in lp.items():
            r[int(tok)] = float(v.logprob)
        rows.append(r)
    return np.stack(rows)


def vllm_parity_case(a: argparse.Namespace, cfg: LlamaCfg, ws: Dict[str, np.ndarray], has_ext: bool
                     ) -> Dict[str, np.ndarray]:
    """bf16 parity: each row is the next-token distribution after the same token prefix Alien-ML decoded."""
    d = vllm_fixture_dir(cfg, ws, os.path.join(a.work, f"vllmpar_{cfg.name}"))
    llm = vllm_engine(d, PARITY_MAXSEQ, cfg.vocab, "auto")
    pr = parity_prompts()
    outs = {"prefill16": vllm_rows(vllm_generate(llm, [pr["p16"]], 1, cfg.vocab), cfg.vocab)}
    pref = [pr["p16"] + pr["dec"][:j + 1] for j in range(PARITY_NDEC)]
    outs["decode8"] = vllm_rows(vllm_generate(llm, pref, 1, cfg.vocab), cfg.vocab)
    if has_ext:
        outs["prefill128"] = vllm_rows(vllm_generate(llm, [pr["p128"]], 1, cfg.vocab), cfg.vocab)
        b8 = [pr["b8"][b] + [pr["b8_dec"][b]] for b in range(8)]
        outs["b8_decode"] = vllm_rows(vllm_generate(llm, b8, 1, cfg.vocab), cfg.vocab)
    del llm
    gc.collect()
    shutil.rmtree(d, ignore_errors=True)
    return outs


# ---------------------------------------------------------------------------
# Parity driver (all frameworks)
# ---------------------------------------------------------------------------

def run_parity(a: argparse.Namespace, fw: str) -> Dict[str, Any]:
    """Runs one framework over the parity suite and gates it against Alien-ML's logits."""
    res: Dict[str, Any] = {"framework": fw, "cases": {}, "all_ok": True}
    exe = llama_parity_driver(a) if fw == "llamacpp" else ""
    if fw == "jax":
        jax, _, _ = jax_mods()
        jax.config.update("jax_default_matmul_precision", "highest")
    for cname, modes, has_ext in PARITY_SUITE:
        cfg = PARITY_MODELS[cname]
        cdir = os.path.join(a.parity_dir, cname)
        ws = load_fixture(cfg, cdir)
        res["cases"][cname] = {}
        for mode in modes:
            if fw in ("jax", "onnxruntime") and mode not in ("bf16", "f32"):
                continue
            if (fw == "llamacpp" and mode == "f32") or (fw == "vllm" and mode != "bf16"):
                continue
            if fw == "jax":
                outs = jax_parity_case(cfg, ws, mode, has_ext)
            elif fw == "onnxruntime":
                outs = ort_parity_case(cfg, ws, mode, has_ext, a.work)
            elif fw == "vllm":
                outs = vllm_parity_case(a, cfg, ws, has_ext)
            else:
                outs = llama_parity_case(a, exe, cfg, ws, mode)
            rec = check_case_outputs(cdir, cfg, mode, outs, has_ext, centered=fw == "vllm")
            res["cases"][cname][mode] = rec
            res["all_ok"] = res["all_ok"] and rec["ok"]
            mins = {p: e.get("vs_alien", {}).get("min_cosine") for p, e in rec["parts"].items()}
            log(f"[PARITY {fw}] {cname} {mode}: ok={rec['ok']} min_cos={mins}")
        del ws
        gc.collect()
    return res


def log(msg: str) -> None:
    """Timestamped progress line on stderr."""
    print(f"[{datetime.datetime.now().strftime('%H:%M:%S')}] {msg}", file=sys.stderr, flush=True)


# ---------------------------------------------------------------------------
# Scorecard (--mode merge)
# ---------------------------------------------------------------------------

# Host / internal identifiers that must never reach the public results file (split so this source never
# matches its own scan).
_BANNED_TERMS = ["face" "book", "dev" "vm", r"\+" "fb", "pg" "509", "ben" "to", "yar" "iv", "fb" "code",
                 "fb" "source", "/ho" "me/", r"clang\." "par", "platform" "010", "meta tele" "metry"]
BANNED_RE = re.compile("|".join(_BANNED_TERMS), re.IGNORECASE)


def deep_update(dst: Dict[str, Any], src: Dict[str, Any]) -> Dict[str, Any]:
    """Recursively merges src into dst (per-model files of one trial combine into one tree). When both
    sides hold a timed cell (one trial run under several native configurations, e.g. XLA flag sets),
    the faster cell is kept and the other's latency is recorded under its configuration name."""
    for k, v in src.items():
        if isinstance(v, dict) and isinstance(dst.get(k), dict):
            if "ms" in v and "ms" in dst[k]:
                fast, slow = (v, dst[k]) if v["ms"] < dst[k]["ms"] else (dst[k], v)
                configs = dict(dst[k].get("configs", {}))
                configs.update(v.get("configs", {}))
                for c in (v, dst[k]):
                    configs[str(c.get("config", "default"))] = c["ms"]
                dst[k] = dict(fast)
                dst[k]["configs"] = configs
            else:
                deep_update(dst[k], v)
        else:
            dst[k] = v
    return dst


def load_trials(spec: str) -> List[Dict[str, Any]]:
    """';'-separated trials, each a '+'-joined list of JSON files merged into one trial."""
    trials = []
    for grp in [g for g in spec.split(";") if g.strip()]:
        t: Dict[str, Any] = {}
        for f in [x for x in grp.split("+") if x.strip()]:
            deep_update(t, json.load(open(f.strip())))
        trials.append(t)
    return trials


def alien_value(run: Dict[str, Any], m: str, prec: str, phase: str, c: str) -> Optional[float]:
    """Alien-ML trial value: CUDA-graph back-to-back mean (prefill) or decode step ms."""
    try:
        cell = run["runs"][m][prec][phase][c]
    except KeyError:
        return None
    v = cell.get("cudagraph_gpu_ms", cell.get("step_ms"))
    return float(v) if v is not None else None


def fw_value(run: Dict[str, Any], m: str, prec: str, phase: str, c: str) -> Optional[Dict[str, Any]]:
    """Framework trial cell (ms + variant) or None."""
    try:
        cell = run["runs"][m][prec][phase][c]
    except KeyError:
        return None
    return cell if "ms" in cell else None


def classify(aln_ms: float, fw_ms: float) -> str:
    """'alien' when the framework is >3% slower, 'framework' when it is >3% faster, else 'tie'."""
    if fw_ms > aln_ms * (1.0 + TIE_PCT / 100.0):
        return "alien"
    if aln_ms > fw_ms * (1.0 + TIE_PCT / 100.0):
        return "framework"
    return "tie"


def cell_metrics(cfg: LlamaCfg, prec: str, phase: str, c: str, ms: float, ctx: int) -> Dict[str, float]:
    """Throughput, TF/s and (decode) algorithmic HBM GB/s for a median latency."""
    peak = A100_FP32_PEAK_TFLOPS if prec == "f32" else A100_TC_BF16_PEAK_TFLOPS
    n = int(c[1:])
    if phase == "prefill":
        tf = prefill_flops(cfg, n) / (ms * 1e9)
        return {"tok_s": round(n * 1000.0 / ms, 1), "tflops": round(tf, 2), "tc_pct": round(100 * tf / peak, 2)}
    tf = decode_flops(cfg, n, ctx) / (ms * 1e9)
    bw = decode_bytes(cfg, prec, n, ctx) / (ms * 1e6)
    return {"tok_s": round(n * 1000.0 / ms, 1), "tflops": round(tf, 3), "hbm_gbs": round(bw, 1),
            "hbm_pct": round(100 * bw / A100_HBM_PEAK_GBS, 2)}


def build_cells(aln: List[Dict[str, Any]], fws: Dict[str, List[Dict[str, Any]]], ctx: int) -> List[Dict[str, Any]]:
    """Every (model, precision, phase, shape) cell Alien-ML measured, with each framework that ran it."""
    cells = []
    for m, cfg in MODELS.items():
        for prec in PREC_ALL:
            for phase, keys in (("prefill", ("s128", "s512")), ("decode", ("b1", "b8", "b32"))):
                for c in keys:
                    av = [alien_value(r, m, prec, phase, c) for r in aln]
                    if any(v is None for v in av) or not av:
                        continue
                    rec: Dict[str, Any] = {"model": m, "precision": prec, "phase": phase, "cell": c,
                                           "alien": agg(av), "frameworks": {}}
                    rec["alien"].update(cell_metrics(cfg, prec, phase, c, rec["alien"]["median_ms"], ctx))
                    for fw, trials in fws.items():
                        fv = [fw_value(r, m, prec, phase, c) for r in trials]
                        if not trials or any(v is None for v in fv):
                            continue
                        e = agg([v["ms"] for v in fv])
                        pooled = [w for v in fv for w in v.get("windows_ms", [v["ms"]])]
                        e["p95_windows_ms"] = round(percentile(pooled, 95.0), 4)
                        e["variant"] = sorted({str(v.get("variant", "default")) for v in fv})
                        e["config"] = sorted({str(v.get("config", "default")) for v in fv})
                        e.update(cell_metrics(cfg, prec, phase, c, e["median_ms"], ctx))
                        e["alien_speedup"] = round(e["median_ms"] / rec["alien"]["median_ms"], 3)
                        e["winner"] = classify(rec["alien"]["median_ms"], e["median_ms"])
                        rec["frameworks"][fw] = e
                    cells.append(rec)
    return cells


def scorecard(cells: List[Dict[str, Any]]) -> Dict[str, Any]:
    """Wins / ties / losses per framework and the full list of losing cells."""
    sc: Dict[str, Any] = {}
    losses = []
    for rec in cells:
        for fw, e in rec["frameworks"].items():
            s = sc.setdefault(fw, {"cells": 0, "alien_wins": 0, "ties": 0, "framework_wins": 0,
                                   "geomean_alien_speedup": 0.0, "_logs": []})
            s["cells"] += 1
            s["_logs"].append(math.log(e["alien_speedup"]))
            s[{"alien": "alien_wins", "tie": "ties", "framework": "framework_wins"}[e["winner"]]] += 1
            if e["winner"] == "framework":
                losses.append({"framework": fw, "model": rec["model"], "precision": rec["precision"],
                               "phase": rec["phase"], "cell": rec["cell"], "alien_ms": rec["alien"]["median_ms"],
                               "framework_ms": e["median_ms"], "framework_variant": e["variant"],
                               "alien_slower_pct": round(100.0 * (rec["alien"]["median_ms"] / e["median_ms"] - 1), 2)})
    for s in sc.values():
        s["geomean_alien_speedup"] = round(math.exp(sum(s["_logs"]) / len(s["_logs"])), 3) if s["_logs"] else 0.0
        del s["_logs"]
    return {"per_framework": sc, "framework_win_cells": losses}


def parity_summary(paths: List[str], pt_parity: str) -> Dict[str, Any]:
    """Collects per-framework parity records (and Alien-ML vs PyTorch, when given)."""
    out: Dict[str, Any] = {"cosine_gate_f32": 0.9999, "cosine_gate_bf16_quant": 0.999, "frameworks": {}}
    ok = True
    for p in paths:
        r = json.load(open(p))
        out["frameworks"][r["framework"]] = r
        ok = ok and bool(r.get("all_ok"))
    if pt_parity:
        r = json.load(open(pt_parity))
        out["alien_vs_pytorch_reference"] = {"all_ok": r.get("all_ok"), "checked_cases": r.get("checked_cases"),
                                             "cases": r.get("cases")}
        ok = ok and bool(r.get("all_ok"))
    out["all_ok"] = ok and bool(paths)
    return out


def script_hashes() -> Dict[str, str]:
    """SHA-256 of this harness and its Alien orchestrator."""
    here = os.path.dirname(os.path.abspath(__file__))
    out = {}
    for f in ("bench_a100_oss_frameworks.py", "bench_a100_oss_frameworks.aln", "../bench_a100_pt_vs_aln_infer.aln"):
        p = os.path.join(here, f)
        if os.path.exists(p):
            out[os.path.basename(f)] = hashlib.sha256(open(p, "rb").read()).hexdigest()
    return out


def scrub(obj: Any) -> Any:
    """Normalizes board aliases and drops strings that would leak host details into a public file."""
    if isinstance(obj, dict):
        return {k: scrub(v) for k, v in obj.items()}
    if isinstance(obj, list):
        return [scrub(v) for v in obj]
    if isinstance(obj, str):
        s = re.sub(r"NVIDIA PG\d+-\d+", GPU_NAME, obj)
        s = re.sub(r"\+" + "f" + r"b\w*", "", s)  # local-version vendor tags
        return "<redacted>" if BANNED_RE.search(s) else s
    return obj


def git_commit() -> str:
    """HEAD commit of the checkout this harness lives in, or 'unknown'."""
    try:
        here = os.path.dirname(os.path.abspath(__file__))
        return run_cmd(["git", "-C", here, "rev-parse", "HEAD"], timeout=60).strip()
    except Exception:
        return "unknown"


def merge(a: argparse.Namespace) -> Dict[str, Any]:
    """Builds results_a100_oss_frameworks.json from Alien-ML runs, framework trials and parity."""
    aln = load_trials(a.aln_runs)
    fws = {fw: load_trials(getattr(a, f"{fw}_runs")) for fw in FRAMEWORKS if getattr(a, f"{fw}_runs")}
    if len(aln) < a.min_trials or any(len(t) < a.min_trials for t in fws.values()):
        raise SystemExit(f"merge: need >= {a.min_trials} trials per engine (alien={len(aln)}, "
                         f"{ {k: len(v) for k, v in fws.items()} })")
    handles = [int(r.get("active_handles_end", -1)) for r in aln]
    if any(h != 0 for h in handles):
        raise SystemExit(f"merge: Alien-ML active_handles_end != 0: {handles}")
    par = parity_summary([p for p in a.parity_jsons.split(",") if p], a.pt_parity_json)
    if not par["all_ok"] and not a.allow_parity_fail:
        raise SystemExit("merge: parity gate failed; refusing to publish timings")
    cells = build_cells(aln, fws, a.ctx_len)
    versions = {fw: t[0].get("versions", {}) for fw, t in fws.items()}
    out = {
        "schema_version": 1,
        "suite": "a100_oss_gpu_frameworks_vs_alien_ml",
        "provenance": {
            "generated_by": "bench/ml/a100/bench_a100_oss_frameworks.py --mode merge",
            "date_utc": datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
            "git_commit": a.git_commit or git_commit(),
            "script_sha256": script_hashes(),
            "host": "a100-80gb",
            "reproduce": "./bench/ml/a100/bench_a100_oss_frameworks.aln --steps parity,bench,merge (interpreters, llama.cpp "
                         "build, GPU and lock flags in its header); each harness mode is also runnable on its own",
            "trials_per_engine": {"alien_ml": len(aln), **{k: len(v) for k, v in fws.items()}},
            "decode_kv_depth": a.ctx_len,
            "tie_rule": f"winner='tie' unless one side's 3-trial median is more than {TIE_PCT}% faster",
            "timing_protocol": {
                "alien_ml": "CUDA-event pair around N back-to-back CUDA Graph replays / N (bench_a100_pt_vs_aln_infer.aln)",
                "jax": "jax.jit step dispatched N times back-to-back, one block_until_ready per window, median of windows",
                "onnxruntime": "run_with_iobinding replays (CUDA graph per shape, no per-run EP sync), one sync per window",
                "llamacpp": "llama-bench / llama-batched-bench wall time per test (tools' own protocol)",
                "vllm": "LLM.generate wall time (V1 engine, CUDA graphs): prefill = one max_tokens=1 request; decode "
                        "step = (T(1+n) - T(1)) / n for B requests with 512-token prompts (engine scheduling included)",
                "statistics": "median / p95 / min / max over independent trial processes (warmup excluded)",
            },
            "notes": [
                "Decode cells write one new token per row at KV depth 512 and attend 513 keys (Alien-ML, JAX, ONNX "
                "Runtime); llama.cpp's tools time n_gen tokens starting at depth 512, so they attend 513..512+n_gen.",
                "llama.cpp keeps separate Q/K/V and gate/up projections (its native GGUF layout); Q8_0 / Q4_0 GGUFs keep "
                "token_embd and output in F16 to match Alien-ML's W8A16 / W4A16 bytes; 16-bit cells keep the faster of "
                "F16 and BF16.",
                "ONNX Runtime uses the com.microsoft GroupQueryAttention contrib op (the onnxruntime-genai CUDA path); "
                "it has no FP32 CUDA kernel, so ORT FP32 runs prefill only, through standard-op attention.",
                "Alien-ML's decode step also runs on-device greedy argmax over the vocabulary; the framework decode "
                "steps return logits only (see gap_diagnosis).",
                "Alien-ML runs in its declared static-weight inference mode (ALIEN_ML_STATIC_WEIGHTS=1, weights are "
                "never written after loading): FP32 GEMMs with M > 8 (prefill and decode B=32) may keep a K-major copy "
                "of a weight when the NN kernel times faster (the [K, N] layout JAX uses natively), at up to 2x the FP32 "
                "linear-weight memory; parity runs in the same mode.",
                "vLLM parity compares mean-centered log-softmax rows (vLLM exposes full-vocabulary log-probs, not "
                "logits) and runs BF16 only.",
            ],
        },
        "hardware": {"gpu": GPU_NAME, "vram_gib": 80, "compute_cap": "8.0", "hbm2e_peak_gbs": A100_HBM_PEAK_GBS,
                     "bf16_tc_peak_tflops": A100_TC_BF16_PEAK_TFLOPS, "fp32_peak_tflops": A100_FP32_PEAK_TFLOPS},
        "software": {"cuda_driver_version": a.driver or driver_version(), "frameworks": versions},
        "models": {m: {"d": c.d, "L": c.n_layers, "H": c.n_heads, "KV": c.n_kv_heads, "Dh": c.dh, "FFN": c.ffn,
                       "V": c.vocab, "tied_lm_head": c.tied} for m, c in MODELS.items()},
        "parity": par,
        "active_handles_per_alien_run": handles,
        "scorecard": scorecard(cells),
        "cells": cells,
        "gap_diagnosis": json.load(open(a.diagnosis_json)) if a.diagnosis_json else {},
    }
    out = scrub(out)
    txt = json.dumps(out)
    hit = BANNED_RE.search(txt)
    if hit:
        raise SystemExit(f"merge: hygiene violation in output: {hit.group(0)!r}")
    return out


def print_scorecard(res: Dict[str, Any]) -> None:
    """Human-readable scorecard on stderr."""
    for fw, s in res["scorecard"]["per_framework"].items():
        log(f"[SCORE] {fw}: {s['alien_wins']} Alien wins / {s['ties']} ties / {s['framework_wins']} framework wins "
            f"of {s['cells']} cells (geomean Alien speedup {s['geomean_alien_speedup']}x)")
    for l in res["scorecard"]["framework_win_cells"]:
        log(f"[LOSS] {l['framework']} {l['model']} {l['precision']} {l['phase']} {l['cell']}: "
            f"alien {l['alien_ms']} ms vs {l['framework_ms']} ms (+{l['alien_slower_pct']}%)")


def parse_args() -> argparse.Namespace:
    """Command-line interface."""
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--mode", required=True, choices=["jax-bench", "ort-bench", "llamacpp-bench", "vllm-bench",
                                                      "jax-parity", "ort-parity", "llamacpp-parity", "vllm-parity",
                                                      "merge"])
    ap.add_argument("--models", default="llama3_1b,llama3_3b,llama3_8b")
    ap.add_argument("--dtypes", default="bf16,f32,w8a16,w4a16")
    ap.add_argument("--prefill-lens", default="128,512")
    ap.add_argument("--decode-batches", default="1,8,32")
    ap.add_argument("--ctx-len", type=int, default=512)
    ap.add_argument("--warmup", type=int, default=5)
    ap.add_argument("--iters", type=int, default=20)
    ap.add_argument("--reps", type=int, default=5)
    ap.add_argument("--seed", type=int, default=0)
    ap.add_argument("--work", default="./oss_work")
    ap.add_argument("--parity-dir", default="./parity_tmp")
    ap.add_argument("--llama-cpp", default="", help="llama.cpp checkout with a CUDA build in build/")
    ap.add_argument("--llama-ntg", type=int, default=16, help="decode tokens per llama.cpp test")
    ap.add_argument("--llama-reps", type=int, default=30, help="llama-bench repetitions per test (median kept)")
    ap.add_argument("--keep-gguf", action="store_true")
    ap.add_argument("--out-json", default="")
    ap.add_argument("--aln-runs", default="", help="';'-separated Alien-ML trials, '+'-joined files per trial")
    for fw in FRAMEWORKS:
        ap.add_argument(f"--{fw}-runs", default="", help=f"';'-separated {fw} trials ('+'-joined files)")
    ap.add_argument("--parity-jsons", default="", help="','-separated framework parity JSONs")
    ap.add_argument("--pt-parity-json", default="", help="bench_a100_pt_infer.py --mode check-parity output")
    ap.add_argument("--diagnosis-json", default="")
    ap.add_argument("--min-trials", type=int, default=3)
    ap.add_argument("--allow-parity-fail", action="store_true")
    ap.add_argument("--git-commit", default="")
    ap.add_argument("--driver", default="")
    a = ap.parse_args()
    a.prefill_lens = [int(x) for x in a.prefill_lens.split(",") if x]
    a.decode_batches = [int(x) for x in a.decode_batches.split(",") if x]
    return a


def main() -> int:
    """Dispatches one mode; benchmark and parity modes write --out-json."""
    a = parse_args()
    os.makedirs(a.work, exist_ok=True)
    if a.mode == "merge":
        res = merge(a)
        print_scorecard(res)
    elif a.mode.endswith("-bench"):
        fn = {"jax-bench": jax_bench, "ort-bench": ort_bench, "llamacpp-bench": llama_bench,
              "vllm-bench": vllm_bench}[a.mode]
        res = fn(a)
        res["ctx_len"] = a.ctx_len
        res["gpu"] = GPU_NAME
    else:
        fw = {"jax-parity": "jax", "ort-parity": "onnxruntime", "llamacpp-parity": "llamacpp",
              "vllm-parity": "vllm"}[a.mode]
        res = run_parity(a, fw)
    if a.out_json:
        write_json(a.out_json, res)
        log(f"wrote {a.out_json}")
    if a.mode.endswith("-parity") and not res.get("all_ok"):
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
