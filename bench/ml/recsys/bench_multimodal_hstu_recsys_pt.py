#!/usr/bin/env python3
"""PyTorch + FAISS-GPU + FBGEMM reference & benchmark suite for the
End-to-End 3-Stage Multimodal Generative HSTU RecSys Pipeline.

Modes:
  --mode parity --out-dir <dir>
      Generates deterministic weights/inputs and exact FP32 (TF32 OFF)
      reference scores for:
        1) Generative HSTU Shared-Prefix Ranker across
           S_hist in {512, 1024, 4096, 8192} x C in {64, 128, 256}
        2) End-to-End 3-Stage Pipeline (IVF Retrieval -> TBE+MLP Pre-Rank -> HSTU)
  --mode bench --out-json <path>
      Benchmarks Stage 1A (CLIP-ViT-H-14 Text), Stage 1B (FAISS-GPU 1M IVF-SQ8),
      Stage 2 (FBGEMM TBE + torch.compile MLP), Stage 3 (PyTorch Eager &
      torch.compile Generative HSTU Cached & Naive Uncached across
      S_hist in {1024, 4096, 8192, 16384} x C in {64, 128, 256}), and Full E2E.
"""

import argparse
import math
import os
import sys
from pathlib import Path
import time

import faiss
import numpy as np
import torch
import torch.nn as nn
import torch.nn.functional as F

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from _bench_common import write_compact_json


def time_bucket_exact(dt: torch.Tensor, t_buckets: int) -> torch.Tensor:
    """Exact integer bit-length bucket matching CUDA `32 - __clz(dt)` (zero float log2)."""
    d = dt.clamp(min=0).to(torch.int64)
    b = torch.zeros_like(d)
    for k in range(31):
        b = b + (d >= (1 << k)).to(torch.int64)
    return b.clamp(min=0, max=t_buckets - 1)


