/* tests/audio_rt/oracle_a64_start.c -- freestanding AArch64 differential oracle harness linked
 * against audited freestanding C11 kernel objects and executed under qemu-aarch64
 * (docs/ALIEN-AUDIO-DSP-DESIGN.md sections 5.7, 7.2, and 7.5). */
#include <float.h>
#include <stddef.h>
#include <stdint.h>

#include "adsp_abi.h"
#include "adsp_fp_a64.h"
#include "adsp_gm_f.h"
#include "adsp_gm_u.h"
#include "adsp_ops.h"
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

static uint32_t f32_bits(float f) {
  union { float f; uint32_t u; } u;
  u.f = f;
  return u.u;
}

static float bits_f32(uint32_t x) {
  union { float f; uint32_t u; } u;
  u.u = x;
  return u.f;
}

static uint32_t canon32_bits(float f) { return (f == f) ? f32_bits(f) : 0x7FC00000u; }

static uint64_t canon64_bits(double d) {
  if (d != d) return 0x7FF8000000000000ull;
  union { double d; uint64_t u; } u;
  u.d = d;
  return u.u;
}

static uint32_t rd_u32(const uint8_t *p, size_t o) { uint32_t v; __builtin_memcpy(&v, p + o, 4u); return v; }
static int32_t rd_i32(const uint8_t *p, size_t o) { int32_t v; __builtin_memcpy(&v, p + o, 4u); return v; }
static int16_t rd_i16(const uint8_t *p, size_t o) { int16_t v; __builtin_memcpy(&v, p + o, 2u); return v; }
static int64_t rd_i64(const uint8_t *p, size_t o) { int64_t v; __builtin_memcpy(&v, p + o, 8u); return v; }
static float rd_f32(const uint8_t *p, size_t o) { float v; __builtin_memcpy(&v, p + o, 4u); return v; }
static double rd_f64(const uint8_t *p, size_t o) { double v; __builtin_memcpy(&v, p + o, 8u); return v; }
static void wr_u32(uint8_t *p, size_t o, uint32_t v) { __builtin_memcpy(p + o, &v, 4u); }

#define CHECK(cond, code) do { if (!(cond)) { put_str("A64_FAIL\n"); sys_exit(code); } } while (0)

/* Pre-aligned static backing storage for the slabs (128-byte aligned in .bss). */
static uint8_t g_slab_f[16384] __attribute__((aligned(128)));
static uint8_t g_slab_u[16384] __attribute__((aligned(128)));
static uint8_t g_slab_ops[32768] __attribute__((aligned(128)));

/* Run gain_mix fused under hostile FPCR (FZ | DN | RTZ) inside adsp_a64_fp_enter/leave. */
static int32_t run_hostile_a64_gm_f(void *slab, const float *const *in, float *const *out, uint32_t frames) {
  uint64_t orig_c = adsp_a64_read_fpcr();
  uint64_t orig_s = adsp_a64_read_fpsr();
  uint64_t hostile = orig_c | (1ull << 24) | (1ull << 25) | (3ull << 22);
  adsp_a64_write_fpcr(hostile);
  uint64_t eff_hostile = adsp_a64_read_fpcr();
  struct adsp_a64_fp_state st = adsp_a64_fp_enter();
  int32_t rc = adsp_gm_f_process(slab, in, out, frames);
  adsp_a64_fp_leave(st);
  uint64_t after_c = adsp_a64_read_fpcr();
  adsp_a64_write_fpcr(orig_c);
  adsp_a64_write_fpsr(orig_s);
  if (after_c != eff_hostile) return -90;
  return rc;
}

