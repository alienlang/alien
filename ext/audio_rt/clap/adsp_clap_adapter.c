/* MIT CLAP v1.2 plugin adapter. */
#if defined(_WIN32) && !defined(ADSP_USE_WIN64_COFF_OBJ)
#define ADSP_WIN32_INLINE_LEAVES 1
#endif
#include "adsp_clap_adapter.h"
#if !defined(_WIN32) || defined(ADSP_USE_WIN64_COFF_OBJ)
#include <adsp_native_leaf_s.h>
#include <adsp_plugin_leaf_s.h>
#include <adsp_clap_leaf_s.h>
#endif
#if defined(__BYTE_ORDER__) && defined(__ORDER_LITTLE_ENDIAN__) && __BYTE_ORDER__ != __ORDER_LITTLE_ENDIAN__
#error "adsp_clap_adapter requires a little-endian target"
#endif
#include <stdatomic.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
struct adsp_clap_voices {
  _Atomic uint64_t active_mask;
  _Atomic uint64_t pending_off_mask;
  uint64_t age_counter;
  uint64_t age[ADSP_MAX_VOICES];
  int32_t note_id[ADSP_MAX_VOICES];
  int16_t key[ADSP_MAX_VOICES];
  int16_t ch[ADSP_MAX_VOICES];
};
struct adsp_active_ctx {
  struct adsp_gate gate;
  void *slab;
  uint32_t slab_bytes, sample_rate, max_frames, ring_cap, channels_in, channels_out;
  int slab_mlocked;
  float *in_scratch_mem, *out_scratch_mem, *in_ptrs[32], *out_ptrs[32];
  struct adsp_clap_voices voices;
  struct adsp_active_ctx *retired_next;
};
struct adsp_param_table {
  _Atomic uint64_t bits[ADSP_MAX_PARAMS];
  uint64_t lut[128];
};
struct adsp_clap_adapter {
  clap_plugin_t plugin;
  struct adsp_kernel_vtable vt;
  const struct adsp_plugin_desc *desc;
  uint64_t quiesce_timeout_ns;
  _Atomic(struct adsp_active_ctx *) active_ctx;
  struct adsp_active_ctx *retired_list;
  struct adsp_param_table pt;
  uint32_t np;         /* Parameters, at most ADSP_MAX_PARAMS. */
  int64_t params_len;  /* Bytes of desc->params the leaves may read. */
  _Atomic uint64_t param_dirty_mask;
  adsp_clap_load_hook_fn load_hook;
  void *load_hook_user;
};

/* Layouts and constants the leaves read by offset or bake in. */
#if !defined(_WIN32) || defined(ADSP_USE_WIN64_COFF_OBJ)
#define PIN(c, a, n) ((c) == (a) && (a) == (n))
#else
#define PIN(c, a, n) ((c) == (n))
#endif
#define ABI_(check, ...) check(__VA_ARGS__)
#define ABI(check, ...) ABI_(check, RECORD, __VA_ARGS__)
#define ABI_SIZE(c, a, n) PIN(sizeof(c), a##_SIZEOF, n)
#define ABI_OFFSET(c, a, f, g, n) && PIN(offsetof(c, f), a##_OFF_##g, n)
#define ABI_TYPE(c, a, f, t) && _Generic(((c *)0)->f, t: 1, default: 0)
#define F(f, n) ABI(ABI_OFFSET, f, f, n)
#define RENAMED(f, g, n) ABI(ABI_OFFSET, f, g, n)
#define TYPE(f, t) ABI(ABI_TYPE, f, t)
#define LAYOUT(n, ...) _Static_assert(ABI(ABI_SIZE, n) __VA_ARGS__, "CLAP layout mismatch");
#define RECORD struct adsp_param_table, adspparamtable
LAYOUT(1536, F(bits, 0) F(lut, 512) && _Alignof(struct adsp_param_table) == 8)
#undef RECORD
#define RECORD struct adsp_clap_voices, adspclapvoices
LAYOUT(1048, F(active_mask, 0) F(pending_off_mask, 8) F(age_counter, 16) F(age, 24) F(note_id, 536) F(key, 792) F(ch, 920)
  TYPE(age_counter, uint64_t) TYPE(key[0], int16_t) TYPE(ch[0], int16_t) TYPE(note_id[0], int32_t)
  TYPE(age[0], uint64_t) && _Alignof(struct adsp_clap_voices) == 8)
#undef RECORD
#define RECORD struct adsp_param_desc, adspparamdesc
LAYOUT(40, F(id, 0) F(name, 8) RENAMED(min_val, min_bits, 16) RENAMED(max_val, max_bits, 24)
  RENAMED(default_val, default_bits, 32) TYPE(id, uint32_t) TYPE(min_val, double) TYPE(max_val, double) TYPE(default_val, double))
