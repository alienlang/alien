#ifndef RT_RECSYS_E2E_CHECKPOINT_H
#define RT_RECSYS_E2E_CHECKPOINT_H

/* ALNCKPT v1: seven ASCII magic bytes followed by byte 1, then a
 * canonical ASCII JSON array and LF. Each object has name, dtype, rank,
 * shape (rank dimensions), bytes, and offset (relative to payload start),
 * in that order. No whitespace; integers are unsigned decimal. Strings
 * escape quotes, backslashes and control bytes; non-ASCII labels are rejected.
 * Payloads follow in caller order, without padding or endian conversion.
 * A raw 32-byte SHA-256 of manifest (including LF) and payload ends the file.
 * The digest detects corruption, not malicious replacement. Dtypes and payload
 * encoding are caller-defined. The including source must define
 * _POSIX_C_SOURCE=200809L before including any system headers.
 * Save syncs the temporary file before same-directory rename. Directory
 * entries are not synced, so replacement is atomic but not crash-durable.
 */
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

static uint32_t rs_ck_rotr(uint32_t x, unsigned n) {
    return (x >> n) | (x << (32 - n));
}

static void rs_ck_block(RsCkSha *s) {
    static const uint32_t k[64] = {
        0x428a2f98,0x71374491,0xb5c0fbcf,0xe9b5dba5,0x3956c25b,0x59f111f1,0x923f82a4,0xab1c5ed5,
        0xd807aa98,0x12835b01,0x243185be,0x550c7dc3,0x72be5d74,0x80deb1fe,0x9bdc06a7,0xc19bf174,
        0xe49b69c1,0xefbe4786,0x0fc19dc6,0x240ca1cc,0x2de92c6f,0x4a7484aa,0x5cb0a9dc,0x76f988da,
        0x983e5152,0xa831c66d,0xb00327c8,0xbf597fc7,0xc6e00bf3,0xd5a79147,0x06ca6351,0x14292967,
        0x27b70a85,0x2e1b2138,0x4d2c6dfc,0x53380d13,0x650a7354,0x766a0abb,0x81c2c92e,0x92722c85,
        0xa2bfe8a1,0xa81a664b,0xc24b8b70,0xc76c51a3,0xd192e819,0xd6990624,0xf40e3585,0x106aa070,
        0x19a4c116,0x1e376c08,0x2748774c,0x34b0bcb5,0x391c0cb3,0x4ed8aa4a,0x5b9cca4f,0x682e6ff3,
        0x748f82ee,0x78a5636f,0x84c87814,0x8cc70208,0x90befffa,0xa4506ceb,0xbef9a3f7,0xc67178f2
    };
    uint32_t w[64];
    for (unsigned i = 0; i < 16; ++i) {
        const unsigned char *p = s->block + 4*i;
        w[i] = (uint32_t)p[0]<<24 | (uint32_t)p[1]<<16 | (uint32_t)p[2]<<8 | p[3];
    }
    for (unsigned i = 16; i < 64; ++i) {
        uint32_t x = w[i-15], y = w[i-2];
        w[i] = w[i-16] + (rs_ck_rotr(x,7)^rs_ck_rotr(x,18)^(x>>3)) + w[i-7]
             + (rs_ck_rotr(y,17)^rs_ck_rotr(y,19)^(y>>10));
    }
    uint32_t a=s->h[0], b=s->h[1], c=s->h[2], d=s->h[3];
    uint32_t e=s->h[4], f=s->h[5], g=s->h[6], h=s->h[7];
    for (unsigned i = 0; i < 64; ++i) {
        uint32_t t = h + (rs_ck_rotr(e,6)^rs_ck_rotr(e,11)^rs_ck_rotr(e,25))
                   + ((e&f)^(~e&g)) + k[i] + w[i];
        uint32_t u = (rs_ck_rotr(a,2)^rs_ck_rotr(a,13)^rs_ck_rotr(a,22))
                   + ((a&b)^(a&c)^(b&c));
        h=g; g=f; f=e; e=d+t; d=c; c=b; b=a; a=t+u;
    }
    s->h[0]+=a; s->h[1]+=b; s->h[2]+=c; s->h[3]+=d;
    s->h[4]+=e; s->h[5]+=f; s->h[6]+=g; s->h[7]+=h;
}

static RsCkSha rs_ck_sha_init(void) {
    return (RsCkSha){{0x6a09e667,0xbb67ae85,0x3c6ef372,0xa54ff53a,
                      0x510e527f,0x9b05688c,0x1f83d9ab,0x5be0cd19},0,{0}};
}

static void rs_ck_sha_add(RsCkSha *s, const void *data, size_t n) {
    const unsigned char *p = data;
    while (n) {
        size_t used = (size_t)(s->bytes % 64), take = 64 - used;
        if (take > n) take = n;
        memcpy(s->block + used, p, take);
        s->bytes += take;
        if (used + take == 64) rs_ck_block(s);
        p += take;
        n -= take;
    }
}

