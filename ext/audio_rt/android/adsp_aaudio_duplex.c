/* ext/audio_rt/android/adsp_aaudio_duplex.c -- Thin C11 Android AAudio full-duplex boundary
 * delegating validation, xrun/drift planning, validity assembly, and buffer conversion to
 * Typed Alien-S (`ext/audio_rt/native/adsp_shim_leaf_s.aln`). */
#include "adsp_aaudio_duplex.h"
#include "../native/adsp_shim_leaf_s.h"
#include <stddef.h>
#include <stdlib.h>
#include <string.h>

_Static_assert(sizeof(void *) == 8 && sizeof(float) == 4 &&
                   sizeof(struct adsp_spsc_fifo) == 384 &&
                   offsetof(struct adsp_spsc_fifo, buf) == 0 &&
                   offsetof(struct adsp_spsc_fifo, cap_frames) == 8 &&
                   offsetof(struct adsp_spsc_fifo, chans) == 12 &&
                   offsetof(struct adsp_spsc_fifo, mask) == 16 &&
                   ADSP_DEFAULT_H_MAX == 4096u && ADSP_AA_MAX_CHANS == 32u,
               "adsp_aaudio_duplex ABI layout/constant mismatch");

static inline void aa_dup_add(uint64_t *p, uint64_t d) {
  if (p && d > 0u) adsp_stat_add(p, d);
}

static int aa_dup_fifo_ok(const struct adsp_spsc_fifo *f, uint32_t chans, uint32_t lo, uint32_t hi) {
  if (!f) return 0;
  uint32_t wr = __atomic_load_n(&f->wr_idx, __ATOMIC_ACQUIRE);
  uint32_t rd = __atomic_load_n(&f->rd_idx, __ATOMIC_ACQUIRE);
  return (int)adsp_s_sh_fifo_ok((const uint8_t *)f, (int64_t)sizeof(*f), (int64_t)chans,
                                (int64_t)((uint64_t)wr | ((uint64_t)rd << 32)), (int64_t)lo, (int64_t)hi);
}

static inline int32_t duplex_stop(struct adsp_aa_duplex_ctx *ctx) {
  __atomic_store_n(&ctx->teardown_req, 1u, __ATOMIC_RELEASE);
  return ADSP_AA_STOP;
}