#undef RECORD
#define RECORD struct adsp_note_map, adspnotemap
LAYOUT(28, F(voice_count, 0) F(base_param_id, 4) F(param_stride, 8) F(gate_off, 12) F(freq_off, 16) F(vel_off, 20)
  F(pitch_unit, 24) TYPE(voice_count, uint32_t) TYPE(base_param_id, uint32_t) TYPE(param_stride, uint32_t)
  TYPE(gate_off, uint32_t) TYPE(freq_off, uint32_t) TYPE(vel_off, uint32_t))
#undef RECORD
#define RECORD struct adsp_event, adspevent
LAYOUT(24, F(kind, 0) F(flags, 2) F(target, 4) F(when, 8) F(group, 12) RENAMED(value, value_bits, 16) TYPE(kind, uint16_t)
  TYPE(target, uint32_t) TYPE(when, uint32_t) TYPE(value, double))
#undef RECORD
#define RECORD struct clap_audio_port_info, clapaudioportinfo
LAYOUT(288, F(id, 0) F(name, 4) F(flags, 260) F(channel_count, 264) F(port_type, 272) F(in_place_pair, 280))
#undef RECORD
#define RECORD struct clap_note_port_info, clapnoteportinfo
LAYOUT(268, F(id, 0) F(supported_dialects, 4) F(preferred_dialect, 8) F(name, 12))
#undef RECORD
#define RECORD struct clap_param_info, clapparaminfo
LAYOUT(1320, F(id, 0) F(flags, 4) F(cookie, 8) F(name, 16) F(module, 272) RENAMED(min_value, min_bits, 1296)
  RENAMED(max_value, max_bits, 1304) RENAMED(default_value, default_bits, 1312) TYPE(flags, uint32_t) TYPE(min_value, double))
#undef RECORD
/* Serialized state uses three u32 words and packed 4+8 byte entries. */
#define RECORD struct { uint32_t magic; uint32_t version; uint32_t count; }, clapstateheader
LAYOUT(12, F(magic, 0) F(version, 4) F(count, 8))
#undef RECORD
#define RECORD struct { uint8_t id[4]; uint8_t value_bits[8]; }, clapstateparam
LAYOUT(12, F(id, 0) F(value_bits, 4))
#undef RECORD
_Static_assert(ATOMIC_LLONG_LOCK_FREE == 2 && ATOMIC_LONG_LOCK_FREE == 2 && sizeof(float) == 4 && sizeof(void *) == 8 &&
    sizeof(size_t) == 8 && sizeof(uintptr_t) == 8 && sizeof(_Atomic uint64_t) == 8 && _Alignof(_Atomic uint64_t) == 8, "64-bit audio ABI required");
#define CL_F(T, f, n) (offsetof(struct T, f) == (n))
_Static_assert(sizeof(clap_event_header_t) == 16 && CL_F(clap_event_header, space_id, 8) &&
    CL_F(clap_event_header, type, 10) && sizeof(clap_event_note_t) == 40 && CL_F(clap_event_note, note_id, 16) &&
    CL_F(clap_event_note, channel, 22) && CL_F(clap_event_note, key, 24) && CL_F(clap_event_note, velocity, 32) &&
    sizeof(clap_event_param_value_t) == 56 && CL_F(clap_event_param_value, param_id, 16) &&
    CL_F(clap_event_param_value, value, 48) && ADSP_MAX_PARAMS == 64u && ADSP_MAX_VOICES == 64u && ADSP_PARAM_NONE == 0xFFFFFFFFu &&
    ADSP_EV_PARAM == 1u && ADSP_EV_FLAG_SINGLE == 0u && ADSP_ABI_VERSION_V1 == 1u && ADSP_OK == 0 && ADSP_ERR_ARG == -2 &&
    ADSP_SHIM_MAX_EVENTS_PER_CALL == 256u && ADSP_SHIM_MAX_SUFFIX_SCAN == 2048u && ADSP_SHIM_NOTE_OFF_DRAIN_CAP == 16u &&
    ADSP_PITCH_DT_NORM == 1u && CLAP_AUDIO_PORT_IS_MAIN == 1u && CLAP_NOTE_DIALECT_CLAP == 1u && CLAP_PARAM_IS_STEPPED == 1u &&
    CLAP_PARAM_IS_AUTOMATABLE == 32u && CLAP_INVALID_ID == 0xFFFFFFFFu, "CLAP layout mismatch");
#undef CL_F
#define ADSP_SLICE(x) (uint8_t *)(x), (int64_t)sizeof(x)
#define ADSP_OBJ(x) (uint8_t *)&(x), (int64_t)sizeof(x)
#define ADSP_PTR(x) (uint8_t *)(x), (int64_t)sizeof(*(x))
#define ADSP_RO(x) (const uint8_t *)(x), (int64_t)sizeof(*(x))
#define ADSP_PARAMS(ad) (const uint8_t *)(ad)->desc->params, (ad)->params_len

