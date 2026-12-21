/* ext/audio_rt/native/adsp_fifo.c -- Thin C11 32-bit-atomic ABI wrapper delegating lock-free SPSC
 * float32 ring FIFO validation & wraparound planning to Typed Alien-S (`lib/audio_rt/adsp_native_leaf_s.aln`). */
#include "adsp_fifo.h"
#include "adsp_native_leaf_s.h"
#include <string.h>

_Static_assert(sizeof(struct adsp_spsc_fifo) == 384 && _Alignof(struct adsp_spsc_fifo) == 128 &&
                   offsetof(struct adsp_spsc_fifo, buf) == 0 && offsetof(struct adsp_spsc_fifo, cap_frames) == 8 &&
                   offsetof(struct adsp_spsc_fifo, chans) == 12 && offsetof(struct adsp_spsc_fifo, mask) == 16 &&
                   offsetof(struct adsp_spsc_fifo, wr_idx) == 128 && offsetof(struct adsp_spsc_fifo, rd_idx) == 256,
               "struct adsp_spsc_fifo ABI layout mismatch");

int adsp_fifo_init(struct adsp_spsc_fifo *f, float *backing, uint32_t cap_frames, uint32_t chans) {
  if (!f || adsp_s_fifo_init((uint8_t *)f, (int64_t)sizeof(*f), (int64_t)(uintptr_t)backing,
                             (int64_t)cap_frames, (int64_t)chans) != 0) return -1;
  __atomic_store_n(&f->wr_idx, 0u, __ATOMIC_RELAXED);
  __atomic_store_n(&f->rd_idx, 0u, __ATOMIC_RELAXED);
  return 0;
}
void adsp_fifo_reset(struct adsp_spsc_fifo *f) {
  if (!f) return;
  __atomic_store_n(&f->wr_idx, 0u, __ATOMIC_RELEASE);
  __atomic_store_n(&f->rd_idx, 0u, __ATOMIC_RELEASE);
}
uint32_t adsp_fifo_avail_read(const struct adsp_spsc_fifo *f) {
  if (!f) return 0u;
  uint32_t wr = __atomic_load_n(&f->wr_idx, __ATOMIC_ACQUIRE), rd = __atomic_load_n(&f->rd_idx, __ATOMIC_RELAXED);
  return wr - rd;
}
uint32_t adsp_fifo_avail_write(const struct adsp_spsc_fifo *f) {
  if (!f) return 0u;
  uint32_t wr = __atomic_load_n(&f->wr_idx, __ATOMIC_RELAXED), rd = __atomic_load_n(&f->rd_idx, __ATOMIC_ACQUIRE);
  uint32_t used = wr - rd;
  return (used >= f->cap_frames) ? 0u : (f->cap_frames - used);
}
uint32_t adsp_fifo_push(struct adsp_spsc_fifo *f, const float *src, uint32_t n_frames) {
  int64_t p[4];
  if (!f || !f->buf || !src || n_frames == 0u) return 0u;
  uint32_t wr = __atomic_load_n(&f->wr_idx, __ATOMIC_RELAXED), rd = __atomic_load_n(&f->rd_idx, __ATOMIC_ACQUIRE);
  if (!adsp_s_fifo_plan((const uint8_t *)f, (int64_t)sizeof(*f), (int64_t)wr, (int64_t)rd, (int64_t)n_frames, p)) return 0u;
  memcpy(f->buf + (size_t)p[1], src, (size_t)p[2] * sizeof(float));
  if (p[3] > 0) memcpy(f->buf, src + (size_t)p[2], (size_t)p[3] * sizeof(float));
  __atomic_store_n(&f->wr_idx, (uint32_t)((uint64_t)p[0] >> 32), __ATOMIC_RELEASE);
  return (uint32_t)(p[0] & 0xFFFFFFFFll);
}
uint32_t adsp_fifo_pop(struct adsp_spsc_fifo *f, float *dst, uint32_t n_frames) {
  int64_t p[4];
  if (!f || !f->buf || n_frames == 0u) return 0u;
  uint32_t wr = __atomic_load_n(&f->wr_idx, __ATOMIC_ACQUIRE), rd = __atomic_load_n(&f->rd_idx, __ATOMIC_RELAXED);
  if (!adsp_s_fifo_plan((const uint8_t *)f, (int64_t)sizeof(*f), (int64_t)wr, (int64_t)rd,
                        (int64_t)n_frames | (1ll << 32), p)) return 0u;
  if (dst) {
    memcpy(dst, f->buf + (size_t)p[1], (size_t)p[2] * sizeof(float));
    if (p[3] > 0) memcpy(dst + (size_t)p[2], f->buf, (size_t)p[3] * sizeof(float));
  }
  __atomic_store_n(&f->rd_idx, (uint32_t)((uint64_t)p[0] >> 32), __ATOMIC_RELEASE);
  return (uint32_t)(p[0] & 0xFFFFFFFFll);
}
