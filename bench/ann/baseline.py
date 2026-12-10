# bench/ann/baseline.py -- Python/NumPy ANN benchmark baseline (HNSW, PQ-16 ADC, Exact 1c/8c).
import heapq
import math
import os
import struct
import sys
import time
import numpy as np


def mix32(h: int, x: int) -> int:
    return ((h ^ (x & 0xFFFFFFFF)) * 16777619) & 0xFFFFFFFF


def load_f32_mat(path: str):
    with open(path, "rb") as f:
        hdr = f.read(8)
        n, d = struct.unpack("<II", hdr)
        arr = np.frombuffer(f.read(n * d * 4), dtype=np.float32).reshape(n, d).copy()
    return arr


def run_hnsw(dir_path: str):
    vecs = load_f32_mat(os.path.join(dir_path, "base10k.bin"))
    qs = load_f32_mat(os.path.join(dir_path, "q1k.bin"))
    with open(os.path.join(dir_path, "truth1k.bin"), "rb") as f:
        nq, k = struct.unpack("<II", f.read(8))
        truth = np.frombuffer(f.read(nq * k * 4), dtype=np.int32).reshape(nq, k)

    n, dim = vecs.shape
    M, M0, efC, efS = 16, 32, 128, 64
    t0 = time.perf_counter_ns()
    norms = np.einsum("ij,ij->i", vecs, vecs, dtype=np.float64)
    st = 42
    MASK = (1 << 60) - 1
    ml = 1.0 / math.log(M)
    levels = [0] * n
    for i in range(n):
        st = (st + 704602925438635313) & MASK
        z = ((st ^ (st >> 30)) * 692096980949156205) & MASK
        z = ((z ^ (z >> 27)) * 965449036638838211) & MASK
        z = (z ^ (z >> 31)) & MASK
        u = ((z & 4503599627370495) + 1.0) / 4503599627370496.0
        levels[i] = min(64, int(-math.log(u) * ml))

    max_lv = max(levels)
    adj = [[[] for _ in range(n)] for _ in range(max_lv + 1)]
    vis = [0] * n
    gen = 0
    ep = 0
    maxl = levels[0]

    def dist_batch(q, qn2, ids):
        sub = vecs[ids]
        d = qn2 + norms[ids] - 2.0 * (sub @ q)
        np.maximum(d, 0.0, out=d)
        return d

    def search_layer(q, qn2, entry, ef, layer):
        nonlocal gen
        gen += 1
        vis[entry] = gen
        d0 = float(max(0.0, qn2 + norms[entry] - 2.0 * float(np.dot(q, vecs[entry]))))
        cand = [(d0, entry)]
        res = [(-d0, entry)]
        layer_adj = adj[layer]
        while cand:
            cd, cu = heapq.heappop(cand)
            if len(res) >= ef and cd > -res[0][0]:
                break
            nbs = [nb for nb in layer_adj[cu] if vis[nb] != gen]
            if not nbs:
                continue
            for nb in nbs:
                vis[nb] = gen
            ds = dist_batch(q, qn2, nbs)
            worst = -res[0][0]
            for nb, d in zip(nbs, ds.tolist()):
                if len(res) < ef or d < worst:
                    heapq.heappush(cand, (d, nb))
                    if len(res) < ef:
                        heapq.heappush(res, (-d, nb))
                    else:
                        heapq.heapreplace(res, (-d, nb))
                    worst = -res[0][0]
        out = sorted((-d, i) for d, i in res)
        return out

    def select_heur(cands, max_m):
        sel = []
        for dq, e in cands:
            if len(sel) >= max_m:
                break
            if not sel:
                sel.append(e)
            else:
                ds = dist_batch(vecs[e], norms[e], sel)
                if float(ds.min()) >= dq:
                    sel.append(e)
        return sel

    for u in range(1, n):
        vu = vecs[u]
        nu = norms[u]
        cur = ep
        cd = float(max(0.0, nu + norms[cur] - 2.0 * float(np.dot(vu, vecs[cur]))))
        ul = levels[u]
        for l in range(maxl, ul, -1):
            layer_adj = adj[l]
            while True:
                nbs = layer_adj[cur]
                if not nbs:
                    break
                ds = dist_batch(vu, nu, nbs)
                bi = int(ds.argmin())
                bd = float(ds[bi])
                if bd < cd:
                    cd = bd
                    cur = nbs[bi]
                else:
                    break
        for l in range(min(ul, maxl), -1, -1):
            w = search_layer(vu, nu, cur, efC, l)
            if w:
                cur = w[0][1]
            sel = select_heur(w, M)
            adj[l][u] = sel
            mm = M0 if l == 0 else M
            layer_adj = adj[l]
            for e in sel:
                enbs = layer_adj[e]
                if len(enbs) < mm:
                    enbs.append(u)
                else:
                    all_ids = enbs + [u]
                    ds = dist_batch(vecs[e], norms[e], all_ids)
                    order = sorted(zip(ds.tolist(), all_ids))
                    layer_adj[e] = select_heur(order, mm)
        if ul > maxl:
            maxl = ul
            ep = u
    t1 = time.perf_counter_ns()

    hits_ok = 0
    chk = 2166136261
    qnorms = np.einsum("ij,ij->i", qs, qs, dtype=np.float64)
    for qi in range(nq):
        q = qs[qi]
        qn2 = float(qnorms[qi])
        cur = ep
        cd = float(max(0.0, qn2 + norms[cur] - 2.0 * float(np.dot(q, vecs[cur]))))
        for l in range(maxl, 0, -1):
            layer_adj = adj[l]
            while True:
                nbs = layer_adj[cur]
                if not nbs:
                    break
                ds = dist_batch(q, qn2, nbs)
                bi = int(ds.argmin())
                bd = float(ds[bi])
                if bd < cd:
                    cd = bd
                    cur = nbs[bi]
                else:
                    break
        w = search_layer(q, qn2, cur, efS, 0)
        tr_set = set(truth[qi].tolist())
        for _, idx in w[:k]:
            chk = mix32(chk, idx)
            if idx in tr_set:
                hits_ok += 1
    t2 = time.perf_counter_ns()
    rec = hits_ok / (nq * k)
    if rec < 0.96:
        raise RuntimeError(f"NumPy HNSW recall below 0.96: {rec:.4f}")
    print(f"hnsw {t1 - t0} {t2 - t1} {rec:.4f} {chk}")


