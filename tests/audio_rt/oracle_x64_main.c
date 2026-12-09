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
#include "adsp_w1_gain_mix.h"
#include "adsp_w1_biquad8.h"
#include "adsp_w2_svf16.h"
#include "adsp_w1_delay.h"
#include "adsp_core_chain.h"
#include "adsp_xf_fb.h"
#include "ops_offsets.h"

static uint32_t f32_bits(float f) { uint32_t u = 0u; memcpy(&u, &f, 4u); return u; }
static float bits_f32(uint32_t u) { float f = 0.0f; memcpy(&f, &u, 4u); return f; }
static uint32_t canon32_bits(float f) { return (f == f) ? f32_bits(f) : 0x7FC00000u; }
static uint64_t canon64_bits(double d) {
  if (d != d) return 0x7FF8000000000000ull;
  uint64_t u = 0ull; memcpy(&u, &d, 8u); return u;
}
static uint32_t rd_u32(const uint8_t *p, size_t o) { uint32_t v = 0u; memcpy(&v, p + o, 4u); return v; }
static int32_t rd_i32(const uint8_t *p, size_t o) { int32_t v = 0; memcpy(&v, p + o, 4u); return v; }
static int16_t rd_i16(const uint8_t *p, size_t o) { int16_t v = 0; memcpy(&v, p + o, 2u); return v; }
static int64_t rd_i64(const uint8_t *p, size_t o) { int64_t v = 0; memcpy(&v, p + o, 8u); return v; }
static float rd_f32(const uint8_t *p, size_t o) { float v = 0.0f; memcpy(&v, p + o, 4u); return v; }
static double rd_f64(const uint8_t *p, size_t o) { double v = 0.0; memcpy(&v, p + o, 8u); return v; }
static void wr_u16(uint8_t *p, size_t o, uint16_t v) { memcpy(p + o, &v, 2u); }
static void wr_u32(uint8_t *p, size_t o, uint32_t v) { memcpy(p + o, &v, 4u); }
static void wr_f64(uint8_t *p, size_t o, double v) { memcpy(p + o, &v, 8u); }

static void *alloc_slab(uint32_t align, uint32_t bytes) {
  void *p = aligned_alloc(align, bytes);
  if (p == NULL) return NULL;
  memset(p, 0xA5, bytes);
  return p;
}

#define CHECK(cond, msg)                                  \
  do {                                                    \
    if (!(cond)) {                                        \
      fprintf(stderr, "ORACLE_FAIL: %s\n", (msg));        \
      return 1;                                           \
    }                                                     \
  } while (0)

static int g_valgrind_mode = 0;

/* Run a wrapped call under hostile MXCSR (FTZ | RTZ | DAZ | sticky IE+PE) and assert exact restore. */
#define HOSTILE_X64_CALL(out_rc, call_expr, err_label)                                                   \
  do {                                                                                                   \
    if (g_valgrind_mode) {                                                                               \
      (out_rc) = (call_expr);                                                                            \
    } else {                                                                                             \
      uint32_t _orig = adsp_x64_get_mxcsr();                                                             \
      uint32_t _hostile = 0xFFC0u | 0x0021u;                                                             \
      adsp_x64_set_mxcsr(_hostile);                                                                      \
      uint32_t _saved = adsp_x64_fp_enter();                                                             \
      (out_rc) = (call_expr);                                                                            \
      adsp_x64_fp_leave(_saved);                                                                         \
      uint32_t _after = adsp_x64_get_mxcsr();                                                            \
      adsp_x64_set_mxcsr(_orig);                                                                         \
      CHECK((_after & ADSP_X64_MXCSR_CTRL_MASK) == (_hostile & ADSP_X64_MXCSR_CTRL_MASK), err_label);    \
      CHECK((_after & ADSP_X64_MXCSR_STICKY_MASK) == (_hostile & ADSP_X64_MXCSR_STICKY_MASK), err_label);\
    }                                                                                                    \
  } while (0)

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

  uint32_t ssz = adsp_gm_f_slab_bytes();
  uint8_t *sf = (uint8_t *)alloc_slab(adsp_gm_f_slab_align(), ssz);
  uint8_t *snap = (uint8_t *)malloc(ssz);
  uint8_t *su = (uint8_t *)alloc_slab(adsp_gm_u_slab_align(), adsp_gm_u_slab_bytes());
  CHECK(sf != NULL && snap != NULL && su != NULL, "alloc slabs");

  uint32_t pos = 99u;
  int32_t rc = 0;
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
  uint8_t mis_buf[8];
  uintptr_t mis_addr = (uintptr_t)mis_buf + 1u;
  CHECK(adsp_gm_f_position(sf, (uint32_t *)mis_addr) == ADSP_ERR_ARG, "pos misalign");
  CHECK(adsp_gm_f_position(sf, &pos) == ADSP_OK && pos == 0u, "pos == 0");

  /* Byte-snapshot invariance across rejected re-init, rejected param_set, and rejected ring_push_n under hostile MXCSR. */
  memcpy(snap, sf, ssz);
  HOSTILE_X64_CALL(rc, adsp_gm_f_init(sf, 12345u), "hostile bad re-init");
  CHECK(rc == ADSP_ERR_ARG && memcmp(snap, sf, ssz) == 0, "bad re-init writes nothing");
  HOSTILE_X64_CALL(rc, adsp_gm_f_param_set(sf, 99u, 1.0), "hostile bad param_set");
  CHECK(rc == ADSP_ERR_ARG && memcmp(snap, sf, ssz) == 0, "bad param_set writes nothing");
  struct adsp_event bad_ev = {ADSP_EV_PARAM, ADSP_EV_FLAG_GROUP_MEMBER, 0u, 0u, 0u, 1.0};
  HOSTILE_X64_CALL(rc, adsp_gm_f_ring_push_n(sf, &bad_ev, 1u), "hostile bad ring_push_n");
  CHECK(rc == ADSP_ERR_MALFORMED && memcmp(snap, sf, ssz) == 0, "bad ring_push_n writes nothing");

  /* frames = 0 succeeds without touching NULL buffers; frames > max_frames bumps rejected_calls under hostile MXCSR. */
  CHECK(adsp_gm_f_process(sf, NULL, NULL, 0u) == ADSP_OK, "frames=0 planar");
  CHECK(adsp_gm_f_process_interleaved(sf, NULL, NULL, 0u) == ADSP_OK, "frames=0 interleaved");
  float sent[2] = {bits_f32(0x12345678u), bits_f32(0x23456789u)};
  float *sout[2] = {&sent[0], &sent[1]};
  HOSTILE_X64_CALL(rc, adsp_gm_f_process(sf, NULL, sout, 129u), "hostile rejected process");
  CHECK(rc == ADSP_ERR_ARG, "frames > max");
  CHECK(f32_bits(sent[0]) == 0x12345678u, "rejected process leaves out untouched");
  CHECK(rd_i64(sf, GM_F_OFF_STATS) == 1, "rejected_calls == 1");
  CHECK(adsp_gm_f_process(sf, NULL, sout, 1u) == ADSP_ERR_ARG, "null in rejected");
  CHECK(rd_i64(sf, GM_F_OFF_STATS) == 2, "rejected_calls == 2");

  /* Section 7.1 FMA midpoint + NaN canon + -0.0 + subnormal under hostile MXCSR! */
  HOSTILE_X64_CALL(rc, adsp_gm_f_param_set(sf, 0u, 1.5), "hostile param_set 0");
  CHECK(rc == ADSP_OK, "gm_f param 0");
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

  HOSTILE_X64_CALL(rc, adsp_gm_f_process(sf, ins, outf, 4u), "hostile gm_f process");
  CHECK(rc == ADSP_OK, "gm_f hostile process");
  CHECK(adsp_gm_u_process(su, ins, outu, 4u) == ADSP_OK, "gm_u process");
  CHECK(f32_bits(of0[0]) == 0x3FC00001u, "gm_f FMA midpoint 0x3fc00001");
  CHECK(f32_bits(ou0[0]) == 0x3FC00002u, "gm_u unfused midpoint 0x3fc00002");
  CHECK(f32_bits(of0[1]) == 0x7FC00000u, "gm_f NaN canon");
  CHECK(f32_bits(of0[2]) == 0x80000000u, "gm_f signed -0.0");
  CHECK(f32_bits(of0[3]) == 0x00000002u, "gm_f subnormal preserved under hostile FTZ/DAZ");

  /* Verify interleaved and in-place produce bit-exact results to planar. */
  uint8_t *sf2 = (uint8_t *)alloc_slab(adsp_gm_f_slab_align(), ssz);
  uint8_t *sf3 = (uint8_t *)alloc_slab(adsp_gm_f_slab_align(), ssz);
  CHECK(adsp_gm_f_init(sf2, 48000u) == ADSP_OK && adsp_gm_f_init(sf3, 48000u) == ADSP_OK, "init sf2/sf3");
  CHECK(adsp_gm_f_param_set(sf2, 0u, 1.5) == ADSP_OK && adsp_gm_f_param_set(sf2, 1u, 1.0) == ADSP_OK, "p sf2");
  CHECK(adsp_gm_f_param_set(sf3, 0u, 1.5) == ADSP_OK && adsp_gm_f_param_set(sf3, 1u, 1.0) == ADSP_OK, "p sf3");
  float inter_in[16], inter_out[8];
  for (uint32_t f = 0; f < 4; f++) {
    inter_in[f * 4 + 0] = in0[f]; inter_in[f * 4 + 1] = in1[f];
    inter_in[f * 4 + 2] = in2[f]; inter_in[f * 4 + 3] = in3[f];
  }
  CHECK(adsp_gm_f_process_interleaved(sf2, inter_in, inter_out, 4u) == ADSP_OK, "interleaved");
  for (uint32_t f = 0; f < 4; f++) {
    CHECK(f32_bits(inter_out[f * 2 + 0]) == f32_bits(of0[f]), "interleaved ch0 == planar");
    CHECK(f32_bits(inter_out[f * 2 + 1]) == f32_bits(of1[f]), "interleaved ch1 == planar");
  }
  float ip0[4], ip1[4];
  memcpy(ip0, in0, sizeof(ip0)); memcpy(ip1, in1, sizeof(ip1));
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

  free(sf); free(snap); free(su); free(sf2); free(sf3);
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
  for (uint32_t i = 0; i < 5; i++) printf(" %08x", canon32_bits(rd_f32(sl, OPS_OFF_BT + i * 4u)));
  for (uint32_t i = 0; i < 5; i++) printf(" %08x", canon32_bits(rd_f32(sl, OPS_OFF_BP + i * 4u)));
  for (uint32_t i = 0; i < 5; i++) printf(" %08x", canon32_bits(rd_f32(sl, OPS_OFF_BS + i * 4u)));
  for (uint32_t i = 0; i < 4; i++) printf(" %08x", canon32_bits(rd_f32(sl, OPS_OFF_BLK0 + i * 4u)));
  for (uint32_t i = 0; i < 5; i++) printf(" %016llx", (unsigned long long)(uint64_t)rd_i64(sl, OPS_OFF_STATS + i * 8u));
  for (uint32_t i = 0; i < OPS_SCHED_CNT; i++) printf(" %08x", (uint32_t)rd_i32(sl, OPS_OFF_SCHED + i * 4u));
  printf(" %08x %08x %08x\n", rd_u32(sl, 128u), rd_u32(sl, 256u), rd_u32(sl, 260u));
}

