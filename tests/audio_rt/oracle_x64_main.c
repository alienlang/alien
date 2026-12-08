/* tests/audio_rt/oracle_x64_main.c -- x86-64 differential oracle and ABI contract test harness for
 * audio_rt.emit_c11 (docs/ALIEN-AUDIO-DSP-DESIGN.md sections 5.5, 5.6, 5.7, 7.2, and 7.5). */
#include <float.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "adsp_abi.h"
#include "adsp_oracle_x64.h"
#include "adsp_gm_f.h"
#include "adsp_gm_u.h"
#include "adsp_ops.h"
#include "ops_offsets.h"

static uint32_t f32_bits(float f) {
  uint32_t u = 0u;
  memcpy(&u, &f, 4u);
  return u;
}

static float bits_f32(uint32_t u) {
  float f = 0.0f;
  memcpy(&f, &u, 4u);
  return f;
}

static uint32_t canon32_bits(float f) {
  return (f == f) ? f32_bits(f) : 0x7FC00000u;
}

static uint64_t canon64_bits(double d) {
  if (d != d) return 0x7FF8000000000000ull;
  uint64_t u = 0ull;
  memcpy(&u, &d, 8u);
  return u;
}

static uint32_t rd_u32(const uint8_t *p, size_t o) {
  uint32_t v = 0u;
  memcpy(&v, p + o, 4u);
  return v;
}

static int32_t rd_i32(const uint8_t *p, size_t o) {
  int32_t v = 0;
  memcpy(&v, p + o, 4u);
  return v;
}

static int16_t rd_i16(const uint8_t *p, size_t o) {
  int16_t v = 0;
  memcpy(&v, p + o, 2u);
  return v;
}

static int64_t rd_i64(const uint8_t *p, size_t o) {
  int64_t v = 0;
  memcpy(&v, p + o, 8u);
  return v;
}

static float rd_f32(const uint8_t *p, size_t o) {
  float v = 0.0f;
  memcpy(&v, p + o, 4u);
  return v;
}

static double rd_f64(const uint8_t *p, size_t o) {
  double v = 0.0;
  memcpy(&v, p + o, 8u);
  return v;
}

static void wr_u32(uint8_t *p, size_t o, uint32_t v) {
  memcpy(p + o, &v, 4u);
}

static void *alloc_slab(uint32_t align, uint32_t bytes) {
  void *p = aligned_alloc(align, bytes);
  if (p == NULL) return NULL;
  memset(p, 0xA5, bytes);
  return p;
}

#define CHECK(cond, msg)                                      \
  do {                                                        \
    if (!(cond)) {                                            \
      fprintf(stderr, "ORACLE_FAIL: %s\n", (msg));            \
      return 1;                                               \
    }                                                         \
  } while (0)

static int g_valgrind_mode = 0;

/* Wrap a process call under a hostile MXCSR (FTZ + DAZ + RTZ + sticky flags) and assert exact restore. */
static int32_t run_hostile_gm_f(void *slab, const float *const *in, float *const *out, uint32_t frames) {
  if (g_valgrind_mode) return adsp_gm_f_process(slab, in, out, frames);
  uint32_t orig = adsp_x64_get_mxcsr();
  /* FTZ (bit 15) | RTZ (bits 14:13 = 11) | masks (12:7 = 111111) | DAZ (bit 6) | sticky PE+IE (0x21). */
  uint32_t hostile = 0xFFC0u | 0x0021u;
  adsp_x64_set_mxcsr(hostile);
  uint32_t saved = adsp_x64_fp_enter();
  int32_t rc = adsp_gm_f_process(slab, in, out, frames);
  adsp_x64_fp_leave(saved);
  uint32_t after = adsp_x64_get_mxcsr();
  adsp_x64_set_mxcsr(orig);
  if ((after & ADSP_X64_MXCSR_CTRL_MASK) != (hostile & ADSP_X64_MXCSR_CTRL_MASK)) return -90;
  if ((after & ADSP_X64_MXCSR_STICKY_MASK) != (hostile & ADSP_X64_MXCSR_STICKY_MASK)) return -91;
  return rc;
}

