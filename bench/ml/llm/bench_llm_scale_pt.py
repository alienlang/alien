#!/usr/bin/env python3
"""bench/ml/llm/bench_llm_scale_pt.py -- Matched PyTorch CPU Llama-3 scale inference reference.

Implements exact Llama-3.2-1B, Llama-3.2-3B, and miniature parity architectures
(RMSNorm, NeoX/HF half-split RoPE, GQA with static KV cache, SwiGLU MLP, tied
LM head) under torch.inference_mode() across:
  - fp32              : stock PyTorch eager FP32 (nn.Linear)
  - fp32_onednn       : PyTorch native oneDNN packed FP32 (mkldnn._linear_pointwise)
  - int8              : PyTorch dynamic INT8 (torch.ao.quantization.quantize_dynamic)
  - int8_onednn_head  : PyTorch dynamic INT8 layers + oneDNN packed FP32 lm_head
  - bf16              : PyTorch eager BF16 (native AVX-512_BF16 / oneDNN)
  - bf16_onednn       : PyTorch BF16 with oneDNN pre-reordered weights
  - compile_bf16      : torch.compile BF16 with static-shape masked KV cache

Uses non-periodic full-rank deterministic weights W[r, c] = sin(a[r] * b[c]) * scale
identical to bench/ml/llm/bench_llm_scale_cpu.aln and tests/ml/framework_parity/m13_llm_scale_bench_smoke_test.aln,
exporting full-vocabulary FP32 logits (binary f32) + Top-5 token IDs for exact parity checks.

Also supports a separate apples-to-apples BF16 GEMM roofline microbenchmark
(`--worker-mode bf16_gemm_micro`) matching Alien-ML's 7*L + lm_head BF16 GEMM loop.
"""

from __future__ import annotations

import argparse
import json
import math
import os
import sys
import time
import warnings
from dataclasses import dataclass
from pathlib import Path
from typing import Dict, List, Optional, Tuple

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from _bench_common import format_compact_json, write_compact_json


def _pin_threads_from_argv() -> None:
    """Pins OpenMP/MKL/OpenBLAS threads before numpy/torch load."""
    th = None
    for idx, tok in enumerate(sys.argv):
        if tok == "--threads" and idx + 1 < len(sys.argv):
            th = sys.argv[idx + 1]
            break
    if th is not None:
        for var in ("OMP_NUM_THREADS", "MKL_NUM_THREADS", "OPENBLAS_NUM_THREADS"):
            os.environ[var] = th


_pin_threads_from_argv()

import numpy as np  # noqa: E402
import torch  # noqa: E402
import torch.nn as nn  # noqa: E402
import torch.nn.functional as F  # noqa: E402

warnings.filterwarnings("ignore", category=DeprecationWarning)
warnings.filterwarnings("ignore", category=UserWarning)


# ---------------------------------------------------------------------------
# Model presets (exact Llama-3.2-1B, Llama-3.2-3B, and miniature parity)
# ---------------------------------------------------------------------------


@dataclass(frozen=True)
class LlamaScaleConfig:
    name: str
    d_model: int
    n_layers: int
    n_heads: int
    n_kv_heads: int
    head_dim: int
    d_ff: int
    vocab_size: int
    max_seq_len: int
    norm_eps: float
    rope_theta: float
    tie_embeddings: bool = True


PRESETS: Dict[str, LlamaScaleConfig] = {
    "mini": LlamaScaleConfig(
        name="llama3-mini",
        d_model=128,
        n_layers=2,
        n_heads=4,
        n_kv_heads=2,
        head_dim=32,
        d_ff=256,
        vocab_size=256,
        max_seq_len=512,
        norm_eps=1e-5,
        rope_theta=500000.0,
        tie_embeddings=True,
    ),
    "1b": LlamaScaleConfig(
        name="Llama-3.2-1B",
        d_model=2048,
        n_layers=16,
        n_heads=32,
        n_kv_heads=8,
        head_dim=64,
        d_ff=8192,
        vocab_size=128256,
        max_seq_len=2048,
        norm_eps=1e-5,
        rope_theta=500000.0,
        tie_embeddings=True,
    ),
    "3b": LlamaScaleConfig(
        name="Llama-3.2-3B",
        d_model=3072,
        n_layers=28,
        n_heads=24,
        n_kv_heads=8,
        head_dim=128,
        d_ff=8192,
        vocab_size=128256,
        max_seq_len=2048,
        norm_eps=1e-5,
        rope_theta=500000.0,
        tie_embeddings=True,
    ),
}


def resolve_config(model_name: str, layers_override: int, vocab_override: int) -> LlamaScaleConfig:
    if model_name not in PRESETS:
        raise ValueError(f"Unknown model preset: {model_name}")
    base = PRESETS[model_name]
    nl = layers_override if layers_override > 0 else base.n_layers
    vv = vocab_override if vocab_override > 0 else base.vocab_size
    tag = base.name
    if layers_override > 0 and layers_override != base.n_layers:
        tag = f"{base.name}({nl}L-scaled)"
    return LlamaScaleConfig(
        name=tag,
        d_model=base.d_model,
        n_layers=nl,
        n_heads=base.n_heads,
        n_kv_heads=base.n_kv_heads,
        head_dim=base.head_dim,
        d_ff=base.d_ff,
        vocab_size=vv,
        max_seq_len=base.max_seq_len,
        norm_eps=base.norm_eps,
        rope_theta=base.rope_theta,
        tie_embeddings=base.tie_embeddings,
    )


