#!/usr/bin/env python3
"""bench/ml/msl/bench_msl_8gpu_cp_ring_oss.py -- PyTorch 2.8 8x A100-40GB CP Ring Baseline.

Zero-sandbag native PyTorch 2.8 Zig-Zag Ring FlashAttention-2 & Context-Parallel
(CP=8, CP=4 x DP=2) training baseline matching bench_msl_8gpu_cp_ring_oss.aln:
- Identical Llama-1B-class model: L=16, D=2048, H=16, Hkv=8, Dh=128, FFN=5632, V=32000
- Identical deterministic Zig-Zag synthetic tokens (bit-exact mix30 generator)
- Native FlashAttention-2 forward & backward with direct GQA (zero head expansion)
- Double-buffered async dist.batch_isend_irecv P2P ring exchange overlapping compute
- Optional torch.compile / TorchScript token-op fusion with eager fallback
  (active mode recorded programmatically in meta.pytorch_baseline)
- Packed QKV & Gate+Up projections, activation checkpointing (use_reentrant=False),
  chunked Cross-Entropy (ce_chunk=2048), FP32 master weights, BF16 compute,
  allow_tf32=False, clip_grad_norm_(1.0), and AdamW(fused=True)

Cells: cp8_s16k, cp8_s32k, cp8_s64k, cp8_s128k, cp4_dp2_s32k
"""

import argparse
import ctypes
import gc
import hashlib
import json
import math
import os
import subprocess
import sys
import time

try:
    import torch
    import torch.distributed as dist
    import torch.nn as nn
    import torch.nn.functional as F
except ImportError:
    torch = None
    dist = None
    nn = None
    F = None

MODEL_CFG = {
    "vocab": 32000,
    "dim": 2048,
    "layers": 16,
    "heads": 16,
    "kv_heads": 8,
    "ffn": 5632,
    "theta": 500000.0,
    "eps": 1e-5,
}
WSCALE = 0.034641016151377546  # sqrt(3) * 0.02 matching lib/ml/cp_train_8gpu.aln
_U64_MASK = 0xFFFFFFFFFFFFFFFF
_SM_C0 = 0x9E3779B97F4A7C15
_SM_C1 = 0xBF58476D1CE4E5B9
_SM_C2 = 0x94D049BB133111EB
_SM_ADD = 0x632BE59BD9B4E019

CELL_SPECS = [
    ("cp8_s16k", 8, 1, 1, 16384),
    ("cp8_s32k", 8, 1, 1, 32768),
    ("cp8_s64k", 8, 1, 1, 65536),
    ("cp8_s128k", 8, 1, 1, 131072),
    ("cp4_dp2_s32k", 4, 2, 2, 32768),
]


def _u64_to_i64(v):
    """Reinterprets unsigned 64-bit int as signed int64 for torch.int64 ops."""
    v &= _U64_MASK
    return v - (1 << 64) if v >= (1 << 63) else v


def _tseed(seed, tid):
    """Per-tensor deterministic seed matching lib/ml/cp_train_8gpu.aln::tseed."""
    return ((seed & 1048575) * 1000003) + tid


def _lsr64(z, shift):
    """Exact unsigned logical right shift on signed torch.int64 tensors."""
    return (z >> shift) & ((1 << (64 - shift)) - 1)


def pt_init_into_(dst, seed, scale, bias, chunk_elems=8388608):
    """Fills dst (f32) bit-identically to ext/ml/rt_cuda_pretrain.h::alien_pt_init."""
    with torch.no_grad():
        flat = dst.reshape(-1)
        n = flat.numel()
        dev = dst.device
        base_seed = _u64_to_i64(((int(seed) & _U64_MASK) * _SM_C0 + _SM_ADD) & _U64_MASK)
        c1 = _u64_to_i64(_SM_C1)
        c2 = _u64_to_i64(_SM_C2)
        inv_2p23 = 1.0 / 8388608.0
        scale_f = float(scale)
        bias_f = float(bias)
        for start in range(0, n, chunk_elems):
            end = min(start + chunk_elems, n)
            idx = torch.arange(start, end, device=dev, dtype=torch.int64)
            z = idx + base_seed
            z = (z ^ _lsr64(z, 30)) * c1
            z = (z ^ _lsr64(z, 27)) * c2
            z = z ^ _lsr64(z, 31)
            u = _lsr64(z, 40).to(torch.float32)
            u.mul_(inv_2p23).sub_(1.0)
            if bias_f != 0.0:
                v = torch.addcmul(
                    torch.tensor(bias_f, device=dev, dtype=torch.float32),
                    u,
                    torch.tensor(scale_f, device=dev, dtype=torch.float32),
                )
            else:
                v = u.mul_(scale_f)
            flat[start:end].copy_(v)
    return dst


