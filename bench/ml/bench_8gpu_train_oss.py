#!/usr/bin/env python3
"""bench/ml/bench_8gpu_train_oss.py -- 8-GPU FSDP8 BF16 LLM Training: PyTorch FSDP2 Baseline.

Strongest apples-to-apples PyTorch FSDP2 baseline for 8x A100-SXM4-40GB end-to-end
multi-GPU LLM pre-training across six Llama-3 model/sequence-length cells:
  - Llama-3 1B    (D=2048, nl=16, hq=32, hkv=8, dh=64, ff=8192, S=512/1024)
  - Llama-3 3B    (D=3072, nl=28, hq=24, hkv=8, dh=128, ff=8192, S=512/1024)
  - Llama-3 8B-16L (D=4096, nl=16, hq=32, hkv=8, dh=128, ff=14336, S=512/1024)

Each cell: 2 warmup + 6 measured steps, 3 interleaved trials, median tok/s.
Both Alien-ML and PyTorch MUST use the SAME NCCL 2.32.7 (LD_LIBRARY_PATH).

Usage:
  torchrun --nproc_per_node=8 bench_8gpu_train_oss.py --out-json /tmp/pt_results.json
  python3 bench_8gpu_train_oss.py --merge /tmp/aln.json /tmp/pt.json -o results.json
"""

from __future__ import annotations

import argparse
import gc
import hashlib
import json
import math
import os
import statistics
import sys
import time
from dataclasses import dataclass
from typing import Any, Dict, List, Optional


@dataclass
class ModelConfig:
    """Llama-3 architecture configuration for one benchmark cell."""

    name: str
    d: int
    nl: int
    hq: int
    hkv: int
    dh: int
    ff: int
    b_per_gpu: int
    sq: int


ALL_CONFIGS = [
    ModelConfig("llama3_1b_s512", 2048, 16, 32, 8, 64, 8192, 4, 512),
    ModelConfig("llama3_1b_s1024", 2048, 16, 32, 8, 64, 8192, 2, 1024),
    ModelConfig("llama3_3b_s512", 3072, 28, 24, 8, 128, 8192, 4, 512),
    ModelConfig("llama3_3b_s1024", 3072, 28, 24, 8, 128, 8192, 2, 1024),
    ModelConfig("llama3_8b_16l_s512", 4096, 16, 32, 8, 128, 14336, 2, 512),
    ModelConfig("llama3_8b_16l_s1024", 4096, 16, 32, 8, 128, 14336, 1, 1024),
]


def _total_params(cfg: ModelConfig) -> int:
    """Returns total trainable parameter count (no embeddings, no final LM head)."""
    qkv = cfg.d * (cfg.hq + 2 * cfg.hkv) * cfg.dh
    wo = cfg.hq * cfg.dh * cfg.d
    ffn = cfg.d * 2 * cfg.ff + cfg.ff * cfg.d
    return cfg.nl * (qkv + wo + ffn)


def _tflops_per_gpu(params: int, global_toks: int, step_ms: float, ngpu: int) -> float:
    """Computes per-GPU TFLOP/s for training (6x forward FLOPs)."""
    flops = 6.0 * params * global_toks
    return flops / (step_ms / 1000.0) / ngpu / 1e12


def _nccl_version_str() -> str:
    """Returns the runtime NCCL version string from libnccl.so.2 (fallback: torch.cuda.nccl)."""
    try:
        import ctypes
        lib = ctypes.CDLL("libnccl.so.2")
        ver = ctypes.c_int()
        if lib.ncclGetVersion(ctypes.byref(ver)) == 0 and ver.value > 0:
            v = ver.value
            return f"{v // 10000}.{(v % 10000) // 100}.{v % 100}"
    except Exception:
        pass
    try:
        import torch
        major, minor, patch = torch.cuda.nccl.version()
        return f"{major}.{minor}.{patch}"
    except Exception:
        return "unknown"


def _pt_nccl_compile_version_str() -> str:
    """Returns the compile-time NCCL header version reported by torch.cuda.nccl.version()."""
    try:
        import torch
        major, minor, patch = torch.cuda.nccl.version()
        return f"{major}.{minor}.{patch}"
    except Exception:
        return "unknown"


