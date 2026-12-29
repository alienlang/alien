/* ext/audio_rt/android/adsp_aaudio.h -- Android AAudio (API 29+) real-time audio shim and lifecycle
 * state machine (docs/ALIEN-AUDIO-DSP-DESIGN.md sections 8.2 and 8.6).
 *
 * Separates the data callback & control-thread stop/wait/close/restart engine
 * (adsp_aaudio_core_leaf_s.als, testable under ASan/UBSan/TSan and the LD_PRELOAD RT interposer)
 * from the Android NDK <aaudio/AAudio.h> host adapter (adsp_aaudio_host_leaf_s.als). Neither has a
 * C file. The callback allocates nothing; a host running under the interposer enters that scope
 * first, because a leaf can't make the call conditional.
 */
#ifndef ALIEN_AUDIO_RT_ADSP_AAUDIO_H
#define ALIEN_AUDIO_RT_ADSP_AAUDIO_H

#include <stddef.h>
#include <stdint.h>

#include "../native/adsp_gate.h"

#ifdef __cplusplus
extern "C" {
#endif

/* AAudio-compatible callback results, stream states, and error codes (matching NDK API 29+). */
#define ADSP_AA_CONTINUE               0 /* AAUDIO_CALLBACK_RESULT_CONTINUE */
#define ADSP_AA_STOP                   1 /* AAUDIO_CALLBACK_RESULT_STOP */

#define ADSP_AA_OK                     0
#define ADSP_AA_ERR_DISCONNECTED    (-899) /* AAUDIO_ERROR_DISCONNECTED */
#define ADSP_AA_ERR_INVALID_STATE   (-895) /* AAUDIO_ERROR_INVALID_STATE */
#define ADSP_AA_ERR_INVALID_HANDLE  (-892) /* AAUDIO_ERROR_INVALID_HANDLE */
#define ADSP_AA_ERR_TIMEOUT         (-885) /* AAUDIO_ERROR_TIMEOUT */

#define ADSP_AA_STATE_OPEN             2
#define ADSP_AA_STATE_STARTED          4
#define ADSP_AA_STATE_STOPPING         9
#define ADSP_AA_STATE_STOPPED         10
#define ADSP_AA_STATE_CLOSING         11
#define ADSP_AA_STATE_CLOSED          12
#define ADSP_AA_STATE_DISCONNECTED    13

#define ADSP_AA_FORMAT_PCM_FLOAT       2 /* AAUDIO_FORMAT_PCM_FLOAT */
#define ADSP_AA_PERF_LOW_LATENCY      12 /* AAUDIO_PERFORMANCE_MODE_LOW_LATENCY */
#define ADSP_AA_SHARING_EXCLUSIVE      0 /* AAUDIO_SHARING_MODE_EXCLUSIVE */
#define ADSP_AA_SHARING_SHARED         1 /* AAUDIO_SHARING_MODE_SHARED */

#define ADSP_AA_MAX_CHANS             32u

struct adsp_aa_ctx;
typedef void (*adsp_aa_test_hook_fn)(struct adsp_aa_ctx *ctx, void *user, uint32_t stage);
#define ADSP_AA_HOOK_AFTER_ADMIT   1u
#define ADSP_AA_HOOK_BEFORE_EXIT   2u
#define ADSP_AA_HOOK_AFTER_REJECT  3u

/* Negotiated AAudio stream parameters logged on every open/reopen (section 8.2). */
struct adsp_aa_stream_info {
  int32_t format;
  int32_t sample_rate;
  int32_t channel_count;
  int32_t performance_mode;
  int32_t sharing_mode;
  int32_t frames_per_burst;
  int32_t buffer_capacity;
  int32_t buffer_size;
  int32_t xrun_probe_result;
};

/* Per-stream-run AAudio context holding gate, atomic teardown_req, immutable metadata, and kernel/slab. */
struct adsp_aa_ctx {
  struct adsp_gate gate;

  /* Atomic teardown-request word set by the single unified STOP helper (polled by control thread). */
  uint32_t teardown_req;

  /* Immutable stream-lifetime validation metadata (published via adsp_gate_publish_ready). */
  uint32_t h_max;
  uint32_t speaker_chans;
  uint32_t input_chans;
  uint32_t output_chans;
  uint32_t has_validity_bus;

  /* Kernel & slab state (touched ONLY while holding gate ownership bit B, or before adsp_gate_open). */
  struct adsp_kernel_vtable vt;
  void *slab;
  uint32_t max_frames;
  uint32_t sample_rate;

  /* Preallocated scratch buffers (sized to h_max; zero allocation on audio thread). */
  float *zero_in_buf;
  float *validity_buf;
  float *planar_in_buf;  /* audio_in * h_max for deinterleaving optional capture input. */
  float *planar_out_buf; /* channels_out * h_max when planar bridge is needed. */

  /* Observable diagnostic of the most recent admitted non-empty call's frame-0 gap marker. */
  uint32_t last_frame0_gap;

  /* Shared relaxed atomic shim counters. */
  struct adsp_shim_stats *stats;

  /* Optional test hook (NULL in production). */
  adsp_aa_test_hook_fn test_hook;
  void *test_hook_user;
};

/* Platform AAudio operations vtable (split open_stream / start_stream per section 8.2 & 4.2 order). */
struct adsp_aa_platform_ops {
  void *user;
  int (*open_stream)(void *user, struct adsp_aa_ctx *ctx, uint32_t req_rate,
                     uint32_t speaker_chans, uint32_t h_max,
                     struct adsp_aa_stream_info *out_info, void **out_stream);
  int32_t (*start_stream)(void *user, void *stream);
  int32_t (*get_state)(void *user, void *stream);
  int32_t (*request_stop)(void *user, void *stream);
  int32_t (*wait_for_state_change)(void *user, void *stream, int32_t input_state,
                                   int32_t *next_state, int64_t timeout_ns);
  int32_t (*close_stream)(void *user, void *stream);
  int32_t (*get_xrun_count)(void *user, void *stream);
};

/* Kernel selector callback allowing reopen to pick a different per-rate kernel with a different max_frames! */
typedef int (*adsp_aa_select_kernel_fn)(void *user, uint32_t eff_rate,
                                        struct adsp_kernel_vtable *out_vt);

/* Setup replay hook called AFTER init+prefault and BEFORE adsp_gate_open (section 4.2 step 7). */
typedef int (*adsp_aa_setup_replay_fn)(void *user, const struct adsp_kernel_vtable *vt,
                                       void *slab, uint32_t sample_rate);

/* Control-thread AAudio stream lifecycle manager enforcing sections 8.2 and 8.6. */
struct adsp_aa_manager {
  struct adsp_aa_platform_ops ops;
  struct adsp_producer_gate prod_gate;
  struct adsp_shim_stats stats;
  struct adsp_aa_stream_info last_info;
  struct adsp_aa_ctx *active_ctx;
  void *active_stream;
  struct adsp_aa_ctx *retired_ctx; /* At most one old context exists while closing. */
  void *slab;
  uint32_t slab_bytes;
  uint32_t slab_align;
  int slab_mlocked;
  uint32_t h_max;
  uint32_t speaker_chans;
  uint32_t has_validity_bus;
  uint64_t quiesce_timeout_ns;
  uint64_t stop_wait_timeout_ns;
  int failed; /* Sticky non-quiescent/failed flag disabling restarts and slab reclamation. */
};

/* Create an AAudio context (gate CLOSED, ready=0, teardown_req=0). */
struct adsp_aa_ctx *adsp_aa_ctx_create(const struct adsp_kernel_vtable *vt, void *slab,
                                       uint32_t sample_rate, uint32_t h_max,
                                       uint32_t speaker_chans, uint32_t has_validity_bus,
                                       struct adsp_shim_stats *stats);

/* Destroy a quiescent, closed AAudio context. */
void adsp_aa_ctx_destroy(struct adsp_aa_ctx *ctx);

/* Check whether a callback or error callback requested teardown on this context. */
int adsp_aa_ctx_teardown_requested(const struct adsp_aa_ctx *ctx);

/* Signal disconnect/teardown from AAudio error callback thread (sets atomic teardown_req; never closes handle!). */
void adsp_aa_error_callback(struct adsp_aa_ctx *ctx, int32_t error_code);

/* Validator and zero-fill for C++ hosts, whose inline code cannot name the hidden leaves. The validator
 * never dereferences audio_data: 1 if the count is negative or oversized, 2 if a positive count has a null
 * or 4-byte-unaligned buffer, else 0. Capacity stays the caller's job, and null is fine at zero frames.
 * Zero-fill ignores a null dst, negative start, or non-positive count; else dst[start..start+count) must
 * be writable, in-bounds uint32_t storage. */
int32_t adsp_aa_validate_cb(int32_t num_frames, uint32_t h_max, const void *audio_data);
void adsp_aa_zero_u32(uint32_t *dst, int64_t start, int64_t count);

/* Real-time AAudio data callback with optional interleaved input capture buffer (NULL -> zero-filled,
 * marked invalid on capture-validity bus per section 8.5). */
int32_t adsp_aa_data_callback_ex(struct adsp_aa_ctx *ctx, const float *in_inter_opt,
                                 void *audio_data, int32_t num_frames);

/* Standard output-only real-time AAudio data callback forwarding to adsp_aa_data_callback_ex(..., NULL, ...). */
int32_t adsp_aa_data_callback(struct adsp_aa_ctx *ctx, void *audio_data, int32_t num_frames);

/* Initialize AAudio stream manager. */
void adsp_aa_manager_init(struct adsp_aa_manager *mgr, const struct adsp_aa_platform_ops *ops,
                          uint32_t h_max, uint32_t speaker_chans, uint32_t has_validity_bus,
                          uint64_t quiesce_timeout_ns, uint64_t stop_wait_timeout_ns);

/* Start or restart AAudio stream following section 8.2 negotiation and section 8.6 teardown/restart order.
 * If `selector` is non-NULL, the manager re-selects the kernel matching the negotiated effective rate
 * (supporting a different max_frames on reopen!) before init/prefault/gate-open. */
int adsp_aa_manager_start_or_restart(struct adsp_aa_manager *mgr, const struct adsp_kernel_vtable *initial_vt,
                                     uint32_t req_rate, adsp_aa_select_kernel_fn selector, void *selector_user,
                                     adsp_aa_setup_replay_fn replay, void *replay_user);

/* Poll active context's teardown_req; ignores requests on already-closed retired contexts (section 8.2).
 * Returns 1 if a restart was triggered and succeeded, 0 if no teardown was requested, <0 on error. */
int adsp_aa_manager_poll_teardown(struct adsp_aa_manager *mgr, const struct adsp_kernel_vtable *fallback_vt,
                                  uint32_t req_rate, adsp_aa_select_kernel_fn selector, void *selector_user,
                                  adsp_aa_setup_replay_fn replay, void *replay_user);

/* Quiescently stop, wait, and close the active AAudio stream. */
int adsp_aa_manager_stop(struct adsp_aa_manager *mgr);

/* Destroy AAudio manager (frees slab only when quiescent and not in sticky failed state). */
void adsp_aa_manager_destroy(struct adsp_aa_manager *mgr);

#ifdef __ANDROID__
/* Built-in Android NDK API 29+ AAudio platform ops builder. */
int adsp_aa_android_ops_init(struct adsp_aa_platform_ops *out_ops, void **out_host_state);
void adsp_aa_android_ops_destroy(void *host_state);
#endif

#ifdef __cplusplus
}
#endif

#endif /* ALIEN_AUDIO_RT_ADSP_AAUDIO_H */
