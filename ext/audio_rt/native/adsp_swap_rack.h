/* ext/audio_rt/native/adsp_swap_rack.h -- lock-free dual-slot pre-initialized hot-swap rack for
 * zero-allocation real-time kernel switching (< 1 us commit, optional smooth crossfade).
 *
 * Uses compiler __atomic_* builtins directly so the header compiles identically in strict C11 and C++17.
 */
#ifndef ALIEN_AUDIO_RT_ADSP_SWAP_RACK_H
#define ALIEN_AUDIO_RT_ADSP_SWAP_RACK_H

#include <stddef.h>
#include <stdint.h>
#if defined(_WIN32) && defined(ADSP_WIN32_INLINE_LEAVES) && !defined(ADSP_USE_WIN64_COFF_OBJ)
#include <string.h>
#endif

#include "adsp_gate.h"

#ifdef __cplusplus
extern "C" {
#endif

/* Atomic hot-swap state machine values. */
#define ADSP_SWAP_IDLE        0u
#define ADSP_SWAP_PENDING     1u
#define ADSP_SWAP_CROSSFADING 2u
#define ADSP_SWAP_DONE        3u

/* Maximum channels supported by a swap rack instance. */
#define ADSP_SWAP_MAX_CHANNELS 256u

/* Crossfade upper bounds (L1): at most 10 s of audio and <= 2^24 frames (exact IEEE-754 float32 t). */
#define ADSP_SWAP_MAX_XFADE_SECS   10u
#define ADSP_SWAP_MAX_XFADE_FRAMES 16777216u

/* Swap-rack-specific negative error codes (distinct from ADSP_ERR_FULL = swap in flight). */
#ifndef ADSP_ERR_RATE
#define ADSP_ERR_RATE (-6)
#endif
#define ADSP_SWAP_ERR_TIMEOUT (-7)

/* One pre-initialized kernel slot inside a dual-slot swap rack. */
struct adsp_swap_slot {
  struct adsp_kernel_vtable vt;
  void *slab;
  uint32_t slab_bytes;
  uint32_t slab_cap_bytes;
  uint32_t slab_align;
  int mlocked;
  uint32_t sample_rate;
  uint32_t max_frames;
  uint32_t ch_in;
  uint32_t ch_out;
  int initialized;
};

/* Lock-free dual-slot pre-initialized hot-swap rack.
 *
 * Threading & ownership protocol:
 * - Single-control-thread contract (L5): all control operations (init, prepare, prepare_param, commit,
 *   commit_warm, abort, poll_reclaim, free_standby, destroy) must be externally serialized by one control thread.
 * - RT thread exclusively owns slots[active_idx] and xfade_buf/xfade_ptrs/xfade_total/xfade_pos.
 * - Control thread exclusively owns slots[1 - ctrl_active_idx] while swap_state == IDLE
 *   (or after acquiring swap_state == DONE and reclaiming back to IDLE).
 * - During PENDING/CROSSFADING, RT thread owns both slots until it releases DONE (or control thread wins abort()).
 * - Event producer thread may call push_events() concurrently; during PENDING/CROSSFADING events are fanned out
 *   to both active and standby slots so no automation is lost across the crossfade.
 */
struct adsp_swap_rack {
  struct adsp_swap_slot slots[2];

  /* Immutable after adsp_swap_rack_init(). */
  uint32_t max_frames;
  uint32_t ch_in;
  uint32_t ch_out;
  float *xfade_buf;   /* Pre-allocated ch_out * max_frames floats (zero heap alloc on RT thread). */
  float **xfade_ptrs; /* Pre-allocated ch_out planar pointers into xfade_buf. */

  /* Lock-free atomic state words (acquire/release). */
  uint32_t active_idx; /* Atomic 0 or 1: current live slot index owned by RT thread. */
  uint32_t swap_state; /* Atomic: ADSP_SWAP_IDLE..ADSP_SWAP_DONE. */
  uint32_t gen;        /* Atomic swap generation counter (incremented on commit). */

  /* Published by control thread before releasing swap_state = PENDING; read by RT after acquiring PENDING. */
  uint32_t req_xfade_frames;

  /* Control-thread-only state (never touched by RT thread). */
  uint32_t ctrl_active_idx;
  int standby_ready;
  int failed; /* Latched to 1 on producer-gate timeout during destroy() to prevent use-after-free. */

  /* RT-thread-only crossfade progress (never touched by control thread after init). */
  uint32_t xfade_total;
  uint32_t xfade_pos;

  /* Producer pause/resume gate protecting push_events() across standby mutation/teardown. */
  struct adsp_producer_gate prod_gate;

  /* Relaxed atomic telemetry counters. */
  uint64_t swaps_completed;
  uint64_t swap_errors;
  uint64_t xfade_samples_rendered;
  uint64_t process_calls;
  uint64_t process_errors;
};

/* Acquire current swap_state atomically. */
static inline uint32_t adsp_swap_rack_state(const struct adsp_swap_rack *r) {
  return r ? __atomic_load_n(&r->swap_state, __ATOMIC_ACQUIRE) : ADSP_SWAP_IDLE;
}

/* Acquire current active slot index (0 or 1) atomically. */
static inline uint32_t adsp_swap_rack_active_idx(const struct adsp_swap_rack *r) {
  return r ? __atomic_load_n(&r->active_idx, __ATOMIC_ACQUIRE) : 0u;
}

/* Return reported latency_frames() of the currently active slot (for host PDC / latency alignment). */
static inline uint32_t adsp_swap_rack_active_latency(const struct adsp_swap_rack *r) {
  if (!r || r->max_frames == 0u) return 0u;
  uint32_t act = __atomic_load_n(&r->active_idx, __ATOMIC_ACQUIRE);
  return (r->slots[act].initialized && r->slots[act].vt.latency_frames)
             ? r->slots[act].vt.latency_frames()
             : 0u;
}

/* Initialize an uninitialized (or previously destroyed) rack with slot 0 active (`active_idx = 0`,
 * `swap_state = IDLE`) and pre-allocated crossfade buffers (L6: never call on an already-active rack).
 * Returns ADSP_OK (0) on success, or negative ADSP_ERR_* on invalid arguments or allocation/init failure. */
int adsp_swap_rack_init(struct adsp_swap_rack *r, const struct adsp_kernel_vtable *vt,
                        uint32_t sample_rate, uint32_t max_frames);

/* Off-critical-path (control thread): stage, init, and prefault `new_vt` into the standby slot.
 * Requires `sample_rate == active_slot.sample_rate` (returns ADSP_ERR_RATE on mismatch) and matching I/O
 * channel counts. Note: kernels with differing latency_frames() are allowed; hosts should query
 * adsp_swap_rack_active_latency() after swap completion to update PDC.
 * Auto-reclaims DONE -> IDLE first. Returns ADSP_ERR_FULL if a swap is in flight (PENDING/CROSSFADING),
 * or ADSP_SWAP_ERR_TIMEOUT if the event producer did not quiesce (PAUSE_REQ remains latched until quiescent). */
int adsp_swap_rack_prepare(struct adsp_swap_rack *r, const struct adsp_kernel_vtable *new_vt,
                           uint32_t sample_rate);

/* Off-critical-path (control thread): apply an initial parameter to the staged standby slot before commit.
 * Returns ADSP_ERR_FULL if a swap is in flight, or ADSP_SWAP_ERR_TIMEOUT if producer pause times out. */
int adsp_swap_rack_prepare_param(struct adsp_swap_rack *r, uint32_t param_id, double value);

/* Hot-path control commit (< 1 us, zero alloc/init/locks): requires swap_state == IDLE and standby_ready == 1.
 * Rejects xfade_frames > min(sample_rate * 10, 2^24) with ADSP_ERR_ARG.
 * Publishes `xfade_frames` and releases swap_state = ADSP_SWAP_PENDING. */
int adsp_swap_rack_commit(struct adsp_swap_rack *r, uint32_t xfade_frames);

/* Control-thread non-blocking abort: if swap_state is still PENDING (not yet started by RT thread),
 * atomically CAS transitions PENDING -> IDLE and restores standby_ready. Returns ADSP_OK if aborted,
 * or ADSP_ERR_FULL if no swap was pending or RT thread already entered CROSSFADING/DONE. */
int adsp_swap_rack_abort(struct adsp_swap_rack *r);

/* Control-thread non-blocking reclaim: if swap_state == DONE (acquire), updates ctrl_active_idx, marks the
 * retired warm slot ready, and transitions swap_state -> IDLE. Returns 1 if reclaimed, 0 otherwise. */
int adsp_swap_rack_poll_reclaim(struct adsp_swap_rack *r);

/* Alias for adsp_swap_rack_poll_reclaim(). */
static inline int adsp_swap_rack_reclaim_standby(struct adsp_swap_rack *r) {
  return adsp_swap_rack_poll_reclaim(r);
}

/* Control-thread helper: free the quiescent standby slot slab (auto-reclaims DONE first).
 * Returns ADSP_OK on success, ADSP_ERR_FULL if a swap is in flight, or ADSP_SWAP_ERR_TIMEOUT on gate timeout. */
int adsp_swap_rack_free_standby(struct adsp_swap_rack *r);

/* Ping-pong instant commit (< 100 ns): when both slots are already initialized (e.g. toggling W8 <-> W8b),
 * auto-reclaims DONE if needed and commits the warm standby slot directly without re-running init().
 * Note: resumes warm standby DSP state (filter/delay/ring state preserved); call prepare() for fresh state. */
int adsp_swap_rack_commit_warm(struct adsp_swap_rack *r, uint32_t xfade_frames);

/* Real-time audio thread callback (zero heap allocation, zero syscalls, zero locks). A host under the interposer
 * enters its callback scope first. Supports in-place buffers (`ins[c] == outs[c]`). Runs active kernel, or
 * standby + active with smooth C1 crossfade across arbitrary chunk sizes during swap; rolls back or
 * completes cleanly to DONE on single-kernel error without dropping audio or sticking in CROSSFADING. */
int32_t adsp_swap_rack_process(struct adsp_swap_rack *r, const float *const *ins,
                               float *const *outs, uint32_t frames);

/* Producer-thread event forwarder safely gated against concurrent standby mutation/teardown.
 * During PENDING/CROSSFADING, fans out the event batch to both active and standby slots. */
int32_t adsp_swap_rack_push_events(struct adsp_swap_rack *r, const struct adsp_event *evs, uint32_t n);

/* Free both slot slabs and pre-allocated crossfade buffers (call only after RT thread quiescence).
 * Returns ADSP_OK on clean teardown, or ADSP_SWAP_ERR_TIMEOUT if producer pause times out (sets r->failed = 1
 * and intentionally leaks slabs/buffers rather than risking use-after-free per design doc section 8.6). */
int adsp_swap_rack_destroy(struct adsp_swap_rack *r);

#if defined(_WIN32) && defined(ADSP_WIN32_INLINE_LEAVES) && !defined(ADSP_USE_WIN64_COFF_OBJ)
/* Inline copies of the Typed Alien-S hot-swap leaves; see adsp_gate.h for why Windows needs them. */
static inline int64_t adsp_s_swap_init_check(int64_t sr, int64_t mf, int64_t vmf, int64_t ci, int64_t co) {
  return (sr > 0 && mf > 0 && mf <= 4096 && vmf >= mf && co > 0 && co <= 256 && ci >= 0 && ci <= 256) ? 1 : 0;
}
static inline int64_t adsp_s_swap_finish_init(uint8_t *r, int64_t rl, uint64_t *xp, int64_t d, int64_t xb, int64_t xpa) {
  if (rl < 496 || !xp) return -1;
  uint32_t mf = (uint32_t)(d & 65535), ci = (uint32_t)((d >> 16) & 65535), co = (uint32_t)((d >> 32) & 65535);
  for (uint32_t c = 0; c < co; c++)
    adsp_s_w32_wu64((uint8_t *)xp, (size_t)c * 8u, (uint64_t)xb + (uint64_t)c * mf * 4u);
  adsp_s_w32_wu32(r, 384, mf); adsp_s_w32_wu32(r, 388, ci); adsp_s_w32_wu32(r, 392, co);
  adsp_s_w32_wu64(r, 400, (uint64_t)xb); adsp_s_w32_wu64(r, 408, (uint64_t)xpa); return 0;
}
static inline int64_t adsp_s_swap_reclaim_apply(uint8_t *r, int64_t rl, int64_t act) {
  if (rl < 496 || adsp_s_w32_ru32(r, 384) == 0u || adsp_s_w32_ru32(r, 440) != 0u) return 0;
  uint32_t a = (uint32_t)(act & 1);
  adsp_s_w32_wu32(r, 432, a); adsp_s_w32_wu32(r, 436, adsp_s_w32_ru32(r, (1u - a) * 192u + 184u) ? 1u : 0u); return 1;
}
static inline int64_t adsp_s_swap_commit_prep(uint8_t *r, int64_t rl, int64_t xf, int64_t warm, int64_t st, int64_t act0) {
  if (rl < 496 || xf < 0 || adsp_s_w32_ru32(r, 384) == 0u) return -2;
  if (adsp_s_w32_ru32(r, 440) != 0u) return -7;
  uint64_t max_xf = (uint64_t)adsp_s_w32_ru32(r, (adsp_s_w32_ru32(r, 432) & 1u) * 192u + 168u) * 10u;
  if (max_xf > 16777216u) max_xf = 16777216u;
  if ((uint64_t)xf > max_xf) return -2;
  if (warm && st == 3) {
    uint32_t a = (uint32_t)(act0 & 1);
    if (adsp_s_w32_ru32(r, (1u - a) * 192u + 184u) == 0u) return -2;
    adsp_s_w32_wu32(r, 432, a); st = 0;
  }
  if (st != 0) return -3;
  uint32_t cact = adsp_s_w32_ru32(r, 432) & 1u;
  if ((!warm && adsp_s_w32_ru32(r, 436) == 0u) || adsp_s_w32_ru32(r, (1u - cact) * 192u + 184u) == 0u) return -2;
  adsp_s_w32_wu32(r, 428, (uint32_t)xf); adsp_s_w32_wu32(r, 436, 0u); return 0;
}
static inline int64_t adsp_s_swap_ctrl_standby(const uint8_t *r, int64_t rl, int64_t fl, int64_t sr, int64_t nmf) {
  if (rl < 496) return -2;
  if (adsp_s_w32_ru32(r, 440) != 0u) return -7;
  uint32_t mf = adsp_s_w32_ru32(r, 384), mode = (uint32_t)(fl & 255), st = (uint32_t)((fl >> 8) & 255);
  uint32_t nci = (uint32_t)((fl >> 16) & 65535), nco = (uint32_t)((fl >> 32) & 65535);
  if (mf == 0u) return -2;
  if (mode == 2u && (sr <= 0 || nci != adsp_s_w32_ru32(r, 388) || nco != adsp_s_w32_ru32(r, 392) || nmf < (int64_t)mf)) return -2;
  if (mode == 2u && st == 3u) return 2;
  if (st != 0u) return -3;
  uint32_t cact = adsp_s_w32_ru32(r, 432) & 1u, sb = 1u - cact;
  if (mode == 2u && sr != (int64_t)adsp_s_w32_ru32(r, cact * 192u + 168u)) return -6;
  if (mode == 0u && (adsp_s_w32_ru32(r, 436) == 0u || adsp_s_w32_ru32(r, sb * 192u + 184u) == 0u)) return -2;
  return (int64_t)sb;
}
static inline int64_t adsp_s_swap_proc_validate(uint8_t *r, int64_t rl, const uint64_t *ins, const uint64_t *outs, int64_t fr) {
  if (rl < 496) return -3;
  uint32_t mf = adsp_s_w32_ru32(r, 384), ci = adsp_s_w32_ru32(r, 388), co = adsp_s_w32_ru32(r, 392);
  if (mf == 0u) return -3;
  if (fr == 0) return -2;
  if (fr < 0 || fr > (int64_t)mf || !outs) { adsp_s_w32_xadd(r, 488, 1); return -3; }
  if (!adsp_s_w32_nz64((const uint8_t *)outs, co) ||
      (ci > 0u && (!ins || !adsp_s_w32_nz64((const uint8_t *)ins, ci)))) {
    adsp_s_w32_xadd(r, 488, 1); return -1;
  }
  adsp_s_w32_xadd(r, 480, 1); return 0;
}
static inline int64_t adsp_s_swap_proc_xfade_step(uint8_t *r, int64_t rl, int64_t ro, int64_t rn, int64_t fr) {
  if (rl < 496) return 3;
  if (rn != 0 && ro == 0) { adsp_s_w32_xadd(r, 464, 1); return 1; }
  if (ro != 0 && rn == 0) { adsp_s_w32_xadd(r, 456, 1); adsp_s_w32_xadd(r, 464, 1); return 2; }
  if (ro != 0 && rn != 0) { adsp_s_w32_xadd(r, 488, 1); adsp_s_w32_xadd(r, 464, 1); return 3; }
  uint32_t xt = adsp_s_w32_ru32(r, 444), xp = adsp_s_w32_ru32(r, 448);
  uint32_t rem = xt > xp ? xt - xp : 0u;
  uint32_t fn = (fr <= 0) ? 0u : ((uint64_t)fr < rem ? (uint32_t)fr : rem);
  if (fn == 0u && xp > 0xFFFFFFF0u)
    { adsp_s_w32_xadd(r, 488, 1); adsp_s_w32_xadd(r, 464, 1); return 3; }
  return (int64_t)(((uint64_t)fn << 32) | (uint64_t)(uint32_t)(xp + 16u));
}
static inline int64_t adsp_s_swap_proc_xfade_done(uint8_t *r, int64_t rl, int64_t fn) {
  if (rl < 496 || fn < 0) return 0;
  uint64_t np = (uint64_t)adsp_s_w32_ru32(r, 448) + (uint64_t)fn;
  if (np > 0xFFFFFFFFull) return 0;
  uint32_t xt = adsp_s_w32_ru32(r, 444);
  adsp_s_w32_xadd(r, 472, (uint64_t)fn); adsp_s_w32_wu32(r, 448, (uint32_t)np);
  if (np >= xt) { adsp_s_w32_xadd(r, 456, 1); return 1; }
  return 0;
}
static inline int64_t adsp_s_swap_telemetry_inc(uint8_t *r, int64_t rl, int64_t off) {
  if (rl < 496 || off < 456 || off > 488 || (off & 7) != 0) return -1;
  adsp_s_w32_xadd(r, (size_t)off, 1); return 0;
}
/* The words are really floats, so they move as bytes, since a uint32_t write breaks strict
 * aliasing and lets the optimizer drop a zeroing that no float read can see. */
static inline int64_t adsp_s_core_swap_u32_move(uint32_t *d, int64_t doff, const uint32_t *s, int64_t soff, int64_t n) {
  if (!d || doff < 0 || soff < 0 || n <= 0) return 0;
  if (s) memcpy((uint8_t *)d + doff * 4, (const uint8_t *)s + soff * 4, (size_t)n * 4u);
  else memset((uint8_t *)d + doff * 4, 0, (size_t)n * 4u);
  return n;
}
static inline uint64_t adsp_s_chan64(const uint64_t *p, int64_t c) { return adsp_s_w32_ru64((const uint8_t *)p, (size_t)c * 8u); }
static inline int64_t adsp_s_core_swap_slot_begin(uint8_t *s, int64_t sl, int64_t nb, int64_t na) {
  if (!s || sl < 192) return 0;
  adsp_s_w32_wu32(s, 184, 0u); uint64_t slab = adsp_s_w32_ru64(s, 144);
  return (slab && na > 0 && (int64_t)adsp_s_w32_ru32(s, 156) >= nb && (int64_t)adsp_s_w32_ru32(s, 160) >= na && !(slab & (uint64_t)(na - 1))) ? 1 : 0;
}
static inline int64_t adsp_s_core_swap_abort(uint8_t *r, int64_t rl) {
  if (!r || rl < 496 || adsp_s_w32_ru32(r, 384) == 0u) return -2;
  if (adsp_s_w32_ru32(r, 440) != 0u) return -7;
  uint32_t exp = 1u, sb = 1u - (adsp_s_w32_ru32(r, 432) & 1u);
  if (!__atomic_compare_exchange_n((uint32_t *)(r + 420), &exp, 0u, 0, __ATOMIC_ACQ_REL, __ATOMIC_RELAXED)) return -3;
  adsp_s_w32_wu32(r, 436, adsp_s_w32_ru32(r, sb * 192u + 184u) ? 1u : 0u); return 0;
}
static inline int64_t adsp_s_core_swap_push_fanout(const uint8_t *r, int64_t rl, int64_t st, int64_t act) {
  if (!r || rl < 496 || (st != 1 && st != 2)) return -1;
  uint32_t sb = 1u - (uint32_t)(act & 1); return adsp_s_w32_ru32(r, sb * 192u + 184u) ? (int64_t)sb : -1;
}
/* Leaves round each operation once, so this copy mustn't contract an FMA. Clang honors the STDC
 * pragma in C and C++ alike; inside the body it ends with the block, so an includer's setting
 * survives. GCC ignores it and takes its own options pragma, while MSVC's precise model doesn't
 * fuse. Channel entries are float pointers, hence the memcpy read. */
#if defined(__GNUC__) && !defined(__clang__)
#pragma GCC push_options
#pragma GCC optimize ("fp-contract=off")
#endif
static inline int64_t adsp_s_core_swap_blend(const uint64_t *outs, const uint64_t *xfs, int64_t step, int64_t total, int64_t frames, int64_t chans) {
#if defined(__clang__)
#pragma STDC FP_CONTRACT OFF
#endif
  if (!outs || !xfs || frames < 0 || total < 0 || total > 16777216 || chans <= 0 || chans > 256) return -1;
  int64_t fade = (int64_t)((uint64_t)step >> 32), f = 0; uint32_t old_pos = (uint32_t)step - 16u;
  if (fade > frames || (int64_t)old_pos > total || fade > total - (int64_t)old_pos) return -1;
  for (int64_t c = 0; c < chans; c++) if (!adsp_s_chan64(outs, c) || !adsp_s_chan64(xfs, c)) return -1;
  float inv = 1.0f / (float)(total + 1);
  for (; f < fade; f++) {
    float t = (float)((uint64_t)old_pos + (uint64_t)f + 1ull) * inv, wn = t * t * (3.0f - 2.0f * t), wo = 1.0f - wn;
    for (int64_t c = 0; c < chans; c++) {
      float *o = (float *)(uintptr_t)adsp_s_chan64(outs, c);
      o[f] = wo * o[f] + wn * ((const float *)(uintptr_t)adsp_s_chan64(xfs, c))[f];
    }
  }
  for (int64_t c = 0; c < chans; c++)
    memcpy((float *)(uintptr_t)adsp_s_chan64(outs, c) + fade, (const float *)(uintptr_t)adsp_s_chan64(xfs, c) + fade, (size_t)(frames - fade) * 4u);
  return fade;
}
#if defined(__GNUC__) && !defined(__clang__)
#pragma GCC pop_options
#endif
static inline int64_t adsp_s_core_swap_proc_begin(uint8_t *r, int64_t rl) {
  if (!r || rl < 496) return 0;
  uint32_t st = __atomic_load_n((uint32_t *)(r + 420), __ATOMIC_ACQUIRE), act = __atomic_load_n((uint32_t *)(r + 416), __ATOMIC_RELAXED);
  if (st == 1u) {
    uint32_t exp = 1u;
    if (__atomic_compare_exchange_n((uint32_t *)(r + 420), &exp, 2u, 0, __ATOMIC_ACQ_REL, __ATOMIC_RELAXED)) {
      if (adsp_s_w32_ru32(r, 428) == 0u) {
        act = 1u - act; __atomic_store_n((uint32_t *)(r + 416), act, __ATOMIC_RELEASE);
        __atomic_store_n((uint32_t *)(r + 420), 3u, __ATOMIC_RELEASE); adsp_s_w32_xadd(r, 456, 1); st = 3u;
      } else { adsp_s_w32_wu32(r, 444, adsp_s_w32_ru32(r, 428)); adsp_s_w32_wu32(r, 448, 0u); st = 2u; }
    } else st = exp;
  }
  return (int64_t)((uint64_t)st | ((uint64_t)act << 32));
}
#endif /* _WIN32 && ADSP_WIN32_INLINE_LEAVES */

#ifdef __cplusplus
}
#endif

#endif /* ALIEN_AUDIO_RT_ADSP_SWAP_RACK_H */