int adsp_aa_duplex_ctx_init(struct adsp_aa_duplex_ctx *ctx, const struct adsp_kernel_vtable *vt, void *slab,
                            uint32_t sample_rate, uint32_t h_max, uint32_t cap_chans, uint32_t far_chans,
                            uint32_t spk_chans, uint32_t send_chans, void *in_stream,
                            const struct adsp_aa_input_ops *in_ops, uint32_t input_capacity,
                            uint32_t fifo_low_water, uint32_t fifo_high_water,
                            struct adsp_spsc_fifo *cap_fifo, struct adsp_spsc_fifo *far_fifo,
                            struct adsp_spsc_fifo *send_fifo, struct adsp_shim_stats *stats,
                            struct adsp_aa_duplex_account *acct) {
  if (!ctx || !vt || !slab || !in_ops || !in_ops->read_nonblocking || !cap_fifo || !far_fifo || !send_fifo) return -1;
  if (!adsp_validate_kernel_vtable(vt, h_max)) return -1;
  uint64_t dims = (uint64_t)(cap_chans & 255u) | ((uint64_t)(far_chans & 255u) << 8) |
                  ((uint64_t)(spk_chans & 255u) << 16) | ((uint64_t)(send_chans & 255u) << 24);
  if ((cap_chans | far_chans | spk_chans | send_chans) > 255u) return -1;
  uint64_t vt_io = (uint64_t)vt->channels_in() | ((uint64_t)vt->channels_out() << 32);
  if (!adsp_s_sh_duplex_cfg_ok((int64_t)dims, (int64_t)vt_io, (int64_t)h_max, (int64_t)sample_rate, (int64_t)input_capacity))
    return -1;
  if (cap_fifo == far_fifo || cap_fifo == send_fifo || far_fifo == send_fifo ||
      !aa_dup_fifo_ok(cap_fifo, cap_chans, fifo_low_water, fifo_high_water) ||
      !aa_dup_fifo_ok(far_fifo, far_chans, 0u, 0u) || !aa_dup_fifo_ok(send_fifo, send_chans, 0u, 0u)) return -1;

  memset(ctx, 0, sizeof(*ctx));
  adsp_gate_init(&ctx->gate);
  ctx->h_max = h_max; ctx->cap_chans = cap_chans; ctx->far_chans = far_chans;
  ctx->spk_chans = spk_chans; ctx->send_chans = send_chans;
  ctx->input_capacity = (input_capacity > 0u) ? input_capacity : h_max;
  ctx->fifo_low_water = fifo_low_water; ctx->fifo_high_water = fifo_high_water;
  ctx->vt = *vt; ctx->slab = slab; ctx->max_frames = vt->max_frames(); ctx->sample_rate = sample_rate;
  ctx->in_stream = in_stream; ctx->in_ops = *in_ops;
  ctx->cap_fifo = cap_fifo; ctx->far_fifo = far_fifo; ctx->send_fifo = send_fifo;
  ctx->stats = stats; ctx->acct = acct;

  ctx->read_ilv_buf = (float *)calloc((size_t)cap_chans * h_max, sizeof(float));
  ctx->cap_ilv_buf  = (float *)calloc((size_t)cap_chans * h_max, sizeof(float));
  ctx->cap_buf      = (float *)calloc((size_t)cap_chans * h_max, sizeof(float));
  ctx->far_ilv_buf  = (float *)calloc((size_t)far_chans * h_max, sizeof(float));
  ctx->far_buf      = (float *)calloc((size_t)far_chans * h_max, sizeof(float));
  ctx->val_buf      = (float *)calloc(h_max, sizeof(float));
  ctx->spk_buf      = (float *)calloc((size_t)spk_chans * h_max, sizeof(float));
  ctx->send_buf     = (float *)calloc((size_t)send_chans * h_max, sizeof(float));
  ctx->send_ilv_buf = (float *)calloc((size_t)send_chans * h_max, sizeof(float));
  ctx->last_cap_fr  = (float *)calloc(cap_chans, sizeof(float));
  if (!ctx->read_ilv_buf || !ctx->cap_ilv_buf || !ctx->cap_buf || !ctx->far_ilv_buf || !ctx->far_buf ||
      !ctx->val_buf || !ctx->spk_buf || !ctx->send_buf || !ctx->send_ilv_buf || !ctx->last_cap_fr) {
    adsp_aa_duplex_ctx_destroy(ctx); return -1;
  }
  if (in_ops->get_xrun_count) {
    int32_t pr = in_ops->get_xrun_count(in_ops->user, in_stream);
    if (acct) acct->xrun_probe_result = pr;
    if (pr >= 0) { ctx->last_xrun_count = pr; ctx->have_xrun_baseline = 1u; }
  }
  adsp_gate_publish_ready(&ctx->gate);
  return 0;
}

void adsp_aa_duplex_ctx_destroy(struct adsp_aa_duplex_ctx *ctx) {
  if (!ctx) return;
  free(ctx->read_ilv_buf); free(ctx->cap_ilv_buf); free(ctx->cap_buf);
  free(ctx->far_ilv_buf); free(ctx->far_buf); free(ctx->val_buf);
  free(ctx->spk_buf); free(ctx->send_buf); free(ctx->send_ilv_buf); free(ctx->last_cap_fr);
  memset(ctx, 0, sizeof(*ctx));
}

static int drain_on_xrun(struct adsp_aa_duplex_ctx *ctx) {
  uint32_t backlog = adsp_fifo_avail_read(ctx->cap_fifo);
  if (backlog > 0u) {
    adsp_fifo_pop(ctx->cap_fifo, NULL, backlog);
    if (ctx->acct) aa_dup_add(&ctx->acct->discarded_resync_frames, backlog);
  }
  uint32_t rem = ctx->input_capacity, reads = 0u;
  int disconn = 0;
  while (rem > 0u && reads < 16u) {
    reads++;
    uint32_t ask = (rem > ctx->h_max) ? ctx->h_max : rem;
    int32_t got = ctx->in_ops.read_nonblocking(ctx->in_ops.user, ctx->in_stream, ctx->read_ilv_buf, (int32_t)ask);
    if (got < 0) {
      __atomic_store_n(&ctx->teardown_req, 1u, __ATOMIC_RELEASE);
      if (ctx->acct) aa_dup_add(&ctx->acct->capture_read_errors, 1u);
      disconn = 1; break;
    }
    if (got == 0) break;
    uint32_t ugot = ((uint32_t)got > ask) ? ask : (uint32_t)got;
    if (ctx->acct) aa_dup_add(&ctx->acct->discarded_resync_frames, ugot);
    rem -= ugot;
  }
  ctx->pending_next_gap = 1u;
  return disconn;
}

