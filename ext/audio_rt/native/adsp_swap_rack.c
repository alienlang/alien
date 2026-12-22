/* ext/audio_rt/native/adsp_swap_rack.c -- Thin C11 vtable/32-bit-atomic/f32-smoothstep boundary delegating
 * lock-free dual-slot hot-swap validation, state transitions, slot reuse, zero-PLT buffer ops, and 64-bit
 * atomic telemetry to Typed Alien-S (`adsp_native_leaf_s.aln` + `adsp_shim_leaf_s.aln`; zero RT heap/locks). */
#include "adsp_swap_rack.h"
#include "adsp_native_leaf_s.h"
#if defined(ADSP_SWAP_USE_SHIM_S) && ADSP_SWAP_USE_SHIM_S
#include "adsp_shim_leaf_s.h"
#define SWAP_ZERO_F32(d, n) (void)adsp_s_sh_zero_u32((uint32_t *)(void *)(d), 0, (int64_t)(n))
#define SWAP_COPY_F32(d, df, s, sf, n) (void)adsp_s_sh_copy_u32((uint32_t *)(void *)(d), (int64_t)(df), (const uint32_t *)(const void *)(s), (int64_t)(sf), (int64_t)(n))
#define SWAP_REUSABLE(s, nb, na) ((int)adsp_s_sh_swap_slot_reusable((int64_t)(uintptr_t)(s)->slab, (int64_t)(s)->slab_cap_bytes, (int64_t)(s)->slab_align, (int64_t)(nb), (int64_t)(na)))
#define SWAP_ABORT_FIN(r) (void)adsp_s_sh_swap_abort_finish((uint8_t *)(r), (int64_t)sizeof(*(r)))
#define SWAP_FANOUT(r, st, a) adsp_s_sh_swap_push_fanout((const uint8_t *)(r), (int64_t)sizeof(*(r)), (int64_t)(st), (int64_t)(a))
#else /* Zero-PLT RT fallback loops: the empty asm barrier blocks memset/memcpy idiom recognition. */
#define SWAP_ZERO_F32(d, n) do { float *zd_ = (d); for (uint32_t zi_ = 0u; zi_ < (uint32_t)(n); zi_++) { zd_[zi_] = 0.0f; __asm__ __volatile__("" ::: "memory"); } } while (0)
#define SWAP_COPY_F32(d, df, s, sf, n) do { float *cd_ = (d) + (df); const float *cs_ = (s) + (sf); for (uint32_t ci_ = 0u; ci_ < (uint32_t)(n); ci_++) { cd_[ci_] = cs_[ci_]; __asm__ __volatile__("" ::: "memory"); } } while (0)
#define SWAP_REUSABLE(s, nb, na) ((s)->slab && (s)->slab_cap_bytes >= (nb) && (s)->slab_align >= (na))
#define SWAP_ABORT_FIN(r) ((r)->standby_ready = (r)->slots[1u - (r)->ctrl_active_idx].initialized ? 1 : 0)
#define SWAP_FANOUT(r, st, a) ((((st) == ADSP_SWAP_PENDING || (st) == ADSP_SWAP_CROSSFADING) && (r)->slots[1u - (a)].initialized) ? (int64_t)(1u - (a)) : -1)
#endif
#include <stdlib.h>
#include <string.h>

#define ADSP_SWAP_PROD_PAUSE_TIMEOUT_NS 50000000ull

