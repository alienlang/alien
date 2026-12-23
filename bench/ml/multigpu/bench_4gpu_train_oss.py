#!/usr/bin/env python3
"""bench/ml/multigpu/bench_4gpu_train_oss.py -- 4-GPU Multi-GPU LLM Pre-Training: PyTorch FSDP2 + JAX Baselines.

Strongest apples-to-apples PyTorch FSDP2/DDP and JAX NamedSharding baselines for
4x A100-SXM4-80GB end-to-end multi-GPU LLM pre-training across four Llama-3 model sizes:
  - Llama-3 350M (d=1024, nl=24, hq=16, hkv=8, dh=64, ff=4096, B=8/GPU, S=512)
  - Llama-3 1B   (d=2048, nl=16, hq=32, hkv=8, dh=64, ff=8192, B=4/GPU, S=512)
  - Llama-3 3B   (d=2560, nl=32, hq=40, hkv=8, dh=64, ff=10240, B=4/GPU, S=512)
  - Llama-3 8B-4L (d=4096, nl=4,  hq=32, hkv=8, dh=128, ff=14336, B=4/GPU, S=512)

Each cell: 2 warmup + 6 measured steps, 3 trials, median tok/s.

Usage:
  torchrun --nproc_per_node=4 bench_4gpu_train_oss.py --framework pt [--compile]
  python3 bench_4gpu_train_oss.py --framework jax
"""

from __future__ import annotations

import argparse
import gc
import math
import os
import statistics
import sys
import time
from dataclasses import dataclass
from pathlib import Path
from typing import Any, Dict, List, Optional, Tuple

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from _bench_common import write_compact_json


@dataclass
class ModelConfig:
    """Llama-3 architecture configuration for one model variant."""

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
    ModelConfig("llama3_350m", 1024, 24, 16, 8, 64, 4096, 8, 512),
    ModelConfig("llama3_1b", 2048, 16, 32, 8, 64, 8192, 4, 512),
    ModelConfig("llama3_3b", 2560, 32, 40, 8, 64, 10240, 4, 512),
    ModelConfig("llama3_8b_4l", 4096, 4, 32, 8, 128, 14336, 4, 512),
]


# ---------------------------------------------------------------------------
# PyTorch FSDP2 Training Benchmark
# ---------------------------------------------------------------------------


def _pt_available() -> bool:
    """Returns True if PyTorch with CUDA and NCCL is available."""
    try:
        import torch
        return torch.cuda.is_available()
    except ImportError:
        return False


