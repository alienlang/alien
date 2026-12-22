/* ext/audio_rt/android/adsp_aaudio_core.c -- Thin C11 AAudio RT callback & lifecycle boundary
 * delegating validation, buffer conversion, validity-bus fill, and stop/wait state transitions
 * to Typed Alien-S (`ext/audio_rt/native/adsp_shim_leaf_s.aln`). */
#include "adsp_aaudio.h"
#include "../native/adsp_shim_leaf_s.h"
#include <stdlib.h>
#include <string.h>

_Static_assert(sizeof(void *) == 8 && sizeof(float) == 4 &&
                   sizeof(struct adsp_aa_stream_info) == 36 &&
                   offsetof(struct adsp_aa_stream_info, format) == 0 &&
                   offsetof(struct adsp_aa_stream_info, sample_rate) == 4 &&
                   offsetof(struct adsp_aa_stream_info, channel_count) == 8 &&
                   offsetof(struct adsp_aa_stream_info, buffer_capacity) == 24 &&
                   ADSP_AA_MAX_CHANS == 32u && ADSP_AA_FORMAT_PCM_FLOAT == 2 &&
                   ADSP_AA_OK == 0 && ADSP_AA_ERR_DISCONNECTED == -899 && ADSP_AA_ERR_INVALID_STATE == -895 &&
                   ADSP_AA_STATE_OPEN == 2 && ADSP_AA_STATE_STOPPING == 9 && ADSP_AA_STATE_STOPPED == 10 &&
                   ADSP_AA_STATE_CLOSING == 11 && ADSP_AA_STATE_CLOSED == 12 && ADSP_AA_STATE_DISCONNECTED == 13,
               "adsp_aaudio_core ABI layout/constant mismatch");

struct adsp_aa_ctx *adsp_aa_ctx_create(const struct adsp_kernel_vtable *vt, void *slab,
                                       uint32_t sample_rate, uint32_t h_max,
                                       uint32_t speaker_chans, uint32_t has_validity_bus,
                                       struct adsp_shim_stats *stats) {
  if (!adsp_validate_kernel_vtable(vt, h_max) || !slab) return NULL;
  uint32_t ci = vt->channels_in(), co = vt->channels_out();
  if (!adsp_s_sh_core_cfg_ok((int64_t)ci, (int64_t)co, (int64_t)speaker_chans,
                             (int64_t)(has_validity_bus != 0u), (int64_t)sample_rate)) return NULL;
  struct adsp_aa_ctx *ctx = (struct adsp_aa_ctx *)calloc(1u, sizeof(*ctx));
  if (!ctx) return NULL;
  adsp_gate_init(&ctx->gate);
  __atomic_store_n(&ctx->teardown_req, 0u, __ATOMIC_RELAXED);
  ctx->h_max = h_max; ctx->speaker_chans = speaker_chans;
  ctx->input_chans = ci; ctx->output_chans = co;
  ctx->has_validity_bus = has_validity_bus ? 1u : 0u;
  ctx->sample_rate = sample_rate; ctx->vt = *vt; ctx->slab = slab;
  ctx->max_frames = vt->max_frames(); ctx->stats = stats;
  size_t in_n = (size_t)h_max * (size_t)(ci > 0u ? ci : 1u);
  ctx->zero_in_buf = (float *)calloc(in_n, sizeof(float));
  ctx->validity_buf = (float *)calloc((size_t)h_max, sizeof(float));
  ctx->planar_in_buf = (float *)calloc(in_n, sizeof(float));
  ctx->planar_out_buf = (float *)calloc((size_t)h_max * (size_t)co, sizeof(float));
  if (!ctx->zero_in_buf || !ctx->validity_buf || !ctx->planar_in_buf || !ctx->planar_out_buf) {
    adsp_aa_ctx_destroy(ctx); return NULL;
  }
  return ctx;
}

void adsp_aa_ctx_destroy(struct adsp_aa_ctx *ctx) {
  if (!ctx) return;
  free(ctx->zero_in_buf); free(ctx->validity_buf); free(ctx->planar_in_buf); free(ctx->planar_out_buf); free(ctx);
}

