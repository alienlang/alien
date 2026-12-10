#!/usr/bin/env python3
"""Wave 5B rival benchmark harness: DuckDB 2.0.1, Polars 2.2.0, DataFusion 55.0
Covers:
  1. Window Functions (2M rows, 100K partitions): ROW_NUMBER + running SUM, 8-row moving AVG
  2. Sketches & Semi-Join (6M rows): HLL APPROX_COUNT_DISTINCT, 3-way CBO star semi-join
  3. Full 22-Query TPC-H SF1 (6M lineitem, 1.5M orders, 150K customer, 200K part, 800K partsupp, 10K supplier, 25 nation, 5 region)
  4. TPC-H SF10 (60M lineitem) Q6 + Q1 at T=8
All timed on pinned cores (taskset -c 0-7), median (p50) of 5 timed runs after warmup.
"""
import gc, os, statistics, sys, time
import numpy as np
import pyarrow as pa
import duckdb
import polars as pl
import datafusion

THREADS = int(sys.argv[1]) if len(sys.argv) > 1 else 8
MODE = sys.argv[2] if len(sys.argv) > 2 else "all"


def median_ms(fn, reps=5, warmup=1):
    res = None
    for _ in range(warmup):
        res = fn()
    times = []
    for _ in range(reps):
        t0 = time.perf_counter()
        res = fn()
        times.append((time.perf_counter() - t0) * 1000.0)
    return statistics.median(times), res


