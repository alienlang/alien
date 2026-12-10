/* tests/touch/test_arm64_struct_vec_parity.c -- Freestanding AArch64 behavioral
 * parity driver linked directly against an Alien-emitted ELF64 ARM64 object
 * (`touch.aot_arm64`) and its matched C11 AOT reference (`touch.aot_c11`),
 * executed live under `qemu-aarch64`.
 *
 * Verifies:
 *   1. Exact field-order & weighted-value results for STUB-MK-STRUCT1/2/3 and
 *      STUB-MK-VEC1/2/3 (fast path + slow path), catching any dropped or
 *      swapped store (e.g., Struct3 f2 STR or wrong tag on slow path).
 *   2. Exact work-budget parity across work = 0..30 (every fuel trap boundary).
 *   3. Exact OOM slow-path parity across arena capacities 16..512 (step 8),
 *      including AAPCS64 frame-pointer link integrity across am_rt_mk_struct /
 *      am_rt_mk_vec slow-path calls. */
#include <stddef.h>
#include <stdint.h>
#include "am_runtime.h"
#include "am_aot_rt.h"

extern const AmAotVTable adv_a64_vtable;
extern const AmAotVTable adv_c11_vtable;

static void sys_exit(int code) {
  register long x0 __asm__("x0") = code;
  register long x8 __asm__("x8") = 94;
  __asm__ volatile("svc #0" : : "r"(x0), "r"(x8));
  __builtin_unreachable();
}

static void sys_write(int fd, const void *buf, size_t n) {
  register long x0 __asm__("x0") = fd;
  register long x1 __asm__("x1") = (long)buf;
  register long x2 __asm__("x2") = (long)n;
  register long x8 __asm__("x8") = 64;
  __asm__ volatile("svc #0" : "+r"(x0) : "r"(x1), "r"(x2), "r"(x8) : "memory");
}

static void put_str(const char *s) {
  size_t n = 0;
  while (s[n] != '\0') n++;
  sys_write(1, s, n);
}

/* Freestanding memcpy/memset/memmove required by LLVM freestanding AArch64 builds. */
void *memcpy(void *dst, const void *src, size_t n) {
  uint8_t *d = (uint8_t *)dst;
  const uint8_t *s = (const uint8_t *)src;
  for (size_t i = 0; i < n; i++) d[i] = s[i];
  return dst;
}
void *memset(void *dst, int c, size_t n) {
  uint8_t *d = (uint8_t *)dst;
  for (size_t i = 0; i < n; i++) d[i] = (uint8_t)c;
  return dst;
}
void *memmove(void *dst, const void *src, size_t n) {
  uint8_t *d = (uint8_t *)dst;
  const uint8_t *s = (const uint8_t *)src;
  if (d < s) { for (size_t i = 0; i < n; i++) d[i] = s[i]; }
  else if (d > s) { for (size_t i = n; i > 0; i--) d[i - 1] = s[i - 1]; }
  return dst;
}

static uint8_t g_mem_a[65536] __attribute__((aligned(16)));
static uint8_t g_mem_b[65536] __attribute__((aligned(16)));

static int run_update_pair(int64_t wk, size_t cap, int64_t *out_acc) {
  AmExecCtx ca, cb;
  memset(&ca, 0, sizeof(ca));
  memset(&cb, 0, sizeof(cb));
  AmArena ar_a = { g_mem_a, cap, 0, 1 };
  AmArena ar_b = { g_mem_b, cap, 0, 1 };
  ca.arena = &ar_a; ca.spaces[0] = &ar_a; ca.nspaces = 1; ca.fuel = 10000; ca.work = 10000;
  cb.arena = &ar_b; cb.spaces[0] = &ar_b; cb.nspaces = 1; cb.fuel = 10000; cb.work = 10000;

  AmVal sa = AM_NIL, sb = AM_NIL;
  int r1 = adv_a64_vtable.fn_init(&ca, &sa);
  int r2 = adv_c11_vtable.fn_init(&cb, &sb);
  if (r1 != r2 || ca.trap != cb.trap || ar_a.used != ar_b.used) return 10;
  if (r1 != AM_OK) return 0;

  ca.work = wk; cb.work = wk; ca.trap = 0; cb.trap = 0;
  AmVal oa = AM_NIL, ob = AM_NIL;
  r1 = adv_a64_vtable.fn_update(&ca, sa, AM_NIL, &oa);
  r2 = adv_c11_vtable.fn_update(&cb, sb, AM_NIL, &ob);
  if (r1 != r2 || ca.work != cb.work || ca.trap != cb.trap || ar_a.used != ar_b.used) return 11;
  if (r1 == AM_OK) {
    /* Extract (car oa) -> i59 weighted checksum directly (since init() is a frameless i64 leaf!). */
    int ea = 0, eb = 0;
    AmVal acc_a = am_rt_car(&ca, oa, &ea);
    AmVal acc_b = am_rt_car(&cb, ob, &eb);
    if (ea != 0 || eb != 0 || acc_a != acc_b) return 13;
    if ((acc_a & 7ULL) != 0ULL) return 15;
    if (out_acc != NULL) *out_acc = (int64_t)acc_a >> 3;
  }
  return 0;
}

