#!/usr/bin/env python3
"""Live pg8000 Wave 8 probe against AlienDB's PostgreSQL v3.0 wire server.

Verifies:
  1. Transactional LISTEN / UNLISTEN / NOTIFY & pg_notify() over real PG 'A' frames across 2+ clients
     (including COMMIT delivery, ROLLBACK silence, SAVEPOINT rollback silence, 40001 SSI abort silence, UNLISTEN).
  2. Server-level persistent incremental Vector (HNSW) & FTS (BM25) index cache on a 5,000-row table:
     zero per-connection rebuild, incremental INSERT/UPDATE/DELETE delta visibility, single-digit-ms live queries.
  3. SQL completeness: RETURNING on INSERT/UPDATE/DELETE, ALTER TABLE ADD/DROP COLUMN,
     CREATE [OR REPLACE] VIEW / DROP VIEW, CASE WHEN, COALESCE, NULLIF, BETWEEN, LIKE/ILIKE, DISTINCT ON.
"""

import io
import math
import statistics
import sys
import threading
import time

import pg8000.native


def connect(port: int, password: str) -> pg8000.native.Connection:
    return pg8000.native.Connection(
        user="postgres", host="127.0.0.1", port=port, database="aliendb", password=password
    )


def poll_notifications(conn: pg8000.native.Connection):
    """Trigger a lightweight round-trip so pg8000 reads any queued 'A' frames into conn.notifications."""
    conn.run("SELECT 1")
    out = list(conn.notifications)
    conn.notifications.clear()
    return out


def test_pubsub(port: int, pw: str):
    c1 = connect(port, pw)
    c2 = connect(port, pw)
    c3 = connect(port, pw)
    try:
        # 1. Basic LISTEN + autocommit NOTIFY (with & without payload) + pg_notify()
        c1.run("LISTEN orders")
        c1.run("LISTEN alerts")
        c2.run("LISTEN orders")

        c3.run("NOTIFY orders, 'order_101'")
        c3.run("NOTIFY alerts")
        res = c3.run("SELECT pg_notify('orders', 'order_102')")
        assert res == [[""]], f"pg_notify result mismatch: {res}"

        n1 = poll_notifications(c1)
        n2 = poll_notifications(c2)
        assert [(ch, pl) for (_, ch, pl) in n1] == [
            ("orders", "order_101"),
            ("alerts", ""),
            ("orders", "order_102"),
        ], f"c1 notifications mismatch: {n1}"
        assert all(pid > 0 for (pid, _, _) in n1), f"expected positive sender pid: {n1}"
        assert [(ch, pl) for (_, ch, pl) in n2] == [
            ("orders", "order_101"),
            ("orders", "order_102"),
        ], f"c2 notifications mismatch: {n2}"
        print("[PASS] LISTEN / NOTIFY / pg_notify across 3 concurrent TCP clients")

        # 2. Strict transactional staging: NOT delivered before COMMIT, delivered on COMMIT
        c3.run("BEGIN")
        c3.run("NOTIFY orders, 'staged_1'")
        c3.run("SELECT pg_notify('orders', 'staged_2')")
        assert poll_notifications(c1) == [], "staged notifications leaked before COMMIT!"
        c3.run("COMMIT")
        n1 = poll_notifications(c1)
        assert [(ch, pl) for (_, ch, pl) in n1] == [
            ("orders", "staged_1"),
            ("orders", "staged_2"),
        ], f"post-COMMIT notifications mismatch: {n1}"
        print("[PASS] transactional NOTIFY staged inside BEGIN and delivered on COMMIT")

        # 3. ROLLBACK silence: staged notifications MUST be silently discarded
        c3.run("BEGIN")
        c3.run("NOTIFY orders, 'must_never_arrive'")
        c3.run("SELECT pg_notify('alerts', 'also_discarded')")
        c3.run("ROLLBACK")
        assert poll_notifications(c1) == [], "ROLLBACK leaked staged notifications!"
        print("[PASS] ROLLBACK silently discards staged notifications")

        # 4. SAVEPOINT + ROLLBACK TO SAVEPOINT discards only post-savepoint NOTIFYs
        c3.run("BEGIN")
        c3.run("NOTIFY orders, 'before_sp'")
        c3.run("SAVEPOINT sp1")
        c3.run("NOTIFY orders, 'rolled_back_sp'")
        c3.run("ROLLBACK TO SAVEPOINT sp1")
        c3.run("NOTIFY orders, 'after_sp'")
        c3.run("COMMIT")
        n1 = poll_notifications(c1)
        assert [(ch, pl) for (_, ch, pl) in n1] == [
            ("orders", "before_sp"),
            ("orders", "after_sp"),
        ], f"SAVEPOINT notifications mismatch: {n1}"
        print("[PASS] SAVEPOINT / ROLLBACK TO SAVEPOINT discards only rolled-back notifications")

        # 5. SERIALIZABLE 40001 write-skew conflict abort silently discards staged NOTIFY
        c3.run("CREATE TABLE w8_oncall (id INTEGER PRIMARY KEY, on_call INTEGER)")
        c3.run("INSERT INTO w8_oncall VALUES (1, 1), (2, 1)")
        c2.run("BEGIN ISOLATION LEVEL SERIALIZABLE")
        c3.run("BEGIN ISOLATION LEVEL SERIALIZABLE")
        assert c2.run("SELECT SUM(on_call) FROM w8_oncall") == [[2]]
        assert c3.run("SELECT SUM(on_call) FROM w8_oncall") == [[2]]
        c2.run("UPDATE w8_oncall SET on_call = 0 WHERE id = 1")
        c2.run("NOTIFY orders, 'winner_commit'")
        c3.run("UPDATE w8_oncall SET on_call = 0 WHERE id = 2")
        c3.run("NOTIFY orders, 'loser_40001_must_not_deliver'")
        c2.run("COMMIT")
        got_40001 = False
        try:
            c3.run("COMMIT")
        except pg8000.native.DatabaseError as exc:
            err = exc.args[0] if exc.args else {}
            if isinstance(err, dict) and err.get("C") == "40001":
                got_40001 = True
        assert got_40001, "expected 40001 serialization failure on write skew"
        n1 = poll_notifications(c1)
        assert [(ch, pl) for (_, ch, pl) in n1] == [
            ("orders", "winner_commit")
        ], f"40001 conflict leaked aborted NOTIFY: {n1}"
        print("[PASS] SERIALIZABLE 40001 conflict abort silently discards staged NOTIFY")

        # 6. UNLISTEN channel and UNLISTEN *
        c1.run("UNLISTEN orders")
        c3.run("NOTIFY orders, 'ignored_by_c1'")
        c3.run("NOTIFY alerts, 'still_received_by_c1'")
        n1 = poll_notifications(c1)
        assert [(ch, pl) for (_, ch, pl) in n1] == [
            ("alerts", "still_received_by_c1")
        ], f"UNLISTEN channel mismatch: {n1}"
        c1.run("UNLISTEN *")
        c3.run("NOTIFY alerts, 'ignored_after_star'")
        assert poll_notifications(c1) == [], "UNLISTEN * failed to stop notifications"
        print("[PASS] UNLISTEN channel and UNLISTEN * stop delivery cleanly")
    finally:
        c1.close()
        c2.close()
        c3.close()