class HstuLayerRef(nn.Module):
    """Standard open-source ICML 2024 HSTU layer (Pointwise SiLU-Attention + RAB)."""

    def __init__(self, dim: int, n_heads: int, p_max: int, t_buckets: int, eps: float = 1e-5):
        super().__init__()
        self.dim = dim
        self.n_heads = n_heads
        self.head_dim = dim // n_heads
        self.p_max = p_max
        self.t_buckets = t_buckets
        self.eps = eps
        self.ln1_g = nn.Parameter(torch.ones(dim))
        self.ln1_b = nn.Parameter(torch.zeros(dim))
        self.w_uvqk = nn.Parameter(torch.empty(dim, 4 * dim))
        self.b_uvqk = nn.Parameter(torch.zeros(4 * dim))
        self.b_pos = nn.Parameter(torch.zeros(n_heads, p_max))
        self.b_time = nn.Parameter(torch.zeros(n_heads, t_buckets))
        self.ln2_g = nn.Parameter(torch.ones(dim))
        self.ln2_b = nn.Parameter(torch.zeros(dim))
        self.w_o = nn.Parameter(torch.empty(dim, dim))
        self.b_o = nn.Parameter(torch.zeros(dim))

    def _ln(self, x: torch.Tensor, g: torch.Tensor, b: torch.Tensor) -> torch.Tensor:
        xf = x.float()
        mean = xf.mean(dim=-1, keepdim=True)
        var = ((xf - mean) ** 2).mean(dim=-1, keepdim=True)
        y = (xf - mean) * torch.rsqrt(var + self.eps) * g.float() + b.float()
        return y.to(x.dtype)

    def prefill_layer(self, x: torch.Tensor, t_hist: torch.Tensor, inv_norm: float):
        """Causal prefix prefill on [S, D] returning (x_out, K_h [H, S, dh], V_h [H, S, dh])."""
        S, D = x.shape
        H, dh = self.n_heads, self.head_dim
        xn = self._ln(x, self.ln1_g, self.ln1_b)
        uvqk = F.silu((xn @ self.w_uvqk).float() + self.b_uvqk.float()).to(xn.dtype)
        u, v, q, k = uvqk.split(D, dim=-1)
        q_h = q.view(S, H, dh).permute(1, 0, 2).contiguous()
        k_h = k.view(S, H, dh).permute(1, 0, 2).contiguous()
        v_h = v.view(S, H, dh).permute(1, 0, 2).contiguous()

        inv_sqrt_d = 1.0 / math.sqrt(dh)
        # Chunked causal attention to keep O(S) peak memory for large S
        o_h = torch.empty_like(q_h)
        chunk = 256
        pos_j = torch.arange(S, device=x.device)
        for i0 in range(0, S, chunk):
            i1 = min(i0 + chunk, S)
            qi = q_h[:, i0:i1, :]  # [H, B, dh]
            kj = k_h[:, :i1, :]    # [H, i1, dh]
            vj = v_h[:, :i1, :]
            scores = torch.matmul(qi.float(), kj.float().transpose(-1, -2)) * inv_sqrt_d
            pos_i = torch.arange(i0, i1, device=x.device)[:, None]
            pj = pos_j[:i1][None, :]
            mask = pj <= pos_i
            dp = (pos_i - pj).clamp(min=0, max=self.p_max - 1)
            dt = (t_hist[i0:i1, None] - t_hist[None, :i1]).clamp(min=0)
            tb = time_bucket_exact(dt, self.t_buckets)
            rab = self.b_pos.float()[:, dp] + self.b_time.float()[:, tb]
            attn = torch.where(mask[None, :, :], F.silu(scores + rab), torch.zeros_like(scores))
            oi = torch.matmul(attn.to(vj.dtype), vj).float() * inv_norm
            o_h[:, i0:i1, :] = oi.to(q_h.dtype)

        o_md = o_h.permute(1, 0, 2).contiguous().view(S, D)
        gated = self._ln(o_md, self.ln2_g, self.ln2_b) * u
        x_out = (x.float() + (gated @ self.w_o).float() + self.b_o.float()).to(x.dtype)
        return x_out, k_h, v_h

    def score_candidates_cached(
        self,
        x_cand: torch.Tensor,
        k_h: torch.Tensor,
        v_h: torch.Tensor,
        rab_hist: torch.Tensor,
        inv_norm: float,
    ) -> torch.Tensor:
        """Candidate-parallel HSTU layer against cached K_h/V_h [H, S, dh] + self term."""
        C, D = x_cand.shape
        H, dh = self.n_heads, self.head_dim
        xn = self._ln(x_cand, self.ln1_g, self.ln1_b)
        uvqk = F.silu((xn @ self.w_uvqk).float() + self.b_uvqk.float()).to(xn.dtype)
        u, v, q, k = uvqk.split(D, dim=-1)
        q_c = q.view(C, H, dh).permute(1, 0, 2).contiguous()
        k_c = k.view(C, H, dh).permute(1, 0, 2).contiguous()
        v_c = v.view(C, H, dh).permute(1, 0, 2).contiguous()

        inv_sqrt_d = 1.0 / math.sqrt(dh)
        # History cross-attention: [H, C, S]
        scores_h = torch.matmul(q_c, k_h.transpose(-1, -2)).float() * inv_sqrt_d
        attn_h = F.silu(scores_h + rab_hist[:, None, :])
        o_hist = torch.matmul(attn_h.to(v_h.dtype), v_h).float()

        # Candidate self-attention term
        self_dot = (q_c.float() * k_c.float()).sum(dim=-1, keepdim=True) * inv_sqrt_d
        self_bias = (self.b_pos[:, 0] + self.b_time[:, 0]).float()[:, None, None]
        o_self = F.silu(self_dot + self_bias) * v_c.float()

        o_h = ((o_hist + o_self) * inv_norm).to(x_cand.dtype)
        o_md = o_h.permute(1, 0, 2).contiguous().view(C, D)
        gated = self._ln(o_md, self.ln2_g, self.ln2_b) * u
        return (x_cand.float() + (gated @ self.w_o).float() + self.b_o.float()).to(x_cand.dtype)


