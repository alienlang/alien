/* ext/audio_rt/clap/adsp_clap_adapter.c -- zero-dependency MIT CLAP v1.2 real-time audio plugin adapter
 * delegating pure parameter, voice, MIDI-Hz, event-batch, buffer/state, and descriptor-packing leaves
 * to freestanding Typed Alien-S (`lib/audio_rt/adsp_native_leaf_s.aln`; Phase 3 Design section 4.2). */
#include "adsp_clap_adapter.h"
#include "../native/adsp_native_leaf_s.h"

#include <math.h>
#include <stdatomic.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

/* Audio-thread-owned voice allocator & priority pending Note-Off state mirrored in adsp_native_leaf_s.aln. */
struct adsp_clap_voices {
  _Atomic uint64_t active_mask;      /* @0 */
  _Atomic uint64_t pending_off_mask; /* @8 */
  uint64_t age_counter;              /* @16 */
  uint64_t age[ADSP_MAX_VOICES];     /* @24 */
  int32_t note_id[ADSP_MAX_VOICES];  /* @536 */
  int16_t key[ADSP_MAX_VOICES];      /* @792 */
  int16_t ch[ADSP_MAX_VOICES];       /* @920 */
};

/* Binary-compatible CLAP v1.2 `clap_event_note_expression_t` layout (MIT License). */
struct adsp_clap_event_note_expr {
  clap_event_header_t header;
  int32_t expression_id, note_id;
  int16_t port_index, channel, key;
  double value;
};

/* Per-activation context holding single-use gate + slab + scratch + voice state; freed ONLY in destroy(). */
struct adsp_active_ctx {
  struct adsp_gate gate;
  void *slab;
  uint32_t slab_bytes, sample_rate, max_frames, ring_cap, channels_in, channels_out;
  int slab_mlocked;
  float *in_scratch_mem, *out_scratch_mem, *in_ptrs[32], *out_ptrs[32];
  struct adsp_clap_voices voices;
  struct adsp_active_ctx *retired_next;
};

/* Lock-free shadow parameter values (@0..512) + immutable O(1) 128-slot ID-to-slot hash LUT (@512..1536). */
struct adsp_param_table {
  _Atomic uint64_t bits[ADSP_MAX_PARAMS]; /* @0 */
  uint64_t lut[128];                      /* @512 */
};

struct adsp_clap_adapter {
  clap_plugin_t plugin;
  struct adsp_kernel_vtable vt;
  const struct adsp_plugin_desc *desc;
  const clap_host_t *host;
  uint64_t quiesce_timeout_ns;
  _Atomic(struct adsp_active_ctx *) active_ctx;
  struct adsp_active_ctx *retired_list;
  struct adsp_param_table pt;
  _Atomic uint64_t param_dirty_mask;
  adsp_clap_load_hook_fn load_hook;
  void *load_hook_user;
};

_Static_assert(ATOMIC_LLONG_LOCK_FREE == 2 && ATOMIC_LONG_LOCK_FREE == 2 && sizeof(float) == 4 &&
                   sizeof(void *) == 8 && sizeof(size_t) == 8 && sizeof(uintptr_t) == 8 &&
                   sizeof(_Atomic uint64_t) == 8 && _Alignof(_Atomic uint64_t) == 8 &&
                   sizeof(struct adsp_param_table) == 1536 && _Alignof(struct adsp_param_table) == 8 &&
                   offsetof(struct adsp_param_table, bits) == 0 && offsetof(struct adsp_param_table, lut) == 512,
               "LP64, float32, param_table, and lock-free 64-bit atomics required");
_Static_assert(sizeof(struct adsp_clap_voices) == 1048 && _Alignof(struct adsp_clap_voices) == 8 &&
                   offsetof(struct adsp_clap_voices, active_mask) == 0 && offsetof(struct adsp_clap_voices, pending_off_mask) == 8 &&
                   offsetof(struct adsp_clap_voices, age_counter) == 16 && offsetof(struct adsp_clap_voices, age) == 24 &&
                   offsetof(struct adsp_clap_voices, note_id) == 536 && offsetof(struct adsp_clap_voices, key) == 792 &&
                   offsetof(struct adsp_clap_voices, ch) == 920 &&
                   _Generic(((struct adsp_clap_voices *)0)->age_counter, uint64_t: 1, default: 0) &&
                   _Generic(((struct adsp_clap_voices *)0)->key[0], int16_t: 1, default: 0) &&
                   _Generic(((struct adsp_clap_voices *)0)->ch[0], int16_t: 1, default: 0) &&
                   _Generic(((struct adsp_clap_voices *)0)->note_id[0], int32_t: 1, default: 0) &&
                   _Generic(((struct adsp_clap_voices *)0)->age[0], uint64_t: 1, default: 0),
               "struct adsp_clap_voices ABI mismatch");
