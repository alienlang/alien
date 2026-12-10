/* tests/audio_rt/oracle_a64_start.c -- freestanding AArch64 differential oracle harness linked
 * against audited freestanding C11 kernel objects and executed under qemu-aarch64
 * (docs/ALIEN-AUDIO-DSP-DESIGN.md sections 5.6, 5.7, 7.2, and 7.5). */
#include <float.h>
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
#include "ops_offsets.h"

static void sys_write(int fd, const void *buf, size_t n) {
  register long x0 __asm__("x0") = fd;
  register long x1 __asm__("x1") = (long)buf;
  register long x2 __asm__("x2") = (long)n;
  register long x8 __asm__("x8") = 64; /* __NR_write */
  __asm__ volatile("svc #0" : "+r"(x0) : "r"(x1), "r"(x2), "r"(x8) : "memory");
}

static void sys_exit(int code) {
  register long x0 __asm__("x0") = code;
  register long x8 __asm__("x8") = 94; /* __NR_exit_group */
  __asm__ volatile("svc #0" : : "r"(x0), "r"(x8));
  __builtin_unreachable();
}

/* Allocate page-aligned anonymous memory via Linux AArch64 mmap (honoring §5.6 allocated-storage rule). */
static uint8_t *alloc_mmap(size_t bytes) {
  register long x0 __asm__("x0") = 0;
  register long x1 __asm__("x1") = (long)bytes;
  register long x2 __asm__("x2") = 3;    /* PROT_READ | PROT_WRITE */
  register long x3 __asm__("x3") = 0x22; /* MAP_PRIVATE | MAP_ANONYMOUS */
  register long x4 __asm__("x4") = -1;
  register long x5 __asm__("x5") = 0;
  register long x8 __asm__("x8") = 222; /* __NR_mmap */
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

static uint32_t f32_bits(float f) { union { float f; uint32_t u; } u; u.f = f; return u.u; }
static float bits_f32(uint32_t x) { union { float f; uint32_t u; } u; u.u = x; return u.f; }
static uint32_t canon32_bits(float f) { return (f == f) ? f32_bits(f) : 0x7FC00000u; }
static uint64_t canon64_bits(double d) {
  if (d != d) return 0x7FF8000000000000ull;
  union { double d; uint64_t u; } u; u.d = d; return u.u;
}
static uint32_t rd_u32(const uint8_t *p, size_t o) { uint32_t v; __builtin_memcpy(&v, p + o, 4u); return v; }
static int32_t rd_i32(const uint8_t *p, size_t o) { int32_t v; __builtin_memcpy(&v, p + o, 4u); return v; }
static int16_t rd_i16(const uint8_t *p, size_t o) { int16_t v; __builtin_memcpy(&v, p + o, 2u); return v; }
static int64_t rd_i64(const uint8_t *p, size_t o) { int64_t v; __builtin_memcpy(&v, p + o, 8u); return v; }
static float rd_f32(const uint8_t *p, size_t o) { float v; __builtin_memcpy(&v, p + o, 4u); return v; }
static double rd_f64(const uint8_t *p, size_t o) { double v; __builtin_memcpy(&v, p + o, 8u); return v; }
static void wr_u16(uint8_t *p, size_t o, uint16_t v) { __builtin_memcpy(p + o, &v, 2u); }
static void wr_u32(uint8_t *p, size_t o, uint32_t v) { __builtin_memcpy(p + o, &v, 4u); }
static void wr_f64(uint8_t *p, size_t o, double v) { __builtin_memcpy(p + o, &v, 8u); }

#define CHECK(cond, code) do { if (!(cond)) { put_str("A64_FAIL\n"); sys_exit(code); } } while (0)

/* Run gain_mix fused under hostile FPCR (FZ | DN | RTZ) and sticky FPSR (IOC | IXC), checking exact restore of both. */
static int32_t run_hostile_a64_gm_f(void *slab, const float *const *in, float *const *out, uint32_t frames) {
  uint64_t orig_c = adsp_a64_read_fpcr();
  uint64_t orig_s = adsp_a64_read_fpsr();
  uint64_t hostile_c = orig_c | (1ull << 24) | (1ull << 25) | (3ull << 22);
  uint64_t hostile_s = (1ull << 0) | (1ull << 4);
  adsp_a64_write_fpcr(hostile_c);
  adsp_a64_write_fpsr(hostile_s);
  uint64_t eff_c = adsp_a64_read_fpcr();
  uint64_t eff_s = adsp_a64_read_fpsr();
  struct adsp_a64_fp_state st = adsp_a64_fp_enter();
  int32_t rc = adsp_gm_f_process(slab, in, out, frames);
  adsp_a64_fp_leave(st);
  uint64_t after_c = adsp_a64_read_fpcr();
  uint64_t after_s = adsp_a64_read_fpsr();
  adsp_a64_write_fpcr(orig_c);
  adsp_a64_write_fpsr(orig_s);
  if (after_c != eff_c) return -90;
  if (after_s != eff_s) return -91;
  return rc;
}

static void run_gm(void) {
  uint8_t *sf = alloc_mmap((size_t)adsp_gm_f_slab_bytes());
  uint8_t *su = alloc_mmap((size_t)adsp_gm_u_slab_bytes());
  CHECK(sf != NULL && su != NULL, 10);
  CHECK(adsp_gm_f_init(sf, 48000u) == ADSP_OK, 12);
  CHECK(adsp_gm_u_init(su, 48000u) == ADSP_OK, 13);
  CHECK(adsp_gm_f_prefault(sf) == ADSP_OK, 14);
  CHECK(adsp_gm_f_param_set(sf, 0u, 1.5) == ADSP_OK, 15);
  CHECK(adsp_gm_f_param_set(sf, 1u, 1.0) == ADSP_OK, 16);
  CHECK(adsp_gm_u_param_set(su, 0u, 1.5) == ADSP_OK, 17);
  CHECK(adsp_gm_u_param_set(su, 1u, 1.0) == ADSP_OK, 18);

  /* Rejecting call under hostile FPCR+FPSR must also restore both registers cleanly. */
  CHECK(run_hostile_a64_gm_f(sf, NULL, NULL, 129u) == ADSP_ERR_ARG, 19);

  float in0[4], in1[4], in2[4], in3[4], of0[4], of1[4], ou0[4], ou1[4];
  in0[0] = bits_f32(0x3F800001u); in0[1] = bits_f32(0x7FA12345u); in0[2] = bits_f32(0x80000000u); in0[3] = bits_f32(0x00000001u);
  in1[0] = 0.25f; in1[1] = -0.5f; in1[2] = 1.0f; in1[3] = -2.0f;
  in2[0] = bits_f32(0x80000001u); in2[1] = 0.0f; in2[2] = bits_f32(0x80000000u); in2[3] = 0.0f;
  in3[0] = 0.5f; in3[1] = 0.25f; in3[2] = -0.75f; in3[3] = 1.25f;
  const float *ins[4]; ins[0] = in0; ins[1] = in1; ins[2] = in2; ins[3] = in3;
  float *outf[2]; outf[0] = of0; outf[1] = of1;
  float *outu[2]; outu[0] = ou0; outu[1] = ou1;

  CHECK(run_hostile_a64_gm_f(sf, ins, outf, 4u) == ADSP_OK, 20);
  CHECK(adsp_gm_u_process(su, ins, outu, 4u) == ADSP_OK, 21);

  put_str("GM_F");
  for (uint32_t f = 0; f < 4; f++) { put_str(" "); put_hex(f32_bits(of0[f]), 8); put_str(" "); put_hex(f32_bits(of1[f]), 8); }
  put_str("\nGM_U");
  for (uint32_t f = 0; f < 4; f++) { put_str(" "); put_hex(f32_bits(ou0[f]), 8); put_str(" "); put_hex(f32_bits(ou1[f]), 8); }
  put_str("\n");
}

static void run_ops(void) {
  uint8_t *sl = alloc_mmap((size_t)adsp_ops_slab_bytes());
  CHECK(sl != NULL, 30);
  CHECK(adsp_ops_init(sl, 48000u) == ADSP_OK, 31);
  CHECK(adsp_ops_prefault(sl) == ADSP_OK, 32);

  float td[4]; td[0] = 0.25f; td[1] = 0.5f; td[2] = 0.75f; td[3] = 1.0f;
  CHECK(adsp_ops_table_set(sl, 0u, td, 4u) == ADSP_OK, 33);
  float t256[256];
  for (uint32_t i = 0; i < 256u; i++) t256[i] = (float)i * 0.00390625f;
  CHECK(adsp_ops_table_set(sl, 1u, t256, 256u) == ADSP_OK, 34);
  double bad_mag[5]; bad_mag[0] = (double)FLT_MAX; bad_mag[1] = 0.0; bad_mag[2] = 0.0; bad_mag[3] = 0.0; bad_mag[4] = 0.0;
  double good_bk[5]; good_bk[0] = 0.5; good_bk[1] = 0.25; good_bk[2] = -0.125; good_bk[3] = 0.1; good_bk[4] = -0.2;
  CHECK(adsp_ops_bank_set(sl, 0u, bad_mag, 5u) == ADSP_ERR_UNSTABLE, 35);
  CHECK(adsp_ops_bank_set(sl, 0u, good_bk, 5u) == ADSP_OK, 36);

  wr_u32(sl, 128u, 0xFFFFFFFDu);
  wr_u32(sl, 256u, 0xFFFFFFFDu);
  wr_u32(sl, 260u, 0xFFFFFFFDu);

  struct adsp_event b1[4];
  b1[0].kind = ADSP_EV_PARAM; b1[0].flags = ADSP_EV_FLAG_SINGLE; b1[0].target = 1u; b1[0].when = 0xFFFFFFFEu; b1[0].group = 0u; b1[0].value = 0.5;
  b1[1].kind = ADSP_EV_PARAM_GROUP; b1[1].flags = ADSP_EV_FLAG_GROUP_HEAD; b1[1].target = 0u; b1[1].when = 0xFFFFFFFFu; b1[1].group = 3u; b1[1].value = 0.0;
  b1[2].kind = ADSP_EV_PARAM; b1[2].flags = ADSP_EV_FLAG_GROUP_MEMBER; b1[2].target = 0u; b1[2].when = 0xFFFFFFFFu; b1[2].group = 0u; b1[2].value = 1.5;
  b1[3].kind = ADSP_EV_PARAM; b1[3].flags = ADSP_EV_FLAG_GROUP_MEMBER; b1[3].target = 2u; b1[3].when = 0xFFFFFFFFu; b1[3].group = 0u; b1[3].value = 0.25;
  CHECK(adsp_ops_ring_push_n(sl, b1, 4u) == ADSP_OK, 37);

  uint32_t cur_p = rd_u32(sl, 128u);
  size_t cslot = (size_t)OPS_OFF_RING + (size_t)(cur_p & 31u) * 24u;
  wr_u16(sl, cslot, 99u); wr_u16(sl, cslot + 2u, 9u); wr_u32(sl, cslot + 4u, 0u);
  wr_u32(sl, cslot + 8u, 0u); wr_u32(sl, cslot + 12u, 0u); wr_f64(sl, cslot + 16u, 0.0);
  wr_u32(sl, 128u, (uint32_t)(cur_p + 1u));

  struct adsp_event b2[6];
  b2[0].kind = ADSP_EV_BANK; b2[0].flags = ADSP_EV_FLAG_GROUP_HEAD; b2[0].target = 0u; b2[0].when = 0xFFFFFFFCu; b2[0].group = 6u; b2[0].value = 0.0;
  for (uint32_t i = 0; i < 5u; i++) {
    b2[1u + i].kind = ADSP_EV_BANK_COEF; b2[1u + i].flags = ADSP_EV_FLAG_GROUP_MEMBER;
    b2[1u + i].target = i; b2[1u + i].when = 0xFFFFFFFCu; b2[1u + i].group = 0u;
    b2[1u + i].value = (i == 0u) ? 1.0 : (i == 4u) ? 1.5 : 0.0;
  }
  CHECK(adsp_ops_ring_push_n(sl, b2, 6u) == ADSP_OK, 38);

  struct adsp_event b3[6];
  b3[0].kind = ADSP_EV_BANK; b3[0].flags = ADSP_EV_FLAG_GROUP_HEAD; b3[0].target = 0u; b3[0].when = 6u; b3[0].group = 6u; b3[0].value = 0.0;
  double v3[5]; v3[0] = 0.75; v3[1] = 0.125; v3[2] = -0.0625; v3[3] = -0.1; v3[4] = 0.2;
  for (uint32_t i = 0; i < 5u; i++) {
    b3[1u + i].kind = ADSP_EV_BANK_COEF; b3[1u + i].flags = ADSP_EV_FLAG_GROUP_MEMBER;
    b3[1u + i].target = i; b3[1u + i].when = 6u; b3[1u + i].group = 0u; b3[1u + i].value = v3[i];
  }
  CHECK(adsp_ops_ring_push_n(sl, b3, 6u) == ADSP_OK, 39);

  float in0[16], in1[16], o0[16], o1[16];
  in0[0] = bits_f32(0x3F800001u); in0[1] = bits_f32(0x7FA00001u); in0[2] = bits_f32(0x7F800000u); in0[3] = bits_f32(0x80000000u);
  in0[4] = bits_f32(0x00000001u); in0[5] = 0.5f; in0[6] = -1.25f; in0[7] = 2.0f;
  in0[8] = -0.75f; in0[9] = 0.125f; in0[10] = 3.5f; in0[11] = -0.25f;
  in0[12] = 1.0f; in0[13] = -0.5f; in0[14] = 0.25f; in0[15] = -0.125f;
  in1[0] = bits_f32(0x80000001u); in1[1] = 1.0f; in1[2] = -1.0f; in1[3] = bits_f32(0x80000000u);
  in1[4] = 0.25f; in1[5] = -0.5f; in1[6] = 0.75f; in1[7] = -1.5f;
  in1[8] = 1.0f; in1[9] = -0.25f; in1[10] = 0.5f; in1[11] = 2.0f;
  in1[12] = -0.25f; in1[13] = 0.75f; in1[14] = -1.0f; in1[15] = 0.5f;
  const float *ins1[2]; ins1[0] = in0; ins1[1] = in1;
  float *outs1[2]; outs1[0] = o0; outs1[1] = o1;
  const float *ins2[2]; ins2[0] = in0 + 12; ins2[1] = in1 + 12;
  float *outs2[2]; outs2[0] = o0 + 12; outs2[1] = o1 + 12;

  struct adsp_a64_fp_state fp = adsp_a64_fp_enter();
  int32_t rc1 = adsp_ops_process(sl, ins1, outs1, 12u);
  int32_t rc2 = adsp_ops_process(sl, ins2, outs2, 4u);
  adsp_a64_fp_leave(fp);
  CHECK(rc1 == ADSP_OK && rc2 == ADSP_OK, 40);

  put_str("OPS_OUT");
  for (uint32_t i = 0; i < 16u; i++) { put_str(" "); put_hex(f32_bits(o0[i]), 8); put_str(" "); put_hex(f32_bits(o1[i]), 8); }
  put_str("\nOPS_PERSIST");
  for (uint32_t i = 0; i < 4u; i++) { put_str(" "); put_hex(canon32_bits(rd_f32(sl, OPS_OFF_ST_F32 + i * 4u)), 8); }
  for (uint32_t i = 0; i < 2u; i++) { put_str(" "); put_hex(canon64_bits(rd_f64(sl, OPS_OFF_ST_F64 + i * 8u)), 16); }
  for (uint32_t i = 0; i < 4u; i++) { put_str(" "); put_hex((uint32_t)rd_i32(sl, OPS_OFF_ST_I32 + i * 4u), 8); }
  for (uint32_t i = 0; i < 2u; i++) { put_str(" "); put_hex((uint64_t)rd_i64(sl, OPS_OFF_ST_I64 + i * 8u), 16); }
  for (uint32_t i = 0; i < 8u; i++) { put_str(" "); put_hex((uint16_t)rd_i16(sl, OPS_OFF_ST_I16 + i * 2u), 4); }
  for (uint32_t i = 0; i < 4u; i++) { put_str(" "); put_hex(canon32_bits(rd_f32(sl, OPS_OFF_DL + i * 4u)), 8); }
  put_str(" "); put_hex(canon32_bits(rd_f32(sl, OPS_OFF_BLK_SUM)), 8);
  put_str(" "); put_hex((uint32_t)rd_i32(sl, OPS_OFF_CTL_CNT), 8);
  for (uint32_t i = 0; i < 2u; i++) { put_str(" "); put_hex(canon32_bits(rd_f32(sl, OPS_OFF_PR + i * 4u)), 8); }
  put_str(" "); put_hex(canon64_bits(rd_f64(sl, OPS_OFF_PR64)), 16);
  for (uint32_t i = 0; i < 6u; i++) { put_str(" "); put_hex(canon32_bits(rd_f32(sl, OPS_OFF_TB + i * 4u)), 8); }
  for (uint32_t i = 0; i < 5u; i++) { put_str(" "); put_hex(canon32_bits(rd_f32(sl, OPS_OFF_BA + i * 4u)), 8); }
  for (uint32_t i = 0; i < 5u; i++) { put_str(" "); put_hex(canon32_bits(rd_f32(sl, OPS_OFF_BT + i * 4u)), 8); }
  for (uint32_t i = 0; i < 5u; i++) { put_str(" "); put_hex(canon32_bits(rd_f32(sl, OPS_OFF_BP + i * 4u)), 8); }
  for (uint32_t i = 0; i < 5u; i++) { put_str(" "); put_hex(canon32_bits(rd_f32(sl, OPS_OFF_BS + i * 4u)), 8); }
  for (uint32_t i = 0; i < 4u; i++) { put_str(" "); put_hex(canon32_bits(rd_f32(sl, OPS_OFF_BLK0 + i * 4u)), 8); }
  for (uint32_t i = 0; i < 5u; i++) { put_str(" "); put_hex((uint64_t)rd_i64(sl, OPS_OFF_STATS + i * 8u), 16); }
  for (uint32_t i = 0; i < OPS_SCHED_CNT; i++) { put_str(" "); put_hex((uint32_t)rd_i32(sl, OPS_OFF_SCHED + i * 4u), 8); }
  put_str(" "); put_hex(rd_u32(sl, 128u), 8);
  put_str(" "); put_hex(rd_u32(sl, 256u), 8);
  put_str(" "); put_hex(rd_u32(sl, 260u), 8);
  put_str("\n");
}

static void run_w1_certified(void) {
  float s0[16], s1[16];
  s0[0] = 1.0f; s0[1] = bits_f32(0x7F800000u); s0[2] = bits_f32(0x7FA00001u); s0[3] = bits_f32(0x80000000u);
  s0[4] = bits_f32(0x00000001u); s0[5] = 0.5f; s0[6] = -0.75f; s0[7] = 0.25f;
  s0[8] = 0.125f; s0[9] = -0.5f; s0[10] = 0.875f; s0[11] = -0.25f;
  s0[12] = 0.375f; s0[13] = -0.125f; s0[14] = 0.625f; s0[15] = -0.375f;
  s1[0] = -0.5f; s1[1] = 0.25f; s1[2] = 1.0f; s1[3] = -0.25f;
  s1[4] = 0.75f; s1[5] = -0.125f; s1[6] = 0.5f; s1[7] = -0.75f;
  s1[8] = -0.25f; s1[9] = 0.625f; s1[10] = -0.375f; s1[11] = 0.125f;
  s1[12] = -0.5f; s1[13] = 0.25f; s1[14] = -0.125f; s1[15] = 0.5f;

  uint8_t *sgm = alloc_mmap((size_t)adsp_w1_gain_mix_slab_bytes());
  CHECK(sgm && adsp_w1_gain_mix_init(sgm, 48000u) == ADSP_OK, 50);
  CHECK(adsp_w1_gain_mix_param_set(sgm, 0u, 1.25) == ADSP_OK && adsp_w1_gain_mix_param_set(sgm, 1u, 0.75) == ADSP_OK, 51);
  const float *gm_in[4]; gm_in[0] = s0; gm_in[1] = s1; gm_in[2] = s1; gm_in[3] = s0;
  float gm_o0[16], gm_o1[16]; float *gm_out[2]; gm_out[0] = gm_o0; gm_out[1] = gm_o1;
  CHECK(adsp_w1_gain_mix_process(sgm, gm_in, gm_out, 16u) == ADSP_OK, 52);
  put_str("W1_GM");
  for (uint32_t i = 0; i < 16u; i++) { put_str(" "); put_hex(f32_bits(gm_o0[i]), 8); put_str(" "); put_hex(f32_bits(gm_o1[i]), 8); }
  put_str("\n");

  uint8_t *sbq = alloc_mmap((size_t)adsp_w1_biquad8_slab_bytes());
  CHECK(sbq && adsp_w1_biquad8_init(sbq, 48000u) == ADSP_OK, 53);
  struct adsp_event bq_ev[6];
  bq_ev[0].kind = ADSP_EV_BANK; bq_ev[0].flags = ADSP_EV_FLAG_GROUP_HEAD; bq_ev[0].target = 0u; bq_ev[0].when = 8u; bq_ev[0].group = 6u; bq_ev[0].value = 0.0;
  double bqv[5]; bqv[0] = 0.25; bqv[1] = 0.5; bqv[2] = 0.25; bqv[3] = 0.0; bqv[4] = 0.0;
  for (uint32_t i = 0; i < 5u; i++) {
    bq_ev[1u + i].kind = ADSP_EV_BANK_COEF; bq_ev[1u + i].flags = ADSP_EV_FLAG_GROUP_MEMBER;
    bq_ev[1u + i].target = i; bq_ev[1u + i].when = 8u; bq_ev[1u + i].group = 0u; bq_ev[1u + i].value = bqv[i];
  }
  CHECK(adsp_w1_biquad8_ring_push_n(sbq, bq_ev, 6u) == ADSP_OK, 54);
  const float *bq_in[2]; bq_in[0] = s0; bq_in[1] = s1;
  float bq_o0[16], bq_o1[16]; float *bq_out[2]; bq_out[0] = bq_o0; bq_out[1] = bq_o1;
  CHECK(adsp_w1_biquad8_process(sbq, bq_in, bq_out, 16u) == ADSP_OK, 55);
  put_str("W1_BQ8");
  for (uint32_t i = 0; i < 16u; i++) { put_str(" "); put_hex(f32_bits(bq_o0[i]), 8); put_str(" "); put_hex(f32_bits(bq_o1[i]), 8); }
  put_str("\n");

  /* W1_BQ8_XF: 140-frame full crossfade + 2-group pending coalescing + BOTH retirements on AArch64! */
  {
    uint8_t *sxf = alloc_mmap((size_t)adsp_w1_biquad8_slab_bytes());
    CHECK(sxf && adsp_w1_biquad8_init(sxf, 48000u) == ADSP_OK, 70);
    struct adsp_event bg[6];
    double v1[5]; v1[0] = 0.6; v1[1] = 0.1; v1[2] = 0.05; v1[3] = -0.25; v1[4] = 0.1;
    bg[0].kind = ADSP_EV_BANK; bg[0].flags = ADSP_EV_FLAG_GROUP_HEAD; bg[0].target = 0u; bg[0].when = 4u; bg[0].group = 6u; bg[0].value = 0.0;
    for (uint32_t i = 0; i < 5u; i++) { bg[1u+i].kind = ADSP_EV_BANK_COEF; bg[1u+i].flags = ADSP_EV_FLAG_GROUP_MEMBER; bg[1u+i].target = i; bg[1u+i].when = 4u; bg[1u+i].group = 0u; bg[1u+i].value = v1[i]; }
    CHECK(adsp_w1_biquad8_ring_push_n(sxf, bg, 6u) == ADSP_OK, 71);
    double v2[5]; v2[0] = 0.4; v2[1] = 0.0; v2[2] = 0.0; v2[3] = -0.3; v2[4] = 0.1;
    bg[0].when = 12u;
    for (uint32_t i = 0; i < 5u; i++) { bg[1u+i].target = 5u + i; bg[1u+i].when = 12u; bg[1u+i].value = v2[i]; }
    CHECK(adsp_w1_biquad8_ring_push_n(sxf, bg, 6u) == ADSP_OK, 72);
    float xa0[128], xa1[128], xb0[12], xb1[12], o0a[128], o1a[128], o0b[12], o1b[12];
    for (uint32_t i = 0; i < 128u; i++) {
      xa0[i] = (float)(((double)(i % 8u) - 3.5) * 0.2);
      xa1[i] = (float)(((double)((i + 3u) % 8u) - 3.5) * 0.2);
    }
    for (uint32_t i = 0; i < 12u; i++) {
      xb0[i] = (float)(((double)((i + 2u) % 8u) - 3.5) * 0.2);
      xb1[i] = (float)(((double)((i + 5u) % 8u) - 3.5) * 0.2);
    }
    const float *ia1[2]; ia1[0] = xa0; ia1[1] = xa1;
    const float *ia2[2]; ia2[0] = xa0 + 68; ia2[1] = xa1 + 68;
    const float *ib[2]; ib[0] = xb0; ib[1] = xb1;
    float *oa1[2]; oa1[0] = o0a; oa1[1] = o1a;
    float *oa2[2]; oa2[0] = o0a + 68; oa2[1] = o1a + 68;
    float *ob[2]; ob[0] = o0b; ob[1] = o1b;
    /* Split right at exact retirement boundary 68 (68 + 60 + 12 = 140)! */
    CHECK(adsp_w1_biquad8_process(sxf, ia1, oa1, 68u) == ADSP_OK &&
          adsp_w1_biquad8_process(sxf, ia2, oa2, 60u) == ADSP_OK &&
          adsp_w1_biquad8_process(sxf, ib, ob, 12u) == ADSP_OK, 74);
    put_str("W1_BQ8_XF");
    for (uint32_t i = 0; i < 128u; i++) { put_str(" "); put_hex(f32_bits(o0a[i]), 8); put_str(" "); put_hex(f32_bits(o1a[i]), 8); }
    for (uint32_t i = 0; i < 12u; i++) { put_str(" "); put_hex(f32_bits(o0b[i]), 8); put_str(" "); put_hex(f32_bits(o1b[i]), 8); }
    put_str("\n");
  }

  /* W2_XF_FB: crossfaded biquad inside feedback delay loop (`fb=0.25`) split `[12, 8, 12]` on AArch64! */
  {
    uint8_t *sfb = alloc_mmap((size_t)adsp_xf_fb_slab_bytes());
    CHECK(sfb && adsp_xf_fb_init(sfb, 48000u) == ADSP_OK, 75);
    struct adsp_event bg[6];
    double v1[5]; v1[0] = 0.7; v1[1] = 0.05; v1[2] = 0.0; v1[3] = -0.2; v1[4] = 0.05;
    bg[0].kind = ADSP_EV_BANK; bg[0].flags = ADSP_EV_FLAG_GROUP_HEAD; bg[0].target = 0u; bg[0].when = 4u; bg[0].group = 6u; bg[0].value = 0.0;
    for (uint32_t i = 0; i < 5u; i++) { bg[1u+i].kind = ADSP_EV_BANK_COEF; bg[1u+i].flags = ADSP_EV_FLAG_GROUP_MEMBER; bg[1u+i].target = i; bg[1u+i].when = 4u; bg[1u+i].group = 0u; bg[1u+i].value = v1[i]; }
    CHECK(adsp_xf_fb_ring_push_n(sfb, bg, 6u) == ADSP_OK, 76);
    double v2[5]; v2[0] = 0.35; v2[1] = 0.0; v2[2] = 0.0; v2[3] = -0.1; v2[4] = 0.0;
    bg[0].when = 7u;
    for (uint32_t i = 0; i < 5u; i++) { bg[1u+i].target = i; bg[1u+i].when = 7u; bg[1u+i].value = v2[i]; }
    CHECK(adsp_xf_fb_ring_push_n(sfb, bg, 6u) == ADSP_OK, 77);
    float fbi[32], fbo[32];
    for (uint32_t i = 0; i < 32u; i++) fbi[i] = (float)(((double)((i + 1u) % 8u) - 3.5) * 0.2);
    const float *fi1[1]; fi1[0] = fbi; const float *fi2[1]; fi2[0] = fbi + 12; const float *fi3[1]; fi3[0] = fbi + 20;
    float *fo1[1]; fo1[0] = fbo; float *fo2[1]; fo2[0] = fbo + 12; float *fo3[1]; fo3[0] = fbo + 20;
    CHECK(adsp_xf_fb_process(sfb, fi1, fo1, 12u) == ADSP_OK &&
          adsp_xf_fb_process(sfb, fi2, fo2, 8u) == ADSP_OK &&
          adsp_xf_fb_process(sfb, fi3, fo3, 12u) == ADSP_OK, 78);
    put_str("W2_XF_FB");
    for (uint32_t i = 0; i < 32u; i++) { put_str(" "); put_hex(f32_bits(fbo[i]), 8); }
    put_str("\n");
  }

  uint8_t *ssv = alloc_mmap((size_t)adsp_w2_svf16_slab_bytes());
  CHECK(ssv && adsp_w2_svf16_init(ssv, 48000u) == ADSP_OK && adsp_w2_svf16_prefault(ssv) == ADSP_OK, 56);
  const float *sv_in[1]; sv_in[0] = s0;
  float sv_o0[16]; float *sv_out[1]; sv_out[0] = sv_o0;
  CHECK(adsp_w2_svf16_process(ssv, sv_in, sv_out, 16u) == ADSP_OK, 57);
  put_str("W2_SVF16");
  for (uint32_t i = 0; i < 16u; i++) { put_str(" "); put_hex(f32_bits(sv_o0[i]), 8); }
  put_str("\n");

  uint8_t *sdl = alloc_mmap((size_t)adsp_w1_delay_slab_bytes());
  CHECK(sdl && adsp_w1_delay_init(sdl, 48000u) == ADSP_OK && adsp_w1_delay_param_set(sdl, 0u, 3.5) == ADSP_OK, 58);
  struct adsp_event dl_ev;
  dl_ev.kind = ADSP_EV_PARAM; dl_ev.flags = ADSP_EV_FLAG_SINGLE; dl_ev.target = 0u; dl_ev.when = 6u; dl_ev.group = 0u; dl_ev.value = 4.5;
  CHECK(adsp_w1_delay_ring_push_n(sdl, &dl_ev, 1u) == ADSP_OK, 59);
  const float *dl_in[2]; dl_in[0] = s0; dl_in[1] = s1;
  float dl_o0[16], dl_o1[16]; float *dl_out[2]; dl_out[0] = dl_o0; dl_out[1] = dl_o1;
  CHECK(adsp_w1_delay_process(sdl, dl_in, dl_out, 16u) == ADSP_OK, 60);
  put_str("W1_DLY");
  for (uint32_t i = 0; i < 16u; i++) { put_str(" "); put_hex(f32_bits(dl_o0[i]), 8); put_str(" "); put_hex(f32_bits(dl_o1[i]), 8); }
  put_str("\n");

  uint8_t *scc = alloc_mmap((size_t)adsp_core_chain_slab_bytes());
  CHECK(scc && adsp_core_chain_init(scc, 48000u) == ADSP_OK && adsp_core_chain_prefault(scc) == ADSP_OK, 61);
  const float *cc_in[1]; cc_in[0] = s0;
  float cc_o0[16], cc_o1[16]; float *cc_out[2]; cc_out[0] = cc_o0; cc_out[1] = cc_o1;
  CHECK(adsp_core_chain_process(scc, cc_in, cc_out, 16u) == ADSP_OK, 62);
  put_str("CORE_CH");
  for (uint32_t i = 0; i < 16u; i++) { put_str(" "); put_hex(f32_bits(cc_o0[i]), 8); put_str(" "); put_hex(f32_bits(cc_o1[i]), 8); }
  put_str("\n");
}

void _start(void) {
  run_gm();
  run_ops();
  run_w1_certified();
  sys_exit(0);
}