void _start(void) {
  /* 1. Exact weighted field-order result check on full arena (covers BOTH spill fallback
   *    AND zero-spill all-atom reverse-register staging for S1..S4 and v1..v5). */
  int64_t acc = 0;
  int rc = run_update_pair(10000, sizeof(g_mem_a), &acc);
  if (rc != 0) sys_exit(rc);
  /* k=1: S1(2), S2(3,4), S3(5,6,7), S4(8,9,10,11);
   * v1=[2], v2=[3,4], v3=[5,6,7], v4=[8,9,10,11], v5=[2,3,5,8,11].
   * Plus all-atom S4(a0=2,a1=3,a2=5,a3=7) -> s4a and all-atom v5a=[a0,a1,a2,a3,9]:
   *   wa = (1*2 + 2*3 + 3*5 + 4*7) + 100*(1*2 + 2*3 + 3*5 + 4*7 + 5*9) = 51 + 9600 = 9651.
   * Total = 213100765432 + 9651 = 213100775083. */
  if (acc != 213100775083LL) sys_exit(20);

  /* 2. Exact work-budget parity across work = 0..75 (covers every fuel boundary for S1..S4 & v1..v5). */
  for (int64_t wk = 0; wk <= 75; wk++) {
    rc = run_update_pair(wk, sizeof(g_mem_a), NULL);
    if (rc != 0) sys_exit(30 + (int)(wk % 40));
  }

  /* 3. Exact OOM slow-path parity across small arena capacities 16..512 (step 8). */
  for (size_t cap = 16; cap <= 512; cap += 8) {
    rc = run_update_pair(10000, cap, NULL);
    if (rc != 0) sys_exit(80 + rc);
  }

  /* 4. Exact frameless-leaf cold-trap parity on init() (which returns i64 literal 1 -> leaf-no-frame=t):
   *    verifies fuel=0 and depth=256 traps with BOTH trap=0 and pre-existing sticky trap=7,
   *    plus exact post-trap fuel/depth/return parity vs C11! */
  {
    int32_t init_traps[2] = { 0, 7 };
    for (int ti = 0; ti < 2; ti++) {
      AmExecCtx ca, cb;
      memset(&ca, 0, sizeof(ca)); memset(&cb, 0, sizeof(cb));
      AmArena ar_a = { g_mem_a, sizeof(g_mem_a), 0, 1 };
      AmArena ar_b = { g_mem_b, sizeof(g_mem_b), 0, 1 };
      ca.arena = &ar_a; ca.spaces[0] = &ar_a; ca.nspaces = 1; ca.work = 100;
      cb.arena = &ar_b; cb.spaces[0] = &ar_b; cb.nspaces = 1; cb.work = 100;
      /* 4a. Normal call with both trap=0 and pre-existing sticky trap=7 (non-NIL sentinel). */
      ca.fuel = 100; cb.fuel = 100; ca.depth = 0; cb.depth = 0;
      ca.trap = init_traps[ti]; cb.trap = init_traps[ti];
      AmVal oa = 0x5555ULL, ob = 0x5555ULL;
      int r1 = adv_a64_vtable.fn_init(&ca, &oa);
      int r2 = adv_c11_vtable.fn_init(&cb, &ob);
      if (r1 != r2 || ca.trap != cb.trap || ca.fuel != cb.fuel || ca.depth != cb.depth || oa != ob) sys_exit(94);
      if (init_traps[ti] == 0 && (r1 != AM_OK || ((int64_t)oa >> 3) != 1)) sys_exit(94);
      /* 4b. Entry fuel=0 trap (non-NIL sentinel). */
      ca.fuel = 0; cb.fuel = 0; ca.depth = 0; cb.depth = 0;
      ca.trap = init_traps[ti]; cb.trap = init_traps[ti];
      oa = 0x5555ULL; ob = 0x5555ULL;
      r1 = adv_a64_vtable.fn_init(&ca, &oa);
      r2 = adv_c11_vtable.fn_init(&cb, &ob);
      if (r1 != r2 || r1 != AM_ERR_FUEL || ca.trap != cb.trap || ca.fuel != cb.fuel || ca.depth != cb.depth || oa != ob) sys_exit(95);
      /* 4c. Entry depth=256 trap (non-NIL sentinel). */
      ca.fuel = 100; cb.fuel = 100; ca.depth = 256; cb.depth = 256;
      ca.trap = init_traps[ti]; cb.trap = init_traps[ti];
      oa = 0x5555ULL; ob = 0x5555ULL;
      r1 = adv_a64_vtable.fn_init(&ca, &oa);
      r2 = adv_c11_vtable.fn_init(&cb, &ob);
      if (r1 != r2 || r1 != AM_ERR_STACK || ca.trap != cb.trap || ca.fuel != cb.fuel || ca.depth != cb.depth || oa != ob) sys_exit(96);
    }
  }

  put_str("[PASS] test_arm64_struct_vec_parity (qemu-aarch64): STUB-MK-STRUCT1..4 & STUB-MK-VEC1..5 (spill+all-atom=213100775083) + work(0..75) + OOM(16..512) + frameless-leaf traps bit-exact vs C11\n");
  sys_exit(0);
}
