#!/usr/bin/env python3
"""Real OpenAI GPT-OSS-120B MXFP4 PyTorch 2.6 + Triton 3.2 Benchmark & Merger.

Zero-sandbag PyTorch baseline loading the exact same 61 GB pretrained MXFP4
checkpoint via zero-copy mmap:
  - Packed MXFP4 weights in HBM (~61 GiB resident; 240 GB BF16 cannot fit in 80 GB)
  - Fused QKV BF16 cuBLAS linear + fused Triton residual-add + RMSNorm
  - Fused Triton YaRN RoPE + ring/full KV cache update
  - Fused Triton FlashAttention-2 + Split-KV FlashDecoding with exact attention sinks
  - Fused Triton MXFP4 MoE kernels (zero .tolist() syncs, zero 128-expert Python loops,
    graph-safe grouped Tensor-Core tl.dot decode for B>=8 and tuned BLOCK_N=128 prefill)
  - Static torch.cuda.CUDAGraph() capture for all decode cells (B=1, B=8, B=32)

Usage:
  bench_msl_gpt_oss_120b_mxfp4_oss.py --run-pt <ckpt_dir> <out_pt.json>
  bench_msl_gpt_oss_120b_mxfp4_oss.py --merge <aln.json> <pt.json> <ckpt_dir> <out.json>
"""

import gc
import hashlib
import json
import math
import mmap
import os
import statistics
import struct
import sys
import time

import torch
import torch.nn.functional as F
import triton
import triton.language as tl


PROMPT_IDS = [
    200006, 17360, 200008, 3575, 553, 17554, 162016, 11, 261, 4410, 6439, 2359,
    22203, 656, 7788, 17527, 558, 30377, 289, 25, 4465, 279, 2, 13888, 18403,
    25, 8450, 11, 49159, 11, 1721, 13, 21030, 2804, 413, 7360, 395, 1753, 3176,
    13, 200007, 200006, 1428, 200008, 4827, 382, 290, 9029, 328, 11930, 30,
    30985, 306, 1001, 4022, 21872, 13, 200007, 200006, 173781,
]
STOP_IDS = {200002, 199999}


# ---------------------------------------------------------------------------
# Triton Kernels: Add+RMSNorm, RoPE+KV, Sink-Attention, MXFP4 MoE
# ---------------------------------------------------------------------------

@triton.jit
def _triton_add_rmsnorm(
    h_ptr, delta_ptr, w_ptr, out_ptr,
    D: tl.constexpr, EPS: tl.constexpr,
    HAS_DELTA: tl.constexpr, BLOCK_D: tl.constexpr,
):
    """Fused optional residual add (h += delta) + RMSNorm in one HBM pass."""
    row = tl.program_id(0).to(tl.int64)
    cols = tl.arange(0, BLOCK_D)
    mask = cols < D
    off = row * D + cols
    v = tl.load(h_ptr + off, mask=mask, other=0.0).to(tl.float32)
    if HAS_DELTA:
        d = tl.load(delta_ptr + off, mask=mask, other=0.0).to(tl.float32)
        v_bf = (v + d).to(tl.bfloat16)
        tl.store(h_ptr + off, v_bf, mask=mask)
        v = v_bf.to(tl.float32)
    ss = tl.sum(v * v, axis=0)
    inv = 1.0 / tl.sqrt(ss / D + EPS)
    w = tl.load(w_ptr + cols, mask=mask, other=0.0).to(tl.float32)
    tl.store(out_ptr + off, (v * inv * w).to(tl.bfloat16), mask=mask)


@triton.jit
def _triton_moe_combine_add(
    h_ptr, out_slots_ptr,
    D: tl.constexpr, K_TOP: tl.constexpr, BLOCK_D: tl.constexpr,
):
    """Fused MoE top-K slot reduction + residual add into h bf16[M, D]."""
    row = tl.program_id(0).to(tl.int64)
    cols = tl.arange(0, BLOCK_D)
    mask = cols < D
    s = tl.zeros([BLOCK_D], dtype=tl.float32)
    base = row * K_TOP * D + cols
    for k in tl.static_range(0, K_TOP):
        s += tl.load(out_slots_ptr + base + k * D, mask=mask, other=0.0)
    hv = tl.load(h_ptr + row * D + cols, mask=mask, other=0.0).to(tl.float32)
    tl.store(h_ptr + row * D + cols, (hv + s).to(tl.bfloat16), mask=mask)


@triton.jit
def _triton_qkv_rope_kv(
    qkv_ptr, cos_ptr, sin_ptr, pos_ptr, q_out_ptr, kc_ptr, vc_ptr,
    B, T, pos0, max_pos, cap, Hq: tl.constexpr, Hkv: tl.constexpr,
    D: tl.constexpr, HALF: tl.constexpr, USE_POS_PTR: tl.constexpr,
):
    """Fused QKV split + YaRN RoPE (rotate_half) + ring/full KV write."""
    bt = tl.program_id(0)
    head = tl.program_id(1)
    b = bt // T
    t = bt - b * T
    if USE_POS_PTR:
        p = tl.load(pos_ptr + b)
    else:
        p = pos0 + t
    p = tl.maximum(0, tl.minimum(p, max_pos - 1))
    slot = p % cap
    offs = tl.arange(0, HALF)
    c = tl.load(cos_ptr + p * HALF + offs)
    s = tl.load(sin_ptr + p * HALF + offs)
    qkv_stride = (Hq + 2 * Hkv) * D
    row = qkv_ptr + bt.to(tl.int64) * qkv_stride
    if head < Hq:
        qp = row + head * D
        x1 = tl.load(qp + offs).to(tl.float32)
        x2 = tl.load(qp + offs + HALF).to(tl.float32)
        qo = q_out_ptr + (bt.to(tl.int64) * Hq + head) * D
        tl.store(qo + offs, (x1 * c - x2 * s).to(tl.bfloat16))
        tl.store(qo + offs + HALF, (x2 * c + x1 * s).to(tl.bfloat16))
    else:
        hkv = head - Hq
        kp = row + (Hq + hkv) * D
        vp = row + (Hq + Hkv + hkv) * D
        k1 = tl.load(kp + offs).to(tl.float32)
        k2 = tl.load(kp + offs + HALF).to(tl.float32)
        kv_off = ((b.to(tl.int64) * cap + slot) * Hkv + hkv) * D
        tl.store(kc_ptr + kv_off + offs, (k1 * c - k2 * s).to(tl.bfloat16))
        tl.store(kc_ptr + kv_off + offs + HALF, (k2 * c + k1 * s).to(tl.bfloat16))
        tl.store(vc_ptr + kv_off + offs, tl.load(vp + offs))
        tl.store(vc_ptr + kv_off + offs + HALF, tl.load(vp + offs + HALF))


