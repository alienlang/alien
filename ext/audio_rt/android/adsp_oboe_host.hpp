/* Oboe host running Alien kernels and C++ comparators through one I/O path (audio design 8.2, 10.2). */
#ifndef ALIEN_AUDIO_RT_ADSP_OBOE_HOST_HPP
#define ALIEN_AUDIO_RT_ADSP_OBOE_HOST_HPP

#include <cstddef>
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
    if (alien_ctx_) return adsp_aa_ctx_teardown_requested(alien_ctx_);
    return __atomic_load_n(&cpp_teardown_req_, __ATOMIC_ACQUIRE) != 0u;
  }

  int32_t dispatch(void *d, int32_t n) { return dispatch_with_input(nullptr, d, n); }

  int32_t dispatch_with_input(const float *in_inter_opt, void *audio_data, int32_t num_frames) {
    if (alien_ctx_) return adsp_aa_data_callback_ex(alien_ctx_, in_inter_opt, audio_data, num_frames);
    ADSP_RT_SCOPE_ENTER();
    const bool stop = !cpp_gate_ || cpp_run(audio_data, num_frames);
    ADSP_RT_SCOPE_LEAVE();
    if (stop) cpp_request_teardown();
    return stop ? ADSP_AA_STOP : ADSP_AA_CONTINUE;
  }

#ifdef ADSP_HAS_OBOE
  oboe::DataCallbackResult onAudioReady(oboe::AudioStream *, void *audioData, int32_t numFrames) override {
    return dispatch(audioData, numFrames) == ADSP_AA_CONTINUE ? oboe::DataCallbackResult::Continue
                                                              : oboe::DataCallbackResult::Stop;
  }

  void onErrorBeforeClose(oboe::AudioStream *, oboe::Result error) override {
    if (alien_ctx_) adsp_aa_error_callback(alien_ctx_, static_cast<int32_t>(error));
    else cpp_request_teardown();
  }
#endif

 private:
  /* Bind the shared callback helpers on the control thread even with -Wl,-z,lazy.
   * These arguments make the calls no-ops. The Oboe policy is linked locally. */
  static void cpp_prebind() {
    (void)adsp_aa_validate_cb(0, 1u, nullptr);
    adsp_aa_zero_u32(nullptr, 0, 0);
    adsp_shim_stats_record_frames(nullptr, 0u);
    ADSP_RT_SCOPE_ENTER(); ADSP_RT_SCOPE_LEAVE();
  }

  /* Gate decision and plan bits of adsp_s_oboe_admit and adsp_s_oboe_render_done. */
  enum { NotReady = 3, Stop = 1, Exit = 2, MarkGap = 4, Render = 8, SampleShift = 4 };
  /* The leaf's layout, from its generated header, must match the C struct field by field. */
#define ADSP_OBOE_PIN(field) (offsetof(struct adsp_shim_stats, field) == adsp_shim_stats_OFF_##field)
  static_assert(sizeof(struct adsp_shim_stats) == adsp_shim_stats_SIZEOF && ADSP_OBOE_PIN(callbacks_admitted) &&
                ADSP_OBOE_PIN(callbacks_rejected_unready) && ADSP_OBOE_PIN(callbacks_rejected_closed) &&
                ADSP_OBOE_PIN(callbacks_rejected_held) && ADSP_OBOE_PIN(callbacks_oversized) &&
                ADSP_OBOE_PIN(callbacks_bad_buffers) && ADSP_OBOE_PIN(chunk_errors) && ADSP_OBOE_PIN(ts_discontinuities) &&
                ADSP_OBOE_PIN(gap_frames_marked) && ADSP_OBOE_PIN(frames_rendered) && ADSP_OBOE_PIN(restarts) &&
                ADSP_OBOE_PIN(min_callback_frames) && ADSP_OBOE_PIN(max_callback_frames),
                "adsp_oboe_host_leaf_s.aln layout mismatch");
#undef ADSP_OBOE_PIN
  static_assert(ADSP_AA_MAX_CHANS == 32u && ADSP_OK == 0 && ADSP_GATE_ADMITTED == 0 && ADSP_GATE_HELD == 1 && ADSP_GATE_CLOSED == 2);

  /* Run one comparator callback and return whether the stream must stop. */
  bool cpp_run(void *audio_data, int32_t num_frames) {
    int gate = NotReady, ve = 0, gap = 0;
    if (adsp_gate_is_ready(cpp_gate_)) {
      ve = adsp_aa_validate_cb(num_frames, cpp_h_max_, audio_data);
      gate = adsp_gate_try_enter(cpp_gate_, &gap);
    }
    auto stats = reinterpret_cast<uint8_t *>(cpp_stats_);
    const int64_t stats_len = stats ? sizeof(*cpp_stats_) : 0;
    auto plan = adsp_s_oboe_admit(stats, stats_len, gate, ve, num_frames, cpp_chans_, gap);
    if (plan & Render) {
      auto frames = static_cast<uint32_t>(num_frames);
      adsp_shim_stats_record_frames(cpp_stats_, frames);
      auto status = cpp_fn_(cpp_user_, static_cast<float *>(audio_data), cpp_chans_, frames);
      plan = adsp_s_oboe_render_done(stats, stats_len, status, frames, cpp_chans_);
    }
    if (auto samples = plan >> SampleShift) adsp_aa_zero_u32(static_cast<uint32_t *>(audio_data), 0, samples);
    if (plan & MarkGap) adsp_gate_mark_gap(cpp_gate_);
    if (plan & Exit) adsp_gate_exit(cpp_gate_);
    return plan & Stop;
  }

  void cpp_request_teardown() { __atomic_store_n(&cpp_teardown_req_, 1u, __ATOMIC_RELEASE); }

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
