/* ext/audio_rt/linux/adsp_linux_periodic.c -- Linux periodic real-time development and CI harness
 * (docs/ALIEN-AUDIO-DSP-DESIGN.md sections 4.2, 6.7, 8.4, and 8.6).
 */
#define _GNU_SOURCE
#include "adsp_linux_periodic.h"

#include <dlfcn.h>
#include <errno.h>
#include <limits.h>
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

typedef struct period_sample {
  uint64_t release_ns;
  uint64_t start_ns;
  uint64_t finish_ns;
  uint64_t deadline_ns;
  uint64_t cpu_ns;
  int32_t rc;
} period_sample_t;

typedef struct producer_ctx {
  const adsp_kernel_ops_t *ops;
  void *slab;
  const struct adsp_event *events;
  uint32_t event_count;
  uint32_t frames;
  _Atomic int *stop_flag;
  uint32_t pushed;
  uint32_t full;
  uint32_t errors;
} producer_ctx_t;

typedef struct audio_thread_ctx {
  const adsp_kernel_ops_t *ops;
  const adsp_periodic_cfg_t *cfg;
  void *slab;
  const float *const *in_ptrs;
  float *const *out_ptrs;
  uint32_t ch_in;
  uint32_t ch_out;
  period_sample_t *samples;
  adsp_cb_hook_fn enter_cb;
  adsp_cb_hook_fn leave_cb;
  int used_sched_fifo;
  int sched_policy;
  int32_t thread_err;
  uint32_t completed;
  uint32_t errors;
  uint32_t missed;
  long rt_minflt;
  long rt_majflt;
  float max_abs_output;
  uint64_t output_fnv1a;
} audio_thread_ctx_t;

static uint64_t ts_to_ns(const struct timespec *ts) {
  return (uint64_t)ts->tv_sec * 1000000000ull + (uint64_t)ts->tv_nsec;
}

static struct timespec ns_to_ts(uint64_t ns) {
  struct timespec ts;
  ts.tv_sec = (time_t)(ns / 1000000000ull);
  ts.tv_nsec = (long)(ns % 1000000000ull);
  return ts;
}

static int cmp_u64(const void *a, const void *b) {
  uint64_t x = *(const uint64_t *)a;
  uint64_t y = *(const uint64_t *)b;
  return (x < y) ? -1 : ((x > y) ? 1 : 0);
}

/* Standard bytewise 64-bit FNV-1a over the raw IEEE binary32 output bytes. */
static uint64_t fnv1a_f32_buf(uint64_t h, const float *buf, uint32_t n, float *max_abs) {
  for (uint32_t i = 0; i < n; i++) {
    float v = buf[i];
    float av = v < 0.0f ? -v : v;
    if (isnan(av) || av > *max_abs) *max_abs = av;
    unsigned char bytes[4];
    memcpy(bytes, &v, 4u);
    for (int b = 0; b < 4; b++) {
      h ^= (uint64_t)bytes[b];
      h *= 1099511628211ull;
    }
  }
  return h;
}

static const char *policy_name(int pol) {
  if (pol == SCHED_FIFO) return "SCHED_FIFO";
  if (pol == SCHED_RR) return "SCHED_RR";
  if (pol == SCHED_OTHER) return "SCHED_OTHER";
  return "OTHER";
}

/* Callback invocation helper: annotated [[clang::nonblocking]] when built with RealtimeSanitizer. */
#if defined(ADSP_USE_RTSAN) && ADSP_USE_RTSAN && defined(__clang__)
[[clang::nonblocking]]
#endif
static int32_t invoke_process_cb(adsp_process_fn fn,
                                 void *slab,
                                 const float *const *in,
                                 float *const *out,
                                 uint32_t frames) {
  return fn(slab, in, out, frames);
}

static void *producer_thread_main(void *arg) {
  producer_ctx_t *p = (producer_ctx_t *)arg;
  uint32_t idx = 0;
  struct timespec pause = {0, 200000}; /* 200 us between pushes */
  while (!atomic_load_explicit(p->stop_flag, memory_order_acquire) && idx < p->event_count) {
    struct adsp_event ev = p->events[idx];
    if (ev.when == 0u && p->ops->position != NULL) {
      uint32_t cur_pos = 0u;
      if (p->ops->position(p->slab, &cur_pos) == ADSP_OK) {
        ev.when = cur_pos + p->frames;
      }
    }
    int32_t rc = p->ops->ring_push_n(p->slab, &ev, 1u);
    if (rc == ADSP_OK) {
      p->pushed++;
      idx++;
    } else if (rc == ADSP_ERR_FULL) {
      p->full++;
    } else {
      p->errors++;
      break;
    }
    clock_nanosleep(CLOCK_MONOTONIC, 0, &pause, NULL);
  }
  return NULL;
}

