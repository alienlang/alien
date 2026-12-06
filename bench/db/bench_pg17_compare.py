#!/usr/bin/env python3
"""Head-to-head OLTP comparison: real PostgreSQL 17 vs the AlienDB acr_pg_srv loopback server.

Both servers run on 127.0.0.1 in a private mktemp -d directory and get the exact same TPC-B-like workload
(10,000 accounts, 16 tellers, 4 branches, an insert-only history table), driven at 1, 4, 8 and 16 clients by:
  * pgbench   the real PostgreSQL C client, prepared statements (-M prepared), serialization retries enabled
              (--max-tries), per-transaction latency logs for p50 / p99;
  * pg8000    the pure-Python driver, one OS process per client (no GIL sharing), prepared statements,
              40001 retried by the client, p50 / p99 from per-transaction wall clocks.
Durability tiers are matched pairwise and labeled:
  PG17 sync_commit=on  vs AlienDB DurableTier2Sync    (WAL fsync / fdatasync before COMMIT returns)
  PG17 sync_commit=off vs AlienDB DurableWalBuffered  (PG acks before the WAL write; AlienDB writes the WAL record
                                                        to the OS page cache before it acks, so it survives a
                                                        process crash but not power loss)
Isolation is each server's default: PostgreSQL READ COMMITTED (row locks wait); AlienDB snapshot isolation
(first-committer-wins, with server-side commit replay of conflicting additive increments).
Every run starts from a freshly created schema and is verified afterwards: the history row count equals the
committed transactions and the account, teller, branch and history deltas all sum to the same total.

Usage (PostgreSQL binaries from --pg-bin, $PG_BIN, or PATH; pg8000 from PYTHONPATH):
  python3 bench/db/bench_pg17_compare.py [--pg-bin DIR] [--clients 1,4,8,16] [--transactions 300]
                                         [--drivers pgbench,pg8000] [--json-out FILE]
A missing optional tool prints [SKIP] for the checks that need it.
"""

import argparse
import json
import math
import multiprocessing as mp
import os
import random
import re
import shutil
import signal
import socket
import subprocess
import sys
import time
from contextlib import contextmanager
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
ACCOUNTS, TELLERS, BRANCHES = 10000, 16, 4
PASSWORD = "pgbench-local"
TXN_SQL = (
    "BEGIN",
    "SELECT balance FROM accounts WHERE id = $1",
    "UPDATE accounts SET balance = balance + $1 WHERE id = $2",
    "UPDATE tellers SET balance = balance + $1 WHERE id = $2",
    "UPDATE branches SET balance = balance + $1 WHERE id = $2",
    "INSERT INTO history (id, aid, tid, bid, delta) VALUES ($1, $2, $3, $4, $5)",
    "COMMIT",
)
PGBENCH_SCRIPT = """\\set aid random(0, {a})
\\set tid random(0, {t})
\\set bid random(0, {b})
\\set delta random(-5000, 5000)
\\set hid random(1, 1000000000000000000)
BEGIN;
SELECT balance FROM accounts WHERE id = :aid;
UPDATE accounts SET balance = balance + :delta WHERE id = :aid;
UPDATE tellers SET balance = balance + :delta WHERE id = :tid;
UPDATE branches SET balance = balance + :delta WHERE id = :bid;
INSERT INTO history (id, aid, tid, bid, delta) VALUES (:hid, :aid, :tid, :bid, :delta);
COMMIT;
""".format(a=ACCOUNTS - 1, t=TELLERS - 1, b=BRANCHES - 1)
TIMEOUT = 600


def schema_sql():
    def rows(lo, hi):
        return ", ".join("({}, 0)".format(i) for i in range(lo, hi))

    def inserts(table, n):
        # Chunks of 1,000 rows keep each statement below AlienDB's 64 KiB SQL cap.
        return ["INSERT INTO {} (id, balance) VALUES {}".format(table, rows(lo, min(n, lo + 1000)))
                for lo in range(0, n, 1000)]
    return [
        "CREATE TABLE accounts (id INTEGER PRIMARY KEY, balance INTEGER NOT NULL)",
        "CREATE TABLE tellers (id INTEGER PRIMARY KEY, balance INTEGER NOT NULL)",
        "CREATE TABLE branches (id INTEGER PRIMARY KEY, balance INTEGER NOT NULL)",
        "CREATE TABLE history (id BIGINT PRIMARY KEY, aid INTEGER NOT NULL, tid INTEGER NOT NULL, "
        "bid INTEGER NOT NULL, delta INTEGER NOT NULL)",
    ] + inserts("accounts", ACCOUNTS) + inserts("tellers", TELLERS) + inserts("branches", BRANCHES)


def free_port():
    with socket.socket(socket.AF_INET, socket.SOCK_STREAM) as s:
        s.bind(("127.0.0.1", 0))
        return s.getsockname()[1]


