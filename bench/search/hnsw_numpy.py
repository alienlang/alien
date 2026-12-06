# bench/search/hnsw_numpy.py -- NumPy exact Cosine vector search benchmark arm (20k x 128d, 1k queries).
import struct, sys, time
import numpy as np

def read_vecs(path):
    with open(path, "rb") as f:
        n, dim = struct.unpack("<II", f.read(8))
        arr = np.frombuffer(f.read(), dtype=np.float32).reshape(n, dim).copy()
    return arr

def read_truth(path):
    with open(path, "rb") as f:
        nq, k = struct.unpack("<II", f.read(8))
        arr = np.frombuffer(f.read(), dtype=np.uint32).reshape(nq, k).copy()
    return arr

def mix60(h, x):
    return ((h ^ (x & 0xffffffff)) * 1099511628211) & 0x0fffffffffffffff

def main():
    d = sys.argv[1] if len(sys.argv) > 1 else "/tmp/alien_search_bench"
    arm = sys.argv[2] if len(sys.argv) > 2 else "numpy_exact"
    base = read_vecs(f"{d}/hnsw_base.bin")
    qs = read_vecs(f"{d}/hnsw_queries.bin")
    truth = read_truth(f"{d}/hnsw_truth.bin")
    nq, k = truth.shape

    t0 = time.perf_counter()
    norms = np.linalg.norm(base, axis=1, keepdims=True)
    norms = np.where(norms > 0.0, norms, 1.0)
    base_u = (base / norms).astype(np.float32, copy=False)
    t1 = time.perf_counter()

    qnorms = np.linalg.norm(qs, axis=1, keepdims=True)
    qnorms = np.where(qnorms > 0.0, qnorms, 1.0)
    qs_u = (qs / qnorms).astype(np.float32, copy=False)
    sims = qs_u @ base_u.T
    part = np.argpartition(-sims, k, axis=1)[:, :k]
    rows = np.arange(nq)[:, None]
    part_scores = sims[rows, part]
    order = np.argsort(-part_scores, axis=1)
    top_ids = part[rows, order]
    t2 = time.perf_counter()

    rec_sum = 0.0
    chk = 146959810393466560
    for qi in range(nq):
        tr_set = set(int(x) for x in truth[qi])
        hit = 0
        for j in range(k):
            tid = int(top_ids[qi, j])
            chk = mix60(chk, tid)
            if tid in tr_set:
                hit += 1
        rec_sum += hit / k
    bms = (t1 - t0) * 1000.0
    qms = (t2 - t1) * 1000.0
    qps = nq * 1000.0 / qms if qms > 0 else 0.0
    print(f"RESULT arm={arm} build_ms={bms:.2f} query_ms={qms:.2f} qps={qps:.1f} recall10={rec_sum/nq:.4f} checksum={chk}")

if __name__ == "__main__":
    main()
