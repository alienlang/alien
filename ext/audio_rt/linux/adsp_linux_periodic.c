/* Linux thread, clock and kernel callback adapter for the periodic Alien-S leaves. */
#define _GNU_SOURCE
#include "adsp_linux_periodic.h"
#include <adsp_linux_periodic_leaf_s.h>
#include <adsp_shim_leaf_s.h>

#if defined(__BYTE_ORDER__) && defined(__ORDER_LITTLE_ENDIAN__) && __BYTE_ORDER__ != __ORDER_LITTLE_ENDIAN__
#error "adsp_linux_periodic requires a little-endian target"
#endif
#include <dlfcn.h>
#include <errno.h>
#include <math.h>
#include <pthread.h>
#include <sched.h>
#include <stdatomic.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/resource.h>
#include <time.h>

typedef void (*adsp_cb_hook_fn)(void);
typedef int32_t (*adsp_process_fn)(void *, const float *const *, float *const *, uint32_t);

_Static_assert(sizeof(void *) == 8 && sizeof(float) == 4 && sizeof(struct timespec) == sizeof(periodic_timespec) &&
               sizeof(time_t) == 8 && sizeof(long) == 8 && sizeof(int) == 4 &&
               offsetof(struct timespec, tv_nsec) == offsetof(periodic_timespec, tv_nsec) &&
               offsetof(struct timespec, tv_sec) == offsetof(periodic_timespec, tv_sec) &&
               ADSP_OK == 0 && ADSP_ERR_FULL == -3, "periodic leaf ABI mismatch");

#define CHECK_REPORT(field) \
  _Static_assert(offsetof(adsp_periodic_result_t, field) == offsetof(periodic_report, field), "periodic report ABI mismatch")
_Static_assert(sizeof(adsp_periodic_result_t) == sizeof(periodic_report), "periodic report size mismatch");
CHECK_REPORT(status); CHECK_REPORT(used_sched_fifo); CHECK_REPORT(sched_policy); CHECK_REPORT(periods_completed);
CHECK_REPORT(callback_errors); CHECK_REPORT(missed_deadlines); CHECK_REPORT(final_position);
CHECK_REPORT(producer_pushed); CHECK_REPORT(producer_full); CHECK_REPORT(producer_errors);
CHECK_REPORT(min_exec_ns); CHECK_REPORT(p50_exec_ns); CHECK_REPORT(p99_exec_ns); CHECK_REPORT(max_exec_ns);
CHECK_REPORT(max_wake_jitter_ns); CHECK_REPORT(total_cpu_ns); CHECK_REPORT(rt_minflt); CHECK_REPORT(rt_majflt);
CHECK_REPORT(max_abs_output); CHECK_REPORT(output_fnv1a);
#undef CHECK_REPORT

typedef struct producer_ctx {
  const adsp_kernel_ops_t *ops;
  void *slab;
  const struct adsp_event *events;
  uint32_t event_count, frames;
  _Atomic int *stop_flag;
  periodic_producer counts;
} producer_ctx_t;

typedef struct audio_thread_ctx {
  const adsp_kernel_ops_t *ops;
  const adsp_periodic_cfg_t *cfg;
  void *slab;
  const float *const *in_ptrs;
  float *const *out_ptrs;
  uint32_t ch_out;
  adsp_periodic_sample_t *samples;
  adsp_cb_hook_fn enter_cb, leave_cb;
  periodic_audio telemetry;
} audio_thread_ctx_t;

static uint64_t fnv1a_f32_buf(uint64_t h, const float *buf, uint32_t n, float *max_abs) {
  return (uint64_t)adsp_s_sh_fnv1a_f32((int64_t)h, (const uint32_t *)(const void *)buf, (int64_t)n, (uint32_t *)(void *)max_abs);
}
static const char *policy_name(int pol) {
  return (pol == SCHED_FIFO) ? "SCHED_FIFO" : (pol == SCHED_RR ? "SCHED_RR" : (pol == SCHED_OTHER ? "SCHED_OTHER" : "OTHER"));
}

static int32_t invoke_process_cb(adsp_process_fn fn, void *slab, const float *const *in, float *const *out, uint32_t frames)
#if defined(ADSP_USE_RTSAN) && ADSP_USE_RTSAN && defined(__clang__)
[[clang::nonblocking]]
#endif
{ return fn(slab, in, out, frames); }