def run(cmd, **kw):
    kw.setdefault("timeout", TIMEOUT)
    return subprocess.run([str(c) for c in cmd], **kw)


@contextmanager
def work_directory():
    mktemp, rm = shutil.which("mktemp"), shutil.which("rm")
    d = Path(subprocess.check_output([mktemp, "-d", "/tmp/aliendb_pg17cmp.XXXXXXXX"], text=True).strip())
    try:
        yield d
    finally:
        subprocess.run([rm, "-rf", "--", str(d)], check=False, timeout=120)


class PgTools:
    def __init__(self, bindir):
        self.bindir = bindir
        self.missing = [n for n in ("initdb", "pg_ctl", "postgres", "psql", "pgbench") if not self.path(n).is_file()]

    def path(self, name):
        return Path(self.bindir) / name if self.bindir else Path(shutil.which(name) or "/nonexistent/" + name)

    def env(self, extra=None):
        env = dict(os.environ, PGPASSWORD=PASSWORD)
        libdir = (Path(self.bindir).parent / "lib") if self.bindir else None
        if libdir and libdir.is_dir():
            env["LD_LIBRARY_PATH"] = str(libdir) + ((":" + env["LD_LIBRARY_PATH"]) if env.get("LD_LIBRARY_PATH") else "")
        if extra:
            env.update(extra)
        return env

    def psql(self, port, db, sql_list, quiet=True):
        args = [self.path("psql"), "-X", "-q", "-v", "ON_ERROR_STOP=1", "-h", "127.0.0.1", "-p", port, "-U", "bench",
                "-d", db, "-At"]
        for sql in sql_list:
            args += ["-c", sql]
        r = run(args, env=self.env(), capture_output=True, text=True)
        if r.returncode != 0:
            raise RuntimeError("psql failed: " + r.stderr.strip())
        return r.stdout


@contextmanager
def postgres_server(tools, root, sync_commit):
    data = root / ("pgdata-" + sync_commit)
    log = root / ("pg-" + sync_commit + ".log")
    run([tools.path("initdb"), "-D", data, "-U", "bench", "--auth=trust", "-E", "UTF8", "--no-locale"],
        env=tools.env(), check=True, capture_output=True)
    port = free_port()
    opts = "-p {} -k {} -c listen_addresses=127.0.0.1 -c synchronous_commit={} -c max_connections=64".format(
        port, root, sync_commit)
    run([tools.path("pg_ctl"), "-D", data, "-w", "-t", "60", "-l", log, "-o", opts, "start"], env=tools.env(),
        check=True, capture_output=True)
    try:
        yield str(port)
    finally:
        r = run([tools.path("pg_ctl"), "-D", data, "-m", "fast", "-w", "-t", "60", "stop"], env=tools.env(),
                capture_output=True)
        if r.returncode != 0:
            run([tools.path("pg_ctl"), "-D", data, "-m", "immediate", "stop"], env=tools.env(), capture_output=True)


def build_alien_server(root):
    binary = root / "acr_pg_srv_bench"
    env = dict(os.environ, TMPDIR=str(root))
    env.setdefault("ALIEN_MACRO_CACHE", str(root / "macros"))
    run([ROOT / "build/alien", "--acr", "-O2", "--lib-dir", "lib", "--file", "bench/db/bench_pgbench_srv.aln", "--bin",
         binary], cwd=ROOT, env=env, check=True, capture_output=True)
    return binary


@contextmanager
def alien_server(binary, root, tier, tag, workers):
    work = root / ("alien-" + tag)
    work.mkdir()
    log = (work / "server.log").open("wb")
    proc = subprocess.Popen([str(binary), str(work), "2000000", tier], stdout=log, stderr=subprocess.STDOUT,
                            stdin=subprocess.DEVNULL, cwd=str(ROOT),
                            env=dict(os.environ, ALIEN_ACR_WORKERS=str(workers)))
    try:
        deadline = time.monotonic() + 30
        port = None
        while time.monotonic() < deadline and proc.poll() is None:
            try:
                txt = (work / "ready").read_text()
                if txt.endswith("\n"):
                    port = int(txt)
                    break
            except FileNotFoundError:
                pass
            time.sleep(0.02)
        if port is None:
            raise RuntimeError("AlienDB server did not become ready: " + (work / "server.log").read_text())
        yield str(port)
    finally:
        (work / "stop").touch()
        try:
            proc.wait(timeout=30)
        except subprocess.TimeoutExpired:
            proc.kill()
            proc.wait()
        log.close()


def percentile(sorted_vals, q):
    if not sorted_vals:
        return float("nan")
    return sorted_vals[max(0, math.ceil(q * len(sorted_vals)) - 1)]