_Static_assert(sizeof(struct adsp_param_desc) == 40 && offsetof(struct adsp_param_desc, id) == 0 &&
                   offsetof(struct adsp_param_desc, name) == 8 && offsetof(struct adsp_param_desc, min_val) == 16 &&
                   offsetof(struct adsp_param_desc, max_val) == 24 && offsetof(struct adsp_param_desc, default_val) == 32 &&
                   _Generic(((struct adsp_param_desc *)0)->id, uint32_t: 1, default: 0) &&
                   _Generic(((struct adsp_param_desc *)0)->min_val, double: 1, default: 0) &&
                   _Generic(((struct adsp_param_desc *)0)->max_val, double: 1, default: 0) &&
                   _Generic(((struct adsp_param_desc *)0)->default_val, double: 1, default: 0) &&
                   sizeof(struct adsp_note_map) == 28 && offsetof(struct adsp_note_map, voice_count) == 0 &&
                   offsetof(struct adsp_note_map, base_param_id) == 4 && offsetof(struct adsp_note_map, param_stride) == 8 &&
                   offsetof(struct adsp_note_map, gate_off) == 12 && offsetof(struct adsp_note_map, freq_off) == 16 &&
                   offsetof(struct adsp_note_map, vel_off) == 20 && offsetof(struct adsp_note_map, pitch_unit) == 24 &&
                   _Generic(((struct adsp_note_map *)0)->voice_count, uint32_t: 1, default: 0) &&
                   _Generic(((struct adsp_note_map *)0)->base_param_id, uint32_t: 1, default: 0) &&
                   _Generic(((struct adsp_note_map *)0)->param_stride, uint32_t: 1, default: 0) &&
                   _Generic(((struct adsp_note_map *)0)->gate_off, uint32_t: 1, default: 0) &&
                   _Generic(((struct adsp_note_map *)0)->freq_off, uint32_t: 1, default: 0) &&
                   _Generic(((struct adsp_note_map *)0)->vel_off, uint32_t: 1, default: 0) &&
                   sizeof(struct adsp_event) == 24 && offsetof(struct adsp_event, kind) == 0 &&
                   offsetof(struct adsp_event, flags) == 2 && offsetof(struct adsp_event, target) == 4 &&
                   offsetof(struct adsp_event, when) == 8 && offsetof(struct adsp_event, group) == 12 &&
                   offsetof(struct adsp_event, value) == 16 &&
                   _Generic(((struct adsp_event *)0)->kind, uint16_t: 1, default: 0) &&
                   _Generic(((struct adsp_event *)0)->target, uint32_t: 1, default: 0) &&
                   _Generic(((struct adsp_event *)0)->when, uint32_t: 1, default: 0) &&
                   _Generic(((struct adsp_event *)0)->value, double: 1, default: 0),
               "adsp_abi descriptor/event layout mismatch");
_Static_assert(sizeof(clap_audio_port_info_t) == 288 && offsetof(clap_audio_port_info_t, id) == 0 &&
                   offsetof(clap_audio_port_info_t, name) == 4 && offsetof(clap_audio_port_info_t, flags) == 260 &&
                   offsetof(clap_audio_port_info_t, channel_count) == 264 && offsetof(clap_audio_port_info_t, port_type) == 272 &&
                   offsetof(clap_audio_port_info_t, in_place_pair) == 280 &&
                   sizeof(clap_note_port_info_t) == 268 && offsetof(clap_note_port_info_t, id) == 0 &&
                   offsetof(clap_note_port_info_t, supported_dialects) == 4 && offsetof(clap_note_port_info_t, preferred_dialect) == 8 &&
                   offsetof(clap_note_port_info_t, name) == 12 &&
                   sizeof(clap_param_info_t) == 1320 && offsetof(clap_param_info_t, id) == 0 &&
                   offsetof(clap_param_info_t, flags) == 4 && offsetof(clap_param_info_t, cookie) == 8 &&
                   offsetof(clap_param_info_t, name) == 16 && offsetof(clap_param_info_t, min_value) == 1296 &&
                   offsetof(clap_param_info_t, max_value) == 1304 && offsetof(clap_param_info_t, default_value) == 1312 &&
                   _Generic(((clap_param_info_t *)0)->flags, uint32_t: 1, default: 0) &&
                   _Generic(((clap_param_info_t *)0)->min_value, double: 1, default: 0) &&
                   ADSP_MAX_PARAMS == 64u && ADSP_MAX_VOICES == 64u && ADSP_PARAM_NONE == 0xFFFFFFFFu &&
                   ADSP_EV_PARAM == 1u && ADSP_EV_FLAG_SINGLE == 0u && ADSP_ABI_VERSION_V1 == 1u &&
                   CLAP_AUDIO_PORT_IS_MAIN == 1u && CLAP_NOTE_DIALECT_CLAP == 1u &&
                   CLAP_PARAM_IS_STEPPED == 1u && CLAP_PARAM_IS_AUTOMATABLE == 32u && CLAP_INVALID_ID == 0xFFFFFFFFu,
               "CLAP info layout or constant mismatch");

static inline struct adsp_clap_adapter *adsp_ad(const clap_plugin_t *p) { return p ? (struct adsp_clap_adapter *)p->plugin_data : NULL; }
static inline uint64_t adsp_f64_to_bits(double v) { uint64_t b = 0u; memcpy(&b, &v, 8u); return b; }
static inline double adsp_bits_to_f64(uint64_t b) { double v = 0.0; memcpy(&v, &b, 8u); return v; }
static inline int64_t adsp_pack_kch(int16_t k, int16_t c) { return (int64_t)((uint64_t)(uint16_t)k | ((uint64_t)(uint16_t)c << 16)); }
static inline int64_t adsp_params_bytes(const struct adsp_plugin_desc *d) {
  uint32_t n = (d && d->params) ? d->param_count : 0u;
  return (int64_t)(n > ADSP_MAX_PARAMS ? ADSP_MAX_PARAMS : n) * 40ll;
}
static inline int32_t adsp_push_one_param(const struct adsp_kernel_vtable *vt, void *slab,
                                          uint32_t pid, uint64_t val_bits, uint32_t when) {
  struct adsp_event ev;
  (void)adsp_s_clap_fill_param_ev((uint8_t *)&ev, (int64_t)sizeof(ev), 0, (int64_t)pid, (int64_t)when, (int64_t)val_bits);
  return vt->ring_push_n(slab, &ev, 1u);
}

/* Drain up to min(ring_cap, 16) pending Note-Offs strictly BEFORE ordinary events; clears bit ONLY on ADSP_OK. */
static void adsp_drain_pending_note_offs(struct adsp_active_ctx *ctx, const struct adsp_kernel_vtable *vt,
                                         const struct adsp_note_map *nm, uint32_t pos) {
  uint64_t pending = atomic_load_explicit(&ctx->voices.pending_off_mask, memory_order_acquire);
  if (!nm || pending == 0ull) return;
  uint32_t budget = ctx->ring_cap > ADSP_SHIM_NOTE_OFF_DRAIN_CAP ? ADSP_SHIM_NOTE_OFF_DRAIN_CAP : ctx->ring_cap;
  uint32_t max_v = nm->voice_count > ADSP_MAX_VOICES ? ADSP_MAX_VOICES : nm->voice_count, drained = 0u;
  uint64_t active = atomic_load_explicit(&ctx->voices.active_mask, memory_order_acquire);
  for (uint64_t scan = pending; scan != 0ull && drained < budget;) {
    uint32_t v = (uint32_t)adsp_s_clap_ctz64((int64_t)scan);
    scan &= scan - 1ull;
    if (v >= max_v) { pending &= ~(1ull << v); continue; }
    if (adsp_push_one_param(vt, ctx->slab, nm->base_param_id + v * nm->param_stride + nm->gate_off, 0ull, pos) != ADSP_OK) break;
    pending &= ~(1ull << v); active &= ~(1ull << v); drained++;
  }
  atomic_store_explicit(&ctx->voices.pending_off_mask, pending, memory_order_release);
  atomic_store_explicit(&ctx->voices.active_mask, active, memory_order_release);
}

