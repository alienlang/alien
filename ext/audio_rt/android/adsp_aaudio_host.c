/* Android NDK API 29+ host adapter for adsp_aa_platform_ops, linked with libaaudio. */
#ifdef __ANDROID__

#include "adsp_aaudio.h"
#include <adsp_aaudio_host_leaf_s.h>

#include <aaudio/AAudio.h>

/* Operation tags consumed by adsp_s_aa_host_no_stream. */
enum { AA_NOOP = 0, AA_START = 1, AA_STATE = 2, AA_XRUNS = 3 };
enum {
  AA_OPEN_FAILED = -1,
  AA_OPEN_MODE_FAILED = -2,
  AA_RETRY_CLOSE_FAILED = -2
};

/* Verify compile-time ABI parity with Android NDK <aaudio/AAudio.h> (M5). */
_Static_assert(ADSP_AA_CONTINUE == AAUDIO_CALLBACK_RESULT_CONTINUE, "AAUDIO_CALLBACK_RESULT_CONTINUE mismatch");
_Static_assert(ADSP_AA_STOP == AAUDIO_CALLBACK_RESULT_STOP, "AAUDIO_CALLBACK_RESULT_STOP mismatch");
_Static_assert(ADSP_AA_OK == AAUDIO_OK, "AAUDIO_OK mismatch");
_Static_assert(ADSP_AA_ERR_DISCONNECTED == AAUDIO_ERROR_DISCONNECTED, "AAUDIO_ERROR_DISCONNECTED mismatch");
_Static_assert(ADSP_AA_ERR_INVALID_STATE == AAUDIO_ERROR_INVALID_STATE, "AAUDIO_ERROR_INVALID_STATE mismatch");
_Static_assert(ADSP_AA_ERR_INVALID_HANDLE == AAUDIO_ERROR_INVALID_HANDLE && ADSP_AA_ERR_INVALID_HANDLE == -892, "AAudio host leaf invalid handle mismatch");
_Static_assert(ADSP_AA_ERR_TIMEOUT == AAUDIO_ERROR_TIMEOUT, "AAUDIO_ERROR_TIMEOUT mismatch");
_Static_assert(ADSP_AA_STATE_STOPPED == AAUDIO_STREAM_STATE_STOPPED, "AAUDIO_STREAM_STATE_STOPPED mismatch");
_Static_assert(ADSP_AA_STATE_CLOSING == AAUDIO_STREAM_STATE_CLOSING, "AAUDIO_STREAM_STATE_CLOSING mismatch");
_Static_assert(ADSP_AA_STATE_CLOSED == AAUDIO_STREAM_STATE_CLOSED && ADSP_AA_STATE_CLOSED == 12, "AAudio host leaf closed state mismatch");
_Static_assert(ADSP_AA_STATE_DISCONNECTED == AAUDIO_STREAM_STATE_DISCONNECTED, "AAUDIO_STREAM_STATE_DISCONNECTED mismatch");
_Static_assert(ADSP_AA_FORMAT_PCM_FLOAT == AAUDIO_FORMAT_PCM_FLOAT, "AAUDIO_FORMAT_PCM_FLOAT mismatch");

static aaudio_data_callback_result_t adsp_ndk_data_cb(AAudioStream *stream, void *userData,
                                                      void *audioData, int32_t numFrames) {
  (void)stream;
  return adsp_aa_data_callback(userData, audioData, numFrames);
}

static void adsp_ndk_error_cb(AAudioStream *stream, void *userData, aaudio_result_t error) {
  (void)stream;
  adsp_aa_error_callback(userData, error);
}

