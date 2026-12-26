#!/usr/bin/env python3
"""PyTorch GPU Oblivious GBDT baseline (Eager + Manual CUDAGraph + torch.compile+CUDAGraph).

Matches the exact 7 cells and deterministic inputs of bench_a100_gbdt_oblivious.aln:
  - Identical GPU-generated qmat[F, N] via (i * 2654435761) & (nb - 1) hash
  - Training: 1 complete depth-6 oblivious tree on deterministic 6-feature signal labels
    (unique, tie-free splits at every depth) + BCE grad/hess + 6 levels of scatter_add_
    histogram build + cumsum Newton split gain + argmax + leaf_id advance + final leaf
    Newton values + prediction margin update, resetting preds between arms
  - Inference: full-vectorized 100-tree depth-6 branchless oblivious scoring (all 100 trees
    at once, chunk_t=ntrees) on non-constant per-tree features, thresholds, and leaf values.
"""
import argparse
import sys
from pathlib import Path
import torch

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from _bench_common import (
    gpu_hw_info,
    software_info,
    time_eager_cg_and_compile,
    utc_now_iso,
    write_compact_json,
)

torch.backends.cuda.matmul.allow_tf32 = False
torch.backends.cudnn.allow_tf32 = False

TRAIN_CELLS = [
    ("gbdt_train_n100k_f128_b32_d6", 100000, 128, 32, 6, 3, 10),
    ("gbdt_train_n500k_f128_b32_d6", 500000, 128, 32, 6, 2, 5),
    ("gbdt_train_n1m_f128_b32_d6", 1000000, 128, 32, 6, 2, 5),
    ("gbdt_train_n5m_f128_b32_d6", 5000000, 128, 32, 6, 1, 3),
    ("gbdt_train_n1m_f128_b64_d6", 1000000, 128, 64, 6, 2, 5),
]
INFER_CELLS = [
    ("gbdt_infer_n100k_f128_t100_d6", 100000, 128, 100, 6, 3, 15),
    ("gbdt_infer_n1m_f128_t100_d6", 1000000, 128, 100, 6, 2, 8),
]


def make_deterministic_qmat(nf: int, n: int, nb: int, device: str = "cuda") -> torch.Tensor:
    """Bit-identical to bench_a100_gbdt_oblivious.aln:fill-qmat-ptx."""
    nw = (n + 3) // 4
    tot = nf * nw
    idx = torch.arange(tot, device=device, dtype=torch.int64)
    h = (idx * 2654435761) & 0xFFFFFFFF
    m = nb - 1
    b0 = (h & m).to(torch.uint8)
    b1 = ((h >> 8) & m).to(torch.uint8)
    b2 = ((h >> 16) & m).to(torch.uint8)
    b3 = ((h >> 24) & m).to(torch.uint8)
    return torch.stack((b0, b1, b2, b3), dim=-1).view(nf, nw * 4)[:, :n].contiguous()


def make_signal_labels(qmat: torch.Tensor) -> torch.Tensor:
    """Bit-identical to bench_a100_gbdt_oblivious.aln:fill-labels-ptx (6 tie-free splits)."""
    acc = torch.full((qmat.shape[1],), 0.05, device=qmat.device, dtype=torch.float32)
    for feat, thr, w in ((3, 15, 0.28), (7, 13, 0.22), (11, 17, 0.17), (19, 11, 0.13), (23, 19, 0.09), (29, 9, 0.05)):
        acc = acc + (qmat[feat] > thr).to(torch.float32) * w
    return acc


def _load_bin(path: Path, dtype: torch.dtype, shape) -> torch.Tensor:
    raw = path.read_bytes()
    return torch.frombuffer(bytearray(raw), dtype=dtype).clone().view(*shape).cuda()