def init_model_pt_init_(model, seed=4242):
    """Initializes every parameter bit-identically to lib/ml/cp_train_8gpu.aln::make-bufs!."""
    pt_init_into_(model.embed, _tseed(seed, 1), WSCALE, 0.0)
    for l_idx, blk in enumerate(model.layers):
        base = 100 + l_idx * 16
        pt_init_into_(blk.attn_norm, _tseed(seed, base + 0), 0.1, 1.0)
        pt_init_into_(blk.ffn_norm, _tseed(seed, base + 1), 0.1, 1.0)
        q_dim = blk.q_dim
        kv_dim = blk.kv_dim
        pt_init_into_(blk.w_qkv[:q_dim], _tseed(seed, base + 2), WSCALE, 0.0)
        pt_init_into_(blk.w_qkv[q_dim : q_dim + kv_dim], _tseed(seed, base + 3), WSCALE, 0.0)
        pt_init_into_(blk.w_qkv[q_dim + kv_dim :], _tseed(seed, base + 4), WSCALE, 0.0)
        pt_init_into_(blk.w_o, _tseed(seed, base + 5), WSCALE, 0.0)
        ff = blk.ff
        pt_init_into_(blk.w_gu[:ff], _tseed(seed, base + 6), WSCALE, 0.0)
        pt_init_into_(blk.w_gu[ff:], _tseed(seed, base + 7), WSCALE, 0.0)
        pt_init_into_(blk.w_down, _tseed(seed, base + 8), WSCALE, 0.0)
    pt_init_into_(model.final_norm, _tseed(seed, 9000), 0.1, 1.0)
    pt_init_into_(model.lm_head, _tseed(seed, 9001), WSCALE, 0.0)


def _mix30(h):
    """30-bit avalanche mix matching lib/ml/cp_train_8gpu.aln bit-for-bit."""
    a = ((h ^ (h >> 15)) * 739982445) & 0x3FFFFFFF
    b = ((a ^ (a >> 12)) * 695872825) & 0x3FFFFFFF
    return b ^ (b >> 15)


def make_zigzag_tokens(seed, step, b0, bm, seq, cp, cpr, vocab, device):
    """Generates exact Zig-Zag local (ids, tgt) in [2*bm*C] layout on GPU."""
    c = seq // (2 * cp)
    off0 = cpr * c
    off1 = (2 * cp - 1 - cpr) * c
    pos0 = torch.arange(off0, off0 + c, device=device, dtype=torch.int64)
    pos1 = torch.arange(off1, off1 + c, device=device, dtype=torch.int64)
    h0 = _mix30((seed * 12345 + step * 3571) & 0x3FFFFFFF)

    def _chunk_toks(pos):
        xs_list, ys_list = [], []
        for bi in range(b0, b0 + bm):
            h1 = _mix30(((h0 ^ (bi * 7919)) + 1013904223) & 0x3FFFFFFF)
            for p_vec, dst in ((pos, xs_list), (pos + 1, ys_list)):
                h2 = ((h1 ^ (p_vec * 104729)) + 1664525) & 0x3FFFFFFF
                a = ((h2 ^ (h2 >> 15)) * 739982445) & 0x3FFFFFFF
                b = ((a ^ (a >> 12)) * 695872825) & 0x3FFFFFFF
                dst.append((b ^ (b >> 15)) % vocab)
        return torch.cat(xs_list, dim=0), torch.cat(ys_list, dim=0)

    x0, y0 = _chunk_toks(pos0)
    x1, y1 = _chunk_toks(pos1)
    return torch.cat([x0, x1], dim=0), torch.cat([y0, y1], dim=0)


def _detect_token_ops_mode():
    """Detects active token-op fusion mode: torch.compile, TorchScript NVRTC, or eager."""
    if torch is None:
        return "eager_token_ops"
    try:
        import triton  # noqa: F401
        return "torch_compile_token_ops"
    except Exception:
        pass
    try:
        ctypes.CDLL("libnvrtc.so.12")
        return "torchscript_nvrtc_token_ops"
    except Exception:
        return "eager_token_ops"


def _maybe_compile(fn):
    """Uses torch.compile (Triton), else TorchScript CUDA fusion (NVRTC), else eager."""
    mode = _detect_token_ops_mode()
    if mode == "torch_compile_token_ops":
        return torch.compile(fn, fullgraph=True)
    if mode == "torchscript_nvrtc_token_ops":
        return torch.jit.script(fn)
    return fn


def _online_merge(o_acc, lse_acc, o_blk, lse_blk):
    """Numerically stable f32 online-softmax merge for Ring FlashAttention-2."""
    lse_b = lse_blk.to(torch.float32)
    m_new = torch.maximum(lse_acc, lse_b)
    exp_a = torch.exp(lse_acc - m_new)
    exp_b = torch.exp(lse_b - m_new)
    lse_new = m_new + torch.log(exp_a + exp_b)
    w_a = torch.exp(lse_acc - lse_new).unsqueeze(-1)
    w_b = torch.exp(lse_b - lse_new).unsqueeze(-1)
    return o_acc * w_a + o_blk.to(torch.float32) * w_b, lse_new


def _rope_apply(x, cos, sin):
    """Applies NeoX rotary embedding (chunk(2)) in BF16/FP32."""
    a, b = x.chunk(2, dim=-1)
    return torch.cat((a * cos - b * sin, b * cos + a * sin), dim=-1)


def _swiglu_packed(gate_up):
    """Fused SwiGLU over packed [M, 2*FFN] projection."""
    g, u = gate_up.chunk(2, dim=-1)
    return (F.silu(g.float()) * u.float()).to(gate_up.dtype)


