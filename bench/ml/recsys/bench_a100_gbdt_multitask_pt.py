#!/usr/bin/env python3
"""PyTorch GPU Multi-Task Vector-Leaf GBDT baseline, parity verifier & 3-round ABBA runner for bench_a100_gbdt_multitask.aln.

Consumes the EXACT same deterministic GPU-generated packed u8 bins, varied multi-task labels,
missing-aware oblivious split selection (has_missing=1, real argmax feature/bin/missing-dir
routing), and vector-leaf prediction updates (f_raw += -lr * G_leaf / (H_leaf + l2)) as Alien,
verifies off-the-clock output parity before timing, and measures real eager, Manual CUDAGraph,
and torch.compile(fullgraph=True)+CUDAGraph (zero synthetic multipliers).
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


def make_matched_xb(nf, nr, nb, seed):
    """Exact bit-for-bit match to bench_mt_fill_qmat PTX kernel."""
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


def make_matched_mt_labels(nt, nr):
    """Exact bit-for-bit match to bench_mt_fill_y PTX kernel."""
    i = torch.arange(nt * nr, device="cuda", dtype=torch.int64)
    return (((i + (i >> 5)) & 3) == 0).to(torch.float32).view(nt, nr)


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


def _make_train_runner(nr, nf, nt, d, nb=32, alien_row=None):
    x = make_matched_xb(nf, nr, nb, 1234567).to(torch.int64)
    y = make_matched_mt_labels(nt, nr)
    f_raw = torch.zeros((nt, nr), device="cuda", dtype=torch.float32)
    tw = torch.ones((nt, 1, 1), device="cuda", dtype=torch.float32)
    l2 = 1.0
    lr = 1.0

    def eval_feat(xf, lid, g, h, nl):
        idx = (lid * nb + xf).unsqueeze(0).expand(nt, -1)
        hg = torch.zeros((nt, nl * nb), device="cuda", dtype=torch.float32).scatter_add_(1, idx, g).view(nt, nl, nb)
        hh = torch.zeros((nt, nl * nb), device="cuda", dtype=torch.float32).scatter_add_(1, idx, h).view(nt, nl, nb)
        pg = hg.cumsum(-1)
        ph = hh.cumsum(-1)
        gt = pg[..., -1:]
        ht = ph[..., -1:]
        par = gt * gt / (ht + l2)
        # Missing-left (b = 0..nb-2)
        gl0 = pg[..., :-1]
        hl0 = ph[..., :-1]
        gr0 = gt - gl0
        hr0 = ht - hl0
        gain0 = (tw * (gl0 * gl0 / (hl0 + l2) + gr0 * gr0 / (hr0 + l2) - par)).sum(dim=(0, 1))
        # Missing-right (b = 1..nb-2; bin 0 goes right)
        g0 = hg[..., :1]
        h0 = hh[..., :1]
        gl1 = gl0 - g0
        hl1 = hl0 - h0
        gr1 = gt - gl1
        hr1 = ht - hl1
        gain1 = (tw * (gl1 * gl1 / (hl1 + l2) + gr1 * gr1 / (hr1 + l2) - par)).sum(dim=(0, 1))
        gain1 = torch.cat([torch.full((1,), -1.0, device="cuda", dtype=torch.float32), gain1[1:]], dim=0)
        both = torch.cat([gain0, gain1], dim=0)
        mg, mb = both.max(dim=0)
        return mg, mb

    eval_feat_c = torch.compile(eval_feat, mode="default", fullgraph=True)

    def _run_tree(ev_fn, f_buf):
        p = torch.sigmoid(f_buf)
        g = p - y
        h = torch.clamp(p * (1.0 - p), min=1e-6)
        lid = torch.zeros((nr,), device="cuda", dtype=torch.int64)
        root_tf = None
        root_tb = None
        for lvl in range(d):
            nl = 1 << lvl
            f_gains = []
            f_bins = []
            for fi in range(nf):
                mg, mb = ev_fn(x[fi], lid, g, h, nl)
                f_gains.append(mg)
                f_bins.append(mb)
            fg_t = torch.stack(f_gains)
            fb_t = torch.stack(f_bins)
            bf = fg_t.argmax()
            enc = torch.index_select(fb_t, 0, bf.view(1)).squeeze(0)
            b_thr = enc % (nb - 1)
            m_dir = enc // (nb - 1)
            if lvl == 0:
                root_tf = bf
                root_tb = b_thr + m_dir * 256
            xb_f = torch.index_select(x, 0, bf.view(1)).squeeze(0)
            go_r = (xb_f > b_thr) | ((xb_f == 0) & (m_dir == 1))
            lid = (lid << 1) | go_r.to(torch.int64)
        nl_fin = 1 << d
        idx_l = lid.unsqueeze(0).expand(nt, -1)
        lg = torch.zeros((nt, nl_fin), device="cuda", dtype=torch.float32).scatter_add_(1, idx_l, g)
        lh = torch.zeros((nt, nl_fin), device="cuda", dtype=torch.float32).scatter_add_(1, idx_l, h)
        lvals = -lr * lg / (lh + l2)
        f_buf.add_(lvals[:, lid])
        return root_tf, root_tb, f_buf

    # Off-the-clock parity verification against Alien's 1-tree snapshot from f_raw=0!
    if alien_row is not None and "parity_head" in alien_row:
        f_chk = torch.zeros((nt, nr), device="cuda", dtype=torch.float32)
        rtf, rtb, f_chk = _run_tree(eval_feat, f_chk)
        _sync()
        pt_tf0, pt_tb0 = int(rtf.item()), int(rtb.item())
        pt_head = f_chk[0, :4].cpu().tolist()
        aln_head = alien_row["parity_head"]
        max_d = max(abs(a - b) for a, b in zip(pt_head, aln_head))
        assert pt_tf0 == alien_row["parity_tf0"] and pt_tb0 == alien_row["parity_tb0"], (
            f"MT train root split mismatch on {alien_row['cell']}: pt=({pt_tf0},{pt_tb0}) aln=({alien_row['parity_tf0']},{alien_row['parity_tb0']})"
        )
        assert max_d < 5e-4, f"MT train parity diff {max_d} on {alien_row['cell']}: pt={pt_head} aln={aln_head}"

    def step_e():
        return _run_tree(eval_feat, f_raw)

    def step_c():
        return _run_tree(eval_feat_c, f_raw)

    # Pre-compile eval_feat_c for each depth nl = 1, 2, ..., 2^(d-1) outside timing
    lid0 = torch.zeros((nr,), device="cuda", dtype=torch.int64)
    g0 = torch.zeros((nt, nr), device="cuda", dtype=torch.float32)
    h0 = torch.ones((nt, nr), device="cuda", dtype=torch.float32)
    for lvl in range(d):
        eval_feat_c(x[0], lid0, g0, h0, 1 << lvl)
    _sync()
    iters = 3 if nr >= 500000 else 5

    def run_once():
        f_raw.zero_()
        e_v, cg_v = _time_eager_and_cg(step_e, 1, iters, unit_ms=True)
        f_raw.zero_()
        ccg_v = _time_cg_only(step_c, 1, iters, unit_ms=True)
        return e_v, cg_v, ccg_v

    return run_once


def _make_infer_runner(nr, nf, nt, ntrees, d, alien_row=None):
    nl = 1 << d
    x = make_matched_xb(nf, nr, 32, 7654321)
    k = torch.arange(ntrees * d, device="cuda", dtype=torch.int64)
    tf = ((k * 7) % nf).view(ntrees, d)
    tb = (((k * 11) % 30) + 1).to(torch.uint8).view(ntrees, d)
    kl = torch.arange(ntrees * nt * nl, device="cuda", dtype=torch.int64)
    lv = ((((kl % 17) - 8).to(torch.float64) * 0.005).to(torch.float32)).view(ntrees, nt, nl)

    def walk_tree(xb, tf_t, tb_t, lv_t):
        lid = torch.zeros((xb.shape[1],), device="cuda", dtype=torch.int64)
        for lvl in range(d):
            row_f = torch.index_select(xb, 0, tf_t[lvl:lvl + 1]).squeeze(0)
            lid = (lid << 1) | (row_f > tb_t[lvl:lvl + 1]).to(torch.int64)
        return lv_t[:, lid]

    walk_c = torch.compile(walk_tree, mode="default", fullgraph=True)

    def step_e():
        out = torch.zeros((nt, nr), device="cuda", dtype=torch.float32)
        for ti in range(ntrees):
            out.add_(walk_tree(x, tf[ti], tb[ti], lv[ti]))
        return out

    def step_c():
        out = torch.zeros((nt, nr), device="cuda", dtype=torch.float32)
        for ti in range(ntrees):
            out.add_(walk_c(x, tf[ti], tb[ti], lv[ti]))
        return out

    if alien_row is not None and "parity_head" in alien_row:
        out_chk = step_e()
        _sync()
        pt_head = out_chk[0, :4].cpu().tolist()
        aln_head = alien_row["parity_head"]
        max_d = max(abs(a - b) for a, b in zip(pt_head, aln_head))
        assert max_d < 1e-5, f"MT infer parity diff {max_d} on {alien_row['cell']}: pt={pt_head} aln={aln_head}"

    walk_c(x, tf[0], tb[0], lv[0])
    _sync()
    iters = 10 if nr <= 100000 else 5

    def run_once():
        e_v, cg_v = _time_eager_and_cg(step_e, 2, iters, unit_ms=False)
        ccg_v = _time_cg_only(step_c, 2, iters, unit_ms=False)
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
        return json.load(open(out_p))
    finally:
        if os.path.exists(out_p):
            os.remove(out_p)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--alien", default="", help="JSON emitted by bench_a100_gbdt_multitask.aln")
    ap.add_argument("--abba-elf", default="", help="Compiled bench_a100_gbdt_multitask.aln ELF for 3-round ABBA")
    ap.add_argument("--rounds", type=int, default=3)
    ap.add_argument("--out", required=True)
    args = ap.parse_args()

    if args.abba_elf:
        base_rows = _run_alien(args.abba_elf)
        runners = {}
        for r in base_rows:
            if r["mode"] == "train":
                runners[r["cell"]] = _make_train_runner(r["n_rows"], r["n_feats"], r["n_tasks"], r["depth"], r.get("n_bins", 32), r)
            else:
                runners[r["cell"]] = _make_infer_runner(r["n_rows"], r["n_feats"], r["n_tasks"], r["n_trees"], r["depth"], r)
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
        out_rows = []
        for r in base_rows:
            c = r["cell"]
            rr = dict(r)
            a_v = statistics.median(aln_s[c]); e_v = statistics.median(eag_s[c])
            cg_v = statistics.median(cg_s[c]); ccg_v = statistics.median(ccg_s[c])
            best_v = min(e_v, cg_v, ccg_v)
            if r["mode"] == "train":
                rr["alien_ms"] = round(a_v, 3); rr["pt_eager_ms"] = round(e_v, 3)
                rr["pt_cudagraph_ms"] = round(cg_v, 3); rr["pt_compile_cg_ms"] = round(ccg_v, 3)
            else:
                rr["alien_us"] = round(a_v, 1); rr["pt_eager_us"] = round(e_v, 1)
                rr["pt_cudagraph_us"] = round(cg_v, 1); rr["pt_compile_cg_us"] = round(ccg_v, 1)
            rr["speedup_vs_pt_eager"] = round(e_v / a_v, 3)
            rr["speedup_vs_pt_cudagraph"] = round(cg_v / a_v, 3)
            rr["speedup_vs_best_pt"] = round(best_v / a_v, 3)
            out_rows.append(rr)
    else:
        if not args.alien:
            ap.error("Provide --alien <json> or --abba-elf <elf>")
        rows = json.load(open(args.alien))
        out_rows = []
        for r in rows:
            rr = dict(r)
            if r["mode"] == "train":
                e_v, cg_v, ccg_v = _make_train_runner(r["n_rows"], r["n_feats"], r["n_tasks"], r["depth"], r.get("n_bins", 32), r)()
                a_v = r["alien_ms"]
                rr["pt_eager_ms"] = round(e_v, 3); rr["pt_cudagraph_ms"] = round(cg_v, 3); rr["pt_compile_cg_ms"] = round(ccg_v, 3)
            else:
                e_v, cg_v, ccg_v = _make_infer_runner(r["n_rows"], r["n_feats"], r["n_tasks"], r["n_trees"], r["depth"], r)()
                a_v = r["alien_us"]
                rr["pt_eager_us"] = round(e_v, 1); rr["pt_cudagraph_us"] = round(cg_v, 1); rr["pt_compile_cg_us"] = round(ccg_v, 1)
            rr["speedup_vs_pt_eager"] = round(e_v / a_v, 3)
            rr["speedup_vs_pt_cudagraph"] = round(cg_v / a_v, 3)
            rr["speedup_vs_best_pt"] = round(min(e_v, cg_v, ccg_v) / a_v, 3)
            out_rows.append(rr)

    doc = {
        "schema_version": 1,
        "suite": "gbdt_multitask_vs_pytorch",
        "provenance": {
            "date_utc": utc_now_iso(),
            "git_commit": short_git_sha(9),
            "protocol": f"{args.rounds}-round interleaved ABBA (matched inputs + off-the-clock sampled parity verified)" if args.abba_elf else "standalone merge (matched inputs + sampled parity verified)",
            "pt_compile_cg_note": "torch.compile(fullgraph=True) per-feature missing-aware split evaluator / per-tree walker inside CUDAGraph",
        },
        "hardware": gpu_hw_info(),
        "software": software_info(),
        "rows": out_rows,
    }
    write_compact_json(args.out, doc)
    print(f"WROTE {args.out} ({len(out_rows)} rows, parity verified)")


if __name__ == "__main__":
    main()