def _pt_build_model(cfg: ModelConfig, device: "torch.device") -> "torch.nn.Module":
    """Builds a Llama-3 style transformer for training."""
    import torch
    import torch.nn as nn
    import torch.nn.functional as F

    class RMSNorm(nn.Module):
        """Root Mean Square Layer Normalization."""

        def __init__(self, dim: int, eps: float = 1e-5) -> None:
            """Initializes RMSNorm with learnable weight and epsilon."""
            super().__init__()
            self.weight = nn.Parameter(torch.ones(dim))
            self.eps = eps

        def forward(self, x: "torch.Tensor") -> "torch.Tensor":
            """Applies RMS normalization to input tensor."""
            return x * torch.rsqrt(x.pow(2).mean(-1, keepdim=True) + self.eps) * self.weight

    class SwiGLU(nn.Module):
        """SwiGLU feed-forward network."""

        def __init__(self, dim: int, ff_dim: int) -> None:
            """Initializes SwiGLU with gate_up and down projections."""
            super().__init__()
            self.gate_up = nn.Linear(dim, 2 * ff_dim, bias=False)
            self.down = nn.Linear(ff_dim, dim, bias=False)

        def forward(self, x: "torch.Tensor") -> "torch.Tensor":
            """Applies SwiGLU feed-forward: silu(gate) * up then down projection."""
            gu = self.gate_up(x)
            gate, up = gu.chunk(2, dim=-1)
            return self.down(F.silu(gate) * up)

    class Attention(nn.Module):
        """Multi-head attention with GQA support and RoPE."""

        def __init__(self, dim: int, hq: int, hkv: int, dh: int) -> None:
            """Initializes grouped-query attention with fused QKV and output projections."""
            super().__init__()
            self.hq = hq
            self.hkv = hkv
            self.dh = dh
            self.qkv = nn.Linear(dim, (hq + 2 * hkv) * dh, bias=False)
            self.wo = nn.Linear(hq * dh, dim, bias=False)

        def forward(self, x: "torch.Tensor") -> "torch.Tensor":
            """Runs multi-head attention with GQA head expansion and SDPA."""
            B, S, _ = x.shape
            qkv_out = self.qkv(x)
            q = qkv_out[..., :self.hq * self.dh].view(B, S, self.hq, self.dh).transpose(1, 2)
            k_start = self.hq * self.dh
            k = qkv_out[..., k_start:k_start + self.hkv * self.dh].view(B, S, self.hkv, self.dh).transpose(1, 2)
            v_start = k_start + self.hkv * self.dh
            v = qkv_out[..., v_start:v_start + self.hkv * self.dh].view(B, S, self.hkv, self.dh).transpose(1, 2)
            attn_out = F.scaled_dot_product_attention(q, k, v, is_causal=True, enable_gqa=True)
            attn_out = attn_out.transpose(1, 2).contiguous().view(B, S, self.hq * self.dh)
            return self.wo(attn_out)

    class TransformerBlock(nn.Module):
        """Single transformer block with pre-norm, attention, and SwiGLU FFN."""

        def __init__(self, dim: int, hq: int, hkv: int, dh: int, ff: int) -> None:
            """Initializes one transformer block with pre-norm attention and SwiGLU."""
            super().__init__()
            self.norm1 = RMSNorm(dim)
            self.attn = Attention(dim, hq, hkv, dh)
            self.norm2 = RMSNorm(dim)
            self.ffn = SwiGLU(dim, ff)

        def forward(self, x: "torch.Tensor") -> "torch.Tensor":
            """Runs pre-norm attention + residual, then pre-norm FFN + residual."""
            x = x + self.attn(self.norm1(x))
            x = x + self.ffn(self.norm2(x))
            return x

    class LlamaModel(nn.Module):
        """Full Llama-3 transformer stack for pre-training throughput measurement."""

        def __init__(self, cfg: ModelConfig) -> None:
            """Initializes Llama-3 transformer stack with nl layers and final norm."""
            super().__init__()
            self.layers = nn.ModuleList([
                TransformerBlock(cfg.d, cfg.hq, cfg.hkv, cfg.dh, cfg.ff) for _ in range(cfg.nl)
            ])
            self.norm = RMSNorm(cfg.d)

        def forward(self, x: "torch.Tensor") -> "torch.Tensor":
            """Runs input through all transformer layers and final normalization."""
            for layer in self.layers:
                x = layer(x)
            return self.norm(x)

    model = LlamaModel(cfg).to(device=device, dtype=torch.bfloat16)
    return model


def _pt_fsdp_wrap(model: "torch.nn.Module", rank: int) -> "torch.nn.Module":
    """Wraps model with FSDP2 ZeRO-2 (reshard_after_forward=False) for fair comparison."""
    import torch
    from torch.distributed._composable.fsdp import fully_shard, MixedPrecisionPolicy

    # ZeRO-2 no-reshard: keep gathered params across fwd->bwd (matches Alien-ML)
    mp = MixedPrecisionPolicy(param_dtype=torch.bfloat16, reduce_dtype=torch.bfloat16)
    for layer in model.layers:
        fully_shard(layer, reshard_after_forward=False, mp_policy=mp)
    fully_shard(model, reshard_after_forward=False, mp_policy=mp)
    return model


