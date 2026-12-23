#!/usr/bin/env python3
"""PyTorch 2.8 A100 reference benchmark for ml.cuda_listwise_attn + merge JSON."""
import sys
from pathlib import Path
import torch
import torch.nn.functional as F

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from _bench_common import run_a100_merge_cli, time_eager_and_cudagraph


def bench_pt(row, warmup=20, iters=120):
    dt = torch.bfloat16 if row["dtype"] == "bf16" else torch.float32
    b, h, lq, lk, d = row["batch"], row["heads"], row["lq"], row["lk"], row["head_dim"]
    is_train = row["mode"] == "train"
    scale = d ** -0.5

    q = torch.full((b, h, lq, d), 0.1, device="cuda", dtype=dt, requires_grad=is_train)
    k = torch.full((b, h, lk, d), 0.1, device="cuda", dtype=dt, requires_grad=is_train)
    v = torch.full((b, h, lk, d), 0.1, device="cuda", dtype=dt, requires_grad=is_train)
    # Arbitrary [B, L_k] float validity mask -> [B, 1, 1, L_k] additive mask
    bi = torch.arange(b, device="cuda")[:, None]
    ki = torch.arange(lk, device="cuda")[None, :]
    valid_k = (lk // 4) + ((bi * 17) % ((lk * 3) // 4 + 1))
    m_raw = (ki < valid_k).to(torch.float32)
    do = torch.full((b, h, lq, d), 0.05, device="cuda", dtype=dt) if is_train else None

    def step():
        # Match arbitrary [B, L_k] float validity mask (zero-allocation broadcast in PyTorch)
        amask = torch.where(m_raw > 0.0, 0.0, float("-inf")).to(dt).view(b, 1, 1, lk)
        o = F.scaled_dot_product_attention(q, k, v, attn_mask=amask, scale=scale)
        if is_train:
            dq, dk, dv = torch.autograd.grad(o, (q, k, v), do, retain_graph=False)
            return o, dq, dk, dv
        return o

    return time_eager_and_cudagraph(step, warmup=warmup, iters=iters, prewarm_stream=True)


def main():
    run_a100_merge_cli(
        "a100_listwise_attn_vs_pytorch",
        "ALIEN_ML_PLAN_CG_PATCH=1 build/alien -O2 --lib-dir lib --file bench/ml/recsys/bench_a100_listwise_attn.aln --out-elf /tmp/bench_la && ALIEN_ML_PLAN_CG_PATCH=1 /tmp/bench_la --call main -- --out /tmp/aln_listwise_attn.json",
        "python3 bench/ml/recsys/bench_a100_listwise_attn_pt.py --alien /tmp/aln_listwise_attn.json --out bench/ml/results/results_a100_listwise_attn.json",
        bench_pt,
        disable_tf32=True,
        git_sha_len=0,
        round_pt=None,
    )


if __name__ == "__main__":
    main()
