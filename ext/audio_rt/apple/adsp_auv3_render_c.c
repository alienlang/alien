/* AUv3 kernel vtable and callback gate boundary. */

#define ADSP_AUV3_RENDER_ONLY 1

#include "adsp_auv3.h"
#include <adsp_plugin_leaf_s.h>
#define ALIEN_S_STATIC_ASSERT(cond, tag) _Static_assert((cond), #tag) /* Undefined by the struct definitions. */
#include <adsp_auv3_render_leaf_s.h>
#ifdef ALIEN_S_STATIC_ASSERT
#error "rebuild adsp_auv3_render_leaf_s.h with --emit-struct-defs"
#endif

#if defined(__BYTE_ORDER__) && defined(__ORDER_LITTLE_ENDIAN__) && __BYTE_ORDER__ != __ORDER_LITTLE_ENDIAN__
#error "adsp_auv3_render_c requires a little-endian target"
#endif

#include <stdatomic.h>

/* Pin the offset and size of each C field to the layouts generated from the leaves that read it. */
#define AU_S(T, G) (sizeof(struct T) == G##_SIZEOF)
#define AU_Z(T, x) sizeof(((T *)0)->x)
#define AU_X(T, x, G, y) (offsetof(struct T, x) == G##_OFF_##y && AU_Z(struct T, x) == AU_Z(G, y))
#define AU_F(T, x, G) AU_X(T, x, G, x)
#define AU_BUF(x) (AU_F(adsp_au_buffer, x, aubuffer) && AU_F(adsp_au_buffer, x, auv3buffer))
#define AU_EV(x) AU_F(adsp_event, x, pluginevent)
#define AU_HE(x) AU_F(adsp_au_render_event, x, auhostevent)
#define AU_VB(x) AU_F(adsp_au_voice_block, x, auvoiceblock)
#define AU_PD(x) (AU_F(adsp_param_desc, x, auparamdesc) && AU_F(adsp_param_desc, x, auv3param))
#define AU_NM(x) (AU_F(adsp_note_map, x, aunotemap) && AU_F(adsp_note_map, x, auv3notemap))
#define AU_AD(x) (AU_F(adsp_auv3_adapter, x, auadapter) && AU_F(adsp_auv3_adapter, x, auv3adapter))
#define AU_CT(x) (AU_F(adsp_auv3_active_ctx, x, auactivectx) && AU_F(adsp_auv3_active_ctx, x, auv3context))
#define AU_T(T, x, G) (AU_Z(T, x[0]) == AU_Z(G, x[0]) && AU_Z(T, x) / AU_Z(T, x[0]) == AU_Z(G, x) / AU_Z(G, x[0]))
#define AU_PT(x) (AU_CT(x) && AU_T(struct adsp_auv3_active_ctx, x, auactivectx) && AU_T(auactivectx, x, auv3context))
#define AU_DE(x) AU_F(adsp_plugin_desc, x, audescriptor)
#define AU_W(x) (aurenderview_OFF_##x % 8 == 0 && AU_Z(aurenderview, x) == 8)
#define AU_VIEW(x) view[aurenderview_OFF_##x / sizeof(view[0])]
_Static_assert(ATOMIC_LLONG_LOCK_FREE == 2 && sizeof(float) == 4 && sizeof(void *) == 8 &&
               ADSP_MAX_PARAMS == 64u && ADSP_MAX_VOICES == 64u && ADSP_AU_EVENT_IMMEDIATE == INT64_MIN &&
               ADSP_EV_PARAM == 1u && ADSP_EV_FLAG_SINGLE == 0u && ADSP_PITCH_DT_NORM == 1u &&
               ADSP_PARAM_NONE == 4294967295u && ADSP_AU_OK == 0 && ADSP_AU_ERR_PARAM == -50 &&
               ADSP_AU_ERR_CANNOT_DO == -10863 && ADSP_AU_ERR_TOO_MANY_FRAMES == -10874 &&
               ADSP_AU_MAX_EVENTS_PER_CALL == 256u && ADSP_AU_MAX_SUFFIX_SCAN == 2048u &&
               ADSP_AU_NOTE_OFF_DRAIN_CAP == 16u && ADSP_AU_MAX_CHANS == 32u && ADSP_AU_EV_PARAM == 1u &&
               ADSP_AU_EV_PARAM_RAMP == 2u && ADSP_AU_EV_MIDI == 8u && ADSP_OK == 0 && ADSP_ABI_VERSION_V1 == 1u,
               "AUv3 constants mismatch with the Typed Alien-S leaves");
