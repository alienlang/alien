/* ext/audio_rt/clap/adsp_clap_adapter.c -- zero-dependency MIT CLAP v1.2 plugin adapter.
 * Typed Alien-S decides (the native, plugin and `adsp_clap_leaf_s.aln` leaves); C keeps the
 * callbacks, host vtables, allocation, atomics, copies and text conversion it can't call or hold. */
#if defined(_WIN32) && !defined(ADSP_USE_WIN64_COFF_OBJ)
#define ADSP_WIN32_INLINE_LEAVES 1 /* This shim's own leaves; a COFF object would replace them. */
#endif
#include "adsp_clap_adapter.h"
#if !defined(_WIN32) || defined(ADSP_USE_WIN64_COFF_OBJ)
#include <adsp_native_leaf_s.h> /* Leaf headers: --emit-header, docs/audio-dsp.md. */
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

/* Audio-thread voice and pending note-off state, mirrored in adsp_native_leaf_s.aln. */
struct adsp_clap_voices {
  _Atomic uint64_t active_mask;
  _Atomic uint64_t pending_off_mask;
  uint64_t age_counter;
  uint64_t age[ADSP_MAX_VOICES];
  int32_t note_id[ADSP_MAX_VOICES];
  int16_t key[ADSP_MAX_VOICES];
  int16_t ch[ADSP_MAX_VOICES];
};

/* Per-activation gate, slab, scratch and voices; freed only in destroy(). */
struct adsp_active_ctx {
  struct adsp_gate gate;
  void *slab;
  uint32_t slab_bytes, sample_rate, max_frames, ring_cap, channels_in, channels_out;
  int slab_mlocked;
  float *in_scratch_mem, *out_scratch_mem, *in_ptrs[32], *out_ptrs[32];
  struct adsp_clap_voices voices;
  struct adsp_active_ctx *retired_next;
};

/* Shadow parameter values (@0) and the immutable 128-slot id hash table (@512). */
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
  _Atomic uint64_t param_dirty_mask;
  adsp_clap_load_hook_fn load_hook;
  void *load_hook_user;
};

/* Layouts and constants the leaves read by offset or bake in. */
#define CL_F(T, x, o) (offsetof(struct T, x) == (o))
#define CL_G(T, x, t) _Generic(((struct T *)0)->x, t: 1, default: 0)
_Static_assert(ATOMIC_LLONG_LOCK_FREE == 2 && ATOMIC_LONG_LOCK_FREE == 2 && sizeof(float) == 4 && sizeof(void *) == 8 &&
    sizeof(size_t) == 8 && sizeof(uintptr_t) == 8 && sizeof(_Atomic uint64_t) == 8 && _Alignof(_Atomic uint64_t) == 8 &&
    sizeof(struct adsp_param_table) == 1536 && _Alignof(struct adsp_param_table) == 8 && CL_F(adsp_param_table, bits, 0) &&
    CL_F(adsp_param_table, lut, 512), "LP64 and lock-free 64-bit atomics required");
_Static_assert(sizeof(struct adsp_clap_voices) == 1048 && _Alignof(struct adsp_clap_voices) == 8 &&
    CL_F(adsp_clap_voices, active_mask, 0) && CL_F(adsp_clap_voices, pending_off_mask, 8) &&
    CL_F(adsp_clap_voices, age_counter, 16) && CL_F(adsp_clap_voices, age, 24) && CL_F(adsp_clap_voices, note_id, 536) &&
    CL_F(adsp_clap_voices, key, 792) && CL_F(adsp_clap_voices, ch, 920) && CL_G(adsp_clap_voices, age_counter, uint64_t) &&
    CL_G(adsp_clap_voices, key[0], int16_t) && CL_G(adsp_clap_voices, ch[0], int16_t) &&
    CL_G(adsp_clap_voices, note_id[0], int32_t) && CL_G(adsp_clap_voices, age[0], uint64_t),
    "voices ABI mismatch");
