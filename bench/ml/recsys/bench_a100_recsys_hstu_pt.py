#!/usr/bin/env python3
"""PyTorch 2.8 A100 baseline & JSON merger for lib/ml/cuda_recsys_hstu.aln (HSTU)."""
import math
import sys
from pathlib import Path
import torch
import torch.nn.functional as F

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from _bench_common import run_a100_merge_cli, time_eager_and_cudagraph

DT = {"bf16": torch.bfloat16, "f16": torch.float16}

def make_fn(mode, dtype, b, h, l, d, causal, jagged, rab_mode):
    dt = DT[dtype]
    train = (mode == "train")
    q = torch.randn((b, h, l, d), device="cuda", dtype=dt, requires_grad=train)
    k = torch.randn((b, h, l, d), device="cuda", dtype=dt, requires_grad=train)
    v = torch.randn((b, h, l, d), device="cuda", dtype=dt, requires_grad=train)
    do = torch.randn((b, h, l, d), device="cuda", dtype=dt) if train else None
    scale = 1.0 / math.sqrt(d)
    alpha = 1.0 / float(l)

    # Precompute causal / jagged valid mask [B, 1, L, L]
    pos = torch.arange(l, device="cuda")
    if causal:
        cmask = (pos.unsqueeze(0) <= pos.unsqueeze(1)).unsqueeze(0).unsqueeze(0)  # [1, 1, L, L]
    else:
        cmask = torch.ones((1, 1, l, l), device="cuda", dtype=torch.bool)
    if jagged:
        sl = torch.tensor([min(l, l // 4 + ((i + 1) * 73) % (3 * l // 4 + 1)) for i in range(b)], device="cuda")
        rm = (pos.unsqueeze(0) < sl.unsqueeze(1))  # [B, L]
        vmask = (rm.unsqueeze(2) & rm.unsqueeze(1)).unsqueeze(1) & cmask  # [B, 1, L, L]
    else:
        vmask = cmask
    vmask_f = vmask.to(torch.float32)

    if rab_mode == "per-head":
        rab = torch.full((1, h, l, l), 0.02, device="cuda", dtype=torch.float32)
    elif rab_mode == "shared":
        rab = torch.full((1, 1, l, l), 0.02, device="cuda", dtype=torch.float32)
    else:
        rab = None

    def fwd():
        s = torch.matmul(q, k.transpose(-2, -1)).float() * scale
        if rab is not None:
            s = s + rab
        a = (F.silu(s) * alpha) * vmask_f
        return torch.matmul(a.to(dt), v)

    if not train:
        def fn():
            with torch.no_grad():
                return fwd()
        return fn

    def fn():
        q.grad = k.grad = v.grad = None
        o = fwd()
        o.backward(do)
        return o, q.grad, k.grad, v.grad
    return fn

def main():
    run_a100_merge_cli(
        "a100_recsys_hstu_vs_pytorch",
        "ALIEN_ML_PLAN_CG_PATCH=1 build/alien -O2 --lib-dir lib --file bench/ml/recsys/bench_a100_recsys_hstu.aln --out-elf /tmp/bench_hstu && ALIEN_ML_PLAN_CG_PATCH=1 /tmp/bench_hstu --call main -- --out /tmp/aln_hstu.json",
        "python3 bench/ml/recsys/bench_a100_recsys_hstu_pt.py --alien /tmp/aln_hstu.json --out bench/ml/results/results_a100_recsys_hstu.json",
        lambda r: time_eager_and_cudagraph(
            make_fn(r["mode"], r["dtype"], r["b"], r["h"], r["l"], r["d"], r["causal"], r["jagged"], r["rab_mode"]),
            warmup=10,
            iters=50,
        ),
        tag="PT_HSTU",
        with_git_sha=False,
    )

if __name__ == "__main__":
    main()
