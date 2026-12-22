#!/usr/bin/env python3
"""PyTorch 2.8 A100 reference benchmark for ml.cuda_listwise_attn + merge JSON."""
import argparse
import datetime
import json
import subprocess
import time
import torch
import torch.nn.functional as F


def bench_pt(row, warmup=20, iters=120):
    dt = torch.bfloat16 if row["dtype"] == "bf16" else torch.float32
    b, h, lq, lk, d = row["batch"], row["heads"], row["lq"], row["lk"], row["head_dim"]
    is_train = row["mode"] == "train"
    scale = d ** -0.5

    q = torch.full((b, h, lq, d), 0.1, device="cuda", dtype=dt, requires_grad=is_train)
    k = torch.full((b, h, lk, d), 0.1, device="cuda", dtype=dt, requires_grad=is_train)
    v = torch.full((b, h, lk, d), 0.1, device="cuda", dtype=dt, requires_grad=is_train)
    # Arbitrary [B, L_k] float validity mask -> [B, 1, 1, L_k] additive mask
    bi = torch.arange(b, device="cuda")[:, None]
    ki = torch.arange(lk, device="cuda")[None, :]
    valid_k = (lk // 4) + ((bi * 17) % ((lk * 3) // 4 + 1))
    m_raw = (ki < valid_k).to(torch.float32)
    do = torch.full((b, h, lq, d), 0.05, device="cuda", dtype=dt) if is_train else None

    def step():
        # Match arbitrary [B, L_k] float validity mask (zero-allocation broadcast in PyTorch)
        amask = torch.where(m_raw > 0.0, 0.0, float("-inf")).to(dt).view(b, 1, 1, lk)
        o = F.scaled_dot_product_attention(q, k, v, attn_mask=amask, scale=scale)
        if is_train:
            dq, dk, dv = torch.autograd.grad(o, (q, k, v), do, retain_graph=False)
            return o, dq, dk, dv
        return o

    # Eager timing
    for _ in range(warmup):
        _ = step()
    torch.cuda.synchronize()
    t0 = time.perf_counter()
    for _ in range(iters):
        _ = step()
    torch.cuda.synchronize()
    pt_eager_us = (time.perf_counter() - t0) * 1e6 / iters

    # Manual CUDAGraph timing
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
        print(f"{r['cell']:28s} | aln={au:7.1f} us | pt_eager={pe:7.1f} us ({pe/au:.2f}x) | pt_cg={pc:7.1f} us ({pc/au:.2f}x)")

    git_sha = subprocess.check_output(["git", "rev-parse", "--short", "HEAD"], text=True).strip()
    props = torch.cuda.get_device_properties(0)
    out = {
        "schema_version": 1,
        "suite": "a100_listwise_attn_vs_pytorch",
        "provenance": {
            "date_utc": datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
            "git_commit": git_sha,
            "reproduce_alien": "ALIEN_ML_PLAN_CG_PATCH=1 build/alien -O2 --lib-dir lib --file bench/ml/recsys/bench_a100_listwise_attn.aln --out-elf /tmp/bench_la && ALIEN_ML_PLAN_CG_PATCH=1 /tmp/bench_la --call main -- --out /tmp/aln_listwise_attn.json",
            "reproduce_merge": "python3 bench/ml/recsys/bench_a100_listwise_attn_pt.py --alien /tmp/aln_listwise_attn.json --out bench/ml/results/results_a100_listwise_attn.json",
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
