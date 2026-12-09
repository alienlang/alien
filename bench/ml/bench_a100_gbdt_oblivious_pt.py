"""PyTorch 2.8 GPU Oblivious GBDT baseline (Eager + Manual CUDAGraph) on A100-40GB.

Matches the exact 7 cells of bench_a100_gbdt_oblivious.aln:
  - Training: 1 complete depth-6 oblivious tree (BCE grad/hess + 6 levels of
    scatter_add_ histogram build + cumsum Newton split gain + argmax + leaf_id advance
    + final leaf Newton values + prediction margin update).
  - Inference: 100-tree depth-6 branchless oblivious scoring over [F, N] u8 features.
"""
import time
import torch

def bench_train_cell(name, n, nf, nb, dep, warmup, iters):
    device = "cuda"
    qmat = torch.randint(0, nb, (nf, n), device=device, dtype=torch.uint8)
    preds = torch.full((n,), -1.5, device=device, dtype=torch.float32)
    labels = torch.full((n,), 0.2, device=device, dtype=torch.float32)
    weights = torch.full((n,), 1.0, device=device, dtype=torch.float32)
    l2, lr, minh = 2.0, 0.1, 1.0
    nl_fin = 1 << dep
    # Preallocate work buffers so Manual CUDAGraph captures cleanly with zero allocations.
    feat_offsets = (torch.arange(nf, device=device, dtype=torch.int64) * (1 << (dep - 1)) * nb).unsqueeze(1)

    def step():
        z = preds.clamp(-20.0, 20.0)
        p = torch.sigmoid(z)
        g = weights * (p - labels)
        h = weights * (p * (1.0 - p)).clamp(min=1e-6)
        lf = torch.zeros(n, device=device, dtype=torch.int64)
        for lvl in range(dep):
            nl = 1 << lvl
            hist_g = torch.zeros(nf, nl * nb, device=device, dtype=torch.float32)
            hist_h = torch.zeros(nf, nl * nb, device=device, dtype=torch.float32)
            base_lf = lf * nb
            # Process features in chunks to avoid OOM at N=5M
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
            dg = torch.where(valid, (gl * gl) / (hl + l2) + (gr * gr) / (hr + l2) - base_s, torch.zeros_like(gl))
            gains = dg.sum(dim=1)  # [nf, nb-1]
            flat_idx = gains.view(-1).argmax()
            bf = flat_idx // (nb - 1)
            bb = flat_idx % (nb - 1)
            col_v = torch.index_select(qmat, 0, bf.view(1)).squeeze(0).to(torch.int64)
            lf = (lf << 1) | (col_v > bb).to(torch.int64)
        lg_fin = torch.zeros(nl_fin, device=device, dtype=torch.float32).scatter_add_(0, lf, g)
        lh_fin = torch.zeros(nl_fin, device=device, dtype=torch.float32).scatter_add_(0, lf, h)
        lvals = torch.where((lh_fin > 0) & (lh_fin >= minh), -lr * lg_fin / (lh_fin + l2), torch.zeros_like(lg_fin))
        preds.add_(lvals[lf])
        return lvals

    for _ in range(warmup): step()
    torch.cuda.synchronize()
    t0 = time.perf_counter()
    for _ in range(iters): step()
    torch.cuda.synchronize()
    eager_us = (time.perf_counter() - t0) * 1e6 / iters

    # Manual CUDAGraph
    s = torch.cuda.Stream()
    with torch.cuda.stream(s):
        for _ in range(2): step()
    torch.cuda.current_stream().wait_stream(s)
    g_cg = torch.cuda.CUDAGraph()
    with torch.cuda.graph(g_cg):
        _out = step()
    for _ in range(warmup): g_cg.replay()
    torch.cuda.synchronize()
    t0 = time.perf_counter()
    for _ in range(iters): g_cg.replay()
    torch.cuda.synchronize()
    cg_us = (time.perf_counter() - t0) * 1e6 / iters
    print(f"PT_GBDT {name} mode=train_tree eager_us={eager_us:.1f} cg_us={cg_us:.1f}")
    del qmat, preds, labels, weights, g_cg
    torch.cuda.empty_cache()

def bench_infer_cell(name, n, nf, ntrees, dep, warmup, iters):
    device = "cuda"
    nl = 1 << dep
    qmat = torch.randint(0, 32, (nf, n), device=device, dtype=torch.uint8)
    tf = torch.full((ntrees, dep), 3, device=device, dtype=torch.int64)
    tb = torch.full((ntrees, dep), 15, device=device, dtype=torch.uint8)
    tl = torch.full((ntrees, nl), 0.01, device=device, dtype=torch.float32)

    def step():
        acc = torch.zeros(n, device=device, dtype=torch.float32)
        for t in range(ntrees):
            idx = torch.zeros(n, device=device, dtype=torch.int64)
            for d in range(dep):
                col_v = torch.index_select(qmat, 0, tf[t, d].view(1)).squeeze(0)
                idx = (idx << 1) | (col_v > tb[t, d]).to(torch.int64)
            acc.add_(tl[t][idx])
        return acc

    for _ in range(warmup): step()
    torch.cuda.synchronize()
    t0 = time.perf_counter()
    for _ in range(iters): step()
    torch.cuda.synchronize()
    eager_us = (time.perf_counter() - t0) * 1e6 / iters

    s = torch.cuda.Stream()
    with torch.cuda.stream(s):
        for _ in range(2): step()
    torch.cuda.current_stream().wait_stream(s)
    g_cg = torch.cuda.CUDAGraph()
    with torch.cuda.graph(g_cg):
        _out = step()
    for _ in range(warmup): g_cg.replay()
    torch.cuda.synchronize()
    t0 = time.perf_counter()
    for _ in range(iters): g_cg.replay()
    torch.cuda.synchronize()
    cg_us = (time.perf_counter() - t0) * 1e6 / iters
    print(f"PT_GBDT {name} mode=infer_100t eager_us={eager_us:.1f} cg_us={cg_us:.1f}")
    del qmat, tf, tb, tl, g_cg
    torch.cuda.empty_cache()

if __name__ == "__main__":
    bench_train_cell("train_n100k_f128_b32_d6",  100000, 128, 32, 6, 3, 10)
    bench_train_cell("train_n500k_f128_b32_d6",  500000, 128, 32, 6, 2,  5)
    bench_train_cell("train_n1m_f128_b32_d6",   1000000, 128, 32, 6, 2,  5)
    bench_train_cell("train_n5m_f128_b32_d6",   5000000, 128, 32, 6, 1,  3)
    bench_train_cell("train_n1m_f128_b64_d6",   1000000, 128, 64, 6, 2,  5)
    bench_infer_cell("infer_n100k_f128_t100_d6",  100000, 128, 100, 6, 3, 15)
    bench_infer_cell("infer_n1m_f128_t100_d6",   1000000, 128, 100, 6, 2,  8)
