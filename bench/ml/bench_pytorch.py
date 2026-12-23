#!/usr/bin/env python3
"""bench/ml/bench_pytorch.py -- Reproducible PyTorch benchmark mirror of bench_ml.aln.

Mirrors the exact 5 workloads from bench/ml/bench_ml.aln on CPU or CUDA:
  1. gemm_f32_256             (256x256 single matmul + 8x256x256 batched bmm)
  2. minigpt_step_small       (2-layer MiniGPT V=256, T=32, D=64, H=4, B=2 fwd+bwd+AdamW)
  3. fused_rmsnorm_gelu_block (13-op RMSNorm+GELU block: eager vs torch.compile)
  4. gpt2_kv_decode           (2-layer GPT-2 16-token decode: KV-cache vs full recompute)
  5. cold_compile_plan        (torch.compile cold-start time on 13-op Transformer block)
"""

import argparse
import math
import resource
import statistics
import sys
import time
from pathlib import Path
from typing import Any, Dict, List, Optional, Tuple

import torch
import torch.nn as nn
import torch.nn.functional as F

sys.path.insert(0, str(Path(__file__).resolve().parents[0]))
from _bench_common import write_compact_json


def sync_device(device: torch.device) -> None:
    """Synchronizes CUDA stream when running on GPU."""
    if device.type == "cuda":
        torch.cuda.synchronize(device)


def reset_peak_mem(device: torch.device) -> None:
    """Resets CUDA peak allocated memory stats when on GPU."""
    if device.type == "cuda":
        torch.cuda.reset_peak_memory_stats(device)


def get_peak_bytes(device: torch.device) -> int:
    """Returns peak CUDA allocated bytes on GPU, or process max RSS bytes on CPU."""
    if device.type == "cuda":
        return int(torch.cuda.max_memory_allocated(device))
    # On Linux, ru_maxrss is in kilobytes.
    return int(resource.getrusage(resource.RUSAGE_SELF).ru_maxrss) * 1024


def safe_div(num: float, den: float) -> float:
    """Divides num by den, returning 0.0 when den <= 0."""
    return (num / den) if den > 0.0 else 0.0


def fmt_mb(b: int) -> str:
    """Formats a byte count as megabytes with 2 decimal places."""
    return f"{b / 1048576.0:.2f}"


# ---------------------------------------------------------------------------
# Benchmark 1: gemm_f32_256
# ---------------------------------------------------------------------------


def bench_gemm_f32_256(
    device: torch.device, warmup: int, iters: int
) -> Dict[str, Any]:
    """Benchmarks single 256x256 and batched 8x256x256 FP32 GEMM."""
    reset_peak_mem(device)
    torch.manual_seed(42)
    a = torch.randn(256, 256, dtype=torch.float32, device=device)
    b = torch.randn(256, 256, dtype=torch.float32, device=device)

    with torch.no_grad():
        for _ in range(warmup):
            _ = torch.matmul(a, b)
            sync_device(device)

        s_samples: List[float] = []
        for _ in range(iters):
            t0 = time.perf_counter_ns()
            _ = torch.matmul(a, b)
            sync_device(device)
            t1 = time.perf_counter_ns()
            s_samples.append((t1 - t0) / 1e6)

        del a, b

        ba = torch.randn(8, 256, 256, dtype=torch.float32, device=device)
        bb = torch.randn(8, 256, 256, dtype=torch.float32, device=device)

        for _ in range(warmup):
            _ = torch.bmm(ba, bb)
            sync_device(device)

        b_samples: List[float] = []
        for _ in range(iters):
            t0 = time.perf_counter_ns()
            _ = torch.bmm(ba, bb)
            sync_device(device)
            t1 = time.perf_counter_ns()
            b_samples.append((t1 - t0) / 1e6)

        peak = get_peak_bytes(device)
        del ba, bb

    s_med = float(statistics.median(s_samples))
    s_min = float(min(s_samples))
    b_med = float(statistics.median(b_samples))
    b_min = float(min(b_samples))
    flops_single = 2.0 * 256.0 * 256.0 * 256.0
    flops_batch = 8.0 * flops_single

    return {
        "median_ms": s_med,
        "min_ms": s_min,
        "gflops": safe_div(flops_single, s_med * 1e6),
        "batch_size": 8,
        "batch_median_ms": b_med,
        "batch_min_ms": b_min,
        "batch_gflops": safe_div(flops_batch, b_med * 1e6),
        "peak_bytes": peak,
    }


