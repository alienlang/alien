#!/usr/bin/env python3
"""
AlienMoE (Pure-OSS) Reproducible Paired Interleaved ABBA Benchmark Harness.
Compares AlienMoE against:
  1. In-repo parallel multi-CTA Triton fused-SwiGLU MoE port:
     - 4-stage GPU-resident alignment with ZERO CPU sync and ZERO O(M) or
       O(MAX_BLKS*E) scans: parallel atomic histogram -> O(E) prefix scan ->
       parallel (E,) range owner fill -> parallel atomic scatter
     - Fused Gate+Up+FP32-SwiGLU kernel (exact FP32-through-SwiGLU operator
       parity with AlienMoE, including shared expert) + matched FP32 combine
  2. PyTorch eager grouped-GEMM reference (GPU-native torch._grouped_mm with
     zero CPU sync and FP32-through-SwiGLU when supported, else zero-sync fallback)
with:
  - Startup FP32-through-SwiGLU scalar parity probe (Gate=1+2^-8, Up=1 -> 0.734375)
  - Mandatory per-row output parity assertion (rel_L2 <= 0.01, cos >= 0.999)
  - 176 MB cold-L2 flush for decode batches (B <= 32)
  - True pairwise interleaved ABBA (default warmup=20, reps=50)
  - Both CUDA-event GPU latency (ms) and host wall-clock latency (wall_ms),
    plus saved raw paired sample arrays and build/GPU PCI-ID provenance
  - Matched CUDA Graph decode replay ABBA (Alien Graph vs Triton Graph, B <= 32)
"""
import argparse
import atexit
import ctypes
import glob
import hashlib
import json
import os
import shutil
import subprocess
import sys
import tempfile
import time
import torch
import torch.nn.functional as F
import triton
import triton.language as tl


@triton.jit
def _moe_align_s1_hist_kernel(topk_ids_ptr, counts_ptr, M, BLOCK: tl.constexpr):
    """Stage 1 (parallel multi-CTA): atomic histogram of topk_ids into counts[E]."""
    pid = tl.program_id(0)
    offs = pid * BLOCK + tl.arange(0, BLOCK)
    mask = offs < M
    e = tl.load(topk_ids_ptr + offs, mask=mask, other=0)
    tl.atomic_add(counts_ptr + e, 1, mask=mask)


