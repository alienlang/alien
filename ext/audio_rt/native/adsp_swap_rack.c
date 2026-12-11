/* ext/audio_rt/native/adsp_swap_rack.c -- lock-free dual-slot pre-initialized hot-swap rack
 * implementation (strict C11, zero heap allocation / zero syscalls / zero locks on the RT thread,
 * Windows + POSIX portable). */
#include "adsp_swap_rack.h"

#include <stdlib.h>
#include <string.h>

/* Bounded control-thread wait when pausing the event producer before standby mutation (50 ms). */
#define ADSP_SWAP_PROD_PAUSE_TIMEOUT_NS 50000000ull

static void adsp_swap_zero_outs(float *const *outs, uint32_t ch_out, uint32_t frames) {
  if (!outs || frames == 0u) return;
  size_t nbytes = (size_t)frames * sizeof(float);
  for (uint32_t c = 0u; c < ch_out; c++) {
    if (outs[c]) memset(outs[c], 0, nbytes);
  }
}

static int adsp_swap_xfade_valid(const struct adsp_swap_rack *r, uint32_t xfade_frames) {
  uint64_t sr = (uint64_t)r->slots[r->ctrl_active_idx].sample_rate;
  uint64_t max_xf = sr * (uint64_t)ADSP_SWAP_MAX_XFADE_SECS;
  if (max_xf > (uint64_t)ADSP_SWAP_MAX_XFADE_FRAMES) {
    max_xf = (uint64_t)ADSP_SWAP_MAX_XFADE_FRAMES;
  }
  return (uint64_t)xfade_frames <= max_xf;
}

static void adsp_swap_slot_free(struct adsp_swap_slot *s) {
  if (!s) return;
  if (s->slab) {
    adsp_slab_free(s->slab, s->slab_cap_bytes, s->mlocked);
  }
  memset(s, 0, sizeof(*s));
}

static int adsp_swap_slot_setup(struct adsp_swap_slot *s, const struct adsp_kernel_vtable *vt,
                                uint32_t sample_rate) {
  uint32_t need_bytes = vt->slab_bytes();
  uint32_t need_align = vt->slab_align();

  s->initialized = 0;
  if (s->slab && s->slab_cap_bytes >= need_bytes && s->slab_align >= need_align) {
    memset(s->slab, 0, (size_t)need_bytes);
  } else {
    if (s->slab) {
      adsp_slab_free(s->slab, s->slab_cap_bytes, s->mlocked);
      s->slab = NULL;
      s->slab_cap_bytes = 0u;
      s->slab_align = 0u;
      s->mlocked = 0;
    }
    int mlocked = 0;
    void *mem = adsp_slab_alloc(need_bytes, need_align, &mlocked);
    if (!mem) return ADSP_ERR_SLAB;
    s->slab = mem;
    s->slab_cap_bytes = need_bytes;
    s->slab_align = need_align;
    s->mlocked = mlocked;
  }

  int32_t rc = vt->init(s->slab, sample_rate);
  if (rc != ADSP_OK) return (int)rc;
  rc = vt->prefault(s->slab);
  if (rc != ADSP_OK) return (int)rc;

  s->vt = *vt;
  s->slab_bytes = need_bytes;
  s->sample_rate = sample_rate;
  s->max_frames = vt->max_frames();
  s->ch_in = vt->channels_in();
  s->ch_out = vt->channels_out();
  s->initialized = 1;
  return ADSP_OK;
}

