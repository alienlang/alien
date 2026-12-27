/* tests/audio_rt/oracle_a64_start.c -- Freestanding AArch64 trampoline for the Typed Alien-S oracle
 * in tests/audio_rt/oracle_a64_start_s.aln, linked with audited C11 kernel objects. C keeps only
 * the bare _start, a six-argument mmap, indirect calls, and the C floating-point wrapper from
 * adsp_fp_a64.h, because that wrapper is part of what's under test. The Alien module owns the
 * layout offsets, every decision about the raw observations below, output, and exit. */
#include <stddef.h>
#include <stdint.h>
#include "adsp_abi.h"
#include "adsp_fp_a64.h"
#include "adsp_gm_f.h"
#include "adsp_gm_u.h"
#include "adsp_ops.h"
#include "adsp_w1_gain_mix.h"
#include "adsp_w1_biquad8.h"
#include "adsp_w2_svf16.h"
#include "adsp_w1_delay.h"
#include "adsp_core_chain.h"
#include "adsp_xf_fb.h"

extern int64_t a64_start_step(uint8_t *ws, int64_t ws_len, uint8_t *slab, int64_t slab_len, uint64_t *cmd);

static void sys_exit(int code) {
  register long x0 __asm__("x0") = code, x8 __asm__("x8") = 94;
  __asm__ volatile("svc #0" : : "r"(x0), "r"(x8));
  __builtin_unreachable();
}
static uint8_t *alloc_mmap(size_t bytes) {
  register long x0 __asm__("x0") = 0, x1 __asm__("x1") = (long)bytes, x2 __asm__("x2") = 3,
                x3 __asm__("x3") = 0x22, x4 __asm__("x4") = -1, x5 __asm__("x5") = 0, x8 __asm__("x8") = 222;
  __asm__ volatile("svc #0" : "+r"(x0) : "r"(x1), "r"(x2), "r"(x3), "r"(x4), "r"(x5), "r"(x8) : "memory");
  return ((unsigned long)x0 > (unsigned long)-4096L) ? NULL : (uint8_t *)x0;
}
static uint64_t a64_call_raw(const void *fn, uint64_t a0, uint64_t a1, uint64_t a2, uint64_t a3, uint64_t d0u) {
  double d0 = 0.0; __builtin_memcpy(&d0, &d0u, 8u);
  register uint64_t r0 __asm__("x0") = a0, r1 __asm__("x1") = a1, r2 __asm__("x2") = a2, r3 __asm__("x3") = a3,
                    rf __asm__("x9") = (uint64_t)fn;
  register double rd __asm__("d0") = d0;
  __asm__ volatile("blr x9" : "+r"(r0), "+r"(r1), "+r"(r2), "+r"(r3), "+r"(rf), "+w"(rd)
                   : : "x4","x5","x6","x7","x8","x10","x11","x12","x13","x14","x15","x16","x17","x30",
                       "v1","v2","v3","v4","v5","v6","v7","v16","v17","v18","v19","v20","v21","v22","v23",
                       "v24","v25","v26","v27","v28","v29","v30","v31","cc","memory");
  return r0;
}
/* cmd[8..11] take the actual and expected FPCR, then the actual and expected FPSR. */
static int32_t a64_call_hostile(const void *fn, uint64_t a0, uint64_t a1, uint64_t a2, uint64_t a3, uint64_t d0u, uint64_t *cmd) {
  uint64_t oc = adsp_a64_read_fpcr(), os = adsp_a64_read_fpsr();
  adsp_a64_write_fpcr(oc | (1ull << 24) | (1ull << 25) | (3ull << 22));
  adsp_a64_write_fpsr((1ull << 0) | (1ull << 4));
  cmd[9] = adsp_a64_read_fpcr(); cmd[11] = adsp_a64_read_fpsr();
  struct adsp_a64_fp_state st = adsp_a64_fp_enter();
  int32_t rc = (int32_t)(uint32_t)a64_call_raw(fn, a0, a1, a2, a3, d0u);
  adsp_a64_fp_leave(st);
  cmd[8] = adsp_a64_read_fpcr(); cmd[10] = adsp_a64_read_fpsr();
  adsp_a64_write_fpcr(oc); adsp_a64_write_fpsr(os);
  return rc;
}

#define KF(p) (const void *)p##_slab_bytes, (const void *)p##_init, (const void *)p##_prefault, \
  (const void *)p##_param_set, (const void *)p##_table_set, (const void *)p##_bank_set, \
  (const void *)p##_ring_push_n, (const void *)p##_process

static const void *const g_fns[72] = {
  KF(adsp_gm_f), KF(adsp_gm_u), KF(adsp_ops), KF(adsp_w1_gain_mix), KF(adsp_w1_biquad8),
  KF(adsp_w2_svf16), KF(adsp_w1_delay), KF(adsp_core_chain), KF(adsp_xf_fb)
};

void _start(void) {
  uint8_t *ws = alloc_mmap(262144u), *slab = ws;
  int64_t slab_len = 262144, last = 0;
  uint64_t cmd[12] = {0};
  if (!ws) sys_exit(1);
  for (;;) {
    cmd[0] = (uint64_t)(uintptr_t)ws; cmd[7] = (uint64_t)last;
    int64_t op = a64_start_step(ws, 262144, slab, slab_len, cmd);
    if (op == 2) { size_t sz = (size_t)(uint32_t)cmd[1]; slab = alloc_mmap(sz); slab_len = slab ? (int64_t)sz : 0; last = (int64_t)(uintptr_t)slab; }
    else if (op == 3) { last = (int64_t)(uint32_t)a64_call_raw(g_fns[cmd[1]], cmd[2], cmd[3], cmd[4], cmd[5], cmd[6]); }
    else if (op == 4) { last = (int64_t)(uint32_t)a64_call_hostile(g_fns[cmd[1]], cmd[2], cmd[3], cmd[4], cmd[5], cmd[6], cmd); }
    else if (op == 5) { struct adsp_a64_fp_state fp = adsp_a64_fp_enter(); last = (int64_t)(uint32_t)a64_call_raw(g_fns[cmd[1]], cmd[2], cmd[3], cmd[4], cmd[5], cmd[6]); adsp_a64_fp_leave(fp); }
    else sys_exit(1);
  }
}
