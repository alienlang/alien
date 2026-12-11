#!/usr/bin/env python3
"""bench/ml/bench_a100_pt_vs_aln_train.py -- Fair A100 PyTorch and JAX training benchmark & parity harness.

Implements the strongest fair single-A100-40GB PyTorch and JAX training baselines matched against
Alien-ML across eight public causal-LM cells (all S=512):

  Cell ID     Arch (V / D / H / Hkv / L / FF / B)           Dtype  Ckpt   Effective Params
  ----------  --------------------------------------------  -----  -----  ----------------
  gpt-f32     50257 / 768  / 12 / 12 /  6 /  2048 / B8      f32    no      119,672,064 (119.67M)
  gpt-bf16    50257 / 768  / 12 / 12 /  6 /  2048 / B8      bf16   no      119,672,064 (119.67M)
  350m-b4     32000 / 1024 / 16 / 16 / 24 /  2816 / B4      bf16   no      373,867,520 (373.87M)
  350m-b8     32000 / 1024 / 16 / 16 / 24 /  2816 / B8      bf16   no      373,867,520 (373.87M)
  1b-v32k     32000 / 2048 / 32 /  8 / 16 /  8192 / B2      bf16   yes   1,104,218,112 (1.104B)
  1b-v128k   128256 / 2048 / 32 /  8 / 16 /  8192 / B2      bf16   yes   1,498,482,688 (1.498B)
  8b-block   128256 / 4096 / 32 /  8 /  1 / 14336 / B2      bf16   no    1,268,789,248 (1.269B)
  8b-4layer  128256 / 4096 / 32 /  8 /  4 / 14336 / B2      bf16   no    1,923,125,248 (1.923B)

Hardware-limit notes:
  - Target hardware is a single NVIDIA A100-40GB GPU.
  - 1b-v32k (1.104B params, ~17.7 GB FP32 master+grad+m+v) and 1b-v128k (1.498B params, ~24.0 GB
    FP32 master+grad+m+v) use non-reentrant activation checkpointing in both arms.
  - 8b-block (L=1) and 8b-4layer (L=4) are single-A100-40GB depth proxies with full 128,256-vocab
    embedding and untied lm_head (1.051B vocab params + 218.11M per transformer block; 8b-4layer
    FP32 master+grad+m+v alone is ~30.8 GB). A full 32-layer 8B model (~8.03B params) requires
    ~128 GB for FP32 master weights + grads + AdamW m/v alone, exceeding a single 40 GB A100
    without ZeRO/sharding or optimizer offloading.
  - FlashAttention-2 supports BF16/FP16 only and cannot execute FP32. For gpt-f32, strict IEEE
    FP32 (allow_tf32=False, fp32_precision="ieee") probes and benchmarks valid FP32 SDPA backends
    (EFFICIENT_ATTENTION vs MATH), selects the fastest valid path, and explicitly reports all
    candidates.

PyTorch execution stack:
  - torch.compile(..., fullgraph=True), with optional max-autotune-no-cudagraphs for GEMM tuning.
    Compilation fails closed rather than silently falling back to eager.
  - Causal SDPA: FlashAttention-2 for BF16 (native enable_gqa when supported, else repeat_interleave);
    fastest verified FP32 SDPA backend for gpt-f32
  - Mixed precision (BF16 cells): FP32 master weights/grads/AdamW m/v + BF16 autocast; RMSNorm,
    residual stream, RoPE math, and cross-entropy accumulation in FP32
  - Gradient checkpointing: torch.utils.checkpoint(..., use_reentrant=False, preserve_rng_state=False)
    per block for 16L cells (1b-v32k, 1b-v128k)
  - Global clip_grad_norm_(1.0, foreach=True) + AdamW(lr=3e-4, betas=(0.9, 0.95), eps=1e-8,
    weight_decay=0.1, fused=True, capturable=True) across all trainable parameters
  - Explicit CUDA Graph capture with opt.zero_grad(set_to_none=True) before capture (so captured
    backward writes fresh gradients on replay without redundant grad zero/accumulate HBM traffic),
    verified for 2-step replay parity against eager execution
  - CUDA event timing: 5 trials x 20 back-to-back replays after parity and 3 warmup replays

JAX execution stack (--run-jax, a separate process / virtualenv with jax[cuda12] and a CPU torch for this
module's shared helpers):
  - The same model, loss and step: value_and_grad + global clip_grad_norm(1.0) + the PyTorch AdamW update (lr,
    betas, eps, weight decay, bias correction as above) in ONE jax.jit with params / moments / step donated.
  - BF16 cells: FP32 master weights and moments, BF16 GEMM operands (bf16 weight grads, as autocast), FP32
    residual stream, norms, RoPE math and cross-entropy, jax.nn.dot_product_attention(implementation="cudnn")
    (cuDNN FlashAttention, native GQA); gpt-f32: jax_default_matmul_precision="highest" (strict FP32, no TF32)
    with the XLA attention path.
  - Checkpointed cells wrap each block in jax.checkpoint (only block inputs saved, like the other arms).
  - --jax-xla-policy picks the XLA GEMM policy (default autotuner over cuBLAS and Triton, cublas, cublaslt);
    the scorecard uses the fastest probed policy per cell.
  - Timing: host wall clock around back-to-back asynchronous dispatches, drained with block_until_ready.
  - Writes jax_* parity dumps; --check --arm jax compares them against the PyTorch reference.

Usage:
  python3 bench/ml/bench_a100_pt_vs_aln_train.py --list-cells
  python3 bench/ml/bench_a100_pt_vs_aln_train.py --prep <DATA_DIR> --cell gpt-bf16
  python3 bench/ml/bench_a100_pt_vs_aln_train.py --run <DATA_DIR> --cell gpt-bf16
  python3 bench/ml/bench_a100_pt_vs_aln_train.py --check <DATA_DIR> --cell gpt-bf16
  python3 bench/ml/bench_a100_pt_vs_aln_train.py --run-jax <DATA_DIR> --cell gpt-bf16 --pad-vocab
  python3 bench/ml/bench_a100_pt_vs_aln_train.py --check <DATA_DIR> --cell gpt-bf16 --arm jax
  python3 bench/ml/bench_a100_pt_vs_aln_train.py --self-test-cpu

For a scorecard, compile the Alien arm with `build/alien -O2 --file
bench/ml/bench_a100_pt_vs_aln_train.aln --lib-dir lib --bin build/bench-a100-train`.
Prepare the same seed in <RUN_DIR>/1, /2 and /3. For each cell and each repetition, run both
arms in fresh processes on the same idle A100, serially. Use `--full-parity --pad-vocab`
for PyTorch and `--full-parity 1 --pad-vocab 1` for Alien. Pass the repetition directory to
`--run`, Alien's `--data`, and `--check`; pass `--out-json <RUN_DIR>/<REP>/<CELL>/parity.json`
to `--check`. Use the same attention and compile policy for all three repetitions of a cell.
Run the JAX arm (`--run-jax <RUN_DIR>/<REP> --pad-vocab`) as a third fresh process per cell and repetition and
check it with `--check ... --arm jax --out-json <RUN_DIR>/<REP>/<CELL>/parity_jax.json`.
Then run `--collect <RUN_DIR> --cell all --out-json bench/ml/results_a100_train.json`.
Rows lacking three valid process pairs or the full five-batch parity gates do not get a speedup.
"""

from __future__ import annotations

import argparse
import ast
import contextlib
import gc
import hashlib
import json
import math
import os
import re
import statistics
import sys
import tempfile
import time
from dataclasses import asdict, dataclass
from typing import Any, Dict, List, Optional, Sequence, Tuple

import numpy as np
import torch
import torch.nn as nn
import torch.nn.functional as F
from torch.nn.attention import SDPBackend, sdpa_kernel
from torch.utils.checkpoint import checkpoint


# ---------------------------------------------------------------------------
# Constants & Agreed Benchmark Contract
# ---------------------------------------------------------------------------

CHUNK_FLOATS = 1 << 25  # 2^25 float32s = 128 MiB per params.f32.NNN chunk (fits 256 MiB file-read cap)
DEFAULT_SEED = 1234
NORM_EPS = 1e-5
IGNORE_INDEX = -100
CLIP_MAX_NORM = 1.0
ADAMW_LR = 3e-4
ADAMW_BETAS = (0.9, 0.95)
ADAMW_EPS = 1e-8
ADAMW_WD = 0.1
PARITY_STEPS = 5
PARITY_THRESHOLDS_VERSION = 2
MIN_PARITY_COSINE = 0.9999
MIN_BF16_GRAD_COSINE = 0.99875  # 1 - 0.05^2 / 2, exact geometric match to bf16_grad_rtol=0.05
BF16_GOLD_REL_RATIO = 1.05  # arm step-1 rel-L2 vs FP64 gold must be <= 1.05x PyTorch vs FP64 gold
BF16_STEP1_GNORM_RTOL = 1e-2  # 5x tighter step-1 global grad-norm gate for BF16
BF16_CLOSED_LOOP_STABLE_CELLS = frozenset({"gpt-bf16", "8b-block"})
GRAD_NORM_SELF_RTOL = 1e-4  # recomputed L2 norm of dumped grads vs reported gnorm
F32_LOSS_RTOL = 1e-5
BF16_LOSS_RTOL = 2e-2
F32_GNORM_RTOL = 1e-4
BF16_GNORM_RTOL = 5e-2
F32_PNORM_RTOL = 1e-5
BF16_PNORM_RTOL = 2e-2
F32_GRAD_RTOL = 1e-4
BF16_GRAD_RTOL = 5e-2
F32_WEIGHT_RTOL = 5e-4
BF16_WEIGHT_RTOL = 1e-2
F32_UPDATE_RTOL = 1e-3
BF16_UPDATE_RTOL = 0.2
F32_UPDATE_COSINE = 0.9999
BF16_UPDATE_COSINE = 0.98
MATCHED_S5_LOSS_RTOL = 5e-3
MATCHED_S5_GNORM_RTOL = 5e-2  # matches bf16_gnorm_rtol / bf16_grad_rtol by reverse triangle inequality
MATCHED_S5_WEIGHT_RTOL = 1e-3
MATCHED_S5_WEIGHT_COSINE = 0.99999
MATCHED_S5_UPDATE_RTOL = 5e-2
MATCHED_S5_UPDATE_COSINE = 0.998
MATCHED_S5_ADAMW_SELF_PARAM_RTOL = 1e-5  # exact FP64 AdamW self-consistency on post-step-5 params
MATCHED_S5_ADAMW_SELF_UPDATE_RTOL = 1e-4  # exact FP64 AdamW self-consistency on single-step update
MATCHED_S5_ADAMW_SELF_UPDATE_COSINE = 0.999999
DEFAULT_WARMUP_REPLAYS = 3
DEFAULT_TRIALS = 5
DEFAULT_STEPS_PER_TRIAL = 20


@dataclass(frozen=True)
class CellConfig:
    """One public benchmark cell: model shape, dtype, checkpointing policy and parity defaults."""
    cell: str
    dtype: str  # "f32" or "bf16"
    V: int
    D: int
    H: int
    Hkv: int
    L: int
    FF: int
    B: int
    S: int
    theta: float
    ckpt: bool
    full_parity_default: bool
    note: str = ""

    @property
    def dh(self) -> int:
        """Head dimension D / H."""
        return self.D // self.H

    @property
    def kvd(self) -> int:
        """Key/value projection width Hkv * dh."""
        return self.Hkv * self.dh

    @property
    def n_params(self) -> int:
        """Trainable parameter count of the flat layout (unpadded LM head)."""
        per_layer = (
            self.D
            + (self.D + 2 * self.kvd) * self.D
            + self.D * self.D
            + self.D
            + (2 * self.FF) * self.D
            + self.D * self.FF
        )
        return 2 * self.V * self.D + self.D + self.L * per_layer


CELLS: Dict[str, CellConfig] = {
    "gpt-f32": CellConfig(
        cell="gpt-f32",
        dtype="f32",
        V=50257,
        D=768,
        H=12,
        Hkv=12,
        L=6,
        FF=2048,
        B=8,
        S=512,
        theta=10000.0,
        ckpt=False,
        full_parity_default=True,
        note="Llama-style GPT-sized proxy (119.67M params), strict IEEE FP32 (allow_tf32=False); FlashAttention-2 unsupported for FP32.",
    ),
    "gpt-bf16": CellConfig(
        cell="gpt-bf16",
        dtype="bf16",
        V=50257,
        D=768,
        H=12,
        Hkv=12,
        L=6,
        FF=2048,
        B=8,
        S=512,
        theta=10000.0,
        ckpt=False,
        full_parity_default=True,
        note="Llama-style GPT-sized proxy (119.67M params), BF16 autocast with FP32 master/grads/AdamW state and FlashAttention-2.",
    ),
    "350m-b4": CellConfig(
        cell="350m-b4",
        dtype="bf16",
        V=32000,
        D=1024,
        H=16,
        Hkv=16,
        L=24,
        FF=2816,
        B=4,
        S=512,
        theta=10000.0,
        ckpt=False,
        full_parity_default=False,
        note="Llama-style 350M proxy: 373.87M effective params (untied 32k lm_head), 24L MHA, B=4.",
    ),
    "350m-b8": CellConfig(
        cell="350m-b8",
        dtype="bf16",
        V=32000,
        D=1024,
        H=16,
        Hkv=16,
        L=24,
        FF=2816,
        B=8,
        S=512,
        theta=10000.0,
        ckpt=False,
        full_parity_default=False,
        note="Llama-style 350M proxy: 373.87M effective params (untied 32k lm_head), 24L MHA, B=8.",
    ),
    "1b-v32k": CellConfig(
        cell="1b-v32k",
        dtype="bf16",
        V=32000,
        D=2048,
        H=32,
        Hkv=8,
        L=16,
        FF=8192,
        B=2,
        S=512,
        theta=500000.0,
        ckpt=True,
        full_parity_default=False,
        note="Llama-style 1B proxy: 1.104B effective params, 16L GQA (32/8), non-reentrant grad checkpointing ON.",
    ),
    "1b-v128k": CellConfig(
        cell="1b-v128k",
        dtype="bf16",
        V=128256,
        D=2048,
        H=32,
        Hkv=8,
        L=16,
        FF=8192,
        B=2,
        S=512,
        theta=500000.0,
        ckpt=True,
        full_parity_default=False,
        note="Llama-style 1B-128k proxy: 1.498B effective params (untied 128k lm_head), 16L GQA (32/8), non-reentrant grad checkpointing ON.",
    ),
    "8b-block": CellConfig(
        cell="8b-block",
        dtype="bf16",
        V=128256,
        D=4096,
        H=32,
        Hkv=8,
        L=1,
        FF=14336,
        B=2,
        S=512,
        theta=500000.0,
        ckpt=False,
        full_parity_default=False,
        note=(
            "Llama-style 1-layer 8B single-A100-40GB proxy: 1.269B effective params "
            "(1.051B untied 128k emb/lm_head + 218.11M block); full 32L 8B exceeds 40GB HBM."
        ),
    ),
    "8b-4layer": CellConfig(
        cell="8b-4layer",
        dtype="bf16",
        V=128256,
        D=4096,
        H=32,
        Hkv=8,
        L=4,
        FF=14336,
        B=2,
        S=512,
        theta=500000.0,
        ckpt=False,
        full_parity_default=False,
        note=(
            "Llama-style 4-layer 8B single-A100-40GB proxy: 1.923B effective params "
            "(1.051B untied 128k emb/lm_head + 872.45M 4 blocks); full 32L 8B exceeds 40GB HBM."
        ),
    ),
}

CELL_ORDER: List[str] = list(CELLS.keys())


# ---------------------------------------------------------------------------
# Model Architecture (Matched Pre-RMSNorm + NeoX RoPE + GQA SDPA + SwiGLU)
# ---------------------------------------------------------------------------


def rmsnorm_f32(x: torch.Tensor, w: torch.Tensor, eps: float = NORM_EPS) -> torch.Tensor:
    """Computes RMSNorm strictly in FP32, matching Alien-ML XFORM_RMSNORM_FWD."""
    xf = x.float()
    wf = w.float()
    if hasattr(F, "rms_norm"):
        return F.rms_norm(xf, (xf.shape[-1],), wf, eps)
    inv = torch.rsqrt(xf.pow(2).mean(dim=-1, keepdim=True) + eps)
    return xf * inv * wf


def build_rope_tables(seq_len: int, head_dim: int, theta: float) -> Tuple[torch.Tensor, torch.Tensor]:
    """Builds [S, dh/2] f32 NeoX RoPE cos/sin tables matching Alien-ML."""
    half = head_dim // 2
    inv_freq = 1.0 / (theta ** (torch.arange(0, half, dtype=torch.float32) / float(half)))
    pos = torch.arange(0, seq_len, dtype=torch.float32)
    freqs = torch.outer(pos, inv_freq)
    return freqs.cos().contiguous(), freqs.sin().contiguous()


def apply_neox_rope(x: torch.Tensor, cos: torch.Tensor, sin: torch.Tensor) -> torch.Tensor:
    """Applies NeoX half-split RoPE in FP32 and returns tensor in x.dtype."""
    half = x.shape[-1] // 2
    xf = x.float()
    x1 = xf[..., :half]
    x2 = xf[..., half:]
    out = torch.cat([x1 * cos - x2 * sin, x1 * sin + x2 * cos], dim=-1)
    return out.to(x.dtype)


class TransformerBlock(nn.Module):
    """Pre-RMSNorm causal GQA/MHA (fused wqkv + NeoX RoPE) + SwiGLU (fused wgu) block."""

    def __init__(self, cfg: CellConfig, use_native_gqa: bool = True) -> None:
        """Registers the block weights in the agreed flat layout order."""
        super().__init__()
        self.d_model = cfg.D
        self.n_heads = cfg.H
        self.n_kv_heads = cfg.Hkv
        self.head_dim = cfg.dh
        self.kvd = cfg.kvd
        self.attn_scale = 1.0 / math.sqrt(float(cfg.dh))
        self.use_native_gqa = use_native_gqa and (cfg.H != cfg.Hkv)

        # Registered in exact agreed flat parameter layout order:
        # norm1 | wqkv | wo | norm2 | wgu | w_down
        self.norm1_w = nn.Parameter(torch.ones(cfg.D, dtype=torch.float32))
        self.wqkv = nn.Linear(cfg.D, cfg.D + 2 * cfg.kvd, bias=False, dtype=torch.float32)
        self.wo = nn.Linear(cfg.D, cfg.D, bias=False, dtype=torch.float32)
        self.norm2_w = nn.Parameter(torch.ones(cfg.D, dtype=torch.float32))
        self.wgu = nn.Linear(cfg.D, 2 * cfg.FF, bias=False, dtype=torch.float32)
        self.w_down = nn.Linear(cfg.FF, cfg.D, bias=False, dtype=torch.float32)

    def forward(self, x: torch.Tensor, cos: torch.Tensor, sin: torch.Tensor) -> torch.Tensor:
        """Applies the pre-norm attention and SwiGLU MLP halves with residual connections."""
        b, s, d = x.shape
        h1 = rmsnorm_f32(x, self.norm1_w, NORM_EPS)
        qkv = self.wqkv(h1)
        q, k, v = qkv.split([self.d_model, self.kvd, self.kvd], dim=-1)
        q = q.view(b, s, self.n_heads, self.head_dim).transpose(1, 2)
        k = k.view(b, s, self.n_kv_heads, self.head_dim).transpose(1, 2)
        v = v.view(b, s, self.n_kv_heads, self.head_dim).transpose(1, 2)

        q = apply_neox_rope(q, cos, sin)
        k = apply_neox_rope(k, cos, sin)

        if self.n_heads != self.n_kv_heads:
            if self.use_native_gqa:
                attn = F.scaled_dot_product_attention(
                    q, k, v, is_causal=True, scale=self.attn_scale, enable_gqa=True
                )
            else:
                rep = self.n_heads // self.n_kv_heads
                k_rep = k.repeat_interleave(rep, dim=1)
                v_rep = v.repeat_interleave(rep, dim=1)
                attn = F.scaled_dot_product_attention(
                    q, k_rep, v_rep, is_causal=True, scale=self.attn_scale
                )
        else:
            attn = F.scaled_dot_product_attention(
                q, k, v, is_causal=True, scale=self.attn_scale
            )

        merged = attn.transpose(1, 2).contiguous().view(b, s, d)
        x1 = x + self.wo(merged)

        h2 = rmsnorm_f32(x1, self.norm2_w, NORM_EPS)
        gu = self.wgu(h2)
        gate, up = gu.chunk(2, dim=-1)
        mlp_out = self.w_down(F.silu(gate) * up)
        return x1 + mlp_out


