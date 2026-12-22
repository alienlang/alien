#!/usr/bin/env python3
"""PyTorch 2.8 A100 baseline & JSON merger for lib/ml/cuda_recsys_fused_ln.aln."""
import argparse, datetime, json, time
import torch
import torch.nn.functional as F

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
    args = ap.parse_args()
    aln = json.load(open(args.alien))
    rows = []
    for r in aln["rows"]:
        fn = make_fn(r["mode"], r["dtype"], r["norm"], r["act"], r["m"], r["d"])
        e_us, cg_us = bench_fn(fn, warm=20, iters=150)
        row = dict(r)
        row["pt_eager_us"] = round(e_us, 3)
        row["pt_cudagraph_us"] = round(cg_us, 3)
        row["speedup_vs_pt_eager"] = round(e_us / r["alien_us"], 3)
        row["speedup_vs_pt_cudagraph"] = round(cg_us / r["alien_us"], 3)
        print(f"PT_FLN {r['cell']} alien={r['alien_us']:.1f}us eager={e_us:.1f}us ({row['speedup_vs_pt_eager']}x) cg={cg_us:.1f}us ({row['speedup_vs_pt_cudagraph']}x)")
        rows.append(row)

    props = torch.cuda.get_device_properties(0)
    out = {
        "schema_version": 1,
        "suite": "a100_recsys_fused_ln_vs_pytorch",
        "provenance": {
            "date_utc": datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
            "reproduce_alien": "ALIEN_ML_PLAN_CG_PATCH=1 build/alien -O2 --lib-dir lib --file bench/ml/recsys/bench_a100_recsys_fused_ln.aln --out-elf /tmp/bench_fln && ALIEN_ML_PLAN_CG_PATCH=1 /tmp/bench_fln --call main -- --out /tmp/aln_fln.json",
            "reproduce_merge": "python3 bench/ml/recsys/bench_a100_recsys_fused_ln_pt.py --alien /tmp/aln_fln.json --out bench/ml/results/results_a100_recsys_fused_ln.json"
        },
        "hardware": {"gpu": props.name, "vram_gib": int(props.total_memory // (1024 ** 3))},
        "software": {"pytorch_version": torch.__version__, "cuda_version": torch.version.cuda},
        "rows": rows
    }
    json.dump(out, open(args.out, "w"), indent=2)

if __name__ == "__main__":
    main()