static int period_offset_checked(const adsp_periodic_cfg_t *cfg, uint64_t idx, uint64_t *out) {
  if (cfg->period_ns_override > 0u) {
    if (idx > UINT64_MAX / (uint64_t)cfg->period_ns_override) return -1;
    *out = idx * (uint64_t)cfg->period_ns_override;
    return 0;
  }
  /* Exact cumulative frames * 1e9 / sample_rate avoids per-period truncation drift. */
  unsigned __int128 num = (unsigned __int128)idx * (unsigned __int128)cfg->frames * 1000000000ull;
  unsigned __int128 q = num / (unsigned __int128)cfg->sample_rate;
  if (q > (unsigned __int128)UINT64_MAX) return -1;
  *out = (uint64_t)q;
  return 0;
}

static uint64_t period_offset_ns(const adsp_periodic_cfg_t *cfg, uint64_t idx) {
  uint64_t out = 0ull;
  (void)period_offset_checked(cfg, idx, &out);
  return out;
}

static void *audio_thread_main(void *arg) {
  audio_thread_ctx_t *ctx = (audio_thread_ctx_t *)arg;
  const adsp_periodic_cfg_t *cfg = ctx->cfg;
  const adsp_kernel_ops_t *ops = ctx->ops;

  ctx->used_sched_fifo = 0;
  ctx->sched_policy = SCHED_OTHER;
  ctx->thread_err = 0;

  if (cfg->fifo_priority > 0) {
    struct sched_param sp;
    memset(&sp, 0, sizeof(sp));
    sp.sched_priority = cfg->fifo_priority;
    int sr = pthread_setschedparam(pthread_self(), SCHED_FIFO, &sp);
    if (sr == 0) {
      ctx->used_sched_fifo = 1;
      ctx->sched_policy = SCHED_FIFO;
    } else {
      int actual_pol = SCHED_OTHER;
      struct sched_param cur_sp;
      if (pthread_getschedparam(pthread_self(), &actual_pol, &cur_sp) == 0) {
        ctx->sched_policy = actual_pol;
      }
      fprintf(stderr,
              "[WARN] adsp_linux_periodic (%s): SCHED_FIFO priority %d unavailable (%s); "
              "running on %s (development indicator only)\n",
              ops->name ? ops->name : "kernel", cfg->fifo_priority, strerror(sr),
              policy_name(ctx->sched_policy));
    }
  } else {
    int actual_pol = SCHED_OTHER;
    struct sched_param cur_sp;
    if (pthread_getschedparam(pthread_self(), &actual_pol, &cur_sp) == 0) {
      ctx->sched_policy = actual_pol;
    }
    fprintf(stderr,
            "[WARN] adsp_linux_periodic (%s): SCHED_FIFO disabled (fifo_priority=%d); "
            "running on %s (development indicator only)\n",
            ops->name ? ops->name : "kernel", cfg->fifo_priority, policy_name(ctx->sched_policy));
  }

  /* Touch every sample record page before measuring RT faults. */
  memset(ctx->samples, 0, (size_t)cfg->periods * sizeof(period_sample_t));

  struct timespec now_ts;
  if (clock_gettime(CLOCK_MONOTONIC, &now_ts) != 0) {
    ctx->thread_err = -20;
    return NULL;
  }
  uint64_t first_span = 0ull;
  uint64_t total_span = 0ull;
  if (period_offset_checked(cfg, 1ull, &first_span) != 0 ||
      period_offset_checked(cfg, (uint64_t)cfg->periods + 1ull, &total_span) != 0) {
    ctx->thread_err = -21;
    return NULL;
  }
  if (first_span == 0ull) first_span = 1ull;
  uint64_t now_ns = ts_to_ns(&now_ts);
  if (first_span > UINT64_MAX - total_span || now_ns > UINT64_MAX - (first_span + total_span)) {
    ctx->thread_err = -21;
    return NULL;
  }
  uint64_t base_ns = now_ns + first_span;

  struct rusage ru0, ru1;
  memset(&ru0, 0, sizeof(ru0));
  memset(&ru1, 0, sizeof(ru1));
  if (getrusage(RUSAGE_THREAD, &ru0) != 0) {
    ctx->thread_err = -22;
    return NULL;
  }

  uint64_t hash = 14695981039346656037ull;
  float max_abs = 0.0f;

  for (uint32_t p = 0; p < cfg->periods; p++) {
    uint64_t release_ns = base_ns + period_offset_ns(cfg, (uint64_t)p);
    uint64_t deadline_ns = base_ns + period_offset_ns(cfg, (uint64_t)p + 1ull);
    struct timespec target = ns_to_ts(release_ns);

    int sr;
    do {
      sr = clock_nanosleep(CLOCK_MONOTONIC, TIMER_ABSTIME, &target, NULL);
    } while (sr == EINTR);
    if (sr != 0) {
      ctx->thread_err = -23;
      break;
    }

    struct timespec t_start, t_finish, c_start, c_finish;
    if (clock_gettime(CLOCK_MONOTONIC, &t_start) != 0 ||
        clock_gettime(CLOCK_THREAD_CPUTIME_ID, &c_start) != 0) {
      ctx->thread_err = -24;
      break;
    }

    if (ctx->enter_cb) ctx->enter_cb();
    int32_t rc = invoke_process_cb(ops->process, ctx->slab, ctx->in_ptrs, ctx->out_ptrs, cfg->frames);
    if (ctx->leave_cb) ctx->leave_cb();

    if (clock_gettime(CLOCK_THREAD_CPUTIME_ID, &c_finish) != 0 ||
        clock_gettime(CLOCK_MONOTONIC, &t_finish) != 0) {
      ctx->thread_err = -25;
      break;
    }

    if (rc != ADSP_OK) {
      /* Section 5.6: zero-fill outputs on rejected callback. */
      for (uint32_t c = 0; c < ctx->ch_out; c++) {
        memset(ctx->out_ptrs[c], 0, (size_t)cfg->frames * sizeof(float));
      }
      ctx->errors++;
    }

    uint64_t s_ns = ts_to_ns(&t_start);
    uint64_t f_ns = ts_to_ns(&t_finish);
    uint64_t cs_ns = ts_to_ns(&c_start);
    uint64_t cf_ns = ts_to_ns(&c_finish);

    ctx->samples[p].release_ns = release_ns;
    ctx->samples[p].start_ns = s_ns;
    ctx->samples[p].finish_ns = f_ns;
    ctx->samples[p].deadline_ns = deadline_ns;
    ctx->samples[p].cpu_ns = (cf_ns >= cs_ns) ? (cf_ns - cs_ns) : 0ull;
    ctx->samples[p].rc = rc;

    ctx->completed++;
    if (f_ns > deadline_ns) ctx->missed++;

    for (uint32_t c = 0; c < ctx->ch_out; c++) {
      hash = fnv1a_f32_buf(hash, ctx->out_ptrs[c], cfg->frames, &max_abs);
    }
  }

  if (getrusage(RUSAGE_THREAD, &ru1) != 0) {
    if (ctx->thread_err == 0) ctx->thread_err = -26;
  } else {
    ctx->rt_minflt = ru1.ru_minflt - ru0.ru_minflt;
    ctx->rt_majflt = ru1.ru_majflt - ru0.ru_majflt;
  }
  ctx->max_abs_output = max_abs;
  ctx->output_fnv1a = hash;
  return NULL;
}

