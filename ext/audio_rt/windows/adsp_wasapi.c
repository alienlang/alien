/* ext/audio_rt/windows/adsp_wasapi.c -- Windows WASAPI event-driven shared/exclusive shim
 * delegating validation, FIFO sizing, capture packing, and chunk fixups to Typed Alien-S
 * (`ext/audio_rt/native/adsp_plugin_leaf_s.aln`; Phase 3 Design section 4.4). */
#ifndef _WIN32
#define _POSIX_C_SOURCE 200809L
#endif

#include "adsp_wasapi.h"
#include "../native/adsp_plugin_leaf_s.h"

#ifdef _WIN32
#include <malloc.h>
#endif
#include <stdlib.h>
#include <string.h>

_Static_assert(sizeof(float) == 4 && ADSP_WASAPI_MAX_CHANS == 32u &&
                   ADSP_WASAPI_SHARE_SHARED == 0u && ADSP_WASAPI_SHARE_EXCLUSIVE == 1u &&
                   ADSP_WASAPI_FLAG_DATA_DISCONTINUITY == 1u && ADSP_WASAPI_FLAG_SILENT == 2u &&
                   ADSP_WASAPI_FLAG_TIMESTAMP_ERROR == 4u,
               "WASAPI ABI/flag constant mismatch with adsp_plugin_leaf_s.aln");

static struct adsp_wasapi_active_ctx *wasapi_alloc_ctx(void) {
  size_t al = _Alignof(struct adsp_wasapi_active_ctx);
  if (al < sizeof(void *)) al = sizeof(void *);
  void *p = NULL;
#ifdef _WIN32
  p = _aligned_malloc(sizeof(struct adsp_wasapi_active_ctx), al);
  if (!p) return NULL;
#else
  if (posix_memalign(&p, al, sizeof(struct adsp_wasapi_active_ctx)) != 0 || !p) return NULL;
#endif
  memset(p, 0, sizeof(struct adsp_wasapi_active_ctx));
  return (struct adsp_wasapi_active_ctx *)p;
}

static void wasapi_free_ctx(struct adsp_wasapi_active_ctx *ctx) {
  if (!ctx) return;
#ifdef _WIN32
  _aligned_free(ctx);
#else
  free(ctx);
#endif
}

static void wasapi_free_ctx_bufs(struct adsp_wasapi_active_ctx *ctx) {
  adsp_slab_free(ctx->slab, ctx->slab_bytes, ctx->slab_mlocked);
  ctx->slab = NULL;
  free(ctx->cap_fifo_mem);  ctx->cap_fifo_mem = NULL;
  free(ctx->in_chunk_buf);  ctx->in_chunk_buf = NULL;
  free(ctx->out_chunk_buf); ctx->out_chunk_buf = NULL;
  free(ctx->cap_pack_buf);  ctx->cap_pack_buf = NULL;
}

int adsp_wasapi_init(struct adsp_wasapi_shim *sh, const struct adsp_kernel_vtable *vt,
                     struct adsp_wasapi_audio_client *render_ctl, struct adsp_wasapi_render_client *render_cli,
                     struct adsp_wasapi_audio_client *capture_ctl, struct adsp_wasapi_capture_client *capture_cli,
                     uint32_t share_mode, uint32_t has_validity_ch, uint64_t quiesce_timeout_ns) {
  if (!sh || !vt || !adsp_validate_kernel_vtable(vt, ADSP_DEFAULT_H_MAX)) return 0;
  int64_t pf = 0;
  if (render_ctl && render_ctl->lpVtbl && render_cli && render_cli->lpVtbl &&
      render_ctl->lpVtbl->get_buffer_size && render_cli->lpVtbl->get_buffer && render_cli->lpVtbl->release_buffer)
    pf |= 1;
  if (render_ctl && render_ctl->lpVtbl && render_ctl->lpVtbl->get_current_padding) pf |= 2;
  if (!capture_ctl || capture_ctl->lpVtbl) pf |= 4;
  if (capture_cli) {
    pf |= 8;
    if (capture_cli->lpVtbl && capture_ctl && capture_ctl->lpVtbl && capture_cli->lpVtbl->get_next_packet_size &&
        capture_cli->lpVtbl->get_buffer && capture_cli->lpVtbl->release_buffer)
      pf |= 16;
  }
  if (!adsp_s_plg_wasapi_init_ok((int64_t)share_mode, has_validity_ch ? 1 : 0,
                                 (int64_t)vt->channels_in(), (int64_t)vt->channels_out(), pf))
    return 0;
  memset(sh, 0, sizeof(*sh));
  sh->vt = *vt;
  sh->render_client_ctl = render_ctl;
  sh->render_client = render_cli;
  sh->capture_client_ctl = capture_ctl;
  sh->capture_client = capture_cli;
  sh->share_mode = share_mode;
  sh->has_validity_ch = has_validity_ch ? 1u : 0u;
  sh->quiesce_timeout_ns = (quiesce_timeout_ns > 0u) ? quiesce_timeout_ns : 500000000ull;
  adsp_shim_stats_init(&sh->stats);
  __atomic_store_n(&sh->active_ctx, NULL, __ATOMIC_RELAXED);
  return 1;
}