static void run_gm(void) {
  CHECK(adsp_gm_f_slab_bytes() <= sizeof(g_slab_f), 10);
  CHECK(adsp_gm_u_slab_bytes() <= sizeof(g_slab_u), 11);
  CHECK(adsp_gm_f_init(g_slab_f, 48000u) == ADSP_OK, 12);
  CHECK(adsp_gm_u_init(g_slab_u, 48000u) == ADSP_OK, 13);
  CHECK(adsp_gm_f_prefault(g_slab_f) == ADSP_OK, 14);
  CHECK(adsp_gm_f_param_set(g_slab_f, 0u, 1.5) == ADSP_OK, 15);
  CHECK(adsp_gm_f_param_set(g_slab_f, 1u, 1.0) == ADSP_OK, 16);
  CHECK(adsp_gm_u_param_set(g_slab_u, 0u, 1.5) == ADSP_OK, 17);
  CHECK(adsp_gm_u_param_set(g_slab_u, 1u, 1.0) == ADSP_OK, 18);

  float in0[4], in1[4], in2[4], in3[4], of0[4], of1[4], ou0[4], ou1[4];
  in0[0] = bits_f32(0x3F800001u); in0[1] = bits_f32(0x7FA12345u); in0[2] = bits_f32(0x80000000u); in0[3] = bits_f32(0x00000001u);
  in1[0] = 0.25f; in1[1] = -0.5f; in1[2] = 1.0f; in1[3] = -2.0f;
  in2[0] = bits_f32(0x80000001u); in2[1] = 0.0f; in2[2] = bits_f32(0x80000000u); in2[3] = 0.0f;
  in3[0] = 0.5f; in3[1] = 0.25f; in3[2] = -0.75f; in3[3] = 1.25f;
  const float *ins[4]; ins[0] = in0; ins[1] = in1; ins[2] = in2; ins[3] = in3;
  float *outf[2]; outf[0] = of0; outf[1] = of1;
  float *outu[2]; outu[0] = ou0; outu[1] = ou1;

  CHECK(run_hostile_a64_gm_f(g_slab_f, ins, outf, 4u) == ADSP_OK, 19);
  CHECK(adsp_gm_u_process(g_slab_u, ins, outu, 4u) == ADSP_OK, 20);

  put_str("GM_F");
  for (uint32_t f = 0; f < 4; f++) { put_str(" "); put_hex(f32_bits(of0[f]), 8); put_str(" "); put_hex(f32_bits(of1[f]), 8); }
  put_str("\nGM_U");
  for (uint32_t f = 0; f < 4; f++) { put_str(" "); put_hex(f32_bits(ou0[f]), 8); put_str(" "); put_hex(f32_bits(ou1[f]), 8); }
  put_str("\n");
}

