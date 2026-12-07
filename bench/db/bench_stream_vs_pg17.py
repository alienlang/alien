#!/usr/bin/env python3
"""Benchmark real synchronous WAL commits and live ALNR/PG17.2 notification delivery.

Run with postgres, initdb, psql and pg_config from the same 17.2 install on PATH,
plus the corresponding libpq. No Python dependencies beyond the standard library.
Each run uses fresh disk state. Every notification, old/new Alien row and PostgreSQL
re-query result is checked. One writer waits for all subscribers before the next write.
"""

import concurrent.futures
import contextlib
import ctypes as C
import json
import math
import os
from pathlib import Path
import platform
import queue
import select
import shutil
import signal
import socket
import statistics
import struct
import subprocess
import time

ROOT = Path(__file__).resolve().parents[2]
SOURCE = ROOT / "bench/db/bench_opt_stream_branch.aln"
OUTPUT = ROOT / "bench/db/results_opt_stream_w11.json"
COUNTS = (1, 4, 16)
UPDATES = 1000
WARMUP = 100
RUNS = 3
DEADLINE = 10
HDR = struct.Struct("<4sIBI")
ROW = struct.Struct("<IqHBqBq")
SUBSCRIBE = struct.Struct("<IBBIqI")


def require(condition, message):
    """Do not silently skip checks under python -O."""
    if not condition:
        raise RuntimeError(message)


def command(argv, *, timeout=60, **kwargs):
    """Run a bounded command with inherited stderr for clear failure reports."""
    return subprocess.run(argv, check=True, cwd=ROOT, timeout=timeout, text=True,
                          stdout=subprocess.PIPE, **kwargs).stdout.strip()


@contextlib.contextmanager
def scratch():
    """Remove the private tree even if a server or verification step fails."""
    root = Path(command(["mktemp", "-d", "-t", "alien-w11-bench.XXXXXXXX"]))
    try:
        yield root
    finally:
        command(["rm", "-rf", "--", root])


@contextlib.contextmanager
def daemon(argv, **kwargs):
    """Own and reap an entire process group, including PostgreSQL children."""
    p = subprocess.Popen(argv, cwd=ROOT, start_new_session=True, **kwargs)
    try:
        yield p
    finally:
        with contextlib.suppress(ProcessLookupError):
            if p.poll() is None:
                os.killpg(p.pid, signal.SIGTERM)
        try:
            p.wait(timeout=DEADLINE)
        except subprocess.TimeoutExpired:
            pass
        with contextlib.suppress(ProcessLookupError):
            os.killpg(p.pid, signal.SIGKILL)
        try:
            p.wait(timeout=DEADLINE)
        finally:
            for pipe in (p.stdin, p.stdout):
                if pipe is not None:
                    pipe.close()


def listener_port(proc):
    """Read one readiness line without risking an indefinite wait."""
    readable, _, _ = select.select([proc.stdout], [], [], DEADLINE)
    require(readable, "Alien stream did not become ready")
    return int(proc.stdout.readline())


def recv_exact(sock, n):
    """Read a bounded frame component despite arbitrary TCP segmentation."""
    data = bytearray(n)
    view = memoryview(data)
    while view:
        count = sock.recv_into(view)
        require(count > 0, "premature ALNR EOF")
        view = view[count:]
    return data


def read_frame(sock):
    """Decode one frame without consuming any bytes from the following frame."""
    magic, n, op, ident = HDR.unpack(recv_exact(sock, HDR.size))
    require(magic == b"ALDB" and n <= 1 << 20, "invalid ALNR frame")
    return op, ident, recv_exact(sock, n)


def write_frame(sock, op, ident, body):
    """Use a single send and a no-delay loopback socket for a complete request."""
    sock.sendall(HDR.pack(b"ALDB", len(body), op, ident) + body)


def alnr_call(sock, op, ident, body):
    """Check synchronous status and request correlation before accepting a reply."""
    write_frame(sock, op, ident, body)
    actual_op, actual_id, payload = read_frame(sock)
    require(actual_op == op and actual_id == ident and payload and payload[0] == 0,
            f"invalid ALNR reply to {op}/{ident}")
    return payload[1:]


def tcp(port):
    """Open one persistent loopback session per writer or subscriber."""
    sock = socket.create_connection(("127.0.0.1", port), timeout=DEADLINE)
    sock.setsockopt(socket.IPPROTO_TCP, socket.TCP_NODELAY, 1)
    sock.settimeout(DEADLINE)
    return sock


def alien_row(value):
    """Encode schema 1, PK 1, and the two integer column values."""
    return ROW.pack(1, 1, 2, 2, 1, 2, value)


