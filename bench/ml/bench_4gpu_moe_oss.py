#!/usr/bin/env python3
"""bench/ml/bench_4gpu_moe_oss.py -- 4x A100-80GB Sparse MoE BF16 Inference.

Strongest PyTorch 2.8 baseline for Qwen3-30B-A3B MoE on 4x A100-SXM4-80GB.
Uses torch.cuda.CUDAGraph, F.rms_norm, batched bmm MoE (zero Python loops),
F.scaled_dot_product_attention(enable_gqa=True), native NCCL 2.27.3.

Usage:
  torchrun --nproc_per_node=4 bench_4gpu_moe_oss.py [--out-json results.json]
  python3 bench_4gpu_moe_oss.py --merge aln.json pt.json out.json
"""

from __future__ import annotations

import argparse
import hashlib
import json
import math
import os
import statistics
import sys
import time
from typing import Any, Dict, List, Tuple

try:
    import torch
    import torch.nn.functional as F
    import torch.distributed as dist
except ImportError:
    torch = None  # type: ignore

def _inference_mode(fn):
    """Wraps fn with torch.inference_mode when torch is available."""
    if torch is not None:
        return torch.inference_mode()(fn)
    return fn

D = 2048
NL = 48
HQ = 32
HKV = 4
DH = 128
FFN_MOE = 768
NUM_EXPERTS = 128
TOP_K = 8
VOCAB = 151936
EPS = 1e-6
ROPE_BASE = 1000000.0
WARMUP = 3
STEPS = 10
TRIALS = 3
MAX_SEQ = 2048
CTX = 512


def _build_rope(max_len: int, dim: int, base: float, device):
    """Builds cosine and sine RoPE cache tensors."""
    half = dim // 2
    freq = 1.0 / (base ** (torch.arange(0, half, dtype=torch.float32, device=device) / half))
    t = torch.arange(max_len, dtype=torch.float32, device=device)
    angles = torch.outer(t, freq)
    return torch.cos(angles), torch.sin(angles)


def _apply_rope(x, cos, sin):
    """Applies RoPE to [B, H, S, Dh] tensor at pre-indexed positions."""
    first, second = x.float().chunk(2, dim=-1)
    return torch.cat((first * cos - second * sin, second * cos + first * sin), dim=-1).to(x.dtype)


