/* tests/audio_rt/periodic_probe.c -- white-box bridge to the static wrappers in
 * ext/audio_rt/linux/adsp_linux_periodic.c, plus the channel-array unpack for the Alien-S probe
 * kernel. The driver builds the fake vtable itself; see its header for why this part stays in C. */
#include "linux/adsp_linux_periodic.c"
#include "audio_test_cb_s.h"

#define OK(f, v) (offsetof(adsp_kernel_ops_t, f) == (v))
_Static_assert(sizeof(adsp_kernel_ops_t) == 120 && sizeof(adsp_periodic_cfg_t) == 40 &&
               sizeof(adsp_periodic_result_t) == 128 && OK(name, 0) && OK(slab_bytes, 24) &&
               OK(slab_align, 32) && OK(channels_in, 40) && OK(channels_out, 48) && OK(max_frames, 56) &&
               OK(init, 64) && OK(prefault, 72) && OK(process, 88) &&
               offsetof(adsp_periodic_cfg_t, sample_rate) == 0 && offsetof(adsp_periodic_cfg_t, frames) == 4 &&
               offsetof(adsp_periodic_cfg_t, periods) == 8 && offsetof(adsp_periodic_cfg_t, period_ns_override) == 12 &&
               offsetof(adsp_periodic_result_t, periods_completed) == 16 &&
               offsetof(adsp_periodic_result_t, max_abs_output) == 112, "periodic_probe ABI layout mismatch");

static int32_t g_nan_at = -1;
static int32_t k_proc(void *s, const float *const *in, float *const *out, uint32_t n) {
  (void)s; return (int32_t)atcb_probe_proc(in[0], out[0], n, g_nan_at);
}
void adsp_probe_set_nan_at(int32_t nan_at) { g_nan_at = nan_at; }
void *adsp_probe_proc(void) { void *p = NULL; int32_t (*fn)(void *, const float *const *, float *const *, uint32_t) = k_proc; memcpy(&p, &fn, sizeof(p)); return p; }
uint64_t adsp_probe_fnv1a(uint64_t seed, const float *buf, uint32_t n, float *max_abs) { return fnv1a_f32_buf(seed, buf, n, max_abs); }
int32_t adsp_probe_period_offset(uint32_t sr, uint32_t frames, uint32_t p_ns, uint64_t p_idx, uint64_t *out_ns) {
  adsp_periodic_cfg_t c = { sr, frames, 0u, p_ns, 0, NULL, 0u }; return period_offset_checked(&c, p_idx, out_ns);
}
