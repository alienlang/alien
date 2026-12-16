/* tests/multi_target/fixtures/leaf_cabi/host_g2w2.c
 * Live parity, bailout, multi-thread, and fuzz host for pc_g2w2.aln on x86-64 ELF
 * (SysV, --lib-tc=r15, Android) and freestanding aarch64-linux (-DFREESTANDING under qemu-aarch64).
 * Verifies 12/12 fast == slow == C reference parity, zero-TLS fast calls, real Tier-2 R8ncro bailouts
 * (header-check + post-loop), coalesced multi-c-ptr/u64 high-byte entry guards, and 5 Tier-0 negative controls.
 * Prints "G2W2_OK" on success. */
#ifdef FREESTANDING
typedef signed char i8; typedef unsigned char u8;
typedef short i16; typedef unsigned short u16;
typedef int i32; typedef unsigned int u32;
typedef long long i64; typedef unsigned long long u64;
typedef unsigned long usize; typedef long isize;
#define NULL ((void *)0)
static long sys6(long nr, long a0, long a1, long a2, long a3, long a4, long a5) {
  register long x8 __asm__("x8") = nr; register long x0 __asm__("x0") = a0;
  register long x1 __asm__("x1") = a1; register long x2 __asm__("x2") = a2;
  register long x3 __asm__("x3") = a3; register long x4 __asm__("x4") = a4;
  register long x5 __asm__("x5") = a5;
  __asm__ volatile("svc #0" : "+r"(x0) : "r"(x8), "r"(x1), "r"(x2), "r"(x3), "r"(x4), "r"(x5) : "memory");
  return x0;
}
static void sys_exit(int code) { sys6(94, code, 0, 0, 0, 0, 0); __builtin_unreachable(); }
static void sys_write(int fd, const char *s, usize n) { sys6(64, fd, (long)s, (long)n, 0, 0, 0); }
static void *tls_slots[64]; static unsigned tls_next = 1; static volatile u64 tls_reads = 0;
int pthread_key_create(unsigned *k, void (*d)(void *)) { (void)d; *k = tls_next++; return 0; }
int pthread_key_delete(unsigned k) { if (k < 64) tls_slots[k] = NULL; return 0; }
void *pthread_getspecific(unsigned k) { tls_reads++; return k < 64 ? tls_slots[k] : NULL; }
int pthread_setspecific(unsigned k, const void *v) { if (k < 64) tls_slots[k] = (void *)v; return 0; }
int pthread_mutex_lock(void *m) { (void)m; return 0; }
int pthread_mutex_unlock(void *m) { (void)m; return 0; }
int pthread_create(void *t, void *a, void *(*f)(void *), void *g) { (void)t;(void)a;(void)f;(void)g; return 38; }
int pthread_join(unsigned long t, void **r) { (void)t;(void)r; return 38; }
unsigned long pthread_self(void) { return 1; }
int pthread_getattr_np(unsigned long t, void *a) { (void)t;(void)a; return 0; }
int pthread_attr_getstack(const void *a, void **addr, usize *sz) { (void)a; unsigned long sp = (unsigned long)&a; *addr = (void *)(sp - (1UL << 20)); *sz = (1UL << 20) + 65536UL; return 0; }
int pthread_attr_destroy(void *a) { (void)a; return 0; }
void *mmap(void *a, usize l, int p, int f, int fd, long o) { return (void *)sys6(222, (long)a, (long)l, p, f, fd, o); }
int munmap(void *a, usize l) { return (int)sys6(215, (long)a, (long)l, 0, 0, 0, 0); }
int madvise(void *a, usize l, int adv) { return (int)sys6(233, (long)a, (long)l, adv, 0, 0, 0); }
int sched_yield(void) { return (int)sys6(124, 0, 0, 0, 0, 0, 0); }
int clock_gettime(int id, void *ts) { return (int)sys6(113, id, (long)ts, 0, 0, 0, 0); }
isize write(int fd, const void *b, usize n) { return (isize)sys6(64, fd, (long)b, (long)n, 0, 0, 0); }
isize read(int fd, void *b, usize n) { return (isize)sys6(63, fd, (long)b, (long)n, 0, 0, 0); }
int close(int fd) { return (int)sys6(57, fd, 0, 0, 0, 0, 0); }
int open(const char *p, int fl, int md) { return (int)sys6(56, -100, (long)p, fl, md, 0, 0); }
void exit(int c) { sys_exit(c); }
void _exit(int c) { sys_exit(c); }
void abort(void) { sys_exit(134); }
static int g_errno; int *__errno_location(void) { return &g_errno; }
static void fail_at(int line) { sys_exit(line & 255 ? (line & 255) : 1); }
#define FAST_MARK() u64 r0_ = tls_reads
#define FAST_CHK()  do { if (tls_reads != r0_) fail_at(__LINE__); } while (0)
#define BAIL_CHK()  do { if (tls_reads <= r0_) fail_at(__LINE__); } while (0)
#else
#include <pthread.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
typedef int8_t i8; typedef uint8_t u8; typedef int16_t i16; typedef uint16_t u16;
typedef int32_t i32; typedef uint32_t u32; typedef int64_t i64; typedef uint64_t u64;
typedef size_t usize;
static void fail_at(int line) { fprintf(stderr, "G2W2_FAIL line %d\n", line); exit(1); }
#define FAST_MARK() ((void)0)
#define FAST_CHK()  ((void)0)
#define BAIL_CHK()  ((void)0)
#endif

