/* tests/multi_target/fixtures/leaf_cabi/host_g2w3.c -- Live C host for Wave G2-3 C-ABI leaves
 * (SysV x86-64, --lib-tc=r15, Android, and freestanding AArch64 QEMU). */
#include <stdint.h>
#include <stddef.h>

#ifdef FREESTANDING
static void *g2w3_tls;
static uint64_t g2w3_entry_sp;
uint64_t pthread_self(void) { return 1; }
int pthread_getattr_np(uint64_t t, void *a) { (void)t; (void)a; return 0; }
int pthread_attr_getstack(void *a, void **b, uint64_t *n) { (void)a; *n = 4ULL << 20; *b = (void *)((g2w3_entry_sp & ~4095ULL) - *n); return 0; }
int pthread_attr_destroy(void *a) { (void)a; return 0; }
int pthread_key_create(unsigned *k, void (*d)(void *)) { (void)d; *k = 0; return 0; }
int pthread_key_delete(unsigned k) { (void)k; g2w3_tls = 0; return 0; }
void *pthread_getspecific(unsigned k) { (void)k; return g2w3_tls; }
int pthread_setspecific(unsigned k, const void *p) { (void)k; g2w3_tls = (void *)p; return 0; }
static void write_str(const char *s, size_t n) {
  register long x0 __asm__("x0") = 1;
  register const char *x1 __asm__("x1") = s;
  register size_t x2 __asm__("x2") = n;
  register long x8 __asm__("x8") = 64;
  __asm__ volatile("svc #0" : "+r"(x0) : "r"(x1), "r"(x2), "r"(x8) : "memory");
}
static void exit_code(int code) {
  register long x0 __asm__("x0") = code;
  register long x8 __asm__("x8") = 93;
  __asm__ volatile("svc #0" :: "r"(x0), "r"(x8));
  __builtin_unreachable();
}
#define FAIL(code) do { write_str("G2W3_FAIL\n", 10); exit_code(code); } while (0)
extern int64_t rt_lib_leaf_gate;
#else
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <math.h>
#include <pthread.h>
extern int32_t alien_lib_init(void);
extern int32_t alien_lib_shutdown(void);
extern int32_t alien_lib_thread_detach(void);
#define FAIL(code) do { fprintf(stderr, "G2W3_FAIL code=%d line=%d\n", (code), __LINE__); return (code); } while (0)
#endif

extern int64_t g2w3_ptr4_sum(const void *p, int64_t n);
extern int64_t g2w3_two_ptr_sum(const void *p, int64_t n);
extern int64_t g2w3_two_ptr_r0(const void *p, int64_t n);
extern int64_t g2w3_f64_to_i64(int64_t d, int64_t bias);
extern int64_t g2w3_f64_near_p53(int64_t x);
extern int64_t g2w3_nine_arg_t2(const void *a, int64_t b, const void *c, int64_t d, int64_t e,
                                int64_t f, const void *g, int64_t h, const void *i);
extern int64_t g2w3_nine_arg_used_t2(const void *a, int64_t b, const void *c, int64_t d, int64_t e,
                                     int64_t f, int64_t g, int64_t h, const void *i);
extern int64_t g2w3_nine_arg_live9_t2(const void *a, int64_t b, const void *c, int64_t d, int64_t e,
                                      int64_t f, const void *g, int64_t h, int64_t i);
extern int64_t g2w3_six_i64_coal(int64_t a, int64_t b, int64_t c, int64_t d, int64_t e, int64_t f);
extern int64_t g2w3_four_i64_w64(int64_t a, int64_t b, int64_t c, int64_t d);
extern int64_t g2w3_mixed_fp_i64(double x, int64_t a, double y, int64_t b);

#ifndef FREESTANDING
extern int64_t xa_lf_slow_g2w3_ptr4_sum(const void *p, int64_t n);
extern int64_t xa_lf_slow_g2w3_two_ptr_sum(const void *p, int64_t n);
extern int64_t xa_lf_slow_g2w3_two_ptr_r0(const void *p, int64_t n);
extern int64_t xa_lf_slow_g2w3_f64_to_i64(int64_t d, int64_t bias);
extern int64_t xa_lf_slow_g2w3_f64_near_p53(int64_t x);
extern int64_t xa_lf_slow_g2w3_nine_arg_t2(const void *a, int64_t b, const void *c, int64_t d, int64_t e,
                                           int64_t f, const void *g, int64_t h, const void *i);
