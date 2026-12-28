/* Apple CoreAudio SDK adapter for macOS HAL and iOS RemoteIO. */
#ifdef __APPLE__

#include "adsp_coreaudio.h"
#include <adsp_coreaudio_host_leaf_s.h>

#include <AudioToolbox/AudioToolbox.h>
#include <CoreAudio/CoreAudioTypes.h>
#include <TargetConditionals.h>
#include <stdlib.h>

#define ADSP_CA_BUF(sdk, field) (offsetof(AudioBuffer, sdk) == offsetof(struct adsp_ca_buffer, field))
#define ADSP_CA_FMT(sdk, leaf) (offsetof(AudioStreamBasicDescription, sdk) == adspcastreamformat_OFF_##leaf)
_Static_assert(sizeof(struct adsp_ca_buffer) == sizeof(AudioBuffer) && ADSP_CA_BUF(mNumberChannels, num_channels) &&
               ADSP_CA_BUF(mDataByteSize, data_byte_size) && ADSP_CA_BUF(mData, data), "AudioBuffer layout mismatch");
_Static_assert(sizeof(AudioStreamBasicDescription) == adspcastreamformat_SIZEOF &&
               ADSP_CA_FMT(mSampleRate, msamplerate) && ADSP_CA_FMT(mFormatID, mformatid) &&
               ADSP_CA_FMT(mFormatFlags, mformatflags) && ADSP_CA_FMT(mBytesPerPacket, mbytesperpacket) &&
               ADSP_CA_FMT(mFramesPerPacket, mframesperpacket) && ADSP_CA_FMT(mBytesPerFrame, mbytesperframe) &&
               ADSP_CA_FMT(mChannelsPerFrame, mchannelsperframe) && ADSP_CA_FMT(mBitsPerChannel, mbitsperchannel) &&
               ADSP_CA_FMT(mReserved, mreserved), "AudioStreamBasicDescription layout mismatch");
_Static_assert(kAudioFormatLinearPCM == 1819304813u && kAudioFormatFlagIsFloat == 1u &&
               kAudioFormatFlagIsPacked == 8u && kAudioFormatFlagIsNonInterleaved == 32u,
               "PCM format constants mismatch");

static OSStatus adsp_apple_render_cb(void *ref, AudioUnitRenderActionFlags *flags,
                                     const AudioTimeStamp *time, UInt32 bus,
                                     UInt32 frames, AudioBufferList *data) {
  (void)bus;
  struct adsp_ca_timestamp ts = { time ? time->mSampleTime : 0.0, time ? time->mFlags : 0u };
  struct adsp_ca_buffer_list buffers = {
    data ? data->mNumberBuffers : 0u, data ? (struct adsp_ca_buffer *)data->mBuffers : NULL
  };
  uint32_t action = flags ? *flags : 0u;
  OSStatus status = adsp_ca_render_callback(ref, &action, &ts, frames, NULL, &buffers);
  if (flags) *flags = action;
  return status;
}

