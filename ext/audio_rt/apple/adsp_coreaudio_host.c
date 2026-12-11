/* ext/audio_rt/apple/adsp_coreaudio_host.c -- Apple macOS 14+ (HAL) & iOS 17+ (RemoteIO) CoreAudio
 * AudioUnit adapter implementing adsp_ca_platform_ops (docs/ALIEN-AUDIO-DSP-DESIGN.md section 8.1 & 8.6).
 * Compiled only on __APPLE__ targets; links against AudioToolbox / CoreAudio / CoreFoundation. */
#ifdef __APPLE__

#include "adsp_coreaudio.h"

#include <AudioToolbox/AudioToolbox.h>
#include <CoreAudio/CoreAudioTypes.h>
#include <TargetConditionals.h>
#include <math.h>
#include <stdlib.h>
#include <string.h>

_Static_assert(sizeof(struct adsp_ca_buffer) == sizeof(AudioBuffer), "AudioBuffer size mismatch");
_Static_assert(offsetof(struct adsp_ca_buffer, num_channels) == offsetof(AudioBuffer, mNumberChannels),
               "mNumberChannels offset mismatch");
_Static_assert(offsetof(struct adsp_ca_buffer, data_byte_size) == offsetof(AudioBuffer, mDataByteSize),
               "mDataByteSize offset mismatch");
_Static_assert(offsetof(struct adsp_ca_buffer, data) == offsetof(AudioBuffer, mData),
               "mData offset mismatch");

struct adsp_apple_host {
  int use_manual_render;
  uint64_t hal_overloads;
};

/* C-only AURenderCallback forwarding directly to adsp_ca_render_callback (zero ObjC/Swift calls). */
static OSStatus adsp_apple_render_cb(void *inRefCon, AudioUnitRenderActionFlags *ioActionFlags,
                                     const AudioTimeStamp *inTimeStamp, UInt32 inBusNumber,
                                     UInt32 inNumberFrames, AudioBufferList *ioData) {
  (void)inBusNumber;
  struct adsp_ca_ctx *ctx = (struct adsp_ca_ctx *)inRefCon;
  struct adsp_ca_timestamp ts;
  ts.sample_time = inTimeStamp ? (double)inTimeStamp->mSampleTime : 0.0;
  ts.flags = inTimeStamp ? (uint32_t)inTimeStamp->mFlags : 0u;
  uint32_t flags = ioActionFlags ? (uint32_t)(*ioActionFlags) : 0u;

  struct adsp_ca_buffer_list bl;
  bl.num_buffers = ioData ? (uint32_t)ioData->mNumberBuffers : 0u;
  bl.buffers = ioData ? (struct adsp_ca_buffer *)ioData->mBuffers : NULL;

  OSStatus st = (OSStatus)adsp_ca_render_callback(ctx, &flags, &ts, (uint32_t)inNumberFrames, NULL, &bl);
  if (ioActionFlags) *ioActionFlags = (AudioUnitRenderActionFlags)flags;
  return st;
}

/* Dispose helper returning -100 if AudioComponentInstanceDispose fails after callback registration (M3). */
static int adsp_apple_cleanup_fail(AudioUnit au, int initialized, int err_code) {
  if (initialized) (void)AudioUnitUninitialize(au);
  if (AudioComponentInstanceDispose(au) != noErr) return -100;
  return err_code;
}

