/* ext/audio_rt/linux/adsp_linux_periodic.h -- Linux periodic real-time development and CI harness
 * (docs/ALIEN-AUDIO-DSP-DESIGN.md sections 4.2, 6.7, 8.4, and 8.6).
 *
 * Drives an ADSP kernel on a dedicated pthread using SCHED_FIFO where permitted (falling back to
 * the actual thread scheduling policy with a printed warning), absolute
 * clock_nanosleep(CLOCK_MONOTONIC, TIMER_ABSTIME) wakeups computed from cumulative frames, optional
 * concurrent control-thread event publishing via ring_push_n, and optional LD_PRELOAD interposer
 * callback guarding (adsp_rt_enter_callback / adsp_rt_leave_callback resolved via dlsym) or
 * Clang RealtimeSanitizer [[clang::nonblocking]] when built with -DADSP_USE_RTSAN=1.
 *
 * Linux numbers are development indicators only and are never published as headlines.
 */
#ifndef ADSP_LINUX_PERIODIC_H
#define ADSP_LINUX_PERIODIC_H

#include <stddef.h>
#include <stdint.h>
#include "../adsp_abi.h"

#ifdef __cplusplus
extern "C" {
#endif

typedef struct adsp_kernel_ops {
  const char *name;
  uint32_t (*abi_version)(void);
  uint64_t (*layout_hash)(void);
  uint32_t (*slab_bytes)(void);
  uint32_t (*slab_align)(void);
  uint32_t (*channels_in)(void);
  uint32_t (*channels_out)(void);
  uint32_t (*max_frames)(void);
  int32_t (*init)(void *slab, uint32_t sample_rate);
  int32_t (*prefault)(const void *slab);
  int32_t (*ring_push_n)(void *slab, const struct adsp_event *evs, uint32_t n);
  int32_t (*process)(void *slab, const float *const *in, float *const *out, uint32_t frames);
  int32_t (*position)(const void *slab, uint32_t *pos);
  int32_t (*replay_setup)(void *slab, uint32_t sample_rate, void *user_ctx);
  void *user_ctx;
} adsp_kernel_ops_t;

typedef struct adsp_periodic_cfg {
  uint32_t sample_rate;
  uint32_t frames;
  uint32_t periods;
  uint32_t period_ns_override; /* 0 -> exact cumulative frames/sample_rate; >0 -> fixed ns for fast CI */
  int32_t fifo_priority;       /* e.g. 50; warns whenever SCHED_FIFO is not active */
  const struct adsp_event *producer_events;
  uint32_t producer_event_count;
} adsp_periodic_cfg_t;

typedef struct adsp_periodic_result {
  int32_t status;              /* 0 on success, negative on setup/telemetry/runtime failure */
  int used_sched_fifo;         /* 1 if SCHED_FIFO was active, 0 otherwise */
  int sched_policy;            /* actual pthread scheduling policy (e.g. SCHED_FIFO, SCHED_OTHER) */
  int interposer_active;       /* 1 if adsp_rt_enter_callback/leave_callback were found via dlsym */
  uint32_t periods_completed;
  uint32_t callback_errors;
  uint32_t missed_deadlines;
  uint32_t producer_pushed;
  uint32_t producer_full;
  uint32_t producer_errors;
  uint32_t final_position;
  uint64_t min_exec_ns;
  uint64_t p50_exec_ns;
  uint64_t p99_exec_ns;
  uint64_t max_exec_ns;
  uint64_t max_wake_jitter_ns;
  uint64_t total_cpu_ns;
  long rt_minflt;
  long rt_majflt;
  float max_abs_output;
  uint64_t output_fnv1a;
} adsp_periodic_result_t;

int32_t adsp_linux_periodic_run(const adsp_kernel_ops_t *ops,
                                const adsp_periodic_cfg_t *cfg,
                                adsp_periodic_result_t *out_res);

#ifdef __cplusplus
}
#endif

#endif /* ADSP_LINUX_PERIODIC_H */
