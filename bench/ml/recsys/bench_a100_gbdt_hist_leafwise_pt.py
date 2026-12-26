#!/usr/bin/env python3
"""PyTorch GPU Leaf-Wise GBDT baseline, parity verifier & 3-round ABBA runner for bench_a100_gbdt_hist_leafwise.aln.

Consumes the EXACT same deterministic GPU-generated packed u8 bins, varied labels,
hyperparameters (l2=10.0, min_h=5.0, lr=0.08, max_depth=8, max_leaves=31), and tree
inference topologies as Alien, verifies off-the-clock output parity before timing, and
measures eager, Manual CUDAGraph, and torch.compile(fullgraph=True)+CUDAGraph.
"""

import argparse
import json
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


def make_matched_qmat(nf, nr, nb, seed):
    """Exact bit-for-bit match to bench_lw_fill_qmat PTX kernel."""
    nw = (nr + 3) // 4
    n = nf * nw
    idx = torch.arange(n, device="cuda", dtype=torch.int64)
    m = 0xFFFFFFFF
    x = ((idx ^ seed) * 1664525 + 1013904223) & m
    y = ((x ^ idx) * 2246822519) & m
    w = (y ^ (y >> 13)) & m
    mask = nb - 1
    b0 = (w & mask).to(torch.uint8)
    b1 = ((w >> 8) & mask).to(torch.uint8)
    b2 = ((w >> 16) & mask).to(torch.uint8)
    b3 = ((w >> 24) & mask).to(torch.uint8)
    return torch.stack((b0, b1, b2, b3), dim=1).view(nf, nw * 4)[:, :nr].contiguous()


def make_matched_labels(nr):
    """Exact bit-for-bit match to bench_lw_fill_y PTX kernel."""
    i = torch.arange(nr, device="cuda", dtype=torch.int64)
    return (((i + (i >> 4)) & 31) < 16).to(torch.float32)


def _time_eager_and_cg(fn, warmup, iters, unit_ms=True):
    scale = 1e3 if unit_ms else 1e6
    for _ in range(warmup):
        fn()
    _sync()
    t0 = time.perf_counter()
    for _ in range(iters):
        fn()
    _sync()
    eager_v = (time.perf_counter() - t0) * scale / iters

    s = torch.cuda.Stream()
    s.wait_stream(torch.cuda.current_stream())
    with torch.cuda.stream(s):
        for _ in range(2):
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
    cg_v = (time.perf_counter() - t0) * scale / iters
    del g
    _sync()
    return eager_v, cg_v


def _time_cg_only(fn, warmup, iters, unit_ms=True):
    scale = 1e3 if unit_ms else 1e6
    s = torch.cuda.Stream()
    s.wait_stream(torch.cuda.current_stream())
    with torch.cuda.stream(s):
        for _ in range(2):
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
    cg_v = (time.perf_counter() - t0) * scale / iters
    del g
    _sync()
    return cg_v


