/* ext/ml/test_rt_ptx_codec.c -- Round-trip and fail-closed tests for ext/ml/rt_ptx_codec.h.
 *
 * Usage: test_rt_ptx_codec CORPUS_DIR
 * CORPUS_DIR comes from `tools/scripts/pack-ptx.aln --emit-corpus`: list.txt names every packed image, NAME.ptx holds
 * the original PTX bytes and NAME.ptxz the packed blob. The test checks that every blob decodes byte-for-byte to its
 * PTX, that truncated, oversized, bit-flipped and garbage blobs fail closed (or, for a flip in bits the decoder never
 * needs, still decode to the exact original), and that the cuModuleLoadDataEx shim decodes registered blobs only,
 * passes every other image through without reading it (including a caller buffer that starts with the blob magic),
 * and is handed out by dlsym. Build with -rdynamic (the dlsym check resolves the
 * cuModuleLoadDataEx defined below from the test binary itself). Prints "[PASS] test_rt_ptx_codec ..." on success.
 */
#define RT_PTXZ_TEST_REGISTRY 1
#include "rt_ptx_codec.h"

#include <stdio.h>

static int g_fail = 0;

#define CHECK(cond, ...)                                                                                           \
    do {                                                                                                           \
        if (!(cond)) {                                                                                             \
            ++g_fail;                                                                                              \
            fprintf(stderr, "[FAIL] %s:%d: ", __FILE__, __LINE__);                                                 \
            fprintf(stderr, __VA_ARGS__);                                                                          \
            fputc('\n', stderr);                                                                                   \
        }                                                                                                          \
    } while (0)

static unsigned char *read_all(const char *path, size_t *n) {
    *n = 0;
    FILE *f = fopen(path, "rb");
    if (!f) return NULL;
    if (fseek(f, 0, SEEK_END) != 0) {
        fclose(f);
        return NULL;
    }
    long sz = ftell(f);
    if (sz < 0 || fseek(f, 0, SEEK_SET) != 0) {
        fclose(f);
        return NULL;
    }
    unsigned char *buf = (unsigned char *)malloc((size_t)sz + 1u);
    if (buf && fread(buf, 1, (size_t)sz, f) != (size_t)sz) {
        free(buf);
        buf = NULL;
    }
    fclose(f);
    if (buf) *n = (size_t)sz;
    return buf;
}

/* Decodes blob[0, n): returns the status and, on success, checks the exact original bytes. */
static int decode_matches(const unsigned char *blob, size_t n, const unsigned char *ptx, size_t plen, int *same) {
    char *out = NULL;
    size_t olen = 0;
    int rc = rt_ptxz_decode(blob, n, &out, &olen);
    *same = rc == RT_PTXZ_OK && olen == plen && memcmp(out, ptx, plen) == 0 && out[olen] == '\0';
    free(out);
    return rc;
}

static void wr32(unsigned char *p, uint32_t v) {
    p[0] = (unsigned char)v;
    p[1] = (unsigned char)(v >> 8);
    p[2] = (unsigned char)(v >> 16);
    p[3] = (unsigned char)(v >> 24);
}

/* Every mutation must fail closed, or decode to exactly the original bytes. */
static void check_mutation(const char *what, const unsigned char *blob, size_t n, const unsigned char *ptx,
                           size_t plen, int must_fail) {
    int same = 0;
    int rc = decode_matches(blob, n, ptx, plen, &same);
    if (must_fail) CHECK(rc != RT_PTXZ_OK, "%s: expected a decode error, got OK", what);
    else CHECK(rc != RT_PTXZ_OK || same, "%s: decoded OK to different bytes", what);
}