def bench_train_cell(name, n, nf, nb, dep, warmup, iters, compile_modes, parity_dir=""):
    device = "cuda"
    qmat = make_deterministic_qmat(nf, n, nb, device=device)
    preds = torch.full((n,), -1.5, device=device, dtype=torch.float32)
    labels = make_signal_labels(qmat)
    weights = torch.full((n,), 1.0, device=device, dtype=torch.float32)
    l2, lr, minh = 2.0, 0.1, 1.0
    nl_fin = 1 << dep

    def reset_state():
        preds.fill_(-1.5)

    def step_detail():
        z = preds.clamp(-20.0, 20.0)
        p = torch.sigmoid(z)
        g = weights * (p - labels)
        h = weights * (p * (1.0 - p)).clamp(min=1e-6)
        lf = torch.zeros(n, device=device, dtype=torch.int64)
        feats_out = []
        bins_out = []
        for lvl in range(dep):
            nl = 1 << lvl
            hist_g = torch.zeros(nf, nl * nb, device=device, dtype=torch.float32)
            hist_h = torch.zeros(nf, nl * nb, device=device, dtype=torch.float32)
            base_lf = lf * nb
            chunk = 16 if n >= 1000000 else 32
            for f0 in range(0, nf, chunk):
                f1 = min(f0 + chunk, nf)
                idx = qmat[f0:f1].to(torch.int64) + base_lf.unsqueeze(0)
                hist_g[f0:f1].scatter_add_(1, idx, g.unsqueeze(0).expand(f1 - f0, n))
                hist_h[f0:f1].scatter_add_(1, idx, h.unsqueeze(0).expand(f1 - f0, n))
            hg = hist_g.view(nf, nl, nb)
            hh = hist_h.view(nf, nl, nb)
            gl = hg.cumsum(dim=2)[:, :, :-1]
            hl = hh.cumsum(dim=2)[:, :, :-1]
            lg = hg.sum(dim=2, keepdim=True)
            lh = hh.sum(dim=2, keepdim=True)
            gr = lg - gl
            hr = lh - hl
            valid = (hl >= minh) & (hr >= minh)
            base_s = (lg * lg) / (lh + l2)
            dg = torch.where(
                valid,
                (gl * gl) / (hl + l2) + (gr * gr) / (hr + l2) - base_s,
                torch.zeros_like(gl),
            )
            gains = dg.sum(dim=1)
            flat_idx = gains.view(-1).argmax()
            bf = flat_idx // (nb - 1)
            bb = flat_idx % (nb - 1)
            feats_out.append(bf)
            bins_out.append(bb)
            col_v = torch.index_select(qmat, 0, bf.view(1)).squeeze(0).to(torch.int64)
            lf = (lf << 1) | (col_v > bb).to(torch.int64)
        lg_fin = torch.zeros(nl_fin, device=device, dtype=torch.float32).scatter_add_(0, lf, g)
        lh_fin = torch.zeros(nl_fin, device=device, dtype=torch.float32).scatter_add_(0, lf, h)
        lvals = torch.where(
            (lh_fin > 0) & (lh_fin >= minh),
            -lr * lg_fin / (lh_fin + l2),
            torch.zeros_like(lg_fin),
        )
        preds.add_(lvals[lf])
        return lvals, feats_out, bins_out

    def step():
        return step_detail()[0]

    parity = {}
    if parity_dir:
        pdir = Path(parity_dir)
        short = name.replace("gbdt_", "", 1)
        p_leaves = pdir / f"{short}_leaves.bin"
        if p_leaves.exists():
            with torch.no_grad():
                reset_state()
                lvals, feats_out, bins_out = step_detail()
                torch.cuda.synchronize()
            a_leaves = _load_bin(p_leaves, torch.float32, (nl_fin,))
            a_preds = _load_bin(pdir / f"{short}_preds.bin", torch.float32, (n,))
            a_feats = _load_bin(pdir / f"{short}_feats.bin", torch.int32, (dep,))
            a_bins = _load_bin(pdir / f"{short}_bins.bin", torch.int32, (dep,))
            pt_feats = torch.stack(feats_out).to(torch.int32)
            pt_bins = torch.stack(bins_out).to(torch.int32)
            parity["leaves_max_abs"] = round(float((a_leaves - lvals).abs().max().item()), 6)
            parity["preds_max_abs"] = round(float((a_preds - preds).abs().max().item()), 6)
            parity["feats_exact"] = bool(torch.equal(a_feats, pt_feats))
            parity["bins_exact"] = bool(torch.equal(a_bins, pt_bins))
            print(f"PARITY_GBDT {name} {parity}", flush=True)

    with torch.no_grad():
        eager_us, cg_us, compile_cg_us, compile_mode, mode_details = time_eager_cg_and_compile(
            step,
            warmup=warmup,
            iters=iters,
            prewarm_stream=True,
            prewarm_steps=2,
            compile_modes=compile_modes,
            compile_warmup_runs=2,
            reset_fn=reset_state,
            return_details=True,
        )
    print(
        f"PT_GBDT {name} mode=train_tree eager_us={eager_us:.3f} cg_us={cg_us:.3f} "
        f"compile_cg_us={compile_cg_us:.3f} compile_mode={compile_mode}",
        flush=True,
    )
    row = {
        "cell": name,
        "mode": "train_tree",
        "n_rows": n,
        "n_feats": nf,
        "n_bins": nb,
        "depth": dep,
        "pt_eager_us": round(eager_us, 3),
        "pt_cudagraph_us": round(cg_us, 3),
        "pt_compile_cg_us": round(compile_cg_us, 3),
        "pt_compile_mode": compile_mode,
        "pt_compile_mode_details": mode_details,
        "pt_best_us": round(min(eager_us, cg_us, compile_cg_us), 3),
    }
    if parity:
        row["parity"] = parity
    return row