def _fa2_fwd_blk(q, k, v, scale, causal):
    """Runs native FlashAttention-2 forward returning (out_bf16, lse_f32, cq, ck)."""
    out, lse, cq, ck, _, _, _, _, _ = (
        torch.ops.aten._scaled_dot_product_flash_attention(
            q, k, v, 0.0, causal, False, scale=scale
        )
    )
    return out, lse, cq, ck


def _fa2_bwd_blk(do, q, k, v, out, lse, cq, ck, scale, causal):
    """Runs native FlashAttention-2 backward returning (dq, dk, dv)."""
    zero_i64 = torch.zeros((), dtype=torch.int64, device="cpu")
    return torch.ops.aten._scaled_dot_product_flash_attention_backward(
        do, q, k, v, out, lse, cq, ck,
        q.shape[2], k.shape[2], 0.0, causal, zero_i64, zero_i64, scale=scale,
    )


def _ring_p2p(send_buf, recv_buf, send_peer, recv_peer, group):
    """Launches async double-buffered P2P ring send/recv via batch_isend_irecv."""
    ops = [
        dist.P2POp(dist.isend, send_buf, send_peer, group=group),
        dist.P2POp(dist.irecv, recv_buf, recv_peer, group=group),
    ]
    return dist.batch_isend_irecv(ops)


if torch is not None:
    _online_merge_c = _maybe_compile(_online_merge)
    _rope_apply_c = _maybe_compile(_rope_apply)
    _swiglu_packed_c = _maybe_compile(_swiglu_packed)


