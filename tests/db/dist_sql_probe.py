#!/usr/bin/env python3
"""pg8000 probe for the AlienDB distributed SQL router (lib/exp/db/acr_dist_sql.aln).

Usage: dist_sql_probe.py PORT. Driven by tests/db/dist_sql_test.aln against a live 4-shard cluster: partition-pruned
point queries (1 shard hit), scatter-gather aggregates (N shard hits), cross-shard atomic 2PC transfers (commit and a
participant-side abort), distributed GROUP BY / ORDER BY ... LIMIT / OFFSET, parameterized Extended Query, and an
online shard split issued over SQL while concurrent pg8000 connections keep writing and verifying conservation.
"""

import sys
import threading

from pg8000.native import Connection, DatabaseError

FAILS = []
RIVAL = []
ACCOUNTS = [10 + 625 * i for i in range(16)]
START = 1000


def check(name, ok, detail=""):
    print(("[PASS] " if ok else "[FAIL] ") + name + ("" if ok else f": {detail}"), flush=True)
    if not ok:
        FAILS.append(name)


def sqlstate(fn):
    try:
        fn()
    except DatabaseError as error:
        return error.args[0].get("C") if error.args and isinstance(error.args[0], dict) else str(error)
    return None


def connect(port):
    return Connection("aliendb", host="127.0.0.1", port=port, database="dist", timeout=60)


def hits(c):
    return int(c.run("SHOW aliendb_last_hits")[0][0])


def total(c):
    return int(c.run("SELECT SUM(bal) FROM pacct")[0][0])


def setup(c):
    c.run("DROP TABLE IF EXISTS pacct")
    c.run("DROP TABLE IF EXISTS pevents")
    c.run("CREATE TABLE pacct (id INTEGER PRIMARY KEY, owner TEXT, region TEXT, bal INTEGER)")
    c.run("CREATE INDEX pacct_region ON pacct (region)")
    c.run("CREATE TABLE pevents (id INTEGER PRIMARY KEY, src INTEGER, note TEXT)")
    values = ",".join(f"({k},'o{k}','{['east', 'west', 'north', 'south'][i % 4]}',{START})" for i, k in enumerate(ACCOUNTS))
    c.run(f"INSERT INTO pacct (id, owner, region, bal) VALUES {values}")
    check("multi-row INSERT spanning 4 shards commits through 2PC", c.row_count == 16 and hits(c) == 4, c.row_count)


def pruning(c):
    rows = c.run("SELECT owner, bal FROM pacct WHERE id = :k", k=10)
    check("parameterized point SELECT routes to exactly 1 shard", rows == [["o10", START]] and hits(c) == 1, rows)
    c.run("UPDATE pacct SET owner = 'renamed' WHERE id = 9385")
    check("point UPDATE hits 1 shard", hits(c) == 1 and c.run("SELECT owner FROM pacct WHERE id = 9385") == [["renamed"]])
    c.run("SELECT COUNT(*) FROM pacct")
    check("unpruned aggregate scatters to all 4 shards", hits(c) == 4)
    c.run("SELECT id FROM pacct WHERE id >= 2500 AND id < 5000")
    check("key-range predicate prunes to 1 shard", hits(c) == 1)


def transfers(c):
    before = total(c)
    c.run("BEGIN")
    c.run("UPDATE pacct SET bal = bal - 100 WHERE id = 10")
    c.run("UPDATE pacct SET bal = bal + 100 WHERE id = 9385")
    c.run("COMMIT")
    a = c.run("SELECT bal FROM pacct WHERE id = 10")[0][0]
    b = c.run("SELECT bal FROM pacct WHERE id = 9385")[0][0]
    check("cross-shard 2PC transfer commits atomically", (a, b) == (START - 100, START + 100) and total(c) == before, (a, b))

    c.run("BEGIN")
    c.run("UPDATE pacct SET bal = bal - 500 WHERE id = 10")
    c.run("INSERT INTO pevents (id, src, note) VALUES (7777, 0, 'mine')")
    RIVAL[0].run("INSERT INTO pevents (id, src, note) VALUES (7777, 1, 'rival')")
    state = sqlstate(lambda: c.run("COMMIT"))
    a2 = c.run("SELECT bal FROM pacct WHERE id = 10")[0][0]
    note = c.run("SELECT note FROM pevents WHERE id = 7777")
    c.run("DELETE FROM pevents WHERE id = 7777")
    check("PREPARE-time participant veto aborts every shard (no partial debit)",
          state == "40001" and a2 == START - 100 and note == [["rival"]] and total(c) == before, (state, a2, note))


