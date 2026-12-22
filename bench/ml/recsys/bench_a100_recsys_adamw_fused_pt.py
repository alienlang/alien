#!/usr/bin/env python3
"""PyTorch 2.8 A100 baseline + JSON merger for ml.cuda_recsys_adamw_fused."""
import argparse, datetime, json, subprocess, time
import torch

def run_pt_cell(r, warm=10, iters=60):
    n = r["n"]
    gdt = torch.bfloat16 if r["gdt"] == "bf16" else torch.float32
    has_bf16 = r["has_bf16"]
    has_fp8 = r["has_fp8"]
    has_clip = r["has_clip"]
    p = torch.full((n,), 0.25, device="cuda", dtype=torch.float32, requires_grad=True)
    g = torch.full((n,), 0.01, device="cuda", dtype=gdt)
    g_f32 = torch.empty((n,), device="cuda", dtype=torch.float32)
    w_bf16 = torch.empty((n,), device="cuda", dtype=torch.bfloat16) if has_bf16 else None
    w_fp8 = torch.empty((n,), device="cuda", dtype=torch.uint8) if has_fp8 else None
    amax_buf = torch.empty((1,), device="cuda", dtype=torch.float32)
    opt = torch.optim.AdamW([p], lr=1e-3, betas=(0.9, 0.999), eps=1e-8, weight_decay=0.01, fused=True, capturable=True)
    # Initialize optimizer state once
    p.grad = g.float()
    opt.step()

    def step_fn():
        g_f32.copy_(g)
        p.grad = g_f32
        if has_clip:
            gn = torch.linalg.vector_norm(g_f32)
            scale = torch.clamp(1.0 / (gn + 1e-6), max=1.0)
            g_f32.mul_(scale)
        opt.step()
        if has_bf16:
            w_bf16.copy_(p)
        if has_fp8:
            am = p.abs().amax()
            inv_s = torch.clamp(448.0 / torch.clamp(am, min=1e-12), max=3.4e38)
            q = torch.clamp((p * inv_s).round(), -448.0, 448.0).to(torch.uint8)
            w_fp8.copy_(q)
            amax_buf[0] = am

    for _ in range(warm):
        step_fn()
    torch.cuda.synchronize()
    t0 = time.perf_counter()
    for _ in range(iters):
        step_fn()
    torch.cuda.synchronize()
    eager_us = (time.perf_counter() - t0) * 1e6 / iters

    cg = torch.cuda.CUDAGraph()
    with torch.cuda.graph(cg):
        step_fn()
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
        it = 30 if r["n"] >= 60_000_000 else 60
        eu, cu = run_pt_cell(r, warm=10, iters=it)
        rr = dict(r)
        rr["pt_eager_us"] = round(eu, 3)
        rr["pt_cudagraph_us"] = round(cu, 3)
        rr["speedup_vs_pt_eager"] = round(eu / r["alien_us"], 3)
        rr["speedup_vs_pt_cudagraph"] = round(cu / r["alien_us"], 3)
        out_rows.append(rr)
        print(f"MERGED {r['cell']:34s} alien={r['alien_us']:7.1f}us pt_e={eu:7.1f}us pt_cg={cu:7.1f}us vs_cg={cu/r['alien_us']:.2f}x")
    git_sha = subprocess.check_output(["git", "rev-parse", "--short=9", "HEAD"]).decode().strip()
    doc = {
        "schema_version": 1,
        "suite": "a100_recsys_adamw_fused_vs_pytorch",
        "provenance": {
            "date_utc": datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
            "git_commit": git_sha,
            "reproduce_alien": "ALIEN_ML_PLAN_CG_PATCH=1 build/alien -O2 --lib-dir lib --file bench/ml/recsys/bench_a100_recsys_adamw_fused.aln --out-elf /tmp/bench_adamw && ALIEN_ML_PLAN_CG_PATCH=1 /tmp/bench_adamw --call main -- --out /tmp/aln_recsys_adamw_fused.json",
            "reproduce_merge": "python3 bench/ml/recsys/bench_a100_recsys_adamw_fused_pt.py --alien /tmp/aln_recsys_adamw_fused.json --out bench/ml/results/results_a100_recsys_adamw_fused.json"
        },
        "hardware": {"gpu": torch.cuda.get_device_name(0), "vram_gib": int(torch.cuda.get_device_properties(0).total_memory // (1024**3))},
        "software": {"pytorch_version": torch.__version__, "cuda_version": torch.version.cuda},
        "rows": out_rows,
    }
    json.dump(doc, open(args.out, "w"), indent=2)
    print("WROTE", args.out)

if __name__ == "__main__":
    main()
