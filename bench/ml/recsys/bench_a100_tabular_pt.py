#!/usr/bin/env python3
"""Reproducible PyTorch reference companion & 3-round ABBA runner for bench_a100_tabular.aln.

Measures apples-to-apples PyTorch eager, Manual CUDAGraph (with capturable=True, fused=True
AdamW and warmed optimizer state, zero silent eager fallback), and torch.compile(fullgraph=True)
+ CUDAGraph (compiled forward/step inside CUDAGraph) on the exact same 7 PLE / Flash-NODE / NODE
shapes. Supports both standalone merge (--alien <json> --out <json>) and full 3-round interleaved
ABBA (--abba-elf <elf> --out <json>).
"""

import argparse
import json
import math
import os
import statistics
import subprocess
import sys
import tempfile
import time
from pathlib import Path
_ORIG_LD_LIBRARY_PATH = os.environ.get("LD_LIBRARY_PATH", "")
import torch

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from _bench_common import gpu_hw_info, short_git_sha, software_info, utc_now_iso, write_compact_json


def _sync():
    torch.cuda.synchronize()


def _time_eager_and_cg(fn, warmup, iters):
    for _ in range(warmup):
        fn()
    _sync()
    t0 = time.perf_counter()
    for _ in range(iters):
        fn()
    _sync()
    eager_us = (time.perf_counter() - t0) * 1e6 / iters

    s = torch.cuda.Stream()
    s.wait_stream(torch.cuda.current_stream())
    with torch.cuda.stream(s):
        for _ in range(3):
            fn()
    torch.cuda.current_stream().wait_stream(s)
    _sync()
    g = torch.cuda.CUDAGraph()
    with torch.cuda.graph(g):
        fn()
    _sync()
    for _ in range(warmup):
        g.replay()
    _sync()
    t0 = time.perf_counter()
    for _ in range(iters):
        g.replay()
    _sync()
    cg_us = (time.perf_counter() - t0) * 1e6 / iters
    del g
    _sync()
    return eager_us, cg_us


def _time_cg_only(fn, warmup, iters):
    s = torch.cuda.Stream()
    s.wait_stream(torch.cuda.current_stream())
    with torch.cuda.stream(s):
        for _ in range(3):
            fn()
    torch.cuda.current_stream().wait_stream(s)
    _sync()
    g = torch.cuda.CUDAGraph()
    with torch.cuda.graph(g):
        fn()
    _sync()
    for _ in range(warmup):
        g.replay()
    _sync()
    t0 = time.perf_counter()
    for _ in range(iters):
        g.replay()
    _sync()
    cg_us = (time.perf_counter() - t0) * 1e6 / iters
    del g
    _sync()
    return cg_us


def _make_ple_runners(batch, d_in, k, dtype, with_atoms, iters=100):
    d_ple = d_in * k
    x = torch.full((batch, d_in), 0.25, device="cuda", dtype=dtype, requires_grad=True)
    col_idx = torch.arange(d_in, device="cuda").repeat_interleave(k)
    lo = torch.linspace(-2.0, 1.5, k, device="cuda", dtype=torch.float32).repeat(d_in).requires_grad_(True)
    iw = torch.full((d_ple,), k / 4.0, device="cuda", dtype=torch.float32, requires_grad=True)
    d_out = d_ple + (2 * d_in if with_atoms else 0)
    go = torch.full((batch, d_out), 0.1, device="cuda", dtype=dtype)

    def fwd_core(x_, lo_, iw_):
        rep = x_.index_select(1, col_idx).float()
        ple = ((rep - lo_) * iw_).clamp(0.0, 1.0) - 0.5
        if with_atoms:
            z0 = (x_.float().abs() <= 1e-6).to(dtype)
            z1 = ((x_.float() - 1.0).abs() <= 1e-6).to(dtype)
            return torch.cat([ple.to(dtype), z0, z1], dim=1)
        return ple.to(dtype)

    fwd_c = torch.compile(fwd_core, mode="default", fullgraph=True)

    def step_eager():
        y = fwd_core(x, lo, iw)
        return torch.autograd.grad(y, (x, lo, iw), go)

    def step_compiled():
        y = fwd_c(x, lo, iw)
        return torch.autograd.grad(y, (x, lo, iw), go)

    for _ in range(3):
        step_compiled()
    _sync()

    def run_once():
        e_us, cg_us = _time_eager_and_cg(step_eager, 15, iters)
        ccg_us = _time_cg_only(step_compiled, 15, iters)
        return e_us, cg_us, ccg_us

    return run_once


