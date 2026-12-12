/* ext/audio_rt/clap/adsp_clap_adapter.c -- zero-dependency MIT CLAP v1.2 real-time audio plugin adapter
 * (docs/ALIEN-AUDIO-DSP-PHASE3-DESIGN.md section 4.2). */
#include "adsp_clap_adapter.h"

#include <math.h>
#include <stdatomic.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

_Static_assert(ATOMIC_LLONG_LOCK_FREE == 2, "64-bit atomics must be lock-free");

/* Exact IEEE-754 double frequencies (Hz) for MIDI notes 0..127 (A4 = MIDI 69 = 440.0 Hz); zero libm calls on audio thread. */
static const double adsp_midi_hz[128] = {
    8.175798915643707,    8.661957218027252,    9.177023997418988,    9.722718241315029,
    10.300861153527183,   10.913382232281371,   11.562325709738575,   12.249857374429665,
    12.978271799373285,   13.75,                14.567617547440308,   15.433853164253881,
    16.351597831287414,   17.323914436054505,   18.354047994837977,   19.445436482630058,
    20.601722307054366,   21.826764464562742,   23.12465141947715,    24.49971474885933,
    25.95654359874657,    27.5,                 29.13523509488062,    30.86770632850775,
    32.70319566257483,    34.64782887210901,    36.70809598967594,    38.890872965260115,
    41.20344461410874,    43.653528929125486,   46.2493028389543,     48.999429497718666,
    51.91308719749314,    55.0,                 58.27047018976124,    61.7354126570155,
    65.40639132514966,    69.29565774421802,    73.41619197935188,    77.78174593052023,
    82.4068892282175,     87.30705785825097,    92.4986056779086,     97.99885899543733,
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
    1661.2187903197805,   1760.0,               1864.6550460723597,   1975.533205024496,
    2093.004522404789,    2217.4610478149766,   2349.31814333926,     2489.0158697766474,
    2637.02045530296,     2793.825851464031,    2959.955381693075,    3135.9634878539946,
    3322.437580639561,    3520.0,               3729.3100921447194,   3951.066410048992,
    4186.009044809578,    4434.922095629953,    4698.63628667852,     4978.031739553295,
    5274.04091060592,     5587.651702928062,    5919.91076338615,     6271.926975707989,
    6644.875161279122,    7040.0,               7458.620184289437,    7902.132820097988,
    8372.018089619156,    8869.844191259906,    9397.272573357044,    9956.06347910659,
    10548.081821211836,   11175.303405856126,   11839.8215267723,     12543.853951415975
};

static inline uint64_t adsp_f64_to_bits(double v) {
  uint64_t b = 0u;
  memcpy(&b, &v, sizeof(b));
  return b;
}

static inline double adsp_bits_to_f64(uint64_t b) {
  double v = 0.0;
  memcpy(&v, &b, sizeof(v));
  return v;
}

static inline uint32_t adsp_ctz64(uint64_t x) {
  return (uint32_t)__builtin_ctzll(x);
}

/* Per-activation context holding single-use gate + slab + scratch + audio-thread voice state.
 * Pushed to `retired_list` on `deactivate()` and freed ONLY in `destroy()` (zero UAF even on paused load-before-enter). */
struct adsp_active_ctx {
  struct adsp_gate gate;
  void *slab;
  uint32_t slab_bytes;
  int slab_mlocked;
  uint32_t sample_rate;
  uint32_t max_frames;
  uint32_t ring_cap;
  uint32_t channels_in;
  uint32_t channels_out;

  /* Preallocated disjoint planar scratch channels (each `max_frames` floats; prevents in-place aliasing). */
  float *in_scratch_mem;
  float *out_scratch_mem;
  float *in_ptrs[32];
  float *out_ptrs[32];

  /* Audio-thread-owned voice allocator & priority pending Note-Off mask (zero kernel ABI changes).
   * Atomic relaxed storage prevents C11 data races with concurrent diagnostic getter reads. */
  _Atomic uint64_t active_voice_mask;
  _Atomic uint64_t pending_note_off_mask;
  int16_t voice_key[ADSP_MAX_VOICES];
  int16_t voice_ch[ADSP_MAX_VOICES];
  int32_t voice_note_id[ADSP_MAX_VOICES];
  uint64_t voice_age[ADSP_MAX_VOICES];
  uint64_t age_counter;

  struct adsp_active_ctx *retired_next;
};

struct adsp_clap_adapter {
  clap_plugin_t plugin;
  struct adsp_kernel_vtable vt;
  const struct adsp_plugin_desc *desc;
  const clap_host_t *host;
  uint64_t quiesce_timeout_ns;

  /* Atomic publication of currently active context (NULL when deactivated). */
  _Atomic(struct adsp_active_ctx *) active_ctx;
  struct adsp_active_ctx *retired_list;

  /* Lock-free shadow parameter table indexed strictly by descriptor `slot_idx in [0, param_count)`. */
  _Atomic uint64_t param_bits[ADSP_MAX_PARAMS];
  _Atomic uint64_t param_dirty_mask;

  /* Optional test hook invoked between `active_ctx` load and `adsp_gate_try_enter` (NULL in production). */
  adsp_clap_load_hook_fn load_hook;
  void *load_hook_user;
};

/* Map arbitrary kernel `param_id` -> descriptor `slot_idx`, or `ADSP_MAX_PARAMS` if absent. */
static uint32_t adsp_find_param_slot(const struct adsp_plugin_desc *desc, uint32_t param_id) {
  if (!desc || !desc->params) return ADSP_MAX_PARAMS;
  uint32_t n = desc->param_count;
  if (n > ADSP_MAX_PARAMS) n = ADSP_MAX_PARAMS;
  for (uint32_t i = 0u; i < n; ++i) {
    if (desc->params[i].id == param_id) return i;
  }
  return ADSP_MAX_PARAMS;
}

static inline double adsp_clamp_param(const struct adsp_param_desc *pd, double v) {
  if (!(v == v)) return pd->default_val; /* NaN -> default */
  if (v < pd->min_val) return pd->min_val;
  if (v > pd->max_val) return pd->max_val;
  return v;
}

static inline uint32_t adsp_voice_param_id(const struct adsp_note_map *nm, uint32_t v, uint32_t off) {
  return nm->base_param_id + v * nm->param_stride + off;
}

static inline void adsp_fill_param_ev(struct adsp_event *ev, uint32_t param_id,
                                      double value, uint32_t when) {
  ev->kind = (uint16_t)ADSP_EV_PARAM;
  ev->flags = (uint16_t)ADSP_EV_FLAG_SINGLE;
  ev->target = param_id;
  ev->when = when;
  ev->group = 0u;
  ev->value = value;
}

