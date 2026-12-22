/* ext/audio_rt/apple/adsp_auv3.h -- Apple AUv3 (AUAudioUnit) real-time audio plugin adapter
 * over any audited `audio_rt` kernel (docs/ALIEN-AUDIO-DSP-PHASE3-DESIGN.md section 4.3).
 *
 * Separates the pure C11 real-time render helper (`adsp_auv3_render_c.c`, symbol-audited for zero
 * `objc_msgSend`, zero ARC/Swift, zero heap/locks, zero `__atomic_*` libcalls) from the Objective-C
 * `AdspAUAudioUnit : AUAudioUnit` wrapper (`adsp_auv3.m`, macOS 14+ / iOS 17+).
 */
#ifndef ALIEN_AUDIO_RT_ADSP_AUV3_H
#define ALIEN_AUDIO_RT_ADSP_AUV3_H

#include <stdint.h>
#include <stddef.h>

#include "../adsp_abi.h"
#include "../native/adsp_gate.h"

#ifdef __cplusplus
extern "C" {
#endif

/* CoreAudio / AudioToolbox compatible status and timestamp constants. */
#define ADSP_AU_OK                   0
#define ADSP_AU_ERR_PARAM            (-50)
#define ADSP_AU_ERR_CANNOT_DO        (-10863)
#define ADSP_AU_ERR_TOO_MANY_FRAMES  (-10874)

/* Matches Apple's AUEventSampleTimeImmediate == INT64_MIN. */
#define ADSP_AU_EVENT_IMMEDIATE      INT64_MIN

/* Bounded traversal ceilings (Phase 3 Design section 4.3). */
#define ADSP_AU_MAX_EVENTS_PER_CALL   256u
#define ADSP_AU_MAX_SUFFIX_SCAN       2048u
#define ADSP_AU_MAX_SUFFIX_NOTE_OFFS  64u
#define ADSP_AU_NOTE_OFF_DRAIN_CAP    16u
#define ADSP_AU_MAX_CHANS             32u

/* Portable AudioBuffer mirror matching Apple's AudioBuffer layout. */
struct adsp_au_buffer {
  uint32_t num_channels;
  uint32_t data_byte_size;
  void *data;
};

/* Portable AudioBufferList view passed into adsp_auv3_render_c(). */
struct adsp_au_buffer_list {
  uint32_t num_buffers;
  struct adsp_au_buffer *buffers;
};

/* Portable AURenderEvent type constants matching Apple AudioToolbox AURenderEventType. */
#define ADSP_AU_EV_PARAM       1u
#define ADSP_AU_EV_PARAM_RAMP  2u
#define ADSP_AU_EV_MIDI        8u
#define ADSP_AU_EV_MIDI_SYSEX  9u

/* Portable AURenderEvent node (linked list head passed to adsp_auv3_render_c). */
struct adsp_au_render_event {
  const struct adsp_au_render_event *next;
  int64_t event_sample_time;
  uint8_t event_type;
  uint8_t cable;
  uint16_t length;
  /* Parameter event payload (ADSP_AU_EV_PARAM / ADSP_AU_EV_PARAM_RAMP): */
  uint64_t param_address;
  float param_value;
  /* MIDI 1.0 payload (ADSP_AU_EV_MIDI): */
  uint8_t midi_data[3];
  uint8_t reserved;
};

/* Audio-thread-owned contiguous voice block shared with Typed Alien-S (`adsp_plugin_leaf_s.aln`, 792 B). */
struct adsp_au_voice_block {
  uint64_t active_voice_mask;      /* @0 */
  uint64_t pending_note_off_mask;  /* @8 */
  int16_t voice_key[ADSP_MAX_VOICES]; /* @16 */
  int16_t voice_ch[ADSP_MAX_VOICES];  /* @144 */
  uint64_t voice_age[ADSP_MAX_VOICES]; /* @272 */
  uint64_t age_counter;            /* @784 */
};

/* Per-allocation active context (retired-list UAF-free adsp_gate lifecycle, identical to section 4.2). */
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

  /* Preallocated disjoint planar scratch channels:
   * - `in_scratch_mem`: channels_in * h_max floats (supports pullInputBlock across full host render!)
   * - `out_scratch_mem`: channels_out * h_max floats (supports `mData == NULL` assignment across full host render!) */
  float *in_scratch_mem;
  float *out_scratch_mem;
  float *in_ptrs[ADSP_AU_MAX_CHANS];
  float *out_ptrs[ADSP_AU_MAX_CHANS];

  /* Audio-thread-owned voice allocator & priority pending Note-Off mask. */
  struct adsp_au_voice_block voices;

  /* Preallocated disjoint event translation scratch (zero 82 KiB stack allocation on audio thread). */
  struct adsp_au_render_event ev_nodes[ADSP_AU_MAX_SUFFIX_SCAN + 1u];

  struct adsp_auv3_active_ctx *retired_next;
};