int adsp_aa_ctx_teardown_requested(const struct adsp_aa_ctx *ctx) {
  return (ctx && __atomic_load_n(&ctx->teardown_req, __ATOMIC_ACQUIRE) != 0u) ? 1 : 0;
}

static inline int32_t aa_stop_with_teardown(struct adsp_aa_ctx *ctx) {
  __atomic_store_n(&ctx->teardown_req, 1u, __ATOMIC_RELEASE);
  return ADSP_AA_STOP;
}

void adsp_aa_error_callback(struct adsp_aa_ctx *ctx, int32_t error_code) {
  (void)error_code;
  if (ctx) __atomic_store_n(&ctx->teardown_req, 1u, __ATOMIC_RELEASE);
}

static inline void aa_record_val_err(struct adsp_shim_stats *st, int ve) {
  if (!st || ve == 0) return;
  adsp_stat_inc(ve == 1 ? &st->callbacks_oversized : &st->callbacks_bad_buffers);
}

static inline void aa_hook(struct adsp_aa_ctx *ctx, uint32_t stage) {
  if (ctx->test_hook) ctx->test_hook(ctx, ctx->test_hook_user, stage);
}

int32_t adsp_aa_data_callback_ex(struct adsp_aa_ctx *ctx, const float *in_inter_opt,
                                 void *audio_data, int32_t num_frames) {
  if (!ctx) return ADSP_AA_STOP;
  ADSP_RT_SCOPE_ENTER();
  if (!adsp_gate_is_ready(&ctx->gate)) {
    if (ctx->stats) adsp_stat_inc(&ctx->stats->callbacks_rejected_unready);
    ADSP_RT_SCOPE_LEAVE();
    return aa_stop_with_teardown(ctx);
  }
  int ve = (int)adsp_s_sh_aa_validate_cb((int64_t)num_frames, (int64_t)ctx->h_max, (int64_t)(uintptr_t)audio_data);
  uint32_t frames = (ve == 0) ? (uint32_t)num_frames : 0u;
  int took_gap = 0;
  enum adsp_gate_decision dec = adsp_gate_try_enter(&ctx->gate, &took_gap);
  if (dec == ADSP_GATE_HELD) {
    if (ctx->stats) { adsp_stat_inc(&ctx->stats->callbacks_rejected_held); aa_record_val_err(ctx->stats, ve); }
    aa_hook(ctx, ADSP_AA_HOOK_AFTER_REJECT); ADSP_RT_SCOPE_LEAVE();
    return aa_stop_with_teardown(ctx);
  }
  if (dec == ADSP_GATE_CLOSED) {
    if (ctx->stats) adsp_stat_inc(&ctx->stats->callbacks_rejected_closed);
    if (ve != 0) {
      aa_record_val_err(ctx->stats, ve); aa_hook(ctx, ADSP_AA_HOOK_AFTER_REJECT);
      ADSP_RT_SCOPE_LEAVE(); return aa_stop_with_teardown(ctx);
    }
    if (frames > 0u) (void)adsp_s_sh_zero_u32((uint32_t *)audio_data, 0, (int64_t)frames * (int64_t)ctx->speaker_chans);
    aa_hook(ctx, ADSP_AA_HOOK_AFTER_REJECT); ADSP_RT_SCOPE_LEAVE();
    return ADSP_AA_CONTINUE;
  }
  if (ctx->stats) adsp_stat_inc(&ctx->stats->callbacks_admitted);
  aa_hook(ctx, ADSP_AA_HOOK_AFTER_ADMIT);
  if (ve != 0) {
    aa_record_val_err(ctx->stats, ve); adsp_gate_mark_gap(&ctx->gate);
    aa_hook(ctx, ADSP_AA_HOOK_BEFORE_EXIT); adsp_gate_exit(&ctx->gate); ADSP_RT_SCOPE_LEAVE();
    return aa_stop_with_teardown(ctx);
  }
  if (frames == 0u) {
    if (took_gap) adsp_gate_mark_gap(&ctx->gate);
    aa_hook(ctx, ADSP_AA_HOOK_BEFORE_EXIT); adsp_gate_exit(&ctx->gate); ADSP_RT_SCOPE_LEAVE();
    return ADSP_AA_CONTINUE;
  }
  if (ctx->stats) adsp_shim_stats_record_frames(ctx->stats, frames);
  int frame0_gap = took_gap;
  uint32_t ci = ctx->input_chans, co = ctx->output_chans;
  uint32_t audio_in = ctx->has_validity_bus ? (ci - 1u) : ci;
  int cap_ok = (in_inter_opt != NULL && (((uintptr_t)in_inter_opt) & 3u) == 0u);
  if (ctx->has_validity_bus) {
    if (!cap_ok) { frame0_gap = 1; adsp_gate_mark_gap(&ctx->gate); }
    (void)adsp_s_sh_val_fill((uint32_t *)(void *)ctx->validity_buf, (int64_t)frames,
                             !cap_ok ? 0 : (frame0_gap ? 2 : 1));
  }
  ctx->last_frame0_gap = (uint32_t)frame0_gap;
  if (frame0_gap && ctx->stats) adsp_stat_inc(&ctx->stats->gap_frames_marked);

  float *out_inter = (float *)audio_data;
  int direct_inter = (!ctx->has_validity_bus && co == ctx->speaker_chans);
  const float *in_ptrs[ADSP_AA_MAX_CHANS];
  float *out_ptrs[ADSP_AA_MAX_CHANS];
  uint32_t off = 0u;
  while (off < frames) {
    uint32_t rem = frames - off, chunk = (rem > ctx->max_frames) ? ctx->max_frames : rem;
    int32_t rc = ADSP_OK;
    if (direct_inter) {
      const float *in_ch = (ci > 0u) ? (cap_ok ? (in_inter_opt + (size_t)off * (size_t)ci) : ctx->zero_in_buf) : NULL;
      rc = ctx->vt.process_interleaved(ctx->slab, in_ch, out_inter + (size_t)off * (size_t)ctx->speaker_chans, chunk);
    } else {
      if (audio_in > 0u) {
        if (cap_ok) {
          (void)adsp_s_sh_deinterleave((uint32_t *)(void *)ctx->planar_in_buf, (const uint32_t *)(const void *)in_inter_opt,
                                       (int64_t)audio_in | ((int64_t)ctx->h_max << 32),
                                       (int64_t)chunk | ((int64_t)off << 32));
          (void)adsp_s_sh_fill_ptrs((uint64_t *)(void *)in_ptrs, (int64_t)(uintptr_t)ctx->planar_in_buf,
                                    (int64_t)audio_in, (int64_t)ctx->h_max * 4, 0);
        } else {
          (void)adsp_s_sh_fill_ptrs((uint64_t *)(void *)in_ptrs, (int64_t)(uintptr_t)ctx->zero_in_buf,
                                    (int64_t)audio_in, 0, 0);
        }
      }
      if (ctx->has_validity_bus) in_ptrs[audio_in] = ctx->validity_buf + off;
      (void)adsp_s_sh_fill_ptrs((uint64_t *)(void *)out_ptrs, (int64_t)(uintptr_t)ctx->planar_out_buf,
                                (int64_t)co, (int64_t)ctx->h_max * 4, 0);
      rc = ctx->vt.process(ctx->slab, (ci > 0u) ? in_ptrs : NULL, out_ptrs, chunk);
      if (rc == ADSP_OK)
        (void)adsp_s_sh_interleave((uint32_t *)(void *)out_inter, (const uint32_t *)(const void *)ctx->planar_out_buf,
                                   (int64_t)ctx->speaker_chans | ((int64_t)ctx->h_max << 32),
                                   (int64_t)chunk | ((int64_t)off << 32));
    }
    if (rc != ADSP_OK) {
      if (ctx->stats) adsp_stat_inc(&ctx->stats->chunk_errors);
      (void)adsp_s_sh_zero_u32((uint32_t *)(void *)out_inter, (int64_t)off * (int64_t)ctx->speaker_chans,
                               (int64_t)(frames - off) * (int64_t)ctx->speaker_chans);
      adsp_gate_mark_gap(&ctx->gate);
      if (ctx->stats && off > 0u) adsp_stat_add(&ctx->stats->frames_rendered, (uint64_t)off);
      aa_hook(ctx, ADSP_AA_HOOK_BEFORE_EXIT); adsp_gate_exit(&ctx->gate); ADSP_RT_SCOPE_LEAVE();
      return ADSP_AA_CONTINUE;
    }
    off += chunk;
  }
  if (ctx->stats) adsp_stat_add(&ctx->stats->frames_rendered, (uint64_t)frames);
  aa_hook(ctx, ADSP_AA_HOOK_BEFORE_EXIT); adsp_gate_exit(&ctx->gate); ADSP_RT_SCOPE_LEAVE();
  return ADSP_AA_CONTINUE;
}

