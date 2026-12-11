/* ext/audio_rt/android/adsp_aaudio_core.c -- portable C11 AAudio real-time data callback and control-thread
 * stop/wait/close/restart state machine (docs/ALIEN-AUDIO-DSP-DESIGN.md sections 8.2 and 8.6). */
#include "adsp_aaudio.h"

#include <stdlib.h>
#include <string.h>

struct adsp_aa_ctx *adsp_aa_ctx_create(const struct adsp_kernel_vtable *vt, void *slab,
                                       uint32_t sample_rate, uint32_t h_max,
                                       uint32_t speaker_chans, uint32_t has_validity_bus,
                                       struct adsp_shim_stats *stats) {
  if (!adsp_validate_kernel_vtable(vt, h_max) || !slab || sample_rate == 0u) return NULL;
  uint32_t ci = vt->channels_in();
  uint32_t co = vt->channels_out();
  if (ci > ADSP_AA_MAX_CHANS || co > ADSP_AA_MAX_CHANS) return NULL;
  if (speaker_chans == 0u || speaker_chans > co) return NULL;
  if (has_validity_bus && ci == 0u) return NULL;

  struct adsp_aa_ctx *ctx = (struct adsp_aa_ctx *)calloc(1u, sizeof(*ctx));
  if (!ctx) return NULL;

  adsp_gate_init(&ctx->gate);
  __atomic_store_n(&ctx->teardown_req, 0u, __ATOMIC_RELAXED);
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

  ctx->zero_in_buf = (float *)calloc((size_t)h_max * (size_t)(ci > 0u ? ci : 1u), sizeof(float));
  ctx->validity_buf = (float *)calloc((size_t)h_max, sizeof(float));
  ctx->planar_in_buf = (float *)calloc((size_t)h_max * (size_t)(ci > 0u ? ci : 1u), sizeof(float));
  ctx->planar_out_buf = (float *)calloc((size_t)h_max * (size_t)co, sizeof(float));
  if (!ctx->zero_in_buf || !ctx->validity_buf || !ctx->planar_in_buf || !ctx->planar_out_buf) {
    adsp_aa_ctx_destroy(ctx);
    return NULL;
  }
  return ctx;
}

void adsp_aa_ctx_destroy(struct adsp_aa_ctx *ctx) {
  if (!ctx) return;
  free(ctx->zero_in_buf);
  free(ctx->validity_buf);
  free(ctx->planar_in_buf);
  free(ctx->planar_out_buf);
  free(ctx);
}

int adsp_aa_ctx_teardown_requested(const struct adsp_aa_ctx *ctx) {
  if (!ctx) return 0;
  return __atomic_load_n(&ctx->teardown_req, __ATOMIC_ACQUIRE) != 0u ? 1 : 0;
}

/* Single unified STOP routine required by section 8.2: sets teardown_req before returning STOP. */
static inline int32_t aa_stop_with_teardown(struct adsp_aa_ctx *ctx) {
  __atomic_store_n(&ctx->teardown_req, 1u, __ATOMIC_RELEASE);
  return ADSP_AA_STOP;
}

void adsp_aa_error_callback(struct adsp_aa_ctx *ctx, int32_t error_code) {
  (void)error_code;
  if (!ctx) return;
  /* Never close handle from error callback thread; signal control thread via teardown_req (section 8.2). */
  __atomic_store_n(&ctx->teardown_req, 1u, __ATOMIC_RELEASE);
}

static void aa_zero_interleaved(float *dst, uint32_t chans, uint32_t start_frame, uint32_t frames) {
  size_t s = (size_t)start_frame * (size_t)chans;
  size_t e = (size_t)frames * (size_t)chans;
  for (size_t i = s; i < e; i++) dst[i] = 0.0f;
}