# ---------------------------------------------------------------------------
# Benchmark 2: minigpt_step_small (exact mirror of ml.nn MiniGPT)
# ---------------------------------------------------------------------------


def rmsnorm(x: torch.Tensor, w: torch.Tensor, eps: float = 1e-5) -> torch.Tensor:
    """Applies RMSNorm over the last dimension."""
    var = x.pow(2).mean(dim=-1, keepdim=True)
    return x * torch.rsqrt(var + eps) * w


def apply_neox_rope(x: torch.Tensor, rope_base: float = 10000.0) -> torch.Tensor:
    """Applies NeoX-style rotary position embeddings to (B, H, S, Dh)."""
    _, _, s, dh = x.shape
    half = dh // 2
    inv_freq = 1.0 / (
        rope_base
        ** (torch.arange(0, half, dtype=torch.float32, device=x.device) / half)
    )
    pos = torch.arange(s, dtype=torch.float32, device=x.device)
    freqs = torch.outer(pos, inv_freq)  # (S, half)
    cos = freqs.cos()[None, None, :, :]
    sin = freqs.sin()[None, None, :, :]
    x1 = x[..., :half]
    x2 = x[..., half:]
    return torch.cat([x1 * cos - x2 * sin, x1 * sin + x2 * cos], dim=-1)


class MiniGptBlock(nn.Module):
    """Pre-RMSNorm causal MHA (with NeoX RoPE) + SwiGLU block."""

    def __init__(self, d_model: int, n_heads: int, d_ff: int, rope_base: float, eps: float):
        super().__init__()
        self.d_model = d_model
        self.n_heads = n_heads
        self.head_dim = d_model // n_heads
        self.rope_base = rope_base
        self.eps = eps
        self.norm1_w = nn.Parameter(torch.ones(d_model))
        self.wq = nn.Linear(d_model, d_model, bias=False)
        self.wk = nn.Linear(d_model, d_model, bias=False)
        self.wv = nn.Linear(d_model, d_model, bias=False)
        self.wo = nn.Linear(d_model, d_model, bias=False)
        self.norm2_w = nn.Parameter(torch.ones(d_model))
        self.w_gate = nn.Linear(d_model, d_ff, bias=False)
        self.w_up = nn.Linear(d_model, d_ff, bias=False)
        self.w_down = nn.Linear(d_ff, d_model, bias=False)

    def forward(self, x: torch.Tensor) -> torch.Tensor:
        b, s, d = x.shape
        h1 = rmsnorm(x, self.norm1_w, self.eps)
        q = self.wq(h1).view(b, s, self.n_heads, self.head_dim).transpose(1, 2)
        k = self.wk(h1).view(b, s, self.n_heads, self.head_dim).transpose(1, 2)
        v = self.wv(h1).view(b, s, self.n_heads, self.head_dim).transpose(1, 2)
        q = apply_neox_rope(q, self.rope_base)
        k = apply_neox_rope(k, self.rope_base)
        attn = F.scaled_dot_product_attention(q, k, v, is_causal=True)
        merged = attn.transpose(1, 2).contiguous().view(b, s, d)
        x1 = x + self.wo(merged)
        h2 = rmsnorm(x1, self.norm2_w, self.eps)
        mlp = self.w_down(F.silu(self.w_gate(h2)) * self.w_up(h2))
        return x1 + mlp


class MiniGptModel(nn.Module):
    """2-layer MiniGPT matching ml.nn/minigpt-forward."""

    def __init__(
        self,
        vocab_size: int = 256,
        d_model: int = 64,
        n_heads: int = 4,
        n_layers: int = 2,
        d_ff: int = 128,
        rope_base: float = 10000.0,
        eps: float = 1e-5,
    ):
        super().__init__()
        self.tok_emb = nn.Embedding(vocab_size, d_model)
        self.blocks = nn.ModuleList(
            [
                MiniGptBlock(d_model, n_heads, d_ff, rope_base, eps)
                for _ in range(n_layers)
            ]
        )
        self.ln_f_w = nn.Parameter(torch.ones(d_model))
        self.lm_head = nn.Linear(d_model, vocab_size, bias=False)
        self.eps = eps

    def forward(self, input_ids: torch.Tensor) -> torch.Tensor:
        x = self.tok_emb(input_ids)
        for blk in self.blocks:
            x = blk(x)
        h = rmsnorm(x, self.ln_f_w, self.eps)
        return self.lm_head(h)


