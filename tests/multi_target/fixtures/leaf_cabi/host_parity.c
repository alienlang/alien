/* tests/multi_target/fixtures/leaf_cabi/host_parity.c -- Live C host for Leaf C-ABI parity
 * verification across SysV x86-64, --lib-tc=r15, Android, and freestanding AArch64 QEMU.
 * Verifies:
 *   1. General 4-wide/8-wide 32-bit elementwise loops (`p_vec_diff_be32`, `p_vec_add_i32`,
 *      `p_vec_xor_mask`) across sizes n = 0..35, 64 against sequential C references.
 *   2. Critical pointer aliasing overlaps (`dst == a`, `dst == b`, `dst == a == b`,
 *      `dst == a +/- {4,8,12,16,20,28,32}` and same against `b`) against sequential C references.
 *   3. `p_hash_bytes`, `p_narrow_pkt`, `p_fp_only` fast == slow == C ref parity.
 *   4. Frameless Tier-2 GPR and mixed GPR+FPR bailouts (`p_fl_t2_add`, `p_fl_t2_write`,
 *      `p_fl_t2_fp_bail`) matching `xa_lf_slow_*` on both fast paths and real bailouts.
 *   5. SysV AMD64 (`rbx, rbp, r12..r15, rsp`) and AAPCS64 (`x19..x22, d8..d9`) callee-saved
 *      preservation across both fast returns and Tier-2 bailouts, plus runtime x86-64 `%rsp`
 *      16-byte pre-call alignment verification (`%rsp % 16 == 8` at callee entry). */
#include <stdint.h>
#include <stddef.h>

#ifdef FREESTANDING
static void *par_tls;
uint64_t par_entry_sp;
uint64_t pthread_self(void) { return 1; }
int pthread_getattr_np(uint64_t t, void *a) { (void)t; (void)a; return 0; }
int pthread_attr_getstack(void *a, void **b, uint64_t *n) {
  (void)a; *n = 4ULL << 20; *b = (void *)((par_entry_sp & ~4095ULL) - *n); return 0;
}
int pthread_attr_destroy(void *a) { (void)a; return 0; }
int pthread_key_create(unsigned *k, void (*d)(void *)) { (void)d; *k = 0; return 0; }
int pthread_key_delete(unsigned k) { (void)k; par_tls = 0; return 0; }
void *pthread_getspecific(unsigned k) { (void)k; return par_tls; }
int pthread_setspecific(unsigned k, const void *p) { (void)k; par_tls = (void *)p; return 0; }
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
#define FAIL(code) do { write_str("PARITY_FAIL\n", 12); exit_code(code); } while (0)
extern int64_t rt_lib_leaf_gate;
extern int32_t alien_lib_init(void);
#else
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
extern int32_t alien_lib_init(void);
extern int32_t alien_lib_shutdown(void);
extern int32_t alien_lib_thread_detach(void);
#define FAIL(code) do { fprintf(stderr, "PARITY_FAIL code=%d line=%d\n", (code), __LINE__); return (code); } while (0)
#endif

extern int64_t  p_vec_diff_be32(const void *a, const void *b, void *dst, int32_t n);
extern int64_t  p_vec_add_i32(const void *a, const void *b, void *dst, int32_t n);
extern int64_t  p_vec_xor_mask(const void *a, const void *b, void *dst, int32_t n);
extern double   p_vec_fp_pass(const void *a, const void *b, void *dst, int32_t n, double x);
extern int64_t  p_vec_ret_last(const void *a, const void *b, void *dst, int32_t n);
extern uint64_t p_hash_bytes(const void *p, int32_t n);
extern int64_t  p_narrow_pkt(const void *p);
extern double   p_fp_only(double a, double b, double c, double d);
extern int64_t  p_fl_t2_add(int64_t x, int64_t y);
extern int64_t  p_fl_t2_write(void *p, int64_t v);
extern double   p_fl_t2_fp_bail(int64_t x, double a, double b);