# ---------------------------------------------------------------------------
# Non-periodic full-rank deterministic weight generator (shared with Alien-ML)
# ---------------------------------------------------------------------------

LCG_MULT = 1664525
LCG_INC = 1013904223
LCG_MASK = 0x7FFFFFFF


def _lcg_init(base_seed: int, key_id: int) -> int:
    return (base_seed * 131071 + key_id * 65537 + 12345) & LCG_MASK


def _lcg_f32_array(n: int, base_seed: int, key_id: int, scale: float, bias: float = 0.0) -> np.ndarray:
    """Generates n deterministic f32 values matching Alien-ML's exact 31-bit LCG."""
    s = _lcg_init(base_seed, key_id)
    out = np.empty(n, dtype=np.float32)
    mult = LCG_MULT
    inc = LCG_INC
    mask = LCG_MASK
    for i in range(n):
        s = (s * mult + inc) & mask
        u = (s / 2147483648.0) * 2.0 - 1.0
        out[i] = np.float32(bias + u * scale)
    return out


def det_norm_weight(d: int, base_seed: int, key_id: int, bias: float = 1.0) -> torch.Tensor:
    return torch.from_numpy(_lcg_f32_array(d, base_seed, key_id, scale=0.05, bias=bias))


def det_nonperiodic_2d(rows: int, cols: int, base_seed: int, key_id: int, scale: float) -> torch.Tensor:
    """Non-periodic full-rank [rows, cols] f32 matrix: sin(a[r] * b[c]) * scale.

    Matches Alien-ML's daemon COPY_STRIDED + EW_BINARY mul + EW_UNARY sin + scale
    within <= 1 ULP across all shapes, with zero row/head/layer periodicity.
    """
    a = torch.from_numpy(_lcg_f32_array(rows, base_seed, key_id, scale=50.0, bias=0.0))
    b = torch.from_numpy(_lcg_f32_array(cols, base_seed, key_id + 100000, scale=50.0, bias=0.0))
    scale_t = torch.tensor(float(scale), dtype=torch.float32)
    return (torch.sin(a[:, None] * b[None, :]) * scale_t).contiguous()


# ---------------------------------------------------------------------------
# Exact Llama-3 PyTorch inference model (static KV cache + GQA + NeoX RoPE)
# ---------------------------------------------------------------------------


def _has_mkldnn_linear() -> bool:
    return (
        bool(torch.backends.mkldnn.is_available())
        and hasattr(torch.ops, "mkldnn")
        and hasattr(torch.ops.mkldnn, "_reorder_linear_weight")
        and hasattr(torch.ops.mkldnn, "_linear_pointwise")
    )


class OneDNNLinear(nn.Module):
    """Native PyTorch oneDNN pre-reordered linear layer (multithreaded M=1 GEMV + M>1 GEMM)."""

    def __init__(self, weight: torch.Tensor) -> None:
        super().__init__()
        self.out_features = int(weight.shape[0])
        self.in_features = int(weight.shape[1])
        self.wp = torch.ops.mkldnn._reorder_linear_weight(weight.detach().contiguous(), 1)

    def forward(self, x: torch.Tensor) -> torch.Tensor:
        sh = x.shape
        y = torch.ops.mkldnn._linear_pointwise(
            x.reshape(-1, self.in_features).contiguous(), self.wp, None, "none", [], ""
        )
        return y.view(*sh[:-1], self.out_features)


class LlamaRMSNorm(nn.Module):
    def __init__(self, d_model: int, eps: float, device: Optional[str] = None) -> None:
        super().__init__()
        self.eps = eps
        self.weight = nn.Parameter(torch.empty(d_model, dtype=torch.float32, device=device), requires_grad=False)

    def forward(self, x: torch.Tensor) -> torch.Tensor:
        if x.dtype == torch.float32:
            rms = torch.rsqrt((x * x).mean(dim=-1, keepdim=True) + self.eps)
            return x * rms * self.weight
        xf = x.float()
        rms = torch.rsqrt((xf * xf).mean(dim=-1, keepdim=True) + self.eps)
        return (xf * rms).to(x.dtype) * self.weight


def build_rope_tables(max_seq: int, head_dim: int, theta: float) -> Tuple[torch.Tensor, torch.Tensor]:
    """Builds NeoX/HF half-split RoPE tables matching Alien-ML's f32-rounded cos/sin."""
    half = head_dim // 2
    di = torch.arange(0, half, dtype=torch.float64)
    inv_freq = 1.0 / (theta ** (2.0 * di / float(head_dim)))
    pos = torch.arange(0, max_seq, dtype=torch.float64)
    angles = pos[:, None] * inv_freq[None, :]
    c = torch.cos(angles).to(torch.float32)
    s = torch.sin(angles).to(torch.float32)
    cos = torch.cat([c, c], dim=-1)
    sin = torch.cat([s, s], dim=-1)
    return cos, sin


def apply_rope(x: torch.Tensor, cos: torch.Tensor, sin: torch.Tensor) -> torch.Tensor:
    """Applies NeoX/HF half-split RoPE to x [B, H, T, hd]."""
    half = x.shape[-1] // 2
    x1 = x[..., :half]
    x2 = x[..., half:]
    rot = torch.cat([-x2, x1], dim=-1)
    return x * cos + rot * sin


