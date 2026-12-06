# bench/search/bm25_py.py -- Pure Python BM25 inverted index benchmark arm.
import heapq, math, sys, time
from collections import defaultdict

K1 = 1.2
B = 0.75

def mix60(h, x):
    return ((h ^ (x & 0xffffffff)) * 1099511628211) & 0x0fffffffffffffff

def main():
    d = sys.argv[1] if len(sys.argv) > 1 else "/tmp/alien_search_bench"
    with open(f"{d}/bm25_docs.txt") as f:
        docs = [line.rstrip("\n") for line in f if line.strip()]
    with open(f"{d}/bm25_queries.txt") as f:
        qs = [line.rstrip("\n") for line in f if line.strip()]

    t0 = time.perf_counter()
    nd = len(docs)
    postings = defaultdict(list)
    dl = [0] * nd
    tot = 0
    for doc_id, doc in enumerate(docs):
        toks = doc.split()
        dl[doc_id] = len(toks)
        tot += len(toks)
        tf = {}
        for t in toks:
            tf[t] = tf.get(t, 0) + 1
        for t, c in tf.items():
            postings[t].append((doc_id, c))
    avg_dl = tot / nd if nd else 0.0
    base = K1 * (1.0 - B)
    scale = (K1 * B / avg_dl) if avg_dl > 0.0 else 0.0
    dnorms = [base + scale * l for l in dl]
    ik1 = {t: math.log(1.0 + (nd - len(pl) + 0.5) / (len(pl) + 0.5)) * (K1 + 1.0)
           for t, pl in postings.items()}
    t1 = time.perf_counter()

    hits = 0
    chk = 146959810393466560
    for q in qs:
        qtf = {}
        for t in q.split():
            if t in postings:
                qtf[t] = qtf.get(t, 0) + 1
        scores = {}
        for t, mult in qtf.items():
            w = mult * ik1[t]
            for doc_id, tf in postings[t]:
                scores[doc_id] = scores.get(doc_id, 0.0) + w * tf / (tf + dnorms[doc_id])
        top = heapq.nsmallest(10, scores.items(), key=lambda kv: (-kv[1], kv[0]))
        for doc_id, _ in top:
            chk = mix60(chk, doc_id)
            hits += 1
    t2 = time.perf_counter()
    bms = (t1 - t0) * 1000.0
    qms = (t2 - t1) * 1000.0
    qps = len(qs) * 1000.0 / qms if qms > 0 else 0.0
    print(f"RESULT arm=python_bm25 build_ms={bms:.2f} query_ms={qms:.2f} qps={qps:.1f} hits={hits} checksum={chk}")

if __name__ == "__main__":
    main()