class ZigZagRingFlashAttn(torch.autograd.Function if nn is not None else object):
    """Exact Zig-Zag causal Ring FlashAttention-2 with async P2P double-buffering."""

    @staticmethod
    def forward(ctx, q0, q1, k0, k1, v0, v1, cp_group, cp_ranks, cpr, scale):
        """Zig-Zag Ring FA2 forward overlapping P2P K/V exchange with FA2 compute."""
        w = len(cp_ranks)
        next_peer = cp_ranks[(cpr + 1) % w]
        prev_peer = cp_ranks[(cpr - 1 + w) % w]
        o0 = torch.zeros(q0.shape, dtype=torch.float32, device=q0.device)
        o1 = torch.zeros(q1.shape, dtype=torch.float32, device=q1.device)
        lse0 = torch.full(q0.shape[:3], -1e38, dtype=torch.float32, device=q0.device)
        lse1 = torch.full(q1.shape[:3], -1e38, dtype=torch.float32, device=q1.device)

        # Pack [k0, k1, v0, v1] into one contiguous buffer for single-op P2P exchange
        kv_cur = torch.stack([k0, k1, v0, v1], dim=0).contiguous()
        kv_nxt = torch.empty_like(kv_cur) if w > 1 else None

        cq, ck = None, None
        for step in range(w):
            reqs = None
            if w > 1 and step + 1 < w:
                reqs = _ring_p2p(kv_cur, kv_nxt, next_peer, prev_peer, cp_group)
            j = (cpr - step + w) % w
            ck0, ck1, cv0, cv1 = kv_cur[0], kv_cur[1], kv_cur[2], kv_cur[3]
            if j == cpr:
                ob, lb, cq, ck = _fa2_fwd_blk(q0, ck0, cv0, scale, True)
                o0, lse0 = _online_merge_c(o0, lse0, ob, lb)
                ob, lb, _, _ = _fa2_fwd_blk(q1, ck0, cv0, scale, False)
                o1, lse1 = _online_merge_c(o1, lse1, ob, lb)
                ob, lb, _, _ = _fa2_fwd_blk(q1, ck1, cv1, scale, True)
                o1, lse1 = _online_merge_c(o1, lse1, ob, lb)
            elif j < cpr:
                ob, lb, cq, ck = _fa2_fwd_blk(q0, ck0, cv0, scale, False)
                o0, lse0 = _online_merge_c(o0, lse0, ob, lb)
                ob, lb, _, _ = _fa2_fwd_blk(q1, ck0, cv0, scale, False)
                o1, lse1 = _online_merge_c(o1, lse1, ob, lb)
            else:
                ob, lb, cq, ck = _fa2_fwd_blk(q1, ck0, cv0, scale, False)
                o1, lse1 = _online_merge_c(o1, lse1, ob, lb)
                ob, lb, _, _ = _fa2_fwd_blk(q1, ck1, cv1, scale, False)
                o1, lse1 = _online_merge_c(o1, lse1, ob, lb)
            if reqs is not None:
                for rq in reqs:
                    rq.wait()
                kv_cur, kv_nxt = kv_nxt, kv_cur

        out0 = o0.to(q0.dtype)
        out1 = o1.to(q1.dtype)
        ctx.save_for_backward(q0, q1, k0, k1, v0, v1, out0, out1, lse0, lse1)
        ctx.cq = cq
        ctx.ck = ck
        ctx.cp_group = cp_group
        ctx.cp_ranks = cp_ranks
        ctx.cpr = cpr
        ctx.scale = scale
        return out0, out1

    @staticmethod
    def backward(ctx, do0, do1):
        """Zig-Zag Ring FA2 backward overlapping K/V and dK/dV P2P ring exchanges."""
        q0, q1, k0, k1, v0, v1, out0, out1, lse0, lse1 = ctx.saved_tensors
        cq, ck = ctx.cq, ctx.ck
        cp_group, cp_ranks, cpr, scale = ctx.cp_group, ctx.cp_ranks, ctx.cpr, ctx.scale
        w = len(cp_ranks)
        next_peer = cp_ranks[(cpr + 1) % w]
        prev_peer = cp_ranks[(cpr - 1 + w) % w]
        do0, do1 = do0.contiguous(), do1.contiguous()

        dq0 = torch.zeros(q0.shape, dtype=torch.float32, device=q0.device)
        dq1 = torch.zeros(q1.shape, dtype=torch.float32, device=q1.device)
        kv_cur = torch.stack([k0, k1, v0, v1], dim=0).contiguous()
        kv_nxt = torch.empty_like(kv_cur) if w > 1 else None
        dkv_cur = torch.zeros(kv_cur.shape, dtype=torch.float32, device=q0.device)
        dkv_nxt = torch.empty_like(dkv_cur) if w > 1 else None
        t_dk0 = torch.empty(k0.shape, dtype=torch.float32, device=q0.device)
        t_dk1 = torch.empty(k1.shape, dtype=torch.float32, device=q0.device)
        t_dv0 = torch.empty(v0.shape, dtype=torch.float32, device=q0.device)
        t_dv1 = torch.empty(v1.shape, dtype=torch.float32, device=q0.device)
        dkv_reqs = None

        for step in range(w):
            kv_reqs = None
            if w > 1 and step + 1 < w:
                kv_reqs = _ring_p2p(kv_cur, kv_nxt, next_peer, prev_peer, cp_group)
            j = (cpr - step + w) % w
            ck0, ck1, cv0, cv1 = kv_cur[0], kv_cur[1], kv_cur[2], kv_cur[3]
            t_dk0.zero_()
            t_dk1.zero_()
            t_dv0.zero_()
            t_dv1.zero_()

            if j == cpr:
                g_q, g_k, g_v = _fa2_bwd_blk(do0, q0, ck0, cv0, out0, lse0, cq, ck, scale, True)
                dq0.add_(g_q); t_dk0.add_(g_k); t_dv0.add_(g_v)
                g_q, g_k, g_v = _fa2_bwd_blk(do1, q1, ck0, cv0, out1, lse1, cq, ck, scale, False)
                dq1.add_(g_q); t_dk0.add_(g_k); t_dv0.add_(g_v)
                g_q, g_k, g_v = _fa2_bwd_blk(do1, q1, ck1, cv1, out1, lse1, cq, ck, scale, True)
                dq1.add_(g_q); t_dk1.add_(g_k); t_dv1.add_(g_v)
            elif j < cpr:
                g_q, g_k, g_v = _fa2_bwd_blk(do0, q0, ck0, cv0, out0, lse0, cq, ck, scale, False)
                dq0.add_(g_q); t_dk0.add_(g_k); t_dv0.add_(g_v)
                g_q, g_k, g_v = _fa2_bwd_blk(do1, q1, ck0, cv0, out1, lse1, cq, ck, scale, False)
                dq1.add_(g_q); t_dk0.add_(g_k); t_dv0.add_(g_v)
            else:
                g_q, g_k, g_v = _fa2_bwd_blk(do1, q1, ck0, cv0, out1, lse1, cq, ck, scale, False)
                dq1.add_(g_q); t_dk0.add_(g_k); t_dv0.add_(g_v)
                g_q, g_k, g_v = _fa2_bwd_blk(do1, q1, ck1, cv1, out1, lse1, cq, ck, scale, False)
                dq1.add_(g_q); t_dk1.add_(g_k); t_dv1.add_(g_v)

            if dkv_reqs is not None:
                for rq in dkv_reqs:
                    rq.wait()
                dkv_cur, dkv_nxt = dkv_nxt, dkv_cur
            dkv_cur[0].add_(t_dk0)
            dkv_cur[1].add_(t_dk1)
            dkv_cur[2].add_(t_dv0)
            dkv_cur[3].add_(t_dv1)

            if w > 1:
                dkv_reqs = _ring_p2p(dkv_cur, dkv_nxt, next_peer, prev_peer, cp_group)
            if kv_reqs is not None:
                for rq in kv_reqs:
                    rq.wait()
                kv_cur, kv_nxt = kv_nxt, kv_cur

        if dkv_reqs is not None:
            for rq in dkv_reqs:
                rq.wait()
            dkv_cur = dkv_nxt

        dt = q0.dtype
        return (
            dq0.to(dt), dq1.to(dt),
            dkv_cur[0].to(dt), dkv_cur[1].to(dt),
            dkv_cur[2].to(dt), dkv_cur[3].to(dt),
            None, None, None, None,
        )