extern int64_t xa_lf_slow_g2w3_nine_arg_used_t2(const void *a, int64_t b, const void *c, int64_t d, int64_t e,
                                                int64_t f, int64_t g, int64_t h, const void *i);
extern int64_t xa_lf_slow_g2w3_nine_arg_live9_t2(const void *a, int64_t b, const void *c, int64_t d, int64_t e,
                                                 int64_t f, const void *g, int64_t h, int64_t i);
extern int64_t xa_lf_slow_g2w3_six_i64_coal(int64_t a, int64_t b, int64_t c, int64_t d, int64_t e, int64_t f);
extern int64_t xa_lf_slow_g2w3_four_i64_w64(int64_t a, int64_t b, int64_t c, int64_t d);
extern int64_t xa_lf_slow_g2w3_mixed_fp_i64(double x, int64_t a, double y, int64_t b);
extern int64_t g2w3_neg_fp_then_bail(double x, const void *p);
extern int64_t g2w3_neg_unbounded_ptr(const void *p, int64_t n);
#endif

static int64_t ref_ptr_sum(const int64_t *arr, int64_t n) {
  if (!arr || n <= 0 || n > 64) return -1;
  int64_t n4 = n & ~3LL;
  uint64_t acc = 0;
  for (int64_t i = 0; i < n4; i += 4) {
    uint64_t w0 = (uint64_t)arr[i], w1 = (uint64_t)arr[i + 1];
    uint64_t w2 = (uint64_t)arr[i + 2], w3 = (uint64_t)arr[i + 3];
    if (((w0 | w1 | w2 | w3) >> 40) != 0) return -2;
    acc += w0 + w1 + w2 + w3;
  }
  return (int64_t)(acc & 0x0FFFFFFFFFFFFFFFULL);
}

static int64_t ref_two_u8(const uint8_t *buf, int64_t n) {
  if (!buf || n <= 0 || n > 64) return -1;
  int64_t n8 = n & ~7LL;
  int64_t half = n8 >> 1;
  int64_t acc = 0;
  for (int64_t o = 0; o < half; o += 8) acc += (int64_t)buf[o] + (int64_t)buf[half + o] * 3;
  return acc;
}

static int64_t ref_six_i64(int64_t a, int64_t b, int64_t c, int64_t d, int64_t e, int64_t f) {
  const int64_t lo = -(1LL << 60), hi = (1LL << 60) - 1;
  if (a < lo || a > hi || b < lo || b > hi || c < lo || c > hi ||
      d < lo || d > hi || e < lo || e > hi || f < lo || f > hi) return -99;
  return (a & 65535) + (b & 65535) + (c & 65535) + (d & 65535) + (e & 65535) + (f & 65535);
}

static int64_t ref_four_i64(int64_t a, int64_t b, int64_t c, int64_t d) {
  const int64_t lo = -(1LL << 60), hi = (1LL << 60) - 1;
  if (a < lo || a > hi || b < lo || b > hi || c < lo || c > hi || d < lo || d > hi) return -88;
  return (a & 65535) + (b & 65535) + (c & 65535) + (d & 65535);
}

static int64_t ref_mixed_fp_i64(double x, int64_t a, double y, int64_t b) {
  const int64_t lo = -(1LL << 60), hi = (1LL << 60) - 1;
  if (a < lo || a > hi || b < lo || b > hi) return -66;
  return ((x + y > 0.0) ? 7 : 3) + (a & 65535) + (b & 65535);
}

