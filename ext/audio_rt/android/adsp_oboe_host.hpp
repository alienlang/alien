/* Oboe host running Alien kernels and C++ comparators through one I/O path (audio design 8.2, 10.2). */
#ifndef ALIEN_AUDIO_RT_ADSP_OBOE_HOST_HPP
#define ALIEN_AUDIO_RT_ADSP_OBOE_HOST_HPP

#include <cstdint>

#include "adsp_aaudio.h"
#include "adsp_oboe_host_leaf_s.h"

#ifdef ADSP_HAS_OBOE
#include <oboe/Oboe.h>
#endif

namespace adsp {

typedef int32_t (*CppRenderFn)(void *user, float *interleaved_out, uint32_t channels, uint32_t frames);

/* Data and error callback for either arm, so a disconnect signals teardown_req (H2). */
class OboeComparatorCallback
#ifdef ADSP_HAS_OBOE
    : public oboe::AudioStreamDataCallback,
      public oboe::AudioStreamErrorCallback
#endif
{
 public:
  explicit OboeComparatorCallback(struct adsp_aa_ctx *alien_ctx) : alien_ctx_(alien_ctx) {}

  OboeComparatorCallback(CppRenderFn fn, void *user, struct adsp_gate *gate,
                         struct adsp_shim_stats *stats, uint32_t h_max, uint32_t chans)
      : cpp_fn_(fn), cpp_user_(user), cpp_gate_(fn && adsp_s_oboe_config_ok(h_max, chans) ? gate : nullptr),
        cpp_stats_(stats), cpp_h_max_(h_max), cpp_chans_(chans) {
    cpp_prebind();
  }

  int teardown_requested() const {
    if (alien_ctx_ != nullptr) return adsp_aa_ctx_teardown_requested(alien_ctx_);
    return __atomic_load_n(&cpp_teardown_req_, __ATOMIC_ACQUIRE) != 0u ? 1 : 0;
  }

  int32_t dispatch(void *d, int32_t n) { return dispatch_with_input(nullptr, d, n); }

  int32_t dispatch_with_input(const float *in_inter_opt, void *audio_data, int32_t num_frames) {
    if (alien_ctx_) return adsp_aa_data_callback_ex(alien_ctx_, in_inter_opt, audio_data, num_frames);
    ADSP_RT_SCOPE_ENTER();
    if (!cpp_gate_) return cpp_stop_with_teardown();
    if (!adsp_gate_is_ready(cpp_gate_)) {
      if (cpp_stats_) adsp_stat_inc(&cpp_stats_->callbacks_rejected_unready);
      return cpp_stop_with_teardown();
    }
    int ve = adsp_aa_validate_cb(num_frames, cpp_h_max_, audio_data), gap = 0;
    auto gate = adsp_gate_try_enter(cpp_gate_, &gap);
    auto plan = adsp_s_oboe_callback_plan(gate, ve, num_frames, cpp_chans_, gap);
    if (cpp_stats_) {
      adsp_stat_inc(&(cpp_stats_->*gate_counters[gate]));
      if (plan & (Oversized | BadBuffer))
        adsp_stat_inc(plan & Oversized ? &cpp_stats_->callbacks_oversized : &cpp_stats_->callbacks_bad_buffers);
    }
    if (plan & Render) {
      auto frames = static_cast<uint32_t>(num_frames);
      if (cpp_stats_) {
        adsp_shim_stats_record_frames(cpp_stats_, frames);
        if (plan & CountGap) adsp_stat_inc(&cpp_stats_->gap_frames_marked);
      }
      auto status = cpp_fn_(cpp_user_, static_cast<float *>(audio_data), cpp_chans_, frames);
      if (auto samples = adsp_s_oboe_render_silence(status, frames, cpp_chans_)) {
        cpp_zero(audio_data, samples);
        adsp_gate_mark_gap(cpp_gate_);
        if (cpp_stats_) adsp_stat_inc(&cpp_stats_->chunk_errors);
      } else if (cpp_stats_) {
        adsp_stat_add(&cpp_stats_->frames_rendered, frames);
      }
    } else {
      if (auto samples = plan >> SampleShift) cpp_zero(audio_data, samples);
      if (plan & MarkGap) adsp_gate_mark_gap(cpp_gate_);
    }
    if (plan & Exit) adsp_gate_exit(cpp_gate_);
    if (plan & Stop) return cpp_stop_with_teardown();
    return cpp_leave(ADSP_AA_CONTINUE);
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
  /* Bind the shared callback helpers on the control thread even with -Wl,-z,lazy.
   * These arguments make the calls no-ops. The Oboe policy is linked locally. */
  static void cpp_prebind() {
    uint32_t word = 1u;
    volatile int32_t sink = adsp_aa_validate_cb(0, 1u, nullptr);
    adsp_aa_zero_u32(&word, 0, 0);
    adsp_shim_stats_record_frames(nullptr, 0u);
    ADSP_RT_SCOPE_ENTER(); ADSP_RT_SCOPE_LEAVE();
    sink = sink + static_cast<int32_t>(word);
  }

  enum { Stop = 1, Exit = 2, MarkGap = 4, Render = 8, CountGap = 16, Oversized = 32, BadBuffer = 64, SampleShift = 7 };
  static_assert(ADSP_AA_MAX_CHANS == 32u && ADSP_OK == 0);
  static_assert(ADSP_GATE_ADMITTED == 0 && ADSP_GATE_HELD == 1 && ADSP_GATE_CLOSED == 2);
  static constexpr uint64_t adsp_shim_stats::*gate_counters[] = {
    &adsp_shim_stats::callbacks_admitted, &adsp_shim_stats::callbacks_rejected_held,
    &adsp_shim_stats::callbacks_rejected_closed,
  };

  static void cpp_zero(void *d, int64_t samples) { adsp_aa_zero_u32(static_cast<uint32_t *>(d), 0, samples); }
  int32_t cpp_leave(int32_t rc) { ADSP_RT_SCOPE_LEAVE(); return rc; }
  int32_t cpp_stop_with_teardown() {
    ADSP_RT_SCOPE_LEAVE();
    __atomic_store_n(&cpp_teardown_req_, 1u, __ATOMIC_RELEASE);
    return ADSP_AA_STOP;
  }

  struct adsp_aa_ctx *alien_ctx_ = nullptr;
  CppRenderFn cpp_fn_ = nullptr;
  void *cpp_user_ = nullptr;
  struct adsp_gate *cpp_gate_ = nullptr;
  struct adsp_shim_stats *cpp_stats_ = nullptr;
  uint32_t cpp_h_max_ = ADSP_DEFAULT_H_MAX, cpp_chans_ = 0u, cpp_teardown_req_ = 0u;
};

#ifdef ADSP_HAS_OBOE
/* Stop and close, checking each status; disconnect and closed end the stop (M6, 8.6). */
inline int oboe_stop_and_close(oboe::AudioStream *stream, struct adsp_gate *gate, uint64_t timeout_ns) {
  constexpr auto closed = static_cast<int32_t>(oboe::Result::ErrorClosed);
  constexpr auto disconnected = static_cast<int32_t>(oboe::Result::ErrorDisconnected);
  static_assert(static_cast<int32_t>(oboe::Result::OK) == 0);
  auto next = adsp_s_oboe_close_begin(gate && adsp_gate_close_and_wait(gate, timeout_ns), stream != nullptr);
  if (next <= 0) return static_cast<int>(next);
  auto status = adsp_s_oboe_stop_result(static_cast<int32_t>(stream->stop()), disconnected, closed);
  return static_cast<int>(status ? status : adsp_s_oboe_close_result(static_cast<int32_t>(stream->close()), closed));
}
#endif

}  // namespace adsp

#endif /* ALIEN_AUDIO_RT_ADSP_OBOE_HOST_HPP */
