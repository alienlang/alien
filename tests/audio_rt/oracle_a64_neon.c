/* tests/audio_rt/oracle_a64_neon.c -- freestanding AArch64 differential oracle harness linked directly
 * against Alien-emitted AArch64 NEON ELF64 `.o` objects (`audio_rt.emit_a64/emit-a64-elf`) and executed
 * live under `qemu-aarch64` (docs/ALIEN-AUDIO-DSP-DESIGN.md sections 5.6, 5.7, 7.4, and 7.5).
 * Verifies:
 *   1. AAPCS64 callee-saved register (`x19..x28`, `d8..d15`) and `sp` sentinel preservation across EVERY
 *      success and error-exit call (`init`, `param_set`, `table_set`, `bank_set`, `prefault`, `position`,
 *      `ring_push_n`, `process`, `process_interleaved`);
 *   2. Section 5.7 hostile FPCR (`FZ | DN | RTZ`) + sticky FPSR (`IOC | IXC`) isolation and exact restore;
 *   3. 0-ULP bit-exact outputs and persistent slab state across 12 Wave 1 + Wave 2 kernels compared by
 *      `tests/audio_rt/a64_oracle_test.aln` against `audio_rt.sched` (`fused`). */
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

static void sys_write(int fd, const void *buf, size_t n) {
  register long x0 __asm__("x0") = fd;
  register long x1 __asm__("x1") = (long)buf;
  register long x2 __asm__("x2") = (long)n;
  register long x8 __asm__("x8") = 64;
  __asm__ volatile("svc #0" : "+r"(x0) : "r"(x1), "r"(x2), "r"(x8) : "memory");
}

static void sys_exit(int code) {
  register long x0 __asm__("x0") = code;
  register long x8 __asm__("x8") = 94;
  __asm__ volatile("svc #0" : : "r"(x0), "r"(x8));
  __builtin_unreachable();
}

static uint8_t *alloc_mmap(size_t bytes) {
  register long x0 __asm__("x0") = 0;
  register long x1 __asm__("x1") = (long)bytes;
  register long x2 __asm__("x2") = 3;
  register long x3 __asm__("x3") = 0x22;
  register long x4 __asm__("x4") = -1;
  register long x5 __asm__("x5") = 0;
  register long x8 __asm__("x8") = 222;
  __asm__ volatile("svc #0" : "+r"(x0) : "r"(x1), "r"(x2), "r"(x3), "r"(x4), "r"(x5), "r"(x8) : "memory");
  if ((unsigned long)x0 > (unsigned long)-4096L) return NULL;
  return (uint8_t *)x0;
}

static void put_str(const char *s) {
  size_t n = 0;
  while (s[n] != '\0') n++;
  sys_write(1, s, n);
}

static void put_hex(uint64_t v, int digits) {
  char buf[16];
  for (int i = digits - 1; i >= 0; i--) {
    unsigned d = (unsigned)(v & 0xFu);
    buf[i] = (char)(d < 10u ? ('0' + d) : ('a' + (d - 10u)));
    v >>= 4;
  }
  sys_write(1, buf, (size_t)digits);
}

static uint32_t f32_bits(float f) { uint32_t u = 0; __builtin_memcpy(&u, &f, 4u); return u; }
static float bits_f32(uint32_t u) { float f = 0.0f; __builtin_memcpy(&f, &u, 4u); return f; }
static uint32_t rd_u32(const uint8_t *p, size_t o) { uint32_t v; __builtin_memcpy(&v, p + o, 4u); return v; }
static int64_t rd_i64(const uint8_t *p, size_t o) { int64_t v; __builtin_memcpy(&v, p + o, 8u); return v; }
static uint64_t rd_u64(const uint8_t *p, size_t o) { uint64_t v; __builtin_memcpy(&v, p + o, 8u); return v; }
static float rd_f32(const uint8_t *p, size_t o) { float v; __builtin_memcpy(&v, p + o, 4u); return v; }
static double rd_f64(const uint8_t *p, size_t o) { double v; __builtin_memcpy(&v, p + o, 8u); return v; }
static uint32_t canon32_bits(float f) { return (f == f) ? f32_bits(f) : 0x7FC00000u; }
static uint64_t canon64_bits(double d) {
  if (d != d) return 0x7FF8000000000000ull;
  uint64_t u = 0; __builtin_memcpy(&u, &d, 8u); return u;
}

#define CHECK(cond, code) do { if (!(cond)) { put_str("A64_NEON_FAIL "); put_hex((uint64_t)(code), 4); put_str("\n"); sys_exit(code); } } while (0)

/* AAPCS64 callee-saved sentinel trampoline:
 * Fills ALL 10 callee-saved GPRs (`x19..x28`) and ALL 8 callee-saved FP regs (`d8..d15`) with unique
 * 64-bit sentinels before invoking `fn(a0, a1, a2, a3)` (with optional `d0 = darg`), then verifies
 * every single sentinel and `sp` survived verbatim! Sets `*ok = 1` iff every bit matched. */