def analytics(c):
    rows = c.run("SELECT COUNT(*), SUM(bal), MIN(bal), MAX(bal), AVG(bal) FROM pacct")
    n, s, lo, hi, avg = rows[0]
    check("distributed COUNT/SUM/MIN/MAX/AVG", (n, s, lo, hi) == (16, 16 * START, START - 100, START + 100) and abs(avg - START) < 1e-9, rows)
    groups = c.run("SELECT region, COUNT(*) AS n, SUM(bal) FROM pacct GROUP BY region ORDER BY region")
    check("distributed GROUP BY merge", [g[0] for g in groups] == ["east", "north", "south", "west"] and all(g[1] == 4 for g in groups)
          and sum(g[2] for g in groups) == 16 * START, groups)
    top = c.run("SELECT id, bal FROM pacct ORDER BY bal DESC, id ASC LIMIT 3 OFFSET 1")
    check("distributed merge-sort ORDER BY ... LIMIT ... OFFSET", top == [[ACCOUNTS[0 + 1], START], [ACCOUNTS[2], START], [ACCOUNTS[3], START]], top)


def worker(port, wid, acked, errors, stop):
    try:
        c = connect(port)
        i = 0
        while not stop.is_set() and i < 60:
            key = 20 + wid + 8 * i
            c.run("INSERT INTO pevents (id, src, note) VALUES (:k, :w, :n)", k=key, w=wid, n=f"w{wid}")
            acked.append(key)
            a, b = ACCOUNTS[(wid + i) % 16], ACCOUNTS[(wid + i + 7) % 16]
            c.run("BEGIN")
            c.run(f"UPDATE pacct SET bal = bal - 1 WHERE id = {a}")
            c.run(f"UPDATE pacct SET bal = bal + 1 WHERE id = {b}")
            c.run("COMMIT")
            i += 1
        c.close()
    except Exception as error:  # noqa: BLE001 - every client error is a failure of the zero-error contract
        errors.append(f"writer {wid}: {error}")


def reader(port, expect, errors, stop, seen):
    try:
        c = connect(port)
        while not stop.is_set():
            s = total(c)
            n = c.run("SELECT COUNT(*) FROM pacct")[0][0]
            seen.append(s)
            if s != expect or n != 16:
                errors.append(f"reader saw sum={s} count={n}")
        c.close()
    except Exception as error:  # noqa: BLE001
        errors.append(f"reader: {error}")


def online_split(c, port):
    expect = total(c)
    epoch = int(c.run("SHOW aliendb_epoch")[0][0])
    acked, errors, seen, stop = [], [], [], threading.Event()
    writers = [threading.Thread(target=worker, args=(port, w, acked, errors, stop)) for w in range(3)]
    readers = [threading.Thread(target=reader, args=(port, expect, errors, stop, seen)) for _ in range(2)]
    for t in writers + readers:
        t.start()
    split = c.run("SELECT aliendb_split(6250)")[0][0]
    for t in writers:
        t.join(timeout=240)
    stop.set()
    for t in readers:
        t.join(timeout=60)
    ids = [r[0] for r in c.run("SELECT id FROM pevents ORDER BY id")]
    check("SQL-issued online split bumps the routing epoch", split == epoch + 1 and int(c.run("SHOW aliendb_shards")[0][0]) == 5,
          (split, epoch))
    check("zero client errors during the in-flight split", not errors, errors[:3])
    check("zero lost / duplicate rows across the split", ids == sorted(acked) and len(ids) == len(set(ids)), (len(ids), len(acked)))
    check("conservation held in every concurrent scatter read", seen and all(s == expect for s in seen) and total(c) == expect,
          (len(seen), total(c), expect))


def main():
    port = int(sys.argv[1])
    c = connect(port)
    RIVAL.append(connect(port))
    setup(c)
    pruning(c)
    transfers(c)
    analytics(c)
    online_split(c, port)
    RIVAL[0].close()
    c.close()
    if FAILS:
        print(f"[FAIL] dist_sql pg8000 probe: {len(FAILS)} failure(s)")
        sys.exit(1)
    print("[PASS] dist_sql pg8000 probe complete")


if __name__ == "__main__":
    main()
