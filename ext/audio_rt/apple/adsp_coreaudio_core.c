/* ext/audio_rt/apple/adsp_coreaudio_core.c -- portable C11 CoreAudio real-time render callback and
 * section 8.1/8.6 lifecycle & quiescence state machine (zero Objective-C/Swift, zero RT allocations). */
#include "adsp_coreaudio.h"

#include <math.h>
#include <stdlib.h>
#include <string.h>

struct adsp_ca_ctx *adsp_ca_ctx_create(const struct adsp_kernel_vtable *vt, void *slab,
                                       uint32_t sample_rate, uint32_t h_max,
                                       uint32_t speaker_chans, uint32_t has_validity_bus,
                                       struct adsp_shim_stats *stats) {
  if (!adsp_validate_kernel_vtable(vt, h_max) || !slab || sample_rate == 0u) return NULL;
  uint32_t ci = vt->channels_in();
  uint32_t co = vt->channels_out();
  if (ci > ADSP_CA_MAX_CHANS || co > ADSP_CA_MAX_CHANS) return NULL;
  if (speaker_chans == 0u || speaker_chans > co) return NULL;
  if (has_validity_bus && ci == 0u) return NULL;

  struct adsp_ca_ctx *ctx = (struct adsp_ca_ctx *)calloc(1u, sizeof(*ctx));
  if (!ctx) return NULL;

  adsp_gate_init(&ctx->gate);
  ctx->h_max = h_max;
  ctx->speaker_chans = speaker_chans;
  ctx->input_chans = ci;
  ctx->output_chans = co;
  ctx->has_validity_bus = has_validity_bus ? 1u : 0u;
  ctx->sample_rate = sample_rate;
  ctx->vt = *vt;
  ctx->slab = slab;
  ctx->max_frames = vt->max_frames();
  ctx->stats = stats;

  ctx->zero_in_buf = (float *)calloc((size_t)h_max, sizeof(float));
  ctx->validity_buf = (float *)calloc((size_t)h_max, sizeof(float));
  ctx->extra_out_chans = co - speaker_chans;
  size_t extra_n = (ctx->extra_out_chans > 0u) ? ((size_t)ctx->extra_out_chans * (size_t)h_max) : 1u;
  ctx->extra_out_buf = (float *)calloc(extra_n, sizeof(float));
  if (!ctx->zero_in_buf || !ctx->validity_buf || !ctx->extra_out_buf) {
    adsp_ca_ctx_destroy(ctx);
    return NULL;
  }
  return ctx;
}

void adsp_ca_ctx_destroy(struct adsp_ca_ctx *ctx) {
  if (!ctx) return;
  free(ctx->zero_in_buf);
  free(ctx->validity_buf);
  free(ctx->extra_out_buf);
  free(ctx);
}

/* Zero only output buffers whose pointer (4-byte aligned), channel count (== 1), and byte size passed. */
static void ca_zero_valid_buffers(struct adsp_ca_buffer_list *io_data, uint32_t frames, uint32_t max_bufs) {
  if (!io_data || !io_data->buffers || frames == 0u) return;
  uint32_t n = io_data->num_buffers;
  if (n > max_bufs) n = max_bufs;
  uint64_t need = (uint64_t)frames * 4ull;
  for (uint32_t i = 0u; i < n; i++) {
    struct adsp_ca_buffer *b = &io_data->buffers[i];
    if (b->num_channels == 1u && b->data != NULL && (((uintptr_t)b->data) & 3u) == 0u &&
        (uint64_t)b->data_byte_size >= need) {
      float *dst = (float *)b->data;
      for (uint32_t f = 0u; f < frames; f++) dst[f] = 0.0f;
    }
  }
}

/* Zero output samples [start_frame, frames) across all validated speaker buffers. */
static void ca_zero_range(struct adsp_ca_buffer_list *io_data, uint32_t speaker_chans,
                          uint32_t start_frame, uint32_t frames) {
  for (uint32_t c = 0u; c < speaker_chans; c++) {
    float *dst = (float *)io_data->buffers[c].data;
    for (uint32_t f = start_frame; f < frames; f++) dst[f] = 0.0f;
  }
}

