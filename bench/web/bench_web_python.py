#!/usr/bin/env python3
"""bench/web/bench_web_python.py -- Matched Python web stack baselines for W1, W4, and W8a.

Supports:
  --framework=fastapi  (FastAPI + Uvicorn + uvloop + httptools + Jinja2)
  --framework=aiohttp  (aiohttp + uvloop + Jinja2, W=4 SO_REUSEPORT workers)
  --framework=flask    (Flask + Gunicorn gthread + Jinja2)
  --framework=django   (Django + Gunicorn gthread + Django autoescape template)
"""

import argparse
import html
import multiprocessing
import os
import signal
import socket
import sys
import threading
import time

# Ensure this directory is importable by Uvicorn/Gunicorn worker processes.
_THIS_DIR = os.path.dirname(os.path.abspath(__file__))
if _THIS_DIR not in sys.path:
    sys.path.insert(0, _THIS_DIR)

KV = {i: f"val-{i}-tier{i & 7}" for i in range(10000)}

W4_TEMPLATE_STR = (
    "<!doctype html><html><head><title>Page {{ page }}</title></head>"
    "<body><table><tbody>"
    "{% for r in rows %}"
    '<tr><td>{{ r.uid }}</td><td>{{ r.name }}</td>'
    '<td><a href="{{ r.url }}">profile</a></td></tr>'
    "{% endfor %}"
    "</tbody></table></body></html>"
)

_JINJA_TMPL = None


def _get_jinja_template():
    global _JINJA_TMPL
    if _JINJA_TMPL is None:
        from jinja2 import Environment
        env = Environment(autoescape=True)
        _JINJA_TMPL = env.from_string(W4_TEMPLATE_STR)
    return _JINJA_TMPL


def safe_url(u: str) -> str:
    if not u:
        return "#blocked-url"
    for ch in u:
        b = ord(ch)
        if b <= 31 or b == 127 or b == 92:
            return "#blocked-url"
    if u.startswith("//"):
        return "#blocked-url"
    lu = u.lower()
    if (
        lu.startswith("http://")
        or lu.startswith("https://")
        or lu.startswith("mailto:")
        or u[0] == "/"
        or u.startswith("./")
        or u.startswith("../")
        or u[0] == "#"
        or u[0] == "?"
    ):
        return u
    return "#blocked-url"


def build_rows(pg: int):
    rows = []
    base = pg * 100
    for i in range(100):
        uid = base + i
        raw_url = "java\tscript:alert(1)" if (i & 7) == 0 else f"https://example.com/u/{uid}"
        rows.append({
            "uid": uid,
            "name": f'User <{uid}> & "quote" \'x\'',
            "url": safe_url(raw_url),
        })
    return rows


def render_w4_jinja(pg: int) -> str:
    return _get_jinja_template().render(page=pg, rows=build_rows(pg))


def render_w4_stdlib(pg: int) -> str:
    parts = [f"<!doctype html><html><head><title>Page {pg}</title></head><body><table><tbody>"]
    base = pg * 100
    for i in range(100):
        uid = base + i
        name = html.escape(f'User <{uid}> & "quote" \'x\'', quote=True)
        raw_url = "java\tscript:alert(1)" if (i & 7) == 0 else f"https://example.com/u/{uid}"
        su = html.escape(safe_url(raw_url), quote=True)
        parts.append(f'<tr><td>{uid}</td><td>{name}</td><td><a href="{su}">profile</a></td></tr>')
    parts.append("</tbody></table></body></html>")
    return "".join(parts)


def reserve_port(port: int) -> int:
    if port != 0:
        return port
    s = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
    s.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
    s.bind(("127.0.0.1", 0))
    p = s.getsockname()[1]
    s.close()
    return p


def start_ready_probe(port: int, delay_s: float = 0.05):
    """Background daemon thread that announces READY <port> once the server accepts TCP."""
    def _probe():
        time.sleep(delay_s)
        deadline = time.monotonic() + 30.0
        while time.monotonic() < deadline:
            try:
                with socket.create_connection(("127.0.0.1", port), timeout=0.5):
                    pass
                print(f"READY {port}", flush=True)
                return
            except OSError:
                time.sleep(0.03)
    t = threading.Thread(target=_probe, daemon=True)
    t.start()
    return t


