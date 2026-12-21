/* ext/audio_rt/native/adsp_gate.c -- Thin OS/32-bit-atomic C11 boundary delegating shim stats init,
 * backoff policy, kernel vtable/slab validation, and page prefault to Typed Alien-S
 * (`lib/audio_rt/adsp_native_leaf_s.aln`; Windows + POSIX portable). */
#ifndef _WIN32
#define _POSIX_C_SOURCE 200809L
#endif
#include "adsp_gate.h"
#include "adsp_native_leaf_s.h"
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

_Static_assert(sizeof(struct adsp_shim_stats) == 96 && _Alignof(struct adsp_shim_stats) == 8 &&
                   offsetof(struct adsp_shim_stats, min_callback_frames) == 88 &&
                   offsetof(struct adsp_shim_stats, max_callback_frames) == 92 &&
                   sizeof(struct adsp_kernel_vtable) == 144 && sizeof(struct adsp_gate) == 12 &&
                   sizeof(struct adsp_producer_gate) == 4 && ADSP_ABI_VERSION_V1 == 1u &&
                   ADSP_KERNEL_MAX_FRAMES_CEIL == 4096u && ADSP_DEFAULT_H_MAX == 4096u,
               "adsp_gate ABI layout/constant mismatch");

void adsp_shim_stats_init(struct adsp_shim_stats *st) {
  if (st) (void)adsp_s_shim_stats_init((uint8_t *)st, (int64_t)sizeof(*st));
}
void adsp_shim_stats_record_frames(struct adsp_shim_stats *st, uint32_t frames) {
  if (!st) return;
  uint32_t cur = __atomic_load_n(&st->min_callback_frames, __ATOMIC_RELAXED);
  while (frames < cur && !__atomic_compare_exchange_n(&st->min_callback_frames, &cur, frames, 0, __ATOMIC_RELAXED, __ATOMIC_RELAXED)) {}
  cur = __atomic_load_n(&st->max_callback_frames, __ATOMIC_RELAXED);
  while (frames > cur && !__atomic_compare_exchange_n(&st->max_callback_frames, &cur, frames, 0, __ATOMIC_RELAXED, __ATOMIC_RELAXED)) {}
}

uint64_t adsp_monotonic_ns(void) {
#ifdef _WIN32
  LARGE_INTEGER freq, ctr;
  if (!QueryPerformanceFrequency(&freq) || freq.QuadPart <= 0 || !QueryPerformanceCounter(&ctr)) return 0u;
  uint64_t q = (uint64_t)ctr.QuadPart, f = (uint64_t)freq.QuadPart;
  return (q / f) * 1000000000ull + ((q % f) * 1000000000ull) / f;
#else
  struct timespec ts;
  return (clock_gettime(CLOCK_MONOTONIC, &ts) == 0)
             ? ((uint64_t)ts.tv_sec * 1000000000ull + (uint64_t)ts.tv_nsec) : 0u;
#endif
}

static int adsp_wait_bit_clear(uint32_t *word, uint32_t set_bit, uint32_t wait_bit, uint64_t timeout_ns) {
  if ((__atomic_fetch_or(word, set_bit, __ATOMIC_ACQ_REL) & wait_bit) == 0u) return 1;
  uint64_t start = adsp_monotonic_ns();
  for (uint32_t iter = 0u;; iter++) {
    if ((__atomic_load_n(word, __ATOMIC_ACQUIRE) & wait_bit) == 0u) return 1;
    int64_t step = adsp_s_wait_backoff_ns((int64_t)start, (int64_t)adsp_monotonic_ns(),
                                          (int64_t)timeout_ns, (int64_t)iter);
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

int adsp_gate_close_and_wait(struct adsp_gate *g, uint64_t timeout_ns) {
  return g ? adsp_wait_bit_clear(&g->word, ADSP_GATE_C, ADSP_GATE_B, timeout_ns) : 0;
}
void adsp_producer_gate_init(struct adsp_producer_gate *pg) {
  if (pg) __atomic_store_n(&pg->word, 0u, __ATOMIC_RELAXED);
}
int adsp_producer_try_enter(struct adsp_producer_gate *pg) {
  if (!pg) return 0;
  uint32_t cur = __atomic_load_n(&pg->word, __ATOMIC_RELAXED);
  for (;;) {
    if ((cur & (ADSP_PROD_PAUSE_REQ | ADSP_PROD_ACTIVE)) != 0u) return 0;
    if (__atomic_compare_exchange_n(&pg->word, &cur, cur | ADSP_PROD_ACTIVE, 0, __ATOMIC_ACQUIRE, __ATOMIC_RELAXED))
      return 1;
  }
}
void adsp_producer_leave(struct adsp_producer_gate *pg) {
  if (pg) (void)__atomic_fetch_and(&pg->word, ~ADSP_PROD_ACTIVE, __ATOMIC_RELEASE);
}
int adsp_producer_pause_and_wait(struct adsp_producer_gate *pg, uint64_t timeout_ns) {
  return pg ? adsp_wait_bit_clear(&pg->word, ADSP_PROD_PAUSE_REQ, ADSP_PROD_ACTIVE, timeout_ns) : 0;
}
void adsp_producer_resume(struct adsp_producer_gate *pg) {
  if (pg) (void)__atomic_fetch_and(&pg->word, ~ADSP_PROD_PAUSE_REQ, __ATOMIC_RELEASE);
}

int adsp_validate_kernel_vtable(const struct adsp_kernel_vtable *vt, uint32_t h_max) {
  if (!vt || !adsp_s_vtable_ptrs_ok((const uint8_t *)vt, (int64_t)sizeof(*vt), (int64_t)h_max)) return 0;
  if (vt->abi_version() != ADSP_ABI_VERSION_V1) return 0;
  return (int)adsp_s_slab_metrics_ok((int64_t)vt->max_frames(), (int64_t)vt->slab_bytes(), (int64_t)vt->slab_align());
}

void *adsp_slab_alloc(uint32_t slab_bytes, uint32_t slab_align, int *out_mlocked) {
  if (out_mlocked) *out_mlocked = 0;
  if (!adsp_s_slab_metrics_ok(-1, (int64_t)slab_bytes, (int64_t)slab_align)) return NULL;
  size_t al = (size_t)slab_align < sizeof(void *) ? sizeof(void *) : (size_t)slab_align;
  void *ptr = NULL;
#ifdef _WIN32
  if (!(ptr = _aligned_malloc((size_t)slab_bytes, al))) return NULL;
#else
  if (posix_memalign(&ptr, al, (size_t)slab_bytes) != 0 || !ptr) return NULL;
#endif
  (void)adsp_s_prefault((uint8_t *)ptr, (int64_t)slab_bytes, 1);
#ifndef _WIN32
  if (out_mlocked && mlock(ptr, (size_t)slab_bytes) == 0) *out_mlocked = 1;
#endif
  return ptr;
}

void adsp_slab_free(void *slab, uint32_t slab_bytes, int mlocked) {
  if (!slab) return;
#ifdef _WIN32
  (void)slab_bytes; (void)mlocked; _aligned_free(slab);
#else
  if (mlocked && slab_bytes > 0u) (void)munlock(slab, (size_t)slab_bytes);
  free(slab);
#endif
}
