#!/usr/bin/env python3
"""PyTorch 2.8 A100 reference benchmark for ml.cuda_recsys_mmoe:
compares standard PyTorch F.softmax(gate_logits, dim=-1) + torch.bmm(w, experts)
(Eager and Manual CUDAGraph) against Alien's single-pass fused zero-atomic MMoE/PLE PTX."""
import argparse
import datetime
import json
import subprocess
import time
import torch
import torch.nn.functional as F


def bench_pt(row, warmup=25, iters=100):
    dt = torch.bfloat16 if row["dtype"] == "bf16" else torch.float32
    bb, tt, ee, hh = row["batch"], row["n_tasks"], row["n_experts"], row["hidden"]
    is_train = row["mode"] == "train"

    experts = torch.full((bb, ee, hh), 0.1, device="cuda", dtype=dt, requires_grad=is_train)
    gate = torch.full((bb, tt, ee), 0.2, device="cuda", dtype=dt, requires_grad=is_train)
    dout = torch.full((bb, tt, hh), 0.05, device="cuda", dtype=dt) if is_train else None

    def step():
        w = F.softmax(gate.float(), dim=-1).to(dt)
        out = torch.bmm(w, experts)
        if is_train:
            de, dg = torch.autograd.grad(out, (experts, gate), dout)
            return out, de, dg
        return out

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

    torch.backends.cuda.matmul.allow_tf32 = False
    torch.backends.cudnn.allow_tf32 = False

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
        print(f"{r['cell']:32s} | aln={au:7.1f} us | pt_eager={pe:7.1f} us ({pe/au:5.2f}x) | pt_cg={pc:7.1f} us ({pc/au:5.2f}x)")

    git_sha = subprocess.check_output(["git", "rev-parse", "--short", "HEAD"], text=True).strip()
    props = torch.cuda.get_device_properties(0)
    out = {
        "schema_version": 1,
        "suite": "a100_recsys_mmoe_vs_pytorch",
        "provenance": {
            "date_utc": datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
            "git_commit": git_sha,
            "reproduce_alien": "ALIEN_ML_PLAN_CG_PATCH=1 build/alien -O2 --lib-dir lib --file bench/ml/recsys/bench_a100_recsys_mmoe.aln --out-elf /tmp/bench_mmoe && ALIEN_ML_PLAN_CG_PATCH=1 /tmp/bench_mmoe --call main -- --out /tmp/aln_mmoe.json",
            "reproduce_merge": "python3 bench/ml/recsys/bench_a100_recsys_mmoe_pt.py --alien /tmp/aln_mmoe.json --out bench/ml/results/results_a100_recsys_mmoe.json",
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
