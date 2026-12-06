#!/usr/bin/env python3
"""Wave 5C multimodal rival benchmarks: DuckDB 2.0.1 & Polars 2.2.0 + NumPy (pinned cores 0-7)
  1. W5C_HYBRID_BM25_HNSW_FILTER_10K: 10K docs x 64-dim float32 embeddings + structured cat/price filter + Top-10 RRF
  2. W5C_TSDB_GORILLA_DOWNSAMPLE_1M: 1M time-series samples range scan + 1000-unit bucket AVG downsampling
  3. W5C_TSDB_ASOF_JOIN_1M: 1M sorted events backward ASOF-joined with 1M sorted quotes (tol=5000)
"""
import os, statistics, time
import numpy as np
import pyarrow as pa
import duckdb
import polars as pl

os.environ["POLARS_MAX_THREADS"] = "8"


def median_ms(fn, reps=7, warmup=2):
    res = None
    for _ in range(warmup):
        res = fn()
    ts = []
    for _ in range(reps):
        t0 = time.perf_counter()
        res = fn()
        ts.append((time.perf_counter() - t0) * 1000.0)
    return statistics.median(ts), res


def main():
    con = duckdb.connect()
    con.execute("PRAGMA threads=8")

    # 1. Multimodal 10K docs x 64-dim embeddings + structured filter + RRF
    N, D = 10000, 64
    vocab = ["columnar", "warehouse", "lakehouse", "vector", "parquet", "arrow", "raft", "gorilla",
             "simd", "avx2", "bloom", "sketch", "window", "asof", "hybrid", "streaming"]
    docs = [f"{vocab[i % 16]} {vocab[(i * 7 + 3) % 16]} {vocab[(i * 13 + 5) % 16]} item{i % 200}" for i in range(N)]
    idx = np.arange(N, dtype=np.int64)
    cats = (idx % 10).astype(np.int32)
    prices = (10.0 + (idx % 500) * 1.0).astype(np.float64)
    vecs = np.zeros((N, D), dtype=np.float32)
    for d in range(D):
        vecs[:, d] = ((idx * (d + 3) + d * 17) % 100).astype(np.float32) * 0.01
    norms = np.linalg.norm(vecs, axis=1, keepdims=True) + 1e-9
    vecs = vecs / norms
    qvec = vecs[42].copy()
    qterms = {"lakehouse", "vector", "avx2"}

    # DuckDB: structured filter + lexical term match + array_cosine_similarity + RRF
    dk_tbl = pa.table({
        "id": idx, "cat": cats, "price": prices, "doc": docs,
        "emb": pa.FixedSizeListArray.from_arrays(pa.array(vecs.reshape(-1)), D)
    })
    con.register("mm_tbl", dk_tbl)
    qvec_lit = "[" + ",".join(f"{float(x):.6f}" for x in qvec) + "]::FLOAT[64]"
    dk_mm_sql = f"""
        WITH filt AS (
            SELECT id, doc, emb,
                   (CASE WHEN contains(doc, 'lakehouse') THEN 1.0 ELSE 0.0 END
                    + CASE WHEN contains(doc, 'vector') THEN 1.0 ELSE 0.0 END
                    + CASE WHEN contains(doc, 'avx2') THEN 1.0 ELSE 0.0 END) AS lex,
                   array_cosine_similarity(emb, {qvec_lit}) AS vs
            FROM mm_tbl
            WHERE cat >= 2 AND cat <= 5 AND price >= 50.0 AND price <= 250.0
        ),
        r1 AS (SELECT id, ROW_NUMBER() OVER (ORDER BY lex DESC, id ASC) AS lr,
                          ROW_NUMBER() OVER (ORDER BY vs DESC, id ASC) AS vr FROM filt)
        SELECT id, 1.0/(60.0+lr) + 1.0/(60.0+vr) AS rrf FROM r1 ORDER BY rrf DESC LIMIT 10
    """
    dk_mm_ms, dk_mm_r = median_ms(lambda: con.execute(dk_mm_sql).fetchall())

    def np_pl_hybrid():
        mask = (cats >= 2) & (cats <= 5) & (prices >= 50.0) & (prices <= 250.0)
        cand = np.flatnonzero(mask)
        scores_v = vecs[cand] @ qvec
        scores_l = np.array([sum(1.0 for w in docs[i].split() if w in qterms) for i in cand], dtype=np.float64)
        top_v = np.argsort(-scores_v)[:64]
        top_l = np.argsort(-scores_l)[:64]
        rrf = {}
        for rk, pos in enumerate(top_v, 1):
            rrf[int(cand[pos])] = rrf.get(int(cand[pos]), 0.0) + 1.0 / (60.0 + rk)
        for rk, pos in enumerate(top_l, 1):
            rrf[int(cand[pos])] = rrf.get(int(cand[pos]), 0.0) + 1.0 / (60.0 + rk)
        return sorted(rrf.items(), key=lambda x: -x[1])[:10]

    np_mm_ms, _ = median_ms(np_pl_hybrid)
    print(f"RIVAL|W5C_HYBRID_BM25_HNSW_FILTER_10K|duckdb={dk_mm_ms:.3f}|polars_np={np_mm_ms:.3f}|top0={dk_mm_r[0][0]}")

    # 2. 1M Time-Series range scan + 1000-unit bucket downsample (range [2000000..6000000])
    M = 1000000
    ts_arr = np.arange(M, dtype=np.int64) * 10
    val_arr = 100.0 + np.sin(np.arange(M, dtype=np.float64) * 0.001) * 10.0 + (np.arange(M) % 7) * 0.25
    ts_tbl = pa.table({"ts": ts_arr, "val": val_arr})
    con.register("ts_tbl", ts_tbl)
    pl_ts = pl.from_arrow(ts_tbl)
    dk_ds_ms, dk_ds_r = median_ms(lambda: con.execute(
        "SELECT (ts // 1000) * 1000 AS b, AVG(val) FROM ts_tbl WHERE ts >= 2000000 AND ts <= 6000000 GROUP BY b ORDER BY b"
    ).fetchall())
    pl_ds_ms, pl_ds_r = median_ms(lambda: pl_ts.filter((pl.col("ts") >= 2000000) & (pl.col("ts") <= 6000000))
                                  .with_columns(((pl.col("ts") // 1000) * 1000).alias("b"))
                                  .group_by("b").agg(pl.col("val").mean()).sort("b"))
    print(f"RIVAL|W5C_TSDB_GORILLA_DOWNSAMPLE_1M|duckdb={dk_ds_ms:.3f}|polars={pl_ds_ms:.3f}|nbuckets={len(dk_ds_r)},v0={dk_ds_r[0][1]:.4f}")

    # 3. 1M sorted events backward ASOF-joined with 1M sorted quotes (tol=5000)
    ev_ts = np.arange(M, dtype=np.int64) * 10 + 3
    q_ts = np.arange(M, dtype=np.int64) * 10
    q_val = 50.0 + (np.arange(M, dtype=np.int64) % 1000).astype(np.float64) * 0.1
    con.register("ev_tbl", pa.table({"et": ev_ts}))
    con.register("q_tbl", pa.table({"qt": q_ts, "qv": q_val}))
    pl_ev = pl.DataFrame({"et": ev_ts})
    pl_q = pl.DataFrame({"qt": q_ts, "qv": q_val})

    dk_asof_ms, dk_asof_r = median_ms(lambda: con.execute(
        "SELECT COUNT(q.qv), SUM(q.qv) FROM ev_tbl e ASOF JOIN q_tbl q ON e.et >= q.qt WHERE e.et - q.qt <= 5000"
    ).fetchall())
    pl_asof_ms, pl_asof_r = median_ms(lambda: pl_ev.join_asof(
        pl_q, left_on="et", right_on="qt", strategy="backward", tolerance=5000
    ).select([pl.col("qv").count().alias("c"), pl.col("qv").sum().alias("s")]))
    print(f"RIVAL|W5C_TSDB_ASOF_JOIN_1M|duckdb={dk_asof_ms:.3f}|polars={pl_asof_ms:.3f}|chk={dk_asof_r[0][0]},{dk_asof_r[0][1]:.2f}")


if __name__ == "__main__":
    main()
