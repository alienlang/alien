/* bench/crypto_proto/baseline.c -- Standalone C11 (-O3, ASan+UBSan clean) baseline
 * for Argon2id (64 MiB p=1/p=4), Noise_XX_25519_ChaChaPoly_SHA256, and age v1 X25519.
 * Zero external crypto libraries (libc + pthreads only).
 */
#define _POSIX_C_SOURCE 200809L
#include <pthread.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

static double now_ms(void) {
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return (double)ts.tv_sec * 1000.0 + (double)ts.tv_nsec / 1e6;
}

static uint32_t load32_le(const uint8_t *p) {
    return (uint32_t)p[0] | ((uint32_t)p[1] << 8) | ((uint32_t)p[2] << 16) | ((uint32_t)p[3] << 24);
}
static void store32_le(uint8_t *p, uint32_t v) {
    p[0] = (uint8_t)(v & 0xff); p[1] = (uint8_t)((v >> 8) & 0xff);
    p[2] = (uint8_t)((v >> 16) & 0xff); p[3] = (uint8_t)((v >> 24) & 0xff);
}
static uint32_t load32_be(const uint8_t *p) {
    return ((uint32_t)p[0] << 24) | ((uint32_t)p[1] << 16) | ((uint32_t)p[2] << 8) | (uint32_t)p[3];
}
static void store32_be(uint8_t *p, uint32_t v) {
    p[0] = (uint8_t)((v >> 24) & 0xff); p[1] = (uint8_t)((v >> 16) & 0xff);
    p[2] = (uint8_t)((v >> 8) & 0xff); p[3] = (uint8_t)(v & 0xff);
}
static uint64_t load64_le(const uint8_t *p) {
    return (uint64_t)load32_le(p) | ((uint64_t)load32_le(p + 4) << 32);
}
static void store64_le(uint8_t *p, uint64_t v) {
    store32_le(p, (uint32_t)(v & 0xffffffffu));
    store32_le(p + 4, (uint32_t)(v >> 32));
}
static uint32_t rotl32(uint32_t x, int n) { return (x << n) | (x >> (32 - n)); }
static uint32_t rotr32(uint32_t x, int n) { return (x >> n) | (x << (32 - n)); }
static uint64_t rotr64(uint64_t x, int n) { return (x >> n) | (x << (64 - n)); }

static int ct_eq(const uint8_t *a, const uint8_t *b, size_t n) {
    uint8_t d = 0;
    for (size_t i = 0; i < n; i++) d |= (uint8_t)(a[i] ^ b[i]);
    return d == 0;
}

/* ---------- SHA-256 + HMAC-SHA256 + HKDF-SHA256 ---------- */
static const uint32_t SHA256_K[64] = {
    0x428a2f98u,0x71374491u,0xb5c0fbcfu,0xe9b5dba5u,0x3956c25bu,0x59f111f1u,0x923f82a4u,0xab1c5ed5u,
    0xd807aa98u,0x12835b01u,0x243185beu,0x550c7dc3u,0x72be5d74u,0x80deb1feu,0x9bdc06a7u,0xc19bf174u,
    0xe49b69c1u,0xefbe4786u,0x0fc19dc6u,0x240ca1ccu,0x2de92c6fu,0x4a7484aau,0x5cb0a9dcu,0x76f988dau,
    0x983e5152u,0xa831c66du,0xb00327c8u,0xbf597fc7u,0xc6e00bf3u,0xd5a79147u,0x06ca6351u,0x14292967u,
    0x27b70a85u,0x2e1b2138u,0x4d2c6dfcu,0x53380d13u,0x650a7354u,0x766a0abbu,0x81c2c92eu,0x92722c85u,
    0xa2bfe8a1u,0xa81a664bu,0xc24b8b70u,0xc76c51a3u,0xd192e819u,0xd6990624u,0xf40e3585u,0x106aa070u,
    0x19a4c116u,0x1e376c08u,0x2748774cu,0x34b0bcb5u,0x391c0cb3u,0x4ed8aa4au,0x5b9cca4fu,0x682e6ff3u,
    0x748f82eeu,0x78a5636fu,0x84c87814u,0x8cc70208u,0x90befffau,0xa4506cebu,0xbef9a3f7u,0xc67178f2u
};

static void sha256_compress(uint32_t h[8], const uint8_t blk[64]) {
    uint32_t w[64];
    for (int i = 0; i < 16; i++) w[i] = load32_be(blk + i * 4);
    for (int i = 16; i < 64; i++) {
        uint32_t s0 = rotr32(w[i-15], 7) ^ rotr32(w[i-15], 18) ^ (w[i-15] >> 3);
        uint32_t s1 = rotr32(w[i-2], 17) ^ rotr32(w[i-2], 19) ^ (w[i-2] >> 10);
        w[i] = w[i-16] + s0 + w[i-7] + s1;
    }
    uint32_t a=h[0],b=h[1],c=h[2],d=h[3],e=h[4],f=h[5],g=h[6],hh=h[7];
    for (int i = 0; i < 64; i++) {
        uint32_t s1 = rotr32(e, 6) ^ rotr32(e, 11) ^ rotr32(e, 25);
        uint32_t ch = (e & f) ^ ((~e) & g);
        uint32_t t1 = hh + s1 + ch + SHA256_K[i] + w[i];
        uint32_t s0 = rotr32(a, 2) ^ rotr32(a, 13) ^ rotr32(a, 22);
        uint32_t maj = (a & b) ^ (a & c) ^ (b & c);
        uint32_t t2 = s0 + maj;
        hh=g; g=f; f=e; e=d+t1; d=c; c=b; b=a; a=t1+t2;
    }
    h[0]+=a; h[1]+=b; h[2]+=c; h[3]+=d; h[4]+=e; h[5]+=f; h[6]+=g; h[7]+=hh;
}

static void sha256(const uint8_t *data, size_t len, uint8_t out[32]) {
    uint32_t h[8] = {
        0x6a09e667u,0xbb67ae85u,0x3c6ef372u,0xa54ff53au,
        0x510e527fu,0x9b05688cu,0x1f83d9abu,0x5be0cd19u
    };
    size_t off = 0;
    while (off + 64 <= len) { sha256_compress(h, data + off); off += 64; }
    uint8_t tail[128];
    memset(tail, 0, sizeof(tail));
    size_t rem = len - off;
    if (rem) memcpy(tail, data + off, rem);
    tail[rem] = 0x80;
    size_t tlen = (rem < 56) ? 64 : 128;
    uint64_t bits = (uint64_t)len * 8u;
    store32_be(tail + tlen - 8, (uint32_t)(bits >> 32));
    store32_be(tail + tlen - 4, (uint32_t)(bits & 0xffffffffu));
    sha256_compress(h, tail);
    if (tlen == 128) sha256_compress(h, tail + 64);
    for (int i = 0; i < 8; i++) store32_be(out + i * 4, h[i]);
}

static void hmac_sha256(const uint8_t *key, size_t klen, const uint8_t *msg, size_t mlen, uint8_t out[32]) {
    uint8_t kblk[64];
    memset(kblk, 0, 64);
    if (klen > 64) sha256(key, klen, kblk);
    else if (klen > 0) memcpy(kblk, key, klen);
    uint8_t *buf = (uint8_t *)malloc(64 + mlen);
    for (int i = 0; i < 64; i++) buf[i] = (uint8_t)(kblk[i] ^ 0x36u);
    if (mlen > 0) memcpy(buf + 64, msg, mlen);
    uint8_t inner[32];
    sha256(buf, 64 + mlen, inner);
    free(buf);
    uint8_t outer[96];
    for (int i = 0; i < 64; i++) outer[i] = (uint8_t)(kblk[i] ^ 0x5cu);
    memcpy(outer + 64, inner, 32);
    sha256(outer, 96, out);
}

