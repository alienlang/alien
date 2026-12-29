/* ext/audio_rt/apple/adsp_coreaudio.h -- CoreAudio (iOS RemoteIO & macOS HAL) real-time audio shim
 * (docs/ALIEN-AUDIO-DSP-DESIGN.md sections 2.4, 8.1, 8.5, and 8.6).
 *
 * Separates the pure C11 render callback & lifecycle state machine (adsp_coreaudio_core.c, testable on Linux
 * under ASan/UBSan/TSan and LD_PRELOAD RT interposer) from the Apple AudioUnit/AVAudioSession adapter
 * (adsp_coreaudio_host_leaf_s.als, built for macOS 14+ / iOS 17+ / iOS Simulator 17+).
 */
#ifndef ALIEN_AUDIO_RT_ADSP_COREAUDIO_H
#define ALIEN_AUDIO_RT_ADSP_COREAUDIO_H

#include <stddef.h>
#include <stdint.h>

#include "../native/adsp_gate.h"

#ifdef __cplusplus
extern "C" {
#endif

/* CoreAudio-compatible OSStatus / action-flag / timestamp constants. */
#define ADSP_CA_OK                     0
#define ADSP_CA_ERR_PARAM              (-50)
#define ADSP_CA_ERR_CANNOT_DO          (-10863) /* kAudioUnitErr_CannotDoInCurrentContext */
#define ADSP_CA_ERR_TOO_MANY_FRAMES    (-10874) /* kAudioUnitErr_TooManyFramesToProcess */

#define ADSP_CA_ACTION_OUTPUT_IS_SILENCE (1u << 4) /* kAudioUnitRenderAction_OutputIsSilence */
#define ADSP_CA_TS_SAMPLE_TIME_VALID     (1u << 0) /* kAudioTimeStampSampleTimeValid */

#define ADSP_CA_MAX_CHANS 32u

/* Portable AudioBuffer mirror (matches CoreAudio AudioBuffer layout on arm64/x86_64). */
struct adsp_ca_buffer {
  uint32_t num_channels;
  uint32_t data_byte_size;
  void *data;
};

/* Portable AudioBufferList view passed into adsp_ca_render_callback(). */
struct adsp_ca_buffer_list {
  uint32_t num_buffers;
  struct adsp_ca_buffer *buffers;
};

/* Portable subset of CoreAudio AudioTimeStamp needed for inferred-glitch tracking (section 2.4). */
struct adsp_ca_timestamp {
  double sample_time;
  uint32_t flags;
};

/* Optional callback hook for tests (e.g. pausing inside an admitted call or injecting chunk failure). */
struct adsp_ca_ctx;
typedef void (*adsp_ca_test_hook_fn)(struct adsp_ca_ctx *ctx, void *user, uint32_t stage);
#define ADSP_CA_HOOK_AFTER_ADMIT   1u
#define ADSP_CA_HOOK_BEFORE_EXIT   2u
#define ADSP_CA_HOOK_AFTER_REJECT  3u

/* Per-stream-run context holding gate + immutable validation metadata + kernel/slab pointers (section 8.6).
 * Every restart allocates a fresh adsp_ca_ctx; the old context stays alive until AudioComponentInstanceDispose
 * returns success (so stale callbacks never touch freed memory or the new slab). */
struct adsp_ca_ctx {
  struct adsp_gate gate;

  /* Immutable stream-lifetime validation metadata (written BEFORE adsp_gate_publish_ready). */
  uint32_t h_max;
  uint32_t speaker_chans;
  uint32_t input_chans;
  uint32_t output_chans;
  uint32_t has_validity_bus;
  uint32_t sample_rate;

  /* Kernel & slab state (touched ONLY while holding gate ownership bit B). */
  struct adsp_kernel_vtable vt;
  void *slab;
  uint32_t max_frames;

  /* Preallocated scratch arrays (sized to h_max at context creation; zero allocation on audio thread). */
  float *zero_in_buf;     /* h_max zero floats for unconnected inputs. */
  float *validity_buf;    /* h_max floats for capture-validity bus when has_validity_bus != 0. */
  float *extra_out_buf;   /* (channels_out - speaker_chans) * h_max disjoint floats for non-speaker outputs. */
  uint32_t extra_out_chans;

  /* Timestamp continuity baseline (accessed ONLY while holding gate ownership bit B). */
  double last_sample_time;
  uint32_t last_frames;
  uint32_t ts_baseline_valid;

  /* Observable diagnostic of the most recent admitted non-empty call's frame-0 gap marker (0 or 1). */
  uint32_t last_frame0_gap;

  /* Relaxed atomic telemetry counters (shared pointer owned by manager or context). */
  struct adsp_shim_stats *stats;

  /* Optional test hooks (NULL in production). */
  adsp_ca_test_hook_fn test_hook;
  void *test_hook_user;
};

/* Platform AudioUnit operations vtable (implemented by adsp_coreaudio_host_leaf_s.als on Apple and mockable in tests). */
struct adsp_ca_platform_ops {
  void *user;
  int (*create_and_start)(void *user, struct adsp_ca_ctx *ctx, uint32_t sample_rate,
                          uint32_t h_max, uint32_t *out_eff_rate, uint32_t *out_eff_max_slice,
                          void **out_unit_handle);
  int (*stop_unit)(void *user, void *unit_handle);
  int (*dispose_unit)(void *user, void *unit_handle);
};

/* Optional setup replay hook invoked by manager during start/restart AFTER init+prefault and BEFORE gate open. */
typedef int (*adsp_ca_setup_replay_fn)(void *user, const struct adsp_kernel_vtable *vt,
                                       void *slab, uint32_t sample_rate);

/* CoreAudio stream lifecycle manager enforcing section 8.1 and section 8.6 quiescence & single-old-context cap. */
struct adsp_ca_manager {
  struct adsp_ca_platform_ops ops;
  struct adsp_producer_gate prod_gate;
  struct adsp_shim_stats stats;
  struct adsp_ca_ctx *active_ctx;
  void *active_unit;
  struct adsp_ca_ctx *retired_ctx; /* Retained ONLY while stopping/disposing; freed on dispose success. */
  void *slab;
  uint32_t slab_bytes;
  uint32_t slab_align;
  int slab_mlocked;
  uint32_t h_max;
  uint32_t speaker_chans;
  uint32_t has_validity_bus;
  uint64_t quiesce_timeout_ns;
  int failed; /* Sticky non-quiescent/failed flag disabling further restarts and slab frees. */
};

/* Allocate and initialize one CoreAudio stream-run context (gate starts CLOSED, ready = 0). */
struct adsp_ca_ctx *adsp_ca_ctx_create(const struct adsp_kernel_vtable *vt, void *slab,
                                       uint32_t sample_rate, uint32_t h_max,
                                       uint32_t speaker_chans, uint32_t has_validity_bus,
                                       struct adsp_shim_stats *stats);

/* Destroy a quiescent, disposed adsp_ca_ctx. */
void adsp_ca_ctx_destroy(struct adsp_ca_ctx *ctx);

/* Real-time CoreAudio render callback body (section 8.1 & 8.6; zero alloc, zero locks, zero ObjC).
 * `in_opt` may be NULL when there are no external input buffers (zero-filled for inputs if kernel expects them). */
int32_t adsp_ca_render_callback(struct adsp_ca_ctx *ctx, uint32_t *action_flags,
                                const struct adsp_ca_timestamp *ts, uint32_t frames,
                                const struct adsp_ca_buffer_list *in_opt,
                                struct adsp_ca_buffer_list *io_data);

/* Initialize a CoreAudio stream manager with platform ops and admission ceiling H_max. */
void adsp_ca_manager_init(struct adsp_ca_manager *mgr, const struct adsp_ca_platform_ops *ops,
                          uint32_t h_max, uint32_t speaker_chans, uint32_t has_validity_bus,
                          uint64_t quiesce_timeout_ns);

/* Start (or restart with new rate/kernel) following section 4.2 step 7 and section 8.6 teardown order.
 * Returns 0 on success, negative on failure (disables restarts on gate timeout or stop/dispose failure). */
int adsp_ca_manager_start_or_restart(struct adsp_ca_manager *mgr, const struct adsp_kernel_vtable *vt,
                                     uint32_t sample_rate, adsp_ca_setup_replay_fn replay, void *replay_user);

/* Quiescently stop, dispose, and tear down the stream manager (leaves slab/ctx leaked only on timeout/error). */
int adsp_ca_manager_stop(struct adsp_ca_manager *mgr);

/* Destroy manager (frees slab only when quiescent and not in sticky failed state). */
void adsp_ca_manager_destroy(struct adsp_ca_manager *mgr);

#ifdef __APPLE__
/* Built-in Apple CoreAudio HAL (macOS) / RemoteIO (iOS, .measurement mode) platform ops builder. */
int adsp_ca_apple_ops_init(struct adsp_ca_platform_ops *out_ops, void **out_host_state, int use_manual_render);
void adsp_ca_apple_ops_destroy(void *host_state);
#endif

#ifdef __cplusplus
}
#endif

#endif /* ALIEN_AUDIO_RT_ADSP_COREAUDIO_H */
