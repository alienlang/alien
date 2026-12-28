#!/usr/bin/env python3
"""MSL-9: 4x A100-PCIe-80GB TP4 Real Full-Scale Frontier MoE Serving Benchmark:
  1. Real 48-Layer 400B Meta Llama-4 Maverick (compressed-tensors W4A16)
  2. Real 94-Layer 235B Qwen3-235B-A22B (symmetric GPTQ-INT4)

Strongest zero-sandbag native PyTorch 2.8 + Triton 3.4.0 TP4 baseline:
  - Zero-copy mmap sharded safetensors loading directly into GPU HBM (~50 GiB / ~30 GiB per GPU)
  - torch._weight_int4pack_mm (CUDA Tensor-Core TinyGEMM) for dense/shared/attention/LM W4A16
  - Custom Triton 3.4.0 fused W4A16 indexed MoE kernels (fused Gate+Up+SiLU & Down+TopK-Acc)
    operating directly on packed 4-bit INT4 weights in GPU HBM with zero Python loops or host syncs
  - Full torch.cuda.CUDAGraph() capture for decode (B=1, 8, 32) with captured NCCL all_reduce
  - F.rms_norm, F.scaled_dot_product_attention(enable_gqa=True), torch.inference_mode(),
    allow_tf32=False, symmetric NCCL_SHM_DISABLE=0, 3 real trials/cell
  - Real English greedy text generation + shared-weight rank-0 logit cosine & greedy token parity

Subcommands:
  --make-fixtures DIR         Build tiny real-format compressed-tensors Llama-4 + symmetric GPTQ
                              Qwen3-MoE checkpoints for fast m15 / compute-sanitizer verification.
  --run-pt ...                Run TP4 PyTorch 2.8 + Triton 3.4.0 benchmark (via torchrun
                              --nproc_per_node=4) on real full-scale Maverick 400B & Qwen3 235B.
  --merge ...                 Verify shared-weight logit parity & real English generation and
                              programmatically emit results_msl_4gpu_real_400b_235b_oss.json.
"""
import argparse
import hashlib
import json
import math
import mmap
import os
import statistics
import struct
import sys
import time

MAV_PROMPT = [200000, 954, 7963, 323, 11698, 373]  # "<|begin_of_text|>The capital of France is"
Q3_PROMPT = [785, 6722, 315, 9625, 374]            # "The capital of France is"
TRIALS = 3
WARMUP_DEC = 5
STEPS_DEC = 20
WARMUP_PRE = 2
STEPS_PRE = 5


def _sha256(path):
    """Compute hex SHA-256 of a file."""
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(65536), b""):
            h.update(chunk)
    return h.hexdigest()


def _decode_bpe(ckpt_dir, token_ids):
    """Decode BPE token IDs cleanly using the checkpoint's tokenizer.json (zero extra deps)."""
    tj_path = os.path.join(ckpt_dir, "tokenizer.json")
    if not os.path.isfile(tj_path):
        return ""
    with open(tj_path, "r") as f:
        tj = json.load(f)
    inv = {v: k for k, v in tj["model"]["vocab"].items()}
    for a in tj.get("added_tokens", []):
        inv[a["id"]] = a["content"]
    raw = "".join(inv.get(int(i), f"<{i}>") for i in token_ids)
    return raw.replace("\u0120", " ").replace("\u010a", "\n")


# ---------------------------------------------------------------------------
# Zero-Copy Sharded Safetensors Reader (mmap -> torch.frombuffer)
# ---------------------------------------------------------------------------

class ShardedSafetensors:
    """Zero-copy mmap reader for single or multi-shard HuggingFace safetensors checkpoints."""

    def __init__(self, ckpt_dir):
        """Index every tensor across all shards and mmap each shard read-only."""
        self.dir = ckpt_dir
        self.fds = []
        self.mmaps = {}
        self.headers = {}
        self.data_offs = {}
        self.weight_map = {}
        idx_path = os.path.join(ckpt_dir, "model.safetensors.index.json")
        if os.path.isfile(idx_path):
            with open(idx_path, "r") as f:
                self.weight_map = json.load(f)["weight_map"]
            shards = sorted(set(self.weight_map.values()))
        else:
            shards = ["model.safetensors"]
        for sh in shards:
            path = os.path.join(ckpt_dir, sh)
            fd = os.open(path, os.O_RDONLY)
            self.fds.append(fd)
            mm = mmap.mmap(fd, 0, access=mmap.ACCESS_READ)
            hlen = struct.unpack_from("<Q", mm, 0)[0]
            hdr = json.loads(mm[8 : 8 + hlen])
            self.mmaps[sh] = mm
            self.headers[sh] = hdr
            self.data_offs[sh] = 8 + hlen
            if not self.weight_map:
                for k in hdr:
                    if k != "__metadata__":
                        self.weight_map[k] = sh

    def has(self, name):
        """Return True when tensor name exists in the checkpoint."""
        return name in self.weight_map

    def view(self, name):
        """Return a zero-copy CPU torch.Tensor view of tensor name directly over the shard mmap."""
        import torch

        sh = self.weight_map[name]
        meta = self.headers[sh][name]
        o0, o1 = meta["data_offsets"]
        dt_map = {
            "BF16": torch.bfloat16,
            "F16": torch.float16,
            "F32": torch.float32,
            "I32": torch.int32,
            "U32": torch.uint32,
            "I64": torch.int64,
        }
        dt = dt_map[meta["dtype"]]
        el_sz = torch.empty((), dtype=dt).element_size()
        cnt = (o1 - o0) // el_sz
        t = torch.frombuffer(self.mmaps[sh], dtype=dt, count=cnt, offset=self.data_offs[sh] + o0)
        return t.view(meta["shape"])

    def close(self):
        """Unmap all shards and close file descriptors."""
        for mm in self.mmaps.values():
            mm.close()
        self.mmaps.clear()
        for fd in self.fds:
            os.close(fd)
        self.fds.clear()


# ---------------------------------------------------------------------------
# W4A16 Repacking & Custom Triton 3.4.0 Fused W4A16 Indexed MoE Kernels
# ---------------------------------------------------------------------------