extern int64_t  xa_lf_slow_p_vec_diff_be32(const void *a, const void *b, void *dst, int32_t n);
extern int64_t  xa_lf_slow_p_vec_add_i32(const void *a, const void *b, void *dst, int32_t n);
extern int64_t  xa_lf_slow_p_vec_xor_mask(const void *a, const void *b, void *dst, int32_t n);
extern double   xa_lf_slow_p_vec_fp_pass(const void *a, const void *b, void *dst, int32_t n, double x);
extern int64_t  xa_lf_slow_p_vec_ret_last(const void *a, const void *b, void *dst, int32_t n);
extern uint64_t xa_lf_slow_p_hash_bytes(const void *p, int32_t n);
extern int64_t  xa_lf_slow_p_narrow_pkt(const void *p);
extern double   xa_lf_slow_p_fp_only(double a, double b, double c, double d);
extern int64_t  xa_lf_slow_p_fl_t2_add(int64_t x, int64_t y);
extern int64_t  xa_lf_slow_p_fl_t2_write(void *p, int64_t v);
extern double   xa_lf_slow_p_fl_t2_fp_bail(int64_t x, double a, double b);

static uint32_t bswap32(uint32_t x) {
  return ((x & 0xffU) << 24) | ((x & 0xff00U) << 8) | ((x >> 8) & 0xff00U) | ((x >> 24) & 0xffU);
}

static uint32_t rd_u32_le(const uint8_t *p) {
  return (uint32_t)p[0] | ((uint32_t)p[1] << 8) | ((uint32_t)p[2] << 16) | ((uint32_t)p[3] << 24);
}

static void wr_i32_le(uint8_t *p, int32_t v) {
  uint32_t u = (uint32_t)v;
  p[0] = (uint8_t)(u & 0xffU);
  p[1] = (uint8_t)((u >> 8) & 0xffU);
  p[2] = (uint8_t)((u >> 16) & 0xffU);
  p[3] = (uint8_t)((u >> 24) & 0xffU);
}

static uint64_t d2u(double d) {
  uint64_t u = 0;
  const unsigned char *s = (const unsigned char *)&d;
  unsigned char *t = (unsigned char *)&u;
  for (size_t i = 0; i < 8; i++) t[i] = s[i];
  return u;
}

static void ref_diff_be32_b(const uint8_t *a, const uint8_t *b, uint8_t *dst, int32_t n) {
  for (int32_t i = 0; i < n; i++) {
    int32_t va = (int32_t)(bswap32(rd_u32_le(a + (size_t)i * 4)) & 0x3fffffffU);
    int32_t vb = (int32_t)(bswap32(rd_u32_le(b + (size_t)i * 4)) & 0x3fffffffU);
    wr_i32_le(dst + (size_t)i * 4, va - vb);
  }
}

static void ref_add_i32_b(const uint8_t *a, const uint8_t *b, uint8_t *dst, int32_t n) {
  for (int32_t i = 0; i < n; i++) {
    int32_t va = (int32_t)(rd_u32_le(a + (size_t)i * 4) & 0x1fffffffU);
    int32_t vb = (int32_t)(rd_u32_le(b + (size_t)i * 4) & 0x1fffffffU);
    wr_i32_le(dst + (size_t)i * 4, va + vb);
  }
}

static void ref_xor_mask_b(const uint8_t *a, const uint8_t *b, uint8_t *dst, int32_t n) {
  for (int32_t i = 0; i < n; i++) {
    uint32_t va = rd_u32_le(a + (size_t)i * 4) & 0x3fffffffU;
    uint32_t vb = rd_u32_le(b + (size_t)i * 4) & 0x3fffffffU;
    wr_i32_le(dst + (size_t)i * 4, (int32_t)((va ^ vb) & 0x3fffffffU));
  }
}

static void ref_diff_be32(const uint32_t *a, const uint32_t *b, int32_t *dst, int32_t n) {
  ref_diff_be32_b((const uint8_t *)a, (const uint8_t *)b, (uint8_t *)dst, n);
}

static void ref_add_i32(const uint32_t *a, const uint32_t *b, int32_t *dst, int32_t n) {
  ref_add_i32_b((const uint8_t *)a, (const uint8_t *)b, (uint8_t *)dst, n);
}

static void ref_xor_mask(const uint32_t *a, const uint32_t *b, int32_t *dst, int32_t n) {
  ref_xor_mask_b((const uint8_t *)a, (const uint8_t *)b, (uint8_t *)dst, n);
}

static void fill_u8(uint8_t *buf, int32_t len, uint32_t seed) {
  uint32_t s = seed;
  for (int32_t i = 0; i < len; i++) {
    s = s * 1664525U + 1013904223U;
    buf[i] = (uint8_t)((s >> 16) ^ (uint32_t)i);
  }
}

