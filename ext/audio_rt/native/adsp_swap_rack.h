/* ext/audio_rt/native/adsp_swap_rack.h -- lock-free dual-slot pre-initialized hot-swap rack for
 * zero-allocation real-time kernel switching (< 1 us commit, optional smooth crossfade).
 *
 * Uses compiler __atomic_* builtins directly so the header compiles identically in strict C11 and C++17.
 */
#ifndef ALIEN_AUDIO_RT_ADSP_SWAP_RACK_H
#define ALIEN_AUDIO_RT_ADSP_SWAP_RACK_H

#include <stddef.h>
#include <stdint.h>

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
 * Ownership protocol:
 * - RT thread exclusively owns slots[active_idx] and xfade_buf/xfade_ptrs/xfade_total/xfade_pos.
 * - Control thread exclusively owns slots[1 - ctrl_active_idx] while swap_state == IDLE
 *   (or after acquiring swap_state == DONE and reclaiming back to IDLE).
 * - During PENDING/CROSSFADING, RT thread owns both slots until it flips active_idx and releases DONE.
 */
struct adsp_swap_rack {
  struct adsp_swap_slot slots[2];

  /* Immutable after adsp_swap_rack_init(). */
  uint32_t max_frames;
  uint32_t ch_in;
  uint32_t ch_out;
  float *xfade_buf;   /* Pre-allocated ch_out * max_frames floats (zero alloc on RT thread). */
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

  /* RT-thread-only crossfade progress (never touched by control thread after init). */
  uint32_t xfade_total;
  uint32_t xfade_pos;

  /* Producer pause/resume gate protecting push_events() across standby mutation/teardown. */
  struct adsp_producer_gate prod_gate;

  /* Relaxed atomic telemetry counters. */
  uint64_t swaps_completed;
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

/* Initialize rack with slot 0 active (`active_idx = 0`, `swap_state = IDLE`) and pre-allocate crossfade buffers.
 * Returns ADSP_OK (0) on success, or negative ADSP_ERR_* on invalid arguments or allocation/init failure. */
int adsp_swap_rack_init(struct adsp_swap_rack *r, const struct adsp_kernel_vtable *vt,
                        uint32_t sample_rate, uint32_t max_frames);

/* Off-critical-path (control thread): stage, init, and prefault `new_vt` into the standby slot.
 * Auto-reclaims DONE -> IDLE first. Returns ADSP_ERR_FULL if a swap is in flight (PENDING/CROSSFADING). */
int adsp_swap_rack_prepare(struct adsp_swap_rack *r, const struct adsp_kernel_vtable *new_vt,
                           uint32_t sample_rate);

/* Off-critical-path (control thread): apply an initial parameter to the staged standby slot before commit. */
int adsp_swap_rack_prepare_param(struct adsp_swap_rack *r, uint32_t param_id, double value);

/* Hot-path control commit (< 1 us, zero alloc/init/locks): requires swap_state == IDLE and standby_ready == 1.
 * Publishes `xfade_frames` and releases swap_state = ADSP_SWAP_PENDING. */
int adsp_swap_rack_commit(struct adsp_swap_rack *r, uint32_t xfade_frames);

/* Control-thread non-blocking reclaim: if swap_state == DONE (acquire), updates ctrl_active_idx, marks the
 * retired warm slot ready, and transitions swap_state -> IDLE. Returns 1 if reclaimed, 0 otherwise. */
int adsp_swap_rack_poll_reclaim(struct adsp_swap_rack *r);

/* Alias for adsp_swap_rack_poll_reclaim(). */
static inline int adsp_swap_rack_reclaim_standby(struct adsp_swap_rack *r) {
  return adsp_swap_rack_poll_reclaim(r);
}

/* Control-thread helper: free the quiescent standby slot slab (auto-reclaims DONE first).
 * Returns ADSP_OK on success or ADSP_ERR_FULL if a swap is in flight. */
int adsp_swap_rack_free_standby(struct adsp_swap_rack *r);

/* Ping-pong instant commit (< 100 ns): when both slots are already initialized (e.g. toggling W8 <-> W8b),
 * auto-reclaims DONE if needed and commits the warm standby slot directly without re-running init(). */
int adsp_swap_rack_commit_warm(struct adsp_swap_rack *r, uint32_t xfade_frames);

/* Real-time audio thread callback (zero alloc, zero syscalls, zero locks, wrapped in ADSP_RT_SCOPE_ENTER/LEAVE).
 * Runs active kernel, or active + standby with smooth C1 crossfade across arbitrary chunk sizes during swap. */
int32_t adsp_swap_rack_process(struct adsp_swap_rack *r, const float *const *ins,
                               float *const *outs, uint32_t frames);

/* Producer-thread event forwarder safely gated against concurrent standby mutation/teardown. */
int32_t adsp_swap_rack_push_events(struct adsp_swap_rack *r, const struct adsp_event *evs, uint32_t n);

/* Free both slot slabs and pre-allocated crossfade buffers (call only after RT thread quiescence). */
void adsp_swap_rack_destroy(struct adsp_swap_rack *r);

#ifdef __cplusplus
}
#endif

#endif /* ALIEN_AUDIO_RT_ADSP_SWAP_RACK_H */
