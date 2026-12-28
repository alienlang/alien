#!/usr/bin/env python3
"""bench/ml/msl/bench_msl_8gpu_ep8_moe_train_oss.py

Zero-sandbag PyTorch 2.8 8x A100-40GB Expert-Parallel (EP=8, 128 Experts Top-8)
Differentiable Sparse MoE Training baseline (Qwen3-30B-A3B architecture) +
programmatic JSON merger for MSL-8.

Architecture & Symmetry:
  - Exact Qwen3-30B-A3B geometry: E=128 experts, top_k=8 (norm_topk=True),
    D=2048, I=768, H=32, Hkv=4, HD=128, V=151936, RoPE theta=1e6, RMSNorm eps=1e-6.
  - Replicated Attention (frozen BF16 base + trainable FP32/BF16 LoRA r=16, alpha=2.0,
    QK-Norm, NeoX RoPE, GQA FlashAttention-2 is_causal=True) & Router (FP32 master).
  - Sharded Experts (E_local=32 per GPU): frozen BF16 base + trainable FP32/BF16 LoRA
    r=16 (Gate/Up/Down SwiGLU), dispatched via batched torch.bmm (zero per-expert
    Python loop; torch._grouped_mm is SM90-only on PyTorch 2.8 and raises on SM80).
  - True differentiable variable-length NCCL All-to-All (dist.all_to_all_single)
    in both forward and backward via custom torch.autograd.Function (zero autograd
    fallback warnings), with CUDA-event communication timing.
  - Switch-Transformer aux_loss (alpha=0.001) + DeepSeek Aux-Free dynamic routing
    bias (gamma=0.001, max_abs=0.5), per-layer activation checkpointing, chunked
    LM head CE (chunk=512), allow_tf32=False, DP AllReduce on replicated grads,
    exact global DP+EP L2 grad norm clip (1.0), and AdamW(fused=True).

Usage:
  python3 bench/ml/msl/bench_msl_8gpu_ep8_moe_train_oss.py --run-pt --out-json /tmp/msl8_pt.json
  python3 bench/ml/msl/bench_msl_8gpu_ep8_moe_train_oss.py --merge --aln-json A --pt-json P \
      --out-json bench/ml/results_msl_8gpu_ep8_moe_train_oss.json
"""

from __future__ import annotations

import argparse
import gc
import hashlib
import json
import math
import os
import sys
import time

try:
    import torch
    import torch.distributed as dist
    import torch.multiprocessing as mp
    import torch.nn as nn
    import torch.nn.functional as F
    from torch.utils.checkpoint import checkpoint as grad_ckpt
except ImportError:
    class _StubNN:
        """Minimal stub enabling --merge on CPU-only hosts without PyTorch."""
        Module = object

    class _StubAutograd:
        """Minimal stub for torch.autograd.Function when torch is absent."""
        Function = object

    class _StubTorch:
        """Minimal torch stub for CPU-only --merge."""
        autograd = _StubAutograd()

        @staticmethod
        def no_grad():
            """No-op decorator stub when torch is absent."""
            return lambda fn: fn

    torch = _StubTorch()
    dist = None
    mp = None
    nn = _StubNN()
    F = None
    grad_ckpt = None


CELLS = [
    ("qwen3_30b_ep8_l8_b2_s512", 8, 2, 512),
    ("qwen3_30b_ep8_l16_b2_s512", 16, 2, 512),
    ("qwen3_30b_ep8_l24_b4_s512", 24, 4, 512),
    ("qwen3_30b_ep8_l24_b2_s1024", 24, 2, 1024),
    ("qwen3_30b_ep8_l48_b2_s512", 48, 2, 512),
    ("qwen3_30b_ep8_l48_b4_s512", 48, 4, 512),
]

ARCH = {
    "n_experts": 128,
    "top_k": 8,
    "dim": 2048,
    "moe_inter": 768,
    "n_heads": 32,
    "n_kv_heads": 4,
    "head_dim": 128,
    "vocab": 151936,
    "lora_rank": 16,
    "lora_alpha": 2.0,
    "rope_theta": 1000000.0,
    "rms_eps": 1e-6,
    "lm_chunk": 512,
    "aux_alpha": 0.001,
    "auxfree_gamma": 0.001,
    "auxfree_max": 0.5,
    "lr": 2e-4,
    "betas": (0.9, 0.999),
    "eps": 1e-8,
    "weight_decay": 0.01,
    "grad_clip": 1.0,
}


def sha256_file(path):
    """Returns hex SHA-256 digest of a file."""
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(65536), b""):
            h.update(chunk)
    return h.hexdigest()


