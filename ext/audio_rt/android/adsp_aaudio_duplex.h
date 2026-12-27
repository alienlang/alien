/* ext/audio_rt/android/adsp_aaudio_duplex.h -- Android AAudio full-duplex capture + render engine
 * and paired input/output restart unit (docs/ALIEN-AUDIO-DSP-DESIGN.md section 8.5 & 8.6).
 *
 * Implements:
 *   - Non-blocking capture read into preallocated capture SPSC FIFO with low/high watermark drop/repeat
 *     drift control and short-read zero-filling.
 *   - Input xrun probing & post-read xrun detection with bounded non-blocking drain (at most input_capacity),
 *     backlog discard, and first-fresh-frame validity marking (`0.0`).
 *   - Exact per-epoch frame accounting:
 *       handoff_frames == R + zero_filled + repeated - dropped - discarded_resync - (fifo_end - fifo_start)
 *   - Paired input/output restart unit: `AAUDIO_ERROR_DISCONNECTED` on input read zero-fills capture, marks
 *     validity 0.0, and sets output context `teardown_req` (callback never closes handles); control thread
 *     closes output gate, waits for owner, closes both streams, and reopens a fresh pair only after both close.
 */
#ifndef ALIEN_AUDIO_RT_ADSP_AAUDIO_DUPLEX_H
#define ALIEN_AUDIO_RT_ADSP_AAUDIO_DUPLEX_H

#include <stdint.h>

#include "../native/adsp_fifo.h"
#include "../native/adsp_gate.h"
#include "adsp_aaudio.h"

