#!/usr/bin/env python3
"""PyTorch 2.8 A100 reference benchmark for ml.cuda_recsys_sparse_emb:
compares standard PyTorch nn.ModuleList([nn.EmbeddingBag(...) for _ in range(T)]) + stack
(both Eager and Manual CUDAGraph) against Alien's single-launch packed multi-table PTX."""
import sys
from pathlib import Path
import torch
import torch.nn as nn

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from _bench_common import run_a100_merge_cli, time_eager_and_cudagraph


def bench_pt(row, warmup=20, iters=100):
    dt = torch.bfloat16 if row["dtype"] == "bf16" else torch.float32
    b = row["batch"]
    ntab = row["n_tables"]
    rpt = row["rows_per_table"]
    k = row["pool_k"]
    d = row["dim"]
    mode = row["reduce"]
    is_train = row["mode"] == "train"

    bags = nn.ModuleList([
        nn.EmbeddingBag(rpt, d, mode=mode, sparse=False, device="cuda", dtype=dt)
        for _ in range(ntab)
    ])
    for emb in bags:
        emb.weight.requires_grad_(is_train)

    idxs_per_t = [torch.randint(0, rpt, (b * k,), device="cuda", dtype=torch.int64) for _ in range(ntab)]
    offs = torch.arange(0, b * k, k, device="cuda", dtype=torch.int64)
    dout = torch.full((b, ntab, d), 0.05, device="cuda", dtype=dt) if is_train else None
    ws = tuple(e.weight for e in bags)

    def step():
        outs = [bags[t](idxs_per_t[t], offs) for t in range(ntab)]
        y = torch.stack(outs, dim=1)
        if is_train:
            grads = torch.autograd.grad(y, ws, dout)
            return (y,) + grads
        return y

    return time_eager_and_cudagraph(step, warmup=warmup, iters=iters, prewarm_stream=True)


def main():
    run_a100_merge_cli(
        "a100_recsys_sparse_emb_vs_pytorch",
        "ALIEN_ML_PLAN_CG_PATCH=1 build/alien -O2 --lib-dir lib --file bench/ml/recsys/bench_a100_recsys_sparse_emb.aln --out-elf /tmp/bench_rse && ALIEN_ML_PLAN_CG_PATCH=1 /tmp/bench_rse --call main -- --out /tmp/aln_rse.json",
        "python3 bench/ml/recsys/bench_a100_recsys_sparse_emb_pt.py --alien /tmp/aln_rse.json --out bench/ml/results/results_a100_recsys_sparse_emb.json",
        bench_pt,
        git_sha_len=0,
        round_pt=None,
    )


if __name__ == "__main__":
    main()