_Static_assert(AU_S(adsp_au_buffer, aubuffer) && AU_S(adsp_au_buffer, auv3buffer) && AU_BUF(num_channels) &&
               AU_BUF(data_byte_size) && AU_BUF(data) && AU_S(adsp_param_desc, auparamdesc) &&
               AU_S(adsp_param_desc, auv3param) && AU_PD(id) && AU_PD(name) && AU_PD(min_val) && AU_PD(max_val) &&
               AU_PD(default_val) && AU_S(adsp_event, pluginevent) && AU_EV(kind) && AU_EV(flags) && AU_EV(target) &&
               AU_EV(when) && AU_EV(group) && AU_EV(value) && AU_S(adsp_note_map, aunotemap) &&
               AU_S(adsp_note_map, auv3notemap) && AU_NM(voice_count) && AU_NM(base_param_id) && AU_NM(param_stride) &&
               AU_NM(gate_off) && AU_NM(freq_off) && AU_NM(vel_off) && AU_NM(pitch_unit) &&
               AU_S(adsp_au_render_event, auhostevent) && AU_F(adsp_au_render_event, next, aueventlink) &&
               AU_HE(next) && AU_HE(event_sample_time) && AU_HE(event_type) && AU_HE(length) && AU_HE(param_address) &&
               AU_HE(param_value) && AU_HE(midi_data), "AUv3/ABI struct layout mismatch with the Typed Alien-S leaves");
_Static_assert(AU_S(adsp_auv3_adapter, auadapter) && AU_S(adsp_auv3_adapter, auv3adapter) && AU_AD(vt) && AU_AD(desc) &&
               AU_AD(quiesce_timeout_ns) && AU_AD(active_ctx) && AU_AD(retired_list) && AU_AD(param_bits) &&
               AU_AD(param_dirty_mask) && AU_S(adsp_auv3_active_ctx, auactivectx) && AU_CT(gate) && AU_CT(slab) &&
               AU_CT(slab_bytes) && AU_CT(slab_mlocked) && AU_CT(sample_rate) && AU_CT(max_frames) && AU_CT(h_max) &&
               AU_CT(ring_cap) && AU_CT(channels_in) && AU_CT(channels_out) && AU_CT(in_scratch_mem) &&
               AU_CT(out_scratch_mem) && AU_PT(in_ptrs) && AU_PT(out_ptrs) &&
               AU_F(adsp_auv3_active_ctx, voices, auactivectx) && auv3context_SIZEOF == auactivectx_OFF_voices &&
               AU_S(adsp_au_voice_block, auvoiceblock) && AU_VB(active_voice_mask) && AU_VB(pending_note_off_mask) &&
               AU_VB(voice_key) && AU_VB(voice_ch) && AU_VB(voice_age) && AU_VB(age_counter),
               "AUv3 adapter/context layout mismatch with the Typed Alien-S leaves");
_Static_assert(AU_S(adsp_au_buffer_list, aubufferlist) && AU_X(adsp_au_buffer_list, num_buffers, aubufferlist, count) &&
               AU_F(adsp_au_buffer_list, buffers, aubufferlist) && AU_S(adsp_plugin_desc, audescriptor) &&
               AU_DE(abi_version) && AU_DE(id) && AU_DE(name) &&
               AU_X(adsp_plugin_desc, param_count, audescriptor, count) && AU_DE(params) && AU_DE(note_map) &&
               AU_DE(state_version) && aurenderview_SIZEOF % 8 == 0 && AU_W(params) && AU_W(params_n) &&
               AU_W(note_map) && AU_W(note_map_n) && AU_W(prefix_n) && AU_W(param_count) && AU_W(desc_ok),
               "AUv3 view layout mismatch with adsp_auv3_render_leaf_s.aln");