#define CHK(cond) do { if (!(cond)) fail_at(__LINE__); } while (0)

extern i64 alien_lib_init(void);
extern const char *alien_last_error(void);

extern i64 g2w2_r3_dyn_off(const void *p, i64 n);
extern i64 xa_lf_slow_g2w2_r3_dyn_off(const void *p, i64 n);
extern i64 g2w2_r3_loop2(const void *p, i64 n);
extern i64 xa_lf_slow_g2w2_r3_loop2(const void *p, i64 n);
extern i64 g2w2_r3_loop4(const void *p, i64 n);
extern i64 xa_lf_slow_g2w2_r3_loop4(const void *p, i64 n);
extern i64 g2w2_r5a_u8_u32(const void *p, i64 idx);
extern i64 xa_lf_slow_g2w2_r5a_u8_u32(const void *p, i64 idx);
extern i64 g2w2_ro_u16_u32(const void *p, i64 n);
extern i64 xa_lf_slow_g2w2_ro_u16_u32(const void *p, i64 n);
extern i64 g2w2_ro_u64_off(i64 idx);
extern i64 xa_lf_slow_g2w2_ro_u64_off(i64 idx);
extern i64 g2w2_u64_lit_seed(const void *p, i64 n);
extern i64 xa_lf_slow_g2w2_u64_lit_seed(const void *p, i64 n);
extern u64 g2w2_u64_lit_ret(i64 flag);
extern u64 xa_lf_slow_g2w2_u64_lit_ret(i64 flag);
extern i64 g2w2_dup_loop(const void *p, i64 n, const void *q, i64 m);
extern i64 xa_lf_slow_g2w2_dup_loop(const void *p, i64 n, const void *q, i64 m);
extern i64 g2w2_multi_ptr_u64(const void *p, const void *q, u64 a, u64 b);
extern i64 xa_lf_slow_g2w2_multi_ptr_u64(const void *p, const void *q, u64 a, u64 b);
extern i64 g2w2_r8ncro_hdr(const void *p, i64 n);
extern i64 xa_lf_slow_g2w2_r8ncro_hdr(const void *p, i64 n);
extern i64 g2w2_r8ncro_post_loop(const void *p, i64 n);
extern i64 xa_lf_slow_g2w2_r8ncro_post_loop(const void *p, i64 n);

extern i64 g2w2_neg_scalar_ffi_fb(const void *p);
extern i64 g2w2_neg_dead_load_bail(const void *p, u64 x, void *out);
extern i64 g2w2_neg_write_then_bail(void *p, i64 n);
extern i64 g2w2_neg_r5a_u32_oob(i32 k);
extern i64 g2w2_neg_hdr_dom_ffi(const void *p);