int32_t adsp_aa_duplex_data_callback(struct adsp_aa_duplex_ctx *ctx, void *audio_data, int32_t num_frames) {
  ADSP_RT_SCOPE_ENTER();
  if (!ctx || !adsp_gate_is_ready(&ctx->gate)) {
    if (ctx && ctx->stats) aa_dup_add(&ctx->stats->callbacks_rejected_unready, 1u);
    int32_t r = ctx ? duplex_stop(ctx) : ADSP_AA_STOP;
    ADSP_RT_SCOPE_LEAVE(); return r;
  }
  uint32_t h_max = ctx->h_max;
  int val_err = (int)adsp_s_sh_aa_validate_cb((int64_t)num_frames, (int64_t)h_max, (int64_t)(uintptr_t)audio_data);
  int took_gap = 0;
  enum adsp_gate_decision enter = adsp_gate_try_enter(&ctx->gate, &took_gap);
  if (enter == ADSP_GATE_HELD) {
    if (ctx->stats) aa_dup_add(&ctx->stats->callbacks_rejected_held, 1u);
    int32_t r = duplex_stop(ctx); ADSP_RT_SCOPE_LEAVE(); return r;
  }
  if (enter == ADSP_GATE_CLOSED) {
    if (ctx->stats) aa_dup_add(&ctx->stats->callbacks_rejected_closed, 1u);
    if (val_err != 0) { int32_t r = duplex_stop(ctx); ADSP_RT_SCOPE_LEAVE(); return r; }
    if (num_frames > 0) (void)adsp_s_sh_zero_u32((uint32_t *)audio_data, 0, (int64_t)num_frames * (int64_t)ctx->spk_chans);
    ADSP_RT_SCOPE_LEAVE(); return ADSP_AA_CONTINUE;
  }
  if (val_err != 0) {
    adsp_gate_mark_gap(&ctx->gate);
    if (ctx->stats) aa_dup_add(val_err == 1 ? &ctx->stats->callbacks_oversized : &ctx->stats->callbacks_bad_buffers, 1u);
    int32_t res = duplex_stop(ctx); adsp_gate_exit(&ctx->gate); ADSP_RT_SCOPE_LEAVE(); return res;
  }
  uint32_t frames = (uint32_t)num_frames;
  if (frames == 0u) {
    if (took_gap) adsp_gate_mark_gap(&ctx->gate);
    adsp_gate_exit(&ctx->gate); ADSP_RT_SCOPE_LEAVE(); return ADSP_AA_CONTINUE;
  }
  if (ctx->stats) adsp_shim_stats_record_frames(ctx->stats, frames);
  if (took_gap) ctx->pending_next_gap = 1u;
  if (ctx->test_hook) ctx->test_hook(ctx, ctx->test_hook_user, ADSP_AA_DUPLEX_HOOK_BEFORE_READ);

  uint32_t free_cap = adsp_fifo_avail_write(ctx->cap_fifo);
  uint32_t to_read = (h_max < free_cap) ? h_max : free_cap;
  int input_disconn = 0;
  if (to_read > 0u) {
    int32_t r = ctx->in_ops.read_nonblocking(ctx->in_ops.user, ctx->in_stream, ctx->read_ilv_buf, (int32_t)to_read);
    if (r < 0) {
      __atomic_store_n(&ctx->teardown_req, 1u, __ATOMIC_RELEASE);
      if (ctx->acct) aa_dup_add(&ctx->acct->capture_read_errors, 1u);
      input_disconn = 1; ctx->pending_next_gap = 1u;
    } else if (r > 0) {
      uint32_t ur = ((uint32_t)r > to_read) ? to_read : (uint32_t)r;
      if (ur != (uint32_t)r) ctx->pending_next_gap = 1u;
      adsp_fifo_push(ctx->cap_fifo, ctx->read_ilv_buf, ur);
    }
  }
  if (!input_disconn && ctx->in_ops.get_xrun_count) {
    int32_t xc = ctx->in_ops.get_xrun_count(ctx->in_ops.user, ctx->in_stream);
    uint64_t xst = (uint64_t)(uint32_t)ctx->last_xrun_count | ((uint64_t)ctx->have_xrun_baseline << 32);
    int64_t delta = adsp_s_sh_aa_dup_xrun_step(&xst, (int64_t)xc);
    ctx->last_xrun_count = (int32_t)(uint32_t)xst; ctx->have_xrun_baseline = (uint32_t)(xst >> 32);
    if (delta > 0) {
      if (ctx->acct) { aa_dup_add(&ctx->acct->resync_events, 1u); aa_dup_add(&ctx->acct->xrun_delta_sum, (uint64_t)delta); }
      if (drain_on_xrun(ctx)) input_disconn = 1;
    }
  }

  uint32_t ch = ctx->cap_chans;
  if (input_disconn) {
    (void)adsp_s_sh_zero_u32((uint32_t *)(void *)ctx->cap_ilv_buf, 0, (int64_t)frames * (int64_t)ch);
    (void)adsp_s_sh_val_fill((uint32_t *)(void *)ctx->val_buf, (int64_t)frames, 0);
    if (ctx->acct) aa_dup_add(&ctx->acct->zero_filled_frames, frames);
  } else {
    int64_t plan = adsp_s_sh_aa_dup_plan((int64_t)((uint64_t)ctx->fifo_low_water | ((uint64_t)ctx->fifo_high_water << 32)),
                                         (int64_t)adsp_fifo_avail_read(ctx->cap_fifo), (int64_t)frames, (int64_t)ctx->has_last_cap_fr);
    uint32_t out_pos = 0u;
    if (plan & 1) {
      adsp_fifo_pop(ctx->cap_fifo, NULL, 1u);
      if (ctx->acct) aa_dup_add(&ctx->acct->dropped_frames, 1u);
      ctx->pending_next_gap = 1u;
    }
    if (plan & 2) {
      (void)adsp_s_sh_copy_u32((uint32_t *)(void *)ctx->cap_ilv_buf, 0,
                               (const uint32_t *)(const void *)ctx->last_cap_fr, 0, (int64_t)ch);
      out_pos = 1u;
      if (ctx->acct) aa_dup_add(&ctx->acct->repeated_frames, 1u);
    }
    uint32_t got = adsp_fifo_pop(ctx->cap_fifo, ctx->cap_ilv_buf + (size_t)out_pos * ch, (uint32_t)((uint64_t)plan >> 32));
    if (got > 0u) {
      (void)adsp_s_sh_copy_u32((uint32_t *)(void *)ctx->last_cap_fr, 0,
                               (const uint32_t *)(const void *)ctx->cap_ilv_buf,
                               (int64_t)(out_pos + got - 1u) * (int64_t)ch, (int64_t)ch);
      ctx->has_last_cap_fr = 1u;
    }
    uint32_t end_pos = out_pos + got;
    if (end_pos < frames) {
      (void)adsp_s_sh_zero_u32((uint32_t *)(void *)ctx->cap_ilv_buf, (int64_t)end_pos * (int64_t)ch,
                               (int64_t)(frames - end_pos) * (int64_t)ch);
      if (ctx->acct) aa_dup_add(&ctx->acct->zero_filled_frames, frames - end_pos);
    }
    ctx->pending_next_gap = (uint32_t)adsp_s_sh_aa_dup_val_finish(
        (uint32_t *)(void *)ctx->val_buf, (int64_t)out_pos, (int64_t)got, (int64_t)frames, (int64_t)ctx->pending_next_gap);
  }
  if (ctx->acct) aa_dup_add(&ctx->acct->handoff_frames, frames);

  (void)adsp_s_sh_deinterleave((uint32_t *)(void *)ctx->cap_buf, (const uint32_t *)(const void *)ctx->cap_ilv_buf,
                               (int64_t)ch | ((int64_t)h_max << 32), (int64_t)frames);
  uint32_t got_far = adsp_fifo_pop(ctx->far_fifo, ctx->far_ilv_buf, frames);
  if (got_far < frames) {
    uint32_t miss = frames - got_far;
    if (ctx->acct) aa_dup_add(&ctx->acct->far_end_underflows, miss);
    (void)adsp_s_sh_zero_u32((uint32_t *)(void *)ctx->far_ilv_buf, (int64_t)got_far * (int64_t)ctx->far_chans,
                             (int64_t)miss * (int64_t)ctx->far_chans);
  }
  (void)adsp_s_sh_deinterleave((uint32_t *)(void *)ctx->far_buf, (const uint32_t *)(const void *)ctx->far_ilv_buf,
                               (int64_t)ctx->far_chans | ((int64_t)h_max << 32), (int64_t)frames);

  uint32_t done = 0u;
  const float *in_ptrs[ADSP_AA_MAX_CHANS];
  float *out_ptrs[ADSP_AA_MAX_CHANS];
  int64_t p_stride = (int64_t)h_max * 4;
  while (done < frames) {
    uint32_t chunk = (frames - done > ctx->max_frames) ? ctx->max_frames : (frames - done);
    (void)adsp_s_sh_fill_ptrs((uint64_t *)(void *)in_ptrs, (int64_t)(uintptr_t)(ctx->cap_buf + done), (int64_t)ch, p_stride, 0);
    (void)adsp_s_sh_fill_ptrs((uint64_t *)(void *)in_ptrs, (int64_t)(uintptr_t)(ctx->far_buf + done), (int64_t)ctx->far_chans, p_stride, (int64_t)ch);
    in_ptrs[ch + ctx->far_chans] = ctx->val_buf + done;
    (void)adsp_s_sh_fill_ptrs((uint64_t *)(void *)out_ptrs, (int64_t)(uintptr_t)(ctx->spk_buf + done), (int64_t)ctx->spk_chans, p_stride, 0);
    (void)adsp_s_sh_fill_ptrs((uint64_t *)(void *)out_ptrs, (int64_t)(uintptr_t)(ctx->send_buf + done), (int64_t)ctx->send_chans, p_stride, (int64_t)ctx->spk_chans);
    if (ctx->acct) aa_dup_add(&ctx->acct->kernel_attempted_frames, chunk);
    if (ctx->vt.process(ctx->slab, in_ptrs, out_ptrs, chunk) != 0) {
      adsp_gate_mark_gap(&ctx->gate);
      if (ctx->stats) aa_dup_add(&ctx->stats->chunk_errors, 1u);
      for (uint32_t c = 0u; c < ctx->spk_chans; c++)
        (void)adsp_s_sh_zero_u32((uint32_t *)(void *)(ctx->spk_buf + (size_t)c * h_max), (int64_t)done, (int64_t)(frames - done));
      break;
    }
    done += chunk;
  }
  (void)adsp_s_sh_interleave((uint32_t *)audio_data, (const uint32_t *)(const void *)ctx->spk_buf,
                             (int64_t)ctx->spk_chans | ((int64_t)h_max << 32), (int64_t)frames);
  if (done > 0u) {
    (void)adsp_s_sh_interleave((uint32_t *)(void *)ctx->send_ilv_buf, (const uint32_t *)(const void *)ctx->send_buf,
                               (int64_t)ctx->send_chans | ((int64_t)h_max << 32), (int64_t)done);
    uint32_t pushed = adsp_fifo_push(ctx->send_fifo, ctx->send_ilv_buf, done);
    if (pushed < done && ctx->acct) aa_dup_add(&ctx->acct->send_drops, done - pushed);
  }
  if (ctx->acct) { aa_dup_add(&ctx->acct->speaker_frames, frames); aa_dup_add(&ctx->acct->kernel_ok_frames, done); }
  if (ctx->stats) { aa_dup_add(&ctx->stats->callbacks_admitted, 1u); aa_dup_add(&ctx->stats->frames_rendered, done); }
  adsp_gate_exit(&ctx->gate); ADSP_RT_SCOPE_LEAVE();
  return input_disconn ? ADSP_AA_STOP : ADSP_AA_CONTINUE;
}