static void run_ops(void) {
  CHECK(adsp_ops_slab_bytes() <= sizeof(g_slab_ops), 30);
  CHECK(adsp_ops_init(g_slab_ops, 48000u) == ADSP_OK, 31);
  CHECK(adsp_ops_prefault(g_slab_ops) == ADSP_OK, 32);

  float td[4]; td[0] = 0.25f; td[1] = 0.5f; td[2] = 0.75f; td[3] = 1.0f;
  CHECK(adsp_ops_table_set(g_slab_ops, 0u, td, 4u) == ADSP_OK, 33);
  double bad_mag[5]; bad_mag[0] = (double)FLT_MAX; bad_mag[1] = 0.0; bad_mag[2] = 0.0; bad_mag[3] = 0.0; bad_mag[4] = 0.0;
  double good_bk[5]; good_bk[0] = 0.5; good_bk[1] = 0.25; good_bk[2] = -0.125; good_bk[3] = 0.1; good_bk[4] = -0.2;
  CHECK(adsp_ops_bank_set(g_slab_ops, 0u, bad_mag, 5u) == ADSP_ERR_UNSTABLE, 34);
  CHECK(adsp_ops_bank_set(g_slab_ops, 0u, good_bk, 5u) == ADSP_OK, 35);

  wr_u32(g_slab_ops, 128u, 0xFFFFFFFDu);
  wr_u32(g_slab_ops, 256u, 0xFFFFFFFDu);
  wr_u32(g_slab_ops, 260u, 0xFFFFFFFDu);

  struct adsp_event b1[3];
  b1[0].kind = ADSP_EV_PARAM_GROUP; b1[0].flags = ADSP_EV_FLAG_GROUP_HEAD; b1[0].target = 0u; b1[0].when = 0xFFFFFFFFu; b1[0].group = 3u; b1[0].value = 0.0;
  b1[1].kind = ADSP_EV_PARAM; b1[1].flags = ADSP_EV_FLAG_GROUP_MEMBER; b1[1].target = 0u; b1[1].when = 0xFFFFFFFFu; b1[1].group = 0u; b1[1].value = 1.5;
  b1[2].kind = ADSP_EV_PARAM; b1[2].flags = ADSP_EV_FLAG_GROUP_MEMBER; b1[2].target = 2u; b1[2].when = 0xFFFFFFFFu; b1[2].group = 0u; b1[2].value = 0.25;
  CHECK(adsp_ops_ring_push_n(g_slab_ops, b1, 3u) == ADSP_OK, 36);

  struct adsp_event b2[6];
  b2[0].kind = ADSP_EV_BANK; b2[0].flags = ADSP_EV_FLAG_GROUP_HEAD; b2[0].target = 0u; b2[0].when = 3u; b2[0].group = 6u; b2[0].value = 0.0;
  for (uint32_t i = 0; i < 5u; i++) {
    b2[1u + i].kind = ADSP_EV_BANK_COEF; b2[1u + i].flags = ADSP_EV_FLAG_GROUP_MEMBER;
    b2[1u + i].target = i; b2[1u + i].when = 3u; b2[1u + i].group = 0u;
    b2[1u + i].value = (i == 0u) ? 1.0 : (i == 4u) ? 1.5 : 0.0;
  }
  CHECK(adsp_ops_ring_push_n(g_slab_ops, b2, 6u) == ADSP_OK, 37);

  struct adsp_event b3[6];
  b3[0].kind = ADSP_EV_BANK; b3[0].flags = ADSP_EV_FLAG_GROUP_HEAD; b3[0].target = 0u; b3[0].when = 6u; b3[0].group = 6u; b3[0].value = 0.0;
  double v3[5]; v3[0] = 0.75; v3[1] = 0.125; v3[2] = -0.0625; v3[3] = -0.1; v3[4] = 0.2;
  for (uint32_t i = 0; i < 5u; i++) {
    b3[1u + i].kind = ADSP_EV_BANK_COEF; b3[1u + i].flags = ADSP_EV_FLAG_GROUP_MEMBER;
    b3[1u + i].target = i; b3[1u + i].when = 6u; b3[1u + i].group = 0u; b3[1u + i].value = v3[i];
  }
  CHECK(adsp_ops_ring_push_n(g_slab_ops, b3, 6u) == ADSP_OK, 38);

  float in0[12], in1[12], o0[12], o1[12];
  in0[0] = bits_f32(0x3F800001u); in0[1] = bits_f32(0x7FA00001u); in0[2] = bits_f32(0x7F800000u); in0[3] = bits_f32(0x80000000u);
  in0[4] = bits_f32(0x00000001u); in0[5] = 0.5f; in0[6] = -1.25f; in0[7] = 2.0f; in0[8] = -0.75f; in0[9] = 0.125f; in0[10] = 3.5f; in0[11] = -0.25f;
  in1[0] = bits_f32(0x80000001u); in1[1] = 1.0f; in1[2] = -1.0f; in1[3] = bits_f32(0x80000000u);
  in1[4] = 0.25f; in1[5] = -0.5f; in1[6] = 0.75f; in1[7] = -1.5f; in1[8] = 1.0f; in1[9] = -0.25f; in1[10] = 0.5f; in1[11] = 2.0f;
  const float *ins[2]; ins[0] = in0; ins[1] = in1;
  float *outs[2]; outs[0] = o0; outs[1] = o1;

  struct adsp_a64_fp_state fp = adsp_a64_fp_enter();
  int32_t rc = adsp_ops_process(g_slab_ops, ins, outs, 12u);
  adsp_a64_fp_leave(fp);
  CHECK(rc == ADSP_OK, 39);

  put_str("OPS_OUT");
  for (uint32_t i = 0; i < 12u; i++) { put_str(" "); put_hex(f32_bits(o0[i]), 8); put_str(" "); put_hex(f32_bits(o1[i]), 8); }
  put_str("\nOPS_PERSIST");
  for (uint32_t i = 0; i < 4u; i++) { put_str(" "); put_hex(canon32_bits(rd_f32(g_slab_ops, OPS_OFF_ST_F32 + i * 4u)), 8); }
  for (uint32_t i = 0; i < 2u; i++) { put_str(" "); put_hex(canon64_bits(rd_f64(g_slab_ops, OPS_OFF_ST_F64 + i * 8u)), 16); }
  for (uint32_t i = 0; i < 4u; i++) { put_str(" "); put_hex((uint32_t)rd_i32(g_slab_ops, OPS_OFF_ST_I32 + i * 4u), 8); }
  for (uint32_t i = 0; i < 2u; i++) { put_str(" "); put_hex((uint64_t)rd_i64(g_slab_ops, OPS_OFF_ST_I64 + i * 8u), 16); }
  for (uint32_t i = 0; i < 8u; i++) { put_str(" "); put_hex((uint16_t)rd_i16(g_slab_ops, OPS_OFF_ST_I16 + i * 2u), 4); }
  for (uint32_t i = 0; i < 4u; i++) { put_str(" "); put_hex(canon32_bits(rd_f32(g_slab_ops, OPS_OFF_DL + i * 4u)), 8); }
  put_str(" "); put_hex(canon32_bits(rd_f32(g_slab_ops, OPS_OFF_BLK_SUM)), 8);
  put_str(" "); put_hex((uint32_t)rd_i32(g_slab_ops, OPS_OFF_CTL_CNT), 8);
  for (uint32_t i = 0; i < 2u; i++) { put_str(" "); put_hex(canon32_bits(rd_f32(g_slab_ops, OPS_OFF_PR + i * 4u)), 8); }
  put_str(" "); put_hex(canon64_bits(rd_f64(g_slab_ops, OPS_OFF_PR64)), 16);
  for (uint32_t i = 0; i < 6u; i++) { put_str(" "); put_hex(canon32_bits(rd_f32(g_slab_ops, OPS_OFF_TB + i * 4u)), 8); }
  for (uint32_t i = 0; i < 5u; i++) { put_str(" "); put_hex(canon32_bits(rd_f32(g_slab_ops, OPS_OFF_BA + i * 4u)), 8); }
  for (uint32_t i = 0; i < 5u; i++) { put_str(" "); put_hex(canon32_bits(rd_f32(g_slab_ops, OPS_OFF_BS + i * 4u)), 8); }
  for (uint32_t i = 0; i < 5u; i++) { put_str(" "); put_hex((uint64_t)rd_i64(g_slab_ops, OPS_OFF_STATS + i * 8u), 16); }
  for (uint32_t i = 0; i < OPS_SCHED_CNT; i++) { put_str(" "); put_hex((uint32_t)rd_i32(g_slab_ops, OPS_OFF_SCHED + i * 4u), 8); }
  put_str(" "); put_hex(rd_u32(g_slab_ops, 128u), 8);
  put_str(" "); put_hex(rd_u32(g_slab_ops, 256u), 8);
  put_str(" "); put_hex(rd_u32(g_slab_ops, 260u), 8);
  put_str("\n");
}

void _start(void) {
  run_gm();
  run_ops();
  sys_exit(0);
}