class HstuRankerRef(nn.Module):
    def __init__(self, n_layers: int, dim: int, n_heads: int, p_max: int, t_buckets: int, eps: float = 1e-5):
        super().__init__()
        self.layers = nn.ModuleList(
            [HstuLayerRef(dim, n_heads, p_max, t_buckets, eps) for _ in range(n_layers)]
        )
        self.w_head = nn.Parameter(torch.empty(dim))
        self.b_head = nn.Parameter(torch.zeros(1))
        self.dim = dim
        self.n_heads = n_heads
        self.p_max = p_max
        self.t_buckets = t_buckets

    def init_deterministic(self, seed: int):
        g = torch.Generator().manual_seed(seed)
        scale = 1.0 / math.sqrt(self.dim)
        for l in self.layers:
            l.ln1_g.data.copy_(1.0 + 0.05 * torch.randn(self.dim, generator=g))
            l.ln1_b.data.copy_(0.02 * torch.randn(self.dim, generator=g))
            l.w_uvqk.data.copy_(scale * torch.randn(self.dim, 4 * self.dim, generator=g))
            l.b_uvqk.data.copy_(0.02 * torch.randn(4 * self.dim, generator=g))
            l.b_pos.data.copy_(0.05 * torch.randn(self.n_heads, self.p_max, generator=g))
            l.b_time.data.copy_(0.05 * torch.randn(self.n_heads, self.t_buckets, generator=g))
            l.ln2_g.data.copy_(1.0 + 0.05 * torch.randn(self.dim, generator=g))
            l.ln2_b.data.copy_(0.02 * torch.randn(self.dim, generator=g))
            l.w_o.data.copy_(scale * torch.randn(self.dim, self.dim, generator=g))
            l.b_o.data.copy_(0.02 * torch.randn(self.dim, generator=g))
        self.w_head.data.copy_(scale * torch.randn(self.dim, generator=g))
        self.b_head.data.copy_(0.01 * torch.randn(1, generator=g))

    def prefill(self, x_hist: torch.Tensor, t_hist: torch.Tensor):
        inv_norm = 1.0 / float(x_hist.shape[0] + 1)
        x = x_hist
        ks, vs = [], []
        for l in self.layers:
            x, kh, vh = l.prefill_layer(x, t_hist, inv_norm)
            ks.append(kh)
            vs.append(vh)
        return ks, vs

    def precompute_rabs(self, t_hist: torch.Tensor, t_req: int):
        S = t_hist.shape[0]
        dp = (S - torch.arange(S, device=t_hist.device)).clamp(min=0, max=self.p_max - 1)
        tb = time_bucket_exact((t_req - t_hist).clamp(min=0), self.t_buckets)
        return [(l.b_pos.float()[:, dp] + l.b_time.float()[:, tb]) for l in self.layers]

    def score_cached(self, x_cand, ks, vs, rabs, s_hist: int, pre_scores=None, alpha: float = 0.0):
        inv_norm = 1.0 / float(s_hist + 1)
        x = x_cand
        for l, kh, vh, rab in zip(self.layers, ks, vs, rabs):
            x = l.score_candidates_cached(x, kh, vh, rab, inv_norm)
        sc = (x.float() * self.w_head.float()).sum(dim=-1) + self.b_head.float()[0]
        if pre_scores is not None and alpha != 0.0:
            sc = sc + alpha * pre_scores.float()
        return sc

    def score_uncached_one(self, x_hist, t_hist, x_c, t_req: int):
        S = x_hist.shape[0]
        inv_norm = 1.0 / float(S + 1)
        x = torch.cat([x_hist, x_c[None, :]], dim=0)
        t_all = torch.cat([t_hist, torch.tensor([t_req], dtype=t_hist.dtype, device=t_hist.device)], dim=0)
        for l in self.layers:
            x, _, _ = l.prefill_layer(x, t_all, inv_norm)
        last = x[-1].float()
        return (last * self.w_head.float()).sum() + self.b_head.float()[0]


def save_bin(path: Path, t: torch.Tensor, dtype=np.float32):
    arr = t.detach().cpu().numpy().astype(dtype, copy=False)
    path.write_bytes(arr.tobytes())


