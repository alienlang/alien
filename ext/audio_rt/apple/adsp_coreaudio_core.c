/* ext/audio_rt/apple/adsp_coreaudio_core.c -- Thin C11 CoreAudio RT render & lifecycle boundary
 * delegating config/buffer-list checks, validity-bus fill, silence zeroing, and slab reuse checks
 * to Typed Alien-S (`ext/audio_rt/native/adsp_shim_leaf_s.aln`). */
#include "adsp_coreaudio.h"
#include "../native/adsp_shim_leaf_s.h"
#include <math.h>
#include <stdlib.h>
#include <string.h>

_Static_assert(sizeof(void *) == 8 && sizeof(float) == 4 &&
                   sizeof(struct adsp_ca_buffer) == 16 &&
                   offsetof(struct adsp_ca_buffer, num_channels) == 0 &&
                   offsetof(struct adsp_ca_buffer, data_byte_size) == 4 &&
                   offsetof(struct adsp_ca_buffer, data) == 8 &&
                   ADSP_CA_MAX_CHANS == 32u && ADSP_CA_OK == 0 && ADSP_CA_ERR_PARAM == -50,
               "adsp_coreaudio_core ABI layout/constant mismatch");

struct adsp_ca_ctx *adsp_ca_ctx_create(const struct adsp_kernel_vtable *vt, void *slab,
                                       uint32_t sample_rate, uint32_t h_max,
                                       uint32_t speaker_chans, uint32_t has_validity_bus,
                                       struct adsp_shim_stats *stats) {
  if (!adsp_validate_kernel_vtable(vt, h_max) || !slab) return NULL;
  uint32_t ci = vt->channels_in(), co = vt->channels_out();
  if (!adsp_s_sh_core_cfg_ok((int64_t)ci, (int64_t)co, (int64_t)speaker_chans,
                             (int64_t)(has_validity_bus != 0u), (int64_t)sample_rate)) return NULL;
  struct adsp_ca_ctx *ctx = (struct adsp_ca_ctx *)calloc(1u, sizeof(*ctx));
  if (!ctx) return NULL;
  adsp_gate_init(&ctx->gate);
  ctx->h_max = h_max; ctx->speaker_chans = speaker_chans;
  ctx->input_chans = ci; ctx->output_chans = co;
  ctx->has_validity_bus = has_validity_bus ? 1u : 0u;
  ctx->sample_rate = sample_rate; ctx->vt = *vt; ctx->slab = slab;
  ctx->max_frames = vt->max_frames(); ctx->stats = stats;
  ctx->zero_in_buf = (float *)calloc((size_t)h_max, sizeof(float));
  ctx->validity_buf = (float *)calloc((size_t)h_max, sizeof(float));
  ctx->extra_out_chans = co - speaker_chans;
  size_t extra_n = (ctx->extra_out_chans > 0u) ? ((size_t)ctx->extra_out_chans * (size_t)h_max) : 1u;
  ctx->extra_out_buf = (float *)calloc(extra_n, sizeof(float));
  if (!ctx->zero_in_buf || !ctx->validity_buf || !ctx->extra_out_buf) { adsp_ca_ctx_destroy(ctx); return NULL; }
  return ctx;
}

void adsp_ca_ctx_destroy(struct adsp_ca_ctx *ctx) {
  if (!ctx) return;
  free(ctx->zero_in_buf); free(ctx->validity_buf); free(ctx->extra_out_buf); free(ctx);
}

static int64_t ca_check_list(const struct adsp_ca_buffer_list *bl, uint32_t want, uint32_t frames, int64_t mode) {
  if (!bl || !bl->buffers) return adsp_s_sh_ca_bufs_check(NULL, 0, -1, (int64_t)want, (int64_t)frames, mode);
  int64_t nb = (int64_t)bl->num_buffers;
  return adsp_s_sh_ca_bufs_check((const uint8_t *)bl->buffers, nb * 16, nb, (int64_t)want, (int64_t)frames, mode);
}

static void ca_zero_valid(struct adsp_ca_buffer_list *io_data, uint32_t frames, uint32_t max_bufs) {
  uint32_t mask = (uint32_t)ca_check_list(io_data, max_bufs, frames, 2);
  for (uint32_t c = 0u; mask != 0u; c++, mask >>= 1)
    if (mask & 1u) (void)adsp_s_sh_zero_u32((uint32_t *)io_data->buffers[c].data, 0, (int64_t)frames);
}

static void ca_zero_range(struct adsp_ca_buffer_list *io_data, uint32_t spk_ch, uint32_t start, uint32_t frames) {
  for (uint32_t c = 0u; c < spk_ch; c++)
    (void)adsp_s_sh_zero_u32((uint32_t *)io_data->buffers[c].data, (int64_t)start, (int64_t)(frames - start));
}