@triton.jit
def _triton_sink_attn_prefill(
    q_ptr, kc_ptr, vc_ptr, sinks_ptr, out_ptr,
    T, pos0, cap, Hq: tl.constexpr, Hkv: tl.constexpr, D: tl.constexpr,
    WINDOW: tl.constexpr, BLOCK_M: tl.constexpr, BLOCK_N: tl.constexpr,
):
    """Tensor-Core FlashAttention-2 prefill with causal/sliding window + attention sinks."""
    pid_m = tl.program_id(0)
    bhq = tl.program_id(1)
    b = bhq // Hq
    hq = bhq - b * Hq
    hkv = hq // (Hq // Hkv)

    rm = pid_m * BLOCK_M + tl.arange(0, BLOCK_M)
    rd = tl.arange(0, D)
    q_mask = rm < T
    q_off = ((b.to(tl.int64) * T + rm[:, None]) * Hq + hq) * D + rd[None, :]
    q = tl.load(q_ptr + q_off, mask=q_mask[:, None], other=0.0)

    q_pos = pos0 + rm
    m_i = tl.full([BLOCK_M], -1e30, dtype=tl.float32)
    l_i = tl.zeros([BLOCK_M], dtype=tl.float32)
    acc = tl.zeros([BLOCK_M, D], dtype=tl.float32)
    scale: tl.constexpr = 1.0 / (D ** 0.5)

    cta_q0 = pos0 + pid_m * BLOCK_M
    cta_qmax = tl.minimum(pos0 + (pid_m + 1) * BLOCK_M - 1, pos0 + T - 1)
    t_start = tl.maximum(0, cta_q0 - WINDOW + 1) if WINDOW > 0 else 0
    t_end = cta_qmax + 1
    kv_base = b.to(tl.int64) * cap * Hkv * D + hkv * D
    kv_t_stride = Hkv * D

    for tb in range(t_start, t_end, BLOCK_N):
        rn = tb + tl.arange(0, BLOCK_N)
        n_mask = rn < t_end
        slots = rn % cap if WINDOW > 0 else rn
        kv_off = kv_base + slots[:, None].to(tl.int64) * kv_t_stride + rd[None, :]
        k = tl.load(kc_ptr + kv_off, mask=n_mask[:, None], other=0.0)
        v = tl.load(vc_ptr + kv_off, mask=n_mask[:, None], other=0.0)
        qk = tl.dot(q, tl.trans(k), out_dtype=tl.float32) * scale
        valid = n_mask[None, :] & (rn[None, :] <= q_pos[:, None])
        if WINDOW > 0:
            valid = valid & ((q_pos[:, None] - rn[None, :]) < WINDOW)
        qk = tl.where(valid, qk, -1e30)
        m_ij = tl.maximum(m_i, tl.max(qk, axis=1))
        alpha = tl.exp(m_i - m_ij)
        p = tl.where(valid, tl.exp(qk - m_ij[:, None]), 0.0)
        l_i = l_i * alpha + tl.sum(p, axis=1)
        acc = acc * alpha[:, None] + tl.dot(p.to(tl.bfloat16), v, out_dtype=tl.float32)
        m_i = m_ij

    sink_h = tl.load(sinks_ptr + hq).to(tl.float32)
    m_fin = tl.maximum(m_i, sink_h)
    a_kv = tl.exp(m_i - m_fin)
    l_fin = l_i * a_kv + tl.exp(sink_h - m_fin)
    inv_l = tl.where(l_fin > 0.0, a_kv / l_fin, 0.0)
    out = (acc * inv_l[:, None]).to(tl.bfloat16)
    tl.store(out_ptr + q_off, out, mask=q_mask[:, None])


@triton.jit
def _triton_sink_attn_decode(
    q_ptr, kc_ptr, vc_ptr, sinks_ptr, sl_ptr, out_ptr, so_ptr, sml_ptr,
    cap, Hq: tl.constexpr, Hkv: tl.constexpr, D: tl.constexpr,
    WINDOW: tl.constexpr, NSPLITS: tl.constexpr, BLOCK_N: tl.constexpr,
    GQA: tl.constexpr,
):
    """GQA-grouped Split-KV FlashDecoding with exact sliding ring-buffer + sinks."""
    sp = tl.program_id(0)
    hkv = tl.program_id(1)
    b = tl.program_id(2)
    sl = tl.load(sl_ptr + b)
    if WINDOW == 0:
        sl = tl.minimum(sl, cap)
    w_start = tl.maximum(0, sl - WINDOW) if WINDOW > 0 else 0
    total_kv = tl.maximum(0, sl - w_start)
    chunk = (total_kv + NSPLITS - 1) // NSPLITS
    kv_start = tl.minimum(w_start + sp * chunk, sl)
    kv_end = tl.minimum(kv_start + chunk, sl)

    rg = tl.arange(0, GQA)
    rd = tl.arange(0, D)
    hq = hkv * GQA + rg
    q_off = (b.to(tl.int64) * Hq + hq[:, None]) * D + rd[None, :]
    q = tl.load(q_ptr + q_off).to(tl.float32)

    m_i = tl.full([GQA], -1e30, dtype=tl.float32)
    l_i = tl.zeros([GQA], dtype=tl.float32)
    acc = tl.zeros([GQA, D], dtype=tl.float32)
    scale: tl.constexpr = 1.0 / (D ** 0.5)
    kv_base = b.to(tl.int64) * cap * Hkv * D + hkv * D
    kv_t_stride = Hkv * D

    for tb in range(kv_start, kv_end, BLOCK_N):
        rn = tb + tl.arange(0, BLOCK_N)
        n_mask = rn < kv_end
        slots = rn % cap if WINDOW > 0 else rn
        kv_off = kv_base + slots[:, None].to(tl.int64) * kv_t_stride + rd[None, :]
        k = tl.load(kc_ptr + kv_off, mask=n_mask[:, None], other=0.0).to(tl.float32)
        v = tl.load(vc_ptr + kv_off, mask=n_mask[:, None], other=0.0).to(tl.float32)
        qk = tl.sum(q[:, None, :] * k[None, :, :], axis=2) * scale
        qk = tl.where(n_mask[None, :], qk, -1e30)
        m_ij = tl.maximum(m_i, tl.max(qk, axis=1))
        alpha = tl.exp(m_i - m_ij)
        p = tl.where(n_mask[None, :], tl.exp(qk - m_ij[:, None]), 0.0)
        l_i = l_i * alpha + tl.sum(p, axis=1)
        acc = acc * alpha[:, None] + tl.sum(p[:, :, None] * v[None, :, :], axis=1)
        m_i = m_ij

    if NSPLITS == 1:
        sink_h = tl.load(sinks_ptr + hq).to(tl.float32)
        m_fin = tl.maximum(m_i, sink_h)
        a_kv = tl.where(l_i > 0.0, tl.exp(m_i - m_fin), 0.0)
        l_fin = l_i * a_kv + tl.exp(sink_h - m_fin)
        inv_l = tl.where(l_fin > 0.0, a_kv / l_fin, 0.0)
        tl.store(out_ptr + q_off, (acc * inv_l[:, None]).to(tl.bfloat16))
    else:
        bh = b.to(tl.int64) * Hq + hq
        so_off = (bh[:, None] * NSPLITS + sp) * D + rd[None, :]
        tl.store(so_ptr + so_off, acc)
        ml_off = (bh * NSPLITS + sp) * 2
        tl.store(sml_ptr + ml_off, m_i)
        tl.store(sml_ptr + ml_off + 1, l_i)


@triton.jit
def _triton_sink_attn_reduce(
    so_ptr, sml_ptr, sinks_ptr, out_ptr,
    Hq: tl.constexpr, D: tl.constexpr, NSPLITS: tl.constexpr,
):
    """Reduces Split-KV partials and folds learned per-head attention sinks."""
    hq = tl.program_id(0)
    b = tl.program_id(1)
    bh = b.to(tl.int64) * Hq + hq
    rs = tl.arange(0, NSPLITS)
    rd = tl.arange(0, D)
    ml_off = (bh * NSPLITS + rs) * 2
    ms = tl.load(sml_ptr + ml_off)
    ls = tl.load(sml_ptr + ml_off + 1)
    sink_h = tl.load(sinks_ptr + hq).to(tl.float32)
    m_valid = tl.where(ls > 0.0, ms, -1e30)
    m_max = tl.maximum(tl.max(m_valid, axis=0), sink_h)
    w = tl.where(ls > 0.0, tl.exp(ms - m_max), 0.0)
    l_tot = tl.exp(sink_h - m_max) + tl.sum(ls * w, axis=0)
    so_off = (bh * NSPLITS + rs[:, None]) * D + rd[None, :]
    po = tl.load(so_ptr + so_off)
    acc = tl.sum(po * w[:, None], axis=0)
    inv_l = tl.where(l_tot > 0.0, 1.0 / l_tot, 0.0)
    tl.store(out_ptr + bh * D + rd, (acc * inv_l).to(tl.bfloat16))


@triton.jit
def _decode_e2m1(nib):
    """Decodes OCP MXFP4 E2M1 4-bit unsigned nibbles to exact float32."""
    m = nib & 7
    bf = tl.where(m >= 2, 0x3F00 + (m << 6), tl.where(m > 0, 0x3F00, 0))
    bits = (bf << 16) | ((nib & 8) << 28)
    return bits.to(tl.float32, bitcast=True)