def _make_node_runners(batch, d_in, trees, depth, out_dim, dtype, tf32, with_adamw, iters=100):
    torch.backends.cuda.matmul.allow_tf32 = bool(tf32)
    torch.backends.cudnn.allow_tf32 = bool(tf32)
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
    opt = torch.optim.AdamW(params, lr=1e-3, fused=True, capturable=True) if with_adamw else None

    def node_fwd(x_, feat_, thresh_, steep_, leaf_, bias_):
        mx = feat_.max(dim=1, keepdim=True).values
        a = torch.relu(feat_ - (mx - 1.5))
        a2 = a * a
        wf = a2 / (a2.sum(dim=1, keepdim=True) + 1e-7)
        sv = x_ @ wf.t()
        sc = 0.5 + 4.5 * torch.sigmoid(steep_.float())
        pr = torch.sigmoid(((sv.float() - thresh_.float()) * sc).clamp(-15.0, 15.0)).view(batch, trees, depth)
        probs = torch.ones((batch, trees, 1), device="cuda", dtype=torch.float32)
        for k in range(depth):
            pk = pr[:, :, k:k + 1]
            probs = torch.cat([probs * (1.0 - pk), probs * pk], dim=2)
        return (probs.reshape(batch, trees * leaves).to(dtype) @ leaf_) * inv_sqrt_m + bias_

    fwd_c = torch.compile(node_fwd, mode="default", fullgraph=True)

    def _run_step(f):
        out = f(x, feat, thresh, steep, leaf, bias)
        if with_adamw:
            opt.zero_grad(set_to_none=False)
            out.backward(go)
            opt.step()
            return out
        return torch.autograd.grad(out, params, go)

    def step_eager():
        return _run_step(node_fwd)

    def step_compiled():
        return _run_step(fwd_c)

    # Warm AdamW state + torch.compile outside capture so CUDAGraph captures cleanly with zero fallback.
    for _ in range(3):
        step_eager()
        step_compiled()
    _sync()

    def run_once():
        torch.backends.cuda.matmul.allow_tf32 = bool(tf32)
        torch.backends.cudnn.allow_tf32 = bool(tf32)
        e_us, cg_us = _time_eager_and_cg(step_eager, 10, iters)
        ccg_us = _time_cg_only(step_compiled, 10, iters)
        return e_us, cg_us, ccg_us

    return run_once