int adsp_wasapi_stop(struct adsp_wasapi_shim *sh) {
  if (!sh) return 0;
  struct adsp_wasapi_active_ctx *ctx = __atomic_exchange_n(&sh->active_ctx, NULL, __ATOMIC_ACQ_REL);
  if (!ctx) return 1;
  if (sh->capture_client_ctl && sh->capture_client_ctl->lpVtbl->stop)
    (void)sh->capture_client_ctl->lpVtbl->stop(sh->capture_client_ctl);
  if (sh->render_client_ctl && sh->render_client_ctl->lpVtbl->stop)
    (void)sh->render_client_ctl->lpVtbl->stop(sh->render_client_ctl);
  int q = adsp_gate_close_and_wait(&ctx->gate, sh->quiesce_timeout_ns);
  if (q == 1) wasapi_free_ctx_bufs(ctx);
  ctx->retired_next = sh->retired_list;
  sh->retired_list = ctx;
  return q;
}

int adsp_wasapi_start(struct adsp_wasapi_shim *sh, uint32_t sample_rate) {
  if (!sh || sample_rate == 0u || !adsp_wasapi_stop(sh)) return 0;
  uint32_t buf_frames = 0u;
  if (sh->render_client_ctl->lpVtbl->get_buffer_size(sh->render_client_ctl, &buf_frames) != ADSP_WASAPI_S_OK) return 0;
  uint32_t fifo_cap = (uint32_t)adsp_s_plg_wasapi_fifo_cap((int64_t)buf_frames);
  if (fifo_cap == 0u) return 0;
  struct adsp_wasapi_active_ctx *ctx = wasapi_alloc_ctx();
  if (!ctx) return 0;
  adsp_gate_init(&ctx->gate);
  ctx->slab_bytes = sh->vt.slab_bytes(); ctx->max_frames = sh->vt.max_frames();
  ctx->channels_in = sh->vt.channels_in(); ctx->channels_out = sh->vt.channels_out();
  ctx->has_validity_ch = sh->has_validity_ch; ctx->sample_rate = sample_rate;
  ctx->share_mode = sh->share_mode; ctx->buffer_frames = buf_frames;
  if (!(ctx->slab = adsp_slab_alloc(ctx->slab_bytes, sh->vt.slab_align(), &ctx->slab_mlocked))) goto fail;
  if (ctx->channels_in > 0u) {
    ctx->cap_fifo_mem = (float *)calloc((size_t)fifo_cap * (size_t)ctx->channels_in, sizeof(float));
    ctx->in_chunk_buf = (float *)calloc((size_t)ctx->max_frames * (size_t)ctx->channels_in, sizeof(float));
    ctx->cap_pack_buf = (float *)calloc((size_t)ctx->max_frames * (size_t)ctx->channels_in, sizeof(float));
    if (!ctx->cap_fifo_mem || !ctx->in_chunk_buf || !ctx->cap_pack_buf ||
        adsp_fifo_init(&ctx->cap_fifo, ctx->cap_fifo_mem, fifo_cap, ctx->channels_in) != 0)
      goto fail;
  }
  ctx->out_chunk_buf = (float *)calloc((size_t)ctx->max_frames * (size_t)ctx->channels_out, sizeof(float));
  if (!ctx->out_chunk_buf || sh->vt.init(ctx->slab, sample_rate) != ADSP_OK || sh->vt.prefault(ctx->slab) != ADSP_OK)
    goto fail;
  adsp_gate_publish_ready(&ctx->gate);
  (void)adsp_gate_open(&ctx->gate);
  __atomic_store_n(&sh->active_ctx, ctx, __ATOMIC_RELEASE);
  if ((sh->capture_client_ctl && sh->capture_client_ctl->lpVtbl->start &&
       sh->capture_client_ctl->lpVtbl->start(sh->capture_client_ctl) != ADSP_WASAPI_S_OK) ||
      (sh->render_client_ctl->lpVtbl->start &&
       sh->render_client_ctl->lpVtbl->start(sh->render_client_ctl) != ADSP_WASAPI_S_OK)) {
    (void)adsp_wasapi_stop(sh);
    return 0;
  }
  return 1;
fail:
  wasapi_free_ctx_bufs(ctx);
  wasapi_free_ctx(ctx);
  return 0;
}

