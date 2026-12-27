/* ext/audio_rt/apple/adsp_auv3.m -- Apple AUv3 (AUAudioUnit) Objective-C wrapper
 * (docs/ALIEN-AUDIO-DSP-PHASE3-DESIGN.md section 4.3, macOS 14+ / iOS 17+).
 * `internalRenderBlock` captures strictly ONE raw C pointer (`struct adsp_auv3_adapter *`)
 * and delegates to `adsp_auv3_render_ctx_c()` and the verified leaf in
 * `adsp_auv3_objc_leaf_s.aln`, whose object callers link. */
#ifdef __APPLE__

#import <AudioToolbox/AudioToolbox.h>
#import <AVFoundation/AVFoundation.h>
#import <Foundation/Foundation.h>

#include "adsp_auv3.h"
#include <adsp_auv3_objc_leaf_s.h>

/* Pin the leaf constants and offsets to the SDK and portable headers. */
_Static_assert(sizeof(float) == 4 && sizeof(float *) == 8, "f32 ABI");
_Static_assert(noErr == 0, "noErr");
_Static_assert(ADSP_AU_MAX_CHANS == 32u && ADSP_AU_OK == 0 && ADSP_AU_ERR_PARAM == -50 &&
               ADSP_AU_ERR_TOO_MANY_FRAMES == -10874 && ADSP_AU_MAX_SUFFIX_SCAN == 2048u &&
               AURenderEventParameter == 1 && AURenderEventParameterRamp == 2 && AURenderEventMIDI == 8,
               "AUv3 leaf constants mismatch");
#define ADSP_AU_FIELD(a, b, o) (offsetof(AudioBuffer, a) == o && offsetof(struct adsp_au_buffer, b) == o)
_Static_assert(sizeof(AudioBuffer) == 16 && sizeof(struct adsp_au_buffer) == 16 &&
               ADSP_AU_FIELD(mNumberChannels, num_channels, 0) && ADSP_AU_FIELD(mDataByteSize, data_byte_size, 4) &&
               ADSP_AU_FIELD(mData, data, 8) && sizeof(struct adsp_au_render_event) == 40 &&
               offsetof(struct adsp_au_render_event, next) == 0 &&
               offsetof(struct adsp_au_render_event, event_sample_time) == 8 &&
               offsetof(struct adsp_au_render_event, event_type) == 16, "AUv3 leaf layout mismatch");
#undef ADSP_AU_FIELD

