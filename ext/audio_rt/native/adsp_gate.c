/* ext/audio_rt/native/adsp_gate.c -- control-thread quiescence wait, producer pause/resume handshake,
 * kernel vtable validation, and prefaulted aligned slab allocation (docs/ALIEN-AUDIO-DSP-DESIGN.md section 8.6;
 * Windows portability added per Phase 3 section 4.4 while keeping POSIX paths unchanged). */
#ifndef _WIN32
#define _POSIX_C_SOURCE 200809L
#endif

#include "adsp_gate.h"

#ifdef _WIN32
#ifndef WIN32_LEAN_AND_MEAN
#define WIN32_LEAN_AND_MEAN
#endif
#include <malloc.h>
#include <stdlib.h>
#include <string.h>
#include <windows.h>
#else
#include <sched.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <time.h>
#endif

void adsp_shim_stats_init(struct adsp_shim_stats *st) {
  if (!st) return;
  memset(st, 0, sizeof(*st));
  st->min_callback_frames = UINT32_MAX;
}

void adsp_shim_stats_record_frames(struct adsp_shim_stats *st, uint32_t frames) {
  if (!st) return;
  uint32_t cur_min = __atomic_load_n(&st->min_callback_frames, __ATOMIC_RELAXED);
  while (frames < cur_min) {
    if (__atomic_compare_exchange_n(&st->min_callback_frames, &cur_min, frames, 0,
                                    __ATOMIC_RELAXED, __ATOMIC_RELAXED)) {
      break;
    }
  }
  uint32_t cur_max = __atomic_load_n(&st->max_callback_frames, __ATOMIC_RELAXED);
  while (frames > cur_max) {
    if (__atomic_compare_exchange_n(&st->max_callback_frames, &cur_max, frames, 0,
                                    __ATOMIC_RELAXED, __ATOMIC_RELAXED)) {
      break;
    }
  }
}

uint64_t adsp_monotonic_ns(void) {
#ifdef _WIN32
  LARGE_INTEGER freq, ctr;
  if (!QueryPerformanceFrequency(&freq) || freq.QuadPart <= 0 || !QueryPerformanceCounter(&ctr)) {
    return 0u;
  }
  uint64_t q = (uint64_t)ctr.QuadPart;
  uint64_t f = (uint64_t)freq.QuadPart;
  return (q / f) * 1000000000ull + ((q % f) * 1000000000ull) / f;
#else
  struct timespec ts;
  if (clock_gettime(CLOCK_MONOTONIC, &ts) != 0) return 0u;
  return (uint64_t)ts.tv_sec * 1000000000ull + (uint64_t)ts.tv_nsec;
#endif
}

static void adsp_backoff_sleep(uint32_t iter) {
#ifdef _WIN32
  if (iter < 64u) {
    SwitchToThread();
  } else {
    Sleep((iter < 512u) ? 0u : 1u);
  }
#else
  if (iter < 64u) {
    sched_yield();
  } else {
    struct timespec req;
    req.tv_sec = 0;
    req.tv_nsec = (iter < 512u) ? 50000L : 500000L; /* 50 us -> 500 us */
    nanosleep(&req, NULL);
  }
#endif
}

int adsp_gate_close_and_wait(struct adsp_gate *g, uint64_t timeout_ns) {
  if (!g) return 0;
  /* Atomic fetch_or(C, acq_rel) closes gate regardless of sampled state (OPEN->CLOSED, BUSY->CLOSING). */
  uint32_t prev = __atomic_fetch_or(&g->word, ADSP_GATE_C, __ATOMIC_ACQ_REL);
  if ((prev & ADSP_GATE_B) == 0u) return 1;

  uint64_t start = adsp_monotonic_ns();
  uint32_t iter = 0u;
  for (;;) {
    if ((__atomic_load_n(&g->word, __ATOMIC_ACQUIRE) & ADSP_GATE_B) == 0u) return 1;
    uint64_t now = adsp_monotonic_ns();
    if (timeout_ns == 0u || (start > 0u && now >= start && (now - start) >= timeout_ns) ||
        ((start == 0u || now < start) && iter >= 2048u)) {
      return 0;
    }
    adsp_backoff_sleep(iter++);
  }
}

void adsp_producer_gate_init(struct adsp_producer_gate *pg) {
  if (!pg) return;
  __atomic_store_n(&pg->word, 0u, __ATOMIC_RELAXED);
}