static int run_core_checks(void) {
  int64_t arr[64];
  for (int i = 0; i < 64; i++) arr[i] = (int64_t)((i + 1) * 10007LL + (i & 7) * 97LL);
  uint8_t ubuf[64];
  for (int i = 0; i < 64; i++) ubuf[i] = (uint8_t)(i * 19 + 5);

  /* 1 & 2: R18cse ptr4 + Rule (g) guarded co-advancing two-ptr loops */
  int lens[] = { 0, 1, 4, 8, 12, 16, 32, 48, 60, 64, 65 };
  for (size_t k = 0; k < sizeof(lens) / sizeof(lens[0]); k++) {
    int n = lens[k];
    int64_t expect = ref_ptr_sum(arr, n);
    if (g2w3_ptr4_sum(arr, n) != expect) return 10;
    if (g2w3_two_ptr_sum(arr, n) != expect) return 11;
    if (g2w3_two_ptr_r0(ubuf, n) != ref_two_u8(ubuf, n)) return 12;
  }
  /* Out-of-range lane (> 2^40) early exit -2 */
  arr[3] = (1LL << 42);
  if (g2w3_ptr4_sum(arr, 16) != -2) return 13;
  if (g2w3_two_ptr_sum(arr, 16) != -2) return 14;
  arr[3] = 42;
  arr[10] = (1LL << 44);
  if (g2w3_two_ptr_sum(arr, 16) != -2) return 15;
  arr[10] = 99;
  if (g2w3_ptr4_sum(NULL, 16) != -1 || g2w3_two_ptr_sum(NULL, 16) != -1 || g2w3_two_ptr_r0(NULL, 16) != -1) return 16;

  /* 3: l.cvt.i64.f64 (FP-reciprocal + affine f64->int) */
  {
    int64_t ds[] = { 3, 7, 19, 1000, 999999 };
    for (size_t k = 0; k < sizeof(ds) / sizeof(ds[0]); k++) {
      int64_t d = ds[k];
      int64_t q = (int64_t)(4503599627370496.0 / (double)d);
      int64_t s = (int64_t)((double)d * 2.5 + 0.25);
      int64_t exp = (q & 1048575) + s + 17;
      if (g2w3_f64_to_i64(d, 17) != exp) return 20;
    }
    if (g2w3_f64_to_i64(2, 0) != -1 || g2w3_f64_to_i64(1000001, 0) != -1) return 21;
    /* IEEE-754 outward-rounding regression near 2^53 and 2^59: (double)(2^53+3) -> 2^53+4, (double)(2^59-1) -> 2^59 */
    if (g2w3_f64_near_p53(9007199254740995LL) != 9007199254740996LL) return 22;
    if (g2w3_f64_near_p53(576460752303423487LL) != 576460752303423489LL) return 23;
    if (g2w3_f64_near_p53(42) != 42 || g2w3_f64_near_p53(-1) != -1) return 24;
  }

  /* 4: 9-arg Tier-2 fast path (dead, mixed, and LIVE 9th caller-stack arg `[x29+16]` on AArch64) */
  if (g2w3_nine_arg_t2(ubuf, 4, ubuf + 1, 1, 2, 3, ubuf + 2, 77, ubuf + 3) != (int64_t)ubuf[0] + 4) return 30;
  if (g2w3_nine_arg_t2(NULL, 4, ubuf, 0, 0, 0, ubuf, 0, ubuf) != -1) return 31;
  if (g2w3_nine_arg_used_t2(ubuf, 8, ubuf + 1, 1, 2, 3, 100, -15, ubuf + 3) != (int64_t)ubuf[0] + 100 + (-15) * 3) return 32;
  if (g2w3_nine_arg_used_t2(ubuf, -1, ubuf, 0, 0, 0, 1, 2, ubuf) != -1) return 33;
  if (g2w3_nine_arg_live9_t2(ubuf, 6, ubuf + 1, 1, 2, 3, ubuf + 2, 77, -1234) != (int64_t)ubuf[0] + (-1234) * 5) return 34;
  if (g2w3_nine_arg_live9_t2(ubuf, 6, ubuf + 1, 1, 2, 3, ubuf + 2, 77, 500000) != (int64_t)ubuf[0]) return 35;

  /* 5: Coalesced signed 61-bit i64 entry guards (6-GPR, 4-GPR, and mixed f64+i64) on exact 61-bit in-range boundaries */
  const int64_t lo61 = -(1LL << 60);
  const int64_t hi61 = (1LL << 60) - 1;
  if (g2w3_six_i64_coal(lo61, hi61, 0, -1, 12345, -67890) !=
      ref_six_i64(lo61, hi61, 0, -1, 12345, -67890)) return 40;
  if (g2w3_four_i64_w64(lo61, hi61, -42, 99999) != ref_four_i64(lo61, hi61, -42, 99999)) return 41;
  if (g2w3_mixed_fp_i64(1.5, lo61, -0.25, hi61) != ref_mixed_fp_i64(1.5, lo61, -0.25, hi61)) return 42;
  if (g2w3_mixed_fp_i64(-2.0, 123, 0.5, -456) != ref_mixed_fp_i64(-2.0, 123, 0.5, -456)) return 43;
  return 0;
}

#ifdef FREESTANDING
void _start(void) {
  int sp_anchor = 0;
  g2w3_entry_sp = (uint64_t)(uintptr_t)&sp_anchor;
  rt_lib_leaf_gate = 1;
  int rc = run_core_checks();
  if (rc != 0) FAIL(rc);
  write_str("G2W3_OK\n", 8);
  exit_code(0);
}
#else
static uint64_t xorshift64(uint64_t *s) {
  uint64_t x = *s; x ^= x << 13; x ^= x >> 7; x ^= x << 17; *s = x; return x;
}

