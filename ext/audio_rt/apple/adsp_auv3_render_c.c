/* AUv3 callback bridge for the Typed Alien-S render machine and byte transfers.
 * C borrows native pointers, calls the kernel vtable and holds the callback gate. */
#define ADSP_AUV3_RENDER_ONLY 1

#include "adsp_auv3.h"
#include <adsp_plugin_leaf_s.h>
#include <adsp_auv3_render_leaf_s.h>

#if defined(__BYTE_ORDER__) && defined(__ORDER_LITTLE_ENDIAN__) && __BYTE_ORDER__ != __ORDER_LITTLE_ENDIAN__
#error "adsp_auv3_render_c requires a little-endian target"
#endif

#include <stdatomic.h>

/* Every layout and constant the render machine reads by offset. */
#define AU_F(T, x, o) (offsetof(struct T, x) == (o))
_Static_assert(ATOMIC_LLONG_LOCK_FREE == 2 && sizeof(float) == 4 && sizeof(void *) == 8 &&
               ADSP_MAX_PARAMS == 64u && ADSP_MAX_VOICES == 64u && ADSP_AU_EVENT_IMMEDIATE == INT64_MIN &&
               ADSP_EV_PARAM == 1u && ADSP_EV_FLAG_SINGLE == 0u && ADSP_PITCH_DT_NORM == 1u &&
               ADSP_PARAM_NONE == 4294967295u && ADSP_AU_OK == 0 && ADSP_AU_ERR_PARAM == -50 &&
               ADSP_AU_ERR_CANNOT_DO == -10863 && ADSP_AU_ERR_TOO_MANY_FRAMES == -10874 &&
               ADSP_AU_MAX_EVENTS_PER_CALL == 256u && ADSP_AU_MAX_SUFFIX_SCAN == 2048u &&
               ADSP_AU_NOTE_OFF_DRAIN_CAP == 16u && ADSP_AU_MAX_CHANS == 32u && ADSP_AU_EV_PARAM == 1u &&
               ADSP_AU_EV_PARAM_RAMP == 2u && ADSP_AU_EV_MIDI == 8u && ADSP_OK == 0,
               "AUv3 constants mismatch with adsp_plugin_leaf_s.aln");
_Static_assert(sizeof(struct adsp_au_buffer) == 16 && AU_F(adsp_au_buffer, data_byte_size, 4) &&
               AU_F(adsp_au_buffer, data, 8) && sizeof(struct adsp_param_desc) == 40 &&
               AU_F(adsp_param_desc, id, 0) && AU_F(adsp_param_desc, min_val, 16) &&
               AU_F(adsp_param_desc, max_val, 24) && AU_F(adsp_param_desc, default_val, 32) &&
               sizeof(struct adsp_event) == 24 && AU_F(adsp_event, kind, 0) && AU_F(adsp_event, flags, 2) &&
               AU_F(adsp_event, target, 4) && AU_F(adsp_event, when, 8) && AU_F(adsp_event, group, 12) &&
               AU_F(adsp_event, value, 16) && sizeof(struct adsp_note_map) == 28 &&
               AU_F(adsp_note_map, voice_count, 0) && AU_F(adsp_note_map, base_param_id, 4) &&
               AU_F(adsp_note_map, param_stride, 8) && AU_F(adsp_note_map, gate_off, 12) &&
               AU_F(adsp_note_map, freq_off, 16) && AU_F(adsp_note_map, vel_off, 20) &&
               AU_F(adsp_note_map, pitch_unit, 24) && sizeof(struct adsp_au_render_event) == 40 &&
               AU_F(adsp_au_render_event, event_sample_time, 8) &&
               AU_F(adsp_au_render_event, event_type, 16) && AU_F(adsp_au_render_event, length, 18) &&
               AU_F(adsp_au_render_event, param_address, 24) &&
               AU_F(adsp_au_render_event, param_value, 32) && AU_F(adsp_au_render_event, midi_data, 36),
               "AUv3/ABI struct layout mismatch with adsp_plugin_leaf_s.aln");
