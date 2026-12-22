/* tests/audio_rt/oracle_a64_neon.c -- Minimal freestanding AArch64 syscall, AAPCS64 callee-save
 * sentinel, and hostile FPCR/FPSR trampoline for tests/audio_rt/oracle_a64_neon_s.aln (Typed Alien-S). */
#include <stddef.h>
#include <stdint.h>
#include "adsp_abi.h"
#include "adsp_fp_a64.h"
#include "adsp_w1_gain_mix.h"
#include "adsp_w1_biquad8.h"
#include "adsp_w2_svf16.h"
#include "adsp_w1_delay.h"
#include "adsp_ops_f.h"
#include "adsp_w3_synth64.h"
#include "adsp_w6_comp_lim.h"
#include "adsp_xf_fb.h"
#include "adsp_ping_pong.h"
#include "adsp_core_chain.h"
#include "adsp_licm_hyg.h"
#include "adsp_edge_f.h"
#include "adsp_opus_celt_imdct_960.h"
#include "adsp_opus_celt_mdct_960.h"
#include "adsp_opus_silk_resamp_16_to_48k.h"
#include "adsp_opus_pitch_xcorr.h"
#include "adsp_r1_sound.h"
#include "adsp_xf_safe.h"
#include "a64_oracle_offs.h"

extern int64_t a64_neon_step(uint8_t *ws, int64_t ws_len, uint8_t *slab, int64_t slab_len, uint64_t *cmd);

static void sys_write(int fd, const void *buf, size_t n) {
  register long x0 __asm__("x0") = fd, x1 __asm__("x1") = (long)buf, x2 __asm__("x2") = (long)n, x8 __asm__("x8") = 64;
  __asm__ volatile("svc #0" : "+r"(x0) : "r"(x1), "r"(x2), "r"(x8) : "memory");
}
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
static void fail_code(int code) {
  char b[32] = "A64_NEON_FAIL 0000\n"; unsigned u = (unsigned)code;
  for (int i = 17; i >= 14; i--) { b[i] = (char)('0' + (u % 10u)); u /= 10u; }
  sys_write(1, b, 19u); sys_exit(code);
}

