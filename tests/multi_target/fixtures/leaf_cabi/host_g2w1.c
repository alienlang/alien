/* tests/multi_target/fixtures/leaf_cabi/host_g2w1.c
 * Live fast-vs-slow parity, Tier-2 cold-error bailout, 8-thread MT, and randomized fuzz harness for pc_g2w1.aln.
 * Runs on glibc x86-64 (SysV gs:, Linux --lib-tc=r15, Android) and freestanding AArch64 (-DFREESTANDING under
 * qemu-aarch64, where pthread_getspecific proves 0 TC lookups on fast calls and real bailouts on Tier-2 exports).
 * Prints "G2W1_OK" on success. */
typedef long i64; typedef unsigned long u64; typedef unsigned char u8; typedef int i32; typedef unsigned u32; typedef void *P;
typedef unsigned long usize;

#ifdef FREESTANDING
u64 entry_sp; static void *tls; static unsigned tls_reads;
__asm__(".text\n.global _start\n_start:\n mov x2,sp\n adrp x3,entry_sp\n str x2,[x3,:lo12:entry_sp]\n ldr x0,[sp]\n add x1,sp,#8\n bl main\n mov x8,#94\n svc #0\n");
u64 pthread_self(void) { return 1; }
int pthread_getattr_np(u64 t, void *a) { (void)t; (void)a; return 0; }
int pthread_attr_getstack(void *a, void **b, u64 *n) { (void)a; *n = 4ul << 20; *b = (void *)((entry_sp & ~4095ul) - *n); return 0; }
int pthread_attr_destroy(void *a) { (void)a; return 0; }
int pthread_key_create(unsigned *k, void (*d)(void *)) { (void)d; *k = 0; return 0; }
int pthread_key_delete(unsigned k) { (void)k; tls = 0; return 0; }
void *pthread_getspecific(unsigned k) { (void)k; tls_reads++; return tls; }
int pthread_setspecific(unsigned k, const void *p) { (void)k; tls = (void *)p; return 0; }
int pthread_join(u64 t, void **r) { (void)t; if (r) *r = 0; return 0; }
char *getenv(const char *k) { (void)k; return 0; }
u64 getauxval(u64 t) { (void)t; return 0; }
static void say(const char *s, u64 n) {
  register u64 x0 __asm__("x0") = 1, x1 __asm__("x1") = (u64)s, x2 __asm__("x2") = n, x8 __asm__("x8") = 64;
  __asm__ volatile("svc #0" : "+r"(x0) : "r"(x1), "r"(x2), "r"(x8) : "memory");
}
static void *mset(void *d, int v, usize n) { u8 *p = (u8 *)d; for (usize i = 0; i < n; i++) p[i] = (u8)v; return d; }
static void *mcpy(void *d, const void *s, usize n) { u8 *a = (u8 *)d; const u8 *b = (const u8 *)s; for (usize i = 0; i < n; i++) a[i] = b[i]; return d; }
static int mcmp(const void *a, const void *b, usize n) { const u8 *x = (const u8 *)a, *y = (const u8 *)b; for (usize i = 0; i < n; i++) if (x[i] != y[i]) return (int)x[i] - (int)y[i]; return 0; }
static int has_sub(const char *h, const char *n) {
  if (!h) return 0;
  for (; *h; h++) { const char *a = h, *b = n; while (*b && *a == *b) { a++; b++; } if (!*b) return 1; }
  return 0;
}
#define NULL ((void *)0)
#define CHK(cond) do { if (!(cond)) return __LINE__; } while (0)
static unsigned r0_;
#define FAST_MARK() do { r0_ = tls_reads; } while (0)
#define FAST_CHK() do { if (tls_reads != r0_) return __LINE__; } while (0)
#define BAIL_CHK() do { if (tls_reads == r0_) return __LINE__; } while (0)
#else
#include <math.h>
#include <pthread.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
static void say(const char *s, u64 n) { (void)fwrite(s, 1, n, stdout); }
static void *mset(void *d, int v, usize n) { return memset(d, v, n); }
static void *mcpy(void *d, const void *s, usize n) { return memcpy(d, s, n); }
static int mcmp(const void *a, const void *b, usize n) { return memcmp(a, b, n); }
static int has_sub(const char *h, const char *n) { return h != NULL && strstr(h, n) != NULL; }
#define CHK(cond) do { if (!(cond)) { fprintf(stderr, "G2W1_FAIL line %d: %s\n", __LINE__, #cond); return __LINE__; } } while (0)
#define FAST_MARK() do {} while (0)
#define FAST_CHK() do {} while (0)
#define BAIL_CHK() do {} while (0)
#endif