int32_t adsp_ca_render_callback(struct adsp_ca_ctx *ctx, uint32_t *action_flags,
                                const struct adsp_ca_timestamp *ts, uint32_t frames,
                                const struct adsp_ca_buffer_list *in_opt,
                                struct adsp_ca_buffer_list *io_data) {
  if (!ctx) return ADSP_CA_ERR_CANNOT_DO;

  ADSP_RT_SCOPE_ENTER();

  /* 1. Acquire ready word FIRST: if unset, touch NO sample storage and return error (section 8.6). */
  if (!adsp_gate_is_ready(&ctx->gate)) {
    if (ctx->stats) adsp_stat_inc(&ctx->stats->callbacks_rejected_unready);
    ADSP_RT_SCOPE_LEAVE();
    return ADSP_CA_ERR_CANNOT_DO;
  }

  /* 2. Validate using ONLY immutable stream-lifetime metadata (before entering gate, touching zero samples). */
  int oversized = 0;
  int32_t val_err = ADSP_CA_OK;
  if (frames > ctx->h_max) {
    oversized = 1;
    val_err = ADSP_CA_ERR_TOO_MANY_FRAMES;
  } else {
    uint64_t need = (uint64_t)frames * 4ull;
    if (!io_data || !io_data->buffers || io_data->num_buffers != ctx->speaker_chans) {
      val_err = ADSP_CA_ERR_PARAM;
    } else {
      for (uint32_t c = 0u; c < ctx->speaker_chans; c++) {
        const struct adsp_ca_buffer *b = &io_data->buffers[c];
        if (b->num_channels != 1u || b->data == NULL || (((uintptr_t)b->data) & 3u) != 0u ||
            (uint64_t)b->data_byte_size < need) {
          val_err = ADSP_CA_ERR_PARAM;
          break;
        }
      }
    }
  }

  /* 3. Pass EVERY ready callback through the gate (section 8.1 & 8.6). */
  int took_gap = 0;
  enum adsp_gate_decision dec = adsp_gate_try_enter(&ctx->gate, &took_gap);

  if (dec == ADSP_GATE_HELD) {
    if (ctx->stats) {
      adsp_stat_inc(&ctx->stats->callbacks_rejected_held);
      if (oversized) adsp_stat_inc(&ctx->stats->callbacks_oversized);
      else if (val_err != ADSP_CA_OK) adsp_stat_inc(&ctx->stats->callbacks_bad_buffers);
    }
    if (ctx->test_hook) ctx->test_hook(ctx, ctx->test_hook_user, ADSP_CA_HOOK_AFTER_REJECT);
    ADSP_RT_SCOPE_LEAVE();
    return (val_err != ADSP_CA_OK) ? val_err : ADSP_CA_ERR_CANNOT_DO;
  }

  if (dec == ADSP_GATE_CLOSED) {
    if (ctx->stats) adsp_stat_inc(&ctx->stats->callbacks_rejected_closed);
    if (oversized) {
      if (ctx->stats) adsp_stat_inc(&ctx->stats->callbacks_oversized);
      if (ctx->test_hook) ctx->test_hook(ctx, ctx->test_hook_user, ADSP_CA_HOOK_AFTER_REJECT);
      ADSP_RT_SCOPE_LEAVE();
      return ADSP_CA_ERR_TOO_MANY_FRAMES;
    }
    if (val_err != ADSP_CA_OK) {
      if (ctx->stats) adsp_stat_inc(&ctx->stats->callbacks_bad_buffers);
      ca_zero_valid_buffers(io_data, frames, ctx->speaker_chans);
      if (ctx->test_hook) ctx->test_hook(ctx, ctx->test_hook_user, ADSP_CA_HOOK_AFTER_REJECT);
      ADSP_RT_SCOPE_LEAVE();
      return val_err;
    }
    ca_zero_range(io_data, ctx->speaker_chans, 0u, frames);
    if (action_flags) *action_flags |= ADSP_CA_ACTION_OUTPUT_IS_SILENCE;
    if (ctx->test_hook) ctx->test_hook(ctx, ctx->test_hook_user, ADSP_CA_HOOK_AFTER_REJECT);
    ADSP_RT_SCOPE_LEAVE();
    return ADSP_CA_OK;
  }

  /* 4. Admitted (holding B). Update timestamp baseline on every admitted callback so host-caused
   * oversized/bad-buffer losses are not double-counted as inferred timestamp glitches (section 2.4). */
  if (ctx->stats) adsp_stat_inc(&ctx->stats->callbacks_admitted);
  if (ctx->test_hook) ctx->test_hook(ctx, ctx->test_hook_user, ADSP_CA_HOOK_AFTER_ADMIT);

  int ts_jump = 0;
  if (ts && (ts->flags & ADSP_CA_TS_SAMPLE_TIME_VALID) != 0u && isfinite(ts->sample_time)) {
    if (ctx->ts_baseline_valid) {
      double expected = ctx->last_sample_time + (double)ctx->last_frames;
      if (ts->sample_time != expected) {
        ts_jump = 1;
        if (ctx->stats) adsp_stat_inc(&ctx->stats->ts_discontinuities);
      }
    }
    ctx->last_sample_time = ts->sample_time;
    ctx->last_frames = frames;
    ctx->ts_baseline_valid = 1u;
  } else {
    ctx->ts_baseline_valid = 0u;
  }

  if (oversized) {
    if (ctx->stats) adsp_stat_inc(&ctx->stats->callbacks_oversized);
    adsp_gate_mark_gap(&ctx->gate);
    if (ctx->test_hook) ctx->test_hook(ctx, ctx->test_hook_user, ADSP_CA_HOOK_BEFORE_EXIT);
    adsp_gate_exit(&ctx->gate);
    ADSP_RT_SCOPE_LEAVE();
    return ADSP_CA_ERR_TOO_MANY_FRAMES;
  }
  if (val_err != ADSP_CA_OK) {
    if (ctx->stats) adsp_stat_inc(&ctx->stats->callbacks_bad_buffers);
    ca_zero_valid_buffers(io_data, frames, ctx->speaker_chans);
    adsp_gate_mark_gap(&ctx->gate);
    if (ctx->test_hook) ctx->test_hook(ctx, ctx->test_hook_user, ADSP_CA_HOOK_BEFORE_EXIT);
    adsp_gate_exit(&ctx->gate);
    ADSP_RT_SCOPE_LEAVE();
    return val_err;
  }

  /* 6. Zero-frame callback has no frame 0: restore GAP if took_gap or ts_jump (section 8.6). */
  if (frames == 0u) {
    if (took_gap || ts_jump) adsp_gate_mark_gap(&ctx->gate);
    if (ctx->test_hook) ctx->test_hook(ctx, ctx->test_hook_user, ADSP_CA_HOOK_BEFORE_EXIT);
    adsp_gate_exit(&ctx->gate);
    ADSP_RT_SCOPE_LEAVE();
    return ADSP_CA_OK;
  }

  if (ctx->stats) adsp_shim_stats_record_frames(ctx->stats, frames);
  int frame0_gap = (took_gap || ts_jump) ? 1 : 0;

  /* Section 8.5 validity bus: zero-filled or invalid capture MUST read 0.0 across ALL frames (never 1.0)! */
  uint32_t ci = ctx->input_chans;
  uint32_t co = ctx->output_chans;
  uint32_t audio_in = ctx->has_validity_bus ? (ci - 1u) : ci;
  uint64_t need = (uint64_t)frames * 4ull;
  int capture_present = 1;
  if (ctx->has_validity_bus) {
    if (!in_opt || !in_opt->buffers || in_opt->num_buffers < audio_in) {
      capture_present = 0;
    } else {
      for (uint32_t c = 0u; c < audio_in; c++) {
        const struct adsp_ca_buffer *ib = &in_opt->buffers[c];
        if (ib->num_channels != 1u || ib->data == NULL || (((uintptr_t)ib->data) & 3u) != 0u ||
            (uint64_t)ib->data_byte_size < need) {
          capture_present = 0;
          break;
        }
      }
    }
    if (!capture_present) {
      frame0_gap = 1;
      for (uint32_t f = 0u; f < frames; f++) ctx->validity_buf[f] = 0.0f;
      /* Absent capture carries a pending gap to frame 0 of the next valid callback (section 8.5). */
      adsp_gate_mark_gap(&ctx->gate);
    } else {
      ctx->validity_buf[0] = frame0_gap ? 0.0f : 1.0f;
      for (uint32_t f = 1u; f < frames; f++) ctx->validity_buf[f] = 1.0f;
    }
  }
  ctx->last_frame0_gap = (uint32_t)frame0_gap;
  if (frame0_gap && ctx->stats) adsp_stat_inc(&ctx->stats->gap_frames_marked);

  /* 7. Bounded chunking into at most ceil(H_max / max_frames) kernel calls (section 8.1). */
  const float *in_ptrs[ADSP_CA_MAX_CHANS];
  float *out_ptrs[ADSP_CA_MAX_CHANS];

  uint32_t off = 0u;
  while (off < frames) {
    uint32_t rem = frames - off;
    uint32_t chunk = (rem > ctx->max_frames) ? ctx->max_frames : rem;

    for (uint32_t c = 0u; c < audio_in; c++) {
      const float *src = ctx->zero_in_buf;
      if (capture_present && in_opt && in_opt->buffers && c < in_opt->num_buffers) {
        const struct adsp_ca_buffer *ib = &in_opt->buffers[c];
        if (ib->num_channels == 1u && ib->data != NULL && (((uintptr_t)ib->data) & 3u) == 0u &&
            (uint64_t)ib->data_byte_size >= need) {
          src = (const float *)ib->data + off;
        }
      }
      in_ptrs[c] = src;
    }
    if (ctx->has_validity_bus) {
      in_ptrs[audio_in] = ctx->validity_buf + off;
    }
    for (uint32_t c = 0u; c < co; c++) {
      out_ptrs[c] = (c < ctx->speaker_chans)
                        ? ((float *)io_data->buffers[c].data + off)
                        : (ctx->extra_out_buf + (size_t)(c - ctx->speaker_chans) * (size_t)ctx->h_max + (size_t)off);
    }

    int32_t rc = ctx->vt.process(ctx->slab, (ci > 0u) ? in_ptrs : NULL, out_ptrs, chunk);
    if (rc != ADSP_OK) {
      if (ctx->stats) adsp_stat_inc(&ctx->stats->chunk_errors);
      /* Keep [0, off), zero [off, frames), set GAP; set OutputIsSilence ONLY if off == 0, else clear it! */
      ca_zero_range(io_data, ctx->speaker_chans, off, frames);
      adsp_gate_mark_gap(&ctx->gate);
      if (action_flags) {
        if (off == 0u) *action_flags |= ADSP_CA_ACTION_OUTPUT_IS_SILENCE;
        else *action_flags &= ~ADSP_CA_ACTION_OUTPUT_IS_SILENCE;
      }
      if (ctx->stats && off > 0u) adsp_stat_add(&ctx->stats->frames_rendered, (uint64_t)off);
      if (ctx->test_hook) ctx->test_hook(ctx, ctx->test_hook_user, ADSP_CA_HOOK_BEFORE_EXIT);
      adsp_gate_exit(&ctx->gate);
      ADSP_RT_SCOPE_LEAVE();
      return ADSP_CA_OK;
    }
    off += chunk;
  }

  /* Non-silent audio rendered: clear any host-set OutputIsSilence bit. */
  if (action_flags) *action_flags &= ~ADSP_CA_ACTION_OUTPUT_IS_SILENCE;
  if (ctx->stats) adsp_stat_add(&ctx->stats->frames_rendered, (uint64_t)frames);
  if (ctx->test_hook) ctx->test_hook(ctx, ctx->test_hook_user, ADSP_CA_HOOK_BEFORE_EXIT);
  adsp_gate_exit(&ctx->gate);
  ADSP_RT_SCOPE_LEAVE();
  return ADSP_CA_OK;
}

