#!/usr/bin/env python3
"""Measure native ALNR and PostgreSQL 17.2 on identical four-write TCP transactions.

Set ALIEN_MACRO_CACHE to an existing private (0700) directory, then run from
any directory with PostgreSQL 17.2 on PATH, or use --pg-bin.
This independent wire driver is also responsible for process isolation and verification.
Each arm starts from a fresh durable checkpoint and empty history. PostgreSQL
uses extended queries in both arms, without per-transaction logging. Mean latency
comes from in-memory ALNR timings or the pgbench summary, not percentiles.
"""

import argparse
import collections
import contextlib
import json
import os
from pathlib import Path
import platform
import re
import selectors
import shutil
import signal
import socket
import statistics
import struct
import subprocess
import time

ROOT = Path(__file__).resolve().parents[2]
CLIENTS = (1, 4, 8, 16)
SIZES = {"accounts": 100_000, "branches": 10, "tellers": 100}
TIMEOUT = 120
MAX_FRAME = 1 << 20
SERVER_WORKERS = 4
SERVER_NURSERY_KIB = 256
SERVER_REDUCTION_BUDGET = 12_000
CLIENT_WORKERS = 1
PIPE_CLIENTS = 8
PIPE_DEPTH = 16
HEADER = struct.Struct("<4sIBI")

ARMS = {
    "alnr": "AlienDB ALNR v1 (1-RTT binary RPC)",
    "pg17_function": "PostgreSQL 17.2 (1-RTT PL/pgSQL function)",
    "pg17_sql": "PostgreSQL 17.2 (6-RTT pgbench SQL)",
}

# Share workload arithmetic and the four DML statements across PostgreSQL arms.
KEYS = r"""
\set n :n + 1
\set x :client_id * 1009 + :n * 7919
\set aid 1 + :x % 100000
\set bid 1 + :x % 10
\set tid 1 + :x % 100
\set delta 2 * (:n % 2) - 1
\set hid :client_id * :txns + :n
"""
WRITES = """\
UPDATE accounts SET balance = balance + {delta} WHERE id = {aid};
UPDATE branches SET balance = balance + {delta} WHERE id = {bid};
UPDATE tellers SET balance = balance + {delta} WHERE id = {tid};
INSERT INTO history VALUES ({hid}, {aid}, {bid}, {tid}, {delta});
"""
PARAMS = ("aid", "bid", "tid", "delta", "hid")
SQL_SCRIPT = KEYS + "BEGIN;\n" + WRITES.format(**{p: f":{p}" for p in PARAMS}) + "COMMIT;\n"
FUNCTION_SCRIPT = KEYS + "SELECT pg_alnr_transfer(:aid, :bid, :tid, :delta, :hid);\n"
FUNCTION_SQL = """\
CREATE OR REPLACE FUNCTION pg_alnr_transfer(p_aid int, p_bid int, p_tid int, p_delta int, p_hid int)
RETURNS int AS $$
BEGIN
""" + WRITES.format(**{p: f"p_{p}" for p in PARAMS}) + """\
RETURN 0;
END;
$$ LANGUAGE plpgsql;
"""


def command(args, **kwargs):
    """Run a bounded noninteractive command and keep PostgreSQL stderr on failure."""
    return subprocess.run(args, check=True, timeout=TIMEOUT, text=True, **kwargs).stdout


@contextlib.contextmanager
def process(args, **kwargs):
    """Always terminate and reap the process and its process group on exit."""
    child = subprocess.Popen(args, start_new_session=True, **kwargs)
    try:
        yield child
    finally:
        try:
            if child.poll() is None:
                os.killpg(child.pid, signal.SIGTERM)
                child.wait(timeout=10)
        except (ProcessLookupError, subprocess.TimeoutExpired):
            pass
        finally:
            with contextlib.suppress(ProcessLookupError):
                os.killpg(child.pid, signal.SIGKILL)
            child.wait(timeout=10)
            for pipe in (child.stdin, child.stdout, child.stderr):
                if pipe is not None:
                    pipe.close()


