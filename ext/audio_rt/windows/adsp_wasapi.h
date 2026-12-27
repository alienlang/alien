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
/* Inline copies of the Typed Alien-S WASAPI leaves; see adsp_gate.h for why Windows needs them. */
static inline int64_t adsp_s_plg_wasapi_init_ok(int64_t sm, int64_t hv, int64_t ci, int64_t co, int64_t pf) {
  if ((pf & 1) == 0 || (sm != 0 && sm != 1) || (sm == 0 && (pf & 2) == 0) || (pf & 4) == 0) return 0;
  if (((pf & 8) != 0 && (pf & 16) == 0) || ci < 0 || ci > 32 || co <= 0 || co > 32 || (hv != 0 && ci == 0)) return 0;
  return 1;
}
static inline int64_t adsp_s_plg_wasapi_fifo_cap(int64_t bf) {
  if (bf <= 0 || bf > 16384) return 0;
  uint64_t v = ((uint64_t)bf << 2) - 1ull;
  v |= v >> 1; v |= v >> 2; v |= v >> 4; v |= v >> 8; v |= v >> 16;
  uint64_t p = v + 1ull;
  return (int64_t)(p < 256ull ? 256ull : p);
}
static inline int64_t adsp_s_plg_wasapi_avail(int64_t sm, int64_t bf, int64_t pad) {
  if (sm == 0) return ((uint64_t)pad < (uint64_t)bf) ? (bf - pad) : 0;
  return bf;
}
static inline int64_t adsp_s_plg_wasapi_pack_cap(uint8_t *dst, int64_t dl, const uint8_t *raw, int64_t rl, int64_t meta, int64_t oc) {
  int64_t flags = meta & 255, ci = (meta >> 8) & 255, hv = (meta >> 16) & 1, rnull = (meta >> 17) & 1;
  int64_t off = (int64_t)((uint64_t)oc & 0xFFFFFFFFull), chunk = (int64_t)(((uint64_t)oc >> 32) & 0xFFFFFFFFull);
  int64_t aci = hv ? (ci - 1) : ci;
  if (ci <= 0 || ci > 32 || aci < 0 || chunk <= 0 || chunk > 16384 || off > 1073741823 || !dst || dl < ((chunk * ci) << 2))
    return -1;
  int64_t need_raw = ((off + chunk) * aci) << 2;
  int64_t raw_short = (aci > 0 && (rnull != 0 || !raw || rl < need_raw)) ? 1 : 0;
  int64_t is_sil = ((flags & 2) != 0 || rnull != 0 || raw_short != 0) ? 1 : 0;
  int64_t is_disc = (is_sil != 0 || (flags & 5) != 0) ? 1 : 0;
  uint32_t vmark = is_disc ? 0u : 0x3F800000u;
  for (int64_t f = 0; f < chunk; ++f) {
    size_t doff = (size_t)((f * ci) << 2), soff = (size_t)(((off + f) * aci) << 2);
    for (int64_t c = 0; c < aci; ++c) {
      size_t co = (size_t)(c << 2);
      uint32_t sv = (!is_sil) ? adsp_plg_w32_ru32(raw, soff + co) : 0u;
      adsp_plg_w32_wu32(dst, doff + co, sv);
    }
    if (hv) adsp_plg_w32_wu32(dst, doff + (size_t)((ci - 1) << 2), vmark);
  }
  return is_disc;
}
static inline int64_t adsp_s_plg_wasapi_chunk_fixup(uint8_t *in_b, int64_t il, int64_t cf, int64_t popped, int64_t chunk) {
  int64_t ci = cf & 255, hv = (cf >> 8) & 1, g0 = (cf >> 9) & 1, mk = 0;
  if (ci <= 0 || ci > 32 || popped < 0 || chunk < popped || chunk > 16384 || il < ((chunk * ci) << 2)) return 0;
  if (popped < chunk) {
    memset(in_b + (size_t)((popped * ci) << 2), 0, (size_t)(((chunk - popped) * ci) << 2));
    if (hv) mk += (chunk - popped);
  }
  if (g0 && hv && popped > 0) { adsp_plg_w32_wu32(in_b, (size_t)((ci - 1) << 2), 0u); mk += 1; }
  return mk;
}
#endif /* _WIN32 && ADSP_WIN32_INLINE_LEAVES */

#ifdef __cplusplus
}
#endif

#endif /* ALIEN_AUDIO_RT_ADSP_WASAPI_H */
