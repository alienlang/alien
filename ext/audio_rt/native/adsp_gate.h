/* Lock-free callback/producer gates, kernel vtable and relaxed telemetry.
 * Compiler atomics keep the public header compatible with C11 and C++17. */
#ifndef ALIEN_AUDIO_RT_ADSP_GATE_H
#define ALIEN_AUDIO_RT_ADSP_GATE_H

#include <stddef.h>
#include <stdint.h>
#if defined(_WIN32) && defined(ADSP_WIN32_INLINE_LEAVES) && !defined(ADSP_USE_WIN64_COFF_OBJ)
#include <string.h>
#endif

#include "../adsp_abi.h"

#ifdef __cplusplus
extern "C" {
#endif

/* Default host-slice admission ceiling H_max (section 8.1 / 8.2). */
#define ADSP_DEFAULT_H_MAX 4096u
#define ADSP_KERNEL_MAX_FRAMES_CEIL 4096u

/* Ignoring GAP: OPEN=!C&&!B, BUSY=B&&!C, CLOSING=B&&C, CLOSED=C&&!B. */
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

/* Each restart needs a fresh context; a closed gate is never reopened. */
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

/* Leaf layout pins. */
#define ADSP_OFFSET(type, field, offset) (offsetof(struct adsp_##type, field) == (offset))
#define ADSP_SHIM_LAYOUT (sizeof(struct adsp_gate) == 12 && sizeof(struct adsp_kernel_vtable) == 144 && \
  ADSP_OFFSET(gate, word, 0) && ADSP_OFFSET(gate, ready, 4) && ADSP_OFFSET(gate, ever_opened, 8) && \
  ADSP_GATE_C == 2u && ADSP_GATE_ADMITTED == 0 && ADSP_GATE_HELD == 1 && ADSP_GATE_CLOSED == 2 && \
  sizeof(struct adsp_shim_stats) == 96 && ADSP_OFFSET(shim_stats, callbacks_admitted, 0) && \
  ADSP_OFFSET(shim_stats, callbacks_rejected_closed, 16) && ADSP_OFFSET(shim_stats, callbacks_rejected_held, 24) && \
  ADSP_OFFSET(shim_stats, callbacks_oversized, 32) && ADSP_OFFSET(shim_stats, callbacks_bad_buffers, 40) && \
  ADSP_OFFSET(shim_stats, gap_frames_marked, 64))

/* Compare C layouts with generated leaf macros. */
#define ADSP_SIZED(T, L) (sizeof(struct adsp_##T) == L##_SIZEOF)
#define ADSP_SAME(T, L, f) ADSP_OFFSET(T, f, L##_OFF_##f)
#define ADSP_SAME4(T, L, a, b, c, d) (ADSP_SAME(T, L, a) && ADSP_SAME(T, L, b) && ADSP_SAME(T, L, c) && ADSP_SAME(T, L, d))
#define ADSP_SAME8(T, L, a, b, c, d, e, f, g, h) (ADSP_SAME4(T, L, a, b, c, d) && ADSP_SAME4(T, L, e, f, g, h))
#define ADSP_LEAF_LAYOUT (ADSP_SIZED(gate, gate_words) && ADSP_SIZED(kernel_vtable, kernel_vtable) && ADSP_SIZED(shim_stats, shim_stats) && \
  ADSP_SAME(gate, gate_words, word) && ADSP_SAME(gate, gate_words, ready) && ADSP_SAME(gate, gate_words, ever_opened) && \
  ADSP_SAME8(shim_stats, shim_stats, callbacks_admitted, callbacks_rejected_unready, callbacks_rejected_closed, callbacks_rejected_held, callbacks_oversized, callbacks_bad_buffers, chunk_errors, ts_discontinuities) && \
  ADSP_SAME4(shim_stats, shim_stats, gap_frames_marked, frames_rendered, restarts, min_callback_frames) && \
  ADSP_SAME(shim_stats, shim_stats, max_callback_frames))