static void hkdf_sha256_32(const uint8_t *salt, size_t slen, const uint8_t *ikm, size_t ilen,
                           const char *info, uint8_t out[32]) {
    uint8_t z32[32] = {0};
    uint8_t prk[32];
    hmac_sha256(slen ? salt : z32, slen ? slen : 32, ikm, ilen, prk);
    size_t infolen = strlen(info);
    uint8_t msg[128];
    memcpy(msg, info, infolen);
    msg[infolen] = 1;
    hmac_sha256(prk, 32, msg, infolen + 1, out);
}

/* ---------- BLAKE2b + Argon2id (RFC 7693 / RFC 9106) ---------- */
static const uint64_t B2B_IV[8] = {
    0x6a09e667f3bcc908ull,0xbb67ae8584caa73bull,0x3c6ef372fe94f82bull,0xa54ff53a5f1d36f1ull,
    0x510e527fade682d1ull,0x9b05688c2b3e6c1full,0x1f83d9abfb41bd6bull,0x5be0cd19137e2179ull
};
static const uint8_t B2B_SIGMA[12][16] = {
    {0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15},{14,10,4,8,9,15,13,6,1,12,0,2,11,7,5,3},
    {11,8,12,0,5,2,15,13,10,14,3,6,7,1,9,4},{7,9,3,1,13,12,11,14,2,6,5,10,4,0,15,8},
    {9,0,5,7,2,4,10,15,14,1,11,12,6,8,3,13},{2,12,6,10,0,11,8,3,4,13,7,5,15,14,1,9},
    {12,5,1,15,14,13,4,10,0,7,6,3,9,2,8,11},{13,11,7,14,12,1,3,9,5,0,15,4,8,6,2,10},
    {6,15,14,9,11,3,0,8,12,2,13,7,1,4,10,5},{10,2,8,4,7,6,1,5,15,11,9,14,3,12,13,0},
    {0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15},{14,10,4,8,9,15,13,6,1,12,0,2,11,7,5,3}
};

#define B2B_G(v,a,b,c,d,x,y) do { \
    v[a] += v[b] + (x); v[d] = rotr64(v[d] ^ v[a], 32); \
    v[c] += v[d];       v[b] = rotr64(v[b] ^ v[c], 24); \
    v[a] += v[b] + (y); v[d] = rotr64(v[d] ^ v[a], 16); \
    v[c] += v[d];       v[b] = rotr64(v[b] ^ v[c], 63); \
} while(0)

static void blake2b_compress(uint64_t h[8], const uint8_t blk[128], uint64_t t, int last) {
    uint64_t m[16], v[16];
    for (int i = 0; i < 16; i++) m[i] = load64_le(blk + i * 8);
    for (int i = 0; i < 8; i++) { v[i] = h[i]; v[i+8] = B2B_IV[i]; }
    v[12] ^= t;
    if (last) v[14] = ~v[14];
    for (int r = 0; r < 12; r++) {
        const uint8_t *s = B2B_SIGMA[r];
        B2B_G(v,0,4,8,12,m[s[0]],m[s[1]]); B2B_G(v,1,5,9,13,m[s[2]],m[s[3]]);
        B2B_G(v,2,6,10,14,m[s[4]],m[s[5]]); B2B_G(v,3,7,11,15,m[s[6]],m[s[7]]);
        B2B_G(v,0,5,10,15,m[s[8]],m[s[9]]); B2B_G(v,1,6,11,12,m[s[10]],m[s[11]]);
        B2B_G(v,2,7,8,13,m[s[12]],m[s[13]]); B2B_G(v,3,4,9,14,m[s[14]],m[s[15]]);
    }
    for (int i = 0; i < 8; i++) h[i] ^= v[i] ^ v[i+8];
}

static void blake2b(const uint8_t *in, size_t inlen, uint8_t *out, size_t outlen) {
    uint64_t h[8];
    memcpy(h, B2B_IV, sizeof(h));
    h[0] ^= 0x01010000ull ^ (uint64_t)outlen;
    size_t off = 0;
    while (inlen - off > 128) {
        blake2b_compress(h, in + off, (uint64_t)(off + 128), 0);
        off += 128;
    }
    uint8_t lastblk[128] = {0};
    if (inlen > off) memcpy(lastblk, in + off, inlen - off);
    blake2b_compress(h, lastblk, (uint64_t)inlen, 1);
    uint8_t full[64];
    for (int i = 0; i < 8; i++) store64_le(full + i * 8, h[i]);
    memcpy(out, full, outlen);
}

static void argon2_hprime(const uint8_t *in, size_t inlen, uint8_t *out, uint32_t outlen) {
    uint8_t *buf = (uint8_t *)malloc(4 + inlen);
    store32_le(buf, outlen);
    memcpy(buf + 4, in, inlen);
    if (outlen <= 64) {
        blake2b(buf, 4 + inlen, out, outlen);
    } else {
        uint32_t r = (outlen + 31u) / 32u - 2u;
        uint8_t v[64];
        blake2b(buf, 4 + inlen, v, 64);
        memcpy(out, v, 32);
        for (uint32_t i = 2; i <= r; i++) {
            blake2b(v, 64, v, 64);
            memcpy(out + (i - 1u) * 32u, v, 32);
        }
        uint32_t rem = outlen - 32u * r;
        blake2b(v, 64, out + r * 32u, rem);
    }
    free(buf);
}

static inline uint64_t fblamka(uint64_t x, uint64_t y) {
    uint64_t m = (uint64_t)(uint32_t)x * (uint64_t)(uint32_t)y;
    return x + y + 2ull * m;
}
#define A2_GB(a,b,c,d) do { \
    a = fblamka(a,b); d = rotr64(d ^ a, 32); \
    c = fblamka(c,d); b = rotr64(b ^ c, 24); \
    a = fblamka(a,b); d = rotr64(d ^ a, 16); \
    c = fblamka(c,d); b = rotr64(b ^ c, 63); \
} while(0)
#define A2_P(v0,v1,v2,v3,v4,v5,v6,v7,v8,v9,v10,v11,v12,v13,v14,v15) do { \
    A2_GB(v0,v4,v8,v12); A2_GB(v1,v5,v9,v13); A2_GB(v2,v6,v10,v14); A2_GB(v3,v7,v11,v15); \
    A2_GB(v0,v5,v10,v15); A2_GB(v1,v6,v11,v12); A2_GB(v2,v7,v8,v13); A2_GB(v3,v4,v9,v14); \
} while(0)

static void argon2_g(uint64_t dst[128], const uint64_t x[128], const uint64_t y[128], int xor_dst) {
    uint64_t r[128], z[128];
    for (int i = 0; i < 128; i++) { r[i] = x[i] ^ y[i]; z[i] = r[i]; }
    for (int i = 0; i < 8; i++) {
        uint64_t *p = z + i * 16;
        A2_P(p[0],p[1],p[2],p[3],p[4],p[5],p[6],p[7],p[8],p[9],p[10],p[11],p[12],p[13],p[14],p[15]);
    }
    for (int i = 0; i < 8; i++) {
        uint64_t *p = z + i * 2;
        A2_P(p[0],p[1],p[16],p[17],p[32],p[33],p[48],p[49],p[64],p[65],p[80],p[81],p[96],p[97],p[112],p[113]);
    }
    if (xor_dst) {
        for (int i = 0; i < 128; i++) dst[i] ^= z[i] ^ r[i];
    } else {
        for (int i = 0; i < 128; i++) dst[i] = z[i] ^ r[i];
    }
}

