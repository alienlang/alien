#ifndef RT_RECSYS_E2E_CHECKPOINT_H
#define RT_RECSYS_E2E_CHECKPOINT_H

/* ALNCKPT v1: 7 ASCII magic bytes + byte 1, canonical ASCII JSON array + LF (keys: name, dtype, rank,
 * shape, bytes, offset; unsigned decimal ints; escaped strings; non-ASCII rejected), payloads in caller
 * order, and trailing 32-byte SHA-256 of manifest+payload (corruption check). Includers must define
 * _POSIX_C_SOURCE=200809L before system headers. Save fsyncs temp file before same-dir atomic rename.
 * SHA-256 and JSON escaping run in freestanding Typed Alien-S (ext/ml/rt_recsys_e2e_leaves.aln). */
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

typedef struct {
    const char *name;
    const char *dtype;
    uint32_t rank;
    uint64_t shape[4];
    void *data;
    size_t bytes;
} RsTensor;

typedef struct {
    uint32_t h[8];
    uint64_t bytes;
    unsigned char block[64];
} RsCkSha;

_Static_assert(sizeof(RsCkSha) == 104u && offsetof(RsCkSha, h) == 0u &&
               offsetof(RsCkSha, bytes) == 32u && offsetof(RsCkSha, block) == 40u, "RsCkSha ABI pin");

extern int64_t rs_as_sha_init(uint8_t *st, int64_t st_len);
extern int64_t rs_as_sha_add(uint8_t *st, int64_t st_len, uint8_t *wbuf, int64_t wlen,
                             const uint8_t *data, int64_t dlen);
extern int64_t rs_as_sha_end(uint8_t *st, int64_t st_len, uint8_t *wbuf, int64_t wlen,
                             uint8_t *out32, int64_t olen);
extern int64_t rs_as_escape_json_str(const uint8_t *src, int64_t slen, uint8_t *dst, int64_t dlen);
extern int64_t rs_as_ck_fmt_meta(const uint8_t *meta, int64_t mlen, uint8_t *dst, int64_t dlen);
extern int64_t rs_as_ck_selftest_sha(uint8_t *st, int64_t st_len, uint8_t *wbuf, int64_t wlen,
                                     uint8_t *out32, int64_t olen);

static inline RsCkSha rs_ck_sha_init(void) {
    RsCkSha s;
    rs_as_sha_init((uint8_t *)&s, (int64_t)sizeof(s));
    return s;
}

static inline void rs_ck_sha_add(RsCkSha *s, const void *data, size_t n) {
    uint32_t wbuf[128];
    rs_as_sha_add((uint8_t *)s, (int64_t)sizeof(*s), (uint8_t *)wbuf, (int64_t)sizeof(wbuf),
                  (const uint8_t *)data, (int64_t)n);
}

static inline void rs_ck_sha_end(RsCkSha *s, unsigned char out[32]) {
    uint32_t wbuf[128];
    rs_as_sha_end((uint8_t *)s, (int64_t)sizeof(*s), (uint8_t *)wbuf, (int64_t)sizeof(wbuf), out, 32);
}

typedef struct { FILE *file; bool save; RsCkSha sha; } RsCkStream;

static inline bool rs_ck_text_n(RsCkStream *s, const char *text, size_t n) {
    if (n > UINT64_MAX / 8 - s->sha.bytes) return false;
    if (s->save) { if (fwrite(text, 1, n, s->file) != n) return false; }
    else { for (size_t i = 0; i < n; ++i) if (fgetc(s->file) != (unsigned char)text[i]) return false; }
    rs_ck_sha_add(&s->sha, text, n);
    return true;
}

static inline bool rs_ck_text(RsCkStream *s, const char *text) { return rs_ck_text_n(s, text, strlen(text)); }

static inline bool rs_ck_string(RsCkStream *s, const char *p) {
    size_t slen = strlen(p), cap = slen * 6 + 2;
    char sbuf[256], *dst = (cap <= sizeof(sbuf)) ? sbuf : (char *)malloc(cap);
    if (!dst) return false;
    int64_t en = rs_as_escape_json_str((const uint8_t *)p, (int64_t)slen, (uint8_t *)dst, (int64_t)cap);
    bool ok = (en >= 2) && rs_ck_text_n(s, dst, (size_t)en);
    if (dst != sbuf) free(dst);
    return ok;
}

static inline bool rs_ck_manifest(RsCkStream *s, const RsTensor *t, size_t count) {
    size_t offset = 0;
    char b[192];
    if (!rs_ck_text(s, "[")) return false;
    for (size_t i = 0; i < count; ++i, ++t) {
        uint64_t meta[7] = { t->rank, t->shape[0], t->shape[1], t->shape[2], t->shape[3], t->bytes, offset };
        int64_t mn = rs_as_ck_fmt_meta((const uint8_t *)meta, (int64_t)sizeof(meta), (uint8_t *)b, (int64_t)sizeof(b));
        if (mn <= 0 || !rs_ck_text(s, i ? ",{\"name\":" : "{\"name\":") || !rs_ck_string(s, t->name) ||
            !rs_ck_text(s, ",\"dtype\":") || !rs_ck_string(s, t->dtype) || !rs_ck_text_n(s, b, (size_t)mn))
            return false;
        offset += t->bytes;
    }
    return rs_ck_text(s, "]\n");
}

