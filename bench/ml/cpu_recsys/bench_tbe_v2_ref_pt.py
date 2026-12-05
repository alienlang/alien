#!/usr/bin/env python3
"""Open-source PyTorch 2.5.1 CPU baseline for TBE v2 and 26-table DLRM benchmarks.

Supports two modes:
  1. --worker <sock_path> --threads <N>: AF_UNIX server driven directly from the
     interleaved loop in bench/ml/cpu_recsys/bench_tbe_v2.aln with identical
     binary weights, identical Zipf indices, matched threads, and live parity dumps.
  2. Standalone CLI mode (default): runs independent reference timings.
"""

import argparse
import gc
import math
import os
import socket
import statistics
import sys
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
    """Power-law index distribution (30% hot / 30% warm / 40% cold) for standalone mode."""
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


def run_worker(sock_path, threads):
    torch.set_num_threads(threads)
    try:
        torch.set_num_interop_threads(1)
    except RuntimeError:
        pass

    if os.path.exists(sock_path):
        os.unlink(sock_path)
    srv = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
    srv.bind(sock_path)
    srv.listen(1)
    print(f"READY {sock_path}", flush=True)

    conn, _ = srv.accept()
    rfile = conn.makefile("r", encoding="utf-8")
    wfile = conn.makefile("w", encoding="utf-8")

    state = {
        "large_embs": None,
        "large_inputs": None,
        "large_last_y": None,
        "dlrm_model": None,
        "dlrm_dx": None,
        "dlrm_lbl": None,
        "dlrm_inputs": None,
        "dlrm_sparse_opt": None,
        "dlrm_dense_opt": None,
        "dlrm_last_logits": None,
    }

    def send(msg):
        wfile.write(msg + "\n")
        wfile.flush()

    try:
        for raw_line in rfile:
            line = raw_line.strip()
            if not line:
                continue
            toks = line.split()
            cmd = toks[0]
            try:
                if cmd == "PING":
                    send("OK PONG")
                elif cmd == "SHUTDOWN":
                    send("OK BYE")
                    break
                elif cmd == "LOAD_LARGE":
                    # LOAD_LARGE <dir> <T> <vocab> <D> <B> <pf> <pat_rows>
                    dpath = toks[1]
                    num_tables = int(toks[2])
                    vocab = int(toks[3])
                    dim = int(toks[4])
                    batch = int(toks[5])
                    pf = int(toks[6])
                    pat_rows = int(toks[7])
                    pat = np.fromfile(os.path.join(dpath, "large_pat.f32"), dtype=np.float32).reshape(pat_rows, dim)
                    if vocab % pat_rows != 0:
                        send(f"ERR vocab {vocab} not divisible by pat_rows {pat_rows}")
                        continue
                    reps_per_tbl = vocab // pat_rows
                    pat_t = torch.from_numpy(pat)
                    embs = nn.ModuleList([nn.EmbeddingBag(vocab, dim, mode="sum", sparse=True) for _ in range(num_tables)])
                    with torch.no_grad():
                        tbl_tile = pat_t.repeat(reps_per_tbl, 1)
                        for t_idx in range(num_tables):
                            embs[t_idx].weight.copy_(tbl_tile)
                        del tbl_tile
                    gc.collect()
                    all_idx = np.fromfile(os.path.join(dpath, "large_idx.i64"), dtype=np.int64)
                    per_tbl = batch * pf
                    off = torch.arange(0, per_tbl, pf, dtype=torch.int64)
                    inputs = []
                    for t_idx in range(num_tables):
                        sl = torch.from_numpy(all_idx[t_idx * per_tbl : (t_idx + 1) * per_tbl].copy())
                        inputs.append((sl, off))
                    state["large_embs"] = embs
                    state["large_inputs"] = inputs
                    state["large_last_y"] = None
                    send("OK LOADED")
                elif cmd == "RUN_LARGE_FWD":
                    embs = state["large_embs"]
                    inputs = state["large_inputs"]
                    with torch.no_grad():
                        t0 = time.perf_counter()
                        outs = [e(idx, off) for e, (idx, off) in zip(embs, inputs)]
                        y = torch.stack(outs, dim=1)
                        t1 = time.perf_counter()
                    state["large_last_y"] = y
                    send(f"OK {(t1 - t0) * 1000.0:.6f}")
                elif cmd == "DUMP_LARGE_FWD":
                    out_path = toks[1]
                    y = state["large_last_y"].contiguous().numpy().astype(np.float32, copy=False)
                    y.tofile(out_path)
                    send(f"OK {y.size}")
                elif cmd == "FREE_LARGE":
                    state["large_embs"] = None
                    state["large_inputs"] = None
                    state["large_last_y"] = None
                    gc.collect()
                    send("OK FREED")
                elif cmd == "LOAD_DLRM":
                    # LOAD_DLRM <dir> <B> <T> <vocab> <D> <pf>
                    dpath = toks[1]
                    batch = int(toks[2])
                    num_tables = int(toks[3])
                    vocab = int(toks[4])
                    dim = int(toks[5])
                    pf = int(toks[6])
                    model = OpenSourceDLRM(
                        num_dense=13,
                        emb_dim=dim,
                        num_tables=num_tables,
                        vocab=vocab,
                        dense_layers=[256, 128, dim],
                        over_layers=[256, 128, 1],
                        sparse_grad=True,
                    )
                    flat_w = np.fromfile(os.path.join(dpath, "dlrm_w_flat.f32"), dtype=np.float32).reshape(num_tables, vocab, dim)
                    with torch.no_grad():
                        for t_idx in range(num_tables):
                            model.embs[t_idx].weight.copy_(torch.from_numpy(flat_w[t_idx]))
                        for li in range(3):
                            lin = model.bottom_mlp[li * 2]
                            w = np.fromfile(os.path.join(dpath, f"dense_arch.{li}.w.f32"), dtype=np.float32).reshape(lin.weight.shape)
                            b = np.fromfile(os.path.join(dpath, f"dense_arch.{li}.b.f32"), dtype=np.float32).reshape(lin.bias.shape)
                            lin.weight.copy_(torch.from_numpy(w))
                            lin.bias.copy_(torch.from_numpy(b))
                        for li in range(3):
                            lin = model.over_mlp[li * 2]
                            w = np.fromfile(os.path.join(dpath, f"over_arch.{li}.w.f32"), dtype=np.float32).reshape(lin.weight.shape)
                            b = np.fromfile(os.path.join(dpath, f"over_arch.{li}.b.f32"), dtype=np.float32).reshape(lin.bias.shape)
                            lin.weight.copy_(torch.from_numpy(w))
                            lin.bias.copy_(torch.from_numpy(b))
                    dx = torch.from_numpy(np.fromfile(os.path.join(dpath, "dlrm_dx.f32"), dtype=np.float32).reshape(batch, 13).copy())
                    lbl = torch.from_numpy(np.fromfile(os.path.join(dpath, "dlrm_lbl.f32"), dtype=np.float32).reshape(batch, 1).copy())
                    all_idx = np.fromfile(os.path.join(dpath, "dlrm_idx.i64"), dtype=np.int64)
                    per_tbl = batch * pf
                    off = torch.arange(0, per_tbl, pf, dtype=torch.int64)
                    inputs = []
                    for t_idx in range(num_tables):
                        sl = torch.from_numpy(all_idx[t_idx * per_tbl : (t_idx + 1) * per_tbl].copy())
                        inputs.append((sl, off))
                    sparse_opt = torch.optim.Adagrad(model.embs.parameters(), lr=0.01)
                    dense_params = list(model.bottom_mlp.parameters()) + list(model.over_mlp.parameters())
                    dense_opt = torch.optim.SGD(dense_params, lr=0.01)
                    state["dlrm_model"] = model
                    state["dlrm_dx"] = dx
                    state["dlrm_lbl"] = lbl
                    state["dlrm_inputs"] = inputs
                    state["dlrm_sparse_opt"] = sparse_opt
                    state["dlrm_dense_opt"] = dense_opt
                    state["dlrm_last_logits"] = None
                    send("OK LOADED")
                elif cmd == "RUN_DLRM_INF":
                    model = state["dlrm_model"]
                    dx = state["dlrm_dx"]
                    inputs = state["dlrm_inputs"]
                    with torch.no_grad():
                        t0 = time.perf_counter()
                        logits = model(dx, inputs)
                        t1 = time.perf_counter()
                    state["dlrm_last_logits"] = logits
                    send(f"OK {(t1 - t0) * 1000.0:.6f}")
                elif cmd == "DUMP_DLRM_LOGITS":
                    out_path = toks[1]
                    arr = state["dlrm_last_logits"].contiguous().numpy().astype(np.float32, copy=False)
                    arr.tofile(out_path)
                    send(f"OK {arr.size}")
                elif cmd == "RUN_DLRM_TR":
                    model = state["dlrm_model"]
                    dx = state["dlrm_dx"]
                    lbl = state["dlrm_lbl"]
                    inputs = state["dlrm_inputs"]
                    sparse_opt = state["dlrm_sparse_opt"]
                    dense_opt = state["dlrm_dense_opt"]
                    t0 = time.perf_counter()
                    sparse_opt.zero_grad(set_to_none=True)
                    dense_opt.zero_grad(set_to_none=True)
                    logits = model(dx, inputs)
                    loss = F.binary_cross_entropy_with_logits(logits, lbl)
                    loss.backward()
                    sparse_opt.step()
                    dense_opt.step()
                    t1 = time.perf_counter()
                    send(f"OK {(t1 - t0) * 1000.0:.6f}")
                elif cmd == "FREE_DLRM":
                    state["dlrm_model"] = None
                    state["dlrm_dx"] = None
                    state["dlrm_lbl"] = None
                    state["dlrm_inputs"] = None
                    state["dlrm_sparse_opt"] = None
                    state["dlrm_dense_opt"] = None
                    state["dlrm_last_logits"] = None
                    gc.collect()
                    send("OK FREED")
                else:
                    send(f"ERR unknown cmd: {cmd}")
            except Exception as e:
                send(f"ERR {type(e).__name__}: {e}")
    finally:
        rfile.close()
        wfile.close()
        conn.close()
        srv.close()
        if os.path.exists(sock_path):
            os.unlink(sock_path)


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
    ap.add_argument("--worker", type=str, default="", help="AF_UNIX socket path for interleaved worker mode")
    ap.add_argument("--threads", type=int, default=8)
    ap.add_argument("--reps", type=int, default=9)
    ap.add_argument("--warmup", type=int, default=3)
    ap.add_argument("--skip-large", action="store_true")
    args = ap.parse_args()

    if args.worker:
        run_worker(args.worker, args.threads)
        return

    if not args.skip_large:
        bench_large_emb(args.threads, args.reps, args.warmup)
    for b in (20, 256, 2048):
        bench_dlrm(args.threads, args.reps, args.warmup, b)


if __name__ == "__main__":
    main()