class _CommTimer:
    """Accumulates hardware CUDA-event All-to-All communication time across a trial."""

    def __init__(self):
        """Initializes empty event-pair list."""
        self.pairs = []
        self.enabled = False

    def reset(self, enabled=True):
        """Clears recorded pairs and sets timing state."""
        self.pairs.clear()
        self.enabled = enabled

    def elapsed_ms(self):
        """Returns total milliseconds across recorded CUDA event pairs after sync."""
        return sum(e0.elapsed_time(e1) for e0, e1 in self.pairs)


_COMM_TIMER = _CommTimer()


class _AllToAllV(torch.autograd.Function):
    """True differentiable variable-length NCCL All-to-All (fwd + bwd, zero fallback)."""

    @staticmethod
    def forward(ctx, x, in_splits, out_splits):
        """Dispatches or combines variable-length token slices across EP ranks."""
        ctx.in_splits = in_splits
        ctx.out_splits = out_splits
        total_out = sum(out_splits)
        out = torch.empty((total_out, x.shape[1]), dtype=x.dtype, device=x.device)
        if _COMM_TIMER.enabled:
            e0 = torch.cuda.Event(enable_timing=True)
            e1 = torch.cuda.Event(enable_timing=True)
            e0.record()
            dist.all_to_all_single(out, x.contiguous(), output_split_sizes=out_splits,
                                   input_split_sizes=in_splits)
            e1.record()
            _COMM_TIMER.pairs.append((e0, e1))
        else:
            dist.all_to_all_single(out, x.contiguous(), output_split_sizes=out_splits,
                                   input_split_sizes=in_splits)
        return out

    @staticmethod
    def backward(ctx, dy):
        """Reverses variable-length All-to-All splits for exact gradient flow."""
        total_in = sum(ctx.in_splits)
        dx = torch.empty((total_in, dy.shape[1]), dtype=dy.dtype, device=dy.device)
        if _COMM_TIMER.enabled:
            e0 = torch.cuda.Event(enable_timing=True)
            e1 = torch.cuda.Event(enable_timing=True)
            e0.record()
            dist.all_to_all_single(dx, dy.contiguous(), output_split_sizes=ctx.in_splits,
                                   input_split_sizes=ctx.out_splits)
            e1.record()
            _COMM_TIMER.pairs.append((e0, e1))
        else:
            dist.all_to_all_single(dx, dy.contiguous(), output_split_sizes=ctx.in_splits,
                                   input_split_sizes=ctx.out_splits)
        return dx, None, None


def apply_neox_rope(x, cos, sin):
    """Applies NeoX half-split rotary embedding matching Alien-ML."""
    half = x.shape[-1] // 2
    x1, x2 = x[..., :half], x[..., half:]
    return torch.cat((x1 * cos - x2 * sin, x2 * cos + x1 * sin), dim=-1)


