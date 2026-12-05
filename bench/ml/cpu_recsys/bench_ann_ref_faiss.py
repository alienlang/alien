#!/usr/bin/env python3
"""FAISS 1.16 baseline + dataset generator for bench/ml/cpu_recsys/bench_ann.aln.

Modes (driven by the Alien coordinator, which interleaves Alien and FAISS rounds):
  gen    --dir D --n N --d DIM --nq Q --nclusters C --seed S --gtk K
         writes base.f32, query.f32 (little-endian float32) and gt.i64 (exact L2 top-K)
  build  --dir D --threads T --configs CFG   builds + saves FAISS indexes, prints JSON lines
  search --dir D --threads T --configs CFG --k K   one timed pass over every (config, param)

CFG is a ';'-separated list of "name:kind:a:b" entries, e.g.
  "ivf1k:ivf_flat:1024:1,4,16;pq16:ivf_pq:1024,16:4,16;hnsw16:hnsw:16,40:16,64;flat:flat:0:0"
where the third field holds build parameters and the fourth the search sweep
(nprobe for IVF, efSearch for HNSW). Training uses the first `ntrain` base rows
(passed by the coordinator), niter=10 for both coarse k-means and PQ, exactly like
the Alien engine.
"""
import argparse
import json
import os
import sys
import time


def _pin_blas_threads():
    # Pin OpenMP/BLAS pools to --threads before numpy/faiss load (OpenBLAS defaults to every core).
    th = "16"
    if "--threads" in sys.argv:
        i = sys.argv.index("--threads")
        if i + 1 < len(sys.argv):
            th = sys.argv[i + 1]
    for k in ("OMP_NUM_THREADS", "OPENBLAS_NUM_THREADS", "MKL_NUM_THREADS"):
        os.environ[k] = th


_pin_blas_threads()

import numpy as np  # noqa: E402

try:
    import faiss
except ImportError:  # pragma: no cover - reported as [SKIP] by the coordinator
    print(json.dumps({"error": "faiss not importable"}))
    sys.exit(3)


def parse_cfgs(s):
    out = []
    for ent in s.split(";"):
        if not ent:
            continue
        name, kind, build, sweep = ent.split(":")
        out.append((name, kind, [int(v) for v in build.split(",")], [int(v) for v in sweep.split(",")]))
    return out


def load(d, name, dtype, cols):
    a = np.fromfile(os.path.join(d, name), dtype=dtype)
    return a.reshape(-1, cols)


def gen(a):
    rng = np.random.default_rng(a.seed)
    centers = rng.standard_normal((a.nclusters, a.d)).astype(np.float32)
    def draw(n):
        lab = rng.integers(0, a.nclusters, size=n)
        return (centers[lab] + 0.35 * rng.standard_normal((n, a.d)).astype(np.float32)).astype(np.float32)
    xb = draw(a.n)
    xq = draw(a.nq)
    faiss.omp_set_num_threads(a.threads)
    flat = faiss.IndexFlatL2(a.d)
    flat.add(xb)
    _, gt = flat.search(xq, a.gtk)
    os.makedirs(a.dir, exist_ok=True)
    xb.tofile(os.path.join(a.dir, "base.f32"))
    xq.tofile(os.path.join(a.dir, "query.f32"))
    gt.astype(np.int64).tofile(os.path.join(a.dir, "gt.i64"))
    print(json.dumps({"gen": "ok", "n": a.n, "d": a.d, "nq": a.nq}))


def make_index(kind, build, d):
    if kind == "flat":
        return faiss.IndexFlatL2(d)
    if kind == "ivf_flat":
        q = faiss.IndexFlatL2(d)
        idx = faiss.IndexIVFFlat(q, d, build[0], faiss.METRIC_L2)
        idx.cp.niter = 10
        return idx, q
    if kind == "ivf_pq":
        q = faiss.IndexFlatL2(d)
        idx = faiss.IndexIVFPQ(q, d, build[0], build[1], 8)
        idx.cp.niter = 10
        idx.pq.cp.niter = 10
        return idx, q
    if kind == "hnsw":
        idx = faiss.IndexHNSWFlat(d, build[0])
        idx.hnsw.efConstruction = build[1]
        return idx
    raise ValueError(kind)


def build(a):
    faiss.omp_set_num_threads(a.threads)
    xb = load(a.dir, "base.f32", np.float32, a.d)
    xt = xb[: a.ntrain]
    for name, kind, bp, _ in parse_cfgs(a.configs):
        made = make_index(kind, bp, a.d)
        idx = made[0] if isinstance(made, tuple) else made
        t0 = time.perf_counter()
        if not idx.is_trained:
            idx.train(xt)
        idx.add(xb)
        secs = time.perf_counter() - t0
        path = os.path.join(a.dir, "faiss_%s.index" % name)
        faiss.write_index(idx, path)
        print(json.dumps({"cfg": name, "build_s": secs, "bytes": os.path.getsize(path)}), flush=True)


def recall_at(labels, gt, k):
    hit = 0
    for i in range(labels.shape[0]):
        hit += len(set(labels[i, :k].tolist()) & set(gt[i, :k].tolist()))
    return hit / float(labels.shape[0] * k)


def search(a):
    faiss.omp_set_num_threads(a.threads)
    xq = load(a.dir, "query.f32", np.float32, a.d)
    gt = load(a.dir, "gt.i64", np.int64, a.gtk)
    for name, kind, _, sweep in parse_cfgs(a.configs):
        idx = faiss.read_index(os.path.join(a.dir, "faiss_%s.index" % name))
        for p in sweep:
            # IVF: time FAISS parallel_mode 0 (default, over queries) and 2 (over queries x probes)
            # and keep the faster, since mode 0 scales poorly on a loaded shared host.
            modes = (0, 2) if kind in ("ivf_flat", "ivf_pq") else (None,)
            best, lab = None, None
            for pm in modes:
                if kind in ("ivf_flat", "ivf_pq"):
                    idx.nprobe = p
                    idx.parallel_mode = pm
                elif kind == "hnsw":
                    idx.hnsw.efSearch = p
                t0 = time.perf_counter()
                _, lab_pm = idx.search(xq, a.k)
                secs = time.perf_counter() - t0
                if best is None or secs < best:
                    best, lab = secs, lab_pm
            print(json.dumps({"cfg": name, "param": p, "secs": best,
                              "recall": recall_at(lab, gt, a.k)}), flush=True)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("mode", choices=["gen", "build", "search"])
    ap.add_argument("--dir", required=True)
    ap.add_argument("--n", type=int, default=100000)
    ap.add_argument("--d", type=int, default=128)
    ap.add_argument("--nq", type=int, default=1000)
    ap.add_argument("--nclusters", type=int, default=1000)
    ap.add_argument("--seed", type=int, default=1234)
    ap.add_argument("--gtk", type=int, default=100)
    ap.add_argument("--threads", type=int, default=16)
    ap.add_argument("--ntrain", type=int, default=100000)
    ap.add_argument("--configs", default="")
    ap.add_argument("--k", type=int, default=10)
    a = ap.parse_args()
    {"gen": gen, "build": build, "search": search}[a.mode](a)


if __name__ == "__main__":
    main()