static inline void ca_hook(struct adsp_ca_ctx *ctx, uint32_t stage) {
  if (ctx->test_hook) ctx->test_hook(ctx, ctx->test_hook_user, stage);
}

int32_t adsp_ca_render_callback(struct adsp_ca_ctx *ctx, uint32_t *action_flags,
                                const struct adsp_ca_timestamp *ts, uint32_t frames,
                                const struct adsp_ca_buffer_list *in_opt,
                                struct adsp_ca_buffer_list *io_data) {
  if (!ctx) return ADSP_CA_ERR_CANNOT_DO;
  ADSP_RT_SCOPE_ENTER();
  if (!adsp_gate_is_ready(&ctx->gate)) {
    if (ctx->stats) adsp_stat_inc(&ctx->stats->callbacks_rejected_unready);
    ADSP_RT_SCOPE_LEAVE(); return ADSP_CA_ERR_CANNOT_DO;
  }
  int oversized = (frames > ctx->h_max);
  int32_t val_err = oversized ? ADSP_CA_ERR_TOO_MANY_FRAMES
                              : (int32_t)ca_check_list(io_data, ctx->speaker_chans, frames, 0);
  int took_gap = 0;
  enum adsp_gate_decision dec = adsp_gate_try_enter(&ctx->gate, &took_gap);
  if (dec == ADSP_GATE_HELD) {
    if (ctx->stats) {
      adsp_stat_inc(&ctx->stats->callbacks_rejected_held);
      if (oversized) adsp_stat_inc(&ctx->stats->callbacks_oversized);
      else if (val_err != ADSP_CA_OK) adsp_stat_inc(&ctx->stats->callbacks_bad_buffers);
    }
    ca_hook(ctx, ADSP_CA_HOOK_AFTER_REJECT); ADSP_RT_SCOPE_LEAVE();
    return (val_err != ADSP_CA_OK) ? val_err : ADSP_CA_ERR_CANNOT_DO;
  }
  if (dec == ADSP_GATE_CLOSED) {
    if (ctx->stats) adsp_stat_inc(&ctx->stats->callbacks_rejected_closed);
    if (oversized) {
      if (ctx->stats) adsp_stat_inc(&ctx->stats->callbacks_oversized);
      ca_hook(ctx, ADSP_CA_HOOK_AFTER_REJECT); ADSP_RT_SCOPE_LEAVE(); return ADSP_CA_ERR_TOO_MANY_FRAMES;
    }
    if (val_err != ADSP_CA_OK) {
      if (ctx->stats) adsp_stat_inc(&ctx->stats->callbacks_bad_buffers);
      ca_zero_valid(io_data, frames, ctx->speaker_chans);
      ca_hook(ctx, ADSP_CA_HOOK_AFTER_REJECT); ADSP_RT_SCOPE_LEAVE(); return val_err;
    }
    ca_zero_range(io_data, ctx->speaker_chans, 0u, frames);
    if (action_flags) *action_flags |= ADSP_CA_ACTION_OUTPUT_IS_SILENCE;
    ca_hook(ctx, ADSP_CA_HOOK_AFTER_REJECT); ADSP_RT_SCOPE_LEAVE(); return ADSP_CA_OK;
  }

  if (ctx->stats) adsp_stat_inc(&ctx->stats->callbacks_admitted);
  ca_hook(ctx, ADSP_CA_HOOK_AFTER_ADMIT);
  int ts_jump = 0;
  if (ts && (ts->flags & ADSP_CA_TS_SAMPLE_TIME_VALID) != 0u && isfinite(ts->sample_time)) {
    if (ctx->ts_baseline_valid && ts->sample_time != (ctx->last_sample_time + (double)ctx->last_frames)) {
      ts_jump = 1;
      if (ctx->stats) adsp_stat_inc(&ctx->stats->ts_discontinuities);
    }
    ctx->last_sample_time = ts->sample_time; ctx->last_frames = frames; ctx->ts_baseline_valid = 1u;
  } else {
    ctx->ts_baseline_valid = 0u;
  }
  if (val_err != ADSP_CA_OK) {
    if (ctx->stats) adsp_stat_inc(oversized ? &ctx->stats->callbacks_oversized : &ctx->stats->callbacks_bad_buffers);
    if (!oversized) ca_zero_valid(io_data, frames, ctx->speaker_chans);
    adsp_gate_mark_gap(&ctx->gate);
    ca_hook(ctx, ADSP_CA_HOOK_BEFORE_EXIT); adsp_gate_exit(&ctx->gate); ADSP_RT_SCOPE_LEAVE();
    return val_err;
  }
  if (frames == 0u) {
    if (took_gap || ts_jump) adsp_gate_mark_gap(&ctx->gate);
    ca_hook(ctx, ADSP_CA_HOOK_BEFORE_EXIT); adsp_gate_exit(&ctx->gate); ADSP_RT_SCOPE_LEAVE();
    return ADSP_CA_OK;
  }
  if (ctx->stats) adsp_shim_stats_record_frames(ctx->stats, frames);
  int frame0_gap = (took_gap || ts_jump) ? 1 : 0;
  uint32_t ci = ctx->input_chans, co = ctx->output_chans;
  uint32_t audio_in = ctx->has_validity_bus ? (ci - 1u) : ci;
  int cap_ok = ctx->has_validity_bus ? (int)ca_check_list(in_opt, audio_in, frames, 1) : 1;
  if (ctx->has_validity_bus) {
    if (!cap_ok) { frame0_gap = 1; adsp_gate_mark_gap(&ctx->gate); }
    (void)adsp_s_sh_val_fill((uint32_t *)(void *)ctx->validity_buf, (int64_t)frames,
                             !cap_ok ? 0 : (frame0_gap ? 2 : 1));
  }
  ctx->last_frame0_gap = (uint32_t)frame0_gap;
  if (frame0_gap && ctx->stats) adsp_stat_inc(&ctx->stats->gap_frames_marked);

  uint32_t in_mask = (cap_ok && audio_in > 0u) ? (uint32_t)ca_check_list(in_opt, audio_in, frames, 2) : 0u;
  const float *in_ptrs[ADSP_CA_MAX_CHANS];
  float *out_ptrs[ADSP_CA_MAX_CHANS];
  uint32_t off = 0u;
  while (off < frames) {
    uint32_t rem = frames - off, chunk = (rem > ctx->max_frames) ? ctx->max_frames : rem;
    for (uint32_t c = 0u; c < audio_in; c++)
      in_ptrs[c] = (in_mask & (1u << c)) ? ((const float *)in_opt->buffers[c].data + off) : ctx->zero_in_buf;
    if (ctx->has_validity_bus) in_ptrs[audio_in] = ctx->validity_buf + off;
    for (uint32_t c = 0u; c < ctx->speaker_chans; c++) out_ptrs[c] = (float *)io_data->buffers[c].data + off;
    if (co > ctx->speaker_chans)
      (void)adsp_s_sh_fill_ptrs((uint64_t *)(void *)out_ptrs, (int64_t)(uintptr_t)(ctx->extra_out_buf + off),
                                (int64_t)(co - ctx->speaker_chans), (int64_t)ctx->h_max * 4, (int64_t)ctx->speaker_chans);
    if (ctx->vt.process(ctx->slab, (ci > 0u) ? in_ptrs : NULL, out_ptrs, chunk) != ADSP_OK) {
      if (ctx->stats) adsp_stat_inc(&ctx->stats->chunk_errors);
      ca_zero_range(io_data, ctx->speaker_chans, off, frames);
      adsp_gate_mark_gap(&ctx->gate);
      if (action_flags) {
        if (off == 0u) *action_flags |= ADSP_CA_ACTION_OUTPUT_IS_SILENCE;
        else *action_flags &= ~ADSP_CA_ACTION_OUTPUT_IS_SILENCE;
      }
      if (ctx->stats && off > 0u) adsp_stat_add(&ctx->stats->frames_rendered, (uint64_t)off);
      ca_hook(ctx, ADSP_CA_HOOK_BEFORE_EXIT); adsp_gate_exit(&ctx->gate); ADSP_RT_SCOPE_LEAVE();
      return ADSP_CA_OK;
    }
    off += chunk;
  }
  if (action_flags) *action_flags &= ~ADSP_CA_ACTION_OUTPUT_IS_SILENCE;
  if (ctx->stats) adsp_stat_add(&ctx->stats->frames_rendered, (uint64_t)frames);
  ca_hook(ctx, ADSP_CA_HOOK_BEFORE_EXIT); adsp_gate_exit(&ctx->gate); ADSP_RT_SCOPE_LEAVE();
  return ADSP_CA_OK;
}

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

