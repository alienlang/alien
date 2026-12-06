#!/usr/bin/env python3
"""Independent PostgreSQL v3.0 wire protocol client verifier for AlienDW Wave 6C."""
import socket
import statistics
import struct
import sys
import time


def recv_exact(sock: socket.socket, n: int) -> bytes:
    buf = bytearray()
    while len(buf) < n:
        ch = sock.recv(n - len(buf))
        if not ch:
            raise EOFError(f"short read: got {len(buf)} / {n}")
        buf.extend(ch)
    return bytes(buf)


def read_be_msg(sock: socket.socket):
    tag = recv_exact(sock, 1)
    (mlen,) = struct.unpack(">I", recv_exact(sock, 4))
    assert mlen >= 4, f"bad backend msg len {mlen}"
    body = recv_exact(sock, mlen - 4)
    return tag, body


def send_fe_msg(sock: socket.socket, tag: bytes, body: bytes):
    sock.sendall(tag + struct.pack(">I", 4 + len(body)) + body)


def parse_row_desc(body: bytes):
    (ncols,) = struct.unpack(">H", body[:2])
    pos = 2
    cols = []
    for _ in range(ncols):
        z = body.index(0, pos)
        name = body[pos:z].decode("utf-8")
        pos = z + 1
        _tbl, _attr, oid, typlen, _typmod, _fmt = struct.unpack(">IHihih", body[pos:pos + 18])
        pos += 18
        cols.append((name, oid, typlen))
    return cols


def parse_data_row(body: bytes):
    (ncols,) = struct.unpack(">H", body[:2])
    pos = 2
    vals = []
    for _ in range(ncols):
        (flen,) = struct.unpack(">i", body[pos:pos + 4])
        pos += 4
        if flen == -1:
            vals.append(None)
        else:
            vals.append(body[pos:pos + flen].decode("utf-8"))
            pos += flen
    return vals


def parse_error(body: bytes):
    pos = 0
    fields = {}
    while pos < len(body) and body[pos] != 0:
        code = chr(body[pos])
        pos += 1
        z = body.index(0, pos)
        fields[code] = body[pos:z].decode("utf-8")
        pos = z + 1
    return fields


def simple_query(sock: socket.socket, sql: str):
    send_fe_msg(sock, b"Q", sql.encode("utf-8") + b"\x00")
    cols, rows, tag_str, err = None, [], None, None
    while True:
        tag, body = read_be_msg(sock)
        if tag == b"T":
            cols = parse_row_desc(body)
        elif tag == b"D":
            rows.append(parse_data_row(body))
        elif tag == b"C":
            tag_str = body[:-1].decode("utf-8")
        elif tag == b"I":
            tag_str = "EMPTY"
        elif tag == b"E":
            err = parse_error(body)
        elif tag == b"Z":
            assert body == b"I", f"expected Idle Z, got {body!r}"
            break
        else:
            raise AssertionError(f"unexpected tag {tag!r}")
    return cols, rows, tag_str, err