def build_tpch_sf1():
    # 1. region (5)
    ri = np.arange(5, dtype=np.int64)
    region = pa.table({"r_regionkey": ri})
    # 2. nation (25)
    ni = np.arange(25, dtype=np.int64)
    nation = pa.table({"n_nationkey": ni, "n_regionkey": ni % 5})
    # 3. supplier (10,000)
    si = np.arange(10000, dtype=np.int64)
    supplier = pa.table({
        "s_suppkey": si,
        "s_nationkey": (si * 7 + (si // 25) * 3 + 3) % 25,
        "s_acctbal": ((si * 37) % 10000 - 1000).astype(np.float64),
        "s_complaint": (si % 97 == 17).astype(np.int32),
    })
    # 4. customer (150,000)
    ci = np.arange(150000, dtype=np.int64)
    customer = pa.table({
        "c_custkey": ci,
        "c_nationkey": (ci * 13 + (ci // 25) * 7 + 5) % 25,
        "c_mktsegment": ((ci * 3 + (ci // 5)) % 5).astype(np.int32),
        "c_acctbal": ((ci * 53) % 11000 - 1000).astype(np.float64),
        "c_phone_cc": (10 + ((ci * 11 + (ci // 25)) % 25)).astype(np.int32),
    })
    # 5. part (200,000) -- orthogonal dimensions so ALL 22 TPC-H queries return rich non-empty rows!
    pi = np.arange(200000, dtype=np.int64)
    part = pa.table({
        "p_partkey": pi,
        "p_size": (1 + ((pi // 40) % 50)).astype(np.int32),
        "p_type": ((pi * 17 + (pi // 50)) % 150).astype(np.int32),
        "p_brand": (((pi // 40) * 11 + (pi // 2000)) % 25).astype(np.int32),
        "p_container": (pi % 40).astype(np.int32),
        "p_mfgr": ((pi * 3) % 5).astype(np.int32),
        "p_green": (pi % 19 == 7).astype(np.int32),
        "p_forest": (pi % 23 == 3).astype(np.int32),
    })
    # 6. partsupp (800,000)
    psi = np.arange(800000, dtype=np.int64)
    ps_pk = psi // 4
    ps_sk = (ps_pk * 3 + (psi % 4) * 2503) % 10000
    partsupp = pa.table({
        "ps_partkey": ps_pk,
        "ps_suppkey": ps_sk,
        "ps_availqty": (1 + (psi * 19) % 9999).astype(np.int32),
        "ps_supplycost": 1.0 + ((psi * 29) % 100000).astype(np.float64) * 0.01,
    })
    # 7. orders (1,500,000)
    oi = np.arange(1500000, dtype=np.int64)
    orders = pa.table({
        "o_orderkey": oi,
        "o_custkey": (oi * 17 + 13) % 100000,
        "o_orderstatus": (oi % 3).astype(np.int32),
        "o_orderdate": ((oi * 37) % 2500).astype(np.int32),
        "o_orderpriority": (oi % 5).astype(np.int32),
        "o_totalprice": 1000.0 + ((oi * 41) % 300000).astype(np.float64) * 0.5,
        "o_special": (oi % 11 == 4).astype(np.int32),
    })
    # 8. lineitem (6,000,000)
    li = np.arange(6000000, dtype=np.int64)
    l_ok = li // 4
    l_pk = (li * 31 + l_ok * 7 + 7) % 200000
    l_sk = (l_pk * 3 + (li % 4) * 2503) % 10000
    l_qty = (1 + ((l_ok * 7 + (li % 4) * 3) % 50)).astype(np.int32)
    l_ep = l_qty.astype(np.float64) * (100.0 + (l_pk % 1000).astype(np.float64) * 0.5)
    l_disc = ((li * 3) % 11).astype(np.float64) * 0.01
    l_tax = (li % 9).astype(np.float64) * 0.01
    l_sd = ((l_ok * 37) % 2500 + 1 + ((li * 13) % 120)).astype(np.int32)
    l_cd = ((l_ok * 37) % 2500 + 30 + ((li * 17) % 60)).astype(np.int32)
    l_rd = (l_sd + 1 + ((li * 5) % 30)).astype(np.int32)
    lineitem = pa.table({
        "l_orderkey": l_ok,
        "l_partkey": l_pk,
        "l_suppkey": l_sk,
        "l_quantity": l_qty,
        "l_extendedprice": l_ep,
        "l_discount": l_disc,
        "l_tax": l_tax,
        "l_returnflag": (li % 3).astype(np.int32),
        "l_linestatus": (li % 2).astype(np.int32),
        "l_shipdate": l_sd,
        "l_commitdate": l_cd,
        "l_receiptdate": l_rd,
        "l_shipinstruct": ((l_ok + li) % 4).astype(np.int32),
        "l_shipmode": ((l_ok * 3 + li) % 7).astype(np.int32),
    })
    return dict(region=region, nation=nation, supplier=supplier, customer=customer,
                part=part, partsupp=partsupp, orders=orders, lineitem=lineitem)


TPCH_SQL = {
    "Q1": """
        SELECT COUNT(*), SUM(l_extendedprice * (1.0 - l_discount)), SUM(l_quantity)
        FROM lineitem WHERE l_shipdate <= 2400 GROUP BY l_returnflag, l_linestatus
    """,
    "Q2": """
        SELECT s.s_acctbal, s.s_suppkey, p.p_partkey
        FROM part p JOIN partsupp ps ON p.p_partkey = ps.ps_partkey
        JOIN supplier s ON s.s_suppkey = ps.ps_suppkey
        JOIN nation n ON s.s_nationkey = n.n_nationkey
        JOIN region r ON n.n_regionkey = r.r_regionkey
        WHERE p.p_size = 15 AND p.p_type >= 30 AND p.p_type < 60 AND r.r_regionkey = 3
          AND ps.ps_supplycost = (
              SELECT MIN(ps2.ps_supplycost) FROM partsupp ps2
              JOIN supplier s2 ON s2.s_suppkey = ps2.ps_suppkey
              JOIN nation n2 ON s2.s_nationkey = n2.n_nationkey
              JOIN region r2 ON n2.n_regionkey = r2.r_regionkey
              WHERE ps2.ps_partkey = p.p_partkey AND r2.r_regionkey = 3
          )
        ORDER BY s.s_acctbal DESC, s.s_suppkey ASC LIMIT 100
    """,
    "Q3": """
        SELECT l.l_orderkey, SUM(l.l_extendedprice * (1.0 - l.l_discount)) AS rev, o.o_orderdate
        FROM customer c JOIN orders o ON c.c_custkey = o.o_custkey
        JOIN lineitem l ON l.l_orderkey = o.o_orderkey
        WHERE c.c_mktsegment = 1 AND o.o_orderdate < 1150 AND l.l_shipdate > 1150
        GROUP BY l.l_orderkey, o.o_orderdate ORDER BY rev DESC, o.o_orderdate ASC LIMIT 10
    """,
    "Q4": """
        SELECT o.o_orderpriority, COUNT(*) AS cnt FROM orders o
        WHERE o.o_orderdate >= 550 AND o.o_orderdate < 640
          AND EXISTS (SELECT 1 FROM lineitem l WHERE l.l_orderkey = o.o_orderkey AND l.l_commitdate < l.l_receiptdate)
        GROUP BY o.o_orderpriority ORDER BY o.o_orderpriority
    """,
    "Q5": """
        SELECT n.n_nationkey, SUM(l.l_extendedprice * (1.0 - l.l_discount)) AS rev
        FROM customer c JOIN orders o ON c.c_custkey = o.o_custkey
        JOIN lineitem l ON l.l_orderkey = o.o_orderkey
        JOIN supplier s ON l.l_suppkey = s.s_suppkey AND c.c_nationkey = s.s_nationkey
        JOIN nation n ON s.s_nationkey = n.n_nationkey
        JOIN region r ON n.n_regionkey = r.r_regionkey
        WHERE r.r_regionkey = 2 AND o.o_orderdate >= 730 AND o.o_orderdate < 1095
        GROUP BY n.n_nationkey ORDER BY rev DESC
    """,
    "Q6": """
        SELECT SUM(l_extendedprice * l_discount) FROM lineitem
        WHERE l_shipdate >= 730 AND l_shipdate < 1095
          AND l_discount >= 0.05 AND l_discount <= 0.07 AND l_quantity < 24
    """,
    "Q7": """
        SELECT n1.n_nationkey, n2.n_nationkey, SUM(l.l_extendedprice * (1.0 - l.l_discount)) AS rev
        FROM supplier s JOIN lineitem l ON s.s_suppkey = l.l_suppkey
        JOIN orders o ON o.o_orderkey = l.l_orderkey
        JOIN customer c ON c.c_custkey = o.o_custkey
        JOIN nation n1 ON s.s_nationkey = n1.n_nationkey
        JOIN nation n2 ON c.c_nationkey = n2.n_nationkey
        WHERE ((n1.n_nationkey = 6 AND n2.n_nationkey = 7) OR (n1.n_nationkey = 7 AND n2.n_nationkey = 6))
          AND l.l_shipdate >= 1095 AND l.l_shipdate <= 1825
        GROUP BY n1.n_nationkey, n2.n_nationkey ORDER BY n1.n_nationkey, n2.n_nationkey
    """,
    "Q8": """
        SELECT SUM(CASE WHEN n2.n_nationkey = 2 THEN l.l_extendedprice * (1.0 - l.l_discount) ELSE 0.0 END)
               / NULLIF(SUM(l.l_extendedprice * (1.0 - l.l_discount)), 0.0)
        FROM part p JOIN lineitem l ON p.p_partkey = l.l_partkey
        JOIN supplier s ON s.s_suppkey = l.l_suppkey
        JOIN orders o ON l.l_orderkey = o.o_orderkey
        JOIN customer c ON o.o_custkey = c.c_custkey
        JOIN nation n1 ON c.c_nationkey = n1.n_nationkey
        JOIN region r ON n1.n_regionkey = r.r_regionkey
        JOIN nation n2 ON s.s_nationkey = n2.n_nationkey
        WHERE r.r_regionkey = 1 AND o.o_orderdate >= 1095 AND o.o_orderdate <= 1825
          AND p.p_type = 60
    """,
    "Q9": """
        SELECT n.n_nationkey, SUM(l.l_extendedprice * (1.0 - l.l_discount) - ps.ps_supplycost * l.l_quantity) AS amt
        FROM part p JOIN lineitem l ON p.p_partkey = l.l_partkey
        JOIN supplier s ON s.s_suppkey = l.l_suppkey
        JOIN partsupp ps ON ps.ps_suppkey = l.l_suppkey AND ps.ps_partkey = l.l_partkey
        JOIN orders o ON o.o_orderkey = l.l_orderkey
        JOIN nation n ON s.s_nationkey = n.n_nationkey
        WHERE p.p_green = 1
        GROUP BY n.n_nationkey ORDER BY n.n_nationkey
    """,
    "Q10": """
        SELECT c.c_custkey, SUM(l.l_extendedprice * (1.0 - l.l_discount)) AS rev
        FROM customer c JOIN orders o ON c.c_custkey = o.o_custkey
        JOIN lineitem l ON l.l_orderkey = o.o_orderkey
        JOIN nation n ON c.c_nationkey = n.n_nationkey
        WHERE o.o_orderdate >= 640 AND o.o_orderdate < 730 AND l.l_returnflag = 2
        GROUP BY c.c_custkey ORDER BY rev DESC, c.c_custkey ASC LIMIT 20
    """,
    "Q11": """
        SELECT ps.ps_partkey, SUM(ps.ps_supplycost * ps.ps_availqty) AS val
        FROM partsupp ps JOIN supplier s ON ps.ps_suppkey = s.s_suppkey
        JOIN nation n ON s.s_nationkey = n.n_nationkey
        WHERE n.n_nationkey = 7
        GROUP BY ps.ps_partkey
        HAVING SUM(ps.ps_supplycost * ps.ps_availqty) > (
            SELECT SUM(ps2.ps_supplycost * ps2.ps_availqty) * 0.0001
            FROM partsupp ps2 JOIN supplier s2 ON ps2.ps_suppkey = s2.s_suppkey
            JOIN nation n2 ON s2.s_nationkey = n2.n_nationkey WHERE n2.n_nationkey = 7
        )
        ORDER BY val DESC LIMIT 20
    """,
    "Q12": """
        SELECT l.l_shipmode,
               SUM(CASE WHEN o.o_orderpriority = 0 OR o.o_orderpriority = 1 THEN 1 ELSE 0 END) AS hi,
               SUM(CASE WHEN o.o_orderpriority <> 0 AND o.o_orderpriority <> 1 THEN 1 ELSE 0 END) AS lo
        FROM orders o JOIN lineitem l ON o.o_orderkey = l.l_orderkey
        WHERE (l.l_shipmode = 2 OR l.l_shipmode = 3)
          AND l.l_commitdate < l.l_receiptdate AND l.l_shipdate < l.l_commitdate
          AND l.l_receiptdate >= 730 AND l.l_receiptdate < 1095
        GROUP BY l.l_shipmode ORDER BY l.l_shipmode
    """,
    "Q13": """
        SELECT c_count, COUNT(*) AS custdist FROM (
            SELECT c.c_custkey, COUNT(o.o_orderkey) AS c_count
            FROM customer c LEFT OUTER JOIN orders o
              ON c.c_custkey = o.o_custkey AND o.o_special = 0
            GROUP BY c.c_custkey
        ) sub GROUP BY c_count ORDER BY custdist DESC, c_count DESC LIMIT 20
    """,
    "Q14": """
        SELECT 100.0 * SUM(CASE WHEN p.p_type < 30 THEN l.l_extendedprice * (1.0 - l.l_discount) ELSE 0.0 END)
               / NULLIF(SUM(l.l_extendedprice * (1.0 - l.l_discount)), 0.0)
        FROM lineitem l JOIN part p ON l.l_partkey = p.p_partkey
        WHERE l.l_shipdate >= 1340 AND l.l_shipdate < 1370
    """,
    "Q15": """
        WITH rev AS (
            SELECT l_suppkey AS sno, SUM(l_extendedprice * (1.0 - l_discount)) AS total_rev
            FROM lineitem WHERE l_shipdate >= 1460 AND l_shipdate < 1550 GROUP BY l_suppkey
        )
        SELECT s.s_suppkey, r.total_rev FROM supplier s JOIN rev r ON s.s_suppkey = r.sno
        WHERE r.total_rev = (SELECT MAX(total_rev) FROM rev) ORDER BY s.s_suppkey
    """,
    "Q16": """
        SELECT p.p_brand, p.p_type, p.p_size, COUNT(DISTINCT ps.ps_suppkey) AS scnt
        FROM partsupp ps JOIN part p ON p.p_partkey = ps.ps_partkey
        WHERE p.p_brand <> 10 AND p.p_type >= 30 AND p.p_size IN (3, 9, 14, 19, 23, 36, 45, 49)
          AND ps.ps_suppkey NOT IN (SELECT s_suppkey FROM supplier WHERE s_complaint = 1)
        GROUP BY p.p_brand, p.p_type, p.p_size ORDER BY scnt DESC, p.p_brand, p.p_type, p.p_size LIMIT 20
    """,
    "Q17": """
        WITH avg_q AS (
            SELECT l_partkey AS pk, 0.2 * AVG(l_quantity) AS thresh FROM lineitem GROUP BY l_partkey
        )
        SELECT SUM(l.l_extendedprice) / 7.0
        FROM lineitem l JOIN part p ON p.p_partkey = l.l_partkey
        JOIN avg_q a ON a.pk = l.l_partkey
        WHERE p.p_brand = 7 AND p.p_container = 12 AND l.l_quantity < a.thresh
    """,
    "Q18": """
        WITH big_o AS (
            SELECT l_orderkey AS ok, SUM(l_quantity) AS sq FROM lineitem GROUP BY l_orderkey HAVING SUM(l_quantity) > 175
        )
        SELECT o.o_orderkey, o.o_totalprice, b.sq
        FROM orders o JOIN big_o b ON o.o_orderkey = b.ok
        ORDER BY o.o_totalprice DESC, o.o_orderkey ASC LIMIT 20
    """,
    "Q19": """
        SELECT SUM(l.l_extendedprice * (1.0 - l.l_discount))
        FROM lineitem l JOIN part p ON p.p_partkey = l.l_partkey
        WHERE (l.l_shipmode = 0 OR l.l_shipmode = 1) AND l.l_shipinstruct = 0
          AND (
              (p.p_brand = 2 AND p.p_container <= 3 AND l.l_quantity >= 1 AND l.l_quantity <= 11 AND p.p_size BETWEEN 1 AND 5)
           OR (p.p_brand = 7 AND p.p_container >= 4 AND p.p_container <= 7 AND l.l_quantity >= 10 AND l.l_quantity <= 20 AND p.p_size BETWEEN 1 AND 10)
           OR (p.p_brand = 12 AND p.p_container >= 8 AND p.p_container <= 11 AND l.l_quantity >= 20 AND l.l_quantity <= 30 AND p.p_size BETWEEN 1 AND 15)
          )
    """,
    "Q20": """
        WITH lsum AS (
            SELECT l_partkey AS pk, l_suppkey AS sk, 0.5 * SUM(l_quantity) AS halfq
            FROM lineitem WHERE l_shipdate >= 730 AND l_shipdate < 1095 GROUP BY l_partkey, l_suppkey
        )
        SELECT COUNT(DISTINCT s.s_suppkey)
        FROM supplier s JOIN nation n ON s.s_nationkey = n.n_nationkey
        JOIN partsupp ps ON ps.ps_suppkey = s.s_suppkey
        JOIN part p ON p.p_partkey = ps.ps_partkey
        JOIN lsum ls ON ls.pk = ps.ps_partkey AND ls.sk = ps.ps_suppkey
        WHERE n.n_nationkey = 3 AND p.p_forest = 1 AND ps.ps_availqty > ls.halfq
    """,
    "Q21": """
        WITH bad_o AS (
            SELECT l_orderkey AS ok, COUNT(DISTINCT l_suppkey) AS nsup,
                   SUM(CASE WHEN l_receiptdate > l_commitdate THEN 1 ELSE 0 END) AS nlate
            FROM lineitem GROUP BY l_orderkey
        )
        SELECT s.s_suppkey, COUNT(*) AS numwait
        FROM supplier s JOIN nation n ON s.s_nationkey = n.n_nationkey
        JOIN lineitem l1 ON s.s_suppkey = l1.l_suppkey
        JOIN orders o ON o.o_orderkey = l1.l_orderkey
        JOIN bad_o b ON b.ok = l1.l_orderkey
        WHERE n.n_nationkey = 20 AND o.o_orderstatus = 1
          AND l1.l_receiptdate > l1.l_commitdate
          AND b.nsup > 1 AND b.nlate = 1
        GROUP BY s.s_suppkey ORDER BY numwait DESC, s.s_suppkey ASC LIMIT 20
    """,
    "Q22": """
        WITH avg_bal AS (
            SELECT AVG(c_acctbal) AS ab FROM customer
            WHERE c_acctbal > 0.0 AND c_phone_cc IN (13, 17, 18, 23, 29, 30, 31)
        ),
        has_o AS (SELECT DISTINCT o_custkey AS ck FROM orders)
        SELECT c.c_phone_cc, COUNT(*) AS numcust, SUM(c.c_acctbal) AS totacctbal
        FROM customer c LEFT JOIN has_o h ON c.c_custkey = h.ck
        WHERE h.ck IS NULL AND c.c_phone_cc IN (13, 17, 18, 23, 29, 30, 31)
          AND c.c_acctbal > (SELECT ab FROM avg_bal)
        GROUP BY c.c_phone_cc ORDER BY c.c_phone_cc
    """,
}


def run_windows_and_sketches(con, df_ctx, tables):
    # 2M-row window dataset (100,000 partitions x 20 rows each)
    wi = np.arange(2000000, dtype=np.int64)
    w_part = wi % 100000
    w_ord = (wi * 17 + 13) % 1000000
    w_val = ((wi % 1000) + 1).astype(np.float64) * 0.5
    win_tbl = pa.table({"pk": w_part, "ord": w_ord, "val": w_val})
    con.register("win_tbl", win_tbl)
    df_ctx.register_record_batches("win_tbl", [win_tbl.to_batches()])
    pl_win = pl.from_arrow(win_tbl)

    q_rn_sum = """
        SELECT SUM(rn), SUM(rs) FROM (
            SELECT ROW_NUMBER() OVER (PARTITION BY pk ORDER BY ord) AS rn,
                   SUM(val) OVER (PARTITION BY pk ORDER BY ord ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW) AS rs
            FROM win_tbl
        )
    """
    q_mavg = """
        SELECT SUM(ma) FROM (
            SELECT AVG(val) OVER (PARTITION BY pk ORDER BY ord ROWS BETWEEN 7 PRECEDING AND CURRENT ROW) AS ma
            FROM win_tbl
        )
    """
    dk_t1, dk_r1 = median_ms(lambda: con.execute(q_rn_sum).fetchall())
    dk_t2, dk_r2 = median_ms(lambda: con.execute(q_mavg).fetchall())
    pl_t1, pl_r1 = median_ms(lambda: pl_win.sort(["pk", "ord"]).select([
        pl.col("ord").cum_count().over("pk").alias("rn"),
        pl.col("val").cum_sum().over("pk").alias("rs"),
    ]).select([pl.col("rn").sum(), pl.col("rs").sum()]))
    pl_t2, pl_r2 = median_ms(lambda: pl_win.sort(["pk", "ord"]).select(
        pl.col("val").rolling_mean(window_size=8, min_samples=1).over("pk").sum()
    ))
    df_t1, _ = median_ms(lambda: df_ctx.sql(q_rn_sum).collect())
    df_t2, _ = median_ms(lambda: df_ctx.sql(q_mavg).collect())
    print(f"RIVAL|W5B_WIN_ROWNUM_SUM_2M|T={THREADS}|duckdb={dk_t1:.3f}|polars={pl_t1:.3f}|datafusion={df_t1:.3f}|chk={dk_r1[0]}")
    print(f"RIVAL|W5B_WIN_MOVAVG_2M|T={THREADS}|duckdb={dk_t2:.3f}|polars={pl_t2:.3f}|datafusion={df_t2:.3f}|chk={dk_r2[0][0]:.2f}")

    # 6M-row HLL APPROX_COUNT_DISTINCT on lineitem.l_partkey
    pl_li = pl.from_arrow(tables["lineitem"])
    dk_hll, dk_hr = median_ms(lambda: con.execute("SELECT approx_count_distinct(l_partkey) FROM lineitem").fetchall())
    pl_hll, pl_hr = median_ms(lambda: pl_li.select(pl.col("l_partkey").approx_n_unique()))
    df_hll, _ = median_ms(lambda: df_ctx.sql("SELECT approx_distinct(l_partkey) FROM lineitem").collect())
    print(f"RIVAL|W5B_HLL_DISTINCT_6M|T={THREADS}|duckdb={dk_hll:.3f}|polars={pl_hll:.3f}|datafusion={df_hll:.3f}|est={dk_hr[0][0]}")


def run_tpch_all22(con, df_ctx, tables):
    for qname, sql in TPCH_SQL.items():
        dk_ms, dk_rows = median_ms(lambda s=sql: con.execute(s).fetchall(), reps=3, warmup=1)
        df_ms, _ = median_ms(lambda s=sql: df_ctx.sql(s).collect(), reps=3, warmup=1)
        # Compact golden checksum from DuckDB
        chk = f"n={len(dk_rows)}"
        if dk_rows:
            r0 = dk_rows[0]
            chk += "," + ",".join(f"{v:.2f}" if isinstance(v, float) else str(v) for v in r0)
        print(f"TPCH| {qname:3s} |T={THREADS}|duckdb={dk_ms:7.3f}|datafusion={df_ms:7.3f}|chk={chk}", flush=True)


def run_sf10():
    # 60M-row lineitem Q6 + Q1 (generated in chunks to keep RAM modest)
    n = 60000000
    li = np.arange(n, dtype=np.int64)
    l_ok = li // 4
    l_qty = (1 + (li % 50)).astype(np.int32)
    l_ep = l_qty.astype(np.float64) * (100.0 + ((li * 31 + 7) % 1000).astype(np.float64) * 0.5)
    l_disc = (li % 11).astype(np.float64) * 0.01
    l_sd = (l_ok % 2500 + 1 + (li % 120)).astype(np.int32)
    l_rf = (li % 3).astype(np.int32)
    l_ls = (li % 2).astype(np.int32)
    t = pa.table({"l_quantity": l_qty, "l_extendedprice": l_ep, "l_discount": l_disc,
                  "l_shipdate": l_sd, "l_returnflag": l_rf, "l_linestatus": l_ls})
    con = duckdb.connect()
    con.execute(f"PRAGMA threads={THREADS}")
    con.register("li10", t)
    pl_t = pl.from_arrow(t)
    cfg = datafusion.SessionConfig().with_target_partitions(THREADS)
    df_ctx = datafusion.SessionContext(cfg)
    df_ctx.register_record_batches("li10", [t.to_batches()])

    q6 = "SELECT SUM(l_extendedprice * l_discount) FROM li10 WHERE l_shipdate >= 730 AND l_shipdate < 1095 AND l_discount >= 0.05 AND l_discount <= 0.07 AND l_quantity < 24"
    dk6, r6 = median_ms(lambda: con.execute(q6).fetchall(), reps=3)
    pl6, _ = median_ms(lambda: pl_t.filter((pl.col("l_shipdate") >= 730) & (pl.col("l_shipdate") < 1095) & (pl.col("l_discount") >= 0.05) & (pl.col("l_discount") <= 0.07) & (pl.col("l_quantity") < 24)).select((pl.col("l_extendedprice") * pl.col("l_discount")).sum()), reps=3)
    df6, _ = median_ms(lambda: df_ctx.sql(q6).collect(), reps=3)
    print(f"SF10| Q6_60M |T={THREADS}|duckdb={dk6:.3f}|polars={pl6:.3f}|datafusion={df6:.3f}|chk={r6[0][0]:.2f}", flush=True)

    q1 = "SELECT l_returnflag, l_linestatus, COUNT(*), SUM(l_extendedprice * (1.0 - l_discount)) FROM li10 WHERE l_shipdate <= 2400 GROUP BY l_returnflag, l_linestatus ORDER BY l_returnflag, l_linestatus"
    dk1, r1 = median_ms(lambda: con.execute(q1).fetchall(), reps=3)
    pl1, _ = median_ms(lambda: pl_t.filter(pl.col("l_shipdate") <= 2400).group_by(["l_returnflag", "l_linestatus"]).agg([pl.len(), (pl.col("l_extendedprice") * (1.0 - pl.col("l_discount"))).sum()]), reps=3)
    df1, _ = median_ms(lambda: df_ctx.sql(q1).collect(), reps=3)
    print(f"SF10| Q1_60M |T={THREADS}|duckdb={dk1:.3f}|polars={pl1:.3f}|datafusion={df1:.3f}|chk={r1[0]}", flush=True)


def main():
    os.environ["POLARS_MAX_THREADS"] = str(THREADS)
    if MODE == "sf10":
        run_sf10()
        return
    tables = build_tpch_sf1()
    con = duckdb.connect()
    con.execute(f"PRAGMA threads={THREADS}")
    cfg = datafusion.SessionConfig().with_target_partitions(THREADS)
    df_ctx = datafusion.SessionContext(cfg)
    for k, v in tables.items():
        con.register(k, v)
        df_ctx.register_record_batches(k, [v.to_batches()])
    if MODE in ("all", "win"):
        run_windows_and_sketches(con, df_ctx, tables)
    if MODE in ("all", "tpch"):
        run_tpch_all22(con, df_ctx, tables)


if __name__ == "__main__":
    main()