typedef struct {
    uint64_t *mem;
    uint32_t pass, slice, lane, sl, q, lanes, mprime, passes;
} A2Task;

static void *argon2_slice_worker(void *arg) {
    A2Task *t = (A2Task *)arg;
    uint32_t pass = t->pass, slice = t->slice, lane = t->lane;
    uint32_t sl = t->sl, q = t->q, lanes = t->lanes;
    int indep = (pass == 0 && slice < 2);
    uint64_t zero[128] = {0}, inp[128] = {0}, tmp[128], addr[128];
    uint32_t start = (pass == 0 && slice == 0) ? 2u : 0u;
    if (indep) {
        inp[0] = pass; inp[1] = lane; inp[2] = slice;
        inp[3] = t->mprime; inp[4] = t->passes; inp[5] = 2; inp[6] = 0;
    }
    for (uint32_t idx = start; idx < sl; idx++) {
        uint32_t curr = slice * sl + idx;
        uint32_t prev = (curr == 0) ? (q - 1u) : (curr - 1u);
        uint32_t j1, j2;
        if (indep) {
            if ((idx & 127u) == 0 || (pass == 0 && slice == 0 && idx == 2u)) {
                inp[6]++;
                argon2_g(tmp, zero, inp, 0);
                argon2_g(addr, zero, tmp, 0);
            }
            uint64_t w = addr[idx & 127u];
            j1 = (uint32_t)(w & 0xffffffffu);
            j2 = (uint32_t)(w >> 32);
        } else {
            uint64_t w = t->mem[((size_t)lane * q + prev) * 128u];
            j1 = (uint32_t)(w & 0xffffffffu);
            j2 = (uint32_t)(w >> 32);
        }
        uint32_t ref_lane = (pass == 0 && slice == 0) ? lane : (j2 % lanes);
        uint32_t W;
        if (pass == 0) {
            if (slice == 0) W = idx - 1u;
            else if (ref_lane == lane) W = slice * sl + idx - 1u;
            else W = slice * sl - (idx == 0 ? 1u : 0u);
        } else {
            if (ref_lane == lane) W = q - sl + idx - 1u;
            else W = q - sl - (idx == 0 ? 1u : 0u);
        }
        uint64_t x = ((uint64_t)j1 * (uint64_t)j1) >> 32;
        uint64_t yrel = ((uint64_t)W * x) >> 32;
        uint32_t rel = W - 1u - (uint32_t)yrel;
        uint32_t spos = (pass == 0 || slice == 3) ? 0u : (slice + 1u) * sl;
        uint32_t ref_col = (spos + rel) % q;
        argon2_g(t->mem + ((size_t)lane * q + curr) * 128u,
                 t->mem + ((size_t)lane * q + prev) * 128u,
                 t->mem + ((size_t)ref_lane * q + ref_col) * 128u,
                 pass > 0);
    }
    return NULL;
}

static void argon2id_run(const char *pwd, const char *salt, uint32_t m_kib, uint32_t passes,
                         uint32_t lanes, uint8_t out[32]) {
    uint32_t plen = (uint32_t)strlen(pwd), slen = (uint32_t)strlen(salt);
    uint8_t h0_in[256];
    size_t pos = 0;
    store32_le(h0_in + pos, lanes); pos += 4;
    store32_le(h0_in + pos, 32); pos += 4;
    store32_le(h0_in + pos, m_kib); pos += 4;
    store32_le(h0_in + pos, passes); pos += 4;
    store32_le(h0_in + pos, 19); pos += 4;
    store32_le(h0_in + pos, 2); pos += 4;
    store32_le(h0_in + pos, plen); pos += 4;
    memcpy(h0_in + pos, pwd, plen); pos += plen;
    store32_le(h0_in + pos, slen); pos += 4;
    memcpy(h0_in + pos, salt, slen); pos += slen;
    store32_le(h0_in + pos, 0); pos += 4;
    store32_le(h0_in + pos, 0); pos += 4;
    uint8_t h0[64];
    blake2b(h0_in, pos, h0, 64);

    uint32_t sl = m_kib / (4u * lanes);
    uint32_t q = sl * 4u;
    uint32_t mprime = q * lanes;
    uint64_t *mem = (uint64_t *)calloc((size_t)mprime * 128u, sizeof(uint64_t));
    uint8_t seed[72], blk[1024];
    memcpy(seed, h0, 64);
    for (uint32_t l = 0; l < lanes; l++) {
        for (uint32_t j = 0; j < 2; j++) {
            store32_le(seed + 64, j);
            store32_le(seed + 68, l);
            argon2_hprime(seed, 72, blk, 1024);
            uint64_t *dst = mem + ((size_t)l * q + j) * 128u;
            for (int k = 0; k < 128; k++) dst[k] = load64_le(blk + k * 8);
        }
    }
    for (uint32_t pass = 0; pass < passes; pass++) {
        for (uint32_t slice = 0; slice < 4; slice++) {
            if (lanes == 1) {
                A2Task tk = {mem, pass, slice, 0, sl, q, 1, mprime, passes};
                argon2_slice_worker(&tk);
            } else {
                pthread_t th[16];
                A2Task tk[16];
                for (uint32_t l = 0; l < lanes; l++) {
                    tk[l] = (A2Task){mem, pass, slice, l, sl, q, lanes, mprime, passes};
                    pthread_create(&th[l], NULL, argon2_slice_worker, &tk[l]);
                }
                for (uint32_t l = 0; l < lanes; l++) pthread_join(th[l], NULL);
            }
        }
    }
    uint64_t fin[128];
    memcpy(fin, mem + ((size_t)(q - 1u)) * 128u, 1024);
    for (uint32_t l = 1; l < lanes; l++) {
        const uint64_t *lb = mem + ((size_t)l * q + (q - 1u)) * 128u;
        for (int k = 0; k < 128; k++) fin[k] ^= lb[k];
    }
    for (int k = 0; k < 128; k++) store64_le(blk + k * 8, fin[k]);
    argon2_hprime(blk, 1024, out, 32);
    free(mem);
}

/* ---------- ChaCha20-Poly1305 (RFC 8439) ---------- */
#define CC_QR(a,b,c,d) do { \
    a += b; d = rotl32(d ^ a, 16); c += d; b = rotl32(b ^ c, 12); \
    a += b; d = rotl32(d ^ a, 8);  c += d; b = rotl32(b ^ c, 7); \
} while(0)

static void chacha20_block(const uint8_t key[32], uint32_t ctr, const uint8_t nonce[12], uint8_t out[64]) {
    uint32_t st[16] = {
        0x61707865u, 0x3320646eu, 0x79622d32u, 0x6b206574u,
        load32_le(key), load32_le(key+4), load32_le(key+8), load32_le(key+12),
        load32_le(key+16), load32_le(key+20), load32_le(key+24), load32_le(key+28),
        ctr, load32_le(nonce), load32_le(nonce+4), load32_le(nonce+8)
    };
    uint32_t x[16];
    memcpy(x, st, sizeof(st));
    for (int i = 0; i < 10; i++) {
        CC_QR(x[0],x[4],x[8],x[12]);  CC_QR(x[1],x[5],x[9],x[13]);
        CC_QR(x[2],x[6],x[10],x[14]); CC_QR(x[3],x[7],x[11],x[15]);
        CC_QR(x[0],x[5],x[10],x[15]); CC_QR(x[1],x[6],x[11],x[12]);
        CC_QR(x[2],x[7],x[8],x[13]);  CC_QR(x[3],x[4],x[9],x[14]);
    }
    for (int i = 0; i < 16; i++) store32_le(out + i * 4, x[i] + st[i]);
}