def _run_alien(elf_path):
    with tempfile.NamedTemporaryFile(suffix=".json", delete=False) as tf:
        out_p = tf.name
    try:
        env = dict(os.environ, ALIEN_ML_PLAN_CG_PATCH="1")
        if _ORIG_LD_LIBRARY_PATH:
            cur_ld = env.get("LD_LIBRARY_PATH", "")
            env["LD_LIBRARY_PATH"] = f"{_ORIG_LD_LIBRARY_PATH}:{cur_ld}" if cur_ld else _ORIG_LD_LIBRARY_PATH
        subprocess.run([elf_path, "--call", "main", "--", "--out", out_p], check=True, env=env)
        return json.load(open(out_p))["rows"]
    finally:
        if os.path.exists(out_p):
            os.remove(out_p)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--alien", default="", help="JSON emitted by bench_a100_tabular.aln (standalone mode)")
    ap.add_argument("--abba-elf", default="", help="Compiled bench_a100_tabular.aln ELF for 3-round ABBA")
    ap.add_argument("--rounds", type=int, default=3)
    ap.add_argument("--out", required=True, help="Merged results JSON output path")
    ap.add_argument("--git-commit", default="")
    args = ap.parse_args()

    dt_map = {"f32": torch.float32, "bf16": torch.bfloat16, "f16": torch.float16}
    if args.abba_elf:
        base_rows = _run_alien(args.abba_elf)
        runners = {}
        for row in base_rows:
            dt = dt_map[row["dtype"]]
            if row["kind"] == "ple":
                runners[row["cell"]] = _make_ple_runners(row["batch"], row["d_in"], 8, dt, row["d_out"] > row["d_in"] * 8)
            else:
                runners[row["cell"]] = _make_node_runners(row["batch"], row["d_in"], row["trees"], row["depth"], row["out_dim"], dt, row["tf32"], row["adamw"])
        aln_s = {r["cell"]: [] for r in base_rows}
        eag_s = {r["cell"]: [] for r in base_rows}
        cg_s = {r["cell"]: [] for r in base_rows}
        ccg_s = {r["cell"]: [] for r in base_rows}
        for rd in range(args.rounds):
            if rd % 2 == 0:
                for r in _run_alien(args.abba_elf):
                    aln_s[r["cell"]].append(r["total_us"] if r["kind"] == "ple" else r["step_us"])
                for r in base_rows:
                    e, c, cc = runners[r["cell"]]()
                    eag_s[r["cell"]].append(e); cg_s[r["cell"]].append(c); ccg_s[r["cell"]].append(cc)
            else:
                for r in base_rows:
                    e, c, cc = runners[r["cell"]]()
                    eag_s[r["cell"]].append(e); cg_s[r["cell"]].append(c); ccg_s[r["cell"]].append(cc)
                for r in _run_alien(args.abba_elf):
                    aln_s[r["cell"]].append(r["total_us"] if r["kind"] == "ple" else r["step_us"])
        merged = []
        for row in base_rows:
            nm = row["cell"]
            a_v = statistics.median(aln_s[nm])
            e_v = statistics.median(eag_s[nm])
            c_v = statistics.median(cg_s[nm])
            cc_v = statistics.median(ccg_s[nm])
            best_v = min(e_v, c_v, cc_v)
            r = dict(row)
            r["alien_us"] = round(a_v, 3)
            r["pt_eager_us"] = round(e_v, 3)
            r["pt_cudagraph_us"] = round(c_v, 3)
            r["pt_compile_cg_us"] = round(cc_v, 3)
            r["speedup_vs_pt_eager"] = round(e_v / a_v, 3)
            r["speedup_vs_pt_cudagraph"] = round(c_v / a_v, 3)
            r["speedup_vs_best_pt"] = round(best_v / a_v, 3)
            merged.append(r)
    else:
        if not args.alien:
            ap.error("Provide --alien <json> or --abba-elf <elf>")
        aln = json.load(open(args.alien))
        merged = []
        for row in aln["rows"]:
            r = dict(row)
            dt = dt_map[row["dtype"]]
            if row["kind"] == "ple":
                run_once = _make_ple_runners(row["batch"], row["d_in"], 8, dt, row["d_out"] > row["d_in"] * 8)
                e_v, c_v, cc_v = run_once()
                a_v = row["total_us"]
            else:
                run_once = _make_node_runners(row["batch"], row["d_in"], row["trees"], row["depth"], row["out_dim"], dt, row["tf32"], row["adamw"])
                e_v, c_v, cc_v = run_once()
                a_v = row["step_us"]
            r["pt_eager_us"] = round(e_v, 3)
            r["pt_cudagraph_us"] = round(c_v, 3)
            r["pt_compile_cg_us"] = round(cc_v, 3)
            r["speedup_vs_pt_eager"] = round(e_v / a_v, 3)
            r["speedup_vs_pt_cudagraph"] = round(c_v / a_v, 3)
            r["speedup_vs_best_pt"] = round(min(e_v, c_v, cc_v) / a_v, 3)
            merged.append(r)

    doc = {
        "schema_version": 1,
        "suite": "tabular_vs_pytorch",
        "provenance": {
            "date_utc": utc_now_iso(),
            "git_commit": args.git_commit or short_git_sha(9),
            "protocol": f"{args.rounds}-round interleaved ABBA" if args.abba_elf else "standalone merge",
            "pt_compile_cg_note": "torch.compile(fullgraph=True) forward + autograd/capturable fused AdamW inside CUDAGraph",
        },
        "hardware": gpu_hw_info(),
        "software": software_info(),
        "rows": merged,
    }
    write_compact_json(args.out, doc)
    print(f"WROTE {args.out} ({len(merged)} rows)")


if __name__ == "__main__":
    main()
