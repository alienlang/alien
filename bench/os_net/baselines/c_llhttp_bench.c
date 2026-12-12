/*
 * bench/os_net/baselines/c_llhttp_bench.c -- Compiled C11 -O3 -march=native HTTP/1.1 comparator (llhttp).
 *
 * Standalone zero-alloc callback+span HTTP/1.1 comparator (no GC immutable header map/list
 * allocation and no request-side RFC 9110 token/value validation):
 *   1. Builds the exact same 12-header HTTP/1.1 wire request as os-net-http1-codec-build-request
 *      (including Host, Connection: close, and Accept-Encoding: identity),
 *   2. Parses the 12-header HTTP/1.1 response + 42-byte JSON body via llhttp, extracting all 12
 *      (name, value) spans into an array and capturing the body span,
 *   3. Asserts HPE_OK, status == 200, header_count == 12, non-empty spans, and body_len == 42.
 */
#define _GNU_SOURCE
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

#include "llhttp.h"

#define WARMUP_ITERS 200
#define MEAS_ITERS   2000

static inline uint64_t now_ns(void) {
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return (uint64_t)ts.tv_sec * 1000000000ULL + (uint64_t)ts.tv_nsec;
}

static int cmp_u64(const void *a, const void *b) {
    uint64_t va = *(const uint64_t *)a;
    uint64_t vb = *(const uint64_t *)b;
    return (va < vb) ? -1 : (va > vb ? 1 : 0);
}

typedef struct {
    const char *name;
    size_t name_len;
    const char *val;
    size_t val_len;
} hdr_t;

static const hdr_t REQ_HDRS[12] = {
    {"accept", 6, "application/json", 16},
    {"accept-language", 15, "en-US,en;q=0.9", 14},
    {"cache-control", 13, "no-store", 8},
    {"user-agent", 10, "AlienBench/3.0", 14},
    {"x-request-id", 12, "req-0001-abcdef-987654", 22},
    {"x-client-version", 16, "3.0.0", 5},
    {"x-trace-span", 12, "4bf92f3577b34da6a3ce929d0e0e4736", 32},
    {"x-feature-flags", 15, "h2,h3,tls13,pqc", 15},
    {"x-tenant-zone", 13, "lan-01", 6},
    {"x-correlation", 13, "corr-12345678", 13},
    {"x-content-digest", 16, "sha256-0123456789abcdef", 23},
    {"x-bench-suite", 13, "os-net-v3-suite2", 16},
};

static const char RAW_RESP[] =
    "HTTP/1.1 200 OK\r\n"
    "Content-Type: application/json\r\n"
    "Content-Length: 42\r\n"
    "Cache-Control: no-store\r\n"
    "Date: Thu, 10 Dec 2026 12:00:00 GMT\r\n"
    "Server: AlienBench/3.0\r\n"
    "X-Request-Id: req-0001-abcdef-987654\r\n"
    "X-RateLimit-Limit: 1000\r\n"
    "X-RateLimit-Remaining: 999\r\n"
    "X-Content-Type-Options: nosniff\r\n"
    "Vary: Accept-Encoding\r\n"
    "ETag: \"v3-0123456789\"\r\n"
    "Connection: keep-alive\r\n\r\n"
    "{\"status\":\"ok\",\"suite\":\"os_net_v3\",\"v\":3}\n";

typedef struct {
    hdr_t hdrs[16];
    int hdr_count;
    const char *body_ptr;
    size_t body_len;
    int complete;
} parse_ctx_t;

static int on_header_field(llhttp_t *p, const char *at, size_t len) {
    parse_ctx_t *ctx = (parse_ctx_t *)p->data;
    if (ctx->hdr_count < 16) {
        hdr_t *h = &ctx->hdrs[ctx->hdr_count];
        if (h->name == NULL) h->name = at;
        h->name_len += len;
    }
    return 0;
}

static int on_header_value(llhttp_t *p, const char *at, size_t len) {
    parse_ctx_t *ctx = (parse_ctx_t *)p->data;
    if (ctx->hdr_count < 16) {
        hdr_t *h = &ctx->hdrs[ctx->hdr_count];
        if (h->val == NULL) h->val = at;
        h->val_len += len;
    }
    return 0;
}

static int on_header_value_complete(llhttp_t *p) {
    ((parse_ctx_t *)p->data)->hdr_count++;
    return 0;
}

static int on_body(llhttp_t *p, const char *at, size_t len) {
    parse_ctx_t *ctx = (parse_ctx_t *)p->data;
    if (ctx->body_ptr == NULL) ctx->body_ptr = at;
    ctx->body_len += len;
    return 0;
}