def bench_minigpt_step(
    device: torch.device, warmup: int, iters: int
) -> Dict[str, Any]:
    """Benchmarks 2-layer MiniGPT (V=256, T=32, D=64, H=4, B=2) fwd+bwd+AdamW."""
    reset_peak_mem(device)
    torch.manual_seed(42)
    model = MiniGptModel(
        vocab_size=256,
        d_model=64,
        n_heads=4,
        n_layers=2,
        d_ff=128,
        rope_base=10000.0,
        eps=1e-5,
    ).to(device)
    optimizer = torch.optim.AdamW(
        model.parameters(), lr=0.001, betas=(0.9, 0.999), eps=1e-8, weight_decay=0.01
    )

    batch_size, seq_len, vocab_size = 2, 32, 256
    in_vals = [
        [(b * 7 + s * 3 + 1) % vocab_size for s in range(seq_len)]
        for b in range(batch_size)
    ]
    tgt_vals = [
        [(b * 7 + (s + 1) * 3 + 1) % vocab_size for s in range(seq_len)]
        for b in range(batch_size)
    ]
    x_ids = torch.tensor(in_vals, dtype=torch.long, device=device)
    y_ids = torch.tensor(tgt_vals, dtype=torch.long, device=device)

    def one_step() -> float:
        optimizer.zero_grad(set_to_none=True)
        logits = model(x_ids)
        loss = F.cross_entropy(
            logits.view(-1, vocab_size), y_ids.view(-1), ignore_index=-100
        )
        loss.backward()
        torch.nn.utils.clip_grad_norm_(model.parameters(), 1.0)
        optimizer.step()
        sync_device(device)
        return float(loss.item())

    for _ in range(warmup):
        one_step()

    samples: List[float] = []
    loss_last = 0.0
    for _ in range(iters):
        t0 = time.perf_counter_ns()
        loss_last = one_step()
        t1 = time.perf_counter_ns()
        samples.append((t1 - t0) / 1e6)

    peak = get_peak_bytes(device)
    med = float(statistics.median(samples))
    mn = float(min(samples))
    tok_per_step = batch_size * seq_len

    return {
        "median_ms": med,
        "min_ms": mn,
        "tokens_per_step": tok_per_step,
        "tok_per_sec": safe_div(float(tok_per_step), med / 1000.0),
        "loss_last": loss_last,
        "peak_bytes": peak,
    }


# ---------------------------------------------------------------------------
# Benchmark 3 & 5: fused_rmsnorm_gelu_block and cold_compile_plan
# ---------------------------------------------------------------------------


def rmsnorm_gelu_block(
    x: torch.Tensor, w: torch.Tensor, b: torch.Tensor, res: torch.Tensor
) -> torch.Tensor:
    """13-op Transformer RMSNorm + GELU/SiLU/Tanh/ReLU residual block."""
    h0 = rmsnorm(x, w, 1e-5)
    t1 = h0 + b
    t2 = F.gelu(t1)
    t3 = t2 + res
    t4 = t3 * x
    t5 = t4 + b
    t6 = F.silu(t5)
    t7 = t6 + t3
    t8 = torch.tanh(t7)
    t9 = t8 * t2
    t10 = t9 + res
    t11 = F.relu(t10)
    return t11 + x


def cold_compile_block(
    x: torch.Tensor, w: torch.Tensor, b: torch.Tensor, res: torch.Tensor
) -> torch.Tensor:
    """Distinct 13-op Transformer block matching bench_ml.aln cold_compile_plan."""
    h0 = rmsnorm(x, w, 1e-5)
    t1 = h0 - b
    t2 = F.gelu(t1)
    t3 = t2 + res
    t4 = t3 * x
    t5 = t4 + b
    t6 = torch.sigmoid(t5)
    t7 = t6 + t3
    t8 = torch.tanh(t7)
    t9 = t8 * t2
    t10 = t9 + res
    t11 = F.silu(t10)
    return t11 + x