def _make_train_runner(nr, nf, nb, ml, max_depth=8, alien_row=None):
    qmat = make_matched_qmat(nf, nr, nb, 9876543).to(torch.int64)
    labels = make_matched_labels(nr)
    preds = torch.zeros((nr,), device="cuda", dtype=torch.float32)
    l2 = 10.0
    min_h = 5.0
    lr = 0.08
    rlf_ts = [torch.tensor(i + 1, device="cuda", dtype=torch.int64) for i in range(ml)]
    z_g = torch.zeros((nr,), device="cuda", dtype=torch.float32)

    def eval_hist(hg_2d, hh_2d):
        gl = hg_2d.cumsum(dim=1)[:, :-1]
        hl = hh_2d.cumsum(dim=1)[:, :-1]
        gt = hg_2d.sum(dim=1, keepdim=True)
        ht = hh_2d.sum(dim=1, keepdim=True)
        gr = gt - gl
        hr = ht - hl
        valid = (hl >= min_h) & (hr >= min_h)
        sc = torch.where(valid, gl * gl / (hl + l2) + gr * gr / (hr + l2) - gt * gt / (ht + l2), torch.zeros_like(gl))
        fb, bi = sc.max(dim=1)
        mx, fi = fb.max(dim=0)
        return mx, fi, torch.index_select(bi, 0, fi.view(1)).squeeze(0)

    eval_hist_c = torch.compile(eval_hist, mode="default", fullgraph=True)

    def _run_tree(ev_fn, p_buf):
        p = torch.sigmoid(p_buf)
        g = p - labels
        h = (p * (1.0 - p)).clamp(min=1e-6)
        lid = torch.zeros((nr,), device="cuda", dtype=torch.int64)
        depth = torch.zeros((ml,), device="cuda", dtype=torch.int64)
        hist_g = torch.zeros((ml, nf, nb), device="cuda", dtype=torch.float32)
        hist_h = torch.zeros((ml, nf, nb), device="cuda", dtype=torch.float32)
        hist_g[0].scatter_add_(1, qmat, g.unsqueeze(0).expand(nf, nr))
        hist_h[0].scatter_add_(1, qmat, h.unsqueeze(0).expand(nf, nr))
        gains = torch.full((ml,), -1.0, device="cuda", dtype=torch.float32)
        bfeat = torch.zeros((ml,), device="cuda", dtype=torch.int64)
        bbin = torch.zeros((ml,), device="cuda", dtype=torch.int64)
        mx0, fi0, bi0 = ev_fn(hist_g[0], hist_h[0])
        gains[0] = mx0; bfeat[0] = fi0; bbin[0] = bi0
        root_fi = fi0; root_bi = bi0
        for s in range(ml - 1):
            elig = torch.where(depth[:s + 1] < max_depth, gains[:s + 1], torch.full((s + 1,), -1.0, device="cuda"))
            bl = elig.argmax()
            bl1 = bl.view(1)
            fi = torch.index_select(bfeat, 0, bl1).squeeze(0)
            bi = torch.index_select(bbin, 0, bl1).squeeze(0)
            row_q = torch.index_select(qmat, 0, fi.view(1)).squeeze(0)
            go_r = (lid == bl) & (row_q > bi)
            rlf = s + 1
            lid = torch.where(go_r, rlf_ts[s], lid)
            nd = torch.index_select(depth, 0, bl1) + 1
            depth.index_put_((bl1,), nd)
            depth[rlf] = nd.squeeze(0)
            if s + 1 < ml - 1:
                mg = torch.where(go_r, g, z_g)
                mh = torch.where(go_r, h, z_g)
                hist_g[rlf].scatter_add_(1, qmat, mg.unsqueeze(0).expand(nf, nr))
                hist_h[rlf].scatter_add_(1, qmat, mh.unsqueeze(0).expand(nf, nr))
                idx_bl = bl1.view(1, 1, 1).expand(1, nf, nb)
                hist_g.scatter_add_(0, idx_bl, -hist_g[rlf:rlf + 1])
                hist_h.scatter_add_(0, idx_bl, -hist_h[rlf:rlf + 1])
                mx_p, fi_p, bi_p = ev_fn(torch.index_select(hist_g, 0, bl1).squeeze(0),
                                         torch.index_select(hist_h, 0, bl1).squeeze(0))
                gains.index_put_((bl1,), mx_p.view(1))
                bfeat.index_put_((bl1,), fi_p.view(1))
                bbin.index_put_((bl1,), bi_p.view(1))
                mx_r, fi_r, bi_r = ev_fn(hist_g[rlf], hist_h[rlf])
                gains[rlf] = mx_r; bfeat[rlf] = fi_r; bbin[rlf] = bi_r
        lg = torch.zeros((ml,), device="cuda", dtype=torch.float32).scatter_add_(0, lid, g)
        lh = torch.zeros((ml,), device="cuda", dtype=torch.float32).scatter_add_(0, lid, h)
        lvals = -lr * lg / (lh + l2)
        p_buf.add_(lvals[lid])
        return root_fi, root_bi, p_buf

    # Off-the-clock parity verification against Alien's 1-tree snapshot from preds=0!
    if alien_row is not None and "parity_head" in alien_row:
        p_chk = torch.zeros((nr,), device="cuda", dtype=torch.float32)
        rfi, rbi, p_chk = _run_tree(eval_hist, p_chk)
        _sync()
        pt_nf0, pt_nb0 = int(rfi.item()), int(rbi.item())
        pt_head = p_chk[:4].cpu().tolist()
        aln_head = alien_row["parity_head"]
        max_d = max(abs(a - b) for a, b in zip(pt_head, aln_head))
        assert pt_nf0 == alien_row["parity_nf0"] and pt_nb0 == alien_row["parity_nb0"], (
            f"LW train root split mismatch on {alien_row['cell']}: pt=({pt_nf0},{pt_nb0}) aln=({alien_row['parity_nf0']},{alien_row['parity_nb0']})"
        )
        assert max_d < 5e-4, f"LW train parity diff {max_d} on {alien_row['cell']}: pt={pt_head} aln={aln_head}"

    def step_e():
        return _run_tree(eval_hist, preds)

    def step_c():
        return _run_tree(eval_hist_c, preds)

    eval_hist_c(torch.zeros((nf, nb), device="cuda"), torch.ones((nf, nb), device="cuda"))
    _sync()
    warm, iters = (2, 5) if nr <= 1000000 else (1, 3)

    def run_once():
        preds.zero_()
        e_v, cg_v = _time_eager_and_cg(step_e, warm, iters, unit_ms=True)
        preds.zero_()
        ccg_v = _time_cg_only(step_c, warm, iters, unit_ms=True)
        return e_v, cg_v, ccg_v

    return run_once


