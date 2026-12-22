/* tests/audio_rt/periodic_probe.c -- minimal white-box bridge exposing the real static C wrappers in
 * ext/audio_rt/linux/adsp_linux_periodic.c to tests/audio_rt/periodic_probe_driver.aln (constant
 * callbacks live in audio_test_cb_s.aln behind exact `--emit-header` prototypes + 1-line wrappers). */
#include "linux/adsp_linux_periodic.c"
#include <math.h>
#include <stdint.h>

#define W_K(n) extern int64_t atcb_##n(void); static uint32_t w_##n(void) { return (uint32_t)atcb_##n(); }
W_K(u32_1) W_K(u32_16) W_K(u32_64) W_K(u32_4096) extern int64_t atcb_ok1(int64_t), atcb_ok2(int64_t, int64_t);
static int32_t w_ok2(void *s, uint32_t sr) { return (int32_t)atcb_ok2((int64_t)(uintptr_t)s, sr); } static int32_t w_ok1(const void *s) { return (int32_t)atcb_ok1((int64_t)(uintptr_t)s); }
static int g_nan_at = -1;
static int32_t k_proc(void *s, const float *const *in, float *const *out, uint32_t n) {
  (void)s; for (uint32_t i = 0; i < n; i++) out[0][i] = 0.5f * in[0][i] + 0.01f;
  if (g_nan_at >= 0 && (uint32_t)g_nan_at < n) out[0][g_nan_at] = nanf("");
  return ADSP_OK;
}
uint64_t adsp_probe_fnv1a(uint64_t seed, const float *buf, uint32_t n, float *max_abs) { return fnv1a_f32_buf(seed, buf, n, max_abs); }
int32_t adsp_probe_period_offset(uint32_t sr, uint32_t frames, uint32_t p_ns, uint64_t p_idx, uint64_t *out_ns) {
  adsp_periodic_cfg_t c = { sr, frames, 0u, p_ns, 0, NULL, 0u }; return period_offset_checked(&c, p_idx, out_ns);
}
int32_t adsp_probe_run_fake(uint32_t sr, uint32_t frames, uint32_t periods, uint32_t p_ns,
                            int32_t nan_at, uint32_t *out_done, float *out_peak) {
  adsp_kernel_ops_t o = { "periodic_probe_fake", NULL, NULL, w_u32_64, w_u32_16, w_u32_1, w_u32_1, w_u32_4096, w_ok2, w_ok1, NULL, k_proc, NULL, NULL, NULL };
  adsp_periodic_cfg_t pc = { sr, frames, periods, p_ns, 0, NULL, 0u };
  adsp_periodic_result_t r; g_nan_at = nan_at;
  int32_t st = adsp_linux_periodic_run(&o, &pc, &r);
  if (out_done) { *out_done = r.periods_completed; } if (out_peak) { *out_peak = r.max_abs_output; } return st;
}
