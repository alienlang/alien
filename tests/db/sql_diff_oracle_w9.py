#!/usr/bin/env python3
"""Wave 9 typed, ordered differential oracle. No Python sqlite3 dependency.

Run from any directory with the repo's warm build/alien. Use --sqlite when
SQLite 3.46.1 is not installed at /usr/bin/sqlite3. SQL errors are failures,
not missing rows. ILIKE and DISTINCT ON use explicit SQLite equivalents.
"""

import argparse
from collections import Counter
from dataclasses import dataclass
from itertools import product, zip_longest
import json
from pathlib import Path
import shutil
import struct
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[2]
VERSION = "3.46.1"

# One stdin stream seeds both engines. Alien stdout carries typed cells rather
# than formatting rows as SQL strings (which would lose types and float bits).
DRIVER = r'''
(import result :as res)
(import exp.db.types :as dbt)
(import exp.db.store :as st)
(import exp.db.sql_compat :as sc)
(import exp.db.sql_win :as sw)
(import exp.db.pg_w8_ext :as w8)

;; Read fixture SQL up to the empty line that separates it from queries.
(def- seed ((engine st/DbEngine)) -> st/DbEngine !io
  (let ((line (read-line)))
    (cond ((null line) (error "EOF while seeding"))
          ((equal line "") engine)
          (t (match (sc/db-sql-exec engine line nil)
               ((res/Ok r) (seed (at r 0)))
               ((res/Err e) (error (cat line ": " (dbt/db-err-msg e)))))))))

;; Encode raw bytes as lowercase hex, to keep field delimiters unambiguous.
(def- hex-loop ((s str) (i i64) (out !strbuf)) -> str
  (if (fx>= i (len s)) (strbuf-to-str out)
    (let* ((b (byte s i)) (digits "0123456789abcdef")
           ((hi !strbuf) (strbuf-push-byte! out (byte digits (fxshr b 4))))
           ((lo !strbuf) (strbuf-push-byte! hi (byte digits (fxand b 15)))))
      (hex-loop s (fx+ i 1) lo))))

;; Size the hex buffer once for each cell or diagnostic.
(def- hex ((s str)) -> str (hex-loop s 0 (strbuf-new (fx* 2 (len s)))))

;; Encode type and exact payload, including IEEE 754 bits and raw text bytes.
(def- cell ((v dbt/DbVal)) -> str
  (match v
    (dbt/DbNull "N")
    ((dbt/DbInt n) (cat "I" (str n)))
    ((dbt/DbBool b) (if b "I1" "I0"))
    ((dbt/DbReal r) (cat "R" (str (f64->bits r))))
    ((dbt/DbText s) (cat "T" (hex s)))
    ((dbt/DbBytes s) (cat "X" (hex s)))))

;; Write a positional row; even control characters in SQL text cells are safe.
(def- emit-row ((row (list dbt/DbVal))) -> bool !io
  (if (null row) (write-stdout "\n")
    (let ((_ (write-stdout (cat "\t" (cell (car row)))))) (emit-row (cdr row)))))

;; Emit rows in database order, without resorting them in the harness.
(def- emit-rows ((rows (list (list dbt/DbVal)))) -> bool !io
  (if (null rows) t
    (let* ((_tag (write-stdout "ROW")) (_row (emit-row (car rows)))) (emit-rows (cdr rows)))))

;; Dispatch PostgreSQL DISTINCT ON the same way as the wire handler.
(def- query ((snap st/DbSnap) (sql str)) -> (res/Result sc/SqlCompatResult str)
  (let ((distinct (w8/w8-exec-distinct-on snap sql)))
    (if (null distinct)
      (match (sw/sql-win-query snap sql)
        ((res/Ok r) (res/Ok r))
        ((res/Err e) (res/Err (dbt/db-err-msg e))))
      distinct)))

;; Emit one complete indexed record per input statement.
(def- run ((snap st/DbSnap) (i i64)) -> i64 !io
  (let ((sql (read-line)))
    (if (null sql) 0
      (let ((_ (match (query snap sql)
                 ((res/Err e) (write-stdout (cat "ERR|" (str i) "|" (hex e) "\n")))
                 ((res/Ok r)
                  (let* ((rs (sc/sqlcompatresult-rows r))
                         (_ (write-stdout (cat "OK|" (str i) "|" (str (len rs)) "|"
                                            (str (len (sc/sqlcompatresult-cols r))) "\n"))))
                    (emit-rows rs))))))
        (run snap (fx+ i 1))))))

;; Run the same input fixture and query stream as SQLite.
(def xa-cli-main () -> i64 !io
  (run (st/dbengine-snap (seed (st/db-empty-engine "0123456789abcdef" 4096))) 0))
'''


