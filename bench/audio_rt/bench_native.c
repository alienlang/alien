/* bench/audio_rt/bench_native.c -- native x86-64 matched-algorithm parity gate & interleaved benchmark
 * comparing Alien C11 kernels against clang++ -O3 matched-algorithm scalar & SIMD C++ arms (plus a
 * separate -ffast-math cohort) on W1 (biquad8), W2 (svf16), W3 (synth64), and W6 (comp_lim).
 * (docs/ALIEN-AUDIO-DSP-DESIGN.md section 10.2, 10.3, 10.5 -- [LINUX] indicator tier). */
#define _POSIX_C_SOURCE 200809L
#include <math.h>
#include <stdalign.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

#include "adsp_abi.h"
#include "adsp_w1_biquad8.h"
#include "adsp_w2_svf16.h"
#include "adsp_w3_synth64.h"
#include "adsp_w6_comp_lim.h"

extern void cpp_w1_biquad8_scalar(float *st, const float *bk, const float *in0, const float *in1,
                                  float *out0, float *out1, uint32_t frames);
extern void cpp_w2_svf16_scalar(float *st, const float *sc, const float *in0, float *out0,
                                float gp, float kp, uint32_t frames);
extern void cpp_w2_svf16_simd(float *st, const float *sc, const float *in0, float *out0,
                              float gp, float kp, uint32_t frames);
extern void cpp_w3_synth64_scalar(float *st, const float *params, float *out0, float *out1, uint32_t frames);
extern void cpp_w3_synth64_simd(float *st, const float *params, float *out0, float *out1, uint32_t frames);
extern void cpp_w6_comp_lim_scalar(float *cst, float *cdl0, float *cdl1, float *lst, float *ldl0, float *ldl1,
                                   uint32_t *dcur, const float *params, const float *in0, const float *in1,
                                   float *out0, float *out1, uint32_t frames);

/* Separate fast-math cohort (renamed via objcopy or compiled with prefix macros). */
extern void fm_w1_biquad8_scalar(float *st, const float *bk, const float *in0, const float *in1,
                                 float *out0, float *out1, uint32_t frames);
extern void fm_w2_svf16_simd(float *st, const float *sc, const float *in0, float *out0,
                             float gp, float kp, uint32_t frames);
extern void fm_w3_synth64_simd(float *st, const float *params, float *out0, float *out1, uint32_t frames);
extern void fm_w6_comp_lim_scalar(float *cst, float *cdl0, float *cdl1, float *lst, float *ldl0, float *ldl1,
                                  uint32_t *dcur, const float *params, const float *in0, const float *in1,
                                  float *out0, float *out1, uint32_t frames);

static uint32_t f32_bits(float f) { uint32_t u = 0; memcpy(&u, &f, 4); return u; }

static double now_ns(void) {
  struct timespec ts;
  clock_gettime(CLOCK_MONOTONIC, &ts);
  return (double)ts.tv_sec * 1e9 + (double)ts.tv_nsec;
}

static void *alloc_aligned(size_t align, size_t sz) {
  if (align < 64u) align = 64u;
  size_t r = ((sz + align - 1u) / align) * align;
  void *p = NULL;
  if (posix_memalign(&p, align, r) != 0) return NULL;
  memset(p, 0, r);
  return p;
}

static int cmp_double(const void *a, const void *b) {
  double da = *(const double *)a, db = *(const double *)b;
  return (da < db) ? -1 : ((da > db) ? 1 : 0);
}

static int verify_bits(const char *tag, const float *a, const float *b, uint32_t n) {
  for (uint32_t i = 0; i < n; i++) {
    uint32_t ua = f32_bits(a[i]), ub = f32_bits(b[i]);
    if (ua != ub) {
      fprintf(stderr, "[FAIL] parity %s[%u]: alien=0x%08x (%.8g) cpp=0x%08x (%.8g)\n",
              tag, i, ua, (double)a[i], ub, (double)b[i]);
      return 0;
    }
  }
  return 1;
}