def bench_infer_cell(name, n, nf, ntrees, dep, warmup, iters, compile_modes, parity_dir=""):
    device = "cuda"
    nl = 1 << dep
    qmat = make_deterministic_qmat(nf, n, 32, device=device)
    t_idx = torch.arange(ntrees, device=device, dtype=torch.int64).unsqueeze(1)
    d_idx = torch.arange(dep, device=device, dtype=torch.int64).unsqueeze(0)
    l_idx = torch.arange(nl, device=device, dtype=torch.int64).unsqueeze(0)
    tf = ((t_idx * 17 + d_idx * 13) % nf).contiguous()
    tb = (1 + ((t_idx * 7 + d_idx * 11) % 30)).to(torch.uint8).contiguous()
    tl = (0.01 * (((t_idx * 37 + l_idx * 13) % 31) - 15).to(torch.float32)).contiguous()
    # Unchunked full-vectorized 100-tree scoring (all trees at once, fastest PyTorch formulation).
    bit_shifts = torch.arange(dep - 1, -1, -1, device=device, dtype=torch.int64).view(1, dep, 1)
    flat_feats = tf.reshape(-1)
    tb_exp = tb.unsqueeze(-1)

    def step():
        vals = qmat.index_select(0, flat_feats).view(ntrees, dep, n)
        bits = (vals > tb_exp).to(torch.int64)
        leaf_idx = (bits << bit_shifts).sum(dim=1)
        return tl.gather(1, leaf_idx).sum(dim=0)

    parity = {}
    if parity_dir:
        pdir = Path(parity_dir)
        short = name.replace("gbdt_", "", 1)
        p_sc = pdir / f"{short}_scores.bin"
        if p_sc.exists():
            with torch.no_grad():
                out = step()
                torch.cuda.synchronize()
            a_sc = _load_bin(p_sc, torch.float32, (n,))
            parity["scores_max_abs"] = round(float((a_sc - out).abs().max().item()), 6)
            print(f"PARITY_GBDT {name} {parity}", flush=True)

    with torch.no_grad():
        eager_us, cg_us, compile_cg_us, compile_mode, mode_details = time_eager_cg_and_compile(
            step,
            warmup=warmup,
            iters=iters,
            prewarm_stream=True,
            prewarm_steps=2,
            compile_modes=compile_modes,
            compile_warmup_runs=2,
            return_details=True,
        )
    print(
        f"PT_GBDT {name} mode=infer_100t eager_us={eager_us:.3f} cg_us={cg_us:.3f} "
        f"compile_cg_us={compile_cg_us:.3f} compile_mode={compile_mode}",
        flush=True,
    )
    row = {
        "cell": name,
        "mode": "infer_100t",
        "n_rows": n,
        "n_feats": nf,
        "n_trees": ntrees,
        "depth": dep,
        "pt_eager_us": round(eager_us, 3),
        "pt_cudagraph_us": round(cg_us, 3),
        "pt_compile_cg_us": round(compile_cg_us, 3),
        "pt_compile_mode": compile_mode,
        "pt_compile_mode_details": mode_details,
        "pt_best_us": round(min(eager_us, cg_us, compile_cg_us), 3),
    }
    if parity:
        row["parity"] = parity
    return row


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--json-out", default="")
    ap.add_argument("--parity-dir", default="")
    ap.add_argument("--compile-modes", default="default")
    args = ap.parse_args()
    compile_modes = tuple(m.strip() for m in args.compile_modes.split(",") if m.strip())
    if not compile_modes:
        raise SystemExit("--compile-modes must specify at least one mode")
    rows = []
    for c in TRAIN_CELLS:
        rows.append(bench_train_cell(*c, compile_modes, parity_dir=args.parity_dir))
        torch.cuda.empty_cache()
    for c in INFER_CELLS:
        rows.append(bench_infer_cell(*c, compile_modes, parity_dir=args.parity_dir))
        torch.cuda.empty_cache()
    if args.json_out:
        doc = {
            "suite": "gbdt_oblivious_pt",
            "date_utc": utc_now_iso(),
            "hardware": gpu_hw_info(),
            "software": software_info(),
            "tf32_enabled": False,
            "rows": rows,
        }
        write_compact_json(args.json_out, doc)


if __name__ == "__main__":
    main()
