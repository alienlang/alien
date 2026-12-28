#!/usr/bin/env python3
"""Persistent Strong PyTorch/Triton IPC Rival Worker for Tier P1-B Wave 2 Dual-Arch ABBA.
Directly imports frozen baseline kernels from bench_msl_{frontier_arch,gemma4_31b_nvfp4,gpt_oss_120b_mxfp4}_oss.py
for zero-sandbag fair comparison across int4pack, Triton grouped MoE, sink FA2/decode, torch.compile, and CUDAGraph.
"""
import ctypes, gc, hashlib, json, math, os, sys, time
import torch, torch.nn as nn, torch.nn.functional as F, triton, triton.language as tl
_ML_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
# The baseline kernels sit in bench/ml/ or its msl/ folder.
sys.path[:0] = [_ML_DIR, os.path.join(_ML_DIR, "msl")]
from bench_msl_frontier_arch_oss import _w4_mm
from bench_msl_gemma4_31b_nvfp4_oss import _build_e2m1_lut, _build_e4m3_lut
from bench_msl_gpt_oss_120b_mxfp4_oss import (
    _triton_add_rmsnorm, _triton_moe_combine_add, _triton_mxfp4_moe_down_decode,
    _triton_mxfp4_moe_down_grouped, _triton_mxfp4_moe_gate_up_decode,
    _triton_mxfp4_moe_gate_up_grouped, _triton_sink_attn_decode,
    _triton_sink_attn_prefill, _triton_sink_attn_reduce,
)
class _CUipcMemHandle(ctypes.Structure):
    _fields_ = [("reserved", ctypes.c_ubyte * 64)]
class _CUuuid(ctypes.Structure):
    _fields_ = [("bytes", ctypes.c_ubyte * 16)]
_LIBCUDA = ctypes.CDLL("libcuda.so.1")
_LIBCUDA.cuDeviceGetUuid.argtypes, _LIBCUDA.cuDeviceGetUuid.restype = [ctypes.POINTER(_CUuuid), ctypes.c_int], ctypes.c_int
_LIBCUDA.cuIpcOpenMemHandle_v2.argtypes, _LIBCUDA.cuIpcOpenMemHandle_v2.restype = [ctypes.POINTER(ctypes.c_uint64), _CUipcMemHandle, ctypes.c_uint], ctypes.c_int
_LIBCUDA.cuIpcCloseMemHandle.argtypes, _LIBCUDA.cuIpcCloseMemHandle.restype = [ctypes.c_uint64], ctypes.c_int
def _gpu_uuid_hex(dev_idx: int = 0) -> str:
    u = _CUuuid(); rc = _LIBCUDA.cuDeviceGetUuid(ctypes.byref(u), ctypes.c_int(dev_idx))
    if rc != 0:
        raise RuntimeError(f"cuDeviceGetUuid failed rc={rc}")
    return bytes(u.bytes).hex()
class _CudaArrayView:
    def __init__(self, ptr: int, shape: tuple, typestr: str):
        self.__cuda_array_interface__ = {"shape": tuple(shape), "typestr": typestr, "data": (int(ptr), False), "version": 3}
@triton.jit
def _triton_argmax_finite_kernel(logits_ptr, ids_ptr, sfin_ptr, step_idx, V, softcap, BLOCK_V: tl.constexpr):
    b = tl.program_id(0); row_ptr = logits_ptr + b * V
    best_v, best_i, ok = tl.full((), -3.4028235e38, tl.float32), tl.full((), 2147483647, tl.int32), tl.full((), 1, tl.int32)
    inv_cap = 1.0 / softcap if softcap > 0.0 else 0.0
    for off in range(0, V, BLOCK_V):
        cols = off + tl.arange(0, BLOCK_V); mask = cols < V
        raw = tl.load(row_ptr + cols, mask=mask, other=0.0).to(tl.float32)
        is_bad = (raw != raw) | (raw == float("inf")) | (raw == float("-inf"))
        ok = tl.where(tl.sum(tl.where(mask & is_bad, 1, 0), axis=0) > 0, 0, ok); val = raw
        if softcap > 0.0:
            e2 = tl.exp(2.0 * tl.minimum(tl.maximum(raw * inv_cap, -20.0), 20.0))
            val = softcap * ((e2 - 1.0) / (e2 + 1.0))
        val_m = tl.where(mask, val, -3.4028235e38); blk_max = tl.max(val_m, axis=0)
        blk_idx = tl.min(tl.where(mask & (val_m == blk_max), cols, 2147483647), axis=0)
        take = (blk_max > best_v) | ((blk_max == best_v) & (blk_idx < best_i))
        best_v, best_i = tl.where(take, blk_max, best_v), tl.where(take, blk_idx, best_i)
    tl.store(ids_ptr + b, best_i)
    if ok == 0:
        tl.atomic_and(sfin_ptr + step_idx, 0)
def fused_argmax_finite(logits: torch.Tensor, ids_out: torch.Tensor, sfin_buf: torch.Tensor, step_idx: int, softcap: float = 0.0):
    _triton_argmax_finite_kernel[(logits.shape[0],)](logits, ids_out, sfin_buf, step_idx, logits.shape[1], float(softcap), BLOCK_V=1024)
@triton.jit
def _triton_l2_flush_kernel(buf_ptr, n_u32, salt, BLOCK: tl.constexpr):
    offs = tl.program_id(0) * BLOCK + tl.arange(0, BLOCK)
    tl.store(buf_ptr + offs, (offs.to(tl.uint32) * 0x9E3779B9) ^ salt.to(tl.uint32), mask=offs < n_u32)
@triton.jit
def _triton_w4a16_gemv_kernel(x_ptr, qw_ptr, sc_ptr, y_ptr, M, N, K, BLOCK_K: tl.constexpr):
    row, m = tl.program_id(0), tl.program_id(1)
    if row >= N or m >= M:
        return
    k8, kg, acc = K >> 3, K >> 7, tl.zeros((), dtype=tl.float32)
    for kb in range(0, K, BLOCK_K):
        ks = kb + tl.arange(0, BLOCK_K); xv = tl.load(x_ptr + m * K + ks).to(tl.float32)
        nib = ((tl.load(qw_ptr + row * k8 + (ks >> 3)) >> ((ks & 7) << 2)) & 15).to(tl.float32) - 8.0
        acc += tl.sum(xv * nib * tl.load(sc_ptr + row * kg + (ks >> 7)).to(tl.float32), axis=0)
    tl.store(y_ptr + m * N + row, acc.to(tl.bfloat16))
@triton.jit
def _triton_w4a16_moe_gu_decode(x_ptr, qg_ptr, sg_ptr, qu_ptr, su_ptr, ids_ptr, wt_ptr, act_ptr, M, tk, I, K, in_sc, BLOCK_K: tl.constexpr):
    row, slot = tl.program_id(0), tl.program_id(1)
    if row >= I or slot >= M * tk:
        return
    m, eid, mw = slot // tk, tl.load(ids_ptr + slot).to(tl.int64), tl.load(wt_ptr + slot); k8, kg = K >> 3, K >> 7
    bq, bs = (eid * I + row) * k8, (eid * I + row) * kg
    ag, au = tl.zeros((), dtype=tl.float32), tl.zeros((), dtype=tl.float32)
    for kb in range(0, K, BLOCK_K):
        ks = kb + tl.arange(0, BLOCK_K); xv = tl.load(x_ptr + m * K + ks).to(tl.float32)
        wg = ((tl.load(qg_ptr + bq + (ks >> 3)) >> ((ks & 7) << 2)) & 15).to(tl.float32) - 8.0
        ag += tl.sum(xv * wg * tl.load(sg_ptr + bs + (ks >> 7)).to(tl.float32), axis=0)
        wu = ((tl.load(qu_ptr + bq + (ks >> 3)) >> ((ks & 7) << 2)) & 15).to(tl.float32) - 8.0
        au += tl.sum(xv * wu * tl.load(su_ptr + bs + (ks >> 7)).to(tl.float32), axis=0)
    if in_sc != 0:
        ag, au = ag * mw, au * mw
    tl.store(act_ptr + slot * I + row, (ag * (1.0 / (1.0 + tl.exp(-ag))) * au).to(tl.bfloat16))
@triton.jit
def _triton_w4a16_moe_dn_decode(act_ptr, qd_ptr, sd_ptr, ids_ptr, wt_ptr, y_ptr, M, tk, D, I, aw, BLOCK_K: tl.constexpr):
    row, m = tl.program_id(0), tl.program_id(1)
    if row >= D or m >= M:
        return
    k8, kg, tot = I >> 3, I >> 7, tl.zeros((), dtype=tl.float32)
    for t in range(0, 8):
        if t < tk:
            slot = m * tk + t; eid = tl.load(ids_ptr + slot).to(tl.int64)
            mw = tl.load(wt_ptr + slot) if aw != 0 else 1.0
            bq, bs, acc = (eid * D + row) * k8, (eid * D + row) * kg, tl.zeros((), dtype=tl.float32)
            for kb in range(0, I, BLOCK_K):
                ks = kb + tl.arange(0, BLOCK_K); av = tl.load(act_ptr + slot * I + ks).to(tl.float32)
                wd = ((tl.load(qd_ptr + bq + (ks >> 3)) >> ((ks & 7) << 2)) & 15).to(tl.float32) - 8.0
                acc += tl.sum(av * wd * tl.load(sd_ptr + bs + (ks >> 7)).to(tl.float32), axis=0)
            tot += acc * mw
    old = tl.load(y_ptr + m * D + row).to(tl.float32); tl.store(y_ptr + m * D + row, (old + tot).to(tl.bfloat16))
@triton.jit
def _triton_nvfp4_geglu_b1(x_ptr, qg_ptr, sg_ptr, s2g, qu_ptr, su_ptr, s2u, act_ptr, e2_ptr, e4_ptr, I, K, BLOCK_K: tl.constexpr):
    row = tl.program_id(0)
    if row >= I:
        return
    kb, ks = K >> 1, K >> 4; ag, au = tl.zeros((), dtype=tl.float32), tl.zeros((), dtype=tl.float32)
    for k0 in range(0, K, BLOCK_K):
        k = k0 + tl.arange(0, BLOCK_K); xv = tl.load(x_ptr + k).to(tl.float32)
        bg = tl.load(qg_ptr + row * kb + (k >> 1)).to(tl.int32); ng = tl.where((k & 1) == 0, bg & 15, bg >> 4)
        sg = tl.load(e4_ptr + tl.load(sg_ptr + row * ks + (k >> 4)).to(tl.int32))
        ag += tl.sum(xv * tl.load(e2_ptr + ng) * sg, axis=0); bu = tl.load(qu_ptr + row * kb + (k >> 1)).to(tl.int32)
        nu = tl.where((k & 1) == 0, bu & 15, bu >> 4)
        su = tl.load(e4_ptr + tl.load(su_ptr + row * ks + (k >> 4)).to(tl.int32))
        au += tl.sum(xv * tl.load(e2_ptr + nu) * su, axis=0)
    g, u = ag * s2g, au * s2u; zc = tl.minimum(tl.maximum(0.7978845608 * (g + 0.044715 * g * g * g), -20.0), 20.0)
    e2 = tl.exp(2.0 * zc); tl.store(act_ptr + row, (0.5 * g * (1.0 + (e2 - 1.0) / (e2 + 1.0)) * u).to(tl.bfloat16))
@triton.jit
def _triton_nvfp4_down_b1(x_ptr, qd_ptr, sd_ptr, s2, y_ptr, e2_ptr, e4_ptr, D, K, BLOCK_K: tl.constexpr):
    row = tl.program_id(0)
    if row >= D:
        return
    kb, ks, acc = K >> 1, K >> 4, tl.zeros((), dtype=tl.float32)
    for k0 in range(0, K, BLOCK_K):
        k = k0 + tl.arange(0, BLOCK_K); xv = tl.load(x_ptr + k).to(tl.float32)
        bd = tl.load(qd_ptr + row * kb + (k >> 1)).to(tl.int32); nd = tl.where((k & 1) == 0, bd & 15, bd >> 4)
        sd = tl.load(e4_ptr + tl.load(sd_ptr + row * ks + (k >> 4)).to(tl.int32))
        acc += tl.sum(xv * tl.load(e2_ptr + nd) * sd, axis=0)
    tl.store(y_ptr + row, (acc * s2).to(tl.bfloat16))
@triton.jit
def _triton_nvfp4_dq_kernel(q_ptr, s_ptr, out_ptr, e2_ptr, e4_ptr, s2, n_bytes, BLOCK: tl.constexpr):
    pid = tl.program_id(0); offs = pid * BLOCK + tl.arange(0, BLOCK); m = offs < n_bytes
    by = tl.load(q_ptr + offs, mask=m, other=0).to(tl.int32)
    sc = tl.load(e4_ptr + tl.load(s_ptr + (offs >> 3), mask=m, other=0).to(tl.int32), mask=m, other=0.0) * s2
    v0 = (tl.load(e2_ptr + (by & 15)) * sc).to(tl.bfloat16)
    v1 = (tl.load(e2_ptr + (by >> 4)) * sc).to(tl.bfloat16)
    ooffs = pid * (BLOCK * 2) + tl.arange(0, BLOCK * 2)
    tl.store(out_ptr + ooffs, tl.reshape(tl.join(v0, v1), [BLOCK * 2]), mask=ooffs < (n_bytes * 2))