def check_push(body, previous_lsn, value):
    """Validate exact before/after rows and strictly increasing LSNs."""
    lsn, commit, mode, old_size = struct.unpack_from("<QQBI", body)
    require(lsn > previous_lsn and mode == 0 and old_size == ROW.size, "invalid row delta header")
    off = 21 + old_size
    new_size, = struct.unpack_from("<I", body, off)
    require(body[21:off] == alien_row(value - 1) and new_size == ROW.size
            and len(body) == off + 4 + new_size and body[off + 4:] == alien_row(value),
            f"wrong row delta for {value}")
    return lsn, commit


def alien_reader(port, ident, ready, arrivals):
    """Read and time all pushes concurrently with the commit loop."""
    with tcp(port) as sock:
        baseline = alnr_call(sock, 12, ident, SUBSCRIBE.pack(1, 0, 2, 1, 0, 0))
        lsn, = struct.unpack("<Q", baseline)
        ready.put(ident)
        for value in range(1, WARMUP + UPDATES + 1):
            op, request_id, body = read_frame(sock)
            received = time.monotonic_ns()
            require((op, request_id) == (14, ident), "unexpected ALNR stream opcode or id")
            lsn, committed = check_push(body, lsn, value)
            arrivals.put((ident, value, received, received - committed))
        alnr_call(sock, 13, ident, b"")


class _Notify(C.Structure):
    """libpq PGnotify layout from libpq-fe.h."""
    _fields_ = [("name", C.c_char_p), ("pid", C.c_int), ("data", C.c_char_p), ("next", C.c_void_p)]


class Libpq:
    """Use PostgreSQL's own client library for LISTEN and the re-query."""

    def __init__(self, path):
        self.lib = C.CDLL(str(path))
        ptr, num, text = C.c_void_p, C.c_int, C.c_char_p
        specs = {
            "PQconnectdb": (ptr, text), "PQstatus": (num, ptr), "PQsocket": (num, ptr),
            "PQexec": (ptr, ptr, text), "PQresultStatus": (num, ptr), "PQntuples": (num, ptr),
            "PQgetvalue": (text, ptr, num, num), "PQgetisnull": (num, ptr, num, num),
            "PQclear": (None, ptr), "PQfinish": (None, ptr), "PQerrorMessage": (text, ptr),
            "PQconsumeInput": (num, ptr), "PQnotifies": (C.POINTER(_Notify), ptr), "PQfreemem": (None, ptr),
        }
        for name, (result, *args) in specs.items():
            f = getattr(self.lib, name)
            f.restype, f.argtypes = result, args

    @contextlib.contextmanager
    def connect(self, params):
        """Each thread uses an independent connection and releases it on exit."""
        c = self.lib.PQconnectdb(params.encode())
        require(c, "libpq could not allocate a connection")
        try:
            require(self.lib.PQstatus(c) == 0, self.lib.PQerrorMessage(c).decode())
            yield c
        finally:
            self.lib.PQfinish(c)

    def execute(self, c, sql, ncols=0):
        """Execute static SQL or SQL with driver-generated integer values only."""
        r = self.lib.PQexec(c, sql.encode())
        require(r, "NULL libpq execution result")
        try:
            want = 2 if ncols else 1  # PGRES_TUPLES_OK or PGRES_COMMAND_OK
            require(self.lib.PQresultStatus(r) == want, self.lib.PQerrorMessage(c).decode())
            if ncols:
                require(self.lib.PQntuples(r) == 1, "expected one PostgreSQL row")
                require(not any(self.lib.PQgetisnull(r, 0, i) for i in range(ncols)), "NULL PostgreSQL result")
                return tuple(int(self.lib.PQgetvalue(r, 0, i)) for i in range(ncols))
            return None
        finally:
            self.lib.PQclear(r)

    def notification(self, c):
        """Drain libpq's notify list before polling the fd again."""
        end = time.monotonic() + DEADLINE
        while True:
            note = self.lib.PQnotifies(c)
            if note:
                try:
                    require(note.contents.name == b"updates", "unexpected PG NOTIFY channel")
                    return int(note.contents.data)
                finally:
                    self.lib.PQfreemem(note)
            readable, _, _ = select.select([self.lib.PQsocket(c)], [], [], max(0, end - time.monotonic()))
            require(readable and self.lib.PQconsumeInput(c) == 1, "PG NOTIFY timeout or read failure")


def pg_reader(pq, params, ident, ready, arrivals):
    """After every NOTIFY, re-query the committed row and its transaction timestamp."""
    with pq.connect(params) as conn:
        pq.execute(conn, "LISTEN updates")
        ready.put(ident)
        for expected in range(1, WARMUP + UPDATES + 1):
            key = pq.notification(conn)
            require(key == 1, "unexpected PG notification key")
            value, commit_us = pq.execute(conn, "SELECT value, "
                "(extract(epoch FROM pg_xact_commit_timestamp(xmin))*1000000)::bigint "
                f"FROM bench WHERE id = {key} AND value >= 0", ncols=2)
            wall, received = time.time_ns(), time.monotonic_ns()
            require(value == expected, f"wrong PostgreSQL value: {value}, wanted {expected}")
            arrivals.put((ident, value, received, wall - commit_us * 1000))