@triton.jit
def _decode_ue8m0(e_u8):
    """Decodes OCP MXFP4 UE8M0 scale bytes to exact float32 powers of two."""
    e = e_u8.to(tl.int32)
    bits = tl.where(e == 0, 0x00400000, tl.where(e == 255, 0x7FC00000, e << 23))
    return bits.to(tl.float32, bitcast=True)


@triton.jit
def _triton_mxfp4_moe_gate_up_decode(
    x_ptr, blk_ptr, sc_ptr, bias_ptr, topi_ptr, act_ptr,
    I: tl.constexpr, K: tl.constexpr, K_TOP: tl.constexpr,
    ALPHA: tl.constexpr, LIMIT: tl.constexpr, BLOCK_N: tl.constexpr,
):
    """Fused MXFP4 Gate+Up+Bias+Clamped-SwiGLU for decode slots (zero host sync)."""
    pid_n = tl.program_id(0)
    slot = tl.program_id(1)
    tok = slot // K_TOP
    e = tl.load(topi_ptr + slot).to(tl.int64)

    rn = pid_n * BLOCK_N + tl.arange(0, BLOCK_N)
    n_mask = rn < I
    nblk: tl.constexpr = K // 32
    row_blk_stride = nblk * 16
    exp_blk_base = e * (2 * I) * row_blk_stride
    exp_sc_base = e * (2 * I) * nblk
    exp_b_base = e * (2 * I)

    g_acc = tl.zeros([BLOCK_N], dtype=tl.float32)
    u_acc = tl.zeros([BLOCK_N], dtype=tl.float32)
    rb = tl.arange(0, 16)
    x_base = x_ptr + tok.to(tl.int64) * K

    for b in range(0, nblk):
        x_lo = tl.load(x_base + b * 32 + rb * 2).to(tl.float32)
        x_hi = tl.load(x_base + b * 32 + rb * 2 + 1).to(tl.float32)

        g_off = exp_blk_base + (2 * rn[:, None]).to(tl.int64) * row_blk_stride + b * 16 + rb[None, :]
        gb = tl.load(blk_ptr + g_off, mask=n_mask[:, None], other=0).to(tl.int32)
        gsc = _decode_ue8m0(tl.load(sc_ptr + exp_sc_base + (2 * rn).to(tl.int64) * nblk + b, mask=n_mask, other=127))
        g_dot = tl.sum(_decode_e2m1(gb & 15) * x_lo[None, :] + _decode_e2m1(gb >> 4) * x_hi[None, :], axis=1)
        g_acc += g_dot * gsc

        u_off = exp_blk_base + (2 * rn[:, None] + 1).to(tl.int64) * row_blk_stride + b * 16 + rb[None, :]
        ub = tl.load(blk_ptr + u_off, mask=n_mask[:, None], other=0).to(tl.int32)
        usc = _decode_ue8m0(tl.load(sc_ptr + exp_sc_base + (2 * rn + 1).to(tl.int64) * nblk + b, mask=n_mask, other=127))
        u_dot = tl.sum(_decode_e2m1(ub & 15) * x_lo[None, :] + _decode_e2m1(ub >> 4) * x_hi[None, :], axis=1)
        u_acc += u_dot * usc

    bg = tl.load(bias_ptr + exp_b_base + 2 * rn, mask=n_mask, other=0.0).to(tl.float32)
    bu = tl.load(bias_ptr + exp_b_base + 2 * rn + 1, mask=n_mask, other=0.0).to(tl.float32)
    gv = tl.minimum(g_acc + bg, LIMIT)
    uv = tl.minimum(tl.maximum(u_acc + bu, -LIMIT), LIMIT)
    act = (uv + 1.0) * (gv * tl.sigmoid(ALPHA * gv))
    tl.store(act_ptr + slot.to(tl.int64) * I + rn, act.to(tl.bfloat16), mask=n_mask)


@triton.jit
def _triton_mxfp4_moe_down_decode(
    act_ptr, blk_ptr, sc_ptr, bias_ptr, topi_ptr, topw_ptr, out_ptr,
    N: tl.constexpr, K: tl.constexpr, BLOCK_N: tl.constexpr,
):
    """Fused MXFP4 Down-Proj + Bias + Routing Weight for decode slots."""
    pid_n = tl.program_id(0)
    slot = tl.program_id(1)
    e = tl.load(topi_ptr + slot).to(tl.int64)
    w_r = tl.load(topw_ptr + slot).to(tl.float32)

    rn = pid_n * BLOCK_N + tl.arange(0, BLOCK_N)
    n_mask = rn < N
    nblk: tl.constexpr = K // 32
    row_blk_stride = nblk * 16
    exp_blk_base = e * N * row_blk_stride
    exp_sc_base = e * N * nblk
    exp_b_base = e * N

    acc = tl.zeros([BLOCK_N], dtype=tl.float32)
    rb = tl.arange(0, 16)
    a_base = act_ptr + slot.to(tl.int64) * K

    for b in range(0, nblk):
        a_lo = tl.load(a_base + b * 32 + rb * 2).to(tl.float32)
        a_hi = tl.load(a_base + b * 32 + rb * 2 + 1).to(tl.float32)
        d_off = exp_blk_base + rn[:, None].to(tl.int64) * row_blk_stride + b * 16 + rb[None, :]
        db = tl.load(blk_ptr + d_off, mask=n_mask[:, None], other=0).to(tl.int32)
        dsc = _decode_ue8m0(tl.load(sc_ptr + exp_sc_base + rn.to(tl.int64) * nblk + b, mask=n_mask, other=127))
        dot = tl.sum(_decode_e2m1(db & 15) * a_lo[None, :] + _decode_e2m1(db >> 4) * a_hi[None, :], axis=1)
        acc += dot * dsc

    bv = tl.load(bias_ptr + exp_b_base + rn, mask=n_mask, other=0.0).to(tl.float32)
    tl.store(out_ptr + slot.to(tl.int64) * N + rn, (acc + bv) * w_r, mask=n_mask)