class LlamaAttention(nn.Module):
    def __init__(self, cfg: LlamaScaleConfig, device: Optional[str] = None) -> None:
        super().__init__()
        self.n_heads = cfg.n_heads
        self.n_kv_heads = cfg.n_kv_heads
        self.head_dim = cfg.head_dim
        self.kvd = cfg.n_kv_heads * cfg.head_dim
        self.q_proj: nn.Module = nn.Linear(cfg.d_model, cfg.d_model, bias=False, device=device)
        self.k_proj: nn.Module = nn.Linear(cfg.d_model, self.kvd, bias=False, device=device)
        self.v_proj: nn.Module = nn.Linear(cfg.d_model, self.kvd, bias=False, device=device)
        self.o_proj: nn.Module = nn.Linear(cfg.d_model, cfg.d_model, bias=False, device=device)

    def forward(
        self,
        x: torch.Tensor,
        cos: torch.Tensor,
        sin: torch.Tensor,
        k_cache: torch.Tensor,
        v_cache: torch.Tensor,
        start_pos: int,
        static_mask: Optional[torch.Tensor] = None,
    ) -> torch.Tensor:
        bsz, seqlen, _ = x.shape
        q = self.q_proj(x).view(bsz, seqlen, self.n_heads, self.head_dim).transpose(1, 2)
        k = self.k_proj(x).view(bsz, seqlen, self.n_kv_heads, self.head_dim).transpose(1, 2)
        v = self.v_proj(x).view(bsz, seqlen, self.n_kv_heads, self.head_dim).transpose(1, 2)

        q = apply_rope(q, cos, sin)
        k = apply_rope(k, cos, sin)

        end_pos = start_pos + seqlen
        k_cache[:bsz, :, start_pos:end_pos, :] = k
        v_cache[:bsz, :, start_pos:end_pos, :] = v

        gqa = self.n_heads != self.n_kv_heads
        if static_mask is not None:
            out = F.scaled_dot_product_attention(
                q, k_cache[:bsz], v_cache[:bsz], attn_mask=static_mask, is_causal=False, enable_gqa=gqa
            )
        else:
            k_cur = k_cache[:bsz, :, :end_pos, :]
            v_cur = v_cache[:bsz, :, :end_pos, :]
            if seqlen > 1 and start_pos == 0:
                out = F.scaled_dot_product_attention(q, k_cur, v_cur, is_causal=True, enable_gqa=gqa)
            elif seqlen == 1:
                out = F.scaled_dot_product_attention(q, k_cur, v_cur, is_causal=False, enable_gqa=gqa)
            else:
                q_pos = torch.arange(start_pos, end_pos, device=x.device)[:, None]
                k_pos = torch.arange(0, end_pos, device=x.device)[None, :]
                mask = k_pos <= q_pos
                out = F.scaled_dot_product_attention(q, k_cur, v_cur, attn_mask=mask, is_causal=False, enable_gqa=gqa)

        out = out.transpose(1, 2).contiguous().view(bsz, seqlen, self.n_heads * self.head_dim)
        return self.o_proj(out)


class LlamaMLP(nn.Module):
    def __init__(self, cfg: LlamaScaleConfig, device: Optional[str] = None) -> None:
        super().__init__()
        self.gate_proj: nn.Module = nn.Linear(cfg.d_model, cfg.d_ff, bias=False, device=device)
        self.up_proj: nn.Module = nn.Linear(cfg.d_model, cfg.d_ff, bias=False, device=device)
        self.down_proj: nn.Module = nn.Linear(cfg.d_ff, cfg.d_model, bias=False, device=device)

    def forward(self, x: torch.Tensor) -> torch.Tensor:
        return self.down_proj(F.silu(self.gate_proj(x)) * self.up_proj(x))


class LlamaLayer(nn.Module):
    def __init__(self, cfg: LlamaScaleConfig, device: Optional[str] = None) -> None:
        super().__init__()
        self.input_layernorm = LlamaRMSNorm(cfg.d_model, cfg.norm_eps, device=device)
        self.self_attn = LlamaAttention(cfg, device=device)
        self.post_attention_layernorm = LlamaRMSNorm(cfg.d_model, cfg.norm_eps, device=device)
        self.mlp = LlamaMLP(cfg, device=device)

    def forward(
        self,
        x: torch.Tensor,
        cos: torch.Tensor,
        sin: torch.Tensor,
        k_cache: torch.Tensor,
        v_cache: torch.Tensor,
        start_pos: int,
        static_mask: Optional[torch.Tensor] = None,
    ) -> torch.Tensor:
        x = x + self.self_attn(self.input_layernorm(x), cos, sin, k_cache, v_cache, start_pos, static_mask)
        x = x + self.mlp(self.post_attention_layernorm(x))
        return x