def _can_torch_compile() -> bool:
    """Returns True when Triton is importable and TORCH_COMPILE_DISABLE is not set."""
    if os.environ.get("TORCH_COMPILE_DISABLE", "0") == "1":
        return False
    try:
        import triton  # noqa: F401
        return True
    except Exception:
        return False


def _script_sha256(path: str) -> str:
    """Returns SHA-256 hex digest of the file at path."""
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(65536), b""):
            h.update(chunk)
    return h.hexdigest()


# ---------------------------------------------------------------------------
# PyTorch FSDP2 Model
# ---------------------------------------------------------------------------


def _pt_build_model(cfg: ModelConfig, device: "torch.device") -> "torch.nn.Module":
    """Builds a Llama-3 style transformer for FSDP8 BF16 training."""
    import torch
    import torch.nn as nn
    import torch.nn.functional as F

    class RMSNorm(nn.Module):
        """Root Mean Square Layer Normalization."""

        def __init__(self, dim: int, eps: float = 1e-5) -> None:
            """Initializes RMSNorm with learnable weight."""
            super().__init__()
            self.weight = nn.Parameter(torch.ones(dim))
            self.eps = eps

        def forward(self, x: "torch.Tensor") -> "torch.Tensor":
            """Applies RMS normalization."""
            return x * torch.rsqrt(x.pow(2).mean(-1, keepdim=True) + self.eps) * self.weight

    class SwiGLU(nn.Module):
        """SwiGLU feed-forward network."""

        def __init__(self, dim: int, ff_dim: int) -> None:
            """Initializes SwiGLU with gate_up and down projections."""
            super().__init__()
            self.gate_up = nn.Linear(dim, 2 * ff_dim, bias=False)
            self.down = nn.Linear(ff_dim, dim, bias=False)

        def forward(self, x: "torch.Tensor") -> "torch.Tensor":
            """Applies SwiGLU feed-forward: silu(gate) * up then down."""
            gu = self.gate_up(x)
            gate, up = gu.chunk(2, dim=-1)
            return self.down(F.silu(gate) * up)

    class Attention(nn.Module):
        """Multi-head attention with GQA support."""

        def __init__(self, dim: int, hq: int, hkv: int, dh: int) -> None:
            """Initializes grouped-query attention with fused QKV."""
            super().__init__()
            self.hq, self.hkv, self.dh = hq, hkv, dh
            self.qkv = nn.Linear(dim, (hq + 2 * hkv) * dh, bias=False)
            self.wo = nn.Linear(hq * dh, dim, bias=False)

        def forward(self, x: "torch.Tensor") -> "torch.Tensor":
            """Runs GQA attention with SDPA."""
            B, S, _ = x.shape
            qkv_out = self.qkv(x)
            q = qkv_out[..., :self.hq * self.dh].view(B, S, self.hq, self.dh).transpose(1, 2)
            ks = self.hq * self.dh
            k = qkv_out[..., ks:ks + self.hkv * self.dh].view(B, S, self.hkv, self.dh).transpose(1, 2)
            vs = ks + self.hkv * self.dh
            v = qkv_out[..., vs:vs + self.hkv * self.dh].view(B, S, self.hkv, self.dh).transpose(1, 2)
            out = F.scaled_dot_product_attention(q, k, v, is_causal=True, enable_gqa=True)
            return self.wo(out.transpose(1, 2).contiguous().view(B, S, self.hq * self.dh))

    class Block(nn.Module):
        """Single transformer block with pre-norm attention and SwiGLU FFN."""

        def __init__(self, dim: int, hq: int, hkv: int, dh: int, ff: int) -> None:
            """Initializes one transformer block."""
            super().__init__()
            self.norm1 = RMSNorm(dim)
            self.attn = Attention(dim, hq, hkv, dh)
            self.norm2 = RMSNorm(dim)
            self.ffn = SwiGLU(dim, ff)

        def forward(self, x: "torch.Tensor") -> "torch.Tensor":
            """Runs pre-norm attention + residual, then pre-norm FFN + residual."""
            x = x + self.attn(self.norm1(x))
            return x + self.ffn(self.norm2(x))

    class LlamaModel(nn.Module):
        """Full Llama-3 transformer stack for training throughput measurement."""

        def __init__(self, c: ModelConfig) -> None:
            """Initializes Llama-3 stack with nl layers and final norm."""
            super().__init__()
            self.layers = nn.ModuleList([Block(c.d, c.hq, c.hkv, c.dh, c.ff) for _ in range(c.nl)])
            self.norm = RMSNorm(c.d)

        def forward(self, x: "torch.Tensor") -> "torch.Tensor":
            """Runs input through all transformer layers."""
            for layer in self.layers:
                x = layer(x)
            return self.norm(x)

    # Keep FP32 master weights; FSDP MixedPrecisionPolicy handles BF16 compute
    return LlamaModel(cfg).to(device=device)


