#!/usr/bin/env python3
"""Wave 7 unified-engine pg8000 probe for lib/exp/db/acr_pg_srv.aln (driven by tests/db/pg_w7_unified_test.aln).

Usage: pg_w7_unified_probe.py PORT PASSWORD. Exercises window functions, subqueries, FOREIGN KEY / CHECK,
pgvector (<->, <=>, <#>, hnsw / flat indexes, hybrid WHERE), BM25 FTS, JSONB operators, EXPLAIN [ANALYZE] and a
real two-connection SERIALIZABLE write skew (one COMMIT must fail with SQLSTATE 40001) over PostgreSQL v3 wire.
"""

import io
import sys
import threading

from pg8000.native import Connection, DatabaseError

FAILS = []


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


def connect(port, password):
    return Connection("aliendb", host="127.0.0.1", port=port, database="w7", password=password, timeout=30)


def setup(c):
    c.run("CREATE TABLE emp (id INTEGER PRIMARY KEY, name TEXT, dept TEXT, salary INTEGER)")
    c.run("INSERT INTO emp VALUES (1,'ann','eng',100),(2,'bob','eng',120),(3,'cy','eng',120),"
          "(4,'dee','ops',80),(5,'eve','ops',90),(6,'fay','ops',110)")
    c.run("CREATE TABLE docs (id INTEGER PRIMARY KEY, body TEXT, meta JSONB, emb VECTOR(3))")
    c.run("INSERT INTO docs VALUES "
          "(1, 'the quick brown fox', '{\"kind\": \"animal\", \"n\": 1, \"tags\": [\"fast\", \"red\"], \"o\": {\"k\": \"v\"}}', '[1,0,0]'),"
          "(2, 'lazy dog sleeps all day', '{\"kind\": \"animal\", \"n\": 2, \"tags\": [\"slow\"]}', '[0,1,0]'),"
          "(3, 'quick quick fox jumps high', '{\"kind\": \"animal\", \"n\": 3}', '[0.9,0.1,0]'),"
          "(4, 'database systems and query planners', '{\"kind\": \"tech\", \"n\": 4}', '[0,0,1]')")
    c.run("INSERT INTO docs VALUES (5, 'vector search engines', '{\"kind\": \"tech\", \"n\": 5}'::jsonb, '[0.1,0.1,0.9]'::vector)")


def windows_and_subqueries(c):
    rows = c.run("SELECT id, ROW_NUMBER() OVER (PARTITION BY dept ORDER BY salary DESC, id ASC) AS rn, "
                 "RANK() OVER (PARTITION BY dept ORDER BY salary DESC) AS rk, "
                 "DENSE_RANK() OVER (PARTITION BY dept ORDER BY salary DESC) AS dr FROM emp ORDER BY id")
    check("window ROW_NUMBER/RANK/DENSE_RANK", rows == [[1, 3, 3, 2], [2, 1, 1, 1], [3, 2, 1, 1], [4, 3, 3, 3], [5, 2, 2, 2], [6, 1, 1, 1]], rows)
    rows = c.run("SELECT id, LAG(salary, 1, -1) OVER (ORDER BY id) AS p, LEAD(salary) OVER (ORDER BY id) AS nx, "
                 "SUM(salary) OVER (PARTITION BY dept ORDER BY id) AS run FROM emp ORDER BY id")
    check("window LAG/LEAD/SUM OVER", rows[0] == [1, -1, 120, 100] and rows[2] == [3, 120, 80, 340] and rows[5] == [6, 90, None, 280], rows)
    rows = c.run("SELECT id FROM emp WHERE salary > (SELECT AVG(salary) FROM emp) ORDER BY id")
    check("scalar subquery", rows == [[2], [3], [6]], rows)
    rows = c.run("SELECT id FROM emp WHERE dept IN (SELECT dept FROM emp WHERE salary < 85) ORDER BY id")
    check("IN (SELECT ...)", rows == [[4], [5], [6]], rows)
    rows = c.run("SELECT e.id FROM emp e WHERE EXISTS (SELECT 1 FROM emp f WHERE f.dept = e.dept AND f.salary > e.salary) ORDER BY e.id")
    check("correlated EXISTS", rows == [[1], [4], [5]], rows)
    rows = c.run("SELECT dept, tot FROM (SELECT dept, SUM(salary) AS tot FROM emp GROUP BY dept) AS s WHERE tot > 300")
    check("derived table", rows == [["eng", 340]], rows)
    rows = c.run("SELECT id, ROW_NUMBER() OVER (ORDER BY salary DESC, id) AS rn FROM emp WHERE dept = :d ORDER BY id", d="ops")
    check("window with Extended Query parameter", rows == [[4, 3], [5, 2], [6, 1]], rows)