static int test_gain_mix(void) {
  CHECK(adsp_gm_f_abi_version() == 1u, "gm_f abi_version");
  CHECK(adsp_gm_f_layout_hash() == GM_F_HASH, "gm_f layout_hash");
  CHECK(adsp_gm_f_slab_bytes() == GM_F_SLAB_BYTES, "gm_f slab_bytes");
  CHECK(adsp_gm_f_slab_align() == GM_F_SLAB_ALIGN, "gm_f slab_align");
  CHECK(adsp_gm_f_max_frames() == 128u, "gm_f max_frames");
  CHECK(adsp_gm_f_channels_in() == 4u, "gm_f channels_in");
  CHECK(adsp_gm_f_channels_out() == 2u, "gm_f channels_out");
  CHECK(adsp_gm_f_latency_frames() == 0u, "gm_f latency");
  CHECK(adsp_gm_f_ring_capacity() == 64u, "gm_f ring_capacity");

  uint8_t *sf = (uint8_t *)alloc_slab(adsp_gm_f_slab_align(), adsp_gm_f_slab_bytes());
  uint8_t *su = (uint8_t *)alloc_slab(adsp_gm_u_slab_align(), adsp_gm_u_slab_bytes());
  CHECK(sf != NULL && su != NULL, "alloc slabs");

  /* Error exits before init & misaligned slab. */
  uint32_t pos = 99u;
  CHECK(adsp_gm_f_init(NULL, 48000u) == ADSP_ERR_SLAB, "init null");
  CHECK(adsp_gm_f_init(sf + 1, 48000u) == ADSP_ERR_SLAB, "init misalign");
  CHECK(adsp_gm_f_init(sf, 12345u) == ADSP_ERR_ARG, "init bad rate");
  CHECK(adsp_gm_f_position(sf, &pos) == ADSP_ERR_SLAB, "pos before init");
  CHECK(adsp_gm_f_prefault(sf) == ADSP_ERR_SLAB, "prefault before init");
  CHECK(adsp_gm_f_param_set(sf, 0u, 1.0) == ADSP_ERR_SLAB, "param before init");

  CHECK(adsp_gm_f_init(sf, 48000u) == ADSP_OK, "gm_f init");
  CHECK(adsp_gm_u_init(su, 48000u) == ADSP_OK, "gm_u init");
  CHECK(adsp_gm_f_prefault(sf) == ADSP_OK, "gm_f prefault");
  CHECK(adsp_gm_f_position(sf, NULL) == ADSP_ERR_ARG, "pos null");
  CHECK(adsp_gm_f_position(sf, (uint32_t *)((uint8_t *)&pos + 1)) == ADSP_ERR_ARG, "pos misalign");
  CHECK(adsp_gm_f_position(sf, &pos) == ADSP_OK && pos == 0u, "pos == 0");

  /* frames = 0 succeeds without touching NULL buffers; frames > max_frames bumps rejected_calls. */
  CHECK(adsp_gm_f_process(sf, NULL, NULL, 0u) == ADSP_OK, "frames=0 planar");
  CHECK(adsp_gm_f_process_interleaved(sf, NULL, NULL, 0u) == ADSP_OK, "frames=0 interleaved");
  float sent[2] = {bits_f32(0x12345678u), bits_f32(0x23456789u)};
  float *sout[2] = {&sent[0], &sent[1]};
  CHECK(adsp_gm_f_process(sf, NULL, sout, 129u) == ADSP_ERR_ARG, "frames > max");
  CHECK(f32_bits(sent[0]) == 0x12345678u, "rejected process leaves out untouched");
  CHECK(rd_i64(sf, GM_F_OFF_STATS) == 1, "rejected_calls == 1");
  CHECK(adsp_gm_f_process(sf, NULL, sout, 1u) == ADSP_ERR_ARG, "null in rejected");
  CHECK(rd_i64(sf, GM_F_OFF_STATS) == 2, "rejected_calls == 2");

  /* Section 7.1 FMA midpoint vector + NaN canonicalization + negative zero + subnormal under hostile MXCSR! */
  CHECK(adsp_gm_f_param_set(sf, 0u, 1.5) == ADSP_OK, "gm_f param 0");
  CHECK(adsp_gm_f_param_set(sf, 1u, 1.0) == ADSP_OK, "gm_f param 1");
  CHECK(adsp_gm_u_param_set(su, 0u, 1.5) == ADSP_OK, "gm_u param 0");
  CHECK(adsp_gm_u_param_set(su, 1u, 1.0) == ADSP_OK, "gm_u param 1");

  float in0[4] = {bits_f32(0x3F800001u), bits_f32(0x7FA12345u), bits_f32(0x80000000u), bits_f32(0x00000001u)};
  float in1[4] = {0.25f, -0.5f, 1.0f, -2.0f};
  float in2[4] = {bits_f32(0x80000001u), 0.0f, bits_f32(0x80000000u), 0.0f};
  float in3[4] = {0.5f, 0.25f, -0.75f, 1.25f};
  const float *ins[4] = {in0, in1, in2, in3};
  float of0[4] = {0}, of1[4] = {0}, ou0[4] = {0}, ou1[4] = {0};
  float *outf[2] = {of0, of1};
  float *outu[2] = {ou0, ou1};

  CHECK(run_hostile_gm_f(sf, ins, outf, 4u) == ADSP_OK, "gm_f hostile process");
  CHECK(adsp_gm_u_process(su, ins, outu, 4u) == ADSP_OK, "gm_u process");
  CHECK(f32_bits(of0[0]) == 0x3FC00001u, "gm_f FMA midpoint 0x3fc00001");
  CHECK(f32_bits(ou0[0]) == 0x3FC00002u, "gm_u unfused midpoint 0x3fc00002");
  CHECK(f32_bits(of0[1]) == 0x7FC00000u, "gm_f NaN canon");
  CHECK(f32_bits(of0[2]) == 0x80000000u, "gm_f signed -0.0");
  CHECK(f32_bits(of0[3]) == 0x00000002u, "gm_f subnormal preserved under hostile FTZ/DAZ");

  /* Verify interleaved and in-place produce bit-exact results to planar. */
  uint8_t *sf2 = (uint8_t *)alloc_slab(adsp_gm_f_slab_align(), adsp_gm_f_slab_bytes());
  uint8_t *sf3 = (uint8_t *)alloc_slab(adsp_gm_f_slab_align(), adsp_gm_f_slab_bytes());
  CHECK(adsp_gm_f_init(sf2, 48000u) == ADSP_OK && adsp_gm_f_init(sf3, 48000u) == ADSP_OK, "init sf2/sf3");
  CHECK(adsp_gm_f_param_set(sf2, 0u, 1.5) == ADSP_OK && adsp_gm_f_param_set(sf2, 1u, 1.0) == ADSP_OK, "p sf2");
  CHECK(adsp_gm_f_param_set(sf3, 0u, 1.5) == ADSP_OK && adsp_gm_f_param_set(sf3, 1u, 1.0) == ADSP_OK, "p sf3");
  float inter_in[16], inter_out[8];
  for (uint32_t f = 0; f < 4; f++) {
    inter_in[f * 4 + 0] = in0[f];
    inter_in[f * 4 + 1] = in1[f];
    inter_in[f * 4 + 2] = in2[f];
    inter_in[f * 4 + 3] = in3[f];
  }
  CHECK(adsp_gm_f_process_interleaved(sf2, inter_in, inter_out, 4u) == ADSP_OK, "interleaved");
  for (uint32_t f = 0; f < 4; f++) {
    CHECK(f32_bits(inter_out[f * 2 + 0]) == f32_bits(of0[f]), "interleaved ch0 == planar");
    CHECK(f32_bits(inter_out[f * 2 + 1]) == f32_bits(of1[f]), "interleaved ch1 == planar");
  }
  float ip0[4], ip1[4];
  memcpy(ip0, in0, sizeof(ip0));
  memcpy(ip1, in1, sizeof(ip1));
  const float *ip_in[4] = {ip0, ip1, in2, in3};
  float *ip_out[2] = {ip0, ip1};
  CHECK(adsp_gm_f_process(sf3, ip_in, ip_out, 4u) == ADSP_OK, "in-place");
  for (uint32_t f = 0; f < 4; f++) {
    CHECK(f32_bits(ip0[f]) == f32_bits(of0[f]), "in-place ch0 == planar");
    CHECK(f32_bits(ip1[f]) == f32_bits(of1[f]), "in-place ch1 == planar");
  }

  printf("GM_F");
  for (uint32_t f = 0; f < 4; f++) printf(" %08x %08x", f32_bits(of0[f]), f32_bits(of1[f]));
  printf("\nGM_U");
  for (uint32_t f = 0; f < 4; f++) printf(" %08x %08x", f32_bits(ou0[f]), f32_bits(ou1[f]));
  printf("\n");

  free(sf);
  free(su);
  free(sf2);
  free(sf3);
  return 0;
}

