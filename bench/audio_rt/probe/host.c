/* bench/audio_rt/probe/host.c -- C host reproducing section 3.2 thread-attach and boxing measurements
 * for ordinary Alien --lib FFI exports (docs/ALIEN-AUDIO-DSP-DESIGN.md section 3.2).
 *
 * Initializes the Alien library on the main thread, then spawns a fresh OS thread that warms its own
 * stack and measurement syscalls, calls probe_gain once (measuring first-call latency and RUSAGE_THREAD
 * page faults from Alien thread-context attachment), and then calls probe_gain N times on 128 frames
 * (default 1,000,000; bounded positive decimal in [1, 100000000]).
 *
 * Build with -DPROBE_CONST=0 (gain_arg.o) or -DPROBE_CONST=1 (gain_const.o).
 */
#define _GNU_SOURCE
#include <errno.h>
#include <pthread.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/resource.h>
#include <time.h>

#include "probe_gain.h"

#ifndef PROBE_CONST
#define PROBE_CONST 0
#endif

#define MAX_PROBE_ITERS 100000000ull

typedef struct worker_cfg {
  uint64_t iters;
  float src[128];
  float dst[128];
  uint64_t first_ns;
  long first_minflt;
  long first_majflt;
  uint64_t steady_ns;
  long steady_minflt;
  long steady_majflt;
  int64_t first_rc;
  int64_t last_rc;
  int err;
} worker_cfg_t;

static int read_mono_ns(uint64_t *out) {
  struct timespec ts;
  if (clock_gettime(CLOCK_MONOTONIC, &ts) != 0) return -1;
  *out = (uint64_t)ts.tv_sec * 1000000000ull + (uint64_t)ts.tv_nsec;
  return 0;
}

static int64_t invoke_gain(float *src, float *dst, int64_t n) {
#if PROBE_CONST
  return probe_gain(src, dst, n);
#else
  return probe_gain(src, dst, n, 0.5);
#endif
}

/* Pre-fault 32 KiB of the worker thread's own stack before phase 1 so first-call faults reflect Alien
 * thread-context attachment rather than fresh worker stack pages. */
__attribute__((noinline))
static void prefault_worker_stack(void) {
  volatile unsigned char pad[32768];
  for (size_t i = 0; i < sizeof(pad); i += 4096u) {
    pad[i] = 0u;
  }
}

static void *worker_main(void *arg) {
  worker_cfg_t *w = (worker_cfg_t *)arg;
  struct rusage r0, r1, r2;
  uint64_t t0 = 0, t1 = 0, t2 = 0, t3 = 0;

  prefault_worker_stack();
  memset(w->dst, 0, sizeof(w->dst));
  volatile float touch = w->src[0] + w->dst[0];
  (void)touch;

  /* Warm up clock_gettime and getrusage before taking phase-1 baseline. */
  if (read_mono_ns(&t0) != 0 || getrusage(RUSAGE_THREAD, &r0) != 0) {
    w->err = 1;
    return NULL;
  }

  if (getrusage(RUSAGE_THREAD, &r0) != 0 || read_mono_ns(&t0) != 0) {
    w->err = 2;
    return NULL;
  }
  w->first_rc = invoke_gain(w->src, w->dst, 128);
  if (read_mono_ns(&t1) != 0 || getrusage(RUSAGE_THREAD, &r1) != 0) {
    w->err = 3;
    return NULL;
  }

  w->first_ns = t1 - t0;
  w->first_minflt = r1.ru_minflt - r0.ru_minflt;
  w->first_majflt = r1.ru_majflt - r0.ru_majflt;

  if (read_mono_ns(&t2) != 0) {
    w->err = 4;
    return NULL;
  }
  int64_t bad_rc = 0;
  for (uint64_t i = 0; i < w->iters; i++) {
    int64_t rc = invoke_gain(w->src, w->dst, 128);
    if (rc != 128) bad_rc = rc;
    w->last_rc = rc;
  }
  if (read_mono_ns(&t3) != 0 || getrusage(RUSAGE_THREAD, &r2) != 0) {
    w->err = 5;
    return NULL;
  }

  w->steady_ns = t3 - t2;
  w->steady_minflt = r2.ru_minflt - r1.ru_minflt;
  w->steady_majflt = r2.ru_majflt - r1.ru_majflt;
  if (bad_rc != 0) w->err = 6;
  if (probe_alien_lib_thread_detach() != 0) w->err = 7;
  return NULL;
}

static int parse_iters_arg(const char *s, uint64_t *out) {
  if (!s || s[0] == '\0' || s[0] < '0' || s[0] > '9') return -1;
  errno = 0;
  char *end = NULL;
  unsigned long long v = strtoull(s, &end, 10);
  if (errno != 0 || !end || *end != '\0' || v == 0ull || v > MAX_PROBE_ITERS) return -1;
  *out = (uint64_t)v;
  return 0;
}

int main(int argc, char **argv) {
  uint64_t iters = 1000000ull;
  if (argc > 2) {
    fprintf(stderr, "usage: probe_host [iters]\n");
    return 2;
  }
  if (argc == 2 && parse_iters_arg(argv[1], &iters) != 0) {
    fprintf(stderr, "[FAIL] invalid iteration count (expected 1..%llu): %s\n",
            (unsigned long long)MAX_PROBE_ITERS, argv[1]);
    return 2;
  }

  if (probe_alien_lib_init() != 0) {
    fprintf(stderr, "[FAIL] probe_alien_lib_init failed\n");
    return 1;
  }

  worker_cfg_t w;
  memset(&w, 0, sizeof(w));
  w.iters = iters;
  for (int i = 0; i < 128; i++) w.src[i] = 0.01f * (float)(i + 1);

  pthread_t tid;
  if (pthread_create(&tid, NULL, worker_main, &w) != 0) {
    fprintf(stderr, "[FAIL] pthread_create failed\n");
    (void)probe_alien_lib_shutdown();
    return 1;
  }
  if (pthread_join(tid, NULL) != 0) {
    fprintf(stderr, "[FAIL] pthread_join failed\n");
    (void)probe_alien_lib_shutdown();
    return 1;
  }

  int shut_rc = probe_alien_lib_shutdown();
  if (w.err != 0 || w.first_rc != 128 || w.last_rc != 128 || shut_rc != 0) {
    fprintf(stderr, "[FAIL] probe worker err=%d first_rc=%lld last_rc=%lld shutdown_rc=%d\n",
            w.err, (long long)w.first_rc, (long long)w.last_rc, shut_rc);
    return 1;
  }

  double per_call_ns = (double)w.steady_ns / (double)w.iters;
  printf("variant=%s iters=%llu first_us=%.2f first_minflt=%ld first_majflt=%ld "
         "steady_per_call_ns=%.1f steady_minflt=%ld steady_majflt=%ld first_rc=%lld last_rc=%lld dst0=%.6f\n",
         PROBE_CONST ? "const_gain" : "arg_f64",
         (unsigned long long)w.iters,
         (double)w.first_ns / 1000.0,
         w.first_minflt,
         w.first_majflt,
         per_call_ns,
         w.steady_minflt,
         w.steady_majflt,
         (long long)w.first_rc,
         (long long)w.last_rc,
         (double)w.dst[0]);
  return 0;
}