int alien_lib_init(void);
const char *alien_last_error(void);

#define D1(R, n, A)             R n(A);             R xa_lf_slow_##n(A);
#define D2(R, n, A, B)          R n(A, B);          R xa_lf_slow_##n(A, B);
#define D3(R, n, A, B, C)       R n(A, B, C);       R xa_lf_slow_##n(A, B, C);
#define D4(R, n, A, B, C, D)    R n(A, B, C, D);    R xa_lf_slow_##n(A, B, C, D);
#define D5(R, n, A, B, C, D, E) R n(A, B, C, D, E); R xa_lf_slow_##n(A, B, C, D, E);

D2(i64, g2_err_post_load, P, i64)
D1(i64, g2_lut_then_err, i64)
D2(i64, g2_scratch_then_err, i64, i64)
D2(i64, g2_scratch_512_u8, P, i64)
D1(i64, g2_scratch_2048_i32, i32)
D2(double, g2_scratch_f64, P, i64)
D1(double, g2_scratch_f64_negzero, i64)
D1(i64, g2_scratch_two_1024, i32)
D3(u64, g2_xxh64_u64, P, i64, u64)
D3(u64, g2_xxh64_i64, P, i64, i64)
D3(i64, g2_skip_json_ws, P, i64, i64)
D3(i64, g2_find_json_special, P, i64, i64)
D3(i64, g2_span_eq, P, i64, i64)
D4(i64, g2_write_leb128, P, i64, i64, u64)
D5(i64, g2_read_leb128, P, i64, i64, P, i64)
D4(i64, g2_write_zigzag, P, i64, i64, i64)
D5(i64, g2_read_zigzag, P, i64, i64, P, i64)

i64 g2_neg_write_then_err(P, i64);
i64 g2_neg_two_1536(i64);
i64 g2_neg_write_leb_i64(P, i64, i64, i64);
double g2_neg_f64_inexact_int(i32);
double g2_neg_fp_then_err(double);
i64 g2_neg_popcnt_then_err(i32);
i64 g2_neg_call_then_err(i32);

/* Independent C reference: XXH64 */
static u64 rol64(u64 x, int r) { return (x << r) | (x >> (64 - r)); }
static u64 rd64_le(const u8 *p) { u64 v; mcpy(&v, p, 8); return v; }
static u32 rd32_le(const u8 *p) { u32 v; mcpy(&v, p, 4); return v; }
static u64 ref_xxh64(const u8 *p, usize n, u64 seed) {
  const u64 P1 = 11400714785074694791ULL, P2 = 14029467366897019727ULL;
  const u64 P3 = 1609587929392839161ULL,  P4 = 9650029242287828579ULL;
  const u64 P5 = 2870177450012600261ULL;
  u64 h; usize i = 0;
  if (n >= 32) {
    u64 v1 = seed + P1 + P2, v2 = seed + P2, v3 = seed, v4 = seed - P1;
    while (i + 32 <= n) {
      v1 = rol64(v1 + rd64_le(p + i)      * P2, 31) * P1;
      v2 = rol64(v2 + rd64_le(p + i + 8)  * P2, 31) * P1;
      v3 = rol64(v3 + rd64_le(p + i + 16) * P2, 31) * P1;
      v4 = rol64(v4 + rd64_le(p + i + 24) * P2, 31) * P1;
      i += 32;
    }
    h = rol64(v1, 1) + rol64(v2, 7) + rol64(v3, 12) + rol64(v4, 18);
    u64 vs[4] = { v1, v2, v3, v4 };
    for (int k = 0; k < 4; k++) {
      u64 m = rol64(vs[k] * P2, 31) * P1;
      h = (h ^ m) * P1 + P4;
    }
  } else {
    h = seed + P5;
  }
  h += (u64)n;
  while (i + 8 <= n) {
    u64 k1 = rol64(rd64_le(p + i) * P2, 31) * P1;
    h = rol64(h ^ k1, 27) * P1 + P4;
    i += 8;
  }
  if (i + 4 <= n) {
    h = rol64(h ^ ((u64)rd32_le(p + i) * P1), 23) * P2 + P3;
    i += 4;
  }
  while (i < n) {
    h = rol64(h ^ ((u64)p[i] * P5), 11) * P1;
    i++;
  }
  h ^= h >> 33; h *= P2;
  h ^= h >> 29; h *= P3;
  h ^= h >> 32;
  return h;
}