static void rs_ck_sha_end(RsCkSha *s, unsigned char out[32]) {
    uint64_t bits = s->bytes * 8;
    size_t used = (size_t)(s->bytes % 64);
    unsigned char pad[64] = {0x80}, len[8];
    rs_ck_sha_add(s, pad, used < 56 ? 56-used : 120-used);
    for (unsigned i = 0; i < 8; ++i) len[7-i] = (unsigned char)(bits >> (8*i));
    rs_ck_sha_add(s, len, sizeof len);
    for (unsigned i = 0; i < 32; ++i)
        out[i] = (unsigned char)(s->h[i/4] >> (24-8*(i%4)));
}

typedef struct {
    FILE *file;
    bool save;
    RsCkSha sha;
} RsCkStream;

/* On load, compare canonical JSON directly instead of parsing untrusted
 * lengths or allocating based on file contents. */
static bool rs_ck_text(RsCkStream *s, const char *text) {
    size_t n = strlen(text);
    if (n > UINT64_MAX/8 - s->sha.bytes) return false;
    if (s->save) {
        if (fwrite(text, 1, n, s->file) != n) return false;
    } else {
        for (size_t i = 0; i < n; ++i)
            if (fgetc(s->file) != (unsigned char)text[i]) return false;
    }
    rs_ck_sha_add(&s->sha, text, n);
    return true;
}

static bool rs_ck_string(RsCkStream *s, const char *p) {
    static const char hex[] = "0123456789abcdef";
    if (!rs_ck_text(s, "\"")) return false;
    for (; *p; ++p) {
        unsigned char c = (unsigned char)*p;
        char b[7] = {0};
        if (c >= 128) return false;
        if (c < 32 || c == 127) {
            memcpy(b, "\\u00", 4);
            b[4] = hex[c >> 4]; b[5] = hex[c & 15];
        } else if (c == '"' || c == '\\') {
            b[0] = '\\'; b[1] = (char)c;
        } else b[0] = (char)c;
        if (!rs_ck_text(s, b)) return false;
    }
    return rs_ck_text(s, "\"");
}

static bool rs_ck_manifest(RsCkStream *s, const RsTensor *t, size_t count) {
    size_t offset = 0;
    char b[96];
    if (!rs_ck_text(s, "[")) return false;
    for (size_t i = 0; i < count; ++i, ++t) {
        if (!rs_ck_text(s, i ? ",{\"name\":" : "{\"name\":") ||
            !rs_ck_string(s, t->name) || !rs_ck_text(s, ",\"dtype\":") ||
            !rs_ck_string(s, t->dtype)) return false;
        snprintf(b, sizeof b, ",\"rank\":%" PRIu32 ",\"shape\":[", t->rank);
        if (!rs_ck_text(s, b)) return false;
        for (uint32_t j = 0; j < t->rank; ++j) {
            snprintf(b, sizeof b, "%s%" PRIu64, j ? "," : "", t->shape[j]);
            if (!rs_ck_text(s, b)) return false;
        }
        snprintf(b, sizeof b, "],\"bytes\":%zu,\"offset\":%zu}", t->bytes, offset);
        if (!rs_ck_text(s, b)) return false;
        offset += t->bytes;
    }
    return rs_ck_text(s, "]\n");
}

static char *rs_ck_temp(const char *path) {
    const char suffix[] = ".tmp.XXXXXX";
    size_t n = strlen(path);
    if (n > SIZE_MAX - sizeof suffix) return NULL;
    char *tmp = malloc(n + sizeof suffix);
    if (tmp) {
        memcpy(tmp, path, n);
        memcpy(tmp + n, suffix, sizeof suffix);
    }
    return tmp;
}

