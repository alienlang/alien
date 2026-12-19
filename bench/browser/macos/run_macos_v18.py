#!/usr/bin/env python3
"""bench/browser/macos/run_macos_v18.py -- Symmetric Apple Silicon V18 Shootout & Mobile Safari Verifier.

Runs balanced ABBA paired trials (12 rounds, 0.25 ms tie band, mach_absolute_time) comparing:
  - Native ARM64 AlienBrowser V18 (compiled AOT via --lib --out-obj + Quartz/CoreGraphics harness)
  - Apple WKWebView (NSWindow QuartzCore presentation over localhost Cache-Control: no-store)
AND optionally drives live iOS Simulator Mobile Safari against `?v=18.0` capturing a full PNG
screenshot and verifying 0 cold fetches for imgdec/js/media/reader_ai/full Wasm32 shards.
"""
import argparse
import http.server
import json
import os
import platform
import socket
import socketserver
import statistics
import struct
import subprocess
import sys
import tempfile
import threading
import time
import zlib
from pathlib import Path


def load_fixtures(path: Path):
    with path.open("r", encoding="utf-8") as f:
        return json.load(f)


def start_fixture_server(fixtures, web_dir: Path | None, phase: str = "cold"):
    by_path = {f"/{fx['id']}.html": fx["html"].encode("utf-8") for fx in fixtures}
    req_log = []
    phase_lock = threading.Lock()
    phase_state = {"phase": phase, "inflight": 0, "active_handlers": 0, "closing": False}
    active_conns = set()
    do_get_conns = set()

    class Handler(http.server.SimpleHTTPRequestHandler):
        def __init__(self, *args, **kwargs):
            self._cur_status = 0
            self._cur_len = 0
            self._bytes_sent = 0
            super().__init__(*args, directory=str(web_dir) if web_dir else os.getcwd(), **kwargs)

        def setup(self):
            self.request.settimeout(2.0)
            super().setup()

        def log_message(self, fmt, *args):
            pass

        def send_response(self, code, message=None):
            self._cur_status = int(code)
            super().send_response(code, message)

        def send_header(self, keyword, value):
            if keyword.lower() == "content-length":
                try:
                    self._cur_len = int(value)
                except ValueError:
                    pass
            super().send_header(keyword, value)

        def copyfile(self, source, outputfile):
            while True:
                buf = source.read(65536)
                if not buf:
                    break
                outputfile.write(buf)
                self._bytes_sent += len(buf)

        def do_GET(self):
            self._cur_status = 0
            self._cur_len = 0
            self._bytes_sent = 0
            clean = self.path.split("?", 1)[0]
            with phase_lock:
                if phase_state["closing"]:
                    self.close_connection = True
                    return
                entry = {
                    "path": self.path,
                    "phase": phase_state["phase"],
                    "completed": False,
                    "status": 0,
                    "content_length": 0,
                    "bytes_sent": 0,
                }
                req_log.append(entry)
                phase_state["inflight"] += 1
                do_get_conns.add(self.request)
            try:
                if clean == "/favicon.ico":
                    self.send_response(204)
                    self.send_header("Content-Length", "0")
                    self.end_headers()
                    return
                if clean in by_path:
                    data = by_path[clean]
                    self.send_response(200)
                    self.send_header("Content-Type", "text/html; charset=utf-8")
                    self.send_header("Cache-Control", "no-store")
                    self.send_header("Content-Length", str(len(data)))
                    self.end_headers()
                    self.wfile.write(data)
                    self._bytes_sent = len(data)
                    return
                if web_dir is not None:
                    super().do_GET()
                    return
                self.send_error(404)
            finally:
                with phase_lock:
                    entry["status"] = self._cur_status
                    entry["content_length"] = self._cur_len
                    entry["bytes_sent"] = self._bytes_sent
                    entry["completed"] = True
                    do_get_conns.discard(self.request)
                    phase_state["inflight"] -= 1

        def guess_type(self, path):
            if path.endswith(".wasm"):
                return "application/wasm"
            if path.endswith(".mjs"):
                return "application/javascript"
            return super().guess_type(path)

        def end_headers(self):
            self.send_header("Cache-Control", "no-store")
            super().end_headers()

    class ReusableServer(socketserver.ThreadingTCPServer):
        allow_reuse_address = True
        daemon_threads = True
        block_on_close = False

        def process_request(self, request, client_address):
            with phase_lock:
                if phase_state["closing"]:
                    try:
                        request.close()
                    except OSError:
                        pass
                    return
                phase_state["active_handlers"] += 1
                active_conns.add(request)
            super().process_request(request, client_address)

        def process_request_thread(self, request, client_address):
            try:
                super().process_request_thread(request, client_address)
            finally:
                with phase_lock:
                    active_conns.discard(request)
                    do_get_conns.discard(request)
                    phase_state["active_handlers"] -= 1

    srv = ReusableServer(("127.0.0.1", 0), Handler)
    srv._phase_lock = phase_lock
    srv._phase_state = phase_state
    srv._active_conns = active_conns
    srv._do_get_conns = do_get_conns
    port = srv.server_address[1]
    th = threading.Thread(target=srv.serve_forever, daemon=True)
    th.start()
    return srv, port, req_log