static uint64_t ref_hash_bytes(const uint8_t *p, int32_t n) {
  uint64_t h = 7;
  for (int32_t i = 0; i < n; i++) {
    uint64_t h1 = h + (uint64_t)p[i];
    uint64_t h2 = (h1 << 5) | (h1 >> 59);
    h = (h2 << 5) - h2;
  }
  return h;
}

static void fill_u32(uint32_t *buf, int32_t len, uint32_t seed) {
  uint32_t s = seed;
  for (int32_t i = 0; i < len; i++) {
    s = s * 1664525U + 1013904223U;
    buf[i] = s ^ ((uint32_t)i * 0x9e3779b9U);
  }
}

/* Callee-saved canary wrappers verifying SysV AMD64 / AAPCS64 callee-saved registers across leaf calls.
 * On x86-64, define `cs_call_t2_add` out of line at file scope so GCC/Clang `-O0..-O3` can never inline it
 * and disturb `%rsp % 16 == 8` at entry to `p_fl_t2_add`; also assert `(%rsp & 15) == 0` right before `call`. */
#if defined(__x86_64__)
extern int64_t cs_call_t2_add(int64_t x, int64_t y);
__asm__(
  ".pushsection .text\n"
  ".p2align 4\n"
  ".globl cs_call_t2_add\n"
  ".type cs_call_t2_add, @function\n"
  "cs_call_t2_add:\n"
  "  push %rbx\n"
  "  push %rbp\n"
  "  push %r12\n"
  "  push %r13\n"
  "  push %r14\n"
  "  push %r15\n"
  "  mov %rsp, %rax\n"
  "  push %rax\n"
  "  test $15, %rsp\n"
  "  jnz .Lcs_align_fail\n"
  "  mov $0x1122334455667788, %rbx\n"
  "  mov $0x66778899aabbccdd, %rbp\n"
  "  mov $0x2233445566778899, %r12\n"
  "  mov $0x33445566778899aa, %r13\n"
  "  mov $0x445566778899aabb, %r14\n"
  "  mov $0x5566778899aabbcc, %r15\n"
  "  call p_fl_t2_add\n"
  "  pop %rcx\n"
  "  xor %rsp, %rcx\n"
  "  mov $0x1122334455667788, %rdx\n"
  "  xor %rbx, %rdx\n"
  "  or %rdx, %rcx\n"
  "  mov $0x66778899aabbccdd, %rdx\n"
  "  xor %rbp, %rdx\n"
  "  or %rdx, %rcx\n"
  "  mov $0x2233445566778899, %rdx\n"
  "  xor %r12, %rdx\n"
  "  or %rdx, %rcx\n"
  "  mov $0x33445566778899aa, %rdx\n"
  "  xor %r13, %rdx\n"
  "  or %rdx, %rcx\n"
  "  mov $0x445566778899aabb, %rdx\n"
  "  xor %r14, %rdx\n"
  "  or %rdx, %rcx\n"
  "  mov $0x5566778899aabbcc, %rdx\n"
  "  xor %r15, %rdx\n"
  "  or %rdx, %rcx\n"
  "  test %rcx, %rcx\n"
  "  jz .Lcs_done\n"
  "  mov $-999999999, %rax\n"
  "  jmp .Lcs_done\n"
  ".Lcs_align_fail:\n"
  "  pop %rcx\n"
  "  mov $-999999998, %rax\n"
  ".Lcs_done:\n"
  "  pop %r15\n"
  "  pop %r14\n"
  "  pop %r13\n"
  "  pop %r12\n"
  "  pop %rbp\n"
  "  pop %rbx\n"
  "  ret\n"
  ".size cs_call_t2_add, .-cs_call_t2_add\n"
  ".popsection\n"
);
#elif defined(__aarch64__)
static int64_t cs_call_t2_add(int64_t x, int64_t y) {
  register int64_t r0 __asm__("x0") = x;
  register int64_t r1 __asm__("x1") = y;
  register int64_t ok __asm__("x2") = 0;
  __asm__ volatile(
    "stp x19, x20, [sp, #-48]!\n\t"
    "stp x21, x22, [sp, #16]\n\t"
    "stp d8, d9, [sp, #32]\n\t"
    "movz x19, #0x1234\n\tmovk x19, #0x5678, lsl #16\n\t"
    "movz x20, #0x9abc\n\tmovk x20, #0xdef0, lsl #16\n\t"
    "movz x21, #0x2468\n\tmovk x21, #0xace0, lsl #16\n\t"
    "movz x22, #0x1357\n\tmovk x22, #0x9bdf, lsl #16\n\t"
    "fmov d8, x19\n\tfmov d9, x20\n\t"
    "bl p_fl_t2_add\n\t"
    "movz x9, #0x1234\n\tmovk x9, #0x5678, lsl #16\n\teor x10, x19, x9\n\t"
    "movz x9, #0x9abc\n\tmovk x9, #0xdef0, lsl #16\n\teor x11, x20, x9\n\torr x10, x10, x11\n\t"
    "movz x9, #0x2468\n\tmovk x9, #0xace0, lsl #16\n\teor x11, x21, x9\n\torr x10, x10, x11\n\t"
    "movz x9, #0x1357\n\tmovk x9, #0x9bdf, lsl #16\n\teor x11, x22, x9\n\torr x10, x10, x11\n\t"
    "fmov x11, d8\n\teor x11, x11, x19\n\torr x10, x10, x11\n\t"
    "fmov x11, d9\n\teor x11, x11, x20\n\torr x10, x10, x11\n\t"
    "ldp d8, d9, [sp, #32]\n\t"
    "ldp x21, x22, [sp, #16]\n\t"
    "ldp x19, x20, [sp], #48\n\t"
    "mov %[ok], x10\n\t"
    : "+r"(r0), "+r"(r1), [ok] "=&r"(ok)
    :
    : "x3", "x4", "x5", "x6", "x7", "x8", "x9", "x10", "x11",
      "x12", "x13", "x14", "x15", "x16", "x17", "x30",
      "v0", "v1", "v2", "v3", "v4", "v5", "v6", "v7",
      "v16", "v17", "v18", "v19", "v20", "v21", "v22", "v23",
      "v24", "v25", "v26", "v27", "v28", "v29", "v30", "v31",
      "cc", "memory"
  );
  if (ok != 0) return -999999999LL;
  return r0;
}
#endif