#ifndef __cplusplus
/* Pack unsigned words into the leaf's signed ABI. */
static inline int64_t adsp_pack_u32(uint32_t lo, uint32_t hi) {
  return (int64_t)((uint64_t)lo | ((uint64_t)hi << 32));
}
#endif

/* Callback depth of the preloaded linux/adsp_rt_interpose_s.als, which aborts on RT-unsafe calls above 0. */
#ifdef ADSP_USE_RT_INTERPOSE
void adsp_rt_enter_callback(void);
void adsp_rt_leave_callback(void);
int adsp_rt_in_callback(void);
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

/* Publish immutable metadata before registering the OS callback. */
static inline void adsp_gate_publish_ready(struct adsp_gate *g) {
  __atomic_store_n(&g->ready, 1u, __ATOMIC_RELEASE);
}

/* First callback operation: acquire readiness. */
static inline int adsp_gate_is_ready(const struct adsp_gate *g) {
  return __atomic_load_n(&g->ready, __ATOMIC_ACQUIRE) != 0u ? 1 : 0;
}

/* Final start step: release OPEN | GAP; reject opened/retired gates. */
static inline int adsp_gate_open(struct adsp_gate *g) {
  if (g->ever_opened != 0u) return 0;
  g->ever_opened = 1u;
  __atomic_store_n(&g->word, ADSP_GATE_GAP, __ATOMIC_RELEASE);
  return 1;
}

/* OPEN: acquire BUSY and report old GAP. BUSY/CLOSING: set GAP unless closed, report HELD.
 * CLOSED: reject without touching slab. */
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

/* Mark GAP while holding B after a failed check or discontinuity. */
static inline void adsp_gate_mark_gap(struct adsp_gate *g) {
  (void)__atomic_fetch_or(&g->word, ADSP_GATE_GAP, __ATOMIC_RELAXED);
}

/* Release B on callback exit, preserving GAP/C. */
static inline void adsp_gate_exit(struct adsp_gate *g) {
  (void)__atomic_fetch_and(&g->word, ~ADSP_GATE_B, __ATOMIC_RELEASE);
}

/* Acquire the retired-context close request. */
static inline int adsp_gate_is_closed_req(const struct adsp_gate *g) {
  return (__atomic_load_n(&g->word, __ATOMIC_ACQUIRE) & ADSP_GATE_C) != 0u ? 1 : 0;
}

/* Relaxed increment. */
static inline void adsp_stat_inc(uint64_t *ctr) {
  (void)__atomic_fetch_add(ctr, 1u, __ATOMIC_RELAXED);
}

/* Relaxed add. */
static inline void adsp_stat_add(uint64_t *ctr, uint64_t n) {
  (void)__atomic_fetch_add(ctr, n, __ATOMIC_RELAXED);
}

#if (!defined(_WIN32) || !defined(ADSP_WIN32_INLINE_LEAVES) || defined(ADSP_USE_WIN64_COFF_OBJ)) && __has_include(<adsp_native_core_leaf_s.h>)
/* Declare the word views first so either header include order works. */
#include <adsp_native_core_leaf_s.h>
#ifndef __cplusplus
#define ADSP_GATE_SIG(f, ...) __builtin_types_compatible_p(__typeof__(&adsp_##f), __VA_ARGS__)
_Static_assert(ADSP_GATE_SIG(shim_stats_record_frames, void (*)(uint32_t *, uint32_t)) && ADSP_GATE_SIG(producer_try_enter, int32_t (*)(uint32_t *)) &&
  ADSP_GATE_SIG(shim_stats_init, void (*)(uint32_t *)) && ADSP_GATE_SIG(producer_gate_init, void (*)(uint32_t *)) &&
  ADSP_GATE_SIG(producer_leave, void (*)(uint32_t *)) && ADSP_GATE_SIG(producer_resume, void (*)(uint32_t *)), "adsp_gate ABI mismatch");