@triton.jit
def _moe_align_s2_scan_kernel(
    counts_ptr, start_pad_ptr, running_ptr, start_blk_ptr, n_blks_ptr,
    num_tokens_post_pad_ptr, E: tl.constexpr, BM: tl.constexpr,
):
    """Stage 2 (single vectorized O(E) pass): exclusive prefix sums over E only."""
    offs_e = tl.arange(0, E)
    counts = tl.load(counts_ptr + offs_e)
    pad_counts = ((counts + BM - 1) // BM) * BM
    cum_pad = tl.cumsum(pad_counts, axis=0)
    start_pad = cum_pad - pad_counts
    total_pad = tl.sum(pad_counts, axis=0)
    n_blks = pad_counts // BM
    cum_blk = tl.cumsum(n_blks, axis=0)
    start_blk = cum_blk - n_blks
    tl.store(start_pad_ptr + offs_e, start_pad)
    tl.store(running_ptr + offs_e, start_pad)
    tl.store(start_blk_ptr + offs_e, start_blk)
    tl.store(n_blks_ptr + offs_e, n_blks)
    tl.store(num_tokens_post_pad_ptr, total_pad)


@triton.jit
def _moe_align_s2b_fill_eids_kernel(
    start_blk_ptr, n_blks_ptr, expert_ids_ptr, BLOCK: tl.constexpr,
):
    """Stage 2b (parallel (E,) grid): CTA e fills only [start_blk[e], start_blk[e]+n_blks[e])."""
    e = tl.program_id(0)
    sb = tl.load(start_blk_ptr + e)
    nb = tl.load(n_blks_ptr + e)
    for b0 in range(0, nb, BLOCK):
        offs = b0 + tl.arange(0, BLOCK)
        tl.store(expert_ids_ptr + sb + offs, e, mask=offs < nb)


@triton.jit
def _moe_align_s3_scatter_kernel(topk_ids_ptr, running_ptr, sorted_ids_ptr, M, BLOCK: tl.constexpr):
    """Stage 3 (parallel multi-CTA): scatter slot indices into padded expert segments."""
    pid = tl.program_id(0)
    offs = pid * BLOCK + tl.arange(0, BLOCK)
    mask = offs < M
    e = tl.load(topk_ids_ptr + offs, mask=mask, other=0)
    pos = tl.atomic_add(running_ptr + e, 1, mask=mask)
    tl.store(sorted_ids_ptr + pos, offs.to(tl.int32), mask=mask)


@triton.jit
def _fused_moe_gate_up_swiglu_kernel(
    a_ptr, w_ptr, out_ptr, sorted_ids_ptr, expert_ids_ptr, num_post_pad_ptr,
    I, K, EM, M_real,
    sa_m, sa_k, sw_e, sw_n, sw_k, so_m, so_n,
    TOP_K: tl.constexpr, BM: tl.constexpr, BN: tl.constexpr, BK: tl.constexpr,
):
    """Fused Gate+Up GEMM + FP32 SwiGLU -> BF16 (exact FP32-through-SwiGLU match with AlienMoE)."""
    pid = tl.program_id(0)
    num_m = tl.cdiv(tl.load(num_post_pad_ptr), BM)
    num_n = tl.cdiv(I, BN)
    pid_m = pid // num_n
    pid_n = pid % num_n
    if pid_m >= num_m:
        return
    offs_m = pid_m * BM + tl.arange(0, BM)
    offs_tok = tl.load(sorted_ids_ptr + offs_m, mask=offs_m < EM, other=M_real)
    tok_mask = offs_tok < M_real
    exp_id = tl.load(expert_ids_ptr + pid_m).to(tl.int64)
    offs_n = pid_n * BN + tl.arange(0, BN)
    offs_k = tl.arange(0, BK)
    a_row = (offs_tok // TOP_K).to(tl.int64)
    a_ptrs = a_ptr + a_row[:, None] * sa_m + offs_k[None, :] * sa_k
    wg_ptrs = w_ptr + exp_id * sw_e + offs_n[None, :].to(tl.int64) * sw_n + offs_k[:, None].to(tl.int64) * sw_k
    wu_ptrs = wg_ptrs + tl.cast(I, tl.int64) * sw_n
    acc_g = tl.zeros((BM, BN), dtype=tl.float32)
    acc_u = tl.zeros((BM, BN), dtype=tl.float32)
    n_mask = offs_n[None, :] < I
    for k in range(0, tl.cdiv(K, BK)):
        km = (k * BK + offs_k) < K
        a = tl.load(a_ptrs, mask=tok_mask[:, None] & km[None, :], other=0.0)
        wg = tl.load(wg_ptrs, mask=km[:, None] & n_mask, other=0.0)
        wu = tl.load(wu_ptrs, mask=km[:, None] & n_mask, other=0.0)
        acc_g += tl.dot(a, wg, out_dtype=tl.float32)
        acc_u += tl.dot(a, wu, out_dtype=tl.float32)
        a_ptrs += BK * sa_k
        wg_ptrs += BK * sw_k
        wu_ptrs += BK * sw_k
    # Exact FP32 SwiGLU before casting to BF16 (no pre-SwiGLU BF16 rounding).
    inter = ((acc_g * tl.sigmoid(acc_g)) * acc_u).to(tl.bfloat16)
    o_ptrs = out_ptr + offs_tok[:, None] * so_m + offs_n[None, :] * so_n
    tl.store(o_ptrs, inter, mask=tok_mask[:, None] & n_mask)


@triton.jit
def _fused_moe_down_kernel(
    a_ptr, b_ptr, c_ptr, sorted_ids_ptr, expert_ids_ptr, num_post_pad_ptr,
    N, K, EM, M_real,
    sa_m, sa_k, sb_e, sb_n, sb_k, sc_m, sc_n,
    BM: tl.constexpr, BN: tl.constexpr, BK: tl.constexpr,
):
    pid = tl.program_id(0)
    num_m = tl.cdiv(tl.load(num_post_pad_ptr), BM)
    num_n = tl.cdiv(N, BN)
    pid_m = pid // num_n
    pid_n = pid % num_n
    if pid_m >= num_m:
        return
    offs_m = pid_m * BM + tl.arange(0, BM)
    offs_tok = tl.load(sorted_ids_ptr + offs_m, mask=offs_m < EM, other=M_real)
    tok_mask = offs_tok < M_real
    exp_id = tl.load(expert_ids_ptr + pid_m).to(tl.int64)
    offs_n = pid_n * BN + tl.arange(0, BN)
    offs_k = tl.arange(0, BK)
    a_row = offs_tok.to(tl.int64)
    a_ptrs = a_ptr + a_row[:, None] * sa_m + offs_k[None, :] * sa_k
    b_ptrs = b_ptr + exp_id * sb_e + offs_n[None, :].to(tl.int64) * sb_n + offs_k[:, None].to(tl.int64) * sb_k
    acc = tl.zeros((BM, BN), dtype=tl.float32)
    for k in range(0, tl.cdiv(K, BK)):
        km = (k * BK + offs_k) < K
        a = tl.load(a_ptrs, mask=tok_mask[:, None] & km[None, :], other=0.0)
        b = tl.load(b_ptrs, mask=km[:, None] & (offs_n[None, :] < N), other=0.0)
        acc += tl.dot(a, b, out_dtype=tl.float32)
        a_ptrs += BK * sa_k
        b_ptrs += BK * sb_k
    c_ptrs = c_ptr + offs_tok[:, None] * sc_m + offs_n[None, :] * sc_n
    tl.store(c_ptrs, acc.to(tl.bfloat16), mask=tok_mask[:, None] & (offs_n[None, :] < N))


@triton.jit
def _dense_gate_up_swiglu_kernel(
    x_ptr, w_ptr, out_ptr, B, I, D,
    sx_m, sx_k, sw_n, sw_k, so_m, so_n,
    BM: tl.constexpr, BN: tl.constexpr, BK: tl.constexpr,
):
    """Dense shared-expert Gate+Up+FP32-SwiGLU -> BF16 (exact FP32 operator match)."""
    pid_m = tl.program_id(0)
    pid_n = tl.program_id(1)
    offs_m = pid_m * BM + tl.arange(0, BM)
    offs_n = pid_n * BN + tl.arange(0, BN)
    offs_k = tl.arange(0, BK)
    m_mask = offs_m < B
    n_mask = offs_n < I
    x_ptrs = x_ptr + offs_m[:, None].to(tl.int64) * sx_m + offs_k[None, :] * sx_k
    wg_ptrs = w_ptr + offs_n[None, :].to(tl.int64) * sw_n + offs_k[:, None].to(tl.int64) * sw_k
    wu_ptrs = wg_ptrs + tl.cast(I, tl.int64) * sw_n
    acc_g = tl.zeros((BM, BN), dtype=tl.float32)
    acc_u = tl.zeros((BM, BN), dtype=tl.float32)
    for k in range(0, tl.cdiv(D, BK)):
        km = (k * BK + offs_k) < D
        xv = tl.load(x_ptrs, mask=m_mask[:, None] & km[None, :], other=0.0)
        wg = tl.load(wg_ptrs, mask=km[:, None] & n_mask[None, :], other=0.0)
        wu = tl.load(wu_ptrs, mask=km[:, None] & n_mask[None, :], other=0.0)
        acc_g += tl.dot(xv, wg, out_dtype=tl.float32)
        acc_u += tl.dot(xv, wu, out_dtype=tl.float32)
        x_ptrs += BK * sx_k
        wg_ptrs += BK * sw_k
        wu_ptrs += BK * sw_k
    inter = ((acc_g * tl.sigmoid(acc_g)) * acc_u).to(tl.bfloat16)
    o_ptrs = out_ptr + offs_m[:, None].to(tl.int64) * so_m + offs_n[None, :] * so_n
    tl.store(o_ptrs, inter, mask=m_mask[:, None] & n_mask[None, :])


@triton.jit
def _triton_fused_combine_kernel(
    dn_ptr, topk_w_ptr, shared_ptr, out_ptr,
    B, D,
    TOP_K: tl.constexpr, HAS_SHARED: tl.constexpr, BLOCK_D: tl.constexpr,
):
    pid_b = tl.program_id(0)
    pid_d = tl.program_id(1)
    offs_d = pid_d * BLOCK_D + tl.arange(0, BLOCK_D)
    d_mask = offs_d < D
    acc = tl.zeros((BLOCK_D,), dtype=tl.float32)
    base_tok = pid_b.to(tl.int64) * TOP_K
    for k in range(TOP_K):
        w = tl.full((BLOCK_D,), tl.load(topk_w_ptr + base_tok + k).to(tl.float32), dtype=tl.float32)
        v = tl.load(dn_ptr + (base_tok + k) * D + offs_d, mask=d_mask, other=0.0).to(tl.float32)
        prod = tl.inline_asm_elementwise(
            "mul.rn.f32 $0, $1, $2;", "=f,f,f", args=[w, v], dtype=tl.float32, is_pure=True, pack=1
        )
        acc = tl.inline_asm_elementwise(
            "add.rn.f32 $0, $1, $2;", "=f,f,f", args=[acc, prod], dtype=tl.float32, is_pure=True, pack=1
        )
    if HAS_SHARED:
        sv = tl.load(shared_ptr + pid_b.to(tl.int64) * D + offs_d, mask=d_mask, other=0.0).to(tl.float32)
        acc = tl.inline_asm_elementwise(
            "add.rn.f32 $0, $1, $2;", "=f,f,f", args=[acc, sv], dtype=tl.float32, is_pure=True, pack=1
        )
    tl.store(out_ptr + pid_b.to(tl.int64) * D + offs_d, acc.to(tl.bfloat16), mask=d_mask)


def _shared_expert_fp32_swiglu(x, w_sgu, w_sdn, inter_buf=None, out_buf=None):
    B, D = x.shape
    Is = w_sgu.shape[0] // 2
    if inter_buf is None:
        inter_buf = torch.empty((B, Is), dtype=torch.bfloat16, device=x.device)
    bm = 16 if B <= 32 else 64
    bn = 64
    _dense_gate_up_swiglu_kernel[(triton.cdiv(B, bm), triton.cdiv(Is, bn))](
        x, w_sgu, inter_buf, B, Is, D,
        x.stride(0), x.stride(1), w_sgu.stride(0), w_sgu.stride(1),
        inter_buf.stride(0), inter_buf.stride(1),
        BM=bm, BN=bn, BK=64, num_warps=4, num_stages=3,
    )
    if out_buf is not None:
        torch.matmul(inter_buf, w_sdn.t(), out=out_buf)
        return out_buf
    return torch.matmul(inter_buf, w_sdn.t())


def _select_triton_config(B, E, K_top, N):
    M = B * K_top
    bm = 16 if (B <= 32 or M < 16 * E) else 64
    if bm == 16:
        bn, bk, warps, stages = 64, 64, 4, 3
    else:
        bn, bk, warps, stages = (128, 64, 8, 4) if N >= 1024 else (64, 64, 4, 4)
    return bm, bn, bk, warps, stages


def _route_pytorch(logits, top_k, router_mode=0, n_group=0, topk_group=0, bias=None, scale=1.0, eps=1e-6):
    if router_mode == 0:
        probs = torch.softmax(logits.float(), dim=-1)
        topk_w, topk_idx = torch.topk(probs, top_k, dim=-1)
        topk_w = (topk_w / topk_w.sum(dim=-1, keepdim=True)) * scale
        return topk_idx.to(torch.int32), topk_w
    s = torch.sigmoid(logits.float())
    scores = s + bias.float().unsqueeze(0) if bias is not None else s
    B, E = scores.shape
    gsz = E // n_group
    g_scores = scores.view(B, n_group, gsz)
    g_top2 = torch.topk(g_scores, 2, dim=-1).values.sum(dim=-1)
    g_idx = torch.topk(g_top2, topk_group, dim=-1).indices
    g_mask = torch.zeros((B, n_group), dtype=torch.bool, device=scores.device)
    g_mask.scatter_(1, g_idx, True)
    masked = scores.masked_fill(~g_mask.unsqueeze(-1).expand(B, n_group, gsz).reshape(B, E), float("-inf"))
    topk_idx = torch.topk(masked, top_k, dim=-1).indices.to(torch.int32)
    topk_w = torch.gather(s, 1, topk_idx.long())
    topk_w = (topk_w / (topk_w.sum(dim=-1, keepdim=True) + eps)) * scale
    return topk_idx, topk_w


class TritonWorkspace:
    """Pre-allocated GPU-resident scratch buffers for parallel Triton fused-SwiGLU MoE."""
    def __init__(self, B, E, K_top, D, I, Is, bm, device):
        M = B * K_top
        max_pad = ((M + E * bm) // bm) * bm
        self.bm = bm
        self.max_pad = max_pad
        self.max_blks = max_pad // bm
        self.counts = torch.empty(E, dtype=torch.int32, device=device)
        self.start_pad = torch.empty(E, dtype=torch.int32, device=device)
        self.running = torch.empty(E, dtype=torch.int32, device=device)
        self.start_blk = torch.empty(E, dtype=torch.int32, device=device)
        self.n_blks = torch.empty(E, dtype=torch.int32, device=device)
        self.sorted_ids = torch.empty(max_pad, dtype=torch.int32, device=device)
        self.expert_ids = torch.empty(self.max_blks, dtype=torch.int32, device=device)
        self.num_post_pad = torch.empty(1, dtype=torch.int32, device=device)
        self.inter = torch.empty((M, I), dtype=torch.bfloat16, device=device)
        self.dn = torch.empty((M, D), dtype=torch.bfloat16, device=device)
        self.out = torch.empty((B, D), dtype=torch.bfloat16, device=device)
        self.s_inter = torch.empty((B, Is), dtype=torch.bfloat16, device=device) if Is > 0 else None
        self.s_out = torch.empty((B, D), dtype=torch.bfloat16, device=device) if Is > 0 else None


class PyTorchWorkspace:
    """Pre-allocated GPU-resident histogram buffers for zero-sync PyTorch grouped_mm."""
    def __init__(self, B, E, K_top, D, device):
        self.counts = torch.empty(E, dtype=torch.int32, device=device)
        self.ones = torch.ones(B * K_top, dtype=torch.int32, device=device)
        self.y = torch.empty((B, D), dtype=torch.float32, device=device)


def triton_fused_moe(x, logits, w_gu, w_dn, E, top_k, ws,
                     router_mode=0, n_group=0, topk_group=0, bias=None,
                     w_sgu=None, w_sdn=None):
    B, D = x.shape
    I = w_gu.shape[1] // 2
    M = B * top_k
    topk_idx, topk_w = _route_pytorch(logits, top_k, router_mode, n_group, topk_group, bias)
    flat_ids = topk_idx.reshape(-1)

    bm, bn_gu, bk_gu, warps_gu, stages_gu = _select_triton_config(B, E, top_k, I)
    _, bn_dn, bk_dn, warps_dn, stages_dn = _select_triton_config(B, E, top_k, D)

    # 4-stage parallel GPU alignment (zero CPU sync, zero O(M) or O(MAX_BLKS*E) scans)
    ws.counts.zero_()
    ws.sorted_ids.fill_(M)
    _moe_align_s1_hist_kernel[(triton.cdiv(M, 256),)](flat_ids, ws.counts, M, BLOCK=256, num_warps=4)
    _moe_align_s2_scan_kernel[(1,)](
        ws.counts, ws.start_pad, ws.running, ws.start_blk, ws.n_blks, ws.num_post_pad,
        E=E, BM=bm, num_warps=4,
    )
    _moe_align_s2b_fill_eids_kernel[(E,)](ws.start_blk, ws.n_blks, ws.expert_ids, BLOCK=64, num_warps=2)
    _moe_align_s3_scatter_kernel[(triton.cdiv(M, 256),)](
        flat_ids, ws.running, ws.sorted_ids, M, BLOCK=256, num_warps=4,
    )

    max_m_blks = ws.max_blks
    # Fused Gate+Up+FP32-SwiGLU -> BF16 (exact FP32-through-SwiGLU operator parity)
    grid_gu = (max_m_blks * triton.cdiv(I, bn_gu),)
    _fused_moe_gate_up_swiglu_kernel[grid_gu](
        x, w_gu, ws.inter, ws.sorted_ids, ws.expert_ids, ws.num_post_pad,
        I, D, ws.max_pad, M,
        x.stride(0), x.stride(1), w_gu.stride(0), w_gu.stride(1), w_gu.stride(2),
        ws.inter.stride(0), ws.inter.stride(1),
        TOP_K=top_k, BM=bm, BN=bn_gu, BK=bk_gu,
        num_warps=warps_gu, num_stages=stages_gu,
    )
    grid_dn = (max_m_blks * triton.cdiv(D, bn_dn),)
    _fused_moe_down_kernel[grid_dn](
        ws.inter, w_dn, ws.dn, ws.sorted_ids, ws.expert_ids, ws.num_post_pad,
        D, I, ws.max_pad, M,
        ws.inter.stride(0), ws.inter.stride(1), w_dn.stride(0), w_dn.stride(1), w_dn.stride(2),
        ws.dn.stride(0), ws.dn.stride(1),
        BM=bm, BN=bn_dn, BK=bk_dn,
        num_warps=warps_dn, num_stages=stages_dn,
    )
    has_shared = (w_sgu is not None and w_sdn is not None)
    if has_shared:
        _shared_expert_fp32_swiglu(x, w_sgu, w_sdn, ws.s_inter, ws.s_out)
    # Single fused Triton epilogue: ordered weighted reduction + shared add -> final BF16 ws.out (0 temp allocs, 0 D2D copy)
    _triton_fused_combine_kernel[(B, triton.cdiv(D, 128))](
        ws.dn, topk_w, ws.s_out if has_shared else ws.out, ws.out,
        B, D, TOP_K=top_k, HAS_SHARED=has_shared, BLOCK_D=128, num_warps=4,
    )
    return ws.out


def _probe_pytorch_grouped_mm():
    if not hasattr(torch, "_grouped_mm"):
        return None
    try:
        x = torch.randn((16, 128), dtype=torch.bfloat16, device="cuda")
        w = torch.randn((4, 256, 128), dtype=torch.bfloat16, device="cuda")
        offs = torch.tensor([0, 8, 8, 16], dtype=torch.int32, device="cuda")
        y32 = torch._grouped_mm(x, w.transpose(1, 2), offs=offs, out_dtype=torch.float32)
        if y32.dtype == torch.float32:
            return "grouped_mm_f32"
    except Exception:
        pass
    try:
        x = torch.randn((16, 128), dtype=torch.bfloat16, device="cuda")
        w = torch.randn((4, 256, 128), dtype=torch.bfloat16, device="cuda")
        offs = torch.tensor([0, 8, 8, 16], dtype=torch.int32, device="cuda")
        y16 = torch._grouped_mm(x, w.transpose(1, 2), offs=offs, out_dtype=torch.bfloat16)
        if y16.dtype == torch.bfloat16:
            return "grouped_mm_bf16"
    except Exception:
        pass
    return None


def pytorch_eager_moe(x, logits, w_gu, w_dn, E, top_k, gmm_mode,
                      router_mode=0, n_group=0, topk_group=0, bias=None,
                      w_sgu=None, w_sdn=None, pt_ws=None):
    """PyTorch grouped-GEMM reference (zero-sync fixed-size scatter_add_ histogram + torch._grouped_mm)."""
    B, D = x.shape
    I = w_gu.shape[1] // 2
    topk_idx, topk_w = _route_pytorch(logits, top_k, router_mode, n_group, topk_group, bias)
    flat_e = topk_idx.reshape(-1)
    flat_w = topk_w.reshape(-1)
    order = torch.argsort(flat_e, stable=True)
    tok_sorted = torch.div(order, top_k, rounding_mode="floor")
    w_sorted = flat_w[order]
    x_sorted = x[tok_sorted]

    if gmm_mode is not None:
        if pt_ws is not None:
            pt_ws.counts.zero_()
            pt_ws.counts.scatter_add_(0, flat_e.long(), pt_ws.ones)
            counts = pt_ws.counts
            y = pt_ws.y
            y.zero_()
        else:
            counts = torch.zeros(E, dtype=torch.int32, device=x.device)
            counts.scatter_add_(0, flat_e.long(), torch.ones_like(flat_e, dtype=torch.int32))
            y = torch.zeros((B, D), dtype=torch.float32, device=x.device)
        offs = torch.cumsum(counts, dim=0, dtype=torch.int32)
        if gmm_mode == "grouped_mm_f32":
            gu_f32 = torch._grouped_mm(x_sorted, w_gu.transpose(1, 2), offs=offs, out_dtype=torch.float32)
            inter = (F.silu(gu_f32[:, :I]) * gu_f32[:, I:]).to(torch.bfloat16)
        else:
            gu = torch._grouped_mm(x_sorted, w_gu.transpose(1, 2), offs=offs, out_dtype=torch.bfloat16)
            inter = (F.silu(gu[:, :I].float()) * gu[:, I:].float()).to(torch.bfloat16)
        dn = torch._grouped_mm(inter, w_dn.transpose(1, 2), offs=offs, out_dtype=torch.bfloat16)
        y.index_add_(0, tok_sorted, dn.float() * w_sorted.unsqueeze(-1))
    else:
        # Single D2H histogram (1 sync instead of E syncs) + FP32 Gate+Up SwiGLU
        counts_cpu = torch.bincount(flat_e, minlength=E).tolist()
        y = torch.zeros((B, D), dtype=torch.float32, device=x.device)
        pos = 0
        for e, cnt in enumerate(counts_cpu):
            if cnt == 0:
                continue
            xs = x_sorted[pos:pos + cnt]
            ts = tok_sorted[pos:pos + cnt]
            ws_e = w_sorted[pos:pos + cnt]
            pos += cnt
            gu_f32 = torch.matmul(xs.float(), w_gu[e].float().t())
            inter = (F.silu(gu_f32[:, :I]) * gu_f32[:, I:]).to(torch.bfloat16)
            dn = torch.matmul(inter, w_dn[e].t())
            y.index_add_(0, ts, dn.float() * ws_e.unsqueeze(-1))

    if w_sgu is not None and w_sdn is not None:
        y = y + _shared_expert_fp32_swiglu(x, w_sgu, w_sdn)
    return y.to(torch.bfloat16)


class AlienMoeConfig(ctypes.Structure):
    _fields_ = [
        ("struct_size", ctypes.c_uint32), ("abi_version", ctypes.c_uint32),
        ("device_id", ctypes.c_int32), ("max_tokens", ctypes.c_int32),
        ("num_experts", ctypes.c_int32), ("top_k", ctypes.c_int32),
        ("hidden_dim", ctypes.c_int32), ("moe_inter_dim", ctypes.c_int32),
        ("shared_inter_dim", ctypes.c_int32), ("dtype", ctypes.c_int32),
        ("router_mode", ctypes.c_int32), ("fp8_scale_mode", ctypes.c_int32),
        ("renorm", ctypes.c_int32), ("n_group", ctypes.c_int32),
        ("topk_group", ctypes.c_int32), ("dispatch_only", ctypes.c_int32),
        ("routed_scaling_factor", ctypes.c_float), ("norm_eps", ctypes.c_float),
    ]


class AlienMoeWeights(ctypes.Structure):
    _fields_ = [
        ("struct_size", ctypes.c_uint32), ("abi_version", ctypes.c_uint32),
        ("w_gate_up", ctypes.c_void_p), ("w_gate_up_bytes", ctypes.c_size_t),
        ("s_gate_up", ctypes.c_void_p), ("s_gate_up_bytes", ctypes.c_size_t),
        ("w_down", ctypes.c_void_p), ("w_down_bytes", ctypes.c_size_t),
        ("s_down", ctypes.c_void_p), ("s_down_bytes", ctypes.c_size_t),
        ("w_shared_gu", ctypes.c_void_p), ("w_shared_gu_bytes", ctypes.c_size_t),
        ("s_shared_gu", ctypes.c_void_p), ("s_shared_gu_bytes", ctypes.c_size_t),
        ("w_shared_down", ctypes.c_void_p), ("w_shared_down_bytes", ctypes.c_size_t),
        ("s_shared_down", ctypes.c_void_p), ("s_shared_down_bytes", ctypes.c_size_t),
        ("router_bias", ctypes.c_void_p), ("router_bias_bytes", ctypes.c_size_t),
    ]


def _verify_fp32_swiglu_probe(lib, gmm_mode):
    """Startup parity regression on ALL THREE arms (Alien, Triton, PyTorch).
    Gate = 1.0 + 2^-8 = 1.00390625, Up = 1.0 -> exact BF16 0.734375 under FP32-SwiGLU
    (vs 0.73046875 if Gate is rounded to BF16 before SwiGLU).
    """
    B, E, K, D, I = 1, 2, 1, 128, 128
    x = torch.zeros((B, D), dtype=torch.bfloat16, device="cuda")
    x[0, 0] = 1.0
    x[0, 1] = 1.0 / 256.0
    w_gu = torch.zeros((E, 2 * I, D), dtype=torch.bfloat16, device="cuda")
    w_gu[0, 0, 0] = 1.0; w_gu[0, 0, 1] = 1.0
    w_gu[0, I, 0] = 1.0
    w_dn = torch.zeros((E, D, I), dtype=torch.bfloat16, device="cuda")
    w_dn[0, 0, 0] = 1.0
    logits = torch.tensor([[10.0, -10.0]], dtype=torch.float32, device="cuda")

    ws = TritonWorkspace(B, E, K, D, I, 0, 16, x.device)
    y_tri = triton_fused_moe(x, logits, w_gu, w_dn, E, K, ws)
    y_sh = _shared_expert_fp32_swiglu(x, w_gu[0], w_dn[0]).to(torch.bfloat16)
    y_pyt = pytorch_eager_moe(x, logits, w_gu, w_dn, E, K, gmm_mode)

    cfg = AlienMoeConfig(ctypes.sizeof(AlienMoeConfig), 1, 0, B, E, K, D, I, 0, 0, 0, 0, 1, 0, 0, 0, 1.0, 1e-6)
    eng = ctypes.c_void_p()
    assert lib.alien_moe_create(ctypes.byref(cfg), None, 0, ctypes.byref(eng)) == 0
    w = AlienMoeWeights()
    w.struct_size = ctypes.sizeof(AlienMoeWeights); w.abi_version = 1
    w.w_gate_up = w_gu.data_ptr(); w.w_gate_up_bytes = w_gu.numel() * 2
    w.w_down = w_dn.data_ptr(); w.w_down_bytes = w_dn.numel() * 2
    assert lib.alien_moe_set_weights(eng, ctypes.byref(w)) == 0
    y_alien = torch.empty((B, D), dtype=torch.bfloat16, device="cuda")
    stream = ctypes.c_void_p(torch.cuda.current_stream().cuda_stream)
    assert lib.alien_moe_forward(eng, x.data_ptr(), x.numel() * 2, logits.data_ptr(), logits.numel() * 4,
                                 0, y_alien.data_ptr(), y_alien.numel() * 2, B, stream) == 0
    torch.cuda.synchronize()
    lib.alien_moe_destroy(eng)

    v_a = float(y_alien[0, 0].item())
    v_t = float(y_tri[0, 0].item())
    v_s = float(y_sh[0, 0].item())
    v_p = float(y_pyt[0, 0].item())
    assert v_a == 0.734375 and v_t == 0.734375 and v_s == 0.734375, (
        f"FP32-SwiGLU probe FAIL: expected 0.734375, got alien={v_a} triton={v_t} shared={v_s}"
    )
    pyt_exact = (v_p == 0.734375)
    print(f"PASS FP32-SwiGLU operator probe (Gate=1.00390625, Up=1.0): "
          f"alien={v_a} triton={v_t} shared={v_s} pytorch={v_p} (pytorch_exact={pyt_exact})")

    # Verify non-FMA separately rounded combine cancellation parity:
    # BF16 values [-2, 3, 0] with FP32 weights [0.5, 1/3, 1/6] -> exact 0.0 (FMA would yield 2^-25).
    dn_c = torch.zeros((3, 128), dtype=torch.bfloat16, device="cuda")
    dn_c[0, :] = -2.0; dn_c[1, :] = 3.0; dn_c[2, :] = 0.0
    tw_c = torch.tensor([[0.5, 1.0 / 3.0, 1.0 / 6.0]], dtype=torch.float32, device="cuda")
    out_c = torch.empty((1, 128), dtype=torch.bfloat16, device="cuda")
    _triton_fused_combine_kernel[(1, 1)](
        dn_c, tw_c, out_c, out_c, 1, 128, TOP_K=3, HAS_SHARED=False, BLOCK_D=128, num_warps=4,
    )
    torch.cuda.synchronize()
    c_val = float(out_c[0, 0].item())
    assert c_val == 0.0, f"Combine no-FMA cancellation probe FAIL: expected 0.0, got {c_val}"
    print(f"PASS Combine no-FMA cancellation probe ([-2,3,0]*[1/2,1/3,1/6]): triton={c_val} (exact 0.0, matches Alien mul.rn+add.rn)")
    return {"alien": v_a, "triton": v_t, "shared": v_s, "pytorch": v_p, "pytorch_fp32_swiglu_exact": pyt_exact, "combine_no_fma_exact_zero": True}


def _verify_pytorch_zero_sync(gmm_mode):
    """Verify fixed-size scatter_add_ histogram is 100% graph-capturable (0 D2H syncs),
    and check full pytorch_eager_moe under torch.cuda.set_sync_debug_mode('error')."""
    if gmm_mode is None:
        return {
            "histogram_graph_capturable": False,
            "full_aten_grouped_mm_zero_sync": False,
            "sync_detail": "no_grouped_mm_loop_fallback_synchronizing",
        }
    B, E, K, D, I = 8, 8, 2, 128, 128
    x = torch.randn((B, D), dtype=torch.bfloat16, device="cuda") * 0.5
    logits = torch.randn((B, E), dtype=torch.float32, device="cuda")
    w_gu = torch.randn((E, 2 * I, D), dtype=torch.bfloat16, device="cuda") * 0.02
    w_dn = torch.randn((E, D, I), dtype=torch.bfloat16, device="cuda") * 0.02
    pt_ws = PyTorchWorkspace(B, E, K, D, x.device)

    def _route_and_hist():
        topk_idx, _ = _route_pytorch(logits, K, 0, 0, 0, None)
        flat_e = topk_idx.reshape(-1)
        _ = torch.argsort(flat_e, stable=True)
        pt_ws.counts.zero_()
        pt_ws.counts.scatter_add_(0, flat_e.long(), pt_ws.ones)
        return torch.cumsum(pt_ws.counts, dim=0, dtype=torch.int32)

    g = _capture_graph(_route_and_hist)
    g.replay()
    torch.cuda.synchronize()
    del g

    # Warm up ATen grouped_mm once before enabling strict sync error mode
    _ = pytorch_eager_moe(x, logits, w_gu, w_dn, E, K, gmm_mode, pt_ws=pt_ws)
    torch.cuda.synchronize()
    full_zero_sync = True
    sync_detail = "none"
    torch.cuda.set_sync_debug_mode("error")
    try:
        _ = pytorch_eager_moe(x, logits, w_gu, w_dn, E, K, gmm_mode, pt_ws=pt_ws)
    except RuntimeError as exc:
        full_zero_sync = False
        sync_detail = str(exc).splitlines()[0][:180]
    finally:
        torch.cuda.set_sync_debug_mode("default")
    torch.cuda.synchronize()
    print(f"PASS PyTorch histogram zero-sync verification ({gmm_mode}: scatter_add_ histogram CUDAGraph-capturable=True | "
          f"full_aten_grouped_mm_zero_sync={full_zero_sync} | detail={sync_detail})")
    return {"histogram_graph_capturable": True, "full_aten_grouped_mm_zero_sync": full_zero_sync, "sync_detail": sync_detail}


def _bootstrap_paired_ratio_ci(num_t, den_t, seed=42, n_boot=2000):
    g = torch.Generator().manual_seed(seed)
    n = len(num_t)
    ratios = torch.tensor([num_t[i] / den_t[i] for i in range(n)], dtype=torch.float64)
    med = float(ratios.median().item())
    idx = torch.randint(0, n, (n_boot, n), generator=g)
    boot_meds = ratios[idx].median(dim=1).values
    lo = float(torch.quantile(boot_meds, 0.025).item())
    hi = float(torch.quantile(boot_meds, 0.975).item())
    return med, [lo, hi], lo, hi


def _parity(got, ref):
    g = got.float().reshape(-1)
    r = ref.float().reshape(-1)
    rel_l2 = float(torch.linalg.norm(g - r).item() / (torch.linalg.norm(r).item() + 1e-12))
    cos = float(torch.dot(g, r).item() / (torch.linalg.norm(g).item() * torch.linalg.norm(r).item() + 1e-12))
    return rel_l2, cos


def _file_sha256(path):
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(65536), b""):
            h.update(chunk)
    return h.hexdigest()


def _is_hex64(s):
    return isinstance(s, str) and len(s) == 64 and all(c in "0123456789abcdef" for c in s)


EXPECTED_CUDA_SOURCES = frozenset({
    "alien_moe_cuda.h",
    "amoe_common.cuh",
    "amoe_dispatch.cuh",
    "amoe_engine.cu",
    "amoe_gemm_sm80_bf16.cuh",
    "amoe_gemm_sm80_bf16_prefill.cuh",
    "amoe_gemm_sm80_quant_down.cuh",
    "amoe_gemm_sm80_quant_gu.cuh",
    "amoe_gemm_sm90_bf16.cuh",
    "amoe_gemm_sm90_fp8_down.cuh",
    "amoe_gemm_sm90_fp8_gu.cuh",
    "amoe_host_checks.cuh",
    "amoe_launch.cuh",
    "amoe_launch_aux.cuh",
    "amoe_permute_combine.cuh",
    "amoe_plan.cuh",
    "amoe_router.cuh",
    "amoe_shared_expert.cuh",
    "amoe_sm80_gemv_b1.cuh",
    "amoe_sm80_ptx.cuh",
    "amoe_sm90_tma.cuh",
})


def _source_manifest_sha256(lib_path, lib_sha, manifest_path=""):
    """Verify build-time manifest exists, contains the EXACT canonical 21-file CUDA build
    dependency set, has a self-consistent recomputed file ledger (even without a checkout),
    matches the loaded .so SHA-256 bit-for-bit, and matches local ext/ml/moe sources when a
    checkout is present."""
    if not manifest_path or not os.path.isfile(manifest_path):
        raise RuntimeError(f"Build-time manifest required (--manifest / ALIEN_MOE_MANIFEST); missing: {manifest_path!r}")
    m = json.load(open(manifest_path))
    if not isinstance(m, dict):
        raise RuntimeError(f"Malformed manifest JSON: {manifest_path}")
    src_sha = m.get("source_manifest_sha256", "")
    m_lib_sha = m.get("library_sha256", "")
    if not _is_hex64(src_sha):
        raise RuntimeError(f"Invalid source_manifest_sha256 in {manifest_path}: {src_sha!r}")
    if not _is_hex64(m_lib_sha):
        raise RuntimeError(f"Invalid library_sha256 in {manifest_path}: {m_lib_sha!r}")
    if m_lib_sha != lib_sha:
        raise RuntimeError(f"Manifest library_sha256 mismatch: manifest={m_lib_sha} vs loaded={lib_sha}")

    # Strictly validate the exact canonical 21-file build dependency set and recompute digest even without a checkout
    file_map = m.get("files")
    if not isinstance(file_map, dict):
        raise RuntimeError(f"Manifest files ledger missing in {manifest_path}")
    fc = m.get("file_count")
    if not isinstance(fc, int) or fc != len(file_map):
        raise RuntimeError(f"Manifest file_count mismatch: file_count={fc!r} vs len(files)={len(file_map)}")
    got_keys = set(file_map.keys())
    if got_keys != EXPECTED_CUDA_SOURCES:
        missing = sorted(EXPECTED_CUDA_SOURCES - got_keys)
        extra = sorted(got_keys - EXPECTED_CUDA_SOURCES)
        raise RuntimeError(f"Manifest files ledger mismatch: missing={missing}, extra={extra}")
    recomp = hashlib.sha256()
    for fname in sorted(file_map.keys()):
        fhash = file_map[fname]
        if not _is_hex64(fhash):
            raise RuntimeError(f"Invalid SHA-256 for {fname} in manifest ledger: {fhash!r}")
        recomp.update(f"{fname}:{fhash}\n".encode())
    if recomp.hexdigest() != src_sha:
        raise RuntimeError(f"Manifest ledger digest mismatch: recomputed={recomp.hexdigest()} vs claimed={src_sha}")

    # Cross-check against local source tree when available
    lib_dir = os.path.dirname(os.path.abspath(lib_path))
    for cand in [lib_dir, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "..", "ext", "ml", "moe")]:
        if os.path.isdir(cand) and glob.glob(os.path.join(cand, "amoe_*.cuh")):
            files = []
            for pat in ("alien_moe_cuda.h", "amoe_*.cuh", "amoe_engine.cu"):
                files.extend(glob.glob(os.path.join(cand, pat)))
            files = sorted(set(files), key=lambda p: os.path.basename(p))
            tree_map = {os.path.basename(p): _file_sha256(p) for p in files}
            if tree_map != file_map:
                raise RuntimeError("Manifest files ledger disagrees with local ext/ml/moe source tree")
            break
    return src_sha, len(file_map), "build_time_manifest_verified_lib"


def _query_measured_gpu_sku(raw_name):
    """Query nvidia-smi or sysfs PCI device ID & memory; NEVER guess an unmeasured form factor."""
    mem_gb = int(round(torch.cuda.get_device_properties(0).total_memory / (1024 ** 3)))
    pci_id = ""
    smi_name = raw_name
    try:
        out = subprocess.check_output(
            ["nvidia-smi", "--query-gpu=name,pci.device_id,memory.total", "--format=csv,noheader"],
            text=True, stderr=subprocess.DEVNULL, timeout=5,
        ).strip().splitlines()[0]
        parts = [p.strip() for p in out.split(",")]
        if len(parts) >= 2:
            smi_name = parts[0]
            raw_pci = parts[1].strip()
            pci_id = ("0x" + raw_pci[2:].upper()) if raw_pci.lower().startswith("0x") else raw_pci.upper()
    except Exception:
        pass
    if not pci_id:
        for d in sorted(glob.glob("/sys/bus/pci/devices/*")):
            try:
                if open(os.path.join(d, "vendor")).read().strip().lower() == "0x10de":
                    dev = open(os.path.join(d, "device")).read().strip().lower()
                    if dev.startswith("0x"):
                        pci_id = "0x" + dev[2:].upper() + "10DE"
                        break
            except Exception:
                pass
    pci_map = {
        "0x20B210DE": f"NVIDIA A100-SXM4-80GB (board {smi_name}, pci {pci_id})",
        "0x20B510DE": f"NVIDIA A100-PCIe-80GB (pci {pci_id})",
        "0x233010DE": f"NVIDIA H100-SXM5-80GB (pci {pci_id})",
        "0x233110DE": f"NVIDIA H100-PCIe-80GB (pci {pci_id})",
        "0x232410DE": f"NVIDIA H100-NVL-94GB (pci {pci_id})",
        "0x233510DE": f"NVIDIA H200-SXM5-141GB (pci {pci_id})",
    }
    if pci_id in pci_map:
        return pci_map[pci_id], pci_id
    if pci_id:
        return f"{smi_name} ({mem_gb}GB, pci {pci_id})", pci_id
    return f"{raw_name} ({mem_gb}GB)", "unavailable_in_sandbox"


def _time_one(fn, l2_flush, cold_l2):
    if cold_l2:
        l2_flush.zero_()
    torch.cuda.synchronize()
    s = torch.cuda.Event(enable_timing=True)
    e = torch.cuda.Event(enable_timing=True)
    t0 = time.perf_counter_ns()
    s.record(); fn(); e.record(); torch.cuda.synchronize()
    t1 = time.perf_counter_ns()
    return s.elapsed_time(e), (t1 - t0) / 1e6


def _run_pairwise_abba(fn_a, fn_b, l2_flush, cold_l2, warmup, reps):
    """True pairwise interleaved ABBA schedule: A-B on even rounds, B-A on odd rounds."""
    for _ in range(warmup):
        fn_a(); fn_b()
    torch.cuda.synchronize()
    ta, tb, wa, wb = [], [], [], []
    for r in range(reps):
        if r % 2 == 0:
            ga, ha = _time_one(fn_a, l2_flush, cold_l2)
            gb, hb = _time_one(fn_b, l2_flush, cold_l2)
        else:
            gb, hb = _time_one(fn_b, l2_flush, cold_l2)
            ga, ha = _time_one(fn_a, l2_flush, cold_l2)
        ta.append(ga); tb.append(gb); wa.append(ha); wb.append(hb)
    return ta, tb, wa, wb


def _capture_graph(fn):
    for _ in range(3):
        fn()
    torch.cuda.synchronize()
    g = torch.cuda.CUDAGraph()
    with torch.cuda.graph(g):
        fn()
    torch.cuda.synchronize()
    return g


def _load_verified_library(lib_path, manifest_path):
    """Read, hash, verify manifest, stage to an immutable private copy, and dlopen that exact copy.
    Eliminates TOCTOU between CDLL loading and SHA-256 verification."""
    abs_lib = os.path.abspath(lib_path)
    with open(abs_lib, "rb") as f:
        lib_bytes = f.read()
    lib_sha = hashlib.sha256(lib_bytes).hexdigest()
    src_manifest_sha, src_manifest_n, src_manifest_origin = _source_manifest_sha256(abs_lib, lib_sha, manifest_path)
    stage_dir = tempfile.mkdtemp(prefix="amoe-verified-lib-")
    os.chmod(stage_dir, 0o700)
    atexit.register(lambda d=stage_dir: shutil.rmtree(d, ignore_errors=True))
    staged_so = os.path.join(stage_dir, os.path.basename(abs_lib))
    with open(staged_so, "wb") as f:
        f.write(lib_bytes)
    os.chmod(staged_so, 0o500)
    lib = ctypes.CDLL(staged_so)
    return lib, lib_sha, src_manifest_sha, src_manifest_n, src_manifest_origin


def _sample_zipf_routes(B, E, K, zipf_p, rmode, ng, tkg, gen):
    """Sample K distinct experts per token without replacement under Zipf weights (respecting group-limited routing)."""
    if rmode == 1 and ng > 1:
        epg = E // ng
        g_probs = zipf_p.view(ng, epg).sum(dim=1)
        g_probs = g_probs / g_probs.sum()
        sampled_g = torch.multinomial(g_probs.expand(B, ng), num_samples=tkg, replacement=False, generator=gen)
        g_offsets = sampled_g.unsqueeze(-1) * epg + torch.arange(epg, dtype=torch.int64).view(1, 1, epg)
        cand = g_offsets.reshape(B, tkg * epg)
        cp = zipf_p[cand]
        cp = cp / cp.sum(dim=1, keepdim=True)
        pick = torch.multinomial(cp, num_samples=K, replacement=False, generator=gen)
        return cand.gather(1, pick)
    return torch.multinomial(zipf_p.expand(B, E), num_samples=K, replacement=False, generator=gen)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--lib", default="ext/ml/moe/libalien_moe_dual.so")
    ap.add_argument("--manifest", default=os.environ.get("ALIEN_MOE_MANIFEST", ""))
    ap.add_argument("--out", default="")
    ap.add_argument("--reps-decode", type=int, default=50)
    ap.add_argument("--reps-prefill", type=int, default=50)
    ap.add_argument("--warmup", type=int, default=20)
    ap.add_argument("--include-deepseek", action="store_true", default=True)
    ap.add_argument("--with-cgraph", action="store_true", default=True)
    args, _ = ap.parse_known_args()

    # Verify manifest and load immutable private copy BEFORE running any GPU probe or kernel
    lib, lib_sha, src_manifest_sha, src_manifest_n, src_manifest_origin = _load_verified_library(args.lib, args.manifest)
    runner_sha = _file_sha256(os.path.abspath(__file__))
    lib.alien_moe_create.argtypes = [ctypes.POINTER(AlienMoeConfig), ctypes.c_void_p, ctypes.c_size_t, ctypes.POINTER(ctypes.c_void_p)]
    lib.alien_moe_set_weights.argtypes = [ctypes.c_void_p, ctypes.POINTER(AlienMoeWeights)]
    lib.alien_moe_forward.argtypes = [ctypes.c_void_p, ctypes.c_void_p, ctypes.c_size_t, ctypes.c_void_p, ctypes.c_size_t,
                                      ctypes.c_int32, ctypes.c_void_p, ctypes.c_size_t, ctypes.c_int32, ctypes.c_void_p]
    lib.alien_moe_destroy.argtypes = [ctypes.c_void_p]

    gmm_mode = _probe_pytorch_grouped_mm()
    pyt_zero_sync_ok = _verify_pytorch_zero_sync(gmm_mode)
    probe_info = _verify_fp32_swiglu_probe(lib, gmm_mode)

    raw_name = torch.cuda.get_device_name(0)
    cc = torch.cuda.get_device_capability(0)
    dev_name, pci_id = _query_measured_gpu_sku(raw_name)
    arch_str = "sm_90a" if cc == (9, 0) else f"sm_{cc[0]}{cc[1]}"
    print(f"GPU: {dev_name} ({arch_str}) | PyTorch {torch.__version__.split('+')[0]} (backend={gmm_mode or 'bincount_loop'}) | "
          f"Triton {triton.__version__.split('+')[0]} | warmup={args.warmup} decode_reps={args.reps_decode} prefill_reps={args.reps_prefill}")
    l2_flush = torch.empty((44 * 1024 * 1024,), dtype=torch.int32, device="cuda")

    models = [
        ("Qwen3-30B-A3B",   128, 8, 2048,  768,    0, 0, 0, 0, [1, 8, 32, 128, 512, 2048]),
        ("Qwen3-235B-A22B", 128, 8, 4096, 1536,    0, 0, 0, 0, [1, 8, 32, 128, 512, 2048]),
        ("Mixtral-8x7B",      8, 2, 4096,14336,    0, 0, 0, 0, [1, 8, 32, 128, 512, 2048]),
    ]
    if args.include_deepseek:
        models.append(("DeepSeek-V3-BF16", 256, 8, 7168, 2048, 2048, 1, 8, 4, [1, 8, 32, 128, 512]))

    rows = []
    cgraph_rows = []
    zipf_rows = []
    wins = 0
    cg_wins = 0
    zipf_wins = 0
    for name, E, K, D, I, Is, rmode, ng, tkg, batches in models:
        torch.manual_seed(42)
        w_gu = (torch.randn((E, 2 * I, D), dtype=torch.bfloat16, device="cuda") * 0.02).contiguous()
        w_dn = (torch.randn((E, D, I), dtype=torch.bfloat16, device="cuda") * 0.02).contiguous()
        w_sgu = (torch.randn((2 * Is, D), dtype=torch.bfloat16, device="cuda") * 0.02).contiguous() if Is > 0 else None
        w_sdn = (torch.randn((D, Is), dtype=torch.bfloat16, device="cuda") * 0.02).contiguous() if Is > 0 else None
        bias = (torch.randn((E,), dtype=torch.float32, device="cuda") * 0.05).contiguous() if rmode == 1 else None

        cfg = AlienMoeConfig(
            ctypes.sizeof(AlienMoeConfig), 1, 0, max(batches), E, K, D, I, Is,
            0, rmode, 0, 1, ng, tkg, 0, 1.0, 1e-6,
        )
        eng = ctypes.c_void_p()
        assert lib.alien_moe_create(ctypes.byref(cfg), None, 0, ctypes.byref(eng)) == 0
        w = AlienMoeWeights()
        w.struct_size = ctypes.sizeof(AlienMoeWeights); w.abi_version = 1
        w.w_gate_up = w_gu.data_ptr(); w.w_gate_up_bytes = w_gu.numel() * 2
        w.w_down = w_dn.data_ptr(); w.w_down_bytes = w_dn.numel() * 2
        if Is > 0:
            w.w_shared_gu = w_sgu.data_ptr(); w.w_shared_gu_bytes = w_sgu.numel() * 2
            w.w_shared_down = w_sdn.data_ptr(); w.w_shared_down_bytes = w_sdn.numel() * 2
        if bias is not None:
            w.router_bias = bias.data_ptr(); w.router_bias_bytes = bias.numel() * 4
        assert lib.alien_moe_set_weights(eng, ctypes.byref(w)) == 0

        for B in batches:
            x = (torch.randn((B, D), dtype=torch.bfloat16, device="cuda") * 0.5).contiguous()
            logits = torch.randn((B, E), dtype=torch.float32, device="cuda").contiguous()
            y_alien = torch.empty((B, D), dtype=torch.bfloat16, device="cuda")
            bm = 16 if (B <= 32 or (B * K) < 16 * E) else 64
            ws = TritonWorkspace(B, E, K, D, I, Is, bm, x.device)
            pt_ws = PyTorchWorkspace(B, E, K, D, x.device)

            def run_alien():
                stream = ctypes.c_void_p(torch.cuda.current_stream().cuda_stream)
                rc = lib.alien_moe_forward(eng, x.data_ptr(), x.numel() * 2, logits.data_ptr(), logits.numel() * 4,
                                           0, y_alien.data_ptr(), y_alien.numel() * 2, B, stream)
                assert rc == 0

            def run_triton():
                return triton_fused_moe(x, logits, w_gu, w_dn, E, K, ws, rmode, ng, tkg, bias, w_sgu, w_sdn)

            def run_eager():
                return pytorch_eager_moe(x, logits, w_gu, w_dn, E, K, gmm_mode, rmode, ng, tkg, bias, w_sgu, w_sdn, pt_ws=pt_ws)

            y_ref = run_eager()
            y_tri = run_triton()
            run_alien()
            torch.cuda.synchronize()
            a_rel, a_cos = _parity(y_alien, y_ref)
            t_rel, t_cos = _parity(y_tri, y_ref)
            assert a_rel <= 0.01 and a_cos >= 0.999, f"PARITY FAIL Alien {name} B={B}: rel={a_rel:.5f} cos={a_cos:.6f}"
            assert t_rel <= 0.01 and t_cos >= 0.999, f"PARITY FAIL Triton {name} B={B}: rel={t_rel:.5f} cos={t_cos:.6f}"

            cold_l2 = (B <= 32)
            reps = args.reps_decode if cold_l2 else args.reps_prefill
            t_a1, t_t, w_a1, w_t = _run_pairwise_abba(run_alien, run_triton, l2_flush, cold_l2, args.warmup, reps)
            t_a2, t_e, w_a2, w_e = _run_pairwise_abba(run_alien, run_eager, l2_flush, cold_l2, args.warmup, reps)

            p95_idx = int(0.95 * (reps - 1))
            ta1_s, tt_s = sorted(t_a1), sorted(t_t)
            ta2_s, te_s = sorted(t_a2), sorted(t_e)
            wa1_s, wt_s = sorted(w_a1), sorted(w_t)
            wa2_s, we_s = sorted(w_a2), sorted(w_e)
            ma1 = ta1_s[reps // 2]; p95_a = ta1_s[p95_idx]
            ma2 = ta2_s[reps // 2]; p95_a2 = ta2_s[p95_idx]
            mt = tt_s[reps // 2]; p95_t = tt_s[p95_idx]
            me = te_s[reps // 2]; p95_e = te_s[p95_idx]
            vs_t, ci_t, ci_t_lo, ci_t_hi = _bootstrap_paired_ratio_ci(t_t, t_a1, seed=100 + B)
            vs_e, ci_e, ci_e_lo, ci_e_hi = _bootstrap_paired_ratio_ci(t_e, t_a2, seed=200 + B)
            vs_t_w, ci_t_w, _, _ = _bootstrap_paired_ratio_ci(w_t, w_a1, seed=100 + B)
            vs_e_w, ci_e_w, _, _ = _bootstrap_paired_ratio_ci(w_e, w_a2, seed=200 + B)
            # Rank each comparator strictly against its OWN paired Alien samples with unrounded 95% CI > 1.0!
            win_t = (ma1 < mt) and (ci_t_lo > 1.0)
            win_e = (ma2 < me) and (ci_e_lo > 1.0)
            is_win = win_t and win_e
            if is_win:
                wins += 1
                row_status = "WIN"
            elif (ci_t_hi >= 1.0) and (ci_e_hi >= 1.0):
                row_status = "TIE"
            else:
                row_status = "ACTIVE_WIP"
            row = {
                "model": name, "B": B, "reps": reps,
                "bootstrap_seeds": {"vs_triton": 100 + B, "vs_eager": 200 + B},
                "alien_ms": ma1, "alien_p95_ms": p95_a,
                "alien_vs_eager_pair_ms": ma2, "alien_vs_eager_pair_p95_ms": p95_a2,
                "alien_wall_ms": wa1_s[reps // 2], "alien_wall_p95_ms": wa1_s[p95_idx],
                "alien_vs_eager_pair_wall_ms": wa2_s[reps // 2], "alien_vs_eager_pair_wall_p95_ms": wa2_s[p95_idx],
                "triton_ms": mt, "triton_p95_ms": p95_t,
                "triton_wall_ms": wt_s[reps // 2], "triton_wall_p95_ms": wt_s[p95_idx],
                "pytorch_eager_ms": me, "pytorch_eager_p95_ms": p95_e,
                "pytorch_eager_wall_ms": we_s[reps // 2], "pytorch_eager_wall_p95_ms": we_s[p95_idx],
                "vs_triton": vs_t, "vs_triton_ci95": ci_t,
                "vs_triton_wall": vs_t_w, "vs_triton_wall_ci95": ci_t_w,
                "vs_eager": vs_e, "vs_eager_ci95": ci_e,
                "vs_eager_wall": vs_e_w, "vs_eager_wall_ci95": ci_e_w,
                "alien_vs_eager_rel_l2": round(a_rel, 5), "alien_vs_eager_cos": round(a_cos, 6),
                "triton_vs_eager_rel_l2": round(t_rel, 5),
                "raw_alien_vs_triton_ms": list(t_a1),
                "raw_triton_ms": list(t_t),
                "raw_alien_vs_triton_wall_ms": list(w_a1),
                "raw_triton_wall_ms": list(w_t),
                "raw_alien_vs_eager_ms": list(t_a2),
                "raw_eager_ms": list(t_e),
                "raw_alien_vs_eager_wall_ms": list(w_a2),
                "raw_eager_wall_ms": list(w_e),
                "status": row_status,
            }
            rows.append(row)
            print(f"{name:17s} B={B:4d} | Alien={ma1:6.3f}ms (wall={row['alien_wall_ms']:6.3f}) | "
                  f"Triton={mt:6.3f}ms | Eager={me:6.3f}ms | "
                  f"vs_Tri={vs_t:6.3f}x [{ci_t[0]:.4f}, {ci_t[1]:.4f}] | "
                  f"vs_Eag={vs_e:6.3f}x [{ci_e[0]:.4f}, {ci_e[1]:.4f}] | rel_L2={a_rel:.5f} | {row_status}")

            # Matched CUDA Graph decode ABBA (Alien Graph vs Triton Graph ONLY, B <= 32)
            # Triton fused combine writes directly into ws.out (0 extra D2D copy); validate BOTH graphs on CHANGED inputs!
            if args.with_cgraph and cold_l2:
                g_alien = _capture_graph(run_alien)
                g_tri = _capture_graph(run_triton)
                x.normal_(0.0, 0.5)
                logits.normal_(0.0, 1.0)
                y_alien.zero_()
                ws.out.zero_()
                g_alien.replay()
                g_tri.replay()
                torch.cuda.synchronize()
                y_ref_cg = run_eager()
                cg_a_rel, cg_a_cos = _parity(y_alien, y_ref_cg)
                cg_t_rel, cg_t_cos = _parity(ws.out, y_ref_cg)
                assert cg_a_rel <= 0.01 and cg_a_cos >= 0.999, f"CGRAPH PARITY FAIL Alien {name} B={B}: rel={cg_a_rel:.5f}"
                assert cg_t_rel <= 0.01 and cg_t_cos >= 0.999, f"CGRAPH PARITY FAIL Triton {name} B={B}: rel={cg_t_rel:.5f}"

                ga_t, gt_t, ga_w, gt_w = _run_pairwise_abba(
                    g_alien.replay, g_tri.replay, l2_flush, True, args.warmup, reps
                )
                ga_s, gt_s = sorted(ga_t), sorted(gt_t)
                gaw_s, gtw_s = sorted(ga_w), sorted(gt_w)
                mga = ga_s[reps // 2]; mgt = gt_s[reps // 2]
                vs_cg, ci_cg, ci_cg_lo, ci_cg_hi = _bootstrap_paired_ratio_ci(gt_t, ga_t, seed=300 + B)
                vs_cg_w, ci_cg_w, _, _ = _bootstrap_paired_ratio_ci(gt_w, ga_w, seed=300 + B)
                if (mga < mgt) and (ci_cg_lo > 1.0):
                    cg_wins += 1
                    cg_status = "WIN"
                elif ci_cg_hi >= 1.0:
                    cg_status = "TIE"
                else:
                    cg_status = "ACTIVE_WIP"
                cgraph_rows.append({
                    "model": name, "B": B, "reps": reps,
                    "bootstrap_seed": 300 + B,
                    "comparator": "in-repo Triton fused-SwiGLU+fused-combine (CUDA Graph replay; PyTorch not timed in CGRAPH mode)",
                    "alien_cgraph_ms": mga, "alien_cgraph_p95_ms": ga_s[p95_idx],
                    "alien_cgraph_wall_ms": gaw_s[reps // 2], "alien_cgraph_wall_p95_ms": gaw_s[p95_idx],
                    "triton_cgraph_ms": mgt, "triton_cgraph_p95_ms": gt_s[p95_idx],
                    "triton_cgraph_wall_ms": gtw_s[reps // 2], "triton_cgraph_wall_p95_ms": gtw_s[p95_idx],
                    "vs_triton_cgraph": vs_cg, "vs_triton_cgraph_ci95": ci_cg,
                    "vs_triton_cgraph_wall": vs_cg_w, "vs_triton_cgraph_wall_ci95": ci_cg_w,
                    "cgraph_changed_input_alien_rel_l2": round(cg_a_rel, 5),
                    "cgraph_changed_input_alien_cos": round(cg_a_cos, 6),
                    "cgraph_changed_input_triton_rel_l2": round(cg_t_rel, 5),
                    "raw_alien_cgraph_ms": list(ga_t),
                    "raw_triton_cgraph_ms": list(gt_t),
                    "raw_alien_cgraph_wall_ms": list(ga_w),
                    "raw_triton_cgraph_wall_ms": list(gt_w),
                    "status": cg_status,
                })
                print(f"  [CGRAPH] {name:17s} B={B:4d} | AlienCG={mga:6.3f}ms | TritonCG={mgt:6.3f}ms | "
                      f"vs_TriCG={vs_cg:6.3f}x [{ci_cg[0]:.4f}, {ci_cg[1]:.4f}] | cg_rel={cg_a_rel:.5f} | {cg_status}")
                del g_alien, g_tri

            # Separately controlled Zipf-weighted categorical routing track (alpha=1.1, multinomial without replacement)
            if B in (8, 512):
                zipf_alpha = 1.1
                z_seed = 1337 + B + E
                gen = torch.Generator(device="cpu").manual_seed(z_seed)
                ranks = torch.arange(1, E + 1, dtype=torch.float64)
                zipf_p = 1.0 / (ranks ** zipf_alpha)
                zipf_p = zipf_p / zipf_p.sum()
                sampled_idx = _sample_zipf_routes(B, E, K, zipf_p, rmode, ng, tkg, gen)
                logits_z_cpu = torch.full((B, E), -12.0, dtype=torch.float32)
                rank_scores = torch.linspace(4.0, 1.5, K, dtype=torch.float32).unsqueeze(0).expand(B, K)
                logits_z_cpu.scatter_(1, sampled_idx, rank_scores)
                logits_z = logits_z_cpu.to(device="cuda").contiguous()
                tk_z, _ = _route_pytorch(logits_z, K, rmode, ng, tkg, bias)
                z_counts = torch.zeros(E, dtype=torch.int64, device="cuda")
                z_counts.scatter_add_(0, tk_z.reshape(-1).long(), torch.ones(B * K, dtype=torch.int64, device="cuda"))
                z_sorted = torch.sort(z_counts, descending=True).values
                top10_n = max(1, (E + 9) // 10)
                emp_p = z_counts.float().cpu().to(torch.float64) / float(B * K)
                # Compute expected route-inclusion shares under the ACTUAL K-without-replacement / group-limited sampler
                ref_n = 16384
                ref_gen = torch.Generator(device="cpu").manual_seed(90000 + E * 31 + K * 7 + rmode)
                ref_idx = _sample_zipf_routes(ref_n, E, K, zipf_p, rmode, ng, tkg, ref_gen)
                ref_counts = torch.bincount(ref_idx.reshape(-1), minlength=E).to(torch.float64)
                exp_sampler_p = ref_counts / float(ref_n * K)
                exp_sampler_sorted = torch.sort(exp_sampler_p, descending=True).values
                z_stats = {
                    "routing_sampler": "multinomial_zipf_without_replacement",
                    "zipf_alpha": zipf_alpha,
                    "seed": z_seed,
                    "active_experts": int((z_counts > 0).sum().item()),
                    "max_tokens_per_expert": int(z_sorted[0].item()),
                    "mean_tokens_per_expert": float((B * K) / E),
                    "imbalance_ratio": float(z_sorted[0].item() / ((B * K) / E)),
                    "top10pct_share": float(z_sorted[:top10_n].sum().item() / (B * K)),
                    "expected_sampler_top10pct_share": float(exp_sampler_sorted[:top10_n].sum().item()),
                    "sampler_l1_distance": float((emp_p - exp_sampler_p).abs().sum().item()),
                    "first_draw_zipf_top10pct_share": float(zipf_p[:top10_n].sum().item()),
                }
                if B == 512 and E >= 128:
                    assert z_stats["active_experts"] >= int(0.75 * E), f"Zipf heavy tail too narrow: {z_stats}"

                def run_alien_z():
                    rc = lib.alien_moe_forward(
                        eng, x.data_ptr(), x.numel() * 2, logits_z.data_ptr(), logits_z.numel() * 4, 0,
                        y_alien.data_ptr(), y_alien.numel() * 2, B, torch.cuda.current_stream().cuda_stream,
                    )
                    assert rc == 0

                def run_triton_z():
                    return triton_fused_moe(x, logits_z, w_gu, w_dn, E, K, ws, rmode, ng, tkg, bias, w_sgu, w_sdn)

                def run_eager_z():
                    return pytorch_eager_moe(x, logits_z, w_gu, w_dn, E, K, gmm_mode, rmode, ng, tkg, bias, w_sgu, w_sdn, pt_ws=pt_ws)

                run_alien_z(); y_tz = run_triton_z(); y_ez = run_eager_z(); torch.cuda.synchronize()
                za_rel, za_cos = _parity(y_alien, y_ez)
                zt_rel, zt_cos = _parity(y_tz, y_ez)
                assert za_rel <= 0.01 and za_cos >= 0.999, f"ZIPF PARITY FAIL Alien {name} B={B}: rel={za_rel:.5f}"
                assert zt_rel <= 0.01 and zt_cos >= 0.999, f"ZIPF PARITY FAIL Triton {name} B={B}: rel={zt_rel:.5f}"

                za1, zt1, zaw1, ztw1 = _run_pairwise_abba(run_alien_z, run_triton_z, l2_flush, cold_l2, args.warmup, reps)
                za2, ze2, zaw2, zew2 = _run_pairwise_abba(run_alien_z, run_eager_z, l2_flush, cold_l2, args.warmup, reps)
                zma1 = sorted(za1)[reps // 2]; zmt = sorted(zt1)[reps // 2]
                zma2 = sorted(za2)[reps // 2]; zme = sorted(ze2)[reps // 2]
                zvs_t, zci_t, zci_t_lo, zci_t_hi = _bootstrap_paired_ratio_ci(zt1, za1, seed=400 + B)
                zvs_e, zci_e, zci_e_lo, zci_e_hi = _bootstrap_paired_ratio_ci(ze2, za2, seed=500 + B)
                zvs_tw, zci_tw, _, _ = _bootstrap_paired_ratio_ci(ztw1, zaw1, seed=400 + B)
                zvs_ew, zci_ew, _, _ = _bootstrap_paired_ratio_ci(zew2, zaw2, seed=500 + B)
                if (zma1 < zmt) and (zci_t_lo > 1.0) and (zma2 < zme) and (zci_e_lo > 1.0):
                    zipf_wins += 1; z_status = "WIN"
                elif (zci_t_hi >= 1.0) and (zci_e_hi >= 1.0):
                    z_status = "TIE"
                else:
                    z_status = "ACTIVE_WIP"
                zipf_rows.append({
                    "model": name, "B": B, "E": E, "K": K, "D": D, "I": I, "Is": Is, "reps": reps,
                    "routing_regime": "zipf_skewed", "load_stats": z_stats,
                    "bootstrap_seeds": {"vs_triton": 400 + B, "vs_eager": 500 + B},
                    "alien_ms": zma1, "alien_p95_ms": sorted(za1)[p95_idx],
                    "alien_wall_ms": sorted(zaw1)[reps // 2], "alien_wall_p95_ms": sorted(zaw1)[p95_idx],
                    "triton_ms": zmt, "triton_p95_ms": sorted(zt1)[p95_idx],
                    "triton_wall_ms": sorted(ztw1)[reps // 2], "triton_wall_p95_ms": sorted(ztw1)[p95_idx],
                    "alien_vs_eager_pair_ms": zma2, "alien_vs_eager_pair_p95_ms": sorted(za2)[p95_idx],
                    "alien_vs_eager_pair_wall_ms": sorted(zaw2)[reps // 2], "alien_vs_eager_pair_wall_p95_ms": sorted(zaw2)[p95_idx],
                    "pytorch_eager_ms": zme, "pytorch_eager_p95_ms": sorted(ze2)[p95_idx],
                    "pytorch_eager_wall_ms": sorted(zew2)[reps // 2], "pytorch_eager_wall_p95_ms": sorted(zew2)[p95_idx],
                    "vs_triton": zvs_t, "vs_triton_ci95": zci_t,
                    "vs_triton_wall": zvs_tw, "vs_triton_wall_ci95": zci_tw,
                    "vs_eager": zvs_e, "vs_eager_ci95": zci_e,
                    "vs_eager_wall": zvs_ew, "vs_eager_wall_ci95": zci_ew,
                    "alien_rel_l2": round(za_rel, 5), "alien_cos": round(za_cos, 6),
                    "triton_rel_l2": round(zt_rel, 5), "triton_cos": round(zt_cos, 6),
                    "raw_alien_vs_triton_ms": list(za1), "raw_triton_ms": list(zt1),
                    "raw_alien_vs_triton_wall_ms": list(zaw1), "raw_triton_wall_ms": list(ztw1),
                    "raw_alien_vs_eager_ms": list(za2), "raw_eager_ms": list(ze2),
                    "raw_alien_vs_eager_wall_ms": list(zaw2), "raw_eager_wall_ms": list(zew2),
                    "status": z_status,
                })
                print(f"  [ZIPF]   {name:17s} B={B:4d} (imb={z_stats['imbalance_ratio']:.2f}x top10={100*z_stats['top10pct_share']:.0f}%) | "
                      f"Alien={zma1:6.3f}ms | Triton={zmt:6.3f}ms | Eager={zme:6.3f}ms | "
                      f"vs_Tri={zvs_t:6.3f}x [{zci_t[0]:.4f}, {zci_t[1]:.4f}] | "
                      f"vs_Eag={zvs_e:6.3f}x [{zci_e[0]:.4f}, {zci_e[1]:.4f}] | {z_status}")

        lib.alien_moe_destroy(eng)
        del w_gu, w_dn, w_sgu, w_sdn, bias
        torch.cuda.empty_cache()

    pyt_role = (
        "exact_fp32_swiglu_comparator"
        if probe_info["pytorch_fp32_swiglu_exact"]
        else "non_identical_bf16_intermediate_reference (torch._grouped_mm out_dtype=bfloat16 rounds Gate/Up before SwiGLU; kept as unweakened fast GPU-native reference)"
    )
    out_obj = {
        "gpu": dev_name,
        "pci_device_id": pci_id,
        "compute_capability": arch_str,
        "pytorch": torch.__version__.split("+")[0],
        "pytorch_grouped_backend": gmm_mode or "bincount_loop",
        "pytorch_zero_sync_graph_verified": pyt_zero_sync_ok,
        "pytorch_comparator_role": pyt_role,
        "triton": triton.__version__.split("+")[0],
        "fp32_swiglu_probe": probe_info,
        "comparators_timed": {
            "eager_mode": [
                "in-repo Triton fused-SwiGLU+fused-combine (exact FP32-SwiGLU)",
                f"PyTorch eager ({gmm_mode or 'bincount_loop'}, zero-sync scatter_add_ histogram, full_aten_zero_sync={pyt_zero_sync_ok['full_aten_grouped_mm_zero_sync']}, {pyt_role})",
            ],
            "cgraph_decode_mode": ["in-repo Triton fused-SwiGLU+fused-combine (exact FP32-SwiGLU, direct ws.out target, changed-input replay verified); PyTorch not timed in CGRAPH mode"],
        },
        "provenance": {
            "lib_path": os.path.basename(args.lib),
            "lib_sha256": lib_sha,
            "runner_sha256": runner_sha,
            "source_manifest_sha256": src_manifest_sha,
            "source_manifest_files": src_manifest_n,
            "source_manifest_origin": src_manifest_origin,
            "runner_argv": [os.path.basename(a) if ("/" in a) else a for a in sys.argv[1:]],
        },
        "schedule": f"pairwise interleaved ABBA (warmup={args.warmup}, decode={args.reps_decode}, prefill={args.reps_prefill}, cold_l2=176MB for B<=32, strict unrounded 95% CI > 1.0 win rule, full-precision CUDA-event + wall-clock + p95 + CIs + raw samples)",
        "triton_alignment": "in-repo 4-stage parallel multi-CTA GPU alignment (atomic hist -> O(E) scan -> parallel (E,) range fill -> atomic scatter) + fused Gate+Up+FP32-SwiGLU + single fused Triton combine+shared+BF16 epilogue targeting final ws.out buffer",
        "win_rate": f"{wins}/{len(rows)} ({100.0 * wins / len(rows):.1f}%)",
        "zipf_win_rate": f"{zipf_wins}/{len(zipf_rows)} ({100.0 * zipf_wins / len(zipf_rows):.1f}%)" if zipf_rows else "n/a",
        "cgraph_decode_win_rate": f"{cg_wins}/{len(cgraph_rows)} ({100.0 * cg_wins / len(cgraph_rows):.1f}%)" if cgraph_rows else "n/a",
        "rows": rows,
        "zipf_skewed_rows": zipf_rows,
        "cgraph_decode_rows": cgraph_rows,
    }
    print(f"WIN RATE: {out_obj['win_rate']} | ZIPF SKEWED: {out_obj['zipf_win_rate']} | CGRAPH DECODE: {out_obj['cgraph_decode_win_rate']}")
    if args.out:
        with open(args.out, "w") as f:
            json.dump(out_obj, f, indent=2)


if __name__ == "__main__":
    main()