static int on_message_complete(llhttp_t *p) {
    ((parse_ctx_t *)p->data)->complete = 1;
    return 0;
}

static size_t build_http1_request(char *out, size_t cap) {
    static const char req_line[] =
        "GET /v1/items?limit=20&offset=0 HTTP/1.1\r\n"
        "Host: api.lan\r\n"
        "Connection: close\r\n"
        "Accept-Encoding: identity\r\n";
    size_t off = sizeof(req_line) - 1;
    if (off >= cap) return 0;
    memcpy(out, req_line, off);
    for (int i = 0; i < 12; i++) {
        size_t need = REQ_HDRS[i].name_len + 2 + REQ_HDRS[i].val_len + 2;
        if (off + need + 2 > cap) return 0;
        memcpy(out + off, REQ_HDRS[i].name, REQ_HDRS[i].name_len);
        off += REQ_HDRS[i].name_len;
        out[off++] = ':';
        out[off++] = ' ';
        memcpy(out + off, REQ_HDRS[i].val, REQ_HDRS[i].val_len);
        off += REQ_HDRS[i].val_len;
        out[off++] = '\r';
        out[off++] = '\n';
    }
    out[off++] = '\r';
    out[off++] = '\n';
    return off;
}

static int run_step(const llhttp_settings_t *settings, char *req_buf, size_t req_cap) {
    size_t n1 = build_http1_request(req_buf, req_cap);
    if (n1 == 0) return -1;

    llhttp_t parser;
    parse_ctx_t ctx;
    memset(&ctx, 0, sizeof(ctx));
    llhttp_init(&parser, HTTP_RESPONSE, settings);
    parser.data = &ctx;

    enum llhttp_errno err = llhttp_execute(&parser, RAW_RESP, sizeof(RAW_RESP) - 1);
    if (err != HPE_OK) return -2;
    if (parser.status_code != 200 || ctx.hdr_count != 12 || ctx.body_len != 42 ||
        ctx.body_ptr == NULL || !ctx.complete) {
        return -3;
    }
    size_t span_bytes = 0;
    for (int i = 0; i < ctx.hdr_count; i++) {
        if (ctx.hdrs[i].name == NULL || ctx.hdrs[i].name_len == 0 ||
            ctx.hdrs[i].val == NULL || ctx.hdrs[i].val_len == 0) {
            return -4;
        }
        span_bytes += ctx.hdrs[i].name_len + ctx.hdrs[i].val_len;
    }
    return (int)(n1 + ctx.body_len + span_bytes);
}

int main(void) {
    llhttp_settings_t settings;
    llhttp_settings_init(&settings);
    settings.on_header_field = on_header_field;
    settings.on_header_value = on_header_value;
    settings.on_header_value_complete = on_header_value_complete;
    settings.on_body = on_body;
    settings.on_message_complete = on_message_complete;

    char req_buf[4096];
    volatile int sink = 0;

    for (int i = 0; i < WARMUP_ITERS; i++) {
        int r = run_step(&settings, req_buf, sizeof(req_buf));
        if (r <= 0) {
            fprintf(stderr, "c_llhttp_bench: warmup step failed (%d)\n", r);
            return 1;
        }
        sink += r;
    }

    uint64_t samples[MEAS_ITERS];
    uint64_t t_start = now_ns();
    for (int i = 0; i < MEAS_ITERS; i++) {
        uint64_t t0 = now_ns();
        int r = run_step(&settings, req_buf, sizeof(req_buf));
        uint64_t dt = now_ns() - t0;
        if (r <= 0) {
            fprintf(stderr, "c_llhttp_bench: measured step failed (%d)\n", r);
            return 1;
        }
        sink += r;
        samples[i] = dt;
    }
    uint64_t total_ns = now_ns() - t_start;
    (void)sink;

    qsort(samples, MEAS_ITERS, sizeof(uint64_t), cmp_u64);
    double p50_us = (double)samples[(MEAS_ITERS * 50) / 100] / 1000.0;
    double p95_us = (double)samples[(MEAS_ITERS * 95) / 100] / 1000.0;
    double p99_us = (double)samples[(MEAS_ITERS * 99) / 100] / 1000.0;
    double tot_s = (double)total_ns / 1e9;
    if (tot_s < 1e-7) tot_s = 1e-7;
    double ops = (double)MEAS_ITERS / tot_s;

    printf("{\"http1_12hdr\":{\"iters\":%d,\"ok_iters\":%d,"
           "\"p50_us\":%.3f,\"p95_us\":%.3f,\"p99_us\":%.3f,\"ops_per_sec\":%.3f}}\n",
           MEAS_ITERS, MEAS_ITERS, p50_us, p95_us, p99_us, ops);
    return 0;
}