static void chacha20_xor(const uint8_t key[32], uint32_t ctr, const uint8_t nonce[12],
                         const uint8_t *in, uint8_t *out, size_t len) {
    uint8_t ks[64];
    size_t off = 0;
    while (off < len) {
        chacha20_block(key, ctr++, nonce, ks);
        size_t take = (len - off < 64) ? (len - off) : 64;
        for (size_t i = 0; i < take; i++) out[off + i] = (uint8_t)(in[off + i] ^ ks[i]);
        off += take;
    }
}

typedef struct { uint32_t r[5], s[4], h[5], pad[4]; } Poly1305;

static void poly1305_init(Poly1305 *st, const uint8_t key[32]) {
    st->r[0] = (load32_le(key + 0)) & 0x3ffffffu;
    st->r[1] = (load32_le(key + 3) >> 2) & 0x3ffff03u;
    st->r[2] = (load32_le(key + 6) >> 4) & 0x3ffc0ffu;
    st->r[3] = (load32_le(key + 9) >> 6) & 0x3f03fffu;
    st->r[4] = (load32_le(key + 12) >> 8) & 0x00fffffu;
    for (int i = 0; i < 4; i++) st->s[i] = st->r[i + 1] * 5u;
    for (int i = 0; i < 5; i++) st->h[i] = 0;
    for (int i = 0; i < 4; i++) st->pad[i] = load32_le(key + 16 + i * 4);
}

static void poly1305_block(Poly1305 *st, const uint8_t b[16]) {
    uint32_t h0 = st->h[0] + (load32_le(b + 0) & 0x3ffffffu);
    uint32_t h1 = st->h[1] + ((load32_le(b + 3) >> 2) & 0x3ffffffu);
    uint32_t h2 = st->h[2] + ((load32_le(b + 6) >> 4) & 0x3ffffffu);
    uint32_t h3 = st->h[3] + ((load32_le(b + 9) >> 6) & 0x3ffffffu);
    uint32_t h4 = st->h[4] + ((load32_le(b + 12) >> 8) | (1u << 24));
    uint32_t r0=st->r[0],r1=st->r[1],r2=st->r[2],r3=st->r[3],r4=st->r[4];
    uint32_t s1=st->s[0],s2=st->s[1],s3=st->s[2],s4=st->s[3];
    uint64_t d0 = (uint64_t)h0*r0 + (uint64_t)h1*s4 + (uint64_t)h2*s3 + (uint64_t)h3*s2 + (uint64_t)h4*s1;
    uint64_t d1 = (uint64_t)h0*r1 + (uint64_t)h1*r0 + (uint64_t)h2*s4 + (uint64_t)h3*s3 + (uint64_t)h4*s2;
    uint64_t d2 = (uint64_t)h0*r2 + (uint64_t)h1*r1 + (uint64_t)h2*r0 + (uint64_t)h3*s4 + (uint64_t)h4*s3;
    uint64_t d3 = (uint64_t)h0*r3 + (uint64_t)h1*r2 + (uint64_t)h2*r1 + (uint64_t)h3*r0 + (uint64_t)h4*s4;
    uint64_t d4 = (uint64_t)h0*r4 + (uint64_t)h1*r3 + (uint64_t)h2*r2 + (uint64_t)h3*r1 + (uint64_t)h4*r0;
    uint32_t c;
    c = (uint32_t)(d0 >> 26); h0 = (uint32_t)d0 & 0x3ffffffu; d1 += c;
    c = (uint32_t)(d1 >> 26); h1 = (uint32_t)d1 & 0x3ffffffu; d2 += c;
    c = (uint32_t)(d2 >> 26); h2 = (uint32_t)d2 & 0x3ffffffu; d3 += c;
    c = (uint32_t)(d3 >> 26); h3 = (uint32_t)d3 & 0x3ffffffu; d4 += c;
    c = (uint32_t)(d4 >> 26); h4 = (uint32_t)d4 & 0x3ffffffu; h0 += c * 5u;
    c = h0 >> 26; h0 &= 0x3ffffffu; h1 += c;
    st->h[0]=h0; st->h[1]=h1; st->h[2]=h2; st->h[3]=h3; st->h[4]=h4;
}

static void poly1305_update_padded(Poly1305 *st, const uint8_t *m, size_t len) {
    size_t off = 0;
    while (off + 16 <= len) { poly1305_block(st, m + off); off += 16; }
    if (off < len) {
        uint8_t b[16] = {0};
        memcpy(b, m + off, len - off);
        poly1305_block(st, b);
    }
}

static void poly1305_finish(Poly1305 *st, uint8_t tag[16]) {
    uint32_t h0=st->h[0],h1=st->h[1],h2=st->h[2],h3=st->h[3],h4=st->h[4],c;
    c = h1 >> 26; h1 &= 0x3ffffffu; h2 += c;
    c = h2 >> 26; h2 &= 0x3ffffffu; h3 += c;
    c = h3 >> 26; h3 &= 0x3ffffffu; h4 += c;
    c = h4 >> 26; h4 &= 0x3ffffffu; h0 += c * 5u;
    c = h0 >> 26; h0 &= 0x3ffffffu; h1 += c;
    uint32_t g0 = h0 + 5u; c = g0 >> 26; g0 &= 0x3ffffffu;
    uint32_t g1 = h1 + c;  c = g1 >> 26; g1 &= 0x3ffffffu;
    uint32_t g2 = h2 + c;  c = g2 >> 26; g2 &= 0x3ffffffu;
    uint32_t g3 = h3 + c;  c = g3 >> 26; g3 &= 0x3ffffffu;
    uint32_t g4 = h4 + c - (1u << 26);
    uint32_t mask = (g4 >> 31) - 1u;
    h0 = (h0 & ~mask) | (g0 & mask); h1 = (h1 & ~mask) | (g1 & mask);
    h2 = (h2 & ~mask) | (g2 & mask); h3 = (h3 & ~mask) | (g3 & mask);
    h4 = (h4 & ~mask) | (g4 & mask);
    uint64_t f;
    f = (uint64_t)((h0) | (h1 << 26)) + st->pad[0]; store32_le(tag + 0, (uint32_t)f);
    f = (uint64_t)((h1 >> 6) | (h2 << 20)) + st->pad[1] + (f >> 32); store32_le(tag + 4, (uint32_t)f);
    f = (uint64_t)((h2 >> 12) | (h3 << 14)) + st->pad[2] + (f >> 32); store32_le(tag + 8, (uint32_t)f);
    f = (uint64_t)((h3 >> 18) | (h4 << 8)) + st->pad[3] + (f >> 32); store32_le(tag + 12, (uint32_t)f);
}

static void aead_seal(const uint8_t key[32], const uint8_t nonce[12],
                      const uint8_t *ad, size_t adlen, const uint8_t *pt, size_t ptlen, uint8_t *ct_tag) {
    uint8_t otk[64];
    chacha20_block(key, 0, nonce, otk);
    chacha20_xor(key, 1, nonce, pt, ct_tag, ptlen);
    Poly1305 p;
    poly1305_init(&p, otk);
    poly1305_update_padded(&p, ad, adlen);
    poly1305_update_padded(&p, ct_tag, ptlen);
    uint8_t lens[16];
    store64_le(lens, (uint64_t)adlen); store64_le(lens + 8, (uint64_t)ptlen);
    poly1305_block(&p, lens);
    poly1305_finish(&p, ct_tag + ptlen);
}

