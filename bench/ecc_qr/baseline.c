/* Native benchmark adapters for libfec, Nayuki qrcodegen and quirc. */
#define _POSIX_C_SOURCE 200809L
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include "fec.h"
#include "qrcodegen.h"
#include "quirc.h"

enum { K = 223, N = 255, ECC = N - K, QR_COUNT = 200, QR_PAYLOAD = 7, RS_BYTES = 10 * 1024 * 1024 };

static void check(int ok, const char *what) {
    if (!ok) { fprintf(stderr, "eccqr: %s\n", what); exit(1); }
}
static uint8_t *alloc_bytes(size_t n) {
    uint8_t *p = malloc(n);
    check(p != NULL, "allocation");
    return p;
}
static FILE *open_file(const char *prefix, const char *suffix, const char *mode) {
    char path[4096];
    int n = snprintf(path, sizeof(path), "%s%s", prefix, suffix);
    check(n > 0 && n < (int)sizeof(path), "path length");
    FILE *f = fopen(path, mode);
    check(f != NULL, path);
    return f;
}
static uint8_t *load(const char *prefix, const char *suffix, size_t n) {
    FILE *f = open_file(prefix, suffix, "rb");
    uint8_t *p = alloc_bytes(n);
    check(fread(p, 1, n, f) == n && fgetc(f) == EOF && !ferror(f), "corpus length");
    check(fclose(f) == 0, "close input");
    return p;
}
static void store(const char *prefix, const char *suffix, const uint8_t *p, size_t n) {
    FILE *f = open_file(prefix, suffix, "wb");
    check(fwrite(p, 1, n, f) == n, "write output");
    check(fclose(f) == 0, "close output");
}
static uint64_t now_ns(void) {
    struct timespec t;
    check(clock_gettime(CLOCK_MONOTONIC, &t) == 0, "monotonic clock");
    return (uint64_t)t.tv_sec * 1000000000 + (uint64_t)t.tv_nsec;
}
static int side_for(int i) { return 21 + (i % 40) * 4; }
static size_t matrix_bytes(void) {
    size_t n = 0;
    for (int i = 0; i < QR_COUNT; i++) n += (size_t)side_for(i) * side_for(i);
    return n;
}
static void encode_rs(void *codec, const uint8_t *msg, uint8_t *wire, int blocks) {
    for (int i = 0; i < blocks; i++) {
        uint8_t *w = wire + (size_t)i * N;
        memcpy(w, msg + (size_t)i * K, K);
        encode_rs_char(codec, w, w + K);
    }
}
static void decode_rs(void *codec, uint8_t *wire, uint8_t *msg, int blocks) {
    for (int i = 0; i < blocks; i++) {
        uint8_t *w = wire + (size_t)i * N;
        check(decode_rs_char(codec, w, NULL, 0) == 16, "expected exactly 16 RS corrections");
        memcpy(msg + (size_t)i * K, w, K);
    }
}
static void encode_qr(const uint8_t *msg, uint8_t *matrix) {
    for (int i = 0; i < QR_COUNT; i++) {
        uint8_t in[qrcodegen_BUFFER_LEN_MAX] = {0}, out[qrcodegen_BUFFER_LEN_MAX];
        int v = 1 + i % 40, e = (i + i / 40) % 4, mask = (3 * i + i / 40) % 8;
        memcpy(in, msg + i * QR_PAYLOAD, QR_PAYLOAD);
        check(qrcodegen_encodeBinary(in, QR_PAYLOAD, out, (enum qrcodegen_Ecc)e, v, v,
                                    (enum qrcodegen_Mask)mask, false), "QR encode");
        int n = qrcodegen_getSize(out);
        check(n == side_for(i), "QR dimensions");
        for (int y = 0; y < n; y++)
            for (int x = 0; x < n; x++) *matrix++ = qrcodegen_getModule(out, x, y);
    }
}
static void decode_qr(const uint8_t *matrix, uint8_t *msg) {
    for (int i = 0; i < QR_COUNT; i++) {
        struct quirc_code code = {0};
        struct quirc_data data;
        code.size = side_for(i);
        for (int j = 0; j < code.size * code.size; j++)
            code.cell_bitmap[j / 8] |= (uint8_t)(*matrix++ << (j % 8));
        check(quirc_decode(&code, &data) == QUIRC_SUCCESS && data.payload_len == QR_PAYLOAD, "QR decode");
        memcpy(msg + i * QR_PAYLOAD, data.payload, QR_PAYLOAD);
    }
}
static void prepare(const char *root, void *codec, int blocks) {
    size_t dn = (size_t)blocks * K, wn = (size_t)blocks * N;
    uint8_t *msg = alloc_bytes(dn), *wire = alloc_bytes(wn), *matrix = alloc_bytes(matrix_bytes());
    uint8_t payload[QR_COUNT * QR_PAYLOAD + 1];
    for (int i = 0; i < blocks; i++)
        for (int j = 0; j < K; j++) {
            size_t p = (size_t)i * K + j;
            msg[p] = p >= RS_BYTES ? 0 : (uint8_t)((i + 17 * j) ^ (i >> 8) ^ (j >> 3));
        }
    for (int i = 0; i < QR_COUNT; i++)
        check(snprintf((char *)payload + i * QR_PAYLOAD, QR_PAYLOAD + 1, "q%06d", i) == QR_PAYLOAD, "QR payload");
    encode_rs(codec, msg, wire, blocks);
    store(root, "/rs.msg", msg, dn);
    store(root, "/rs.clean", wire, wn);
    for (int i = 0; i < blocks; i++)
        for (int j = 0; j < 16; j++) wire[(size_t)i * N + j * 13] ^= (uint8_t)((19 * j + i) | 1);
    store(root, "/rs.noisy", wire, wn);
    encode_qr(payload, matrix);
    store(root, "/qr.msg", payload, QR_COUNT * QR_PAYLOAD);
    store(root, "/qr.clean", matrix, matrix_bytes());
    free(matrix); free(wire); free(msg);
}
static void run(const char *root, const char *out, void *codec, int blocks) {
    size_t dn = (size_t)blocks * K, wn = (size_t)blocks * N, qn = matrix_bytes();
    uint8_t *m = load(root, "/rs.msg", dn), *bad = load(root, "/rs.noisy", wn);
    uint8_t *p = load(root, "/qr.msg", QR_COUNT * QR_PAYLOAD), *clean = load(root, "/qr.clean", qn);
    uint8_t *w = alloc_bytes(wn), *mv = alloc_bytes(dn), *q = alloc_bytes(qn), *pv = alloc_bytes(QR_COUNT * QR_PAYLOAD);
    uint64_t t0 = now_ns(); encode_rs(codec, m, w, blocks); uint64_t t1 = now_ns();
    decode_rs(codec, bad, mv, blocks); uint64_t t2 = now_ns();
    encode_qr(p, q); uint64_t t3 = now_ns();
    decode_qr(clean, pv); uint64_t t4 = now_ns();
    store(out, ".rs.enc", w, wn); store(out, ".rs.dec", mv, dn);
    store(out, ".qr.enc", q, qn); store(out, ".qr.dec", pv, QR_COUNT * QR_PAYLOAD);
    printf("%llu %llu %llu %llu\n", (unsigned long long)(t1-t0), (unsigned long long)(t2-t1),
           (unsigned long long)(t3-t2), (unsigned long long)(t4-t3));
    free(pv); free(q); free(mv); free(w); free(clean); free(p); free(bad); free(m);
}
int main(int argc, char **argv) {
    check(argc == 4, "usage: baseline corpus-dir output-prefix|prepare blocks");
    char *end;
    long blocks = strtol(argv[3], &end, 10);
    check(end != argv[3] && !*end && blocks > 0 && blocks <= (RS_BYTES + K - 1) / K, "block count");
    void *codec = init_rs_char(8, 0x11d, 0, 1, ECC, 0);
    check(codec != NULL, "RS codec");
    if (strcmp(argv[2], "prepare") == 0) prepare(argv[1], codec, (int)blocks);
    else run(argv[1], argv[2], codec, (int)blocks);
    free_rs_char(codec);
    return 0;
}