#ifdef __cplusplus
extern "C" {
#endif

/* Platform input stream operations (wraps AAudioStream_read / getXRunCount / getFramesRead on Android). */
struct adsp_aa_input_ops {
  void *user;
  /* Non-blocking read of up to `num_frames` interleaved float frames (timeout = 0).
   * Returns >= 0 frames read, or negative AAudio error (e.g. ADSP_AA_ERR_DISCONNECTED). */
  int32_t (*read_nonblocking)(void *user, void *in_stream, float *dst_ilv, int32_t num_frames);
  /* Query input xrun count (>= 0) or negative if unsupported. */
  int32_t (*get_xrun_count)(void *user, void *in_stream);
  /* Cumulative frames read from input stream (`AAudioStream_getFramesRead`). */
  int64_t (*get_frames_read)(void *user, void *in_stream);
};

/* Per-epoch independent frame accounting + discontinuity counters (section 8.5 Certification). */
struct adsp_aa_duplex_account {
  uint64_t handoff_frames;         /* Capture-adapter assembled frames supplied toward kernel calls (pre-status). */
  uint64_t kernel_attempted_frames;/* Frames passed into vt.process() calls. */
  uint64_t kernel_ok_frames;       /* Frames successfully processed by kernel. */
  uint64_t speaker_frames;         /* Total speaker frames rendered. */
  uint64_t zero_filled_frames;     /* Short-read / disconnect / resync zero-filled frames. */
  uint64_t repeated_frames;        /* Drift-control repeated frames. */
  uint64_t dropped_frames;         /* Drift-control dropped frames. */
  uint64_t discarded_resync_frames;/* Frames drained + FIFO backlog discarded on xrun resync. */
  uint64_t resync_events;          /* Number of ordinary queries where xrun count rose. */
  uint64_t xrun_delta_sum;         /* Sum of xrun count increases across ordinary queries. */
  uint64_t far_end_underflows;
  uint64_t send_drops;
  int32_t  xrun_probe_result;      /* Logged result of get_xrun_count() at open. */
  uint64_t capture_read_errors;    /* Negative errors returned by read_nonblocking(). */
};

struct adsp_aa_duplex_ctx;
typedef void (*adsp_aa_duplex_hook_fn)(struct adsp_aa_duplex_ctx *ctx, void *user, uint32_t stage);
#define ADSP_AA_DUPLEX_HOOK_BEFORE_READ 1u

struct adsp_aa_duplex_ctx {
  struct adsp_gate gate;
  uint32_t teardown_req;

  /* Immutable stream-lifetime metadata (written BEFORE adsp_gate_publish_ready). */
  uint32_t h_max;
  uint32_t cap_chans;
  uint32_t far_chans;
  uint32_t spk_chans;
  uint32_t send_chans;
  uint32_t input_capacity;
  uint32_t fifo_low_water;
  uint32_t fifo_high_water;

  /* Kernel, slab, and stream handles (touched ONLY while holding gate ownership bit B). */
  struct adsp_kernel_vtable vt;
  void *slab;
  uint32_t max_frames;
  uint32_t sample_rate;
  void *in_stream;
  struct adsp_aa_input_ops in_ops;

  /* Preallocated FIFOs (capture FIFO owned/used exclusively inside admitted callback). */
  struct adsp_spsc_fifo *cap_fifo;
  struct adsp_spsc_fifo *far_fifo;
  struct adsp_spsc_fifo *send_fifo;

  /* Preallocated scratch buffers (sized to h_max). */
  float *read_ilv_buf; /* cap_chans * h_max */
  float *cap_ilv_buf;  /* cap_chans * h_max */
  float *cap_buf;      /* cap_chans * h_max planar */
  float *far_ilv_buf;  /* far_chans * h_max */
  float *far_buf;      /* far_chans * h_max planar */
  float *val_buf;      /* h_max validity */
  float *spk_buf;      /* spk_chans * h_max planar */
  float *send_buf;     /* send_chans * h_max planar */
  float *send_ilv_buf; /* send_chans * h_max */
  float *last_cap_fr;  /* cap_chans last real capture sample (for repeat drift control). */

  /* State carried across callbacks while holding gate B. The first two words also
   * form the packed little-endian baseline used by the xrun leaf. */
  int32_t  last_xrun_count;
  uint32_t have_xrun_baseline;
  uint32_t pending_next_gap; /* 1 when next surviving fresh frame (even in next chunk/callback) must get 0.0. */
  uint32_t has_last_cap_fr;

  struct adsp_shim_stats *stats;
  struct adsp_aa_duplex_account *acct;

  adsp_aa_duplex_hook_fn test_hook;
  void *test_hook_user;
};

/* Paired input+output platform operations for section 8.5 restart unit. */
struct adsp_aa_duplex_pair_ops {
  void *user;
  int (*open_pair)(void *user, struct adsp_aa_duplex_ctx *ctx, uint32_t req_rate,
                   void **out_in_stream, void **out_out_stream, uint32_t *out_in_cap);
  int32_t (*start_pair)(void *user, void *in_stream, void *out_stream);
  int32_t (*stop_and_close_stream)(void *user, void *stream);
};

struct adsp_aa_duplex_manager {
  struct adsp_aa_duplex_pair_ops ops;
  struct adsp_aa_input_ops in_ops;
  struct adsp_producer_gate prod_gate;
  struct adsp_shim_stats stats;
  struct adsp_aa_duplex_account acct;
  struct adsp_aa_duplex_ctx *active_ctx;
  int active_ctx_owned; /* Non-zero only when active_ctx was heap-allocated by manager. */
  void *active_in_stream;
  void *active_out_stream;
  void *slab;
  uint32_t slab_bytes;
  uint32_t restart_count;
  int failed_fatal;
};

int adsp_aa_duplex_ctx_init(struct adsp_aa_duplex_ctx *ctx,
                            const struct adsp_kernel_vtable *vt, void *slab,
                            uint32_t sample_rate, uint32_t h_max,
                            uint32_t cap_chans, uint32_t far_chans,
                            uint32_t spk_chans, uint32_t send_chans,
                            void *in_stream, const struct adsp_aa_input_ops *in_ops,
                            uint32_t input_capacity, uint32_t fifo_low_water, uint32_t fifo_high_water,
                            struct adsp_spsc_fifo *cap_fifo,
                            struct adsp_spsc_fifo *far_fifo,
                            struct adsp_spsc_fifo *send_fifo,
                            struct adsp_shim_stats *stats,
                            struct adsp_aa_duplex_account *acct);

void adsp_aa_duplex_ctx_destroy(struct adsp_aa_duplex_ctx *ctx);

/* Output stream data callback driving full duplex (returns ADSP_AA_CONTINUE or ADSP_AA_STOP). */
int32_t adsp_aa_duplex_data_callback(struct adsp_aa_duplex_ctx *ctx,
                                     void *audio_data, int32_t num_frames);

/* Paired input+output teardown & restart (control thread only; closes output gate, waits for owner,
 * closes BOTH input and output streams before opening a fresh pair). */
int adsp_aa_duplex_manager_stop_pair(struct adsp_aa_duplex_manager *mgr, uint64_t timeout_ns);

#ifdef __cplusplus
}
#endif

#endif /* ALIEN_AUDIO_RT_ADSP_AAUDIO_DUPLEX_H */