/* Zero all synth voice gates on an initialized slab. */
static void adsp_zero_voice_gates(struct adsp_clap_adapter *ad, void *slab) {
  const struct adsp_note_map *nm = ad->desc->note_map;
  if (!nm) return;
  uint32_t vc = nm->voice_count > ADSP_MAX_VOICES ? ADSP_MAX_VOICES : nm->voice_count;
  for (uint32_t v = 0u; v < vc; ++v)
    (void)ad->vt.param_set(slab, nm->base_param_id + v * nm->param_stride + nm->gate_off, 0.0);
}

/* Replay all shadow parameters onto an initialized slab. */
static void adsp_replay_shadow_params(struct adsp_clap_adapter *ad, void *slab) {
  const struct adsp_plugin_desc *desc = ad->desc;
  uint32_t np = desc->param_count > ADSP_MAX_PARAMS ? ADSP_MAX_PARAMS : desc->param_count;
  for (uint32_t s = 0u; s < np; ++s)
    (void)ad->vt.param_set(slab, desc->params[s].id, adsp_bits_to_f64(atomic_load_explicit(&ad->pt.bits[s], memory_order_acquire)));
}

/* Dispatch batched Note-Off/Choke (is_vel=0) or Note-Expression volume (is_vel=1) across matched voice bitmask. */
static void adsp_dispatch_voice_mask(struct adsp_clap_adapter *ad, struct adsp_active_ctx *ctx,
                                     const struct adsp_note_map *nm, uint64_t matched,
                                     uint64_t is_vel, uint64_t val_bits, uint32_t when) {
  uint64_t active = is_vel ? 0ull : atomic_load_explicit(&ctx->voices.active_mask, memory_order_acquire);
  uint64_t pending = is_vel ? 0ull : atomic_load_explicit(&ctx->voices.pending_off_mask, memory_order_acquire);
  while (matched != 0ull) {
    struct adsp_event batch[4];
    uint64_t meta[3] = { matched, is_vel, val_bits };
    int64_t cnt_i = adsp_s_clap_note_mask_evs((const uint8_t *)nm, (int64_t)sizeof(*nm),
                                              (uint8_t *)batch, (int64_t)sizeof(batch), meta, (int64_t)when);
    if (cnt_i <= 0) break;
    uint32_t cnt = (uint32_t)cnt_i;
    matched = meta[0];
    uint64_t bmask = meta[1], pvs = meta[2];
    int32_t rc = ad->vt.ring_push_n(ctx->slab, batch, cnt);
    if (!is_vel && rc == ADSP_OK) { active &= ~bmask; pending &= ~bmask; }
    else if (rc == ADSP_ERR_ARG && cnt > 1u) {
      for (uint32_t j = 0u; j < cnt; ++j) {
        uint64_t bit = 1ull << ((pvs >> (j * 8u)) & 63u);
        int32_t r1 = ad->vt.ring_push_n(ctx->slab, &batch[j], 1u);
        if (!is_vel) { if (r1 == ADSP_OK) { active &= ~bit; pending &= ~bit; } else pending |= bit; }
      }
    } else if (!is_vel) pending |= bmask;
  }
  if (!is_vel) {
    atomic_store_explicit(&ctx->voices.active_mask, active, memory_order_release);
    atomic_store_explicit(&ctx->voices.pending_off_mask, pending, memory_order_release);
  }
}