/* The machine state is followed by the C callback arguments. */
struct au_copy { uintptr_t dst, src; int64_t bytes, kind; };
struct au_render_state {
  aurender machine;
  struct adsp_event ev;
  const float *chunk_in[ADSP_AU_MAX_CHANS];
  float *chunk_out[ADSP_AU_MAX_CHANS];
  struct au_copy copies[ADSP_AU_MAX_CHANS];
};
_Static_assert(AU_S(au_render_state, aurenderframe) && AU_F(au_render_state, ev, aurenderframe) &&
               AU_F(au_render_state, chunk_in, aurenderframe) && AU_F(au_render_state, chunk_out, aurenderframe) &&
               AU_F(au_render_state, copies, aurenderframe) && AU_S(au_copy, aucopy) && AU_F(au_copy, dst, aucopy) &&
               AU_F(au_copy, src, aucopy) && AU_F(au_copy, bytes, aucopy) && AU_F(au_copy, kind, aucopy),
               "AUv3 state tail layout mismatch with adsp_plugin_leaf_s.aln");

uint32_t adsp_auv3_clamp_event_time(int64_t base_sample_time, uint32_t off, uint32_t chunk, int64_t ev_t) {
  return (uint32_t)adsp_s_plg_au_clamp_time(base_sample_time, (int64_t)off, (int64_t)chunk, ev_t);
}

int32_t adsp_auv3_render_ctx_c(struct adsp_auv3_adapter *ad, struct adsp_auv3_active_ctx *ctx,
                               int64_t base_sample_time, uint32_t frame_count,
                               const struct adsp_au_render_event *event_head, int suffix_overflow,
                               const struct adsp_au_buffer_list *in_opt, struct adsp_au_buffer_list *output_data) {
  ADSP_RT_SCOPE_ENTER();
  struct au_render_state s;
  const struct adsp_au_render_event *prefix[ADSP_AU_MAX_EVENTS_PER_CALL];
  const struct adsp_au_render_event *cur = event_head, *ev = NULL;
  int64_t view[aurenderview_SIZEOF / sizeof(int64_t)] = {0};
  adsp_s_auv3_buffer_view_ret_t inb = {0}, outb = {0};
  aurender *m = &s.machine;
  m->phase = 0;
  m->base = base_sample_time;
  m->frames = frame_count;
  m->suffix_overflow = suffix_overflow;
  m->in_present = in_opt != NULL;
  m->out_present = output_data != NULL;
  m->process_in = (uintptr_t)s.chunk_in;
  m->process_out = (uintptr_t)s.chunk_out;
  for (;;) {
    int64_t act = adsp_s_plg_au_render_step(
        (uint8_t *)&s, sizeof(s), (uint8_t *)ad, ad ? sizeof(*ad) : 0,
        (uint8_t *)ctx, ctx ? sizeof(*ctx) : 0,
        (const uint8_t *)(uintptr_t)AU_VIEW(params), AU_VIEW(params_n),
        (const uint8_t *)(uintptr_t)AU_VIEW(note_map), AU_VIEW(note_map_n),
        (const uint8_t *)ev, ev ? sizeof(*ev) : 0,
        (const uint8_t *)(uintptr_t)inb.v0, inb.v1, (uint8_t *)(uintptr_t)outb.v0, outb.v1);
    switch (act) {
      case 0:
        ADSP_RT_SCOPE_LEAVE();
        return (int32_t)m->rc;
      case 1:
        m->result = ad->vt.ring_push_n(ctx->slab, &s.ev, 1u);
        break;
      case 2: {
        uint32_t pos = 0, off = (uint32_t)m->off, chunk = (uint32_t)m->chunk;
        m->result = ad->vt.position(ctx->slab, &pos);
        m->pos = pos;
        int64_t chunk_end = adsp_s_plg_au_chunk_end(base_sample_time, (int64_t)off, (int64_t)chunk);
        m->chunk_end = chunk_end;
        break;
      }
      case 3:
        m->result = ad->vt.process(ctx->slab, (const float *const *)(uintptr_t)m->process_in,
                                   (float *const *)(uintptr_t)m->process_out, (uint32_t)m->chunk);
        break;
      case 4:
        for (int64_t i = 0; i < m->ncopy; ++i)
          adsp_s_auv3_copy((uint8_t *)s.copies[i].dst, s.copies[i].bytes,
                           (const uint8_t *)s.copies[i].src, s.copies[i].bytes, s.copies[i].kind);
        break;
      case 5:
        ev = prefix[m->arg];
        break;
      case 6:
        ev = cur;
        if (cur) cur = cur->next;
        break;
      case 7:
        cur = (const struct adsp_au_render_event *)(uintptr_t)adsp_s_auv3_prepare(
            (uint8_t *)view, sizeof(view), (uint8_t *)prefix, sizeof(prefix), (void *)cur,
            (const uint8_t *)ad->desc, sizeof(*ad->desc));
        m->prefix_n = AU_VIEW(prefix_n);
        m->desc_ok = AU_VIEW(desc_ok);
        m->param_count = AU_VIEW(param_count);
        break;
      case 8:
        inb = adsp_s_auv3_buffer_view((const uint8_t *)in_opt, sizeof(*in_opt), ctx->channels_in);
        outb = adsp_s_auv3_buffer_view((const uint8_t *)output_data, sizeof(*output_data), ctx->channels_out);
        break;
      default:
        ADSP_RT_SCOPE_LEAVE();
        return ADSP_AU_ERR_CANNOT_DO;
    }
  }
}