int adsp_swap_rack_init(struct adsp_swap_rack *r, const struct adsp_kernel_vtable *vt,
                        uint32_t sample_rate, uint32_t max_frames) {
  if (!r || !vt || sample_rate == 0u || max_frames == 0u ||
      max_frames > ADSP_KERNEL_MAX_FRAMES_CEIL) {
    return ADSP_ERR_ARG;
  }
  if (!adsp_validate_kernel_vtable(vt, ADSP_DEFAULT_H_MAX)) return ADSP_ERR_ARG;
  if (vt->max_frames() < max_frames) return ADSP_ERR_ARG;

  uint32_t ch_in = vt->channels_in();
  uint32_t ch_out = vt->channels_out();
  if (ch_out == 0u || ch_out > ADSP_SWAP_MAX_CHANNELS || ch_in > ADSP_SWAP_MAX_CHANNELS) {
    return ADSP_ERR_ARG;
  }

  memset(r, 0, sizeof(*r));

  size_t total_floats = (size_t)ch_out * (size_t)max_frames;
  float *xbuf = (float *)calloc(total_floats, sizeof(float));
  float **xptrs = (float **)calloc((size_t)ch_out, sizeof(float *));
  if (!xbuf || !xptrs) {
    free(xbuf);
    free(xptrs);
    return ADSP_ERR_SLAB;
  }

  /* Prefault every crossfade buffer page off the real-time thread. */
  size_t xbytes = total_floats * sizeof(float);
  volatile uint8_t *p = (volatile uint8_t *)xbuf;
  for (size_t off = 0u; off < xbytes; off += 4096u) {
    p[off] = 0u;
  }
  p[xbytes - 1u] = 0u;

  for (uint32_t c = 0u; c < ch_out; c++) {
    xptrs[c] = xbuf + (size_t)c * (size_t)max_frames;
  }

  int rc = adsp_swap_slot_setup(&r->slots[0], vt, sample_rate);
  if (rc != ADSP_OK) {
    adsp_swap_slot_free(&r->slots[0]);
    free(xbuf);
    free(xptrs);
    memset(r, 0, sizeof(*r));
    return rc;
  }

  r->max_frames = max_frames;
  r->ch_in = ch_in;
  r->ch_out = ch_out;
  r->xfade_buf = xbuf;
  r->xfade_ptrs = xptrs;

  __atomic_store_n(&r->active_idx, 0u, __ATOMIC_RELAXED);
  __atomic_store_n(&r->swap_state, ADSP_SWAP_IDLE, __ATOMIC_RELAXED);
  __atomic_store_n(&r->gen, 0u, __ATOMIC_RELAXED);
  r->ctrl_active_idx = 0u;
  r->standby_ready = 0;
  r->failed = 0;
  adsp_producer_gate_init(&r->prod_gate);
  return ADSP_OK;
}

int adsp_swap_rack_poll_reclaim(struct adsp_swap_rack *r) {
  if (!r || r->max_frames == 0u || r->failed) return 0;
  uint32_t st = __atomic_load_n(&r->swap_state, __ATOMIC_ACQUIRE);
  if (st != ADSP_SWAP_DONE) return 0;

  uint32_t act = __atomic_load_n(&r->active_idx, __ATOMIC_RELAXED);
  r->ctrl_active_idx = act;
  r->standby_ready = r->slots[1u - act].initialized ? 1 : 0;
  __atomic_store_n(&r->swap_state, ADSP_SWAP_IDLE, __ATOMIC_RELEASE);
  return 1;
}

int adsp_swap_rack_prepare(struct adsp_swap_rack *r, const struct adsp_kernel_vtable *new_vt,
                           uint32_t sample_rate) {
  if (!r || !new_vt || sample_rate == 0u || r->max_frames == 0u) return ADSP_ERR_ARG;
  if (r->failed) return ADSP_SWAP_ERR_TIMEOUT;
  if (!adsp_validate_kernel_vtable(new_vt, ADSP_DEFAULT_H_MAX)) return ADSP_ERR_ARG;
  if (new_vt->channels_in() != r->ch_in || new_vt->channels_out() != r->ch_out) {
    return ADSP_ERR_ARG;
  }
  if (new_vt->max_frames() < r->max_frames) return ADSP_ERR_ARG;

  /* Auto-reclaim DONE -> IDLE if the previous swap has already completed on the RT thread. */
  (void)adsp_swap_rack_poll_reclaim(r);
  if (__atomic_load_n(&r->swap_state, __ATOMIC_ACQUIRE) != ADSP_SWAP_IDLE) {
    return ADSP_ERR_FULL;
  }
  if (sample_rate != r->slots[r->ctrl_active_idx].sample_rate) {
    return ADSP_ERR_RATE;
  }

  /* Wait for any in-flight event producer that may still reference the standby slot. */
  if (!adsp_producer_pause_and_wait(&r->prod_gate, ADSP_SWAP_PROD_PAUSE_TIMEOUT_NS)) {
    return ADSP_SWAP_ERR_TIMEOUT;
  }

  r->standby_ready = 0;
  uint32_t standby = 1u - r->ctrl_active_idx;
  int rc = adsp_swap_slot_setup(&r->slots[standby], new_vt, sample_rate);
  if (rc == ADSP_OK) {
    r->standby_ready = 1;
  }
  adsp_producer_resume(&r->prod_gate);
  return rc;
}