/* Apply a single host CLAP event inside the current chunk at target timestamp `when`. */
static void adsp_apply_clap_event(struct adsp_clap_adapter *ad, struct adsp_active_ctx *ctx,
                                  const clap_event_header_t *hdr, uint32_t when) {
  if (!hdr || hdr->space_id != CLAP_CORE_EVENT_SPACE_ID) return;
  const struct adsp_plugin_desc *desc = ad->desc;
  const struct adsp_note_map *nm = desc->note_map;
  if (hdr->type == CLAP_EVENT_PARAM_VALUE && hdr->size >= sizeof(clap_event_param_value_t)) {
    clap_event_param_value_t pe;
    memcpy(&pe, hdr, sizeof(pe));
    int64_t slot = adsp_s_clap_find_param_slot((const uint8_t *)&ad->pt, (int64_t)sizeof(ad->pt), (int64_t)pe.param_id);
    if ((uint64_t)slot < (uint64_t)desc->param_count) {
      int64_t cb = adsp_s_clap_param_store_slot((const uint8_t *)desc->params, adsp_params_bytes(desc),
                                                (uint8_t *)&ad->pt, (int64_t)sizeof(ad->pt),
                                                slot, (int64_t)adsp_f64_to_bits(pe.value));
      (void)adsp_push_one_param(&ad->vt, ctx->slab, desc->params[(uint32_t)slot].id, (uint64_t)cb, when);
    }
    return;
  }
  if (!nm || nm->voice_count == 0u) return;
  if (hdr->type == CLAP_EVENT_NOTE_ON && hdr->size >= sizeof(clap_event_note_t)) {
    clap_event_note_t ne;
    memcpy(&ne, hdr, sizeof(ne));
    uint32_t v = (uint32_t)adsp_s_clap_alloc_voice((const uint8_t *)&ctx->voices, (int64_t)sizeof(ctx->voices), (int64_t)nm->voice_count);
    double hz = adsp_bits_to_f64((uint64_t)adsp_s_clap_midi_hz_bits((int64_t)ne.key));
    double pitch = (nm->pitch_unit == ADSP_PITCH_DT_NORM && ctx->sample_rate > 0u) ? (hz / (double)ctx->sample_rate) : hz;
    uint64_t vals[2] = { adsp_f64_to_bits(pitch), adsp_f64_to_bits(ne.velocity) };
    struct adsp_event batch[4];
    int64_t cnt = adsp_s_clap_note_on_evs((const uint8_t *)nm, (int64_t)sizeof(*nm), (uint8_t *)batch,
                                          (int64_t)sizeof(batch), vals, (int64_t)((uint64_t)v | ((uint64_t)when << 32)));
    if (cnt > 0 && ad->vt.ring_push_n(ctx->slab, batch, (uint32_t)cnt) == ADSP_OK)
      (void)adsp_s_clap_voice_commit_on((uint8_t *)&ctx->voices, (int64_t)sizeof(ctx->voices),
                                        (int64_t)v, adsp_pack_kch(ne.key, ne.channel), (int64_t)ne.note_id);
  } else if ((hdr->type == CLAP_EVENT_NOTE_OFF || hdr->type == CLAP_EVENT_NOTE_CHOKE) && hdr->size >= sizeof(clap_event_note_t)) {
    clap_event_note_t ne;
    memcpy(&ne, hdr, sizeof(ne));
    uint64_t matched = (uint64_t)adsp_s_clap_match_note((const uint8_t *)&ctx->voices, (int64_t)sizeof(ctx->voices),
                                                        (int64_t)nm->voice_count, adsp_pack_kch(ne.key, ne.channel), (int64_t)ne.note_id);
    adsp_dispatch_voice_mask(ad, ctx, nm, matched, 0ull, 0ull, when);
  } else if (hdr->type == CLAP_EVENT_NOTE_EXPRESSION && hdr->size >= sizeof(struct adsp_clap_event_note_expr) &&
             nm->vel_off != ADSP_PARAM_NONE) {
    struct adsp_clap_event_note_expr ex;
    memcpy(&ex, hdr, sizeof(ex));
    if (ex.expression_id != 0) return;
    uint64_t matched = (uint64_t)adsp_s_clap_match_note((const uint8_t *)&ctx->voices, (int64_t)sizeof(ctx->voices),
                                                        (int64_t)nm->voice_count, adsp_pack_kch(ex.key, ex.channel), (int64_t)ex.note_id);
    adsp_dispatch_voice_mask(ad, ctx, nm, matched, 1ull, adsp_f64_to_bits(ex.value), when);
  }
}

/* ---- CLAP Plugin Lifecycle & RT Process Callbacks ---- */

static bool adsp_clap_init(const clap_plugin_t *p) { (void)p; return true; }
static bool adsp_clap_start_processing(const clap_plugin_t *p) { (void)p; return true; }
static void adsp_clap_stop_processing(const clap_plugin_t *p) { (void)p; }
static void adsp_clap_on_main_thread(const clap_plugin_t *p) { (void)p; }

static void adsp_clap_deactivate(const clap_plugin_t *plugin) {
  struct adsp_clap_adapter *ad = adsp_ad(plugin);
  struct adsp_active_ctx *ctx = ad ? atomic_exchange_explicit(&ad->active_ctx, NULL, memory_order_acq_rel) : NULL;
  if (!ctx) return;
  if (adsp_gate_close_and_wait(&ctx->gate, ad->quiesce_timeout_ns) == 1) {
    adsp_slab_free(ctx->slab, ctx->slab_bytes, ctx->slab_mlocked); ctx->slab = NULL;
    free(ctx->in_scratch_mem);  ctx->in_scratch_mem = NULL;
    free(ctx->out_scratch_mem); ctx->out_scratch_mem = NULL;
  }
  ctx->retired_next = ad->retired_list;
  ad->retired_list = ctx;
}

static void adsp_clap_destroy(const clap_plugin_t *plugin) {
  struct adsp_clap_adapter *ad = adsp_ad(plugin);
  if (!ad) return;
  adsp_clap_deactivate(plugin);
  for (struct adsp_active_ctx *r = ad->retired_list, *nxt; r; r = nxt) { nxt = r->retired_next; free(r); }
  ad->retired_list = NULL;
  free(ad);
}

static bool adsp_clap_activate(const clap_plugin_t *plugin, double sample_rate,
                               uint32_t min_frames_count, uint32_t max_frames_count) {
  (void)min_frames_count; (void)max_frames_count;
  struct adsp_clap_adapter *ad = adsp_ad(plugin);
  if (!ad || !(sample_rate >= 1.0 && sample_rate <= 384000.0)) return false;
  uint32_t sr = (uint32_t)(sample_rate + 0.5);
  adsp_clap_deactivate(plugin);
  struct adsp_active_ctx *ctx = (struct adsp_active_ctx *)calloc(1u, sizeof(*ctx));
  if (!ctx) return false;
  adsp_gate_init(&ctx->gate);
  (void)adsp_s_clap_voices_reset((uint8_t *)&ctx->voices, (int64_t)sizeof(ctx->voices));
  ctx->slab_bytes = ad->vt.slab_bytes(); ctx->max_frames = ad->vt.max_frames();
  ctx->ring_cap = ad->vt.ring_capacity(); ctx->channels_in = ad->vt.channels_in();
  ctx->channels_out = ad->vt.channels_out(); ctx->sample_rate = sr;
  if (ctx->channels_in > 32u || ctx->channels_out > 32u || ctx->max_frames == 0u) { free(ctx); return false; }
  if (!(ctx->slab = adsp_slab_alloc(ctx->slab_bytes, ad->vt.slab_align(), &ctx->slab_mlocked))) { free(ctx); return false; }
  if (ctx->channels_in > 0u) {
    ctx->in_scratch_mem = (float *)calloc((size_t)ctx->channels_in * (size_t)ctx->max_frames, sizeof(float));
    if (!adsp_s_clap_init_scratch((uint64_t *)ctx->in_ptrs, (int64_t)(uintptr_t)ctx->in_scratch_mem,
                                  (int64_t)ctx->channels_in, (int64_t)ctx->max_frames)) goto fail;
  }
  if (ctx->channels_out > 0u) {
    ctx->out_scratch_mem = (float *)calloc((size_t)ctx->channels_out * (size_t)ctx->max_frames, sizeof(float));
    if (!adsp_s_clap_init_scratch((uint64_t *)ctx->out_ptrs, (int64_t)(uintptr_t)ctx->out_scratch_mem,
                                  (int64_t)ctx->channels_out, (int64_t)ctx->max_frames)) goto fail;
  }
  if (ad->vt.init(ctx->slab, sr) != ADSP_OK || ad->vt.prefault(ctx->slab) != ADSP_OK) goto fail;
  (void)atomic_exchange_explicit(&ad->param_dirty_mask, 0ull, memory_order_acq_rel);
  adsp_replay_shadow_params(ad, ctx->slab);
  adsp_zero_voice_gates(ad, ctx->slab);
  adsp_gate_publish_ready(&ctx->gate);
  (void)adsp_gate_open(&ctx->gate);
  atomic_store_explicit(&ad->active_ctx, ctx, memory_order_release);
  return true;
fail:
  free(ctx->in_scratch_mem); free(ctx->out_scratch_mem);
  adsp_slab_free(ctx->slab, ctx->slab_bytes, ctx->slab_mlocked); free(ctx);
  return false;
}

