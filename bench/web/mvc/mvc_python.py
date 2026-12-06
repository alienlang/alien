"""Matched Multi-User Board MVC Benchmark -- CPython asyncio + SQLite WAL arm (4 workers)."""
import asyncio
import base64
import hashlib
import hmac
import html
import json
import multiprocessing
import os
import secrets
import socket
import sqlite3
import sys
import tempfile
import time
from urllib.parse import parse_qs, urlsplit

AUTHORS = ("Alice", "Bob", "Carol", "Dave", "Eve")


def b64u_encode(raw: bytes) -> str:
    return base64.urlsafe_b64encode(raw).rstrip(b"=").decode("ascii")


def b64u_decode(text: str) -> bytes:
    pad = "=" * ((4 - len(text) % 4) % 4)
    return base64.urlsafe_b64decode(text + pad)


def xor_keystream(key: bytes, nonce: bytes, data: bytes) -> bytes:
    out = bytearray(len(data))
    ctr = 0
    pos = 0
    while pos < len(data):
        block = hashlib.sha256(key + nonce + ctr.to_bytes(4, "big")).digest()
        n = min(len(block), len(data) - pos)
        for i in range(n):
            out[pos + i] = data[pos + i] ^ block[i]
        pos += n
        ctr += 1
    return bytes(out)


def seal_session(enc_key: bytes, mac_key: bytes, host: str, sid: str, now: int) -> str:
    pt = json.dumps({"sid": sid, "uid": 0, "abs": now + 86400}, separators=(",", ":")).encode("utf-8")
    nonce = secrets.token_bytes(12)
    ct = xor_keystream(enc_key, nonce, pt)
    aad = f"sid|{host}".encode("ascii")
    tag = hmac.new(mac_key, aad + nonce + ct, hashlib.sha256).digest()[:16]
    return b64u_encode(nonce + ct + tag)


def open_session(enc_key: bytes, mac_key: bytes, host: str, cookie_hdr: str, now: int):
    if not cookie_hdr:
        return None
    val = None
    for part in cookie_hdr.split(";"):
        if "=" in part:
            k, v = part.split("=", 1)
            if k.strip() == "sid":
                val = v.strip()
                break
    if not val:
        return None
    try:
        raw = b64u_decode(val)
        if len(raw) < 28:
            return None
        nonce, ct, tag = raw[:12], raw[12:-16], raw[-16:]
        aad = f"sid|{host}".encode("ascii")
        want = hmac.new(mac_key, aad + nonce + ct, hashlib.sha256).digest()[:16]
        if not hmac.compare_digest(tag, want):
            return None
        pt = xor_keystream(enc_key, nonce, ct)
        obj = json.loads(pt.decode("utf-8"))
        if isinstance(obj, dict) and isinstance(obj.get("sid"), str) and obj["sid"] and obj.get("abs", 0) > now:
            return obj["sid"]
    except Exception:
        return None
    return None


def make_csrf(csrf_key: bytes, sid: str) -> str:
    digest = hmac.new(csrf_key, sid.encode("utf-8"), hashlib.sha256).digest()
    mask = secrets.token_bytes(32)
    masked = bytes(a ^ b for a, b in zip(digest, mask))
    return b64u_encode(mask + masked)


def verify_csrf(csrf_key: bytes, sid: str, tok: str) -> bool:
    if not tok:
        return False
    try:
        raw = b64u_decode(tok)
        if len(raw) != 64:
            return False
        mask, masked = raw[:32], raw[32:]
        unmasked = bytes(a ^ b for a, b in zip(masked, mask))
        want = hmac.new(csrf_key, sid.encode("utf-8"), hashlib.sha256).digest()
        return hmac.compare_digest(unmasked, want)
    except Exception:
        return False


def origin_ok(orig_hdr: str, sfs_hdr: str, origin: str) -> bool:
    orig = orig_hdr.strip()
    sfs = sfs_hdr.strip()
    if not orig and not sfs:
        return False
    if sfs and sfs != "same-origin":
        return False
    if orig and orig != origin:
        return False
    return True


def sign_jwt(jwt_key: bytes, now: int) -> str:
    hdr = b64u_encode(b'{"alg":"HS256","typ":"JWT"}')
    pay = b64u_encode(json.dumps({
        "iss": "mvc-bench", "aud": "mvc-api", "sub": "bench-user", "iat": now, "exp": now + 3600,
    }, separators=(",", ":")).encode("utf-8"))
    inp = f"{hdr}.{pay}"
    sig = b64u_encode(hmac.new(jwt_key, inp.encode("ascii"), hashlib.sha256).digest())
    return f"{inp}.{sig}"