static int aead_open(const uint8_t key[32], const uint8_t nonce[12],
                     const uint8_t *ad, size_t adlen, const uint8_t *ct_tag, size_t total, uint8_t *pt) {
    if (total < 16) return 0;
    size_t ctlen = total - 16;
    uint8_t otk[64], exp_tag[16];
    chacha20_block(key, 0, nonce, otk);
    Poly1305 p;
    poly1305_init(&p, otk);
    poly1305_update_padded(&p, ad, adlen);
    poly1305_update_padded(&p, ct_tag, ctlen);
    uint8_t lens[16];
    store64_le(lens, (uint64_t)adlen); store64_le(lens + 8, (uint64_t)ctlen);
    poly1305_block(&p, lens);
    poly1305_finish(&p, exp_tag);
    if (!ct_eq(exp_tag, ct_tag + ctlen, 16)) return 0;
    chacha20_xor(key, 1, nonce, ct_tag, pt, ctlen);
    return 1;
}

/* ---------- X25519 (RFC 7748, 5x51-bit __uint128_t field) ---------- */
typedef uint64_t fe[5];
static const uint64_t MASK51 = (1ull << 51) - 1ull;

static void fe_load(fe h, const uint8_t s[32]) {
    uint64_t t0 = load64_le(s), t1 = load64_le(s + 8), t2 = load64_le(s + 16), t3 = load64_le(s + 24);
    h[0] = t0 & MASK51;
    h[1] = ((t0 >> 51) | (t1 << 13)) & MASK51;
    h[2] = ((t1 >> 38) | (t2 << 26)) & MASK51;
    h[3] = ((t2 >> 25) | (t3 << 39)) & MASK51;
    h[4] = (t3 >> 12) & MASK51;
}
static void fe_add(fe out, const fe a, const fe b) { for (int i = 0; i < 5; i++) out[i] = a[i] + b[i]; }
static void fe_sub(fe out, const fe a, const fe b) {
    out[0] = (a[0] + 0xfffffffffffdaull) - b[0];
    for (int i = 1; i < 5; i++) out[i] = (a[i] + 0xffffffffffffeull) - b[i];
}
static void fe_mul(fe out, const fe f, const fe g) {
    typedef unsigned __int128 u128;
    uint64_t f0=f[0],f1=f[1],f2=f[2],f3=f[3],f4=f[4];
    uint64_t g0=g[0],g1=g[1],g2=g[2],g3=g[3],g4=g[4];
    uint64_t g1_19=g1*19, g2_19=g2*19, g3_19=g3*19, g4_19=g4*19;
    u128 h0 = (u128)f0*g0 + (u128)f1*g4_19 + (u128)f2*g3_19 + (u128)f3*g2_19 + (u128)f4*g1_19;
    u128 h1 = (u128)f0*g1 + (u128)f1*g0    + (u128)f2*g4_19 + (u128)f3*g3_19 + (u128)f4*g2_19;
    u128 h2 = (u128)f0*g2 + (u128)f1*g1    + (u128)f2*g0    + (u128)f3*g4_19 + (u128)f4*g3_19;
    u128 h3 = (u128)f0*g3 + (u128)f1*g2    + (u128)f2*g1    + (u128)f3*g0    + (u128)f4*g4_19;
    u128 h4 = (u128)f0*g4 + (u128)f1*g3    + (u128)f2*g2    + (u128)f3*g1    + (u128)f4*g0;
    uint64_t c;
    c = (uint64_t)(h0 >> 51); out[0] = (uint64_t)h0 & MASK51; h1 += c;
    c = (uint64_t)(h1 >> 51); out[1] = (uint64_t)h1 & MASK51; h2 += c;
    c = (uint64_t)(h2 >> 51); out[2] = (uint64_t)h2 & MASK51; h3 += c;
    c = (uint64_t)(h3 >> 51); out[3] = (uint64_t)h3 & MASK51; h4 += c;
    c = (uint64_t)(h4 >> 51); out[4] = (uint64_t)h4 & MASK51; out[0] += c * 19u;
    c = out[0] >> 51; out[0] &= MASK51; out[1] += c;
}
static void fe_sq(fe out, const fe f) { fe_mul(out, f, f); }
static void fe_a24(fe out, const fe a) {
    typedef unsigned __int128 u128;
    u128 t0 = (u128)a[0]*121665u, t1 = (u128)a[1]*121665u, t2 = (u128)a[2]*121665u,
         t3 = (u128)a[3]*121665u, t4 = (u128)a[4]*121665u;
    uint64_t c;
    c = (uint64_t)(t0 >> 51); out[0] = (uint64_t)t0 & MASK51; t1 += c;
    c = (uint64_t)(t1 >> 51); out[1] = (uint64_t)t1 & MASK51; t2 += c;
    c = (uint64_t)(t2 >> 51); out[2] = (uint64_t)t2 & MASK51; t3 += c;
    c = (uint64_t)(t3 >> 51); out[3] = (uint64_t)t3 & MASK51; t4 += c;
    c = (uint64_t)(t4 >> 51); out[4] = (uint64_t)t4 & MASK51; out[0] += c * 19u;
    c = out[0] >> 51; out[0] &= MASK51; out[1] += c;
}
static void fe_cswap(fe a, fe b, uint64_t swap) {
    uint64_t m = 0ull - swap;
    for (int i = 0; i < 5; i++) { uint64_t t = m & (a[i] ^ b[i]); a[i] ^= t; b[i] ^= t; }
}
static void fe_inv(fe out, const fe z) {
    fe t0, t1, t2, t3;
    fe_sq(t0, z); fe_sq(t1, t0); fe_sq(t1, t1); fe_mul(t1, z, t1);
    fe_mul(t0, t0, t1); fe_sq(t2, t0); fe_mul(t1, t1, t2);
    fe_sq(t2, t1); for (int i = 1; i < 5; i++) fe_sq(t2, t2); fe_mul(t1, t2, t1);
    fe_sq(t2, t1); for (int i = 1; i < 10; i++) fe_sq(t2, t2); fe_mul(t2, t2, t1);
    fe_sq(t3, t2); for (int i = 1; i < 20; i++) fe_sq(t3, t3); fe_mul(t2, t3, t2);
    fe_sq(t2, t2); for (int i = 1; i < 10; i++) fe_sq(t2, t2); fe_mul(t1, t2, t1);
    fe_sq(t2, t1); for (int i = 1; i < 50; i++) fe_sq(t2, t2); fe_mul(t2, t2, t1);
    fe_sq(t3, t2); for (int i = 1; i < 100; i++) fe_sq(t3, t3); fe_mul(t2, t3, t2);
    fe_sq(t2, t2); for (int i = 1; i < 50; i++) fe_sq(t2, t2); fe_mul(t1, t2, t1);
    fe_sq(t1, t1); for (int i = 1; i < 5; i++) fe_sq(t1, t1); fe_mul(out, t1, t0);
}
static void fe_to_bytes(uint8_t s[32], const fe h) {
    uint64_t t[5]; memcpy(t, h, sizeof(t));
    for (int k = 0; k < 2; k++) {
        uint64_t c = t[0] >> 51; t[0] &= MASK51; t[1] += c;
        c = t[1] >> 51; t[1] &= MASK51; t[2] += c;
        c = t[2] >> 51; t[2] &= MASK51; t[3] += c;
        c = t[3] >> 51; t[3] &= MASK51; t[4] += c;
        c = t[4] >> 51; t[4] &= MASK51; t[0] += c * 19u;
    }
    uint64_t q = (t[0] + 19u) >> 51;
    q = (t[1] + q) >> 51; q = (t[2] + q) >> 51; q = (t[3] + q) >> 51; q = (t[4] + q) >> 51;
    t[0] += 19u * q;
    uint64_t c = t[0] >> 51; t[0] &= MASK51; t[1] += c;
    c = t[1] >> 51; t[1] &= MASK51; t[2] += c;
    c = t[2] >> 51; t[2] &= MASK51; t[3] += c;
    c = t[3] >> 51; t[3] &= MASK51; t[4] += c; t[4] &= MASK51;
    store64_le(s + 0,  t[0] | (t[1] << 51));
    store64_le(s + 8,  (t[1] >> 13) | (t[2] << 38));
    store64_le(s + 16, (t[2] >> 26) | (t[3] << 25));
    store64_le(s + 24, (t[3] >> 39) | (t[4] << 12));
}
static void x25519(uint8_t out[32], const uint8_t scalar[32], const uint8_t uin[32]) {
    uint8_t e[32]; memcpy(e, scalar, 32);
    e[0] &= 248; e[31] &= 127; e[31] |= 64;
    fe x1, x2 = {1,0,0,0,0}, z2 = {0}, x3, z3 = {1,0,0,0,0};
    fe_load(x1, uin); memcpy(x3, x1, sizeof(fe));
    uint64_t swap = 0;
    for (int t = 254; t >= 0; t--) {
        uint64_t kt = (uint64_t)((e[t >> 3] >> (t & 7)) & 1);
        swap ^= kt; fe_cswap(x2, x3, swap); fe_cswap(z2, z3, swap); swap = kt;
        fe a, aa, b, bb, ee, c, d, da, cb, t0, t1;
        fe_add(a, x2, z2); fe_sq(aa, a); fe_sub(b, x2, z2); fe_sq(bb, b);
        fe_sub(ee, aa, bb); fe_add(c, x3, z3); fe_sub(d, x3, z3);
        fe_mul(da, d, a); fe_mul(cb, c, b);
        fe_add(t0, da, cb); fe_sq(x3, t0);
        fe_sub(t1, da, cb); fe_sq(t1, t1); fe_mul(z3, x1, t1);
        fe_mul(x2, aa, bb); fe_a24(t0, ee); fe_add(t0, aa, t0); fe_mul(z2, ee, t0);
    }
    fe_cswap(x2, x3, swap); fe_cswap(z2, z3, swap);
    fe zi, r; fe_inv(zi, z2); fe_mul(r, x2, zi); fe_to_bytes(out, r);
}
static void x25519_base(uint8_t out[32], const uint8_t scalar[32]) {
    uint8_t g[32] = {9};
    x25519(out, scalar, g);
}