static inline struct adsp_clap_adapter *adsp_ad(const clap_plugin_t *p) { return p ? (struct adsp_clap_adapter *)p->plugin_data : NULL; }
static inline uint64_t adsp_f64_to_bits(double v) { uint64_t b = 0u; memcpy(&b, &v, 8u); return b; }
static inline double adsp_bits_to_f64(uint64_t b) { double v = 0.0; memcpy(&v, &b, 8u); return v; }
static inline uint32_t adsp_cap(uint32_t n, uint32_t cap) { return (uint32_t)adsp_s_clap_cap_u32(n, cap); }
static inline int32_t adsp_push_one_param(const struct adsp_kernel_vtable *vt, void *slab, uint32_t pid, uint64_t val_bits, uint32_t when) {
  struct adsp_event ev; (void)adsp_s_clap_fill_param_ev(ADSP_OBJ(ev), 0, pid, when, val_bits);
  return vt->ring_push_n(slab, &ev, 1u);
}
static inline uint64_t adsp_ld64(const _Atomic uint64_t *p) { return atomic_load_explicit(p, memory_order_acquire); }
static inline struct adsp_active_ctx *adsp_active(struct adsp_clap_adapter *ad) { return ad ? atomic_load_explicit(&ad->active_ctx, memory_order_acquire) : NULL; }
static inline uint64_t adsp_take_dirty(struct adsp_clap_adapter *ad, memory_order o) { return atomic_exchange_explicit(&ad->param_dirty_mask, 0ull, o); }
static inline void adsp_dirty_or(struct adsp_clap_adapter *ad, uint64_t m) { (void)atomic_fetch_or_explicit(&ad->param_dirty_mask, m, memory_order_release); }
static inline int adsp_entered(struct adsp_active_ctx *ctx) {
  int gap = 0; return ctx && adsp_gate_is_ready(&ctx->gate) && adsp_gate_try_enter(&ctx->gate, &gap) == ADSP_GATE_ADMITTED;
}
static inline int64_t adsp_decode_ev(const clap_event_header_t *h, int64_t *f) { return h ? adsp_s_plg_clap_ev_decode((const uint8_t *)h, h->size, (uint8_t *)f, 32) : 0; }

/* Clamp and store one parameter by id: its slot, or -1 for an unknown id. `bits` returns the stored value. */
static int64_t adsp_store_param(struct adsp_clap_adapter *ad, int64_t id, int64_t *bits) {
  int64_t slot = adsp_s_clap_find_param_slot(ADSP_OBJ(ad->pt), id);
  if ((uint64_t)slot >= ad->np) return -1;
  *bits = adsp_s_clap_param_store_slot(ADSP_PARAMS(ad), ADSP_OBJ(ad->pt), slot, *bits);
  return slot;
}

/* Push note-offs, expression volume or pending note-offs for `todo`. The leaf picks each group and settles the masks. */
enum { ADSP_PUSH_OFF, ADSP_PUSH_VOLUME, ADSP_PUSH_DRAIN };
static void adsp_push_voices(struct adsp_clap_adapter *ad, struct adsp_active_ctx *ctx, uint64_t mode, uint64_t todo, int64_t val, uint32_t when) {
  const struct adsp_note_map *nm = ad->desc->note_map; struct adsp_event ev[4]; int32_t rc = ADSP_OK;
  uint64_t st[6] = { mode, todo, 0u, 0u, 0u, ctx->ring_cap }, group;
  while ((group = (uint64_t)adsp_s_clap_voice_step(ADSP_SLICE(st), ADSP_OBJ(ctx->voices), nm->voice_count, rc)) != 0u) {
    uint64_t meta[3] = { group, mode == ADSP_PUSH_VOLUME, (uint64_t)val };
    int64_t n = adsp_s_clap_note_mask_evs(ADSP_RO(nm), ADSP_SLICE(ev), meta, when);
    rc = ad->vt.ring_push_n(ctx->slab, ev, (uint32_t)n);
  }
}
static void adsp_zero_voice_gates(struct adsp_clap_adapter *ad, void *slab) {
  const struct adsp_note_map *nm = ad->desc->note_map; int64_t id;
  for (int64_t v = 0; nm && (id = adsp_s_clap_gate_id(ADSP_RO(nm), v)) >= 0; ++v) (void)ad->vt.param_set(slab, (uint32_t)id, 0.0);
}
static void adsp_apply_shadow(struct adsp_clap_adapter *ad, void *slab, uint64_t dirty) {
  for (int64_t slot; (slot = adsp_s_clap_slot_next((int64_t)dirty, ad->np)) >= 0; dirty &= dirty - 1u)
    (void)ad->vt.param_set(slab, ad->desc->params[slot].id, adsp_bits_to_f64(adsp_ld64(&ad->pt.bits[slot])));
}
static void adsp_apply_clap_event(struct adsp_clap_adapter *ad, struct adsp_active_ctx *ctx, const clap_event_header_t *hdr, uint32_t when) {
  int64_t f[4]; int64_t kind = adsp_decode_ev(hdr, f); const struct adsp_note_map *nm = ad->desc->note_map;
  if (kind == 1) {
    if (adsp_store_param(ad, f[0], &f[2]) >= 0) (void)adsp_push_one_param(&ad->vt, ctx->slab, (uint32_t)f[0], (uint64_t)f[2], when);
    return;
  }
  int64_t act = adsp_s_clap_ev_action(kind, (const uint8_t *)nm, nm ? sizeof(*nm) : 0);
  if (act == 2) {
    uint32_t v = (uint32_t)adsp_s_clap_alloc_voice(ADSP_OBJ(ctx->voices), nm->voice_count);
    double hz = adsp_bits_to_f64((uint64_t)adsp_s_clap_midi_hz_bits(f[3]));
    double pitch = adsp_s_plg_midi_pitch(hz, ctx->sample_rate, nm->pitch_unit == ADSP_PITCH_DT_NORM);
    uint64_t vals[2] = { adsp_f64_to_bits(pitch), (uint64_t)f[2] }; struct adsp_event batch[4];
    int64_t cnt = adsp_s_clap_note_on_evs(ADSP_RO(nm), ADSP_SLICE(batch), vals, (int64_t)((uint64_t)v | ((uint64_t)when << 32)));
    if (cnt > 0 && ad->vt.ring_push_n(ctx->slab, batch, (uint32_t)cnt) == ADSP_OK)
      (void)adsp_s_clap_voice_commit_on(ADSP_OBJ(ctx->voices), v, f[0], f[1]);
  } else if (act >= 3) {
    uint64_t matched = (uint64_t)adsp_s_clap_match_note(ADSP_OBJ(ctx->voices), nm->voice_count, f[0], f[1]);
    adsp_push_voices(ad, ctx, act == 4 ? ADSP_PUSH_VOLUME : ADSP_PUSH_OFF, matched, f[2], when);
  }
}
static bool adsp_clap_ready(const clap_plugin_t *p) { (void)p; return true; }
static void adsp_clap_noop(const clap_plugin_t *p) { (void)p; }

