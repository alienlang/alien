/* tests/audio_rt/periodic_probe.c -- minimal white-box bridge exposing static helpers in
 * ext/audio_rt/linux/adsp_linux_periodic.c to tests/audio_rt/periodic_probe_driver.aln. */
#include "linux/adsp_linux_periodic.c"

#include <math.h>
#include <stdint.h>

static uint32_t k_u32_1(void) { return 1u; }
static uint32_t k_u32_64(void) { return 64u; }
static uint32_t k_u32_16(void) { return 16u; }
static uint32_t k_max_frames(void) { return 4096u; }
static int32_t k_init(void *slab, uint32_t sr) { (void)slab; (void)sr; return ADSP_OK; }
static int32_t k_prefault(const void *slab) { (void)slab; return ADSP_OK; }
static int g_nan_at = -1;

static int32_t k_process(void *slab, const float *const *in, float *const *out, uint32_t frames) {
  (void)slab;
  for (uint32_t i = 0; i < frames; i++) out[0][i] = 0.5f * in[0][i] + 0.01f;
  if (g_nan_at >= 0 && (uint32_t)g_nan_at < frames) out[0][g_nan_at] = nanf("");
  return ADSP_OK;
}

uint64_t adsp_probe_fnv1a(uint64_t seed, const float *buf, uint32_t n, float *max_abs) {
  return fnv1a_f32_buf(seed, buf, n, max_abs);
}

int32_t adsp_probe_period_offset(uint32_t sr, uint32_t frames, uint32_t p_ns,
                                 uint64_t p_idx, uint64_t *out_ns) {
  adsp_periodic_cfg_t c;
  memset(&c, 0, sizeof(c));
  c.sample_rate = sr;
  c.frames = frames;
  c.period_ns_override = p_ns;
  return period_offset_checked(&c, p_idx, out_ns);
}

int32_t adsp_probe_run_fake(uint32_t sr, uint32_t frames, uint32_t periods, uint32_t p_ns,
                            int32_t nan_at, uint32_t *out_done, float *out_peak) {
  adsp_kernel_ops_t o;
  memset(&o, 0, sizeof(o));
  o.name = "periodic_probe_fake";
  o.slab_bytes = k_u32_64; o.slab_align = k_u32_16;
  o.channels_in = k_u32_1; o.channels_out = k_u32_1; o.max_frames = k_max_frames;
  o.init = k_init; o.prefault = k_prefault; o.process = k_process;
  adsp_periodic_cfg_t pc;
  memset(&pc, 0, sizeof(pc));
  pc.sample_rate = sr; pc.frames = frames; pc.periods = periods; pc.period_ns_override = p_ns;
  adsp_periodic_result_t r;
  g_nan_at = nan_at;
  int32_t st = adsp_linux_periodic_run(&o, &pc, &r);
  if (out_done) *out_done = r.periods_completed;
  if (out_peak) *out_peak = r.max_abs_output;
  return st;
}
