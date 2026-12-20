#ifndef ALIEN_ML_RT_RECSYS_E2E_SHARD_H
#define ALIEN_ML_RT_RECSYS_E2E_SHARD_H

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

/* Freestanding Typed Alien-S ALDW header/body validator, unpacker & test-frame builder (rt_recsys_e2e_leaves.aln). */
extern int64_t rs_as_shard_check_hdr(const uint8_t *h, int64_t hlen, const uint8_t *params, int64_t plen,
                                     uint8_t *out_meta, int64_t mlen);
extern int64_t rs_as_shard_validate_body(const uint8_t *body, int64_t blen, const uint8_t *meta, int64_t mlen,
                                         const uint8_t *counts, int64_t clen);
extern int64_t rs_as_shard_unpack_ids(const uint8_t *body, int64_t blen, const uint8_t *meta, int64_t mlen,
                                      uint8_t *ids_out, int64_t ilen);
extern int64_t rs_as_shard_build_test_frame(int64_t tc, uint8_t *buf, int64_t blen);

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
    uint64_t cells = (uint64_t)batch * tables, features = (uint64_t)batch * dense, tasks = (uint64_t)batch * 3;
    if (!f || !batch || !labels || !weights || (features && !x) || (cells && pool && !ids) ||
        features > SIZE_MAX / sizeof(*x) || tasks > SIZE_MAX / sizeof(*labels) ||
        (pool && cells > SIZE_MAX / sizeof(*ids) / pool)) return RS_SHARD_BAD;
    struct stat st;
    if (fstat(fileno(f), &st) != 0 || !S_ISREG(st.st_mode)) return RS_SHARD_BAD;
    off_t pos = ftello(f);
    if (pos < 0 || pos > st.st_size) return RS_SHARD_BAD;
    if (pos == st.st_size) return RS_SHARD_EOF;
    unsigned char h[RS_SHARD_HEADER];
    if (fread(h, 1, sizeof(h), f) != sizeof(h)) return RS_SHARD_BAD;
    uint64_t params[4] = { batch, dense, tables, (uint64_t)(st.st_size - pos) }, meta[10];
    if (!rs_as_shard_check_hdr(h, (int64_t)sizeof(h), (const uint8_t *)params, (int64_t)sizeof(params),
                               (uint8_t *)meta, (int64_t)sizeof(meta))) return RS_SHARD_BAD;
    size_t len = (size_t)(meta[0] - sizeof(h));
    unsigned char *body = (unsigned char *)malloc(len ? len : 1);
    if (!body) return RS_SHARD_BAD;
    uint64_t counts[3] = { cells, tasks, pool };
    bool ok = (fread(body, 1, len, f) == len) &&
              rs_as_shard_validate_body(body, (int64_t)len, (const uint8_t *)meta, (int64_t)sizeof(meta),
                                        (const uint8_t *)counts, (int64_t)sizeof(counts));
    if (ok) {
        if (features) memcpy(x, body, (size_t)(features * 4));
        if (cells && pool) {
            meta[6] = cells; meta[7] = pool;
            ok = rs_as_shard_unpack_ids(body, (int64_t)len, (const uint8_t *)meta, (int64_t)sizeof(meta),
                                        (uint8_t *)ids, (int64_t)(cells * pool * 8)) != 0;
        }
        memcpy(labels, body + meta[8], (size_t)(tasks * 4));
        memcpy(weights, body + meta[9], (size_t)(tasks * 4));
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
    const uint32_t dbits[] = {0x3f800000, 0x40000000, 0x40400000, 0x7fc00000};
    const uint64_t exp[] = {11, UINT64_MAX - 1, UINT64_MAX, UINT64_MAX, 23, UINT64_MAX, 24, UINT64_MAX};
    const float ey[] = {0, 0.5f, 6, 0, 0, 0};
    for (unsigned tc = 0; ok && tc < 13; ++tc) {
        unsigned char data[264];
        int64_t end = rs_as_shard_build_test_frame((int64_t)tc, data, (int64_t)sizeof(data));
        FILE *f = (end > 0) ? fopen(path, "wb") : NULL;
        ok = f && fwrite(data, 1, (size_t)end, f) == (size_t)end && (tc != 0 || fwrite(data, 1, (size_t)end, f) == (size_t)end);
        if (f && fclose(f) != 0) ok = false;
        if (!ok || !(f = rs_shard_open(path))) { ok = false; break; }
        float x[4], labels[6], weights[6]; uint64_t ids[8];
        RsShardResult got = rs_shard_next(f, 2, 2, 2, 2, x, ids, labels, weights);
        ok = got == (tc < 2 ? RS_SHARD_OK : RS_SHARD_BAD);
        if (got == RS_SHARD_OK && ok) {
            ok = !memcmp(x, dbits, sizeof(x)) && !memcmp(ids, exp, sizeof(ids)) && !memcmp(labels, ey, sizeof(ey));
            for (unsigned i = 0; i < 6; ++i) ok = ok && weights[i] == 1.0f;
            if (ok && tc == 0) ok = rs_shard_next(f, 2, 2, 2, 2, x, ids, labels, weights) == RS_SHARD_OK;
            if (ok) ok = rs_shard_next(f, 2, 2, 2, 2, x, ids, labels, weights) == RS_SHARD_EOF;
        }
        if (fclose(f) != 0) ok = false;
    }
    FILE *nr = rs_shard_open(dir); if (nr) { fclose(nr); ok = false; }
    if (unlink(path) != 0) ok = false;
    free(path);
    return ok;
}
#endif