static void *producer_thread_main(void *arg) {
  producer_ctx_t *p = (producer_ctx_t *)arg;
  struct timespec pause = {0, 200000};
  while (!atomic_load_explicit(p->stop_flag, memory_order_acquire) && p->counts.pushed < p->event_count) {
    struct adsp_event ev = p->events[p->counts.pushed];
    uint32_t cur_pos = 0u;
    if (ev.when == 0u && p->ops->position && p->ops->position(p->slab, &cur_pos) == ADSP_OK) ev.when = cur_pos + p->frames;
    if (adsp_s_periodic_push_result(&p->counts, p->ops->ring_push_n(p->slab, &ev, 1u)) < 0) break;
    clock_nanosleep(CLOCK_MONOTONIC, 0, &pause, NULL);
  }
  return NULL;
}

static void *audio_thread_main(void *arg) {
  audio_thread_ctx_t *ctx = (audio_thread_ctx_t *)arg;
  const adsp_periodic_cfg_t *cfg = ctx->cfg;
  const adsp_kernel_ops_t *ops = ctx->ops;
  periodic_audio *rt = &ctx->telemetry;

  struct sched_param sp = { .sched_priority = cfg->fifo_priority };
  if (cfg->fifo_priority > 0) {
    int sr = pthread_setschedparam(pthread_self(), SCHED_FIFO, &sp);
    if (sr == 0) { rt->used_sched_fifo = 1; rt->sched_policy = SCHED_FIFO; }
    else {
      if (pthread_getschedparam(pthread_self(), &rt->sched_policy, &sp) != 0) rt->sched_policy = SCHED_OTHER;
      fprintf(stderr, "[WARN] adsp_linux_periodic (%s): SCHED_FIFO priority %d unavailable (%s); running on %s (development indicator only)\n",
              ops->name ? ops->name : "kernel", cfg->fifo_priority, strerror(sr), policy_name(rt->sched_policy));
    }
  } else {
    if (pthread_getschedparam(pthread_self(), &rt->sched_policy, &sp) != 0) rt->sched_policy = SCHED_OTHER;
    fprintf(stderr, "[WARN] adsp_linux_periodic (%s): SCHED_FIFO disabled (fifo_priority=%d); running on %s (development indicator only)\n",
            ops->name ? ops->name : "kernel", cfg->fifo_priority, policy_name(rt->sched_policy));
  }

  memset(ctx->samples, 0, (size_t)cfg->periods * sizeof(*ctx->samples));
  struct timespec now;
  if (clock_gettime(CLOCK_MONOTONIC, &now) != 0) { rt->status = -20; return NULL; }
  uint64_t sched[sizeof(periodic_schedule) / sizeof(uint64_t)];
  int64_t now_ns = adsp_s_periodic_to_ns(now.tv_sec, now.tv_nsec);
  if (adsp_s_sh_periodic_base_ns(cfg->sample_rate, cfg->frames, cfg->periods, cfg->period_ns_override, now_ns, sched) != 0) {
    rt->status = -21; return NULL;
  }
  struct rusage ru0 = {0}, ru1 = {0};
  if (getrusage(RUSAGE_THREAD, &ru0) != 0) { rt->status = -22; return NULL; }

  uint64_t hash = 14695981039346656037ull;
  float max_abs = 0.0f;
  for (; rt->periods_completed < cfg->periods; rt->periods_completed++) {
    struct timespec target, clocks[sizeof(periodic_clocks) / sizeof(struct timespec)];
    adsp_s_periodic_next_ret_t period = adsp_s_periodic_next(sched, (uint8_t *)&target, sizeof(target));
    int sr;
    do { sr = clock_nanosleep(CLOCK_MONOTONIC, TIMER_ABSTIME, &target, NULL); } while (sr == EINTR);
    if (sr != 0) { rt->status = -23; break; }
    if (clock_gettime(CLOCK_MONOTONIC, &clocks[0]) != 0 || clock_gettime(CLOCK_THREAD_CPUTIME_ID, &clocks[2]) != 0) { rt->status = -24; break; }
    if (ctx->enter_cb) ctx->enter_cb();
    int32_t rc = invoke_process_cb(ops->process, ctx->slab, ctx->in_ptrs, ctx->out_ptrs, cfg->frames);
    if (ctx->leave_cb) ctx->leave_cb();
    if (clock_gettime(CLOCK_THREAD_CPUTIME_ID, &clocks[3]) != 0 || clock_gettime(CLOCK_MONOTONIC, &clocks[1]) != 0) { rt->status = -25; break; }
    if (rc != ADSP_OK) adsp_s_periodic_clear_outputs((const uint64_t *)ctx->out_ptrs, ctx->ch_out, cfg->frames);
    (void)adsp_s_periodic_record((uint8_t *)&ctx->samples[rt->periods_completed], sizeof(*ctx->samples),
                                 (const uint8_t *)clocks, sizeof(clocks), period.v0, period.v1, rc);
    for (uint32_t c = 0u; c < ctx->ch_out; c++) hash = fnv1a_f32_buf(hash, ctx->out_ptrs[c], cfg->frames, &max_abs);
  }
  if (getrusage(RUSAGE_THREAD, &ru1) == 0)
    adsp_s_periodic_faults(rt, ru0.ru_minflt, ru1.ru_minflt, ru0.ru_majflt, ru1.ru_majflt);
  else if (rt->status == 0) rt->status = -26;
  memcpy(&rt->peak_bits, &max_abs, sizeof(max_abs));
  rt->output_fnv1a = hash;
  return NULL;
}