#undef ADSP_GATE_SIG
#endif
#define adsp_shim_stats_init adsp_gate_stats_init
#define adsp_shim_stats_record_frames adsp_gate_stats_record
#define adsp_producer_gate_init adsp_gate_producer_init
#define adsp_producer_try_enter adsp_gate_producer_enter
#define adsp_producer_leave adsp_gate_producer_leave
#define adsp_producer_resume adsp_gate_producer_resume
#define ADSP_GATE_PREFIX_(prefix) #prefix
#define ADSP_GATE_PREFIX(prefix) ADSP_GATE_PREFIX_(prefix)
#define ADSP_GATE_LINK(name) __asm__(ADSP_GATE_PREFIX(__USER_LABEL_PREFIX__) #name) __attribute__((visibility("default")))
#else
#define ADSP_GATE_LINK(name)
#endif

void adsp_shim_stats_init(struct adsp_shim_stats *st) ADSP_GATE_LINK(adsp_shim_stats_init); /* Clear; min starts at UINT32_MAX. */
void adsp_shim_stats_record_frames(struct adsp_shim_stats *st, uint32_t frames) ADSP_GATE_LINK(adsp_shim_stats_record_frames); /* Relaxed extrema CAS. */

uint64_t adsp_monotonic_ns(void); /* Bounded waits' monotonic clock. */
int adsp_gate_close_and_wait(struct adsp_gate *g, uint64_t timeout_ns); /* acq_rel close, acquire poll; timeout (0): retain context/slab, stop restarts. */

void adsp_producer_gate_init(struct adsp_producer_gate *pg) ADSP_GATE_LINK(adsp_producer_gate_init); /* Unpaused, inactive. */
int adsp_producer_try_enter(struct adsp_producer_gate *pg) ADSP_GATE_LINK(adsp_producer_try_enter); /* Acquire entry (1); paused/active (0). */
void adsp_producer_leave(struct adsp_producer_gate *pg) ADSP_GATE_LINK(adsp_producer_leave); /* Release ACTIVE. */
int adsp_producer_pause_and_wait(struct adsp_producer_gate *pg, uint64_t timeout_ns); /* Pause; quiescent (1), timeout (0). */
void adsp_producer_resume(struct adsp_producer_gate *pg) ADSP_GATE_LINK(adsp_producer_resume); /* Release PAUSE_REQ after setup. */
#undef ADSP_GATE_LINK
#undef ADSP_GATE_PREFIX
#undef ADSP_GATE_PREFIX_
int adsp_validate_kernel_vtable(const struct adsp_kernel_vtable *vt, uint32_t h_max); /* ABI 1, frames [1,4096], slab metrics, all pointers. */

void *adsp_slab_alloc(uint32_t slab_bytes, uint32_t slab_align, int *out_mlocked); /* Align, zero-prefault, try mlock; NULL on failure. */
void adsp_slab_free(void *slab, uint32_t slab_bytes, int mlocked); /* Free allocated slab. */

#if defined(_WIN32) && defined(ADSP_WIN32_INLINE_LEAVES) && !defined(ADSP_USE_WIN64_COFF_OBJ)
/* Non-COFF Windows copies: shim C files opt in; plain C++17 includes stay clean.
 * COFF and other targets link leaves instead. Shared byte helpers also serve CLAP/WASAPI. */
