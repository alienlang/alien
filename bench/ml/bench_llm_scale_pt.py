#!/usr/bin/env python3
"""bench/ml/bench_llm_scale_pt.py -- Matched PyTorch CPU Llama-3 scale inference reference.

Implements exact Llama-3.2-1B, Llama-3.2-3B, and miniature parity architectures
(RMSNorm, NeoX/HF half-split RoPE, GQA with static KV cache, SwiGLU MLP, tied
LM head) under torch.inference_mode() across FP32, BF16, dynamic INT8, and
optional torch.compile modes.

Uses the exact same deterministic LCG weight generator as
bench/ml/bench_llm_scale_cpu.aln so Alien-ML and PyTorch share bit-identical
FP32 weights for numerical parity verification and apples-to-apples timing.

Supports standalone JSON/table execution and a persistent line-protocol
`--worker` mode for strictly interleaved A/B rounds driven by Alien.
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
from typing import Dict, List, Optional, Tuple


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
# Deterministic shared weight generator (bit-identical to Alien-ML harness)
# ---------------------------------------------------------------------------

LCG_MULT = 1664525
LCG_INC = 1013904223
LCG_MASK = 0x7FFFFFFF


def _lcg_init(base_seed: int, key_id: int) -> int:
    return (base_seed * 131071 + key_id * 65537 + 12345) & LCG_MASK


def _lcg_f32_array(n: int, base_seed: int, key_id: int, scale: float, bias: float = 0.0) -> np.ndarray:
    """Generates n deterministic f32 values matching Alien-ML's exact LCG formula."""
    s = _lcg_init(base_seed, key_id)
    out = np.empty(n, dtype=np.float32)
    # Tight Python loop for small tiles (<= 131072 floats -> ~8 ms in CPython 3.12).
    mult = LCG_MULT
    inc = LCG_INC
    mask = LCG_MASK
    for i in range(n):
        s = (s * mult + inc) & mask
        u = ((s % 10007) / 10007.0) * 2.0 - 1.0
        out[i] = np.float32(bias + u * scale)
    return out


def det_norm_weight(d: int, base_seed: int, key_id: int) -> torch.Tensor:
    arr = _lcg_f32_array(d, base_seed, key_id, scale=0.05, bias=1.0)
    return torch.from_numpy(arr)


def det_row_scales(rows: int, base_seed: int, key_id: int) -> np.ndarray:
    """Per-row scale factors in [0.9, 1.1) so tiled rows remain distinct."""
    return _lcg_f32_array(rows, base_seed, key_id + 50000, scale=0.1, bias=1.0)


def det_linear_weight(rows: int, cols: int, base_seed: int, key_id: int, is_embed: bool = False) -> torch.Tensor:
    """Builds a [rows, cols] f32 weight matrix bit-identical to bench_llm_scale_cpu.aln."""
    scale = 0.1 if is_embed else (0.35 / math.sqrt(float(cols)))
    total = rows * cols
    if total <= 131072 or (rows % 16 != 0):
        arr = _lcg_f32_array(total, base_seed, key_id, scale=scale, bias=0.0).reshape(rows, cols)
        return torch.from_numpy(arr)
    tile_rows = 16
    tile = _lcg_f32_array(tile_rows * cols, base_seed, key_id, scale=scale, bias=0.0).reshape(tile_rows, cols)
    reps = rows // tile_rows
    mat = np.tile(tile, (reps, 1))
    if is_embed:
        rscales = det_row_scales(rows, base_seed, key_id)
        mat = (mat * rscales[:, None]).astype(np.float32)
    return torch.from_numpy(np.ascontiguousarray(mat, dtype=np.float32))


