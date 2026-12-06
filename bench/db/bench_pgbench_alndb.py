#!/usr/bin/env python3
"""TPC-B-inspired fixed-work benchmark. Run from any directory with pg8000 installed.

Compare synchronous AlienDB WAL over loopback PG v3 (named pg8000 statements) with
in-process SQLite3 WAL/synchronous=FULL, both without timed autocheckpoints.
This is not a TPC-B result or a pure storage comparison. Setup, connection,
PG named preparation and verification are untimed; SQLite prepares lazily.
Per-transaction latency includes all attempts and backoff. TPS counts commits.
"""

import argparse
from collections import Counter
from concurrent.futures import ThreadPoolExecutor
from contextlib import contextmanager, closing
import math
import os
from pathlib import Path
import random
import shutil
import signal
import sqlite3
import subprocess
import sys
from threading import Barrier
import time

ROOT = Path(__file__).resolve().parents[2]
DDL = (
    "CREATE TABLE accounts (id INTEGER PRIMARY KEY, balance INTEGER NOT NULL)",
    "CREATE TABLE tellers (id INTEGER PRIMARY KEY, balance INTEGER NOT NULL)",
    "CREATE TABLE branches (id INTEGER PRIMARY KEY, balance INTEGER NOT NULL)",
    "CREATE TABLE history (id INTEGER PRIMARY KEY, aid INTEGER NOT NULL, tid INTEGER NOT NULL, bid INTEGER NOT NULL, delta INTEGER NOT NULL)",
)
ACCOUNT_BALANCE = ("SELECT balance FROM accounts WHERE id = {aid}", ("aid",))
STATEMENTS = (
    ("BEGIN", ()),
    ACCOUNT_BALANCE,
    ("UPDATE accounts SET balance = balance + {delta} WHERE id = {aid}", ("delta", "aid")),
    ("UPDATE tellers SET balance = balance + {delta} WHERE id = {tid}", ("delta", "tid")),
    ("UPDATE branches SET balance = balance + {delta} WHERE id = {bid}", ("delta", "bid")),
    ("INSERT INTO history (id, aid, tid, bid, delta) VALUES ({id}, {aid}, {tid}, {bid}, {delta})", ("id", "aid", "tid", "bid", "delta")),
    ("COMMIT", ()),
    ("ROLLBACK", ()),
)
ACCOUNTS, TELLERS, BRANCHES = 64, 8, 4
ACR_WORKERS = 4


@contextmanager
def work_directory(mktemp, rm):
    directory = Path(subprocess.check_output([mktemp, "-d"], text=True).rstrip("\n")).absolute()
    try:
        yield directory
    finally:
        subprocess.run([rm, "-rf", "--", directory], check=True)


@contextmanager
def postgres_server(binary, directory, rows):
    directory.mkdir()
    logfile = directory / "server.log"
    with logfile.open("wb") as log, subprocess.Popen(
        [binary, directory, str(rows)], stdout=log, stderr=subprocess.STDOUT,
        cwd=ROOT, stdin=subprocess.DEVNULL, env={**os.environ, "ALIEN_ACR_WORKERS": str(ACR_WORKERS)},
    ) as server:
        try:
            deadline = time.monotonic() + 15
            while time.monotonic() < deadline and server.poll() is None:
                try:
                    ready = (directory / "ready").read_text()
                    if ready.endswith("\n"):
                        port = int(ready)
                        if 0 < port < 65536:
                            break
                except FileNotFoundError:
                    pass
                time.sleep(0.02)
            else:
                raise RuntimeError(f"AlienDB listener failed to become ready:\n{logfile.read_text()}")
            yield port
        except BaseException as error:
            try:
                stop_server(server, directory)
            except Exception as cleanup:
                error.add_note(f"Listener shutdown: {cleanup}")
            error.add_note(f"Listener log:\n{logfile.read_text(errors='replace')}")
            raise
        else:
            stop_server(server, directory)


def stop_server(server, directory):
    try:
        (directory / "stop").touch()
        if server.wait(timeout=15) != 0:
            raise RuntimeError(f"AlienDB listener exited {server.returncode}:\n{(directory / 'server.log').read_text(errors='replace')}")
    finally:
        if server.poll() is None:
            server.kill()
            server.wait()


