/* ext/audio_rt/apple/adsp_auv3_render_c.c -- Pure C11 real-time AUv3 render helper
 * delegating timestamp clamping, parameter clamp/lookup, buffer validation, and voice
 * management to freestanding Typed Alien-S (`ext/audio_rt/native/adsp_plugin_leaf_s.aln`).
 * Symbol-audited for zero ObjC/ARC/Swift/heap/locks/`__atomic_*` libcalls. */
#define ADSP_AUV3_RENDER_ONLY 1

#include "adsp_auv3.h"
#include "../native/adsp_plugin_leaf_s.h"

#include <stdatomic.h>
#include <string.h>

_Static_assert(ATOMIC_LLONG_LOCK_FREE == 2 && sizeof(float) == 4 && sizeof(void *) == 8 &&
                   ADSP_MAX_PARAMS == 64u && ADSP_MAX_VOICES == 64u && ADSP_AU_EVENT_IMMEDIATE == INT64_MIN &&
                   ADSP_EV_PARAM == 1u && ADSP_EV_FLAG_SINGLE == 0u &&
                   sizeof(struct adsp_au_buffer) == 16 && offsetof(struct adsp_au_buffer, num_channels) == 0 &&
                   offsetof(struct adsp_au_buffer, data_byte_size) == 4 && offsetof(struct adsp_au_buffer, data) == 8 &&
                   sizeof(struct adsp_param_desc) == 40 && offsetof(struct adsp_param_desc, id) == 0 &&
                   offsetof(struct adsp_param_desc, min_val) == 16 && offsetof(struct adsp_param_desc, max_val) == 24 &&
                   offsetof(struct adsp_param_desc, default_val) == 32 &&
                   sizeof(struct adsp_event) == 24 && offsetof(struct adsp_event, kind) == 0 &&
                   offsetof(struct adsp_event, flags) == 2 && offsetof(struct adsp_event, target) == 4 &&
                   offsetof(struct adsp_event, when) == 8 && offsetof(struct adsp_event, group) == 12 &&
                   offsetof(struct adsp_event, value) == 16,
               "AUv3/ABI struct layout mismatch with adsp_plugin_leaf_s.aln");
_Static_assert(sizeof(struct adsp_au_voice_block) == 792 &&
                   offsetof(struct adsp_au_voice_block, active_voice_mask) == 0 &&
                   offsetof(struct adsp_au_voice_block, pending_note_off_mask) == 8 &&
                   offsetof(struct adsp_au_voice_block, voice_key) == 16 &&
                   offsetof(struct adsp_au_voice_block, voice_ch) == 144 &&
                   offsetof(struct adsp_au_voice_block, voice_age) == 272 &&
                   offsetof(struct adsp_au_voice_block, age_counter) == 784,
               "AUv3 struct adsp_au_voice_block layout mismatch with adsp_plugin_leaf_s.aln");

