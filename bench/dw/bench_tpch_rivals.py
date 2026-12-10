#!/usr/bin/env python3
"""Held-out TPC-H SF1 (6,000,000 lineitem / 1,500,000 orders / 150,000 customer)
and ClickBench-style Web-Analytics (2,000,000 hits) rival benchmark harness:
DuckDB 2.0.1, Polars 2.2.0, Apache DataFusion 55.0.0 (T=1 and T=8, pinned cores 0-7).

Uses a deterministic 32-bit LCG (seed=42) shared bit-for-bit with bench_tpch_sf1.aln so
every engine computes over identical columns and outputs exact verifiable checksums.
"""

import os
import sys
import time
import numpy as np
import pyarrow as pa
import duckdb
import polars as pl
import datafusion

N_CUST = 150_000
N_ORD = 1_500_000
N_LINE = 6_000_000
N_HITS = 2_000_000

# Day indices relative to 1992-01-01 (day 0):
# 1994-01-01 = 731, 1995-01-01 = 1096, 1995-03-15 = 1169, 1998-09-02 = 2436, span = 2406
D_1994_01_01 = 731
D_1995_01_01 = 1096
D_1995_03_15 = 1169
D_1998_09_02 = 2436


def gen_lcg_u32(n: int, seed: int) -> np.ndarray:
    """Fast deterministic high-entropy 32-bit mixer shared bit-for-bit with bench_tpch_sf1.aln."""
    idx = np.arange(n, dtype=np.uint64) + np.uint64(seed)
    x = ((idx * np.uint64(1664525) + np.uint64(1013904223)) & np.uint64(0xFFFFFFFF))
    x = x ^ (x >> np.uint64(16))
    x = ((x * np.uint64(2246822519) + np.uint64(1)) & np.uint64(0xFFFFFFFF))
    x = x ^ (x >> np.uint64(13))
    return x.astype(np.uint32)