# ---------------------------------------------------------------------------
# FastAPI ASGI application (imported by Uvicorn workers)
# ---------------------------------------------------------------------------
def _make_fastapi_app():
    from fastapi import FastAPI, Response
    app = FastAPI(openapi_url=None, docs_url=None, redoc_url=None)

    @app.get("/users/{user_id}/posts/{slug}")
    async def w1_user_post(user_id: int, slug: str, fmt: str = "full"):
        body = f'{{"id":{user_id},"slug":"{slug}","fmt":"{fmt}","ok":true}}'
        return Response(
            content=body,
            media_type="application/json; charset=utf-8",
            headers={
                "X-Content-Type-Options": "nosniff",
                "X-Frame-Options": "DENY",
            },
        )

    @app.get("/table/{page}")
    async def w4_table(page: int):
        body = render_w4_jinja(page)
        return Response(
            content=body,
            media_type="text/html; charset=utf-8",
            headers={"X-Content-Type-Options": "nosniff"},
        )

    @app.get("/kv/{key_id}")
    async def w8_kv(key_id: int):
        v = KV.get(key_id, "missing")
        body = f'{{"k":{key_id},"v":"{v}"}}'
        return Response(
            content=body,
            media_type="application/json; charset=utf-8",
        )

    return app


def get_fastapi_app():
    return _make_fastapi_app()


# ---------------------------------------------------------------------------
# Flask WSGI application (imported by Gunicorn workers)
# ---------------------------------------------------------------------------
def _make_flask_app():
    from flask import Flask, Response, request
    app = Flask(__name__)

    @app.get("/users/<int:user_id>/posts/<slug>")
    def w1_user_post(user_id: int, slug: str):
        fmt = request.args.get("fmt") or "full"
        body = f'{{"id":{user_id},"slug":"{slug}","fmt":"{fmt}","ok":true}}'
        return Response(
            body,
            status=200,
            mimetype="application/json",
            headers={
                "Content-Type": "application/json; charset=utf-8",
                "X-Content-Type-Options": "nosniff",
                "X-Frame-Options": "DENY",
            },
        )

    @app.get("/table/<int:page>")
    def w4_table(page: int):
        body = render_w4_jinja(page)
        return Response(
            body,
            status=200,
            headers={
                "Content-Type": "text/html; charset=utf-8",
                "X-Content-Type-Options": "nosniff",
            },
        )

    @app.get("/kv/<int:key_id>")
    def w8_kv(key_id: int):
        v = KV.get(key_id, "missing")
        body = f'{{"k":{key_id},"v":"{v}"}}'
        return Response(
            body,
            status=200,
            headers={"Content-Type": "application/json; charset=utf-8"},
        )

    return app


def get_flask_app():
    return _make_flask_app()


# ---------------------------------------------------------------------------
# Django WSGI application (imported by Gunicorn workers)
# ---------------------------------------------------------------------------
def _make_django_app():
    import django
    from django.conf import settings
    from django.core.wsgi import get_wsgi_application
    from django.http import HttpResponse
    from django.template import Context, Template
    from django.urls import path

    if not settings.configured:
        settings.configure(
            DEBUG=False,
            SECRET_KEY="bench-web-django-secret-key",
            ALLOWED_HOSTS=["*"],
            ROOT_URLCONF=__name__,
            MIDDLEWARE=[],
            TEMPLATES=[
                {
                    "BACKEND": "django.template.backends.django.DjangoTemplates",
                    "APP_DIRS": False,
                    "OPTIONS": {"autoescape": True},
                }
            ],
        )
        django.setup()

    django_tmpl = Template(W4_TEMPLATE_STR)

    def w1_view(request, user_id, slug):
        fmt = request.GET.get("fmt") or "full"
        body = f'{{"id":{user_id},"slug":"{slug}","fmt":"{fmt}","ok":true}}'
        resp = HttpResponse(body, content_type="application/json; charset=utf-8")
        resp["X-Content-Type-Options"] = "nosniff"
        resp["X-Frame-Options"] = "DENY"
        return resp

    def w4_view(request, page):
        body = django_tmpl.render(Context({"page": page, "rows": build_rows(page)}))
        resp = HttpResponse(body, content_type="text/html; charset=utf-8")
        resp["X-Content-Type-Options"] = "nosniff"
        return resp

    def w8_view(request, key_id):
        v = KV.get(key_id, "missing")
        body = f'{{"k":{key_id},"v":"{v}"}}'
        return HttpResponse(body, content_type="application/json; charset=utf-8")

    globals()["urlpatterns"] = [
        path("users/<int:user_id>/posts/<str:slug>", w1_view),
        path("table/<int:page>", w4_view),
        path("kv/<int:key_id>", w8_view),
    ]
    return get_wsgi_application()


def get_django_app():
    return _make_django_app()