/* Configure & initialize an AudioUnit and read back effective rate/slice BEFORE starting AudioOutputUnitStart. */
static int adsp_apple_configure_unit(struct adsp_apple_host *host, struct adsp_ca_ctx *ctx,
                                     uint32_t sample_rate, uint32_t h_max,
                                     uint32_t *out_eff_rate, uint32_t *out_eff_max_slice,
                                     AudioUnit *out_au) {
  AudioComponentDescription desc;
  memset(&desc, 0, sizeof(desc));
  desc.componentType = kAudioUnitType_Output;
#if TARGET_OS_IPHONE
  desc.componentSubType = host->use_manual_render ? kAudioUnitSubType_GenericOutput : kAudioUnitSubType_RemoteIO;
#else
  desc.componentSubType = host->use_manual_render ? kAudioUnitSubType_GenericOutput : kAudioUnitSubType_HALOutput;
#endif
  desc.componentManufacturer = kAudioUnitManufacturer_Apple;

  AudioComponent comp = AudioComponentFindNext(NULL, &desc);
  if (!comp) return -2;

  AudioUnit au = NULL;
  if (AudioComponentInstanceNew(comp, &au) != noErr || !au) return -3;

  /* Set float32 non-interleaved format on input scope of output element 0 (section 8.1). */
  AudioStreamBasicDescription asbd;
  memset(&asbd, 0, sizeof(asbd));
  asbd.mSampleRate = (Float64)sample_rate;
  asbd.mFormatID = kAudioFormatLinearPCM;
  asbd.mFormatFlags = kAudioFormatFlagIsFloat | kAudioFormatFlagIsPacked | kAudioFormatFlagIsNonInterleaved;
  asbd.mBitsPerChannel = 32u;
  asbd.mChannelsPerFrame = ctx->speaker_chans;
  asbd.mFramesPerPacket = 1u;
  asbd.mBytesPerFrame = 4u;
  asbd.mBytesPerPacket = 4u;

  OSStatus st = AudioUnitSetProperty(au, kAudioUnitProperty_StreamFormat,
                                     kAudioUnitScope_Input, 0, &asbd, (UInt32)sizeof(asbd));
  if (st != noErr) return adsp_apple_cleanup_fail(au, 0, -4);
  if (host->use_manual_render) {
    /* GenericOutput does not SRC; its output scope must match its input scope format. */
    st = AudioUnitSetProperty(au, kAudioUnitProperty_StreamFormat,
                              kAudioUnitScope_Output, 0, &asbd, (UInt32)sizeof(asbd));
    if (st != noErr) return adsp_apple_cleanup_fail(au, 0, -4);
  }

  UInt32 max_slice = (UInt32)h_max;
  st = AudioUnitSetProperty(au, kAudioUnitProperty_MaximumFramesPerSlice,
                            kAudioUnitScope_Global, 0, &max_slice, (UInt32)sizeof(max_slice));
  if (st != noErr) return adsp_apple_cleanup_fail(au, 0, -5);

  AURenderCallbackStruct cb;
  cb.inputProc = adsp_apple_render_cb;
  cb.inputProcRefCon = ctx;
  st = AudioUnitSetProperty(au, kAudioUnitProperty_SetRenderCallback,
                            kAudioUnitScope_Input, 0, &cb, (UInt32)sizeof(cb));
  if (st != noErr) return adsp_apple_cleanup_fail(au, 0, -6);

  st = AudioUnitInitialize(au);
  if (st != noErr) return adsp_apple_cleanup_fail(au, 0, -7);

  /* Read back effective client format, output-scope device rate (when live), and max slice (section 8.1). */
  AudioStreamBasicDescription eff_asbd;
  UInt32 sz = (UInt32)sizeof(eff_asbd);
  memset(&eff_asbd, 0, sizeof(eff_asbd));
  if (AudioUnitGetProperty(au, kAudioUnitProperty_StreamFormat, kAudioUnitScope_Input, 0, &eff_asbd, &sz) != noErr) {
    return adsp_apple_cleanup_fail(au, 1, -8);
  }
  UInt32 eff_slice = 0u;
  sz = (UInt32)sizeof(eff_slice);
  if (AudioUnitGetProperty(au, kAudioUnitProperty_MaximumFramesPerSlice, kAudioUnitScope_Global, 0, &eff_slice, &sz) != noErr) {
    return adsp_apple_cleanup_fail(au, 1, -9);
  }
  if (eff_asbd.mChannelsPerFrame != ctx->speaker_chans || eff_asbd.mBitsPerChannel != 32u ||
      (eff_asbd.mFormatFlags & kAudioFormatFlagIsFloat) == 0u ||
      (eff_asbd.mFormatFlags & kAudioFormatFlagIsNonInterleaved) == 0u) {
    return adsp_apple_cleanup_fail(au, 1, -10);
  }
  double eff_rate_d = (double)eff_asbd.mSampleRate;
  if (!host->use_manual_render) {
    AudioStreamBasicDescription hw_asbd;
    UInt32 hsz = (UInt32)sizeof(hw_asbd);
    memset(&hw_asbd, 0, sizeof(hw_asbd));
    if (AudioUnitGetProperty(au, kAudioUnitProperty_StreamFormat, kAudioUnitScope_Output, 0, &hw_asbd, &hsz) == noErr &&
        hw_asbd.mSampleRate > 0.0) {
      eff_rate_d = (double)hw_asbd.mSampleRate;
    }
  }
  if (!isfinite(eff_rate_d) || eff_rate_d <= 0.0 || eff_rate_d > 4294967295.0) {
    return adsp_apple_cleanup_fail(au, 1, -10);
  }
  uint32_t eff_rate_u = (uint32_t)(eff_rate_d + 0.5);
  uint32_t eff_slice_u = (uint32_t)eff_slice;
  if (out_eff_rate) *out_eff_rate = eff_rate_u;
  if (out_eff_max_slice) *out_eff_max_slice = eff_slice_u;

  /* Validate effective sample rate and max slice BEFORE starting AudioOutputUnitStart (M5). */
  if (eff_rate_u != sample_rate || eff_slice_u > h_max) {
    return adsp_apple_cleanup_fail(au, 1, -12);
  }

  *out_au = au;
  return 0;
}