int32_t adsp_aa_data_callback(struct adsp_aa_ctx *ctx, void *audio_data, int32_t num_frames) {
  return adsp_aa_data_callback_ex(ctx, NULL, audio_data, num_frames);
}

void adsp_aa_manager_init(struct adsp_aa_manager *mgr, const struct adsp_aa_platform_ops *ops,
                          uint32_t h_max, uint32_t speaker_chans, uint32_t has_validity_bus,
                          uint64_t quiesce_timeout_ns, uint64_t stop_wait_timeout_ns) {
  if (!mgr) return;
  memset(mgr, 0, sizeof(*mgr));
  if (ops) mgr->ops = *ops;
  adsp_producer_gate_init(&mgr->prod_gate);
  adsp_shim_stats_init(&mgr->stats);
  mgr->h_max = (h_max > 0u) ? h_max : ADSP_DEFAULT_H_MAX;
  mgr->speaker_chans = speaker_chans;
  mgr->has_validity_bus = has_validity_bus ? 1u : 0u;
  mgr->quiesce_timeout_ns = (quiesce_timeout_ns > 0u) ? quiesce_timeout_ns : 500000000ull;
  mgr->stop_wait_timeout_ns = (stop_wait_timeout_ns > 0u) ? stop_wait_timeout_ns : 1000000000ull;
}

