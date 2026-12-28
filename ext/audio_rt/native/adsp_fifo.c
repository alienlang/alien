/* ext/audio_rt/native/adsp_fifo.c -- Thin C11 wrapper; Typed Alien-S plans the SPSC ring and its
 * occupancy, while samples stay ordinary memcpy here so ThreadSanitizer instruments them. */
#if defined(_WIN32) && !defined(ADSP_USE_WIN64_COFF_OBJ)
#define ADSP_WIN32_INLINE_LEAVES 1 /* This shim's own leaves; a COFF object would replace them. */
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

#define FIFO_OFF(field, off) (offsetof(struct adsp_spsc_fifo, field) == (off))
#define FIFO_SLICE (uint8_t *)f, sizeof(*f)
_Static_assert(sizeof(struct adsp_spsc_fifo) == 384 && _Alignof(struct adsp_spsc_fifo) == 128 &&
  FIFO_OFF(buf, 0) && FIFO_OFF(cap_frames, 8) && FIFO_OFF(chans, 12) && FIFO_OFF(mask, 16) &&
  FIFO_OFF(wr_idx, 128) && FIFO_OFF(rd_idx, 256),
               "struct adsp_spsc_fifo ABI layout mismatch");

int adsp_fifo_init(struct adsp_spsc_fifo *f, float *backing, uint32_t cap_frames, uint32_t chans) {
  if (!f || adsp_s_fifo_init(FIFO_SLICE, (int64_t)(uintptr_t)backing, cap_frames, chans) != 0) return -1;
  adsp_s_core_fifo_clear(FIFO_SLICE, 0);
  return 0;
}
void adsp_fifo_reset(struct adsp_spsc_fifo *f) { if (f) adsp_s_core_fifo_clear(FIFO_SLICE, 1); }
uint32_t adsp_fifo_avail_read(const struct adsp_spsc_fifo *f) { return f ? (uint32_t)adsp_s_core_fifo_avail(FIFO_SLICE, 0) : 0u; }
uint32_t adsp_fifo_avail_write(const struct adsp_spsc_fifo *f) { return f ? (uint32_t)adsp_s_core_fifo_avail(FIFO_SLICE, 1) : 0u; }
/* Push/pop share this; inlining keeps their memory orders constant. */
static inline uint32_t adsp_fifo_xfer(struct adsp_spsc_fifo *f, float *ext, uint32_t n_frames, int is_pop) {
  int64_t p[4];
  if (!f || !f->buf || n_frames == 0u || (!is_pop && !ext)) return 0u;
  uint32_t wr = __atomic_load_n(&f->wr_idx, is_pop ? __ATOMIC_ACQUIRE : __ATOMIC_RELAXED);
  uint32_t rd = __atomic_load_n(&f->rd_idx, is_pop ? __ATOMIC_RELAXED : __ATOMIC_ACQUIRE);
  if (!adsp_s_fifo_plan(FIFO_SLICE, wr, rd, n_frames | ((int64_t)is_pop << 32), p)) return 0u;
  if (ext) {
    float *dst = is_pop ? ext : f->buf;
    const float *src = is_pop ? f->buf : ext;
    memcpy(dst + (is_pop ? 0 : (size_t)p[1]), src + (is_pop ? (size_t)p[1] : 0), (size_t)p[2] * sizeof(float));
    if (p[3] > 0) memcpy(dst + (is_pop ? (size_t)p[2] : 0), src + (is_pop ? 0 : (size_t)p[2]), (size_t)p[3] * sizeof(float));
  }
  if (is_pop) __atomic_store_n(&f->rd_idx, (uint32_t)((uint64_t)p[0] >> 32), __ATOMIC_RELEASE);
  else __atomic_store_n(&f->wr_idx, (uint32_t)((uint64_t)p[0] >> 32), __ATOMIC_RELEASE);
  return (uint32_t)(p[0] & 0xFFFFFFFFll);
}
uint32_t adsp_fifo_push(struct adsp_spsc_fifo *f, const float *src, uint32_t n_frames) { return adsp_fifo_xfer(f, (float *)(const void *)src, n_frames, 0); }
uint32_t adsp_fifo_pop(struct adsp_spsc_fifo *f, float *dst, uint32_t n_frames) { return adsp_fifo_xfer(f, dst, n_frames, 1); }