int32_t adsp_aa_data_callback_ex(struct adsp_aa_ctx *ctx, const float *in_inter_opt,
                                 void *audio_data, int32_t num_frames) {
  if (!ctx) return ADSP_AA_STOP;

  ADSP_RT_SCOPE_ENTER();

  /* 1. Acquire ready word first; if unset, touch zero samples and stop with teardown_req (section 8.6). */
  if (!adsp_gate_is_ready(&ctx->gate)) {
    if (ctx->stats) adsp_stat_inc(&ctx->stats->callbacks_rejected_unready);
    ADSP_RT_SCOPE_LEAVE();
    return aa_stop_with_teardown(ctx);
  }

  /* 2. Pre-gate validation using ONLY immutable stream-lifetime metadata (zero sample writes). */
  int oversized = 0;
  int bad_buf = 0;
  uint32_t frames = 0u;
  if (num_frames < 0 || (uint32_t)num_frames > ctx->h_max) {
    oversized = 1;
  } else {
    frames = (uint32_t)num_frames;
    if (frames > 0u && (audio_data == NULL || (((uintptr_t)audio_data) & 3u) != 0u)) {
      bad_buf = 1;
    }
  }
  int val_failed = (oversized || bad_buf);

  /* 3. Pass EVERY ready callback through the gate (section 8.2 & 8.6). */
  int took_gap = 0;
  enum adsp_gate_decision dec = adsp_gate_try_enter(&ctx->gate, &took_gap);

  if (dec == ADSP_GATE_HELD) {
    if (ctx->stats) {
      adsp_stat_inc(&ctx->stats->callbacks_rejected_held);
      if (oversized) adsp_stat_inc(&ctx->stats->callbacks_oversized);
      else if (bad_buf) adsp_stat_inc(&ctx->stats->callbacks_bad_buffers);
    }
    if (ctx->test_hook) ctx->test_hook(ctx, ctx->test_hook_user, ADSP_AA_HOOK_AFTER_REJECT);
    ADSP_RT_SCOPE_LEAVE();
    return aa_stop_with_teardown(ctx);
  }

  if (dec == ADSP_GATE_CLOSED) {
    if (ctx->stats) adsp_stat_inc(&ctx->stats->callbacks_rejected_closed);
    if (val_failed) {
      if (ctx->stats) {
        if (oversized) adsp_stat_inc(&ctx->stats->callbacks_oversized);
        else adsp_stat_inc(&ctx->stats->callbacks_bad_buffers);
      }
      if (ctx->test_hook) ctx->test_hook(ctx, ctx->test_hook_user, ADSP_AA_HOOK_AFTER_REJECT);
      ADSP_RT_SCOPE_LEAVE();
      return aa_stop_with_teardown(ctx);
    }
    if (frames > 0u) aa_zero_interleaved((float *)audio_data, ctx->speaker_chans, 0u, frames);
    if (ctx->test_hook) ctx->test_hook(ctx, ctx->test_hook_user, ADSP_AA_HOOK_AFTER_REJECT);
    ADSP_RT_SCOPE_LEAVE();
    return ADSP_AA_CONTINUE;
  }

  /* 4. Admitted (holding B). */
  if (ctx->stats) adsp_stat_inc(&ctx->stats->callbacks_admitted);
  if (ctx->test_hook) ctx->test_hook(ctx, ctx->test_hook_user, ADSP_AA_HOOK_AFTER_ADMIT);

  if (val_failed) {
    if (ctx->stats) {
      if (oversized) adsp_stat_inc(&ctx->stats->callbacks_oversized);
      else adsp_stat_inc(&ctx->stats->callbacks_bad_buffers);
    }
    adsp_gate_mark_gap(&ctx->gate);
    if (ctx->test_hook) ctx->test_hook(ctx, ctx->test_hook_user, ADSP_AA_HOOK_BEFORE_EXIT);
    adsp_gate_exit(&ctx->gate);
    ADSP_RT_SCOPE_LEAVE();
    return aa_stop_with_teardown(ctx);
  }

  /* Zero-frame callback has no frame 0: restore GAP if took_gap (section 8.6). */
  if (frames == 0u) {
    if (took_gap) adsp_gate_mark_gap(&ctx->gate);
    if (ctx->test_hook) ctx->test_hook(ctx, ctx->test_hook_user, ADSP_AA_HOOK_BEFORE_EXIT);
    adsp_gate_exit(&ctx->gate);
    ADSP_RT_SCOPE_LEAVE();
    return ADSP_AA_CONTINUE;
  }

  if (ctx->stats) adsp_shim_stats_record_frames(ctx->stats, frames);
  int frame0_gap = took_gap;

  /* Section 8.5 capture-validity bus: zero-filled/absent capture MUST read 0.0 across ALL frames (H3)! */
  uint32_t ci = ctx->input_chans;
  uint32_t co = ctx->output_chans;
  uint32_t audio_in = ctx->has_validity_bus ? (ci - 1u) : ci;
  int capture_present = (in_inter_opt != NULL && (((uintptr_t)in_inter_opt) & 3u) == 0u);

  if (ctx->has_validity_bus) {
    if (!capture_present) {
      frame0_gap = 1;
      for (uint32_t f = 0u; f < frames; f++) ctx->validity_buf[f] = 0.0f;
      adsp_gate_mark_gap(&ctx->gate);
    } else {
      ctx->validity_buf[0] = frame0_gap ? 0.0f : 1.0f;
      for (uint32_t f = 1u; f < frames; f++) ctx->validity_buf[f] = 1.0f;
    }
  }
  ctx->last_frame0_gap = (uint32_t)frame0_gap;
  if (frame0_gap && ctx->stats) adsp_stat_inc(&ctx->stats->gap_frames_marked);

  /* 5. Bounded chunking into at most ceil(H_max / max_frames) kernel calls (section 8.2). */
  float *out_inter = (float *)audio_data;
  int direct_inter = (!ctx->has_validity_bus && co == ctx->speaker_chans);

  const float *in_ptrs[ADSP_AA_MAX_CHANS];
  float *out_ptrs[ADSP_AA_MAX_CHANS];

  uint32_t off = 0u;
  while (off < frames) {
    uint32_t rem = frames - off;
    uint32_t chunk = (rem > ctx->max_frames) ? ctx->max_frames : rem;
    int32_t rc = ADSP_OK;

    if (direct_inter) {
      const float *in_chunk = (ci > 0u)
                                  ? (capture_present ? (in_inter_opt + (size_t)off * (size_t)ci) : ctx->zero_in_buf)
                                  : NULL;
      rc = ctx->vt.process_interleaved(ctx->slab, in_chunk,
                                       out_inter + (size_t)off * (size_t)ctx->speaker_chans, chunk);
    } else {
      for (uint32_t c = 0u; c < audio_in; c++) {
        if (capture_present) {
          float *dst = ctx->planar_in_buf + (size_t)c * (size_t)ctx->h_max;
          for (uint32_t f = 0u; f < chunk; f++) {
            dst[f] = in_inter_opt[(size_t)(off + f) * (size_t)audio_in + (size_t)c];
          }
          in_ptrs[c] = dst;
        } else {
          in_ptrs[c] = ctx->zero_in_buf;
        }
      }
      if (ctx->has_validity_bus) in_ptrs[audio_in] = ctx->validity_buf + off;
      for (uint32_t c = 0u; c < co; c++) out_ptrs[c] = ctx->planar_out_buf + (size_t)c * (size_t)ctx->h_max;
      rc = ctx->vt.process(ctx->slab, (ci > 0u) ? in_ptrs : NULL, out_ptrs, chunk);
      if (rc == ADSP_OK) {
        for (uint32_t f = 0u; f < chunk; f++) {
          for (uint32_t c = 0u; c < ctx->speaker_chans; c++) {
            out_inter[(size_t)(off + f) * (size_t)ctx->speaker_chans + (size_t)c] = out_ptrs[c][f];
          }
        }
      }
    }

    if (rc != ADSP_OK) {
      if (ctx->stats) adsp_stat_inc(&ctx->stats->chunk_errors);
      /* Keep [0, off), zero [off, frames), mark GAP, return CONTINUE (section 8.2). */
      aa_zero_interleaved(out_inter, ctx->speaker_chans, off, frames);
      adsp_gate_mark_gap(&ctx->gate);
      if (ctx->stats && off > 0u) adsp_stat_add(&ctx->stats->frames_rendered, (uint64_t)off);
      if (ctx->test_hook) ctx->test_hook(ctx, ctx->test_hook_user, ADSP_AA_HOOK_BEFORE_EXIT);
      adsp_gate_exit(&ctx->gate);
      ADSP_RT_SCOPE_LEAVE();
      return ADSP_AA_CONTINUE;
    }
    off += chunk;
  }

  if (ctx->stats) adsp_stat_add(&ctx->stats->frames_rendered, (uint64_t)frames);
  if (ctx->test_hook) ctx->test_hook(ctx, ctx->test_hook_user, ADSP_AA_HOOK_BEFORE_EXIT);
  adsp_gate_exit(&ctx->gate);
  ADSP_RT_SCOPE_LEAVE();
  return ADSP_AA_CONTINUE;
}