class LlamaScaleModel(nn.Module):
    def __init__(self, cfg: LlamaScaleConfig, seed: int) -> None:
        super().__init__()
        self.cfg = cfg
        self.embed_tokens = nn.Embedding(cfg.vocab_size, cfg.d_model, device="meta")
        self.layers = nn.ModuleList([LlamaLayer(cfg, device="meta") for _ in range(cfg.n_layers)])
        self.norm = LlamaRMSNorm(cfg.d_model, cfg.norm_eps, device="meta")
        self.lm_head: nn.Module = nn.Linear(cfg.d_model, cfg.vocab_size, bias=False, device="meta")
        cos, sin = build_rope_tables(cfg.max_seq_len, cfg.head_dim, cfg.rope_theta)
        self.register_buffer("rope_cos", cos, persistent=False)
        self.register_buffer("rope_sin", sin, persistent=False)
        self._init_deterministic_weights(seed)

    def _init_deterministic_weights(self, seed: int) -> None:
        cfg = self.cfg
        d = cfg.d_model
        ff = cfg.d_ff
        nl = float(max(1, cfg.n_layers))
        kvd = cfg.n_kv_heads * cfg.head_dim
        emb_scale = 1.0 / math.sqrt(float(d))
        attn_scale = 1.0 / math.sqrt(float(d))
        o_scale = 1.2 / math.sqrt(float(d) * nl)
        mlp_in_scale = 1.2 / math.sqrt(float(d))
        down_scale = 1.2 / math.sqrt(float(ff) * nl)

        emb = det_nonperiodic_2d(cfg.vocab_size, d, seed, 0, emb_scale)
        self.embed_tokens.weight = nn.Parameter(emb, requires_grad=False)
        self.lm_head.weight = self.embed_tokens.weight
        # Negative final RMSNorm gamma avoids the tied-embedding self-dot fixed point so
        # synthetic greedy generation produces diverse, non-constant token trajectories.
        self.norm.weight = nn.Parameter(det_norm_weight(d, seed, 1, bias=-1.0), requires_grad=False)

        for li, layer in enumerate(self.layers):
            kb = 100 + li * 16
            layer.input_layernorm.weight = nn.Parameter(det_norm_weight(d, seed, kb + 0, bias=1.0), requires_grad=False)
            layer.post_attention_layernorm.weight = nn.Parameter(
                det_norm_weight(d, seed, kb + 1, bias=1.0), requires_grad=False
            )
            layer.self_attn.q_proj.weight = nn.Parameter(
                det_nonperiodic_2d(d, d, seed, kb + 2, attn_scale), requires_grad=False
            )
            layer.self_attn.k_proj.weight = nn.Parameter(
                det_nonperiodic_2d(kvd, d, seed, kb + 3, attn_scale), requires_grad=False
            )
            layer.self_attn.v_proj.weight = nn.Parameter(
                det_nonperiodic_2d(kvd, d, seed, kb + 4, attn_scale), requires_grad=False
            )
            layer.self_attn.o_proj.weight = nn.Parameter(
                det_nonperiodic_2d(d, d, seed, kb + 5, o_scale), requires_grad=False
            )
            layer.mlp.gate_proj.weight = nn.Parameter(
                det_nonperiodic_2d(ff, d, seed, kb + 6, mlp_in_scale), requires_grad=False
            )
            layer.mlp.up_proj.weight = nn.Parameter(
                det_nonperiodic_2d(ff, d, seed, kb + 7, mlp_in_scale), requires_grad=False
            )
            layer.mlp.down_proj.weight = nn.Parameter(
                det_nonperiodic_2d(d, ff, seed, kb + 8, down_scale), requires_grad=False
            )

    def alloc_kv(self, max_batch: int, max_seq: int, dtype: torch.dtype) -> Tuple[List[torch.Tensor], List[torch.Tensor]]:
        ks = [
            torch.zeros(max_batch, self.cfg.n_kv_heads, max_seq, self.cfg.head_dim, dtype=dtype)
            for _ in range(self.cfg.n_layers)
        ]
        vs = [
            torch.zeros(max_batch, self.cfg.n_kv_heads, max_seq, self.cfg.head_dim, dtype=dtype)
            for _ in range(self.cfg.n_layers)
        ]
        return ks, vs

    def forward(
        self,
        input_ids: torch.Tensor,
        start_pos: int,
        k_caches: List[torch.Tensor],
        v_caches: List[torch.Tensor],
        static_mask: Optional[torch.Tensor] = None,
    ) -> torch.Tensor:
        seqlen = input_ids.shape[1]
        x = self.embed_tokens(input_ids)
        cos = self.rope_cos[start_pos : start_pos + seqlen].unsqueeze(0).unsqueeze(0)
        sin = self.rope_sin[start_pos : start_pos + seqlen].unsqueeze(0).unsqueeze(0)
        if cos.dtype != x.dtype:
            cos = cos.to(x.dtype)
            sin = sin.to(x.dtype)
        for li, layer in enumerate(self.layers):
            x = layer(x, cos, sin, k_caches[li], v_caches[li], start_pos, static_mask)
        last_h = self.norm(x[:, -1:, :])
        return self.lm_head(last_h).squeeze(1)


# ---------------------------------------------------------------------------
# Mode builder, timing, and parity helpers
# ---------------------------------------------------------------------------


def make_prompt_tokens(prompt_len: int, vocab_size: int, start: int = 1) -> List[int]:
    m = min(vocab_size - 2, 200) if vocab_size > 4 else max(1, vocab_size - 1)
    return [1 + ((start + i) % m) for i in range(prompt_len)]


def linear_param_count(cfg: LlamaScaleConfig) -> int:
    kvd = cfg.n_kv_heads * cfg.head_dim
    per_layer = (
        cfg.d_model * cfg.d_model
        + kvd * cfg.d_model
        + kvd * cfg.d_model
        + cfg.d_model * cfg.d_model
        + cfg.d_ff * cfg.d_model
        + cfg.d_ff * cfg.d_model
        + cfg.d_model * cfg.d_ff
    )
    return cfg.n_layers * per_layer