static void adsp_ctx_release(struct adsp_active_ctx *ctx) {
  adsp_slab_free(ctx->slab, ctx->slab_bytes, ctx->slab_mlocked); ctx->slab = NULL;
  free(ctx->in_scratch_mem); ctx->in_scratch_mem = NULL; free(ctx->out_scratch_mem); ctx->out_scratch_mem = NULL;
}

static void adsp_clap_deactivate(const clap_plugin_t *plugin) {
  struct adsp_clap_adapter *ad = adsp_ad(plugin);
  struct adsp_active_ctx *ctx = ad ? atomic_exchange_explicit(&ad->active_ctx, NULL, memory_order_acq_rel) : NULL;
  if (!ctx) return;
  if (adsp_gate_close_and_wait(&ctx->gate, ad->quiesce_timeout_ns) == 1) adsp_ctx_release(ctx);
  ctx->retired_next = ad->retired_list; ad->retired_list = ctx;
}
static void adsp_clap_destroy(const clap_plugin_t *plugin) {
  struct adsp_clap_adapter *ad = adsp_ad(plugin); if (!ad) return; adsp_clap_deactivate(plugin);
  for (struct adsp_active_ctx **link = &ad->retired_list, *r; (r = *link) != NULL;) {
    /* No wait, but an acquire that pairs with the callback's exit. A clean stop has freed the buffers before. */
    if (!adsp_gate_close_and_wait(&r->gate, 0u)) { link = &r->retired_next; continue; }
    *link = r->retired_next; adsp_ctx_release(r); free(r);
  }
  /* A callback that outlived its stop still uses its context, slab and scratch, and this adapter. Leak them on purpose, at
   * most one context per timed-out stop: a free would be a use-after-free, and more waiting could hang the host. */
  if (!ad->retired_list) free(ad);
}
static int adsp_alloc_scratch(float **mem, float **ptrs, uint32_t ch, uint32_t max_frames) {
  if (ch == 0u) return 1;
  *mem = (float *)calloc((size_t)adsp_s_clap_scratch_floats(ch, max_frames), sizeof(float));
  return adsp_s_clap_init_scratch((uint64_t *)ptrs, (int64_t)(uintptr_t)*mem, ch, max_frames) != 0;
}