static i64 ref_skip_ws(const u8 *p, i64 lo, i64 hi) {
  while (lo < hi && (p[lo] == ' ' || p[lo] == '\t' || p[lo] == '\n' || p[lo] == '\r')) lo++;
  return lo;
}
static i64 ref_find_special(const u8 *p, i64 lo, i64 hi) {
  while (lo < hi) {
    u8 b = p[lo];
    if (b < 32 || b >= 128 || b == '"' || b == '\\') return lo;
    lo++;
  }
  return hi;
}
static i64 ref_write_leb(u8 *p, i64 pos, i64 cap, u64 u) {
  u64 t = u; i64 need = 1;
  while (t >= 128) { t >>= 7; need++; }
  if (pos + need > cap) return -1;
  while (u >= 128) { p[pos++] = (u8)((u & 127) | 128); u >>= 7; }
  p[pos++] = (u8)u;
  return pos;
}
#ifndef FREESTANDING
static i64 ref_read_leb(const u8 *p, i64 pos, i64 end, u64 *out) {
  u64 acc = 0; int sh = 0;
  while (sh < 63) {
    if (pos >= end) return -1;
    u8 b = p[pos++];
    acc |= ((u64)(b & 127)) << sh;
    if ((b & 128) == 0) { *out = acc; return pos; }
    sh += 7;
  }
  if (pos >= end) return -1;
  u8 b9 = p[pos++];
  if (b9 > 1) return -1;
  acc |= ((u64)b9) << 63;
  *out = acc;
  return pos;
}
static u64 zz_enc(i64 v) { return ((u64)v << 1) ^ (u64)(v >> 63); }
static i64 zz_dec(u64 u) { return (i64)((u >> 1) ^ (u64)(-(i64)(u & 1))); }
#endif

static i64 ref_scratch_512(const u8 *p, i64 n) {
  u8 v[512]; mset(v, 3, 512);
  for (i64 i = 0; i < n; i++) v[i & 511] = (u8)((p[i] + (i & 31)) & 255);
  i64 s = 0; for (int i = 0; i < 512; i++) s += v[i];
  return s;
}
static i64 ref_scratch_2048_i32(i32 seed) {
  i32 v[512];
  for (int i = 0; i < 512; i++) v[i] = seed + i * 3;
  i64 acc = 0;
  for (int i = 0; i < 512; i++) acc = (acc * 3 + (i64)v[i]) & 1073741823LL;
  return acc;
}
static i64 ref_two_1024(i32 k) {
  (void)k;
  return (255LL * 2 + 100) + (255LL * 5 + 200);
}

#ifndef FREESTANDING
static u64 xorshift64(u64 *s) {
  u64 x = *s; x ^= x << 13; x ^= x >> 7; x ^= x << 17; *s = x; return x;
}

typedef struct { int tid; int fail; } MtArg;

