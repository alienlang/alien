/* AUAudioUnit SDK bindings. The render block captures one raw adapter pointer. */
#ifdef __APPLE__

#import <AudioToolbox/AudioToolbox.h>
#import <AVFoundation/AVFoundation.h>
#import <Foundation/Foundation.h>

#include <stdlib.h>
#include "adsp_auv3.h"
#include <adsp_auv3_objc_leaf_s.h>

_Static_assert(sizeof(float) == 4 && sizeof(float *) == adspauscratch_SIZEOF &&
               adspauscratch_OFF_data == 0, "scratch pointer layout");
_Static_assert(ADSP_AU_MAX_CHANS == 32u && ADSP_AU_OK == noErr && noErr == 0 && ADSP_AU_ERR_PARAM == -50 &&
               ADSP_AU_ERR_TOO_MANY_FRAMES == -10874 && ADSP_AU_MAX_SUFFIX_SCAN == 2048u &&
               AURenderEventParameter == ADSP_AU_EV_PARAM && ADSP_AU_EV_PARAM == 1 &&
               AURenderEventParameterRamp == ADSP_AU_EV_PARAM_RAMP && ADSP_AU_EV_PARAM_RAMP == 2 &&
               AURenderEventMIDI == ADSP_AU_EV_MIDI && ADSP_AU_EV_MIDI == 8,
               "AUv3 leaf constants mismatch");
#define BUF_OFF(sdk, field) (offsetof(AudioBuffer, sdk) == adspaubuffer_OFF_##field && \
                             offsetof(struct adsp_au_buffer, field) == adspaubuffer_OFF_##field)
_Static_assert(sizeof(AudioBuffer) == adspaubuffer_SIZEOF && sizeof(struct adsp_au_buffer) == adspaubuffer_SIZEOF &&
               adspaubuffer_OFF_data_byte_size == adspaubuffer_OFF_num_channels + 4 &&
               BUF_OFF(mNumberChannels, num_channels) && BUF_OFF(mDataByteSize, data_byte_size) && BUF_OFF(mData, data),
               "AudioBuffer layout");
#undef BUF_OFF
#define EV_OFF(f) (offsetof(struct adsp_au_render_event, f) == adspauevent_OFF_##f)
_Static_assert(sizeof(struct adsp_au_render_event) == adspauevent_SIZEOF &&
               EV_OFF(next) && EV_OFF(event_sample_time) && EV_OFF(event_type) && EV_OFF(cable) && EV_OFF(length) &&
               EV_OFF(param_address) && EV_OFF(param_value) && EV_OFF(midi_data) && EV_OFF(reserved), "portable AUv3 event layout");
#undef EV_OFF

@interface AdspAUAudioUnit : AUAudioUnit {
@private
  struct adsp_auv3_adapter *_adapter;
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
  double rate = adsp_s_auv3o_bus_rate(channels);
  AUAudioUnitBus *bus = nil;
  if (rate) {
    AVAudioFormat *format = [[AVAudioFormat alloc] initStandardFormatWithSampleRate:rate channels:channels];
    bus = [[AUAudioUnitBus alloc] initWithFormat:format error:outError];
    if (!bus) return nil;
  }
  return [[AUAudioUnitBusArray alloc] initWithAudioUnit:unit busType:type busses:(bus ? @[bus] : @[])];
}

@implementation AdspAUAudioUnit

