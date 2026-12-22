#!/usr/bin/env python3
"""PyTorch 2.8 A100 baseline & JSON merger for lib/ml/cuda_fp8_quant_fused.aln."""
import argparse, datetime, json, time
import torch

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

def bench_fn(fn, warm=20, iters=150):
    for _ in range(warm):
        fn()
    torch.cuda.synchronize()
    t0 = time.perf_counter()
    for _ in range(iters):
        fn()
    torch.cuda.synchronize()
    eager_us = (time.perf_counter() - t0) * 1e6 / iters

    g = torch.cuda.CUDAGraph()
    with torch.cuda.graph(g):
        _out = fn()
    for _ in range(warm):
        g.replay()
    torch.cuda.synchronize()
    t0 = time.perf_counter()
    for _ in range(iters):
        g.replay()
    torch.cuda.synchronize()
    cg_us = (time.perf_counter() - t0) * 1e6 / iters
    return eager_us, cg_us

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--alien", required=True)
    ap.add_argument("--out", required=True)
    ap.add_argument("--git-commit", default="unknown")
    args = ap.parse_args()

    aln = json.load(open(args.alien))
    rows = []
    for r in aln["rows"]:
        fn = make_fn(r["kind"], r["src_dtype"], r["fp8_fmt"], r["m"], r["k"])
        e_us, cg_us = bench_fn(fn, warm=20, iters=150)
        row = dict(r)
        row["pt_eager_us"] = round(e_us, 3)
        row["pt_cudagraph_us"] = round(cg_us, 3)
        row["speedup_vs_pt_eager"] = round(e_us / r["alien_us"], 3)
        row["speedup_vs_pt_cudagraph"] = round(cg_us / r["alien_us"], 3)
        print(f"PT_FP8 {r['cell']} alien={r['alien_us']:.1f}us eager={e_us:.1f}us ({row['speedup_vs_pt_eager']}x) cg={cg_us:.1f}us ({row['speedup_vs_pt_cudagraph']}x)")
        rows.append(row)

    props = torch.cuda.get_device_properties(0)
    out = {
        "schema_version": 1,
        "suite": "a100_fp8_quant_fused_vs_pytorch",
        "provenance": {
            "date_utc": datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
            "git_commit": args.git_commit,
            "reproduce_alien": "ALIEN_ML_PLAN_CG_PATCH=1 build/alien -O2 --lib-dir lib --file bench/ml/ops/bench_a100_fp8_quant_fused.aln --out-elf /tmp/bench_fp8 && ALIEN_ML_PLAN_CG_PATCH=1 /tmp/bench_fp8 --call main -- --out /tmp/aln_fp8_quant.json",
            "reproduce_merge": "python3 bench/ml/ops/bench_a100_fp8_quant_fused_pt.py --alien /tmp/aln_fp8_quant.json --out bench/ml/results/results_a100_fp8_quant_fused.json"
        },
        "hardware": {
            "gpu": props.name,
            "vram_gib": int(props.total_memory // (1024 ** 3))
        },
        "software": {
            "pytorch_version": torch.__version__,
            "cuda_version": torch.version.cuda
        },
        "rows": rows
    }
    json.dump(out, open(args.out, "w"), indent=2)

if __name__ == "__main__":
    main()
