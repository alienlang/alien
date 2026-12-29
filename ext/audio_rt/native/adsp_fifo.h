/* ext/audio_rt/native/adsp_fifo.h -- Lock-free SPSC float32 audio ring FIFO for section 8.5 full-duplex
 * far-end, send, and Android capture buffering. Zero allocation after init, zero locks, pure C11 atomics.
 */
#ifndef ALIEN_AUDIO_RT_ADSP_FIFO_H
#define ALIEN_AUDIO_RT_ADSP_FIFO_H

#include <stddef.h>
#include <stdint.h>

#if defined(_WIN32) && defined(ADSP_WIN32_INLINE_LEAVES) && !defined(ADSP_USE_WIN64_COFF_OBJ)
#include <string.h>
#endif

#ifdef __cplusplus
#define ADSP_FIFO_ALIGN128 alignas(128)
extern "C" {
#else
#define ADSP_FIFO_ALIGN128 _Alignas(128)
#endif

struct adsp_spsc_fifo {
  float *buf;
  uint32_t cap_frames; /* Power of two >= 2. */
  uint32_t chans;      /* 1..32 interleaved channels per frame. */
  uint32_t mask;       /* cap_frames - 1. */
  /* Separate 128-byte aligned producer/consumer indices (Apple Silicon cache line). */
  ADSP_FIFO_ALIGN128 uint32_t wr_idx;
  ADSP_FIFO_ALIGN128 uint32_t rd_idx;
};

/* Initialize SPSC FIFO over caller-owned buffer `backing` of `cap_frames * chans` floats.
 * `cap_frames` must be a power of two >= 2 and `chans` in [1, 32]. Returns 0 on success, -1 on error. */
int adsp_fifo_init(struct adsp_spsc_fifo *f, float *backing, uint32_t cap_frames, uint32_t chans);

/* Reset indices to empty (call only when neither producer nor consumer is active). */
void adsp_fifo_reset(struct adsp_spsc_fifo *f);

/* Approximate available frames to read (acquire load of wr_idx vs relaxed rd_idx). */
uint32_t adsp_fifo_avail_read(const struct adsp_spsc_fifo *f);

/* Approximate free frames available to write. */
uint32_t adsp_fifo_avail_write(const struct adsp_spsc_fifo *f);

/* Push up to `n_frames` interleaved frames from `src`. Returns number of frames actually pushed. */
uint32_t adsp_fifo_push(struct adsp_spsc_fifo *f, const float *src, uint32_t n_frames);

/* Pop up to `n_frames` interleaved frames into `dst` (or discard when `dst == NULL`).
 * Returns number of frames actually popped. */
uint32_t adsp_fifo_pop(struct adsp_spsc_fifo *f, float *dst, uint32_t n_frames);

#if defined(_WIN32) && defined(ADSP_WIN32_INLINE_LEAVES) && !defined(ADSP_USE_WIN64_COFF_OBJ)
/* Inline copies of the four Typed Alien-S FIFO leaves. Only adsp_fifo.c (and the tests that exercise
 * these copies) defines ADSP_WIN32_INLINE_LEAVES, because Windows links no leaf object unless
 * ADSP_USE_WIN64_COFF_OBJ is set. A plain include of this header stays self-contained C++17.
 * The guarded byte-access helpers are shared with adsp_gate.h, so the two headers work alone or
 * together in any order without this one pulling in the gate or the kernel ABI. */
#ifndef ADSP_S_W32_U32_HELPERS
#define ADSP_S_W32_U32_HELPERS
#if defined(__BYTE_ORDER__) && defined(__ORDER_LITTLE_ENDIAN__) && __BYTE_ORDER__ != __ORDER_LITTLE_ENDIAN__
#error "adsp_native_leaf_s requires a little-endian target"
#endif
static inline uint32_t adsp_s_w32_ru32(const uint8_t *p, size_t o) { uint32_t v; memcpy(&v, p + o, 4); return v; }
static inline void adsp_s_w32_wu32(uint8_t *p, size_t o, uint32_t v) { memcpy(p + o, &v, 4); }
static inline void adsp_s_w32_wu64(uint8_t *p, size_t o, uint64_t v) { memcpy(p + o, &v, 8); }
#endif /* ADSP_S_W32_U32_HELPERS */
static inline int64_t adsp_s_fifo_init(uint8_t *f, int64_t fl, int64_t ba, int64_t cap, int64_t ch) {
  if (fl < 384 || ba == 0 || cap < 2 || cap > 2147483648ll || (cap & (cap - 1)) != 0 || ch < 1 || ch > 32) return -1;
  adsp_s_w32_wu64(f, 0, (uint64_t)ba); adsp_s_w32_wu32(f, 8, (uint32_t)cap);
  adsp_s_w32_wu32(f, 12, (uint32_t)ch); adsp_s_w32_wu32(f, 16, (uint32_t)(cap - 1));
  return 0;
}
static inline int64_t adsp_s_fifo_plan(const uint8_t *f, int64_t fl, int64_t wr, int64_t rd, int64_t nf_pop, int64_t *out) {
  int64_t nf = nf_pop & 0xFFFFFFFFll, is_pop = nf_pop >> 32;
  if (fl < 384 || nf <= 0 || !out) return 0;
  uint32_t cap = adsp_s_w32_ru32(f, 8), ch = adsp_s_w32_ru32(f, 12), mask = adsp_s_w32_ru32(f, 16);
  uint32_t used = (uint32_t)((uint32_t)wr - (uint32_t)rd);
  uint32_t avail = is_pop ? used : (used >= cap ? 0u : cap - used);
  uint32_t take = (uint32_t)nf < avail ? (uint32_t)nf : avail;
  uint32_t idx = is_pop ? (uint32_t)rd : (uint32_t)wr, start = idx & mask;
  if (cap < 2u || ch < 1u || ch > 32u || used > cap || take == 0u || start >= cap) return 0;
  uint32_t first = (cap - start) < take ? (cap - start) : take;
  out[0] = (int64_t)((uint64_t)take | ((uint64_t)(uint32_t)(idx + take) << 32));
  out[1] = (int64_t)start * (int64_t)ch; out[2] = (int64_t)first * (int64_t)ch; out[3] = (int64_t)(take - first) * (int64_t)ch;
  return 1;
}
static inline int64_t adsp_s_core_fifo_avail(const uint8_t *f, int64_t fl, int64_t is_write) {
  if (!f || fl < 384) return 0;
  uint32_t wr = __atomic_load_n((const uint32_t *)(f + 128), is_write ? __ATOMIC_RELAXED : __ATOMIC_ACQUIRE);
  uint32_t rd = __atomic_load_n((const uint32_t *)(f + 256), is_write ? __ATOMIC_ACQUIRE : __ATOMIC_RELAXED);
  uint32_t used = wr - rd, c = adsp_s_w32_ru32(f, 8); return !is_write ? used : used >= c ? 0 : c - used;
}
static inline int64_t adsp_s_core_fifo_clear(uint8_t *f, int64_t fl, int64_t rel) {
  if (!f || fl < 384) return 0;
  __atomic_store_n((uint32_t *)(f + 128), 0u, rel ? __ATOMIC_RELEASE : __ATOMIC_RELAXED);
  __atomic_store_n((uint32_t *)(f + 256), 0u, rel ? __ATOMIC_RELEASE : __ATOMIC_RELAXED); return 0;
}
#endif /* _WIN32 && ADSP_WIN32_INLINE_LEAVES */

#ifdef __cplusplus
}
#endif

#endif /* ALIEN_AUDIO_RT_ADSP_FIFO_H */