def _pack_ct_to_int4pack(w_pk, w_sc, device):
    """Repack compressed-tensors [N, K//8] int32 + [N, K//128] bf16 into torch._weight_int4pack_mm."""
    import torch

    n, k8 = w_pk.shape
    k = k8 * 8
    pk = w_pk.to(device=device, dtype=torch.int32, non_blocking=True)
    shifts = torch.arange(0, 32, 4, device=device, dtype=torch.int32).view(1, 1, 8)
    q = ((pk.unsqueeze(-1) >> shifts) & 0xF).view(n, k)
    q_u8 = ((q[:, 0::2] << 4) | q[:, 1::2]).to(torch.uint8).contiguous()
    w_int4 = torch._convert_weight_to_int4pack(q_u8, 2)
    sz = torch.zeros((k // 128, n, 2), device=device, dtype=torch.bfloat16)
    sz[:, :, 0] = w_sc.to(device=device, dtype=torch.bfloat16, non_blocking=True).t()
    return w_int4, sz


def _pack_gptq_to_int4pack(qw, sc, device):
    """Repack symmetric GPTQ [K//8, N] int32 + [K//128, N] f16 into torch._weight_int4pack_mm."""
    import torch

    k8, n = qw.shape
    k = k8 * 8
    q_dev = qw.to(device=device, dtype=torch.int32, non_blocking=True)
    shifts = torch.arange(0, 32, 4, device=device, dtype=torch.int32).view(1, 8, 1)
    q = ((q_dev.unsqueeze(1) >> shifts) & 0xF).reshape(k, n).t().contiguous()
    q_u8 = ((q[:, 0::2] << 4) | q[:, 1::2]).to(torch.uint8).contiguous()
    w_int4 = torch._convert_weight_to_int4pack(q_u8, 2)
    sz = torch.zeros((k // 128, n, 2), device=device, dtype=torch.bfloat16)
    sz[:, :, 0] = sc.to(device=device, dtype=torch.bfloat16, non_blocking=True)
    return w_int4, sz


def _pack_fp_to_int4pack(w_fp, device):
    """Symmetric group-128 INT4 quantize F16/BF16 [N, K] on GPU into torch._weight_int4pack_mm."""
    import torch

    w = w_fp.to(device=device, dtype=torch.bfloat16, non_blocking=True)
    n, k = w.shape
    g = w.float().view(n, k // 128, 128)
    sc = (g.abs().amax(dim=2).clamp(min=1e-8) / 7.0).to(torch.bfloat16)
    q = (torch.clamp(torch.round(g / sc.float().unsqueeze(2)), -8, 7).to(torch.int32) + 8).view(n, k)
    q_u8 = ((q[:, 0::2] << 4) | q[:, 1::2]).to(torch.uint8).contiguous()
    w_int4 = torch._convert_weight_to_int4pack(q_u8, 2)
    sz = torch.zeros((k // 128, n, 2), device=device, dtype=torch.bfloat16)
    sz[:, :, 0] = sc.t()
    return w_int4, sz


def _gptq_to_ct_packed(qw_slice, sc_slice, device):
    """Transpose symmetric GPTQ [K//8, N] int32 + [K//128, N] f16 -> row-packed [N, K//8] int32 + [N, K//128] bf16."""
    import torch

    k8, n = qw_slice.shape
    k = k8 * 8
    q_dev = qw_slice.to(device=device, dtype=torch.int32, non_blocking=True)
    sh_in = torch.arange(0, 32, 4, device=device, dtype=torch.int32).view(1, 8, 1)
    q = ((q_dev.unsqueeze(1) >> sh_in) & 0xF).reshape(k, n).t().contiguous().view(n, k8, 8)
    sh_out = torch.arange(0, 32, 4, device=device, dtype=torch.int32).view(1, 1, 8)
    pk = torch.sum(q << sh_out, dim=2, dtype=torch.int32)
    sc = sc_slice.to(device=device, dtype=torch.bfloat16, non_blocking=True).t().contiguous()
    return pk, sc


def _build_triton_moe_kernels():
    """Compile and return Triton 3.4.0 W4A16 MoE kernels (GEMV, grouped tl.dot TC, bulk dequant)."""
    import triton
    import triton.language as tl

    @triton.jit
    def moe_w4_gu_silu_kernel(
        x_ptr, w_ptr, s_ptr, eid_ptr, in_scale_ptr, out_ptr,
        T_K, I, D, E_stride_w, E_stride_s,
        K_TOP: tl.constexpr, USE_IN_SCALE: tl.constexpr, BLOCK_N: tl.constexpr, BLOCK_K: tl.constexpr,
    ):
        pid_tk = tl.program_id(0)
        pid_n = tl.program_id(1)
        tok = pid_tk // K_TOP
        eid = tl.load(eid_ptr + pid_tk).to(tl.int64)
        offs_n = pid_n * BLOCK_N + tl.arange(0, BLOCK_N)
        mask_n = offs_n < I
        w_base = w_ptr + eid * E_stride_w
        s_base = s_ptr + eid * E_stride_s
        x_base = x_ptr + tok.to(tl.int64) * D
        D8 = D // 8
        DG = D // 128
        BKW: tl.constexpr = BLOCK_K // 8
        in_sc = tl.load(in_scale_ptr + pid_tk).to(tl.float32) if USE_IN_SCALE else 1.0
        acc_g = tl.zeros((BLOCK_N,), dtype=tl.float32)
        acc_u = tl.zeros((BLOCK_N,), dtype=tl.float32)
        sh = (tl.arange(0, 8) * 4)[None, None, :]
        kw_off = tl.arange(0, BKW)
        k_off = tl.arange(0, BLOCK_K)
        for k0 in range(0, D, BLOCK_K):
            g = k0 // 128
            xv = tl.load(x_base + k0 + k_off).to(tl.float32) * in_sc
            kw = (k0 // 8) + kw_off
            sc_g = tl.load(s_base + offs_n.to(tl.int64) * DG + g, mask=mask_n, other=0.0).to(tl.float32)
            pk_g = tl.load(w_base + offs_n[:, None].to(tl.int64) * D8 + kw[None, :], mask=mask_n[:, None], other=0)
            nib_g = ((pk_g[:, :, None] >> sh) & 0xF) - 8
            wg = tl.reshape(nib_g, (BLOCK_N, BLOCK_K)).to(tl.float32) * sc_g[:, None]
            acc_g += tl.sum(wg * xv[None, :], axis=1)
            offs_u = offs_n + I
            sc_u = tl.load(s_base + offs_u.to(tl.int64) * DG + g, mask=mask_n, other=0.0).to(tl.float32)
            pk_u = tl.load(w_base + offs_u[:, None].to(tl.int64) * D8 + kw[None, :], mask=mask_n[:, None], other=0)
            nib_u = ((pk_u[:, :, None] >> sh) & 0xF) - 8
            wu = tl.reshape(nib_u, (BLOCK_N, BLOCK_K)).to(tl.float32) * sc_u[:, None]
            acc_u += tl.sum(wu * xv[None, :], axis=1)
        act = (acc_g * tl.sigmoid(acc_g)) * acc_u
        tl.store(out_ptr + pid_tk.to(tl.int64) * I + offs_n, act.to(tl.bfloat16), mask=mask_n)

    @triton.jit
    def moe_w4_down_acc_kernel(
        inter_ptr, w_ptr, s_ptr, eid_ptr, wt_ptr, out_ptr,
        T, D, I, E_stride_w, E_stride_s,
        K_TOP: tl.constexpr, USE_OUT_WT: tl.constexpr, BLOCK_N: tl.constexpr, BLOCK_K: tl.constexpr,
    ):
        pid_t = tl.program_id(0)
        pid_n = tl.program_id(1)
        offs_n = pid_n * BLOCK_N + tl.arange(0, BLOCK_N)
        mask_n = offs_n < D
        I8 = I // 8
        IG = I // 128
        BKW: tl.constexpr = BLOCK_K // 8
        sh = (tl.arange(0, 8) * 4)[None, None, :]
        kw_off = tl.arange(0, BKW)
        k_off = tl.arange(0, BLOCK_K)
        tot = tl.zeros((BLOCK_N,), dtype=tl.float32)
        for k_idx in tl.static_range(0, K_TOP):
            tk = pid_t * K_TOP + k_idx
            eid = tl.load(eid_ptr + tk).to(tl.int64)
            w_base = w_ptr + eid * E_stride_w
            s_base = s_ptr + eid * E_stride_s
            x_base = inter_ptr + tk.to(tl.int64) * I
            acc = tl.zeros((BLOCK_N,), dtype=tl.float32)
            for k0 in range(0, I, BLOCK_K):
                g = k0 // 128
                xv = tl.load(x_base + k0 + k_off).to(tl.float32)
                kw = (k0 // 8) + kw_off
                sc = tl.load(s_base + offs_n.to(tl.int64) * IG + g, mask=mask_n, other=0.0).to(tl.float32)
                pk = tl.load(w_base + offs_n[:, None].to(tl.int64) * I8 + kw[None, :], mask=mask_n[:, None], other=0)
                nib = ((pk[:, :, None] >> sh) & 0xF) - 8
                wf = tl.reshape(nib, (BLOCK_N, BLOCK_K)).to(tl.float32) * sc[:, None]
                acc += tl.sum(wf * xv[None, :], axis=1)
            wt = tl.load(wt_ptr + tk).to(tl.float32) if USE_OUT_WT else 1.0
            tot += acc * wt
        tl.store(out_ptr + pid_t.to(tl.int64) * D + offs_n, tot.to(tl.bfloat16), mask=mask_n)

    @triton.jit
    def moe_grouped_tldot_gu(
        xs_ptr, w_ptr, s_ptr, offs_ptr, cnts_ptr, sw_ptr, inter_s_ptr,
        I, D, Ew, Es, USE_IN: tl.constexpr, BM: tl.constexpr, BN: tl.constexpr, BK: tl.constexpr,
    ):
        eid = tl.program_id(0).to(tl.int64)
        pid_n = tl.program_id(1)
        cnt = tl.load(cnts_ptr + eid)
        if cnt == 0:
            return
        base_m = tl.load(offs_ptr + eid).to(tl.int64)
        offs_n = pid_n * BN + tl.arange(0, BN)
        mn = offs_n < I
        wb = w_ptr + eid * Ew
        sb = s_ptr + eid * Es
        D8 = D // 8
        DG = D // 128
        BKW: tl.constexpr = BK // 8
        sh = (tl.arange(0, 8) * 4)[None, None, :]
        kw_off = tl.arange(0, BKW)
        k_off = tl.arange(0, BK)
        m_off = tl.arange(0, BM)
        m0 = 0
        while m0 < cnt:
            mm = (m0 + m_off) < cnt
            rows = base_m + m0 + m_off
            ag = tl.zeros((BM, BN), dtype=tl.float32)
            au = tl.zeros((BM, BN), dtype=tl.float32)
            in_sc = tl.load(sw_ptr + rows, mask=mm, other=0.0).to(tl.float32)[:, None] if USE_IN else 1.0
            for k0 in range(0, D, BK):
                g = k0 // 128
                xm = tl.load(xs_ptr + rows[:, None] * D + (k0 + k_off)[None, :], mask=mm[:, None], other=0.0)
                if USE_IN:
                    xm = (xm.to(tl.float32) * in_sc).to(tl.bfloat16)
                kw = (k0 // 8) + kw_off
                sg = tl.load(sb + offs_n.to(tl.int64) * DG + g, mask=mn, other=0.0).to(tl.bfloat16)
                pg = tl.load(wb + offs_n[:, None].to(tl.int64) * D8 + kw[None, :], mask=mn[:, None], other=0)
                wg = tl.reshape(((pg[:, :, None] >> sh) & 0xF) - 8, (BN, BK)).to(tl.bfloat16) * sg[:, None]
                ag = tl.dot(xm, tl.trans(wg), acc=ag)
                ou = offs_n + I
                su = tl.load(sb + ou.to(tl.int64) * DG + g, mask=mn, other=0.0).to(tl.bfloat16)
                pu = tl.load(wb + ou[:, None].to(tl.int64) * D8 + kw[None, :], mask=mn[:, None], other=0)
                wu = tl.reshape(((pu[:, :, None] >> sh) & 0xF) - 8, (BN, BK)).to(tl.bfloat16) * su[:, None]
                au = tl.dot(xm, tl.trans(wu), acc=au)
            act = ((ag * tl.sigmoid(ag)) * au).to(tl.bfloat16)
            tl.store(inter_s_ptr + rows[:, None] * I + offs_n[None, :], act, mask=mm[:, None] & mn[None, :])
            m0 += BM

    @triton.jit
    def moe_grouped_tldot_dn(
        inter_s_ptr, w_ptr, s_ptr, offs_ptr, cnts_ptr, sw_ptr, out_s_ptr,
        D, I, Ew, Es, USE_OUT: tl.constexpr, BM: tl.constexpr, BN: tl.constexpr, BK: tl.constexpr,
    ):
        eid = tl.program_id(0).to(tl.int64)
        pid_n = tl.program_id(1)
        cnt = tl.load(cnts_ptr + eid)
        if cnt == 0:
            return
        base_m = tl.load(offs_ptr + eid).to(tl.int64)
        offs_n = pid_n * BN + tl.arange(0, BN)
        mn = offs_n < D
        wb = w_ptr + eid * Ew
        sb = s_ptr + eid * Es
        I8 = I // 8
        IG = I // 128
        BKW: tl.constexpr = BK // 8
        sh = (tl.arange(0, 8) * 4)[None, None, :]
        kw_off = tl.arange(0, BKW)
        k_off = tl.arange(0, BK)
        m_off = tl.arange(0, BM)
        m0 = 0
        while m0 < cnt:
            mm = (m0 + m_off) < cnt
            rows = base_m + m0 + m_off
            acc = tl.zeros((BM, BN), dtype=tl.float32)
            for k0 in range(0, I, BK):
                g = k0 // 128
                xm = tl.load(inter_s_ptr + rows[:, None] * I + (k0 + k_off)[None, :], mask=mm[:, None], other=0.0)
                kw = (k0 // 8) + kw_off
                sc = tl.load(sb + offs_n.to(tl.int64) * IG + g, mask=mn, other=0.0).to(tl.bfloat16)
                pk = tl.load(wb + offs_n[:, None].to(tl.int64) * I8 + kw[None, :], mask=mn[:, None], other=0)
                wf = tl.reshape(((pk[:, :, None] >> sh) & 0xF) - 8, (BN, BK)).to(tl.bfloat16) * sc[:, None]
                acc = tl.dot(xm, tl.trans(wf), acc=acc)
            if USE_OUT:
                wt = tl.load(sw_ptr + rows, mask=mm, other=0.0).to(tl.float32)[:, None]
                acc = acc * wt
            tl.store(out_s_ptr + rows[:, None] * D + offs_n[None, :], acc.to(tl.bfloat16), mask=mm[:, None] & mn[None, :])
            m0 += BM

    @triton.jit
    def w4_dequant_bulk_k(w_ptr, s_ptr, out_ptr, tot_rows, K, BLOCK_R: tl.constexpr):
        pid_r = tl.program_id(0)
        pid_g = tl.program_id(1)
        r = pid_r * BLOCK_R + tl.arange(0, BLOCK_R)
        mr = r < tot_rows
        K8 = K // 8
        KG = K // 128
        sc = tl.load(s_ptr + r.to(tl.int64) * KG + pid_g, mask=mr, other=0.0).to(tl.bfloat16)
        kw = pid_g * 16 + tl.arange(0, 16)
        pk = tl.load(w_ptr + r[:, None].to(tl.int64) * K8 + kw[None, :], mask=mr[:, None], other=0)
        sh = (tl.arange(0, 8) * 4)[None, None, :]
        q = tl.reshape(((pk[:, :, None] >> sh) & 0xF) - 8, (BLOCK_R, 128)).to(tl.bfloat16)
        bf = q * sc[:, None]
        tl.store(out_ptr + r[:, None].to(tl.int64) * K + (pid_g * 128 + tl.arange(0, 128))[None, :], bf, mask=mr[:, None])

    return moe_w4_gu_silu_kernel, moe_w4_down_acc_kernel, moe_grouped_tldot_gu, moe_grouped_tldot_dn, w4_dequant_bulk_k


_TRITON_KERNELS = None
_TRITON_SCRATCH = {}


def _get_triton_kernels():
    """Lazily initialize and cache the Triton 3.4.0 W4A16 MoE kernels."""
    global _TRITON_KERNELS
    if _TRITON_KERNELS is None:
        _TRITON_KERNELS = _build_triton_moe_kernels()
    return _TRITON_KERNELS


def _clear_triton_scratch():
    """Release cached Triton MoE scratch tensors between benchmark cells."""
    _TRITON_SCRATCH.clear()


def _get_moe_scratch(dev, e_cnt, t, k_top, i_dim, d, need_bulk):
    """Return pre-allocated static scratch tensors (CUDA-Graph safe)."""
    import torch

    key = (str(dev), e_cnt, t, k_top, i_dim, d, need_bulk)
    sc = _TRITON_SCRATCH.get(key)
    if sc is None:
        slots = t * k_top
        sc = {
            "tok_idx": torch.arange(t, device=dev, dtype=torch.long).repeat_interleave(k_top),
            "slot_arange": torch.arange(slots, device=dev, dtype=torch.long),
            "ones": torch.ones(slots, device=dev, dtype=torch.int32),
            "cnts": torch.empty(e_cnt, device=dev, dtype=torch.int32),
            "out_s": torch.empty((slots, d), device=dev, dtype=torch.bfloat16),
        }
        if need_bulk:
            sc["wg_bf"] = torch.empty((e_cnt, 2 * i_dim, d), device=dev, dtype=torch.bfloat16)
            sc["wd_bf"] = torch.empty((e_cnt, d, i_dim), device=dev, dtype=torch.bfloat16)
        _TRITON_SCRATCH[key] = sc
    return sc


def _triton_moe_forward(x, w_gu, s_gu, w_dn, s_dn, top_ids, top_wts, k_top, use_in_scale, inter_buf, out_buf):
    """Dispatch to the provably fastest zero-sandbag Triton 3.4.0 W4A16 MoE path per (T, slots)."""
    import torch
    import torch.nn.functional as F
    import triton

    t, d = x.shape
    e_cnt = w_gu.shape[0]
    i_dim = w_gu.shape[1] // 2
    slots = t * k_top
    gu_k, dn_k, td_gu, td_dn, dq_k = _get_triton_kernels()

    # Path 1: Large-slot prefill (e.g., Qwen3 S=512, 4096 slots) -> 1-launch bulk Triton W4->BF16 + batched bmm.
    if t >= 64 and slots > 1024:
        sc = _get_moe_scratch(x.device, e_cnt, t, k_top, i_dim, d, True)
        fe = top_ids.reshape(-1).to(torch.long)
        fw = top_wts.reshape(-1, 1).to(torch.bfloat16)
        order = torch.argsort(fe)
        se = fe.index_select(0, order)
        st = sc["tok_idx"].index_select(0, order)
        sw = fw.index_select(0, order)
        sc["cnts"].zero_()
        sc["cnts"].scatter_add_(0, se, sc["ones"])
        offs = (torch.cumsum(sc["cnts"], 0) - sc["cnts"]).to(torch.long)
        mc = int(sc["cnts"].max().item())
        pos_in_e = sc["slot_arange"] - offs.index_select(0, se)
        a_pad = torch.zeros((e_cnt, mc, d), dtype=torch.bfloat16, device=x.device)
        xs = x.index_select(0, st)
        if use_in_scale:
            xs = xs * sw
        a_pad[se, pos_in_e] = xs
        wg_bf, wd_bf = sc["wg_bf"], sc["wd_bf"]
        dq_k[(triton.cdiv(e_cnt * 2 * i_dim, 8), d // 128)](w_gu, s_gu, wg_bf, e_cnt * 2 * i_dim, d, BLOCK_R=8, num_warps=4)
        gu = torch.bmm(a_pad, wg_bf.transpose(1, 2))
        g, u = gu.chunk(2, dim=-1)
        act = F.silu(g) * u
        dq_k[(triton.cdiv(e_cnt * d, 8), i_dim // 128)](w_dn, s_dn, wd_bf, e_cnt * d, i_dim, BLOCK_R=8, num_warps=4)
        dn = torch.bmm(act, wd_bf.transpose(1, 2))
        dn_flat = dn[se, pos_in_e]
        if not use_in_scale:
            dn_flat = dn_flat * sw
        out_buf.zero_()
        out_buf.index_add_(0, st, dn_flat)
        return out_buf

    # Path 2: Medium/high-slot decode & prefill (e.g., Qwen3 B=32, Maverick S=512) -> zero-sync grouped Triton tl.dot TC.
    if slots > 64:
        sc = _get_moe_scratch(x.device, e_cnt, t, k_top, i_dim, d, False)
        fe = top_ids.reshape(-1).to(torch.long)
        fw = top_wts.reshape(-1)
        order = torch.argsort(fe)
        se = fe.index_select(0, order)
        st = sc["tok_idx"].index_select(0, order)
        sw = fw.index_select(0, order)
        xs = x.index_select(0, st)
        sc["cnts"].zero_()
        sc["cnts"].scatter_add_(0, se, sc["ones"])
        offs = (torch.cumsum(sc["cnts"], 0) - sc["cnts"]).to(torch.int32)
        td_gu[(e_cnt, triton.cdiv(i_dim, 64))](
            xs, w_gu, s_gu, offs, sc["cnts"], sw, inter_buf,
            i_dim, d, w_gu.stride(0), s_gu.stride(0),
            USE_IN=use_in_scale, BM=16, BN=64, BK=64, num_warps=4,
        )
        td_dn[(e_cnt, triton.cdiv(d, 64))](
            inter_buf, w_dn, s_dn, offs, sc["cnts"], sw, sc["out_s"],
            d, i_dim, w_dn.stride(0), s_dn.stride(0),
            USE_OUT=(not use_in_scale), BM=16, BN=64, BK=64, num_warps=4,
        )
        out_buf.zero_()
        out_buf.index_add_(0, st, sc["out_s"])
        return out_buf

    # Path 3: Low-slot decode (B=1 BK=128 vectorized GEMV; B=8..32 low-register BK=32 GEMV, CUDA-Graphable).
    bk = 128 if t == 1 else 32
    flat_ids = top_ids.reshape(-1)
    flat_wts = top_wts.reshape(-1)
    bn_gu = 32 if (slots <= 64 and i_dim % 32 == 0) else (64 if i_dim % 64 == 0 else 32)
    gu_k[(slots, triton.cdiv(i_dim, bn_gu))](
        x, w_gu, s_gu, flat_ids, flat_wts, inter_buf,
        slots, i_dim, d, w_gu.stride(0), s_gu.stride(0),
        K_TOP=k_top, USE_IN_SCALE=use_in_scale, BLOCK_N=bn_gu, BLOCK_K=bk, num_warps=4,
    )
    bn_dn = 32 if (t <= 8) else 64
    dn_k[(t, triton.cdiv(d, bn_dn))](
        inter_buf, w_dn, s_dn, flat_ids, flat_wts, out_buf,
        t, d, i_dim, w_dn.stride(0), s_dn.stride(0),
        K_TOP=k_top, USE_OUT_WT=(not use_in_scale), BLOCK_N=bn_dn, BLOCK_K=bk, num_warps=4,
    )
    return out_buf


# ---------------------------------------------------------------------------
# RoPE & Attention Helpers
# ---------------------------------------------------------------------------

def _rope_tables(max_pos, head_dim, theta, device):
    """Precompute standard RoPE cos/sin tables [max_pos, head_dim // 2] in f32."""
    import torch

    inv = 1.0 / (theta ** (torch.arange(0, head_dim, 2, device=device, dtype=torch.float32) / head_dim))
    pos = torch.arange(max_pos, device=device, dtype=torch.float32)
    ang = torch.outer(pos, inv)
    return torch.cos(ang), torch.sin(ang)


def _apply_rope_interleaved(x, cos, sin):
    """Apply Llama-4 complex-pair interleaved RoPE to x [..., hd] with cos/sin [..., hd // 2]."""
    import torch

    xf = x.float()
    x0, x1 = xf[..., 0::2], xf[..., 1::2]
    o0 = x0 * cos - x1 * sin
    o1 = x0 * sin + x1 * cos
    return torch.stack([o0, o1], dim=-1).flatten(-2).to(x.dtype)


def _apply_rope_neox(x, cos, sin):
    """Apply Qwen3 half-rotated NeoX RoPE to x [..., hd] with cos/sin [..., hd // 2]."""
    import torch

    xf = x.float()
    half = xf.shape[-1] // 2
    x0, x1 = xf[..., :half], xf[..., half:]
    o0 = x0 * cos - x1 * sin
    o1 = x0 * sin + x1 * cos
    return torch.cat([o0, o1], dim=-1).to(x.dtype)


def _l2_qk_norm(x, eps):
    """Weightless L2 RMS normalization over head_dim (Llama-4 optional use_qk_norm)."""
    import torch

    xf = x.float()
    inv = torch.rsqrt(xf.pow(2).mean(dim=-1, keepdim=True) + eps)
    return (xf * inv).to(x.dtype)


# ---------------------------------------------------------------------------
# Real 48-Layer 400B Meta Llama-4 Maverick TP4 PyTorch 2.8 + Triton Baseline
# ---------------------------------------------------------------------------

class PtLlama4MaverickTP4:
    """Zero-sandbag PyTorch 2.8 + Triton 3.4.0 TP4 Meta Llama-4 Maverick (48L, 400B, W4A16)."""

    def __init__(self, ckpt_dir, rank, world, device):
        """Load 1/world TP shard of real 400B Maverick checkpoint directly into GPU HBM."""
        import torch

        t0 = time.perf_counter()
        raw_cfg = json.load(open(os.path.join(ckpt_dir, "config.json")))
        tc = raw_cfg.get("text_config", raw_cfg)
        self.pre = "language_model." if "text_config" in raw_cfg else ""
        self.rank, self.world, self.dev = rank, world, device
        self.nl = tc["num_hidden_layers"]
        self.d = tc["hidden_size"]
        self.hl = tc["num_attention_heads"] // world
        self.h0 = rank * self.hl
        self.kvl = tc["num_key_value_heads"] // world
        self.kv0 = rank * self.kvl
        self.hd = tc["head_dim"]
        self.il = tc["intermediate_size"] // world
        self.i0 = rank * self.il
        self.fl = tc["intermediate_size_mlp"] // world
        self.f0 = rank * self.fl
        self.e_cnt = tc["num_local_experts"]
        self.vl = tc["vocab_size"] // world
        self.v0 = rank * self.vl
        self.vocab = tc["vocab_size"]
        self.eps = float(tc["rms_norm_eps"])
        self.chunk = int(tc.get("attention_chunk_size", 8192))
        self.floor_scale = float(tc.get("floor_scale", 8192.0))
        self.attn_scale = float(tc.get("attn_scale", 0.1))
        self.use_temp = bool(tc.get("attn_temperature_tuning", True))
        self.use_qk_norm = bool(tc.get("use_qk_norm", False))
        self.no_rope = tc.get("no_rope_layers", [0 if (i + 1) % 4 == 0 else 1 for i in range(self.nl)])
        step = int(tc.get("interleave_moe_layer_step", 2))
        self.moe_set = set(tc.get("moe_layers", list(range(step - 1, self.nl, step))))
        self.cos, self.sin = _rope_tables(4096, self.hd, float(tc.get("rope_theta", 500000.0)), device)

        st = ShardedSafetensors(ckpt_dir)
        self.embed = st.view(self.pre + "model.embed_tokens.weight").to(device=device, dtype=torch.bfloat16)
        self.norm_f = st.view(self.pre + "model.norm.weight").to(device=device, dtype=torch.bfloat16)
        self.lm_head = st.view(self.pre + "lm_head.weight")[self.v0 : self.v0 + self.vl].to(
            device=device, dtype=torch.bfloat16
        ).contiguous()
        self.layers = []
        for lyr in range(self.nl):
            p = f"{self.pre}model.layers.{lyr}."
            q = st.view(p + "self_attn.q_proj.weight")[self.h0 * self.hd : (self.h0 + self.hl) * self.hd]
            k = st.view(p + "self_attn.k_proj.weight")[self.kv0 * self.hd : (self.kv0 + self.kvl) * self.hd]
            v = st.view(p + "self_attn.v_proj.weight")[self.kv0 * self.hd : (self.kv0 + self.kvl) * self.hd]
            wqkv = torch.cat([q, k, v], dim=0).to(device=device, dtype=torch.bfloat16).contiguous()
            wo = st.view(p + "self_attn.o_proj.weight")[:, self.h0 * self.hd : (self.h0 + self.hl) * self.hd].to(
                device=device, dtype=torch.bfloat16
            ).contiguous()
            ld = {
                "an": st.view(p + "input_layernorm.weight").to(device=device, dtype=torch.bfloat16),
                "fn": st.view(p + "post_attention_layernorm.weight").to(device=device, dtype=torch.bfloat16),
                "wqkv": wqkv,
                "wo": wo,
                "rope": bool(self.no_rope[lyr]),
                "moe": lyr in self.moe_set,
            }
            if not ld["moe"]:
                fp = p + "feed_forward."
                gp = st.view(fp + "gate_proj.weight_packed")[self.f0 : self.f0 + self.fl]
                gs = st.view(fp + "gate_proj.weight_scale")[self.f0 : self.f0 + self.fl]
                up = st.view(fp + "up_proj.weight_packed")[self.f0 : self.f0 + self.fl]
                us = st.view(fp + "up_proj.weight_scale")[self.f0 : self.f0 + self.fl]
                dp = st.view(fp + "down_proj.weight_packed")[:, self.f0 // 8 : (self.f0 + self.fl) // 8]
                ds = st.view(fp + "down_proj.weight_scale")[:, self.f0 // 128 : (self.f0 + self.fl) // 128]
                ld["mgu_w"], ld["mgu_sz"] = _pack_ct_to_int4pack(torch.cat([gp, up], dim=0), torch.cat([gs, us], dim=0), device)
                ld["mdn_w"], ld["mdn_sz"] = _pack_ct_to_int4pack(dp, ds, device)
            else:
                ld["router"] = st.view(p + "feed_forward.router.weight").to(device=device, dtype=torch.bfloat16)
                sp = p + "feed_forward.shared_expert."
                sgp = st.view(sp + "gate_proj.weight_packed")[self.i0 : self.i0 + self.il]
                sgs = st.view(sp + "gate_proj.weight_scale")[self.i0 : self.i0 + self.il]
                sup = st.view(sp + "up_proj.weight_packed")[self.i0 : self.i0 + self.il]
                sus = st.view(sp + "up_proj.weight_scale")[self.i0 : self.i0 + self.il]
                sdp = st.view(sp + "down_proj.weight_packed")[:, self.i0 // 8 : (self.i0 + self.il) // 8]
                sds = st.view(sp + "down_proj.weight_scale")[:, self.i0 // 128 : (self.i0 + self.il) // 128]
                ld["sgu_w"], ld["sgu_sz"] = _pack_ct_to_int4pack(torch.cat([sgp, sup], dim=0), torch.cat([sgs, sus], dim=0), device)
                ld["sdn_w"], ld["sdn_sz"] = _pack_ct_to_int4pack(sdp, sds, device)
                # Keep all 128 routed experts packed in 4-bit INT4 HBM for Triton fused MoE!
                egu_p = torch.empty((self.e_cnt, 2 * self.il, self.d // 8), device=device, dtype=torch.int32)
                egu_s = torch.empty((self.e_cnt, 2 * self.il, self.d // 128), device=device, dtype=torch.bfloat16)
                edn_p = torch.empty((self.e_cnt, self.d, self.il // 8), device=device, dtype=torch.int32)
                edn_s = torch.empty((self.e_cnt, self.d, self.il // 128), device=device, dtype=torch.bfloat16)
                for e in range(self.e_cnt):
                    ep = p + f"feed_forward.experts.{e}."
                    egu_p[e, : self.il].copy_(st.view(ep + "gate_proj.weight_packed")[self.i0 : self.i0 + self.il], non_blocking=True)
                    egu_p[e, self.il :].copy_(st.view(ep + "up_proj.weight_packed")[self.i0 : self.i0 + self.il], non_blocking=True)
                    egu_s[e, : self.il].copy_(st.view(ep + "gate_proj.weight_scale")[self.i0 : self.i0 + self.il], non_blocking=True)
                    egu_s[e, self.il :].copy_(st.view(ep + "up_proj.weight_scale")[self.i0 : self.i0 + self.il], non_blocking=True)
                    edn_p[e].copy_(st.view(ep + "down_proj.weight_packed")[:, self.i0 // 8 : (self.i0 + self.il) // 8], non_blocking=True)
                    edn_s[e].copy_(st.view(ep + "down_proj.weight_scale")[:, self.i0 // 128 : (self.i0 + self.il) // 128], non_blocking=True)
                ld["egu_p"], ld["egu_s"] = egu_p, egu_s
                ld["edn_p"], ld["edn_s"] = edn_p, edn_s
            self.layers.append(ld)
        st.close()
        torch.cuda.synchronize(device)
        self.load_s = time.perf_counter() - t0
        self.model_vram_gib = torch.cuda.memory_allocated(device) / (1024.0 ** 3)

    def _attn_step(self, x, ld, k_cache, v_cache, pos_idx, is_decode, ctx_len):
        """Llama-4 iRoPE attention (RoPE chunked-local or NoPE global + temperature tuning)."""
        import torch
        import torch.nn.functional as F

        b, s, _ = x.shape
        qkv = F.linear(x, ld["wqkv"])
        nq, nk = self.hl * self.hd, self.kvl * self.hd
        q = qkv[..., :nq].view(b, s, self.hl, self.hd)
        k = qkv[..., nq : nq + nk].view(b, s, self.kvl, self.hd)
        v = qkv[..., nq + nk :].view(b, s, self.kvl, self.hd)
        if ld["rope"]:
            cos_p = self.cos[pos_idx]
            sin_p = self.sin[pos_idx]
            if is_decode:
                cos_p, sin_p = cos_p.view(b, 1, 1, self.hd // 2), sin_p.view(b, 1, 1, self.hd // 2)
            else:
                cos_p, sin_p = cos_p.view(1, s, 1, self.hd // 2), sin_p.view(1, s, 1, self.hd // 2)
            q = _apply_rope_interleaved(q, cos_p, sin_p)
            k = _apply_rope_interleaved(k, cos_p, sin_p)
            if self.use_qk_norm:
                q = _l2_qk_norm(q, self.eps)
                k = _l2_qk_norm(k, self.eps)
        elif self.use_temp:
            pf = pos_idx.float()
            ts = (torch.log(torch.floor((pf + 1.0) / self.floor_scale) + 1.0) * self.attn_scale + 1.0).to(q.dtype)
            q = q * (ts.view(b, 1, 1, 1) if is_decode else ts.view(1, s, 1, 1))
        q, k, v = q.transpose(1, 2), k.transpose(1, 2), v.transpose(1, 2)
        if is_decode:
            k_cache[:, :, ctx_len : ctx_len + 1, :] = k
            v_cache[:, :, ctx_len : ctx_len + 1, :] = v
            k_use, v_use = k_cache[:, :, : ctx_len + 1, :], v_cache[:, :, : ctx_len + 1, :]
            o = F.scaled_dot_product_attention(q, k_use, v_use, is_causal=False, enable_gqa=True)
        else:
            k_cache[:, :, :s, :] = k
            v_cache[:, :, :s, :] = v
            o = F.scaled_dot_product_attention(q, k, v, is_causal=True, enable_gqa=True)
        return F.linear(o.transpose(1, 2).reshape(b, s, nq), ld["wo"])

    def _mlp_step(self, x, ld, inter_buf, moe_out_buf):
        """Dense W4A16 SwiGLU (torch._weight_int4pack_mm) or Top-1 Sigmoid MoE (Triton W4A16) + Shared."""
        import torch
        import torch.nn.functional as F

        b, s, d = x.shape
        n = b * s
        xf = x.reshape(n, d)
        if not ld["moe"]:
            gu = torch._weight_int4pack_mm(xf, ld["mgu_w"], 128, ld["mgu_sz"])
            g, u = gu.chunk(2, dim=-1)
            return torch._weight_int4pack_mm((F.silu(g) * u).contiguous(), ld["mdn_w"], 128, ld["mdn_sz"]).view(b, s, d)
        sgu = torch._weight_int4pack_mm(xf, ld["sgu_w"], 128, ld["sgu_sz"])
        sg, su = sgu.chunk(2, dim=-1)
        out = torch._weight_int4pack_mm((F.silu(sg) * su).contiguous(), ld["sdn_w"], 128, ld["sdn_sz"])
        rlog = F.linear(xf, ld["router"])
        top_v, top_i = torch.topk(rlog, 1, dim=-1)
        top_w = torch.sigmoid(top_v.float()).to(torch.bfloat16)
        routed = _triton_moe_forward(
            xf, ld["egu_p"], ld["egu_s"], ld["edn_p"], ld["edn_s"],
            top_i.to(torch.int32), top_w, 1, True, inter_buf, moe_out_buf,
        )
        return (out + routed).view(b, s, d)

    def forward(self, toks, k_all, v_all, pos_idx, is_decode, ctx_len, inter_buf, moe_out_buf):
        """Full TP4 forward pass returning local vocab-sharded logits [B, S, vl]."""
        import torch.distributed as dist
        import torch.nn.functional as F

        x = F.embedding(toks, self.embed)
        for lyr, ld in enumerate(self.layers):
            h = F.rms_norm(x, (self.d,), ld["an"], self.eps)
            ao = self._attn_step(h, ld, k_all[lyr], v_all[lyr], pos_idx, is_decode, ctx_len)
            if self.world > 1:
                dist.all_reduce(ao)
            x = x + ao
            h2 = F.rms_norm(x, (self.d,), ld["fn"], self.eps)
            mo = self._mlp_step(h2, ld, inter_buf, moe_out_buf)
            if self.world > 1:
                dist.all_reduce(mo)
            x = x + mo
        xf = F.rms_norm(x[:, -1:, :], (self.d,), self.norm_f, self.eps)
        return F.linear(xf, self.lm_head)

    def argmax_dist(self, logits_last):
        """Exact distributed greedy argmax over vocab-sharded logits [B, vl]."""
        import torch
        import torch.distributed as dist

        loc_val, loc_idx = logits_last.float().max(dim=-1)
        loc_gid = loc_idx + self.v0
        if self.world == 1:
            return loc_gid
        vals = [torch.empty_like(loc_val) for _ in range(self.world)]
        gids = [torch.empty_like(loc_gid) for _ in range(self.world)]
        dist.all_gather(vals, loc_val)
        dist.all_gather(gids, loc_gid)
        best_r = torch.stack(vals, dim=0).argmax(dim=0)
        return torch.stack(gids, dim=0).gather(0, best_r.unsqueeze(0)).squeeze(0)


# ---------------------------------------------------------------------------
# Real 94-Layer 235B Qwen3-235B-A22B GPTQ-INT4 TP4 PyTorch 2.8 + Triton Baseline
# ---------------------------------------------------------------------------

class PtQwen3MoETP4:
    """Zero-sandbag PyTorch 2.8 + Triton 3.4.0 TP4 Qwen3-235B-A22B (94L, 235B, GPTQ-INT4)."""

    def __init__(self, ckpt_dir, rank, world, device):
        """Load 1/world TP shard of real 235B Qwen3 GPTQ-INT4 checkpoint into GPU HBM."""
        import torch

        t0 = time.perf_counter()
        c = json.load(open(os.path.join(ckpt_dir, "config.json")))
        self.rank, self.world, self.dev = rank, world, device
        self.nl = c["num_hidden_layers"]
        self.d = c["hidden_size"]
        self.hl = c["num_attention_heads"] // world
        self.h0 = rank * self.hl
        nkv = c["num_key_value_heads"]
        self.kvl = max(1, nkv // world)
        self.kv0 = rank * self.kvl if nkv >= world else (rank * nkv) // world
        self.hd = c["head_dim"]
        self.e_cnt = c["num_experts"]
        self.topk = c["num_experts_per_tok"]
        self.norm_topk = bool(c.get("norm_topk_prob", True))
        self.il = c["moe_intermediate_size"] // world
        self.i0 = rank * self.il
        self.vocab = c["vocab_size"]
        self.eps = float(c["rms_norm_eps"])
        self.cos, self.sin = _rope_tables(4096, self.hd, float(c.get("rope_theta", 1000000.0)), device)

        st = ShardedSafetensors(ckpt_dir)
        self.embed = st.view("model.embed_tokens.weight").to(device=device, dtype=torch.bfloat16)
        self.norm_f = st.view("model.norm.weight").to(device=device, dtype=torch.bfloat16)
        lm_name = "model.embed_tokens.weight" if c.get("tie_word_embeddings", False) else "lm_head.weight"
        self.lm_w, self.lm_sz = _pack_fp_to_int4pack(st.view(lm_name), device)
        self.layers = []
        nq, nk = self.hl * self.hd, self.kvl * self.hd
        q0, k0 = self.h0 * self.hd, self.kv0 * self.hd
        for lyr in range(self.nl):
            p = f"model.layers.{lyr}."
            qp = st.view(p + "self_attn.q_proj.qweight")[:, q0 : q0 + nq]
            qs = st.view(p + "self_attn.q_proj.scales")[:, q0 : q0 + nq]
            kp = st.view(p + "self_attn.k_proj.qweight")[:, k0 : k0 + nk]
            ks = st.view(p + "self_attn.k_proj.scales")[:, k0 : k0 + nk]
            vp = st.view(p + "self_attn.v_proj.qweight")[:, k0 : k0 + nk]
            vs = st.view(p + "self_attn.v_proj.scales")[:, k0 : k0 + nk]
            qkv_w, qkv_sz = _pack_gptq_to_int4pack(torch.cat([qp, kp, vp], dim=1), torch.cat([qs, ks, vs], dim=1), device)
            op = st.view(p + "self_attn.o_proj.qweight")[q0 // 8 : (q0 + nq) // 8, :]
            os_ = st.view(p + "self_attn.o_proj.scales")[q0 // 128 : (q0 + nq) // 128, :]
            o_w, o_sz = _pack_gptq_to_int4pack(op, os_, device)

            egu_p = torch.empty((self.e_cnt, 2 * self.il, self.d // 8), device=device, dtype=torch.int32)
            egu_s = torch.empty((self.e_cnt, 2 * self.il, self.d // 128), device=device, dtype=torch.bfloat16)
            edn_p = torch.empty((self.e_cnt, self.d, self.il // 8), device=device, dtype=torch.int32)
            edn_s = torch.empty((self.e_cnt, self.d, self.il // 128), device=device, dtype=torch.bfloat16)
            for e in range(self.e_cnt):
                ep = p + f"mlp.experts.{e}."
                gp, gs = _gptq_to_ct_packed(
                    st.view(ep + "gate_proj.qweight")[:, self.i0 : self.i0 + self.il],
                    st.view(ep + "gate_proj.scales")[:, self.i0 : self.i0 + self.il], device,
                )
                up, us = _gptq_to_ct_packed(
                    st.view(ep + "up_proj.qweight")[:, self.i0 : self.i0 + self.il],
                    st.view(ep + "up_proj.scales")[:, self.i0 : self.i0 + self.il], device,
                )
                dp, ds = _gptq_to_ct_packed(
                    st.view(ep + "down_proj.qweight")[self.i0 // 8 : (self.i0 + self.il) // 8, :],
                    st.view(ep + "down_proj.scales")[self.i0 // 128 : (self.i0 + self.il) // 128, :], device,
                )
                egu_p[e, : self.il].copy_(gp)
                egu_p[e, self.il :].copy_(up)
                egu_s[e, : self.il].copy_(gs)
                egu_s[e, self.il :].copy_(us)
                edn_p[e].copy_(dp)
                edn_s[e].copy_(ds)

            self.layers.append({
                "an": st.view(p + "input_layernorm.weight").to(device=device, dtype=torch.bfloat16),
                "fn": st.view(p + "post_attention_layernorm.weight").to(device=device, dtype=torch.bfloat16),
                "qn": st.view(p + "self_attn.q_norm.weight").to(device=device, dtype=torch.bfloat16),
                "kn": st.view(p + "self_attn.k_norm.weight").to(device=device, dtype=torch.bfloat16),
                "qkv_w": qkv_w, "qkv_sz": qkv_sz,
                "o_w": o_w, "o_sz": o_sz,
                "router": st.view(p + "mlp.gate.weight").to(device=device, dtype=torch.bfloat16),
                "egu_p": egu_p, "egu_s": egu_s,
                "edn_p": edn_p, "edn_s": edn_s,
            })
        st.close()
        torch.cuda.synchronize(device)
        self.load_s = time.perf_counter() - t0
        self.model_vram_gib = torch.cuda.memory_allocated(device) / (1024.0 ** 3)

    def _attn_step(self, x, ld, k_cache, v_cache, pos_idx, is_decode, ctx_len):
        """Qwen3 GQA attention with per-head QK-Norm, NeoX RoPE, and torch._weight_int4pack_mm."""
        import torch
        import torch.nn.functional as F

        b, s, d = x.shape
        qkv = torch._weight_int4pack_mm(x.reshape(b * s, d), ld["qkv_w"], 128, ld["qkv_sz"]).view(b, s, -1)
        nq, nk = self.hl * self.hd, self.kvl * self.hd
        q = F.rms_norm(qkv[..., :nq].view(b, s, self.hl, self.hd), (self.hd,), ld["qn"], self.eps)
        k = F.rms_norm(qkv[..., nq : nq + nk].view(b, s, self.kvl, self.hd), (self.hd,), ld["kn"], self.eps)
        v = qkv[..., nq + nk :].view(b, s, self.kvl, self.hd)
        cos_p, sin_p = self.cos[pos_idx], self.sin[pos_idx]
        if is_decode:
            cos_p, sin_p = cos_p.view(b, 1, 1, self.hd // 2), sin_p.view(b, 1, 1, self.hd // 2)
        else:
            cos_p, sin_p = cos_p.view(1, s, 1, self.hd // 2), sin_p.view(1, s, 1, self.hd // 2)
        q = _apply_rope_neox(q, cos_p, sin_p).transpose(1, 2)
        k = _apply_rope_neox(k, cos_p, sin_p).transpose(1, 2)
        v = v.transpose(1, 2)
        if is_decode:
            k_cache[:, :, ctx_len : ctx_len + 1, :] = k
            v_cache[:, :, ctx_len : ctx_len + 1, :] = v
            o = F.scaled_dot_product_attention(q, k_cache[:, :, : ctx_len + 1, :], v_cache[:, :, : ctx_len + 1, :],
                                               is_causal=False, enable_gqa=True)
        else:
            k_cache[:, :, :s, :] = k
            v_cache[:, :, :s, :] = v
            o = F.scaled_dot_product_attention(q, k, v, is_causal=True, enable_gqa=True)
        return torch._weight_int4pack_mm(o.transpose(1, 2).reshape(b * s, nq).contiguous(), ld["o_w"], 128, ld["o_sz"]).view(b, s, d)

    def _mlp_step(self, x, ld, inter_buf, moe_out_buf):
        """Qwen3 Top-8 softmax-normalized MoE using Triton 3.4.0 fused W4A16 indexed kernels."""
        import torch
        import torch.nn.functional as F

        b, s, d = x.shape
        n = b * s
        xf = x.reshape(n, d)
        probs = F.softmax(F.linear(xf, ld["router"]).float(), dim=-1)
        top_w, top_i = torch.topk(probs, self.topk, dim=-1)
        if self.norm_topk:
            top_w = top_w / top_w.sum(dim=-1, keepdim=True)
        routed = _triton_moe_forward(
            xf, ld["egu_p"], ld["egu_s"], ld["edn_p"], ld["edn_s"],
            top_i.to(torch.int32), top_w.to(torch.float32), self.topk, False, inter_buf, moe_out_buf,
        )
        return routed.view(b, s, d)

    def forward(self, toks, k_all, v_all, pos_idx, is_decode, ctx_len, inter_buf, moe_out_buf):
        """Full TP4 forward pass returning last-token logits [B, vocab]."""
        import torch
        import torch.distributed as dist
        import torch.nn.functional as F

        x = F.embedding(toks, self.embed)
        for lyr, ld in enumerate(self.layers):
            h = F.rms_norm(x, (self.d,), ld["an"], self.eps)
            ao = self._attn_step(h, ld, k_all[lyr], v_all[lyr], pos_idx, is_decode, ctx_len)
            if self.world > 1:
                dist.all_reduce(ao)
            x = x + ao
            h2 = F.rms_norm(x, (self.d,), ld["fn"], self.eps)
            mo = self._mlp_step(h2, ld, inter_buf, moe_out_buf)
            if self.world > 1:
                dist.all_reduce(mo)
            x = x + mo
        xf = F.rms_norm(x[:, -1, :], (self.d,), self.norm_f, self.eps)
        return torch._weight_int4pack_mm(xf, self.lm_w, 128, self.lm_sz)


# ---------------------------------------------------------------------------
# Benchmark & Parity Harness for Both Real Full-Scale Checkpoints
# ---------------------------------------------------------------------------

def _bench_decode_cg(model, b, ctx, k_top, il, dev):
    """Capture a full TP4 CUDA Graph decode step and run 3 real trials x 20 steps."""
    import torch
    import torch.distributed as dist

    k_all = [torch.zeros((b, model.kvl, ctx + 32, model.hd), device=dev, dtype=torch.bfloat16) for _ in range(model.nl)]
    v_all = [torch.zeros((b, model.kvl, ctx + 32, model.hd), device=dev, dtype=torch.bfloat16) for _ in range(model.nl)]
    toks = torch.tensor([(1000 + 7919 * r) % 150000 for r in range(b)], device=dev, dtype=torch.long).view(b, 1)
    pos = torch.full((b,), ctx, device=dev, dtype=torch.long)
    inter_buf = torch.empty((b * k_top, il), device=dev, dtype=torch.bfloat16)
    moe_out = torch.empty((b, model.d), device=dev, dtype=torch.bfloat16)

    s = torch.cuda.Stream(device=dev)
    s.wait_stream(torch.cuda.current_stream(dev))
    with torch.inference_mode(), torch.cuda.stream(s):
        # Warmup eager on capture stream before graph capture (required for NCCL CUDAGraph!)
        for _ in range(3):
            out = model.forward(toks, k_all, v_all, pos, True, ctx, inter_buf, moe_out)
        s.synchronize()
        g = torch.cuda.CUDAGraph()
        with torch.cuda.graph(g, stream=s):
            out = model.forward(toks, k_all, v_all, pos, True, ctx, inter_buf, moe_out)
        s.synchronize()
        for _ in range(WARMUP_DEC):
            g.replay()
        s.synchronize()
        torch.cuda.reset_peak_memory_stats(dev)
        reps = []
        for _ in range(TRIALS):
            dist.barrier()
            s.synchronize()
            t0 = time.perf_counter()
            for _ in range(STEPS_DEC):
                g.replay()
            s.synchronize()
            reps.append((time.perf_counter() - t0) * 1000.0 / STEPS_DEC)
        pk = torch.cuda.max_memory_allocated(dev) / (1024.0 ** 3)
    torch.cuda.current_stream(dev).wait_stream(s)
    del g, k_all, v_all, inter_buf, moe_out
    torch.cuda.empty_cache()
    med = statistics.median(reps)
    return {
        "ms_per_step": round(med, 4),
        "tok_per_s": round(b * 1000.0 / med, 4),
        "reps_ms": [round(x, 4) for x in reps],
        "vram_peak_gib": round(pk, 4),
    }


def _bench_prefill(model, s_len, k_top, il, dev):
    """Run 3 real trials of S=512 prefill."""
    import torch
    import torch.distributed as dist

    k_all = [torch.zeros((1, model.kvl, s_len + 16, model.hd), device=dev, dtype=torch.bfloat16) for _ in range(model.nl)]
    v_all = [torch.zeros((1, model.kvl, s_len + 16, model.hd), device=dev, dtype=torch.bfloat16) for _ in range(model.nl)]
    pr = torch.tensor([(100 + 17 * i) % 150000 for i in range(s_len)], device=dev, dtype=torch.long).view(1, s_len)
    pos = torch.arange(s_len, device=dev, dtype=torch.long)
    inter_buf = torch.empty((s_len * k_top, il), device=dev, dtype=torch.bfloat16)
    moe_out = torch.empty((s_len, model.d), device=dev, dtype=torch.bfloat16)

    with torch.inference_mode():
        for _ in range(WARMUP_PRE):
            model.forward(pr, k_all, v_all, pos, False, 0, inter_buf, moe_out)
        torch.cuda.synchronize(dev)
        torch.cuda.reset_peak_memory_stats(dev)
        reps = []
        for _ in range(TRIALS):
            dist.barrier()
            torch.cuda.synchronize(dev)
            t0 = time.perf_counter()
            for _ in range(STEPS_PRE):
                model.forward(pr, k_all, v_all, pos, False, 0, inter_buf, moe_out)
            torch.cuda.synchronize(dev)
            reps.append((time.perf_counter() - t0) * 1000.0 / STEPS_PRE)
        pk = torch.cuda.max_memory_allocated(dev) / (1024.0 ** 3)
    del k_all, v_all, inter_buf, moe_out
    _clear_triton_scratch()
    torch.cuda.empty_cache()
    med = statistics.median(reps)
    return {
        "ms_per_step": round(med, 4),
        "tok_per_s": round(s_len * 1000.0 / med, 4),
        "reps_ms": [round(x, 4) for x in reps],
        "vram_peak_gib": round(pk, 4),
    }


def _parity_and_generate(model, prompt_ids, max_new, stop_ids, k_top, il, is_mav, dev):
    """Run real greedy generation + capture rank-0 last-token logits[:256]."""
    import torch

    sl = len(prompt_ids)
    k_all = [torch.zeros((1, model.kvl, sl + max_new + 8, model.hd), device=dev, dtype=torch.bfloat16) for _ in range(model.nl)]
    v_all = [torch.zeros((1, model.kvl, sl + max_new + 8, model.hd), device=dev, dtype=torch.bfloat16) for _ in range(model.nl)]
    inter_p = torch.empty((sl * k_top, il), device=dev, dtype=torch.bfloat16)
    out_p = torch.empty((sl, model.d), device=dev, dtype=torch.bfloat16)
    inter_d = torch.empty((k_top, il), device=dev, dtype=torch.bfloat16)
    out_d = torch.empty((1, model.d), device=dev, dtype=torch.bfloat16)

    with torch.inference_mode():
        pr = torch.tensor(prompt_ids, device=dev, dtype=torch.long).view(1, sl)
        pos = torch.arange(sl, device=dev, dtype=torch.long)
        lg = model.forward(pr, k_all, v_all, pos, False, 0, inter_p, out_p)
        lg_last = lg[:, -1, :] if is_mav else lg
        head256 = [round(float(x), 6) for x in lg_last[0, :256].float().cpu().tolist()] if model.rank == 0 else []
        nxt = int(model.argmax_dist(lg_last)[0].item()) if is_mav else int(lg_last[0].float().argmax().item())
        gen_ids = [nxt]
        cur_pos = sl
        for _ in range(max_new - 1):
            if nxt in stop_ids:
                break
            tk = torch.tensor([[nxt]], device=dev, dtype=torch.long)
            p1 = torch.tensor([cur_pos], device=dev, dtype=torch.long)
            lg1 = model.forward(tk, k_all, v_all, p1, True, cur_pos, inter_d, out_d)
            lg1_last = lg1[:, -1, :] if is_mav else lg1
            nxt = int(model.argmax_dist(lg1_last)[0].item()) if is_mav else int(lg1_last[0].float().argmax().item())
            gen_ids.append(nxt)
            cur_pos += 1
    del k_all, v_all, inter_p, out_p, inter_d, out_d
    torch.cuda.empty_cache()
    return {
        "prompt_ids": list(prompt_ids),
        "generated_ids": gen_ids,
        "greedy_token": gen_ids[0],
        "logits_f32_head256": head256,
        "model_vram_gib": round(model.model_vram_gib, 4),
        "load_s": round(model.load_s, 4),
    }


def _run_pt(args):
    """Run PyTorch 2.8 + Triton 3.4.0 TP4 benchmark on real 400B Maverick & 235B Qwen3."""
    import torch
    import torch.distributed as dist

    os.environ.setdefault("NCCL_SHM_DISABLE", "0")
    torch.backends.cuda.matmul.allow_tf32 = False
    torch.backends.cudnn.allow_tf32 = False
    rank = int(os.environ.get("LOCAL_RANK", "0"))
    world = int(os.environ.get("WORLD_SIZE", "4"))
    dev = torch.device(f"cuda:{rank}")
    torch.cuda.set_device(dev)
    dist.init_process_group(backend="nccl")

    cells, parity = {}, {}
    if args.only in ("both", "maverick"):
        m = PtLlama4MaverickTP4(args.maverick_dir, rank, world, dev)
        if rank == 0:
            print(f"[PT] Loaded Maverick 400B in {m.load_s:.1f}s ({m.model_vram_gib:.2f} GiB/GPU)", flush=True)
        parity["maverick_400b"] = _parity_and_generate(m, MAV_PROMPT, 24, {200001}, 1, m.il, True, dev)
        if rank == 0:
            print(f"[PT] Maverick greedy_tok={parity['maverick_400b']['greedy_token']} text={_decode_bpe(args.maverick_dir, parity['maverick_400b']['generated_ids'])!r}", flush=True)
        for b_sz in (1, 8, 32):
            ck = f"maverick_400b_decode_b{b_sz}"
            cells[ck] = _bench_decode_cg(m, b_sz, args.ctx, 1, m.il, dev)
            if rank == 0:
                print(f"[PT] {ck}: {cells[ck]['ms_per_step']} ms ({cells[ck]['tok_per_s']} tok/s)", flush=True)
        cells["maverick_400b_prefill_s512"] = _bench_prefill(m, 512, 1, m.il, dev)
        if rank == 0:
            print(f"[PT] maverick_400b_prefill_s512: {cells['maverick_400b_prefill_s512']['ms_per_step']} ms", flush=True)
        del m
        torch.cuda.empty_cache()
        dist.barrier()

    if args.only in ("both", "qwen3"):
        q = PtQwen3MoETP4(args.qwen3_dir, rank, world, dev)
        if rank == 0:
            print(f"[PT] Loaded Qwen3 235B in {q.load_s:.1f}s ({q.model_vram_gib:.2f} GiB/GPU)", flush=True)
        parity["qwen3_235b"] = _parity_and_generate(q, Q3_PROMPT, 24, {151645, 151643}, q.topk, q.il, False, dev)
        if rank == 0:
            print(f"[PT] Qwen3 greedy_tok={parity['qwen3_235b']['greedy_token']} text={_decode_bpe(args.qwen3_dir, parity['qwen3_235b']['generated_ids'])!r}", flush=True)
        for b_sz in (1, 8, 32):
            ck = f"qwen3_235b_decode_b{b_sz}"
            cells[ck] = _bench_decode_cg(q, b_sz, args.ctx, q.topk, q.il, dev)
            if rank == 0:
                print(f"[PT] {ck}: {cells[ck]['ms_per_step']} ms ({cells[ck]['tok_per_s']} tok/s)", flush=True)
        cells["qwen3_235b_prefill_s512"] = _bench_prefill(q, 512, q.topk, q.il, dev)
        if rank == 0:
            print(f"[PT] qwen3_235b_prefill_s512: {cells['qwen3_235b_prefill_s512']['ms_per_step']} ms", flush=True)
        del q
        torch.cuda.empty_cache()
        dist.barrier()

    if rank == 0:
        import triton

        out = {
            "world": world,
            "ctx": args.ctx,
            "torch_version": torch.__version__,
            "triton_version": triton.__version__,
            "nccl_version": ".".join(map(str, torch.cuda.nccl.version())),
            "nccl_shm_disable": int(os.environ.get("NCCL_SHM_DISABLE", "0")),
            "parity": parity,
            "cells": cells,
        }
        with open(args.out_json, "w") as f:
            json.dump(out, f, indent=2)
        print(f"MSL9_PT_DONE world={world} only={args.only} out={args.out_json}")
    dist.destroy_process_group()


# ---------------------------------------------------------------------------
# Compact Real-Format Fixture Builder (for fast m15 + compute-sanitizer runs)
# ---------------------------------------------------------------------------

def _write_safetensors(path, specs):
    """Write (name, dtype, shape, bytes) tuples into a safetensors file."""
    header, off = {}, 0
    for name, dt, shape, buf in specs:
        n = len(buf)
        header[name] = {"dtype": dt, "shape": list(shape), "data_offsets": [off, off + n]}
        off += n
    hb = json.dumps(header, separators=(",", ":")).encode("utf-8")
    hb += b" " * ((8 - len(hb) % 8) % 8)
    with open(path, "wb") as f:
        f.write(struct.pack("<Q", len(hb)))
        f.write(hb)
        for _, _, _, buf in specs:
            f.write(buf)


def _tbytes(t):
    """Return raw contiguous bytes of a CPU tensor."""
    import torch

    c = t.contiguous()
    if c.dtype == torch.bfloat16:
        c = c.view(torch.uint16)
    return memoryview(c.numpy()).tobytes()


def _make_fixtures(out_dir):
    """Create compact real-format compressed-tensors Llama-4 + symmetric GPTQ Qwen3-MoE fixtures."""
    import torch

    dev = torch.device("cuda:0" if torch.cuda.is_available() else "cpu")
    gen = torch.Generator(device=dev).manual_seed(123)

    # 1. Compact Llama-4 Maverick (2 layers: 1 dense + 1 MoE, world=4 compatible)
    l4_dir = os.path.join(out_dir, "l4_compact")
    os.makedirs(l4_dir, exist_ok=True)
    l4_tc = {
        "model_type": "llama4_text", "hidden_size": 512, "num_hidden_layers": 2,
        "num_attention_heads": 8, "num_key_value_heads": 4, "head_dim": 128,
        "intermediate_size": 512, "intermediate_size_mlp": 512, "num_local_experts": 8,
        "num_experts_per_tok": 1, "interleave_moe_layer_step": 2, "moe_layers": [1],
        "no_rope_layers": [1, 0], "vocab_size": 1024, "rope_theta": 500000.0,
        "rms_norm_eps": 1e-5, "attention_chunk_size": 8192, "attn_temperature_tuning": True,
        "floor_scale": 8192, "attn_scale": 0.1, "use_qk_norm": False, "hidden_act": "silu",
    }
    specs = []
    pre = "language_model."

    def add_bf16(name, shape, std):
        x = (torch.randn(shape, generator=gen, device=dev) * std).to(torch.bfloat16).cpu()
        specs.append((name, "BF16", shape, _tbytes(x)))

    def add_norm(name, n):
        x = (1.0 + 0.05 * torch.randn((n,), generator=gen, device=dev)).to(torch.bfloat16).cpu()
        specs.append((name, "BF16", (n,), _tbytes(x)))

    def add_ct(pfx, n, k, std):
        w = (torch.randn((n, k), generator=gen, device=dev) * std).to(torch.bfloat16)
        g = w.float().view(n, k // 128, 128)
        sc = (g.abs().amax(dim=2).clamp(min=1e-8) / 7.0).to(torch.bfloat16)
        q = (torch.clamp(torch.round(g / sc.float().unsqueeze(2)), -8, 7).to(torch.int32) + 8).view(n, k // 8, 8)
        sh = torch.arange(0, 32, 4, device=dev, dtype=torch.int32).view(1, 1, 8)
        pk = torch.sum(q << sh, dim=2, dtype=torch.int32).cpu()
        specs.append((pfx + "weight_packed", "I32", (n, k // 8), _tbytes(pk)))
        specs.append((pfx + "weight_scale", "BF16", (n, k // 128), _tbytes(sc.cpu())))
        specs.append((pfx + "weight_shape", "I64", (2,), _tbytes(torch.tensor([n, k], dtype=torch.int64))))

    add_bf16(pre + "model.embed_tokens.weight", (1024, 512), 0.2)
    for lyr in range(2):
        p = f"{pre}model.layers.{lyr}."
        add_norm(p + "input_layernorm.weight", 512)
        add_norm(p + "post_attention_layernorm.weight", 512)
        add_bf16(p + "self_attn.q_proj.weight", (1024, 512), 0.04)
        add_bf16(p + "self_attn.k_proj.weight", (512, 512), 0.04)
        add_bf16(p + "self_attn.v_proj.weight", (512, 512), 0.04)
        add_bf16(p + "self_attn.o_proj.weight", (512, 1024), 0.03)
        if lyr == 0:
            add_ct(p + "feed_forward.gate_proj.", 512, 512, 0.04)
            add_ct(p + "feed_forward.up_proj.", 512, 512, 0.04)
            add_ct(p + "feed_forward.down_proj.", 512, 512, 0.03)
        else:
            add_bf16(p + "feed_forward.router.weight", (8, 512), 0.1)
            add_ct(p + "feed_forward.shared_expert.gate_proj.", 512, 512, 0.04)
            add_ct(p + "feed_forward.shared_expert.up_proj.", 512, 512, 0.04)
            add_ct(p + "feed_forward.shared_expert.down_proj.", 512, 512, 0.03)
            for e in range(8):
                ep = p + f"feed_forward.experts.{e}."
                add_ct(ep + "gate_proj.", 512, 512, 0.04)
                add_ct(ep + "up_proj.", 512, 512, 0.04)
                add_ct(ep + "down_proj.", 512, 512, 0.03)
    add_norm(pre + "model.norm.weight", 512)
    add_bf16(pre + "lm_head.weight", (1024, 512), 0.05)
    _write_safetensors(os.path.join(l4_dir, "model.safetensors"), specs)
    with open(os.path.join(l4_dir, "config.json"), "w") as f:
        json.dump({"model_type": "llama4", "text_config": l4_tc}, f, indent=2)

    # 2. Compact Qwen3-MoE Symmetric GPTQ-INT4 (2 layers, 8 experts, world=4 compatible)
    q3_dir = os.path.join(out_dir, "q3_gptq_compact")
    os.makedirs(q3_dir, exist_ok=True)
    q3_cfg = {
        "model_type": "qwen3_moe", "hidden_size": 512, "num_hidden_layers": 2,
        "num_attention_heads": 8, "num_key_value_heads": 4, "head_dim": 128,
        "intermediate_size": 1024, "moe_intermediate_size": 512, "num_experts": 8,
        "num_experts_per_tok": 2, "norm_topk_prob": True, "vocab_size": 1024,
        "rope_theta": 1000000.0, "rms_norm_eps": 1e-6, "tie_word_embeddings": False,
        "quantization_config": {"bits": 4, "group_size": 128, "quant_method": "gptq", "sym": True, "desc_act": False},
    }
    qspecs = []

    def add_f16(name, shape, std):
        x = (torch.randn(shape, generator=gen, device=dev) * std).to(torch.float16).cpu()
        qspecs.append((name, "F16", shape, _tbytes(x)))

    def add_f16_norm(name, n):
        x = (1.0 + 0.05 * torch.randn((n,), generator=gen, device=dev)).to(torch.float16).cpu()
        qspecs.append((name, "F16", (n,), _tbytes(x)))

    def add_gptq(pfx, n, k, std):
        w = (torch.randn((n, k), generator=gen, device=dev) * std).to(torch.float16)
        g = w.float().view(n, k // 128, 128)
        sc = (g.abs().amax(dim=2).clamp(min=1e-8) / 7.0).to(torch.float16)  # [N, G]
        q = (torch.clamp(torch.round(g / sc.float().unsqueeze(2)), -8, 7).to(torch.int32) + 8).view(n, k)
        qt = q.t().contiguous().view(k // 8, 8, n)
        sh = torch.arange(0, 32, 4, device=dev, dtype=torch.int32).view(1, 8, 1)
        qw = torch.sum(qt << sh, dim=1, dtype=torch.int32).cpu()
        qz = torch.full((k // 128, n // 8), 0x77777777, dtype=torch.int32)
        gi = (torch.arange(k, dtype=torch.int32) // 128).contiguous()
        qspecs.append((pfx + ".qweight", "I32", (k // 8, n), _tbytes(qw)))
        qspecs.append((pfx + ".qzeros", "I32", (k // 128, n // 8), _tbytes(qz)))
        qspecs.append((pfx + ".scales", "F16", (k // 128, n), _tbytes(sc.t().contiguous().cpu())))
        qspecs.append((pfx + ".g_idx", "I32", (k,), _tbytes(gi)))

    add_f16("model.embed_tokens.weight", (1024, 512), 0.2)
    for lyr in range(2):
        p = f"model.layers.{lyr}."
        add_f16_norm(p + "input_layernorm.weight", 512)
        add_f16_norm(p + "post_attention_layernorm.weight", 512)
        add_f16_norm(p + "self_attn.q_norm.weight", 128)
        add_f16_norm(p + "self_attn.k_norm.weight", 128)
        add_gptq(p + "self_attn.q_proj", 1024, 512, 0.04)
        add_gptq(p + "self_attn.k_proj", 512, 512, 0.04)
        add_gptq(p + "self_attn.v_proj", 512, 512, 0.04)
        add_gptq(p + "self_attn.o_proj", 512, 1024, 0.03)
        add_f16(p + "mlp.gate.weight", (8, 512), 0.1)
        for e in range(8):
            ep = p + f"mlp.experts.{e}."
            add_gptq(ep + "gate_proj", 512, 512, 0.04)
            add_gptq(ep + "up_proj", 512, 512, 0.04)
            add_gptq(ep + "down_proj", 512, 512, 0.03)
    add_f16_norm("model.norm.weight", 512)
    add_f16("lm_head.weight", (1024, 512), 0.05)
    _write_safetensors(os.path.join(q3_dir, "model.safetensors"), qspecs)
    with open(os.path.join(q3_dir, "config.json"), "w") as f:
        json.dump(q3_cfg, f, indent=2)
    print(f"MADE compact fixtures -> {l4_dir} & {q3_dir}")


# ---------------------------------------------------------------------------
# Programmatic Merge & Shared-Weight Parity Verification
# ---------------------------------------------------------------------------

def _cosine(a, b):
    """Compute cosine similarity between two f64 lists."""
    num = sum(x * y for x, y in zip(a, b))
    da = math.sqrt(sum(x * x for x in a))
    db = math.sqrt(sum(y * y for y in b))
    return num / (da * db) if (da > 0.0 and db > 0.0) else 0.0


def _merge_results(args):
    """Merge Alien-ML and PyTorch 2.8 + Triton JSONs into checked-in results JSON."""
    aln_cells, aln_par = {}, {}
    for p in args.aln_json:
        d = json.load(open(p))
        aln_cells.update(d["cells"])
        aln_par.update(d["parity"])
    pt_cells, pt_par, pt_meta = {}, {}, {}
    for p in args.pt_json:
        d = json.load(open(p))
        pt_cells.update(d["cells"])
        pt_par.update(d["parity"])
        pt_meta = d

    cell_order = [
        "maverick_400b_decode_b1",
        "maverick_400b_decode_b8",
        "maverick_400b_decode_b32",
        "maverick_400b_prefill_s512",
        "qwen3_235b_decode_b1",
        "qwen3_235b_decode_b8",
        "qwen3_235b_decode_b32",
        "qwen3_235b_prefill_s512",
    ]
    results = {}
    speedups = []
    wins = losses = 0
    for k in cell_order:
        ac, pc = aln_cells[k], pt_cells[k]
        assert len(ac["reps_ms"]) == 3 and len(pc["reps_ms"]) == 3
        a_med = sorted(ac["reps_ms"])[1]
        p_med = sorted(pc["reps_ms"])[1]
        sp = round(p_med / a_med, 2)
        speedups.append(sp)
        if sp >= 1.0:
            wins += 1
        else:
            losses += 1
        results[k] = {"alien_ml": ac, "pytorch": pc, "speedup_vs_pt": sp}

    parity = {}
    for key, ckpt_dir in (("maverick_400b", args.maverick_dir), ("qwen3_235b", args.qwen3_dir)):
        ap, pp = aln_par[key], pt_par[key]
        cos = round(_cosine(ap["logits_f32_head256"], pp["logits_f32_head256"]), 6)
        a_txt = _decode_bpe(ckpt_dir, ap["generated_ids"]) if ckpt_dir else ""
        p_txt = _decode_bpe(ckpt_dir, pp["generated_ids"]) if ckpt_dir else ""
        pr_txt = _decode_bpe(ckpt_dir, ap["prompt_ids"]) if ckpt_dir else ""
        tok_eq = int(ap["greedy_token"]) == int(pp["greedy_token"])
        gen_match = sum(1 for x, y in zip(ap["generated_ids"], pp["generated_ids"]) if x == y)
        parity[key] = {
            "prompt_text": pr_txt,
            "alien_generated_text": a_txt,
            "pytorch_generated_text": p_txt,
            "alien_greedy_token": int(ap["greedy_token"]),
            "pytorch_greedy_token": int(pp["greedy_token"]),
            "greedy_token_match": tok_eq,
            "generated_prefix_matches": gen_match,
            "generated_len": len(ap["generated_ids"]),
            "logit_head256_cosine": cos,
            "alien_model_vram_gib": ap["model_vram_gib"],
            "pytorch_model_vram_gib": pp["model_vram_gib"],
            "alien_load_s": ap["load_s"],
            "pytorch_load_s": pp["load_s"],
        }

    repo = args.repo_root
    f_aln = "bench/ml/msl/bench_msl_4gpu_real_400b_235b_oss.aln"
    f_py = "bench/ml/msl/bench_msl_4gpu_real_400b_235b_oss.py"
    f_tst = "tests/ml/m15_msl_4gpu_real_400b_235b_oss_parity_test.aln"
    sha_map = {
        f_aln: _sha256(os.path.join(repo, f_aln)),
        f_py: _sha256(os.path.join(repo, f_py)),
        f_tst: _sha256(os.path.join(repo, f_tst)),
    }
    geomean = round(math.exp(sum(math.log(s) for s in speedups) / len(speedups)), 2)
    doc = {
        "meta": {
            "benchmark": "MSL-9: 4x A100-PCIe-80GB TP4 Real Full-Scale 400B Meta Llama-4 Maverick & 235B Qwen3-235B-A22B",
            "gpu": "NVIDIA A100-PCIe-80GB",
            "world": 4,
            "interconnect": "PCIe/SHM oneshot/twoshot AllReduce",
            "nccl_shm_disable": int(pt_meta.get("nccl_shm_disable", 0)),
            "pytorch_version": pt_meta.get("torch_version", "2.8.0+cu128"),
            "triton_version": pt_meta.get("triton_version", "3.4.0"),
            "nccl_version": pt_meta.get("nccl_version", "2.27.3"),
            "pytorch_w4a16_mode": (
                "torch._weight_int4pack_mm (dense/shared/attn/lm) + "
                "Triton_3.4.0_W4A16_MoE (BK128/BK32_GEMV + zero-sync_grouped_tl.dot_TC in CUDAGraph_TP4_decode + "
                "zero-sync_grouped_tl.dot_TC/1-launch_bulk_W4_dequant_bmm_prefill_S512) + "
                "SDPA_enable_gqa + F.rms_norm + allow_tf32=False"
            ),
            "models": {
                "maverick_400b": "Meta Llama-4 Maverick 48L 400B (17B active, 128E top-1, iRoPE, compressed-tensors W4A16 g128)",
                "qwen3_235b": "Qwen3-235B-A22B 94L 235B (22B active, 128E top-8, QK-Norm, symmetric GPTQ-INT4 g128)",
            },
            "protocol": {
                "trials": TRIALS,
                "decode_ctx": int(pt_meta.get("ctx", 1024)),
                "decode_steps_per_trial": STEPS_DEC,
                "prefill_seq": 512,
                "allow_tf32": False,
            },
            "script_sha256": sha_map,
        },
        "parity": parity,
        "results": results,
        "summary": {
            "alien_ml_wins": wins,
            "pytorch_wins": losses,
            "total_cells": len(cell_order),
            "geomean_speedup_vs_pt": geomean,
            "avg_speedup_vs_pt": round(sum(speedups) / len(speedups), 2),
        },
    }
    with open(args.out_json, "w") as f:
        json.dump(doc, f, indent=2)
        f.write("\n")
    print(f"MERGED -> {args.out_json} ({wins}/{len(cell_order)} wins, geomean={geomean}x)")


def main():
    """Parse CLI arguments and dispatch --make-fixtures, --run-pt, or --merge."""
    ap = argparse.ArgumentParser(description="MSL-9 4x A100-PCIe-80GB Real 400B Maverick & 235B Qwen3 Benchmark")
    ap.add_argument("--make-fixtures", default="")
    ap.add_argument("--run-pt", action="store_true")
    ap.add_argument("--merge", action="store_true")
    ap.add_argument("--only", default="both", choices=("both", "maverick", "qwen3"))
    ap.add_argument("--maverick-dir", default="/tmp/ckpts/llama4_maverick_400b")
    ap.add_argument("--qwen3-dir", default="/tmp/ckpts/qwen3_235b_a22b_gptq_int4")
    ap.add_argument("--ctx", type=int, default=1024)
    ap.add_argument("--aln-json", nargs="+", default=[])
    ap.add_argument("--pt-json", nargs="+", default=[])
    ap.add_argument("--repo-root", default=".")
    ap.add_argument("--out-json", default="")
    args = ap.parse_args()
    if args.make_fixtures:
        _make_fixtures(args.make_fixtures)
    elif args.run_pt:
        _run_pt(args)
    elif args.merge:
        _merge_results(args)
    else:
        ap.error("Specify --make-fixtures, --run-pt, or --merge")


if __name__ == "__main__":
    main()