def sql_literal(value):
    if value is None:
        return "NULL"
    if isinstance(value, str):
        return "'" + value.replace("'", "''") + "'"
    return str(value)


def fixture():
    ddl = [
        "CREATE TABLE people (id INTEGER PRIMARY KEY, k INTEGER, n INTEGER, label TEXT)",
        "CREATE TABLE sales (id INTEGER PRIMARY KEY, k INTEGER, amount INTEGER)",
    ]
    labels = (None, "", "  Alice", "o'brien", "ABC", "abc", "ab_under", "naïve", "x%z")
    people = ((i, None if i % 6 == 0 else i % 9, None if i % 7 == 0 else i % 19 - 9,
               labels[(i * 5 + i // 9) % len(labels)]) for i in range(1, 49))
    sales = ((i, None if i % 5 == 0 else i % 11, None if i % 8 == 0 else i % 23 - 11)
             for i in range(1, 38))
    for table, rows in [("people", people), ("sales", sales)]:
        ddl.extend(f"INSERT INTO {table} VALUES ({','.join(map(sql_literal, row))})"
                   for row in rows)
    return ddl


@dataclass(frozen=True)
class Query:
    family: str
    alien: str
    sqlite: str


def queries():
    cases = []

    def add(family, alien, sqlite=None):
        cases.append(Query(family, alien, alien if sqlite is None else sqlite))

    patterns = ("a%", "%b%", "_b%", "% %", "%_%", "x%", "o'%", "%é", "ABC", "")
    windows = ("ROW_NUMBER()", "RANK()", "DENSE_RANK()", "LAG(n)", "LEAD(n)", "SUM(n)")
    for i, j in product(range(10), repeat=2):
        a, b, lim = i - 5, j - 5, 3 + j
        add("truth", f"SELECT id, (n < {a} OR k = {j}) AND NOT (n = {b}) AS p, "
            f"n IN ({a},{b},NULL) AS q, n NOT IN ({b},{a},NULL) AS r, k IS NULL AS s "
            "FROM people ORDER BY id")
        add("inner-join", f"SELECT p.id, s.id, p.n, s.amount FROM people p INNER JOIN sales s "
            f"ON p.k = s.k AND s.amount >= {a} WHERE p.n < {b + 5} ORDER BY p.id,s.id")
        add("left-join", f"SELECT p.id, s.id, COALESCE(s.amount, {b}) AS val FROM people p "
            f"LEFT JOIN sales s ON p.k = s.k AND s.amount > {a} WHERE p.id > {j} ORDER BY p.id,s.id")
        add("cte", f"WITH aa AS (SELECT id,k,n FROM people WHERE n >= {a}), "
            f"bb AS (SELECT id,k,n FROM aa WHERE k <= {j}) "
            "SELECT id,k,n FROM bb ORDER BY id DESC")
        add("in-subquery", f"SELECT id,n FROM people WHERE n {('NOT ' if i % 2 else '')}IN "
            f"(SELECT amount FROM sales WHERE k <= {i} AND id > {j}) ORDER BY id")
        add("exists-correlated", "SELECT p.id,p.k FROM people p WHERE EXISTS "
            f"(SELECT 1 FROM sales s WHERE s.k = p.k AND s.amount >= {a} AND s.id > {j}) ORDER BY p.id")
        add("scalar-subquery", "SELECT id,label FROM people WHERE n > "
            f"(SELECT MAX(amount) FROM sales WHERE k = {i} AND id > {j}) ORDER BY id")
        add("window", f"SELECT id,k,n,{windows[i % len(windows)]} OVER "
            f"(PARTITION BY k ORDER BY {'n' if i % len(windows) in (1, 2, 5) else 'id'}) AS w "
            f"FROM people WHERE id > {j} AND n >= {a - 5} ORDER BY id")
        add("group-having", "SELECT k,COUNT(*),COUNT(n),SUM(n),MIN(label) FROM people "
            f"WHERE id > {i} GROUP BY k HAVING COUNT(*) > {j // 2} AND SUM(n) >= {b} ORDER BY k")
        add("distinct", f"SELECT DISTINCT k,label FROM people WHERE id > {i} AND n >= {b} ORDER BY k,label")
        add("distinct-on", f"SELECT DISTINCT ON (k) id,k,n FROM people WHERE id > {i} AND n >= {b} "
            "ORDER BY k NULLS LAST,n DESC,id ASC",
            "SELECT id,k,n FROM (SELECT id,k,n,ROW_NUMBER() OVER (PARTITION BY k ORDER BY n DESC,id) AS rn "
            f"FROM people WHERE id > {i} AND n >= {b}) WHERE rn = 1 ORDER BY k NULLS LAST,n DESC,id ASC")
        add("case", f"SELECT id,CASE WHEN n < {a} THEN COALESCE(label, 'missing') WHEN n = {b} "
            f"THEN 'tie' ELSE 'other' END AS tag, COALESCE(NULLIF(n,{b}),{a}) AS num FROM people ORDER BY id")
        add("nulls-order", f"SELECT id,n,label FROM people WHERE id > {i} ORDER BY n DESC "
            f"NULLS {'FIRST' if i % 2 else 'LAST'},id LIMIT {lim} OFFSET {j // 3}")
        pat = sql_literal(patterns[i])
        add("like", f"SELECT id,LOWER(label),LENGTH(label) FROM people WHERE label LIKE {pat} "
            f"AND id > {j} ORDER BY id")
        suffix = f" {pat} AND id > {j} ORDER BY id"
        add("ilike", "SELECT id,label FROM people WHERE label ILIKE" + suffix,
            "SELECT id,label FROM people WHERE label LIKE" + suffix)
        # Include signed 61-bit values at the edge of AlienDB's DbInt domain,
        # division by zero, negative quotients and remainders, and exact reals.
        edge = (2**60 - 20 + i) * (1 if i % 2 else -1)
        div = f"NULLIF({b},0)" if b == 0 else str(b)
        add("arithmetic", f"SELECT id,{edge} + COALESCE(n,0) AS edge,n/{div} AS quot, "
            f"n%{div} AS rem,n/2.0 AS half FROM people WHERE id > {j} ORDER BY id")

    if len({q.alien for q in cases}) != len(cases):
        raise ValueError("duplicate AlienDB query")
    return cases


def sqlite_cell(value):
    if value is None:
        return "N"
    if isinstance(value, int):
        return f"I{value}"
    if isinstance(value, float):
        return f"R{int.from_bytes(struct.pack('>d', value), 'big')}"
    return "T" + value.encode("utf-8").hex()


def run_sqlite(sqlite, seed, cases):
    lines = [*seed, ".mode json"]
    for i, q in enumerate(cases):
        lines.extend((f".print @@{i}", q.sqlite + ";"))
    result = subprocess.run([sqlite, "-batch", "-bail", "-init", "/dev/null", ":memory:"],
                            input="\n".join(lines) + "\n", text=True,
                            capture_output=True, timeout=90, check=True)
    batches = result.stdout.split("\n@@")
    if not batches[0].startswith("@@0\n") or len(batches) != len(cases):
        raise ValueError("SQLite result stream lost query boundaries")
    batches[0] = batches[0][2:]
    for i, batch in enumerate(batches):
        idx, _, payload = batch.partition("\n")
        if idx != str(i):
            raise ValueError(f"SQLite result out of sequence: {idx}")
        rows = json.loads(payload, object_pairs_hook=lambda pairs: [v for _, v in pairs]) if payload.strip() else []
        yield [tuple(map(sqlite_cell, row)) for row in rows]


def run_alien(seed, cases):
    with tempfile.TemporaryDirectory(prefix="w9-sql-") as tmp:
        source = Path(tmp) / "oracle.aln"
        exe = Path(tmp) / "oracle"
        source.write_text(DRIVER, encoding="utf-8")
        subprocess.run([ROOT / "build/alien", "--file", source, "--lib-dir", ROOT / "lib",
                        "--strict-types", "-O2", "--out-elf", exe],
                       cwd=ROOT, timeout=180, check=True)
        result = subprocess.run([exe], input="\n".join([*seed, "", *(q.alien for q in cases)]) + "\n",
                                text=True, capture_output=True, timeout=120, check=True)
    output = iter(result.stdout.splitlines())
    for i in range(len(cases)):
        status, idx, payload = next(output, "EOF||").split("|", 2)
        if idx != str(i):
            raise ValueError(f"AlienDB result missing or out of sequence at {i}: {status}|{idx}")
        if status == "ERR":
            yield bytes.fromhex(payload).decode("utf-8"), []
        elif status == "OK":
            count, cols = map(int, payload.split("|"))
            rows = []
            for _ in range(count):
                tag, *cells = next(output, "EOF").split("\t")
                if tag != "ROW" or len(cells) != cols:
                    raise ValueError(f"AlienDB invalid row frame at query {i}: {tag}")
                rows.append(tuple(cells))
            yield None, rows
        else:
            raise ValueError(f"AlienDB invalid result status at {i}: {status}")
    if next(output, None) is not None:
        raise ValueError("AlienDB returned extra records")


# Dialect boundaries are checked separately: they are not exact matches, and
# errors other than the documented ones must still fail the run.
BOUNDARIES = (
    ("division by zero", "SELECT n/0 FROM people WHERE id = 1", "N", "division by zero"),
    ("integer domain", "SELECT 1152921504606846975+1 FROM people WHERE id = 1",
     "I1152921504606846976", "outside signed 61-bit AlienDB domain"),
)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--sqlite", default="/usr/bin/sqlite3")
    parser.add_argument("--verbose", action="store_true", help="print every failing SQL statement")
    args = parser.parse_args()
    if not shutil.which(args.sqlite):
        print(f"[SKIP] SQLite differential oracle: {args.sqlite} not found", file=sys.stderr)
        return 2
    if not shutil.which(ROOT / "build/alien"):
        print("[SKIP] SQLite differential oracle: build/alien not found", file=sys.stderr)
        return 2
    version = subprocess.check_output([args.sqlite, "--version"], text=True, timeout=10).split()[0]
    if version != VERSION:
        print(f"[SKIP] SQLite differential oracle: need {VERSION}, got {version}", file=sys.stderr)
        return 2
    seed, cases = [s + ";" for s in fixture()], queries()
    exact_count = len(cases)
    cases.extend(Query(name, sql, sql) for name, sql, _, _ in BOUNDARIES)
    passed, failed = Counter(), Counter()
    boundaries_passed = 0
    try:
        for i, (case, want, actual) in enumerate(zip_longest(
                cases, run_sqlite(args.sqlite, seed, cases), run_alien(seed, cases))):
            if case is None or want is None or actual is None:
                raise ValueError(f"incomplete or extra result at query {i}")
            err, got = actual
            if i >= exact_count:
                name, _, cell, diagnostic = BOUNDARIES[i - exact_count]
                ok = want == [(cell,)] and err is not None and diagnostic in err
                boundaries_passed += int(ok)
                print(f"  {'[DIALECT]' if ok else '[FAIL]'} {name}: SQLite={want}, AlienDB={err or got}")
                continue
            if err is None and want == got:
                passed[case.family] += 1
            else:
                failed[case.family] += 1
                if args.verbose or failed[case.family] == 1:
                    print(f"[FAIL] {case.family} #{i}: {case.alien}")
                    if case.sqlite != case.alien:
                        print(f"  SQLite SQL: {case.sqlite}")
                    first = next((k for k, pair in enumerate(zip(want, got)) if pair[0] != pair[1]),
                                 min(len(want), len(got)))
                    print(f"  first difference at row {first}, rows SQLite={len(want)} AlienDB={len(got)}")
                    print(f"  SQLite: {want[first:first+1]}\n  AlienDB: {err or got[first:first+1]}")
    except (subprocess.CalledProcessError, subprocess.TimeoutExpired, ValueError) as exc:
        print(f"[FAIL] {exc}\n{getattr(exc, 'stderr', None) or ''}", file=sys.stderr)
        return 1
    for family in sorted(passed.keys() | failed.keys()):
        print(f"  {family}: {passed[family]}/{passed[family] + failed[family]}")
    print(f"SQLite {VERSION}: {sum(passed.values())}/{exact_count} exact results, "
          f"{sum(failed.values())} unexpected mismatches; {boundaries_passed}/{len(BOUNDARIES)} dialect checks")
    return int(bool(failed) or boundaries_passed != len(BOUNDARIES))


if __name__ == "__main__":
    sys.exit(main())
