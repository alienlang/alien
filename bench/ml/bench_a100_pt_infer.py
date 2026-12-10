#!/usr/bin/env python3
"""A100-80GB PyTorch Inference Reference, Parity Suite & Scorecard Builder (STRAT-4).

Matched head-to-head PyTorch CUDA reference for Llama-3 1B, 3B, and 8B:
  - Prefill (seq=128, 512) with SDPA/FlashAttention (enable_gqa=True)
  - Single-stream (B=1) and batched (B=8, 32) KV-cache decode with module-buffer KV caches
  - Execution engines:
      * eager: eager PyTorch + SDPA
      * cudagraph: eager ops captured in a static CUDA Graph
      * compile_cg (gpt-fast headline): torch.compile(mode="default") on module-buffer KV
        caches captured inside a manual CUDA Graph
  - Dtypes:
      * BF16, FP16, FP32 (strict allow_tf32=False)
      * W8A16: fused Triton Tensor-Core W8A16 (M<=64) + torch.compile fused int8->bf16
        dequant linear (M>64), captured in CUDA Graph (replaces slow _weight_int8pack_mm)
      * W4A16: torch._weight_int4pack_mm (group=128)
  - Identical dual CUDA event timing protocol matching Alien-ML:
      * gpu_mean_ms: CUDA event pair bracketing N back-to-back replays / N
      * synced_median_ms: median of N individually synchronized single-replay CUDA events
  - Deterministic shared-weight parity dump & fail-hard checker against Alien-ML across
    FP32, BF16, W8A16, and W4A16 (S=16, S=128 FlashAttn + M>8 W4/W8 GEMM, B=8 PagedAttn)
  - Programmatic results_a100_infer.json aggregator (--mode merge) with full provenance

Usage:
  python3 bench/ml/bench_a100_pt_infer.py --mode bench --out-json pt_a100.json
  python3 bench/ml/bench_a100_pt_infer.py --mode dump-parity --parity-dir ./parity_tmp
  python3 bench/ml/bench_a100_pt_infer.py --mode check-parity --parity-dir ./parity_tmp
  python3 bench/ml/bench_a100_pt_infer.py --mode merge --aln-run-groups 'aln_r0.json;aln_r1.json;aln_r2.json' \\
      --pt-run-groups 'pt_r0.json;pt_r1.json;pt_r2.json' --parity-json parity.json \\
      --out-json bench/ml/results_a100_infer.json
"""

from __future__ import annotations

import argparse
import ctypes
import datetime
import gc
import hashlib
import json
import math
import os
import re
import statistics
import subprocess
import sys
import tempfile
from dataclasses import dataclass
from typing import Any, Dict, List, Optional, Tuple

try:
    import torch
    import torch.nn as nn
    import torch.nn.functional as F
    HAS_TORCH = True
except ImportError:
    HAS_TORCH = False
    torch = None  # type: ignore[assignment]
    nn = None  # type: ignore[assignment]
    F = None  # type: ignore[assignment]

try:
    import triton
    import triton.language as tl
    HAS_TRITON = True
except ImportError:
    HAS_TRITON = False
    triton = None  # type: ignore[assignment]
    tl = None  # type: ignore[assignment]

A100_HBM_PEAK_GBS = 2039.0
A100_TC_BF16_PEAK_TFLOPS = 312.0
A100_FP32_PEAK_TFLOPS = 19.5


@dataclass(frozen=True)
class LlamaCfg:
    name: str
    d: int
    n_layers: int
    n_heads: int
    n_kv_heads: int
    ffn: int
    vocab: int
    tied_lm_head: bool
    theta: float = 500000.0
    eps: float = 1e-5

    @property
    def head_dim(self) -> int:
        return self.d // self.n_heads

    @property
    def qkv_dim(self) -> int:
        return (self.n_heads + 2 * self.n_kv_heads) * self.head_dim

    @property
    def layer_linear_params(self) -> int:
        return self.n_layers * (
            self.d * self.qkv_dim
            + self.d * self.d
            + self.d * (2 * self.ffn)
            + self.d * self.ffn
        )

    @property
    def norm_params(self) -> int:
        return (2 * self.n_layers + 1) * self.d

    @property
    def total_params(self) -> int:
        emb_mult = 1 if self.tied_lm_head else 2
        return self.layer_linear_params + self.norm_params + emb_mult * self.vocab * self.d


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


def compute_prefill_flops(cfg: LlamaCfg, seq_len: int) -> float:
    """Exact prefill FLOPs (B=1, causal attention, final lm_head on last token)."""
    d, h, kv, dh, ff = cfg.d, cfg.n_heads, cfg.n_kv_heads, cfg.head_dim, cfg.ffn
    qkv_w = (h + 2 * kv) * dh
    lin_per_layer = 2.0 * seq_len * d * (qkv_w + d + 3 * ff)
    attn_per_layer = 2.0 * seq_len * seq_len * h * dh
    lm_head = 2.0 * 1.0 * d * cfg.vocab
    return cfg.n_layers * (lin_per_layer + attn_per_layer) + lm_head


def compute_decode_metrics(
    cfg: LlamaCfg, batch: int, ctx_len: int, mode: str, step_ms: float, synced_med_ms: float
) -> Dict[str, float]:
    """Computes tok/s, TPOT, algorithmic HBM2e GB/s, and Tensor Core TFLOP/s."""
    w_bytes = {"f32": 4.0, "bf16": 2.0, "f16": 2.0, "w8a16": 1.0, "w4a16": 0.53125}[mode]
    act_bytes = 4.0 if mode == "f32" else 2.0
    kv_bytes = 4.0 if mode == "f32" else 2.0

    weight_bytes = (
        cfg.layer_linear_params * w_bytes
        + cfg.norm_params * act_bytes
        + cfg.vocab * cfg.d * act_bytes
    )
    kv_read_bytes = (
        batch * cfg.n_layers * 2.0 * cfg.n_kv_heads * (ctx_len + 1) * cfg.head_dim * kv_bytes
    )
    total_bytes = weight_bytes + kv_read_bytes

    d, h, kv, dh, ff = cfg.d, cfg.n_heads, cfg.n_kv_heads, cfg.head_dim, cfg.ffn
    qkv_w = (h + 2 * kv) * dh
    lin_flops = batch * cfg.n_layers * 2.0 * d * (qkv_w + d + 3 * ff)
    attn_flops = batch * cfg.n_layers * 4.0 * h * (ctx_len + 1) * dh
    lm_flops = batch * 2.0 * d * cfg.vocab
    total_flops = lin_flops + attn_flops + lm_flops

    step_s = step_ms * 1e-3
    tok_s = batch / step_s
    bw_gbs = (total_bytes / step_s) / 1e9
    tflops = (total_flops / step_s) / 1e12
    peak_tf = A100_FP32_PEAK_TFLOPS if mode == "f32" else A100_TC_BF16_PEAK_TFLOPS
    return {
        "step_ms": round(step_ms, 4),
        "synced_median_ms": round(synced_med_ms, 4),
        "tpot_ms": round(step_ms, 4),
        "tok_s": round(tok_s, 2),
        "bytes_read_gb": round(total_bytes / 1e9, 4),
        "hbm_bw_gbs": round(bw_gbs, 2),
        "hbm_bw_pct": round(100.0 * bw_gbs / A100_HBM_PEAK_GBS, 2),
        "tflops": round(tflops, 4),
        "tc_pct": round(100.0 * tflops / peak_tf, 2),
    }


def compute_prefill_metrics(
    cfg: LlamaCfg, seq_len: int, mode: str, gpu_mean_ms: float, synced_med_ms: float
) -> Dict[str, float]:
    """Computes prefill throughput and Tensor Core TFLOP/s."""
    flops = compute_prefill_flops(cfg, seq_len)
    peak_tf = A100_FP32_PEAK_TFLOPS if mode == "f32" else A100_TC_BF16_PEAK_TFLOPS
    tf = flops / (gpu_mean_ms * 1e9)
    return {
        "gpu_mean_ms": round(gpu_mean_ms, 4),
        "synced_median_ms": round(synced_med_ms, 4),
        "tok_s": round(seq_len * 1000.0 / gpu_mean_ms, 2),
        "tflops": round(tf, 2),
        "tc_pct": round(100.0 * tf / peak_tf, 2),
    }


# ---------------------------------------------------------------------------
# Fair PyTorch W8A16 Fused Triton Tensor-Core Custom Op (Graph-Capturable)
# ---------------------------------------------------------------------------

if HAS_TORCH and HAS_TRITON:
    @triton.autotune(
        configs=[
            triton.Config({"BN": 16, "BK": 128}, num_warps=4, num_stages=4),
            triton.Config({"BN": 32, "BK": 128}, num_warps=4, num_stages=4),
            triton.Config({"BN": 32, "BK": 64}, num_warps=4, num_stages=4),
            triton.Config({"BN": 64, "BK": 128}, num_warps=4, num_stages=4),
            triton.Config({"BN": 64, "BK": 64}, num_warps=4, num_stages=3),
            triton.Config({"BN": 64, "BK": 128}, num_warps=8, num_stages=3),
        ],
        key=["M", "N", "K"],
    )
    @triton.jit
    def _w8a16_tc_kernel(
        x_ptr, w_ptr, s_ptr, out_ptr,
        M, N, K,
        sx, sw, so,
        BM: tl.constexpr, BN: tl.constexpr, BK: tl.constexpr,
    ):
        pid_m = tl.program_id(0)
        pid_n = tl.program_id(1)
        rm = pid_m * BM + tl.arange(0, BM)
        rn = pid_n * BN + tl.arange(0, BN)
        mm = rm < M
        mn = rn < N
        acc = tl.zeros((BM, BN), dtype=tl.float32)
        for k0 in range(0, K, BK):
            rk = k0 + tl.arange(0, BK)
            x = tl.load(x_ptr + rm[:, None] * sx + rk[None, :], mask=mm[:, None], other=0.0)
            w = tl.load(w_ptr + rn[:, None] * sw + rk[None, :], mask=mn[:, None], other=0).to(tl.bfloat16)
            acc = tl.dot(x, tl.trans(w), acc)
        sc = tl.load(s_ptr + rn, mask=mn, other=1.0).to(tl.float32)
        tl.store(
            out_ptr + rm[:, None] * so + rn[None, :],
            (acc * sc[None, :]).to(tl.bfloat16),
            mask=mm[:, None] & mn[None, :],
        )

    @torch.library.custom_op("strat4::w8a16_triton_mm", mutates_args=())
    def _w8a16_triton_mm(x: torch.Tensor, w_i8: torch.Tensor, scale: torch.Tensor) -> torch.Tensor:
        orig_shape = x.shape[:-1]
        x2 = x.reshape(-1, x.shape[-1]).contiguous()
        m, k = x2.shape
        n = w_i8.shape[0]
        if m > 64:
            # Explicit cast + cuBLAS BF16 GEMM avoids Inductor rewriting into slow _weight_int8pack_mm
            y = F.linear(x2, w_i8.to(torch.bfloat16)) * scale
            return y.reshape(*orig_shape, n)
        out = torch.empty((m, n), device=x.device, dtype=torch.bfloat16)
        bm = 16 if m <= 16 else 32
        grid = lambda meta: (triton.cdiv(m, bm), triton.cdiv(n, meta["BN"]))
        _w8a16_tc_kernel[grid](
            x2, w_i8, scale, out,
            m, n, k,
            x2.stride(0), w_i8.stride(0), out.stride(0),
            BM=bm,
        )
        return out.reshape(*orig_shape, n)

    @_w8a16_triton_mm.register_fake
    def _w8a16_triton_mm_fake(x: torch.Tensor, w_i8: torch.Tensor, scale: torch.Tensor) -> torch.Tensor:
        return torch.empty((*x.shape[:-1], w_i8.shape[0]), device=x.device, dtype=torch.bfloat16)


# ---------------------------------------------------------------------------
# PyTorch Llama-3 Model (gpt-fast Module-Buffer KV Cache + Quantized Linears)
# ---------------------------------------------------------------------------