static __attribute__((noinline)) uint64_t a64_call_sentinel(
    const void *fn, uint64_t a0, uint64_t a1, uint64_t a2, uint64_t a3, double darg, uint64_t *ok_out) {
  static const uint64_t SENTS[18] = {
    0xA11E001900001919ull, 0xA11E002000002020ull, 0xA11E002100002121ull, 0xA11E002200002222ull,
    0xA11E002300002323ull, 0xA11E002400002424ull, 0xA11E002500002525ull, 0xA11E002600002626ull,
    0xA11E002700002727ull, 0xA11E002800002828ull,
    0xD008000800080008ull, 0xD009000900090009ull, 0xD00A000A000A000Aull, 0xD00B000B000B000Bull,
    0xD00C000C000C000Cull, 0xD00D000D000D000Dull, 0xD00E000E000E000Eull, 0xD00F000F000F000Full
  };
  uint64_t ret = 0, diff = 0;
  register uint64_t r_fn __asm__("x9") = (uint64_t)fn;
  register uint64_t r_st __asm__("x10") = (uint64_t)SENTS;
  register uint64_t r_a0 __asm__("x0") = a0;
  register uint64_t r_a1 __asm__("x1") = a1;
  register uint64_t r_a2 __asm__("x2") = a2;
  register uint64_t r_a3 __asm__("x3") = a3;
  register double r_d0 __asm__("d0") = darg;
  __asm__ volatile(
    "sub sp, sp, #176\n"
    "stp x19, x20, [sp, #0]\n"
    "stp x21, x22, [sp, #16]\n"
    "stp x23, x24, [sp, #32]\n"
    "stp x25, x26, [sp, #48]\n"
    "stp x27, x28, [sp, #64]\n"
    "stp d8, d9, [sp, #80]\n"
    "stp d10, d11, [sp, #96]\n"
    "stp d12, d13, [sp, #112]\n"
    "stp d14, d15, [sp, #128]\n"
    "str x10, [sp, #144]\n"
    "mov x11, sp\n"
    "str x11, [sp, #152]\n"
    /* Load unique sentinels into x19..x28 and d8..d15 */
    "ldp x19, x20, [x10, #0]\n"
    "ldp x21, x22, [x10, #16]\n"
    "ldp x23, x24, [x10, #32]\n"
    "ldp x25, x26, [x10, #48]\n"
    "ldp x27, x28, [x10, #64]\n"
    "ldp d8, d9, [x10, #80]\n"
    "ldp d10, d11, [x10, #96]\n"
    "ldp d12, d13, [x10, #112]\n"
    "ldp d14, d15, [x10, #128]\n"
    "blr x9\n"
    /* Check sp and all 18 sentinels using caller-saved x9..x15! */
    "mov x11, sp\n"
    "ldr x12, [sp, #152]\n"
    "eor x13, x11, x12\n"
    "ldr x10, [sp, #144]\n"
    "ldp x14, x15, [x10, #0]\n"
    "eor x14, x14, x19\n" "eor x15, x15, x20\n" "orr x13, x13, x14\n" "orr x13, x13, x15\n"
    "ldp x14, x15, [x10, #16]\n"
    "eor x14, x14, x21\n" "eor x15, x15, x22\n" "orr x13, x13, x14\n" "orr x13, x13, x15\n"
    "ldp x14, x15, [x10, #32]\n"
    "eor x14, x14, x23\n" "eor x15, x15, x24\n" "orr x13, x13, x14\n" "orr x13, x13, x15\n"
    "ldp x14, x15, [x10, #48]\n"
    "eor x14, x14, x25\n" "eor x15, x15, x26\n" "orr x13, x13, x14\n" "orr x13, x13, x15\n"
    "ldp x14, x15, [x10, #64]\n"
    "eor x14, x14, x27\n" "eor x15, x15, x28\n" "orr x13, x13, x14\n" "orr x13, x13, x15\n"
    "fmov x14, d8\n"  "ldr x15, [x10, #80]\n"  "eor x14, x14, x15\n" "orr x13, x13, x14\n"
    "fmov x14, d9\n"  "ldr x15, [x10, #88]\n"  "eor x14, x14, x15\n" "orr x13, x13, x14\n"
    "fmov x14, d10\n" "ldr x15, [x10, #96]\n"  "eor x14, x14, x15\n" "orr x13, x13, x14\n"
    "fmov x14, d11\n" "ldr x15, [x10, #104]\n" "eor x14, x14, x15\n" "orr x13, x13, x14\n"
    "fmov x14, d12\n" "ldr x15, [x10, #112]\n" "eor x14, x14, x15\n" "orr x13, x13, x14\n"
    "fmov x14, d13\n" "ldr x15, [x10, #120]\n" "eor x14, x14, x15\n" "orr x13, x13, x14\n"
    "fmov x14, d14\n" "ldr x15, [x10, #128]\n" "eor x14, x14, x15\n" "orr x13, x13, x14\n"
    "fmov x14, d15\n" "ldr x15, [x10, #136]\n" "eor x14, x14, x15\n" "orr x13, x13, x14\n"
    /* Restore host caller's callee-saved registers! */
    "ldp x19, x20, [sp, #0]\n"
    "ldp x21, x22, [sp, #16]\n"
    "ldp x23, x24, [sp, #32]\n"
    "ldp x25, x26, [sp, #48]\n"
    "ldp x27, x28, [sp, #64]\n"
    "ldp d8, d9, [sp, #80]\n"
    "ldp d10, d11, [sp, #96]\n"
    "ldp d12, d13, [sp, #112]\n"
    "ldp d14, d15, [sp, #128]\n"
    "add sp, sp, #176\n"
    "mov %[out_ret], x0\n"
    "mov %[out_diff], x13\n"
    : [out_ret] "=r"(ret), [out_diff] "=r"(diff),
      "+r"(r_a0), "+r"(r_a1), "+r"(r_a2), "+r"(r_a3), "+r"(r_fn), "+r"(r_st), "+w"(r_d0)
    :
    : "x4", "x5", "x6", "x7", "x8", "x11", "x12", "x13", "x14", "x15", "x16", "x17", "x30",
      "v1", "v2", "v3", "v4", "v5", "v6", "v7", "v16", "v17", "v18", "v19", "v20", "v21",
      "v22", "v23", "v24", "v25", "v26", "v27", "v28", "v29", "v30", "v31", "cc", "memory");
  *ok_out = (diff == 0ull) ? 1ull : 0ull;
  return ret;
}

static int32_t call_s(const void *fn, uint64_t a0, uint64_t a1, uint64_t a2, uint64_t a3, double darg, int code) {
  uint64_t ok = 0;
  uint64_t r = a64_call_sentinel(fn, a0, a1, a2, a3, darg, &ok);
  CHECK(ok == 1ull, code);
  return (int32_t)(uint32_t)r;
}

static void emit_f32_line(const char *tag, const float *xs, uint32_t n) {
  put_str(tag);
  for (uint32_t i = 0; i < n; i++) { put_str(" "); put_hex(f32_bits(xs[i]), 8); }
  put_str("\n");
}

static void emit_f32_chunks(const char *tag, const float *xs, uint32_t n) {
  for (uint32_t off = 0u; off < n; off += 32u) {
    uint32_t cnt = (n - off < 32u) ? (n - off) : 32u;
    put_str(tag);
    put_hex((uint64_t)off, 4);
    for (uint32_t i = 0u; i < cnt; i++) { put_str(" "); put_hex(f32_bits(xs[off + i]), 8); }
    put_str("\n");
  }
}

static void fill_clean(float *dst, uint32_t n, uint32_t off) {
  for (uint32_t i = 0; i < n; i++) dst[i] = (float)(((double)(((i + off) * 5u + 1u) % 16u) - 7.5) * 0.1);
}