static void adsp_clap_reset(const clap_plugin_t *plugin) {
  struct adsp_clap_adapter *ad = adsp_ad(plugin);
  struct adsp_active_ctx *ctx = ad ? atomic_load_explicit(&ad->active_ctx, memory_order_acquire) : NULL;
  int gap = 0;
  if (!ctx || !adsp_gate_is_ready(&ctx->gate) || adsp_gate_try_enter(&ctx->gate, &gap) != ADSP_GATE_ADMITTED) return;
  (void)ad->vt.init(ctx->slab, ctx->sample_rate);
  (void)adsp_s_clap_voices_reset((uint8_t *)&ctx->voices, (int64_t)sizeof(ctx->voices));
  (void)atomic_exchange_explicit(&ad->param_dirty_mask, 0ull, memory_order_acq_rel);
  adsp_zero_voice_gates(ad, ctx->slab);
  adsp_replay_shadow_params(ad, ctx->slab);
  adsp_gate_exit(&ctx->gate);
}

static clap_process_status adsp_clap_process(const clap_plugin_t *plugin, const clap_process_t *proc) {
  ADSP_RT_SCOPE_ENTER();
  struct adsp_clap_adapter *ad = adsp_ad(plugin);
  if (!ad || !proc) { ADSP_RT_SCOPE_LEAVE(); return CLAP_PROCESS_ERROR; }
  struct adsp_active_ctx *ctx = atomic_load_explicit(&ad->active_ctx, memory_order_acquire);
  if (ad->load_hook) ad->load_hook(ad->load_hook_user);
  int gap = 0;
  if (!ctx || !adsp_gate_is_ready(&ctx->gate) || adsp_gate_try_enter(&ctx->gate, &gap) != ADSP_GATE_ADMITTED) {
    ADSP_RT_SCOPE_LEAVE(); return CLAP_PROCESS_ERROR;
  }
  uint32_t frames = proc->frames_count;
  if (frames == 0u) { adsp_gate_exit(&ctx->gate); ADSP_RT_SCOPE_LEAVE(); return CLAP_PROCESS_CONTINUE; }

  const clap_audio_buffer_t *ab_in = (ctx->channels_in > 0u && proc->audio_inputs_count > 0u && proc->audio_inputs) ? &proc->audio_inputs[0] : NULL;
  clap_audio_buffer_t *ab_out = (ctx->channels_out > 0u && proc->audio_outputs_count > 0u && proc->audio_outputs) ? &proc->audio_outputs[0] : NULL;
  if ((ctx->channels_in > 0u && (!ab_in || !adsp_s_clap_validate_io_buf((const uint64_t *)ab_in->data32, (int64_t)ab_in->channel_count, (int64_t)ctx->channels_in))) ||
      (ctx->channels_out > 0u && (!ab_out || !adsp_s_clap_validate_io_buf((const uint64_t *)ab_out->data32, (int64_t)ab_out->channel_count, (int64_t)ctx->channels_out))))
    goto err_exit;

  uint64_t dirty_mask = atomic_exchange_explicit(&ad->param_dirty_mask, 0ull, memory_order_acquire);
  const clap_input_events_t *in_evs = proc->in_events;
  uint32_t in_count = (in_evs && in_evs->size && in_evs->get) ? in_evs->size(in_evs) : 0u;
  uint32_t prefix_n = in_count < ADSP_SHIM_MAX_EVENTS_PER_CALL ? in_count : ADSP_SHIM_MAX_EVENTS_PER_CALL;
  uint64_t prefix_done[4] = {0ull, 0ull, 0ull, 0ull};
  const struct adsp_plugin_desc *desc = ad->desc;
  uint32_t np = desc->param_count > ADSP_MAX_PARAMS ? ADSP_MAX_PARAMS : desc->param_count;

  for (uint32_t off = 0u; off < frames;) {
    uint32_t chunk = (frames - off) > ctx->max_frames ? ctx->max_frames : (frames - off), pos = 0u;
    if (ad->vt.position(ctx->slab, &pos) != ADSP_OK) goto err_exit;
    adsp_drain_pending_note_offs(ctx, &ad->vt, desc->note_map, pos);
    while (dirty_mask != 0ull) {
      uint32_t slot = (uint32_t)adsp_s_clap_ctz64((int64_t)dirty_mask);
      dirty_mask &= dirty_mask - 1ull;
      if (slot >= np) continue;
      const struct adsp_param_desc *pd = &desc->params[slot];
      int64_t cb = adsp_s_clap_clamp_bits((int64_t)atomic_load_explicit(&ad->pt.bits[slot], memory_order_acquire),
                                          (int64_t)adsp_f64_to_bits(pd->min_val),
                                          (int64_t)adsp_f64_to_bits(pd->max_val), (int64_t)adsp_f64_to_bits(pd->default_val));
      if (adsp_push_one_param(&ad->vt, ctx->slab, pd->id, (uint64_t)cb, pos) != ADSP_OK) {
        (void)atomic_fetch_or_explicit(&ad->param_dirty_mask, dirty_mask | (1ull << slot), memory_order_release);
        dirty_mask = 0ull; break;
      }
    }
    for (uint32_t ei = 0u; ei < prefix_n; ++ei) {
      if ((prefix_done[ei >> 6] & (1ull << (ei & 63u))) != 0ull) continue;
      const clap_event_header_t *hdr = in_evs->get(in_evs, ei);
      if (!hdr) { prefix_done[ei >> 6] |= (1ull << (ei & 63u)); continue; }
      uint32_t ev_t = hdr->time >= frames ? (frames - 1u) : hdr->time;
      if (ev_t < off + chunk) {
        adsp_apply_clap_event(ad, ctx, hdr, pos + (ev_t >= off ? (ev_t - off) : 0u));
        prefix_done[ei >> 6] |= (1ull << (ei & 63u));
      }
    }
    for (uint32_t c = 0u; c < ctx->channels_in; ++c) memcpy(ctx->in_ptrs[c], ab_in->data32[c] + off, (size_t)chunk * sizeof(float));
    if (ad->vt.process(ctx->slab, ctx->channels_in > 0u ? (const float *const *)ctx->in_ptrs : NULL,
                       ctx->channels_out > 0u ? ctx->out_ptrs : NULL, chunk) != ADSP_OK) goto err_exit;
    for (uint32_t c = 0u; c < ctx->channels_out; ++c) memcpy(ab_out->data32[c] + off, ctx->out_ptrs[c], (size_t)chunk * sizeof(float));
    off += chunk;
  }
  if (ab_out) ab_out->constant_mask = 0ull;

  if (in_count > ADSP_SHIM_MAX_EVENTS_PER_CALL && desc->note_map && desc->note_map->voice_count > 0u) {
    uint32_t lim = in_count < ADSP_SHIM_MAX_SUFFIX_SCAN ? in_count : ADSP_SHIM_MAX_SUFFIX_SCAN;
    for (uint32_t ei = ADSP_SHIM_MAX_EVENTS_PER_CALL; ei < lim; ++ei) {
      const clap_event_header_t *hdr = in_evs->get(in_evs, ei);
      if (!hdr || hdr->space_id != CLAP_CORE_EVENT_SPACE_ID || hdr->size < sizeof(clap_event_note_t)) continue;
      if (hdr->type == CLAP_EVENT_NOTE_OFF || hdr->type == CLAP_EVENT_NOTE_CHOKE) {
        clap_event_note_t ne;
        memcpy(&ne, hdr, sizeof(ne));
        (void)adsp_s_clap_suffix_note_off((uint8_t *)&ctx->voices, (int64_t)sizeof(ctx->voices),
                                          (int64_t)desc->note_map->voice_count, adsp_pack_kch(ne.key, ne.channel), (int64_t)ne.note_id);
      }
    }
    if (in_count > ADSP_SHIM_MAX_SUFFIX_SCAN) {
      uint64_t act = atomic_load_explicit(&ctx->voices.active_mask, memory_order_acquire);
      uint64_t pnd = atomic_load_explicit(&ctx->voices.pending_off_mask, memory_order_acquire);
      atomic_store_explicit(&ctx->voices.pending_off_mask, pnd | act, memory_order_release);
    }
  }
  adsp_gate_exit(&ctx->gate); ADSP_RT_SCOPE_LEAVE(); return CLAP_PROCESS_CONTINUE;
err_exit:
  adsp_gate_exit(&ctx->gate); ADSP_RT_SCOPE_LEAVE(); return CLAP_PROCESS_ERROR;
}