def generate_parity_fixtures(out_dir: Path):
    """Generates strict FP32 (TF32 OFF) parity fixtures for Alien tests."""
    torch.backends.cuda.matmul.allow_tf32 = False
    torch.backends.cudnn.allow_tf32 = False
    device = torch.device("cuda:0")
    out_dir.mkdir(parents=True, exist_ok=True)

    cases = [
        ("s512_c64", 4, 256, 4, 512, 64, 1024, 32, 101),
        ("s1024_c128", 4, 512, 8, 1024, 128, 1024, 32, 202),
        ("s4096_c128", 4, 512, 8, 4096, 128, 1024, 32, 303),
        ("s8192_c256", 4, 512, 8, 8192, 256, 1024, 32, 404),
    ]
    manifest = {"cases": []}
    for name, nl, dim, nh, sh, c, pm, tb, seed in cases:
        cdir = out_dir / name
        cdir.mkdir(parents=True, exist_ok=True)
        model = HstuRankerRef(nl, dim, nh, pm, tb).to(device)
        model.init_deterministic(seed)

        g = torch.Generator().manual_seed(seed + 17)
        x_hist = (0.5 * torch.randn(sh, dim, generator=g)).to(device)
        # Monotonic realistic timestamps (seconds over ~30 days)
        deltas = torch.randint(1, 600, (sh,), generator=g, dtype=torch.int32)
        t_hist = torch.cumsum(deltas, dim=0).to(torch.int32).to(device)
        t_req = int(t_hist[-1].item()) + 42
        x_cand = (0.5 * torch.randn(c, dim, generator=g)).to(device)

        with torch.no_grad():
            ks, vs = model.prefill(x_hist, t_hist)
            rabs = model.precompute_rabs(t_hist, t_req)
            sc_fp32 = model.score_cached(x_cand, ks, vs, rabs, sh)
            # Also compute PyTorch BF16 reference (exact same BF16 inputs/weights) for Tensor Core check
            m_bf = HstuRankerRef(nl, dim, nh, pm, tb).to(device)
            m_bf.init_deterministic(seed)
            for l in m_bf.layers:
                l.w_uvqk.data = l.w_uvqk.data.to(torch.bfloat16)
                l.w_o.data = l.w_o.data.to(torch.bfloat16)
            xh_bf, xc_bf = x_hist.to(torch.bfloat16), x_cand.to(torch.bfloat16)
            ks_b, vs_b = m_bf.prefill(xh_bf, t_hist)
            rabs_b = m_bf.precompute_rabs(t_hist, t_req)
            sc_bf16 = m_bf.score_cached(xc_bf, ks_b, vs_b, rabs_b, sh)
            # Sanity-check PyTorch cached vs uncached on first 4 candidates
            if sh <= 1024:
                unc = torch.stack([model.score_uncached_one(x_hist, t_hist, x_cand[i], t_req) for i in range(4)])
                diff = (sc_fp32[:4] - unc).abs().max().item()
                assert diff < 1e-4, f"PyTorch cached vs uncached mismatch: {diff}"

        save_bin(cdir / "x_hist.f32", x_hist, np.float32)
        save_bin(cdir / "t_hist.i32", t_hist, np.int32)
        save_bin(cdir / "x_cand.f32", x_cand, np.float32)
        save_bin(cdir / "w_head.f32", model.w_head, np.float32)
        save_bin(cdir / "b_head.f32", model.b_head, np.float32)
        save_bin(cdir / "ref_scores.f32", sc_fp32, np.float32)
        save_bin(cdir / "ref_scores_bf16.f32", sc_bf16, np.float32)
        for li, l in enumerate(model.layers):
            save_bin(cdir / f"l{li}_ln1_g.f32", l.ln1_g)
            save_bin(cdir / f"l{li}_ln1_b.f32", l.ln1_b)
            save_bin(cdir / f"l{li}_w_uvqk.f32", l.w_uvqk)
            save_bin(cdir / f"l{li}_b_uvqk.f32", l.b_uvqk)
            save_bin(cdir / f"l{li}_b_pos.f32", l.b_pos)
            save_bin(cdir / f"l{li}_b_time.f32", l.b_time)
            save_bin(cdir / f"l{li}_ln2_g.f32", l.ln2_g)
            save_bin(cdir / f"l{li}_ln2_b.f32", l.ln2_b)
            save_bin(cdir / f"l{li}_w_o.f32", l.w_o)
            save_bin(cdir / f"l{li}_b_o.f32", l.b_o)

        top10 = torch.topk(sc_fp32, 10).indices.cpu().tolist()
        manifest["cases"].append({
            "name": name, "n_layers": nl, "dim": dim, "n_heads": nh,
            "s_hist": sh, "c": c, "p_max": pm, "t_buckets": tb,
            "t_req": t_req, "top10": top10,
            "score_std": float(sc_fp32.std().item()),
        })
        print(f"[PARITY-GEN] {name}: std={sc_fp32.std().item():.4f} top10={top10}")

    # Stage-2 + Stage-3 E2E Parity Fixture (K=512 -> C=128 -> HSTU S_hist=4096 -> Top-10)
    e2e_dir = out_dir / "e2e_stage23"
    e2e_dir.mkdir(parents=True, exist_ok=True)
    N_items, K_ret, C_pre = 32768, 512, 128
    T_tables, L_bag, rows_t, D_emb, D_dense, D_hid = 16, 4, 2048, 64, 16, 256
    NL, D_mod, H_mod, S_h, Pm, Tb = 4, 512, 8, 4096, 1024, 32

    g = torch.Generator().manual_seed(777)
    cand_ids = torch.randperm(N_items, generator=g)[:K_ret].to(torch.int32)
    ret_scores = (0.8 + 0.1 * torch.randn(K_ret, generator=g)).to(torch.float32)
    tbe_w = (0.1 * torch.randn(T_tables * rows_t, D_emb, generator=g)).to(torch.float32)
    item_sparse = torch.randint(0, rows_t, (N_items, T_tables * L_bag), generator=g, dtype=torch.int32)
    item_dense = (0.3 * torch.randn(N_items, D_dense, generator=g)).to(torch.float32)
    item_emb = (0.5 * torch.randn(N_items, D_mod, generator=g)).to(torch.float32)
    D_in = 1 + D_dense + T_tables * D_emb
    w1 = (1.0 / math.sqrt(D_in) * torch.randn(D_in, D_hid, generator=g)).to(torch.float32)
    b1 = (0.02 * torch.randn(D_hid, generator=g)).to(torch.float32)
    w2 = (1.0 / math.sqrt(D_hid) * torch.randn(D_hid, 1, generator=g)).to(torch.float32)

    with torch.no_grad():
        # Exact Stage 2 Pre-Ranker in PyTorch FP32
        cids_l = cand_ids.long()
        sp_sel = item_sparse[cids_l].view(K_ret, T_tables, L_bag).long()
        tbe_parts = []
        for t in range(T_tables):
            tbl = tbe_w[t * rows_t : (t + 1) * rows_t]
            tbe_parts.append(tbl[sp_sel[:, t, :]].sum(dim=1))
        tbe_out = torch.cat(tbe_parts, dim=-1).to(device)  # [K, T*D_emb]
        mlp_in = torch.cat([ret_scores[:, None].to(device), item_dense[cids_l].to(device), tbe_out], dim=-1)
        pre_h = F.silu(mlp_in @ w1.to(device) + b1.to(device))
        pre_sc = (pre_h @ w2.to(device)).squeeze(-1)
        top_pre_val, top_pre_pos = torch.topk(pre_sc, C_pre)
        sel_ids = cand_ids.to(device)[top_pre_pos]
        sel_emb = item_emb.to(device)[sel_ids.long()]

        # Stage 3 Generative HSTU Ranker on sel_emb
        hstu = HstuRankerRef(NL, D_mod, H_mod, Pm, Tb).to(device)
        hstu.init_deterministic(888)
        x_hist = (0.5 * torch.randn(S_h, D_mod, generator=g)).to(device)
        t_hist = torch.cumsum(torch.randint(1, 300, (S_h,), generator=g, dtype=torch.int32), dim=0).to(torch.int32).to(device)
        t_req = int(t_hist[-1].item()) + 60
        ks, vs = hstu.prefill(x_hist, t_hist)
        rabs = hstu.precompute_rabs(t_hist, t_req)
        final_sc = hstu.score_cached(sel_emb, ks, vs, rabs, S_h, pre_scores=top_pre_val, alpha=0.25)
        top10_pos = torch.topk(final_sc, 10).indices
        top10_item_ids = sel_ids[top10_pos].cpu().tolist()

    save_bin(e2e_dir / "cand_ids.i32", cand_ids, np.int32)
    save_bin(e2e_dir / "ret_scores.f32", ret_scores, np.float32)
    save_bin(e2e_dir / "tbe_w.f32", tbe_w, np.float32)
    save_bin(e2e_dir / "item_sparse.i32", item_sparse, np.int32)
    save_bin(e2e_dir / "item_dense.f32", item_dense, np.float32)
    save_bin(e2e_dir / "item_emb.f32", item_emb, np.float32)
    save_bin(e2e_dir / "w1.f32", w1, np.float32)
    save_bin(e2e_dir / "b1.f32", b1, np.float32)
    save_bin(e2e_dir / "w2.f32", w2, np.float32)
    save_bin(e2e_dir / "x_hist.f32", x_hist, np.float32)
    save_bin(e2e_dir / "t_hist.i32", t_hist, np.int32)
    save_bin(e2e_dir / "w_head.f32", hstu.w_head, np.float32)
    save_bin(e2e_dir / "b_head.f32", hstu.b_head, np.float32)
    save_bin(e2e_dir / "ref_pre_scores.f32", top_pre_val, np.float32)
    save_bin(e2e_dir / "ref_sel_ids.i32", sel_ids, np.int32)
    save_bin(e2e_dir / "ref_final_scores.f32", final_sc, np.float32)
    for li, l in enumerate(hstu.layers):
        save_bin(e2e_dir / f"l{li}_ln1_g.f32", l.ln1_g)
        save_bin(e2e_dir / f"l{li}_ln1_b.f32", l.ln1_b)
        save_bin(e2e_dir / f"l{li}_w_uvqk.f32", l.w_uvqk)
        save_bin(e2e_dir / f"l{li}_b_uvqk.f32", l.b_uvqk)
        save_bin(e2e_dir / f"l{li}_b_pos.f32", l.b_pos)
        save_bin(e2e_dir / f"l{li}_b_time.f32", l.b_time)
        save_bin(e2e_dir / f"l{li}_ln2_g.f32", l.ln2_g)
        save_bin(e2e_dir / f"l{li}_ln2_b.f32", l.ln2_b)
        save_bin(e2e_dir / f"l{li}_w_o.f32", l.w_o)
        save_bin(e2e_dir / f"l{li}_b_o.f32", l.b_o)

    manifest["e2e_stage23"] = {
        "n_items": N_items, "k_ret": K_ret, "c_pre": C_pre,
        "t_tables": T_tables, "l_bag": L_bag, "rows_t": rows_t,
        "d_emb": D_emb, "d_dense": D_dense, "d_hid": D_hid,
        "n_layers": NL, "dim": D_mod, "n_heads": H_mod, "s_hist": S_h,
        "p_max": Pm, "t_buckets": Tb, "t_req": t_req, "alpha": 0.25,
        "top10_item_ids": top10_item_ids,
    }
    write_compact_json(out_dir / "manifest.json", manifest)
    print(f"[PARITY-GEN] e2e_stage23 top10_item_ids={top10_item_ids}")


