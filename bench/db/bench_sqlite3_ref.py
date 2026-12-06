#!/usr/bin/env python3
"""Reproducible SQLite3 3.34.1 via CPython sqlite3 driver reference benchmark.

Matches bench_mobile_w10.aln on both in-memory (:memory:) and durable WAL-mode
file-backed SQLite3 using the exact same 10,000-row accounts schema, secondary
B-Tree index, probe sequences, and ground-truth checksums. Note: per-lookup
timings include CPython sqlite3 driver/wrapper overhead.
"""

import argparse
import json
import os
import platform
import sqlite3
import statistics
import tempfile
import time

N_ROWS = 10000
PK_LOOKUPS = 50000
IDX_LOOKUPS = 10000
SUM_REPS = 50
SUM_THRESH = 50000
RUNS = 5


def gen_bal(row_id: int) -> int:
    return ((row_id * 7919) + 13) % 100000


def gen_code(row_id: int) -> int:
    return ((row_id * 31337) + 7) % 5000


def probe_key(i: int, n: int) -> int:
    return ((i % n) * (2654435761 % n)) % n


def compute_truth():
    want_pk = sum(gen_bal(probe_key(i, N_ROWS)) for i in range(PK_LOOKUPS))
    by_code = {}
    for row_id in range(N_ROWS):
        by_code.setdefault(gen_code(row_id), []).append(gen_bal(row_id))
    want_idx = 0
    for i in range(IDX_LOOKUPS):
        for b in by_code.get(gen_code(probe_key(i, N_ROWS)), ()):
            want_idx += b
    want_sum_ge = sum(gen_bal(row_id) for row_id in range(N_ROWS) if gen_bal(row_id) >= SUM_THRESH)
    return want_pk, want_idx, want_sum_ge


def measure_median(fn, runs=RUNS):
    fn()  # warmup
    samples = []
    val = None
    for _ in range(runs):
        t0 = time.perf_counter()
        val = fn()
        samples.append((time.perf_counter() - t0) * 1000.0)
    return round(statistics.median(samples), 3), val


def populate_db(conn: sqlite3.Connection) -> int:
    cur = conn.cursor()
    cur.execute(
        "CREATE TABLE accounts ("
        "id INTEGER PRIMARY KEY, code INTEGER NOT NULL, "
        "balance INTEGER NOT NULL, tier INTEGER NOT NULL)"
    )
    rows = [(i, gen_code(i), gen_bal(i), i & 3) for i in range(N_ROWS)]
    cur.execute("BEGIN")
    cur.executemany("INSERT INTO accounts VALUES (?, ?, ?, ?)", rows)
    cur.execute("COMMIT")
    cur.execute("CREATE INDEX idx_code ON accounts(code)")
    cur.execute("SELECT COUNT(*) FROM accounts")
    return cur.fetchone()[0]


def bench_memory(want_pk: int, want_idx: int, want_sum_ge: int):
    def do_build():
        conn = sqlite3.connect(":memory:", isolation_level=None)
        cnt = populate_db(conn)
        conn.close()
        return cnt

    build_ms, cnt = measure_median(do_build)
    assert cnt == N_ROWS, f"build count mismatch: {cnt} != {N_ROWS}"

    conn = sqlite3.connect(":memory:", isolation_level=None)
    populate_db(conn)
    cur = conn.cursor()
    pk_keys = [(probe_key(i, N_ROWS),) for i in range(PK_LOOKUPS)]
    idx_codes = [(gen_code(probe_key(i, N_ROWS)),) for i in range(IDX_LOOKUPS)]

    def do_pk():
        acc = 0
        for k in pk_keys:
            cur.execute("SELECT balance FROM accounts WHERE id = ?", k)
            row = cur.fetchone()
            if row is not None:
                acc += row[0]
        return acc

    pk_ms, pk_chk = measure_median(do_pk)
    assert pk_chk == want_pk, f"PK checksum mismatch: {pk_chk} != {want_pk}"

    def do_idx():
        acc = 0
        for c in idx_codes:
            cur.execute("SELECT balance FROM accounts WHERE code = ?", c)
            for row in cur.fetchall():
                acc += row[0]
        return acc

    idx_ms, idx_chk = measure_median(do_idx)
    assert idx_chk == want_idx, f"idx checksum mismatch: {idx_chk} != {want_idx}"

    def do_sum():
        last = 0
        for _ in range(SUM_REPS):
            cur.execute("SELECT SUM(balance) FROM accounts WHERE balance >= ?", (SUM_THRESH,))
            last = cur.fetchone()[0]
        return last

    sum_ms, sum_chk = measure_median(do_sum)
    assert sum_chk == want_sum_ge, f"sum_ge checksum mismatch: {sum_chk} != {want_sum_ge}"
    conn.close()

    return {
        "build_10k_ms": build_ms,
        "pk_50k_ms": pk_ms,
        "idx_10k_ms": idx_ms,
        "sum_ge_50x_ms": sum_ms,
    }