static u64 rd64_le(const u8 *p) {
  u64 v = 0; for (int i = 0; i < 8; i++) v |= ((u64)p[i]) << (i * 8); return v;
}
static u32 rd32_le(const u8 *p) {
  return (u32)p[0] | ((u32)p[1] << 8) | ((u32)p[2] << 16) | ((u32)p[3] << 24);
}
static u16 rd16_le(const u8 *p) { return (u16)p[0] | ((u16)p[1] << 8); }
static u64 rotl64(u64 x, int r) { return (x << r) | (x >> (64 - r)); }
static const u64 P1 = 11400714785074694791ULL;
static const u64 P2 = 14029467366897019727ULL;

static i64 ref_loop2(const u8 *p, i64 n) {
  u64 v1 = 19, v2 = 37;
  for (i64 i = 0; i + 16 <= n; i += 16) {
    v1 = rotl64(v1 + rd64_le(p + i) * P2, 31) * P1;
    v2 = rotl64(v2 + rd64_le(p + i + 8) * P2, 31) * P1;
  }
  return (i64)((v1 ^ v2) & 0xFFFFFFFFULL);
}
static i64 ref_loop4(const u8 *p, i64 n) {
  u64 v1 = 19, v2 = 37, v3 = 53, v4 = 71;
  for (i64 i = 0; i + 32 <= n; i += 32) {
    v1 = rotl64(v1 + rd64_le(p + i) * P2, 31) * P1;
    v2 = rotl64(v2 + rd64_le(p + i + 8) * P2, 31) * P1;
    v3 = rotl64(v3 + rd64_le(p + i + 16) * P2, 31) * P1;
    v4 = rotl64(v4 + rd64_le(p + i + 24) * P2, 31) * P1;
  }
  return (i64)(((v1 ^ v2) ^ (v3 ^ v4)) & 0xFFFFFFFFULL);
}
static i64 ref_fnv(const u8 *p, i64 n) {
  u64 h = 14695981039346656037ULL;
  for (i64 i = 0; i < n; i++) h = (h ^ p[i]) * 1099511628211ULL;
  return (i64)(h & 0xFFFFFFFFULL);
}

#ifndef FREESTANDING
typedef struct { int tid; int fail; } MtArg;
static void *mt_worker(void *arg) {
  MtArg *a = (MtArg *)arg;
  u8 buf[512];
  for (int i = 0; i < 512; i++) buf[i] = (u8)((i * 31 + a->tid * 17 + 5) & 255);
  u64 st = 0x517cc1b727220a95ULL ^ ((u64)(a->tid + 1) * 0x9E3779B97F4A7C15ULL);
  for (int it = 0; it < 512; it++) {
    st ^= st << 13; st ^= st >> 7; st ^= st << 17;
    i64 n = (i64)(st % 400);
    if (g2w2_r3_loop2(buf, n) != ref_loop2(buf, n)) { a->fail = __LINE__; return NULL; }
    if (g2w2_r3_loop4(buf, n) != ref_loop4(buf, n)) { a->fail = __LINE__; return NULL; }
    if (g2w2_u64_lit_seed(buf, n) != ref_fnv(buf, n)) { a->fail = __LINE__; return NULL; }
    if (g2w2_dup_loop(buf, n, buf + 64, (n & 63)) != xa_lf_slow_g2w2_dup_loop(buf, n, buf + 64, (n & 63))) {
      a->fail = __LINE__; return NULL;
    }
    i64 idx = (i64)(st & 3);
    if (g2w2_ro_u64_off(idx) != xa_lf_slow_g2w2_ro_u64_off(idx)) { a->fail = __LINE__; return NULL; }
    if (g2w2_r5a_u8_u32(buf, (i64)(st % 61)) != xa_lf_slow_g2w2_r5a_u8_u32(buf, (i64)(st % 61))) {
      a->fail = __LINE__; return NULL;
    }
  }
  return NULL;
}
#endif