def ready_line(child, deadline):
    """Read one small readiness marker with a deadline, even if startup hangs."""
    with selectors.DefaultSelector() as sel:
        sel.register(child.stdout, selectors.EVENT_READ)
        if not sel.select(max(0, deadline - time.monotonic())):
            raise TimeoutError("no readiness marker from child")
    line = child.stdout.readline().strip()
    if not line:
        raise RuntimeError(f"child ended before readiness: {child.poll()}")
    return line


def finish(child, **kwargs):
    """Collect bounded output and fail if the child returned a nonzero status."""
    out, _ = child.communicate(timeout=TIMEOUT, **kwargs)
    if child.returncode != 0:
        raise RuntimeError(f"child exited {child.returncode}: {out}")
    return out


def ioread(sock, n):
    """Read exactly one header/payload segment without consuming its successor."""
    out = bytearray()
    while len(out) < n:
        part = sock.recv(n - len(out))
        if not part:
            raise EOFError("incomplete ALNR frame")
        out.extend(part)
    return out


def rpc(sock, op, payload=b""):
    """Exercise the independent ALNR wire codec for administration and validation."""
    req = 17
    sock.sendall(HEADER.pack(b"ALDB", len(payload), op, req) + payload)
    magic, size, echo, echoed_req = HEADER.unpack(ioread(sock, HEADER.size))
    if (magic, echo, echoed_req) != (b"ALDB", op, req) or not 1 <= size <= MAX_FRAME:
        raise RuntimeError("invalid ALNR response envelope")
    status, *body = ioread(sock, size)
    if status != 0:
        raise RuntimeError(f"ALNR opcode {op} returned status {status}")
    return bytes(body)


