/* AUAudioUnit adapter for audited audio_rt kernels. The C render bridge is
 * heap-, lock- and Objective-C-free. The SDK wrapper targets macOS 14 and iOS 17. */
#ifndef ALIEN_AUDIO_RT_ADSP_AUV3_H
#define ALIEN_AUDIO_RT_ADSP_AUV3_H

#include <stdint.h>
#include <stddef.h>
#ifndef ADSP_AUV3_RENDER_ONLY
#include <stdlib.h>
#endif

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
  uint64_t active_voice_mask;      /* @0 */
  uint64_t pending_note_off_mask;  /* @8 */
  int16_t voice_key[ADSP_MAX_VOICES]; /* @16 */
  int16_t voice_ch[ADSP_MAX_VOICES];  /* @144 */
  uint64_t voice_age[ADSP_MAX_VOICES]; /* @272 */
  uint64_t age_counter;            /* @784 */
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

  /* Disjoint planar scratch for a full host render, including pullInputBlock
   * and host output descriptors with a null mData. */
  float *in_scratch_mem;
  float *out_scratch_mem;
  float *in_ptrs[ADSP_AU_MAX_CHANS];
  float *out_ptrs[ADSP_AU_MAX_CHANS];

  /* Audio-thread voice allocator and pending note-off mask. */
  struct adsp_au_voice_block voices;

  /* Event translation scratch, kept off the audio thread's stack (82 KiB). */
  struct adsp_au_render_event ev_nodes[ADSP_AU_MAX_SUFFIX_SCAN + 1u];

  struct adsp_auv3_active_ctx *retired_next;
};

/* Adapter state. AUInternalRenderBlock captures a raw pointer to it. */
struct adsp_auv3_adapter {
  struct adsp_kernel_vtable vt;
  const struct adsp_plugin_desc *desc;
  uint64_t quiesce_timeout_ns;

  /* Published atomically. NULL when deallocated. */
  struct adsp_auv3_active_ctx *active_ctx;
  struct adsp_auv3_active_ctx *retired_list;

  /* Lock-free shadow parameters, indexed by descriptor slot in [0, param_count). */
  uint64_t param_bits[ADSP_MAX_PARAMS];
  uint64_t param_dirty_mask;
};

/* Clamp an event into [0, chunk - 1] relative to base + off, without overflow. */
uint32_t adsp_auv3_clamp_event_time(int64_t base_sample_time, uint32_t off, uint32_t chunk, int64_t ev_t);

/* Caller holds ctx->gate across input pull and render. suffix_overflow records
 * a truncated event list for the bounded Note-Off scan. */
int32_t adsp_auv3_render_ctx_c(struct adsp_auv3_adapter *ad, struct adsp_auv3_active_ctx *ctx,
                              int64_t base_sample_time, uint32_t frame_count,
                              const struct adsp_au_render_event *event_head, int suffix_overflow,
                              const struct adsp_au_buffer_list *in_opt, struct adsp_au_buffer_list *output_data);

/* Acquires the gate. in_opt may be NULL for a zero-input instrument.
 * A null output data pointer selects the corresponding preallocated plane. */
int32_t adsp_auv3_render_c(struct adsp_auv3_adapter *ad, int64_t base_sample_time, uint32_t frame_count,
                          const struct adsp_au_render_event *event_head,
                          const struct adsp_au_buffer_list *in_opt, struct adsp_au_buffer_list *output_data);

/* Caller holds ctx->gate. Equivalent to adsp_auv3_render_ctx_c with suffix_overflow = 0. */
int32_t adsp_auv3_render_c_locked(struct adsp_auv3_adapter *ad, struct adsp_auv3_active_ctx *ctx,
                                 int64_t base_sample_time, uint32_t frame_count,
                                 const struct adsp_au_render_event *event_head,
                                 const struct adsp_au_buffer_list *in_opt, struct adsp_au_buffer_list *output_data);

/* Lock-free off-thread parameter access by descriptor parameter id. */
int adsp_auv3_set_param_offthread(struct adsp_auv3_adapter *ad, uint32_t param_id, double value);
int adsp_auv3_get_param(const struct adsp_auv3_adapter *ad, uint32_t param_id, double *out_value);