/* ---- CLAP Extensions (audio-ports, note-ports, params, state) ---- */

static uint32_t adsp_ap_count(const clap_plugin_t *p, bool is_in) {
  const struct adsp_clap_adapter *ad = adsp_ad(p);
  return (ad && (is_in ? ad->vt.channels_in() : ad->vt.channels_out()) > 0u) ? 1u : 0u;
}
static bool adsp_ap_get(const clap_plugin_t *p, uint32_t idx, bool is_in, clap_audio_port_info_t *info) {
  const struct adsp_clap_adapter *ad = adsp_ad(p);
  if (!ad || !info || idx != 0u) return false;
  uint32_t ci = ad->vt.channels_in(), co = ad->vt.channels_out(), ch = is_in ? ci : co;
  const char *pt = (ch == 1u) ? CLAP_PORT_MONO : ((ch == 2u) ? CLAP_PORT_STEREO : NULL);
  return adsp_s_clap_pack_audio_port((uint8_t *)info, (int64_t)sizeof(*info), (int64_t)ci, (int64_t)co, is_in ? 1 : 0, (int64_t)(uintptr_t)pt) != 0;
}
static const clap_plugin_audio_ports_t adsp_clap_ext_audio_ports = { adsp_ap_count, adsp_ap_get };

static uint32_t adsp_np_count(const clap_plugin_t *p, bool is_in) {
  const struct adsp_clap_adapter *ad = adsp_ad(p);
  return (ad && is_in && ad->desc && ad->desc->note_map && ad->desc->note_map->voice_count > 0u) ? 1u : 0u;
}
static bool adsp_np_get(const clap_plugin_t *p, uint32_t idx, bool is_in, clap_note_port_info_t *info) {
  return (info && idx == 0u && adsp_np_count(p, is_in) != 0u) && adsp_s_clap_pack_note_port((uint8_t *)info, (int64_t)sizeof(*info)) != 0;
}
static const clap_plugin_note_ports_t adsp_clap_ext_note_ports = { adsp_np_count, adsp_np_get };

