#if defined(_WIN32) && !defined(ADSP_USE_WIN64_COFF_OBJ)
#define ADSP_WIN32_INLINE_LEAVES 1
#endif
#include "adsp_wasapi.h"

#if !defined(_WIN32) || defined(ADSP_USE_WIN64_COFF_OBJ)
#include <adsp_wasapi_leaf_s.h>
#define OFF(T, f) _Static_assert(offsetof(struct adsp_##T, f) == adsp_##T##_OFF_##f, #T "." #f);
#define SIZE(T) _Static_assert(sizeof(struct adsp_##T) == adsp_##T##_SIZEOF, #T);
#define SH(f) OFF(wasapi_shim, f)
#define CTX(f) OFF(wasapi_active_ctx, f)
#define STAT(f) OFF(shim_stats, f)
#define COM(T, f) OFF(wasapi_##T##_client_vtbl, f)
#define VTABLE(T) SIZE(wasapi_##T##_client_vtbl) \
  _Static_assert(offsetof(struct adsp_wasapi_##T##_client, lpVtbl) == 0, #T ".lpVtbl");
SIZE(wasapi_shim) SH(render_client_ctl) SH(render_client) SH(capture_client_ctl) SH(capture_client)
SH(share_mode) SH(has_validity_ch) SH(quiesce_timeout_ns) SH(stats) SH(active_ctx) SH(retired_list)
SIZE(wasapi_active_ctx) CTX(gate) CTX(slab) CTX(slab_bytes) CTX(sample_rate) CTX(share_mode) CTX(max_frames)
CTX(channels_in) CTX(channels_out) CTX(has_validity_ch) CTX(buffer_frames) CTX(cap_fifo) CTX(cap_fifo_mem)
CTX(in_chunk_buf) CTX(out_chunk_buf) CTX(cap_pack_buf) CTX(retired_next)
CTX(last_discontinuity_frames) CTX(last_clean_frames)
SIZE(gate) OFF(gate, word) OFF(gate, ready)
SIZE(spsc_fifo) OFF(spsc_fifo, buf) OFF(spsc_fifo, cap_frames) OFF(spsc_fifo, chans) OFF(spsc_fifo, mask)
SIZE(shim_stats) STAT(callbacks_admitted) STAT(callbacks_rejected_unready) STAT(callbacks_rejected_closed)
STAT(callbacks_rejected_held) STAT(ts_discontinuities) STAT(gap_frames_marked)
STAT(frames_rendered) STAT(chunk_errors)
VTABLE(audio) COM(audio, get_buffer_size) COM(audio, get_current_padding)
COM(audio, start) COM(audio, stop) COM(audio, reset)
VTABLE(render) COM(render, get_buffer) COM(render, release_buffer)
VTABLE(capture) COM(capture, get_next_packet_size) COM(capture, get_buffer) COM(capture, release_buffer)
_Static_assert(adsp_wasapi_active_ctx_OFF_gate == 0 && ADSP_GATE_B == 1u && ADSP_GATE_C == 2u &&
               ADSP_GATE_GAP == 4u, "WASAPI gate");
#define LEAF(p) (uint8_t *)(p), sizeof(*(p))
#else
#define LEAF(p) (p)
#endif

#define BYTES(frames, chans) ((size_t)(frames) * (size_t)(chans) * sizeof(float))

static void wasapi_free_ctx_bufs(struct adsp_wasapi_active_ctx *ctx) {
  adsp_slab_free(ctx->slab, ctx->slab_bytes, ctx->slab_mlocked);
  adsp_slab_free(ctx->out_chunk_buf, 0u, 0); /* Owns all sample buffers. */
  ctx->slab = NULL;
  ctx->out_chunk_buf = ctx->in_chunk_buf = ctx->cap_pack_buf = ctx->cap_fifo_mem = ctx->cap_fifo.buf = NULL;
}

static int wasapi_run(struct adsp_wasapi_audio_client *c, int start) {
  int32_t (*fn)(struct adsp_wasapi_audio_client *) = !c ? NULL : start ? c->lpVtbl->start : c->lpVtbl->stop;
  return !fn || fn(c) == ADSP_WASAPI_S_OK;
}

int adsp_wasapi_init(struct adsp_wasapi_shim *sh, const struct adsp_kernel_vtable *vt,
    struct adsp_wasapi_audio_client *render_ctl, struct adsp_wasapi_render_client *render_cli,
    struct adsp_wasapi_audio_client *capture_ctl, struct adsp_wasapi_capture_client *capture_cli,
    uint32_t share_mode, uint32_t has_validity_ch, uint64_t quiesce_timeout_ns) {
  if (!sh || !adsp_validate_kernel_vtable(vt, ADSP_DEFAULT_H_MAX)) return 0;
  struct adsp_wasapi_shim next = {
    .vt = *vt, .render_client_ctl = render_ctl, .render_client = render_cli,
    .capture_client_ctl = capture_ctl, .capture_client = capture_cli, .share_mode = share_mode,
    .has_validity_ch = has_validity_ch, .quiesce_timeout_ns = quiesce_timeout_ns };
  if (!adsp_s_wasapi_init_ok(LEAF(&next), vt->channels_in(), vt->channels_out())) return 0;
  adsp_shim_stats_init(&next.stats);
  *sh = next;
  return 1;
}

int adsp_wasapi_stop(struct adsp_wasapi_shim *sh) {
  if (!sh) return 0;
  struct adsp_wasapi_active_ctx *ctx = adsp_s_wasapi_detach(LEAF(sh));
  if (!ctx) return 1;
  (void)wasapi_run(sh->capture_client_ctl, 0);
  (void)wasapi_run(sh->render_client_ctl, 0);
  int q = adsp_gate_close_and_wait(&ctx->gate, sh->quiesce_timeout_ns);
  if (q == 1) wasapi_free_ctx_bufs(ctx);
  adsp_s_wasapi_retire(LEAF(sh), LEAF(ctx));
  return q;
}

int adsp_wasapi_start(struct adsp_wasapi_shim *sh, uint32_t sample_rate) {
  if (!sh || sample_rate == 0u || !adsp_wasapi_stop(sh)) return 0;
  struct adsp_wasapi_audio_client *render = sh->render_client_ctl;
  uint32_t buf_frames = 0u;
  if (render->lpVtbl->get_buffer_size(render, &buf_frames) != ADSP_WASAPI_S_OK) return 0;
  struct adsp_wasapi_active_ctx *ctx =
    adsp_slab_alloc(sizeof(*ctx), _Alignof(struct adsp_wasapi_active_ctx), NULL);
  if (!ctx) return 0;
  adsp_gate_init(&ctx->gate);
  uint32_t slab_bytes = sh->vt.slab_bytes(), max_frames = sh->vt.max_frames();
  uint32_t ci = sh->vt.channels_in(), co = sh->vt.channels_out();
  uint32_t bytes = (uint32_t)adsp_s_wasapi_setup(
    LEAF(sh), LEAF(ctx), sample_rate, buf_frames, slab_bytes, max_frames, ci, co);
  if (!(ctx->out_chunk_buf = adsp_slab_alloc(bytes, 128u, NULL)) ||
      !(ctx->slab = adsp_slab_alloc(ctx->slab_bytes, sh->vt.slab_align(), &ctx->slab_mlocked)) ||
      sh->vt.init(ctx->slab, sample_rate) != ADSP_OK || sh->vt.prefault(ctx->slab) != ADSP_OK) {
    wasapi_free_ctx_bufs(ctx);
    adsp_slab_free(ctx, sizeof(*ctx), 0);
    return 0;
  }
  adsp_s_wasapi_buffers(LEAF(ctx));
  adsp_gate_publish_ready(&ctx->gate);
  (void)adsp_gate_open(&ctx->gate);
  adsp_s_wasapi_publish(LEAF(sh), ctx);
  if (wasapi_run(sh->capture_client_ctl, 1) && wasapi_run(sh->render_client_ctl, 1)) return 1;
  (void)adsp_wasapi_stop(sh);
  return 0;
}

void adsp_wasapi_destroy(struct adsp_wasapi_shim *sh) {
  if (!sh) return;
  (void)adsp_wasapi_stop(sh);
  for (struct adsp_wasapi_active_ctx **link = &sh->retired_list, *r; (r = *link) != NULL;) {
    /* Acquire the pump's exit without waiting. Keep busy contexts for a later destroy. */
    if (!adsp_gate_close_and_wait(&r->gate, 0u)) { link = &r->retired_next; continue; }
    *link = r->retired_next; wasapi_free_ctx_bufs(r); adsp_slab_free(r, sizeof(*r), 0);
  }
}

/* Bound capture work on a continuously ready device. */
static void wasapi_drain_capture(struct adsp_wasapi_shim *sh, struct adsp_wasapi_active_ctx *ctx) {
  struct adsp_wasapi_capture_client *cc = sh->capture_client;
  uint32_t ci = ctx->channels_in;
  if (!cc || ci == 0u) return;
  for (uint32_t pkt = 0u; pkt < 16u; ++pkt) {
    uint32_t pkt_frames = 0u, got = 0u, flags = 0u;
    uint8_t *raw = NULL;
    uint64_t dev_pos = 0u, qpc_pos = 0u;
    if (cc->lpVtbl->get_next_packet_size(cc, &pkt_frames) != ADSP_WASAPI_S_OK || pkt_frames == 0u ||
        cc->lpVtbl->get_buffer(cc, &raw, &got, &flags, &dev_pos, &qpc_pos) != ADSP_WASAPI_S_OK)
      break;
    flags = adsp_s_wasapi_packet(LEAF(sh), LEAF(ctx), raw, got, flags);
    for (uint32_t off = 0u, chunk; off < got; off += chunk) {
      chunk = adsp_s_wasapi_chunk(LEAF(ctx), got - off);
      int64_t n = adsp_s_wasapi_pack(LEAF(ctx), (uint8_t *)ctx->cap_pack_buf, BYTES(chunk, ci), raw,
        raw ? BYTES(got, ci - ctx->has_validity_ch) : 0, flags, adsp_pack_u32(off, chunk));
      uint32_t written = adsp_fifo_push(&ctx->cap_fifo, ctx->cap_pack_buf, (uint32_t)n);
      adsp_s_wasapi_capture_loss(LEAF(sh), LEAF(ctx), chunk, written);
    }
    (void)cc->lpVtbl->release_buffer(cc, got);
  }
}

static int32_t wasapi_render(struct adsp_wasapi_shim *sh, struct adsp_wasapi_active_ctx *ctx,
                             int64_t gap, uint32_t *frames) {
  struct adsp_wasapi_render_client *rc = sh->render_client;
  uint32_t pad = 0u, ci = ctx->channels_in, co = ctx->channels_out;
  uint8_t *out = NULL;
  int32_t status = ADSP_WASAPI_S_OK;
  wasapi_drain_capture(sh, ctx);
  if (ctx->share_mode == ADSP_WASAPI_SHARE_SHARED &&
      sh->render_client_ctl->lpVtbl->get_current_padding(sh->render_client_ctl, &pad) != ADSP_WASAPI_S_OK)
    return ADSP_WASAPI_E_FAIL;
  uint32_t avail = *frames = adsp_s_wasapi_available(LEAF(ctx), pad);
  if (avail == 0u) return ADSP_WASAPI_S_EMPTY;
  if (rc->lpVtbl->get_buffer(rc, avail, &out) != ADSP_WASAPI_S_OK || !out) {
    adsp_stat_inc(&sh->stats.callbacks_bad_buffers);
    return ADSP_WASAPI_E_FAIL;
  }
  adsp_shim_stats_record_frames(&sh->stats, avail);
  for (uint32_t off = 0u, chunk; off < avail; off += chunk) {
    chunk = adsp_s_wasapi_chunk(LEAF(ctx), avail - off);
    if (ci > 0u) {
      uint32_t popped = adsp_fifo_pop(&ctx->cap_fifo, ctx->in_chunk_buf, chunk);
      adsp_s_wasapi_fixup(LEAF(sh), LEAF(ctx), (uint8_t *)ctx->in_chunk_buf,
                         BYTES(chunk, ci), popped, chunk, off == 0u ? gap : 0);
    }
    int32_t result = sh->vt.process_interleaved(ctx->slab, ctx->in_chunk_buf, ctx->out_chunk_buf, chunk);
    status = adsp_s_wasapi_output(LEAF(sh), LEAF(ctx), out, BYTES(avail, co), off, chunk, result);
    if (status != ADSP_WASAPI_S_OK) break;
  }
  return rc->lpVtbl->release_buffer(rc, avail, 0u) == ADSP_WASAPI_S_OK ? status : ADSP_WASAPI_E_FAIL;
}

int32_t adsp_wasapi_pump_once(struct adsp_wasapi_shim *sh) {
  int32_t status = ADSP_WASAPI_E_INVALIDARG;
  ADSP_RT_SCOPE_ENTER();
  if (sh) {
    struct adsp_wasapi_active_ctx *ctx = adsp_s_wasapi_acquire(LEAF(sh));
    int64_t gap = adsp_s_wasapi_admit(LEAF(sh), LEAF(ctx));
    uint32_t frames = 0u;
    status = ADSP_WASAPI_E_FAIL;
    if (gap >= 0) {
      status = wasapi_render(sh, ctx, gap, &frames);
      adsp_s_wasapi_finish(LEAF(sh), LEAF(ctx), status, frames, gap);
    }
  }
  ADSP_RT_SCOPE_LEAVE();
  return status;
}