/* Admit one callback through the active context's gate, or return NULL. The caller exits the gate. */
#ifndef ADSP_AUV3_INLINE
#define ADSP_AUV3_INLINE static inline
#endif
ADSP_AUV3_INLINE struct adsp_auv3_active_ctx *adsp_auv3_enter(struct adsp_auv3_adapter *ad) {
  struct adsp_auv3_active_ctx *ctx = ad ? __atomic_load_n(&ad->active_ctx, __ATOMIC_ACQUIRE) : NULL;
  return ctx && adsp_gate_is_ready(&ctx->gate) && adsp_gate_try_enter(&ctx->gate, NULL) == ADSP_GATE_ADMITTED ? ctx : NULL;
}

/* Lifecycle leaves in adsp_auv3_render_leaf_s.als. */
#pragma GCC visibility push(hidden)
int32_t adsp_s_auv3_init(uint8_t *ad, int64_t ad_len, const uint8_t *vt, int64_t vt_len, void *desc, uint64_t timeout);
int32_t adsp_s_auv3_ctx_plan(uint8_t *ctx, int64_t ctx_len, uint32_t slab_bytes, uint32_t max_frames, uint32_t ring_cap,
                             uint32_t channels_in, uint32_t channels_out, uint32_t sample_rate, uint32_t h_max);
int32_t adsp_s_auv3_ctx_wire(uint8_t *ctx, int64_t ctx_len);
int32_t adsp_s_auv3_replay(uint8_t *ad, int64_t ad_len, uint32_t step, uint32_t *id, double *value);
void adsp_s_auv3_ctx_clear(uint8_t *ctx, int64_t ctx_len);
void adsp_s_auv3_retire(uint8_t *ad, int64_t ad_len, uint8_t *ctx, int64_t ctx_len);
void *adsp_s_auv3_unretire(uint8_t *ad, int64_t ad_len);
#pragma GCC visibility pop

#ifndef ADSP_AUV3_RENDER_ONLY
/* Control-thread entry points, excluded from the real-time translation unit. */
ADSP_AUV3_INLINE int adsp_auv3_adapter_init(struct adsp_auv3_adapter *ad, const struct adsp_kernel_vtable *vt,
                                            const struct adsp_plugin_desc *desc, uint64_t quiesce_timeout_ns) {
  return ad && desc && adsp_validate_kernel_vtable(vt, ADSP_DEFAULT_H_MAX) &&
         adsp_s_auv3_init((uint8_t *)ad, sizeof(*ad), (const uint8_t *)vt, sizeof(*vt), (void *)desc,
                          quiesce_timeout_ns);
}

static inline void adsp_auv3_ctx_release(struct adsp_auv3_active_ctx *ctx) {
  adsp_slab_free(ctx->slab, ctx->slab_bytes, ctx->slab_mlocked);
  free(ctx->in_scratch_mem);
  free(ctx->out_scratch_mem);
  adsp_s_auv3_ctx_clear((uint8_t *)ctx, sizeof(*ctx));
}

ADSP_AUV3_INLINE void adsp_auv3_adapter_deallocate(struct adsp_auv3_adapter *ad) {
  if (!ad) return;
  struct adsp_auv3_active_ctx *ctx = __atomic_exchange_n(&ad->active_ctx, NULL, __ATOMIC_ACQ_REL);
  if (!ctx) return;
  if (adsp_gate_close_and_wait(&ctx->gate, ad->quiesce_timeout_ns) == 1) adsp_auv3_ctx_release(ctx);
  adsp_s_auv3_retire((uint8_t *)ad, sizeof(*ad), (uint8_t *)ctx, sizeof(*ctx));
}