/* ---- CoreAudio Stream Lifecycle & Quiescence Manager (section 8.1 & 8.6) ---- */

void adsp_ca_manager_init(struct adsp_ca_manager *mgr, const struct adsp_ca_platform_ops *ops,
                          uint32_t h_max, uint32_t speaker_chans, uint32_t has_validity_bus,
                          uint64_t quiesce_timeout_ns) {
  if (!mgr) return;
  memset(mgr, 0, sizeof(*mgr));
  if (ops) mgr->ops = *ops;
  adsp_producer_gate_init(&mgr->prod_gate);
  adsp_shim_stats_init(&mgr->stats);
  mgr->h_max = (h_max > 0u) ? h_max : ADSP_DEFAULT_H_MAX;
  mgr->speaker_chans = speaker_chans;
  mgr->has_validity_bus = has_validity_bus ? 1u : 0u;
  mgr->quiesce_timeout_ns = (quiesce_timeout_ns > 0u) ? quiesce_timeout_ns : 500000000ull;
}

/* Close gate, wait for quiescence, stop unit, and dispose unit before freeing old context (section 8.6). */
static int ca_teardown_active(struct adsp_ca_manager *mgr) {
  if (!mgr->active_ctx) return 0;
  struct adsp_ca_ctx *old_ctx = mgr->active_ctx;
  void *old_unit = mgr->active_unit;

  /* 1. Close gate and wait; timeout ends teardown at once without calling stop/dispose or freeing! */
  if (!adsp_gate_close_and_wait(&old_ctx->gate, mgr->quiesce_timeout_ns)) {
    mgr->failed = 1;
    mgr->retired_ctx = old_ctx;
    mgr->active_ctx = NULL;
    mgr->active_unit = NULL;
    return -10;
  }

  /* Move to retired slot while unit stops/disposes so at most one old context exists at a time. */
  mgr->retired_ctx = old_ctx;
  mgr->active_ctx = NULL;
  mgr->active_unit = NULL;

  /* 2. Stop unit and check status. */
  if (old_unit && mgr->ops.stop_unit) {
    if (mgr->ops.stop_unit(mgr->ops.user, old_unit) != 0) {
      mgr->failed = 1;
      return -11;
    }
  }
  /* 3. Dispose unit before reclaiming old context or creating a new unit (section 8.6). */
  if (old_unit && mgr->ops.dispose_unit) {
    if (mgr->ops.dispose_unit(mgr->ops.user, old_unit) != 0) {
      mgr->failed = 1;
      return -12;
    }
  }

  /* Disposal succeeded: platform guarantees no invocation holds old_ctx; safe to reclaim. */
  adsp_ca_ctx_destroy(mgr->retired_ctx);
  mgr->retired_ctx = NULL;
  return 0;
}