/* Core C adapter state captured as a single raw pointer by AUInternalRenderBlock. */
struct adsp_auv3_adapter {
  struct adsp_kernel_vtable vt;
  const struct adsp_plugin_desc *desc;
  uint64_t quiesce_timeout_ns;

  /* Atomic publication of currently active context (NULL when deallocated). */
  struct adsp_auv3_active_ctx *active_ctx;
  struct adsp_auv3_active_ctx *retired_list;

  /* Lock-free shadow parameter table indexed strictly by descriptor `slot_idx in [0, param_count)`. */
  uint64_t param_bits[ADSP_MAX_PARAMS];
  uint64_t param_dirty_mask;
};

/* Overflow-free checked addition `out = sat(a + (int64_t)b)` (zero signed overflow UB).
 * Returns 1 if exact, 0 if saturated to INT64_MAX. */
static inline int adsp_add_i64_u32_checked(int64_t a, uint32_t b, int64_t *out) {
  if (a > INT64_MAX - (int64_t)b) {
    *out = INT64_MAX;
    return 0;
  }
  *out = a + (int64_t)b;
  return 1;
}

/* Overflow-free timestamp clamping into `[0, chunk - 1]` for chunk starting at `base + off` (Phase 3 Design section 4.3). */
uint32_t adsp_auv3_clamp_event_time(int64_t base_sample_time, uint32_t off, uint32_t chunk, int64_t ev_t);

/* Pure C real-time AUv3 render helper for a caller that ALREADY holds `ctx->gate`
 * (eliminates TOCTOU ctx-swap UAF between `pullInputBlock` and render on Apple hosts)
 * with explicit `suffix_overflow` propagation for bounded Note-Off pre-filtering. */
int32_t adsp_auv3_render_ctx_c(struct adsp_auv3_adapter *ad,
                               struct adsp_auv3_active_ctx *ctx,
                               int64_t base_sample_time,
                               uint32_t frame_count,
                               const struct adsp_au_render_event *event_head,
                               int suffix_overflow,
                               const struct adsp_au_buffer_list *in_opt,
                               struct adsp_au_buffer_list *output_data);

/* Pure C real-time AUv3 render helper (zero ObjC, zero ARC/Swift, zero heap, zero locks, zero __atomic_* libcalls).
 * `in_opt` may be NULL for 0-input instruments; `output_data->buffers[c].data == NULL` assigns preallocated scratch. */
int32_t adsp_auv3_render_c(struct adsp_auv3_adapter *ad,
                           int64_t base_sample_time,
                           uint32_t frame_count,
                           const struct adsp_au_render_event *event_head,
                           const struct adsp_au_buffer_list *in_opt,
                           struct adsp_au_buffer_list *output_data);

/* Same as adsp_auv3_render_ctx_c(..., suffix_overflow=0, ...), invoked with `ctx->gate` already admitted so the caller
 * (e.g. AUv3 pullInputBlock trampoline) holds one continuous gate span across input pull and render with zero TOCTOU/UAF window. */
int32_t adsp_auv3_render_c_locked(struct adsp_auv3_adapter *ad,
                                  struct adsp_auv3_active_ctx *ctx,
                                  int64_t base_sample_time,
                                  uint32_t frame_count,
                                  const struct adsp_au_render_event *event_head,
                                  const struct adsp_au_buffer_list *in_opt,
                                  struct adsp_au_buffer_list *output_data);