static void fail_closed_suite(const unsigned char *blob, size_t n, const unsigned char *ptx, size_t plen, int *count) {
    unsigned char *m = (unsigned char *)malloc(n);
    if (!m) return;
    /* Truncation anywhere before the declared end. */
    size_t cuts[] = {0, 1, 7, 8, 19, 20, 21, 32, 33, n / 2, n - 2, n - 1};
    for (size_t i = 0; i < sizeof(cuts) / sizeof(cuts[0]); ++i, ++(*count)) {
        if (cuts[i] < n) check_mutation("truncated", blob, cuts[i], ptx, plen, 1);
    }
    /* Magic, length, CRC and payload-length fields. */
    for (size_t k = 0; k < 8; ++k, ++(*count)) {
        memcpy(m, blob, n);
        m[k] ^= 0x20u;
        check_mutation("bad magic", m, n, ptx, plen, 1);
    }
    uint32_t orig = rt_ptxz_rd32(blob + 8), comp = rt_ptxz_rd32(blob + 16);
    uint32_t lens[] = {0u, 1u, orig - 1u, orig + 1u, 0xFFFFFFFFu, RT_PTXZ_MAX_ORIG + 1u};
    for (size_t i = 0; i < sizeof(lens) / sizeof(lens[0]); ++i, ++(*count)) {
        memcpy(m, blob, n);
        wr32(m + 8, lens[i]);
        check_mutation("bad orig_len", m, n, ptx, plen, 1);
    }
    memcpy(m, blob, n);
    m[12] ^= 1u;
    check_mutation("bad crc", m, n, ptx, plen, 1);
    ++(*count);
    uint32_t comps[] = {0u, 17u, comp + 1u, 0xFFFFFFFFu, comp - 6u};
    for (size_t i = 0; i < sizeof(comps) / sizeof(comps[0]); ++i, ++(*count)) {
        memcpy(m, blob, n);
        wr32(m + 16, comps[i]);
        check_mutation("bad comp_len", m, n, ptx, plen, 1);
    }
    memcpy(m, blob, n);
    m[20] = 225u; /* LZMA props byte out of range */
    check_mutation("bad props", m, n, ptx, plen, 1);
    memcpy(m, blob, n);
    m[20] = (unsigned char)(4u + 9u * 1u + 45u * 2u); /* lc 4 + lp 1 > 4 */
    check_mutation("bad lc+lp", m, n, ptx, plen, 1);
    *count += 2;
    /* Bit flips across the payload (a flip in bits the decoder never consumes may still decode exactly). */
    size_t step = (n - RT_PTXZ_HDR_BYTES) / 300u + 1u;
    for (size_t k = RT_PTXZ_HDR_BYTES + 13u; k < n; k += step, ++(*count)) {
        memcpy(m, blob, n);
        m[k] ^= (unsigned char)(1u << (k % 8u));
        check_mutation("payload bit flip", m, n, ptx, plen, 0);
    }
    /* Random garbage payload behind a valid header. */
    uint32_t x = 0x9E3779B9u;
    for (int round = 0; round < 64; ++round, ++(*count)) {
        memcpy(m, blob, n);
        for (size_t k = RT_PTXZ_HDR_BYTES + 13u; k < n; ++k) {
            x = x * 1664525u + 1013904223u;
            m[k] = (unsigned char)(x >> 24);
        }
        check_mutation("garbage payload", m, n, ptx, plen, 0);
    }
    free(m);
}

/* --- shim checks ----------------------------------------------------------------------------------------- */

static const unsigned char *g_expect = NULL;
static size_t g_expect_len = 0;
static int g_calls = 0;
static int g_saw_exact = 0;
static const void *g_last_img = NULL;

/* Fake driver loader: records whether it received exactly the expected NUL-terminated PTX. */
static int fake_load(struct CUmod_st **mod, const void *img, unsigned int n, int *opts, void **vals) {
    (void)mod;
    (void)n;
    (void)opts;
    (void)vals;
    ++g_calls;
    g_last_img = img;
    g_saw_exact = g_expect && strlen((const char *)img) == g_expect_len && memcmp(img, g_expect, g_expect_len) == 0;
    return 0;
}

/* Fake loader that never reads the image (for pass-through checks of buffers that are not NUL-terminated). */
static int fake_load_opaque(struct CUmod_st **mod, const void *img, unsigned int n, int *opts, void **vals) {
    (void)mod;
    (void)n;
    (void)opts;
    (void)vals;
    ++g_calls;
    g_last_img = img;
    return 0;
}

/* Exported under the driver symbol name so dlsym(RTLD_DEFAULT, "cuModuleLoadDataEx") finds it (-rdynamic). */
int cuModuleLoadDataEx(struct CUmod_st **mod, const void *img, unsigned int n, int *opts, void **vals);
int cuModuleLoadDataEx(struct CUmod_st **mod, const void *img, unsigned int n, int *opts, void **vals) {
    return fake_load(mod, img, n, opts, vals) + 7;
}

/* Regression: a caller-owned, exact-sized heap buffer holding a truncated packed blob is never decoded or read. */
static void unregistered_suite(const unsigned char *blob, size_t n) {
    struct CUmod_st *mod = NULL;
    size_t cut = n < 300u ? n : 300u;
    unsigned char *buf = (unsigned char *)malloc(cut);
    if (!buf) return;
    memcpy(buf, blob, cut);
    int before = g_calls;
    CHECK(rt_ptxz_load_with(fake_load_opaque, &mod, buf, 0, NULL, NULL) == 0 && g_calls == before + 1 && g_last_img == buf,
          "registry: an unregistered buffer with the blob magic must pass through untouched");
    rt_ptxz_test_register(buf, cut);
    CHECK(rt_ptxz_load_with(fake_load_opaque, &mod, buf, 0, NULL, NULL) == RT_PTXZ_CUDA_ERROR_INVALID_IMAGE &&
              g_calls == before + 1,
          "registry: a registered blob whose header exceeds its registered length must fail closed");
    free(buf);
}