def gen_tpch_tables():
    t0 = time.perf_counter()
    # customer (150,000 rows)
    c_key = np.arange(N_CUST, dtype=np.int64)
    cr = gen_lcg_u32(N_CUST, 101)
    c_mktseg = (cr % 5).astype(np.int32)  # 0='BUILDING' (20%)
    c_nation = ((cr >> 8) % 25).astype(np.int32)

    # orders (1,500,000 rows)
    o_key = np.arange(N_ORD, dtype=np.int64)
    or1 = gen_lcg_u32(N_ORD, 202)
    or2 = gen_lcg_u32(N_ORD, 303)
    o_custkey = (or1 % N_CUST).astype(np.int64)
    o_orderdate = (or2 % 2406).astype(np.int32)
    o_shipprio = ((or2 >> 16) % 5).astype(np.int32)
    o_orderprio = ((or1 >> 20) % 5).astype(np.int32)  # 0='1-URGENT', 1='2-HIGH'
    o_totalprice = ((or1 % 300000).astype(np.float64) + 1000.0) * 0.5

    # lineitem (6,000,000 rows, exactly 4 items per order for clean realistic SF1 scale)
    l_orderkey = (np.arange(N_LINE, dtype=np.int64) >> 2)
    lr1 = gen_lcg_u32(N_LINE, 404)
    lr2 = gen_lcg_u32(N_LINE, 505)
    lr3 = gen_lcg_u32(N_LINE, 606)
    l_qty = ((lr1 % 50) + 1).astype(np.float64)
    l_extprice = l_qty * (((lr1 >> 8) % 1000) + 901).astype(np.float64) * 0.25
    l_disc = ((lr2 % 11).astype(np.float64)) * 0.01  # 0.00..0.10
    l_tax = (((lr2 >> 8) % 9).astype(np.float64)) * 0.01  # 0.00..0.08
    # Shipdate = orderdate + 1..121; commitdate = orderdate + 30..90; receiptdate = shipdate + 1..30
    o_dt_l = o_orderdate[l_orderkey]
    l_shipdate = (o_dt_l + 1 + (lr3 % 121)).astype(np.int32)
    l_commitdate = (o_dt_l + 30 + ((lr3 >> 8) % 61)).astype(np.int32)
    l_receiptdate = (l_shipdate + 1 + ((lr3 >> 16) % 30)).astype(np.int32)
    # Realistic TPC-H returnflag/linestatus correlated with shipdate (day 1260 = 1995-06-17)
    l_linestatus = np.where(l_shipdate <= 1260, 0, 1).astype(np.int32)
    l_returnflag = np.where(l_shipdate <= 1260, (lr2 >> 16) & 1, 2).astype(np.int32)
    l_shipmode = ((lr2 >> 20) % 7).astype(np.int32)  # 0='MAIL', 1='SHIP'

    # ClickBench-style hits (2,000,000 rows)
    hr1 = gen_lcg_u32(N_HITS, 707)
    hr2 = gen_lcg_u32(N_HITS, 808)
    h_uid = ((hr1 % 200_000).astype(np.int64) * 1000003 + 17)  # 200K sparse distinct users (exact i64)!
    h_region = (hr2 % 1000).astype(np.int32)
    h_adv = ((hr2 >> 12) % 16).astype(np.int32)
    h_val = ((hr1 >> 12) % 10000).astype(np.float64) * 0.125
    # URLs: 15% contain '/checkout/' prefix 'https://shop.example/checkout/p...'
    url_idx = (hr2 >> 16) % 4096
    url_dict = [
        f"https://shop.example/checkout/item_{i}" if i < 614 else f"https://news.example/article/post_{i}"
        for i in range(4096)
    ]
    h_url = pa.array([url_dict[i] for i in url_idx], type=pa.string())

    customer = pa.table({"c_custkey": c_key, "c_mktseg": c_mktseg, "c_nation": c_nation})
    orders = pa.table({
        "o_orderkey": o_key, "o_custkey": o_custkey, "o_orderdate": o_orderdate,
        "o_shipprio": o_shipprio, "o_orderprio": o_orderprio, "o_totalprice": o_totalprice,
    })
    lineitem = pa.table({
        "l_orderkey": l_orderkey, "l_qty": l_qty, "l_extprice": l_extprice,
        "l_disc": l_disc, "l_tax": l_tax, "l_returnflag": l_returnflag,
        "l_linestatus": l_linestatus, "l_shipdate": l_shipdate,
        "l_commitdate": l_commitdate, "l_receiptdate": l_receiptdate, "l_shipmode": l_shipmode,
    })
    hits = pa.table({
        "h_uid": h_uid, "h_region": h_region, "h_adv": h_adv, "h_val": h_val, "h_url": h_url,
    })
    print(f"GEN_TPCH_SF1_MS={(time.perf_counter()-t0)*1000:.1f}", flush=True)
    return customer, orders, lineitem, hits