def next_result(results, futures, end):
    """Surface reader exceptions promptly under a shared readiness or commit deadline."""
    while time.monotonic() < end:
        for f in futures:
            if f.done() and f.exception() is not None:
                f.result()
        try:
            return results.get(timeout=0.05)
        except queue.Empty:
            pass
    raise TimeoutError("missing subscriber readiness/event")


def drive(count, subscribe, update):
    """Measure every subscriber independently, checking exact fan-out and no duplicates."""
    ready, arrivals = queue.Queue(), queue.Queue()
    started_samples, committed_samples = [], []
    with concurrent.futures.ThreadPoolExecutor(max_workers=count) as threads:
        tasks = [threads.submit(subscribe, ident, ready, arrivals) for ident in range(count)]
        end = time.monotonic() + DEADLINE
        seen = {next_result(ready, tasks, end) for _ in tasks}
        require(len(seen) == count, "subscriber readiness duplicated")
        for value in range(1, WARMUP + UPDATES + 1):
            end = time.monotonic() + DEADLINE
            started = time.monotonic_ns()
            update(value)
            seen = set()
            for _ in tasks:
                ident, actual, arrived, commit_ns = next_result(arrivals, tasks, end)
                require(ident not in seen and actual == value, "duplicate or out-of-order commit notification")
                require(0 <= commit_ns and arrived >= started,
                        f"invalid clock sample at update {value}: commit={commit_ns}, request={arrived - started}")
                seen.add(ident)
                if value > WARMUP:
                    started_samples.append(arrived - started)
                    committed_samples.append(commit_ns)
        for reader in tasks:
            reader.result(timeout=DEADLINE)
        require(arrivals.empty(), "extra subscriber events")
    return {"request_to_delivery_us": percentiles(started_samples),
            "commit_to_delivery_us": percentiles(committed_samples)}


def percentiles(samples):
    """Use nearest-rank percentiles on all count*1000 delivered subscriber events."""
    xs = sorted(samples)
    return {f"p{pct}": xs[math.ceil(len(xs) * pct / 100) - 1] / 1000 for pct in (50, 99)}


def alien_run(exe, root, count):
    """Create a private two-column database and stop the ACR process gracefully."""
    root.mkdir()
    with daemon([exe, "--call", "xa-cli-main", "--", "serve", root],
                stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True) as proc:
        port = listener_port(proc)
        with tcp(port) as writer:
            alnr_call(writer, 3, 0, struct.pack("<I", 1) + alien_row(0))
            result = drive(count, lambda *args: alien_reader(port, *args),
                           lambda v: alnr_call(writer, 3, v, struct.pack("<I", 1) + alien_row(v)))
        stdout, _ = proc.communicate(input="\n", timeout=DEADLINE)
        require(proc.returncode == 0, f"Alien server failed to stop: {stdout}")
        return result


PG_SCHEMA = """
CREATE TABLE bench(id bigint PRIMARY KEY, value bigint NOT NULL);
INSERT INTO bench VALUES (1, 0);
CREATE FUNCTION on_update() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN PERFORM pg_notify('updates', NEW.id::text); RETURN NEW; END;
$$;
CREATE TRIGGER update_notify AFTER UPDATE ON bench FOR EACH ROW EXECUTE FUNCTION on_update();
"""


