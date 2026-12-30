/* ext/audio_rt/native/adsp_fifo.h -- Lock-free SPSC float32 audio ring FIFO for section 8.5 full-duplex
 * far-end, send, and Android capture buffering. Zero allocation after init, zero locks, Typed Alien-S leaves.
 */
#ifndef ALIEN_AUDIO_RT_ADSP_FIFO_H
#define ALIEN_AUDIO_RT_ADSP_FIFO_H

#include <stddef.h>
#include <stdint.h>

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

#define ADSP_FIFO_OFF(f, n) (offsetof(struct adsp_spsc_fifo, f) == (n))
#ifdef __cplusplus
#define ADSP_FIFO_ALIGNOF(T) alignof(T)
#define ADSP_FIFO_ASSERT(cond, msg) static_assert(cond, msg)
#else
#define ADSP_FIFO_ALIGNOF(T) _Alignof(T)
#define ADSP_FIFO_ASSERT(cond, msg) _Static_assert(cond, msg)
#endif
ADSP_FIFO_ASSERT(sizeof(struct adsp_spsc_fifo) == 384 && ADSP_FIFO_ALIGNOF(struct adsp_spsc_fifo) == 128 &&
  ADSP_FIFO_OFF(buf, 0) && ADSP_FIFO_OFF(cap_frames, 8) && ADSP_FIFO_OFF(chans, 12) &&
  ADSP_FIFO_OFF(mask, 16) && ADSP_FIFO_OFF(wr_idx, 128) && ADSP_FIFO_OFF(rd_idx, 256), "FIFO ABI mismatch");
#undef ADSP_FIFO_ASSERT
#undef ADSP_FIFO_ALIGNOF
#undef ADSP_FIFO_OFF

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

#ifdef __cplusplus
}
#endif

#endif /* ALIEN_AUDIO_RT_ADSP_FIFO_H */