def _replace_linear_with_onednn(model: LlamaScaleModel, include_layers: bool, include_head: bool) -> None:
    if not _has_mkldnn_linear():
        return
    if include_layers:
        for layer in model.layers:
            for mod, names in (
                (layer.self_attn, ("q_proj", "k_proj", "v_proj", "o_proj")),
                (layer.mlp, ("gate_proj", "up_proj", "down_proj")),
            ):
                for nm in names:
                    lin = getattr(mod, nm)
                    setattr(mod, nm, OneDNNLinear(lin.weight))
    if include_head:
        model.lm_head = OneDNNLinear(model.embed_tokens.weight)


def prepare_model(cfg: LlamaScaleConfig, seed: int, mode: str) -> Tuple[nn.Module, torch.dtype, int, bool]:
    """Builds the requested PyTorch execution mode.

    Returns (model, act_dtype, linear_bytes, use_static_mask).
    """
    base = LlamaScaleModel(cfg, seed)
    base.eval()
    lin_params = linear_param_count(cfg)

    if mode == "fp32":
        return base, torch.float32, lin_params * 4, False
    if mode == "fp32_onednn":
        _replace_linear_with_onednn(base, include_layers=True, include_head=True)
        return base, torch.float32, lin_params * 4, False
    if mode == "bf16":
        model = base.to(torch.bfloat16)
        return model, torch.bfloat16, lin_params * 2, False
    if mode == "bf16_onednn":
        model = base.to(torch.bfloat16)
        _replace_linear_with_onednn(model, include_layers=True, include_head=True)
        return model, torch.bfloat16, lin_params * 2, False
    if mode == "int8":
        for li in range(len(base.layers)):
            base.layers[li] = torch.ao.quantization.quantize_dynamic(
                base.layers[li], {nn.Linear}, dtype=torch.qint8
            )
        return base, torch.float32, lin_params * 1, False
    if mode == "int8_onednn_head":
        for li in range(len(base.layers)):
            base.layers[li] = torch.ao.quantization.quantize_dynamic(
                base.layers[li], {nn.Linear}, dtype=torch.qint8
            )
        _replace_linear_with_onednn(base, include_layers=False, include_head=True)
        return base, torch.float32, lin_params * 1, False
    if mode == "compile_bf16":
        model = base.to(torch.bfloat16)
        compiled = torch.compile(model, mode="default")
        return compiled, torch.bfloat16, lin_params * 2, True
    if mode == "compile_fp32":
        compiled = torch.compile(base, mode="default")
        return compiled, torch.float32, lin_params * 4, True
    raise ValueError(f"Unsupported PT mode: {mode}")


def percentile(vals: List[float], p: float) -> float:
    s = sorted(vals)
    n = len(s)
    if n == 0:
        return 0.0
    idx = int(round(p * (n - 1)))
    idx = max(0, min(n - 1, idx))
    return float(s[idx])


def run_generate_once(
    model: nn.Module,
    raw_model: LlamaScaleModel,
    act_dtype: torch.dtype,
    prompts: List[List[int]],
    max_new: int,
    kv_buf: Tuple[List[torch.Tensor], List[torch.Tensor]],
    use_static_mask: bool = False,
) -> Tuple[float, float, List[List[int]], torch.Tensor]:
    """Runs prefill + greedy decode for a batch of equal-length prompts.

    Returns (ttft_ms, decode_ms, generated_ids_per_seq, first_seq_prefill_logits_f32).
    """
    bsz = len(prompts)
    plen = len(prompts[0])
    ks, vs = kv_buf
    max_seq = ks[0].shape[2]
    inp = torch.tensor(prompts, dtype=torch.long)

    with torch.inference_mode():
        t0 = time.perf_counter()
        if use_static_mask:
            q_pos = torch.arange(0, plen)[:, None]
            k_pos = torch.arange(0, max_seq)[None, :]
            pf_mask = (k_pos <= q_pos).unsqueeze(0).unsqueeze(0)
            logits = model(inp, 0, ks, vs, pf_mask)
        else:
            logits = model(inp, 0, ks, vs)
        next_tok = torch.argmax(logits, dim=-1)
        t1 = time.perf_counter()

        first_logits = logits[0].float().clone()
        gen: List[List[int]] = [[int(next_tok[b].item())] for b in range(bsz)]

        dec_mask = torch.zeros(1, 1, 1, max_seq, dtype=torch.bool) if use_static_mask else None
        if dec_mask is not None:
            dec_mask[..., :plen] = True

        pos = plen
        t2 = time.perf_counter()
        for _ in range(max_new - 1):
            step_in = next_tok.unsqueeze(1)
            if dec_mask is not None:
                dec_mask[..., pos] = True
                logits = model(step_in, pos, ks, vs, dec_mask)
            else:
                logits = model(step_in, pos, ks, vs)
            next_tok = torch.argmax(logits, dim=-1)
            for b in range(bsz):
                gen[b].append(int(next_tok[b].item()))
            pos += 1
        t3 = time.perf_counter()

    ttft_ms = (t1 - t0) * 1000.0
    dec_ms = (t3 - t2) * 1000.0
    return ttft_ms, dec_ms, gen, first_logits


def _top5_ids(logits_1d: torch.Tensor) -> List[int]:
    k = min(5, int(logits_1d.numel()))
    _, idx = torch.topk(logits_1d, k, largest=True, sorted=True)
    return [int(x) for x in idx.tolist()]