def verify_bearer(jwt_key: bytes, auth_hdr: str, now: int) -> bool:
    if len(auth_hdr) <= 7 or auth_hdr[:7].lower() != "bearer ":
        return False
    parts = auth_hdr[7:].split(".")
    if len(parts) != 3:
        return False
    try:
        inp = f"{parts[0]}.{parts[1]}".encode("ascii")
        want = hmac.new(jwt_key, inp, hashlib.sha256).digest()
        got = b64u_decode(parts[2])
        if not hmac.compare_digest(got, want):
            return False
        claims = json.loads(b64u_decode(parts[1]).decode("utf-8"))
        return (isinstance(claims, dict) and claims.get("iss") == "mvc-bench"
                and claims.get("aud") == "mvc-api" and bool(claims.get("sub"))
                and isinstance(claims.get("exp"), int) and claims["exp"] > now)
    except Exception:
        return False


def seed_db(path: str):
    with sqlite3.connect(path) as db:
        db.executescript("""
            PRAGMA journal_mode=WAL;
            CREATE TABLE posts(
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                title TEXT NOT NULL,
                body TEXT NOT NULL,
                author_id INTEGER NOT NULL,
                internal_note TEXT NOT NULL,
                created_at INTEGER NOT NULL
            );
            CREATE TABLE comments(
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                post_id INTEGER NOT NULL,
                author TEXT NOT NULL,
                body TEXT NOT NULL
            );
            CREATE INDEX idx_comments_post_id ON comments(post_id);
        """)
        for i in range(1, 51):
            title = (f'Post {i} <script>alert(1)</script> & "quote"'
                     if i % 5 == 0 else f"Board Post {i} - AlienMVC benchmark")
            body = f'Body of post {i} with <tag> & "text".'
            db.execute(
                "INSERT INTO posts(id,title,body,author_id,internal_note,created_at) VALUES (?,?,?,?,?,?)",
                (i, title, body, 1 + ((i - 1) % 5), f"secret-internal-{i}", 1700000000 + i * 60),
            )
            for c in range(1, 3):
                db.execute(
                    "INSERT INTO comments(post_id,author,body) VALUES (?,?,?)",
                    (i, AUTHORS[(i + c - 2) % 5], f"Comment {c} on post {i} <b>ok</b>"),
                )


def render_index(posts, comments_by_post, csrf: str) -> bytes:
    parts = [
        '<!doctype html><html lang="en"><head><meta charset="utf-8"><title>AlienMVC Board</title></head>'
        '<body><main><h1>AlienMVC Board</h1><section class="composer">'
        f'<form action="/posts" method="POST"><input type="hidden" name="u-_csrf" value="{html.escape(csrf, True)}">'
        '<label for="u-title">Title</label><input type="text" name="u-title" id="u-title" value="">'
        '<label for="u-body">Body</label><textarea id="u-body" name="u-body"></textarea>'
        '<button type="submit">Create Post</button></form></section><section class="posts">'
    ]
    for pid, title, body, author_id, _ts in posts:
        parts.append(
            f'<article class="post-card" id="u-post-{pid}">'
            f'<h2><a href="/posts/{pid}">{html.escape(title)}</a></h2>'
            f'<p class="meta">By user #{author_id}</p><p>{html.escape(body)}</p><ul class="comments">'
        )
        for author, cbody in comments_by_post.get(pid, ()):
            parts.append(f"<li><strong>{html.escape(author)}</strong>: {html.escape(cbody)}</li>")
        parts.append("</ul></article>")
    parts.append("</section></main></body></html>")
    return "".join(parts).encode("utf-8")


def render_form_err(csrf: str, tv: str, bv: str, terr: str, berr: str) -> bytes:
    t_err_html = f'<p class="field-error">{html.escape(terr)}</p>' if terr else ""
    b_err_html = f'<p class="field-error">{html.escape(berr)}</p>' if berr else ""
    doc = (
        '<!doctype html><html lang="en"><head><meta charset="utf-8"><title>Validation Error</title></head>'
        '<body><main><h1>Validation Error</h1><form action="/posts" method="POST">'
        f'<input type="hidden" name="u-_csrf" value="{html.escape(csrf, True)}">'
        f'<label for="u-title">Title</label><input type="text" name="u-title" id="u-title" value="{html.escape(tv, True)}">'
        f"{t_err_html}"
        f'<label for="u-body">Body</label><textarea id="u-body" name="u-body">{html.escape(bv)}</textarea>'
        f"{b_err_html}"
        '<button type="submit">Create Post</button></form></main></body></html>'
    )
    return doc.encode("utf-8")