def _pt_fsdp_wrap(model: "torch.nn.Module") -> "torch.nn.Module":
    """Wraps model with FSDP2 ZeRO-2 (reshard_after_forward=False, reduce_dtype=bf16)."""
    import torch
    from torch.distributed._composable.fsdp import fully_shard, MixedPrecisionPolicy

    mp = MixedPrecisionPolicy(param_dtype=torch.bfloat16, reduce_dtype=torch.bfloat16)
    for layer in model.layers:
        fully_shard(layer, reshard_after_forward=False, mp_policy=mp)
    fully_shard(model, reshard_after_forward=False, mp_policy=mp)
    return model


def _pt_bench_one(cfg: ModelConfig, rank: int, world: int, use_compile: bool) -> Optional[float]:
    """Benchmarks one config with FSDP2 (+ torch.compile when available) + fused AdamW; returns step_ms."""
    import torch
    import torch.distributed as dist

    device = torch.device(f"cuda:{rank}")
    torch.cuda.set_device(device)
    model = _pt_build_model(cfg, device)
    model = _pt_fsdp_wrap(model)
    if use_compile:
        try:
            model = torch.compile(model)
        except Exception as e:
            if rank == 0:
                print(f"[WARN] torch.compile failed: {e}", file=sys.stderr)

    opt = torch.optim.AdamW(
        model.parameters(), lr=1e-4, betas=(0.9, 0.95), eps=1e-8,
        weight_decay=0.01, fused=True,
    )
    x_in = torch.randn(cfg.b_per_gpu, cfg.sq, cfg.d, dtype=torch.bfloat16, device=device) * 0.01

    # Trigger torch.compile on first call (compilation is lazy)
    if use_compile:
        warmup_out = model(x_in)
        warmup_out.sum().backward()
        opt.zero_grad()

    for _ in range(2):
        loss = model(x_in).sum()
        loss.backward()
        opt.step()
        opt.zero_grad()
    torch.cuda.synchronize()
    dist.barrier()

    iters = 6
    torch.cuda.synchronize()
    dist.barrier()
    t0 = time.perf_counter()
    for _ in range(iters):
        loss = model(x_in).sum()
        loss.backward()
        opt.step()
        opt.zero_grad()
    torch.cuda.synchronize()
    dist.barrier()
    step_ms = (time.perf_counter() - t0) * 1000.0 / iters

    gt = world * cfg.b_per_gpu * cfg.sq
    if rank == 0:
        print(f"METRIC pt {cfg.name} w={world} step_ms={step_ms:.2f} tok_s={gt * 1000.0 / step_ms:.1f}", file=sys.stderr)
    del model, opt
    gc.collect()
    torch.cuda.empty_cache()
    return step_ms


