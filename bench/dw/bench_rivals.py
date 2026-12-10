#!/usr/bin/env python3
"""Head-to-head small-scale (N=1,000,000) rival benchmark: DuckDB 2.0.1, Polars 2.2.0,
Apache DataFusion 55.0.0, and SQLite3 on the EXACT same deterministic LCG dataset as
bench/dw/bench_dw.aln (seed=42). Uses clean venv sys.executable (zero telemetry wrappers)."""

import os, sys, time, sqlite3, tempfile
import numpy as np
import pyarrow as pa
import pyarrow.parquet as pq
import duckdb
import polars as pl
import datafusion

N_EVENTS = 1_000_000
N_USERS = 50_000
N_LABELS = 100_000
T0_Q1 = 1_700_000_250_000_000
T1_Q1 = 1_700_000_500_000_000
TMID = 1_700_000_500_000_000


def generate_dataset():
    """Generate bit-identical LCG dataset matching bench/dw/bench_dw.aln."""
    t0 = time.perf_counter()
    # Generate 5*N LCG 32-bit steps sequentially using fast Python int/NumPy
    # (1M rows * 5 steps = 5M uint32 ops -> ~0.35s in pure Python or C-speed loop)
    s1 = np.empty(N_EVENTS, dtype=np.uint32)
    s2 = np.empty(N_EVENTS, dtype=np.uint32)
    s3 = np.empty(N_EVENTS, dtype=np.uint32)
    s4 = np.empty(N_EVENTS, dtype=np.uint32)
    s5 = np.empty(N_EVENTS, dtype=np.uint32)

    # Use tiny C extension via ctypes or pure Python? Pure Python 5M steps takes ~0.5s.
    s = 42
    MASK = 0xFFFFFFFF
    A = 1664525
    C = 1013904223
    a1 = [0] * N_EVENTS
    a2 = [0] * N_EVENTS
    a3 = [0] * N_EVENTS
    a4 = [0] * N_EVENTS
    a5 = [0] * N_EVENTS
    for i in range(N_EVENTS):
        s = (s * A + C) & MASK
        a1[i] = s
        s = (s * A + C) & MASK
        a2[i] = s
        s = (s * A + C) & MASK
        a3[i] = s
        s = (s * A + C) & MASK
        a4[i] = s
        s = (s * A + C) & MASK
        a5[i] = s

    s1 = np.array(a1, dtype=np.int64)
    s2 = np.array(a2, dtype=np.int64)
    s3 = np.array(a3, dtype=np.int64)
    s4 = np.array(a4, dtype=np.int64)
    s5 = np.array(a5, dtype=np.int64)

    g = np.arange(N_EVENTS, dtype=np.int64)
    ts = 1_700_000_000_000_000 + g * 1000
    unsorted_val = s1 % 1_000_000_000
    user_id = np.where((s2 & 1) == 0, (s2 >> 1) % 500, (s2 >> 1) % 50000)
    category_id = (s3 & 63).astype(np.int32)
    region = ((s3 >> 6) & 7).astype(np.int32)
    qty = (1 + ((s3 >> 9) % 20)).astype(np.int32)
    price = 1.0 + (s4 % 500).astype(np.float64) * 0.25
    discount = ((s4 >> 10) % 30).astype(np.float64) * 0.01
    amount = (price * qty.astype(np.float64)) * (1.0 - discount)
    opt_mask = (g % 10) == 0
    opt_metric = pa.array(amount * 0.5, mask=opt_mask, type=pa.float64())

    c_dict = pa.array([f"C{i:02d}" for i in range(32)], type=pa.string())
    u_dict = pa.array(
        [f"https://shop/p{i}" if i < 184 else f"https://blog/a{i}" for i in range(1024)],
        type=pa.string(),
    )
    country = pa.DictionaryArray.from_arrays(pa.array((s5 & 31).astype(np.int32)), c_dict)
    url = pa.DictionaryArray.from_arrays(pa.array(((s5 >> 5) & 1023).astype(np.int32)), u_dict)
    raw_tag = pa.array(
        [f"promo-42-{i % 25000}" if (i % 10) == 0 else f"item-{i % 225000}" for i in range(N_EVENTS)],
        type=pa.string(),
    )

    events_pa = pa.table({
        "ts": pa.array(ts, type=pa.int64()),
        "unsorted_val": pa.array(unsorted_val, type=pa.int64()),
        "user_id": pa.array(user_id, type=pa.int64()),
        "category_id": pa.array(category_id, type=pa.int32()),
        "region": pa.array(region, type=pa.int32()),
        "qty": pa.array(qty, type=pa.int32()),
        "price": pa.array(price, type=pa.float64()),
        "discount": pa.array(discount, type=pa.float64()),
        "amount": pa.array(amount, type=pa.float64()),
        "opt_metric": opt_metric,
        "country": country,
        "url": url,
        "raw_tag": raw_tag,
    })

    u = np.arange(N_USERS, dtype=np.int64)
    users_pa = pa.table({
        "user_id": pa.array(u, type=pa.int64()),
        "segment": pa.array((u & 15).astype(np.int32), type=pa.int32()),
        "tier": pa.array(((u * 7) & 3).astype(np.int32), type=pa.int32()),
        "signup_ts": pa.array(1_690_000_000_000_000 + u * 10000, type=pa.int64()),
    })

    lg = np.arange(N_LABELS, dtype=np.int64)
    labels_pa = pa.table({
        "user_id": pa.array((lg * 17) % 50000, type=pa.int64()),
        "label_ts": pa.array(1_700_000_000_000_500 + lg * 10000, type=pa.int64()),
        "clicked": pa.array((lg & 1).astype(np.int32), type=pa.int32()),
    })
    dt = (time.perf_counter() - t0) * 1000.0
    print(f"RIVAL_GEN_MS={dt:.1f}")
    return events_pa, users_pa, labels_pa