int adsp_swap_rack_prepare_param(struct adsp_swap_rack *r, uint32_t param_id, double value) {
  if (!r || r->max_frames == 0u) return ADSP_ERR_ARG;
  if (r->failed) return ADSP_SWAP_ERR_TIMEOUT;
  if (__atomic_load_n(&r->swap_state, __ATOMIC_ACQUIRE) != ADSP_SWAP_IDLE) {
    return ADSP_ERR_FULL;
  }
  uint32_t standby = 1u - r->ctrl_active_idx;
  if (!r->standby_ready || !r->slots[standby].initialized) return ADSP_ERR_ARG;

  if (!adsp_producer_pause_and_wait(&r->prod_gate, ADSP_SWAP_PROD_PAUSE_TIMEOUT_NS)) {
    return ADSP_SWAP_ERR_TIMEOUT;
  }
  int32_t rc = r->slots[standby].vt.param_set(r->slots[standby].slab, param_id, value);
  adsp_producer_resume(&r->prod_gate);
  return (int)rc;
}

int adsp_swap_rack_commit(struct adsp_swap_rack *r, uint32_t xfade_frames) {
  if (!r || r->max_frames == 0u) return ADSP_ERR_ARG;
  if (r->failed) return ADSP_SWAP_ERR_TIMEOUT;
  if (!adsp_swap_xfade_valid(r, xfade_frames)) return ADSP_ERR_ARG;
  if (__atomic_load_n(&r->swap_state, __ATOMIC_ACQUIRE) != ADSP_SWAP_IDLE) {
    return ADSP_ERR_FULL;
  }
  uint32_t standby = 1u - r->ctrl_active_idx;
  if (!r->standby_ready || !r->slots[standby].initialized) return ADSP_ERR_ARG;

  r->req_xfade_frames = xfade_frames;
  (void)__atomic_fetch_add(&r->gen, 1u, __ATOMIC_RELAXED);
  r->standby_ready = 0;
  __atomic_store_n(&r->swap_state, ADSP_SWAP_PENDING, __ATOMIC_RELEASE);
  return ADSP_OK;
}

int adsp_swap_rack_commit_warm(struct adsp_swap_rack *r, uint32_t xfade_frames) {
  if (!r || r->max_frames == 0u) return ADSP_ERR_ARG;
  if (r->failed) return ADSP_SWAP_ERR_TIMEOUT;
  if (!adsp_swap_xfade_valid(r, xfade_frames)) return ADSP_ERR_ARG;
  (void)adsp_swap_rack_poll_reclaim(r);
  if (__atomic_load_n(&r->swap_state, __ATOMIC_ACQUIRE) != ADSP_SWAP_IDLE) {
    return ADSP_ERR_FULL;
  }
  uint32_t standby = 1u - r->ctrl_active_idx;
  if (!r->slots[standby].initialized) return ADSP_ERR_ARG;

  r->req_xfade_frames = xfade_frames;
  (void)__atomic_fetch_add(&r->gen, 1u, __ATOMIC_RELAXED);
  r->standby_ready = 0;
  __atomic_store_n(&r->swap_state, ADSP_SWAP_PENDING, __ATOMIC_RELEASE);
  return ADSP_OK;
}

int adsp_swap_rack_abort(struct adsp_swap_rack *r) {
  if (!r || r->max_frames == 0u) return ADSP_ERR_ARG;
  if (r->failed) return ADSP_SWAP_ERR_TIMEOUT;
  uint32_t expected = ADSP_SWAP_PENDING;
  if (!__atomic_compare_exchange_n(&r->swap_state, &expected, ADSP_SWAP_IDLE, 0,
                                   __ATOMIC_ACQ_REL, __ATOMIC_ACQUIRE)) {
    return ADSP_ERR_FULL;
  }
  uint32_t standby = 1u - r->ctrl_active_idx;
  r->standby_ready = r->slots[standby].initialized ? 1 : 0;
  return ADSP_OK;
}

int adsp_swap_rack_free_standby(struct adsp_swap_rack *r) {
  if (!r || r->max_frames == 0u) return ADSP_ERR_ARG;
  if (r->failed) return ADSP_SWAP_ERR_TIMEOUT;
  (void)adsp_swap_rack_poll_reclaim(r);
  if (__atomic_load_n(&r->swap_state, __ATOMIC_ACQUIRE) != ADSP_SWAP_IDLE) {
    return ADSP_ERR_FULL;
  }
  if (!adsp_producer_pause_and_wait(&r->prod_gate, ADSP_SWAP_PROD_PAUSE_TIMEOUT_NS)) {
    return ADSP_SWAP_ERR_TIMEOUT;
  }
  uint32_t standby = 1u - r->ctrl_active_idx;
  r->standby_ready = 0;
  adsp_swap_slot_free(&r->slots[standby]);
  adsp_producer_resume(&r->prod_gate);
  return ADSP_OK;
}