int32_t adsp_aa_data_callback(struct adsp_aa_ctx *ctx, void *audio_data, int32_t num_frames) {
  return adsp_aa_data_callback_ex(ctx, NULL, audio_data, num_frames);
}

/* ---- Control-Thread AAudio Lifecycle Manager (sections 8.2 & 8.6) ---- */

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

static int aa_state_is_terminal_stop(int32_t st) {
  return (st == ADSP_AA_STATE_STOPPED || st == ADSP_AA_STATE_DISCONNECTED || st == ADSP_AA_STATE_CLOSED);
}

static int aa_state_skip_stop(int32_t st) {
  return (aa_state_is_terminal_stop(st) || st == ADSP_AA_STATE_OPEN || st == ADSP_AA_STATE_CLOSING);
}

/* Stop, wait until terminal state, and close an AAudio stream handle (section 8.6). Returns 0 on close success. */
static int aa_stop_wait_close_stream(struct adsp_aa_manager *mgr, void *stream) {
  if (!stream) return 0;
  if (mgr->ops.get_state && mgr->ops.request_stop && mgr->ops.wait_for_state_change) {
    int32_t cur = mgr->ops.get_state(mgr->ops.user, stream);
    if (!aa_state_skip_stop(cur)) {
      int need_wait = 0;
      if (cur == ADSP_AA_STATE_STOPPING) {
        need_wait = 1;
      } else {
        int32_t sr = mgr->ops.request_stop(mgr->ops.user, stream);
        if (sr == ADSP_AA_OK) {
          need_wait = 1;
        } else if (sr == ADSP_AA_ERR_DISCONNECTED) {
          need_wait = 0;
        } else if (sr == ADSP_AA_ERR_INVALID_STATE) {
          /* Callback returning STOP can race request_stop() into STOPPING/STOPPED/DISCONNECTED/CLOSED. */
          cur = mgr->ops.get_state(mgr->ops.user, stream);
          if (aa_state_skip_stop(cur)) {
            need_wait = 0;
          } else if (cur == ADSP_AA_STATE_STOPPING) {
            need_wait = 1;
          } else {
            return -11;
          }
        } else {
          return -11;
        }
      }
      if (need_wait) {
        uint64_t t0 = adsp_monotonic_ns();
        uint32_t iter = 0u;
        cur = mgr->ops.get_state(mgr->ops.user, stream);
        while (!aa_state_is_terminal_stop(cur)) {
          uint64_t now = adsp_monotonic_ns();
          uint64_t elapsed = (t0 > 0u && now >= t0) ? (now - t0) : 0u;
          if ((t0 > 0u && now >= t0 && elapsed >= mgr->stop_wait_timeout_ns) ||
              ((t0 == 0u || now < t0) && iter >= 2048u)) {
            return -12;
          }
          int32_t next = cur;
          uint64_t rem_u = (elapsed < mgr->stop_wait_timeout_ns) ? (mgr->stop_wait_timeout_ns - elapsed) : 0u;
          int64_t rem = (rem_u > (uint64_t)INT64_MAX) ? INT64_MAX : (int64_t)rem_u;
          int32_t wr = mgr->ops.wait_for_state_change(mgr->ops.user, stream, cur, &next, rem);
          if (wr == ADSP_AA_ERR_DISCONNECTED) break;
          if (wr != ADSP_AA_OK) return -13;
          cur = next;
          iter++;
        }
      }
    }
  }
  if (mgr->ops.close_stream) {
    if (mgr->ops.close_stream(mgr->ops.user, stream) != ADSP_AA_OK) return -14;
  }
  return 0;
}