def _close_and_drain_server(srv, timeout_s: float = 5.0) -> bool:
    """Close listening socket, terminate idle accepted connections, and drain active GET handlers."""
    with srv._phase_lock:
        srv._phase_state["closing"] = True
    srv.shutdown()
    srv.server_close()
    with srv._phase_lock:
        idle_socks = [s for s in srv._active_conns if s not in srv._do_get_conns]
    for s in idle_socks:
        try:
            s.shutdown(socket.SHUT_RDWR)
        except OSError:
            pass
        try:
            s.close()
        except OSError:
            pass
    deadline = time.monotonic() + timeout_s
    while True:
        with srv._phase_lock:
            done = (srv._phase_state["active_handlers"] == 0 and srv._phase_state["inflight"] == 0)
        if done:
            return True
        if time.monotonic() >= deadline:
            with srv._phase_lock:
                rem = list(srv._active_conns)
            for s in rem:
                try:
                    s.shutdown(socket.SHUT_RDWR)
                except OSError:
                    pass
                try:
                    s.close()
                except OSError:
                    pass
            return False
        time.sleep(0.05)


WK_HARNESS_M = r"""
#import <Cocoa/Cocoa.h>
#import <WebKit/WebKit.h>
#import <mach/mach_time.h>

static double mach_ms(uint64_t dt) {
    mach_timebase_info_data_t tb;
    mach_timebase_info(&tb);
    return ((double)dt * (double)tb.numer / (double)tb.denom) / 1e6;
}

@interface BenchDel : NSObject <WKNavigationDelegate>
@property (nonatomic) BOOL done;
@property (nonatomic) uint64_t tDone;
@end

@implementation BenchDel
- (void)webView:(WKWebView *)webView didFinishNavigation:(WKNavigation *)nav {
    [webView evaluateJavaScript:@"new Promise(r=>requestAnimationFrame(()=>requestAnimationFrame(()=>r(1))))"
              completionHandler:^(id res, NSError *err) {
        self.tDone = mach_absolute_time();
        self.done = YES;
    }];
}
@end

int main(int argc, const char *argv[]) {
    if (argc < 3) return 2;
    @autoreleasepool {
        [NSApplication sharedApplication];
        [NSApp setActivationPolicy:NSApplicationActivationPolicyAccessory];
        NSRect frame = NSMakeRect(0, 0, 1280, 720);
        NSWindow *win = [[NSWindow alloc] initWithContentRect:frame
                                                    styleMask:NSWindowStyleMaskBorderless
                                                      backing:NSBackingStoreBuffered
                                                        defer:NO];
        WKWebViewConfiguration *cfg = [[WKWebViewConfiguration alloc] init];
        cfg.websiteDataStore = [WKWebsiteDataStore nonPersistentDataStore];
        WKWebView *wv = [[WKWebView alloc] initWithFrame:frame configuration:cfg];
        BenchDel *del = [[BenchDel alloc] init];
        wv.navigationDelegate = del;
        [win setContentView:wv];
        [win orderBack:nil];

        NSURL *url = [NSURL URLWithString:[NSString stringWithUTF8String:argv[1]]];
        int warmRuns = atoi(argv[2]);

        uint64_t t0 = mach_absolute_time();
        [wv loadRequest:[NSURLRequest requestWithURL:url]];
        while (!del.done) {
            [[NSRunLoop currentRunLoop] runMode:NSDefaultRunLoopMode beforeDate:[NSDate dateWithTimeIntervalSinceNow:0.001]];
        }
        double coldMs = mach_ms(del.tDone - t0);

        NSMutableArray<NSNumber *> *warms = [NSMutableArray array];
        for (int i = 0; i < warmRuns; i++) {
            del.done = NO;
            uint64_t w0 = mach_absolute_time();
            [wv loadRequest:[NSURLRequest requestWithURL:url]];
            while (!del.done) {
                [[NSRunLoop currentRunLoop] runMode:NSDefaultRunLoopMode beforeDate:[NSDate dateWithTimeIntervalSinceNow:0.001]];
            }
            [warms addObject:@(mach_ms(del.tDone - w0))];
        }
        printf("{\"cold_ms\":%.3f,\"warm_ms\":[", coldMs);
        for (NSUInteger i = 0; i < warms.count; i++) {
            printf("%s%.3f", i ? "," : "", [warms[i] doubleValue]);
        }
        printf("]}\n");
    }
    return 0;
}
"""