def gpu_bench_ms(fn, warmup=15, iters=50) -> float:
    for _ in range(warmup):
        fn()
    torch.cuda.synchronize()
    ev0 = torch.cuda.Event(enable_timing=True)
    ev1 = torch.cuda.Event(enable_timing=True)
    ev0.record()
    for _ in range(iters):
        fn()
    ev1.record()
    torch.cuda.synchronize()
    return ev0.elapsed_time(ev1) / float(iters)


class ClipTextRef(nn.Module):
    """Standard CLIP-ViT-H-14 Text Encoder (24L, d=1024, H=16, S=77)."""

    def __init__(self, n_layers=24, dim=1024, n_heads=16, mlp=4096, vocab=49408, seq=77, proj=1024):
        super().__init__()
        self.tok = nn.Embedding(vocab, dim)
        self.pos = nn.Parameter(torch.randn(seq, dim) * 0.01)
        self.layers = nn.ModuleList([
            nn.TransformerEncoderLayer(
                d_model=dim, nhead=n_heads, dim_feedforward=mlp,
                activation="gelu", batch_first=True, norm_first=True
            )
            for _ in range(n_layers)
        ])
        self.ln_f = nn.LayerNorm(dim)
        self.proj = nn.Linear(dim, proj, bias=False)
        mask = torch.full((seq, seq), float("-inf"))
        mask = torch.triu(mask, diagonal=1)
        self.register_buffer("causal_mask", mask)

    def forward(self, ids: torch.Tensor) -> torch.Tensor:
        x = self.tok(ids) + self.pos[None, :, :]
        for l in self.layers:
            x = l(x, src_mask=self.causal_mask, is_causal=True)
        x = self.ln_f(x)
        pooled = x[:, -1, :]
        out = self.proj(pooled)
        return F.normalize(out.float(), dim=-1)