int32_t adsp_linux_periodic_run(const adsp_kernel_ops_t *ops, const adsp_periodic_cfg_t *cfg,
                                adsp_periodic_result_t *out_res) {
  if (!ops || !cfg || !out_res) return -1;
  memset(out_res, 0, sizeof(*out_res));
  if (!ops->slab_bytes || !ops->slab_align || !ops->channels_in || !ops->channels_out ||
      !ops->max_frames || !ops->init || !ops->prefault || !ops->process) return (out_res->status = -1);
  int32_t bounds = (int32_t)adsp_s_periodic_validate_cfg(cfg->sample_rate, cfg->frames, cfg->periods);
  if (bounds == 0) bounds = (int32_t)adsp_s_periodic_validate_frames(cfg->frames, ops->max_frames());
  if (bounds != 0) return (out_res->status = bounds);

  adsp_cb_hook_fn enter_cb = NULL, leave_cb = NULL;
  void *se = dlsym(RTLD_DEFAULT, "adsp_rt_enter_callback"), *sl = dlsym(RTLD_DEFAULT, "adsp_rt_leave_callback");
  memcpy(&enter_cb, &se, sizeof(enter_cb)); memcpy(&leave_cb, &sl, sizeof(leave_cb));
  if (enter_cb && leave_cb) out_res->interposer_active = 1;

  size_t slab_bytes = ops->slab_bytes(), slab_align = (size_t)adsp_s_periodic_slab_align(slab_bytes, ops->slab_align());
  void *slab = NULL;
  if (!slab_align || posix_memalign(&slab, slab_align, slab_bytes) != 0 || !slab) return (out_res->status = -4);
  memset(slab, 0, slab_bytes);

  uint32_t ch_in = ops->channels_in(), ch_out = ops->channels_out();
  float **in_bufs = (float **)calloc(ch_in > 0u ? ch_in : 1u, sizeof(float *));
  const float **in_views = (const float **)calloc(ch_in > 0u ? ch_in : 1u, sizeof(const float *));
  float **out_bufs = (float **)calloc(ch_out > 0u ? ch_out : 1u, sizeof(float *));
  adsp_periodic_sample_t *samples = calloc(cfg->periods, sizeof(*samples));
  uint64_t *execs = (uint64_t *)calloc(cfg->periods, sizeof(uint64_t));
  int alloc_ok = (in_bufs && in_views && out_bufs && samples && execs);
  for (uint32_t c = 0u; alloc_ok && c < ch_in; c++) {
    void *mem = NULL;
    if (posix_memalign(&mem, 64u, (size_t)cfg->frames * sizeof(float)) != 0 || !mem) alloc_ok = 0;
    else {
      in_bufs[c] = (float *)mem; in_views[c] = in_bufs[c];
      for (uint32_t i = 0u; i < cfg->frames; i++) in_bufs[c][i] = 0.25f * sinf(0.05f * (float)(i + 1u) * (float)(c + 1u));
    }
  }
  for (uint32_t c = 0u; alloc_ok && c < ch_out; c++) {
    void *mem = NULL;
    if (posix_memalign(&mem, 64u, (size_t)cfg->frames * sizeof(float)) != 0 || !mem) alloc_ok = 0;
    else { out_bufs[c] = (float *)mem; memset(out_bufs[c], 0, (size_t)cfg->frames * sizeof(float)); }
  }
  if (!alloc_ok) { out_res->status = -5; goto cleanup; }
  if (ops->init(slab, cfg->sample_rate) != ADSP_OK) { out_res->status = -6; goto cleanup; }
  if (ops->replay_setup && ops->replay_setup(slab, cfg->sample_rate, ops->user_ctx) != ADSP_OK) { out_res->status = -7; goto cleanup; }
  if (ops->prefault(slab) != ADSP_OK) { out_res->status = -13; goto cleanup; }
  if (ops->process(slab, in_views, out_bufs, cfg->frames) != ADSP_OK) { out_res->status = -8; goto cleanup; }
  adsp_s_periodic_clear_outputs((const uint64_t *)out_bufs, ch_out, cfg->frames);
  if (ops->init(slab, cfg->sample_rate) != ADSP_OK) { out_res->status = -9; goto cleanup; }
  if (ops->replay_setup && ops->replay_setup(slab, cfg->sample_rate, ops->user_ctx) != ADSP_OK) { out_res->status = -10; goto cleanup; }

  int old_cancel = 0;
  (void)pthread_setcancelstate(PTHREAD_CANCEL_DISABLE, &old_cancel);
  _Atomic int stop_prod = 0;
  pthread_t prod_tid, audio_tid;
  int has_prod = (cfg->producer_events && cfg->producer_event_count > 0u && ops->ring_push_n);
  producer_ctx_t pctx = { ops, slab, cfg->producer_events, cfg->producer_event_count, cfg->frames, &stop_prod, {0} };
  if (has_prod && pthread_create(&prod_tid, NULL, producer_thread_main, &pctx) != 0) {
    (void)pthread_setcancelstate(old_cancel, NULL); out_res->status = -11; goto cleanup;
  }
  audio_thread_ctx_t actx = { .ops = ops, .cfg = cfg, .slab = slab, .in_ptrs = in_views, .out_ptrs = out_bufs,
                              .ch_out = ch_out, .samples = samples, .enter_cb = enter_cb, .leave_cb = leave_cb };
  if (pthread_create(&audio_tid, NULL, audio_thread_main, &actx) != 0) {
    if (has_prod) { atomic_store_explicit(&stop_prod, 1, memory_order_release); (void)pthread_join(prod_tid, NULL); }
    (void)pthread_setcancelstate(old_cancel, NULL); out_res->status = -12; goto cleanup;
  }
  periodic_report *report = (periodic_report *)out_res;
  int audio_join_rc = pthread_join(audio_tid, NULL), prod_join_rc = 0;
  if (has_prod) {
    atomic_store_explicit(&stop_prod, 1, memory_order_release);
    prod_join_rc = pthread_join(prod_tid, NULL);
    adsp_s_periodic_publish_pushes(report, &pctx.counts);
  }
  (void)pthread_setcancelstate(old_cancel, NULL);
  if (audio_join_rc != 0 || prod_join_rc != 0) { out_res->status = -14; goto cleanup; }

  uint32_t final_pos = 0u;
  int pos_ok = (!ops->position || ops->position(slab, &final_pos) == ADSP_OK);
  periodic_summary sum;
  uint64_t stk[16 * sizeof(periodic_select_frame) / sizeof(uint64_t)];
  (void)adsp_s_sh_periodic_stats((const uint8_t *)samples, (int64_t)((size_t)cfg->periods * sizeof(*samples)),
                                 actx.telemetry.periods_completed, execs, (uint64_t *)&sum, stk);
  (void)adsp_s_periodic_finish(report, &sum, &actx.telemetry, pos_ok, final_pos);

cleanup:
  if (in_bufs) { for (uint32_t c = 0u; c < ch_in; c++) free(in_bufs[c]); free(in_bufs); }
  free(in_views);
  if (out_bufs) { for (uint32_t c = 0u; c < ch_out; c++) free(out_bufs[c]); free(out_bufs); }
  free(samples); free(execs); free(slab);
  return out_res->status;
}