static int adsp_apple_start_unit(struct adsp_apple_host *host, AudioUnit au) {
  if (!host->use_manual_render) {
    OSStatus st = AudioOutputUnitStart(au);
    if (st != noErr) return adsp_apple_cleanup_fail(au, 1, -11);
  }
  return 0;
}

static int adsp_apple_create_and_start(void *user, struct adsp_ca_ctx *ctx, uint32_t sample_rate,
                                       uint32_t h_max, uint32_t *out_eff_rate,
                                       uint32_t *out_eff_max_slice, void **out_unit_handle) {
  struct adsp_apple_host *host = (struct adsp_apple_host *)user;
  if (!host || !ctx || !out_unit_handle) return -1;
  *out_unit_handle = NULL;

  AudioUnit au = NULL;
  int crc = adsp_apple_configure_unit(host, ctx, sample_rate, h_max, out_eff_rate, out_eff_max_slice, &au);
  if (crc != 0) return crc;

  int src = adsp_apple_start_unit(host, au);
  if (src != 0) return src;

  *out_unit_handle = (void *)au;
  return 0;
}

static int adsp_apple_stop_unit(void *user, void *unit_handle) {
  struct adsp_apple_host *host = (struct adsp_apple_host *)user;
  AudioUnit au = (AudioUnit)unit_handle;
  if (!au) return 0;
  if (!host || !host->use_manual_render) {
    if (AudioOutputUnitStop(au) != noErr) return -1;
  }
  if (AudioUnitUninitialize(au) != noErr) return -2;
  return 0;
}

static int adsp_apple_dispose_unit(void *user, void *unit_handle) {
  (void)user;
  AudioUnit au = (AudioUnit)unit_handle;
  if (!au) return 0;
  return (AudioComponentInstanceDispose(au) == noErr) ? 0 : -1;
}

int adsp_ca_apple_ops_init(struct adsp_ca_platform_ops *out_ops, void **out_host_state, int use_manual_render) {
  if (!out_ops || !out_host_state) return -1;
  struct adsp_apple_host *h = (struct adsp_apple_host *)calloc(1u, sizeof(*h));
  if (!h) return -2;
  h->use_manual_render = use_manual_render ? 1 : 0;
  out_ops->user = h;
  out_ops->create_and_start = adsp_apple_create_and_start;
  out_ops->stop_unit = adsp_apple_stop_unit;
  out_ops->dispose_unit = adsp_apple_dispose_unit;
  *out_host_state = h;
  return 0;
}

void adsp_ca_apple_ops_destroy(void *host_state) {
  free(host_state);
}

#endif /* __APPLE__ */
