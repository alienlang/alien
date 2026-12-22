#ifndef ALIEN_ML_RT_RECSYS_E2E_SHARD_H
#define ALIEN_ML_RT_RECSYS_E2E_SHARD_H

/* ALDW shard reader shell (thin C POSIX file I/O wrapper).
 * Header/body validation, count overflow planning, ID unpacking, test-frame
 * generation & output verification live in freestanding Typed Alien-S
 * (rt_recsys_e2e_leaves.aln & ext/ml/kernels/rt_ckpt_e2e_leaves.aln). */
#include <fcntl.h>
#include <float.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <unistd.h>

_Static_assert(sizeof(float) == 4 && FLT_RADIX == 2 && FLT_MANT_DIG == 24 &&
               FLT_MAX_EXP == 128, "ALDW requires binary32 floats");

enum { RS_SHARD_HEADER = 120, RS_SHARD_COLUMNS = 7 };
typedef enum { RS_SHARD_BAD = -1, RS_SHARD_EOF = 0, RS_SHARD_OK = 1 } RsShardResult;
#define RS_SHARD_I32 (UINT32_C(1) << 24)
#define RS_SHARD_MAX_FRAME (UINT64_C(256) * 1024 * 1024)

#ifdef ALIEN_ML_HAVE_W2C_LEAVES
extern int64_t rs_as_shard_check_hdr(const uint8_t *h, int64_t hlen, const uint8_t *params, int64_t plen, uint8_t *out_meta, int64_t mlen);
extern int64_t rs_as_shard_validate_body(const uint8_t *body, int64_t blen, const uint8_t *meta, int64_t mlen, const uint8_t *counts, int64_t clen);
extern int64_t rs_as_shard_unpack_ids(const uint8_t *body, int64_t blen, const uint8_t *meta, int64_t mlen, uint8_t *ids_out, int64_t ilen);
extern int64_t rs_as_shard_build_test_frame(int64_t tc, uint8_t *buf, int64_t blen);
extern int64_t rse_as_shard_plan_counts(const uint8_t *params, int64_t plen, uint8_t *out_counts, int64_t clen);
extern int64_t rse_as_shard_check_test_out(const uint8_t *x, int64_t xl, const uint8_t *ids, int64_t il, const uint8_t *lw, int64_t lwl);
#else
#error "ext/ml/rt_recsys_e2e_shard.h requires -DALIEN_ML_HAVE_W2C_LEAVES + rt_ckpt_e2e_leaves.o + rt_recsys_e2e_leaves.o"
#endif

static inline FILE *rs_shard_open(const char *path) {
    if (!path) return NULL;
    int fd = open(path, O_RDONLY | O_NONBLOCK | O_CLOEXEC);
    struct stat st;
    FILE *f = (fd >= 0 && fstat(fd, &st) == 0 && S_ISREG(st.st_mode)) ? fdopen(fd, "rb") : NULL;
    if (!f && fd >= 0) close(fd);
    return f;
}

static inline RsShardResult rs_shard_next(FILE *f, uint32_t batch, uint32_t dense, uint32_t tables,
                                          uint32_t pool, float *x, uint64_t *ids, float *labels, float *weights) {
    uint64_t pp[6] = { batch, dense, tables, pool, x != NULL, ids != NULL }, cnt[4];
    if (!f || !labels || !weights || !rse_as_shard_plan_counts((const uint8_t *)pp, 48, (uint8_t *)cnt, 32)) return RS_SHARD_BAD;
    struct stat st;
    if (fstat(fileno(f), &st) != 0 || !S_ISREG(st.st_mode)) return RS_SHARD_BAD;
    off_t pos = ftello(f);
    if (pos < 0 || pos > st.st_size) return RS_SHARD_BAD;
    if (pos == st.st_size) return RS_SHARD_EOF;
    unsigned char h[RS_SHARD_HEADER];
    if (fread(h, 1, sizeof(h), f) != sizeof(h)) return RS_SHARD_BAD;
    uint64_t hp[4] = { batch, dense, tables, (uint64_t)(st.st_size - pos) }, meta[10];
    if (!rs_as_shard_check_hdr(h, (int64_t)sizeof(h), (const uint8_t *)hp, 32, (uint8_t *)meta, 80)) return RS_SHARD_BAD;
    size_t len = (size_t)(meta[0] - sizeof(h));
    unsigned char *body = (unsigned char *)malloc(len ? len : 1);
    if (!body) return RS_SHARD_BAD;
    uint64_t vc[3] = { cnt[0], cnt[2], pool };
    bool ok = (fread(body, 1, len, f) == len) &&
              rs_as_shard_validate_body(body, (int64_t)len, (const uint8_t *)meta, 80, (const uint8_t *)vc, 24);
    if (ok) {
        if (cnt[1]) memcpy(x, body, (size_t)(cnt[1] * 4));
        if (cnt[0] && pool) {
            meta[6] = cnt[0]; meta[7] = pool;
            ok = rs_as_shard_unpack_ids(body, (int64_t)len, (const uint8_t *)meta, 80, (uint8_t *)ids, (int64_t)(cnt[0] * pool * 8)) != 0;
        }
        memcpy(labels, body + meta[8], (size_t)(cnt[2] * 4));
        memcpy(weights, body + meta[9], (size_t)(cnt[2] * 4));
    }
    free(body);
    return ok ? RS_SHARD_OK : RS_SHARD_BAD;
}

static inline bool rs_shard_test(const char *dir) {
    if (!dir) return false;
    size_t n = strlen(dir);
    char *path = (n <= SIZE_MAX - 18) ? (char *)malloc(n + 18) : NULL;
    if (!path) return false;
    memcpy(path, dir, n); memcpy(path + n, "/rs-shard-XXXXXX", 17);
    int fd = mkstemp(path);
    if (fd < 0) { free(path); return false; }
    bool ok = close(fd) == 0;
    for (unsigned tc = 0; ok && tc < 13; ++tc) {
        unsigned char data[264];
        int64_t end = rs_as_shard_build_test_frame((int64_t)tc, data, (int64_t)sizeof(data));
        FILE *f = (end > 0) ? fopen(path, "wb") : NULL;
        ok = f && fwrite(data, 1, (size_t)end, f) == (size_t)end && (tc != 0 || fwrite(data, 1, (size_t)end, f) == (size_t)end);
        if (f && fclose(f) != 0) ok = false;
        if (!ok || !(f = rs_shard_open(path))) { ok = false; break; }
        float x[4], lw[12]; uint64_t ids[8];
        RsShardResult got = rs_shard_next(f, 2, 2, 2, 2, x, ids, lw, lw + 6);
        ok = got == (tc < 2 ? RS_SHARD_OK : RS_SHARD_BAD);
        if (got == RS_SHARD_OK && ok) {
            ok = rse_as_shard_check_test_out((const uint8_t *)x, sizeof(x), (const uint8_t *)ids, sizeof(ids), (const uint8_t *)lw, sizeof(lw)) != 0;
            if (ok && tc == 0) ok = rs_shard_next(f, 2, 2, 2, 2, x, ids, lw, lw + 6) == RS_SHARD_OK;
            if (ok) ok = rs_shard_next(f, 2, 2, 2, 2, x, ids, lw, lw + 6) == RS_SHARD_EOF;
        }
        if (fclose(f) != 0) ok = false;
    }
    FILE *nr = rs_shard_open(dir); if (nr) { fclose(nr); ok = false; }
    if (unlink(path) != 0) ok = false;
    free(path);
    return ok;
}
#endif
