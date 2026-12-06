"""CPython asyncio HTTP/1.1 arm. Four workers share one SQLite WAL database."""
import asyncio
import html
import json
import multiprocessing
import os
import random
import socket
import sqlite3
import sys
import tempfile
from urllib.parse import parse_qs, urlsplit

FORTUNES = (
    "fortune: No such file or directory",
    "A computer scientist is someone who fixes things that aren't broken.",
    "After enough decimal points, nobody gives a damn.",
    "A bad random number generator: 1, 1, 1, 1, 1, 4.33e+67, 1, 1, 1",
    "A computer program does what you tell it to do, not what you want it to do.",
    "Emacs is a nice operating system, but I prefer UNIX. — Tom Christaensen",
    "Any program that runs right is obsolete.",
    "A list is only as strong as its weakest link. — Donald Knuth",
    "Feature: A bug with seniority.",
    "Computers make very fast, very accurate mistakes.",
    '<script>alert("This should not be displayed in a browser alert box.");</script>',
    "フレームワークのベンチマーク",
)
HEAD = ("<!DOCTYPE html><html><head><title>Fortunes</title></head><body>"
        "<table><tr><th>id</th><th>message</th></tr>")
JSON = "application/json"


def seed(path):
    with sqlite3.connect(path) as db:
        db.executescript("""
            PRAGMA journal_mode=WAL;
            CREATE TABLE World(id INTEGER PRIMARY KEY, randomNumber INTEGER NOT NULL);
            CREATE TABLE Fortune(id INTEGER PRIMARY KEY, message TEXT NOT NULL);
        """)
        db.executemany("INSERT INTO World VALUES (?, ?)",
                       ((i, i * 73 % 10000 + 1) for i in range(1, 10001)))
        db.executemany("INSERT INTO Fortune VALUES (?, ?)", enumerate(FORTUNES, 1))


def count(query):
    value = parse_qs(query, keep_blank_values=True).get("queries", [""])[0]
    if not value.isascii() or not value.isdigit():
        return 1
    value = value.lstrip("0")
    return 500 if len(value) > 3 else max(1, min(int(value or "0"), 500))


def world_batch(db, n, write=False):
    db.execute("BEGIN IMMEDIATE" if write else "BEGIN")
    try:
        rows = []
        for _ in range(n):
            key = random.randrange(1, 10001)
            ident, value = db.execute(
                "SELECT id, randomNumber FROM World WHERE id=?", (key,)).fetchone()
            if write:
                value = random.randrange(1, 10001)
                db.execute("UPDATE World SET randomNumber=? WHERE id=?", (value, ident))
            rows.append({"id": ident, "randomNumber": value})
        db.commit()
        return rows
    except BaseException:
        db.rollback()
        raise


def endpoint(db, method, target):
    if method != "GET":
        return "405 Method Not Allowed", "text/plain", b"Method Not Allowed"
    url = urlsplit(target)
    if url.path == "/json":
        result = {"message": "Hello, World!"}
    elif url.path == "/db":
        result = world_batch(db, 1)[0]
    elif url.path in ("/queries", "/updates"):
        result = world_batch(db, count(url.query), url.path == "/updates")
    elif url.path == "/fortunes":
        rows = db.execute("SELECT id, message FROM Fortune").fetchall()
        rows.append((0, "Additional fortune added at request time."))
        rows.sort(key=lambda row: row[1].encode("utf-8"))
        cells = "".join(f"<tr><td>{ident}</td><td>{html.escape(text)}</td></tr>"
                        for ident, text in rows)
        return "200 OK", "text/html; charset=utf-8", (HEAD + cells + "</table></body></html>").encode()
    else:
        return "404 Not Found", "text/plain", b"Not Found"
    return "200 OK", JSON, json.dumps(result, separators=(",", ":")).encode()


async def serve_connection(db, reader, writer):
    try:
        while True:
            head = await asyncio.wait_for(reader.readuntil(b"\r\n\r\n"), 30)
            line, *headers = head[:-4].split(b"\r\n")
            method, target, version = line.decode("ascii").split()
            fields = dict((k.strip().lower(), v.strip().lower())
                          for k, v in (header.split(b":", 1) for header in headers))
            if version != "HTTP/1.1" or b"transfer-encoding" in fields or fields.get(
                    b"content-length", b"0") != b"0":
                break
            status, mime, body = endpoint(db, method, target)
            close = fields.get(b"connection") == b"close"
            writer.write((f"HTTP/1.1 {status}\r\nContent-Type: {mime}\r\n"
                          f"Content-Length: {len(body)}\r\nConnection: "
                          f"{'close' if close else 'keep-alive'}\r\n\r\n").encode() + body)
            await writer.drain()
            if close:
                break
    except (ConnectionError, ValueError, asyncio.IncompleteReadError,
            asyncio.LimitOverrunError, asyncio.TimeoutError):
        pass
    finally:
        writer.close()


def worker(sock, path, ready):
    async def run():
        db = sqlite3.connect(path, timeout=10, isolation_level=None)
        db.execute("PRAGMA synchronous=OFF")
        server = await asyncio.start_server(lambda r, w: serve_connection(db, r, w), sock=sock)
        ready.set()
        async with server:
            await server.serve_forever()
    asyncio.run(run())


def main():
    port = int(sys.argv[1]) if len(sys.argv) > 1 else 0
    with tempfile.TemporaryDirectory(prefix="te-sqlite-") as tmp, socket.socket() as sock:
        path = os.path.join(tmp, "world.sqlite3")
        seed(path)
        sock.bind(("127.0.0.1", port))
        sock.listen(256)
        addr = sock.getsockname()
        workers = []
        try:
            for _ in range(4):
                ready = multiprocessing.Event()
                proc = multiprocessing.Process(target=worker, args=(sock, path, ready))
                proc.start()
                workers.append(proc)
                if not ready.wait(10):
                    raise RuntimeError("worker did not listen")
            sock.close()
            print(f"READY {addr[1]}", flush=True)
            for proc in workers:
                proc.join()
        finally:
            for proc in workers:
                proc.terminate()
            for proc in workers:
                proc.join()


if __name__ == "__main__":
    main()