@triton.jit
def _triton_mxfp4_moe_gate_up_grouped(
    x_ptr, blk_ptr, sc_ptr, bias_ptr, order_ptr, offsets_ptr, counts_ptr, act_ptr,
    I: tl.constexpr, K: tl.constexpr, K_TOP: tl.constexpr,
    ALPHA: tl.constexpr, LIMIT: tl.constexpr,
    BLOCK_M: tl.constexpr, BLOCK_N: tl.constexpr,
):
    """Grouped Tensor-Core (tl.dot) MXFP4 Gate+Up+SwiGLU for prefill MoE (zero host sync)."""
    pid_n = tl.program_id(0)
    e = tl.program_id(1).to(tl.int64)
    tile_m = tl.program_id(2)

    cnt = tl.load(counts_ptr + e)
    m_start = tile_m * BLOCK_M
    if m_start >= cnt:
        return

    off0 = tl.load(offsets_ptr + e)
    rm = tl.arange(0, BLOCK_M)
    m_mask = (m_start + rm) < cnt
    slots = tl.load(order_ptr + off0 + m_start + rm, mask=m_mask, other=0).to(tl.int64)
    toks = slots // K_TOP

    rn = pid_n * BLOCK_N + tl.arange(0, BLOCK_N)
    n_mask = rn < I
    nblk: tl.constexpr = K // 32
    row_blk_stride = nblk * 16
    exp_blk_base = e * (2 * I) * row_blk_stride
    exp_sc_base = e * (2 * I) * nblk
    exp_b_base = e * (2 * I)

    g_acc = tl.zeros([BLOCK_M, BLOCK_N], dtype=tl.float32)
    u_acc = tl.zeros([BLOCK_M, BLOCK_N], dtype=tl.float32)
    rb = tl.arange(0, 16)

    for b in range(0, nblk):
        x_lo = tl.load(x_ptr + toks[:, None] * K + b * 32 + rb[None, :] * 2, mask=m_mask[:, None], other=0.0)
        x_hi = tl.load(x_ptr + toks[:, None] * K + b * 32 + rb[None, :] * 2 + 1, mask=m_mask[:, None], other=0.0)

        g_off = exp_blk_base + (2 * rn[:, None]).to(tl.int64) * row_blk_stride + b * 16 + rb[None, :]
        gb = tl.load(blk_ptr + g_off, mask=n_mask[:, None], other=0).to(tl.int32)
        gsc = _decode_ue8m0(tl.load(sc_ptr + exp_sc_base + (2 * rn).to(tl.int64) * nblk + b, mask=n_mask, other=127))
        gw_lo = (_decode_e2m1(gb & 15) * gsc[:, None]).to(tl.bfloat16)
        gw_hi = (_decode_e2m1(gb >> 4) * gsc[:, None]).to(tl.bfloat16)
        g_acc = tl.dot(x_lo, tl.trans(gw_lo), g_acc)
        g_acc = tl.dot(x_hi, tl.trans(gw_hi), g_acc)

        u_off = exp_blk_base + (2 * rn[:, None] + 1).to(tl.int64) * row_blk_stride + b * 16 + rb[None, :]
        ub = tl.load(blk_ptr + u_off, mask=n_mask[:, None], other=0).to(tl.int32)
        usc = _decode_ue8m0(tl.load(sc_ptr + exp_sc_base + (2 * rn + 1).to(tl.int64) * nblk + b, mask=n_mask, other=127))
        uw_lo = (_decode_e2m1(ub & 15) * usc[:, None]).to(tl.bfloat16)
        uw_hi = (_decode_e2m1(ub >> 4) * usc[:, None]).to(tl.bfloat16)
        u_acc = tl.dot(x_lo, tl.trans(uw_lo), u_acc)
        u_acc = tl.dot(x_hi, tl.trans(uw_hi), u_acc)

    bg = tl.load(bias_ptr + exp_b_base + 2 * rn, mask=n_mask, other=0.0).to(tl.float32)
    bu = tl.load(bias_ptr + exp_b_base + 2 * rn + 1, mask=n_mask, other=0.0).to(tl.float32)
    gv = tl.minimum(g_acc + bg[None, :], LIMIT)
    uv = tl.minimum(tl.maximum(u_acc + bu[None, :], -LIMIT), LIMIT)
    act = (uv + 1.0) * (gv * tl.sigmoid(ALPHA * gv))
    tl.store(act_ptr + slots[:, None] * I + rn[None, :], act.to(tl.bfloat16), mask=m_mask[:, None] & n_mask[None, :])


@triton.jit
def _triton_mxfp4_moe_down_grouped(
    act_ptr, blk_ptr, sc_ptr, bias_ptr, order_ptr, offsets_ptr, counts_ptr, topw_ptr, out_ptr,
    N: tl.constexpr, K: tl.constexpr, BLOCK_M: tl.constexpr, BLOCK_N: tl.constexpr,
):
    """Grouped Tensor-Core (tl.dot) MXFP4 Down-Proj + Bias + Weight for prefill MoE."""
    pid_n = tl.program_id(0)
    e = tl.program_id(1).to(tl.int64)
    tile_m = tl.program_id(2)

    cnt = tl.load(counts_ptr + e)
    m_start = tile_m * BLOCK_M
    if m_start >= cnt:
        return

    off0 = tl.load(offsets_ptr + e)
    rm = tl.arange(0, BLOCK_M)
    m_mask = (m_start + rm) < cnt
    slots = tl.load(order_ptr + off0 + m_start + rm, mask=m_mask, other=0).to(tl.int64)
    w_r = tl.load(topw_ptr + slots, mask=m_mask, other=0.0).to(tl.float32)

    rn = pid_n * BLOCK_N + tl.arange(0, BLOCK_N)
    n_mask = rn < N
    nblk: tl.constexpr = K // 32
    row_blk_stride = nblk * 16
    exp_blk_base = e * N * row_blk_stride
    exp_sc_base = e * N * nblk
    exp_b_base = e * N

    acc = tl.zeros([BLOCK_M, BLOCK_N], dtype=tl.float32)
    rb = tl.arange(0, 16)

    for b in range(0, nblk):
        a_lo = tl.load(act_ptr + slots[:, None] * K + b * 32 + rb[None, :] * 2, mask=m_mask[:, None], other=0.0)
        a_hi = tl.load(act_ptr + slots[:, None] * K + b * 32 + rb[None, :] * 2 + 1, mask=m_mask[:, None], other=0.0)
        d_off = exp_blk_base + rn[:, None].to(tl.int64) * row_blk_stride + b * 16 + rb[None, :]
        db = tl.load(blk_ptr + d_off, mask=n_mask[:, None], other=0).to(tl.int32)
        dsc = _decode_ue8m0(tl.load(sc_ptr + exp_sc_base + rn.to(tl.int64) * nblk + b, mask=n_mask, other=127))
        dw_lo = (_decode_e2m1(db & 15) * dsc[:, None]).to(tl.bfloat16)
        dw_hi = (_decode_e2m1(db >> 4) * dsc[:, None]).to(tl.bfloat16)
        acc = tl.dot(a_lo, tl.trans(dw_lo), acc)
        acc = tl.dot(a_hi, tl.trans(dw_hi), acc)

    bv = tl.load(bias_ptr + exp_b_base + rn, mask=n_mask, other=0.0).to(tl.float32)
    out = (acc + bv[None, :]) * w_r[:, None]
    tl.store(out_ptr + slots[:, None] * N + rn[None, :], out, mask=m_mask[:, None] & n_mask[None, :])


# ---------------------------------------------------------------------------
# Zero-Copy Mmap Safetensors Loader & YaRN RoPE
# ---------------------------------------------------------------------------

