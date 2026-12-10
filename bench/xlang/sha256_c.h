/* Portable scalar SHA-256 for the libc-only comparator, FIPS 180-4 §6.2. */
#ifndef BENCH_SHA256_C_H
#define BENCH_SHA256_C_H
#include <stdint.h>
#include <string.h>

static uint32_t rotr(uint32_t x, unsigned n) { return (x >> n) | (x << (32 - n)); }

static void sha_blocks(uint32_t h[8], const unsigned char *p, size_t n) {
    static const uint32_t k[64] = {
        0x428a2f98,0x71374491,0xb5c0fbcf,0xe9b5dba5,0x3956c25b,0x59f111f1,0x923f82a4,0xab1c5ed5,
        0xd807aa98,0x12835b01,0x243185be,0x550c7dc3,0x72be5d74,0x80deb1fe,0x9bdc06a7,0xc19bf174,
        0xe49b69c1,0xefbe4786,0x0fc19dc6,0x240ca1cc,0x2de92c6f,0x4a7484aa,0x5cb0a9dc,0x76f988da,
        0x983e5152,0xa831c66d,0xb00327c8,0xbf597fc7,0xc6e00bf3,0xd5a79147,0x06ca6351,0x14292967,
        0x27b70a85,0x2e1b2138,0x4d2c6dfc,0x53380d13,0x650a7354,0x766a0abb,0x81c2c92e,0x92722c85,
        0xa2bfe8a1,0xa81a664b,0xc24b8b70,0xc76c51a3,0xd192e819,0xd6990624,0xf40e3585,0x106aa070,
        0x19a4c116,0x1e376c08,0x2748774c,0x34b0bcb5,0x391c0cb3,0x4ed8aa4a,0x5b9cca4f,0x682e6ff3,
        0x748f82ee,0x78a5636f,0x84c87814,0x8cc70208,0x90befffa,0xa4506ceb,0xbef9a3f7,0xc67178f2,
    };
    for (; n; n -= 64, p += 64) {
        uint32_t w[64];
        for (size_t i = 0; i < 16; ++i) {
            const unsigned char *q = p + 4 * i;
            w[i] = ((uint32_t)q[0] << 24) | ((uint32_t)q[1] << 16) | ((uint32_t)q[2] << 8) | q[3];
        }
        for (size_t i = 16; i < 64; ++i) {
            uint32_t a = w[i - 15], b = w[i - 2];
            w[i] = w[i - 16] + (rotr(a, 7) ^ rotr(a, 18) ^ (a >> 3)) +
                   w[i - 7] + (rotr(b, 17) ^ rotr(b, 19) ^ (b >> 10));
        }
        uint32_t a = h[0], b = h[1], c = h[2], d = h[3], e = h[4], f = h[5], g = h[6], j = h[7];
        for (size_t i = 0; i < 64; ++i) {
            uint32_t t1 = j + (rotr(e, 6) ^ rotr(e, 11) ^ rotr(e, 25)) + ((e & f) ^ (~e & g)) + k[i] + w[i];
            uint32_t t2 = (rotr(a, 2) ^ rotr(a, 13) ^ rotr(a, 22)) + ((a & b) ^ (a & c) ^ (b & c));
            j = g; g = f; f = e; e = d + t1; d = c; c = b; b = a; a = t1 + t2;
        }
        h[0] += a; h[1] += b; h[2] += c; h[3] += d; h[4] += e; h[5] += f; h[6] += g; h[7] += j;
    }
}

/* An optional prehashed-length block lets HMAC avoid copying the input. */
static void sha_digest(const unsigned char *prefix, const unsigned char *p, size_t n, unsigned char out[32]) {
    uint32_t h[8] = {0x6a09e667,0xbb67ae85,0x3c6ef372,0xa54ff53a,0x510e527f,0x9b05688c,0x1f83d9ab,0x5be0cd19};
    if (prefix) sha_blocks(h, prefix, 64);
    const size_t full = n & ~(size_t)63, rem = n - full;
    sha_blocks(h, p, full);
    unsigned char tail[128] = {0};
    memcpy(tail, p + full, rem);
    tail[rem] = 128;
    const size_t end = (rem < 56) ? 64 : 128;
    uint64_t bits = ((uint64_t)n + (prefix ? 64 : 0)) * 8;
    for (size_t i = 0; i < 8; ++i) tail[end - 1 - i] = (unsigned char)(bits >> (i * 8));
    sha_blocks(h, tail, end);
    for (size_t i = 0; i < 32; ++i) out[i] = (unsigned char)(h[i / 4] >> ((3 - i % 4) * 8));
}

static void hmac_digest(const unsigned char *key, size_t len, const unsigned char *p, size_t n, unsigned char out[32]) {
    unsigned char block[64] = {0}, inner[32];
    if (len > 64) sha_digest(NULL, key, len, block);
    else memcpy(block, key, len);
    for (size_t i = 0; i < 64; ++i) block[i] ^= 0x36;
    sha_digest(block, p, n, inner);
    for (size_t i = 0; i < 64; ++i) block[i] ^= 0x36 ^ 0x5c;
    sha_digest(block, inner, sizeof inner, out);
}
#endif
