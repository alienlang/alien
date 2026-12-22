#!/usr/bin/env python3
"""Reproducible PyTorch reference companion for bench/ml/recsys/bench_a100_tabular.aln.

Measures apples-to-apples PyTorch eager (and optional torch.compile) timings on
the exact same PLE, PLE+Atoms, Flash-NODE, and NODE shapes, merges them with
Alien's JSON output from bench_a100_tabular.aln, and writes
bench/ml/results/results_a100_tabular.json.
"""

import argparse
import json
import math
import time
from datetime import datetime, timezone
import torch


def sync():
    torch.cuda.synchronize()


def bench_ple(batch, d_in, k, dtype, with_atoms, iters=100):
    d_ple = d_in * k
    x = torch.full((batch, d_in), 0.25, device="cuda", dtype=dtype, requires_grad=True)
    col_idx = torch.arange(d_in, device="cuda").repeat_interleave(k)
    lo = torch.linspace(-2.0, 1.5, k, device="cuda", dtype=torch.float32).repeat(d_in).requires_grad_(True)
    iw = torch.full((d_ple,), k / 4.0, device="cuda", dtype=torch.float32, requires_grad=True)
    d_out = d_ple + (2 * d_in if with_atoms else 0)
    go = torch.full((batch, d_out), 0.1, device="cuda", dtype=dtype)

    def fwd():
        rep = x.index_select(1, col_idx).float()
        ple = ((rep - lo) * iw).clamp(0.0, 1.0) - 0.5
        if with_atoms:
            z0 = (x.float().abs() <= 1e-6).to(dtype)
            z1 = ((x.float() - 1.0).abs() <= 1e-6).to(dtype)
            return torch.cat([ple.to(dtype), z0, z1], dim=1)
        return ple.to(dtype)

    for _ in range(25):
        y = fwd()
        torch.autograd.grad(y, (x, lo, iw), go)
    sync()
    t0 = time.perf_counter()
    for _ in range(iters):
        with torch.no_grad():
            _ = fwd()
    sync()
    fwd_us = (time.perf_counter() - t0) * 1e6 / iters

    t1 = time.perf_counter()
    for _ in range(iters):
        y = fwd()
        torch.autograd.grad(y, (x, lo, iw), go)
    sync()
    tot_us = (time.perf_counter() - t1) * 1e6 / iters
    return {"pt_eager_fwd_us": fwd_us, "pt_eager_bwd_us": tot_us - fwd_us, "pt_eager_total_us": tot_us}


def bench_node(batch, d_in, trees, depth, out_dim, dtype, tf32, with_adamw, iters=100):
    torch.backends.cuda.matmul.allow_tf32 = bool(tf32)
    md = trees * depth
    leaves = 1 << depth
    inv_sqrt_m = 1.0 / math.sqrt(trees)
    x = torch.full((batch, d_in), 0.1, device="cuda", dtype=dtype)
    feat = torch.full((md, d_in), 0.02, device="cuda", dtype=dtype, requires_grad=True)
    thresh = torch.zeros((1, md), device="cuda", dtype=dtype, requires_grad=True)
    steep = torch.zeros((1, md), device="cuda", dtype=dtype, requires_grad=True)
    leaf = torch.full((trees * leaves, out_dim), 0.01, device="cuda", dtype=dtype, requires_grad=True)
    bias = torch.zeros((out_dim,), device="cuda", dtype=dtype, requires_grad=True)
    go = torch.full((batch, out_dim), 0.05, device="cuda", dtype=dtype)
    params = [feat, thresh, steep, leaf, bias]
    opt = torch.optim.AdamW(params, lr=1e-3, fused=True) if with_adamw else None

    def step():
        mx = feat.max(dim=1, keepdim=True).values
        a = torch.relu(feat - (mx - 1.5))
        a2 = a * a
        wf = a2 / (a2.sum(dim=1, keepdim=True) + 1e-7)
        sv = x @ wf.t()
        sc = 0.5 + 4.5 * torch.sigmoid(steep.float())
        pr = torch.sigmoid(((sv.float() - thresh.float()) * sc).clamp(-15.0, 15.0)).view(batch, trees, depth)
        probs = torch.ones((batch, trees, 1), device="cuda", dtype=torch.float32)
        for k in range(depth):
            pk = pr[:, :, k:k + 1]
            probs = torch.cat([probs * (1.0 - pk), probs * pk], dim=2)
        out = (probs.reshape(batch, trees * leaves).to(dtype) @ leaf) * inv_sqrt_m + bias
        if with_adamw:
            opt.zero_grad(set_to_none=True)
            out.backward(go)
            opt.step()
        else:
            torch.autograd.grad(out, params, go)

    for _ in range(15):
        step()
    sync()
    t0 = time.perf_counter()
    for _ in range(iters):
        step()
    sync()
    return {"pt_eager_step_us": (time.perf_counter() - t0) * 1e6 / iters}


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--alien", required=True, help="JSON emitted by bench_a100_tabular.aln")
    ap.add_argument("--out", required=True, help="Merged results JSON output path")
    ap.add_argument("--git-commit", default="unknown")
    args = ap.parse_args()

    aln = json.load(open(args.alien))
    dt_map = {"f32": torch.float32, "bf16": torch.bfloat16, "f16": torch.float16}
    merged = []
    for row in aln["rows"]:
        r = dict(row)
        dt = dt_map[row["dtype"]]
        if row["kind"] == "ple":
            atoms = row["d_out"] > row["d_in"] * 8
            pt = bench_ple(row["batch"], row["d_in"], 8, dt, atoms)
            r.update(pt)
            r["speedup_vs_pt_eager"] = round(pt["pt_eager_total_us"] / row["total_us"], 3)
        elif row["kind"] == "node":
            pt = bench_node(row["batch"], row["d_in"], row["trees"], row["depth"],
                            row["out_dim"], dt, row["tf32"], row["adamw"])
            r.update(pt)
            r["speedup_vs_pt_eager"] = round(pt["pt_eager_step_us"] / row["step_us"], 3)
        merged.append(r)

    out_obj = {
        "schema_version": 1,
        "suite": "a100_tabular_ple_node_vs_pytorch",
        "provenance": {
            "date_utc": datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
            "git_commit": args.git_commit,
            "reproduce_alien": "build/alien -O2 --lib-dir lib --file bench/ml/recsys/bench_a100_tabular.aln --out-elf /tmp/bench_a100_tab && /tmp/bench_a100_tab --call main -- --out /tmp/aln_tab.json",
            "reproduce_merge": "python3 bench/ml/recsys/bench_a100_tabular_pt.py --alien /tmp/aln_tab.json --out bench/ml/results/results_a100_tabular.json",
        },
        "hardware": {
            "gpu": torch.cuda.get_device_name(0),
            "vram_gib": round(torch.cuda.get_device_properties(0).total_memory / (1024 ** 3)),
        },
        "software": {
            "pytorch_version": torch.__version__,
            "cuda_version": torch.version.cuda,
        },
        "rows": merged,
    }
    with open(args.out, "w") as f:
        json.dump(out_obj, f, indent=2)
        f.write("\n")
    print(f"Wrote {args.out} ({len(merged)} cells)")


if __name__ == "__main__":
    main()