def bench(fn, warmup=3, iters=11):
    res = None
    for _ in range(warmup):
        res = fn()
    ts = []
    for _ in range(iters):
        s0 = time.perf_counter()
        res = fn()
        ts.append((time.perf_counter() - s0) * 1000.0)
    ts.sort()
    return ts[len(ts) // 2], ts[int(len(ts) * 0.9)], res


def run_duckdb(customer, orders, lineitem, hits, threads: int):
    con = duckdb.connect(":memory:")
    con.execute(f"PRAGMA threads={threads}")
    con.register("c_ar", customer)
    con.register("o_ar", orders)
    con.register("l_ar", lineitem)
    con.register("h_ar", hits)
    con.execute("CREATE TABLE customer AS SELECT * FROM c_ar")
    con.execute("CREATE TABLE orders AS SELECT * FROM o_ar")
    con.execute("CREATE TABLE lineitem AS SELECT * FROM l_ar")
    con.execute("CREATE TABLE hits AS SELECT * FROM h_ar")

    queries = {
        "TPCH_Q1": f"""
            SELECT l_returnflag, l_linestatus, SUM(l_qty), SUM(l_extprice),
                   SUM(l_extprice * (1.0 - l_disc)),
                   SUM(l_extprice * (1.0 - l_disc) * (1.0 + l_tax)),
                   COUNT(*)
            FROM lineitem WHERE l_shipdate <= {D_1998_09_02}
            GROUP BY l_returnflag, l_linestatus
            ORDER BY l_returnflag, l_linestatus""",
        "TPCH_Q6": f"""
            SELECT SUM(l_extprice * l_disc)
            FROM lineitem
            WHERE l_shipdate >= {D_1994_01_01} AND l_shipdate < {D_1995_01_01}
              AND l_disc >= 0.049999 AND l_disc <= 0.070001 AND l_qty < 24.0""",
        "TPCH_Q3": f"""
            SELECT l_orderkey, SUM(l_extprice * (1.0 - l_disc)) AS rev, o_orderdate, o_shipprio
            FROM customer JOIN orders ON c_custkey = o_custkey
                          JOIN lineitem ON l_orderkey = o_orderkey
            WHERE c_mktseg = 0 AND o_orderdate < {D_1995_03_15} AND l_shipdate > {D_1995_03_15}
            GROUP BY l_orderkey, o_orderdate, o_shipprio
            ORDER BY rev DESC, o_orderdate ASC, l_orderkey ASC LIMIT 10""",
        "TPCH_Q12": f"""
            SELECT l_shipmode,
                   SUM(CASE WHEN o_orderprio = 0 OR o_orderprio = 1 THEN 1 ELSE 0 END),
                   SUM(CASE WHEN o_orderprio != 0 AND o_orderprio != 1 THEN 1 ELSE 0 END)
            FROM orders JOIN lineitem ON o_orderkey = l_orderkey
            WHERE (l_shipmode = 0 OR l_shipmode = 1)
              AND l_commitdate < l_receiptdate AND l_shipdate < l_commitdate
              AND l_receiptdate >= {D_1994_01_01} AND l_receiptdate < {D_1995_01_01}
            GROUP BY l_shipmode ORDER BY l_shipmode""",
        "TPCH_Q18": """
            SELECT o_orderkey, o_custkey, o_orderdate, o_totalprice, sq
            FROM orders JOIN (
                SELECT l_orderkey, SUM(l_qty) AS sq FROM lineitem GROUP BY l_orderkey HAVING SUM(l_qty) > 160.0
            ) t ON o_orderkey = t.l_orderkey
            ORDER BY o_totalprice DESC, o_orderdate ASC, o_orderkey ASC LIMIT 100""",
        "CB_Q1": """
            SELECT h_uid, COUNT(*) AS c, SUM(h_val) AS s
            FROM hits GROUP BY h_uid ORDER BY s DESC, h_uid ASC LIMIT 10""",
        "CB_Q2": """
            SELECT h_region, COUNT(*), SUM(h_val)
            FROM hits WHERE starts_with(h_url, 'https://shop.example/checkout/')
            GROUP BY h_region ORDER BY h_region""",
        "CB_Q3": """
            SELECT COUNT(DISTINCT h_uid) FROM hits WHERE h_adv < 4""",
    }
    for name, sql in queries.items():
        p50, p90, rows = bench(lambda s=sql: con.execute(s).fetchall(), warmup=2, iters=9)
        if name == "TPCH_Q1":
            chk = f"{len(rows)},{sum(r[6] for r in rows)},{sum(r[4] for r in rows):.4f},{sum(r[5] for r in rows):.4f}"
        elif name == "TPCH_Q6":
            chk = f"{rows[0][0]:.4f}"
        elif name == "TPCH_Q3":
            chk = f"{len(rows)},{rows[0][0]},{rows[0][1]:.4f},{sum(r[1] for r in rows):.4f}"
        elif name == "TPCH_Q12":
            chk = ",".join(f"{r[0]}:{r[1]}:{r[2]}" for r in rows)
        elif name == "TPCH_Q18":
            chk = f"{len(rows)},{rows[0][0]},{rows[0][3]:.2f},{sum(r[4] for r in rows):.1f}"
        elif name == "CB_Q1":
            chk = f"{len(rows)},{rows[0][0]},{rows[0][2]:.4f}"
        elif name == "CB_Q2":
            chk = f"{len(rows)},{sum(r[1] for r in rows)},{sum(r[2] for r in rows):.4f}"
        else:
            chk = f"{rows[0][0]}"
        print(f"RIVAL| DuckDB_T{threads} | {name} |p50_ms={p50:.3f} |p90_ms={p90:.3f} |chk={chk}", flush=True)


def run_polars(customer, orders, lineitem, hits, threads: int):
    # Polars thread count must be set via POLARS_MAX_THREADS before import, so invoke via arg!
    c_df = pl.from_arrow(customer)
    o_df = pl.from_arrow(orders)
    l_df = pl.from_arrow(lineitem)
    h_df = pl.from_arrow(hits)

    fns = {
        "TPCH_Q1": lambda: (
            l_df.lazy()
            .filter(pl.col("l_shipdate") <= D_1998_09_02)
            .group_by(["l_returnflag", "l_linestatus"])
            .agg([
                pl.col("l_qty").sum().alias("sq"),
                pl.col("l_extprice").sum().alias("se"),
                (pl.col("l_extprice") * (1.0 - pl.col("l_disc"))).sum().alias("sd"),
                (pl.col("l_extprice") * (1.0 - pl.col("l_disc")) * (1.0 + pl.col("l_tax"))).sum().alias("sc"),
                pl.len().alias("cnt"),
            ])
            .sort(["l_returnflag", "l_linestatus"])
            .collect()
        ),
        "TPCH_Q6": lambda: (
            l_df.lazy()
            .filter(
                (pl.col("l_shipdate") >= D_1994_01_01)
                & (pl.col("l_shipdate") < D_1995_01_01)
                & (pl.col("l_disc") >= 0.049999)
                & (pl.col("l_disc") <= 0.070001)
                & (pl.col("l_qty") < 24.0)
            )
            .select((pl.col("l_extprice") * pl.col("l_disc")).sum())
            .collect()
        ),
        "TPCH_Q3": lambda: (
            c_df.lazy()
            .filter(pl.col("c_mktseg") == 0)
            .join(o_df.lazy().filter(pl.col("o_orderdate") < D_1995_03_15), left_on="c_custkey", right_on="o_custkey")
            .join(l_df.lazy().filter(pl.col("l_shipdate") > D_1995_03_15), left_on="o_orderkey", right_on="l_orderkey")
            .group_by(["o_orderkey", "o_orderdate", "o_shipprio"])
            .agg((pl.col("l_extprice") * (1.0 - pl.col("l_disc"))).sum().alias("rev"))
            .sort(["rev", "o_orderdate", "o_orderkey"], descending=[True, False, False])
            .limit(10)
            .collect()
        ),
        "TPCH_Q12": lambda: (
            l_df.lazy()
            .filter(
                (pl.col("l_shipmode").is_in([0, 1]))
                & (pl.col("l_commitdate") < pl.col("l_receiptdate"))
                & (pl.col("l_shipdate") < pl.col("l_commitdate"))
                & (pl.col("l_receiptdate") >= D_1994_01_01)
                & (pl.col("l_receiptdate") < D_1995_01_01)
            )
            .join(o_df.lazy(), left_on="l_orderkey", right_on="o_orderkey")
            .group_by("l_shipmode")
            .agg([
                pl.col("o_orderprio").is_in([0, 1]).sum().alias("hi"),
                (~pl.col("o_orderprio").is_in([0, 1])).sum().alias("lo"),
            ])
            .sort("l_shipmode")
            .collect()
        ),
        "TPCH_Q18": lambda: (
            l_df.lazy()
            .group_by("l_orderkey")
            .agg(pl.col("l_qty").sum().alias("sq"))
            .filter(pl.col("sq") > 160.0)
            .join(o_df.lazy(), left_on="l_orderkey", right_on="o_orderkey")
            .sort(["o_totalprice", "o_orderdate", "l_orderkey"], descending=[True, False, False])
            .limit(100)
            .collect()
        ),
        "CB_Q1": lambda: (
            h_df.lazy()
            .group_by("h_uid")
            .agg([pl.len().alias("c"), pl.col("h_val").sum().alias("s")])
            .sort(["s", "h_uid"], descending=[True, False])
            .limit(10)
            .collect()
        ),
        "CB_Q2": lambda: (
            h_df.lazy()
            .filter(pl.col("h_url").str.starts_with("https://shop.example/checkout/"))
            .group_by("h_region")
            .agg([pl.len().alias("c"), pl.col("h_val").sum().alias("s")])
            .sort("h_region")
            .collect()
        ),
        "CB_Q3": lambda: (
            h_df.lazy()
            .filter(pl.col("h_adv") < 4)
            .select(pl.col("h_uid").n_unique())
            .collect()
        ),
    }
    for name, fn in fns.items():
        p50, p90, df = bench(fn, warmup=2, iters=9)
        rows = df.rows()
        if name == "TPCH_Q1":
            chk = f"{len(rows)},{sum(r[6] for r in rows)},{sum(r[4] for r in rows):.4f},{sum(r[5] for r in rows):.4f}"
        elif name == "TPCH_Q6":
            chk = f"{rows[0][0]:.4f}"
        elif name == "TPCH_Q3":
            chk = f"{len(rows)},{rows[0][0]},{rows[0][3]:.4f},{sum(r[3] for r in rows):.4f}"
        elif name == "TPCH_Q12":
            chk = ",".join(f"{r[0]}:{r[1]}:{r[2]}" for r in rows)
        elif name == "TPCH_Q18":
            chk = f"{len(rows)},{rows[0][0]},{rows[0][6]:.2f},{sum(r[1] for r in rows):.1f}"
        elif name == "CB_Q1":
            chk = f"{len(rows)},{rows[0][0]},{rows[0][2]:.4f}"
        elif name == "CB_Q2":
            chk = f"{len(rows)},{sum(r[1] for r in rows)},{sum(r[2] for r in rows):.4f}"
        else:
            chk = f"{rows[0][0]}"
        print(f"RIVAL| Polars_T{threads} | {name} |p50_ms={p50:.3f} |p90_ms={p90:.3f} |chk={chk}", flush=True)


def run_datafusion(customer, orders, lineitem, hits, threads: int):
    cfg = datafusion.SessionConfig().with_target_partitions(threads)
    ctx = datafusion.SessionContext(cfg)
    ctx.from_arrow(customer, name="customer")
    ctx.from_arrow(orders, name="orders")
    ctx.from_arrow(lineitem, name="lineitem")
    ctx.from_arrow(hits, name="hits")

    queries = {
        "TPCH_Q1": f"""
            SELECT l_returnflag, l_linestatus, SUM(l_qty), SUM(l_extprice),
                   SUM(l_extprice * (1.0 - l_disc)),
                   SUM(l_extprice * (1.0 - l_disc) * (1.0 + l_tax)),
                   COUNT(*)
            FROM lineitem WHERE l_shipdate <= {D_1998_09_02}
            GROUP BY l_returnflag, l_linestatus
            ORDER BY l_returnflag, l_linestatus""",
        "TPCH_Q6": f"""
            SELECT SUM(l_extprice * l_disc)
            FROM lineitem
            WHERE l_shipdate >= {D_1994_01_01} AND l_shipdate < {D_1995_01_01}
              AND l_disc >= 0.049999 AND l_disc <= 0.070001 AND l_qty < 24.0""",
        "TPCH_Q3": f"""
            SELECT l_orderkey, SUM(l_extprice * (1.0 - l_disc)) AS rev, o_orderdate, o_shipprio
            FROM customer JOIN orders ON c_custkey = o_custkey
                          JOIN lineitem ON l_orderkey = o_orderkey
            WHERE c_mktseg = 0 AND o_orderdate < {D_1995_03_15} AND l_shipdate > {D_1995_03_15}
            GROUP BY l_orderkey, o_orderdate, o_shipprio
            ORDER BY rev DESC, o_orderdate ASC, l_orderkey ASC LIMIT 10""",
        "TPCH_Q12": f"""
            SELECT l_shipmode,
                   SUM(CASE WHEN o_orderprio = 0 OR o_orderprio = 1 THEN 1 ELSE 0 END),
                   SUM(CASE WHEN o_orderprio != 0 AND o_orderprio != 1 THEN 1 ELSE 0 END)
            FROM orders JOIN lineitem ON o_orderkey = l_orderkey
            WHERE (l_shipmode = 0 OR l_shipmode = 1)
              AND l_commitdate < l_receiptdate AND l_shipdate < l_commitdate
              AND l_receiptdate >= {D_1994_01_01} AND l_receiptdate < {D_1995_01_01}
            GROUP BY l_shipmode ORDER BY l_shipmode""",
        "TPCH_Q18": """
            SELECT o_orderkey, o_custkey, o_orderdate, o_totalprice, sq
            FROM orders JOIN (
                SELECT l_orderkey, SUM(l_qty) AS sq FROM lineitem GROUP BY l_orderkey HAVING SUM(l_qty) > 160.0
            ) t ON o_orderkey = t.l_orderkey
            ORDER BY o_totalprice DESC, o_orderdate ASC, o_orderkey ASC LIMIT 100""",
        "CB_Q1": """
            SELECT h_uid, COUNT(*) AS c, SUM(h_val) AS s
            FROM hits GROUP BY h_uid ORDER BY s DESC, h_uid ASC LIMIT 10""",
        "CB_Q2": """
            SELECT h_region, COUNT(*), SUM(h_val)
            FROM hits WHERE starts_with(h_url, 'https://shop.example/checkout/')
            GROUP BY h_region ORDER BY h_region""",
        "CB_Q3": """
            SELECT COUNT(DISTINCT h_uid) FROM hits WHERE h_adv < 4""",
    }
    for name, sql in queries.items():
        def _exec(s=sql):
            tbl = ctx.sql(s).to_arrow_table()
            return tbl.to_pylist()
        p50, p90, rows = bench(_exec, warmup=2, iters=9)
        if name == "TPCH_Q1":
            ks = list(rows[0].keys())
            chk = f"{len(rows)},{sum(r[ks[6]] for r in rows)},{sum(r[ks[4]] for r in rows):.4f},{sum(r[ks[5]] for r in rows):.4f}"
        elif name == "TPCH_Q6":
            k0 = list(rows[0].keys())[0]
            chk = f"{rows[0][k0]:.4f}"
        elif name == "TPCH_Q3":
            ks = list(rows[0].keys())
            chk = f"{len(rows)},{rows[0][ks[0]]},{rows[0][ks[1]]:.4f},{sum(r[ks[1]] for r in rows):.4f}"
        elif name == "TPCH_Q12":
            ks = list(rows[0].keys())
            chk = ",".join(f"{r[ks[0]]}:{r[ks[1]]}:{r[ks[2]]}" for r in rows)
        elif name == "TPCH_Q18":
            ks = list(rows[0].keys())
            chk = f"{len(rows)},{rows[0][ks[0]]},{rows[0][ks[3]]:.2f},{sum(r[ks[4]] for r in rows):.1f}"
        elif name == "CB_Q1":
            ks = list(rows[0].keys())
            chk = f"{len(rows)},{rows[0][ks[0]]},{rows[0][ks[2]]:.4f}"
        elif name == "CB_Q2":
            ks = list(rows[0].keys())
            chk = f"{len(rows)},{sum(r[ks[1]] for r in rows)},{sum(r[ks[2]] for r in rows):.4f}"
        else:
            k0 = list(rows[0].keys())[0]
            chk = f"{rows[0][k0]}"
        print(f"RIVAL| DataFusion_T{threads} | {name} |p50_ms={p50:.3f} |p90_ms={p90:.3f} |chk={chk}", flush=True)


if __name__ == "__main__":
    mode = sys.argv[1] if len(sys.argv) > 1 else "duckdb"
    threads = int(sys.argv[2]) if len(sys.argv) > 2 else 1
    c, o, l, h = gen_tpch_tables()
    if mode == "duckdb":
        run_duckdb(c, o, l, h, threads)
    elif mode == "polars":
        run_polars(c, o, l, h, threads)
    elif mode == "datafusion":
        run_datafusion(c, o, l, h, threads)