static void dump_ops_state(const char *tag, const uint8_t *sl, const float *o0, const float *o1, uint32_t n) {
  printf("%s_OUT", tag);
  for (uint32_t i = 0; i < n; i++) printf(" %08x %08x", f32_bits(o0[i]), f32_bits(o1[i]));
  printf("\n%s_PERSIST", tag);
  for (uint32_t i = 0; i < 4; i++) printf(" %08x", canon32_bits(rd_f32(sl, OPS_OFF_ST_F32 + i * 4u)));
  for (uint32_t i = 0; i < 2; i++) printf(" %016llx", (unsigned long long)canon64_bits(rd_f64(sl, OPS_OFF_ST_F64 + i * 8u)));
  for (uint32_t i = 0; i < 4; i++) printf(" %08x", (uint32_t)rd_i32(sl, OPS_OFF_ST_I32 + i * 4u));
  for (uint32_t i = 0; i < 2; i++) printf(" %016llx", (unsigned long long)(uint64_t)rd_i64(sl, OPS_OFF_ST_I64 + i * 8u));
  for (uint32_t i = 0; i < 8; i++) printf(" %04x", (unsigned)(uint16_t)rd_i16(sl, OPS_OFF_ST_I16 + i * 2u));
  for (uint32_t i = 0; i < 4; i++) printf(" %08x", canon32_bits(rd_f32(sl, OPS_OFF_DL + i * 4u)));
  printf(" %08x", canon32_bits(rd_f32(sl, OPS_OFF_BLK_SUM)));
  printf(" %08x", (uint32_t)rd_i32(sl, OPS_OFF_CTL_CNT));
  for (uint32_t i = 0; i < 2; i++) printf(" %08x", canon32_bits(rd_f32(sl, OPS_OFF_PR + i * 4u)));
  printf(" %016llx", (unsigned long long)canon64_bits(rd_f64(sl, OPS_OFF_PR64)));
  for (uint32_t i = 0; i < 6; i++) printf(" %08x", canon32_bits(rd_f32(sl, OPS_OFF_TB + i * 4u)));
  for (uint32_t i = 0; i < 5; i++) printf(" %08x", canon32_bits(rd_f32(sl, OPS_OFF_BA + i * 4u)));
  for (uint32_t i = 0; i < 5; i++) printf(" %08x", canon32_bits(rd_f32(sl, OPS_OFF_BS + i * 4u)));
  for (uint32_t i = 0; i < 5; i++) printf(" %016llx", (unsigned long long)(uint64_t)rd_i64(sl, OPS_OFF_STATS + i * 8u));
  for (uint32_t i = 0; i < OPS_SCHED_CNT; i++) printf(" %08x", (uint32_t)rd_i32(sl, OPS_OFF_SCHED + i * 4u));
  printf(" %08x %08x %08x\n", rd_u32(sl, 128u), rd_u32(sl, 256u), rd_u32(sl, 260u));
}

