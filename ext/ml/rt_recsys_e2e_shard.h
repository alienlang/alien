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

static uint64_t rs_shard_le(const unsigned char *p, unsigned width) {
    uint64_t v = 0;
    for (unsigned i = 0; i < width; ++i) v |= (uint64_t)p[i] << (8 * i);
    return v;
}

static uint32_t rs_shard_f32(const unsigned char *p, float *out) {
    uint32_t bits = (uint32_t)rs_shard_le(p, 4);
    memcpy(out, &bits, sizeof(bits));
    return bits;
}

static FILE *rs_shard_open(const char *path) {
    if (!path) return NULL;
    int fd = open(path, O_RDONLY | O_NONBLOCK | O_CLOEXEC);
    if (fd < 0) return NULL;
    struct stat st;
    FILE *f = NULL;
    if (fstat(fd, &st) == 0 && S_ISREG(st.st_mode)) f = fdopen(fd, "rb");
    if (!f) close(fd);
    return f;
}

/* Caller supplies buffers of the indicated shapes. Stop on EOF or BAD.
 * Only raw columns and absent UHM are supported. Sparse IDs are table-major,
 * then sample-major. ID -1 is padding; other signed IDs keep their bits. */
static RsShardResult rs_shard_next(FILE *f, uint32_t batch, uint32_t dense,
                          uint32_t tables, uint32_t pool, float *x,
                          uint64_t *ids, float *labels, float *weights) {
    uint64_t cells = (uint64_t)batch * tables;
    uint64_t features = (uint64_t)batch * dense;
    uint64_t tasks = (uint64_t)batch * 3;
    if (!f || !batch || !labels || !weights || (features && !x) ||
        (cells && pool && !ids) || features > SIZE_MAX / sizeof(*x) ||
        tasks > SIZE_MAX / sizeof(*labels) ||
        (pool && cells > SIZE_MAX / sizeof(*ids) / pool)) return RS_SHARD_BAD;

    struct stat st;
    if (fstat(fileno(f), &st) != 0 || !S_ISREG(st.st_mode)) return RS_SHARD_BAD;
    off_t pos = ftello(f);
    if (pos < 0 || pos > st.st_size) return RS_SHARD_BAD;
    if (pos == st.st_size) return RS_SHARD_EOF;
    unsigned char h[RS_SHARD_HEADER];
    if (fread(h, 1, sizeof(h), f) != sizeof(h)) return RS_SHARD_BAD;
    uint64_t flags = rs_shard_le(h + 12, 4);
    if (memcmp(h, "ALDW", 4) != 0 || rs_shard_le(h + 4, 4) != 1 ||
        rs_shard_le(h + 8, 4) != sizeof(h) || (flags & ~(uint64_t)RS_SHARD_I32) ||
        rs_shard_le(h + 16, 4) != batch || rs_shard_le(h + 20, 4) != dense ||
        rs_shard_le(h + 24, 4) != tables || rs_shard_le(h + 28, 4) != 0 ||
        rs_shard_le(h + 32, 4) != 0 || rs_shard_le(h + 36, 4) != 3 ||
        rs_shard_le(h + 48, 8) != 0) return RS_SHARD_BAD;

    uint64_t nids = rs_shard_le(h + 40, 8);
    uint64_t frame = rs_shard_le(h + 56, 8);
    unsigned ow = flags ? 4 : 8;
    if (frame < sizeof(h) || frame > RS_SHARD_MAX_FRAME || frame > SIZE_MAX ||
        frame > (uintmax_t)(st.st_size - pos)) return RS_SHARD_BAD;
    const uint64_t counts[] = {features, cells + 1, nids, 0, 0, tasks, tasks};
    const unsigned widths[] = {4, ow, 8, 4, 8, 4, 4};
    size_t offsets[RS_SHARD_COLUMNS];
    uint64_t end = sizeof(h);
    for (unsigned j = 0; j < RS_SHARD_COLUMNS; ++j) {
        if (rs_shard_le(h + 64 + 8 * j, 8) != end ||
            counts[j] > (frame - end) / widths[j]) return RS_SHARD_BAD;
        offsets[j] = (size_t)(end - sizeof(h));
        end += counts[j] * widths[j];
    }
    if (end != frame) return RS_SHARD_BAD;

    size_t len = (size_t)(frame - sizeof(h));
    unsigned char *body = malloc(len);
    if (!body) return RS_SHARD_BAD;
    bool ok = false;
    if (fread(body, 1, len, f) != len) goto done;
    const unsigned char *csr = body + offsets[1];
    if (rs_shard_le(csr, ow) != 0) goto done;
    uint64_t prev = 0;
    for (size_t i = 0; i < cells; ++i) {
        uint64_t next = rs_shard_le(csr + (i + 1) * ow, ow);
        if (next < prev || next > nids) goto done;
        prev = next;
    }
    if (prev != nids) goto done;

    /* Each row has two binary targets followed by one seven-class target. */
    for (size_t i = 0; i < tasks; ++i) {
        float y, w;
        uint32_t ybits = rs_shard_f32(body + offsets[5] + i * 4, &y);
        uint32_t wbits = rs_shard_f32(body + offsets[6] + i * 4, &w);
        if ((ybits & UINT32_C(0x7fffffff)) >= UINT32_C(0x7f800000) ||
            (wbits & UINT32_C(0x7fffffff)) >= UINT32_C(0x7f800000) ||
            w < 0.0f || w > 1000000.0f || y < 0.0f) goto done;
        if (i % 3 == 2) {
            if (y > 6.0f || y != (float)(unsigned)y) goto done;
        } else if (y > 1.0f) goto done;
    }

    for (size_t i = 0; i < features; ++i)
        rs_shard_f32(body + i * 4, x + i);
    prev = 0;
    for (size_t i = 0; i < cells; ++i) {
        uint64_t next = rs_shard_le(csr + (i + 1) * ow, ow);
        for (size_t k = 0; k < pool; ++k) {
            uint64_t id = k < next - prev ?
                rs_shard_le(body + offsets[2] + (size_t)(prev + k) * 8, 8) : UINT64_MAX;
            ids[i * pool + k] = id;
        }
        prev = next;
    }
    for (size_t i = 0; i < tasks; ++i) {
        rs_shard_f32(body + offsets[5] + i * 4, labels + i);
        rs_shard_f32(body + offsets[6] + i * 4, weights + i);
    }
    ok = true;
done:
    free(body);
    return ok ? RS_SHARD_OK : RS_SHARD_BAD;
}