def test_5k_incremental_indexes(port: int, pw: str):
    c1 = connect(port, pw)
    c2 = connect(port, pw)
    c3 = connect(port, pw)
    try:
        c1.run("CREATE TABLE docs5k (id INTEGER PRIMARY KEY, title TEXT, body TEXT, emb VECTOR(8))")
        # Fast bulk seed of 5,000 rows via COPY FROM STDIN
        topics = [
            "quantum mechanics photon wave",
            "distributed consensus raft protocol",
            "neural transformer attention matrix",
            "postgres wire protocol scram",
            "functional compiler register allocation",
        ]
        lines = []
        for i in range(1, 5001):
            ang = (i % 360) * math.pi / 180.0
            v = [
                round(math.cos(ang), 4),
                round(math.sin(ang), 4),
                round(((i % 17) - 8) / 10.0, 4),
                round(((i % 13) - 6) / 10.0, 4),
                round(((i % 11) - 5) / 10.0, 4),
                round(((i % 7) - 3) / 10.0, 4),
                round(((i % 5) - 2) / 10.0, 4),
                round((i / 5000.0), 4),
            ]
            vstr = "[" + ",".join(str(x) for x in v) + "]"
            extra = " rarephoenix" if i in (42, 2500, 4999) else ""
            body = f"doc{i} {topics[i % len(topics)]}{extra}"
            lines.append(f"{i}\ttitle_{i}\t{body}\t{vstr}\n")
        stream = io.StringIO("".join(lines))
        t_load = time.perf_counter()
        c1.run("COPY docs5k FROM STDIN", stream=stream)
        load_ms = (time.perf_counter() - t_load) * 1000.0
        assert c1.run("SELECT COUNT(*) FROM docs5k") == [[5000]]

        c1.run("CREATE INDEX idx_docs5k_vec ON docs5k USING hnsw (emb vector_l2_ops) WITH (m = 12, ef_construction = 48)")
        c1.run("CREATE FTS INDEX idx_docs5k_fts ON docs5k (body)")

        q_vec = "SELECT id, emb <-> '[1.0,0.0,0.0,0.0,0.0,0.0,0.0,0.5]' AS d FROM docs5k ORDER BY emb <-> '[1.0,0.0,0.0,0.0,0.0,0.0,0.0,0.5]' LIMIT 5"
        q_fts = "SELECT id, fts_bm25(body, 'rarephoenix') AS score FROM docs5k WHERE fts_match(body, 'rarephoenix') ORDER BY id"

        # Cold first query on c1 (builds & caches once in server W8Hub)
        t0 = time.perf_counter()
        r_vec1 = c1.run(q_vec)
        cold_vec_ms = (time.perf_counter() - t0) * 1000.0
        assert len(r_vec1) == 5

        t0 = time.perf_counter()
        r_fts1 = c1.run(q_fts)
        cold_fts_ms = (time.perf_counter() - t0) * 1000.0
        assert [r[0] for r in r_fts1] == [42, 2500, 4999], f"unexpected FTS hits: {r_fts1}"

        # Warm queries across DIFFERENT connections (c2 & c3) must hit server-level cache (zero rebuild!)
        vec_times = []
        fts_times = []
        for idx_q in range(10):
            conn = c2 if idx_q % 2 == 0 else c3
            t0 = time.perf_counter()
            rv = conn.run(q_vec)
            vec_times.append((time.perf_counter() - t0) * 1000.0)
            assert len(rv) == 5

            t0 = time.perf_counter()
            rf = conn.run(q_fts)
            fts_times.append((time.perf_counter() - t0) * 1000.0)
            assert [r[0] for r in rf] == [42, 2500, 4999]

        vec_p50 = statistics.median(vec_times)
        fts_p50 = statistics.median(fts_times)
        print(
            f"[BENCH] 5,000-row live pg8000 TCP (load={load_ms:.1f}ms): "
            f"HNSW cold={cold_vec_ms:.1f}ms -> cached-multi-conn p50={vec_p50:.2f}ms; "
            f"FTS cold={cold_fts_ms:.1f}ms -> cached-multi-conn p50={fts_p50:.2f}ms"
        )
        assert vec_p50 < 25.0, f"expected fast cached HNSW query, got p50={vec_p50:.2f}ms"
        assert fts_p50 < 25.0, f"expected fast cached FTS query, got p50={fts_p50:.2f}ms"

        # Incremental INSERT on c1 -> immediately visible on c2 without rebuilding 5,000 rows!
        c1.run(
            "INSERT INTO docs5k VALUES (5001, 'new_hit', 'supernova rarephoenix beacon', '[1.0,0.0,0.0,0.0,0.0,0.0,0.0,0.5]')"
        )
        t0 = time.perf_counter()
        rv_inc = c2.run(q_vec)
        inc_vec_ms = (time.perf_counter() - t0) * 1000.0
        assert rv_inc[0][0] == 5001 and rv_inc[0][1] < 1e-4, f"incremental HNSW insert missed row 5001: {rv_inc}"

        t0 = time.perf_counter()
        rf_inc = c2.run(q_fts)
        inc_fts_ms = (time.perf_counter() - t0) * 1000.0
        assert [r[0] for r in rf_inc] == [42, 2500, 4999, 5001], f"incremental FTS insert missed row 5001: {rf_inc}"

        # Incremental DELETE on c1 -> tombstoned in HNSW & FTS, immediately invisible on c3!
        c1.run("DELETE FROM docs5k WHERE id = 5001")
        rv_del = c3.run(q_vec)
        assert all(r[0] != 5001 for r in rv_del), f"deleted row 5001 leaked in HNSW: {rv_del}"
        rf_del = c3.run(q_fts)
        assert [r[0] for r in rf_del] == [42, 2500, 4999], f"deleted row 5001 leaked in FTS: {rf_del}"

        # Incremental UPDATE on c1 -> old text tombstoned, new text indexed!
        c1.run("UPDATE docs5k SET body = 'updated ordinary text' WHERE id = 42")
        rf_upd = c2.run(q_fts)
        assert [r[0] for r in rf_upd] == [2500, 4999], f"updated row 42 still matched old FTS term: {rf_upd}"
        print(
            f"[PASS] 5,000-row incremental HNSW ({inc_vec_ms:.2f}ms) & FTS ({inc_fts_ms:.2f}ms) "
            f"INSERT/UPDATE/DELETE delta cache across connections"
        )
    finally:
        c1.close()
        c2.close()
        c3.close()