/* AAPCS64 callee-saved sentinel trampoline (verifies x19..x28, d8..d15, and sp survive verbatim). */
static __attribute__((noinline)) uint64_t a64_call_sentinel(
    const void *fn, uint64_t a0, uint64_t a1, uint64_t a2, uint64_t a3, uint64_t d0u, uint64_t *ok_out) {
  static const uint64_t SENTS[18] = {
    0xA11E001900001919ull, 0xA11E002000002020ull, 0xA11E002100002121ull, 0xA11E002200002222ull,
    0xA11E002300002323ull, 0xA11E002400002424ull, 0xA11E002500002525ull, 0xA11E002600002626ull,
    0xA11E002700002727ull, 0xA11E002800002828ull, 0xD008000800080008ull, 0xD009000900090009ull,
    0xD00A000A000A000Aull, 0xD00B000B000B000Bull, 0xD00C000C000C000Cull, 0xD00D000D000D000Dull,
    0xD00E000E000E000Eull, 0xD00F000F000F000Full
  };
  double darg = 0.0; __builtin_memcpy(&darg, &d0u, 8u);
  uint64_t ret = 0, diff = 0;
  register uint64_t r_fn __asm__("x9") = (uint64_t)fn, r_st __asm__("x10") = (uint64_t)SENTS;
  register uint64_t r_a0 __asm__("x0") = a0, r_a1 __asm__("x1") = a1, r_a2 __asm__("x2") = a2, r_a3 __asm__("x3") = a3;
  register double r_d0 __asm__("d0") = darg;
  __asm__ volatile(
    "sub sp, sp, #176\n"
    "stp x19, x20, [sp, #0]\n" "stp x21, x22, [sp, #16]\n" "stp x23, x24, [sp, #32]\n"
    "stp x25, x26, [sp, #48]\n" "stp x27, x28, [sp, #64]\n" "stp d8, d9, [sp, #80]\n"
    "stp d10, d11, [sp, #96]\n" "stp d12, d13, [sp, #112]\n" "stp d14, d15, [sp, #128]\n"
    "str x10, [sp, #144]\n" "mov x11, sp\n" "str x11, [sp, #152]\n"
    "ldp x19, x20, [x10, #0]\n" "ldp x21, x22, [x10, #16]\n" "ldp x23, x24, [x10, #32]\n"
    "ldp x25, x26, [x10, #48]\n" "ldp x27, x28, [x10, #64]\n" "ldp d8, d9, [x10, #80]\n"
    "ldp d10, d11, [x10, #96]\n" "ldp d12, d13, [x10, #112]\n" "ldp d14, d15, [x10, #128]\n"
    "blr x9\n"
    "mov x11, sp\n" "ldr x12, [sp, #152]\n" "eor x13, x11, x12\n" "ldr x10, [sp, #144]\n"
    "ldp x14, x15, [x10, #0]\n"   "eor x14, x14, x19\n" "eor x15, x15, x20\n" "orr x13, x13, x14\n" "orr x13, x13, x15\n"
    "ldp x14, x15, [x10, #16]\n"  "eor x14, x14, x21\n" "eor x15, x15, x22\n" "orr x13, x13, x14\n" "orr x13, x13, x15\n"
    "ldp x14, x15, [x10, #32]\n"  "eor x14, x14, x23\n" "eor x15, x15, x24\n" "orr x13, x13, x14\n" "orr x13, x13, x15\n"
    "ldp x14, x15, [x10, #48]\n"  "eor x14, x14, x25\n" "eor x15, x15, x26\n" "orr x13, x13, x14\n" "orr x13, x13, x15\n"
    "ldp x14, x15, [x10, #64]\n"  "eor x14, x14, x27\n" "eor x15, x15, x28\n" "orr x13, x13, x14\n" "orr x13, x13, x15\n"
    "fmov x14, d8\n"  "ldr x15, [x10, #80]\n"  "eor x14, x14, x15\n" "orr x13, x13, x14\n"
    "fmov x14, d9\n"  "ldr x15, [x10, #88]\n"  "eor x14, x14, x15\n" "orr x13, x13, x14\n"
    "fmov x14, d10\n" "ldr x15, [x10, #96]\n"  "eor x14, x14, x15\n" "orr x13, x13, x14\n"
    "fmov x14, d11\n" "ldr x15, [x10, #104]\n" "eor x14, x14, x15\n" "orr x13, x13, x14\n"
    "fmov x14, d12\n" "ldr x15, [x10, #112]\n" "eor x14, x14, x15\n" "orr x13, x13, x14\n"
    "fmov x14, d13\n" "ldr x15, [x10, #120]\n" "eor x14, x14, x15\n" "orr x13, x13, x14\n"
    "fmov x14, d14\n" "ldr x15, [x10, #128]\n" "eor x14, x14, x15\n" "orr x13, x13, x14\n"
    "fmov x14, d15\n" "ldr x15, [x10, #136]\n" "eor x14, x14, x15\n" "orr x13, x13, x14\n"
    "ldp x19, x20, [sp, #0]\n" "ldp x21, x22, [sp, #16]\n" "ldp x23, x24, [sp, #32]\n"
    "ldp x25, x26, [sp, #48]\n" "ldp x27, x28, [sp, #64]\n" "ldp d8, d9, [sp, #80]\n"
    "ldp d10, d11, [sp, #96]\n" "ldp d12, d13, [sp, #112]\n" "ldp d14, d15, [sp, #128]\n"
    "add sp, sp, #176\n" "mov %[out_ret], x0\n" "mov %[out_diff], x13\n"
    : [out_ret] "=r"(ret), [out_diff] "=r"(diff), "+r"(r_a0), "+r"(r_a1), "+r"(r_a2), "+r"(r_a3),
      "+r"(r_fn), "+r"(r_st), "+w"(r_d0)
    : : "x4","x5","x6","x7","x8","x11","x12","x13","x14","x15","x16","x17","x30",
        "v1","v2","v3","v4","v5","v6","v7","v16","v17","v18","v19","v20","v21","v22","v23",
        "v24","v25","v26","v27","v28","v29","v30","v31","cc","memory");
  *ok_out = (diff == 0ull) ? 1ull : 0ull;
  return ret;
}