static int compare_persist(const uint8_t *a, const uint8_t *b) {
  for (uint32_t i = 0; i < 4; i++) CHECK(canon32_bits(rd_f32(a, OPS_OFF_ST_F32 + i * 4u)) == canon32_bits(rd_f32(b, OPS_OFF_ST_F32 + i * 4u)), "split st_f32");
  for (uint32_t i = 0; i < 2; i++) CHECK(canon64_bits(rd_f64(a, OPS_OFF_ST_F64 + i * 8u)) == canon64_bits(rd_f64(b, OPS_OFF_ST_F64 + i * 8u)), "split st_f64");
  for (uint32_t i = 0; i < 4; i++) CHECK(rd_i32(a, OPS_OFF_ST_I32 + i * 4u) == rd_i32(b, OPS_OFF_ST_I32 + i * 4u), "split st_i32");
  for (uint32_t i = 0; i < 2; i++) CHECK(rd_i64(a, OPS_OFF_ST_I64 + i * 8u) == rd_i64(b, OPS_OFF_ST_I64 + i * 8u), "split st_i64");
  for (uint32_t i = 0; i < 8; i++) CHECK(rd_i16(a, OPS_OFF_ST_I16 + i * 2u) == rd_i16(b, OPS_OFF_ST_I16 + i * 2u), "split st_i16");
  for (uint32_t i = 0; i < 4; i++) CHECK(canon32_bits(rd_f32(a, OPS_OFF_DL + i * 4u)) == canon32_bits(rd_f32(b, OPS_OFF_DL + i * 4u)), "split dl");
  CHECK(canon32_bits(rd_f32(a, OPS_OFF_BLK_SUM)) == canon32_bits(rd_f32(b, OPS_OFF_BLK_SUM)), "split blk_sum");
  CHECK(rd_i32(a, OPS_OFF_CTL_CNT) == rd_i32(b, OPS_OFF_CTL_CNT), "split ctl_cnt");
  for (uint32_t i = 0; i < 5; i++) CHECK(canon32_bits(rd_f32(a, OPS_OFF_BA + i * 4u)) == canon32_bits(rd_f32(b, OPS_OFF_BA + i * 4u)), "split ba");
  for (uint32_t i = 0; i < 4; i++) CHECK(canon32_bits(rd_f32(a, OPS_OFF_BLK0 + i * 4u)) == canon32_bits(rd_f32(b, OPS_OFF_BLK0 + i * 4u)), "split blk0");
  for (uint32_t i = 0; i < OPS_SCHED_CNT; i++) CHECK(rd_i32(a, OPS_OFF_SCHED + i * 4u) == rd_i32(b, OPS_OFF_SCHED + i * 4u), "split sched");
  CHECK(rd_u32(a, 260u) == rd_u32(b, 260u), "split pos");
  return 0;
}