static int32_t adsp_push_one_param(const struct adsp_kernel_vtable *vt, void *slab,
                                   uint32_t param_id, double value, uint32_t when) {
  struct adsp_event ev;
  adsp_fill_param_ev(&ev, param_id, value, when);
  return vt->ring_push_n(slab, &ev, 1u);
}

/* Binary-compatible CLAP v1.2 `clap_event_note_expression_t` layout (MIT License). */
struct adsp_clap_event_note_expr {
  clap_event_header_t header;
  int32_t expression_id;
  int32_t note_id;
  int16_t port_index;
  int16_t channel;
  int16_t key;
  double value;
};

/* Drain up to `E <= min(ring_cap, 16)` pending Note-Offs at the start of a chunk (strictly BEFORE ordinary events).
 * Clears bit `v` ONLY on `ADSP_OK`; preserves mask unchanged on any `ADSP_ERR_*` so zero releases are lost! */
static void adsp_drain_pending_note_offs(struct adsp_active_ctx *ctx, const struct adsp_kernel_vtable *vt,
                                         const struct adsp_note_map *nm, uint32_t pos) {
  uint64_t pending = atomic_load_explicit(&ctx->pending_note_off_mask, memory_order_relaxed);
  if (!nm || pending == 0ull) return;
  uint32_t budget = ctx->ring_cap;
  if (budget > ADSP_SHIM_NOTE_OFF_DRAIN_CAP) budget = ADSP_SHIM_NOTE_OFF_DRAIN_CAP;
  uint32_t max_v = nm->voice_count;
  if (max_v > ADSP_MAX_VOICES) max_v = ADSP_MAX_VOICES;

  uint64_t active = atomic_load_explicit(&ctx->active_voice_mask, memory_order_relaxed);
  uint32_t drained = 0u;
  uint64_t scan = pending;
  while (scan != 0ull && drained < budget) {
    uint32_t v = adsp_ctz64(scan);
    scan &= ~(1ull << v);
    if (v >= max_v) {
      pending &= ~(1ull << v);
      continue;
    }
    uint32_t gate_id = adsp_voice_param_id(nm, v, nm->gate_off);
    int32_t rc = adsp_push_one_param(vt, ctx->slab, gate_id, 0.0, pos);
    if (rc != ADSP_OK) {
      /* Preserve bit `v` and all remaining bits for the next chunk! */
      break;
    }
    pending &= ~(1ull << v);
    active &= ~(1ull << v);
    drained++;
  }
  atomic_store_explicit(&ctx->pending_note_off_mask, pending, memory_order_relaxed);
  atomic_store_explicit(&ctx->active_voice_mask, active, memory_order_relaxed);
}

