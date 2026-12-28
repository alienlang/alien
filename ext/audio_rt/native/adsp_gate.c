#ifndef _WIN32
#define _POSIX_C_SOURCE 200809L
#endif
#if defined(_WIN32) && !defined(ADSP_USE_WIN64_COFF_OBJ)
#define ADSP_WIN32_INLINE_LEAVES 1
#endif
#include "adsp_gate.h"
#if !defined(_WIN32) || defined(ADSP_USE_WIN64_COFF_OBJ)
#include <adsp_native_leaf_s.h>
#include <adsp_native_core_leaf_s.h>
#endif
#if defined(__BYTE_ORDER__) && defined(__ORDER_LITTLE_ENDIAN__) && __BYTE_ORDER__ != __ORDER_LITTLE_ENDIAN__
#error "adsp_gate requires a little-endian target"
#endif
#ifdef _WIN32
#ifndef WIN32_LEAN_AND_MEAN
#define WIN32_LEAN_AND_MEAN
#endif
#include <malloc.h>
#include <stdlib.h>
#include <windows.h>
#else
#include <sched.h>
#include <stdlib.h>
#include <sys/mman.h>
#include <time.h>
#endif
#define SIZE(t, a) sizeof(struct adsp_##t) == a##_SIZEOF
#define STAT(f) && ADSP_OFFSET(shim_stats, f, adspshimstats_OFF_##f)
#define VT(f) && ADSP_OFFSET(kernel_vtable, f, adspkernelvtable_OFF_##f)
_Static_assert(sizeof(struct adsp_shim_stats) == 96 && _Alignof(struct adsp_shim_stats) == 8 &&
  ADSP_OFFSET(shim_stats, min_callback_frames, 88) && ADSP_OFFSET(shim_stats, max_callback_frames, 92) &&
  sizeof(struct adsp_kernel_vtable) == 144 && sizeof(struct adsp_gate) == 12 && sizeof(struct adsp_producer_gate) == 4 &&
  ADSP_ABI_VERSION_V1 == 1u && ADSP_KERNEL_MAX_FRAMES_CEIL == 4096u && ADSP_DEFAULT_H_MAX == 4096u
#if !defined(_WIN32) || defined(ADSP_USE_WIN64_COFF_OBJ)
  && SIZE(shim_stats, adspshimstats) STAT(callbacks_admitted) STAT(callbacks_rejected_unready) STAT(callbacks_rejected_closed)
  STAT(callbacks_rejected_held) STAT(callbacks_oversized) STAT(callbacks_bad_buffers) STAT(chunk_errors) STAT(ts_discontinuities)
  STAT(gap_frames_marked) STAT(frames_rendered) STAT(restarts) STAT(min_callback_frames) STAT(max_callback_frames)
  && SIZE(kernel_vtable, adspkernelvtable) VT(abi_version) VT(layout_hash) VT(slab_bytes) VT(slab_align) VT(max_frames) VT(channels_in) VT(channels_out)
  VT(latency_frames) VT(ring_capacity) VT(init) VT(param_set) VT(table_set) VT(bank_set) VT(prefault)
  VT(position) VT(ring_push_n) VT(process) VT(process_interleaved)
  && SIZE(producer_gate, adspproducergate) && ADSP_OFFSET(producer_gate, word, adspproducergate_OFF_word)
#endif
  , "adsp_gate ABI mismatch");