class LlamaCPBlock(nn.Module if nn is not None else object):
    """Llama transformer block with packed QKV/Gate+Up and Zig-Zag Ring FA2."""

    def __init__(self, cfg, device):
        """Initializes FP32 master weights matching Alien-ML dimensions."""
        super().__init__()
        d, h, kv, ff = cfg["dim"], cfg["heads"], cfg["kv_heads"], cfg["ffn"]
        dh = d // h
        self.d, self.h, self.kv, self.dh, self.eps = d, h, kv, dh, cfg["eps"]
        self.ff = ff
        self.q_dim = h * dh
        self.kv_dim = kv * dh
        self.scale = 1.0 / math.sqrt(dh)
        self.attn_norm = nn.Parameter(torch.empty(d, device=device, dtype=torch.float32))
        self.ffn_norm = nn.Parameter(torch.empty(d, device=device, dtype=torch.float32))
        self.w_qkv = nn.Parameter(torch.empty(self.q_dim + 2 * self.kv_dim, d, device=device, dtype=torch.float32))
        self.w_o = nn.Parameter(torch.empty(d, self.q_dim, device=device, dtype=torch.float32))
        self.w_gu = nn.Parameter(torch.empty(2 * ff, d, device=device, dtype=torch.float32))
        self.w_down = nn.Parameter(torch.empty(d, ff, device=device, dtype=torch.float32))

    def forward(self, x, cos0, sin0, cos1, sin1, bm, c, cp_group, cp_ranks, cpr):
        """Forward pass in [2*bm*c, D] chunk-major Zig-Zag layout."""
        mc = bm * c
        h1 = F.rms_norm(x, (self.d,), self.attn_norm, self.eps).to(torch.bfloat16)
        with torch.amp.autocast("cuda", dtype=torch.bfloat16):
            qkv = F.linear(h1, self.w_qkv)
        qkv0, qkv1 = qkv[:mc], qkv[mc:]
        q0, k0, v0 = qkv0.split([self.q_dim, self.kv_dim, self.kv_dim], dim=-1)
        q1, k1, v1 = qkv1.split([self.q_dim, self.kv_dim, self.kv_dim], dim=-1)
        q0 = _rope_apply_c(q0.view(bm, c, self.h, self.dh).transpose(1, 2), cos0, sin0).contiguous()
        k0 = _rope_apply_c(k0.view(bm, c, self.kv, self.dh).transpose(1, 2), cos0, sin0).contiguous()
        v0 = v0.view(bm, c, self.kv, self.dh).transpose(1, 2).contiguous()
        q1 = _rope_apply_c(q1.view(bm, c, self.h, self.dh).transpose(1, 2), cos1, sin1).contiguous()
        k1 = _rope_apply_c(k1.view(bm, c, self.kv, self.dh).transpose(1, 2), cos1, sin1).contiguous()
        v1 = v1.view(bm, c, self.kv, self.dh).transpose(1, 2).contiguous()

        o0, o1 = ZigZagRingFlashAttn.apply(
            q0, q1, k0, k1, v0, v1, cp_group, cp_ranks, cpr, self.scale
        )
        om0 = o0.transpose(1, 2).contiguous().view(mc, self.q_dim)
        om1 = o1.transpose(1, 2).contiguous().view(mc, self.q_dim)
        om = torch.cat([om0, om1], dim=0)
        with torch.amp.autocast("cuda", dtype=torch.bfloat16):
            ao = F.linear(om, self.w_o)
        x1 = x + ao.float()
        h2 = F.rms_norm(x1, (self.d,), self.ffn_norm, self.eps).to(torch.bfloat16)
        with torch.amp.autocast("cuda", dtype=torch.bfloat16):
            act = _swiglu_packed_c(F.linear(h2, self.w_gu))
            mo = F.linear(act, self.w_down)
        return x1 + mo.float()


class LlamaCPModel(nn.Module if nn is not None else object):
    """Full 16-layer Llama-1B-class CP model with chunked CE and checkpointing."""

    def __init__(self, cfg, device):
        """Constructs embedding, 16 blocks, final norm, and untied LM head."""
        super().__init__()
        self.cfg = cfg
        d, v = cfg["dim"], cfg["vocab"]
        dh = d // cfg["heads"]
        self.embed = nn.Parameter(torch.empty(v, d, device=device, dtype=torch.float32))
        self.layers = nn.ModuleList([LlamaCPBlock(cfg, device) for _ in range(cfg["layers"])])
        self.final_norm = nn.Parameter(torch.empty(d, device=device, dtype=torch.float32))
        self.lm_head = nn.Parameter(torch.empty(v, d, device=device, dtype=torch.float32))
        init_model_pt_init_(self, seed=4242)
        inv_freq = cfg["theta"] ** (
            -torch.arange(0, dh, 2, device=device, dtype=torch.float32) / dh
        )
        self.register_buffer("inv_freq", inv_freq)

    def _rope_slice(self, off, c):
        """Returns BF16 (cos, sin) of shape [1, 1, c, dh/2] for global offset off."""
        pos = torch.arange(off, off + c, device=self.inv_freq.device, dtype=torch.float32)
        freq = torch.outer(pos, self.inv_freq)
        return (
            freq.cos().to(torch.bfloat16).view(1, 1, c, -1),
            freq.sin().to(torch.bfloat16).view(1, 1, c, -1),
        )

    def forward_backward_loss(self, ids, tgts, bm, c, off0, off1, cp_group, cp_ranks, cpr):
        """Runs checkpointed 16L forward, chunked CE (2048 rows), and full backward."""
        x = F.embedding(ids, self.embed.to(torch.bfloat16)).float()
        cos0, sin0 = self._rope_slice(off0, c)
        cos1, sin1 = self._rope_slice(off1, c)
        for blk in self.layers:
            x = torch.utils.checkpoint.checkpoint(
                blk, x, cos0, sin0, cos1, sin1, bm, c, cp_group, cp_ranks, cpr,
                use_reentrant=False,
            )
        hf = F.rms_norm(x, (self.cfg["dim"],), self.final_norm, self.cfg["eps"]).to(torch.bfloat16)
        # Sequence-sharded chunked Cross-Entropy matching Alien-ML's ce_chunk=2048
        m_loc = hf.shape[0]
        ce_chunk = min(m_loc, 2048)
        n_ce = m_loc // ce_chunk
        hf_det = hf.detach().requires_grad_(True)
        lm_w = self.lm_head
        total_loss = 0.0
        for ci in range(n_ce):
            r0, r1 = ci * ce_chunk, (ci + 1) * ce_chunk
            with torch.amp.autocast("cuda", dtype=torch.bfloat16):
                logits = F.linear(hf_det[r0:r1], lm_w).float()
            loss_c = F.cross_entropy(logits, tgts[r0:r1]) / float(n_ce)
            loss_c.backward()
            total_loss += float(loss_c.detach().item())
        hf.backward(hf_det.grad)
        return total_loss


