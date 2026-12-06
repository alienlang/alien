#!/usr/bin/env python3
"""Wave 7B Disk-Spilling Rivals Benchmark (DuckDB 1.4.5 with memory_limit='128MB' & DataFusion 50.1.0)
on the EXACT same 4,000,000-row streaming spill workload as bench/dw/bench_w7b_spill.aln."""
import os, time, tempfile
import numpy as np
import pyarrow as pa
import pyarrow.parquet as pq
import duckdb, datafusion

def main():
    d = "/tmp/alien-dw-w7"
    lpq = os.path.join(d, "w7b_left_4m.parquet")
    rpq = os.path.join(d, "w7b_right_400k.parquet")
    g_l = np.arange(4_000_000, dtype=np.int64)
    ltbl = pa.table({"k": pa.array((g_l * 31) % 500000), "v": pa.array(np.full(4_000_000, 1.5, dtype=np.float64))})
    pq.write_table(ltbl, lpq, compression="NONE")
    del g_l, ltbl
    g_r = np.arange(400_000, dtype=np.int64)
    rtbl = pa.table({"k": pa.array(g_r % 200000), "v": pa.array(np.full(400_000, 2.0, dtype=np.float64))})
    pq.write_table(rtbl, rpq, compression="NONE")
    del g_r, rtbl

    # DuckDB T=1 under 128MB memory cap + disk temp_directory
    with tempfile.TemporaryDirectory(dir=d) as td:
        con = duckdb.connect(":memory:")
        con.execute("SET threads=1")
        con.execute("SET memory_limit='128MB'")
        con.execute(f"SET temp_directory='{td}'")
        t0 = time.perf_counter()
        r_ha = con.execute(f"SELECT COUNT(*), SUM(s) FROM (SELECT k, SUM(v) AS s FROM read_parquet('{lpq}') GROUP BY k)").fetchone()
        ms_ha = (time.perf_counter() - t0) * 1000.0
        t1 = time.perf_counter()
        r_gj = con.execute(f"SELECT COUNT(*), SUM(l.v * r.v) FROM read_parquet('{lpq}') l JOIN read_parquet('{rpq}') r ON l.k = r.k").fetchone()
        ms_gj = (time.perf_counter() - t1) * 1000.0
        con.close()
    print(f"SPILL_DUCKDB|W7B_STREAM_SPILL_HAGG_4M|ms={ms_ha:.3f}|groups={r_ha[0]}|sum={r_ha[1]}")
    print(f"SPILL_DUCKDB|W7B_STREAM_SPILL_JOIN_4M|ms={ms_gj:.3f}|matches={r_gj[0]}|sum={r_gj[1]}")

    # DataFusion T=1 reading Parquet from disk
    cfg = datafusion.SessionConfig().with_target_partitions(1)
    ctx = datafusion.SessionContext(cfg)
    ctx.register_parquet("ltbl", lpq)
    ctx.register_parquet("rtbl", rpq)
    t0 = time.perf_counter()
    df_ha = ctx.sql("SELECT COUNT(*), SUM(s) FROM (SELECT k, SUM(v) AS s FROM ltbl GROUP BY k)").collect()
    ms_df_ha = (time.perf_counter() - t0) * 1000.0
    t1 = time.perf_counter()
    df_gj = ctx.sql("SELECT COUNT(*), SUM(l.v * r.v) FROM ltbl l JOIN rtbl r ON l.k = r.k").collect()
    ms_df_gj = (time.perf_counter() - t1) * 1000.0
    print(f"SPILL_DATAFUSION|W7B_STREAM_SPILL_HAGG_4M|ms={ms_df_ha:.3f}|rows={df_ha[0].to_pydict()}")
    print(f"SPILL_DATAFUSION|W7B_STREAM_SPILL_JOIN_4M|ms={ms_df_gj:.3f}|rows={df_gj[0].to_pydict()}")
    os.unlink(lpq)
    os.unlink(rpq)

if __name__ == "__main__":
    main()
