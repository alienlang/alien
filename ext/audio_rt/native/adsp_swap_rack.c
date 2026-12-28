#if defined(_WIN32) && !defined(ADSP_USE_WIN64_COFF_OBJ)
#define ADSP_WIN32_INLINE_LEAVES 1
#endif
#include "adsp_swap_rack.h"
#if !defined(_WIN32) || defined(ADSP_USE_WIN64_COFF_OBJ)
#include <adsp_native_leaf_s.h>
#include <adsp_native_core_leaf_s.h>
#endif
#if defined(__BYTE_ORDER__) && defined(__ORDER_LITTLE_ENDIAN__) && __BYTE_ORDER__ != __ORDER_LITTLE_ENDIAN__
#error "adsp_swap_rack requires a little-endian target"
#endif
#include <stdlib.h>
#include <string.h>
#define ADSP_PAUSE_NS 50000000ull
#define RACK_SLICE (uint8_t *)r, sizeof(*r)
#if !defined(_WIN32) || defined(ADSP_USE_WIN64_COFF_OBJ)
#define PIN(c, a, n) ((c) == (a) && (a) == (n))
#else
#define PIN(c, a, n) ((c) == (n))
#endif
#define OFF(t, a, f, n) && PIN(offsetof(struct adsp_##t, f), a##_OFF_##f, n)
#define SLOT(f, n) OFF(swap_slot, adspswapslot, f, n)
#define RACK(f, n) OFF(swap_rack, adspswaprack, f, n)
_Static_assert(PIN(sizeof(struct adsp_swap_slot), adspswapslot_SIZEOF, 192)
  SLOT(vt, 0) SLOT(slab, 144) SLOT(slab_bytes, 152) SLOT(slab_cap_bytes, 156) SLOT(slab_align, 160)
  SLOT(mlocked, 164) SLOT(sample_rate, 168) SLOT(max_frames, 172) SLOT(ch_in, 176) SLOT(ch_out, 180) SLOT(initialized, 184),
  "swap_slot ABI mismatch");
_Static_assert(PIN(sizeof(struct adsp_swap_rack), adspswaprack_SIZEOF, 496)
  RACK(slots, 0) RACK(max_frames, 384) RACK(ch_in, 388) RACK(ch_out, 392) RACK(xfade_buf, 400)
  RACK(xfade_ptrs, 408) RACK(active_idx, 416) RACK(swap_state, 420) RACK(gen, 424) RACK(req_xfade_frames, 428)
  RACK(ctrl_active_idx, 432) RACK(standby_ready, 436) RACK(failed, 440) RACK(xfade_total, 444)
  RACK(xfade_pos, 448) RACK(prod_gate, 452) RACK(swaps_completed, 456) RACK(swap_errors, 464)
  RACK(xfade_samples_rendered, 472) RACK(process_calls, 480) RACK(process_errors, 488) &&
  _Alignof(struct adsp_swap_rack) == 8 && ADSP_SWAP_IDLE == 0u && ADSP_SWAP_PENDING == 1u && ADSP_SWAP_CROSSFADING == 2u &&
  ADSP_SWAP_DONE == 3u && ADSP_SWAP_MAX_CHANNELS == 256u && ADSP_SWAP_MAX_XFADE_SECS == 10u &&
  ADSP_SWAP_MAX_XFADE_FRAMES == 16777216u && ADSP_OK == 0 && ADSP_ERR_ARG == -2 && ADSP_ERR_FULL == -3 &&
  ADSP_ERR_RATE == -6 && ADSP_SWAP_ERR_TIMEOUT == -7, "swap rack ABI mismatch");