static int adsp_apple_create_and_start(void *user, struct adsp_ca_ctx *ctx, uint32_t sample_rate,
                                       uint32_t h_max, uint32_t *out_eff_rate,
                                       uint32_t *out_eff_max_slice, void **out_unit_handle) {
  if (!adsp_s_cah_create_ok(user, ctx, out_unit_handle)) return -1;
  *out_unit_handle = NULL;
  const int64_t live = *(const int64_t *)user;

#if TARGET_OS_IPHONE
  const UInt32 device_subtype = kAudioUnitSubType_RemoteIO;
#else
  const UInt32 device_subtype = kAudioUnitSubType_HALOutput;
#endif
  const AudioComponentDescription desc = {
    .componentType = kAudioUnitType_Output,
    .componentSubType = live ? device_subtype : kAudioUnitSubType_GenericOutput,
    .componentManufacturer = kAudioUnitManufacturer_Apple,
  };
  AudioComponent comp = AudioComponentFindNext(NULL, &desc);
  if (!comp) return -2;

  AudioUnit au = NULL;
  if (AudioComponentInstanceNew(comp, &au) != noErr || !au) return -3;

  AudioStreamBasicDescription format;
  adsp_s_cah_pcm_format((uint8_t *)&format, sizeof(format), sample_rate, ctx->speaker_chans);
  UInt32 max_slice = h_max;
  AURenderCallbackStruct cb = { adsp_apple_render_cb, ctx };
  /* GenericOutput needs matching input and output formats. A live output keeps the device format. */
  const struct { UInt32 id, scope, size; const void *data; int error; } props[] = {
    { kAudioUnitProperty_StreamFormat, kAudioUnitScope_Input, sizeof(format), &format, -4 },
    { kAudioUnitProperty_StreamFormat, kAudioUnitScope_Output, live ? 0u : (UInt32)sizeof(format), &format, -4 },
    { kAudioUnitProperty_MaximumFramesPerSlice, kAudioUnitScope_Global, sizeof(max_slice), &max_slice, -5 },
    { kAudioUnitProperty_SetRenderCallback, kAudioUnitScope_Input, sizeof(cb), &cb, -6 },
  };
  int error = 0;
  for (unsigned i = 0; i < sizeof(props) / sizeof(*props); i++) {
    error = props[i].error;
    if (props[i].size && AudioUnitSetProperty(au, props[i].id, props[i].scope, 0,
                                              props[i].data, props[i].size) != noErr) goto dispose;
  }
  error = -7;
  if (AudioUnitInitialize(au) != noErr) goto dispose;

  AudioStreamBasicDescription client = {0}, device = {0};
  UInt32 size = sizeof(client), frames = 0;
  error = -8;
  if (AudioUnitGetProperty(au, kAudioUnitProperty_StreamFormat, kAudioUnitScope_Input,
                           0, &client, &size) != noErr) goto uninitialize;
  size = sizeof(frames);
  error = -9;
  if (AudioUnitGetProperty(au, kAudioUnitProperty_MaximumFramesPerSlice, kAudioUnitScope_Global,
                           0, &frames, &size) != noErr) goto uninitialize;
  error = -10;
  if (!adsp_s_cah_format_ok(client.mChannelsPerFrame, client.mBitsPerChannel,
                            client.mFormatFlags, ctx->speaker_chans)) goto uninitialize;

  OSStatus device_status = -1;
  size = sizeof(device);
  if (live) device_status = AudioUnitGetProperty(au, kAudioUnitProperty_StreamFormat,
                                                 kAudioUnitScope_Output, 0, &device, &size);
  error = (int)adsp_s_cah_readback(client.mSampleRate, device.mSampleRate, device_status,
                                    sample_rate, frames, h_max, out_eff_rate, out_eff_max_slice);
  if (error) goto uninitialize;

  error = -11;
  if (live && AudioOutputUnitStart(au) != noErr) goto uninitialize;
  *out_unit_handle = au;
  return 0;

uninitialize:
  (void)AudioUnitUninitialize(au);
dispose:
  return (int)adsp_s_cah_cleanup_error(AudioComponentInstanceDispose(au), error);
}

static int adsp_apple_stop_unit(void *user, void *unit_handle) {
  enum { NO_UNIT, UNINITIALIZE, STOP_AND_UNINITIALIZE };
  const int64_t action = adsp_s_cah_stop_action(unit_handle, user);
  if (action == NO_UNIT) return 0;
  if (action == STOP_AND_UNINITIALIZE && AudioOutputUnitStop(unit_handle) != noErr) return -1;
  return AudioUnitUninitialize(unit_handle) == noErr ? 0 : -2;
}

static int adsp_apple_dispose_unit(void *user, void *unit_handle) {
  (void)user;
  return !unit_handle || AudioComponentInstanceDispose(unit_handle) == noErr ? 0 : -1;
}

int adsp_ca_apple_ops_init(struct adsp_ca_platform_ops *out_ops, void **out_host_state, int use_manual_render) {
  if (!adsp_s_cah_init_ok(out_ops, out_host_state)) return -1;
  int64_t *live = calloc(1u, sizeof(*live));
  if (!live) return -2;
  *live = adsp_s_cah_live(use_manual_render);
  *out_ops = (struct adsp_ca_platform_ops){
    live, adsp_apple_create_and_start, adsp_apple_stop_unit, adsp_apple_dispose_unit
  };
  *out_host_state = live;
  return 0;
}

void adsp_ca_apple_ops_destroy(void *host_state) {
  free(host_state);
}

#endif /* __APPLE__ */