static void *mt_worker(void *arg) {
  MtArg *a = (MtArg *)arg;
  u64 rng = 0x9e3779b97f4a7c15ULL ^ (u64)(a->tid + 1) * 0xbf58476d1ce4e5b9ULL;
  u8 buf[1024], out1[32], out2[32];
  u8 hdr[8] = { 0x41, 0x4C, 0x49, 0x4E, 0x00, 0x00, 0x00, 0x2A };
  for (int it = 0; it < 640; it++) {
    int n = (int)(xorshift64(&rng) % 300);
    for (int i = 0; i < n; i++) buf[i] = (u8)xorshift64(&rng);
    u64 seed = xorshift64(&rng);
    if (g2_xxh64_u64(buf, n, seed) != ref_xxh64(buf, (usize)n, seed)) { a->fail = __LINE__; return NULL; }
    if (g2_xxh64_i64(buf, n, (i64)seed) != ref_xxh64(buf, (usize)n, seed)) { a->fail = __LINE__; return NULL; }
    i64 lo = n > 0 ? (i64)(xorshift64(&rng) % (u64)n) : 0;
    if (g2_skip_json_ws(buf, lo, n) != ref_skip_ws(buf, lo, n)) { a->fail = __LINE__; return NULL; }
    if (g2_find_json_special(buf, lo, n) != ref_find_special(buf, lo, n)) { a->fail = __LINE__; return NULL; }
    if (g2_scratch_512_u8(buf, n) != ref_scratch_512(buf, n)) { a->fail = __LINE__; return NULL; }
    i32 sd = (i32)((xorshift64(&rng) % 2000001ULL) - 1000000LL);
    if (g2_scratch_2048_i32(sd) != ref_scratch_2048_i32(sd)) { a->fail = __LINE__; return NULL; }
    i32 k = (i32)(xorshift64(&rng) % 256);
    if (g2_scratch_two_1024(k) != ref_two_1024(k)) { a->fail = __LINE__; return NULL; }
    double fv = (double)((i64)(xorshift64(&rng) % 1000) - 500) * 0.25;
    i64 slot = (i64)(1 + (xorshift64(&rng) % 63));
    double got_f = g2_scratch_f64(&fv, slot);
    double exp_f = fv + fv * 1.5 + (slot == 63 ? fv * 1.5 : 1.5);
    if (got_f != exp_f) { a->fail = __LINE__; return NULL; }
    if (g2_err_post_load(hdr, 8 + (n & 255)) != 42 + 8 + (n & 255)) { a->fail = __LINE__; return NULL; }
    i64 idx = 1 + (i64)(xorshift64(&rng) % 15);
    if (g2_lut_then_err(idx) != (i64)"0123456789abcdef"[idx]) { a->fail = __LINE__; return NULL; }
    if (g2_scratch_then_err(10, 100) != 63 * 3 + 17) { a->fail = __LINE__; return NULL; }
    u64 uv = xorshift64(&rng);
    i64 cap = (i64)(xorshift64(&rng) % 13);
    mset(out1, 0xCC, sizeof(out1)); mset(out2, 0xCC, sizeof(out2));
    i64 r1 = g2_write_leb128(out1, 0, cap, uv);
    i64 r2 = ref_write_leb(out2, 0, cap, uv);
    if (r1 != r2 || mcmp(out1, out2, sizeof(out1)) != 0) { a->fail = __LINE__; return NULL; }
    if (r1 > 0) {
      u64 dec1 = 0, dec2 = 0;
      i64 p1 = g2_read_leb128(out1, 0, r1, &dec1, 0);
      i64 p2 = ref_read_leb(out2, 0, r2, &dec2);
      if (p1 != p2 || dec1 != uv || dec2 != uv) { a->fail = __LINE__; return NULL; }
    }
    i64 sv = (i64)(xorshift64(&rng) & ((1ULL << 60) - 1)) - (1LL << 59);
    mset(out1, 0xAA, sizeof(out1)); mset(out2, 0xAA, sizeof(out2));
    i64 z1 = g2_write_zigzag(out1, 0, cap, sv);
    i64 z2 = ref_write_leb(out2, 0, cap, zz_enc(sv));
    if (z1 != z2 || mcmp(out1, out2, sizeof(out1)) != 0) { a->fail = __LINE__; return NULL; }
    if (z1 > 0) {
      i64 zdec = 0; u64 rdec = 0;
      i64 zp1 = g2_read_zigzag(out1, 0, z1, &zdec, 0);
      i64 zp2 = ref_read_leb(out2, 0, z2, &rdec);
      if (zp1 != zp2 || zdec != sv || zz_dec(rdec) != sv) { a->fail = __LINE__; return NULL; }
    }
  }
  return NULL;
}
#endif

