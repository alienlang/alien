#!/usr/bin/env python3
"""Real third-party PostgreSQL v3.0 client certification probe using pg8000.

Exercises both pg8000.native.Connection and DB-API pg8000.connect against a live
AlienDB acr_pg_srv instance (cleartext, SCRAM-SHA-256, and optional TLS 1.3).
"""

import argparse
import io
import ssl
import sys
import pg8000
import pg8000.native


def make_ssl_ctx(use_tls: bool):
    if not use_tls:
        return None
    ctx = ssl.SSLContext(ssl.PROTOCOL_TLS_CLIENT)
    ctx.check_hostname = False
    ctx.verify_mode = ssl.CERT_NONE
    ctx.minimum_version = ssl.TLSVersion.TLSv1_3
    return ctx


def check(name: str, cond: bool, detail: str = "") -> None:
    if cond:
        print(f"[PASS] pg8000: {name}")
    else:
        print(f"[FAIL] pg8000: {name}" + (f" ({detail})" if detail else ""))
        sys.exit(1)


def run_native_suite(host: str, port: int, user: str, password: str, database: str, ssl_ctx) -> None:
    conn = pg8000.native.Connection(
        user=user,
        host=host,
        port=port,
        database=database,
        password=password,
        ssl_context=ssl_ctx,
        timeout=10.0,
    )
    try:
        # 1. Basic SELECT & pg_catalog introspection
        ver = conn.run("SELECT version()")
        check("SELECT version()", len(ver) == 1 and "AlienDB" in str(ver[0][0]), str(ver))

        dbn = conn.run("SELECT current_database()")
        check("SELECT current_database()", dbn == [[database]], str(dbn))

        sch = conn.run("SELECT current_schema()")
        check("SELECT current_schema()", sch == [["public"]], str(sch))

        # 2. DDL + Multi-row INSERT + Parameterized queries ($1/$2 via pg8000.native :param)
        conn.run("CREATE TABLE items (id INTEGER PRIMARY KEY, cat TEXT NOT NULL, qty INTEGER NOT NULL, price REAL NOT NULL)")
        conn.run(
            "INSERT INTO items (id, cat, qty, price) VALUES "
            "(1, 'books', 10, 12.5), (2, 'books', 5, 25.0), (3, 'tools', 20, 7.5)"
        )
        rows = conn.run("SELECT id, cat, qty, price FROM items WHERE cat = :c AND qty >= :q ORDER BY id", c="books", q=5)
        check(
            "parameterized SELECT ($1/$2) + native type decoding",
            rows == [[1, "books", 10, 12.5], [2, "books", 5, 25.0]],
            str(rows),
        )

        # 3. UPSERT: ON CONFLICT DO NOTHING & ON CONFLICT DO UPDATE SET ... RETURNING
        conn.run("INSERT INTO items (id, cat, qty, price) VALUES (1, 'books', 99, 99.0) ON CONFLICT (id) DO NOTHING")
        r1 = conn.run("SELECT qty FROM items WHERE id = 1")
        check("UPSERT ON CONFLICT DO NOTHING", r1 == [[10]], str(r1))

        ret = conn.run(
            "INSERT INTO items (id, cat, qty, price) VALUES (1, 'books', 4, 15.0) "
            "ON CONFLICT (id) DO UPDATE SET qty = items.qty + EXCLUDED.qty, price = EXCLUDED.price "
            "RETURNING id, qty, price"
        )
        check("UPSERT ON CONFLICT DO UPDATE RETURNING", ret == [[1, 14, 15.0]], str(ret))

        # 4. CTE (WITH) + JOIN + GROUP BY + ORDER BY + LIMIT
        conn.run("CREATE TABLE cats (id INTEGER PRIMARY KEY, cat TEXT NOT NULL, tax INTEGER NOT NULL)")
        conn.run("INSERT INTO cats (id, cat, tax) VALUES (1, 'books', 5), (2, 'tools', 10)")
        cte_rows = conn.run(
            "WITH high_qty AS (SELECT id, cat, qty FROM items WHERE qty >= 5), "
            "cat_tax AS (SELECT cat, tax FROM cats) "
            "SELECT h.cat, SUM(h.qty) AS total_qty, MAX(c.tax) AS max_tax "
            "FROM high_qty h INNER JOIN cat_tax c ON h.cat = c.cat "
            "GROUP BY h.cat ORDER BY total_qty DESC LIMIT 2"
        )
        check(
            "WITH CTE + INNER JOIN + GROUP BY + ORDER BY + LIMIT",
            cte_rows == [["tools", 20, 10], ["books", 19, 5]],
            str(cte_rows),
        )

        # 5. EXPLAIN
        plan = conn.run("EXPLAIN SELECT id, cat FROM items WHERE id = 1")
        plan_txt = "\n".join(str(r[0]) for r in plan)
        check("EXPLAIN Index Scan", "Index Scan" in plan_txt and "items" in plan_txt, plan_txt)

        # 6. Explicit BEGIN / SAVEPOINT / ROLLBACK TO SAVEPOINT / RELEASE / COMMIT
        conn.run("BEGIN")
        conn.run("INSERT INTO items (id, cat, qty, price) VALUES (10, 'games', 3, 50.0)")
        conn.run("SAVEPOINT sp1")
        conn.run("INSERT INTO items (id, cat, qty, price) VALUES (11, 'games', 7, 60.0)")
        conn.run("ROLLBACK TO SAVEPOINT sp1")
        conn.run("RELEASE SAVEPOINT sp1")
        conn.run("COMMIT")
        sp_rows = conn.run("SELECT id FROM items WHERE cat = 'games' ORDER BY id")
        check("BEGIN / SAVEPOINT / ROLLBACK TO / RELEASE / COMMIT", sp_rows == [[10]], str(sp_rows))

        # 7. COPY IN / COPY OUT
        copy_in_buf = io.StringIO("20\tmusic\t8\t9.5\n21\tmusic\t2\t19.5\n")
        conn.run("COPY items (id, cat, qty, price) FROM STDIN", stream=copy_in_buf)
        music = conn.run("SELECT id, qty FROM items WHERE cat = 'music' ORDER BY id")
        check("COPY FROM STDIN", music == [[20, 8], [21, 2]], str(music))

        copy_out_buf = io.BytesIO()
        conn.run("COPY items (id, cat) TO STDOUT", stream=copy_out_buf)
        out_txt = copy_out_buf.getvalue().decode("utf-8")
        check("COPY TO STDOUT", "20\tmusic\n" in out_txt and "21\tmusic\n" in out_txt, out_txt)

        # 8. pg_catalog introspection
        tbls = [r[0] for r in conn.run("SELECT tablename FROM pg_catalog.pg_tables")]
        check("pg_catalog.pg_tables", "items" in tbls and "cats" in tbls, str(tbls))
        attrs = conn.run("SELECT attname, atttypid FROM pg_catalog.pg_attribute")
        check("pg_catalog.pg_attribute", any(r[0] == "price" and r[1] == 701 for r in attrs), str(attrs))

        # 9. Concurrent 2-connection SI write-write conflict (SQLSTATE 40001)
        conn2 = pg8000.native.Connection(
            user=user, host=host, port=port, database=database, password=password, ssl_context=ssl_ctx, timeout=10.0
        )
        try:
            conn.run("BEGIN")
            conn2.run("BEGIN")
            conn.run("UPDATE items SET qty = 100 WHERE id = 1")
            conn2.run("UPDATE items SET qty = 200 WHERE id = 1")
            conn.run("COMMIT")
            got_40001 = False
            try:
                conn2.run("COMMIT")
            except pg8000.native.DatabaseError as e:
                err_dict = e.args[0] if e.args and isinstance(e.args[0], dict) else {}
                got_40001 = err_dict.get("C") == "40001"
            check("concurrent 2-connection SI conflict SQLSTATE 40001", got_40001)
            after_si = conn2.run("SELECT qty FROM items WHERE id = 1")
            check("connection usable after 40001", after_si == [[100]], str(after_si))
        finally:
            conn2.close()
    finally:
        conn.close()