_Static_assert(sizeof(struct adsp_swap_slot) == 192 && sizeof(struct adsp_swap_rack) == 496 &&
                   _Alignof(struct adsp_swap_rack) == 8 && offsetof(struct adsp_swap_slot, sample_rate) == 168 &&
                   offsetof(struct adsp_swap_slot, initialized) == 184 && offsetof(struct adsp_swap_rack, max_frames) == 384 &&
                   offsetof(struct adsp_swap_rack, ch_in) == 388 && offsetof(struct adsp_swap_rack, ch_out) == 392 &&
                   offsetof(struct adsp_swap_rack, xfade_buf) == 400 && offsetof(struct adsp_swap_rack, xfade_ptrs) == 408 &&
                   offsetof(struct adsp_swap_rack, active_idx) == 416 && offsetof(struct adsp_swap_rack, swap_state) == 420 &&
                   offsetof(struct adsp_swap_rack, gen) == 424 && offsetof(struct adsp_swap_rack, req_xfade_frames) == 428 &&
                   offsetof(struct adsp_swap_rack, ctrl_active_idx) == 432 && offsetof(struct adsp_swap_rack, standby_ready) == 436 &&
                   offsetof(struct adsp_swap_rack, failed) == 440 && offsetof(struct adsp_swap_rack, xfade_total) == 444 &&
                   offsetof(struct adsp_swap_rack, xfade_pos) == 448 && offsetof(struct adsp_swap_rack, prod_gate) == 452 &&
                   offsetof(struct adsp_swap_rack, swaps_completed) == 456 && offsetof(struct adsp_swap_rack, swap_errors) == 464 &&
                   offsetof(struct adsp_swap_rack, xfade_samples_rendered) == 472 &&
                   offsetof(struct adsp_swap_rack, process_calls) == 480 && offsetof(struct adsp_swap_rack, process_errors) == 488 &&
                   ADSP_SWAP_IDLE == 0u && ADSP_SWAP_PENDING == 1u && ADSP_SWAP_CROSSFADING == 2u && ADSP_SWAP_DONE == 3u &&
                   ADSP_SWAP_MAX_CHANNELS == 256u && ADSP_SWAP_MAX_XFADE_SECS == 10u && ADSP_SWAP_MAX_XFADE_FRAMES == 16777216u &&
                   ADSP_OK == 0 && ADSP_ERR_ARG == -2 && ADSP_ERR_FULL == -3 && ADSP_ERR_RATE == -6 && ADSP_SWAP_ERR_TIMEOUT == -7,
               "struct adsp_swap_rack ABI layout/constant mismatch");

static void adsp_swap_zero_outs(float *const *outs, uint32_t ch_out, uint32_t frames) {
  if (!outs || frames == 0u) return;
  for (uint32_t c = 0u; c < ch_out; c++) if (outs[c]) SWAP_ZERO_F32(outs[c], frames);
}
static void adsp_swap_slot_free(struct adsp_swap_slot *s) {
  if (!s) return;
  if (s->slab) adsp_slab_free(s->slab, s->slab_cap_bytes, s->mlocked);
  memset(s, 0, sizeof(*s));
}
static int adsp_swap_slot_setup(struct adsp_swap_slot *s, const struct adsp_kernel_vtable *vt, uint32_t sample_rate) {
  uint32_t nb = vt->slab_bytes(), na = vt->slab_align();
  s->initialized = 0;
  if (SWAP_REUSABLE(s, nb, na)) {
    memset(s->slab, 0, (size_t)nb);
  } else {
    if (s->slab) adsp_slab_free(s->slab, s->slab_cap_bytes, s->mlocked);
    s->slab = NULL; s->slab_cap_bytes = s->slab_align = 0u; s->mlocked = 0;
    int ml = 0; void *mem = adsp_slab_alloc(nb, na, &ml);
    if (!mem) return ADSP_ERR_SLAB;
    s->slab = mem; s->slab_cap_bytes = nb; s->slab_align = na; s->mlocked = ml;
  }
  int32_t rc = vt->init(s->slab, sample_rate);
  if (rc != ADSP_OK || (rc = vt->prefault(s->slab)) != ADSP_OK) return (int)rc;
  s->vt = *vt; s->slab_bytes = nb; s->sample_rate = sample_rate;
  s->max_frames = vt->max_frames(); s->ch_in = vt->channels_in(); s->ch_out = vt->channels_out();
  s->initialized = 1;
  return ADSP_OK;
}
static int adsp_swap_pause_sb(struct adsp_swap_rack *r, int64_t sb) {
  if (sb < 0) return (int)sb;
  return adsp_producer_pause_and_wait(&r->prod_gate, ADSP_SWAP_PROD_PAUSE_TIMEOUT_NS) ? (int)sb : ADSP_SWAP_ERR_TIMEOUT;
}

