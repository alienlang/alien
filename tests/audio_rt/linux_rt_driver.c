/* tests/audio_rt/linux_rt_driver.c -- driver exercising all four Wave 1 certified kernels through
 * ext/audio_rt/linux/adsp_linux_periodic.c under the LD_PRELOAD RT-safety interposer (or RTSan).
 * Also provides `--bad-callback` to prove the periodic harness genuinely brackets `ops->process`.
 */
#include <math.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "adsp_abi.h"
#include "linux/adsp_linux_periodic.h"

#include "adsp_w1_gain_mix.h"
#include "adsp_w1_biquad8.h"
#include "adsp_w2_svf16.h"
#include "adsp_w1_delay.h"

#define BIND_OPS(P, NAME, REPLAY) \
  { \
    (NAME), \
    P##_abi_version, \
    P##_layout_hash, \
    P##_slab_bytes, \
    P##_slab_align, \
    P##_channels_in, \
    P##_channels_out, \
    P##_max_frames, \
    P##_init, \
    P##_prefault, \
    P##_ring_push_n, \
    P##_process, \
    P##_position, \
    (REPLAY), \
    NULL \
  }

static void *volatile g_bad_sink = NULL;

/* Deliberately RT-unsafe callback for `--bad-callback` bracketing verification (design section 6.7). */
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
  if (adsp_w1_gain_mix_param_set(slab, 1u, 0.50) != ADSP_OK) return ADSP_ERR_ARG;
  return ADSP_OK;
}

static int32_t replay_biquad8(void *slab, uint32_t sr, void *ctx) {
  (void)sr; (void)ctx;
  double coeffs[40];
  for (int s = 0; s < 8; s++) {
    coeffs[s * 5 + 0] = 0.25;
    coeffs[s * 5 + 1] = 0.50;
    coeffs[s * 5 + 2] = 0.25;
    coeffs[s * 5 + 3] = -0.20;
    coeffs[s * 5 + 4] = 0.05;
  }
  return adsp_w1_biquad8_bank_set(slab, 0u, coeffs, 40u);
}

static int32_t replay_svf16(void *slab, uint32_t sr, void *ctx) {
  (void)sr; (void)ctx;
  if (adsp_w2_svf16_param_set(slab, 0u, 0.20) != ADSP_OK) return ADSP_ERR_ARG;
  if (adsp_w2_svf16_param_set(slab, 1u, 0.70) != ADSP_OK) return ADSP_ERR_ARG;
  return ADSP_OK;
}

static int32_t replay_delay(void *slab, uint32_t sr, void *ctx) {
  (void)sr; (void)ctx;
  if (adsp_w1_delay_param_set(slab, 0u, 64.5) != ADSP_OK) return ADSP_ERR_ARG;
  if (adsp_w1_delay_param_set(slab, 1u, 0.35) != ADSP_OK) return ADSP_ERR_ARG;
  return ADSP_OK;
}

static int run_one(const adsp_kernel_ops_t *ops,
                   const struct adsp_event *evs,
                   uint32_t ev_cnt,
                   uint32_t periods,
                   int require_interpose,
                   uint64_t *out_fnv) {
  adsp_periodic_cfg_t cfg;
  memset(&cfg, 0, sizeof(cfg));
  cfg.sample_rate = 48000u;
  cfg.frames = 128u;
  cfg.periods = periods;
  cfg.period_ns_override = 1000000u; /* 1 ms period for fast CI turnaround */
  cfg.fifo_priority = 50;
  cfg.producer_events = evs;
  cfg.producer_event_count = ev_cnt;

  adsp_periodic_result_t res;
  int32_t rc = adsp_linux_periodic_run(ops, &cfg, &res);
  if (rc != 0) {
    fprintf(stderr, "[FAIL] linux_rt_driver: %s periodic run returned %d\n", ops->name, rc);
    return 1;
  }
  if (require_interpose && !res.interposer_active) {
    fprintf(stderr, "[FAIL] linux_rt_driver: %s expected LD_PRELOAD interposer active\n", ops->name);
    return 1;
  }
  if (res.periods_completed != periods || res.callback_errors != 0u) {
    fprintf(stderr, "[FAIL] linux_rt_driver: %s completed=%u/%u errors=%u\n",
            ops->name, res.periods_completed, periods, res.callback_errors);
    return 1;
  }
  if (res.producer_errors != 0u || res.producer_pushed != ev_cnt) {
    fprintf(stderr, "[FAIL] linux_rt_driver: %s producer pushed=%u want=%u errors=%u\n",
            ops->name, res.producer_pushed, ev_cnt, res.producer_errors);
    return 1;
  }
  uint32_t want_pos = periods * cfg.frames;
  if (res.final_position != want_pos) {
    fprintf(stderr, "[FAIL] linux_rt_driver: %s position=%u want=%u\n",
            ops->name, res.final_position, want_pos);
    return 1;
  }
  if (res.rt_majflt != 0) {
    fprintf(stderr, "[FAIL] linux_rt_driver: %s had %ld major page faults during RT loop\n",
            ops->name, res.rt_majflt);
    return 1;
  }
  if (!(res.max_abs_output > 1e-4f) || !isfinite(res.max_abs_output)) {
    fprintf(stderr, "[FAIL] linux_rt_driver: %s invalid output peak %.6f\n",
            ops->name, (double)res.max_abs_output);
    return 1;
  }
  if (out_fnv) *out_fnv = res.output_fnv1a;
  printf("[OK] periodic %-16s policy=%s interpose=%d periods=%u pos=%u p50=%llu ns p99=%llu ns max=%llu ns cpu=%llu ns minflt=%ld majflt=%ld pushed=%u peak=%.4f fnv=%016llx\n",
         ops->name,
         res.used_sched_fifo ? "SCHED_FIFO" : "SCHED_OTHER",
         res.interposer_active,
         res.periods_completed,
         res.final_position,
         (unsigned long long)res.p50_exec_ns,
         (unsigned long long)res.p99_exec_ns,
         (unsigned long long)res.max_exec_ns,
         (unsigned long long)res.total_cpu_ns,
         res.rt_minflt,
         res.rt_majflt,
         res.producer_pushed,
         (double)res.max_abs_output,
         (unsigned long long)res.output_fnv1a);
  return 0;
}

