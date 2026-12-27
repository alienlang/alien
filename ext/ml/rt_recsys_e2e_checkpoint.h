#ifndef RT_RECSYS_E2E_CHECKPOINT_H
#define RT_RECSYS_E2E_CHECKPOINT_H

/* ALNCKPT v1 checkpoint shell (thin C POSIX file I/O wrapper).
 * SHA-256, JSON escaping, manifest serialization/validation, and FIPS digest
 * oracles live in freestanding Typed Alien-S (rt_recsys_e2e_leaves.aln &
 * ext/ml/kernels/rt_ckpt_e2e_leaves.aln). */
#include "rt_recsys_e2e_config.h"

typedef struct { uint32_t h[8]; uint64_t bytes; unsigned char block[64]; } RsCkSha;
/* One tensor of a checkpoint: spans of its name and dtype in a shared string, shape and size. Data follows in order. */
typedef struct {
    uint64_t name_off, name_len, dtype_off, dtype_len, rank, shape[4], bytes, has_data;
} RsCkMetaRec;

_Static_assert(sizeof(RsCkSha) == 104u && offsetof(RsCkSha, bytes) == 32u && offsetof(RsCkSha, block) == 40u, "RsCkSha ABI");
_Static_assert(sizeof(RsCkMetaRec) == 88u && offsetof(RsCkMetaRec, shape) == 40u && offsetof(RsCkMetaRec, bytes) == 72u, "RsCkMetaRec ABI");

#ifdef ALIEN_ML_HAVE_W2C_LEAVES
extern int64_t rs_as_sha_init(uint8_t *st, int64_t st_len);
extern int64_t rs_as_sha_add(uint8_t *st, int64_t st_len, uint8_t *wbuf, int64_t wlen, const uint8_t *data, int64_t dlen);
extern int64_t rs_as_sha_end(uint8_t *st, int64_t st_len, uint8_t *wbuf, int64_t wlen, uint8_t *out32, int64_t olen);
extern int64_t rs_as_ck_selftest_sha(uint8_t *st, int64_t st_len, uint8_t *wbuf, int64_t wlen, uint8_t *out32, int64_t olen);
extern int64_t rse_as_ck_build_manifest(const uint8_t *metas, int64_t mlen, const uint8_t *strs, int64_t slen, uint8_t *out, int64_t olen);
#else
#error "ext/ml/rt_recsys_e2e_checkpoint.h requires -DALIEN_ML_HAVE_W2C_LEAVES + rt_ckpt_e2e_leaves.o + rt_recsys_e2e_leaves.o"
#endif

static inline RsCkSha rs_ck_sha_init(void) { RsCkSha s; rs_as_sha_init((uint8_t *)&s, (int64_t)sizeof(s)); return s; }
static inline void rs_ck_sha_add(RsCkSha *s, const void *data, size_t n) {
    uint32_t w[128]; uint8_t z = 0;
    rs_as_sha_add((uint8_t *)s, (int64_t)sizeof(*s), (uint8_t *)w, (int64_t)sizeof(w), n ? (const uint8_t *)data : &z, (int64_t)n);
}
static inline void rs_ck_sha_end(RsCkSha *s, unsigned char out[32]) {
    uint32_t w[128];
    rs_as_sha_end((uint8_t *)s, (int64_t)sizeof(*s), (uint8_t *)w, (int64_t)sizeof(w), out, 32);
}

/* Returns the malloc'd manifest of the tensors, or NULL when one is not valid. */
static inline char *rs_ck_manifest(const RsCkMetaRec *metas, size_t count, const char *strs, size_t slen, size_t *len) {
    if (slen > INT64_MAX / 16 || count > INT64_MAX / 512) return NULL;
    size_t cap = slen * 6 + count * 192 + 64;
    char *buf = (char *)malloc(cap);
    int64_t n = buf ? rse_as_ck_build_manifest((const uint8_t *)metas, (int64_t)(count * sizeof(*metas)), (const uint8_t *)strs,
                                               (int64_t)slen, (uint8_t *)buf, (int64_t)cap) : -1;
    if (n < 2) { free(buf); return NULL; }
    *len = (size_t)n;
    return buf;
}

/* Saves or loads count tensors, packed without gaps in data. A failed load leaves data as it was. */
static inline bool rs_checkpoint(const char *path, bool save, const RsCkMetaRec *metas, size_t count,
                                 const char *strs, size_t slen, void *data) {
    static const unsigned char magic[] = "ALNCKPT\x01";
    unsigned char got[32], digest[32];
    size_t mlen = 0, total = 0;
    if (!path || !*path || !metas || !strs || !data) return false;
    for (size_t i = 0; i < count; ++i) {
        if (metas[i].bytes > SIZE_MAX / 8 - total) return false;
        total += metas[i].bytes;
    }
    char *mbuf = rs_ck_manifest(metas, count, strs, slen, &mlen);
    if (!mbuf || mlen > UINT64_MAX / 8 - total) { free(mbuf); return false; }
    char *tmp = NULL; FILE *file = NULL;
    if (save) {
        size_t pn = strlen(path);
        if (pn > SIZE_MAX - 12 || !(tmp = (char *)malloc(pn + 12))) { free(mbuf); return false; }
        memcpy(tmp, path, pn); memcpy(tmp + pn, ".tmp.XXXXXX", 12);
        int fd = mkstemp(tmp);
        if (fd < 0 || !(file = fdopen(fd, "wb"))) { if (fd >= 0) { close(fd); unlink(tmp); } free(tmp); free(mbuf); return false; }
    } else if (!(file = rs_open_regular(path))) { free(mbuf); return false; }
    RsCkSha sha = rs_ck_sha_init();
    bool ok = save ? (fwrite(magic, 1, 8, file) == 8 && fwrite(mbuf, 1, mlen, file) == mlen)
                   : (fread(got, 1, 8, file) == 8 && memcmp(got, magic, 8) == 0);
    if (ok && !save) {
        char *rb = (char *)malloc(mlen);
        ok = rb && fread(rb, 1, mlen, file) == mlen && memcmp(rb, mbuf, mlen) == 0;
        free(rb);
    }
    if (ok) rs_ck_sha_add(&sha, mbuf, mlen);
    free(mbuf);
    unsigned char *stage = save ? data : ok ? malloc(total ? total : 1) : NULL;
    if (ok) ok = stage && (save ? fwrite(stage, 1, total, file) : fread(stage, 1, total, file)) == total;
    if (ok) rs_ck_sha_add(&sha, stage, total);
    if (ok) {
        rs_ck_sha_end(&sha, digest);
        ok = save ? (fwrite(digest, 1, 32, file) == 32 && fflush(file) == 0 && fsync(fileno(file)) == 0)
                  : (fread(got, 1, 32, file) == 32 && memcmp(got, digest, 32) == 0 && fgetc(file) == EOF && feof(file) && !ferror(file));
    }
    if (fclose(file) != 0) ok = false;
    if (save) { if (ok) ok = rename(tmp, path) == 0; if (!ok) unlink(tmp); free(tmp); }
    else { if (ok) memcpy(data, stage, total); free(stage); }
    return ok;
}

#endif