def _env_provenance() -> Dict[str, object]:
    return {
        "torch_version": torch.__version__,
        "python_executable": os.path.basename(sys.executable),
        "threads": torch.get_num_threads(),
        "omp_num_threads": os.environ.get("OMP_NUM_THREADS", ""),
        "mkl_num_threads": os.environ.get("MKL_NUM_THREADS", ""),
        "openblas_num_threads": os.environ.get("OPENBLAS_NUM_THREADS", ""),
        "mkldnn": bool(torch.backends.mkldnn.is_available()),
        "mkldnn_linear_pointwise": _has_mkldnn_linear(),
    }


# ---------------------------------------------------------------------------
# Separate BF16 GEMM Roofline Microbenchmark (matched 7*L + lm_head projections)
# ---------------------------------------------------------------------------


def run_bf16_gemm_micro_worker(cfg: LlamaScaleConfig, seed: int) -> None:
    """Persistent worker running ONLY the 7*L linear GEMMs + lm_head in BF16.

    Apples-to-apples counterpart to Alien-ML's BF16 GEMM roofline microbench
    (explicitly separated from full-model Transformer benchmarks).
    """
    d = cfg.d_model
    ff = cfg.d_ff
    kvd = cfg.n_kv_heads * cfg.head_dim
    v = cfg.vocab_size
    use_onednn = _has_mkldnn_linear()

    def make_w(rows: int, cols: int, kid: int, sc: float) -> object:
        w = det_nonperiodic_2d(rows, cols, seed, kid, sc).to(torch.bfloat16)
        if use_onednn:
            return torch.ops.mkldnn._reorder_linear_weight(w.contiguous(), 1)
        return w

    layer_ws = []
    for li in range(cfg.n_layers):
        kb = 100 + li * 16
        layer_ws.append(
            (
                make_w(d, d, kb + 2, 1.0 / math.sqrt(float(d))),
                make_w(kvd, d, kb + 3, 1.0 / math.sqrt(float(d))),
                make_w(kvd, d, kb + 4, 1.0 / math.sqrt(float(d))),
                make_w(d, d, kb + 5, 1.2 / math.sqrt(float(d))),
                make_w(ff, d, kb + 6, 1.2 / math.sqrt(float(d))),
                make_w(ff, d, kb + 7, 1.2 / math.sqrt(float(d))),
                make_w(d, ff, kb + 8, 1.2 / math.sqrt(float(ff))),
            )
        )
    lm_w = make_w(v, d, 0, 0.1 / math.sqrt(float(d)))
    x_cache: Dict[int, torch.Tensor] = {}

    def run_lin(x: torch.Tensor, w: object) -> torch.Tensor:
        if use_onednn:
            return torch.ops.mkldnn._linear_pointwise(x, w, None, "none", [], "")
        return F.linear(x, w)  # type: ignore[arg-type]

    ready = _env_provenance()
    ready.update({"ready": True, "mode": "bf16_gemm_micro", "linear_bytes": linear_param_count(cfg) * 2})
    print(json.dumps(ready), flush=True)

    for raw in sys.stdin:
        line = raw.strip()
        if not line:
            continue
        if line == "QUIT":
            break
        parts = line.split()
        if parts[0] == "GEMM_STACK":
            m_pf = int(parts[1])
            if m_pf not in x_cache:
                x_cache[m_pf] = torch.full((m_pf, d), 0.1, dtype=torch.bfloat16)
            if 1 not in x_cache:
                x_cache[1] = torch.full((1, d), 0.1, dtype=torch.bfloat16)
            x_pf = x_cache[m_pf]
            x_dec = x_cache[1]
            with torch.inference_mode():
                t0 = time.perf_counter()
                for q, k, vw, o, g, u, dn in layer_ws:
                    _ = run_lin(x_pf, q)
                    _ = run_lin(x_pf, k)
                    _ = run_lin(x_pf, vw)
                    _ = run_lin(x_pf, o)
                    gh = run_lin(x_pf, g)
                    _ = run_lin(x_pf, u)
                    _ = run_lin(gh, dn)
                _ = run_lin(x_dec, lm_w)
                t1 = time.perf_counter()
                for q, k, vw, o, g, u, dn in layer_ws:
                    _ = run_lin(x_dec, q)
                    _ = run_lin(x_dec, k)
                    _ = run_lin(x_dec, vw)
                    _ = run_lin(x_dec, o)
                    gh = run_lin(x_dec, g)
                    _ = run_lin(x_dec, u)
                    _ = run_lin(gh, dn)
                _ = run_lin(x_dec, lm_w)
                t2 = time.perf_counter()
            print(
                json.dumps(
                    {
                        "ok": True,
                        "pf_ms": (t1 - t0) * 1000.0,
                        "dec_ms": (t2 - t1) * 1000.0,
                    }
                ),
                flush=True,
            )
        else:
            print(json.dumps({"ok": False, "error": f"unknown cmd: {parts[0]}"}), flush=True)


# ---------------------------------------------------------------------------
# Standalone benchmark mode
# ---------------------------------------------------------------------------