static bool adsp_clap_activate(const clap_plugin_t *plugin, double sample_rate, uint32_t min_frames_count, uint32_t max_frames_count) {
  (void)min_frames_count; (void)max_frames_count; struct adsp_clap_adapter *ad = adsp_ad(plugin);
  uint32_t sr = (uint32_t)adsp_s_plg_clap_sr(sample_rate);
  if (!ad || sr == 0u) return false;
  adsp_clap_deactivate(plugin);
  struct adsp_active_ctx *ctx = (struct adsp_active_ctx *)calloc(1u, sizeof(*ctx));
  if (!ctx) return false;
  adsp_gate_init(&ctx->gate); (void)adsp_s_clap_voices_reset(ADSP_OBJ(ctx->voices));
  ctx->slab_bytes = ad->vt.slab_bytes(); ctx->max_frames = ad->vt.max_frames();
  ctx->ring_cap = ad->vt.ring_capacity(); ctx->channels_in = ad->vt.channels_in();
  ctx->channels_out = ad->vt.channels_out(); ctx->sample_rate = sr;
  if (!adsp_s_clap_activate_ok(ctx->channels_in, ctx->channels_out, ctx->max_frames) ||
      !(ctx->slab = adsp_slab_alloc(ctx->slab_bytes, ad->vt.slab_align(), &ctx->slab_mlocked)) ||
      !adsp_alloc_scratch(&ctx->in_scratch_mem, ctx->in_ptrs, ctx->channels_in, ctx->max_frames) ||
      !adsp_alloc_scratch(&ctx->out_scratch_mem, ctx->out_ptrs, ctx->channels_out, ctx->max_frames) ||
      ad->vt.init(ctx->slab, sr) != ADSP_OK || ad->vt.prefault(ctx->slab) != ADSP_OK) {
    adsp_ctx_release(ctx); free(ctx); return false;
  }
  (void)adsp_take_dirty(ad, memory_order_acq_rel);
  adsp_apply_shadow(ad, ctx->slab, ~0ull); adsp_zero_voice_gates(ad, ctx->slab);
  adsp_gate_publish_ready(&ctx->gate); (void)adsp_gate_open(&ctx->gate);
  atomic_store_explicit(&ad->active_ctx, ctx, memory_order_release);
  return true;
}
static void adsp_clap_reset(const clap_plugin_t *plugin) {
  struct adsp_clap_adapter *ad = adsp_ad(plugin);
  struct adsp_active_ctx *ctx = adsp_active(ad);
  if (!adsp_entered(ctx)) return;
  (void)ad->vt.init(ctx->slab, ctx->sample_rate);
  (void)adsp_s_clap_voices_reset(ADSP_OBJ(ctx->voices));
  (void)adsp_take_dirty(ad, memory_order_acq_rel);
  adsp_zero_voice_gates(ad, ctx->slab); adsp_apply_shadow(ad, ctx->slab, ~0ull); adsp_gate_exit(&ctx->gate);
}
static int adsp_io_ok(uint32_t ch, const clap_audio_buffer_t *ab) {
  return ch == 0u || (ab && adsp_s_clap_validate_io_buf((const uint64_t *)ab->data32, ab->channel_count, ch));
}