int adsp_ca_manager_start_or_restart(struct adsp_ca_manager *mgr, const struct adsp_kernel_vtable *vt,
                                     uint32_t sample_rate, adsp_ca_setup_replay_fn replay, void *replay_user) {
  if (!mgr || mgr->failed) return -1;
  if (!adsp_validate_kernel_vtable(vt, mgr->h_max) || sample_rate == 0u) return -2;

  int had_active = (mgr->active_ctx != NULL);

  /* Pause producer handshake so no ring_push_n/position overlaps init (section 8.6). */
  if (!adsp_producer_pause_and_wait(&mgr->prod_gate, mgr->quiesce_timeout_ns)) {
    mgr->failed = 1;
    return -3;
  }

  /* Tear down previous unit/context completely before re-initializing slab or creating new unit. */
  if (had_active) {
    int trc = ca_teardown_active(mgr);
    if (trc != 0) return trc;
  }

  /* Ensure slab matches required size AND alignment (M2). */
  uint32_t need_bytes = vt->slab_bytes();
  uint32_t need_align = vt->slab_align();
  if (!mgr->slab || mgr->slab_bytes != need_bytes || mgr->slab_align < need_align ||
      (((uintptr_t)mgr->slab & ((uintptr_t)need_align - 1u)) != 0u)) {
    if (mgr->slab) {
      adsp_slab_free(mgr->slab, mgr->slab_bytes, mgr->slab_mlocked);
      mgr->slab = NULL;
      mgr->slab_bytes = 0u;
      mgr->slab_align = 0u;
      mgr->slab_mlocked = 0;
    }
    mgr->slab = adsp_slab_alloc(need_bytes, need_align, &mgr->slab_mlocked);
    if (!mgr->slab) {
      adsp_producer_resume(&mgr->prod_gate);
      return -4;
    }
    mgr->slab_bytes = need_bytes;
    mgr->slab_align = need_align;
  }

  /* Section 4.2 step 7 restart order: init -> prefault -> replay setup. */
  if (vt->init(mgr->slab, sample_rate) != ADSP_OK || vt->prefault(mgr->slab) != ADSP_OK) {
    adsp_producer_resume(&mgr->prod_gate);
    return -5;
  }
  if (replay && replay(replay_user, vt, mgr->slab, sample_rate) != 0) {
    adsp_producer_resume(&mgr->prod_gate);
    return -6;
  }

  /* Create fresh context (gate CLOSED, ready=0), publish immutable metadata BEFORE registering callback. */
  struct adsp_ca_ctx *nctx = adsp_ca_ctx_create(vt, mgr->slab, sample_rate, mgr->h_max,
                                                mgr->speaker_chans, mgr->has_validity_bus, &mgr->stats);
  if (!nctx) {
    adsp_producer_resume(&mgr->prod_gate);
    return -7;
  }
  adsp_gate_publish_ready(&nctx->gate);

  void *unit = NULL;
  uint32_t eff_rate = sample_rate;
  uint32_t eff_max_slice = mgr->h_max;
  if (mgr->ops.create_and_start) {
    int crc = mgr->ops.create_and_start(mgr->ops.user, nctx, sample_rate, mgr->h_max,
                                        &eff_rate, &eff_max_slice, &unit);
    if (crc != 0 || eff_rate != sample_rate || eff_max_slice > mgr->h_max) {
      /* Refuse to open gate if effective format or max slice disagrees; keep nctx leaked if stop/dispose fails (M3)! */
      int disposed = 1;
      if (crc == -100) {
        disposed = 0; /* Host signaled dispose failed after callback registration. */
      } else if (unit) {
        if (mgr->ops.stop_unit && mgr->ops.stop_unit(mgr->ops.user, unit) != 0) {
          disposed = 0;
        } else if (mgr->ops.dispose_unit && mgr->ops.dispose_unit(mgr->ops.user, unit) != 0) {
          disposed = 0;
        }
      }
      if (disposed) {
        adsp_ca_ctx_destroy(nctx);
        if (mgr->slab) adsp_producer_resume(&mgr->prod_gate);
      } else {
        mgr->failed = 1;
        mgr->retired_ctx = nctx;
      }
      return -8;
    }
  }

  mgr->active_ctx = nctx;
  mgr->active_unit = unit;
  if (had_active) adsp_stat_inc(&mgr->stats.restarts);

  /* Opening the gate (release store OPEN | GAP) is the FINAL step of every start (section 8.6). */
  (void)adsp_gate_open(&nctx->gate);
  adsp_producer_resume(&mgr->prod_gate);
  return 0;
}