class PostgreSQL:
    def __init__(self, driver, port):
        self.driver = driver
        self.db = driver.Connection("bench", host="127.0.0.1", port=port, database="bench",
                                    password="pgbench-local", ssl_context=False, timeout=30)

    def close(self):
        self.db.close()

    def sql(self, sql):
        return self.db.run(sql) or []

    def prepare(self):
        return [self.db.prepare(sql.format(**{key: f":{key}" for key in keys})) for sql, keys in STATEMENTS]

    def execute(self, statement, keys, values):
        return statement.run(**{key: values[key] for key in keys})

    def retryable(self, error):
        return (isinstance(error, self.driver.DatabaseError) and error.args
                and isinstance(error.args[0], dict) and error.args[0].get("C") == "40001")


class SQLite:
    def __init__(self, path):
        self.db = sqlite3.connect(path, timeout=0, isolation_level=None)
        try:
            self.db.execute("PRAGMA synchronous = FULL")
            self.db.execute("PRAGMA wal_autocheckpoint = 0")
        except BaseException:
            self.db.close()
            raise

    def close(self):
        self.db.close()

    def sql(self, sql):
        return self.db.execute(sql).fetchall()

    def prepare(self):
        # sqlite3's per-connection statement cache retains these parameterized statements.
        return [sql.format(**dict.fromkeys(keys, "?")) for sql, keys in STATEMENTS]

    def execute(self, statement, keys, values):
        return self.db.execute(statement, tuple(values[key] for key in keys)).fetchall()

    def retryable(self, error):
        return (isinstance(error, sqlite3.OperationalError)
                and getattr(error, "sqlite_errorcode", 0) & 0xff == sqlite3.SQLITE_BUSY)


def initialize(db):
    for sql in DDL:
        db.sql(sql)
    for table, count in (("accounts", ACCOUNTS), ("tellers", TELLERS), ("branches", BRANCHES)):
        rows = ", ".join(f"({i}, 0)" for i in range(count))
        db.sql(f"INSERT INTO {table} (id, balance) VALUES {rows}")


def plan(client, count):
    rng = random.Random(9187 + client)
    return [dict(id=client * count + i, aid=rng.randrange(ACCOUNTS), tid=client,
                 bid=client % BRANCHES, delta=rng.randrange(-100, 101)) for i in range(count)]


def account_balance(db, statement, values):
    result = db.execute(statement, ACCOUNT_BALANCE[1], values)
    if len(result) != 1 or len(result[0]) != 1 or type(result[0][0]) is not int:
        raise RuntimeError(f"account lookup returned {result!r}")
    return result[0][0]


def transaction(db, statements, values, jitter):
    start = time.perf_counter_ns()
    for attempt in range(200):
        begun = False
        try:
            db.execute(statements[0], (), values)
            begun = True
            balance = account_balance(db, statements[1], values)
            db.execute(statements[2], STATEMENTS[2][1], values)
            if account_balance(db, statements[1], values) != balance + values["delta"]:
                raise RuntimeError(f"transaction {values['id']} did not read its own update")
            for (_, keys), stmt in zip(STATEMENTS[3:-2], statements[3:-2]):
                db.execute(stmt, keys, values)
            db.execute(statements[-2], (), values)
        except Exception as error:
            if not db.retryable(error):
                raise
            # SI COMMIT failures may have already closed the transaction. PostgreSQL
            # allows ROLLBACK in that state; SQLite busy failures leave it active.
            if begun:
                db.execute(statements[-1], (), values)
            time.sleep(jitter.uniform(0, min(0.02, 0.0002 * 2 ** min(attempt, 7))))
        else:
            return time.perf_counter_ns() - start, attempt
    raise RuntimeError(f"retry budget exhausted for transaction {values['id']}")


def verify(db, plans):
    rows = sorted((v["id"], v["aid"], v["tid"], v["bid"], v["delta"]) for txns in plans for v in txns)
    actual = db.sql("SELECT id, aid, tid, bid, delta FROM history ORDER BY id")
    if list(map(tuple, actual)) != rows:
        raise RuntimeError("history does not match the committed workload")
    for table, n, col in (("accounts", ACCOUNTS, 1), ("tellers", TELLERS, 2), ("branches", BRANCHES, 3)):
        totals = Counter()
        for row in rows:
            totals[row[col]] += row[4]
        actual = db.sql(f"SELECT id, balance FROM {table} ORDER BY id")
        if list(map(tuple, actual)) != [(i, totals[i]) for i in range(n)]:
            raise RuntimeError(f"{table} balances do not match the committed workload")