def bench_fused_rmsnorm_gelu(
    device: torch.device, warmup: int, iters: int
) -> Dict[str, Any]:
    """Benchmarks 13-op RMSNorm+GELU block: PyTorch eager vs torch.compile."""
    reset_peak_mem(device)
    torch.manual_seed(42)
    x = torch.randn(64, 256, dtype=torch.float32, device=device)
    w = torch.ones(256, dtype=torch.float32, device=device)
    b = torch.randn(256, dtype=torch.float32, device=device) * 0.05
    res = torch.randn(64, 256, dtype=torch.float32, device=device)

    with torch.no_grad():
        for _ in range(warmup):
            _ = rmsnorm_gelu_block(x, w, b, res)
            sync_device(device)

        eager_samples: List[float] = []
        for _ in range(iters):
            t0 = time.perf_counter_ns()
            _ = rmsnorm_gelu_block(x, w, b, res)
            sync_device(device)
            t1 = time.perf_counter_ns()
            eager_samples.append((t1 - t0) / 1e6)

    eager_med = float(statistics.median(eager_samples))
    eager_min = float(min(eager_samples))

    compile_available = False
    compile_skip_reason: Optional[str] = None
    compile_ms: Optional[float] = None
    fused_med: Optional[float] = None
    fused_min: Optional[float] = None
    speedup: Optional[float] = None

    try:
        if hasattr(torch, "_dynamo"):
            torch._dynamo.reset()
        t_c0 = time.perf_counter_ns()
        compiled_fn = torch.compile(rmsnorm_gelu_block)
        with torch.no_grad():
            _ = compiled_fn(x, w, b, res)
            sync_device(device)
        t_c1 = time.perf_counter_ns()
        compile_ms = (t_c1 - t_c0) / 1e6

        with torch.no_grad():
            for _ in range(warmup):
                _ = compiled_fn(x, w, b, res)
                sync_device(device)

            fused_samples: List[float] = []
            for _ in range(iters):
                t0 = time.perf_counter_ns()
                _ = compiled_fn(x, w, b, res)
                sync_device(device)
                t1 = time.perf_counter_ns()
                fused_samples.append((t1 - t0) / 1e6)

        fused_med = float(statistics.median(fused_samples))
        fused_min = float(min(fused_samples))
        speedup = safe_div(eager_med, fused_med)
        compile_available = True
    except Exception as exc:
        compile_skip_reason = f"{type(exc).__name__}: {exc}"

    peak = get_peak_bytes(device)
    return {
        "compile_available": compile_available,
        "compile_skip_reason": compile_skip_reason,
        "compile_ms": compile_ms,
        "eager_median_ms": eager_med,
        "eager_min_ms": eager_min,
        "fused_median_ms": fused_med,
        "fused_min_ms": fused_min,
        "speedup": speedup,
        "peak_bytes": peak,
    }


def bench_cold_compile_plan(device: torch.device, iters: int) -> Dict[str, Any]:
    """Benchmarks torch.compile cold-start time (reset + compile + first call)."""
    reset_peak_mem(device)
    torch.manual_seed(42)
    x = torch.randn(64, 256, dtype=torch.float32, device=device)
    w = torch.ones(256, dtype=torch.float32, device=device)
    b = torch.randn(256, dtype=torch.float32, device=device) * 0.05
    res = torch.randn(64, 256, dtype=torch.float32, device=device)

    try:
        samples: List[float] = []
        for _ in range(iters):
            if hasattr(torch, "_dynamo"):
                torch._dynamo.reset()
            t0 = time.perf_counter_ns()
            compiled_fn = torch.compile(cold_compile_block)
            with torch.no_grad():
                _ = compiled_fn(x, w, b, res)
                sync_device(device)
            t1 = time.perf_counter_ns()
            samples.append((t1 - t0) / 1e6)

        peak = get_peak_bytes(device)
        return {
            "compile_available": True,
            "compile_skip_reason": None,
            "first_cold_ms": float(samples[0]),
            "median_ms": float(statistics.median(samples)),
            "min_ms": float(min(samples)),
            "peak_bytes": peak,
        }
    except Exception as exc:
        return {
            "compile_available": False,
            "compile_skip_reason": f"{type(exc).__name__}: {exc}",
            "first_cold_ms": None,
            "median_ms": None,
            "min_ms": None,
            "peak_bytes": get_peak_bytes(device),
        }