def render_show(pid: int, title: str, body: str) -> bytes:
    et = html.escape(title)
    return (
        f'<!doctype html><html lang="en"><head><meta charset="utf-8"><title>{et}</title></head>'
        f'<body><main><h1>{et}</h1><article class="post-card" id="u-post-{pid}">'
        f"<h2>{et}</h2><p>{html.escape(body)}</p></article></main></body></html>"
    ).encode("utf-8")


def handle_request(db, cfg, method: str, target: str, headers: dict, body: bytes):
    path = urlsplit(target).path
    now = int(time.time())
    extra = [("X-Content-Type-Options", "nosniff"), ("X-Frame-Options", "DENY")]

    if method == "GET" and path == "/api/v1/posts":
        if not verify_bearer(cfg["jwt_key"], headers.get("authorization", ""), now):
            return "401 Unauthorized", "text/plain", extra, b"Unauthorized"
        rows = db.execute(
            "SELECT id, title, body, author_id, created_at FROM posts ORDER BY id ASC LIMIT 50"
        ).fetchall()
        data = [
            {"id": r[0], "title": r[1], "body": r[2], "author-id": r[3], "created-at": r[4]}
            for r in rows
        ]
        return "200 OK", "application/json", extra, json.dumps(data, separators=(",", ":")).encode("utf-8")

    priv = extra + [("Cache-Control", "private, no-store")]

    if method == "GET" and path in ("/", "/posts"):
        sid = open_session(cfg["enc_key"], cfg["mac_key"], cfg["host"], headers.get("cookie", ""), now)
        if not sid:
            sid = b64u_encode(secrets.token_bytes(16))
            cookie_val = seal_session(cfg["enc_key"], cfg["mac_key"], cfg["host"], sid, now)
            priv = priv + [("Set-Cookie", f"sid={cookie_val}; Path=/; HttpOnly; SameSite=Lax; Max-Age=86400")]
        posts = db.execute(
            "SELECT id, title, body, author_id, created_at FROM posts ORDER BY id ASC LIMIT 50"
        ).fetchall()
        pids = [p[0] for p in posts]
        comments_by_post = {}
        if pids:
            qmarks = ",".join("?" for _ in pids)
            for pid, author, cbody in db.execute(
                f"SELECT post_id, author, body FROM comments WHERE post_id IN ({qmarks}) ORDER BY id ASC", pids
            ).fetchall():
                comments_by_post.setdefault(pid, []).append((author, cbody))
        return "200 OK", "text/html; charset=utf-8", priv, render_index(posts, comments_by_post, make_csrf(cfg["csrf_key"], sid))

    if method == "GET" and path.startswith("/posts/"):
        raw_id = path[7:]
        if not raw_id.isdigit():
            return "404 Not Found", "text/plain", priv, b"Not Found"
        row = db.execute("SELECT id, title, body FROM posts WHERE id = ?", (int(raw_id),)).fetchone()
        if not row:
            return "404 Not Found", "text/plain", priv, b"Not Found"
        return "200 OK", "text/html; charset=utf-8", priv, render_show(row[0], row[1], row[2])

    if method == "POST" and path == "/posts":
        sid = open_session(cfg["enc_key"], cfg["mac_key"], cfg["host"], headers.get("cookie", ""), now)
        if not sid or not origin_ok(headers.get("origin", ""), headers.get("sec-fetch-site", ""), cfg["origin"]):
            return "403 Forbidden", "text/plain", priv, b"Forbidden"
        parsed = parse_qs(body.decode("utf-8", errors="replace"), keep_blank_values=True)
        fm = {}
        for k0, vs in parsed.items():
            k = k0[2:] if k0.startswith("u-") else k0
            fm[k] = vs[0] if vs else ""
        tok = headers.get("x-csrf-token", "") or fm.get("_csrf", "")
        if not verify_csrf(cfg["csrf_key"], sid, tok):
            return "403 Forbidden", "text/plain", priv, b"Forbidden"
        title = fm.get("title", "")
        pbody = fm.get("body", "")
        terr = "Title is required" if not title else ("Title is too long" if len(title) > 140 else "")
        berr = "Body is required" if not pbody else ("Body is too long" if len(pbody) > 2000 else "")
        if terr or berr:
            return "422 Unprocessable Entity", "text/html; charset=utf-8", priv, render_form_err(
                make_csrf(cfg["csrf_key"], sid), title, pbody, terr, berr
            )
        cur = db.execute(
            "INSERT INTO posts(title,body,author_id,internal_note,created_at) VALUES (?,?,?,?,?)",
            (title, pbody, 1, "staff-only", now),
        )
        new_id = cur.lastrowid
        return "303 See Other", "text/plain", priv + [("Location", f"/posts/{new_id}")], b""

    return "404 Not Found", "text/plain", extra, b"Not Found"


