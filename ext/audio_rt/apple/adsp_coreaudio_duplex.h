/* ext/audio_rt/apple/adsp_coreaudio_duplex.h -- CoreAudio full-duplex capture + render engine
 * (docs/ALIEN-AUDIO-DSP-DESIGN.md section 8.5 & 8.6).
 *
 * Implements the 5-bus voice layout:
 *   Inputs:  [capture (cap_chans), far_end (far_chans), capture_validity (1)]
 *   Outputs: [speaker (spk_chans), send (send_chans)]
 * Pulls capture from RemoteIO / HAL aggregate element 1 on the same render clock, feeds far-end from a
 * preallocated lock-free SPSC FIFO, drains send into a preallocated lock-free SPSC FIFO, tracks mSampleTime
 * continuity + gate GAP markers on the capture-validity bus, and zeroes/marks failed capture pulls.
 */
#ifndef ALIEN_AUDIO_RT_ADSP_COREAUDIO_DUPLEX_H
#define ALIEN_AUDIO_RT_ADSP_COREAUDIO_DUPLEX_H

#include <stdint.h>

#include "../native/adsp_fifo.h"
#include "../native/adsp_gate.h"
#include "adsp_coreaudio.h"

#ifdef __cplusplus
extern "C" {
#endif

/* Element-1 capture pull callback (wraps AudioUnitRender(unit, flags, ts, 1, frames, cap_list) on Apple). */
typedef int32_t (*adsp_ca_pull_capture_fn)(void *user, uint32_t num_frames,
                                           const struct adsp_ca_timestamp *ts,
                                           float *const *cap_planar, uint32_t cap_chans);

struct adsp_ca_duplex_stats {
  uint64_t capture_pull_errors;
  uint64_t far_end_underflows;
  uint64_t send_drops;
  uint64_t ts_discontinuities;
  uint64_t valid_frames;
  uint64_t invalid_frames;
};

struct adsp_ca_duplex_ctx {
  struct adsp_gate gate;

  /* Immutable stream-lifetime metadata (written BEFORE adsp_gate_publish_ready). */
  uint32_t h_max;
  uint32_t cap_chans;
  uint32_t far_chans;
  uint32_t spk_chans;
  uint32_t send_chans;
  uint32_t sample_rate;

  /* Kernel & slab (touched ONLY while holding gate ownership bit B). */
  struct adsp_kernel_vtable vt;
  void *slab;
  uint32_t max_frames;

  /* Element-1 capture puller & preallocated lock-free far-end/send FIFOs. */
  adsp_ca_pull_capture_fn pull_capture;
  void *pull_user;
  struct adsp_spsc_fifo *far_fifo;
  struct adsp_spsc_fifo *send_fifo;

  /* Preallocated planar/interleaved scratch buffers (sized to h_max at init; zero audio-thread alloc). */
  float *cap_buf;      /* cap_chans * h_max planar */
  float *far_buf;      /* far_chans * h_max planar */
  float *far_ilv_buf;  /* far_chans * h_max interleaved scratch */
  float *val_buf;      /* h_max capture-validity floats */
  float *send_buf;     /* send_chans * h_max planar */
  float *send_ilv_buf; /* send_chans * h_max interleaved scratch */

  /* Timestamp baseline & last frame-0 diagnostic (accessed ONLY while holding gate ownership bit B). */
  double last_sample_time;
  uint32_t last_frames;
  uint32_t ts_baseline_valid;
  uint32_t last_frame0_valid;

  struct adsp_shim_stats *stats;
  struct adsp_ca_duplex_stats *dstats;
};

int adsp_ca_duplex_ctx_init(struct adsp_ca_duplex_ctx *ctx,
                            const struct adsp_kernel_vtable *vt, void *slab,
                            uint32_t sample_rate, uint32_t h_max,
                            uint32_t cap_chans, uint32_t far_chans,
                            uint32_t spk_chans, uint32_t send_chans,
                            adsp_ca_pull_capture_fn pull_capture, void *pull_user,
                            struct adsp_spsc_fifo *far_fifo, struct adsp_spsc_fifo *send_fifo,
                            struct adsp_shim_stats *stats, struct adsp_ca_duplex_stats *dstats);

void adsp_ca_duplex_ctx_destroy(struct adsp_ca_duplex_ctx *ctx);

int32_t adsp_ca_duplex_render_callback(struct adsp_ca_duplex_ctx *ctx,
                                       uint32_t *io_action_flags,
                                       const struct adsp_ca_timestamp *ts,
                                       uint32_t num_frames,
                                       struct adsp_ca_buffer_list *io_data);

#ifdef __cplusplus
}
#endif

#endif /* ALIEN_AUDIO_RT_ADSP_COREAUDIO_DUPLEX_H */