def main():
    port = int(sys.argv[1])
    s = socket.create_connection(("127.0.0.1", port), timeout=10.0)
    s.setsockopt(socket.IPPROTO_TCP, socket.TCP_NODELAY, 1)

    # 1. GSSENCRequest -> 'N', then SSLRequest -> 'N', then StartupMessage v3.0
    s.sendall(struct.pack(">II", 8, 80877104))
    assert recv_exact(s, 1) == b"N", "expected 'N' to GSSENCRequest"
    s.sendall(struct.pack(">II", 8, 80877103))
    assert recv_exact(s, 1) == b"N", "expected 'N' to SSLRequest"

    startup_body = struct.pack(">I", 196608) + b"user\x00aliendw\x00database\x00aliendw\x00\x00"
    s.sendall(struct.pack(">I", 4 + len(startup_body)) + startup_body)

    params = {}
    got_auth_ok = False
    got_key = False
    while True:
        tag, body = read_be_msg(s)
        if tag == b"R":
            assert struct.unpack(">I", body)[0] == 0
            got_auth_ok = True
        elif tag == b"S":
            k, v = body[:-1].split(b"\x00", 1)
            params[k.decode()] = v.decode()
        elif tag == b"K":
            assert len(body) == 8
            got_key = True
        elif tag == b"Z":
            assert body == b"I"
            break
        else:
            raise AssertionError(f"unexpected startup tag {tag!r}")
    assert got_auth_ok and got_key and "AlienDW" in params["server_version"]

    # 2. Session compat & Simple Query across full Wave 6A SQL
    _, _, tag_s, err = simple_query(s, "SET application_name = 'pgwire_test';")
    assert err is None and tag_s == "SET"

    cols, rows, tag_s, err = simple_query(s, "SELECT 1 + 2 * 3 AS x, version() AS v;")
    assert err is None and tag_s == "SELECT 1"
    assert cols[0][0] == "x" and cols[0][1] == 20  # INT8 OID
    assert rows[0][0] == "7" and "AlienDW" in rows[0][1]

    # CTE + GROUP BY + HAVING
    cols, rows, tag_s, err = simple_query(
        s,
        "WITH rtot AS (SELECT reg, SUM(amt) AS s FROM sales GROUP BY reg) "
        "SELECT reg, s FROM rtot WHERE s >= 60.0 ORDER BY reg ASC;",
    )
    assert err is None and rows == [["1", "60.0"], ["2", "100.0"]], rows

    # Window functions OVER (PARTITION BY ... ORDER BY ... ROWS BETWEEN 1 PRECEDING AND CURRENT ROW)
    cols, rows, tag_s, err = simple_query(
        s,
        "SELECT id, ROW_NUMBER() OVER (PARTITION BY reg ORDER BY id ASC) AS rn, "
        "AVG(amt) OVER (PARTITION BY reg ORDER BY id ASC ROWS BETWEEN 1 PRECEDING AND CURRENT ROW) AS mavg "
        "FROM sales ORDER BY id ASC;",
    )
    assert err is None and len(rows) == 6 and rows[2] == ["3", "3", "25.0"], rows

    # Sketches: APPROX_COUNT_DISTINCT + APPROX_QUANTILE
    cols, rows, tag_s, err = simple_query(
        s, "SELECT APPROX_COUNT_DISTINCT(reg) AS ndv, APPROX_QUANTILE(amt, 0.5) AS p50 FROM sales;"
    )
    assert err is None and rows[0][0] == "3", rows

    # LEFT ASOF JOIN with real SQL NULL (-1 length in DataRow!)
    cols, rows, tag_s, err = simple_query(
        s,
        "SELECT e.sym, e.ts, q.px FROM events e LEFT ASOF JOIN quotes q "
        "ON e.sym = q.sym AND q.ts <= e.ts ORDER BY e.ts ASC;",
    )
    assert err is None and rows == [["2", "50", None], ["1", "100", "10.5"], ["1", "250", "11.5"]], rows

    # Error handling + SQLSTATE 42P01 + recovery
    cols, rows, tag_s, err = simple_query(s, "SELECT * FROM no_such_table;")
    assert err is not None and err["C"] == "42P01", err

    # 3. Extended Query Protocol: Parse + Describe 'S' ('t'+'n') + Bind + Describe 'P' + Execute max_rows=1 ('s') + Execute rest ('C') + Flush ('H') + Close ('C') + Sync ('S')
    sql_ext = b"SELECT reg, SUM(amt) AS total FROM sales GROUP BY reg HAVING COUNT(*) >= 2 ORDER BY total DESC"
    send_fe_msg(s, b"P", b"st1\x00" + sql_ext + b"\x00" + struct.pack(">H", 0))
    send_fe_msg(s, b"D", b"S" + b"st1\x00")
    send_fe_msg(s, b"B", b"p1\x00st1\x00" + struct.pack(">HHH", 0, 0, 0))
    send_fe_msg(s, b"D", b"P" + b"p1\x00")
    send_fe_msg(s, b"E", b"p1\x00" + struct.pack(">I", 1))
    send_fe_msg(s, b"H", b"")
    send_fe_msg(s, b"E", b"p1\x00" + struct.pack(">I", 0))
    send_fe_msg(s, b"C", b"S" + b"st1\x00")
    send_fe_msg(s, b"S", b"")

    ext_tags = []
    ext_rows = []
    while True:
        tag, body = read_be_msg(s)
        ext_tags.append(tag.decode())
        if tag == b"D":
            ext_rows.append(parse_data_row(body))
        elif tag == b"Z":
            break
    assert ext_tags == ["1", "t", "T", "2", "T", "D", "s", "D", "C", "3", "Z"], ext_tags
    assert ext_rows == [["2", "100.0"], ["1", "60.0"]], ext_rows

    # 3b. Binary format code (1) rejected cleanly with SQLSTATE 0A000 and connection stays alive after Sync!
    send_fe_msg(s, b"B", b"p2\x00st1\x00" + struct.pack(">HHHH", 0, 0, 1, 1))
    send_fe_msg(s, b"S", b"")
    t_err, b_err = read_be_msg(s)
    assert t_err == b"E" and parse_error(b_err)["C"] == "0A000"
    t_z, _ = read_be_msg(s)
    assert t_z == b"Z"

    # 3c. Concurrent second TCP client while first client stays open!
    s2 = socket.create_connection(("127.0.0.1", port), timeout=5.0)
    s2.sendall(struct.pack(">I", 4 + len(startup_body)) + startup_body)
    while True:
        t2, _ = read_be_msg(s2)
        if t2 == b"Z":
            break
    _, r2, _, e2 = simple_query(s2, "SELECT 99 AS concurrent_ok;")
    assert e2 is None and r2 == [["99"]], r2
    send_fe_msg(s2, b"X", b"")
    s2.close()

    # 3d. Transaction status tracking: BEGIN -> 'T', COMMIT -> 'I'
    send_fe_msg(s, b"Q", b"BEGIN;\x00")
    assert read_be_msg(s)[0] == b"C"
    t_z1, b_z1 = read_be_msg(s)
    assert t_z1 == b"Z" and b_z1 == b"T", b_z1
    send_fe_msg(s, b"Q", b"COMMIT;\x00")
    assert read_be_msg(s)[0] == b"C"
    t_z2, b_z2 = read_be_msg(s)
    assert t_z2 == b"Z" and b_z2 == b"I", b_z2

    # 4. Live loopback TCP round-trip latency benchmark (100 queries)
    q_bench = "SELECT reg, SUM(amt) AS total FROM sales GROUP BY reg ORDER BY reg ASC;"
    lat_ms = []
    for _ in range(100):
        t0 = time.perf_counter()
        _, rs, _, er = simple_query(s, q_bench)
        lat_ms.append((time.perf_counter() - t0) * 1000.0)
        assert er is None and len(rs) == 3

    # 5. Clean Terminate ('X')
    send_fe_msg(s, b"X", b"")
    s.close()
    print(f"PGWIRE_E2E_INTEROP_OK= True | concurrent+gss+ssl+simple+extended+portal_suspended+bin_reject+tx+asof+window+sketch=PASS | p50_rtt_ms= {statistics.median(lat_ms):.3f}")


if __name__ == "__main__":
    main()
