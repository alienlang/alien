#!/usr/bin/env python3
"""PyTorch 2.8 A100 baseline + JSON merger for ml.cuda_fused_swiglu."""
import sys
from pathlib import Path
import torch
import torch.nn.functional as F

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from _bench_common import run_a100_merge_cli, time_eager_and_cudagraph

def run_pt_cell(r, warm=15, iters=120):
    m, h = r["m"], r["h"]
    dt = torch.bfloat16 if r["dtype"] == "bf16" else torch.float32
    is_tr = (r["mode"] == "train")
    hb = r["has_bias"]
    act = r["act"]
    gu = torch.full((m, 2 * h), 0.25, device="cuda", dtype=dt, requires_grad=is_tr)
    bias = torch.full((2 * h,), 0.05, device="cuda", dtype=dt, requires_grad=is_tr) if hb else None
    dy = torch.full((m, h), 0.1, device="cuda", dtype=dt) if is_tr else None

    def fn():
        x = gu + bias if hb else gu
        g, u = x.chunk(2, dim=-1)
        if act == "swiglu":
            y = F.silu(g) * u
        elif act == "geglu":
            y = F.gelu(g, approximate="tanh") * u
        else:
            y = F.relu(g) * u
        if is_tr:
            if hb:
                return torch.autograd.grad(y, (gu, bias), dy)
            return torch.autograd.grad(y, (gu,), dy)
        return y

    return time_eager_and_cudagraph(fn, warmup=warm, iters=iters)


def main():
    run_a100_merge_cli(
        "a100_fused_swiglu_vs_pytorch",
        "ALIEN_ML_PLAN_CG_PATCH=1 build/alien -O2 --lib-dir lib --file bench/ml/ops/bench_a100_fused_swiglu.aln --out-elf /tmp/bench_swiglu && ALIEN_ML_PLAN_CG_PATCH=1 /tmp/bench_swiglu --call main -- --out /tmp/aln_fused_swiglu.json",
        "python3 bench/ml/ops/bench_a100_fused_swiglu_pt.py --alien /tmp/aln_fused_swiglu.json --out bench/ml/results/results_a100_fused_swiglu.json",
        run_pt_cell,
    )

if __name__ == "__main__":
    main()