static clap_process_status adsp_render(struct adsp_clap_adapter *ad, struct adsp_active_ctx *ctx, const clap_process_t *proc) {
  uint32_t frames = proc->frames_count; if (frames == 0u) return CLAP_PROCESS_CONTINUE;
  const clap_audio_buffer_t *ab_in = (ctx->channels_in && proc->audio_inputs_count && proc->audio_inputs) ? &proc->audio_inputs[0] : NULL;
  clap_audio_buffer_t *ab_out = (ctx->channels_out && proc->audio_outputs_count && proc->audio_outputs) ? &proc->audio_outputs[0] : NULL;
  if (!adsp_io_ok(ctx->channels_in, ab_in) || !adsp_io_ok(ctx->channels_out, ab_out)) return CLAP_PROCESS_ERROR;

  uint64_t dirty_mask = adsp_take_dirty(ad, memory_order_acquire);
  const clap_input_events_t *in_evs = proc->in_events; const struct adsp_note_map *nm = ad->desc->note_map;
  uint32_t in_count = (in_evs && in_evs->size && in_evs->get) ? in_evs->size(in_evs) : 0u;
  uint32_t prefix_n = adsp_cap(in_count, ADSP_SHIM_MAX_EVENTS_PER_CALL);
  uint32_t times[ADSP_SHIM_MAX_EVENTS_PER_CALL]; uint64_t queue[ADSP_SHIM_MAX_EVENTS_PER_CALL];
  int64_t due = -1;
  for (uint32_t off = 0u; off < frames;) {
    uint32_t chunk = adsp_cap(frames - off, ctx->max_frames), pos = 0u;
    if (ad->vt.position(ctx->slab, &pos) != ADSP_OK) return CLAP_PROCESS_ERROR;
    uint64_t pending = nm ? adsp_ld64(&ctx->voices.pending_off_mask) : 0ull;
    if (pending) adsp_push_voices(ad, ctx, ADSP_PUSH_DRAIN, pending, 0, pos); /* Before ordinary events. */
    for (int64_t slot; dirty_mask && (slot = adsp_s_clap_slot_next((int64_t)dirty_mask, ad->np)) >= 0; dirty_mask &= dirty_mask - 1u) {
      const struct adsp_param_desc *pd = &ad->desc->params[slot];
      int64_t cb = adsp_s_clap_clamp_bits((int64_t)adsp_ld64(&ad->pt.bits[slot]), (int64_t)adsp_f64_to_bits(pd->min_val),
                                          (int64_t)adsp_f64_to_bits(pd->max_val), (int64_t)adsp_f64_to_bits(pd->default_val));
      if (adsp_push_one_param(&ad->vt, ctx->slab, pd->id, (uint64_t)cb, pos) != ADSP_OK) {
        adsp_dirty_or(ad, dirty_mask); /* This slot and every one after it. */
        dirty_mask = 0ull; break;
      }
    }
    if (off == 0u) {
      for (uint32_t ei = 0; ei < prefix_n; ++ei) {
        const clap_event_header_t *hdr = in_evs->get(in_evs, ei);
        int64_t ev = adsp_s_clap_first_event(hdr ? (int64_t)hdr->time : -1, frames, chunk);
        if (chunk < frames) times[ei] = (uint32_t)ev;
        if ((ev >> 32) == 1) adsp_apply_clap_event(ad, ctx, hdr, pos + (uint32_t)ev);
      }
    } else if (prefix_n) {
      due = adsp_s_clap_chunk_due(ADSP_SLICE(times), ADSP_SLICE(queue), prefix_n, ctx->max_frames, due, off + chunk);
      for (uint32_t j = (uint16_t)due; j < (uint16_t)(due >> 16); ++j) {
        uint32_t ei = (uint8_t)queue[j];
        const clap_event_header_t *hdr = in_evs->get(in_evs, ei);
        if (hdr) adsp_apply_clap_event(ad, ctx, hdr, pos + (times[ei] - off));
      }
    }
    for (uint32_t c = 0u; c < ctx->channels_in; ++c) memcpy(ctx->in_ptrs[c], ab_in->data32[c] + off, (size_t)chunk * sizeof(float));
    if (ad->vt.process(ctx->slab, ctx->channels_in ? (const float *const *)ctx->in_ptrs : NULL,
                       ctx->channels_out ? ctx->out_ptrs : NULL, chunk) != ADSP_OK) return CLAP_PROCESS_ERROR;
    for (uint32_t c = 0u; c < ctx->channels_out; ++c) memcpy(ab_out->data32[c] + off, ctx->out_ptrs[c], (size_t)chunk * sizeof(float));
    off += chunk;
  }
  if (ab_out) ab_out->constant_mask = 0ull;
  int64_t suffix = adsp_s_clap_suffix_plan(in_count, (const uint8_t *)nm, nm ? sizeof(*nm) : 0);
  for (uint32_t ei = ADSP_SHIM_MAX_EVENTS_PER_CALL; ei < (uint32_t)suffix; ++ei) {
    const clap_event_header_t *hdr = in_evs->get(in_evs, ei); int64_t f[4];
    if (hdr && (hdr->type == CLAP_EVENT_NOTE_OFF || hdr->type == CLAP_EVENT_NOTE_CHOKE) && adsp_decode_ev(hdr, f) == 3)
      (void)adsp_s_clap_suffix_note_off(ADSP_OBJ(ctx->voices), nm->voice_count, f[0], f[1]);
  }
  /* Past the scan limit a note-off may hide anywhere: a wildcard key, channel and note id arms every voice. */
  if ((suffix >> 32) != 0) (void)adsp_s_clap_suffix_note_off(ADSP_OBJ(ctx->voices), nm->voice_count, 0xFFFFFFFFll, -1);
  return CLAP_PROCESS_CONTINUE;
}

