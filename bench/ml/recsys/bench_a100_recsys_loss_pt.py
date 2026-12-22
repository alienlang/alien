#!/usr/bin/env python3
"""Apples-to-apples PyTorch 2.8 (eager + Manual CUDAGraph) companion
for bench/ml/recsys/bench_a100_recsys_loss.aln."""

import argparse
import json
import time
from datetime import datetime, timezone
import torch
import torch.nn.functional as F


def sync():
    torch.cuda.synchronize()


def time_fn(fn, warmup=25, iters=200):
    for _ in range(warmup):
        fn()
    sync()
    t0 = time.perf_counter()
    for _ in range(iters):
        fn()
    sync()
    return (time.perf_counter() - t0) * 1e6 / iters


def bench_loss(bb, tt, dtype, focal):
    z = torch.full((bb, tt), -1.2, device="cuda", dtype=dtype, requires_grad=True)
    y = torch.zeros((bb, tt), device="cuda", dtype=dtype)
    rw = torch.ones((bb, 1), device="cuda", dtype=torch.float32)
    tw = torch.ones((tt,), device="cuda", dtype=torch.float32)

    def step():
        zf = z.float()
        yf = y.float()
        bce = F.binary_cross_entropy_with_logits(zf, yf, reduction="none")
        p = torch.sigmoid(zf)
        if focal:
            q = (p - yf).abs()
            loss_elem = (q * q) * bce
        else:
            loss_elem = bce
        w_loss = (loss_elem * rw).sum(dim=0)
        w_pred = (p.detach() * rw).sum(dim=0)
        w_pos = (yf * rw).sum(dim=0)
        w_sum = rw.sum().clamp_min(1e-12)
        tot = (tw * (w_loss / w_sum)).sum()
        g = torch.autograd.grad(tot, (z,))[0]
        return g, w_loss, w_pred, w_pos, tot

    pt_eager = time_fn(step)
    s = torch.cuda.Stream()
    s.wait_stream(torch.cuda.current_stream())
    with torch.cuda.stream(s):
        for _ in range(5):
            _ = step()
    torch.cuda.current_stream().wait_stream(s)
    cg = torch.cuda.CUDAGraph()
    with torch.cuda.graph(cg):
        _keep = step()
    pt_cg = time_fn(cg.replay)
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
        pt = bench_loss(row["batch"], row["n_tasks"], dt_map[row["dtype"]], row["kind"] == "focal")
        r.update(pt)
        r["speedup_vs_pt_eager"] = round(pt["pt_eager_us"] / row["alien_us"], 3)
        r["speedup_vs_pt_cudagraph"] = round(pt["pt_cudagraph_us"] / row["alien_us"], 3)
        rows.append(r)

    out_obj = {
        "schema_version": 1,
        "suite": "a100_recsys_loss_vs_pytorch",
        "provenance": {
            "date_utc": datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
            "git_commit": args.git_commit,
            "reproduce_alien": "build/alien -O2 --lib-dir lib --file bench/ml/recsys/bench_a100_recsys_loss.aln --out-elf /tmp/bench_rl && /tmp/bench_rl --call main -- --out /tmp/aln_rl_loss.json",
            "reproduce_merge": "python3 bench/ml/recsys/bench_a100_recsys_loss_pt.py --alien /tmp/aln_rl_loss.json --out bench/ml/results/results_a100_recsys_loss.json",
        },
        "hardware": {
            "gpu": torch.cuda.get_device_name(0),
            "vram_gib": round(torch.cuda.get_device_properties(0).total_memory / (1024 ** 3)),
        },
        "software": {
            "pytorch_version": torch.__version__,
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
