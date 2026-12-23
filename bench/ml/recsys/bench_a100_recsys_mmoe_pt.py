#!/usr/bin/env python3
"""PyTorch 2.8 A100 reference benchmark for ml.cuda_recsys_mmoe:
compares standard PyTorch F.softmax(gate_logits, dim=-1) + torch.bmm(w, experts)
(Eager and Manual CUDAGraph) against Alien's single-pass fused zero-atomic MMoE/PLE PTX."""
import sys
from pathlib import Path
import torch
import torch.nn.functional as F

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from _bench_common import run_a100_merge_cli, time_eager_and_cudagraph


def bench_pt(row, warmup=25, iters=100):
    dt = torch.bfloat16 if row["dtype"] == "bf16" else torch.float32
    bb, tt, ee, hh = row["batch"], row["n_tasks"], row["n_experts"], row["hidden"]
    is_train = row["mode"] == "train"

    experts = torch.full((bb, ee, hh), 0.1, device="cuda", dtype=dt, requires_grad=is_train)
    gate = torch.full((bb, tt, ee), 0.2, device="cuda", dtype=dt, requires_grad=is_train)
    dout = torch.full((bb, tt, hh), 0.05, device="cuda", dtype=dt) if is_train else None

    def step():
        w = F.softmax(gate.float(), dim=-1).to(dt)
        out = torch.bmm(w, experts)
        if is_train:
            de, dg = torch.autograd.grad(out, (experts, gate), dout)
            return out, de, dg
        return out

    return time_eager_and_cudagraph(step, warmup=warmup, iters=iters, prewarm_stream=True)


def main():
    run_a100_merge_cli(
        "a100_recsys_mmoe_vs_pytorch",
        "ALIEN_ML_PLAN_CG_PATCH=1 build/alien -O2 --lib-dir lib --file bench/ml/recsys/bench_a100_recsys_mmoe.aln --out-elf /tmp/bench_mmoe && ALIEN_ML_PLAN_CG_PATCH=1 /tmp/bench_mmoe --call main -- --out /tmp/aln_mmoe.json",
        "python3 bench/ml/recsys/bench_a100_recsys_mmoe_pt.py --alien /tmp/aln_mmoe.json --out bench/ml/results/results_a100_recsys_mmoe.json",
        bench_pt,
        disable_tf32=True,
        git_sha_len=0,
        round_pt=None,
    )


if __name__ == "__main__":
    main()