- (nullable instancetype)initWithComponentDescription:(AudioComponentDescription)componentDescription
                                              options:(AudioComponentInstantiationOptions)options
                                               vtable:(const struct adsp_kernel_vtable *)vt
                                           pluginDesc:(const struct adsp_plugin_desc *)desc
                                                error:(NSError **)outError {
  self = [super initWithComponentDescription:componentDescription options:options error:outError];
  if (!self) return nil;
  _adapter = calloc(1, sizeof(*_adapter));
  if (!adsp_auv3_adapter_init(_adapter, vt, desc, 500000000ull)) { /* Refuses NULL. */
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

  struct adsp_auv3_adapter *rawAdapter = _adapter;
  _paramTree.implementorValueObserver = ^(AUParameter *param, AUValue value) {
    int64_t id = adsp_s_auv3o_param_id((int64_t)param.address);
    if (id >= 0) (void)adsp_auv3_set_param_offthread(rawAdapter, (uint32_t)id, value);
  };
  _paramTree.implementorValueProvider = ^AUValue(AUParameter *param) {
    int64_t id = adsp_s_auv3o_param_id((int64_t)param.address);
    double v = 0.0;
    return (id >= 0 && adsp_auv3_get_param(rawAdapter, (uint32_t)id, &v)) ? (AUValue)v : 0.0f;
  };
  self.maximumFramesToRender = ADSP_DEFAULT_H_MAX;
  return self;
}

- (AUAudioUnitBusArray *)inputBusses { return _inputBusArray; }
- (AUAudioUnitBusArray *)outputBusses { return _outputBusArray; }
- (AUParameterTree *)parameterTree { return _paramTree; }

- (BOOL)allocateRenderResourcesAndReturnError:(NSError **)outError {
  if (![super allocateRenderResourcesAndReturnError:outError]) return NO;
  double sr = _outputBusArray.count ? _outputBusArray[0].format.sampleRate : adsp_s_auv3o_bus_rate(1);
  uint32_t hmax = 0u;
  int64_t rate = adsp_s_auv3o_alloc_plan(sr, (uint32_t)self.maximumFramesToRender, ADSP_DEFAULT_H_MAX, &hmax);
  if (!rate || !adsp_auv3_adapter_allocate(_adapter, (uint32_t)rate, hmax)) {
    [super deallocateRenderResources];
    if (outError) *outError = [NSError errorWithDomain:NSOSStatusErrorDomain code:kAudioUnitErr_CannotDoInCurrentContext userInfo:nil];
    return NO;
  }
  return YES;
}

- (void)deallocateRenderResources {
  adsp_auv3_adapter_deallocate(_adapter);
  [super deallocateRenderResources];
}

/* Release keeps the adapter for a callback inside the gate. One that has started but not yet loaded active_ctx and
 * entered the gate would read freed memory, so the host must finish tearing down its render block before dealloc. */
- (void)dealloc { (void)adsp_auv3_adapter_release(_adapter); _adapter = NULL; }

/* Called by AUInternalRenderBlock. No ObjC messages, no ARC. */
static AUAudioUnitStatus adsp_auv3_block_trampoline(
    struct adsp_auv3_adapter *ad, const AudioTimeStamp *timestamp, AUAudioFrameCount frameCount,
    AudioBufferList *outputData, const AURenderEvent *events, __unsafe_unretained AURenderPullInputBlock pullInputBlock) {
  ADSP_RT_SCOPE_ENTER();
  /* One gate span covers pull and render, so deallocation can't free scratch between them. */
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
      (const uint8_t *)outputData->mBuffers, (int64_t)outputData->mNumberBuffers * adspaubuffer_SIZEOF, outputData->mNumberBuffers,
      (uint8_t *)pull_abl->mBuffers, sizeof(in_bufs), (const uint8_t *)ctx->in_ptrs, sizeof(ctx->in_ptrs),
      ctx->channels_in, frameCount, ctx->h_max, &n_out, &n_in);
  if (status != 1) goto done;
  struct adsp_au_buffer_list out_list = {n_out, out_bufs}, in_list = {0u, in_bufs};
  pull_abl->mNumberBuffers = n_in;
  if (n_in > 0u && pullInputBlock != NULL) {
    AudioUnitRenderActionFlags pullFlags = 0;
    AUAudioUnitStatus prc = pullInputBlock(&pullFlags, timestamp, frameCount, 0, pull_abl);
    if (prc != noErr) { status = prc; goto done; }
    int64_t pulled = adsp_s_auv3o_accept_pull((uint8_t *)in_bufs, sizeof(in_bufs), (const uint8_t *)pull_abl->mBuffers,
        (int64_t)pull_abl->mNumberBuffers * adspaubuffer_SIZEOF, pullFlags, kAudioUnitRenderAction_OutputIsSilence,
        pull_abl->mNumberBuffers, n_in, frameCount);
    if (pulled < 0) { status = (AUAudioUnitStatus)pulled; goto done; }
    in_list.num_buffers = (uint32_t)pulled;
  }

  struct adsp_au_render_event *ev_nodes = ctx->ev_nodes;
  uint32_t ev_cnt = 0u;
  const AURenderEvent *re = events;
  for (; re != NULL && ev_cnt <= ADSP_AU_MAX_SUFFIX_SCAN; re = re->head.next, ++ev_cnt) {
    uint8_t *dst = (uint8_t *)&ev_nodes[ev_cnt];
    int64_t payload = adsp_s_auv3o_event_head((uint8_t *)ev_nodes, sizeof(ctx->ev_nodes), ev_cnt, dst,
                                              re->head.eventSampleTime, re->head.eventType);
    if (payload == 1)
      (void)adsp_s_auv3o_event_param(dst, sizeof(*ev_nodes), (int64_t)re->parameter.parameterAddress, re->parameter.value);
    else if (payload == 2)
      (void)adsp_s_auv3o_event_midi(dst, sizeof(*ev_nodes), re->MIDI.data, re->MIDI.length, re->MIDI.cable);
  }

  int64_t base_t = adsp_s_auv3o_base_time(timestamp ? timestamp->mFlags : 0u,
                                          kAudioTimeStampSampleTimeValid, timestamp ? timestamp->mSampleTime : 0.0);
  int32_t rc = adsp_auv3_render_ctx_c(ad, ctx, base_t, (uint32_t)frameCount,
                                      ev_cnt ? ev_nodes : NULL, re != NULL, in_list.num_buffers ? &in_list : NULL, &out_list);
  status = (AUAudioUnitStatus)adsp_s_auv3o_commit_output((uint8_t *)outputData->mBuffers,
      (int64_t)n_out * adspaubuffer_SIZEOF, (const uint8_t *)out_bufs, sizeof(out_bufs), n_out, rc);
done:
  adsp_gate_exit(&ctx->gate);
  ADSP_RT_SCOPE_LEAVE();
  return status;
}

- (AUInternalRenderBlock)internalRenderBlock {
  struct adsp_auv3_adapter *rawAdapter = _adapter;
  return ^AUAudioUnitStatus(AudioUnitRenderActionFlags *actionFlags, const AudioTimeStamp *timestamp,
                            AUAudioFrameCount frameCount, NSInteger outputBusNumber, AudioBufferList *outputData,
                            const AURenderEvent *realtimeEventListHead,
                            __unsafe_unretained AURenderPullInputBlock pullInputBlock) {
    (void)outputBusNumber;
    (void)actionFlags;
    return adsp_auv3_block_trampoline(rawAdapter, timestamp, frameCount, outputData, realtimeEventListHead, pullInputBlock);
  };
}

@end

#endif /* __APPLE__ */