static int ca_teardown_active(struct adsp_ca_manager *mgr) {
  if (!mgr->active_ctx) return 0;
  struct adsp_ca_ctx *old_ctx = mgr->active_ctx;
  void *old_unit = mgr->active_unit;
  mgr->retired_ctx = old_ctx; mgr->active_ctx = NULL; mgr->active_unit = NULL;
  if (!adsp_gate_close_and_wait(&old_ctx->gate, mgr->quiesce_timeout_ns)) { mgr->failed = 1; return -10; }
  if (old_unit && mgr->ops.stop_unit && mgr->ops.stop_unit(mgr->ops.user, old_unit) != 0) { mgr->failed = 1; return -11; }
  if (old_unit && mgr->ops.dispose_unit && mgr->ops.dispose_unit(mgr->ops.user, old_unit) != 0) { mgr->failed = 1; return -12; }
  adsp_ca_ctx_destroy(mgr->retired_ctx); mgr->retired_ctx = NULL;
  return 0;
}

int adsp_ca_manager_start_or_restart(struct adsp_ca_manager *mgr, const struct adsp_kernel_vtable *vt,
                                     uint32_t sample_rate, adsp_ca_setup_replay_fn replay, void *replay_user) {
  if (!mgr || mgr->failed) return -1;
  if (!adsp_validate_kernel_vtable(vt, mgr->h_max) || sample_rate == 0u) return -2;
  int had_active = (mgr->active_ctx != NULL);
  if (!adsp_producer_pause_and_wait(&mgr->prod_gate, mgr->quiesce_timeout_ns)) { mgr->failed = 1; return -3; }
  if (had_active) { int trc = ca_teardown_active(mgr); if (trc != 0) return trc; }

  uint32_t nb = vt->slab_bytes(), na = vt->slab_align();
  if (!adsp_s_sh_slab_reusable((int64_t)(uintptr_t)mgr->slab, (int64_t)mgr->slab_bytes,
                               (int64_t)mgr->slab_align, (int64_t)nb, (int64_t)na)) {
    if (mgr->slab) {
      adsp_slab_free(mgr->slab, mgr->slab_bytes, mgr->slab_mlocked);
      mgr->slab = NULL; mgr->slab_bytes = mgr->slab_align = 0u; mgr->slab_mlocked = 0;
    }
    if (!(mgr->slab = adsp_slab_alloc(nb, na, &mgr->slab_mlocked))) { adsp_producer_resume(&mgr->prod_gate); return -4; }
    mgr->slab_bytes = nb; mgr->slab_align = na;
  }
  if (vt->init(mgr->slab, sample_rate) != ADSP_OK || vt->prefault(mgr->slab) != ADSP_OK) {
    adsp_producer_resume(&mgr->prod_gate); return -5;
  }
  if (replay && replay(replay_user, vt, mgr->slab, sample_rate) != 0) {
    adsp_producer_resume(&mgr->prod_gate); return -6;
  }
  struct adsp_ca_ctx *nctx = adsp_ca_ctx_create(vt, mgr->slab, sample_rate, mgr->h_max,
                                                mgr->speaker_chans, mgr->has_validity_bus, &mgr->stats);
  if (!nctx) { adsp_producer_resume(&mgr->prod_gate); return -7; }
  adsp_gate_publish_ready(&nctx->gate);

  void *unit = NULL;
  uint32_t eff_rate = sample_rate, eff_max_slice = mgr->h_max;
  if (mgr->ops.create_and_start) {
    int crc = mgr->ops.create_and_start(mgr->ops.user, nctx, sample_rate, mgr->h_max, &eff_rate, &eff_max_slice, &unit);
    if (crc != 0 || eff_rate != sample_rate || eff_max_slice > mgr->h_max) {
      int disposed = (crc != -100) &&
                     (!unit || ((!mgr->ops.stop_unit || mgr->ops.stop_unit(mgr->ops.user, unit) == 0) &&
                                (!mgr->ops.dispose_unit || mgr->ops.dispose_unit(mgr->ops.user, unit) == 0)));
      if (disposed) { adsp_ca_ctx_destroy(nctx); if (mgr->slab) adsp_producer_resume(&mgr->prod_gate); }
      else { mgr->failed = 1; mgr->retired_ctx = nctx; }
      return -8;
    }
  }
  mgr->active_ctx = nctx; mgr->active_unit = unit;
  if (had_active) adsp_stat_inc(&mgr->stats.restarts);
  (void)adsp_gate_open(&nctx->gate);
  adsp_producer_resume(&mgr->prod_gate);
  return 0;
}

int adsp_ca_manager_stop(struct adsp_ca_manager *mgr) {
  if (!mgr || mgr->failed) return -1;
  if (!adsp_producer_pause_and_wait(&mgr->prod_gate, mgr->quiesce_timeout_ns)) { mgr->failed = 1; return -3; }
  return ca_teardown_active(mgr);
}

void adsp_ca_manager_destroy(struct adsp_ca_manager *mgr) {
  if (!mgr) return;
  if (mgr->active_ctx && !mgr->failed) (void)adsp_ca_manager_stop(mgr);
  if (!mgr->failed && !adsp_producer_pause_and_wait(&mgr->prod_gate, mgr->quiesce_timeout_ns)) mgr->failed = 1;
  if (!mgr->failed && mgr->slab) {
    adsp_slab_free(mgr->slab, mgr->slab_bytes, mgr->slab_mlocked);
    mgr->slab = NULL; mgr->slab_bytes = mgr->slab_align = 0u; mgr->slab_mlocked = 0;
  }
}