static int setup_ops_scenario(uint8_t *sl) {
  CHECK(adsp_ops_init(sl, 48000u) == ADSP_OK, "ops init");
  CHECK(adsp_ops_prefault(sl) == ADSP_OK, "ops prefault");

  /* Table set (length 4 + mirror 2). */
  float td[4] = {0.25f, 0.5f, 0.75f, 1.0f};
  CHECK(adsp_ops_table_set(sl, 0u, td, 3u) == ADSP_ERR_ARG, "table bad n");
  CHECK(adsp_ops_table_set(sl, 0u, td, 4u) == ADSP_OK, "table ok");

  /* Bank set: reject FLT_MAX and unstable triangle without mutating slab, then install valid bank. */
  double bad_mag[5] = {(double)FLT_MAX, 0.0, 0.0, 0.0, 0.0};
  double bad_tri[5] = {1.0, 0.0, 0.0, 1.8, 0.5};
  double good_bk[5] = {0.5, 0.25, -0.125, 0.1, -0.2};
  CHECK(adsp_ops_bank_set(sl, 0u, bad_mag, 5u) == ADSP_ERR_UNSTABLE, "bank FLT_MAX");
  CHECK(adsp_ops_bank_set(sl, 0u, bad_tri, 5u) == ADSP_ERR_UNSTABLE, "bank unstable");
  CHECK(adsp_ops_bank_set(sl, 0u, good_bk, 5u) == ADSP_OK, "bank ok");

  /* Seed prod/cons/pos to 0xFFFFFFFD to test 32-bit wraparound across the 12-frame run! */
  wr_u32(sl, 128u, 0xFFFFFFFDu);
  wr_u32(sl, 256u, 0xFFFFFFFDu);
  wr_u32(sl, 260u, 0xFFFFFFFDu);

  /* Malformed batches refused atomically by ring_push_n. */
  struct adsp_event bad_ev = {ADSP_EV_PARAM, ADSP_EV_FLAG_GROUP_MEMBER, 0u, 0xFFFFFFFDu, 0u, 1.0};
  CHECK(adsp_ops_ring_push_n(sl, &bad_ev, 1u) == ADSP_ERR_MALFORMED, "push stray member");

  /* Valid batch 1: param_group at when = 0xFFFFFFFF (frame 2) setting param 0 = 1.5 and param 2 (f64) = 0.25. */
  struct adsp_event b1[3] = {
      {ADSP_EV_PARAM_GROUP, ADSP_EV_FLAG_GROUP_HEAD, 0u, 0xFFFFFFFFu, 3u, 0.0},
      {ADSP_EV_PARAM, ADSP_EV_FLAG_GROUP_MEMBER, 0u, 0xFFFFFFFFu, 0u, 1.5},
      {ADSP_EV_PARAM, ADSP_EV_FLAG_GROUP_MEMBER, 2u, 0xFFFFFFFFu, 0u, 0.25},
  };
  CHECK(adsp_ops_ring_push_n(sl, b1, 3u) == ADSP_OK, "push b1");

  /* Valid batch 2: unstable bank group at when = 0x00000003 (frame 6) -> rejected in drain, counts STAT_REJECTED_BANKS! */
  struct adsp_event b2[6] = {
      {ADSP_EV_BANK, ADSP_EV_FLAG_GROUP_HEAD, 0u, 3u, 6u, 0.0},
      {ADSP_EV_BANK_COEF, ADSP_EV_FLAG_GROUP_MEMBER, 0u, 3u, 0u, 1.0},
      {ADSP_EV_BANK_COEF, ADSP_EV_FLAG_GROUP_MEMBER, 1u, 3u, 0u, 0.0},
      {ADSP_EV_BANK_COEF, ADSP_EV_FLAG_GROUP_MEMBER, 2u, 3u, 0u, 0.0},
      {ADSP_EV_BANK_COEF, ADSP_EV_FLAG_GROUP_MEMBER, 3u, 3u, 0u, 0.0},
      {ADSP_EV_BANK_COEF, ADSP_EV_FLAG_GROUP_MEMBER, 4u, 3u, 0u, 1.5},
  };
  CHECK(adsp_ops_ring_push_n(sl, b2, 6u) == ADSP_OK, "push b2");

  /* Valid batch 3: valid bank group at when = 0x00000006 (frame 9) installing b0 = 0.75. */
  struct adsp_event b3[6] = {
      {ADSP_EV_BANK, ADSP_EV_FLAG_GROUP_HEAD, 0u, 6u, 6u, 0.0},
      {ADSP_EV_BANK_COEF, ADSP_EV_FLAG_GROUP_MEMBER, 0u, 6u, 0u, 0.75},
      {ADSP_EV_BANK_COEF, ADSP_EV_FLAG_GROUP_MEMBER, 1u, 6u, 0u, 0.125},
      {ADSP_EV_BANK_COEF, ADSP_EV_FLAG_GROUP_MEMBER, 2u, 6u, 0u, -0.0625},
      {ADSP_EV_BANK_COEF, ADSP_EV_FLAG_GROUP_MEMBER, 3u, 6u, 0u, -0.1},
      {ADSP_EV_BANK_COEF, ADSP_EV_FLAG_GROUP_MEMBER, 4u, 6u, 0u, 0.2},
  };
  CHECK(adsp_ops_ring_push_n(sl, b3, 6u) == ADSP_OK, "push b3");
  return 0;
}