int adsp_producer_try_enter(struct adsp_producer_gate *pg) {
  if (!pg) return 0;
  uint32_t cur = __atomic_load_n(&pg->word, __ATOMIC_RELAXED);
  for (;;) {
    if ((cur & (ADSP_PROD_PAUSE_REQ | ADSP_PROD_ACTIVE)) != 0u) return 0;
    uint32_t next = cur | ADSP_PROD_ACTIVE;
    if (__atomic_compare_exchange_n(&pg->word, &cur, next, 0, __ATOMIC_ACQUIRE, __ATOMIC_RELAXED)) {
      return 1;
    }
  }
}

void adsp_producer_leave(struct adsp_producer_gate *pg) {
  if (!pg) return;
  (void)__atomic_fetch_and(&pg->word, ~ADSP_PROD_ACTIVE, __ATOMIC_RELEASE);
}

int adsp_producer_pause_and_wait(struct adsp_producer_gate *pg, uint64_t timeout_ns) {
  if (!pg) return 0;
  uint32_t prev = __atomic_fetch_or(&pg->word, ADSP_PROD_PAUSE_REQ, __ATOMIC_ACQ_REL);
  if ((prev & ADSP_PROD_ACTIVE) == 0u) return 1;

  uint64_t start = adsp_monotonic_ns();
  uint32_t iter = 0u;
  for (;;) {
    if ((__atomic_load_n(&pg->word, __ATOMIC_ACQUIRE) & ADSP_PROD_ACTIVE) == 0u) return 1;
    uint64_t now = adsp_monotonic_ns();
    if (timeout_ns == 0u || (start > 0u && now >= start && (now - start) >= timeout_ns) ||
        ((start == 0u || now < start) && iter >= 2048u)) {
      return 0;
    }
    adsp_backoff_sleep(iter++);
  }
}

void adsp_producer_resume(struct adsp_producer_gate *pg) {
  if (!pg) return;
  (void)__atomic_fetch_and(&pg->word, ~ADSP_PROD_PAUSE_REQ, __ATOMIC_RELEASE);
}

int adsp_validate_kernel_vtable(const struct adsp_kernel_vtable *vt, uint32_t h_max) {
  if (!vt || h_max == 0u || h_max > 65536u) return 0;
  if (!vt->abi_version || !vt->layout_hash || !vt->slab_bytes || !vt->slab_align ||
      !vt->max_frames || !vt->channels_in || !vt->channels_out || !vt->latency_frames ||
      !vt->ring_capacity || !vt->init || !vt->param_set || !vt->table_set || !vt->bank_set ||
      !vt->prefault || !vt->position || !vt->ring_push_n || !vt->process || !vt->process_interleaved) {
    return 0;
  }
  if (vt->abi_version() != ADSP_ABI_VERSION_V1) return 0;
  uint32_t mf = vt->max_frames();
  if (mf < 1u || mf > ADSP_KERNEL_MAX_FRAMES_CEIL) return 0;
  uint32_t sb = vt->slab_bytes();
  uint32_t sa = vt->slab_align();
  if (sb == 0u || sb > 67108864u) return 0; /* <= 64 MiB */
  if (sa < 128u || sa > 67108864u || (sa & (sa - 1u)) != 0u) return 0;
  return 1;
}

void *adsp_slab_alloc(uint32_t slab_bytes, uint32_t slab_align, int *out_mlocked) {
  if (out_mlocked) *out_mlocked = 0;
  if (slab_bytes == 0u || slab_bytes > 67108864u || slab_align < 128u ||
      slab_align > 67108864u || (slab_align & (slab_align - 1u)) != 0u) {
    return NULL;
  }
  size_t al = (size_t)slab_align;
  if (al < sizeof(void *)) al = sizeof(void *);
  void *ptr = NULL;
#ifdef _WIN32
  ptr = _aligned_malloc((size_t)slab_bytes, al);
  if (!ptr) return NULL;
#else
  if (posix_memalign(&ptr, al, (size_t)slab_bytes) != 0 || !ptr) return NULL;
#endif
  /* Prefault every page before handing to real-time thread. */
  memset(ptr, 0, (size_t)slab_bytes);
  volatile uint8_t *p = (volatile uint8_t *)ptr;
  for (size_t off = 0; off < (size_t)slab_bytes; off += 4096u) {
    p[off] = 0u;
  }
  p[(size_t)slab_bytes - 1u] = 0u;
#ifndef _WIN32
  if (out_mlocked && mlock(ptr, (size_t)slab_bytes) == 0) {
    *out_mlocked = 1;
  }
#endif
  return ptr;
}

void adsp_slab_free(void *slab, uint32_t slab_bytes, int mlocked) {
  if (!slab) return;
#ifdef _WIN32
  (void)slab_bytes;
  (void)mlocked;
  _aligned_free(slab);
#else
  if (mlocked && slab_bytes > 0u) {
    (void)munlock(slab, (size_t)slab_bytes);
  }
  free(slab);
#endif
}