ALIEN_HARNESS_M = r"""
#import <Cocoa/Cocoa.h>
#import <QuartzCore/QuartzCore.h>
#import <mach/mach_time.h>
#include <arpa/inet.h>
#include <netinet/in.h>
#include <netinet/tcp.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/socket.h>
#include <unistd.h>

extern int64_t ab_v18_render_html_rgba(const char *url, int64_t ulen,
                                       const char *html, int64_t hlen,
                                       int64_t vw, int64_t vh, int64_t dark,
                                       uint8_t *out, int64_t out_cap);

static double mach_ms(uint64_t dt) {
    mach_timebase_info_data_t tb;
    mach_timebase_info(&tb);
    return ((double)dt * (double)tb.numer / (double)tb.denom) / 1e6;
}

static CGColorSpaceRef gColorSpace = NULL;

static void release_rgba_cb(void *info, const void *data, size_t size) {
    (void)info;
    (void)size;
    free((void *)data);
}

/* Real POSIX TCP HTTP/1.1 GET over 127.0.0.1 (honoring Cache-Control: no-store without CFNetwork daemon IPC jitter). */
static int http_get_local(const char *urlStr, uint8_t *buf, size_t cap, const uint8_t **body_out, size_t *body_len) {
    const char *p = strstr(urlStr, "127.0.0.1:");
    if (!p) return -1;
    p += 10;
    int port = atoi(p);
    const char *path = strchr(p, '/');
    if (!path) path = "/";
    int fd = socket(AF_INET, SOCK_STREAM, 0);
    if (fd < 0) return -2;
    int one = 1;
    setsockopt(fd, IPPROTO_TCP, TCP_NODELAY, &one, sizeof(one));
    struct timeval tv;
    tv.tv_sec = 5;
    tv.tv_usec = 0;
    setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, &tv, sizeof(tv));
    setsockopt(fd, SOL_SOCKET, SO_SNDTIMEO, &tv, sizeof(tv));
    struct sockaddr_in sa;
    memset(&sa, 0, sizeof(sa));
    sa.sin_family = AF_INET;
    sa.sin_port = htons((uint16_t)port);
    sa.sin_addr.s_addr = htonl(INADDR_LOOPBACK);
    if (connect(fd, (struct sockaddr *)&sa, sizeof(sa)) != 0) { close(fd); return -3; }
    char req[512];
    int rlen = snprintf(req, sizeof(req),
                        "GET %s HTTP/1.1\r\nHost: 127.0.0.1:%d\r\nCache-Control: no-store\r\nConnection: close\r\n\r\n",
                        path, port);
    if (rlen <= 0 || rlen >= (int)sizeof(req) || send(fd, req, (size_t)rlen, 0) != rlen) { close(fd); return -4; }
    size_t got = 0;
    size_t hdr_end = 0;
    long long clen = -1;
    uint64_t tStart = mach_absolute_time();
    while (got < cap) {
        if (mach_ms(mach_absolute_time() - tStart) > 5000.0) { close(fd); return -9; }
        ssize_t n = recv(fd, buf + got, cap - got, 0);
        if (n < 0) { close(fd); return -8; }
        if (n == 0) break;
        got += (size_t)n;
        if (hdr_end == 0 && got >= 16) {
            for (size_t i = 0; i + 4 <= got; i++) {
                if (buf[i] == '\r' && buf[i+1] == '\n' && buf[i+2] == '\r' && buf[i+3] == '\n') {
                    hdr_end = i + 4;
                    uint8_t saved = buf[i];
                    buf[i] = '\0';
                    if (strcasestr((const char *)buf, "\r\nTransfer-Encoding:")) { close(fd); return -10; }
                    const char *cl = strcasestr((const char *)buf, "\r\nContent-Length:");
                    if (cl) {
                        char *ep = NULL;
                        clen = strtoll(cl + 17, &ep, 10);
                        if (!ep || ep == cl + 17 || clen < 0) { close(fd); return -12; }
                    }
                    buf[i] = saved;
                    break;
                }
            }
        }
        if (hdr_end > 0 && clen >= 0 && got >= hdr_end + (size_t)clen) break;
    }
    close(fd);
    if (got >= cap || got < 16 || hdr_end == 0) return -5;
    if (!(memcmp(buf, "HTTP/1.1 200 ", 13) == 0 || memcmp(buf, "HTTP/1.0 200 ", 13) == 0)) return -6;
    size_t blen = got - hdr_end;
    if (clen >= 0 && (size_t)clen != blen) return -11;
    *body_out = buf + hdr_end;
    *body_len = blen;
    return 0;
}

static int fetch_and_present(NSWindow *win, const char *urlStr, uint8_t *httpBuf, size_t httpCap, size_t cap) {
    const uint8_t *body = NULL;
    size_t blen = 0;
    if (http_get_local(urlStr, httpBuf, httpCap, &body, &blen) != 0 || blen == 0) return -1;
    /* Exclusive per-frame allocation handed directly to CGDataProvider (zero aliasing/UAF AND zero 3.69 MiB CFData copy). */
    uint8_t *frameBuf = (uint8_t *)malloc(cap);
    if (!frameBuf) return -3;
    int64_t n = ab_v18_render_html_rgba(urlStr, (int64_t)strlen(urlStr), (const char *)body, (int64_t)blen,
                                        1280, 720, 0, frameBuf, (int64_t)cap);
    if (n != (int64_t)cap) { free(frameBuf); return -2; }
    if (!gColorSpace) gColorSpace = CGColorSpaceCreateDeviceRGB();
    CGDataProviderRef prov = CGDataProviderCreateWithData(NULL, frameBuf, cap, release_rgba_cb);
    if (!prov) { free(frameBuf); return -3; }
    CGImageRef img = CGImageCreate(1280, 720, 8, 32, 1280 * 4, gColorSpace,
                                   kCGImageAlphaPremultipliedLast | kCGBitmapByteOrder32Big,
                                   prov, NULL, false, kCGRenderingIntentDefault);
    win.contentView.wantsLayer = YES;
    win.contentView.layer.contents = (__bridge id)img;
    [CATransaction flush];
    CGImageRelease(img);
    CGDataProviderRelease(prov);
    return 0;
}

int main(int argc, const char *argv[]) {
    if (argc < 3) return 2;
    @autoreleasepool {
        [NSApplication sharedApplication];
        [NSApp setActivationPolicy:NSApplicationActivationPolicyAccessory];
        NSRect frame = NSMakeRect(0, 0, 1280, 720);
        NSWindow *win = [[NSWindow alloc] initWithContentRect:frame
                                                    styleMask:NSWindowStyleMaskBorderless
                                                      backing:NSBackingStoreBuffered
                                                        defer:NO];
        [win orderBack:nil];
        const char *urlStr = argv[1];
        int warmRuns = atoi(argv[2]);
        size_t cap = 1280 * 720 * 4;
        size_t httpCap = 512 * 1024;
        uint8_t *httpBuf = (uint8_t *)malloc(httpCap);

        uint64_t t0 = mach_absolute_time();
        if (fetch_and_present(win, urlStr, httpBuf, httpCap, cap) != 0) return 3;
        double coldMs = mach_ms(mach_absolute_time() - t0);

        NSMutableArray<NSNumber *> *warms = [NSMutableArray array];
        for (int i = 0; i < warmRuns; i++) {
            uint64_t w0 = mach_absolute_time();
            if (fetch_and_present(win, urlStr, httpBuf, httpCap, cap) != 0) return 4;
            [warms addObject:@(mach_ms(mach_absolute_time() - w0))];
        }
        printf("{\"cold_ms\":%.3f,\"warm_ms\":[", coldMs);
        for (NSUInteger i = 0; i < warms.count; i++) {
            printf("%s%.3f", i ? "," : "", [warms[i] doubleValue]);
        }
        printf("]}\n");
        win.contentView.layer.contents = nil;
        [CATransaction flush];
        if (gColorSpace) CGColorSpaceRelease(gColorSpace);
        free(httpBuf);
    }
    return 0;
}
"""