#ifndef ADSP_S_W32_U32_HELPERS
#define ADSP_S_W32_U32_HELPERS
#if defined(__BYTE_ORDER__) && defined(__ORDER_LITTLE_ENDIAN__) && __BYTE_ORDER__ != __ORDER_LITTLE_ENDIAN__
#error "adsp_native_leaf_s requires a little-endian target"
#endif
static inline uint32_t adsp_s_w32_ru32(const uint8_t *p, size_t o) { uint32_t v; memcpy(&v, p + o, 4); return v; }
static inline void adsp_s_w32_wu32(uint8_t *p, size_t o, uint32_t v) { memcpy(p + o, &v, 4); }
static inline void adsp_s_w32_wu64(uint8_t *p, size_t o, uint64_t v) { memcpy(p + o, &v, 8); }
#endif /* ADSP_S_W32_U32_HELPERS */
static inline uint16_t adsp_s_w32_ru16(const uint8_t *p, size_t o) { uint16_t v; memcpy(&v, p + o, 2); return v; }
static inline uint64_t adsp_s_w32_ru64(const uint8_t *p, size_t o) { uint64_t v; memcpy(&v, p + o, 8); return v; }
static inline void adsp_s_w32_wu16(uint8_t *p, size_t o, uint16_t v) { memcpy(p + o, &v, 2); }
static inline uint64_t adsp_s_w32_al64(const uint8_t *p, size_t o) { return __atomic_load_n((const uint64_t *)(p + o), __ATOMIC_ACQUIRE); }
static inline void adsp_s_w32_as64(uint8_t *p, size_t o, uint64_t v) { __atomic_store_n((uint64_t *)(p + o), v, __ATOMIC_RELEASE); }
static inline void adsp_s_w32_xadd(uint8_t *p, size_t o, uint64_t d) { (void)__atomic_fetch_add((uint64_t *)(p + o), d, __ATOMIC_RELAXED); }
static inline int adsp_s_w32_nz64(const uint8_t *p, uint64_t n) {
  for (uint64_t c = 0; c < n; c++) if (adsp_s_w32_ru64(p, (size_t)c * 8u) == 0u) return 0;
  return 1;
}
static inline uint32_t adsp_plg_w32_ru32(const uint8_t *p, size_t o) { uint32_t v; memcpy(&v, p + o, 4); return v; }
static inline void adsp_plg_w32_wu32(uint8_t *p, size_t o, uint32_t v) { memcpy(p + o, &v, 4); }
static inline int64_t adsp_s_wait_backoff_ns(int64_t s, int64_t n, int64_t to, int64_t it) {
  uint64_t us = (uint64_t)s, un = (uint64_t)n, ut = (uint64_t)to, ui = (uint64_t)it;
  if (ut == 0u || (us > 0u && un >= us && (un - us) >= ut) || ((us == 0u || un < us) && ui >= 2048u)) return 0;
  return (ui < 64u) ? 1 : (ui < 512u ? 50000 : 500000);
}
static inline int64_t adsp_s_vtable_ptrs_ok(const uint8_t *vt, int64_t vl, int64_t hm) {
  if (vl < 144 || hm <= 0 || hm > 65536) return 0;
  for (size_t o = 0; o < 144; o += 8) if (adsp_s_w32_ru64(vt, o) == 0u) return 0;
  return 1;
}
static inline int64_t adsp_s_slab_metrics_ok(int64_t mf, int64_t sb, int64_t sa) {
  if (mf >= 0 && (mf < 1 || mf > 4096)) return 0;
  return (sb >= 1 && sb <= 67108864 && sa >= 128 && sa <= 67108864 && (sa & (sa - 1)) == 0) ? 1 : 0;
}
static inline int64_t adsp_s_prefault(uint8_t *b, int64_t n, int64_t za) {
  if (n <= 0) return 0;
  if (za) memset(b, 0, (size_t)n);
  volatile uint8_t *vb = (volatile uint8_t *)b;
  for (int64_t o = 0; o < n; o += 4096) vb[o] = 0u;
  vb[n - 1] = 0u; return 0;
}
static inline int64_t adsp_s_core_monotonic_ns(int64_t a, int64_t b, int64_t is_qpc) {
  if (!is_qpc) return (int64_t)((uint64_t)a * 1000000000ull + (uint64_t)b);
  if (b <= 0) return 0;
  return (int64_t)(((uint64_t)a / b) * 1000000000ull + (((uint64_t)a % b) * 1000000000ull) / b);
}
#endif /* _WIN32 && ADSP_WIN32_INLINE_LEAVES */

#ifdef __cplusplus
}
#endif

#endif /* ALIEN_AUDIO_RT_ADSP_GATE_H */