int32_t adsp_swap_rack_process(struct adsp_swap_rack *r, const float *const *ins,
                               float *const *outs, uint32_t frames) {
  ADSP_RT_SCOPE_ENTER();
  if (!r || r->max_frames == 0u) {
    ADSP_RT_SCOPE_LEAVE();
    return ADSP_ERR_ARG;
  }
  if (frames == 0u) {
    ADSP_RT_SCOPE_LEAVE();
    return ADSP_OK;
  }
  if (frames > r->max_frames || !outs) {
    if (outs && frames <= r->max_frames) adsp_swap_zero_outs(outs, r->ch_out, frames);
    adsp_stat_inc(&r->process_errors);
    ADSP_RT_SCOPE_LEAVE();
    return ADSP_ERR_ARG;
  }
  for (uint32_t c = 0u; c < r->ch_out; c++) {
    if (!outs[c]) {
      adsp_swap_zero_outs(outs, r->ch_out, frames);
      adsp_stat_inc(&r->process_errors);
      ADSP_RT_SCOPE_LEAVE();
      return ADSP_ERR_ARG;
    }
  }
  if (r->ch_in > 0u) {
    if (!ins) {
      adsp_swap_zero_outs(outs, r->ch_out, frames);
      adsp_stat_inc(&r->process_errors);
      ADSP_RT_SCOPE_LEAVE();
      return ADSP_ERR_ARG;
    }
    for (uint32_t c = 0u; c < r->ch_in; c++) {
      if (!ins[c]) {
        adsp_swap_zero_outs(outs, r->ch_out, frames);
        adsp_stat_inc(&r->process_errors);
        ADSP_RT_SCOPE_LEAVE();
        return ADSP_ERR_ARG;
      }
    }
  }

  adsp_stat_inc(&r->process_calls);

  uint32_t act = __atomic_load_n(&r->active_idx, __ATOMIC_RELAXED);
  uint32_t st = __atomic_load_n(&r->swap_state, __ATOMIC_ACQUIRE);

  if (st == ADSP_SWAP_PENDING) {
    /* Atomically claim PENDING -> CROSSFADING so a concurrent adsp_swap_rack_abort() cannot race. */
    uint32_t expected = ADSP_SWAP_PENDING;
    if (__atomic_compare_exchange_n(&r->swap_state, &expected, ADSP_SWAP_CROSSFADING, 0,
                                    __ATOMIC_ACQ_REL, __ATOMIC_ACQUIRE)) {
      uint32_t xf = r->req_xfade_frames;
      if (xf == 0u) {
        act = 1u - act;
        __atomic_store_n(&r->active_idx, act, __ATOMIC_RELEASE);
        __atomic_store_n(&r->swap_state, ADSP_SWAP_DONE, __ATOMIC_RELEASE);
        adsp_stat_inc(&r->swaps_completed);
        st = ADSP_SWAP_DONE;
      } else {
        r->xfade_total = xf;
        r->xfade_pos = 0u;
        st = ADSP_SWAP_CROSSFADING;
      }
    } else {
      st = expected;
    }
  }

  if (st == ADSP_SWAP_CROSSFADING) {
    struct adsp_swap_slot *old_s = &r->slots[act];
    struct adsp_swap_slot *new_s = &r->slots[1u - act];

    /* M2: run NEW (standby) into xfade_ptrs FIRST so in-place hosts (ins[c] == outs[c]) keep ins intact. */
    int32_t rc_new = new_s->vt.process(new_s->slab, ins, r->xfade_ptrs, frames);
    int32_t rc_old = old_s->vt.process(old_s->slab, ins, outs, frames);

    /* H2: never stick in CROSSFADING or drop valid audio on single-kernel error. */
    if (rc_new != ADSP_OK && rc_old == ADSP_OK) {
      /* Keep old kernel's valid audio in outs; roll back swap without flipping active_idx. */
      __atomic_store_n(&r->swap_state, ADSP_SWAP_DONE, __ATOMIC_RELEASE);
      adsp_stat_inc(&r->swap_errors);
      ADSP_RT_SCOPE_LEAVE();
      return ADSP_OK;
    }
    if (rc_old != ADSP_OK && rc_new == ADSP_OK) {
      /* Promote new kernel's valid audio immediately and complete swap. */
      size_t nbytes = (size_t)frames * sizeof(float);
      for (uint32_t c = 0u; c < r->ch_out; c++) {
        memcpy(outs[c], r->xfade_ptrs[c], nbytes);
      }
      __atomic_store_n(&r->active_idx, 1u - act, __ATOMIC_RELEASE);
      __atomic_store_n(&r->swap_state, ADSP_SWAP_DONE, __ATOMIC_RELEASE);
      adsp_stat_inc(&r->swaps_completed);
      adsp_stat_inc(&r->swap_errors);
      ADSP_RT_SCOPE_LEAVE();
      return ADSP_OK;
    }
    if (rc_old != ADSP_OK && rc_new != ADSP_OK) {
      adsp_swap_zero_outs(outs, r->ch_out, frames);
      __atomic_store_n(&r->swap_state, ADSP_SWAP_DONE, __ATOMIC_RELEASE);
      adsp_stat_inc(&r->process_errors);
      adsp_stat_inc(&r->swap_errors);
      ADSP_RT_SCOPE_LEAVE();
      return rc_old;
    }

    uint32_t rem = r->xfade_total - r->xfade_pos;
    uint32_t fade_n = (frames < rem) ? frames : rem;
    float inv_denom = 1.0f / (float)((uint64_t)r->xfade_total + 1ull);

    for (uint32_t f = 0u; f < fade_n; f++) {
      float t = (float)((uint64_t)r->xfade_pos + (uint64_t)f + 1ull) * inv_denom;
      float w_new = t * t * (3.0f - 2.0f * t); /* C1-smoothstep, w_old + w_new == 1 */
      float w_old = 1.0f - w_new;
      for (uint32_t c = 0u; c < r->ch_out; c++) {
        outs[c][f] = w_old * outs[c][f] + w_new * r->xfade_ptrs[c][f];
      }
    }
    if (fade_n < frames) {
      size_t tail_bytes = (size_t)(frames - fade_n) * sizeof(float);
      for (uint32_t c = 0u; c < r->ch_out; c++) {
        memcpy(outs[c] + fade_n, r->xfade_ptrs[c] + fade_n, tail_bytes);
      }
    }

    r->xfade_pos += fade_n;
    adsp_stat_add(&r->xfade_samples_rendered, (uint64_t)fade_n);

    if (r->xfade_pos >= r->xfade_total) {
      uint32_t next_act = 1u - act;
      __atomic_store_n(&r->active_idx, next_act, __ATOMIC_RELEASE);
      __atomic_store_n(&r->swap_state, ADSP_SWAP_DONE, __ATOMIC_RELEASE);
      adsp_stat_inc(&r->swaps_completed);
    }

    ADSP_RT_SCOPE_LEAVE();
    return ADSP_OK;
  }

  struct adsp_swap_slot *cur_s = &r->slots[act];
  int32_t rc = cur_s->vt.process(cur_s->slab, ins, outs, frames);
  if (rc != ADSP_OK) {
    adsp_swap_zero_outs(outs, r->ch_out, frames);
    adsp_stat_inc(&r->process_errors);
  }
  ADSP_RT_SCOPE_LEAVE();
  return rc;
}

