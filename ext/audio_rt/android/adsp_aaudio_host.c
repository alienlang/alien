/* ext/audio_rt/android/adsp_aaudio_host.c -- Android NDK API 29+ AAudio host adapter implementing
 * adsp_aa_platform_ops (docs/ALIEN-AUDIO-DSP-DESIGN.md sections 8.2 and 8.6).
 * Compiled on __ANDROID__ targets and linked against libaaudio. */
#ifdef __ANDROID__

#include "adsp_aaudio.h"

#include <aaudio/AAudio.h>
#include <limits.h>
#include <stdlib.h>
#include <string.h>

/* Verify compile-time ABI parity with Android NDK <aaudio/AAudio.h> (M5). */
_Static_assert(ADSP_AA_CONTINUE == AAUDIO_CALLBACK_RESULT_CONTINUE, "AAUDIO_CALLBACK_RESULT_CONTINUE mismatch");
_Static_assert(ADSP_AA_STOP == AAUDIO_CALLBACK_RESULT_STOP, "AAUDIO_CALLBACK_RESULT_STOP mismatch");
_Static_assert(ADSP_AA_OK == AAUDIO_OK, "AAUDIO_OK mismatch");
_Static_assert(ADSP_AA_ERR_DISCONNECTED == AAUDIO_ERROR_DISCONNECTED, "AAUDIO_ERROR_DISCONNECTED mismatch");
_Static_assert(ADSP_AA_ERR_INVALID_STATE == AAUDIO_ERROR_INVALID_STATE, "AAUDIO_ERROR_INVALID_STATE mismatch");
_Static_assert(ADSP_AA_ERR_INVALID_HANDLE == AAUDIO_ERROR_INVALID_HANDLE, "AAUDIO_ERROR_INVALID_HANDLE mismatch");
_Static_assert(ADSP_AA_ERR_TIMEOUT == AAUDIO_ERROR_TIMEOUT, "AAUDIO_ERROR_TIMEOUT mismatch");
_Static_assert(ADSP_AA_STATE_STOPPED == AAUDIO_STREAM_STATE_STOPPED, "AAUDIO_STREAM_STATE_STOPPED mismatch");
_Static_assert(ADSP_AA_STATE_CLOSING == AAUDIO_STREAM_STATE_CLOSING, "AAUDIO_STREAM_STATE_CLOSING mismatch");
_Static_assert(ADSP_AA_STATE_CLOSED == AAUDIO_STREAM_STATE_CLOSED, "AAUDIO_STREAM_STATE_CLOSED mismatch");
_Static_assert(ADSP_AA_STATE_DISCONNECTED == AAUDIO_STREAM_STATE_DISCONNECTED, "AAUDIO_STREAM_STATE_DISCONNECTED mismatch");
_Static_assert(ADSP_AA_FORMAT_PCM_FLOAT == AAUDIO_FORMAT_PCM_FLOAT, "AAUDIO_FORMAT_PCM_FLOAT mismatch");

static aaudio_data_callback_result_t adsp_ndk_data_cb(AAudioStream *stream, void *userData,
                                                      void *audioData, int32_t numFrames) {
  (void)stream;
  struct adsp_aa_ctx *ctx = (struct adsp_aa_ctx *)userData;
  return (aaudio_data_callback_result_t)adsp_aa_data_callback(ctx, audioData, numFrames);
}

static void adsp_ndk_error_cb(AAudioStream *stream, void *userData, aaudio_result_t error) {
  (void)stream;
  struct adsp_aa_ctx *ctx = (struct adsp_aa_ctx *)userData;
  adsp_aa_error_callback(ctx, (int32_t)error);
}