/* Section 8.6 AAudio stop -> wait -> close -> context reclamation order. */
static int aa_teardown_active(struct adsp_aa_manager *mgr) {
  if (!mgr->active_ctx) return 0;
  struct adsp_aa_ctx *old_ctx = mgr->active_ctx;
  void *old_stream = mgr->active_stream;

  /* 1. Close gate and wait; timeout ends teardown at once without calling stop/close or freeing! */
  if (!adsp_gate_close_and_wait(&old_ctx->gate, mgr->quiesce_timeout_ns)) {
    mgr->failed = 1;
    mgr->retired_ctx = old_ctx;
    mgr->active_ctx = NULL;
    mgr->active_stream = NULL;
    return -10;
  }

  mgr->retired_ctx = old_ctx;
  mgr->active_ctx = NULL;
  mgr->active_stream = NULL;

  int rc = aa_stop_wait_close_stream(mgr, old_stream);
  if (rc != 0) {
    mgr->failed = 1;
    return rc;
  }

  adsp_aa_ctx_destroy(mgr->retired_ctx);
  mgr->retired_ctx = NULL;
  return 0;
}

/* Abort a newly opened (still gate-CLOSED) stream & context cleanly; marks manager failed if close fails. */
static void aa_abort_new_stream(struct adsp_aa_manager *mgr, void *stream, struct adsp_aa_ctx *nctx) {
  if (stream && aa_stop_wait_close_stream(mgr, stream) != 0) {
    mgr->failed = 1;
    mgr->retired_ctx = nctx;
  } else {
    adsp_aa_ctx_destroy(nctx);
  }
}

