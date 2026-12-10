/* Optional in-memory reference decoders. No development headers or library at link time. */
#include <dlfcn.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#define OUTPUT_LIMIT (64u * 1024u * 1024u)

static void fail(const char *msg) { fprintf(stderr, "%s\n", msg); exit(1); }
static void *symbol(void *h, const char *name) {
    void *fn = dlsym(h, name);
    if (!fn) fail(name);
    return fn;
}

static unsigned char *read_bytes(const char *name, size_t *size) {
    FILE *f = fopen(name, "rb");
    if (!f || fseek(f, 0, SEEK_END)) fail("cannot size input");
    long n = ftell(f);
    if (n <= 0 || n > OUTPUT_LIMIT || fseek(f, 0, SEEK_SET)) fail("invalid input size");
    *size = (size_t)n;
    unsigned char *b = malloc(*size);
    if (!b || fread(b, 1, *size, f) != *size || fclose(f)) fail("cannot read input");
    return b;
}

static size_t zstd(void *h, void *dst, const void *src, size_t n) {
    unsigned long long (*size_of)(const void *, size_t) = symbol(h, "ZSTD_getFrameContentSize");
    size_t (*decode)(void *, size_t, const void *, size_t) = symbol(h, "ZSTD_decompress");
    unsigned (*is_error)(size_t) = symbol(h, "ZSTD_isError");
    unsigned long long want = size_of(src, n);
    if (want > OUTPUT_LIMIT) fail("zstd fixture must declare a bounded size");
    size_t size = decode(dst, (size_t)want, src, n);
    if (is_error(size) || size != want) fail("zstd decode failed");
    return size;
}

static size_t lz4(void *h, unsigned char *dst, const unsigned char *src, size_t n) {
    unsigned (*api_version)(void) = symbol(h, "LZ4F_getVersion");
    size_t (*create)(void **, unsigned) = symbol(h, "LZ4F_createDecompressionContext");
    size_t (*dispose)(void *) = symbol(h, "LZ4F_freeDecompressionContext");
    size_t (*decode)(void *, void *, size_t *, const void *, size_t *, const void *) = symbol(h, "LZ4F_decompress");
    unsigned (*is_error)(size_t) = symbol(h, "LZ4F_isError");
    void *ctx = NULL;
    if (is_error(create(&ctx, api_version()))) fail("cannot create LZ4F decoder");
    size_t p = 0, o = 0, next;
    do {
        size_t in = n - p, out = OUTPUT_LIMIT - o;
        next = decode(ctx, dst + o, &out, src + p, &in, NULL);
        if (is_error(next) || (next && in == 0 && out == 0)) fail("lz4 decode failed");
        p += in;
        o += out;
    } while (next);
    dispose(ctx);
    if (p != n) fail("unexpected data after LZ4 frame");
    return o;
}

static void finish(const unsigned char *dst, size_t n, const char *name) {
    if (!n) fail("empty benchmark output");
    if (name) {
        FILE *f = fopen(name, "wb");
        if (!f || fwrite(dst, 1, n, f) != n || fclose(f)) fail("cannot write verification output");
    } else {
        printf("%zu:", n);
        for (size_t i = 0; i < 64; ++i) printf("%02x", dst[i * (n - 1) / 63]);
        puts(" 0");
    }
}

int main(int argc, char **argv) {
    if (argc < 2 || argc > 4) fail("codec reference: WORK INPUT [VERIFY] or --probe-zstd/--probe-lz4");
    const char *key = argv[1];
    int probe = !strncmp(key, "--probe-", 8);
    if (probe) key += 8;
    int z = !strncmp(key, "zstd", 4);
    if (!z && strncmp(key, "lz4", 3)) fail("unknown codec workload");
    void *h = dlopen(z ? "libzstd.so.1" : "liblz4.so.1", RTLD_NOW | RTLD_LOCAL);
    if (!h) { fprintf(stderr, "%s\n", dlerror()); return 77; }
    if (probe) {
        const char *(*version)(void) = symbol(h, z ? "ZSTD_versionString" : "LZ4_versionString");
        puts(version());
        return 0;
    }
    if (argc < 3) fail("input path required");
    size_t n;
    unsigned char *src = read_bytes(argv[2], &n), *dst = malloc(OUTPUT_LIMIT);
    if (!dst) fail("cannot allocate output");
    size_t out = z ? zstd(h, dst, src, n) : lz4(h, dst, src, n);
    finish(dst, out, argc == 4 ? argv[3] : NULL);
    free(dst);
    free(src);
    dlclose(h);
    return 0;
}
