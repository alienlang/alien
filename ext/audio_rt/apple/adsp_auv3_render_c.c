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
#define AU_G(T, x, G) (T##_OFF_##x == G##_OFF_##x && AU_Z(T, x) == AU_Z(G, x)) /* Two generated layouts. */
#define AU_RM(x) AU_G(auv3machine, x, aurender)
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
               AU_S(adsp_au_render_event, auhostevent) && AU_S(adsp_au_render_event, aueventlink) &&
               AU_F(adsp_au_render_event, next, aueventlink) && AU_HE(next) && AU_HE(event_sample_time) &&
               AU_HE(event_type) && AU_HE(length) && AU_HE(param_address) && AU_HE(param_value) && AU_HE(midi_data),
               "AUv3/ABI struct layout mismatch with the Typed Alien-S leaves");
_Static_assert(AU_S(adsp_auv3_adapter, auadapter) && AU_S(adsp_auv3_adapter, auv3adapter) && AU_AD(vt) && AU_AD(desc) &&
               AU_AD(quiesce_timeout_ns) && AU_AD(active_ctx) && AU_AD(retired_list) && AU_AD(param_bits) &&
               AU_AD(param_dirty_mask) && AU_S(adsp_auv3_active_ctx, auactivectx) && AU_CT(gate) && AU_CT(slab) &&
               AU_CT(slab_bytes) && AU_CT(slab_mlocked) && AU_CT(sample_rate) && AU_CT(max_frames) && AU_CT(h_max) &&
               AU_CT(ring_cap) && AU_CT(channels_in) && AU_CT(channels_out) && AU_CT(in_scratch_mem) &&
               AU_CT(out_scratch_mem) && AU_PT(in_ptrs) && AU_PT(out_ptrs) && AU_CT(voices) && AU_CT(retired_next) &&
               AU_S(adsp_auv3_active_ctx, auv3context) &&
               AU_S(adsp_au_voice_block, auvoiceblock) && AU_VB(active_voice_mask) && AU_VB(pending_note_off_mask) &&
               AU_VB(voice_key) && AU_VB(voice_ch) && AU_VB(voice_age) && AU_VB(age_counter),
               "AUv3 adapter/context layout mismatch with the Typed Alien-S leaves");
_Static_assert(AU_S(adsp_au_buffer_list, aubufferlist) && AU_X(adsp_au_buffer_list, num_buffers, aubufferlist, count) &&
               AU_F(adsp_au_buffer_list, buffers, aubufferlist) && AU_S(adsp_plugin_desc, audescriptor) && AU_DE(id) &&
               AU_DE(abi_version) && AU_DE(name) && AU_DE(params) && AU_DE(note_map) && AU_DE(state_version) &&
               AU_X(adsp_plugin_desc, param_count, audescriptor, count),
               "AUv3 list/descriptor layout mismatch with adsp_auv3_render_leaf_s.als");
/* A render call's state opens with the machine's own frame. */
_Static_assert(auv3machine_SIZEOF == aurender_SIZEOF && AU_RM(phase) && AU_RM(rc) && AU_RM(arg) && AU_RM(result) &&
               AU_RM(pos) && AU_RM(base) && AU_RM(frames) && AU_RM(suffix_overflow) && AU_RM(in_present) &&
               AU_RM(out_present) && AU_RM(process_in) && AU_RM(process_out) && AU_RM(prefix_n) && AU_RM(param_count) &&
               AU_RM(desc_ok) && AU_RM(off) && AU_RM(chunk) && AU_RM(chunk_end) && AU_RM(ncopy) &&
               AU_G(auv3render, machine, aurenderframe) && AU_G(auv3render, ev, aurenderframe) &&
               AU_G(auv3render, chunk_in, aurenderframe) && AU_G(auv3render, chunk_out, aurenderframe) &&
               AU_G(auv3render, copies, aurenderframe) && auv3render_OFF_in_list == aurenderframe_SIZEOF &&
               AU_G(auv3copy, dst, aucopy) && AU_G(auv3copy, src, aucopy) && AU_G(auv3copy, bytes, aucopy) &&
               AU_G(auv3copy, kind, aucopy) && AU_Z(auv3render, prefix) == ADSP_AU_MAX_EVENTS_PER_CALL * 8u,
               "AUv3 render state mismatch with adsp_plugin_leaf_s.aln");