static int aa_stop_wait_close_stream(struct adsp_aa_manager *mgr, void *stream) {
  if (!stream) return 0;
  if (mgr->ops.get_state && mgr->ops.request_stop && mgr->ops.wait_for_state_change) {
    int32_t cur = mgr->ops.get_state(mgr->ops.user, stream);
    int64_t step = adsp_s_sh_aa_stop_step((int64_t)cur, 0, 0);
    if (step == 2) {
      int32_t sr = mgr->ops.request_stop(mgr->ops.user, stream);
      if (sr == ADSP_AA_ERR_INVALID_STATE) cur = mgr->ops.get_state(mgr->ops.user, stream);
      step = adsp_s_sh_aa_stop_step((int64_t)cur, (int64_t)sr, 1);
      if (step < 0) return (int)step;
    }
    if (step == 1) {
      uint64_t t0 = adsp_monotonic_ns();
      uint32_t iter = 0u;
      cur = mgr->ops.get_state(mgr->ops.user, stream);
      while (!adsp_s_sh_aa_stop_step((int64_t)cur, 0, 2)) {
        int64_t rem = adsp_s_sh_aa_wait_rem((int64_t)t0, (int64_t)adsp_monotonic_ns(),
                                            (int64_t)mgr->stop_wait_timeout_ns, (int64_t)iter);
        if (rem < 0) return (int)rem;
        int32_t next = cur;
        int32_t wr = mgr->ops.wait_for_state_change(mgr->ops.user, stream, cur, &next, rem);
        if (wr == ADSP_AA_ERR_DISCONNECTED) break;
        if (wr != ADSP_AA_OK) return -13;
        cur = next; iter++;
      }
    }
  }
  return (mgr->ops.close_stream && mgr->ops.close_stream(mgr->ops.user, stream) != ADSP_AA_OK) ? -14 : 0;
}

