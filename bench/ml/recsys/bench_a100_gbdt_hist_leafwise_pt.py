#!/usr/bin/env python3
"""PyTorch 2.8 A100 GPU Leaf-Wise GBDT baseline & JSON merger for ml.cuda_gbdt_hist_leafwise."""
import argparse, datetime, json, time
import torch

def bench_train_pt(nr, nf, nb, ml):
    # GPU Leaf-Wise GBDT tree training using standard PyTorch tensor ops (index_add_ histograms + subtraction)
    qmat = torch.randint(0, nb, (nf, nr), device="cuda", dtype=torch.int64)
    preds = torch.zeros((nr,), device="cuda", dtype=torch.float32)
    labels = torch.full((nr,), 0.25, device="cuda", dtype=torch.float32)
    weights = torch.ones((nr,), device="cuda", dtype=torch.float32)
    l2 = 10.0
    rlf_ts = [torch.tensor(i + 1, device='cuda', dtype=torch.int64) for i in range(ml)]

    def step():
        p = torch.sigmoid(preds)
        g = weights * (p - labels)
        h = weights * (p * (1.0 - p)).clamp(min=1e-6)
        lid = torch.zeros((nr,), device="cuda", dtype=torch.int64)
        hist_g = torch.zeros((ml, nf, nb), device="cuda", dtype=torch.float32)
        hist_h = torch.zeros((ml, nf, nb), device="cuda", dtype=torch.float32)
        # Root histogram
        hist_g[0].scatter_add_(1, qmat, g.unsqueeze(0).expand(nf, nr))
        hist_h[0].scatter_add_(1, qmat, h.unsqueeze(0).expand(nf, nr))
        gains = torch.zeros((ml,), device="cuda", dtype=torch.float32)
        bfeat = torch.zeros((ml,), device="cuda", dtype=torch.int64)
        bbin = torch.zeros((ml,), device="cuda", dtype=torch.int64)

        def eval_leaf(lf):
            gl = hist_g[lf].cumsum(dim=1)[:, :-1]
            hl = hist_h[lf].cumsum(dim=1)[:, :-1]
            gt = hist_g[lf].sum(dim=1, keepdim=True)
            ht = hist_h[lf].sum(dim=1, keepdim=True)
            gr, hr = gt - gl, ht - hl
            sc = 0.5 * (gl * gl / (hl + l2) + gr * gr / (hr + l2) - gt * gt / (ht + l2))
            fb, bi = sc.max(dim=1)
            mx, fi = fb.max(dim=0)
            gains[lf] = mx
            bfeat[lf] = fi
            bbin[lf] = torch.index_select(bi, 0, fi.view(1)).squeeze(0)

        eval_leaf(0)
        for s in range(ml - 1):
            bl = gains[:s + 1].argmax()
            bl1 = bl.view(1)
            fi = torch.index_select(bfeat, 0, bl1).squeeze(0)
            bi = torch.index_select(bbin, 0, bl1).squeeze(0)
            row_q = torch.index_select(qmat, 0, fi.view(1)).squeeze(0)
            go_r = (lid == bl) & (row_q > bi)
            rlf = s + 1
            lid = torch.where(go_r, rlf_ts[s], lid)
            if s + 1 < ml - 1:
                mg = torch.where(go_r, g, torch.zeros_like(g))
                mh = torch.where(go_r, h, torch.zeros_like(h))
                hist_g[rlf].scatter_add_(1, qmat, mg.unsqueeze(0).expand(nf, nr))
                hist_h[rlf].scatter_add_(1, qmat, mh.unsqueeze(0).expand(nf, nr))
                # Subtract right child from parent (CUDAGraph-safe scatter_add_ with -1)
                idx_bl = bl1.view(1, 1, 1).expand(1, nf, nb)
                hist_g.scatter_add_(0, idx_bl, -hist_g[rlf:rlf+1])
                hist_h.scatter_add_(0, idx_bl, -hist_h[rlf:rlf+1])
                # Re-eval parent & right child
                hg_p = torch.index_select(hist_g, 0, bl1).squeeze(0)
                hh_p = torch.index_select(hist_h, 0, bl1).squeeze(0)
                gl = hg_p.cumsum(dim=1)[:, :-1]; hl = hh_p.cumsum(dim=1)[:, :-1]
                gt = hg_p.sum(dim=1, keepdim=True); ht = hh_p.sum(dim=1, keepdim=True)
                gr, hr = gt - gl, ht - hl
                sc = 0.5 * (gl * gl / (hl + l2) + gr * gr / (hr + l2) - gt * gt / (ht + l2))
                fb, bi_p = sc.max(dim=1); mx_p, fi_p = fb.max(dim=0)
                gains.index_put_((bl1,), mx_p.view(1))
                bfeat.index_put_((bl1,), fi_p.view(1))
                bbin.index_put_((bl1,), torch.index_select(bi_p, 0, fi_p.view(1)))
                eval_leaf(rlf)
        # Leaf values
        lg = torch.zeros((ml,), device="cuda", dtype=torch.float32).scatter_add_(0, lid, g)
        lh = torch.zeros((ml,), device="cuda", dtype=torch.float32).scatter_add_(0, lid, h)
        lvals = -0.08 * lg / (lh + l2)
        return preds + lvals[lid]

    warm, iters = (2, 5) if nr <= 1000000 else (1, 3)
    for _ in range(warm):
        step()
    torch.cuda.synchronize()
    t0 = time.perf_counter()
    for _ in range(iters):
        step()
    torch.cuda.synchronize()
    e_ms = (time.perf_counter() - t0) * 1e3 / iters

    g = torch.cuda.CUDAGraph()
    with torch.cuda.graph(g):
        _out = step()
    for _ in range(warm):
        g.replay()
    torch.cuda.synchronize()
    t0 = time.perf_counter()
    for _ in range(iters):
        g.replay()
    torch.cuda.synchronize()
    cg_ms = (time.perf_counter() - t0) * 1e3 / iters
    return e_ms, cg_ms

