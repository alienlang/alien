/* tests/audio_rt/linux_rt_driver.c -- minimal C vtable & bad-callback provider for
 * tests/audio_rt/linux_rt_driver.aln (all cfg/event/result packing lives in Pure Alien). */
#include <stddef.h>
#include <stdint.h>
#include <stdlib.h>
#include "adsp_abi.h"
#include "linux/adsp_linux_periodic.h"
#include "adsp_w1_gain_mix.h"
#include "adsp_w1_biquad8.h"
#include "adsp_w2_svf16.h"
#include "adsp_w1_delay.h"
#define OC(f, v) (offsetof(adsp_periodic_cfg_t, f) == (v))
#define OR(f, v) (offsetof(adsp_periodic_result_t, f) == (v))
_Static_assert(sizeof(adsp_periodic_cfg_t) == 40 && sizeof(adsp_periodic_result_t) == 128 && sizeof(struct adsp_event) == 24 &&
               OC(sample_rate, 0) && OC(frames, 4) && OC(periods, 8) && OC(period_ns_override, 12) && OC(fifo_priority, 16) && OC(producer_events, 24) && OC(producer_event_count, 32) &&
               OR(used_sched_fifo, 4) && OR(interposer_active, 12) && OR(periods_completed, 16) && OR(callback_errors, 20) && OR(producer_pushed, 28) && OR(producer_errors, 36) &&
               OR(final_position, 40) && OR(p50_exec_ns, 56) && OR(p99_exec_ns, 64) && OR(max_exec_ns, 72) && OR(total_cpu_ns, 88) && OR(rt_minflt, 96) && OR(rt_majflt, 104) &&
               OR(max_abs_output, 112) && OR(output_fnv1a, 120), "linux_rt_driver ABI layout mismatch");

#define BIND_OPS(P, N, R, PR) { (N), P##_abi_version, P##_layout_hash, P##_slab_bytes, P##_slab_align, \
  P##_channels_in, P##_channels_out, P##_max_frames, P##_init, P##_prefault, P##_ring_push_n, PR, P##_position, (R), NULL }

static void *volatile g_bad_sink = NULL;
static int32_t bad_cb(void *s, const float *const *i, float *const *o, uint32_t f) {
  (void)s; (void)i; (void)o; (void)f;
  void *p = malloc(64); g_bad_sink = p; if (p) ((volatile unsigned char *)p)[0] = 1; return ADSP_OK;
}
static int32_t rep_gm(void *s, uint32_t sr, void *u) { (void)sr; (void)u; return adsp_w1_gain_mix_param_set(s, 0u, 0.75) || adsp_w1_gain_mix_param_set(s, 1u, 0.50) ? ADSP_ERR_ARG : ADSP_OK; }
static int32_t rep_bq(void *s, uint32_t sr, void *u) {
  (void)sr; (void)u; double c[40];
  for (int i = 0; i < 8; i++) { c[i*5]=0.25; c[i*5+1]=0.50; c[i*5+2]=0.25; c[i*5+3]=-0.20; c[i*5+4]=0.05; }
  return adsp_w1_biquad8_bank_set(s, 0u, c, 40u);
}
static int32_t rep_svf(void *s, uint32_t sr, void *u) { (void)sr; (void)u; return adsp_w2_svf16_param_set(s, 0u, 0.20) || adsp_w2_svf16_param_set(s, 1u, 0.70) ? ADSP_ERR_ARG : ADSP_OK; }
static int32_t rep_dly(void *s, uint32_t sr, void *u) { (void)sr; (void)u; return adsp_w1_delay_param_set(s, 0u, 64.5) || adsp_w1_delay_param_set(s, 1u, 0.35) ? ADSP_ERR_ARG : ADSP_OK; }

const adsp_kernel_ops_t *adsp_lrt_ops(int32_t kind) {
  static const adsp_kernel_ops_t t[5] = {
    BIND_OPS(adsp_w1_gain_mix, "adsp_w1_gain_mix", rep_gm, adsp_w1_gain_mix_process),
    BIND_OPS(adsp_w1_biquad8,  "adsp_w1_biquad8",  rep_bq, adsp_w1_biquad8_process),
    BIND_OPS(adsp_w2_svf16,    "adsp_w2_svf16",    rep_svf, adsp_w2_svf16_process),
    BIND_OPS(adsp_w1_delay,    "adsp_w1_delay",    rep_dly, adsp_w1_delay_process),
    BIND_OPS(adsp_w1_gain_mix, "adsp_bad_malloc_cb", rep_gm, bad_cb)
  };
  return (kind >= 0 && kind < 5) ? &t[kind] : &t[0];
}
