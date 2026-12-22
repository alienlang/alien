/* ext/audio_rt/apple/adsp_auv3_render_c.c -- Pure C11 real-time AUv3 render helper
 * (docs/ALIEN-AUDIO-DSP-PHASE3-DESIGN.md section 4.3).
 *
 * Compiled into a standalone object (`adsp_auv3_render_c.o`) and symbol-audited for:
 * - ZERO `objc_msgSend` / `objc_*` / ARC / Swift runtime references;
 * - ZERO heap allocations (`malloc`/`calloc`/`realloc`/`free`);
 * - ZERO locks (`pthread_*`) and ZERO `__atomic_*` libcalls;
 * - Overflow-free checked `add_i64_u32_checked` timestamp clamping (`INT64_MIN`/`INT64_MAX`);
 * - `mData == NULL` scratch output assignment and `pending_note_off_mask` priority drain.
 */
#define ADSP_AUV3_RENDER_ONLY 1

#include "adsp_auv3.h"

#include <stdatomic.h>
#include <string.h>

_Static_assert(ATOMIC_LLONG_LOCK_FREE == 2, "64-bit atomics must be lock-free");

/* Exact IEEE-754 double frequencies (Hz) for MIDI notes 0..127 (zero libm calls on audio thread). */
static const double adsp_au_midi_hz[128] = {
    8.175798915643707,    8.661957218027252,    9.177023997418987,    9.722718241315029,
    10.300861153527185,   10.913382232281371,   11.562325709738575,   12.249857374429665,
    12.978271799373285,   13.75,                14.56761754744031,    15.433853164253879,
    16.351597831287414,   17.323914436054505,   18.354047994837973,   19.445436482630058,
    20.60172230705437,    21.826764464562743,   23.12465141947715,    24.49971474885933,
    25.95654359874657,    27.5,                 29.13523509488062,    30.867706328507758,
    32.70319566257483,    34.64782887210901,    36.70809598967595,    38.890872965260115,
    41.20344461410874,    43.653528929125486,   46.2493028389543,     48.99942949771866,
    51.91308719749314,    55.0,                 58.27047018976124,    61.735412657015516,
    65.40639132514966,    69.29565774421802,    73.4161919793519,     77.78174593052023,
    82.40688922821748,    87.30705785825097,    92.4986056779086,     97.99885899543732,
    103.82617439498628,   110.0,                116.54094037952248,   123.47082531403103,
    130.8127826502993,    138.59131548843604,   146.8323839587038,    155.56349186104046,
    164.81377845643496,   174.61411571650194,   184.9972113558172,    195.99771799087463,
    207.65234878997256,   220.0,                233.08188075904496,   246.94165062806206,
    261.6255653005986,    277.1826309768721,    293.6647679174076,    311.1269837220809,
    329.6275569128699,    349.2282314330039,    369.9944227116344,    391.99543598174927,
    415.3046975799451,    440.0,                466.1637615180899,    493.8833012561241,
    523.2511306011972,    554.3652619537442,    587.3295358348151,    622.2539674441618,
    659.2551138257398,    698.4564628660078,    739.9888454232688,    783.9908719634985,
    830.6093951598903,    880.0,                932.3275230361799,    987.7666025122483,
    1046.5022612023945,   1108.7305239074883,   1174.6590716696303,   1244.5079348883237,
    1318.5102276514797,   1396.9129257320155,   1479.9776908465376,   1567.981743926997,
    1661.2187903197805,   1760.0,               1864.6550460723597,   1975.5332050244965,
    2093.004522404789,    2217.4610478149766,   2349.3181433392606,   2489.0158697766474,
    2637.0204553029594,   2793.825851464031,    2959.955381693075,    3135.963487853994,
    3322.437580639561,    3520.0,               3729.3100921447194,   3951.066410048993,
    4186.009044809578,    4434.922095629953,    4698.636286678521,    4978.031739553295,
    5274.040910605919,    5587.651702928062,    5919.91076338615,     6271.926975707988,
    6644.875161279122,    7040.0,               7458.620184289439,    7902.132820097986,
    8372.018089619156,    8869.844191259906,    9397.272573357042,    9956.06347910659,
    10548.081821211837,   11175.303405856124,   11839.8215267723,     12543.853951415977
};

