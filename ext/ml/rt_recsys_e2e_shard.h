#ifndef ALIEN_ML_RT_RECSYS_E2E_SHARD_H
#define ALIEN_ML_RT_RECSYS_E2E_SHARD_H

/* ALDW shard reader shell (thin C POSIX file I/O wrapper).
 * Header/body validation, count overflow planning, ID unpacking, test-frame
 * generation & output verification live in freestanding Typed Alien-S
 * (rt_recsys_e2e_leaves.aln & ext/ml/kernels/rt_ckpt_e2e_leaves.aln). */
#include <float.h>
#include "rt_recsys_e2e_config.h"

_Static_assert(sizeof(float) == 4 && FLT_RADIX == 2 && FLT_MANT_DIG == 24 &&
               FLT_MAX_EXP == 128, "ALDW requires binary32 floats");

enum { RS_SHARD_HEADER = 120 };
typedef enum { RS_SHARD_BAD = -1, RS_SHARD_EOF = 0, RS_SHARD_OK = 1 } RsShardResult;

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

#endif