/* ---------- Noise_XX_25519_ChaChaPoly_SHA256 ---------- */
typedef struct { uint8_t k[32]; int has_k; uint64_t n; } NoiseCS;
typedef struct { NoiseCS cs; uint8_t ck[32], h[32]; } NoiseSS;

static void noise_nonce(uint64_t n, uint8_t out[12]) {
    memset(out, 0, 4); store64_le(out + 4, n);
}
static void noise_mix_hash(NoiseSS *ss, const uint8_t *d, size_t len) {
    uint8_t *buf = (uint8_t *)malloc(32 + len);
    memcpy(buf, ss->h, 32); if (len) memcpy(buf + 32, d, len);
    sha256(buf, 32 + len, ss->h);
    free(buf);
}
static void noise_hkdf2(const uint8_t ck[32], const uint8_t *ikm, size_t ilen, uint8_t o1[32], uint8_t o2[32]) {
    uint8_t tk[32], m1[1] = {1}, m2[33];
    hmac_sha256(ck, 32, ikm, ilen, tk);
    hmac_sha256(tk, 32, m1, 1, o1);
    memcpy(m2, o1, 32); m2[32] = 2;
    hmac_sha256(tk, 32, m2, 33, o2);
}
static void noise_mix_key(NoiseSS *ss, const uint8_t ikm[32]) {
    noise_hkdf2(ss->ck, ikm, 32, ss->ck, ss->cs.k);
    ss->cs.has_k = 1; ss->cs.n = 0;
}
static size_t noise_enc_hash(NoiseSS *ss, const uint8_t *pt, size_t len, uint8_t *out) {
    size_t olen = len;
    if (ss->cs.has_k) {
        uint8_t nn[12]; noise_nonce(ss->cs.n++, nn);
        aead_seal(ss->cs.k, nn, ss->h, 32, pt, len, out);
        olen = len + 16;
    } else if (len) memcpy(out, pt, len);
    noise_mix_hash(ss, out, olen);
    return olen;
}
static int noise_dec_hash(NoiseSS *ss, const uint8_t *ct, size_t len, uint8_t *out) {
    if (ss->cs.has_k) {
        uint8_t nn[12]; noise_nonce(ss->cs.n++, nn);
        if (!aead_open(ss->cs.k, nn, ss->h, 32, ct, len, out)) return 0;
    } else if (len) memcpy(out, ct, len);
    noise_mix_hash(ss, ct, len);
    return 1;
}
static void noise_xx_handshake(const uint8_t is_pr[32], const uint8_t is_pu[32],
                               const uint8_t rs_pr[32], const uint8_t rs_pu[32],
                               const uint8_t ie_pr[32], const uint8_t re_pr[32],
                               NoiseCS *i_send, NoiseCS *r_recv, uint8_t h_out[32]) {
    static const char proto[33] = "Noise_XX_25519_ChaChaPoly_SHA256";
    NoiseSS I = {0}, R = {0};
    memcpy(I.h, proto, 32); memcpy(I.ck, proto, 32);
    memcpy(R.h, proto, 32); memcpy(R.ck, proto, 32);
    noise_mix_hash(&I, (const uint8_t *)"bench", 5);
    noise_mix_hash(&R, (const uint8_t *)"bench", 5);
    uint8_t ie_pu[32], re_pu[32], dh[32], msg[128], dec[64];
    x25519_base(ie_pu, ie_pr);
    /* msg 0: -> e */
    memcpy(msg, ie_pu, 32); noise_mix_hash(&I, ie_pu, 32); noise_enc_hash(&I, NULL, 0, msg + 32);
    noise_mix_hash(&R, msg, 32); noise_dec_hash(&R, msg + 32, 0, dec);
    /* msg 1: <- e, ee, s, es */
    x25519_base(re_pu, re_pr);
    memcpy(msg, re_pu, 32); noise_mix_hash(&R, re_pu, 32);
    x25519(dh, re_pr, ie_pu); noise_mix_key(&R, dh);
    size_t slen = noise_enc_hash(&R, rs_pu, 32, msg + 32);
    x25519(dh, rs_pr, ie_pu); noise_mix_key(&R, dh);
    size_t plen = noise_enc_hash(&R, NULL, 0, msg + 32 + slen);
    /* I reads msg 1 */
    noise_mix_hash(&I, msg, 32);
    x25519(dh, ie_pr, msg); noise_mix_key(&I, dh);
    uint8_t rrs[32]; noise_dec_hash(&I, msg + 32, slen, rrs);
    x25519(dh, ie_pr, rrs); noise_mix_key(&I, dh);
    noise_dec_hash(&I, msg + 32 + slen, plen, dec);
    /* msg 2: -> s, se */
    slen = noise_enc_hash(&I, is_pu, 32, msg);
    x25519(dh, is_pr, re_pu); noise_mix_key(&I, dh);
    plen = noise_enc_hash(&I, NULL, 0, msg + slen);
    /* R reads msg 2 */
    uint8_t ris[32]; noise_dec_hash(&R, msg, slen, ris);
    x25519(dh, re_pr, ris); noise_mix_key(&R, dh);
    noise_dec_hash(&R, msg + slen, plen, dec);
    uint8_t dummy[32];
    noise_hkdf2(I.ck, (const uint8_t *)"", 0, i_send->k, dummy); i_send->has_k = 1; i_send->n = 0;
    noise_hkdf2(R.ck, (const uint8_t *)"", 0, r_recv->k, dummy); r_recv->has_k = 1; r_recv->n = 0;
    memcpy(h_out, R.h, 32);
}

