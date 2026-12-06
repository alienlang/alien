/* Independent upstream xxHash oracle and native comparison arm. */
#define _POSIX_C_SOURCE 200809L
#define XXH_INLINE_ALL
#include <xxhash.h>
#include <openssl/sha.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

static void require(int success) {
    if (!success) { fputs("hash/sketch reference: I/O or argument failure\n", stderr); exit(1); }
}

static void word(FILE *out, uint64_t x, unsigned width) {
    for (unsigned i = 0; i < width; ++i, x >>= 8) require(fputc((int)(x & 255), out) != EOF);
}

static uint32_t random_word(uint32_t *seed) {
    uint32_t x = *seed;
    x ^= x << 13;
    x ^= x >> 17;
    return *seed = x ^ (x << 5);
}

static void record(FILE *out, const unsigned char *s, uint32_t p, uint32_t n) {
    word(out, p, 4);
    word(out, n, 4);
    word(out, XXH32(s + p, n, 0), 4);
    word(out, XXH64(s + p, n, 0), 8);
}

static void corpus(const char *dir) {
    enum { size = 1 << 21 };
    unsigned char *s = malloc(size);
    require(s != NULL);
    uint32_t seed = 0xc0ffee;
    for (size_t i = 0; i < size; ++i) s[i] = (unsigned char)random_word(&seed);
    char path[4096];
    require(snprintf(path, sizeof path, "%s/input", dir) < (int)sizeof path);
    FILE *input = fopen(path, "wb");
    require(input != NULL && fwrite(s, 1, size, input) == size && fclose(input) == 0);
    require(snprintf(path, sizeof path, "%s/oracle", dir) < (int)sizeof path);
    FILE *out = fopen(path, "wb");
    require(out != NULL);
    for (uint32_t n = 0; n <= 512; ++n) record(out, s, n % 31, n);
    const uint32_t edges[] = {1023, 1024, 1025, 65535, 65536, 65537, 1048576};
    for (size_t i = 0; i < sizeof edges / sizeof *edges; ++i) record(out, s, 7 + (uint32_t)i, edges[i]);
    for (size_t i = 0; i < 10000; ++i) {
        const uint32_t n = (i % 97 == 0) ? random_word(&seed) % 131072 : random_word(&seed) % 4096;
        const uint32_t p = random_word(&seed) % (size - n + 1);
        record(out, s, p, n);
    }
    require(fclose(out) == 0);
    free(s);
}

static uint64_t now(void) {
    struct timespec t;
    require(clock_gettime(CLOCK_MONOTONIC, &t) == 0);
    return (uint64_t)t.tv_sec * 1000000000 + (uint64_t)t.tv_nsec;
}

static void hash(const char *work, const char *input, const char *output) {
    FILE *f = fopen(input, "rb");
    require(f != NULL && fseek(f, 0, SEEK_END) == 0);
    const long size = ftell(f);
    require(size > 0 && fseek(f, 0, SEEK_SET) == 0);
    unsigned char *s = malloc((size_t)size), digest[SHA256_DIGEST_LENGTH];
    require(s != NULL && fread(s, 1, (size_t)size, f) == (size_t)size && fclose(f) == 0);
    uint64_t h = 0, start = now();
    unsigned width = 0;
    if (!strcmp(work, "xxh32")) { h = XXH32(s, (size_t)size, 0); width = 4; }
    else if (!strcmp(work, "xxh64")) { h = XXH64(s, (size_t)size, 0); width = 8; }
    else { require(!strcmp(work, "sha256") && SHA256(s, (size_t)size, digest) != NULL); }
    const uint64_t elapsed = now() - start;
    f = fopen(output, "wb");
    require(f != NULL);
    if (width) word(f, h, width);
    else require(fwrite(digest, 1, sizeof digest, f) == sizeof digest);
    require(fclose(f) == 0);
    printf("%llu\n", (unsigned long long)elapsed);
    free(s);
}