int adsp_ca_manager_stop(struct adsp_ca_manager *mgr) {
  if (!mgr || mgr->failed) return -1;
  /* Final stop pauses producer and leaves PAUSE_REQ set so destroy() can never race a resumed producer (H1). */
  if (!adsp_producer_pause_and_wait(&mgr->prod_gate, mgr->quiesce_timeout_ns)) {
    mgr->failed = 1;
    return -3;
  }
  return ca_teardown_active(mgr);
}

void adsp_ca_manager_destroy(struct adsp_ca_manager *mgr) {
  if (!mgr) return;
  if (mgr->active_ctx && !mgr->failed) {
    (void)adsp_ca_manager_stop(mgr);
  }
  /* Always confirm producer is quiescent BEFORE freeing slab (H1; section 8.6). */
  if (!mgr->failed && !adsp_producer_pause_and_wait(&mgr->prod_gate, mgr->quiesce_timeout_ns)) {
    mgr->failed = 1;
  }
  /* Per section 8.6: on gate-wait timeout or failed stop/dispose, never free slab or leaked context. */
  if (!mgr->failed && mgr->slab) {
    adsp_slab_free(mgr->slab, mgr->slab_bytes, mgr->slab_mlocked);
    mgr->slab = NULL;
    mgr->slab_bytes = 0u;
    mgr->slab_align = 0u;
    mgr->slab_mlocked = 0;
  }
}