def build_rope_cache(seq_len, hd, theta, device):
    """Precomputes NeoX RoPE cos/sin tables [1, 1, seq_len, hd/2] in BF16."""
    inv = 1.0 / (theta ** (torch.arange(0, hd, 2, device=device, dtype=torch.float32) / hd))
    pos = torch.arange(seq_len, device=device, dtype=torch.float32)
    freqs = torch.outer(pos, inv)
    return (
        freqs.cos().to(torch.bfloat16).view(1, 1, seq_len, hd // 2),
        freqs.sin().to(torch.bfloat16).view(1, 1, seq_len, hd // 2),
    )


class FrozenBF16LoRALinear(nn.Module):
    """Frozen BF16 base projection with trainable FP32 master / BF16 shadow LoRA adapter."""

    def __init__(self, in_f, out_f, rank, alpha, device):
        """Initializes frozen BF16 base weight and trainable FP32 LoRA A/B masters."""
        super().__init__()
        self.scale = alpha / float(rank)
        self.register_buffer(
            "w_base",
            torch.empty((out_f, in_f), device=device, dtype=torch.bfloat16).normal_(0.0, 0.02),
        )
        self.lora_a = nn.Parameter(
            torch.empty((rank, in_f), device=device, dtype=torch.float32).normal_(0.0, 0.02)
        )
        self.lora_b = nn.Parameter(torch.zeros((out_f, rank), device=device, dtype=torch.float32))

    def forward(self, x):
        """Computes x @ W_base^T + scale * (x @ A^T) @ B^T in BF16."""
        base_out = F.linear(x, self.w_base)
        h = F.linear(x, self.lora_a.to(torch.bfloat16))
        return base_out + F.linear(h, self.lora_b.to(torch.bfloat16)) * self.scale


def _bmm_lora_expert_mlp(x_pad, w_gu, w_dn, ga, gb, ua, ub, da, db, scale):
    """Runs batched SwiGLU + LoRA MLP across all E_local experts in 3 base + 6 LoRA bmm calls."""
    # x_pad: [E_local, C, D]; w_gu: [E_local, D, 2*I]; w_dn: [E_local, I, D]
    gu = torch.bmm(x_pad, w_gu)
    g, u = gu.chunk(2, dim=-1)
    g = g + torch.bmm(torch.bmm(x_pad, ga.to(torch.bfloat16)), gb.to(torch.bfloat16)) * scale
    u = u + torch.bmm(torch.bmm(x_pad, ua.to(torch.bfloat16)), ub.to(torch.bfloat16)) * scale
    act = F.silu(g) * u
    out = torch.bmm(act, w_dn)
    out = out + torch.bmm(torch.bmm(act, da.to(torch.bfloat16)), db.to(torch.bfloat16)) * scale
    return out


class EP4MoELayer(nn.Module):
    """One Qwen3-MoE block: QK-Norm + RoPE + FA2 + EP=8 variable-length A2A MoE with LoRA."""

    def __init__(self, world, device, compiled_mlp):
        """Initializes replicated attention/router and sharded E_local=32 local experts."""
        super().__init__()
        d, hq, hkv, hd = ARCH["dim"], ARCH["n_heads"], ARCH["n_kv_heads"], ARCH["head_dim"]
        inter, ne, tk = ARCH["moe_inter"], ARCH["n_experts"], ARCH["top_k"]
        r, alpha = ARCH["lora_rank"], ARCH["lora_alpha"]
        self.d, self.hq, self.hkv, self.hd = d, hq, hkv, hd
        self.inter, self.ne, self.tk = inter, ne, tk
        self.world = world
        self.e_local = ne // world
        self.scale = alpha / float(r)
        self.eps = ARCH["rms_eps"]
        self.aux_alpha = ARCH["aux_alpha"]
        self.compiled_mlp = compiled_mlp

        # Replicated frozen norms (matching ep8_moe_train)
        self.register_buffer("attn_norm", torch.ones(d, device=device, dtype=torch.bfloat16))
        self.register_buffer("ffn_norm", torch.ones(d, device=device, dtype=torch.bfloat16))
        self.register_buffer("q_norm", torch.ones(hd, device=device, dtype=torch.bfloat16))
        self.register_buffer("k_norm", torch.ones(hd, device=device, dtype=torch.bfloat16))

        # Replicated attention QLoRA projections
        self.wq = FrozenBF16LoRALinear(d, hq * hd, r, alpha, device)
        self.wk = FrozenBF16LoRALinear(d, hkv * hd, r, alpha, device)
        self.wv = FrozenBF16LoRALinear(d, hkv * hd, r, alpha, device)
        self.wo = FrozenBF16LoRALinear(hq * hd, d, r, alpha, device)

        # Replicated trainable FP32 router + DeepSeek Aux-Free dynamic bias (Qwen3 initializer_range=0.02)
        self.router = nn.Parameter(
            torch.empty((ne, d), device=device, dtype=torch.float32).normal_(0.0, 0.02)
        )
        self.register_buffer("routing_bias", torch.zeros(ne, device=device, dtype=torch.float32))

        # Sharded E_local frozen BF16 base expert weights (stored transposed for direct bmm)
        el = self.e_local
        self.register_buffer(
            "w_gu",
            torch.empty((el, d, 2 * inter), device=device, dtype=torch.bfloat16).normal_(0.0, 0.02),
        )
        self.register_buffer(
            "w_dn",
            torch.empty((el, inter, d), device=device, dtype=torch.bfloat16).normal_(0.0, 0.02),
        )
        # Sharded E_local trainable FP32 LoRA masters (stored in bmm orientation)
        self.exp_ga = nn.Parameter(torch.empty((el, d, r), device=device, dtype=torch.float32).normal_(0.0, 0.02))
        self.exp_gb = nn.Parameter(torch.zeros((el, r, inter), device=device, dtype=torch.float32))
        self.exp_ua = nn.Parameter(torch.empty((el, d, r), device=device, dtype=torch.float32).normal_(0.0, 0.02))
        self.exp_ub = nn.Parameter(torch.zeros((el, r, inter), device=device, dtype=torch.float32))
        self.exp_da = nn.Parameter(torch.empty((el, inter, r), device=device, dtype=torch.float32).normal_(0.0, 0.02))
        self.exp_db = nn.Parameter(torch.zeros((el, r, d), device=device, dtype=torch.float32))

        # Last-step global expert counts for Aux-Free bias update (non-differentiable telemetry)
        self.last_counts = None

    def replicated_params(self):
        """Yields all DP-replicated trainable parameters (attention LoRA + router)."""
        yield from self.wq.parameters()
        yield from self.wk.parameters()
        yield from self.wv.parameters()
        yield from self.wo.parameters()
        yield self.router

    def sharded_params(self):
        """Yields all EP-sharded trainable parameters (local expert LoRAs)."""
        for p in (self.exp_ga, self.exp_gb, self.exp_ua, self.exp_ub, self.exp_da, self.exp_db):
            yield p

    def _run_ep_moe(self, x_in):
        """Executes top-k routing, Switch aux loss, variable-length EP=8 A2A, and local expert MLP."""
        bsz, seq, d = x_in.shape
        t_tok = bsz * seq
        x_flat = x_in.reshape(t_tok, d)

        # Router logits in FP32 with DeepSeek Aux-Free bias for selection, unbiased softmax for weights
        logits = F.linear(x_flat, self.router.to(torch.bfloat16)).float()
        probs = F.softmax(logits, dim=-1)
        sel_scores = logits + self.routing_bias.unsqueeze(0)
        _, top_ids = torch.topk(sel_scores, self.tk, dim=-1)
        top_w = probs.gather(1, top_ids)
        top_w = (top_w / (top_w.sum(dim=-1, keepdim=True) + 1e-9)).to(torch.bfloat16)

        # Switch-Transformer auxiliary load-balancing loss (exact differentiable gradient)
        flat_ids = top_ids.reshape(-1)
        counts = torch.bincount(flat_ids, minlength=self.ne)
        f_frac = counts.float() / float(t_tok * self.tk)
        p_mean = probs.mean(dim=0)
        aux_loss = self.aux_alpha * float(self.ne) * torch.sum(f_frac * p_mean)
        self.last_counts = counts.detach()

        # Sort assignments by expert ID -> contiguous rank buckets for variable-length All-to-All
        order = torch.argsort(flat_ids, stable=False)
        sorted_eids = flat_ids[order]
        tok_src = order // self.tk
        send_x = x_flat.index_select(0, tok_src)

        counts_per_rank = counts.view(self.world, self.e_local).sum(dim=1)
        recv_counts_per_rank = torch.empty_like(counts_per_rank)
        dist.all_to_all_single(recv_counts_per_rank, counts_per_rank)
        in_splits = counts_per_rank.tolist()
        out_splits = recv_counts_per_rank.tolist()

        # Exchange token activations (differentiable!) and expert local IDs (metadata)
        recv_x = _AllToAllV.apply(send_x, in_splits, out_splits)
        local_eids_send = (sorted_eids % self.e_local).to(torch.int32)
        recv_leids = torch.empty((sum(out_splits),), dtype=torch.int32, device=x_in.device)
        dist.all_to_all_single(recv_leids, local_eids_send, output_split_sizes=out_splits,
                               input_split_sizes=in_splits)

        # Group received tokens by local expert into padded [E_local, C_max, D] for batched bmm
        n_recv = recv_x.shape[0]
        if n_recv > 0:
            l_order = torch.argsort(recv_leids, stable=False)
            le_sorted = recv_leids[l_order]
            rx_sorted = recv_x.index_select(0, l_order)
            l_counts = torch.bincount(le_sorted, minlength=self.e_local)
            c_max = int(l_counts.max().item())
            l_starts = torch.cumsum(l_counts, dim=0) - l_counts
            pos_in_e = torch.arange(n_recv, device=x_in.device, dtype=torch.long) - l_starts[le_sorted.long()]
            flat_dst = le_sorted.long() * c_max + pos_in_e
            x_pad = torch.zeros((self.e_local * c_max, d), dtype=recv_x.dtype, device=x_in.device)
            x_pad.index_copy_(0, flat_dst, rx_sorted)
            y_pad = self.compiled_mlp(
                x_pad.view(self.e_local, c_max, d),
                self.w_gu, self.w_dn,
                self.exp_ga, self.exp_gb, self.exp_ua, self.exp_ub, self.exp_da, self.exp_db,
                self.scale,
            ).reshape(self.e_local * c_max, d)
            ry_sorted = y_pad.index_select(0, flat_dst)
            recv_y = torch.empty_like(recv_x)
            recv_y.index_copy_(0, l_order, ry_sorted)
        else:
            recv_y = recv_x

        # Reverse variable-length All-to-All combine (differentiable!)
        back_y = _AllToAllV.apply(recv_y, out_splits, in_splits)
        unsorted_y = torch.empty_like(back_y)
        unsorted_y.index_copy_(0, order, back_y)
        weighted = unsorted_y.view(t_tok, self.tk, d) * top_w.unsqueeze(-1)
        return weighted.sum(dim=1).view(bsz, seq, d), aux_loss

    def forward(self, x, cos, sin):
        """Runs Attention (QK-Norm + RoPE + FA2) + EP=8 MoE block returning (y, aux_loss)."""
        bsz, seq, d = x.shape
        h1 = F.rms_norm(x, (d,), self.attn_norm, self.eps)
        q = F.rms_norm(self.wq(h1).view(bsz, seq, self.hq, self.hd), (self.hd,), self.q_norm, self.eps)
        k = F.rms_norm(self.wk(h1).view(bsz, seq, self.hkv, self.hd), (self.hd,), self.k_norm, self.eps)
        v = self.wv(h1).view(bsz, seq, self.hkv, self.hd).transpose(1, 2)
        q = apply_neox_rope(q.transpose(1, 2), cos, sin)
        k = apply_neox_rope(k.transpose(1, 2), cos, sin)
        att = F.scaled_dot_product_attention(q, k, v, is_causal=True, enable_gqa=True)
        o = self.wo(att.transpose(1, 2).contiguous().view(bsz, seq, self.hq * self.hd))
        resid = x + o
        h2 = F.rms_norm(resid, (d,), self.ffn_norm, self.eps)
        mlp_out, aux_loss = self._run_ep_moe(h2)
        return resid + mlp_out, aux_loss


class Qwen3EP8MoEModel(nn.Module):
    """Full Qwen3-30B-A3B architecture EP=8 differentiable MoE model with gradient checkpointing."""

    def __init__(self, n_layers, world, device, use_compile=True):
        """Initializes frozen embedding/LM head and n_layers EP=8 MoE blocks."""
        super().__init__()
        d, v = ARCH["dim"], ARCH["vocab"]
        self.d, self.v = d, v
        self.eps = ARCH["rms_eps"]
        self.lm_chunk = ARCH["lm_chunk"]
        self.register_buffer("embed", torch.empty((v, d), device=device, dtype=torch.bfloat16).normal_(0.0, 0.05))
        self.register_buffer("final_norm", torch.ones(d, device=device, dtype=torch.bfloat16))
        self.register_buffer("lm_head", torch.empty((v, d), device=device, dtype=torch.bfloat16).normal_(0.0, 0.05))
        compiled_mlp = torch.compile(_bmm_lora_expert_mlp, dynamic=True) if use_compile else _bmm_lora_expert_mlp
        self.layers = nn.ModuleList([EP4MoELayer(world, device, compiled_mlp) for _ in range(n_layers)])

    def replicated_params(self):
        """Returns list of all DP-replicated trainable parameters."""
        out = []
        for ly in self.layers:
            out.extend(ly.replicated_params())
        return out

    def sharded_params(self):
        """Returns list of all EP-sharded trainable parameters."""
        out = []
        for ly in self.layers:
            out.extend(ly.sharded_params())
        return out

    def forward_loss(self, tokens, targets, cos, sin):
        """Runs checkpointed forward across all layers + chunked LM head CE + Switch aux loss."""
        h = F.embedding(tokens, self.embed)
        aux_total = torch.zeros((), device=h.device, dtype=torch.float32)
        for ly in self.layers:
            h, aux_l = grad_ckpt(ly, h, cos, sin, use_reentrant=False)
            aux_total = aux_total + aux_l
        h = F.rms_norm(h, (self.d,), self.final_norm, self.eps)
        bsz, seq, d = h.shape
        h_flat = h.view(bsz * seq, d)
        t_flat = targets.view(bsz * seq)
        n_tok = h_flat.shape[0]
        ce_total = torch.zeros((), device=h.device, dtype=torch.float32)
        for off in range(0, n_tok, self.lm_chunk):
            end = min(off + self.lm_chunk, n_tok)
            logits = F.linear(h_flat[off:end], self.lm_head).float()
            ce_total = ce_total + F.cross_entropy(logits, t_flat[off:end], reduction="sum")
        ce_loss = ce_total / float(n_tok)
        return ce_loss + aux_total

    @torch.no_grad()
    def update_auxfree_biases(self):
        """Applies DeepSeek Aux-Free dynamic routing bias update from AllReduced global counts."""
        gamma, mabs = ARCH["auxfree_gamma"], ARCH["auxfree_max"]
        if gamma <= 0.0:
            return
        all_c = torch.stack([ly.last_counts for ly in self.layers], dim=0)
        dist.all_reduce(all_c, op=dist.ReduceOp.SUM)
        mean_c = all_c.float().mean(dim=-1, keepdim=True)
        delta = torch.sign(mean_c - all_c.float()) * gamma
        for i, ly in enumerate(self.layers):
            ly.routing_bias.add_(delta[i]).clamp_(-mabs, mabs)


def _sync_grads_and_clip(rep_params, exp_params, max_norm):
    """DP-AllReduces replicated grads and clips global DP+EP L2 grad norm across all 4 GPUs."""
    # Bucketed DP AllReduce (mean) on replicated grads
    rep_grads = [p.grad for p in rep_params if p.grad is not None]
    if rep_grads:
        flat = torch._utils._flatten_dense_tensors(rep_grads)
        dist.all_reduce(flat, op=dist.ReduceOp.SUM)
        flat.div_(float(dist.get_world_size()))
        for g, synced in zip(rep_grads, torch._utils._unflatten_dense_tensors(flat, rep_grads)):
            g.copy_(synced)

    # Exact global L2 norm: sum(rep_grad^2) + AllReduce_SUM(sum(exp_grad^2))
    rep_sq = sum(g.float().pow(2).sum() for g in rep_grads) if rep_grads else torch.zeros((), device="cuda")
    exp_grads = [p.grad for p in exp_params if p.grad is not None]
    exp_sq = sum(g.float().pow(2).sum() for g in exp_grads) if exp_grads else torch.zeros((), device="cuda")
    dist.all_reduce(exp_sq, op=dist.ReduceOp.SUM)
    total_norm = torch.sqrt(rep_sq + exp_sq)
    clip_coef = torch.clamp(max_norm / (total_norm + 1e-6), max=1.0)
    for g in rep_grads:
        g.mul_(clip_coef)
    for g in exp_grads:
        g.mul_(clip_coef)


def _train_step(model, opt, rep_params, exp_params, tokens, targets, cos, sin):
    """Runs one full differentiable EP=8 MoE step (fwd + bwd + DP/EP grad sync + clip + AdamW)."""
    opt.zero_grad(set_to_none=True)
    loss = model.forward_loss(tokens, targets, cos, sin)
    loss.backward()
    _sync_grads_and_clip(rep_params, exp_params, ARCH["grad_clip"])
    opt.step()
    model.update_auxfree_biases()
    return loss


def _make_synth_batch(rank, batch, seq, vocab, device):
    """Builds deterministic synthetic token/target tensors matching Alien-ML."""
    ntok = batch * seq
    idx = torch.arange(rank * ntok, (rank + 1) * ntok, dtype=torch.int64)
    toks = (1 + ((idx * 97 + 99991) % (vocab - 1))).view(batch, seq).to(device)
    tgts = (1 + (((idx + 1) * 97 + 99991) % (vocab - 1))).view(batch, seq).to(device)
    return toks, tgts


def _has_python_dev_headers():
    """Returns True when Python.h is present for Triton/Inductor torch.compile."""
    import sysconfig
    inc = sysconfig.get_path("include")
    return bool(inc and os.path.isfile(os.path.join(inc, "Python.h")))


def _pt_worker(rank, world, port, args_dict):
    """Distributed EP=8 PyTorch 2.8 worker measuring all cells on 8x A100-40GB."""
    os.environ["MASTER_ADDR"] = "127.0.0.1"
    os.environ["MASTER_PORT"] = str(port)
    torch.cuda.set_device(rank)
    device = torch.device(f"cuda:{rank}")
    torch.backends.cuda.matmul.allow_tf32 = False
    torch.backends.cudnn.allow_tf32 = False
    dist.init_process_group(backend="nccl", rank=rank, world_size=world, device_id=device)

    trials = args_dict["trials"]
    warmup = args_dict["warmup"]
    steps = args_dict["steps"]
    use_compile = args_dict["compile"] and _has_python_dev_headers()
    cell_filter = args_dict["cell"]
    out_rows = []

    for cname, nl, batch, seq in CELLS:
        if cell_filter and cname != cell_filter:
            continue
        torch.manual_seed(20261208)
        torch.cuda.empty_cache()
        torch.cuda.reset_peak_memory_stats(device)
        dist.barrier()
        t_cold0 = time.perf_counter()
        model = Qwen3EP8MoEModel(nl, world, device, use_compile=use_compile)
        rep_p = model.replicated_params()
        exp_p = model.sharded_params()
        opt = torch.optim.AdamW(
            rep_p + exp_p, lr=ARCH["lr"], betas=ARCH["betas"],
            eps=ARCH["eps"], weight_decay=ARCH["weight_decay"], fused=True,
        )
        cos, sin = build_rope_cache(seq, ARCH["head_dim"], ARCH["rope_theta"], device)
        tokens, targets = _make_synth_batch(rank, batch, seq, ARCH["vocab"], device)

        _COMM_TIMER.reset(enabled=False)
        for _ in range(warmup):
            _ = _train_step(model, opt, rep_p, exp_p, tokens, targets, cos, sin)
        torch.cuda.synchronize(device)
        dist.barrier()
        cold_s = time.perf_counter() - t_cold0

        reps_ms, comms_ms = [], []
        last_loss = 0.0
        vram_sys_max = 0.0
        torch.cuda.reset_peak_memory_stats(device)
        for _ in range(trials):
            _COMM_TIMER.reset(enabled=True)
            dist.barrier()
            torch.cuda.synchronize(device)
            t0 = time.perf_counter()
            for _ in range(steps):
                loss = _train_step(model, opt, rep_p, exp_p, tokens, targets, cos, sin)
            torch.cuda.synchronize(device)
            dist.barrier()
            wall_ms = (time.perf_counter() - t0) * 1000.0 / float(steps)
            comm_ms = _COMM_TIMER.elapsed_ms() / float(steps)
            vfree, vtot = torch.cuda.mem_get_info(device)
            vsys = (vtot - vfree) / (1024.0 ** 3)
            if vsys > vram_sys_max:
                vram_sys_max = vsys
            reps_ms.append(round(wall_ms, 4))
            comms_ms.append(round(comm_ms, 4))
            last_loss = float(loss.detach().item())

        vram_gib = torch.cuda.max_memory_allocated(device) / (1024.0 ** 3)
        vram_res_gib = torch.cuda.max_memory_reserved(device) / (1024.0 ** 3)
        vram_peak_gib = max(vram_sys_max, vram_res_gib)
        med_ms = sorted(reps_ms)[len(reps_ms) // 2]
        med_comm = sorted(comms_ms)[len(comms_ms) // 2]
        glob_toks = world * batch * seq
        tps = (glob_toks * 1000.0) / med_ms
        comm_pct = (med_comm * 100.0 / med_ms) if med_ms > 0 else 0.0
        if rank == 0:
            print(
                f"  [PT2.8 EP=8] {cname}: med={med_ms:.4f} ms/step ({tps:.1f} tok/s) "
                f"vram_sys={vram_peak_gib:.2f} GiB (alloc={vram_gib:.2f}) "
                f"comm={comm_pct:.1f}% cold={cold_s:.2f}s loss={last_loss:.4f}",
                file=sys.stderr, flush=True,
            )
            out_rows.append({
                "cell": cname, "n_layers": nl, "n_experts": ARCH["n_experts"], "top_k": ARCH["top_k"],
                "dim": ARCH["dim"], "moe_inter": ARCH["moe_inter"],
                "n_heads": ARCH["n_heads"], "n_kv_heads": ARCH["n_kv_heads"],
                "head_dim": ARCH["head_dim"], "vocab": ARCH["vocab"], "lora_rank": ARCH["lora_rank"],
                "ep_world": world, "batch_micro": batch, "batch_global": world * batch,
                "seq_len": seq, "global_tokens_per_step": glob_toks,
                "ms_per_step": round(med_ms, 4), "reps_ms": reps_ms,
                "tok_per_s": round(tps, 4), "vram_peak_gib": round(vram_peak_gib, 4),
                "vram_alloc_gib": round(vram_gib, 4),
                "comm_ms": round(med_comm, 4), "comm_pct": round(comm_pct, 2),
                "cold_start_s": round(cold_s, 4), "last_loss": round(last_loss, 4),
            })

        del opt, model, tokens, targets, cos, sin
        gc.collect()
        torch.cuda.empty_cache()

    if rank == 0 and args_dict["out_json"]:
        payload = {
            "torch_version": torch.__version__,
            "nccl_version": ".".join(str(x) for x in torch.cuda.nccl.version()),
            "world": world, "trials": trials, "warmup": warmup, "steps_per_trial": steps,
            "compiled_expert_mlp": use_compile,
            "grouped_mm_sm80_supported": False,
            "cells": out_rows,
        }
        with open(args_dict["out_json"], "w") as f:
            json.dump(payload, f, indent=2)
    dist.destroy_process_group()


def run_pt(args):
    """Spawns 8-rank PyTorch 2.8 EP=8 distributed benchmark."""
    args_dict = {
        "trials": args.trials, "warmup": args.warmup, "steps": args.steps,
        "compile": not args.no_compile, "cell": args.cell, "out_json": args.out_json,
    }
    mp.spawn(_pt_worker, args=(args.world, args.port, args_dict), nprocs=args.world, join=True)


def run_merge(args):
    """Programmatically merges Alien-ML and PyTorch 2.8 JSONs with exact medians & script SHA-256."""
    aln = json.load(open(args.aln_json))
    pt = json.load(open(args.pt_json))
    aln_map = {c["cell"]: c for c in aln["cells"]}
    pt_map = {c["cell"]: c for c in pt["cells"]}

    merged_cells = []
    wins = 0
    for cname, nl, batch, seq in CELLS:
        if cname not in aln_map or cname not in pt_map:
            continue
        a, p = aln_map[cname], pt_map[cname]
        ar, pr = a["reps_ms"], p["reps_ms"]
        am, pm = sorted(ar)[len(ar) // 2], sorted(pr)[len(pr) // 2]
        sp = round(pm / am, 2) if am > 0 else 0.0
        vram_ratio = round(p["vram_peak_gib"] / a["vram_peak_gib"], 2) if a["vram_peak_gib"] > 0 else 0.0
        winner = "alien" if am < pm else "pt"
        if winner == "alien":
            wins += 1
        merged_cells.append({
            "cell": cname,
            "n_layers": nl, "n_experts": ARCH["n_experts"], "top_k": ARCH["top_k"],
            "dim": ARCH["dim"], "moe_inter": ARCH["moe_inter"],
            "n_heads": ARCH["n_heads"], "n_kv_heads": ARCH["n_kv_heads"],
            "head_dim": ARCH["head_dim"], "vocab": ARCH["vocab"], "lora_rank": ARCH["lora_rank"],
            "ep_world": 8, "batch_micro": batch, "batch_global": 8 * batch,
            "seq_len": seq, "global_tokens_per_step": 8 * batch * seq,
            "alien_ms": round(am, 4), "pt_ms": round(pm, 4),
            "alien_reps_ms": ar, "pt_reps_ms": pr,
            "speedup": sp, "winner": winner,
            "alien_tok_per_s": round((8 * batch * seq * 1000.0) / am, 2),
            "pt_tok_per_s": round((8 * batch * seq * 1000.0) / pm, 2),
            "alien_vram_peak_gib": round(a["vram_peak_gib"], 4),
            "pt_vram_peak_gib": round(p["vram_peak_gib"], 4),
            "vram_savings_x": vram_ratio,
            "alien_comm_pct": round(a["comm_pct"], 2),
            "pt_comm_pct": round(p["comm_pct"], 2),
            "alien_cold_start_s": round(a["cold_start_s"], 4),
            "pt_cold_start_s": round(p["cold_start_s"], 4),
        })

    repo = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(args.out_json)), "..", ".."))
    shas = {}
    for rel in (
        "bench/ml/msl/bench_msl_8gpu_ep8_moe_train_oss.aln",
        "bench/ml/msl/bench_msl_8gpu_ep8_moe_train_oss.py",
        "tests/ml/m15_msl_8gpu_ep8_moe_train_oss_parity_test.aln",
    ):
        shas[rel] = sha256_file(os.path.join(repo, rel))

    out = {
        "meta": {
            "benchmark": "MSL-8 8x A100-40GB EP=8 Differentiable Sparse MoE Training (Qwen3-30B-A3B, 128E Top-8)",
            "gpu": "NVIDIA A100-40GB",
            "gpu_count": 8,
            "ep_world": 8,
            "pytorch_version": pt.get("torch_version", "unknown"),
            "nccl_version": pt.get("nccl_version", "unknown"),
            "nccl_shm_disable": 0,
            "allow_tf32": False,
            "precision_disclosure": {
                "alien_ml": "W4A16 group-128 frozen base + FP32 master / BF16 shadow LoRA (r=16) + FP32/BF16 trainable router + selective MoE comm-checkpointing (caches dispatch/combine A2A outputs + routing within VRAM budget, recomputes local Gate/Up/SwiGLU, avoids A2A re-execution in backward; falls back to full remat above budget)",
                "pytorch": "BF16 frozen base + FP32 master / BF16 LoRA (r=16) + FP32/BF16 trainable router + full per-layer torch.utils.checkpoint (re-executes both A2As in backward) + batched torch.bmm expert MLP (torch._grouped_mm is SM90-only on PyTorch 2.8)",
            },
            "vram_measurement_note": "Both frameworks report per-GPU system VRAM (vram_total - vram_free via cuMemGetInfo / torch.cuda.mem_get_info) with symmetric between-cell pool trimming (L3_TRIM_POOL / torch.cuda.empty_cache).",
            "compiled_expert_mlp": pt.get("compiled_expert_mlp", True),
            "trials_per_cell": aln.get("trials", 3),
            "warmup_steps": aln.get("warmup", 3),
            "steps_per_trial": aln.get("steps_per_trial", 3),
            "alien_active_handles": aln.get("active_handles", 0),
            "alien_wins": wins,
            "total_cells": len(merged_cells),
            "script_sha256": shas,
        },
        "cells": merged_cells,
    }
    with open(args.out_json, "w") as f:
        json.dump(out, f, indent=2)
    print(f"Merged {len(merged_cells)} cells ({wins}/{len(merged_cells)} Alien wins) -> {args.out_json}",
          file=sys.stderr)


def main():
    """CLI entrypoint for --run-pt and --merge modes."""
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--run-pt", action="store_true")
    p.add_argument("--merge", action="store_true")
    p.add_argument("--world", type=int, default=8)
    p.add_argument("--port", type=int, default=26950)
    p.add_argument("--trials", type=int, default=3)
    p.add_argument("--warmup", type=int, default=3)
    p.add_argument("--steps", type=int, default=3)
    p.add_argument("--no-compile", action="store_true")
    p.add_argument("--cell", default="")
    p.add_argument("--aln-json", default="")
    p.add_argument("--pt-json", default="")
    p.add_argument("--out-json", default="")
    args = p.parse_args()
    if args.merge:
        run_merge(args)
    elif args.run_pt:
        run_pt(args)
    else:
        p.error("specify --run-pt or --merge")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
