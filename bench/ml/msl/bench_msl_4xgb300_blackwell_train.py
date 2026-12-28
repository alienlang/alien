#!/usr/bin/env python3
"""bench/ml/msl/bench_msl_4xgb300_blackwell_train.py -- Standalone PyTorch 4x B300 Training & Parity Baseline.

External PyTorch CUDA training and 2-layer shared-weight CP=4 parity baseline matching
`lib/ml/cp_train_8gpu.aln` and `bench/ml/msl/bench_msl_4xgb300_blackwell_oss.aln`
(`train-4gpu` and `train-parity` modes) bit-for-bit on architecture, deterministic
`PT_INIT` initialization, Zig-Zag synthetic token stream, chunked Cross-Entropy,
global L2 gradient clipping, and decoupled fused AdamW:

  - Explicit 4 training cells (`run_train(rank, dev)`):
      1. `llama3_8b_32l_dp4_bf16_train`     : L=32, DP=4, CP=1, B_global=4, S=2048,   steps=4
      2. `llama3_8b_16l_cp4_s32k_bf16_train`: L=16, DP=1, CP=4, B_global=1, S=32768,  steps=3
      3. `llama3_8b_16l_cp4_s64k_bf16_train`: L=16, DP=1, CP=4, B_global=1, S=65536,  steps=2
      4. `llama3_8b_8l_cp4_s128k_bf16_train`: L=8,  DP=1, CP=4, B_global=1, S=131072, steps=2
    Architecture: Llama-3-8B (V=32000, D=4096, H=32, Hkv=8, Dh=128, FFN=14336,
    theta=500000.0, eps=1e-5).
  - 2-layer shared-weight CP=4 parity (`run_train_parity(rank, dev, parity_dir)`):
    Llama (V=1024, D=512, L=2, H=8, Hkv=4, Dh=64, FFN=1024, S=1024, theta=500000.0,
    eps=1e-5); loads Alien's dumped master params (`p0_emb.bin`, `p1_l0.bin`, `p2_l1.bin`,
    `p3_head.bin`) when present in `parity_dir` (and verifies against bit-exact `PT_INIT`),
    runs steps 0 and 1, and returns `{"loss0", "gnorm0", "loss1", "gnorm1"}`.
  - Real KV ring attention (forward + backward): prefers PyTorch's native
    `torch.distributed.tensor.experimental.context_parallel` with `set_rotate_method("p2p")`
    when verified at runtime to match Zig-Zag causal GQA forward/backward under regional
    `torch.compile`, and falls back cleanly to double-buffered async P2P
    `ZigZagRingFlashAttn` (`dist.batch_isend_irecv` for KV and dKV).
  - Actual regional `torch.compile`: compiles transformer blocks individually (`blk.compile()`)
    for DP=4 and native `context_parallel` CP=4, or compiles pre-attention, post-attention,
    and online-merge compute regions with `fullgraph=True` for `ZigZagRingFlashAttn`.
  - Assumes NCCL `world=4` process group is ALREADY initialized by the caller.
"""

from __future__ import annotations

import argparse
import array
import contextlib
import gc
import json
import math
import os
import statistics
import sys
import time
from typing import Any, Callable, Dict, List, Optional, Sequence, Tuple

try:
    import torch
    import torch.distributed as dist
    import torch.multiprocessing as mp
    import torch.nn as nn
    import torch.nn.functional as F
except ImportError:  # pragma: no cover - allows syntax/math checks on CPU-only hosts without torch
    torch = None  # type: ignore[assignment]
    dist = None  # type: ignore[assignment]
    mp = None  # type: ignore[assignment]
    nn = None  # type: ignore[assignment]
    F = None  # type: ignore[assignment]

GIB = float(1 << 30)
WSCALE = 0.034641016151377546  # sqrt(3) * 0.02 matching lib/ml/cp_train_8gpu.aln
CE_CHUNK_CAP = 2048

# Training hyperparameters matching bench/ml/msl/bench_msl_4xgb300_blackwell_oss.aln
OPT_LR = 2e-4
OPT_BETA1 = 0.9
OPT_BETA2 = 0.95
OPT_EPS = 1e-8
OPT_WD = 0.1
OPT_CLIP = 1.0
TRAIN_SEED = 4242

# Llama-3-8B base architecture for train-4gpu cells (V=32000, D=4096, H=32, Hkv=8, FFN=14336)
TRAIN_BASE_CFG: Dict[str, Any] = {
    "vocab": 32000,
    "dim": 4096,
    "heads": 32,
    "kv_heads": 8,
    "ffn": 14336,
    "smax": 131072,
    "theta": 500000.0,
    "eps": 1e-5,
}

# Explicit 4 cells matching bench_msl_4xgb300_blackwell_oss.aln::run-train-worker!
# Tuple: (label, layers, cp_degree, dp_degree, b_global, seq_len, steps_per_trial)
TRAIN_CELLS: Tuple[Tuple[str, int, int, int, int, int, int], ...] = (
    ("llama3_8b_32l_dp4_bf16_train", 32, 1, 4, 4, 2048, 4),
    ("llama3_8b_16l_cp4_s32k_bf16_train", 16, 4, 1, 1, 32768, 3),
    ("llama3_8b_16l_cp4_s64k_bf16_train", 16, 4, 1, 1, 65536, 2),
    ("llama3_8b_8l_cp4_s128k_bf16_train", 8, 4, 1, 1, 131072, 2),
)

# 2-layer shared-weight CP=4 parity config matching run-train-parity-worker!
PARITY_CFG: Dict[str, Any] = {
    "vocab": 1024,
    "dim": 512,
    "layers": 2,
    "heads": 8,
    "kv_heads": 4,
    "ffn": 1024,
    "smax": 4096,
    "theta": 500000.0,
    "eps": 1e-5,
}
PARITY_SEQ = 1024
PARITY_B_GLOBAL = 1
PARITY_CP = 4
PARITY_DP = 1

# SplitMix64 constants from ext/ml/rt_cuda_pretrain.h::alien_pt_init
_U64_MASK = 0xFFFFFFFFFFFFFFFF
_SM_C0 = 0x9E3779B97F4A7C15
_SM_C1 = 0xBF58476D1CE4E5B9
_SM_C2 = 0x94D049BB133111EB
_SM_ADD = 0x632BE59BD9B4E019


def _r4(x: float) -> float:
    """Rounds float to 4 decimal places matching Alien benchmark JSON formatting."""
    return round(float(x), 4)


def _med3(xs: Sequence[float]) -> float:
    """Returns exact median of 3 trial latencies."""
    assert len(xs) == 3, f"expected 3 trials, got {len(xs)}"
    return float(statistics.median(xs))


def _u64_to_i64(v: int) -> int:
    """Reinterprets an unsigned 64-bit integer as signed int64 for torch.int64 ops."""
    v &= _U64_MASK
    return v - (1 << 64) if v >= (1 << 63) else v


