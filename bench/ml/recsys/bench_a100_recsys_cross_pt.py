#!/usr/bin/env python3
"""Apples-to-apples PyTorch 2.8 (eager + torch.compile reduce-overhead) companion
for bench/ml/recsys/bench_a100_recsys_cross.aln."""

import argparse
import json
import time
from datetime import datetime, timezone
import torch
import torch.nn.functional as F


def sync():
    torch.cuda.synchronize()


def time_fn(fn, warmup=250, iters=100):
    for _ in range(warmup):
        fn()
    sync()
    t0 = time.perf_counter()
    for _ in range(iters):
        fn()
    sync()
    return (time.perf_counter() - t0) * 1e6 / iters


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

    pt_eager = time_fn(eager_step)

    # Manual PyTorch CUDA Graph capture (works without python3-devel / Triton)
    s = torch.cuda.Stream()
    s.wait_stream(torch.cuda.current_stream())
    with torch.cuda.stream(s):
        for _ in range(5):
            _ = eager_step()
    torch.cuda.current_stream().wait_stream(s)
    g = torch.cuda.CUDAGraph()
    with torch.cuda.graph(g):
        _keep = eager_step()
    pt_cg = time_fn(g.replay, warmup=25, iters=100)
    return {"pt_eager_us": pt_eager, "pt_cudagraph_us": pt_cg}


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
    pt_eager = time_fn(eager_step)

    s = torch.cuda.Stream()
    s.wait_stream(torch.cuda.current_stream())
    with torch.cuda.stream(s):
        for _ in range(5):
            _ = eager_step()
    torch.cuda.current_stream().wait_stream(s)
    g = torch.cuda.CUDAGraph()
    with torch.cuda.graph(g):
        _keep = eager_step()
    pt_cg = time_fn(g.replay, warmup=25, iters=100)
    return {"pt_eager_us": pt_eager, "pt_cudagraph_us": pt_cg}


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--alien", required=True)
    ap.add_argument("--out", required=True)
    ap.add_argument("--git-commit", default="unknown")
    args = ap.parse_args()

    aln = json.load(open(args.alien))
    dt_map = {"f32": torch.float32, "bf16": torch.bfloat16, "f16": torch.float16}
    rows = []
    for row in aln["rows"]:
        r = dict(row)
        dt = dt_map[row["dtype"]]
        train = row["mode"] == "train"
        if row["kind"] == "dcn_lr":
            pt = bench_dcn(row["batch"], row["d_dim"], row["rank"], row["layers"], dt, row["gate"], train)
        else:
            pt = bench_bfm(row["batch"], row["d_dim"], row["rank"], dt, train)
        r.update(pt)
        r["speedup_vs_pt_eager"] = round(pt["pt_eager_us"] / row["alien_us"], 3)
        r["speedup_vs_pt_cudagraph"] = round(pt["pt_cudagraph_us"] / row["alien_us"], 3)
        rows.append(r)

    out_obj = {
        "schema_version": 1,
        "suite": "a100_recsys_cross_vs_pytorch",
        "provenance": {
            "date_utc": datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
            "git_commit": args.git_commit,
            "reproduce_alien": "ALIEN_ML_PLAN_CG_PATCH=1 build/alien -O2 --lib-dir lib --file bench/ml/recsys/bench_a100_recsys_cross.aln --out-elf /tmp/bench_rc && ALIEN_ML_PLAN_CG_PATCH=1 /tmp/bench_rc --call main -- --out /tmp/aln_rc_cross.json",
            "reproduce_merge": "python3 bench/ml/recsys/bench_a100_recsys_cross_pt.py --alien /tmp/aln_rc_cross.json --out bench/ml/results/results_a100_recsys_cross.json",
        },
        "hardware": {
            "gpu": torch.cuda.get_device_name(0),
            "vram_gib": round(torch.cuda.get_device_properties(0).total_memory / (1024 ** 3)),
        },
        "software": {
            "pytorch_version": torch.__version__.split("+")[0],
            "cuda_version": torch.version.cuda,
        },
        "rows": rows,
    }
    with open(args.out, "w") as f:
        json.dump(out_obj, f, indent=2)
        f.write("\n")
    print(json.dumps(out_obj, indent=2))


if __name__ == "__main__":
    main()
