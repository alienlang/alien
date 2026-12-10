/* ext/audio_rt/native/adsp_gate.h -- shared lock-free callback gate, producer pause/resume handshake,
 * kernel ABI vtable, and relaxed atomic shim telemetry (docs/ALIEN-AUDIO-DSP-DESIGN.md sections 8.1, 8.2, 8.6).
 *
 * Uses compiler __atomic_* builtins directly so the header compiles identically in strict C11 and C++17
 * (required by both CoreAudio/AAudio C shims and the Oboe C++ comparator host).
 */
#ifndef ALIEN_AUDIO_RT_ADSP_GATE_H
#define ALIEN_AUDIO_RT_ADSP_GATE_H

#include <stddef.h>
#include <stdint.h>

#include "../adsp_abi.h"

#ifdef __cplusplus
extern "C" {
#endif

/* Default host-slice admission ceiling H_max (section 8.1 / 8.2). */
#define ADSP_DEFAULT_H_MAX 4096u
#define ADSP_KERNEL_MAX_FRAMES_CEIL 4096u

/* Single atomic callback gate bits (section 8.6).
 * States ignoring GAP:
 *   OPEN    : !C && !B
 *   BUSY    :  B && !C
 *   CLOSING :  B &&  C
 *   CLOSED  :  C && !B
 */
#define ADSP_GATE_B   (1u << 0)
#define ADSP_GATE_C   (1u << 1)
#define ADSP_GATE_GAP (1u << 2)

/* Decision returned by adsp_gate_try_enter(). */
enum adsp_gate_decision {
  ADSP_GATE_ADMITTED = 0,
  ADSP_GATE_HELD     = 1,
  ADSP_GATE_CLOSED   = 2
};

/* Kernel C ABI dispatch table matching ADSP_DECLARE_KERNEL(p). */
struct adsp_kernel_vtable {
  uint32_t (*abi_version)(void);
  uint64_t (*layout_hash)(void);
  uint32_t (*slab_bytes)(void);
  uint32_t (*slab_align)(void);
  uint32_t (*max_frames)(void);
  uint32_t (*channels_in)(void);
  uint32_t (*channels_out)(void);
  uint32_t (*latency_frames)(void);
  uint32_t (*ring_capacity)(void);
  int32_t (*init)(void *slab, uint32_t sample_rate);
  int32_t (*param_set)(void *slab, uint32_t id, double value);
  int32_t (*table_set)(void *slab, uint32_t table_id, const float *data, uint32_t n);
  int32_t (*bank_set)(void *slab, uint32_t bank_id, const double *coeffs, uint32_t n);
  int32_t (*prefault)(const void *slab);
  int32_t (*position)(const void *slab, uint32_t *pos);
  int32_t (*ring_push_n)(void *slab, const struct adsp_event *evs, uint32_t n);
  int32_t (*process)(void *slab, const float *const *in, float *const *out, uint32_t frames);
  int32_t (*process_interleaved)(void *slab, const float *in, float *out, uint32_t frames);
};

#define ADSP_KERNEL_VTABLE(p) \
  { p##_abi_version, p##_layout_hash, p##_slab_bytes, p##_slab_align, p##_max_frames, \
    p##_channels_in, p##_channels_out, p##_latency_frames, p##_ring_capacity, \
    p##_init, p##_param_set, p##_table_set, p##_bank_set, p##_prefault, \
    p##_position, p##_ring_push_n, p##_process, p##_process_interleaved }

/* Single-context lock-free callback gate (section 8.6).
 * Every restart allocates a fresh context; a closed gate is never reopened. */
struct adsp_gate {
  uint32_t word;        /* Atomic gate word (B | C | GAP). */
  uint32_t ready;       /* Atomic ready publication word (0 until metadata initialized). */
  uint32_t ever_opened; /* Control-thread-only guard preventing gate reuse across restarts. */
};

/* Single-producer lock-free pause/resume handshake so one producer thread survives restarts cleanly (section 8.6). */
struct adsp_producer_gate {
  uint32_t word; /* Bit 0 = active producer inside ring_push_n/position; Bit 1 = pause_req. */
};

#define ADSP_PROD_ACTIVE    (1u << 0)
#define ADSP_PROD_PAUSE_REQ (1u << 1)

/* Relaxed atomic shim counters (safe to increment outside the callback gate). */
struct adsp_shim_stats {
  uint64_t callbacks_admitted;
  uint64_t callbacks_rejected_unready;
  uint64_t callbacks_rejected_closed;
  uint64_t callbacks_rejected_held;
  uint64_t callbacks_oversized;
  uint64_t callbacks_bad_buffers;
  uint64_t chunk_errors;
  uint64_t ts_discontinuities;
  uint64_t gap_frames_marked;
  uint64_t frames_rendered;
  uint64_t restarts;
  uint32_t min_callback_frames;
  uint32_t max_callback_frames;
};

/* Optional RT-interposer callback hooks for Linux/macOS/Android-emu testing. */
#ifdef ADSP_USE_RT_INTERPOSE
#include "../linux/adsp_rt_interpose.h"
#define ADSP_RT_SCOPE_ENTER() adsp_rt_enter_callback()
#define ADSP_RT_SCOPE_LEAVE() adsp_rt_leave_callback()
#else
#define ADSP_RT_SCOPE_ENTER() ((void)0)
#define ADSP_RT_SCOPE_LEAVE() ((void)0)
#endif

/* Initialize gate in CLOSED state with ready = 0. */
static inline void adsp_gate_init(struct adsp_gate *g) {
  __atomic_store_n(&g->word, ADSP_GATE_C, __ATOMIC_RELAXED);
  __atomic_store_n(&g->ready, 0u, __ATOMIC_RELAXED);
  g->ever_opened = 0u;
}

/* Publish immutable stream-lifetime validation metadata before registering OS callback. */
static inline void adsp_gate_publish_ready(struct adsp_gate *g) {
  __atomic_store_n(&g->ready, 1u, __ATOMIC_RELEASE);
}

/* Acquire ready word as the first operation of every callback. */
static inline int adsp_gate_is_ready(const struct adsp_gate *g) {
  return __atomic_load_n(&g->ready, __ATOMIC_ACQUIRE) != 0u ? 1 : 0;
}

/* Open gate as the final step of start: release store of OPEN | GAP (fails if already opened/retired). */
static inline int adsp_gate_open(struct adsp_gate *g) {
  if (g->ever_opened != 0u) return 0;
  g->ever_opened = 1u;
  __atomic_store_n(&g->word, ADSP_GATE_GAP, __ATOMIC_RELEASE);
  return 1;
}

/* Callback entry CAS loop (section 8.6):
 * - On OPEN: swaps to BUSY (acquire), takes old GAP in *out_gap, returns ADSP_GATE_ADMITTED.
 * - On BUSY/CLOSING: atomically ORs GAP unless C is set, returns ADSP_GATE_HELD.
 * - On CLOSED: returns ADSP_GATE_CLOSED without touching slab. */
static inline enum adsp_gate_decision adsp_gate_try_enter(struct adsp_gate *g, int *out_gap) {
  uint32_t cur = __atomic_load_n(&g->word, __ATOMIC_RELAXED);
  for (;;) {
    if ((cur & ADSP_GATE_B) != 0u) {
      if ((cur & (ADSP_GATE_C | ADSP_GATE_GAP)) == 0u) {
        uint32_t next = cur | ADSP_GATE_GAP;
        if (!__atomic_compare_exchange_n(&g->word, &cur, next, 0, __ATOMIC_RELAXED, __ATOMIC_RELAXED)) {
          continue;
        }
      }
      if (out_gap) *out_gap = 0;
      return ADSP_GATE_HELD;
    }
    if ((cur & ADSP_GATE_C) != 0u) {
      if (out_gap) *out_gap = 0;
      return ADSP_GATE_CLOSED;
    }
    uint32_t next = ADSP_GATE_B;
    if (__atomic_compare_exchange_n(&g->word, &cur, next, 0, __ATOMIC_ACQUIRE, __ATOMIC_RELAXED)) {
      if (out_gap) *out_gap = ((cur & ADSP_GATE_GAP) != 0u) ? 1 : 0;
      return ADSP_GATE_ADMITTED;
    }
  }
}

/* Mark GAP while holding B (e.g. failed check, oversized slice, negative chunk status, or 0-frame jump). */
static inline void adsp_gate_mark_gap(struct adsp_gate *g) {
  (void)__atomic_fetch_or(&g->word, ADSP_GATE_GAP, __ATOMIC_RELAXED);
}

/* Exit admitted callback: single release fetch-and clearing B (leaves OPEN or CLOSED, preserves GAP/C). */
static inline void adsp_gate_exit(struct adsp_gate *g) {
  (void)__atomic_fetch_and(&g->word, ~ADSP_GATE_B, __ATOMIC_RELEASE);
}

/* Check whether C is already set (relaxed control-thread check for retired-context teardown requests). */
static inline int adsp_gate_is_closed_req(const struct adsp_gate *g) {
  return (__atomic_load_n(&g->word, __ATOMIC_ACQUIRE) & ADSP_GATE_C) != 0u ? 1 : 0;
}

/* Relaxed atomic counter increment helper. */
static inline void adsp_stat_inc(uint64_t *ctr) {
  (void)__atomic_fetch_add(ctr, 1u, __ATOMIC_RELAXED);
}

/* Relaxed atomic counter add helper. */
static inline void adsp_stat_add(uint64_t *ctr, uint64_t n) {
  (void)__atomic_fetch_add(ctr, n, __ATOMIC_RELAXED);
}

/* Initialize shim statistics structure (min_callback_frames = UINT32_MAX until first admitted call). */
void adsp_shim_stats_init(struct adsp_shim_stats *st);

/* Record observed callback frame count range using lock-free relaxed CAS. */
void adsp_shim_stats_record_frames(struct adsp_shim_stats *st, uint32_t frames);

/* Monotonic nanosecond clock for bounded control-thread quiescence waits. */
uint64_t adsp_monotonic_ns(void);

/* Control-thread close: atomic fetch_or(C, acq_rel) then acquire poll until B == 0 within timeout_ns.
 * Returns 1 when quiescent, 0 on timeout (non-quiescent: caller must keep context/slab alive and stop restarts). */
int adsp_gate_close_and_wait(struct adsp_gate *g, uint64_t timeout_ns);

/* Initialize producer handshake gate in unpaused, inactive state. */
void adsp_producer_gate_init(struct adsp_producer_gate *pg);

/* Producer attempts to enter ring_push_n/position section; returns 1 if admitted, 0 if pause requested. */
int adsp_producer_try_enter(struct adsp_producer_gate *pg);

/* Producer leaves ring_push_n/position section (release ordering). */
void adsp_producer_leave(struct adsp_producer_gate *pg);

/* Control thread requests producer pause and waits until no producer is active (1 = quiescent, 0 = timeout). */
int adsp_producer_pause_and_wait(struct adsp_producer_gate *pg, uint64_t timeout_ns);

/* Control thread resumes producer after setup completes (release ordering). */
void adsp_producer_resume(struct adsp_producer_gate *pg);

/* Validate kernel vtable invariants (abi_version == 1, 1 <= max_frames <= 4096, valid slab align/bytes). */
int adsp_validate_kernel_vtable(const struct adsp_kernel_vtable *vt, uint32_t h_max);

/* Allocate, align, zero-prefault, and best-effort mlock a kernel slab. Returns NULL on failure. */
void *adsp_slab_alloc(uint32_t slab_bytes, uint32_t slab_align, int *out_mlocked);

/* Free a slab allocated by adsp_slab_alloc(). */
void adsp_slab_free(void *slab, uint32_t slab_bytes, int mlocked);

#ifdef __cplusplus
}
#endif

#endif /* ALIEN_AUDIO_RT_ADSP_GATE_H */