def pg_ready(psql, params, proc):
    """Wait for the private PostgreSQL server rather than sleeping a fixed interval."""
    end = time.monotonic() + DEADLINE
    while time.monotonic() < end and proc.poll() is None:
        check = subprocess.run([psql, "-XAt", params, "-c", "SELECT 1"], timeout=3,
                               stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        if check.returncode == 0:
            return
        time.sleep(0.05)
    raise RuntimeError("private PostgreSQL did not start; see server log")


def pg_run(bins, pq, seed, root, count):
    """Use a fresh PG data directory and isolated Unix socket namespace for each run."""
    root.mkdir()
    data = root / "data"
    shutil.copytree(seed, data)
    # No external network or port race. The socket directory is private and unique.
    params = f"host={root} port=5432 dbname=postgres user=postgres connect_timeout=2 options='-c statement_timeout=5000'"
    with (root / "postgres.log").open("w+") as log:
        try:
            with daemon([bins["postgres"], "-D", data, "-k", root, "-c", "listen_addresses=",
                         "-c", "synchronous_commit=on", "-c", "fsync=on", "-c", "track_commit_timestamp=on",
                         "-c", "autovacuum=off"], stdout=log, stderr=log) as proc:
                pg_ready(bins["psql"], params, proc)
                with pq.connect(params) as writer:
                    pq.execute(writer, PG_SCHEMA)
                    return drive(count, lambda *args: pg_reader(pq, params, *args),
                                 lambda v: pq.execute(writer, f"UPDATE bench SET value = {v} WHERE id = 1"))
        except Exception as exc:
            log.seek(0)
            raise RuntimeError(log.read()) from exc


def medians(runs):
    """Aggregate run percentiles, not percentiles over pooled runs."""
    return {metric: {p: statistics.median(run[metric][p] for run in runs) for p in ("p50", "p99")}
            for metric in runs[0]}


def preflight():
    """Require exact PG version and a preconfigured Alien macro cache."""
    require(os.environ.get("ALIEN_MACRO_CACHE"), "export ALIEN_MACRO_CACHE before running this benchmark")
    require(os.getuid() != 0, "initdb must run under an unprivileged account")
    tools = {name: shutil.which(name) for name in ("postgres", "initdb", "psql", "pg_config", "mktemp", "rm")}
    for name, path in tools.items():
        require(path, f"required tool not found: {name}")
    for key in ("postgres", "initdb", "psql", "pg_config"):
        version = command([tools[key], "--version"])
        require(version.split()[-1] == "17.2", f"expected PostgreSQL 17.2, found {version}")
    require(os.access(ROOT / "build/alien", os.X_OK), "missing build/alien")
    return tools


def main():
    """Interleave and verify all three runs per fan-out, then publish one JSON artifact."""
    bins = preflight()
    pq = Libpq(Path(command([bins["pg_config"], "--libdir"])) / "libpq.so")
    result = {
        "postgres": "17.2",
        "system": {"machine": platform.machine(), "available_cpus": len(os.sched_getaffinity(0)), "acr_workers": os.environ.get("ALIEN_ACR_WORKERS", "4")},
        "stream_method": {"updates_per_run": UPDATES, "warmup_updates_per_run": WARMUP,
                          "runs": RUNS, "percentiles": "median of run percentiles",
                          "durability": "synchronous WAL on both engines", "alien_transport": "ALNR over loopback TCP",
                          "pg_transport": "libpq over private Unix sockets, trigger + LISTEN/NOTIFY + SELECT",
                          "delivery": "current row available: fully received ALNR frame or completed PG re-query",
                          "comparable_metric": "request_to_delivery_us uses a monotonic writer start on both engines",
                          "commit_anchor": "Alien: monotonic, after synchronous WAL call; PG: wall clock, before WAL flush (track_commit_timestamp)"},
        "stream": {},
    }
    with scratch() as tmp:
        exe = tmp / "alien-w11"
        env = dict(os.environ, TMPDIR=str(tmp), ALIEN_ACR_WORKERS=result["system"]["acr_workers"])
        os.environ.setdefault("ALIEN_ACR_WORKERS", "4")
        command([ROOT / "build/alien", "--acr", "--strict-types", "-O2", "--lib-dir", "lib", "--file", SOURCE, "--bin", exe],
                env=env, timeout=120)
        result["native"] = json.loads(command([exe, "--call", "xa-cli-main"], env=env, timeout=90))
        pg_seed = tmp / "pg-seed"
        command([bins["initdb"], "-D", pg_seed, "-U", "postgres", "--auth=trust", "--no-locale", "--encoding=UTF8"])
        for count in COUNTS:
            alien, pg = [], []
            for run in range(RUNS):
                arms = ("alien", "pg") if (COUNTS.index(count) + run) % 2 == 0 else ("pg", "alien")
                for arm in arms:
                    if arm == "alien":
                        alien.append(alien_run(exe, tmp / f"a-{count}-{run}", count))
                    else:
                        pg.append(pg_run(bins, pq, pg_seed, tmp / f"p-{count}-{run}", count))
                print(f"verified {count} subscribers, run {run + 1}/{RUNS}", flush=True)
            result["stream"][str(count)] = {"alien": medians(alien), "postgres": medians(pg),
                                            "alien_runs": alien, "postgres_runs": pg}
    OUTPUT.write_text(json.dumps(result, indent=2, sort_keys=True) + "\n", encoding="utf-8")
    print(json.dumps({"native": result["native"], "stream": {
        n: {k: data[k] for k in ("alien", "postgres")} for n, data in result["stream"].items()}}, indent=2))


def terminate(signum, _frame):
    """Unwind context managers if the outer timeout interrupts a server run."""
    raise SystemExit(128 + signum)


if __name__ == "__main__":
    signal.signal(signal.SIGTERM, terminate)
    main()