static int verify_hex_ref(const char *tag, const float *got, const uint32_t *want, uint32_t n) {
  for (uint32_t i = 0; i < n; i++) {
    uint32_t ug = f32_bits(got[i]);
    if (ug != want[i]) {
      fprintf(stderr, "[FAIL] ref_parity %s[%u]: got=0x%08x want_sched=0x%08x\n", tag, i, ug, want[i]);
      return 0;
    }
  }
  return 1;
}

static int read_hex_line(FILE *fp, const char *want_tag, uint32_t *out, uint32_t n) {
  char tag[64];
  if (fscanf(fp, "%63s", tag) != 1 || strcmp(tag, want_tag) != 0) {
    fprintf(stderr, "[FAIL] ref file tag mismatch: want=%s\n", want_tag);
    return 0;
  }
  for (uint32_t i = 0; i < n; i++) {
    if (fscanf(fp, "%x", &out[i]) != 1) {
      fprintf(stderr, "[FAIL] ref file short read for %s at %u\n", want_tag, i);
      return 0;
    }
  }
  return 1;
}

static void init_w1_data(float *bk) {
  const float lp[5] = {0.015505288f, 0.031010576f, 0.015505288f, -1.6299355f, 0.69195665f};
  for (uint32_t s = 0; s < 8u; s++)
    for (uint32_t k = 0; k < 5u; k++) bk[s * 5u + k] = lp[k];
}

static void init_w2_data(float *sc) {
  const float vals[16] = {0.25f, 0.3125f, 0.375f, 0.4375f, 0.5f, 0.5625f, 0.625f, 0.6875f,
                          0.75f, 0.875f, 1.0f, 1.125f, 1.25f, 1.5f, 1.75f, 2.0f};
  for (uint32_t i = 0; i < 16u; i++) sc[i] = vals[i];
}

static void init_w3_data(float *st, float *params) {
  memset(st, 0, 320u * sizeof(float));
  for (uint32_t i = 0; i < 64u; i++) {
    st[i] = (float)((double)i / 64.0);
    uint32_t oct = i / 16u;
    double om = (oct == 0u) ? 0.5 : ((oct == 1u) ? 1.0 : ((oct == 2u) ? 2.0 : 4.0));
    double step = 1.0 + (double)(i % 16u) * 0.0615;
    double det = 1.0 + (double)i * 0.00037;
    params[i] = (float)(0.00229167 * om * step * det);
    params[64u + i] = 1.0f;
  }
  params[128] = 0.25f; params[129] = 0.8f;
  params[130] = 0.01f; params[131] = 0.002f; params[132] = 0.7f; params[133] = 0.005f;
}

static void init_w6_params(float *params) {
  params[0] = 0.25f; params[1] = 4.0f; params[2] = 0.9f; params[3] = 0.995f;
  params[4] = 1.5f;  params[5] = 0.95f; params[6] = 0.995f;
}

/* Deterministic rational signal identical to `run_bench.aln` (avoids host libm sin/cos drift vs audio_rt.sched). */
static void fill_signal(float *in0, float *in1) {
  for (uint32_t i = 0; i < 128u; i++) {
    in0[i] = (float)(((double)((i * 5u + 1u) % 16u) - 7.5) * 0.1);
    in1[i] = (float)(((double)((i * 7u + 3u) % 16u) - 7.5) * 0.1);
  }
}

typedef struct {
  double us_median;
  double batch_us_p99;
  double batch_us_max;
  double rtf;
} ArmStat;

static ArmStat summarize(double *samples_us, uint32_t n) {
  qsort(samples_us, n, sizeof(double), cmp_double);
  ArmStat s;
  s.us_median = samples_us[n / 2u];
  uint32_t i99 = (uint32_t)((double)(n - 1u) * 0.99);
  s.batch_us_p99 = samples_us[i99];
  s.batch_us_max = samples_us[n - 1u];
  s.rtf = (s.us_median > 0.0) ? ((128.0 / 48000.0 * 1e6) / s.us_median) : 0.0;
  return s;
}

