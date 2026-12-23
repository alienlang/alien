#!/usr/bin/env python3
"""PyTorch 2.8 A100 baseline & JSON merger for lib/ml/cuda_fp8_quant_fused.aln."""
import sys
from pathlib import Path
import torch

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from _bench_common import run_a100_merge_cli, time_eager_and_cudagraph

FP8_MAX = {"e4m3": 448.0, "e5m2": 57344.0}
FP8_DT = {"e4m3": torch.float8_e4m3fn, "e5m2": torch.float8_e5m2}
SRC_DT = {"bf16": torch.bfloat16, "f16": torch.float16, "f32": torch.float32}

def make_fn(kind, src_dt, fp8_fmt, m, k):
    x = torch.randn((m, k), device="cuda", dtype=SRC_DT[src_dt])
    fmax = FP8_MAX[fp8_fmt]
    fdt = FP8_DT[fp8_fmt]
    eps = 1e-12
    if kind == "tensor":
        def fn():
            amax = x.abs().max().float().clamp(min=eps)
            scale = fmax / amax
            inv_scale = amax / fmax
            q = (x.float() * scale).clamp(-fmax, fmax).to(fdt)
            return q, amax, scale, inv_scale
    elif kind == "rowwise":
        def fn():
            amax = x.abs().amax(dim=1, keepdim=True).float().clamp(min=eps)
            scale = fmax / amax
            inv_scale = amax.squeeze(1) / fmax
            q = (x.float() * scale).clamp(-fmax, fmax).to(fdt)
            return q, inv_scale
    elif kind == "transpose":
        def fn():
            amax = x.abs().max().float().clamp(min=eps)
            scale = fmax / amax
            inv_scale = amax / fmax
            qt = (x.float() * scale).clamp(-fmax, fmax).to(fdt).t().contiguous()
            return qt, amax, scale, inv_scale
    elif kind == "dual":
        def fn():
            amax = x.abs().max().float().clamp(min=eps)
            scale = fmax / amax
            inv_scale = amax / fmax
            q = (x.float() * scale).clamp(-fmax, fmax).to(fdt)
            qt = q.t().contiguous()
            return q, qt, amax, scale, inv_scale
    else:  # dequant
        q = (x.float().clamp(-fmax, fmax)).to(fdt)
        inv_scale = torch.tensor([0.015625], device="cuda", dtype=torch.float32)
        def fn():
            return (q.float() * inv_scale).to(SRC_DT[src_dt])
    return fn

def main():
    run_a100_merge_cli(
        "a100_fp8_quant_fused_vs_pytorch",
        "ALIEN_ML_PLAN_CG_PATCH=1 build/alien -O2 --lib-dir lib --file bench/ml/ops/bench_a100_fp8_quant_fused.aln --out-elf /tmp/bench_fp8 && ALIEN_ML_PLAN_CG_PATCH=1 /tmp/bench_fp8 --call main -- --out /tmp/aln_fp8_quant.json",
        "python3 bench/ml/ops/bench_a100_fp8_quant_fused_pt.py --alien /tmp/aln_fp8_quant.json --out bench/ml/results/results_a100_fp8_quant_fused.json",
        lambda r: time_eager_and_cudagraph(
            make_fn(r["kind"], r["src_dtype"], r["fp8_fmt"], r["m"], r["k"]), warmup=20, iters=150
        ),
        tag="PT_FP8",
        with_git_flag=True,
    )

if __name__ == "__main__":
    main()