static inline bool rs_checkpoint(const char *path, bool save,
                                 const RsTensor *tensors, size_t count) {
    static const unsigned char magic[] = "ALNCKPT\x01";
    unsigned char got[32], digest[32];
    size_t total = 0;
    if (!path || !*path || (count && !tensors)) return false;
    for (size_t i = 0; i < count; ++i) {
        const RsTensor *t = &tensors[i];
        if (!t->name || !t->dtype || t->rank > 4 ||
            (t->bytes && !t->data) || t->bytes > SIZE_MAX - total) return false;
        total += t->bytes;
    }

    char *tmp = NULL;
    FILE *file;
    if (save) {
        tmp = rs_ck_temp(path);
        if (!tmp) return false;
        int fd = mkstemp(tmp);
        if (fd < 0) { free(tmp); return false; }
        file = fdopen(fd, "wb");
        if (!file) { close(fd); unlink(tmp); free(tmp); return false; }
    } else {
        int fd = open(path, O_RDONLY | O_NONBLOCK | O_CLOEXEC);
        if (fd < 0) return false;
        struct stat st;
        file = NULL;
        if (fstat(fd, &st) == 0 && S_ISREG(st.st_mode)) file = fdopen(fd, "rb");
        if (!file) { close(fd); return false; }
    }

    RsCkStream s = {file, save, rs_ck_sha_init()};
    size_t m = sizeof magic - 1;
    bool ok = save ? fwrite(magic, 1, m, file) == m :
                     fread(got, 1, m, file) == m && memcmp(got, magic, m) == 0;
    ok = ok && rs_ck_manifest(&s, tensors, count) && total <= UINT64_MAX/8 - s.sha.bytes;
    unsigned char *stage = NULL;
    if (ok && save) {
        for (size_t i = 0; ok && i < count; ++i) {
            const RsTensor *t = &tensors[i];
            if (!t->bytes) continue;
            ok = fwrite(t->data, 1, t->bytes, file) == t->bytes;
            if (ok) rs_ck_sha_add(&s.sha, t->data, t->bytes);
        }
    } else if (ok && total) {
        stage = malloc(total);
        ok = stage && fread(stage, 1, total, file) == total;
        if (ok) rs_ck_sha_add(&s.sha, stage, total);
    }
    if (ok) {
        rs_ck_sha_end(&s.sha, digest);
        if (save) {
            ok = fwrite(digest, 1, sizeof digest, file) == sizeof digest &&
                 fflush(file) == 0 && fsync(fileno(file)) == 0;
        } else {
            ok = fread(got, 1, sizeof got, file) == sizeof got &&
                 memcmp(got, digest, sizeof got) == 0 &&
                 fgetc(file) == EOF && feof(file) && !ferror(file);
        }
    }
    if (fclose(file) != 0) ok = false;
    if (save) {
        if (ok) ok = rename(tmp, path) == 0;
        if (!ok) unlink(tmp);
        free(tmp);
    } else if (ok) {
        size_t offset = 0;
        for (size_t i = 0; i < count; ++i) {
            if (tensors[i].bytes) memcpy(tensors[i].data, stage + offset, tensors[i].bytes);
            offset += tensors[i].bytes;
        }
    }
    free(stage);
    return ok;
}

static inline bool rs_checkpoint_test(const char *dir) {
    static const unsigned char abc[32] = {
        0xba,0x78,0x16,0xbf,0x8f,0x01,0xcf,0xea,0x41,0x41,0x40,0xde,0x5d,0xae,0x22,0x23,
        0xb0,0x03,0x61,0xa3,0x96,0x17,0x7a,0x9c,0xb4,0x10,0xff,0x61,0xf2,0x00,0x15,0xad
    };
    RsCkSha sha = rs_ck_sha_init();
    unsigned char digest[32];
    rs_ck_sha_add(&sha, "abc", 3);
    rs_ck_sha_end(&sha, digest);
    if (memcmp(abc, digest, sizeof abc) != 0 || !dir || !*dir) return false;

    const char tail[] = "/checkpoint-test.XXXXXX";
    size_t n = strlen(dir);
    if (n > SIZE_MAX - sizeof tail) return false;
    char *path = malloc(n + sizeof tail);
    if (!path) return false;
    memcpy(path, dir, n);
    memcpy(path + n, tail, sizeof tail);
    int fd = mkstemp(path);
    if (fd < 0) { free(path); return false; }
    unsigned char src[] = {0, 1, 255}, dst[] = {7, 7, 7};
    RsTensor t = {"test\"\\\n", "u8", 1, {3}, src, sizeof src};
    bool ok = close(fd) == 0 && rs_checkpoint(path, true, &t, 1);
    t.data = dst;
    t.shape[0] = 2;
    ok = ok && !rs_checkpoint(path, false, &t, 1) && dst[0] == 7 && dst[1] == 7 && dst[2] == 7;
    t.shape[0] = 3;
    ok = ok && rs_checkpoint(path, false, &t, 1) && memcmp(src, dst, sizeof src) == 0;
    if (ok) {
        FILE *file = fopen(path, "r+b");
        ok = file != NULL;
        if (file) {
            /* Flip the first payload byte, leaving the manifest intact. */
            ok = fseek(file, -(long)(sizeof digest + sizeof src), SEEK_END) == 0 &&
                 fputc(42, file) != EOF;
            if (fclose(file) != 0) ok = false;
        }
        memset(dst, 7, sizeof dst);
        ok = ok && !rs_checkpoint(path, false, &t, 1) && dst[0] == 7 && dst[1] == 7 && dst[2] == 7;
    }
    if (unlink(path) != 0) ok = false;
    free(path);
    return ok;
}
#endif