int adsp_swap_rack_init(struct adsp_swap_rack *r, const struct adsp_kernel_vtable *vt, uint32_t sample_rate, uint32_t max_frames) {
  if (!r || !vt || sample_rate == 0u || max_frames == 0u ||
      max_frames > ADSP_KERNEL_MAX_FRAMES_CEIL ||
      !adsp_validate_kernel_vtable(vt, ADSP_DEFAULT_H_MAX)) return ADSP_ERR_ARG;
  uint32_t ci = vt->channels_in(), co = vt->channels_out();
  if (!adsp_s_swap_init_check((int64_t)sample_rate, (int64_t)max_frames, (int64_t)vt->max_frames(), (int64_t)ci, (int64_t)co)) return ADSP_ERR_ARG;
  memset(r, 0, sizeof(*r));
  size_t nf = (size_t)co * (size_t)max_frames;
  float *xbuf = (float *)calloc(nf, sizeof(float)), **xptrs = (float **)calloc((size_t)co, sizeof(float *));
  if (!xbuf || !xptrs) { free(xbuf); free(xptrs); return ADSP_ERR_SLAB; }
  (void)adsp_s_prefault((uint8_t *)xbuf, (int64_t)(nf * sizeof(float)), 0);
  int rc = adsp_swap_slot_setup(&r->slots[0], vt, sample_rate);
  if (rc != ADSP_OK) { adsp_swap_slot_free(&r->slots[0]); free(xbuf); free(xptrs); memset(r, 0, sizeof(*r)); return rc; }
  int64_t dims = (int64_t)((uint64_t)max_frames | ((uint64_t)ci << 16) | ((uint64_t)co << 32));
  (void)adsp_s_swap_finish_init((uint8_t *)r, (int64_t)sizeof(*r), (uint64_t *)xptrs, dims, (int64_t)(uintptr_t)xbuf, (int64_t)(uintptr_t)xptrs);
  return ADSP_OK;
}
int adsp_swap_rack_poll_reclaim(struct adsp_swap_rack *r) {
  if (!r || __atomic_load_n(&r->swap_state, __ATOMIC_ACQUIRE) != ADSP_SWAP_DONE) return 0;
  if (!adsp_s_swap_reclaim_apply((uint8_t *)r, (int64_t)sizeof(*r), (int64_t)__atomic_load_n(&r->active_idx, __ATOMIC_ACQUIRE))) return 0;
  __atomic_store_n(&r->swap_state, ADSP_SWAP_IDLE, __ATOMIC_RELEASE);
  return 1;
}
int adsp_swap_rack_prepare(struct adsp_swap_rack *r, const struct adsp_kernel_vtable *new_vt, uint32_t sample_rate) {
  if (!r) return ADSP_ERR_ARG;
  if (r->failed) return ADSP_SWAP_ERR_TIMEOUT;
  if (!new_vt || !adsp_validate_kernel_vtable(new_vt, ADSP_DEFAULT_H_MAX)) return ADSP_ERR_ARG;
  uint32_t nci = new_vt->channels_in(), nco = new_vt->channels_out();
  uint32_t nmf = new_vt->max_frames();
  uint64_t bfl = 2ull | ((nci > ADSP_SWAP_MAX_CHANNELS ? 65535ull : (uint64_t)nci) << 16) |
                 ((nco > ADSP_SWAP_MAX_CHANNELS ? 65535ull : (uint64_t)nco) << 32);
  int64_t sb = -2;
  for (int p = 0; p < 2; p++) {
    uint64_t st = (uint64_t)__atomic_load_n(&r->swap_state, __ATOMIC_ACQUIRE);
    sb = adsp_s_swap_ctrl_standby((const uint8_t *)r, (int64_t)sizeof(*r),
                                  (int64_t)(bfl | (st << 8)), (int64_t)sample_rate,
                                  (int64_t)nmf);
    if (sb != 2 || p != 0) break;
    (void)adsp_swap_rack_poll_reclaim(r);
  }
  int sbi = adsp_swap_pause_sb(r, (sb == 2) ? ADSP_ERR_FULL : sb);
  if (sbi < 0) return sbi;
  r->standby_ready = 0;
  int rc = adsp_swap_slot_setup(&r->slots[(uint32_t)sbi], new_vt, sample_rate);
  if (rc == ADSP_OK) r->standby_ready = 1;
  adsp_producer_resume(&r->prod_gate);
  return rc;
}
int adsp_swap_rack_prepare_param(struct adsp_swap_rack *r, uint32_t param_id, double value) {
  if (!r) return ADSP_ERR_ARG;
  int sb = adsp_swap_pause_sb(r, adsp_s_swap_ctrl_standby((const uint8_t *)r, (int64_t)sizeof(*r), (int64_t)__atomic_load_n(&r->swap_state, __ATOMIC_ACQUIRE) << 8, 0, 0));
  if (sb < 0) return sb;
  int32_t rc = r->slots[(uint32_t)sb].vt.param_set(r->slots[(uint32_t)sb].slab, param_id, value);
  adsp_producer_resume(&r->prod_gate);
  return (int)rc;
}
static int adsp_swap_commit_impl(struct adsp_swap_rack *r, uint32_t xfade_frames, int64_t warm) {
  if (!r) return ADSP_ERR_ARG;
  uint32_t st0 = __atomic_load_n(&r->swap_state, __ATOMIC_ACQUIRE);
  uint32_t act0 = (warm && st0 == ADSP_SWAP_DONE) ? __atomic_load_n(&r->active_idx, __ATOMIC_ACQUIRE) : 0u;
  int rc = (int)adsp_s_swap_commit_prep((uint8_t *)r, (int64_t)sizeof(*r), (int64_t)xfade_frames, warm, (int64_t)st0, (int64_t)act0);
  if (rc != ADSP_OK) return rc;
  (void)__atomic_fetch_add(&r->gen, 1u, __ATOMIC_RELAXED);
  __atomic_store_n(&r->swap_state, ADSP_SWAP_PENDING, __ATOMIC_RELEASE);
  return ADSP_OK;
}
int adsp_swap_rack_commit(struct adsp_swap_rack *r, uint32_t xf) { return adsp_swap_commit_impl(r, xf, 0); }
int adsp_swap_rack_commit_warm(struct adsp_swap_rack *r, uint32_t xf) { return adsp_swap_commit_impl(r, xf, 1); }
int adsp_swap_rack_abort(struct adsp_swap_rack *r) {
  if (!r || r->max_frames == 0u) return ADSP_ERR_ARG;
  if (r->failed) return ADSP_SWAP_ERR_TIMEOUT;
  uint32_t exp = ADSP_SWAP_PENDING;
  if (!__atomic_compare_exchange_n(&r->swap_state, &exp, ADSP_SWAP_IDLE, 0, __ATOMIC_ACQ_REL, __ATOMIC_RELAXED)) return ADSP_ERR_FULL;
  SWAP_ABORT_FIN(r);
  return ADSP_OK;
}
int adsp_swap_rack_free_standby(struct adsp_swap_rack *r) {
  if (!r) return ADSP_ERR_ARG;
  (void)adsp_swap_rack_poll_reclaim(r);
  int sb = adsp_swap_pause_sb(r, adsp_s_swap_ctrl_standby((const uint8_t *)r, (int64_t)sizeof(*r), 1ll | ((int64_t)__atomic_load_n(&r->swap_state, __ATOMIC_ACQUIRE) << 8), 0, 0));
  if (sb < 0) return sb;
  r->standby_ready = 0; adsp_swap_slot_free(&r->slots[(uint32_t)sb]); adsp_producer_resume(&r->prod_gate);
  return ADSP_OK;
}
int32_t adsp_swap_rack_process(struct adsp_swap_rack *r, const float *const *ins, float *const *outs, uint32_t frames) {
  ADSP_RT_SCOPE_ENTER();
  if (!r) { ADSP_RT_SCOPE_LEAVE(); return ADSP_ERR_ARG; }
  int64_t v = adsp_s_swap_proc_validate((uint8_t *)r, (int64_t)sizeof(*r), (const uint64_t *)ins, (const uint64_t *)outs, (int64_t)frames);
  if (v < 0) { if (v == -1) adsp_swap_zero_outs(outs, r->ch_out, frames); ADSP_RT_SCOPE_LEAVE(); return (v == -2) ? ADSP_OK : ADSP_ERR_ARG; }
  uint32_t st = __atomic_load_n(&r->swap_state, __ATOMIC_ACQUIRE), act = __atomic_load_n(&r->active_idx, __ATOMIC_RELAXED);
  if (st == ADSP_SWAP_PENDING) {
    uint32_t exp = ADSP_SWAP_PENDING;
    if (__atomic_compare_exchange_n(&r->swap_state, &exp, ADSP_SWAP_CROSSFADING, 0, __ATOMIC_ACQ_REL, __ATOMIC_RELAXED)) {
      if (r->req_xfade_frames == 0u) {
        act = 1u - act; __atomic_store_n(&r->active_idx, act, __ATOMIC_RELEASE); __atomic_store_n(&r->swap_state, ADSP_SWAP_DONE, __ATOMIC_RELEASE);
        (void)adsp_s_swap_telemetry_inc((uint8_t *)r, (int64_t)sizeof(*r), 456); st = ADSP_SWAP_DONE;
      } else { r->xfade_total = r->req_xfade_frames; r->xfade_pos = 0u; st = ADSP_SWAP_CROSSFADING; }
    } else st = exp;
  }
  if (st == ADSP_SWAP_CROSSFADING) {
    struct adsp_swap_slot *old_s = &r->slots[act], *new_s = &r->slots[1u - act];
    /* Run standby FIRST into xfade_ptrs so in-place hosts (ins[c] == outs[c]) keep ins intact. */
    int32_t rc_new = new_s->vt.process(new_s->slab, ins, r->xfade_ptrs, frames);
    int32_t rc_old = old_s->vt.process(old_s->slab, ins, outs, frames);
    int64_t step = adsp_s_swap_proc_xfade_step((uint8_t *)r, (int64_t)sizeof(*r), (int64_t)rc_old, (int64_t)rc_new, (int64_t)frames);
    if (step == 1 || step == 2 || step == 3) {
      __atomic_store_n(&r->active_idx, (step == 2) ? (1u - act) : act, __ATOMIC_RELEASE);
      __atomic_store_n(&r->swap_state, ADSP_SWAP_DONE, __ATOMIC_RELEASE);
      if (step == 2) for (uint32_t c = 0u; c < r->ch_out; c++) SWAP_COPY_F32(outs[c], 0u, r->xfade_ptrs[c], 0u, frames);
      else if (step == 3) adsp_swap_zero_outs(outs, r->ch_out, frames);
      ADSP_RT_SCOPE_LEAVE(); return (step == 3) ? rc_old : ADSP_OK;
    }
    uint32_t fade_n = (uint32_t)((uint64_t)step >> 32), old_pos = (uint32_t)((uint64_t)step & 0xFFFFFFFFu) - 16u;
    float inv_denom = 1.0f / (float)((uint64_t)r->xfade_total + 1ull);
    for (uint32_t f = 0u; f < fade_n; f++) {
      float t = (float)((uint64_t)old_pos + (uint64_t)f + 1ull) * inv_denom, w_new = t * t * (3.0f - 2.0f * t), w_old = 1.0f - w_new;
      for (uint32_t c = 0u; c < r->ch_out; c++) outs[c][f] = w_old * outs[c][f] + w_new * r->xfade_ptrs[c][f];
    }
    if (fade_n < frames) for (uint32_t c = 0u; c < r->ch_out; c++) SWAP_COPY_F32(outs[c], fade_n, r->xfade_ptrs[c], fade_n, frames - fade_n);
    if (adsp_s_swap_proc_xfade_done((uint8_t *)r, (int64_t)sizeof(*r), (int64_t)fade_n)) {
      __atomic_store_n(&r->active_idx, 1u - act, __ATOMIC_RELEASE); __atomic_store_n(&r->swap_state, ADSP_SWAP_DONE, __ATOMIC_RELEASE);
    }
    ADSP_RT_SCOPE_LEAVE(); return ADSP_OK;
  }
  int32_t rc = r->slots[act].vt.process(r->slots[act].slab, ins, outs, frames);
  if (rc != ADSP_OK) { adsp_swap_zero_outs(outs, r->ch_out, frames); (void)adsp_s_swap_telemetry_inc((uint8_t *)r, (int64_t)sizeof(*r), 488); }
  ADSP_RT_SCOPE_LEAVE(); return rc;
}
int32_t adsp_swap_rack_push_events(struct adsp_swap_rack *r, const struct adsp_event *evs, uint32_t n) {
  if (!r || r->max_frames == 0u || (!evs && n > 0u)) return ADSP_ERR_ARG;
  if (n == 0u) return ADSP_OK;
  if (!adsp_producer_try_enter(&r->prod_gate)) return ADSP_ERR_FULL;
  uint32_t st = __atomic_load_n(&r->swap_state, __ATOMIC_ACQUIRE), act = __atomic_load_n(&r->active_idx, __ATOMIC_ACQUIRE);
  int32_t rc = r->slots[act].vt.ring_push_n(r->slots[act].slab, evs, n);
  int64_t sb = SWAP_FANOUT(r, st, act);
  if (sb >= 0) {
    int32_t rc2 = r->slots[(uint32_t)sb].vt.ring_push_n(r->slots[(uint32_t)sb].slab, evs, n);
    if (rc == ADSP_OK && rc2 != ADSP_OK) rc = rc2;
  }
  adsp_producer_leave(&r->prod_gate);
  return rc;
}
int adsp_swap_rack_destroy(struct adsp_swap_rack *r) {
  if (!r) return ADSP_ERR_ARG;
  if (r->failed || !adsp_producer_pause_and_wait(&r->prod_gate, ADSP_SWAP_PROD_PAUSE_TIMEOUT_NS)) { r->failed = 1; return ADSP_SWAP_ERR_TIMEOUT; }
  adsp_swap_slot_free(&r->slots[0]); adsp_swap_slot_free(&r->slots[1]); free(r->xfade_buf); free(r->xfade_ptrs); memset(r, 0, sizeof(*r));
  return ADSP_OK;
}