async def serve_connection(db, cfg, reader, writer):
    try:
        while True:
            head = await asyncio.wait_for(reader.readuntil(b"\r\n\r\n"), 30)
            line, *raw_hdrs = head[:-4].split(b"\r\n")
            method, target, version = line.decode("ascii").split()
            if version != "HTTP/1.1":
                break
            headers = {}
            for h in raw_hdrs:
                if b":" in h:
                    k, v = h.split(b":", 1)
                    headers[k.strip().lower().decode("ascii")] = v.strip().decode("latin-1")
            cl = int(headers.get("content-length", "0"))
            body = await asyncio.wait_for(reader.readexactly(cl), 10) if cl > 0 else b""
            status, mime, extra, resp_body = handle_request(db, cfg, method, target, headers, body)
            close = headers.get("connection", "").lower() == "close"
            hdr_lines = [
                f"HTTP/1.1 {status}",
                f"Content-Type: {mime}",
                f"Content-Length: {len(resp_body)}",
                f"Connection: {'close' if close else 'keep-alive'}",
            ]
            for k, v in extra:
                hdr_lines.append(f"{k}: {v}")
            writer.write(("\r\n".join(hdr_lines) + "\r\n\r\n").encode("latin-1") + resp_body)
            await writer.drain()
            if close:
                break
    except (ConnectionError, ValueError, asyncio.IncompleteReadError,
            asyncio.LimitOverrunError, asyncio.TimeoutError):
        pass
    finally:
        writer.close()


def worker(sock, path, cfg, ready):
    async def run():
        db = sqlite3.connect(path, timeout=30, isolation_level=None)
        db.execute("PRAGMA synchronous=OFF")
        db.execute("PRAGMA busy_timeout=30000")
        server = await asyncio.start_server(lambda r, w: serve_connection(db, cfg, r, w), sock=sock)
        ready.set()
        async with server:
            await server.serve_forever()
    asyncio.run(run())


def main():
    port = int(sys.argv[1]) if len(sys.argv) > 1 else 0
    enc_key = secrets.token_bytes(32)
    mac_key = secrets.token_bytes(32)
    csrf_key = secrets.token_bytes(32)
    jwt_key = secrets.token_bytes(32)
    with tempfile.TemporaryDirectory(prefix="mvc-sqlite-") as tmp, socket.socket() as sock:
        path = os.path.join(tmp, "board.sqlite3")
        seed_db(path)
        sock.bind(("127.0.0.1", port))
        sock.listen(256)
        actual_port = sock.getsockname()[1]
        host = f"127.0.0.1:{actual_port}"
        cfg = {
            "enc_key": enc_key, "mac_key": mac_key, "csrf_key": csrf_key,
            "jwt_key": jwt_key, "host": host, "origin": f"http://{host}",
        }
        workers = []
        try:
            for _ in range(4):
                ready = multiprocessing.Event()
                proc = multiprocessing.Process(target=worker, args=(sock, path, cfg, ready))
                proc.start()
                workers.append(proc)
                if not ready.wait(10):
                    raise RuntimeError("worker did not listen")
            sock.close()
            print(f"TOKEN {sign_jwt(jwt_key, int(time.time()))}", flush=True)
            print(f"READY {actual_port}", flush=True)
            for proc in workers:
                proc.join()
        finally:
            for proc in workers:
                proc.terminate()
            for proc in workers:
                proc.join()


if __name__ == "__main__":
    main()
