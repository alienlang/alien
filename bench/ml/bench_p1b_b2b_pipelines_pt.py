#!/usr/bin/env python3
"""Dual-Arch (A100 sm_80 + H100 sm_90) Pure-Alien Tier P1-B Batch 2B Pipeline Benchmark & Live Parity Suite.

Covers all 15 composed E2E and fullstack cells across 3 suites:
  - recsys_e2e (5 cells: 4-module PLE -> 2L DCN-v2 -> Listwise Self-Attn -> Masked BCE)
  - recsys_fullstack (5 cells: 6-module 26-table EmbeddingBag + PLE -> 2L DCN-v2 -> Listwise Self-Attn -> 8x6 MMoE -> Masked BCE)
  - recsys_fullstack_v2 (5 cells: 9-module 26-table EmbeddingBag + PLE -> 2L DCN-v2 -> Causal HSTU+RAB -> Fused RMSNorm+SiLU -> Packed SwiGLU -> 8x6 MMoE -> Masked BCE -> Fused AdamW)

Shares exact deterministic non-constant binary inputs between Alien and PyTorch eager CUDA Graphs
(without torch.compile; using stride-8-aligned fused aten._scaled_dot_product_efficient_attention
on recsys_e2e and recsys_fullstack with zero math fallback), verifies whole-tensor float64 rel-L2
parity on all output tensors directly from post-replay zeroed-buffer CUDA-Graph outputs, and
computes 1000-sample bootstrap 95% CIs on paired 15x20 queued async CUDA-event replay timings.
"""

import argparse
import datetime
import hashlib
import json
import math
import os
import re
import subprocess
import sys
import tempfile
from pathlib import Path
from typing import Any, Dict, List, Optional, Tuple

import numpy as np
import torch
import torch.nn.functional as F

torch.backends.cuda.matmul.allow_tf32 = False
torch.backends.cudnn.allow_tf32 = False

DT_BF16 = torch.bfloat16
DT_F32 = torch.float32

_SHA256_RE = re.compile(r"\A[0-9a-f]{64}\Z")

CANONICAL_SOURCE_FILES = frozenset({
    "lib/ml/cuda_recsys_sparse_emb.aln",
    "lib/ml/cuda_ple.aln",
    "lib/ml/cuda_recsys_cross.aln",
    "lib/ml/cuda_listwise_attn.aln",
    "lib/ml/cuda_listwise_attn_tc.aln",
    "lib/ml/cuda_recsys_hstu.aln",
    "lib/ml/cuda_recsys_fused_ln.aln",
    "lib/ml/cuda_fused_swiglu.aln",
    "lib/ml/cuda_recsys_mmoe.aln",
    "lib/ml/cuda_recsys_loss.aln",
    "lib/ml/cuda_recsys_adamw_fused.aln",
})

CANONICAL_CLOSURE_FILES = frozenset(set(CANONICAL_SOURCE_FILES) | {
    "bench/ml/bench_p1b_b2b_pipelines_pure_aln.aln",
    "bench/ml/bench_p1b_b2b_pipelines_pt.py",
    "bench/ml/test_p1b_b2b_pure_aln_cert.aln",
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
    "bench_p1b_b2b_pipelines_pure_aln",
    "test_p1b_b2b_pure_aln_cert",
})

CELLS = [
    # Suite 1: recsys_e2e (5 cells)
    ("recsys_e2e", "serve_b16_l20_t8_bf16",  16,  20, False),
    ("recsys_e2e", "serve_b64_l20_t8_bf16",  64,  20, False),
    ("recsys_e2e", "serve_b256_l20_t8_bf16", 256, 20, False),
    ("recsys_e2e", "train_b256_l20_t8_bf16", 256, 20, True),
    ("recsys_e2e", "train_b512_l20_t8_bf16", 512, 20, True),
    # Suite 2: recsys_fullstack (5 cells)
    ("recsys_fullstack", "fullstack_serve_b16_l20_t26_mmoe8",  16,  20, False),
    ("recsys_fullstack", "fullstack_serve_b64_l20_t26_mmoe8",  64,  20, False),
    ("recsys_fullstack", "fullstack_serve_b256_l20_t26_mmoe8", 256, 20, False),
    ("recsys_fullstack", "fullstack_train_b128_l20_t26_mmoe8", 128, 20, True),
    ("recsys_fullstack", "fullstack_train_b256_l20_t26_mmoe8", 256, 20, True),
    # Suite 3: recsys_fullstack_v2 (5 cells)
    ("recsys_fullstack_v2", "fullstack_v2_serve_b16_l64_hstu_swiglu",  16,  64, False),
    ("recsys_fullstack_v2", "fullstack_v2_serve_b64_l64_hstu_swiglu",  64,  64, False),
    ("recsys_fullstack_v2", "fullstack_v2_serve_b128_l64_hstu_swiglu", 128, 64, False),
    ("recsys_fullstack_v2", "fullstack_v2_train_b32_l64_hstu_adamw",   32,  64, True),
    ("recsys_fullstack_v2", "fullstack_v2_train_b64_l64_hstu_adamw",   64,  64, True),
]


def _sha256_file(path: Path) -> str:
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def _sha256_str(s: str) -> str:
    return hashlib.sha256(s.encode("utf-8")).hexdigest()


def _check_digest_str(label: str, val: Any) -> str:
    if not isinstance(val, str) or not _SHA256_RE.fullmatch(val):
        raise RuntimeError(f"Manifest integrity error: invalid SHA-256 for {label}: {val!r}")
    return val


def _dump_tensor(t: torch.Tensor, path: Path) -> None:
    arr = t.detach().contiguous().cpu()
    if arr.dtype == torch.bfloat16:
        raw = arr.view(torch.uint16).numpy().tobytes()
    else:
        raw = arr.numpy().tobytes()
    path.write_bytes(raw)


def _load_tensor(path: Path, shape: Tuple[int, ...], dt: torch.dtype) -> torch.Tensor:
    raw = path.read_bytes()
    if dt == torch.bfloat16:
        arr = np.frombuffer(raw, dtype=np.uint16).copy()
        return torch.from_numpy(arr).view(torch.bfloat16).reshape(shape)
    if dt == torch.float32:
        arr = np.frombuffer(raw, dtype=np.float32).copy()
        return torch.from_numpy(arr).reshape(shape)
    if dt == torch.float64:
        arr = np.frombuffer(raw, dtype=np.float64).copy()
        return torch.from_numpy(arr).reshape(shape)
    raise ValueError(f"Unsupported dtype: {dt}")