_Static_assert(sizeof(struct adsp_param_desc) == 40 && CL_F(adsp_param_desc, id, 0) && CL_F(adsp_param_desc, name, 8) &&
    CL_F(adsp_param_desc, min_val, 16) && CL_F(adsp_param_desc, max_val, 24) && CL_F(adsp_param_desc, default_val, 32) &&
    CL_G(adsp_param_desc, id, uint32_t) && CL_G(adsp_param_desc, min_val, double) && CL_G(adsp_param_desc, max_val, double) &&
    CL_G(adsp_param_desc, default_val, double) && sizeof(struct adsp_note_map) == 28 && CL_F(adsp_note_map, voice_count, 0) &&
    CL_F(adsp_note_map, base_param_id, 4) && CL_F(adsp_note_map, param_stride, 8) && CL_F(adsp_note_map, gate_off, 12) &&
    CL_F(adsp_note_map, freq_off, 16) && CL_F(adsp_note_map, vel_off, 20) && CL_F(adsp_note_map, pitch_unit, 24) &&
    CL_G(adsp_note_map, voice_count, uint32_t) && CL_G(adsp_note_map, base_param_id, uint32_t) &&
    CL_G(adsp_note_map, param_stride, uint32_t) && CL_G(adsp_note_map, gate_off, uint32_t) &&
    CL_G(adsp_note_map, freq_off, uint32_t) && CL_G(adsp_note_map, vel_off, uint32_t) && sizeof(struct adsp_event) == 24 &&
    CL_F(adsp_event, kind, 0) && CL_F(adsp_event, flags, 2) && CL_F(adsp_event, target, 4) && CL_F(adsp_event, when, 8) &&
    CL_F(adsp_event, group, 12) && CL_F(adsp_event, value, 16) && CL_G(adsp_event, kind, uint16_t) &&
    CL_G(adsp_event, target, uint32_t) && CL_G(adsp_event, when, uint32_t) && CL_G(adsp_event, value, double),
    "descriptor/event layout mismatch");
_Static_assert(sizeof(clap_audio_port_info_t) == 288 && CL_F(clap_audio_port_info, id, 0) && CL_F(clap_audio_port_info, name, 4) &&
    CL_F(clap_audio_port_info, flags, 260) && CL_F(clap_audio_port_info, channel_count, 264) &&
    CL_F(clap_audio_port_info, port_type, 272) && CL_F(clap_audio_port_info, in_place_pair, 280) &&
    sizeof(clap_note_port_info_t) == 268 && CL_F(clap_note_port_info, id, 0) && CL_F(clap_note_port_info, supported_dialects, 4) &&
    CL_F(clap_note_port_info, preferred_dialect, 8) && CL_F(clap_note_port_info, name, 12) && sizeof(clap_param_info_t) == 1320 &&
    CL_F(clap_param_info, id, 0) && CL_F(clap_param_info, flags, 4) && CL_F(clap_param_info, cookie, 8) &&
    CL_F(clap_param_info, name, 16) && CL_F(clap_param_info, min_value, 1296) && CL_F(clap_param_info, max_value, 1304) &&
    CL_F(clap_param_info, default_value, 1312) && CL_G(clap_param_info, flags, uint32_t) &&
    CL_G(clap_param_info, min_value, double) && sizeof(clap_event_header_t) == 16 && CL_F(clap_event_header, space_id, 8) &&
    CL_F(clap_event_header, type, 10) && sizeof(clap_event_note_t) == 40 && CL_F(clap_event_note, note_id, 16) &&
    CL_F(clap_event_note, channel, 22) && CL_F(clap_event_note, key, 24) && CL_F(clap_event_note, velocity, 32) &&
    sizeof(clap_event_param_value_t) == 56 && CL_F(clap_event_param_value, param_id, 16) &&
    CL_F(clap_event_param_value, value, 48) && ADSP_MAX_PARAMS == 64u && ADSP_MAX_VOICES == 64u && ADSP_PARAM_NONE == 0xFFFFFFFFu &&
    ADSP_EV_PARAM == 1u && ADSP_EV_FLAG_SINGLE == 0u && ADSP_ABI_VERSION_V1 == 1u && ADSP_OK == 0 && ADSP_ERR_ARG == -2 &&
    ADSP_SHIM_MAX_EVENTS_PER_CALL == 256u && ADSP_SHIM_MAX_SUFFIX_SCAN == 2048u && ADSP_SHIM_NOTE_OFF_DRAIN_CAP == 16u &&
    ADSP_PITCH_DT_NORM == 1u && CLAP_AUDIO_PORT_IS_MAIN == 1u && CLAP_NOTE_DIALECT_CLAP == 1u && CLAP_PARAM_IS_STEPPED == 1u &&
    CLAP_PARAM_IS_AUTOMATABLE == 32u && CLAP_INVALID_ID == 0xFFFFFFFFu, "CLAP layout mismatch");
