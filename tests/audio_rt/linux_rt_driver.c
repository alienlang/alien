/* tests/audio_rt/linux_rt_driver.c -- layout assertions and the allocating bad callback for
 * tests/audio_rt/linux_rt_driver.aln, which builds every kernel vtable itself. The callback must
 * reach the real malloc on the harness audio thread; see the driver header for why Alien cannot. */
#include <stddef.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
#include "linux/adsp_linux_periodic.h"
#include "adsp_w1_gain_mix.h"
#include "adsp_w1_biquad8.h"
#include "adsp_w2_svf16.h"
#include "adsp_w1_delay.h"
#define OC(f, v) (offsetof(adsp_periodic_cfg_t, f) == (v))
#define OR(f, v) (offsetof(adsp_periodic_result_t, f) == (v))
#define OK(f, v) (offsetof(adsp_kernel_ops_t, f) == (v))
_Static_assert(sizeof(adsp_periodic_cfg_t) == 40 && sizeof(adsp_periodic_result_t) == 128 && sizeof(struct adsp_event) == 24 &&
               sizeof(adsp_kernel_ops_t) == 120 && ADSP_ERR_ARG == -2 &&
               OC(sample_rate, 0) && OC(frames, 4) && OC(periods, 8) && OC(period_ns_override, 12) && OC(fifo_priority, 16) && OC(producer_events, 24) && OC(producer_event_count, 32) &&
               OR(used_sched_fifo, 4) && OR(interposer_active, 12) && OR(periods_completed, 16) && OR(callback_errors, 20) && OR(producer_pushed, 28) && OR(producer_errors, 36) &&
               OR(final_position, 40) && OR(p50_exec_ns, 56) && OR(p99_exec_ns, 64) && OR(max_exec_ns, 72) && OR(total_cpu_ns, 88) && OR(rt_minflt, 96) && OR(rt_majflt, 104) &&
               OR(max_abs_output, 112) && OR(output_fnv1a, 120) &&
               OK(name, 0) && OK(abi_version, 8) && OK(layout_hash, 16) && OK(slab_bytes, 24) && OK(slab_align, 32) &&
               OK(channels_in, 40) && OK(channels_out, 48) && OK(max_frames, 56) && OK(init, 64) && OK(prefault, 72) &&
               OK(ring_push_n, 80) && OK(process, 88) && OK(position, 96) && OK(replay_setup, 104) && OK(user_ctx, 112) &&
               offsetof(struct adsp_event, kind) == 0 && offsetof(struct adsp_event, target) == 4 &&
               offsetof(struct adsp_event, when) == 8 && offsetof(struct adsp_event, group) == 12 &&
               offsetof(struct adsp_event, value) == 16, "linux_rt_driver ABI layout mismatch");

static void *volatile g_bad_sink = NULL;
static int32_t bad_cb(void *s, const float *const *i, float *const *o, uint32_t f) {
  (void)s; (void)i; (void)o; (void)f;
  void *p = malloc(64); g_bad_sink = p; if (p) ((volatile unsigned char *)p)[0] = 1; return ADSP_OK;
}
void *adsp_lrt_bad_cb(void) { void *p = NULL; int32_t (*fn)(void *, const float *const *, float *const *, uint32_t) = bad_cb; memcpy(&p, &fn, sizeof(p)); return p; }

/* Hidden-visibility kernel addresses in vtable order; Alien assembles and owns the vtable itself. */
#define K(p) { (const void *)p##_abi_version, (const void *)p##_layout_hash, (const void *)p##_slab_bytes, \
  (const void *)p##_slab_align, (const void *)p##_channels_in, (const void *)p##_channels_out, \
  (const void *)p##_max_frames, (const void *)p##_init, (const void *)p##_prefault, \
  (const void *)p##_ring_push_n, (const void *)p##_process, (const void *)p##_position }
const void *const *adsp_lrt_kernel(int32_t kind) {
  static const void *const t[4][12] = { K(adsp_w1_gain_mix), K(adsp_w1_biquad8), K(adsp_w2_svf16), K(adsp_w1_delay) };
  return t[(kind >= 0 && kind < 4) ? kind : 0];
}