# ---------------------------------------------------------------------------
# Benchmark 4: gpt2_kv_decode (exact mirror of ml.hf_gpt2)
# ---------------------------------------------------------------------------


class Gpt2Block(nn.Module):
    """GPT-2 Transformer block supporting both prefill and KV-cached decode."""

    def __init__(self, n_embd: int, n_head: int, eps: float):
        super().__init__()
        self.n_embd = n_embd
        self.n_head = n_head
        self.head_dim = n_embd // n_head
        self.ln_1 = nn.LayerNorm(n_embd, eps=eps)
        self.c_attn = nn.Linear(n_embd, 3 * n_embd, bias=True)
        self.c_proj = nn.Linear(n_embd, n_embd, bias=True)
        self.ln_2 = nn.LayerNorm(n_embd, eps=eps)
        self.mlp_fc = nn.Linear(n_embd, 4 * n_embd, bias=True)
        self.mlp_proj = nn.Linear(4 * n_embd, n_embd, bias=True)

    def forward(
        self,
        x: torch.Tensor,
        past_kv: Optional[Tuple[torch.Tensor, torch.Tensor]] = None,
    ) -> Tuple[torch.Tensor, Tuple[torch.Tensor, torch.Tensor]]:
        b, t, d = x.shape
        h1 = self.ln_1(x)
        qkv = self.c_attn(h1)
        q, k, v = qkv.split(d, dim=-1)
        q = q.view(b, t, self.n_head, self.head_dim).transpose(1, 2)
        k = k.view(b, t, self.n_head, self.head_dim).transpose(1, 2)
        v = v.view(b, t, self.n_head, self.head_dim).transpose(1, 2)

        if past_kv is not None:
            k_full = torch.cat([past_kv[0], k], dim=2)
            v_full = torch.cat([past_kv[1], v], dim=2)
            scores = torch.matmul(q, k_full.transpose(-2, -1)) / math.sqrt(
                self.head_dim
            )
            weights = F.softmax(scores, dim=-1)
            attn = torch.matmul(weights, v_full)
        else:
            k_full, v_full = k, v
            attn = F.scaled_dot_product_attention(q, k_full, v_full, is_causal=True)

        merged = attn.transpose(1, 2).contiguous().view(b, t, d)
        x1 = x + self.c_proj(merged)
        h2 = self.ln_2(x1)
        fc = F.gelu(self.mlp_fc(h2))
        x2 = x1 + self.mlp_proj(fc)
        return x2, (k_full, v_full)


class Gpt2Model(nn.Module):
    """2-layer GPT-2 matching ml.hf_gpt2 (V=256, pos=64, D=64, L=2, H=4)."""

    def __init__(
        self,
        vocab_size: int = 256,
        n_positions: int = 64,
        n_embd: int = 64,
        n_layer: int = 2,
        n_head: int = 4,
        eps: float = 1e-5,
    ):
        super().__init__()
        self.wte = nn.Embedding(vocab_size, n_embd)
        self.wpe = nn.Embedding(n_positions, n_embd)
        self.blocks = nn.ModuleList(
            [Gpt2Block(n_embd, n_head, eps) for _ in range(n_layer)]
        )
        self.ln_f = nn.LayerNorm(n_embd, eps=eps)

    def prefill(
        self, token_ids: torch.Tensor
    ) -> Tuple[torch.Tensor, List[Tuple[torch.Tensor, torch.Tensor]], int]:
        t = token_ids.shape[1]
        pos = torch.arange(t, dtype=torch.long, device=token_ids.device)
        x = self.wte(token_ids) + self.wpe(pos)
        kvs: List[Tuple[torch.Tensor, torch.Tensor]] = []
        for blk in self.blocks:
            x, kv = blk(x, None)
            kvs.append(kv)
        h = self.ln_f(x)
        logits = F.linear(h, self.wte.weight)
        return logits, kvs, t

    def decode_step(
        self,
        token_id: torch.Tensor,
        past_kvs: List[Tuple[torch.Tensor, torch.Tensor]],
        past_len: int,
    ) -> Tuple[torch.Tensor, List[Tuple[torch.Tensor, torch.Tensor]], int]:
        pos = torch.full((1,), past_len, dtype=torch.long, device=token_id.device)
        x = self.wte(token_id) + self.wpe(pos)
        new_kvs: List[Tuple[torch.Tensor, torch.Tensor]] = []
        for blk, pkv in zip(self.blocks, past_kvs):
            x, kv = blk(x, pkv)
            new_kvs.append(kv)
        h = self.ln_f(x)
        logits = F.linear(h, self.wte.weight)
        return logits, new_kvs, past_len + 1