def _paeth(a: int, b: int, c: int) -> int:
    p = a + b - c
    pa, pb, pc = abs(p - a), abs(p - b), abs(p - c)
    if pa <= pb and pa <= pc:
        return a
    return b if pb <= pc else c


def _png_decode_rgb(png_path: Path):
    """Stdlib PNG decoder (8-bit RGB/RGBA with full scanline unfiltering) returning (width, height, rgb_bytes)."""
    data = png_path.read_bytes()
    if data[:8] != b"\x89PNG\r\n\x1a\n":
        return 0, 0, b""
    pos, w, h, bit_depth, color_type, idat = 8, 0, 0, 0, 0, bytearray()
    while pos + 8 <= len(data):
        ln, ctype = struct.unpack(">I4s", data[pos:pos + 8])
        chunk = data[pos + 8:pos + 8 + ln]
        pos += 12 + ln
        if ctype == b"IHDR" and len(chunk) >= 13:
            w, h, bit_depth, color_type = struct.unpack(">IIBB", chunk[:10])
        elif ctype == b"IDAT":
            idat.extend(chunk)
        elif ctype == b"IEND":
            break
    bpp = 4 if color_type == 6 else (3 if color_type == 2 else 0)
    if w <= 0 or h <= 0 or bit_depth != 8 or bpp == 0:
        return 0, 0, b""
    try:
        raw = zlib.decompress(bytes(idat))
    except zlib.error:
        return 0, 0, b""
    stride = w * bpp
    if len(raw) < h * (stride + 1):
        return 0, 0, b""
    out = bytearray(h * stride)
    prev = bytes(stride)
    idx = 0
    for y in range(h):
        flt = raw[idx]
        idx += 1
        row = bytearray(raw[idx:idx + stride])
        idx += stride
        if flt == 1:
            for i in range(bpp, stride):
                row[i] = (row[i] + row[i - bpp]) & 0xFF
        elif flt == 2:
            for i in range(stride):
                row[i] = (row[i] + prev[i]) & 0xFF
        elif flt == 3:
            for i in range(stride):
                a = row[i - bpp] if i >= bpp else 0
                row[i] = (row[i] + ((a + prev[i]) >> 1)) & 0xFF
        elif flt == 4:
            for i in range(stride):
                a = row[i - bpp] if i >= bpp else 0
                b = prev[i]
                c = prev[i - bpp] if i >= bpp else 0
                row[i] = (row[i] + _paeth(a, b, c)) & 0xFF
        out[y * stride:(y + 1) * stride] = row
        prev = row
    return w, h, bytes(out)


