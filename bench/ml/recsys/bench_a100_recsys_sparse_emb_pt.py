#!/usr/bin/env python3
"""PyTorch 2.8 A100 reference benchmark for ml.cuda_recsys_sparse_emb:
compares standard PyTorch nn.ModuleList([nn.EmbeddingBag(...) for _ in range(T)]) + stack
(both Eager and Manual CUDAGraph) against Alien's single-launch packed multi-table PTX."""
import argparse
import datetime
import json
import subprocess
import time
import torch
import torch.nn as nn


def bench_pt(row, warmup=20, iters=100):
    dt = torch.bfloat16 if row["dtype"] == "bf16" else torch.float32
    b = row["batch"]
    ntab = row["n_tables"]
    rpt = row["rows_per_table"]
    k = row["pool_k"]
    d = row["dim"]
    mode = row["reduce"]
    is_train = row["mode"] == "train"

    bags = nn.ModuleList([
        nn.EmbeddingBag(rpt, d, mode=mode, sparse=False, device="cuda", dtype=dt)
        for _ in range(ntab)
    ])
    for emb in bags:
        emb.weight.requires_grad_(is_train)

    idxs_per_t = [torch.randint(0, rpt, (b * k,), device="cuda", dtype=torch.int64) for _ in range(ntab)]
    offs = torch.arange(0, b * k, k, device="cuda", dtype=torch.int64)
    dout = torch.full((b, ntab, d), 0.05, device="cuda", dtype=dt) if is_train else None
    ws = tuple(e.weight for e in bags)

    def step():
        outs = [bags[t](idxs_per_t[t], offs) for t in range(ntab)]
        y = torch.stack(outs, dim=1)
        if is_train:
            grads = torch.autograd.grad(y, ws, dout)
            return (y,) + grads
        return y

    for _ in range(warmup):
        _ = step()
    torch.cuda.synchronize()
    t0 = time.perf_counter()
    for _ in range(iters):
        _ = step()
    torch.cuda.synchronize()
    pt_eager_us = (time.perf_counter() - t0) * 1e6 / iters

    s = torch.cuda.Stream()
    s.wait_stream(torch.cuda.current_stream())
    with torch.cuda.stream(s):
        for _ in range(5):
            _ = step()
    torch.cuda.current_stream().wait_stream(s)
    g = torch.cuda.CUDAGraph()
    with torch.cuda.graph(g):
        _out = step()
    for _ in range(warmup):
        g.replay()
    torch.cuda.synchronize()
    t0 = time.perf_counter()
    for _ in range(iters):
        g.replay()
    torch.cuda.synchronize()
    pt_cg_us = (time.perf_counter() - t0) * 1e6 / iters
    return pt_eager_us, pt_cg_us


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--alien", required=True)
    ap.add_argument("--out", required=True)
    args = ap.parse_args()

    aln = json.load(open(args.alien))
    rows = []
    for r in aln["rows"]:
        pe, pc = bench_pt(r)
        au = r["alien_us"]
        r2 = dict(r)
        r2["pt_eager_us"] = pe
        r2["pt_cudagraph_us"] = pc
        r2["speedup_vs_pt_eager"] = round(pe / au, 3)
        r2["speedup_vs_pt_cudagraph"] = round(pc / au, 3)
        rows.append(r2)
        print(f"{r['cell']:30s} | aln={au:7.1f} us | pt_eager={pe:7.1f} us ({pe/au:5.2f}x) | pt_cg={pc:7.1f} us ({pc/au:5.2f}x)")

    git_sha = subprocess.check_output(["git", "rev-parse", "--short", "HEAD"], text=True).strip()
    props = torch.cuda.get_device_properties(0)
    out = {
        "schema_version": 1,
        "suite": "a100_recsys_sparse_emb_vs_pytorch",
        "provenance": {
            "date_utc": datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
            "git_commit": git_sha,
            "reproduce_alien": "ALIEN_ML_PLAN_CG_PATCH=1 build/alien -O2 --lib-dir lib --file bench/ml/recsys/bench_a100_recsys_sparse_emb.aln --out-elf /tmp/bench_rse && ALIEN_ML_PLAN_CG_PATCH=1 /tmp/bench_rse --call main -- --out /tmp/aln_rse.json",
            "reproduce_merge": "python3 bench/ml/recsys/bench_a100_recsys_sparse_emb_pt.py --alien /tmp/aln_rse.json --out bench/ml/results/results_a100_recsys_sparse_emb.json",
        },
        "hardware": {"gpu": props.name, "vram_gib": int(props.total_memory // (1024**3))},
        "software": {"pytorch_version": torch.__version__, "cuda_version": torch.version.cuda},
        "rows": rows,
    }
    with open(args.out, "w") as f:
        json.dump(out, f, indent=2)
        f.write("\n")


if __name__ == "__main__":
    main()