/* Allocate a voice index in `[0, voice_count)` (preferring inactive voice, else stealing oldest). */
static uint32_t adsp_alloc_voice(struct adsp_active_ctx *ctx, const struct adsp_note_map *nm) {
  uint32_t vc = nm->voice_count;
  if (vc > ADSP_MAX_VOICES) vc = ADSP_MAX_VOICES;
  uint64_t active = atomic_load_explicit(&ctx->active_voice_mask, memory_order_relaxed);
  for (uint32_t v = 0u; v < vc; ++v) {
    if ((active & (1ull << v)) == 0ull) return v;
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

/* Compute bitmask of active voices matching a CLAP Note Off / Note Choke event. */
static uint64_t adsp_match_note_off(const struct adsp_active_ctx *ctx, const struct adsp_note_map *nm,
                                    const clap_event_note_t *ne) {
  uint32_t vc = nm->voice_count;
  if (vc > ADSP_MAX_VOICES) vc = ADSP_MAX_VOICES;
  uint64_t mask = 0ull;
  uint64_t active = atomic_load_explicit(&ctx->active_voice_mask, memory_order_relaxed);
  while (active != 0ull) {
    uint32_t v = adsp_ctz64(active);
    active &= ~(1ull << v);
    if (v >= vc) continue;
    int match = 0;
    if (ne->note_id >= 0) {
      match = (ctx->voice_note_id[v] == ne->note_id);
    } else {
      int ch_ok = (ne->channel < 0) || (ctx->voice_ch[v] == ne->channel);
      int key_ok = (ne->key < 0) || (ctx->voice_key[v] == ne->key);
      match = ch_ok && key_ok;
    }
    if (match) mask |= (1ull << v);
  }
  return mask;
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
    uint32_t slot = adsp_find_param_slot(desc, pe.param_id);
    if (slot < desc->param_count) {
      double clamped = adsp_clamp_param(&desc->params[slot], pe.value);
      atomic_store_explicit(&ad->param_bits[slot], adsp_f64_to_bits(clamped), memory_order_relaxed);
      (void)adsp_push_one_param(&ad->vt, ctx->slab, desc->params[slot].id, clamped, when);
    }
    return;
  }

  if (!nm || nm->voice_count == 0u) return;

  if (hdr->type == CLAP_EVENT_NOTE_ON && hdr->size >= sizeof(clap_event_note_t)) {
    clap_event_note_t ne;
    memcpy(&ne, hdr, sizeof(ne));
    uint32_t v = adsp_alloc_voice(ctx, nm);

    int k = (ne.key < 0) ? 0 : (ne.key > 127 ? 127 : ne.key);
    double hz = adsp_midi_hz[k];
    double pitch = (nm->pitch_unit == ADSP_PITCH_DT_NORM && ctx->sample_rate > 0u)
                       ? (hz / (double)ctx->sample_rate)
                       : hz;

    struct adsp_event batch[4];
    uint32_t cnt = 0u;
    adsp_fill_param_ev(&batch[cnt++], adsp_voice_param_id(nm, v, nm->freq_off), pitch, when);
    if (nm->vel_off != ADSP_PARAM_NONE) {
      double vel = !(ne.velocity == ne.velocity) ? 0.0
                   : ((ne.velocity < 0.0) ? 0.0 : (ne.velocity > 1.0 ? 1.0 : ne.velocity));
      adsp_fill_param_ev(&batch[cnt++], adsp_voice_param_id(nm, v, nm->vel_off), vel, when);
    }
    adsp_fill_param_ev(&batch[cnt++], adsp_voice_param_id(nm, v, nm->gate_off), 1.0, when);

    /* Atomic all-or-nothing submission: never mutate voice state or leave half-applied freq without gate! */
    int32_t rc = ad->vt.ring_push_n(ctx->slab, batch, cnt);
    if (rc == ADSP_OK) {
      ctx->voice_key[v] = ne.key;
      ctx->voice_ch[v] = ne.channel;
      ctx->voice_note_id[v] = ne.note_id;
      ctx->voice_age[v] = ++ctx->age_counter;
      uint64_t active = atomic_load_explicit(&ctx->active_voice_mask, memory_order_relaxed);
      uint64_t pending = atomic_load_explicit(&ctx->pending_note_off_mask, memory_order_relaxed);
      atomic_store_explicit(&ctx->active_voice_mask, active | (1ull << v), memory_order_relaxed);
      atomic_store_explicit(&ctx->pending_note_off_mask, pending & ~(1ull << v), memory_order_relaxed);
    }
    return;
  }

  if ((hdr->type == CLAP_EVENT_NOTE_OFF || hdr->type == CLAP_EVENT_NOTE_CHOKE) &&
      hdr->size >= sizeof(clap_event_note_t)) {
    clap_event_note_t ne;
    memcpy(&ne, hdr, sizeof(ne));
    uint64_t matched = adsp_match_note_off(ctx, nm, &ne);
    uint64_t active = atomic_load_explicit(&ctx->active_voice_mask, memory_order_relaxed);
    uint64_t pending = atomic_load_explicit(&ctx->pending_note_off_mask, memory_order_relaxed);
    while (matched != 0ull) {
      struct adsp_event batch[4];
      uint32_t batch_v[4];
      uint32_t cnt = 0u;
      uint64_t batch_mask = 0ull;
      while (matched != 0ull && cnt < 4u) {
        uint32_t v = adsp_ctz64(matched);
        matched &= ~(1ull << v);
        batch_mask |= (1ull << v);
        batch_v[cnt] = v;
        adsp_fill_param_ev(&batch[cnt++], adsp_voice_param_id(nm, v, nm->gate_off), 0.0, when);
      }
      int32_t rc = ad->vt.ring_push_n(ctx->slab, batch, cnt);
      if (rc == ADSP_OK) {
        active &= ~batch_mask;
        pending &= ~batch_mask;
      } else if (rc == ADSP_ERR_ARG && cnt > 1u) {
        /* Kernel group_cap < cnt: degrade gracefully to per-voice single pushes without losing releases. */
        for (uint32_t j = 0u; j < cnt; ++j) {
          uint64_t bit = 1ull << batch_v[j];
          if (ad->vt.ring_push_n(ctx->slab, &batch[j], 1u) == ADSP_OK) {
            active &= ~bit;
            pending &= ~bit;
          } else {
            pending |= bit;
          }
        }
      } else {
        /* Atomic batch failed -> record all voices in pending_note_off_mask so zero releases are lost! */
        pending |= batch_mask;
      }
    }
    atomic_store_explicit(&ctx->active_voice_mask, active, memory_order_relaxed);
    atomic_store_explicit(&ctx->pending_note_off_mask, pending, memory_order_relaxed);
    return;
  }

  if (hdr->type == CLAP_EVENT_NOTE_EXPRESSION &&
      hdr->size >= sizeof(struct adsp_clap_event_note_expr) &&
      nm->vel_off != ADSP_PARAM_NONE) {
    struct adsp_clap_event_note_expr ex;
    memcpy(&ex, hdr, sizeof(ex));
    if (ex.expression_id == 0) { /* CLAP_NOTE_EXPRESSION_VOLUME */
      clap_event_note_t match_ne;
      memset(&match_ne, 0, sizeof(match_ne));
      match_ne.note_id = ex.note_id;
      match_ne.port_index = ex.port_index;
      match_ne.channel = ex.channel;
      match_ne.key = ex.key;
      double vel = !(ex.value == ex.value) ? 0.0
                   : ((ex.value < 0.0) ? 0.0 : (ex.value > 1.0 ? 1.0 : ex.value));
      uint64_t matched = adsp_match_note_off(ctx, nm, &match_ne);
      while (matched != 0ull) {
        struct adsp_event batch[4];
        uint32_t cnt = 0u;
        while (matched != 0ull && cnt < 4u) {
          uint32_t v = adsp_ctz64(matched);
          matched &= ~(1ull << v);
          adsp_fill_param_ev(&batch[cnt++], adsp_voice_param_id(nm, v, nm->vel_off), vel, when);
        }
        int32_t rc = ad->vt.ring_push_n(ctx->slab, batch, cnt);
        if (rc == ADSP_ERR_ARG && cnt > 1u) {
          for (uint32_t j = 0u; j < cnt; ++j) {
            (void)ad->vt.ring_push_n(ctx->slab, &batch[j], 1u);
          }
        }
      }
    }
  }
}

/* ---- CLAP Plugin Lifecycle & RT Process Callbacks ---- */

static bool adsp_clap_init(const clap_plugin_t *plugin) {
  (void)plugin;
  return true;
}

static void adsp_clap_deactivate(const clap_plugin_t *plugin) {
  if (!plugin || !plugin->plugin_data) return;
  struct adsp_clap_adapter *ad = (struct adsp_clap_adapter *)plugin->plugin_data;
  struct adsp_active_ctx *ctx = atomic_exchange_explicit(&ad->active_ctx, NULL, memory_order_acq_rel);
  if (!ctx) return;

  if (adsp_gate_close_and_wait(&ctx->gate, ad->quiesce_timeout_ns) == 1) {
    adsp_slab_free(ctx->slab, ctx->slab_bytes, ctx->slab_mlocked);
    ctx->slab = NULL;
    free(ctx->in_scratch_mem);
    ctx->in_scratch_mem = NULL;
    free(ctx->out_scratch_mem);
    ctx->out_scratch_mem = NULL;
  }
  /* Always keep `ctx` struct itself on `retired_list` until `destroy()` -> zero UAF on paused load-before-enter! */
  ctx->retired_next = ad->retired_list;
  ad->retired_list = ctx;
}

static void adsp_clap_destroy(const clap_plugin_t *plugin) {
  if (!plugin || !plugin->plugin_data) return;
  struct adsp_clap_adapter *ad = (struct adsp_clap_adapter *)plugin->plugin_data;
  adsp_clap_deactivate(plugin);
  struct adsp_active_ctx *r = ad->retired_list;
  while (r) {
    struct adsp_active_ctx *next = r->retired_next;
    free(r);
    r = next;
  }
  ad->retired_list = NULL;
  free(ad);
}

static bool adsp_clap_activate(const clap_plugin_t *plugin, double sample_rate,
                               uint32_t min_frames_count, uint32_t max_frames_count) {
  (void)min_frames_count;
  (void)max_frames_count;
  if (!plugin || !plugin->plugin_data) return false;
  struct adsp_clap_adapter *ad = (struct adsp_clap_adapter *)plugin->plugin_data;
  if (!(sample_rate >= 1.0 && sample_rate <= 384000.0)) return false;
  uint32_t sr = (uint32_t)(sample_rate + 0.5);

  /* Cleanly retire any previous active context before allocating a fresh one. */
  adsp_clap_deactivate(plugin);

  struct adsp_active_ctx *ctx = (struct adsp_active_ctx *)calloc(1u, sizeof(*ctx));
  if (!ctx) return false;
  adsp_gate_init(&ctx->gate);
  atomic_store_explicit(&ctx->active_voice_mask, 0ull, memory_order_relaxed);
  atomic_store_explicit(&ctx->pending_note_off_mask, 0ull, memory_order_relaxed);

  ctx->slab_bytes = ad->vt.slab_bytes();
  uint32_t slab_align = ad->vt.slab_align();
  ctx->max_frames = ad->vt.max_frames();
  ctx->ring_cap = ad->vt.ring_capacity();
  ctx->channels_in = ad->vt.channels_in();
  ctx->channels_out = ad->vt.channels_out();
  ctx->sample_rate = sr;

  if (ctx->channels_in > 32u || ctx->channels_out > 32u || ctx->max_frames == 0u) {
    free(ctx);
    return false;
  }

  ctx->slab = adsp_slab_alloc(ctx->slab_bytes, slab_align, &ctx->slab_mlocked);
  if (!ctx->slab) {
    free(ctx);
    return false;
  }

  if (ctx->channels_in > 0u) {
    ctx->in_scratch_mem = (float *)calloc((size_t)ctx->channels_in * (size_t)ctx->max_frames, sizeof(float));
    if (!ctx->in_scratch_mem) {
      adsp_slab_free(ctx->slab, ctx->slab_bytes, ctx->slab_mlocked);
      free(ctx);
      return false;
    }
    for (uint32_t c = 0u; c < ctx->channels_in; ++c) {
      ctx->in_ptrs[c] = ctx->in_scratch_mem + (size_t)c * (size_t)ctx->max_frames;
    }
  }
  if (ctx->channels_out > 0u) {
    ctx->out_scratch_mem = (float *)calloc((size_t)ctx->channels_out * (size_t)ctx->max_frames, sizeof(float));
    if (!ctx->out_scratch_mem) {
      free(ctx->in_scratch_mem);
      adsp_slab_free(ctx->slab, ctx->slab_bytes, ctx->slab_mlocked);
      free(ctx);
      return false;
    }
    for (uint32_t c = 0u; c < ctx->channels_out; ++c) {
      ctx->out_ptrs[c] = ctx->out_scratch_mem + (size_t)c * (size_t)ctx->max_frames;
    }
  }

  if (ad->vt.init(ctx->slab, sr) != ADSP_OK || ad->vt.prefault(ctx->slab) != ADSP_OK) {
    free(ctx->in_scratch_mem);
    free(ctx->out_scratch_mem);
    adsp_slab_free(ctx->slab, ctx->slab_bytes, ctx->slab_mlocked);
    free(ctx);
    return false;
  }

  /* Replay current shadow parameter values onto the newly initialized slab before opening gate. */
  uint32_t np = ad->desc->param_count;
  if (np > ADSP_MAX_PARAMS) np = ADSP_MAX_PARAMS;
  for (uint32_t s = 0u; s < np; ++s) {
    uint64_t bits = atomic_load_explicit(&ad->param_bits[s], memory_order_relaxed);
    (void)ad->vt.param_set(ctx->slab, ad->desc->params[s].id, adsp_bits_to_f64(bits));
  }
  (void)atomic_exchange_explicit(&ad->param_dirty_mask, 0ull, memory_order_acquire);

  /* For polyphonic synths, silence all voice gates initially until Note On arrives. */
  if (ad->desc->note_map) {
    const struct adsp_note_map *nm = ad->desc->note_map;
    uint32_t vc = nm->voice_count;
    if (vc > ADSP_MAX_VOICES) vc = ADSP_MAX_VOICES;
    for (uint32_t v = 0u; v < vc; ++v) {
      (void)ad->vt.param_set(ctx->slab, adsp_voice_param_id(nm, v, nm->gate_off), 0.0);
    }
  }

  adsp_gate_publish_ready(&ctx->gate);
  (void)adsp_gate_open(&ctx->gate);
  atomic_store_explicit(&ad->active_ctx, ctx, memory_order_release);
  return true;
}

static bool adsp_clap_start_processing(const clap_plugin_t *plugin) {
  (void)plugin;
  return true;
}

static void adsp_clap_stop_processing(const clap_plugin_t *plugin) {
  (void)plugin;
}

static void adsp_clap_reset(const clap_plugin_t *plugin) {
  if (!plugin || !plugin->plugin_data) return;
  struct adsp_clap_adapter *ad = (struct adsp_clap_adapter *)plugin->plugin_data;
  struct adsp_active_ctx *ctx = atomic_load_explicit(&ad->active_ctx, memory_order_acquire);
  if (!ctx || !adsp_gate_is_ready(&ctx->gate)) return;
  int gap = 0;
  if (adsp_gate_try_enter(&ctx->gate, &gap) != ADSP_GATE_ADMITTED) return;
  (void)ad->vt.init(ctx->slab, ctx->sample_rate);
  atomic_store_explicit(&ctx->active_voice_mask, 0ull, memory_order_relaxed);
  atomic_store_explicit(&ctx->pending_note_off_mask, 0ull, memory_order_relaxed);
  ctx->age_counter = 0ull;
  memset(ctx->voice_age, 0, sizeof(ctx->voice_age));
  (void)atomic_exchange_explicit(&ad->param_dirty_mask, 0ull, memory_order_acq_rel);
  if (ad->desc->note_map) {
    const struct adsp_note_map *nm = ad->desc->note_map;
    uint32_t vc = nm->voice_count;
    if (vc > ADSP_MAX_VOICES) vc = ADSP_MAX_VOICES;
    for (uint32_t v = 0u; v < vc; ++v) {
      (void)ad->vt.param_set(ctx->slab, nm->base_param_id + v * nm->param_stride + nm->gate_off, 0.0);
    }
  }
  uint32_t np = ad->desc->param_count;
  if (np > ADSP_MAX_PARAMS) np = ADSP_MAX_PARAMS;
  for (uint32_t s = 0u; s < np; ++s) {
    uint64_t bits = atomic_load_explicit(&ad->param_bits[s], memory_order_relaxed);
    (void)ad->vt.param_set(ctx->slab, ad->desc->params[s].id, adsp_bits_to_f64(bits));
  }
  adsp_gate_exit(&ctx->gate);
}

static clap_process_status adsp_clap_process(const clap_plugin_t *plugin, const clap_process_t *proc) {
  ADSP_RT_SCOPE_ENTER();
  if (!plugin || !plugin->plugin_data || !proc) {
    ADSP_RT_SCOPE_LEAVE();
    return CLAP_PROCESS_ERROR;
  }
  struct adsp_clap_adapter *ad = (struct adsp_clap_adapter *)plugin->plugin_data;
  struct adsp_active_ctx *ctx = atomic_load_explicit(&ad->active_ctx, memory_order_acquire);

  /* Optional deterministic test hook right between load and gate_try_enter (NULL in production). */
  if (ad->load_hook) {
    ad->load_hook(ad->load_hook_user);
  }

  if (!ctx || !adsp_gate_is_ready(&ctx->gate)) {
    ADSP_RT_SCOPE_LEAVE();
    return CLAP_PROCESS_ERROR;
  }

  int gap = 0;
  if (adsp_gate_try_enter(&ctx->gate, &gap) != ADSP_GATE_ADMITTED) {
    ADSP_RT_SCOPE_LEAVE();
    return CLAP_PROCESS_ERROR;
  }

  uint32_t frames = proc->frames_count;
  if (frames == 0u) {
    adsp_gate_exit(&ctx->gate);
    ADSP_RT_SCOPE_LEAVE();
    return CLAP_PROCESS_CONTINUE;
  }

  /* Validate audio buffers: reject NULL buffers and `data64`-only buffers cleanly. */
  const clap_audio_buffer_t *ab_in = NULL;
  clap_audio_buffer_t *ab_out = NULL;
  if (ctx->channels_in > 0u) {
    if (proc->audio_inputs_count == 0u || !proc->audio_inputs) goto err_exit;
    ab_in = &proc->audio_inputs[0];
    if (!ab_in->data32 || ab_in->channel_count < ctx->channels_in) goto err_exit;
    for (uint32_t c = 0u; c < ctx->channels_in; ++c) {
      if (!ab_in->data32[c]) goto err_exit;
    }
  }
  if (ctx->channels_out > 0u) {
    if (proc->audio_outputs_count == 0u || !proc->audio_outputs) goto err_exit;
    ab_out = &proc->audio_outputs[0];
    if (!ab_out->data32 || ab_out->channel_count < ctx->channels_out) goto err_exit;
    for (uint32_t c = 0u; c < ctx->channels_out; ++c) {
      if (!ab_out->data32[c]) goto err_exit;
    }
  }

  /* Acquire coherent dirty shadow parameters once per process() call (indexed by slot_idx in 0..param_count-1). */
  uint64_t dirty_mask = atomic_exchange_explicit(&ad->param_dirty_mask, 0ull, memory_order_acquire);

  const clap_input_events_t *in_evs = proc->in_events;
  uint32_t in_count = (in_evs && in_evs->size && in_evs->get) ? in_evs->size(in_evs) : 0u;
  uint32_t prefix_n = (in_count < ADSP_SHIM_MAX_EVENTS_PER_CALL) ? in_count : ADSP_SHIM_MAX_EVENTS_PER_CALL;
  uint64_t prefix_done[4] = {0ull, 0ull, 0ull, 0ull};

  const struct adsp_plugin_desc *desc = ad->desc;
  uint32_t np = desc->param_count;
  if (np > ADSP_MAX_PARAMS) np = ADSP_MAX_PARAMS;

  uint32_t off = 0u;
  while (off < frames) {
    uint32_t chunk = frames - off;
    if (chunk > ctx->max_frames) chunk = ctx->max_frames;

    uint32_t pos = 0u;
    if (ad->vt.position(ctx->slab, &pos) != ADSP_OK) goto err_exit;

    /* 1. Priority monotonic drain of pending_note_off_mask strictly BEFORE ordinary events! */
    adsp_drain_pending_note_offs(ctx, &ad->vt, desc->note_map, pos);

    /* 2. Flush coherent dirty shadow parameters at start of chunk. */
    while (dirty_mask != 0ull) {
      uint32_t slot = adsp_ctz64(dirty_mask);
      dirty_mask &= ~(1ull << slot);
      if (slot >= np) continue;
      uint64_t bits = atomic_load_explicit(&ad->param_bits[slot], memory_order_relaxed);
      double val = adsp_clamp_param(&desc->params[slot], adsp_bits_to_f64(bits));
      if (adsp_push_one_param(&ad->vt, ctx->slab, desc->params[slot].id, val, pos) != ADSP_OK) {
        /* Re-arm remaining dirty slots for next call. */
        (void)atomic_fetch_or_explicit(&ad->param_dirty_mask, dirty_mask | (1ull << slot), memory_order_release);
        dirty_mask = 0ull;
        break;
      }
    }

    /* 3. Slice prefix host events [0..prefix_n) belonging to [off, off + chunk). */
    for (uint32_t ei = 0u; ei < prefix_n; ++ei) {
      if ((prefix_done[ei >> 6] & (1ull << (ei & 63u))) != 0ull) continue;
      const clap_event_header_t *hdr = in_evs->get(in_evs, ei);
      if (!hdr) {
        prefix_done[ei >> 6] |= (1ull << (ei & 63u));
        continue;
      }
      uint32_t ev_t = hdr->time;
      if (ev_t >= frames) ev_t = frames - 1u;
      if (ev_t < off + chunk) {
        uint32_t rel = (ev_t >= off) ? (ev_t - off) : 0u;
        adsp_apply_clap_event(ad, ctx, hdr, pos + rel);
        prefix_done[ei >> 6] |= (1ull << (ei & 63u));
      }
    }

    /* 4. Copy inputs into preallocated disjoint scratch (handles in-place host buffers safely). */
    for (uint32_t c = 0u; c < ctx->channels_in; ++c) {
      memcpy(ctx->in_ptrs[c], ab_in->data32[c] + off, (size_t)chunk * sizeof(float));
    }

    const float *const *in_arg = (ctx->channels_in > 0u) ? (const float *const *)ctx->in_ptrs : NULL;
    float *const *out_arg = (ctx->channels_out > 0u) ? ctx->out_ptrs : NULL;
    if (ad->vt.process(ctx->slab, in_arg, out_arg, chunk) != ADSP_OK) goto err_exit;

    for (uint32_t c = 0u; c < ctx->channels_out; ++c) {
      memcpy(ab_out->data32[c] + off, ctx->out_ptrs[c], (size_t)chunk * sizeof(float));
    }
    off += chunk;
  }
  if (ab_out) {
    ab_out->constant_mask = 0ull;
  }

  /* 5. Bounded type-only suffix scan [256 .. min(in_count, 2048)) against post-prefix allocator state! */
  if (in_count > ADSP_SHIM_MAX_EVENTS_PER_CALL && desc->note_map && desc->note_map->voice_count > 0u) {
    uint64_t pending = atomic_load_explicit(&ctx->pending_note_off_mask, memory_order_relaxed);
    uint64_t active = atomic_load_explicit(&ctx->active_voice_mask, memory_order_relaxed);
    uint32_t scan_lim = (in_count < ADSP_SHIM_MAX_SUFFIX_SCAN) ? in_count : ADSP_SHIM_MAX_SUFFIX_SCAN;
    for (uint32_t ei = ADSP_SHIM_MAX_EVENTS_PER_CALL; ei < scan_lim; ++ei) {
      const clap_event_header_t *hdr = in_evs->get(in_evs, ei);
      if (!hdr || hdr->space_id != CLAP_CORE_EVENT_SPACE_ID) continue;
      if ((hdr->type == CLAP_EVENT_NOTE_OFF || hdr->type == CLAP_EVENT_NOTE_CHOKE) &&
          hdr->size >= sizeof(clap_event_note_t)) {
        clap_event_note_t ne;
        memcpy(&ne, hdr, sizeof(ne));
        uint64_t matched = adsp_match_note_off(ctx, desc->note_map, &ne);
        if (matched != 0ull) {
          pending |= matched;
        } else {
          pending |= active;
        }
      }
    }
    /* ONLY if adversarial host sent > 2048 events (uninspected tail!), arm all active voices for monotonic release. */
    if (in_count > ADSP_SHIM_MAX_SUFFIX_SCAN) {
      pending |= active;
    }
    atomic_store_explicit(&ctx->pending_note_off_mask, pending, memory_order_relaxed);
  }

  adsp_gate_exit(&ctx->gate);
  ADSP_RT_SCOPE_LEAVE();
  return CLAP_PROCESS_CONTINUE;

err_exit:
  adsp_gate_exit(&ctx->gate);
  ADSP_RT_SCOPE_LEAVE();
  return CLAP_PROCESS_ERROR;
}

static void adsp_clap_on_main_thread(const clap_plugin_t *plugin) {
  (void)plugin;
}

/* ---- CLAP Extensions (audio-ports, note-ports, params, state) ---- */

static uint32_t adsp_ap_count(const clap_plugin_t *plugin, bool is_input) {
  if (!plugin || !plugin->plugin_data) return 0u;
  const struct adsp_clap_adapter *ad = (const struct adsp_clap_adapter *)plugin->plugin_data;
  uint32_t ch = is_input ? ad->vt.channels_in() : ad->vt.channels_out();
  return ch > 0u ? 1u : 0u;
}

static bool adsp_ap_get(const clap_plugin_t *plugin, uint32_t index, bool is_input, clap_audio_port_info_t *info) {
  if (!plugin || !plugin->plugin_data || !info || index != 0u) return false;
  const struct adsp_clap_adapter *ad = (const struct adsp_clap_adapter *)plugin->plugin_data;
  uint32_t ch = is_input ? ad->vt.channels_in() : ad->vt.channels_out();
  if (ch == 0u) return false;
  memset(info, 0, sizeof(*info));
  info->id = is_input ? 0u : 1u;
  snprintf(info->name, sizeof(info->name), "%s", is_input ? "Main Input" : "Main Output");
  info->flags = CLAP_AUDIO_PORT_IS_MAIN;
  info->channel_count = ch;
  info->port_type = (ch == 1u) ? CLAP_PORT_MONO : ((ch == 2u) ? CLAP_PORT_STEREO : NULL);
  info->in_place_pair = (ad->vt.channels_in() == ad->vt.channels_out() && ch > 0u) ? (is_input ? 1u : 0u) : CLAP_INVALID_ID;
  return true;
}

static const clap_plugin_audio_ports_t adsp_clap_ext_audio_ports = {
    adsp_ap_count,
    adsp_ap_get
};

static uint32_t adsp_np_count(const clap_plugin_t *plugin, bool is_input) {
  if (!plugin || !plugin->plugin_data || !is_input) return 0u;
  const struct adsp_clap_adapter *ad = (const struct adsp_clap_adapter *)plugin->plugin_data;
  return (ad->desc && ad->desc->note_map && ad->desc->note_map->voice_count > 0u) ? 1u : 0u;
}

static bool adsp_np_get(const clap_plugin_t *plugin, uint32_t index, bool is_input, clap_note_port_info_t *info) {
  if (!plugin || !plugin->plugin_data || !is_input || !info || index != 0u) return false;
  const struct adsp_clap_adapter *ad = (const struct adsp_clap_adapter *)plugin->plugin_data;
  if (!ad->desc || !ad->desc->note_map || ad->desc->note_map->voice_count == 0u) return false;
  memset(info, 0, sizeof(*info));
  info->id = 0u;
  info->supported_dialects = CLAP_NOTE_DIALECT_CLAP;
  info->preferred_dialect = CLAP_NOTE_DIALECT_CLAP;
  snprintf(info->name, sizeof(info->name), "Notes");
  return true;
}

static const clap_plugin_note_ports_t adsp_clap_ext_note_ports = {
    adsp_np_count,
    adsp_np_get
};

static uint32_t adsp_pm_count(const clap_plugin_t *plugin) {
  if (!plugin || !plugin->plugin_data) return 0u;
  const struct adsp_clap_adapter *ad = (const struct adsp_clap_adapter *)plugin->plugin_data;
  if (!ad->desc) return 0u;
  return (ad->desc->param_count > ADSP_MAX_PARAMS) ? ADSP_MAX_PARAMS : ad->desc->param_count;
}

static bool adsp_pm_get_info(const clap_plugin_t *plugin, uint32_t idx, clap_param_info_t *info) {
  if (!plugin || !plugin->plugin_data || !info) return false;
  const struct adsp_clap_adapter *ad = (const struct adsp_clap_adapter *)plugin->plugin_data;
  if (!ad->desc || !ad->desc->params || idx >= adsp_pm_count(plugin)) return false;
  const struct adsp_param_desc *pd = &ad->desc->params[idx];
  memset(info, 0, sizeof(*info));
  info->id = pd->id;
  info->flags = CLAP_PARAM_IS_AUTOMATABLE;
  info->cookie = (void *)(uintptr_t)idx;
  snprintf(info->name, sizeof(info->name), "%s", pd->name ? pd->name : "");
  info->min_value = pd->min_val;
  info->max_value = pd->max_val;
  info->default_value = pd->default_val;
  return true;
}

static bool adsp_pm_get_value(const clap_plugin_t *plugin, clap_id param_id, double *out_value) {
  if (!plugin || !plugin->plugin_data || !out_value) return false;
  struct adsp_clap_adapter *ad = (struct adsp_clap_adapter *)plugin->plugin_data;
  uint32_t slot = adsp_find_param_slot(ad->desc, param_id);
  if (slot >= adsp_pm_count(plugin)) return false;
  uint64_t bits = atomic_load_explicit(&ad->param_bits[slot], memory_order_relaxed);
  *out_value = adsp_bits_to_f64(bits);
  return true;
}

static bool adsp_pm_value_to_text(const clap_plugin_t *plugin, clap_id param_id, double value,
                                  char *out_buf, uint32_t cap) {
  (void)plugin;
  (void)param_id;
  if (!out_buf || cap == 0u) return false;
  snprintf(out_buf, cap, "%.6g", value);
  return true;
}

static bool adsp_pm_text_to_value(const clap_plugin_t *plugin, clap_id param_id,
                                  const char *text, double *out_value) {
  (void)plugin;
  (void)param_id;
  if (!text || !out_value) return false;
  char *end = NULL;
  double v = strtod(text, &end);
  if (end == text || !isfinite(v)) return false;
  *out_value = v;
  return true;
}

static void adsp_pm_flush(const clap_plugin_t *plugin, const clap_input_events_t *in,
                          const clap_output_events_t *out) {
  (void)out;
  if (!plugin || !plugin->plugin_data) return;
  struct adsp_clap_adapter *ad = (struct adsp_clap_adapter *)plugin->plugin_data;
  const struct adsp_plugin_desc *desc = ad->desc;
  uint32_t np = adsp_pm_count(plugin);

  if (in && in->size && in->get) {
    uint32_t cnt = in->size(in);
    if (cnt > ADSP_SHIM_MAX_EVENTS_PER_CALL) cnt = ADSP_SHIM_MAX_EVENTS_PER_CALL;
    for (uint32_t i = 0u; i < cnt; ++i) {
      const clap_event_header_t *hdr = in->get(in, i);
      if (!hdr || hdr->space_id != CLAP_CORE_EVENT_SPACE_ID) continue;
      if (hdr->type == CLAP_EVENT_PARAM_VALUE && hdr->size >= sizeof(clap_event_param_value_t)) {
        clap_event_param_value_t pe;
        memcpy(&pe, hdr, sizeof(pe));
        uint32_t slot = adsp_find_param_slot(desc, pe.param_id);
        if (slot < np) {
          double val = adsp_clamp_param(&desc->params[slot], pe.value);
          atomic_store_explicit(&ad->param_bits[slot], adsp_f64_to_bits(val), memory_order_relaxed);
          (void)atomic_fetch_or_explicit(&ad->param_dirty_mask, 1ull << slot, memory_order_release);
        }
      }
    }
  }

  /* If active, drain dirty shadow parameters directly into slab under callback gate protection. */
  struct adsp_active_ctx *ctx = atomic_load_explicit(&ad->active_ctx, memory_order_acquire);
  if (!ctx || !adsp_gate_is_ready(&ctx->gate)) return;
  int gap = 0;
  if (adsp_gate_try_enter(&ctx->gate, &gap) != ADSP_GATE_ADMITTED) return;
  uint64_t dirty = atomic_exchange_explicit(&ad->param_dirty_mask, 0ull, memory_order_acquire);
  while (dirty != 0ull) {
    uint32_t slot = adsp_ctz64(dirty);
    dirty &= ~(1ull << slot);
    if (slot >= np) continue;
    uint64_t bits = atomic_load_explicit(&ad->param_bits[slot], memory_order_relaxed);
    (void)ad->vt.param_set(ctx->slab, desc->params[slot].id, adsp_bits_to_f64(bits));
  }
  adsp_gate_exit(&ctx->gate);
}

static const clap_plugin_params_t adsp_clap_ext_params = {
    adsp_pm_count,
    adsp_pm_get_info,
    adsp_pm_get_value,
    adsp_pm_value_to_text,
    adsp_pm_text_to_value,
    adsp_pm_flush
};

static bool adsp_stream_write_all(const clap_ostream_t *s, const void *buf, uint64_t sz) {
  const uint8_t *p = (const uint8_t *)buf;
  uint64_t off = 0u;
  while (off < sz) {
    int64_t w = s->write(s, p + off, sz - off);
    if (w <= 0 || (uint64_t)w > sz - off) return false;
    off += (uint64_t)w;
  }
  return true;
}

static bool adsp_stream_read_all(const clap_istream_t *s, void *buf, uint64_t sz) {
  uint8_t *p = (uint8_t *)buf;
  uint64_t off = 0u;
  while (off < sz) {
    int64_t r = s->read(s, p + off, sz - off);
    if (r <= 0 || (uint64_t)r > sz - off) return false;
    off += (uint64_t)r;
  }
  return true;
}

static bool adsp_st_save(const clap_plugin_t *plugin, const clap_ostream_t *stream) {
  if (!plugin || !plugin->plugin_data || !stream || !stream->write) return false;
  struct adsp_clap_adapter *ad = (struct adsp_clap_adapter *)plugin->plugin_data;
  uint32_t hdr[3] = {0x50534441u, ad->desc->state_version, adsp_pm_count(plugin)};
  if (!adsp_stream_write_all(stream, hdr, sizeof(hdr))) return false;
  for (uint32_t s = 0u; s < hdr[2]; ++s) {
    uint32_t id = ad->desc->params[s].id;
    uint64_t bits = atomic_load_explicit(&ad->param_bits[s], memory_order_relaxed);
    if (!adsp_stream_write_all(stream, &id, sizeof(id))) return false;
    if (!adsp_stream_write_all(stream, &bits, sizeof(bits))) return false;
  }
  return true;
}

static bool adsp_st_load(const clap_plugin_t *plugin, const clap_istream_t *stream) {
  if (!plugin || !plugin->plugin_data || !stream || !stream->read) return false;
  struct adsp_clap_adapter *ad = (struct adsp_clap_adapter *)plugin->plugin_data;
  uint32_t hdr[3] = {0u, 0u, 0u};
  if (!adsp_stream_read_all(stream, hdr, sizeof(hdr))) return false;
  if (hdr[0] != 0x50534441u || hdr[1] != ad->desc->state_version || hdr[2] > ADSP_MAX_PARAMS) {
    return false;
  }
  uint32_t np = adsp_pm_count(plugin);
  uint32_t staged_ids[ADSP_MAX_PARAMS];
  uint64_t staged_bits[ADSP_MAX_PARAMS];
  for (uint32_t i = 0u; i < hdr[2]; ++i) {
    if (!adsp_stream_read_all(stream, &staged_ids[i], sizeof(staged_ids[i]))) return false;
    if (!adsp_stream_read_all(stream, &staged_bits[i], sizeof(staged_bits[i]))) return false;
  }
  uint64_t dirty_add = 0ull;
  for (uint32_t i = 0u; i < hdr[2]; ++i) {
    uint32_t slot = adsp_find_param_slot(ad->desc, staged_ids[i]);
    if (slot < np) {
      double clamped = adsp_clamp_param(&ad->desc->params[slot], adsp_bits_to_f64(staged_bits[i]));
      atomic_store_explicit(&ad->param_bits[slot], adsp_f64_to_bits(clamped), memory_order_relaxed);
      dirty_add |= (1ull << slot);
    }
  }
  if (dirty_add != 0ull) {
    (void)atomic_fetch_or_explicit(&ad->param_dirty_mask, dirty_add, memory_order_release);
  }
  return true;
}

static const clap_plugin_state_t adsp_clap_ext_state = {
    adsp_st_save,
    adsp_st_load
};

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

const clap_plugin_t *adsp_clap_plugin_create(const struct adsp_kernel_vtable *vt,
                                             const struct adsp_plugin_desc *desc,
                                             const clap_plugin_descriptor_t *clap_desc,
                                             const clap_host_t *host,
                                             uint64_t quiesce_timeout_ns) {
  if (!vt || !desc || !clap_desc) return NULL;
  if (desc->abi_version != ADSP_ABI_VERSION_V1 || desc->param_count > ADSP_MAX_PARAMS) return NULL;
  if (desc->param_count > 0u && !desc->params) return NULL;
  if (desc->note_map && desc->note_map->voice_count > ADSP_MAX_VOICES) return NULL;
  if (!adsp_validate_kernel_vtable(vt, ADSP_DEFAULT_H_MAX)) return NULL;

  struct adsp_clap_adapter *ad = (struct adsp_clap_adapter *)calloc(1u, sizeof(*ad));
  if (!ad) return NULL;

  ad->vt = *vt;
  ad->desc = desc;
  ad->host = host;
  ad->quiesce_timeout_ns = (quiesce_timeout_ns > 0u) ? quiesce_timeout_ns : 500000000ull; /* 500 ms */
  atomic_store_explicit(&ad->active_ctx, NULL, memory_order_relaxed);
  atomic_store_explicit(&ad->param_dirty_mask, 0ull, memory_order_relaxed);
  for (uint32_t s = 0u; s < desc->param_count; ++s) {
    atomic_store_explicit(&ad->param_bits[s], adsp_f64_to_bits(desc->params[s].default_val), memory_order_relaxed);
  }

  ad->plugin.desc = clap_desc;
  ad->plugin.plugin_data = ad;
  ad->plugin.init = adsp_clap_init;
  ad->plugin.destroy = adsp_clap_destroy;
  ad->plugin.activate = adsp_clap_activate;
  ad->plugin.deactivate = adsp_clap_deactivate;
  ad->plugin.start_processing = adsp_clap_start_processing;
  ad->plugin.stop_processing = adsp_clap_stop_processing;
  ad->plugin.reset = adsp_clap_reset;
  ad->plugin.process = adsp_clap_process;
  ad->plugin.get_extension = adsp_clap_get_extension;
  ad->plugin.on_main_thread = adsp_clap_on_main_thread;
  return &ad->plugin;
}

int adsp_clap_set_param_offthread(const clap_plugin_t *plugin, uint32_t param_id, double value) {
  if (!plugin || !plugin->plugin_data) return 0;
  struct adsp_clap_adapter *ad = (struct adsp_clap_adapter *)plugin->plugin_data;
  uint32_t slot = adsp_find_param_slot(ad->desc, param_id);
  if (slot >= ad->desc->param_count) return 0;
  double clamped = adsp_clamp_param(&ad->desc->params[slot], value);
  atomic_store_explicit(&ad->param_bits[slot], adsp_f64_to_bits(clamped), memory_order_relaxed);
  (void)atomic_fetch_or_explicit(&ad->param_dirty_mask, 1ull << slot, memory_order_release);
  return 1;
}

uint64_t adsp_clap_get_pending_note_off_mask(const clap_plugin_t *plugin) {
  if (!plugin || !plugin->plugin_data) return 0ull;
  struct adsp_clap_adapter *ad = (struct adsp_clap_adapter *)plugin->plugin_data;
  struct adsp_active_ctx *ctx = atomic_load_explicit(&ad->active_ctx, memory_order_acquire);
  return ctx ? atomic_load_explicit(&ctx->pending_note_off_mask, memory_order_relaxed) : 0ull;
}

uint64_t adsp_clap_get_active_voice_mask(const clap_plugin_t *plugin) {
  if (!plugin || !plugin->plugin_data) return 0ull;
  struct adsp_clap_adapter *ad = (struct adsp_clap_adapter *)plugin->plugin_data;
  struct adsp_active_ctx *ctx = atomic_load_explicit(&ad->active_ctx, memory_order_acquire);
  return ctx ? atomic_load_explicit(&ctx->active_voice_mask, memory_order_relaxed) : 0ull;
}

void adsp_clap_set_load_hook(const clap_plugin_t *plugin, adsp_clap_load_hook_fn hook, void *user) {
  if (!plugin || !plugin->plugin_data) return;
  struct adsp_clap_adapter *ad = (struct adsp_clap_adapter *)plugin->plugin_data;
  ad->load_hook = hook;
  ad->load_hook_user = user;
}
