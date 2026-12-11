/* ext/audio_rt/apple/adsp_auv3.m -- Apple AUv3 (AUAudioUnit) Objective-C wrapper
 * (docs/ALIEN-AUDIO-DSP-PHASE3-DESIGN.md section 4.3, macOS 14+ / iOS 17+).
 *
 * `internalRenderBlock` captures strictly ONE raw C pointer (`struct adsp_auv3_adapter *`) and delegates
 * directly to the pure C symbol-audited helper `adsp_auv3_render_c()` (zero ObjC/ARC/Swift on audio thread).
 */
#ifdef __APPLE__

#import <AudioToolbox/AudioToolbox.h>
#import <AVFoundation/AVFoundation.h>
#import <Foundation/Foundation.h>

#include <math.h>
#include <string.h>

#include "adsp_auv3.h"

@interface AdspAUAudioUnit : AUAudioUnit {
@private
  struct adsp_auv3_adapter _adapter;
  int _adapterValid;
  AUAudioUnitBusArray *_inputBusArray;
  AUAudioUnitBusArray *_outputBusArray;
  AUParameterTree *_paramTree;
}

- (nullable instancetype)initWithComponentDescription:(AudioComponentDescription)componentDescription
                                              options:(AudioComponentInstantiationOptions)options
                                               vtable:(const struct adsp_kernel_vtable *)vt
                                           pluginDesc:(const struct adsp_plugin_desc *)desc
                                                error:(NSError **)outError;

@end

@implementation AdspAUAudioUnit

- (nullable instancetype)initWithComponentDescription:(AudioComponentDescription)componentDescription
                                              options:(AudioComponentInstantiationOptions)options
                                               vtable:(const struct adsp_kernel_vtable *)vt
                                           pluginDesc:(const struct adsp_plugin_desc *)desc
                                                error:(NSError **)outError {
  self = [super initWithComponentDescription:componentDescription options:options error:outError];
  if (!self) return nil;

  if (!adsp_auv3_adapter_init(&_adapter, vt, desc, 500000000ull)) {
    if (outError) {
      *outError = [NSError errorWithDomain:NSOSStatusErrorDomain code:kAudioUnitErr_InvalidPropertyValue userInfo:nil];
    }
    return nil;
  }
  _adapterValid = 1;

  AVAudioFormat *defaultFmt = [[AVAudioFormat alloc] initStandardFormatWithSampleRate:48000.0
                                                                             channels:vt->channels_out() > 0u ? vt->channels_out() : 2u];
  NSMutableArray<AUAudioUnitBus *> *inBuses = [NSMutableArray array];
  if (vt->channels_in() > 0u) {
    AVAudioFormat *inFmt = [[AVAudioFormat alloc] initStandardFormatWithSampleRate:48000.0 channels:vt->channels_in()];
    AUAudioUnitBus *inBus = [[AUAudioUnitBus alloc] initWithFormat:inFmt error:outError];
    if (!inBus) return nil;
    [inBuses addObject:inBus];
  }
  _inputBusArray = [[AUAudioUnitBusArray alloc] initWithAudioUnit:self busType:AUAudioUnitBusTypeInput busses:inBuses];

  NSMutableArray<AUAudioUnitBus *> *outBuses = [NSMutableArray array];
  if (vt->channels_out() > 0u) {
    AUAudioUnitBus *outBus = [[AUAudioUnitBus alloc] initWithFormat:defaultFmt error:outError];
    if (!outBus) return nil;
    [outBuses addObject:outBus];
  }
  _outputBusArray = [[AUAudioUnitBusArray alloc] initWithAudioUnit:self busType:AUAudioUnitBusTypeOutput busses:outBuses];

  /* Build immutable AUParameterTree from struct adsp_plugin_desc. */
  NSMutableArray<AUParameter *> *params = [NSMutableArray arrayWithCapacity:desc->param_count];
  for (uint32_t i = 0u; i < desc->param_count; ++i) {
    const struct adsp_param_desc *pd = &desc->params[i];
    NSString *ident = [NSString stringWithUTF8String:(pd->name ? pd->name : "param")];
    AUParameter *p = [AUParameterTree createParameterWithIdentifier:ident
                                                               name:ident
                                                            address:(AUParameterAddress)pd->id
                                                                min:(AUValue)pd->min_val
                                                                max:(AUValue)pd->max_val
                                                               unit:kAudioUnitParameterUnit_Generic
                                                           unitName:nil
                                                              flags:kAudioUnitParameterFlag_IsReadable |
                                                                    kAudioUnitParameterFlag_IsWritable
                                                       valueStrings:nil
                                                dependentParameters:nil];
    p.value = (AUValue)pd->default_val;
    [params addObject:p];
  }
  _paramTree = [AUParameterTree createTreeWithChildren:params];

  struct adsp_auv3_adapter *rawAdapter = &_adapter;
  _paramTree.implementorValueObserver = ^(AUParameter *param, AUValue value) {
    if (param.address <= UINT32_MAX) {
      (void)adsp_auv3_set_param_offthread(rawAdapter, (uint32_t)param.address, (double)value);
    }
  };
  _paramTree.implementorValueProvider = ^AUValue(AUParameter *param) {
    double v = 0.0;
    if (param.address <= UINT32_MAX && adsp_auv3_get_param(rawAdapter, (uint32_t)param.address, &v)) {
      return (AUValue)v;
    }
    return 0.0f;
  };
  self.maximumFramesToRender = ADSP_DEFAULT_H_MAX;
  return self;
}