static void adsp_swap_move_outs(float *const *outs, float *const *srcs, uint32_t ch_out, uint32_t frames) {
  if (!outs || frames == 0u) return;
  for (uint32_t c = 0u; c < ch_out; c++)
    adsp_s_core_swap_u32_move((uint32_t *)(void *)outs[c], 0, srcs ? (const uint32_t *)(const void *)srcs[c] : NULL, 0, frames);
}
static void adsp_swap_publish_done(struct adsp_swap_rack *r, uint32_t act) {
  __atomic_store_n(&r->active_idx, act, __ATOMIC_RELEASE); __atomic_store_n(&r->swap_state, ADSP_SWAP_DONE, __ATOMIC_RELEASE);
}
static void adsp_swap_slot_free(struct adsp_swap_slot *s) {
  if (s && s->slab) adsp_slab_free(s->slab, s->slab_cap_bytes, s->mlocked);
  if (s) memset(s, 0, sizeof(*s));
}
static int adsp_swap_slot_setup(struct adsp_swap_slot *s, const struct adsp_kernel_vtable *vt, uint32_t sample_rate) {
  uint32_t nb = vt->slab_bytes(), na = vt->slab_align();
  if (adsp_s_core_swap_slot_begin((uint8_t *)s, sizeof(*s), nb, na)) memset(s->slab, 0, nb);
  else {
    if (s->slab) adsp_slab_free(s->slab, s->slab_cap_bytes, s->mlocked);
    s->slab = NULL; s->slab_cap_bytes = s->slab_align = 0u; s->mlocked = 0;
    int ml = 0; void *mem = adsp_slab_alloc(nb, na, &ml);
    if (!mem) return ADSP_ERR_SLAB;
    s->slab = mem; s->slab_cap_bytes = nb; s->slab_align = na; s->mlocked = ml;
  }
  int32_t rc = vt->init(s->slab, sample_rate);
  if (rc != ADSP_OK || (rc = vt->prefault(s->slab)) != ADSP_OK) return (int)rc;
  s->vt = *vt; s->slab_bytes = nb; s->sample_rate = sample_rate;
  s->max_frames = vt->max_frames(); s->ch_in = vt->channels_in(); s->ch_out = vt->channels_out(); s->initialized = 1;
  return ADSP_OK;
}
static int adsp_swap_pause_sb(struct adsp_swap_rack *r, int64_t sb) {
  return sb < 0 || adsp_producer_pause_and_wait(&r->prod_gate, ADSP_PAUSE_NS) ? (int)sb : ADSP_SWAP_ERR_TIMEOUT;
}
static int64_t adsp_swap_ctrl(struct adsp_swap_rack *r, int64_t fl, uint32_t sr, uint32_t mf) {
  return adsp_s_swap_ctrl_standby(RACK_SLICE, fl | (int64_t)__atomic_load_n(&r->swap_state, __ATOMIC_ACQUIRE) << 8, sr, mf);
}