_Static_assert(sizeof(struct adsp_auv3_adapter) == 696 && AU_F(adsp_auv3_adapter, param_bits, 176) &&
               AU_F(adsp_auv3_adapter, param_dirty_mask, 688) &&
               AU_F(adsp_auv3_active_ctx, sample_rate, 32) && AU_F(adsp_auv3_active_ctx, max_frames, 36) &&
               AU_F(adsp_auv3_active_ctx, h_max, 40) && AU_F(adsp_auv3_active_ctx, ring_cap, 44) &&
               AU_F(adsp_auv3_active_ctx, channels_in, 48) && AU_F(adsp_auv3_active_ctx, channels_out, 52) &&
               AU_F(adsp_auv3_active_ctx, in_ptrs, 72) && AU_F(adsp_auv3_active_ctx, out_ptrs, 328) &&
               AU_F(adsp_auv3_active_ctx, voices, 584) && sizeof(struct adsp_au_voice_block) == 792 &&
               AU_F(adsp_au_voice_block, active_voice_mask, 0) &&
               AU_F(adsp_au_voice_block, pending_note_off_mask, 8) &&
               AU_F(adsp_au_voice_block, voice_key, 16) && AU_F(adsp_au_voice_block, voice_ch, 144) &&
               AU_F(adsp_au_voice_block, voice_age, 272) && AU_F(adsp_au_voice_block, age_counter, 784),
               "AUv3 adapter/context layout mismatch with adsp_plugin_leaf_s.aln");
#undef AU_F

_Static_assert(sizeof(struct adsp_au_buffer_list) == aubufferlist_SIZEOF &&
               offsetof(struct adsp_au_buffer_list, num_buffers) == aubufferlist_OFF_count &&
               offsetof(struct adsp_au_buffer_list, buffers) == aubufferlist_OFF_buffers &&
               offsetof(struct adsp_plugin_desc, param_count) == audescriptor_OFF_count &&
               offsetof(struct adsp_plugin_desc, params) == audescriptor_OFF_params,
               "AUv3 view layout mismatch with adsp_auv3_render_leaf_s.aln");

/* The machine owns the scalar state; C gives the event and callback arguments their ABI types. */
struct au_render_state {
  aurender machine;
  struct adsp_event ev;
  const float *chunk_in[ADSP_AU_MAX_CHANS];
  float *chunk_out[ADSP_AU_MAX_CHANS];
  struct { uintptr_t dst, src; int64_t n, kind; } copies[ADSP_AU_MAX_CHANS];
};
_Static_assert(offsetof(struct au_render_state, ev) == aurender_SIZEOF &&
               offsetof(struct au_render_state, chunk_in) == aurender_SIZEOF + 24 &&
               offsetof(struct au_render_state, chunk_out) == aurender_SIZEOF + 280 &&
               offsetof(struct au_render_state, copies) == aurender_SIZEOF + 536 &&
               sizeof(struct au_render_state) == aurender_SIZEOF + 1560,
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
  const uint8_t *params = NULL, *note_map = NULL;
  adsp_s_auv3_buffer_view_ret_t inb = {0}, outb = {0};
  int64_t params_n = 0, note_map_n = 0;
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
        (uint8_t *)ctx, ctx ? sizeof(*ctx) : 0, params, params_n, note_map, note_map_n,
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
          adsp_s_auv3_copy((uint8_t *)s.copies[i].dst, s.copies[i].n,
                           (const uint8_t *)s.copies[i].src, s.copies[i].n, s.copies[i].kind);
        break;
      case 5:
        ev = prefix[m->arg];
        break;
      case 6:
        ev = cur;
        if (cur) cur = cur->next;
        break;
      case 7: {
        const struct adsp_au_render_event **slot = prefix;
        for (; cur && slot != prefix + ADSP_AU_MAX_EVENTS_PER_CALL; cur = cur->next) *slot++ = cur;
        const struct adsp_plugin_desc *desc = ad->desc;
        adsp_s_auv3_param_view_ret_t view = adsp_s_auv3_param_view((const uint8_t *)desc, sizeof(*desc));
        if (desc) {
          params = (const uint8_t *)desc->params;
          note_map = (const uint8_t *)desc->note_map;
          note_map_n = note_map ? sizeof(*desc->note_map) : 0;
        }
        m->prefix_n = slot - prefix;
        m->desc_ok = desc != NULL;
        m->param_count = view.v0;
        params_n = view.v1;
        break;
      }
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
  if (!ad || !output_data) {
    ADSP_RT_SCOPE_LEAVE();
    return ADSP_AU_ERR_PARAM;
  }
  struct adsp_auv3_active_ctx *ctx = __atomic_load_n(&ad->active_ctx, __ATOMIC_ACQUIRE);
  int gap = 0;
  if (!ctx || !adsp_gate_is_ready(&ctx->gate) || adsp_gate_try_enter(&ctx->gate, &gap) != ADSP_GATE_ADMITTED) {
    ADSP_RT_SCOPE_LEAVE();
    return ADSP_AU_ERR_CANNOT_DO;
  }
  int32_t rc = adsp_auv3_render_ctx_c(ad, ctx, base_sample_time, frame_count, event_head, 0, in_opt, output_data);
  adsp_gate_exit(&ctx->gate);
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
