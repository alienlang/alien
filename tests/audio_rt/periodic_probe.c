/* tests/audio_rt/periodic_probe.c -- unit and end-to-end regression tests for
 * ext/audio_rt/linux/adsp_linux_periodic.c: NaN poisoning in fnv1a_f32_buf and
 * 128-bit cumulative span overflow protection in period_offset_checked /
 * adsp_linux_periodic_run.
 */
#include "linux/adsp_linux_periodic.c"

#include <math.h>
#include <stdio.h>

static int g_fail = 0;

#define CHECK(c, msg)                                  \
  do {                                                 \
    if (!(c)) {                                        \
      fprintf(stderr, "[FAIL] periodic_probe: %s\n", msg); \
      g_fail++;                                        \
    }                                                  \
  } while (0)

static uint32_t k_u32_1(void) { return 1u; }
static uint32_t k_u32_64(void) { return 64u; }
static uint32_t k_u32_16(void) { return 16u; }
static uint32_t k_max_frames(void) { return 4096u; }
static int32_t k_init(void *slab, uint32_t sr) {
  (void)slab;
  (void)sr;
  return ADSP_OK;
}
static int32_t k_prefault(const void *slab) {
  (void)slab;
  return ADSP_OK;
}

static int g_nan_at = -1;

static int32_t k_process(void *slab, const float *const *in, float *const *out, uint32_t frames) {
  (void)slab;
  for (uint32_t i = 0; i < frames; i++) out[0][i] = 0.5f * in[0][i] + 0.01f;
  if (g_nan_at >= 0 && (uint32_t)g_nan_at < frames) out[0][g_nan_at] = nanf("");
  return ADSP_OK;
}

static adsp_kernel_ops_t make_fake_ops(void) {
  adsp_kernel_ops_t o;
  memset(&o, 0, sizeof(o));
  o.name = "periodic_probe_fake";
  o.slab_bytes = k_u32_64;
  o.slab_align = k_u32_16;
  o.channels_in = k_u32_1;
  o.channels_out = k_u32_1;
  o.max_frames = k_max_frames;
  o.init = k_init;
  o.prefault = k_prefault;
  o.process = k_process;
  return o;
}

int main(void) {
  float m = 0.0f;
  float a1[3] = {1.0f, nanf(""), 2.0f};
  (void)fnv1a_f32_buf(14695981039346656037ull, a1, 3, &m);
  CHECK(isnan(m), "fnv1a: NaN in the middle poisons max_abs");

  float a2[2] = {nanf(""), 1.0f};
  m = 0.0f;
  (void)fnv1a_f32_buf(14695981039346656037ull, a2, 2, &m);
  CHECK(isnan(m), "fnv1a: leading NaN stays sticky over a later finite sample");

  float a3[3] = {1.0f, 2.0f, -nanf("")};
  m = 0.0f;
  (void)fnv1a_f32_buf(14695981039346656037ull, a3, 3, &m);
  CHECK(isnan(m), "fnv1a: trailing negative NaN poisons max_abs");

  float a4[1] = {5.0f};
  m = nanf("");
  (void)fnv1a_f32_buf(14695981039346656037ull, a4, 1, &m);
  CHECK(isnan(m), "fnv1a: carried-in NaN survives a finite buffer");

  float a5[2] = {-INFINITY, 3.0f};
  m = 0.0f;
  (void)fnv1a_f32_buf(14695981039346656037ull, a5, 2, &m);
  CHECK(isinf(m) && m > 0.0f, "fnv1a: -Inf records +Inf");

  float a6[3] = {-0.0f, 0.25f, -0.75f};
  m = 0.0f;
  uint64_t h = fnv1a_f32_buf(14695981039346656037ull, a6, 3, &m);
  CHECK(m == 0.75f && h == 0xa3546945fd13f0a2ull, "fnv1a: finite max_abs and hash unchanged");

  adsp_periodic_cfg_t c;
  uint64_t out = 0;
  memset(&c, 0, sizeof(c));
  c.sample_rate = 48000u;
  c.frames = 480u;
  CHECK(period_offset_checked(&c, 100u, &out) == 0 && out == 1000000000ull,
        "period_offset_checked: 100 x 480/48000 = 1s exact");

  c.period_ns_override = 0xffffffffu;
  CHECK(period_offset_checked(&c, 0x100000000ull, &out) == 0 && out == 0xffffffff00000000ull,
        "period_offset_checked: largest uint32 override x 2^32 fits u64");

  c.period_ns_override = 0u;
  c.sample_rate = 1u;
  c.frames = 4096u;
  CHECK(period_offset_checked(&c, 0x100000000ull, &out) == -1,
        "period_offset_checked: 128-bit quotient above u64 is rejected");
  CHECK(period_offset_checked(&c, 4503599u, &out) == 0,
        "period_offset_checked: just below u64 bound is accepted");
  CHECK(period_offset_checked(&c, 4503600u, &out) == -1,
        "period_offset_checked: just above u64 bound is rejected");

  adsp_kernel_ops_t o = make_fake_ops();
  adsp_periodic_result_t r;
  adsp_periodic_cfg_t pc;
  memset(&pc, 0, sizeof(pc));
  pc.sample_rate = 48000u;
  pc.frames = 64u;
  pc.periods = 8u;
  pc.period_ns_override = 200000u;

  g_nan_at = -1;
  int32_t st = adsp_linux_periodic_run(&o, &pc, &r);
  CHECK(st == 0 && isfinite(r.max_abs_output) && r.max_abs_output > 1e-4f,
        "harness: finite kernel passes");

  g_nan_at = 7;
  st = adsp_linux_periodic_run(&o, &pc, &r);
  CHECK(!isfinite(r.max_abs_output),
        "harness: single NaN sample poisons max_abs_output");

  pc.sample_rate = 1u;
  pc.frames = 4096u;
  pc.periods = 4503600u;
  pc.period_ns_override = 0u;
  g_nan_at = -1;
  st = adsp_linux_periodic_run(&o, &pc, &r);
  CHECK(st == -21 && r.periods_completed == 0u,
        "harness: cumulative span overflow fails closed with -21 before any sleep");

  if (g_fail != 0) {
    fprintf(stderr, "[FAIL] periodic_probe: %d check(s) failed\n", g_fail);
    return 1;
  }
  printf("[OK] periodic_probe: all 14 NaN and span-overflow checks passed\n");
  return 0;
}