def constraints(c):
    c.run("CREATE TABLE dept (id INTEGER PRIMARY KEY, name TEXT)")
    c.run("CREATE TABLE staff (id INTEGER PRIMARY KEY, dept_id INTEGER REFERENCES dept(id) ON DELETE CASCADE, "
          "pay INTEGER CHECK (pay > 0), mgr INTEGER, CONSTRAINT fk_mgr FOREIGN KEY (mgr) REFERENCES dept (id))")
    c.run("INSERT INTO dept VALUES (1, 'a'), (2, 'b')")
    c.run("INSERT INTO staff VALUES (10, 1, 5, NULL), (11, 2, 7, 1), (12, 2, 9, NULL)")
    check("FOREIGN KEY violation is 23503", sqlstate(lambda: c.run("INSERT INTO staff VALUES (13, 99, 5, NULL)")) == "23503")
    check("CHECK violation is 23514", sqlstate(lambda: c.run("INSERT INTO staff VALUES (14, 1, -3, NULL)")) == "23514")
    check("UPDATE CHECK violation is 23514", sqlstate(lambda: c.run("UPDATE staff SET pay = 0 WHERE id = 10")) == "23514")
    check("RESTRICT parent delete is 23503", sqlstate(lambda: c.run("DELETE FROM dept WHERE id = 1")) == "23503")
    c.run("UPDATE staff SET mgr = NULL WHERE id = 11")
    c.run("DELETE FROM dept WHERE id = 1")
    rows = c.run("SELECT id FROM staff ORDER BY id")
    check("ON DELETE CASCADE removes child rows", rows == [[11], [12]], rows)


def vectors(c):
    c.run("CREATE INDEX docs_emb_hnsw ON docs USING hnsw (emb vector_l2_ops) WITH (m = 8, ef_construction = 32)")
    c.run("CREATE INDEX docs_emb_cos ON docs USING flat (emb vector_cosine_ops)")
    rows = c.run("SELECT id FROM docs ORDER BY emb <-> '[1,0,0]' LIMIT 3")
    check("pgvector <-> k-NN via hnsw", rows == [[1], [3], [5]], rows)
    rows = c.run("SELECT id, emb <=> '[1,0,0]' AS d FROM docs ORDER BY emb <=> '[1,0,0]' LIMIT 2")
    check("pgvector <=> cosine distance", [r[0] for r in rows] == [1, 3] and abs(float(rows[0][1])) < 1e-9, rows)
    rows = c.run("SELECT id FROM docs ORDER BY emb <#> '[0,0,1]' LIMIT 2")
    check("pgvector <#> inner product", rows == [[4], [5]], rows)
    rows = c.run("SELECT id FROM docs WHERE id >= 2 ORDER BY emb <-> '[1,0,0]' LIMIT 2")
    check("pgvector hybrid WHERE filter", rows == [[3], [5]], rows)
    rows = c.run("SELECT id FROM docs ORDER BY emb <-> :q LIMIT :k", q="[0,1,0]", k=1)
    check("pgvector k-NN with bound vector parameter", rows == [[2]], rows)
    rows = c.run("SELECT d.id, d.emb <-> '[0,0,1]' AS dist FROM docs d WHERE d.meta ->> 'kind' = 'tech' ORDER BY dist LIMIT 5")
    check("pgvector distance + JSONB filter rewrite", [r[0] for r in rows] == [4, 5], rows)


