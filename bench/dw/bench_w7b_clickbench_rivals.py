#!/usr/bin/env python3
"""Wave 7B ClickBench Rivals Benchmark (DuckDB 1.4.5, ClickHouse chdb 4.5.1, Polars 1.36.1, DataFusion 50.1.0)
on the EXACT same 1,000,000-row ClickBench hits dataset (seed=42) as bench/dw/bench_w7b_clickbench.aln."""
import os, statistics, time
import numpy as np
import pyarrow as pa
import pyarrow.parquet as pq
import duckdb, polars as pl, datafusion, chdb

MASK31 = 0x7FFFFFFF
SP_POOL = [
    "", "", "", "", "", "", "", "",
    "weather today", "buy shoes online", "alien language", "clickhouse benchmark",
    "news headlines", "flight tickets", "music streaming", "python tutorial",
    "gpu cluster", "data warehouse", "parquet format", "iceberg table",
    "coffee shop near me", "stock market", "sports scores", "recipe pasta",
]
URL_POOL = [
    "https://www.google.com/search?q=dw",     "https://news.ycombinator.com/item?id=1",
    "https://shop.example.org/p/42",          "https://mail.google.com/inbox",
    "https://docs.example.org/guide",         "https://maps.google.com/place",
    "https://blog.example.org/olap",          "https://video.example.org/watch?v=9",
    "https://search.example.org/google/docs", "https://cdn.example.org/assets/app.js",
    "https://forum.example.org/thread/7",     "https://store.example.org/cart",
    "https://wiki.example.org/columnar",      "https://api.example.org/v2/query",
    "https://analytics.example.org/dash",     "https://home.example.org/index.html",
]
TITLE_POOL = [
    "Google Search Results", "Hacker News", "Example Shop Deals", "Google Mail",
    "Developer Docs", "Google Maps", "Engineering Blog", "Watch Video",
    "Google Cloud Guide", "Static Assets", "Community Forum", "Shopping Cart",
    "Columnar Storage Wiki", "API Reference", "Live Dashboard", "Home Page",
]