# ---------------------------------------------------------------------------
# Exact Llama-3 PyTorch inference model (static KV cache + GQA + NeoX RoPE)
# ---------------------------------------------------------------------------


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
        self.q_proj = nn.Linear(cfg.d_model, cfg.d_model, bias=False, device=device)
        self.k_proj = nn.Linear(cfg.d_model, self.kvd, bias=False, device=device)
        self.v_proj = nn.Linear(cfg.d_model, self.kvd, bias=False, device=device)
        self.o_proj = nn.Linear(cfg.d_model, cfg.d_model, bias=False, device=device)

    def forward(
        self,
        x: torch.Tensor,
        cos: torch.Tensor,
        sin: torch.Tensor,
        k_cache: torch.Tensor,
        v_cache: torch.Tensor,
        start_pos: int,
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

        k_cur = k_cache[:bsz, :, :end_pos, :]
        v_cur = v_cache[:bsz, :, :end_pos, :]

        if seqlen > 1 and start_pos == 0:
            out = F.scaled_dot_product_attention(
                q, k_cur, v_cur, is_causal=True, enable_gqa=(self.n_heads != self.n_kv_heads)
            )
        elif seqlen == 1:
            out = F.scaled_dot_product_attention(
                q, k_cur, v_cur, is_causal=False, enable_gqa=(self.n_heads != self.n_kv_heads)
            )
        else:
            q_pos = torch.arange(start_pos, end_pos, device=x.device)[:, None]
            k_pos = torch.arange(0, end_pos, device=x.device)[None, :]
            mask = k_pos <= q_pos
            out = F.scaled_dot_product_attention(
                q, k_cur, v_cur, attn_mask=mask, is_causal=False, enable_gqa=(self.n_heads != self.n_kv_heads)
            )

        out = out.transpose(1, 2).contiguous().view(bsz, seqlen, self.n_heads * self.head_dim)
        return self.o_proj(out)


class LlamaMLP(nn.Module):
    def __init__(self, cfg: LlamaScaleConfig, device: Optional[str] = None) -> None:
        super().__init__()
        self.gate_proj = nn.Linear(cfg.d_model, cfg.d_ff, bias=False, device=device)
        self.up_proj = nn.Linear(cfg.d_model, cfg.d_ff, bias=False, device=device)
        self.down_proj = nn.Linear(cfg.d_ff, cfg.d_model, bias=False, device=device)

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
    ) -> torch.Tensor:
        x = x + self.self_attn(self.input_layernorm(x), cos, sin, k_cache, v_cache, start_pos)
        x = x + self.mlp(self.post_attention_layernorm(x))
        return x


class LlamaScaleModel(nn.Module):
    def __init__(self, cfg: LlamaScaleConfig, seed: int) -> None:
        super().__init__()
        self.cfg = cfg
        # Construct modules on meta device first so we never double-allocate 3B random tensors.
        self.embed_tokens = nn.Embedding(cfg.vocab_size, cfg.d_model, device="meta")
        self.layers = nn.ModuleList([LlamaLayer(cfg, device="meta") for _ in range(cfg.n_layers)])
        self.norm = LlamaRMSNorm(cfg.d_model, cfg.norm_eps, device="meta")
        self.lm_head = nn.Linear(cfg.d_model, cfg.vocab_size, bias=False, device="meta")
        cos, sin = build_rope_tables(cfg.max_seq_len, cfg.head_dim, cfg.rope_theta)
        self.register_buffer("rope_cos", cos, persistent=False)
        self.register_buffer("rope_sin", sin, persistent=False)
        self._init_deterministic_weights(seed)

    def _init_deterministic_weights(self, seed: int) -> None:
        cfg = self.cfg
        kvd = cfg.n_kv_heads * cfg.head_dim
        emb = det_linear_weight(cfg.vocab_size, cfg.d_model, seed, 0, is_embed=True)
        self.embed_tokens.weight = nn.Parameter(emb, requires_grad=False)
        self.lm_head.weight = self.embed_tokens.weight
        self.norm.weight = nn.Parameter(det_norm_weight(cfg.d_model, seed, 1), requires_grad=False)
        for li, layer in enumerate(self.layers):
            kb = 100 + li * 16
            layer.input_layernorm.weight = nn.Parameter(det_norm_weight(cfg.d_model, seed, kb + 0), requires_grad=False)
            layer.post_attention_layernorm.weight = nn.Parameter(
                det_norm_weight(cfg.d_model, seed, kb + 1), requires_grad=False
            )
            layer.self_attn.q_proj.weight = nn.Parameter(
                det_linear_weight(cfg.d_model, cfg.d_model, seed, kb + 2), requires_grad=False
            )
            layer.self_attn.k_proj.weight = nn.Parameter(
                det_linear_weight(kvd, cfg.d_model, seed, kb + 3), requires_grad=False
            )
            layer.self_attn.v_proj.weight = nn.Parameter(
                det_linear_weight(kvd, cfg.d_model, seed, kb + 4), requires_grad=False
            )
            layer.self_attn.o_proj.weight = nn.Parameter(
                det_linear_weight(cfg.d_model, cfg.d_model, seed, kb + 5), requires_grad=False
            )
            layer.mlp.gate_proj.weight = nn.Parameter(
                det_linear_weight(cfg.d_ff, cfg.d_model, seed, kb + 6), requires_grad=False
            )
            layer.mlp.up_proj.weight = nn.Parameter(
                det_linear_weight(cfg.d_ff, cfg.d_model, seed, kb + 7), requires_grad=False
            )
            layer.mlp.down_proj.weight = nn.Parameter(
                det_linear_weight(cfg.d_model, cfg.d_ff, seed, kb + 8), requires_grad=False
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
    ) -> torch.Tensor:
        seqlen = input_ids.shape[1]
        x = self.embed_tokens(input_ids)
        cos = self.rope_cos[start_pos : start_pos + seqlen].unsqueeze(0).unsqueeze(0)
        sin = self.rope_sin[start_pos : start_pos + seqlen].unsqueeze(0).unsqueeze(0)
        if cos.dtype != x.dtype:
            cos = cos.to(x.dtype)
            sin = sin.to(x.dtype)
        for li, layer in enumerate(self.layers):
            x = layer(x, cos, sin, k_caches[li], v_caches[li], start_pos)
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


