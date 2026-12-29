#ifndef ALIEN_AUDIO_RT_ADSP_WASAPI_H
#define ALIEN_AUDIO_RT_ADSP_WASAPI_H

#include <stddef.h>
#include <stdint.h>
#include <string.h>

#include "../adsp_abi.h"
#include "../native/adsp_fifo.h"
#include "../native/adsp_gate.h"

#ifdef __cplusplus
extern "C" {
#endif

#define ADSP_WASAPI_SHARE_SHARED    0u
#define ADSP_WASAPI_SHARE_EXCLUSIVE 1u
#define ADSP_WASAPI_FLAG_DATA_DISCONTINUITY (1u << 0) /* AUDCLNT_BUFFERFLAGS */
#define ADSP_WASAPI_FLAG_SILENT             (1u << 1)
#define ADSP_WASAPI_FLAG_TIMESTAMP_ERROR    (1u << 2)

#define ADSP_WASAPI_S_OK            0
#define ADSP_WASAPI_S_EMPTY         1
#define ADSP_WASAPI_E_INVALIDARG    (-2147024809) /* 0x80070057 */
#define ADSP_WASAPI_E_FAIL          (-2147467259) /* 0x80004005 */
#define ADSP_WASAPI_MAX_CHANS       32u

struct adsp_wasapi_audio_client { const struct adsp_wasapi_audio_client_vtbl *lpVtbl; };
struct adsp_wasapi_audio_client_vtbl {
  int32_t (*get_buffer_size)(struct adsp_wasapi_audio_client *self, uint32_t *out_frames);
  int32_t (*get_current_padding)(struct adsp_wasapi_audio_client *self, uint32_t *out_padding);
  int32_t (*start)(struct adsp_wasapi_audio_client *self);
  int32_t (*stop)(struct adsp_wasapi_audio_client *self);
  int32_t (*reset)(struct adsp_wasapi_audio_client *self);
};
struct adsp_wasapi_render_client { const struct adsp_wasapi_render_client_vtbl *lpVtbl; };
struct adsp_wasapi_render_client_vtbl {
  int32_t (*get_buffer)(struct adsp_wasapi_render_client *self, uint32_t num_frames, uint8_t **out_data);
  int32_t (*release_buffer)(struct adsp_wasapi_render_client *self, uint32_t frames, uint32_t flags);
};
struct adsp_wasapi_capture_client { const struct adsp_wasapi_capture_client_vtbl *lpVtbl; };
struct adsp_wasapi_capture_client_vtbl {
  int32_t (*get_next_packet_size)(struct adsp_wasapi_capture_client *self, uint32_t *out_frames);
  int32_t (*get_buffer)(struct adsp_wasapi_capture_client *self, uint8_t **out_data,
                        uint32_t *out_frames, uint32_t *out_flags,
                        uint64_t *out_dev_pos, uint64_t *out_qpc_pos);
  int32_t (*release_buffer)(struct adsp_wasapi_capture_client *self, uint32_t num_frames_read);
};

struct adsp_wasapi_active_ctx {
  struct adsp_gate gate;
  void *slab;
  uint32_t slab_bytes;
  int slab_mlocked;
  uint32_t sample_rate, share_mode, max_frames;
  uint32_t channels_in, channels_out, has_validity_ch, buffer_frames;

  /* Interleaved capture FIFO, including any validity channel. */
  struct adsp_spsc_fifo cap_fifo;
  float *cap_fifo_mem;

  float *in_chunk_buf, *out_chunk_buf, *cap_pack_buf;

  uint32_t last_discontinuity_frames, last_clean_frames;

  struct adsp_wasapi_active_ctx *retired_next;
};

struct adsp_wasapi_shim {
  struct adsp_kernel_vtable vt;
  struct adsp_wasapi_audio_client *render_client_ctl;
  struct adsp_wasapi_render_client *render_client;
  struct adsp_wasapi_audio_client *capture_client_ctl; /* Optional for render-only. */
  struct adsp_wasapi_capture_client *capture_client;
  uint32_t share_mode, has_validity_ch;
  uint64_t quiesce_timeout_ns;
  struct adsp_shim_stats stats;
  struct adsp_wasapi_active_ctx *active_ctx, *retired_list;
};

/* Init, start, and stop return 1 on success and 0 on error. */
int adsp_wasapi_init(struct adsp_wasapi_shim *sh, const struct adsp_kernel_vtable *vt,
    struct adsp_wasapi_audio_client *render_ctl, struct adsp_wasapi_render_client *render_cli,
    struct adsp_wasapi_audio_client *capture_ctl, struct adsp_wasapi_capture_client *capture_cli,
    uint32_t share_mode, uint32_t has_validity_ch, uint64_t quiesce_timeout_ns);
int adsp_wasapi_start(struct adsp_wasapi_shim *sh, uint32_t sample_rate);
int adsp_wasapi_stop(struct adsp_wasapi_shim *sh);

/* Keep the shim and COM clients alive until the pump joins and final destroy reaps all contexts. */
void adsp_wasapi_destroy(struct adsp_wasapi_shim *sh);

/* Pump without allocation or locks. Returns S_OK, S_EMPTY when full, or a negative error. */
int32_t adsp_wasapi_pump_once(struct adsp_wasapi_shim *sh);

#if defined(_WIN32) && defined(ADSP_WIN32_INLINE_LEAVES)
static inline int64_t adsp_s_wasapi_init_ok(struct adsp_wasapi_shim *sh, int64_t ci, int64_t co) {
  const struct adsp_wasapi_audio_client *rc = sh->render_client_ctl, *cc = sh->capture_client_ctl;
  const struct adsp_wasapi_render_client *rr = sh->render_client;
  const struct adsp_wasapi_capture_client *cr = sh->capture_client;
  if (!rc || !rc->lpVtbl || !rc->lpVtbl->get_buffer_size || !rr || !rr->lpVtbl || !rr->lpVtbl->get_buffer ||
      !rr->lpVtbl->release_buffer || sh->share_mode > 1u ||
      (sh->share_mode == 0u && !rc->lpVtbl->get_current_padding)) return 0;
  if ((cc && !cc->lpVtbl) || (cr && (!cc || !cr->lpVtbl || !cr->lpVtbl->get_next_packet_size ||
      !cr->lpVtbl->get_buffer || !cr->lpVtbl->release_buffer))) return 0;
  if (!(ci >= 0 && ci <= 32 && co > 0 && co <= 32 && (!sh->has_validity_ch || ci > 0))) return 0;
  sh->has_validity_ch = !!sh->has_validity_ch;
  if (!sh->quiesce_timeout_ns) sh->quiesce_timeout_ns = 500000000ull;
  return 1;
}
static inline int64_t adsp_s_wasapi_buffers(struct adsp_wasapi_active_ctx *x) {
  uint32_t ci = x->channels_in, co = x->channels_out, mf = x->max_frames, cap = 256u;
  if (x->buffer_frames - 1u > 16383u || mf - 1u > 4095u || co - 1u > 31u || ci > 32u) return 0;
  while (cap < x->buffer_frames * 4u) cap *= 2u;
  uint32_t out = (mf * co + 31u) & ~31u, in = (mf * ci + 31u) & ~31u;
  if (x->out_chunk_buf && ci) {
    x->in_chunk_buf = x->out_chunk_buf + out;
    x->cap_pack_buf = x->in_chunk_buf + in;
    x->cap_fifo_mem = x->cap_fifo.buf = x->cap_pack_buf + in;
    x->cap_fifo.cap_frames = cap; x->cap_fifo.chans = ci; x->cap_fifo.mask = cap - 1u;
  }
  return (out + 2ll * in + cap * ci) * 4;
}
static inline int64_t adsp_s_wasapi_setup(const struct adsp_wasapi_shim *sh, struct adsp_wasapi_active_ctx *x,
    uint32_t rate, uint32_t frames, uint32_t bytes, uint32_t mf, uint32_t ci, uint32_t co) {
  x->sample_rate = rate; x->buffer_frames = frames; x->slab_bytes = bytes; x->max_frames = mf;
  x->channels_in = ci; x->channels_out = co;
  x->share_mode = sh->share_mode; x->has_validity_ch = sh->has_validity_ch;
  return adsp_s_wasapi_buffers(x);
}
#define adsp_s_wasapi_acquire(sh) __atomic_load_n(&(sh)->active_ctx, __ATOMIC_ACQUIRE)
#define adsp_s_wasapi_publish(sh, x) __atomic_store_n(&(sh)->active_ctx, (x), __ATOMIC_RELEASE)
#define adsp_s_wasapi_detach(sh) __atomic_exchange_n(&(sh)->active_ctx, NULL, __ATOMIC_ACQ_REL)
static inline void adsp_s_wasapi_retire(struct adsp_wasapi_shim *sh, struct adsp_wasapi_active_ctx *x) {
  x->retired_next = sh->retired_list;
  sh->retired_list = x;
}
static inline uint32_t adsp_s_wasapi_available(const struct adsp_wasapi_active_ctx *x, uint32_t pad) {
  return pad < x->buffer_frames ? x->buffer_frames - pad : 0u;
}
static inline uint32_t adsp_s_wasapi_chunk(const struct adsp_wasapi_active_ctx *x, uint32_t remaining) {
  return remaining < x->max_frames ? remaining : x->max_frames;
}
static inline int64_t adsp_s_wasapi_admit(struct adsp_wasapi_shim *sh, struct adsp_wasapi_active_ctx *x) {
  int gap = 0;
  if (!x || !adsp_gate_is_ready(&x->gate)) {
    adsp_stat_inc(&sh->stats.callbacks_rejected_unready);
    return -1;
  }
  enum adsp_gate_decision d = adsp_gate_try_enter(&x->gate, &gap);
  adsp_stat_inc(d == ADSP_GATE_ADMITTED ? &sh->stats.callbacks_admitted :
                d == ADSP_GATE_CLOSED ? &sh->stats.callbacks_rejected_closed :
                                        &sh->stats.callbacks_rejected_held);
  if (d != ADSP_GATE_ADMITTED) return -1;
  x->last_discontinuity_frames = x->last_clean_frames = 0u;
  return gap;
}
static inline void adsp_s_wasapi_tally(struct adsp_wasapi_shim *sh, struct adsp_wasapi_active_ctx *x,
                                          int64_t n, int64_t flags) {
  if (flags == 0) { x->last_clean_frames += (uint32_t)n; return; }
  if (flags == 8) adsp_gate_mark_gap(&x->gate);
  adsp_stat_inc(&sh->stats.ts_discontinuities);
  adsp_stat_add(&sh->stats.gap_frames_marked, (uint64_t)n);
  x->last_discontinuity_frames += (uint32_t)n;
}
static inline uint32_t adsp_s_wasapi_packet(struct adsp_wasapi_shim *sh, struct adsp_wasapi_active_ctx *x,
                                            const void *raw, uint32_t frames, uint32_t flags) {
  flags = raw ? flags & 7u : ADSP_WASAPI_FLAG_SILENT;
  adsp_s_wasapi_tally(sh, x, frames, flags);
  return flags;
}
static inline void adsp_s_wasapi_capture_loss(struct adsp_wasapi_shim *sh, struct adsp_wasapi_active_ctx *x,
    uint32_t chunk, uint32_t written) {
  if (written < chunk) adsp_s_wasapi_tally(sh, x, chunk - written, 8);
}
static inline int64_t adsp_s_wasapi_pack(const struct adsp_wasapi_active_ctx *x, uint8_t *dst, int64_t dl,
    const uint8_t *raw, int64_t rl, int64_t flags, int64_t span) {
  size_t row = x->channels_in * 4u, audio = row - (x->has_validity_ch ? 4u : 0u);
  int64_t off = span & 0xFFFFFFFFll, n = (int64_t)((uint64_t)span >> 32);
  if (row == 0u || row > 128u || n <= 0 || n > 16384 || off > 1073741823 || dl < n * (int64_t)row) return 0;
  int silent = (flags & 2) != 0 || rl < (off + n) * (int64_t)audio;
  float valid = silent || (flags & 7) ? 0.0f : 1.0f;
  for (int64_t f = 0; f < n; ++f, dst += row) {
    if (silent) memset(dst, 0, audio);
    else memcpy(dst, raw + (size_t)(off + f) * audio, audio);
    if (audio < row) memcpy(dst + audio, &valid, 4);
  }
  return n;
}
static inline int64_t adsp_s_wasapi_fixup(struct adsp_wasapi_shim *sh, const struct adsp_wasapi_active_ctx *x,
    uint8_t *in, int64_t il, int64_t popped, int64_t chunk, int64_t gap) {
  int64_t row = x->channels_in * 4ll, marked = chunk - popped;
  if (row <= 0 || row > 128 || popped < 0 || marked < 0 || chunk > 16384 || il < chunk * row) return 0;
  memset(in + popped * row, 0, (size_t)(marked * row));
  if (!x->has_validity_ch) return 0;
  if (gap && popped > 0) { memset(in + row - 4, 0, 4); marked++; }
  if (marked) adsp_stat_add(&sh->stats.gap_frames_marked, (uint64_t)marked);
  return marked;
}
static inline int32_t adsp_s_wasapi_output(
    struct adsp_wasapi_shim *sh, const struct adsp_wasapi_active_ctx *x, uint8_t *out,
    size_t bytes, uint32_t off, uint32_t chunk, int32_t kernel_status) {
  size_t stride = x->channels_out * sizeof(float), start = off * stride;
  if (kernel_status != ADSP_OK) {
    adsp_stat_inc(&sh->stats.chunk_errors);
    memset(out + start, 0, bytes - start);
    return ADSP_WASAPI_E_FAIL;
  }
  memcpy(out + start, x->out_chunk_buf, chunk * stride);
  return ADSP_WASAPI_S_OK;
}
static inline int64_t adsp_s_wasapi_finish(struct adsp_wasapi_shim *sh, struct adsp_wasapi_active_ctx *x,
                                           int64_t status, int64_t frames, int64_t gap) {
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