def run_pt_trials(rank: int, world: int, n_trials: int, use_compile: bool) -> Dict[str, Any]:
    """Runs all 6 configs for n_trials, returning per-cell reps_ms lists."""
    import torch
    import torch.distributed as dist

    results: Dict[str, Any] = {}
    for cfg in ALL_CONFIGS:
        reps: List[float] = []
        for t in range(n_trials):
            try:
                gc.collect()
                torch.cuda.empty_cache()
                torch.cuda.reset_peak_memory_stats()
                ms = _pt_bench_one(cfg, rank, world, use_compile)
                if rank == 0 and ms is not None:
                    reps.append(round(ms, 2))
            except Exception as e:
                if rank == 0:
                    print(f"[WARN] {cfg.name} trial {t} failed: {e}", file=sys.stderr)
                gc.collect()
                torch.cuda.empty_cache()
        if rank == 0 and reps:
            gt = world * cfg.b_per_gpu * cfg.sq
            med = statistics.median(reps)
            tok_s = gt * 1000.0 / med
            params = _total_params(cfg)
            results[cfg.name] = {
                "reps_ms": reps,
                "reported": round(med, 2),
                "tok_s": round(tok_s, 1),
                "tflops_per_gpu": round(_tflops_per_gpu(params, gt, med, world), 2),
                "b_per_gpu": cfg.b_per_gpu,
                "sq": cfg.sq,
                "world": world,
                "params": params,
            }
    return results


# ---------------------------------------------------------------------------
# Merge mode: combine Alien-ML + PyTorch results into final JSON
# ---------------------------------------------------------------------------


def _merge_results(aln_path: str, pt_path: str, out_path: str) -> None:
    """Merges Alien-ML and PyTorch JSON results into the canonical results file."""
    with open(aln_path) as f:
        aln_data = json.load(f)
    with open(pt_path) as f:
        pt_data = json.load(f)

    pt_nccl = pt_data.get("nccl_version", "unknown")
    pt_compile_nccl = pt_data.get("pytorch_nccl_compile_version", "unknown")
    aln_nccl = aln_data.get("nccl_version", "unknown")
    nccl_ver = aln_nccl if aln_nccl == pt_nccl else f"alien={aln_nccl}, pytorch={pt_nccl}"
    pt_compile_mode = pt_data.get("compile_mode", "torch.compile")
    script_dir = os.path.dirname(os.path.abspath(__file__))
    aln_sha = _script_sha256(os.path.join(script_dir, "bench_8gpu_train_oss.aln"))
    pt_sha = _script_sha256(os.path.join(script_dir, "bench_8gpu_train_oss.py"))

    merged = {
        "meta": {
            "benchmark": "8-GPU End-to-End Multi-GPU LLM Pre-Training (BF16 FSDP8 ZeRO-2 no-reshard)",
            "gpu": "NVIDIA A100-40GB",
            "gpu_count": 8,
            "nccl_version": nccl_ver,
            "alien_nccl_version": aln_nccl,
            "pytorch_nccl_version": pt_nccl,
            "pytorch_nccl_compile_version": pt_compile_nccl,
            "nccl_shm_disable": 0,
            "script_sha256": {"aln": aln_sha, "py": pt_sha},
            "frameworks": {
                "alien_ml": (
                    f"Alien-ML (FlashAttn-2 BF16 BSHD, FSDP8 ZeRO-2 no-reshard, "
                    f"full-duplex Host-SHM DMA AG/RS + AVX-512 with NCCL {aln_nccl} fallback, "
                    f"step-pipelined sharded FP32 AdamW)"
                ),
                "pytorch": (
                    f"PyTorch (FSDP2 reshard_after_forward=False, {pt_compile_mode}, "
                    f"SDPA FA enable_gqa, reduce_dtype=bf16, fused FP32 AdamW, NCCL {pt_nccl})"
                ),
            },
        },
        "results": {},
        "summary": {},
    }

    aln_cells = aln_data.get("cells", {})
    pt_cells = pt_data.get("cells", {})
    wins = 0
    total = 0
    speedups: List[float] = []

    for cfg in ALL_CONFIGS:
        name = cfg.name
        entry: Dict[str, Any] = {
            "config": {
                "name": name, "d": cfg.d, "nl": cfg.nl, "hq": cfg.hq,
                "hkv": cfg.hkv, "dh": cfg.dh, "ff": cfg.ff,
                "b_per_gpu": cfg.b_per_gpu, "sq": cfg.sq,
            },
        }
        if name in aln_cells:
            ac = aln_cells[name]
            a_med = round(statistics.median(ac["reps_ms"]), 2)
            a_gt = cfg.b_per_gpu * cfg.sq * 8
            a_tok = round(a_gt * 1000.0 / a_med, 1)
            a_params = _total_params(cfg)
            a_tflops = round(_tflops_per_gpu(a_params, a_gt, a_med, 8), 2)
            entry["alien_ml"] = {
                "reported": a_med, "tok_s": a_tok,
                "tflops_per_gpu": a_tflops,
                "reps_ms": ac["reps_ms"],
                "nccl_version": aln_nccl,
            }
        if name in pt_cells:
            pc = pt_cells[name]
            p_med = round(statistics.median(pc["reps_ms"]), 2)
            p_gt = cfg.b_per_gpu * cfg.sq * 8
            p_tok = round(p_gt * 1000.0 / p_med, 1)
            p_params = _total_params(cfg)
            p_tflops = round(_tflops_per_gpu(p_params, p_gt, p_med, 8), 2)
            entry["pytorch"] = {
                "reported": p_med, "tok_s": p_tok,
                "tflops_per_gpu": p_tflops,
                "reps_ms": pc["reps_ms"],
                "nccl_version": pt_nccl,
            }
        if name in aln_cells and name in pt_cells:
            su = round(entry["pytorch"]["reported"] / entry["alien_ml"]["reported"], 2)
            entry["alien_ml"]["speedup_vs_pt"] = su
            speedups.append(su)
            total += 1
            if su > 1.0:
                wins += 1

        merged["results"][f"{name}_fsdp8"] = entry

    merged["summary"] = {
        "alien_ml_wins_vs_pt": wins,
        "total_cells_vs_pt": total,
        "avg_speedup_vs_pt": round(statistics.mean(speedups), 2) if speedups else 0.0,
    }

    with open(out_path, "w") as f:
        json.dump(merged, f, indent=2)
    print(f"Merged results written to {out_path}", file=sys.stderr)