def test_sql_completeness(port: int, pw: str):
    c = connect(port, pw)
    try:
        c.run("CREATE TABLE emp (id INTEGER PRIMARY KEY, name TEXT, dept TEXT, salary INTEGER)")

        # 1. INSERT / UPDATE / DELETE RETURNING * and RETURNING col1, col2
        r_ins = c.run(
            "INSERT INTO emp VALUES (1, 'Alice', 'Eng', 120), (2, 'Bob', 'Eng', 90), "
            "(3, 'Carol', 'Sales', 110), (4, 'Dave', 'Sales', NULL) RETURNING id, name"
        )
        assert r_ins == [[1, "Alice"], [2, "Bob"], [3, "Carol"], [4, "Dave"]], f"INSERT RETURNING: {r_ins}"

        r_upd = c.run("UPDATE emp SET salary = salary + 10 WHERE dept = 'Eng' RETURNING *")
        assert sorted(r_upd, key=lambda r: r[0]) == [
            [1, "Alice", "Eng", 130],
            [2, "Bob", "Eng", 100],
        ], f"UPDATE RETURNING *: {r_upd}"

        r_del = c.run("DELETE FROM emp WHERE id = 4 RETURNING id, name")
        assert r_del == [[4, "Dave"]], f"DELETE RETURNING: {r_del}"
        print("[PASS] INSERT / UPDATE / DELETE RETURNING * and column lists")

        # 2. ALTER TABLE ADD COLUMN [DEFAULT] and DROP COLUMN
        c.run("ALTER TABLE emp ADD COLUMN bonus INTEGER DEFAULT 25")
        c.run("ALTER TABLE emp ADD COLUMN note TEXT DEFAULT 'active'")
        rows_alt = c.run("SELECT id, bonus, note FROM emp ORDER BY id")
        assert rows_alt == [
            [1, 25, "active"],
            [2, 25, "active"],
            [3, 25, "active"],
        ], f"ALTER TABLE ADD COLUMN DEFAULT: {rows_alt}"
        c.run("INSERT INTO emp VALUES (5, 'Eve', 'Ops', 80, 50, 'new')")
        c.run("ALTER TABLE emp DROP COLUMN note")
        rows_drop = c.run("SELECT * FROM emp WHERE id = 5")
        assert rows_drop == [[5, "Eve", "Ops", 80, 50]], f"ALTER TABLE DROP COLUMN: {rows_drop}"
        print("[PASS] ALTER TABLE ADD COLUMN [DEFAULT] and DROP COLUMN")

        # 3. CREATE [OR REPLACE] VIEW and DROP VIEW [IF EXISTS]
        c.run("CREATE VIEW eng_view AS SELECT id, name, salary FROM emp WHERE dept = 'Eng'")
        assert c.run("SELECT id, name FROM eng_view ORDER BY id") == [[1, "Alice"], [2, "Bob"]]
        c.run("CREATE OR REPLACE VIEW eng_view AS SELECT id, name, salary + bonus AS total FROM emp WHERE salary >= 100")
        assert c.run("SELECT id, total FROM eng_view ORDER BY id") == [
            [1, 155],
            [2, 125],
            [3, 135],
        ]
        c.run("DROP VIEW eng_view")
        c.run("DROP VIEW IF EXISTS eng_view")
        print("[PASS] CREATE [OR REPLACE] VIEW and DROP VIEW [IF EXISTS]")

        # 4. CASE WHEN, COALESCE, NULLIF, BETWEEN, LIKE/ILIKE, DISTINCT ON
        c.run("INSERT INTO emp VALUES (6, 'Frank', 'Eng', NULL, 0)")
        r_expr = c.run(
            "SELECT id, "
            "CASE WHEN salary >= 120 THEN 'high' WHEN salary >= 90 THEN 'mid' ELSE 'other' END, "
            "COALESCE(salary, -1), NULLIF(dept, 'Ops') "
            "FROM emp WHERE id BETWEEN 1 AND 6 ORDER BY id"
        )
        assert r_expr == [
            [1, "high", 130, "Eng"],
            [2, "mid", 100, "Eng"],
            [3, "mid", 110, "Sales"],
            [5, "other", 80, None],
            [6, "other", -1, "Eng"],
        ], f"CASE/COALESCE/NULLIF/BETWEEN mismatch: {r_expr}"

        r_ilike = c.run("SELECT id FROM emp WHERE name ILIKE 'a%' OR name ILIKE '%OB' ORDER BY id")
        assert r_ilike == [[1], [2]], f"ILIKE mismatch: {r_ilike}"

        r_don_nf = c.run("SELECT DISTINCT ON (dept) dept, name, salary FROM emp ORDER BY dept ASC, salary DESC")
        assert r_don_nf == [
            ["Eng", "Frank", None],
            ["Ops", "Eve", 80],
            ["Sales", "Carol", 110],
        ], f"DISTINCT ON (NULLS FIRST) mismatch: {r_don_nf}"

        r_don = c.run("SELECT DISTINCT ON (dept) dept, name, salary FROM emp ORDER BY dept ASC, salary DESC NULLS LAST")
        assert r_don == [
            ["Eng", "Alice", 130],
            ["Ops", "Eve", 80],
            ["Sales", "Carol", 110],
        ], f"DISTINCT ON (NULLS LAST) mismatch: {r_don}"
        print("[PASS] CASE WHEN, COALESCE, NULLIF, BETWEEN, ILIKE, DISTINCT ON")
    finally:
        c.close()