@interface AdspAUAudioUnit : AUAudioUnit {
@private
  struct adsp_auv3_adapter _adapter;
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

static AUAudioUnitBusArray *adsp_auv3_bus_array(AUAudioUnit *unit, AUAudioUnitBusType type,
                                                uint32_t channels, NSError **outError) {
  NSMutableArray<AUAudioUnitBus *> *buses = [NSMutableArray array];
  if (channels > 0u) {
    AVAudioFormat *format = [[AVAudioFormat alloc] initStandardFormatWithSampleRate:48000.0 channels:channels];
    AUAudioUnitBus *bus = [[AUAudioUnitBus alloc] initWithFormat:format error:outError];
    if (!bus) return nil;
    [buses addObject:bus];
  }
  return [[AUAudioUnitBusArray alloc] initWithAudioUnit:unit busType:type busses:buses];
}

@implementation AdspAUAudioUnit

- (nullable instancetype)initWithComponentDescription:(AudioComponentDescription)componentDescription
                                              options:(AudioComponentInstantiationOptions)options
                                               vtable:(const struct adsp_kernel_vtable *)vt
                                           pluginDesc:(const struct adsp_plugin_desc *)desc
                                                error:(NSError **)outError {
  self = [super initWithComponentDescription:componentDescription options:options error:outError];
  if (!self) return nil;
  if (!adsp_auv3_adapter_init(&_adapter, vt, desc, 500000000ull)) {
    if (outError) *outError = [NSError errorWithDomain:NSOSStatusErrorDomain code:kAudioUnitErr_InvalidPropertyValue userInfo:nil];
    return nil;
  }
  _inputBusArray = adsp_auv3_bus_array(self, AUAudioUnitBusTypeInput, vt->channels_in(), outError);
  if (!_inputBusArray) return nil;
  _outputBusArray = adsp_auv3_bus_array(self, AUAudioUnitBusTypeOutput, vt->channels_out(), outError);
  if (!_outputBusArray) return nil;

  NSMutableArray<AUParameter *> *params = [NSMutableArray arrayWithCapacity:desc->param_count];
  for (uint32_t i = 0u; i < desc->param_count; ++i) {
    const struct adsp_param_desc *pd = &desc->params[i];
    NSString *ident = [NSString stringWithUTF8String:(pd->name ? pd->name : "param")];
    AUParameter *p = [AUParameterTree createParameterWithIdentifier:ident name:ident address:(AUParameterAddress)pd->id
                                                                min:(AUValue)pd->min_val max:(AUValue)pd->max_val
                                                               unit:kAudioUnitParameterUnit_Generic unitName:nil
                                                              flags:kAudioUnitParameterFlag_IsReadable | kAudioUnitParameterFlag_IsWritable valueStrings:nil dependentParameters:nil];
    p.value = (AUValue)pd->default_val;
    [params addObject:p];
  }
  _paramTree = [AUParameterTree createTreeWithChildren:params];

  struct adsp_auv3_adapter *rawAdapter = &_adapter;
  _paramTree.implementorValueObserver = ^(AUParameter *param, AUValue value) {
    if (param.address <= UINT32_MAX) (void)adsp_auv3_set_param_offthread(rawAdapter, (uint32_t)param.address, (double)value);
  };
  _paramTree.implementorValueProvider = ^AUValue(AUParameter *param) {
    double v = 0.0;
    return (param.address <= UINT32_MAX && adsp_auv3_get_param(rawAdapter, (uint32_t)param.address, &v)) ? (AUValue)v : 0.0f;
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
  uint32_t hmax = 0u;
  int64_t rate = adsp_s_auv3o_alloc_plan(sr, (uint32_t)self.maximumFramesToRender, ADSP_DEFAULT_H_MAX, &hmax);
  if (!rate || !adsp_auv3_adapter_allocate(&_adapter, (uint32_t)rate, hmax)) {
    [super deallocateRenderResources];
    if (outError) *outError = [NSError errorWithDomain:NSOSStatusErrorDomain code:kAudioUnitErr_CannotDoInCurrentContext userInfo:nil];
    return NO;
  }
  return YES;
}

- (void)deallocateRenderResources {
  adsp_auv3_adapter_deallocate(&_adapter);
  [super deallocateRenderResources];
}

- (void)dealloc {
  adsp_auv3_adapter_destroy(&_adapter); /* A zeroed adapter destroys as a no-op. */
}

/* C bridge invoked directly by AUInternalRenderBlock (zero ObjC messages, zero ARC). */
static AUAudioUnitStatus adsp_auv3_block_trampoline(struct adsp_auv3_adapter *ad, const AudioTimeStamp *timestamp,
                                                    AUAudioFrameCount frameCount, AudioBufferList *outputData,
                                                    const AURenderEvent *realtimeEventListHead,
                                                    __unsafe_unretained AURenderPullInputBlock pullInputBlock,
                                                    AudioUnitRenderActionFlags *actionFlags) {
  ADSP_RT_SCOPE_ENTER();
  /* One gate span covers pull and render, so deallocation can't free scratch between them. */
  (void)actionFlags;
  if (!ad || !outputData) { ADSP_RT_SCOPE_LEAVE(); return (AUAudioUnitStatus)ADSP_AU_ERR_PARAM; }
  struct adsp_auv3_active_ctx *ctx = __atomic_load_n(&ad->active_ctx, __ATOMIC_ACQUIRE);
  int gap = 0;
  if (!ctx || !adsp_gate_is_ready(&ctx->gate) || adsp_gate_try_enter(&ctx->gate, &gap) != ADSP_GATE_ADMITTED) {
    ADSP_RT_SCOPE_LEAVE(); return (AUAudioUnitStatus)ADSP_AU_ERR_CANNOT_DO;
  }
  struct adsp_au_buffer out_bufs[ADSP_AU_MAX_CHANS], in_bufs[ADSP_AU_MAX_CHANS];
  _Alignas(AudioBufferList) uint8_t pull_mem[sizeof(AudioBufferList) + sizeof(in_bufs)];
  AudioBufferList *pull_abl = (AudioBufferList *)pull_mem;
  uint32_t n_out = 0u, n_in = 0u;
  AUAudioUnitStatus status = (AUAudioUnitStatus)adsp_s_auv3o_render_plan((uint8_t *)out_bufs, sizeof(out_bufs),
      (const uint8_t *)outputData->mBuffers, (int64_t)outputData->mNumberBuffers * 16, outputData->mNumberBuffers,
      (uint8_t *)pull_abl->mBuffers, sizeof(in_bufs), (const uint8_t *)ctx->in_ptrs, sizeof(ctx->in_ptrs),
      ctx->channels_in, frameCount, ctx->h_max, &n_out, &n_in);
  if (status != 1) goto done;
  struct adsp_au_buffer_list out_list = {n_out, out_bufs}, in_list = {0u, in_bufs};
  const struct adsp_au_buffer_list *in_ptr = NULL;
  pull_abl->mNumberBuffers = n_in;
  if (n_in > 0u && pullInputBlock != NULL) {
    AudioUnitRenderActionFlags pullFlags = 0;
    AUAudioUnitStatus prc = pullInputBlock(&pullFlags, timestamp, frameCount, 0, pull_abl);
    if (prc != noErr) { status = prc; goto done; }
    int64_t pulled = adsp_s_auv3o_accept_pull((uint8_t *)in_bufs, sizeof(in_bufs), (const uint8_t *)pull_abl->mBuffers,
        (int64_t)pull_abl->mNumberBuffers * 16, pullFlags,
        kAudioUnitRenderAction_OutputIsSilence, pull_abl->mNumberBuffers, n_in, frameCount);
    if (pulled < 0) { status = (AUAudioUnitStatus)pulled; goto done; }
    if (pulled > 0) { in_list.num_buffers = (uint32_t)pulled; in_ptr = &in_list; }
  }

  struct adsp_au_render_event *ev_nodes = ctx->ev_nodes;
  uint32_t ev_cnt = 0u;
  const AURenderEvent *re = realtimeEventListHead;
  for (; re != NULL && ev_cnt <= ADSP_AU_MAX_SUFFIX_SCAN; re = re->head.next, ++ev_cnt) {
    struct adsp_au_render_event *dst = &ev_nodes[ev_cnt];
    int64_t payload = adsp_s_auv3o_event_head((uint8_t *)ev_nodes, sizeof(ctx->ev_nodes), ev_cnt, dst,
                                              re->head.eventSampleTime, re->head.eventType);
    if (payload == 1) {
      dst->param_address = (uint64_t)re->parameter.parameterAddress;
      dst->param_value = re->parameter.value;
    } else if (payload == 2) {
      dst->cable = re->MIDI.cable; dst->length = re->MIDI.length;
      for (uint32_t b = 0u; b < 3u && b < re->MIDI.length; ++b) dst->midi_data[b] = re->MIDI.data[b];
    }
  }

  int64_t base_t = adsp_s_auv3o_base_time(timestamp ? timestamp->mFlags : 0u,
                                          kAudioTimeStampSampleTimeValid, timestamp ? timestamp->mSampleTime : 0.0);
  int32_t rc = adsp_auv3_render_ctx_c(ad, ctx, base_t, (uint32_t)frameCount,
                                      ev_cnt > 0u ? &ev_nodes[0] : NULL, re != NULL ? 1 : 0, in_ptr, &out_list);
  status = (AUAudioUnitStatus)adsp_s_auv3o_commit_output((uint8_t *)outputData->mBuffers,
      (int64_t)n_out * 16, (const uint8_t *)out_bufs, sizeof(out_bufs), n_out, rc);
done:
  adsp_gate_exit(&ctx->gate);
  ADSP_RT_SCOPE_LEAVE();
  return status;
}

- (AUInternalRenderBlock)internalRenderBlock {
  struct adsp_auv3_adapter *rawAdapter = &_adapter;
  return ^AUAudioUnitStatus(AudioUnitRenderActionFlags *actionFlags, const AudioTimeStamp *timestamp,
                            AUAudioFrameCount frameCount, NSInteger outputBusNumber, AudioBufferList *outputData,
                            const AURenderEvent *realtimeEventListHead,
                            __unsafe_unretained AURenderPullInputBlock pullInputBlock) {
    (void)outputBusNumber;
    return adsp_auv3_block_trampoline(rawAdapter, timestamp, frameCount, outputData, realtimeEventListHead, pullInputBlock, actionFlags);
  };
}

@end

#endif /* __APPLE__ */