int adsp_aa_manager_start_or_restart(struct adsp_aa_manager *mgr, const struct adsp_kernel_vtable *initial_vt,
                                     uint32_t req_rate, adsp_aa_select_kernel_fn selector, void *selector_user,
                                     adsp_aa_setup_replay_fn replay, void *replay_user) {
  if (!mgr || mgr->failed) return -1;
  if (!adsp_validate_kernel_vtable(initial_vt, mgr->h_max) || req_rate == 0u) return -2;

  int had_active = (mgr->active_ctx != NULL);

  if (!adsp_producer_pause_and_wait(&mgr->prod_gate, mgr->quiesce_timeout_ns)) {
    mgr->failed = 1;
    return -3;
  }

  if (had_active) {
    int trc = aa_teardown_active(mgr);
    if (trc != 0) return trc;
  }

  /* Ensure slab matches required size AND alignment (M2). */
  struct adsp_kernel_vtable active_vt = *initial_vt;
  uint32_t need_bytes = active_vt.slab_bytes();
  uint32_t need_align = active_vt.slab_align();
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

  struct adsp_aa_ctx *nctx = adsp_aa_ctx_create(&active_vt, mgr->slab, req_rate, mgr->h_max,
                                                mgr->speaker_chans, mgr->has_validity_bus, &mgr->stats);
  if (!nctx) {
    adsp_producer_resume(&mgr->prod_gate);
    return -5;
  }
  adsp_gate_publish_ready(&nctx->gate);

  /* Section 8.2 & 4.2 exact order: OPEN stream first (without starting!), validate negotiated format/capacity,
   * select per-rate kernel, init + prefault + replay, THEN start stream, THEN open gate last! */
  void *stream = NULL;
  struct adsp_aa_stream_info info;
  memset(&info, 0, sizeof(info));
  if (mgr->ops.open_stream) {
    /* Seed buffer_capacity = 0 so broken ops failing to fill info fail closed (L7). */
    int orc = mgr->ops.open_stream(mgr->ops.user, nctx, req_rate, mgr->speaker_chans,
                                   mgr->h_max, &info, &stream);
    if (orc != 0 || info.format != ADSP_AA_FORMAT_PCM_FLOAT ||
        info.channel_count != (int32_t)mgr->speaker_chans || info.sample_rate <= 0 ||
        info.buffer_capacity <= 0 || (uint32_t)info.buffer_capacity > mgr->h_max) {
      /* Close unstarted stream immediately without ever calling start_stream (section 8.2, M4). */
      if (stream && mgr->ops.close_stream) {
        if (mgr->ops.close_stream(mgr->ops.user, stream) != ADSP_AA_OK) {
          mgr->failed = 1;
          mgr->retired_ctx = nctx;
        } else {
          adsp_aa_ctx_destroy(nctx);
        }
      } else {
        adsp_aa_ctx_destroy(nctx);
      }
      if (!mgr->failed && mgr->slab) adsp_producer_resume(&mgr->prod_gate);
      return -6;
    }
  } else {
    info.format = ADSP_AA_FORMAT_PCM_FLOAT;
    info.sample_rate = (int32_t)req_rate;
    info.channel_count = (int32_t)mgr->speaker_chans;
    info.buffer_capacity = (int32_t)(mgr->h_max < 512u ? mgr->h_max : 512u);
  }

  /* Confirm/re-select per-rate kernel (potentially with a different max_frames or slab size/align!) BEFORE start! */
  uint32_t eff_rate = (uint32_t)info.sample_rate;
  nctx->sample_rate = eff_rate;
  if (selector) {
    struct adsp_kernel_vtable sel_vt;
    if (selector(selector_user, eff_rate, &sel_vt) != 0 || !adsp_validate_kernel_vtable(&sel_vt, mgr->h_max) ||
        sel_vt.channels_in() != initial_vt->channels_in() ||
        sel_vt.channels_out() != initial_vt->channels_out()) {
      aa_abort_new_stream(mgr, stream, nctx);
      if (!mgr->failed && mgr->slab) adsp_producer_resume(&mgr->prod_gate);
      return -7;
    }
    active_vt = sel_vt;
    uint32_t nb2 = active_vt.slab_bytes();
    uint32_t na2 = active_vt.slab_align();
    if (nb2 != mgr->slab_bytes || mgr->slab_align < na2 ||
        (((uintptr_t)mgr->slab & ((uintptr_t)na2 - 1u)) != 0u)) {
      int new_mlocked = 0;
      void *new_slab = adsp_slab_alloc(nb2, na2, &new_mlocked);
      if (!new_slab) {
        aa_abort_new_stream(mgr, stream, nctx);
        if (!mgr->failed && mgr->slab) adsp_producer_resume(&mgr->prod_gate);
        return -8;
      }
      adsp_slab_free(mgr->slab, mgr->slab_bytes, mgr->slab_mlocked);
      mgr->slab = new_slab;
      mgr->slab_bytes = nb2;
      mgr->slab_align = na2;
      mgr->slab_mlocked = new_mlocked;
    }
    nctx->vt = active_vt;
    nctx->slab = mgr->slab;
    nctx->max_frames = active_vt.max_frames();
  }

  /* Section 4.2 step 7 restart order: init -> prefault -> replay setup BEFORE starting stream! */
  if (active_vt.init(mgr->slab, eff_rate) != ADSP_OK || active_vt.prefault(mgr->slab) != ADSP_OK ||
      (replay && replay(replay_user, &active_vt, mgr->slab, eff_rate) != 0)) {
    aa_abort_new_stream(mgr, stream, nctx);
    if (!mgr->failed && mgr->slab) adsp_producer_resume(&mgr->prod_gate);
    return -9;
  }

  /* Now start the validated, initialized stream (M4). */
  if (stream && mgr->ops.start_stream) {
    if (mgr->ops.start_stream(mgr->ops.user, stream) != ADSP_AA_OK) {
      aa_abort_new_stream(mgr, stream, nctx);
      if (!mgr->failed && mgr->slab) adsp_producer_resume(&mgr->prod_gate);
      return -15;
    }
  }

  mgr->last_info = info;
  mgr->active_ctx = nctx;
  mgr->active_stream = stream;
  if (had_active) adsp_stat_inc(&mgr->stats.restarts);

  /* Opening the gate (release store OPEN | GAP) publishes kernel/slab setup as FINAL step (section 8.6). */
  (void)adsp_gate_open(&nctx->gate);
  adsp_producer_resume(&mgr->prod_gate);
  return 0;
}