def bench_gpt2_kv_decode(
    device: torch.device, warmup: int, iters: int
) -> Dict[str, Any]:
    """Benchmarks 16-token GPT-2 decode: KV-cached vs full-sequence recompute."""
    reset_peak_mem(device)
    torch.manual_seed(42)
    model = Gpt2Model(
        vocab_size=256, n_positions=64, n_embd=64, n_layer=2, n_head=4, eps=1e-5
    ).to(device)
    model.eval()

    all_ids = [1 + ((i * 5 + 3) % 255) for i in range(24)]
    prompt_t = torch.tensor([all_ids[:8]], dtype=torch.long, device=device)
    step_ts = [
        torch.tensor([[tok]], dtype=torch.long, device=device) for tok in all_ids[8:]
    ]
    recompute_seqs = [
        torch.tensor([all_ids[: 9 + i]], dtype=torch.long, device=device)
        for i in range(16)
    ]

    def run_kv() -> None:
        _, kvs, plen = model.prefill(prompt_t)
        for st in step_ts:
            _, kvs, plen = model.decode_step(st, kvs, plen)
        sync_device(device)

    def run_recompute() -> None:
        for seq_t in recompute_seqs:
            _, _, _ = model.prefill(seq_t)
        sync_device(device)

    with torch.no_grad():
        for _ in range(warmup):
            run_kv()

        kv_samples: List[float] = []
        for _ in range(iters):
            t0 = time.perf_counter_ns()
            run_kv()
            t1 = time.perf_counter_ns()
            kv_samples.append((t1 - t0) / 1e6)

        for _ in range(warmup):
            run_recompute()

        rc_samples: List[float] = []
        for _ in range(iters):
            t0 = time.perf_counter_ns()
            run_recompute()
            t1 = time.perf_counter_ns()
            rc_samples.append((t1 - t0) / 1e6)

    peak = get_peak_bytes(device)
    kv_med = float(statistics.median(kv_samples))
    kv_min = float(min(kv_samples))
    rc_med = float(statistics.median(rc_samples))
    rc_min = float(min(rc_samples))
    n_tok = 16

    return {
        "prompt_len": 8,
        "decode_tokens": n_tok,
        "kv_total_median_ms": kv_med,
        "kv_total_min_ms": kv_min,
        "kv_ms_per_tok": kv_med / n_tok,
        "kv_tok_per_sec": safe_div(float(n_tok), kv_med / 1000.0),
        "recompute_total_median_ms": rc_med,
        "recompute_total_min_ms": rc_min,
        "recompute_ms_per_tok": rc_med / n_tok,
        "recompute_tok_per_sec": safe_div(float(n_tok), rc_med / 1000.0),
        "speedup": safe_div(rc_med, kv_med),
        "peak_bytes": peak,
    }


# ---------------------------------------------------------------------------
# Main CLI
# ---------------------------------------------------------------------------