/* Exact IEEE-754 double frequencies (Hz) for MIDI notes 0..127 (verified bit-exact by native_leaf_s_test.aln). */
static const double adsp_au_midi_hz[128] = {
    8.175798915643707,  8.661957218027252,  9.177023997418987,  9.722718241315029,  10.300861153527185, 10.913382232281371, 11.562325709738575, 12.249857374429665,
    12.978271799373285, 13.75,              14.56761754744031,  15.433853164253879, 16.351597831287414, 17.323914436054505, 18.354047994837973, 19.445436482630058,
    20.60172230705437,  21.826764464562743, 23.12465141947715,  24.49971474885933,  25.95654359874657,  27.5,               29.13523509488062,  30.867706328507758,
    32.70319566257483,  34.64782887210901,  36.70809598967595,  38.890872965260115, 41.20344461410874,  43.653528929125486, 46.2493028389543,   48.99942949771866,
    51.91308719749314,  55.0,               58.27047018976124,  61.735412657015516, 65.40639132514966,  69.29565774421802,  73.4161919793519,   77.78174593052023,
    82.40688922821748,  87.30705785825097,  92.4986056779086,   97.99885899543732,  103.82617439498628, 110.0,              116.54094037952248, 123.47082531403103,
    130.8127826502993,  138.59131548843604, 146.8323839587038,  155.56349186104046, 164.81377845643496, 174.61411571650194, 184.9972113558172,  195.99771799087463,
    207.65234878997256, 220.0,              233.08188075904496, 246.94165062806206, 261.6255653005986,  277.1826309768721,  293.6647679174076,  311.1269837220809,
    329.6275569128699,  349.2282314330039,  369.9944227116344,  391.99543598174927, 415.3046975799451,  440.0,              466.1637615180899,  493.8833012561241,
    523.2511306011972,  554.3652619537442,  587.3295358348151,  622.2539674441618,  659.2551138257398,  698.4564628660078,  739.9888454232688,  783.9908719634985,
    830.6093951598903,  880.0,              932.3275230361799,  987.7666025122483,  1046.5022612023945, 1108.7305239074883, 1174.6590716696303, 1244.5079348883237,
    1318.5102276514797, 1396.9129257320155, 1479.9776908465376, 1567.981743926997,  1661.2187903197805, 1760.0,             1864.6550460723597, 1975.5332050244965,
    2093.004522404789,  2217.4610478149766, 2349.3181433392606, 2489.0158697766474, 2637.0204553029594, 2793.825851464031,  2959.955381693075,  3135.963487853994,
    3322.437580639561,  3520.0,             3729.3100921447194, 3951.066410048993,  4186.009044809578,  4434.922095629953,  4698.636286678521,  4978.031739553295,
    5274.040910605919,  5587.651702928062,  5919.91076338615,   6271.926975707988,  6644.875161279122,  7040.0,             7458.620184289439,  7902.132820097986,
    8372.018089619156,  8869.844191259906,  9397.272573357042,  9956.06347910659,   10548.081821211837, 11175.303405856124, 11839.8215267723,   12543.853951415977
};

static inline uint64_t au_f64_to_bits(double v) { uint64_t b = 0u; memcpy(&b, &v, 8u); return b; }
static inline double au_bits_to_f64(uint64_t b) { double v = 0.0; memcpy(&v, &b, 8u); return v; }
static inline int64_t au_pack_ck(int16_t ch, int16_t key) {
  return (int64_t)((uint64_t)(uint16_t)key | ((uint64_t)(uint16_t)ch << 16));
}
static inline uint32_t au_vpid(const struct adsp_note_map *nm, uint32_t v, uint32_t off) {
  return nm->base_param_id + v * nm->param_stride + off;
}

static inline uint32_t au_find_slot(const struct adsp_plugin_desc *desc, uint32_t param_id) {
  if (!desc || !desc->params) return ADSP_MAX_PARAMS;
  uint32_t n = desc->param_count > ADSP_MAX_PARAMS ? ADSP_MAX_PARAMS : desc->param_count;
  return (uint32_t)adsp_s_plg_au_find_slot((const uint8_t *)desc->params, (int64_t)n * 40ll, (int64_t)n, (int64_t)param_id);
}

static inline uint64_t au_clamp_bits(const struct adsp_param_desc *pd, uint64_t vb) {
  return (uint64_t)adsp_s_plg_clamp_bits((int64_t)vb, (int64_t)au_f64_to_bits(pd->min_val),
                                         (int64_t)au_f64_to_bits(pd->max_val), (int64_t)au_f64_to_bits(pd->default_val));
}

static inline int32_t au_push_bits(const struct adsp_kernel_vtable *vt, void *slab,
                                   uint32_t pid, uint64_t val_bits, uint32_t when) {
  struct adsp_event ev;
  (void)adsp_s_plg_fill_param_ev((uint8_t *)&ev, (int64_t)sizeof(ev), (int64_t)pid, (int64_t)when, (int64_t)val_bits);
  return vt->ring_push_n(slab, &ev, 1u);
}

uint32_t adsp_auv3_clamp_event_time(int64_t base_sample_time, uint32_t off, uint32_t chunk, int64_t ev_t) {
  return (uint32_t)adsp_s_plg_au_clamp_time(base_sample_time, (int64_t)off, (int64_t)chunk, ev_t);
}