int adsp_aa_duplex_manager_stop_pair(struct adsp_aa_duplex_manager *mgr, uint64_t timeout_ns) {
  if (!mgr || !mgr->active_ctx) return 0;
  if (mgr->failed_fatal) return -3;
  if ((mgr->active_out_stream || mgr->active_in_stream) && !mgr->ops.stop_and_close_stream) { mgr->failed_fatal = 1; return -4; }
  if (!adsp_producer_pause_and_wait(&mgr->prod_gate, timeout_ns)) { mgr->failed_fatal = 1; return -5; }
  if (!adsp_gate_close_and_wait(&mgr->active_ctx->gate, timeout_ns)) { mgr->failed_fatal = 1; return -1; }
  int rc_out = 0, rc_in = 0;
  if (mgr->active_out_stream && (rc_out = mgr->ops.stop_and_close_stream(mgr->ops.user, mgr->active_out_stream)) == 0)
    mgr->active_out_stream = NULL;
  if (mgr->active_in_stream && (rc_in = mgr->ops.stop_and_close_stream(mgr->ops.user, mgr->active_in_stream)) == 0)
    mgr->active_in_stream = NULL;
  if (rc_out != 0 || rc_in != 0) { mgr->failed_fatal = 1; return -2; }
  adsp_aa_duplex_ctx_destroy(mgr->active_ctx);
  if (mgr->active_ctx_owned) free(mgr->active_ctx);
  mgr->active_ctx = NULL; mgr->active_ctx_owned = 0;
  return 0;
}
