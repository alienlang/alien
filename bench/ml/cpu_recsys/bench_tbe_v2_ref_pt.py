#!/usr/bin/env python3
"""Open-source PyTorch 2.5.1 CPU baseline for TBE v2 and 26-table DLRM benchmarks.

Matches the exact shapes, power-law index distribution, pooling factors, fan-in
initialization, and thread counts used by bench/ml/cpu_recsys/bench_tbe_v2.aln.
"""

import argparse
import math
import statistics
import time
import numpy as np
import torch
import torch.nn as nn
import torch.nn.functional as F


def percentile(sorted_vals, pct):
    n = len(sorted_vals)
    if n == 0:
        return 0.0
    idx = (n - 1) * pct / 100.0
    lo = int(idx)
    hi = min(lo + 1, n - 1)
    frac = idx - lo
    return sorted_vals[lo] * (1.0 - frac) + sorted_vals[hi] * frac


def stats_ms(times_ms):
    s = sorted(times_ms)
    return statistics.median(s), percentile(s, 10.0), percentile(s, 90.0)


def make_powerlaw_indices(num_tables, batch, pool_factor, vocab, seed=42):
    """Exact same 30% hot (top 0.5%) / 30% warm (top 10%) / 40% cold tail distribution as bench_tbe_v2.aln."""
    rng = np.random.default_rng(seed)
    n = batch * pool_factor
    hot_cap = max(min(vocab, 8), vocab // 200)
    mid_cap = max(min(vocab, 32), vocab // 10)
    per_table = []
    for _ in range(num_tables):
        u = rng.integers(0, 100, size=n)
        raw = rng.integers(0, vocab, size=n, dtype=np.int64)
        idx = np.where(u < 30, raw % hot_cap, np.where(u < 60, raw % mid_cap, raw))
        off = torch.arange(0, n, pool_factor, dtype=torch.int64)
        per_table.append((torch.from_numpy(idx), off))
    return per_table


class OpenSourceDLRM(nn.Module):
    """Standard open-source DLRM (nn.EmbeddingBag per table + bmm upper-tri dot interaction)."""

    def __init__(self, num_dense, emb_dim, num_tables, vocab, dense_layers, over_layers, sparse_grad=True):
        super().__init__()
        self.num_tables = num_tables
        self.emb_dim = emb_dim
        self.embs = nn.ModuleList(
            [nn.EmbeddingBag(vocab, emb_dim, mode="sum", sparse=sparse_grad) for _ in range(num_tables)]
        )
        std = 1.0 / math.sqrt(vocab)
        with torch.no_grad():
            for e in self.embs:
                e.weight.normal_(0.0, std)

        d_mods = []
        in_d = num_dense
        for w in dense_layers:
            d_mods.append(nn.Linear(in_d, w))
            d_mods.append(nn.ReLU())
            in_d = w
        self.bottom_mlp = nn.Sequential(*d_mods)

        m = num_tables + 1
        triu_i, triu_j = torch.triu_indices(m, m, offset=1)
        self.register_buffer("triu_i", triu_i)
        self.register_buffer("triu_j", triu_j)

        over_in = emb_dim + (num_tables * (num_tables + 1)) // 2
        o_mods = []
        in_o = over_in
        for idx, w in enumerate(over_layers):
            o_mods.append(nn.Linear(in_o, w))
            if idx + 1 < len(over_layers):
                o_mods.append(nn.ReLU())
            in_o = w
        self.over_mlp = nn.Sequential(*o_mods)

    def forward(self, dense_x, table_inputs):
        dense_emb = self.bottom_mlp(dense_x)
        sparse_list = [emb(idx, off) for emb, (idx, off) in zip(self.embs, table_inputs)]
        combined = torch.cat([dense_emb.unsqueeze(1), torch.stack(sparse_list, dim=1)], dim=1)
        dots = torch.bmm(combined, combined.transpose(1, 2))
        picked = dots[:, self.triu_i, self.triu_j]
        inter = torch.cat([dense_emb, picked], dim=1)
        return self.over_mlp(inter)


def bench_large_emb(threads, reps, warmup, num_tables=26, vocab=1_300_000, dim=64, batch=256, pf=40):
    torch.set_num_threads(threads)
    total_gb = num_tables * vocab * dim * 4 / (1000**3)
    embs = nn.ModuleList([nn.EmbeddingBag(vocab, dim, mode="sum", sparse=True) for _ in range(num_tables)])
    with torch.no_grad():
        for e in embs:
            e.weight.fill_(0.0125)
    inputs = make_powerlaw_indices(num_tables, batch, pf, vocab, seed=101)

    times_fwd = []
    with torch.no_grad():
        for i in range(warmup + reps):
            t0 = time.perf_counter()
            outs = [e(idx, off) for e, (idx, off) in zip(embs, inputs)]
            y = torch.stack(outs, dim=1)
            t1 = time.perf_counter()
            if i >= warmup:
                times_fwd.append((t1 - t0) * 1000.0)
    med, p10, p90 = stats_ms(times_fwd)
    print(
        f"PT_LARGE_EMB_FWD tables={num_tables} rows={vocab} dim={dim} gb={total_gb:.2f} "
        f"B={batch} pf={pf} threads={threads} median_ms={med:.3f} p10_ms={p10:.3f} p90_ms={p90:.3f} "
        f"chk={float(y[0, 0, 0]):.5f}"
    )


def bench_dlrm(threads, reps, warmup, batch, num_tables=26, vocab=4096, dim=64, pf=20):
    torch.set_num_threads(threads)
    model = OpenSourceDLRM(
        num_dense=13,
        emb_dim=dim,
        num_tables=num_tables,
        vocab=vocab,
        dense_layers=[256, 128, dim],
        over_layers=[256, 128, 1],
        sparse_grad=True,
    )
    dense_x = torch.randn(batch, 13, dtype=torch.float32)
    labels = torch.ones((batch, 1), dtype=torch.float32)
    inputs = make_powerlaw_indices(num_tables, batch, pf, vocab, seed=202 + batch)

    # Inference
    times_inf = []
    with torch.no_grad():
        for i in range(warmup + reps):
            t0 = time.perf_counter()
            logits = model(dense_x, inputs)
            t1 = time.perf_counter()
            if i >= warmup:
                times_inf.append((t1 - t0) * 1000.0)
    med_i, p10_i, p90_i = stats_ms(times_inf)
    print(
        f"PT_DLRM_INFER B={batch} T={num_tables} D={dim} pf={pf} threads={threads} "
        f"median_ms={med_i:.3f} p10_ms={p10_i:.3f} p90_ms={p90_i:.3f} chk={float(logits[0, 0]):.5f}"
    )

    # Train step (sparse Adagrad on embeddings + SGD on dense MLPs)
    sparse_opt = torch.optim.Adagrad(model.embs.parameters(), lr=0.01)
    dense_params = list(model.bottom_mlp.parameters()) + list(model.over_mlp.parameters())
    dense_opt = torch.optim.SGD(dense_params, lr=0.01)
    times_tr = []
    for i in range(warmup + reps):
        t0 = time.perf_counter()
        sparse_opt.zero_grad(set_to_none=True)
        dense_opt.zero_grad(set_to_none=True)
        logits = model(dense_x, inputs)
        loss = F.binary_cross_entropy_with_logits(logits, labels)
        loss.backward()
        sparse_opt.step()
        dense_opt.step()
        t1 = time.perf_counter()
        if i >= warmup:
            times_tr.append((t1 - t0) * 1000.0)
    med_t, p10_t, p90_t = stats_ms(times_tr)
    print(
        f"PT_DLRM_TRAIN B={batch} T={num_tables} D={dim} pf={pf} threads={threads} "
        f"median_ms={med_t:.3f} p10_ms={p10_t:.3f} p90_ms={p90_t:.3f} loss={float(loss):.5f}"
    )


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--threads", type=int, default=8)
    ap.add_argument("--reps", type=int, default=9)
    ap.add_argument("--warmup", type=int, default=3)
    ap.add_argument("--skip-large", action="store_true")
    args = ap.parse_args()

    if not args.skip_large:
        bench_large_emb(args.threads, args.reps, args.warmup)
    for b in (20, 256, 2048):
        bench_dlrm(args.threads, args.reps, args.warmup, b)


if __name__ == "__main__":
    main()
