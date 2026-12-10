#!/usr/bin/env python3
"""Wave 4 (M3) 16M-Row Scale-Out Rival Benchmark (DuckDB 2.0.1, Polars 2.2.0, DataFusion 55.0, T=1 & T=8)."""
import statistics
import time
import numpy as np
import pyarrow as pa
import duckdb
import polars as pl
import datafusion


def run_timed(label, fn, iters=5):
    chk = fn()
    ts = []
    for _ in range(iters):
        t0 = time.perf_counter()
        chk = fn()
        ts.append((time.perf_counter() - t0) * 1000.0)
    print(f"BENCH| {label:28s} |p50_ms= {statistics.median(ts):8.3f} |chk= {chk}", flush=True)


def main():
    N = 16_000_000
    g = np.arange(N, dtype=np.int64)
    uid = ((g * 2654435761) & 2147483647) % 200_000
    reg = (g & 15).astype(np.int32)
    amt = 10.0 + ((g * 17) % 1000).astype(np.float64) * 0.25
    qty = (1 + (g % 20)).astype(np.int32)
    tbl = pa.table({"ts": g, "uid": uid, "reg": reg, "amt": amt, "qty": qty})
    df_pl = pl.from_arrow(tbl)

    for th in (1, 8):
        con = duckdb.connect(":memory:")
        con.execute(f"PRAGMA threads={th}")
        con.register("ev", tbl)
        run_timed(f"DuckDB_M3_Q1_T{th}", lambda: (
            lambda r: f"{r[0]},{r[1]},{r[2]}"
        )(con.execute("SELECT COUNT(*), SUM(amt), SUM(qty) FROM ev WHERE ts >= 4000000 AND ts <= 11999999 AND reg = 3 AND amt >= 100.0").fetchone()), 5)
        run_timed(f"DuckDB_M3_TOPN_T{th}", lambda: (
            lambda rs: f"{len(rs)},{rs[0][0]},{sum(x[1] for x in rs)}"
        )(con.execute("SELECT uid, SUM(amt) AS s FROM ev GROUP BY uid ORDER BY s DESC, uid ASC LIMIT 10").fetchall()), 3)
        con.close()

    run_timed("Polars_M3_Q1_T8", lambda: (
        lambda df: f"{df['c'][0]},{df['sa'][0]},{df['sq'][0]}"
    )(df_pl.filter((pl.col("ts") >= 4000000) & (pl.col("ts") <= 11999999) & (pl.col("reg") == 3) & (pl.col("amt") >= 100.0))
      .select([pl.len().alias("c"), pl.col("amt").sum().alias("sa"), pl.col("qty").sum().alias("sq")])), 5)
    run_timed("Polars_M3_TOPN_T8", lambda: (
        lambda df: f"{len(df)},{df['uid'][0]},{df['s'].sum()}"
    )(df_pl.group_by("uid").agg(pl.col("amt").sum().alias("s")).sort(["s", "uid"], descending=[True, False]).limit(10)), 3)

    for th in (1, 8):
        ctx = datafusion.SessionContext(datafusion.SessionConfig().with_target_partitions(th))
        ctx.register_record_batches("ev", [tbl.to_batches()])
        run_timed(f"DataFusion_M3_Q1_T{th}", lambda: (
            lambda b: f"{b.column(0)[0].as_py()},{b.column(1)[0].as_py()},{b.column(2)[0].as_py()}"
        )(ctx.sql("SELECT COUNT(*), SUM(amt), SUM(qty) FROM ev WHERE ts >= 4000000 AND ts <= 11999999 AND reg = 3 AND amt >= 100.0").collect()[0]), 5)
        run_timed(f"DataFusion_M3_TOPN_T{th}", lambda: (
            lambda b: f"{b.num_rows},{b.column(0)[0].as_py()},{sum(b.column(1)[i].as_py() for i in range(b.num_rows))}"
        )(ctx.sql("SELECT uid, SUM(amt) AS s FROM ev GROUP BY uid ORDER BY s DESC, uid ASC LIMIT 10").collect()[0]), 3)


if __name__ == "__main__":
    main()
