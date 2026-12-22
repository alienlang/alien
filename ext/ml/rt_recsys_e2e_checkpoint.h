#ifndef RT_RECSYS_E2E_CHECKPOINT_H
#define RT_RECSYS_E2E_CHECKPOINT_H

/* ALNCKPT v1 checkpoint shell (thin C POSIX file I/O wrapper).
 * SHA-256, JSON escaping, manifest serialization/validation, and FIPS digest
 * oracles live in freestanding Typed Alien-S (rt_recsys_e2e_leaves.aln &
 * ext/ml/kernels/rt_ckpt_e2e_leaves.aln). */
#include <fcntl.h>
#include <inttypes.h>
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <unistd.h>

typedef struct { const char *name, *dtype; uint32_t rank; uint64_t shape[4]; void *data; size_t bytes; } RsTensor;
typedef struct { uint32_t h[8]; uint64_t bytes; unsigned char block[64]; } RsCkSha;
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
extern int64_t rse_as_ck_check_digest(int64_t which, const uint8_t *got, int64_t glen);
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

static inline char *rs_ck_build_manifest_buf(const RsTensor *tensors, size_t count, size_t *out_len, size_t *out_total) {
    size_t str_tot = 0, total = 0;
    for (size_t i = 0; i < count; ++i) {
        const RsTensor *t = &tensors[i];
        if (!t->name || !t->dtype || t->rank > 4 || (t->bytes && !t->data) || t->bytes > SIZE_MAX - total) return NULL;
        size_t nl = strlen(t->name), dl = strlen(t->dtype);
        if (nl > SIZE_MAX - str_tot || dl > SIZE_MAX - (str_tot + nl)) return NULL;
        str_tot += nl + dl; total += t->bytes;
    }
    if (count > SIZE_MAX / sizeof(RsCkMetaRec) || count > (size_t)INT64_MAX / sizeof(RsCkMetaRec) ||
        str_tot > (size_t)INT64_MAX) return NULL;
    RsCkMetaRec *ms = count ? (RsCkMetaRec *)malloc(count * sizeof(*ms)) : NULL;
    uint8_t *sb = str_tot ? (uint8_t *)malloc(str_tot) : NULL;
    if ((count && !ms) || (str_tot && !sb)) { free(ms); free(sb); return NULL; }
    size_t so = 0;
    for (size_t i = 0; i < count; ++i) {
        size_t nl = strlen(tensors[i].name), dl = strlen(tensors[i].dtype);
        if (nl) memcpy(sb + so, tensors[i].name, nl);
        ms[i].name_off = so; ms[i].name_len = nl; so += nl;
        if (dl) memcpy(sb + so, tensors[i].dtype, dl);
        ms[i].dtype_off = so; ms[i].dtype_len = dl; so += dl;
        ms[i].rank = tensors[i].rank;
        for (int k = 0; k < 4; ++k) ms[i].shape[k] = tensors[i].shape[k];
        ms[i].bytes = tensors[i].bytes; ms[i].has_data = tensors[i].data ? 1u : 0u;
    }
    if (str_tot > (SIZE_MAX - 64) / 6 || count > (SIZE_MAX - 64 - str_tot * 6) / 192) { free(ms); free(sb); return NULL; }
    size_t cap = str_tot * 6 + count * 192 + 64;
    if (cap > (size_t)INT64_MAX) { free(ms); free(sb); return NULL; }
    char *mbuf = (char *)malloc(cap);
    uint8_t z = 0;
    int64_t mlen = mbuf ? rse_as_ck_build_manifest(ms ? (const uint8_t *)ms : &z, (int64_t)(count * sizeof(*ms)),
                                                   sb ? sb : &z, (int64_t)str_tot, (uint8_t *)mbuf, (int64_t)cap) : -1;
    free(ms); free(sb);
    if (mlen < 2) { free(mbuf); return NULL; }
    *out_len = (size_t)mlen; *out_total = total;
    return mbuf;
}