def prepare_model(cfg: LlamaScaleConfig, seed: int, mode: str) -> Tuple[nn.Module, torch.dtype, int]:
    """Builds the requested PyTorch execution mode and returns (model, act_dtype, linear_bytes)."""
    base = LlamaScaleModel(cfg, seed)
    base.eval()
    lin_params = linear_param_count(cfg)

    if mode == "fp32":
        return base, torch.float32, lin_params * 4
    if mode == "bf16":
        model = base.to(torch.bfloat16)
        return model, torch.bfloat16, lin_params * 2
    if mode == "int8":
        # Quantize Transformer linear projections only (keep tied embedding / lm_head in fp32 like Alien-ML).
        qmodel = base
        for li in range(len(qmodel.layers)):
            qmodel.layers[li] = torch.ao.quantization.quantize_dynamic(
                qmodel.layers[li], {nn.Linear}, dtype=torch.qint8
            )
        return qmodel, torch.float32, lin_params * 1
    if mode == "compile_bf16":
        model = base.to(torch.bfloat16)
        compiled = torch.compile(model, mode="default")
        return compiled, torch.bfloat16, lin_params * 2
    if mode == "compile_fp32":
        compiled = torch.compile(base, mode="default")
        return compiled, torch.float32, lin_params * 4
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
) -> Tuple[float, float, List[List[int]], torch.Tensor]:
    """Runs prefill + greedy decode for a batch of equal-length prompts.

    Returns (ttft_ms, decode_ms, generated_ids_per_seq, first_seq_prefill_logits_f32).
    """
    bsz = len(prompts)
    plen = len(prompts[0])
    ks, vs = kv_buf
    inp = torch.tensor(prompts, dtype=torch.long)

    with torch.inference_mode():
        t0 = time.perf_counter()
        logits = model(inp, 0, ks, vs)
        next_tok = torch.argmax(logits, dim=-1)
        t1 = time.perf_counter()

        first_logits = logits[0].float().clone()
        gen: List[List[int]] = [[int(next_tok[b].item())] for b in range(bsz)]

        pos = plen
        t2 = time.perf_counter()
        for _ in range(max_new - 1):
            step_in = next_tok.unsqueeze(1)
            logits = model(step_in, pos, ks, vs)
            next_tok = torch.argmax(logits, dim=-1)
            for b in range(bsz):
                gen[b].append(int(next_tok[b].item()))
            pos += 1
        t3 = time.perf_counter()

    ttft_ms = (t1 - t0) * 1000.0
    dec_ms = (t3 - t2) * 1000.0
    return ttft_ms, dec_ms, gen, first_logits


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
) -> Dict[str, object]:
    t_init0 = time.perf_counter()
    model, act_dtype, lin_bytes = prepare_model(cfg, seed, mode)
    raw_model = model._orig_mod if hasattr(model, "_orig_mod") else model  # type: ignore[attr-defined]
    init_ms = (time.perf_counter() - t_init0) * 1000.0

    max_bs = max(batch_sizes) if batch_sizes else 1
    max_seq = prompt_len + max_new + 8
    kv_buf = raw_model.alloc_kv(max_bs, max_seq, act_dtype)
    prompt = make_prompt_tokens(prompt_len, cfg.vocab_size, start=1)

    # Warmup
    for _ in range(warmup):
        run_generate_once(model, raw_model, act_dtype, [prompt], max_new, kv_buf)

    ttft_list: List[float] = []
    tpot_list: List[float] = []
    tput_list: List[float] = []
    prefill_tps_list: List[float] = []
    parity_gen: List[int] = []
    parity_logits_head: List[float] = []
    parity_argmax: int = -1

    dec_steps = max(1, max_new - 1)
    for r in range(reps):
        ttft_ms, dec_ms, gen, logits0 = run_generate_once(model, raw_model, act_dtype, [prompt], max_new, kv_buf)
        tpot_ms = dec_ms / float(dec_steps)
        tput = (1000.0 / tpot_ms) if tpot_ms > 0.0 else 0.0
        pf_tps = (float(prompt_len) * 1000.0 / ttft_ms) if ttft_ms > 0.0 else 0.0
        ttft_list.append(ttft_ms)
        tpot_list.append(tpot_ms)
        tput_list.append(tput)
        prefill_tps_list.append(pf_tps)
        if r == 0 and collect_parity:
            parity_gen = gen[0]
            k_head = min(32, logits0.numel())
            parity_logits_head = [float(x) for x in logits0[:k_head].tolist()]
            parity_argmax = int(torch.argmax(logits0).item())

    batch_metrics: Dict[str, Dict[str, float]] = {}
    for bs in batch_sizes:
        if bs <= 1:
            continue
        prompts_b = [make_prompt_tokens(prompt_len, cfg.vocab_size, start=1 + b * 7) for b in range(bs)]
        run_generate_once(model, raw_model, act_dtype, prompts_b, max_new, kv_buf)
        b_dec_ms: List[float] = []
        b_ttft_ms: List[float] = []
        for _ in range(max(1, min(reps, 3))):
            tm, dm, _, _ = run_generate_once(model, raw_model, act_dtype, prompts_b, max_new, kv_buf)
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
            "prefill_argmax": parity_argmax,
            "gen_ids": parity_gen,
            "prefill_logits_head": parity_logits_head,
        }
    return out