def expected(clients, txns):
    """Compute exact row counts and balance checksums independently of both engines."""
    balances = {name: collections.Counter() for name in SIZES}
    for c in range(clients):
        for n in range(1, txns + 1):
            x = c * 1009 + n * 7919
            for name, size in SIZES.items():
                balances[name][1 + x % size] += 2 * (n % 2) - 1
    return {
        **{name: [size, sum(balances[name].values()), sum(max(0, b) for b in balances[name].values())]
           for name, size in SIZES.items()},
        "history": [clients * txns, clients * (txns % 2), clients * ((txns + 1) // 2)],
    }


def verify_alnr(sock):
    """Use signed SIMD SUM/COUNT to verify all balances and history rows over TCP."""
    checks = {}
    for tid, name in enumerate((*SIZES, "history"), 1):
        col = 4 if name == "history" else 1
        total, count = struct.unpack("<qq", rpc(sock, 6, struct.pack("<IIq", tid, col, -(1 << 60))))
        positive, _ = struct.unpack("<qq", rpc(sock, 6, struct.pack("<IIq", tid, col, 1)))
        checks[name] = [count, total, positive]
    return checks


def drive_alnr(binary, port, clients, txns, env, depth):
    """Synchronize independently connected native processes and measure steady-state TCP."""
    with contextlib.ExitStack() as stack:
        children = [stack.enter_context(process([binary, "client", str(port), str(i), str(txns), str(depth)],
                    stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True, env=env)) for i in range(clients)]
        deadline = time.monotonic() + TIMEOUT
        for child in children:
            if ready_line(child, deadline) != "ready":
                raise RuntimeError("unexpected ALNR client readiness marker")
        for child in children:
            child.stdin.write("\n")
            child.stdin.flush()
        timings, latency = [], []
        exchanges = (txns + max(1, depth) - 1) // max(1, depth)
        for child in children:
            times, samples = parse_samples(finish(child), exchanges)
            timings.append(times)
            latency.extend(samples)
    elapsed = (max(b for _, b in timings) - min(a for a, _ in timings)) / 1e9
    return clients * txns / elapsed, statistics.mean(latency) / 1e6


def parse_samples(output, exchanges):
    """Keep actual RPC RTTs, not per-transaction latency imputed from a pipeline."""
    times, *samples = output.splitlines()
    start, end = map(int, times.split())
    samples = list(map(int, samples))
    if len(samples) != exchanges or end <= start or min(samples) <= 0:
        raise RuntimeError("invalid ALNR timing samples")
    return (start, end), samples


def drive_tls(binary, args, txns, env):
    """Use the ready server's pin and per-trial peer PSK over a private pipe."""
    port, pin, key = args
    with process([binary, "client-tls", port, str(txns)], stdin=subprocess.PIPE,
                 stdout=subprocess.PIPE, text=True, env=env) as client:
        times, latency = parse_samples(finish(client, input=f"{pin}\n{key}\n"), txns)
    return txns * 1e9 / (times[1] - times[0]), statistics.mean(latency) / 1e6


def run_alnr(work, binary, seed, mode, clients, txns, env, want, depth=0, tls=False):
    """Time one fresh ALNR server, then validate counts, balances and sync policy."""
    db = work / "alnr"
    shutil.copytree(seed, db)
    sync_mode = 0 if mode == "fsync" else 2
    args = [binary, "serve-tls", db, str(txns)] if tls else [binary, "serve", db]
    client_env = dict(env, ALIEN_ACR_WORKERS=str(CLIENT_WORKERS), ALIEN_ACR_NURSERY_KB="16", ALIEN_ACR_BUDGET="2000")
    with process(args, stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True, env=env) as srv:
        port, *tls_args = ready_line(srv, time.monotonic() + TIMEOUT).split()
        address = ("127.0.0.1", int(port))
        with socket.create_connection(address, timeout=10) as sock:
            rpc(sock, 10, bytes([sync_mode]))
            if struct.unpack("<5Q", rpc(sock, 11))[3] != sync_mode:
                raise RuntimeError(f"ALNR did not enter requested sync mode {sync_mode}")
        tps, mean_ms = (drive_tls(binary, tls_args, txns, client_env) if tls else
                       drive_alnr(binary, address[1], clients, txns, client_env, depth))
        with socket.create_connection(address, timeout=10) as sock:
            checks = verify_alnr(sock)
            commits, batches, _, observed_mode, peak = struct.unpack("<5Q", rpc(sock, 11))
        if checks != want or commits != clients * txns or observed_mode != sync_mode:
            raise RuntimeError(f"ALNR verification failed: {checks}, commits={commits}, mode={observed_mode}")
        if depth and (batches != clients * ((txns + depth - 1) // depth) or peak != min(depth, txns)):
            raise RuntimeError(f"pipeline group counts do not match the submitted frames: {batches}, peak={peak}")
        finish(srv, input="\n")
    return dict(tps=tps, mean_ms=mean_ms, verified=checks, sync_mode=observed_mode,
                group_commit_batches=batches, max_group_size=peak, mean_group_size=round(commits / batches, 4))


def find_port():
    """Select a loopback port for postgres; a subsequent bind conflict fails the trial."""
    with socket.socket() as s:
        s.bind(("127.0.0.1", 0))
        return s.getsockname()[1]


@contextlib.contextmanager
def pg_server(pg, data, work, mode):
    """Supervise the actual postmaster directly, avoiding a daemon escaping cleanup."""
    port = find_port()
    user = "alnr_bench"
    conn = ["-h", "127.0.0.1", "-p", str(port), "-U", user, "postgres"]
    with (work / "postgres.log").open("w+") as log:
        with process([pg / "postgres", "-D", data, "-h", "127.0.0.1", "-p", str(port),
                      "-k", "", "-c", "fsync=on", "-c", f"synchronous_commit={'on' if mode == 'fsync' else 'off'}"],
                     stdout=log, stderr=log) as child:
            deadline = time.monotonic() + 30
            # Require TCP readiness, plus readiness of this specific private postmaster.
            while True:
                if child.poll() is not None or time.monotonic() >= deadline:
                    log.seek(0)
                    raise RuntimeError(f"postgres startup failed:\n{log.read()}")
                if Path(data, "postmaster.pid").exists():
                    status = Path(data, "postmaster.pid").read_text().splitlines()
                    if len(status) >= 8 and status[0] == str(child.pid) and status[7].strip() == "ready":
                        break
                time.sleep(0.02)
            try:
                yield conn
            finally:
                # Fast shutdown flushes WAL and reaps child sessions.
                child.send_signal(signal.SIGINT)
                if child.wait(timeout=30) != 0:
                    raise RuntimeError("postgres failed clean shutdown")


def pg_seed(pg, work):
    """Build a durable PostgreSQL snapshot once and close it before copying."""
    data = work / "pg-seed"
    command([pg / "initdb", "-D", data, "-U", "alnr_bench", "-A", "trust", "--no-locale"], stdout=subprocess.DEVNULL)
    statements = [f"CREATE TABLE {n}(id bigint PRIMARY KEY,balance bigint NOT NULL);"
                  f"INSERT INTO {n} SELECT g, 0 FROM generate_series(1,{size}) g;" for n, size in SIZES.items()]
    statements.append("CREATE TABLE history(id bigint PRIMARY KEY,aid bigint NOT NULL,bid bigint NOT NULL,"
                      "tid bigint NOT NULL,delta bigint NOT NULL);")
    with pg_server(pg, data, work, "fsync") as conn:
        command([pg / "psql", "-Xq", "-v", "ON_ERROR_STOP=1", *conn],
                input="\n".join(statements + [FUNCTION_SQL, "VACUUM ANALYZE;", "CHECKPOINT;"]))
    return data


def verify_pg(pg, conn):
    """Run the same count and signed/positive sums used for the ALNR arm."""
    names = (*SIZES, "history")
    sql = " UNION ALL ".join(f"SELECT '{name}',count(*),coalesce(sum({c}),0),"
                            f"coalesce(sum(greatest(0,{c})),0) FROM {name}"
                            for name, c in zip(names, ["balance"] * 3 + ["delta"]))
    out = command([pg / "psql", "-XAt", "-v", "ON_ERROR_STOP=1", "-c", sql, *conn], stdout=subprocess.PIPE)
    return {name: list(map(int, values)) for name, *values in (line.split("|") for line in out.splitlines())}


def run_pg(work, pg, seed, mode, clients, txns, script, want):
    """Measure one exchange per statement, with no separate prepare RTT or transaction log."""
    data = work / "pg"
    shutil.copytree(seed, data)
    with pg_server(pg, data, work, mode) as conn:
        out = command([pg / "pgbench", "-n", "-M", "extended", "-c", str(clients), "-j", str(min(4, clients)),
                       "-t", str(txns), "-D", "n=0", "-D", f"txns={txns}", "-f", script, *conn],
                      cwd=work, stdout=subprocess.PIPE, env=dict(os.environ, LC_ALL="C"))
        tps = re.search(r"^tps = ([0-9.]+) \(without initial connection time\)$", out, re.M)
        mean = re.search(r"^latency average = ([0-9.]+) ms$", out, re.M)
        total = clients * txns
        processed = re.search(rf"^number of transactions actually processed: {total}/{total}$", out, re.M)
        no_failures = re.search(r"^number of failed transactions: 0 ", out, re.M)
        checks = verify_pg(pg, conn)
        if not (tps and mean and processed and no_failures) or checks != want:
            raise RuntimeError(f"PostgreSQL verification failed: {checks}\n{out}")
    return dict(tps=float(tps[1]), mean_ms=float(mean[1]), verified=checks)


def summarize(trials):
    """Retain repetitions and verified checks while showing median throughput and latency."""
    return {
        **{k: round(statistics.median(r[k] for r in trials), 4) for k in ("tps", "mean_ms")},
        "trials": trials,
    }


def additional_arms(work, binary, seed, env, txns, repeats):
    """Report pipeline and one-shot pinned TLS separately from the one-RTT comparison."""
    rows = []
    for mode in ("fsync", "async"):
        for name, clients, depth in (("pipeline", PIPE_CLIENTS, PIPE_DEPTH), ("mtls", 1, 0)):
            tls = name == "mtls"
            want = expected(clients, txns)
            trials = []
            for rep in range(repeats):
                trial = work / f"{mode}-{name}-{rep}"
                trial.mkdir()
                trials.append(run_alnr(trial, binary, seed, mode, clients, txns, env, want, depth=depth, tls=tls))
                shutil.rmtree(trial)
            row = dict(arm=name, mode=mode, clients=clients, transactions_per_exchange=max(1, depth),
                       connection_policy="fresh TCP + TLS 1.3 + client PSK per exchange" if tls else "persistent TCP",
                       **summarize(trials))
            rows.append(row)
            print(f"{mode:5s} {clients:2d}c {name}: {row['tps']:.1f} TPS, {row['mean_ms']:.4f} ms mean RPC", flush=True)
    return rows


def report_json(report):
    """Keep verification triples on one line without hiding individual trials."""
    pretty = json.dumps(report, indent=2)
    return re.sub(r"\[\s*(-?\d+(?:,\s*-?\d+)+)\s*\]",
                  lambda m: "[" + " ".join(m[1].split()) + "]", pretty) + "\n"


def main():
    """Preflight, compile once, rotate run order, and write results only after verification."""
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--pg-bin", type=Path, help="PostgreSQL bin directory (default: postgres on PATH)")
    parser.add_argument("--out", type=Path, default=ROOT / "bench/db/results_alnr_vs_pg17.json")
    parser.add_argument("--txns", type=int, default=1000, help="transactions per client per trial")
    parser.add_argument("--repeats", type=int, default=3)
    args = parser.parse_args()
    if not 1 <= args.txns <= 100_000 or not 1 <= args.repeats <= 30:
        parser.error("txns must be 1..100000, repeats 1..30")
    postgres = shutil.which("postgres") if args.pg_bin is None else args.pg_bin / "postgres"
    if postgres is None:
        print("[SKIP] ALNR vs PostgreSQL: postgres not found")
        return 1
    pg = Path(postgres).resolve().parent
    alien = ROOT / "build/alien"
    required = [alien, *(pg / exe for exe in ("postgres", "pgbench", "initdb", "psql"))]
    missing = [str(x) for x in required if not os.access(x, os.X_OK)]
    missing += [x for x in ("mktemp", "rm") if not shutil.which(x)]
    if missing:
        for executable in missing:
            print(f"[SKIP] ALNR vs PostgreSQL: {executable} not found")
        return 1
    version = command([pg / "postgres", "--version"], stdout=subprocess.PIPE).strip()
    if not version.endswith(" 17.2"):
        parser.error(f"expected PostgreSQL 17.2, got {version}")
    cache = Path(os.environ.get("ALIEN_MACRO_CACHE", ""))
    if not cache.is_absolute() or not cache.is_dir() or cache.stat().st_mode & 0o777 != 0o700:
        parser.error("ALIEN_MACRO_CACHE must be an existing 0700 directory")
    env = {k: v for k, v in os.environ.items() if not k.startswith("ALIEN_ACR_")}
    env.update(ALIEN_ACR_WORKERS=str(SERVER_WORKERS), ALIEN_ACR_NURSERY_KB=str(SERVER_NURSERY_KIB),
               ALIEN_ACR_BUDGET=str(SERVER_REDUCTION_BUDGET))
    # Do not inherit a service file/password/connection option from a user's PG setup.
    for var in tuple(os.environ):
        if var.startswith("PG"):
            del os.environ[var]
    work = Path(command(["mktemp", "-d"], stdout=subprocess.PIPE).strip())
    try:
        binary = work / "bench_alnr_srv"
        command([alien, "--acr", "--lib-dir", "lib", "--strict-types", "-O2", "--file", "bench/db/bench_alnr_srv.aln",
                 "--bin", binary], cwd=ROOT, env=env)
        seed = work / "alnr-seed"
        command([binary, "seed", seed], env=env)
        pgdata = pg_seed(pg, work)
        scripts = {arm: work / f"{arm}.pgb" for arm in ARMS if arm != "alnr"}
        scripts["pg17_function"].write_text(FUNCTION_SCRIPT)
        scripts["pg17_sql"].write_text(SQL_SCRIPT)
        results = []
        for mode in ("fsync", "async"):
            for clients in CLIENTS:
                want = expected(clients, args.txns)
                arms = list(ARMS)
                if len(results) % 2:
                    arms.reverse()
                trials = {arm: [] for arm in arms}
                trial_order = []
                for rep in range(args.repeats):
                    offset = rep % len(arms)
                    order = arms[offset:] + arms[:offset]
                    trial_order.append(order)
                    for arm in order:
                        trial = work / f"{mode}-{clients}-{rep}-{arm}"
                        trial.mkdir()
                        if arm == "alnr":
                            record = run_alnr(trial, binary, seed, mode, clients, args.txns, env, want)
                        else:
                            record = run_pg(trial, pg, pgdata, mode, clients, args.txns, scripts[arm], want)
                        trials[arm].append(record)
                        shutil.rmtree(trial)
                summaries = {arm: summarize(trials[arm]) for arm in ARMS}
                results.append(dict(mode=mode, clients=clients, trial_order=trial_order, **summaries))
                tps = ", ".join(f"{arm} {row['tps']:.1f} TPS" for arm, row in summaries.items())
                print(f"{mode:5s} {clients:2d}c: {tps}", flush=True)
        mount = shutil.which("findmnt")
        filesystem = command([mount, "-no", "FSTYPE", "-T", str(work)], stdout=subprocess.PIPE).strip() if mount else None
        report = dict(postgres=version, transactions_per_client=args.txns, repeats=args.repeats,
                      arms=ARMS, pgbench_query_mode="extended", pgbench_transaction_logging=False,
                      architecture=platform.machine(), filesystem=filesystem, latency_unit="ms",
                      latency=dict(alnr="Mean client RPC duration from in-memory timings",
                                   pgbench="Summary latency average (estimated from runtime and client count); no per-tx log",
                                   aggregate="Median of trial means"),
                      cpu_affinity_count=len(os.sched_getaffinity(0)), alien_server_workers=SERVER_WORKERS,
                      alien_server_nursery_kib=SERVER_NURSERY_KIB, alien_server_reduction_budget=SERVER_REDUCTION_BUDGET,
                      alien_client_workers=CLIENT_WORKERS,
                      durability=dict(fsync="ALNR fdatasync per group; PostgreSQL synchronous_commit=on",
                                      async_mode="ALNR pwrite before ack + periodic fdatasync; PostgreSQL synchronous_commit=off"),
                      verified_fields=["row_count", "signed_sum", "positive_sum"], table_rows=SIZES, results=results,
                      additional_arms=additional_arms(work, binary, seed, env, args.txns, args.repeats))
        args.out.write_text(report_json(report))
        return 0
    finally:
        command(["rm", "-rf", "--", work])


def interrupted(signum, _frame):
    """Unwind through process and directory cleanup on external timeout."""
    raise SystemExit(128 + signum)


if __name__ == "__main__":
    signal.signal(signal.SIGTERM, interrupted)
    raise SystemExit(main())
