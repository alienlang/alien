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
   * v1=[2], v2=[3,4], v3=[5,6,7], v4=[8,9,10,11], v5=[2,3,5,8,11], v6=[2,3,4,5,6,7].
   * All-atom: s4a=(2,3,5,7), v5a=[2,3,5,7,9], v6a=[2,3,5,7,9,11].
   * w6 = 1*2 + 2*3 + 3*4 + 4*5 + 5*6 + 6*7 = 112; wv6a = 96 + 6*11 = 162;
   * sh1 = (1 << 5) + ((-1) >>a 1) + (((2^59 - 1) >>l 50)) = 32 + (-1) + 511 = 542.
   * wa = 51 + 9600 + 1120000 + 162000000 + 542 = 163130193.
   * Total = 213100765432 + 163130193 = 213263895625. */
  if (acc != 213263895625LL) sys_exit(20);

  /* 2. Exact work-budget parity across work = 0..95 (covers every fuel boundary for S1..S4 & v1..v6). */
  for (int64_t wk = 0; wk <= 95; wk++) {
    rc = run_update_pair(wk, sizeof(g_mem_a), NULL);
    if (rc != 0) sys_exit(30 + (int)(wk % 40));
  }

  /* 3. Exact OOM slow-path parity across small arena capacities 16..512 (step 8). */
  for (size_t cap = 16; cap <= 512; cap += 8) {
    rc = run_update_pair(10000, cap, NULL);
    if (rc != 0) sys_exit(80 + rc);
  }

  /* 3b. Exhaustive inline shift edge-case parity vs C11:
   *     - k = 2^53: shl k 5 = 2^58 -> AM_ERR_OVERFLOW (-2)
   *     - k = -10:  shl 64 58 -> 64-bit wrap to 0, ONLY the asr check traps AM_ERR_OVERFLOW (-2)
   *     - k = -11:  shl (-2^53) 5 == -2^58 (exact negative i59 min boundary, AM_OK)
   *     - k = -12:  shl (-2^53 - 1) 5 -> AM_ERR_OVERFLOW (-2)
   *     - k = -13:  k=0,1,57,58 across shl/shr-a/shr-l with negative LHS (incl. shr-l -1 0 == -1)
   *     - k = -14:  shl 1 -1 -> fallback am_rt_i59_op AM_ERR_SHIFT (-4)
   *     - k = -15:  shr-l 1 59 -> fallback am_rt_i59_op AM_ERR_SHIFT (-4) */
  {
    int64_t ks[7] = { INT64_C(1) << 53, -10, -11, -12, -13, -14, -15 };
    int exp_rc[7] = { AM_ERR_OVERFLOW, AM_ERR_OVERFLOW, AM_OK, AM_ERR_OVERFLOW, AM_OK, AM_ERR_SHIFT, AM_ERR_SHIFT };
    for (int ci = 0; ci < 7; ci++) {
      AmExecCtx ca, cb;
      memset(&ca, 0, sizeof(ca)); memset(&cb, 0, sizeof(cb));
      AmArena ar_a = { g_mem_a, sizeof(g_mem_a), 0, 1 };
      AmArena ar_b = { g_mem_b, sizeof(g_mem_b), 0, 1 };
      ca.arena = &ar_a; ca.spaces[0] = &ar_a; ca.nspaces = 1; ca.fuel = 10000; ca.work = 10000;
      cb.arena = &ar_b; cb.spaces[0] = &ar_b; cb.nspaces = 1; cb.fuel = 10000; cb.work = 10000;
      AmVal oa = 0, ob = 0;
      int r1 = adv_a64_vtable.fn_update(&ca, am_val_from_i59(ks[ci]), AM_NIL, &oa);
      int r2 = adv_c11_vtable.fn_update(&cb, am_val_from_i59(ks[ci]), AM_NIL, &ob);
      if (r1 != r2 || r1 != exp_rc[ci] || ca.trap != cb.trap) sys_exit(92);
      if (r1 == AM_OK) {
        AmPairObj *pa = (AmPairObj *)am_val_obj(&ca, oa, AM_TAG_PAIR);
        AmPairObj *pb = (AmPairObj *)am_val_obj(&cb, ob, AM_TAG_PAIR);
        if (!pa || !pb || pa->car != pb->car) sys_exit(93);
      } else if (oa != ob) {
        sys_exit(93);
      }
    }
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

  /* 5. Real live emit-spaces-scan provenance parity across spaces[0], spaces[1] (peel),
   *    spaces[2] (loop iter 0), spaces[3] (loop iter 1), spaces[1] with nspaces=1 (reject),
   *    arena_id mismatch (reject), and forged out-of-space pointer (reject)!
   *    Uses k=-777 which runs (ev-arg0 ev) -> STUB-STRUCT-GET directly on the passed AmStructObj! */
  {
    static uint8_t s1_buf[512] __attribute__((aligned(16)));
    static uint8_t s2_buf[512] __attribute__((aligned(16)));
    static uint8_t s3_buf[512] __attribute__((aligned(16)));
    static uint8_t bad_buf[512] __attribute__((aligned(16)));
    AmArena sp[4] = {
      { g_mem_a, sizeof(g_mem_a), 0, 1 },
      { s1_buf,  sizeof(s1_buf),  0, 2 },
      { s2_buf,  sizeof(s2_buf),  0, 3 },
      { s3_buf,  sizeof(s3_buf),  0, 4 }
    };
    /* Build identical 8-field Event structs directly in spaces[0], spaces[1], spaces[2], spaces[3],
     * plus one in bad_buf (unregistered arena) and one in spaces[1] with mismatched arena_id=99. */
    AmVal ev_vals[4];
    for (int si = 0; si < 4; si++) {
      AmStructObj *so = (AmStructObj *)(void *)sp[si].base;
      memset(so, 0, 16 + 8 * 8);
      so->hdr.kind_tag = AM_TAG_STRUCT;
      so->hdr.arena_id = sp[si].arena_id;
      so->hdr.payload_len = 8 + 8 * 8;
      so->type_tag = (32000U << 16) | 2U;
      so->field_count = 8U;
      AmVal *fs = am_struct_fields(so);
      for (int fi = 0; fi < 8; fi++) fs[fi] = am_val_from_i59(1000 * (si + 1) + fi);
      sp[si].used = 16 + 8 * 8;
      ev_vals[si] = am_val_make_ptr(so, AM_TAG_STRUCT);
    }
    /* Mismatched arena_id object stored inside spaces[1] at offset 128. */
    AmStructObj *bad_aid_so = (AmStructObj *)(void *)(sp[1].base + 128);
    memset(bad_aid_so, 0, 16 + 8 * 8);
    bad_aid_so->hdr.kind_tag = AM_TAG_STRUCT;
    bad_aid_so->hdr.arena_id = 99; /* != sp[1].arena_id (2) */
    bad_aid_so->hdr.payload_len = 8 + 8 * 8;
    bad_aid_so->type_tag = (32000U << 16) | 2U;
    bad_aid_so->field_count = 8U;
    sp[1].used = 128 + 16 + 8 * 8;
    AmVal ev_bad_aid = am_val_make_ptr(bad_aid_so, AM_TAG_STRUCT);
    /* Forged pointer outside all registered spaces. */
    AmStructObj *forged_so = (AmStructObj *)(void *)bad_buf;
    memset(forged_so, 0, 16 + 8 * 8);
    forged_so->hdr.kind_tag = AM_TAG_STRUCT;
    forged_so->hdr.arena_id = 1;
    forged_so->hdr.payload_len = 8 + 8 * 8;
    forged_so->type_tag = (32000U << 16) | 2U;
    forged_so->field_count = 8U;
    AmVal ev_forged = am_val_make_ptr(forged_so, AM_TAG_STRUCT);

    struct { AmVal ev; uint32_t nsp; int exp; } cases[7] = {
      { ev_vals[0], 4, AM_OK },           /* hit spaces[0] */
      { ev_vals[1], 4, AM_OK },           /* hit spaces[1] (new peel!) */
      { ev_vals[2], 4, AM_OK },           /* hit spaces[2] (loop iter 0) */
      { ev_vals[3], 4, AM_OK },           /* hit spaces[3] (loop iter 1) */
      { ev_vals[1], 1, AM_ERR_INVALID },  /* reject spaces[1] when nspaces == 1 */
      { ev_bad_aid, 4, AM_ERR_INVALID },  /* reject mismatched arena_id in spaces[1] */
      { ev_forged,  4, AM_ERR_INVALID }   /* reject forged out-of-space pointer */
    };
    for (int ci = 0; ci < 7; ci++) {
      AmArena fa = { g_mem_a, sizeof(g_mem_a), sp[0].used, 1 };
      AmArena fb = { g_mem_b, sizeof(g_mem_b), sp[0].used, 1 };
      memcpy(g_mem_b, g_mem_a, sp[0].used);
      AmExecCtx ca, cb;
      memset(&ca, 0, sizeof(ca)); memset(&cb, 0, sizeof(cb));
      ca.arena = &fa; ca.spaces[0] = &fa; ca.spaces[1] = &sp[1]; ca.spaces[2] = &sp[2]; ca.spaces[3] = &sp[3]; ca.nspaces = cases[ci].nsp;
      cb.arena = &fb; cb.spaces[0] = &fb; cb.spaces[1] = &sp[1]; cb.spaces[2] = &sp[2]; cb.spaces[3] = &sp[3]; cb.nspaces = cases[ci].nsp;
      ca.fuel = 10000; ca.work = 10000; cb.fuel = 10000; cb.work = 10000;
      AmVal ev_a = cases[ci].ev;
      AmVal ev_b = (ci == 0) ? am_val_make_ptr(g_mem_b, AM_TAG_STRUCT) : cases[ci].ev;
      AmVal oa = 0, ob = 0;
      int r1 = adv_a64_vtable.fn_update(&ca, am_val_from_i59(-777), ev_a, &oa);
      int r2 = adv_c11_vtable.fn_update(&cb, am_val_from_i59(-777), ev_b, &ob);
      if (r1 != r2 || r1 != cases[ci].exp || ca.trap != cb.trap) sys_exit(97 + ci);
      if (r1 == AM_OK) {
        AmPairObj *pa = (AmPairObj *)am_val_obj(&ca, oa, AM_TAG_PAIR);
        AmPairObj *pb = (AmPairObj *)am_val_obj(&cb, ob, AM_TAG_PAIR);
        if (!pa || !pb || pa->car != pb->car) sys_exit(110 + ci);
      } else if (oa != ob) {
        sys_exit(110 + ci);
      }
    }
  }

  put_str("[PASS] test_arm64_struct_vec_parity (qemu-aarch64): STUB-MK-STRUCT1..4 & STUB-MK-VEC1..6 + all shift edge cases (trunc/neg/k=0..58/bad-shift) + live spaces[0..3]/nspaces=1/bad-aid/forged-ptr + work(0..95) + OOM(16..512) + frameless-leaf traps bit-exact vs C11\n");
  sys_exit(0);
}