static void shim_suite(const unsigned char *blob, size_t n, const unsigned char *ptx, size_t plen) {
    struct CUmod_st *mod = NULL;
    rt_ptxz_test_register(blob, n);
    g_expect = ptx;
    g_expect_len = plen;
    g_calls = 0;
    CHECK(rt_ptxz_load_with(fake_load, &mod, blob, 0, NULL, NULL) == 0 && g_calls == 1 && g_saw_exact,
          "shim: packed blob must reach the loader decoded");
    const char *plain = ".version 8.0\n.target sm_80\n";
    g_expect = (const unsigned char *)plain;
    g_expect_len = strlen(plain);
    CHECK(rt_ptxz_load_with(fake_load, &mod, plain, 0, NULL, NULL) == 0 && g_calls == 2 && g_last_img == plain,
          "shim: unpacked image must pass through unchanged");
    unsigned char *bad = (unsigned char *)malloc(n);
    if (bad) {
        memcpy(bad, blob, n);
        bad[12] ^= 0x55u;
        rt_ptxz_test_register(bad, n);
        CHECK(rt_ptxz_load_with(fake_load, &mod, bad, 0, NULL, NULL) == RT_PTXZ_CUDA_ERROR_INVALID_IMAGE &&
                  g_calls == 2,
              "shim: corrupted blob must fail with CUDA_ERROR_INVALID_IMAGE without calling the loader");
        free(bad);
    }
    CHECK(rt_ptxz_load_with(NULL, &mod, blob, 0, NULL, NULL) == RT_PTXZ_CUDA_ERROR_INVALID_VALUE,
          "shim: missing loader must fail with CUDA_ERROR_INVALID_VALUE");
    /* dlsym interception (the macro routes this call through rt_ptxz_dlsym). */
    void *sym = dlsym(RTLD_DEFAULT, "cuModuleLoadDataEx");
    rt_ptxz_load_fn shim = NULL;
    if (sym) memcpy(&shim, &sym, sizeof(shim));
    g_expect = ptx;
    g_expect_len = plen;
    CHECK(shim != NULL && shim(&mod, blob, 0, NULL, NULL) == 7 && g_calls == 3 && g_saw_exact,
          "dlsym: cuModuleLoadDataEx must resolve to a decoding shim over the real symbol");
    void *again = dlsym(RTLD_DEFAULT, "cuModuleLoadDataEx");
    CHECK(again == sym, "dlsym: repeated lookups must reuse the same shim slot");
    void *other = dlsym(RTLD_DEFAULT, "strlen");
    CHECK(other != NULL && other != sym, "dlsym: other symbols must resolve normally");
}

int main(int argc, char **argv) {
    if (argc != 2) {
        fprintf(stderr, "usage: %s CORPUS_DIR\n", argv[0]);
        return 2;
    }
    char path[4096];
    snprintf(path, sizeof(path), "%s/list.txt", argv[1]);
    size_t ln = 0;
    unsigned char *list = read_all(path, &ln);
    CHECK(list != NULL && ln > 0, "cannot read %s", path);
    if (!list) return 1;
    list[ln] = 0;
    size_t images = 0, total = 0, packed = 0, mutations = 0;
    int suites = 0;
    for (char *save = NULL, *name = strtok_r((char *)list, "\n", &save); name; name = strtok_r(NULL, "\n", &save)) {
        size_t plen = 0, blen = 0;
        snprintf(path, sizeof(path), "%s/%s.ptx", argv[1], name);
        unsigned char *ptx = read_all(path, &plen);
        snprintf(path, sizeof(path), "%s/%s.ptxz", argv[1], name);
        unsigned char *blob = read_all(path, &blen);
        CHECK(ptx && blob, "%s: missing corpus files", name);
        if (ptx && blob) {
            int same = 0;
            int rc = decode_matches(blob, blen, ptx, plen, &same);
            CHECK(rc == RT_PTXZ_OK && same, "%s: round trip failed (rc=%d)", name, rc);
            CHECK(rt_ptxz_blob_size(blob) == blen, "%s: declared blob size %zu != file size %zu", name,
                  rt_ptxz_blob_size(blob), blen);
            CHECK(blob[0] != 0, "%s: blob must start with a non-zero byte", name);
            ++images;
            total += plen;
            packed += blen;
            if (suites < 3 && plen > 4096u) {
                int c = 0;
                fail_closed_suite(blob, blen, ptx, plen, &c);
                mutations += (size_t)c;
                if (suites == 0) {
                    shim_suite(blob, blen, ptx, plen);
                    unregistered_suite(blob, blen);
                }
                ++suites;
            }
        }
        free(ptx);
        free(blob);
    }
    free(list);
    CHECK(images > 0 && suites > 0, "corpus is empty");
    if (g_fail) {
        fprintf(stderr, "[FAIL] test_rt_ptx_codec: %d check(s) failed\n", g_fail);
        return 1;
    }
    printf("[PASS] test_rt_ptx_codec images=%zu ptx_bytes=%zu packed_bytes=%zu mutations=%zu\n", images, total, packed,
           mutations);
    return 0;
}