def _count_hero_teal(rgb: bytes, stride_bpp: int) -> int:
    """Count deep emerald-teal hero-card pixels rendered by `aml://home` (0 on 'Starting AlienBrowser...')."""
    n_px = len(rgb) // max(1, stride_bpp)
    st = max(1, n_px // 40000)
    hits = 0
    for idx in range(0, n_px, st):
        o = idx * stride_bpp
        if rgb[o] <= 45 and 70 <= rgb[o + 1] <= 160 and 80 <= rgb[o + 2] <= 170:
            hits += st
    return hits


def _count_ready_mint(rgb: bytes, stride_bpp: int) -> int:
    """Count emerald-mint `.ready` (`#d1fae5`) pixels rendered after lazy JS-DOM setTimeout executes."""
    n_px = len(rgb) // max(1, stride_bpp)
    st = max(1, n_px // 40000)
    hits = 0
    for idx in range(0, n_px, st):
        o = idx * stride_bpp
        if abs(rgb[o] - 209) <= 6 and abs(rgb[o + 1] - 250) <= 6 and abs(rgb[o + 2] - 229) <= 6:
            hits += st
    return hits


def run_safari_sim_smoke(web_dir: Path, out_png: Path, wait_secs: float = 12.0, asset_ver: str = "18.1"):
    # Use two isolated ephemeral HTTP origins (`cold_port` vs `nav_port`) so every request is
    # attributed to its initiating page by origin regardless of timing or missing `Referer` headers.
    cold_srv, cold_port, cold_log = start_fixture_server([], web_dir, phase="cold")
    nav_srv, nav_port, nav_log = start_fixture_server([], web_dir, phase="nav")
    servers_closed = False
    wasm_disk_bytes = (web_dir / "alien_browser_web.wasm").stat().st_size if (web_dir / "alien_browser_web.wasm").exists() else 0
    js_disk_bytes = (web_dir / "alien_browser_js.wasm").stat().st_size if (web_dir / "alien_browser_js.wasm").exists() else 0
    try:
        url = f"http://127.0.0.1:{cold_port}/index.html?v={asset_ver}"
        subprocess.run(["xcrun", "simctl", "openurl", "booted", url], check=True)
        deadline = time.time() + max(wait_secs, 30.0)
        retried = False
        while time.time() < deadline:
            with cold_srv._phase_lock:
                mono_seen = any("/fonts/mono.ttf" in r["path"] for r in cold_log)
                n_cold = len(cold_log)
            if mono_seen:
                break
            if not retried and n_cold == 0 and time.time() > deadline - 20.0:
                retried = True
                subprocess.run(["xcrun", "simctl", "openurl", "booted", url], check=True)
            time.sleep(0.5)
        # Poll simulator screenshot until `aml://home` actually paints its emerald-teal hero card
        # (positively rejecting any pre-paint "Starting AlienBrowser..." capture on cold simulator boot).
        paint_deadline = time.time() + 28.0
        w1 = h1 = home_hero_teal_px = 0
        rgb1 = b""
        while True:
            subprocess.run(["xcrun", "simctl", "io", "booted", "screenshot", str(out_png)], check=True)
            w1, h1, rgb1 = _png_decode_rgb(out_png)
            bpp1 = len(rgb1) // (w1 * h1) if (w1 > 0 and h1 > 0 and len(rgb1) > 0) else 4
            home_hero_teal_px = _count_hero_teal(rgb1, bpp1) if rgb1 else 0
            if home_hero_teal_px >= 250000 or time.time() >= paint_deadline:
                break
            time.sleep(1.5)
        # Keep `cold_srv` running throughout the deep-link nav phase on its separate `nav_port` origin
        # so any late cold fetch (even without `Referer` or arriving during nav) still lands in `cold_log`.
        nav_png = out_png.with_name(out_png.stem + "_nav.png")
        nav_url = f"http://127.0.0.1:{nav_port}/index.html?v={asset_ver}&url=aml%3A%2F%2Fhtml-js-demo"
        nav_open_ok = False
        for _ in range(2):
            r_nav = subprocess.run(["xcrun", "simctl", "openurl", "booted", nav_url], check=False)
            if r_nav.returncode == 0:
                nav_open_ok = True
                break
            time.sleep(2.0)
        ndeadline = time.time() + 30.0
        while nav_open_ok and time.time() < ndeadline:
            with nav_srv._phase_lock:
                js_done = any(
                    r["completed"] and "alien_browser_js.wasm" in r["path"] and r["status"] == 200
                    for r in nav_log
                )
            if js_done:
                break
            time.sleep(0.5)
        nav_paint_deadline = time.time() + 28.0
        w2 = h2 = nav_ready_mint_px = 0
        rgb2 = b""
        while True:
            subprocess.run(["xcrun", "simctl", "io", "booted", "screenshot", str(nav_png)], check=True)
            w2, h2, rgb2 = _png_decode_rgb(nav_png)
            bpp2 = len(rgb2) // (w2 * h2) if (w2 > 0 and h2 > 0 and len(rgb2) > 0) else 4
            nav_ready_mint_px = _count_ready_mint(rgb2, bpp2) if rgb2 else 0
            if nav_ready_mint_px >= 4000 or time.time() >= nav_paint_deadline:
                break
            time.sleep(1.5)
        # Close intake on both origins, terminate idle accepted sockets, and drain active GET handlers
        # before taking the final snapshot; fail verification if either drain expires.
        cold_drained = _close_and_drain_server(cold_srv, timeout_s=5.0)
        nav_drained = _close_and_drain_server(nav_srv, timeout_s=5.0)
        servers_closed = True
        with cold_srv._phase_lock:
            cold_reqs = [dict(r) for r in cold_log]
        with nav_srv._phase_lock:
            nav_reqs = [dict(r) for r in nav_log]
        cold_forbidden = [
            r for r in cold_reqs
            if any(k in r["path"] for k in ("imgdec.wasm", "_js.wasm", "_media.wasm", "reader_ai", "alien_browser.wasm"))
        ]
        cold_errors = [r for r in cold_reqs if (not r["completed"]) or r["status"] not in (200, 204)]
        wasm_200 = [
            r for r in cold_reqs
            if f"/alien_browser_web.wasm?v={asset_ver}" in r["path"]
            and r["completed"]
            and r["status"] == 200
            and wasm_disk_bytes > 0
            and r["bytes_sent"] == wasm_disk_bytes
        ]
        index_200 = [r for r in cold_reqs if f"/index.html?v={asset_ver}" in r["path"] and r["completed"] and r["status"] == 200 and r["bytes_sent"] > 1000]
        font_200 = [r for r in cold_reqs if "/fonts/sans.ttf" in r["path"] and r["completed"] and r["status"] == 200 and r["bytes_sent"] > 1000]
        nav_errors = [r for r in nav_reqs if (not r["completed"]) or r["status"] not in (200, 204)]
        nav_doc_200 = [r for r in nav_reqs if "url=aml%3A%2F%2Fhtml-js-demo" in r["path"] and r["completed"] and r["status"] == 200 and r["bytes_sent"] > 1000]
        nav_js_200 = [
            r for r in nav_reqs
            if "alien_browser_js.wasm" in r["path"]
            and r["completed"]
            and r["status"] == 200
            and js_disk_bytes > 0
            and r["bytes_sent"] == js_disk_bytes
        ]
        bpp = len(rgb1) // (w1 * h1) if (w1 > 0 and h1 > 0 and len(rgb1) > 0) else 4
        npix = min(len(rgb1), len(rgb2)) // max(1, bpp)
        step = max(1, npix // 20000) if npix else 1
        samples = npix // step if npix else 0
        diff_samples = sum(
            1 for i in range(0, samples * step, step)
            if rgb1[i * bpp:i * bpp + 3] != rgb2[i * bpp:i * bpp + 3]
        ) if samples else 0
        nav_diff_ratio = round(diff_samples / samples, 4) if samples else 0.0
        home_ready_mint_px = _count_ready_mint(rgb1, bpp) if rgb1 else 0
        cold_home_rendered_ok = (home_hero_teal_px >= 250000 and home_ready_mint_px < 1000)
        nav_js_ready_ok = (nav_ready_mint_px >= 4000 and home_ready_mint_px < 1000)
        saw_cold_wasm = len(wasm_200) > 0
        saw_index = len(index_200) > 0
        saw_font = len(font_200) > 0
        nav_loaded = nav_open_ok and len(nav_doc_200) > 0 and len(nav_js_200) > 0 and len(nav_errors) == 0
        deep_link_ok = (nav_loaded and nav_js_ready_ok and w1 > 0 and h1 > 0 and w1 == w2 and h1 == h2 and nav_diff_ratio >= 0.05)
        return {
            "url": url,
            "nav_url": nav_url,
            "screenshot": str(out_png),
            "screenshot_bytes": out_png.stat().st_size if out_png.exists() else 0,
            "nav_screenshot": str(nav_png),
            "nav_screenshot_bytes": nav_png.stat().st_size if nav_png.exists() else 0,
            "viewport_px": [w1, h1],
            "nav_rgb_diff_ratio": nav_diff_ratio,
            "home_hero_teal_px": home_hero_teal_px,
            "cold_home_rendered_verified": cold_home_rendered_ok,
            "home_ready_mint_px": home_ready_mint_px,
            "nav_ready_mint_px": nav_ready_mint_px,
            "http_requests": len(cold_reqs),
            "http_errors": cold_errors,
            "requests": cold_reqs,
            "nav_requests": nav_reqs,
            "nav_errors": nav_errors,
            "cold_wasm_module_bytes": wasm_disk_bytes,
            "cold_wasm_http_responses": len(wasm_200),
            "lazy_js_wasm_module_bytes": js_disk_bytes,
            "cold_wasm_loaded": saw_cold_wasm,
            "index_loaded": saw_index,
            "font_loaded": saw_font,
            "nav_open_ok": nav_open_ok,
            "nav_doc_loaded": len(nav_doc_200) > 0,
            "nav_lazy_js_loaded": len(nav_js_200) > 0,
            "nav_js_ready_verified": nav_js_ready_ok,
            "deep_link_js_boot_verified": deep_link_ok,
            "cold_server_drained": cold_drained,
            "nav_server_drained": nav_drained,
            "cold_forbidden_fetches": cold_forbidden,
            "zero_cold_lazy_fetches": saw_cold_wasm and saw_index and saw_font and cold_home_rendered_ok and deep_link_ok and cold_drained and nav_drained and len(cold_errors) == 0 and len(cold_forbidden) == 0,
        }
    finally:
        if not servers_closed:
            _close_and_drain_server(cold_srv, timeout_s=2.0)
            _close_and_drain_server(nav_srv, timeout_s=2.0)


def main():
    ap = argparse.ArgumentParser(description="AlienBrowser V18 Apple Silicon Shootout & Mobile Safari Verifier")
    ap.add_argument("--fixtures", default=str(Path(__file__).with_name("v18_fixtures.json")))
    ap.add_argument("--web-dir", default="")
    ap.add_argument("--alien-obj", default="")
    ap.add_argument("--rounds", type=int, default=12)
    ap.add_argument("--sim-png", default="")
    ap.add_argument("--out-json", default="")
    args = ap.parse_args()

    cfg = load_fixtures(Path(args.fixtures))
    tie_ms = float(cfg["protocol"]["tie_band_ms"])
    res = {
        "version": cfg["version"],
        "host": platform.platform(),
        "machine": platform.machine(),
        "rounds": args.rounds,
        "tie_band_ms": tie_ms,
    }

    if args.sim_png and args.web_dir:
        res["ios_safari_v18_smoke"] = run_safari_sim_smoke(Path(args.web_dir), Path(args.sim_png))

    if platform.system() == "Darwin" and args.alien_obj:
        with tempfile.TemporaryDirectory(prefix="ab_v18_bench_") as td:
            m_path = Path(td) / "wk_bench.m"
            wk_bin = Path(td) / "wk_bench"
            m_path.write_text(WK_HARNESS_M, encoding="utf-8")
            subprocess.run(
                ["clang", "-O2", "-fobjc-arc", "-framework", "Cocoa", "-framework", "WebKit",
                 str(m_path), "-o", str(wk_bin)],
                check=True,
            )
            am_path = Path(td) / "ab_bench.m"
            ab_bin = Path(td) / "ab_bench"
            am_path.write_text(ALIEN_HARNESS_M, encoding="utf-8")
            subprocess.run(
                ["clang", "-O2", "-fobjc-arc", "-framework", "Cocoa", "-framework", "QuartzCore",
                 str(am_path), str(Path(args.alien_obj)), "-lm", "-lpthread", "-o", str(ab_bin)],
                check=True,
            )
            srv, port, _ = start_fixture_server(cfg["fixtures"], None)
            try:
                per_page = {}
                cold_wins = warm_wins = cold_ties = warm_ties = total_pairs = 0
                for fx in cfg["fixtures"]:
                    url = f"http://127.0.0.1:{port}/{fx['id']}.html"
                    ab_c, ab_w, wk_c, wk_w = [], [], [], []
                    for r in range(args.rounds):
                        order = ("AB", "WK") if (r % 2 == 0) else ("WK", "AB")
                        pair_c = {}
                        pair_w = {}
                        for arm in order:
                            bin_p = ab_bin if arm == "AB" else wk_bin
                            t_proc0 = time.perf_counter()
                            out = subprocess.check_output([str(bin_p), url, "1"], text=True).strip()
                            proc_ms = (time.perf_counter() - t_proc0) * 1000.0
                            j = json.loads(out)
                            # Symmetric end-to-end process cold launch + inner warm frame
                            pair_c[arm] = proc_ms
                            pair_w[arm] = j["warm_ms"][0]
                        ab_c.append(pair_c["AB"])
                        wk_c.append(pair_c["WK"])
                        ab_w.append(pair_w["AB"])
                        wk_w.append(pair_w["WK"])
                        total_pairs += 1
                        if pair_c["AB"] + tie_ms < pair_c["WK"]:
                            cold_wins += 1
                        elif abs(pair_c["AB"] - pair_c["WK"]) <= tie_ms:
                            cold_ties += 1
                        if pair_w["AB"] + tie_ms < pair_w["WK"]:
                            warm_wins += 1
                        elif abs(pair_w["AB"] - pair_w["WK"]) <= tie_ms:
                            warm_ties += 1
                    mc_ab, mc_wk = statistics.median(ab_c), statistics.median(wk_c)
                    mw_ab, mw_wk = statistics.median(ab_w), statistics.median(wk_w)
                    per_page[fx["id"]] = {
                        "suite": fx["suite"],
                        "alien_cold_median_ms": round(mc_ab, 3),
                        "webkit_cold_median_ms": round(mc_wk, 3),
                        "cold_speedup": round(mc_wk / max(mc_ab, 0.001), 2),
                        "alien_warm_median_ms": round(mw_ab, 3),
                        "webkit_warm_median_ms": round(mw_wk, 3),
                        "warm_speedup": round(mw_wk / max(mw_ab, 0.001), 2),
                    }
                res["pages"] = per_page
                res["summary"] = {
                    "total_paired_trials": total_pairs,
                    "cold_wins": f"{cold_wins}/{total_pairs}",
                    "cold_ties": cold_ties,
                    "warm_wins": f"{warm_wins}/{total_pairs}",
                    "warm_ties": warm_ties,
                }
            finally:
                srv.shutdown()

    js = json.dumps(res, indent=2)
    if args.out_json:
        Path(args.out_json).write_text(js + "\n", encoding="utf-8")
    print(js)


if __name__ == "__main__":
    main()