static int aa_teardown_active(struct adsp_aa_manager *mgr) {
  if (!mgr->active_ctx) return 0;
  struct adsp_aa_ctx *old_ctx = mgr->active_ctx;
  void *old_stream = mgr->active_stream;
  mgr->retired_ctx = old_ctx; mgr->active_ctx = NULL; mgr->active_stream = NULL;
  if (!adsp_gate_close_and_wait(&old_ctx->gate, mgr->quiesce_timeout_ns)) { mgr->failed = 1; return -10; }
  int rc = aa_stop_wait_close_stream(mgr, old_stream);
  if (rc != 0) { mgr->failed = 1; return rc; }
  adsp_aa_ctx_destroy(mgr->retired_ctx); mgr->retired_ctx = NULL;
  return 0;
}

static void aa_abort_new_stream(struct adsp_aa_manager *mgr, void *stream, struct adsp_aa_ctx *nctx, int unstarted) {
  int close_err = 0;
  if (stream) {
    close_err = unstarted ? (mgr->ops.close_stream && mgr->ops.close_stream(mgr->ops.user, stream) != ADSP_AA_OK)
                          : (aa_stop_wait_close_stream(mgr, stream) != 0);
  }
  if (close_err) { mgr->failed = 1; mgr->retired_ctx = nctx; }
  else adsp_aa_ctx_destroy(nctx);
  if (!mgr->failed && mgr->slab) adsp_producer_resume(&mgr->prod_gate);
}

static int aa_ensure_slab(struct adsp_aa_manager *mgr, const struct adsp_kernel_vtable *vt, int preserve_old) {
  uint32_t nb = vt->slab_bytes(), na = vt->slab_align();
  if (adsp_s_sh_slab_reusable((int64_t)(uintptr_t)mgr->slab, (int64_t)mgr->slab_bytes,
                              (int64_t)mgr->slab_align, (int64_t)nb, (int64_t)na)) return 0;
  if (!preserve_old && mgr->slab) {
    adsp_slab_free(mgr->slab, mgr->slab_bytes, mgr->slab_mlocked);
    mgr->slab = NULL; mgr->slab_bytes = mgr->slab_align = 0u; mgr->slab_mlocked = 0;
  }
  int mlocked = 0;
  void *ns = adsp_slab_alloc(nb, na, &mlocked);
  if (!ns) return -1;
  if (preserve_old && mgr->slab) adsp_slab_free(mgr->slab, mgr->slab_bytes, mgr->slab_mlocked);
  mgr->slab = ns; mgr->slab_bytes = nb; mgr->slab_align = na; mgr->slab_mlocked = mlocked;
  return 0;
}

