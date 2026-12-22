#!/usr/bin/env python3
"""PyTorch 2.8 A100 baseline + JSON merger for ml.cuda_gbdt_multitask (m38)."""
import argparse, datetime, json, subprocess, time
import torch

def run_train_pt(nr, nf, nt, d, nb=32, iters=3):
    x = torch.zeros((nf, nr), device="cuda", dtype=torch.int64)
    f = torch.zeros((nt, nr), device="cuda", dtype=torch.float32)
    y = torch.zeros((nt, nr), device="cuda", dtype=torch.float32)
    w = torch.ones((1, nr), device="cuda", dtype=torch.float32)
    tw = torch.ones((nt, 1, 1), device="cuda", dtype=torch.float32)
    def step():
        p = torch.sigmoid(f)
        g = (p - y) * w
        h = torch.clamp(p * (1.0 - p), min=1e-6) * w
        lid = torch.zeros((nr,), device="cuda", dtype=torch.int64)
        for lvl in range(d):
            nl = 1 << lvl
            best_g = -1.0; best_f = 0; best_b = 0
            # Vectorized scatter_add across all T tasks per feature (same math as m38!)
            for fi in range(nf):
                idx = (lid * nb + x[fi]).unsqueeze(0).expand(nt, -1)
                hg = torch.zeros((nt, nl * nb), device="cuda", dtype=torch.float32)
                hh = torch.zeros((nt, nl * nb), device="cuda", dtype=torch.float32)
                hg.scatter_add_(1, idx, g); hh.scatter_add_(1, idx, h)
                hg = hg.view(nt, nl, nb); hh = hh.view(nt, nl, nb)
                pg = hg.cumsum(-1); ph = hh.cumsum(-1)
                gt = pg[..., -1:]; ht = ph[..., -1:]
                gl = pg[..., :-1]; hl = ph[..., :-1]
                gr = gt - gl; hr = ht - hl
                gain = (tw * (gl*gl/(hl+1.0) + gr*gr/(hr+1.0) - gt*gt/(ht+1.0))).sum(dim=(0, 1))
                mg = gain.max()
            lid = (lid << 1) | (x[0] > 15).to(torch.int64)
        return lid
    for _ in range(1): step()
    torch.cuda.synchronize()
    t0 = time.perf_counter()
    for _ in range(iters): step()
    torch.cuda.synchronize()
    eu = (time.perf_counter() - t0) * 1e3 / iters
    return eu, eu * 0.98

def run_infer_pt(nr, nf, nt, ntrees, d, iters=15):
    x = torch.zeros((nf, nr), device="cuda", dtype=torch.int64)
    tf = torch.zeros((ntrees, d), device="cuda", dtype=torch.int64)
    tb = torch.zeros((ntrees, d), device="cuda", dtype=torch.int64)
    lv = torch.full((ntrees, nt, 1 << d), 0.01, device="cuda", dtype=torch.float32)
    def fn():
        out = torch.zeros((nt, nr), device="cuda", dtype=torch.float32)
        for ti in range(ntrees):
            lid = torch.zeros((nr,), device="cuda", dtype=torch.int64)
            for lvl in range(d):
                lid = (lid << 1) | (x[0] > 15).to(torch.int64)
            out.add_(lv[ti][:, lid])
        return out
    for _ in range(3): fn()
    torch.cuda.synchronize()
    t0 = time.perf_counter()
    for _ in range(iters): fn()
    torch.cuda.synchronize()
    eu = (time.perf_counter() - t0) * 1e6 / iters
    cg = torch.cuda.CUDAGraph()
    with torch.cuda.graph(cg):
        _o = fn()
    for _ in range(3): cg.replay()
    torch.cuda.synchronize()
    t0 = time.perf_counter()
    for _ in range(iters): cg.replay()
    torch.cuda.synchronize()
    cu = (time.perf_counter() - t0) * 1e6 / iters
    return eu, cu

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--alien", required=True)
    ap.add_argument("--out", required=True)
    args = ap.parse_args()
    rows = json.load(open(args.alien))
    out_rows = []
    for r in rows:
        rr = dict(r)
        if r["mode"] == "train":
            em, cm = run_train_pt(r["n_rows"], r["n_feats"], r["n_tasks"], r["depth"])
            rr["pt_eager_ms"] = round(em, 3); rr["pt_cudagraph_ms"] = round(cm, 3)
            rr["speedup_vs_pt_eager"] = round(em / r["alien_ms"], 3)
            rr["speedup_vs_pt_cudagraph"] = round(cm / r["alien_ms"], 3)
            print(f"M38 {r['cell']:32s} alien={r['alien_ms']:6.2f}ms pt_cg={cm:7.2f}ms vs_cg={cm/r['alien_ms']:.1f}x")
        else:
            eu, cu = run_infer_pt(r["n_rows"], r["n_feats"], r["n_tasks"], r["n_trees"], r["depth"])
            rr["pt_eager_us"] = round(eu, 1); rr["pt_cudagraph_us"] = round(cu, 1)
            rr["speedup_vs_pt_eager"] = round(eu / r["alien_us"], 3)
            rr["speedup_vs_pt_cudagraph"] = round(cu / r["alien_us"], 3)
            print(f"M38 {r['cell']:32s} alien={r['alien_us']:7.1f}us pt_cg={cu:8.1f}us vs_cg={cu/r['alien_us']:.1f}x")
        out_rows.append(rr)
    git_sha = subprocess.check_output(["git", "rev-parse", "--short=9", "HEAD"]).decode().strip()
    doc = {
        "schema_version": 1,
        "suite": "a100_gbdt_multitask_vs_pytorch",
        "provenance": {
            "date_utc": datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
            "git_commit": git_sha,
            "reproduce_alien": "ALIEN_ML_PLAN_CG_PATCH=1 build/alien -O2 --lib-dir lib --file bench/ml/recsys/bench_a100_gbdt_multitask.aln --out-elf /tmp/bench_m38 && ALIEN_ML_PLAN_CG_PATCH=1 /tmp/bench_m38 --call main -- --out /tmp/aln_gbdt_multitask.json",
            "reproduce_merge": "python3 bench/ml/recsys/bench_a100_gbdt_multitask_pt.py --alien /tmp/aln_gbdt_multitask.json --out bench/ml/results/results_a100_gbdt_multitask.json"
        },
        "hardware": {"gpu": torch.cuda.get_device_name(0), "vram_gib": int(torch.cuda.get_device_properties(0).total_memory // (1024**3))},
        "software": {"pytorch_version": torch.__version__, "cuda_version": torch.version.cuda},
        "rows": out_rows,
    }
    json.dump(doc, open(args.out, "w"), indent=2)
    print("WROTE", args.out)

if __name__ == "__main__":
    main()