static uint32_t adsp_pm_count(const clap_plugin_t *p) {
  const struct adsp_clap_adapter *ad = adsp_ad(p);
  return (ad && ad->desc) ? (ad->desc->param_count > ADSP_MAX_PARAMS ? ADSP_MAX_PARAMS : ad->desc->param_count) : 0u;
}
static bool adsp_pm_get_info(const clap_plugin_t *p, uint32_t idx, clap_param_info_t *info) {
  const struct adsp_clap_adapter *ad = adsp_ad(p);
  if (!ad || !info || !ad->desc || !ad->desc->params || idx >= adsp_pm_count(p)) return false;
  const struct adsp_param_desc *pd = &ad->desc->params[idx];
  return adsp_s_clap_pack_param_info((uint8_t *)info, (int64_t)sizeof(*info), (const uint8_t *)pd, (int64_t)sizeof(*pd), (const uint8_t *)pd->name, (int64_t)idx) != 0;
}
static bool adsp_pm_get_value(const clap_plugin_t *p, clap_id param_id, double *out_value) {
  struct adsp_clap_adapter *ad = adsp_ad(p);
  if (!ad || !out_value) return false;
  int64_t slot = adsp_s_clap_find_param_slot((const uint8_t *)&ad->pt, (int64_t)sizeof(ad->pt), (int64_t)param_id);
  if ((uint64_t)slot >= (uint64_t)adsp_pm_count(p)) return false;
  *out_value = adsp_bits_to_f64(atomic_load_explicit(&ad->pt.bits[(uint32_t)slot], memory_order_acquire));
  return true;
}
static bool adsp_pm_value_to_text(const clap_plugin_t *p, clap_id id, double v, char *buf, uint32_t cap) {
  (void)p; (void)id; if (!buf || cap == 0u) return false; snprintf(buf, cap, "%.6g", v); return true;
}
static bool adsp_pm_text_to_value(const clap_plugin_t *p, clap_id id, const char *txt, double *out) {
  (void)p; (void)id; if (!txt || !out) return false;
  char *end = NULL; double v = strtod(txt, &end);
  if (end == txt || !isfinite(v)) return false;
  *out = v; return true;
}
static void adsp_pm_flush(const clap_plugin_t *plugin, const clap_input_events_t *in, const clap_output_events_t *out) {
  (void)out;
  struct adsp_clap_adapter *ad = adsp_ad(plugin);
  if (!ad) return;
  const struct adsp_plugin_desc *desc = ad->desc;
  uint32_t np = adsp_pm_count(plugin);
  if (in && in->size && in->get) {
    uint32_t cnt = in->size(in);
    if (cnt > ADSP_SHIM_MAX_EVENTS_PER_CALL) cnt = ADSP_SHIM_MAX_EVENTS_PER_CALL;
    uint64_t dirty_add = 0ull;
    for (uint32_t i = 0u; i < cnt; ++i) {
      const clap_event_header_t *hdr = in->get(in, i);
      if (!hdr || hdr->space_id != CLAP_CORE_EVENT_SPACE_ID || hdr->type != CLAP_EVENT_PARAM_VALUE || hdr->size < sizeof(clap_event_param_value_t)) continue;
      clap_event_param_value_t pe;
      memcpy(&pe, hdr, sizeof(pe));
      int64_t slot = adsp_s_clap_find_param_slot((const uint8_t *)&ad->pt, (int64_t)sizeof(ad->pt), (int64_t)pe.param_id);
      if ((uint64_t)slot < (uint64_t)np) {
        (void)adsp_s_clap_param_store_slot((const uint8_t *)desc->params, adsp_params_bytes(desc), (uint8_t *)&ad->pt,
                                           (int64_t)sizeof(ad->pt), slot, (int64_t)adsp_f64_to_bits(pe.value));
        dirty_add |= (1ull << (uint32_t)slot);
      }
    }
    if (dirty_add != 0ull) (void)atomic_fetch_or_explicit(&ad->param_dirty_mask, dirty_add, memory_order_release);
  }
  struct adsp_active_ctx *ctx = atomic_load_explicit(&ad->active_ctx, memory_order_acquire);
  int gap = 0;
  if (!ctx || !adsp_gate_is_ready(&ctx->gate) || adsp_gate_try_enter(&ctx->gate, &gap) != ADSP_GATE_ADMITTED) return;
  for (uint64_t dirty = atomic_exchange_explicit(&ad->param_dirty_mask, 0ull, memory_order_acquire); dirty != 0ull;) {
    uint32_t slot = (uint32_t)adsp_s_clap_ctz64((int64_t)dirty);
    dirty &= dirty - 1ull;
    if (slot < np)
      (void)ad->vt.param_set(ctx->slab, desc->params[slot].id, adsp_bits_to_f64(atomic_load_explicit(&ad->pt.bits[slot], memory_order_acquire)));
  }
  adsp_gate_exit(&ctx->gate);
}
static const clap_plugin_params_t adsp_clap_ext_params = {
  adsp_pm_count, adsp_pm_get_info, adsp_pm_get_value, adsp_pm_value_to_text, adsp_pm_text_to_value, adsp_pm_flush
};

static bool adsp_stream_io(const clap_ostream_t *os, const clap_istream_t *is, uint8_t *p, uint64_t sz) {
  for (uint64_t off = 0u; off < sz;) {
    int64_t n = os ? os->write(os, p + off, sz - off) : is->read(is, p + off, sz - off);
    if (n <= 0 || (uint64_t)n > sz - off) return false;
    off += (uint64_t)n;
  }
  return true;
}
static bool adsp_st_save(const clap_plugin_t *plugin, const clap_ostream_t *stream) {
  struct adsp_clap_adapter *ad = adsp_ad(plugin);
  if (!ad || !stream || !stream->write) return false;
  uint8_t buf[12u + ADSP_MAX_PARAMS * 12u];
  uint32_t ver = ad->desc->state_version, cnt = adsp_pm_count(plugin);
  memcpy(buf + 4, &ver, 4u); memcpy(buf + 8, &cnt, 4u);
  int64_t total = adsp_s_clap_state_pack(buf, (int64_t)sizeof(buf), (const uint8_t *)ad->desc->params,
                                         adsp_params_bytes(ad->desc), (const uint8_t *)&ad->pt, (int64_t)sizeof(ad->pt));
  return total > 0 && adsp_stream_io(stream, NULL, buf, (uint64_t)total);
}
static bool adsp_st_load(const clap_plugin_t *plugin, const clap_istream_t *stream) {
  struct adsp_clap_adapter *ad = adsp_ad(plugin);
  if (!ad || !stream || !stream->read) return false;
  uint32_t hdr[3] = { 0u, 0u, 0u };
  if (!adsp_stream_io(NULL, stream, (uint8_t *)hdr, sizeof(hdr)) ||
      !adsp_s_clap_state_hdr_ok((int64_t)hdr[0], (int64_t)hdr[1], (int64_t)hdr[2], (int64_t)ad->desc->state_version))
    return false;
  uint8_t payload[ADSP_MAX_PARAMS * 12u];
  uint64_t plen = (uint64_t)hdr[2] * 12u;
  if (plen > 0u && !adsp_stream_io(NULL, stream, payload, plen)) return false;
  uint64_t dirty = (uint64_t)adsp_s_clap_state_apply(payload, (int64_t)plen, (const uint8_t *)ad->desc->params,
                                                     adsp_params_bytes(ad->desc), (uint8_t *)&ad->pt, (int64_t)sizeof(ad->pt));
  if (dirty != 0ull) (void)atomic_fetch_or_explicit(&ad->param_dirty_mask, dirty, memory_order_release);
  return true;
}
static const clap_plugin_state_t adsp_clap_ext_state = { adsp_st_save, adsp_st_load };