static void au_drain_pending_note_offs(struct adsp_auv3_active_ctx *ctx, const struct adsp_kernel_vtable *vt,
                                       const struct adsp_note_map *nm, uint32_t pos) {
  if (!nm || ctx->voices.pending_note_off_mask == 0ull) return;
  uint32_t budget = ctx->ring_cap > ADSP_AU_NOTE_OFF_DRAIN_CAP ? ADSP_AU_NOTE_OFF_DRAIN_CAP : ctx->ring_cap;
  uint32_t vc = nm->voice_count > ADSP_MAX_VOICES ? ADSP_MAX_VOICES : nm->voice_count;
  uint32_t drained = 0u;
  for (uint64_t scan = ctx->voices.pending_note_off_mask; scan != 0ull && drained < budget;) {
    uint32_t v = (uint32_t)adsp_s_plg_ctz64((int64_t)scan);
    scan &= scan - 1ull;
    if (v >= vc) {
      ctx->voices.pending_note_off_mask &= ~(1ull << v);
      continue;
    }
    if (au_push_bits(vt, ctx->slab, au_vpid(nm, v, nm->gate_off), 0ull, pos) != ADSP_OK) break;
    ctx->voices.pending_note_off_mask &= ~(1ull << v);
    ctx->voices.active_voice_mask &= ~(1ull << v);
    drained++;
  }
}

static void au_apply_event(struct adsp_auv3_adapter *ad, struct adsp_auv3_active_ctx *ctx,
                           const struct adsp_au_render_event *ev, uint32_t when) {
  const struct adsp_plugin_desc *desc = ad->desc;
  const struct adsp_note_map *nm = desc->note_map;
  if (ev->event_type == ADSP_AU_EV_PARAM || ev->event_type == ADSP_AU_EV_PARAM_RAMP) {
    if (ev->param_address <= UINT32_MAX) {
      uint32_t slot = au_find_slot(desc, (uint32_t)ev->param_address);
      if (slot < desc->param_count) {
        uint64_t cb = au_clamp_bits(&desc->params[slot], au_f64_to_bits((double)ev->param_value));
        __atomic_store_n(&ad->param_bits[slot], cb, __ATOMIC_RELAXED);
        (void)au_push_bits(&ad->vt, ctx->slab, desc->params[slot].id, cb, when);
      }
    }
    return;
  }
  if (ev->event_type != ADSP_AU_EV_MIDI || ev->length < 3u || !nm || nm->voice_count == 0u) return;
  uint8_t status = (uint8_t)(ev->midi_data[0] & 0xF0u);
  uint8_t vel = (uint8_t)(ev->midi_data[2] & 0x7Fu);
  int16_t ch = (int16_t)(ev->midi_data[0] & 0x0Fu);
  int16_t key = (int16_t)(ev->midi_data[1] & 0x7Fu);
  uint8_t *vs = (uint8_t *)&ctx->voices;
  if (status == 0x90u && vel > 0u) {
    uint32_t v = (uint32_t)adsp_s_plg_au_alloc_voice(vs, (int64_t)sizeof(ctx->voices), (int64_t)nm->voice_count);
    (void)adsp_s_plg_au_commit_on(vs, (int64_t)sizeof(ctx->voices), (int64_t)v, au_pack_ck(ch, key));
    double hz = adsp_au_midi_hz[key];
    double pitch = (nm->pitch_unit == ADSP_PITCH_DT_NORM && ctx->sample_rate > 0u) ? (hz / (double)ctx->sample_rate) : hz;
    (void)au_push_bits(&ad->vt, ctx->slab, au_vpid(nm, v, nm->freq_off), au_f64_to_bits(pitch), when);
    if (nm->vel_off != ADSP_PARAM_NONE)
      (void)au_push_bits(&ad->vt, ctx->slab, au_vpid(nm, v, nm->vel_off), au_f64_to_bits((double)vel / 127.0), when);
    (void)au_push_bits(&ad->vt, ctx->slab, au_vpid(nm, v, nm->gate_off), 0x3FF0000000000000ull, when);
  } else if (status == 0x80u || (status == 0x90u && vel == 0u)) {
    uint64_t m = (uint64_t)adsp_s_plg_au_match_midi(vs, (int64_t)sizeof(ctx->voices), (int64_t)nm->voice_count, au_pack_ck(ch, key));
    while (m != 0ull) {
      uint32_t v = (uint32_t)adsp_s_plg_ctz64((int64_t)m);
      m &= m - 1ull;
      if (au_push_bits(&ad->vt, ctx->slab, au_vpid(nm, v, nm->gate_off), 0ull, when) == ADSP_OK) {
        ctx->voices.active_voice_mask &= ~(1ull << v);
      } else {
        ctx->voices.pending_note_off_mask |= (1ull << v);
      }
    }
  }
}

