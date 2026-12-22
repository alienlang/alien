#!/usr/bin/env python3
"""PyTorch 2.8 A100 baseline + JSON merger for ml.cuda_fused_qkv_rope."""
import argparse, datetime, json, subprocess, time
import torch

def apply_rope_hs(x, cos, sin):
    d2 = x.shape[-1] // 2
    x0, x1 = x[..., :d2], x[..., d2:]
    c = cos.unsqueeze(1)
    s = sin.unsqueeze(1)
    return torch.cat([x0 * c - x1 * s, x0 * s + x1 * c], dim=-1)

def rmsnorm(x, w, eps=1e-6):
    xf = x.float()
    r = torch.rsqrt((xf * xf).mean(dim=-1, keepdim=True) + eps)
    return (xf * r).to(x.dtype) * w

def run_pt_cell(r, warm=15, iters=80):
    ntok, hq, hkv, hd = r["n_tok"], r["hq"], r["hkv"], r["head_dim"]
    dt = torch.bfloat16 if r["dtype"] == "bf16" else torch.float32
    is_tr = (r["mode"] == "train")
    qkn = r["has_qk_norm"]
    htot = hq + 2 * hkv
    qkv = torch.full((ntok, htot, hd), 0.25, device="cuda", dtype=dt, requires_grad=is_tr)
    cos = torch.full((ntok, hd // 2), 0.8, device="cuda", dtype=torch.float32)
    sin = torch.full((ntok, hd // 2), 0.6, device="cuda", dtype=torch.float32)
    wq = torch.ones((hd,), device="cuda", dtype=dt, requires_grad=is_tr) if qkn else None
    wk = torch.ones((hd,), device="cuda", dtype=dt, requires_grad=is_tr) if qkn else None
    dq = torch.full((hq, ntok, hd), 0.1, device="cuda", dtype=dt) if is_tr else None
    dk = torch.full((hkv, ntok, hd), 0.1, device="cuda", dtype=dt) if is_tr else None
    dv = torch.full((hkv, ntok, hd), 0.1, device="cuda", dtype=dt) if is_tr else None

    def fn():
        q, k, v = torch.split(qkv, [hq, hkv, hkv], dim=1)
        if qkn:
            q = rmsnorm(q, wq)
            k = rmsnorm(k, wk)
        q = apply_rope_hs(q.float(), cos, sin).to(dt)
        k = apply_rope_hs(k.float(), cos, sin).to(dt)
        qo = q.transpose(0, 1).contiguous()
        ko = k.transpose(0, 1).contiguous()
        vo = v.transpose(0, 1).contiguous()
        if is_tr:
            ins = (qkv, wq, wk) if qkn else (qkv,)
            return torch.autograd.grad((qo, ko, vo), ins, (dq, dk, dv))
        return qo, ko, vo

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
        "suite": "a100_fused_qkv_rope_vs_pytorch",
        "provenance": {
            "date_utc": datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
            "git_commit": git_sha,
            "reproduce_alien": "ALIEN_ML_PLAN_CG_PATCH=1 build/alien -O2 --lib-dir lib --file bench/ml/ops/bench_a100_fused_qkv_rope.aln --out-elf /tmp/bench_qkv && ALIEN_ML_PLAN_CG_PATCH=1 /tmp/bench_qkv --call main -- --out /tmp/aln_fused_qkv_rope.json",
            "reproduce_merge": "python3 bench/ml/ops/bench_a100_fused_qkv_rope_pt.py --alien /tmp/aln_fused_qkv_rope.json --out bench/ml/results/results_a100_fused_qkv_rope.json"
        },
        "hardware": {"gpu": torch.cuda.get_device_name(0), "vram_gib": int(torch.cuda.get_device_properties(0).total_memory // (1024**3))},
        "software": {"pytorch_version": torch.__version__, "cuda_version": torch.version.cuda},
        "rows": out_rows,
    }
    json.dump(doc, open(args.out, "w"), indent=2)
    print("WROTE", args.out)

if __name__ == "__main__":
    main()