def _rel_l2_f64(a: torch.Tensor, ref: torch.Tensor) -> Tuple[float, float]:
    af = a.detach().cpu().to(torch.float64).reshape(-1)
    rf = ref.detach().cpu().to(torch.float64).reshape(-1)
    if af.shape != rf.shape:
        raise RuntimeError(f"Shape mismatch: alien={tuple(af.shape)} vs pt={tuple(rf.shape)}")
    if not (torch.isfinite(af).all() and torch.isfinite(rf).all()):
        raise RuntimeError("Non-finite value detected in parity tensor")
    diff = af - rf
    dn = float(torch.linalg.vector_norm(diff).item())
    rn = float(torch.linalg.vector_norm(rf).item())
    max_abs = float(diff.abs().max().item()) if diff.numel() > 0 else 0.0
    rel = dn / max(rn, 1e-12)
    return rel, max_abs


def _bootstrap_ci(alien_us: List[float], pt_us: List[float], n_boot: int = 1000, seed: int = 20261220) -> Tuple[float, float, float]:
    a = np.asarray(alien_us, dtype=np.float64)
    p = np.asarray(pt_us, dtype=np.float64)
    med_a = float(np.median(a))
    med_p = float(np.median(p))
    sp = med_p / med_a
    rng = np.random.default_rng(seed)
    na, np_ = len(a), len(p)
    ia = rng.integers(0, na, size=(n_boot, na))
    ip = rng.integers(0, np_, size=(n_boot, np_))
    ratios = np.median(p[ip], axis=1) / np.median(a[ia], axis=1)
    lo, hi = np.percentile(ratios, [2.5, 97.5])
    return sp, float(lo), float(hi)


def _verdict(lo: float, hi: float) -> str:
    if lo > 1.0:
        return "WIN"
    if hi < 1.0:
        return "ACTIVE_WIP"
    return "TIE"


def _det_w(shape: Tuple[int, ...], gen: torch.Generator, dt: torch.dtype, scale: float = 0.05,
           requires_grad: bool = False, bias: float = 0.0) -> torch.Tensor:
    vals = (torch.randn(shape, device="cuda", generator=gen) * scale + bias).to(dt)
    return vals.detach().requires_grad_(requires_grad)


def _fused_sdpa_aligned(q: torch.Tensor, k: torch.Tensor, v: torch.Tensor,
                        amask: torch.Tensor, dh: int) -> torch.Tensor:
    # Pre-built stride-8-aligned additive mask view [B, H, L, L] so
    # aten._scaled_dot_product_efficient_attention runs fused on all seq lengths (including l_seq=20)
    # with zero math SDPA fallback and zero per-step mask-fill overhead inside the CUDA Graph.
    out, _lse, _seed, _off = torch.ops.aten._scaled_dot_product_efficient_attention(
        q, k, v, amask, True, 0.0, False, scale=dh ** -0.5
    )
    return out


def _shim_env(rt_bin: str, shim_dir: Path) -> Dict[str, str]:
    shim_dir.mkdir(parents=True, exist_ok=True)
    wanted = ("libcuda.so", "libcublasLt.so", "libcublas.so", "libnvidia-ptxjitcompiler.so")
    search_dirs: List[str] = []
    try:
        for line in Path("/proc/self/maps").read_text().splitlines():
            tok = line.split()[-1]
            if tok.startswith("/") and any(w in tok for w in wanted):
                d = str(Path(tok).parent)
                if d not in search_dirs:
                    search_dirs.append(d)
    except Exception:
        pass
    for fallback in ("/usr/local/cuda/lib64", "/usr/local/nvidia/lib64", "/usr/lib64/nvidia", "/usr/lib64"):
        if os.path.isdir(fallback) and fallback not in search_dirs:
            search_dirs.append(fallback)
    for d in os.environ.get("LD_LIBRARY_PATH", "").split(":"):
        if d and os.path.isdir(d) and d not in search_dirs:
            search_dirs.append(d)
    for d in search_dirs:
        for fn in os.listdir(d):
            if any(fn.startswith(w) for w in wanted):
                dst = shim_dir / fn
                if not dst.exists():
                    try:
                        os.symlink(os.path.join(d, fn), dst)
                    except OSError:
                        pass
    env = dict(os.environ)
    env["ALIEN_ML_RT_BIN"] = rt_bin
    env["ALIEN_ML_PLAN_CG_PATCH"] = "1"
    env["ALIEN_ML_LT_TUNE_MIN_HITS"] = "1"
    env["LD_LIBRARY_PATH"] = str(shim_dir)
    return env