def _sync_grads(model, cp_group, dp_group):
    """Averages gradients across CP and DP groups identically to cp_train_8gpu."""
    for p in model.parameters():
        if p.grad is None:
            continue
        if cp_group is not None:
            dist.all_reduce(p.grad, op=dist.ReduceOp.AVG, group=cp_group)
        if dp_group is not None:
            dist.all_reduce(p.grad, op=dist.ReduceOp.AVG, group=dp_group)


def _run_pt_step(model, opt, ids, tgts, bm, c, off0, off1, cp_group, cp_ranks, cpr, dp_group):
    """Executes one full CP/DP training step and returns (global_loss, grad_norm)."""
    opt.zero_grad(set_to_none=True)
    loc_loss = model.forward_backward_loss(
        ids, tgts, bm, c, off0, off1, cp_group, cp_ranks, cpr
    )
    _sync_grads(model, cp_group, dp_group)
    gn = float(torch.nn.utils.clip_grad_norm_(model.parameters(), 1.0).item())
    opt.step()
    lt = torch.tensor([loc_loss], device=ids.device, dtype=torch.float32)
    dist.all_reduce(lt, op=dist.ReduceOp.AVG)
    return float(lt.item()), gn


def _build_mesh_groups(rank, cp_d, dp_d):
    """Creates orthogonal CP and DP NCCL process groups (r = dpr * cp + cpr)."""
    cpr = rank % cp_d
    dpr = rank // cp_d
    cp_group, cp_ranks = None, [rank]
    for d in range(dp_d):
        ranks = [d * cp_d + ci for ci in range(cp_d)]
        g = dist.new_group(ranks=ranks)
        if d == dpr:
            cp_group, cp_ranks = g, ranks
    dp_group = None
    if dp_d > 1:
        for ci in range(cp_d):
            ranks = [d * cp_d + ci for d in range(dp_d)]
            g = dist.new_group(ranks=ranks)
            if ci == cpr:
                dp_group = g
    return cpr, dpr, cp_group, cp_ranks, dp_group


