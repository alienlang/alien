/* AUAudioUnit SDK bindings. The render block captures one raw adapter pointer. */
#ifdef __APPLE__

#import <AudioToolbox/AudioToolbox.h>
#import <AVFoundation/AVFoundation.h>
#import <Foundation/Foundation.h>

#include "adsp_auv3.h"
#include <adsp_auv3_objc_leaf_s.h>

_Static_assert(sizeof(float) == 4 && sizeof(float *) == adspauscratch_SIZEOF &&
               adspauscratch_OFF_data == 0, "scratch pointer layout");
_Static_assert(ADSP_AU_MAX_CHANS == 32u && ADSP_AU_OK == noErr && noErr == 0 && ADSP_AU_ERR_PARAM == -50 &&
               ADSP_AU_ERR_TOO_MANY_FRAMES == -10874 && ADSP_AU_MAX_SUFFIX_SCAN == 2048u && ADSP_DEFAULT_H_MAX == 4096u &&
               AURenderEventParameter == ADSP_AU_EV_PARAM && ADSP_AU_EV_PARAM == 1 &&
               AURenderEventParameterRamp == ADSP_AU_EV_PARAM_RAMP && ADSP_AU_EV_PARAM_RAMP == 2 &&
               AURenderEventMIDI == ADSP_AU_EV_MIDI && ADSP_AU_EV_MIDI == 8 &&
               kAudioTimeStampSampleTimeValid == 1 && kAudioUnitRenderAction_OutputIsSilence == 16,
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

_Static_assert(offsetof(AudioBufferList, mNumberBuffers) == adspausdklist_OFF_count &&
               offsetof(AudioBufferList, mBuffers) == adspausdklist_OFF_buffers, "AudioBufferList layout");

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
  _adapter = adsp_s_auv3o_new_adapter(vt, desc); /* Refuses NULL. */
  if (!_adapter) {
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
    (void)adsp_s_auv3o_param_set(rawAdapter, (int64_t)param.address, value);
  };
  _paramTree.implementorValueProvider = ^AUValue(AUParameter *param) {
    return adsp_s_auv3o_param_get(rawAdapter, (int64_t)param.address);
  };
  self.maximumFramesToRender = ADSP_DEFAULT_H_MAX;
  return self;
}

- (AUAudioUnitBusArray *)inputBusses { return _inputBusArray; }
- (AUAudioUnitBusArray *)outputBusses { return _outputBusArray; }
- (AUParameterTree *)parameterTree { return _paramTree; }

- (BOOL)allocateRenderResourcesAndReturnError:(NSError **)outError {
  if (![super allocateRenderResourcesAndReturnError:outError]) return NO;
  if (!adsp_s_auv3o_allocate(_adapter, _outputBusArray.count ? _outputBusArray[0].format.sampleRate : 0.0,
                             _outputBusArray.count, (uint32_t)self.maximumFramesToRender)) {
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

/* The leaf owns callback dispatch. These thunks only read the SDK block and event union it can't name. */
__attribute__((visibility("hidden"))) int32_t adsp_auv3_pull_block(uint64_t block, uint32_t *flags, uint64_t timestamp, uint32_t frames, uint64_t abl) {
  return ((__bridge __unsafe_unretained AURenderPullInputBlock)(void *)(uintptr_t)block)((AudioUnitRenderActionFlags *)flags,
      (const AudioTimeStamp *)(uintptr_t)timestamp, frames, 0, (AudioBufferList *)(uintptr_t)abl);
}

__attribute__((visibility("hidden"))) uint64_t adsp_auv3_convert_event(uint64_t event, uint64_t nodes, int64_t nodes_n, int64_t index) {
  const AURenderEvent *re = (const AURenderEvent *)(uintptr_t)event;
  uint8_t *dst = (uint8_t *)(uintptr_t)nodes + index * adspauevent_SIZEOF;
  int64_t payload = adsp_s_auv3o_event_head((uint8_t *)(uintptr_t)nodes, nodes_n, index, dst,
                                            re->head.eventSampleTime, re->head.eventType);
  if (payload == 1)
    (void)adsp_s_auv3o_event_param(dst, adspauevent_SIZEOF, (int64_t)re->parameter.parameterAddress, re->parameter.value);
  else if (payload == 2)
    (void)adsp_s_auv3o_event_midi(dst, adspauevent_SIZEOF, re->MIDI.data, re->MIDI.length, re->MIDI.cable);
  return (uint64_t)(uintptr_t)re->head.next;
}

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
  _Alignas(AudioBufferList) uint8_t out_s[adspauoutstate_SIZEOF], pull_s[adspausdklist_SIZEOF], in_s[adspauinstate_SIZEOF];
  AUAudioUnitStatus status = (AUAudioUnitStatus)adsp_s_auv3o_dispatch(
      (struct adspauoutstate *)out_s, (struct adspausdklist *)pull_s, (struct adspauinstate *)in_s, ad, ctx,
      (uint8_t *)outputData->mBuffers, (int64_t)outputData->mNumberBuffers * adspaubuffer_SIZEOF, frameCount,
      timestamp ? timestamp->mFlags : 0u, timestamp ? timestamp->mSampleTime : 0.0, (uint64_t)(uintptr_t)events,
      (uint64_t)(uintptr_t)(__bridge void *)pullInputBlock, (uint64_t)(uintptr_t)timestamp);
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
