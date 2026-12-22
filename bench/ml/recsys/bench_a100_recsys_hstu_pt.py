#!/usr/bin/env python3
"""PyTorch 2.8 A100 baseline & JSON merger for lib/ml/cuda_recsys_hstu.aln (HSTU)."""
import argparse, datetime, json, math, time
import torch
import torch.nn.functional as F

DT = {"bf16": torch.bfloat16, "f16": torch.float16}

def make_fn(mode, dtype, b, h, l, d, causal, jagged, rab_mode):
    dt = DT[dtype]
    train = (mode == "train")
    q = torch.randn((b, h, l, d), device="cuda", dtype=dt, requires_grad=train)
    k = torch.randn((b, h, l, d), device="cuda", dtype=dt, requires_grad=train)
    v = torch.randn((b, h, l, d), device="cuda", dtype=dt, requires_grad=train)
    do = torch.randn((b, h, l, d), device="cuda", dtype=dt) if train else None
    scale = 1.0 / math.sqrt(d)
    alpha = 1.0 / float(l)

    # Precompute causal / jagged valid mask [B, 1, L, L]
    pos = torch.arange(l, device="cuda")
    if causal:
        cmask = (pos.unsqueeze(0) <= pos.unsqueeze(1)).unsqueeze(0).unsqueeze(0)  # [1, 1, L, L]
    else:
        cmask = torch.ones((1, 1, l, l), device="cuda", dtype=torch.bool)
    if jagged:
        sl = torch.tensor([min(l, l // 4 + ((i + 1) * 73) % (3 * l // 4 + 1)) for i in range(b)], device="cuda")
        rm = (pos.unsqueeze(0) < sl.unsqueeze(1))  # [B, L]
        vmask = (rm.unsqueeze(2) & rm.unsqueeze(1)).unsqueeze(1) & cmask  # [B, 1, L, L]
    else:
        vmask = cmask
    vmask_f = vmask.to(torch.float32)

    if rab_mode == "per-head":
        rab = torch.full((1, h, l, l), 0.02, device="cuda", dtype=torch.float32)
    elif rab_mode == "shared":
        rab = torch.full((1, 1, l, l), 0.02, device="cuda", dtype=torch.float32)
    else:
        rab = None

    def fwd():
        s = torch.matmul(q, k.transpose(-2, -1)).float() * scale
        if rab is not None:
            s = s + rab
        a = (F.silu(s) * alpha) * vmask_f
        return torch.matmul(a.to(dt), v)

    if not train:
        def fn():
            with torch.no_grad():
                return fwd()
        return fn

    def fn():
        q.grad = k.grad = v.grad = None
        o = fwd()
        o.backward(do)
        return o, q.grad, k.grad, v.grad
    return fn

def bench_fn(fn, warm=10, iters=60):
    for _ in range(warm):
        fn()
    torch.cuda.synchronize()
    t0 = time.perf_counter()
    for _ in range(iters):
        fn()
    torch.cuda.synchronize()
    eager_us = (time.perf_counter() - t0) * 1e6 / iters

    g = torch.cuda.CUDAGraph()
    with torch.cuda.graph(g):
        _out = fn()
    for _ in range(warm):
        g.replay()
    torch.cuda.synchronize()
    t0 = time.perf_counter()
    for _ in range(iters):
        g.replay()
    torch.cuda.synchronize()
    cg_us = (time.perf_counter() - t0) * 1e6 / iters
    return eager_us, cg_us

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--alien", required=True)
    ap.add_argument("--out", required=True)
    args = ap.parse_args()
    aln = json.load(open(args.alien))
    rows = []
    for r in aln["rows"]:
        fn = make_fn(r["mode"], r["dtype"], r["b"], r["h"], r["l"], r["d"], r["causal"], r["jagged"], r["rab_mode"])
        e_us, cg_us = bench_fn(fn, warm=10, iters=50)
        row = dict(r)
        row["pt_eager_us"] = round(e_us, 3)
        row["pt_cudagraph_us"] = round(cg_us, 3)
        row["speedup_vs_pt_eager"] = round(e_us / r["alien_us"], 3)
        row["speedup_vs_pt_cudagraph"] = round(cg_us / r["alien_us"], 3)
        print(f"PT_HSTU {r['cell']} alien={r['alien_us']:.1f}us eager={e_us:.1f}us ({row['speedup_vs_pt_eager']}x) cg={cg_us:.1f}us ({row['speedup_vs_pt_cudagraph']}x)")
        rows.append(row)

    props = torch.cuda.get_device_properties(0)
    out = {
        "schema_version": 1,
        "suite": "a100_recsys_hstu_vs_pytorch",
        "provenance": {
            "date_utc": datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
            "reproduce_alien": "ALIEN_ML_PLAN_CG_PATCH=1 build/alien -O2 --lib-dir lib --file bench/ml/recsys/bench_a100_recsys_hstu.aln --out-elf /tmp/bench_hstu && ALIEN_ML_PLAN_CG_PATCH=1 /tmp/bench_hstu --call main -- --out /tmp/aln_hstu.json",
            "reproduce_merge": "python3 bench/ml/recsys/bench_a100_recsys_hstu_pt.py --alien /tmp/aln_hstu.json --out bench/ml/results/results_a100_recsys_hstu.json"
        },
        "hardware": {"gpu": props.name, "vram_gib": int(props.total_memory // (1024 ** 3))},
        "software": {"pytorch_version": torch.__version__, "cuda_version": torch.version.cuda},
        "rows": rows
    }
    json.dump(out, open(args.out, "w"), indent=2)

if __name__ == "__main__":
    main()