int main(int argc, char **argv) {
  int require_interpose = 0;
  int bad_callback = 0;
  uint32_t periods = 48u;
  for (int i = 1; i < argc; i++) {
    if (strcmp(argv[i], "--require-interpose") == 0) {
      require_interpose = 1;
    } else if (strcmp(argv[i], "--bad-callback") == 0) {
      bad_callback = 1;
    } else if (strcmp(argv[i], "--periods") == 0 && i + 1 < argc) {
      periods = (uint32_t)strtoul(argv[++i], NULL, 10);
      if (periods == 0u) periods = 48u;
    }
  }

  adsp_kernel_ops_t ops_gain = BIND_OPS(adsp_w1_gain_mix, "adsp_w1_gain_mix", replay_gain_mix);
  adsp_kernel_ops_t ops_bq8  = BIND_OPS(adsp_w1_biquad8,  "adsp_w1_biquad8",  replay_biquad8);
  adsp_kernel_ops_t ops_svf  = BIND_OPS(adsp_w2_svf16,    "adsp_w2_svf16",    replay_svf16);
  adsp_kernel_ops_t ops_dly  = BIND_OPS(adsp_w1_delay,    "adsp_w1_delay",    replay_delay);

  if (bad_callback) {
    adsp_kernel_ops_t ops_bad = ops_gain;
    ops_bad.name = "adsp_bad_malloc_cb";
    ops_bad.process = bad_cb_process;
    adsp_periodic_cfg_t cfg;
    memset(&cfg, 0, sizeof(cfg));
    cfg.sample_rate = 48000u;
    cfg.frames = 128u;
    cfg.periods = 4u;
    cfg.period_ns_override = 1000000u;
    cfg.fifo_priority = 50;
    adsp_periodic_result_t res;
    (void)adsp_linux_periodic_run(&ops_bad, &cfg, &res);
    return 0; /* Interposer / RTSan must have aborted before reaching here. */
  }

  struct adsp_event gain_evs[4];
  memset(gain_evs, 0, sizeof(gain_evs));
  for (uint32_t i = 0; i < 4u; i++) {
    gain_evs[i].kind = ADSP_EV_PARAM;
    gain_evs[i].flags = ADSP_EV_FLAG_SINGLE;
    gain_evs[i].target = i & 1u;
    gain_evs[i].when = 0u; /* Producer reads live position() and stamps pos + frames. */
    gain_evs[i].value = 1.50 + 0.10 * (double)i;
  }

  struct adsp_event svf_evs[4];
  memset(svf_evs, 0, sizeof(svf_evs));
  for (uint32_t i = 0; i < 4u; i++) {
    svf_evs[i].kind = ADSP_EV_PARAM;
    svf_evs[i].flags = ADSP_EV_FLAG_SINGLE;
    svf_evs[i].target = 0u;
    svf_evs[i].when = 0u;
    svf_evs[i].value = 0.15 + 0.05 * (double)i;
  }

  struct adsp_event dly_evs[4];
  memset(dly_evs, 0, sizeof(dly_evs));
  for (uint32_t i = 0; i < 4u; i++) {
    dly_evs[i].kind = ADSP_EV_PARAM;
    dly_evs[i].flags = ADSP_EV_FLAG_SINGLE;
    dly_evs[i].target = 0u;
    dly_evs[i].when = 0u;
    dly_evs[i].value = 32.0 + 16.0 * (double)i;
  }

  int fails = 0;
  uint64_t fnv_static = 0ull, fnv_events = 0ull;
  fails += run_one(&ops_gain, NULL,     0u, periods, require_interpose, &fnv_static);
  fails += run_one(&ops_gain, gain_evs, 4u, periods, require_interpose, &fnv_events);
  if (fails == 0 && fnv_static == fnv_events) {
    fprintf(stderr, "[FAIL] linux_rt_driver: gain_mix producer events had no effect on rendered output\n");
    fails++;
  }
  fails += run_one(&ops_bq8,  NULL,     0u, periods, require_interpose, NULL);
  fails += run_one(&ops_svf,  svf_evs,  4u, periods, require_interpose, NULL);
  fails += run_one(&ops_dly,  dly_evs,  4u, periods, require_interpose, NULL);
  return fails == 0 ? 0 : 1;
}