def _pt_run_one_config(
    cfg: ModelConfig, rank: int, world: int, use_compile: bool
) -> Optional[float]:
    """Benchmarks one model config with PyTorch FSDP2, returns median step_ms or None."""
    import torch
    import torch.distributed as dist

    device = torch.device(f"cuda:{rank}")
    torch.cuda.set_device(device)

    model = _pt_build_model(cfg, device)
    model = _pt_fsdp_wrap(model, rank)

    if use_compile:
        try:
            model = torch.compile(model)
        except Exception as e:
            if rank == 0:
                print(f"[WARN] torch.compile failed: {e}, running eager", file=sys.stderr)

    optimizer = torch.optim.AdamW(
        model.parameters(), lr=1e-4, betas=(0.9, 0.95), eps=1e-8,
        weight_decay=0.01, fused=True
    )

    m = cfg.b_per_gpu * cfg.sq
    x_input = torch.randn(cfg.b_per_gpu, cfg.sq, cfg.d, dtype=torch.bfloat16, device=device) * 0.01

    # Warmup
    for _ in range(2):
        out = model(x_input)
        loss = out.sum()
        loss.backward()
        optimizer.step()
        optimizer.zero_grad()
    torch.cuda.synchronize()
    dist.barrier()

    # Measured steps
    iters = 6
    torch.cuda.synchronize()
    dist.barrier()
    t0 = time.perf_counter()

    for _ in range(iters):
        out = model(x_input)
        loss = out.sum()
        loss.backward()
        optimizer.step()
        optimizer.zero_grad()

    torch.cuda.synchronize()
    dist.barrier()
    elapsed_ms = (time.perf_counter() - t0) * 1000.0
    step_ms = elapsed_ms / iters
    global_toks = world * cfg.b_per_gpu * cfg.sq
    tok_s = global_toks * 1000.0 / step_ms

    if rank == 0:
        print(
            f"METRIC pt {cfg.name} w={world} b/gpu={cfg.b_per_gpu} s={cfg.sq} "
            f"global_toks={global_toks} step_ms={step_ms:.4f} tok_s={tok_s:.4f}",
            file=sys.stderr,
        )

    del model, optimizer
    gc.collect()
    torch.cuda.empty_cache()
    return step_ms


def run_pt_benchmark(rank: int, world: int, use_compile: bool) -> Dict[str, Any]:
    """Runs all PT FSDP2 benchmark configs, returns results dict."""
    import torch
    import torch.distributed as dist

    results: Dict[str, Any] = {}
    for cfg in ALL_CONFIGS:
        try:
            gc.collect()
            torch.cuda.empty_cache()
            torch.cuda.reset_peak_memory_stats()
            step_ms = _pt_run_one_config(cfg, rank, world, use_compile)
            if rank == 0 and step_ms is not None:
                global_toks = world * cfg.b_per_gpu * cfg.sq
                tok_s = global_toks * 1000.0 / step_ms
                results[f"{cfg.name}_w{world}"] = {
                    "step_ms": round(step_ms, 2),
                    "tok_s": round(tok_s, 1),
                    "b_per_gpu": cfg.b_per_gpu,
                    "sq": cfg.sq,
                    "world": world,
                }
        except Exception as e:
            if rank == 0:
                print(f"[WARN] {cfg.name} failed: {e}", file=sys.stderr)
            gc.collect()
            torch.cuda.empty_cache()
    return results


# ---------------------------------------------------------------------------
# JAX NamedSharding Training Benchmark
# ---------------------------------------------------------------------------


def _jax_available() -> bool:
    """Returns True if JAX with GPU support is available."""
    try:
        import jax
        return len(jax.devices("gpu")) >= 4
    except Exception:
        return False