#undef CL_F
#undef CL_G

/* Leaf slices. */
#define ADSP_SLICE(x) (uint8_t *)(x), (int64_t)sizeof(x)
#define ADSP_OBJ(x) (uint8_t *)&(x), (int64_t)sizeof(x)
#define ADSP_PTR(x) (uint8_t *)(x), (int64_t)sizeof(*(x))
#define ADSP_RO(x) (const uint8_t *)(x), (int64_t)sizeof(*(x))
#define ADSP_PARAMS(d) (const uint8_t *)(d)->params, adsp_params_bytes(d)

static inline struct adsp_clap_adapter *adsp_ad(const clap_plugin_t *p) { return p ? (struct adsp_clap_adapter *)p->plugin_data : NULL; }
static inline uint64_t adsp_f64_to_bits(double v) { uint64_t b = 0u; memcpy(&b, &v, 8u); return b; }
static inline double adsp_bits_to_f64(uint64_t b) { double v = 0.0; memcpy(&v, &b, 8u); return v; }
static inline uint32_t adsp_cap(uint32_t n, uint32_t cap) { return (uint32_t)adsp_s_clap_cap_u32(n, cap); }
static inline int64_t adsp_params_bytes(const struct adsp_plugin_desc *d) { return adsp_s_clap_param_bytes(d->params != NULL, d->param_count); }
static inline int32_t adsp_push_one_param(const struct adsp_kernel_vtable *vt, void *slab, uint32_t pid, uint64_t val_bits, uint32_t when) {
  struct adsp_event ev; (void)adsp_s_clap_fill_param_ev(ADSP_OBJ(ev), 0, pid, when, val_bits);
  return vt->ring_push_n(slab, &ev, 1u);
}

static inline uint64_t adsp_ld64(const _Atomic uint64_t *p) { return atomic_load_explicit(p, memory_order_acquire); }
static inline void adsp_st64(_Atomic uint64_t *p, uint64_t v) { atomic_store_explicit(p, v, memory_order_release); }
static inline struct adsp_active_ctx *adsp_active(struct adsp_clap_adapter *ad) { return ad ? atomic_load_explicit(&ad->active_ctx, memory_order_acquire) : NULL; }
static inline uint64_t adsp_take_dirty(struct adsp_clap_adapter *ad, memory_order o) { return atomic_exchange_explicit(&ad->param_dirty_mask, 0ull, o); }
static inline void adsp_dirty_or(struct adsp_clap_adapter *ad, uint64_t m) { (void)atomic_fetch_or_explicit(&ad->param_dirty_mask, m, memory_order_release); }
static inline int adsp_entered(struct adsp_active_ctx *ctx) {
  int gap = 0; return ctx && adsp_gate_is_ready(&ctx->gate) && adsp_gate_try_enter(&ctx->gate, &gap) == ADSP_GATE_ADMITTED;
}
static inline int64_t adsp_decode_ev(const clap_event_header_t *h, int64_t *f) { return h ? adsp_s_plg_clap_ev_decode((const uint8_t *)h, h->size, (uint8_t *)f, 32) : 0; }