static int test_full_ops(void) {
  /* 12-frame input covering FMA midpoint, NaN, +Inf, -0.0, subnormals, normal waves. */
  float in0[12] = {
      bits_f32(0x3F800001u), bits_f32(0x7FA00001u), bits_f32(0x7F800000u), bits_f32(0x80000000u),
      bits_f32(0x00000001u), 0.5f, -1.25f, 2.0f, -0.75f, 0.125f, 3.5f, -0.25f};
  float in1[12] = {
      bits_f32(0x80000001u), 1.0f, -1.0f, bits_f32(0x80000000u),
      0.25f, -0.5f, 0.75f, -1.5f, 1.0f, -0.25f, 0.5f, 2.0f};
  const float *ins[2] = {in0, in1};

  uint8_t *s_whole = (uint8_t *)alloc_slab(adsp_ops_slab_align(), adsp_ops_slab_bytes());
  uint8_t *s_split = (uint8_t *)alloc_slab(adsp_ops_slab_align(), adsp_ops_slab_bytes());
  CHECK(s_whole != NULL && s_split != NULL, "alloc ops slabs");
  if (setup_ops_scenario(s_whole) != 0) return 1;
  if (setup_ops_scenario(s_split) != 0) return 1;

  float wo0[12] = {0}, wo1[12] = {0}, so0[12] = {0}, so1[12] = {0};
  float *wout[2] = {wo0, wo1};
  CHECK(adsp_ops_process(s_whole, ins, wout, 12u) == ADSP_OK, "ops whole 12");

  /* Split 5 + 7 across wraparound, events, block B=4, and control P=3. */
  const float *in_a[2] = {in0, in1};
  float *out_a[2] = {so0, so1};
  const float *in_b[2] = {in0 + 5, in1 + 5};
  float *out_b[2] = {so0 + 5, so1 + 5};
  CHECK(adsp_ops_process(s_split, in_a, out_a, 5u) == ADSP_OK, "ops split 5");
  CHECK(adsp_ops_process(s_split, in_b, out_b, 7u) == ADSP_OK, "ops split 7");

  for (uint32_t i = 0; i < 12; i++) {
    CHECK(f32_bits(wo0[i]) == f32_bits(so0[i]), "ops split ch0 == whole");
    CHECK(f32_bits(wo1[i]) == f32_bits(so1[i]), "ops split ch1 == whole");
  }
  uint32_t pos_w = 0u, pos_s = 0u;
  CHECK(adsp_ops_position(s_whole, &pos_w) == ADSP_OK && pos_w == 9u, "ops pos wrapped to 9");
  CHECK(adsp_ops_position(s_split, &pos_s) == ADSP_OK && pos_s == 9u, "ops split pos wrapped to 9");

  dump_ops_state("OPS", s_whole, wo0, wo1, 12u);

  free(s_whole);
  free(s_split);
  return 0;
}

int main(int argc, char **argv) {
  if (argc > 1 && strcmp(argv[1], "--valgrind") == 0) g_valgrind_mode = 1;
  printf("FMA_PROBE %d\n", adsp_x64_has_usable_fma());
  if (test_gain_mix() != 0) return 1;
  if (test_full_ops() != 0) return 1;
  return 0;
}