void adsp_wasapi_destroy(struct adsp_wasapi_shim *sh) {
  if (!sh) return;
  (void)adsp_wasapi_stop(sh);
  for (struct adsp_wasapi_active_ctx *r = sh->retired_list, *nxt; r; r = nxt) {
    nxt = r->retired_next; wasapi_free_ctx(r);
  }
  sh->retired_list = NULL;
}

/* Drain up to 16 pending WASAPI capture packets into `ctx->cap_fifo`, tagging every frame from a
 * `DATA_DISCONTINUITY`/`SILENT`/`TIMESTAMP_ERROR` packet with section 8.5 `capture_validity = 0.0f`. */
static void wasapi_drain_capture(struct adsp_wasapi_shim *sh, struct adsp_wasapi_active_ctx *ctx) {
  if (!sh->capture_client || ctx->channels_in == 0u) return;
  uint32_t ci = ctx->channels_in;
  uint32_t audio_ci = ctx->has_validity_ch ? (ci - 1u) : ci;
  for (uint32_t pkt = 0u; pkt < 16u; ++pkt) {
    uint32_t pkt_frames = 0u, got_frames = 0u, flags = 0u;
    uint8_t *raw = NULL;
    uint64_t dev_pos = 0u, qpc_pos = 0u;
    if (sh->capture_client->lpVtbl->get_next_packet_size(sh->capture_client, &pkt_frames) != ADSP_WASAPI_S_OK ||
        pkt_frames == 0u ||
        sh->capture_client->lpVtbl->get_buffer(sh->capture_client, &raw, &got_frames, &flags, &dev_pos, &qpc_pos) != ADSP_WASAPI_S_OK)
      break;
    int64_t meta = (int64_t)(flags & 255u) | ((int64_t)ci << 8) |
                   ((int64_t)(ctx->has_validity_ch ? 1 : 0) << 16) | ((int64_t)(raw == NULL ? 1 : 0) << 17);
    int64_t raw_bytes = raw ? (int64_t)((size_t)got_frames * (size_t)audio_ci * sizeof(float)) : 0;
    int discont = (raw == NULL) || ((flags & (ADSP_WASAPI_FLAG_SILENT | ADSP_WASAPI_FLAG_DATA_DISCONTINUITY | ADSP_WASAPI_FLAG_TIMESTAMP_ERROR)) != 0u);
    if (discont) {
      adsp_stat_inc(&sh->stats.ts_discontinuities);
      adsp_stat_add(&sh->stats.gap_frames_marked, got_frames);
      ctx->last_discontinuity_frames += got_frames;
    } else ctx->last_clean_frames += got_frames;
    for (uint32_t off = 0u; off < got_frames;) {
      uint32_t chunk = (got_frames - off) > ctx->max_frames ? ctx->max_frames : (got_frames - off);
      int64_t prc = adsp_s_plg_wasapi_pack_cap((uint8_t *)ctx->cap_pack_buf,
                                               (int64_t)((size_t)chunk * (size_t)ci * sizeof(float)),
                                               raw, raw_bytes, meta,
                                               (int64_t)((uint64_t)off | ((uint64_t)chunk << 32)));
      if (prc < 0) {
        adsp_stat_inc(&sh->stats.ts_discontinuities);
        adsp_stat_add(&sh->stats.gap_frames_marked, chunk);
        ctx->last_discontinuity_frames += chunk;
        adsp_gate_mark_gap(&ctx->gate);
        off += chunk;
        continue;
      }
      uint32_t pushed = adsp_fifo_push(&ctx->cap_fifo, ctx->cap_pack_buf, chunk);
      if (pushed < chunk) {
        uint32_t lost = chunk - pushed;
        adsp_stat_inc(&sh->stats.ts_discontinuities);
        adsp_stat_add(&sh->stats.gap_frames_marked, lost);
        ctx->last_discontinuity_frames += lost;
        adsp_gate_mark_gap(&ctx->gate);
      }
      off += chunk;
    }
    (void)sh->capture_client->lpVtbl->release_buffer(sh->capture_client, got_frames);
  }
}