def _make_infer_runner(nr, nf, ntrees, ml, alien_row=None):
    nn = ml - 1
    qmat = make_matched_qmat(nf, nr, 32, 1357911)
    k = torch.arange(ntrees * nn, device="cuda", dtype=torch.int64)
    nfeat = ((k * 7) % nf).view(ntrees, nn)
    nbin = torch.full((ntrees, nn), 15, device="cuda", dtype=torch.uint8)
    nd_i = k % nn
    lc = nd_i * 2 + 1
    rc = nd_i * 2 + 2
    nleft = torch.where(lc < nn, lc, -((nd_i + 1) % ml + 1)).view(ntrees, nn)
    nright = torch.where(rc < nn, rc, -((nd_i + 2) % ml + 1)).view(ntrees, nn)
    kl = torch.arange(ntrees * ml, device="cuda", dtype=torch.int64)
    lvals = ((((kl % 17) - 8).to(torch.float64) * 0.005).to(torch.float32)).view(ntrees, ml)
    row_idx = torch.arange(nr, device="cuda", dtype=torch.int64)

    def walk_one(qm, nf_t, nb_t, nl_t, nr_t, lv_t, ridx):
        nd = torch.zeros((nr,), device="cuda", dtype=torch.int64)
        for _ in range(5):
            idx = nd.clamp(min=0)
            qv = qm[nf_t[idx], ridx]
            nxt = torch.where(qv > nb_t[idx], nr_t[idx], nl_t[idx])
            nd = torch.where(nd >= 0, nxt, nd)
        return lv_t[(-nd - 1).clamp(0, ml - 1)]

    walk_c = torch.compile(walk_one, mode="default", fullgraph=True)

    def step_e():
        acc = torch.zeros((nr,), device="cuda", dtype=torch.float32)
        for t in range(ntrees):
            acc = acc + walk_one(qmat, nfeat[t], nbin[t], nleft[t], nright[t], lvals[t], row_idx)
        return acc

    def step_c():
        acc = torch.zeros((nr,), device="cuda", dtype=torch.float32)
        for t in range(ntrees):
            acc = acc + walk_c(qmat, nfeat[t], nbin[t], nleft[t], nright[t], lvals[t], row_idx)
        return acc

    if alien_row is not None and "parity_head" in alien_row:
        out_chk = step_e()
        _sync()
        pt_head = out_chk[:4].cpu().tolist()
        aln_head = alien_row["parity_head"]
        max_d = max(abs(a - b) for a, b in zip(pt_head, aln_head))
        assert max_d < 1e-5, f"LW infer parity diff {max_d} on {alien_row['cell']}: pt={pt_head} aln={aln_head}"

    walk_c(qmat, nfeat[0], nbin[0], nleft[0], nright[0], lvals[0], row_idx)
    _sync()
    warm, iters = (3, 15) if nr <= 100000 else (2, 6)

    def run_once():
        e_v, cg_v = _time_eager_and_cg(step_e, warm, iters, unit_ms=False)
        ccg_v = _time_cg_only(step_c, warm, iters, unit_ms=False)
        return e_v, cg_v, ccg_v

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
    ap.add_argument("--alien", default="", help="JSON emitted by bench_a100_gbdt_hist_leafwise.aln")
    ap.add_argument("--abba-elf", default="", help="Compiled bench_a100_gbdt_hist_leafwise.aln ELF for 3-round ABBA")
    ap.add_argument("--rounds", type=int, default=3)
    ap.add_argument("--out", required=True)
    args = ap.parse_args()

    if args.abba_elf:
        base_rows = _run_alien(args.abba_elf)
        runners = {}
        for r in base_rows:
            if r["mode"] == "train":
                runners[r["cell"]] = _make_train_runner(r["n_rows"], r["n_feats"], r["n_bins"], r["max_leaves"], r.get("max_depth", 8), r)
            else:
                runners[r["cell"]] = _make_infer_runner(r["n_rows"], r["n_feats"], r["n_trees"], r["max_leaves"], r)
        aln_s = {r["cell"]: [] for r in base_rows}
        eag_s = {r["cell"]: [] for r in base_rows}
        cg_s = {r["cell"]: [] for r in base_rows}
        ccg_s = {r["cell"]: [] for r in base_rows}
        for rd in range(args.rounds):
            if rd % 2 == 0:
                for r in _run_alien(args.abba_elf):
                    aln_s[r["cell"]].append(r["alien_ms"] if r["mode"] == "train" else r["alien_us"])
                for r in base_rows:
                    e, c, cc = runners[r["cell"]]()
                    eag_s[r["cell"]].append(e); cg_s[r["cell"]].append(c); ccg_s[r["cell"]].append(cc)
            else:
                for r in base_rows:
                    e, c, cc = runners[r["cell"]]()
                    eag_s[r["cell"]].append(e); cg_s[r["cell"]].append(c); ccg_s[r["cell"]].append(cc)
                for r in _run_alien(args.abba_elf):
                    aln_s[r["cell"]].append(r["alien_ms"] if r["mode"] == "train" else r["alien_us"])
        rows = []
        for r in base_rows:
            c = r["cell"]
            row = dict(r)
            a_v = statistics.median(aln_s[c]); e_v = statistics.median(eag_s[c])
            cg_v = statistics.median(cg_s[c]); ccg_v = statistics.median(ccg_s[c])
            best_v = min(e_v, cg_v, ccg_v)
            if r["mode"] == "train":
                row["alien_ms"] = round(a_v, 3); row["pt_eager_ms"] = round(e_v, 3)
                row["pt_cudagraph_ms"] = round(cg_v, 3); row["pt_compile_cg_ms"] = round(ccg_v, 3)
            else:
                row["alien_us"] = round(a_v, 1); row["pt_eager_us"] = round(e_v, 1)
                row["pt_cudagraph_us"] = round(cg_v, 1); row["pt_compile_cg_us"] = round(ccg_v, 1)
            row["speedup_vs_pt_eager"] = round(e_v / a_v, 3)
            row["speedup_vs_pt_cudagraph"] = round(cg_v / a_v, 3)
            row["speedup_vs_best_pt"] = round(best_v / a_v, 3)
            rows.append(row)
    else:
        if not args.alien:
            ap.error("Provide --alien <json> or --abba-elf <elf>")
        aln = json.load(open(args.alien))
        rows = []
        for r in aln["rows"]:
            row = dict(r)
            if r["mode"] == "train":
                e_v, cg_v, ccg_v = _make_train_runner(r["n_rows"], r["n_feats"], r["n_bins"], r["max_leaves"], r.get("max_depth", 8), r)()
                a_v = r["alien_ms"]
                row["pt_eager_ms"] = round(e_v, 3); row["pt_cudagraph_ms"] = round(cg_v, 3); row["pt_compile_cg_ms"] = round(ccg_v, 3)
            else:
                e_v, cg_v, ccg_v = _make_infer_runner(r["n_rows"], r["n_feats"], r["n_trees"], r["max_leaves"], r)()
                a_v = r["alien_us"]
                row["pt_eager_us"] = round(e_v, 1); row["pt_cudagraph_us"] = round(cg_v, 1); row["pt_compile_cg_us"] = round(ccg_v, 1)
            row["speedup_vs_pt_eager"] = round(e_v / a_v, 3)
            row["speedup_vs_pt_cudagraph"] = round(cg_v / a_v, 3)
            row["speedup_vs_best_pt"] = round(min(e_v, cg_v, ccg_v) / a_v, 3)
            rows.append(row)

    doc = {
        "schema_version": 1,
        "suite": "gbdt_hist_leafwise_vs_pytorch",
        "provenance": {
            "date_utc": utc_now_iso(),
            "git_commit": short_git_sha(9),
            "protocol": f"{args.rounds}-round interleaved ABBA (matched inputs + off-the-clock sampled parity verified)" if args.abba_elf else "standalone merge (matched inputs + sampled parity verified)",
            "pt_compile_cg_note": "torch.compile(fullgraph=True) per-leaf split evaluator / per-tree walker inside CUDAGraph",
        },
        "hardware": gpu_hw_info(),
        "software": software_info(),
        "rows": rows,
    }
    write_compact_json(args.out, doc)
    print(f"WROTE {args.out} ({len(rows)} rows, parity verified)")


if __name__ == "__main__":
    main()