static clap_process_status adsp_clap_process(const clap_plugin_t *plugin, const clap_process_t *proc) {
  ADSP_RT_SCOPE_ENTER();
  struct adsp_clap_adapter *ad = proc ? adsp_ad(plugin) : NULL; struct adsp_active_ctx *ctx = adsp_active(ad);
  clap_process_status st = CLAP_PROCESS_ERROR;
  if (ad && ad->load_hook) ad->load_hook(ad->load_hook_user);
  if (adsp_entered(ctx)) { st = adsp_render(ad, ctx, proc); adsp_gate_exit(&ctx->gate); }
  ADSP_RT_SCOPE_LEAVE(); return st;
}
static uint32_t adsp_ap_count(const clap_plugin_t *p, bool is_in) {
  const struct adsp_clap_adapter *ad = adsp_ad(p); return ad && (is_in ? ad->vt.channels_in() : ad->vt.channels_out()) > 0u;
}
static bool adsp_ap_get(const clap_plugin_t *p, uint32_t idx, bool is_in, clap_audio_port_info_t *info) {
  const struct adsp_clap_adapter *ad = adsp_ad(p);
  if (!ad || !info || idx != 0u) return false;
  uint32_t ci = ad->vt.channels_in(), co = ad->vt.channels_out(), ch = is_in ? ci : co;
  const char *const pts[3] = { NULL, CLAP_PORT_MONO, CLAP_PORT_STEREO }; const char *pt = pts[adsp_s_clap_port_type(ch)];
  return adsp_s_clap_pack_audio_port(ADSP_PTR(info), ci, co, is_in ? 1 : 0, (int64_t)(uintptr_t)pt) != 0;
}
static const clap_plugin_audio_ports_t adsp_clap_ext_audio_ports = { adsp_ap_count, adsp_ap_get };
static uint32_t adsp_np_count(const clap_plugin_t *p, bool is_in) {
  const struct adsp_clap_adapter *ad = adsp_ad(p); return ad && is_in && ad->desc && ad->desc->note_map && ad->desc->note_map->voice_count > 0u;
}
static bool adsp_np_get(const clap_plugin_t *p, uint32_t idx, bool is_in, clap_note_port_info_t *info) {
  return (info && idx == 0u && adsp_np_count(p, is_in) != 0u) && adsp_s_clap_pack_note_port(ADSP_PTR(info)) != 0;
}
static const clap_plugin_note_ports_t adsp_clap_ext_note_ports = { adsp_np_count, adsp_np_get };
static uint32_t adsp_pm_count(const clap_plugin_t *p) {
  const struct adsp_clap_adapter *ad = adsp_ad(p); return ad ? ad->np : 0u;
}
static bool adsp_pm_get_info(const clap_plugin_t *p, uint32_t idx, clap_param_info_t *info) {
  const struct adsp_clap_adapter *ad = adsp_ad(p);
  if (!ad || !info || idx >= ad->np) return false;
  const struct adsp_param_desc *pd = &ad->desc->params[idx];
  return adsp_s_clap_pack_param_info(ADSP_PTR(info), ADSP_RO(pd), (const uint8_t *)pd->name, idx) != 0;
}
static bool adsp_pm_get_value(const clap_plugin_t *p, clap_id param_id, double *out_value) {
  struct adsp_clap_adapter *ad = adsp_ad(p);
  if (!ad || !out_value) return false;
  int64_t slot = adsp_s_clap_find_param_slot(ADSP_OBJ(ad->pt), param_id);
  if ((uint64_t)slot >= ad->np) return false;
  *out_value = adsp_bits_to_f64(adsp_ld64(&ad->pt.bits[(uint32_t)slot]));
  return true;
}
static bool adsp_pm_value_to_text(const clap_plugin_t *p, clap_id id, double v, char *buf, uint32_t cap) {
  (void)p; (void)id; if (!buf || cap == 0u) return false; snprintf(buf, cap, "%.6g", v); return true;
}
static bool adsp_pm_text_to_value(const clap_plugin_t *p, clap_id id, const char *txt, double *out) {
  (void)p; (void)id; if (!txt || !out) return false;
  char *end = NULL; double v = strtod(txt, &end);
  if (end == txt || !adsp_s_clap_f64_finite((int64_t)adsp_f64_to_bits(v))) return false;
  *out = v; return true;
}
static void adsp_pm_flush(const clap_plugin_t *plugin, const clap_input_events_t *in, const clap_output_events_t *out) {
  (void)out; struct adsp_clap_adapter *ad = adsp_ad(plugin);
  if (!ad) return;
  if (in && in->size && in->get) {
    uint32_t cnt = adsp_cap(in->size(in), ADSP_SHIM_MAX_EVENTS_PER_CALL);
    uint64_t dirty_add = 0ull;
    for (uint32_t i = 0u; i < cnt; ++i) {
      const clap_event_header_t *hdr = in->get(in, i); int64_t f[4];
      if (!hdr || hdr->type != CLAP_EVENT_PARAM_VALUE || adsp_decode_ev(hdr, f) != 1) continue;
      int64_t slot = adsp_store_param(ad, f[0], &f[2]);
      if (slot >= 0) dirty_add |= 1ull << slot;
    }
    if (dirty_add != 0ull) adsp_dirty_or(ad, dirty_add);
  }
  struct adsp_active_ctx *ctx = adsp_active(ad);
  if (!adsp_entered(ctx)) return;
  adsp_apply_shadow(ad, ctx->slab, adsp_take_dirty(ad, memory_order_acquire));
  adsp_gate_exit(&ctx->gate);
}
static const clap_plugin_params_t adsp_clap_ext_params = { adsp_pm_count, adsp_pm_get_info, adsp_pm_get_value,
                                                            adsp_pm_value_to_text, adsp_pm_text_to_value, adsp_pm_flush };