static inline bool rs_checkpoint(const char *path, bool save, const RsTensor *tensors, size_t count) {
    static const unsigned char magic[] = "ALNCKPT\x01";
    unsigned char got[32], digest[32];
    size_t total = 0;
    if (!path || !*path || (count && !tensors)) return false;
    for (size_t i = 0; i < count; ++i) {
        const RsTensor *t = &tensors[i];
        if (!t->name || !t->dtype || t->rank > 4 || (t->bytes && !t->data) || t->bytes > SIZE_MAX - total) return false;
        total += t->bytes;
    }
    char *tmp = NULL;
    FILE *file = NULL;
    if (save) {
        size_t pn = strlen(path);
        if (pn > SIZE_MAX - 12 || !(tmp = (char *)malloc(pn + 12))) return false;
        memcpy(tmp, path, pn); memcpy(tmp + pn, ".tmp.XXXXXX", 12);
        int fd = mkstemp(tmp);
        if (fd < 0 || !(file = fdopen(fd, "wb"))) { if (fd >= 0) { close(fd); unlink(tmp); } free(tmp); return false; }
    } else {
        int fd = open(path, O_RDONLY | O_NONBLOCK | O_CLOEXEC);
        struct stat st;
        if (fd < 0 || fstat(fd, &st) != 0 || !S_ISREG(st.st_mode) || !(file = fdopen(fd, "rb"))) { if (fd >= 0) close(fd); return false; }
    }
    RsCkStream s = { file, save, rs_ck_sha_init() };
    bool ok = save ? fwrite(magic, 1, 8, file) == 8 : (fread(got, 1, 8, file) == 8 && memcmp(got, magic, 8) == 0);
    ok = ok && rs_ck_manifest(&s, tensors, count) && total <= UINT64_MAX / 8 - s.sha.bytes;
    unsigned char *stage = NULL;
    if (ok && save) {
        for (size_t i = 0; ok && i < count; ++i) if (tensors[i].bytes) {
            ok = fwrite(tensors[i].data, 1, tensors[i].bytes, file) == tensors[i].bytes;
            if (ok) rs_ck_sha_add(&s.sha, tensors[i].data, tensors[i].bytes);
        }
    } else if (ok && total) {
        stage = (unsigned char *)malloc(total);
        ok = stage && fread(stage, 1, total, file) == total;
        if (ok) rs_ck_sha_add(&s.sha, stage, total);
    }
    if (ok) {
        rs_ck_sha_end(&s.sha, digest);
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
    static const unsigned char e112[32] = {0xcf,0x5b,0x16,0xa7,0x78,0xaf,0x83,0x80,0x03,0x6c,0xe5,0x9e,0x7b,0x04,0x92,0x37,0x0b,0x24,0x9b,0x11,0xe8,0xf0,0x7a,0x51,0xaf,0xac,0x45,0x03,0x7a,0xfe,0xe9,0xd1};
    static const unsigned char e1k[32] = {0x41,0xed,0xec,0xe4,0x2d,0x63,0xe8,0xd9,0xbf,0x51,0x5a,0x9b,0xa6,0x93,0x2e,0x1c,0x20,0xcb,0xc9,0xf5,0xa5,0xd1,0x34,0x64,0x5a,0xdb,0x5d,0xb1,0xb9,0x73,0x7e,0xa3};
    unsigned char bulk[1003]; memset(bulk, 'a', sizeof bulk);
    if (!rs_as_ck_selftest_sha((uint8_t *)&sha, (int64_t)sizeof(sha), (uint8_t *)wbuf, (int64_t)sizeof(wbuf), digest, 32) || !dir || !*dir) return false;
    sha = rs_ck_sha_init(); rs_ck_sha_add(&sha, k112, 112); rs_ck_sha_end(&sha, digest); if (memcmp(digest, e112, 32) != 0) return false;
    sha = rs_ck_sha_init(); rs_ck_sha_add(&sha, k112, 13); rs_ck_sha_add(&sha, k112 + 13, 77); rs_ck_sha_add(&sha, k112 + 90, 22); rs_ck_sha_end(&sha, digest); if (memcmp(digest, e112, 32) != 0) return false;
    sha = rs_ck_sha_init(); rs_ck_sha_add(&sha, bulk + 3, 17); rs_ck_sha_add(&sha, bulk + 20, 983); rs_ck_sha_end(&sha, digest); if (memcmp(digest, e1k, 32) != 0) return false;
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
