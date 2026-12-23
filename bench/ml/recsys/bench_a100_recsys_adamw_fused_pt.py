#!/usr/bin/env python3
"""PyTorch 2.8 A100 baseline + JSON merger for ml.cuda_recsys_adamw_fused."""
import sys
from pathlib import Path
import torch

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from _bench_common import run_a100_merge_cli, time_eager_and_cudagraph

def run_pt_cell(r, warm=10, iters=60):
    n = r["n"]
    gdt = torch.bfloat16 if r["gdt"] == "bf16" else torch.float32
    has_bf16 = r["has_bf16"]
    has_fp8 = r["has_fp8"]
    has_clip = r["has_clip"]
    p = torch.full((n,), 0.25, device="cuda", dtype=torch.float32, requires_grad=True)
    g = torch.full((n,), 0.01, device="cuda", dtype=gdt)
    g_f32 = torch.empty((n,), device="cuda", dtype=torch.float32)
    w_bf16 = torch.empty((n,), device="cuda", dtype=torch.bfloat16) if has_bf16 else None
    w_fp8 = torch.empty((n,), device="cuda", dtype=torch.uint8) if has_fp8 else None
    amax_buf = torch.empty((1,), device="cuda", dtype=torch.float32)
    opt = torch.optim.AdamW([p], lr=1e-3, betas=(0.9, 0.999), eps=1e-8, weight_decay=0.01, fused=True, capturable=True)
    # Initialize optimizer state once
    p.grad = g.float()
    opt.step()

    def step_fn():
        g_f32.copy_(g)
        p.grad = g_f32
        if has_clip:
            gn = torch.linalg.vector_norm(g_f32)
            scale = torch.clamp(1.0 / (gn + 1e-6), max=1.0)
            g_f32.mul_(scale)
        opt.step()
        if has_bf16:
            w_bf16.copy_(p)
        if has_fp8:
            am = p.abs().amax()
            inv_s = torch.clamp(448.0 / torch.clamp(am, min=1e-12), max=3.4e38)
            q = torch.clamp((p * inv_s).round(), -448.0, 448.0).to(torch.uint8)
            w_fp8.copy_(q)
            amax_buf[0] = am

    return time_eager_and_cudagraph(step_fn, warmup=warm, iters=iters)


def main():
    run_a100_merge_cli(
        "a100_recsys_adamw_fused_vs_pytorch",
        "ALIEN_ML_PLAN_CG_PATCH=1 build/alien -O2 --lib-dir lib --file bench/ml/recsys/bench_a100_recsys_adamw_fused.aln --out-elf /tmp/bench_adamw && ALIEN_ML_PLAN_CG_PATCH=1 /tmp/bench_adamw --call main -- --out /tmp/aln_recsys_adamw_fused.json",
        "python3 bench/ml/recsys/bench_a100_recsys_adamw_fused_pt.py --alien /tmp/aln_recsys_adamw_fused.json --out bench/ml/results/results_a100_recsys_adamw_fused.json",
        lambda r: run_pt_cell(r, warm=10, iters=30 if r["n"] >= 60_000_000 else 60),
    )

if __name__ == "__main__":
    main()