/* Build a zeroed context. Stop at the first failure. The caller releases what it holds. */
static inline int adsp_auv3_ctx_build(const struct adsp_kernel_vtable *vt, struct adsp_auv3_active_ctx *ctx,
                                      uint32_t sample_rate, uint32_t h_max) {
  if (!adsp_s_auv3_ctx_plan((uint8_t *)ctx, sizeof(*ctx), vt->slab_bytes(), vt->max_frames(), vt->ring_capacity(),
                            vt->channels_in(), vt->channels_out(), sample_rate, h_max)) return 0;
  if (!(ctx->slab = adsp_slab_alloc(ctx->slab_bytes, vt->slab_align(), &ctx->slab_mlocked))) return 0;
  size_t plane = (size_t)ctx->h_max * sizeof(float);
  if (ctx->channels_in > 0u && !(ctx->in_scratch_mem = (float *)calloc(ctx->channels_in, plane))) return 0;
  if (ctx->channels_out > 0u && !(ctx->out_scratch_mem = (float *)calloc(ctx->channels_out, plane))) return 0;
  return adsp_s_auv3_ctx_wire((uint8_t *)ctx, sizeof(*ctx)) && vt->init(ctx->slab, sample_rate) == ADSP_OK &&
         vt->prefault(ctx->slab) == ADSP_OK;
}

ADSP_AUV3_INLINE int adsp_auv3_adapter_allocate(struct adsp_auv3_adapter *ad, uint32_t sample_rate, uint32_t h_max) {
  if (!ad || sample_rate == 0u || h_max == 0u || h_max > 16384u) return 0;
  adsp_auv3_adapter_deallocate(ad);
  struct adsp_auv3_active_ctx *ctx = (struct adsp_auv3_active_ctx *)calloc(1u, sizeof(*ctx));
  if (!ctx) return 0;
  adsp_gate_init(&ctx->gate);
  if (!adsp_auv3_ctx_build(&ad->vt, ctx, sample_rate, h_max)) {
    adsp_auv3_ctx_release(ctx);
    free(ctx);
    return 0;
  }
  uint32_t id = 0u;
  double value = 0.0;
  for (uint32_t i = 0u; adsp_s_auv3_replay((uint8_t *)ad, sizeof(*ad), i, &id, &value); ++i)
    (void)ad->vt.param_set(ctx->slab, id, value);
  adsp_gate_publish_ready(&ctx->gate);
  (void)adsp_gate_open(&ctx->gate);
  __atomic_store_n(&ad->active_ctx, ctx, __ATOMIC_RELEASE);
  return 1;
}

/* Host precondition for destroy and release: no new callback starts, and every started render callback has already
 * returned or entered the gate (adsp_gate_try_enter). One that has started but has not yet loaded active_ctx and entered
 * the gate is outside this check and reads freed memory if either runs first, as it did before the check existed. The
 * AUv3 host must finish tearing down its render block before dealloc.
 * Free each idle retired context with its slab and scratch. Leak a busy one on purpose, because its callback still reads
 * it. It stays on the retired list for a later destroy. Free a heap adapter with adsp_auv3_adapter_release. */
ADSP_AUV3_INLINE void adsp_auv3_adapter_destroy(struct adsp_auv3_adapter *ad) {
  adsp_auv3_adapter_deallocate(ad);
  struct adsp_auv3_active_ctx *ctx, *busy = NULL;
  while ((ctx = (struct adsp_auv3_active_ctx *)adsp_s_auv3_unretire((uint8_t *)ad, sizeof(*ad)))) {
    if (adsp_gate_close_and_wait(&ctx->gate, 0u) == 1) {
      adsp_auv3_ctx_release(ctx);
      free(ctx);
    } else {
      ctx->retired_next = busy;
      busy = ctx;
    }
  }
  if (busy) ad->retired_list = busy;
}

/* Destroy and free a heap adapter (or NULL) and return 0, under the same precondition. While a callback is inside the
 * gate, leak it on purpose and return 1, because the callback still reads it. A later release can free it. */
ADSP_AUV3_INLINE int adsp_auv3_adapter_release(struct adsp_auv3_adapter *ad) {
  if (!ad) return 0;
  adsp_auv3_adapter_destroy(ad);
  if (ad->retired_list) return 1;
  free(ad);
  return 0;
}
#endif /* ADSP_AUV3_RENDER_ONLY */

#undef ADSP_AUV3_INLINE

#ifdef __cplusplus
}
#endif

#endif /* ALIEN_AUDIO_RT_ADSP_AUV3_H */