typedef struct { int tid; int fail; } WorkerArg;

static void *worker_fn(void *vp) {
  WorkerArg *wa = (WorkerArg *)vp;
  uint64_t st = 0x517cc1b727220a95ULL ^ ((uint64_t)(wa->tid + 1) * 0x9E3779B97F4A7C15ULL);
  int64_t arr[64];
  uint8_t ubuf[64];
  for (int it = 0; it < 512; it++) {
    for (int i = 0; i < 64; i++) {
      arr[i] = (int64_t)(xorshift64(&st) & 0xFFFFFFFFFFULL);
      ubuf[i] = (uint8_t)(xorshift64(&st) & 0xFF);
    }
    int n = (int)(xorshift64(&st) % 66);
    if (g2w3_ptr4_sum(arr, n) != ref_ptr_sum(arr, n)) { wa->fail = 1; break; }
    if (g2w3_two_ptr_sum(arr, n) != ref_ptr_sum(arr, n)) { wa->fail = 2; break; }
    if (g2w3_two_ptr_r0(ubuf, n) != ref_two_u8(ubuf, n)) { wa->fail = 3; break; }
    int64_t a = (int64_t)(xorshift64(&st) & 0xFFFFFFFFFFFFULL) - (1LL << 47);
    int64_t b = (int64_t)(xorshift64(&st) & 0xFFFFFFFFFFFFULL) - (1LL << 47);
    int64_t c = (int64_t)(xorshift64(&st) & 0xFFFFFFFFFFFFULL) - (1LL << 47);
    int64_t d = (int64_t)(xorshift64(&st) & 0xFFFFFFFFFFFFULL) - (1LL << 47);
    int64_t e = (int64_t)(xorshift64(&st) & 0xFFFFFFFFFFFFULL) - (1LL << 47);
    int64_t f = (int64_t)(xorshift64(&st) & 0xFFFFFFFFFFFFULL) - (1LL << 47);
    if (g2w3_six_i64_coal(a, b, c, d, e, f) != ref_six_i64(a, b, c, d, e, f)) { wa->fail = 4; break; }
    if (g2w3_four_i64_w64(a, b, c, d) != ref_four_i64(a, b, c, d)) { wa->fail = 5; break; }
    int64_t gv = (int64_t)(xorshift64(&st) % 1000) - 500;
    int64_t hv = (int64_t)(xorshift64(&st) % 1000) - 500;
    if (g2w3_nine_arg_used_t2(ubuf, 4, ubuf, 1, 2, 3, gv, hv, ubuf) != (int64_t)ubuf[0] + gv + hv * 3) { wa->fail = 6; break; }
  }
  if (alien_lib_thread_detach() != 0 && wa->fail == 0) wa->fail = 7;
  return NULL;
}