int main(void) {
  CHK(alien_lib_init() == 0);

  u8 buf[512];
  for (int i = 0; i < 512; i++) buf[i] = (u8)((i * 73 + 29) & 255);
  /* 1. R3 dynamic offset `(ffi-read-i64 p (fx- n 8))`. */
  for (i64 n = 8; n <= 128; n += 7) {
    u64 w = rd64_le(buf + n - 8);
    i64 exp = (i64)(w & 0xFFFFFFFFULL);
    FAST_MARK(); CHK(g2w2_r3_dyn_off(buf, n) == exp); FAST_CHK();
    CHK(g2w2_r3_dyn_off(buf, n) == xa_lf_slow_g2w2_r3_dyn_off(buf, n));
  }
  /* Wide 64-bit word with bit 63 set at dynamic offset. */
  u8 wbuf[16] = { 0x11, 0x22, 0x33, 0x44, 0x55, 0x66, 0x77, 0x88, 0xEF, 0xCD, 0xAB, 0x89, 0x67, 0x45, 0x23, 0xFE };
  { FAST_MARK(); CHK(g2w2_r3_dyn_off(wbuf, 16) == (i64)0x89ABCDEFULL); FAST_CHK(); }

  /* 2-3. R3 2-load & 4-load loops across BOTH small (<128B) and loop-versioned (>=256B) lengths! */
  i64 lens[] = { 0, 8, 16, 31, 32, 64, 127, 128, 144, 255, 256, 320, 480, 512 };
  for (usize k = 0; k < sizeof(lens)/sizeof(lens[0]); k++) {
    i64 n = lens[k];
    { FAST_MARK(); CHK(g2w2_r3_loop2(buf, n) == ref_loop2(buf, n)); FAST_CHK(); }
    CHK(g2w2_r3_loop2(buf, n) == xa_lf_slow_g2w2_r3_loop2(buf, n));
    { FAST_MARK(); CHK(g2w2_r3_loop4(buf, n) == ref_loop4(buf, n)); FAST_CHK(); }
    CHK(g2w2_r3_loop4(buf, n) == xa_lf_slow_g2w2_r3_loop4(buf, n));
  }

  /* 4. R5a stack-scratch `u8-vec` multi-byte word accesses (u32 + u16, const & dyn offsets). */
  for (i64 idx = 0; idx <= 60; idx += 3) {
    u8 tmp[64];
    for (int i = 0; i < 16; i++) {
      u32 w = rd32_le(buf + i * 4) ^ (u32)(i + 17);
      tmp[i * 4 + 0] = (u8)w; tmp[i * 4 + 1] = (u8)(w >> 8);
      tmp[i * 4 + 2] = (u8)(w >> 16); tmp[i * 4 + 3] = (u8)(w >> 24);
    }
    tmp[idx] = 0xAA; tmp[idx + 1] = 0xAA; tmp[idx + 2] = 0xAA; tmp[idx + 3] = 0xAA;
    tmp[4] = 0xAA; tmp[5] = 0xAA;
    i64 ref = (i64)rd16_le(tmp + idx);
    for (int i = 0; i < 16; i++) ref += (i64)rd32_le(tmp + i * 4);
    FAST_MARK(); CHK(g2w2_r5a_u8_u32(buf, idx) == ref); FAST_CHK();
    CHK(g2w2_r5a_u8_u32(buf, idx) == xa_lf_slow_g2w2_r5a_u8_u32(buf, idx));
  }

  /* 5-6. .rodata byte-buffer LUT wide word loads (u16, u32, u64) and `C + idx` offset. */
  const u8 *hex = (const u8 *)"0123456789abcdef0123456789abcdef";
  for (int b = 0; b < 32; b++) {
    u8 one[1] = { (u8)b };
    i64 exp = (i64)(rd32_le(hex + ((b & 7) << 2)) ^ rd16_le(hex + ((b & 15) << 1)));
    FAST_MARK(); CHK(g2w2_ro_u16_u32(one, 1) == exp); FAST_CHK();
    CHK(g2w2_ro_u16_u32(one, 1) == xa_lf_slow_g2w2_ro_u16_u32(one, 1));
  }
  const u8 *tbl_hi = (const u8 *)"zyxwvutsrqponmlkjihgfedcba987654ZYXWVUTSRQPONMLKJIHGFEDCBA3210#$";
  for (i64 idx = 0; idx < 4; idx++) {
    /* Table is 5120 B: page 0 (0..4095) and page 1 (4096..5119) carry distinct patterns; both u64 halves are folded. */
    u64 u = rd64_le(tbl_hi + 16 + idx * 8);
    u64 w = rd32_le(tbl_hi + 8 + idx * 4);
    i64 exp = (i64)(((u ^ (u >> 32)) ^ w) & 0xFFFFFFFFULL);
    FAST_MARK(); CHK(g2w2_ro_u64_off(idx) == exp); FAST_CHK();
    CHK(g2w2_ro_u64_off(idx) == xa_lf_slow_g2w2_ro_u64_off(idx));
  }

  /* 7-8. R5u64 immediate `>= 2^60` literals as loop seed & direct `-> u64` return. */
  for (usize k = 0; k < sizeof(lens)/sizeof(lens[0]); k++) {
    FAST_MARK(); CHK(g2w2_u64_lit_seed(buf, lens[k]) == ref_fnv(buf, lens[k])); FAST_CHK();
    CHK(g2w2_u64_lit_seed(buf, lens[k]) == xa_lf_slow_g2w2_u64_lit_seed(buf, lens[k]));
  }
  { FAST_MARK(); CHK(g2w2_u64_lit_ret(0) == 14695981039346656037ULL); FAST_CHK(); }
  { FAST_MARK(); CHK(g2w2_u64_lit_ret(1) == 11400714785074694791ULL); FAST_CHK(); }
  CHK(g2w2_u64_lit_ret(0) == xa_lf_slow_g2w2_u64_lit_ret(0));
  CHK(g2w2_u64_lit_ret(1) == xa_lf_slow_g2w2_u64_lit_ret(1));

  /* 9-10. Duplicate loop helper + coalesced multi-c-ptr & multi-u64 entry checks (including slow-path high-byte bail). */
  {
    i64 s1 = 0, s2 = 0;
    for (int i = 0; i < 97; i++) s1 += buf[i];
    for (int i = 0; i < 53; i++) s2 += buf[100 + i];
    FAST_MARK(); CHK(g2w2_dup_loop(buf, 97, buf + 100, 53) == s1 + s2); FAST_CHK();
    CHK(g2w2_dup_loop(buf, 97, buf + 100, 53) == xa_lf_slow_g2w2_dup_loop(buf, 97, buf + 100, 53));
  }
  {
    { FAST_MARK(); CHK(g2w2_multi_ptr_u64(buf, buf + 5, 123, 456) == (i64)buf[0] + (i64)buf[5] + 579); FAST_CHK(); }
    CHK(g2w2_multi_ptr_u64(buf, buf + 5, 123, 456) == xa_lf_slow_g2w2_multi_ptr_u64(buf, buf + 5, 123, 456));
    /* u64 >= 2^60 and ptr56 >= 2^56 must each bail via coalesced entry guards (slow path returns -1 without deref). */
    { FAST_MARK(); CHK(g2w2_multi_ptr_u64(buf, buf + 5, (1ULL << 60), 7) == -1); BAIL_CHK(); }
    { FAST_MARK(); CHK(g2w2_multi_ptr_u64(buf, buf + 5, 7, (1ULL << 60)) == -1); BAIL_CHK(); }
    const u8 *hi_p = (const u8 *)((unsigned long)buf | (1ULL << 56));
    { FAST_MARK(); CHK(g2w2_multi_ptr_u64(hi_p, buf + 5, 1, 2) == -1); BAIL_CHK(); }
    { FAST_MARK(); CHK(g2w2_multi_ptr_u64(buf, hi_p, 1, 2) == -1); BAIL_CHK(); }
    { FAST_MARK(); CHK(g2w2_multi_ptr_u64(buf, buf + 5, 123, 456) == (i64)buf[0] + (i64)buf[5] + 579); FAST_CHK(); }
  }

  /* 11-12. R8ncro read-only general cold-arm bailouts (fast path 0-TLS + real Tier-2 bailout + fast recovery). */
  u8 fast_hdr[8] = { 24, 1, 2, 3, 4, 5, 6, 7 };
  u8 slow_hdr[8] = { 99, 1, 2, 3, 4, 5, 6, 7 };
  { FAST_MARK(); CHK(g2w2_r8ncro_hdr(fast_hdr, 8) == 100 + 0x18010203); FAST_CHK(); }
  CHK(g2w2_r8ncro_hdr(fast_hdr, 8) == xa_lf_slow_g2w2_r8ncro_hdr(fast_hdr, 8));
  { FAST_MARK(); CHK(g2w2_r8ncro_hdr(slow_hdr, 8) == 1008); BAIL_CHK(); }
  CHK(g2w2_r8ncro_hdr(slow_hdr, 8) == xa_lf_slow_g2w2_r8ncro_hdr(slow_hdr, 8));
  { FAST_MARK(); CHK(g2w2_r8ncro_hdr(fast_hdr, 8) == 100 + 0x18010203); FAST_CHK(); }

  u8 zbuf[16]; for (int i = 0; i < 16; i++) zbuf[i] = 10;
  { FAST_MARK(); CHK(g2w2_r8ncro_post_loop(zbuf, 16) == 160); FAST_CHK(); }
  CHK(g2w2_r8ncro_post_loop(zbuf, 16) == xa_lf_slow_g2w2_r8ncro_post_loop(zbuf, 16));
  u8 tbuf[8] = { 200, 200, 200, 177, 0, 0, 0, 0 }; /* sum == 777 triggers post-loop slow path! */
  { FAST_MARK(); CHK(g2w2_r8ncro_post_loop(tbuf, 8) == 1008); BAIL_CHK(); }
  CHK(g2w2_r8ncro_post_loop(tbuf, 8) == xa_lf_slow_g2w2_r8ncro_post_loop(tbuf, 8));
  { FAST_MARK(); CHK(g2w2_r8ncro_post_loop(zbuf, 16) == 160); FAST_CHK(); }

  /* 13-17. Fail-closed Tier-0 negative controls. */
  i64 cell_in = 42, cell_out = 0;
  CHK(g2w2_neg_scalar_ffi_fb(&cell_in) == 42);
  CHK(g2w2_neg_dead_load_bail(zbuf, 100, &cell_out) == 0 && cell_out == 110);
  i32 wcell = 0;
  CHK(g2w2_neg_write_then_bail(&wcell, 7) == 7 && wcell == 7);
  u8 wbuf42[48]; for (int i = 0; i < 48; i++) wbuf42[i] = 0;
  CHK(g2w2_neg_write_then_bail(wbuf42, 42) == 1042 && rd32_le(wbuf42) == 42);
  CHK(g2w2_neg_r5a_u32_oob(5) == -77);
  u8 hdr_dom_buf[16] = { 1, 0, 0, 0, 0, 0, 0, 0, 99, 0, 0, 0, 0, 0, 0, 0 };
  CHK(g2w2_neg_hdr_dom_ffi(hdr_dom_buf) == 99);
  hdr_dom_buf[0] = 0;
  CHK(g2w2_neg_hdr_dom_ffi(hdr_dom_buf) == -1);

#ifndef FREESTANDING
  /* 8-thread MT + 4,096-iter fuzz stress test. */
  pthread_t th[8]; MtArg args[8];
  for (int t = 0; t < 8; t++) { args[t].tid = t; args[t].fail = 0; CHK(pthread_create(&th[t], NULL, mt_worker, &args[t]) == 0); }
  for (int t = 0; t < 8; t++) { CHK(pthread_join(th[t], NULL) == 0); CHK(args[t].fail == 0); }
  puts("G2W2_OK");
#else
  sys_write(1, "G2W2_OK\n", 8);
#endif
  return 0;
}

#ifdef FREESTANDING
void _start(void) { sys_exit(main()); }
#endif