- (AUAudioUnitBusArray *)inputBusses { return _inputBusArray; }
- (AUAudioUnitBusArray *)outputBusses { return _outputBusArray; }
- (AUParameterTree *)parameterTree { return _paramTree; }

- (BOOL)allocateRenderResourcesAndReturnError:(NSError **)outError {
  if (![super allocateRenderResourcesAndReturnError:outError]) return NO;
  double sr = (_outputBusArray.count > 0) ? _outputBusArray[0].format.sampleRate : 48000.0;
  uint32_t hmax = (uint32_t)self.maximumFramesToRender;
  if (hmax == 0u) hmax = ADSP_DEFAULT_H_MAX;
  if (!isfinite(sr) || sr <= 0.0 || sr > 1000000000.0 ||
      !adsp_auv3_adapter_allocate(&_adapter, (uint32_t)(sr + 0.5), hmax)) {
    [super deallocateRenderResources];
    if (outError) {
      *outError = [NSError errorWithDomain:NSOSStatusErrorDomain code:kAudioUnitErr_CannotDoInCurrentContext userInfo:nil];
    }
    return NO;
  }
  return YES;
}

- (void)deallocateRenderResources {
  adsp_auv3_adapter_deallocate(&_adapter);
  [super deallocateRenderResources];
}

- (void)dealloc {
  if (_adapterValid) {
    adsp_auv3_adapter_destroy(&_adapter);
    _adapterValid = 0;
  }
}

