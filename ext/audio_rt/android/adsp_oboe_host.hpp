/* ext/audio_rt/android/adsp_oboe_host.hpp -- Oboe AudioStreamDataCallback host running both Alien kernels
 * and C++ comparator DSP callbacks through one shared I/O path (docs/ALIEN-AUDIO-DSP-DESIGN.md section 8.2 & 10.2). */
#ifndef ALIEN_AUDIO_RT_ADSP_OBOE_HOST_HPP
#define ALIEN_AUDIO_RT_ADSP_OBOE_HOST_HPP

#include <cstdint>

#include "adsp_aaudio.h"

#ifdef ADSP_HAS_OBOE
#include <oboe/Oboe.h>
#endif

namespace adsp {

/* C++ comparator callback signature matching one interleaved output render chunk. */
typedef int32_t (*CppRenderFn)(void *user, float *interleaved_out, uint32_t channels, uint32_t frames);

/* Shared Oboe callback host dispatching either an Alien adsp_aa_ctx or a C++ comparator through one I/O path.
 * Implements both AudioStreamDataCallback and AudioStreamErrorCallback so disconnects signal teardown_req (H2). */
class OboeComparatorCallback
#ifdef ADSP_HAS_OBOE
    : public oboe::AudioStreamDataCallback,
      public oboe::AudioStreamErrorCallback
#endif
{
 public:
  explicit OboeComparatorCallback(struct adsp_aa_ctx *alien_ctx)
      : alien_ctx_(alien_ctx), cpp_fn_(nullptr), cpp_user_(nullptr),
        cpp_gate_(nullptr), cpp_stats_(nullptr), cpp_h_max_(ADSP_DEFAULT_H_MAX),
        cpp_chans_(0u), cpp_teardown_req_(0u) {}

  OboeComparatorCallback(CppRenderFn fn, void *user, struct adsp_gate *gate,
                         struct adsp_shim_stats *stats, uint32_t h_max, uint32_t chans)
      : alien_ctx_(nullptr), cpp_fn_(fn), cpp_user_(user),
        cpp_gate_(gate), cpp_stats_(stats), cpp_h_max_(h_max),
        cpp_chans_(chans), cpp_teardown_req_(0u) {}

  /* True when STOP or error callback has signaled teardown on this comparator arm. */
  int teardown_requested() const {
    if (alien_ctx_ != nullptr) return adsp_aa_ctx_teardown_requested(alien_ctx_);
    return __atomic_load_n(&cpp_teardown_req_, __ATOMIC_ACQUIRE) != 0u ? 1 : 0;
  }

  /* Core dispatch shared by Oboe's onAudioReady() and unit tests without the Oboe SDK. */
  int32_t dispatch(void *audio_data, int32_t num_frames) {
    return dispatch_with_input(nullptr, audio_data, num_frames);
  }

  /* Dispatch with optional interleaved capture input (for real signal parity testing). */
  int32_t dispatch_with_input(const float *in_inter_opt, void *audio_data, int32_t num_frames) {
    if (alien_ctx_ != nullptr) {
      return adsp_aa_data_callback_ex(alien_ctx_, in_inter_opt, audio_data, num_frames);
    }
    ADSP_RT_SCOPE_ENTER();
    if (!cpp_fn_ || !cpp_gate_ || cpp_h_max_ == 0u || cpp_h_max_ > 65536u ||
        cpp_chans_ == 0u || cpp_chans_ > ADSP_AA_MAX_CHANS) {
      ADSP_RT_SCOPE_LEAVE();
      return cpp_stop_with_teardown();
    }
    if (!adsp_gate_is_ready(cpp_gate_)) {
      if (cpp_stats_) adsp_stat_inc(&cpp_stats_->callbacks_rejected_unready);
      ADSP_RT_SCOPE_LEAVE();
      return cpp_stop_with_teardown();
    }
    int oversized = (num_frames < 0 || (uint32_t)num_frames > cpp_h_max_) ? 1 : 0;
    int bad_buf = (!oversized && num_frames > 0 &&
                   (!audio_data || (((uintptr_t)audio_data) & 3u) != 0u)) ? 1 : 0;
    int gap = 0;
    enum adsp_gate_decision d = adsp_gate_try_enter(cpp_gate_, &gap);
    if (d == ADSP_GATE_HELD) {
      if (cpp_stats_) {
        adsp_stat_inc(&cpp_stats_->callbacks_rejected_held);
        if (oversized) adsp_stat_inc(&cpp_stats_->callbacks_oversized);
        else if (bad_buf) adsp_stat_inc(&cpp_stats_->callbacks_bad_buffers);
      }
      ADSP_RT_SCOPE_LEAVE();
      return cpp_stop_with_teardown();
    }
    if (d == ADSP_GATE_CLOSED) {
      if (cpp_stats_) adsp_stat_inc(&cpp_stats_->callbacks_rejected_closed);
      if (oversized || bad_buf) {
        if (cpp_stats_) {
          if (oversized) adsp_stat_inc(&cpp_stats_->callbacks_oversized);
          else adsp_stat_inc(&cpp_stats_->callbacks_bad_buffers);
        }
        ADSP_RT_SCOPE_LEAVE();
        return cpp_stop_with_teardown();
      }
      if (num_frames > 0) {
        float *dst = static_cast<float *>(audio_data);
        size_t total = static_cast<size_t>(static_cast<uint32_t>(num_frames)) * static_cast<size_t>(cpp_chans_);
        for (size_t i = 0u; i < total; i++) dst[i] = 0.0f;
      }
      ADSP_RT_SCOPE_LEAVE();
      return ADSP_AA_CONTINUE;
    }
    if (cpp_stats_) adsp_stat_inc(&cpp_stats_->callbacks_admitted);
    if (oversized || bad_buf) {
      if (cpp_stats_) {
        if (oversized) adsp_stat_inc(&cpp_stats_->callbacks_oversized);
        else adsp_stat_inc(&cpp_stats_->callbacks_bad_buffers);
      }
      adsp_gate_mark_gap(cpp_gate_);
      adsp_gate_exit(cpp_gate_);
      ADSP_RT_SCOPE_LEAVE();
      return cpp_stop_with_teardown();
    }
    /* Zero-frame callback has no frame 0: restore GAP if taken (L5, section 8.6). */
    if (num_frames == 0) {
      if (gap) adsp_gate_mark_gap(cpp_gate_);
      adsp_gate_exit(cpp_gate_);
      ADSP_RT_SCOPE_LEAVE();
      return ADSP_AA_CONTINUE;
    }
    if (cpp_stats_) {
      adsp_shim_stats_record_frames(cpp_stats_, (uint32_t)num_frames);
      if (gap) adsp_stat_inc(&cpp_stats_->gap_frames_marked);
    }
    int32_t rc = cpp_fn_(cpp_user_, static_cast<float *>(audio_data), cpp_chans_, (uint32_t)num_frames);
    if (rc != ADSP_OK) {
      float *dst = static_cast<float *>(audio_data);
      size_t total = static_cast<size_t>(static_cast<uint32_t>(num_frames)) * static_cast<size_t>(cpp_chans_);
      for (size_t i = 0u; i < total; i++) dst[i] = 0.0f;
      adsp_gate_mark_gap(cpp_gate_);
      if (cpp_stats_) adsp_stat_inc(&cpp_stats_->chunk_errors);
    } else if (cpp_stats_) {
      adsp_stat_add(&cpp_stats_->frames_rendered, (uint64_t)num_frames);
    }
    adsp_gate_exit(cpp_gate_);
    ADSP_RT_SCOPE_LEAVE();
    return ADSP_AA_CONTINUE;
  }

#ifdef ADSP_HAS_OBOE
  oboe::DataCallbackResult onAudioReady(oboe::AudioStream *stream, void *audioData, int32_t numFrames) override {
    (void)stream;
    int32_t r = dispatch(audioData, numFrames);
    return (r == ADSP_AA_CONTINUE) ? oboe::DataCallbackResult::Continue : oboe::DataCallbackResult::Stop;
  }

  void onErrorBeforeClose(oboe::AudioStream *stream, oboe::Result error) override {
    (void)stream;
    if (alien_ctx_ != nullptr) {
      adsp_aa_error_callback(alien_ctx_, static_cast<int32_t>(error));
    } else {
      __atomic_store_n(&cpp_teardown_req_, 1u, __ATOMIC_RELEASE);
    }
  }
#endif

 private:
  int32_t cpp_stop_with_teardown() {
    __atomic_store_n(&cpp_teardown_req_, 1u, __ATOMIC_RELEASE);
    return ADSP_AA_STOP;
  }

  struct adsp_aa_ctx *alien_ctx_;
  CppRenderFn cpp_fn_;
  void *cpp_user_;
  struct adsp_gate *cpp_gate_;
  struct adsp_shim_stats *cpp_stats_;
  uint32_t cpp_h_max_;
  uint32_t cpp_chans_;
  uint32_t cpp_teardown_req_;
};

#ifdef ADSP_HAS_OBOE
/* Synchronous Oboe stop + close checking every status; disconnect/closed are terminal for stop (M6, section 8.6). */
inline int oboe_stop_and_close(oboe::AudioStream *stream, struct adsp_gate *gate, uint64_t timeout_ns) {
  if (!gate || !adsp_gate_close_and_wait(gate, timeout_ns)) return -1;
  if (!stream) return 0;
  oboe::Result sr = stream->stop();
  if (sr != oboe::Result::OK && sr != oboe::Result::ErrorDisconnected && sr != oboe::Result::ErrorClosed) {
    return -2;
  }
  oboe::Result cr = stream->close();
  if (cr != oboe::Result::OK && cr != oboe::Result::ErrorClosed) return -3;
  return 0;
}
#endif

}  // namespace adsp

#endif /* ALIEN_AUDIO_RT_ADSP_OBOE_HOST_HPP */