static inline bool rs_checkpoint(const char *path, bool save, const RsTensor *tensors, size_t count) {
    static const unsigned char magic[] = "ALNCKPT\x01";
    unsigned char got[32], digest[32];
    size_t mlen = 0, total = 0;
    if (!path || !*path || (count && !tensors)) return false;
    char *mbuf = rs_ck_build_manifest_buf(tensors, count, &mlen, &total);
    if (!mbuf || mlen > UINT64_MAX / 8 || total > UINT64_MAX / 8 - mlen) { free(mbuf); return false; }
    char *tmp = NULL; FILE *file = NULL;
    if (save) {
        size_t pn = strlen(path);
        if (pn > SIZE_MAX - 12 || !(tmp = (char *)malloc(pn + 12))) { free(mbuf); return false; }
        memcpy(tmp, path, pn); memcpy(tmp + pn, ".tmp.XXXXXX", 12);
        int fd = mkstemp(tmp);
        if (fd < 0 || !(file = fdopen(fd, "wb"))) { if (fd >= 0) { close(fd); unlink(tmp); } free(tmp); free(mbuf); return false; }
    } else {
        int fd = open(path, O_RDONLY | O_NONBLOCK | O_CLOEXEC); struct stat st;
        if (fd < 0 || fstat(fd, &st) != 0 || !S_ISREG(st.st_mode) || !(file = fdopen(fd, "rb"))) {
            if (fd >= 0) close(fd);
            free(mbuf);
            return false;
        }
    }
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
    unsigned char *stage = NULL;
    if (ok && save) {
        for (size_t i = 0; ok && i < count; ++i) if (tensors[i].bytes) {
            ok = fwrite(tensors[i].data, 1, tensors[i].bytes, file) == tensors[i].bytes;
            if (ok) rs_ck_sha_add(&sha, tensors[i].data, tensors[i].bytes);
        }
    } else if (ok && total) {
        stage = (unsigned char *)malloc(total);
        ok = stage && fread(stage, 1, total, file) == total;
        if (ok) rs_ck_sha_add(&sha, stage, total);
    }
    if (ok) {
        rs_ck_sha_end(&sha, digest);
        ok = save ? (fwrite(digest, 1, 32, file) == 32 && fflush(file) == 0 && fsync(fileno(file)) == 0)
                  : (fread(got, 1, 32, file) == 32 && memcmp(got, digest, 32) == 0 && fgetc(file) == EOF && feof(file) && !ferror(file));
    }
    if (fclose(file) != 0) ok = false;
    if (save) { if (ok) ok = rename(tmp, path) == 0; if (!ok) unlink(tmp); free(tmp); }
    else if (ok) { size_t off = 0; for (size_t i = 0; i < count; ++i) { if (tensors[i].bytes) memcpy(tensors[i].data, stage + off, tensors[i].bytes); off += tensors[i].bytes; } }
    free(stage);
    return ok;
}

static inline bool rs_checkpoint_test(const char *dir) {
    RsCkSha sha; uint32_t wbuf[128]; unsigned char digest[32], src[] = {0, 1, 255}, dst[] = {7, 7, 7};
    static const unsigned char k112[] = "abcdefghbcdefghicdefghijdefghijkefghijklfghijklmghijklmnhijklmnoijklmnopjklmnopqklmnopqrlmnopqrsmnopqrstnopqrstu";
    unsigned char bulk[1003]; memset(bulk, 'a', sizeof bulk);
    if (!rs_as_ck_selftest_sha((uint8_t *)&sha, (int64_t)sizeof(sha), (uint8_t *)wbuf, (int64_t)sizeof(wbuf), digest, 32) || !dir || !*dir) return false;
    sha = rs_ck_sha_init(); rs_ck_sha_add(&sha, k112, 112); rs_ck_sha_end(&sha, digest); if (!rse_as_ck_check_digest(0, digest, 32)) return false;
    sha = rs_ck_sha_init(); rs_ck_sha_add(&sha, k112, 13); rs_ck_sha_add(&sha, k112 + 13, 77); rs_ck_sha_add(&sha, k112 + 90, 22); rs_ck_sha_end(&sha, digest); if (!rse_as_ck_check_digest(0, digest, 32)) return false;
    sha = rs_ck_sha_init(); rs_ck_sha_add(&sha, bulk + 3, 17); rs_ck_sha_add(&sha, bulk + 20, 983); rs_ck_sha_end(&sha, digest); if (!rse_as_ck_check_digest(1, digest, 32)) return false;
    size_t n = strlen(dir);
    char *path = (n <= SIZE_MAX - 24) ? (char *)malloc(n + 24) : NULL;
    if (!path) return false;
    memcpy(path, dir, n); memcpy(path + n, "/checkpoint-test.XXXXXX", 24);
    int fd = mkstemp(path);
    if (fd < 0) { free(path); return false; }
    RsTensor t = {"test\"\\\n", "u8", 1, {3}, src, sizeof src};
    bool ok = close(fd) == 0 && rs_checkpoint(path, true, &t, 1);
    t.data = dst; t.shape[0] = 2;
    ok = ok && !rs_checkpoint(path, false, &t, 1) && dst[0] == 7 && dst[1] == 7 && dst[2] == 7;
    t.shape[0] = 3;
    ok = ok && rs_checkpoint(path, false, &t, 1) && memcmp(src, dst, sizeof src) == 0;
    if (ok) {
        FILE *file = fopen(path, "r+b");
        ok = file && fseek(file, -(long)(sizeof digest + sizeof src), SEEK_END) == 0 && fputc(42, file) != EOF;
        if (file && fclose(file) != 0) ok = false;
        memset(dst, 7, sizeof dst);
        ok = ok && !rs_checkpoint(path, false, &t, 1) && dst[0] == 7 && dst[1] == 7 && dst[2] == 7;
    }
    if (unlink(path) != 0) ok = false;
    free(path);
    return ok;
}
#endif