static inline uint64_t au_f64_to_bits(double v) {
  uint64_t b = 0u;
  memcpy(&b, &v, sizeof(b));
  return b;
}

static inline double au_bits_to_f64(uint64_t b) {
  double v = 0.0;
  memcpy(&v, &b, sizeof(v));
  return v;
}

static inline uint32_t au_ctz64(uint64_t x) {
  return (uint32_t)__builtin_ctzll(x);
}

static uint32_t au_find_slot(const struct adsp_plugin_desc *desc, uint32_t param_id) {
  if (!desc || !desc->params) return ADSP_MAX_PARAMS;
  uint32_t n = desc->param_count;
  if (n > ADSP_MAX_PARAMS) n = ADSP_MAX_PARAMS;
  for (uint32_t i = 0u; i < n; ++i) {
    if (desc->params[i].id == param_id) return i;
  }
  return ADSP_MAX_PARAMS;
}

static inline double au_clamp_param(const struct adsp_param_desc *pd, double v) {
  if (!(v == v)) return pd->default_val;
  if (v < pd->min_val) return pd->min_val;
  if (v > pd->max_val) return pd->max_val;
  return v;
}

static inline uint32_t au_voice_pid(const struct adsp_note_map *nm, uint32_t v, uint32_t off) {
  return nm->base_param_id + v * nm->param_stride + off;
}

static int32_t au_push_param(const struct adsp_kernel_vtable *vt, void *slab,
                             uint32_t pid, double val, uint32_t when) {
  struct adsp_event ev;
  ev.kind = (uint16_t)ADSP_EV_PARAM;
  ev.flags = (uint16_t)ADSP_EV_FLAG_SINGLE;
  ev.target = pid;
  ev.when = when;
  ev.group = 0u;
  ev.value = val;
  return vt->ring_push_n(slab, &ev, 1u);
}

/* Overflow-free two-stage checked timestamp clamp (Phase 3 Design §4.3 & Theorem 14). */
uint32_t adsp_auv3_clamp_event_time(int64_t base_sample_time, uint32_t off, uint32_t chunk, int64_t ev_t) {
  if (chunk <= 1u || ev_t == ADSP_AU_EVENT_IMMEDIATE) return 0u;
  int64_t chunk_start = 0;
  int64_t chunk_end = 0;
  (void)adsp_add_i64_u32_checked(base_sample_time, off, &chunk_start);
  (void)adsp_add_i64_u32_checked(chunk_start, chunk - 1u, &chunk_end);
  if (ev_t <= chunk_start) return 0u;
  if (ev_t >= chunk_end) return chunk - 1u;
  return (uint32_t)((uint64_t)ev_t - (uint64_t)chunk_start);
}

static void au_drain_pending_note_offs(struct adsp_auv3_active_ctx *ctx,
                                       const struct adsp_kernel_vtable *vt,
                                       const struct adsp_note_map *nm, uint32_t pos) {
  if (!nm || ctx->pending_note_off_mask == 0ull) return;
  uint32_t budget = ctx->ring_cap;
  if (budget > ADSP_AU_NOTE_OFF_DRAIN_CAP) budget = ADSP_AU_NOTE_OFF_DRAIN_CAP;
  uint32_t vc = nm->voice_count;
  if (vc > ADSP_MAX_VOICES) vc = ADSP_MAX_VOICES;

  uint32_t drained = 0u;
  uint64_t scan = ctx->pending_note_off_mask;
  while (scan != 0ull && drained < budget) {
    uint32_t v = au_ctz64(scan);
    scan &= ~(1ull << v);
    if (v >= vc) {
      ctx->pending_note_off_mask &= ~(1ull << v);
      continue;
    }
    if (au_push_param(vt, ctx->slab, au_voice_pid(nm, v, nm->gate_off), 0.0, pos) != ADSP_OK) {
      break;
    }
    ctx->pending_note_off_mask &= ~(1ull << v);
    ctx->active_voice_mask &= ~(1ull << v);
    drained++;
  }
}

