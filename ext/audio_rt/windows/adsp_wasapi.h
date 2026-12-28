/* ext/audio_rt/windows/adsp_wasapi.h -- Windows WASAPI event-driven shared/exclusive real-time audio shim
 * over portable COM vtable structs (docs/ALIEN-AUDIO-DSP-PHASE3-DESIGN.md section 4.4).
 *
 * Reuses single-use per-start `struct adsp_gate` (retired-list UAF-free lifecycle) and
 * `struct adsp_spsc_fifo` (duplex float32 buffering), emits section 8.5 `capture_validity = 0.0f`
 * markers on `AUDCLNT_BUFFERFLAGS_DATA_DISCONTINUITY`/`SILENT`, and slices into `<= _max_frames()`
 * chunks via `_process_interleaved`. Compiles cleanly in strict C11 on both Linux (mock COM harness)
 * and Windows (`_WIN32`).
 */
#ifndef ALIEN_AUDIO_RT_ADSP_WASAPI_H
#define ALIEN_AUDIO_RT_ADSP_WASAPI_H

#include <stddef.h>
#include <stdint.h>
#if defined(_WIN32) && defined(ADSP_WIN32_INLINE_LEAVES)
#include <string.h>
#endif

#include "../adsp_abi.h"
#include "../native/adsp_fifo.h"
#include "../native/adsp_gate.h"