int main(void) {
  CHK(alien_lib_init() == 0);

  /* 1. R8e read-only cold-error outlining (hot path + real Tier-2 bailout + error message + recovery). */
  u8 good_hdr[8] = { 0x41, 0x4C, 0x49, 0x4E, 0x00, 0x00, 0x01, 0x00 }; /* 0x414C494E = 1095518542, ver = 256 */
  u8 bad_hdr[8]  = { 0xDE, 0xAD, 0xBE, 0xEF, 0x00, 0x00, 0x00, 0x01 };
  { FAST_MARK(); CHK(g2_err_post_load(good_hdr, 32) == 288); FAST_CHK(); }
  CHK(g2_err_post_load(good_hdr, 32) == xa_lf_slow_g2_err_post_load(good_hdr, 32));
  { FAST_MARK(); CHK(g2_err_post_load(bad_hdr, 32) == -77); BAIL_CHK(); }
  CHK(has_sub(alien_last_error(), "bad magic"));
  CHK(g2_err_post_load(good_hdr, 64) == 320); /* clears rt_lib_err_active on slow path */
  { FAST_MARK(); CHK(g2_err_post_load(good_hdr, 64) == 320); FAST_CHK(); }

  /* 2. R8e + PRE .rodata LUT. */
  for (i64 i = 1; i < 16; i++) {
    FAST_MARK(); CHK(g2_lut_then_err(i) == (i64)"0123456789abcdef"[i]); FAST_CHK();
    CHK(g2_lut_then_err(i) == xa_lf_slow_g2_lut_then_err(i));
  }
  CHK(g2_lut_then_err(-1) == -1 && g2_lut_then_err(16) == -1);
  { FAST_MARK(); CHK(g2_lut_then_err(0) == -77); BAIL_CHK(); }
  CHK(has_sub(alien_last_error(), "zero nibble"));
  CHK(g2_lut_then_err(15) == 'f'); /* clears rt_lib_err_active on slow path */
  { FAST_MARK(); CHK(g2_lut_then_err(15) == 'f'); FAST_CHK(); }

  /* 3. R8e + PRE l.alloca. */
  { FAST_MARK(); CHK(g2_scratch_then_err(10, 100) == 63 * 3 + 17); FAST_CHK(); }
  CHK(g2_scratch_then_err(10, 100) == xa_lf_slow_g2_scratch_then_err(10, 100));
  { FAST_MARK(); CHK(g2_scratch_then_err(10, 500) == -77); BAIL_CHK(); }
  CHK(has_sub(alien_last_error(), "checksum"));
  CHK(g2_scratch_then_err(250, 100) == 63 * 3 + ((250 + 7) & 255)); /* clears rt_lib_err_active */
  { FAST_MARK(); CHK(g2_scratch_then_err(250, 100) == 63 * 3 + ((250 + 7) & 255)); FAST_CHK(); }

  /* 4-7. R5a 512 B u8-vec, 2048 B i32-vec, 512 B f64-vec (static 1.5 and -0.0), two 1024 B = 2048 B. */
  u8 data[700];
  for (int i = 0; i < 700; i++) data[i] = (u8)((i * 73 + 19) & 255);
  int lens512[] = { 0, 1, 17, 255, 512, 699 };
  for (usize k = 0; k < sizeof(lens512)/sizeof(lens512[0]); k++) {
    FAST_MARK(); i64 f = g2_scratch_512_u8(data, lens512[k]); FAST_CHK();
    CHK(f == ref_scratch_512(data, lens512[k]));
    CHK(f == xa_lf_slow_g2_scratch_512_u8(data, lens512[k]));
  }
  i32 seeds[] = { -1000000, -17, 0, 42, 1000000 };
  for (usize k = 0; k < sizeof(seeds)/sizeof(seeds[0]); k++) {
    FAST_MARK(); i64 f = g2_scratch_2048_i32(seeds[k]); FAST_CHK();
    CHK(f == ref_scratch_2048_i32(seeds[k]));
    CHK(f == xa_lf_slow_g2_scratch_2048_i32(seeds[k]));
  }
  double fvals[] = { -3.25, 0.0, 2.0, 42.125 };
  for (usize k = 0; k < sizeof(fvals)/sizeof(fvals[0]); k++) {
    for (i64 slot = 1; slot <= 63; slot += 31) {
      FAST_MARK(); double f = g2_scratch_f64(&fvals[k], slot); FAST_CHK();
      double s = xa_lf_slow_g2_scratch_f64(&fvals[k], slot);
      double e = fvals[k] + fvals[k] * 1.5 + (slot == 63 ? fvals[k] * 1.5 : 1.5);
      CHK(f == e && f == s);
    }
  }
  /* -0.0 sign-bit preservation on R5a f64-vec. */
  { FAST_MARK(); double nz = g2_scratch_f64_negzero(37); FAST_CHK();
    double nzs = xa_lf_slow_g2_scratch_f64_negzero(37);
    u64 b1 = 0, b2 = 0; mcpy(&b1, &nz, 8); mcpy(&b2, &nzs, 8);
    CHK(b1 == 0x8000000000000000ULL && b1 == b2); }
  for (i32 k = 0; k < 256; k += 51) {
    FAST_MARK(); i64 f = g2_scratch_two_1024(k); FAST_CHK();
    CHK(f == ref_two_1024(k) && f == xa_lf_slow_g2_scratch_two_1024(k));
  }

  /* 8-9. R17 XXH64 u64 & i64 seeds across all stripe/tail boundaries. */
  int xlens[] = { 0, 1, 2, 3, 4, 7, 8, 9, 15, 16, 31, 32, 33, 63, 64, 65, 127, 128, 257 };
  u64 xseeds[] = { 0ULL, 1ULL, 42ULL, (u64)-1LL, 0x9E3779B97F4A7C15ULL, 0x8000000000000000ULL, 0xFFFFFFFFFFFFFFFFULL };
  for (usize li = 0; li < sizeof(xlens)/sizeof(xlens[0]); li++) {
    for (usize si = 0; si < sizeof(xseeds)/sizeof(xseeds[0]); si++) {
      u64 ref = ref_xxh64(data, (usize)xlens[li], xseeds[si]);
      FAST_MARK(); u64 fu = g2_xxh64_u64(data, xlens[li], xseeds[si]); FAST_CHK();
      CHK(fu == ref && fu == xa_lf_slow_g2_xxh64_u64(data, xlens[li], xseeds[si]));
      FAST_MARK(); u64 fi = g2_xxh64_i64(data, xlens[li], (i64)xseeds[si]); FAST_CHK();
      CHK(fi == ref && fi == xa_lf_slow_g2_xxh64_i64(data, xlens[li], (i64)xseeds[si]));
    }
  }

  /* 10-11. R17 skip-json-ws & find-json-special across ALL 256 byte values, alignments, and lo > 0 offsets. */
  u8 jbuf[32];
  for (int b = 0; b < 256; b++) {
    mset(jbuf, ' ', 16); jbuf[7] = (u8)b;
    FAST_MARK(); i64 w0 = g2_skip_json_ws(jbuf, 0, 16); FAST_CHK();
    CHK(w0 == ref_skip_ws(jbuf, 0, 16) && w0 == xa_lf_slow_g2_skip_json_ws(jbuf, 0, 16));
    CHK(g2_skip_json_ws(jbuf, 3, 16) == ref_skip_ws(jbuf, 3, 16));
    for (int pos = 0; pos < 16; pos++) {
      mset(jbuf, 'a', 16); jbuf[pos] = (u8)b;
      FAST_MARK(); i64 f0 = g2_find_json_special(jbuf, 0, 16); FAST_CHK();
      CHK(f0 == ref_find_special(jbuf, 0, 16) && f0 == xa_lf_slow_g2_find_json_special(jbuf, 0, 16));
      if (pos >= 5) CHK(g2_find_json_special(jbuf, 5, 16) == ref_find_special(jbuf, 5, 16));
    }
  }
  const char *ws_mix = " \t\r\n   \n\tx";
  CHK(g2_skip_json_ws((P)ws_mix, 0, 10) == 9 && g2_skip_json_ws((P)ws_mix, 3, 10) == 9 && g2_skip_json_ws((P)ws_mix, 5, 5) == 5);

  /* 12. R17 span-eq against .rodata literals (empty, short, long, single-byte mismatches). */
  char sbuf[64];
  const char *sinit = "xxtrue!application/octet-stream";
  mcpy(sbuf, sinit, 32);
  CHK(g2_span_eq(sbuf, 0, 0) == 1 && g2_span_eq(sbuf, 0, 0) == xa_lf_slow_g2_span_eq(sbuf, 0, 0));
  { FAST_MARK(); CHK(g2_span_eq(sbuf, 2, 1) == 1); FAST_CHK(); }
  CHK(g2_span_eq(sbuf, 2, 1) == xa_lf_slow_g2_span_eq(sbuf, 2, 1));
  { FAST_MARK(); CHK(g2_span_eq(sbuf, 3, 1) == 0); FAST_CHK(); }
  CHK(g2_span_eq(sbuf, 3, 1) == xa_lf_slow_g2_span_eq(sbuf, 3, 1));
  { FAST_MARK(); CHK(g2_span_eq(sbuf, 7, 2) == 1); FAST_CHK(); }
  CHK(g2_span_eq(sbuf, 7, 2) == xa_lf_slow_g2_span_eq(sbuf, 7, 2));
  sbuf[30] = 'X';
  { FAST_MARK(); CHK(g2_span_eq(sbuf, 7, 2) == 0); FAST_CHK(); }
  CHK(g2_span_eq(sbuf, 7, 2) == xa_lf_slow_g2_span_eq(sbuf, 7, 2));

  /* 13-14. R17 LEB128 & ZigZag exhaustive boundaries + error/overflow/truncation + sentinel checks. */
  u64 uvals[] = { 0, 1, 127, 128, 16383, 16384, (1ULL<<21)-1, 1ULL<<21, 0xFFFFFFFFULL,
                  (1ULL<<56)-1, (1ULL<<60)-1, 0x7FFFFFFFFFFFFFFFULL, 0x8000000000000000ULL, 0xFFFFFFFFFFFFFFFFULL };
  for (usize i = 0; i < sizeof(uvals)/sizeof(uvals[0]); i++) {
    for (i64 cap = 0; cap <= 11; cap++) {
      u8 b1[16], b2[16]; mset(b1, 0xEE, 16); mset(b2, 0xEE, 16);
      FAST_MARK(); i64 w1 = g2_write_leb128(b1, 0, cap, uvals[i]);
      if (uvals[i] < (1ULL << 60)) { FAST_CHK(); }
      i64 w2 = xa_lf_slow_g2_write_leb128(b2, 0, cap, uvals[i]);
      u8 b3[16]; mset(b3, 0xEE, 16);
      i64 w3 = ref_write_leb(b3, 0, cap, uvals[i]);
      CHK(w1 == w2 && w1 == w3 && mcmp(b1, b2, 16) == 0 && mcmp(b1, b3, 16) == 0);
      if (w1 > 0) {
        u64 o1 = 0xDEAD, o2 = 0xDEAD;
        FAST_MARK(); CHK(g2_read_leb128(b1, 0, w1, &o1, 0) == w1 && o1 == uvals[i]); FAST_CHK();
        CHK(xa_lf_slow_g2_read_leb128(b1, 0, w1, &o2, 0) == w1 && o2 == uvals[i]);
        /* Truncated read must return -1 and leave sentinel untouched. */
        u64 ts = 0xCAFEBABE12345678ULL;
        CHK(g2_read_leb128(b1, 0, w1 - 1, &ts, 0) == -1 && ts == 0xCAFEBABE12345678ULL);
      }
    }
  }
  /* 10th-byte overflow (> 0x01) must return -1 AND leave output sentinel untouched. */
  u8 ovf10[10] = { 0x80, 0x80, 0x80, 0x80, 0x80, 0x80, 0x80, 0x80, 0x80, 0x02 };
  u64 dummy = 0xDEADBEEF12345678ULL;
  CHK(g2_read_leb128(ovf10, 0, 10, &dummy, 0) == -1 && dummy == 0xDEADBEEF12345678ULL);
  CHK(xa_lf_slow_g2_read_leb128(ovf10, 0, 10, &dummy, 0) == -1 && dummy == 0xDEADBEEF12345678ULL);
  ovf10[9] = 0x01;
  CHK(g2_read_leb128(ovf10, 0, 10, &dummy, 0) == 10 && dummy == 0x8000000000000000ULL);

  i64 zvals[] = { 0, -1, 1, -2, 2, 63, -64, 64, -65, 8191, -8192, 1000000, -1000000,
                  (1LL<<59)-1, -(1LL<<59), (1LL<<60)-1, -(1LL<<60) };
  for (usize i = 0; i < sizeof(zvals)/sizeof(zvals[0]); i++) {
    for (i64 cap = 0; cap <= 11; cap++) {
      u8 b1[16], b2[16]; mset(b1, 0xDD, 16); mset(b2, 0xDD, 16);
      FAST_MARK(); i64 w1 = g2_write_zigzag(b1, 0, cap, zvals[i]); FAST_CHK();
      i64 w2 = xa_lf_slow_g2_write_zigzag(b2, 0, cap, zvals[i]);
      CHK(w1 == w2 && mcmp(b1, b2, 16) == 0);
      if (w1 > 0) {
        i64 o1 = 0, o2 = 0;
        FAST_MARK(); CHK(g2_read_zigzag(b1, 0, w1, &o1, 0) == w1 && o1 == zvals[i]); FAST_CHK();
        CHK(xa_lf_slow_g2_read_zigzag(b1, 0, w1, &o2, 0) == w1 && o2 == zvals[i]);
      }
    }
  }

  /* 15. All 7 Tier-0 negative controls. */
  i32 cell = 999;
  CHK(g2_neg_write_then_err(&cell, 7) == 7 && cell == 7);
  CHK(g2_neg_write_then_err(&cell, -5) == -77 && cell == -5);
  CHK(g2_neg_two_1536(10) == 3);
  u8 lbuf[16];
  CHK(g2_neg_write_leb_i64(lbuf, 0, 16, 42) == 1 && lbuf[0] == 42);
  CHK(g2_neg_write_leb_i64(lbuf, 0, 16, -1) == -77);
  CHK(g2_neg_f64_inexact_int(0) == 9007199254740992.0);
  CHK(g2_neg_fp_then_err(9.0) == 3.0);
  CHK(g2_neg_popcnt_then_err(0xFF) == 8 && g2_neg_popcnt_then_err(0x7FFFFFFF) == -77);
  CHK(g2_neg_call_then_err(42) == 2 && g2_neg_call_then_err(-1) == -77);

#ifndef FREESTANDING
  /* 16. 8-thread concurrent MT + 5,120-iter randomized fuzz across all promoted leaves. */
  pthread_t th[8]; MtArg args[8];
  for (int t = 0; t < 8; t++) { args[t].tid = t; args[t].fail = 0; CHK(pthread_create(&th[t], NULL, mt_worker, &args[t]) == 0); }
  for (int t = 0; t < 8; t++) { pthread_join(th[t], NULL); CHK(args[t].fail == 0); }
#endif

  say("G2W1_OK\n", 8);
  return 0;
}
