#!/usr/bin/env python3
"""Real SQLite3 differential oracle for AlienDB SQL execution.

Seeds the exact same multi-table schema (users, orders, items) into Python's
built-in sqlite3 engine, invokes tests/db/sql_diff_oracle_test.aln --run dump_oracle,
and compares all 600 SQL query results row-for-row against SQLite3.
"""

import os
import sqlite3
import subprocess
import sys

USERS_ROWS = [
    (1, "Alice", "eng", 30, 1),
    (2, "O'Brien", "eng", -5, 1),
    (3, "  lead", "sales", 0, 2),
    (4, "trail  ", "sales", 42, None),
    (5, "two words", "ops", -100, 0),
    (6, "", "ops", None, 0),
    (7, None, None, None, None),
    (8, "Bob", "O'Brien", 30, 2),
    (9, "Carol", "  space  ", 25, -1),
    (10, "d''art", "eng", 25, 1),
    (11, "Eve", "empty_grp", 19, 3),
    (12, "Frank", "", -1, -1),
    (13, "Grace", None, 0, 2),
    (14, "Heidi", "sales", 30, 1),
]

ORDERS_ROWS = [
    (101, 1, "paid", 100, 2),
    (102, 1, "paid", 250, 1),
    (103, 1, "void", -50, 0),
    (104, 2, "open", 0, 5),
    (105, 2, "paid", None, 3),
    (106, 3, "O'Hare", 75, -2),
    (107, 3, "  pad", -100, 1),
    (108, 4, "", 300, None),
    (109, 4, None, None, None),
    (110, 5, "paid", 100, 2),
    (111, 6, "open", -1, 1),
    (112, 7, "void", 0, 0),
    (113, 8, "paid", 500, 10),
    (114, 8, "open", 500, 10),
    (115, 9, "O'Hare", -25, 4),
    (116, 10, "paid", 75, 1),
    (117, None, "open", 40, 2),
    (118, None, None, None, 0),
    (119, 999, "paid", 999, 1),
    (120, 12, "  pad", 0, -5),
]

ITEMS_ROWS = [
    (201, 101, "alpha", 50, "hot"),
    (202, 101, "beta", 50, "hot"),
    (203, 102, "alpha", 250, "a 'b' c"),
    (204, 103, "gamma", -50, "  x  "),
    (205, 104, "beta", 0, ""),
    (206, 105, None, None, None),
    (207, 106, "O'Brien", 75, "hot"),
    (208, 107, "  lead", -100, "cold"),
    (209, 108, "alpha", 150, "cold"),
    (210, 108, "alpha", 150, "cold"),
    (211, 109, "", 0, None),
    (212, 110, "delta", 100, "a 'b' c"),
    (213, 111, "gamma", -1, "hot"),
    (214, 113, "omega", 250, "hot"),
    (215, 113, "omega", 250, "  x  "),
    (216, 114, "beta", 500, ""),
    (217, 115, "alpha", -25, "cold"),
    (218, 116, "delta", 75, None),
    (219, 117, "gamma", 40, "hot"),
    (220, 119, "omega", 999, "orphan"),
    (221, None, "alpha", 10, "hot"),
    (222, None, None, None, None),
    (223, 888, "ghost", -7, "cold"),
    (224, 120, "beta", 0, "  x  "),
]


METRICS_ROWS = [
    (1, "m_a", 10),
    (2, "m_b", -5),
    (3, "m_c", 0),
    (4, "m_d", None),
    (5, "m_e", 100),
    (6, "m_f", 42),
    (7, "m_g", -100),
    (8, None, 25),
]


def seed_sqlite() -> sqlite3.Connection:
    conn = sqlite3.connect(":memory:")
    cur = conn.cursor()
    cur.execute(
        "CREATE TABLE users (id INTEGER PRIMARY KEY, name TEXT, dept TEXT, age INTEGER, tier INTEGER)"
    )
    cur.execute(
        "CREATE TABLE orders (id INTEGER PRIMARY KEY, user_id INTEGER, status TEXT, amount INTEGER, qty INTEGER)"
    )
    cur.execute(
        "CREATE TABLE items (id INTEGER PRIMARY KEY, order_id INTEGER, sku TEXT, price INTEGER, tag TEXT)"
    )
    cur.execute(
        "CREATE TABLE metrics (id INTEGER PRIMARY KEY, label TEXT, val INTEGER)"
    )
    cur.executemany("INSERT INTO users VALUES (?, ?, ?, ?, ?)", USERS_ROWS)
    cur.executemany("INSERT INTO orders VALUES (?, ?, ?, ?, ?)", ORDERS_ROWS)
    cur.executemany("INSERT INTO items VALUES (?, ?, ?, ?, ?)", ITEMS_ROWS)
    cur.executemany("INSERT INTO metrics VALUES (?, ?, ?)", METRICS_ROWS)
    cur.execute("ALTER TABLE metrics ADD COLUMN bonus INTEGER DEFAULT 10")
    cur.execute("ALTER TABLE metrics ADD COLUMN note TEXT DEFAULT 'std'")
    cur.execute("ALTER TABLE metrics DROP COLUMN label")
    cur.execute(
        "CREATE VIEW paid_orders AS SELECT id, user_id, amount, qty FROM orders WHERE status = 'paid'"
    )
    cur.execute(
        "CREATE VIEW user_summary AS SELECT id, name, dept, COALESCE(age, 0) AS eff_age, tier FROM users"
    )
    cur.execute(
        "CREATE VIEW high_paid AS SELECT id, user_id, amount FROM paid_orders WHERE amount >= 100"
    )
    conn.commit()
    return conn