def _nvfp4_dq_fast(q: torch.Tensor, s: torch.Tensor, e2: torch.Tensor, e4: torch.Tensor, s2: float = 0.5) -> torch.Tensor:
    n, kh = q.shape; out = torch.empty((n, kh * 2), dtype=torch.bfloat16, device=q.device)
    nb = n * kh; _triton_nvfp4_dq_kernel[(triton.cdiv(nb, 1024),)](q, s, out, e2, e4, float(s2), nb, BLOCK=1024)
    return out
@triton.jit
def _triton_nvfp4_gemm_reg(x_ptr, q_ptr, s_ptr, out_ptr, s2, M, N, K,
                           BLOCK_M: tl.constexpr, BLOCK_N: tl.constexpr, BLOCK_K: tl.constexpr):
    pid_n = tl.program_id(0); pid_m = tl.program_id(1)
    offs_m = pid_m * BLOCK_M + tl.arange(0, BLOCK_M); offs_n = pid_n * BLOCK_N + tl.arange(0, BLOCK_N)
    acc = tl.zeros((BLOCK_M, BLOCK_N), dtype=tl.float32); kh, ks = K >> 1, K >> 4
    for k0 in range(0, K, BLOCK_K):
        offs_k = k0 + tl.arange(0, BLOCK_K)
        x = tl.load(x_ptr + offs_m[:, None] * K + offs_k[None, :], mask=offs_m[:, None] < M, other=0.0)
        by = tl.load(q_ptr + offs_n[None, :] * kh + (offs_k[:, None] >> 1), mask=offs_n[None, :] < N, other=0).to(tl.int32)
        nib = tl.where((offs_k[:, None] & 1) == 0, by & 15, by >> 4)
        mag = nib & 7
        ev = tl.where(mag <= 4, mag.to(tl.float32) * 0.5, tl.where(mag == 5, 3.0, tl.where(mag == 6, 4.0, 6.0))) * tl.where((nib & 8) != 0, -1.0, 1.0)
        sb = tl.load(s_ptr + offs_n[None, :] * ks + (offs_k[:, None] >> 4), mask=offs_n[None, :] < N, other=0).to(tl.int32)
        exp = (sb >> 3) & 15; man = sb & 7
        f32b = tl.where(exp == 0, 0, ((exp + 120) << 23) | (man << 20))
        sc = tl.where(exp == 0, man.to(tl.float32) * (1.0 / 512.0), f32b.to(tl.float32, bitcast=True)) * tl.where((sb & 128) != 0, -1.0, 1.0) * s2
        acc += tl.dot(x, (ev * sc).to(tl.bfloat16))
    tl.store(out_ptr + offs_m[:, None] * N + offs_n[None, :], acc.to(tl.bfloat16), mask=(offs_m[:, None] < M) & (offs_n[None, :] < N))
def _nvfp4_gemm_fused(x: torch.Tensor, q: torch.Tensor, s: torch.Tensor, s2: float = 0.5) -> torch.Tensor:
    m, k = x.shape; n = q.shape[0]; out = torch.empty((m, n), dtype=torch.bfloat16, device=x.device)
    _triton_nvfp4_gemm_reg[(triton.cdiv(n, 32), triton.cdiv(m, 16))](x, q, s, out, float(s2), m, n, k, BLOCK_M=16, BLOCK_N=32, BLOCK_K=64, num_warps=4)
    return out
@triton.jit
def _triton_mla_fp8kv_decode_kernel(qa_ptr, qp_ptr, ckv_ptr, csc_ptr, kpe_ptr, e4_ptr, out_ptr,
                                    B, cap, H, sl, smsc, BLOCK_K: tl.constexpr):
    bh = tl.program_id(0); b = bh // H; d512 = tl.arange(0, 512); d64 = tl.arange(0, 64)
    qa = tl.load(qa_ptr + bh * 512 + d512).to(tl.float32); qp = tl.load(qp_ptr + bh * 64 + d64).to(tl.float32)
    m_i = -1e30; l_i = 0.0; acc = tl.zeros((512,), dtype=tl.float32)
    for k0 in range(0, sl, BLOCK_K):
        ks = k0 + tl.arange(0, BLOCK_K); msk = ks < sl; base = b * cap + ks
        sc = tl.load(csc_ptr + base, mask=msk, other=0.0)
        b8 = tl.load(ckv_ptr + base[:, None] * 512 + d512[None, :], mask=msk[:, None], other=0).to(tl.int32)
        c8 = tl.load(e4_ptr + b8) * sc[:, None]
        kp = tl.load(kpe_ptr + base[:, None] * 64 + d64[None, :], mask=msk[:, None], other=0).to(tl.float32)
        dot = tl.where(msk, (tl.sum(c8 * qa[None, :], axis=1) + tl.sum(kp * qp[None, :], axis=1)) * smsc, -1e30)
        nm = tl.maximum(m_i, tl.max(dot, axis=0)); al = tl.exp(m_i - nm); bt = tl.where(msk, tl.exp(dot - nm), 0.0)
        l_i = l_i * al + tl.sum(bt, axis=0); m_i = nm; acc = acc * al + tl.sum(bt[:, None] * c8, axis=0)
    tl.store(out_ptr + bh * 512 + d512, (acc / l_i).to(tl.bfloat16))
def _rmsnorm(x: torch.Tensor, w: torch.Tensor, eps: float = 1e-5) -> torch.Tensor:
    return F.rms_norm(x, (x.shape[-1],), w, eps)
