/* AUAudioUnit adapter ABI for audited audio_rt kernels. The SDK wrapper targets macOS 14 and iOS 17. */
#ifndef ALIEN_AUDIO_RT_ADSP_AUV3_H
#define ALIEN_AUDIO_RT_ADSP_AUV3_H
#include <stdint.h>
#include <stddef.h>
#include "../adsp_abi.h"
#include "../native/adsp_gate.h"

#ifdef __cplusplus
extern "C" {
#endif
/* AudioToolbox status and timestamp constants. */
#define ADSP_AU_OK                   0
#define ADSP_AU_ERR_PARAM            (-50)
#define ADSP_AU_ERR_CANNOT_DO        (-10863)
#define ADSP_AU_ERR_TOO_MANY_FRAMES  (-10874)
#define ADSP_AU_EVENT_IMMEDIATE      INT64_MIN
/* Traversal and channel limits. */
#define ADSP_AU_MAX_EVENTS_PER_CALL   256u
#define ADSP_AU_MAX_SUFFIX_SCAN       2048u
#define ADSP_AU_MAX_SUFFIX_NOTE_OFFS  64u
#define ADSP_AU_NOTE_OFF_DRAIN_CAP    16u
#define ADSP_AU_MAX_CHANS             32u

/* Same layout as Apple's AudioBuffer. */
struct adsp_au_buffer {
  uint32_t num_channels;
  uint32_t data_byte_size;
  void *data;
};
struct adsp_au_buffer_list {
  uint32_t num_buffers;
  struct adsp_au_buffer *buffers;
};

/* AURenderEventType values. */
#define ADSP_AU_EV_PARAM       1u
#define ADSP_AU_EV_PARAM_RAMP  2u
#define ADSP_AU_EV_MIDI        8u
#define ADSP_AU_EV_MIDI_SYSEX  9u

/* Portable event list passed to adsp_auv3_render_c. */
struct adsp_au_render_event {
  const struct adsp_au_render_event *next;
  int64_t event_sample_time;
  uint8_t event_type;
  uint8_t cable;
  uint16_t length;
  uint64_t param_address;
  float param_value;
  uint8_t midi_data[3];
  uint8_t reserved;
};

/* Audio-thread voice block shared with adsp_plugin_leaf_s.aln (792 B). */
struct adsp_au_voice_block {
  uint64_t active_voice_mask;
  uint64_t pending_note_off_mask;
  int16_t voice_key[ADSP_MAX_VOICES];
  int16_t voice_ch[ADSP_MAX_VOICES];
  uint64_t voice_age[ADSP_MAX_VOICES];
  uint64_t age_counter;
};

/* One allocation's context and gate. */
struct adsp_auv3_active_ctx {
  struct adsp_gate gate;
  void *slab;
  uint32_t slab_bytes;
  int slab_mlocked;
  uint32_t sample_rate;
  uint32_t max_frames;
  uint32_t h_max;
  uint32_t ring_cap;
  uint32_t channels_in;
  uint32_t channels_out;
  /* Disjoint planar scratch for input pull and null host output planes. */
  float *in_scratch_mem;
  float *out_scratch_mem;
  float *in_ptrs[ADSP_AU_MAX_CHANS];
  float *out_ptrs[ADSP_AU_MAX_CHANS];
  struct adsp_au_voice_block voices;
  /* Event scratch stays off the audio thread's stack. */
  struct adsp_au_render_event ev_nodes[ADSP_AU_MAX_SUFFIX_SCAN + 1u];
  struct adsp_auv3_active_ctx *retired_next;
};

/* Adapter state. AUInternalRenderBlock captures a raw pointer to it. */
struct adsp_auv3_adapter {
  struct adsp_kernel_vtable vt;
  const struct adsp_plugin_desc *desc;
  uint64_t quiesce_timeout_ns;
  struct adsp_auv3_active_ctx *active_ctx; /* Published atomically; NULL when deallocated. */
  struct adsp_auv3_active_ctx *retired_list;
  uint64_t param_bits[ADSP_MAX_PARAMS]; /* Lock-free shadow parameters, indexed by descriptor slot. */
  uint64_t param_dirty_mask;
};

/* Clamp an event into [0, chunk - 1] relative to base + off, without overflow. */
uint32_t adsp_auv3_clamp_event_time(int64_t base_sample_time, uint32_t off, uint32_t chunk, int64_t ev_t);
/* Caller holds ctx->gate. suffix_overflow records truncation for the bounded Note-Off scan. */
int32_t adsp_auv3_render_ctx_c(struct adsp_auv3_adapter *ad, struct adsp_auv3_active_ctx *ctx, int64_t base_sample_time,
                              uint32_t frame_count, const struct adsp_au_render_event *event_head, int suffix_overflow,
                              const struct adsp_au_buffer_list *in_opt, struct adsp_au_buffer_list *output_data);
/* Acquires the gate. in_opt may be NULL; a null output plane selects preallocated scratch. */
int32_t adsp_auv3_render_c(struct adsp_auv3_adapter *ad, int64_t base_sample_time, uint32_t frame_count,
                          const struct adsp_au_render_event *event_head, const struct adsp_au_buffer_list *in_opt,
                          struct adsp_au_buffer_list *output_data);
/* Caller holds ctx->gate. Equivalent to adsp_auv3_render_ctx_c with suffix_overflow = 0. */
int32_t adsp_auv3_render_c_locked(struct adsp_auv3_adapter *ad, struct adsp_auv3_active_ctx *ctx, int64_t base_sample_time,
                                 uint32_t frame_count, const struct adsp_au_render_event *event_head,
                                 const struct adsp_au_buffer_list *in_opt, struct adsp_au_buffer_list *output_data);
/* Lock-free off-thread parameter access by descriptor parameter id. */
int adsp_auv3_set_param_offthread(struct adsp_auv3_adapter *ad, uint32_t param_id, double value);
int adsp_auv3_get_param(const struct adsp_auv3_adapter *ad, uint32_t param_id, double *out_value);
/* Admit a callback through the active gate, or return NULL. The caller exits the gate. */
struct adsp_auv3_active_ctx *adsp_auv3_enter(struct adsp_auv3_adapter *ad) __attribute__((visibility("hidden")));

#ifndef ADSP_AUV3_RENDER_ONLY
int adsp_auv3_adapter_init(struct adsp_auv3_adapter *ad, const struct adsp_kernel_vtable *vt,
                           const struct adsp_plugin_desc *desc, uint64_t quiesce_timeout_ns);
int adsp_auv3_adapter_allocate(struct adsp_auv3_adapter *ad, uint32_t sample_rate, uint32_t h_max);
void adsp_auv3_adapter_deallocate(struct adsp_auv3_adapter *ad);
/* Before destroy or release, stop new callbacks. Every started callback must have returned or entered the gate.
 * Destroy retains busy contexts for a later retry; release returns 1 if it also had to retain the adapter. */
void adsp_auv3_adapter_destroy(struct adsp_auv3_adapter *ad);
int adsp_auv3_adapter_release(struct adsp_auv3_adapter *ad);
#endif /* ADSP_AUV3_RENDER_ONLY */
#ifdef __cplusplus
}
#endif
#endif /* ALIEN_AUDIO_RT_ADSP_AUV3_H */
