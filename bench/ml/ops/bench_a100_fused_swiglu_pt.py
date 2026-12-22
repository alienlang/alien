#!/usr/bin/env python3
"""PyTorch 2.8 A100 baseline + JSON merger for ml.cuda_fused_swiglu."""
import argparse, datetime, json, subprocess, time
import torch
import torch.nn.functional as F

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

    for _ in range(warm):
        fn()
    torch.cuda.synchronize()
    t0 = time.perf_counter()
    for _ in range(iters):
        fn()
    torch.cuda.synchronize()
    eager_us = (time.perf_counter() - t0) * 1e6 / iters

    cg = torch.cuda.CUDAGraph()
    with torch.cuda.graph(cg):
        _out = fn()
    for _ in range(warm):
        cg.replay()
    torch.cuda.synchronize()
    t0 = time.perf_counter()
    for _ in range(iters):
        cg.replay()
    torch.cuda.synchronize()
    cg_us = (time.perf_counter() - t0) * 1e6 / iters
    return eager_us, cg_us

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--alien", required=True)
    ap.add_argument("--out", required=True)
    args = ap.parse_args()
    rows = json.load(open(args.alien))
    out_rows = []
    for r in rows:
        eu, cu = run_pt_cell(r)
        rr = dict(r)
        rr["pt_eager_us"] = round(eu, 3)
        rr["pt_cudagraph_us"] = round(cu, 3)
        rr["speedup_vs_pt_eager"] = round(eu / r["alien_us"], 3)
        rr["speedup_vs_pt_cudagraph"] = round(cu / r["alien_us"], 3)
        out_rows.append(rr)
        print(f"MERGED {r['cell']:36s} alien={r['alien_us']:7.1f}us pt_e={eu:7.1f}us pt_cg={cu:7.1f}us vs_cg={cu/r['alien_us']:.2f}x")
    git_sha = subprocess.check_output(["git", "rev-parse", "--short=9", "HEAD"]).decode().strip()
    doc = {
        "schema_version": 1,
        "suite": "a100_fused_swiglu_vs_pytorch",
        "provenance": {
            "date_utc": datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
            "git_commit": git_sha,
            "reproduce_alien": "ALIEN_ML_PLAN_CG_PATCH=1 build/alien -O2 --lib-dir lib --file bench/ml/ops/bench_a100_fused_swiglu.aln --out-elf /tmp/bench_swiglu && ALIEN_ML_PLAN_CG_PATCH=1 /tmp/bench_swiglu --call main -- --out /tmp/aln_fused_swiglu.json",
            "reproduce_merge": "python3 bench/ml/ops/bench_a100_fused_swiglu_pt.py --alien /tmp/aln_fused_swiglu.json --out bench/ml/results/results_a100_fused_swiglu.json"
        },
        "hardware": {"gpu": torch.cuda.get_device_name(0), "vram_gib": int(torch.cuda.get_device_properties(0).total_memory // (1024**3))},
        "software": {"pytorch_version": torch.__version__, "cuda_version": torch.version.cuda},
        "rows": out_rows,
    }
    json.dump(doc, open(args.out, "w"), indent=2)
    print("WROTE", args.out)

if __name__ == "__main__":
    main()
