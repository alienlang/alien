#!/usr/bin/env python3
"""Wave 7B TPC-H SF1 (6,000,000 lineitem) Rivals Benchmark (DuckDB 1.4.5, ClickHouse chdb 4.5.1, Polars 1.36.1, DataFusion 50.1.0)
matching bench/dw/bench_w7b_tpch_sql_vs_aql.aln bit-for-bit."""
import os, statistics, time
import numpy as np
import pyarrow as pa
import pyarrow.parquet as pq
import duckdb, polars as pl, datafusion, chdb

def build_sf1(n=6_000_000, ns=10_000):
    g = np.arange(n, dtype=np.int64)
    ok = g // 4
    pk = (g * 13) % 200000
    sk = (g * 7) % ns
    qty = (1 + (g % 50)).astype(np.int32)
    ep = qty.astype(np.float64) * (10.0 + (g % 100).astype(np.float64))
    dc = (g % 11).astype(np.float64) * 0.01
    tx = (g % 9).astype(np.float64) * 0.01
    sd = ((g * 2500) // n).astype(np.int32)
    rf = np.where(sd < 1200, (g % 2).astype(np.int32), np.int32(2))
    ls = np.where(sd < 1200, np.int32(0), np.int32(1))
    li = pa.table({
        "l_orderkey": pa.array(ok), "l_partkey": pa.array(pk), "l_suppkey": pa.array(sk),
        "l_quantity": pa.array(qty), "l_extendedprice": pa.array(ep), "l_discount": pa.array(dc),
        "l_tax": pa.array(tx), "l_returnflag": pa.array(rf), "l_linestatus": pa.array(ls), "l_shipdate": pa.array(sd),
    })
    sg = np.arange(ns, dtype=np.int64)
    su = pa.table({
        "s_suppkey": pa.array(sg),
        "s_nationkey": pa.array((sg % 25).astype(np.int32)),
        "s_acctbal": pa.array(((sg * 37) % 10000).astype(np.float64) - 1000.0),
    })
    return li, su

SQLS = [
    ("TPCH_Q1_6M", "SELECT l_returnflag, l_linestatus, SUM(l_quantity), SUM(l_extendedprice), SUM(l_extendedprice * (1.0 - l_discount)), SUM(l_extendedprice * (1.0 - l_discount) * (1.0 + l_tax)), AVG(l_quantity), AVG(l_extendedprice), AVG(l_discount), COUNT(*) FROM lineitem WHERE l_shipdate <= 2400 GROUP BY l_returnflag, l_linestatus ORDER BY l_returnflag, l_linestatus"),
    ("TPCH_Q6_6M", "SELECT SUM(l_extendedprice * l_discount) AS revenue FROM lineitem WHERE l_shipdate >= 500 AND l_shipdate < 865 AND l_discount >= 0.05 AND l_discount <= 0.07 AND l_quantity < 24"),
    ("TPCH_JOIN_6M", "SELECT s.s_nationkey, COUNT(*), SUM(l.l_extendedprice) FROM lineitem l JOIN supplier s ON l.l_suppkey = s.s_suppkey WHERE s.s_acctbal > 0.0 GROUP BY s.s_nationkey ORDER BY s.s_nationkey"),
    ("TPCH_GRP10K_6M", "SELECT l_suppkey, COUNT(*), SUM(l_extendedprice) AS rev FROM lineitem GROUP BY l_suppkey ORDER BY rev DESC LIMIT 20"),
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
    li, su = build_sf1()
    # DuckDB
    con = duckdb.connect(":memory:")
    con.execute("SET threads=8")
    con.register("lv", li); con.register("sv", su)
    con.execute("CREATE TABLE lineitem AS SELECT * FROM lv")
    con.execute("CREATE TABLE supplier AS SELECT * FROM sv")
    d_res = {}
    for nm, sql in SQLS:
        ms, rows = time_fn(lambda s=sql: con.execute(s).fetchall())
        d_res[nm] = (ms, rows[0] if rows else None)
    con.close()
    # DataFusion
    ctx = datafusion.SessionContext(datafusion.SessionConfig().with_target_partitions(8))
    ctx.register_record_batches("lineitem", [li.to_batches()])
    ctx.register_record_batches("supplier", [su.to_batches()])
    df_res = {nm: time_fn(lambda s=sql: ctx.sql(s).collect())[0] for nm, sql in SQLS}
    # Polars
    pli, psu = pl.from_arrow(li), pl.from_arrow(su)
    pfns = {
        "TPCH_Q1_6M": lambda: pli.filter(pl.col("l_shipdate") <= 2400).group_by(["l_returnflag", "l_linestatus"]).agg(
            pl.col("l_quantity").sum().alias("sq"), pl.col("l_extendedprice").sum().alias("se"),
            (pl.col("l_extendedprice") * (1.0 - pl.col("l_discount"))).sum().alias("sd"),
            (pl.col("l_extendedprice") * (1.0 - pl.col("l_discount")) * (1.0 + pl.col("l_tax"))).sum().alias("sc"),
            pl.col("l_quantity").mean().alias("aq"), pl.col("l_extendedprice").mean().alias("ae"),
            pl.col("l_discount").mean().alias("ad"), pl.len().alias("cnt"),
        ).sort(["l_returnflag", "l_linestatus"]),
        "TPCH_Q6_6M": lambda: pli.filter((pl.col("l_shipdate") >= 500) & (pl.col("l_shipdate") < 865) & (pl.col("l_discount") >= 0.05) & (pl.col("l_discount") <= 0.07) & (pl.col("l_quantity") < 24)).select((pl.col("l_extendedprice") * pl.col("l_discount")).sum()),
        "TPCH_JOIN_6M": lambda: pli.join(psu.filter(pl.col("s_acctbal") > 0.0), left_on="l_suppkey", right_on="s_suppkey", how="inner").group_by("s_nationkey").agg(pl.len(), pl.col("l_extendedprice").sum()).sort("s_nationkey"),
        "TPCH_GRP10K_6M": lambda: pli.group_by("l_suppkey").agg(pl.len(), pl.col("l_extendedprice").sum().alias("rev")).sort("rev", descending=True).head(20),
    }
    p_res = {nm: time_fn(fn)[0] for nm, fn in pfns.items()}
    # ClickHouse chdb
    lpq = "/tmp/alien-dw-w7/sf1_li.parquet"
    spq = "/tmp/alien-dw-w7/sf1_su.parquet"
    pq.write_table(li, lpq); pq.write_table(su, spq)
    sess = chdb.session.Session()
    sess.query(f"CREATE TABLE lineitem ENGINE = Memory AS SELECT * FROM file('{lpq}', Parquet)")
    sess.query(f"CREATE TABLE supplier ENGINE = Memory AS SELECT * FROM file('{spq}', Parquet)")
    ch_res = {nm: time_fn(lambda s=sql: sess.query(f"{s} SETTINGS max_threads=8", "TabSeparated"))[0] for nm, sql in SQLS}
    sess.cleanup()
    for nm, _ in SQLS:
        print(f"TPCH_RIVAL|{nm}|duckdb={d_res[nm][0]:.3f}|chdb={ch_res[nm]:.3f}|polars={p_res[nm]:.3f}|datafusion={df_res[nm]:.3f}|chk={d_res[nm][1][:3]}")

if __name__ == "__main__":
    main()