static struct adsp_event mk_ev(uint16_t k, uint16_t fl, uint32_t tg, uint32_t wh, uint32_t gr, double vl) {
  struct adsp_event e = {k, fl, tg, wh, gr, vl};
  return e;
}

/* Hostile FPCR (FZ | DN | RTZ) + sticky FPSR (IOC only, IXC=0 so leaked inexact flags fail `as == hs`!) */
static int32_t call_hostile_fp(const void *fn, uint64_t a0, uint64_t a1, uint64_t a2, uint64_t a3, double darg, int code) {
  uint64_t oc = adsp_a64_read_fpcr();
  uint64_t os = adsp_a64_read_fpsr();
  uint64_t hc = oc | (1ull << 24) | (1ull << 25) | (3ull << 22);
  uint64_t hs = (1ull << 0); /* IOC set, IXC clear: catches BOTH lost IOC AND leaked IXC from 0.1 rounding! */
  adsp_a64_write_fpcr(hc);
  adsp_a64_write_fpsr(hs);
  int32_t rc = call_s(fn, a0, a1, a2, a3, darg, code);
  uint64_t ac = adsp_a64_read_fpcr();
  uint64_t as = adsp_a64_read_fpsr();
  adsp_a64_write_fpcr(oc);
  adsp_a64_write_fpsr(os);
  CHECK(ac == hc, code + 1000);
  CHECK(as == hs, code + 2000);
  return rc;
}