int32_t adsp_auv3_render_c_locked(struct adsp_auv3_adapter *ad, struct adsp_auv3_active_ctx *ctx,
                                  int64_t base_sample_time, uint32_t frame_count,
                                  const struct adsp_au_render_event *event_head,
                                  const struct adsp_au_buffer_list *in_opt, struct adsp_au_buffer_list *output_data) {
  return adsp_auv3_render_ctx_c(ad, ctx, base_sample_time, frame_count, event_head, 0, in_opt, output_data);
}

int32_t adsp_auv3_render_c(struct adsp_auv3_adapter *ad, int64_t base_sample_time, uint32_t frame_count,
                           const struct adsp_au_render_event *event_head,
                           const struct adsp_au_buffer_list *in_opt, struct adsp_au_buffer_list *output_data) {
  ADSP_RT_SCOPE_ENTER();
  int32_t rc = ADSP_AU_ERR_PARAM;
  if (ad && output_data) {
    struct adsp_auv3_active_ctx *ctx = adsp_auv3_enter(ad);
    rc = ADSP_AU_ERR_CANNOT_DO;
    if (ctx) {
      rc = adsp_auv3_render_ctx_c(ad, ctx, base_sample_time, frame_count, event_head, 0, in_opt, output_data);
      adsp_gate_exit(&ctx->gate);
    }
  }
  ADSP_RT_SCOPE_LEAVE();
  return rc;
}

int adsp_auv3_set_param_offthread(struct adsp_auv3_adapter *ad, uint32_t param_id, double value) {
  if (!ad || !ad->desc) return 0;
  const struct adsp_plugin_desc *desc = ad->desc;
  adsp_s_auv3_param_view_ret_t params = adsp_s_auv3_param_view((const uint8_t *)desc, sizeof(*desc));
  return (int)adsp_s_plg_au_param_set((uint8_t *)ad, sizeof(*ad), (const uint8_t *)desc->params,
                                     params.v1, params.v0, param_id, value);
}

int adsp_auv3_get_param(const struct adsp_auv3_adapter *ad, uint32_t param_id, double *out_value) {
  if (!ad || !ad->desc || !out_value) return 0;
  const struct adsp_plugin_desc *desc = ad->desc;
  adsp_s_auv3_param_view_ret_t params = adsp_s_auv3_param_view((const uint8_t *)desc, sizeof(*desc));
  return (int)adsp_s_plg_au_param_get((const uint8_t *)ad, sizeof(*ad), (const uint8_t *)desc->params,
                                     params.v1, params.v0, param_id, (uint8_t *)out_value, sizeof(*out_value));
}
