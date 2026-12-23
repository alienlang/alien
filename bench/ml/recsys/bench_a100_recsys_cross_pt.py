#!/usr/bin/env python3
"""Apples-to-apples PyTorch 2.8 (eager + torch.compile reduce-overhead) companion
for bench/ml/recsys/bench_a100_recsys_cross.aln."""

import sys
from pathlib import Path
import torch
import torch.nn.functional as F

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from _bench_common import run_a100_merge_cli, time_eager_and_cudagraph


def bench_dcn(bb, dd, rr, ll, dtype, gate, train):
    torch.backends.cuda.matmul.allow_tf32 = True
    x0 = torch.full((bb, dd), 0.1, device="cuda", dtype=dtype, requires_grad=train)
    us = [torch.full((dd, rr), 0.02, device="cuda", dtype=dtype, requires_grad=train) for _ in range(ll)]
    vs = [torch.full((rr, dd), 0.02, device="cuda", dtype=dtype, requires_grad=train) for _ in range(ll)]
    bs = [torch.zeros((dd,), device="cuda", dtype=dtype, requires_grad=train) for _ in range(ll)]
    gs = [torch.full((bb, dd), 0.3, device="cuda", dtype=dtype, requires_grad=train) for _ in range(ll)] if gate != "none" else None
    dy = torch.full((bb, dd), 0.05, device="cuda", dtype=dtype)
    params = [x0] + us + vs + bs + (gs if gs is not None else [])

    def fwd_core(x0_, *rest):
        x = x0_
        for l in range(ll):
            u = rest[l]
            v = rest[ll + l]
            b = rest[2 * ll + l]
            z = (x @ u) @ v + b
            prod = x0_ * z
            if gate == "sigmoid":
                x = x + torch.sigmoid(rest[3 * ll + l]) * prod
            elif gate == "silu":
                x = x + F.silu(rest[3 * ll + l]) * prod
            else:
                x = x + prod
        return x

    def eager_step():
        if train:
            y = fwd_core(*params)
            return torch.autograd.grad(y, params, dy)
        with torch.no_grad():
            return fwd_core(*params)

    return time_eager_and_cudagraph(eager_step, warmup=250, iters=100, prewarm_stream=True, cg_warmup=25)


def bench_bfm(bb, dd, rr, dtype, train):
    torch.backends.cuda.matmul.allow_tf32 = True
    x = torch.full((bb, dd), 0.1, device="cuda", dtype=dtype, requires_grad=train)
    v = torch.full((dd, rr), 0.02, device="cuda", dtype=dtype, requires_grad=train)
    dy = torch.full((bb, rr), 0.05, device="cuda", dtype=dtype)

    def fwd_core(x_, v_):
        xv = x_ @ v_
        x2v2 = (x_ * x_) @ (v_ * v_)
        return 0.5 * (xv * xv - x2v2)

    def eager_step():
        if train:
            y = fwd_core(x, v)
            return torch.autograd.grad(y, (x, v), dy)
        with torch.no_grad():
            return fwd_core(x, v)
    return time_eager_and_cudagraph(eager_step, warmup=250, iters=100, prewarm_stream=True, cg_warmup=25)


def main():
    dt_map = {"f32": torch.float32, "bf16": torch.bfloat16, "f16": torch.float16}

    def bench_row(row):
        dt = dt_map[row["dtype"]]
        train = row["mode"] == "train"
        if row["kind"] == "dcn_lr":
            return bench_dcn(row["batch"], row["d_dim"], row["rank"], row["layers"], dt, row["gate"], train)
        return bench_bfm(row["batch"], row["d_dim"], row["rank"], dt, train)

    run_a100_merge_cli(
        "a100_recsys_cross_vs_pytorch",
        "ALIEN_ML_PLAN_CG_PATCH=1 build/alien -O2 --lib-dir lib --file bench/ml/recsys/bench_a100_recsys_cross.aln --out-elf /tmp/bench_rc && ALIEN_ML_PLAN_CG_PATCH=1 /tmp/bench_rc --call main -- --out /tmp/aln_rc_cross.json",
        "python3 bench/ml/recsys/bench_a100_recsys_cross_pt.py --alien /tmp/aln_rc_cross.json --out bench/ml/results/results_a100_recsys_cross.json",
        bench_row,
        with_git_flag=True,
        round_pt=None,
        round_vram=True,
        strip_plus=True,
        print_doc=True,
    )


if __name__ == "__main__":
    main()