def bench_durable_wal(want_pk: int):
    pk_keys = [(probe_key(i, N_ROWS),) for i in range(PK_LOOKUPS)]

    def do_load_once():
        with tempfile.TemporaryDirectory(prefix="alndb_w10_sqlite_") as tmpd:
            db_path = os.path.join(tmpd, "ref.db")
            conn = sqlite3.connect(db_path, isolation_level=None)
            cur = conn.cursor()
            cur.execute("PRAGMA journal_mode=WAL")
            cur.execute("PRAGMA synchronous=NORMAL")
            cur.execute("CREATE TABLE kv (id INTEGER PRIMARY KEY, val INTEGER NOT NULL)")
            t0 = time.perf_counter()
            for base in range(0, N_ROWS, 2000):
                cur.execute("BEGIN")
                batch = [(i, gen_bal(i)) for i in range(base, min(base + 2000, N_ROWS))]
                cur.executemany("INSERT INTO kv VALUES (?, ?)", batch)
                cur.execute("COMMIT")
            cur.execute("PRAGMA wal_checkpoint(TRUNCATE)")
            load_ms = (time.perf_counter() - t0) * 1000.0
            t1 = time.perf_counter()
            acc = 0
            for k in pk_keys:
                cur.execute("SELECT val FROM kv WHERE id = ?", k)
                row = cur.fetchone()
                if row is not None:
                    acc += row[0]
            get_ms = (time.perf_counter() - t1) * 1000.0
            conn.close()
            assert acc == want_pk, f"durable WAL checksum mismatch: {acc} != {want_pk}"
            return load_ms, get_ms

    do_load_once()  # warmup
    loads = []
    gets = []
    for _ in range(RUNS):
        lm, gm = do_load_once()
        loads.append(lm)
        gets.append(gm)
    return {
        "load_10k_wal_ckpt_ms": round(statistics.median(loads), 3),
        "get_50k_ms": round(statistics.median(gets), 3),
    }


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--json", dest="out_json", default="")
    args = parser.parse_args()

    want_pk, want_idx, want_sum_ge = compute_truth()
    mem = bench_memory(want_pk, want_idx, want_sum_ge)
    wal = bench_durable_wal(want_pk)

    engine_label = f"SQLite3 {sqlite3.sqlite_version} via CPython sqlite3 driver"
    py_ver = platform.python_version().split("+")[0]
    report = {
        "engine": engine_label,
        "driver_note": "Includes per-lookup CPython sqlite3 driver/wrapper overhead for point queries.",
        "sqlite_version": sqlite3.sqlite_version,
        "python_version": py_ver,
        "machine": platform.machine(),
        "runs_median": RUNS,
        "checksums": {
            "pk_50k": want_pk,
            "idx_10k": want_idx,
            "sum_ge": want_sum_ge,
        },
        "in_memory": mem,
        "durable_wal": wal,
    }

    print(f"=== {engine_label} (Python {py_ver}; includes per-lookup CPython wrapper overhead) ===")
    print(f"In-memory 10k build+idx: {mem['build_10k_ms']} ms")
    print(f"In-memory 50k PK:        {mem['pk_50k_ms']} ms (chk={want_pk})")
    print(f"In-memory 10k idx:       {mem['idx_10k_ms']} ms (chk={want_idx})")
    print(f"In-memory 50x SUM>=50k:  {mem['sum_ge_50x_ms']} ms (chk={want_sum_ge})")
    print(f"Durable WAL load 10k:    {wal['load_10k_wal_ckpt_ms']} ms")
    print(f"Durable WAL get 50k:     {wal['get_50k_ms']} ms (chk={want_pk})")
    print("SQLITE3_REF_BENCH_OK")

    if args.out_json:
        with open(args.out_json, "w", encoding="utf-8") as fh:
            json.dump(report, fh, indent=2)
            fh.write("\n")


if __name__ == "__main__":
    main()