static bool adsp_stream_io(const clap_ostream_t *os, const clap_istream_t *is, uint8_t *p, uint64_t sz) {
  for (uint64_t off = 0u; off < sz;) {
    int64_t nxt = adsp_s_clap_stream_next(off, sz, os ? os->write(os, p + off, sz - off) : is->read(is, p + off, sz - off));
    if (nxt < 0) return false;
    off = (uint64_t)nxt;
  }
  return true;
}
static bool adsp_st_save(const clap_plugin_t *plugin, const clap_ostream_t *stream) {
  struct adsp_clap_adapter *ad = adsp_ad(plugin);
  if (!ad || !stream || !stream->write) return false;
  uint32_t buf[3u + ADSP_MAX_PARAMS * 3u]; buf[1] = ad->desc->state_version; buf[2] = ad->np;
  int64_t total = adsp_s_clap_state_pack(ADSP_SLICE(buf), ADSP_PARAMS(ad), ADSP_OBJ(ad->pt));
  return total > 0 && adsp_stream_io(stream, NULL, (uint8_t *)buf, (uint64_t)total);
}
static bool adsp_st_load(const clap_plugin_t *plugin, const clap_istream_t *stream) {
  struct adsp_clap_adapter *ad = adsp_ad(plugin);
  if (!ad || !stream || !stream->read) return false;
  uint32_t hdr[3] = { 0u, 0u, 0u }; uint8_t payload[ADSP_MAX_PARAMS * 12u];
  if (!adsp_stream_io(NULL, stream, (uint8_t *)hdr, sizeof(hdr)) || !adsp_s_clap_state_hdr_ok(hdr[0], hdr[1], hdr[2], ad->desc->state_version) ||
      !adsp_stream_io(NULL, stream, payload, (uint64_t)hdr[2] * 12u)) return false;
  uint64_t dirty = (uint64_t)adsp_s_clap_state_apply(payload, (int64_t)hdr[2] * 12, ADSP_PARAMS(ad), ADSP_OBJ(ad->pt));
  if (dirty != 0ull) adsp_dirty_or(ad, dirty);
  return true;
}
static const clap_plugin_state_t adsp_clap_ext_state = { adsp_st_save, adsp_st_load };
static const void *adsp_clap_get_extension(const clap_plugin_t *plugin, const char *id) {
  (void)plugin; const void *const exts[5] = { NULL, &adsp_clap_ext_audio_ports, &adsp_clap_ext_note_ports,
                                &adsp_clap_ext_params, &adsp_clap_ext_state };
  return exts[adsp_s_clap_ext_id((const uint8_t *)id)];
}
const clap_plugin_t *adsp_clap_plugin_create(const struct adsp_kernel_vtable *vt, const struct adsp_plugin_desc *desc,
                                             const clap_plugin_descriptor_t *clap_desc, const clap_host_t *host, uint64_t quiesce_timeout_ns) {
  /* Scalar guards first: the leaf reads through note_map. */
  if (!vt || !desc || !clap_desc || desc->abi_version != ADSP_ABI_VERSION_V1 || desc->param_count > ADSP_MAX_PARAMS ||
      (desc->param_count > 0u && !desc->params) || !adsp_s_clap_validate_create(desc->abi_version, desc->param_count, desc->params ? 1 : 0,
                                   desc->note_map ? 1 : 0, desc->note_map ? desc->note_map->voice_count : 0) ||
      !adsp_validate_kernel_vtable(vt, ADSP_DEFAULT_H_MAX))
    return NULL;
  struct adsp_clap_adapter *ad = (struct adsp_clap_adapter *)calloc(1u, sizeof(*ad)); if (!ad) return NULL;
  (void)host; ad->vt = *vt; ad->desc = desc; ad->np = desc->param_count; ad->params_len = adsp_s_clap_param_bytes(desc->params != NULL, ad->np);
  ad->quiesce_timeout_ns = quiesce_timeout_ns > 0u ? quiesce_timeout_ns : 500000000ull;
  atomic_store_explicit(&ad->active_ctx, NULL, memory_order_relaxed); atomic_store_explicit(&ad->param_dirty_mask, 0ull, memory_order_relaxed);
  (void)adsp_s_clap_param_lut_build(ADSP_PARAMS(ad), ADSP_OBJ(ad->pt));
  ad->plugin = (clap_plugin_t){ clap_desc, ad, adsp_clap_ready, adsp_clap_destroy, adsp_clap_activate, adsp_clap_deactivate,
                                adsp_clap_ready, adsp_clap_noop, adsp_clap_reset, adsp_clap_process,
                                adsp_clap_get_extension, adsp_clap_noop };
  return &ad->plugin;
}
int adsp_clap_set_param_offthread(const clap_plugin_t *plugin, uint32_t param_id, double value) {
  struct adsp_clap_adapter *ad = adsp_ad(plugin); if (!ad) return 0;
  int64_t bits = (int64_t)adsp_f64_to_bits(value), slot = adsp_store_param(ad, param_id, &bits);
  if (slot < 0) return 0;
  adsp_dirty_or(ad, 1ull << slot);
  return 1;
}
static uint64_t adsp_voice_mask(const clap_plugin_t *plugin, int pending) {
  struct adsp_active_ctx *ctx = adsp_active(adsp_ad(plugin));
  return ctx ? adsp_ld64(pending ? &ctx->voices.pending_off_mask : &ctx->voices.active_mask) : 0ull;
}
uint64_t adsp_clap_get_pending_note_off_mask(const clap_plugin_t *plugin) { return adsp_voice_mask(plugin, 1); }
uint64_t adsp_clap_get_active_voice_mask(const clap_plugin_t *plugin) { return adsp_voice_mask(plugin, 0); }
void adsp_clap_set_load_hook(const clap_plugin_t *plugin, adsp_clap_load_hook_fn hook, void *user) {
  struct adsp_clap_adapter *ad = adsp_ad(plugin);
  if (ad) { ad->load_hook = hook; ad->load_hook_user = user; }
}