def bench_mode(
    cfg: LlamaScaleConfig,
    seed: int,
    mode: str,
    prompt_len: int,
    max_new: int,
    reps: int,
    warmup: int,
    batch_sizes: List[int],
    collect_parity: bool,
    parity_bin: str = "",
    start_tok: int = 1,
) -> Dict[str, object]:
    t_init0 = time.perf_counter()
    model, act_dtype, lin_bytes, use_static_mask = prepare_model(cfg, seed, mode)
    raw_model = model._orig_mod if hasattr(model, "_orig_mod") else model  # type: ignore[attr-defined]
    init_ms = (time.perf_counter() - t_init0) * 1000.0

    max_bs = max(batch_sizes) if batch_sizes else 1
    max_seq = prompt_len + max_new + 8
    kv_buf = raw_model.alloc_kv(max_bs, max_seq, act_dtype)
    prompt = make_prompt_tokens(prompt_len, cfg.vocab_size, start=start_tok)

    for _ in range(warmup):
        run_generate_once(model, raw_model, act_dtype, [prompt], max_new, kv_buf, use_static_mask)

    ttft_list: List[float] = []
    tpot_list: List[float] = []
    tput_list: List[float] = []
    prefill_tps_list: List[float] = []
    parity_gen: List[int] = []
    parity_top5: List[int] = []
    parity_argmax: int = -1

    dec_steps = max(1, max_new - 1)
    for r in range(reps):
        ttft_ms, dec_ms, gen, logits0 = run_generate_once(
            model, raw_model, act_dtype, [prompt], max_new, kv_buf, use_static_mask
        )
        tpot_ms = dec_ms / float(dec_steps)
        tput = (1000.0 / tpot_ms) if tpot_ms > 0.0 else 0.0
        pf_tps = (float(prompt_len) * 1000.0 / ttft_ms) if ttft_ms > 0.0 else 0.0
        ttft_list.append(ttft_ms)
        tpot_list.append(tpot_ms)
        tput_list.append(tput)
        prefill_tps_list.append(pf_tps)
        if r == 0 and collect_parity:
            parity_gen = gen[0]
            parity_top5 = _top5_ids(logits0)
            parity_argmax = parity_top5[0] if parity_top5 else -1
            if parity_bin:
                logits0.contiguous().numpy().astype("<f4").tofile(parity_bin)

    batch_metrics: Dict[str, Dict[str, float]] = {}
    for bs in batch_sizes:
        if bs <= 1:
            continue
        prompts_b = [make_prompt_tokens(prompt_len, cfg.vocab_size, start=start_tok + b * 7) for b in range(bs)]
        run_generate_once(model, raw_model, act_dtype, prompts_b, max_new, kv_buf, use_static_mask)
        b_dec_ms: List[float] = []
        b_ttft_ms: List[float] = []
        for _ in range(max(1, min(reps, 5))):
            tm, dm, _, _ = run_generate_once(
                model, raw_model, act_dtype, prompts_b, max_new, kv_buf, use_static_mask
            )
            b_ttft_ms.append(tm)
            b_dec_ms.append(dm)
        med_dm = percentile(b_dec_ms, 0.5)
        med_tm = percentile(b_ttft_ms, 0.5)
        step_ms = med_dm / float(dec_steps)
        agg_tps = (float(bs) * 1000.0 / step_ms) if step_ms > 0.0 else 0.0
        batch_metrics[str(bs)] = {
            "batch_size": bs,
            "median_ttft_ms": med_tm,
            "median_step_ms": step_ms,
            "agg_decode_tok_per_sec": agg_tps,
        }

    out: Dict[str, object] = {
        "mode": mode,
        "init_ms": init_ms,
        "median_ttft_ms": percentile(ttft_list, 0.5),
        "p95_ttft_ms": percentile(ttft_list, 0.95),
        "prefill_tok_per_sec": percentile(prefill_tps_list, 0.5),
        "median_tpot_ms": percentile(tpot_list, 0.5),
        "p95_tpot_ms": percentile(tpot_list, 0.95),
        "decode_tok_per_sec": percentile(tput_list, 0.5),
        "linear_bytes": lin_bytes,
        "batch": batch_metrics,
    }
    if collect_parity:
        out["parity"] = {
            "prompt_len": prompt_len,
            "max_new": max_new,
            "start_tok": start_tok,
            "vocab_size": cfg.vocab_size,
            "prefill_argmax": parity_argmax,
            "top5_ids": parity_top5,
            "gen_ids": parity_gen,
            "unique_gen_tokens": len(set(parity_gen)),
            "parity_bin": parity_bin,
        }
    return out


# ---------------------------------------------------------------------------
# Persistent line-protocol worker for interleaved A/B rounds driven by Alien
# ---------------------------------------------------------------------------