int32_t adsp_wasapi_pump_once(struct adsp_wasapi_shim *sh) {
  ADSP_RT_SCOPE_ENTER();
  if (!sh) {
    ADSP_RT_SCOPE_LEAVE();
    return ADSP_WASAPI_E_INVALIDARG;
  }
  struct adsp_wasapi_active_ctx *ctx = __atomic_load_n(&sh->active_ctx, __ATOMIC_ACQUIRE);
  if (!ctx || !adsp_gate_is_ready(&ctx->gate)) {
    adsp_stat_inc(&sh->stats.callbacks_rejected_unready);
    ADSP_RT_SCOPE_LEAVE();
    return ADSP_WASAPI_E_FAIL;
  }
  int gap = 0;
  enum adsp_gate_decision dec = adsp_gate_try_enter(&ctx->gate, &gap);
  if (dec != ADSP_GATE_ADMITTED) {
    adsp_stat_inc(dec == ADSP_GATE_CLOSED ? &sh->stats.callbacks_rejected_closed : &sh->stats.callbacks_rejected_held);
    ADSP_RT_SCOPE_LEAVE();
    return ADSP_WASAPI_E_FAIL;
  }
  adsp_stat_inc(&sh->stats.callbacks_admitted);
  ctx->last_discontinuity_frames = 0u;
  ctx->last_clean_frames = 0u;
  wasapi_drain_capture(sh, ctx);

  uint32_t pad = 0u;
  if (ctx->share_mode == ADSP_WASAPI_SHARE_SHARED &&
      sh->render_client_ctl->lpVtbl->get_current_padding(sh->render_client_ctl, &pad) != ADSP_WASAPI_S_OK) {
    adsp_gate_mark_gap(&ctx->gate);
    adsp_gate_exit(&ctx->gate);
    ADSP_RT_SCOPE_LEAVE();
    return ADSP_WASAPI_E_FAIL;
  }
  uint32_t avail = (uint32_t)adsp_s_plg_wasapi_avail((int64_t)ctx->share_mode, (int64_t)ctx->buffer_frames, (int64_t)pad);
  if (avail == 0u) {
    if (gap) adsp_gate_mark_gap(&ctx->gate);
    adsp_gate_exit(&ctx->gate);
    ADSP_RT_SCOPE_LEAVE();
    return ADSP_WASAPI_S_EMPTY;
  }
  uint8_t *render_raw = NULL;
  if (sh->render_client->lpVtbl->get_buffer(sh->render_client, avail, &render_raw) != ADSP_WASAPI_S_OK || !render_raw) {
    adsp_stat_inc(&sh->stats.callbacks_bad_buffers);
    adsp_gate_mark_gap(&ctx->gate);
    adsp_gate_exit(&ctx->gate);
    ADSP_RT_SCOPE_LEAVE();
    return ADSP_WASAPI_E_FAIL;
  }
  adsp_shim_stats_record_frames(&sh->stats, avail);
  uint32_t ci = ctx->channels_in, co = ctx->channels_out;
  int32_t status = ADSP_WASAPI_S_OK;
  for (uint32_t off = 0u; off < avail;) {
    uint32_t chunk = (avail - off) > ctx->max_frames ? ctx->max_frames : (avail - off);
    if (ci > 0u) {
      uint32_t popped = adsp_fifo_pop(&ctx->cap_fifo, ctx->in_chunk_buf, chunk);
      int64_t cf = (int64_t)ci | ((int64_t)(ctx->has_validity_ch ? 1 : 0) << 8) |
                   ((int64_t)((gap && off == 0u) ? 1 : 0) << 9);
      int64_t mk = adsp_s_plg_wasapi_chunk_fixup((uint8_t *)ctx->in_chunk_buf,
                                                 (int64_t)((size_t)chunk * (size_t)ci * sizeof(float)),
                                                 cf, (int64_t)popped, (int64_t)chunk);
      if (mk > 0) adsp_stat_add(&sh->stats.gap_frames_marked, (uint64_t)mk);
    }
    if (sh->vt.process_interleaved(ctx->slab, ci > 0u ? ctx->in_chunk_buf : NULL, ctx->out_chunk_buf, chunk) != ADSP_OK) {
      adsp_stat_inc(&sh->stats.chunk_errors); adsp_gate_mark_gap(&ctx->gate);
      memset(render_raw + (size_t)off * (size_t)co * sizeof(float), 0, (size_t)(avail - off) * (size_t)co * sizeof(float));
      status = ADSP_WASAPI_E_FAIL; break;
    }
    memcpy(render_raw + (size_t)off * (size_t)co * sizeof(float), ctx->out_chunk_buf, (size_t)chunk * (size_t)co * sizeof(float));
    off += chunk;
  }
  if (sh->render_client->lpVtbl->release_buffer(sh->render_client, avail, 0u) != ADSP_WASAPI_S_OK) {
    adsp_gate_mark_gap(&ctx->gate); status = ADSP_WASAPI_E_FAIL;
  }
  if (status == ADSP_WASAPI_S_OK) adsp_stat_add(&sh->stats.frames_rendered, avail);
  adsp_gate_exit(&ctx->gate); ADSP_RT_SCOPE_LEAVE(); return status;
}