static uint64_t murmur(uint64_t key) {
    const uint64_t m = UINT64_C(0xc6a4a7935bd1e995);
    key *= m;
    key = (key ^ (key >> 47)) * m;
    uint64_t h = ((2026 ^ (8*m)) ^ key) * m;
    h = (h ^ (h >> 47)) * m;
    return h ^ (h >> 47);
}

static unsigned column(uint32_t h) {
    h = (h ^ (h >> 16)) * UINT32_C(2246822507);
    h = (h ^ (h >> 13)) * UINT32_C(3266489909);
    return (unsigned)((UINT64_C(272) * (h ^ (h >> 16))) >> 32);
}

static unsigned bloom(uint32_t *words, uint64_t h, int insert) {
    const unsigned m = 9585088;
    unsigned bit = (uint32_t)h % m, step = ((uint32_t)(h >> 32) | 1) % m;
    for (int i = 0; i < 7; ++i) {
        uint32_t mask = UINT32_C(1) << (bit & 31);
        if (insert) words[bit >> 5] |= mask;
        else if (!(words[bit >> 5] & mask)) return 0;
        bit += step;
        if (bit >= m) bit -= m;
    }
    return 1;
}

static unsigned cms(uint32_t *a, uint64_t h, int insert) {
    const uint32_t step = (uint32_t)(h >> 32) | 1;
    uint32_t lo = (uint32_t)h, least = UINT32_MAX;
    for (unsigned r = 0; r < 3; ++r, lo += step) {
        uint32_t *cell = &a[r * 272 + column(lo)];
        if (insert) ++*cell;
        else if (*cell < least) least = *cell;
    }
    return least;
}

static void hll(uint32_t *registers, uint64_t h) {
    const uint64_t rest = h << 14;
    const unsigned j = (unsigned)(h >> 50);
    const unsigned r = rest ? (unsigned)__builtin_clzll(rest) + 1 : 51;
    if (r > registers[j]) registers[j] = r;
}

static void sketch(const char *work, const char *output) {
    const int bl = !strcmp(work, "bloom"), cm = !strcmp(work, "cms");
    require(bl || cm || !strcmp(work, "hll"));
    const unsigned cells = bl ? 299534 : cm ? 3 * 272 : 1 << 14;
    const uint64_t start = now();
    uint32_t *a = calloc(cells, sizeof *a), *b = calloc(cells, sizeof *b);
    require(a != NULL && b != NULL);
    for (unsigned i = 0; i < 1000000; ++i) {
        uint32_t *v = i < 500000 ? a : b;
        const uint64_t h = murmur(i);
        if (bl) bloom(v, h, 1);
        else if (cm) cms(v, h, 1);
        else hll(v, h);
    }
    for (unsigned i = 0; i < cells; ++i)
        a[i] = bl ? a[i] | b[i] : cm ? a[i] + b[i] : a[i] > b[i] ? a[i] : b[i];
    uint64_t query = 0;
    if (bl || cm) {
        for (unsigned i = 500000; i < 1500000; ++i) {
            const uint64_t h = murmur(i);
            query += bl ? bloom(a, h, 0) : cms(a, h, 0);
        }
    } else {
        double sum = 0;
        for (unsigned i = 0; i < cells; ++i) sum += 1.0 / (UINT64_C(1) << a[i]);
        query = (uint64_t)((0.7213 / (1.0 + 1.079 / cells)) * ((double)cells * cells) / sum);
    }
    const uint64_t elapsed = now() - start;
    FILE *f = fopen(output, "wb");
    require(f != NULL);
    for (unsigned i = 0; i < cells; ++i) word(f, a[i], bl ? 4 : cm ? 8 : 1);
    word(f, query, 8);
    require(fclose(f) == 0);
    printf("%llu\n", (unsigned long long)elapsed);
    free(a);
    free(b);
}

int main(int argc, char **argv) {
    if (argc == 3 && !strcmp(argv[1], "corpus")) corpus(argv[2]);
    else {
        require(argc == 4);
        if (!strcmp(argv[1], "bloom") || !strcmp(argv[1], "cms") || !strcmp(argv[1], "hll")) sketch(argv[1], argv[3]);
        else hash(argv[1], argv[2], argv[3]);
    }
    return 0;
}