static int32_t call_s(const void *fn, uint64_t a0, uint64_t a1, uint64_t a2, uint64_t a3, uint64_t d0u, int code) {
  uint64_t ok = 0, r = a64_call_sentinel(fn, a0, a1, a2, a3, d0u, &ok);
  if (ok != 1ull) fail_code(code);
  return (int32_t)(uint32_t)r;
}
static int32_t call_hostile_fp(const void *fn, uint64_t a0, uint64_t a1, uint64_t a2, uint64_t a3, uint64_t d0u, int code) {
  uint64_t oc = adsp_a64_read_fpcr(), os = adsp_a64_read_fpsr();
  uint64_t hc = oc | (1ull << 24) | (1ull << 25) | (3ull << 22), hs = (1ull << 0);
  adsp_a64_write_fpcr(hc); adsp_a64_write_fpsr(hs);
  int32_t rc = call_s(fn, a0, a1, a2, a3, d0u, code);
  uint64_t ac = adsp_a64_read_fpcr(), as = adsp_a64_read_fpsr();
  adsp_a64_write_fpcr(oc); adsp_a64_write_fpsr(os);
  if (ac != hc) fail_code(code + 1000);
  if (as != hs) fail_code(code + 2000);
  return rc;
}

#define KF(p) (const void *)p##_abi_version, (const void *)p##_channels_in, (const void *)p##_channels_out, \
  (const void *)p##_slab_bytes, (const void *)p##_init, (const void *)p##_prefault, \
  (const void *)p##_param_set, (const void *)p##_table_set, (const void *)p##_bank_set, \
  (const void *)p##_ring_push_n, (const void *)p##_process, (const void *)p##_process_interleaved, \
  (const void *)p##_position

static const void *const g_fns[234] = {
  KF(adsp_w1_gain_mix), KF(adsp_w1_biquad8), KF(adsp_w2_svf16), KF(adsp_w1_delay), KF(adsp_ops_f),
  KF(adsp_w3_synth64), KF(adsp_w6_comp_lim), KF(adsp_xf_fb), KF(adsp_ping_pong), KF(adsp_core_chain),
  KF(adsp_licm_hyg), KF(adsp_edge_f), KF(adsp_opus_celt_imdct_960), KF(adsp_opus_celt_mdct_960),
  KF(adsp_opus_silk_resamp_16_to_48k), KF(adsp_opus_pitch_xcorr), KF(adsp_r1_sound), KF(adsp_xf_safe)
};
static const uint64_t g_offs[14] = {
  OFF_OPS_ST_F32, OFF_OPS_ST_F64, OFF_OPS_ST_I32, OFF_OPS_ST_I64, OFF_OPS_ST_I16_S, OFF_GM_STATS,
  OFF_BQ_STATS, OFF_BQ_STAGE, OFF_CC_PACC, OFF_CC_ST_BLK, OFF_CC_ST_CTL, OFF_CC_SCHED, OFF_ED_STAGE, OFF_ED_SCHED
};

void _start(void) {
  uint8_t *ws = alloc_mmap(262144u), *slab = ws;
  int64_t slab_len = 262144, last = 0;
  uint64_t cmd[9] = {0};
  if (!ws) sys_exit(1);
  __builtin_memcpy(ws, g_offs, sizeof(g_offs));
  for (;;) {
    cmd[0] = (uint64_t)(uintptr_t)ws; cmd[4] = 0; cmd[8] = (uint64_t)last;
    int64_t op = a64_neon_step(ws, 262144, slab, slab_len, cmd);
    if (op == 0) sys_exit(0);
    if (op == 1) { sys_write(1, (const void *)cmd[1], (size_t)cmd[2]); last = 0; }
    else if (op == 2) { slab = alloc_mmap((size_t)cmd[1]); slab_len = slab ? (int64_t)cmd[1] : 0; last = (int64_t)(uintptr_t)slab; }
    else if (op == 3) { last = (int64_t)(uint32_t)call_s(g_fns[cmd[1]], cmd[2], cmd[3], cmd[4], cmd[5], cmd[6], (int)cmd[7]); }
    else if (op == 4) { last = (int64_t)(uint32_t)call_hostile_fp(g_fns[cmd[1]], cmd[2], cmd[3], cmd[4], cmd[5], cmd[6], (int)cmd[7]); }
    else { sys_write(1, (const void *)cmd[1], (size_t)cmd[2]); sys_exit((int)cmd[3]); }
  }
}
