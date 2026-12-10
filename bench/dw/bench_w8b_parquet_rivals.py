#!/usr/bin/env python3
"""Wave 8B Direct-on-Disk Parquet Lakehouse Benchmark:
Generates real 6,000,000-row x 10-column sorted 60-row-group Parquet files (SNAPPY + ZSTD) via PyArrow,
then benchmarks DuckDB 1.4.5, Polars 1.36.1, ClickHouse chdb 4.5.1, and DataFusion 50.1.0 directly on disk!
"""
import os, statistics, sys, time
import numpy as np
import pyarrow as pa
import pyarrow.parquet as pq
import duckdb
import polars as pl
import datafusion
import chdb

THREADS = int(sys.argv[1]) if len(sys.argv) > 1 else 8
OUT_DIR = sys.argv[2] if len(sys.argv) > 2 else "/tmp/alien_dw_w8b_parquet"
os.makedirs(OUT_DIR, exist_ok=True)

SNAPPY_PATH = os.path.join(OUT_DIR, "lineitem_6m_snappy.parquet")
ZSTD_PATH = os.path.join(OUT_DIR, "lineitem_6m_zstd.parquet")
N = 6_000_000
RG_SIZE = 100_000  # 60 row groups sorted by l_shipdate!


def generate_parquet():
    if os.path.exists(SNAPPY_PATH) and os.path.exists(ZSTD_PATH):
        print(f"REUSE_PARQUET snappy={os.path.getsize(SNAPPY_PATH)} zstd={os.path.getsize(ZSTD_PATH)}")
        return
    t0 = time.perf_counter()
    li = np.arange(N, dtype=np.int64)
    # Monotonically sorted l_shipdate across 60 row groups (days 0..2499 -> ~41.6 days/RG, realistic lakehouse sort!)
    l_sd = ((li * 2500) // N).astype(np.int32)
    l_ok = (li // 4).astype(np.int64)
    l_pk = ((li * 31 + 7) % 200000).astype(np.int64)
    l_sk = ((li * 17 + 3) % 10000).astype(np.int64)
    l_qty = (1 + (li * 7) % 50).astype(np.int32)
    l_ep = l_qty.astype(np.float64) * (100.0 + (l_pk % 1000).astype(np.float64) * 0.5)
    l_disc = ((li * 3) % 11).astype(np.float64) * 0.01
    l_tax = (li % 9).astype(np.float64) * 0.01
    l_rf = (li % 3).astype(np.int32)
    l_ls = (li % 2).astype(np.int32)
    tbl = pa.table({
        "l_orderkey": l_ok,
        "l_partkey": l_pk,
        "l_suppkey": l_sk,
        "l_quantity": l_qty,
        "l_extendedprice": l_ep,
        "l_discount": l_disc,
        "l_tax": l_tax,
        "l_returnflag": l_rf,
        "l_linestatus": l_ls,
        "l_shipdate": l_sd,
    })
    pq.write_table(tbl, SNAPPY_PATH, compression="snappy", row_group_size=RG_SIZE,
                   use_dictionary=False, write_statistics=True)
    pq.write_table(tbl, ZSTD_PATH, compression="zstd", row_group_size=RG_SIZE,
                   use_dictionary=False, write_statistics=True)
    dt = (time.perf_counter() - t0) * 1000.0
    print(f"GEN_PARQUET_MS={dt:.1f} snappy={os.path.getsize(SNAPPY_PATH)} zstd={os.path.getsize(ZSTD_PATH)}")


def median_ms(fn, reps=3, warmup=1):
    res = None
    for _ in range(warmup):
        res = fn()
    ts = []
    for _ in range(reps):
        t0 = time.perf_counter()
        res = fn()
        ts.append((time.perf_counter() - t0) * 1000.0)
    return statistics.median(ts), res


def run_rivals():
    con = duckdb.connect(":memory:")
    con.execute(f"PRAGMA threads={THREADS}")
    os.environ["POLARS_MAX_THREADS"] = str(THREADS)
    cfg_df = datafusion.SessionConfig().with_target_partitions(THREADS)
    df_ctx = datafusion.SessionContext(cfg_df)
    df_ctx.register_parquet("li_snappy", SNAPPY_PATH)
    df_ctx.register_parquet("li_zstd", ZSTD_PATH)

    queries = [
        ("PQ1_FOOTER_META", SNAPPY_PATH,
         f"SELECT COUNT(*), MIN(l_shipdate), MAX(l_shipdate) FROM read_parquet('{SNAPPY_PATH}')",
         "SELECT COUNT(*), MIN(l_shipdate), MAX(l_shipdate) FROM li_snappy",
         lambda: pl.scan_parquet(SNAPPY_PATH).select([
             pl.len().alias("c"), pl.col("l_shipdate").min().alias("mn"), pl.col("l_shipdate").max().alias("mx")
         ]).collect(),
         f"SELECT count(), min(l_shipdate), max(l_shipdate) FROM file('{SNAPPY_PATH}', Parquet)"),

        ("PQ2_PRUNED_5PCT", SNAPPY_PATH,
         f"SELECT COUNT(*), SUM(l_extendedprice) FROM read_parquet('{SNAPPY_PATH}') WHERE l_shipdate >= 1200 AND l_shipdate <= 1300",
         "SELECT COUNT(*), SUM(l_extendedprice) FROM li_snappy WHERE l_shipdate >= 1200 AND l_shipdate <= 1300",
         lambda: pl.scan_parquet(SNAPPY_PATH).filter((pl.col("l_shipdate") >= 1200) & (pl.col("l_shipdate") <= 1300)).select([
             pl.len(), pl.col("l_extendedprice").sum()
         ]).collect(),
         f"SELECT count(), sum(l_extendedprice) FROM file('{SNAPPY_PATH}', Parquet) WHERE l_shipdate >= 1200 AND l_shipdate <= 1300"),

        ("PQ3_TPCH_Q6_DISK", SNAPPY_PATH,
         f"SELECT SUM(l_extendedprice * l_discount) FROM read_parquet('{SNAPPY_PATH}') WHERE l_shipdate >= 500 AND l_shipdate < 865 AND l_discount >= 0.05 AND l_discount <= 0.07 AND l_quantity < 24",
         "SELECT SUM(l_extendedprice * l_discount) FROM li_snappy WHERE l_shipdate >= 500 AND l_shipdate < 865 AND l_discount >= 0.05 AND l_discount <= 0.07 AND l_quantity < 24",
         lambda: pl.scan_parquet(SNAPPY_PATH).filter(
             (pl.col("l_shipdate") >= 500) & (pl.col("l_shipdate") < 865) &
             (pl.col("l_discount") >= 0.05) & (pl.col("l_discount") <= 0.07) & (pl.col("l_quantity") < 24)
         ).select((pl.col("l_extendedprice") * pl.col("l_discount")).sum()).collect(),
         f"SELECT sum(l_extendedprice * l_discount) FROM file('{SNAPPY_PATH}', Parquet) WHERE l_shipdate >= 500 AND l_shipdate < 865 AND l_discount >= 0.05 AND l_discount <= 0.07 AND l_quantity < 24"),

        ("PQ4_TPCH_Q1_DISK", SNAPPY_PATH,
         f"SELECT l_returnflag, l_linestatus, SUM(l_quantity), SUM(l_extendedprice), SUM(l_extendedprice*(1.0-l_discount)), SUM(l_extendedprice*(1.0-l_discount)*(1.0+l_tax)), COUNT(*) FROM read_parquet('{SNAPPY_PATH}') WHERE l_shipdate <= 2400 GROUP BY l_returnflag, l_linestatus ORDER BY l_returnflag, l_linestatus",
         "SELECT l_returnflag, l_linestatus, SUM(l_quantity), SUM(l_extendedprice), SUM(l_extendedprice*(1.0-l_discount)), SUM(l_extendedprice*(1.0-l_discount)*(1.0+l_tax)), COUNT(*) FROM li_snappy WHERE l_shipdate <= 2400 GROUP BY l_returnflag, l_linestatus ORDER BY l_returnflag, l_linestatus",
         lambda: pl.scan_parquet(SNAPPY_PATH).filter(pl.col("l_shipdate") <= 2400).group_by(["l_returnflag", "l_linestatus"]).agg([
             pl.col("l_quantity").sum(), pl.col("l_extendedprice").sum(),
             (pl.col("l_extendedprice") * (1.0 - pl.col("l_discount"))).sum().alias("dp"),
             (pl.col("l_extendedprice") * (1.0 - pl.col("l_discount")) * (1.0 + pl.col("l_tax"))).sum().alias("chg"),
             pl.len().alias("cnt"),
         ]).sort(["l_returnflag", "l_linestatus"]).collect(),
         f"SELECT l_returnflag, l_linestatus, sum(l_quantity), sum(l_extendedprice), sum(l_extendedprice*(1.0-l_discount)), sum(l_extendedprice*(1.0-l_discount)*(1.0+l_tax)), count() FROM file('{SNAPPY_PATH}', Parquet) WHERE l_shipdate <= 2400 GROUP BY l_returnflag, l_linestatus ORDER BY l_returnflag, l_linestatus"),

        ("PQ5_ZSTD_PRUNED", ZSTD_PATH,
         f"SELECT COUNT(*), SUM(l_extendedprice * (1.0 - l_discount)) FROM read_parquet('{ZSTD_PATH}') WHERE l_shipdate >= 2000 AND l_shipdate <= 2100",
         "SELECT COUNT(*), SUM(l_extendedprice * (1.0 - l_discount)) FROM li_zstd WHERE l_shipdate >= 2000 AND l_shipdate <= 2100",
         lambda: pl.scan_parquet(ZSTD_PATH).filter((pl.col("l_shipdate") >= 2000) & (pl.col("l_shipdate") <= 2100)).select([
             pl.len(), (pl.col("l_extendedprice") * (1.0 - pl.col("l_discount"))).sum()
         ]).collect(),
         f"SELECT count(), sum(l_extendedprice * (1.0 - l_discount)) FROM file('{ZSTD_PATH}', Parquet) WHERE l_shipdate >= 2000 AND l_shipdate <= 2100"),
    ]

    for name, _p, dk_sql, df_sql, pl_fn, ch_sql in queries:
        t_dk, r_dk = median_ms(lambda s=dk_sql: con.execute(s).fetchall())
        t_pl, _ = median_ms(pl_fn)
        t_df, _ = median_ms(lambda s=df_sql: df_ctx.sql(s).collect())
        t_ch, _ = median_ms(lambda s=ch_sql: chdb.query(s, "TabSeparated").bytes())
        print(f"PQ_RIVAL|{name}|T={THREADS}|duckdb={t_dk:.3f}|polars={t_pl:.3f}|datafusion={t_df:.3f}|chdb={t_ch:.3f}|chk={r_dk[0]}")


if __name__ == "__main__":
    generate_parquet()
    if len(sys.argv) <= 3 or sys.argv[3] != "gen-only":
        run_rivals()