def _bench_pt_cell(rank, dev, spec, warmup, steps_per):
    """Benchmarks one 8-GPU CP/DP cell on PyTorch 2.8, returning metrics dict on rank 0."""
    key, cp_d, dp_d, b_glob, seq = spec
    cpr, dpr, cp_group, cp_ranks, dp_group = _build_mesh_groups(rank, cp_d, dp_d)
    bm = b_glob // dp_d
    b0 = dpr * bm
    c = seq // (2 * cp_d)
    off0 = cpr * c
    off1 = (2 * cp_d - 1 - cpr) * c
    gc.collect()
    torch.cuda.empty_cache()
    torch.cuda.reset_peak_memory_stats(dev)
    torch.manual_seed(4242)

    t_cold0 = time.perf_counter()
    try:
        model = LlamaCPModel(MODEL_CFG, dev)
        opt = torch.optim.AdamW(
            model.parameters(), lr=2e-4, betas=(0.9, 0.95),
            eps=1e-8, weight_decay=0.1, fused=True,
        )
        loss_first, loss_last, gnorm = 0.0, 0.0, 0.0
        for st in range(warmup):
            ids, tgts = make_zigzag_tokens(4242, st, b0, bm, seq, cp_d, cpr, MODEL_CFG["vocab"], dev)
            loss_first, gnorm = _run_pt_step(
                model, opt, ids, tgts, bm, c, off0, off1, cp_group, cp_ranks, cpr, dp_group
            )
        torch.cuda.synchronize(dev)
        dist.barrier()
        cold_s = time.perf_counter() - t_cold0

        reps = []
        step_idx = warmup
        for _ in range(3):
            torch.cuda.synchronize(dev)
            dist.barrier()
            t0 = time.perf_counter()
            for _ in range(steps_per):
                ids, tgts = make_zigzag_tokens(
                    4242, step_idx, b0, bm, seq, cp_d, cpr, MODEL_CFG["vocab"], dev
                )
                loss_last, gnorm = _run_pt_step(
                    model, opt, ids, tgts, bm, c, off0, off1, cp_group, cp_ranks, cpr, dp_group
                )
                step_idx += 1
            torch.cuda.synchronize(dev)
            dist.barrier()
            reps.append((time.perf_counter() - t0) * 1000.0 / float(steps_per))

        pk_t = torch.tensor(
            [torch.cuda.max_memory_allocated(dev) / (1024.0 ** 3)],
            device=dev, dtype=torch.float32,
        )
        dist.all_reduce(pk_t, op=dist.ReduceOp.MAX)
        pk_gib = float(pk_t.item())
        med = sorted(reps)[1]
        tps = (b_glob * seq) / (med / 1000.0)
        rec = {
            "cp": cp_d, "dp": dp_d, "b_global": b_glob, "seq": seq,
            "total_step_ms": round(med, 4),
            "reps_ms": [round(x, 4) for x in reps],
            "tok_per_s": round(tps, 4),
            "vram_peak_gib": round(pk_gib, 4),
            "cold_start_s": round(cold_s, 4),
            "loss_first": round(loss_first, 4),
            "loss_last": round(loss_last, 4),
            "grad_norm": round(gnorm, 4),
            "oom": False,
        }
        del opt, model
    except torch.cuda.OutOfMemoryError:
        pk_gib = torch.cuda.max_memory_allocated(dev) / (1024.0 ** 3)
        rec = {
            "cp": cp_d, "dp": dp_d, "b_global": b_glob, "seq": seq,
            "total_step_ms": None, "reps_ms": [], "tok_per_s": 0.0,
            "vram_peak_gib": round(pk_gib, 4), "cold_start_s": 0.0,
            "oom": True,
        }
    gc.collect()
    torch.cuda.empty_cache()
    if rank == 0:
        print(
            f"METRIC {key} step_ms={rec['total_step_ms']} tok_s={rec['tok_per_s']} "
            f"peak_gib={rec['vram_peak_gib']} cold_s={rec['cold_start_s']} oom={rec['oom']}",
            file=sys.stderr, flush=True,
        )
    return rec


def _detect_nccl_version():
    """Returns runtime NCCL version from libnccl.so.2 (fallback: torch.cuda.nccl)."""
    try:
        import ctypes
        lib = ctypes.CDLL("libnccl.so.2")
        ver = ctypes.c_int()
        if lib.ncclGetVersion(ctypes.byref(ver)) == 0 and ver.value > 0:
            v = ver.value
            return f"{v // 10000}.{(v % 10000) // 100}.{v % 100}"
    except Exception:
        pass
    return ".".join(map(str, torch.cuda.nccl.version()))


def run_pt_worker(args):
    """Runs one torch.distributed rank across all requested CP/Ring cells."""
    os.environ.setdefault("NCCL_SHM_DISABLE", "0")
    torch.set_num_threads(1)
    torch.backends.cuda.matmul.allow_tf32 = False
    torch.backends.cudnn.allow_tf32 = False
    rank = int(os.environ["RANK"])
    local_rank = int(os.environ["LOCAL_RANK"])
    torch.cuda.set_device(local_rank)
    dev = torch.device("cuda", local_rank)
    dist.init_process_group(backend="nccl")

    specs = [s for s in CELL_SPECS if not args.cell or s[0] == args.cell]
    out = {
        "world": 8,
        "torch_version": torch.__version__,
        "nccl_version": _detect_nccl_version(),
        "pytorch_nccl_compile_version": ".".join(map(str, torch.cuda.nccl.version())),
        "token_ops_mode": _detect_token_ops_mode(),
    }
    for sp in specs:
        out[sp[0]] = _bench_pt_cell(rank, dev, sp, args.warmup, args.steps)
    if rank == 0 and args.out_json:
        with open(args.out_json, "w") as f:
            json.dump(out, f, indent=2)
    dist.destroy_process_group()


def launch_pt(args):
    """Spawns 8-GPU torch.distributed workers on GPUs 0..7."""
    env = os.environ.copy()
    env.setdefault("NCCL_SHM_DISABLE", "0")
    env["MASTER_ADDR"] = "127.0.0.1"
    env["MASTER_PORT"] = str(args.port)
    env["WORLD_SIZE"] = "8"
    procs = []
    for r in range(8):
        e = env.copy()
        e["RANK"] = str(r)
        e["LOCAL_RANK"] = str(r)
        cmd = [
            sys.executable, os.path.abspath(__file__),
            "--pt-worker", "--warmup", str(args.warmup),
            "--steps", str(args.steps),
        ]
        if args.cell:
            cmd += ["--cell", args.cell]
        if args.out_json:
            cmd += ["--out-json", args.out_json]
        procs.append(subprocess.Popen(cmd, env=e))
    rcs = [p.wait() for p in procs]
    if any(rc != 0 for rc in rcs):
        raise SystemExit(f"PyTorch 8-GPU worker failed: rcs={rcs}")