static int setup_ops_common(uint8_t *sl, uint8_t *snap, uint32_t ssz) {
  int32_t rc = 0;
  CHECK(adsp_ops_init(sl, 48000u) == ADSP_OK, "ops init");
  CHECK(adsp_ops_prefault(sl) == ADSP_OK, "ops prefault");

  /* Table 0 (len 4 + mirror 2) and Table 1 (len 256 + mirror 4). */
  float td[4] = {0.25f, 0.5f, 0.75f, 1.0f};
  memcpy(snap, sl, ssz);
  CHECK(adsp_ops_table_set(sl, 0u, td, 3u) == ADSP_ERR_ARG && memcmp(snap, sl, ssz) == 0, "table bad n no write");
  CHECK(adsp_ops_table_set(sl, 0u, td, 4u) == ADSP_OK, "table 0 ok");
  float t256[256];
  for (uint32_t i = 0; i < 256u; i++) t256[i] = (float)i * 0.00390625f;
  CHECK(adsp_ops_table_set(sl, 1u, t256, 256u) == ADSP_OK, "table 256 ok");

  /* Bank set under hostile MXCSR: reject FLT_MAX and unstable without modifying slab, then accept valid. */
  double bad_mag[5] = {(double)FLT_MAX, 0.0, 0.0, 0.0, 0.0};
  double bad_tri[5] = {1.0, 0.0, 0.0, 1.8, 0.5};
  double good_bk[5] = {0.5, 0.25, -0.125, 0.1, -0.2};
  memcpy(snap, sl, ssz);
  HOSTILE_X64_CALL(rc, adsp_ops_bank_set(sl, 0u, bad_mag, 5u), "hostile bad bank_set");
  CHECK(rc == ADSP_ERR_UNSTABLE && memcmp(snap, sl, ssz) == 0, "bank FLT_MAX no write");
  CHECK(adsp_ops_bank_set(sl, 0u, bad_tri, 5u) == ADSP_ERR_UNSTABLE && memcmp(snap, sl, ssz) == 0, "bank unstable no write");
  HOSTILE_X64_CALL(rc, adsp_ops_bank_set(sl, 0u, good_bk, 5u), "hostile valid bank_set");
  CHECK(rc == ADSP_OK, "bank ok");
  return 0;
}