/* Lock-free off-thread parameter setter/getter indexed strictly by descriptor `slot_idx`. */
int adsp_auv3_set_param_offthread(struct adsp_auv3_adapter *ad, uint32_t param_id, double value);
int adsp_auv3_get_param(const struct adsp_auv3_adapter *ad, uint32_t param_id, double *out_value);

#ifndef ADSP_AUV3_RENDER_ONLY
#include <stdlib.h>
#include <string.h>

/* Control-thread lifecycle helpers (kept outside adsp_auv3_render_c.o so render object has zero heap symbols). */
static inline int adsp_auv3_adapter_init(struct adsp_auv3_adapter *ad,
                                         const struct adsp_kernel_vtable *vt,
                                         const struct adsp_plugin_desc *desc,
                                         uint64_t quiesce_timeout_ns) {
  if (!ad || !vt || !desc) return 0;
  if (desc->abi_version != ADSP_ABI_VERSION_V1 || desc->param_count > ADSP_MAX_PARAMS) return 0;
  if (desc->param_count > 0u && !desc->params) return 0;
  if (desc->note_map && desc->note_map->voice_count > ADSP_MAX_VOICES) return 0;
  if (!adsp_validate_kernel_vtable(vt, ADSP_DEFAULT_H_MAX)) return 0;

  memset(ad, 0, sizeof(*ad));
  ad->vt = *vt;
  ad->desc = desc;
  ad->quiesce_timeout_ns = (quiesce_timeout_ns > 0u) ? quiesce_timeout_ns : 500000000ull;
  __atomic_store_n(&ad->active_ctx, NULL, __ATOMIC_RELAXED);
  __atomic_store_n(&ad->param_dirty_mask, 0ull, __ATOMIC_RELAXED);
  for (uint32_t s = 0u; s < desc->param_count; ++s) {
    uint64_t bits = 0u;
    double dv = desc->params[s].default_val;
    memcpy(&bits, &dv, sizeof(bits));
    __atomic_store_n(&ad->param_bits[s], bits, __ATOMIC_RELAXED);
  }
  return 1;
}

static inline void adsp_auv3_adapter_deallocate(struct adsp_auv3_adapter *ad) {
  if (!ad) return;
  struct adsp_auv3_active_ctx *ctx = __atomic_exchange_n(&ad->active_ctx, NULL, __ATOMIC_ACQ_REL);
  if (!ctx) return;
  if (adsp_gate_close_and_wait(&ctx->gate, ad->quiesce_timeout_ns) == 1) {
    adsp_slab_free(ctx->slab, ctx->slab_bytes, ctx->slab_mlocked);
    ctx->slab = NULL;
    free(ctx->in_scratch_mem);
    ctx->in_scratch_mem = NULL;
    free(ctx->out_scratch_mem);
    ctx->out_scratch_mem = NULL;
  }
  ctx->retired_next = ad->retired_list;
  ad->retired_list = ctx;
}