static uint32_t au_alloc_voice(struct adsp_auv3_active_ctx *ctx, const struct adsp_note_map *nm) {
  uint32_t vc = nm->voice_count;
  if (vc > ADSP_MAX_VOICES) vc = ADSP_MAX_VOICES;
  for (uint32_t v = 0u; v < vc; ++v) {
    if ((ctx->active_voice_mask & (1ull << v)) == 0ull) return v;
  }
  uint32_t best = 0u;
  uint64_t best_age = ctx->voice_age[0];
  for (uint32_t v = 1u; v < vc; ++v) {
    if (ctx->voice_age[v] < best_age) {
      best_age = ctx->voice_age[v];
      best = v;
    }
  }
  return best;
}

static uint64_t au_match_midi_note_off(const struct adsp_auv3_active_ctx *ctx,
                                       const struct adsp_note_map *nm, int16_t ch, int16_t key) {
  uint32_t vc = nm->voice_count;
  if (vc > ADSP_MAX_VOICES) vc = ADSP_MAX_VOICES;
  uint64_t matched = 0ull;
  uint64_t active = ctx->active_voice_mask;
  while (active != 0ull) {
    uint32_t v = au_ctz64(active);
    active &= ~(1ull << v);
    if (v < vc && ctx->voice_ch[v] == ch && ctx->voice_key[v] == key) {
      matched |= (1ull << v);
    }
  }
  return matched;
}

static void au_apply_event(struct adsp_auv3_adapter *ad, struct adsp_auv3_active_ctx *ctx,
                           const struct adsp_au_render_event *ev, uint32_t when) {
  const struct adsp_plugin_desc *desc = ad->desc;
  const struct adsp_note_map *nm = desc->note_map;

  if (ev->event_type == ADSP_AU_EV_PARAM || ev->event_type == ADSP_AU_EV_PARAM_RAMP) {
    if (ev->param_address <= UINT32_MAX) {
      uint32_t slot = au_find_slot(desc, (uint32_t)ev->param_address);
      if (slot < desc->param_count) {
        double val = au_clamp_param(&desc->params[slot], (double)ev->param_value);
        __atomic_store_n(&ad->param_bits[slot], au_f64_to_bits(val), __ATOMIC_RELAXED);
        (void)au_push_param(&ad->vt, ctx->slab, desc->params[slot].id, val, when);
      }
    }
    return;
  }

  if (ev->event_type == ADSP_AU_EV_MIDI && ev->length >= 3u && nm && nm->voice_count > 0u) {
    uint8_t status = (uint8_t)(ev->midi_data[0] & 0xF0u);
    int16_t ch = (int16_t)(ev->midi_data[0] & 0x0Fu);
    int16_t key = (int16_t)(ev->midi_data[1] & 0x7Fu);
    uint8_t vel = (uint8_t)(ev->midi_data[2] & 0x7Fu);

    if (status == 0x90u && vel > 0u) {
      uint32_t v = au_alloc_voice(ctx, nm);
      ctx->voice_key[v] = key;
      ctx->voice_ch[v] = ch;
      ctx->voice_age[v] = ++ctx->age_counter;
      ctx->active_voice_mask |= (1ull << v);
      ctx->pending_note_off_mask &= ~(1ull << v);
      double hz = adsp_au_midi_hz[key];
      double pitch = (nm->pitch_unit == ADSP_PITCH_DT_NORM && ctx->sample_rate > 0u)
                         ? (hz / (double)ctx->sample_rate)
                         : hz;
      (void)au_push_param(&ad->vt, ctx->slab, au_voice_pid(nm, v, nm->freq_off), pitch, when);
      if (nm->vel_off != ADSP_PARAM_NONE) {
        (void)au_push_param(&ad->vt, ctx->slab, au_voice_pid(nm, v, nm->vel_off), (double)vel / 127.0, when);
      }
      (void)au_push_param(&ad->vt, ctx->slab, au_voice_pid(nm, v, nm->gate_off), 1.0, when);
    } else if (status == 0x80u || (status == 0x90u && vel == 0u)) {
      uint64_t matched = au_match_midi_note_off(ctx, nm, ch, key);
      while (matched != 0ull) {
        uint32_t v = au_ctz64(matched);
        matched &= ~(1ull << v);
        if (au_push_param(&ad->vt, ctx->slab, au_voice_pid(nm, v, nm->gate_off), 0.0, when) == ADSP_OK) {
          ctx->active_voice_mask &= ~(1ull << v);
        } else {
          ctx->pending_note_off_mask |= (1ull << v);
        }
      }
    }
  }
}