static void rs_shard_put(unsigned char *p, uint64_t v, unsigned width) {
    for (unsigned i = 0; i < width; ++i) p[i] = (unsigned char)(v >> (8 * i));
}

static bool rs_shard_test(const char *dir) {
    static const char suffix[] = "/rs-shard-XXXXXX";
    if (!dir) return false;
    size_t n = strlen(dir);
    if (n > SIZE_MAX - sizeof(suffix)) return false;
    char *path = malloc(n + sizeof(suffix));
    if (!path) return false;
    memcpy(path, dir, n);
    memcpy(path + n, suffix, sizeof(suffix));
    int fd = mkstemp(path);
    if (fd < 0) {
        free(path);
        return false;
    }
    bool ok = close(fd) == 0;
    for (unsigned tc = 0; ok && tc < 13; ++tc) {
        /* B=2, D=2, T=2, pool=2. Use both CSR widths. */
        unsigned ow = tc == 1 ? 8 : 4;
        unsigned char data[264] = {0};
        size_t csr = 136, sparse = csr + 5 * ow;
        size_t y = sparse + 5 * 8, w = y + 24, end = w + 24;
        const uint64_t offsets[] = {120, csr, sparse, y, y, y, w};
        memcpy(data, "ALDW", 4);
        rs_shard_put(data + 4, 1, 4);
        rs_shard_put(data + 8, 120, 4);
        rs_shard_put(data + 12, ow == 4 ? RS_SHARD_I32 : 0, 4);
        rs_shard_put(data + 16, 2, 4);
        rs_shard_put(data + 20, 2, 4);
        rs_shard_put(data + 24, 2, 4);
        rs_shard_put(data + 36, 3, 4);
        rs_shard_put(data + 40, 5, 8);
        rs_shard_put(data + 56, end, 8);
        for (unsigned i = 0; i < 7; ++i) rs_shard_put(data + 64 + i * 8, offsets[i], 8);
        const uint32_t dense_bits[] = {0x3f800000, 0x40000000, 0x40400000, 0x7fc00000};
        const uint64_t boundaries[] = {0, 3, 3, 4, 5};
        const uint64_t wire_ids[] = {11, UINT64_MAX - 1, 42, 23, 24};
        for (unsigned i = 0; i < 4; ++i) rs_shard_put(data + 120 + i * 4, dense_bits[i], 4);
        for (unsigned i = 0; i < 5; ++i) {
            rs_shard_put(data + csr + i * ow, boundaries[i], ow);
            rs_shard_put(data + sparse + i * 8, wire_ids[i], 8);
        }
        rs_shard_put(data + y + 4, 0x3f000000, 4);
        rs_shard_put(data + y + 8, 0x40c00000, 4);
        for (unsigned i = 0; i < 6; ++i) rs_shard_put(data + w + i * 4, 0x3f800000, 4);
        switch (tc) {
        case 2: --end; break; /* Truncated body. */
        case 3: end = 119; break;
        case 4: data[12] = 1; break;
        case 5: data[28] = 1; break;
        case 6: rs_shard_put(data + csr + 2 * ow, 2, ow); break;
        case 7: rs_shard_put(data + csr + 4 * ow, 4, ow); break;
        case 8: rs_shard_put(data + y + 8, 0x3fc00000, 4); break;
        case 9: rs_shard_put(data + w, 0x7f800000, 4); break;
        case 10: data[64] = 119; break;
        case 11: rs_shard_put(data + y, 0x40000000, 4); break;
        case 12: rs_shard_put(data + w, 0x7f7fffff, 4); break;
        default: break;
        }
        FILE *f = fopen(path, "wb");
        if (!f) { ok = false; break; }
        ok = fwrite(data, 1, end, f) == end;
        if (ok && tc == 0) ok = fwrite(data, 1, end, f) == end;
        if (fclose(f) != 0) ok = false;
        if (!ok) break;
        f = rs_shard_open(path);
        if (!f) { ok = false; break; }
        float x[4], labels[6], weights[6];
        uint64_t ids[8];
        RsShardResult got = rs_shard_next(f, 2, 2, 2, 2, x, ids, labels, weights);
        ok = got == (tc < 2 ? RS_SHARD_OK : RS_SHARD_BAD);
        if (got == RS_SHARD_OK && ok) {
            const uint64_t expected[] = {11, UINT64_MAX - 1, UINT64_MAX, UINT64_MAX,
                                         23, UINT64_MAX, 24, UINT64_MAX};
            const float expected_y[] = {0, 0.5f, 6, 0, 0, 0};
            ok = memcmp(x, dense_bits, sizeof(x)) == 0 &&
                 memcmp(ids, expected, sizeof(ids)) == 0 &&
                 memcmp(labels, expected_y, sizeof(labels)) == 0;
            for (unsigned i = 0; i < 6; ++i) ok = ok && weights[i] == 1.0f;
            if (ok && tc == 0) ok = rs_shard_next(f, 2, 2, 2, 2, x, ids, labels, weights) == RS_SHARD_OK;
            if (ok) ok = rs_shard_next(f, 2, 2, 2, 2, x, ids, labels, weights) == RS_SHARD_EOF;
        }
        if (fclose(f) != 0) ok = false;
    }
    FILE *nonregular = rs_shard_open(dir);
    if (nonregular) { fclose(nonregular); ok = false; }
    if (unlink(path) != 0) ok = false;
    free(path);
    return ok;
}

#endif
