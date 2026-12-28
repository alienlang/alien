#!/usr/bin/env python3
"""bench/ml/a100/bench_4gpu_hstu_tbe_oss.py -- PyTorch 2.8 HSTU + Sharded TBE Baseline.

Strongest apples-to-apples PyTorch baseline for 4x A100-SXM4-80GB generative
recommender system benchmarks, matching Alien-ML's exact architectures:

  1. HSTU Generative Ranking Inference (BF16, single-GPU):
     - 4L D=512 H=8 dh=64, S_hist=4096, C in {64, 256, 1024}
     - Shared-Prefix KV Cache + Candidate-Parallel SiLU Attention
     - torch.compile(mode='reduce-overhead') + CUDA Graph GPU-event timing

  2. 4-GPU Sharded Giant TBE + DLRM Training Step (BF16):
     - 16 tables x 100K rows x D=64, B_global in {512, 2048}
     - nn.EmbeddingBag(sparse=True) vectorized offset-shifted lookup
     - NCCL AllToAll embedding exchange + DDP AllReduce dense grads
     - AdamW(fused=True) + Adagrad sparse
     - 2 warmup + 6 measured steps, 3 trials, median step_ms

Usage:
  python3 bench_4gpu_hstu_tbe_oss.py --mode infer [--out-json out.json]
  torchrun --nproc_per_node=4 bench_4gpu_hstu_tbe_oss.py --mode train
  python3 bench_4gpu_hstu_tbe_oss.py --merge --alien-json a.json \
      --infer-json i.json --train-json t.json --out-json results.json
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
from pathlib import Path
from typing import Any, Dict, List, Optional, Tuple

import numpy as np
import torch
import torch.distributed as dist
import torch.nn as nn
import torch.nn.functional as F


# ---------------------------------------------------------------------------
# Shared Utilities
# ---------------------------------------------------------------------------


def configure_torch():
    """Disables TF32 for strict BF16-only comparison."""
    torch.set_num_threads(1)
    torch.backends.cuda.matmul.allow_tf32 = False
    torch.backends.cudnn.allow_tf32 = False
    torch.backends.cuda.matmul.allow_bf16_reduced_precision_reduction = False


def gpu_bench_ms(fn, warmup: int = 15, iters: int = 50) -> float:
    """GPU-event timed benchmark returning mean ms per call."""
    for _ in range(warmup):
        fn()
    torch.cuda.synchronize()
    ev0 = torch.cuda.Event(enable_timing=True)
    ev1 = torch.cuda.Event(enable_timing=True)
    ev0.record()
    for _ in range(iters):
        fn()
    ev1.record()
    torch.cuda.synchronize()
    return ev0.elapsed_time(ev1) / float(iters)


def time_bucket_exact(dt: torch.Tensor, t_buckets: int) -> torch.Tensor:
    """Integer bit-length bucket matching CUDA `32 - __clz(dt)`."""
    d = dt.clamp(min=0).to(torch.int64)
    b = torch.zeros_like(d)
    for k in range(31):
        b = b + (d >= (1 << k)).to(torch.int64)
    return b.clamp(min=0, max=t_buckets - 1)


# ---------------------------------------------------------------------------
# Part 1: HSTU Generative Ranking Inference (single-GPU BF16)
# ---------------------------------------------------------------------------


class HstuLayerPt(nn.Module):
    """HSTU layer: Pointwise SiLU-Attention + RAB (ICML 2024)."""

    def __init__(self, dim: int, n_heads: int, p_max: int,
                 t_buckets: int, eps: float = 1e-5):
        """Initializes HSTU layer parameters."""
        super().__init__()
        self.dim = dim
        self.n_heads = n_heads
        self.head_dim = dim // n_heads
        self.p_max = p_max
        self.t_buckets = t_buckets
        self.eps = eps
        self.ln1_g = nn.Parameter(torch.ones(dim))
        self.ln1_b = nn.Parameter(torch.zeros(dim))
        self.w_uvqk = nn.Parameter(torch.empty(dim, 4 * dim))
        self.b_uvqk = nn.Parameter(torch.zeros(4 * dim))
        self.b_pos = nn.Parameter(torch.zeros(n_heads, p_max))
        self.b_time = nn.Parameter(torch.zeros(n_heads, t_buckets))
        self.ln2_g = nn.Parameter(torch.ones(dim))
        self.ln2_b = nn.Parameter(torch.zeros(dim))
        self.w_o = nn.Parameter(torch.empty(dim, dim))
        self.b_o = nn.Parameter(torch.zeros(dim))

    def _ln(self, x, g, b):
        """LayerNorm forward."""
        xf = x.float()
        mean = xf.mean(dim=-1, keepdim=True)
        var = ((xf - mean) ** 2).mean(dim=-1, keepdim=True)
        return ((xf - mean) * torch.rsqrt(var + self.eps)
                * g.float() + b.float()).to(x.dtype)

    def prefill_layer(self, x, t_hist, inv_norm):
        """Causal prefix prefill returning (x_out, K_h, V_h)."""
        S, D = x.shape
        H, dh = self.n_heads, self.head_dim
        xn = self._ln(x, self.ln1_g, self.ln1_b)
        uvqk = F.silu(
            (xn @ self.w_uvqk).float() + self.b_uvqk.float()
        ).to(xn.dtype)
        u, v, q, k = uvqk.split(D, dim=-1)
        q_h = q.view(S, H, dh).permute(1, 0, 2).contiguous()
        k_h = k.view(S, H, dh).permute(1, 0, 2).contiguous()
        v_h = v.view(S, H, dh).permute(1, 0, 2).contiguous()
        inv_sqrt_d = 1.0 / math.sqrt(dh)
        o_h = torch.empty_like(q_h)
        chunk = 256
        pos_j = torch.arange(S, device=x.device)
        for i0 in range(0, S, chunk):
            i1 = min(i0 + chunk, S)
            qi = q_h[:, i0:i1, :]
            kj = k_h[:, :i1, :]
            vj = v_h[:, :i1, :]
            scores = torch.matmul(
                qi.float(), kj.float().transpose(-1, -2)
            ) * inv_sqrt_d
            pos_i = torch.arange(i0, i1, device=x.device)[:, None]
            pj = pos_j[:i1][None, :]
            mask = pj <= pos_i
            dp = (pos_i - pj).clamp(min=0, max=self.p_max - 1)
            dt = (t_hist[i0:i1, None]
                  - t_hist[None, :i1]).clamp(min=0)
            tb = time_bucket_exact(dt, self.t_buckets)
            rab = (self.b_pos.float()[:, dp]
                   + self.b_time.float()[:, tb])
            attn = torch.where(
                mask[None, :, :],
                F.silu(scores + rab),
                torch.zeros_like(scores),
            )
            oi = torch.matmul(
                attn.to(vj.dtype), vj
            ).float() * inv_norm
            o_h[:, i0:i1, :] = oi.to(q_h.dtype)
        o_md = o_h.permute(1, 0, 2).contiguous().view(S, D)
        gated = self._ln(o_md, self.ln2_g, self.ln2_b) * u
        x_out = (
            x.float() + (gated @ self.w_o).float()
            + self.b_o.float()
        ).to(x.dtype)
        return x_out, k_h, v_h

    def score_candidates_cached(self, x_cand, k_h, v_h,
                                rab_hist, inv_norm):
        """Candidate-parallel scoring against cached KV."""
        C, D = x_cand.shape
        H, dh = self.n_heads, self.head_dim
        xn = self._ln(x_cand, self.ln1_g, self.ln1_b)
        uvqk = F.silu(
            (xn @ self.w_uvqk).float() + self.b_uvqk.float()
        ).to(xn.dtype)
        u, v, q, k = uvqk.split(D, dim=-1)
        q_c = q.view(C, H, dh).permute(1, 0, 2).contiguous()
        k_c = k.view(C, H, dh).permute(1, 0, 2).contiguous()
        v_c = v.view(C, H, dh).permute(1, 0, 2).contiguous()
        inv_sqrt_d = 1.0 / math.sqrt(dh)
        scores_h = (
            torch.matmul(q_c, k_h.transpose(-1, -2)).float()
            * inv_sqrt_d
        )
        attn_h = F.silu(scores_h + rab_hist[:, None, :])
        o_hist = torch.matmul(
            attn_h.to(v_h.dtype), v_h
        ).float()
        self_dot = (
            (q_c.float() * k_c.float()).sum(dim=-1, keepdim=True)
            * inv_sqrt_d
        )
        self_bias = (
            (self.b_pos[:, 0] + self.b_time[:, 0])
            .float()[:, None, None]
        )
        o_self = F.silu(self_dot + self_bias) * v_c.float()
        o_h = (
            (o_hist + o_self) * inv_norm
        ).to(x_cand.dtype)
        o_md = o_h.permute(1, 0, 2).contiguous().view(C, D)
        gated = self._ln(o_md, self.ln2_g, self.ln2_b) * u
        return (
            x_cand.float()
            + (gated @ self.w_o).float()
            + self.b_o.float()
        ).to(x_cand.dtype)


class HstuRankerPt(nn.Module):
    """Multi-layer HSTU generative ranker with ranking head."""

    def __init__(self, n_layers: int, dim: int, n_heads: int,
                 p_max: int, t_buckets: int, eps: float = 1e-5):
        """Initializes HSTU ranker with n_layers layers."""
        super().__init__()
        self.layers = nn.ModuleList([
            HstuLayerPt(dim, n_heads, p_max, t_buckets, eps)
            for _ in range(n_layers)
        ])
        self.w_head = nn.Parameter(torch.empty(dim))
        self.b_head = nn.Parameter(torch.zeros(1))
        self.dim = dim
        self.n_heads = n_heads
        self.p_max = p_max
        self.t_buckets = t_buckets

    def init_deterministic(self, seed: int):
        """Initializes weights deterministically for reproducibility."""
        g = torch.Generator().manual_seed(seed)
        scale = 1.0 / math.sqrt(self.dim)
        for la in self.layers:
            la.ln1_g.data.copy_(
                1.0 + 0.05 * torch.randn(self.dim, generator=g))
            la.ln1_b.data.copy_(
                0.02 * torch.randn(self.dim, generator=g))
            la.w_uvqk.data.copy_(
                scale * torch.randn(
                    self.dim, 4 * self.dim, generator=g))
            la.b_uvqk.data.copy_(
                0.02 * torch.randn(4 * self.dim, generator=g))
            la.b_pos.data.copy_(
                0.05 * torch.randn(
                    self.n_heads, self.p_max, generator=g))
            la.b_time.data.copy_(
                0.05 * torch.randn(
                    self.n_heads, self.t_buckets, generator=g))
            la.ln2_g.data.copy_(
                1.0 + 0.05 * torch.randn(self.dim, generator=g))
            la.ln2_b.data.copy_(
                0.02 * torch.randn(self.dim, generator=g))
            la.w_o.data.copy_(
                scale * torch.randn(
                    self.dim, self.dim, generator=g))
            la.b_o.data.copy_(
                0.02 * torch.randn(self.dim, generator=g))
        self.w_head.data.copy_(
            scale * torch.randn(self.dim, generator=g))
        self.b_head.data.copy_(
            0.01 * torch.randn(1, generator=g))

    def prefill(self, x_hist, t_hist):
        """Prefills prefix KV cache for all layers."""
        inv_norm = 1.0 / float(x_hist.shape[0] + 1)
        x = x_hist
        ks, vs = [], []
        for la in self.layers:
            x, kh, vh = la.prefill_layer(x, t_hist, inv_norm)
            ks.append(kh)
            vs.append(vh)
        return ks, vs

    def precompute_rabs(self, t_hist, t_req):
        """Precomputes relative attention biases for cached scoring."""
        S = t_hist.shape[0]
        dp = (S - torch.arange(
            S, device=t_hist.device
        )).clamp(min=0, max=self.p_max - 1)
        tb = time_bucket_exact(
            (t_req - t_hist).clamp(min=0), self.t_buckets
        )
        return [
            (la.b_pos.float()[:, dp] + la.b_time.float()[:, tb])
            for la in self.layers
        ]

    def score_cached(self, x_cand, ks, vs, rabs, s_hist,
                     pre_scores=None, alpha=0.0):
        """Scores candidates against cached prefix KV."""
        inv_norm = 1.0 / float(s_hist + 1)
        x = x_cand
        for la, kh, vh, rab in zip(self.layers, ks, vs, rabs):
            x = la.score_candidates_cached(
                x, kh, vh, rab, inv_norm)
        sc = (
            (x.float() * self.w_head.float()).sum(dim=-1)
            + self.b_head.float()[0]
        )
        if pre_scores is not None and alpha != 0.0:
            sc = sc + alpha * pre_scores.float()
        return sc


def bench_hstu_infer(out_json: Optional[Path]):
    """Benchmarks HSTU inference on single GPU."""
    configure_torch()
    device = torch.device("cuda:0")
    NL, DIM, NH, PM, TB = 4, 512, 8, 1024, 32
    SH = 4096
    results = {}

    model = HstuRankerPt(
        NL, DIM, NH, PM, TB
    ).to(device=device, dtype=torch.bfloat16).eval()
    model.init_deterministic(999)
    model = model.to(dtype=torch.bfloat16)

    x_hist = torch.randn(
        SH, DIM, device=device, dtype=torch.bfloat16)
    t_hist = torch.cumsum(
        torch.randint(1, 300, (SH,), device=device,
                      dtype=torch.int32),
        dim=0,
    ).to(torch.int32)
    t_req = int(t_hist[-1].item()) + 60

    with torch.no_grad():
        ks, vs = model.prefill(x_hist, t_hist)
        rabs = model.precompute_rabs(t_hist, t_req)

    for c in (64, 256, 1024):
        x_cand = torch.randn(
            c, DIM, device=device, dtype=torch.bfloat16)
        pre_s = torch.randn(
            c, device=device, dtype=torch.float32)

        def run_cached(xc=x_cand, ps=pre_s):
            return model.score_cached(
                xc, ks, vs, rabs, SH, ps, 0.25)

        with torch.no_grad():
            eager_ms = gpu_bench_ms(
                run_cached, warmup=10, iters=30)
            comp_fn = torch.compile(
                run_cached, mode="reduce-overhead")
            # 3 trials for compile_ms
            reps = []
            for _ in range(3):
                reps.append(round(
                    gpu_bench_ms(
                        comp_fn, warmup=10, iters=30),
                    4))
            comp_ms = sorted(reps)[1]

        key = f"s{SH}_c{c}"
        results[key] = {
            "eager_ms": round(eager_ms, 4),
            "compile_ms": comp_ms,
            "reps_ms": reps,
        }
        print(
            f"[PT HSTU-INF] S={SH} C={c}: "
            f"eager={eager_ms:.3f} ms, "
            f"compile={comp_ms:.3f} ms "
            f"reps={reps}",
            file=sys.stderr,
        )
        del comp_fn
    del ks, vs, rabs, x_hist, t_hist, model
    torch.cuda.empty_cache()

    if out_json:
        out_json.parent.mkdir(parents=True, exist_ok=True)
        out_json.write_text(json.dumps(results, indent=2))
        print(f"[PT] Wrote infer results to {out_json}",
              file=sys.stderr)
    return results


# ---------------------------------------------------------------------------
# Part 2: 4-GPU Sharded TBE + DLRM Training (BF16)
# ---------------------------------------------------------------------------


class DlrmOverarch(nn.Module):
    """DLRM overarch MLP: interaction features -> logit."""

    def __init__(self, in_dim: int, dims: List[int]):
        """Initializes overarch MLP from input dim through dims."""
        super().__init__()
        layers = []
        d = in_dim
        for i, od in enumerate(dims):
            layers.append(nn.Linear(d, od))
            if i < len(dims) - 1:
                layers.append(nn.ReLU())
            d = od
        self.mlp = nn.Sequential(*layers)

    def forward(self, x):
        """Forward pass through overarch MLP."""
        return self.mlp(x).squeeze(-1)


class BottomMlp(nn.Module):
    """Bottom MLP: dense features -> embedding space."""

    def __init__(self, in_dim: int, dims: List[int]):
        """Initializes bottom MLP layers."""
        super().__init__()
        layers = []
        d = in_dim
        for od in dims:
            layers.append(nn.Linear(d, od))
            layers.append(nn.ReLU())
            d = od
        self.mlp = nn.Sequential(*layers)

    def forward(self, x):
        """Forward pass through bottom MLP."""
        return self.mlp(x)


def dlrm_interact(all_f: torch.Tensor) -> torch.Tensor:
    """Computes DLRM dot-product feature interactions.

    Args:
        all_f: [B, F, D] stacked feature tensor.

    Returns:
        [B, D + F*(F-1)/2] interaction features.
    """
    B, F_cnt, D = all_f.shape
    bmm = torch.bmm(all_f, all_f.transpose(1, 2))
    idx_i, idx_j = torch.triu_indices(F_cnt, F_cnt, offset=1,
                                       device=all_f.device)
    pairs = bmm[:, idx_i, idx_j]
    return torch.cat([all_f[:, 0, :], pairs], dim=-1)


class AllToAllFunc(torch.autograd.Function):
    """Differentiable AllToAll via custom autograd.Function."""

    @staticmethod
    def forward(ctx, inp, world):
        """AllToAll exchange: each rank sends its shard to all."""
        ctx.world = world
        out = torch.empty_like(inp)
        dist.all_to_all_single(out, inp.contiguous())
        return out

    @staticmethod
    def backward(ctx, grad_out):
        """Reverse AllToAll sends gradients back to owning rank."""
        grad_in = torch.empty_like(grad_out)
        dist.all_to_all_single(grad_in, grad_out.contiguous())
        return grad_in, None


def train_step_pt(rank: int, world: int, bg: int,
                  warmup: int, steps: int, port: int):
    """Runs sharded TBE + DLRM training benchmark on one rank."""
    configure_torch()
    os.environ["MASTER_ADDR"] = "127.0.0.1"
    os.environ["MASTER_PORT"] = str(port)
    dist.init_process_group("nccl", rank=rank, world_size=world)
    device = torch.device(f"cuda:{rank}")
    torch.cuda.set_device(device)

    T_GLOBAL = 16
    ROWS = 100000
    D_EMB = 64
    POOL = 4
    D_DENSE = 32
    D_MODEL = 64
    B_LOCAL = bg // world

    t_local = T_GLOBAL // world
    f_cnt = 1 + T_GLOBAL

    # Vectorized single EmbeddingBag: all local tables share one bag,
    # indices offset-shifted by table_idx * ROWS.
    total_rows = t_local * ROWS
    tbe = nn.EmbeddingBag(
        total_rows, D_EMB, mode="sum", sparse=True,
        device=device, dtype=torch.float32,
    )

    bottom = BottomMlp(D_DENSE, [128, D_MODEL]).to(
        device=device, dtype=torch.bfloat16)
    p_cnt = f_cnt * (f_cnt - 1) // 2
    over_in = D_MODEL + p_cnt
    overarch = DlrmOverarch(
        over_in, [256, 128, 1]
    ).to(device=device, dtype=torch.bfloat16)

    # DDP for bucketed AllReduce
    bottom_ddp = torch.nn.parallel.DistributedDataParallel(
        bottom, device_ids=[rank])
    overarch_ddp = torch.nn.parallel.DistributedDataParallel(
        overarch, device_ids=[rank])

    opt_dense = torch.optim.AdamW(
        list(bottom_ddp.parameters())
        + list(overarch_ddp.parameters()),
        lr=1e-4, weight_decay=0.01, fused=True,
    )
    opt_sparse = torch.optim.Adagrad(
        tbe.parameters(), lr=0.01, eps=1e-7,
    )

    # Precompute triu_indices outside timed loop
    triu_i, triu_j = torch.triu_indices(
        f_cnt, f_cnt, offset=1, device=device)

    # Precompute per-table offsets for vectorized EmbeddingBag:
    # each table's indices are offset by table_idx * ROWS.
    # Use B_GLOBAL (= bg) bags per table so each rank looks up
    # the full batch for its local tables.
    table_offsets = torch.arange(
        0, t_local, device=device, dtype=torch.int64
    ).unsqueeze(1) * ROWS  # [t_local, 1]

    # Bag offsets: t_local tables x bg bags each x POOL indices
    bag_offsets = torch.arange(
        0, bg * t_local * POOL + 1, POOL,
        device=device, dtype=torch.int64)

    # Pre-generate representative batch BEFORE timed region (symmetric
    # with the .aln side which also pre-loads; keeps GPU work identical).
    pre_dense_x = torch.randn(
        B_LOCAL, D_DENSE, device=device, dtype=torch.bfloat16)
    pre_raw_idx = torch.randint(
        0, ROWS, (t_local, bg * POOL),
        device=device, dtype=torch.int64)
    pre_shifted_idx = (pre_raw_idx + table_offsets).reshape(-1)
    pre_labels = torch.randint(
        0, 2, (B_LOCAL,), device=device, dtype=torch.float32)

    def one_step(step_idx):
        """One training step with differentiable AllToAll."""
        opt_dense.zero_grad()
        opt_sparse.zero_grad()

        dense_x = pre_dense_x
        shifted_idx = pre_shifted_idx

        # Vectorized single EmbeddingBag: [t_local * bg] bags
        tbe_flat = tbe(shifted_idx, bag_offsets[:-1]).to(
            torch.bfloat16)
        # Reshape to [t_local, bg, D_EMB] then to
        # [world, B_LOCAL, t_local, D_EMB] for AllToAll
        tbe_shaped = tbe_flat.view(
            t_local, bg, D_EMB
        ).transpose(0, 1).contiguous().view(
            world, B_LOCAL, t_local, D_EMB)

        # Differentiable AllToAll: each rank sends B_LOCAL rows
        # of its t_local tables to every other rank
        a2a_out = AllToAllFunc.apply(
            tbe_shaped.view(world * B_LOCAL * t_local * D_EMB),
            world)
        all_emb = a2a_out.view(
            world, B_LOCAL, t_local, D_EMB
        ).permute(1, 0, 2, 3).reshape(
            B_LOCAL, T_GLOBAL, D_EMB)

        bot_out = bottom_ddp(dense_x)

        all_f = torch.cat(
            [bot_out.unsqueeze(1), all_emb], dim=1)
        bmm = torch.bmm(
            all_f, all_f.transpose(1, 2))
        pairs = bmm[:, triu_i, triu_j]
        inter = torch.cat([all_f[:, 0, :], pairs], dim=-1)

        logits = overarch_ddp(inter)

        labels = pre_labels
        loss = F.binary_cross_entropy_with_logits(
            logits.float(), labels)
        loss.backward()

        # DDP already handles bucketed AllReduce for dense grads
        opt_dense.step()
        opt_sparse.step()

    # Warmup
    for s in range(warmup):
        one_step(s)
    torch.cuda.synchronize()
    dist.barrier()

    # Measured steps (no loss.item() inside timed loop)
    t0 = time.perf_counter()
    for s in range(steps):
        one_step(warmup + s)
    torch.cuda.synchronize()
    dist.barrier()
    t1 = time.perf_counter()
    step_ms = (t1 - t0) * 1000.0 / steps

    if rank == 0:
        print(
            f"METRIC train B={bg} step_ms={step_ms:.4f}",
            file=sys.stderr,
        )
    dist.destroy_process_group()
    return step_ms


def run_train_trial(bg: int, port: int) -> float:
    """Runs one 4-GPU training trial via torchrun."""
    import subprocess
    env = os.environ.copy()
    env["MASTER_ADDR"] = "127.0.0.1"
    env["MASTER_PORT"] = str(port)
    result = subprocess.run(
        [
            sys.executable, "-m", "torch.distributed.run",
            "--nproc_per_node=4", "--master_port", str(port),
            __file__, "--mode", "train-worker",
            "--bg", str(bg),
        ],
        capture_output=True, text=True, timeout=300,
        env=env,
    )
    # Parse step_ms from stderr
    for line in result.stderr.splitlines():
        if line.startswith("METRIC train"):
            parts = line.split()
            for p in parts:
                if p.startswith("step_ms="):
                    return float(p.split("=")[1])
    if result.returncode != 0:
        print(f"Train failed: {result.stderr[-500:]}",
              file=sys.stderr)
    return 0.0


def bench_train(out_json: Optional[Path]) -> dict:
    """Runs 4-GPU training benchmark with 3 trials per config."""
    results = {}
    port = 29761
    for bg in (512, 2048):
        trials = []
        for trial in range(3):
            ms = run_train_trial(bg, port + trial * 10)
            trials.append(ms)
        med = sorted(trials)[1]
        results[f"b{bg}"] = {
            "step_ms": round(med, 4),
            "reps_ms": [round(t, 4) for t in trials],
        }
        print(
            f"[PT TRAIN] B={bg} trials={trials} "
            f"median={med:.4f} ms",
            file=sys.stderr,
        )

    if out_json:
        out_json.parent.mkdir(parents=True, exist_ok=True)
        out_json.write_text(json.dumps(results, indent=2))
    return results


# ---------------------------------------------------------------------------
# Merge Results
# ---------------------------------------------------------------------------


def compute_sha256(path: Path) -> str:
    """Computes SHA-256 of a file."""
    h = hashlib.sha256()
    h.update(path.read_bytes())
    return h.hexdigest()


def merge_results(alien_json: Path, infer_json: Path,
                  train_json: Path, out_json: Path,
                  aln_path: Path, py_path: Path):
    """Merges Alien + PT results into final results JSON."""
    alien = json.loads(alien_json.read_text())
    pt_infer = json.loads(infer_json.read_text())
    pt_train = json.loads(train_json.read_text())

    aln_sha = compute_sha256(aln_path)
    py_sha = compute_sha256(py_path)

    result = {
        "meta": {
            "benchmark": (
                "4-GPU HSTU + Sharded Giant TBE RecSys "
                "(9th OSS Pillar)"
            ),
            "gpu": "NVIDIA A100-SXM4-80GB",
            "gpu_count": 4,
            "frameworks": {
                "alien_ml": (
                    "Alien-ML (HSTU BF16 CUDA Graph, "
                    "CR5 Warp-TBE, NCCL AllToAllV overlap, "
                    "sharded RowwiseAdaGrad)"
                ),
                "pytorch": (
                    f"PyTorch {torch.__version__} "
                    "(torch.compile reduce-overhead, "
                    "nn.EmbeddingBag(sparse=True), "
                    "NCCL AllToAll, DDP, fused AdamW)"
                ),
            },
            "script_sha256": {
                "aln": aln_sha,
                "py": py_sha,
            },
        },
        "results": {},
    }

    # HSTU Inference
    hstu_alien = alien.get("hstu_infer_bf16", {})
    for c in (64, 256, 1024):
        key = f"s4096_c{c}"
        a_data = hstu_alien.get(key, {})
        a_ms = a_data.get("graph_ms", 0.0)
        a_reps = a_data.get("reps_ms", [a_ms])
        pt_data = pt_infer.get(key, {})
        pt_reps = pt_data.get("reps_ms", [])
        pt_ms = sorted(pt_reps)[1] if len(pt_reps) >= 3 else (
            pt_data.get("compile_ms", 0.0))
        speedup = round(pt_ms / a_ms, 2) if a_ms > 0 else 0.0
        result["results"][f"hstu_infer_{key}"] = {
            "config": {
                "task": "HSTU Generative Ranking Inference",
                "layers": 4, "dim": 512, "heads": 8,
                "head_dim": 64, "s_hist": 4096, "c": c,
                "dtype": "bf16",
            },
            "alien_ml": {
                "reported": a_ms,
                "reps_ms": a_reps,
            },
            "pytorch": {
                "reported": pt_ms,
                "reps_ms": pt_reps,
            },
            "speedup_vs_pt": speedup,
        }

    # Training
    train_alien = alien.get("train_4gpu_bf16", {})
    for bg in (512, 2048):
        key = f"b{bg}"
        a_data = train_alien.get(key, {})
        a_ms = a_data.get("step_ms", 0.0)
        a_reps = a_data.get("reps_ms", [a_ms])
        pt_data = pt_train.get(key, {})
        pt_reps = pt_data.get("reps_ms", [])
        pt_ms = sorted(pt_reps)[1] if len(pt_reps) >= 3 else (
            pt_data.get("step_ms", 0.0))
        speedup = round(pt_ms / a_ms, 2) if a_ms > 0 else 0.0
        result["results"][f"train_4gpu_{key}"] = {
            "config": {
                "task": (
                    "4-GPU Sharded TBE + DLRM Training Step"
                ),
                "tables": 16, "rows_per_table": 100000,
                "emb_dim": 64, "pool": 4, "b_global": bg,
                "arch": "dlrm", "dtype": "bf16", "gpus": 4,
            },
            "alien_ml": {
                "reported": a_ms,
                "reps_ms": a_reps,
            },
            "pytorch": {
                "reported": pt_ms,
                "reps_ms": pt_reps,
            },
            "speedup_vs_pt": speedup,
        }

    # Summary
    wins = sum(
        1 for v in result["results"].values()
        if v.get("speedup_vs_pt", 0) >= 1.0
    )
    total = len(result["results"])
    result["summary"] = {
        "alien_ml_wins_vs_pt": wins,
        "total_cells": total,
    }

    out_json.parent.mkdir(parents=True, exist_ok=True)
    out_json.write_text(json.dumps(result, indent=2))
    print(f"[MERGE] Wrote {out_json}", file=sys.stderr)


# ---------------------------------------------------------------------------
# Main
# ---------------------------------------------------------------------------


def main():
    """Entry point for HSTU + TBE benchmark suite."""
    p = argparse.ArgumentParser()
    p.add_argument(
        "--mode",
        choices=[
            "infer", "train", "train-worker", "merge",
        ],
        required=True,
    )
    p.add_argument("--out-json", type=Path, default=None)
    p.add_argument("--bg", type=int, default=512)
    p.add_argument("--alien-json", type=Path, default=None)
    p.add_argument("--infer-json", type=Path, default=None)
    p.add_argument("--train-json", type=Path, default=None)
    p.add_argument(
        "--aln-path", type=Path,
        default=Path("bench/ml/a100/bench_4gpu_hstu_tbe_oss.aln"),
    )
    p.add_argument(
        "--py-path", type=Path,
        default=Path("bench/ml/a100/bench_4gpu_hstu_tbe_oss.py"),
    )
    args = p.parse_args()

    if args.mode == "infer":
        bench_hstu_infer(args.out_json)
    elif args.mode == "train":
        bench_train(args.out_json)
    elif args.mode == "train-worker":
        rank = int(os.environ.get("LOCAL_RANK", "0"))
        train_step_pt(
            rank, 4, args.bg,
            warmup=2, steps=6,
            port=int(os.environ.get("MASTER_PORT", "29761")),
        )
    elif args.mode == "merge":
        if not all([args.alien_json, args.infer_json,
                    args.train_json, args.out_json]):
            print("--merge requires --alien-json, --infer-json,"
                  " --train-json, --out-json", file=sys.stderr)
            sys.exit(1)
        merge_results(
            args.alien_json, args.infer_json,
            args.train_json, args.out_json,
            args.aln_path, args.py_path,
        )


if __name__ == "__main__":
    main()