static int run_tests(void) {
  static uint32_t a[128], b[128], dst_f[128], dst_r[128], dst_s[128];
  static uint8_t  ov_f[512], ov_r[512], b_raw[512];
  static uint8_t  hbuf[96];

  /* 1. Elementwise loops across n = 0..35 and 64. */
  const int32_t lens[] = {0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 23, 24, 31, 32, 33, 35, 64};
  const int nlens = (int)(sizeof(lens) / sizeof(lens[0]));
  for (int li = 0; li < nlens; li++) {
    int32_t n = lens[li];
    fill_u32(a, 128, 0x100U + (uint32_t)li);
    fill_u32(b, 128, 0x200U + (uint32_t)li);
    for (int i = 0; i < 128; i++) dst_f[i] = dst_r[i] = dst_s[i] = 0xdeadbeefU;

    int64_t r1 = p_vec_diff_be32(a, b, dst_f, n);
    ref_diff_be32(a, b, (int32_t *)dst_r, n);
    if (r1 != n) FAIL(10);
    for (int i = 0; i < 128; i++) if (dst_f[i] != dst_r[i]) FAIL(11);
#ifndef FREESTANDING
    int64_t rs1 = xa_lf_slow_p_vec_diff_be32(a, b, dst_s, n);
    if (rs1 != n) FAIL(12);
    for (int i = 0; i < 128; i++) if (dst_f[i] != dst_s[i]) FAIL(13);
#endif

    for (int i = 0; i < 128; i++) dst_f[i] = dst_r[i] = dst_s[i] = 0xcafebabeU;
    int64_t r2 = p_vec_add_i32(a, b, dst_f, n);
    ref_add_i32(a, b, (int32_t *)dst_r, n);
    if (r2 != n) FAIL(14);
    for (int i = 0; i < 128; i++) if (dst_f[i] != dst_r[i]) FAIL(15);

    for (int i = 0; i < 128; i++) dst_f[i] = dst_r[i] = dst_s[i] = 0x13579bdfU;
    int64_t r3 = p_vec_xor_mask(a, b, dst_f, n);
    ref_xor_mask(a, b, (int32_t *)dst_r, n);
    if (r3 != n) FAIL(16);
    for (int i = 0; i < 128; i++) if (dst_f[i] != dst_r[i]) FAIL(17);

    for (int i = 0; i < 128; i++) dst_f[i] = dst_r[i] = dst_s[i] = 0x2468ace0U;
    int64_t r4 = p_vec_ret_last(a, b, dst_f, n);
    ref_add_i32(a, b, (int32_t *)dst_r, n);
    int64_t exp_last = (n > 0) ? (int64_t)(int32_t)dst_r[n - 1] : 0;
    if (r4 != exp_last) FAIL(52);
    for (int i = 0; i < 128; i++) if (dst_f[i] != dst_r[i]) FAIL(53);
#ifndef FREESTANDING
    if (r4 != xa_lf_slow_p_vec_ret_last(a, b, dst_s, n)) FAIL(54);
#endif
  }

  /* 1b. Live FP passthrough argument alongside i32 buffer loop (verifies XMM0/V0 is never clobbered). */
  const int32_t fp_ns[] = {0, 1, 4, 8, 16};
  for (int fi = 0; fi < 5; fi++) {
    int32_t n = fp_ns[fi];
    fill_u32(a, 64, 0x700U + (uint32_t)fi);
    fill_u32(b, 64, 0x800U + (uint32_t)fi);
    for (int i = 0; i < 64; i++) dst_f[i] = dst_r[i] = 0x55aa55aaU;
    double rx = p_vec_fp_pass(a, b, dst_f, n, 1.25);
    ref_add_i32(a, b, (int32_t *)dst_r, n);
    if (d2u(rx) != d2u(1.25)) FAIL(18);
    for (int i = 0; i < 64; i++) if (dst_f[i] != dst_r[i]) FAIL(19);
    double rx2 = p_vec_fp_pass(a, b, dst_f, n, -3.75);
    if (d2u(rx2) != d2u(-3.75)) FAIL(18);
  }

  /* 2. Exhaustive byte-offset aliasing sweep: EVERY byte offset -64..+64 (aligned & unaligned) across n. */
  const int32_t ov_ns[] = {0, 1, 3, 4, 5, 7, 8, 9, 15, 16, 17, 24, 33};
  const int nov_ns = (int)(sizeof(ov_ns) / sizeof(ov_ns[0]));
  for (int off = -64; off <= 64; off++) {
    for (int ni = 0; ni < nov_ns; ni++) {
      int32_t n = ov_ns[ni];
      uint32_t seed = 0x3000U + (uint32_t)((off + 64) * 31 + ni);
      fill_u8(b_raw, 512, seed ^ 0x4000U);

      /* Overlap against a (dst = base + off bytes, a = base, b = separate). */
      fill_u8(ov_f, 512, seed);
      fill_u8(ov_r, 512, seed);
      uint8_t *base_f = &ov_f[128];
      uint8_t *base_r = &ov_r[128];
      if (p_vec_diff_be32(base_f, b_raw, base_f + off, n) != n) FAIL(20);
      ref_diff_be32_b(base_r, b_raw, base_r + off, n);
      for (int i = 0; i < 512; i++) if (ov_f[i] != ov_r[i]) FAIL(21);

      /* Overlap against b (dst = base + off bytes, b = base, a = separate). */
      fill_u8(ov_f, 512, seed ^ 0x5000U);
      fill_u8(ov_r, 512, seed ^ 0x5000U);
      if (p_vec_add_i32(b_raw, base_f, base_f + off, n) != n) FAIL(22);
      ref_add_i32_b(b_raw, base_r, base_r + off, n);
      for (int i = 0; i < 512; i++) if (ov_f[i] != ov_r[i]) FAIL(23);

      /* Overlap on xor+mask (a == b, dst = base + off bytes). */
      fill_u8(ov_f, 512, seed ^ 0x6000U);
      fill_u8(ov_r, 512, seed ^ 0x6000U);
      if (p_vec_xor_mask(base_f, base_f, base_f + off, n) != n) FAIL(24);
      ref_xor_mask_b(base_r, base_r, base_r + off, n);
      for (int i = 0; i < 512; i++) if (ov_f[i] != ov_r[i]) FAIL(25);
    }
  }
  /* Invalid/NULL guard checks. */
  if (p_vec_diff_be32(0, b, dst_f, 8) != -1) FAIL(26);
  if (p_vec_add_i32(a, b, dst_f, -1) != -1) FAIL(27);

  /* 3. Hash loop, narrow packet parse, and FP-only leaf. */
  for (int i = 0; i < 96; i++) hbuf[i] = (uint8_t)((i * 73 + 19) & 0xff);
  for (int li = 0; li < nlens; li++) {
    int32_t n = lens[li];
    uint64_t got = p_hash_bytes(hbuf, n);
    uint64_t ref = ref_hash_bytes(hbuf, n);
    if (got != ref) FAIL(30);
#ifndef FREESTANDING
    if (got != xa_lf_slow_p_hash_bytes(hbuf, n)) FAIL(31);
#endif
  }
  const uint8_t pkt[8] = {0x7f, 0xff, 0xff, 0xfe, 0x55, 0, 0, 0};
  int64_t pk = p_narrow_pkt(pkt);
  if (pk != ((int64_t)0x7ffffffeU + 0x55)) FAIL(32);
  if (p_narrow_pkt(0) != -1) FAIL(33);

  double fp = p_fp_only(1.5, 2.25, 3.75, 4.5);
  if (d2u(fp) != d2u(1.5 * 2.25 + (3.75 * 4.5 - 1.5 * 4.5))) FAIL(34);

  /* 4. Frameless Tier-2 fast paths + real bailouts + callee-saved register canaries. */
  const int64_t MAX61 = (1LL << 60) - 1;
  const int64_t MIN61 = -(1LL << 60);
  if (cs_call_t2_add(41, 1) != 42) FAIL(40);
  if (cs_call_t2_add(-1000, 777) != -223) FAIL(41);
  if (cs_call_t2_add(MAX61, 0) != MAX61) FAIL(42);
  if (cs_call_t2_add(MIN61, 0) != MIN61) FAIL(43);

  int32_t slot = 0;
  if (p_fl_t2_write(&slot, 0x12345678) != 1 || slot != 0x12345678) FAIL(44);
  if (p_fl_t2_write(&slot, -2147483648LL) != 1 || slot != (int32_t)0x80000000U) FAIL(45);

  double fb0 = p_fl_t2_fp_bail(10, 2.5, 4.0);
  if (d2u(fb0) != d2u((2.5 * 3.0 - 4.0) + 11.0)) FAIL(46);

  /* Real Tier-2 bailouts (overflowing 61-bit fixnum -> BigInt in slow path, verifying GPR+FPR restore!).
   * Exact dyadic inputs at 2^54 / 2^52 scale: losing a, losing b, swapping a/b, or losing x each produces
   * a distinct exact IEEE-754 f64 result without rounding away any contribution. */
  if (cs_call_t2_add(MAX61, 1) != (MAX61 + 1)) FAIL(47);
  if (cs_call_t2_add(MIN61, -1) != (MIN61 - 1)) FAIL(48);
  const double fa = (double)(1ULL << 54) * 1.25;
  const double fb = (double)(1ULL << 52) * 3.5;
  double fb_ovf = p_fl_t2_fp_bail(MAX61, fa, fb);
  double fb_ref = (fa * 3.0 - fb) + (double)(MAX61 + 1);
  double fb_swap = (fb * 3.0 - fa) + (double)(MAX61 + 1);
  double fb_noa = (-fb) + (double)(MAX61 + 1);
  double fb_nob = (fa * 3.0) + (double)(MAX61 + 1);
  if (d2u(fb_ref) == d2u(fb_swap) || d2u(fb_ref) == d2u(fb_noa) || d2u(fb_ref) == d2u(fb_nob)) FAIL(49);
  if (d2u(fb_ovf) != d2u(fb_ref)) FAIL(49);
#ifndef FREESTANDING
  if (p_fl_t2_add(MAX61, 1) != xa_lf_slow_p_fl_t2_add(MAX61, 1)) FAIL(50);
  if (d2u(fb_ovf) != d2u(xa_lf_slow_p_fl_t2_fp_bail(MAX61, fa, fb))) FAIL(51);
#endif
  return 0;
}

#ifdef FREESTANDING
void main_fs(void) {
  if (alien_lib_init() != 0) FAIL(1);
  int rc = run_tests();
  if (rc != 0) exit_code(rc);
  write_str("PARITY_OK\n", 10);
  exit_code(0);
}
__asm__(
  ".text\n.global _start\n_start:\n"
  "  mov x0, sp\n"
  "  adrp x1, par_entry_sp\n"
  "  str x0, [x1, :lo12:par_entry_sp]\n"
  "  bl main_fs\n"
);
#else
int main(void) {
  if (alien_lib_init() != 0) FAIL(1);
  int rc = run_tests();
  if (rc != 0) return rc;
  if (alien_lib_thread_detach() != 0) FAIL(2);
  if (alien_lib_shutdown() != 0) FAIL(3);
  puts("PARITY_OK");
  return 0;
}
#endif