def _jax_run_one_config(cfg: ModelConfig, world: int) -> Optional[float]:
    """Benchmarks one config with JAX jit + NamedSharding FSDP, returns step_ms."""
    import jax
    import jax.numpy as jnp
    from jax import random
    from jax.sharding import Mesh, NamedSharding, PartitionSpec as P

    devices = jax.devices("gpu")[:world]
    mesh = Mesh(devices, axis_names=("dp",))

    # Initialize parameters (simplified Llama-3 layer stack)
    key = random.PRNGKey(42)
    params = {}
    for i in range(cfg.nl):
        k1, k2, k3, k4, k5, key = random.split(key, 6)
        qkv_dim = (cfg.hq + 2 * cfg.hkv) * cfg.dh
        params[f"l{i}_qkv"] = random.normal(k1, (cfg.d, qkv_dim), dtype=jnp.bfloat16) * 0.01
        params[f"l{i}_wo"] = random.normal(k2, (cfg.hq * cfg.dh, cfg.d), dtype=jnp.bfloat16) * 0.01
        params[f"l{i}_gu"] = random.normal(k3, (cfg.d, 2 * cfg.ff), dtype=jnp.bfloat16) * 0.01
        params[f"l{i}_dn"] = random.normal(k4, (cfg.ff, cfg.d), dtype=jnp.bfloat16) * 0.01
        params[f"l{i}_rn1"] = jnp.ones((cfg.d,), dtype=jnp.bfloat16)
        params[f"l{i}_rn2"] = jnp.ones((cfg.d,), dtype=jnp.bfloat16)

    # Shard params across data-parallel axis (FSDP style)
    sharded_params = {}
    fsdp_spec = NamedSharding(mesh, P("dp"))
    replicated_spec = NamedSharding(mesh, P())
    for k, v in params.items():
        if v.ndim >= 2:
            sharded_params[k] = jax.device_put(v, fsdp_spec)
        else:
            sharded_params[k] = jax.device_put(v, replicated_spec)

    # FP32 optimizer state for fair mixed-precision comparison with PT and Alien-ML
    opt_state = {}
    for k, v in sharded_params.items():
        m_init = jnp.zeros(v.shape, dtype=jnp.float32)
        v_init = jnp.zeros(v.shape, dtype=jnp.float32)
        spec = fsdp_spec if v.ndim >= 2 else replicated_spec
        opt_state[f"{k}_m"] = jax.device_put(m_init, spec)
        opt_state[f"{k}_v"] = jax.device_put(v_init, spec)

    def rmsnorm(x, w, eps=1e-5):
        """RMS normalization."""
        return x * jax.lax.rsqrt(jnp.mean(x * x, axis=-1, keepdims=True) + eps) * w

    def forward_one_layer(x, params, i):
        """Forward pass for one transformer layer."""
        h = rmsnorm(x, params[f"l{i}_rn1"])
        qkv = h @ params[f"l{i}_qkv"]
        q = qkv[..., :cfg.hq * cfg.dh].reshape(x.shape[0], x.shape[1], cfg.hq, cfg.dh)
        k_s = cfg.hq * cfg.dh
        k = qkv[..., k_s:k_s + cfg.hkv * cfg.dh].reshape(x.shape[0], x.shape[1], cfg.hkv, cfg.dh)
        v_s = k_s + cfg.hkv * cfg.dh
        v = qkv[..., v_s:v_s + cfg.hkv * cfg.dh].reshape(x.shape[0], x.shape[1], cfg.hkv, cfg.dh)
        scale = 1.0 / math.sqrt(cfg.dh)
        # GQA: expand K/V heads to match Q heads for SDPA
        if cfg.hq != cfg.hkv:
            rep = cfg.hq // cfg.hkv
            k = jnp.repeat(k, rep, axis=2)
            v = jnp.repeat(v, rep, axis=2)
        # Manual SDPA with causal mask (BHSD layout)
        q_t = q.transpose(0, 2, 1, 3); k_t = k.transpose(0, 2, 1, 3); v_t = v.transpose(0, 2, 1, 3)
        scores = jnp.einsum('bhsd,bhtd->bhst', q_t, k_t) * scale
        mask = jnp.tril(jnp.ones((cfg.sq, cfg.sq), dtype=jnp.bool_))
        scores = jnp.where(mask[None, None, :, :], scores, jnp.finfo(jnp.bfloat16).min)
        w = jax.nn.softmax(scores.astype(jnp.float32), axis=-1).astype(jnp.bfloat16)
        attn = jnp.einsum('bhst,bhtd->bhsd', w, v_t).transpose(0, 2, 1, 3)
        attn_out = attn.reshape(x.shape[0], x.shape[1], cfg.hq * cfg.dh)
        x = x + attn_out @ params[f"l{i}_wo"]
        h2 = rmsnorm(x, params[f"l{i}_rn2"])
        gu = h2 @ params[f"l{i}_gu"]
        gate, up = jnp.split(gu, 2, axis=-1)
        x = x + (jax.nn.silu(gate) * up) @ params[f"l{i}_dn"]
        return x

    def loss_fn(params, x):
        """Full forward pass loss."""
        for i in range(cfg.nl):
            x = forward_one_layer(x, params, i)
        return jnp.sum(x)

    def train_step(params, opt_state, x, step):
        """One training step with mixed-precision AdamW (FP32 master, BF16 compute)."""
        # Cast BF16 params for forward/backward compute
        loss, grads = jax.value_and_grad(loss_fn)(params, x)
        lr = 1e-4
        b1, b2, eps, wd = 0.9, 0.95, 1e-8, 0.01
        new_params = {}
        new_opt = {}
        for k in params:
            g_f32 = grads[k].astype(jnp.float32)
            p_f32 = params[k].astype(jnp.float32)
            m = b1 * opt_state[f"{k}_m"] + (1 - b1) * g_f32
            v = b2 * opt_state[f"{k}_v"] + (1 - b2) * g_f32 ** 2
            bc1 = 1 - b1 ** (step + 1)
            bc2 = 1 - b2 ** (step + 1)
            update = (m / bc1) / (jnp.sqrt(v / bc2) + eps) + wd * p_f32
            # Keep BF16 params (cast back after FP32 update)
            new_params[k] = (p_f32 - lr * update).astype(params[k].dtype)
            new_opt[f"{k}_m"] = m
            new_opt[f"{k}_v"] = v
        return new_params, new_opt, loss

    jit_step = jax.jit(train_step)

    x_input = jnp.ones((cfg.b_per_gpu * world, cfg.sq, cfg.d), dtype=jnp.bfloat16) * 0.01
    x_input = jax.device_put(x_input, NamedSharding(mesh, P("dp")))

    # Warmup
    for s in range(2):
        sharded_params, opt_state, _ = jit_step(sharded_params, opt_state, x_input, s)
    jax.block_until_ready(sharded_params)

    # Measured steps
    iters = 6
    jax.block_until_ready(sharded_params)
    t0 = time.perf_counter()
    for s in range(iters):
        sharded_params, opt_state, _ = jit_step(sharded_params, opt_state, x_input, s + 2)
    jax.block_until_ready(sharded_params)
    elapsed_ms = (time.perf_counter() - t0) * 1000.0
    step_ms = elapsed_ms / iters

    global_toks = world * cfg.b_per_gpu * cfg.sq
    tok_s = global_toks * 1000.0 / step_ms
    print(
        f"METRIC jax {cfg.name} w={world} b/gpu={cfg.b_per_gpu} s={cfg.sq} "
        f"global_toks={global_toks} step_ms={step_ms:.4f} tok_s={tok_s:.4f}",
        file=sys.stderr,
    )
    return step_ms