static int adsp_ndk_open_mode(struct adsp_aa_ctx *ctx, uint32_t req_rate, uint32_t speaker_chans,
                              uint32_t h_max, aaudio_sharing_mode_t sharing,
                              struct adsp_aa_stream_info *out_info, AAudioStream **out_stream) {
  if (!ctx || req_rate == 0u || req_rate > (uint32_t)INT32_MAX ||
      h_max == 0u || h_max > (uint32_t)INT32_MAX ||
      speaker_chans == 0u || speaker_chans > ADSP_AA_MAX_CHANS) {
    return -1;
  }
  AAudioStreamBuilder *builder = NULL;
  if (AAudio_createStreamBuilder(&builder) != AAUDIO_OK || !builder) return -1;

  AAudioStreamBuilder_setDirection(builder, AAUDIO_DIRECTION_OUTPUT);
  AAudioStreamBuilder_setFormat(builder, AAUDIO_FORMAT_PCM_FLOAT);
  AAudioStreamBuilder_setChannelCount(builder, (int32_t)speaker_chans);
  AAudioStreamBuilder_setSampleRate(builder, (int32_t)req_rate);
  AAudioStreamBuilder_setPerformanceMode(builder, AAUDIO_PERFORMANCE_MODE_LOW_LATENCY);
  AAudioStreamBuilder_setSharingMode(builder, sharing);
  AAudioStreamBuilder_setBufferCapacityInFrames(builder, (int32_t)h_max);
  AAudioStreamBuilder_setDataCallback(builder, adsp_ndk_data_cb, ctx);
  AAudioStreamBuilder_setErrorCallback(builder, adsp_ndk_error_cb, ctx);

  AAudioStream *s = NULL;
  aaudio_result_t r = AAudioStreamBuilder_openStream(builder, &s);
  AAudioStreamBuilder_delete(builder);
  if (r != AAUDIO_OK || !s) return -2;

  int32_t burst = AAudioStream_getFramesPerBurst(s);
  int32_t cap = AAudioStream_getBufferCapacityInFrames(s);
  if (cap <= 0 || (uint32_t)cap > h_max) {
    AAudioStream_close(s);
    return -3;
  }
  int32_t want_sz = (burst > 0 && burst <= cap / 2) ? (burst * 2) : cap;
  int32_t set_sz = AAudioStream_setBufferSizeInFrames(s, want_sz);
  int32_t eff_sz = (set_sz > 0) ? set_sz : AAudioStream_getBufferSizeInFrames(s);

  if (out_info) {
    out_info->format = (int32_t)AAudioStream_getFormat(s);
    out_info->sample_rate = AAudioStream_getSampleRate(s);
    out_info->channel_count = AAudioStream_getChannelCount(s);
    out_info->performance_mode = (int32_t)AAudioStream_getPerformanceMode(s);
    out_info->sharing_mode = (int32_t)AAudioStream_getSharingMode(s);
    out_info->frames_per_burst = burst;
    out_info->buffer_capacity = cap;
    out_info->buffer_size = eff_sz;
    out_info->xrun_probe_result = AAudioStream_getXRunCount(s);
  }

  *out_stream = s;
  return 0;
}

static int adsp_ndk_open_stream(void *user, struct adsp_aa_ctx *ctx, uint32_t req_rate,
                                uint32_t speaker_chans, uint32_t h_max,
                                struct adsp_aa_stream_info *out_info, void **out_stream) {
  (void)user;
  AAudioStream *s = NULL;
  /* Prefer exclusive mode at req_rate; fall back to shared mode when exclusive cannot provide rate (section 8.2). */
  int rc = adsp_ndk_open_mode(ctx, req_rate, speaker_chans, h_max, AAUDIO_SHARING_MODE_EXCLUSIVE, out_info, &s);
  if (rc != 0 || (out_info && out_info->sample_rate != (int32_t)req_rate)) {
    if (s) {
      if (AAudioStream_close(s) != AAUDIO_OK) return -2;
      s = NULL;
    }
    rc = adsp_ndk_open_mode(ctx, req_rate, speaker_chans, h_max, AAUDIO_SHARING_MODE_SHARED, out_info, &s);
    if (rc != 0 || !s) return -1;
  }
  *out_stream = (void *)s;
  return 0;
}

static int32_t adsp_ndk_start_stream(void *user, void *stream) {
  (void)user;
  return stream ? (int32_t)AAudioStream_requestStart((AAudioStream *)stream) : ADSP_AA_ERR_INVALID_HANDLE;
}

static int32_t adsp_ndk_get_state(void *user, void *stream) {
  (void)user;
  return stream ? (int32_t)AAudioStream_getState((AAudioStream *)stream) : ADSP_AA_STATE_CLOSED;
}

static int32_t adsp_ndk_request_stop(void *user, void *stream) {
  (void)user;
  return stream ? (int32_t)AAudioStream_requestStop((AAudioStream *)stream) : ADSP_AA_OK;
}

static int32_t adsp_ndk_wait_state(void *user, void *stream, int32_t input_state,
                                   int32_t *next_state, int64_t timeout_ns) {
  (void)user;
  if (!stream) return ADSP_AA_OK;
  aaudio_stream_state_t ns = (aaudio_stream_state_t)input_state;
  aaudio_result_t r = AAudioStream_waitForStateChange((AAudioStream *)stream,
                                                      (aaudio_stream_state_t)input_state, &ns, timeout_ns);
  if (next_state) *next_state = (int32_t)ns;
  return (int32_t)r;
}

static int32_t adsp_ndk_close_stream(void *user, void *stream) {
  (void)user;
  return stream ? (int32_t)AAudioStream_close((AAudioStream *)stream) : ADSP_AA_OK;
}

static int32_t adsp_ndk_get_xruns(void *user, void *stream) {
  (void)user;
  return stream ? AAudioStream_getXRunCount((AAudioStream *)stream) : -1;
}

int adsp_aa_android_ops_init(struct adsp_aa_platform_ops *out_ops, void **out_host_state) {
  if (!out_ops) return -1;
  out_ops->user = NULL;
  out_ops->open_stream = adsp_ndk_open_stream;
  out_ops->start_stream = adsp_ndk_start_stream;
  out_ops->get_state = adsp_ndk_get_state;
  out_ops->request_stop = adsp_ndk_request_stop;
  out_ops->wait_for_state_change = adsp_ndk_wait_state;
  out_ops->close_stream = adsp_ndk_close_stream;
  out_ops->get_xrun_count = adsp_ndk_get_xruns;
  if (out_host_state) *out_host_state = NULL;
  return 0;
}

void adsp_aa_android_ops_destroy(void *host_state) {
  (void)host_state;
}

#endif /* __ANDROID__ */