def _verify_manifest(bins_dir: Path, runner_path: Path, mode: str = "auto") -> Dict[str, Any]:
    if mode not in ("auto", "checkout", "bundle"):
        raise ValueError(f"Unknown manifest verification mode: {mode}")
    mpath = bins_dir / "b2b_pipelines_manifest.json"
    if not mpath.is_file():
        raise RuntimeError(f"Missing manifest: {mpath}")
    m = json.loads(mpath.read_text())
    src_map = m.get("source_files")
    cls_map = m.get("closure_files")
    bin_map = m.get("binary_files")
    if not isinstance(src_map, dict) or set(src_map.keys()) != CANONICAL_SOURCE_FILES:
        raise RuntimeError("Manifest integrity error: source_files key set mismatch")
    if not isinstance(cls_map, dict) or set(cls_map.keys()) != CANONICAL_CLOSURE_FILES:
        raise RuntimeError("Manifest integrity error: closure_files key set mismatch")
    if not isinstance(bin_map, dict) or set(bin_map.keys()) != CANONICAL_BINARY_FILES:
        raise RuntimeError("Manifest integrity error: binary_files key set mismatch")
    for k, v in src_map.items():
        _check_digest_str(f"source_files[{k}]", v)
        if cls_map[k] != v:
            raise RuntimeError(f"Manifest integrity error: closure_files[{k}] != source_files[{k}]")
    for k, v in cls_map.items():
        _check_digest_str(f"closure_files[{k}]", v)
    for k, v in bin_map.items():
        _check_digest_str(f"binary_files[{k}]", v)

    src_agg = _sha256_str("".join(f"{k}:{src_map[k]}\n" for k in sorted(src_map)))
    cls_agg = _sha256_str("".join(f"{k}:{cls_map[k]}\n" for k in sorted(cls_map)))
    bin_agg = _sha256_str("".join(f"{k}:{bin_map[k]}\n" for k in sorted(bin_map)))
    if src_agg != _check_digest_str("source_manifest_sha256", m.get("source_manifest_sha256")):
        raise RuntimeError("Manifest integrity error: source_manifest_sha256 mismatch")
    if cls_agg != _check_digest_str("closure_manifest_sha256", m.get("closure_manifest_sha256")):
        raise RuntimeError("Manifest integrity error: closure_manifest_sha256 mismatch")
    if bin_agg != _check_digest_str("binary_manifest_sha256", m.get("binary_manifest_sha256")):
        raise RuntimeError("Manifest integrity error: binary_manifest_sha256 mismatch")

    live_runner = _sha256_file(runner_path)
    if live_runner != _check_digest_str("runner_sha256", m.get("runner_sha256")):
        raise RuntimeError(f"Manifest integrity error: runner_sha256 mismatch (live={live_runner})")
    if live_runner != cls_map["bench/ml/bench_p1b_b2b_pipelines_pt.py"]:
        raise RuntimeError("Manifest integrity error: runner_sha256 != closure_files entry")

    for bname, want in bin_map.items():
        bp = bins_dir / bname
        if not bp.is_file():
            raise RuntimeError(f"Manifest integrity error: missing binary {bp}")
        got = _sha256_file(bp)
        if got != want:
            raise RuntimeError(f"Manifest integrity error: binary {bname} mismatch (live={got} want={want})")

    repo_root = runner_path.resolve().parents[2]
    has_checkout = (repo_root / ".git").exists() or ((repo_root / "lib").is_dir() and (repo_root / "bench").is_dir())
    if mode == "checkout" and not has_checkout:
        raise RuntimeError(f"Manifest checkout verification requested, but checkout missing at {repo_root}")
    if has_checkout and mode in ("auto", "checkout"):
        for rel, want in cls_map.items():
            fp = _check_repo_path(repo_root, rel)
            if not fp.is_file():
                raise RuntimeError(f"Manifest integrity error: missing closure file {fp}")
            got = _sha256_file(fp)
            if got != want:
                raise RuntimeError(f"Manifest integrity error: {rel} drifted (live={got} want={want})")

    return {
        "source_manifest_sha256": src_agg,
        "closure_manifest_sha256": cls_agg,
        "binary_manifest_sha256": bin_agg,
        "runner_sha256": live_runner,
        "manifest_verified_mode": "checkout" if (has_checkout and mode != "bundle") else "bundle",
    }


def _time_cudagraph(step_fn, out_zero_fn, warmup: int, trials: int, reps: int) -> Tuple[List[float], Any]:
    s = torch.cuda.Stream()
    s.wait_stream(torch.cuda.current_stream())
    with torch.cuda.stream(s):
        for _ in range(3):
            step_fn()
    torch.cuda.current_stream().wait_stream(s)

    g = torch.cuda.CUDAGraph()
    with torch.cuda.graph(g):
        captured = step_fn()

    for _ in range(warmup):
        g.replay()
    torch.cuda.synchronize()

    ev0 = torch.cuda.Event(enable_timing=True)
    ev1 = torch.cuda.Event(enable_timing=True)
    samples: List[float] = []
    for _ in range(trials):
        ev0.record()
        for _ in range(reps):
            g.replay()
        ev1.record()
        ev1.synchronize()
        us = (ev0.elapsed_time(ev1) * 1000.0) / float(reps)
        if not (math.isfinite(us) and 0.0 < us < 1e12):
            raise RuntimeError(f"Invalid PyTorch CUDA event timing sample: {us}")
        samples.append(us)

    # Zero captured output buffers and execute one fresh replay for leak-free parity references.
    out_zero_fn(captured)
    g.replay()
    torch.cuda.synchronize()
    return samples, captured