static int is_pow2_size(size_t x) {
  return x > 0u && (x & (x - 1u)) == 0u;
}

int32_t adsp_linux_periodic_run(const adsp_kernel_ops_t *ops,
                                const adsp_periodic_cfg_t *cfg,
                                adsp_periodic_result_t *out_res) {
  if (!ops || !cfg || !out_res) return -1;
  memset(out_res, 0, sizeof(*out_res));
  if (!ops->slab_bytes || !ops->slab_align || !ops->channels_in || !ops->channels_out ||
      !ops->max_frames || !ops->init || !ops->prefault || !ops->process) {
    out_res->status = -1;
    return -1;
  }
  if (cfg->sample_rate == 0u || cfg->frames == 0u || cfg->periods == 0u) {
    out_res->status = -2;
    return -2;
  }
  if (cfg->frames > ops->max_frames()) {
    out_res->status = -3;
    return -3;
  }

  /* Resolve optional LD_PRELOAD interposer hooks safely via memcpy (no strict-aliasing cast). */
  adsp_cb_hook_fn enter_cb = NULL;
  adsp_cb_hook_fn leave_cb = NULL;
  void *sym_enter = dlsym(RTLD_DEFAULT, "adsp_rt_enter_callback");
  void *sym_leave = dlsym(RTLD_DEFAULT, "adsp_rt_leave_callback");
  memcpy(&enter_cb, &sym_enter, sizeof(enter_cb));
  memcpy(&leave_cb, &sym_leave, sizeof(leave_cb));
  if (enter_cb && leave_cb) out_res->interposer_active = 1;

  size_t slab_bytes = (size_t)ops->slab_bytes();
  size_t slab_align = (size_t)ops->slab_align();
  if (slab_bytes == 0u || !is_pow2_size(slab_align)) {
    out_res->status = -4;
    return -4;
  }
  if (slab_align < sizeof(void *)) slab_align = sizeof(void *);
  void *slab = NULL;
  if (posix_memalign(&slab, slab_align, slab_bytes) != 0 || !slab) {
    out_res->status = -4;
    return -4;
  }
  memset(slab, 0, slab_bytes);

  uint32_t ch_in = ops->channels_in();
  uint32_t ch_out = ops->channels_out();
  float **in_bufs = (float **)calloc(ch_in > 0u ? ch_in : 1u, sizeof(float *));
  const float **in_views = (const float **)calloc(ch_in > 0u ? ch_in : 1u, sizeof(const float *));
  float **out_bufs = (float **)calloc(ch_out > 0u ? ch_out : 1u, sizeof(float *));
  period_sample_t *samples = (period_sample_t *)calloc(cfg->periods, sizeof(period_sample_t));
  uint64_t *execs = (uint64_t *)calloc(cfg->periods, sizeof(uint64_t));
  int alloc_ok = (in_bufs != NULL && in_views != NULL && out_bufs != NULL && samples != NULL && execs != NULL);

  for (uint32_t c = 0; alloc_ok && c < ch_in; c++) {
    void *mem = NULL;
    if (posix_memalign(&mem, 64u, (size_t)cfg->frames * sizeof(float)) != 0 || !mem) {
      alloc_ok = 0;
    } else {
      in_bufs[c] = (float *)mem;
      for (uint32_t i = 0; i < cfg->frames; i++) {
        in_bufs[c][i] = 0.25f * sinf(0.05f * (float)(i + 1u) * (float)(c + 1u));
      }
      in_views[c] = in_bufs[c];
    }
  }
  for (uint32_t c = 0; alloc_ok && c < ch_out; c++) {
    void *mem = NULL;
    if (posix_memalign(&mem, 64u, (size_t)cfg->frames * sizeof(float)) != 0 || !mem) {
      alloc_ok = 0;
    } else {
      out_bufs[c] = (float *)mem;
      memset(out_bufs[c], 0, (size_t)cfg->frames * sizeof(float));
    }
  }

  if (!alloc_ok) {
    out_res->status = -5;
    goto cleanup;
  }

  /* Section 4.2 steps 2-4: init -> replay -> prefault -> warm-up -> init -> replay. */
  if (ops->init(slab, cfg->sample_rate) != ADSP_OK) {
    out_res->status = -6;
    goto cleanup;
  }
  if (ops->replay_setup && ops->replay_setup(slab, cfg->sample_rate, ops->user_ctx) != ADSP_OK) {
    out_res->status = -7;
    goto cleanup;
  }
  if (ops->prefault(slab) != ADSP_OK) {
    out_res->status = -13;
    goto cleanup;
  }
  if (ops->process(slab, in_views, out_bufs, cfg->frames) != ADSP_OK) {
    out_res->status = -8;
    goto cleanup;
  }
  for (uint32_t c = 0; c < ch_out; c++) {
    memset(out_bufs[c], 0, (size_t)cfg->frames * sizeof(float));
  }
  if (ops->init(slab, cfg->sample_rate) != ADSP_OK) {
    out_res->status = -9;
    goto cleanup;
  }
  if (ops->replay_setup && ops->replay_setup(slab, cfg->sample_rate, ops->user_ctx) != ADSP_OK) {
    out_res->status = -10;
    goto cleanup;
  }

  /* Defer thread cancellation while worker threads hold pointers to stack state. */
  int old_cancel = 0;
  (void)pthread_setcancelstate(PTHREAD_CANCEL_DISABLE, &old_cancel);

  _Atomic int stop_prod = 0;
  pthread_t prod_tid;
  int has_prod = (cfg->producer_events != NULL && cfg->producer_event_count > 0u && ops->ring_push_n != NULL);
  producer_ctx_t pctx;
  memset(&pctx, 0, sizeof(pctx));
  if (has_prod) {
    pctx.ops = ops;
    pctx.slab = slab;
    pctx.events = cfg->producer_events;
    pctx.event_count = cfg->producer_event_count;
    pctx.frames = cfg->frames;
    pctx.stop_flag = &stop_prod;
    if (pthread_create(&prod_tid, NULL, producer_thread_main, &pctx) != 0) {
      (void)pthread_setcancelstate(old_cancel, NULL);
      out_res->status = -11;
      goto cleanup;
    }
  }

  audio_thread_ctx_t actx;
  memset(&actx, 0, sizeof(actx));
  actx.ops = ops;
  actx.cfg = cfg;
  actx.slab = slab;
  actx.in_ptrs = in_views;
  actx.out_ptrs = out_bufs;
  actx.ch_in = ch_in;
  actx.ch_out = ch_out;
  actx.samples = samples;
  actx.enter_cb = enter_cb;
  actx.leave_cb = leave_cb;

  pthread_t audio_tid;
  if (pthread_create(&audio_tid, NULL, audio_thread_main, &actx) != 0) {
    if (has_prod) {
      atomic_store_explicit(&stop_prod, 1, memory_order_release);
      (void)pthread_join(prod_tid, NULL);
    }
    (void)pthread_setcancelstate(old_cancel, NULL);
    out_res->status = -12;
    goto cleanup;
  }

  int audio_join_rc = pthread_join(audio_tid, NULL);
  int prod_join_rc = 0;
  if (has_prod) {
    atomic_store_explicit(&stop_prod, 1, memory_order_release);
    prod_join_rc = pthread_join(prod_tid, NULL);
    out_res->producer_pushed = pctx.pushed;
    out_res->producer_full = pctx.full;
    out_res->producer_errors = pctx.errors;
  }
  (void)pthread_setcancelstate(old_cancel, NULL);

  if (audio_join_rc != 0 || prod_join_rc != 0) {
    out_res->status = -14;
    goto cleanup;
  }

  uint32_t final_pos = 0u;
  int pos_ok = 1;
  if (ops->position) {
    if (ops->position(slab, &final_pos) != ADSP_OK) {
      pos_ok = 0;
    } else {
      out_res->final_position = final_pos;
    }
  }

  uint32_t done = actx.completed;
  uint64_t total_cpu = 0ull;
  uint64_t max_jitter = 0ull;
  for (uint32_t p = 0; p < done; p++) {
    uint64_t exec = (samples[p].finish_ns >= samples[p].start_ns)
        ? (samples[p].finish_ns - samples[p].start_ns) : 0ull;
    uint64_t jitter = (samples[p].start_ns >= samples[p].release_ns)
        ? (samples[p].start_ns - samples[p].release_ns) : 0ull;
    execs[p] = exec;
    total_cpu += samples[p].cpu_ns;
    if (jitter > max_jitter) max_jitter = jitter;
  }
  if (done > 0u) {
    qsort(execs, done, sizeof(uint64_t), cmp_u64);
    out_res->min_exec_ns = execs[0];
    out_res->p50_exec_ns = execs[(uint64_t)done / 2ull];
    out_res->p99_exec_ns = execs[((uint64_t)done * 99ull) / 100ull];
    out_res->max_exec_ns = execs[done - 1u];
  }

  out_res->used_sched_fifo = actx.used_sched_fifo;
  out_res->sched_policy = actx.sched_policy;
  out_res->periods_completed = done;
  out_res->callback_errors = actx.errors;
  out_res->missed_deadlines = actx.missed;
  out_res->max_wake_jitter_ns = max_jitter;
  out_res->total_cpu_ns = total_cpu;
  out_res->rt_minflt = actx.rt_minflt;
  out_res->rt_majflt = actx.rt_majflt;
  out_res->max_abs_output = actx.max_abs_output;
  out_res->output_fnv1a = actx.output_fnv1a;

  if (actx.thread_err != 0) {
    out_res->status = actx.thread_err;
  } else if (!pos_ok) {
    out_res->status = -15;
  } else if (out_res->producer_errors != 0u) {
    out_res->status = -16;
  } else if (out_res->callback_errors != 0u) {
    out_res->status = -17;
  } else {
    out_res->status = 0;
  }

cleanup:
  if (in_bufs) {
    for (uint32_t c = 0; c < ch_in; c++) free(in_bufs[c]);
    free(in_bufs);
  }
  free(in_views);
  if (out_bufs) {
    for (uint32_t c = 0; c < ch_out; c++) free(out_bufs[c]);
    free(out_bufs);
  }
  free(samples);
  free(execs);
  free(slab);
  return out_res->status;
}