class MmapSafetensorsReader:
    """Zero-copy mmap reader for sharded HuggingFace safetensors checkpoints."""

    def __init__(self, ckpt_dir):
        """Indexes shard headers and opens read-only mmap views."""
        self.ckpt_dir = ckpt_dir
        idx_path = os.path.join(ckpt_dir, "model.safetensors.index.json")
        with open(idx_path, encoding="utf-8") as fp:
            self.weight_map = json.load(fp)["weight_map"]
        self.shards = {}

    def _open_shard(self, shard):
        """Lazily mmaps a shard and parses its JSON tensor header."""
        if shard not in self.shards:
            path = os.path.join(self.ckpt_dir, shard)
            f = open(path, "rb")
            mm = mmap.mmap(f.fileno(), 0, access=mmap.ACCESS_READ)
            hlen = struct.unpack("<Q", mm[:8])[0]
            hdr = json.loads(mm[8 : 8 + hlen])
            self.shards[shard] = (f, mm, 8 + hlen, hdr)
        return self.shards[shard]

    def load(self, name, device="cuda"):
        """Loads a tensor from mmap directly to device without extra host copies."""
        _, mm, data_off, hdr = self._open_shard(self.weight_map[name])
        meta = hdr[name]
        s, e = meta["data_offsets"]
        shape = meta["shape"]
        dt_map = {"BF16": torch.bfloat16, "U8": torch.uint8, "F32": torch.float32}
        arr = torch.frombuffer(mm, dtype=dt_map[meta["dtype"]], count=(e - s) // dt_map[meta["dtype"]].itemsize, offset=data_off + s)
        return arr.reshape(shape).to(device=device, non_blocking=True)

    def close(self):
        """Closes all open shard mmaps and file descriptors."""
        for f, mm, _, _ in self.shards.values():
            mm.close()
            f.close()
        self.shards.clear()


def build_yarn_rope(max_pos, head_dim, theta, factor, beta_fast, beta_slow, orig_ctx, device):
    """Builds exact YaRN RoPE cos/sin tables with concentration scaling."""
    half = head_dim // 2
    conc = 0.1 * math.log(factor) + 1.0 if factor > 1.0 else 1.0
    denom = 2.0 * math.log(theta)
    low = (head_dim * math.log(orig_ctx / (beta_fast * 2.0 * math.pi))) / denom
    high = (head_dim * math.log(orig_ctx / (beta_slow * 2.0 * math.pi))) / denom
    span = max(high - low, 0.001)
    inv_freq = []
    for i in range(half):
        base = 1.0 / (theta ** (2.0 * i / head_dim))
        if factor > 1.0:
            ramp = min(max((i - low) / span, 0.0), 1.0)
            extrap = 1.0 - ramp
            inv_freq.append((base / factor) * (1.0 - extrap) + base * extrap)
        else:
            inv_freq.append(base)
    inv_t = torch.tensor(inv_freq, dtype=torch.float64, device=device)
    pos_t = torch.arange(max_pos, dtype=torch.float64, device=device)[:, None]
    ang = pos_t * inv_t[None, :]
    cos = (torch.cos(ang) * conc).to(torch.float32).contiguous()
    sin = (torch.sin(ang) * conc).to(torch.float32).contiguous()
    return cos, sin


# ---------------------------------------------------------------------------
# Full 36-Layer GPT-OSS-120B MXFP4 PyTorch + Triton Engine
# ---------------------------------------------------------------------------

class GptOss120BPT:
    """Full 36-layer GPT-OSS-120B MXFP4 serving model in PyTorch 2.6 + Triton 3.2."""

    def __init__(self, ckpt_dir):
        """Loads all 36 layers via mmap with fused QKV BF16 and native packed MXFP4."""
        t0 = time.perf_counter()
        with open(os.path.join(ckpt_dir, "config.json"), encoding="utf-8") as fp:
            self.cfg = json.load(fp)
        rd = MmapSafetensorsReader(ckpt_dir)
        self.embed = rd.load("model.embed_tokens.weight")
        self.norm = rd.load("model.norm.weight")
        self.lm_head = rd.load("lm_head.weight")
        self.layers = []
        for li in range(self.cfg["num_hidden_layers"]):
            p = f"model.layers.{li}."
            qkv_w = torch.cat([
                rd.load(p + "self_attn.q_proj.weight"),
                rd.load(p + "self_attn.k_proj.weight"),
                rd.load(p + "self_attn.v_proj.weight"),
            ], dim=0).contiguous()
            qkv_b = torch.cat([
                rd.load(p + "self_attn.q_proj.bias"),
                rd.load(p + "self_attn.k_proj.bias"),
                rd.load(p + "self_attn.v_proj.bias"),
            ], dim=0).contiguous()
            win = self.cfg["sliding_window"] if self.cfg["layer_types"][li] == "sliding_attention" else 0
            self.layers.append({
                "window": win,
                "in_norm": rd.load(p + "input_layernorm.weight"),
                "qkv_w": qkv_w,
                "qkv_b": qkv_b,
                "o_w": rd.load(p + "self_attn.o_proj.weight"),
                "o_b": rd.load(p + "self_attn.o_proj.bias"),
                "sinks": rd.load(p + "self_attn.sinks"),
                "post_norm": rd.load(p + "post_attention_layernorm.weight"),
                "r_w": rd.load(p + "mlp.router.weight"),
                "r_b": rd.load(p + "mlp.router.bias"),
                "gu_blk": rd.load(p + "mlp.experts.gate_up_proj_blocks").contiguous(),
                "gu_sc": rd.load(p + "mlp.experts.gate_up_proj_scales").contiguous(),
                "gu_b": rd.load(p + "mlp.experts.gate_up_proj_bias").contiguous(),
                "dn_blk": rd.load(p + "mlp.experts.down_proj_blocks").contiguous(),
                "dn_sc": rd.load(p + "mlp.experts.down_proj_scales").contiguous(),
                "dn_b": rd.load(p + "mlp.experts.down_proj_bias").contiguous(),
            })
        rd.close()
        rs = self.cfg["rope_scaling"]
        self.cos, self.sin = build_yarn_rope(
            2048, self.cfg["head_dim"], self.cfg["rope_theta"],
            rs["factor"], rs["beta_fast"], rs["beta_slow"],
            rs["original_max_position_embeddings"], "cuda",
        )
        torch.cuda.synchronize()
        self.load_ms = round((time.perf_counter() - t0) * 1000.0, 4)
        self.resident_gib = round((torch.cuda.mem_get_info()[1] - torch.cuda.mem_get_info()[0]) / (1024**3), 4)

    @torch.no_grad()
    def forward_prefill(self, ids, k_caches, v_caches, slide_cap, max_ctx):
        """Runs full 36-layer prefill with Triton FA2+sinks and grouped Tensor-Core MXFP4 MoE."""
        B, T = ids.shape
        D = self.cfg["hidden_size"]
        Hq = self.cfg["num_attention_heads"]
        Hkv = self.cfg["num_key_value_heads"]
        hd = self.cfg["head_dim"]
        eps = self.cfg["rms_norm_eps"]
        lim = self.cfg["swiglu_limit"]
        E = self.cfg["num_local_experts"]
        kt = self.cfg["num_experts_per_tok"]
        M = B * T
        mk = M * kt

        h = F.embedding(ids, self.embed).view(M, D).contiguous()
        xn_buf = torch.empty((M, D), dtype=torch.bfloat16, device="cuda")
        q_buf = torch.empty((B, T, Hq, hd), dtype=torch.bfloat16, device="cuda")
        ao_buf = torch.empty((B, T, Hq, hd), dtype=torch.bfloat16, device="cuda")
        act_buf = torch.empty((mk, D), dtype=torch.bfloat16, device="cuda")
        out_slots = torch.empty((mk, D), dtype=torch.float32, device="cuda")
        dummy_pos = torch.zeros((1,), dtype=torch.int32, device="cuda")
        block_d = triton.next_power_of_2(D)

        for li, ly in enumerate(self.layers):
            win = ly["window"]
            cap = slide_cap if win > 0 else max_ctx
            _triton_add_rmsnorm[(M,)](
                h, h, ly["in_norm"], xn_buf, D=D, EPS=eps, HAS_DELTA=False, BLOCK_D=block_d, num_warps=8,
            )
            qkv = F.linear(xn_buf, ly["qkv_w"], ly["qkv_b"])
            _triton_qkv_rope_kv[(M, Hq + Hkv)](
                qkv, self.cos, self.sin, dummy_pos, q_buf, k_caches[li], v_caches[li],
                B, T, 0, self.cos.shape[0], cap, Hq=Hq, Hkv=Hkv, D=hd, HALF=hd // 2, USE_POS_PTR=False,
            )
            _triton_sink_attn_prefill[(triton.cdiv(T, 32), B * Hq)](
                q_buf, k_caches[li], v_caches[li], ly["sinks"], ao_buf,
                T, 0, cap, Hq=Hq, Hkv=Hkv, D=hd, WINDOW=win, BLOCK_M=32, BLOCK_N=32,
            )
            oproj = F.linear(ao_buf.view(M, Hq * hd), ly["o_w"], ly["o_b"])
            _triton_add_rmsnorm[(M,)](
                h, oproj, ly["post_norm"], xn_buf, D=D, EPS=eps, HAS_DELTA=True, BLOCK_D=block_d, num_warps=8,
            )
            rlog = F.linear(xn_buf, ly["r_w"], ly["r_b"])
            topv, topi = torch.topk(rlog, kt, dim=-1)
            topw = F.softmax(topv.float(), dim=-1)
            if M >= 64:
                flat_e = topi.view(-1)
                order = torch.argsort(flat_e, stable=True).to(torch.int32)
                counts = torch.bincount(flat_e, minlength=E).to(torch.int32)
                offsets = torch.cumsum(counts, dim=0, dtype=torch.int32) - counts
                max_tiles = triton.cdiv(M, 16)
                _triton_mxfp4_moe_gate_up_grouped[(triton.cdiv(D, 128), E, max_tiles)](
                    xn_buf, ly["gu_blk"], ly["gu_sc"], ly["gu_b"], order, offsets, counts, act_buf,
                    I=D, K=D, K_TOP=kt, ALPHA=1.702, LIMIT=lim, BLOCK_M=16, BLOCK_N=128, num_warps=8,
                )
                _triton_mxfp4_moe_down_grouped[(triton.cdiv(D, 128), E, max_tiles)](
                    act_buf, ly["dn_blk"], ly["dn_sc"], ly["dn_b"], order, offsets, counts, topw.view(-1), out_slots,
                    N=D, K=D, BLOCK_M=16, BLOCK_N=128, num_warps=8,
                )
            else:
                _triton_mxfp4_moe_gate_up_decode[(triton.cdiv(D, 32), mk)](
                    xn_buf, ly["gu_blk"], ly["gu_sc"], ly["gu_b"], topi.view(-1), act_buf,
                    I=D, K=D, K_TOP=kt, ALPHA=1.702, LIMIT=lim, BLOCK_N=32,
                )
                _triton_mxfp4_moe_down_decode[(triton.cdiv(D, 32), mk)](
                    act_buf, ly["dn_blk"], ly["dn_sc"], ly["dn_b"], topi.view(-1), topw.view(-1), out_slots,
                    N=D, K=D, BLOCK_N=32,
                )
            _triton_moe_combine_add[(M,)](
                h, out_slots, D=D, K_TOP=kt, BLOCK_D=block_d, num_warps=8,
            )

        h_last = h.view(B, T, D)[:, -1, :].contiguous()
        xn_last = torch.empty((B, D), dtype=torch.bfloat16, device="cuda")
        _triton_add_rmsnorm[(B,)](
            h_last, h_last, self.norm, xn_last, D=D, EPS=eps, HAS_DELTA=False, BLOCK_D=block_d, num_warps=8,
        )
        logits = F.linear(xn_last, self.lm_head)
        return logits

    @torch.no_grad()
    def make_decode_graph(self, B, ctx, steps):
        """Allocates KV + scratch and captures a full 36-layer CUDA Graph decode step."""
        D = self.cfg["hidden_size"]
        Hq = self.cfg["num_attention_heads"]
        Hkv = self.cfg["num_key_value_heads"]
        hd = self.cfg["head_dim"]
        eps = self.cfg["rms_norm_eps"]
        lim = self.cfg["swiglu_limit"]
        E = self.cfg["num_local_experts"]
        kt = self.cfg["num_experts_per_tok"]
        max_ctx = ctx + steps + 32
        slide_cap = min(512, max_ctx)
        nsplits = 32 if B == 1 else 4
        mk = B * kt
        block_d = triton.next_power_of_2(D)
        use_grouped = B >= 8
        max_tiles = triton.cdiv(B, 16)

        k_caches = []
        v_caches = []
        for ly in self.layers:
            cap = slide_cap if ly["window"] > 0 else max_ctx
            k_caches.append(torch.zeros((B, cap, Hkv, hd), dtype=torch.bfloat16, device="cuda"))
            v_caches.append(torch.zeros((B, cap, Hkv, hd), dtype=torch.bfloat16, device="cuda"))

        tok = torch.arange(500, 500 + B * 137, 137, dtype=torch.long, device="cuda")
        pos = torch.full((B,), ctx - 1, dtype=torch.int32, device="cuda")
        seq_lens = torch.full((B,), ctx, dtype=torch.int32, device="cuda")
        xn_buf = torch.empty((B, D), dtype=torch.bfloat16, device="cuda")
        q_buf = torch.empty((B, 1, Hq, hd), dtype=torch.bfloat16, device="cuda")
        ao_buf = torch.empty((B, 1, Hq, hd), dtype=torch.bfloat16, device="cuda")
        so_buf = torch.empty((B, Hq, nsplits, hd), dtype=torch.float32, device="cuda")
        sml_buf = torch.empty((B, Hq, nsplits, 2), dtype=torch.float32, device="cuda")
        act_buf = torch.empty((mk, D), dtype=torch.bfloat16, device="cuda")
        out_slots = torch.empty((mk, D), dtype=torch.float32, device="cuda")
        logits_buf = torch.empty((B, self.cfg["vocab_size"]), dtype=torch.bfloat16, device="cuda")
        slot_arange_long = torch.arange(mk, dtype=torch.long, device="cuda")
        slot_arange_i32 = torch.arange(mk, dtype=torch.int32, device="cuda")
        order_buf = torch.empty((mk,), dtype=torch.int32, device="cuda")

        def run_step():
            pos.add_(1)
            seq_lens.copy_(pos + 1)
            h = F.embedding(tok, self.embed)
            for li, ly in enumerate(self.layers):
                win = ly["window"]
                cap = slide_cap if win > 0 else max_ctx
                _triton_add_rmsnorm[(B,)](
                    h, h, ly["in_norm"], xn_buf, D=D, EPS=eps, HAS_DELTA=False, BLOCK_D=block_d, num_warps=8,
                )
                qkv = F.linear(xn_buf, ly["qkv_w"], ly["qkv_b"])
                _triton_qkv_rope_kv[(B, Hq + Hkv)](
                    qkv, self.cos, self.sin, pos, q_buf, k_caches[li], v_caches[li],
                    B, 1, 0, self.cos.shape[0], cap, Hq=Hq, Hkv=Hkv, D=hd, HALF=hd // 2, USE_POS_PTR=True,
                )
                sp = 1 if win > 0 else nsplits
                _triton_sink_attn_decode[(sp, Hkv, B)](
                    q_buf, k_caches[li], v_caches[li], ly["sinks"], seq_lens, ao_buf, so_buf, sml_buf,
                    cap, Hq=Hq, Hkv=Hkv, D=hd, WINDOW=win, NSPLITS=sp, BLOCK_N=32, GQA=Hq // Hkv,
                )
                if sp > 1:
                    _triton_sink_attn_reduce[(Hq, B)](
                        so_buf, sml_buf, ly["sinks"], ao_buf, Hq=Hq, D=hd, NSPLITS=sp,
                    )
                oproj = F.linear(ao_buf.view(B, Hq * hd), ly["o_w"], ly["o_b"])
                _triton_add_rmsnorm[(B,)](
                    h, oproj, ly["post_norm"], xn_buf, D=D, EPS=eps, HAS_DELTA=True, BLOCK_D=block_d, num_warps=8,
                )
                rlog = F.linear(xn_buf, ly["r_w"], ly["r_b"])
                topv, topi = torch.topk(rlog, kt, dim=-1)
                topw = F.softmax(topv.float(), dim=-1)
                if use_grouped:
                    flat_e = topi.view(-1)
                    oh = F.one_hot(flat_e, num_classes=E).to(torch.int32)
                    counts = oh.sum(dim=0, dtype=torch.int32)
                    offsets = torch.cumsum(counts, dim=0, dtype=torch.int32) - counts
                    rank = torch.cumsum(oh, dim=0, dtype=torch.int32) - 1
                    dst = (offsets[flat_e] + rank[slot_arange_long, flat_e]).to(torch.long)
                    order_buf.scatter_(0, dst, slot_arange_i32)
                    _triton_mxfp4_moe_gate_up_grouped[(triton.cdiv(D, 128), E, max_tiles)](
                        xn_buf, ly["gu_blk"], ly["gu_sc"], ly["gu_b"], order_buf, offsets, counts, act_buf,
                        I=D, K=D, K_TOP=kt, ALPHA=1.702, LIMIT=lim, BLOCK_M=16, BLOCK_N=128, num_warps=8,
                    )
                    _triton_mxfp4_moe_down_grouped[(triton.cdiv(D, 128), E, max_tiles)](
                        act_buf, ly["dn_blk"], ly["dn_sc"], ly["dn_b"], order_buf, offsets, counts, topw.view(-1), out_slots,
                        N=D, K=D, BLOCK_M=16, BLOCK_N=128, num_warps=8,
                    )
                else:
                    _triton_mxfp4_moe_gate_up_decode[(triton.cdiv(D, 32), mk)](
                        xn_buf, ly["gu_blk"], ly["gu_sc"], ly["gu_b"], topi.view(-1), act_buf,
                        I=D, K=D, K_TOP=kt, ALPHA=1.702, LIMIT=lim, BLOCK_N=32,
                    )
                    _triton_mxfp4_moe_down_decode[(triton.cdiv(D, 32), mk)](
                        act_buf, ly["dn_blk"], ly["dn_sc"], ly["dn_b"], topi.view(-1), topw.view(-1), out_slots,
                        N=D, K=D, BLOCK_N=32,
                    )
                _triton_moe_combine_add[(B,)](
                    h, out_slots, D=D, K_TOP=kt, BLOCK_D=block_d, num_warps=8,
                )
            _triton_add_rmsnorm[(B,)](
                h, h, self.norm, xn_buf, D=D, EPS=eps, HAS_DELTA=False, BLOCK_D=block_d, num_warps=8,
            )
            torch.matmul(xn_buf, self.lm_head.t(), out=logits_buf)
            tok.copy_(torch.argmax(logits_buf, dim=-1))

        # Warmup outside graph to trigger Triton JIT + cuBLAS handle setup
        for _ in range(3):
            pos.fill_(ctx - 1)
            seq_lens.fill_(ctx)
            run_step()
        torch.cuda.synchronize()

        g = torch.cuda.CUDAGraph()
        pos.fill_(ctx - 1)
        seq_lens.fill_(ctx)
        with torch.cuda.graph(g):
            run_step()
        torch.cuda.synchronize()
        keep = (k_caches, v_caches, xn_buf, q_buf, ao_buf, so_buf, sml_buf, act_buf, out_slots,
                slot_arange_long, slot_arange_i32, order_buf)
        return g, pos, seq_lens, tok, logits_buf, keep


def run_pt_bench(ckpt_dir, out_json):
    """Runs PyTorch 2.6 + Triton 3.2 real GPT-OSS-120B parity and 4 benchmark cells."""
    torch.backends.cuda.matmul.allow_tf32 = False
    torch.backends.cudnn.allow_tf32 = False
    model = GptOss120BPT(ckpt_dir)
    print(f"Loaded PT GPT-OSS-120B MXFP4 (36 layers, {model.resident_gib:.2f} GiB in {model.load_ms:.1f} ms)")

    # 1. Real-weight 201k-vocab parity + greedy generation
    Hkv = model.cfg["num_key_value_heads"]
    hd = model.cfg["head_dim"]
    kc = [torch.zeros((1, 256, Hkv, hd), dtype=torch.bfloat16, device="cuda") for _ in model.layers]
    vc = [torch.zeros((1, 256, Hkv, hd), dtype=torch.bfloat16, device="cuda") for _ in model.layers]
    ids_t = torch.tensor([PROMPT_IDS], dtype=torch.long, device="cuda")
    lg = model.forward_prefill(ids_t, kc, vc, 256, 256).float().squeeze(0)
    tok0 = int(torch.argmax(lg).item())
    lg_cpu = lg.cpu().tolist()
    head256 = [float(x) for x in lg_cpu[:256]]
    stride1024 = [float(lg_cpu[i]) for i in range(0, len(lg_cpu), 1024)]
    l2 = round(math.sqrt(sum(x * x for x in lg_cpu)), 4)

    # Greedy decode 23 more tokens using decode graph at B=1
    del kc, vc
    torch.cuda.empty_cache()
    g1, pos1, sl1, tok1, lg1, keep1 = model.make_decode_graph(1, 256, 32)
    kc1, vc1 = keep1[0], keep1[1]
    for t_i in range(len(kc1)):
        kc1[t_i].zero_()
        vc1[t_i].zero_()
    lg_p = model.forward_prefill(ids_t, kc1, vc1, min(512, 320), 320)
    cur = int(torch.argmax(lg_p).item())
    gen_ids = [cur]
    pos1.fill_(len(PROMPT_IDS) - 1)
    sl1.fill_(len(PROMPT_IDS))
    tok1.fill_(cur)
    for _ in range(63):
        if cur in STOP_IDS:
            break
        g1.replay()
        torch.cuda.synchronize()
        cur = int(tok1.item())
        gen_ids.append(cur)
    del g1, pos1, sl1, tok1, lg1, kc1, vc1, keep1
    gc.collect()
    torch.cuda.synchronize()
    torch.cuda.empty_cache()

    parity = {
        "prompt_ids": PROMPT_IDS,
        "greedy_token": tok0,
        "vocab_size": len(lg_cpu),
        "logits_l2": l2,
        "logits_head256": head256,
        "logits_stride1024": stride1024,
        "generated_token_ids": gen_ids,
    }

    # 2. Decode cells (B=1, B=8, B=32 at ctx=1024, 3 real trials each)
    results = {}
    for cell_name, B, ctx, steps in [
        ("gptoss_120b_decode_b1_ctx1024", 1, 1024, 20),
        ("gptoss_120b_decode_b8_ctx1024", 8, 1024, 12),
        ("gptoss_120b_decode_b32_ctx1024", 32, 1024, 8),
    ]:
        g, pos, sl, tok, lg_b, kvs = model.make_decode_graph(B, ctx, steps)
        seeds = torch.arange(500, 500 + B * 137, 137, dtype=torch.long, device="cuda")
        reps = []
        for _ in range(3):
            pos.fill_(ctx - 1)
            sl.fill_(ctx)
            tok.copy_(seeds)
            torch.cuda.synchronize()
            t0 = time.perf_counter()
            for _ in range(steps):
                g.replay()
            torch.cuda.synchronize()
            reps.append(round((time.perf_counter() - t0) * 1000.0 / steps, 4))
        med = sorted(reps)[1]
        tps = round((B * 1000.0) / med, 4)
        peak = round((torch.cuda.mem_get_info()[1] - torch.cuda.mem_get_info()[0]) / (1024**3), 4)
        results[cell_name] = {
            "ms_per_step": med,
            "reps_ms": reps,
            "tok_per_s": tps,
            "peak_vram_gib": peak,
        }
        print(f"  PT {cell_name}: {med:.3f} ms ({tps:.1f} tok/s, peak={peak:.2f} GiB)")
        del g, pos, sl, tok, lg_b, kvs
        gc.collect()
        torch.cuda.synchronize()
        torch.cuda.empty_cache()

    # 3. Prefill S=512 (3 real trials x 2 reps)
    seq512 = torch.tensor([[500 + (i * 131) % 30000 for i in range(512)]], dtype=torch.long, device="cuda")
    kc_p = [torch.zeros((1, 576, Hkv, hd), dtype=torch.bfloat16, device="cuda") for _ in model.layers]
    vc_p = [torch.zeros((1, 576, Hkv, hd), dtype=torch.bfloat16, device="cuda") for _ in model.layers]
    _ = model.forward_prefill(seq512, kc_p, vc_p, 512, 576)
    torch.cuda.synchronize()
    pf_reps = []
    for _ in range(3):
        torch.cuda.synchronize()
        t0 = time.perf_counter()
        for _ in range(2):
            _ = model.forward_prefill(seq512, kc_p, vc_p, 512, 576)
        torch.cuda.synchronize()
        pf_reps.append(round((time.perf_counter() - t0) * 1000.0 / 2.0, 4))
    pf_med = sorted(pf_reps)[1]
    pf_tps = round((512.0 * 1000.0) / pf_med, 4)
    pf_peak = round((torch.cuda.mem_get_info()[1] - torch.cuda.mem_get_info()[0]) / (1024**3), 4)
    results["gptoss_120b_prefill_s512"] = {
        "ms_per_step": pf_med,
        "reps_ms": pf_reps,
        "tok_per_s": pf_tps,
        "peak_vram_gib": pf_peak,
    }
    print(f"  PT gptoss_120b_prefill_s512: {pf_med:.3f} ms ({pf_tps:.1f} tok/s, peak={pf_peak:.2f} GiB)")

    out = {
        "torch_version": torch.__version__,
        "triton_version": triton.__version__,
        "load_ms": model.load_ms,
        "resident_vram_gib": model.resident_gib,
        "parity": parity,
        "results": results,
    }
    with open(out_json, "w", encoding="utf-8") as fp:
        json.dump(out, fp, indent=2)
    print(f"WROTE PT JSON -> {out_json}")


def _decode_harmony(ckpt_dir, token_ids):
    """Decodes Harmony BPE token IDs using tokenizer.json with zero external deps."""
    with open(os.path.join(ckpt_dir, "tokenizer.json"), encoding="utf-8") as fp:
        t = json.load(fp)
    inv = {v: k for k, v in t["model"]["vocab"].items()}
    inv_spec = {a["id"]: a["content"] for a in t.get("added_tokens", [])}
    bs = list(range(33, 127)) + list(range(161, 173)) + list(range(174, 256))
    cs = bs[:]
    n = 0
    for b in range(256):
        if b not in bs:
            bs.append(b)
            cs.append(256 + n)
            n += 1
    u2b = {chr(c): b for b, c in zip(bs, cs)}
    chunks = []
    buf = bytearray()
    for tid in token_ids:
        tid = int(tid)
        if tid in inv_spec:
            if buf:
                chunks.append(buf.decode("utf-8", errors="replace"))
                buf.clear()
            chunks.append(inv_spec[tid])
        elif tid in inv:
            for ch in inv[tid]:
                buf.append(u2b[ch])
    if buf:
        chunks.append(buf.decode("utf-8", errors="replace"))
    return "".join(chunks)


def _cosine(a, b):
    """Computes float64 cosine similarity between two equal-length lists."""
    dot = sum(float(x) * float(y) for x, y in zip(a, b))
    na = math.sqrt(sum(float(x) * float(x) for x in a))
    nb = math.sqrt(sum(float(y) * float(y) for y in b))
    return round(dot / (na * nb + 1e-12), 6)


def _sha256_file(path):
    """Returns lowercase hex SHA-256 of path."""
    h = hashlib.sha256()
    with open(path, "rb") as fp:
        for chunk in iter(lambda: fp.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def merge_results(aln_path, pt_path, ckpt_dir, out_path):
    """Programmatically merges Alien-ML and PyTorch+Triton JSONs with SHA-256 & parity."""
    with open(aln_path, encoding="utf-8") as fp:
        aln = json.load(fp)
    with open(pt_path, encoding="utf-8") as fp:
        pt = json.load(fp)

    ap = aln["parity"]
    pp = pt["parity"]
    head_cos = _cosine(ap["logits_head256"], pp["logits_head256"])
    stride_cos = _cosine(ap["logits_stride1024"], pp["logits_stride1024"])
    tok_match = int(ap["greedy_token"]) == int(pp["greedy_token"])
    aln_txt = _decode_harmony(ckpt_dir, ap["generated_token_ids"])
    pt_txt = _decode_harmony(ckpt_dir, pp["generated_token_ids"])

    cells = [
        "gptoss_120b_decode_b1_ctx1024",
        "gptoss_120b_decode_b8_ctx1024",
        "gptoss_120b_decode_b32_ctx1024",
        "gptoss_120b_prefill_s512",
    ]
    merged_res = {}
    speedups = []
    wins = 0
    for c in cells:
        ar = aln["results"][c]
        pr = pt["results"][c]
        sp = round(float(pr["ms_per_step"]) / float(ar["ms_per_step"]), 4)
        speedups.append(sp)
        if sp > 1.0:
            wins += 1
        merged_res[c] = {
            "alien_ml": ar,
            "pytorch": pr,
            "speedup_vs_pt": sp,
        }

    geomean = round(math.exp(sum(math.log(s) for s in speedups) / len(speedups)), 4)
    repo_root = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", ".."))
    tracked = [
        "bench/ml/msl/bench_msl_gpt_oss_120b_mxfp4_oss.aln",
        "bench/ml/msl/bench_msl_gpt_oss_120b_mxfp4_oss.py",
        "tests/ml/m15_msl_gpt_oss_120b_mxfp4_oss_parity_test.aln",
    ]
    shas = {rel: _sha256_file(os.path.join(repo_root, rel)) for rel in tracked}

    doc = {
        "benchmark": "msl_gpt_oss_120b_mxfp4_oss",
        "meta": {
            "gpu": "NVIDIA A100-SXM4-80GB",
            "model": "OpenAI GPT-OSS-120B MXFP4 (36 layers, D=2880, 128 experts top-4, 201088 vocab)",
            "checkpoint": "real pretrained 61 GB OCP MXFP4 (E2M1 + UE8M0 block-32) safetensors",
            "kv_dtype": "bf16",
            "trials_per_cell": 3,
            "alien_weight_storage": (
                "native packed MXFP4 in HBM (~61 GiB) with zero-smem SIMT prmt+fma.rn.bf16x2 "
                "grouped decode MoE PTX and SMEM mma.sync Tensor-Core grouped prefill MoE PTX"
            ),
            "pytorch_weight_storage": (
                f"PyTorch {pt['torch_version']} + Triton {pt['triton_version']}: "
                "packed MXFP4 in HBM (~61 GiB; 240 GB BF16 cannot fit in 80 GB), "
                "fused QKV cuBLAS BF16 + fused Triton residual-add+RMSNorm + Triton FA2/Split-KV "
                "sink-attention + graph-safe grouped Triton tl.dot MXFP4 MoE (zero .tolist(), "
                "zero Python expert loops, B>=8 grouped decode + BLOCK_N=128 prefill) + "
                "static torch.cuda.CUDAGraph() decode"
            ),
            "alien_load_ms": aln["load_ms"],
            "pytorch_load_ms": pt["load_ms"],
            "alien_resident_vram_gib": aln["resident_vram_gib"],
            "pytorch_resident_vram_gib": pt["resident_vram_gib"],
            "alien_active_handles": int(aln["active_handles"]),
            "alien_live_graphs": int(aln["live_graphs"]),
            "script_sha256": shas,
        },
        "parity": {
            "vocab_size": int(ap["vocab_size"]),
            "alien_greedy_token": int(ap["greedy_token"]),
            "pytorch_greedy_token": int(pp["greedy_token"]),
            "exact_greedy_token_match": tok_match,
            "logit_head256_cosine": head_cos,
            "logit_stride1024_cosine": stride_cos,
            "alien_logits_l2": float(ap["logits_l2"]),
            "pytorch_logits_l2": float(pp["logits_l2"]),
            "alien_generated_text": aln_txt,
            "pytorch_generated_text": pt_txt,
            "exact_generated_text_match": aln_txt == pt_txt,
        },
        "results": merged_res,
        "summary": {
            "cells_total": len(cells),
            "alien_wins": wins,
            "geomean_speedup": geomean,
            "min_speedup": min(speedups),
            "max_speedup": max(speedups),
        },
    }
    with open(out_path, "w", encoding="utf-8") as fp:
        json.dump(doc, fp, indent=2)
    print(f"MERGED MSL-11 -> {out_path} ({wins}/{len(cells)} wins, geomean={geomean:.4f}x)")
    print(f"  PARITY: head256_cos={head_cos} stride1024_cos={stride_cos} tok_match={tok_match} ({ap['greedy_token']}=={pp['greedy_token']})")
    print(f"  ALN TEXT: {aln_txt!r}")
    print(f"  PT  TEXT: {pt_txt!r}")


def main():
    """CLI dispatcher for --run-pt and --merge."""
    args = sys.argv[1:]
    if len(args) == 3 and args[0] == "--run-pt":
        run_pt_bench(args[1], args[2])
    elif len(args) == 5 and args[0] == "--merge":
        merge_results(args[1], args[2], args[3], args[4])
    else:
        sys.exit(
            "usage: bench_msl_gpt_oss_120b_mxfp4_oss.py --run-pt <ckpt_dir> <out_pt.json>\n"
            "       bench_msl_gpt_oss_120b_mxfp4_oss.py --merge <aln.json> <pt.json> <ckpt_dir> <out.json>"
        )


if __name__ == "__main__":
    main()
