/* Independent native C reference for the Wasm32 fixture algorithms. */
#define _POSIX_C_SOURCE 200809L
#include <inttypes.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

typedef uint32_t (*work_fn)(uint32_t);
static uint32_t mix(uint32_t n) {
    uint32_t x = 17;
    do {
        x += n;
        x = ((x << 5) | (x >> 27)) ^ n;
    } while (--n);
    return x;
}

static uint32_t memory(uint32_t n) {
    static uint32_t words[16384];
    for (uint32_t i = 0; i < n; ++i) words[i] = 3 * i ^ (i >> 2);
    memmove(words + 8192, words, n * sizeof words[0]);
    uint32_t sum = 0;
    for (uint32_t i = 0; i < n; ++i) sum += words[8192 + i];
    return sum;
}

static uint32_t fib(uint32_t n);
static work_fn volatile table[] = {fib};
static uint32_t fib(uint32_t n) {
    if (n < 2) return n;
    uint32_t r = fib(n - 1);
    return r + table[0](n - 2);
}

static uint32_t decay(uint32_t n) {
    double x = 0;
    float y = 0;
    do {
        x = (x + (double)n) * 0.5;
        y = (y + (float)(n & 255)) * 0.75f;
    } while (--n);
    uint64_t xb;
    uint32_t yb;
    memcpy(&xb, &x, sizeof xb);
    memcpy(&yb, &y, sizeof yb);
    return (uint32_t)xb ^ yb;
}

static uint32_t tail(uint32_t n) {
    uint32_t sum = 0;
    while (n) sum += n--;
    return sum;
}

static uint32_t triple(uint32_t n) { return 3 * n; }

static int64_t now(void) {
    struct timespec t;
    if (clock_gettime(CLOCK_MONOTONIC, &t)) exit(1);
    return (int64_t)t.tv_sec * INT64_C(1000000000) + t.tv_nsec;
}

int main(int argc, char **argv) {
    if (argc != 5) return 2;
    work_fn fn = NULL;
    if (!strcmp(argv[1], "mix")) fn = mix;
    if (!strcmp(argv[1], "memory")) fn = memory;
    if (!strcmp(argv[1], "fib")) fn = fib;
    if (!strcmp(argv[1], "float")) fn = decay;
    if (!strcmp(argv[1], "tail")) fn = tail;
    if (!strcmp(argv[1], "triple")) fn = triple;
    if (!fn) return 2;
    uint32_t n = (uint32_t)strtoul(argv[3], NULL, 10), reps = (uint32_t)strtoul(argv[4], NULL, 10);
    if (!n || (fn == memory && n > 8192)) return 2;
    uint32_t sum = 0;
    int64_t start = now();
    for (uint32_t i = 0; i < reps; ++i) sum += fn(n);
    int64_t elapsed = now() - start;
    printf("%" PRIu32 " %" PRId64 "\n", sum, elapsed);
}