def run_pq(dir_path: str):
    with open(os.path.join(dir_path, "pq50k_cents.bin"), "rb") as f:
        m, ksub, dsub = struct.unpack("<III", f.read(12))
        cents = np.frombuffer(f.read(m * ksub * dsub * 8), dtype=np.float64).reshape(m, ksub, dsub).copy()
    with open(os.path.join(dir_path, "pq50k_codes.bin"), "rb") as f:
        n, cm = struct.unpack("<II", f.read(8))
        codes = np.frombuffer(f.read(n * cm), dtype=np.uint8).reshape(n, cm).copy()
    qs = load_f32_mat(os.path.join(dir_path, "pq50k_q200.bin"))
    nq = qs.shape[0]
    sub_idx = np.arange(m, dtype=np.intp)[None, :]
    K = 10
    chk = 2166136261
    t0 = time.perf_counter_ns()
    for qi in range(nq):
        q = qs[qi].astype(np.float64).reshape(m, 1, dsub)
        diff = cents - q
        lut = np.einsum("mcd,mcd->mc", diff, diff)
        dists = lut[sub_idx, codes].sum(axis=1)
        part = np.argpartition(dists, K - 1)[:K]
        order = sorted((float(dists[i]), int(i)) for i in part)
        for _, idx in order:
            chk = mix32(chk, idx)
    t1 = time.perf_counter_ns()
    print(f"pq {t1 - t0} {chk}")


def run_exact(dir_path: str, label: str):
    base = load_f32_mat(os.path.join(dir_path, "base10k.bin"))
    qs = load_f32_mat(os.path.join(dir_path, "pq50k_q200.bin"))
    K = 10
    t0 = time.perf_counter_ns()
    norms = np.einsum("ij,ij->i", base, base)
    scores = norms[None, :] - 2.0 * (qs @ base.T)
    part = np.argpartition(scores, K - 1, axis=1)[:, :K]
    out = np.empty((qs.shape[0], K), dtype=np.int32)
    for qi in range(qs.shape[0]):
        cands = part[qi]
        q64 = qs[qi].astype(np.float64)
        b64 = base[cands].astype(np.float64)
        d64 = np.einsum("ij,ij->i", b64 - q64, b64 - q64)
        order = sorted(zip(d64.tolist(), cands.tolist()))
        for j, (_, cid) in enumerate(order):
            out[qi, j] = cid
    t1 = time.perf_counter_ns()
    chk = 2166136261
    for cid in out.ravel().tolist():
        chk = mix32(chk, cid)
    print(f"{label} {t1 - t0} {chk}")


if __name__ == "__main__":
    if len(sys.argv) < 3:
        sys.exit(2)
    cmd, d = sys.argv[1], sys.argv[2]
    if cmd == "hnsw":
        run_hnsw(d)
    elif cmd == "pq":
        run_pq(d)
    elif cmd == "exact1c":
        run_exact(d, "exact1c")
    elif cmd == "exact8c":
        run_exact(d, "exact8c")
    else:
        sys.exit(2)
