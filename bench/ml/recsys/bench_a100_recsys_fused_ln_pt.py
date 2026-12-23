#!/usr/bin/env python3
"""PyTorch 2.8 A100 baseline & JSON merger for lib/ml/cuda_recsys_fused_ln.aln."""
import sys
from pathlib import Path
import torch
import torch.nn.functional as F

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from _bench_common import run_a100_merge_cli, time_eager_and_cudagraph

DT = {"bf16": torch.bfloat16, "f16": torch.float16, "f32": torch.float32}

def make_fn(mode, dtype, norm, act, m, d):
    dt = DT[dtype]
    train = (mode == "train")
    x = torch.randn((m, d), device="cuda", dtype=dt, requires_grad=train)
    resid = torch.randn((m, d), device="cuda", dtype=dt, requires_grad=train)
    bias = torch.randn((d,), device="cuda", dtype=dt, requires_grad=train)
    gamma = torch.ones((d,), device="cuda", dtype=dt, requires_grad=train)
    beta = torch.zeros((d,), device="cuda", dtype=dt, requires_grad=train) if norm == "ln" else None
    d_out = torch.randn((m, d), device="cuda", dtype=dt) if train else None
    d_h_skip = torch.randn((m, d), device="cuda", dtype=dt) if train else None
    params = [x, resid, bias, gamma] + ([beta] if beta is not None else [])

    def fwd():
        h = x + resid + bias
        if norm == "ln":
            y = F.layer_norm(h, (d,), gamma, beta, 1e-5)
        else:
            hf = h.float()
            rms = torch.rsqrt(hf.pow(2).mean(dim=-1, keepdim=True) + 1e-5)
            y = (hf * rms).to(dt) * gamma
        if act == "silu":
            y = F.silu(y)
        return y, h

    if not train:
        def fn():
            with torch.no_grad():
                return fwd()
        return fn

    def fn():
        for p in params:
            p.grad = None
        y, h = fwd()
        torch.autograd.backward((y, h), (d_out, d_h_skip))
        return y, h, x.grad, gamma.grad
    return fn

def main():
    run_a100_merge_cli(
        "a100_recsys_fused_ln_vs_pytorch",
        "ALIEN_ML_PLAN_CG_PATCH=1 build/alien -O2 --lib-dir lib --file bench/ml/recsys/bench_a100_recsys_fused_ln.aln --out-elf /tmp/bench_fln && ALIEN_ML_PLAN_CG_PATCH=1 /tmp/bench_fln --call main -- --out /tmp/aln_fln.json",
        "python3 bench/ml/recsys/bench_a100_recsys_fused_ln_pt.py --alien /tmp/aln_fln.json --out bench/ml/results/results_a100_recsys_fused_ln.json",
        lambda r: time_eager_and_cudagraph(
            make_fn(r["mode"], r["dtype"], r["norm"], r["act"], r["m"], r["d"]), warmup=20, iters=150
        ),
        tag="PT_FLN",
        with_git_sha=False,
    )

if __name__ == "__main__":
    main()