def run_pgbench(tools, port, db, clients, txns, root, tag, extra_env):
    script = root / "tpcb.sql"
    script.write_text(PGBENCH_SCRIPT)
    logdir = root / ("pgbench-log-" + tag)
    logdir.mkdir()
    r = run([tools.path("pgbench"), "-n", "-f", script, "-M", "prepared", "--max-tries=1000", "-c", clients, "-j",
             clients, "-t", txns, "-l", "--log-prefix", logdir / "log", "-h", "127.0.0.1", "-p", port, "-U", "bench",
             db], env=tools.env(extra_env), capture_output=True, text=True)
    out = r.stdout + r.stderr
    if r.returncode != 0:
        raise RuntimeError("pgbench failed:\n" + out)
    tps = float(re.search(r"tps = ([0-9.]+)", out).group(1))
    m = re.search(r"number of transactions retried: (\d+)", out)
    retries = int(m.group(1)) if m else 0
    m = re.search(r"number of transactions actually processed: (\d+)", out)
    done = int(m.group(1)) if m else clients * txns
    lat = []
    for f in logdir.iterdir():
        for line in f.read_text().splitlines():
            parts = line.split()
            if len(parts) >= 3 and parts[2].isdigit():
                lat.append(int(parts[2]) / 1000.0)
    lat.sort()
    return {"tps": tps, "p50": percentile(lat, 0.50), "p99": percentile(lat, 0.99), "retries": retries, "commits": done}


def pg8000_worker(args):
    port, client, txns, sync_off, barrier, out = args
    import pg8000.native as driver
    rng = random.Random(9187 + client)
    plans = [(rng.randrange(ACCOUNTS), rng.randrange(TELLERS), rng.randrange(BRANCHES), rng.randrange(-5000, 5001),
              client * 10000000 + i + 1) for i in range(txns)]
    db = driver.Connection("bench", host="127.0.0.1", port=int(port), database="bench", password=PASSWORD,
                           timeout=60)
    try:
        if sync_off:
            db.run("SET synchronous_commit TO off")
        names = ("aid", "delta", "tid", "bid", "hid")
        stmts = [db.prepare(sql.replace("$1", ":p1").replace("$2", ":p2").replace("$3", ":p3")
                            .replace("$4", ":p4").replace("$5", ":p5")) for sql in TXN_SQL]
        rollback = db.prepare("ROLLBACK")
        barrier.wait(timeout=120)
        lat, retries = [], 0
        t_start = time.perf_counter()
        for aid, tid, bid, delta, hid in plans:
            t0 = time.perf_counter_ns()
            for attempt in range(1000):
                begun = False
                try:
                    stmts[0].run()
                    begun = True
                    stmts[1].run(p1=aid)
                    stmts[2].run(p1=delta, p2=aid)
                    stmts[3].run(p1=delta, p2=tid)
                    stmts[4].run(p1=delta, p2=bid)
                    stmts[5].run(p1=hid, p2=aid, p3=tid, p4=bid, p5=delta)
                    stmts[6].run()
                    break
                except driver.DatabaseError as e:
                    code = e.args[0].get("C") if e.args and isinstance(e.args[0], dict) else None
                    if code != "40001":
                        raise
                    retries += 1
                    if begun:
                        rollback.run()
            else:
                raise RuntimeError("retry budget exhausted")
            lat.append((time.perf_counter_ns() - t0) / 1e6)
        out.put((client, time.perf_counter() - t_start, lat, retries, None))
    except BaseException as e:  # report instead of hanging the parent
        out.put((client, 0.0, [], 0, repr(e)))
        try:
            barrier.abort()
        except Exception:
            pass
    finally:
        db.close()


def run_pg8000(port, clients, txns, sync_off):
    ctx = mp.get_context("fork")
    barrier = ctx.Barrier(clients + 1)
    out = ctx.Queue()
    procs = [ctx.Process(target=pg8000_worker, args=((port, c, txns, sync_off, barrier, out),)) for c in range(clients)]
    for p in procs:
        p.start()
    try:
        barrier.wait(timeout=120)
        t0 = time.perf_counter()
        results = [out.get(timeout=TIMEOUT) for _ in procs]
        wall = time.perf_counter() - t0
    finally:
        for p in procs:
            p.join(timeout=30)
            if p.is_alive():
                p.kill()
    errs = [r[4] for r in results if r[4]]
    if errs:
        raise RuntimeError("pg8000 worker failed: " + errs[0])
    lat = sorted(x for r in results for x in r[2])
    return {"tps": len(lat) / wall, "p50": percentile(lat, 0.50), "p99": percentile(lat, 0.99),
            "retries": sum(r[3] for r in results), "commits": len(lat)}


