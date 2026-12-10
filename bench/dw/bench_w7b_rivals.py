#!/usr/bin/env python3
"""Wave 7B Head-to-Head Rivals Benchmark (DuckDB 1.4.5, ClickHouse chdb 4.5.1, Polars 1.36.1, DataFusion 50.1.0)
on the EXACT same 1,000,000-row LCG dataset (seed=42) as bench/dw/bench_w7b_sql_vs_aql.aln."""
import os, statistics, time
import numpy as np
import pyarrow as pa
import duckdb
import polars as pl
import datafusion
import chdb

MASK31 = 0x7FFFFFFF
URL_DICT = [
    "https://shop.example.com/item/1", "https://shop.example.com/cart",
    "https://blog.example.com/post/1", "https://docs.example.com/api",
    "https://news.example.com/top",    "https://shop.example.com/deals",
    "https://video.example.com/watch", "https://help.example.com/faq",
]
CTRY_DICT = ["US", "DE", "GB", "FR", "JP", "CA", "AU", "BR", "IN", "KR", "NL", "SE", "SG", "ES", "IT", "MX"]

def build_dataset(n=1_000_000, n_users=50_000):
    ts = np.arange(n, dtype=np.int64)
    reg = np.empty(n, dtype=np.int32)
    uid = np.empty(n, dtype=np.int64)
    amt = np.empty(n, dtype=np.float64)
    disc = (ts % 10).astype(np.float64) * 0.01
    url_idx = np.empty(n, dtype=np.int32)
    ctry_idx = np.empty(n, dtype=np.int32)
    st = 42
    for i in range(n):
        s1 = (st * 1103515245 + 12345) & MASK31
        reg[i] = s1 & 63
        s2 = (s1 * 1103515245 + 12345) & MASK31
        uid[i] = (s2 >> 8) % 50000
        s3 = (s2 * 1103515245 + 12345) & MASK31
        amt[i] = 10.0 + ((s3 >> 8) % 1000) * 0.1
        url_idx[i] = (s1 >> 10) & 7
        ctry_idx[i] = (s2 >> 20) & 15
        st = s3
    url_arr = pa.DictionaryArray.from_arrays(pa.array(url_idx, type=pa.int32()), pa.array(URL_DICT, type=pa.string()))
    ctry_arr = pa.DictionaryArray.from_arrays(pa.array(ctry_idx, type=pa.int32()), pa.array(CTRY_DICT, type=pa.string()))
    ev_tbl = pa.table({
        "ts": pa.array(ts), "region": pa.array(reg), "uid": pa.array(uid),
        "amount": pa.array(amt), "disc": pa.array(disc),
        "url": url_arr, "country": ctry_arr,
    })
    u_id = np.arange(n_users, dtype=np.int64)
    us_tbl = pa.table({
        "uid": pa.array(u_id),
        "segment": pa.array((u_id % 16).astype(np.int32)),
        "tier": pa.array((u_id % 4).astype(np.int32)),
    })
    return ev_tbl, us_tbl

SQLS = [
    ("Q0_META",   "SELECT COUNT(*), MIN(ts), MAX(ts) FROM events"),
    ("Q1_RANGE",  "SELECT COUNT(*), SUM(amount), MIN(amount), MAX(amount) FROM events WHERE ts >= 200000 AND ts <= 700000 AND region = 3 AND amount > 50.0"),
    ("Q2_GRP64",  "SELECT region, COUNT(*), SUM(amount) FROM events GROUP BY region ORDER BY region"),
    ("Q3_GRP50K", "SELECT uid, COUNT(*), SUM(amount) AS s FROM events GROUP BY uid ORDER BY s DESC LIMIT 20"),
    ("Q4_JOIN",   "SELECT u.segment, COUNT(*), SUM(e.amount) FROM events e JOIN users u ON e.uid = u.uid WHERE u.tier >= 2 GROUP BY u.segment ORDER BY u.segment"),
    ("Q5_PREFIX", "SELECT country, COUNT(*), SUM(amount) FROM events WHERE url LIKE 'https://shop.%' GROUP BY country ORDER BY country"),
    ("Q6_REV",    "SELECT SUM(amount * (1.0 - disc)) FROM events WHERE ts >= 100000 AND ts <= 900000 AND disc >= 0.02 AND disc <= 0.06"),
    ("Q7_DIST",   "SELECT COUNT(DISTINCT uid) FROM events"),
]

def time_fn(fn, iters=5):
    res = fn()
    ts = []
    for _ in range(iters):
        t0 = time.perf_counter()
        res = fn()
        ts.append((time.perf_counter() - t0) * 1000.0)
    return statistics.median(ts), res

def bench_duckdb(ev_pa, us_pa, threads):
    con = duckdb.connect(":memory:")
    con.execute(f"SET threads={threads}")
    con.register("ev_v", ev_pa)
    con.register("us_v", us_pa)
    con.execute("CREATE TABLE events AS SELECT * FROM ev_v")
    con.execute("CREATE TABLE users AS SELECT * FROM us_v")
    out = {}
    for name, sql in SQLS:
        ms, rows = time_fn(lambda s=sql: con.execute(s).fetchall())
        out[name] = (ms, len(rows), rows[0] if rows else None)
    con.close()
    return out

