#!/usr/bin/env python3
"""Python stdlib sqlite3 comparator for the SQL workload."""
import os
import sqlite3
import sys


def emit_result(payload: bytes, verify_path):
    if verify_path is not None:
        with open(verify_path, "wb") as f:
            f.write(payload)
        return
    n = len(payload)
    if n == 0:
        raise RuntimeError("empty output")
    sample = bytes(payload[(i * (n - 1)) // 63] for i in range(64)).hex()
    sys.stdout.write(f"{n}:{sample}\n")


def main():
    if len(sys.argv) < 3 or sys.argv[1] != "sql":
        sys.stderr.write("usage: bench_sql.py sql DIR [VERIFY_PATH]\n")
        sys.exit(1)
    with open(os.path.join(sys.argv[2], "sql.sql"), "r", encoding="utf-8") as f:
        script = f.read()

    conn = sqlite3.connect(":memory:")
    cur = conn.cursor()
    parts = []
    for raw in script.split(";\n"):
        stmt = raw.strip()
        if not stmt:
            continue
        cur.execute(stmt)
        if cur.description:
            cols = [d[0] for d in cur.description]
            parts.append("# " + "\t".join(cols) + "\n")
            for row in cur.fetchall():
                cells = []
                for v in row:
                    if v is None:
                        cells.append("NULL")
                    elif isinstance(v, float):
                        # Match SQLite %!.15g formatting
                        s = f"{v:.15g}"
                        if "." not in s and "e" not in s and "E" not in s:
                            s += ".0"
                        cells.append(s)
                    else:
                        cells.append(str(v))
                parts.append("\t".join(cells) + "\n")
    conn.close()
    emit_result("".join(parts).encode("utf-8"), sys.argv[3] if len(sys.argv) > 3 else None)


if __name__ == "__main__":
    main()