/* ---------- age v1 X25519 + STREAM ---------- */
static const char B64[] = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
static size_t b64_np_enc(const uint8_t *in, size_t n, char *out) {
    size_t j = 0;
    for (size_t i = 0; i < n; i += 3) {
        uint32_t a = in[i], b = (i + 1 < n) ? in[i + 1] : 0, c = (i + 2 < n) ? in[i + 2] : 0;
        out[j++] = B64[a >> 2];
        out[j++] = B64[((a & 3u) << 4) | (b >> 4)];
        if (i + 1 < n) out[j++] = B64[((b & 15u) << 2) | (c >> 6)];
        if (i + 2 < n) out[j++] = B64[c & 63u];
    }
    out[j] = 0;
    return j;
}
static int b64_idx(int c) {
    if (c >= 'A' && c <= 'Z') return c - 'A';
    if (c >= 'a' && c <= 'z') return c - 'a' + 26;
    if (c >= '0' && c <= '9') return c - '0' + 52;
    if (c == '+') return 62;
    if (c == '/') return 63;
    return -1;
}
static size_t b64_np_dec(const char *s, size_t n, uint8_t *out) {
    size_t j = 0;
    for (size_t i = 0; i < n; i += 4) {
        size_t rem = n - i;
        int a = b64_idx((unsigned char)s[i]), b = b64_idx((unsigned char)s[i + 1]);
        out[j++] = (uint8_t)((a << 2) | (b >> 4));
        if (rem >= 3) {
            int c = b64_idx((unsigned char)s[i + 2]);
            out[j++] = (uint8_t)(((b & 15) << 4) | (c >> 2));
            if (rem >= 4) {
                int d = b64_idx((unsigned char)s[i + 3]);
                out[j++] = (uint8_t)(((c & 3) << 6) | d);
            }
        }
    }
    return j;
}

static size_t age_encrypt(const uint8_t rec_pub[32], const uint8_t *pt, size_t ptlen,
                          const uint8_t fk[16], const uint8_t eph_sec[32], const uint8_t pnonce[16], uint8_t *out) {
    uint8_t eph_pub[32], sh[32], salt[64], wk[32], wrapped[32], z12[12] = {0};
    x25519_base(eph_pub, eph_sec);
    x25519(sh, eph_sec, rec_pub);
    memcpy(salt, eph_pub, 32); memcpy(salt + 32, rec_pub, 32);
    hkdf_sha256_32(salt, 64, sh, 32, "age-encryption.org/v1/X25519", wk);
    aead_seal(wk, z12, NULL, 0, fk, 16, wrapped);
    char eph_b64[64], wr_b64[64], mac_b64[64], hdr_no_mac[256];
    b64_np_enc(eph_pub, 32, eph_b64);
    b64_np_enc(wrapped, 32, wr_b64);
    int hlen = snprintf(hdr_no_mac, sizeof(hdr_no_mac), "age-encryption.org/v1\n-> X25519 %s\n%s\n---", eph_b64, wr_b64);
    uint8_t mk[32], mac[32];
    hkdf_sha256_32(NULL, 0, fk, 16, "header", mk);
    hmac_sha256(mk, 32, (const uint8_t *)hdr_no_mac, (size_t)hlen, mac);
    b64_np_enc(mac, 32, mac_b64);
    size_t pos = 0;
    memcpy(out + pos, hdr_no_mac, (size_t)hlen); pos += (size_t)hlen;
    out[pos++] = ' '; memcpy(out + pos, mac_b64, 43); pos += 43; out[pos++] = '\n';
    memcpy(out + pos, pnonce, 16); pos += 16;
    uint8_t pk[32];
    hkdf_sha256_32(pnonce, 16, fk, 16, "payload", pk);
    size_t off = 0; uint64_t ctr = 0;
    for (;;) {
        size_t take = (ptlen - off > 65536) ? 65536 : (ptlen - off);
        int fin = (off + take == ptlen);
        uint8_t nn[12] = {0};
        store32_be(nn + 3, (uint32_t)(ctr >> 32));
        store32_be(nn + 7, (uint32_t)(ctr & 0xffffffffu));
        nn[11] = (uint8_t)(fin ? 1 : 0);
        aead_seal(pk, nn, NULL, 0, pt + off, take, out + pos);
        pos += take + 16;
        if (fin) break;
        off += take; ctr++;
    }
    return pos;
}

static size_t age_decrypt(const uint8_t id_sec[32], const uint8_t id_pub[32],
                          const uint8_t *ct, size_t ctlen, uint8_t *out) {
    const char *s = (const char *)ct;
    const char *l1 = strchr(s, '\n');
    const char *l2 = strchr(l1 + 1, '\n');
    const char *l3 = strchr(l2 + 1, '\n');
    const char *l4 = strchr(l3 + 1, '\n');
    uint8_t eph_pub[32], wrapped[32], mac[32], sh[32], salt[64], wk[32], fk[16], z12[12] = {0};
    b64_np_dec(l1 + 1 + 10, 43, eph_pub);
    b64_np_dec(l2 + 1, 43, wrapped);
    b64_np_dec(l3 + 1 + 4, 43, mac);
    x25519(sh, id_sec, eph_pub);
    memcpy(salt, eph_pub, 32); memcpy(salt + 32, id_pub, 32);
    hkdf_sha256_32(salt, 64, sh, 32, "age-encryption.org/v1/X25519", wk);
    if (!aead_open(wk, z12, NULL, 0, wrapped, 32, fk)) abort();
    uint8_t mk[32], emac[32];
    hkdf_sha256_32(NULL, 0, fk, 16, "header", mk);
    hmac_sha256(mk, 32, ct, (size_t)((l3 + 1 + 3) - s), emac);
    if (!ct_eq(mac, emac, 32)) abort();
    size_t pos = (size_t)((l4 + 1) - s);
    uint8_t pk[32];
    hkdf_sha256_32(ct + pos, 16, fk, 16, "payload", pk);
    pos += 16;
    size_t out_pos = 0; uint64_t ctr = 0;
    while (pos < ctlen) {
        size_t rem = ctlen - pos;
        int fin = (rem <= 65552);
        size_t take = fin ? rem : 65552;
        uint8_t nn[12] = {0};
        store32_be(nn + 3, (uint32_t)(ctr >> 32));
        store32_be(nn + 7, (uint32_t)(ctr & 0xffffffffu));
        nn[11] = (uint8_t)(fin ? 1 : 0);
        if (!aead_open(pk, nn, NULL, 0, ct + pos, take, out + out_pos)) abort();
        out_pos += take - 16; pos += take; ctr++;
    }
    return out_pos;
}