def verify(tools, port, db, commits):
    out = tools.psql(port, db, [
        "SELECT COUNT(*) FROM history", "SELECT SUM(delta) FROM history", "SELECT SUM(balance) FROM accounts",
        "SELECT SUM(balance) FROM tellers", "SELECT SUM(balance) FROM branches"]).split()
    count = int(out[0])
    sums = [int(x) if x not in ("", "NULL") else 0 for x in out[1:]]
    if count != commits or len(set(sums)) != 1:
        raise RuntimeError("verification failed: history={} commits={} sums={}".format(count, commits, sums))


def fresh_pg_db(tools, port):
    tools.psql(port, "postgres", ["DROP DATABASE IF EXISTS bench", "CREATE DATABASE bench"])
    tools.psql(port, "bench", schema_sql())


def report(rows, engine, tier, driver, clients, m):
    rows.append(dict(engine=engine, tier=tier, driver=driver, clients=clients, **m))
    print("{:<10} {:<34} {:<8} {:>3} {:>10.1f} {:>8.3f} {:>8.3f} {:>7}".format(
        engine, tier, driver, clients, m["tps"], m["p50"], m["p99"], m["retries"]), flush=True)


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--pg-bin", default=os.environ.get("PG_BIN", ""), help="directory holding initdb/postgres/pgbench")
    ap.add_argument("--clients", default="1,4,8,16")
    ap.add_argument("--transactions", type=int, default=300, help="transactions per client")
    ap.add_argument("--drivers", default="pgbench,pg8000")
    ap.add_argument("--json-out", default="")
    ap.add_argument("--acr-workers", type=int, default=4, help="AlienDB ACR scheduler threads (default: 4)")
    args = ap.parse_args()
    clients = [int(c) for c in args.clients.split(",")]
    drivers = args.drivers.split(",")
    tools = PgTools(args.pg_bin)
    for t in ("mktemp", "rm"):
        if shutil.which(t) is None:
            print("[SKIP] PG17 comparison: {} not found".format(t))
            return 77
    if not (ROOT / "build/alien").is_file():
        print("[SKIP] PG17 comparison: build/alien not found")
        return 77
    if tools.missing:
        print("[SKIP] PG17 comparison: {} not found (use --pg-bin or $PG_BIN)".format(", ".join(tools.missing)))
        return 77
    if "pg8000" in drivers:
        try:
            import pg8000  # noqa: F401
        except ModuleNotFoundError:
            print("[SKIP] pg8000 driver: pg8000 not installed")
            drivers = [d for d in drivers if d != "pg8000"]
    signal.signal(signal.SIGTERM, lambda *_: (_ for _ in ()).throw(KeyboardInterrupt()))
    ver = run([tools.path("postgres"), "--version"], capture_output=True, text=True).stdout.strip()
    print("{}; AlienDB acr_pg_srv (build/alien --acr -O2, {} ACR workers); {} txns/client; clients {}".format(
        ver, args.acr_workers, args.transactions, clients), flush=True)
    rows = []
    with work_directory() as root:
        binary = build_alien_server(root)
        print("{:<10} {:<34} {:<8} {:>3} {:>10} {:>8} {:>8} {:>7}".format(
            "engine", "durability tier", "driver", "c", "TPS", "p50 ms", "p99 ms", "retries"), flush=True)
        for pg_mode, al_tier, al_label, pg_label in (
                ("on", "sync", "DurableTier2Sync (fdatasync)", "synchronous_commit=on (fsync)"),
                ("off", "buffered", "DurableWalBuffered (OS write)", "synchronous_commit=off (async)")):
            with postgres_server(tools, root, pg_mode) as pport:
                for drv in drivers:
                    for c in clients:
                        fresh_pg_db(tools, pport)
                        tag = "pg-{}-{}-{}".format(pg_mode, drv, c)
                        m = (run_pgbench(tools, pport, "bench", c, args.transactions, root, tag, {})
                             if drv == "pgbench" else run_pg8000(pport, c, args.transactions, pg_mode == "off"))
                        verify(tools, pport, "bench", m["commits"])
                        report(rows, "PG17", pg_label, drv, c, m)
            for drv in drivers:
                for c in clients:
                    tag = "{}-{}-{}".format(al_tier, drv, c)
                    with alien_server(binary, root, al_tier, tag, args.acr_workers) as aport:
                        tools.psql(aport, "bench", schema_sql())
                        m = (run_pgbench(tools, aport, "bench", c, args.transactions, root, tag, {})
                             if drv == "pgbench" else run_pg8000(aport, c, args.transactions, False))
                        verify(tools, aport, "bench", m["commits"])
                        report(rows, "AlienDB", al_label, drv, c, m)
    if args.json_out:
        Path(args.json_out).write_text(json.dumps({"postgres": ver, "transactions": args.transactions,
                                                   "results": rows}, indent=1) + "\n")
    print("[PASS] every run verified: history rows == commits, account/teller/branch/history sums equal")
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except KeyboardInterrupt:
        sys.exit(130)