int main(void) {
  if (alien_lib_init() != 0) FAIL(1);
  int rc = run_core_checks();
  if (rc != 0) FAIL(rc);

  /* Fast == slow exact parity + real Tier-2 bailouts + out-of-range 61-bit boundary sweeps */
  int64_t arr[64];
  for (int i = 0; i < 64; i++) arr[i] = (int64_t)((i + 3) * 7919LL);
  uint8_t ubuf[64];
  for (int i = 0; i < 64; i++) ubuf[i] = (uint8_t)(i * 13 + 7);

  if (g2w3_ptr4_sum(arr, 64) != xa_lf_slow_g2w3_ptr4_sum(arr, 64)) FAIL(50);
  if (g2w3_two_ptr_sum(arr, 64) != xa_lf_slow_g2w3_two_ptr_sum(arr, 64)) FAIL(51);
  if (g2w3_two_ptr_r0(ubuf, 64) != xa_lf_slow_g2w3_two_ptr_r0(ubuf, 64)) FAIL(52);
  if (g2w3_f64_to_i64(37, -13) != xa_lf_slow_g2w3_f64_to_i64(37, -13)) FAIL(53);
  if (g2w3_f64_near_p53(576460752303423487LL) != xa_lf_slow_g2w3_f64_near_p53(576460752303423487LL)) FAIL(53);
  if (g2w3_f64_near_p53(9007199254740995LL) != xa_lf_slow_g2w3_f64_near_p53(9007199254740995LL)) FAIL(53);

  /* Real Tier-2 bailout (b = 32 > 8 -> ffi-read-str) on all three 9-arg exports */
  if (g2w3_nine_arg_t2(ubuf, 32, ubuf + 1, 1, 2, 3, ubuf + 2, 77, ubuf + 3) != 32) FAIL(54);
  if (g2w3_nine_arg_t2(ubuf, 32, ubuf + 1, 1, 2, 3, ubuf + 2, 77, ubuf + 3) !=
      xa_lf_slow_g2w3_nine_arg_t2(ubuf, 32, ubuf + 1, 1, 2, 3, ubuf + 2, 77, ubuf + 3)) FAIL(55);
  if (g2w3_nine_arg_used_t2(ubuf, 24, ubuf, 1, 2, 3, 10, 20, ubuf) != 24) FAIL(56);
  if (g2w3_nine_arg_used_t2(ubuf, 24, ubuf, 1, 2, 3, 10, 20, ubuf) !=
      xa_lf_slow_g2w3_nine_arg_used_t2(ubuf, 24, ubuf, 1, 2, 3, 10, 20, ubuf)) FAIL(57);
  if (g2w3_nine_arg_live9_t2(ubuf, 28, ubuf, 1, 2, 3, ubuf, 20, -99) != 28) FAIL(58);
  if (g2w3_nine_arg_live9_t2(ubuf, 28, ubuf, 1, 2, 3, ubuf, 20, -99) !=
      xa_lf_slow_g2w3_nine_arg_live9_t2(ubuf, 28, ubuf, 1, 2, 3, ubuf, 20, -99)) FAIL(59);

  /* Exact 61-bit boundary sweep across EVERY parameter slot of coalesced 6-arg, 4-arg, and mixed-FP i64 leaves */
  const int64_t lo61 = -(1LL << 60);
  const int64_t hi61 = (1LL << 60) - 1;
  int64_t edges[] = { lo61 - 1, lo61, hi61, hi61 + 1, INT64_MIN, INT64_MAX };
  for (size_t e = 0; e < sizeof(edges) / sizeof(edges[0]); e++) {
    int64_t v = edges[e];
    for (int pos = 0; pos < 6; pos++) {
      int64_t xs[6] = { 1, 2, 3, 4, 5, 6 };
      xs[pos] = v;
      int64_t got = g2w3_six_i64_coal(xs[0], xs[1], xs[2], xs[3], xs[4], xs[5]);
      int64_t slw = xa_lf_slow_g2w3_six_i64_coal(xs[0], xs[1], xs[2], xs[3], xs[4], xs[5]);
      int64_t exp = ref_six_i64(xs[0], xs[1], xs[2], xs[3], xs[4], xs[5]);
      if (got != slw || got != exp) FAIL(60);
    }
    for (int pos = 0; pos < 4; pos++) {
      int64_t xs[4] = { 11, 22, 33, 44 };
      xs[pos] = v;
      int64_t got = g2w3_four_i64_w64(xs[0], xs[1], xs[2], xs[3]);
      int64_t slw = xa_lf_slow_g2w3_four_i64_w64(xs[0], xs[1], xs[2], xs[3]);
      int64_t exp = ref_four_i64(xs[0], xs[1], xs[2], xs[3]);
      if (got != slw || got != exp) FAIL(61);
    }
    for (int pos = 0; pos < 2; pos++) {
      int64_t a = (pos == 0) ? v : 17, b = (pos == 1) ? v : 29;
      int64_t got = g2w3_mixed_fp_i64(1.25, a, -0.5, b);
      int64_t slw = xa_lf_slow_g2w3_mixed_fp_i64(1.25, a, -0.5, b);
      int64_t exp = ref_mixed_fp_i64(1.25, a, -0.5, b);
      if (got != slw || got != exp) FAIL(62);
    }
  }

  /* Negative Tier-0 controls execute cleanly via general trampoline */
  if (g2w3_neg_fp_then_bail(10.0, ubuf) < 0) FAIL(70);
  if (g2w3_neg_unbounded_ptr(ubuf, 1) != (int64_t)ubuf[0] * 2) FAIL(71);

  /* 8-thread MT + 4,096-iter fuzz */
  pthread_t th[8];
  WorkerArg wa[8];
  for (int t = 0; t < 8; t++) { wa[t].tid = t; wa[t].fail = 0; if (pthread_create(&th[t], NULL, worker_fn, &wa[t]) != 0) FAIL(80); }
  for (int t = 0; t < 8; t++) { pthread_join(th[t], NULL); if (wa[t].fail != 0) FAIL(80 + wa[t].fail); }

  if (alien_lib_thread_detach() != 0) FAIL(88);
  if (alien_lib_shutdown() != 0) FAIL(89);
  printf("G2W3_OK\n");
  return 0;
}
#endif