int32_t adsp_auv3_render_ctx_c(struct adsp_auv3_adapter *ad,
                               struct adsp_auv3_active_ctx *ctx,
                               int64_t base_sample_time,
                               uint32_t frame_count,
                               const struct adsp_au_render_event *event_head,
                               int suffix_overflow,
                               const struct adsp_au_buffer_list *in_opt,
                               struct adsp_au_buffer_list *output_data) {
  ADSP_RT_SCOPE_ENTER();
  if (!ad || !ctx || !output_data) {
    ADSP_RT_SCOPE_LEAVE();
    return ADSP_AU_ERR_PARAM;
  }

  if (frame_count == 0u) {
    ADSP_RT_SCOPE_LEAVE();
    return ADSP_AU_OK;
  }
  if (frame_count > ctx->h_max) {
    ADSP_RT_SCOPE_LEAVE();
    return ADSP_AU_ERR_TOO_MANY_FRAMES;
  }

  uint32_t need_bytes = frame_count * (uint32_t)sizeof(float);
  /* Validate ALL output and input channels before mutating any output_data entry (no partial mutation on param_err). */
  if (ctx->channels_out > 0u) {
    if (!output_data->buffers || output_data->num_buffers < ctx->channels_out) goto param_err;
    for (uint32_t c = 0u; c < ctx->channels_out; ++c) {
      if (output_data->buffers[c].data != NULL && output_data->buffers[c].data_byte_size < need_bytes) {
        goto param_err;
      }
    }
  }
  if (ctx->channels_in > 0u && in_opt) {
    if (!in_opt->buffers || in_opt->num_buffers < ctx->channels_in) goto param_err;
    for (uint32_t c = 0u; c < ctx->channels_in; ++c) {
      if (!in_opt->buffers[c].data || in_opt->buffers[c].data_byte_size < need_bytes) goto param_err;
    }
  }
  if (ctx->channels_out > 0u) {
    for (uint32_t c = 0u; c < ctx->channels_out; ++c) {
      if (output_data->buffers[c].data == NULL) {
        /* Phase 3 Design §4.3: assign preallocated scratch output buffer when host passes mData == NULL. */
        output_data->buffers[c].data = ctx->out_ptrs[c];
        output_data->buffers[c].data_byte_size = need_bytes;
      }
    }
  }

  /* Collect up to 256 prefix event pointers on stack (zero heap allocation). */
  const struct adsp_au_render_event *prefix[ADSP_AU_MAX_EVENTS_PER_CALL];
  uint32_t prefix_n = 0u;
  const struct adsp_au_render_event *cur = event_head;
  while (cur && prefix_n < ADSP_AU_MAX_EVENTS_PER_CALL) {
    prefix[prefix_n++] = cur;
    cur = cur->next;
  }
  uint64_t prefix_done[4] = {0ull, 0ull, 0ull, 0ull};

  uint64_t dirty_mask = __atomic_exchange_n(&ad->param_dirty_mask, 0ull, __ATOMIC_ACQUIRE);
  const struct adsp_plugin_desc *desc = ad->desc;
  uint32_t np = desc->param_count;
  if (np > ADSP_MAX_PARAMS) np = ADSP_MAX_PARAMS;

  uint32_t off = 0u;
  while (off < frame_count) {
    uint32_t chunk = frame_count - off;
    if (chunk > ctx->max_frames) chunk = ctx->max_frames;

    uint32_t pos = 0u;
    if (ad->vt.position(ctx->slab, &pos) != ADSP_OK) goto fail_err;

    /* 1. Priority drain of pending_note_off_mask strictly BEFORE ordinary events. */
    au_drain_pending_note_offs(ctx, &ad->vt, desc->note_map, pos);

    /* 2. Flush coherent dirty shadow params. */
    while (dirty_mask != 0ull) {
      uint32_t slot = au_ctz64(dirty_mask);
      dirty_mask &= ~(1ull << slot);
      if (slot >= np) continue;
      uint64_t bits = __atomic_load_n(&ad->param_bits[slot], __ATOMIC_RELAXED);
      double val = au_clamp_param(&desc->params[slot], au_bits_to_f64(bits));
      if (au_push_param(&ad->vt, ctx->slab, desc->params[slot].id, val, pos) != ADSP_OK) {
        (void)__atomic_fetch_or(&ad->param_dirty_mask, dirty_mask | (1ull << slot), __ATOMIC_RELEASE);
        dirty_mask = 0ull;
        break;
      }
    }

    /* 3. Apply prefix AURenderEvents whose overflow-free checked timestamp belongs to [off, off + chunk). */
    int64_t chunk_end = 0;
    int64_t chunk_start = 0;
    (void)adsp_add_i64_u32_checked(base_sample_time, off, &chunk_start);
    (void)adsp_add_i64_u32_checked(chunk_start, chunk - 1u, &chunk_end);
    int is_last_chunk = (off + chunk >= frame_count);

    for (uint32_t ei = 0u; ei < prefix_n; ++ei) {
      if ((prefix_done[ei >> 6] & (1ull << (ei & 63u))) != 0ull) continue;
      const struct adsp_au_render_event *ev = prefix[ei];
      int64_t et = ev->event_sample_time;
      if (et == ADSP_AU_EVENT_IMMEDIATE || et <= chunk_end || is_last_chunk) {
        uint32_t rel = adsp_auv3_clamp_event_time(base_sample_time, off, chunk, et);
        au_apply_event(ad, ctx, ev, pos + rel);
        prefix_done[ei >> 6] |= (1ull << (ei & 63u));
      }
    }

    /* 4. Point/copy inputs (zero-fill when in_opt == NULL) into disjoint scratch, execute kernel, write outputs. */
    const float *chunk_in[ADSP_AU_MAX_CHANS];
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

    float *chunk_out[ADSP_AU_MAX_CHANS];
    for (uint32_t c = 0u; c < ctx->channels_out; ++c) {
      chunk_out[c] = ctx->out_ptrs[c] + off;
    }

    const float *const *in_arg = (ctx->channels_in > 0u) ? chunk_in : NULL;
    float *const *out_arg = (ctx->channels_out > 0u) ? chunk_out : NULL;
    if (ad->vt.process(ctx->slab, in_arg, out_arg, chunk) != ADSP_OK) goto fail_err;

    for (uint32_t c = 0u; c < ctx->channels_out; ++c) {
      float *dst = (float *)output_data->buffers[c].data;
      if (dst != ctx->out_ptrs[c]) {
        memcpy(dst + off, chunk_out[c], (size_t)chunk * sizeof(float));
      }
    }
    off += chunk;
  }

  /* 5. Bounded type-only suffix scan up to node 2048 for Note Offs; overflow beyond 2048 arms active voices. */
  if (desc->note_map && desc->note_map->voice_count > 0u) {
    if (cur) {
      uint32_t visited = ADSP_AU_MAX_EVENTS_PER_CALL;
      while (cur && visited < ADSP_AU_MAX_SUFFIX_SCAN) {
        if (cur->event_type == ADSP_AU_EV_MIDI && cur->length >= 3u) {
          uint8_t st = (uint8_t)(cur->midi_data[0] & 0xF0u);
          uint8_t vel = (uint8_t)(cur->midi_data[2] & 0x7Fu);
          if (st == 0x80u || (st == 0x90u && vel == 0u)) {
            int16_t ch = (int16_t)(cur->midi_data[0] & 0x0Fu);
            int16_t key = (int16_t)(cur->midi_data[1] & 0x7Fu);
            uint64_t matched = au_match_midi_note_off(ctx, desc->note_map, ch, key);
            ctx->pending_note_off_mask |= (matched != 0ull) ? matched : ctx->active_voice_mask;
          }
        }
        cur = cur->next;
        visited++;
      }
      if (cur != NULL) {
        ctx->pending_note_off_mask |= ctx->active_voice_mask;
      }
    }
    if (suffix_overflow != 0) {
      ctx->pending_note_off_mask |= ctx->active_voice_mask;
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

int32_t adsp_auv3_render_c_locked(struct adsp_auv3_adapter *ad,
                                  struct adsp_auv3_active_ctx *ctx,
                                  int64_t base_sample_time,
                                  uint32_t frame_count,
                                  const struct adsp_au_render_event *event_head,
                                  const struct adsp_au_buffer_list *in_opt,
                                  struct adsp_au_buffer_list *output_data) {
  return adsp_auv3_render_ctx_c(ad, ctx, base_sample_time, frame_count, event_head, 0, in_opt, output_data);
}

int32_t adsp_auv3_render_c(struct adsp_auv3_adapter *ad,
                           int64_t base_sample_time,
                           uint32_t frame_count,
                           const struct adsp_au_render_event *event_head,
                           const struct adsp_au_buffer_list *in_opt,
                           struct adsp_au_buffer_list *output_data) {
  ADSP_RT_SCOPE_ENTER();
  if (!ad || !output_data) {
    ADSP_RT_SCOPE_LEAVE();
    return ADSP_AU_ERR_PARAM;
  }
  struct adsp_auv3_active_ctx *ctx = __atomic_load_n(&ad->active_ctx, __ATOMIC_ACQUIRE);
  if (!ctx || !adsp_gate_is_ready(&ctx->gate)) {
    ADSP_RT_SCOPE_LEAVE();
    return ADSP_AU_ERR_CANNOT_DO;
  }
  int gap = 0;
  if (adsp_gate_try_enter(&ctx->gate, &gap) != ADSP_GATE_ADMITTED) {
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
  double val = au_clamp_param(&ad->desc->params[slot], value);
  __atomic_store_n(&ad->param_bits[slot], au_f64_to_bits(val), __ATOMIC_RELAXED);
  (void)__atomic_fetch_or(&ad->param_dirty_mask, 1ull << slot, __ATOMIC_RELEASE);
  return 1;
}

int adsp_auv3_get_param(const struct adsp_auv3_adapter *ad, uint32_t param_id, double *out_value) {
  if (!ad || !ad->desc || !out_value) return 0;
  uint32_t slot = au_find_slot(ad->desc, param_id);
  if (slot >= ad->desc->param_count) return 0;
  uint64_t bits = __atomic_load_n(&ad->param_bits[slot], __ATOMIC_RELAXED);
  *out_value = au_bits_to_f64(bits);
  return 1;
}