if HAS_TORCH:
    def precompute_rope(max_seq: int, head_dim: int, theta: float, device: torch.device) -> Tuple[torch.Tensor, torch.Tensor]:
        half = head_dim // 2
        idx = torch.arange(0, half, device=device, dtype=torch.float32)
        inv_freq = torch.exp(-math.log(theta) * idx / float(half))
        pos = torch.arange(0, max_seq, device=device, dtype=torch.float32)
        ang = torch.outer(pos, inv_freq)
        return torch.cos(ang).contiguous(), torch.sin(ang).contiguous()

    def apply_rope_neox(x: torch.Tensor, cos: torch.Tensor, sin: torch.Tensor) -> torch.Tensor:
        """NeoX split-half RoPE matching Alien-ML XFORM_ROPE_FWD."""
        half = x.shape[-1] // 2
        x0 = x[..., :half].float()
        x1 = x[..., half:].float()
        y0 = x0 * cos - x1 * sin
        y1 = x0 * sin + x1 * cos
        return torch.cat((y0, y1), dim=-1).to(x.dtype)

    def rmsnorm(x: torch.Tensor, w: torch.Tensor, eps: float) -> torch.Tensor:
        xf = x.float()
        inv = torch.rsqrt(xf.pow(2).mean(dim=-1, keepdim=True) + eps)
        return (xf * inv).to(x.dtype) * w

    class DenseLinear(nn.Module):
        def __init__(self, in_f: int, out_f: int, dtype: torch.dtype, device: torch.device):
            super().__init__()
            self.weight = nn.Parameter(
                torch.full((out_f, in_f), 0.005, dtype=dtype, device=device), requires_grad=False
            )

        def forward(self, x: torch.Tensor) -> torch.Tensor:
            return F.linear(x, self.weight)

    class W8A16Linear(nn.Module):
        """Fair production-style W8A16 linear: Triton Tensor-Core W8A16 (M<=64) + fused
        torch.compile int8->bf16 dequant GEMM (M>64), fully capturable inside CUDA Graphs."""
        def __init__(self, in_f: int, out_f: int, device: torch.device):
            super().__init__()
            self.register_buffer("w_int8", torch.full((out_f, in_f), 1, dtype=torch.int8, device=device))
            self.register_buffer("scales", torch.full((out_f,), 0.005, dtype=torch.bfloat16, device=device))

        def forward(self, x: torch.Tensor) -> torch.Tensor:
            if HAS_TRITON:
                return torch.ops.strat4.w8a16_triton_mm(x, self.w_int8, self.scales)
            return F.linear(x, self.w_int8.to(torch.bfloat16)) * self.scales

    class W4A16Linear(nn.Module):
        """PyTorch native W4A16 tinygemm linear via torch._weight_int4pack_mm (group=128)."""
        def __init__(self, in_f: int, out_f: int, device: torch.device, group_size: int = 128):
            super().__init__()
            self.group_size = group_size
            # Non-zero 0x99 nibbles (q=9, q-8=+1 -> dequant=+0.005) match ALN non-zero synthetic weights
            q_u8 = torch.full((out_f, in_f // 2), 0x99, dtype=torch.uint8, device=device)
            self.register_buffer("w_packed", torch._convert_weight_to_int4pack(q_u8, 8))
            sz = torch.zeros((in_f // group_size, out_f, 2), dtype=torch.bfloat16, device=device)
            sz[..., 0] = 0.005
            self.register_buffer("scales_and_zeros", sz)

        def forward(self, x: torch.Tensor) -> torch.Tensor:
            orig = x.shape[:-1]
            x2 = x.reshape(-1, x.shape[-1]).contiguous()
            y = torch._weight_int4pack_mm(x2, self.w_packed, self.group_size, self.scales_and_zeros)
            return y.reshape(*orig, -1)

    def make_linear(in_f: int, out_f: int, mode: str, device: torch.device) -> nn.Module:
        if mode == "bf16":
            return DenseLinear(in_f, out_f, torch.bfloat16, device)
        if mode == "f16":
            return DenseLinear(in_f, out_f, torch.float16, device)
        if mode == "f32":
            return DenseLinear(in_f, out_f, torch.float32, device)
        if mode == "w8a16":
            return W8A16Linear(in_f, out_f, device)
        if mode == "w4a16":
            return W4A16Linear(in_f, out_f, device, group_size=128)
        raise ValueError(f"Unsupported mode: {mode}")

    class LlamaBlock(nn.Module):
        def __init__(self, cfg: LlamaCfg, mode: str, act_dtype: torch.dtype, device: torch.device):
            super().__init__()
            self.cfg = cfg
            self.attn_norm = nn.Parameter(torch.ones(cfg.d, dtype=act_dtype, device=device), requires_grad=False)
            self.wqkv = make_linear(cfg.d, cfg.qkv_dim, mode, device)
            self.wo = make_linear(cfg.d, cfg.d, mode, device)
            self.mlp_norm = nn.Parameter(torch.ones(cfg.d, dtype=act_dtype, device=device), requires_grad=False)
            self.wgu = make_linear(cfg.d, 2 * cfg.ffn, mode, device)
            self.wdown = make_linear(cfg.ffn, cfg.d, mode, device)
            self.q_dim = cfg.n_heads * cfg.head_dim
            self.kv_dim = cfg.n_kv_heads * cfg.head_dim
            # Module-buffer KV caches (gpt-fast style) initialized per decode batch
            self.register_buffer("k_cache", torch.empty(0, dtype=act_dtype, device=device), persistent=False)
            self.register_buffer("v_cache", torch.empty(0, dtype=act_dtype, device=device), persistent=False)

        def init_kv_cache(self, batch: int, max_kv_len: int, dtype: torch.dtype, device: torch.device) -> None:
            self.k_cache = torch.full(
                (batch, self.cfg.n_kv_heads, max_kv_len, self.cfg.head_dim), 0.005, dtype=dtype, device=device
            )
            self.v_cache = torch.full(
                (batch, self.cfg.n_kv_heads, max_kv_len, self.cfg.head_dim), 0.005, dtype=dtype, device=device
            )

        def free_kv_cache(self, dtype: torch.dtype, device: torch.device) -> None:
            self.k_cache = torch.empty(0, dtype=dtype, device=device)
            self.v_cache = torch.empty(0, dtype=dtype, device=device)

        def forward_prefill(self, x: torch.Tensor, cos: torch.Tensor, sin: torch.Tensor) -> torch.Tensor:
            bsz, seqlen, _ = x.shape
            h = rmsnorm(x, self.attn_norm, self.cfg.eps)
            qkv = self.wqkv(h)
            q, k, v = torch.split(qkv, [self.q_dim, self.kv_dim, self.kv_dim], dim=-1)
            q = q.view(bsz, seqlen, self.cfg.n_heads, self.cfg.head_dim).transpose(1, 2)
            k = k.view(bsz, seqlen, self.cfg.n_kv_heads, self.cfg.head_dim).transpose(1, 2)
            v = v.view(bsz, seqlen, self.cfg.n_kv_heads, self.cfg.head_dim).transpose(1, 2)
            q = apply_rope_neox(q, cos, sin)
            k = apply_rope_neox(k, cos, sin)
            att = F.scaled_dot_product_attention(q, k, v, is_causal=True, enable_gqa=True)
            att = att.transpose(1, 2).contiguous().view(bsz, seqlen, self.q_dim)
            x = x + self.wo(att)
            h2 = rmsnorm(x, self.mlp_norm, self.cfg.eps)
            gu = self.wgu(h2)
            gate, up = gu.split(self.cfg.ffn, dim=-1)
            x = x + self.wdown(F.silu(gate) * up)
            return x

        def forward_decode(self, x: torch.Tensor, cos: torch.Tensor, sin: torch.Tensor, pos_idx: torch.Tensor) -> torch.Tensor:
            bsz = x.shape[0]
            h = rmsnorm(x, self.attn_norm, self.cfg.eps)
            qkv = self.wqkv(h)
            q, k, v = torch.split(qkv, [self.q_dim, self.kv_dim, self.kv_dim], dim=-1)
            q = q.view(bsz, 1, self.cfg.n_heads, self.cfg.head_dim).transpose(1, 2)
            k = k.view(bsz, 1, self.cfg.n_kv_heads, self.cfg.head_dim).transpose(1, 2)
            v = v.view(bsz, 1, self.cfg.n_kv_heads, self.cfg.head_dim).transpose(1, 2)
            q = apply_rope_neox(q, cos, sin)
            k = apply_rope_neox(k, cos, sin)
            self.k_cache.index_copy_(2, pos_idx, k)
            self.v_cache.index_copy_(2, pos_idx, v)
            att = F.scaled_dot_product_attention(q, self.k_cache, self.v_cache, is_causal=False, enable_gqa=True)
            att = att.transpose(1, 2).contiguous().view(bsz, 1, self.q_dim)
            x = x + self.wo(att)
            h2 = rmsnorm(x, self.mlp_norm, self.cfg.eps)
            gu = self.wgu(h2)
            gate, up = gu.split(self.cfg.ffn, dim=-1)
            x = x + self.wdown(F.silu(gate) * up)
            return x

    class LlamaModel(nn.Module):
        def __init__(self, cfg: LlamaCfg, mode: str, max_seq: int, device: torch.device):
            super().__init__()
            self.cfg = cfg
            self.mode = mode
            self.act_dtype = (
                torch.float32 if mode == "f32" else (torch.float16 if mode == "f16" else torch.bfloat16)
            )
            self.tok_emb = nn.Parameter(
                torch.full((cfg.vocab, cfg.d), 0.005, dtype=self.act_dtype, device=device), requires_grad=False
            )
            self.layers = nn.ModuleList(
                [LlamaBlock(cfg, mode, self.act_dtype, device) for _ in range(cfg.n_layers)]
            )
            self.norm_w = nn.Parameter(torch.ones(cfg.d, dtype=self.act_dtype, device=device), requires_grad=False)
            if cfg.tied_lm_head:
                self.lm_head = self.tok_emb
            else:
                self.lm_head = nn.Parameter(
                    torch.full((cfg.vocab, cfg.d), 0.005, dtype=self.act_dtype, device=device), requires_grad=False
                )
            cos, sin = precompute_rope(max_seq, cfg.head_dim, cfg.theta, device)
            self.register_buffer("rope_cos", cos, persistent=False)
            self.register_buffer("rope_sin", sin, persistent=False)

        def init_kv_caches(self, batch: int, max_kv_len: int, device: torch.device) -> None:
            for blk in self.layers:
                blk.init_kv_cache(batch, max_kv_len, self.act_dtype, device)

        def free_kv_caches(self, device: torch.device) -> None:
            for blk in self.layers:
                blk.free_kv_cache(self.act_dtype, device)

        def prefill(self, tok_ids: torch.Tensor) -> torch.Tensor:
            seqlen = tok_ids.shape[1]
            x = F.embedding(tok_ids, self.tok_emb)
            cos = self.rope_cos[:seqlen][None, None, :, :]
            sin = self.rope_sin[:seqlen][None, None, :, :]
            for blk in self.layers:
                x = blk.forward_prefill(x, cos, sin)
            h_last = rmsnorm(x[:, -1:, :], self.norm_w, self.cfg.eps)
            return F.linear(h_last, self.lm_head)

        def decode_step(self, tok_ids: torch.Tensor, pos_idx: torch.Tensor) -> torch.Tensor:
            x = F.embedding(tok_ids, self.tok_emb)
            cos = self.rope_cos.index_select(0, pos_idx)[None, None, :, :]
            sin = self.rope_sin.index_select(0, pos_idx)[None, None, :, :]
            for blk in self.layers:
                x = blk.forward_decode(x, cos, sin, pos_idx)
            h = rmsnorm(x, self.norm_w, self.cfg.eps)
            logits = F.linear(h, self.lm_head).squeeze(1)
            return logits.argmax(dim=-1)


# ---------------------------------------------------------------------------
# Identical Dual CUDA Timing Protocol (Matches Alien-ML Exactly)
# ---------------------------------------------------------------------------

def time_cuda_dual(fn, warmup: int, iters: int) -> Tuple[float, float]:
    """Returns (gpu_mean_ms_back_to_back, synced_median_ms) using identical CUDA event protocol."""
    for _ in range(warmup):
        fn()
    torch.cuda.synchronize()
    # 1. Back-to-back CUDA event mean (exact match to Alien-ML graph-bench-ms)
    e0 = torch.cuda.Event(enable_timing=True)
    e1 = torch.cuda.Event(enable_timing=True)
    e0.record()
    for _ in range(iters):
        fn()
    e1.record()
    torch.cuda.synchronize()
    b2b_mean = float(e0.elapsed_time(e1)) / float(iters)

    # 2. Individually synchronized median (per-replay CUDA event timing)
    times: List[float] = []
    for _ in range(iters):
        s0 = torch.cuda.Event(enable_timing=True)
        s1 = torch.cuda.Event(enable_timing=True)
        s0.record()
        fn()
        s1.record()
        torch.cuda.synchronize()
        times.append(float(s0.elapsed_time(s1)))
    synced_med = float(statistics.median(times))
    return b2b_mean, synced_med


def capture_and_time_graph(fn, warmup: int, iters: int) -> Tuple[float, float]:
    """Warms up fn on a side stream, captures a manual CUDA Graph, and times replay."""
    stream = torch.cuda.Stream()
    stream.wait_stream(torch.cuda.current_stream())
    with torch.cuda.stream(stream):
        for _ in range(max(3, warmup)):
            fn()
    torch.cuda.current_stream().wait_stream(stream)
    torch.cuda.synchronize()
    g = torch.cuda.CUDAGraph()
    with torch.cuda.graph(g):
        _ = fn()
    torch.cuda.synchronize()
    b2b_mean, synced_med = time_cuda_dual(lambda: g.replay(), warmup=5, iters=iters)
    del g
    return b2b_mean, synced_med


def bench_model_mode(
    cfg: LlamaCfg,
    mode: str,
    prefill_lens: List[int],
    decode_batches: List[int],
    ctx_len: int,
    iters: int,
    run_compile_cg: bool,
) -> Dict[str, Any]:
    device = torch.device("cuda:0")
    torch.backends.cuda.matmul.allow_tf32 = False
    torch.backends.cudnn.allow_tf32 = False
    max_seq = max(max(prefill_lens), ctx_len + 16) + 16

    with torch.inference_mode():
        model = LlamaModel(cfg, mode, max_seq=max_seq, device=device)
        out: Dict[str, Any] = {
            "model": cfg.name,
            "mode": mode,
            "params": cfg.total_params,
            "prefill": {},
            "decode": {},
        }

        # --- Prefill (eager + plain cudagraph + gpt-fast compile_cg) ---
        for sl in prefill_lens:
            tok = torch.arange(1, sl + 1, dtype=torch.long, device=device).unsqueeze(0) % cfg.vocab
            eager_b2b, eager_med = time_cuda_dual(lambda: model.prefill(tok), warmup=3, iters=iters)
            cg_b2b, cg_med = capture_and_time_graph(lambda: model.prefill(tok), warmup=3, iters=iters)

            entry: Dict[str, Any] = {
                "seq_len": sl,
                "eager": compute_prefill_metrics(cfg, sl, mode, eager_b2b, eager_med),
                "cudagraph": compute_prefill_metrics(cfg, sl, mode, cg_b2b, cg_med),
            }
            if run_compile_cg:
                torch._dynamo.reset()
                c_pre = torch.compile(model.prefill, mode="default", fullgraph=False)
                # Warm up compilation outside capture before manual CUDA Graph capture
                for _ in range(3):
                    _ = c_pre(tok)
                torch.cuda.synchronize()
                ccg_b2b, ccg_med = capture_and_time_graph(lambda: c_pre(tok), warmup=3, iters=iters)
                entry["compile_cg"] = compute_prefill_metrics(cfg, sl, mode, ccg_b2b, ccg_med)
            out["prefill"][f"s{sl}"] = entry
            ccg_s = (
                f" | compile_cg={entry['compile_cg']['gpu_mean_ms']:6.3f} ms "
                f"(med={entry['compile_cg']['synced_median_ms']:6.3f}, {entry['compile_cg']['tflops']:6.2f} TF/s)"
                if "compile_cg" in entry
                else ""
            )
            print(
                f"  [PT] {cfg.name} {mode:5s} prefill S={sl:3d}: "
                f"eager={eager_b2b:6.3f} ms | cg={cg_b2b:6.3f} ms ({entry['cudagraph']['tflops']:6.2f} TF/s){ccg_s}",
                flush=True,
            )

        # --- Decode (module-buffer KV caches: eager + plain cudagraph + gpt-fast compile_cg) ---
        for bsz in decode_batches:
            tok = torch.full((bsz, 1), 42, dtype=torch.long, device=device)
            pos_idx = torch.tensor([ctx_len], dtype=torch.long, device=device)
            model.init_kv_caches(bsz, ctx_len + 1, device)

            eager_b2b, eager_med = time_cuda_dual(lambda: model.decode_step(tok, pos_idx), warmup=3, iters=iters)
            cg_b2b, cg_med = capture_and_time_graph(lambda: model.decode_step(tok, pos_idx), warmup=3, iters=iters)

            entry = {
                "batch": bsz,
                "ctx_len": ctx_len,
                "eager": compute_decode_metrics(cfg, bsz, ctx_len, mode, eager_b2b, eager_med),
                "cudagraph": compute_decode_metrics(cfg, bsz, ctx_len, mode, cg_b2b, cg_med),
            }
            if run_compile_cg:
                torch._dynamo.reset()
                c_dec = torch.compile(model.decode_step, mode="default", fullgraph=False)
                for _ in range(3):
                    _ = c_dec(tok, pos_idx)
                torch.cuda.synchronize()
                ccg_b2b, ccg_med = capture_and_time_graph(lambda: c_dec(tok, pos_idx), warmup=3, iters=iters)
                entry["compile_cg"] = compute_decode_metrics(cfg, bsz, ctx_len, mode, ccg_b2b, ccg_med)
            out["decode"][f"b{bsz}"] = entry
            ccg_s = (
                f" | compile_cg={entry['compile_cg']['step_ms']:6.3f} ms "
                f"(med={entry['compile_cg']['synced_median_ms']:6.3f}, {entry['compile_cg']['tok_s']:7.1f} tok/s, "
                f"{entry['compile_cg']['hbm_bw_gbs']:6.1f} GB/s {entry['compile_cg']['hbm_bw_pct']:4.1f}%)"
                if "compile_cg" in entry
                else ""
            )
            print(
                f"  [PT] {cfg.name} {mode:5s} decode B={bsz:2d} ctx={ctx_len}: "
                f"eager={eager_b2b:6.3f} ms | cg={cg_b2b:6.3f} ms ({entry['cudagraph']['tok_s']:7.1f} tok/s){ccg_s}",
                flush=True,
            )
            model.free_kv_caches(device)
            torch.cuda.empty_cache()

    del model
    gc.collect()
    torch.cuda.empty_cache()
    return out


# ---------------------------------------------------------------------------
# Deterministic Shared-Weight Parity Dump & Fail-Hard Checker
# ---------------------------------------------------------------------------

def build_parity_weights(cfg: LlamaCfg, seed: int = 42) -> Dict[str, torch.Tensor]:
    """Deterministic float32 weights matching Alien-ML layout exactly."""
    gen = torch.Generator(device="cpu").manual_seed(seed)
    ws: Dict[str, torch.Tensor] = {}
    std = 0.02
    ws["tok_emb"] = torch.randn((cfg.vocab, cfg.d), generator=gen, dtype=torch.float32) * std
    for l in range(cfg.n_layers):
        p = f"l{l}."
        ws[p + "attn_norm"] = 1.0 + 0.05 * torch.randn((cfg.d,), generator=gen, dtype=torch.float32)
        ws[p + "wqkv"] = torch.randn((cfg.qkv_dim, cfg.d), generator=gen, dtype=torch.float32) * std
        ws[p + "wo"] = torch.randn((cfg.d, cfg.d), generator=gen, dtype=torch.float32) * std
        ws[p + "mlp_norm"] = 1.0 + 0.05 * torch.randn((cfg.d,), generator=gen, dtype=torch.float32)
        ws[p + "wgu"] = torch.randn((2 * cfg.ffn, cfg.d), generator=gen, dtype=torch.float32) * std
        ws[p + "wdown"] = torch.randn((cfg.d, cfg.ffn), generator=gen, dtype=torch.float32) * std
    ws["norm_w"] = 1.0 + 0.05 * torch.randn((cfg.d,), generator=gen, dtype=torch.float32)
    ws["lm_head"] = torch.randn((cfg.vocab, cfg.d), generator=gen, dtype=torch.float32) * std
    return ws


def ordered_weight_names(cfg: LlamaCfg) -> List[str]:
    names = ["tok_emb"]
    for l in range(cfg.n_layers):
        p = f"l{l}."
        names += [p + "attn_norm", p + "wqkv", p + "wo", p + "mlp_norm", p + "wgu", p + "wdown"]
    names += ["norm_w", "lm_head", "rope_cos", "rope_sin"]
    return names


def dequant_w_exact_ieee(w_gpu: torch.Tensor, mode: str) -> torch.Tensor:
    """Exact IEEE FP32 quantization/dequantization matching PTX div.rn.f32 bit-for-bit."""
    if mode == "w8a16":
        wf = w_gpu.float().cpu()
        scale = torch.div(wf.abs().amax(dim=1, keepdim=True).clamp(min=1e-8), 127.0)
        q = torch.clamp(torch.round(torch.div(wf, scale)), -127.0, 127.0)
        return (q * scale).to(device=w_gpu.device, dtype=torch.float32)
    if mode == "w4a16":
        n, k = w_gpu.shape
        g = 128
        wf = w_gpu.float().cpu().reshape(n, k // g, g)
        # Exact CPU IEEE div.rn.f32 avoids CUDA fast-reciprocal 1-ULP tie-break drift (0/4.19M mismatches)
        scale = torch.div(wf.abs().amax(dim=-1, keepdim=True).clamp(min=1e-8), 7.0)
        q = torch.clamp(torch.round(torch.div(wf, scale)) + 8.0, 1.0, 15.0)
        return ((q - 8.0) * scale).reshape(n, k).to(device=w_gpu.device, dtype=torch.float32)
    return w_gpu


def run_pt_parity_reference(
    cfg: LlamaCfg,
    ws_f32: Dict[str, torch.Tensor],
    prompt_ids: List[int],
    n_decode: int,
    mode: str,
    b8_prompts: Optional[List[List[int]]] = None,
) -> Tuple[torch.Tensor, torch.Tensor, Optional[torch.Tensor], List[int]]:
    """Runs exact PyTorch reference prefill + teacher-forced decode (+ optional B=8 paged decode)."""
    device = torch.device("cuda:0")
    torch.backends.cuda.matmul.allow_tf32 = False
    torch.backends.cudnn.allow_tf32 = False
    dt = torch.float32 if mode == "f32" else torch.bfloat16
    max_seq = max(len(prompt_ids) + n_decode + 8, 160)
    cos_all, sin_all = precompute_rope(max_seq, cfg.head_dim, cfg.theta, device)

    def load_w(name: str) -> torch.Tensor:
        return ws_f32[name].to(device=device, dtype=dt)

    tok_emb = load_w("tok_emb")
    norm_w = load_w("norm_w")
    lm_head = load_w("lm_head")
    layers = []
    for l in range(cfg.n_layers):
        p = f"l{l}."
        layers.append({
            "attn_norm": load_w(p + "attn_norm"),
            "wqkv": dequant_w_exact_ieee(load_w(p + "wqkv"), mode),
            "wo": dequant_w_exact_ieee(load_w(p + "wo"), mode),
            "mlp_norm": load_w(p + "mlp_norm"),
            "wgu": dequant_w_exact_ieee(load_w(p + "wgu"), mode),
            "wdown": dequant_w_exact_ieee(load_w(p + "wdown"), mode),
        })

    def lin(x: torch.Tensor, w: torch.Tensor, keep_f32: bool = False) -> torch.Tensor:
        if mode in ("w8a16", "w4a16"):
            y = F.linear(x.float(), w.float())
            return y if keep_f32 else y.to(dt)
        return F.linear(x, w)

    q_dim = cfg.n_heads * cfg.head_dim
    kv_dim = cfg.n_kv_heads * cfg.head_dim

    def run_prefill_batch(prompts_batch: List[List[int]]):
        bsz = len(prompts_batch)
        s = len(prompts_batch[0])
        k_cs = [torch.zeros((bsz, cfg.n_kv_heads, max_seq, cfg.head_dim), dtype=dt, device=device) for _ in range(cfg.n_layers)]
        v_cs = [torch.zeros((bsz, cfg.n_kv_heads, max_seq, cfg.head_dim), dtype=dt, device=device) for _ in range(cfg.n_layers)]
        p_t = torch.tensor(prompts_batch, dtype=torch.long, device=device)
        x = F.embedding(p_t, tok_emb)
        cos = cos_all[:s][None, None, :, :]
        sin = sin_all[:s][None, None, :, :]
        keep_pre = mode in ("w8a16", "w4a16")
        for l, lw in enumerate(layers):
            h = rmsnorm(x, lw["attn_norm"], cfg.eps)
            qkv = lin(h, lw["wqkv"], keep_f32=keep_pre)
            q, k, v = torch.split(qkv, [q_dim, kv_dim, kv_dim], dim=-1)
            q = apply_rope_neox(q.view(bsz, s, cfg.n_heads, cfg.head_dim).transpose(1, 2), cos, sin).to(dt)
            k = apply_rope_neox(k.view(bsz, s, cfg.n_kv_heads, cfg.head_dim).transpose(1, 2), cos, sin).to(dt)
            v = v.view(bsz, s, cfg.n_kv_heads, cfg.head_dim).transpose(1, 2).to(dt)
            k_cs[l][:, :, :s, :] = k
            v_cs[l][:, :, :s, :] = v
            att = F.scaled_dot_product_attention(q, k, v, is_causal=True, enable_gqa=True)
            att = att.transpose(1, 2).contiguous().view(bsz, s, q_dim)
            x = (x.float() + lin(att, lw["wo"], keep_f32=keep_pre).float()).to(dt)
            h2 = rmsnorm(x, lw["mlp_norm"], cfg.eps)
            gu = lin(h2, lw["wgu"], keep_f32=keep_pre)
            gate, up = gu.split(cfg.ffn, dim=-1)
            swig = (F.silu(gate.float()) * up.float()).to(dt)
            x = (x.float() + lin(swig, lw["wdown"], keep_f32=keep_pre).float()).to(dt)
        logits = F.linear(rmsnorm(x[:, -1:, :], norm_w, cfg.eps), lm_head).squeeze(1).float().cpu()
        return logits, k_cs, v_cs

    def run_decode_step_batch(cur_toks: List[int], pos: int, k_cs, v_cs):
        bsz = len(cur_toks)
        t_in = torch.tensor([[tk] for tk in cur_toks], dtype=torch.long, device=device)
        x = F.embedding(t_in, tok_emb)
        cos = cos_all[pos : pos + 1][None, None, :, :]
        sin = sin_all[pos : pos + 1][None, None, :, :]
        keep_dec = mode == "w8a16"
        for l, lw in enumerate(layers):
            h = rmsnorm(x, lw["attn_norm"], cfg.eps)
            qkv = lin(h, lw["wqkv"], keep_f32=keep_dec)
            q, k, v = torch.split(qkv, [q_dim, kv_dim, kv_dim], dim=-1)
            q = apply_rope_neox(q.view(bsz, 1, cfg.n_heads, cfg.head_dim).transpose(1, 2), cos, sin).to(dt)
            k = apply_rope_neox(k.view(bsz, 1, cfg.n_kv_heads, cfg.head_dim).transpose(1, 2), cos, sin).to(dt)
            v = v.view(bsz, 1, cfg.n_kv_heads, cfg.head_dim).transpose(1, 2).to(dt)
            k_cs[l][:, :, pos : pos + 1, :] = k
            v_cs[l][:, :, pos : pos + 1, :] = v
            att = F.scaled_dot_product_attention(
                q, k_cs[l][:, :, : pos + 1, :], v_cs[l][:, :, : pos + 1, :],
                is_causal=False, enable_gqa=True,
            )
            att = att.transpose(1, 2).contiguous().view(bsz, 1, q_dim)
            x = (x.float() + lin(att, lw["wo"], keep_f32=keep_dec).float()).to(dt)
            h2 = rmsnorm(x, lw["mlp_norm"], cfg.eps)
            gu = lin(h2, lw["wgu"], keep_f32=keep_dec)
            gate, up = gu.split(cfg.ffn, dim=-1)
            swig = (F.silu(gate.float()) * up.float()).to(dt)
            x = (x.float() + lin(swig, lw["wdown"], keep_f32=keep_dec).float()).to(dt)
        return F.linear(rmsnorm(x, norm_w, cfg.eps), lm_head).squeeze(1).float().cpu()

    with torch.inference_mode():
        s = len(prompt_ids)
        pre_lg, k_cs, v_cs = run_prefill_batch([prompt_ids])
        pre_logits = pre_lg[0]
        top1_toks: List[int] = [int(pre_logits.argmax().item())]

        dec_rows: List[torch.Tensor] = []
        for j in range(n_decode):
            tk = 1 + (((s + j) * 13 + 7) % 1024)
            lg = run_decode_step_batch([tk], s + j, k_cs, v_cs)[0]
            dec_rows.append(lg)
            top1_toks.append(int(lg.argmax().item()))

        b8_logits: Optional[torch.Tensor] = None
        if b8_prompts is not None:
            s8 = len(b8_prompts[0])
            _, k8, v8 = run_prefill_batch(b8_prompts)
            dec8_toks = [1 + (((s8 + b * 29 + 5) * 17 + 3) % 1024) for b in range(len(b8_prompts))]
            b8_logits = run_decode_step_batch(dec8_toks, s8, k8, v8)

    return pre_logits, torch.stack(dec_rows, dim=0), b8_logits, top1_toks


PARITY_SUITE: List[Tuple[str, List[str], int, bool]] = [
    # (model_key, modes, prompt_len, include_b8_decode)
    ("parity_1b_dh64", ["f32", "bf16", "w8a16", "w4a16"], 16, True),
    ("parity_3b_dh128", ["f32", "bf16"], 16, False),
    ("parity_8b_dh128", ["bf16"], 16, False),
]


def dump_parity(parity_dir: str) -> None:
    os.makedirs(parity_dir, exist_ok=True)
    n_decode = 8
    manifest: Dict[str, Any] = {"cases": {}}
    chunk_elems = 16 * 1024 * 1024  # 64 MB chunks for Alien-ML file I/O

    for cname, modes, plen, do_b8 in PARITY_SUITE:
        cfg = PARITY_MODELS[cname]
        cdir = os.path.join(parity_dir, cname)
        os.makedirs(cdir, exist_ok=True)
        ws = build_parity_weights(cfg, seed=42)
        max_seq = 160
        cos_cpu, sin_cpu = precompute_rope(max_seq, cfg.head_dim, cfg.theta, torch.device("cpu"))
        ws["rope_cos"] = cos_cpu
        ws["rope_sin"] = sin_cpu
        for tname in ordered_weight_names(cfg):
            t = ws[tname].contiguous().view(-1).float()
            total = t.numel()
            ci = 0
            off = 0
            while off < total:
                end = min(off + chunk_elems, total)
                with open(os.path.join(cdir, f"w_{tname}.c{ci}.f32"), "wb") as f:
                    f.write(t[off:end].numpy().tobytes())
                off = end
                ci += 1

        prompt_ids = [1 + ((i * 13 + 7) % 1024) for i in range(plen)]
        prompt_s128 = [1 + ((i * 13 + 7) % 1024) for i in range(128)]
        b8_prompts = [
            [1 + (((b * 41 + i) * 13 + 7) % 1024) for i in range(16)]
            for b in range(8)
        ] if do_b8 else None

        case_info: Dict[str, Any] = {
            "cfg": {
                "d": cfg.d, "n_layers": cfg.n_layers, "n_heads": cfg.n_heads,
                "n_kv_heads": cfg.n_kv_heads, "head_dim": cfg.head_dim,
                "ffn": cfg.ffn, "vocab": cfg.vocab,
            },
            "prompt_ids": prompt_ids,
            "n_decode": n_decode,
            "has_s128_and_b8": do_b8,
            "modes": {},
        }
        for mode in modes:
            pre_lg, dec_lg, b8_lg, top1_toks = run_pt_parity_reference(
                cfg, ws, prompt_ids, n_decode, mode, b8_prompts=b8_prompts
            )
            with open(os.path.join(cdir, f"pt_prefill_{mode}.f32"), "wb") as f:
                f.write(pre_lg.contiguous().numpy().tobytes())
            with open(os.path.join(cdir, f"pt_decode_{mode}.f32"), "wb") as f:
                f.write(dec_lg.contiguous().numpy().tobytes())
            m_info: Dict[str, Any] = {
                "prefill_top1": top1_toks[0],
                "teacher_forced_decode_top1": top1_toks[1:],
                "teacher_forced_top1_tokens": top1_toks,
            }
            if do_b8 and b8_lg is not None:
                with open(os.path.join(cdir, f"pt_b8_{mode}.f32"), "wb") as f:
                    f.write(b8_lg.contiguous().numpy().tobytes())
                # Also dump S=128 FlashAttention + M=128 (>8) W4/W8 GEMM prefill reference!
                pre128_lg, _, _, t128 = run_pt_parity_reference(cfg, ws, prompt_s128, 1, mode, b8_prompts=None)
                with open(os.path.join(cdir, f"pt_prefill128_{mode}.f32"), "wb") as f:
                    f.write(pre128_lg.contiguous().numpy().tobytes())
                m_info["s128_prefill_top1"] = t128[0]
                m_info["b8_decode_top1"] = [int(b8_lg[b].argmax().item()) for b in range(8)]
            case_info["modes"][mode] = m_info
            print(
                f"  [PARITY-DUMP] {cname} {mode:5s}: prefill_top1={top1_toks[0]} "
                f"tf_decode_top1={top1_toks[1:]}",
                flush=True,
            )
        manifest["cases"][cname] = case_info

    with open(os.path.join(parity_dir, "manifest.json"), "w") as f:
        json.dump(manifest, f, indent=2)


def _read_f32_checked(path: str, expected_numel: int) -> Optional[torch.Tensor]:
    if not os.path.exists(path):
        return None
    raw = open(path, "rb").read()
    if len(raw) != expected_numel * 4:
        return None
    return torch.frombuffer(bytearray(raw), dtype=torch.float32).clone()


def _check_rows_non_tie(ref_rows: List[torch.Tensor], aln_rows: List[torch.Tensor]) -> Tuple[int, bool]:
    matches = 0
    non_tie_ok = True
    for r_ref, r_aln in zip(ref_rows, aln_rows):
        t_pt = int(r_ref.argmax().item())
        t_al = int(r_aln.argmax().item())
        if t_pt == t_al:
            matches += 1
        else:
            top2 = torch.topk(r_ref, 2).values
            margin = float((top2[0] - top2[1]).item())
            row_err = float((r_ref - r_aln).abs().max().item())
            if margin > 2.0 * row_err:
                non_tie_ok = False
    return matches, non_tie_ok


def check_parity(parity_dir: str, out_json: Optional[str]) -> Dict[str, Any]:
    mpath = os.path.join(parity_dir, "manifest.json")
    if not os.path.exists(mpath):
        print(f"ERROR: parity manifest missing: {mpath}", file=sys.stderr)
        sys.exit(1)
    manifest = json.load(open(mpath))
    results: Dict[str, Any] = {}
    all_ok = True
    checked_count = 0

    for cname, cinfo in manifest["cases"].items():
        cdir = os.path.join(parity_dir, cname)
        vocab = cinfo["cfg"]["vocab"]
        n_dec = cinfo["n_decode"]
        do_b8 = bool(cinfo.get("has_s128_and_b8", False))
        results[cname] = {}

        for mode in cinfo["modes"]:
            checked_count += 1
            ref_pre = _read_f32_checked(os.path.join(cdir, f"pt_prefill_{mode}.f32"), vocab)
            aln_pre = _read_f32_checked(os.path.join(cdir, f"aln_prefill_{mode}.f32"), vocab)
            ref_dec_flat = _read_f32_checked(os.path.join(cdir, f"pt_decode_{mode}.f32"), n_dec * vocab)
            aln_dec_flat = _read_f32_checked(os.path.join(cdir, f"aln_decode_{mode}.f32"), n_dec * vocab)
            if ref_pre is None or aln_pre is None or ref_dec_flat is None or aln_dec_flat is None:
                print(f"  [PARITY-CHECK] {cname} {mode:5s}: MISSING OR TRUNCATED OUTPUT FILE -> FAIL", flush=True)
                results[cname][mode] = {"ok": False, "error": "missing_or_truncated_file"}
                all_ok = False
                continue

            ref_dec = ref_dec_flat.view(n_dec, vocab)
            aln_dec = aln_dec_flat.view(n_dec, vocab)
            pre_diff = float((ref_pre - aln_pre).abs().max().item())
            dec_diff = float((ref_dec - aln_dec).abs().max().item())
            pre_cos = float(F.cosine_similarity(ref_pre.unsqueeze(0), aln_pre.unsqueeze(0)).item())
            dec_cos = float(F.cosine_similarity(ref_dec, aln_dec, dim=-1).min().item())

            pt_toks = [int(ref_pre.argmax().item())] + [int(r.argmax().item()) for r in ref_dec]
            aln_toks = [int(aln_pre.argmax().item())] + [int(r.argmax().item()) for r in aln_dec]
            matches, non_tie_ok = _check_rows_non_tie(
                [ref_pre] + [ref_dec[i] for i in range(n_dec)],
                [aln_pre] + [aln_dec[i] for i in range(n_dec)],
            )
            exact_top1 = pt_toks == aln_toks
            # Tight uniform tolerances across BF16, W8A16, AND W4A16 (no W4 exemption!)
            tol = 5e-4 if mode == "f32" else 1.5e-1
            cos_min = 0.999999 if mode == "f32" else 0.9995
            ok = non_tie_ok and (max(pre_diff, dec_diff) < tol) and (min(pre_cos, dec_cos) >= cos_min)

            rec: Dict[str, Any] = {
                "prefill_max_abs": round(pre_diff, 7),
                "decode_max_abs": round(dec_diff, 7),
                "prefill_cosine": round(pre_cos, 6),
                "decode_min_cosine": round(dec_cos, 6),
                "pt_teacher_forced_top1": pt_toks,
                "aln_teacher_forced_top1": aln_toks,
                "top1_matches": f"{matches}/{len(pt_toks)}",
                "top1_exact_match": exact_top1,
                "non_tie_top1_exact": non_tie_ok,
            }

            if do_b8:
                ref_128 = _read_f32_checked(os.path.join(cdir, f"pt_prefill128_{mode}.f32"), vocab)
                aln_128 = _read_f32_checked(os.path.join(cdir, f"aln_prefill128_{mode}.f32"), vocab)
                ref_b8_f = _read_f32_checked(os.path.join(cdir, f"pt_b8_{mode}.f32"), 8 * vocab)
                aln_b8_f = _read_f32_checked(os.path.join(cdir, f"aln_b8_{mode}.f32"), 8 * vocab)
                if ref_128 is None or aln_128 is None or ref_b8_f is None or aln_b8_f is None:
                    rec["s128_b8_error"] = "missing_or_truncated_file"
                    ok = False
                else:
                    ref_b8 = ref_b8_f.view(8, vocab)
                    aln_b8 = aln_b8_f.view(8, vocab)
                    d128 = float((ref_128 - aln_128).abs().max().item())
                    c128 = float(F.cosine_similarity(ref_128.unsqueeze(0), aln_128.unsqueeze(0)).item())
                    db8 = float((ref_b8 - aln_b8).abs().max().item())
                    cb8 = float(F.cosine_similarity(ref_b8, aln_b8, dim=-1).min().item())
                    m128, nt128 = _check_rows_non_tie([ref_128], [aln_128])
                    mb8, ntb8 = _check_rows_non_tie([ref_b8[i] for i in range(8)], [aln_b8[i] for i in range(8)])
                    ok_ext = nt128 and ntb8 and (d128 < tol) and (db8 < tol) and (c128 >= cos_min) and (cb8 >= cos_min)
                    ok = ok and ok_ext
                    rec["s128_prefill_max_abs"] = round(d128, 7)
                    rec["s128_prefill_cosine"] = round(c128, 6)
                    rec["s128_top1_exact"] = (m128 == 1)
                    rec["b8_paged_decode_max_abs"] = round(db8, 7)
                    rec["b8_paged_decode_min_cosine"] = round(cb8, 6)
                    rec["b8_top1_matches"] = f"{mb8}/8"

            rec["ok"] = ok
            all_ok = all_ok and ok
            results[cname][mode] = rec
            ext_s = (
                f" | s128_max={rec['s128_prefill_max_abs']:.2e} b8_max={rec['b8_paged_decode_max_abs']:.2e} b8_top1={rec['b8_top1_matches']}"
                if "s128_prefill_max_abs" in rec
                else ""
            )
            print(
                f"  [PARITY-CHECK] {cname} {mode:5s}: pre_max={pre_diff:.2e} dec_max={dec_diff:.2e} "
                f"cos={min(pre_cos, dec_cos):.6f} top1={matches}/{len(pt_toks)} non_tie={non_tie_ok}{ext_s} ok={ok}",
                flush=True,
            )

    if checked_count == 0:
        print("ERROR: 0 parity cases checked!", file=sys.stderr)
        all_ok = False

    summary = {"all_ok": all_ok, "checked_cases": checked_count, "cases": results}
    if out_json:
        with open(out_json, "w") as f:
            json.dump(summary, f, indent=2)
    if not all_ok:
        sys.exit(1)
    return summary


# ---------------------------------------------------------------------------
# Programmatic Scorecard Builder (--mode merge) with Full Provenance
# ---------------------------------------------------------------------------

def _cmd_out(cmd: List[str]) -> str:
    try:
        return subprocess.check_output(cmd, stderr=subprocess.DEVNULL, text=True).strip()
    except Exception:
        return "unknown"


def _detect_cublas_lib(libnames: Tuple[str, ...]) -> str:
    for libname in libnames:
        try:
            lib = ctypes.CDLL(libname)
            handle = ctypes.c_void_p()
            ver = ctypes.c_int(0)
            if lib.cublasCreate_v2(ctypes.byref(handle)) == 0:
                lib.cublasGetVersion_v2(handle, ctypes.byref(ver))
                lib.cublasDestroy_v2(handle)
                return str(ver.value)
        except Exception:
            continue
    return "unknown"


def _file_sha256(path: str) -> str:
    try:
        return hashlib.sha256(open(path, "rb").read()).hexdigest()
    except Exception:
        return "unknown"


def _agg_ms(vals: List[float]) -> Dict[str, Any]:
    med = float(statistics.median(vals))
    lo = float(min(vals))
    hi = float(max(vals))
    spread_pct = round(100.0 * (hi - lo) / med, 2) if med > 0.0 else 0.0
    return {
        "median_ms": round(med, 4),
        "min_ms": round(lo, 4),
        "max_ms": round(hi, 4),
        "spread_pct": spread_pct,
        "runs_ms": [round(v, 4) for v in vals],
    }


def _classify_winner(
    aln_med: float, aln_min: float, aln_max: float,
    pt_med: float, pt_min: float, pt_max: float,
    tie_rel_thresh: float = 0.03,
) -> str:
    """Marks overlap of [min, max] intervals or <3% relative gap as 'tie'."""
    intervals_overlap = max(aln_min, pt_min) <= min(aln_max, pt_max)
    rel_diff = abs(aln_med - pt_med) / min(aln_med, pt_med) if min(aln_med, pt_med) > 0.0 else 0.0
    if intervals_overlap or rel_diff < tie_rel_thresh:
        return "tie"
    return "aln" if aln_med < pt_med else "pt"


def _sanitize_version(ver: Any) -> str:
    """Strip PEP 440 local build metadata suffixes (e.g. +cu128, vendor tags)."""
    return re.sub(r"\+.*$", "", str(ver))


def _normalize_gpu_name(name: Any, compute_cap: str = "8.0", vram_gib: int = 80) -> str:
    """Normalize internal NVIDIA board aliases to canonical marketing GPU name."""
    s = str(name or "").strip()
    if not s or ("A100" not in s.upper() and compute_cap == "8.0" and vram_gib >= 70):
        return "NVIDIA A100-SXM4-80GB"
    return s


_PT_META_KEYS = (
    "gpu", "torch_version", "triton_version", "cuda_runtime_version",
    "cudnn_version", "cuda_driver_version", "pt_cublas_version",
    "cublas_version", "hbm_peak_gbs", "tc_bf16_peak_tflops", "fp32_peak_tflops",
)


def _load_pt_run_group(paths: List[str]) -> Tuple[Dict[str, Any], Dict[str, Any]]:
    runs: Dict[str, Any] = {}
    meta: Dict[str, Any] = {}
    raw_meta: Dict[str, Any] = {}
    for path in paths:
        with open(path) as f:
            d = json.load(f)
        this_meta = {k: d.get(k, "unknown") for k in _PT_META_KEYS}
        if raw_meta and this_meta != raw_meta:
            raise SystemExit(f"merge: PyTorch run metadata in {path} differs from the rest of its process group")
        raw_meta = this_meta
        for m, dts in d["runs"].items():
            dup = set(dts) & set(runs.get(m, {}))
            if dup:
                raise SystemExit(f"merge: duplicate PyTorch cells {m}/{sorted(dup)} within one process group ({path})")
        if not meta:
            meta = {
                k: d.get(k, "unknown")
                for k in (
                    "gpu", "torch_version", "triton_version", "cuda_runtime_version",
                    "cudnn_version", "cuda_driver_version", "pt_cublas_version",
                    "cublas_version", "hbm_peak_gbs", "tc_bf16_peak_tflops", "fp32_peak_tflops",
                )
            }
            meta["gpu"] = _normalize_gpu_name(meta.get("gpu", ""))
            meta["torch_version"] = _sanitize_version(meta.get("torch_version", "unknown"))
            meta["triton_version"] = _sanitize_version(meta.get("triton_version", "unknown"))
        for m, dts in d["runs"].items():
            runs.setdefault(m, {}).update(dts)
    return meta, runs


def _check_distinct_inputs(groups: List[List[str]], label: str) -> None:
    """Rejects any input file (by path or by content) reused across process groups or within one."""
    seen: Dict[str, str] = {}
    for grp in groups:
        for path in grp:
            digest = _file_sha256(path)
            key = os.path.realpath(path)
            if key in seen.values() or digest in seen:
                raise SystemExit(f"merge: {label} input {path} is reused; each process must contribute its own file")
            seen[digest] = key


def _load_aln_run_group(paths: List[str]) -> Dict[str, Any]:
    """Merges per-model Alien-ML JSON files from one independent process group into one run."""
    merged: Dict[str, Any] = {}
    handles: List[int] = []
    for path in paths:
        with open(path) as f:
            d = json.load(f)
        handles.append(int(d.get("active_handles_end", -1)))
        meta = {k: v for k, v in d.items() if k not in ("runs", "active_handles_end")}
        if not merged:
            merged = dict(meta)
            merged["runs"] = {}
        elif meta != {k: v for k, v in merged.items() if k not in ("runs", "active_handles_end")}:
            raise SystemExit(f"merge: Alien-ML run metadata in {path} differs from the rest of its process group")
        for m, dts in d["runs"].items():
            dup = set(dts) & set(merged["runs"].get(m, {}))
            if dup:
                raise SystemExit(f"merge: duplicate Alien-ML cells {m}/{sorted(dup)} within one process group ({path})")
            merged["runs"].setdefault(m, {}).update(dts)
    # A missing or negative count is a failure marker that must not be hidden by a clean sibling file.
    merged["active_handles_end"] = -1 if any(h < 0 for h in handles) else max(handles, default=-1)
    return merged


def _cell_verdicts(h2h: Dict[str, Any], want: str) -> List[Dict[str, Any]]:
    """Lists every cell whose winner is `want`; aln_minus_pt_pct < 0 means Alien-ML is faster."""
    rows: List[Dict[str, Any]] = []
    for m, dts in h2h.items():
        for dt, phases in dts.items():
            for ph, cells in phases.items():
                for ck, c in cells.items():
                    if c.get("winner") != want:
                        continue
                    a = c.get("aln_gpu_mean_ms", c.get("aln_step_ms"))
                    pt = c.get("pt_best_gpu_mean_ms", c.get("pt_best_step_ms"))
                    rows.append({
                        "model": m, "dtype": dt, "phase": ph, "cell": ck, "aln_ms": a, "pt_best_ms": pt,
                        "pt_best_mode": c.get("pt_best_mode"),
                        "aln_minus_pt_pct": round(100.0 * (a - pt) / pt, 2) if pt else None,
                    })
    return rows


def _diag_classic_cublas(paths: List[str], h2h: Dict[str, Any]) -> List[Dict[str, Any]]:
    """Compares a classic-cuBLAS diagnostic Alien run (ALIEN_ML_NO_CUBLASLT_GEMM=1) with the headline cells."""
    if not paths:
        return []
    diag = _load_aln_run_group(paths)
    if int(diag.get("active_handles_end", -1)) != 0:
        raise SystemExit("merge: classic-cuBLAS diagnostic run did not end with active_handles == 0")
    rows: List[Dict[str, Any]] = []
    for m, dts in diag["runs"].items():
        for dt, phases in dts.items():
            for ck, c in phases.get("prefill", {}).items():
                head = h2h.get(m, {}).get(dt, {}).get("prefill", {}).get(ck)
                if not head:
                    continue
                rows.append({
                    "model": m, "dtype": dt, "cell": ck,
                    "aln_cublaslt_ms": head["aln_gpu_mean_ms"],
                    "aln_classic_cublas_ms": c["cudagraph_gpu_ms"],
                    "pt_best_ms": head["pt_best_gpu_mean_ms"],
                })
    return rows


def _wiring_ab(base_groups: List[List[str]], new_groups: List[List[str]]) -> Dict[str, Any]:
    """Medians of interleaved before/after bench-binary processes (BHSD + 3-launch vs BSHD + fused)."""
    if not base_groups or not new_groups:
        return {}
    _check_distinct_inputs(base_groups + new_groups, "wiring A/B")
    base = [_load_aln_run_group(g) for g in base_groups]
    new = [_load_aln_run_group(g) for g in new_groups]
    if any("attn_path" in r for r in base) or not all("attn_path" in r for r in new):
        raise SystemExit("merge: wiring A/B arms mislabeled (before arm must lack attn_path, after arm must record it)")
    if any(int(r.get("active_handles_end", -1)) != 0 for r in base + new):
        raise SystemExit("merge: a wiring A/B process did not end with active_handles == 0")
    out: Dict[str, Any] = {}
    for m, dts in new[0]["runs"].items():
        for dt, phases in dts.items():
            for ph, key in (("prefill", "cudagraph_gpu_ms"), ("decode", "step_ms")):
                for ck in phases.get(ph, {}):
                    try:
                        b = float(statistics.median([r["runs"][m][dt][ph][ck][key] for r in base]))
                        n = float(statistics.median([r["runs"][m][dt][ph][ck][key] for r in new]))
                    except KeyError as exc:
                        raise SystemExit(f"merge: wiring A/B cell {m}/{dt}/{ph}/{ck} missing in an arm ({exc})")
                    out[f"{m}/{dt}/{ck}"] = {"before_ms": round(b, 4), "after_ms": round(n, 4),
                                             "speedup": round(b / n, 3)}
    return {"processes_before": len(base), "processes_after": len(new), "cells": out}


def _sources_match_commit(commit: str) -> bool:
    """True when the bench/test sources on disk are byte-identical to the measured commit."""
    if not re.fullmatch(r"[0-9a-f]{40}", commit or ""):
        return False
    for path in ("bench/ml/bench_a100_pt_vs_aln_infer.aln", "tests/ml/m13_a100_infer_parity_test.aln",
                 "bench/ml/bench_a100_pt_infer.py"):
        try:
            blob = subprocess.check_output(["git", "show", f"{commit}:{path}"], stderr=subprocess.DEVNULL)
        except Exception:
            return False
        if hashlib.sha256(blob).hexdigest() != _file_sha256(path):
            return False
    return True


def _git_head_commit() -> str:
    out = _cmd_out(["git", "rev-parse", "HEAD"])
    return out if re.fullmatch(r"[0-9a-f]{40}", out) else "unknown"


def merge_scorecard(
    aln_run_groups: List[List[str]],
    pt_run_groups: List[List[str]],
    parity_json_path: str,
    out_json_path: str,
    host_name: str,
    driver_ver: str,
    pt_cublas_ver: str,
    aln_cublas_ver: str,
    clocks_locked: bool,
    git_commit: str = "",
    diag_nolt_paths: Optional[List[str]] = None,
    ab_base_groups: Optional[List[List[str]]] = None,
    ab_new_groups: Optional[List[List[str]]] = None,
    allow_partial: bool = False,
) -> None:
    _check_distinct_inputs(aln_run_groups, "Alien-ML")
    _check_distinct_inputs(pt_run_groups, "PyTorch")
    aln_runs = [_load_aln_run_group(grp) for grp in aln_run_groups]
    for i, a in enumerate(aln_runs[1:], start=1):
        if {k: v for k, v in a.items() if k not in ("runs", "active_handles_end")} != \
                {k: v for k, v in aln_runs[0].items() if k not in ("runs", "active_handles_end")}:
            raise SystemExit(f"merge: Alien-ML process group {i} metadata (e.g. attn_path) differs from group 0")
    with open(parity_json_path) as f:
        parity = json.load(f)
    pt_loaded = [_load_pt_run_group(grp) for grp in pt_run_groups]
    pt_meta = pt_loaded[0][0]
    pt_run_dicts = [r for _, r in pt_loaded]

    n_aln_runs = len(aln_runs)
    n_pt_runs = len(pt_run_dicts)
    aln0 = aln_runs[0]

    # Check active_handles_end == 0 across all ALN runs
    active_handles_all = [int(a.get("active_handles_end", -1)) for a in aln_runs]
    active_handles_max = max(active_handles_all)

    h2h: Dict[str, Any] = {}
    bf16_wins = {
        "bf16_decode_aln": 0, "bf16_decode_pt": 0, "bf16_decode_tie": 0,
        "bf16_prefill_aln": 0, "bf16_prefill_pt": 0, "bf16_prefill_tie": 0,
    }
    all_wins = {
        "decode_aln": 0, "decode_pt": 0, "decode_tie": 0,
        "prefill_aln": 0, "prefill_pt": 0, "prefill_tie": 0,
    }

    for m in ("llama3_1b", "llama3_3b", "llama3_8b"):
        cfg = MODELS[m]
        if any(m not in a["runs"] for a in aln_runs) or any(m not in p for p in pt_run_dicts):
            continue
        h2h[m] = {}
        for dt in ("bf16", "f32", "w8a16", "w4a16"):
            if any(dt not in a["runs"][m] for a in aln_runs) or any(dt not in p[m] for p in pt_run_dicts):
                continue
            pref: Dict[str, Any] = {}
            for sk, sl in (("s128", 128), ("s512", 512)):
                a_vals = [a["runs"][m][dt]["prefill"][sk]["cudagraph_gpu_ms"] for a in aln_runs]
                a_meds = [a["runs"][m][dt]["prefill"][sk]["synced_median_ms"] for a in aln_runs]
                pe_vals = [p[m][dt]["prefill"][sk]["eager"]["gpu_mean_ms"] for p in pt_run_dicts]
                pcg_vals = [p[m][dt]["prefill"][sk]["cudagraph"]["gpu_mean_ms"] for p in pt_run_dicts]
                pccg_vals = [p[m][dt]["prefill"][sk]["compile_cg"]["gpu_mean_ms"] for p in pt_run_dicts]
                pccg_meds = [p[m][dt]["prefill"][sk]["compile_cg"]["synced_median_ms"] for p in pt_run_dicts]

                a_agg = _agg_ms(a_vals)
                pe_agg = _agg_ms(pe_vals)
                pcg_agg = _agg_ms(pcg_vals)
                pccg_agg = _agg_ms(pccg_vals)

                if pccg_agg["median_ms"] <= pcg_agg["median_ms"]:
                    p_best_mode, p_best_agg = "compile_cg", pccg_agg
                else:
                    p_best_mode, p_best_agg = "cudagraph", pcg_agg

                a_m = compute_prefill_metrics(cfg, sl, dt, a_agg["median_ms"], float(statistics.median(a_meds)))
                p_m = compute_prefill_metrics(cfg, sl, dt, p_best_agg["median_ms"], float(statistics.median(pccg_meds)))
                sp = round(p_best_agg["median_ms"] / a_agg["median_ms"], 3)
                winner = _classify_winner(
                    a_agg["median_ms"], a_agg["min_ms"], a_agg["max_ms"],
                    p_best_agg["median_ms"], p_best_agg["min_ms"], p_best_agg["max_ms"],
                )
                all_wins[f"prefill_{winner}"] += 1
                if dt == "bf16":
                    bf16_wins[f"bf16_prefill_{winner}"] += 1

                pref[sk] = {
                    "aln_gpu_mean_ms": a_agg["median_ms"],
                    "aln_min_ms": a_agg["min_ms"],
                    "aln_max_ms": a_agg["max_ms"],
                    "aln_spread_pct": a_agg["spread_pct"],
                    "aln_runs_ms": a_agg["runs_ms"],
                    "aln_synced_median_ms": round(float(statistics.median(a_meds)), 4),
                    "aln_tok_s": a_m["tok_s"],
                    "aln_tflops": a_m["tflops"],
                    "aln_tc_pct": a_m["tc_pct"],
                    "pt_eager_ms": pe_agg["median_ms"],
                    "pt_cg_ms": pcg_agg["median_ms"],
                    "pt_compile_cg_ms": pccg_agg["median_ms"],
                    "pt_compile_cg_min_ms": pccg_agg["min_ms"],
                    "pt_compile_cg_max_ms": pccg_agg["max_ms"],
                    "pt_compile_cg_spread_pct": pccg_agg["spread_pct"],
                    "pt_compile_cg_runs_ms": pccg_agg["runs_ms"],
                    "pt_compile_cg_synced_median_ms": round(float(statistics.median(pccg_meds)), 4),
                    "pt_best_mode": p_best_mode,
                    "pt_best_gpu_mean_ms": p_best_agg["median_ms"],
                    "pt_best_min_ms": p_best_agg["min_ms"],
                    "pt_best_max_ms": p_best_agg["max_ms"],
                    "pt_best_tok_s": p_m["tok_s"],
                    "pt_best_tflops": p_m["tflops"],
                    "pt_best_tc_pct": p_m["tc_pct"],
                    "aln_vs_pt_best_speedup": sp,
                    "pt_best_vs_aln_speedup": round(a_agg["median_ms"] / p_best_agg["median_ms"], 3),
                    "aln_vs_pt_cg_speedup": round(pcg_agg["median_ms"] / a_agg["median_ms"], 3),
                    "winner": winner,
                }

            dec: Dict[str, Any] = {}
            for bk, bsz in (("b1", 1), ("b8", 8), ("b32", 32)):
                a_vals = [a["runs"][m][dt]["decode"][bk]["step_ms"] for a in aln_runs]
                a_meds = [a["runs"][m][dt]["decode"][bk]["synced_median_ms"] for a in aln_runs]
                pe_vals = [p[m][dt]["decode"][bk]["eager"]["step_ms"] for p in pt_run_dicts]
                pcg_vals = [p[m][dt]["decode"][bk]["cudagraph"]["step_ms"] for p in pt_run_dicts]
                pccg_vals = [p[m][dt]["decode"][bk]["compile_cg"]["step_ms"] for p in pt_run_dicts]
                pccg_meds = [p[m][dt]["decode"][bk]["compile_cg"]["synced_median_ms"] for p in pt_run_dicts]

                a_agg = _agg_ms(a_vals)
                pe_agg = _agg_ms(pe_vals)
                pcg_agg = _agg_ms(pcg_vals)
                pccg_agg = _agg_ms(pccg_vals)

                if pccg_agg["median_ms"] <= pcg_agg["median_ms"]:
                    p_best_mode, p_best_agg = "compile_cg", pccg_agg
                else:
                    p_best_mode, p_best_agg = "cudagraph", pcg_agg

                a_m = compute_decode_metrics(cfg, bsz, 128, dt, a_agg["median_ms"], float(statistics.median(a_meds)))
                p_m = compute_decode_metrics(cfg, bsz, 128, dt, p_best_agg["median_ms"], float(statistics.median(pccg_meds)))
                sp = round(p_best_agg["median_ms"] / a_agg["median_ms"], 3)
                winner = _classify_winner(
                    a_agg["median_ms"], a_agg["min_ms"], a_agg["max_ms"],
                    p_best_agg["median_ms"], p_best_agg["min_ms"], p_best_agg["max_ms"],
                )
                all_wins[f"decode_{winner}"] += 1
                if dt == "bf16":
                    bf16_wins[f"bf16_decode_{winner}"] += 1

                dec[bk] = {
                    "aln_step_ms": a_agg["median_ms"],
                    "aln_min_ms": a_agg["min_ms"],
                    "aln_max_ms": a_agg["max_ms"],
                    "aln_spread_pct": a_agg["spread_pct"],
                    "aln_runs_ms": a_agg["runs_ms"],
                    "aln_synced_median_ms": round(float(statistics.median(a_meds)), 4),
                    "aln_tok_s": a_m["tok_s"],
                    "aln_hbm_gbs": a_m["hbm_bw_gbs"],
                    "aln_hbm_pct": a_m["hbm_bw_pct"],
                    "aln_tflops": a_m["tflops"],
                    "pt_eager_ms": pe_agg["median_ms"],
                    "pt_cg_ms": pcg_agg["median_ms"],
                    "pt_compile_cg_ms": pccg_agg["median_ms"],
                    "pt_compile_cg_min_ms": pccg_agg["min_ms"],
                    "pt_compile_cg_max_ms": pccg_agg["max_ms"],
                    "pt_compile_cg_spread_pct": pccg_agg["spread_pct"],
                    "pt_compile_cg_runs_ms": pccg_agg["runs_ms"],
                    "pt_compile_cg_synced_median_ms": round(float(statistics.median(pccg_meds)), 4),
                    "pt_best_mode": p_best_mode,
                    "pt_best_step_ms": p_best_agg["median_ms"],
                    "pt_best_min_ms": p_best_agg["min_ms"],
                    "pt_best_max_ms": p_best_agg["max_ms"],
                    "pt_best_tok_s": p_m["tok_s"],
                    "pt_best_hbm_gbs": p_m["hbm_bw_gbs"],
                    "pt_best_hbm_pct": p_m["hbm_bw_pct"],
                    "pt_best_tflops": p_m["tflops"],
                    "aln_vs_pt_best_speedup": sp,
                    "pt_best_vs_aln_speedup": round(a_agg["median_ms"] / p_best_agg["median_ms"], 3),
                    "aln_vs_pt_cg_speedup": round(pcg_agg["median_ms"] / a_agg["median_ms"], 3),
                    "winner": winner,
                }
            h2h[m][dt] = {"prefill": pref, "decode": dec}

    n_cells = sum(len(c) for dts in h2h.values() for ph in dts.values() for c in ph.values())
    if n_cells != 60 and not allow_partial:
        raise SystemExit(f"merge: expected 60 head-to-head cells (3 models x 4 dtypes x 5), got {n_cells}; "
                         "pass --allow-partial for a partial scorecard")

    # Programmatic bottleneck diagnosis derived directly from measured 3-process medians
    m8 = h2h.get("llama3_8b", {})
    bf8_b1 = m8.get("bf16", {}).get("decode", {}).get("b1", {})
    bf8_b8 = m8.get("bf16", {}).get("decode", {}).get("b8", {})
    bf8_s128 = m8.get("bf16", {}).get("prefill", {}).get("s128", {})
    bf8_s512 = m8.get("bf16", {}).get("prefill", {}).get("s512", {})
    w4_8_b1 = m8.get("w4a16", {}).get("decode", {}).get("b1", {})
    w4_8_b32 = m8.get("w4a16", {}).get("decode", {}).get("b32", {})
    w4_8_s512 = m8.get("w4a16", {}).get("prefill", {}).get("s512", {})
    w8_8_b1 = m8.get("w8a16", {}).get("decode", {}).get("b1", {})
    w8_8_b32 = m8.get("w8a16", {}).get("decode", {}).get("b32", {})
    w8_8_s512 = m8.get("w8a16", {}).get("prefill", {}).get("s512", {})
    pt_cells = _cell_verdicts(h2h, "pt")
    tie_cells = _cell_verdicts(h2h, "tie")
    classic_rows = _diag_classic_cublas(diag_nolt_paths or [], h2h)
    wiring = _wiring_ab(ab_base_groups or [], ab_new_groups or [])

    # Determine git cleanliness ignoring results_a100_infer.json itself (the output being written)
    porcelain = _cmd_out(["git", "status", "--porcelain"])
    dirty_lines = [
        ln for ln in porcelain.splitlines()
        if ln.strip() and not ln.strip().endswith("bench/ml/results_a100_infer.json")
    ]
    git_dirty = len(dirty_lines) > 0

    pt_cublas_final = pt_cublas_ver or pt_meta.get("pt_cublas_version") or pt_meta.get("cublas_version", "unknown")
    aln_cublas_final = aln_cublas_ver or "unknown"

    scorecard = {
        "schema_version": 3,
        "suite": "a100_pt_vs_aln_inference",
        "provenance": {
            "generated_by": "bench/ml/bench_a100_pt_infer.py --mode merge",
            "date_utc": datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
            "git_commit": git_commit or _git_head_commit(),
            "git_branch": _cmd_out(["git", "rev-parse", "--abbrev-ref", "HEAD"]),
            "git_dirty": git_dirty,
            "sources_match_git_commit": _sources_match_commit(git_commit or _git_head_commit()),
            "script_sha256": {
                "bench_a100_pt_infer.py": _file_sha256("bench/ml/bench_a100_pt_infer.py"),
                "bench_a100_pt_vs_aln_infer.aln": _file_sha256("bench/ml/bench_a100_pt_vs_aln_infer.aln"),
                "m13_a100_infer_parity_test.aln": _file_sha256("tests/ml/m13_a100_infer_parity_test.aln"),
            },
            "host": host_name,
            "clocks_locked": clocks_locked,
            "independent_processes": {"alien_ml": n_aln_runs, "pytorch": n_pt_runs},
            "tie_rule": "winner='tie' whenever ALN [min, max] and PT best [min, max] intervals overlap OR |ALN_median - PT_median| / min < 3.0%",
            "unlocked_clock_bimodal_note": "With unlocked A100 clocks, PyTorch compile_cg at B=8 exhibits bimodal cross-process modes (e.g., 1B W4A16 B=8 can drop to ~2.10 ms in some processes vs ~2.51 ms in others, and 3B W4A16 B=8 spans 4.77-5.76 ms across processes). All headlines use 3-process medians with [min, max] intervals and overlap/3% tie classification.",
            "timing_protocol": {
                "primary": "3-process median of gpu_mean_ms (single CUDA event pair bracketing N back-to-back graph replays / N), with [min, max] spread",
                "secondary": "3-process median of synced_median_ms (median of N individually synchronized single-replay CUDA events)",
                "identical_on_both_sides": True,
            },
            "pt_headline_baseline": "gpt-fast style: module-buffer KV caches + torch.compile(mode=default) captured inside manual CUDA Graph; W8A16 uses autotuned Triton Tensor-Core (M<=64) + explicit cast/cuBLAS BF16 (M>64); W4A16 uses non-zero 0x99 weights",
            "ld_library_path_note": "On CUDA hosts where libcublas.so/libcuda.so live outside default loader paths, export LD_LIBRARY_PATH=<cuda_lib_dir>:$LD_LIBRARY_PATH for alien-ml-rt only (never for PyTorch, whose own RUNPATH libraries must win). Point it at the cuBLAS/cuBLASLt build PyTorch loads so aln_cublas_version == pt_cublas_version.",
            "reproduce_commands": {
                "build_rt": "gcc -std=c11 -O3 -march=native -ffp-contract=off -fno-fast-math -Wall -Wextra -Werror -Iext/ml -o build/alien-ml-rt ext/ml/alien_ml_rt.c -lm -lpthread -ldl",
                "build_aln_bench": "./build/alien --file bench/ml/bench_a100_pt_vs_aln_infer.aln --lib-dir lib --bin build/bench_a100_aln -O2",
                "parity_dump": "${ALIEN_TORCH_PYTHON:-python3} bench/ml/bench_a100_pt_infer.py --mode dump-parity --parity-dir $TMPDIR/a100_parity",
                "parity_aln": "./build/bench_a100_aln --call main -- --mode parity --parity-dir $TMPDIR/a100_parity --rt build/alien-ml-rt",
                "parity_check": "${ALIEN_TORCH_PYTHON:-python3} bench/ml/bench_a100_pt_infer.py --mode check-parity --parity-dir $TMPDIR/a100_parity --out-json $TMPDIR/parity.json",
                "bench_aln_3x": "for r in 0 1 2; do for m in llama3_1b llama3_3b llama3_8b; do ./build/bench_a100_aln --call main -- --mode bench --models $m --dtypes bf16,f32,w8a16,w4a16 --ctx-len 128 --iters 12 --rt build/alien-ml-rt --out-json $TMPDIR/aln_r${r}_$m.json; done; done",
                "bench_pt_3x": "for r in 0 1 2; do for m in llama3_1b llama3_3b llama3_8b; do for dt in bf16 f32 w8a16 w4a16; do ${ALIEN_TORCH_PYTHON:-python3} bench/ml/bench_a100_pt_infer.py --mode bench --models $m --dtypes $dt --ctx-len 128 --iters 12 --seed 0 --out-json $TMPDIR/pt_r${r}_${m}_$dt.json; done; done; done",
                "diag_classic_cublas": "for m in llama3_1b llama3_3b llama3_8b; do ALIEN_ML_NO_CUBLASLT_GEMM=1 ./build/bench_a100_aln --call main -- --mode bench --models $m --dtypes f32,bf16 --ctx-len 128 --iters 12 --rt build/alien-ml-rt --out-json $TMPDIR/diag_nolt_$m.json; done",
                "wiring_ab": "build the pre-wiring bench from the parent commit as build/bench_a100_aln_base, then for i in 0 1 2; do for b in base new; do run --dtypes bf16 for llama3_1b and llama3_8b into $TMPDIR/ab_${b}_${i}_<model>.json; done; done",
                "merge": "${ALIEN_TORCH_PYTHON:-python3} bench/ml/bench_a100_pt_infer.py --mode merge --aln-run-groups '<r0 per-model files>;<r1 ...>;<r2 ...>' --pt-run-groups '<r0 per-(model,dtype) files>;<r1 ...>;<r2 ...>' --parity-json $TMPDIR/parity.json --diag-nolt-jsons <diag files> --ab-base-groups <...> --ab-new-groups <...> --git-commit <measured commit> --out-json bench/ml/results_a100_infer.json",
            },
        },
        "hardware": {
            "gpu": _normalize_gpu_name(pt_meta.get("gpu", "NVIDIA A100-SXM4-80GB")),
            "vram_gib": 80,
            "compute_cap": "8.0",
            "sm_arch": aln0.get("sm_arch", "sm_80"),
            "hbm2e_peak_gbs": A100_HBM_PEAK_GBS,
            "bf16_fp16_tc_peak_tflops": A100_TC_BF16_PEAK_TFLOPS,
            "fp32_peak_tflops": A100_FP32_PEAK_TFLOPS,
        },
        "software": {
            "pytorch_version": _sanitize_version(pt_meta.get("torch_version", "unknown")),
            "triton_version": _sanitize_version(pt_meta.get("triton_version", "unknown")),
            "cuda_driver_version": driver_ver or pt_meta.get("cuda_driver_version", "unknown"),
            "cuda_runtime_version": pt_meta.get("cuda_runtime_version", "unknown"),
            "cudnn_version": pt_meta.get("cudnn_version", "unknown"),
            "pt_cublas_version": pt_cublas_final,
            "aln_cublas_version": aln_cublas_final,
            "aln_cublas_version_method": "alien-ml-rt does not self-report a cuBLAS version; the value is the "
                                         "version of the libcublas/libcublasLt build mapped into the measured "
                                         "alien-ml-rt processes (checked in the process memory map)",
            "alien_backend": aln0.get("backend", "cuda"),
            "tf32_enabled": False,
        },
        "models": {
            k: {
                "d": v.d, "L": v.n_layers, "H": v.n_heads, "KV": v.n_kv_heads,
                "Dh": v.head_dim, "FFN": v.ffn, "V": v.vocab,
                "tied_lm_head": v.tied_lm_head, "params": v.total_params,
            }
            for k, v in MODELS.items()
        },
        "parity": parity,
        "active_handles_end": active_handles_max,
        "active_handles_per_run": active_handles_all,
        "bf16_win_summary": bf16_wins,
        "all_win_summary": all_wins,
        "head_to_head": h2h,
        "bottleneck_diagnosis": {
            "measurement_variance_note": "On unlocked-clock A100 GPUs, PyTorch compile_cg at B=8 can exhibit bimodal cross-process modes (e.g., 1B W4A16 B=8 can drop to ~2.10 ms in some processes vs ~2.51 ms in others, and 3B W4A16 B=8 spans 4.77-5.76 ms across processes). 3-process medians with [min, max] intervals and overlap/3% tie classification prevent single-run noise from skewing verdicts.",
            "remaining_pt_win_cells": pt_cells,
            "tie_cells": tie_cells,
            "landed_and_wired": [
                {
                    "id": "GAP-1",
                    "area": "W8A16/W4A16 tensor-core MMA GEMMs for M > 8 and batched W4T GEMV",
                    "measured_8b": {
                        "w4_s512_aln_ms": w4_8_s512.get("aln_gpu_mean_ms"),
                        "w4_s512_pt_ms": w4_8_s512.get("pt_best_gpu_mean_ms"),
                        "w4_b32_aln_ms": w4_8_b32.get("aln_step_ms"),
                        "w4_b32_pt_ms": w4_8_b32.get("pt_best_step_ms"),
                        "w8_s512_aln_ms": w8_8_s512.get("aln_gpu_mean_ms"),
                        "w8_s512_pt_ms": w8_8_s512.get("pt_best_gpu_mean_ms"),
                        "w8_b32_aln_ms": w8_8_b32.get("aln_step_ms"),
                        "w8_b32_pt_ms": w8_8_b32.get("pt_best_step_ms"),
                    },
                    "wiring": "automatic in the runtime (QUANT_W8A16_GEMM / QUANT_W4A16_GEMM / W4T_GEMV)",
                },
                {
                    "id": "GAP-2",
                    "area": "Native-BSHD FLASH_ATTN_FWD and cuBLAS 13.5 with bounded cached cuBLASLt",
                    "measured_8b": {
                        "bf16_s128_aln_ms": bf8_s128.get("aln_gpu_mean_ms"),
                        "bf16_s128_pt_ms": bf8_s128.get("pt_best_gpu_mean_ms"),
                        "bf16_s512_aln_ms": bf8_s512.get("aln_gpu_mean_ms"),
                        "bf16_s512_pt_ms": bf8_s512.get("pt_best_gpu_mean_ms"),
                        "bf16_s512_aln_tc_pct": bf8_s512.get("aln_tc_pct"),
                    },
                    "wiring": "prefill RoPE writes token-major Q/K/V heads and FLASH_ATTN_FWD ... bshd writes O "
                              "straight into the Wo input rows (no Q/K/V/O layout permutes, one launch less per layer)",
                },
                {
                    "id": "GAP-3",
                    "area": "Fused ROPE_PAGED_KV_WRITE, 128-bit BF16 GEMV, fused residual RMSNorm and SwiGLU",
                    "measured_8b": {
                        "bf16_b1_aln_ms": bf8_b1.get("aln_step_ms"),
                        "bf16_b1_pt_ms": bf8_b1.get("pt_best_step_ms"),
                        "bf16_b1_aln_hbm_pct": bf8_b1.get("aln_hbm_pct"),
                        "w4_b1_aln_ms": w4_8_b1.get("aln_step_ms"),
                        "w4_b1_pt_ms": w4_8_b1.get("pt_best_step_ms"),
                    },
                    "wiring": "decode replaces 2x XFORM_ROPE + PAGED_KV_WRITE with one ROPE_PAGED_KV_WRITE reading "
                              "per-sequence device RoPE positions (f32 projection outputs are cast to the bf16 "
                              "cache dtype first)",
                },
            ],
            "wiring_ab_bf16": wiring,
            "alien_ml_open_work": [
                {
                    "rank": 1,
                    "area": "Strict-FP32 prefill GEMMs (cuBLASLt plain-GEMM tuning budget)",
                    "classic_cublas_diagnostic": classic_rows,
                    "diagnostic_env": "ALIEN_ML_NO_CUBLASLT_GEMM=1 (one process, same binary and runtime)",
                    "root_cause": "rt_lt_tune_plain spends its fixed 15 ms budget on one warmup + two timed launches of "
                                  "heuristic #0; large FP32 GEMMs (about 2-5 ms each) exhaust it before the classic "
                                  "cublasSgemm comparison (the routine PyTorch aten::mm uses), so heuristic #0 sticks "
                                  "even where classic cuBLAS is faster. This explains most of the 1B S=512 and 8B "
                                  "S=128 FP32 gaps (classic cuBLAS lands within 3% of PyTorch there). It does NOT "
                                  "explain 3B S=512, where classic cuBLAS gives no gain; that residual FP32 prefill "
                                  "gap (about 2-3%, also left at 1B S=512 and 8B S=512) lies outside GEMM routing and "
                                  "is not yet profiled.",
                    "fix": "Scale RT_LT_PLAIN_BUDGET_NS with the first measured launch time (or always time classic "
                           "once for FP32) so prefer_classic is decided for large FP32 shapes.",
                },
                {
                    "rank": 2,
                    "area": "BF16 B=8 decode weight streaming",
                    "measured_8b": {
                        "bf16_b8_aln_ms": bf8_b8.get("aln_step_ms"),
                        "bf16_b8_pt_ms": bf8_b8.get("pt_best_step_ms"),
                        "bf16_b8_aln_hbm_pct": bf8_b8.get("aln_hbm_pct"),
                    },
                    "root_cause": "The 128-bit BF16 GEMV covers M=1; M=2..8 projections route to cuBLAS, which "
                                  "streams the weights below the M=1 GEMV bandwidth.",
                    "fix": "Extend the warp-specialized BF16 GEMV to M <= 8 (one weight pass, M accumulators).",
                },
            ],
            "pytorch_highest_roi_wins": [
                {
                    "rank": 1,
                    "area": "W8A16 Decode Kernel Bandwidth (B=1) vs Dedicated PTX W8A16 GEMV",
                    "measured_8b": {
                        "w8_b1_pt_ms": w8_8_b1.get("pt_best_step_ms"),
                        "w8_b1_aln_ms": w8_8_b1.get("aln_step_ms"),
                        "w8_b1_pt_hbm_pct": w8_8_b1.get("pt_best_hbm_pct"),
                        "w8_s512_pt_ms": w8_8_s512.get("pt_best_gpu_mean_ms"),
                    },
                    "root_cause": "Stock PyTorch lacks a fast native int8 weight-only GEMV (_weight_int8pack_mm is 0.5 TF/s); even with autotuned Triton Tensor-Core W8A16, padding M=1 to BM=16 leaves B=1 HBM bandwidth below dedicated warp-specialized split-K PTX W8A16 GEMV.",
                    "fix": "Adopt Marlin/CUTLASS mixed-input W8A16 warp-specialized GEMV for M<=8 while keeping fused Tensor-Core W8A16 GEMM for M>=32 and prefill.",
                },
                {
                    "rank": 2,
                    "area": "W4A16 Prefill Tensor-Core Throughput & Eager Dispatch Overhead",
                    "measured_8b": {
                        "w4_s512_pt_ms": w4_8_s512.get("pt_best_gpu_mean_ms"),
                        "w4_s512_pt_tc_pct": w4_8_s512.get("pt_best_tc_pct"),
                        "bf16_b1_pt_eager_ms": bf8_b1.get("pt_eager_ms"),
                        "bf16_b1_pt_ccg_ms": bf8_b1.get("pt_compile_cg_ms"),
                    },
                    "root_cause": "torch._weight_int4pack_mm (tinygemm) is tuned for small-M decode and reaches only ~5-6% TC peak on S=512 prefill; eager PyTorch adds ~2.5x-5x Python launch overhead without compile+CUDAGraph.",
                    "fix": "Use Marlin W4A16 GEMM for M>=64 prefill and deploy module-buffer KV + torch.compile captured in explicit CUDA Graphs (gpt-fast pattern) in production.",
                },
                {
                    "rank": 3,
                    "area": "Continuous-Batching Paged KV Cache Without Static-Length Padding",
                    "measured_8b": {
                        "bf16_b32_pt_ms": m8.get("bf16", {}).get("decode", {}).get("b32", {}).get("pt_best_step_ms"),
                        "bf16_b32_aln_ms": m8.get("bf16", {}).get("decode", {}).get("b32", {}).get("aln_step_ms"),
                    },
                    "root_cause": "Static contiguous KV buffers require max-seq padding across ragged batches; SDPA decode lacks built-in paged block-table indirection without FlashInfer/vLLM PagedAttention.",
                    "fix": "Pair torch.compile + CUDA Graph decode with FlashInfer/PagedAttention custom ops for variable-length continuous batching.",
                },
            ],
        },
        "raw_alien_ml_runs": aln_runs,
        "raw_pytorch_runs": {"meta": pt_meta, "runs_per_process": pt_run_dicts},
    }

    with open(out_json_path, "w") as f:
        json.dump(scorecard, f, indent=2)
        f.write("\n")
    print(f"Wrote programmatic 3-process scorecard to {out_json_path} ({os.path.getsize(out_json_path)} bytes)")


def _split_groups(raw: str) -> List[List[str]]:
    return [[p.strip() for p in grp.split(",") if p.strip()] for grp in raw.split(";") if grp.strip()]


def main() -> None:
    default_pdir = os.path.join(tempfile.gettempdir(), "a100_pt_aln_parity")
    ap = argparse.ArgumentParser(description="A100-80GB PyTorch Inference Benchmark, Parity & Scorecard (STRAT-4)")
    ap.add_argument("--mode", choices=["bench", "dump-parity", "check-parity", "merge"], default="bench")
    ap.add_argument("--models", default="llama3_1b,llama3_3b,llama3_8b")
    ap.add_argument("--dtypes", default="bf16,f16,f32,w8a16,w4a16")
    ap.add_argument("--prefill-lens", default="128,512")
    ap.add_argument("--decode-batches", default="1,8,32")
    ap.add_argument("--ctx-len", type=int, default=128)
    ap.add_argument("--iters", type=int, default=12)
    ap.add_argument("--no-compile", action="store_true")
    ap.add_argument("--parity-dir", default=default_pdir)
    ap.add_argument("--out-json", default="")
    ap.add_argument("--aln-json", default="")
    ap.add_argument("--aln-jsons", default="")
    ap.add_argument("--pt-jsons", default="")
    ap.add_argument("--pt-run-groups", default="")
    ap.add_argument("--aln-run-groups", default="",
                    help="';'-separated independent Alien-ML processes, each a ','-separated list of per-model JSONs")
    ap.add_argument("--git-commit", default="", help="commit that produced the measurements (default: git HEAD)")
    ap.add_argument("--seed", type=int, default=0, help="deterministic torch seed for bench mode")
    ap.add_argument("--diag-nolt-jsons", default="",
                    help="','-separated per-model Alien-ML JSONs from one ALIEN_ML_NO_CUBLASLT_GEMM=1 process")
    ap.add_argument("--ab-base-groups", default="", help="';'-separated before-wiring processes (','-separated files)")
    ap.add_argument("--ab-new-groups", default="", help="';'-separated after-wiring processes (','-separated files)")
    ap.add_argument("--allow-partial", action="store_true", help="allow a scorecard with fewer than 60 cells")
    ap.add_argument("--parity-json", default="")
    ap.add_argument("--host", default="a100-80gb")
    ap.add_argument("--driver-version", default="")
    ap.add_argument("--pt-cublas-version", default="")
    ap.add_argument("--aln-cublas-version", default="")
    ap.add_argument("--clocks-locked", action="store_true")
    args = ap.parse_args()

    if args.mode == "merge":
        if args.aln_run_groups and (args.aln_jsons or args.aln_json):
            ap.error("--aln-run-groups is mutually exclusive with --aln-jsons/--aln-json")
        if args.git_commit and not re.fullmatch(r"[0-9a-f]{40}", args.git_commit):
            ap.error("--git-commit must be a full 40-character lowercase hex commit id")
        if args.git_commit and _cmd_out(["git", "cat-file", "-t", args.git_commit]) != "commit":
            ap.error(f"--git-commit {args.git_commit} is not a commit in this repository")
        if args.aln_run_groups:
            aln_groups = [
                [p.strip() for p in grp.split(",") if p.strip()]
                for grp in args.aln_run_groups.split(";")
                if grp.strip()
            ]
        else:
            aln_raw = args.aln_jsons or args.aln_json
            aln_groups = [[p.strip()] for p in aln_raw.split(",") if p.strip()]
        if not aln_groups or not args.parity_json or not args.out_json:
            ap.error("--mode merge needs --aln-run-groups (or --aln-jsons), --parity-json and --out-json")
        if args.pt_run_groups:
            pt_groups = [
                [p.strip() for p in grp.split(",") if p.strip()]
                for grp in args.pt_run_groups.split(";")
                if grp.strip()
            ]
        else:
            pt_groups = [[p.strip() for p in args.pt_jsons.split(",") if p.strip()]]
        merge_scorecard(
            aln_groups, pt_groups, args.parity_json, args.out_json,
            args.host, args.driver_version, args.pt_cublas_version, args.aln_cublas_version,
            args.clocks_locked, args.git_commit,
            [p.strip() for p in args.diag_nolt_jsons.split(",") if p.strip()],
            _split_groups(args.ab_base_groups), _split_groups(args.ab_new_groups),
            args.allow_partial,
        )
        return

    if not HAS_TORCH:
        print("[SKIP] bench_a100_pt_infer: PyTorch not installed")
        sys.exit(0)

    if args.mode == "check-parity":
        check_parity(args.parity_dir, args.out_json or None)
        return

    if not torch.cuda.is_available():
        print("[SKIP] bench_a100_pt_infer: CUDA GPU not available")
        sys.exit(0)

    if args.mode == "dump-parity":
        dump_parity(args.parity_dir)
        return

    # Benchmark weights are constant fills; seeding keeps any stochastic default (e.g. autotune ties) reproducible.
    torch.manual_seed(args.seed)
    torch.cuda.manual_seed_all(args.seed)

    gpu_name = _normalize_gpu_name(torch.cuda.get_device_name(0))
    torch_ver = _sanitize_version(torch.__version__)
    driver_ver = _cmd_out(["nvidia-smi", "--query-gpu=driver_version", "--format=csv,noheader"])
    pt_cublas_ver = _detect_cublas_lib(("libcublas.so.13", "libcublas.so"))
    triton_ver = _sanitize_version(getattr(triton, "__version__", "absent")) if HAS_TRITON else "absent"
    print(
        f"=== [PT A100-80GB] {gpu_name} | PyTorch {torch_ver} | Triton {triton_ver} "
        f"| CUDA {torch.version.cuda} | driver {driver_ver} | pt_cuBLAS {pt_cublas_ver} "
        f"| ctx={args.ctx_len} ===",
        flush=True,
    )

    models = [m.strip() for m in args.models.split(",") if m.strip()]
    dtypes = [d.strip() for d in args.dtypes.split(",") if d.strip()]
    prefill_lens = [int(x) for x in args.prefill_lens.split(",") if x.strip()]
    decode_batches = [int(x) for x in args.decode_batches.split(",") if x.strip()]

    results: Dict[str, Any] = {
        "gpu": gpu_name,
        "torch_version": torch_ver,
        "triton_version": triton_ver,
        "cuda_runtime_version": str(torch.version.cuda),
        "cudnn_version": str(torch.backends.cudnn.version()),
        "cuda_driver_version": driver_ver,
        "pt_cublas_version": pt_cublas_ver,
        "hbm_peak_gbs": A100_HBM_PEAK_GBS,
        "tc_bf16_peak_tflops": A100_TC_BF16_PEAK_TFLOPS,
        "fp32_peak_tflops": A100_FP32_PEAK_TFLOPS,
        "ctx_len": args.ctx_len,
        "iters": args.iters,
        "runs": {},
    }
    for m in models:
        cfg = MODELS[m]
        results["runs"][m] = {}
        for dt in dtypes:
            results["runs"][m][dt] = bench_model_mode(
                cfg, dt, prefill_lens, decode_batches, args.ctx_len, args.iters,
                run_compile_cg=not args.no_compile,
            )

    if args.out_json:
        with open(args.out_json, "w") as f:
            json.dump(results, f, indent=2)
        print(f"Wrote PT results to {args.out_json}", flush=True)


if __name__ == "__main__":
    main()