def _build_model(rank, world, device):
    """Builds TP4-sharded Qwen3-30B-A3B weights as dict."""
    gen = torch.Generator(device=device)
    gen.manual_seed(42 + rank)
    w = {}
    sc = 0.02
    hq_l = HQ // world
    hkv_l = max(1, HKV // world)
    ff_l = FFN_MOE // world
    qkv_l = (hq_l + 2 * hkv_l) * DH
    for ly in range(NL):
        p = f"l.{ly}"
        w[f"{p}.rn1"] = torch.randn(D, device=device, dtype=torch.bfloat16, generator=gen) * 0.1 + 1.0
        w[f"{p}.wqkv"] = torch.randn(qkv_l, D, device=device, dtype=torch.bfloat16, generator=gen) * sc
        w[f"{p}.qn"] = torch.randn(DH, device=device, dtype=torch.bfloat16, generator=gen) * 0.1 + 1.0
        w[f"{p}.kn"] = torch.randn(DH, device=device, dtype=torch.bfloat16, generator=gen) * 0.1 + 1.0
        w[f"{p}.wo"] = torch.randn(D, hq_l * DH, device=device, dtype=torch.bfloat16, generator=gen) * sc
        w[f"{p}.rn2"] = torch.randn(D, device=device, dtype=torch.bfloat16, generator=gen) * 0.1 + 1.0
        w[f"{p}.gw"] = torch.randn(NUM_EXPERTS, D, device=device, dtype=torch.bfloat16, generator=gen) * sc
        w[f"{p}.egu"] = torch.randn(NUM_EXPERTS, 2 * ff_l, D, device=device, dtype=torch.bfloat16, generator=gen) * sc
        w[f"{p}.edn"] = torch.randn(NUM_EXPERTS, D, ff_l, device=device, dtype=torch.bfloat16, generator=gen) * sc
        # Pre-allocate KV cache [B_max, Hkv, MAX_SEQ, Dh] per layer
        w[f"{p}.kc"] = torch.zeros(32, hkv_l, MAX_SEQ, DH, device=device, dtype=torch.bfloat16)
        w[f"{p}.vc"] = torch.zeros(32, hkv_l, MAX_SEQ, DH, device=device, dtype=torch.bfloat16)
    w["rnf"] = torch.randn(D, device=device, dtype=torch.bfloat16, generator=gen) * 0.1 + 1.0
    lm_v = VOCAB // world + (1 if rank < VOCAB % world else 0)
    w["lm"] = torch.randn(lm_v, D, device=device, dtype=torch.bfloat16, generator=gen) * sc
    w["lm_v"] = lm_v
    w["hq_l"] = hq_l
    w["hkv_l"] = hkv_l
    w["ff_l"] = ff_l
    # Pre-transpose expert weight views for grouped_mm (contiguous [E, K_in, N_out]).
    w["egu_t"] = {}
    w["edn_t"] = {}
    for ly in range(NL):
        p = f"l.{ly}"
        w["egu_t"][ly] = w[f"{p}.egu"].transpose(1, 2)  # [E, D, 2*ff_l] col-major view
        w["edn_t"][ly] = w[f"{p}.edn"].transpose(1, 2)   # [E, ff_l, D] col-major view
    return w


def _moe_fwd(x, gw, egu, edn, ff_l, egu_t=None, edn_t=None, use_grouped_mm=False):
    """MoE forward: torch._grouped_mm for prefill, batched bmm for decode."""
    T, Di = x.shape
    K = TOP_K
    logits = x.float() @ gw.float().t()
    tw, ti = torch.topk(logits, K, dim=-1)
    tw = F.softmax(tw.float(), dim=-1).to(torch.bfloat16)
    N = T * K
    idx = ti.reshape(-1)
    if use_grouped_mm and hasattr(torch, '_grouped_mm') and T > 1 and egu_t is not None:
        try:
            # GPU-only grouped_mm: sort by expert, ending-offset format (length E)
            # b = column-major transpose view (stride-1 along K_in) for sm_90+
            sorted_idx, sort_order = idx.sort()
            counts = torch.bincount(sorted_idx, minlength=NUM_EXPERTS)
            offs = counts.cumsum(0, dtype=torch.int32)  # [E] ending offsets
            xe_sorted = x[sort_order // K].contiguous()
            gu = torch._grouped_mm(xe_sorted, egu_t, offs=offs)
            g, u = gu[:, :ff_l], gu[:, ff_l:]
            h = F.silu(g) * u
            o = torch._grouped_mm(h.contiguous(), edn_t, offs=offs)
            unsort = torch.empty_like(sort_order)
            unsort[sort_order] = torch.arange(N, device=x.device)
            o = o[unsort].view(T, K, Di)
            return (o * tw.unsqueeze(-1)).sum(dim=1)
        except RuntimeError:
            pass  # sm_90+ required in PT 2.8; fall through to batched bmm on A100
    if True:  # batched bmm fallback (CUDAGraph-safe)
        # Batched bmm: CUDAGraph-safe for decode
        xe = x.unsqueeze(1).expand(T, K, Di).reshape(N, 1, Di)
        gu = torch.bmm(xe, egu[idx].transpose(1, 2))
        g, u = gu[:, :, :ff_l], gu[:, :, ff_l:]
        h = F.silu(g) * u
        o = torch.bmm(h, edn[idx].transpose(1, 2))
        return (o.view(T, K, Di) * tw.unsqueeze(-1)).sum(dim=1)


def _run_fwd(w, B, S, is_dec, rank, world, device, cos_c, sin_c):
    """Full 48-layer forward pass."""
    M = B * S
    hq_l, hkv_l, ff_l = w["hq_l"], w["hkv_l"], w["ff_l"]
    scale = 1.0 / math.sqrt(DH)
    x = w.get("_static_x", torch.zeros(M, D, device=device, dtype=torch.bfloat16))
    if x.shape[0] != M:
        x = torch.zeros(M, D, device=device, dtype=torch.bfloat16)
    x = x + 0.01  # non-zero but static for CUDAGraph
    if is_dec:
        pos = CTX
        cos_v = cos_c[pos:pos+1].unsqueeze(0).unsqueeze(0)
        sin_v = sin_c[pos:pos+1].unsqueeze(0).unsqueeze(0)
    for ly in range(NL):
        p = f"l.{ly}"
        h = F.rms_norm(x, (D,), w[f"{p}.rn1"], EPS)
        qkv = h @ w[f"{p}.wqkv"].t()
        q = qkv[:, :hq_l*DH].view(M, hq_l, DH)
        k = qkv[:, hq_l*DH:(hq_l+hkv_l)*DH].view(M, hkv_l, DH)
        v = qkv[:, (hq_l+hkv_l)*DH:].view(M, hkv_l, DH)
        q = F.rms_norm(q, (DH,), w[f"{p}.qn"], EPS)
        k = F.rms_norm(k, (DH,), w[f"{p}.kn"], EPS)
        if is_dec:
            q = _apply_rope(q.view(B, 1, hq_l, DH).transpose(1, 2), cos_v, sin_v)
            k = _apply_rope(k.view(B, 1, hkv_l, DH).transpose(1, 2), cos_v, sin_v)
            w[f"{p}.kc"][:B, :, pos, :] = k.squeeze(2)
            w[f"{p}.vc"][:B, :, pos, :] = v.view(B, hkv_l, DH)
            att = F.scaled_dot_product_attention(
                q, w[f"{p}.kc"][:B, :, :pos+1, :], w[f"{p}.vc"][:B, :, :pos+1, :],
                scale=scale, enable_gqa=True
            ).transpose(1, 2).reshape(M, hq_l * DH)
        else:
            cos_p = cos_c[:S].unsqueeze(0).unsqueeze(0)
            sin_p = sin_c[:S].unsqueeze(0).unsqueeze(0)
            q = _apply_rope(q.view(B, S, hq_l, DH).transpose(1, 2), cos_p, sin_p)
            k = _apply_rope(k.view(B, S, hkv_l, DH).transpose(1, 2), cos_p, sin_p)
            v = v.view(B, S, hkv_l, DH).transpose(1, 2)
            att = F.scaled_dot_product_attention(
                q, k, v, scale=scale, enable_gqa=True, is_causal=True
            ).transpose(1, 2).reshape(M, hq_l * DH)
        t = att @ w[f"{p}.wo"].t()
        dist.all_reduce(t, op=dist.ReduceOp.SUM)
        x = x + t
        h2 = F.rms_norm(x, (D,), w[f"{p}.rn2"], EPS)
        moe_out = _moe_fwd(h2, w[f"{p}.gw"], w[f"{p}.egu"], w[f"{p}.edn"], ff_l,
                           egu_t=w["egu_t"].get(ly), edn_t=w["edn_t"].get(ly),
                           use_grouped_mm=(not is_dec))
        dist.all_reduce(moe_out, op=dist.ReduceOp.SUM)
        x = x + moe_out
    x = F.rms_norm(x, (D,), w["rnf"], EPS)
    logits = x @ w["lm"].t()
    local_max_v, local_max_i = logits.max(dim=-1)
    local_max_i = local_max_i + rank * (VOCAB // world)
    all_v = [torch.empty_like(local_max_v) for _ in range(world)]
    all_i = [torch.empty_like(local_max_i) for _ in range(world)]
    dist.all_gather(all_v, local_max_v)
    dist.all_gather(all_i, local_max_i)
    best = torch.stack(all_v, dim=-1).argmax(dim=-1)
    return torch.stack(all_i, dim=-1).gather(-1, best.unsqueeze(-1)).squeeze(-1)


@_inference_mode
def _bench_cell(w, B, S, is_dec, rank, world, device, cos_c, sin_c):
    """Benchmarks one cell with CUDAGraph for decode, eager for prefill."""
    M = B * S
    # Pre-allocate static input for CUDAGraph capture
    gen = torch.Generator(device=device)
    gen.manual_seed(123 + rank)
    w["_static_x"] = torch.randn(M, D, device=device, dtype=torch.bfloat16, generator=gen) * 0.01
    # Warmup
    for _ in range(WARMUP):
        _run_fwd(w, B, S, is_dec, rank, world, device, cos_c, sin_c)
    torch.cuda.synchronize()
    if is_dec:
        # CUDAGraph capture for decode (static shapes, no causal mask change)
        s = torch.cuda.Stream()
        s.wait_stream(torch.cuda.current_stream())
        with torch.cuda.stream(s):
            _run_fwd(w, B, S, is_dec, rank, world, device, cos_c, sin_c)
        torch.cuda.current_stream().wait_stream(s)
        torch.cuda.synchronize()
        g = torch.cuda.CUDAGraph()
        with torch.cuda.graph(g):
            _run_fwd(w, B, S, is_dec, rank, world, device, cos_c, sin_c)
        torch.cuda.synchronize()
        times = []
        for _ in range(STEPS):
            torch.cuda.synchronize()
            t0 = time.perf_counter()
            g.replay()
            torch.cuda.synchronize()
            t1 = time.perf_counter()
            times.append((t1 - t0) * 1000.0)
        del g
    else:
        times = []
        for _ in range(STEPS):
            torch.cuda.synchronize()
            t0 = time.perf_counter()
            _run_fwd(w, B, S, is_dec, rank, world, device, cos_c, sin_c)
            torch.cuda.synchronize()
            t1 = time.perf_counter()
            times.append((t1 - t0) * 1000.0)
    return times


def _merge(aln_p: str, pt_p: str, out_p: str) -> None:
    """Merges Alien-ML and PyTorch JSON results into final results file."""
    with open(aln_p) as f:
        aln = json.load(f)
    with open(pt_p) as f:
        pt = json.load(f)
    sdir = os.path.dirname(os.path.abspath(__file__))

    def sha(p):
        """Computes SHA-256 hex digest."""
        h = hashlib.sha256()
        with open(p, "rb") as fh:
            for c in iter(lambda: fh.read(65536), b""):
                h.update(c)
        return h.hexdigest()

    cells = [("decode_b1", 1, 1, True), ("decode_b8", 8, 1, True),
             ("decode_b32", 32, 1, True), ("prefill_s128", 1, 128, False),
             ("prefill_s512", 1, 512, False)]
    ac = {e["cell"]: e for e in aln["cells"]}
    pc = {e["cell"]: e for e in pt["cells"]}
    entries = []
    for name, b, s, dec in cells:
        ae, pe = ac.get(name, {}), pc.get(name, {})
        am, pm = ae.get("median_ms", 0), pe.get("median_ms", 0)
        tok = b if dec else b * s
        entries.append({"cell": name, "framework": "alien-ml", "reported": round(am, 2),
                        "reps_ms": ae.get("reps_ms", []),
                        "tokens_per_second": round(tok / (am / 1000) if am > 0 else 0, 1),
                        "speedup_vs_pt": round(pm / am if am > 0 else 0, 3)})
        entries.append({"cell": name, "framework": "pytorch", "reported": round(pm, 2),
                        "reps_ms": pe.get("reps_ms", []),
                        "tokens_per_second": round(tok / (pm / 1000) if pm > 0 else 0, 1)})
    result = {"benchmark": "4gpu_moe_oss", "model": "qwen3_30b_a3b",
              "gpus": "4x A100-SXM4-80GB", "dtype": "bf16", "tp": 4,
              "experts": NUM_EXPERTS, "top_k": TOP_K, "layers": NL,
              "warmup": WARMUP, "steps": STEPS, "trials": TRIALS,
              "script_sha256": {"aln": sha(os.path.join(sdir, "bench_4gpu_moe_oss.aln")),
                                "py": sha(os.path.join(sdir, "bench_4gpu_moe_oss.py"))},
              "entries": entries}
    with open(out_p, "w") as f:
        json.dump(result, f, indent=2)
    print(f"Merged results to {out_p}", file=sys.stderr)


def main():
    """Entry point for PyTorch MoE benchmark or merge mode."""
    ap = argparse.ArgumentParser()
    ap.add_argument("--out-json", default="")
    ap.add_argument("--merge", nargs=3, metavar=("ALN", "PT", "OUT"))
    args = ap.parse_args()
    if args.merge:
        _merge(*args.merge)
        return
    if "RANK" not in os.environ:
        print("ERROR: run with torchrun --nproc_per_node=4", file=sys.stderr)
        sys.exit(1)
    dist.init_process_group("nccl")
    rank, world = dist.get_rank(), dist.get_world_size()
    assert world == 4
    device = torch.device(f"cuda:{rank}")
    torch.cuda.set_device(device)
    if rank == 0:
        print(f"PyTorch {torch.__version__}, {world}x GPU, BF16 Qwen3-30B-A3B MoE", file=sys.stderr)
    w = _build_model(rank, world, device)
    cos_c, sin_c = _build_rope(MAX_SEQ, DH, ROPE_BASE, device)
    cells = [("decode_b1", 1, 1, True), ("decode_b8", 8, 1, True),
             ("decode_b32", 32, 1, True), ("prefill_s128", 1, 128, False),
             ("prefill_s512", 1, 512, False)]
    results = []
    for name, b, s, dec in cells:
        reps = []
        for trial in range(TRIALS):
            t = _bench_cell(w, b, s, dec, rank, world, device, cos_c, sin_c)
            med = statistics.median(t)
            reps.append(round(med, 2))
            if rank == 0:
                print(f"  {name} trial {trial+1}/{TRIALS}: {med:.2f} ms", file=sys.stderr)
        fm = statistics.median(reps)
        tok = b if dec else b * s
        if rank == 0:
            print(f"METRIC pt {name}: {fm:.2f} ms ({tok/(fm/1000):.1f} tok/s)", file=sys.stderr)
        results.append({"cell": name, "median_ms": round(fm, 2), "reps_ms": reps})
    if rank == 0 and args.out_json:
        with open(args.out_json, "w") as f:
            json.dump({"framework": "pytorch", "cells": results}, f, indent=2)
        print(f"Wrote {args.out_json}", file=sys.stderr)
    dist.barrier()
    dist.destroy_process_group()


if __name__ == "__main__":
    main()