def run_worker(cfg: LlamaScaleConfig, seed: int, mode: str, max_batch: int, max_seq: int) -> None:
    """Long-lived stdin/stdout worker so Alien can interleave ALN/PT rounds."""
    if mode == "bf16_gemm_micro":
        run_bf16_gemm_micro_worker(cfg, seed)
        return

    model, act_dtype, lin_bytes, use_static_mask = prepare_model(cfg, seed, mode)
    raw_model = model._orig_mod if hasattr(model, "_orig_mod") else model  # type: ignore[attr-defined]
    kv_buf = raw_model.alloc_kv(max_batch, max_seq, act_dtype)
    ready = _env_provenance()
    ready.update({"ready": True, "mode": mode, "linear_bytes": lin_bytes})
    print(json.dumps(ready), flush=True)

    for raw in sys.stdin:
        line = raw.strip()
        if not line:
            continue
        if line == "QUIT":
            break
        parts = line.split()
        cmd = parts[0]
        if cmd == "RUN":
            # RUN <prompt_len> <max_new> <batch_size> <start_tok> <want_parity> [parity_bin_path]
            plen = int(parts[1])
            mnew = int(parts[2])
            bs = int(parts[3])
            st = int(parts[4])
            want_par = int(parts[5]) != 0
            pbin = parts[6] if len(parts) > 6 else ""
            prompts = [make_prompt_tokens(plen, cfg.vocab_size, start=st + b * 7) for b in range(bs)]
            ttft_ms, dec_ms, gen, logits0 = run_generate_once(
                model, raw_model, act_dtype, prompts, mnew, kv_buf, use_static_mask
            )
            dec_steps = max(1, mnew - 1)
            tpot_ms = dec_ms / float(dec_steps)
            resp: Dict[str, object] = {
                "ok": True,
                "ttft_ms": ttft_ms,
                "dec_ms": dec_ms,
                "tpot_ms": tpot_ms,
                "decode_tok_per_sec": (float(bs) * 1000.0 / tpot_ms) if tpot_ms > 0.0 else 0.0,
                "prefill_tok_per_sec": (float(bs * plen) * 1000.0 / ttft_ms) if ttft_ms > 0.0 else 0.0,
            }
            if want_par:
                top5 = _top5_ids(logits0)
                resp["prefill_argmax"] = top5[0] if top5 else -1
                resp["top5_ids"] = top5
                resp["gen_ids"] = gen[0]
                resp["unique_gen_tokens"] = len(set(gen[0]))
                if pbin:
                    logits0.contiguous().numpy().astype("<f4").tofile(pbin)
                    resp["parity_bin"] = pbin
            print(json.dumps(resp), flush=True)
        else:
            print(json.dumps({"ok": False, "error": f"unknown cmd: {cmd}"}), flush=True)


# ---------------------------------------------------------------------------
# CLI entrypoint
# ---------------------------------------------------------------------------


def parse_args() -> argparse.Namespace:
    ap = argparse.ArgumentParser(description="Matched PyTorch CPU Llama-3 scale inference benchmark")
    ap.add_argument("--model", choices=["mini", "1b", "3b"], default="mini")
    ap.add_argument("--layers", type=int, default=0, help="Override layer count (0 = preset full depth)")
    ap.add_argument("--vocab", type=int, default=0, help="Override vocab size (0 = preset vocab)")
    ap.add_argument("--seed", type=int, default=42)
    ap.add_argument("--threads", type=int, default=8)
    ap.add_argument("--modes", type=str, default="fp32,fp32_onednn,bf16,int8,int8_onednn_head")
    ap.add_argument("--prompt-len", type=int, default=32)
    ap.add_argument("--max-new", type=int, default=16)
    ap.add_argument("--start-tok", type=int, default=1)
    ap.add_argument("--reps", type=int, default=5)
    ap.add_argument("--warmup", type=int, default=1)
    ap.add_argument("--batch-sizes", type=str, default="1,4")
    ap.add_argument("--parity", action="store_true", help="Include top-5, greedy tokens, and optional binary logits")
    ap.add_argument("--parity-bin", type=str, default="", help="Optional raw f32 output path for full-vocab logits")
    ap.add_argument("--json", type=str, default="", help="Optional output JSON path")
    ap.add_argument("--worker", action="store_true", help="Run as persistent stdin/stdout worker")
    ap.add_argument("--worker-mode", type=str, default="fp32")
    ap.add_argument("--max-batch", type=int, default=8)
    return ap.parse_args()


def main() -> int:
    args = parse_args()
    torch.set_num_threads(args.threads)
    cfg = resolve_config(args.model, args.layers, args.vocab)

    if args.worker:
        max_seq = max(args.prompt_len + args.max_new + 16, 256)
        run_worker(cfg, args.seed, args.worker_mode, args.max_batch, max_seq)
        return 0

    modes = [m.strip() for m in args.modes.split(",") if m.strip()]
    batch_sizes = [int(x.strip()) for x in args.batch_sizes.split(",") if x.strip()]

    results: Dict[str, object] = {}
    for m in modes:
        results[m] = bench_mode(
            cfg=cfg,
            seed=args.seed,
            mode=m,
            prompt_len=args.prompt_len,
            max_new=args.max_new,
            reps=args.reps,
            warmup=args.warmup,
            batch_sizes=batch_sizes,
            collect_parity=args.parity or (m == "fp32"),
            parity_bin=args.parity_bin if (m == "fp32" or len(modes) == 1) else "",
            start_tok=args.start_tok,
        )

    payload = {
        "engine": "pytorch",
        **_env_provenance(),
        "model": {
            "preset": args.model,
            "name": cfg.name,
            "d_model": cfg.d_model,
            "n_layers": cfg.n_layers,
            "n_heads": cfg.n_heads,
            "n_kv_heads": cfg.n_kv_heads,
            "head_dim": cfg.head_dim,
            "d_ff": cfg.d_ff,
            "vocab_size": cfg.vocab_size,
            "rope_theta": cfg.rope_theta,
            "norm_eps": cfg.norm_eps,
        },
        "prompt_len": args.prompt_len,
        "max_new": args.max_new,
        "reps": args.reps,
        "results": results,
    }

    if args.json:
        os.makedirs(os.path.dirname(os.path.abspath(args.json)), exist_ok=True)
        write_compact_json(args.json, payload)

    print(format_compact_json(payload), end="")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
