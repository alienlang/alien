/* C memcpy keeps sample accesses visible to ASan and TSan. */
#if defined(_WIN32) && !defined(ADSP_USE_WIN64_COFF_OBJ)
#define ADSP_WIN32_INLINE_LEAVES 1
#endif
#include "adsp_fifo.h"
#if !defined(_WIN32) || defined(ADSP_USE_WIN64_COFF_OBJ)
#include <adsp_native_leaf_s.h>
#include <adsp_native_core_leaf_s.h>
#endif
#if defined(__BYTE_ORDER__) && defined(__ORDER_LITTLE_ENDIAN__) && __BYTE_ORDER__ != __ORDER_LITTLE_ENDIAN__
#error "adsp_fifo requires a little-endian target"
#endif
#include <string.h>
#define FIFO_OFF(f, n) (offsetof(struct adsp_spsc_fifo, f) == (n))
_Static_assert(sizeof(struct adsp_spsc_fifo) == 384 && _Alignof(struct adsp_spsc_fifo) == 128 &&
  FIFO_OFF(buf, 0) && FIFO_OFF(cap_frames, 8) && FIFO_OFF(chans, 12) &&
  FIFO_OFF(mask, 16) && FIFO_OFF(wr_idx, 128) && FIFO_OFF(rd_idx, 256), "FIFO ABI mismatch");
#define FIFO_SLICE (uint8_t *)f, sizeof(*f)
int adsp_fifo_init(struct adsp_spsc_fifo *f, float *backing, uint32_t cap_frames, uint32_t chans) {
  if (!f || adsp_s_fifo_init(FIFO_SLICE, (int64_t)(uintptr_t)backing, cap_frames, chans) != 0) return -1;
  adsp_s_core_fifo_clear(FIFO_SLICE, 0);
  return 0;
}
void adsp_fifo_reset(struct adsp_spsc_fifo *f) { if (f) adsp_s_core_fifo_clear(FIFO_SLICE, 1); }
uint32_t adsp_fifo_avail_read(const struct adsp_spsc_fifo *f) { return f ? (uint32_t)adsp_s_core_fifo_avail(FIFO_SLICE, 0) : 0u; }
uint32_t adsp_fifo_avail_write(const struct adsp_spsc_fifo *f) { return f ? (uint32_t)adsp_s_core_fifo_avail(FIFO_SLICE, 1) : 0u; }
static inline uint32_t adsp_fifo_xfer(struct adsp_spsc_fifo *f, float *ext, uint32_t n_frames, int is_pop) {
  int64_t plan[4];
#if defined(_WIN32) && !defined(ADSP_USE_WIN64_COFF_OBJ)
  if (!f || !f->buf || !n_frames || (!is_pop && !ext)) return 0;
  uint32_t wr = __atomic_load_n(&f->wr_idx, is_pop ? __ATOMIC_ACQUIRE : __ATOMIC_RELAXED);
  uint32_t rd = __atomic_load_n(&f->rd_idx, is_pop ? __ATOMIC_RELAXED : __ATOMIC_ACQUIRE);
  if (!adsp_s_fifo_plan(FIFO_SLICE, wr, rd, n_frames | ((int64_t)is_pop << 32), plan)) return 0;
  uint64_t transfer = (uint64_t)plan[0];
#else
  uint64_t transfer = (uint64_t)adsp_s_core_fifo_plan(FIFO_SLICE, ext, n_frames, is_pop, plan + 1);
  if (!transfer) return 0;
#endif
  uint32_t *owner = is_pop ? &f->rd_idx : &f->wr_idx;
  if (ext) {
    size_t off = plan[1], len0 = plan[2], len1 = plan[3];
    float *ring = f->buf;
    memcpy(is_pop ? ext : ring + off, is_pop ? ring + off : ext, len0 * sizeof(float));
    if (len1) memcpy(is_pop ? ext + len0 : ring, is_pop ? ring : ext + len0, len1 * sizeof(float));
  }
#if defined(_WIN32) && !defined(ADSP_USE_WIN64_COFF_OBJ)
  __atomic_store_n(owner, (uint32_t)(transfer >> 32), __ATOMIC_RELEASE);
#else
  adsp_s_core_fifo_commit(owner, (uint32_t)(transfer >> 32));
#endif
  return (uint32_t)transfer;
}
uint32_t adsp_fifo_push(struct adsp_spsc_fifo *f, const float *src, uint32_t n_frames) { return adsp_fifo_xfer(f, (float *)(const void *)src, n_frames, 0); }
uint32_t adsp_fifo_pop(struct adsp_spsc_fifo *f, float *dst, uint32_t n_frames) { return adsp_fifo_xfer(f, dst, n_frames, 1); }