# ---------------------------------------------------------------------------
# aiohttp multi-worker server (W=4 SO_REUSEPORT + uvloop)
# ---------------------------------------------------------------------------
def _run_aiohttp_worker(port: int, ready_q):
    import asyncio
    try:
        import uvloop
        asyncio.set_event_loop_policy(uvloop.EventLoopPolicy())
    except ImportError:
        pass
    from aiohttp import web

    async def w1_handler(request):
        try:
            uid = int(request.match_info["id"])
        except ValueError:
            raise web.HTTPNotFound()
        slug = request.match_info["slug"]
        fmt = request.query.get("fmt") or "full"
        body = f'{{"id":{uid},"slug":"{slug}","fmt":"{fmt}","ok":true}}'
        return web.Response(
            text=body,
            content_type="application/json",
            charset="utf-8",
            headers={
                "X-Content-Type-Options": "nosniff",
                "X-Frame-Options": "DENY",
            },
        )

    async def w4_handler(request):
        try:
            pg = int(request.match_info["page"])
        except ValueError:
            raise web.HTTPNotFound()
        body = render_w4_jinja(pg)
        return web.Response(
            text=body,
            content_type="text/html",
            charset="utf-8",
            headers={"X-Content-Type-Options": "nosniff"},
        )

    async def w8_handler(request):
        try:
            kid = int(request.match_info["id"])
        except ValueError:
            raise web.HTTPNotFound()
        v = KV.get(kid, "missing")
        body = f'{{"k":{kid},"v":"{v}"}}'
        return web.Response(
            text=body,
            content_type="application/json",
            charset="utf-8",
        )

    async def _main():
        app = web.Application()
        app.router.add_get("/users/{id}/posts/{slug}", w1_handler)
        app.router.add_get("/table/{page}", w4_handler)
        app.router.add_get("/kv/{id}", w8_handler)
        runner = web.AppRunner(app, access_log=None)
        await runner.setup()
        site = web.TCPSite(runner, "127.0.0.1", port, reuse_address=True, reuse_port=True)
        await site.start()
        ready_q.put(True)
        stop = asyncio.Event()
        loop = asyncio.get_running_loop()
        for sig in (signal.SIGTERM, signal.SIGINT):
            try:
                loop.add_signal_handler(sig, stop.set)
            except NotImplementedError:
                pass
        await stop.wait()
        await runner.cleanup()

    asyncio.run(_main())


def run_aiohttp(port: int, workers: int):
    ctx = multiprocessing.get_context("fork")
    ready_q = ctx.Queue()
    procs = []
    for _ in range(workers):
        p = ctx.Process(target=_run_aiohttp_worker, args=(port, ready_q))
        p.start()
        procs.append(p)

    def _shutdown(signum, frame):
        for p in procs:
            if p.is_alive():
                p.terminate()
        for p in procs:
            p.join(timeout=2.0)
        sys.exit(0)

    signal.signal(signal.SIGTERM, _shutdown)
    signal.signal(signal.SIGINT, _shutdown)

    try:
        for _ in range(workers):
            ready_q.get(timeout=15.0)
    except BaseException:
        for p in procs:
            if p.is_alive():
                p.terminate()
        for p in procs:
            p.join(timeout=2.0)
        raise
    print(f"READY {port}", flush=True)
    for p in procs:
        p.join()


def run_gunicorn(app_factory_spec: str, port: int, workers: int, threads: int = 1):
    from gunicorn.app.base import BaseApplication

    class _BenchGunicorn(BaseApplication):
        def __init__(self):
            self.options = {
                "bind": f"127.0.0.1:{port}",
                "workers": workers,
                "worker_class": "gthread",
                "threads": threads,
                "keepalive": 5,
                "accesslog": None,
                "errorlog": "-",
                "loglevel": "error",
                "when_ready": lambda server: print(f"READY {port}", flush=True),
            }
            super().__init__()

        def load_config(self):
            for k, v in self.options.items():
                self.cfg.set(k.lower(), v)

        def load(self):
            if app_factory_spec == "flask":
                return get_flask_app()
            if app_factory_spec == "django":
                return get_django_app()
            raise ValueError(f"unknown wsgi app: {app_factory_spec}")

    _BenchGunicorn().run()


def run_fastapi(port: int, workers: int):
    import uvicorn
    start_ready_probe(port, delay_s=0.1)
    loop_opt = "uvloop"
    http_opt = "httptools"
    try:
        import uvloop  # noqa: F401
    except ImportError:
        loop_opt = "asyncio"
    try:
        import httptools  # noqa: F401
    except ImportError:
        http_opt = "h11"
    uvicorn.run(
        "bench_web_python:get_fastapi_app",
        factory=True,
        host="127.0.0.1",
        port=port,
        workers=workers,
        loop=loop_opt,
        http=http_opt,
        access_log=False,
        log_level="error",
    )


def main():
    parser = argparse.ArgumentParser(description="Matched Python web stack benchmark server")
    parser.add_argument("--framework", choices=["fastapi", "aiohttp", "flask", "django"], default="fastapi")
    parser.add_argument("--port", type=int, default=0)
    parser.add_argument("--workers", type=int, default=4)
    args = parser.parse_args()

    port = reserve_port(args.port)
    if args.framework == "fastapi":
        run_fastapi(port, args.workers)
    elif args.framework == "aiohttp":
        run_aiohttp(port, args.workers)
    elif args.framework == "flask":
        run_gunicorn("flask", port, args.workers)
    elif args.framework == "django":
        run_gunicorn("django", port, args.workers)


if __name__ == "__main__":
    main()