def bench_datafusion(ev_pa, us_pa, threads):
    cfg = datafusion.SessionConfig().with_target_partitions(threads)
    ctx = datafusion.SessionContext(cfg)
    ev_plain = pa.table({
        "ts": ev_pa["ts"], "region": ev_pa["region"], "uid": ev_pa["uid"],
        "amount": ev_pa["amount"], "disc": ev_pa["disc"],
        "url": ev_pa["url"].cast(pa.string()), "country": ev_pa["country"].cast(pa.string()),
    })
    ctx.register_record_batches("events", [ev_plain.to_batches()])
    ctx.register_record_batches("users", [us_pa.to_batches()])
    out = {}
    for name, sql in SQLS:
        ms, batches = time_fn(lambda s=sql: ctx.sql(s).collect())
        nrows = sum(b.num_rows for b in batches)
        out[name] = (ms, nrows, None)
    return out

def bench_polars(ev_pa, us_pa, threads):
    os.environ["POLARS_MAX_THREADS"] = str(threads)
    ev = pl.from_arrow(ev_pa)
    us = pl.from_arrow(us_pa)
    fns = {
        "Q0_META":   lambda: ev.select(pl.len(), pl.col("ts").min().alias("mn"), pl.col("ts").max().alias("mx")),
        "Q1_RANGE":  lambda: ev.filter((pl.col("ts") >= 200000) & (pl.col("ts") <= 700000) & (pl.col("region") == 3) & (pl.col("amount") > 50.0)).select(pl.len(), pl.col("amount").sum().alias("s"), pl.col("amount").min().alias("mn"), pl.col("amount").max().alias("mx")),
        "Q2_GRP64":  lambda: ev.group_by("region").agg(pl.len(), pl.col("amount").sum()).sort("region"),
        "Q3_GRP50K": lambda: ev.group_by("uid").agg(pl.len(), pl.col("amount").sum().alias("s")).sort("s", descending=True).head(20),
        "Q4_JOIN":   lambda: ev.join(us.filter(pl.col("tier") >= 2), on="uid", how="inner").group_by("segment").agg(pl.len(), pl.col("amount").sum()).sort("segment"),
        "Q5_PREFIX": lambda: ev.filter(pl.col("url").cast(pl.String).str.starts_with("https://shop.")).group_by("country").agg(pl.len(), pl.col("amount").sum()).sort("country"),
        "Q6_REV":    lambda: ev.filter((pl.col("ts") >= 100000) & (pl.col("ts") <= 900000) & (pl.col("disc") >= 0.02) & (pl.col("disc") <= 0.06)).select((pl.col("amount") * (1.0 - pl.col("disc"))).sum()),
        "Q7_DIST":   lambda: ev.select(pl.col("uid").n_unique()),
    }
    out = {}
    for name, fn in fns.items():
        ms, df = time_fn(fn)
        out[name] = (ms, df.height, df.row(0) if df.height else None)
    return out

def bench_chdb(ev_pa, us_pa, threads):
    sess = chdb.session.Session()
    ev_plain = pa.table({
        "ts": ev_pa["ts"], "region": ev_pa["region"], "uid": ev_pa["uid"],
        "amount": ev_pa["amount"], "disc": ev_pa["disc"],
        "url": ev_pa["url"].cast(pa.string()), "country": ev_pa["country"].cast(pa.string()),
    })
    ev_pq = "/tmp/alien-dw-w7/ch_events.parquet"
    us_pq = "/tmp/alien-dw-w7/ch_users.parquet"
    import pyarrow.parquet as pq
    pq.write_table(ev_plain, ev_pq)
    pq.write_table(us_pa, us_pq)
    sess.query(f"CREATE TABLE events ENGINE = Memory AS SELECT * FROM file('{ev_pq}', Parquet)")
    sess.query(f"CREATE TABLE users ENGINE = Memory AS SELECT * FROM file('{us_pq}', Parquet)")
    out = {}
    for name, sql in SQLS:
        ch_sql = sql.replace("COUNT(DISTINCT uid)", "uniqExact(uid)")
        ms, res = time_fn(lambda s=ch_sql: sess.query(f"{s} SETTINGS max_threads={threads}", "TabSeparated"))
        out[name] = (ms, len(str(res).strip().splitlines()), str(res).strip().splitlines()[0] if str(res).strip() else "")
    sess.cleanup()
    return out

if __name__ == "__main__":
    ev_pa, us_pa = build_dataset()
    for thr in (1, 8):
        d_res = bench_duckdb(ev_pa, us_pa, thr)
        df_res = bench_datafusion(ev_pa, us_pa, thr)
        p_res = bench_polars(ev_pa, us_pa, thr)
        ch_res = bench_chdb(ev_pa, us_pa, thr)
        for name, _ in SQLS:
            print(f"RIVAL|T={thr}|{name}|duckdb={d_res[name][0]:.3f}|chdb={ch_res[name][0]:.3f}|polars={p_res[name][0]:.3f}|datafusion={df_res[name][0]:.3f}|chk={d_res[name][2]}")