def canon_val(v) -> str:
    if v is None:
        return "NULL"
    if isinstance(v, bool):
        return "B:1" if v else "B:0"
    if isinstance(v, int):
        return f"I:{v}"
    if isinstance(v, float):
        return f"R:{v}"
    if isinstance(v, bytes):
        return f"X:{v.decode('latin1')}"
    return f"T:{v}"


def canon_row(row) -> str:
    return "\t".join(canon_val(c) for c in row)


def run_aliendb_dump(repo_root: str) -> str:
    alien = os.path.join(repo_root, "build", "alien")
    test_file = os.path.join(repo_root, "tests", "db", "sql_diff_oracle_test.aln")
    comp = subprocess.run(
        [
            alien,
            "-O2",
            "--lib-dir",
            os.path.join(repo_root, "lib"),
            "--file",
            test_file,
            "--run",
            "dump_oracle",
        ],
        cwd=repo_root,
        capture_output=True,
        text=True,
        timeout=300,
    )
    if comp.returncode != 0:
        sys.stderr.write(
            f"AlienDB oracle compile/run failed (rc={comp.returncode}):\n"
            f"STDOUT:\n{comp.stdout}\nSTDERR:\n{comp.stderr}\n"
        )
        sys.exit(1)
    return comp.stdout


def parse_dump(stdout: str):
    queries = {}
    cur_idx = None
    for line in stdout.splitlines():
        if line.startswith("Q|"):
            _, idx_s, sql = line.split("|", 2)
            cur_idx = int(idx_s)
            queries[cur_idx] = {"sql": sql, "status": None, "rows": [], "err": None}
        elif line.startswith("OK|"):
            _, idx_s, _cnt = line.split("|", 2)
            queries[int(idx_s)]["status"] = "OK"
        elif line.startswith("ERR|"):
            _, idx_s, msg = line.split("|", 2)
            queries[int(idx_s)]["status"] = "ERR"
            queries[int(idx_s)]["err"] = msg
        elif line.startswith("ROW|"):
            _, idx_s, row_s = line.split("|", 2)
            queries[int(idx_s)]["rows"].append(row_s)
    return queries


def main() -> int:
    repo_root = os.path.dirname(
        os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    )
    print(f"Running AlienDB vs SQLite3 ({sqlite3.sqlite_version}) differential oracle...")
    stdout = run_aliendb_dump(repo_root)
    queries = parse_dump(stdout)
    if len(queries) < 1000:
        print(f"[FAIL] expected >= 1000 queries from dump_oracle, got {len(queries)}")
        return 1

    conn = seed_sqlite()
    cur = conn.cursor()
    mismatches = 0
    matched = 0

    for idx in sorted(queries.keys()):
        entry = queries[idx]
        sql = entry["sql"]
        try:
            cur.execute(sql)
            sq_rows = [canon_row(r) for r in cur.fetchall()]
            sq_err = None
        except Exception as exc:
            sq_rows = None
            sq_err = str(exc)

        if sq_err is not None:
            print(f"[FAIL] q#{idx} SQLite3 error: {sq_err}\n  SQL: {sql}")
            mismatches += 1
            continue

        if entry["status"] != "OK":
            print(
                f"[FAIL] q#{idx} AlienDB ERR ({entry['err']}) vs SQLite3 OK ({len(sq_rows)} rows)\n"
                f"  SQL: {sql}"
            )
            mismatches += 1
            continue

        al_rows = entry["rows"]
        if al_rows != sq_rows:
            print(f"[FAIL] q#{idx} ROW MISMATCH!\n  SQL: {sql}")
            print(f"  AlienDB ({len(al_rows)} rows): {al_rows[:5]}")
            print(f"  SQLite3 ({len(sq_rows)} rows): {sq_rows[:5]}")
            mismatches += 1
        else:
            matched += 1

    conn.close()
    print(
        f"SQLite3 Differential Oracle Summary: {matched}/{len(queries)} exact row-for-row matches, "
        f"{mismatches} mismatches."
    )
    if mismatches > 0:
        return 1
    print("[PASS] ALL SQLITE3 DIFFERENTIAL ORACLE QUERIES MATCHED BIT-EXACTLY!")
    return 0


if __name__ == "__main__":
    sys.exit(main())