void adsp_shim_stats_init(struct adsp_shim_stats *st) { if (st) adsp_s_shim_stats_init((uint8_t *)st, sizeof(*st)); }
void adsp_shim_stats_record_frames(struct adsp_shim_stats *st, uint32_t frames) { if (st) adsp_s_core_stats_record((uint8_t *)st, sizeof(*st), frames); }
uint64_t adsp_monotonic_ns(void) {
#ifdef _WIN32
  LARGE_INTEGER freq, ctr;
  if (!QueryPerformanceFrequency(&freq) || !QueryPerformanceCounter(&ctr)) return 0u;
  return (uint64_t)adsp_s_core_monotonic_ns((int64_t)ctr.QuadPart, (int64_t)freq.QuadPart, 1);
#else
  struct timespec ts;
  return (clock_gettime(CLOCK_MONOTONIC, &ts) == 0) ? (uint64_t)adsp_s_core_monotonic_ns(ts.tv_sec, ts.tv_nsec, 0) : 0u;
#endif
}
static int adsp_wait_bit_clear(uint32_t *word, uint32_t set_bit, uint32_t wait_bit, uint64_t timeout_ns) {
  if ((__atomic_fetch_or(word, set_bit, __ATOMIC_ACQ_REL) & wait_bit) == 0u) return 1;
  uint64_t start = adsp_monotonic_ns();
  for (uint32_t iter = 0u;; iter++) {
    if ((__atomic_load_n(word, __ATOMIC_ACQUIRE) & wait_bit) == 0u) return 1;
    int64_t step = adsp_s_wait_backoff_ns((int64_t)start, (int64_t)adsp_monotonic_ns(), (int64_t)timeout_ns, iter);
    if (step <= 0) return 0;
#ifdef _WIN32
    if (step == 1) SwitchToThread();
    else Sleep((step <= 50000) ? 0u : 1u);
#else
    if (step == 1) sched_yield();
    else { struct timespec req = { 0, (long)step }; nanosleep(&req, NULL); }
#endif
  }
}
int adsp_gate_close_and_wait(struct adsp_gate *g, uint64_t timeout_ns) { return g ? adsp_wait_bit_clear(&g->word, ADSP_GATE_C, ADSP_GATE_B, timeout_ns) : 0; }
void adsp_producer_gate_init(struct adsp_producer_gate *pg) { if (pg) __atomic_store_n(&pg->word, 0u, __ATOMIC_RELAXED); }
int adsp_producer_try_enter(struct adsp_producer_gate *pg) { return pg ? (int)adsp_s_core_producer_try_enter((uint8_t *)pg, sizeof(*pg)) : 0; }
void adsp_producer_leave(struct adsp_producer_gate *pg) { if (pg) __atomic_fetch_and(&pg->word, ~ADSP_PROD_ACTIVE, __ATOMIC_RELEASE); }
int adsp_producer_pause_and_wait(struct adsp_producer_gate *pg, uint64_t t) { return pg ? adsp_wait_bit_clear(&pg->word, ADSP_PROD_PAUSE_REQ, ADSP_PROD_ACTIVE, t) : 0; }
void adsp_producer_resume(struct adsp_producer_gate *pg) { if (pg) __atomic_fetch_and(&pg->word, ~ADSP_PROD_PAUSE_REQ, __ATOMIC_RELEASE); }
int adsp_validate_kernel_vtable(const struct adsp_kernel_vtable *vt, uint32_t h_max) {
  if (!vt || !adsp_s_vtable_ptrs_ok((const uint8_t *)vt, sizeof(*vt), h_max)) return 0;
  if (vt->abi_version() != ADSP_ABI_VERSION_V1) return 0;
  return (int)adsp_s_slab_metrics_ok(vt->max_frames(), vt->slab_bytes(), vt->slab_align());
}
void *adsp_slab_alloc(uint32_t slab_bytes, uint32_t slab_align, int *out_mlocked) {
  if (out_mlocked) *out_mlocked = 0;
  if (!adsp_s_slab_metrics_ok(-1, slab_bytes, slab_align)) return NULL;
  size_t al = slab_align < sizeof(void *) ? sizeof(void *) : slab_align;
  void *ptr = NULL;
#ifdef _WIN32
  if (!(ptr = _aligned_malloc(slab_bytes, al))) return NULL;
#else
  if (posix_memalign(&ptr, al, slab_bytes) != 0 || !ptr) return NULL;
#endif
  adsp_s_prefault((uint8_t *)ptr, slab_bytes, 1);
#ifndef _WIN32
  if (out_mlocked && mlock(ptr, slab_bytes) == 0) *out_mlocked = 1;
#endif
  return ptr;
}
void adsp_slab_free(void *slab, uint32_t slab_bytes, int mlocked) {
  if (!slab) return;
#ifdef _WIN32
  (void)slab_bytes; (void)mlocked; _aligned_free(slab);
#else
  if (mlocked && slab_bytes > 0u) munlock(slab, slab_bytes);
  free(slab);
#endif
}