/* Drain pending note-offs before ordinary events. */
static void adsp_drain_pending_note_offs(struct adsp_active_ctx *ctx, const struct adsp_kernel_vtable *vt, const struct adsp_note_map *nm, uint32_t pos) {
  uint64_t pending = adsp_ld64(&ctx->voices.pending_off_mask);
  if (!nm || pending == 0ull) return;
  uint64_t st[6] = { pending, adsp_ld64(&ctx->voices.active_mask), pending, 0ull, ctx->ring_cap, (uint64_t)-1 };
  int32_t rc = ADSP_OK; int64_t pid;
  while ((pid = adsp_s_clap_drain_step(ADSP_SLICE(st), ADSP_RO(nm), rc)) >= 0)
    rc = adsp_push_one_param(vt, ctx->slab, (uint32_t)pid, 0ull, pos);
  adsp_st64(&ctx->voices.pending_off_mask, st[0]); adsp_st64(&ctx->voices.active_mask, st[1]);
}

static void adsp_zero_voice_gates(struct adsp_clap_adapter *ad, void *slab) {
  const struct adsp_note_map *nm = ad->desc->note_map; if (!nm) return;
  for (uint32_t v = 0u, vc = adsp_cap(nm->voice_count, ADSP_MAX_VOICES); v < vc; ++v)
    (void)ad->vt.param_set(slab, (uint32_t)adsp_s_clap_gate_id(ADSP_RO(nm), v), 0.0);
}

/* Replay the selected shadow parameters. */
static void adsp_apply_shadow(struct adsp_clap_adapter *ad, void *slab, uint64_t dirty) {
  const struct adsp_plugin_desc *desc = ad->desc; int64_t slot;
  uint32_t np = dirty ? adsp_cap(desc->param_count, ADSP_MAX_PARAMS) : 0u;
  while (dirty && (slot = adsp_s_clap_slot_next((uint8_t *)&dirty, 8, np)) >= 0)
    (void)ad->vt.param_set(slab, desc->params[slot].id,
                           adsp_bits_to_f64(adsp_ld64(&ad->pt.bits[slot])));
}

/* Push note-offs (is_vel=0) or expression volume for matched voices. */
static void adsp_dispatch_voice_mask(struct adsp_clap_adapter *ad, struct adsp_active_ctx *ctx, const struct adsp_note_map *nm,
                                     uint64_t matched, uint64_t is_vel, uint64_t val_bits, uint32_t when) {
  uint64_t st[2] = { is_vel ? 0ull : adsp_ld64(&ctx->voices.active_mask), is_vel ? 0ull : adsp_ld64(&ctx->voices.pending_off_mask) };
  while (matched != 0ull) {
    struct adsp_event batch[4];
    uint64_t meta[3] = { matched, is_vel, val_bits };
    int64_t cnt = adsp_s_clap_note_mask_evs(ADSP_RO(nm), ADSP_SLICE(batch), meta, when);
    if (cnt <= 0) break;
    matched = meta[0];
    if (adsp_s_clap_batch_rc(ADSP_SLICE(st), (int64_t)is_vel,
                             ad->vt.ring_push_n(ctx->slab, batch, (uint32_t)cnt), cnt, (int64_t)meta[1]))
      for (int64_t j = 0; j < cnt; ++j)
        (void)adsp_s_clap_single_rc(ADSP_SLICE(st), (int64_t)meta[2], j, (int64_t)is_vel,
                                    ad->vt.ring_push_n(ctx->slab, &batch[j], 1u));
  }
  if (!is_vel) {
    adsp_st64(&ctx->voices.active_mask, st[0]); adsp_st64(&ctx->voices.pending_off_mask, st[1]);
  }
}