def build_hits(n=1_000_000):
    wid = np.arange(n, dtype=np.int64)
    et = 1372636800 + wid * 2
    ed = (15890 + wid // 33334).astype(np.int32)
    cid = np.empty(n, dtype=np.int32)
    rid = np.empty(n, dtype=np.int32)
    uid = np.empty(n, dtype=np.int64)
    adv = np.empty(n, dtype=np.int32)
    rw = np.empty(n, dtype=np.int32)
    spc = np.empty(n, dtype=np.int32)
    urlc = np.empty(n, dtype=np.int32)
    st = 42
    for i in range(n):
        s1 = (st * 1103515245 + 12345) & MASK31
        s2 = (s1 * 1103515245 + 12345) & MASK31
        s3 = (s2 * 1103515245 + 12345) & MASK31
        cid[i] = (s1 >> 4) % 100
        rid[i] = (s1 >> 11) % 200
        uid[i] = (s2 >> 6) % 50000
        adv[i] = (1 + ((s2 >> 3) & 15)) if (s2 & 7) == 0 else 0
        rw[i] = 800 + ((s3 >> 4) & 15) * 80
        spc[i] = (s3 >> 8) % 24
        urlc[i] = (s3 >> 14) & 15
        st = s3
    sp_arr = pa.DictionaryArray.from_arrays(pa.array(spc, pa.int32()), pa.array(SP_POOL, pa.string()))
    u_arr = pa.DictionaryArray.from_arrays(pa.array(urlc, pa.int32()), pa.array(URL_POOL, pa.string()))
    t_arr = pa.DictionaryArray.from_arrays(pa.array(urlc, pa.int32()), pa.array(TITLE_POOL, pa.string()))
    return pa.table({
        "watchid": pa.array(wid), "eventtime": pa.array(et), "eventdate": pa.array(ed),
        "counterid": pa.array(cid), "regionid": pa.array(rid), "userid": pa.array(uid),
        "advengineid": pa.array(adv), "resolutionwidth": pa.array(rw),
        "searchphrase": sp_arr, "url": u_arr, "title": t_arr,
    })

SQLS = [
    ("CB_Q0_COUNT",    "SELECT COUNT(*) FROM hits"),
    ("CB_Q1_ADV_NE0",  "SELECT COUNT(*) FROM hits WHERE advengineid <> 0"),
    ("CB_Q2_SUM_AVG",  "SELECT SUM(advengineid), COUNT(*), AVG(resolutionwidth) FROM hits"),
    ("CB_Q3_AVG_UID",  "SELECT AVG(userid) FROM hits"),
    ("CB_Q4_DIST_UID", "SELECT COUNT(DISTINCT userid) FROM hits"),
    ("CB_Q5_DIST_SP",  "SELECT COUNT(DISTINCT searchphrase) FROM hits"),
    ("CB_Q6_MINMAX_D", "SELECT MIN(eventdate), MAX(eventdate) FROM hits"),
    ("CB_Q7_GRP_ADV",  "SELECT advengineid, COUNT(*) AS c FROM hits WHERE advengineid <> 0 GROUP BY advengineid ORDER BY c DESC"),
    ("CB_Q8_GRP_REG",  "SELECT regionid, COUNT(*) AS c FROM hits GROUP BY regionid ORDER BY c DESC LIMIT 10"),
    ("CB_Q11_GRP_SP",  "SELECT searchphrase, COUNT(*) AS c FROM hits WHERE searchphrase <> '' GROUP BY searchphrase ORDER BY c DESC LIMIT 10"),
    ("CB_Q16_GRP_UID", "SELECT userid, COUNT(*) AS c FROM hits GROUP BY userid ORDER BY c DESC LIMIT 10"),
    ("CB_Q20_LIKE_G",  "SELECT COUNT(*) FROM hits WHERE url LIKE '%google%'"),
    ("CB_Q21_GRP_URL", "SELECT url, COUNT(*) AS c FROM hits WHERE url LIKE '%google%' GROUP BY url ORDER BY c DESC LIMIT 10"),
]

def time_fn(fn, iters=5):
    r = fn()
    ts = []
    for _ in range(iters):
        t0 = time.perf_counter()
        r = fn()
        ts.append((time.perf_counter() - t0) * 1000.0)
    return statistics.median(ts), r

def main():
    os.environ["POLARS_MAX_THREADS"] = "8"
    tbl = build_hits()
    tbl_plain = pa.table({k: (tbl[k].cast(pa.string()) if pa.types.is_dictionary(tbl[k].type) else tbl[k]) for k in tbl.column_names})
    # DuckDB
    con = duckdb.connect(":memory:")
    con.execute("SET threads=8")
    con.register("hv", tbl)
    con.execute("CREATE TABLE hits AS SELECT * FROM hv")
    d_res = {}
    for nm, sql in SQLS:
        ms, rows = time_fn(lambda s=sql: con.execute(s).fetchall())
        d_res[nm] = (ms, rows[0] if rows else None)
    con.close()
    # DataFusion
    cfg = datafusion.SessionConfig().with_target_partitions(8)
    ctx = datafusion.SessionContext(cfg)
    ctx.register_record_batches("hits", [tbl_plain.to_batches()])
    df_res = {}
    for nm, sql in SQLS:
        ms, _ = time_fn(lambda s=sql: ctx.sql(s).collect())
        df_res[nm] = ms
    # Polars
    df = pl.from_arrow(tbl)
    pfns = {
        "CB_Q0_COUNT":    lambda: df.select(pl.len()),
        "CB_Q1_ADV_NE0":  lambda: df.filter(pl.col("advengineid") != 0).select(pl.len()),
        "CB_Q2_SUM_AVG":  lambda: df.select(pl.col("advengineid").sum(), pl.len(), pl.col("resolutionwidth").mean()),
        "CB_Q3_AVG_UID":  lambda: df.select(pl.col("userid").mean()),
        "CB_Q4_DIST_UID": lambda: df.select(pl.col("userid").n_unique()),
        "CB_Q5_DIST_SP":  lambda: df.select(pl.col("searchphrase").n_unique()),
        "CB_Q6_MINMAX_D": lambda: df.select(pl.col("eventdate").min().alias("mn"), pl.col("eventdate").max().alias("mx")),
        "CB_Q7_GRP_ADV":  lambda: df.filter(pl.col("advengineid") != 0).group_by("advengineid").agg(pl.len().alias("c")).sort("c", descending=True),
        "CB_Q8_GRP_REG":  lambda: df.group_by("regionid").agg(pl.len().alias("c")).sort("c", descending=True).head(10),
        "CB_Q11_GRP_SP":  lambda: df.filter(pl.col("searchphrase").cast(pl.String) != "").group_by("searchphrase").agg(pl.len().alias("c")).sort("c", descending=True).head(10),
        "CB_Q16_GRP_UID": lambda: df.group_by("userid").agg(pl.len().alias("c")).sort("c", descending=True).head(10),
        "CB_Q20_LIKE_G":  lambda: df.filter(pl.col("url").cast(pl.String).str.contains("google", literal=True)).select(pl.len()),
        "CB_Q21_GRP_URL": lambda: df.filter(pl.col("url").cast(pl.String).str.contains("google", literal=True)).group_by("url").agg(pl.len().alias("c")).sort("c", descending=True).head(10),
    }
    p_res = {nm: time_fn(fn)[0] for nm, fn in pfns.items()}
    # ClickHouse chdb
    hpq = "/tmp/alien-dw-w7/cb_hits.parquet"
    pq.write_table(tbl_plain, hpq)
    sess = chdb.session.Session()
    sess.query(f"CREATE TABLE hits ENGINE = Memory AS SELECT * FROM file('{hpq}', Parquet)")
    ch_res = {}
    for nm, sql in SQLS:
        csql = sql.replace("COUNT(DISTINCT userid)", "uniqExact(userid)").replace("COUNT(DISTINCT searchphrase)", "uniqExact(searchphrase)")
        ms, _ = time_fn(lambda s=csql: sess.query(f"{s} SETTINGS max_threads=8", "TabSeparated"))
        ch_res[nm] = ms
    sess.cleanup()
    for nm, _ in SQLS:
        print(f"CB_RIVAL|{nm}|duckdb={d_res[nm][0]:.3f}|chdb={ch_res[nm]:.3f}|polars={p_res[nm]:.3f}|datafusion={df_res[nm]:.3f}|chk={d_res[nm][1]}")

if __name__ == "__main__":
    main()
