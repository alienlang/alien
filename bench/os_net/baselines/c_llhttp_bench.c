/*
 * bench/os_net/baselines/c_llhttp_bench.c -- Compiled C11 -O3 -march=native HTTP/1.1 parser comparator (llhttp).
 *
 * Apples-to-apples zero-alloc HTTP/1.1 response span parser benchmark (matching llhttp's parser-only scope):
 *   1. Parses the 12-header HTTP/1.1 response + 42-byte JSON body via llhttp_execute, extracting all 12
 *      (name, value) spans into a stack array and capturing the body span,
 *   2. Asserts HPE_OK, status == 200, header_count == 12, non-empty spans, and body_len == 42,
 *   3. Emits JSON with `http1_parse_12hdr` (ranked apples-to-apples vs `alien_os_net_http1_span_parse`).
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
    if (clock_gettime(CLOCK_MONOTONIC, &ts) != 0) {
        perror("clock_gettime");
        exit(2);
    }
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
    int in_field;
    const char *body_ptr;
    size_t body_len;
    int complete;
} parse_ctx_t;

static int on_header_field(llhttp_t *p, const char *at, size_t len) {
    parse_ctx_t *ctx = (parse_ctx_t *)p->data;
    if (ctx->hdr_count < 16) {
        hdr_t *h = &ctx->hdrs[ctx->hdr_count];
        if (ctx->in_field == 0) {
            h->name = at;
            h->name_len = len;
            h->val = NULL;
            h->val_len = 0;
            ctx->in_field = 1;
        } else {
            h->name_len += len;
        }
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
    parse_ctx_t *ctx = (parse_ctx_t *)p->data;
    ctx->hdr_count++;
    ctx->in_field = 0;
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

static int run_parse_step(llhttp_t *parser, parse_ctx_t *ctx) {
    ctx->hdr_count = 0;
    ctx->in_field = 0;
    ctx->body_ptr = NULL;
    ctx->body_len = 0;
    ctx->complete = 0;
    llhttp_reset(parser);

    enum llhttp_errno err = llhttp_execute(parser, RAW_RESP, sizeof(RAW_RESP) - 1);
    if (err != HPE_OK) return -2;
    if (parser->status_code != 200 || ctx->hdr_count != 12 || ctx->body_len != 42 ||
        ctx->body_ptr == NULL || !ctx->complete) {
        return -3;
    }
    size_t span_bytes = 0;
    for (int i = 0; i < ctx->hdr_count; i++) {
        if (ctx->hdrs[i].name == NULL || ctx->hdrs[i].name_len == 0 ||
            ctx->hdrs[i].val == NULL || ctx->hdrs[i].val_len == 0) {
            return -4;
        }
        span_bytes += ctx->hdrs[i].name_len + ctx->hdrs[i].val_len;
    }
    return (int)(ctx->body_len + span_bytes);
}

int main(void) {
    llhttp_settings_t settings;
    llhttp_settings_init(&settings);
    settings.on_header_field = on_header_field;
    settings.on_header_value = on_header_value;
    settings.on_header_value_complete = on_header_value_complete;
    settings.on_body = on_body;
    settings.on_message_complete = on_message_complete;

    llhttp_t parser;
    parse_ctx_t ctx;
    memset(&ctx, 0, sizeof(ctx));
    llhttp_init(&parser, HTTP_RESPONSE, &settings);
    parser.data = &ctx;

    volatile int sink = 0;

    /* Symmetric 30 ms CPU P-state governor warmup so both comparators measure at steady-state turbo. */
    uint64_t pstate_end = now_ns() + 30000000ULL;
    while (now_ns() < pstate_end) {
        sink += 1;
    }

    for (int i = 0; i < WARMUP_ITERS; i++) {
        int r = run_parse_step(&parser, &ctx);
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
        int r = run_parse_step(&parser, &ctx);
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

    printf("{\"http1_parse_12hdr\":{\"iters\":%d,\"ok_iters\":%d,"
           "\"p50_us\":%.3f,\"p95_us\":%.3f,\"p99_us\":%.3f,\"ops_per_sec\":%.3f}}\n",
           MEAS_ITERS, MEAS_ITERS, p50_us, p95_us, p99_us, ops);
    return 0;
}