static inline int adsp_auv3_adapter_allocate(struct adsp_auv3_adapter *ad,
                                             uint32_t sample_rate,
                                             uint32_t h_max) {
  if (!ad || sample_rate == 0u || h_max == 0u || h_max > 16384u) return 0;
  adsp_auv3_adapter_deallocate(ad);

  struct adsp_auv3_active_ctx *ctx = (struct adsp_auv3_active_ctx *)calloc(1u, sizeof(*ctx));
  if (!ctx) return 0;
  adsp_gate_init(&ctx->gate);

  ctx->slab_bytes = ad->vt.slab_bytes();
  uint32_t slab_align = ad->vt.slab_align();
  ctx->max_frames = ad->vt.max_frames();
  ctx->h_max = (h_max >= ctx->max_frames) ? h_max : ctx->max_frames;
  ctx->ring_cap = ad->vt.ring_capacity();
  ctx->channels_in = ad->vt.channels_in();
  ctx->channels_out = ad->vt.channels_out();
  ctx->sample_rate = sample_rate;

  if (ctx->channels_in > ADSP_AU_MAX_CHANS || ctx->channels_out > ADSP_AU_MAX_CHANS || ctx->max_frames == 0u) {
    free(ctx);
    return 0;
  }

  ctx->slab = adsp_slab_alloc(ctx->slab_bytes, slab_align, &ctx->slab_mlocked);
  if (!ctx->slab) {
    free(ctx);
    return 0;
  }

  if (ctx->channels_in > 0u) {
    ctx->in_scratch_mem = (float *)calloc((size_t)ctx->channels_in * (size_t)ctx->h_max, sizeof(float));
    if (!ctx->in_scratch_mem) {
      adsp_slab_free(ctx->slab, ctx->slab_bytes, ctx->slab_mlocked);
      free(ctx);
      return 0;
    }
    for (uint32_t c = 0u; c < ctx->channels_in; ++c) {
      ctx->in_ptrs[c] = ctx->in_scratch_mem + (size_t)c * (size_t)ctx->h_max;
    }
  }
  if (ctx->channels_out > 0u) {
    ctx->out_scratch_mem = (float *)calloc((size_t)ctx->channels_out * (size_t)ctx->h_max, sizeof(float));
    if (!ctx->out_scratch_mem) {
      free(ctx->in_scratch_mem);
      adsp_slab_free(ctx->slab, ctx->slab_bytes, ctx->slab_mlocked);
      free(ctx);
      return 0;
    }
    for (uint32_t c = 0u; c < ctx->channels_out; ++c) {
      ctx->out_ptrs[c] = ctx->out_scratch_mem + (size_t)c * (size_t)ctx->h_max;
    }
  }

  if (ad->vt.init(ctx->slab, sample_rate) != ADSP_OK || ad->vt.prefault(ctx->slab) != ADSP_OK) {
    free(ctx->in_scratch_mem);
    free(ctx->out_scratch_mem);
    adsp_slab_free(ctx->slab, ctx->slab_bytes, ctx->slab_mlocked);
    free(ctx);
    return 0;
  }

  /* Clear dirty mask BEFORE snapshotting param_bits so concurrent off-thread sets are never lost. */
  (void)__atomic_exchange_n(&ad->param_dirty_mask, 0ull, __ATOMIC_ACQ_REL);
  uint32_t np = ad->desc->param_count;
  if (np > ADSP_MAX_PARAMS) np = ADSP_MAX_PARAMS;
  for (uint32_t s = 0u; s < np; ++s) {
    uint64_t bits = __atomic_load_n(&ad->param_bits[s], __ATOMIC_RELAXED);
    double val = 0.0;
    memcpy(&val, &bits, sizeof(val));
    (void)ad->vt.param_set(ctx->slab, ad->desc->params[s].id, val);
  }

  if (ad->desc->note_map) {
    const struct adsp_note_map *nm = ad->desc->note_map;
    uint32_t vc = nm->voice_count;
    if (vc > ADSP_MAX_VOICES) vc = ADSP_MAX_VOICES;
    for (uint32_t v = 0u; v < vc; ++v) {
      (void)ad->vt.param_set(ctx->slab, nm->base_param_id + v * nm->param_stride + nm->gate_off, 0.0);
    }
  }

  adsp_gate_publish_ready(&ctx->gate);
  (void)adsp_gate_open(&ctx->gate);
  __atomic_store_n(&ad->active_ctx, ctx, __ATOMIC_RELEASE);
  return 1;
}

static inline void adsp_auv3_adapter_destroy(struct adsp_auv3_adapter *ad) {
  if (!ad) return;
  adsp_auv3_adapter_deallocate(ad);
  struct adsp_auv3_active_ctx *r = ad->retired_list;
  while (r) {
    struct adsp_auv3_active_ctx *next = r->retired_next;
    free(r);
    r = next;
  }
  ad->retired_list = NULL;
}
#endif /* ADSP_AUV3_RENDER_ONLY */

#ifdef __cplusplus
}
#endif

#endif /* ALIEN_AUDIO_RT_ADSP_AUV3_H */