def bench_infer_pt(nr, nf, ntrees, ml):
    nn = ml - 1
    qmat = torch.randint(0, 32, (nf, nr), device="cuda", dtype=torch.uint8)
    nfeat = torch.randint(0, nf, (ntrees, nn), device="cuda", dtype=torch.int64)
    nbin = torch.full((ntrees, nn), 15, device="cuda", dtype=torch.uint8)
    nleft = torch.tensor([[2 * i + 1 if 2 * i + 1 < nn else -((i + 1) % ml + 1) for i in range(nn)] for _ in range(ntrees)], device="cuda", dtype=torch.int64)
    nright = torch.tensor([[2 * i + 2 if 2 * i + 2 < nn else -((i + 2) % ml + 1) for i in range(nn)] for _ in range(ntrees)], device="cuda", dtype=torch.int64)
    lvals = torch.full((ntrees, ml), 0.01, device="cuda", dtype=torch.float32)

    def step():
        acc = torch.zeros((nr,), device="cuda", dtype=torch.float32)
        for t in range(ntrees):
            nd = torch.zeros((nr,), device="cuda", dtype=torch.int64)
            for _ in range(5):
                idx = nd.clamp(min=0)
                f = nfeat[t, idx]
                b = nbin[t, idx]
                qv = qmat[f, torch.arange(nr, device="cuda")]
                nxt = torch.where(qv > b, nright[t, idx], nleft[t, idx])
                nd = torch.where(nd >= 0, nxt, nd)
            acc = acc + lvals[t, (-nd - 1).clamp(0, ml - 1)]
        return acc

    warm, iters = (3, 15) if nr <= 100000 else (2, 6)
    for _ in range(warm):
        step()
    torch.cuda.synchronize()
    t0 = time.perf_counter()
    for _ in range(iters):
        step()
    torch.cuda.synchronize()
    e_us = (time.perf_counter() - t0) * 1e6 / iters

    g = torch.cuda.CUDAGraph()
    with torch.cuda.graph(g):
        _out = step()
    for _ in range(warm):
        g.replay()
    torch.cuda.synchronize()
    t0 = time.perf_counter()
    for _ in range(iters):
        g.replay()
    torch.cuda.synchronize()
    cg_us = (time.perf_counter() - t0) * 1e6 / iters
    return e_us, cg_us

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--alien", required=True)
    ap.add_argument("--out", required=True)
    args = ap.parse_args()
    aln = json.load(open(args.alien))
    rows = []
    for r in aln["rows"]:
        row = dict(r)
        if r["mode"] == "train":
            e_ms, cg_ms = bench_train_pt(r["n_rows"], r["n_feats"], r["n_bins"], r["max_leaves"])
            row["pt_eager_ms"] = round(e_ms, 3)
            row["pt_cudagraph_ms"] = round(cg_ms, 3)
            row["speedup_vs_pt_eager"] = round(e_ms / r["alien_ms"], 3)
            row["speedup_vs_pt_cudagraph"] = round(cg_ms / r["alien_ms"], 3)
            print(f"PT_LW {r['cell']} alien={r['alien_ms']:.2f}ms eager={e_ms:.2f}ms ({row['speedup_vs_pt_eager']}x) cg={cg_ms:.2f}ms ({row['speedup_vs_pt_cudagraph']}x)")
        else:
            e_us, cg_us = bench_infer_pt(r["n_rows"], r["n_feats"], r["n_trees"], r["max_leaves"])
            row["pt_eager_us"] = round(e_us, 2)
            row["pt_cudagraph_us"] = round(cg_us, 2)
            row["speedup_vs_pt_eager"] = round(e_us / r["alien_us"], 3)
            row["speedup_vs_pt_cudagraph"] = round(cg_us / r["alien_us"], 3)
            print(f"PT_LW {r['cell']} alien={r['alien_us']:.1f}us eager={e_us:.1f}us ({row['speedup_vs_pt_eager']}x) cg={cg_us:.1f}us ({row['speedup_vs_pt_cudagraph']}x)")
        rows.append(row)

    props = torch.cuda.get_device_properties(0)
    out = {
        "schema_version": 1,
        "suite": "a100_gbdt_hist_leafwise_vs_pytorch",
        "provenance": {
            "date_utc": datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
            "reproduce_alien": "ALIEN_ML_PLAN_CG_PATCH=1 build/alien -O2 --lib-dir lib --file bench/ml/recsys/bench_a100_gbdt_hist_leafwise.aln --out-elf /tmp/bench_lw && ALIEN_ML_PLAN_CG_PATCH=1 /tmp/bench_lw --call main -- --out /tmp/aln_lw_gbdt.json",
            "reproduce_merge": "python3 bench/ml/recsys/bench_a100_gbdt_hist_leafwise_pt.py --alien /tmp/aln_lw_gbdt.json --out bench/ml/results/results_a100_gbdt_hist_leafwise.json"
        },
        "hardware": {"gpu": props.name, "vram_gib": int(props.total_memory // (1024 ** 3))},
        "software": {"pytorch_version": torch.__version__, "cuda_version": torch.version.cuda},
        "rows": rows
    }
    json.dump(out, open(args.out, "w"), indent=2)

if __name__ == "__main__":
    main()