def test_review_regressions(port: int, pw: str):
    c1 = connect(port, pw)
    c2 = connect(port, pw)
    try:
        # H3: ROLLBACK must preserve active LISTEN subscriptions
        c1.run("LISTEN h3_ch")
        c1.run("BEGIN")
        c1.run("ROLLBACK")
        c2.run("NOTIFY h3_ch, 'still-here'")
        n_h3 = poll_notifications(c1)
        assert [(ch, pl) for (_, ch, pl) in n_h3] == [("h3_ch", "still-here")], f"H3 ROLLBACK dropped LISTEN: {n_h3}"
        c1.run("UNLISTEN *")
        print("[PASS] H3: ROLLBACK preserves active LISTEN subscriptions")

        # M8: Exact subscription set (LISTEN a; UNLISTEN b keeps a; UNLISTEN ch clears queued ch)
        c1.run("LISTEN m8_a")
        c1.run("UNLISTEN m8_b")
        c2.run("NOTIFY m8_a, 'alive'")
        n_m8 = poll_notifications(c1)
        assert [(ch, pl) for (_, ch, pl) in n_m8] == [("m8_a", "alive")], f"M8 UNLISTEN unrelated dropped a: {n_m8}"
        c2.run("NOTIFY m8_a, 'queued_then_dropped'")
        c1.run("UNLISTEN m8_a")
        assert poll_notifications(c1) == [], "M8 UNLISTEN did not clear queued notifications"
        print("[PASS] M8: Exact LISTEN channel set and UNLISTEN queue filtering")

        # M10: Parameterized SELECT pg_notify($1, $2) via Extended Query
        c1.run("LISTEN m10_ch")
        res_m10 = c2.run("SELECT pg_notify(:ch, :pl)", ch="m10_ch", pl="param_payload")
        assert res_m10 == [[""]], f"M10 pg_notify param result: {res_m10}"
        n_m10 = poll_notifications(c1)
        assert [(ch, pl) for (_, ch, pl) in n_m10] == [("m10_ch", "param_payload")], f"M10 pg_notify param: {n_m10}"
        c1.run("UNLISTEN *")
        print("[PASS] M10: Parameterized SELECT pg_notify($1, $2) via Extended Query")

        # C2: Bad vector dimension returns clean error and NEVER kills W8Hub
        c1.run("CREATE TABLE c2_vecs (id INTEGER PRIMARY KEY, emb VECTOR(3))")
        c1.run("INSERT INTO c2_vecs VALUES (1, '[1.0,0.0,0.0]'), (2, '[0.0,1.0,0.0]'), (3, '[0.0,0.0,1.0]')")
        c1.run("CREATE INDEX idx_c2_vecs ON c2_vecs USING hnsw (emb vector_l2_ops)")
        # Warm cache first
        assert c1.run("SELECT id FROM c2_vecs ORDER BY emb <-> '[1.0,0.0,0.0]' LIMIT 1") == [[1]]
        got_dim_err = False
        try:
            c1.run("SELECT id FROM c2_vecs ORDER BY emb <-> '[1.0,1.0]' LIMIT 1")
        except pg8000.native.DatabaseError:
            got_dim_err = True
        assert got_dim_err, "C2: expected dimension mismatch error"
        t0 = time.perf_counter()
        assert c1.run("SELECT id FROM c2_vecs ORDER BY emb <-> '[0.0,1.0,0.0]' LIMIT 1") == [[2]]
        c1.run("INSERT INTO c2_vecs VALUES (4, '[0.0,0.0,1.0]')")
        c1.run("LISTEN c2_alive")
        c2.run("NOTIFY c2_alive, 'ok'")
        n_c2 = poll_notifications(c1)
        elapsed_ms = (time.perf_counter() - t0) * 1000.0
        assert [(ch, pl) for (_, ch, pl) in n_c2] == [("c2_alive", "ok")]
        assert elapsed_ms < 100.0, f"C2: post-error recovery took {elapsed_ms:.1f}ms"
        c1.run("UNLISTEN *")
        print(f"[PASS] C2: Bad vector dimension returns clean error; W8Hub stays healthy ({elapsed_ms:.1f}ms)")

        # H4: FTS tiny-snapshot narrowing preserves semantics for projection, subqueries, and = false
        c1.run("CREATE TABLE h4_ft (id INTEGER PRIMARY KEY, body TEXT)")
        c1.run("INSERT INTO h4_ft VALUES (1, 'sweet apple pie'), (2, 'green banana'), (3, 'red apple crisp')")
        c1.run("CREATE FTS INDEX idx_h4_ft ON h4_ft (body)")
        r_proj = c1.run("SELECT id, fts_match(body, 'apple') FROM h4_ft ORDER BY id")
        assert len(r_proj) == 3 and [r[0] for r in r_proj] == [1, 2, 3], f"H4 projection: {r_proj}"
        assert bool(r_proj[0][1]) is True and bool(r_proj[1][1]) is False and bool(r_proj[2][1]) is True, f"H4 proj vals: {r_proj}"
        r_sub = c1.run("SELECT id, (SELECT count(*) FROM h4_ft) FROM h4_ft WHERE fts_match(body, 'apple') ORDER BY id")
        assert r_sub == [[1, 3], [3, 3]], f"H4 subquery count: {r_sub}"
        r_neg = c1.run("SELECT id FROM h4_ft WHERE fts_match(body, 'apple') = false ORDER BY id")
        assert r_neg == [[2]], f"H4 = false: {r_neg}"
        print("[PASS] H4: FTS projection, subquery count, and = false return exact results")

        # H5: W7 catalog (unrelated FTS index) must NOT disable PK fast paths on >10k-row table
        c1.run("CREATE TABLE h5_big (id INTEGER PRIMARY KEY, val INTEGER)")
        big_lines = "".join(f"{i}\t{i * 2}\n" for i in range(1, 10101))
        c1.run("COPY h5_big FROM STDIN", stream=io.StringIO(big_lines))
        assert c1.run("SELECT val FROM h5_big WHERE id = 10050") == [[20100]]
        c1.run("UPDATE h5_big SET val = 99999 WHERE id = 10050")
        assert c1.run("SELECT val FROM h5_big WHERE id = 10050") == [[99999]]
        c1.run("INSERT INTO h5_big VALUES (10101, 42)")
        assert c1.run("SELECT val FROM h5_big WHERE id = 10101") == [[42]]
        print("[PASS] H5: 10,100-row table keeps O(1) PK SELECT/UPDATE/INSERT with unrelated FTS catalog")

        # H6: ALTER TABLE shadow consistency (FK + FTS + persisted DEFAULT + DROP FK column rejection)
        c1.run("CREATE TABLE h6_parent (id INTEGER PRIMARY KEY, name TEXT)")
        c1.run("INSERT INTO h6_parent VALUES (1, 'p1')")
        c1.run("CREATE TABLE h6_child (id INTEGER PRIMARY KEY, pid INTEGER REFERENCES h6_parent(id), body TEXT)")
        c1.run("INSERT INTO h6_child VALUES (1, 1, 'hello rocket')")
        c1.run("CREATE FTS INDEX idx_h6_fts ON h6_child (body)")
        c1.run("ALTER TABLE h6_child ADD COLUMN tag TEXT DEFAULT 'def_tag'")
        # Subsequent INSERT omitting tag must get declared DEFAULT 'def_tag'
        c1.run("INSERT INTO h6_child (id, pid, body) VALUES (2, 1, 'another rocket launch')")
        assert c1.run("SELECT id, tag FROM h6_child ORDER BY id") == [[1, "def_tag"], [2, "def_tag"]]
        # FK enforcement must still reject missing parent after ALTER TABLE
        fk_rejected = False
        try:
            c1.run("INSERT INTO h6_child (id, pid, body) VALUES (3, 999, 'bad fk')")
        except pg8000.native.DatabaseError:
            fk_rejected = True
        assert fk_rejected, "H6: FK enforcement bypassed after ALTER TABLE"
        # DROP COLUMN on FK-referenced column must be rejected
        drop_fk_rejected = False
        try:
            c1.run("ALTER TABLE h6_child DROP COLUMN pid")
        except pg8000.native.DatabaseError:
            drop_fk_rejected = True
        assert drop_fk_rejected, "H6: ALTER TABLE DROP COLUMN allowed dropping FK column"
        # DROP COLUMN on FTS-referenced column must be rejected
        drop_fts_rejected = False
        try:
            c1.run("ALTER TABLE h6_child DROP COLUMN body")
        except pg8000.native.DatabaseError:
            drop_fts_rejected = True
        assert drop_fts_rejected, "LOW3: ALTER TABLE DROP COLUMN allowed dropping FTS-indexed column"
        # DROP COLUMN on vector-indexed column must be rejected
        drop_vec_rejected = False
        try:
            c1.run("ALTER TABLE c2_vecs DROP COLUMN emb")
        except pg8000.native.DatabaseError:
            drop_vec_rejected = True
        assert drop_vec_rejected, "LOW3: ALTER TABLE DROP COLUMN allowed dropping vector-indexed column"
        # FTS query must see rows written after ALTER TABLE
        assert c1.run("SELECT id FROM h6_child WHERE fts_match(body, 'rocket') ORDER BY id") == [[1], [2]]
        # Deleting referenced parent after child ALTER TABLE must fail cleanly with 23503 (NOT no such table: __aliendb_alt_*)
        del_parent_code = None
        try:
            c1.run("DELETE FROM h6_parent WHERE id = 1")
        except pg8000.native.DatabaseError as exc:
            err = exc.args[0] if exc.args else {}
            del_parent_code = err.get("C") if isinstance(err, dict) else None
        assert del_parent_code == "23503", f"R2-H1c: expected SQLSTATE 23503 on parent DELETE after child ALTER, got {del_parent_code}"
        print("[PASS] H6 + R2-H1c + LOW3: ALTER TABLE FK/CHECK/FTS/vector protection and parent DELETE 23503")

        # R2-H1a: ALTER TABLE on non-empty CHECK table preserves CHECK enforcement (valid succeeds, invalid -> 23514)
        c1.run("CREATE TABLE r2_k1 (id INTEGER PRIMARY KEY, v INTEGER CHECK (v > 0))")
        c1.run("INSERT INTO r2_k1 VALUES (1, 10)")
        c1.run("ALTER TABLE r2_k1 ADD COLUMN n TEXT")
        c1.run("INSERT INTO r2_k1 VALUES (2, 20, 'ok')")
        assert c1.run("SELECT id, v, n FROM r2_k1 ORDER BY id") == [[1, 10, None], [2, 20, "ok"]]
        chk_code = None
        try:
            c1.run("INSERT INTO r2_k1 VALUES (3, -5, 'bad')")
        except pg8000.native.DatabaseError as exc:
            err = exc.args[0] if exc.args else {}
            chk_code = err.get("C") if isinstance(err, dict) else None
        assert chk_code == "23514", f"R2-H1a: expected SQLSTATE 23514 on CHECK failure after ALTER, got {chk_code}"

        # R2-H1b: ALTER TABLE on empty CHECK table preserves CHECK enforcement
        c1.run("CREATE TABLE r2_k2 (id INTEGER PRIMARY KEY, v INTEGER CHECK (v > 0))")
        c1.run("ALTER TABLE r2_k2 ADD COLUMN tag TEXT DEFAULT 'init'")
        c1.run("INSERT INTO r2_k2 VALUES (1, 7, 'good')")
        assert c1.run("SELECT id, v, tag FROM r2_k2") == [[1, 7, "good"]]
        chk2_code = None
        try:
            c1.run("INSERT INTO r2_k2 VALUES (2, 0, 'bad')")
        except pg8000.native.DatabaseError as exc:
            err = exc.args[0] if exc.args else {}
            chk2_code = err.get("C") if isinstance(err, dict) else None
        assert chk2_code == "23514", f"R2-H1b: expected SQLSTATE 23514 on empty CHECK table after ALTER, got {chk2_code}"
        print("[PASS] R2-H1a/b: ALTER TABLE on non-empty and empty CHECK tables enforces 23514 cleanly")

        # R2-M1: Extended Query RowDescription OIDs reflect ALTER TABLE ADD COLUMN INTEGER DEFAULT 3
        c1.run("CREATE TABLE r2_t4 (id INTEGER PRIMARY KEY, a INTEGER)")
        c1.run("INSERT INTO r2_t4 VALUES (1, 5)")
        c1.run("ALTER TABLE r2_t4 ADD COLUMN b INTEGER DEFAULT 3")
        ext_rows = c1.run("SELECT a, b FROM r2_t4 WHERE id = :i", i=1)
        assert len(ext_rows) == 1, f"R2-M1: unexpected rows {ext_rows}"
        row = ext_rows[0]
        assert isinstance(row[0], int) and row[0] == 5, f"R2-M1: col a type/val mismatch: {row!r}"
        assert isinstance(row[1], int) and row[1] == 3, f"R2-M1: col b expected int 3, got {row[1]!r} ({type(row[1])})"
        print("[PASS] R2-M1: Extended Query RowDescription returns int OID for ALTER TABLE ADD COLUMN INTEGER")

        # M11: UPDATE ... RETURNING returns matched unchanged rows
        c1.run("CREATE TABLE m11_t (id INTEGER PRIMARY KEY, v INTEGER)")
        c1.run("INSERT INTO m11_t VALUES (1, 10), (2, 20)")
        r_m11 = c1.run("UPDATE m11_t SET v = v WHERE id = 1 RETURNING id, v")
        assert r_m11 == [[1, 10]], f"M11 UPDATE RETURNING unchanged row: {r_m11}"
        print("[PASS] M11: UPDATE ... RETURNING includes unchanged matched rows")

        # M12: View cycle rejection, topological ordering, and CTE shadowing
        cyc_self = False
        try:
            c1.run("CREATE VIEW m12_self AS SELECT * FROM m12_self")
        except pg8000.native.DatabaseError:
            cyc_self = True
        assert cyc_self, "M12: self-referential view was not rejected"
        c1.run("CREATE VIEW m12_v1 AS SELECT 1 AS x")
        c1.run("CREATE VIEW m12_v2 AS SELECT x + 1 AS x FROM m12_v1")
        cyc_mut = False
        try:
            c1.run("CREATE OR REPLACE VIEW m12_v1 AS SELECT * FROM m12_v2")
        except pg8000.native.DatabaseError:
            cyc_mut = True
        assert cyc_mut, "M12: mutual view cycle was not rejected"
        # Topological sort: v1 created BEFORE v2, then replaced to depend on v2
        c1.run("CREATE VIEW m12_t1 AS SELECT 1 AS x")
        c1.run("CREATE VIEW m12_t2 AS SELECT 20 AS x")
        c1.run("CREATE OR REPLACE VIEW m12_t1 AS SELECT x + 2 AS y FROM m12_t2")
        assert c1.run("SELECT y FROM m12_t1") == [[22]], "M12: topological view ordering failed"
        # CTE shadowing: query's own WITH m12_t1 shadows catalog view m12_t1
        assert c1.run("WITH m12_t1 AS (SELECT 777 AS y) SELECT y FROM m12_t1") == [[777]], "M12: CTE shadowing failed"
        print("[PASS] M12: View cycle rejection, topological sort, and CTE shadowing")

        # C1: 4-writer / 4-reader concurrent stress test verifying ZERO stale FTS rows
        c1.run("CREATE TABLE c1_fts (id INTEGER PRIMARY KEY, body TEXT)")
        c1.run("CREATE FTS INDEX idx_c1_fts ON c1_fts (body)")
        for i in range(1, 21):
            c1.run("INSERT INTO c1_fts VALUES (:id, :b)", id=i, b="fresh apple" if i % 2 == 0 else "plain pear")
        errors = []
        stop_ev = threading.Event()

        def writer(wid: int):
            wc = connect(port, pw)
            try:
                for step in range(25):
                    pk = wid * 100 + step + 1
                    try:
                        wc.run("INSERT INTO c1_fts VALUES (:id, :b)", id=pk, b="fresh apple" if step % 2 == 0 else "plain pear")
                        if step % 3 == 0:
                            wc.run("UPDATE c1_fts SET body = 'plain pear' WHERE id = :id", id=pk)
                    except pg8000.native.DatabaseError:
                        pass
            except Exception as exc:
                errors.append(f"writer {wid}: {exc}")
            finally:
                wc.close()

        def reader(rid: int):
            rc = connect(port, pw)
            try:
                while not stop_ev.is_set():
                    rc.run("BEGIN")
                    fts_rows = rc.run("SELECT id FROM c1_fts WHERE fts_match(body, 'apple') ORDER BY id")
                    exact_rows = rc.run("SELECT id FROM c1_fts WHERE body = 'fresh apple' ORDER BY id")
                    rc.run("COMMIT")
                    if fts_rows != exact_rows:
                        errors.append(f"reader {rid} STALE FTS: fts={fts_rows} exact={exact_rows}")
                        return
            except Exception as exc:
                errors.append(f"reader {rid}: {exc}")
            finally:
                rc.close()

        writers = [threading.Thread(target=writer, args=(w,)) for w in range(1, 5)]
        readers = [threading.Thread(target=reader, args=(r,)) for r in range(1, 5)]
        for t in readers + writers:
            t.start()
        for t in writers:
            t.join()
        stop_ev.set()
        for t in readers:
            t.join()
        assert not errors, f"C1 concurrent FTS stress errors: {errors[:5]}"
        print("[PASS] C1: 4-writer / 4-reader concurrent FTS stress test: ZERO stale rows")
    finally:
        c1.close()
        c2.close()


def main() -> int:
    port = int(sys.argv[1])
    pw = sys.argv[2]
    test_pubsub(port, pw)
    test_5k_incremental_indexes(port, pw)
    test_sql_completeness(port, pw)
    test_review_regressions(port, pw)
    print("[PASS] pg8000 Wave 8 live probe complete")
    return 0


if __name__ == "__main__":
    sys.exit(main())