def fulltext(c):
    c.run("CREATE FTS INDEX docs_body_fts ON docs (body) USING english")
    rows = c.run("SELECT id FROM docs WHERE fts_match(body, 'quick') ORDER BY id")
    check("fts_match BM25 predicate", rows == [[1], [3]], rows)
    rows = c.run("SELECT id, fts_bm25(body, 'quick fox') AS s FROM docs WHERE fts_match(body, 'quick fox') ORDER BY s DESC")
    check("fts_bm25 ranking", sorted(r[0] for r in rows) == [1, 3] and float(rows[0][1]) >= float(rows[1][1]) > 0, rows)
    rows = c.run("SELECT id FROM docs WHERE fts_match(body, :q) ORDER BY id", q="planners")
    check("fts_match with bound parameter (stemmed)", rows == [[4]], rows)
    rows = c.run("SELECT id, fts_hybrid(body, 'fox', emb, '[1,0,0]') AS s FROM docs ORDER BY s DESC LIMIT 2")
    check("fts_hybrid BM25 + vector RRF", [r[0] for r in rows] == [1, 3], rows)


def jsonb(c):
    rows = c.run("SELECT id, meta -> 'n' AS n, meta ->> 'kind' AS k, meta -> 'o' ->> 'k' AS ok FROM docs WHERE id <= 2 ORDER BY id")
    check("JSONB -> and ->>", rows == [[1, "1", "animal", "v"], [2, "2", "animal", None]], rows)
    rows = c.run("SELECT id FROM docs WHERE meta @> '{\"kind\": \"tech\"}' ORDER BY id")
    check("JSONB @> containment", rows == [[4], [5]], rows)
    rows = c.run("SELECT id FROM docs WHERE meta ? 'tags' ORDER BY id")
    check("JSONB ? key existence", rows == [[1], [2]], rows)
    rows = c.run("SELECT id FROM docs WHERE (meta ->> 'n')::int >= 4 ORDER BY id")
    check("JSONB ->> with ::int cast", rows == [[4], [5]], rows)
    rows = c.run("SELECT jsonb_build_object('a', 1, 'b', 'x') AS j")
    check("jsonb_build_object", rows == [['{"a":1,"b":"x"}']], rows)
    rows = c.run("SELECT id, jsonb_extract_path_text(meta, 'o', 'k') AS v FROM docs WHERE id = 1")
    check("jsonb_extract_path_text", rows == [[1, "v"]], rows)
    rows = c.run("SELECT id FROM docs WHERE meta @> :needle ORDER BY id", needle='{"tags": ["slow"]}')
    check("JSONB @> with bound parameter", rows == [[2]], rows)
    c.run("UPDATE docs SET body = body || '!' WHERE meta @> '{\"kind\": \"tech\"}'")
    check("UPDATE ... WHERE JSONB @> (DML rewrite)", c.row_count == 2, c.row_count)
    rows = c.run("SELECT id FROM docs WHERE meta ->> 'kind' = 'tech' AND fts_match(body, 'vector') ORDER BY id")
    check("JSONB ->> combined with fts_match", rows == [[5]], rows)


def explain(c):
    plan = "\n".join(r[0] for r in c.run("EXPLAIN SELECT name FROM emp WHERE id = 2"))
    check("EXPLAIN cost-based PK lookup", "PK Point Lookup on emp" in plan and "cost=" in plan and "Index Scan" in plan, plan)
    plan = "\n".join(r[0] for r in c.run("EXPLAIN ANALYZE SELECT name FROM emp WHERE salary >= 110 ORDER BY id"))
    check("EXPLAIN ANALYZE actual rows", "actual rows=3" in plan and "elapsed=" in plan, plan)


def doctors(c):
    c.run("CREATE TABLE doctors (id INTEGER PRIMARY KEY, name TEXT, on_call BOOLEAN)")
    c.run("INSERT INTO doctors VALUES (1, 'alice', TRUE), (2, 'bob', TRUE)")


def on_call(c):
    return c.run("SELECT count(*) FROM doctors WHERE on_call = TRUE")[0][0]


