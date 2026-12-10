#!/usr/bin/env python3
"""Wave 8D 4-Oracle Differential Verifier:
Reads DUCK_CASE| JSON lines emitted by bench/dw/fuzz_w8d_aql_4oracle.aln (which already verified
Oracle 1 ref_eval == Oracle 2 aql_exec_vec == Oracle 3 aql_exec_par across 300 randomized AQL queries),
reconstructs the identical tables `f` and `d` in DuckDB 1.4.5, executes EVERY sql_render(DialectDuckDb)
query with bound parameters, and asserts 100% semantic parity against Oracle 4 (DuckDB 1.4.5)!
"""
import json, math, sys
import duckdb


def build_duckdb():
    con = duckdb.connect(":memory:")
    con.execute("CREATE TABLE f (k0 BIGINT, k1 INTEGER, a INTEGER, b INTEGER, x DOUBLE, dc DOUBLE, tag VARCHAR)")
    f_rows = []
    for i in range(120):
        k0 = i % 12
        k1 = (i * 5) % 4
        a = None if (i % 17 == 0) else ((i * 13) % 40 - 10)
        b = None if (i % 19 == 0) else ((i * 7) % 30)
        x = None if (i % 23 == 0) else (10.0 + float((i * 11) % 50))
        dc = float(i % 5) * 0.05
        m = i % 4
        tag = "alpha_1" if m == 0 else ("beta_2" if m == 1 else ("alpha_3" if m == 2 else "gamma_4"))
        f_rows.append((k0, k1, a, b, x, dc, tag))
    con.executemany("INSERT INTO f VALUES (?, ?, ?, ?, ?, ?, ?)", f_rows)

    con.execute("CREATE TABLE d (dk0 BIGINT, dk1 INTEGER, grp INTEGER, wt DOUBLE)")
    d_rows = [(i % 10, (i // 10) % 4, i % 3, 1.0 + float(i % 5)) for i in range(24)]
    con.executemany("INSERT INTO d VALUES (?, ?, ?, ?)", d_rows)
    return con


def cell_close(a, b):
    if a is None and b is None:
        return True
    if a is None or b is None:
        return False
    if isinstance(a, (int, float)) and isinstance(b, (int, float)):
        return abs(float(a) - float(b)) <= 1e-5 * max(1.0, abs(float(a)), abs(float(b)))
    return str(a) == str(b)


def rows_match(got, want):
    if len(got) != len(want):
        return False
    for ra, rb in zip(got, want):
        if len(ra) != len(rb):
            return False
        if not all(cell_close(x, y) for x, y in zip(ra, rb)):
            return False
    return True


def main():
    con = build_duckdb()
    checked = 0
    failed = 0
    for line in sys.stdin:
        line = line.strip()
        if line.startswith("FUZZ_3ORACLE_SUMMARY"):
            print(line)
            continue
        if not line.startswith("DUCK_CASE|"):
            if line.startswith("FUZZ_"):
                print(line)
                failed += 1
            continue
        obj = json.loads(line[len("DUCK_CASE|"):])
        sql = obj["sql"]
        params = obj["params"]
        want = obj["rows"]
        try:
            got = [list(r) for r in con.execute(sql, params).fetchall()]
        except Exception as exc:
            print(f"DUCK_EXEC_ERR id={obj['id']} err={exc}\n  aql={obj['aql']}\n  sql={sql}\n  params={params}")
            failed += 1
            continue
        if rows_match(got, want):
            checked += 1
        else:
            print(f"DUCK_MISMATCH id={obj['id']}\n  aql={obj['aql']}\n  sql={sql}\n  params={params}\n  alien={want[:3]}\n  duck ={got[:3]}")
            failed += 1
    print(f"FUZZ_4ORACLE_DUCKDB_SUMMARY|checked={checked}|failed={failed}")
    sys.exit(0 if failed == 0 and checked >= 250 else 1)


if __name__ == "__main__":
    main()