def bench(label, fn, warm=5, reps=30):
    chk = None
    for _ in range(warm):
        chk = fn()
    ts = []
    for _ in range(reps):
        t0 = time.perf_counter_ns()
        fn()
        ts.append((time.perf_counter_ns() - t0) / 1e6)
    ts.sort()
    p50 = ts[len(ts) // 2]
    p95 = ts[int(len(ts) * 0.95)]
    print(f"RIVAL|{label}|p50_ms={p50:.3f}|p95_ms={p95:.3f}|chk={chk}")


def run_duckdb(events_pa, users_pa, labels_pa, threads):
    con = duckdb.connect(":memory:")
    con.execute(f"SET threads={threads};")
    # Materialize native DuckDB tables in-memory (optimal DuckDB native representation, including ENUM/dict!)
    con.register("events_arrow", events_pa)
    con.register("users_arrow", users_pa)
    con.register("labels_arrow", labels_pa)
    con.execute("CREATE TABLE events AS SELECT * FROM events_arrow;")
    con.execute("CREATE TABLE users AS SELECT * FROM users_arrow;")
    con.execute("CREATE TABLE labels AS SELECT * FROM labels_arrow;")
    tag = f"DuckDB_T{threads}"

    def q1():
        r = con.execute(
            f"SELECT COUNT(*), SUM(amount), SUM(qty) FROM events "
            f"WHERE ts BETWEEN {T0_Q1} AND {T1_Q1} AND region = 3 AND amount > 10.0"
        ).fetchone()
        return f"{r[0]},{r[1]:.2f},{r[2]}"

    def q2():
        t = con.execute("SELECT category_id, COUNT(*), SUM(amount) FROM events GROUP BY category_id").to_arrow_table()
        return f"{int(np.sum(t.column(1).to_numpy()))},{float(np.sum(t.column(2).to_numpy())):.2f}"

    def q3():
        t = con.execute(
            "SELECT user_id, SUM(amount) AS rev FROM events GROUP BY user_id ORDER BY rev DESC, user_id ASC LIMIT 20"
        ).to_arrow_table()
        return f"{int(t.column(0)[0].as_py())},{float(t.column(1)[0].as_py()):.2f}"

    def q4():
        t = con.execute(
            f"SELECT u.segment, COUNT(*), SUM(e.amount) FROM events e JOIN users u ON e.user_id = u.user_id "
            f"WHERE u.tier >= 2 AND e.ts >= {TMID} GROUP BY u.segment"
        ).to_arrow_table()
        return f"{int(np.sum(t.column(1).to_numpy()))},{float(np.sum(t.column(2).to_numpy())):.2f}"

    bench(f"{tag}_Q1", q1)
    bench(f"{tag}_Q2", q2)
    bench(f"{tag}_Q3", q3, warm=3, reps=15)
    bench(f"{tag}_Q4", q4)

    if threads == 1:
        def q5():
            t = con.execute(
                "SELECT country, COUNT(*), SUM(amount) FROM events WHERE starts_with(url::VARCHAR, 'https://shop/') GROUP BY country"
            ).to_arrow_table()
            return f"{int(np.sum(t.column(1).to_numpy()))},{float(np.sum(t.column(2).to_numpy())):.2f}"

        def q6():
            t = con.execute(
                "SELECT COALESCE(e.amount, 0.0)::FLOAT, COALESCE(e.price, 0.0)::FLOAT, "
                "COALESCE(e.qty, 0)::FLOAT, COALESCE((l.label_ts - e.ts) * 1e-6, 0.0)::FLOAT, "
                "CASE WHEN e.ts IS NOT NULL THEN 1 ELSE 0 END "
                "FROM labels l ASOF LEFT JOIN events e ON l.user_id = e.user_id AND l.label_ts >= e.ts"
            ).to_arrow_table()
            arr = np.column_stack([t.column(i).to_numpy() for i in range(4)])
            matched = int(np.sum(t.column(4).to_numpy()))
            return f"{matched},{float(np.sum(arr)):.2f}"

        def q9():
            t = con.execute(
                "SELECT region, category_id, COUNT(*), COUNT(opt_metric), SUM(opt_metric) "
                "FROM events WHERE unsorted_val > 500000000 GROUP BY region, category_id"
            ).to_arrow_table()
            return f"{int(np.sum(t.column(2).to_numpy()))},{int(np.sum(t.column(3).to_numpy()))},{float(np.sum(t.column(4).to_numpy())):.2f}"

        def q10():
            r = con.execute(
                "SELECT COUNT(*), SUM(amount) FROM events WHERE starts_with(raw_tag, 'promo-42-')"
            ).fetchone()
            return f"{r[0]},{r[1]:.2f}"

        bench(f"{tag}_Q5", q5)
        bench(f"{tag}_Q6", q6, warm=3, reps=15)
        bench(f"{tag}_Q9", q9)
        bench(f"{tag}_Q10", q10)
    con.close()


def run_polars(events_pa, users_pa, labels_pa, threads):
    # Polars reads POLARS_MAX_THREADS at import time; run single/multi via subprocess or note thread pool.
    ev = pl.from_arrow(events_pa)
    us = pl.from_arrow(users_pa)
    lb = pl.from_arrow(labels_pa)
    tag = f"Polars_T{threads}"

    def q1():
        df = ev.filter((pl.col("ts") >= T0_Q1) & (pl.col("ts") <= T1_Q1) & (pl.col("region") == 3) & (pl.col("amount") > 10.0)).select(
            pl.len().alias("c"), pl.col("amount").sum().alias("sa"), pl.col("qty").sum().alias("sq")
        )
        r = df.row(0)
        return f"{r[0]},{r[1]:.2f},{r[2]}"

    def q2():
        df = ev.group_by("category_id").agg(pl.len().alias("c"), pl.col("amount").sum().alias("sa"))
        return f"{int(df['c'].sum())},{float(df['sa'].sum()):.2f}"

    def q3():
        df = ev.group_by("user_id").agg(pl.col("amount").sum().alias("rev")).sort(["rev", "user_id"], descending=[True, False]).head(20)
        r = df.row(0)
        return f"{r[0]},{r[1]:.2f}"

    def q4():
        df = ev.filter(pl.col("ts") >= TMID).join(us.filter(pl.col("tier") >= 2), on="user_id", how="inner").group_by("segment").agg(
            pl.len().alias("c"), pl.col("amount").sum().alias("sa")
        )
        return f"{int(df['c'].sum())},{float(df['sa'].sum()):.2f}"

    bench(f"{tag}_Q1", q1)
    bench(f"{tag}_Q2", q2)
    bench(f"{tag}_Q3", q3, warm=3, reps=15)
    bench(f"{tag}_Q4", q4)

    if threads == 1:
        def q5():
            df = ev.filter(pl.col("url").cast(pl.String).str.starts_with("https://shop/")).group_by("country").agg(
                pl.len().alias("c"), pl.col("amount").sum().alias("sa")
            )
            return f"{int(df['c'].sum())},{float(df['sa'].sum()):.2f}"

        def q6():
            # Polars join_asof requires sorted left & right on ts
            ev_s = ev.select(["ts", "user_id", "amount", "price", "qty"])
            lb_s = lb.sort("label_ts")
            j = lb_s.join_asof(ev_s, left_on="label_ts", right_on="ts", by="user_id", strategy="backward")
            m = j.select(
                pl.col("amount").fill_null(0.0).cast(pl.Float32),
                pl.col("price").fill_null(0.0).cast(pl.Float32),
                pl.col("qty").fill_null(0).cast(pl.Float32),
                ((pl.col("label_ts") - pl.col("ts")) * 1e-6).fill_null(0.0).cast(pl.Float32),
            ).to_numpy()
            matched = int(j["ts"].is_not_null().sum())
            return f"{matched},{float(np.sum(m)):.2f}"

        def q9():
            df = ev.filter(pl.col("unsorted_val") > 500_000_000).group_by(["region", "category_id"]).agg(
                pl.len().alias("ca"), pl.col("opt_metric").count().alias("cn"), pl.col("opt_metric").sum().alias("sn")
            )
            return f"{int(df['ca'].sum())},{int(df['cn'].sum())},{float(df['sn'].sum()):.2f}"

        def q10():
            df = ev.filter(pl.col("raw_tag").str.starts_with("promo-42-")).select(pl.len(), pl.col("amount").sum())
            r = df.row(0)
            return f"{r[0]},{r[1]:.2f}"

        bench(f"{tag}_Q5", q5)
        bench(f"{tag}_Q6", q6, warm=3, reps=15)
        bench(f"{tag}_Q9", q9)
        bench(f"{tag}_Q10", q10)


def run_datafusion(events_pa, users_pa, threads):
    cfg = datafusion.SessionConfig().with_target_partitions(threads)
    ctx = datafusion.SessionContext(cfg)
    # DataFusion dictionary casting in SQL: cast country/url to utf8 for clean SQL parity
    ev_df = pa.table({
        k: (events_pa[k].cast(pa.string()) if k in ("country", "url") else events_pa[k])
        for k in events_pa.column_names
    })
    ctx.from_arrow(ev_df, name="events")
    ctx.from_arrow(users_pa, name="users")
    tag = f"DataFusion_T{threads}"

    def q1():
        b = ctx.sql(
            f"SELECT COUNT(*), SUM(amount), SUM(qty) FROM events "
            f"WHERE ts BETWEEN {T0_Q1} AND {T1_Q1} AND region = 3 AND amount > 10.0"
        ).to_arrow_table()
        return f"{b.column(0)[0].as_py()},{float(b.column(1)[0].as_py()):.2f},{b.column(2)[0].as_py()}"

    def q2():
        b = ctx.sql("SELECT category_id, COUNT(*), SUM(amount) FROM events GROUP BY category_id").to_arrow_table()
        return f"{int(np.sum(b.column(1).to_numpy()))},{float(np.sum(b.column(2).to_numpy())):.2f}"

    def q3():
        b = ctx.sql(
            "SELECT user_id, SUM(amount) AS rev FROM events GROUP BY user_id ORDER BY rev DESC, user_id ASC LIMIT 20"
        ).to_arrow_table()
        return f"{int(b.column(0)[0].as_py())},{float(b.column(1)[0].as_py()):.2f}"

    def q4():
        b = ctx.sql(
            f"SELECT u.segment, COUNT(*), SUM(e.amount) FROM events e JOIN users u ON e.user_id = u.user_id "
            f"WHERE u.tier >= 2 AND e.ts >= {TMID} GROUP BY u.segment"
        ).to_arrow_table()
        return f"{int(np.sum(b.column(1).to_numpy()))},{float(np.sum(b.column(2).to_numpy())):.2f}"

    bench(f"{tag}_Q1", q1)
    bench(f"{tag}_Q2", q2)
    bench(f"{tag}_Q3", q3, warm=3, reps=15)
    bench(f"{tag}_Q4", q4)

    if threads == 1:
        def q5():
            b = ctx.sql(
                "SELECT country, COUNT(*), SUM(amount) FROM events WHERE starts_with(url, 'https://shop/') GROUP BY country"
            ).to_arrow_table()
            return f"{int(np.sum(b.column(1).to_numpy()))},{float(np.sum(b.column(2).to_numpy())):.2f}"

        def q9():
            b = ctx.sql(
                "SELECT region, category_id, COUNT(*), COUNT(opt_metric), SUM(opt_metric) "
                "FROM events WHERE unsorted_val > 500000000 GROUP BY region, category_id"
            ).to_arrow_table()
            return f"{int(np.sum(b.column(2).to_numpy()))},{int(np.sum(b.column(3).to_numpy()))},{float(np.sum(b.column(4).to_numpy())):.2f}"

        def q10():
            b = ctx.sql(
                "SELECT COUNT(*), SUM(amount) FROM events WHERE starts_with(raw_tag, 'promo-42-')"
            ).to_arrow_table()
            return f"{b.column(0)[0].as_py()},{float(b.column(1)[0].as_py()):.2f}"

        bench(f"{tag}_Q5", q5)
        bench(f"{tag}_Q9", q9)
        bench(f"{tag}_Q10", q10)


def run_sqlite(events_pa, users_pa):
    con = sqlite3.connect(":memory:")
    con.execute("CREATE TABLE events (ts INT, unsorted_val INT, user_id INT, category_id INT, region INT, qty INT, amount REAL, opt_metric REAL, country TEXT, url TEXT, raw_tag TEXT)")
    con.execute("CREATE TABLE users (user_id INT PRIMARY KEY, segment INT, tier INT)")
    # Bulk insert via column iterators
    cols = [
        events_pa["ts"].to_pylist(),
        events_pa["unsorted_val"].to_pylist(),
        events_pa["user_id"].to_pylist(),
        events_pa["category_id"].to_pylist(),
        events_pa["region"].to_pylist(),
        events_pa["qty"].to_pylist(),
        events_pa["amount"].to_pylist(),
        events_pa["opt_metric"].to_pylist(),
        events_pa["country"].to_pylist(),
        events_pa["url"].to_pylist(),
        events_pa["raw_tag"].to_pylist(),
    ]
    con.executemany("INSERT INTO events VALUES (?,?,?,?,?,?,?,?,?,?,?)", zip(*cols))
    ucols = [users_pa["user_id"].to_pylist(), users_pa["segment"].to_pylist(), users_pa["tier"].to_pylist()]
    con.executemany("INSERT INTO users VALUES (?,?,?)", zip(*ucols))
    con.commit()

    def q1():
        r = con.execute(
            f"SELECT COUNT(*), SUM(amount), SUM(qty) FROM events "
            f"WHERE ts BETWEEN {T0_Q1} AND {T1_Q1} AND region = 3 AND amount > 10.0"
        ).fetchone()
        return f"{r[0]},{r[1]:.2f},{r[2]}"

    def q2():
        rs = con.execute("SELECT category_id, COUNT(*), SUM(amount) FROM events GROUP BY category_id").fetchall()
        return f"{sum(r[1] for r in rs)},{sum(r[2] for r in rs):.2f}"

    def q3():
        rs = con.execute(
            "SELECT user_id, SUM(amount) AS rev FROM events GROUP BY user_id ORDER BY rev DESC, user_id ASC LIMIT 20"
        ).fetchall()
        return f"{rs[0][0]},{rs[0][1]:.2f}"

    def q4():
        rs = con.execute(
            f"SELECT u.segment, COUNT(*), SUM(e.amount) FROM events e JOIN users u ON e.user_id = u.user_id "
            f"WHERE u.tier >= 2 AND e.ts >= {TMID} GROUP BY u.segment"
        ).fetchall()
        return f"{sum(r[1] for r in rs)},{sum(r[2] for r in rs):.2f}"

    def q5():
        rs = con.execute(
            "SELECT country, COUNT(*), SUM(amount) FROM events WHERE url LIKE 'https://shop/%' GROUP BY country"
        ).fetchall()
        return f"{sum(r[1] for r in rs)},{sum(r[2] for r in rs):.2f}"

    def q9():
        rs = con.execute(
            "SELECT region, category_id, COUNT(*), COUNT(opt_metric), SUM(opt_metric) "
            "FROM events WHERE unsorted_val > 500000000 GROUP BY region, category_id"
        ).fetchall()
        return f"{sum(r[2] for r in rs)},{sum(r[3] for r in rs)},{sum(r[4] for r in rs):.2f}"

    def q10():
        r = con.execute(
            "SELECT COUNT(*), SUM(amount) FROM events WHERE raw_tag LIKE 'promo-42-%'"
        ).fetchone()
        return f"{r[0]},{r[1]:.2f}"

    bench("SQLite3_T1_Q1", q1, warm=1, reps=5)
    bench("SQLite3_T1_Q2", q2, warm=1, reps=5)
    bench("SQLite3_T1_Q3", q3, warm=1, reps=5)
    bench("SQLite3_T1_Q4", q4, warm=1, reps=5)
    bench("SQLite3_T1_Q5", q5, warm=1, reps=5)
    bench("SQLite3_T1_Q9", q9, warm=1, reps=5)
    bench("SQLite3_T1_Q10", q10, warm=1, reps=5)
    con.close()


def run_q7_files(events_pa):
    """Q7 Cold-File-to-Result (warm OS page cache): Parquet (65536 row groups) + native DuckDB + SQLite3."""
    with tempfile.TemporaryDirectory(prefix="q7_rivals_") as td:
        pq_path = os.path.join(td, "events.parquet")
        pq_snappy = os.path.join(td, "events_snappy.parquet")
        ddb_path = os.path.join(td, "events.duckdb")
        sq_path = os.path.join(td, "events.sqlite")
        pq.write_table(events_pa, pq_path, row_group_size=65536, compression="NONE")
        pq.write_table(events_pa, pq_snappy, row_group_size=65536, compression="SNAPPY")

        # Materialize native DuckDB file
        c = duckdb.connect(ddb_path)
        c.register("ev_tmp", events_pa)
        c.execute("CREATE TABLE events AS SELECT * FROM ev_tmp;")
        c.close()

        # Materialize SQLite3 DB file
        scon = sqlite3.connect(sq_path)
        scon.execute("CREATE TABLE events (ts INT, region INT, category_id INT, qty INT, amount REAL)")
        scon.executemany(
            "INSERT INTO events VALUES (?,?,?,?,?)",
            zip(
                events_pa["ts"].to_pylist(),
                events_pa["region"].to_pylist(),
                events_pa["category_id"].to_pylist(),
                events_pa["qty"].to_pylist(),
                events_pa["amount"].to_pylist(),
            ),
        )
        scon.commit()
        scon.close()

        # DuckDB T=1 on Parquet (uncompressed & snappy) and native .duckdb
        for label, src in [("DuckDB_pq_raw", f"read_parquet('{pq_path}')"),
                           ("DuckDB_pq_snappy", f"read_parquet('{pq_snappy}')")]:
            con = duckdb.connect(":memory:")
            con.execute("SET threads=1;")
            bench(f"Q7_{label}_Q1", lambda s=src, cn=con: (lambda r: f"{r[0]},{r[1]:.2f},{r[2]}")(
                cn.sql(f"SELECT COUNT(*), SUM(amount), SUM(qty) FROM {s} WHERE ts BETWEEN {T0_Q1} AND {T1_Q1} AND region = 3 AND amount > 10.0").fetchall()[0]
            ), warm=3, reps=25)
            bench(f"Q7_{label}_Q2", lambda s=src, cn=con: (lambda t: f"{int(np.sum(t.column(1).to_numpy()))},{float(np.sum(t.column(2).to_numpy())):.2f}")(
                cn.sql(f"SELECT category_id, COUNT(*), SUM(amount) FROM {s} GROUP BY category_id").to_arrow_table()
            ), warm=3, reps=25)
            con.close()

        def ddb_file_q1():
            cn = duckdb.connect(ddb_path, read_only=True)
            cn.execute("SET threads=1;")
            r = cn.sql(f"SELECT COUNT(*), SUM(amount), SUM(qty) FROM events WHERE ts BETWEEN {T0_Q1} AND {T1_Q1} AND region = 3 AND amount > 10.0").fetchall()[0]
            cn.close()
            return f"{r[0]},{r[1]:.2f},{r[2]}"

        def ddb_file_q2():
            cn = duckdb.connect(ddb_path, read_only=True)
            cn.execute("SET threads=1;")
            t = cn.sql("SELECT category_id, COUNT(*), SUM(amount) FROM events GROUP BY category_id").to_arrow_table()
            cn.close()
            return f"{int(np.sum(t.column(1).to_numpy()))},{float(np.sum(t.column(2).to_numpy())):.2f}"

        bench("Q7_DuckDB_file_Q1", ddb_file_q1, warm=3, reps=25)
        bench("Q7_DuckDB_file_Q2", ddb_file_q2, warm=3, reps=25)

        # Polars T=1 on Parquet
        bench("Q7_Polars_pq_Q1", lambda: (lambda r: f"{r[0]},{r[1]:.2f},{r[2]}")(
            pl.scan_parquet(pq_path).filter(
                (pl.col("ts") >= T0_Q1) & (pl.col("ts") <= T1_Q1) & (pl.col("region") == 3) & (pl.col("amount") > 10.0)
            ).select(pl.len(), pl.col("amount").sum(), pl.col("qty").sum()).collect().row(0)
        ), warm=3, reps=25)
        bench("Q7_Polars_pq_Q2", lambda: (lambda df: f"{int(df['c'].sum())},{float(df['sa'].sum()):.2f}")(
            pl.scan_parquet(pq_path).group_by("category_id").agg(pl.len().alias("c"), pl.col("amount").sum().alias("sa")).collect()
        ), warm=3, reps=25)

        # DataFusion T=1 on Parquet
        cfg = datafusion.SessionConfig().with_target_partitions(1)
        ctx = datafusion.SessionContext(cfg)
        ctx.register_parquet("ev_pq", pq_path)
        bench("Q7_DataFusion_pq_Q1", lambda: (lambda b: f"{b.column(0)[0].as_py()},{float(b.column(1)[0].as_py()):.2f},{b.column(2)[0].as_py()}")(
            ctx.sql(f"SELECT COUNT(*), SUM(amount), SUM(qty) FROM ev_pq WHERE ts BETWEEN {T0_Q1} AND {T1_Q1} AND region = 3 AND amount > 10.0").to_arrow_table()
        ), warm=3, reps=25)
        bench("Q7_DataFusion_pq_Q2", lambda: (lambda b: f"{int(np.sum(b.column(1).to_numpy()))},{float(np.sum(b.column(2).to_numpy())):.2f}")(
            ctx.sql("SELECT category_id, COUNT(*), SUM(amount) FROM ev_pq GROUP BY category_id").to_arrow_table()
        ), warm=3, reps=25)

        # SQLite3 on-disk DB
        def sq_q1():
            c2 = sqlite3.connect(sq_path)
            r = c2.execute(f"SELECT COUNT(*), SUM(amount), SUM(qty) FROM events WHERE ts BETWEEN {T0_Q1} AND {T1_Q1} AND region = 3 AND amount > 10.0").fetchone()
            c2.close()
            return f"{r[0]},{r[1]:.2f},{r[2]}"

        def sq_q2():
            c2 = sqlite3.connect(sq_path)
            rs = c2.execute("SELECT category_id, COUNT(*), SUM(amount) FROM events GROUP BY category_id").fetchall()
            c2.close()
            return f"{sum(r[1] for r in rs)},{sum(r[2] for r in rs):.2f}"

        bench("Q7_SQLite3_file_Q1", sq_q1, warm=1, reps=5)
        bench("Q7_SQLite3_file_Q2", sq_q2, warm=1, reps=5)


if __name__ == "__main__":
    mode = sys.argv[1] if len(sys.argv) > 1 else "all"
    threads = int(sys.argv[2]) if len(sys.argv) > 2 else 1
    ev, us, lb = generate_dataset()
    if mode == "duckdb":
        run_duckdb(ev, us, lb, threads)
    elif mode == "polars":
        run_polars(ev, us, lb, threads)
    elif mode == "datafusion":
        run_datafusion(ev, us, threads)
    elif mode == "sqlite":
        run_sqlite(ev, us)
    elif mode == "q7":
        run_q7_files(ev)
    else:
        run_duckdb(ev, us, lb, 1)
        run_duckdb(ev, us, lb, 8)
        run_datafusion(ev, us, 1)
        run_datafusion(ev, us, 8)
        run_sqlite(ev, us)