def run_benchmarks(out_json: Path):
    device = torch.device("cuda:0")
    results = {
        "torch_version": torch.__version__,
        "faiss_version": faiss.__version__,
        "gpu_name": torch.cuda.get_device_name(0),
        "stage1_clip_txt": {},
        "stage1_faiss_1m": {},
        "stage2_fbgemm_prerank": {},
        "stage3_hstu": {},
        "e2e_ms": {},
    }

    # --- Stage 1A: CLIP-ViT-H-14 Text Encoder (B=1, S=77, BF16) ---
    clip_m = ClipTextRef().to(device=device, dtype=torch.bfloat16).eval()
    tok_ids = torch.randint(0, 49400, (1, 77), device=device)
    with torch.no_grad():
        clip_eager = gpu_bench_ms(lambda: clip_m(tok_ids), warmup=10, iters=30)
        clip_comp = torch.compile(clip_m, mode="reduce-overhead")
        clip_comp_ms = gpu_bench_ms(lambda: clip_comp(tok_ids), warmup=10, iters=30)
    results["stage1_clip_txt"] = {"eager_ms": round(clip_eager, 4), "compile_ms": round(clip_comp_ms, 4)}
    print(f"[PT] Stage 1A CLIP-ViT-H-14 Text (B=1, 24L, BF16): eager={clip_eager:.3f} ms, compile={clip_comp_ms:.3f} ms")
    del clip_m, clip_comp
    torch.cuda.empty_cache()

    # --- Stage 1B: FAISS-GPU 1.16.0 1,000,000 x 1024-d IVF1024,SQ8 ---
    N_db, D_db, nlist = 1_000_000, 1024, 1024
    rng = np.random.default_rng(42)
    centroids = rng.standard_normal((nlist, D_db), dtype=np.float32)
    centroids /= np.linalg.norm(centroids, axis=1, keepdims=True)
    # Build clustered 1M float32 db matching Alien's synthetic clustered generator
    assign = rng.integers(0, nlist, size=N_db)
    db = np.empty((N_db, D_db), dtype=np.float32)
    chunk = 100_000
    for i0 in range(0, N_db, chunk):
        i1 = min(i0 + chunk, N_db)
        v = centroids[assign[i0:i1]] + 0.04 * rng.standard_normal((i1 - i0, D_db), dtype=np.float32)
        v /= np.linalg.norm(v, axis=1, keepdims=True)
        db[i0:i1] = v
    q_np = (centroids[:16] + 0.03 * rng.standard_normal((16, D_db), dtype=np.float32))
    q_np /= np.linalg.norm(q_np, axis=1, keepdims=True)

    # Exact ground truth Top-10 for Recall@10 check (on GPU via matmul)
    with torch.no_grad():
        q_t = torch.from_numpy(q_np).to(device)
        gt_vals = torch.full((16, 10), -1e9, device=device)
        gt_ids = torch.zeros((16, 10), dtype=torch.int64, device=device)
        for i0 in range(0, N_db, 100_000):
            blk = torch.from_numpy(db[i0:i0 + 100_000]).to(device)
            sc = q_t @ blk.T
            bv, bi = torch.topk(sc, 10, dim=1)
            bi = bi + i0
            cat_v = torch.cat([gt_vals, bv], dim=1)
            cat_i = torch.cat([gt_ids, bi], dim=1)
            top_v, top_p = torch.topk(cat_v, 10, dim=1)
            gt_vals = top_v
            gt_ids = torch.gather(cat_i, 1, top_p)
        gt_top10 = gt_ids.cpu().numpy()

    quantizer = faiss.IndexFlatIP(D_db)
    cpu_ivf = faiss.IndexIVFScalarQuantizer(quantizer, D_db, nlist, faiss.ScalarQuantizer.QT_8bit, faiss.METRIC_INNER_PRODUCT)
    cpu_ivf.train(db[:100_000])
    cpu_ivf.add(db)
    res = faiss.StandardGpuResources()
    res.setTempMemory(512 * 1024 * 1024)
    gpu_ivf = faiss.index_cpu_to_gpu(res, 0, cpu_ivf)
    for nprobe in (16, 32):
        gpu_ivf.nprobe = nprobe
        for K in (128, 256, 512):
            # Recall@10 across 16 queries
            _, I16 = gpu_ivf.search(q_np, K)
            rec = np.mean([len(set(I16[i, :10]) & set(gt_top10[i])) / 10.0 for i in range(16)])
            q1 = q_np[:1]
            # Warmup + wall time (FAISS-GPU synchronizes internally on search)
            for _ in range(20):
                gpu_ivf.search(q1, K)
            torch.cuda.synchronize()
            t0 = time.perf_counter()
            iters_f = 100
            for _ in range(iters_f):
                gpu_ivf.search(q1, K)
            torch.cuda.synchronize()
            ms = (time.perf_counter() - t0) * 1000.0 / iters_f
            key = f"np{nprobe}_k{K}"
            results["stage1_faiss_1m"][key] = {"ms": round(ms, 4), "recall_at_10": round(float(rec), 4)}
            print(f"[FAISS-GPU 1.16] 1M x 1024 IVF1024,SQ8 nprobe={nprobe} K={K}: {ms:.4f} ms (Recall@10={rec:.4f})")
    del gpu_ivf, cpu_ivf, db, res
    torch.cuda.empty_cache()

    # --- Stage 2: FBGEMM TBE + torch.compile MLP Pre-Ranker (K=512 -> C=128) ---
    from fbgemm_gpu.split_table_batched_embeddings_ops_training import (
        SplitTableBatchedEmbeddingBagsCodegen, ComputeDevice, EmbeddingLocation
    )
    K_ret, C_pre = 512, 128
    T_tables, L_bag, rows_t, D_emb, D_dense, D_hid, D_mod = 16, 4, 100_000, 64, 16, 256, 512
    tbe_fb = SplitTableBatchedEmbeddingBagsCodegen(
        embedding_specs=[(rows_t, D_emb, EmbeddingLocation.DEVICE, ComputeDevice.CUDA) for _ in range(T_tables)],
        device=device,
    ).eval()
    idx_fb = torch.randint(0, rows_t, (K_ret * T_tables * L_bag,), device=device, dtype=torch.int64)
    offs_fb = torch.arange(0, K_ret * T_tables * L_bag + 1, L_bag, device=device, dtype=torch.int64)
    D_in = 1 + D_dense + T_tables * D_emb
    ret_sc = torch.randn(K_ret, 1, device=device)
    dense_f = torch.randn(K_ret, D_dense, device=device)
    item_emb_1m = torch.randn(100_000, D_mod, device=device, dtype=torch.bfloat16)
    cand_ids_g = torch.randint(0, 100_000, (K_ret,), device=device, dtype=torch.int64)

    class PreRankMlp(nn.Module):
        def __init__(self):
            super().__init__()
            self.fc1 = nn.Linear(D_in, D_hid)
            self.fc2 = nn.Linear(D_hid, 1, bias=False)

        def forward(self, ret_s, dns, tbe_o, cids, iemb):
            x = torch.cat([ret_s, dns, tbe_o], dim=-1)
            sc = self.fc2(F.silu(self.fc1(x))).squeeze(-1)
            tv, tp = torch.topk(sc, C_pre)
            sids = cids[tp]
            return sids, tv, iemb[sids]

    pre_mlp = PreRankMlp().to(device).eval()
    pre_mlp_c = torch.compile(pre_mlp, mode="reduce-overhead")
    with torch.no_grad():
        tbe_only_ms = gpu_bench_ms(lambda: tbe_fb(idx_fb, offs_fb), warmup=20, iters=100)
        stage2_eager_ms = gpu_bench_ms(lambda: pre_mlp(ret_sc, dense_f, tbe_fb(idx_fb, offs_fb), cand_ids_g, item_emb_1m), warmup=20, iters=100)
        stage2_comp_ms = gpu_bench_ms(lambda: pre_mlp_c(ret_sc, dense_f, tbe_fb(idx_fb, offs_fb), cand_ids_g, item_emb_1m), warmup=20, iters=100)
    results["stage2_fbgemm_prerank"] = {
        "fbgemm_tbe_only_ms": round(tbe_only_ms, 4),
        "eager_ms": round(stage2_eager_ms, 4),
        "compile_ms": round(stage2_comp_ms, 4),
    }
    print(f"[FBGEMM+PT] Stage 2 Pre-Rank (K=512->C=128, 16x100K TBE+MLP): tbe_only={tbe_only_ms:.4f} ms, eager={stage2_eager_ms:.4f} ms, compile={stage2_comp_ms:.4f} ms")
    del tbe_fb, pre_mlp, pre_mlp_c, item_emb_1m
    torch.cuda.empty_cache()

    # --- Stage 3: Generative HSTU (4L, D=512, H=8, d_h=64, BF16) ---
    NL, DIM, NH, PM, TB = 4, 512, 8, 1024, 32
    model = HstuRankerRef(NL, DIM, NH, PM, TB).to(device=device, dtype=torch.bfloat16).eval()
    model.init_deterministic(999)
    model = model.to(dtype=torch.bfloat16)

    for sh in (1024, 4096, 8192, 16384):
        x_hist = torch.randn(sh, DIM, device=device, dtype=torch.bfloat16)
        t_hist = torch.cumsum(torch.randint(1, 300, (sh,), device=device, dtype=torch.int32), dim=0).to(torch.int32)
        t_req = int(t_hist[-1].item()) + 60
        with torch.no_grad():
            ks, vs = model.prefill(x_hist, t_hist)
            rabs = model.precompute_rabs(t_hist, t_req)

        # Measure naive uncached 1-candidate cost to extrapolate C candidates (or exact for small C)
        with torch.no_grad():
            xc1 = torch.randn(DIM, device=device, dtype=torch.bfloat16)
            one_unc_ms = gpu_bench_ms(lambda: model.score_uncached_one(x_hist, t_hist, xc1, t_req), warmup=2, iters=5)

        for c in (64, 128, 256):
            x_cand = torch.randn(c, DIM, device=device, dtype=torch.bfloat16)
            pre_s = torch.randn(c, device=device, dtype=torch.float32)

            def run_cached(xc):
                return model.score_cached(xc, ks, vs, rabs, sh, pre_s, 0.25)

            with torch.no_grad():
                eager_ms = gpu_bench_ms(lambda: run_cached(x_cand), warmup=10, iters=30)
                comp_fn = torch.compile(run_cached, mode="max-autotune")
                comp_ms = gpu_bench_ms(lambda: comp_fn(x_cand), warmup=10, iters=30)

            naive_est_ms = one_unc_ms * c
            key = f"s{sh}_c{c}"
            results["stage3_hstu"][key] = {
                "pt_cached_eager_ms": round(eager_ms, 4),
                "pt_cached_compile_ms": round(comp_ms, 4),
                "pt_uncached_1cand_ms": round(one_unc_ms, 4),
                "pt_uncached_all_est_ms": round(naive_est_ms, 2),
            }
            print(f"[PT HSTU] S={sh:5d} C={c:3d}: cached_eager={eager_ms:.3f} ms, cached_compile={comp_ms:.3f} ms, uncached_est={naive_est_ms:.1f} ms")
            del comp_fn
        del ks, vs, rabs, x_hist, t_hist
        torch.cuda.empty_cache()

    # E2E totals (Stage 1B np32 K=512 + Stage 2 compile + Stage 3 compile C=128)
    s1b = results["stage1_faiss_1m"]["np32_k512"]["ms"]
    s1a = results["stage1_clip_txt"]["compile_ms"]
    s2 = results["stage2_fbgemm_prerank"]["compile_ms"]
    for sh in (1024, 4096, 8192, 16384):
        s3 = results["stage3_hstu"][f"s{sh}_c128"]["pt_cached_compile_ms"]
        warm = s1b + s2 + s3
        full = s1a + warm
        results["e2e_ms"][f"s{sh}_c128"] = {
            "warm_query_e2e_ms": round(warm, 4),
            "warm_query_qps": round(1000.0 / warm, 1),
            "full_multimodal_e2e_ms": round(full, 4),
            "full_multimodal_qps": round(1000.0 / full, 1),
        }

    out_json.parent.mkdir(parents=True, exist_ok=True)
    write_compact_json(out_json, results)
    print(f"[PT] Wrote benchmark results to {out_json}")


def main():
    p = argparse.ArgumentParser()
    p.add_argument("--mode", choices=["parity", "bench"], required=True)
    p.add_argument("--out-dir", type=Path, default=Path("/tmp/alien-w7-r1/parity_ref"))
    p.add_argument("--out-json", type=Path, default=Path("/tmp/alien-w7-r1/pt_bench.json"))
    args = p.parse_args()
    if args.mode == "parity":
        generate_parity_fixtures(args.out_dir)
    else:
        run_benchmarks(args.out_json)


if __name__ == "__main__":
    main()