def _pad128(n: int) -> int:
    """Rounds n up to a 128-element boundary (matching cp_train_8gpu.aln::pad128)."""
    return ((n + 127) // 128) * 128


def _round_up_512(n: int) -> int:
    """Rounds n up to a 512-element boundary (matching cp_train_8gpu.aln::dims)."""
    return ((n + 511) // 512) * 512


def _pick_ce_chunk(m_loc: int, cap: int = CE_CHUNK_CAP) -> int:
    """Picks largest divisor of m_loc <= cap (matching cp_train_8gpu.aln::pick-ce-chunk)."""
    if m_loc <= cap:
        return m_loc
    if m_loc % cap == 0:
        return cap
    k = cap
    while k > 1:
        if m_loc % k == 0:
            return k
        k -= 1
    return 1


def _tseed(seed: int, tid: int) -> int:
    """Deterministic per-tensor seed matching cp_train_8gpu.aln::tseed bit-for-bit."""
    return ((seed & 1048575) * 1000003) + tid


def _cp_buffer_dims(cfg: Dict[str, Any]) -> Dict[str, int]:
    """Computes exact flat parameter buffer offsets matching cp_train_8gpu.aln::dims (tp=1)."""
    d = int(cfg["dim"])
    h = int(cfg["heads"])
    kv = int(cfg["kv_heads"])
    ff = int(cfg["ffn"])
    v = int(cfg["vocab"])
    dh = d // h
    qkv_dim = (h + 2 * kv) * dh
    hd = h * dh
    w1_rows = 2 * ff
    o_qkv = _pad128(2 * d)
    o_o = o_qkv + _pad128(qkv_dim * d)
    o_w1 = o_o + _pad128(d * hd)
    o_w2 = o_w1 + _pad128(w1_rows * d)
    n_layer = _round_up_512(o_w2 + d * ff)
    n_emb = _round_up_512(v * d)
    o_lm = _pad128(d)
    n_head = _round_up_512(o_lm + v * d)
    return {
        "d": d,
        "h": h,
        "kv": kv,
        "ff": ff,
        "v": v,
        "dh": dh,
        "qkv_dim": qkv_dim,
        "hd": hd,
        "w1_rows": w1_rows,
        "o_qkv": o_qkv,
        "o_o": o_o,
        "o_w1": o_w1,
        "o_w2": o_w2,
        "n_layer": n_layer,
        "n_emb": n_emb,
        "o_lm": o_lm,
        "n_head": n_head,
    }


# ---------------------------------------------------------------------------
# Deterministic PT_INIT & Bit-Exact Zig-Zag Token Stream
# ---------------------------------------------------------------------------


def _mix30_scalar(h: int) -> int:
    """30-bit avalanche mix matching lib/ml/cp_train_8gpu.aln::mix30 bit-for-bit."""
    a = ((h ^ (h >> 15)) * 739982445) & 0x3FFFFFFF
    b = ((a ^ (a >> 12)) * 695872825) & 0x3FFFFFFF
    return b ^ (b >> 15)


def _pt_init_scalar(gidx: int, seed: int, scale: float, bias: float) -> float:
    """Scalar reference for ext/ml/rt_cuda_pretrain.h::alien_pt_init (for CPU unit checks)."""
    z = (seed * _SM_C0 + gidx + _SM_ADD) & _U64_MASK
    z = ((z ^ (z >> 30)) * _SM_C1) & _U64_MASK
    z = ((z ^ (z >> 27)) * _SM_C2) & _U64_MASK
    z = (z ^ (z >> 31)) & _U64_MASK
    u = float(z >> 40) * (1.0 / 8388608.0) - 1.0
    return float(bias + scale * u)


def _lsr64(z: "torch.Tensor", shift: int) -> "torch.Tensor":
    """Exact logical unsigned right shift (z >>> shift) on signed torch.int64 tensors."""
    mask = (1 << (64 - shift)) - 1
    return (z >> shift) & mask


@torch.no_grad() if torch is not None else (lambda f: f)
def pt_init_into_(
    dst: "torch.Tensor",
    seed: int,
    scale: float,
    bias: float,
    row_off: int = 0,
    col_off: int = 0,
    gcols: Optional[int] = None,
    chunk_elems: int = 8_388_608,
) -> "torch.Tensor":
    """Fills dst (f32, 1D or 2D) bit-identically to ext/ml/rt_cuda_pretrain.h::alien_pt_init."""
    flat = dst.reshape(-1)
    n = flat.numel()
    dev = dst.device
    if dst.ndim == 1:
        cols = n
    elif dst.ndim == 2:
        cols = dst.shape[1]
    else:
        raise ValueError(f"pt_init_into_ expects 1D or 2D tensor, got shape {tuple(dst.shape)}")
    eff_gcols = cols if gcols is None else int(gcols)
    contiguous_global = (row_off == 0 and col_off == 0 and eff_gcols == cols)

    base_seed = _u64_to_i64(((int(seed) & _U64_MASK) * _SM_C0 + _SM_ADD) & _U64_MASK)
    c1 = _u64_to_i64(_SM_C1)
    c2 = _u64_to_i64(_SM_C2)
    inv_2p23 = 1.0 / 8388608.0
    scale_f = float(scale)
    bias_f = float(bias)

    for start in range(0, n, chunk_elems):
        end = min(start + chunk_elems, n)
        idx = torch.arange(start, end, device=dev, dtype=torch.int64)
        if not contiguous_global:
            r = torch.div(idx, cols, rounding_mode="floor")
            c = idx - r * cols
            idx = (row_off + r) * eff_gcols + (col_off + c)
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


def make_zigzag_tokens(
    seed: int,
    step: int,
    b0: int,
    bm: int,
    seq: int,
    cp: int,
    cpr: int,
    vocab: int,
    device: "torch.device",
) -> Tuple["torch.Tensor", "torch.Tensor"]:
    """Generates exact Zig-Zag local (ids, tgt) in [2*bm*C] layout matching cp_train_8gpu.aln."""
    c = seq // (2 * cp)
    off0 = cpr * c
    off1 = (2 * cp - 1 - cpr) * c
    pos0 = torch.arange(off0, off0 + c, device=device, dtype=torch.int64)
    pos1 = torch.arange(off1, off1 + c, device=device, dtype=torch.int64)
    h0 = _mix30_scalar((seed * 12345 + step * 3571) & 0x3FFFFFFF)

    def _chunk_toks(pos: "torch.Tensor") -> Tuple["torch.Tensor", "torch.Tensor"]:
        xs_list: List["torch.Tensor"] = []
        ys_list: List["torch.Tensor"] = []
        for bi in range(b0, b0 + bm):
            h1 = _mix30_scalar(((h0 ^ (bi * 7919)) + 1013904223) & 0x3FFFFFFF)
            for p_vec, dst_list in ((pos, xs_list), (pos + 1, ys_list)):
                h2 = ((h1 ^ (p_vec * 104729)) + 1664525) & 0x3FFFFFFF
                a = ((h2 ^ (h2 >> 15)) * 739982445) & 0x3FFFFFFF
                b = ((a ^ (a >> 12)) * 695872825) & 0x3FFFFFFF
                dst_list.append((b ^ (b >> 15)) % vocab)
        return torch.cat(xs_list, dim=0), torch.cat(ys_list, dim=0)

    x0, y0 = _chunk_toks(pos0)
    x1, y1 = _chunk_toks(pos1)
    return torch.cat([x0, x1], dim=0), torch.cat([y0, y1], dim=0)


# ---------------------------------------------------------------------------
# RoPE, Online Merge & Regional Compute Regions
# ---------------------------------------------------------------------------


def _cosine_f64(a: "torch.Tensor", b: "torch.Tensor") -> float:
    """Computes FP64 cosine similarity between two tensors."""
    af = a.detach().double().reshape(-1)
    bf = b.detach().double().reshape(-1)
    denom = float(af.norm().item() * bf.norm().item())
    if denom <= 0.0:
        return 0.0
    return float(torch.dot(af, bf).item() / denom)


def _apply_rope_neox(x: "torch.Tensor", cos: "torch.Tensor", sin: "torch.Tensor") -> "torch.Tensor":
    """Applies NeoX rotate-half RoPE in FP32 and casts back to x.dtype (matching xf-rope-fwd!)."""
    xf = x.float()
    a, b = xf.chunk(2, dim=-1)
    return torch.cat((a * cos - b * sin, b * cos + a * sin), dim=-1).to(x.dtype)


def _online_merge_fn(
    o_acc: "torch.Tensor",
    lse_acc: "torch.Tensor",
    o_blk: "torch.Tensor",
    lse_blk: "torch.Tensor",
) -> Tuple["torch.Tensor", "torch.Tensor"]:
    """Numerically stable FP32 online-softmax merge for Zig-Zag Ring FlashAttention."""
    lse_b = lse_blk.to(torch.float32)
    m_new = torch.maximum(lse_acc, lse_b)
    exp_a = torch.exp(lse_acc - m_new)
    exp_b = torch.exp(lse_b - m_new)
    lse_new = m_new + torch.log(exp_a + exp_b)
    w_a = torch.exp(lse_acc - lse_new).unsqueeze(-1)
    w_b = torch.exp(lse_b - lse_new).unsqueeze(-1)
    return o_acc * w_a + o_blk.to(torch.float32) * w_b, lse_new


def _can_torch_compile() -> bool:
    """Returns True when torch.compile and Triton are available and not disabled."""
    if torch is None or not hasattr(torch, "compile"):
        return False
    if os.environ.get("TORCH_COMPILE_DISABLE", "0") == "1":
        return False
    try:
        import triton  # noqa: F401
        return True
    except Exception:
        return False


def _pre_attn_zigzag_region(
    x: "torch.Tensor",
    attn_norm: "torch.Tensor",
    w_qkv: "torch.Tensor",
    cos0: "torch.Tensor",
    sin0: "torch.Tensor",
    cos1: "torch.Tensor",
    sin1: "torch.Tensor",
    bm: int,
    c: int,
    h: int,
    kv: int,
    dh: int,
    eps: float,
) -> Tuple["torch.Tensor", "torch.Tensor", "torch.Tensor", "torch.Tensor", "torch.Tensor", "torch.Tensor"]:
    """Compilable pre-attention region: RMSNorm1 -> QKV -> Zig-Zag split -> NeoX RoPE."""
    d = x.shape[-1]
    mc = bm * c
    q_dim = h * dh
    kv_dim = kv * dh
    h1 = F.rms_norm(x, (d,), attn_norm.to(torch.bfloat16).float(), eps).to(torch.bfloat16)
    qkv = F.linear(h1, w_qkv.to(torch.bfloat16))
    qkv0, qkv1 = qkv[:mc], qkv[mc:]
    q0, k0, v0 = qkv0.split((q_dim, kv_dim, kv_dim), dim=-1)
    q1, k1, v1 = qkv1.split((q_dim, kv_dim, kv_dim), dim=-1)
    q0 = _apply_rope_neox(q0.view(bm, c, h, dh).transpose(1, 2), cos0, sin0).contiguous()
    k0 = _apply_rope_neox(k0.view(bm, c, kv, dh).transpose(1, 2), cos0, sin0).contiguous()
    v0 = v0.view(bm, c, kv, dh).transpose(1, 2).contiguous()
    q1 = _apply_rope_neox(q1.view(bm, c, h, dh).transpose(1, 2), cos1, sin1).contiguous()
    k1 = _apply_rope_neox(k1.view(bm, c, kv, dh).transpose(1, 2), cos1, sin1).contiguous()
    v1 = v1.view(bm, c, kv, dh).transpose(1, 2).contiguous()
    return q0, q1, k0, k1, v0, v1


def _post_attn_zigzag_region(
    x: "torch.Tensor",
    o0: "torch.Tensor",
    o1: "torch.Tensor",
    w_o: "torch.Tensor",
    ffn_norm: "torch.Tensor",
    w_gu: "torch.Tensor",
    w_down: "torch.Tensor",
    mc: int,
    q_dim: int,
    eps: float,
) -> "torch.Tensor":
    """Compilable post-attention region: merge -> O-proj -> resid -> RMSNorm2 -> SwiGLU -> Down -> resid."""
    d = x.shape[-1]
    om0 = o0.transpose(1, 2).contiguous().view(mc, q_dim)
    om1 = o1.transpose(1, 2).contiguous().view(mc, q_dim)
    om = torch.cat((om0, om1), dim=0)
    ao = F.linear(om, w_o.to(torch.bfloat16))
    x1 = x + ao.float()
    h2 = F.rms_norm(x1, (d,), ffn_norm.to(torch.bfloat16).float(), eps).to(torch.bfloat16)
    gu = F.linear(h2, w_gu.to(torch.bfloat16))
    g, u = gu.chunk(2, dim=-1)
    act = (F.silu(g.float()) * u.float()).to(torch.bfloat16)
    mo = F.linear(act, w_down.to(torch.bfloat16))
    return x1 + mo.float()


# ---------------------------------------------------------------------------
# Block FlashAttention Backend Selector & Double-Buffered Zig-Zag Ring FA2
# ---------------------------------------------------------------------------


class _AttnBlockBackend:
    """Thin adapter around ATen Flash/cuDNN/Efficient attention returning (out, lse_3d)."""

    def __init__(self, name: str, lse_4d: bool = False, repeat_kv: bool = False) -> None:
        self.name = name
        self.lse_4d = lse_4d
        self.repeat_kv = repeat_kv

    def fwd(
        self,
        q: "torch.Tensor",
        k: "torch.Tensor",
        v: "torch.Tensor",
        scale: float,
        causal: bool,
    ) -> Tuple["torch.Tensor", "torch.Tensor", Tuple[Any, ...]]:
        """Runs block attention forward returning (out_bf16, lse_3d_f32, aux_tuple)."""
        kq, vq = k, v
        if self.repeat_kv and q.shape[1] != k.shape[1]:
            rep = q.shape[1] // k.shape[1]
            kq = k.repeat_interleave(rep, dim=1).contiguous()
            vq = v.repeat_interleave(rep, dim=1).contiguous()
        if self.name == "cudnn":
            out, lse, cq, ck, max_q, max_k, p_seed, p_off, _ = (
                torch.ops.aten._scaled_dot_product_cudnn_attention(
                    q, kq, vq, None, True, 0.0, causal, False, scale=scale
                )
            )
            lse3 = lse.squeeze(-1) if lse.ndim == 4 else lse
            return out, lse3, (cq, ck, max_q, max_k, p_seed, p_off)
        if self.name == "flash":
            out, lse, cq, ck, max_q, max_k, p_seed, p_off, _ = (
                torch.ops.aten._scaled_dot_product_flash_attention(
                    q, kq, vq, 0.0, causal, False, scale=scale
                )
            )
            return out, lse, (cq, ck, max_q, max_k, p_seed, p_off)
        if self.name == "efficient":
            out, lse, p_seed, p_off = (
                torch.ops.aten._scaled_dot_product_efficient_attention(
                    q, kq, vq, None, True, 0.0, causal, scale=scale
                )
            )
            lse3 = lse[..., : q.shape[2]].contiguous()
            return out, lse3, (p_seed, p_off)
        raise ValueError(f"unknown attention backend {self.name}")

    def bwd(
        self,
        do: "torch.Tensor",
        q: "torch.Tensor",
        k: "torch.Tensor",
        v: "torch.Tensor",
        out: "torch.Tensor",
        lse3: "torch.Tensor",
        aux: Tuple[Any, ...],
        scale: float,
        causal: bool,
    ) -> Tuple["torch.Tensor", "torch.Tensor", "torch.Tensor"]:
        """Runs block attention backward using global (out, lse3) returning (dq, dk, dv)."""
        kq, vq = k, v
        rep = 1
        if self.repeat_kv and q.shape[1] != k.shape[1]:
            rep = q.shape[1] // k.shape[1]
            kq = k.repeat_interleave(rep, dim=1).contiguous()
            vq = v.repeat_interleave(rep, dim=1).contiguous()
        if self.name == "cudnn":
            cq, ck, max_q, max_k, p_seed, p_off = aux
            lse_in = lse3.unsqueeze(-1).contiguous() if self.lse_4d else lse3.contiguous()
            dq, dk, dv = torch.ops.aten._scaled_dot_product_cudnn_attention_backward(
                do, q, kq, vq, out, lse_in, p_seed, p_off, None,
                cq, ck, max_q, max_k, 0.0, causal, scale=scale,
            )
        elif self.name == "flash":
            cq, ck, _, _, _, _ = aux
            zero_i64 = torch.zeros((), dtype=torch.int64, device="cpu")
            dq, dk, dv = torch.ops.aten._scaled_dot_product_flash_attention_backward(
                do, q, kq, vq, out, lse3.contiguous(), cq, ck,
                q.shape[2], kq.shape[2], 0.0, causal, zero_i64, zero_i64, scale=scale,
            )
        elif self.name == "efficient":
            p_seed, p_off = aux
            dq, dk, dv, _ = torch.ops.aten._scaled_dot_product_efficient_attention_backward(
                do, q, kq, vq, None, out, None, None, q.shape[2], kq.shape[2],
                lse3.contiguous(), 0.0, p_seed, p_off, causal, False, scale=scale,
            )
        else:
            raise ValueError(f"unknown attention backend {self.name}")
        if rep > 1:
            b, _, sk, dh = dk.shape
            dk = dk.view(b, k.shape[1], rep, sk, dh).sum(dim=2)
            dv = dv.view(b, v.shape[1], rep, sk, dh).sum(dim=2)
        return dq, dk, dv


_CACHED_RING_BACKEND: Optional[_AttnBlockBackend] = None


def _select_ring_attn_backend(dev: "torch.device") -> _AttnBlockBackend:
    """Probes and verifies cuDNN / Flash / Efficient block attention for Zig-Zag Ring FA2."""
    global _CACHED_RING_BACKEND
    if _CACHED_RING_BACKEND is not None:
        return _CACHED_RING_BACKEND

    # Build a tiny 2-block causal GQA reference (S=128 split into two C=64 blocks)
    g = torch.Generator(device=dev)
    g.manual_seed(1337)
    q = (torch.randn((1, 8, 128, 64), device=dev, dtype=torch.bfloat16, generator=g) * 0.25).requires_grad_(True)
    k = (torch.randn((1, 4, 128, 64), device=dev, dtype=torch.bfloat16, generator=g) * 0.25).requires_grad_(True)
    v = (torch.randn((1, 4, 128, 64), device=dev, dtype=torch.bfloat16, generator=g) * 0.25).requires_grad_(True)
    do = torch.randn((1, 8, 128, 64), device=dev, dtype=torch.bfloat16, generator=g) * 0.25
    scale = 1.0 / math.sqrt(64.0)

    o_ref = F.scaled_dot_product_attention(q, k, v, is_causal=True, enable_gqa=True, scale=scale)
    o_ref.backward(do)
    dq_ref, dk_ref, dv_ref = q.grad.detach().clone(), k.grad.detach().clone(), v.grad.detach().clone()

    q0, q1 = q.detach()[:, :, :64, :].contiguous(), q.detach()[:, :, 64:, :].contiguous()
    k0, k1 = k.detach()[:, :, :64, :].contiguous(), k.detach()[:, :, 64:, :].contiguous()
    v0, v1 = v.detach()[:, :, :64, :].contiguous(), v.detach()[:, :, 64:, :].contiguous()
    do0, do1 = do[:, :, :64, :].contiguous(), do[:, :, 64:, :].contiguous()

    candidates = [
        ("cudnn", False),
        ("flash", False),
        ("cudnn", True),
        ("flash", True),
        ("efficient", False),
        ("efficient", True),
    ]
    errors: List[str] = []
    for name, rep_kv in candidates:
        try:
            # Detect cuDNN 4D LSE automatically on first forward call
            be = _AttnBlockBackend(name, lse_4d=False, repeat_kv=rep_kv)
            if name == "cudnn":
                kq_t = k0.repeat_interleave(2, dim=1).contiguous() if rep_kv else k0
                vq_t = v0.repeat_interleave(2, dim=1).contiguous() if rep_kv else v0
                res_t = torch.ops.aten._scaled_dot_product_cudnn_attention(
                    q0, kq_t, vq_t, None, True, 0.0, True, False, scale=scale
                )
                be.lse_4d = (res_t[1].ndim == 4)

            # 2-block online-merged forward: q0 vs k0 (causal), q1 vs k0 (full) + k1 (causal)
            ob0, lb0, aux0 = be.fwd(q0, k0, v0, scale, True)
            ob1a, lb1a, aux1a = be.fwd(q1, k0, v0, scale, False)
            ob1b, lb1b, aux1b = be.fwd(q1, k1, v1, scale, True)
            o1_m, lse1_m = _online_merge_fn(ob1a.float(), lb1a.float(), ob1b, lb1b)
            out0 = ob0.to(torch.bfloat16)
            out1 = o1_m.to(torch.bfloat16)
            o_test = torch.cat((out0, out1), dim=2)

            # 2-block backward using global (out0/lse0, out1/lse1)
            dq0_t, dk0a, dv0a = be.bwd(do0, q0, k0, v0, out0, lb0.float(), aux0, scale, True)
            dq1a, dk0b, dv0b = be.bwd(do1, q1, k0, v0, out1, lse1_m, aux1a, scale, False)
            dq1b, dk1_t, dv1_t = be.bwd(do1, q1, k1, v1, out1, lse1_m, aux1b, scale, True)
            dq_test = torch.cat((dq0_t, dq1a + dq1b), dim=2)
            dk_test = torch.cat((dk0a + dk0b, dk1_t), dim=2)
            dv_test = torch.cat((dv0a + dv0b, dv1_t), dim=2)

            c_o = _cosine_f64(o_test, o_ref)
            c_dq = _cosine_f64(dq_test, dq_ref)
            c_dk = _cosine_f64(dk_test, dk_ref)
            c_dv = _cosine_f64(dv_test, dv_ref)
            if min(c_o, c_dq, c_dk, c_dv) >= 0.999:
                _CACHED_RING_BACKEND = be
                return be
            errors.append(f"{name}(rep={rep_kv}): low cosine o={c_o:.5f} dq={c_dq:.5f} dk={c_dk:.5f} dv={c_dv:.5f}")
        except Exception as exc:
            errors.append(f"{name}(rep={rep_kv}): {type(exc).__name__}: {exc}")

    raise RuntimeError(f"No working ATen block attention backend on {dev}: " + "; ".join(errors))


def _ring_p2p(
    send_buf: "torch.Tensor",
    recv_buf: "torch.Tensor",
    send_peer: int,
    recv_peer: int,
    group: Any,
) -> List[Any]:
    """Launches async double-buffered P2P ring send/recv via dist.batch_isend_irecv."""
    ops = [
        dist.P2POp(dist.isend, send_buf, send_peer, group=group),
        dist.P2POp(dist.irecv, recv_buf, recv_peer, group=group),
    ]
    return dist.batch_isend_irecv(ops)


class ZigZagRingFlashAttn(torch.autograd.Function if nn is not None else object):
    """Exact Zig-Zag causal Ring FlashAttention (forward + backward) with async P2P KV & dKV ring."""

    @staticmethod
    def forward(
        ctx: Any,
        q0: "torch.Tensor",
        q1: "torch.Tensor",
        k0: "torch.Tensor",
        k1: "torch.Tensor",
        v0: "torch.Tensor",
        v1: "torch.Tensor",
        cp_group: Any,
        cp_ranks: Sequence[int],
        cpr: int,
        scale: float,
        backend: _AttnBlockBackend,
        merge_fn: Callable[..., Tuple["torch.Tensor", "torch.Tensor"]],
    ) -> Tuple["torch.Tensor", "torch.Tensor"]:
        """Zig-Zag Ring forward overlapping P2P K/V exchange with block attention compute."""
        w = len(cp_ranks)
        next_peer = cp_ranks[(cpr + 1) % w]
        prev_peer = cp_ranks[(cpr - 1 + w) % w]

        o0: Optional["torch.Tensor"] = None
        lse0: Optional["torch.Tensor"] = None
        o1: Optional["torch.Tensor"] = None
        lse1: Optional["torch.Tensor"] = None

        kv_cur = torch.stack((k0, k1, v0, v1), dim=0).contiguous()
        kv_nxt = torch.empty_like(kv_cur) if w > 1 else None
        saved_aux: Optional[Tuple[Any, ...]] = None

        for step in range(w):
            reqs = None
            if w > 1 and step + 1 < w:
                reqs = _ring_p2p(kv_cur, kv_nxt, next_peer, prev_peer, cp_group)
            j = (cpr - step + w) % w
            ck0, ck1, cv0, cv1 = kv_cur[0], kv_cur[1], kv_cur[2], kv_cur[3]
            if j == cpr:
                ob, lb, aux = backend.fwd(q0, ck0, cv0, scale, True)
                saved_aux = aux
                o0, lse0 = (ob.float(), lb.float()) if o0 is None else merge_fn(o0, lse0, ob, lb)
                ob, lb, _ = backend.fwd(q1, ck0, cv0, scale, False)
                o1, lse1 = (ob.float(), lb.float()) if o1 is None else merge_fn(o1, lse1, ob, lb)
                ob, lb, _ = backend.fwd(q1, ck1, cv1, scale, True)
                o1, lse1 = merge_fn(o1, lse1, ob, lb)
            elif j < cpr:
                ob, lb, aux = backend.fwd(q0, ck0, cv0, scale, False)
                if saved_aux is None:
                    saved_aux = aux
                o0, lse0 = (ob.float(), lb.float()) if o0 is None else merge_fn(o0, lse0, ob, lb)
                ob, lb, _ = backend.fwd(q1, ck0, cv0, scale, False)
                o1, lse1 = (ob.float(), lb.float()) if o1 is None else merge_fn(o1, lse1, ob, lb)
            else:
                ob, lb, aux = backend.fwd(q1, ck0, cv0, scale, False)
                if saved_aux is None:
                    saved_aux = aux
                o1, lse1 = (ob.float(), lb.float()) if o1 is None else merge_fn(o1, lse1, ob, lb)
                ob, lb, _ = backend.fwd(q1, ck1, cv1, scale, False)
                o1, lse1 = merge_fn(o1, lse1, ob, lb)
            if reqs is not None:
                for rq in reqs:
                    rq.wait()
                kv_cur, kv_nxt = kv_nxt, kv_cur

        assert o0 is not None and o1 is not None and lse0 is not None and lse1 is not None
        out0 = o0.to(q0.dtype)
        out1 = o1.to(q1.dtype)
        ctx.save_for_backward(q0, q1, k0, k1, v0, v1, out0, out1, lse0, lse1)
        ctx.saved_aux = saved_aux
        ctx.cp_group = cp_group
        ctx.cp_ranks = cp_ranks
        ctx.cpr = cpr
        ctx.scale = scale
        ctx.backend = backend
        return out0, out1

    @staticmethod
    def backward(ctx: Any, do0: "torch.Tensor", do1: "torch.Tensor") -> Tuple[Any, ...]:
        """Zig-Zag Ring backward overlapping K/V and dK/dV P2P ring exchanges."""
        q0, q1, k0, k1, v0, v1, out0, out1, lse0, lse1 = ctx.saved_tensors
        aux = ctx.saved_aux
        cp_group, cp_ranks, cpr = ctx.cp_group, ctx.cp_ranks, ctx.cpr
        scale, backend = ctx.scale, ctx.backend
        w = len(cp_ranks)
        next_peer = cp_ranks[(cpr + 1) % w]
        prev_peer = cp_ranks[(cpr - 1 + w) % w]
        do0, do1 = do0.contiguous(), do1.contiguous()

        dq0 = torch.zeros(q0.shape, dtype=torch.float32, device=q0.device)
        dq1 = torch.zeros(q1.shape, dtype=torch.float32, device=q1.device)
        kv_cur = torch.stack((k0, k1, v0, v1), dim=0).contiguous()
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
                gq, gk, gv = backend.bwd(do0, q0, ck0, cv0, out0, lse0, aux, scale, True)
                dq0.add_(gq); t_dk0.add_(gk); t_dv0.add_(gv)
                gq, gk, gv = backend.bwd(do1, q1, ck0, cv0, out1, lse1, aux, scale, False)
                dq1.add_(gq); t_dk0.add_(gk); t_dv0.add_(gv)
                gq, gk, gv = backend.bwd(do1, q1, ck1, cv1, out1, lse1, aux, scale, True)
                dq1.add_(gq); t_dk1.add_(gk); t_dv1.add_(gv)
            elif j < cpr:
                gq, gk, gv = backend.bwd(do0, q0, ck0, cv0, out0, lse0, aux, scale, False)
                dq0.add_(gq); t_dk0.add_(gk); t_dv0.add_(gv)
                gq, gk, gv = backend.bwd(do1, q1, ck0, cv0, out1, lse1, aux, scale, False)
                dq1.add_(gq); t_dk0.add_(gk); t_dv0.add_(gv)
            else:
                gq, gk, gv = backend.bwd(do1, q1, ck0, cv0, out1, lse1, aux, scale, False)
                dq1.add_(gq); t_dk0.add_(gk); t_dv0.add_(gv)
                gq, gk, gv = backend.bwd(do1, q1, ck1, cv1, out1, lse1, aux, scale, False)
                dq1.add_(gq); t_dk1.add_(gk); t_dv1.add_(gv)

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
            dq0.to(dt),
            dq1.to(dt),
            dkv_cur[0].to(dt),
            dkv_cur[1].to(dt),
            dkv_cur[2].to(dt),
            dkv_cur[3].to(dt),
            None,
            None,
            None,
            None,
            None,
            None,
        )


# ---------------------------------------------------------------------------
# PyTorch Experimental Context Parallel (Preferred CP=4 Ring Path)
# ---------------------------------------------------------------------------

_EXP_CP_MESH: Any = None
_EXP_CP_CACHE: Dict[bool, Tuple[bool, Any, str]] = {}


def _probe_experimental_cp(rank: int, world: int, dev: "torch.device", use_compile: bool) -> Tuple[bool, Any, str]:
    """Tests torch.distributed.tensor.experimental.context_parallel (p2p ring + Zig-Zag + GQA + compile).

    Tests a full tiny LlamaBlock (including regional blk.compile() when use_compile=True) inside
    context_parallel(cp_mesh) with set_rotate_method("p2p") and verifies forward + backward parity
    against a single-GPU full-sequence causal GQA reference. Verdict is synchronized across ranks.
    """
    global _EXP_CP_MESH
    key = bool(use_compile)
    if key in _EXP_CP_CACHE:
        return _EXP_CP_CACHE[key]

    local_ok = 0
    reason = "unknown"
    cp_mesh = _EXP_CP_MESH
    try:
        from torch.distributed.device_mesh import init_device_mesh
        from torch.distributed.tensor.experimental import context_parallel
        from torch.distributed.tensor.experimental._attention import set_rotate_method

        set_rotate_method("p2p")
        if cp_mesh is None:
            cp_mesh = init_device_mesh("cuda", (world,), mesh_dim_names=("cp",))
            _EXP_CP_MESH = cp_mesh

        # Tiny 4-rank parity + compile probe: B=1, H=8, Hkv=4 (GQA 2:1), S=256 (C=32), Dh=64
        s_tot = 256
        c = s_tot // (2 * world)
        off0 = rank * c
        off1 = (2 * world - 1 - rank) * c
        scale = 1.0 / math.sqrt(64.0)

        g = torch.Generator(device=dev)
        g.manual_seed(2026)
        q_full = (torch.randn((1, 8, s_tot, 64), device=dev, dtype=torch.bfloat16, generator=g) * 0.25).requires_grad_(True)
        k_full = (torch.randn((1, 4, s_tot, 64), device=dev, dtype=torch.bfloat16, generator=g) * 0.25).requires_grad_(True)
        v_full = (torch.randn((1, 4, s_tot, 64), device=dev, dtype=torch.bfloat16, generator=g) * 0.25).requires_grad_(True)
        do_full = torch.randn((1, 8, s_tot, 64), device=dev, dtype=torch.bfloat16, generator=g) * 0.25

        o_ref = F.scaled_dot_product_attention(q_full, k_full, v_full, is_causal=True, enable_gqa=True, scale=scale)
        o_ref.backward(do_full)

        def _zz_slice(t: "torch.Tensor") -> "torch.Tensor":
            return torch.cat((t[:, :, off0 : off0 + c, :], t[:, :, off1 : off1 + c, :]), dim=2).contiguous()

        q_loc = _zz_slice(q_full.detach()).requires_grad_(True)
        k_loc = _zz_slice(k_full.detach()).requires_grad_(True)
        v_loc = _zz_slice(v_full.detach()).requires_grad_(True)
        do_loc = _zz_slice(do_full)

        def _sdpa_fn(q_: "torch.Tensor", k_: "torch.Tensor", v_: "torch.Tensor") -> "torch.Tensor":
            return F.scaled_dot_product_attention(q_, k_, v_, is_causal=True, enable_gqa=True, scale=scale)

        fn = torch.compile(_sdpa_fn) if key else _sdpa_fn
        with context_parallel(cp_mesh, buffers=[], buffer_seq_dims=[]):
            o_loc = fn(q_loc, k_loc, v_loc)
        o_loc.backward(do_loc)

        c_o = _cosine_f64(o_loc, _zz_slice(o_ref.detach()))
        c_dq = _cosine_f64(q_loc.grad, _zz_slice(q_full.grad.detach()))
        c_dk = _cosine_f64(k_loc.grad, _zz_slice(k_full.grad.detach()))
        c_dv = _cosine_f64(v_loc.grad, _zz_slice(v_full.grad.detach()))

        # Also verify regional blk.compile() on a tiny LlamaBlock inside context_parallel
        if c_o >= 0.999 and min(c_dq, c_dk, c_dv) >= 0.998:
            if key:
                tiny_cfg = {"dim": 256, "heads": 4, "kv_heads": 2, "ffn": 512, "eps": 1e-5}
                tiny_blk = LlamaBlock(tiny_cfg, dev, attn_mode="exp_cp_sdpa")
                with torch.no_grad():
                    tiny_blk.attn_norm.fill_(1.0)
                    tiny_blk.ffn_norm.fill_(1.0)
                    tiny_blk.w_qkv.uniform_(-0.02, 0.02)
                    tiny_blk.w_o.uniform_(-0.02, 0.02)
                    tiny_blk.w_gu.uniform_(-0.02, 0.02)
                    tiny_blk.w_down.uniform_(-0.02, 0.02)
                tiny_blk.compile(fullgraph=False)
                x_t = torch.randn((2 * c, 256), device=dev, dtype=torch.float32, requires_grad=True)
                cos_t = torch.ones((1, 1, 2 * c, 32), device=dev, dtype=torch.float32)
                sin_t = torch.zeros((1, 1, 2 * c, 32), device=dev, dtype=torch.float32)
                with context_parallel(cp_mesh, buffers=[], buffer_seq_dims=[]):
                    y_t = tiny_blk(x_t, cos_t, sin_t, 1, c)
                y_t.sum().backward()
                assert torch.isfinite(y_t).all() and x_t.grad is not None and torch.isfinite(x_t.grad).all()
                del tiny_blk, x_t, cos_t, sin_t, y_t
            local_ok = 1
            reason = f"verified_p2p_zigzag_gqa(compile={key},o={c_o:.5f},dq={c_dq:.5f},dk={c_dk:.5f},dv={c_dv:.5f})"
        else:
            reason = f"parity_mismatch(o={c_o:.5f},dq={c_dq:.5f},dk={c_dk:.5f},dv={c_dv:.5f})"
    except Exception as exc:
        reason = f"unavailable({type(exc).__name__}: {exc})"

    # Reset Dynamo caches created by the tiny probe shape
    try:
        torch._dynamo.reset()
    except Exception:
        pass

    verdict = torch.tensor([local_ok], device=dev, dtype=torch.int32)
    dist.all_reduce(verdict, op=dist.ReduceOp.MIN)
    all_ok = int(verdict.item()) == 1
    final_mesh = cp_mesh if all_ok else None
    final_reason = reason if all_ok else f"fallback_to_zigzag_ring:{reason}"
    _EXP_CP_CACHE[key] = (all_ok, final_mesh, final_reason)
    if rank == 0:
        print(f"  PT_CP_PROBE compile={key} experimental_cp={all_ok} reason={final_reason}", flush=True)
    return _EXP_CP_CACHE[key]


# ---------------------------------------------------------------------------
# Sequence-Sharded Chunked Cross-Entropy Linear (Matches cp_train_8gpu.aln)
# ---------------------------------------------------------------------------


class ChunkedCrossEntropyLinear(torch.autograd.Function if nn is not None else object):
    """Fused chunked LM-head linear + Cross-Entropy fwd+bwd bounding logits VRAM to O(ce_chunk * V)."""

    @staticmethod
    def forward(
        ctx: Any,
        hf: "torch.Tensor",
        lm_weight: "torch.Tensor",
        targets: "torch.Tensor",
        ce_chunk: int,
    ) -> "torch.Tensor":
        """Computes mean CE loss and chunked (d_hf, d_lm_weight) in one forward matmul pass."""
        m_loc = hf.shape[0]
        inv_m = 1.0 / float(m_loc)
        w_bf16 = lm_weight.to(torch.bfloat16)
        need_hf_grad = bool(ctx.needs_input_grad[0])
        need_w_grad = bool(ctx.needs_input_grad[1])
        need_grad = need_hf_grad or need_w_grad

        dhf = torch.empty_like(hf) if need_hf_grad else None
        dw_acc = torch.zeros_like(lm_weight, dtype=torch.float32) if need_w_grad else None
        nll_sum = torch.zeros((), device=hf.device, dtype=torch.float32)

        for r0 in range(0, m_loc, ce_chunk):
            r1 = min(r0 + ce_chunk, m_loc)
            n_rows = r1 - r0
            hf_c = hf[r0:r1]
            tgt_c = targets[r0:r1].long()
            logits = F.linear(hf_c, w_bf16)
            log_probs = F.log_softmax(logits.float(), dim=-1)
            del logits
            row_idx = torch.arange(n_rows, device=hf.device)
            nll_sum = nll_sum - log_probs[row_idx, tgt_c].sum()
            if need_grad:
                probs = log_probs.exp_()
                probs[row_idx, tgt_c] -= 1.0
                dlogits = probs.mul_(inv_m).to(torch.bfloat16)
                del probs
                if dhf is not None:
                    dhf[r0:r1] = torch.matmul(dlogits, w_bf16)
                if dw_acc is not None:
                    dw_acc.add_(torch.matmul(dlogits.t(), hf_c).float())
                del dlogits
            else:
                del log_probs

        loss = nll_sum * inv_m
        ctx.need_hf_grad = need_hf_grad
        ctx.need_w_grad = need_w_grad
        ctx.save_for_backward(
            dhf if dhf is not None else torch.empty(0, device=hf.device),
            dw_acc if dw_acc is not None else torch.empty(0, device=hf.device),
        )
        return loss

    @staticmethod
    def backward(ctx: Any, grad_output: "torch.Tensor") -> Tuple[Any, Any, None, None]:
        """Scales precomputed chunked LM-head gradients by upstream scalar grad_output."""
        dhf, dw_acc = ctx.saved_tensors
        g_hf = (dhf * grad_output.to(dhf.dtype)) if ctx.need_hf_grad else None
        g_w = (dw_acc * grad_output.float()) if ctx.need_w_grad else None
        return g_hf, g_w, None, None


# ---------------------------------------------------------------------------
# Llama Transformer Blocks & Full Model (DP=4, Experimental CP=4, Zig-Zag Ring CP=4)
# ---------------------------------------------------------------------------


class LlamaBlock(nn.Module if nn is not None else object):
    """Single Llama-3 transformer block matching lib/ml/cp_train_8gpu.aln exactly.

    Supports three attention modes sharing the exact same FP32 master parameter layout:
      - `dp_sdpa`         : CP=1 contiguous causal GQA SDPA (regionally compiled via blk.compile())
      - `exp_cp_sdpa`     : CP=4 PyTorch experimental `context_parallel` P2P ring (regionally compiled)
      - `zigzag_ring_fa2` : CP=4 double-buffered async P2P `ZigZagRingFlashAttn` + compiled pre/post regions
    """

    def __init__(
        self,
        cfg: Dict[str, Any],
        device: "torch.device",
        attn_mode: str,
        pre_fn: Optional[Callable[..., Any]] = None,
        post_fn: Optional[Callable[..., Any]] = None,
        merge_fn: Optional[Callable[..., Any]] = None,
        ring_backend: Optional[_AttnBlockBackend] = None,
    ) -> None:
        super().__init__()
        d = int(cfg["dim"])
        h = int(cfg["heads"])
        kv = int(cfg["kv_heads"])
        ff = int(cfg["ffn"])
        dh = d // h
        self.d, self.h, self.kv, self.dh, self.ff = d, h, kv, dh, ff
        self.eps = float(cfg["eps"])
        self.q_dim = h * dh
        self.kv_dim = kv * dh
        self.scale = 1.0 / math.sqrt(float(dh))
        self.attn_mode = attn_mode
        self._pre_fn = pre_fn if pre_fn is not None else _pre_attn_zigzag_region
        self._post_fn = post_fn if post_fn is not None else _post_attn_zigzag_region
        self._merge_fn = merge_fn if merge_fn is not None else _online_merge_fn
        self._ring_backend = ring_backend

        # FP32 master weights matching cp_train_8gpu.aln::CpBuf
        self.attn_norm = nn.Parameter(torch.empty(d, device=device, dtype=torch.float32))
        self.ffn_norm = nn.Parameter(torch.empty(d, device=device, dtype=torch.float32))
        self.w_qkv = nn.Parameter(torch.empty(self.q_dim + 2 * self.kv_dim, d, device=device, dtype=torch.float32))
        self.w_o = nn.Parameter(torch.empty(d, self.q_dim, device=device, dtype=torch.float32))
        self.w_gu = nn.Parameter(torch.empty(2 * ff, d, device=device, dtype=torch.float32))
        self.w_down = nn.Parameter(torch.empty(d, ff, device=device, dtype=torch.float32))

    def _forward_sdpa(
        self,
        x: "torch.Tensor",
        cos: "torch.Tensor",
        sin: "torch.Tensor",
        bm: int,
        c: int,
    ) -> "torch.Tensor":
        """Forward for DP=4 (`cp=1`) or PyTorch experimental `context_parallel` over [2, bm, c, D] rows."""
        s_loc = 2 * c
        h1 = F.rms_norm(x, (self.d,), self.attn_norm.to(torch.bfloat16).float(), self.eps).to(torch.bfloat16)
        qkv = F.linear(h1, self.w_qkv.to(torch.bfloat16))
        if bm > 1:
            qkv = qkv.view(2, bm, c, -1).transpose(0, 1).reshape(bm, s_loc, -1)
        else:
            qkv = qkv.view(1, s_loc, -1)
        q, k, v = qkv.split((self.q_dim, self.kv_dim, self.kv_dim), dim=-1)
        q = q.view(bm, s_loc, self.h, self.dh).transpose(1, 2)
        k = k.view(bm, s_loc, self.kv, self.dh).transpose(1, 2)
        v = v.view(bm, s_loc, self.kv, self.dh).transpose(1, 2)
        q = _apply_rope_neox(q, cos, sin)
        k = _apply_rope_neox(k, cos, sin)
        att = F.scaled_dot_product_attention(
            q, k, v, is_causal=True, enable_gqa=(self.h != self.kv), scale=self.scale
        )
        om = att.transpose(1, 2).contiguous()
        if bm > 1:
            om = om.view(bm, 2, c, self.q_dim).transpose(0, 1).contiguous().view(bm * s_loc, self.q_dim)
        else:
            om = om.view(s_loc, self.q_dim)
        ao = F.linear(om, self.w_o.to(torch.bfloat16))
        x1 = x + ao.float()
        h2 = F.rms_norm(x1, (self.d,), self.ffn_norm.to(torch.bfloat16).float(), self.eps).to(torch.bfloat16)
        gu = F.linear(h2, self.w_gu.to(torch.bfloat16))
        g, u = gu.chunk(2, dim=-1)
        act = (F.silu(g.float()) * u.float()).to(torch.bfloat16)
        mo = F.linear(act, self.w_down.to(torch.bfloat16))
        return x1 + mo.float()

    def forward(
        self,
        x: "torch.Tensor",
        cos0: "torch.Tensor",
        sin0: "torch.Tensor",
        bm: int,
        c: int,
        cos1: Optional["torch.Tensor"] = None,
        sin1: Optional["torch.Tensor"] = None,
        cp_group: Any = None,
        cp_ranks: Sequence[int] = (0,),
        cpr: int = 0,
    ) -> "torch.Tensor":
        """Executes one Llama transformer layer in [2*bm*c, D] chunk-major Zig-Zag layout."""
        if self.attn_mode in ("dp_sdpa", "exp_cp_sdpa"):
            return self._forward_sdpa(x, cos0, sin0, bm, c)
        assert cos1 is not None and sin1 is not None
        q0, q1, k0, k1, v0, v1 = self._pre_fn(
            x, self.attn_norm, self.w_qkv, cos0, sin0, cos1, sin1,
            bm, c, self.h, self.kv, self.dh, self.eps,
        )
        o0, o1 = ZigZagRingFlashAttn.apply(
            q0, q1, k0, k1, v0, v1,
            cp_group, cp_ranks, cpr, self.scale, self._ring_backend, self._merge_fn,
        )
        return self._post_fn(
            x, o0, o1, self.w_o, self.ffn_norm, self.w_gu, self.w_down,
            bm * c, self.q_dim, self.eps,
        )


class LlamaTrainModel(nn.Module if nn is not None else object):
    """Full Llama training model matching lib/ml/cp_train_8gpu.aln (emb + L blocks + head)."""

    def __init__(
        self,
        cfg: Dict[str, Any],
        device: "torch.device",
        attn_mode: str,
        use_regional_compile: bool,
        cp_mesh: Any = None,
        ring_backend: Optional[_AttnBlockBackend] = None,
        use_selective_ac: bool = False,
    ) -> None:
        super().__init__()
        self.cfg = dict(cfg)
        self.attn_mode = attn_mode
        self.cp_mesh = cp_mesh
        self.use_selective_ac = use_selective_ac
        d = int(cfg["dim"])
        v = int(cfg["vocab"])
        dh = d // int(cfg["heads"])
        nl = int(cfg["layers"])

        self.embed = nn.Parameter(torch.empty(v, d, device=device, dtype=torch.float32))
        self.final_norm = nn.Parameter(torch.empty(d, device=device, dtype=torch.float32))
        self.lm_head = nn.Parameter(torch.empty(v, d, device=device, dtype=torch.float32))

        pre_fn: Callable[..., Any] = _pre_attn_zigzag_region
        post_fn: Callable[..., Any] = _post_attn_zigzag_region
        merge_fn: Callable[..., Any] = _online_merge_fn
        self.compile_desc = "eager"

        if use_regional_compile and attn_mode == "zigzag_ring_fa2":
            pre_fn = torch.compile(_pre_attn_zigzag_region, fullgraph=True)
            post_fn = torch.compile(_post_attn_zigzag_region, fullgraph=True)
            merge_fn = torch.compile(_online_merge_fn, fullgraph=True)
            self.compile_desc = "regional_torch_compile_subblock"

        self.layers = nn.ModuleList([
            LlamaBlock(
                cfg,
                device,
                attn_mode=attn_mode,
                pre_fn=pre_fn,
                post_fn=post_fn,
                merge_fn=merge_fn,
                ring_backend=ring_backend,
            )
            for _ in range(nl)
        ])

        if use_regional_compile and attn_mode in ("dp_sdpa", "exp_cp_sdpa"):
            # True regional compilation: compile each identical transformer block individually
            # so TorchInductor compiles one block FX graph and reuses it across all L layers.
            fullgraph = (attn_mode == "dp_sdpa")
            for blk in self.layers:
                blk.compile(fullgraph=fullgraph)
            self.compile_desc = (
                "regional_torch_compile_block_fullgraph"
                if fullgraph
                else "regional_torch_compile_block"
            )

        half = dh // 2
        inv_freq = 1.0 / (
            float(cfg["theta"]) ** (torch.arange(0, half, device=device, dtype=torch.float32) / float(half))
        )
        self.register_buffer("inv_freq", inv_freq, persistent=False)
        self._rope_cache: Dict[Tuple[int, int], Tuple["torch.Tensor", "torch.Tensor"]] = {}

    def _rope_slice(self, off: int, c: int) -> Tuple["torch.Tensor", "torch.Tensor"]:
        """Returns cached FP32 (cos, sin) of shape [1, 1, c, dh/2] for global position offset off."""
        key = (off, c)
        cached = self._rope_cache.get(key)
        if cached is not None:
            return cached
        pos = torch.arange(off, off + c, device=self.inv_freq.device, dtype=torch.float32)
        freqs = torch.outer(pos, self.inv_freq)
        val = (freqs.cos().view(1, 1, c, -1), freqs.sin().view(1, 1, c, -1))
        self._rope_cache[key] = val
        return val

    def forward(
        self,
        ids: "torch.Tensor",
        tgts: "torch.Tensor",
        bm: int,
        c: int,
        off0: int,
        off1: int,
        cp_group: Any = None,
        cp_ranks: Sequence[int] = (0,),
        cpr: int = 0,
    ) -> "torch.Tensor":
        """Runs full forward through embedding, L layers, final RMSNorm, and chunked CE."""
        x = F.embedding(ids, self.embed.to(torch.bfloat16)).float()
        cos0, sin0 = self._rope_slice(off0, c)
        cos1, sin1 = self._rope_slice(off1, c)
        cos_cat: Optional["torch.Tensor"] = None
        sin_cat: Optional["torch.Tensor"] = None
        if self.attn_mode in ("dp_sdpa", "exp_cp_sdpa"):
            cos_cat = torch.cat((cos0, cos1), dim=2)
            sin_cat = torch.cat((sin0, sin1), dim=2)

        cm: Any = contextlib.nullcontext()
        if self.attn_mode == "exp_cp_sdpa":
            from torch.distributed.tensor.experimental import context_parallel
            from torch.distributed.tensor.experimental._attention import set_rotate_method

            set_rotate_method("p2p")
            cm = context_parallel(self.cp_mesh, buffers=[], buffer_seq_dims=[])

        with cm:
            for blk in self.layers:
                if self.attn_mode in ("dp_sdpa", "exp_cp_sdpa"):
                    assert cos_cat is not None and sin_cat is not None
                    if self.use_selective_ac and self.attn_mode == "dp_sdpa":
                        x = torch.utils.checkpoint.checkpoint(
                            blk, x, cos_cat, sin_cat, bm, c, use_reentrant=False,
                        )
                    else:
                        x = blk(x, cos_cat, sin_cat, bm, c)
                else:
                    x = blk(x, cos0, sin0, bm, c, cos1, sin1, cp_group, cp_ranks, cpr)

        hf = F.rms_norm(
            x, (self.cfg["dim"],), self.final_norm.to(torch.bfloat16).float(), float(self.cfg["eps"])
        ).to(torch.bfloat16)
        ce_chunk = _pick_ce_chunk(hf.shape[0], CE_CHUNK_CAP)
        return ChunkedCrossEntropyLinear.apply(hf, self.lm_head, tgts, ce_chunk)


# ---------------------------------------------------------------------------
# Deterministic Initialization & Alien Master-Param Loader (2L Parity)
# ---------------------------------------------------------------------------


@torch.no_grad() if torch is not None else (lambda f: f)
def init_model_pt_init_(model: LlamaTrainModel, seed: int = TRAIN_SEED) -> None:
    """Initializes every parameter in model bit-identically to cp_train_8gpu.aln::make-bufs!."""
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


def _read_f32_bin(path: str, expected_elems: int) -> "torch.Tensor":
    """Reads raw little-endian FP32 binary file into a CPU torch.float32 tensor."""
    with open(path, "rb") as f:
        raw = f.read()
    expected_bytes = expected_elems * 4
    if len(raw) != expected_bytes:
        raise ValueError(f"{path}: got {len(raw)} bytes, expected {expected_bytes} ({expected_elems} f32)")
    arr = array.array("f")
    arr.frombytes(raw)
    if sys.byteorder != "little":
        arr.byteswap()
    return torch.tensor(arr, dtype=torch.float32)


@torch.no_grad() if torch is not None else (lambda f: f)
def load_alien_parity_params_(
    model: LlamaTrainModel,
    parity_dir: Optional[str],
    rank: int,
    dev: "torch.device",
) -> Tuple[bool, float]:
    """Loads Alien's dumped raw f32 master buffers (p0_emb/p1_l0/p2_l1/p3_head) if present.

    Broadcasts loaded params from rank 0 to all ranks and returns (loaded, max_diff_vs_pt_init).
    """
    nl = int(model.cfg["layers"])
    dm = _cp_buffer_dims(model.cfg)
    has_files = 0
    max_diff = 0.0

    if rank == 0 and parity_dir:
        paths = [os.path.join(parity_dir, "p0_emb.bin")]
        for l_idx in range(nl):
            paths.append(os.path.join(parity_dir, f"p{l_idx + 1}_l{l_idx}.bin"))
        paths.append(os.path.join(parity_dir, f"p{nl + 1}_head.bin"))
        if all(os.path.isfile(p) for p in paths):
            has_files = 1

    flag = torch.tensor([has_files], device=dev, dtype=torch.int32)
    dist.broadcast(flag, src=0)
    loaded = int(flag.item()) == 1
    if not loaded:
        return False, 0.0

    def _copy_and_diff(param: "torch.nn.Parameter", src_cpu: "torch.Tensor") -> float:
        src = src_cpu.to(device=dev, dtype=torch.float32).reshape_as(param)
        d_val = float((param.data - src).abs().max().item())
        param.data.copy_(src)
        return d_val

    if rank == 0 and parity_dir:
        d, v, ff = dm["d"], dm["v"], dm["ff"]
        qkv_dim, hd = dm["qkv_dim"], dm["hd"]
        b_emb = _read_f32_bin(os.path.join(parity_dir, "p0_emb.bin"), dm["n_emb"])
        max_diff = max(max_diff, _copy_and_diff(model.embed, b_emb[: v * d]))

        for l_idx, blk in enumerate(model.layers):
            bl = _read_f32_bin(os.path.join(parity_dir, f"p{l_idx + 1}_l{l_idx}.bin"), dm["n_layer"])
            max_diff = max(max_diff, _copy_and_diff(blk.attn_norm, bl[0:d]))
            max_diff = max(max_diff, _copy_and_diff(blk.ffn_norm, bl[d : 2 * d]))
            oq, oo, o1, o2 = dm["o_qkv"], dm["o_o"], dm["o_w1"], dm["o_w2"]
            max_diff = max(max_diff, _copy_and_diff(blk.w_qkv, bl[oq : oq + qkv_dim * d]))
            max_diff = max(max_diff, _copy_and_diff(blk.w_o, bl[oo : oo + d * hd]))
            max_diff = max(max_diff, _copy_and_diff(blk.w_gu, bl[o1 : o1 + 2 * ff * d]))
            max_diff = max(max_diff, _copy_and_diff(blk.w_down, bl[o2 : o2 + d * ff]))

        bh = _read_f32_bin(os.path.join(parity_dir, f"p{nl + 1}_head.bin"), dm["n_head"])
        max_diff = max(max_diff, _copy_and_diff(model.final_norm, bh[0:d]))
        olm = dm["o_lm"]
        max_diff = max(max_diff, _copy_and_diff(model.lm_head, bh[olm : olm + v * d]))

    for p in model.parameters():
        dist.broadcast(p.data, src=0)
    return True, max_diff


# ---------------------------------------------------------------------------
# Gradient Synchronization & Optimizer Step
# ---------------------------------------------------------------------------


@torch.no_grad() if torch is not None else (lambda f: f)
def _sync_grads_bf16_coalesced(
    params: Sequence["torch.nn.Parameter"],
    group: Any = None,
    bucket_elems: int = 128 * 1024 * 1024,
) -> None:
    """Coalesced BF16 AVG AllReduce matching cp_train_8gpu.aln::ar-bufs-go! without P2P deadlock."""
    grads = [p.grad for p in params if p.grad is not None]
    if not grads:
        return
    bucket: List["torch.Tensor"] = []
    cur = 0

    def _flush() -> None:
        nonlocal bucket, cur
        if not bucket:
            return
        flat = torch.cat([g.to(torch.bfloat16).reshape(-1) for g in bucket], dim=0)
        dist.all_reduce(flat, op=dist.ReduceOp.AVG, group=group)
        off = 0
        for g in bucket:
            n = g.numel()
            g.copy_(flat[off : off + n].view_as(g))
            off += n
        bucket = []
        cur = 0

    for g in grads:
        n = g.numel()
        if bucket and cur + n > bucket_elems:
            _flush()
        bucket.append(g)
        cur += n
    _flush()


_ADAMW_IMPL_CACHE: Dict[str, Any] = {}


def _make_optimizer(params: Sequence["torch.nn.Parameter"], impl: str = "foreach") -> "torch.optim.AdamW":
    """Creates decoupled AdamW matching lib/ml/cp_train_8gpu.aln, with the fastest measured PyTorch implementation."""
    assert impl in ("fused", "foreach"), impl
    return torch.optim.AdamW(
        params,
        lr=OPT_LR,
        betas=(OPT_BETA1, OPT_BETA2),
        eps=OPT_EPS,
        weight_decay=OPT_WD,
        fused=(impl == "fused"),
        foreach=(impl == "foreach"),
    )


def _select_adamw_impl(dev: "torch.device") -> Tuple[str, Dict[str, float]]:
    """Picks the faster PyTorch AdamW (fused vs foreach) once, identically on every rank.

    Both implementations apply the same decoupled-weight-decay update, but their speed depends on the
    PyTorch/CUDA build and GPU (on the sm_103 nightly the fused kernel measured about 3x slower than
    foreach), so the baseline uses best-of rather than a fixed choice. Each rank times both on a 0.25B
    parameter fp32 set (same shapes as one wide layer stack), the per-impl MAX over ranks decides.
    """
    if "choice" in _ADAMW_IMPL_CACHE:
        return _ADAMW_IMPL_CACHE["choice"]
    n_tensors, rows, cols = 8, 4096, 7680  # 8 x 31.5M = 0.25B fp32 params
    ps = [torch.nn.Parameter(torch.randn(rows, cols, device=dev, dtype=torch.float32) * 0.02) for _ in range(n_tensors)]
    for p in ps:
        p.grad = torch.randn_like(p) * 0.01
    ms: Dict[str, float] = {}
    for impl in ("fused", "foreach"):
        o = _make_optimizer(ps, impl)
        for _ in range(2):
            o.step()
        torch.cuda.synchronize(dev)
        e0, e1 = torch.cuda.Event(enable_timing=True), torch.cuda.Event(enable_timing=True)
        e0.record()
        for _ in range(4):
            o.step()
        e1.record()
        torch.cuda.synchronize(dev)
        ms[impl] = e0.elapsed_time(e1) / 4.0
        del o
    t = torch.tensor([ms["fused"], ms["foreach"]], device=dev, dtype=torch.float32)
    dist.all_reduce(t, op=dist.ReduceOp.MAX)
    probe = {"fused_ms_per_step": _r4(float(t[0].item())), "foreach_ms_per_step": _r4(float(t[1].item())), "params_b": 0.252}
    impl = "fused" if probe["fused_ms_per_step"] < probe["foreach_ms_per_step"] else "foreach"
    del ps
    torch.cuda.empty_cache()
    _ADAMW_IMPL_CACHE["choice"] = (impl, probe)
    return impl, probe


def _run_step(
    run_mod: "torch.nn.Module",
    raw_model: LlamaTrainModel,
    params: List["torch.nn.Parameter"],
    opt: "torch.optim.AdamW",
    ids: "torch.Tensor",
    tgts: "torch.Tensor",
    bm: int,
    c: int,
    off0: int,
    off1: int,
    cp_group: Any,
    cp_ranks: Sequence[int],
    cpr: int,
    use_ddp: bool,
    sync_metrics: bool = True,
) -> Tuple[Any, Any]:
    """Runs one full fwd + bwd + grad-sync + L2 clip(1.0) + fused AdamW step.

    With `sync_metrics=True` (warmup and parity) returns host floats `(loss, gnorm)`, loss averaged over ranks.
    With `sync_metrics=False` (timed loops) there is no device-to-host sync and no extra loss collective:
    it returns the rank-local loss and the clipped-gradient norm as device tensors, to be read once per trial
    by `_read_metrics`, exactly like Alien's `cp-run-n!` which only syncs the stream after the last step.
    """
    opt.zero_grad(set_to_none=True)
    loss = run_mod(ids, tgts, bm, c, off0, off1, cp_group, cp_ranks, cpr)
    loss.backward()
    if not use_ddp:
        _sync_grads_bf16_coalesced(params, group=dist.group.WORLD)
    gnorm_t = torch.nn.utils.clip_grad_norm_(params, OPT_CLIP)
    opt.step()
    lt = loss.detach().float().reshape(1)
    if not sync_metrics:
        return lt, gnorm_t.detach()
    return _read_metrics(lt, gnorm_t)


def _read_metrics(lt: "torch.Tensor", gnorm_t: "torch.Tensor") -> Tuple[float, float]:
    """Averages the rank-local loss over the world and reads loss and grad-norm to the host (once)."""
    lt = lt.clone()
    dist.all_reduce(lt, op=dist.ReduceOp.AVG)
    return float(lt.item()), float(gnorm_t.item())


def _phase_probe(
    run_mod: "torch.nn.Module",
    params: List["torch.nn.Parameter"],
    opt: "torch.optim.AdamW",
    ids: "torch.Tensor",
    tgts: "torch.Tensor",
    bm: int,
    c: int,
    off0: int,
    off1: int,
    cp_group: Any,
    cp_ranks: Sequence[int],
    cpr: int,
    use_ddp: bool,
) -> Dict[str, float]:
    """Times one extra untimed step per phase with CUDA events (after all reported metrics are taken).

    `backward` includes the overlapped DDP gradient all-reduce when `use_ddp`; `grad_sync` is the
    post-backward coalesced all-reduce used for CP=4. `clip` is the global-norm clip and `adamw` the optimizer step.
    """
    ev = [torch.cuda.Event(enable_timing=True) for _ in range(6)]
    opt.zero_grad(set_to_none=True)
    ev[0].record()
    loss = run_mod(ids, tgts, bm, c, off0, off1, cp_group, cp_ranks, cpr)
    ev[1].record()
    loss.backward()
    ev[2].record()
    if not use_ddp:
        _sync_grads_bf16_coalesced(params, group=dist.group.WORLD)
    ev[3].record()
    torch.nn.utils.clip_grad_norm_(params, OPT_CLIP)
    ev[4].record()
    opt.step()
    ev[5].record()
    torch.cuda.synchronize()
    names = ("forward", "backward", "grad_sync", "clip", "adamw")
    return {n: _r4(ev[i].elapsed_time(ev[i + 1])) for i, n in enumerate(names)}


def _configure_cuda_strict(dev: "torch.device") -> None:
    """Enforces strict allow_tf32=False and verifies world=4 NCCL PG is already initialized."""
    assert torch is not None and dist is not None, "PyTorch is required for CUDA training"
    assert dist.is_initialized(), "NCCL process group (world=4) must already be initialized by caller"
    world = dist.get_world_size()
    assert world == 4, f"Expected NCCL world_size=4, got {world}"
    torch.cuda.set_device(dev)
    torch.backends.cuda.matmul.allow_tf32 = False
    torch.backends.cudnn.allow_tf32 = False


# ---------------------------------------------------------------------------
# Public Interface: run_train(rank, dev) & run_train_parity(rank, dev, parity_dir)
# ---------------------------------------------------------------------------


def _bench_one_cell(
    rank: int,
    dev: "torch.device",
    spec: Tuple[str, int, int, int, int, int, int],
    use_compile: bool,
    exp_cp_ok: bool,
    exp_cp_mesh: Any,
) -> Dict[str, Any]:
    """Benchmarks one 4-GPU training cell matching bench_msl_4xgb300_blackwell_oss.aln."""
    lbl, nl, cp_d, dp_d, b_glob, sl, steps = spec
    world = 4
    cpr = rank % cp_d
    dpr = rank // cp_d
    bm = b_glob // dp_d
    b0 = dpr * bm
    c = sl // (2 * cp_d)
    off0 = cpr * c
    off1 = (2 * cp_d - 1 - cpr) * c
    cp_ranks = list(range(world)) if cp_d == world else [rank]
    cp_group = dist.group.WORLD if cp_d == world else None

    cfg = dict(TRAIN_BASE_CFG)
    cfg["layers"] = nl

    gc.collect()
    torch.cuda.empty_cache()
    torch.cuda.synchronize(dev)
    dist.barrier()
    try:
        torch._dynamo.reset()
    except Exception:
        pass
    torch.cuda.reset_peak_memory_stats(dev)
    v0 = float(torch.cuda.memory_allocated(dev)) / GIB

    ring_backend: Optional[_AttnBlockBackend] = None
    if cp_d == 1:
        attn_mode = "dp_sdpa"
    elif exp_cp_ok and exp_cp_mesh is not None:
        attn_mode = "exp_cp_sdpa"
    else:
        attn_mode = "zigzag_ring_fa2"
        ring_backend = _select_ring_attn_backend(dev)

    # B300 has 288 GiB HBM3e; only turn on DP activation checkpointing if GPU has < 180 GiB
    total_gib = float(torch.cuda.get_device_properties(dev).total_memory) / GIB
    use_ac = (total_gib < 180.0) and (cp_d == 1)

    if not use_compile:
        raise RuntimeError(
            "run_train requires regional torch.compile (Triton unavailable or TORCH_COMPILE_DISABLE=1)"
        )

    model = LlamaTrainModel(
        cfg,
        device=dev,
        attn_mode=attn_mode,
        use_regional_compile=True,
        cp_mesh=exp_cp_mesh if attn_mode == "exp_cp_sdpa" else None,
        ring_backend=ring_backend,
        use_selective_ac=use_ac,
    )
    if model.compile_desc == "eager":
        raise RuntimeError(f"run_train failed closed: regional torch.compile not active for {lbl}")
    init_model_pt_init_(model, seed=TRAIN_SEED)
    params = list(model.parameters())

    # Use DDP + BF16 comm hook for DP=4 (zero P2P conflict, full backward overlap);
    # use post-backward coalesced BF16 AVG AllReduce for CP=4 (deadlock-free with KV ring P2P).
    use_ddp = False
    run_mod: nn.Module = model
    if cp_d == 1 and dp_d == world:
        try:
            from torch.distributed.algorithms.ddp_comm_hooks.default_hooks import bf16_compress_hook
            from torch.nn.parallel import DistributedDataParallel as DDP

            dev_idx = dev.index if dev.index is not None else rank
            ddp_mod = DDP(model, device_ids=[dev_idx], broadcast_buffers=False, bucket_cap_mb=256)
            ddp_mod.register_comm_hook(state=None, hook=bf16_compress_hook)
            run_mod = ddp_mod
            use_ddp = True
        except Exception:
            run_mod = model
            use_ddp = False

    adamw_impl, adamw_probe = _select_adamw_impl(dev)
    opt = _make_optimizer(params, adamw_impl)

    # Warmup: 2 steps (step 0, 1) matching Alien's `(_w (cp-run-n! eng 0 2))` and warming torch.compile
    loss0 = 0.0
    gnorm = 0.0
    for st in range(2):
        ids, tgts = make_zigzag_tokens(TRAIN_SEED, st, b0, bm, sl, cp_d, cpr, cfg["vocab"], dev)
        loss0, gnorm = _run_step(
            run_mod, model, params, opt, ids, tgts, bm, c, off0, off1, cp_group, cp_ranks, cpr, use_ddp
        )
    torch.cuda.synchronize(dev)
    dist.barrier()

    # 3 measured trials of `steps` steps each, advancing step index identically to Alien.
    # No device-to-host sync or loss collective inside the timed region: loss and grad norm stay on the
    # GPU and are read once after each trial (like Alien's cp-run-n!, which syncs the stream once at the end).
    reps_ms: List[float] = []
    step_idx = 2
    loss1 = loss0
    for _ in range(3):
        torch.cuda.synchronize(dev)
        dist.barrier()
        t0 = time.perf_counter()
        last_loss: Any = None
        last_gnorm: Any = None
        for _ in range(steps):
            ids, tgts = make_zigzag_tokens(TRAIN_SEED, step_idx, b0, bm, sl, cp_d, cpr, cfg["vocab"], dev)
            last_loss, last_gnorm = _run_step(
                run_mod, model, params, opt, ids, tgts, bm, c, off0, off1, cp_group, cp_ranks, cpr, use_ddp,
                sync_metrics=False,
            )
            step_idx += 1
        torch.cuda.synchronize(dev)
        reps_ms.append((time.perf_counter() - t0) * 1000.0 / float(steps))
        loss1, gnorm = _read_metrics(last_loss, last_gnorm)
        dist.barrier()

    if not (math.isfinite(loss0) and math.isfinite(loss1) and math.isfinite(gnorm)):
        raise RuntimeError(f"Non-finite PyTorch train metric in {lbl}: loss0={loss0} loss1={loss1} gnorm={gnorm}")

    pk_t = torch.tensor([float(torch.cuda.max_memory_allocated(dev)) / GIB], device=dev, dtype=torch.float32)
    dist.all_reduce(pk_t, op=dist.ReduceOp.MAX)
    vpk = float(pk_t.item())
    probe: Dict[str, Any]
    try:
        pids, ptgts = make_zigzag_tokens(TRAIN_SEED, step_idx, b0, bm, sl, cp_d, cpr, cfg["vocab"], dev)
        probe = _phase_probe(run_mod, params, opt, pids, ptgts, bm, c, off0, off1, cp_group, cp_ranks, cpr, use_ddp)
    except Exception as exc:  # diagnostic only; reported, never scored
        probe = {"error": f"{type(exc).__name__}: {str(exc)[:160]}"}
    med = _med3(reps_ms)
    tps = (float(b_glob * sl) * 1000.0) / med

    backend_tag = attn_mode if ring_backend is None else f"{attn_mode}:{ring_backend.name}"
    rec = {
        "ms_per_step": _r4(med),
        "reps_ms": [_r4(x) for x in reps_ms],
        "tok_per_s": _r4(tps),
        "layers": nl,
        "seq_len": sl,
        "cp": cp_d,
        "dp": dp_d,
        "loss0": _r4(loss0),
        "loss1": _r4(loss1),
        "grad_norm": _r4(gnorm),
        "vram_peak_gib": _r4(vpk),
        "vram_delta_gib": _r4(max(0.0, vpk - v0)),
        "compile_mode": model.compile_desc,
        "cp_backend": backend_tag,
        "grad_sync": "ddp_bf16_hook" if use_ddp else "coalesced_bf16_avg",
        "timed_loop": "no per-step host sync, loss and grad norm read once per trial",
        "adamw_impl": adamw_impl,
        "adamw_impl_probe": adamw_probe,
        "phase_ms_probe": probe,
    }

    if rank == 0:
        print(
            f"  PT_TRAIN {lbl} L={nl} ms={med:.4f} tok_s={tps:.2f} "
            f"loss={loss0:.4f}->{loss1:.4f} gnorm={gnorm:.4f} vram={vpk:.2f} GiB "
            f"[{model.compile_desc} / {backend_tag}] phase_ms={json.dumps(probe)}",
            flush=True,
        )

    del opt, run_mod, model, params
    gc.collect()
    torch.cuda.empty_cache()
    dist.barrier()
    return rec


def _normalize_cuda_dev(rank: int, dev: Any) -> "torch.device":
    """Normalizes dev argument to an explicit cuda:<idx> torch.device."""
    if isinstance(dev, int):
        return torch.device("cuda", dev)
    dev_t = torch.device(dev)
    if dev_t.type == "cuda" and dev_t.index is None:
        return torch.device("cuda", rank)
    return dev_t


def run_train(rank: int, dev: Any) -> Dict[str, Any]:
    """Runs all 4 explicit 4-GPU PyTorch training cells on an already-initialized NCCL world=4.

    Cells:
      - llama3_8b_32l_dp4_bf16_train     (32L DP=4 S=2048 B_global=4)
      - llama3_8b_16l_cp4_s32k_bf16_train (16L CP=4 S=32768 B_global=1)
      - llama3_8b_16l_cp4_s64k_bf16_train (16L CP=4 S=65536 B_global=1)
      - llama3_8b_8l_cp4_s128k_bf16_train (8L  CP=4 S=131072 B_global=1)

    Returns a per-cell dict (complete on rank 0).
    """
    dev_t = _normalize_cuda_dev(rank, dev)
    _configure_cuda_strict(dev_t)
    if not _can_torch_compile():
        raise RuntimeError(
            "run_train failed closed: regional torch.compile unavailable "
            "(triton not importable or TORCH_COMPILE_DISABLE=1)"
        )
    use_compile = True
    exp_cp_ok, exp_cp_mesh, _ = _probe_experimental_cp(rank, 4, dev_t, use_compile)

    out: Dict[str, Any] = {}
    for spec in TRAIN_CELLS:
        rec = _bench_one_cell(rank, dev_t, spec, use_compile, exp_cp_ok, exp_cp_mesh)
        if rank == 0:
            out[spec[0]] = rec
    return out


def run_train_parity(rank: int, dev: Any, parity_dir: Optional[str]) -> Dict[str, Any]:
    """Runs 2-layer CP=4 shared-weight training parity against Alien `train-parity` on world=4.

    Loads Alien's dumped master params (`p0_emb.bin`, `p1_l0.bin`, `p2_l1.bin`, `p3_head.bin`)
    from `parity_dir` when present (cross-checking against deterministic `PT_INIT`), runs
    steps 0 and 1 on the exact Zig-Zag token stream, and returns:
      `{"loss0": ..., "gnorm0": ..., "loss1": ..., "gnorm1": ...}`
    """
    dev_t = _normalize_cuda_dev(rank, dev)
    _configure_cuda_strict(dev_t)

    world = 4
    cp_d = PARITY_CP
    cpr = rank
    bm = PARITY_B_GLOBAL
    b0 = 0
    sl = PARITY_SEQ
    c = sl // (2 * cp_d)
    off0 = cpr * c
    off1 = (2 * cp_d - 1 - cpr) * c
    cp_ranks = list(range(world))
    cp_group = dist.group.WORLD

    gc.collect()
    torch.cuda.empty_cache()
    torch.cuda.synchronize(dev_t)
    dist.barrier()

    # Probe experimental CP (eager for fast, clean 2L parity) and prefer it if verified
    exp_cp_ok, exp_cp_mesh, _ = _probe_experimental_cp(rank, world, dev_t, use_compile=False)
    ring_backend: Optional[_AttnBlockBackend] = None
    if exp_cp_ok and exp_cp_mesh is not None:
        attn_mode = "exp_cp_sdpa"
    else:
        attn_mode = "zigzag_ring_fa2"
        ring_backend = _select_ring_attn_backend(dev_t)

    model = LlamaTrainModel(
        PARITY_CFG,
        device=dev_t,
        attn_mode=attn_mode,
        use_regional_compile=False,
        cp_mesh=exp_cp_mesh if attn_mode == "exp_cp_sdpa" else None,
        ring_backend=ring_backend,
        use_selective_ac=False,
    )
    init_model_pt_init_(model, seed=TRAIN_SEED)
    loaded, max_init_diff = load_alien_parity_params_(model, parity_dir, rank, dev_t)
    params = list(model.parameters())
    opt = _make_optimizer(params, "foreach")

    ids0, tgts0 = make_zigzag_tokens(TRAIN_SEED, 0, b0, bm, sl, cp_d, cpr, PARITY_CFG["vocab"], dev_t)
    loss0, gnorm0 = _run_step(
        model, model, params, opt, ids0, tgts0, bm, c, off0, off1, cp_group, cp_ranks, cpr, use_ddp=False
    )

    ids1, tgts1 = make_zigzag_tokens(TRAIN_SEED, 1, b0, bm, sl, cp_d, cpr, PARITY_CFG["vocab"], dev_t)
    loss1, gnorm1 = _run_step(
        model, model, params, opt, ids1, tgts1, bm, c, off0, off1, cp_group, cp_ranks, cpr, use_ddp=False
    )

    torch.cuda.synchronize(dev_t)
    dist.barrier()

    if not all(math.isfinite(x) for x in (loss0, gnorm0, loss1, gnorm1)):
        raise RuntimeError(
            f"Non-finite parity metrics: loss0={loss0} gnorm0={gnorm0} loss1={loss1} gnorm1={gnorm1}"
        )

    res: Dict[str, Any] = {
        "loss0": _r4(loss0),
        "gnorm0": _r4(gnorm0),
        "loss1": _r4(loss1),
        "gnorm1": _r4(gnorm1),
        "loaded_master_params": loaded,
        "init_max_abs_diff": round(float(max_init_diff), 8),
        "cp_backend": attn_mode if ring_backend is None else f"{attn_mode}:{ring_backend.name}",
    }
    if rank == 0:
        print(f"  PT_TRAIN_PARITY {json.dumps(res)}", flush=True)

    del opt, model, params
    gc.collect()
    torch.cuda.empty_cache()
    dist.barrier()
    return res


# ---------------------------------------------------------------------------
# Optional Standalone 4-GPU CLI Runner (for direct verification without main)
# ---------------------------------------------------------------------------


def _standalone_worker(rank: int, port: int, mode: str, parity_dir: str, out_json: str) -> None:
    """Initializes NCCL world=4 and invokes run_train or run_train_parity."""
    os.environ["MASTER_ADDR"] = "127.0.0.1"
    os.environ["MASTER_PORT"] = str(port)
    os.environ.setdefault("NCCL_DEBUG", "WARN")
    torch.cuda.set_device(rank)
    dev = torch.device(f"cuda:{rank}")
    dist.init_process_group("nccl", rank=rank, world_size=4)
    try:
        if mode == "train":
            res = run_train(rank, dev)
        elif mode == "parity":
            res = run_train_parity(rank, dev, parity_dir)
        else:
            raise ValueError(f"unknown mode: {mode}")
        if rank == 0 and out_json:
            with open(out_json, "w") as f:
                json.dump(res, f, indent=2)
    finally:
        dist.barrier()
        dist.destroy_process_group()


def _main() -> None:
    """Standalone CLI for 4-GPU PyTorch training or 2L parity verification."""
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--mode", choices=("train", "parity"), required=True)
    ap.add_argument("--parity-dir", default="")
    ap.add_argument("--out-json", default="")
    ap.add_argument("--port", type=int, default=29911)
    args = ap.parse_args()
    assert torch is not None and mp is not None, "PyTorch is required to run standalone CLI"
    mp.spawn(
        _standalone_worker,
        args=(args.port, args.mode, args.parity_dir, args.out_json),
        nprocs=4,
        join=True,
    )


if __name__ == "__main__":
    _main()