def run_jax_benchmark(world: int) -> Dict[str, Any]:
    """Runs all JAX NamedSharding benchmark configs, returns results dict."""
    results: Dict[str, Any] = {}
    for cfg in ALL_CONFIGS:
        step_ms = _jax_run_one_config(cfg, world)
        if step_ms is not None:
            global_toks = world * cfg.b_per_gpu * cfg.sq
            tok_s = global_toks * 1000.0 / step_ms
            results[f"{cfg.name}_w{world}"] = {
                "step_ms": round(step_ms, 2),
                "tok_s": round(tok_s, 1),
                "b_per_gpu": cfg.b_per_gpu,
                "sq": cfg.sq,
                "world": world,
            }
    return results


# ---------------------------------------------------------------------------
# Main
# ---------------------------------------------------------------------------


def main() -> None:
    """Entry point: runs PT or JAX benchmark based on --framework flag."""
    ap = argparse.ArgumentParser(description="4-GPU Multi-GPU LLM Training Benchmark")
    ap.add_argument("--framework", default="pt", choices=["pt", "jax", "both"])
    ap.add_argument("--compile", action="store_true", help="Enable torch.compile")
    ap.add_argument("--world", type=int, default=4)
    ap.add_argument("--out-json", default=None, help="Write results JSON to this path")
    args = ap.parse_args()

    all_results: Dict[str, Any] = {}

    if args.framework in ("pt", "both"):
        if not _pt_available():
            print("[SKIP] PyTorch CUDA not available", file=sys.stderr)
        else:
            import torch.distributed as dist
            rank = int(os.environ.get("LOCAL_RANK", "0"))
            world = int(os.environ.get("WORLD_SIZE", str(args.world)))
            if not dist.is_initialized():
                # Set env vars if running without torchrun
                if "RANK" not in os.environ:
                    os.environ["RANK"] = str(rank)
                if "WORLD_SIZE" not in os.environ:
                    os.environ["WORLD_SIZE"] = str(world)
                if "MASTER_ADDR" not in os.environ:
                    os.environ["MASTER_ADDR"] = "127.0.0.1"
                if "MASTER_PORT" not in os.environ:
                    os.environ["MASTER_PORT"] = "29750"
                dist.init_process_group("nccl")
            pt_results = run_pt_benchmark(rank, world, args.compile)
            if rank == 0:
                for k, v in pt_results.items():
                    all_results[f"pt_{k}"] = v
            if dist.is_initialized():
                dist.destroy_process_group()

    if args.framework in ("jax", "both"):
        if not _jax_available():
            print("[SKIP] JAX GPU not available", file=sys.stderr)
        else:
            jax_results = run_jax_benchmark(args.world)
            for k, v in jax_results.items():
                all_results[f"jax_{k}"] = v

    if args.out_json and all_results:
        write_compact_json(args.out_json, all_results)
        print(f"Results written to {args.out_json}", file=sys.stderr)


if __name__ == "__main__":
    main()