static int adsp_ndk_open_mode(struct adsp_aa_ctx *ctx, uint32_t req_rate, uint32_t speaker_chans,
                              uint32_t h_max, aaudio_sharing_mode_t sharing,
                              struct adsp_aa_stream_info *out_info, AAudioStream **out_stream) {
  AAudioStreamBuilder *builder = NULL;
  aaudio_result_t r = AAudio_createStreamBuilder(&builder);
  if (!adsp_s_aa_host_handle_ok(r, builder != NULL)) return AA_OPEN_FAILED;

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
  r = AAudioStreamBuilder_openStream(builder, &s);
  AAudioStreamBuilder_delete(builder);
  if (!adsp_s_aa_host_handle_ok(r, s != NULL)) return AA_OPEN_MODE_FAILED;

  int32_t burst = AAudioStream_getFramesPerBurst(s);
  int32_t cap = AAudioStream_getBufferCapacityInFrames(s);
  int32_t want_sz = (int32_t)adsp_s_aa_host_buffer_request(cap, burst, h_max);
  if (want_sz < 0) {
    AAudioStream_close(s);
    return want_sz;
  }
  int32_t set_sz = AAudioStream_setBufferSizeInFrames(s, want_sz);
  int32_t eff_sz = adsp_s_aa_host_buffer_set_ok(set_sz) ? set_sz : AAudioStream_getBufferSizeInFrames(s);

  if (out_info) {
    out_info->format = AAudioStream_getFormat(s);
    out_info->sample_rate = AAudioStream_getSampleRate(s);
    out_info->channel_count = AAudioStream_getChannelCount(s);
    out_info->performance_mode = AAudioStream_getPerformanceMode(s);
    out_info->sharing_mode = AAudioStream_getSharingMode(s);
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
  if (!adsp_s_aa_host_request_ok(ctx != NULL, req_rate, speaker_chans, h_max, ADSP_AA_MAX_CHANS)) return AA_OPEN_FAILED;
  int rc = adsp_ndk_open_mode(ctx, req_rate, speaker_chans, h_max, AAUDIO_SHARING_MODE_EXCLUSIVE, out_info, &s);
  int32_t exclusive_rate = s && out_info ? out_info->sample_rate : 0;
  if (adsp_s_aa_host_retry_shared(rc, out_info != NULL, exclusive_rate, req_rate)) {
    if (s && !adsp_s_aa_host_handle_ok(AAudioStream_close(s), 1)) return AA_RETRY_CLOSE_FAILED;
    s = NULL;
    rc = adsp_ndk_open_mode(ctx, req_rate, speaker_chans, h_max, AAUDIO_SHARING_MODE_SHARED, out_info, &s);
    if (!adsp_s_aa_host_handle_ok(rc, s != NULL)) return AA_OPEN_FAILED;
  }
  *out_stream = s;
  return 0;
}

static int32_t adsp_ndk_start_stream(void *user, void *stream) {
  (void)user;
  return stream ? AAudioStream_requestStart(stream) : (int32_t)adsp_s_aa_host_no_stream(AA_START);
}

static int32_t adsp_ndk_get_state(void *user, void *stream) {
  (void)user;
  return stream ? AAudioStream_getState(stream) : (int32_t)adsp_s_aa_host_no_stream(AA_STATE);
}

static int32_t adsp_ndk_request_stop(void *user, void *stream) {
  (void)user;
  return stream ? AAudioStream_requestStop(stream) : (int32_t)adsp_s_aa_host_no_stream(AA_NOOP);
}

static int32_t adsp_ndk_wait_state(void *user, void *stream, int32_t input_state,
                                   int32_t *next_state, int64_t timeout_ns) {
  (void)user;
  if (!stream) return (int32_t)adsp_s_aa_host_no_stream(AA_NOOP);
  aaudio_stream_state_t ns = input_state;
  aaudio_result_t r = AAudioStream_waitForStateChange(stream, input_state, &ns, timeout_ns);
  if (next_state) *next_state = ns;
  return r;
}

static int32_t adsp_ndk_close_stream(void *user, void *stream) {
  (void)user;
  return stream ? AAudioStream_close(stream) : (int32_t)adsp_s_aa_host_no_stream(AA_NOOP);
}

static int32_t adsp_ndk_get_xruns(void *user, void *stream) {
  (void)user;
  return stream ? AAudioStream_getXRunCount(stream) : (int32_t)adsp_s_aa_host_no_stream(AA_XRUNS);
}

int adsp_aa_android_ops_init(struct adsp_aa_platform_ops *out_ops, void **out_host_state) {
  if (!out_ops) return -1;
  *out_ops = (struct adsp_aa_platform_ops){
    .open_stream = adsp_ndk_open_stream, .start_stream = adsp_ndk_start_stream,
    .get_state = adsp_ndk_get_state, .request_stop = adsp_ndk_request_stop,
    .wait_for_state_change = adsp_ndk_wait_state, .close_stream = adsp_ndk_close_stream,
    .get_xrun_count = adsp_ndk_get_xruns,
  };
  if (out_host_state) *out_host_state = NULL;
  return 0;
}

void adsp_aa_android_ops_destroy(void *host_state) {
  (void)host_state;
}

#endif /* __ANDROID__ */