#ifdef __cplusplus
extern "C" {
#endif

/* Windows WASAPI compatible share modes, buffer flags, and HRESULT status codes. */
#define ADSP_WASAPI_SHARE_SHARED    0u
#define ADSP_WASAPI_SHARE_EXCLUSIVE 1u

#define ADSP_WASAPI_FLAG_DATA_DISCONTINUITY (1u << 0) /* AUDCLNT_BUFFERFLAGS_DATA_DISCONTINUITY */
#define ADSP_WASAPI_FLAG_SILENT             (1u << 1) /* AUDCLNT_BUFFERFLAGS_SILENT */
#define ADSP_WASAPI_FLAG_TIMESTAMP_ERROR    (1u << 2) /* AUDCLNT_BUFFERFLAGS_TIMESTAMP_ERROR */

#define ADSP_WASAPI_S_OK            0
#define ADSP_WASAPI_S_EMPTY         1
#define ADSP_WASAPI_E_INVALIDARG    (-2147024809) /* 0x80070057 */
#define ADSP_WASAPI_E_FAIL          (-2147467259) /* 0x80004005 */

#define ADSP_WASAPI_MAX_CHANS       32u

/* Portable COM vtable mirror for Windows `IAudioClient`. */
struct adsp_wasapi_audio_client;
struct adsp_wasapi_audio_client_vtbl {
  int32_t (*get_buffer_size)(struct adsp_wasapi_audio_client *self, uint32_t *out_frames);
  int32_t (*get_current_padding)(struct adsp_wasapi_audio_client *self, uint32_t *out_padding);
  int32_t (*start)(struct adsp_wasapi_audio_client *self);
  int32_t (*stop)(struct adsp_wasapi_audio_client *self);
  int32_t (*reset)(struct adsp_wasapi_audio_client *self);
};
struct adsp_wasapi_audio_client {
  const struct adsp_wasapi_audio_client_vtbl *lpVtbl;
};

/* Portable COM vtable mirror for Windows `IAudioRenderClient`. */
struct adsp_wasapi_render_client;
struct adsp_wasapi_render_client_vtbl {
  int32_t (*get_buffer)(struct adsp_wasapi_render_client *self, uint32_t num_frames, uint8_t **out_data);
  int32_t (*release_buffer)(struct adsp_wasapi_render_client *self, uint32_t num_frames_written, uint32_t flags);
};
struct adsp_wasapi_render_client {
  const struct adsp_wasapi_render_client_vtbl *lpVtbl;
};

/* Portable COM vtable mirror for Windows `IAudioCaptureClient`. */
struct adsp_wasapi_capture_client;
struct adsp_wasapi_capture_client_vtbl {
  int32_t (*get_next_packet_size)(struct adsp_wasapi_capture_client *self, uint32_t *out_frames);
  int32_t (*get_buffer)(struct adsp_wasapi_capture_client *self, uint8_t **out_data,
                        uint32_t *out_frames, uint32_t *out_flags,
                        uint64_t *out_dev_pos, uint64_t *out_qpc_pos);
  int32_t (*release_buffer)(struct adsp_wasapi_capture_client *self, uint32_t num_frames_read);
};
struct adsp_wasapi_capture_client {
  const struct adsp_wasapi_capture_client_vtbl *lpVtbl;
};

/* Per-start WASAPI active context (retired-list UAF-free `adsp_gate` lifecycle). */
struct adsp_wasapi_active_ctx {
  struct adsp_gate gate;
  void *slab;
  uint32_t slab_bytes;
  int slab_mlocked;

  uint32_t sample_rate;
  uint32_t share_mode;
  uint32_t max_frames;
  uint32_t channels_in;
  uint32_t channels_out;
  uint32_t has_validity_ch;
  uint32_t buffer_frames;

  /* SPSC duplex float32 FIFO for interleaved capture frames (plus optional validity flag channel). */
  struct adsp_spsc_fifo cap_fifo;
  float *cap_fifo_mem;

  /* Preallocated chunk scratch for interleaved kernel I/O (`max_frames * channels`). */
  float *in_chunk_buf;
  float *out_chunk_buf;
  float *cap_pack_buf; /* Scratch for packing capture samples + section 8.5 validity channel into FIFO. */

  /* Observable diagnostic counters for the last pumped period. */
  uint32_t last_discontinuity_frames;
  uint32_t last_clean_frames;

  struct adsp_wasapi_active_ctx *retired_next;
};

/* WASAPI stream host manager wrapping COM client pointers + kernel vtable + retired contexts. */
struct adsp_wasapi_shim {
  struct adsp_kernel_vtable vt;
  struct adsp_wasapi_audio_client *render_client_ctl;
  struct adsp_wasapi_render_client *render_client;
  struct adsp_wasapi_audio_client *capture_client_ctl;   /* Optional (NULL for render-only). */
  struct adsp_wasapi_capture_client *capture_client;     /* Optional (NULL for render-only). */
  uint32_t share_mode;
  uint32_t has_validity_ch;
  uint64_t quiesce_timeout_ns;

  struct adsp_shim_stats stats;
  struct adsp_wasapi_active_ctx *active_ctx;
  struct adsp_wasapi_active_ctx *retired_list;
};

/* Initialize a WASAPI shim over COM render/capture clients. Returns 1 on success, 0 on error. */
int adsp_wasapi_init(struct adsp_wasapi_shim *sh,
                     const struct adsp_kernel_vtable *vt,
                     struct adsp_wasapi_audio_client *render_ctl,
                     struct adsp_wasapi_render_client *render_cli,
                     struct adsp_wasapi_audio_client *capture_ctl,
                     struct adsp_wasapi_capture_client *capture_cli,
                     uint32_t share_mode,
                     uint32_t has_validity_ch,
                     uint64_t quiesce_timeout_ns);

/* Start (or restart) WASAPI stream with fresh `adsp_wasapi_active_ctx`, aligned slab, and SPSC FIFO. */
int adsp_wasapi_start(struct adsp_wasapi_shim *sh, uint32_t sample_rate);

/* Stop WASAPI stream quiescently via `adsp_gate_close_and_wait`, retiring the active context safely. */
int adsp_wasapi_stop(struct adsp_wasapi_shim *sh);

/* Destroy WASAPI shim and free all retired context structs (call only after pump thread joins). */
void adsp_wasapi_destroy(struct adsp_wasapi_shim *sh);

/* Real-time event-driven pump step: drains available capture packets into `cap_fifo` (flagging
 * `AUDCLNT_BUFFERFLAGS_DATA_DISCONTINUITY`/`SILENT` with section 8.5 `capture_validity = 0.0f`),
 * acquires available render buffer, slices into `<= _max_frames()` chunks via `_process_interleaved`,
 * and releases render buffer. Zero allocations, zero locks. Returns `ADSP_WASAPI_S_OK` or negative error. */
int32_t adsp_wasapi_pump_once(struct adsp_wasapi_shim *sh);

#if defined(_WIN32) && defined(ADSP_WIN32_INLINE_LEAVES)
/* C copies of the adsp_wasapi_leaf_s.als leaves; see adsp_gate.h for why Windows needs them. */
#define ADSP_W32_CTX struct adsp_wasapi_active_ctx *x = (struct adsp_wasapi_active_ctx *)(uintptr_t)c; (void)cl
#define ADSP_W32_SHIM struct adsp_wasapi_shim *sh = (struct adsp_wasapi_shim *)(uintptr_t)s; (void)sl
static inline int64_t adsp_s_wasapi_init_ok(const uint8_t *s, int64_t sl, int64_t ci, int64_t co) {
  ADSP_W32_SHIM;
  const struct adsp_wasapi_audio_client *rc = sh->render_client_ctl, *cc = sh->capture_client_ctl;
  const struct adsp_wasapi_render_client *rr = sh->render_client;
  const struct adsp_wasapi_capture_client *cr = sh->capture_client;
  if (!rc || !rc->lpVtbl || !rc->lpVtbl->get_buffer_size || !rr || !rr->lpVtbl || !rr->lpVtbl->get_buffer ||
      !rr->lpVtbl->release_buffer || sh->share_mode > 1u || (sh->share_mode == 0u && !rc->lpVtbl->get_current_padding)) return 0;
  if ((cc && !cc->lpVtbl) || (cr && (!cc || !cr->lpVtbl || !cr->lpVtbl->get_next_packet_size || !cr->lpVtbl->get_buffer ||
      !cr->lpVtbl->release_buffer))) return 0;
  return ci >= 0 && ci <= 32 && co > 0 && co <= 32 && (!sh->has_validity_ch || ci > 0);
}
static inline int64_t adsp_s_wasapi_fifo_cap(int64_t bf) {
  int64_t cap = 256;
  if (bf <= 0 || bf > 16384) return 0;
  while (cap < bf * 4) cap *= 2;
  return cap;
}
static inline void adsp_w32_wasapi_lose(struct adsp_wasapi_shim *sh, struct adsp_wasapi_active_ctx *x, int64_t n) {
  adsp_stat_inc(&sh->stats.ts_discontinuities);
  adsp_stat_add(&sh->stats.gap_frames_marked, (uint64_t)n);
  x->last_discontinuity_frames += (uint32_t)n;
}
static inline int64_t adsp_s_wasapi_admit(uint8_t *s, int64_t sl, uint8_t *c, int64_t cl) {
  ADSP_W32_SHIM; ADSP_W32_CTX;
  int gap = 0;
  if (!x || !adsp_gate_is_ready(&x->gate)) { adsp_stat_inc(&sh->stats.callbacks_rejected_unready); return -1; }
  enum adsp_gate_decision d = adsp_gate_try_enter(&x->gate, &gap);
  adsp_stat_inc(d == ADSP_GATE_ADMITTED ? &sh->stats.callbacks_admitted :
                d == ADSP_GATE_CLOSED ? &sh->stats.callbacks_rejected_closed : &sh->stats.callbacks_rejected_held);
  if (d != ADSP_GATE_ADMITTED) return -1;
  x->last_discontinuity_frames = x->last_clean_frames = 0u;
  return gap;
}
static inline int64_t adsp_s_wasapi_packet(uint8_t *s, int64_t sl, uint8_t *c, int64_t cl, int64_t got, int64_t flags) {
  ADSP_W32_SHIM; ADSP_W32_CTX;
  if (flags & 7) adsp_w32_wasapi_lose(sh, x, got);
  else x->last_clean_frames += (uint32_t)got;
  return 0;
}
static inline int64_t adsp_s_wasapi_pack(const uint8_t *c, int64_t cl, uint8_t *dst, int64_t dl, const uint8_t *raw, int64_t rl, int64_t flags, int64_t span) {
  ADSP_W32_CTX;
  size_t row = x->channels_in * 4u, audio = row - (x->has_validity_ch ? 4u : 0u);
  int64_t off = span & 0xFFFFFFFFll, n = (int64_t)((uint64_t)span >> 32);
  float valid = (flags & 7) ? 0.0f : 1.0f;
  if (row == 0u || row > 128u || n <= 0 || n > 16384 || off > 1073741823 || dl < n * (int64_t)row) return 0;
  int silent = (flags & 2) != 0 || rl < (off + n) * (int64_t)audio;
  if (silent) valid = 0.0f;
  for (int64_t f = 0; f < n; ++f, dst += row) {
    if (silent) memset(dst, 0, audio);
    else memcpy(dst, raw + (size_t)(off + f) * audio, audio);
    if (audio < row) memcpy(dst + audio, &valid, 4);
  }
  return n;
}
static inline int64_t adsp_s_wasapi_pushed(uint8_t *s, int64_t sl, uint8_t *c, int64_t cl, int64_t asked, int64_t pushed) {
  ADSP_W32_SHIM; ADSP_W32_CTX;
  if (pushed < asked) { adsp_gate_mark_gap(&x->gate); adsp_w32_wasapi_lose(sh, x, asked - pushed); }
  return 0;
}
static inline int64_t adsp_s_wasapi_fixup(uint8_t *s, int64_t sl, const uint8_t *c, int64_t cl, uint8_t *in, int64_t il, int64_t popped, int64_t chunk, int64_t gap) {
  ADSP_W32_SHIM; ADSP_W32_CTX;
  int64_t row = x->channels_in * 4ll, marked = chunk - popped;
  if (row <= 0 || row > 128 || popped < 0 || marked < 0 || chunk > 16384 || il < chunk * row) return 0;
  memset(in + popped * row, 0, (size_t)(marked * row));
  if (!x->has_validity_ch) return 0;
  if (gap && popped > 0) { memset(in + row - 4, 0, 4); marked++; }
  if (marked) adsp_stat_add(&sh->stats.gap_frames_marked, (uint64_t)marked);
  return marked;
}
static inline int64_t adsp_s_wasapi_finish(uint8_t *s, int64_t sl, uint8_t *c, int64_t cl, int64_t status, int64_t frames, int64_t gap) {
  ADSP_W32_SHIM; ADSP_W32_CTX;
  if (status == 0) adsp_stat_add(&sh->stats.frames_rendered, (uint64_t)frames);
  if (status < 0 || (status > 0 && gap)) adsp_gate_mark_gap(&x->gate);
  adsp_gate_exit(&x->gate);
  return status;
}
#endif /* _WIN32 && ADSP_WIN32_INLINE_LEAVES */

#ifdef __cplusplus
}
#endif

#endif /* ALIEN_AUDIO_RT_ADSP_WASAPI_H */