static const void *adsp_clap_get_extension(const clap_plugin_t *plugin, const char *id) {
  (void)plugin;
  if (!id) return NULL;
  if (strcmp(id, CLAP_EXT_AUDIO_PORTS) == 0) return &adsp_clap_ext_audio_ports;
  if (strcmp(id, CLAP_EXT_NOTE_PORTS) == 0) return &adsp_clap_ext_note_ports;
  if (strcmp(id, CLAP_EXT_PARAMS) == 0) return &adsp_clap_ext_params;
  if (strcmp(id, CLAP_EXT_STATE) == 0) return &adsp_clap_ext_state;
  return NULL;
}

/* ---- Public Constructors & Helpers ---- */

const clap_plugin_t *adsp_clap_plugin_create(const struct adsp_kernel_vtable *vt, const struct adsp_plugin_desc *desc,
                                             const clap_plugin_descriptor_t *clap_desc, const clap_host_t *host,
                                             uint64_t quiesce_timeout_ns) {
  if (!vt || !desc || !clap_desc || desc->abi_version != ADSP_ABI_VERSION_V1 ||
      desc->param_count > ADSP_MAX_PARAMS || (desc->param_count > 0u && !desc->params) ||
      !adsp_s_clap_validate_create((int64_t)desc->abi_version, (int64_t)desc->param_count, desc->params ? 1 : 0,
                                   desc->note_map ? 1 : 0, desc->note_map ? (int64_t)desc->note_map->voice_count : 0) ||
      !adsp_validate_kernel_vtable(vt, ADSP_DEFAULT_H_MAX))
    return NULL;
  struct adsp_clap_adapter *ad = (struct adsp_clap_adapter *)calloc(1u, sizeof(*ad));
  if (!ad) return NULL;
  ad->vt = *vt; ad->desc = desc; ad->host = host;
  ad->quiesce_timeout_ns = quiesce_timeout_ns > 0u ? quiesce_timeout_ns : 500000000ull;
  atomic_store_explicit(&ad->active_ctx, NULL, memory_order_relaxed);
  atomic_store_explicit(&ad->param_dirty_mask, 0ull, memory_order_relaxed);
  (void)adsp_s_clap_param_lut_build((const uint8_t *)desc->params, adsp_params_bytes(desc), (uint8_t *)&ad->pt, (int64_t)sizeof(ad->pt));
  ad->plugin = (clap_plugin_t){
    clap_desc, ad, adsp_clap_init, adsp_clap_destroy, adsp_clap_activate, adsp_clap_deactivate,
    adsp_clap_start_processing, adsp_clap_stop_processing, adsp_clap_reset, adsp_clap_process,
    adsp_clap_get_extension, adsp_clap_on_main_thread
  };
  return &ad->plugin;
}

int adsp_clap_set_param_offthread(const clap_plugin_t *plugin, uint32_t param_id, double value) {
  struct adsp_clap_adapter *ad = adsp_ad(plugin);
  if (!ad) return 0;
  int64_t slot = adsp_s_clap_find_param_slot((const uint8_t *)&ad->pt, (int64_t)sizeof(ad->pt), (int64_t)param_id);
  if ((uint64_t)slot >= (uint64_t)ad->desc->param_count) return 0;
  (void)adsp_s_clap_param_store_slot((const uint8_t *)ad->desc->params, adsp_params_bytes(ad->desc), (uint8_t *)&ad->pt,
                                     (int64_t)sizeof(ad->pt), slot, (int64_t)adsp_f64_to_bits(value));
  (void)atomic_fetch_or_explicit(&ad->param_dirty_mask, 1ull << (uint32_t)slot, memory_order_release);
  return 1;
}

uint64_t adsp_clap_get_pending_note_off_mask(const clap_plugin_t *plugin) {
  struct adsp_clap_adapter *ad = adsp_ad(plugin);
  struct adsp_active_ctx *ctx = ad ? atomic_load_explicit(&ad->active_ctx, memory_order_acquire) : NULL;
  return ctx ? atomic_load_explicit(&ctx->voices.pending_off_mask, memory_order_acquire) : 0ull;
}

uint64_t adsp_clap_get_active_voice_mask(const clap_plugin_t *plugin) {
  struct adsp_clap_adapter *ad = adsp_ad(plugin);
  struct adsp_active_ctx *ctx = ad ? atomic_load_explicit(&ad->active_ctx, memory_order_acquire) : NULL;
  return ctx ? atomic_load_explicit(&ctx->voices.active_mask, memory_order_acquire) : 0ull;
}

void adsp_clap_set_load_hook(const clap_plugin_t *plugin, adsp_clap_load_hook_fn hook, void *user) {
  struct adsp_clap_adapter *ad = adsp_ad(plugin);
  if (ad) { ad->load_hook = hook; ad->load_hook_user = user; }
}