int32_t adsp_swap_rack_push_events(struct adsp_swap_rack *r, const struct adsp_event *evs, uint32_t n) {
  if (!r || r->max_frames == 0u || (!evs && n > 0u)) return ADSP_ERR_ARG;
  if (n == 0u) return ADSP_OK;
  if (!adsp_producer_try_enter(&r->prod_gate)) return ADSP_ERR_FULL;
  uint32_t st = __atomic_load_n(&r->swap_state, __ATOMIC_ACQUIRE);
  uint32_t act = __atomic_load_n(&r->active_idx, __ATOMIC_ACQUIRE);
  int32_t rc = r->slots[act].vt.ring_push_n(r->slots[act].slab, evs, n);
  if (st == ADSP_SWAP_PENDING || st == ADSP_SWAP_CROSSFADING) {
    uint32_t sb = 1u - act;
    if (r->slots[sb].initialized) {
      int32_t rc2 = r->slots[sb].vt.ring_push_n(r->slots[sb].slab, evs, n);
      if (rc == ADSP_OK && rc2 != ADSP_OK) rc = rc2;
    }
  }
  adsp_producer_leave(&r->prod_gate);
  return rc;
}

int adsp_swap_rack_destroy(struct adsp_swap_rack *r) {
  if (!r) return ADSP_ERR_ARG;
  if (r->failed || !adsp_producer_pause_and_wait(&r->prod_gate, ADSP_SWAP_PROD_PAUSE_TIMEOUT_NS)) {
    r->failed = 1;
    return ADSP_SWAP_ERR_TIMEOUT;
  }
  adsp_swap_slot_free(&r->slots[0]);
  adsp_swap_slot_free(&r->slots[1]);
  free(r->xfade_buf);
  free(r->xfade_ptrs);
  memset(r, 0, sizeof(*r));
  return ADSP_OK;
}