int adsp_aa_manager_poll_teardown(struct adsp_aa_manager *mgr, const struct adsp_kernel_vtable *fallback_vt,
                                  uint32_t req_rate, adsp_aa_select_kernel_fn selector, void *selector_user,
                                  adsp_aa_setup_replay_fn replay, void *replay_user) {
  if (!mgr || mgr->failed || !mgr->active_ctx) return 0;
  /* Ignore requests on a context whose gate was already closed for retirement (section 8.2). */
  if (adsp_gate_is_closed_req(&mgr->active_ctx->gate)) return 0;
  if (!adsp_aa_ctx_teardown_requested(mgr->active_ctx)) return 0;
  int rc = adsp_aa_manager_start_or_restart(mgr, fallback_vt, req_rate, selector, selector_user,
                                            replay, replay_user);
  return (rc == 0) ? 1 : rc;
}

int adsp_aa_manager_stop(struct adsp_aa_manager *mgr) {
  if (!mgr || mgr->failed) return -1;
  /* Final stop pauses producer and leaves PAUSE_REQ set so destroy() can never race a resumed producer (H1). */
  if (!adsp_producer_pause_and_wait(&mgr->prod_gate, mgr->quiesce_timeout_ns)) {
    mgr->failed = 1;
    return -3;
  }
  return aa_teardown_active(mgr);
}

void adsp_aa_manager_destroy(struct adsp_aa_manager *mgr) {
  if (!mgr) return;
  if (mgr->active_ctx && !mgr->failed) {
    (void)adsp_aa_manager_stop(mgr);
  }
  /* Always confirm producer is quiescent BEFORE freeing slab (H1; section 8.6). */
  if (!mgr->failed && !adsp_producer_pause_and_wait(&mgr->prod_gate, mgr->quiesce_timeout_ns)) {
    mgr->failed = 1;
  }
  if (!mgr->failed && mgr->slab) {
    adsp_slab_free(mgr->slab, mgr->slab_bytes, mgr->slab_mlocked);
    mgr->slab = NULL;
    mgr->slab_bytes = 0u;
    mgr->slab_align = 0u;
    mgr->slab_mlocked = 0;
  }
}
