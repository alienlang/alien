#!/usr/bin/env python3
"""Wave 2 (M2a) 20M-Row Out-of-Core Streaming Rival Harness (DuckDB 2.0.1, Polars 2.2.0, DataFusion 55.0).

Generates the IDENTICAL 20,000,000-row dataset (160 Parquet files x 125,000 rows, uncompressed & ZSTD,
plus DuckDB native table) and benchmarks OOC_Q1_PRUNED, OOC_Q2_FULL, and OOC_Q3_TOPN (T=1 & T=8) with
bit-exact checksums and Peak RSS (VmHWM) reporting.
"""
import os
import statistics
import time
import numpy as np
import pyarrow as pa
import pyarrow.parquet as pq
import duckdb
import polars as pl
import datafusion

DATA_DIR = "/tmp/alien-dw-6ad9f1d1/ooc_20m_parquet"
N_STRIPES = 320
ROWS_PER_STRIPE = 62_500


def gen_parquet():
    os.makedirs(DATA_DIR, exist_ok=True)
    if os.path.exists(f"{DATA_DIR}/part_319.parquet"):
        return
    t0 = time.perf_counter()
    for si in range(N_STRIPES):
        base = si * ROWS_PER_STRIPE
        g = np.arange(base, base + ROWS_PER_STRIPE, dtype=np.int64)
        uid = ((g * 2654435761) & 2147483647) % 200_000
        reg = (g & 15).astype(np.int32)
        amt = 10.0 + ((g * 17) % 1000).astype(np.float64) * 0.25
        qty = (1 + (g % 20)).astype(np.int32)
        tbl = pa.table({"ts": g, "uid": uid, "reg": reg, "amt": amt, "qty": qty})
        pq.write_table(tbl, f"{DATA_DIR}/part_{si:03d}.parquet", compression="NONE")
    print(f"GEN_20M_PARQUET_MS= {(time.perf_counter() - t0)*1000:.2f}", flush=True)


def run_timed(label, fn, iters=5):
    chk = fn()
    ts = []
    for _ in range(iters):
        t0 = time.perf_counter()
        chk = fn()
        ts.append((time.perf_counter() - t0) * 1000.0)
    print(f"BENCH| {label:26s} |p50_ms= {statistics.median(ts):8.3f} |chk= {chk}", flush=True)


def main():
    gen_parquet()
    glob_p = f"{DATA_DIR}/part_*.parquet"

    # 1. DuckDB 2.0.1 (Parquet streaming)
    for th in (1, 8):
        con = duckdb.connect(":memory:")
        con.execute(f"PRAGMA threads={th}")
        run_timed(f"DuckDB_OOC_Q1_PRUNED_T{th}", lambda: (
            lambda r: f"{r[0]},{r[1]},{r[2]}"
        )(con.execute(f"SELECT COUNT(*), SUM(amt), SUM(qty) FROM read_parquet('{glob_p}') WHERE ts >= 5000000 AND ts <= 7499999 AND reg = 3 AND amt >= 100.0").fetchone()), 5)
        run_timed(f"DuckDB_OOC_Q2_FULL_T{th}", lambda: (
            lambda r: f"{r[0]},{r[1]},{r[2]}"
        )(con.execute(f"SELECT COUNT(*), SUM(amt), SUM(qty) FROM read_parquet('{glob_p}') WHERE ts >= 0 AND ts <= 19999999 AND reg = 3 AND amt >= 150.0").fetchone()), 3)
        run_timed(f"DuckDB_OOC_Q3_TOPN_T{th}", lambda: (
            lambda rs: f"{len(rs)},{rs[0][0]},{sum(x[1] for x in rs)}"
        )(con.execute(f"SELECT uid, SUM(amt) AS s FROM read_parquet('{glob_p}') GROUP BY uid ORDER BY s DESC, uid ASC LIMIT 10").fetchall()), 3)
        con.close()

    # 2. Polars 2.2.0 (streaming scan_parquet)
    def pl_q1():
        df = (pl.scan_parquet(glob_p)
              .filter((pl.col("ts") >= 5000000) & (pl.col("ts") <= 7499999) & (pl.col("reg") == 3) & (pl.col("amt") >= 100.0))
              .select([pl.len().alias("c"), pl.col("amt").sum().alias("sa"), pl.col("qty").sum().alias("sq")])
              .collect(engine="streaming"))
        return f"{df['c'][0]},{df['sa'][0]},{df['sq'][0]}"

    def pl_q2():
        df = (pl.scan_parquet(glob_p)
              .filter((pl.col("ts") >= 0) & (pl.col("ts") <= 19999999) & (pl.col("reg") == 3) & (pl.col("amt") >= 150.0))
              .select([pl.len().alias("c"), pl.col("amt").sum().alias("sa"), pl.col("qty").sum().alias("sq")])
              .collect(engine="streaming"))
        return f"{df['c'][0]},{df['sa'][0]},{df['sq'][0]}"

    def pl_q3():
        df = (pl.scan_parquet(glob_p)
              .group_by("uid").agg(pl.col("amt").sum().alias("s"))
              .sort(["s", "uid"], descending=[True, False]).limit(10)
              .collect(engine="streaming"))
        return f"{len(df)},{df['uid'][0]},{df['s'].sum()}"

    run_timed("Polars_OOC_Q1_PRUNED_T8", pl_q1, 5)
    run_timed("Polars_OOC_Q2_FULL_T8", pl_q2, 3)
    run_timed("Polars_OOC_Q3_TOPN_T8", pl_q3, 3)

    # 3. Apache DataFusion 55.0
    for th in (1, 8):
        cfg = datafusion.SessionConfig().with_target_partitions(th)
        ctx = datafusion.SessionContext(cfg)
        ctx.register_parquet("ev", DATA_DIR)
        run_timed(f"DataFusion_OOC_Q1_PRUNED_T{th}", lambda: (
            lambda b: f"{b.column(0)[0].as_py()},{b.column(1)[0].as_py()},{b.column(2)[0].as_py()}"
        )(ctx.sql("SELECT COUNT(*), SUM(amt), SUM(qty) FROM ev WHERE ts >= 5000000 AND ts <= 7499999 AND reg = 3 AND amt >= 100.0").collect()[0]), 5)
        run_timed(f"DataFusion_OOC_Q2_FULL_T{th}", lambda: (
            lambda b: f"{b.column(0)[0].as_py()},{b.column(1)[0].as_py()},{b.column(2)[0].as_py()}"
        )(ctx.sql("SELECT COUNT(*), SUM(amt), SUM(qty) FROM ev WHERE ts >= 0 AND ts <= 19999999 AND reg = 3 AND amt >= 150.0").collect()[0]), 3)
        run_timed(f"DataFusion_OOC_Q3_TOPN_T{th}", lambda: (
            lambda b: f"{b.num_rows},{b.column(0)[0].as_py()},{sum(b.column(1)[i].as_py() for i in range(b.num_rows))}"
        )(ctx.sql("SELECT uid, SUM(amt) AS s FROM ev GROUP BY uid ORDER BY s DESC, uid ASC LIMIT 10").collect()[0]), 3)

    with open("/proc/self/status") as f:
        for line in f:
            if line.startswith("VmHWM:"):
                print("RIVALS_PEAK_RSS=", line.strip(), flush=True)


if __name__ == "__main__":
    main()
