/* bench/word_bench.c -- gcc -O2 baselines for bench/word_bench.aln (same algorithms, same checksums).
 * Usage: word_bench_c scan|append|mulhi ; prints "(kernel-ns checksum)". */
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

static uint64_t now_ns(void) {
  struct timespec ts;
  clock_gettime(CLOCK_MONOTONIC, &ts);
  return (uint64_t)ts.tv_sec * 1000000000u + (uint64_t)ts.tv_nsec;
}

/* 60-bit LCG matching the Alien fixnum arithmetic (x stays non-negative and below 2^60). */
static uint64_t lcg(uint64_t x) { return (x * 742938285u + 1013904223u) & ((1ull << 60) - 1); }

/* Seven-byte little-endian load as one 8-byte load and a mask (every buffer keeps 8 readable bytes past its end). */
static uint64_t load56(const unsigned char *p) {
  uint64_t w;
  memcpy(&w, p, 8);
  return w & 0xFFFFFFFFFFFFFFull;
}

static uint64_t zero_bytes7(uint64_t w) {
  const uint64_t m7 = 0x7F7F7F7F7F7F7Full, h8 = 0x80808080808080ull, ones = 0x01010101010101ull;
  uint64_t t = ~((((w & m7) + m7) | w) | m7) & h8;
  return (((t >> 7) * ones) >> 48) & 255;
}

static int scan(void) {
  const size_t n = 16777216;
  unsigned char *s = malloc(n + 8);
  uint64_t x = 12345;
  for (size_t i = 0; i < n; i++) {
    x = lcg(x);
    uint64_t b = x >> 52;
    s[i] = (unsigned char)(b < 20 ? 10 : b);
  }
  uint64_t t0 = now_ns(), c = 0;
  size_t i = 0;
  for (; i + 7 <= n; i += 7) c += zero_bytes7(load56(s + i) ^ 0x0A0A0A0A0A0A0Aull);
  for (; i < n; i++) c += s[i] == 10;
  uint64_t t1 = now_ns();
  printf("(%llu %llu)\n", (unsigned long long)(t1 - t0), (unsigned long long)c);
  free(s);
  return 0;
}

static int append(void) {
  const size_t k = 2396745;
  uint64_t t0 = now_ns();
  unsigned char *out = malloc(k * 7 + 8);
  size_t n = 0;
  uint64_t x = 7;
  for (size_t j = 0; j < k; j++) {
    x = lcg(x);
    memcpy(out + n, &x, 8);
    n += 7;
  }
  uint64_t t1 = now_ns(), sum = 0;
  for (size_t i = 0; i + 7 <= n; i += 7168) sum = (sum + load56(out + i)) & ((1ull << 60) - 1);
  printf("(%llu %llu)\n", (unsigned long long)(t1 - t0), (unsigned long long)(n * 1000003u + sum));
  free(out);
  return 0;
}

static int mulhi(void) {
  const uint64_t k = 1152921504606846883ull, m60 = (1ull << 60) - 1;
  uint64_t t0 = now_ns(), x = 12345;
  for (uint64_t i = 0; i < 20000000; i++) {
    unsigned __int128 p = (unsigned __int128)x * k;
    x = ((uint64_t)(p >> 60) ^ ((uint64_t)p & m60)) ^ i;
  }
  uint64_t t1 = now_ns();
  printf("(%llu %llu)\n", (unsigned long long)(t1 - t0), (unsigned long long)x);
  return 0;
}

int main(int argc, char **argv) {
  if (argc != 2) return 2;
  if (!strcmp(argv[1], "scan")) return scan();
  if (!strcmp(argv[1], "append")) return append();
  if (!strcmp(argv[1], "mulhi")) return mulhi();
  return 2;
}