static int test_full_ops(void) {
  uint32_t ssz = adsp_ops_slab_bytes();
  uint8_t *s_main = (uint8_t *)alloc_slab(adsp_ops_slab_align(), ssz);
  uint8_t *s_full = (uint8_t *)alloc_slab(adsp_ops_slab_align(), ssz);
  uint8_t *s_whole = (uint8_t *)alloc_slab(adsp_ops_slab_align(), ssz);
  uint8_t *s_split = (uint8_t *)alloc_slab(adsp_ops_slab_align(), ssz);
  uint8_t *snap = (uint8_t *)malloc(ssz);
  CHECK(s_main && s_full && s_whole && s_split && snap, "alloc ops slabs");

  /* 1. Test ADSP_ERR_FULL on a full 32-slot ring with byte-snapshot invariance. */
  CHECK(adsp_ops_init(s_full, 48000u) == ADSP_OK, "full init");
  for (uint32_t i = 0; i < 32u; i++) {
    struct adsp_event e = {ADSP_EV_PARAM, ADSP_EV_FLAG_SINGLE, 0u, i, 0u, 1.0};
    CHECK(adsp_ops_ring_push_n(s_full, &e, 1u) == ADSP_OK, "fill ring");
  }
  memcpy(snap, s_full, ssz);
  struct adsp_event extra = {ADSP_EV_PARAM, ADSP_EV_FLAG_SINGLE, 0u, 32u, 0u, 1.0};
  CHECK(adsp_ops_ring_push_n(s_full, &extra, 1u) == ADSP_ERR_FULL && memcmp(snap, s_full, ssz) == 0, "ring full no write");

  /* 2. Full 2-call drain & wraparound differential scenario (12 frames + 4 frames = 16 frames). */
  if (setup_ops_common(s_main, snap, ssz) != 0) return 1;
  wr_u32(s_main, 128u, 0xFFFFFFFDu);
  wr_u32(s_main, 256u, 0xFFFFFFFDu);
  wr_u32(s_main, 260u, 0xFFFFFFFDu);

  /* Batch 1 (4 slots): single EV_PARAM at when=0xFFFFFFFE (fr 1) + PARAM_GROUP (sz 3) at when=0xFFFFFFFF (fr 2). */
  struct adsp_event b1[4] = {
      {ADSP_EV_PARAM, ADSP_EV_FLAG_SINGLE, 1u, 0xFFFFFFFEu, 0u, 0.5},
      {ADSP_EV_PARAM_GROUP, ADSP_EV_FLAG_GROUP_HEAD, 0u, 0xFFFFFFFFu, 3u, 0.0},
      {ADSP_EV_PARAM, ADSP_EV_FLAG_GROUP_MEMBER, 0u, 0xFFFFFFFFu, 0u, 1.5},
      {ADSP_EV_PARAM, ADSP_EV_FLAG_GROUP_MEMBER, 2u, 0xFFFFFFFFu, 0u, 0.25},
  };
  CHECK(adsp_ops_ring_push_n(s_main, b1, 4u) == ADSP_OK, "push b1");

  /* Poke 1 corrupt slot directly into ring (tests drain malformed-slot skipping -> STAT_MALFORMED_EVENTS = 1). */
  uint32_t cur_p = rd_u32(s_main, 128u);
  size_t cslot = (size_t)OPS_OFF_RING + (size_t)(cur_p & 31u) * 24u;
  wr_u16(s_main, cslot, 99u); wr_u16(s_main, cslot + 2u, 9u); wr_u32(s_main, cslot + 4u, 0u);
  wr_u32(s_main, cslot + 8u, 0u); wr_u32(s_main, cslot + 12u, 0u); wr_f64(s_main, cslot + 16u, 0.0);
  wr_u32(s_main, 128u, (uint32_t)(cur_p + 1u));

  /* Batch 2 (6 slots): LATE unstable BANK group at when=0xFFFFFFFC (delta=-1 -> late! rejected -> STAT_REJECTED_BANKS=1). */
  struct adsp_event b2[6] = {
      {ADSP_EV_BANK, ADSP_EV_FLAG_GROUP_HEAD, 0u, 0xFFFFFFFCu, 6u, 0.0},
      {ADSP_EV_BANK_COEF, ADSP_EV_FLAG_GROUP_MEMBER, 0u, 0xFFFFFFFCu, 0u, 1.0},
      {ADSP_EV_BANK_COEF, ADSP_EV_FLAG_GROUP_MEMBER, 1u, 0xFFFFFFFCu, 0u, 0.0},
      {ADSP_EV_BANK_COEF, ADSP_EV_FLAG_GROUP_MEMBER, 2u, 0xFFFFFFFCu, 0u, 0.0},
      {ADSP_EV_BANK_COEF, ADSP_EV_FLAG_GROUP_MEMBER, 3u, 0xFFFFFFFCu, 0u, 0.0},
      {ADSP_EV_BANK_COEF, ADSP_EV_FLAG_GROUP_MEMBER, 4u, 0xFFFFFFFCu, 0u, 1.5},
  };
  CHECK(adsp_ops_ring_push_n(s_main, b2, 6u) == ADSP_OK, "push b2");

  /* Batch 3 (6 slots): valid BANK group at when=6 (total 17 slots > E=16, so call 1 hits noFit; call 2 applies!). */
  struct adsp_event b3[6] = {
      {ADSP_EV_BANK, ADSP_EV_FLAG_GROUP_HEAD, 0u, 6u, 6u, 0.0},
      {ADSP_EV_BANK_COEF, ADSP_EV_FLAG_GROUP_MEMBER, 0u, 6u, 0u, 0.75},
      {ADSP_EV_BANK_COEF, ADSP_EV_FLAG_GROUP_MEMBER, 1u, 6u, 0u, 0.125},
      {ADSP_EV_BANK_COEF, ADSP_EV_FLAG_GROUP_MEMBER, 2u, 6u, 0u, -0.0625},
      {ADSP_EV_BANK_COEF, ADSP_EV_FLAG_GROUP_MEMBER, 3u, 6u, 0u, -0.1},
      {ADSP_EV_BANK_COEF, ADSP_EV_FLAG_GROUP_MEMBER, 4u, 6u, 0u, 0.2},
  };
  CHECK(adsp_ops_ring_push_n(s_main, b3, 6u) == ADSP_OK, "push b3");

  float in0[16] = {
      bits_f32(0x3F800001u), bits_f32(0x7FA00001u), bits_f32(0x7F800000u), bits_f32(0x80000000u),
      bits_f32(0x00000001u), 0.5f, -1.25f, 2.0f, -0.75f, 0.125f, 3.5f, -0.25f,
      1.0f, -0.5f, 0.25f, -0.125f};
  float in1[16] = {
      bits_f32(0x80000001u), 1.0f, -1.0f, bits_f32(0x80000000u),
      0.25f, -0.5f, 0.75f, -1.5f, 1.0f, -0.25f, 0.5f, 2.0f,
      -0.25f, 0.75f, -1.0f, 0.5f};
  float mo0[16] = {0}, mo1[16] = {0};
  const float *m_in1[2] = {in0, in1};
  float *m_out1[2] = {mo0, mo1};
  const float *m_in2[2] = {in0 + 12, in1 + 12};
  float *m_out2[2] = {mo0 + 12, mo1 + 12};
  CHECK(adsp_ops_process(s_main, m_in1, m_out1, 12u) == ADSP_OK, "ops main call 1");
  CHECK(adsp_ops_process(s_main, m_in2, m_out2, 4u) == ADSP_OK, "ops main call 2");
  dump_ops_state("OPS", s_main, mo0, mo1, 16u);

  /* 3. Split invariance check (whole 12 vs 5 + 7 with on-time events within budget E=16): outputs AND full persist match! */
  if (setup_ops_common(s_whole, snap, ssz) != 0) return 1;
  if (setup_ops_common(s_split, snap, ssz) != 0) return 1;
  struct adsp_event sb1[3] = {
      {ADSP_EV_PARAM_GROUP, ADSP_EV_FLAG_GROUP_HEAD, 0u, 2u, 3u, 0.0},
      {ADSP_EV_PARAM, ADSP_EV_FLAG_GROUP_MEMBER, 0u, 2u, 0u, 1.25},
      {ADSP_EV_PARAM, ADSP_EV_FLAG_GROUP_MEMBER, 2u, 2u, 0u, 0.5},
  };
  struct adsp_event sb2[6] = {
      {ADSP_EV_BANK, ADSP_EV_FLAG_GROUP_HEAD, 0u, 8u, 6u, 0.0},
      {ADSP_EV_BANK_COEF, ADSP_EV_FLAG_GROUP_MEMBER, 0u, 8u, 0u, 0.75},
      {ADSP_EV_BANK_COEF, ADSP_EV_FLAG_GROUP_MEMBER, 1u, 8u, 0u, 0.125},
      {ADSP_EV_BANK_COEF, ADSP_EV_FLAG_GROUP_MEMBER, 2u, 8u, 0u, -0.0625},
      {ADSP_EV_BANK_COEF, ADSP_EV_FLAG_GROUP_MEMBER, 3u, 8u, 0u, -0.1},
      {ADSP_EV_BANK_COEF, ADSP_EV_FLAG_GROUP_MEMBER, 4u, 8u, 0u, 0.2},
  };
  CHECK(adsp_ops_ring_push_n(s_whole, sb1, 3u) == ADSP_OK && adsp_ops_ring_push_n(s_whole, sb2, 6u) == ADSP_OK, "w push");
  CHECK(adsp_ops_ring_push_n(s_split, sb1, 3u) == ADSP_OK && adsp_ops_ring_push_n(s_split, sb2, 6u) == ADSP_OK, "s push");
  float wo0[12] = {0}, wo1[12] = {0}, so0[12] = {0}, so1[12] = {0};
  const float *wi[2] = {in0, in1};
  float *wo[2] = {wo0, wo1};
  const float *si1[2] = {in0, in1}, *si2[2] = {in0 + 5, in1 + 5};
  float *so1_p[2] = {so0, so1}, *so2_p[2] = {so0 + 5, so1 + 5};
  CHECK(adsp_ops_process(s_whole, wi, wo, 12u) == ADSP_OK, "split whole 12");
  CHECK(adsp_ops_process(s_split, si1, so1_p, 5u) == ADSP_OK, "split part 5");
  CHECK(adsp_ops_process(s_split, si2, so2_p, 7u) == ADSP_OK, "split part 7");
  for (uint32_t i = 0; i < 12u; i++) {
    CHECK(f32_bits(wo0[i]) == f32_bits(so0[i]), "split ch0 == whole");
    CHECK(f32_bits(wo1[i]) == f32_bits(so1[i]), "split ch1 == whole");
  }
  if (compare_persist(s_whole, s_split) != 0) return 1;

  free(s_main); free(s_full); free(s_whole); free(s_split); free(snap);
  return 0;
}