/* Apply one decoded host event inside the current chunk at `when`. */
static void adsp_apply_clap_event(struct adsp_clap_adapter *ad, struct adsp_active_ctx *ctx, const clap_event_header_t *hdr, uint32_t when, int64_t params_len) {
  int64_t f[4]; int64_t kind = adsp_decode_ev(hdr, f);
  const struct adsp_plugin_desc *desc = ad->desc; const struct adsp_note_map *nm = desc->note_map;
  if (kind == 1) {
    int64_t slot = adsp_s_clap_find_param_slot(ADSP_OBJ(ad->pt), f[0]);
    if ((uint64_t)slot < (uint64_t)desc->param_count) {
      int64_t cb = adsp_s_clap_param_store_slot((const uint8_t *)desc->params, params_len, ADSP_OBJ(ad->pt), slot, f[2]);
      (void)adsp_push_one_param(&ad->vt, ctx->slab, desc->params[(uint32_t)slot].id, (uint64_t)cb, when);
    }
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
    adsp_dispatch_voice_mask(ad, ctx, nm, matched, act == 4 ? 1ull : 0ull, act == 4 ? (uint64_t)f[2] : 0ull, when);
  }
}

static bool adsp_clap_ready(const clap_plugin_t *p) { (void)p; return true; }
static void adsp_clap_noop(const clap_plugin_t *p) { (void)p; }

static void adsp_clap_deactivate(const clap_plugin_t *plugin) {
  struct adsp_clap_adapter *ad = adsp_ad(plugin);
  struct adsp_active_ctx *ctx = ad ? atomic_exchange_explicit(&ad->active_ctx, NULL, memory_order_acq_rel) : NULL;
  if (!ctx) return;
  if (adsp_gate_close_and_wait(&ctx->gate, ad->quiesce_timeout_ns) == 1) {
    adsp_slab_free(ctx->slab, ctx->slab_bytes, ctx->slab_mlocked); ctx->slab = NULL;
    free(ctx->in_scratch_mem); ctx->in_scratch_mem = NULL; free(ctx->out_scratch_mem); ctx->out_scratch_mem = NULL;
  }
  ctx->retired_next = ad->retired_list; ad->retired_list = ctx;
}