# ---------------------------------------------------------------------------
# Persistent line-protocol worker for interleaved A/B rounds driven by Alien
# ---------------------------------------------------------------------------


def run_worker(cfg: LlamaScaleConfig, seed: int, mode: str, max_batch: int, max_seq: int) -> None:
    """Long-lived stdin/stdout worker so Alien can interleave ALN/PT rounds."""
    model, act_dtype, lin_bytes = prepare_model(cfg, seed, mode)
    raw_model = model._orig_mod if hasattr(model, "_orig_mod") else model  # type: ignore[attr-defined]
    kv_buf = raw_model.alloc_kv(max_batch, max_seq, act_dtype)
    print(
        json.dumps(
            {
                "ready": True,
                "torch_version": torch.__version__,
                "threads": torch.get_num_threads(),
                "mode": mode,
                "linear_bytes": lin_bytes,
            }
        ),
        flush=True,
    )

    for raw in sys.stdin:
        line = raw.strip()
        if not line:
            continue
        if line == "QUIT":
            break
        parts = line.split()
        cmd = parts[0]
        if cmd == "RUN":
            # RUN <prompt_len> <max_new> <batch_size> <start_tok> <want_parity>
            plen = int(parts[1])
            mnew = int(parts[2])
            bs = int(parts[3])
            st = int(parts[4])
            want_par = int(parts[5]) != 0
            prompts = [make_prompt_tokens(plen, cfg.vocab_size, start=st + b * 7) for b in range(bs)]
            ttft_ms, dec_ms, gen, logits0 = run_generate_once(model, raw_model, act_dtype, prompts, mnew, kv_buf)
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
                k_head = min(32, logits0.numel())
                resp["prefill_argmax"] = int(torch.argmax(logits0).item())
                resp["gen_ids"] = gen[0]
                resp["prefill_logits_head"] = [float(x) for x in logits0[:k_head].tolist()]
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
    ap.add_argument("--modes", type=str, default="fp32,bf16,int8")
    ap.add_argument("--prompt-len", type=int, default=32)
    ap.add_argument("--max-new", type=int, default=16)
    ap.add_argument("--reps", type=int, default=5)
    ap.add_argument("--warmup", type=int, default=1)
    ap.add_argument("--batch-sizes", type=str, default="1,4")
    ap.add_argument("--parity", action="store_true", help="Include logits head and greedy tokens in JSON")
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
        )

    payload = {
        "engine": "pytorch",
        "torch_version": torch.__version__,
        "python_executable": sys.executable,
        "threads": torch.get_num_threads(),
        "mkldnn": bool(torch.backends.mkldnn.is_available()),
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
        with open(args.json, "w", encoding="utf-8") as fh:
            json.dump(payload, fh, indent=2)
            fh.write("\n")

    print(json.dumps(payload, indent=2))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