def main() -> int:
    parser = argparse.ArgumentParser(
        description="Reproducible PyTorch benchmark mirror of bench/ml/bench_ml.aln"
    )
    parser.add_argument(
        "--backend",
        choices=["cpu", "cuda", "auto"],
        default="cpu",
        help="Execution backend (default: cpu)",
    )
    parser.add_argument(
        "--device", type=int, default=0, help="CUDA device index (default: 0)"
    )
    parser.add_argument(
        "--iters", type=int, default=10, help="Timed iterations per benchmark"
    )
    parser.add_argument(
        "--warmup", type=int, default=3, help="Warmup iterations per benchmark"
    )
    parser.add_argument(
        "--json", dest="json_path", default=None, help="Optional JSON output path"
    )
    args = parser.parse_args()

    if args.iters < 1:
        print("Error: --iters must be >= 1", file=sys.stderr)
        return 2
    if args.warmup < 0:
        print("Error: --warmup must be >= 0", file=sys.stderr)
        return 2

    if args.backend == "cuda":
        if not torch.cuda.is_available():
            print("Error: --backend cuda requested, but CUDA is unavailable", file=sys.stderr)
            return 1
        actual_backend = "cuda"
        device = torch.device(f"cuda:{args.device}")
        device_name = torch.cuda.get_device_name(device)
    elif args.backend == "auto" and torch.cuda.is_available():
        actual_backend = "cuda"
        device = torch.device(f"cuda:{args.device}")
        device_name = torch.cuda.get_device_name(device)
    else:
        actual_backend = "cpu"
        device = torch.device("cpu")
        device_name = f"cpu ({torch.get_num_threads()} threads)"

    b1 = bench_gemm_f32_256(device, args.warmup, args.iters)
    b2 = bench_minigpt_step(device, args.warmup, args.iters)
    b3 = bench_fused_rmsnorm_gelu(device, args.warmup, args.iters)
    b4 = bench_gpt2_kv_decode(device, args.warmup, args.iters)
    b5 = bench_cold_compile_plan(device, args.iters)

    print("")
    print(
        f"=== PyTorch Benchmark Summary (torch={torch.__version__}, "
        f"backend={actual_backend}, device={device_name}, "
        f"warmup={args.warmup}, iters={args.iters}) ==="
    )
    print("")
    print(
        f"1. gemm_f32_256           : single={b1['median_ms']:.3f} ms "
        f"({b1['gflops']:.2f} GFLOP/s), batch8={b1['batch_median_ms']:.3f} ms "
        f"({b1['batch_gflops']:.2f} GFLOP/s), peak={fmt_mb(b1['peak_bytes'])} MB"
    )
    print(
        f"2. minigpt_step_small     : {b2['median_ms']:.3f} ms/step "
        f"({b2['tok_per_sec']:.1f} tok/s), loss={b2['loss_last']:.3f}, "
        f"peak={fmt_mb(b2['peak_bytes'])} MB"
    )
    if b3["compile_available"]:
        print(
            f"3. fused_rmsnorm_gelu_blk : eager={b3['eager_median_ms']:.3f} ms, "
            f"compile={b3['fused_median_ms']:.3f} ms, speedup={b3['speedup']:.2f}x, "
            f"cold_compile={b3['compile_ms']:.3f} ms, peak={fmt_mb(b3['peak_bytes'])} MB"
        )
    else:
        print(
            f"3. fused_rmsnorm_gelu_blk : eager={b3['eager_median_ms']:.3f} ms, "
            f"compile=[SKIP: {b3['compile_skip_reason']}], "
            f"peak={fmt_mb(b3['peak_bytes'])} MB"
        )
    print(
        f"4. gpt2_kv_decode (16tok) : kv={b4['kv_ms_per_tok']:.3f} ms/tok "
        f"({b4['kv_tok_per_sec']:.1f} tok/s), recompute={b4['recompute_ms_per_tok']:.3f} ms/tok, "
        f"speedup={b4['speedup']:.2f}x, peak={fmt_mb(b4['peak_bytes'])} MB"
    )
    if b5["compile_available"]:
        print(
            f"5. cold_compile_plan      : first={b5['first_cold_ms']:.3f} ms, "
            f"median={b5['median_ms']:.3f} ms"
        )
    else:
        print(
            f"5. cold_compile_plan      : [SKIP: {b5['compile_skip_reason']}]"
        )
    print("")

    payload = {
        "framework": "pytorch",
        "torch_version": torch.__version__,
        "torch_threads": torch.get_num_threads(),
        "backend": actual_backend,
        "requested_backend": args.backend,
        "device": args.device,
        "device_name": device_name,
        "warmup": args.warmup,
        "iters": args.iters,
        "workloads": {
            "gemm_f32_256": b1,
            "minigpt_step_small": b2,
            "fused_rmsnorm_gelu_block": b3,
            "gpt2_kv_decode": b4,
            "cold_compile_plan": b5,
        },
    }

    if args.json_path:
        write_compact_json(args.json_path, payload, sort_keys=True)
        print(f"Wrote PyTorch JSON: {args.json_path}")

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