int adsp_aa_manager_start_or_restart(struct adsp_aa_manager *mgr, const struct adsp_kernel_vtable *initial_vt,
                                     uint32_t req_rate, adsp_aa_select_kernel_fn selector, void *selector_user,
                                     adsp_aa_setup_replay_fn replay, void *replay_user) {
  if (!mgr || mgr->failed) return -1;
  if (!adsp_validate_kernel_vtable(initial_vt, mgr->h_max) || req_rate == 0u) return -2;
  int had_active = (mgr->active_ctx != NULL);
  if (!adsp_producer_pause_and_wait(&mgr->prod_gate, mgr->quiesce_timeout_ns)) { mgr->failed = 1; return -3; }
  if (had_active) { int trc = aa_teardown_active(mgr); if (trc != 0) return trc; }
  struct adsp_kernel_vtable active_vt = *initial_vt;
  if (aa_ensure_slab(mgr, &active_vt, 0) != 0) { adsp_producer_resume(&mgr->prod_gate); return -4; }
  struct adsp_aa_ctx *nctx = adsp_aa_ctx_create(&active_vt, mgr->slab, req_rate, mgr->h_max,
                                                mgr->speaker_chans, mgr->has_validity_bus, &mgr->stats);
  if (!nctx) { adsp_producer_resume(&mgr->prod_gate); return -5; }
  adsp_gate_publish_ready(&nctx->gate);

  void *stream = NULL;
  struct adsp_aa_stream_info info;
  memset(&info, 0, sizeof(info));
  if (mgr->ops.open_stream) {
    int orc = mgr->ops.open_stream(mgr->ops.user, nctx, req_rate, mgr->speaker_chans, mgr->h_max, &info, &stream);
    if (orc != 0 || !adsp_s_sh_aa_stream_info_ok((const uint8_t *)&info, (int64_t)sizeof(info),
                                                 (int64_t)mgr->speaker_chans, (int64_t)mgr->h_max)) {
      aa_abort_new_stream(mgr, stream, nctx, 1); return -6;
    }
  } else {
    info.format = ADSP_AA_FORMAT_PCM_FLOAT; info.sample_rate = (int32_t)req_rate;
    info.channel_count = (int32_t)mgr->speaker_chans;
    info.buffer_capacity = (int32_t)(mgr->h_max < 512u ? mgr->h_max : 512u);
  }
  uint32_t eff_rate = (uint32_t)info.sample_rate;
  nctx->sample_rate = eff_rate;
  if (selector) {
    struct adsp_kernel_vtable sel_vt;
    if (selector(selector_user, eff_rate, &sel_vt) != 0 || !adsp_validate_kernel_vtable(&sel_vt, mgr->h_max) ||
        sel_vt.channels_in() != initial_vt->channels_in() || sel_vt.channels_out() != initial_vt->channels_out()) {
      aa_abort_new_stream(mgr, stream, nctx, 0); return -7;
    }
    active_vt = sel_vt;
    if (aa_ensure_slab(mgr, &active_vt, 1) != 0) { aa_abort_new_stream(mgr, stream, nctx, 0); return -8; }
    nctx->vt = active_vt; nctx->slab = mgr->slab; nctx->max_frames = active_vt.max_frames();
  }
  if (active_vt.init(mgr->slab, eff_rate) != ADSP_OK || active_vt.prefault(mgr->slab) != ADSP_OK ||
      (replay && replay(replay_user, &active_vt, mgr->slab, eff_rate) != 0)) {
    aa_abort_new_stream(mgr, stream, nctx, 0); return -9;
  }
  if (stream && mgr->ops.start_stream && mgr->ops.start_stream(mgr->ops.user, stream) != ADSP_AA_OK) {
    aa_abort_new_stream(mgr, stream, nctx, 0); return -15;
  }
  mgr->last_info = info; mgr->active_ctx = nctx; mgr->active_stream = stream;
  if (had_active) adsp_stat_inc(&mgr->stats.restarts);
  (void)adsp_gate_open(&nctx->gate);
  adsp_producer_resume(&mgr->prod_gate);
  return 0;
}

int adsp_aa_manager_poll_teardown(struct adsp_aa_manager *mgr, const struct adsp_kernel_vtable *fallback_vt,
                                  uint32_t req_rate, adsp_aa_select_kernel_fn selector, void *selector_user,
                                  adsp_aa_setup_replay_fn replay, void *replay_user) {
  if (!mgr || mgr->failed || !mgr->active_ctx || adsp_gate_is_closed_req(&mgr->active_ctx->gate) ||
      !adsp_aa_ctx_teardown_requested(mgr->active_ctx)) return 0;
  int rc = adsp_aa_manager_start_or_restart(mgr, fallback_vt, req_rate, selector, selector_user, replay, replay_user);
  return (rc == 0) ? 1 : rc;
}

int adsp_aa_manager_stop(struct adsp_aa_manager *mgr) {
  if (!mgr || mgr->failed) return -1;
  if (!adsp_producer_pause_and_wait(&mgr->prod_gate, mgr->quiesce_timeout_ns)) { mgr->failed = 1; return -3; }
  return aa_teardown_active(mgr);
}

void adsp_aa_manager_destroy(struct adsp_aa_manager *mgr) {
  if (!mgr) return;
  if (mgr->active_ctx && !mgr->failed) (void)adsp_aa_manager_stop(mgr);
  if (!mgr->failed && !adsp_producer_pause_and_wait(&mgr->prod_gate, mgr->quiesce_timeout_ns)) mgr->failed = 1;
  if (!mgr->failed && mgr->slab) {
    adsp_slab_free(mgr->slab, mgr->slab_bytes, mgr->slab_mlocked);
    mgr->slab = NULL; mgr->slab_bytes = mgr->slab_align = 0u; mgr->slab_mlocked = 0;
  }
}