# ---------------------------------------------------------------------------
# Main
# ---------------------------------------------------------------------------


def main() -> None:
    """Entry point for 8-GPU FSDP8 BF16 training benchmark."""
    ap = argparse.ArgumentParser(description="8-GPU FSDP8 BF16 LLM Training Benchmark")
    ap.add_argument("--out-json", default=None, help="Write PT results JSON to this path")
    ap.add_argument("--merge", nargs=2, metavar=("ALN_JSON", "PT_JSON"), help="Merge results")
    ap.add_argument("-o", "--output", default="bench/ml/results_8gpu_train_oss.json")
    ap.add_argument("--trials", type=int, default=3, help="Number of interleaved trials")
    ap.add_argument("--world", type=int, default=8)
    args = ap.parse_args()

    if args.merge:
        _merge_results(args.merge[0], args.merge[1], args.output)
        return

    os.environ.setdefault("NCCL_SHM_DISABLE", "0")
    import torch
    import torch.distributed as dist

    if not torch.cuda.is_available():
        print("[SKIP] bench_8gpu_train_oss.py: no CUDA", file=sys.stderr)
        sys.exit(0)

    rank = int(os.environ.get("LOCAL_RANK", "0"))
    world = int(os.environ.get("WORLD_SIZE", str(args.world)))
    if not dist.is_initialized():
        for k, v in [("RANK", str(rank)), ("WORLD_SIZE", str(world)),
                      ("MASTER_ADDR", "127.0.0.1"), ("MASTER_PORT", "29780")]:
            os.environ.setdefault(k, v)
        dist.init_process_group("nccl")

    use_compile = _can_torch_compile()
    if rank == 0:
        print(
            f"INFO pt_fsdp8 mode={'torch.compile' if use_compile else 'eager'} "
            f"nccl={_nccl_version_str()}",
            file=sys.stderr,
        )
    results = run_pt_trials(rank, world, args.trials, use_compile)

    if rank == 0 and args.out_json and results:
        out = {
            "nccl_version": _nccl_version_str(),
            "pytorch_nccl_compile_version": _pt_nccl_compile_version_str(),
            "compile_mode": "torch.compile" if use_compile else "eager",
            "cells": results,
        }
        with open(args.out_json, "w") as f:
            json.dump(out, f, indent=2)
        print(f"PT results written to {args.out_json}", file=sys.stderr)

    if dist.is_initialized():
        dist.destroy_process_group()


if __name__ == "__main__":
    main()