def write_skew(port, password, serializable):
    c1, c2 = connect(port, password), connect(port, password)
    try:
        c1.run("UPDATE doctors SET on_call = TRUE WHERE id = 1")
        c1.run("UPDATE doctors SET on_call = TRUE WHERE id = 2")
        if serializable:
            c1.run("BEGIN ISOLATION LEVEL SERIALIZABLE")
            c2.run("BEGIN")
            c2.run("SET TRANSACTION ISOLATION LEVEL SERIALIZABLE")
        else:
            c1.run("BEGIN")
            c2.run("BEGIN")
        iso = c2.run("SHOW transaction_isolation")[0][0]
        n1, n2 = on_call(c1), on_call(c2)
        if n1 >= 2:
            c1.run("UPDATE doctors SET on_call = FALSE WHERE id = 1")
        if n2 >= 2:
            c2.run("UPDATE doctors SET on_call = FALSE WHERE id = 2")
        states = []
        for conn in (c1, c2):
            states.append(sqlstate(lambda: conn.run("COMMIT")))
        return iso, states, on_call(c1)
    finally:
        c1.close()
        c2.close()


def concurrent_skew(port, password):
    """Two threads run the on-call transaction in lockstep; SSI must abort one with 40001."""
    conns = [connect(port, password), connect(port, password)]
    barrier = threading.Barrier(2)
    out = [None, None]
    conns[0].run("UPDATE doctors SET on_call = TRUE WHERE id IN (1, 2)")

    def worker(i):
        c = conns[i]
        c.run("BEGIN ISOLATION LEVEL SERIALIZABLE")
        barrier.wait()
        n = on_call(c)
        barrier.wait()
        if n >= 2:
            c.run(f"UPDATE doctors SET on_call = FALSE WHERE id = {i + 1}")
        barrier.wait()
        out[i] = sqlstate(lambda: c.run("COMMIT"))

    threads = [threading.Thread(target=worker, args=(i,)) for i in range(2)]
    for t in threads:
        t.start()
    for t in threads:
        t.join(60)
    left = on_call(conns[0])
    for c in conns:
        c.close()
    return out, left


def ssi(port, password, c):
    doctors(c)
    iso, states, left = write_skew(port, password, False)
    check("REPEATABLE READ (SI) admits write skew", iso == "repeatable read" and states == [None, None] and left == 0, (iso, states, left))
    iso, states, left = write_skew(port, password, True)
    check("SERIALIZABLE write skew: first COMMIT wins, second gets 40001",
          iso == "serializable" and states == [None, "40001"] and left == 1, (iso, states, left))
    states, left = concurrent_skew(port, password)
    check("concurrent 2-thread SERIALIZABLE write skew aborts exactly one with 40001",
          sorted(states, key=str) == sorted([None, "40001"], key=str) and left == 1, (states, left))
    c.run("SET default_transaction_isolation = 'serializable'")
    c.run("BEGIN")
    level = c.run("SHOW transaction_isolation")[0][0]
    c.run("UPDATE emp SET salary = salary + 1 WHERE id = 1")
    c.run("COMMIT")
    check("default_transaction_isolation = serializable applies to BEGIN", level == "serializable", level)
    c.run("SET SESSION CHARACTERISTICS AS TRANSACTION ISOLATION LEVEL REPEATABLE READ")


def quoted_skew(port, password):
    """H1: write skew through double-quoted identifiers must still take SIREAD table locks."""
    c1, c2 = connect(port, password), connect(port, password)
    try:
        c1.run('UPDATE "doctors" SET on_call = TRUE WHERE id IN (1, 2)')
        c1.run("BEGIN ISOLATION LEVEL SERIALIZABLE")
        c2.run("BEGIN ISOLATION LEVEL SERIALIZABLE")
        q = 'SELECT count(*) FROM "doctors" WHERE on_call = TRUE'
        n1, n2 = c1.run(q)[0][0], c2.run(q)[0][0]
        if n1 >= 2:
            c1.run('UPDATE "doctors" SET on_call = FALSE WHERE id = 1')
        if n2 >= 2:
            c2.run('UPDATE "doctors" SET on_call = FALSE WHERE id = 2')
        states = [sqlstate(lambda: c1.run("COMMIT")), sqlstate(lambda: c2.run("COMMIT"))]
        return states, on_call(c1)
    finally:
        c1.close()
        c2.close()