def measure(connect, clients, count):
    plans = [plan(i, count) for i in range(clients)]
    start = None

    def kickoff():
        nonlocal start
        start = time.perf_counter_ns()

    barrier = Barrier(clients, action=kickoff, timeout=60)

    def worker(i):
        jitter = random.Random(2101 + i)
        try:
            with closing(connect()) as db:
                prepared = db.prepare()
                barrier.wait()
                results = [transaction(db, prepared, v, jitter) for v in plans[i]]
                return time.perf_counter_ns(), results
        except BaseException:
            barrier.abort()
            raise

    with closing(connect()) as db:
        initialize(db)
    with ThreadPoolExecutor(max_workers=clients) as pool:
        results = list(pool.map(worker, range(clients)))
    end = max(finished for finished, _ in results)
    samples = sorted(latency for _, result in results for latency, _ in result)
    retries = sum(attempts for _, result in results for _, attempts in result)
    with closing(connect()) as db:
        verify(db, plans)
    return len(samples) * 1e9 / (end - start), retries, [samples[math.ceil(q * len(samples)) - 1] / 1e6 for q in (0.50, 0.95, 0.99)]


def report(engine, clients, count, measurement):
    tps, retries, (p50, p95, p99) = measurement
    print(f"{engine:<19} {clients:>7} {clients * count:>8} {tps:>10.2f} {p50:>9.3f} {p95:>9.3f} {p99:>9.3f} {retries:>8}", flush=True)


def interrupt(signum, _frame):
    raise KeyboardInterrupt(signal.Signals(signum).name)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--transactions", type=int, default=200, help="committed transactions per client (default: 200)")
    args = parser.parse_args()
    if sys.version_info < (3, 11):
        parser.exit(77, "[SKIP] pgbench-style comparison: Python 3.11+ required for SQLite error codes\n")
    if not 1 <= args.transactions <= 1000:
        parser.error("--transactions must be between 1 and 1000")
    try:
        import pg8000
        import pg8000.native as driver
    except ModuleNotFoundError as error:
        print(f"[SKIP] pgbench-style comparison: {error.name} not installed")
        return 77
    compiler = ROOT / "build/alien"
    tools = [shutil.which(name) for name in ("mktemp", "rm")]
    for name, tool in zip(("mktemp", "rm"), tools):
        if tool is None:
            print(f"[SKIP] pgbench-style comparison: {name} not found")
            return 77
    if not compiler.is_file():
        print("[SKIP] pgbench-style comparison: build/alien not found")
        return 77
    print(f"pg8000 {pg8000.__version__}; SQLite {sqlite3.sqlite_version}; "
          f"{args.transactions} transactions/client; AlienDB ACR workers={ACR_WORKERS}", flush=True)
    signal.signal(signal.SIGTERM, interrupt)
    with work_directory(*tools) as tmp:
        binary = tmp / "pgbench-server"
        subprocess.run([compiler, "--acr", "-O2", "--lib-dir", "lib", "--file", "bench/db/bench_pgbench_srv.aln",
                        "--bin", binary], cwd=ROOT, check=True, timeout=120,
                       env={**os.environ, "TMPDIR": str(tmp), "ALIEN_MACRO_CACHE": str(tmp / "macros")})
        print(f"{'engine':<19} {'clients':>7} {'commits':>8} {'TPS':>10} {'p50 ms':>9} {'p95 ms':>9} {'p99 ms':>9} {'retries':>8}", flush=True)
        for clients in (1, 4, 8):
            rows = ACCOUNTS + TELLERS + BRANCHES + clients * args.transactions + 1
            with postgres_server(binary, tmp / f"pg-{clients}", rows) as port:
                report("AlienDB sync WAL", clients, args.transactions,
                       measure(lambda: PostgreSQL(driver, port), clients, args.transactions))
            path = tmp / f"sqlite-{clients}.db"
            with closing(SQLite(path)) as db:
                if db.sql("PRAGMA journal_mode = WAL") != [("wal",)]:
                    raise RuntimeError("unable to enable SQLite WAL")
                report("SQLite WAL FULL", clients, args.transactions, measure(lambda: SQLite(path), clients, args.transactions))
    print("[PASS] Account, teller, branch and history rows verified for all six workloads.")
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except KeyboardInterrupt:
        sys.exit(130)
