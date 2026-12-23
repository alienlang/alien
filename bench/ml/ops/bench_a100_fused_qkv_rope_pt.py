#!/usr/bin/env python3
"""PyTorch 2.8 A100 baseline + JSON merger for ml.cuda_fused_qkv_rope."""
import sys
from pathlib import Path
import torch

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from _bench_common import run_a100_merge_cli, time_eager_and_cudagraph

def apply_rope_hs(x, cos, sin):
    d2 = x.shape[-1] // 2
    x0, x1 = x[..., :d2], x[..., d2:]
    c = cos.unsqueeze(1)
    s = sin.unsqueeze(1)
    return torch.cat([x0 * c - x1 * s, x0 * s + x1 * c], dim=-1)

def rmsnorm(x, w, eps=1e-6):
    xf = x.float()
    r = torch.rsqrt((xf * xf).mean(dim=-1, keepdim=True) + eps)
    return (xf * r).to(x.dtype) * w

def run_pt_cell(r, warm=15, iters=80):
    ntok, hq, hkv, hd = r["n_tok"], r["hq"], r["hkv"], r["head_dim"]
    dt = torch.bfloat16 if r["dtype"] == "bf16" else torch.float32
    is_tr = (r["mode"] == "train")
    qkn = r["has_qk_norm"]
    htot = hq + 2 * hkv
    qkv = torch.full((ntok, htot, hd), 0.25, device="cuda", dtype=dt, requires_grad=is_tr)
    cos = torch.full((ntok, hd // 2), 0.8, device="cuda", dtype=torch.float32)
    sin = torch.full((ntok, hd // 2), 0.6, device="cuda", dtype=torch.float32)
    wq = torch.ones((hd,), device="cuda", dtype=dt, requires_grad=is_tr) if qkn else None
    wk = torch.ones((hd,), device="cuda", dtype=dt, requires_grad=is_tr) if qkn else None
    dq = torch.full((hq, ntok, hd), 0.1, device="cuda", dtype=dt) if is_tr else None
    dk = torch.full((hkv, ntok, hd), 0.1, device="cuda", dtype=dt) if is_tr else None
    dv = torch.full((hkv, ntok, hd), 0.1, device="cuda", dtype=dt) if is_tr else None

    def fn():
        q, k, v = torch.split(qkv, [hq, hkv, hkv], dim=1)
        if qkn:
            q = rmsnorm(q, wq)
            k = rmsnorm(k, wk)
        q = apply_rope_hs(q.float(), cos, sin).to(dt)
        k = apply_rope_hs(k.float(), cos, sin).to(dt)
        qo = q.transpose(0, 1).contiguous()
        ko = k.transpose(0, 1).contiguous()
        vo = v.transpose(0, 1).contiguous()
        if is_tr:
            ins = (qkv, wq, wk) if qkn else (qkv,)
            return torch.autograd.grad((qo, ko, vo), ins, (dq, dk, dv))
        return qo, ko, vo

    return time_eager_and_cudagraph(fn, warmup=warm, iters=iters)


def main():
    run_a100_merge_cli(
        "a100_fused_qkv_rope_vs_pytorch",
        "ALIEN_ML_PLAN_CG_PATCH=1 build/alien -O2 --lib-dir lib --file bench/ml/ops/bench_a100_fused_qkv_rope.aln --out-elf /tmp/bench_qkv && ALIEN_ML_PLAN_CG_PATCH=1 /tmp/bench_qkv --call main -- --out /tmp/aln_fused_qkv_rope.json",
        "python3 bench/ml/ops/bench_a100_fused_qkv_rope_pt.py --alien /tmp/aln_fused_qkv_rope.json --out bench/ml/results/results_a100_fused_qkv_rope.json",
        run_pt_cell,
    )

if __name__ == "__main__":
    main()
