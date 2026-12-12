/*
 * bench/os_net/baselines/c_lsqpack_bench.c -- Compiled C11 -O3 -march=native HTTP/3 QPACK comparator (ls-qpack).
 *
 * Performs the exact same Suite 2 work as alien_os_net_bench_bin.aln (h3_qpack_16k):
 *   1. Static-only QPACK encode 4 pseudo-headers + 12 request headers via ls-qpack,
 *   2. Static-only QPACK decode all 16 headers via lsqpack_dec_header_in, asserting 16 headers decoded,
 *   3. Encode RFC 9114 HTTP/3 DATA frame (VLQ type || VLQ len || 16 KiB payload) and decode it back.
 */
#define _GNU_SOURCE
#include <assert.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

#include "lsqpack.h"
#include "lsxpack_header.h"

#define WARMUP_ITERS 200
#define MEAS_ITERS   2000
#define DATA_BYTES   16384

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

static const hdr_t REQ_HDRS[16] = {
    {":method", 7, "GET", 3},
    {":scheme", 7, "https", 5},
    {":authority", 10, "api.lan", 7},
    {":path", 5, "/v1/items", 9},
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

typedef struct {
    struct lsxpack_header xhdr;
    char buf[512];
    int decoded;
} dec_ctx_t;

static void dhi_unblocked(void *hblock_ctx) {
    (void)hblock_ctx;
}

static struct lsxpack_header *dhi_prepare_decode(void *hblock_ctx,
                                                 struct lsxpack_header *xhdr,
                                                 size_t space) {
    dec_ctx_t *ctx = (dec_ctx_t *)hblock_ctx;
    if (space > sizeof(ctx->buf)) return NULL;
    if (xhdr == NULL) {
        xhdr = &ctx->xhdr;
        lsxpack_header_prepare_decode(xhdr, ctx->buf, 0, sizeof(ctx->buf));
    } else {
        assert(space <= sizeof(ctx->buf));
        if (space > sizeof(ctx->buf)) return NULL;
        xhdr->buf = ctx->buf;
        xhdr->val_len = (lsxpack_strlen_t)space;
    }
    return xhdr;
}

static int dhi_process_header(void *hblock_ctx, struct lsxpack_header *xhdr) {
    dec_ctx_t *ctx = (dec_ctx_t *)hblock_ctx;
    if (xhdr->name_len == 0) return -1;
    ctx->decoded++;
    return 0;
}

static const struct lsqpack_dec_hset_if HSET_IF = {
    .dhi_unblocked = dhi_unblocked,
    .dhi_prepare_decode = dhi_prepare_decode,
    .dhi_process_header = dhi_process_header,
};

static size_t vlq_encode(uint8_t *out, uint64_t v) {
    if (v <= 63) {
        out[0] = (uint8_t)v;
        return 1;
    }
    if (v <= 16383) {
        out[0] = (uint8_t)(0x40 | ((v >> 8) & 0x3f));
        out[1] = (uint8_t)(v & 0xff);
        return 2;
    }
    out[0] = (uint8_t)(0x80 | ((v >> 24) & 0x3f));
    out[1] = (uint8_t)((v >> 16) & 0xff);
    out[2] = (uint8_t)((v >> 8) & 0xff);
    out[3] = (uint8_t)(v & 0xff);
    return 4;
}

static size_t vlq_decode(const uint8_t *in, size_t len, uint64_t *val) {
    if (len == 0) return 0;
    uint8_t tag = in[0] >> 6;
    uint64_t v = in[0] & 0x3f;
    if (tag == 0) { *val = v; return 1; }
    if (tag == 1 && len >= 2) { *val = (v << 8) | in[1]; return 2; }
    if (tag == 2 && len >= 4) {
        *val = (v << 24) | ((uint64_t)in[1] << 16) | ((uint64_t)in[2] << 8) | in[3];
        return 4;
    }
    return 0;
}

static int run_step(struct lsqpack_enc *enc, struct lsqpack_dec *dec,
                    const struct lsxpack_header *in_hdrs,
                    const uint8_t *data16k, uint8_t *hbuf, size_t hbuf_cap,
                    uint8_t *fbuf, uint8_t *out16k, uint64_t stream_id) {
    size_t pfx_max = lsqpack_enc_header_block_prefix_size(enc);
    if (lsqpack_enc_start_header(enc, stream_id, 0) != 0) return -1;

    uint8_t enc_stream_buf[64];
    size_t h_off = pfx_max;
    for (int i = 0; i < 16; i++) {
        size_t esz = sizeof(enc_stream_buf);
        size_t hsz = hbuf_cap - h_off;
        enum lsqpack_enc_status st = lsqpack_enc_encode(
            enc, enc_stream_buf, &esz, hbuf + h_off, &hsz, &in_hdrs[i], 0);
        if (st != LQES_OK) return -2;
        h_off += hsz;
    }
    ssize_t pfx_len = lsqpack_enc_end_header(enc, hbuf, pfx_max, NULL);
    if (pfx_len <= 0) return -3;
    const uint8_t *blk = hbuf;
    size_t blk_len = (size_t)pfx_len + (h_off - pfx_max);
    if ((size_t)pfx_len != pfx_max) {
        memmove(hbuf + pfx_len, hbuf + pfx_max, h_off - pfx_max);
    }

    dec_ctx_t dctx;
    dctx.decoded = 0;
    const unsigned char *p = blk;
    unsigned char dec_stream_buf[64];
    size_t dsz = sizeof(dec_stream_buf);
    enum lsqpack_read_header_status rst = lsqpack_dec_header_in(
        dec, &dctx, stream_id, blk_len, &p, blk_len, dec_stream_buf, &dsz);
    if (rst != LQRHS_DONE || dctx.decoded != 16) return -4;

    /* Encode RFC 9114 HTTP/3 DATA frame (VLQ type 0 || VLQ len 16384 || payload) */
    size_t off = vlq_encode(fbuf, 0);
    off += vlq_encode(fbuf + off, DATA_BYTES);
    memcpy(fbuf + off, data16k, DATA_BYTES);
    size_t flen_total = off + DATA_BYTES;

    /* Decode VLQ frame type + VLQ length + extract payload */
    uint64_t ft = 99, fl = 0;
    size_t n1 = vlq_decode(fbuf, flen_total, &ft);
    size_t n2 = vlq_decode(fbuf + n1, flen_total - n1, &fl);
    if (n1 == 0 || n2 == 0 || ft != 0 || fl != DATA_BYTES) return -5;
    memcpy(out16k, fbuf + n1 + n2, (size_t)fl);
    __asm__ volatile("" : : "r"(out16k) : "memory");
    return dctx.decoded + (int)fl + (int)(out16k[0] ^ out16k[DATA_BYTES - 1]);
}

int main(void) {
    struct lsqpack_enc enc;
    struct lsqpack_dec dec;
    if (lsqpack_enc_init(&enc, NULL, 0, 0, 0, 0, NULL, NULL) != 0) {
        fprintf(stderr, "c_lsqpack_bench: enc_init failed\n");
        return 1;
    }
    lsqpack_dec_init(&dec, NULL, 0, 0, &HSET_IF, 0);

    char kv_storage[16][128];
    struct lsxpack_header in_hdrs[16];
    for (int i = 0; i < 16; i++) {
        memcpy(kv_storage[i], REQ_HDRS[i].name, REQ_HDRS[i].name_len);
        memcpy(kv_storage[i] + REQ_HDRS[i].name_len, REQ_HDRS[i].val, REQ_HDRS[i].val_len);
        lsxpack_header_set_offset2(&in_hdrs[i], kv_storage[i],
                                   0, REQ_HDRS[i].name_len,
                                   REQ_HDRS[i].name_len, REQ_HDRS[i].val_len);
    }

    uint8_t data16k[DATA_BYTES];
    uint8_t out16k[DATA_BYTES];
    uint8_t fbuf[16 + DATA_BYTES];
    uint8_t hbuf[4096];
    for (int i = 0; i < DATA_BYTES; i++) {
        data16k[i] = (uint8_t)((i * 31 + 7) & 255);
    }

    volatile int sink = 0;
    uint64_t sid = 0;
    for (int i = 0; i < WARMUP_ITERS; i++, sid += 4) {
        int r = run_step(&enc, &dec, in_hdrs, data16k, hbuf, sizeof(hbuf), fbuf, out16k, sid);
        if (r <= 0) {
            fprintf(stderr, "c_lsqpack_bench: warmup step failed (%d)\n", r);
            return 1;
        }
        sink += r;
    }

    uint64_t samples[MEAS_ITERS];
    uint64_t t_start = now_ns();
    for (int i = 0; i < MEAS_ITERS; i++, sid += 4) {
        uint64_t t0 = now_ns();
        int r = run_step(&enc, &dec, in_hdrs, data16k, hbuf, sizeof(hbuf), fbuf, out16k, sid);
        uint64_t dt = now_ns() - t0;
        if (r <= 0) {
            fprintf(stderr, "c_lsqpack_bench: measured step failed (%d)\n", r);
            return 1;
        }
        sink += r;
        samples[i] = dt;
    }
    uint64_t total_ns = now_ns() - t_start;
    (void)sink;

    lsqpack_enc_cleanup(&enc);
    lsqpack_dec_cleanup(&dec);

    qsort(samples, MEAS_ITERS, sizeof(uint64_t), cmp_u64);
    double p50_us = (double)samples[(MEAS_ITERS * 50) / 100] / 1000.0;
    double p95_us = (double)samples[(MEAS_ITERS * 95) / 100] / 1000.0;
    double p99_us = (double)samples[(MEAS_ITERS * 99) / 100] / 1000.0;
    double tot_s = (double)total_ns / 1e9;
    if (tot_s < 1e-7) tot_s = 1e-7;
    double ops = (double)MEAS_ITERS / tot_s;
    double mib = ((double)MEAS_ITERS * (double)DATA_BYTES) / (1048576.0 * tot_s);

    printf("{\"h3_qpack_16k\":{\"iters\":%d,\"ok_iters\":%d,"
           "\"p50_us\":%.3f,\"p95_us\":%.3f,\"p99_us\":%.3f,"
           "\"ops_per_sec\":%.3f,\"mib_per_sec\":%.3f}}\n",
           MEAS_ITERS, MEAS_ITERS, p50_us, p95_us, p99_us, ops, mib);
    return 0;
}