def absent_key_skew(port, password, c):
    """M5: a 0-row primary-key UPDATE still reads the probed key, so crossed absent-key writes abort one side."""
    c.run("CREATE TABLE kv (id INTEGER PRIMARY KEY, v INTEGER)")
    c1, c2 = connect(port, password), connect(port, password)
    try:
        c1.run("BEGIN ISOLATION LEVEL SERIALIZABLE")
        c2.run("BEGIN ISOLATION LEVEL SERIALIZABLE")
        c1.run("UPDATE kv SET v = 1 WHERE id = 99")
        c2.run("UPDATE kv SET v = 2 WHERE id = 100")
        c2.run("INSERT INTO kv VALUES (99, 2)")
        c1.run("INSERT INTO kv VALUES (100, 1)")
        states = [sqlstate(lambda: c1.run("COMMIT")), sqlstate(lambda: c2.run("COMMIT"))]
        return states
    finally:
        c1.close()
        c2.close()


def review_fixes(port, password, c):
    states, left = quoted_skew(port, password)
    check('H1 SERIALIZABLE write skew over quoted "doctors" gets 40001', states == [None, "40001"] and left == 1, (states, left))
    c.run("BEGIN")
    c.run("SELECT count(*) FROM doctors")
    st = sqlstate(lambda: c.run("SET TRANSACTION ISOLATION LEVEL SERIALIZABLE"))
    c.run("ROLLBACK")
    check("H2 SET TRANSACTION ISOLATION LEVEL SERIALIZABLE after SELECT is 25001", st == "25001", st)
    c.run("BEGIN ISOLATION LEVEL SERIALIZABLE")
    c.run("SELECT count(*) FROM doctors")
    st = sqlstate(lambda: c.run("SET TRANSACTION ISOLATION LEVEL REPEATABLE READ"))
    c.run("ROLLBACK")
    check("L10 isolation downgrade after SELECT in SERIALIZABLE is 25001", st == "25001", st)
    c.run("BEGIN ISOLATION LEVEL SERIALIZABLE")
    c.run("SET TRANSACTION ISOLATION LEVEL REPEATABLE READ")
    level = c.run("SHOW transaction_isolation")[0][0]
    c.run("COMMIT")
    check("L10 query-free isolation downgrade restarts the block", level == "repeatable read", level)
    rows = c.run("SELECT id, -:v AS r, ROW_NUMBER() OVER (ORDER BY id) AS rn FROM emp WHERE id = 1", types={"v": 20}, v=-5)
    check("H3 -$1 with $1 = -5 is +5 (no -- comment injection)", [[r[0], int(r[1]), r[2]] for r in rows] == [[1, 5, 1]], rows)
    rows = c.run("SELECT id, 2-:v AS r, ROW_NUMBER() OVER (ORDER BY id) AS rn FROM emp WHERE id <= 2 ORDER BY id", v=-1.5)
    check("H3 2-$1 with $1 = -1.5 is 3.5", [[r[0], float(r[1]), r[2]] for r in rows] == [[1, 3.5, 1], [2, 3.5, 2]], rows)
    st = sqlstate(lambda: c.run("SELECT $999999999999999999999999, ROW_NUMBER() OVER (ORDER BY id) FROM emp"))
    alive = c.run("SELECT 1")
    check("M4 $999999999999999999999999 is a clean 42601, connection alive", st == "42601" and alive == [[1]], (st, alive))
    st = sqlstate(lambda: c.run("SELECT $0, ROW_NUMBER() OVER (ORDER BY id) FROM emp"))
    check("M4 $0 is rejected cleanly", st == "42601" and c.run("SELECT 2") == [[2]], st)
    st = sqlstate(lambda: c.run("SELECT $1, ROW_NUMBER() OVER (ORDER BY id) FROM emp"))
    check("M4 unbound $1 in Simple Query is rejected cleanly", st == "42601" and c.run("SELECT 3") == [[3]], st)
    states = absent_key_skew(port, password, c)
    check("M5 0-row PK UPDATE takes a SIREAD key lock (crossed absent-key skew gets 40001)",
          sorted(states, key=str) == sorted([None, "40001"], key=str), states)
    c.run("CREATE TABLE chk (id INTEGER PRIMARY KEY, x INTEGER CHECK (10 / x > 1))")
    c.run("INSERT INTO chk VALUES (1, 5)")
    st = sqlstate(lambda: c.run("INSERT INTO chk VALUES (2, 0)"))
    check("M6 CHECK (10 / x > 1) with x = 0 is rejected", st in ("22012", "23514") and c.run("SELECT count(*) FROM chk") == [[1]], st)
    c.run('CREATE TABLE "order" (id INTEGER PRIMARY KEY, code TEXT)')
    c.run('CREATE TABLE "group" (id INTEGER PRIMARY KEY, "user" INTEGER NOT NULL REFERENCES "order" (id) ON DELETE SET NULL, '
          'oc INTEGER REFERENCES "order" (id))')
    c.run('INSERT INTO "order" VALUES (1, \'a\'), (2, \'b\')')
    c.run('INSERT INTO "group" VALUES (10, 1, NULL)')
    st = sqlstate(lambda: c.run('DELETE FROM "order" WHERE id = 1'))
    check("M6/L8 quoted-table FK: SET NULL into NOT NULL column is rejected (23502)", st == "23502", st)
    st = sqlstate(lambda: c.run('UPDATE "order" SET id = 3 WHERE id = 1'))
    check("L8 parent key UPDATE with referencing children is 23503", st == "23503", st)
    c.run('UPDATE "group" SET oc = 2 WHERE id = 10')
    st = sqlstate(lambda: c.run('DELETE FROM "order" WHERE id = 2'))
    check("M6 quoted-table FK RESTRICT delete is 23503", st == "23503", st)
    st = sqlstate(lambda: c.run('COPY "group" FROM STDIN', stream=io.BytesIO(b"11\t99\t\\N\n")))
    check("L9 COPY FROM STDIN enforces FOREIGN KEY (23503)", st == "23503" and c.run('SELECT count(*) FROM "group"') == [[1]], st)
    c.run("CREATE TABLE jk (id INTEGER PRIMARY KEY, meta JSONB)")
    c.run("INSERT INTO jk VALUES (1, '{\"a,b\": 1}'), (2, '{\"a\": 1, \"b\": 2}')")
    rows = c.run("SELECT id FROM jk WHERE meta ?| ARRAY['a,b', 'zz'] ORDER BY id")
    check("L10 ?| ARRAY element with a quoted comma", rows == [[1]], rows)
    plan = "\n".join(r[0] for r in c.run("/* c */ EXPLAIN SELECT name FROM emp WHERE id = 2"))
    check("M7 leading /* */ comment before EXPLAIN", "PK Point Lookup on emp" in plan, plan)
    c.run("-- note\nCREATE TABLE vt (id INTEGER PRIMARY KEY, v VECTOR(3))")
    c.run("INSERT INTO vt VALUES (1, '[1,0,0]'), (2, '[0,1,0]')")
    rows = c.run("SELECT id FROM vt ORDER BY v <-> '[0,1,0]' LIMIT 1")
    check("M7 leading -- comment before CREATE TABLE with VECTOR", rows == [[2]], rows)


def main():
    port, password = int(sys.argv[1]), sys.argv[2]
    c = connect(port, password)
    try:
        setup(c)
        windows_and_subqueries(c)
        constraints(c)
        vectors(c)
        fulltext(c)
        jsonb(c)
        explain(c)
        ssi(port, password, c)
        review_fixes(port, password, c)
    finally:
        c.close()
    if FAILS:
        print(f"[FAIL] pg8000 Wave 7 unified probe: {len(FAILS)} failures", flush=True)
        return 1
    print("[PASS] pg8000 Wave 7 unified probe complete", flush=True)
    return 0


if __name__ == "__main__":
    sys.exit(main())