def merge_results(aln_path, pt_path, out_path):
    """Merges Alien-ML and PyTorch 8-GPU CP/Ring JSON outputs with SHA-256 provenance."""
    with open(aln_path) as f:
        aln = json.load(f)
    with open(pt_path) as f:
        pt = json.load(f)
    repo_root = os.path.abspath(os.path.join(os.path.dirname(out_path), "..", ".."))
    sha_files = {
        "bench_msl_8gpu_cp_ring_oss.aln": os.path.join(repo_root, "bench/ml/msl/bench_msl_8gpu_cp_ring_oss.aln"),
        "bench_msl_8gpu_cp_ring_oss.py": os.path.join(repo_root, "bench/ml/msl/bench_msl_8gpu_cp_ring_oss.py"),
        "m15_msl_8gpu_cp_ring_oss_parity_test.aln": os.path.join(
            repo_root, "tests/ml/m15_msl_8gpu_cp_ring_oss_parity_test.aln"
        ),
    }
    sha = {}
    for k, p in sha_files.items():
        with open(p, "rb") as fh:
            sha[k] = hashlib.sha256(fh.read()).hexdigest()

    results = {}
    comparable_sps = []
    wins = 0
    losses = 0
    pt_ooms = 0
    for key, cp_d, dp_d, b_glob, seq in CELL_SPECS:
        ac = dict(aln[key])
        pc = dict(pt[key])
        am = sorted(ac["reps_ms"])[1]
        ac["total_step_ms"] = round(am, 4)
        ac["tok_per_s"] = round((b_glob * seq) / (am / 1000.0), 4)
        if pc.get("oom"):
            sp = None
            pt_ooms += 1
            wins += 1
        else:
            pm = sorted(pc["reps_ms"])[1]
            pc["total_step_ms"] = round(pm, 4)
            pc["tok_per_s"] = round((b_glob * seq) / (pm / 1000.0), 4)
            sp = round(pm / am, 2)
            comparable_sps.append(sp)
            if sp >= 1.0:
                wins += 1
            else:
                losses += 1
        results[key] = {
            "mesh": f"CP={cp_d}" if dp_d == 1 else f"CP={cp_d}xDP={dp_d}",
            "seq": seq,
            "b_global": b_glob,
            "tokens_per_step": b_glob * seq,
            "alien_ml": ac,
            "pytorch": pc,
            "speedup_vs_pt": sp,
            "vram_ratio_pt_over_aln": (
                round(pc["vram_peak_gib"] / ac["vram_peak_gib"], 2)
                if ac["vram_peak_gib"] > 0 else None
            ),
        }

    tok_mode = pt.get("token_ops_mode", "eager_token_ops")
    aln_nccl = aln.get("nccl_version", "unknown")
    pt_nccl = pt.get("nccl_version", "unknown")
    pt_compile_nccl = pt.get("pytorch_nccl_compile_version", "unknown")
    nccl_ver = aln_nccl if aln_nccl == pt_nccl else f"alien={aln_nccl}, pytorch={pt_nccl}"
    out = {
        "meta": {
            "benchmark": "8x A100-40GB Long-Context Zig-Zag Ring FA2 & Context-Parallel Training",
            "gpu": "NVIDIA A100-40GB",
            "gpu_count": 8,
            "model": MODEL_CFG,
            "pytorch_version": pt.get("torch_version", "2.8.0+cu128"),
            "nccl_version": nccl_ver,
            "alien_nccl_version": aln_nccl,
            "pytorch_nccl_version": pt_nccl,
            "pytorch_nccl_compile_version": pt_compile_nccl,
            "nccl_shm_disable": 0,
            "pytorch_baseline": (
                f"native_FA2_GQA + async_batch_isend_irecv_zigzag_ring + "
                f"{tok_mode} + activation_checkpointing + chunked_ce_2048 + fused_AdamW"
            ),
            "script_sha256": sha,
            "protocol": {"warmup_steps": 2, "trials": 3, "steps_per_trial": 3, "allow_tf32": False},
        },
        "results": results,
        "summary": {
            "alien_ml_wins": wins,
            "pytorch_wins": losses,
            "pytorch_ooms": pt_ooms,
            "total_cells": len(CELL_SPECS),
            "avg_speedup_vs_pt": (
                round(sum(comparable_sps) / len(comparable_sps), 2) if comparable_sps else None
            ),
        },
    }
    with open(out_path, "w") as f:
        json.dump(out, f, indent=2)
    print(f"Merged 8-GPU CP/Ring results to {out_path}", file=sys.stderr)


def main():
    """Parses CLI flags and runs PyTorch 8-GPU benchmark, worker, or merge."""
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--run-pt", action="store_true")
    ap.add_argument("--pt-worker", action="store_true")
    ap.add_argument("--merge", nargs=3, metavar=("ALN", "PT", "OUT"))
    ap.add_argument("--out-json", default=None)
    ap.add_argument("--cell", default="")
    ap.add_argument("--warmup", type=int, default=2)
    ap.add_argument("--steps", type=int, default=3)
    ap.add_argument("--port", type=int, default=27700)
    args = ap.parse_args()
    if args.merge:
        merge_results(*args.merge)
        return 0
    if args.pt_worker:
        run_pt_worker(args)
        return 0
    if args.run_pt:
        launch_pt(args)
        return 0
    ap.print_help()
    return 1


if __name__ == "__main__":
    raise SystemExit(main())