def run_dbapi_suite(host: str, port: int, user: str, password: str, database: str, ssl_ctx) -> None:
    conn = pg8000.connect(
        user=user,
        host=host,
        port=port,
        database=database,
        password=password,
        ssl_context=ssl_ctx,
        timeout=10.0,
    )
    try:
        cur = conn.cursor()
        cur.execute("SELECT id, cat, qty FROM items WHERE id = %s", (1,))
        row = cur.fetchone()
        check("DB-API cursor execute + fetchone", row == [1, "books", 100], str(row))
        cur.execute("SELECT COUNT(*) FROM items")
        cnt = cur.fetchone()
        check("DB-API aggregate COUNT(*)", cnt == [6], str(cnt))
        cur.close()
        conn.rollback()
    finally:
        conn.close()


def main() -> None:
    ap = argparse.ArgumentParser(description="pg8000 real PostgreSQL v3.0 interop probe")
    ap.add_argument("--host", default="127.0.0.1")
    ap.add_argument("--port", type=int, required=True)
    ap.add_argument("--user", default="aliendb")
    ap.add_argument("--password", default="secretpw")
    ap.add_argument("--database", default="testdb")
    ap.add_argument("--tls", action="store_true")
    args = ap.parse_args()

    ssl_ctx = make_ssl_ctx(args.tls)
    run_native_suite(args.host, args.port, args.user, args.password, args.database, ssl_ctx)
    run_dbapi_suite(args.host, args.port, args.user, args.password, args.database, ssl_ctx)
    print(f"[PASS] ALL pg8000 interop checks passed (tls={args.tls})")


if __name__ == "__main__":
    main()
