/* tests/audio_rt/linux_rt_driver.c -- minimal C vtable & bad-callback bridge for
 * tests/audio_rt/linux_rt_driver.aln (exercises all 4 Wave 1 certified kernels through
 * ext/audio_rt/linux/adsp_linux_periodic.c under LD_PRELOAD interposer or RTSan). */
#include <stdint.h>
#include <stdlib.h>
#include <string.h>

#include "adsp_abi.h"
#include "linux/adsp_linux_periodic.h"

#include "adsp_w1_gain_mix.h"
#include "adsp_w1_biquad8.h"
#include "adsp_w2_svf16.h"
#include "adsp_w1_delay.h"

#define BIND_OPS(P, NAME, REPLAY) \
  { (NAME), P##_abi_version, P##_layout_hash, P##_slab_bytes, P##_slab_align, \
    P##_channels_in, P##_channels_out, P##_max_frames, P##_init, P##_prefault, \
    P##_ring_push_n, P##_process, P##_position, (REPLAY), NULL }

static void *volatile g_bad_sink = NULL;

static int32_t bad_cb_process(void *slab, const float *const *in, float *const *out, uint32_t frames) {
  (void)slab; (void)in; (void)out; (void)frames;
  void *p = malloc(64);
  g_bad_sink = p;
  if (p) ((volatile unsigned char *)p)[0] = 1;
  return ADSP_OK;
}

static int32_t replay_gain_mix(void *slab, uint32_t sr, void *ctx) {
  (void)sr; (void)ctx;
  if (adsp_w1_gain_mix_param_set(slab, 0u, 0.75) != ADSP_OK) return ADSP_ERR_ARG;
  return adsp_w1_gain_mix_param_set(slab, 1u, 0.50);
}

static int32_t replay_biquad8(void *slab, uint32_t sr, void *ctx) {
  (void)sr; (void)ctx;
  double coeffs[40];
  for (int s = 0; s < 8; s++) {
    coeffs[s * 5 + 0] = 0.25; coeffs[s * 5 + 1] = 0.50; coeffs[s * 5 + 2] = 0.25;
    coeffs[s * 5 + 3] = -0.20; coeffs[s * 5 + 4] = 0.05;
  }
  return adsp_w1_biquad8_bank_set(slab, 0u, coeffs, 40u);
}

static int32_t replay_svf16(void *slab, uint32_t sr, void *ctx) {
  (void)sr; (void)ctx;
  if (adsp_w2_svf16_param_set(slab, 0u, 0.20) != ADSP_OK) return ADSP_ERR_ARG;
  return adsp_w2_svf16_param_set(slab, 1u, 0.70);
}

static int32_t replay_delay(void *slab, uint32_t sr, void *ctx) {
  (void)sr; (void)ctx;
  if (adsp_w1_delay_param_set(slab, 0u, 64.5) != ADSP_OK) return ADSP_ERR_ARG;
  return adsp_w1_delay_param_set(slab, 1u, 0.35);
}

/* Run kernel kind (0=gain_mix, 1=biquad8, 2=svf16, 3=delay, 4=bad_cb) through adsp_linux_periodic_run.
 * out_u64[14]: 0=used_fifo, 1=interpose, 2=periods_done, 3=cb_err, 4=prod_pushed, 5=prod_err,
 * 6=final_pos, 7=p50, 8=p99, 9=max, 10=cpu, 11=minflt, 12=majflt, 13=fnv1a. */
int32_t adsp_lrt_run(int32_t kind, uint32_t periods, const uint32_t *ev_targets,
                     const double *ev_vals, uint32_t ev_cnt, uint64_t *out_u64, float *out_peak) {
  adsp_kernel_ops_t table[4] = {
    BIND_OPS(adsp_w1_gain_mix, "adsp_w1_gain_mix", replay_gain_mix),
    BIND_OPS(adsp_w1_biquad8,  "adsp_w1_biquad8",  replay_biquad8),
    BIND_OPS(adsp_w2_svf16,    "adsp_w2_svf16",    replay_svf16),
    BIND_OPS(adsp_w1_delay,    "adsp_w1_delay",    replay_delay),
  };
  adsp_kernel_ops_t ops = (kind == 4) ? table[0] : table[kind & 3];
  if (kind == 4) { ops.name = "adsp_bad_malloc_cb"; ops.process = bad_cb_process; }
  struct adsp_event evs[16];
  if (ev_cnt > 16u) ev_cnt = 16u;
  memset(evs, 0, sizeof(evs));
  for (uint32_t i = 0; i < ev_cnt; i++) {
    evs[i].kind = ADSP_EV_PARAM; evs[i].flags = ADSP_EV_FLAG_SINGLE;
    evs[i].target = ev_targets[i]; evs[i].when = 0u; evs[i].value = ev_vals[i];
  }
  adsp_periodic_cfg_t cfg;
  memset(&cfg, 0, sizeof(cfg));
  cfg.sample_rate = 48000u; cfg.frames = 128u; cfg.periods = periods;
  cfg.period_ns_override = 1000000u; cfg.fifo_priority = 50;
  cfg.producer_events = (ev_cnt > 0u) ? evs : NULL;
  cfg.producer_event_count = ev_cnt;
  adsp_periodic_result_t r;
  int32_t rc = adsp_linux_periodic_run(&ops, &cfg, &r);
  if (out_u64) {
    out_u64[0] = (uint64_t)r.used_sched_fifo; out_u64[1] = (uint64_t)r.interposer_active;
    out_u64[2] = r.periods_completed; out_u64[3] = r.callback_errors;
    out_u64[4] = r.producer_pushed; out_u64[5] = r.producer_errors;
    out_u64[6] = r.final_position; out_u64[7] = r.p50_exec_ns; out_u64[8] = r.p99_exec_ns;
    out_u64[9] = r.max_exec_ns; out_u64[10] = r.total_cpu_ns;
    out_u64[11] = (uint64_t)r.rt_minflt; out_u64[12] = (uint64_t)r.rt_majflt;
    out_u64[13] = r.output_fnv1a;
  }
  if (out_peak) *out_peak = r.max_abs_output;
  return rc;
}