class PairedLlama6L(nn.Module):
    """Exact 6L Llama-105M matching Alien Suite 4B with chunked FP32 cross-entropy (<= 14 GiB combined cap)."""
    def __init__(self, n_layers=6, D=768, H=12, Hkv=4, Dh=64, FF=2048, V=50304, S=512):
        super().__init__()
        self.L, self.D, self.H, self.Hkv, self.Dh, self.FF, self.V = n_layers, D, H, Hkv, Dh, FF, V
        self.embed = nn.Parameter(torch.empty(V, D, dtype=torch.float32))
        self.final_norm = nn.Parameter(torch.ones(D, dtype=torch.float32))
        self.lm_head = nn.Parameter(torch.empty(V, D, dtype=torch.float32))
        self.layers = nn.ModuleList([nn.ParameterDict({
            "in_norm": nn.Parameter(torch.ones(D, dtype=torch.float32)),
            "post_norm": nn.Parameter(torch.ones(D, dtype=torch.float32)),
            "wqkv": nn.Parameter(torch.empty((H + 2 * Hkv) * Dh, D, dtype=torch.float32)),
            "wo": nn.Parameter(torch.empty(D, H * Dh, dtype=torch.float32)),
            "wgu": nn.Parameter(torch.empty(2 * FF, D, dtype=torch.float32)),
            "wd": nn.Parameter(torch.empty(D, FF, dtype=torch.float32)),
        }) for _ in range(n_layers)])
        inv = 1.0 / (10000.0 ** (torch.arange(0, Dh, 2, dtype=torch.float32) / Dh))
        pos = torch.arange(S, dtype=torch.float32)[:, None] * inv[None, :]
        self.register_buffer("cos_t", torch.cos(pos)); self.register_buffer("sin_t", torch.sin(pos))
    def _rope(self, x: torch.Tensor) -> torch.Tensor:
        c, s = self.cos_t[:x.shape[1]][None, :, None, :], self.sin_t[:x.shape[1]][None, :, None, :]
        x1, x2 = x[..., :self.Dh // 2].float(), x[..., self.Dh // 2:].float()
        return torch.cat([x1 * c - x2 * s, x2 * c + x1 * s], dim=-1).to(x.dtype)
    def forward(self, ids: torch.Tensor, targets: torch.Tensor) -> torch.Tensor:
        B, S = ids.shape; h = F.embedding(ids, self.embed.to(torch.bfloat16))
        qd, kvd = self.H * self.Dh, self.Hkv * self.Dh
        for ly in self.layers:
            xn = _rmsnorm(h, ly["in_norm"].to(torch.bfloat16)); qkv = F.linear(xn, ly["wqkv"].to(torch.bfloat16))
            q = self._rope(qkv[..., :qd].view(B, S, self.H, self.Dh)).transpose(1, 2)
            k = self._rope(qkv[..., qd:qd + kvd].view(B, S, self.Hkv, self.Dh)).transpose(1, 2)
            v = qkv[..., qd + kvd:].view(B, S, self.Hkv, self.Dh).transpose(1, 2)
            ao = F.scaled_dot_product_attention(q, k, v, is_causal=True, enable_gqa=True)
            h = h + F.linear(ao.transpose(1, 2).contiguous().view(B, S, qd), ly["wo"].to(torch.bfloat16))
            fn = _rmsnorm(h, ly["post_norm"].to(torch.bfloat16)); gu = F.linear(fn, ly["wgu"].to(torch.bfloat16))
            h = h + F.linear((F.silu(gu[..., :self.FF].float()) * gu[..., self.FF:].float()).to(torch.bfloat16), ly["wd"].to(torch.bfloat16))
        h = _rmsnorm(h, self.final_norm.to(torch.bfloat16)).view(-1, self.D); wlm = self.lm_head.to(torch.bfloat16)
        tgt = targets.view(-1); loss_sum = torch.zeros((), dtype=torch.float32, device=ids.device)
        for c0 in range(0, B * S, 1024):
            lg = F.linear(h[c0:c0 + 1024], wlm).float()
            loss_sum = loss_sum + F.cross_entropy(lg, tgt[c0:c0 + 1024], reduction="sum")
        return loss_sum / float(B * S)
def _build_rope(max_pos: int, dh: int, theta: float, device: torch.device,
                mode: str = "neox", factor: float = 1.0, orig_ctx: int = 4096,
                beta_fast: float = 32.0, beta_slow: float = 1.0,
                partial_rotary: float = 1.0, llama3_low: float = 1.0, llama3_high: float = 4.0):
    half = dh // 2; idx = torch.arange(0, half, dtype=torch.float32, device=device)
    inv = 1.0 / (theta ** (2.0 * idx / float(dh))); mscale = 1.0
    if mode in ("yarn_ds", "yarn_gptoss") and factor > 1.0:
        den = 2.0 * math.log(theta); rlo = (dh * math.log(orig_ctx / (beta_fast * 2.0 * math.pi))) / den
        rhi = (dh * math.log(orig_ctx / (beta_slow * 2.0 * math.pi))) / den
        lo = max(0.0, float(math.floor(rlo)) if mode == "yarn_ds" else rlo)
        hi = min(float(half - 1), float(math.ceil(rhi)) if mode == "yarn_ds" else rhi)
        ramp = ((idx - lo) / max(hi - lo, 1e-3)).clamp(0.0, 1.0); inv = (inv / factor) * ramp + inv * (1.0 - ramp)
        mscale = 1.0 if mode == "yarn_ds" else (0.1 * math.log(factor) + 1.0)
    elif mode == "llama3" and factor > 1.0:
        wlen = 2.0 * math.pi / inv; lo_w, hi_w = orig_ctx / llama3_low, orig_ctx / llama3_high
        smooth = ((orig_ctx / wlen - llama3_low) / max(llama3_high - llama3_low, 1e-5)).clamp(0.0, 1.0)
        inv = torch.where(wlen < hi_w, inv, torch.where(wlen > lo_w, inv / factor, (1.0 - smooth) * inv / factor + smooth * inv))
    elif mode == "gemma_global" and partial_rotary < 1.0:
        inv = torch.where(idx < int(half * partial_rotary), inv, torch.zeros_like(inv))
    pos = torch.arange(max_pos, dtype=torch.float32, device=device)[:, None] * inv[None, :]
    return torch.cos(pos) * mscale, torch.sin(pos) * mscale
def _apply_rope_neox(x: torch.Tensor, cos: torch.Tensor, sin: torch.Tensor, pos: torch.Tensor) -> torch.Tensor:
    c, s, half = cos[pos][:, :, None, :], sin[pos][:, :, None, :], x.shape[-1] // 2
    x1, x2 = x[..., :half].float(), x[..., half:].float()
    return torch.cat([x1 * c - x2 * s, x2 * c + x1 * s], dim=-1).to(x.dtype)
def _apply_rope_interleaved(x: torch.Tensor, cos: torch.Tensor, sin: torch.Tensor, pos: torch.Tensor) -> torch.Tensor:
    c, s = cos[pos][:, :, None, :], sin[pos][:, :, None, :]; x0, x1 = x[..., 0::2].float(), x[..., 1::2].float()
    out = torch.empty_like(x, dtype=torch.float32); out[..., 0::2], out[..., 1::2] = x0 * c - x1 * s, x1 * c + x0 * s
    return out.to(x.dtype)
@triton.jit
def _triton_w4a16_dq_kernel(q_ptr, s_ptr, out_ptr, n_words, BLOCK: tl.constexpr):
    pid = tl.program_id(0); offs = pid * BLOCK + tl.arange(0, BLOCK); m = offs < n_words
    w = tl.load(q_ptr + offs, mask=m, other=0)
    sc = tl.load(s_ptr + (offs >> 4), mask=m, other=0.0).to(tl.bfloat16)
    sh = tl.arange(0, 8)[None, :] * 4
    vals = ((((w[:, None] >> sh) & 15).to(tl.bfloat16) - 8.0) * sc[:, None]).to(tl.bfloat16)
    ooffs = pid * (BLOCK * 8) + tl.arange(0, BLOCK * 8)
    tl.store(out_ptr + ooffs, tl.reshape(vals, [BLOCK * 8]), mask=ooffs < (n_words * 8))
def _w4a16_dq_fast(qw: torch.Tensor, sc: torch.Tensor) -> torch.Tensor:
    n, kw = qw.shape; out = torch.empty((n, kw * 8), dtype=torch.bfloat16, device=qw.device)
    nw = n * kw; _triton_w4a16_dq_kernel[(triton.cdiv(nw, 256),)](qw, sc, out, nw, BLOCK=256)
    return out
def _w4a16_lin(x: torch.Tensor, qw: torch.Tensor, sc: torch.Tensor, rp=None) -> torch.Tensor:
    if rp is not None:
        return _w4_mm(x, rp[0], rp[1])
    orig = x.shape[:-1]; x2 = x.reshape(-1, x.shape[-1]).contiguous()
    M, K, N = x2.shape[0], x2.shape[1], qw.shape[0]
    if M == 1:
        y = torch.empty((1, N), dtype=torch.bfloat16, device=x.device)
        _triton_w4a16_gemv_kernel[(N, 1)](x2, qw, sc, y, 1, N, K, BLOCK_K=256)
        return y.view(*orig, N)
    return F.linear(x2, _w4a16_dq_fast(qw, sc)).view(*orig, N)
@triton.jit
def _triton_moe_tile_table(cnt_ptr, te_ptr, tm_ptr, BM: tl.constexpr, MAX_TILES: tl.constexpr):
    es = tl.arange(0, 128); cnt = tl.load(cnt_ptr + es); nt = (cnt + BM - 1) // BM
    ex = tl.cumsum(nt, axis=0) - nt; tot = tl.sum(nt, axis=0)
    for t in range(MAX_TILES):
        if t < tot:
            hit = (t >= ex) & (t < ex + nt); e = tl.sum(tl.where(hit, es, 0), axis=0)
            tl.store(te_ptr + t, e); tl.store(tm_ptr + t, (t - tl.sum(tl.where(hit, ex, 0), axis=0)) * BM)
        else:
            tl.store(te_ptr + t, -1); tl.store(tm_ptr + t, 0)
@triton.jit
def _triton_w4a16_moe_gu_grouped(x_ptr, qg_ptr, sg_ptr, qu_ptr, su_ptr, ord_ptr, off_ptr, cnt_ptr, wt_ptr,
                                 te_ptr, tm_ptr, act_ptr, I: tl.constexpr, K: tl.constexpr, K_TOP: tl.constexpr,
                                 IN_SC: tl.constexpr, BM: tl.constexpr, BN: tl.constexpr, BK: tl.constexpr):
    pid_n, tid = tl.program_id(0), tl.program_id(1); e = tl.load(te_ptr + tid).to(tl.int64)
    if e < 0:
        return
    m0 = tl.load(tm_ptr + tid); cnt, off0 = tl.load(cnt_ptr + e), tl.load(off_ptr + e)
    rm, rn = tl.arange(0, BM), pid_n * BN + tl.arange(0, BN); mm, nm = (m0 + rm) < cnt, rn < I
    slots = tl.load(ord_ptr + off0 + m0 + rm, mask=mm, other=0).to(tl.int64); toks = slots // K_TOP
    k8, kg = K >> 3, K >> 7; eg, es = e * I * k8, e * I * kg
    ag, au = tl.zeros([BM, BN], dtype=tl.float32), tl.zeros([BM, BN], dtype=tl.float32)
    rk, r8, sh = tl.arange(0, BK), tl.arange(0, BK // 8), (tl.arange(0, 8) * 4)[None, None, :]
    for k0 in range(0, K, BK):
        xv = tl.load(x_ptr + toks[:, None] * K + (k0 + rk)[None, :], mask=mm[:, None], other=0.0)
        k8_0, kg_0 = k0 >> 3, k0 >> 7
        sc_g = tl.load(sg_ptr + es + rn[:, None].to(tl.int64) * kg + kg_0, mask=nm[:, None], other=0.0).to(tl.float32)
        qwg = tl.load(qg_ptr + eg + rn[:, None].to(tl.int64) * k8 + (k8_0 + r8)[None, :], mask=nm[:, None], other=0)
        wg = ((((qwg[:, :, None] >> sh) & 15).reshape(BN, BK).to(tl.float32) - 8.0) * sc_g).to(tl.bfloat16)
        ag += tl.dot(xv, tl.trans(wg), out_dtype=tl.float32)
        sc_u = tl.load(su_ptr + es + rn[:, None].to(tl.int64) * kg + kg_0, mask=nm[:, None], other=0.0).to(tl.float32)
        qwu = tl.load(qu_ptr + eg + rn[:, None].to(tl.int64) * k8 + (k8_0 + r8)[None, :], mask=nm[:, None], other=0)
        wu = ((((qwu[:, :, None] >> sh) & 15).reshape(BN, BK).to(tl.float32) - 8.0) * sc_u).to(tl.bfloat16)
        au += tl.dot(xv, tl.trans(wu), out_dtype=tl.float32)
    if IN_SC != 0:
        mw = tl.load(wt_ptr + slots, mask=mm, other=0.0)[:, None]; ag, au = ag * mw, au * mw
    tl.store(act_ptr + slots[:, None] * I + rn[None, :], (ag * tl.sigmoid(ag) * au).to(tl.bfloat16), mask=mm[:, None] & nm[None, :])
@triton.jit
def _triton_w4a16_moe_dn_grouped(act_ptr, qd_ptr, sd_ptr, ord_ptr, off_ptr, cnt_ptr, wt_ptr,
                                 te_ptr, tm_ptr, sout_ptr, D: tl.constexpr, I: tl.constexpr, AW: tl.constexpr,
                                 BM: tl.constexpr, BN: tl.constexpr, BK: tl.constexpr):
    pid_n, tid = tl.program_id(0), tl.program_id(1); e = tl.load(te_ptr + tid).to(tl.int64)
    if e < 0:
        return
    m0 = tl.load(tm_ptr + tid); cnt, off0 = tl.load(cnt_ptr + e), tl.load(off_ptr + e)
    rm, rn = tl.arange(0, BM), pid_n * BN + tl.arange(0, BN); mm, nm = (m0 + rm) < cnt, rn < D
    slots = tl.load(ord_ptr + off0 + m0 + rm, mask=mm, other=0).to(tl.int64)
    k8, kg = I >> 3, I >> 7; ed, es = e * D * k8, e * D * kg; acc = tl.zeros([BM, BN], dtype=tl.float32)
    rk, r8, sh = tl.arange(0, BK), tl.arange(0, BK // 8), (tl.arange(0, 8) * 4)[None, None, :]
    for k0 in range(0, I, BK):
        av = tl.load(act_ptr + slots[:, None] * I + (k0 + rk)[None, :], mask=mm[:, None], other=0.0)
        k8_0, kg_0 = k0 >> 3, k0 >> 7
        sc = tl.load(sd_ptr + es + rn[:, None].to(tl.int64) * kg + kg_0, mask=nm[:, None], other=0.0).to(tl.float32)
        qw = tl.load(qd_ptr + ed + rn[:, None].to(tl.int64) * k8 + (k8_0 + r8)[None, :], mask=nm[:, None], other=0)
        wd = ((((qw[:, :, None] >> sh) & 15).reshape(BN, BK).to(tl.float32) - 8.0) * sc).to(tl.bfloat16)
        acc += tl.dot(av, tl.trans(wd), out_dtype=tl.float32)
    if AW != 0:
        acc = acc * tl.load(wt_ptr + slots, mask=mm, other=0.0)[:, None]
    tl.store(sout_ptr + slots[:, None] * D + rn[None, :], acc, mask=mm[:, None] & nm[None, :])
def _w4a16_moe_exec(fn2: torch.Tensor, qg, sg, qu, su, qd, sd, ti32: torch.Tensor, tw: torch.Tensor,
                    h2: torch.Tensor, tk: int, I: int, D: int, K: int, in_sc: int, aw: int, rp_moe=None):
    M, mk = fn2.shape[0], fn2.shape[0] * tk
    if rp_moe is not None:
        g_l, u_l, d_l = rp_moe; flat_e = ti32.view(-1).cpu().tolist(); flat_w = tw.view(-1)
        by_e = {}
        for sl, eid in enumerate(flat_e):
            by_e.setdefault(eid, []).append(sl)
        for eid, sls in by_e.items():
            idx = torch.tensor([s // tk for s in sls], dtype=torch.long, device=fn2.device)
            xv = fn2.index_select(0, idx)
            if in_sc != 0:
                ws = flat_w.index_select(0, torch.tensor(sls, dtype=torch.long, device=fn2.device)).unsqueeze(-1)
                xv = (xv.float() * ws).to(torch.bfloat16)
            ag = _w4_mm(xv, g_l[eid][0], g_l[eid][1]).float(); au = _w4_mm(xv, u_l[eid][0], u_l[eid][1]).float()
            dn = _w4_mm((F.silu(ag) * au).to(torch.bfloat16), d_l[eid][0], d_l[eid][1]).float()
            if aw != 0:
                ws = flat_w.index_select(0, torch.tensor(sls, dtype=torch.long, device=fn2.device)).unsqueeze(-1)
                dn = dn * ws
            h2.index_add_(0, idx, dn.to(torch.bfloat16))
        return
    act = torch.empty((mk, I), dtype=torch.bfloat16, device=fn2.device)
    if M == 1:
        _triton_w4a16_moe_gu_decode[(I, tk)](fn2, qg, sg, qu, su, ti32, tw, act, 1, tk, I, K, in_sc, BLOCK_K=256)
        _triton_w4a16_moe_dn_decode[(D, 1)](act, qd, sd, ti32, tw, h2, 1, tk, D, I, aw, BLOCK_K=256); return
    flat_e = ti32.view(-1).to(torch.long); oh = F.one_hot(flat_e, num_classes=128).to(torch.int32)
    cnts = oh.sum(dim=0, dtype=torch.int32); offs = torch.cumsum(cnts, dim=0, dtype=torch.int32) - cnts
    rank = torch.cumsum(oh, dim=0, dtype=torch.int32) - 1; sl_l = torch.arange(mk, dtype=torch.long, device=fn2.device)
    ord_b = torch.empty((mk,), dtype=torch.int32, device=fn2.device)
    ord_b.scatter_(0, (offs[flat_e] + rank[sl_l, flat_e]).to(torch.long), sl_l.to(torch.int32))
    max_t = min(mk, (mk // 16) + 128); te = torch.empty((max_t,), dtype=torch.int32, device=fn2.device)
    tm = torch.empty((max_t,), dtype=torch.int32, device=fn2.device); sout = torch.empty((mk, D), dtype=torch.float32, device=fn2.device)
    _triton_moe_tile_table[(1,)](cnts, te, tm, BM=16, MAX_TILES=max_t)
    _triton_w4a16_moe_gu_grouped[(triton.cdiv(I, 64), max_t)](fn2, qg, sg, qu, su, ord_b, offs, cnts, tw.view(-1), te, tm, act, I=I, K=K, K_TOP=tk, IN_SC=in_sc, BM=16, BN=64, BK=64)
    _triton_w4a16_moe_dn_grouped[(triton.cdiv(D, 64), max_t)](act, qd, sd, ord_b, offs, cnts, tw.view(-1), te, tm, sout, D=D, I=I, AW=aw, BM=16, BN=64, BK=64)
    _triton_moe_combine_add[(M,)](h2, sout, D=D, K_TOP=tk, BLOCK_D=triton.next_power_of_2(D), num_warps=8)
class RivalWorker:
    def __init__(self):
        self.dev = torch.device("cuda:0"); _ = torch.empty(1, device=self.dev)
        self.uuid = _gpu_uuid_hex(0); self.base_ptr, self.slab_bytes, self.views = 0, 0, {}
        self.l2_buf = torch.empty(64 * 1024 * 1024, dtype=torch.uint32, device=self.dev)
        self.l2_salt, self.cell, self.tr_state = 1, None, None; self.e2m1_lut = _build_e2m1_lut(self.dev)
        self.e4m3_lut = _build_e4m3_lut(self.dev); self.s2_half = torch.tensor(0.5, dtype=torch.float32)
        self._assert_native_allocator()
    def _assert_native_allocator(self):
        if "backend:cudaMallocAsync" in os.environ.get("PYTORCH_CUDA_ALLOC_CONF", ""):
            raise RuntimeError("Non-native allocator configured")
        if hasattr(torch.cuda, "get_allocator_backend") and torch.cuda.get_allocator_backend() != "native":
            raise RuntimeError(f"Non-native CUDA allocator backend: {torch.cuda.get_allocator_backend()}")
        if "segment.all.allocated" not in torch.cuda.memory_stats(self.dev):
            raise RuntimeError("Native PyTorch CUDA caching allocator stats unavailable")
    def _flush_l2(self):
        n = self.l2_buf.numel(); self.l2_salt = (self.l2_salt + 0x9E3779B9) & 0xFFFFFFFF
        _triton_l2_flush_kernel[((n + 1023) // 1024,)](self.l2_buf, n, self.l2_salt, BLOCK=1024)
    def _import_view(self, offset: int, shape: list, dtype_tag: str) -> torch.Tensor:
        ts, esz, dt = {"u8": ("|u1", 1, torch.uint8), "bf16": ("<u2", 2, torch.bfloat16),
                       "i32": ("<i4", 4, torch.int32), "f32": ("<f4", 4, torch.float32)}[dtype_tag]
        numel = 1
        for d in shape:
            numel *= int(d)
        nbytes = numel * esz
        if offset < 0 or offset > self.slab_bytes or nbytes > self.slab_bytes - offset:
            raise ValueError(f"IPC bounds check failed: off={offset} nbytes={nbytes} slab={self.slab_bytes}")
        ptr = self.base_ptr + offset; a0 = torch.cuda.memory_allocated(self.dev)
        t = torch.as_tensor(_CudaArrayView(ptr, tuple(shape), ts), device=self.dev)
        if dt == torch.bfloat16:
            t = t.view(torch.bfloat16)
        if t.data_ptr() != ptr or torch.cuda.memory_allocated(self.dev) != a0:
            raise RuntimeError("Zero-copy IPC assertion failed")
        return t
    def handle_info(self, req: dict) -> dict:
        exp_uuid = req.get("gpu_uuid", "")
        if exp_uuid and exp_uuid.lower() != self.uuid.lower():
            raise RuntimeError(f"GPU UUID mismatch: worker={self.uuid} alien={exp_uuid}")
        sha = hashlib.sha256(open(os.path.abspath(__file__), "rb").read()).hexdigest()
        tv_raw, tr_raw = str(torch.__version__), str(triton.__version__)
        is_off = ("+" in tv_raw) or ("+" in tr_raw)
        return {
            "ok": True, "worker_sha256": sha, "torch_version": tv_raw.split("+", 1)[0],
            "triton_version": tr_raw.split("+", 1)[0], "offline_host_pytorch": is_off,
            "gpu_uuid": self.uuid, "gpu_name": torch.cuda.get_device_name(0), "native_allocator": True,
        }
    def handle_map_slab(self, req: dict) -> dict:
        if self.base_ptr != 0:
            self.handle_unmap_slab({})
        raw = bytes.fromhex(req["ipc_hex"])
        if len(raw) != 64:
            raise ValueError("ipc_hex must be 64 bytes")
        p = ctypes.c_uint64(0)
        rc = _LIBCUDA.cuIpcOpenMemHandle_v2(ctypes.byref(p), _CUipcMemHandle.from_buffer_copy(raw), ctypes.c_uint(1))
        if rc != 0:
            raise RuntimeError(f"cuIpcOpenMemHandle_v2 failed rc={rc}")
        self.base_ptr, self.slab_bytes, self.views = int(p.value), int(req["slab_bytes"]), {}
        for k, spec in req["tensors"].items():
            self.views[k] = self._import_view(int(spec["off"]), spec["shape"], spec["dtype"])
        torch.cuda.synchronize(self.dev)
        return {"ok": True, "mapped_tensors": len(self.views)}
    def handle_unmap_slab(self, _req: dict) -> dict:
        self.cell = None; self.views.clear()
        gc.collect(); torch.cuda.synchronize(self.dev)
        torch.cuda.empty_cache()
        if self.base_ptr != 0:
            rc = _LIBCUDA.cuIpcCloseMemHandle(ctypes.c_uint64(self.base_ptr)); self.base_ptr, self.slab_bytes = 0, 0
            if rc != 0:
                raise RuntimeError(f"cuIpcCloseMemHandle failed rc={rc}")
        torch.cuda.synchronize(self.dev)
        return {"ok": True}
    def handle_neg_finite_test(self, _req: dict) -> dict:
        with torch.inference_mode():
            ids = torch.zeros(1, dtype=torch.int32, device=self.dev)
            sfin = torch.ones(3, dtype=torch.int32, device=self.dev)
            log = torch.full((1, 512), 0.25, dtype=torch.bfloat16, device=self.dev); log[0, 1] = 1.25
            fused_argmax_finite(log, ids, sfin, 0, softcap=30.0); log[0, 0] = float("-inf")
            fused_argmax_finite(log, ids, sfin, 1, softcap=30.0); log[0, 0] = 0.25
            fused_argmax_finite(log, ids, sfin, 2, softcap=30.0); torch.cuda.synchronize(self.dev)
            vals = sfin.cpu().tolist()
        return {"ok": vals == [1, 0, 1], "step_finite": vals}
    def _build_serving_cell(self, req: dict) -> dict:
        suite, B, ctx, steps = req["suite"], int(req["B"]), int(req["ctx"]), int(req["steps"])
        is_pf = bool(req.get("is_prefill", False))
        toks = torch.tensor(req["tokens"], dtype=torch.long, device=self.dev).view((B, ctx) if is_pf else (steps, B))
        vsz = {"1a_deepseek": 32768, "1b_llama4": 32768, "2_gemma4": 262144, "3_gptoss": 201088, "4a_llama31": 128256}[suite]
        d_mid = {"1a_deepseek": 4096, "1b_llama4": 5120, "2_gemma4": 5376, "3_gptoss": 4096, "4a_llama31": 4096}[suite]
        st = {"suite": suite, "B": B, "ctx": ctx, "steps": steps, "is_prefill": is_pf, "toks": toks,
              "sfin": torch.ones(steps, dtype=torch.int32, device=self.dev), "ids_out": torch.zeros(B, dtype=torch.int32, device=self.dev),
              "ids_ring": torch.zeros((steps, B), dtype=torch.int32, device=self.dev), "logits_ring": torch.empty((steps, B, vsz), dtype=torch.bfloat16, device=self.dev),
              "mid_ring": torch.zeros((steps, B, d_mid), dtype=torch.bfloat16, device=self.dev), "moe_ids_ring": None,
              "mode": req.get("mode", "eager"), "graph": None, "compiled_fn": None, "last_logits": None, "repacked": None, "repacked_vram_delta": 0}
        if suite == "1a_deepseek":
            cap = ctx if is_pf else (ctx + 32); is_fp8 = bool(req.get("fp8_kv", False))
            cos_t, sin_t = _build_rope(cap + 16, 64, 10000.0, self.dev, mode="yarn_ds", factor=40.0, orig_ctx=4096)
            st.update(L=8, D=4096, H=32, cap=cap, is_fp8=is_fp8, cos_t=cos_t, sin_t=sin_t,
                      sm_scale=(1.0 / math.sqrt(192.0)) * ((0.1 * math.log(40.0) + 1.0) ** 2),
                      kpe_bf16=[torch.empty((B, cap, 64), dtype=torch.bfloat16, device=self.dev) for _ in range(8)],
                      moe_ids_ring=torch.empty((steps, 7, B * (ctx if is_pf else 1) * 8), dtype=torch.int32, device=self.dev))
            if is_fp8:
                st["ckv_fp8"] = [torch.empty((B, cap, 512), dtype=torch.uint8, device=self.dev) for _ in range(8)]
                st["ckv_sc"] = [torch.ones((B, cap), dtype=torch.float32, device=self.dev) for _ in range(8)]
            else:
                st["ckv_bf16"] = [torch.empty((B, cap, 512), dtype=torch.bfloat16, device=self.dev) for _ in range(8)]
        elif suite == "1b_llama4":
            cap = ctx if is_pf else (ctx + 32); cos_t, sin_t = _build_rope(cap + 16, 128, 500000.0, self.dev)
            st.update(L=8, D=5120, Hq=40, Hkv=8, Dh=128, cap=cap, cos_t=cos_t, sin_t=sin_t,
                      kc=[torch.empty((B, 8, cap, 128), dtype=torch.bfloat16, device=self.dev) for _ in range(8)],
                      vc=[torch.empty((B, 8, cap, 128), dtype=torch.bfloat16, device=self.dev) for _ in range(8)],
                      moe_ids_ring=torch.empty((steps, 4, B * (ctx if is_pf else 1)), dtype=torch.int32, device=self.dev))
        elif suite == "2_gemma4":
            cap_s = 512 if is_pf else min(1024, ctx + 32); cap_g = 512 if is_pf else (ctx + 32)
            cos_s, sin_s = _build_rope(max(cap_s, cap_g) + 16, 256, 10000.0, self.dev)
            cos_g, sin_g = _build_rope(max(cap_s, cap_g) + 16, 512, 1000000.0, self.dev, mode="gemma_global", partial_rotary=0.25)
            ks, vs, kg, vg = [], [], [], []
            for li in range(60):
                if li % 6 == 5:
                    kg.append(torch.empty((B, 4, cap_g, 512), dtype=torch.bfloat16, device=self.dev))
                    vg.append(torch.empty((B, 4, cap_g, 512), dtype=torch.bfloat16, device=self.dev))
                else:
                    ks.append(torch.empty((B, 16, cap_s, 256), dtype=torch.bfloat16, device=self.dev))
                    vs.append(torch.empty((B, 16, cap_s, 256), dtype=torch.bfloat16, device=self.dev))
            st.update(L=60, D=5376, Hq=32, cap_s=cap_s, cap_g=cap_g, cos_s=cos_s, sin_s=sin_s,
                      cos_g=cos_g, sin_g=sin_g, ks=ks, vs=vs, kg=kg, vg=vg)
        elif suite == "3_gptoss":
            cap_s, cap_g = (512, 512) if is_pf else (128, ctx + 32)
            cos_t, sin_t = _build_rope(max(cap_s, cap_g) + 16, 64, 150000.0, self.dev, mode="yarn_gptoss", factor=32.0, orig_ctx=4096)
            kc = [torch.empty((B, cap_s if li % 2 == 0 else cap_g, 8, 64), dtype=torch.bfloat16, device=self.dev) for li in range(36)]
            vc = [torch.empty((B, cap_s if li % 2 == 0 else cap_g, 8, 64), dtype=torch.bfloat16, device=self.dev) for li in range(36)]
            M = B * (ctx if is_pf else 1); mk = M * 4
            nsp = 16 if B <= 8 else 8
            st.update(L=36, D=2880, Hq=64, Hkv=8, Dh=64, cap_s=cap_s, cap_g=cap_g, cos_t=cos_t, sin_t=sin_t, kc=kc, vc=vc,
                      xn_buf=torch.empty((M, 2880), dtype=torch.bfloat16, device=self.dev),
                      ao_buf=torch.empty((B, ctx if is_pf else 1, 64, 64), dtype=torch.bfloat16, device=self.dev),
                      ao_buf_l0=torch.empty((B, ctx if is_pf else 1, 64, 64), dtype=torch.bfloat16, device=self.dev),
                      so_buf=torch.empty((B, 64, nsp, 64), dtype=torch.float32, device=self.dev),
                      sml_buf=torch.empty((B, 64, nsp, 2), dtype=torch.float32, device=self.dev),
                      act_buf=torch.empty((mk, 2880), dtype=torch.bfloat16, device=self.dev),
                      out_slots=torch.empty((mk, 2880), dtype=torch.float32, device=self.dev),
                      order_buf=torch.empty((mk,), dtype=torch.int32, device=self.dev),
                      slot_l=torch.arange(mk, dtype=torch.long, device=self.dev),
                      slot_i=torch.arange(mk, dtype=torch.int32, device=self.dev),
                      sl_buf=torch.empty((B,), dtype=torch.int32, device=self.dev), nsp=nsp,
                      moe_ids_ring=torch.empty((steps, 36, mk), dtype=torch.int32, device=self.dev))
        elif suite == "4a_llama31":
            cap = ctx + 32
            cos_t, sin_t = _build_rope(cap + 16, 128, 500000.0, self.dev, mode="llama3", factor=8.0, orig_ctx=8192)
            st.update(L=32, D=4096, Hq=32, Hkv=8, Dh=128, cap=cap, cos_t=cos_t, sin_t=sin_t,
                      kc=[torch.empty((B, 8, cap, 128), dtype=torch.bfloat16, device=self.dev) for _ in range(32)],
                      vc=[torch.empty((B, 8, cap, 128), dtype=torch.bfloat16, device=self.dev) for _ in range(32)])
        return st
    def _restore_serving_state(self, st: dict):
        st["sfin"].fill_(1)
        def _bf16_pat(cap: int):
            return (0x3B00 + ((torch.arange(cap, device=self.dev, dtype=torch.int32) * 73 + 17) & 255)).to(torch.uint16)
        if st["suite"] == "1a_deepseek" and st.get("is_fp8"):
            cap = st["cap"]
            p8 = (24 + ((torch.arange(cap, device=self.dev, dtype=torch.int32) * 13 + 5) & 15)).to(torch.uint8)
            for t in st["ckv_fp8"]:
                t.copy_(p8.view(1, cap, 1))
            for t in st["ckv_sc"]:
                t.fill_(1.0)
            for t in st["kpe_bf16"]:
                t.view(torch.uint16).copy_(_bf16_pat(cap).view(1, cap, 1))
            return
        for k in ("ckv_bf16", "kpe_bf16", "kc", "vc", "ks", "vs", "kg", "vg"):
            if k in st:
                obj = st[k]
                for t in (obj if isinstance(obj, list) else (obj,)):
                    if st["suite"] == "3_gptoss" and t.ndim == 4:
                        cap = t.shape[1]; t.view(torch.uint16).copy_(_bf16_pat(cap).view(1, cap, 1, 1))
                    else:
                        cap = t.shape[-2]; sh = [1] * t.ndim; sh[-2] = cap
                        t.view(torch.uint16).copy_(_bf16_pat(cap).view(*sh))
    def _build_int4pack(self, st: dict):
        if not hasattr(torch, "_weight_int4pack_mm"):
            raise RuntimeError("torch._weight_int4pack_mm unavailable")
        a0 = torch.cuda.memory_allocated(self.dev); rp, V = {}, self.views
        def pack_one(qw, sc):
            n, kw = qw.shape; k = kw * 8; b = qw.view(torch.uint8)
            u8 = (((b & 15) << 4) | (b >> 4)).contiguous()
            wp = torch._convert_weight_to_int4pack(u8, 8)
            sz = torch.zeros((k // 128, n, 2), dtype=torch.bfloat16, device=qw.device)
            sz[:, :, 0] = sc.transpose(0, 1).contiguous()
            return wp, sz
        xr_cache = {}
        def verify_one(qw, sc, pair, full_eye=False):
            k = qw.shape[1] * 8; ref_w = _w4a16_dq_fast(qw, sc)
            if full_eye:
                eye = torch.zeros((128, k), dtype=torch.bfloat16, device=self.dev); ar = torch.arange(128, device=self.dev)
                for c0 in range(0, k, 128):
                    eye.zero_(); eye[ar, ar + c0] = 1.0
                    if (ref_w[:, c0:c0 + 128].float() - _w4_mm(eye, pair[0], pair[1]).t().float()).abs().max().item() != 0.0:
                        raise RuntimeError(f"int4pack bit-exact verification failed at col {c0}")
            xr = xr_cache.setdefault(k, torch.randn((4, k), dtype=torch.bfloat16, device=self.dev))
            ref_y, got_y = F.linear(xr, ref_w).float(), _w4_mm(xr, pair[0], pair[1]).float()
            rel = (ref_y - got_y).norm() / (ref_y.norm() + 1e-6)
            if rel.item() > 5e-3:
                raise RuntimeError(f"int4pack parity failed: rel={rel.item():.5f}")
        if st["suite"] == "4a_llama31":
            for li in range(32):
                for nm in ("wq", "wk", "wv", "wo", "wg", "wu", "wd"):
                    k = f"l{li}.{nm}"; rp[k] = pack_one(V[k + "_q"], V[k + "_s"])
                    verify_one(V[k + "_q"], V[k + "_s"], rp[k], full_eye=(k in ("l0.wq", "l0.wk", "l0.wg", "l0.wd", "l31.wd")))
        elif st["suite"] in ("1a_deepseek", "1b_llama4"):
            if st["mode"] != "int4pack":
                raise RuntimeError(f"int4pack MoE requires eager CPU expert dispatch (unsupported for {st['mode']})")
            lys = range(1, 8) if st["suite"] == "1a_deepseek" else (1, 3, 5, 7)
            for li in lys:
                p = f"l{li}."
                gl = [pack_one(V[p + "eg_q"][e], V[p + "eg_s"][e]) for e in range(128)]
                ul = [pack_one(V[p + "eu_q"][e], V[p + "eu_s"][e]) for e in range(128)]
                dl = [pack_one(V[p + "ed_q"][e], V[p + "ed_s"][e]) for e in range(128)]
                rp[p + "moe"] = (gl, ul, dl)
                for e in range(128):
                    verify_one(V[p + "eg_q"][e], V[p + "eg_s"][e], gl[e], full_eye=(li == 1 and e == 0))
                    verify_one(V[p + "eu_q"][e], V[p + "eu_s"][e], ul[e], full_eye=False)
                    verify_one(V[p + "ed_q"][e], V[p + "ed_s"][e], dl[e], full_eye=(li == 1 and e == 127))
        else:
            raise RuntimeError(f"int4pack not applicable to {st['suite']}")
        torch.cuda.synchronize(self.dev); torch.cuda.empty_cache(); st["repacked"] = rp
        st["repacked_vram_delta"] = int(torch.cuda.memory_allocated(self.dev) - a0)
    def _step_4a_llama31(self, st: dict, tok: torch.Tensor, pos: torch.Tensor, mask, sfin_slot: torch.Tensor,
                         ids_slot: torch.Tensor, out_slot: torch.Tensor, kl_t: torch.Tensor, moe_slot=None):
        V, B, S, is_pf, rp = self.views, st["B"], tok.shape[1], st["is_prefill"], st["repacked"]
        h = F.embedding(tok, V["embed"]); sl_i = pos[0]; klen = kl_t.shape[0]; mid_l0 = None
        for li in range(32):
            p = f"l{li}."; xn = _rmsnorm(h, V[p + "in_norm"], 1e-5)
            q = _apply_rope_neox(_w4a16_lin(xn, V[p + "wq_q"], V[p + "wq_s"], rp and rp[p + "wq"]).view(B, S, 32, 128), st["cos_t"], st["sin_t"], pos).transpose(1, 2)
            k = _apply_rope_neox(_w4a16_lin(xn, V[p + "wk_q"], V[p + "wk_s"], rp and rp[p + "wk"]).view(B, S, 8, 128), st["cos_t"], st["sin_t"], pos).transpose(1, 2)
            v = _w4a16_lin(xn, V[p + "wv_q"], V[p + "wv_s"], rp and rp[p + "wv"]).view(B, S, 8, 128).transpose(1, 2)
            if is_pf:
                st["kc"][li][:, :, :S, :] = k; st["vc"][li][:, :, :S, :] = v
                ao = F.scaled_dot_product_attention(q, k, v, is_causal=True, enable_gqa=True)
            else:
                st["kc"][li].index_copy_(2, sl_i, k); st["vc"][li].index_copy_(2, sl_i, v)
                ao = F.scaled_dot_product_attention(q, st["kc"][li][:, :, :klen, :], st["vc"][li][:, :, :klen, :], is_causal=False, enable_gqa=True)
            ao = ao.transpose(1, 2).contiguous().view(B, S, 4096)
            if li == 0:
                mid_l0 = ao[:, -1, :]
            h = h + _w4a16_lin(ao, V[p + "wo_q"], V[p + "wo_s"], rp and rp[p + "wo"])
            fn = _rmsnorm(h, V[p + "post_norm"], 1e-5)
            gt = _w4a16_lin(fn, V[p + "wg_q"], V[p + "wg_s"], rp and rp[p + "wg"])
            up = _w4a16_lin(fn, V[p + "wu_q"], V[p + "wu_s"], rp and rp[p + "wu"])
            h = h + _w4a16_lin((F.silu(gt.float()) * up.float()).to(torch.bfloat16), V[p + "wd_q"], V[p + "wd_s"], rp and rp[p + "wd"])
        torch.mm(_rmsnorm(h[:, -1, :], V["fnorm"], 1e-5), V["lm_head"].t(), out=out_slot)
        fused_argmax_finite(out_slot, ids_slot, sfin_slot, 0, 0.0)
        return out_slot, mid_l0
    def _step_2_gemma4(self, st: dict, tok: torch.Tensor, pos: torch.Tensor, mask, sfin_slot: torch.Tensor,
                       ids_slot: torch.Tensor, out_slot: torch.Tensor, kl_t: torch.Tensor, moe_slot=None):
        V, B, S, is_pf = self.views, st["B"], tok.shape[1], st["is_prefill"]
        h = F.embedding(tok, V["embed"]) * math.sqrt(5376.0); si, gi, M, mid_l0 = 0, 0, B * S, None
        sl_s, sl_g = pos[0] % st["cap_s"], pos[0] % st["cap_g"]
        kl_g = kl_t.shape[0]; kl_s = min(kl_g, st["cap_s"])
        for li in range(60):
            p, is_g = f"l{li}.", (li % 6 == 5); xn = _rmsnorm(h, V[p + "pre_an"], 1e-6)
            dh, hkv = (512, 4) if is_g else (256, 16)
            q = _rmsnorm(F.linear(xn, V[p + "wq"]).view(B, S, 32, dh), V[p + "qn"], 1e-6)
            kr = F.linear(xn, V[p + "wk"]).view(B, S, hkv, dh); k = _rmsnorm(kr, V[p + "kn"], 1e-6)
            vr = kr if is_g else F.linear(xn, V[p + "wv"]).view(B, S, hkv, dh)
            v = F.rms_norm(vr, (dh,), None, 1e-6)
            cs, sn = (st["cos_g"], st["sin_g"]) if is_g else (st["cos_s"], st["sin_s"])
            qh = _apply_rope_neox(q, cs, sn, pos).transpose(1, 2)
            kh = _apply_rope_neox(k, cs, sn, pos).transpose(1, 2); vh = v.transpose(1, 2)
            kcb, vcb = (st["kg"][gi], st["vg"][gi]) if is_g else (st["ks"][si], st["vs"][si])
            if is_pf:
                kcb[:, :, :S, :] = kh; vcb[:, :, :S, :] = vh
                ao = F.scaled_dot_product_attention(qh, kh, vh, is_causal=True, scale=1.0, enable_gqa=True)
            else:
                sl_i, kl_i = (sl_g, kl_g) if is_g else (sl_s, kl_s)
                kcb.index_copy_(2, sl_i, kh); vcb.index_copy_(2, sl_i, vh)
                ao = F.scaled_dot_product_attention(qh, kcb[:, :, :kl_i, :], vcb[:, :, :kl_i, :], is_causal=False, scale=1.0, enable_gqa=True)
            ao = ao.transpose(1, 2).contiguous().view(B, S, -1)
            if li == 0:
                mid_l0 = ao[:, -1, :5376]
            h = (h.float() + _rmsnorm(F.linear(ao, V[p + "wo"]), V[p + "post_an"], 1e-6).float()).to(torch.bfloat16)
            fn = _rmsnorm(h, V[p + "pre_fn"], 1e-6).reshape(M, 5376)
            if M == 1:
                act = torch.empty((1, 21504), dtype=torch.bfloat16, device=self.dev)
                mo = torch.empty((1, 5376), dtype=torch.bfloat16, device=self.dev)
                _triton_nvfp4_geglu_b1[(21504,)](fn, V[p + "qg"], V[p + "sg"], 0.5, V[p + "qu"], V[p + "su"], 0.5, act, self.e2m1_lut, self.e4m3_lut, 21504, 5376, BLOCK_K=256)
                _triton_nvfp4_down_b1[(5376,)](act, V[p + "qd"], V[p + "sd"], 0.5, mo, self.e2m1_lut, self.e4m3_lut, 5376, 21504, BLOCK_K=256)
                mo = mo.view(B, S, 5376)
            elif st.get("use_fused_nvfp4"):
                act = (F.gelu(_nvfp4_gemm_fused(fn, V[p + "qg"], V[p + "sg"], 0.5).float(), approximate="tanh") * _nvfp4_gemm_fused(fn, V[p + "qu"], V[p + "su"], 0.5).float()).to(torch.bfloat16)
                mo = _nvfp4_gemm_fused(act, V[p + "qd"], V[p + "sd"], 0.5).view(B, S, 5376)
            else:
                wg = _nvfp4_dq_fast(V[p + "qg"], V[p + "sg"], self.e2m1_lut, self.e4m3_lut, 0.5)
                wu = _nvfp4_dq_fast(V[p + "qu"], V[p + "su"], self.e2m1_lut, self.e4m3_lut, 0.5)
                act = (F.gelu(F.linear(fn, wg).float(), approximate="tanh") * F.linear(fn, wu).float()).to(torch.bfloat16)
                wd = _nvfp4_dq_fast(V[p + "qd"], V[p + "sd"], self.e2m1_lut, self.e4m3_lut, 0.5)
                mo = F.linear(act, wd).view(B, S, 5376)
            h = ((h.float() + _rmsnorm(mo, V[p + "post_fn"], 1e-6).float()) * V[p + "lsc"].float()).to(torch.bfloat16)
            if is_g:
                gi += 1
            else:
                si += 1
        torch.mm(_rmsnorm(h[:, -1, :], V["fnorm"], 1e-6), V["embed"].t(), out=out_slot)
        fused_argmax_finite(out_slot, ids_slot, sfin_slot, 0, 30.0)
        return out_slot, mid_l0
    def _step_3_gptoss(self, st: dict, tok: torch.Tensor, pos: torch.Tensor, mask, sfin_slot: torch.Tensor,
                       ids_slot: torch.Tensor, out_slot: torch.Tensor, kl_t: torch.Tensor, moe_slot=None):
        V, B, S, is_pf = self.views, st["B"], tok.shape[1], st["is_prefill"]; M, mk, mid_l0 = B * S, B * S * 4, None
        h = F.embedding(tok, V["embed"]).reshape(M, 2880); st["sl_buf"].copy_(mask)
        use_grouped = M >= 8; max_tiles = triton.cdiv(mk, 16)
        slot_s, slot_g = pos[0] % st["cap_s"], pos[0] % st["cap_g"]
        for li in range(36):
            p, is_sl = f"l{li}.", (li % 2 == 0); win = 128 if is_sl else 0
            cap = st["cap_s"] if is_sl else st["cap_g"]
            _triton_add_rmsnorm[(M,)](h, h, V[p + "in_norm"], st["xn_buf"], D=2880, EPS=1e-5, HAS_DELTA=False, BLOCK_D=4096, num_warps=8)
            qkv = F.linear(st["xn_buf"], V[p + "wqkv"], V[p + "bqkv"]).view(B, S, -1)
            q = _apply_rope_neox(qkv[..., :4096].view(B, S, 64, 64), st["cos_t"], st["sin_t"], pos).contiguous()
            k = _apply_rope_neox(qkv[..., 4096:4608].view(B, S, 8, 64), st["cos_t"], st["sin_t"], pos)
            v = qkv[..., 4608:].view(B, S, 8, 64); sl_i = slot_s if is_sl else slot_g
            st["kc"][li].index_copy_(1, sl_i, k); st["vc"][li].index_copy_(1, sl_i, v)
            ao_t = st["ao_buf_l0"] if li == 0 else st["ao_buf"]
            if is_pf:
                _triton_sink_attn_prefill[(triton.cdiv(S, 64), B * 64)](
                    q, st["kc"][li], st["vc"][li], V[p + "sinks"], ao_t,
                    S, 0, cap, Hq=64, Hkv=8, D=64, WINDOW=win, BLOCK_M=64, BLOCK_N=64,
                )
            else:
                sp = 1 if win > 0 else st["nsp"]
                _triton_sink_attn_decode[(sp, 8, B)](
                    q, st["kc"][li], st["vc"][li], V[p + "sinks"], st["sl_buf"], ao_t, st["so_buf"], st["sml_buf"],
                    cap, Hq=64, Hkv=8, D=64, WINDOW=win, NSPLITS=sp, BLOCK_N=32, GQA=8,
                )
                if sp > 1:
                    _triton_sink_attn_reduce[(64, B)](st["so_buf"], st["sml_buf"], V[p + "sinks"], ao_t, Hq=64, D=64, NSPLITS=sp)
            ao2 = ao_t.view(M, 4096)
            if li == 0:
                mid_l0 = ao_t[:, -1, :, :].reshape(B, 4096)
            op = F.linear(ao2, V[p + "wo"], V[p + "bo"])
            _triton_add_rmsnorm[(M,)](h, op, V[p + "post_norm"], st["xn_buf"], D=2880, EPS=1e-5, HAS_DELTA=True, BLOCK_D=4096, num_warps=8)
            rl = F.linear(st["xn_buf"], V[p + "wr"]).float() + V[p + "br"].float(); tv, ti = torch.topk(rl, 4, dim=-1)
            tw, ti32 = torch.softmax(tv, dim=-1).contiguous(), ti.to(torch.int32).contiguous()
            if moe_slot is not None:
                moe_slot[li].copy_(ti32.view(-1))
            if use_grouped:
                flat_e = ti.view(-1); oh = F.one_hot(flat_e, num_classes=128).to(torch.int32)
                counts = oh.sum(dim=0, dtype=torch.int32)
                offsets = torch.cumsum(counts, dim=0, dtype=torch.int32) - counts
                rank = torch.cumsum(oh, dim=0, dtype=torch.int32) - 1
                st["order_buf"].scatter_(0, (offsets[flat_e] + rank[st["slot_l"], flat_e]).to(torch.long), st["slot_i"])
                _triton_mxfp4_moe_gate_up_grouped[(triton.cdiv(2880, 128), 128, max_tiles)](
                    st["xn_buf"], V[p + "gub"], V[p + "gus"], V[p + "gubi"], st["order_buf"], offsets, counts, st["act_buf"],
                    I=2880, K=2880, K_TOP=4, ALPHA=1.702, LIMIT=7.0, BLOCK_M=16, BLOCK_N=128, num_warps=8,
                )
                _triton_mxfp4_moe_down_grouped[(triton.cdiv(2880, 128), 128, max_tiles)](
                    st["act_buf"], V[p + "db"], V[p + "ds"], V[p + "dbi"], st["order_buf"], offsets, counts, tw.view(-1), st["out_slots"],
                    N=2880, K=2880, BLOCK_M=16, BLOCK_N=128, num_warps=8,
                )
            else:
                _triton_mxfp4_moe_gate_up_decode[(triton.cdiv(2880, 32), mk)](
                    st["xn_buf"], V[p + "gub"], V[p + "gus"], V[p + "gubi"], ti32.view(-1), st["act_buf"],
                    I=2880, K=2880, K_TOP=4, ALPHA=1.702, LIMIT=7.0, BLOCK_N=32,
                )
                _triton_mxfp4_moe_down_decode[(triton.cdiv(2880, 32), mk)](
                    st["act_buf"], V[p + "db"], V[p + "ds"], V[p + "dbi"], ti32.view(-1), tw.view(-1), st["out_slots"],
                    N=2880, K=2880, BLOCK_N=32,
                )
            _triton_moe_combine_add[(M,)](h, st["out_slots"], D=2880, K_TOP=4, BLOCK_D=4096, num_warps=8)
        torch.mm(_rmsnorm(h.view(B, S, 2880)[:, -1, :], V["fnorm"], 1e-5), V["lm_head"].t(), out=out_slot)
        fused_argmax_finite(out_slot, ids_slot, sfin_slot, 0, 0.0)
        return out_slot, mid_l0
    def _step_1a_deepseek(self, st: dict, tok: torch.Tensor, pos: torch.Tensor, mask, sfin_slot: torch.Tensor,
                          ids_slot: torch.Tensor, out_slot: torch.Tensor, kl_t: torch.Tensor, moe_slot=None):
        V, B, S, is_pf, rp = self.views, st["B"], tok.shape[1], st["is_prefill"], st["repacked"]
        h = F.embedding(tok, V["embed"]); slot_idx, mid_l0 = pos[0], None
        for li in range(8):
            p = f"l{li}."; xn = _rmsnorm(h, V[p + "in_norm"], 1e-6)
            qa = _rmsnorm(F.linear(xn, V[p + "wqa"]), V[p + "qn"], 1e-6)
            qb = F.linear(qa, V[p + "wqb"]).view(B, S, 32, 192)
            qn, qp = qb[..., :128], _apply_rope_interleaved(qb[..., 128:], st["cos_t"], st["sin_t"], pos)
            kva = F.linear(xn, V[p + "wkva"]); ckv = _rmsnorm(kva[..., :512], V[p + "kvn"], 1e-6)
            kpe = _apply_rope_interleaved(kva[..., 512:].view(B, S, 1, 64), st["cos_t"], st["sin_t"], pos).squeeze(2)
            if st["is_fp8"]:
                amax = ckv.float().abs().amax(dim=-1)
                sc = torch.where(amax <= 0.0, torch.ones_like(amax), torch.pow(2.0, torch.ceil(torch.log2(amax / 448.0))))
                q8 = (ckv.float() / sc.unsqueeze(-1)).clamp(-448.0, 448.0).to(torch.float8_e4m3fn).view(torch.uint8)
                st["ckv_fp8"][li].index_copy_(1, slot_idx, q8); st["ckv_sc"][li].index_copy_(1, slot_idx, sc)
                ckv_all = None if (st.get("use_fused_fp8mla") and not is_pf) else (st["ckv_fp8"][li].view(torch.float8_e4m3fn).float() * st["ckv_sc"][li].unsqueeze(-1)).to(torch.bfloat16)
            else:
                st["ckv_bf16"][li].index_copy_(1, slot_idx, ckv); ckv_all = st["ckv_bf16"][li]
            st["kpe_bf16"][li].index_copy_(1, slot_idx, kpe)
            if is_pf:
                kvb = F.linear(ckv_all, V[p + "wkvb"]).view(B, S, 32, 256)
                kk = torch.cat([kvb[..., :128], st["kpe_bf16"][li].unsqueeze(2).expand(-1, -1, 32, -1)], dim=-1)
                ao = F.scaled_dot_product_attention(torch.cat([qn, qp], dim=-1).transpose(1, 2), kk.transpose(1, 2), kvb[..., 128:].transpose(1, 2), is_causal=True, scale=st["sm_scale"]).transpose(1, 2).contiguous().view(B, S, 4096)
            elif st.get("use_fused_fp8mla") and st["is_fp8"]:
                wkvb = V[p + "wkvb"].view(32, 256, 512); q_abs = torch.einsum("bshd,hdk->bshk", qn, wkvb[:, :128, :]).contiguous()
                o_lat = torch.empty((B, 1, 32, 512), dtype=torch.bfloat16, device=self.dev)
                _triton_mla_fp8kv_decode_kernel[(B * 32,)](q_abs, qp.contiguous(), st["ckv_fp8"][li], st["ckv_sc"][li], st["kpe_bf16"][li], self.e4m3_lut, o_lat, B, st["cap"], 32, kl_t.shape[0], st["sm_scale"], BLOCK_K=16, num_warps=4)
                ao = torch.einsum("bshk,hdk->bshd", o_lat, wkvb[:, 128:, :]).contiguous().view(B, S, 4096)
            else:
                wkvb = V[p + "wkvb"].view(32, 256, 512); q_abs = torch.einsum("bshd,hdk->bshk", qn, wkvb[:, :128, :])
                sc_lat = (torch.einsum("bshk,btk->bhst", q_abs, ckv_all) + torch.einsum("bshr,btr->bhst", qp, st["kpe_bf16"][li])).float() * st["sm_scale"]
                sc_lat = sc_lat.masked_fill(~mask, float("-inf"))
                o_lat = torch.einsum("bhst,btk->bshk", torch.softmax(sc_lat, dim=-1).to(torch.bfloat16), ckv_all)
                ao = torch.einsum("bshk,hdk->bshd", o_lat, wkvb[:, 128:, :]).contiguous().view(B, S, 4096)
            if li == 0:
                mid_l0 = ao[:, -1, :]
            h = h + F.linear(ao, V[p + "wo"]); fn = _rmsnorm(h, V[p + "post_norm"], 1e-6)
            if li == 0:
                h = h + F.linear((F.silu(F.linear(fn, V[p + "dg"]).float()) * F.linear(fn, V[p + "du"]).float()).to(torch.bfloat16), V[p + "dd"])
            else:
                h = h + F.linear((F.silu(F.linear(fn, V[p + "sg"]).float()) * F.linear(fn, V[p + "su"]).float()).to(torch.bfloat16), V[p + "sd"])
                fn2 = fn.reshape(B * S, 4096); s_u = torch.sigmoid(F.linear(fn2, V[p + "wr"]).float())
                sb = s_u + V[p + "rb"].float(); gsc = sb.view(-1, 8, 16).topk(2, dim=-1).values.sum(-1)
                _, gidx = gsc.topk(4, dim=-1); gmask = torch.zeros_like(gsc, dtype=torch.bool).scatter_(1, gidx, True)
                _, eidx = sb.masked_fill(~gmask.repeat_interleave(16, dim=-1), float("-inf")).topk(8, dim=-1)
                ew = ((s_u.gather(1, eidx) / (s_u.gather(1, eidx).sum(-1, keepdim=True) + 1e-20)) * 2.5).contiguous()
                ti32 = eidx.to(torch.int32).contiguous()
                if moe_slot is not None:
                    moe_slot[li - 1].copy_(ti32.view(-1))
                _w4a16_moe_exec(fn2, V[p + "eg_q"], V[p + "eg_s"], V[p + "eu_q"], V[p + "eu_s"],
                                V[p + "ed_q"], V[p + "ed_s"], ti32, ew, h.reshape(B * S, 4096), 8, 1024, 4096, 4096, 0, 1,
                                rp_moe=(rp[p + "moe"] if rp is not None else None))
        torch.mm(_rmsnorm(h[:, -1, :], V["fnorm"], 1e-6), V["lm_head"].t(), out=out_slot)
        fused_argmax_finite(out_slot, ids_slot, sfin_slot, 0, 0.0)
        return out_slot, mid_l0
    def _step_1b_llama4(self, st: dict, tok: torch.Tensor, pos: torch.Tensor, mask, sfin_slot: torch.Tensor,
                        ids_slot: torch.Tensor, out_slot: torch.Tensor, kl_t: torch.Tensor, moe_slot=None):
        V, B, S, is_pf, rp = self.views, st["B"], tok.shape[1], st["is_prefill"], st["repacked"]
        h = F.embedding(tok, V["embed"]); sl_i = pos[0]; klen, mid_l0 = kl_t.shape[0], None
        for li in range(8):
            p = f"l{li}."; xn = _rmsnorm(h, V[p + "in_norm"], 1e-5)
            q = F.linear(xn, V[p + "wq"]).view(B, S, 40, 128); k = F.linear(xn, V[p + "wk"]).view(B, S, 8, 128)
            v = F.linear(xn, V[p + "wv"]).view(B, S, 8, 128)
            if li in (3, 7):
                ts = (torch.log(torch.floor((pos.float() + 1.0) / 8192.0) + 1.0) * 0.1 + 1.0)[:, :, None, None]
                q = (q.float() * ts).to(torch.bfloat16)
            else:
                q, k = _apply_rope_interleaved(q, st["cos_t"], st["sin_t"], pos), _apply_rope_interleaved(k, st["cos_t"], st["sin_t"], pos)
                q = F.rms_norm(q, (128,), None, 1e-5); k = F.rms_norm(k, (128,), None, 1e-5)
            qh, kh, vh = q.transpose(1, 2), k.transpose(1, 2), v.transpose(1, 2)
            if is_pf:
                st["kc"][li][:, :, :S, :] = kh; st["vc"][li][:, :, :S, :] = vh
                ao = F.scaled_dot_product_attention(qh, kh, vh, is_causal=True, enable_gqa=True)
            else:
                st["kc"][li].index_copy_(2, sl_i, kh); st["vc"][li].index_copy_(2, sl_i, vh)
                ao = F.scaled_dot_product_attention(qh, st["kc"][li][:, :, :klen, :], st["vc"][li][:, :, :klen, :], is_causal=False, enable_gqa=True)
            ao = ao.transpose(1, 2).contiguous().view(B, S, 5120)
            if li == 0:
                mid_l0 = ao[:, -1, :]
            h = h + F.linear(ao, V[p + "wo"]); fn = _rmsnorm(h, V[p + "post_norm"], 1e-5)
            if li in (1, 3, 5, 7):
                h = h + F.linear((F.silu(F.linear(fn, V[p + "sg"]).float()) * F.linear(fn, V[p + "su"]).float()).to(torch.bfloat16), V[p + "sd"])
                fn2 = fn.reshape(B * S, 5120); tv, ti = F.linear(fn2, V[p + "wr"]).float().topk(1, dim=-1)
                sw, ti32 = torch.sigmoid(tv).contiguous(), ti.to(torch.int32).contiguous()
                if moe_slot is not None:
                    moe_slot[li // 2].copy_(ti32.view(-1))
                _w4a16_moe_exec(fn2, V[p + "eg_q"], V[p + "eg_s"], V[p + "eu_q"], V[p + "eu_s"],
                                V[p + "ed_q"], V[p + "ed_s"], ti32, sw, h.reshape(B * S, 5120), 1, 2048, 5120, 5120, 1, 0,
                                rp_moe=(rp[p + "moe"] if rp is not None else None))
            else:
                h = h + F.linear((F.silu(F.linear(fn, V[p + "dg"]).float()) * F.linear(fn, V[p + "du"]).float()).to(torch.bfloat16), V[p + "dd"])
        torch.mm(_rmsnorm(h[:, -1, :], V["fnorm"], 1e-5), V["lm_head"].t(), out=out_slot)
        fused_argmax_finite(out_slot, ids_slot, sfin_slot, 0, 0.0)
        return out_slot, mid_l0
    def _prep_step_inputs(self, st: dict):
        steps, B, is_pf, ctx = st["steps"], st["B"], st["is_prefill"], st["ctx"]; ins = []
        for si in range(steps):
            tok = st["toks"] if is_pf else st["toks"][si:si + 1].T.contiguous(); S = tok.shape[1]
            pb = 0 if is_pf else (ctx + si)
            pos = torch.arange(pb, pb + S, device=self.dev, dtype=torch.long)[None, :].expand(B, S).contiguous()
            if st["suite"] == "3_gptoss":
                mk = torch.full((B,), pb + S, dtype=torch.int32, device=self.dev)
            elif st["suite"] == "1a_deepseek" and not is_pf:
                mk = (torch.arange(st["cap"], device=self.dev) < (pb + 1))[None, None, None, :]
            else:
                mk = None
            kl_t = torch.empty((pb + 1,), dtype=torch.int8, device=self.dev)
            mid_s = st["mid_ring"][0] if si == 0 else None
            moe_s = st["moe_ids_ring"][si] if st["moe_ids_ring"] is not None else None
            ins.append((tok, pos, mk, st["sfin"][si:si + 1], st["ids_ring"][si], st["logits_ring"][si], mid_s, kl_t, moe_s))
        st["step_ins"] = ins
    def _step_serving(self, st: dict, step_i: int) -> torch.Tensor:
        tok, pos, mk, sf, ids, out_s, mid_s, kl_t, moe_s = st["step_ins"][step_i]
        out, mid_l0 = {"1a_deepseek": self._step_1a_deepseek, "1b_llama4": self._step_1b_llama4,
                       "2_gemma4": self._step_2_gemma4, "3_gptoss": self._step_3_gptoss,
                       "4a_llama31": self._step_4a_llama31}[st["suite"]](st, tok, pos, mk, sf, ids, out_s, kl_t, moe_s)
        if step_i == 0 and mid_l0 is not None:
            st["mid_ring"][0].copy_(mid_l0)
        return out
    def handle_prep_cell(self, req: dict) -> dict:
        mode = req.get("mode", "eager")
        c_key = (req["suite"], int(req["B"]), int(req["ctx"]), bool(req.get("is_prefill", False)), int(req["steps"]), bool(req.get("fp8_kv", False)), mode)
        if self.cell is not None and self.cell.get("_key") == c_key:
            return {"ok": True, "status": "ready", "repacked_vram_delta": self.cell["repacked_vram_delta"], "actual_compile_mode": self.cell.get("actual_compile_mode", ""),
                    "cg_captured": bool(self.cell["graph"] is not None), "max_reserved_bytes": int(torch.cuda.max_memory_reserved(self.dev))}
        if (mode.endswith("+cg") and self.cell is not None and self.cell.get("_key")[:-1] == c_key[:-1]
                and self.cell.get("_key")[-1] == mode[:-3] and self.cell.get("compiled_fn") is not None):
            st = self.cell; fn_c = st["compiled_fn"]
            try:
                with torch.inference_mode():
                    self._restore_serving_state(st); g = torch.cuda.CUDAGraph()
                    with torch.cuda.graph(g):
                        for si in range(st["steps"]):
                            tok, pos, mk, sf, ids, out_s, mid_s, kl_t, moe_s = st["step_ins"][si]
                            out, mid_l0 = fn_c(tok, pos, mk, sf, ids, out_s, kl_t, moe_s)
                            if si == 0 and mid_l0 is not None:
                                st["mid_ring"][0].copy_(mid_l0)
                            st["last_logits"] = out
                    st["graph"] = g; st["_key"] = c_key; torch.cuda.synchronize(self.dev)
                return {"ok": True, "status": "ready", "repacked_vram_delta": st["repacked_vram_delta"], "actual_compile_mode": st.get("actual_compile_mode", ""),
                        "cg_captured": True, "max_reserved_bytes": int(torch.cuda.max_memory_reserved(self.dev))}
            except Exception as exc:
                return {"ok": False, "status": "unsupported", "error": str(exc)}
        self.cell = None; torch._dynamo.reset()
        try:
            torch._inductor.cudagraph_trees.reset_cudagraph_trees()
        except Exception:
            pass
        gc.collect(); torch.cuda.empty_cache()
        try:
            st = self._build_serving_cell(req); st["_key"] = c_key; self._prep_step_inputs(st)
        except torch.OutOfMemoryError as exc:
            return {"ok": False, "status": "unsupported", "oom": True, "error": str(exc),
                    "max_reserved_bytes": int(torch.cuda.max_memory_reserved(self.dev))}
        self.cell = st
        st["use_fused_nvfp4"] = mode.startswith("fused_nvfp4")
        st["use_fused_fp8mla"] = mode.startswith("fused_fp8mla")
        with torch.inference_mode():
            if mode.startswith("int4pack"):
                try:
                    self._build_int4pack(st)
                except torch.OutOfMemoryError as exc:
                    return {"ok": False, "status": "unsupported", "oom": True, "error": str(exc),
                            "max_reserved_bytes": int(torch.cuda.max_memory_reserved(self.dev))}
                except Exception as exc:
                    return {"ok": False, "status": "unsupported", "error": str(exc)}
            self._restore_serving_state(st)
            sub = mode.split(":", 1)[1] if (mode.startswith("int4pack:") or mode.startswith("fused_nvfp4:") or mode.startswith("fused_fp8mla:")) else mode
            wn = 1 if sub in ("eager", "int4pack") else 2
            ws = min(2, st["steps"]) if sub in ("eager", "int4pack") else st["steps"]
            for _ in range(wn):
                self._restore_serving_state(st)
                for si in range(ws):
                    st["last_logits"] = self._step_serving(st, si)
            torch.cuda.synchronize(self.dev); torch.cuda.empty_cache()
            if sub.startswith("compile:"):
                raw_cm = sub.split(":", 1)[1]
                want_cg = raw_cm.endswith("+cg")
                imode = raw_cm[:-3] if want_cg else raw_cm
                st["actual_compile_mode"] = imode
                try:
                    step_fn = {"1a_deepseek": self._step_1a_deepseek, "1b_llama4": self._step_1b_llama4,
                               "2_gemma4": self._step_2_gemma4, "3_gptoss": self._step_3_gptoss,
                               "4a_llama31": self._step_4a_llama31}[st["suite"]]
                    fn_c = torch.compile(lambda tk, ps, mk, sf, idr, lo, kl, ms: step_fn(st, tk, ps, mk, sf, idr, lo, kl, ms),
                                         fullgraph=True, mode=imode, dynamic=None)
                    if not st["is_prefill"]:
                        for _t in st["step_ins"]:
                            torch._dynamo.maybe_mark_dynamic(_t[7], 0)
                    for _ in range(2):
                        self._restore_serving_state(st)
                        for si in range(st["steps"]):
                            tok, pos, mk, sf, ids, out_s, mid_s, kl_t, moe_s = st["step_ins"][si]
                            out, mid_l0 = fn_c(tok, pos, mk, sf, ids, out_s, kl_t, moe_s)
                            if si == 0 and mid_l0 is not None:
                                st["mid_ring"][0].copy_(mid_l0)
                            st["last_logits"] = out
                    st["compiled_fn"] = fn_c; torch.cuda.synchronize(self.dev)
                    if want_cg:
                        self._restore_serving_state(st); g = torch.cuda.CUDAGraph()
                        with torch.cuda.graph(g):
                            for si in range(st["steps"]):
                                tok, pos, mk, sf, ids, out_s, mid_s, kl_t, moe_s = st["step_ins"][si]
                                out, mid_l0 = fn_c(tok, pos, mk, sf, ids, out_s, kl_t, moe_s)
                                if si == 0 and mid_l0 is not None:
                                    st["mid_ring"][0].copy_(mid_l0)
                                st["last_logits"] = out
                        st["graph"] = g; torch.cuda.synchronize(self.dev)
                except torch.OutOfMemoryError as exc:
                    return {"ok": False, "status": "unsupported", "oom": True, "error": str(exc),
                            "max_reserved_bytes": int(torch.cuda.max_memory_reserved(self.dev))}
                except Exception as exc:
                    return {"ok": False, "status": "unsupported", "error": str(exc)}
            elif sub == "cudagraph":
                st["actual_compile_mode"] = ""
                try:
                    self._restore_serving_state(st); g = torch.cuda.CUDAGraph()
                    with torch.cuda.graph(g):
                        for si in range(st["steps"]):
                            st["last_logits"] = self._step_serving(st, si)
                    st["graph"] = g; torch.cuda.synchronize(self.dev)
                except torch.OutOfMemoryError as exc:
                    return {"ok": False, "status": "unsupported", "oom": True, "error": str(exc),
                            "max_reserved_bytes": int(torch.cuda.max_memory_reserved(self.dev))}
                except Exception as exc:
                    return {"ok": False, "status": "unsupported", "error": str(exc)}
            else:
                st["actual_compile_mode"] = ""
        return {"ok": True, "status": "ready", "repacked_vram_delta": st["repacked_vram_delta"],
                "actual_compile_mode": st.get("actual_compile_mode", ""),
                "cg_captured": bool(st["graph"] is not None),
                "max_reserved_bytes": int(torch.cuda.max_memory_reserved(self.dev))}
    def handle_run_cut(self, _req: dict) -> dict:
        st = self.cell
        with torch.inference_mode():
            self._restore_serving_state(st); self._flush_l2()
            torch.cuda.synchronize(self.dev); ms0 = torch.cuda.memory_stats(self.dev)
            seg0, alloc0, res0 = int(ms0["segment.all.allocated"]), int(ms0["allocation.all.allocated"]), int(torch.cuda.memory_reserved(self.dev))
            e0, e1 = torch.cuda.Event(enable_timing=True), torch.cuda.Event(enable_timing=True)
            t0 = time.perf_counter(); e0.record()
            if st["graph"] is not None:
                st["graph"].replay()
            elif st["compiled_fn"] is not None:
                for si in range(st["steps"]):
                    tok, pos, mk, sf, ids, out_s, mid_s, kl_t, moe_s = st["step_ins"][si]
                    out, mid_l0 = st["compiled_fn"](tok, pos, mk, sf, ids, out_s, kl_t, moe_s)
                    if si == 0 and mid_l0 is not None:
                        st["mid_ring"][0].copy_(mid_l0)
                    st["last_logits"] = out
            else:
                for si in range(st["steps"]):
                    st["last_logits"] = self._step_serving(st, si)
            e1.record(); torch.cuda.synchronize(self.dev)
            wall_ms, gpu_ms = (time.perf_counter() - t0) * 1000.0, float(e0.elapsed_time(e1))
            ms1 = torch.cuda.memory_stats(self.dev); res1 = int(torch.cuda.memory_reserved(self.dev))
            fin_ok = bool(st["sfin"].min().item() == 1) and bool(torch.isfinite(st["last_logits"]).all().item())
        return {"ok": True, "gpu_ms": gpu_ms, "wall_ms": wall_ms, "finite_ok": fin_ok,
                "seg_delta": int(ms1["segment.all.allocated"]) - seg0, "alloc_delta": int(ms1["allocation.all.allocated"]) - alloc0,
                "res_delta": res1 - res0, "max_reserved_bytes": int(torch.cuda.max_memory_reserved(self.dev))}
    def handle_parity_dump(self, req: dict) -> dict:
        st, out_dir, tag = self.cell, req["out_dir"], req["tag"]; os.makedirs(out_dir, exist_ok=True)
        dump_all = bool(req.get("dump_all_steps", False))
        with torch.inference_mode():
            self._restore_serving_state(st)
            kv_sig = []
            def _u16(t):
                return int(t.view(torch.uint16).item())
            if st["suite"] == "1a_deepseek":
                for li in range(8):
                    tc, tp = (st["ckv_fp8"][li] if st["is_fp8"] else st["ckv_bf16"][li]), st["kpe_bf16"][li]
                    p1, p2 = min(1, tc.shape[1] - 1), min(128, tc.shape[1] - 1)
                    kv_sig.extend([int(tc[0, p1, 0].item()) if st["is_fp8"] else _u16(tc[0, p1, 0]),
                                   int(tc[0, p2, 0].item()) if st["is_fp8"] else _u16(tc[0, p2, 0]), _u16(tp[0, p1, 0]), _u16(tp[0, p2, 0])])
            elif st["suite"] in ("1b_llama4", "4a_llama31"):
                for li in range(len(st["kc"])):
                    tk, tv = st["kc"][li], st["vc"][li]; p1, p2 = min(1, tk.shape[2] - 1), min(128, tk.shape[2] - 1)
                    kv_sig.extend([_u16(tk[0, 0, p1, 0]), _u16(tk[0, 0, p2, 0]), _u16(tv[0, 0, p1, 0]), _u16(tv[0, 0, p2, 0])])
            elif st["suite"] == "2_gemma4":
                si2, gi2 = 0, 0
                for li in range(60):
                    is_g = (li % 6 == 5); tk, tv = (st["kg"][gi2], st["vg"][gi2]) if is_g else (st["ks"][si2], st["vs"][si2])
                    gi2 += int(is_g); si2 += int(not is_g); p1, p2 = min(1, tk.shape[2] - 1), min(128, tk.shape[2] - 1)
                    kv_sig.extend([_u16(tk[0, 0, p1, 0]), _u16(tk[0, 0, p2, 0]), _u16(tv[0, 0, p1, 0]), _u16(tv[0, 0, p2, 0])])
            elif st["suite"] == "3_gptoss":
                for li in range(36):
                    tk, tv = st["kc"][li], st["vc"][li]; p1, p2 = min(1, tk.shape[1] - 1), min(128, tk.shape[1] - 1)
                    kv_sig.extend([_u16(tk[0, p1, 0, 0]), _u16(tk[0, p2, 0, 0]), _u16(tv[0, p1, 0, 0]), _u16(tv[0, p2, 0, 0])])
            if st["graph"] is not None:
                st["graph"].replay()
            elif st["compiled_fn"] is not None:
                for si in range(st["steps"]):
                    tok, pos, mk, sf, ids, out_s, mid_s, kl_t, moe_s = st["step_ins"][si]
                    _, mid_l0 = st["compiled_fn"](tok, pos, mk, sf, ids, out_s, kl_t, moe_s)
                    if si == 0 and mid_l0 is not None:
                        st["mid_ring"][0].copy_(mid_l0)
            else:
                for si in range(st["steps"]):
                    self._step_serving(st, si)
            torch.cuda.synchronize(self.dev)
            dev_ids = st["ids_ring"].cpu().tolist()
            for si in range(st["steps"]):
                if si == st["steps"] - 1 or dump_all:
                    st["logits_ring"][si].float().cpu().contiguous().numpy().tofile(os.path.join(out_dir, f"{tag}_s{si}.f32"))
            nbytes = int(st["logits_ring"][0].numel() * 4)
            st["mid_ring"][0].float().cpu().contiguous().numpy().tofile(os.path.join(out_dir, f"{tag}_mid.f32"))
            mid_bytes = int(st["mid_ring"][0].numel() * 4); moe_tel = {}
            if st["moe_ids_ring"] is not None:
                tr = st["moe_ids_ring"].cpu(); h = hashlib.sha256(); act_cnts, tok_means, mx_t = [], [], 0
                for si in range(tr.shape[0]):
                    for mi in range(tr.shape[1]):
                        t = tr[si, mi]; h.update(t.numpy().tobytes()); uniq, cnts = torch.unique(t, return_counts=True)
                        act_cnts.append(float(uniq.numel())); tok_means.append(float(cnts.float().mean().item())); mx_t = max(mx_t, int(cnts.max().item()))
                moe_tel = {"active_experts_per_layer_mean": sum(act_cnts) / len(act_cnts), "tokens_per_active_expert_mean": sum(tok_means) / len(tok_means),
                           "max_tokens_per_expert": mx_t, "router_trace_sha256": h.hexdigest(), "captured_from_selected_path": True, "steps_captured": int(tr.shape[0])}
            torch.cuda.synchronize(self.dev)
        return {"ok": True, "steps": st["steps"], "nbytes_last": nbytes, "mid_bytes": mid_bytes,
                "device_ids": dev_ids, "moe_telemetry": moe_tel, "kv_prefix_sig": kv_sig}
    def handle_train_4b(self, req: dict) -> dict:
        cmd = req["subcmd"]
        if cmd == "init":
            torch.backends.cuda.matmul.allow_tf32 = False; torch.backends.cudnn.allow_tf32 = False
            torch.manual_seed(20261222); model = PairedLlama6L().to(self.dev)
            init_dir = req["init_dir"]; ordered = [model.embed, model.final_norm, model.lm_head]
            for ly in model.layers:
                ordered.extend([ly["in_norm"], ly["post_norm"], ly["wqkv"], ly["wo"], ly["wgu"], ly["wd"]])
            for idx, p in enumerate(ordered):
                raw = open(os.path.join(init_dir, f"p_{idx}.f32"), "rb").read()
                p.data.copy_(torch.frombuffer(bytearray(raw), dtype=torch.float32).view_as(p).to(self.dev))
            opt = torch.optim.AdamW(model.parameters(), lr=3e-4, betas=(0.9, 0.95), eps=1e-8, weight_decay=0.1, fused=True, capturable=True)
            bx = torch.frombuffer(bytearray(open(os.path.join(init_dir, "bx.i32"), "rb").read()), dtype=torch.int32).view(500, 8, 512).long().to(self.dev)
            by = torch.frombuffer(bytearray(open(os.path.join(init_dir, "by.i32"), "rb").read()), dtype=torch.int32).view(500, 8, 512).long().to(self.dev)
            snap_p = [p.data.clone() for p in model.parameters()]
            self.tr_state = {"model": model, "opt": opt, "ordered": ordered, "bx": bx, "by": by, "snap_p": snap_p,
                             "fn": model, "graph": None, "mode": "eager",
                             "step_losses": torch.zeros(10, dtype=torch.float32, device=self.dev),
                             "step_gnorms": torch.zeros(10, dtype=torch.float32, device=self.dev)}
            torch.cuda.synchronize(self.dev)
            return {"ok": True, "n_params": sum(p.numel() for p in model.parameters())}
        ts = self.tr_state; model, opt = ts["model"], ts["opt"]
        if cmd == "phase1_500":
            for p, sp in zip(model.parameters(), ts["snap_p"]):
                p.data.copy_(sp)
            opt.state.clear(); ckpts, nan_cnt = [], 0
            torch.cuda.synchronize(self.dev); t0 = time.perf_counter()
            for s in range(500):
                opt.zero_grad(set_to_none=False); loss = model(ts["bx"][s], ts["by"][s])
                loss.backward(); gn = torch.nn.utils.clip_grad_norm_(model.parameters(), 1.0)
                opt.step(); lv, gv = float(loss.item()), float(gn.item())
                if not (math.isfinite(lv) and math.isfinite(gv)):
                    nan_cnt += 1
                if s % 25 == 0 or s == 499:
                    ckpts.append({"step": s, "loss": lv, "grad_norm": gv})
            torch.cuda.synchronize(self.dev)
            return {"ok": True, "cold_to_500_s": time.perf_counter() - t0, "nan_count": nan_cnt,
                    "trajectory": ckpts, "max_reserved_bytes": int(torch.cuda.max_memory_reserved(self.dev))}
        return self._train_4b_replay(cmd, req, ts)
    def _train_4b_replay(self, cmd: str, req: dict, ts: dict) -> dict:
        model, opt = ts["model"], ts["opt"]
        if cmd == "prep_replay":
            mode = req.get("mode", "eager"); ts["mode"], ts["graph"], ts["fn"] = mode, None, model
            torch._dynamo.reset(); gc.collect()
            torch.cuda.empty_cache(); fn = model
            if mode.startswith("compile:") or mode == "compile_full_step_cudagraph":
                cmode = "default" if mode == "compile_full_step_cudagraph" else mode.split(":", 1)[1]
                try:
                    fn = torch.compile(model, fullgraph=True, mode=cmode)
                except Exception as exc:
                    return {"ok": False, "status": "unsupported", "error": str(exc)}
            ts["fn"] = fn; s_cap = torch.cuda.Stream(device=self.dev)
            s_cap.wait_stream(torch.cuda.current_stream(self.dev))
            with torch.cuda.stream(s_cap):
                for p, sp in zip(model.parameters(), ts["snap_p"]):
                    p.data.copy_(sp)
                opt.state.clear()
                for _w in range(2):
                    opt.zero_grad(set_to_none=False); loss = fn(ts["bx"][0], ts["by"][0])
                    loss.backward(); torch.nn.utils.clip_grad_norm_(model.parameters(), 1.0)
                    opt.step()
            torch.cuda.current_stream(self.dev).wait_stream(s_cap); torch.cuda.synchronize(self.dev)
            if mode in ("full_step_cudagraph", "compile_full_step_cudagraph"):
                try:
                    self._restore_train_state(ts); g = torch.cuda.CUDAGraph()
                    with torch.cuda.graph(g, stream=s_cap):
                        for s in range(10):
                            opt.zero_grad(set_to_none=False); l = fn(ts["bx"][s], ts["by"][s])
                            l.backward(); gn = torch.nn.utils.clip_grad_norm_(model.parameters(), 1.0)
                            opt.step(); ts["step_losses"][s] = l.detach()
                            ts["step_gnorms"][s] = gn.detach()
                    ts["graph"] = g; torch.cuda.synchronize(self.dev)
                except Exception as exc:
                    return {"ok": False, "status": "unsupported", "error": str(exc)}
            return {"ok": True, "status": "ready", "max_reserved_bytes": int(torch.cuda.max_memory_reserved(self.dev))}
        if cmd == "run_replay_cut":
            self._restore_train_state(ts); self._flush_l2()
            torch.cuda.synchronize(self.dev); ms0 = torch.cuda.memory_stats(self.dev)
            seg0, res0 = int(ms0["segment.all.allocated"]), int(torch.cuda.memory_reserved(self.dev))
            e0, e1 = torch.cuda.Event(enable_timing=True), torch.cuda.Event(enable_timing=True)
            t0 = time.perf_counter(); e0.record()
            if ts["graph"] is not None:
                ts["graph"].replay()
            else:
                fn = ts["fn"]
                for s in range(10):
                    opt.zero_grad(set_to_none=False); l = fn(ts["bx"][s], ts["by"][s])
                    l.backward(); gn = torch.nn.utils.clip_grad_norm_(model.parameters(), 1.0)
                    opt.step(); ts["step_losses"][s] = l.detach()
                    ts["step_gnorms"][s] = gn.detach()
            e1.record(); torch.cuda.synchronize(self.dev)
            wall_ms, gpu_ms = (time.perf_counter() - t0) * 1000.0, float(e0.elapsed_time(e1))
            ms1 = torch.cuda.memory_stats(self.dev); res1 = int(torch.cuda.memory_reserved(self.dev))
            wg_fin = all(bool(torch.isfinite(p.data).all().item()) and (p.grad is None or bool(torch.isfinite(p.grad).all().item()))
                         for p in model.parameters())
            fin_ok = bool(torch.isfinite(ts["step_losses"]).all().item() and torch.isfinite(ts["step_gnorms"]).all().item() and wg_fin)
            return {"ok": True, "gpu_ms": gpu_ms, "wall_ms": wall_ms, "finite_ok": fin_ok,
                    "seg_delta": int(ms1["segment.all.allocated"]) - seg0,
                    "res_delta": res1 - res0,
                    "max_reserved_bytes": int(torch.cuda.max_memory_reserved(self.dev)),
                    "losses": ts["step_losses"].cpu().tolist(), "gnorms": ts["step_gnorms"].cpu().tolist(),
                    "step_val": int(next(iter(opt.state.values()))["step"].item())}
        if cmd == "dump_opt_state":
            out_dir, tag = req["out_dir"], req.get("tag", "pt"); os.makedirs(out_dir, exist_ok=True)
            with open(os.path.join(out_dir, f"{tag}_w0.f32"), "wb") as fw, \
                 open(os.path.join(out_dir, f"{tag}_m0.f32"), "wb") as fm, \
                 open(os.path.join(out_dir, f"{tag}_v0.f32"), "wb") as fv:
                for p in ts["ordered"]:
                    st_p = opt.state[p]; fw.write(p.data.float().cpu().contiguous().numpy().tobytes())
                    fm.write(st_p["exp_avg"].float().cpu().contiguous().numpy().tobytes())
                    fv.write(st_p["exp_avg_sq"].float().cpu().contiguous().numpy().tobytes())
            return {"ok": True, "step_val": int(opt.state[ts["ordered"][0]]["step"].item())}
        return {"ok": False, "error": f"unknown train_4b subcmd {cmd}"}
    def _restore_train_state(self, ts: dict):
        for p, sp in zip(ts["model"].parameters(), ts["snap_p"]):
            p.data.copy_(sp)
            if p.grad is not None:
                p.grad.zero_()
            if p in ts["opt"].state:
                st_p = ts["opt"].state[p]; st_p["step"].zero_()
                st_p["exp_avg"].zero_(); st_p["exp_avg_sq"].zero_()
def main():
    w = RivalWorker()
    dispatch = {"INFO": w.handle_info, "MAP_SLAB": w.handle_map_slab, "UNMAP_SLAB": w.handle_unmap_slab,
                "NEG_FINITE_TEST": w.handle_neg_finite_test, "PREP_CELL": w.handle_prep_cell,
                "RUN_CUT": w.handle_run_cut, "PARITY_DUMP": w.handle_parity_dump, "TRAIN_4B": w.handle_train_4b}
    for line in sys.stdin:
        line = line.strip()
        if not line:
            continue
        req = json.loads(line); cmd = req.get("cmd", "")
        if cmd == "QUIT":
            sys.stdout.write(json.dumps({"ok": True}) + "\n"); sys.stdout.flush()
            break
        try:
            resp = dispatch[cmd](req)
        except Exception as exc:
            resp = {"ok": False, "error": repr(exc)}
        sys.stdout.write(json.dumps(resp) + "\n"); sys.stdout.flush()
if __name__ == "__main__":
    main()
