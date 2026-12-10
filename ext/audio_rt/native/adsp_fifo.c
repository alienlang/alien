/* ext/audio_rt/native/adsp_fifo.c -- Lock-free SPSC float32 audio ring FIFO implementation (section 8.5). */
#include "adsp_fifo.h"

#include <string.h>

int adsp_fifo_init(struct adsp_spsc_fifo *f, float *backing, uint32_t cap_frames, uint32_t chans) {
  if (!f || !backing || cap_frames < 2u || (cap_frames & (cap_frames - 1u)) != 0u ||
      chans == 0u || chans > 32u || (size_t)cap_frames > (SIZE_MAX / sizeof(float)) / (size_t)chans) {
    return -1;
  }
  f->buf = backing;
  f->cap_frames = cap_frames;
  f->chans = chans;
  f->mask = cap_frames - 1u;
  __atomic_store_n(&f->wr_idx, 0u, __ATOMIC_RELAXED);
  __atomic_store_n(&f->rd_idx, 0u, __ATOMIC_RELAXED);
  return 0;
}

void adsp_fifo_reset(struct adsp_spsc_fifo *f) {
  if (!f) return;
  __atomic_store_n(&f->wr_idx, 0u, __ATOMIC_RELAXED);
  __atomic_store_n(&f->rd_idx, 0u, __ATOMIC_RELAXED);
}

uint32_t adsp_fifo_avail_read(const struct adsp_spsc_fifo *f) {
  if (!f) return 0u;
  uint32_t wr = __atomic_load_n(&f->wr_idx, __ATOMIC_ACQUIRE);
  uint32_t rd = __atomic_load_n(&f->rd_idx, __ATOMIC_RELAXED);
  return wr - rd;
}

uint32_t adsp_fifo_avail_write(const struct adsp_spsc_fifo *f) {
  if (!f) return 0u;
  uint32_t wr = __atomic_load_n(&f->wr_idx, __ATOMIC_RELAXED);
  uint32_t rd = __atomic_load_n(&f->rd_idx, __ATOMIC_ACQUIRE);
  uint32_t used = wr - rd;
  return (used >= f->cap_frames) ? 0u : (f->cap_frames - used);
}

uint32_t adsp_fifo_push(struct adsp_spsc_fifo *f, const float *src, uint32_t n_frames) {
  if (!f || !f->buf || !src || n_frames == 0u) return 0u;
  uint32_t wr = __atomic_load_n(&f->wr_idx, __ATOMIC_RELAXED);
  uint32_t rd = __atomic_load_n(&f->rd_idx, __ATOMIC_ACQUIRE);
  uint32_t used = wr - rd;
  uint32_t free_fr = (used >= f->cap_frames) ? 0u : (f->cap_frames - used);
  uint32_t take = (n_frames < free_fr) ? n_frames : free_fr;
  if (take == 0u) return 0u;

  uint32_t start = wr & f->mask;
  uint32_t first = f->cap_frames - start;
  if (first > take) first = take;
  uint32_t ch = f->chans;
  memcpy(f->buf + (size_t)start * ch, src, (size_t)first * ch * sizeof(float));
  if (take > first) {
    memcpy(f->buf, src + (size_t)first * ch, (size_t)(take - first) * ch * sizeof(float));
  }
  __atomic_store_n(&f->wr_idx, wr + take, __ATOMIC_RELEASE);
  return take;
}

uint32_t adsp_fifo_pop(struct adsp_spsc_fifo *f, float *dst, uint32_t n_frames) {
  if (!f || !f->buf || n_frames == 0u) return 0u;
  uint32_t wr = __atomic_load_n(&f->wr_idx, __ATOMIC_ACQUIRE);
  uint32_t rd = __atomic_load_n(&f->rd_idx, __ATOMIC_RELAXED);
  uint32_t avail = wr - rd;
  uint32_t take = (n_frames < avail) ? n_frames : avail;
  if (take == 0u) return 0u;

  if (dst) {
    uint32_t start = rd & f->mask;
    uint32_t first = f->cap_frames - start;
    if (first > take) first = take;
    uint32_t ch = f->chans;
    memcpy(dst, f->buf + (size_t)start * ch, (size_t)first * ch * sizeof(float));
    if (take > first) {
      memcpy(dst + (size_t)first * ch, f->buf, (size_t)(take - first) * ch * sizeof(float));
    }
  }
  __atomic_store_n(&f->rd_idx, rd + take, __ATOMIC_RELEASE);
  return take;
}