int adsp_swap_rack_init(struct adsp_swap_rack *r, const struct adsp_kernel_vtable *vt, uint32_t sample_rate, uint32_t max_frames) {
  if (!r || !vt || sample_rate == 0u || max_frames == 0u || max_frames > ADSP_KERNEL_MAX_FRAMES_CEIL ||
      !adsp_validate_kernel_vtable(vt, ADSP_DEFAULT_H_MAX)) return ADSP_ERR_ARG;
  uint32_t ci = vt->channels_in(), co = vt->channels_out();
  if (!adsp_s_swap_init_check(sample_rate, max_frames, vt->max_frames(), ci, co)) return ADSP_ERR_ARG;
  memset(r, 0, sizeof(*r));
  size_t nf = (size_t)co * max_frames;
  float *xbuf = (float *)calloc(nf, sizeof(float)), **xptrs = (float **)calloc(co, sizeof(float *));
  if (!xbuf || !xptrs) { free(xbuf); free(xptrs); return ADSP_ERR_SLAB; }
  adsp_s_prefault((uint8_t *)xbuf, (int64_t)(nf * sizeof(float)), 0);
  int rc = adsp_swap_slot_setup(&r->slots[0], vt, sample_rate);
  if (rc != ADSP_OK) { adsp_swap_slot_free(&r->slots[0]); free(xbuf); free(xptrs); memset(r, 0, sizeof(*r)); return rc; }
  int64_t dims = (int64_t)((uint64_t)max_frames | ((uint64_t)ci << 16) | ((uint64_t)co << 32));
  adsp_s_swap_finish_init(RACK_SLICE, (uint64_t *)xptrs, dims, (int64_t)(uintptr_t)xbuf, (int64_t)(uintptr_t)xptrs);
  return ADSP_OK;
}
int adsp_swap_rack_poll_reclaim(struct adsp_swap_rack *r) {
  if (!r || __atomic_load_n(&r->swap_state, __ATOMIC_ACQUIRE) != ADSP_SWAP_DONE) return 0;
  if (!adsp_s_swap_reclaim_apply(RACK_SLICE, __atomic_load_n(&r->active_idx, __ATOMIC_ACQUIRE))) return 0;
  __atomic_store_n(&r->swap_state, ADSP_SWAP_IDLE, __ATOMIC_RELEASE);
  return 1;
}
int adsp_swap_rack_prepare(struct adsp_swap_rack *r, const struct adsp_kernel_vtable *new_vt, uint32_t sample_rate) {
  if (!r) return ADSP_ERR_ARG;
  if (r->failed) return ADSP_SWAP_ERR_TIMEOUT;
  if (!new_vt || !adsp_validate_kernel_vtable(new_vt, ADSP_DEFAULT_H_MAX)) return ADSP_ERR_ARG;
  uint32_t nci = new_vt->channels_in(), nco = new_vt->channels_out(), nmf = new_vt->max_frames();
  int64_t bfl = (int64_t)(2ull | ((nci > ADSP_SWAP_MAX_CHANNELS ? 65535ull : nci) << 16) | ((nco > ADSP_SWAP_MAX_CHANNELS ? 65535ull : nco) << 32));
  int64_t sb = adsp_swap_ctrl(r, bfl, sample_rate, nmf);
  if (sb == 2) { adsp_swap_rack_poll_reclaim(r); sb = adsp_swap_ctrl(r, bfl, sample_rate, nmf); }
  int sbi = adsp_swap_pause_sb(r, (sb == 2) ? ADSP_ERR_FULL : sb);
  if (sbi < 0) return sbi;
  r->standby_ready = 0;
  int rc = adsp_swap_slot_setup(&r->slots[sbi], new_vt, sample_rate);
  r->standby_ready = rc == ADSP_OK;
  adsp_producer_resume(&r->prod_gate);
  return rc;
}
int adsp_swap_rack_prepare_param(struct adsp_swap_rack *r, uint32_t param_id, double value) {
  if (!r) return ADSP_ERR_ARG;
  int sb = adsp_swap_pause_sb(r, adsp_swap_ctrl(r, 0, 0, 0));
  if (sb < 0) return sb;
  int32_t rc = r->slots[sb].vt.param_set(r->slots[sb].slab, param_id, value);
  adsp_producer_resume(&r->prod_gate);
  return (int)rc;
}
static int adsp_swap_commit_impl(struct adsp_swap_rack *r, uint32_t xfade_frames, int64_t warm) {
  if (!r) return ADSP_ERR_ARG;
  uint32_t st0 = __atomic_load_n(&r->swap_state, __ATOMIC_ACQUIRE);
  uint32_t act0 = (warm && st0 == ADSP_SWAP_DONE) ? __atomic_load_n(&r->active_idx, __ATOMIC_ACQUIRE) : 0u;
  int rc = (int)adsp_s_swap_commit_prep(RACK_SLICE, xfade_frames, warm, st0, act0);
  if (rc != ADSP_OK) return rc;
  __atomic_fetch_add(&r->gen, 1u, __ATOMIC_RELAXED);
  __atomic_store_n(&r->swap_state, ADSP_SWAP_PENDING, __ATOMIC_RELEASE);
  return ADSP_OK;
}
int adsp_swap_rack_commit(struct adsp_swap_rack *r, uint32_t xf) { return adsp_swap_commit_impl(r, xf, 0); }
int adsp_swap_rack_commit_warm(struct adsp_swap_rack *r, uint32_t xf) { return adsp_swap_commit_impl(r, xf, 1); }
int adsp_swap_rack_abort(struct adsp_swap_rack *r) { return r ? (int)adsp_s_core_swap_abort(RACK_SLICE) : ADSP_ERR_ARG; }
int adsp_swap_rack_free_standby(struct adsp_swap_rack *r) {
  if (!r) return ADSP_ERR_ARG;
  adsp_swap_rack_poll_reclaim(r);
  int sb = adsp_swap_pause_sb(r, adsp_swap_ctrl(r, 1, 0u, 0u));
  if (sb < 0) return sb;
  r->standby_ready = 0; adsp_swap_slot_free(&r->slots[sb]); adsp_producer_resume(&r->prod_gate);
  return ADSP_OK;
}
int32_t adsp_swap_rack_process(struct adsp_swap_rack *r, const float *const *ins, float *const *outs, uint32_t frames) {
  ADSP_RT_SCOPE_ENTER();
  if (!r) { ADSP_RT_SCOPE_LEAVE(); return ADSP_ERR_ARG; }
  int64_t v = adsp_s_swap_proc_validate(RACK_SLICE, (const uint64_t *)ins, (const uint64_t *)outs, frames);
  if (v < 0) { if (v == -1) adsp_swap_move_outs(outs, NULL, r->ch_out, frames); ADSP_RT_SCOPE_LEAVE(); return (v == -2) ? ADSP_OK : ADSP_ERR_ARG; }
  int64_t pa = adsp_s_core_swap_proc_begin(RACK_SLICE);
  uint32_t st = (uint32_t)pa, act = (uint32_t)((uint64_t)pa >> 32);
  if (st == ADSP_SWAP_CROSSFADING) {
    struct adsp_swap_slot *old_s = &r->slots[act], *new_s = &r->slots[1u - act];
    /* Standby first, for in-place hosts. */
    int32_t rc_new = new_s->vt.process(new_s->slab, ins, r->xfade_ptrs, frames);
    int32_t rc_old = old_s->vt.process(old_s->slab, ins, outs, frames);
    int64_t step = adsp_s_swap_proc_xfade_step(RACK_SLICE, rc_old, rc_new, frames);
    if (step == 1 || step == 2 || step == 3) {
      adsp_swap_publish_done(r, (step == 2) ? (1u - act) : act);
      if (step == 2) adsp_swap_move_outs(outs, r->xfade_ptrs, r->ch_out, frames);
      else if (step == 3) adsp_swap_move_outs(outs, NULL, r->ch_out, frames);
      ADSP_RT_SCOPE_LEAVE(); return (step == 3) ? rc_old : ADSP_OK;
    }
    uint32_t fade_n = (uint32_t)((uint64_t)step >> 32);
    adsp_s_core_swap_blend((const uint64_t *)outs, (const uint64_t *)r->xfade_ptrs, step, r->xfade_total, frames, r->ch_out);
    if (adsp_s_swap_proc_xfade_done(RACK_SLICE, fade_n)) adsp_swap_publish_done(r, 1u - act);
    ADSP_RT_SCOPE_LEAVE(); return ADSP_OK;
  }
  int32_t rc = r->slots[act].vt.process(r->slots[act].slab, ins, outs, frames);
  if (rc != ADSP_OK) { adsp_swap_move_outs(outs, NULL, r->ch_out, frames); adsp_s_swap_telemetry_inc(RACK_SLICE, 488); }
  ADSP_RT_SCOPE_LEAVE(); return rc;
}
int32_t adsp_swap_rack_push_events(struct adsp_swap_rack *r, const struct adsp_event *evs, uint32_t n) {
  if (!r || r->max_frames == 0u || (!evs && n > 0u)) return ADSP_ERR_ARG;
  if (n == 0u) return ADSP_OK;
  if (!adsp_producer_try_enter(&r->prod_gate)) return ADSP_ERR_FULL;
  uint32_t st = __atomic_load_n(&r->swap_state, __ATOMIC_ACQUIRE), act = __atomic_load_n(&r->active_idx, __ATOMIC_ACQUIRE);
  int32_t rc = r->slots[act].vt.ring_push_n(r->slots[act].slab, evs, n);
  int64_t sb = adsp_s_core_swap_push_fanout(RACK_SLICE, st, act);
  if (sb >= 0) {
    int32_t rc2 = r->slots[sb].vt.ring_push_n(r->slots[sb].slab, evs, n);
    if (rc == ADSP_OK && rc2 != ADSP_OK) rc = rc2;
  }
  adsp_producer_leave(&r->prod_gate);
  return rc;
}
int adsp_swap_rack_destroy(struct adsp_swap_rack *r) {
  if (!r) return ADSP_ERR_ARG;
  if (r->failed || !adsp_producer_pause_and_wait(&r->prod_gate, ADSP_PAUSE_NS)) { r->failed = 1; return ADSP_SWAP_ERR_TIMEOUT; }
  adsp_swap_slot_free(&r->slots[0]); adsp_swap_slot_free(&r->slots[1]); free(r->xfade_buf); free(r->xfade_ptrs); memset(r, 0, sizeof(*r));
  return ADSP_OK;
}