static int test_w1_certified(void) {
  int32_t rc = 0;
  float s0[16] = {1.0f, bits_f32(0x7F800000u), bits_f32(0x7FA00001u), bits_f32(0x80000000u),
                  bits_f32(0x00000001u), 0.5f, -0.75f, 0.25f, 0.125f, -0.5f, 0.875f, -0.25f,
                  0.375f, -0.125f, 0.625f, -0.375f};
  float s1[16] = {-0.5f, 0.25f, 1.0f, -0.25f, 0.75f, -0.125f, 0.5f, -0.75f,
                  -0.25f, 0.625f, -0.375f, 0.125f, -0.5f, 0.25f, -0.125f, 0.5f};

  /* 1. adsp_w1_gain_mix (4 in -> 2 out) under hostile MXCSR */
  uint8_t *sgm = (uint8_t *)alloc_slab(adsp_w1_gain_mix_slab_align(), adsp_w1_gain_mix_slab_bytes());
  CHECK(sgm && adsp_w1_gain_mix_init(sgm, 48000u) == ADSP_OK, "w1_gm init");
  CHECK(adsp_w1_gain_mix_param_set(sgm, 0u, 1.25) == ADSP_OK && adsp_w1_gain_mix_param_set(sgm, 1u, 0.75) == ADSP_OK, "w1_gm p");
  const float *gm_in[4] = {s0, s1, s1, s0};
  float gm_o0[16] = {0}, gm_o1[16] = {0};
  float *gm_out[2] = {gm_o0, gm_o1};
  HOSTILE_X64_CALL(rc, adsp_w1_gain_mix_process(sgm, gm_in, gm_out, 16u), "w1_gm hostile");
  CHECK(rc == ADSP_OK, "w1_gm proc");
  printf("W1_GM");
  for (uint32_t i = 0; i < 16u; i++) printf(" %08x %08x", f32_bits(gm_o0[i]), f32_bits(gm_o1[i]));
  printf("\n");

  /* 2. adsp_w1_biquad8 (W1): live partial 5-coef bank group + FLT_MAX rejection + split (7+9) vs whole (16) */
  uint8_t *sbq = (uint8_t *)alloc_slab(adsp_w1_biquad8_slab_align(), adsp_w1_biquad8_slab_bytes());
  uint8_t *sbq_sp = (uint8_t *)alloc_slab(adsp_w1_biquad8_slab_align(), adsp_w1_biquad8_slab_bytes());
  CHECK(sbq && sbq_sp && adsp_w1_biquad8_init(sbq, 48000u) == ADSP_OK && adsp_w1_biquad8_init(sbq_sp, 48000u) == ADSP_OK, "w1_bq init");
  double bq_bad[40];
  for (uint32_t i = 0; i < 40u; i++) bq_bad[i] = 0.0;
  bq_bad[0] = (double)FLT_MAX;
  CHECK(adsp_w1_biquad8_bank_set(sbq, 0u, bq_bad, 40u) == ADSP_ERR_UNSTABLE, "w1_bq FLT_MAX");
  struct adsp_event bq_ev[6] = {
      {ADSP_EV_BANK, ADSP_EV_FLAG_GROUP_HEAD, 0u, 8u, 6u, 0.0},
      {ADSP_EV_BANK_COEF, ADSP_EV_FLAG_GROUP_MEMBER, 0u, 8u, 0u, 0.25},
      {ADSP_EV_BANK_COEF, ADSP_EV_FLAG_GROUP_MEMBER, 1u, 8u, 0u, 0.5},
      {ADSP_EV_BANK_COEF, ADSP_EV_FLAG_GROUP_MEMBER, 2u, 8u, 0u, 0.25},
      {ADSP_EV_BANK_COEF, ADSP_EV_FLAG_GROUP_MEMBER, 3u, 8u, 0u, 0.0},
      {ADSP_EV_BANK_COEF, ADSP_EV_FLAG_GROUP_MEMBER, 4u, 8u, 0u, 0.0},
  };
  CHECK(adsp_w1_biquad8_ring_push_n(sbq, bq_ev, 6u) == ADSP_OK && adsp_w1_biquad8_ring_push_n(sbq_sp, bq_ev, 6u) == ADSP_OK, "w1_bq push");
  const float *bq_in[2] = {s0, s1};
  float bq_o0[16] = {0}, bq_o1[16] = {0}, bqs_o0[16] = {0}, bqs_o1[16] = {0};
  float *bq_out[2] = {bq_o0, bq_o1};
  HOSTILE_X64_CALL(rc, adsp_w1_biquad8_process(sbq, bq_in, bq_out, 16u), "w1_bq hostile");
  CHECK(rc == ADSP_OK, "w1_bq proc");
  const float *bq_i1[2] = {s0, s1}, *bq_i2[2] = {s0 + 7, s1 + 7};
  float *bqs_1[2] = {bqs_o0, bqs_o1}, *bqs_2[2] = {bqs_o0 + 7, bqs_o1 + 7};
  CHECK(adsp_w1_biquad8_process(sbq_sp, bq_i1, bqs_1, 7u) == ADSP_OK && adsp_w1_biquad8_process(sbq_sp, bq_i2, bqs_2, 9u) == ADSP_OK, "w1_bq split");
  for (uint32_t i = 0; i < 16u; i++) {
    CHECK(f32_bits(bq_o0[i]) == f32_bits(bqs_o0[i]) && f32_bits(bq_o1[i]) == f32_bits(bqs_o1[i]), "w1_bq split == whole");
  }
  for (uint32_t i = 0; i < 32u; i++) CHECK(canon32_bits(rd_f32(sbq, W1_BQ_OFF_ST + i * 4u)) == canon32_bits(rd_f32(sbq_sp, W1_BQ_OFF_ST + i * 4u)), "w1_bq split state");
  printf("W1_BQ8");
  for (uint32_t i = 0; i < 16u; i++) printf(" %08x %08x", f32_bits(bq_o0[i]), f32_bits(bq_o1[i]));
  printf("\n");

  /* 2b. adsp_w1_biquad8 full 140-frame crossfade + 2-group pending coalescing + BOTH retirements +
   * exact-boundary split (68+60+12) + full persistent state match + mid-fade bank_set cancel! */
  {
    uint8_t *sxf = (uint8_t *)alloc_slab(adsp_w1_biquad8_slab_align(), adsp_w1_biquad8_slab_bytes());
    uint8_t *sxf_sp = (uint8_t *)alloc_slab(adsp_w1_biquad8_slab_align(), adsp_w1_biquad8_slab_bytes());
    uint8_t *sxf_cn = (uint8_t *)alloc_slab(adsp_w1_biquad8_slab_align(), adsp_w1_biquad8_slab_bytes());
    CHECK(sxf && sxf_sp && sxf_cn && adsp_w1_biquad8_init(sxf, 48000u) == ADSP_OK &&
          adsp_w1_biquad8_init(sxf_sp, 48000u) == ADSP_OK && adsp_w1_biquad8_init(sxf_cn, 48000u) == ADSP_OK, "w1_bq_xf init");
    struct adsp_event bg1[6] = {
      {ADSP_EV_BANK, ADSP_EV_FLAG_GROUP_HEAD, 0u, 4u, 6u, 0.0},
      {ADSP_EV_BANK_COEF, ADSP_EV_FLAG_GROUP_MEMBER, 0u, 4u, 0u, 0.6},
      {ADSP_EV_BANK_COEF, ADSP_EV_FLAG_GROUP_MEMBER, 1u, 4u, 0u, 0.1},
      {ADSP_EV_BANK_COEF, ADSP_EV_FLAG_GROUP_MEMBER, 2u, 4u, 0u, 0.05},
      {ADSP_EV_BANK_COEF, ADSP_EV_FLAG_GROUP_MEMBER, 3u, 4u, 0u, -0.25},
      {ADSP_EV_BANK_COEF, ADSP_EV_FLAG_GROUP_MEMBER, 4u, 4u, 0u, 0.1},
    };
    struct adsp_event bg2[6] = {
      {ADSP_EV_BANK, ADSP_EV_FLAG_GROUP_HEAD, 0u, 12u, 6u, 0.0},
      {ADSP_EV_BANK_COEF, ADSP_EV_FLAG_GROUP_MEMBER, 5u, 12u, 0u, 0.4},
      {ADSP_EV_BANK_COEF, ADSP_EV_FLAG_GROUP_MEMBER, 6u, 12u, 0u, 0.0},
      {ADSP_EV_BANK_COEF, ADSP_EV_FLAG_GROUP_MEMBER, 7u, 12u, 0u, 0.0},
      {ADSP_EV_BANK_COEF, ADSP_EV_FLAG_GROUP_MEMBER, 8u, 12u, 0u, -0.3},
      {ADSP_EV_BANK_COEF, ADSP_EV_FLAG_GROUP_MEMBER, 9u, 12u, 0u, 0.1},
    };
    CHECK(adsp_w1_biquad8_ring_push_n(sxf, bg1, 6u) == ADSP_OK && adsp_w1_biquad8_ring_push_n(sxf, bg2, 6u) == ADSP_OK, "w1_bq_xf push");
    CHECK(adsp_w1_biquad8_ring_push_n(sxf_sp, bg1, 6u) == ADSP_OK && adsp_w1_biquad8_ring_push_n(sxf_sp, bg2, 6u) == ADSP_OK, "w1_bq_xf_sp push");
    CHECK(adsp_w1_biquad8_ring_push_n(sxf_cn, bg1, 6u) == ADSP_OK && adsp_w1_biquad8_ring_push_n(sxf_cn, bg2, 6u) == ADSP_OK, "w1_bq_xf_cn push");
    float xa0[128], xa1[128], xb0[12], xb1[12];
    for (uint32_t i = 0; i < 128u; i++) {
      xa0[i] = (float)(((double)(i % 8u) - 3.5) * 0.2);
      xa1[i] = (float)(((double)((i + 3u) % 8u) - 3.5) * 0.2);
    }
    for (uint32_t i = 0; i < 12u; i++) {
      xb0[i] = (float)(((double)((i + 2u) % 8u) - 3.5) * 0.2);
      xb1[i] = (float)(((double)((i + 5u) % 8u) - 3.5) * 0.2);
    }
    float o0a[128], o1a[128], o0b[12], o1b[12], sp0a[128], sp1a[128], sp0b[12], sp1b[12];
    const float *ia[2] = {xa0, xa1}, *ib[2] = {xb0, xb1};
    float *oa[2] = {o0a, o1a}, *ob[2] = {o0b, o1b};
    CHECK(adsp_w1_biquad8_process(sxf, ia, oa, 128u) == ADSP_OK && adsp_w1_biquad8_process(sxf, ib, ob, 12u) == ADSP_OK, "w1_bq_xf whole");
    const float *ia1[2] = {xa0, xa1}, *ia2[2] = {xa0 + 68, xa1 + 68};
    float *spa1[2] = {sp0a, sp1a}, *spa2[2] = {sp0a + 68, sp1a + 68}, *spb[2] = {sp0b, sp1b};
    CHECK(adsp_w1_biquad8_process(sxf_sp, ia1, spa1, 68u) == ADSP_OK &&
          adsp_w1_biquad8_process(sxf_sp, ia2, spa2, 60u) == ADSP_OK &&
          adsp_w1_biquad8_process(sxf_sp, ib, spb, 12u) == ADSP_OK, "w1_bq_xf split");
    for (uint32_t i = 0; i < 128u; i++) CHECK(f32_bits(o0a[i]) == f32_bits(sp0a[i]) && f32_bits(o1a[i]) == f32_bits(sp1a[i]), "w1_bq_xf split a");
    for (uint32_t i = 0; i < 12u; i++) CHECK(f32_bits(o0b[i]) == f32_bits(sp0b[i]) && f32_bits(o1b[i]) == f32_bits(sp1b[i]), "w1_bq_xf split b");
    for (uint32_t i = 0; i < 32u; i++) {
      CHECK(canon32_bits(rd_f32(sxf, W1_BQ_OFF_ST + i * 4u)) == canon32_bits(rd_f32(sxf_sp, W1_BQ_OFF_ST + i * 4u)), "w1_bq_xf st");
      CHECK(canon32_bits(rd_f32(sxf, W1_BQ_OFF_XF + i * 4u)) == canon32_bits(rd_f32(sxf_sp, W1_BQ_OFF_XF + i * 4u)), "w1_bq_xf xf");
    }
    for (uint32_t i = 0; i < 128u; i++) CHECK(canon32_bits(rd_f32(sxf, W1_BQ_OFF_HIST + i * 4u)) == canon32_bits(rd_f32(sxf_sp, W1_BQ_OFF_HIST + i * 4u)), "w1_bq_xf hist");
    for (uint32_t i = 0; i < 40u; i++) {
      CHECK(canon32_bits(rd_f32(sxf, W1_BQ_OFF_ACT + i * 4u)) == canon32_bits(rd_f32(sxf_sp, W1_BQ_OFF_ACT + i * 4u)), "w1_bq_xf act");
      CHECK(canon32_bits(rd_f32(sxf, W1_BQ_OFF_TGT + i * 4u)) == canon32_bits(rd_f32(sxf_sp, W1_BQ_OFF_TGT + i * 4u)), "w1_bq_xf tgt");
      CHECK(canon32_bits(rd_f32(sxf, W1_BQ_OFF_PND + i * 4u)) == canon32_bits(rd_f32(sxf_sp, W1_BQ_OFF_PND + i * 4u)), "w1_bq_xf pnd");
    }
    for (uint32_t i = 0; i < 5u; i++) CHECK(rd_i32(sxf, W1_BQ_OFF_SCHED + i * 4u) == rd_i32(sxf_sp, W1_BQ_OFF_SCHED + i * 4u), "w1_bq_xf sched");
    CHECK(rd_i32(sxf, W1_BQ_OFF_SCHED + 8u) == 0 && rd_i32(sxf, W1_BQ_OFF_SCHED + 16u) == 0, "w1_bq_xf both retired");
    /* Mid-fade bank_set cancel check */
    CHECK(adsp_w1_biquad8_process(sxf_cn, ia, oa, 24u) == ADSP_OK, "w1_bq_xf_cn mid");
    CHECK(rd_i32(sxf_cn, W1_BQ_OFF_SCHED + 8u) == 1 && rd_i32(sxf_cn, W1_BQ_OFF_SCHED + 16u) == 1, "w1_bq_xf_cn fading+pnd");
    double id40[40]; for (uint32_t i = 0; i < 40u; i++) id40[i] = (i % 5u == 0u) ? 1.0 : 0.0;
    CHECK(adsp_w1_biquad8_bank_set(sxf_cn, 0u, id40, 40u) == ADSP_OK, "w1_bq_xf_cn cancel");
    CHECK(rd_i32(sxf_cn, W1_BQ_OFF_SCHED + 4u) == 0 && rd_i32(sxf_cn, W1_BQ_OFF_SCHED + 8u) == 0 &&
          rd_i32(sxf_cn, W1_BQ_OFF_SCHED + 12u) == 0 && rd_i32(sxf_cn, W1_BQ_OFF_SCHED + 16u) == 0, "w1_bq_xf_cn zeroed");
    for (uint32_t i = 0; i < 32u; i++) CHECK(f32_bits(rd_f32(sxf_cn, W1_BQ_OFF_XF + i * 4u)) == 0u, "w1_bq_xf_cn xf zero");
    for (uint32_t i = 0; i < 128u; i++) CHECK(f32_bits(rd_f32(sxf_cn, W1_BQ_OFF_HIST + i * 4u)) == 0u, "w1_bq_xf_cn hist zero");
    printf("W1_BQ8_XF");
    for (uint32_t i = 0; i < 128u; i++) printf(" %08x %08x", f32_bits(o0a[i]), f32_bits(o1a[i]));
    for (uint32_t i = 0; i < 12u; i++) printf(" %08x %08x", f32_bits(o0b[i]), f32_bits(o1b[i]));
    printf("\n");
    free(sxf); free(sxf_sp); free(sxf_cn);
  }

  /* 2c. adsp_xf_fb: crossfaded biquad inside feedback delay loop (`fb=0.25`) + split `[12, 8, 12]`! */
  {
    uint8_t *sfb = (uint8_t *)alloc_slab(adsp_xf_fb_slab_align(), adsp_xf_fb_slab_bytes());
    uint8_t *sfb_sp = (uint8_t *)alloc_slab(adsp_xf_fb_slab_align(), adsp_xf_fb_slab_bytes());
    CHECK(sfb && sfb_sp && adsp_xf_fb_init(sfb, 48000u) == ADSP_OK && adsp_xf_fb_init(sfb_sp, 48000u) == ADSP_OK, "xf_fb init");
    struct adsp_event fb1[6] = {
      {ADSP_EV_BANK, ADSP_EV_FLAG_GROUP_HEAD, 0u, 4u, 6u, 0.0},
      {ADSP_EV_BANK_COEF, ADSP_EV_FLAG_GROUP_MEMBER, 0u, 4u, 0u, 0.7},
      {ADSP_EV_BANK_COEF, ADSP_EV_FLAG_GROUP_MEMBER, 1u, 4u, 0u, 0.05},
      {ADSP_EV_BANK_COEF, ADSP_EV_FLAG_GROUP_MEMBER, 2u, 4u, 0u, 0.0},
      {ADSP_EV_BANK_COEF, ADSP_EV_FLAG_GROUP_MEMBER, 3u, 4u, 0u, -0.2},
      {ADSP_EV_BANK_COEF, ADSP_EV_FLAG_GROUP_MEMBER, 4u, 4u, 0u, 0.05},
    };
    struct adsp_event fb2[6] = {
      {ADSP_EV_BANK, ADSP_EV_FLAG_GROUP_HEAD, 0u, 7u, 6u, 0.0},
      {ADSP_EV_BANK_COEF, ADSP_EV_FLAG_GROUP_MEMBER, 0u, 7u, 0u, 0.35},
      {ADSP_EV_BANK_COEF, ADSP_EV_FLAG_GROUP_MEMBER, 1u, 7u, 0u, 0.0},
      {ADSP_EV_BANK_COEF, ADSP_EV_FLAG_GROUP_MEMBER, 2u, 7u, 0u, 0.0},
      {ADSP_EV_BANK_COEF, ADSP_EV_FLAG_GROUP_MEMBER, 3u, 7u, 0u, -0.1},
      {ADSP_EV_BANK_COEF, ADSP_EV_FLAG_GROUP_MEMBER, 4u, 7u, 0u, 0.0},
    };
    CHECK(adsp_xf_fb_ring_push_n(sfb, fb1, 6u) == ADSP_OK && adsp_xf_fb_ring_push_n(sfb, fb2, 6u) == ADSP_OK, "xf_fb push");
    CHECK(adsp_xf_fb_ring_push_n(sfb_sp, fb1, 6u) == ADSP_OK && adsp_xf_fb_ring_push_n(sfb_sp, fb2, 6u) == ADSP_OK, "xf_fb_sp push");
    float fbi[32], fbo[32], fbso[32];
    for (uint32_t i = 0; i < 32u; i++) fbi[i] = (float)(((double)((i + 1u) % 8u) - 3.5) * 0.2);
    const float *fi[1] = {fbi}, *fi2[1] = {fbi + 12}, *fi3[1] = {fbi + 20};
    float *fo[1] = {fbo}, *fso1[1] = {fbso}, *fso2[1] = {fbso + 12}, *fso3[1] = {fbso + 20};
    HOSTILE_X64_CALL(rc, adsp_xf_fb_process(sfb, fi, fo, 32u), "xf_fb hostile");
    CHECK(rc == ADSP_OK, "xf_fb proc");
    CHECK(adsp_xf_fb_process(sfb_sp, fi, fso1, 12u) == ADSP_OK &&
          adsp_xf_fb_process(sfb_sp, fi2, fso2, 8u) == ADSP_OK &&
          adsp_xf_fb_process(sfb_sp, fi3, fso3, 12u) == ADSP_OK, "xf_fb split");
    for (uint32_t i = 0; i < 32u; i++) CHECK(f32_bits(fbo[i]) == f32_bits(fbso[i]), "xf_fb split == whole");
    for (uint32_t i = 0; i < 16u; i++) CHECK(canon32_bits(rd_f32(sfb, W2_XFFB_OFF_DL + i * 4u)) == canon32_bits(rd_f32(sfb_sp, W2_XFFB_OFF_DL + i * 4u)), "xf_fb dl");
    for (uint32_t i = 0; i < 6u; i++) CHECK(rd_i32(sfb, W2_XFFB_OFF_SCHED + i * 4u) == rd_i32(sfb_sp, W2_XFFB_OFF_SCHED + i * 4u), "xf_fb sched");
    printf("W2_XF_FB");
    for (uint32_t i = 0; i < 32u; i++) printf(" %08x", f32_bits(fbo[i]));
    printf("\n");
    free(sfb); free(sfb_sp);
  }

  /* 3. adsp_w2_svf16 (W2): split (7+9) vs whole (16) + persistent state match under hostile MXCSR */
  uint8_t *ssv = (uint8_t *)alloc_slab(adsp_w2_svf16_slab_align(), adsp_w2_svf16_slab_bytes());
  uint8_t *ssv_sp = (uint8_t *)alloc_slab(adsp_w2_svf16_slab_align(), adsp_w2_svf16_slab_bytes());
  CHECK(ssv && ssv_sp && adsp_w2_svf16_init(ssv, 48000u) == ADSP_OK && adsp_w2_svf16_prefault(ssv) == ADSP_OK && adsp_w2_svf16_init(ssv_sp, 48000u) == ADSP_OK, "w2_svf init");
  const float *sv_in[1] = {s0}, *sv_i2[1] = {s0 + 7};
  float sv_o0[16] = {0}, svs_o0[16] = {0};
  float *sv_out[1] = {sv_o0}, *svs_1[1] = {svs_o0}, *svs_2[1] = {svs_o0 + 7};
  HOSTILE_X64_CALL(rc, adsp_w2_svf16_process(ssv, sv_in, sv_out, 16u), "w2_svf hostile");
  CHECK(rc == ADSP_OK, "w2_svf proc");
  CHECK(adsp_w2_svf16_process(ssv_sp, sv_in, svs_1, 7u) == ADSP_OK && adsp_w2_svf16_process(ssv_sp, sv_i2, svs_2, 9u) == ADSP_OK, "w2_svf split");
  for (uint32_t i = 0; i < 16u; i++) CHECK(f32_bits(sv_o0[i]) == f32_bits(svs_o0[i]), "w2_svf split == whole");
  for (uint32_t i = 0; i < 32u; i++) CHECK(canon32_bits(rd_f32(ssv, W2_SVF_OFF_ST + i * 4u)) == canon32_bits(rd_f32(ssv_sp, W2_SVF_OFF_ST + i * 4u)), "w2_svf split state");
  printf("W2_SVF16");
  for (uint32_t i = 0; i < 16u; i++) printf(" %08x", f32_bits(sv_o0[i]));
  printf("\n");

  /* 4. adsp_w1_delay: live param event, split (7+9) vs whole (16), AND 4224-frame (>4096) cursor wrap! */
  uint8_t *sdl = (uint8_t *)alloc_slab(adsp_w1_delay_slab_align(), adsp_w1_delay_slab_bytes());
  uint8_t *sdl_sp = (uint8_t *)alloc_slab(adsp_w1_delay_slab_align(), adsp_w1_delay_slab_bytes());
  CHECK(sdl && sdl_sp && adsp_w1_delay_init(sdl, 48000u) == ADSP_OK && adsp_w1_delay_init(sdl_sp, 48000u) == ADSP_OK, "w1_dly init");
  CHECK(adsp_w1_delay_param_set(sdl, 0u, 3.5) == ADSP_OK && adsp_w1_delay_param_set(sdl_sp, 0u, 3.5) == ADSP_OK, "w1_dly p0");
  struct adsp_event dl_ev = {ADSP_EV_PARAM, ADSP_EV_FLAG_SINGLE, 0u, 6u, 0u, 4.5};
  CHECK(adsp_w1_delay_ring_push_n(sdl, &dl_ev, 1u) == ADSP_OK && adsp_w1_delay_ring_push_n(sdl_sp, &dl_ev, 1u) == ADSP_OK, "w1_dly ev");
  const float *dl_in[2] = {s0, s1}, *dl_i2[2] = {s0 + 7, s1 + 7};
  float dl_o0[16] = {0}, dl_o1[16] = {0}, dls_o0[16] = {0}, dls_o1[16] = {0};
  float *dl_out[2] = {dl_o0, dl_o1}, *dls_1[2] = {dls_o0, dls_o1}, *dls_2[2] = {dls_o0 + 7, dls_o1 + 7};
  HOSTILE_X64_CALL(rc, adsp_w1_delay_process(sdl, dl_in, dl_out, 16u), "w1_dly hostile");
  CHECK(rc == ADSP_OK, "w1_dly proc");
  CHECK(adsp_w1_delay_process(sdl_sp, dl_in, dls_1, 7u) == ADSP_OK && adsp_w1_delay_process(sdl_sp, dl_i2, dls_2, 9u) == ADSP_OK, "w1_dly split");
  for (uint32_t i = 0; i < 16u; i++) CHECK(f32_bits(dl_o0[i]) == f32_bits(dls_o0[i]) && f32_bits(dl_o1[i]) == f32_bits(dls_o1[i]), "w1_dly split == whole");
  /* Run 33 x 128 = 4224 more frames across 4096-sample ring wrap on both sdl (128-frame chunks) and sdl_sp (64-frame chunks). */
  float z128[128]; float o128a[128], o128b[128], o64a[64], o64b[64];
  for (uint32_t i = 0; i < 128u; i++) z128[i] = 0.0f;
  const float *zi[2] = {z128, z128}; float *zo[2] = {o128a, o128b}; float *zo64[2] = {o64a, o64b};
  for (uint32_t b = 0; b < 33u; b++) {
    CHECK(adsp_w1_delay_process(sdl, zi, zo, 128u) == ADSP_OK, "w1_dly wrap 128");
    CHECK(adsp_w1_delay_process(sdl_sp, zi, zo64, 64u) == ADSP_OK && adsp_w1_delay_process(sdl_sp, zi, zo64, 64u) == ADSP_OK, "w1_dly wrap 64+64");
  }
  uint32_t dpos = 0u, dpos_sp = 0u;
  CHECK(adsp_w1_delay_position(sdl, &dpos) == ADSP_OK && dpos == 4240u, "w1_dly wrapped pos == 4240");
  CHECK(adsp_w1_delay_position(sdl_sp, &dpos_sp) == ADSP_OK && dpos_sp == 4240u, "w1_dly split wrapped pos == 4240");
  CHECK(f32_bits(o128a[127]) == f32_bits(o64a[63]) && f32_bits(o128b[127]) == f32_bits(o64b[63]), "w1_dly wrap split == whole");
  CHECK(((f32_bits(o128a[127]) >> 23) & 0xFFu) < 0xFFu && ((f32_bits(o128b[127]) >> 23) & 0xFFu) < 0xFFu, "w1_dly finite after wrap");
  printf("W1_DLY");
  for (uint32_t i = 0; i < 16u; i++) printf(" %08x %08x", f32_bits(dl_o0[i]), f32_bits(dl_o1[i]));
  printf("\n");

  /* 5. adsp_core_chain: NPan -> NDcBlock -> scalar NSvf (BP/HP) -> NDelayInt + NSmooth */
  uint8_t *scc = (uint8_t *)alloc_slab(adsp_core_chain_slab_align(), adsp_core_chain_slab_bytes());
  CHECK(scc && adsp_core_chain_init(scc, 48000u) == ADSP_OK && adsp_core_chain_prefault(scc) == ADSP_OK, "core_chain init");
  const float *cc_in[1] = {s0};
  float cc_o0[16] = {0}, cc_o1[16] = {0};
  float *cc_out[2] = {cc_o0, cc_o1};
  HOSTILE_X64_CALL(rc, adsp_core_chain_process(scc, cc_in, cc_out, 16u), "core_chain hostile");
  CHECK(rc == ADSP_OK, "core_chain proc");
  printf("CORE_CH");
  for (uint32_t i = 0; i < 16u; i++) printf(" %08x %08x", f32_bits(cc_o0[i]), f32_bits(cc_o1[i]));
  printf("\n");

  free(sgm); free(sbq); free(sbq_sp); free(ssv); free(ssv_sp); free(sdl); free(sdl_sp); free(scc);
  return 0;
}

int main(int argc, char **argv) {
  if (argc > 1 && strcmp(argv[1], "--valgrind") == 0) g_valgrind_mode = 1;
  printf("FMA_PROBE %d\n", adsp_x64_has_usable_fma());
  if (test_gain_mix() != 0) return 1;
  if (test_full_ops() != 0) return 1;
  if (test_w1_certified() != 0) return 1;
  return 0;
}