/* Pure C bridge invoked directly by AUInternalRenderBlock (zero ObjC messages, zero ARC). */
static AUAudioUnitStatus adsp_auv3_block_trampoline(struct adsp_auv3_adapter *ad,
                                                    const AudioTimeStamp *timestamp,
                                                    AUAudioFrameCount frameCount,
                                                    AudioBufferList *outputData,
                                                    const AURenderEvent *realtimeEventListHead,
                                                    AURenderPullInputBlock pullInputBlock,
                                                    AudioUnitRenderActionFlags *actionFlags) {
  struct adsp_au_buffer out_bufs[ADSP_AU_MAX_CHANS];
  struct adsp_au_buffer_list out_list;
  uint32_t n_out = outputData ? outputData->mNumberBuffers : 0u;
  if (n_out > ADSP_AU_MAX_CHANS) n_out = ADSP_AU_MAX_CHANS;
  for (uint32_t i = 0u; i < n_out; ++i) {
    out_bufs[i].num_channels = outputData->mBuffers[i].mNumberChannels;
    out_bufs[i].data_byte_size = outputData->mBuffers[i].mDataByteSize;
    out_bufs[i].data = outputData->mBuffers[i].mData;
  }
  out_list.num_buffers = n_out;
  out_list.buffers = out_bufs;

<<<<<<< HEAD
  /* Acquire one continuous gate span covering BOTH pullInputBlock and adsp_auv3_render_c_locked
   * so deallocateRenderResources cannot free ctx->in_scratch_mem between pull and render (zero TOCTOU/UAF). */
  if (!ad || !outputData) return (AUAudioUnitStatus)ADSP_AU_ERR_PARAM;
=======
  /* Acquire `ctx->gate` ONCE across BOTH pullInputBlock and adsp_auv3_render_locked_c (zero pull-to-render UAF!). */
>>>>>>> ae4b115d8 (audio_rt: seal Phase 3 3-provider adversarial audit findings (x64 COFF, AUv3, Opus, CLAP, WASAPI, Worklet, WebAudio))
  struct adsp_auv3_active_ctx *ctx = __atomic_load_n(&ad->active_ctx, __ATOMIC_ACQUIRE);
  if (!ctx || !adsp_gate_is_ready(&ctx->gate)) return (AUAudioUnitStatus)ADSP_AU_ERR_CANNOT_DO;
  int gap = 0;
  if (adsp_gate_try_enter(&ctx->gate, &gap) != ADSP_GATE_ADMITTED) {
    return (AUAudioUnitStatus)ADSP_AU_ERR_CANNOT_DO;
  }
<<<<<<< HEAD
  if ((uint32_t)frameCount == 0u) {
    adsp_gate_exit(&ctx->gate);
    return noErr;
  }
=======
>>>>>>> ae4b115d8 (audio_rt: seal Phase 3 3-provider adversarial audit findings (x64 COFF, AUv3, Opus, CLAP, WASAPI, Worklet, WebAudio))
  if ((uint32_t)frameCount > ctx->h_max) {
    adsp_gate_exit(&ctx->gate);
    return (AUAudioUnitStatus)ADSP_AU_ERR_TOO_MANY_FRAMES;
  }

<<<<<<< HEAD
  /* Pull input into preallocated disjoint `ctx->in_ptrs` scratch AudioBufferList (safe even when outputData mData==NULL!). */
=======
  /* Pull input into preallocated disjoint `ctx->in_ptrs` scratch AudioBufferList (properly aligned, mData==NULL safe). */
>>>>>>> ae4b115d8 (audio_rt: seal Phase 3 3-provider adversarial audit findings (x64 COFF, AUv3, Opus, CLAP, WASAPI, Worklet, WebAudio))
  struct adsp_au_buffer in_bufs[ADSP_AU_MAX_CHANS];
  struct adsp_au_buffer_list in_list;
  const struct adsp_au_buffer_list *in_ptr = NULL;
  uint32_t n_in = ctx->channels_in;
  if (n_in > ADSP_AU_MAX_CHANS) n_in = ADSP_AU_MAX_CHANS;
  if (n_in > 0u && pullInputBlock != NULL) {
<<<<<<< HEAD
    const uint32_t req_bytes = (uint32_t)frameCount * (uint32_t)sizeof(float);
    _Alignas(AudioBufferList) uint8_t pull_abl_mem[sizeof(AudioBufferList) + ADSP_AU_MAX_CHANS * sizeof(AudioBuffer)];
    AudioBufferList *pull_abl = (AudioBufferList *)pull_abl_mem;
=======
    union {
      AudioBufferList abl;
      uint8_t raw[sizeof(AudioBufferList) + ADSP_AU_MAX_CHANS * sizeof(AudioBuffer)];
    } pull_mem;
    AudioBufferList *pull_abl = &pull_mem.abl;
>>>>>>> ae4b115d8 (audio_rt: seal Phase 3 3-provider adversarial audit findings (x64 COFF, AUv3, Opus, CLAP, WASAPI, Worklet, WebAudio))
    pull_abl->mNumberBuffers = n_in;
    for (uint32_t i = 0u; i < n_in; ++i) {
      pull_abl->mBuffers[i].mNumberChannels = 1u;
      pull_abl->mBuffers[i].mDataByteSize = (UInt32)req_bytes;
      pull_abl->mBuffers[i].mData = ctx->in_ptrs[i];
    }
    AudioUnitRenderActionFlags pullFlags = 0;
    AUAudioUnitStatus prc = pullInputBlock(&pullFlags, timestamp, frameCount, 0, pull_abl);
    if (prc != noErr) {
      adsp_gate_exit(&ctx->gate);
      return prc;
    }
<<<<<<< HEAD
    if ((pullFlags & kAudioUnitRenderAction_OutputIsSilence) != 0u) {
      /* Silence flag allows host to skip writing mData; keep in_ptr == NULL so render zeroes inputs cleanly. */
      in_ptr = NULL;
    } else {
      if (pull_abl->mNumberBuffers < n_in) {
        adsp_gate_exit(&ctx->gate);
        return (AUAudioUnitStatus)ADSP_AU_ERR_PARAM;
      }
      for (uint32_t i = 0u; i < n_in; ++i) {
        if (!pull_abl->mBuffers[i].mData || pull_abl->mBuffers[i].mDataByteSize < req_bytes) {
          adsp_gate_exit(&ctx->gate);
          return (AUAudioUnitStatus)ADSP_AU_ERR_PARAM;
        }
        in_bufs[i].num_channels = pull_abl->mBuffers[i].mNumberChannels;
        in_bufs[i].data_byte_size = pull_abl->mBuffers[i].mDataByteSize;
        in_bufs[i].data = pull_abl->mBuffers[i].mData;
      }
      in_list.num_buffers = n_in;
      in_list.buffers = in_bufs;
      in_ptr = &in_list;
    }
=======
    for (uint32_t i = 0u; i < n_in; ++i) {
      in_bufs[i].num_channels = pull_abl->mBuffers[i].mNumberChannels;
      in_bufs[i].data_byte_size = pull_abl->mBuffers[i].mDataByteSize;
      in_bufs[i].data = pull_abl->mBuffers[i].mData;
    }
    in_list.num_buffers = n_in;
    in_list.buffers = in_bufs;
    in_ptr = &in_list;
>>>>>>> ae4b115d8 (audio_rt: seal Phase 3 3-provider adversarial audit findings (x64 COFF, AUv3, Opus, CLAP, WASAPI, Worklet, WebAudio))
  }

  /* Translate up to ADSP_AU_MAX_SUFFIX_SCAN (2048) + 1 sentinel AURenderEvent nodes into preallocated `ctx->ev_nodes`
   * (zero 82 KiB RT stack allocation, zero heap allocation). */
  struct adsp_au_render_event *ev_nodes = ctx->ev_nodes;
  uint32_t ev_cnt = 0u;
  const AURenderEvent *re = realtimeEventListHead;
  while (re != NULL && ev_cnt <= ADSP_AU_MAX_SUFFIX_SCAN) {
    ev_nodes[ev_cnt].next = NULL;
    ev_nodes[ev_cnt].event_sample_time = re->head.eventSampleTime;
    ev_nodes[ev_cnt].event_type = (uint8_t)re->head.eventType;
    ev_nodes[ev_cnt].cable = 0u;
    ev_nodes[ev_cnt].length = 0u;
    ev_nodes[ev_cnt].param_address = 0u;
    ev_nodes[ev_cnt].param_value = 0.0f;
    ev_nodes[ev_cnt].midi_data[0] = 0u;
    ev_nodes[ev_cnt].midi_data[1] = 0u;
    ev_nodes[ev_cnt].midi_data[2] = 0u;
    if (re->head.eventType == AURenderEventParameter || re->head.eventType == AURenderEventParameterRamp) {
      ev_nodes[ev_cnt].param_address = (uint64_t)re->parameter.parameterAddress;
      ev_nodes[ev_cnt].param_value = re->parameter.value;
    } else if (re->head.eventType == AURenderEventMIDI) {
      ev_nodes[ev_cnt].cable = re->MIDI.cable;
      ev_nodes[ev_cnt].length = re->MIDI.length;
      if (re->MIDI.length >= 1u) ev_nodes[ev_cnt].midi_data[0] = re->MIDI.data[0];
      if (re->MIDI.length >= 2u) ev_nodes[ev_cnt].midi_data[1] = re->MIDI.data[1];
      if (re->MIDI.length >= 3u) ev_nodes[ev_cnt].midi_data[2] = re->MIDI.data[2];
    }
    if (ev_cnt > 0u) ev_nodes[ev_cnt - 1u].next = &ev_nodes[ev_cnt];
    ev_cnt++;
    re = re->head.next;
  }

  int64_t base_t = 0;
  if (timestamp && (timestamp->mFlags & kAudioTimeStampSampleTimeValid)) {
    double st = timestamp->mSampleTime;
<<<<<<< HEAD
    if (isfinite(st)) {
      if (st >= 9223372036854774784.0) base_t = INT64_MAX;
      else if (st <= -9223372036854775808.0) base_t = INT64_MIN;
      else base_t = (int64_t)st;
    }
  }
  (void)actionFlags;
  int32_t rc = adsp_auv3_render_c_locked(ad, ctx, base_t, (uint32_t)frameCount,
                                         ev_cnt > 0u ? &ev_nodes[0] : NULL, in_ptr, &out_list);
  adsp_gate_exit(&ctx->gate);
  if (rc == ADSP_AU_OK) {
    for (uint32_t i = 0u; i < n_out; ++i) {
      outputData->mBuffers[i].mData = out_bufs[i].data;
      outputData->mBuffers[i].mDataByteSize = out_bufs[i].data_byte_size;
    }
=======
    if (st >= -9223372036854775808.0 && st < 9223372036854775808.0) {
      base_t = (int64_t)st;
    } else if (st >= 9223372036854775808.0) {
      base_t = INT64_MAX;
    } else if (st < -9223372036854775808.0) {
      base_t = INT64_MIN;
    }
  }
  (void)actionFlags;
  int32_t rc = adsp_auv3_render_locked_c(ad, ctx, base_t, (uint32_t)frameCount,
                                         ev_cnt > 0u ? &ev_nodes[0] : NULL, in_ptr, &out_list);
  adsp_gate_exit(&ctx->gate);
  for (uint32_t i = 0u; i < n_out; ++i) {
    outputData->mBuffers[i].mData = out_bufs[i].data;
    outputData->mBuffers[i].mDataByteSize = out_bufs[i].data_byte_size;
>>>>>>> ae4b115d8 (audio_rt: seal Phase 3 3-provider adversarial audit findings (x64 COFF, AUv3, Opus, CLAP, WASAPI, Worklet, WebAudio))
  }
  return (AUAudioUnitStatus)rc;
}

- (AUInternalRenderBlock)internalRenderBlock {
  struct adsp_auv3_adapter *rawAdapter = &_adapter;
  return ^AUAudioUnitStatus(AudioUnitRenderActionFlags *actionFlags,
                            const AudioTimeStamp *timestamp,
                            AUAudioFrameCount frameCount,
                            NSInteger outputBusNumber,
                            AudioBufferList *outputData,
                            const AURenderEvent *realtimeEventListHead,
                            AURenderPullInputBlock pullInputBlock) {
    (void)outputBusNumber;
    return adsp_auv3_block_trampoline(rawAdapter, timestamp, frameCount, outputData,
                                      realtimeEventListHead, pullInputBlock, actionFlags);
  };
}

@end

#endif /* __APPLE__ */