/* A C object as an Alien-S slice, empty when it is absent. */
#define AU_SL(p) (uint8_t *)(p), (p) ? (int64_t)sizeof(*(p)) : 0

uint32_t adsp_auv3_clamp_event_time(int64_t base_sample_time, uint32_t off, uint32_t chunk, int64_t ev_t) {
  return (uint32_t)adsp_s_plg_au_clamp_time(base_sample_time, (int64_t)off, (int64_t)chunk, ev_t);
}

int32_t adsp_auv3_render_ctx_c(struct adsp_auv3_adapter *ad, struct adsp_auv3_active_ctx *ctx,
                               int64_t base_sample_time, uint32_t frame_count,
                               const struct adsp_au_render_event *event_head, int suffix_overflow,
                               const struct adsp_au_buffer_list *in_opt, struct adsp_au_buffer_list *output_data) {
  ADSP_RT_SCOPE_ENTER();
  auv3render s;
  auv3machine *m = &s.machine;
  adsp_s_auv3_begin((uint8_t *)&s, sizeof(s), base_sample_time, frame_count, suffix_overflow, (void *)event_head,
                    (void *)in_opt, output_data);
  for (;;) {
    int64_t act = adsp_s_plg_au_render_step(
        (uint8_t *)&s, aurenderframe_SIZEOF, AU_SL(ad), AU_SL(ctx), (const uint8_t *)s.params, s.params_n,
        (const uint8_t *)s.note_map, s.note_map_n, (const uint8_t *)s.event, s.event_n,
        (const uint8_t *)s.in_bufs, s.in_n, (uint8_t *)s.out_bufs, s.out_n);
    if (act > 4 && adsp_s_auv3_serve((uint8_t *)&s, sizeof(s), ad, ctx, act)) continue;
    if (act == 1) {
      m->result = ad->vt.ring_push_n(ctx->slab, (const struct adsp_event *)s.ev, 1u);
    } else if (act == 2) {
      uint32_t pos = 0, off = (uint32_t)m->off, chunk = (uint32_t)m->chunk;
      m->result = ad->vt.position(ctx->slab, &pos);
      m->pos = pos;
      int64_t chunk_end = adsp_s_plg_au_chunk_end(base_sample_time, (int64_t)off, (int64_t)chunk);
      m->chunk_end = chunk_end;
    } else if (act == 3) {
      m->result = ad->vt.process(ctx->slab, (const float *const *)m->process_in, (float *const *)m->process_out,
                                 (uint32_t)m->chunk);
    } else if (act == 4) {
      for (const auv3copy *c = s.copies; c < s.copies + m->ncopy; ++c)
        (void)adsp_s_auv3_copy((uint8_t *)c->dst, c->bytes, (const uint8_t *)c->src, c->bytes, c->kind);
    } else {
      break; /* The machine has finished, or it asked for something unknown and left the initial error status. */
    }
  }
  ADSP_RT_SCOPE_LEAVE();
  return (int32_t)m->rc;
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
  auv3params p = adsp_s_auv3_params(ad);
  return (int)adsp_s_plg_au_param_set(AU_SL(ad), (const uint8_t *)p.base, p.bytes, p.count, param_id, value);
}

int adsp_auv3_get_param(const struct adsp_auv3_adapter *ad, uint32_t param_id, double *out_value) {
  auv3params p = adsp_s_auv3_params((void *)ad);
  return (int)adsp_s_plg_au_param_get(AU_SL(ad), (const uint8_t *)p.base, p.bytes, p.count, param_id, AU_SL(out_value));
}