void _start(void) {
  /* === 1. gain_mix: getters, error exits, hostile FPCR/FPSR, planar + interleaved + split + events === */
  CHECK(adsp_w1_gain_mix_abi_version() == 1u, 10);
  CHECK(adsp_w1_gain_mix_channels_in() == 4u && adsp_w1_gain_mix_channels_out() == 2u, 11);
  uint8_t *s_gm = alloc_mmap(adsp_w1_gain_mix_slab_bytes());
  CHECK(s_gm != NULL, 12);
  /* Error-path sentinel checks: bad align, bad rate, uninit, bad id, bad arg */
  CHECK(call_s((const void *)adsp_w1_gain_mix_init, (uint64_t)(s_gm + 4), 48000u, 0, 0, 0.0, 13) == -1, 14);
  CHECK(call_s((const void *)adsp_w1_gain_mix_init, (uint64_t)s_gm, 12345u, 0, 0, 0.0, 15) == -2, 16);
  CHECK(call_s((const void *)adsp_w1_gain_mix_prefault, (uint64_t)s_gm, 0, 0, 0, 0.0, 17) == -1, 18);
  CHECK(call_s((const void *)adsp_w1_gain_mix_init, (uint64_t)s_gm, 48000u, 0, 0, 0.0, 19) == 0, 20);
  CHECK(call_s((const void *)adsp_w1_gain_mix_prefault, (uint64_t)s_gm, 0, 0, 0, 0.0, 21) == 0, 22);
  /* Dirty upper 32 bits of uint32_t `id` (`0xDEADBEEF00000000`) per AAPCS64 §6.8.2! */
  CHECK(call_hostile_fp((const void *)adsp_w1_gain_mix_param_set, (uint64_t)s_gm,
                        0xDEADBEEF00000000ull | 99ull, 0, 0, 1.0, 23) == -2, 24);
  CHECK(call_hostile_fp((const void *)adsp_w1_gain_mix_param_set, (uint64_t)s_gm,
                        0xDEADBEEF00000000ull | 0ull, 0, 0, 0.75, 25) == 0, 26);
  float in0[64], in1[64], in2[64], in3[64], o0[64], o1[64];
  fill_clean(in0, 64u, 0u); fill_clean(in1, 64u, 5u); fill_clean(in2, 64u, 2u); fill_clean(in3, 64u, 7u);
  const float *ins4[4] = {in0, in1, in2, in3};
  const float *ins2[2] = {in0, in1};
  float *outs2[2] = {o0, o1};
  CHECK(call_hostile_fp((const void *)adsp_w1_gain_mix_process, (uint64_t)s_gm, (uint64_t)ins4, (uint64_t)outs2, 9999u, 0.0, 27) == -2, 28);
  struct adsp_event gmev[3];
  gmev[0] = mk_ev(2u, 1u, 0u, 6u, 3u, 0.0);
  gmev[1] = mk_ev(1u, 2u, 0u, 6u, 0u, 1.5);
  gmev[2] = mk_ev(1u, 2u, 1u, 6u, 0u, 0.25);
  CHECK(call_s((const void *)adsp_w1_gain_mix_ring_push_n, (uint64_t)s_gm, (uint64_t)gmev, 3u, 0, 0.0, 29) == 0, 30);
  /* Malformed event rejected (-4) with sentinel check */
  struct adsp_event bad_ev = mk_ev(2u, 0u, 0u, 0u, 0u, 0.0);
  CHECK(call_s((const void *)adsp_w1_gain_mix_ring_push_n, (uint64_t)s_gm, (uint64_t)&bad_ev, 1u, 0, 0.0, 31) == -4, 32);
  /* Run under hostile FPCR + FPSR! */
  CHECK(call_hostile_fp((const void *)adsp_w1_gain_mix_process, (uint64_t)s_gm, (uint64_t)ins4, (uint64_t)outs2, 16u, 0.0, 33) == 0, 34);
  /* Verify STAT_REJECTED_CALLS == 1 after the oversized frames=9999 rejection! */
  CHECK(rd_i64(s_gm, OFF_GM_STATS + 0u) == 1, 340);
  uint32_t pos = 0;
  CHECK(call_s((const void *)adsp_w1_gain_mix_position, (uint64_t)s_gm, (uint64_t)&pos, 0, 0, 0.0, 35) == 0 && pos == 16u, 36);
  emit_f32_line("GM_L", o0, 16u);
  emit_f32_line("GM_R", o1, 16u);
  /* Interleaved parity check on next 8 frames */
  float iin[32], iout[16];
  for (uint32_t i = 0; i < 8u; i++) {
    iin[4u * i + 0u] = in0[i]; iin[4u * i + 1u] = in1[i];
    iin[4u * i + 2u] = in2[i]; iin[4u * i + 3u] = in3[i];
  }
  CHECK(call_hostile_fp((const void *)adsp_w1_gain_mix_process_interleaved, (uint64_t)s_gm, (uint64_t)iin, (uint64_t)iout, 8u, 0.0, 37) == 0, 38);
  emit_f32_line("GM_INT", iout, 16u);

  /* Split (5 + 3 + 8) vs unsplit (16) invariance + TRUE 32-bit prod/cons/pos wraparound across 2^32 (5 events)! */
  CHECK(call_s((const void *)adsp_w1_gain_mix_init, (uint64_t)s_gm, 48000u, 0, 0, 0.0, 101) == 0, 102);
  CHECK(call_s((const void *)adsp_w1_gain_mix_param_set, (uint64_t)s_gm, 0u, 0, 0, 0.75, 103) == 0, 104);
  uint32_t wseed = 0xFFFFFFFCu;
  __builtin_memcpy(s_gm + 128u, &wseed, 4u);
  __builtin_memcpy(s_gm + 256u, &wseed, 4u);
  __builtin_memcpy(s_gm + 260u, &wseed, 4u);
  /* Push 5 events: 3-event group at when=2 (frame 6) + 2 redundant single updates at when=2 -> prod wraps to 1! */
  struct adsp_event wrev[5] = {
    mk_ev(2u, 1u, 0u, 2u, 3u, 0.0),
    mk_ev(1u, 2u, 0u, 2u, 0u, 1.5),
    mk_ev(1u, 2u, 1u, 2u, 0u, 0.25),
    mk_ev(1u, 0u, 0u, 2u, 0u, 1.5),
    mk_ev(1u, 0u, 1u, 2u, 0u, 0.25)
  };
  CHECK(call_s((const void *)adsp_w1_gain_mix_ring_push_n, (uint64_t)s_gm, (uint64_t)wrev, 5u, 0, 0.0, 105) == 0, 106);
  CHECK(rd_u32(s_gm, 128u) == 1u, 1060); /* prod wrapped 0xFFFFFFFC + 5 == 1! */
  float sl[16], sr[16];
  const float *si0[4] = {in0, in1, in2, in3}; float *so0[2] = {sl, sr};
  const float *si1[4] = {in0 + 5, in1 + 5, in2 + 5, in3 + 5}; float *so1[2] = {sl + 5, sr + 5};
  const float *si2[4] = {in0 + 8, in1 + 8, in2 + 8, in3 + 8}; float *so2[2] = {sl + 8, sr + 8};
  CHECK(call_s((const void *)adsp_w1_gain_mix_process, (uint64_t)s_gm, (uint64_t)si0, (uint64_t)so0, 5u, 0.0, 107) == 0, 108);
  CHECK(call_s((const void *)adsp_w1_gain_mix_process, (uint64_t)s_gm, (uint64_t)si1, (uint64_t)so1, 3u, 0.0, 109) == 0, 110);
  CHECK(call_s((const void *)adsp_w1_gain_mix_process, (uint64_t)s_gm, (uint64_t)si2, (uint64_t)so2, 8u, 0.0, 111) == 0, 112);
  CHECK(call_s((const void *)adsp_w1_gain_mix_position, (uint64_t)s_gm, (uint64_t)&pos, 0, 0, 0.0, 113) == 0 && pos == 12u, 114);
  CHECK(rd_u32(s_gm, 256u) == 1u, 1140); /* cons ALSO wrapped past 2^32 to 1! */
  for (uint32_t i = 0; i < 16u; i++) {
    CHECK(f32_bits(sl[i]) == f32_bits(o0[i]) && f32_bits(sr[i]) == f32_bits(o1[i]), 115);
  }
  /* Ring-full (-3) rejection with AAPCS64 sentinels! */
  CHECK(call_s((const void *)adsp_w1_gain_mix_init, (uint64_t)s_gm, 48000u, 0, 0, 0.0, 116) == 0, 117);
  struct adsp_event fill8[8];
  for (uint32_t i = 0; i < 8u; i++) fill8[i] = mk_ev(1u, 0u, 0u, 100u + i, 0u, 1.0);
  for (uint32_t b = 0; b < 8u; b++) {
    CHECK(call_s((const void *)adsp_w1_gain_mix_ring_push_n, (uint64_t)s_gm, (uint64_t)fill8, 8u, 0, 0.0, 118) == 0, 119);
  }
  CHECK(call_s((const void *)adsp_w1_gain_mix_ring_push_n, (uint64_t)s_gm, (uint64_t)fill8, 1u, 0, 0.0, 120) == -3, 121);

  /* === 2. W1 biquad8: 140-frame crossfade + coalescing + unstable bank_set (-5) + stage untouched + in-stream rejected bank === */
  uint8_t *s_bq = alloc_mmap(adsp_w1_biquad8_slab_bytes());
  CHECK(s_bq != NULL && call_s((const void *)adsp_w1_biquad8_init, (uint64_t)s_bq, 48000u, 0, 0, 0.0, 40) == 0, 41);
  double bad_bk[40];
  for (int i = 0; i < 40; i++) bad_bk[i] = 0.0;
  bad_bk[0] = 0.5; bad_bk[4] = 1.5; /* violates |a2| < 1 - margin */
  CHECK(call_hostile_fp((const void *)adsp_w1_biquad8_bank_set, (uint64_t)s_bq, 0u, (uint64_t)bad_bk, 40u, 0.0, 42) == -5, 43);
  /* Verify bank_set (-5) left slab `stage` completely untouched (all zero)! */
  for (uint32_t i = 0; i < 40u; i++) CHECK(rd_u32(s_bq, OFF_BQ_STAGE + (size_t)i * 4u) == 0u, 430);
  /* Also verify an in-stream unstable EV_BANK bumps STAT_REJECTED_BANKS == 1 without corrupting active! */
  struct adsp_event bqbad[6] = {
    mk_ev(3u, 1u, 0u, 10u, 6u, 0.0),
    mk_ev(4u, 2u, 0u, 10u, 0u, 0.5), mk_ev(4u, 2u, 1u, 10u, 0u, 0.0), mk_ev(4u, 2u, 2u, 10u, 0u, 0.0),
    mk_ev(4u, 2u, 3u, 10u, 0u, 0.0), mk_ev(4u, 2u, 4u, 10u, 0u, 1.5)
  };
  CHECK(call_s((const void *)adsp_w1_biquad8_ring_push_n, (uint64_t)s_bq, (uint64_t)bqbad, 6u, 0, 0.0, 431) == 0, 432);
  /* Push partial bank update at frame 70 (sec 0 -> 0.5x gain) and second update at frame 80 (coalesced pending!) */
  struct adsp_event bqev1[6] = {
    mk_ev(3u, 1u, 0u, 70u, 6u, 0.0),
    mk_ev(4u, 2u, 0u, 70u, 0u, 0.5), mk_ev(4u, 2u, 1u, 70u, 0u, 0.0), mk_ev(4u, 2u, 2u, 70u, 0u, 0.0),
    mk_ev(4u, 2u, 3u, 70u, 0u, 0.0), mk_ev(4u, 2u, 4u, 70u, 0u, 0.0)
  };
  struct adsp_event bqev2[6] = {
    mk_ev(3u, 1u, 0u, 80u, 6u, 0.0),
    mk_ev(4u, 2u, 0u, 80u, 0u, 0.25), mk_ev(4u, 2u, 1u, 80u, 0u, 0.0), mk_ev(4u, 2u, 2u, 80u, 0u, 0.0),
    mk_ev(4u, 2u, 3u, 80u, 0u, 0.0), mk_ev(4u, 2u, 4u, 80u, 0u, 0.0)
  };
  CHECK(call_s((const void *)adsp_w1_biquad8_ring_push_n, (uint64_t)s_bq, (uint64_t)bqev1, 6u, 0, 0.0, 44) == 0, 45);
  CHECK(call_s((const void *)adsp_w1_biquad8_ring_push_n, (uint64_t)s_bq, (uint64_t)bqev2, 6u, 0, 0.0, 46) == 0, 47);
  float bq_l[140], bq_r[140], bq_in0[140], bq_in1[140];
  fill_clean(bq_in0, 140u, 1u); fill_clean(bq_in1, 140u, 9u);
  const float *bqi0[2] = {bq_in0, bq_in1}; float *bqo0[2] = {bq_l, bq_r};
  CHECK(call_s((const void *)adsp_w1_biquad8_process, (uint64_t)s_bq, (uint64_t)bqi0, (uint64_t)bqo0, 70u, 0.0, 48) == 0, 49);
  /* Verify STAT_REJECTED_BANKS == 1 after frame 10 unstable EV_BANK! */
  CHECK(rd_i64(s_bq, OFF_BQ_STATS + 24u) == 1, 490);
  const float *bqi1[2] = {bq_in0 + 70, bq_in1 + 70}; float *bqo1[2] = {bq_l + 70, bq_r + 70};
  CHECK(call_s((const void *)adsp_w1_biquad8_process, (uint64_t)s_bq, (uint64_t)bqi1, (uint64_t)bqo1, 70u, 0.0, 50) == 0, 51);
  emit_f32_line("BQ_L", bq_l + 108, 32u);
  emit_f32_line("BQ_R", bq_r + 108, 32u);

  /* === 3. W2 svf16 (4x f32x4 NEON + LICM + mid-block param change) === */
  uint8_t *s_sv = alloc_mmap(adsp_w2_svf16_slab_bytes());
  CHECK(s_sv != NULL && call_s((const void *)adsp_w2_svf16_init, (uint64_t)s_sv, 48000u, 0, 0, 0.0, 52) == 0, 53);
  struct adsp_event svev = mk_ev(1u, 0u, 0u, 10u, 0u, 0.35);
  CHECK(call_s((const void *)adsp_w2_svf16_ring_push_n, (uint64_t)s_sv, (uint64_t)&svev, 1u, 0, 0.0, 54) == 0, 55);
  const float *ins1[1] = {in0}; float *outs1[1] = {o0};
  CHECK(call_s((const void *)adsp_w2_svf16_process, (uint64_t)s_sv, (uint64_t)ins1, (uint64_t)outs1, 32u, 0.0, 56) == 0, 57);
  emit_f32_line("SV_O", o0, 32u);

  /* === 4. W1 delay (stereo fractional feedback delay, delay = 5.5 samples) === */
  uint8_t *s_dl = alloc_mmap(adsp_w1_delay_slab_bytes());
  CHECK(s_dl != NULL && call_s((const void *)adsp_w1_delay_init, (uint64_t)s_dl, 48000u, 0, 0, 0.0, 58) == 0, 59);
  CHECK(call_s((const void *)adsp_w1_delay_param_set, (uint64_t)s_dl, 0u, 0, 0, 5.5, 59) == 0, 59);
  CHECK(call_s((const void *)adsp_w1_delay_process, (uint64_t)s_dl, (uint64_t)ins2, (uint64_t)outs2, 32u, 0.0, 60) == 0, 61);
  emit_f32_line("DL_L", o0, 32u);
  emit_f32_line("DL_R", o1, 32u);

  /* === 5. ops_f (full IR op torture including FMA midpoint, 2^62+2^38+1 CvtS, i16x8, EI16, SLoopExit, SIf) === */
  uint8_t *s_op = alloc_mmap(adsp_ops_f_slab_bytes());
  CHECK(s_op != NULL && call_s((const void *)adsp_ops_f_init, (uint64_t)s_op, 48000u, 0, 0, 0.0, 62) == 0, 63);
  float opin[16];
  fill_clean(opin, 16u, 2u);
  opin[3] = bits_f32(0x7FC12345u); /* NaN */
  opin[4] = bits_f32(0x7F800000u); /* +Inf */
  opin[5] = bits_f32(0x00000001u); /* subnormal */
  const float *opi[1] = {opin};
  CHECK(call_hostile_fp((const void *)adsp_ops_f_process, (uint64_t)s_op, (uint64_t)opi, (uint64_t)outs1, 16u, 0.0, 64) == 0, 65);
  emit_f32_line("OPS_O", o0, 16u);
  put_str("OPS_ST ");
  put_hex(canon32_bits(rd_f32(s_op, OFF_OPS_ST_F32)), 8); put_str(" ");
  put_hex(canon64_bits(rd_f64(s_op, OFF_OPS_ST_F64)), 16); put_str(" ");
  put_hex(rd_u32(s_op, OFF_OPS_ST_I32), 8); put_str(" ");
  put_hex(rd_u32(s_op, OFF_OPS_ST_I32 + 12u), 8); put_str(" ");
  put_hex(rd_u64(s_op, OFF_OPS_ST_I64), 16); put_str(" ");
  put_hex(rd_u32(s_op, OFF_OPS_ST_I16_S), 8); put_str("\n");

  /* === 6. W3 synth64 (64-voice polyphonic synth in 16x f32x4 NEON) === */
  uint8_t *s_w3 = alloc_mmap(adsp_w3_synth64_slab_bytes());
  CHECK(s_w3 != NULL && call_s((const void *)adsp_w3_synth64_init, (uint64_t)s_w3, 48000u, 0, 0, 0.0, 66) == 0, 67);
  CHECK(call_s((const void *)adsp_w3_synth64_process, (uint64_t)s_w3, 0, (uint64_t)outs2, 32u, 0.0, 68) == 0, 69);
  emit_f32_line("W3_L", o0, 32u);
  emit_f32_line("W3_R", o1, 32u);

  /* === 7. W6 comp_lim (32-frame lookahead comp + limiter + FLT_MAX/+Inf recovery) === */
  uint8_t *s_w6 = alloc_mmap(adsp_w6_comp_lim_slab_bytes());
  CHECK(s_w6 != NULL && call_s((const void *)adsp_w6_comp_lim_init, (uint64_t)s_w6, 48000u, 0, 0, 0.0, 70) == 0, 71);
  float w6i0[64], w6i1[64];
  fill_clean(w6i0, 64u, 0u); fill_clean(w6i1, 64u, 3u);
  w6i0[8] = bits_f32(0x7F7FFFFFu); /* FLT_MAX */
  w6i1[9] = bits_f32(0x7F800000u); /* +Inf */
  const float *w6i[2] = {w6i0, w6i1};
  CHECK(call_s((const void *)adsp_w6_comp_lim_process, (uint64_t)s_w6, (uint64_t)w6i, (uint64_t)outs2, 64u, 0.0, 72) == 0, 73);
  emit_f32_line("W6_L", o0 + 32, 32u);
  emit_f32_line("W6_R", o1 + 32, 32u);

  /* === 8. xf_fb (crossfaded biquad inside delayed feedback cycle) === */
  uint8_t *s_xf = alloc_mmap(adsp_xf_fb_slab_bytes());
  CHECK(s_xf != NULL && call_s((const void *)adsp_xf_fb_init, (uint64_t)s_xf, 48000u, 0, 0, 0.0, 74) == 0, 75);
  struct adsp_event xfev[6] = {
    mk_ev(3u, 1u, 0u, 6u, 6u, 0.0),
    mk_ev(4u, 2u, 0u, 6u, 0u, 0.25), mk_ev(4u, 2u, 1u, 6u, 0u, 0.25), mk_ev(4u, 2u, 2u, 6u, 0u, 0.0),
    mk_ev(4u, 2u, 3u, 6u, 0u, -0.3), mk_ev(4u, 2u, 4u, 6u, 0u, 0.1)
  };
  CHECK(call_s((const void *)adsp_xf_fb_ring_push_n, (uint64_t)s_xf, (uint64_t)xfev, 6u, 0, 0.0, 76) == 0, 77);
  CHECK(call_s((const void *)adsp_xf_fb_process, (uint64_t)s_xf, (uint64_t)ins1, (uint64_t)outs1, 24u, 0.0, 78) == 0, 79);
  emit_f32_line("XF_O", o0, 24u);

  /* === 9. ping_pong (cross-coupled stereo fractional feedback delay) === */
  uint8_t *s_pp = alloc_mmap(adsp_ping_pong_slab_bytes());
  CHECK(s_pp != NULL && call_s((const void *)adsp_ping_pong_init, (uint64_t)s_pp, 48000u, 0, 0, 0.0, 80) == 0, 81);
  CHECK(call_s((const void *)adsp_ping_pong_process, (uint64_t)s_pp, (uint64_t)ins2, (uint64_t)outs2, 24u, 0.0, 82) == 0, 83);
  emit_f32_line("PP_L", o0, 24u);
  emit_f32_line("PP_R", o1, 24u);

  /* === 10. core_chain (SKControl BEFORE SKBlock + table_set mirror + hostile FPCR init on 0.1 default!) === */
  uint8_t *s_cc = alloc_mmap(adsp_core_chain_slab_bytes());
  CHECK(s_cc != NULL && call_hostile_fp((const void *)adsp_core_chain_init, (uint64_t)s_cc, 48000u, 0, 0, 0.0, 84) == 0, 85);
  /* Verify hostile RTZ FPCR did NOT misround default 0.1 (exact RN32 = 0x3dcccccd, RTZ would be 0x3dcccccc)! */
  CHECK(rd_u32(s_cc, OFF_CC_PACC) == 0x3dcccccdU, 850);
  float tbl[8] = {0.25f, 0.5f, 0.75f, 1.0f, 1.25f, 1.5f, 1.75f, 2.0f};
  CHECK(call_s((const void *)adsp_core_chain_table_set, (uint64_t)s_cc, 0u, (uint64_t)tbl, 8u, 0.0, 86) == 0, 87);
  /* Process 21 frames (leaves SKBlock(4) counter == 1 and SKControl(8) counter == 5 -- distinct slot values!) */
  CHECK(call_s((const void *)adsp_core_chain_process, (uint64_t)s_cc, (uint64_t)ins1, (uint64_t)outs1, 21u, 0.0, 88) == 0, 89);
  emit_f32_line("CC_O", o0, 21u);
  put_str("CC_ST ");
  put_hex(canon32_bits(rd_f32(s_cc, OFF_CC_ST_BLK)), 8); put_str(" ");
  put_hex(canon32_bits(rd_f32(s_cc, OFF_CC_ST_CTL)), 8); put_str(" ");
  put_hex(rd_u32(s_cc, OFF_CC_SCHED + 4u), 8); put_str(" ");
  put_hex(rd_u32(s_cc, OFF_CC_SCHED + 8u), 8); put_str("\n");

  /* === 11. licm_hyg (%l_0 fresh-prefix + hoisted mid-block EV-PARAM + both SIf arms + IVar) === */
  uint8_t *s_lh = alloc_mmap(adsp_licm_hyg_slab_bytes());
  CHECK(s_lh != NULL && call_s((const void *)adsp_licm_hyg_init, (uint64_t)s_lh, 48000u, 0, 0, 0.0, 90) == 0, 91);
  struct adsp_event lhev = mk_ev(1u, 0u, 1u, 6u, 0u, 1.25);
  CHECK(call_s((const void *)adsp_licm_hyg_ring_push_n, (uint64_t)s_lh, (uint64_t)&lhev, 1u, 0, 0.0, 92) == 0, 93);
  CHECK(call_s((const void *)adsp_licm_hyg_process, (uint64_t)s_lh, (uint64_t)ins1, (uint64_t)outs1, 16u, 0.0, 94) == 0, 95);
  emit_f32_line("LH_O", o0, 16u);

  /* === 12. edge_f (IMask k=0,2,3 + XDelayRead d=cap/cap+5 before write & d=0/-1 after write +
   *         36-deep right-nested FAdd + odd-count EI16 bank state reset in bank_set!) === */
  uint8_t *s_ed = alloc_mmap(adsp_edge_f_slab_bytes());
  CHECK(s_ed != NULL && call_s((const void *)adsp_edge_f_init, (uint64_t)s_ed, 48000u, 0, 0, 0.0, 130) == 0, 131);
  double ed_bk[2] = {0.75, 0.25};
  CHECK(call_hostile_fp((const void *)adsp_edge_f_bank_set, (uint64_t)s_ed, 0u, (uint64_t)ed_bk, 2u, 0.0, 132) == 0, 133);
  /* Verify bank_set (0) ALSO left slab `stage` untouched (all zero)! */
  CHECK(rd_u32(s_ed, OFF_ED_STAGE) == 0u && rd_u32(s_ed, OFF_ED_STAGE + 4u) == 0u, 134);
  /* Seed an out-of-range hostile delay cursor `0x40000000` (== 0 mod 8) into `_adsp_sched[1]`:
   * SDelayWrite MUST mask with `cap - 1` (7) instead of writing 4 GiB past the delay buffer! */
  uint32_t bad_cur = 0x40000000u;
  __builtin_memcpy(s_ed + OFF_ED_SCHED + 4u, &bad_cur, 4u);
  CHECK(call_s((const void *)adsp_edge_f_process, (uint64_t)s_ed, (uint64_t)ins1, (uint64_t)outs1, 16u, 0.0, 135) == 0, 136);
  CHECK(rd_u32(s_ed, OFF_ED_SCHED + 4u) == 0u, 137); /* cursor masked and advanced cleanly to (0 + 16) & 7 == 0 */
  emit_f32_line("ED_O", o0, 16u);

  /* === 13. opus_celt_imdct_960 (2 periods; period 2 split 7 + 953 to test NEON + scalar tail + cursor!) === */
  uint8_t *s_oi = alloc_mmap(adsp_opus_celt_imdct_960_slab_bytes());
  CHECK(s_oi != NULL && call_s((const void *)adsp_opus_celt_imdct_960_init, (uint64_t)s_oi, 48000u, 0, 0, 0.0, 140) == 0, 141);
  float oin960[960], oout960[960];
  fill_clean(oin960, 960u, 5u);
  const float *oii[1] = {oin960}; float *oio[1] = {oout960};
  const float *oii7[1] = {oin960 + 7}; float *oio7[1] = {oout960 + 7};
  CHECK(call_s((const void *)adsp_opus_celt_imdct_960_process, (uint64_t)s_oi, (uint64_t)oii, (uint64_t)oio, 960u, 0.0, 142) == 0, 143);
  for (uint32_t k = 0u; k < 960u; k++) oout960[k] = -999.0f;
  CHECK(call_s((const void *)adsp_opus_celt_imdct_960_process, (uint64_t)s_oi, (uint64_t)oii, (uint64_t)oio, 7u, 0.0, 160) == 0, 161);
  CHECK(call_s((const void *)adsp_opus_celt_imdct_960_process, (uint64_t)s_oi, (uint64_t)oii7, (uint64_t)oio7, 953u, 0.0, 162) == 0, 163);
  {
    uint32_t nz = 0u;
    for (uint32_t k = 0u; k < 960u; k++) { uint32_t b = 0u; __builtin_memcpy(&b, &oout960[k], 4u); if ((b & 0x7FFFFFFFu) != 0u) nz++; }
    CHECK(nz > 0u, 156);
  }
  emit_f32_chunks("OP_I960_", oout960, 960u);

  /* === 14. opus_celt_mdct_960 (2 periods; period 2 split 7 + 953) === */
  uint8_t *s_om = alloc_mmap(adsp_opus_celt_mdct_960_slab_bytes());
  CHECK(s_om != NULL && call_s((const void *)adsp_opus_celt_mdct_960_init, (uint64_t)s_om, 48000u, 0, 0, 0.0, 144) == 0, 145);
  fill_clean(oin960, 960u, 7u);
  CHECK(call_s((const void *)adsp_opus_celt_mdct_960_process, (uint64_t)s_om, (uint64_t)oii, (uint64_t)oio, 960u, 0.0, 146) == 0, 147);
  for (uint32_t k = 0u; k < 960u; k++) oout960[k] = -999.0f;
  CHECK(call_s((const void *)adsp_opus_celt_mdct_960_process, (uint64_t)s_om, (uint64_t)oii, (uint64_t)oio, 7u, 0.0, 164) == 0, 165);
  CHECK(call_s((const void *)adsp_opus_celt_mdct_960_process, (uint64_t)s_om, (uint64_t)oii7, (uint64_t)oio7, 953u, 0.0, 166) == 0, 167);
  {
    uint32_t nz = 0u;
    for (uint32_t k = 0u; k < 960u; k++) { uint32_t b = 0u; __builtin_memcpy(&b, &oout960[k], 4u); if ((b & 0x7FFFFFFFu) != 0u) nz++; }
    CHECK(nz > 0u, 157);
  }
  emit_f32_chunks("OP_M960_", oout960, 960u);

  /* === 15. opus_silk_resamp_16_to_48k (2 periods; period 2 split 7 + 473) === */
  uint8_t *s_or = alloc_mmap(adsp_opus_silk_resamp_16_to_48k_slab_bytes());
  CHECK(s_or != NULL && call_s((const void *)adsp_opus_silk_resamp_16_to_48k_init, (uint64_t)s_or, 48000u, 0, 0, 0.0, 148) == 0, 149);
  fill_clean(oin960, 480u, 11u);
  CHECK(call_s((const void *)adsp_opus_silk_resamp_16_to_48k_process, (uint64_t)s_or, (uint64_t)oii, (uint64_t)oio, 480u, 0.0, 150) == 0, 151);
  for (uint32_t k = 0u; k < 480u; k++) oout960[k] = -999.0f;
  CHECK(call_s((const void *)adsp_opus_silk_resamp_16_to_48k_process, (uint64_t)s_or, (uint64_t)oii, (uint64_t)oio, 7u, 0.0, 168) == 0, 169);
  CHECK(call_s((const void *)adsp_opus_silk_resamp_16_to_48k_process, (uint64_t)s_or, (uint64_t)oii7, (uint64_t)oio7, 473u, 0.0, 170) == 0, 171);
  {
    uint32_t nz = 0u;
    for (uint32_t k = 0u; k < 480u; k++) { uint32_t b = 0u; __builtin_memcpy(&b, &oout960[k], 4u); if ((b & 0x7FFFFFFFu) != 0u) nz++; }
    CHECK(nz > 0u, 158);
  }
  emit_f32_chunks("OP_R16_", oout960, 480u);

  /* === 16. opus_pitch_xcorr (2 periods; period 2 split 7 + 249) === */
  uint8_t *s_opx = alloc_mmap(adsp_opus_pitch_xcorr_slab_bytes());
  CHECK(s_opx != NULL && call_s((const void *)adsp_opus_pitch_xcorr_init, (uint64_t)s_opx, 48000u, 0, 0, 0.0, 152) == 0, 153);
  float px1[256];
  fill_clean(oin960, 256u, 3u);
  fill_clean(px1, 256u, 13u);
  const float *pxi[2] = {oin960, px1};
  const float *pxi7[2] = {oin960 + 7, px1 + 7};
  CHECK(call_s((const void *)adsp_opus_pitch_xcorr_process, (uint64_t)s_opx, (uint64_t)pxi, (uint64_t)oio, 256u, 0.0, 154) == 0, 155);
  for (uint32_t k = 0u; k < 256u; k++) oout960[k] = -999.0f;
  CHECK(call_s((const void *)adsp_opus_pitch_xcorr_process, (uint64_t)s_opx, (uint64_t)pxi, (uint64_t)oio, 7u, 0.0, 172) == 0, 173);
  CHECK(call_s((const void *)adsp_opus_pitch_xcorr_process, (uint64_t)s_opx, (uint64_t)pxi7, (uint64_t)oio7, 249u, 0.0, 174) == 0, 175);
  {
    uint32_t nz = 0u;
    for (uint32_t k = 0u; k < 256u; k++) { uint32_t b = 0u; __builtin_memcpy(&b, &oout960[k], 4u); if ((b & 0x7FFFFFFFu) != 0u) nz++; }
    CHECK(nz > 0u, 159);
  }
  emit_f32_chunks("OP_PX_", oout960, 256u);

  /* === 17. r1_sound (2x6 hostile frames = 12 frames wrapping cap=8 delays across segment boundary) === */
  uint8_t *s_r1 = alloc_mmap(adsp_r1_sound_slab_bytes());
  CHECK(s_r1 != NULL && call_s((const void *)adsp_r1_sound_init, (uint64_t)s_r1, 48000u, 0, 0, 0.0, 176) == 0, 177);
  uint32_t r1_ib1[6] = {0x7FC00000u, 0x80000000u, 0x00000000u, 0xFF800000u, 0x7F800000u, 0x3F000000u};
  uint32_t r1_ib2[6] = {0xBF000000u, 0x00000001u, 0x3F800000u, 0xBF800000u, 0x3E800000u, 0xBE800000u};
  float r1_in1[6], r1_in2[6];
  __builtin_memcpy(r1_in1, r1_ib1, 24u);
  __builtin_memcpy(r1_in2, r1_ib2, 24u);
  float r1_o[16][6];
  const float *r1_ins1[1] = {r1_in1};
  const float *r1_ins2[1] = {r1_in2};
  float *r1_outs[16] = {r1_o[0], r1_o[1], r1_o[2], r1_o[3], r1_o[4], r1_o[5], r1_o[6], r1_o[7],
                        r1_o[8], r1_o[9], r1_o[10], r1_o[11], r1_o[12], r1_o[13], r1_o[14], r1_o[15]};
  const char *r1_ta[16] = {"R1A_0","R1A_1","R1A_2","R1A_3","R1A_4","R1A_5","R1A_6","R1A_7",
                           "R1A_8","R1A_9","R1A_10","R1A_11","R1A_12","R1A_13","R1A_14","R1A_15"};
  const char *r1_tb[16] = {"R1B_0","R1B_1","R1B_2","R1B_3","R1B_4","R1B_5","R1B_6","R1B_7",
                           "R1B_8","R1B_9","R1B_10","R1B_11","R1B_12","R1B_13","R1B_14","R1B_15"};
  CHECK(call_s((const void *)adsp_r1_sound_process, (uint64_t)s_r1, (uint64_t)r1_ins1, (uint64_t)r1_outs, 6u, 0.0, 178) == 0, 179);
  for (uint32_t c = 0u; c < 16u; c++) emit_f32_line(r1_ta[c], r1_o[c], 6u);
  CHECK(call_s((const void *)adsp_r1_sound_process, (uint64_t)s_r1, (uint64_t)r1_ins2, (uint64_t)r1_outs, 6u, 0.0, 180) == 0, 181);
  for (uint32_t c = 0u; c < 16u; c++) emit_f32_line(r1_tb[c], r1_o[c], 6u);

  /* === 18. xf_safe (crossfade 0.5 * 2^-100 = 2^-101 -> downstream safe32 MUST flush to +0.0 at frame 2) === */
  uint8_t *s_xfs = alloc_mmap(adsp_xf_safe_slab_bytes());
  CHECK(s_xfs != NULL && call_s((const void *)adsp_xf_safe_init, (uint64_t)s_xfs, 48000u, 0, 0, 0.0, 182) == 0, 183);
  struct adsp_event xfs_ev[2];
  xfs_ev[0] = mk_ev(3u, 1u, 0u, 2u, 2u, 0.0);
  xfs_ev[1] = mk_ev(4u, 2u, 0u, 2u, 0u, 0.0);
  CHECK(call_s((const void *)adsp_xf_safe_ring_push_n, (uint64_t)s_xfs, (uint64_t)xfs_ev, 2u, 0, 0.0, 184) == 0, 185);
  float xfs_in[6] = {0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f};
  float xfs_out[6] = {0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f};
  const float *xfs_ins[1] = {xfs_in};
  float *xfs_outs[1] = {xfs_out};
  CHECK(call_s((const void *)adsp_xf_safe_process, (uint64_t)s_xfs, (uint64_t)xfs_ins, (uint64_t)xfs_outs, 6u, 0.0, 186) == 0, 187);
  emit_f32_line("XF_SAFE", xfs_out, 6u);

  (void)rd_i64;
  put_str("A64_NEON_DONE\n");
  sys_exit(0);
}