int32_t adsp_auv3_render_ctx_c(struct adsp_auv3_adapter *ad, struct adsp_auv3_active_ctx *ctx,
                               int64_t base_sample_time, uint32_t frame_count,
                               const struct adsp_au_render_event *event_head, int suffix_overflow,
                               const struct adsp_au_buffer_list *in_opt, struct adsp_au_buffer_list *output_data) {
  ADSP_RT_SCOPE_ENTER();
  if (!ad || !ctx || !output_data) goto param_err;
  if (frame_count == 0u) {
    ADSP_RT_SCOPE_LEAVE();
    return ADSP_AU_OK;
  }
  if (frame_count > ctx->h_max) {
    ADSP_RT_SCOPE_LEAVE();
    return ADSP_AU_ERR_TOO_MANY_FRAMES;
  }

  uint32_t need_bytes = frame_count * (uint32_t)sizeof(float);
  /* Validate inputs FIRST, then validate & assign NULL outputs atomically (zero partial mutation on err). */
  if (ctx->channels_in > 0u && in_opt) {
    if (!in_opt->buffers || in_opt->num_buffers < ctx->channels_in ||
        !adsp_s_plg_au_check_in((const uint8_t *)in_opt->buffers, (int64_t)in_opt->num_buffers * 16ll,
                                (int64_t)ctx->channels_in, (int64_t)need_bytes))
      goto param_err;
  }
  if (ctx->channels_out > 0u) {
    if (!output_data->buffers || output_data->num_buffers < ctx->channels_out ||
        !adsp_s_plg_au_prep_out((uint8_t *)output_data->buffers, (int64_t)output_data->num_buffers * 16ll,
                                (const uint8_t *)ctx->out_ptrs, (int64_t)sizeof(ctx->out_ptrs),
                                (int64_t)ctx->channels_out, (int64_t)need_bytes))
      goto param_err;
  }

  const struct adsp_au_render_event *prefix[ADSP_AU_MAX_EVENTS_PER_CALL];
  const struct adsp_au_render_event *cur = event_head;
  uint32_t prefix_n = 0u;
  while (cur && prefix_n < ADSP_AU_MAX_EVENTS_PER_CALL) {
    prefix[prefix_n++] = cur;
    cur = cur->next;
  }
  uint64_t prefix_done[4] = {0ull, 0ull, 0ull, 0ull};
  uint64_t dirty_mask = __atomic_exchange_n(&ad->param_dirty_mask, 0ull, __ATOMIC_ACQUIRE);
  const struct adsp_plugin_desc *desc = ad->desc;
  uint32_t np = desc->param_count > ADSP_MAX_PARAMS ? ADSP_MAX_PARAMS : desc->param_count;

  for (uint32_t off = 0u; off < frame_count;) {
    uint32_t chunk = (frame_count - off) > ctx->max_frames ? ctx->max_frames : (frame_count - off);
    uint32_t pos = 0u;
    if (ad->vt.position(ctx->slab, &pos) != ADSP_OK) goto fail_err;
    au_drain_pending_note_offs(ctx, &ad->vt, desc->note_map, pos);
    while (dirty_mask != 0ull) {
      uint32_t slot = (uint32_t)adsp_s_plg_ctz64((int64_t)dirty_mask);
      dirty_mask &= dirty_mask - 1ull;
      if (slot >= np) continue;
      uint64_t cb = au_clamp_bits(&desc->params[slot], __atomic_load_n(&ad->param_bits[slot], __ATOMIC_RELAXED));
      if (au_push_bits(&ad->vt, ctx->slab, desc->params[slot].id, cb, pos) != ADSP_OK) {
        (void)__atomic_fetch_or(&ad->param_dirty_mask, dirty_mask | (1ull << slot), __ATOMIC_RELEASE);
        dirty_mask = 0ull;
        break;
      }
    }
    int64_t chunk_end = adsp_s_plg_au_chunk_end(base_sample_time, (int64_t)off, (int64_t)chunk);
    int is_last = (off + chunk >= frame_count);
    for (uint32_t ei = 0u; ei < prefix_n; ++ei) {
      if ((prefix_done[ei >> 6] & (1ull << (ei & 63u))) != 0ull) continue;
      const struct adsp_au_render_event *ev = prefix[ei];
      int64_t et = ev->event_sample_time;
      if (et == ADSP_AU_EVENT_IMMEDIATE || et <= chunk_end || is_last) {
        au_apply_event(ad, ctx, ev, pos + adsp_auv3_clamp_event_time(base_sample_time, off, chunk, et));
        prefix_done[ei >> 6] |= (1ull << (ei & 63u));
      }
    }
    const float *chunk_in[ADSP_AU_MAX_CHANS];
    float *chunk_out[ADSP_AU_MAX_CHANS];
    for (uint32_t c = 0u; c < ctx->channels_in; ++c) {
      if (in_opt) {
        const float *src = (const float *)in_opt->buffers[c].data;
        if (src == ctx->in_ptrs[c]) {
          chunk_in[c] = src + off;
        } else {
          memmove(ctx->in_ptrs[c], src + off, (size_t)chunk * sizeof(float));
          chunk_in[c] = ctx->in_ptrs[c];
        }
      } else {
        memset(ctx->in_ptrs[c], 0, (size_t)chunk * sizeof(float));
        chunk_in[c] = ctx->in_ptrs[c];
      }
    }
    for (uint32_t c = 0u; c < ctx->channels_out; ++c) chunk_out[c] = ctx->out_ptrs[c] + off;
    if (ad->vt.process(ctx->slab, ctx->channels_in > 0u ? chunk_in : NULL,
                       ctx->channels_out > 0u ? chunk_out : NULL, chunk) != ADSP_OK)
      goto fail_err;
    for (uint32_t c = 0u; c < ctx->channels_out; ++c) {
      float *dst = (float *)output_data->buffers[c].data;
      if (dst != ctx->out_ptrs[c]) memcpy(dst + off, chunk_out[c], (size_t)chunk * sizeof(float));
    }
    off += chunk;
  }

  if (desc->note_map && desc->note_map->voice_count > 0u) {
    uint8_t *vs = (uint8_t *)&ctx->voices;
    uint32_t visited = ADSP_AU_MAX_EVENTS_PER_CALL;
    while (cur && visited < ADSP_AU_MAX_SUFFIX_SCAN) {
      if (cur->event_type == ADSP_AU_EV_MIDI && cur->length >= 3u) {
        uint8_t st = (uint8_t)(cur->midi_data[0] & 0xF0u);
        uint8_t vel = (uint8_t)(cur->midi_data[2] & 0x7Fu);
        if (st == 0x80u || (st == 0x90u && vel == 0u)) {
          int64_t ck = au_pack_ck((int16_t)(cur->midi_data[0] & 0x0Fu), (int16_t)(cur->midi_data[1] & 0x7Fu));
          (void)adsp_s_plg_au_suffix_arm(vs, (int64_t)sizeof(ctx->voices), (int64_t)desc->note_map->voice_count, ck, 0);
        }
      }
      cur = cur->next;
      visited++;
    }
    if (cur != NULL || suffix_overflow != 0) {
      (void)adsp_s_plg_au_suffix_arm(vs, (int64_t)sizeof(ctx->voices), (int64_t)desc->note_map->voice_count, 0, 1);
    }
  }
  ADSP_RT_SCOPE_LEAVE();
  return ADSP_AU_OK;
param_err:
  ADSP_RT_SCOPE_LEAVE();
  return ADSP_AU_ERR_PARAM;
fail_err:
  ADSP_RT_SCOPE_LEAVE();
  return ADSP_AU_ERR_CANNOT_DO;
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
  uint32_t slot = au_find_slot(ad->desc, param_id);
  if (slot >= ad->desc->param_count) return 0;
  __atomic_store_n(&ad->param_bits[slot], au_clamp_bits(&ad->desc->params[slot], au_f64_to_bits(value)), __ATOMIC_RELAXED);
  (void)__atomic_fetch_or(&ad->param_dirty_mask, 1ull << slot, __ATOMIC_RELEASE);
  return 1;
}

int adsp_auv3_get_param(const struct adsp_auv3_adapter *ad, uint32_t param_id, double *out_value) {
  if (!ad || !ad->desc || !out_value) return 0;
  uint32_t slot = au_find_slot(ad->desc, param_id);
  if (slot >= ad->desc->param_count) return 0;
  *out_value = au_bits_to_f64(__atomic_load_n(&ad->param_bits[slot], __ATOMIC_RELAXED));
  return 1;
}
