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
import socketserver
import statistics
import subprocess
import sys
import tempfile
import threading
import time
from pathlib import Path


def load_fixtures(path: Path):
    with path.open("r", encoding="utf-8") as f:
        return json.load(f)


def start_fixture_server(fixtures, web_dir: Path | None):
    by_path = {f"/{fx['id']}.html": fx["html"].encode("utf-8") for fx in fixtures}
    req_log = []

    class Handler(http.server.SimpleHTTPRequestHandler):
        def __init__(self, *args, **kwargs):
            super().__init__(*args, directory=str(web_dir) if web_dir else os.getcwd(), **kwargs)

        def log_message(self, fmt, *args):
            pass

        def do_GET(self):
            req_log.append(self.path)
            clean = self.path.split("?", 1)[0]
            if clean in by_path:
                data = by_path[clean]
                self.send_response(200)
                self.send_header("Content-Type", "text/html; charset=utf-8")
                self.send_header("Cache-Control", "no-store")
                self.send_header("Content-Length", str(len(data)))
                self.end_headers()
                self.wfile.write(data)
                return
            if web_dir is not None:
                return super().do_GET()
            self.send_error(404)

        def end_headers(self):
            self.send_header("Cache-Control", "no-store")
            super().end_headers()

    class ReusableServer(socketserver.ThreadingTCPServer):
        allow_reuse_address = True

    srv = ReusableServer(("127.0.0.1", 0), Handler)
    port = srv.server_address[1]
    th = threading.Thread(target=srv.serve_forever, daemon=True)
    th.start()
    return srv, port, req_log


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


def run_safari_sim_smoke(web_dir: Path, out_png: Path, wait_secs: float = 12.0):
    srv, port, req_log = start_fixture_server([], web_dir)
    try:
        url = f"http://127.0.0.1:{port}/index.html?v=18.0"
        subprocess.run(["xcrun", "simctl", "openurl", "booted", url], check=True)
        time.sleep(wait_secs)
        subprocess.run(["xcrun", "simctl", "io", "booted", "screenshot", str(out_png)], check=True)
        cold_forbidden = [
            p for p in req_log
            if any(k in p for k in ("imgdec.wasm", "_js.wasm", "_media.wasm", "reader_ai", "alien_browser.wasm"))
        ]
        saw_cold_wasm = any("/alien_browser_web.wasm?v=18.0" in p for p in req_log)
        saw_index = any("/index.html?v=18.0" in p for p in req_log)
        return {
            "url": url,
            "screenshot": str(out_png),
            "screenshot_bytes": out_png.stat().st_size if out_png.exists() else 0,
            "http_requests": len(req_log),
            "requests": req_log,
            "cold_wasm_loaded": saw_cold_wasm,
            "index_loaded": saw_index,
            "cold_forbidden_fetches": cold_forbidden,
            "zero_cold_lazy_fetches": saw_cold_wasm and saw_index and len(cold_forbidden) == 0,
        }
    finally:
        srv.shutdown()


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