class CausalLM(nn.Module):
    """Full causal LM matching Alien-ML flat parameter layout and numerics."""

    def __init__(self, cfg: CellConfig, use_native_gqa: bool = True, vocab_padded: Optional[int] = None) -> None:
        """Builds the embedding, blocks, final norm, untied LM head and RoPE buffers."""
        super().__init__()
        self.cfg = cfg
        self.use_ckpt = cfg.ckpt
        self.vocab_padded = cfg.V if vocab_padded is None else int(vocab_padded)
        if self.vocab_padded < cfg.V:
            raise ValueError(f"vocab_padded ({self.vocab_padded}) < V ({cfg.V})")

        # Registered in exact agreed flat layout order:
        # tok_emb | L * (norm1, wqkv, wo, norm2, wgu, w_down) | ln_f | lm_head
        # When vocab_padded > V, rows [V:vocab_padded] of lm_head.weight are zero-padded for
        # 64-aligned GEMMs, receive identically zero gradient (loss slices [:V]), stay exactly
        # zero under AdamW, and are excluded from parity dumps/norms.
        self.tok_emb = nn.Embedding(cfg.V, cfg.D, dtype=torch.float32)
        self.blocks = nn.ModuleList([TransformerBlock(cfg, use_native_gqa=use_native_gqa) for _ in range(cfg.L)])
        self.ln_f_w = nn.Parameter(torch.ones(cfg.D, dtype=torch.float32))
        self.lm_head = nn.Linear(cfg.D, self.vocab_padded, bias=False, dtype=torch.float32)

        cos, sin = build_rope_tables(cfg.S, cfg.dh, cfg.theta)
        self.register_buffer("rope_cos", cos.view(1, 1, cfg.S, cfg.dh // 2), persistent=False)
        self.register_buffer("rope_sin", sin.view(1, 1, cfg.S, cfg.dh // 2), persistent=False)

    def ordered_params(self) -> List[nn.Parameter]:
        """Returns all trainable parameters in the exact agreed flat layout order."""
        out: List[nn.Parameter] = [self.tok_emb.weight]
        for blk in self.blocks:
            out.extend([
                blk.norm1_w,
                blk.wqkv.weight,
                blk.wo.weight,
                blk.norm2_w,
                blk.wgu.weight,
                blk.w_down.weight,
            ])
        out.extend([self.ln_f_w, self.lm_head.weight])
        return out

    def logical_param_views(self) -> List[torch.Tensor]:
        """Returns logical parameter views matching the exact unpadded flat layout (lm_head[:V])."""
        out = [p.detach() for p in self.ordered_params()]
        if self.vocab_padded > self.cfg.V:
            out[-1] = out[-1][: self.cfg.V]
        return out

    def logical_grad_views(self) -> List[torch.Tensor]:
        """Returns logical gradient views matching the exact unpadded flat layout (lm_head.grad[:V])."""
        out: List[torch.Tensor] = []
        for p in self.ordered_params():
            if p.grad is None:
                raise RuntimeError("Missing gradient on trainable parameter")
            out.append(p.grad.detach())
        if self.vocab_padded > self.cfg.V:
            out[-1] = out[-1][: self.cfg.V]
        return out

    def forward(self, input_ids: torch.Tensor) -> torch.Tensor:
        """Logits of input_ids (block-wise non-reentrant checkpointing when enabled)."""
        x = self.tok_emb(input_ids)
        cos = self.rope_cos
        sin = self.rope_sin
        if self.use_ckpt:
            for blk in self.blocks:
                x = checkpoint(blk, x, cos, sin, use_reentrant=False, preserve_rng_state=False)
        else:
            for blk in self.blocks:
                x = blk(x, cos, sin)
        h_f = rmsnorm_f32(x, self.ln_f_w, NORM_EPS)
        return self.lm_head(h_f)


class CausalLMWithLoss(nn.Module):
    """Wraps CausalLM + FP32 cross-entropy loss so torch.compile can fuse the loss path."""

    def __init__(self, model: CausalLM, vocab_size: int) -> None:
        """Wraps model with the vocabulary size used by the loss."""
        super().__init__()
        self.model = model
        self.vocab_size = vocab_size

    def forward(self, input_ids: torch.Tensor, targets: torch.Tensor) -> torch.Tensor:
        """Mean FP32 cross-entropy of the logits over the logical vocabulary."""
        logits = self.model(input_ids)
        if logits.shape[-1] != self.vocab_size:
            logits = logits[..., : self.vocab_size]
        return F.cross_entropy(
            logits.reshape(-1, self.vocab_size).float(),
            targets.view(-1),
            ignore_index=IGNORE_INDEX,
        )


# ---------------------------------------------------------------------------
# Deterministic Initialization, Synthetic Data & Chunked Flat I/O
# ---------------------------------------------------------------------------


def _batch_paths(cell_dir: str, step_1based: int) -> Tuple[str, str]:
    """Returns (x_path, y_path) for 1-based parity batch index (1 -> x.i64/y.i64, 2..5 -> x.i64.k/y.i64.k)."""
    if step_1based == 1:
        return os.path.join(cell_dir, "x.i64"), os.path.join(cell_dir, "y.i64")
    return os.path.join(cell_dir, f"x.i64.{step_1based}"), os.path.join(cell_dir, f"y.i64.{step_1based}")


def _all_parity_batches_exist(cell_dir: str, count: int = PARITY_STEPS) -> bool:
    """True iff all count distinct parity batch files exist in cell_dir."""
    for step in range(1, count + 1):
        xp, yp = _batch_paths(cell_dir, step)
        if not (os.path.exists(xp) and os.path.exists(yp)):
            return False
    return True


def make_synthetic_batch(cfg: CellConfig, step_1based: int = 1) -> Tuple[np.ndarray, np.ndarray]:
    """Generates deterministic [B*S] int64 input and target token IDs for 1-based step index.

    Uses the prime-stride permutation f(k) = (k * 1000003 + 12345) % V with contiguous
    non-overlapping index slices of length M+1 per step: step 1 preserves the original
    x/y batch bit-for-bit, and steps 1..5 touch pairwise disjoint (x U y) token ranges
    whenever 5 * (B * S + 1) <= V (true for all 8 public A100 cells).
    """
    if step_1based < 1:
        raise ValueError(f"step_1based must be >= 1, got {step_1based}")
    n = cfg.B * cfg.S
    base = (step_1based - 1) * (n + 1)
    idx = np.arange(base, base + n, dtype=np.int64)
    x = (idx * 1000003 + 12345) % cfg.V
    y = ((idx + 1) * 1000003 + 12345) % cfg.V
    return x.astype("<i8", copy=False), y.astype("<i8", copy=False)


def write_parity_batches(
    cell_dir: str, cfg: CellConfig, count: int = PARITY_STEPS
) -> List[Tuple[str, str]]:
    """Writes deterministic distinct parity batches 1..count without touching parameter chunks."""
    os.makedirs(cell_dir, exist_ok=True)
    written: List[Tuple[str, str]] = []
    for step in range(1, count + 1):
        x_arr, y_arr = make_synthetic_batch(cfg, step_1based=step)
        xp, yp = _batch_paths(cell_dir, step)
        x_arr.tofile(xp)
        y_arr.tofile(yp)
        written.append((xp, yp))

    meta_path = os.path.join(cell_dir, "meta.json")
    if os.path.exists(meta_path):
        try:
            with open(meta_path, "r", encoding="utf-8") as fh:
                meta = json.load(fh)
            if isinstance(meta, dict) and meta.get("cell") == cfg.cell:
                meta["parity_batch_count"] = count
                meta["timed_batch"] = 1
                with open(meta_path, "w", encoding="utf-8") as fh:
                    json.dump(meta, fh, indent=2)
                    fh.write("\n")
        except (OSError, ValueError):
            pass
    return written


def param_specs(cfg: CellConfig) -> List[Tuple[str, Tuple[int, ...], str, float]]:
    """Returns (name, shape, kind, std) in exact agreed flat layout order."""
    res_std = 0.02 / math.sqrt(2.0 * float(cfg.L))
    specs: List[Tuple[str, Tuple[int, ...], str, float]] = [
        ("tok_emb.weight", (cfg.V, cfg.D), "normal", 0.02),
    ]
    for li in range(cfg.L):
        p = f"blocks.{li}"
        specs.extend([
            (f"{p}.norm1_w", (cfg.D,), "norm", 0.1),
            (f"{p}.wqkv.weight", (cfg.D + 2 * cfg.kvd, cfg.D), "normal", 0.02),
            (f"{p}.wo.weight", (cfg.D, cfg.D), "normal", res_std),
            (f"{p}.norm2_w", (cfg.D,), "norm", 0.1),
            (f"{p}.wgu.weight", (2 * cfg.FF, cfg.D), "normal", 0.02),
            (f"{p}.w_down.weight", (cfg.D, cfg.FF), "normal", res_std),
        ])
    specs.extend([
        ("ln_f_w", (cfg.D,), "norm", 0.1),
        ("lm_head.weight", (cfg.V, cfg.D), "normal", 0.02),
    ])
    return specs


def _named_chunk_path(cell_dir: str, stem: str, idx: int) -> str:
    """Path of chunk idx for a named flat FP32 tensor set (<stem>.NNN)."""
    return os.path.join(cell_dir, f"{stem}.{idx:03d}")


def _list_named_chunks(cell_dir: str, stem: str) -> List[str]:
    """Existing <stem>.NNN chunk paths of cell_dir in order."""
    paths: List[str] = []
    idx = 0
    while True:
        p = _named_chunk_path(cell_dir, stem, idx)
        if not os.path.exists(p):
            break
        paths.append(p)
        idx += 1
    return paths


def _remove_named_chunks(cell_dir: str, stem: str) -> None:
    """Removes any existing <stem>.NNN chunk files in cell_dir."""
    for old_p in _list_named_chunks(cell_dir, stem):
        with contextlib.suppress(FileNotFoundError):
            os.remove(old_p)


def _chunk_path(cell_dir: str, idx: int) -> str:
    """Path of flat parameter chunk idx (params.f32.NNN)."""
    return _named_chunk_path(cell_dir, "params.f32", idx)


def _list_param_chunks(cell_dir: str) -> List[str]:
    """Existing params.f32.NNN chunk paths of cell_dir in order."""
    return _list_named_chunks(cell_dir, "params.f32")


def _sanitize_torch_version(raw: str) -> str:
    """Strips internal build suffixes from torch.__version__, keeping public semver (+cu/+cpu)."""
    m = re.match(r"^(\d+\.\d+\.\d+)", raw)
    base = m.group(1) if m else "unknown"
    cu = re.search(r"\+(cu\d+|cpu)\b", raw)
    return f"{base}+{cu.group(1)}" if cu else base


def _sanitize_cuda_version(raw: Optional[str]) -> str:
    """Public major.minor CUDA version string (or "none")."""
    if not raw:
        return "none"
    m = re.match(r"^(\d+\.\d+)", raw)
    return m.group(1) if m else "unknown"


def prep_cell_dir(
    data_root: str,
    cfg: CellConfig,
    seed: int = DEFAULT_SEED,
    force: bool = False,
    chunk_floats: int = CHUNK_FLOATS,
) -> str:
    """Writes deterministic init weights (128 MiB chunks), RoPE tables, and x/y tokens to <data_root>/<cell>/."""
    cell_dir = os.path.join(data_root, cfg.cell)
    os.makedirs(cell_dir, exist_ok=True)
    meta_path = os.path.join(cell_dir, "meta.json")
    first_chunk = _chunk_path(cell_dir, 0)

    if not force and os.path.exists(meta_path) and os.path.exists(first_chunk):
        try:
            with open(meta_path, "r", encoding="utf-8") as fh:
                existing = json.load(fh)
            if (
                existing.get("cell") == cfg.cell
                and existing.get("n_params") == cfg.n_params
                and existing.get("seed") == seed
                and existing.get("chunk_floats") == chunk_floats
                and len(_list_param_chunks(cell_dir)) == existing.get("num_param_chunks")
                and os.path.exists(os.path.join(cell_dir, "cos.f32"))
                and os.path.exists(os.path.join(cell_dir, "sin.f32"))
            ):
                if (
                    existing.get("parity_batch_count") == PARITY_STEPS
                    and _all_parity_batches_exist(cell_dir, PARITY_STEPS)
                ):
                    return cell_dir
                # Weights/RoPE already valid; backfill missing distinct parity batches in-place
                # so existing multi-GB parameter chunks need not be regenerated.
                write_parity_batches(cell_dir, cfg, count=PARITY_STEPS)
                return cell_dir
        except (OSError, ValueError):
            pass

    # Remove stale chunks if overwriting.
    for old_p in _list_param_chunks(cell_dir):
        os.remove(old_p)

    # Stream-generate deterministic weights using CPU torch.Generator so bytes are device-invariant
    # and peak host RAM stays bounded even for 8b-4layer (~7.69 GB flat f32).
    gen = torch.Generator(device="cpu")
    gen.manual_seed(seed)

    chunk_idx = 0
    written_in_chunk = 0
    total_written = 0
    fh = open(_chunk_path(cell_dir, chunk_idx), "wb")
    try:
        for _name, shape, kind, std in param_specs(cfg):
            numel = 1
            for dim in shape:
                numel *= dim
            if kind == "norm":
                t = 1.0 + std * torch.randn((numel,), generator=gen, dtype=torch.float32)
            else:
                t = torch.randn((numel,), generator=gen, dtype=torch.float32) * std
            arr = t.numpy().astype("<f4", copy=False)
            pos = 0
            while pos < numel:
                space = chunk_floats - written_in_chunk
                if space == 0:
                    fh.close()
                    chunk_idx += 1
                    written_in_chunk = 0
                    fh = open(_chunk_path(cell_dir, chunk_idx), "wb")
                    space = chunk_floats
                take = min(space, numel - pos)
                fh.write(arr[pos : pos + take].tobytes())
                pos += take
                written_in_chunk += take
                total_written += take
    finally:
        fh.close()

    if total_written != cfg.n_params:
        raise RuntimeError(f"Expected {cfg.n_params} params for {cfg.cell}, wrote {total_written}")

    num_chunks = chunk_idx + 1
    cos, sin = build_rope_tables(cfg.S, cfg.dh, cfg.theta)
    cos.numpy().astype("<f4", copy=False).tofile(os.path.join(cell_dir, "cos.f32"))
    sin.numpy().astype("<f4", copy=False).tofile(os.path.join(cell_dir, "sin.f32"))

    write_parity_batches(cell_dir, cfg, count=PARITY_STEPS)

    meta = {
        **asdict(cfg),
        "dh": cfg.dh,
        "kvd": cfg.kvd,
        "n_params": cfg.n_params,
        "seed": seed,
        "chunk_floats": chunk_floats,
        "num_param_chunks": num_chunks,
        "parity_batch_count": PARITY_STEPS,
        "timed_batch": 1,
        "norm_eps": NORM_EPS,
        "ignore_index": IGNORE_INDEX,
        "clip_max_norm": CLIP_MAX_NORM,
        "adamw_lr": ADAMW_LR,
        "adamw_betas": list(ADAMW_BETAS),
        "adamw_eps": ADAMW_EPS,
        "adamw_wd": ADAMW_WD,
    }
    with open(meta_path, "w", encoding="utf-8") as mfh:
        json.dump(meta, mfh, indent=2)
        mfh.write("\n")

    return cell_dir


def _pad_vocab_64(v: int) -> int:
    """Rounds vocab size up to the next multiple of 64 for aligned Tensor Core head GEMMs."""
    return ((v + 63) // 64) * 64


def load_params_from_chunks_inplace(
    cell_dir: str,
    params: Sequence[nn.Parameter],
    expected_n: int,
    *,
    logical_vocab: Optional[int] = None,
) -> None:
    """Streams params.f32.NNN directly into parameter tensors in-place (preserving device pointers).

    If the last parameter (lm_head.weight) is zero-padded beyond logical_vocab rows, loads the
    first logical_vocab rows from disk and zeroes rows [logical_vocab:].
    """
    chunk_paths = _list_param_chunks(cell_dir)
    if not chunk_paths:
        raise FileNotFoundError(f"No params.f32.000 found in {cell_dir}")

    ci = 0
    cur_fh = open(chunk_paths[ci], "rb")
    cur_rem_floats = os.path.getsize(chunk_paths[ci]) // 4
    total_read = 0
    last_idx = len(params) - 1

    try:
        with torch.no_grad():
            for pi, p in enumerate(params):
                is_padded_head = (
                    pi == last_idx
                    and logical_vocab is not None
                    and p.ndim == 2
                    and p.shape[0] > logical_vocab
                )
                target = p.data[:logical_vocab] if is_padded_head else p.data
                need = target.numel()
                flat_cpu = np.empty(need, dtype=np.float32)
                dst_pos = 0
                while dst_pos < need:
                    if cur_rem_floats == 0:
                        cur_fh.close()
                        ci += 1
                        if ci >= len(chunk_paths):
                            raise RuntimeError(
                                f"Truncated param chunks in {cell_dir}: read {total_read}, expected {expected_n}"
                            )
                        cur_fh = open(chunk_paths[ci], "rb")
                        cur_rem_floats = os.path.getsize(chunk_paths[ci]) // 4
                    take = min(need - dst_pos, cur_rem_floats)
                    raw = cur_fh.read(take * 4)
                    if len(raw) != take * 4:
                        raise RuntimeError(f"Short read from {chunk_paths[ci]}")
                    flat_cpu[dst_pos : dst_pos + take] = np.frombuffer(raw, dtype="<f4")
                    dst_pos += take
                    cur_rem_floats -= take
                    total_read += take
                target.copy_(torch.from_numpy(flat_cpu).view_as(target), non_blocking=False)
                if is_padded_head:
                    p.data[logical_vocab:].zero_()
    finally:
        cur_fh.close()

    if total_read != expected_n:
        raise RuntimeError(f"Param count mismatch in {cell_dir}: read {total_read}, expected {expected_n}")


def save_flat_tensors_f32(path: str, tensors: Sequence[torch.Tensor], *, scale: float = 1.0) -> None:
    """Streams tensors as one contiguous little-endian float32 file in bounded 32 MiB chunks."""
    need_scale = scale != 1.0
    with open(path, "wb") as fh:
        for t in tensors:
            flat = t.detach().reshape(-1)
            n = flat.numel()
            for off in range(0, n, NORM_CHUNK_FLOATS):
                chunk = flat[off : off + NORM_CHUNK_FLOATS].float().cpu().numpy()
                if need_scale:
                    chunk = (chunk.astype(np.float64) * scale).astype("<f4")
                else:
                    chunk = chunk.astype("<f4", copy=False)
                fh.write(chunk.tobytes())


def save_chunked_tensors_f32(
    cell_dir: str,
    stem: str,
    tensors: Sequence[torch.Tensor],
    *,
    chunk_floats: int = CHUNK_FLOATS,
) -> int:
    """Streams tensors into 128 MiB little-endian float32 chunks (<stem>.NNN) with bounded host RAM."""
    _remove_named_chunks(cell_dir, stem)
    chunk_idx = 0
    written_in_chunk = 0
    fh = open(_named_chunk_path(cell_dir, stem, chunk_idx), "wb")
    try:
        for t in tensors:
            flat = t.detach().reshape(-1)
            n = flat.numel()
            for off in range(0, n, NORM_CHUNK_FLOATS):
                arr = flat[off : off + NORM_CHUNK_FLOATS].float().cpu().numpy().astype("<f4", copy=False)
                pos = 0
                while pos < arr.size:
                    space = chunk_floats - written_in_chunk
                    if space == 0:
                        fh.close()
                        chunk_idx += 1
                        written_in_chunk = 0
                        fh = open(_named_chunk_path(cell_dir, stem, chunk_idx), "wb")
                        space = chunk_floats
                    take = min(space, arr.size - pos)
                    fh.write(arr[pos : pos + take].tobytes())
                    pos += take
                    written_in_chunk += take
    finally:
        fh.close()
    return chunk_idx + 1


def save_f32_array(path: str, values: Sequence[float]) -> None:
    """Writes values as a little-endian float32 file."""
    np.asarray(values, dtype="<f4").tofile(path)


NORM_CHUNK_FLOATS = 1 << 23  # 8M floats (32 MiB view) for bounded-memory F64 norm accumulation


def _tensor_sq_l2_f64(t: torch.Tensor) -> float:
    """Computes sum of squares of t in float64 using chunked native-F32 vector_norm (zero full-tensor temp)."""
    flat = t.detach().reshape(-1)
    if flat.dtype != torch.float32:
        flat = flat.float()
    n = flat.numel()
    sq = 0.0
    for off in range(0, n, NORM_CHUNK_FLOATS):
        chunk = flat[off : off + NORM_CHUNK_FLOATS]
        cn = float(torch.linalg.vector_norm(chunk, ord=2).item())
        sq += cn * cn
    return sq


def compute_global_l2_norm(tensors: Sequence[torch.Tensor]) -> float:
    """Computes global L2 norm across all tensors with bounded memory and float64 accumulation."""
    sq_sum = 0.0
    for t in tensors:
        sq_sum += _tensor_sq_l2_f64(t)
    return math.sqrt(sq_sum)


def compute_tensor_l2_norms(tensors: Sequence[torch.Tensor]) -> List[float]:
    """Computes per-tensor L2 norms with bounded memory and float64 accumulation in flat-layout order."""
    return [math.sqrt(_tensor_sq_l2_f64(t)) for t in tensors]


def _configure_strict_fp32(device: torch.device) -> Dict[str, Any]:
    """Disables TF32 across matmul and cuDNN and verifies strict IEEE FP32 via live readback.

    Uses PyTorch's new fp32_precision='ieee' API exclusively when available (never mixing
    legacy set_float32_matmul_precision / allow_tf32 calls on PyTorch 2.9+/2.17) and falls
    back cleanly to legacy allow_tf32=False + set_float32_matmul_precision('highest') on
    older PyTorch releases. Never swallows errors silently.
    """
    _ = device
    if hasattr(torch.backends.cuda.matmul, "fp32_precision"):
        torch.backends.cuda.matmul.fp32_precision = "ieee"
        matmul_fp32 = str(torch.backends.cuda.matmul.fp32_precision)
        if matmul_fp32 != "ieee":
            raise RuntimeError(f"Failed to enforce cuda.matmul.fp32_precision='ieee' (got {matmul_fp32!r})")
        matmul_tf32 = matmul_fp32 != "ieee"
        api_mode = "fp32_precision"
        matmul_prec = "ieee"
    else:
        torch.set_float32_matmul_precision("highest")
        matmul_prec = str(torch.get_float32_matmul_precision())
        if matmul_prec != "highest":
            raise RuntimeError(f"Failed to enforce float32_matmul_precision='highest' (got {matmul_prec!r})")
        torch.backends.cuda.matmul.allow_tf32 = False
        matmul_tf32 = bool(torch.backends.cuda.matmul.allow_tf32)
        matmul_fp32 = f"legacy_allow_tf32={matmul_tf32}"
        api_mode = "legacy_allow_tf32"
        if matmul_tf32:
            raise RuntimeError("Failed to disable cuda.matmul.allow_tf32")

    cudnn_conv_fp32 = "n/a"
    cudnn_rnn_fp32 = "n/a"
    if hasattr(torch.backends.cudnn, "fp32_precision"):
        torch.backends.cudnn.fp32_precision = "ieee"
        cudnn_fp32 = str(torch.backends.cudnn.fp32_precision)
        if cudnn_fp32 != "ieee":
            raise RuntimeError(f"Failed to enforce cudnn.fp32_precision='ieee' (got {cudnn_fp32!r})")
        if hasattr(torch.backends.cudnn, "conv") and hasattr(torch.backends.cudnn.conv, "fp32_precision"):
            torch.backends.cudnn.conv.fp32_precision = "ieee"
            cudnn_conv_fp32 = str(torch.backends.cudnn.conv.fp32_precision)
            if cudnn_conv_fp32 != "ieee":
                raise RuntimeError(f"Failed to enforce cudnn.conv.fp32_precision='ieee' (got {cudnn_conv_fp32!r})")
        if hasattr(torch.backends.cudnn, "rnn") and hasattr(torch.backends.cudnn.rnn, "fp32_precision"):
            torch.backends.cudnn.rnn.fp32_precision = "ieee"
            cudnn_rnn_fp32 = str(torch.backends.cudnn.rnn.fp32_precision)
            if cudnn_rnn_fp32 != "ieee":
                raise RuntimeError(f"Failed to enforce cudnn.rnn.fp32_precision='ieee' (got {cudnn_rnn_fp32!r})")
        cudnn_tf32 = (
            (cudnn_fp32 != "ieee")
            or (cudnn_conv_fp32 not in ("ieee", "n/a"))
            or (cudnn_rnn_fp32 not in ("ieee", "n/a"))
        )
    else:
        torch.backends.cudnn.allow_tf32 = False
        cudnn_tf32 = bool(torch.backends.cudnn.allow_tf32)
        cudnn_fp32 = f"legacy_allow_tf32={cudnn_tf32}"
        if cudnn_tf32:
            raise RuntimeError("Failed to disable cudnn.allow_tf32")

    return {
        "allow_tf32": bool(matmul_tf32 or cudnn_tf32),
        "fp32_api": api_mode,
        "fp32_matmul_precision": matmul_prec,
        "cuda_matmul_fp32_precision": matmul_fp32,
        "cudnn_fp32_precision": cudnn_fp32,
        "cudnn_conv_fp32_precision": cudnn_conv_fp32,
        "cudnn_rnn_fp32_precision": cudnn_rnn_fp32,
    }


# ---------------------------------------------------------------------------
# SDPA Backend Probing (FlashAttention-2 for BF16; Fastest Valid Path for F32)
# ---------------------------------------------------------------------------


def _backend_name(b: SDPBackend) -> str:
    """Short name of an SDPA backend enum."""
    return str(b).split(".")[-1]


def probe_bf16_sdpa_and_gqa(
    device: torch.device, cfg: CellConfig
) -> Tuple[SDPBackend, bool, Dict[str, Any]]:
    """Verifies FlashAttention-2 on BF16 and probes native enable_gqa support."""
    if device.type != "cuda":
        return SDPBackend.MATH, True, {
            "sdpa_backend": "MATH",
            "gqa_mode": "native_enable_gqa" if cfg.H != cfg.Hkv else "mha",
            "sdpa_selection_note": "CPU device: using MATH SDPA.",
        }

    # Verify FlashAttention-2 works with MHA or native GQA, falling back to repeat_interleave if
    # FlashAttention-2 rejects enable_gqa=True for fwd+bwd on this PyTorch build.
    if cfg.H != cfg.Hkv:
        try:
            q = torch.randn(1, cfg.H, 64, cfg.dh, device=device, dtype=torch.bfloat16, requires_grad=True)
            k = torch.randn(1, cfg.Hkv, 64, cfg.dh, device=device, dtype=torch.bfloat16, requires_grad=True)
            v = torch.randn(1, cfg.Hkv, 64, cfg.dh, device=device, dtype=torch.bfloat16, requires_grad=True)
            with sdpa_kernel(SDPBackend.FLASH_ATTENTION):
                o = F.scaled_dot_product_attention(q, k, v, is_causal=True, enable_gqa=True)
                o.sum().backward()
            torch.cuda.synchronize(device)
            del q, k, v, o
            return SDPBackend.FLASH_ATTENTION, True, {
                "sdpa_backend": "FLASH_ATTENTION",
                "gqa_mode": "native_enable_gqa",
                "sdpa_selection_note": "BF16 causal SDPA via FlashAttention-2 with native enable_gqa=True.",
            }
        except RuntimeError:
            pass
        # Fallback: repeat_interleave KV heads so FlashAttention-2 still runs.
        q = torch.randn(1, cfg.H, 64, cfg.dh, device=device, dtype=torch.bfloat16, requires_grad=True)
        k = torch.randn(1, cfg.H, 64, cfg.dh, device=device, dtype=torch.bfloat16, requires_grad=True)
        v = torch.randn(1, cfg.H, 64, cfg.dh, device=device, dtype=torch.bfloat16, requires_grad=True)
        with sdpa_kernel(SDPBackend.FLASH_ATTENTION):
            o = F.scaled_dot_product_attention(q, k, v, is_causal=True)
            o.sum().backward()
        torch.cuda.synchronize(device)
        del q, k, v, o
        return SDPBackend.FLASH_ATTENTION, False, {
            "sdpa_backend": "FLASH_ATTENTION",
            "gqa_mode": "repeat_interleave",
            "sdpa_selection_note": (
                "BF16 causal SDPA via FlashAttention-2 with KV repeat_interleave "
                "(native enable_gqa unsupported by FlashAttention-2 backend)."
            ),
        }

    # MHA BF16 check
    q = torch.randn(1, cfg.H, 64, cfg.dh, device=device, dtype=torch.bfloat16, requires_grad=True)
    k = torch.randn(1, cfg.H, 64, cfg.dh, device=device, dtype=torch.bfloat16, requires_grad=True)
    v = torch.randn(1, cfg.H, 64, cfg.dh, device=device, dtype=torch.bfloat16, requires_grad=True)
    with sdpa_kernel(SDPBackend.FLASH_ATTENTION):
        o = F.scaled_dot_product_attention(q, k, v, is_causal=True)
        o.sum().backward()
    torch.cuda.synchronize(device)
    del q, k, v, o
    return SDPBackend.FLASH_ATTENTION, False, {
        "sdpa_backend": "FLASH_ATTENTION",
        "gqa_mode": "mha",
        "sdpa_selection_note": "BF16 causal SDPA via FlashAttention-2 (MHA).",
    }


def _eval_f32_sdpa_backend(
    be: SDPBackend,
    q0: torch.Tensor,
    k0: torch.Tensor,
    v0: torch.Tensor,
    do0: torch.Tensor,
    device: torch.device,
) -> Tuple[torch.Tensor, torch.Tensor, torch.Tensor, torch.Tensor, float]:
    """Evaluates FP32 causal SDPA fwd+bwd accuracy outputs and CUDA-event ms for one backend."""
    q = q0.detach().clone().requires_grad_(True)
    k = k0.detach().clone().requires_grad_(True)
    v = v0.detach().clone().requires_grad_(True)
    with sdpa_kernel(be):
        o = F.scaled_dot_product_attention(q, k, v, is_causal=True)
        o.backward(do0)
        o_ref = o.detach().clone()
        dq_ref = q.grad.detach().clone()
        dk_ref = k.grad.detach().clone()
        dv_ref = v.grad.detach().clone()
        for _ in range(5):
            q.grad = k.grad = v.grad = None
            oo = F.scaled_dot_product_attention(q, k, v, is_causal=True)
            oo.backward(do0)
        torch.cuda.synchronize(device)
        ev0 = torch.cuda.Event(enable_timing=True)
        ev1 = torch.cuda.Event(enable_timing=True)
        ev0.record()
        for _ in range(15):
            q.grad = k.grad = v.grad = None
            oo = F.scaled_dot_product_attention(q, k, v, is_causal=True)
            oo.backward(do0)
        ev1.record()
        torch.cuda.synchronize(device)
        ms = ev0.elapsed_time(ev1) / 15.0
    return o_ref, dq_ref, dk_ref, dv_ref, ms


def _pair_rel_metrics(got_t: torch.Tensor, ref_t: torch.Tensor) -> Tuple[float, float]:
    """Returns (max_rel_to_peak, rel_l2) between two tensors, or (inf, inf) if nonfinite."""
    if not (torch.isfinite(got_t).all() and torch.isfinite(ref_t).all()):
        return float("inf"), float("inf")
    diff_t = (got_t - ref_t).abs()
    max_abs = float(diff_t.max().item())
    scale = float(ref_t.abs().max().item())
    max_rel = max_abs / max(scale, 1e-12)
    l2_diff = float(torch.linalg.vector_norm(diff_t, ord=2).item())
    l2_ref = float(torch.linalg.vector_norm(ref_t, ord=2).item())
    rel_l2 = l2_diff / max(l2_ref, 1e-12)
    return max_rel, rel_l2


def probe_f32_sdpa(
    device: torch.device, cfg: CellConfig, requested: str = "auto"
) -> Tuple[SDPBackend, Dict[str, Any]]:
    """Probes and selects the fastest valid strict-FP32 SDPA backend on CUDA, reporting all candidates."""
    if device.type != "cuda":
        return SDPBackend.MATH, {
            "sdpa_backend": "MATH",
            "sdpa_f32_flash_supported": False,
            "sdpa_f32_candidates_ms": {"MATH": 0.0},
            "sdpa_selection_note": "CPU device: using MATH SDPA for FP32.",
            "gqa_mode": "mha" if cfg.H == cfg.Hkv else "native_enable_gqa",
        }

    # 1. Confirm FlashAttention-2 cannot run FP32 (sanitized code only, never raw host exception text).
    flash_ok = False
    try:
        qf = torch.randn(1, cfg.H, 32, cfg.dh, device=device, dtype=torch.float32, requires_grad=True)
        kf = torch.randn(1, cfg.H, 32, cfg.dh, device=device, dtype=torch.float32, requires_grad=True)
        vf = torch.randn(1, cfg.H, 32, cfg.dh, device=device, dtype=torch.float32, requires_grad=True)
        with sdpa_kernel(SDPBackend.FLASH_ATTENTION):
            of = F.scaled_dot_product_attention(qf, kf, vf, is_causal=True)
            of.sum().backward()
        torch.cuda.synchronize(device)
        flash_ok = True
        del qf, kf, vf, of
    except RuntimeError:
        flash_ok = False
    flash_reason = "supported" if flash_ok else "unsupported_dtype_f32"

    # 2. Build FP32 reference output/grads from MATH for strict parity validation.
    gen = torch.Generator(device="cpu")
    gen.manual_seed(77)
    q0 = torch.randn(cfg.B, cfg.H, cfg.S, cfg.dh, generator=gen, dtype=torch.float32).to(device)
    k0 = torch.randn(cfg.B, cfg.H, cfg.S, cfg.dh, generator=gen, dtype=torch.float32).to(device)
    v0 = torch.randn(cfg.B, cfg.H, cfg.S, cfg.dh, generator=gen, dtype=torch.float32).to(device)
    do0 = torch.randn(cfg.B, cfg.H, cfg.S, cfg.dh, generator=gen, dtype=torch.float32).to(device)

    math_o, math_dq, math_dk, math_dv, math_ms = _eval_f32_sdpa_backend(SDPBackend.MATH, q0, k0, v0, do0, device)
    candidates_ms: Dict[str, Any] = {"MATH": round(math_ms, 4)}
    candidate_diffs: Dict[str, Any] = {"MATH": {"max_rel": 0.0, "rel_l2": 0.0}}
    valid_backends: List[Tuple[float, SDPBackend]] = [(math_ms, SDPBackend.MATH)]

    # Conservative strict-IEEE FP32 parity bars vs MATH (~20x tighter than TF32 ~1e-3 error,
    # while allowing legitimate tiled FP32 reduction order differences on large N(0,1) grads).
    f32_sdpa_max_rel_tol = 5e-5
    f32_sdpa_rel_l2_tol = 1e-5

    for be in (SDPBackend.EFFICIENT_ATTENTION, SDPBackend.CUDNN_ATTENTION):
        bname = _backend_name(be)
        try:
            bo, bdq, bdk, bdv, bms = _eval_f32_sdpa_backend(be, q0, k0, v0, do0, device)
            metrics = [
                _pair_rel_metrics(bo, math_o),
                _pair_rel_metrics(bdq, math_dq),
                _pair_rel_metrics(bdk, math_dk),
                _pair_rel_metrics(bdv, math_dv),
            ]
            max_rel = max(m[0] for m in metrics)
            rel_l2 = max(m[1] for m in metrics)
            candidate_diffs[bname] = {
                "max_rel": max_rel if math.isfinite(max_rel) else None,
                "rel_l2": rel_l2 if math.isfinite(rel_l2) else None,
            }
            if (
                math.isfinite(max_rel)
                and math.isfinite(rel_l2)
                and max_rel < f32_sdpa_max_rel_tol
                and rel_l2 < f32_sdpa_rel_l2_tol
            ):
                candidates_ms[bname] = round(bms, 4)
                valid_backends.append((bms, be))
            else:
                candidates_ms[bname] = f"rejected_parity(max_rel={max_rel:.3e},rel_l2={rel_l2:.3e})"
        except RuntimeError:
            candidates_ms[bname] = "unsupported"
            candidate_diffs[bname] = "unsupported"

    del q0, k0, v0, do0, math_o, math_dq, math_dk, math_dv
    torch.cuda.empty_cache()

    if requested == "math":
        chosen = SDPBackend.MATH
    elif requested == "efficient":
        if any(be == SDPBackend.EFFICIENT_ATTENTION for _, be in valid_backends):
            chosen = SDPBackend.EFFICIENT_ATTENTION
        else:
            raise RuntimeError(f"--f32-sdpa efficient requested but invalid: {candidates_ms}")
    else:
        valid_backends.sort(key=lambda item: item[0])
        chosen = valid_backends[0][1]

    chosen_name = _backend_name(chosen)
    note = (
        f"FlashAttention-2 cannot run FP32 ({flash_reason}); "
        f"selected fastest valid FP32 SDPA backend: {chosen_name} "
        f"(candidates_ms={candidates_ms})."
    )
    return chosen, {
        "sdpa_backend": chosen_name,
        "sdpa_f32_flash_supported": flash_ok,
        "sdpa_f32_flash_reason": flash_reason,
        "sdpa_f32_candidates_ms": candidates_ms,
        "sdpa_f32_candidate_diffs": candidate_diffs,
        "sdpa_selection_note": note,
        "gqa_mode": "mha" if cfg.H == cfg.Hkv else "native_enable_gqa",
    }


# ---------------------------------------------------------------------------
# Training Step Runner (Parity + Explicit CUDA Graph + CUDA Event Timing)
# ---------------------------------------------------------------------------


def _restore_pristine_state_inplace(
    cell_dir: str,
    params: Sequence[nn.Parameter],
    opt: torch.optim.Optimizer,
    expected_n: int,
    *,
    zero_grads: bool = False,
    logical_vocab: Optional[int] = None,
) -> None:
    """Restores initial weights and zeroes AdamW state strictly in-place (keeps CUDA Graph ptrs)."""
    load_params_from_chunks_inplace(cell_dir, params, expected_n, logical_vocab=logical_vocab)
    with torch.no_grad():
        for p in params:
            if zero_grads and p.grad is not None:
                p.grad.zero_()
            st = opt.state.get(p)
            if st is not None:
                for val in st.values():
                    if isinstance(val, torch.Tensor):
                        val.zero_()


def _max_rel_list_diff(got: Sequence[float], ref: Sequence[float]) -> float:
    """Largest elementwise relative difference of got against ref (inf on length mismatch)."""
    if len(got) != len(ref) or not ref:
        return float("inf")
    worst = 0.0
    for g, r in zip(got, ref):
        if not (math.isfinite(g) and math.isfinite(r)):
            return float("inf")
        rel = abs(g - r) / max(abs(r), 1e-12)
        if rel > worst:
            worst = rel
    return worst


def _sync(device: torch.device) -> None:
    """Synchronizes the CUDA device (no-op on CPU)."""
    if device.type == "cuda":
        torch.cuda.synchronize(device)


PT_OUTPUT_FILES = (
    "ref_losses.f32",
    "ref_gnorms.f32",
    "ref_pnorm.f32",
    "ref_tensor_gnorms.f32",
    "ref_tensor_pnorms.f32",
    "ref_grads.f32",
    "ref_grads_step5.f32",
    "ref_params.f32",
    "gold_loss.f32",
    "gold_grads.f32",
    "gold_step5_loss.f32",
    "gold_step5_grads.f32",
    "pytorch_result.json",
)


PT_STEP4_CHUNK_STEMS = (
    "ref_step4_params.f32",
    "ref_step4_m.f32",
    "ref_step4_v.f32",
)


def _unlink_stale_pt_outputs(cell_dir: str) -> None:
    """Removes pre-existing PyTorch per-cell dumps/results so failed or partial runs leave no stale files."""
    for fn in PT_OUTPUT_FILES:
        path = os.path.join(cell_dir, fn)
        try:
            os.remove(path)
        except FileNotFoundError:
            pass
    for stem in PT_STEP4_CHUNK_STEMS:
        _remove_named_chunks(cell_dir, stem)


@dataclass
class _CellRunContext:
    """Typed execution context shared across the phases of a single run_cell invocation."""

    cfg: CellConfig
    cell_dir: str
    device: torch.device
    use_bf16: bool
    sdpa_backend: SDPBackend
    sdpa_info: Dict[str, Any]
    fp32_policy: Dict[str, Any]
    v_padded: int
    pad_vocab: bool
    extra_pad_params: int
    want_full_parity: bool
    parity_steps: int
    eager_ref_steps: int
    replay_loss_rtol: float
    replay_gnorm_rtol: float
    model: CausalLM
    params: List[nn.Parameter]
    opt: torch.optim.Optimizer
    use_fused: bool
    use_capturable: bool
    wrapper: CausalLMWithLoss
    compiled_wrapper: nn.Module
    host_batches: List[Tuple[torch.Tensor, torch.Tensor]]
    static_x: torch.Tensor
    static_y: torch.Tensor
    static_x_ptr: int
    static_y_ptr: int
    static_loss: torch.Tensor
    static_gnorm: torch.Tensor

    def select_batch(self, step_0based: int) -> None:
        """Copies parity batch step_0based into the static id/target tensors in place."""
        bx, by = self.host_batches[step_0based]
        self.static_x.copy_(bx, non_blocking=False)
        self.static_y.copy_(by, non_blocking=False)
        if self.static_x.data_ptr() != self.static_x_ptr or self.static_y.data_ptr() != self.static_y_ptr:
            raise RuntimeError("static_x/static_y device pointer changed during in-place batch copy_")

    def autocast_ctx(self) -> Any:
        # cache_enabled=False: every linear weight is used once per forward (untied lm_head), so
        # autocast's weight cache has a 0% hit rate and would otherwise pin ~2.6 GiB on 8b-4layer.
        """BF16 autocast context for bf16 cells (weight cache off), else a null context."""
        if self.device.type == "cuda":
            return torch.amp.autocast(
                device_type="cuda", dtype=torch.bfloat16, enabled=self.use_bf16, cache_enabled=False
            )
        if self.use_bf16:
            return torch.amp.autocast(
                device_type="cpu", dtype=torch.bfloat16, enabled=True, cache_enabled=False
            )
        return contextlib.nullcontext()

    def sdpa_ctx(self) -> Any:
        """SDPA backend selection context on CUDA, else a null context."""
        if self.device.type == "cuda":
            return sdpa_kernel(self.sdpa_backend)
        return contextlib.nullcontext()

    def restore_pristine(self, *, zero_grads: bool = False) -> None:
        """Reloads the initial weights and resets the optimizer state in place."""
        _restore_pristine_state_inplace(
            self.cell_dir,
            self.params,
            self.opt,
            self.cfg.n_params,
            zero_grads=zero_grads,
            logical_vocab=self.cfg.V,
        )

    def step_body(self, fn: nn.Module, zero_mode: str) -> None:
        """One training step: optional grad zeroing, forward + loss, backward, clip and AdamW."""
        if zero_mode == "set_to_none":
            self.opt.zero_grad(set_to_none=True)
        elif zero_mode == "zero_inplace":
            self.opt.zero_grad(set_to_none=False)
        elif zero_mode != "none":
            raise ValueError(f"Unknown zero_mode: {zero_mode}")
        with self.sdpa_ctx():
            with self.autocast_ctx():
                loss = fn(self.static_x, self.static_y)
        loss.backward()
        gnorm = torch.nn.utils.clip_grad_norm_(
            self.params,
            max_norm=CLIP_MAX_NORM,
            norm_type=2.0,
            error_if_nonfinite=False,
            foreach=True,
        )
        self.opt.step()
        self.static_loss.copy_(loss.detach().float())
        self.static_gnorm.copy_(gnorm.detach().float())


@dataclass
class _ParityOutcome:
    """Captured graph state, 5-step parity metrics, and capture/diagnostic peak memory."""

    cuda_graph: Optional[Any]
    cuda_graph_captured: bool
    cuda_graph_fallback_reason: str
    grad_zero_mode: str
    losses: List[float]
    gnorms: List[float]
    pnorm: float
    tensor_pnorms: List[float]
    replay_loss_rel: float
    replay_gnorm_rel: float
    replay_verified: bool
    step5_grad_capture_mode: str
    capture_peak_mem_bytes: int
    capture_peak_reserved_bytes: int
    diagnostic_peak_mem_bytes: int
    diagnostic_peak_reserved_bytes: int


def _init_cell_context(
    data_root: str,
    cfg: CellConfig,
    device: torch.device,
    *,
    seed: int,
    f32_sdpa: str,
    pad_vocab: bool,
    dump_full_parity: bool,
    auto_prep: bool,
    parity_steps: int,
) -> _CellRunContext:
    """Prepares disk inputs, configures strict FP32/SDPA, allocates model/optimizer, and loads batches."""
    cell_dir = os.path.join(data_root, cfg.cell)
    if auto_prep:
        prep_cell_dir(data_root, cfg, seed=seed, force=False)
    elif not os.path.exists(_chunk_path(cell_dir, 0)):
        raise FileNotFoundError(f"Missing params.f32.000 in {cell_dir} (--no-auto-prep)")

    _unlink_stale_pt_outputs(cell_dir)
    fp32_policy = _configure_strict_fp32(device)

    use_bf16 = cfg.dtype == "bf16"
    if use_bf16:
        sdpa_backend, use_native_gqa, sdpa_info = probe_bf16_sdpa_and_gqa(device, cfg)
    else:
        sdpa_backend, sdpa_info = probe_f32_sdpa(device, cfg, requested=f32_sdpa)
        use_native_gqa = cfg.H != cfg.Hkv

    v_padded = _pad_vocab_64(cfg.V) if pad_vocab else cfg.V
    extra_pad_params = (v_padded - cfg.V) * cfg.D

    model = CausalLM(cfg, use_native_gqa=use_native_gqa, vocab_padded=v_padded).to(device)
    params = model.ordered_params()
    if len(params) != len(list(model.parameters())):
        raise RuntimeError("ordered_params() mismatch with model.parameters()")
    if sum(p.numel() for p in params) != cfg.n_params + extra_pad_params:
        raise RuntimeError("Parameter count mismatch")

    load_params_from_chunks_inplace(cell_dir, params, cfg.n_params, logical_vocab=cfg.V)

    cos_np = np.fromfile(os.path.join(cell_dir, "cos.f32"), dtype="<f4").reshape(1, 1, cfg.S, cfg.dh // 2)
    sin_np = np.fromfile(os.path.join(cell_dir, "sin.f32"), dtype="<f4").reshape(1, 1, cfg.S, cfg.dh // 2)
    model.rope_cos.copy_(torch.from_numpy(cos_np.copy()).to(device))
    model.rope_sin.copy_(torch.from_numpy(sin_np.copy()).to(device))

    host_batches: List[Tuple[torch.Tensor, torch.Tensor]] = []
    for step_1b in range(1, parity_steps + 1):
        xp, yp = _batch_paths(cell_dir, step_1b)
        if not (os.path.exists(xp) and os.path.exists(yp)):
            raise FileNotFoundError(
                f"Missing parity batch {step_1b} in {cell_dir}: {os.path.basename(xp)}/{os.path.basename(yp)}"
            )
        bx = torch.from_numpy(np.fromfile(xp, dtype="<i8").reshape(cfg.B, cfg.S).copy()).to(dtype=torch.long)
        by = torch.from_numpy(np.fromfile(yp, dtype="<i8").reshape(cfg.B, cfg.S).copy()).to(dtype=torch.long)
        host_batches.append((bx, by))

    static_x = host_batches[0][0].clone().to(device=device, dtype=torch.long)
    static_y = host_batches[0][1].clone().to(device=device, dtype=torch.long)

    use_fused = device.type == "cuda"
    use_capturable = device.type == "cuda"
    opt = torch.optim.AdamW(
        params,
        lr=ADAMW_LR,
        betas=ADAMW_BETAS,
        eps=ADAMW_EPS,
        weight_decay=ADAMW_WD,
        fused=use_fused,
        capturable=use_capturable,
    )
    # Pre-allocate AdamW moments (exp_avg, exp_avg_sq) and step BEFORE any forward/backward so
    # persistent state lives in contiguous bottom allocator segments without interleaving p.grad.
    step_dev = device if (use_fused or use_capturable) else torch.device("cpu")
    with torch.no_grad():
        for p in params:
            opt.state[p] = {
                "step": torch.zeros((), dtype=torch.float32, device=step_dev),
                "exp_avg": torch.zeros_like(p, memory_format=torch.preserve_format),
                "exp_avg_sq": torch.zeros_like(p, memory_format=torch.preserve_format),
            }

    wrapper = CausalLMWithLoss(model, cfg.V)
    return _CellRunContext(
        cfg=cfg,
        cell_dir=cell_dir,
        device=device,
        use_bf16=use_bf16,
        sdpa_backend=sdpa_backend,
        sdpa_info=sdpa_info,
        fp32_policy=fp32_policy,
        v_padded=v_padded,
        pad_vocab=pad_vocab,
        extra_pad_params=extra_pad_params,
        want_full_parity=cfg.full_parity_default or dump_full_parity,
        parity_steps=parity_steps,
        eager_ref_steps=min(2, parity_steps),
        replay_loss_rtol=1e-4 if not use_bf16 else 2e-2,
        replay_gnorm_rtol=1e-3 if not use_bf16 else 5e-2,
        model=model,
        params=params,
        opt=opt,
        use_fused=use_fused,
        use_capturable=use_capturable,
        wrapper=wrapper,
        compiled_wrapper=wrapper,
        host_batches=host_batches,
        static_x=static_x,
        static_y=static_y,
        static_x_ptr=int(static_x.data_ptr()),
        static_y_ptr=int(static_y.data_ptr()),
        static_loss=torch.zeros((), dtype=torch.float32, device=device),
        static_gnorm=torch.zeros((), dtype=torch.float32, device=device),
    )


def _run_eager_reference(ctx: _CellRunContext) -> Tuple[List[float], List[float]]:
    """Runs 2-step eager reference on distinct batches 1-2 before compile warmup, then restores pristine state."""
    eager_losses: List[float] = []
    eager_gnorms: List[float] = []
    for step_i in range(ctx.eager_ref_steps):
        ctx.select_batch(step_i)
        ctx.opt.zero_grad(set_to_none=True)
        with ctx.sdpa_ctx():
            with ctx.autocast_ctx():
                loss_e = ctx.wrapper(ctx.static_x, ctx.static_y)
        loss_e.backward()
        _sync(ctx.device)
        gnorm_e = torch.nn.utils.clip_grad_norm_(
            ctx.params,
            max_norm=CLIP_MAX_NORM,
            norm_type=2.0,
            error_if_nonfinite=False,
            foreach=True,
        )
        ctx.opt.step()
        _sync(ctx.device)
        eager_losses.append(float(loss_e.detach().float().item()))
        eager_gnorms.append(float(gnorm_e.detach().float().item()))
        del loss_e, gnorm_e

    ctx.restore_pristine()
    ctx.opt.zero_grad(set_to_none=True)
    ctx.select_batch(0)
    _sync(ctx.device)
    gc.collect()
    if ctx.device.type == "cuda":
        torch.cuda.empty_cache()
    return eager_losses, eager_gnorms


def _compile_and_warmup(ctx: _CellRunContext, compile_mode: str, compile_fullgraph: bool) -> None:
    """Compiles wrapper (fail closed) and warms up on batch 1 (side stream on CUDA)."""
    if compile_mode != "none":
        ctx.compiled_wrapper = torch.compile(ctx.wrapper, mode=compile_mode, fullgraph=compile_fullgraph)
    else:
        ctx.compiled_wrapper = ctx.wrapper

    ctx.select_batch(0)
    if ctx.device.type == "cuda":
        warmup_stream = torch.cuda.Stream(device=ctx.device)
        warmup_stream.wait_stream(torch.cuda.current_stream(ctx.device))
        with torch.cuda.stream(warmup_stream):
            for _ in range(3):
                ctx.step_body(ctx.compiled_wrapper, zero_mode="set_to_none")
        torch.cuda.current_stream(ctx.device).wait_stream(warmup_stream)
        _sync(ctx.device)
    else:
        for _ in range(2):
            ctx.step_body(ctx.compiled_wrapper, zero_mode="set_to_none")


def _snapshot_step1_compiled_grads(ctx: _CellRunContext) -> None:
    """Restores pristine state and dumps unclipped step-1 compiled gradients on batch 1."""
    ctx.restore_pristine()
    ctx.opt.zero_grad(set_to_none=True)
    ctx.select_batch(0)
    _sync(ctx.device)
    with ctx.sdpa_ctx():
        with ctx.autocast_ctx():
            loss_g1 = ctx.compiled_wrapper(ctx.static_x, ctx.static_y)
    loss_g1.backward()
    _sync(ctx.device)
    if ctx.v_padded > ctx.cfg.V:
        pad_grad_max = float(ctx.model.lm_head.weight.grad[ctx.cfg.V :].detach().abs().max().item())  # type: ignore[index]
        if pad_grad_max != 0.0:
            raise RuntimeError(f"Non-zero gradient in padded lm_head rows: {pad_grad_max}")
    grad1_views = ctx.model.logical_grad_views()
    tensor_gnorms = compute_tensor_l2_norms(grad1_views)
    save_f32_array(os.path.join(ctx.cell_dir, "ref_tensor_gnorms.f32"), tensor_gnorms)
    if ctx.want_full_parity:
        save_flat_tensors_f32(os.path.join(ctx.cell_dir, "ref_grads.f32"), grad1_views)
    del grad1_views, loss_g1
    ctx.opt.zero_grad(set_to_none=True)
    _sync(ctx.device)


def _snapshot_step5_compiled_grads(
    ctx: _CellRunContext, *, is_cuda_graph: bool, in_graph_zero_inplace: bool
) -> Tuple[str, bool]:
    """Snapshots exact unclipped compiled step-5 grads on step-4 weights & batch 5, with OOM fallback."""
    preserve_graph_grads = is_cuda_graph and not in_graph_zero_inplace
    saved_grads: Optional[List[Optional[torch.Tensor]]] = (
        [p.grad for p in ctx.params] if preserve_graph_grads else None
    )
    loss_g5: Optional[torch.Tensor] = None
    try:
        if is_cuda_graph and in_graph_zero_inplace:
            ctx.opt.zero_grad(set_to_none=False)
        else:
            ctx.opt.zero_grad(set_to_none=True)
        with ctx.sdpa_ctx():
            with ctx.autocast_ctx():
                loss_g5 = ctx.compiled_wrapper(ctx.static_x, ctx.static_y)
        loss_g5.backward()
        _sync(ctx.device)
        if ctx.v_padded > ctx.cfg.V:
            pad_g5 = float(ctx.model.lm_head.weight.grad[ctx.cfg.V :].detach().abs().max().item())  # type: ignore[index]
            if pad_g5 != 0.0:
                raise RuntimeError(f"Non-zero step-5 gradient in padded lm_head rows: {pad_g5}")
        save_flat_tensors_f32(
            os.path.join(ctx.cell_dir, "ref_grads_step5.f32"), ctx.model.logical_grad_views()
        )
        return "compiled_preclip", False
    except torch.OutOfMemoryError:
        return "cpu_unscaled_replay_fallback", True
    finally:
        loss_g5 = None
        if preserve_graph_grads and saved_grads is not None:
            for p, sg in zip(ctx.params, saved_grads):
                p.grad = sg
        elif not (is_cuda_graph and in_graph_zero_inplace):
            ctx.opt.zero_grad(set_to_none=True)
        gc.collect()
        if ctx.device.type == "cuda":
            torch.cuda.empty_cache()


def _snapshot_step4_state(ctx: _CellRunContext) -> None:
    """Dumps exact pre-step-5 logical (params, exp_avg, exp_avg_sq) chunks for matched-state step-5 parity."""
    step_val = float(ctx.opt.state[ctx.params[0]]["step"].item())
    if step_val != float(ctx.parity_steps - 1):
        raise RuntimeError(f"Expected step={ctx.parity_steps - 1} before step 5, got {step_val}")
    if ctx.v_padded > ctx.cfg.V:
        lm_p = ctx.model.lm_head.weight
        for label, ten in (
            ("param", lm_p.detach()),
            ("exp_avg", ctx.opt.state[lm_p]["exp_avg"].detach()),
            ("exp_avg_sq", ctx.opt.state[lm_p]["exp_avg_sq"].detach()),
        ):
            pad_max = float(ten[ctx.cfg.V :].abs().max().item())
            if pad_max != 0.0:
                raise RuntimeError(f"Non-zero step-4 {label} in padded lm_head rows: {pad_max}")
    last_idx = len(ctx.params) - 1
    p_views = ctx.model.logical_param_views()
    m_views = [
        ctx.opt.state[p]["exp_avg"].detach()[: ctx.cfg.V]
        if (i == last_idx and ctx.v_padded > ctx.cfg.V)
        else ctx.opt.state[p]["exp_avg"].detach()
        for i, p in enumerate(ctx.params)
    ]
    v_views = [
        ctx.opt.state[p]["exp_avg_sq"].detach()[: ctx.cfg.V]
        if (i == last_idx and ctx.v_padded > ctx.cfg.V)
        else ctx.opt.state[p]["exp_avg_sq"].detach()
        for i, p in enumerate(ctx.params)
    ]
    save_chunked_tensors_f32(ctx.cell_dir, "ref_step4_params.f32", p_views)
    save_chunked_tensors_f32(ctx.cell_dir, "ref_step4_m.f32", m_views)
    save_chunked_tensors_f32(ctx.cell_dir, "ref_step4_v.f32", v_views)


def _run_parity_steps(
    ctx: _CellRunContext,
    step_fn: Any,
    eager_losses: Sequence[float],
    eager_gnorms: Sequence[float],
    *,
    is_cuda_graph: bool,
    in_graph_zero_inplace: bool = False,
) -> Tuple[List[float], List[float], float, List[float], float, float, bool, str]:
    """Executes parity_steps over distinct batches 1..N, validates finiteness/padding, and checks eager parity."""
    step_losses: List[float] = []
    step_gnorms: List[float] = []
    s5_mode = "not_requested"
    s5_need_unscale = False

    for step_i in range(ctx.parity_steps):
        ctx.select_batch(step_i)
        if ctx.want_full_parity and step_i == ctx.parity_steps - 1:
            if ctx.use_bf16:
                _snapshot_step4_state(ctx)
            s5_mode, s5_need_unscale = _snapshot_step5_compiled_grads(
                ctx, is_cuda_graph=is_cuda_graph, in_graph_zero_inplace=in_graph_zero_inplace
            )

        step_fn()
        _sync(ctx.device)
        cur_loss = float(ctx.static_loss.item())
        cur_gnorm = float(ctx.static_gnorm.item())
        if not math.isfinite(cur_loss):
            raise RuntimeError(f"Non-finite loss at parity step {step_i + 1}: {cur_loss}")
        if not math.isfinite(cur_gnorm):
            raise RuntimeError(f"Non-finite pre-clip grad norm at parity step {step_i + 1}: {cur_gnorm}")
        step_losses.append(cur_loss)
        step_gnorms.append(cur_gnorm)

        if ctx.want_full_parity and step_i == ctx.parity_steps - 1 and s5_need_unscale:
            if ctx.v_padded > ctx.cfg.V:
                pad_g5_fb = float(ctx.model.lm_head.weight.grad[ctx.cfg.V :].detach().abs().max().item())  # type: ignore[index]
                if pad_g5_fb != 0.0:
                    raise RuntimeError(f"Non-zero step-5 fallback gradient in padded lm_head rows: {pad_g5_fb}")
            clip_coef = min(1.0, CLIP_MAX_NORM / (cur_gnorm + 1e-6))
            if not (math.isfinite(clip_coef) and clip_coef > 0.0):
                raise RuntimeError(f"Invalid clip_coef={clip_coef} for step-5 unscale (gnorm={cur_gnorm})")
            save_flat_tensors_f32(
                os.path.join(ctx.cell_dir, "ref_grads_step5.f32"),
                ctx.model.logical_grad_views(),
                scale=1.0 / clip_coef,
            )

    if ctx.v_padded > ctx.cfg.V:
        pad_w_max = float(ctx.model.lm_head.weight.detach()[ctx.cfg.V :].abs().max().item())
        if pad_w_max != 0.0:
            raise RuntimeError(f"Non-zero weight in padded lm_head rows after parity: {pad_w_max}")
    param_views = ctx.model.logical_param_views()
    p_l2 = compute_global_l2_norm(param_views)
    t_pnorms = compute_tensor_l2_norms(param_views)
    l_rel = _max_rel_list_diff(step_losses[: ctx.eager_ref_steps], eager_losses)
    g_rel = _max_rel_list_diff(step_gnorms[: ctx.eager_ref_steps], eager_gnorms)
    ok = (l_rel <= ctx.replay_loss_rtol) and (g_rel <= ctx.replay_gnorm_rtol)
    return step_losses, step_gnorms, p_l2, t_pnorms, l_rel, g_rel, ok, s5_mode


def _try_capture_cuda_graph(
    ctx: _CellRunContext,
    attempt_mode: str,
) -> Tuple[Optional[Any], str, int, int]:
    """Prepares grad buffers and attempts one CUDA Graph capture, returning (graph, err_reason, cap_alloc, cap_resv)."""
    g: Optional[Any] = None
    ws2: Optional[Any] = None
    try:
        ctx.restore_pristine()
        ctx.select_batch(0)
        if attempt_mode == "set_to_none_before_capture":
            ctx.opt.zero_grad(set_to_none=True)
            inner_zero = "none"
        else:
            for p in ctx.params:
                p.grad = torch.zeros_like(p)
            ws2 = torch.cuda.Stream(device=ctx.device)
            ws2.wait_stream(torch.cuda.current_stream(ctx.device))
            with torch.cuda.stream(ws2):
                ctx.step_body(ctx.compiled_wrapper, zero_mode="zero_inplace")
            torch.cuda.current_stream(ctx.device).wait_stream(ws2)
            ctx.restore_pristine(zero_grads=True)
            inner_zero = "zero_inplace"

        _sync(ctx.device)
        gc.collect()
        if ctx.device.type == "cuda":
            torch.cuda.empty_cache()
            torch.cuda.reset_peak_memory_stats(ctx.device)

        g = torch.cuda.CUDAGraph()
        with torch.cuda.graph(g):
            ctx.step_body(ctx.compiled_wrapper, zero_mode=inner_zero)
        _sync(ctx.device)
    except RuntimeError as exc:
        reason = (
            "cuda_graph_capture_oom"
            if isinstance(exc, torch.OutOfMemoryError)
            else f"cuda_graph_capture_failed:{type(exc).__name__}"
        )
        # Best-effort sync so in-flight prep/stream work settles without masking the original error.
        try:
            if ws2 is not None:
                torch.cuda.current_stream(ctx.device).wait_stream(ws2)
            _sync(ctx.device)
        except Exception:
            pass
        ctx.opt.zero_grad(set_to_none=True)
        g = None
        ws2 = None
        gc.collect()
        if ctx.device.type == "cuda":
            try:
                torch.cuda.empty_cache()
            except Exception:
                pass
        ctx.restore_pristine()
        try:
            _sync(ctx.device)
        except Exception:
            pass
        return None, reason, 0, 0

    cap_alloc = int(torch.cuda.max_memory_allocated(ctx.device)) if ctx.device.type == "cuda" else 0
    cap_resv = int(torch.cuda.max_memory_reserved(ctx.device)) if ctx.device.type == "cuda" else 0
    return g, "", cap_alloc, cap_resv


def _capture_cuda_graph_and_parity(
    ctx: _CellRunContext,
    eager_losses: Sequence[float],
    eager_gnorms: Sequence[float],
    *,
    use_cuda_graph: bool,
) -> _ParityOutcome:
    """Captures ONE CUDA Graph (where valid) and executes verified 5-step parity, or falls back cleanly."""
    gc.collect()
    if ctx.device.type == "cuda":
        torch.cuda.empty_cache()
        torch.cuda.reset_peak_memory_stats(ctx.device)

    fallback_reason = ""
    if ctx.device.type == "cuda" and use_cuda_graph:
        last_l_rel = float("inf")
        last_g_rel = float("inf")
        for attempt_mode in ("set_to_none_before_capture", "zero_inplace_in_graph"):
            g, err_reason, cap_alloc, cap_resv = _try_capture_cuda_graph(ctx, attempt_mode)
            if g is None:
                fallback_reason = err_reason
                break

            ctx.restore_pristine(zero_grads=(attempt_mode == "zero_inplace_in_graph"))
            _sync(ctx.device)
            losses, gnorms, pnorm, t_pnorms, l_rel, g_rel, verified, s5_mode = _run_parity_steps(
                ctx,
                g.replay,
                eager_losses,
                eager_gnorms,
                is_cuda_graph=True,
                in_graph_zero_inplace=(attempt_mode == "zero_inplace_in_graph"),
            )
            last_l_rel, last_g_rel = l_rel, g_rel
            if verified:
                return _ParityOutcome(
                    cuda_graph=g,
                    cuda_graph_captured=True,
                    cuda_graph_fallback_reason="",
                    grad_zero_mode=attempt_mode,
                    losses=losses,
                    gnorms=gnorms,
                    pnorm=pnorm,
                    tensor_pnorms=t_pnorms,
                    replay_loss_rel=l_rel,
                    replay_gnorm_rel=g_rel,
                    replay_verified=True,
                    step5_grad_capture_mode=s5_mode,
                    capture_peak_mem_bytes=cap_alloc,
                    capture_peak_reserved_bytes=cap_resv,
                    diagnostic_peak_mem_bytes=int(torch.cuda.max_memory_allocated(ctx.device)),
                    diagnostic_peak_reserved_bytes=int(torch.cuda.max_memory_reserved(ctx.device)),
                )
            ctx.opt.zero_grad(set_to_none=True)
            del g
            gc.collect()
            torch.cuda.empty_cache()

        if not fallback_reason:
            raise RuntimeError(
                f"CUDA Graph replay failed eager parity on {ctx.cfg.cell}: "
                f"loss_rel={last_l_rel:.3e} (tol={ctx.replay_loss_rtol}), "
                f"gnorm_rel={last_g_rel:.3e} (tol={ctx.replay_gnorm_rtol})"
            )
    elif ctx.device.type != "cuda":
        fallback_reason = "cpu_device"
    else:
        fallback_reason = "disabled_by_flag"

    # Non-graph parity path (CPU, --no-cuda-graph, or capture OOM/unsupported).
    ctx.restore_pristine()
    ctx.opt.zero_grad(set_to_none=True)
    _sync(ctx.device)
    if ctx.device.type == "cuda":
        gc.collect()
        torch.cuda.empty_cache()
        torch.cuda.reset_peak_memory_stats(ctx.device)
    losses, gnorms, pnorm, t_pnorms, l_rel, g_rel, verified, s5_mode = _run_parity_steps(
        ctx,
        lambda: ctx.step_body(ctx.compiled_wrapper, zero_mode="set_to_none"),
        eager_losses,
        eager_gnorms,
        is_cuda_graph=False,
        in_graph_zero_inplace=False,
    )
    diag_alloc = int(torch.cuda.max_memory_allocated(ctx.device)) if ctx.device.type == "cuda" else 0
    diag_resv = int(torch.cuda.max_memory_reserved(ctx.device)) if ctx.device.type == "cuda" else 0
    if not verified:
        raise RuntimeError(
            f"Compiled execution failed eager parity on {ctx.cfg.cell}: "
            f"loss_rel={l_rel:.3e} (tol={ctx.replay_loss_rtol}), "
            f"gnorm_rel={g_rel:.3e} (tol={ctx.replay_gnorm_rtol})"
        )
    return _ParityOutcome(
        cuda_graph=None,
        cuda_graph_captured=False,
        cuda_graph_fallback_reason=fallback_reason,
        grad_zero_mode="set_to_none_per_step",
        losses=losses,
        gnorms=gnorms,
        pnorm=pnorm,
        tensor_pnorms=t_pnorms,
        replay_loss_rel=l_rel,
        replay_gnorm_rel=g_rel,
        replay_verified=True,
        step5_grad_capture_mode=s5_mode,
        capture_peak_mem_bytes=0,
        capture_peak_reserved_bytes=0,
        diagnostic_peak_mem_bytes=diag_alloc,
        diagnostic_peak_reserved_bytes=diag_resv,
    )


def _time_cell_steps(
    ctx: _CellRunContext,
    parity: _ParityOutcome,
    *,
    warmup_replays: int,
    trials: int,
    steps_per_trial: int,
) -> Dict[str, Any]:
    """Restores batch 1, resets peak memory, runs warmup + timed trials, and collects hardware stats."""
    def run_step() -> None:
        """Replays the captured graph, or runs one eager compiled step without a graph."""
        if parity.cuda_graph is not None:
            parity.cuda_graph.replay()
        else:
            ctx.step_body(ctx.compiled_wrapper, zero_mode="set_to_none")

    ctx.select_batch(0)
    _sync(ctx.device)
    if ctx.device.type == "cuda":
        gc.collect()
        torch.cuda.empty_cache()
        torch.cuda.reset_peak_memory_stats(ctx.device)
    for _ in range(warmup_replays):
        run_step()
    _sync(ctx.device)

    trials_ms: List[float] = []
    if ctx.device.type == "cuda":
        for _ in range(trials):
            ev_start = torch.cuda.Event(enable_timing=True)
            ev_end = torch.cuda.Event(enable_timing=True)
            ev_start.record()
            for _ in range(steps_per_trial):
                run_step()
            ev_end.record()
            torch.cuda.synchronize(ctx.device)
            trials_ms.append(float(ev_start.elapsed_time(ev_end)) / float(steps_per_trial))
        timing_alloc = int(torch.cuda.max_memory_allocated(ctx.device))
        timing_resv = int(torch.cuda.max_memory_reserved(ctx.device))
        peak_mem_bytes = max(parity.capture_peak_mem_bytes, timing_alloc)
        peak_reserved_bytes = max(parity.capture_peak_reserved_bytes, timing_resv)
        diag_mem_bytes = max(parity.diagnostic_peak_mem_bytes, peak_mem_bytes)
        diag_reserved_bytes = max(parity.diagnostic_peak_reserved_bytes, peak_reserved_bytes)
        props = torch.cuda.get_device_properties(ctx.device)
        gpu_name = _a100_label(props.name, (props.major, props.minor), int(props.total_memory),
                               int(props.multi_processor_count))
    else:
        for _ in range(trials):
            t0 = time.perf_counter()
            for _ in range(steps_per_trial):
                run_step()
            t1 = time.perf_counter()
            trials_ms.append(((t1 - t0) * 1000.0) / float(steps_per_trial))
        peak_mem_bytes = 0
        peak_reserved_bytes = 0
        diag_mem_bytes = 0
        diag_reserved_bytes = 0
        gpu_name = "cpu"

    ms_median = float(statistics.median(trials_ms))
    return {
        "ms_median": ms_median,
        "ms_min": float(min(trials_ms)),
        "ms_mean": float(statistics.mean(trials_ms)),
        "trials_ms": trials_ms,
        "tokens_per_s": (float(ctx.cfg.B * ctx.cfg.S) * 1000.0 / ms_median) if ms_median > 0.0 else 0.0,
        "peak_mem_bytes": peak_mem_bytes,
        "peak_reserved_bytes": peak_reserved_bytes,
        "diagnostic_peak_mem_bytes": diag_mem_bytes,
        "diagnostic_peak_reserved_bytes": diag_reserved_bytes,
        "gpu_name": gpu_name,
    }


def _build_and_save_cell_result(
    ctx: _CellRunContext,
    parity: _ParityOutcome,
    timing: Dict[str, Any],
    *,
    compile_mode: str,
    compile_fullgraph: bool,
    warmup_replays: int,
    trials: int,
    steps_per_trial: int,
) -> Dict[str, Any]:
    """Builds the sanitized cell JSON payload, writes pytorch_result.json, and prints RESULT line."""
    cfg = ctx.cfg
    result: Dict[str, Any] = {
        "impl": "pytorch",
        "cell": cfg.cell,
        "dtype": cfg.dtype,
        "V": cfg.V,
        "V_padded": ctx.v_padded,
        "pad_vocab": ctx.pad_vocab,
        "D": cfg.D,
        "H": cfg.H,
        "Hkv": cfg.Hkv,
        "L": cfg.L,
        "FF": cfg.FF,
        "B": cfg.B,
        "S": cfg.S,
        "ckpt": cfg.ckpt,
        "n_params": cfg.n_params,
        "n_params_allocated": cfg.n_params + ctx.extra_pad_params,
        "ms_median": timing["ms_median"],
        "ms_min": timing["ms_min"],
        "ms_mean": timing["ms_mean"],
        "trials_ms": timing["trials_ms"],
        "tokens_per_s": timing["tokens_per_s"],
        "peak_mem_bytes": timing["peak_mem_bytes"],
        "peak_reserved_bytes": timing["peak_reserved_bytes"],
        "diagnostic_peak_mem_bytes": timing["diagnostic_peak_mem_bytes"],
        "diagnostic_peak_reserved_bytes": timing["diagnostic_peak_reserved_bytes"],
        "losses": parity.losses,
        "gnorms": parity.gnorms,
        "pnorm": parity.pnorm,
        "torch_version": _sanitize_torch_version(torch.__version__),
        "cuda_version": _sanitize_cuda_version(torch.version.cuda),
        "gpu_name": timing["gpu_name"],
        "compile_mode": compile_mode,
        "compile_fullgraph": bool(compile_mode != "none" and compile_fullgraph),
        "cuda_graph_captured": parity.cuda_graph_captured,
        "cuda_graph_fallback_reason": parity.cuda_graph_fallback_reason,
        "grad_zero_mode": parity.grad_zero_mode,
        "graph_replay_verified": parity.replay_verified,
        "graph_replay_vs_eager_loss_max_rel": parity.replay_loss_rel,
        "graph_replay_vs_eager_gnorm_max_rel": parity.replay_gnorm_rel,
        **ctx.fp32_policy,
        "adamw_fused": ctx.use_fused,
        "adamw_capturable": ctx.use_capturable,
        "grad_checkpoint_non_reentrant": cfg.ckpt,
        "full_parity_dumped": ctx.want_full_parity,
        "step5_grad_capture_mode": parity.step5_grad_capture_mode,
        "parity_batch_count": ctx.parity_steps,
        "timed_batch": 1,
        "warmup_replays": warmup_replays,
        "trials": trials,
        "steps_per_trial": steps_per_trial,
        "note": cfg.note,
        **ctx.sdpa_info,
    }
    res_path = os.path.join(ctx.cell_dir, "pytorch_result.json")
    with open(res_path, "w", encoding="utf-8") as fh:
        json.dump(result, fh, indent=2)
        fh.write("\n")
    print("RESULT " + json.dumps(result, separators=(",", ":")), flush=True)
    return result


def run_cell(
    data_root: str,
    cfg: CellConfig,
    device: torch.device,
    *,
    seed: int = DEFAULT_SEED,
    compile_mode: str = "default",
    compile_fullgraph: bool = True,
    f32_sdpa: str = "auto",
    use_cuda_graph: bool = True,
    pad_vocab: bool = False,
    dump_full_parity: bool = False,
    auto_prep: bool = True,
    parity_steps: int = PARITY_STEPS,
    warmup_replays: int = DEFAULT_WARMUP_REPLAYS,
    trials: int = DEFAULT_TRIALS,
    steps_per_trial: int = DEFAULT_STEPS_PER_TRIAL,
) -> Dict[str, Any]:
    """Runs 5-step parity + CUDA-event benchmark for a single cell and writes pytorch_result.json."""
    ctx = _init_cell_context(
        data_root,
        cfg,
        device,
        seed=seed,
        f32_sdpa=f32_sdpa,
        pad_vocab=pad_vocab,
        dump_full_parity=dump_full_parity,
        auto_prep=auto_prep,
        parity_steps=parity_steps,
    )
    eager_losses, eager_gnorms = _run_eager_reference(ctx)
    _compile_and_warmup(ctx, compile_mode=compile_mode, compile_fullgraph=compile_fullgraph)
    _snapshot_step1_compiled_grads(ctx)
    parity = _capture_cuda_graph_and_parity(
        ctx, eager_losses, eager_gnorms, use_cuda_graph=use_cuda_graph
    )

    save_f32_array(os.path.join(ctx.cell_dir, "ref_losses.f32"), parity.losses)
    save_f32_array(os.path.join(ctx.cell_dir, "ref_gnorms.f32"), parity.gnorms)
    save_f32_array(os.path.join(ctx.cell_dir, "ref_pnorm.f32"), [parity.pnorm])
    save_f32_array(os.path.join(ctx.cell_dir, "ref_tensor_pnorms.f32"), parity.tensor_pnorms)
    if ctx.want_full_parity:
        save_flat_tensors_f32(os.path.join(ctx.cell_dir, "ref_params.f32"), ctx.model.logical_param_views())

    timing = _time_cell_steps(
        ctx, parity, warmup_replays=warmup_replays, trials=trials, steps_per_trial=steps_per_trial
    )
    result = _build_and_save_cell_result(
        ctx,
        parity,
        timing,
        compile_mode=compile_mode,
        compile_fullgraph=compile_fullgraph,
        warmup_replays=warmup_replays,
        trials=trials,
        steps_per_trial=steps_per_trial,
    )

    # Clear grads before dropping parity/ctx so no tensor pins the CUDA Graph private pool.
    ctx.opt.zero_grad(set_to_none=True)
    del parity, ctx
    if compile_mode != "none":
        try:
            torch._dynamo.reset()
        except Exception:
            pass
    gc.collect()
    if device.type == "cuda":
        torch.cuda.empty_cache()

    return result


# ---------------------------------------------------------------------------
# JAX Arm (--run-jax): jax.jit value_and_grad + clip + AdamW in one donated XLA executable
# ---------------------------------------------------------------------------

JAX_OUTPUT_FILES = (
    "jax_losses.f32",
    "jax_gnorms.f32",
    "jax_pnorm.f32",
    "jax_tensor_gnorms.f32",
    "jax_tensor_pnorms.f32",
    "jax_grads.f32",
    "jax_grads_step5.f32",
    "jax_params.f32",
    "jax_matched_step5_loss.f32",
    "jax_matched_step5_gnorm.f32",
    "jax_matched_step5_grads.f32",
    "jax_matched_step5_params.f32",
    "jax_result.json",
)

# XLA GEMM policies probed for the JAX arm. "default" lets the XLA autotuner choose between cuBLAS(Lt)
# and Triton GEMM fusions per dot; "cublas" disables Triton GEMM so every dot is a cuBLAS call;
# "cublaslt" additionally routes dots through cuBLASLt (epilogue fusion).
JAX_XLA_POLICIES: Dict[str, str] = {
    "default": "",
    "cublas": "--xla_gpu_enable_triton_gemm=false",
    "cublaslt": "--xla_gpu_enable_triton_gemm=false --xla_gpu_enable_cublaslt=true",
}


def _jax_import(policy: str, mem_fraction: str) -> Tuple[Any, Any]:
    """Applies the XLA GEMM policy and allocator settings, then imports jax (must precede backend init)."""
    if policy not in JAX_XLA_POLICIES:
        raise ValueError(f"Unknown --jax-xla-policy {policy!r}; valid: {sorted(JAX_XLA_POLICIES)}")
    flags = [f for f in os.environ.get("XLA_FLAGS", "").split() if f]
    flags.extend(JAX_XLA_POLICIES[policy].split())
    os.environ["XLA_FLAGS"] = " ".join(flags)
    os.environ.setdefault("XLA_PYTHON_CLIENT_MEM_FRACTION", mem_fraction)
    os.environ.setdefault("XLA_PYTHON_CLIENT_PREALLOCATE", "true")
    import jax  # pylint: disable=import-outside-toplevel
    import jax.numpy as jnp  # pylint: disable=import-outside-toplevel

    return jax, jnp


def _np_chunk_reader(cell_dir: str, stem: str, cfg: CellConfig) -> Any:
    """Yields logical parameter-shaped tensors from <stem>.NNN chunks as numpy float32 arrays."""
    paths = _list_named_chunks(cell_dir, stem)
    if not paths:
        raise FileNotFoundError(f"No {stem}.000 found in {cell_dir}")
    ci, fh = 0, open(paths[0], "rb")
    try:
        for _name, shape, _kind, _std in param_specs(cfg):
            need = int(np.prod(shape))
            parts: List[np.ndarray] = []
            while need > 0:
                part = np.fromfile(fh, dtype="<f4", count=need)
                if part.size == 0:
                    fh.close()
                    ci += 1
                    if ci >= len(paths):
                        raise RuntimeError(f"Truncated {stem} chunks in {cell_dir}")
                    fh = open(paths[ci], "rb")
                    continue
                parts.append(part)
                need -= part.size
            yield (parts[0] if len(parts) == 1 else np.concatenate(parts)).reshape(shape)
        if fh.read(1):
            raise RuntimeError(f"Trailing data in {stem} chunks of {cell_dir}")
    finally:
        fh.close()


def _np_param_reader(cell_dir: str, cfg: CellConfig) -> Any:
    """Yields the logical parameter tensors (exact flat layout) from params.f32.NNN chunks as numpy arrays."""
    return _np_chunk_reader(cell_dir, "params.f32", cfg)


def _jax_load_chunked(jax: Any, cell_dir: str, stem: str, cfg: CellConfig, v_padded: int) -> List[Any]:
    """Uploads chunked FP32 tensors (<stem>.NNN) to device, zero-padding lm_head rows [V:v_padded)."""
    out: List[Any] = []
    specs = param_specs(cfg)
    for i, arr in enumerate(_np_chunk_reader(cell_dir, stem, cfg)):
        if i == len(specs) - 1 and v_padded > cfg.V:
            arr = np.concatenate([arr, np.zeros((v_padded - cfg.V, cfg.D), dtype=np.float32)])
        out.append(jax.device_put(np.ascontiguousarray(arr, dtype=np.float32)))
    jax.block_until_ready(out)
    return out


def _jax_load_params(jax: Any, cell_dir: str, cfg: CellConfig, v_padded: int) -> List[Any]:
    """Uploads the pristine FP32 master weights; lm_head rows [V:v_padded) are zero padding."""
    return _jax_load_chunked(jax, cell_dir, "params.f32", cfg, v_padded)


def _jax_attention(jax: Any, jnp: Any, cfg: CellConfig, q: Any, k: Any, v: Any) -> Any:
    """Causal (GQA-aware) attention on [B, S, H, dh] tensors: cuDNN FlashAttention for BF16 and the XLA
    reference path (strict FP32 dots under precision=HIGHEST) for FP32."""
    scale = 1.0 / math.sqrt(float(cfg.dh))
    impl = "cudnn" if cfg.dtype == "bf16" else "xla"
    return jax.nn.dot_product_attention(q, k, v, scale=scale, is_causal=True, implementation=impl)


def _jax_block_fn(jax: Any, jnp: Any, cfg: CellConfig) -> Any:
    """Returns one pre-RMSNorm block (fused wqkv, NeoX RoPE, causal GQA attention, SwiGLU) with the same
    autocast policy as the PyTorch arm: FP32 residual stream, norms and RoPE math, BF16 GEMM operands."""
    cdt = jnp.bfloat16 if cfg.dtype == "bf16" else jnp.float32
    prec = jax.lax.Precision.HIGHEST if cfg.dtype == "f32" else None
    b, s, d, h, kv, dh = cfg.B, cfg.S, cfg.D, cfg.H, cfg.Hkv, cfg.dh

    def rms(x: Any, w: Any) -> Any:
        """FP32 RMSNorm."""
        return x * jax.lax.rsqrt(jnp.mean(x * x, axis=-1, keepdims=True) + NORM_EPS) * w

    def lin(x: Any, w: Any) -> Any:
        """x @ w.T with GEMM operands (and output) in the compute dtype."""
        return jnp.matmul(x.astype(cdt), w.astype(cdt).T, precision=prec)

    def rope(x: Any, cos: Any, sin: Any) -> Any:
        """NeoX half-split RoPE in FP32, returned in the compute dtype."""
        xf = x.astype(jnp.float32)
        x1, x2 = xf[..., : dh // 2], xf[..., dh // 2:]
        return jnp.concatenate([x1 * cos - x2 * sin, x1 * sin + x2 * cos], axis=-1).astype(cdt)

    def block(x: Any, lp: Sequence[Any], cos: Any, sin: Any) -> Any:
        """One transformer block on the FP32 residual stream x [B, S, D]."""
        n1, wqkv, wo, n2, wgu, wdown = lp
        qkv = lin(rms(x, n1), wqkv)
        q = rope(qkv[..., :d].reshape(b, s, h, dh), cos, sin)
        k = rope(qkv[..., d:d + kv * dh].reshape(b, s, kv, dh), cos, sin)
        v = qkv[..., d + kv * dh:].reshape(b, s, kv, dh)
        attn = _jax_attention(jax, jnp, cfg, q, k, v).reshape(b, s, d)
        x1 = x + lin(attn, wo).astype(jnp.float32)
        gu = lin(rms(x1, n2), wgu).astype(jnp.float32)
        act = (jax.nn.silu(gu[..., : cfg.FF]) * gu[..., cfg.FF:]).astype(cdt)
        return x1 + lin(act, wdown).astype(jnp.float32)

    return jax.checkpoint(block) if cfg.ckpt else block


def _jax_loss_fn(jax: Any, jnp: Any, cfg: CellConfig, cos: Any, sin: Any) -> Any:
    """Builds loss(params, x, y): token embedding, L blocks, final RMSNorm, untied (optionally padded) LM
    head with logits in the compute dtype, and mean FP32 cross-entropy over the logical vocabulary."""
    cdt = jnp.bfloat16 if cfg.dtype == "bf16" else jnp.float32
    prec = jax.lax.Precision.HIGHEST if cfg.dtype == "f32" else None
    block = _jax_block_fn(jax, jnp, cfg)
    cos_b, sin_b = cos[None, :, None, :], sin[None, :, None, :]

    def loss(params: Sequence[Any], x: Any, y: Any) -> Any:
        """Mean next-token cross-entropy of one batch."""
        hcur = params[0][x]
        for li in range(cfg.L):
            hcur = block(hcur, params[1 + 6 * li: 7 + 6 * li], cos_b, sin_b)
        hf = hcur * jax.lax.rsqrt(jnp.mean(hcur * hcur, axis=-1, keepdims=True) + NORM_EPS) * params[-2]
        logits = jnp.matmul(hf.astype(cdt), params[-1].astype(cdt).T, precision=prec)
        logits = logits[..., : cfg.V].astype(jnp.float32).reshape(-1, cfg.V)
        lse = jax.nn.logsumexp(logits, axis=-1)
        tgt = jnp.take_along_axis(logits, y.reshape(-1, 1), axis=-1)[:, 0]
        return jnp.mean(lse - tgt)

    return loss


def _jax_step_fns(jax: Any, jnp: Any, cfg: CellConfig, cos: Any, sin: Any) -> Tuple[Any, Any]:
    """Returns (train_step, grad_fn). train_step(params, m, v, step, x, y) runs value_and_grad, the global
    clip_grad_norm(1.0) and the PyTorch-equivalent AdamW update in one jit with params/m/v/step donated."""
    loss = _jax_loss_fn(jax, jnp, cfg, cos, sin)
    vg = jax.value_and_grad(loss)
    b1, b2 = ADAMW_BETAS

    def train_step(params: List[Any], m: List[Any], v: List[Any], step: Any, x: Any, y: Any) -> Tuple[Any, ...]:
        """One full optimizer step; returns (params, m, v, step, loss, pre-clip grad norm)."""
        lval, grads = vg(params, x, y)
        gnorm = jnp.sqrt(sum(jnp.sum(jnp.square(g)) for g in grads))
        coef = jnp.minimum(CLIP_MAX_NORM / (gnorm + 1e-6), 1.0)
        step = step + 1.0
        step_size = ADAMW_LR / (1.0 - b1 ** step)
        bc2_sqrt = jnp.sqrt(1.0 - b2 ** step)
        new_p, new_m, new_v = [], [], []
        for p, g, mi, vi in zip(params, grads, m, v):
            g = g * coef
            mi = b1 * mi + (1.0 - b1) * g
            vi = b2 * vi + (1.0 - b2) * g * g
            p = p * (1.0 - ADAMW_LR * ADAMW_WD)
            new_p.append(p - step_size * mi / (jnp.sqrt(vi) / bc2_sqrt + ADAMW_EPS))
            new_m.append(mi)
            new_v.append(vi)
        return new_p, new_m, new_v, step, lval, gnorm

    return jax.jit(train_step, donate_argnums=(0, 1, 2, 3)), jax.jit(vg)


def _jax_host_tensors(jax: Any, arrs: Sequence[Any], cfg: CellConfig) -> List[np.ndarray]:
    """Copies device tensors to host FP32 numpy arrays, slicing the padded lm_head to its logical rows."""
    out = [np.asarray(jax.device_get(a), dtype=np.float32) for a in arrs]
    out[-1] = out[-1][: cfg.V]
    return out


def _np_tensor_norms(tensors: Sequence[np.ndarray]) -> List[float]:
    """FP64-accumulated per-tensor L2 norms (bounded chunks), matching compute_tensor_l2_norms."""
    out = []
    for t in tensors:
        flat = t.reshape(-1)
        acc = 0.0
        for off in range(0, flat.size, NORM_CHUNK_FLOATS):
            c = flat[off: off + NORM_CHUNK_FLOATS].astype(np.float64)
            acc += float(np.dot(c, c))
        out.append(math.sqrt(acc))
    return out


def _np_save_flat(path: str, tensors: Sequence[np.ndarray]) -> None:
    """Writes tensors as one contiguous little-endian FP32 file."""
    with open(path, "wb") as fh:
        for t in tensors:
            fh.write(np.ascontiguousarray(t, dtype="<f4").tobytes())


def _jax_grad_snapshot(jax: Any, grad_fn: Any, params: List[Any], batch: Tuple[Any, Any], cfg: CellConfig,
                       path: str) -> List[float]:
    """Dumps unclipped gradients of params on batch to path and returns their per-tensor norms."""
    _loss, grads = grad_fn(params, batch[0], batch[1])
    pad = float(np.max(np.abs(np.asarray(jax.device_get(grads[-1][cfg.V:]))))) if grads[-1].shape[0] > cfg.V else 0.0
    if pad != 0.0:
        raise RuntimeError(f"Non-zero gradient in padded lm_head rows: {pad}")
    host = _jax_host_tensors(jax, grads, cfg)
    del grads
    _np_save_flat(path, host)
    return _np_tensor_norms(host)


def _jax_offload(jax: Any, arrs: List[Any]) -> List[np.ndarray]:
    """Moves device arrays to host (freeing HBM for the gradient snapshot) and returns the host copies."""
    host = [np.asarray(jax.device_get(a)) for a in arrs]
    for a in arrs:
        a.delete()
    return host


def _jax_parity_steps(jax: Any, jnp: Any, ctx: Dict[str, Any]) -> Dict[str, Any]:
    """Runs the 5 parity steps on distinct batches from the pristine init, dumping step-1 and step-5
    unclipped gradients, then the step-5 weights and norms. Returns the parity metrics and live state."""
    cfg, cdir, batches = ctx["cfg"], ctx["cell_dir"], ctx["batches"]
    params = _jax_load_params(jax, cdir, cfg, ctx["v_padded"])
    tgn = _jax_grad_snapshot(jax, ctx["grad_fn"], params, batches[0], cfg, os.path.join(cdir, "jax_grads.f32"))
    save_f32_array(os.path.join(cdir, "jax_tensor_gnorms.f32"), tgn)
    m = [jnp.zeros_like(p) for p in params]
    v = [jnp.zeros_like(p) for p in params]
    step = jnp.zeros((), dtype=jnp.float32)
    losses: List[float] = []
    gnorms: List[float] = []
    for i, (bx, by) in enumerate(batches):
        if i == len(batches) - 1:
            hm, hv = _jax_offload(jax, m), _jax_offload(jax, v)
            _jax_grad_snapshot(jax, ctx["grad_fn"], params, (bx, by), cfg, os.path.join(cdir, "jax_grads_step5.f32"))
            m, v = [jax.device_put(a) for a in hm], [jax.device_put(a) for a in hv]
            del hm, hv
        params, m, v, step, lval, gn = ctx["train_step"](params, m, v, step, bx, by)
        losses.append(float(lval))
        gnorms.append(float(gn))
        if not (math.isfinite(losses[-1]) and math.isfinite(gnorms[-1])):
            raise RuntimeError(f"Non-finite JAX loss/gnorm at parity step {i + 1}: {losses[-1]} / {gnorms[-1]}")
    if ctx["v_padded"] > cfg.V and float(jnp.max(jnp.abs(params[-1][cfg.V:]))) != 0.0:
        raise RuntimeError("Non-zero weight in padded lm_head rows after JAX parity")
    host = _jax_host_tensors(jax, params, cfg)
    _np_save_flat(os.path.join(cdir, "jax_params.f32"), host)
    tpn = _np_tensor_norms(host)
    del host
    save_f32_array(os.path.join(cdir, "jax_losses.f32"), losses)
    save_f32_array(os.path.join(cdir, "jax_gnorms.f32"), gnorms)
    pnorm = math.sqrt(sum(t * t for t in tpn))
    save_f32_array(os.path.join(cdir, "jax_pnorm.f32"), [pnorm])
    save_f32_array(os.path.join(cdir, "jax_tensor_pnorms.f32"), tpn)
    return {"losses": losses, "gnorms": gnorms, "pnorm": pnorm, "state": (params, m, v, step)}


def _jax_time_steps(jax: Any, ctx: Dict[str, Any], state: Tuple[Any, ...], *, warmup_replays: int,
                    trials: int, steps_per_trial: int) -> Tuple[List[float], Tuple[Any, ...]]:
    """Times back-to-back asynchronous dispatches of the donated train step on batch 1. Each trial is
    host wall time from a drained device to block_until_ready after steps_per_trial steps."""
    bx, by = ctx["batches"][0]
    params, m, v, step = state
    for _ in range(warmup_replays):
        params, m, v, step, lval, _gn = ctx["train_step"](params, m, v, step, bx, by)
    jax.block_until_ready((params, m, v, step, lval))
    trials_ms: List[float] = []
    for _ in range(trials):
        t0 = time.perf_counter()
        for _ in range(steps_per_trial):
            params, m, v, step, lval, _gn = ctx["train_step"](params, m, v, step, bx, by)
        jax.block_until_ready((params, m, v, step, lval))
        trials_ms.append((time.perf_counter() - t0) * 1000.0 / float(steps_per_trial))
    return trials_ms, (params, m, v, step)


def _cuda_total_mem_bytes() -> int:
    """Total HBM of CUDA device 0 via the driver API (0 when unavailable)."""
    import ctypes  # pylint: disable=import-outside-toplevel

    try:
        cu = ctypes.CDLL("libcuda.so.1")
        dev, total = ctypes.c_int(0), ctypes.c_size_t(0)
        if cu.cuInit(0) != 0 or cu.cuDeviceGet(ctypes.byref(dev), 0) != 0:
            return 0
        if cu.cuDeviceTotalMem_v2(ctypes.byref(total), dev) != 0:
            return 0
        return int(total.value)
    except OSError:
        return 0


def _jax_versions(jax: Any) -> Dict[str, Any]:
    """Public jax / jaxlib / CUDA plugin / cuDNN versions of the JAX arm."""
    import jaxlib  # pylint: disable=import-outside-toplevel

    info: Dict[str, Any] = {"jax_version": jax.__version__, "jaxlib_version": jaxlib.__version__}
    try:
        from jax._src.lib import cuda_versions  # pylint: disable=import-outside-toplevel

        if cuda_versions is not None:
            cudnn = int(cuda_versions.cudnn_get_version())
            info["cudnn_version"] = f"{cudnn // 10000}.{(cudnn // 100) % 100}.{cudnn % 100}"
            rt = int(cuda_versions.cuda_runtime_get_version())
            info["cuda_runtime_version"] = f"{rt // 1000}.{(rt // 10) % 100}"
    except (ImportError, AttributeError):
        pass
    return info


def _jax_init_context(jax: Any, jnp: Any, data_root: str, cfg: CellConfig, *, pad_vocab: bool,
                      parity_steps: int) -> Dict[str, Any]:
    """Loads RoPE tables and parity batches, removes stale JAX outputs and builds the jitted step fns."""
    cell_dir = os.path.join(data_root, cfg.cell)
    if not os.path.exists(_chunk_path(cell_dir, 0)):
        raise FileNotFoundError(f"Missing params.f32.000 in {cell_dir}: run --prep first")
    for fn in JAX_OUTPUT_FILES:
        with contextlib.suppress(FileNotFoundError):
            os.remove(os.path.join(cell_dir, fn))
    if cfg.dtype == "f32":
        jax.config.update("jax_default_matmul_precision", "highest")
    tabs = [np.fromfile(os.path.join(cell_dir, f"{n}.f32"), dtype="<f4").reshape(cfg.S, cfg.dh // 2)
            for n in ("cos", "sin")]
    cos, sin = (jax.device_put(t) for t in tabs)
    batches = []
    for step_1b in range(1, parity_steps + 1):
        xp, yp = _batch_paths(cell_dir, step_1b)
        bx = np.fromfile(xp, dtype="<i8").reshape(cfg.B, cfg.S).astype(np.int32)
        by = np.fromfile(yp, dtype="<i8").reshape(cfg.B, cfg.S).astype(np.int32)
        batches.append((jax.device_put(bx), jax.device_put(by)))
    train_step, grad_fn = _jax_step_fns(jax, jnp, cfg, cos, sin)
    return {"cfg": cfg, "cell_dir": cell_dir, "batches": batches, "train_step": train_step, "grad_fn": grad_fn,
            "v_padded": _pad_vocab_64(cfg.V) if pad_vocab else cfg.V, "pad_vocab": pad_vocab}


def _jax_result(jax: Any, ctx: Dict[str, Any], parity: Dict[str, Any], trials_ms: List[float], *,
                policy: str, warmup_replays: int, steps_per_trial: int) -> Dict[str, Any]:
    """Builds the sanitized jax_result.json manifest."""
    cfg = ctx["cfg"]
    dev = jax.devices()[0]
    stats = dev.memory_stats() or {}
    cap = tuple(int(c) for c in str(getattr(dev, "compute_capability", "0.0")).split("."))
    med = float(statistics.median(trials_ms))
    return {
        "impl": "jax", "cell": cfg.cell, "dtype": cfg.dtype, "V": cfg.V, "V_padded": ctx["v_padded"],
        "pad_vocab": ctx["pad_vocab"], "D": cfg.D, "H": cfg.H, "Hkv": cfg.Hkv, "L": cfg.L, "FF": cfg.FF,
        "B": cfg.B, "S": cfg.S, "ckpt": cfg.ckpt, "n_params": cfg.n_params,
        "ms_median": med, "ms_min": float(min(trials_ms)), "ms_mean": float(statistics.mean(trials_ms)),
        "trials_ms": trials_ms, "tokens_per_s": float(cfg.B * cfg.S) * 1000.0 / med,
        "peak_mem_bytes": int(stats.get("peak_bytes_in_use", 0)),
        "losses": parity["losses"], "gnorms": parity["gnorms"], "pnorm": parity["pnorm"],
        **_jax_versions(jax),
        "gpu_name": _a100_label(str(dev.device_kind), cap, _cuda_total_mem_bytes(), int(getattr(dev, "core_count", 0))),
        "xla_gemm_policy": policy, "jit": "jax.jit(value_and_grad + clip + AdamW, donate params/m/v/step)",
        "attention": "cudnn-flash" if cfg.dtype == "bf16" else "xla-strict-f32",
        "matmul_precision": "highest" if cfg.dtype == "f32" else "bf16-operands-f32-accumulate",
        "grad_checkpoint": "jax.checkpoint per block" if cfg.ckpt else "none",
        "timer": "host wall clock around back-to-back async dispatches, drained with block_until_ready",
        "full_parity_dumped": True, "parity_batch_count": len(parity["losses"]), "timed_batch": 1,
        "warmup_replays": warmup_replays, "trials": len(trials_ms), "steps_per_trial": steps_per_trial,
        "note": cfg.note,
    }


def _jax_matched_step5(jax: Any, jnp: Any, ctx: Dict[str, Any]) -> None:
    """Runs one matched-state step 5 on PyTorch's exact step-4 (params, m, v, step=4) for BF16 parity."""
    cfg, cdir = ctx["cfg"], ctx["cell_dir"]
    if cfg.dtype != "bf16" or not _list_named_chunks(cdir, "ref_step4_params.f32"):
        return
    p4 = _jax_load_chunked(jax, cdir, "ref_step4_params.f32", cfg, ctx["v_padded"])
    bx, by = ctx["batches"][-1]
    _jax_grad_snapshot(jax, ctx["grad_fn"], p4, (bx, by), cfg, os.path.join(cdir, "jax_matched_step5_grads.f32"))
    m4 = _jax_load_chunked(jax, cdir, "ref_step4_m.f32", cfg, ctx["v_padded"])
    v4 = _jax_load_chunked(jax, cdir, "ref_step4_v.f32", cfg, ctx["v_padded"])
    step4 = jnp.array(float(len(ctx["batches"]) - 1), dtype=jnp.float32)
    p5, m5, v5, _s5, lval, gn = ctx["train_step"](p4, m4, v4, step4, bx, by)
    save_f32_array(os.path.join(cdir, "jax_matched_step5_loss.f32"), [float(lval)])
    save_f32_array(os.path.join(cdir, "jax_matched_step5_gnorm.f32"), [float(gn)])
    host = _jax_host_tensors(jax, p5, cfg)
    _np_save_flat(os.path.join(cdir, "jax_matched_step5_params.f32"), host)
    for arrs in (p5, m5, v5):
        for a in arrs:
            a.delete()


def run_cell_jax(data_root: str, cfg: CellConfig, *, policy: str, pad_vocab: bool, mem_fraction: str = "0.97",
                 parity_steps: int = PARITY_STEPS, warmup_replays: int = DEFAULT_WARMUP_REPLAYS,
                 trials: int = DEFAULT_TRIALS, steps_per_trial: int = DEFAULT_STEPS_PER_TRIAL) -> Dict[str, Any]:
    """JAX arm: 5-step parity (full dumps) then timed donated train steps; writes jax_result.json."""
    jax, jnp = _jax_import(policy, mem_fraction)
    ctx = _jax_init_context(jax, jnp, data_root, cfg, pad_vocab=pad_vocab, parity_steps=parity_steps)
    parity = _jax_parity_steps(jax, jnp, ctx)
    trials_ms, live_state = _jax_time_steps(jax, ctx, parity.pop("state"), warmup_replays=warmup_replays,
                                            trials=trials, steps_per_trial=steps_per_trial)
    for arr in live_state[:3]:
        for a in arr:
            a.delete()
    _jax_matched_step5(jax, jnp, ctx)
    result = _jax_result(jax, ctx, parity, trials_ms, policy=policy, warmup_replays=warmup_replays,
                         steps_per_trial=steps_per_trial)
    with open(os.path.join(ctx["cell_dir"], "jax_result.json"), "w", encoding="utf-8") as fh:
        json.dump(result, fh, indent=2)
        fh.write("\n")
    print("RESULT " + json.dumps(result, separators=(",", ":")), flush=True)
    return result


# ---------------------------------------------------------------------------
# Five-Step Parity Comparator (--check)
# ---------------------------------------------------------------------------


def _rel_err_vec(ref: np.ndarray, got: np.ndarray) -> Tuple[float, float, float]:
    """Returns (max_abs_diff, max_per_step_rel_diff, rel_l2_diff) for two float32 vectors."""
    r = ref.astype(np.float64, copy=False)
    g = got.astype(np.float64, copy=False)
    if r.shape != g.shape:
        raise ValueError(f"Shape mismatch: ref {r.shape} vs got {g.shape}")
    if not (np.all(np.isfinite(r)) and np.all(np.isfinite(g))):
        return float("inf"), float("inf"), float("inf")
    diff = np.abs(r - g)
    max_abs = float(np.max(diff)) if diff.size else 0.0
    per_elem_rel = diff / np.maximum(np.abs(r), 1e-12)
    max_rel = float(np.max(per_elem_rel)) if per_elem_rel.size else 0.0
    l2_diff = float(np.linalg.norm(diff))
    l2_ref = float(np.linalg.norm(r))
    rel_l2 = l2_diff / max(l2_ref, 1e-30)
    return max_abs, max_rel, rel_l2


def _cosine(dot: float, sq_ref: float, sq_got: float) -> float:
    """Cosine similarity from a dot product and two squared norms, clamped to [-1, 1] (-1 when nonfinite)."""
    if not (math.isfinite(dot) and math.isfinite(sq_ref) and math.isfinite(sq_got)):
        return -1.0
    if sq_ref <= 0.0 or sq_got <= 0.0:
        return 1.0 if (sq_ref == 0.0 and sq_got == 0.0) else 0.0
    val = dot / (math.sqrt(sq_ref) * math.sqrt(sq_got))
    if not math.isfinite(val):
        return -1.0
    return max(-1.0, min(1.0, val))


def _comparison_blocks(total: int, block_floats: int, init_paths: Sequence[str]):
    """Yields bounded blocks, optionally reading the pristine weights alongside the two arms."""
    if not init_paths:
        for off in range(0, total, block_floats):
            yield min(total - off, block_floats), None
        return
    if sum(os.path.getsize(path) for path in init_paths) != total * 4:
        raise ValueError("Shared initial weights have a different size than the two parameter dumps")
    for path in init_paths:
        with open(path, "rb") as fd:
            while True:
                chunk = np.fromfile(fd, dtype="<f4", count=block_floats)
                if chunk.size == 0:
                    break
                yield int(chunk.size), chunk.astype(np.float64)


def _compare_large_f32_files(ref_path: str, got_path: str, block_floats: int = 1 << 20,
                             init_paths: Sequence[str] = ()) -> Dict[str, float]:
    """Streams flat float32 files, optionally comparing weight increments from shared init."""
    ref_sz = os.path.getsize(ref_path)
    got_sz = os.path.getsize(got_path)
    if ref_sz != got_sz or (ref_sz % 4) != 0:
        raise ValueError(
            f"File size mismatch: {os.path.basename(ref_path)} ({ref_sz} B) vs "
            f"{os.path.basename(got_path)} ({got_sz} B)"
        )
    total = ref_sz // 4
    max_abs = 0.0
    max_ref = 0.0
    sq_diff = 0.0
    sq_ref = 0.0
    sq_got = 0.0
    cross = 0.0
    update_ref = update_got = update_cross = 0.0
    nonfinite = False

    with open(ref_path, "rb") as rf, open(got_path, "rb") as gf:
        for take, init in _comparison_blocks(total, block_floats, init_paths):
            r = np.fromfile(rf, dtype="<f4", count=take).astype(np.float64)
            g = np.fromfile(gf, dtype="<f4", count=take).astype(np.float64)
            if not (
                np.all(np.isfinite(r))
                and np.all(np.isfinite(g))
                and (init is None or np.all(np.isfinite(init)))
            ):
                nonfinite = True
                break
            d = np.abs(r - g)
            max_abs = max(max_abs, float(np.max(d)))
            max_ref = max(max_ref, float(np.max(np.abs(r))))
            sq_diff += float(np.dot(d, d))
            sq_ref += float(np.dot(r, r))
            sq_got += float(np.dot(g, g))
            cross += float(np.dot(r, g))
            if init is not None:
                r -= init
                g -= init
                update_ref += float(np.dot(r, r))
                update_got += float(np.dot(g, g))
                update_cross += float(np.dot(r, g))

    if nonfinite:
        return {"n_elems": total, "max_abs_diff": float("inf"), "max_rel_diff": float("inf"),
                "rel_l2_diff": float("inf"), "cosine": -1.0}
    result = {
        "n_elems": total,
        "max_abs_diff": max_abs,
        "max_rel_diff": max_abs / max(max_ref, 1e-30),
        "rel_l2_diff": math.sqrt(sq_diff) / max(math.sqrt(sq_ref), 1e-30),
        "cosine": _cosine(cross, sq_ref, sq_got),
    }
    if init_paths:
        result.update({"update_rel_l2_diff": math.sqrt(sq_diff) / max(math.sqrt(update_ref), 1e-30),
                       "update_cosine": _cosine(update_cross, update_ref, update_got),
                       "ref_update_l2": math.sqrt(update_ref), "alien_update_l2": math.sqrt(update_got)})
    return result


def _per_tensor_norm_diff(
    ref: np.ndarray, got: np.ndarray, names: Sequence[str], arm: str = "alien"
) -> Dict[str, Any]:
    """Computes max elementwise relative diff across per-tensor L2 norms and identifies worst tensor."""
    r = ref.astype(np.float64, copy=False)
    g = got.astype(np.float64, copy=False)
    if r.shape != g.shape or r.size != len(names):
        raise ValueError(f"Per-tensor norm shape mismatch: ref={r.shape}, got={g.shape}, names={len(names)}")
    if not (np.all(np.isfinite(r)) and np.all(np.isfinite(g))):
        return {"n_tensors": int(r.size), "max_abs_diff": float("inf"), "max_rel_diff": float("inf"), "worst_tensor": "nonfinite"}
    diff = np.abs(r - g)
    rel = diff / np.maximum(np.abs(r), 1e-12)
    worst_idx = int(np.argmax(rel)) if rel.size else 0
    return {
        "n_tensors": int(r.size),
        "max_abs_diff": float(np.max(diff)) if diff.size else 0.0,
        "max_rel_diff": float(rel[worst_idx]) if rel.size else 0.0,
        "worst_tensor": names[worst_idx] if names else "",
        "worst_ref": float(r[worst_idx]) if rel.size else 0.0,
        f"worst_{arm}": float(g[worst_idx]) if rel.size else 0.0,
    }


def _file_sha256(path: str) -> Optional[str]:
    """Computes hex SHA-256 of a file on disk in bounded 4 MiB chunks (None if absent)."""
    if not os.path.exists(path):
        return None
    h = hashlib.sha256()
    with open(path, "rb") as fh:
        while True:
            blk = fh.read(4 << 20)
            if not blk:
                break
            h.update(blk)
    return h.hexdigest()


def _script_sha256_map() -> Dict[str, str]:
    """Computes live SHA-256 digests of the Python and Alien harness scripts from disk."""
    here = os.path.dirname(os.path.abspath(__file__))
    out: Dict[str, str] = {}
    for fn in ("bench_a100_pt_vs_aln_train.aln", "bench_a100_pt_vs_aln_train.py"):
        digest = _file_sha256(os.path.join(here, fn))
        if digest is not None:
            out[fn] = digest
    return out


def _current_parity_thresholds(dtype: str, cell: str) -> Dict[str, Any]:
    """Canonical parity threshold snapshot for (dtype, cell), recorded by --check and verified by --collect."""
    is_f32 = dtype == "f32"
    base: Dict[str, Any] = {
        "version": PARITY_THRESHOLDS_VERSION,
        "loss_rtol": F32_LOSS_RTOL if is_f32 else BF16_LOSS_RTOL,
        "gnorm_rtol": F32_GNORM_RTOL if is_f32 else BF16_STEP1_GNORM_RTOL,
        "tensor_gnorm_rtol": F32_GNORM_RTOL if is_f32 else BF16_GNORM_RTOL,
        "pnorm_rtol": F32_PNORM_RTOL if is_f32 else BF16_PNORM_RTOL,
        "grad_rtol": F32_GRAD_RTOL if is_f32 else BF16_GRAD_RTOL,
        "min_grad_cosine": MIN_PARITY_COSINE if is_f32 else MIN_BF16_GRAD_COSINE,
        "weight_rtol": F32_WEIGHT_RTOL if is_f32 else BF16_WEIGHT_RTOL,
        "min_weight_cosine": MIN_PARITY_COSINE,
        "update_rtol": F32_UPDATE_RTOL if is_f32 else BF16_UPDATE_RTOL,
        "min_update_cosine": F32_UPDATE_COSINE if is_f32 else BF16_UPDATE_COSINE,
        "grad_norm_self_rtol": GRAD_NORM_SELF_RTOL,
        "closed_loop_step5_grads_gated": bool(is_f32 or cell in BF16_CLOSED_LOOP_STABLE_CELLS),
    }
    if not is_f32:
        base.update({
            "fp64_gold_rel_ratio": BF16_GOLD_REL_RATIO,
            "matched_s5_loss_rtol": MATCHED_S5_LOSS_RTOL,
            "matched_s5_gnorm_rtol": MATCHED_S5_GNORM_RTOL,
            "matched_s5_weight_rtol": MATCHED_S5_WEIGHT_RTOL,
            "matched_s5_weight_cosine": MATCHED_S5_WEIGHT_COSINE,
            "matched_s5_update_rtol": MATCHED_S5_UPDATE_RTOL,
            "matched_s5_update_cosine": MATCHED_S5_UPDATE_COSINE,
            "matched_s5_adamw_self_param_rtol": MATCHED_S5_ADAMW_SELF_PARAM_RTOL,
            "matched_s5_adamw_self_update_rtol": MATCHED_S5_ADAMW_SELF_UPDATE_RTOL,
            "matched_s5_adamw_self_update_cosine": MATCHED_S5_ADAMW_SELF_UPDATE_COSINE,
        })
    return base


def _check_grad_norm_self(
    path: str, reported_gnorm: float, expected_elems: int, block_floats: int = 1 << 20
) -> Tuple[Dict[str, Any], bool]:
    """Recomputes exact FP64 L2 norm of a flat float32 gradient dump and verifies it matches reported_gnorm."""
    if not os.path.exists(path):
        return {"ok": False, "error": f"missing gradient file: {os.path.basename(path)}"}, False
    sz = os.path.getsize(path)
    if (sz % 4) != 0 or (sz // 4) != expected_elems:
        return {"ok": False, "error": f"bad gradient size for {os.path.basename(path)}: {sz} B"}, False
    sq = 0.0
    nonfinite = False
    with open(path, "rb") as fh:
        while True:
            arr = np.fromfile(fh, dtype="<f4", count=block_floats).astype(np.float64)
            if arr.size == 0:
                break
            if not np.all(np.isfinite(arr)):
                nonfinite = True
                break
            sq += float(np.dot(arr, arr))
    if nonfinite or not math.isfinite(reported_gnorm):
        return {"recomputed_gnorm": float("inf"), "reported_gnorm": reported_gnorm, "rel_diff": float("inf"),
                "rtol": GRAD_NORM_SELF_RTOL, "ok": False}, False
    recomp = math.sqrt(sq)
    rel = abs(recomp - reported_gnorm) / max(recomp, 1e-12)
    ok = bool(recomp > 0.0 and rel <= GRAD_NORM_SELF_RTOL)
    return {"recomputed_gnorm": recomp, "reported_gnorm": reported_gnorm, "rel_diff": rel,
            "rtol": GRAD_NORM_SELF_RTOL, "ok": ok}, ok


def _stream_chunked_f32(paths: Sequence[str], block_floats: int):
    """Yields bounded float64 chunks sequentially across chunked little-endian float32 files."""
    for p in paths:
        with open(p, "rb") as fh:
            while True:
                arr = np.fromfile(fh, dtype="<f4", count=block_floats)
                if arr.size == 0:
                    break
                yield arr.astype(np.float64)


def _check_adamw_self_consistency(
    cell_dir: str,
    cfg: CellConfig,
    arm_gnorm: float,
    arm_grads_path: str,
    arm_params_path: str,
    *,
    step: int = PARITY_STEPS,
    block_floats: int = 1 << 20,
) -> Tuple[Dict[str, Any], bool]:
    """Recomputes exact FP64 decoupled AdamW (step=t, clip_norm, wd) from PyTorch step-4 (P, m, v) plus the arm's
    own step-5 grads/gnorm and compares against the arm's post-step-5 params (catches optimizer/wd/clip bugs)."""
    p4_paths = _list_named_chunks(cell_dir, "ref_step4_params.f32")
    m4_paths = _list_named_chunks(cell_dir, "ref_step4_m.f32")
    v4_paths = _list_named_chunks(cell_dir, "ref_step4_v.f32")
    need_bytes = cfg.n_params * 4
    if (
        not p4_paths or not m4_paths or not v4_paths
        or not os.path.exists(arm_grads_path) or not os.path.exists(arm_params_path)
    ):
        return {"ok": False, "error": "missing step-4 optimizer state or step-5 arm dumps"}, False
    sizes = (
        sum(os.path.getsize(p) for p in p4_paths),
        sum(os.path.getsize(p) for p in m4_paths),
        sum(os.path.getsize(p) for p in v4_paths),
        os.path.getsize(arm_grads_path),
        os.path.getsize(arm_params_path),
    )
    if any(s != need_bytes for s in sizes):
        return {"ok": False, "error": f"size mismatch for AdamW self-consistency: {sizes} vs {need_bytes}"}, False
    if not (math.isfinite(arm_gnorm) and arm_gnorm > 0.0):
        return {"ok": False, "error": f"invalid arm_gnorm={arm_gnorm}"}, False

    b1, b2 = ADAMW_BETAS
    clip_coef = min(1.0, CLIP_MAX_NORM / (arm_gnorm + 1e-6))
    bc1 = 1.0 - (b1 ** step)
    bc2_sqrt = math.sqrt(1.0 - (b2 ** step))
    step_size = ADAMW_LR / bc1
    decay = 1.0 - ADAMW_LR * ADAMW_WD

    sq_diff = sq_exp = max_abs = sq_upd_exp = sq_upd_got = cross_upd = 0.0
    total = 0
    nonfinite = False
    p4_it = _stream_chunked_f32(p4_paths, block_floats)
    m4_it = _stream_chunked_f32(m4_paths, block_floats)
    v4_it = _stream_chunked_f32(v4_paths, block_floats)
    with open(arm_grads_path, "rb") as gf, open(arm_params_path, "rb") as pf:
        for p4, m4, v4 in zip(p4_it, m4_it, v4_it):
            take = int(p4.size)
            g5 = np.fromfile(gf, dtype="<f4", count=take).astype(np.float64)
            p5_got = np.fromfile(pf, dtype="<f4", count=take).astype(np.float64)
            if (
                m4.size != take or v4.size != take or g5.size != take or p5_got.size != take
                or not (
                    np.all(np.isfinite(p4)) and np.all(np.isfinite(m4)) and np.all(np.isfinite(v4))
                    and np.all(v4 >= 0.0) and np.all(np.isfinite(g5)) and np.all(np.isfinite(p5_got))
                )
            ):
                nonfinite = True
                break
            gc = g5 * clip_coef
            m5 = b1 * m4 + (1.0 - b1) * gc
            v5 = b2 * v4 + (1.0 - b2) * (gc * gc)
            p5_exp = p4 * decay - step_size * (m5 / (np.sqrt(v5) / bc2_sqrt + ADAMW_EPS))
            diff = p5_got - p5_exp
            upd_exp = p5_exp - p4
            upd_got = p5_got - p4
            max_abs = max(max_abs, float(np.max(np.abs(diff))))
            sq_diff += float(np.dot(diff, diff))
            sq_exp += float(np.dot(p5_exp, p5_exp))
            sq_upd_exp += float(np.dot(upd_exp, upd_exp))
            sq_upd_got += float(np.dot(upd_got, upd_got))
            cross_upd += float(np.dot(upd_exp, upd_got))
            total += take

    if nonfinite or total != cfg.n_params:
        return {"n_elems": total, "param_rel_l2": float("inf"), "update_rel_l2": float("inf"),
                "update_cosine": -1.0, "max_abs_diff": float("inf"), "ok": False}, False
    param_rel_l2 = math.sqrt(sq_diff) / max(math.sqrt(sq_exp), 1e-30)
    update_rel_l2 = math.sqrt(sq_diff) / max(math.sqrt(sq_upd_exp), 1e-30)
    upd_cos = _cosine(cross_upd, sq_upd_exp, sq_upd_got)
    ok = bool(
        param_rel_l2 <= MATCHED_S5_ADAMW_SELF_PARAM_RTOL
        and update_rel_l2 <= MATCHED_S5_ADAMW_SELF_UPDATE_RTOL
        and upd_cos >= MATCHED_S5_ADAMW_SELF_UPDATE_COSINE
        and sq_upd_exp > 0.0
    )
    return {
        "n_elems": total,
        "clip_coef": clip_coef,
        "max_abs_diff": max_abs,
        "param_rel_l2": param_rel_l2,
        "param_rtol": MATCHED_S5_ADAMW_SELF_PARAM_RTOL,
        "update_rel_l2": update_rel_l2,
        "update_rtol": MATCHED_S5_ADAMW_SELF_UPDATE_RTOL,
        "update_cosine": upd_cos,
        "min_update_cosine": MATCHED_S5_ADAMW_SELF_UPDATE_COSINE,
        "ok": ok,
    }, ok


def _check_fp64_gold_step1(
    cell_dir: str, cfg: CellConfig, grad_rtol: float, arm: str = "alien"
) -> Tuple[Dict[str, Any], bool]:
    """Verifies BF16 step-1 gradients against exact FP64 gold (arm error <= 1.05x compiled PyTorch error)."""
    gold_p = os.path.join(cell_dir, "gold_grads.f32")
    ref_p = os.path.join(cell_dir, "ref_grads.f32")
    arm_p = os.path.join(cell_dir, f"{arm}_grads.f32")
    missing = [os.path.basename(p) for p in (gold_p, ref_p, arm_p) if not os.path.exists(p)]
    if missing:
        return {"ok": False, "error": f"missing FP64 gold files: {missing}"}, False
    try:
        ref_vs_gold = _compare_large_f32_files(gold_p, ref_p)
        arm_vs_gold = _compare_large_f32_files(gold_p, arm_p)
    except ValueError as exc:
        return {"ok": False, "error": str(exc)}, False
    ref_l2 = ref_vs_gold["rel_l2_diff"]
    arm_l2 = arm_vs_gold["rel_l2_diff"]
    ratio = arm_l2 / max(ref_l2, 1e-12)
    ok = (
        arm_vs_gold["n_elems"] == cfg.n_params
        and ref_vs_gold["n_elems"] == cfg.n_params
        and arm_l2 <= grad_rtol
        and arm_vs_gold["cosine"] >= MIN_BF16_GRAD_COSINE
        and arm_l2 <= BF16_GOLD_REL_RATIO * max(ref_l2, 1e-12)
    )
    return {
        "ref_rel_l2_vs_fp64": ref_l2,
        "ref_cosine_vs_fp64": ref_vs_gold["cosine"],
        f"{arm}_rel_l2_vs_fp64": arm_l2,
        f"{arm}_cosine_vs_fp64": arm_vs_gold["cosine"],
        "error_ratio_vs_pytorch": ratio,
        "max_error_ratio": BF16_GOLD_REL_RATIO,
        "rtol": grad_rtol,
        "min_cosine": MIN_BF16_GRAD_COSINE,
        "gold_grads_sha256": _file_sha256(gold_p),
        "gold_loss_sha256": _file_sha256(os.path.join(cell_dir, "gold_loss.f32")),
        "ok": ok,
    }, ok


def _check_matched_step5(
    cell_dir: str,
    cfg: CellConfig,
    ref_loss5: float,
    ref_gnorm5: float,
    grad_rtol: float,
    arm: str = "alien",
) -> Tuple[Dict[str, Any], bool]:
    """Verifies full step-5 fwd/bwd/clip/t=5-AdamW from PyTorch's exact step-4 (params, m, v, step=4) state."""
    step4_p = _list_named_chunks(cell_dir, "ref_step4_params.f32")
    step4_m = _list_named_chunks(cell_dir, "ref_step4_m.f32")
    step4_v = _list_named_chunks(cell_dir, "ref_step4_v.f32")
    req = {
        "loss": os.path.join(cell_dir, f"{arm}_matched_step5_loss.f32"),
        "gnorm": os.path.join(cell_dir, f"{arm}_matched_step5_gnorm.f32"),
        "grads": os.path.join(cell_dir, f"{arm}_matched_step5_grads.f32"),
        "params": os.path.join(cell_dir, f"{arm}_matched_step5_params.f32"),
        "ref_grads": os.path.join(cell_dir, "ref_grads_step5.f32"),
        "ref_params": os.path.join(cell_dir, "ref_params.f32"),
        "gold_s5": os.path.join(cell_dir, "gold_step5_grads.f32"),
    }
    missing = [os.path.basename(p) for p in req.values() if not os.path.exists(p)]
    for stem, chunks in (("ref_step4_params.f32", step4_p), ("ref_step4_m.f32", step4_m), ("ref_step4_v.f32", step4_v)):
        if not chunks:
            missing.append(f"{stem}.000")
    if missing:
        return {"ok": False, "error": f"missing matched-state step-5 files: {missing}"}, False

    al5 = np.fromfile(req["loss"], dtype="<f4")
    ag5 = np.fromfile(req["gnorm"], dtype="<f4")
    if al5.size != 1 or ag5.size != 1:
        return {"ok": False, "error": f"bad matched-step5 scalar sizes: loss={al5.size}, gnorm={ag5.size}"}, False
    l_abs, l_rel, _ = _rel_err_vec(np.array([ref_loss5], dtype=np.float32), al5)
    g_abs, g_rel, _ = _rel_err_vec(np.array([ref_gnorm5], dtype=np.float32), ag5)
    loss_ok = bool(l_rel <= MATCHED_S5_LOSS_RTOL)
    gnorm_ok = bool(g_rel <= MATCHED_S5_GNORM_RTOL)
    gnorm_self, gnorm_self_ok = _check_grad_norm_self(req["grads"], float(ag5[0]), cfg.n_params)

    try:
        gstats = _compare_large_f32_files(req["ref_grads"], req["grads"])
        r_g = _compare_large_f32_files(req["gold_s5"], req["ref_grads"])
        a_g = _compare_large_f32_files(req["gold_s5"], req["grads"])
        pstats = _compare_large_f32_files(req["ref_params"], req["params"], init_paths=step4_p)
    except ValueError as exc:
        return {"ok": False, "error": str(exc)}, False

    direct_grads_ok = (
        gstats["n_elems"] == cfg.n_params
        and gstats["max_rel_diff"] <= grad_rtol
        and gstats["rel_l2_diff"] <= grad_rtol
        and gstats["cosine"] >= MIN_BF16_GRAD_COSINE
    )
    dom_ok = (
        a_g["n_elems"] == cfg.n_params
        and r_g["n_elems"] == cfg.n_params
        and a_g["rel_l2_diff"] <= BF16_GOLD_REL_RATIO * max(r_g["rel_l2_diff"], 1e-12)
        and a_g["max_abs_diff"] <= BF16_GOLD_REL_RATIO * max(r_g["max_abs_diff"], 1e-12)
        and gstats["rel_l2_diff"] <= 2.0 * grad_rtol
        and gstats["cosine"] >= 0.995
    )
    grads_gold = {
        "ref_rel_l2_vs_fp64": r_g["rel_l2_diff"],
        "ref_max_abs_vs_fp64": r_g["max_abs_diff"],
        f"{arm}_rel_l2_vs_fp64": a_g["rel_l2_diff"],
        f"{arm}_max_abs_vs_fp64": a_g["max_abs_diff"],
        "rel_l2_ratio_vs_pytorch": a_g["rel_l2_diff"] / max(r_g["rel_l2_diff"], 1e-12),
        "max_abs_ratio_vs_pytorch": a_g["max_abs_diff"] / max(r_g["max_abs_diff"], 1e-12),
        "gold_step5_grads_sha256": _file_sha256(req["gold_s5"]),
        "gold_step5_loss_sha256": _file_sha256(os.path.join(cell_dir, "gold_step5_loss.f32")),
        "ok": dom_ok,
    }
    grads_ok = bool(direct_grads_ok or dom_ok)

    if arm != "alien" and "alien_update_l2" in pstats:
        pstats[f"{arm}_update_l2"] = pstats.pop("alien_update_l2")
    params_ok = (
        pstats["n_elems"] == cfg.n_params
        and pstats["rel_l2_diff"] <= MATCHED_S5_WEIGHT_RTOL
        and pstats["cosine"] >= MATCHED_S5_WEIGHT_COSINE
        and pstats.get("update_rel_l2_diff", math.inf) <= MATCHED_S5_UPDATE_RTOL
        and pstats.get("update_cosine", -1.0) >= MATCHED_S5_UPDATE_COSINE
        and pstats.get("ref_update_l2", 0.0) > 0
        and pstats.get(f"{arm}_update_l2", 0.0) > 0
    )
    adamw_self, adamw_self_ok = _check_adamw_self_consistency(cell_dir, cfg, float(ag5[0]), req["grads"], req["params"])
    ok = bool(loss_ok and gnorm_ok and gnorm_self_ok and grads_ok and params_ok and adamw_self_ok)
    return {
        "ref_loss": ref_loss5,
        f"{arm}_loss": float(al5[0]),
        "loss_abs_diff": l_abs,
        "loss_rel_diff": l_rel,
        "loss_rtol": MATCHED_S5_LOSS_RTOL,
        "loss_ok": loss_ok,
        "ref_gnorm": ref_gnorm5,
        f"{arm}_gnorm": float(ag5[0]),
        "gnorm_abs_diff": g_abs,
        "gnorm_rel_diff": g_rel,
        "gnorm_rtol": MATCHED_S5_GNORM_RTOL,
        "gnorm_ok": gnorm_ok,
        "gnorm_self": gnorm_self,
        "grads": {**gstats, "rtol": grad_rtol, "min_cosine": MIN_BF16_GRAD_COSINE,
                  "fp64_gold": grads_gold, "ok": grads_ok},
        "params": {
            **pstats,
            "rtol": MATCHED_S5_WEIGHT_RTOL,
            "min_cosine": MATCHED_S5_WEIGHT_COSINE,
            "update_rtol": MATCHED_S5_UPDATE_RTOL,
            "min_update_cosine": MATCHED_S5_UPDATE_COSINE,
            "ok": params_ok,
        },
        "adamw_self": adamw_self,
        "ok": ok,
    }, ok


def _check_full_parity_tensors(
    cell_dir: str,
    cfg: CellConfig,
    is_f32: bool,
    grad_rtol: float,
    *,
    full: bool,
    ref_loss5: float,
    ref_gnorm5: float,
    arm_gnorm1: float,
    arm_gnorm5: float,
    arm: str = "alien",
) -> Tuple[Dict[str, Any], bool, bool]:
    """Compares full flat step-1/5 grads, step-5 params, grad-norm self-consistency, and BF16 gold + matched step 5."""
    fields: Dict[str, Any] = {}
    ok_grads = True
    ok_params = True
    min_grad_cos = MIN_PARITY_COSINE if is_f32 else MIN_BF16_GRAD_COSINE

    for step, suffix in ((1, "grads.f32"), (5, "grads_step5.f32")):
        r_grads_p = os.path.join(cell_dir, f"ref_{suffix}")
        a_grads_p = os.path.join(cell_dir, f"{arm}_{suffix}")
        if os.path.exists(r_grads_p) and os.path.exists(a_grads_p):
            gstats = _compare_large_f32_files(r_grads_p, a_grads_p)
            grad_ok = (
                gstats["n_elems"] == cfg.n_params
                and gstats["max_rel_diff"] <= grad_rtol
                and gstats["rel_l2_diff"] <= grad_rtol
                and gstats["cosine"] >= min_grad_cos
            )
            entry = {
                **gstats,
                "rtol": grad_rtol,
                "min_cosine": min_grad_cos,
                "ok": grad_ok,
            }
            if not is_f32 and step == 5:
                if cfg.cell in BF16_CLOSED_LOOP_STABLE_CELLS:
                    entry["gate_mode"] = "bf16_closed_loop_gated"
                    ok_grads = ok_grads and grad_ok
                else:
                    entry["gate_mode"] = "diagnostic_bf16_closed_loop"
            else:
                ok_grads = ok_grads and grad_ok
            fields[f"step{step}_grads"] = entry
            if step == 1 or is_f32:
                gn_self, gn_self_ok = _check_grad_norm_self(
                    a_grads_p, arm_gnorm1 if step == 1 else arm_gnorm5, cfg.n_params
                )
                fields[f"step{step}_gnorm_self"] = gn_self
                ok_grads = ok_grads and gn_self_ok

    r_params_p = os.path.join(cell_dir, "ref_params.f32")
    a_params_p = os.path.join(cell_dir, f"{arm}_params.f32")
    if os.path.exists(r_params_p) and os.path.exists(a_params_p):
        pstats = _compare_large_f32_files(r_params_p, a_params_p, init_paths=_list_param_chunks(cell_dir))
        if arm != "alien" and "alien_update_l2" in pstats:
            pstats[f"{arm}_update_l2"] = pstats.pop("alien_update_l2")
        weight_rtol = F32_WEIGHT_RTOL if is_f32 else BF16_WEIGHT_RTOL
        update_rtol = F32_UPDATE_RTOL if is_f32 else BF16_UPDATE_RTOL
        update_cosine = F32_UPDATE_COSINE if is_f32 else BF16_UPDATE_COSINE
        ok_params = (
            pstats["n_elems"] == cfg.n_params
            and pstats["rel_l2_diff"] <= weight_rtol
            and pstats["cosine"] >= MIN_PARITY_COSINE
            and pstats.get("update_rel_l2_diff", math.inf) <= update_rtol
            and pstats.get("update_cosine", -1.0) >= update_cosine
            and pstats.get("ref_update_l2", 0.0) > 0
            and pstats.get(f"{arm}_update_l2", 0.0) > 0
        )
        fields["step5_params"] = {
            **pstats,
            "rtol": weight_rtol,
            "min_cosine": MIN_PARITY_COSINE,
            "update_rtol": update_rtol,
            "min_update_cosine": update_cosine,
            "ok": ok_params,
        }

    if not is_f32 and full:
        gold_info, ok_gold = _check_fp64_gold_step1(cell_dir, cfg, grad_rtol, arm)
        m5_info, ok_m5 = _check_matched_step5(cell_dir, cfg, ref_loss5, ref_gnorm5, grad_rtol, arm)
        fields["fp64_gold_step1"] = gold_info
        fields["matched_step5"] = m5_info
        ok_grads = ok_grads and ok_gold and ok_m5

    return fields, ok_grads, ok_params


@contextlib.contextmanager
def _diag_numerics(gold: bool) -> Any:
    """Keeps RMSNorm and RoPE in the model dtype (FP64) for the gold reference instead of casting to FP32."""
    if not gold:
        yield
        return
    saved = globals()["rmsnorm_f32"], globals()["apply_neox_rope"]

    def rms(x: torch.Tensor, w: torch.Tensor, eps: float = NORM_EPS) -> torch.Tensor:
        """FP64 RMSNorm for the gold reference."""
        return x * torch.rsqrt(x.pow(2).mean(dim=-1, keepdim=True) + eps) * w

    def rope(x: torch.Tensor, cos: torch.Tensor, sin: torch.Tensor) -> torch.Tensor:
        """FP64 NeoX RoPE for the gold reference."""
        half = x.shape[-1] // 2
        x1, x2 = x[..., :half], x[..., half:]
        return torch.cat([x1 * cos - x2 * sin, x1 * sin + x2 * cos], dim=-1)

    globals()["rmsnorm_f32"], globals()["apply_neox_rope"] = rms, rope
    try:
        yield
    finally:
        globals()["rmsnorm_f32"], globals()["apply_neox_rope"] = saved


def _diag_reference_grads(
    cfg: CellConfig,
    cell_dir: str,
    device: torch.device,
    gold: bool,
    *,
    param_stem: str = "params.f32",
    step_1based: int = 1,
) -> Tuple[float, List[torch.Tensor]]:
    """Unclipped gradients from <param_stem>.NNN on batch step_1based: eager PyTorch with the cell's precision
    policy or an FP64 no-autocast gold reference with exact math attention. Returns (loss, host FP32 grads)."""
    model = CausalLM(cfg, use_native_gqa=True).to(device)
    if param_stem == "params.f32":
        load_params_from_chunks_inplace(cell_dir, model.ordered_params(), cfg.n_params, logical_vocab=cfg.V)
    else:
        with torch.no_grad():
            for p, arr in zip(model.ordered_params(), _np_chunk_reader(cell_dir, param_stem, cfg)):
                p.data.copy_(torch.from_numpy(arr.copy()), non_blocking=False)
    for name in ("cos", "sin"):
        tab = np.fromfile(os.path.join(cell_dir, f"{name}.f32"), dtype="<f4").reshape(1, 1, cfg.S, cfg.dh // 2)
        getattr(model, f"rope_{name}").copy_(torch.from_numpy(tab.copy()))
    if gold:
        model = model.double()
    model.use_ckpt = cfg.ckpt if gold else False
    xp, yp = _batch_paths(cell_dir, step_1based)
    x = torch.from_numpy(np.fromfile(xp, dtype="<i8").reshape(cfg.B, cfg.S).copy()).to(device)
    y = torch.from_numpy(np.fromfile(yp, dtype="<i8").reshape(cfg.B, cfg.S).copy()).to(device)
    bf16 = cfg.dtype == "bf16" and not gold
    is_cuda = device.type == "cuda"
    sdpa_c = sdpa_kernel(SDPBackend.FLASH_ATTENTION if bf16 else SDPBackend.MATH) if is_cuda else contextlib.nullcontext()
    amp = torch.amp.autocast(
        "cuda" if is_cuda else "cpu", dtype=torch.bfloat16, enabled=bf16, cache_enabled=False
    )
    with _diag_numerics(gold), sdpa_c, amp:
        logits = model(x)
        loss = F.cross_entropy(logits.reshape(-1, cfg.V).to(logits.dtype if gold else torch.float32),
                               y.view(-1), ignore_index=IGNORE_INDEX)
        loss.backward()
    grads = [g.detach().float().cpu() for g in model.logical_grad_views()]
    out = float(loss.item())
    del model, logits, loss
    gc.collect()
    if is_cuda:
        torch.cuda.empty_cache()
    return out, grads


def write_fp64_gold(data_root: str, cfg: CellConfig, device: torch.device) -> Dict[str, Any]:
    """Computes and writes deterministic FP64 no-autocast step-1 gold_loss.f32 and gold_grads.f32."""
    cell_dir = os.path.join(data_root, cfg.cell)
    if device.type == "cuda":
        _configure_strict_fp32(device)
    loss_val, grads = _diag_reference_grads(cfg, cell_dir, device, gold=True)
    save_f32_array(os.path.join(cell_dir, "gold_loss.f32"), [loss_val])
    save_flat_tensors_f32(os.path.join(cell_dir, "gold_grads.f32"), grads)
    gnorm = compute_global_l2_norm(grads)
    del grads
    gc.collect()
    print(f"WROTE_GOLD {cfg.cell}: loss={loss_val:.6f} gnorm={gnorm:.5f} n_params={cfg.n_params:,}", flush=True)
    return {"cell": cfg.cell, "gold_loss": loss_val, "gold_gnorm": gnorm, "n_params": cfg.n_params}


def write_fp64_gold_step5(data_root: str, cfg: CellConfig, device: torch.device) -> Dict[str, Any]:
    """Computes FP64 no-autocast gold gradients on PyTorch's exact step-4 weights and batch 5."""
    cell_dir = os.path.join(data_root, cfg.cell)
    if device.type == "cuda":
        _configure_strict_fp32(device)
    loss_val, grads = _diag_reference_grads(
        cfg, cell_dir, device, gold=True, param_stem="ref_step4_params.f32", step_1based=PARITY_STEPS
    )
    save_f32_array(os.path.join(cell_dir, "gold_step5_loss.f32"), [loss_val])
    save_flat_tensors_f32(os.path.join(cell_dir, "gold_step5_grads.f32"), grads)
    gnorm = compute_global_l2_norm(grads)
    del grads
    gc.collect()
    print(f"WROTE_GOLD_S5 {cfg.cell}: loss={loss_val:.6f} gnorm={gnorm:.5f}", flush=True)
    return {"cell": cfg.cell, "gold_step5_loss": loss_val, "gold_step5_gnorm": gnorm}


def _diag_flat_grads(path: str, cfg: CellConfig) -> List[torch.Tensor]:
    """Splits a flat FP32 gradient dump (ref_grads.f32 / alien_grads.f32) into logical tensors (memory-mapped)."""
    flat = np.memmap(path, dtype="<f4", mode="r", shape=(cfg.n_params,))
    out, off = [], 0
    for _, shape, _, _ in param_specs(cfg):
        n = int(np.prod(shape))
        out.append(torch.from_numpy(np.asarray(flat[off:off + n])))
        off += n
    return out


def _diag_pair(a: Sequence[torch.Tensor], b: Sequence[torch.Tensor], device: torch.device) -> Dict[str, Any]:
    """Global cosine / relative L2 of a against reference b plus the per-tensor 1 - cosine."""
    dot = sq_a = sq_b = sq_d = 0.0
    per: List[float] = []
    for ta, tb in zip(a, b):
        xa, xb = ta.to(device).double().flatten(), tb.to(device).double().flatten()
        d, na, nb, dd = float(xa @ xb), float(xa @ xa), float(xb @ xb), float(((xa - xb) ** 2).sum())
        per.append(1.0 - _cosine(d, nb, na))
        dot, sq_a, sq_b, sq_d = dot + d, sq_a + na, sq_b + nb, sq_d + dd
    return {"cosine": _cosine(dot, sq_b, sq_a), "rel_l2_diff": math.sqrt(sq_d) / max(math.sqrt(sq_b), 1e-30),
            "per_tensor_one_minus_cosine": per}


def run_step1_diag(data_root: str, cfg: CellConfig, device: torch.device) -> Dict[str, Any]:
    """Step-1 gradient diagnostic: Alien, JAX (when jax_grads.f32 exists), PyTorch compiled (ref_grads.f32) and
    PyTorch eager against each other and against an FP64 gold reference, globally and per tensor."""
    cell_dir = os.path.join(data_root, cfg.cell)
    _configure_strict_fp32(device)
    sets: Dict[str, List[torch.Tensor]] = {}
    losses: Dict[str, float] = {}
    for arm, path in (("pytorch_compiled", "ref_grads.f32"), ("alien", "alien_grads.f32")):
        if not os.path.exists(os.path.join(cell_dir, path)):
            raise FileNotFoundError(f"{path} missing in {cell_dir}: run both arms with full parity first")
        sets[arm] = _diag_flat_grads(os.path.join(cell_dir, path), cfg)
    if os.path.exists(os.path.join(cell_dir, "jax_grads.f32")):
        sets["jax"] = _diag_flat_grads(os.path.join(cell_dir, "jax_grads.f32"), cfg)
    losses["pytorch_eager"], sets["pytorch_eager"] = _diag_reference_grads(cfg, cell_dir, device, gold=False)
    losses["fp64_gold"], sets["fp64_gold"] = _diag_reference_grads(cfg, cell_dir, device, gold=True)
    pairs = [("alien", "pytorch_compiled"), ("pytorch_eager", "pytorch_compiled"),
             ("alien", "fp64_gold"), ("pytorch_compiled", "fp64_gold"), ("pytorch_eager", "fp64_gold")]
    if "jax" in sets:
        pairs += [("jax", "pytorch_compiled"), ("jax", "fp64_gold"), ("alien", "jax")]
    report = {"cell": cfg.cell, "losses": losses, "tensors": [n for n, _, _, _ in param_specs(cfg)],
              "pairs": {f"{a}~{b}": _diag_pair(sets[a], sets[b], device) for a, b in pairs}}
    for key, val in report["pairs"].items():
        print(f"STEP1 {cfg.cell} {key:<34} cos={val['cosine']:.8f} rel_l2={val['rel_l2_diff']:.4e}", flush=True)
    return report


def check_cell_parity(
    data_root: str,
    cfg: CellConfig,
    *,
    f32_loss_rtol: float = F32_LOSS_RTOL,
    bf16_loss_rtol: float = BF16_LOSS_RTOL,
    f32_gnorm_rtol: float = F32_GNORM_RTOL,
    bf16_gnorm_rtol: float = BF16_GNORM_RTOL,
    f32_pnorm_rtol: float = F32_PNORM_RTOL,
    bf16_pnorm_rtol: float = BF16_PNORM_RTOL,
    f32_grad_rtol: float = F32_GRAD_RTOL,
    bf16_grad_rtol: float = BF16_GRAD_RTOL,
    require_full: bool = False,
    arm: str = "alien",
) -> Dict[str, Any]:
    """Compares PyTorch ref_*.f32 against `arm` (alien or jax) <arm>_*.f32 dumps for a single cell."""
    cell_dir = os.path.join(data_root, cfg.cell)
    is_f32 = cfg.dtype == "f32"
    loss_rtol = f32_loss_rtol if is_f32 else bf16_loss_rtol
    gnorm_rtol = f32_gnorm_rtol if is_f32 else bf16_gnorm_rtol
    pnorm_rtol = f32_pnorm_rtol if is_f32 else bf16_pnorm_rtol
    grad_rtol = f32_grad_rtol if is_f32 else bf16_grad_rtol

    full = require_full or cfg.full_parity_default
    stems = ["losses", "gnorms", "pnorm", "tensor_gnorms", "tensor_pnorms"]
    if full:
        stems.extend(["grads", "grads_step5", "params"])
    req_files = [(f"ref_{stem}.f32", f"{arm}_{stem}.f32") for stem in stems]
    missing = [
        fn for pair in req_files for fn in pair if not os.path.exists(os.path.join(cell_dir, fn))
    ]
    if missing:
        return {"cell": cfg.cell, "dtype": cfg.dtype, "ok": False, "error": f"missing parity files: {missing}"}

    rl = np.fromfile(os.path.join(cell_dir, "ref_losses.f32"), dtype="<f4")
    al = np.fromfile(os.path.join(cell_dir, f"{arm}_losses.f32"), dtype="<f4")
    rg = np.fromfile(os.path.join(cell_dir, "ref_gnorms.f32"), dtype="<f4")
    ag = np.fromfile(os.path.join(cell_dir, f"{arm}_gnorms.f32"), dtype="<f4")
    rp = np.fromfile(os.path.join(cell_dir, "ref_pnorm.f32"), dtype="<f4")
    ap = np.fromfile(os.path.join(cell_dir, f"{arm}_pnorm.f32"), dtype="<f4")

    l_abs, l_rel, l_l2 = _rel_err_vec(rl, al)
    g_abs, g_rel, g_l2 = _rel_err_vec(rg, ag)
    p_abs, p_rel, p_l2 = _rel_err_vec(rp, ap)

    ok_loss = rl.size == PARITY_STEPS and l_rel <= loss_rtol
    step1_g_rel = (
        abs(float(ag[0]) - float(rg[0])) / max(abs(float(rg[0])), 1e-12)
        if (rg.size >= 1 and ag.size >= 1 and math.isfinite(float(rg[0])) and math.isfinite(float(ag[0])))
        else float("inf")
    )
    if is_f32:
        ok_gnorm = rg.size == PARITY_STEPS and g_rel <= gnorm_rtol
    else:
        ok_gnorm = bool(
            rg.size == PARITY_STEPS
            and ag.size == PARITY_STEPS
            and np.all(np.isfinite(ag))
            and np.all(ag > 0.0)
            and step1_g_rel <= BF16_STEP1_GNORM_RTOL
        )
    ok_pnorm = rp.size == 1 and p_rel <= pnorm_rtol

    tensor_names = [name for name, _, _, _ in param_specs(cfg)]
    expected_n_tensors = len(tensor_names)
    tg_stats = _per_tensor_norm_diff(
        np.fromfile(os.path.join(cell_dir, "ref_tensor_gnorms.f32"), dtype="<f4"),
        np.fromfile(os.path.join(cell_dir, f"{arm}_tensor_gnorms.f32"), dtype="<f4"),
        tensor_names,
        arm,
    )
    ok_tensor_gnorms = tg_stats["n_tensors"] == expected_n_tensors and tg_stats["max_rel_diff"] <= gnorm_rtol
    tp_stats = _per_tensor_norm_diff(
        np.fromfile(os.path.join(cell_dir, "ref_tensor_pnorms.f32"), dtype="<f4"),
        np.fromfile(os.path.join(cell_dir, f"{arm}_tensor_pnorms.f32"), dtype="<f4"),
        tensor_names,
        arm,
    )
    ok_tensor_pnorms = tp_stats["n_tensors"] == expected_n_tensors and tp_stats["max_rel_diff"] <= pnorm_rtol

    ref_l5 = float(rl[-1]) if rl.size else float("nan")
    ref_g5 = float(rg[-1]) if rg.size else float("nan")
    arm_g1 = float(ag[0]) if ag.size else float("nan")
    arm_g5 = float(ag[-1]) if ag.size else float("nan")
    tensor_fields, ok_grads, ok_params = _check_full_parity_tensors(
        cell_dir, cfg, is_f32, grad_rtol, full=full, ref_loss5=ref_l5, ref_gnorm5=ref_g5,
        arm_gnorm1=arm_g1, arm_gnorm5=arm_g5, arm=arm,
    )
    return {
        "parity_version": PARITY_THRESHOLDS_VERSION,
        "script_sha256": _script_sha256_map(),
        "thresholds": _current_parity_thresholds(cfg.dtype, cfg.cell),
        "cell": cfg.cell,
        "dtype": cfg.dtype,
        "steps": int(rl.size),
        "ref_losses": [float(v) for v in rl.tolist()],
        f"{arm}_losses": [float(v) for v in al.tolist()],
        "loss_max_abs_diff": l_abs,
        "loss_max_rel_diff": l_rel,
        "loss_rel_l2_diff": l_l2,
        "loss_rtol": loss_rtol,
        "loss_ok": ok_loss,
        "ref_gnorms": [float(v) for v in rg.tolist()],
        f"{arm}_gnorms": [float(v) for v in ag.tolist()],
        "gnorm_max_abs_diff": g_abs,
        "gnorm_max_rel_diff": g_rel,
        "gnorm_rel_l2_diff": g_l2,
        "gnorm_step1_rel_diff": step1_g_rel,
        "gnorm_rtol": gnorm_rtol if is_f32 else BF16_STEP1_GNORM_RTOL,
        "gnorm_ok": ok_gnorm,
        "ref_pnorm": float(rp[0]) if rp.size else float("nan"),
        f"{arm}_pnorm": float(ap[0]) if ap.size else float("nan"),
        "pnorm_abs_diff": p_abs,
        "pnorm_rel_diff": p_rel,
        "pnorm_rtol": pnorm_rtol,
        "pnorm_ok": ok_pnorm,
        "tensor_gnorms": {**tg_stats, "rtol": gnorm_rtol, "ok": ok_tensor_gnorms},
        "tensor_pnorms": {**tp_stats, "rtol": pnorm_rtol, "ok": ok_tensor_pnorms},
        **tensor_fields,
        "ok": bool(
            ok_loss and ok_gnorm and ok_pnorm and ok_grads and ok_params and ok_tensor_gnorms and ok_tensor_pnorms
        ),
        "arm": arm,
        "timing_digests": {
            name: _report_digest(_load_report(os.path.join(cell_dir, f"{name}_result.json")))
            for name in (arm, "pytorch")
        },
    }


# ---------------------------------------------------------------------------
# CPU Self-Test (Zero GPU Use)
# ---------------------------------------------------------------------------


MAX_FUNCTION_LOC = 150


def _selftest_ast_function_sizes() -> None:
    """Enforces that every function definition (including decorators) is <= MAX_FUNCTION_LOC lines and that every
    function and class has a docstring."""
    with open(__file__, "r", encoding="utf-8") as fh:
        tree = ast.parse(fh.read())
    violations: List[str] = []
    for node in ast.walk(tree):
        if isinstance(node, (ast.FunctionDef, ast.AsyncFunctionDef)):
            start_ln = min([node.lineno] + [d.lineno for d in node.decorator_list])
            end_ln = node.end_lineno or node.lineno
            size = end_ln - start_ln + 1
            if size > MAX_FUNCTION_LOC:
                violations.append(f"{node.name} (L{start_ln}-L{end_ln}: {size} LOC > {MAX_FUNCTION_LOC})")
        if isinstance(node, (ast.FunctionDef, ast.AsyncFunctionDef, ast.ClassDef)) and not ast.get_docstring(node):
            violations.append(f"{node.name} (L{node.lineno}: missing docstring)")
    assert not violations, f"Function size / docstring violations: {violations}"


def _selftest_retry_oom_fallback(cpu_dev: torch.device) -> None:
    """Verifies OOM during zero_inplace_in_graph retry prep cleans grads, never captures, and fails provenance."""
    cfg = CellConfig(
        cell="self-test-oom", dtype="f32", V=128, D=32, H=4, Hkv=4, L=1, FF=64,
        B=2, S=16, theta=10000.0, ckpt=False, full_parity_default=False,
    )

    class _FakeStream:
        """Minimal stand-in for torch.cuda.Stream in the OOM self-test."""
        def __init__(self, device: Any = None) -> None:
            """Remembers the device and starts unsynchronized."""
            self.device = device
            self.waited = False

        def wait_stream(self, other: Any) -> None:
            """Records that the stream was synchronized."""
            self.waited = True

    def _forbidden_capture(*_a: Any, **_kw: Any) -> Any:
        """Fails if a CUDA graph capture is attempted in the OOM self-test."""
        raise AssertionError("CUDAGraph must not be instantiated when retry prep OOMs")

    with tempfile.TemporaryDirectory(prefix="pt_train_oom_selftest_") as oom_tmp:
        ctx = _init_cell_context(
            oom_tmp, cfg, cpu_dev, seed=DEFAULT_SEED, f32_sdpa="auto",
            pad_vocab=False, dump_full_parity=False, auto_prep=True, parity_steps=5,
        )
        p0_init = ctx.params[0].detach().clone()

        # Case A: OOM mid-way through p.grad = torch.zeros_like(p) in zero_inplace_in_graph prep.
        orig_zeros_like = torch.zeros_like
        orig_cuda_graph = torch.cuda.CUDAGraph
        calls = 0

        def _oom_on_third(t: torch.Tensor, *a: Any, **kw: Any) -> torch.Tensor:
            """zeros_like replacement that raises OutOfMemoryError on the third call."""
            nonlocal calls
            calls += 1
            if calls == 3:
                raise torch.OutOfMemoryError("mock zeros_like OOM")
            return orig_zeros_like(t, *a, **kw)

        torch.zeros_like = _oom_on_third  # type: ignore[assignment]
        torch.cuda.CUDAGraph = _forbidden_capture  # type: ignore[assignment]
        try:
            g, reason, ca, cr = _try_capture_cuda_graph(ctx, "zero_inplace_in_graph")
        finally:
            torch.zeros_like = orig_zeros_like
            torch.cuda.CUDAGraph = orig_cuda_graph
        assert (g, reason, ca, cr) == (None, "cuda_graph_capture_oom", 0, 0)
        assert all(p.grad is None for p in ctx.params), "Partial p.grad leaked after retry prep OOM"

        # Case B: OOM inside ws2 side-stream warmup + failing sync in cleanup must not mask OOM.
        orig_stream_cls = torch.cuda.Stream
        orig_cur_stream = torch.cuda.current_stream
        orig_stream_ctx = torch.cuda.stream
        orig_sync = globals()["_sync"]
        orig_step_body = ctx.step_body
        cur_s = _FakeStream()

        def _oom_step_body(_fn: Any, zero_mode: str = "") -> None:
            """step_body replacement that perturbs a weight and then raises OutOfMemoryError."""
            _ = zero_mode
            with torch.no_grad():
                ctx.params[0].add_(1.0)
            raise torch.OutOfMemoryError("mock ws2 warmup OOM")

        def _failing_sync(_dev: Any) -> None:
            """_sync replacement that always raises."""
            raise RuntimeError("mock stream sync error")

        torch.cuda.Stream = _FakeStream  # type: ignore[assignment]
        torch.cuda.current_stream = lambda _dev=None: cur_s  # type: ignore[assignment]
        torch.cuda.stream = lambda _s: contextlib.nullcontext()  # type: ignore[assignment]
        torch.cuda.CUDAGraph = _forbidden_capture  # type: ignore[assignment]
        globals()["_sync"] = _failing_sync
        ctx.step_body = _oom_step_body  # type: ignore[assignment]
        try:
            g2, reason2, ca2, cr2 = _try_capture_cuda_graph(ctx, "zero_inplace_in_graph")
        finally:
            torch.cuda.Stream = orig_stream_cls
            torch.cuda.current_stream = orig_cur_stream
            torch.cuda.stream = orig_stream_ctx
            torch.cuda.CUDAGraph = orig_cuda_graph
            globals()["_sync"] = orig_sync
            ctx.step_body = orig_step_body  # type: ignore[assignment]
        assert (g2, reason2, ca2, cr2) == (None, "cuda_graph_capture_oom", 0, 0)
        assert cur_s.waited, "Expected best-effort current_stream.wait_stream(ws2) during cleanup"
        assert all(p.grad is None for p in ctx.params), "p.grad leaked after ws2 warmup OOM"
        assert torch.equal(ctx.params[0].detach(), p0_init), "Pristine params not restored after ws2 OOM"

    # Case C: Non-graph OOM fallback provenance is rejected by _provenance_ok (never published as valid).
    gpt_bf16 = CELLS["gpt-bf16"]
    fallback_mock = {
        "impl": "pytorch", "cell": gpt_bf16.cell, "dtype": gpt_bf16.dtype, "V": gpt_bf16.V, "V_padded": 50304,
        "D": gpt_bf16.D, "H": gpt_bf16.H, "Hkv": gpt_bf16.Hkv, "L": gpt_bf16.L, "FF": gpt_bf16.FF,
        "B": gpt_bf16.B, "S": gpt_bf16.S, "ckpt": gpt_bf16.ckpt, "n_params": gpt_bf16.n_params,
        "trials_ms": [20.0] * DEFAULT_TRIALS, "warmup_replays": DEFAULT_WARMUP_REPLAYS,
        "steps_per_trial": DEFAULT_STEPS_PER_TRIAL, "parity_batch_count": PARITY_STEPS, "timed_batch": 1,
        "full_parity_dumped": True, "gpu_name": "NVIDIA A100-40GB", "compile_mode": "default",
        "compile_fullgraph": True, "adamw_fused": True, "adamw_capturable": True, "allow_tf32": False,
        "step5_grad_capture_mode": "compiled_preclip", "graph_replay_verified": True,
        "sdpa_backend": "FLASH_ATTENTION", "cuda_graph_captured": False,
        "cuda_graph_fallback_reason": "cuda_graph_capture_oom",
    }
    assert not _provenance_ok(gpt_bf16, "pytorch", fallback_mock)


def _selftest_prep_and_batches(tmpdir: str, cfg: CellConfig) -> Tuple[str, List[Tuple[np.ndarray, np.ndarray]]]:
    """Verifies chunked prep, batch-only backfill preserving weights, and 5 distinct/disjoint batches."""
    cdir = prep_cell_dir(tmpdir, cfg, seed=DEFAULT_SEED, force=True, chunk_floats=16384)
    assert len(_list_param_chunks(cdir)) >= 3, "Expected multi-chunk split in self-test"
    assert _all_parity_batches_exist(cdir, PARITY_STEPS), "Expected all 5 parity batch files"

    p0_path = _chunk_path(cdir, 0)
    p0_bytes = open(p0_path, "rb").read()
    p0_mtime_ns = os.stat(p0_path).st_mtime_ns
    for step in range(2, PARITY_STEPS + 1):
        xp, yp = _batch_paths(cdir, step)
        os.remove(xp)
        os.remove(yp)
    assert not _all_parity_batches_exist(cdir, PARITY_STEPS)
    prep_cell_dir(tmpdir, cfg, seed=DEFAULT_SEED, force=False, chunk_floats=16384)
    assert _all_parity_batches_exist(cdir, PARITY_STEPS)
    assert os.stat(p0_path).st_mtime_ns == p0_mtime_ns and open(p0_path, "rb").read() == p0_bytes

    batch_pairs: List[Tuple[np.ndarray, np.ndarray]] = []
    token_sets: List[set] = []
    for step in range(1, PARITY_STEPS + 1):
        xp, yp = _batch_paths(cdir, step)
        bx = np.fromfile(xp, dtype="<i8")
        by = np.fromfile(yp, dtype="<i8")
        if step == 1:
            idx0 = np.arange(cfg.B * cfg.S, dtype=np.int64)
            assert np.array_equal(bx, (idx0 * 1000003 + 12345) % cfg.V)
            assert np.array_equal(by, ((idx0 + 1) * 1000003 + 12345) % cfg.V)
        batch_pairs.append((bx, by))
        token_sets.append(set(bx.tolist()) | set(by.tolist()))
    for i in range(PARITY_STEPS):
        for j in range(i + 1, PARITY_STEPS):
            assert not np.array_equal(batch_pairs[i][0], batch_pairs[j][0])
            if PARITY_STEPS * (cfg.B * cfg.S + 1) <= cfg.V:
                assert token_sets[i].isdisjoint(token_sets[j]), f"Batches {i + 1} and {j + 1} overlapped on {cfg.cell}"
    return cdir, batch_pairs


def _selftest_bf16_negative_gates(tmpdir: str, cdir: str, cfg: CellConfig, res: Dict[str, Any]) -> None:
    """Verifies BF16 fail-closed negative gates: FP64-gold, AdamW wd=0, gnorm self-consistency, bad scalar size."""
    g1_p = os.path.join(cdir, "alien_grads.f32")
    gold_p = os.path.join(cdir, "gold_grads.f32")
    m5_p_path = os.path.join(cdir, "alien_matched_step5_params.f32")
    m5_g_path = os.path.join(cdir, "alien_matched_step5_grads.f32")
    m5_gn_path = os.path.join(cdir, "alien_matched_step5_gnorm.f32")
    m5_l_path = os.path.join(cdir, "alien_matched_step5_loss.f32")
    orig_g1 = open(g1_p, "rb").read()
    orig_m5_p = open(m5_p_path, "rb").read()
    orig_m5_gn = open(m5_gn_path, "rb").read()
    orig_m5_l = open(m5_l_path, "rb").read()
    try:
        # 1. Negative FP64-gold dominance test: push alien_grads further from gold_grads (> 1.05x PyTorch).
        g1 = np.frombuffer(orig_g1, dtype="<f4").copy()
        gold = np.fromfile(gold_p, dtype="<f4")
        g1_bad = (gold.astype(np.float64) + 3.0 * (g1.astype(np.float64) - gold.astype(np.float64))).astype("<f4")
        g1_bad.tofile(g1_p)
        chk_g = check_cell_parity(tmpdir, cfg)
        assert not chk_g["ok"] and not chk_g["fp64_gold_step1"]["ok"], "Expected degraded FP64-gold arm to fail"
        open(g1_p, "wb").write(orig_g1)

        # 2. Negative FP64 AdamW self-consistency test: drop weight decay (wd = 0) on step 5.
        p4 = np.concatenate([np.fromfile(p, dtype="<f4") for p in _list_named_chunks(cdir, "ref_step4_params.f32")])
        m4 = np.concatenate([np.fromfile(p, dtype="<f4") for p in _list_named_chunks(cdir, "ref_step4_m.f32")])
        v4 = np.concatenate([np.fromfile(p, dtype="<f4") for p in _list_named_chunks(cdir, "ref_step4_v.f32")])
        g5 = np.fromfile(m5_g_path, dtype="<f4").astype(np.float64)
        gn5 = float(res["gnorms"][-1])
        b1, b2 = ADAMW_BETAS
        gc5 = g5 * min(1.0, CLIP_MAX_NORM / (gn5 + 1e-6))
        m5 = b1 * m4.astype(np.float64) + (1.0 - b1) * gc5
        v5 = b2 * v4.astype(np.float64) + (1.0 - b2) * (gc5 * gc5)
        p5_nowd = p4.astype(np.float64) - (ADAMW_LR / (1.0 - b1 ** PARITY_STEPS)) * (
            m5 / (np.sqrt(v5) / math.sqrt(1.0 - b2 ** PARITY_STEPS) + ADAMW_EPS)
        )
        p5_nowd.astype("<f4").tofile(m5_p_path)
        chk_wd = check_cell_parity(tmpdir, cfg)
        assert not chk_wd["ok"] and not chk_wd["matched_step5"]["adamw_self"]["ok"], "Dropped wd=0 must fail adamw_self"
        open(m5_p_path, "wb").write(orig_m5_p)

        # 3. Negative grad-norm self-consistency test: +0.5% gnorm error (inside 5% ref_gnorm, outside 1e-4 self).
        save_f32_array(m5_gn_path, [gn5 * 1.005])
        chk_gn = check_cell_parity(tmpdir, cfg)
        assert not chk_gn["ok"] and not chk_gn["matched_step5"]["gnorm_self"]["ok"], "Bad gnorm must fail gnorm_self"
        open(m5_gn_path, "wb").write(orig_m5_gn)

        # 4. Fail-closed wrong-size scalar loss dump (must return ok=False cleanly, never raise).
        save_f32_array(m5_l_path, [float(res["losses"][-1]), 0.0])
        chk_sz = check_cell_parity(tmpdir, cfg)
        assert not chk_sz["ok"] and not chk_sz["matched_step5"]["ok"], "Wrong-size loss dump must fail closed"
    finally:
        open(g1_p, "wb").write(orig_g1)
        open(m5_p_path, "wb").write(orig_m5_p)
        open(m5_gn_path, "wb").write(orig_m5_gn)
        open(m5_l_path, "wb").write(orig_m5_l)


def _selftest_verify_fresh_reference(
    tmpdir: str,
    cdir: str,
    cfg: CellConfig,
    res: Dict[str, Any],
    batch_pairs: Sequence[Tuple[np.ndarray, np.ndarray]],
    cpu_dev: torch.device,
) -> None:
    """Verifies run_cell matches a zero-warmup fresh 5-batch reference bit-for-bit and passes --check."""
    fresh_m = CausalLM(cfg, use_native_gqa=(cfg.H != cfg.Hkv)).to(cpu_dev)
    fresh_p = fresh_m.ordered_params()
    load_params_from_chunks_inplace(cdir, fresh_p, cfg.n_params)
    fresh_opt = torch.optim.AdamW(fresh_p, lr=ADAMW_LR, betas=ADAMW_BETAS, eps=ADAMW_EPS, weight_decay=ADAMW_WD)
    fresh_losses: List[float] = []
    fresh_gnorms: List[float] = []
    fresh_g1: Optional[np.ndarray] = None
    fresh_g5: Optional[np.ndarray] = None
    fresh_g5_on_b1: Optional[np.ndarray] = None
    fresh_step4: Optional[Tuple[np.ndarray, np.ndarray, np.ndarray]] = None

    for step_i in range(5):
        xp, yp = _batch_paths(cdir, step_i + 1)
        x_t = torch.from_numpy(np.fromfile(xp, dtype="<i8").reshape(cfg.B, cfg.S).copy())
        y_t = torch.from_numpy(np.fromfile(yp, dtype="<i8").reshape(cfg.B, cfg.S).copy())
        ac = (
            torch.amp.autocast(device_type="cpu", dtype=torch.bfloat16, enabled=True, cache_enabled=False)
            if cfg.dtype == "bf16"
            else contextlib.nullcontext()
        )
        if step_i == 4:
            fresh_step4 = (
                np.concatenate([p.detach().float().numpy().ravel() for p in fresh_p]),
                np.concatenate([fresh_opt.state[p]["exp_avg"].detach().float().numpy().ravel() for p in fresh_p]),
                np.concatenate([fresh_opt.state[p]["exp_avg_sq"].detach().float().numpy().ravel() for p in fresh_p]),
            )
            x1_t = torch.from_numpy(batch_pairs[0][0].reshape(cfg.B, cfg.S).copy())
            y1_t = torch.from_numpy(batch_pairs[0][1].reshape(cfg.B, cfg.S).copy())
            fresh_opt.zero_grad(set_to_none=False)
            with ac:
                lg1 = fresh_m(x1_t)
                ls1 = F.cross_entropy(lg1.view(-1, cfg.V).float(), y1_t.view(-1), ignore_index=IGNORE_INDEX)
            ls1.backward()
            fresh_g5_on_b1 = np.concatenate([p.grad.detach().float().numpy().ravel() for p in fresh_p])
        fresh_opt.zero_grad(set_to_none=False)
        with ac:
            lg = fresh_m(x_t)
            ls = F.cross_entropy(lg.view(-1, cfg.V).float(), y_t.view(-1), ignore_index=IGNORE_INDEX)
        ls.backward()
        if step_i == 0:
            fresh_g1 = np.concatenate([p.grad.detach().float().numpy().ravel() for p in fresh_p])
        if step_i == 4:
            fresh_g5 = np.concatenate([p.grad.detach().float().numpy().ravel() for p in fresh_p])
        gn = torch.nn.utils.clip_grad_norm_(
            fresh_p, max_norm=CLIP_MAX_NORM, norm_type=2.0, error_if_nonfinite=False, foreach=True
        )
        fresh_opt.step()
        fresh_losses.append(float(ls.item()))
        fresh_gnorms.append(float(gn.item()))

    fresh_pnorm = compute_global_l2_norm(fresh_p)
    assert max(abs(a - b) for a, b in zip(res["losses"], fresh_losses)) == 0.0
    assert max(abs(a - b) for a, b in zip(res["gnorms"], fresh_gnorms)) == 0.0
    assert abs(res["pnorm"] - fresh_pnorm) == 0.0
    got_g1 = np.fromfile(os.path.join(cdir, "ref_grads.f32"), dtype="<f4")
    got_g5 = np.fromfile(os.path.join(cdir, "ref_grads_step5.f32"), dtype="<f4")
    assert fresh_g1 is not None and float(np.max(np.abs(got_g1 - fresh_g1))) == 0.0
    assert fresh_g5 is not None and float(np.max(np.abs(got_g5 - fresh_g5))) == 0.0
    assert fresh_g5_on_b1 is not None and float(np.max(np.abs(got_g5 - fresh_g5_on_b1))) > 1e-3

    for suf in ("losses", "gnorms", "pnorm", "tensor_gnorms", "tensor_pnorms", "grads", "grads_step5", "params"):
        with open(os.path.join(cdir, f"ref_{suf}.f32"), "rb") as sf, open(os.path.join(cdir, f"alien_{suf}.f32"), "wb") as df:
            df.write(sf.read())
    if cfg.dtype == "bf16":
        assert fresh_step4 is not None
        for stem, ref_arr in zip(PT_STEP4_CHUNK_STEMS, fresh_step4):
            chunks = _list_named_chunks(cdir, stem)
            assert chunks, f"Expected {stem} chunks"
            got_arr = np.concatenate([np.fromfile(p, dtype="<f4") for p in chunks])
            assert float(np.max(np.abs(got_arr - ref_arr))) == 0.0, f"{stem} mismatch vs fresh CPU reference"
        assert not check_cell_parity(tmpdir, cfg)["ok"], "Expected BF16 check to fail closed without gold & matched_step5"
        write_fp64_gold(tmpdir, cfg, cpu_dev)
        write_fp64_gold_step5(tmpdir, cfg, cpu_dev)
        save_f32_array(os.path.join(cdir, "alien_matched_step5_loss.f32"), [res["losses"][-1]])
        save_f32_array(os.path.join(cdir, "alien_matched_step5_gnorm.f32"), [res["gnorms"][-1]])
        for src_n, dst_n in (("ref_grads_step5.f32", "alien_matched_step5_grads.f32"),
                             ("ref_params.f32", "alien_matched_step5_params.f32")):
            with open(os.path.join(cdir, src_n), "rb") as sf, open(os.path.join(cdir, dst_n), "wb") as df:
                df.write(sf.read())
    chk = check_cell_parity(tmpdir, cfg)
    assert chk["ok"], f"Self-parity check failed on {cfg.cell}: {chk}"
    assert chk["step1_gnorm_self"]["ok"] and chk["tensor_gnorms"]["n_tensors"] == cfg.L * 6 + 3
    assert chk["step5_grads"]["ok"] and chk["step5_grads"]["max_abs_diff"] == 0.0
    if cfg.dtype == "bf16":
        assert chk["fp64_gold_step1"]["ok"] and chk["matched_step5"]["ok"] and chk["matched_step5"]["adamw_self"]["ok"]
        _selftest_bf16_negative_gates(tmpdir, cdir, cfg, res)


def _selftest_pad_vocab(tmpdir: str, cpu_dev: torch.device) -> None:
    """Verifies --pad-vocab (V=130 -> 192, fullgraph compile) matches unpadded losses/grads/params."""
    tiny_unaligned = CellConfig(
        cell="self-test-padv", dtype="f32", V=130, D=64, H=4, Hkv=4, L=1, FF=128,
        B=2, S=16, theta=10000.0, ckpt=False, full_parity_default=True,
        note="CPU self-test for --pad-vocab exact parity.",
    )
    cdir_u = prep_cell_dir(tmpdir, tiny_unaligned, seed=DEFAULT_SEED, force=True, chunk_floats=16384)
    res_unpad = run_cell(
        tmpdir, tiny_unaligned, cpu_dev, compile_mode="none", use_cuda_graph=False,
        pad_vocab=False, dump_full_parity=True, auto_prep=False,
        parity_steps=5, warmup_replays=1, trials=1, steps_per_trial=1,
    )
    assert res_unpad["V"] == 130 and res_unpad["V_padded"] == 130 and res_unpad["pad_vocab"] is False
    unpad_grads = np.fromfile(os.path.join(cdir_u, "ref_grads.f32"), dtype="<f4").copy()
    unpad_params = np.fromfile(os.path.join(cdir_u, "ref_params.f32"), dtype="<f4").copy()

    res_pad = run_cell(
        tmpdir, tiny_unaligned, cpu_dev, compile_mode="default", use_cuda_graph=False,
        pad_vocab=True, dump_full_parity=True, auto_prep=False,
        parity_steps=5, warmup_replays=1, trials=1, steps_per_trial=1,
    )
    assert res_pad["V"] == 130 and res_pad["V_padded"] == 192 and res_pad["pad_vocab"] is True
    assert res_pad["n_params"] == tiny_unaligned.n_params
    assert res_pad["n_params_allocated"] == tiny_unaligned.n_params + (192 - 130) * 64
    assert _max_rel_list_diff(res_pad["losses"], res_unpad["losses"]) < 1e-5
    assert _max_rel_list_diff(res_pad["gnorms"], res_unpad["gnorms"]) < 1e-5
    assert abs(res_pad["pnorm"] - res_unpad["pnorm"]) / max(res_unpad["pnorm"], 1e-12) < 1e-5
    pad_grads = np.fromfile(os.path.join(cdir_u, "ref_grads.f32"), dtype="<f4")
    pad_params = np.fromfile(os.path.join(cdir_u, "ref_params.f32"), dtype="<f4")
    assert pad_grads.size == unpad_grads.size and float(np.max(np.abs(pad_grads - unpad_grads))) < 1e-5
    assert pad_params.size == unpad_params.size and float(np.max(np.abs(pad_params - unpad_params))) < 1e-5


def _selftest_public_cell_specs() -> None:
    """Validates all 8 public cell specs, parameter counts, and pairwise disjoint 5-batch token sets."""
    for cid in CELL_ORDER:
        c = CELLS[cid]
        assert c.D % c.H == 0 and c.H % c.Hkv == 0 and (c.dh % 2 == 0)
        assert c.S == 512
        assert PARITY_STEPS * (c.B * c.S + 1) <= c.V, f"Expected 5*(M+1)<=V for {cid}"
        spec_total = sum(math.prod(sh) for _, sh, _, _ in param_specs(c))
        assert spec_total == c.n_params, f"Param spec mismatch on {cid}: {spec_total} vs {c.n_params}"
        seen: set = set()
        for step in range(1, PARITY_STEPS + 1):
            bx, by = make_synthetic_batch(c, step_1based=step)
            cur = set(bx.tolist()) | set(by.tolist())
            assert seen.isdisjoint(cur), f"Non-disjoint parity batch {step} on {cid}"
            seen |= cur


def _selftest_audit_and_collector(cpu_dev: torch.device) -> None:
    """Validates per-step rel error, NaN cosine, nonfinite init, stale unlink, and collector gates."""
    _, r_per_step, _ = _rel_err_vec(np.array([100.0, 1.0], dtype=np.float32), np.array([100.0, 1.1], dtype=np.float32))
    assert abs(r_per_step - 0.1) < 1e-6, f"Expected per-step rel error 0.1, got {r_per_step}"
    assert _cosine(float("nan"), 1.0, 1.0) == -1.0
    assert _cosine(1.0, float("nan"), 1.0) == -1.0
    assert _cosine(1.0, 1.0, float("inf")) == -1.0

    with tempfile.TemporaryDirectory(prefix="pt_train_audit_selftest_") as atmp:
        rf_p = os.path.join(atmp, "r.f32")
        gf_p = os.path.join(atmp, "g.f32")
        in_p = os.path.join(atmp, "init.f32")
        np.array([1.0, 2.0], dtype="<f4").tofile(rf_p)
        np.array([1.0, 2.0], dtype="<f4").tofile(gf_p)
        np.array([1.0, float("nan")], dtype="<f4").tofile(in_p)
        nf_res = _compare_large_f32_files(rf_p, gf_p, init_paths=[in_p])
        assert nf_res["cosine"] == -1.0 and not math.isfinite(nf_res["max_abs_diff"])

        tiny_nofull = CellConfig(
            cell="self-test-stale", dtype="f32", V=128, D=64, H=4, Hkv=4, L=1, FF=128,
            B=2, S=16, theta=10000.0, ckpt=False, full_parity_default=False,
        )
        cdir_s = prep_cell_dir(atmp, tiny_nofull, seed=DEFAULT_SEED, force=True, chunk_floats=16384)
        stale_g = os.path.join(cdir_s, "ref_grads.f32")
        stale_gold = os.path.join(cdir_s, "gold_grads.f32")
        np.zeros(4, dtype="<f4").tofile(stale_g)
        np.zeros(4, dtype="<f4").tofile(stale_gold)
        run_cell(
            atmp, tiny_nofull, cpu_dev, compile_mode="none", use_cuda_graph=False,
            dump_full_parity=False, auto_prep=False, parity_steps=5,
            warmup_replays=1, trials=1, steps_per_trial=1,
        )
        assert not os.path.exists(stale_g), "Stale ref_grads.f32 was not unlinked before run_cell"
        assert not os.path.exists(stale_gold), "Stale gold_grads.f32 was not unlinked before run_cell"

        gpt_bf16 = CELLS["gpt-bf16"]
        base_ok = {
            "cell": gpt_bf16.cell, "dtype": gpt_bf16.dtype, "V": gpt_bf16.V, "V_padded": 50304,
            "D": gpt_bf16.D, "H": gpt_bf16.H, "Hkv": gpt_bf16.Hkv, "L": gpt_bf16.L, "FF": gpt_bf16.FF,
            "B": gpt_bf16.B, "S": gpt_bf16.S, "ckpt": gpt_bf16.ckpt, "n_params": gpt_bf16.n_params,
            "trials_ms": [10.0] * DEFAULT_TRIALS, "warmup_replays": DEFAULT_WARMUP_REPLAYS,
            "steps_per_trial": DEFAULT_STEPS_PER_TRIAL, "cuda_graph_captured": True,
            "parity_batch_count": PARITY_STEPS, "timed_batch": 1, "full_parity_dumped": True,
            "gpu_name": "NVIDIA A100-40GB",
            "losses": [10.0, 9.5, 9.0, 8.5, 8.0], "gnorms": [1.0, 1.0, 1.0, 1.0, 1.0], "pnorm": 100.0,
        }
        pt_mock = {
            **base_ok, "impl": "pytorch", "compile_mode": "default", "compile_fullgraph": True,
            "adamw_fused": True, "adamw_capturable": True, "allow_tf32": False,
            "step5_grad_capture_mode": "compiled_preclip", "graph_replay_verified": True,
            "sdpa_backend": "FLASH_ATTENTION", "gqa_mode": "mha", "grad_zero_mode": "set_to_none_before_capture",
            "torch_version": "2.17.0", "cuda_version": "12.8",
        }
        aln_mock = {
            **base_ok, "impl": "alien", "xent": "fused", "adamw": "span-fused", "attention": "flash",
            "matched_bf16_grad": True, "round_attn_grad": False, "round_weight_grad": False, "flash_bwd": "fused",
        }
        assert _provenance_ok(gpt_bf16, "pytorch", pt_mock)
        assert _provenance_ok(gpt_bf16, "alien", aln_mock)
        assert _provenance_ok(gpt_bf16, "alien", {**aln_mock, "gpu_name": "NVIDIA A100-PCIE-40GB"})
        assert _provenance_ok(gpt_bf16, "pytorch", {**pt_mock, "gpu_name": "NVIDIA A100-SXM4-40GB"})
        assert _provenance_ok(gpt_bf16, "pytorch", {**pt_mock, "gpu_name": "NVIDIA A100-SXM4-80GB"})
        assert _a100_label("Board X", (8, 0), 80 << 30) == "NVIDIA A100-80GB"
        assert _a100_label("Board X", (9, 0), 80 << 30) == "other CUDA device"
        assert _a100_label("Board X", (8, 0), 24 << 30) == "other CUDA device"
        assert _a100_label("Board X", (8, 0), 80 << 30, 56) == "other CUDA device"
        gpt_f32 = CELLS["gpt-f32"]
        f32_mock = {**aln_mock, "cell": gpt_f32.cell, "dtype": "f32", "attention": "bmm-stripe-strict-f32",
                    "flash_bwd": "none"}
        stripe128 = {**f32_mock, "attn_stripe": 128}
        stripe64 = {**f32_mock, "attn_stripe": 64}
        assert _provenance_ok(gpt_f32, "alien", stripe128)
        assert _provenance_ok(gpt_f32, "alien", stripe64)
        ieee_mock = {**f32_mock, "attention": "flash-strict-f32", "attn_stripe": 0, "flash_bwd": "ieee"}
        assert _provenance_ok(gpt_f32, "alien", ieee_mock)
        assert not _provenance_ok(gpt_f32, "alien", {**ieee_mock, "attn_stripe": 128})
        assert not _provenance_ok(gpt_f32, "alien", {**ieee_mock, "flash_bwd": "legacy"})
        assert not _provenance_ok(gpt_bf16, "alien", {**aln_mock, "flash_bwd": "ieee"})
        assert _process_config("alien", {**aln_mock, "flash_bwd": "fused"}) != _process_config(
            "alien", {**aln_mock, "flash_bwd": "legacy"})
        assert _process_config("alien", stripe128) != _process_config("alien", stripe64)
        for width in (-1, 0, True, 63, 1024, "128"):
            assert not _provenance_ok(gpt_f32, "alien", {**f32_mock, "attn_stripe": width})
        assert not _provenance_ok(gpt_f32, "alien", {**stripe128, "attention": "flash-tf32x3-ablation"})
        assert not _provenance_ok(gpt_f32, "alien", {**stripe128, "attention": "bmm-strict-f32"})
        assert not _provenance_ok(gpt_bf16, "alien", {**aln_mock, "attn_stripe": 128})
        for arm, mock in (("pytorch", pt_mock), ("alien", aln_mock)):
            for bad_upd in (
                {"parity_batch_count": 1}, {"timed_batch": 5}, {"full_parity_dumped": False},
                {"gpu_name": "NVIDIA A100-80GB MIG 3g.40gb"}, {"gpu_name": "NVIDIA H100"}, {"V_padded": gpt_bf16.V - 1},
            ):
                assert not _provenance_ok(gpt_bf16, arm, {**mock, **bad_upd})
            for drop_k in ("parity_batch_count", "gpu_name", "full_parity_dumped", "V_padded"):
                bad = dict(mock)
                bad.pop(drop_k)
                assert not _provenance_ok(gpt_bf16, arm, bad)

        cur_sha = _script_sha256_map()
        hex64 = "a" * 64
        for label, pt_vp, expect_status in (
            ("mismatch", 50257, "config_mismatch"),
            ("match", 50304, "win"),
            ("no_gold", 50304, "parity_failed"),
            ("no_m5", 50304, "parity_failed"),
            ("no_adamw", 50304, "parity_failed"),
            ("bad_cl_s5", 50304, "parity_failed"),
            ("bad_thresh", 50304, "parity_failed"),
            ("bad_sha", 50304, "parity_failed"),
        ):
            croot = os.path.join(atmp, f"collect_{label}")
            for rep_i in range(1, 4):
                rdir = os.path.join(croot, str(rep_i), gpt_bf16.cell)
                os.makedirs(rdir, exist_ok=True)
                pt_r = {**pt_mock, "V_padded": pt_vp, "trials_ms": [20.0 + rep_i * 0.1] * DEFAULT_TRIALS}
                al_r = {**aln_mock, "V_padded": 50304, "trials_ms": [15.0 + rep_i * 0.1] * DEFAULT_TRIALS}
                with open(os.path.join(rdir, "pytorch_result.json"), "w", encoding="utf-8") as fh:
                    json.dump(pt_r, fh)
                with open(os.path.join(rdir, "alien_result.json"), "w", encoding="utf-8") as fh:
                    json.dump(al_r, fh)
                thr = _current_parity_thresholds(gpt_bf16.dtype, gpt_bf16.cell)
                if label == "bad_thresh":
                    thr = {**thr, "grad_rtol": 0.99}
                par_rep = {
                    "parity_version": PARITY_THRESHOLDS_VERSION,
                    "script_sha256": {**cur_sha, "bench_a100_pt_vs_aln_train.py": "0" * 64} if label == "bad_sha" else cur_sha,
                    "thresholds": thr,
                    "ok": True, "cell": gpt_bf16.cell, "steps": PARITY_STEPS,
                    "ref_losses": pt_r["losses"], "alien_losses": al_r["losses"],
                    "ref_gnorms": pt_r["gnorms"], "alien_gnorms": al_r["gnorms"],
                    "ref_pnorm": pt_r["pnorm"], "alien_pnorm": al_r["pnorm"],
                    "tensor_gnorms": {"ok": True}, "tensor_pnorms": {"ok": True},
                    "step1_grads": {"ok": True}, "step1_gnorm_self": {"ok": True},
                    "step5_grads": {"ok": label != "bad_cl_s5"}, "step5_params": {"ok": True},
                    "fp64_gold_step1": {"ok": label != "no_gold", "gold_grads_sha256": hex64},
                    "matched_step5": {
                        "ok": label != "no_m5",
                        "gnorm_self": {"ok": True},
                        "adamw_self": {"ok": label != "no_adamw"},
                        "grads": {"ok": True, "fp64_gold": {"gold_step5_grads_sha256": hex64}},
                    },
                    "timing_digests": {"alien": _report_digest(al_r), "pytorch": _report_digest(pt_r)},
                }
                with open(os.path.join(rdir, "parity.json"), "w", encoding="utf-8") as fh:
                    json.dump({"all_ok": True, "reports": [par_rep]}, fh)
            col = collect_processes(croot, [gpt_bf16])
            assert col["cells"][0]["status"] == expect_status, f"{label}: got {col['cells'][0]}"
            if label == "match":
                assert col["method"]["arms"] == ["alien", "pytorch"], col["method"]["arms"]
                assert col["script_sha256"] == cur_sha


def _selftest_jax_collect(tmpdir: str) -> None:
    """Checks JAX-arm provenance gating and the three-arm collector (strict status against PyTorch and JAX plus
    timing-only ratios) on synthetic manifests."""
    cfg = CELLS["gpt-bf16"]
    cur_sha = _script_sha256_map()
    hex64 = "b" * 64
    base = {k: getattr(cfg, k) for k in ("cell", "dtype", "V", "D", "H", "Hkv", "L", "FF", "B", "S", "ckpt", "n_params")}
    base.update({"V_padded": 50304, "warmup_replays": DEFAULT_WARMUP_REPLAYS, "steps_per_trial": DEFAULT_STEPS_PER_TRIAL,
                 "parity_batch_count": PARITY_STEPS, "timed_batch": 1, "full_parity_dumped": True,
                 "gpu_name": "NVIDIA A100-40GB", "losses": [10.0, 9.5, 9.0, 8.5, 8.0], "gnorms": [1.0] * 5,
                 "pnorm": 100.0})
    jx = {**base, "impl": "jax", "attention": "cudnn-flash", "matmul_precision": "bf16-operands-f32-accumulate",
          "xla_gemm_policy": "default", "jax_version": "0.12.1"}
    assert _provenance_ok(cfg, "jax", {**jx, "trials_ms": [20.0] * DEFAULT_TRIALS})
    assert not _provenance_ok(cfg, "jax", {**jx, "trials_ms": [20.0] * DEFAULT_TRIALS, "attention": "xla-strict-f32"})
    assert not _provenance_ok(cfg, "jax", {**jx, "trials_ms": [20.0] * DEFAULT_TRIALS, "xla_gemm_policy": "magic"})
    pt = {**base, "impl": "pytorch", "compile_mode": "max-autotune-no-cudagraphs", "compile_fullgraph": True,
          "adamw_fused": True, "adamw_capturable": True, "allow_tf32": False, "cuda_graph_captured": True,
          "step5_grad_capture_mode": "compiled_preclip", "graph_replay_verified": True, "sdpa_backend": "FLASH_ATTENTION",
          "torch_version": "2.17.0", "cuda_version": "13.2"}
    al = {**base, "impl": "alien", "xent": "fused", "adamw": "span-fused", "attention": "flash", "attn_stripe": 0,
          "flash_bwd": "fused", "cuda_graph_captured": True}
    root = os.path.join(tmpdir, "collect_jax")
    for rep_i in range(1, 4):
        rdir = os.path.join(root, str(rep_i), cfg.cell)
        os.makedirs(rdir, exist_ok=True)
        runs = {"pytorch": {**pt, "trials_ms": [20.0 + rep_i * 0.1] * DEFAULT_TRIALS},
                "alien": {**al, "trials_ms": [15.0 + rep_i * 0.1] * DEFAULT_TRIALS},
                "jax": {**jx, "trials_ms": [22.0 + rep_i * 0.1] * DEFAULT_TRIALS}}
        for arm, res in runs.items():
            with open(os.path.join(rdir, f"{arm}_result.json"), "w", encoding="utf-8") as fh:
                json.dump(res, fh)
        for arm, name in (("alien", "parity.json"), ("jax", "parity_jax.json")):
            rep = {"parity_version": PARITY_THRESHOLDS_VERSION, "script_sha256": cur_sha,
                   "thresholds": _current_parity_thresholds(cfg.dtype, cfg.cell),
                   "ok": True, "cell": cfg.cell, "steps": PARITY_STEPS, "arm": arm,
                   "ref_losses": base["losses"], f"{arm}_losses": base["losses"], "ref_gnorms": base["gnorms"],
                   f"{arm}_gnorms": base["gnorms"], "ref_pnorm": 100.0, f"{arm}_pnorm": 100.0,
                   "tensor_gnorms": {"ok": True}, "tensor_pnorms": {"ok": True},
                   "step1_grads": {"ok": True}, "step1_gnorm_self": {"ok": True},
                   "step5_grads": {"ok": True}, "step5_params": {"ok": True},
                   "fp64_gold_step1": {"ok": True, "gold_grads_sha256": hex64},
                   "matched_step5": {"ok": True, "gnorm_self": {"ok": True}, "adamw_self": {"ok": True},
                                     "grads": {"ok": True, "fp64_gold": {"gold_step5_grads_sha256": hex64}}},
                   "timing_digests": {arm: _report_digest(runs[arm]), "pytorch": _report_digest(runs["pytorch"])}}
            with open(os.path.join(rdir, name), "w", encoding="utf-8") as fh:
                json.dump({"all_ok": True, "reports": [rep]}, fh)
    col = collect_processes(root, [cfg])
    row = col["cells"][0]
    assert col["method"]["arms"] == ["alien", "pytorch", "jax"], col["method"]["arms"]
    assert row["status"] == "win" and row["status_vs_jax"] == "win", row
    assert row["ranking"] == ["alien", "pytorch", "jax"], row["ranking"]
    assert abs(row["timing_only_jax_over_alien"] - 22.2 / 15.2) < 1e-9


def run_cpu_self_test() -> int:
    """Validates model math, chunked flat init/load, 5 distinct parity batches, grad ckpt, and --check on CPU."""
    _selftest_ast_function_sizes()
    tiny_f32 = CellConfig(
        cell="self-test-f32", dtype="f32", V=256, D=64, H=4, Hkv=2, L=2, FF=128,
        B=2, S=16, theta=500000.0, ckpt=True, full_parity_default=True,
        note="CPU self-test with GQA + non-reentrant grad checkpointing + disjoint 5-batch vocab.",
    )
    tiny_bf16 = CellConfig(
        cell="self-test-bf16", dtype="bf16", V=128, D=64, H=4, Hkv=4, L=2, FF=128,
        B=2, S=16, theta=10000.0, ckpt=False, full_parity_default=True,
        note="CPU self-test BF16 autocast.",
    )

    cpu_dev = torch.device("cpu")
    with tempfile.TemporaryDirectory(prefix="pt_train_selftest_") as tmpdir:
        for cfg in (tiny_f32, tiny_bf16):
            cdir, batch_pairs = _selftest_prep_and_batches(tmpdir, cfg)
            res = run_cell(
                tmpdir, cfg, cpu_dev, compile_mode="none", use_cuda_graph=False,
                dump_full_parity=True, auto_prep=False, parity_steps=5,
                warmup_replays=1, trials=2, steps_per_trial=2,
            )
            assert res["n_params"] == cfg.n_params
            assert res["parity_batch_count"] == 5 and res["timed_batch"] == 1
            assert len(res["losses"]) == 5 and all(math.isfinite(v) and v > 0.0 for v in res["losses"])
            assert len(res["gnorms"]) == 5 and all(math.isfinite(v) and v > 0.0 for v in res["gnorms"])
            assert math.isfinite(res["pnorm"]) and res["pnorm"] > 0.0
            _selftest_verify_fresh_reference(tmpdir, cdir, cfg, res, batch_pairs, cpu_dev)

        _selftest_pad_vocab(tmpdir, cpu_dev)
        _selftest_jax_collect(tmpdir)

        res_comp = run_cell(
            tmpdir, tiny_f32, cpu_dev, compile_mode="default", use_cuda_graph=False,
            dump_full_parity=False, auto_prep=False, parity_steps=2,
            warmup_replays=1, trials=1, steps_per_trial=1,
        )
        assert res_comp["compile_mode"] == "default"
        assert all(math.isfinite(v) for v in res_comp["losses"])

    _selftest_public_cell_specs()
    _selftest_audit_and_collector(cpu_dev)
    _selftest_retry_oom_fallback(cpu_dev)
    print("SELF-TEST CPU PASS: all 8 public cell specs + 5 disjoint parity batches + audit invariants & AST size gate verified.")
    return 0


# ---------------------------------------------------------------------------
# Three-process aggregation (--collect)
# ---------------------------------------------------------------------------


def _load_report(path: str) -> Optional[Dict[str, Any]]:
    """Returns a complete per-process report, or None when no report was written."""
    try:
        with open(path, encoding="utf-8") as fh:
            return json.load(fh)
    except FileNotFoundError:
        return None


def _report_digest(result: Optional[Dict[str, Any]]) -> Optional[str]:
    """Binds the parity check to the timing manifests present in that process directory."""
    if result is None:
        return None
    return hashlib.sha256(json.dumps(result, sort_keys=True, separators=(",", ":")).encode()).hexdigest()


A100_LABELS = ("NVIDIA A100-40GB", "NVIDIA A100-80GB")


def _a100_label(name: str, capability: Tuple[int, int], total_bytes: int, sms: int = 108) -> str:
    """Labels a full (non-MIG) GA100 device (sm_80 with all 108 SMs, i.e. an A100 even when the driver reports a
    board alias instead of the marketing name) by its HBM capacity band."""
    if "MIG" in name or tuple(capability) != (8, 0) or sms != 108:
        return "other CUDA device"
    gib = total_bytes / float(1 << 30)
    if 35.0 <= gib < 45.0:
        return A100_LABELS[0]
    if 70.0 <= gib < 85.0:
        return A100_LABELS[1]
    return "other CUDA device"


def _normalize_gpu_name(raw: Any) -> str:
    """Normalizes public A100 device strings without assuming SXM4 vs PCIe form factor."""
    if not isinstance(raw, str):
        return ""
    s = raw.strip()
    if "A100" not in s or "MIG" in s:
        return s
    for label, size in zip(A100_LABELS, ("40GB", "80GB")):
        if s == label or (size in s and all(o not in s for o in ("40GB", "80GB") if o != size)):
            return label
    return s


def _process_config(arm: str, result: Dict[str, Any]) -> Tuple[Any, ...]:
    """Returns execution-policy fields that must agree across independent processes."""
    keys = ("V_padded",)
    if arm == "jax":
        return tuple(result.get(key) for key in keys + ("jax_version", "xla_gemm_policy", "attention", "matmul_precision"))
    if arm == "pytorch":
        keys += (
            "compile_mode",
            "torch_version",
            "cuda_version",
            "sdpa_backend",
            "gqa_mode",
            "grad_zero_mode",
            "step5_grad_capture_mode",
        )
    else:
        keys += ("attention", "attn_stripe", "xent", "adamw", "matched_bf16_grad", "round_attn_grad", "round_weight_grad",
                 "flash_bwd", "attn_layout", "bf16_weight_grads", "splitk_dgrad", "sparse_embed_grad")
    return tuple(result.get(key) for key in keys)


def _alien_attention_ok(cfg: CellConfig, result: Dict[str, Any]) -> bool:
    """Qualifies BF16 Flash, the strict-FP32 FFMA flash verbs, or dense/striped IEEE FP32 BMM; TF32 controls never
    score."""
    attn, stripe = result.get("attention"), result.get("attn_stripe", 0)
    if type(stripe) is not int:
        return False
    if cfg.dtype == "bf16":
        return attn == "flash" and stripe == 0
    if attn == "flash-strict-f32":
        return stripe == 0
    if cfg.H != cfg.Hkv:
        return False
    if attn == "bmm-strict-f32":
        return stripe == 0
    return attn == "bmm-stripe-strict-f32" and 0 < stripe <= cfg.S and cfg.S % stripe == 0


def _alien_flash_bwd_ok(result: Dict[str, Any]) -> bool:
    """The recorded backward kernel family must match the attention mode (strict FP32 flash uses the IEEE pair)."""
    attn, bwd = result.get("attention"), result.get("flash_bwd")
    if attn == "flash-strict-f32":
        return bwd == "ieee"
    if attn == "flash":
        return bwd in ("fused", "legacy")
    return bwd == "none"


def _provenance_ok(cfg: CellConfig, arm: str, result: Dict[str, Any]) -> bool:
    """Rejects timings from fallback graphs, different objectives, wrong GPU, or different trial counts."""
    expected = {k: getattr(cfg, k) for k in ("cell", "dtype", "V", "D", "H", "Hkv", "L", "FF", "B", "S", "ckpt", "n_params")}
    if result.get("impl") != arm or any(result.get(k) != v for k, v in expected.items()):
        return False
    v_pad = result.get("V_padded")
    if not isinstance(v_pad, int) or isinstance(v_pad, bool) or v_pad < cfg.V:
        return False
    trials = result.get("trials_ms", [])
    if (len(trials) != DEFAULT_TRIALS or not all(math.isfinite(t) and t > 0 for t in trials)
            or result.get("warmup_replays") != DEFAULT_WARMUP_REPLAYS
            or result.get("steps_per_trial") != DEFAULT_STEPS_PER_TRIAL
            or result.get("parity_batch_count") != PARITY_STEPS
            or result.get("timed_batch") != 1
            or result.get("full_parity_dumped") is not True
            or _normalize_gpu_name(result.get("gpu_name")) not in A100_LABELS
            or (arm != "jax" and result.get("cuda_graph_captured") is not True)):
        return False
    if arm == "alien":
        return (result.get("xent") == "fused" and result.get("adamw") in ("flat-fused", "span-fused")
                and _alien_attention_ok(cfg, result) and _alien_flash_bwd_ok(result))
    if arm == "jax":
        attn = "cudnn-flash" if cfg.dtype == "bf16" else "xla-strict-f32"
        prec = "highest" if cfg.dtype == "f32" else "bf16-operands-f32-accumulate"
        return (result.get("attention") == attn and result.get("matmul_precision") == prec
                and result.get("xla_gemm_policy") in JAX_XLA_POLICIES and isinstance(result.get("jax_version"), str))
    sdpa = ("FLASH_ATTENTION",) if cfg.dtype == "bf16" else ("EFFICIENT_ATTENTION", "MATH")
    return (result.get("compile_mode") in ("default", "max-autotune-no-cudagraphs")
            and result.get("compile_fullgraph") is True
            and result.get("adamw_fused") is True and result.get("adamw_capturable") is True
            and result.get("allow_tf32") is False
            and result.get("step5_grad_capture_mode") in ("compiled_preclip", "cpu_unscaled_replay_fallback")
            and result.get("graph_replay_verified") is True and result.get("sdpa_backend") in sdpa)


def _estimate_model_flops(cfg: CellConfig) -> int:
    """Counts useful dense linear and causal attention FLOPs (no padding or recomputation)."""
    linear_params = (cfg.V * cfg.D + cfg.L * (
        cfg.D * (cfg.H + 2 * cfg.Hkv) * cfg.dh + cfg.D * cfg.D + 3 * cfg.D * cfg.FF
    ))
    linear = 6 * cfg.B * cfg.S * linear_params
    attention = 6 * cfg.L * cfg.B * cfg.D * cfg.S * (cfg.S + 1)
    return linear + attention


def _timing_summary(cfg: CellConfig, arm: str, samples: List[Dict[str, Any]]) -> Dict[str, Any]:
    """Aggregates process medians; the range is across processes, not trials."""
    ms = [statistics.median(run["trials_ms"]) for run in samples]
    median = statistics.median(ms)
    item = {"ms_per_step": median, "ms_range": [min(ms), max(ms)],
            "process_medians_ms": ms, "cuda_event_trials_ms": [r["trials_ms"] for r in samples],
            "tok_per_s": cfg.B * cfg.S * 1000.0 / median,
            "mfu_pct": _estimate_model_flops(cfg) / (median * (312.0 if cfg.dtype == "bf16" else 19.5) * 1e7),
            "max_peak_mem_bytes": max((run.get("peak_mem_bytes") or 0) for run in samples),
            "padded_vocab": [run.get("V_padded", cfg.V) for run in samples]}
    if arm == "jax":
        item.update({k: samples[0].get(k) for k in ("jax_version", "jaxlib_version", "cudnn_version",
                                                     "cuda_runtime_version", "xla_gemm_policy", "attention",
                                                     "matmul_precision", "grad_checkpoint", "timer")})
    elif arm == "pytorch":
        item.update({"torch_version": samples[0]["torch_version"], "cuda_version": samples[0]["cuda_version"],
                     "compile_mode": samples[0]["compile_mode"],
                     "sdpa_backend": [run["sdpa_backend"] for run in samples],
                     "step5_grad_capture_mode": [run["step5_grad_capture_mode"] for run in samples]})
    else:
        item.update({"attention": samples[0]["attention"], "attn_stripe": samples[0].get("attn_stripe", 0)})
        item.update({k: [run.get(k, False) for run in samples]
                     for k in ("matched_bf16_grad", "round_attn_grad", "round_weight_grad", "flash_bwd")})
        item.update({k: samples[0].get(k) for k in ("adamw", "attn_layout", "bf16_weight_grads", "splitk_dgrad",
                                                    "sparse_embed_grad")})
    return item


def _finite_json(value: Any) -> Any:
    """Serializes unavailable nonfinite error metrics as null, never nonstandard JSON numbers."""
    if isinstance(value, dict):
        return {key: _finite_json(item) for key, item in value.items()}
    if isinstance(value, list):
        return [_finite_json(item) for item in value]
    return None if isinstance(value, float) and not math.isfinite(value) else value


def _f32_list_close(a: Any, b: Any, tol: float = 1e-5) -> bool:
    """True iff two equal-length finite numeric lists agree within tol relative to max(1, |x|, |y|)."""
    if not (isinstance(a, list) and isinstance(b, list) and len(a) == len(b) and len(a) > 0):
        return False
    for x, y in zip(a, b):
        if not (isinstance(x, (int, float)) and isinstance(y, (int, float)) and math.isfinite(x) and math.isfinite(y)):
            return False
        if abs(float(x) - float(y)) > tol * max(1.0, abs(float(x)), abs(float(y))):
            return False
    return True


def _parity_matches_manifests(
    rep: Optional[Dict[str, Any]],
    pt_res: Optional[Dict[str, Any]],
    aln_res: Optional[Dict[str, Any]],
    arm: str = "alien",
) -> bool:
    """Verifies parity.json losses/gnorms/pnorm agree with the arm result manifests (in addition to digests)."""
    if not (rep and pt_res and aln_res):
        return False
    if rep.get("timing_digests") != {arm: _report_digest(aln_res), "pytorch": _report_digest(pt_res)}:
        return False
    return (
        _f32_list_close(rep.get("ref_losses"), pt_res.get("losses"))
        and _f32_list_close(rep.get(f"{arm}_losses"), aln_res.get("losses"))
        and _f32_list_close(rep.get("ref_gnorms"), pt_res.get("gnorms"))
        and _f32_list_close(rep.get(f"{arm}_gnorms"), aln_res.get("gnorms"))
        and _f32_list_close([rep.get("ref_pnorm")], [pt_res.get("pnorm")])
        and _f32_list_close([rep.get(f"{arm}_pnorm")], [aln_res.get("pnorm")])
    )


COLLECT_ARMS = ("alien", "pytorch", "jax")


def _arm_summary(cfg: CellConfig, arm: str, samples: List[Optional[Dict[str, Any]]]) -> Dict[str, Any]:
    """Summarizes three independent processes of one arm, or explains why they do not qualify."""
    passed = [r for r in samples if r is not None and _provenance_ok(cfg, arm, r)]
    distinct = len({_report_digest(r) for r in passed})
    same_config = len({_process_config(arm, r) for r in passed}) == 1
    if len(passed) == distinct == 3 and same_config:
        return _timing_summary(cfg, arm, passed)
    return {"valid_processes": len(passed), "distinct_manifests": distinct,
            "consistent_configuration": same_config, "present_processes": sum(r is not None for r in samples)}


def _is_hex64(val: Any) -> bool:
    """True iff val is a 64-character lowercase SHA-256 hex digest."""
    return isinstance(val, str) and len(val) == 64 and all(ch in "0123456789abcdef" for ch in val)


def _arm_parity_ok(cfg: CellConfig, reports: List[Optional[Dict[str, Any]]],
                   manifests: Dict[str, List[Optional[Dict[str, Any]]]], arm: str) -> bool:
    """All three --check reports of `arm` against PyTorch pass every strict gate, match current script/thresholds,
    and bind to the timing manifests."""
    is_f32 = cfg.dtype == "f32"
    req_keys: List[str] = ["tensor_gnorms", "tensor_pnorms", "step1_grads", "step1_gnorm_self", "step5_params"]
    if is_f32:
        req_keys.extend(["step5_grads", "step5_gnorm_self"])
    else:
        req_keys.extend(["fp64_gold_step1", "matched_step5"])
        if cfg.cell in BF16_CLOSED_LOOP_STABLE_CELLS:
            req_keys.append("step5_grads")
    exp_sha = _script_sha256_map()
    exp_thr = _current_parity_thresholds(cfg.dtype, cfg.cell)
    for i, r in enumerate(reports):
        if not (
            r
            and r.get("ok")
            and r.get("parity_version") == PARITY_THRESHOLDS_VERSION
            and r.get("script_sha256") == exp_sha
            and r.get("thresholds") == exp_thr
            and r.get("cell") == cfg.cell
            and r.get("steps") == PARITY_STEPS
            and all(r.get(key, {}).get("ok") for key in req_keys)
            and _parity_matches_manifests(r, manifests["pytorch"][i], manifests[arm][i], arm)
        ):
            return False
        if not is_f32:
            g1 = r.get("fp64_gold_step1", {})
            m5 = r.get("matched_step5", {})
            g5 = m5.get("grads", {}).get("fp64_gold", {})
            if not (
                _is_hex64(g1.get("gold_grads_sha256"))
                and m5.get("gnorm_self", {}).get("ok")
                and m5.get("adamw_self", {}).get("ok")
                and _is_hex64(g5.get("gold_step5_grads_sha256"))
            ):
                return False
    return True


def _load_parity_reports(paths: Sequence[str], name: str) -> List[Optional[Dict[str, Any]]]:
    """First report of each process directory's parity file (None when absent)."""
    parity = [_load_report(os.path.join(p, name)) for p in paths]
    return [(r.get("reports") or [{}])[0] if r else None for r in parity]


def _pair_status(row: Dict[str, Any], arm: str, reports: List[Optional[Dict[str, Any]]], parity_ok: bool,
                 devices: set) -> Tuple[str, Optional[float]]:
    """Strict status and speedup of Alien against `arm` (pytorch or jax): ms(arm) / ms(alien) when both rows have
    three valid processes, matching vocabulary padding, one device and passing parity reports."""
    if not all("ms_per_step" in row[a] for a in ("alien", arm)) or any(r is None for r in reports):
        return "incomplete", None
    if row["alien"]["padded_vocab"] != row[arm]["padded_vocab"] or len(devices) != 1:
        return "config_mismatch", None
    if not parity_ok:
        return "parity_failed", None
    speedup = row[arm]["ms_per_step"] / row["alien"]["ms_per_step"]
    return ("win" if speedup > 1.0 else "tie" if speedup == 1.0 else "loss"), speedup


def _collect_cell(root: str, cfg: CellConfig) -> Dict[str, Any]:
    """Aggregates one cell over RUN_DIR/{1,2,3}: per-arm timing, parity reports, strict statuses and
    timing-only ratios (Alien against PyTorch and JAX)."""
    row: Dict[str, Any] = {"cell": cfg.cell, "dtype": cfg.dtype, "n_params": cfg.n_params,
                           "shape": {k: getattr(cfg, k) for k in ("V", "D", "H", "Hkv", "L", "FF", "B", "S", "ckpt")},
                           "model_flops_per_step": _estimate_model_flops(cfg)}
    paths = [os.path.join(root, str(i), cfg.cell) for i in range(1, 4)]
    manifests = {arm: [_load_report(os.path.join(p, f"{arm}_result.json")) for p in paths] for arm in COLLECT_ARMS}
    for arm, samples in manifests.items():
        row[arm] = _arm_summary(cfg, arm, samples)
    reports = {"pytorch": _load_parity_reports(paths, "parity.json"), "jax": _load_parity_reports(paths, "parity_jax.json")}
    row["parity"] = [_finite_json(r) for r in reports["pytorch"]]
    row["jax_parity"] = [_finite_json(r) for r in reports["jax"]]
    devices = {_normalize_gpu_name(r.get("gpu_name")) for arm, rs in manifests.items() for r in rs
               if r is not None and _provenance_ok(cfg, arm, r)}
    row["device"] = sorted(devices)[0] if len(devices) == 1 else sorted(devices)
    timed_arms = [a for a in COLLECT_ARMS if "ms_per_step" in row[a]]
    row["vocab_pad_match"] = bool(
        "alien" in timed_arms and "pytorch" in timed_arms and len(devices) == 1
        and len({json.dumps(row[a]["padded_vocab"]) for a in timed_arms}) == 1)
    for arm, key in (("pytorch", ""), ("jax", "_vs_jax")):
        ok = _arm_parity_ok(cfg, reports[arm], manifests, "alien" if arm == "pytorch" else "jax")
        if arm == "jax":
            # The JAX-vs-PyTorch reports gate the JAX arm; Alien-vs-PyTorch reports gate Alien itself.
            ok = ok and _arm_parity_ok(cfg, reports["pytorch"], manifests, "alien")
        row["status" + key], row["alien_speedup" + key] = _pair_status(row, arm, reports[arm], ok, devices)
    timed = {a: row[a]["ms_per_step"] for a in COLLECT_ARMS if "ms_per_step" in row[a]}
    for arm in ("pytorch", "jax"):
        if "alien" in timed and arm in timed:
            row[f"timing_only_{arm}_over_alien"] = timed[arm] / timed["alien"]
    row["ranking"] = sorted(timed, key=timed.get)
    return row


def collect_processes(
    root: str, cells: Sequence[CellConfig], *, meta_json: str = ""
) -> Dict[str, Any]:
    """Loads independent process results, computes script SHA-256 from disk, and aggregates verified scorecards."""
    rows = [_collect_cell(root, cfg) for cfg in cells]
    devices = {row["device"] for row in rows if isinstance(row["device"], str)}
    mixed = any(isinstance(row["device"], list) and row["device"] for row in rows)
    has_jax = any("ms_per_step" in row["jax"] or row["jax"].get("present_processes", 0) > 0 for row in rows)
    active_arms = ["alien", "pytorch", "jax"] if has_jax else ["alien", "pytorch"]
    timers = {
        "alien": "CUDA events around all training-step graph replays",
        "pytorch": "CUDA events around all training-step graph replays",
    }
    if has_jax:
        timers["jax"] = "host wall clock around back-to-back asynchronous jit dispatches, drained with block_until_ready"
    scorecard = [
        {
            "cell": row["cell"],
            "dtype": row["dtype"],
            "status": row["status"],
            **{
                arm: {
                    "ms_per_step": row[arm]["ms_per_step"],
                    "tokens_per_sec": row[arm]["tok_per_s"],
                    "mfu_pct": row[arm]["mfu_pct"],
                }
                for arm in active_arms
                if "ms_per_step" in row[arm]
            },
            "alien_over_pytorch": row["alien_speedup"],
            **({"alien_over_jax": row["alien_speedup_vs_jax"]} if has_jax else {}),
            "ranking": row["ranking"],
        }
        for row in rows
    ]
    diag_cells: List[Dict[str, Any]] = []
    for row in rows:
        dg = _load_report(os.path.join(root, "1", row["cell"], "diag_step1.json"))
        if dg and dg.get("step1_diagnostics"):
            s0 = dg["step1_diagnostics"][0]
            diag_cells.append({
                "cell": row["cell"],
                "step1_losses": s0["losses"],
                "step1_cosine": {k: v["cosine"] for k, v in s0["pairs"].items()},
                "step1_rel_l2": {k: v["rel_l2_diff"] for k, v in s0["pairs"].items()},
            })
    payload: Dict[str, Any] = {
        "schema_version": 2,
        "script_sha256": _script_sha256_map(),
        "device": "mixed" if mixed or len(devices) > 1 else (devices.pop() if devices else "unknown"),
        "architecture": "Llama-style synthetic proxies",
        "method": {
            "processes_per_arm": 3,
            "arms": active_arms,
            "warmup_replays": DEFAULT_WARMUP_REPLAYS,
            "trials_per_process": DEFAULT_TRIALS,
            "replays_per_trial": DEFAULT_STEPS_PER_TRIAL,
            "range": "min and max of three independent process medians",
            "timer": timers,
            "mfu": "useful dense linear and causal attention training FLOPs / dense peak; excludes recomputation, padding, CE, norms and optimizer",
            "peak_tflops": {"bf16": 312.0, "f32": 19.5},
            "init_seed": DEFAULT_SEED,
            "parity_batch_count": PARITY_STEPS,
            "timed_batch": 1,
            "parity": (
                "5 distinct batches: FP32 checks exact 5-step closed-loop losses, gnorms, grad-norm self-consistency "
                "(<=1e-4), full step-1/step-5 grads and step-5 params/updates; BF16 checks 5-step closed-loop losses, "
                "step-1 gnorm (<=1%), per-tensor grad/param norms, step-1 full grads + grad-norm self-consistency "
                "(<=1e-4) + exact FP64-gold dominance (<=1.05x PyTorch error), closed-loop step-5 grads on stable "
                "cells (gpt-bf16, 8b-block), closed-loop step-5 params/updates, and matched-state step-5 full "
                "fwd/bwd/clip/t=5-AdamW from PyTorch's exact step-4 (P, m, v, t=4) state including exact step-5 "
                "FP64 gold, grad-norm self-consistency (<=1e-4), and exact FP64 AdamW self-consistency (<=1e-5 "
                "params, <=1e-4 update)."
            ),
        },
        "cells": rows,
        "scorecard": scorecard,
    }
    if meta_json:
        meta = _load_report(meta_json)
        if not isinstance(meta, dict):
            raise FileNotFoundError(f"Unable to read --meta-json: {meta_json}")
        for k in ("base_commit", "measurement_provenance", "reproducibility_controls"):
            if k in meta:
                payload[k] = meta[k]
    if diag_cells:
        rc = payload.setdefault("reproducibility_controls", {})
        if isinstance(rc, dict):
            rc["cells"] = diag_cells
    return payload


# ---------------------------------------------------------------------------
# CLI Entrypoint
# ---------------------------------------------------------------------------


def _resolve_cells(cell_arg: str) -> List[CellConfig]:
    """Cell configs named by a comma-separated list or "all"."""
    if cell_arg == "all":
        return [CELLS[k] for k in CELL_ORDER]
    out: List[CellConfig] = []
    for tok in cell_arg.split(","):
        k = tok.strip()
        if not k:
            continue
        if k not in CELLS:
            raise ValueError(f"Unknown cell '{k}'. Valid cells: {', '.join(CELL_ORDER)} or 'all'")
        out.append(CELLS[k])
    if not out:
        raise ValueError("No cells specified")
    return out


def _print_cells_table() -> None:
    """Prints the public cell table."""
    hdr = f"{'Cell':<12} {'Dtype':<5} {'V':>6} {'D':>4} {'H/Hkv':>6} {'L':>2} {'FF':>5} {'B':>2} {'S':>3} {'Ckpt':<4} {'Params':>14}  Notes"
    print(hdr)
    print("-" * len(hdr))
    for cid in CELL_ORDER:
        c = CELLS[cid]
        print(
            f"{c.cell:<12} {c.dtype:<5} {c.V:>6} {c.D:>4} {f'{c.H}/{c.Hkv}':>6} "
            f"{c.L:>2} {c.FF:>5} {c.B:>2} {c.S:>3} {('yes' if c.ckpt else 'no'):<4} "
            f"{c.n_params:>14,}  {c.note}"
        )


def parse_args(argv: Optional[Sequence[str]] = None) -> argparse.Namespace:
    """Command-line options of the harness."""
    ap = argparse.ArgumentParser(
        description="Strongest fair PyTorch A100 training benchmark and 5-step parity harness."
    )
    mode = ap.add_mutually_exclusive_group(required=True)
    mode.add_argument("--list-cells", action="store_true", help="Print all 8 public model cells and exit.")
    mode.add_argument("--prep", metavar="DATA_DIR", type=str, help="Generate deterministic init/data files for --cell.")
    mode.add_argument("--run", metavar="DATA_DIR", type=str, help="Run 5-step parity + CUDA-event benchmark for --cell.")
    mode.add_argument("--run-jax", metavar="DATA_DIR", type=str,
                      help="Run the JAX arm (jax.jit train step, 5-step parity dumps + timing) for --cell.")
    mode.add_argument("--check", metavar="DATA_DIR", type=str,
                      help="Compare ref_*.f32 vs <--arm>_*.f32 parity for --cell.")
    mode.add_argument("--collect", metavar="RUN_DIR", type=str,
                      help="Aggregate three independent --run/Alien/--check results in RUN_DIR/{1,2,3}/CELL/.")
    mode.add_argument("--self-test-cpu", action="store_true", help="Run zero-GPU CPU verification of all components.")
    mode.add_argument("--diag-step1", metavar="DATA_DIR", type=str,
                      help="Step-1 per-tensor gradient diagnostic (Alien, PyTorch compiled/eager, FP64 gold) for --cell.")
    mode.add_argument("--write-gold", metavar="DATA_DIR", type=str,
                      help="Compute and write exact FP64 no-autocast step-1 gold_loss.f32 and gold_grads.f32 for --cell.")
    mode.add_argument("--write-gold-step5", metavar="DATA_DIR", type=str,
                      help="Compute and write exact FP64 gold step-5 grads on ref_step4_params.f32.* and batch 5.")

    ap.add_argument(
        "--cell",
        type=str,
        default="all",
        help=f"Cell ID, comma-separated list, or 'all'. Valid: {', '.join(CELL_ORDER)}",
    )
    ap.add_argument("--device", type=str, default="cuda", help="Torch device (default: cuda; e.g. cuda:0 or cpu).")
    ap.add_argument("--seed", type=int, default=DEFAULT_SEED, help="Deterministic weight init seed (default: 1234).")
    ap.add_argument("--force-prep", action="store_true", help="Regenerate init files even if already present.")
    ap.add_argument(
        "--prep-batches-only",
        action="store_true",
        help="With --prep, write only the 5 distinct parity batch files (x.i64[.2..5], y.i64[.2..5]) without regenerating weights.",
    )
    ap.add_argument("--no-auto-prep", action="store_true", help="Fail in --run if init files are missing.")
    ap.add_argument(
        "--compile-mode",
        choices=["default", "max-autotune-no-cudagraphs", "none"],
        default="default",
        help="torch.compile mode; autotune leaves graph capture to the benchmark.",
    )
    ap.add_argument(
        "--no-fullgraph",
        action="store_true",
        help="Disable fullgraph=True on torch.compile (default: fullgraph=True).",
    )
    ap.add_argument(
        "--f32-sdpa",
        choices=["auto", "efficient", "math"],
        default="auto",
        help="FP32 SDPA backend policy for gpt-f32 (default: auto selects fastest valid).",
    )
    ap.add_argument("--no-cuda-graph", action="store_true", help="Disable explicit CUDA Graph capture.")
    ap.add_argument(
        "--pad-vocab",
        action="store_true",
        help="Zero-pad lm_head rows to ceil(V/64)*64 (e.g. 50257->50304) with logits sliced to [:V]; default off.",
    )
    ap.add_argument(
        "--full-parity",
        "--dump-full-parity",
        dest="full_parity",
        action="store_true",
        help="Dump full flat ref_grads.f32 and ref_params.f32 for all selected cells (default: gpt-f32, gpt-bf16).",
    )
    ap.add_argument("--parity-steps", type=int, default=PARITY_STEPS, help="Parity steps from pristine init (default: 5).")
    ap.add_argument("--warmup-replays", type=int, default=DEFAULT_WARMUP_REPLAYS, help="Warmup replays before timing.")
    ap.add_argument("--trials", type=int, default=DEFAULT_TRIALS, help="Timed trials per cell (default: 5).")
    ap.add_argument("--steps-per-trial", type=int, default=DEFAULT_STEPS_PER_TRIAL, help="Replays per trial (default: 20).")
    ap.add_argument("--out-json", type=str, default="", help="Optional aggregated JSON output path.")
    ap.add_argument("--meta-json", type=str, default="",
                    help="Optional provenance metadata JSON merged by --collect (base_commit, provenance, controls).")
    ap.add_argument("--arm", choices=["alien", "jax"], default="alien",
                    help="Arm compared against the PyTorch reference by --check (default: alien).")
    ap.add_argument("--jax-xla-policy", choices=sorted(JAX_XLA_POLICIES), default="default",
                    help="XLA GEMM policy for --run-jax (default: XLA autotuner over cuBLAS and Triton).")
    ap.add_argument("--jax-mem-fraction", type=str, default="0.97",
                    help="XLA_PYTHON_CLIENT_MEM_FRACTION for --run-jax (default: 0.97).")
    return ap.parse_args(argv)


def main(argv: Optional[Sequence[str]] = None) -> int:
    """Entry point: dispatches the selected mode and returns the process exit code."""
    args = parse_args(argv)

    if args.list_cells:
        _print_cells_table()
        return 0

    if args.self_test_cpu:
        return run_cpu_self_test()

    selected = _resolve_cells(args.cell)

    if args.collect:
        payload = collect_processes(args.collect, selected, meta_json=args.meta_json)
        text = json.dumps(payload, indent=2, allow_nan=False) + "\n"
        if args.out_json:
            with open(args.out_json, "w", encoding="utf-8") as fh:
                fh.write(text)
        else:
            print(text, end="")
        return 0 if all(row["status"] in ("win", "loss", "tie") for row in payload["cells"]) else 1

    if args.prep:
        os.makedirs(args.prep, exist_ok=True)
        prepped: List[Dict[str, Any]] = []
        for cfg in selected:
            if args.prep_batches_only:
                cdir = os.path.join(args.prep, cfg.cell)
                write_parity_batches(cdir, cfg, count=PARITY_STEPS)
                n_chunks = len(_list_param_chunks(cdir))
                prepped.append({
                    "cell": cfg.cell,
                    "n_params": cfg.n_params,
                    "num_param_chunks": n_chunks,
                    "parity_batch_count": PARITY_STEPS,
                    "batches_only": True,
                })
                print(f"PREPPED_BATCHES {cfg.cell}: parity_batch_count={PARITY_STEPS}", flush=True)
            else:
                cdir = prep_cell_dir(args.prep, cfg, seed=args.seed, force=args.force_prep)
                n_chunks = len(_list_param_chunks(cdir))
                prepped.append({
                    "cell": cfg.cell,
                    "n_params": cfg.n_params,
                    "num_param_chunks": n_chunks,
                    "parity_batch_count": PARITY_STEPS,
                })
                print(
                    f"PREPPED {cfg.cell}: n_params={cfg.n_params:,} chunks={n_chunks} parity_batches={PARITY_STEPS}",
                    flush=True,
                )
        if args.out_json:
            with open(args.out_json, "w", encoding="utf-8") as fh:
                json.dump({"prepped": prepped}, fh, indent=2)
                fh.write("\n")
        return 0

    if args.diag_step1:
        diags = [run_step1_diag(args.diag_step1, cfg, torch.device(args.device)) for cfg in selected]
        if args.out_json:
            with open(args.out_json, "w", encoding="utf-8") as fh:
                json.dump(_finite_json({"step1_diagnostics": diags}), fh, indent=2)
                fh.write("\n")
        return 0

    if args.write_gold:
        golds = [write_fp64_gold(args.write_gold, cfg, torch.device(args.device)) for cfg in selected]
        if args.out_json:
            with open(args.out_json, "w", encoding="utf-8") as fh:
                json.dump({"fp64_gold": golds}, fh, indent=2)
                fh.write("\n")
        return 0

    if args.write_gold_step5:
        golds = [write_fp64_gold_step5(args.write_gold_step5, cfg, torch.device(args.device)) for cfg in selected]
        if args.out_json:
            with open(args.out_json, "w", encoding="utf-8") as fh:
                json.dump({"fp64_gold_step5": golds}, fh, indent=2)
                fh.write("\n")
        return 0

    if args.check:
        reports = [check_cell_parity(args.check, cfg, require_full=args.full_parity, arm=args.arm) for cfg in selected]
        all_ok = all(r.get("ok", False) for r in reports)
        payload = {"all_ok": all_ok, "reports": reports}
        print(json.dumps(payload, indent=2), flush=True)
        if args.out_json:
            os.makedirs(os.path.dirname(os.path.abspath(args.out_json)), exist_ok=True)
            with open(args.out_json, "w", encoding="utf-8") as fh:
                json.dump(payload, fh, indent=2)
                fh.write("\n")
        return 0 if all_ok else 1

    if args.run_jax:
        jax_results = [
            run_cell_jax(args.run_jax, cfg, policy=args.jax_xla_policy, pad_vocab=args.pad_vocab,
                         mem_fraction=args.jax_mem_fraction, parity_steps=args.parity_steps,
                         warmup_replays=args.warmup_replays, trials=args.trials,
                         steps_per_trial=args.steps_per_trial)
            for cfg in selected
        ]
        if args.out_json:
            with open(args.out_json, "w", encoding="utf-8") as fh:
                json.dump({"impl": "jax", "results": jax_results}, fh, indent=2)
                fh.write("\n")
        return 0

    # --run
    device = torch.device(args.device)
    if device.type == "cuda" and not torch.cuda.is_available():
        raise RuntimeError("CUDA device requested, but torch.cuda.is_available() is False")

    results: List[Dict[str, Any]] = []
    for cfg in selected:
        res = run_cell(
            args.run,
            cfg,
            device,
            seed=args.seed,
            compile_mode=args.compile_mode,
            compile_fullgraph=not args.no_fullgraph,
            f32_sdpa=args.f32_sdpa,
            use_cuda_graph=not args.no_cuda_graph,
            pad_vocab=args.pad_vocab,
            dump_full_parity=args.full_parity,
            auto_prep=not args.no_auto_prep,
            parity_steps=args.parity_steps,
            warmup_replays=args.warmup_replays,
            trials=args.trials,
            steps_per_trial=args.steps_per_trial,
        )
        results.append(res)

    if args.out_json:
        os.makedirs(os.path.dirname(os.path.abspath(args.out_json)), exist_ok=True)
        with open(args.out_json, "w", encoding="utf-8") as fh:
            json.dump({"impl": "pytorch", "results": results}, fh, indent=2)
            fh.write("\n")

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