static void key32(uint8_t out[32], uint32_t seed) {
    for (uint32_t i = 0; i < 32; i++) out[i] = (uint8_t)((i * 37u + seed) & 0xffu);
}
static uint8_t *make_payload_10m(void) {
    uint8_t *p = (uint8_t *)malloc(10485760);
    for (size_t i = 0; i < 10485760; i++) p[i] = (uint8_t)((i * 131u + 17u) & 0xffu);
    return p;
}
static void print_hex(const uint8_t *b, size_t n) {
    for (size_t i = 0; i < n; i++) printf("%02x", b[i]);
}

int main(int argc, char **argv) {
    const char *act = (argc > 1) ? argv[1] : "verify";
    if (strcmp(act, "verify") == 0) {
        uint8_t a1[32], a4[32], h[32];
        argon2id_run("correct horse battery staple", "0123456789abcdef", 65536, 1, 1, a1);
        argon2id_run("correct horse battery staple", "0123456789abcdef", 65536, 1, 4, a4);
        uint8_t is_pr[32], is_pu[32], rs_pr[32], rs_pu[32], ie_pr[32], re_pr[32];
        key32(is_pr,1); key32(rs_pr,2); key32(ie_pr,3); key32(re_pr,4);
        x25519_base(is_pu, is_pr); x25519_base(rs_pu, rs_pr);
        NoiseCS isend, rrecv;
        for (int i = 0; i < 10; i++) noise_xx_handshake(is_pr, is_pu, rs_pr, rs_pu, ie_pr, re_pr, &isend, &rrecv, h);
        uint8_t *pt10 = make_payload_10m();
        uint8_t *ctbuf = (uint8_t *)malloc(65535), *ptbuf = (uint8_t *)malloc(65535);
        for (int i = 0; i < 160; i++) {
            uint8_t nn[12]; noise_nonce(isend.n++, nn);
            aead_seal(isend.k, nn, NULL, 0, pt10, 65512, ctbuf);
            noise_nonce(rrecv.n++, nn);
            if (!aead_open(rrecv.k, nn, NULL, 0, ctbuf, 65528, ptbuf)) abort();
        }
        uint8_t *comb = (uint8_t *)malloc(65528 + 65512), nt_h[32];
        memcpy(comb, ctbuf, 65528); memcpy(comb + 65528, ptbuf, 65512);
        sha256(comb, 65528 + 65512, nt_h);
        free(comb); free(ctbuf); free(ptbuf);
        uint8_t ap[32], apu[32], ae[32], afk[32], an[32];
        key32(ap,10); key32(ae,11); key32(afk,12); key32(an,13);
        x25519_base(apu, ap);
        uint8_t *age_ct = (uint8_t *)malloc(10485760 + 8192);
        uint8_t *age_pt = (uint8_t *)malloc(10485760);
        size_t alen = age_encrypt(apu, pt10, 10485760, afk, ae, an, age_ct);
        size_t dlen = age_decrypt(ap, apu, age_ct, alen, age_pt);
        uint8_t h_enc[32], h_dec[32];
        sha256(age_ct, alen, h_enc); sha256(age_pt, dlen, h_dec);
        printf("argon2_p1="); print_hex(a1, 32); printf("\n");
        printf("argon2_p4="); print_hex(a4, 32); printf("\n");
        printf("noise_hs=");  print_hex(h, 32);  printf("\n");
        printf("noise_tr=");  print_hex(nt_h, 32); printf("\n");
        printf("age_enc=");   print_hex(h_enc, 32); printf("\n");
        printf("age_dec=");   print_hex(h_dec, 32); printf("\n");
        free(pt10); free(age_ct); free(age_pt);
        return 0;
    }
    if (strcmp(act, "argon2_p1") == 0) {
        uint8_t out[32];
        double t0 = now_ms();
        argon2id_run("correct horse battery staple", "0123456789abcdef", 65536, 1, 1, out);
        printf("%.3f\n", now_ms() - t0);
        return out[0] == 0x99 ? 1 : 0;
    }
    if (strcmp(act, "argon2_p4") == 0) {
        uint8_t out[32];
        double t0 = now_ms();
        argon2id_run("correct horse battery staple", "0123456789abcdef", 65536, 1, 4, out);
        printf("%.3f\n", now_ms() - t0);
        return out[0] == 0x99 ? 1 : 0;
    }
    if (strcmp(act, "noise_hs") == 0) {
        uint8_t is_pr[32], is_pu[32], rs_pr[32], rs_pu[32], ie_pr[32], re_pr[32], h[32];
        key32(is_pr,1); key32(rs_pr,2); key32(ie_pr,3); key32(re_pr,4);
        x25519_base(is_pu, is_pr); x25519_base(rs_pu, rs_pr);
        NoiseCS isend, rrecv;
        double t0 = now_ms();
        for (int i = 0; i < 1000; i++) noise_xx_handshake(is_pr, is_pu, rs_pr, rs_pu, ie_pr, re_pr, &isend, &rrecv, h);
        printf("%.3f\n", now_ms() - t0);
        return h[0] == 0xff && h[1] == 0xff ? 1 : 0;
    }
    if (strcmp(act, "noise_tr") == 0) {
        uint8_t is_pr[32], is_pu[32], rs_pr[32], rs_pu[32], ie_pr[32], re_pr[32], h[32];
        key32(is_pr,1); key32(rs_pr,2); key32(ie_pr,3); key32(re_pr,4);
        x25519_base(is_pu, is_pr); x25519_base(rs_pu, rs_pr);
        NoiseCS isend, rrecv;
        noise_xx_handshake(is_pr, is_pu, rs_pr, rs_pu, ie_pr, re_pr, &isend, &rrecv, h);
        uint8_t *pt10 = make_payload_10m();
        uint8_t *ctbuf = (uint8_t *)malloc(65535), *ptbuf = (uint8_t *)malloc(65535);
        double t0 = now_ms();
        for (int i = 0; i < 160; i++) {
            uint8_t nn[12]; noise_nonce(isend.n++, nn);
            aead_seal(isend.k, nn, NULL, 0, pt10, 65512, ctbuf);
            noise_nonce(rrecv.n++, nn);
            if (!aead_open(rrecv.k, nn, NULL, 0, ctbuf, 65528, ptbuf)) abort();
        }
        printf("%.3f\n", now_ms() - t0);
        free(pt10); free(ctbuf); free(ptbuf);
        return 0;
    }
    if (strcmp(act, "age_enc") == 0 || strcmp(act, "age_dec") == 0) {
        uint8_t ap[32], apu[32], ae[32], afk[32], an[32];
        key32(ap,10); key32(ae,11); key32(afk,12); key32(an,13);
        x25519_base(apu, ap);
        uint8_t *pt10 = make_payload_10m();
        uint8_t *age_ct = (uint8_t *)malloc(10485760 + 8192);
        if (strcmp(act, "age_enc") == 0) {
            double t0 = now_ms();
            size_t alen = age_encrypt(apu, pt10, 10485760, afk, ae, an, age_ct);
            printf("%.3f\n", now_ms() - t0);
            free(pt10); free(age_ct);
            return alen == 0 ? 1 : 0;
        } else {
            size_t alen = age_encrypt(apu, pt10, 10485760, afk, ae, an, age_ct);
            uint8_t *age_pt = (uint8_t *)malloc(10485760);
            double t0 = now_ms();
            size_t dlen = age_decrypt(ap, apu, age_ct, alen, age_pt);
            printf("%.3f\n", now_ms() - t0);
            free(pt10); free(age_ct); free(age_pt);
            return dlen == 0 ? 1 : 0;
        }
    }
    return 2;
}