static void print_stat(const char *w, const char *arm, const char *cohort, const char *boundary,
                       uint32_t calls_per_round, uint32_t warm, uint32_t bsz, ArmStat s, int first) {
  printf("%s    {\"workload\":\"%s\",\"arm\":\"%s\",\"cohort\":\"%s\",\"boundary\":\"%s\","
         "\"calls_per_round\":%u,\"warmup_calls\":%u,\"batch_size\":%u,"
         "\"us_median\":%.4f,\"batch_us_p99\":%.4f,\"batch_us_max\":%.4f,\"rtf\":%.1f}",
         first ? "" : ",\n", w, arm, cohort, boundary, calls_per_round, warm, bsz,
         s.us_median, s.batch_us_p99, s.batch_us_max, s.rtf);
}

#ifndef ADSP_ALIEN_ARM_NAME
#define ADSP_ALIEN_ARM_NAME "alien_c11"
#endif

#define CHECK_OK(expr, msg) do { if ((expr) != ADSP_OK) { fprintf(stderr, "[FAIL] %s\n", msg); return 1; } } while (0)

int main(int argc, char **argv) {
  uint32_t iters = 15000u;
  uint32_t warmup = 2000u;
  uint32_t rounds = 3u;
  int alien_only = 0;
  const char *ref_path = NULL;
  for (int i = 1; i < argc; i++) {
    char *ep = NULL;
    if (strcmp(argv[i], "--iters") == 0 && i + 1 < argc) {
      unsigned long v = strtoul(argv[++i], &ep, 10);
      if (!ep || *ep != '\0' || v < 100ul || v > 10000000ul) { fprintf(stderr, "[FAIL] invalid --iters\n"); return 2; }
      iters = (uint32_t)v;
    } else if (strcmp(argv[i], "--warmup") == 0 && i + 1 < argc) {
      unsigned long v = strtoul(argv[++i], &ep, 10);
      if (!ep || *ep != '\0' || v > 1000000ul) { fprintf(stderr, "[FAIL] invalid --warmup\n"); return 2; }
      warmup = (uint32_t)v;
    } else if (strcmp(argv[i], "--rounds") == 0 && i + 1 < argc) {
      unsigned long v = strtoul(argv[++i], &ep, 10);
      if (!ep || *ep != '\0' || v < 1ul || v > 20ul) { fprintf(stderr, "[FAIL] invalid --rounds\n"); return 2; }
      rounds = (uint32_t)v;
    } else if (strcmp(argv[i], "--ref") == 0 && i + 1 < argc) {
      ref_path = argv[++i];
    } else if (strcmp(argv[i], "--alien-only") == 0) {
      alien_only = 1;
    } else {
      fprintf(stderr, "[FAIL] unknown or incomplete argument: %s\n", argv[i]);
      return 2;
    }
  }
  uint32_t batch = (iters < 1000u) ? 10u : 64u;
  uint32_t n_blocks = iters / batch;
  if (n_blocks < 10u) n_blocks = 10u;
  if ((uint64_t)n_blocks * (uint64_t)rounds > 10000000ull) { fprintf(stderr, "[FAIL] sample count overflow\n"); return 2; }
  uint32_t total_samples = n_blocks * rounds;
  double *buf_a = (double *)malloc(total_samples * sizeof(double));
  double *buf_s = (double *)malloc(total_samples * sizeof(double));
  double *buf_v = (double *)malloc(total_samples * sizeof(double));
  double *buf_f = (double *)malloc(total_samples * sizeof(double));
  if (!buf_a || !buf_s || !buf_v || !buf_f) return 2;

  alignas(64) float in0[128], in1[128], o0a[128], o1a[128], o0s[128], o1s[128], o0v[128], o1v[128];
  fill_signal(in0, in1);
  const float *ins2[2] = {in0, in1};
  const float *ins1[1] = {in0};
  float *outs2[2] = {o0a, o1a};
  float *outs1[1] = {o0a};

  FILE *rfp = NULL;
  if (ref_path) {
    rfp = fopen(ref_path, "r");
    if (!rfp) { fprintf(stderr, "[FAIL] cannot open ref file %s\n", ref_path); return 1; }
  }
  uint32_t ref_a[128], ref_b[128];

  /* =================== PARITY GATE (ALL 4 BLOCKS = 512 FRAMES, 0 ULP vs audio_rt.sched & C++) =================== */
  char tag_a[32], tag_b[32];
  /* W1 */
  uint8_t *w1_slab = (uint8_t *)alloc_aligned(adsp_w1_biquad8_slab_align(), adsp_w1_biquad8_slab_bytes());
  if (!w1_slab) { fprintf(stderr, "[FAIL] alloc w1_slab\n"); return 2; }
  CHECK_OK(adsp_w1_biquad8_init(w1_slab, 48000u), "w1 init");
  alignas(64) float w1_st[32] = {0}, w1_bk[40] = {0}, w1_fm_st[32] = {0};
  init_w1_data(w1_bk);
  for (int t = 0; t < 4; t++) {
    CHECK_OK(adsp_w1_biquad8_process(w1_slab, ins2, outs2, 128u), "w1 process");
    cpp_w1_biquad8_scalar(w1_st, w1_bk, in0, in1, o0s, o1s, 128u);
    if (!verify_bits("W1.L", o0a, o0s, 128u) || !verify_bits("W1.R", o1a, o1s, 128u)) return 1;
    if (rfp) {
      snprintf(tag_a, sizeof(tag_a), "W1_L_%d", t); snprintf(tag_b, sizeof(tag_b), "W1_R_%d", t);
      if (!read_hex_line(rfp, tag_a, ref_a, 128u) || !read_hex_line(rfp, tag_b, ref_b, 128u)) return 1;
      if (!verify_hex_ref(tag_a, o0a, ref_a, 128u) || !verify_hex_ref(tag_b, o1a, ref_b, 128u)) return 1;
    }
  }

  /* W2 */
  uint8_t *w2_slab = (uint8_t *)alloc_aligned(adsp_w2_svf16_slab_align(), adsp_w2_svf16_slab_bytes());
  if (!w2_slab) { fprintf(stderr, "[FAIL] alloc w2_slab\n"); return 2; }
  CHECK_OK(adsp_w2_svf16_init(w2_slab, 48000u), "w2 init");
  alignas(64) float w2_sts[32] = {0}, w2_stv[32] = {0}, w2_stf[32] = {0}, w2_sc[16] = {0};
  init_w2_data(w2_sc);
  for (int t = 0; t < 4; t++) {
    CHECK_OK(adsp_w2_svf16_process(w2_slab, ins1, outs1, 128u), "w2 process");
    cpp_w2_svf16_scalar(w2_sts, w2_sc, in0, o0s, 0.15f, 1.4142135f, 128u);
    cpp_w2_svf16_simd(w2_stv, w2_sc, in0, o0v, 0.15f, 1.4142135f, 128u);
    if (!verify_bits("W2.scalar", o0a, o0s, 128u) || !verify_bits("W2.simd", o0a, o0v, 128u)) return 1;
    if (rfp) {
      snprintf(tag_a, sizeof(tag_a), "W2_O_%d", t);
      if (!read_hex_line(rfp, tag_a, ref_a, 128u)) return 1;
      if (!verify_hex_ref(tag_a, o0a, ref_a, 128u)) return 1;
    }
  }

  /* W3 */
  uint8_t *w3_slab = (uint8_t *)alloc_aligned(adsp_w3_synth64_slab_align(), adsp_w3_synth64_slab_bytes());
  if (!w3_slab) { fprintf(stderr, "[FAIL] alloc w3_slab\n"); return 2; }
  CHECK_OK(adsp_w3_synth64_init(w3_slab, 48000u), "w3 init");
  alignas(64) float w3_sts[320], w3_stv[320], w3_stf[320], w3_ps[134];
  init_w3_data(w3_sts, w3_ps);
  init_w3_data(w3_stv, w3_ps);
  init_w3_data(w3_stf, w3_ps);
  for (int t = 0; t < 4; t++) {
    CHECK_OK(adsp_w3_synth64_process(w3_slab, NULL, outs2, 128u), "w3 process");
    cpp_w3_synth64_scalar(w3_sts, w3_ps, o0s, o1s, 128u);
    cpp_w3_synth64_simd(w3_stv, w3_ps, o0v, o1v, 128u);
    if (!verify_bits("W3.scalar.L", o0a, o0s, 128u) || !verify_bits("W3.scalar.R", o1a, o1s, 128u)) return 1;
    if (!verify_bits("W3.simd.L", o0a, o0v, 128u) || !verify_bits("W3.simd.R", o1a, o1v, 128u)) return 1;
    if (rfp) {
      snprintf(tag_a, sizeof(tag_a), "W3_L_%d", t); snprintf(tag_b, sizeof(tag_b), "W3_R_%d", t);
      if (!read_hex_line(rfp, tag_a, ref_a, 128u) || !read_hex_line(rfp, tag_b, ref_b, 128u)) return 1;
      if (!verify_hex_ref(tag_a, o0a, ref_a, 128u) || !verify_hex_ref(tag_b, o1a, ref_b, 128u)) return 1;
    }
  }

  /* W6 */
  uint8_t *w6_slab = (uint8_t *)alloc_aligned(adsp_w6_comp_lim_slab_align(), adsp_w6_comp_lim_slab_bytes());
  if (!w6_slab) { fprintf(stderr, "[FAIL] alloc w6_slab\n"); return 2; }
  CHECK_OK(adsp_w6_comp_lim_init(w6_slab, 48000u), "w6 init");
  alignas(64) float w6_cst[2] = {0}, w6_cdl0[32] = {0}, w6_cdl1[32] = {0};
  alignas(64) float w6_lst[2] = {0}, w6_ldl0[32] = {0}, w6_ldl1[32] = {0};
  alignas(64) float w6f_cst[2] = {0}, w6f_cdl0[32] = {0}, w6f_cdl1[32] = {0};
  alignas(64) float w6f_lst[2] = {0}, w6f_ldl0[32] = {0}, w6f_ldl1[32] = {0};
  uint32_t w6_dc[4] = {0}, w6f_dc[4] = {0};
  float w6_ps[7]; init_w6_params(w6_ps);
  for (int t = 0; t < 4; t++) {
    CHECK_OK(adsp_w6_comp_lim_process(w6_slab, ins2, outs2, 128u), "w6 process");
    cpp_w6_comp_lim_scalar(w6_cst, w6_cdl0, w6_cdl1, w6_lst, w6_ldl0, w6_ldl1, w6_dc, w6_ps, in0, in1, o0s, o1s, 128u);
    if (!verify_bits("W6.L", o0a, o0s, 128u) || !verify_bits("W6.R", o1a, o1s, 128u)) return 1;
    if (rfp) {
      snprintf(tag_a, sizeof(tag_a), "W6_L_%d", t); snprintf(tag_b, sizeof(tag_b), "W6_R_%d", t);
      if (!read_hex_line(rfp, tag_a, ref_a, 128u) || !read_hex_line(rfp, tag_b, ref_b, 128u)) return 1;
      if (!verify_hex_ref(tag_a, o0a, ref_a, 128u) || !verify_hex_ref(tag_b, o1a, ref_b, 128u)) return 1;
    }
  }
  if (rfp) fclose(rfp);

  if (!alien_only) {
    printf("{\n  \"parity\": \"BIT_EXACT_0ULP\",\n  \"ref_verified\": %s,\n  \"ref_frames\": 512,\n  \"frames_per_call\": 128,\n  \"sample_rate\": 48000,\n",
           ref_path ? "true" : "false");
    printf("  \"rounds\": %u,\n  \"results\": [\n", rounds);
  }

  int first = 1;
  uint32_t std_calls = n_blocks * batch;
  /* ---- W1 Timing ---- */
  for (uint32_t w = 0; w < warmup; w++) {
    CHECK_OK(adsp_w1_biquad8_process(w1_slab, ins2, outs2, 128u), "w1 warmup");
    if (!alien_only) {
      cpp_w1_biquad8_scalar(w1_st, w1_bk, in0, in1, o0s, o1s, 128u);
      fm_w1_biquad8_scalar(w1_fm_st, w1_bk, in0, in1, o0v, o1v, 128u);
    }
  }
  for (uint32_t r = 0; r < rounds; r++) {
    for (uint32_t b = 0; b < n_blocks; b++) {
      uint32_t idx = r * n_blocks + b;
      int rc = 0;
      double t0 = now_ns();
      for (uint32_t k = 0; k < batch; k++) rc |= adsp_w1_biquad8_process(w1_slab, ins2, outs2, 128u);
      buf_a[idx] = (now_ns() - t0) / (1000.0 * (double)batch);
      if (rc != 0) { fprintf(stderr, "[FAIL] w1 timed rc != 0\n"); return 1; }
      if (!alien_only) {
        t0 = now_ns();
        for (uint32_t k = 0; k < batch; k++) cpp_w1_biquad8_scalar(w1_st, w1_bk, in0, in1, o0s, o1s, 128u);
        buf_s[idx] = (now_ns() - t0) / (1000.0 * (double)batch);
        t0 = now_ns();
        for (uint32_t k = 0; k < batch; k++) fm_w1_biquad8_scalar(w1_fm_st, w1_bk, in0, in1, o0v, o1v, 128u);
        buf_f[idx] = (now_ns() - t0) / (1000.0 * (double)batch);
      }
    }
  }
  print_stat("W1_biquad8", ADSP_ALIEN_ARM_NAME, "matched_full_abi", "full_abi_with_xfade_hist", std_calls, warmup, batch, summarize(buf_a, total_samples), first); first = 0;
  if (!alien_only) {
    print_stat("W1_biquad8", "cpp_scalar", "matched_dsp_bare", "dsp_kernel_only", std_calls, warmup, batch, summarize(buf_s, total_samples), first);
    print_stat("W1_biquad8", "cpp_fastmath", "fast_math_dsp_bare", "dsp_kernel_only", std_calls, warmup, batch, summarize(buf_f, total_samples), first);
  }

  /* ---- W2 Timing ---- */
  for (uint32_t w = 0; w < warmup; w++) {
    CHECK_OK(adsp_w2_svf16_process(w2_slab, ins1, outs1, 128u), "w2 warmup");
    if (!alien_only) {
      cpp_w2_svf16_scalar(w2_sts, w2_sc, in0, o0s, 0.15f, 1.4142135f, 128u);
      cpp_w2_svf16_simd(w2_stv, w2_sc, in0, o0v, 0.15f, 1.4142135f, 128u);
      fm_w2_svf16_simd(w2_stf, w2_sc, in0, o1v, 0.15f, 1.4142135f, 128u);
    }
  }
  for (uint32_t r = 0; r < rounds; r++) {
    for (uint32_t b = 0; b < n_blocks; b++) {
      uint32_t idx = r * n_blocks + b;
      int rc = 0;
      double t0 = now_ns();
      for (uint32_t k = 0; k < batch; k++) rc |= adsp_w2_svf16_process(w2_slab, ins1, outs1, 128u);
      buf_a[idx] = (now_ns() - t0) / (1000.0 * (double)batch);
      if (rc != 0) { fprintf(stderr, "[FAIL] w2 timed rc != 0\n"); return 1; }
      if (!alien_only) {
        t0 = now_ns();
        for (uint32_t k = 0; k < batch; k++) cpp_w2_svf16_scalar(w2_sts, w2_sc, in0, o0s, 0.15f, 1.4142135f, 128u);
        buf_s[idx] = (now_ns() - t0) / (1000.0 * (double)batch);
        t0 = now_ns();
        for (uint32_t k = 0; k < batch; k++) cpp_w2_svf16_simd(w2_stv, w2_sc, in0, o0v, 0.15f, 1.4142135f, 128u);
        buf_v[idx] = (now_ns() - t0) / (1000.0 * (double)batch);
        t0 = now_ns();
        for (uint32_t k = 0; k < batch; k++) fm_w2_svf16_simd(w2_stf, w2_sc, in0, o1v, 0.15f, 1.4142135f, 128u);
        buf_f[idx] = (now_ns() - t0) / (1000.0 * (double)batch);
      }
    }
  }
  print_stat("W2_svf16", ADSP_ALIEN_ARM_NAME, "matched_full_abi", "full_abi", std_calls, warmup, batch, summarize(buf_a, total_samples), first);
  if (!alien_only) {
    print_stat("W2_svf16", "cpp_scalar", "matched_dsp_bare", "dsp_kernel_only", std_calls, warmup, batch, summarize(buf_s, total_samples), first);
    print_stat("W2_svf16", "cpp_simd", "matched_dsp_bare", "dsp_kernel_only", std_calls, warmup, batch, summarize(buf_v, total_samples), first);
    print_stat("W2_svf16", "cpp_fastmath", "fast_math_dsp_bare", "dsp_kernel_only", std_calls, warmup, batch, summarize(buf_f, total_samples), first);
  }

  /* ---- W3 Timing ---- */
  uint32_t w3_batch = batch / 4u;
  if (w3_batch < 2u) w3_batch = 2u;
  uint32_t w3_warm = warmup / 4u;
  uint32_t w3_calls = n_blocks * w3_batch;
  for (uint32_t w = 0; w < w3_warm; w++) {
    CHECK_OK(adsp_w3_synth64_process(w3_slab, NULL, outs2, 128u), "w3 warmup");
    if (!alien_only) {
      cpp_w3_synth64_scalar(w3_sts, w3_ps, o0s, o1s, 128u);
      cpp_w3_synth64_simd(w3_stv, w3_ps, o0v, o1v, 128u);
      fm_w3_synth64_simd(w3_stf, w3_ps, o0v, o1v, 128u);
    }
  }
  for (uint32_t r = 0; r < rounds; r++) {
    for (uint32_t b = 0; b < n_blocks; b++) {
      uint32_t idx = r * n_blocks + b;
      int rc = 0;
      double t0 = now_ns();
      for (uint32_t k = 0; k < w3_batch; k++) rc |= adsp_w3_synth64_process(w3_slab, NULL, outs2, 128u);
      buf_a[idx] = (now_ns() - t0) / (1000.0 * (double)w3_batch);
      if (rc != 0) { fprintf(stderr, "[FAIL] w3 timed rc != 0\n"); return 1; }
      if (!alien_only) {
        t0 = now_ns();
        for (uint32_t k = 0; k < w3_batch; k++) cpp_w3_synth64_scalar(w3_sts, w3_ps, o0s, o1s, 128u);
        buf_s[idx] = (now_ns() - t0) / (1000.0 * (double)w3_batch);
        t0 = now_ns();
        for (uint32_t k = 0; k < w3_batch; k++) cpp_w3_synth64_simd(w3_stv, w3_ps, o0v, o1v, 128u);
        buf_v[idx] = (now_ns() - t0) / (1000.0 * (double)w3_batch);
        t0 = now_ns();
        for (uint32_t k = 0; k < w3_batch; k++) fm_w3_synth64_simd(w3_stf, w3_ps, o0v, o1v, 128u);
        buf_f[idx] = (now_ns() - t0) / (1000.0 * (double)w3_batch);
      }
    }
  }
  print_stat("W3_synth64", ADSP_ALIEN_ARM_NAME, "matched_full_abi", "full_abi", w3_calls, w3_warm, w3_batch, summarize(buf_a, total_samples), first);
  if (!alien_only) {
    print_stat("W3_synth64", "cpp_scalar", "matched_dsp_bare", "dsp_kernel_only", w3_calls, w3_warm, w3_batch, summarize(buf_s, total_samples), first);
    print_stat("W3_synth64", "cpp_simd", "matched_dsp_bare", "dsp_kernel_only", w3_calls, w3_warm, w3_batch, summarize(buf_v, total_samples), first);
    print_stat("W3_synth64", "cpp_fastmath", "fast_math_dsp_bare", "dsp_kernel_only", w3_calls, w3_warm, w3_batch, summarize(buf_f, total_samples), first);
  }

  /* ---- W6 Timing ---- */
  for (uint32_t w = 0; w < warmup; w++) {
    CHECK_OK(adsp_w6_comp_lim_process(w6_slab, ins2, outs2, 128u), "w6 warmup");
    if (!alien_only) {
      cpp_w6_comp_lim_scalar(w6_cst, w6_cdl0, w6_cdl1, w6_lst, w6_ldl0, w6_ldl1, w6_dc, w6_ps, in0, in1, o0s, o1s, 128u);
      fm_w6_comp_lim_scalar(w6f_cst, w6f_cdl0, w6f_cdl1, w6f_lst, w6f_ldl0, w6f_ldl1, w6f_dc, w6_ps, in0, in1, o0v, o1v, 128u);
    }
  }
  for (uint32_t r = 0; r < rounds; r++) {
    for (uint32_t b = 0; b < n_blocks; b++) {
      uint32_t idx = r * n_blocks + b;
      int rc = 0;
      double t0 = now_ns();
      for (uint32_t k = 0; k < batch; k++) rc |= adsp_w6_comp_lim_process(w6_slab, ins2, outs2, 128u);
      buf_a[idx] = (now_ns() - t0) / (1000.0 * (double)batch);
      if (rc != 0) { fprintf(stderr, "[FAIL] w6 timed rc != 0\n"); return 1; }
      if (!alien_only) {
        t0 = now_ns();
        for (uint32_t k = 0; k < batch; k++) cpp_w6_comp_lim_scalar(w6_cst, w6_cdl0, w6_cdl1, w6_lst, w6_ldl0, w6_ldl1, w6_dc, w6_ps, in0, in1, o0s, o1s, 128u);
        buf_s[idx] = (now_ns() - t0) / (1000.0 * (double)batch);
        t0 = now_ns();
        for (uint32_t k = 0; k < batch; k++) fm_w6_comp_lim_scalar(w6f_cst, w6f_cdl0, w6f_cdl1, w6f_lst, w6f_ldl0, w6f_ldl1, w6f_dc, w6_ps, in0, in1, o0v, o1v, 128u);
        buf_f[idx] = (now_ns() - t0) / (1000.0 * (double)batch);
      }
    }
  }
  print_stat("W6_comp_lim", ADSP_ALIEN_ARM_NAME, "matched_full_abi", "full_abi", std_calls, warmup, batch, summarize(buf_a, total_samples), first);
  if (!alien_only) {
    print_stat("W6_comp_lim", "cpp_scalar", "matched_dsp_bare", "dsp_kernel_only", std_calls, warmup, batch, summarize(buf_s, total_samples), first);
    print_stat("W6_comp_lim", "cpp_fastmath", "fast_math_dsp_bare", "dsp_kernel_only", std_calls, warmup, batch, summarize(buf_f, total_samples), first);
    printf("\n  ]\n}\n");
  } else {
    printf("\n");
  }
  free(w1_slab); free(w2_slab); free(w3_slab); free(w6_slab);
  free(buf_a); free(buf_s); free(buf_v); free(buf_f);
  return 0;
}
