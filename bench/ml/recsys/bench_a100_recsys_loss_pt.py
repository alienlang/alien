#!/usr/bin/env python3
"""Apples-to-apples PyTorch 2.8 (eager + Manual CUDAGraph) companion
for bench/ml/recsys/bench_a100_recsys_loss.aln."""

import sys
from pathlib import Path
import torch
import torch.nn.functional as F

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from _bench_common import run_a100_merge_cli, time_eager_and_cudagraph


def bench_loss(bb, tt, dtype, focal):
    z = torch.full((bb, tt), -1.2, device="cuda", dtype=dtype, requires_grad=True)
    y = torch.zeros((bb, tt), device="cuda", dtype=dtype)
    rw = torch.ones((bb, 1), device="cuda", dtype=torch.float32)
    tw = torch.ones((tt,), device="cuda", dtype=torch.float32)

    def step():
        zf = z.float()
        yf = y.float()
        bce = F.binary_cross_entropy_with_logits(zf, yf, reduction="none")
        p = torch.sigmoid(zf)
        if focal:
            q = (p - yf).abs()
            loss_elem = (q * q) * bce
        else:
            loss_elem = bce
        w_loss = (loss_elem * rw).sum(dim=0)
        w_pred = (p.detach() * rw).sum(dim=0)
        w_pos = (yf * rw).sum(dim=0)
        w_sum = rw.sum().clamp_min(1e-12)
        tot = (tw * (w_loss / w_sum)).sum()
        g = torch.autograd.grad(tot, (z,))[0]
        return g, w_loss, w_pred, w_pos, tot

    return time_eager_and_cudagraph(step, warmup=25, iters=200, prewarm_stream=True)


def main():
    dt_map = {"f32": torch.float32, "bf16": torch.bfloat16, "f16": torch.float16}
    run_a100_merge_cli(
        "a100_recsys_loss_vs_pytorch",
        "build/alien -O2 --lib-dir lib --file bench/ml/recsys/bench_a100_recsys_loss.aln --out-elf /tmp/bench_rl && /tmp/bench_rl --call main -- --out /tmp/aln_rl_loss.json",
        "python3 bench/ml/recsys/bench_a100_recsys_loss_pt.py --alien /tmp/aln_rl_loss.json --out bench/ml/results/results_a100_recsys_loss.json",
        lambda r: bench_loss(r["batch"], r["n_tasks"], dt_map[r["dtype"]], r["kind"] == "focal"),
        with_git_flag=True,
        round_pt=None,
        round_vram=True,
        print_doc=True,
    )


if __name__ == "__main__":
    main()