static void adsp_clap_destroy(const clap_plugin_t *plugin) {
  struct adsp_clap_adapter *ad = adsp_ad(plugin); if (!ad) return; adsp_clap_deactivate(plugin);
  for (struct adsp_active_ctx *r = ad->retired_list, *nxt; r; r = nxt) { nxt = r->retired_next; free(r); }
  free(ad);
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
  if (!adsp_s_clap_activate_ok(ctx->channels_in, ctx->channels_out, ctx->max_frames)) { free(ctx); return false; }
  if (!(ctx->slab = adsp_slab_alloc(ctx->slab_bytes, ad->vt.slab_align(), &ctx->slab_mlocked))) { free(ctx); return false; }
  if (!adsp_alloc_scratch(&ctx->in_scratch_mem, ctx->in_ptrs, ctx->channels_in, ctx->max_frames) ||
      !adsp_alloc_scratch(&ctx->out_scratch_mem, ctx->out_ptrs, ctx->channels_out, ctx->max_frames)) goto fail;
  if (ad->vt.init(ctx->slab, sr) != ADSP_OK || ad->vt.prefault(ctx->slab) != ADSP_OK) goto fail;
  (void)adsp_take_dirty(ad, memory_order_acq_rel);
  adsp_apply_shadow(ad, ctx->slab, ~0ull); adsp_zero_voice_gates(ad, ctx->slab);
  adsp_gate_publish_ready(&ctx->gate); (void)adsp_gate_open(&ctx->gate);
  atomic_store_explicit(&ad->active_ctx, ctx, memory_order_release);
  return true;
fail:
  free(ctx->in_scratch_mem); free(ctx->out_scratch_mem); adsp_slab_free(ctx->slab, ctx->slab_bytes, ctx->slab_mlocked); free(ctx);
  return false;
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

static clap_process_status adsp_clap_process(const clap_plugin_t *plugin, const clap_process_t *proc) {
  ADSP_RT_SCOPE_ENTER();
  struct adsp_clap_adapter *ad = adsp_ad(plugin);
  if (!ad || !proc) { ADSP_RT_SCOPE_LEAVE(); return CLAP_PROCESS_ERROR; }
  struct adsp_active_ctx *ctx = adsp_active(ad);
  if (ad->load_hook) ad->load_hook(ad->load_hook_user);
  if (!adsp_entered(ctx)) { ADSP_RT_SCOPE_LEAVE(); return CLAP_PROCESS_ERROR; }
  uint32_t frames = proc->frames_count; if (frames == 0u) { adsp_gate_exit(&ctx->gate); ADSP_RT_SCOPE_LEAVE(); return CLAP_PROCESS_CONTINUE; }

  const clap_audio_buffer_t *ab_in = (ctx->channels_in && proc->audio_inputs_count && proc->audio_inputs) ? &proc->audio_inputs[0] : NULL;
  clap_audio_buffer_t *ab_out = (ctx->channels_out && proc->audio_outputs_count && proc->audio_outputs) ? &proc->audio_outputs[0] : NULL;
  if (!adsp_io_ok(ctx->channels_in, ab_in) || !adsp_io_ok(ctx->channels_out, ab_out)) goto err_exit;

  uint64_t dirty_mask = adsp_take_dirty(ad, memory_order_acquire);
  const clap_input_events_t *in_evs = proc->in_events; const struct adsp_plugin_desc *desc = ad->desc;
  uint32_t in_count = (in_evs && in_evs->size && in_evs->get) ? in_evs->size(in_evs) : 0u;
  uint32_t prefix_n = adsp_cap(in_count, ADSP_SHIM_MAX_EVENTS_PER_CALL), np = adsp_cap(desc->param_count, ADSP_MAX_PARAMS);
  uint32_t times[ADSP_SHIM_MAX_EVENTS_PER_CALL]; uint64_t queue[ADSP_SHIM_MAX_EVENTS_PER_CALL];
  int64_t due = -1, params_len = prefix_n ? adsp_params_bytes(desc) : 0;

  for (uint32_t off = 0u; off < frames;) {
    uint32_t chunk = adsp_cap(frames - off, ctx->max_frames), pos = 0u;
    if (ad->vt.position(ctx->slab, &pos) != ADSP_OK) goto err_exit;
    adsp_drain_pending_note_offs(ctx, &ad->vt, desc->note_map, pos);
    int64_t slot_i;
    while (dirty_mask && (slot_i = adsp_s_clap_slot_next((uint8_t *)&dirty_mask, 8, np)) >= 0) {
      uint32_t slot = (uint32_t)slot_i; const struct adsp_param_desc *pd = &desc->params[slot];
      int64_t cb = adsp_s_clap_clamp_bits((int64_t)adsp_ld64(&ad->pt.bits[slot]),
                                          (int64_t)adsp_f64_to_bits(pd->min_val),
                                          (int64_t)adsp_f64_to_bits(pd->max_val), (int64_t)adsp_f64_to_bits(pd->default_val));
      if (adsp_push_one_param(&ad->vt, ctx->slab, pd->id, (uint64_t)cb, pos) != ADSP_OK) {
        adsp_dirty_or(ad, dirty_mask | (1ull << slot));
        dirty_mask = 0ull; break;
      }
    }
    if (off == 0u) {
      for (uint32_t ei = 0; ei < prefix_n; ++ei) {
        const clap_event_header_t *hdr = in_evs->get(in_evs, ei);
        int64_t ev = adsp_s_clap_first_event(hdr ? (int64_t)hdr->time : -1, frames, chunk);
        if (chunk < frames) times[ei] = (uint32_t)ev;
        if ((ev >> 32) == 1) adsp_apply_clap_event(ad, ctx, hdr, pos + (uint32_t)ev, params_len);
      }
    } else if (prefix_n) {
      due = adsp_s_clap_chunk_due(ADSP_SLICE(times), ADSP_SLICE(queue), prefix_n, ctx->max_frames, due, off + chunk);
      for (uint32_t j = (uint16_t)due; j < (uint16_t)(due >> 16); ++j) {
        uint32_t ei = (uint8_t)queue[j];
        const clap_event_header_t *hdr = in_evs->get(in_evs, ei);
        if (hdr) adsp_apply_clap_event(ad, ctx, hdr, pos + (times[ei] - off), params_len);
      }
    }
    for (uint32_t c = 0u; c < ctx->channels_in; ++c) memcpy(ctx->in_ptrs[c], ab_in->data32[c] + off, (size_t)chunk * sizeof(float));
    if (ad->vt.process(ctx->slab, ctx->channels_in ? (const float *const *)ctx->in_ptrs : NULL,
                       ctx->channels_out ? ctx->out_ptrs : NULL, chunk) != ADSP_OK) goto err_exit;
    for (uint32_t c = 0u; c < ctx->channels_out; ++c) memcpy(ab_out->data32[c] + off, ctx->out_ptrs[c], (size_t)chunk * sizeof(float));
    off += chunk;
  }
  if (ab_out) ab_out->constant_mask = 0ull;

  const struct adsp_note_map *nm = desc->note_map;
  int64_t suffix = adsp_s_clap_suffix_plan(in_count, (const uint8_t *)nm, nm ? sizeof(*nm) : 0);
  if (suffix != 0) {
    uint32_t lim = (uint32_t)suffix;
    for (uint32_t ei = ADSP_SHIM_MAX_EVENTS_PER_CALL; ei < lim; ++ei) {
      const clap_event_header_t *hdr = in_evs->get(in_evs, ei); int64_t f[4];
      if (hdr && (hdr->type == CLAP_EVENT_NOTE_OFF || hdr->type == CLAP_EVENT_NOTE_CHOKE) && adsp_decode_ev(hdr, f) == 3)
        (void)adsp_s_clap_suffix_note_off(ADSP_OBJ(ctx->voices), nm->voice_count, f[0], f[1]);
    }
    if ((suffix >> 32) != 0) {
      uint64_t act = adsp_ld64(&ctx->voices.active_mask);
      uint64_t pnd = adsp_ld64(&ctx->voices.pending_off_mask);
      adsp_st64(&ctx->voices.pending_off_mask, pnd | act);
    }
  }
  adsp_gate_exit(&ctx->gate); ADSP_RT_SCOPE_LEAVE(); return CLAP_PROCESS_CONTINUE;
err_exit:
  adsp_gate_exit(&ctx->gate); ADSP_RT_SCOPE_LEAVE(); return CLAP_PROCESS_ERROR;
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
  const struct adsp_clap_adapter *ad = adsp_ad(p); return (ad && ad->desc) ? adsp_cap(ad->desc->param_count, ADSP_MAX_PARAMS) : 0u;
}
static bool adsp_pm_get_info(const clap_plugin_t *p, uint32_t idx, clap_param_info_t *info) {
  const struct adsp_clap_adapter *ad = adsp_ad(p);
  if (!ad || !info || !ad->desc || !ad->desc->params || idx >= adsp_pm_count(p)) return false;
  const struct adsp_param_desc *pd = &ad->desc->params[idx];
  return adsp_s_clap_pack_param_info(ADSP_PTR(info), ADSP_RO(pd), (const uint8_t *)pd->name, idx) != 0;
}
static bool adsp_pm_get_value(const clap_plugin_t *p, clap_id param_id, double *out_value) {
  struct adsp_clap_adapter *ad = adsp_ad(p);
  if (!ad || !out_value) return false;
  int64_t slot = adsp_s_clap_find_param_slot(ADSP_OBJ(ad->pt), param_id);
  if ((uint64_t)slot >= (uint64_t)adsp_pm_count(p)) return false;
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
  const struct adsp_plugin_desc *desc = ad->desc; uint32_t np = adsp_pm_count(plugin);
  if (in && in->size && in->get) {
    uint32_t cnt = adsp_cap(in->size(in), ADSP_SHIM_MAX_EVENTS_PER_CALL);
    uint64_t dirty_add = 0ull;
    for (uint32_t i = 0u; i < cnt; ++i) {
      const clap_event_header_t *hdr = in->get(in, i); int64_t f[4];
      if (!hdr || hdr->type != CLAP_EVENT_PARAM_VALUE || adsp_decode_ev(hdr, f) != 1) continue;
      int64_t slot = adsp_s_clap_find_param_slot(ADSP_OBJ(ad->pt), f[0]);
      if ((uint64_t)slot < (uint64_t)np) {
        (void)adsp_s_clap_param_store_slot(ADSP_PARAMS(desc), ADSP_OBJ(ad->pt), slot, f[2]);
        dirty_add |= (1ull << (uint32_t)slot);
      }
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
  uint8_t buf[12u + ADSP_MAX_PARAMS * 12u];
  uint32_t ver = ad->desc->state_version, cnt = adsp_pm_count(plugin);
  memcpy(buf + 4, &ver, 4u); memcpy(buf + 8, &cnt, 4u);
  int64_t total = adsp_s_clap_state_pack(ADSP_SLICE(buf), ADSP_PARAMS(ad->desc), ADSP_OBJ(ad->pt));
  return total > 0 && adsp_stream_io(stream, NULL, buf, (uint64_t)total);
}
static bool adsp_st_load(const clap_plugin_t *plugin, const clap_istream_t *stream) {
  struct adsp_clap_adapter *ad = adsp_ad(plugin);
  if (!ad || !stream || !stream->read) return false;
  uint32_t hdr[3] = { 0u, 0u, 0u };
  if (!adsp_stream_io(NULL, stream, (uint8_t *)hdr, sizeof(hdr)) || !adsp_s_clap_state_hdr_ok(hdr[0], hdr[1], hdr[2], ad->desc->state_version))
    return false;
  uint8_t payload[ADSP_MAX_PARAMS * 12u]; uint64_t plen = (uint64_t)hdr[2] * 12u;
  if (plen > 0u && !adsp_stream_io(NULL, stream, payload, plen)) return false;
  uint64_t dirty = (uint64_t)adsp_s_clap_state_apply(payload, (int64_t)plen, ADSP_PARAMS(ad->desc), ADSP_OBJ(ad->pt));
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
  (void)host; ad->vt = *vt; ad->desc = desc;
  ad->quiesce_timeout_ns = quiesce_timeout_ns > 0u ? quiesce_timeout_ns : 500000000ull;
  atomic_store_explicit(&ad->active_ctx, NULL, memory_order_relaxed); atomic_store_explicit(&ad->param_dirty_mask, 0ull, memory_order_relaxed);
  (void)adsp_s_clap_param_lut_build(ADSP_PARAMS(desc), ADSP_OBJ(ad->pt));
  ad->plugin = (clap_plugin_t){ clap_desc, ad, adsp_clap_ready, adsp_clap_destroy, adsp_clap_activate, adsp_clap_deactivate,
                                adsp_clap_ready, adsp_clap_noop, adsp_clap_reset, adsp_clap_process,
                                adsp_clap_get_extension, adsp_clap_noop };
  return &ad->plugin;
}

int adsp_clap_set_param_offthread(const clap_plugin_t *plugin, uint32_t param_id, double value) {
  struct adsp_clap_adapter *ad = adsp_ad(plugin); if (!ad) return 0;
  int64_t slot = adsp_s_clap_find_param_slot(ADSP_OBJ(ad->pt), param_id);
  if ((uint64_t)slot >= (uint64_t)ad->desc->param_count) return 0;
  (void)adsp_s_clap_param_store_slot(ADSP_PARAMS(ad->desc), ADSP_OBJ(ad->pt), slot, (int64_t)adsp_f64_to_bits(value));
  adsp_dirty_or(ad, 1ull << (uint32_t)slot);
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