def prepare_and_time_pt(suite: str, cell: str, b_req: int, l_seq: int, train: bool,
                        cdir: Path, warmup: int, trials: int, reps: int) -> Tuple[List[float], Dict[str, torch.Tensor], str]:
    cdir.mkdir(parents=True, exist_ok=True)
    n = b_req * l_seq
    d_raw, d_ple, rank, nh, dh, d_attn, nt = 48, 384, 64, 4, 64, 256, 8
    gen = torch.Generator(device="cuda").manual_seed(20261220 + (int(hashlib.sha256(cell.encode()).hexdigest()[:8], 16) % 100000))

    x_raw = (torch.rand((n, d_raw), device="cuda", generator=gen) * 0.9 + 0.05).to(DT_BF16)
    col_idx = (torch.arange(d_ple, device="cuda", dtype=torch.int32) % d_raw)
    col_idx_l = col_idx.to(torch.long)
    bin_lo = torch.zeros((d_ple,), device="cuda", dtype=DT_F32)
    bin_iw = torch.ones((d_ple,), device="cuda", dtype=DT_F32)

    u0 = _det_w((d_ple, rank), gen, DT_BF16, 0.06, train)
    v0 = _det_w((rank, d_ple), gen, DT_BF16, 0.06, train)
    b0 = _det_w((d_ple,), gen, DT_BF16, 0.05, train, bias=0.02)
    u1 = _det_w((d_ple, rank), gen, DT_BF16, 0.06, train)
    v1 = _det_w((rank, d_ple), gen, DT_BF16, 0.06, train)
    b1 = _det_w((d_ple,), gen, DT_BF16, 0.05, train, bias=0.02)
    wq = _det_w((d_ple, d_attn), gen, DT_BF16, 0.06, train)
    wk = _det_w((d_ple, d_attn), gen, DT_BF16, 0.06, train)
    wv = _det_w((d_ple, d_attn), gen, DT_BF16, 0.06, train)

    _dump_tensor(x_raw, cdir / "x_raw.bin")
    _dump_tensor(col_idx, cdir / "col_idx.bin")
    _dump_tensor(bin_lo, cdir / "bin_lo.bin")
    _dump_tensor(bin_iw, cdir / "bin_iw.bin")
    for nm, t in [("u0", u0), ("v0", v0), ("b0", b0), ("u1", u1), ("v1", v1), ("b1", b1),
                  ("wq", wq), ("wk", wk), ("wv", wv)]:
        _dump_tensor(t, cdir / f"{nm}.bin")

    if train:
        y = (torch.rand((n, nt), device="cuda", generator=gen) > 0.65).to(DT_BF16)
        rw = (0.5 + torch.rand((n,), device="cuda", generator=gen)).to(DT_F32)
        tw = (0.5 + torch.rand((nt,), device="cuda", generator=gen)).to(DT_F32)
        _dump_tensor(y, cdir / "y.bin")
        _dump_tensor(rw, cdir / "rw.bin")
        _dump_tensor(tw, cdir / "tw.bin")
    else:
        y = rw = tw = None

    # ---- Suite 1: recsys_e2e ----
    if suite == "recsys_e2e":
        wh = _det_w((d_attn, nt), gen, DT_BF16, 0.08, train)
        _dump_tensor(wh, cdir / "wh.bin")
        bi = torch.arange(b_req, device="cuda")[:, None]
        ki = torch.arange(l_seq, device="cuda")[None, :]
        valid_k = (l_seq // 4) + ((bi * 17) % ((l_seq * 3) // 4 + 1))
        m_raw = (ki < valid_k).to(DT_F32)
        _dump_tensor(m_raw, cdir / "mask.bin")
        lk_pad = ((l_seq + 7) // 8) * 8
        am_buf = torch.empty((b_req, lk_pad), device="cuda", dtype=DT_BF16)
        torch.where(m_raw > 0.0,
                    torch.tensor(0.0, device="cuda", dtype=DT_BF16),
                    torch.tensor(float("-inf"), device="cuda", dtype=DT_BF16),
                    out=am_buf[:, :l_seq])
        amask = am_buf[:, :l_seq].view(b_req, 1, 1, l_seq).expand(b_req, nh, l_seq, l_seq)
        params = (wh, wq, wk, wv, u0, v0, b0, u1, v1, b1)
        out_names = ("loss", "d_wh", "d_wq", "d_wk", "d_wv", "d_u0", "d_v0", "d_b0", "d_u1", "d_v1", "d_b1")

        def step_e2e():
            gathered = x_raw.index_select(1, col_idx_l).float()
            x0 = (((gathered - bin_lo) * bin_iw).clamp_(0.0, 1.0) - 0.5).to(DT_BF16)
            x1 = x0 * ((x0 @ u0) @ v0 + b0) + x0
            x2 = x0 * ((x1 @ u1) @ v1 + b1) + x1
            q = (x2 @ wq).view(b_req, l_seq, nh, dh).transpose(1, 2)
            k = (x2 @ wk).view(b_req, l_seq, nh, dh).transpose(1, 2)
            v = (x2 @ wv).view(b_req, l_seq, nh, dh).transpose(1, 2)
            ao = _fused_sdpa_aligned(q, k, v, amask, dh)
            logits = ao.transpose(1, 2).reshape(n, d_attn) @ wh
            if not train:
                return (logits,)
            zf = logits.float()
            yf = y.float()
            w_loss = (F.binary_cross_entropy_with_logits(zf, yf, reduction="none") * rw.unsqueeze(1)).sum(dim=0)
            loss = (tw * (w_loss / rw.sum().clamp(min=1e-12))).sum().reshape(1)
            raw_sum = (tw * w_loss).sum()
            grads = torch.autograd.grad(raw_sum, params)
            return (loss,) + grads

        def zero_outs(tup):
            for t in tup:
                t.zero_()

        ctx = torch.enable_grad() if train else torch.no_grad()
        with ctx:
            samples, cap = _time_cudagraph(step_e2e, zero_outs, warmup, trials, reps)
        refs = {"logits": cap[0].detach().clone()} if not train else {
            nm: t.detach().clone() for nm, t in zip(out_names, cap)
        }
        return samples, refs, "eager_cudagraph+aten._scaled_dot_product_efficient_attention"

    # Shared sparse embedding + MMoE setup for recsys_fullstack and recsys_fullstack_v2
    t_emb, d_emb, pool, rows_pt = 26, 64, 4, 16384
    tot_rows, nbags = t_emb * rows_pt, n * t_emb
    nnz, d_sparse = nbags * pool, t_emb * d_emb
    ne, h_mm = 6, 256

    emb_w = _det_w((tot_rows, d_emb), gen, DT_BF16, 0.08, train)
    idx_ar = torch.arange(nnz, device="cuda", dtype=torch.int64)
    bag = idx_ar // pool
    tbl = bag % t_emb
    emb_idx = (tbl * rows_pt + ((idx_ar * 131 + 17) % rows_pt)).to(torch.int32)
    emb_off = (torch.arange(nbags + 1, device="cuda", dtype=torch.int32) * pool)
    emb_idx_l = emb_idx.to(torch.long)
    emb_off_l = emb_off[:-1].to(torch.long)
    w_sp = _det_w((d_sparse, d_ple), gen, DT_BF16, 0.04, train)
    w_exp = _det_w((d_attn, ne * h_mm), gen, DT_BF16, 0.06, train)
    w_gate = _det_w((d_attn, nt * ne), gen, DT_BF16, 0.06, train)
    wh = _det_w((nt * h_mm, nt), gen, DT_BF16, 0.05, train)

    for nm, t in [("emb_w", emb_w), ("emb_idx", emb_idx), ("emb_off", emb_off),
                  ("w_sp", w_sp), ("w_exp", w_exp), ("w_gate", w_gate), ("wh", wh)]:
        _dump_tensor(t, cdir / f"{nm}.bin")

    # ---- Suite 2: recsys_fullstack ----
    if suite == "recsys_fullstack":
        bi = torch.arange(b_req, device="cuda")[:, None]
        ki = torch.arange(l_seq, device="cuda")[None, :]
        valid_k = (l_seq // 4) + ((bi * 17) % ((l_seq * 3) // 4 + 1))
        m_raw = (ki < valid_k).to(DT_F32)
        _dump_tensor(m_raw, cdir / "mask.bin")
        lk_pad = ((l_seq + 7) // 8) * 8
        am_buf = torch.empty((b_req, lk_pad), device="cuda", dtype=DT_BF16)
        torch.where(m_raw > 0.0,
                    torch.tensor(0.0, device="cuda", dtype=DT_BF16),
                    torch.tensor(float("-inf"), device="cuda", dtype=DT_BF16),
                    out=am_buf[:, :l_seq])
        amask = am_buf[:, :l_seq].view(b_req, 1, 1, l_seq).expand(b_req, nh, l_seq, l_seq)

        def step_fs():
            e = F.embedding_bag(emb_idx_l, emb_w, emb_off_l, mode="sum").view(n, d_sparse)
            ple_v = (((x_raw.index_select(1, col_idx_l).float() - bin_lo) * bin_iw).clamp_(0.0, 1.0) - 0.5).to(DT_BF16)
            x0 = e @ w_sp + ple_v
            x1 = x0 * ((x0 @ u0) @ v0 + b0) + x0
            x2 = x0 * ((x1 @ u1) @ v1 + b1) + x1
            q = (x2 @ wq).view(b_req, l_seq, nh, dh).transpose(1, 2)
            k = (x2 @ wk).view(b_req, l_seq, nh, dh).transpose(1, 2)
            v = (x2 @ wv).view(b_req, l_seq, nh, dh).transpose(1, 2)
            ao = _fused_sdpa_aligned(q, k, v, amask, dh).transpose(1, 2).reshape(n, d_attn)
            exps = (ao @ w_exp).view(n, ne, h_mm)
            gates = F.softmax((ao @ w_gate).view(n, nt, ne).float(), dim=-1).to(DT_BF16)
            mm_out = torch.bmm(gates, exps).reshape(n, nt * h_mm)
            logits = mm_out @ wh
            if not train:
                return (logits,)
            w_loss = (F.binary_cross_entropy_with_logits(logits.float(), y.float(), reduction="none") * rw.unsqueeze(1)).sum(dim=0)
            loss = (tw * (w_loss / rw.sum().clamp(min=1e-12))).sum().reshape(1)
            raw_sum = (tw * w_loss).sum()
            d_wh, d_w_emb = torch.autograd.grad(raw_sum, (wh, emb_w))
            return (loss, d_wh, d_w_emb)

        def zero_outs(tup):
            for t in tup:
                t.zero_()

        ctx = torch.enable_grad() if train else torch.no_grad()
        with ctx:
            samples, cap = _time_cudagraph(step_fs, zero_outs, warmup, trials, reps)
        if not train:
            refs = {"logits": cap[0].detach().clone()}
        else:
            refs = {
                "loss": cap[0].detach().clone(),
                "d_wh": cap[1].detach().clone(),
                "d_w_emb": cap[2].detach().clone().to(DT_F32),
            }
        return samples, refs, "eager_cudagraph+aten._scaled_dot_product_efficient_attention"

    # ---- Suite 3: recsys_fullstack_v2 ----
    assert suite == "recsys_fullstack_v2"
    h_ffn = 512
    n_opt = d_attn * (2 * h_ffn)
    seq_lens = torch.tensor([(l_seq // 2) + (i % (l_seq // 2 + 1)) for i in range(b_req)],
                            device="cuda", dtype=torch.int32)
    rab = _det_w((l_seq, l_seq), gen, DT_F32, 0.05, False)
    ln_g = _det_w((d_attn,), gen, DT_BF16, 0.15, train, bias=1.0)
    w_gu_init = _det_w((d_attn, 2 * h_ffn), gen, DT_BF16, 0.06, False)
    w_gu = w_gu_init.clone().detach().requires_grad_(train)
    w_dn = _det_w((h_ffn, d_attn), gen, DT_BF16, 0.06, train)

    for nm, t in [("seq_lens", seq_lens), ("rab", rab), ("ln_g", ln_g), ("w_gu", w_gu_init), ("w_dn", w_dn)]:
        _dump_tensor(t, cdir / f"{nm}.bin")

    causal_mask = torch.tril(torch.ones((l_seq, l_seq), device="cuda", dtype=torch.bool))
    pos = torch.arange(l_seq, device="cuda", dtype=torch.int32)
    valid_q = pos.unsqueeze(0) < seq_lens.unsqueeze(1)
    valid_m = (valid_q.unsqueeze(2) & valid_q.unsqueeze(1) & causal_mask.unsqueeze(0)).unsqueeze(1)
    rab_4d = rab.view(1, 1, l_seq, l_seq)
    scale, alpha = 0.125, 1.0 / float(l_seq)

    if not train:
        def step_v2_serve():
            e = F.embedding_bag(emb_idx_l, emb_w, emb_off_l, mode="sum").view(n, d_sparse)
            ple_v = (((x_raw.index_select(1, col_idx_l).float() - bin_lo) * bin_iw).clamp_(0.0, 1.0) - 0.5).to(DT_BF16)
            x0 = e @ w_sp + ple_v
            x1 = x0 * ((x0 @ u0) @ v0 + b0) + x0
            x2 = x0 * ((x1 @ u1) @ v1 + b1) + x1
            q = (x2 @ wq).view(b_req, nh, l_seq, dh)
            k = (x2 @ wk).view(b_req, nh, l_seq, dh)
            v = (x2 @ wv).view(b_req, nh, l_seq, dh)
            sc = torch.matmul(q.float(), k.float().transpose(-2, -1)) * scale + rab_4d
            att = torch.where(valid_m, F.silu(sc) * alpha, torch.zeros_like(sc))
            ho = torch.matmul(att.to(DT_BF16), v).reshape(n, d_attn)
            xf = (ho + q.reshape(n, d_attn)).float()
            r = torch.rsqrt((xf * xf).mean(dim=-1, keepdim=True) + 1e-5)
            ln = F.silu((xf * r) * ln_g.float()).to(DT_BF16)
            gu = ln @ w_gu
            g_part, u_part = gu.chunk(2, dim=-1)
            ffn = (F.silu(g_part.float()) * u_part.float()).to(DT_BF16) @ w_dn
            exps = (ffn @ w_exp).view(n, ne, h_mm)
            gates = F.softmax((ffn @ w_gate).view(n, nt, ne).float(), dim=-1).to(DT_BF16)
            mm_out = torch.bmm(gates, exps).reshape(n, nt * h_mm)
            return (mm_out @ wh,)

        def zero_outs(tup):
            tup[0].zero_()

        with torch.no_grad():
            samples, cap = _time_cudagraph(step_v2_serve, zero_outs, warmup, trials, reps)
        return samples, {"logits": cap[0].detach().clone()}, "eager_cudagraph"

    # Train v2: dump initial AdamW state (p_m, m_m, v_m, ctrl, state) matching Alien faw-ctrl-vec / faw-state-init
    p_m_init = w_gu_init.detach().float().clone()
    m_m_init = torch.zeros_like(p_m_init)
    v_m_init = torch.full_like(p_m_init, 0.001)
    # faw-ctrl-vec(lr=1e-3, b1=0.9, b2=0.999, eps=1e-8, wd=0.01, max_norm=1.0, loss_scale=1.0, inv_loss_scale=1.0)
    ctrl_t = torch.tensor([1e-3, 0.9, 0.999, 1e-8, 0.01, 1.0, 1.0, 1.0], device="cuda", dtype=DT_F32)
    state_t = torch.tensor([0.0, 1.0, 1.0], device="cuda", dtype=torch.float64)
    for nm, t in [("p_m", p_m_init), ("m_m", m_m_init), ("v_m", v_m_init), ("ctrl", ctrl_t), ("state", state_t)]:
        _dump_tensor(t, cdir / f"{nm}.bin")

    # 1) Exact single-step parity reference from fresh step-0 state inside a captured CUDA Graph
    def run_v2_train_step(p_m_t, m_m_t, v_m_t, w_gu_t, step_idx_t):
        e = F.embedding_bag(emb_idx_l, emb_w, emb_off_l, mode="sum").view(n, d_sparse)
        ple_v = (((x_raw.index_select(1, col_idx_l).float() - bin_lo) * bin_iw).clamp_(0.0, 1.0) - 0.5).to(DT_BF16)
        x0 = e @ w_sp + ple_v
        x1 = x0 * ((x0 @ u0) @ v0 + b0) + x0
        x2 = x0 * ((x1 @ u1) @ v1 + b1) + x1
        q = (x2 @ wq).view(b_req, nh, l_seq, dh)
        k = (x2 @ wk).view(b_req, nh, l_seq, dh)
        v = (x2 @ wv).view(b_req, nh, l_seq, dh)
        sc = torch.matmul(q.float(), k.float().transpose(-2, -1)) * scale + rab_4d
        att = torch.where(valid_m, F.silu(sc) * alpha, torch.zeros_like(sc))
        ho = torch.matmul(att.to(DT_BF16), v).reshape(n, d_attn)
        xf = (ho + q.reshape(n, d_attn)).float()
        r = torch.rsqrt((xf * xf).mean(dim=-1, keepdim=True) + 1e-5)
        ln = F.silu((xf * r) * ln_g.float()).to(DT_BF16)
        gu = ln @ w_gu_t
        g_part, u_part = gu.chunk(2, dim=-1)
        ffn = (F.silu(g_part.float()) * u_part.float()).to(DT_BF16) @ w_dn
        exps = (ffn @ w_exp).view(n, ne, h_mm)
        gates = F.softmax((ffn @ w_gate).view(n, nt, ne).float(), dim=-1).to(DT_BF16)
        mm_out = torch.bmm(gates, exps).reshape(n, nt * h_mm)
        logits = mm_out @ wh
        w_loss = (F.binary_cross_entropy_with_logits(logits.float(), y.float(), reduction="none") * rw.unsqueeze(1)).sum(dim=0)
        loss = (tw * (w_loss / rw.sum().clamp(min=1e-12))).sum().reshape(1)
        raw_sum = (tw * w_loss).sum()
        d_wh, d_w_emb, d_wgu = torch.autograd.grad(raw_sum, (wh, emb_w, w_gu_t))
        with torch.no_grad():
            gf = d_wgu.float()
            gn = torch.linalg.vector_norm(gf)
            clip_s = torch.clamp(1.0 / gn.clamp(min=1e-12), max=1.0)
            g_clip = gf * clip_s
            step_idx_t.add_(1.0)
            beta1, beta2, lr, wd, eps = 0.9, 0.999, 1e-3, 0.01, 1e-8
            m_m_t.mul_(beta1).add_(g_clip, alpha=1.0 - beta1)
            v_m_t.mul_(beta2).addcmul_(g_clip, g_clip, value=1.0 - beta2)
            bc1 = 1.0 - (beta1 ** step_idx_t)
            bc2 = 1.0 - (beta2 ** step_idx_t)
            m_hat = m_m_t / bc1
            v_hat = v_m_t / bc2
            p_m_t.mul_(1.0 - lr * wd).addcdiv_(m_hat, v_hat.sqrt() + eps, value=-lr)
            w_gu_t.copy_(p_m_t.to(DT_BF16))
        return (loss.reshape(1), d_wh, d_w_emb, d_wgu)

    # Single-step exact parity via CUDA Graph capture + zeroed-buffer replay from exact t=0 state
    p_ref = p_m_init.clone()
    m_ref = m_m_init.clone()
    v_ref = v_m_init.clone()
    wgu_ref = w_gu_init.clone().detach().requires_grad_(True)
    t_ref = torch.zeros((1,), device="cuda", dtype=torch.float64)

    s_par = torch.cuda.Stream()
    s_par.wait_stream(torch.cuda.current_stream())
    with torch.cuda.stream(s_par):
        run_v2_train_step(p_ref.clone(), m_ref.clone(), v_ref.clone(), w_gu_init.clone().detach().requires_grad_(True),
                          torch.zeros((1,), device="cuda", dtype=torch.float64))
    torch.cuda.current_stream().wait_stream(s_par)
    g_par = torch.cuda.CUDAGraph()
    with torch.cuda.graph(g_par):
        par_out = run_v2_train_step(p_ref, m_ref, v_ref, wgu_ref, t_ref)
    # Reset exact t=0 inputs + zero outputs, then replay once!
    with torch.no_grad():
        p_ref.copy_(p_m_init)
        m_ref.copy_(m_m_init)
        v_ref.copy_(v_m_init)
        wgu_ref.copy_(w_gu_init)
        t_ref.zero_()
        for t in par_out:
            t.zero_()
    g_par.replay()
    torch.cuda.synchronize()
    refs = {
        "loss": par_out[0].detach().clone(),
        "d_wh": par_out[1].detach().clone(),
        "d_w_emb": par_out[2].detach().clone().to(DT_F32),
        "d_wgu": par_out[3].detach().clone(),
        "w_gu_updated": wgu_ref.detach().clone(),
        "p_m_updated": p_ref.detach().clone(),
        "m_m_updated": m_ref.detach().clone(),
    }

    # 2) Timed PyTorch CUDA Graph (using torch.optim.AdamW(fused=True, capturable=True) for strongest PyTorch baseline!)
    p_tim = p_m_init.clone().detach().requires_grad_(True)
    g_buf = torch.zeros_like(p_tim)
    wgu_tim = w_gu_init.clone().detach().requires_grad_(True)
    opt = torch.optim.AdamW([p_tim], lr=1e-3, betas=(0.9, 0.999), eps=1e-8, weight_decay=0.01, fused=True, capturable=True)
    p_tim.grad = torch.zeros_like(p_tim)
    opt.step()

    def step_v2_timed():
        e = F.embedding_bag(emb_idx_l, emb_w, emb_off_l, mode="sum").view(n, d_sparse)
        ple_v = (((x_raw.index_select(1, col_idx_l).float() - bin_lo) * bin_iw).clamp_(0.0, 1.0) - 0.5).to(DT_BF16)
        x0 = e @ w_sp + ple_v
        x1 = x0 * ((x0 @ u0) @ v0 + b0) + x0
        x2 = x0 * ((x1 @ u1) @ v1 + b1) + x1
        q = (x2 @ wq).view(b_req, nh, l_seq, dh)
        k = (x2 @ wk).view(b_req, nh, l_seq, dh)
        v = (x2 @ wv).view(b_req, nh, l_seq, dh)
        sc = torch.matmul(q.float(), k.float().transpose(-2, -1)) * scale + rab_4d
        att = torch.where(valid_m, F.silu(sc) * alpha, torch.zeros_like(sc))
        ho = torch.matmul(att.to(DT_BF16), v).reshape(n, d_attn)
        xf = (ho + q.reshape(n, d_attn)).float()
        r = torch.rsqrt((xf * xf).mean(dim=-1, keepdim=True) + 1e-5)
        ln = F.silu((xf * r) * ln_g.float()).to(DT_BF16)
        gu = ln @ wgu_tim
        g_part, u_part = gu.chunk(2, dim=-1)
        ffn = (F.silu(g_part.float()) * u_part.float()).to(DT_BF16) @ w_dn
        exps = (ffn @ w_exp).view(n, ne, h_mm)
        gates = F.softmax((ffn @ w_gate).view(n, nt, ne).float(), dim=-1).to(DT_BF16)
        mm_out = torch.bmm(gates, exps).reshape(n, nt * h_mm)
        logits = mm_out @ wh
        w_loss = (F.binary_cross_entropy_with_logits(logits.float(), y.float(), reduction="none") * rw.unsqueeze(1)).sum(dim=0)
        loss = (tw * (w_loss / rw.sum().clamp(min=1e-12))).sum().reshape(1)
        raw_sum = (tw * w_loss).sum()
        d_wh, d_w_emb, d_wgu = torch.autograd.grad(raw_sum, (wh, emb_w, wgu_tim))
        with torch.no_grad():
            g_buf.copy_(d_wgu.float())
            gn = torch.linalg.vector_norm(g_buf)
            g_buf.mul_(torch.clamp(1.0 / gn.clamp(min=1e-12), max=1.0))
            p_tim.grad = g_buf
            opt.step()
            wgu_tim.copy_(p_tim)
        return (loss.reshape(1), d_wh, d_w_emb, d_wgu)

    def zero_noop(_tup):
        pass

    samples, _cap = _time_cudagraph(step_v2_timed, zero_noop, warmup, trials, reps)
    return samples, refs, "eager_cudagraph+fused_adamw"


def verify_parity(cell: str, cdir: Path, refs: Dict[str, torch.Tensor]) -> Dict[str, float]:
    dumped = sorted(p.name[len("alien_"):-len(".bin")] for p in cdir.glob("alien_*.bin"))
    expected = sorted(refs.keys())
    if dumped != expected:
        raise RuntimeError(f"{cell}: dumped outputs {dumped} != expected {expected}")
    res: Dict[str, float] = {}
    for nm, ref in refs.items():
        aln = _load_tensor(cdir / f"alien_{nm}.bin", tuple(ref.shape), ref.dtype)
        rel, max_abs = _rel_l2_f64(aln, ref)
        tol = 0.005 if ref.dtype == torch.float32 else 0.03
        if nm == "d_w_emb":
            # d_w_emb is an FP32 scatter buffer receiving BF16 gradients propagated through 6-9 BF16 layers.
            tol = 0.03
        elif nm == "m_m_updated":
            # m_m_updated = (1 - beta1) * clip(d_wgu_bf16): inherits ~0.5% BF16 mantissa quantization
            # from d_wgu while rejecting step-0 (rel=1.0) or step-2 (rel~0.90) by >60x.
            tol = 0.015
        if rel > tol:
            raise RuntimeError(f"{cell} parity FAIL on {nm}: rel_l2={rel:.6f} > tol={tol} (max_abs={max_abs:.6f})")
        res[nm] = round(rel, 6)
    # For stateful AdamW train cells, also verify non-zero step-1 master-weight delta parity
    # (prevents unchanged starting weights from passing relative-L2 against p_m_updated;
    # 0.015 tol reflects BF16 d_wgu input while rejecting step-0 (rel=1.0) and step-2 (rel~1.0) by >65x).
    if "p_m_updated" in refs:
        p0 = _load_tensor(cdir / "p_m.bin", tuple(refs["p_m_updated"].shape), torch.float32)
        aln_p1 = _load_tensor(cdir / "alien_p_m_updated.bin", tuple(refs["p_m_updated"].shape), torch.float32)
        d_ref = refs["p_m_updated"].detach().cpu().float() - p0.float()
        d_aln = aln_p1.float() - p0.float()
        ref_norm = float(torch.linalg.vector_norm(d_ref.double()).item())
        if not (ref_norm > 0.0):
            raise RuntimeError(f"{cell} parity FAIL: zero reference step-1 AdamW delta norm")
        d_rel, d_max = _rel_l2_f64(d_aln, d_ref)
        if d_rel > 0.015:
            raise RuntimeError(f"{cell} parity FAIL on delta_p_m: rel_l2={d_rel:.6f} > tol=0.015 (max_abs={d_max:.6f})")
        res["delta_p_m"] = round(d_rel, 6)
    return res


def run_full_suite(bins_dir: Path, out_path: Optional[Path], warmup: int = 25, trials: int = 15, reps: int = 20,
                   verify_mode: str = "auto") -> Dict[str, Any]:
    runner_path = Path(__file__).resolve()
    prov = _verify_manifest(bins_dir, runner_path, mode=verify_mode)
    rt_bin = str((bins_dir / "alien-ml-rt").resolve())
    bench_bin = str((bins_dir / "bench_p1b_b2b_pipelines_pure_aln").resolve())

    props = torch.cuda.get_device_properties(0)
    gpu_name = props.name
    cc = f"sm_{props.major}{props.minor}"
    sm_count = int(props.multi_processor_count)
    mem_gib = round(props.total_memory / (1024 ** 3), 2)
    gpu_uuid = str(getattr(props, "uuid", "unknown"))

    with tempfile.TemporaryDirectory(prefix="p1b_b2b_pipe_") as td:
        tdir = Path(td)
        data_dir = tdir / "data"
        shim_dir = tdir / "shim"
        aln_json_path = tdir / "alien_out.json"
        env = _shim_env(rt_bin, shim_dir)

        pt_results: Dict[str, Tuple[List[float], Dict[str, torch.Tensor], str]] = {}
        print(f"=== Batch 2B Pipelines ({gpu_name} / {cc}, {sm_count} SMs, {mem_gib} GiB) ===")
        for suite, cell, b_req, l_seq, train in CELLS:
            samples, refs, pt_be = prepare_and_time_pt(suite, cell, b_req, l_seq, train,
                                                       data_dir / cell, warmup, trials, reps)
            pt_results[cell] = (samples, refs, pt_be)
            print(f"  [PT:{suite}] {cell}: median={np.median(samples):.2f} us ({pt_be})")

        cmd = [bench_bin, "--data", str(data_dir), "--out", str(aln_json_path),
               "--warmup", str(warmup), "--trials", str(trials), "--reps", str(reps)]
        proc = subprocess.run(cmd, env=env, capture_output=True, text=True)
        if proc.returncode != 0:
            raise RuntimeError(f"Alien pipeline bench failed (rc={proc.returncode}):\nSTDOUT:\n{proc.stdout}\nSTDERR:\n{proc.stderr}")
        for line in proc.stdout.splitlines():
            print(line)
        aln_doc = json.loads(aln_json_path.read_text())
        aln_by_cell = {r["cell"]: r for r in aln_doc["rows"]}

        suites_out: Dict[str, List[Dict[str, Any]]] = {
            "recsys_e2e": [],
            "recsys_fullstack": [],
            "recsys_fullstack_v2": [],
        }
        wins = ties = wips = 0
        for suite, cell, b_req, l_seq, train in CELLS:
            pt_samples, refs, pt_be = pt_results[cell]
            ar = aln_by_cell[cell]
            par = verify_parity(cell, data_dir / cell, refs)
            sp, lo, hi = _bootstrap_ci(ar["samples_us"], pt_samples)
            st = _verdict(lo, hi)
            if st == "WIN":
                wins += 1
            elif st == "TIE":
                ties += 1
            else:
                wips += 1
            row = {
                "suite": suite,
                "cell": cell,
                "mode": "train" if train else "serve",
                "b_req": b_req,
                "seq_len": l_seq,
                "cands": b_req * l_seq,
                "arch": ar["arch"],
                "kernel_backend": ar["kernel_backend"],
                "pt_backend": pt_be,
                "trials": trials,
                "reps": reps,
                "alien_us": round(float(ar["median_us"]), 3),
                "alien_p95_us": round(float(ar["p95_us"]), 3),
                "pt_us": round(float(np.median(pt_samples)), 3),
                "pt_p95_us": round(float(np.percentile(pt_samples, 95)), 3),
                "speedup_vs_pt": round(sp, 3),
                "ci95_lo": round(lo, 3),
                "ci95_hi": round(hi, 3),
                "status": st,
                "parity": "PASS",
                "parity_rel_l2": par,
            }
            suites_out[suite].append(row)
            print(f"  [CMP:{suite}] {cell:40s} alien={row['alien_us']:7.2f}us pt={row['pt_us']:7.2f}us "
                  f"sp={row['speedup_vs_pt']:.3f}x [{row['ci95_lo']:.3f}, {row['ci95_hi']:.3f}] {st} par={par}")

        total = len(CELLS)
        doc = {
            "schema": "alien_ml_p1b_b2b_pipelines_pure_aln_v1",
            "date_utc": datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
            "benchmark_status": "provisional_offline_host_pytorch",
            "gpu": gpu_name,
            "compute_capability": cc,
            "sm_count": sm_count,
            "total_memory_gib": mem_gib,
            "gpu_uuid": gpu_uuid,
            "pytorch": torch.__version__.split("+")[0],
            "pytorch_build_note": "Offline host PyTorch build (provisional until rerun on a pinned public PyPI PyTorch wheel).",
            "cuda": torch.version.cuda,
            "provenance": prov,
            "protocol": (
                f"{trials} trials x {reps} reps queued async CUDA-event CUDA-Graph replay timing "
                "(PLAN_CG_PATCH + rt-plan-run-async) vs eager PyTorch CUDA Graphs (no torch.compile; "
                "stride-8-aligned fused aten._scaled_dot_product_efficient_attention with zero math fallback "
                "on recsys_e2e and recsys_fullstack, torch.optim.AdamW(fused=True, capturable=True) on "
                "recsys_fullstack_v2 train); 1000-sample bootstrap 95% CI; whole-tensor float64 rel-L2 parity "
                "verified directly from post-replay zeroed-buffer CUDA-Graph outputs."
            ),
            "summary": {
                "total_cells": total,
                "wins": wins,
                "ties": ties,
                "active_wip": wips,
                "win_rate": f"{wins}/{total} ({100.0 * wins / total:.1f}%)",
            },
            "suites": suites_out,
        }
        if out_path is not None:
            out_path.write_text(json.dumps(doc, indent=2, allow_nan=False) + "\n")
        print(f"=== SUMMARY: {wins}/{total} ({100.0 * wins / total:.1f}%) WIN, {ties} TIE, {wips} ACTIVE_WIP (15/15 LIVE PARITY PASS) ===")
        print("===VERBATIM_B2B_PIPELINES_JSON_START===")
        print(json.dumps(doc, indent=2, allow_nan=False))
        print("===VERBATIM_B2B_PIPELINES_JSON_END===")
        return doc


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--bins", required=True)
    ap.add_argument("--out", default="")
    ap.add_argument("--warmup", type=int, default=25)
    ap.add_argument("--trials", type=int, default=15)
    ap.add_argument("--reps", type=int, default=20)
    ap.add_argument("--verify-mode", default="auto")
    args = ap.parse_args()
    out_p = Path(args.out).resolve() if args.out else None
    run_full_suite(Path(args.bins).resolve(), out_p, args.warmup, args.trials, args.reps, args.verify_mode)


if __name__ == "__main__":
    main()
