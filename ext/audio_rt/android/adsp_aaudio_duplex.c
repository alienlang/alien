/* ext/audio_rt/android/adsp_aaudio_duplex.c -- Android AAudio full-duplex engine & paired restart unit
 * (docs/ALIEN-AUDIO-DSP-DESIGN.md section 8.5 & 8.6).
 */
#include "adsp_aaudio_duplex.h"

#include <stdlib.h>
#include <string.h>

static void stat_add64(uint64_t *p, uint64_t d) {
  if (p && d > 0u) __atomic_fetch_add(p, d, __ATOMIC_RELAXED);
}

static int valid_fifo_for(const struct adsp_spsc_fifo *f, uint32_t chans) {
  if (!(f && f->buf && f->cap_frames >= 2u &&
         (f->cap_frames & (f->cap_frames - 1u)) == 0u &&
         f->mask == (f->cap_frames - 1u) && f->chans == chans)) return 0;
  uint32_t used = __atomic_load_n(&f->wr_idx, __ATOMIC_ACQUIRE) - __atomic_load_n(&f->rd_idx, __ATOMIC_ACQUIRE);
  return used <= f->cap_frames;
}

static int32_t duplex_stop(struct adsp_aa_duplex_ctx *ctx) {
  __atomic_store_n(&ctx->teardown_req, 1u, __ATOMIC_RELEASE);
  return ADSP_AA_STOP;
}

int adsp_aa_duplex_ctx_init(struct adsp_aa_duplex_ctx *ctx,
                            const struct adsp_kernel_vtable *vt, void *slab,
                            uint32_t sample_rate, uint32_t h_max,
                            uint32_t cap_chans, uint32_t far_chans,
                            uint32_t spk_chans, uint32_t send_chans,
                            void *in_stream, const struct adsp_aa_input_ops *in_ops,
                            uint32_t input_capacity, uint32_t fifo_low_water, uint32_t fifo_high_water,
                            struct adsp_spsc_fifo *cap_fifo,
                            struct adsp_spsc_fifo *far_fifo,
                            struct adsp_spsc_fifo *send_fifo,
                            struct adsp_shim_stats *stats,
                            struct adsp_aa_duplex_account *acct) {
  if (!ctx || !vt || !slab || !in_ops || !in_ops->read_nonblocking ||
      !cap_fifo || !far_fifo || !send_fifo) return -1;
  if (sample_rate == 0u || h_max == 0u || h_max > ADSP_DEFAULT_H_MAX) return -1;
  if (!adsp_validate_kernel_vtable(vt, h_max)) return -1;
  if (cap_chans == 0u || far_chans == 0u || spk_chans == 0u || send_chans == 0u) return -1;
  if (cap_chans >= ADSP_AA_MAX_CHANS || far_chans >= ADSP_AA_MAX_CHANS ||
      spk_chans >= ADSP_AA_MAX_CHANS || send_chans >= ADSP_AA_MAX_CHANS) return -1;
  if (cap_chans + far_chans + 1u > ADSP_AA_MAX_CHANS ||
      spk_chans + send_chans > ADSP_AA_MAX_CHANS) return -1;
  if (cap_chans + far_chans + 1u != vt->channels_in() ||
      spk_chans + send_chans != vt->channels_out()) {
    return -1;
  }
  if (input_capacity > 32768u) return -1;
  if (cap_fifo == far_fifo || cap_fifo == send_fifo || far_fifo == send_fifo) return -1;
  if (!valid_fifo_for(cap_fifo, cap_chans) || !valid_fifo_for(far_fifo, far_chans) ||
      !valid_fifo_for(send_fifo, send_chans)) {
    return -1;
  }
  if (fifo_low_water > cap_fifo->cap_frames || fifo_high_water > cap_fifo->cap_frames ||
      (fifo_high_water > 0u && fifo_low_water > fifo_high_water)) {
    return -1;
  }

  memset(ctx, 0, sizeof(*ctx));
  adsp_gate_init(&ctx->gate);
  ctx->h_max = h_max;
  ctx->cap_chans = cap_chans;
  ctx->far_chans = far_chans;
  ctx->spk_chans = spk_chans;
  ctx->send_chans = send_chans;
  ctx->input_capacity = (input_capacity > 0u) ? input_capacity : h_max;
  ctx->fifo_low_water = fifo_low_water;
  ctx->fifo_high_water = fifo_high_water;
  ctx->vt = *vt;
  ctx->slab = slab;
  ctx->max_frames = vt->max_frames();
  ctx->sample_rate = sample_rate;
  ctx->in_stream = in_stream;
  ctx->in_ops = *in_ops;
  ctx->cap_fifo = cap_fifo;
  ctx->far_fifo = far_fifo;
  ctx->send_fifo = send_fifo;
  ctx->stats = stats;
  ctx->acct = acct;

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
  if (!ctx->read_ilv_buf || !ctx->cap_ilv_buf || !ctx->cap_buf ||
      !ctx->far_ilv_buf || !ctx->far_buf || !ctx->val_buf ||
      !ctx->spk_buf || !ctx->send_buf || !ctx->send_ilv_buf || !ctx->last_cap_fr) {
    adsp_aa_duplex_ctx_destroy(ctx);
    return -1;
  }

  /* Probe getXRunCount at open and record baseline (section 8.5 Clocks). */
  if (in_ops->get_xrun_count) {
    int32_t pr = in_ops->get_xrun_count(in_ops->user, in_stream);
    if (acct) acct->xrun_probe_result = pr;
    if (pr >= 0) {
      ctx->last_xrun_count = pr;
      ctx->have_xrun_baseline = 1u;
    }
  }
  adsp_gate_publish_ready(&ctx->gate);
  return 0;
}

void adsp_aa_duplex_ctx_destroy(struct adsp_aa_duplex_ctx *ctx) {
  if (!ctx) return;
  free(ctx->read_ilv_buf);
  free(ctx->cap_ilv_buf);
  free(ctx->cap_buf);
  free(ctx->far_ilv_buf);
  free(ctx->far_buf);
  free(ctx->val_buf);
  free(ctx->spk_buf);
  free(ctx->send_buf);
  free(ctx->send_ilv_buf);
  free(ctx->last_cap_fr);
  memset(ctx, 0, sizeof(*ctx));
}

/* Perform bounded xrun recovery drain (at most input_capacity frames AND at most 16 non-blocking read calls;
 * never calls get_xrun_count inside drain!). */
static int drain_on_xrun(struct adsp_aa_duplex_ctx *ctx) {
  uint32_t backlog = adsp_fifo_avail_read(ctx->cap_fifo);
  if (backlog > 0u) {
    adsp_fifo_pop(ctx->cap_fifo, NULL, backlog);
    if (ctx->acct) stat_add64(&ctx->acct->discarded_resync_frames, backlog);
  }
  uint32_t remaining = ctx->input_capacity;
  uint32_t reads = 0u;
  int disconn = 0;
  while (remaining > 0u && reads < 16u) {
    reads++;
    uint32_t ask = (remaining > ctx->h_max) ? ctx->h_max : remaining;
    int32_t got = ctx->in_ops.read_nonblocking(ctx->in_ops.user, ctx->in_stream,
                                               ctx->read_ilv_buf, (int32_t)ask);
    if (got < 0) {
      __atomic_store_n(&ctx->teardown_req, 1u, __ATOMIC_RELEASE);
      if (ctx->acct) stat_add64(&ctx->acct->capture_read_errors, 1u);
      disconn = 1;
      break;
    }
    if (got == 0) break;
    uint32_t ugot = ((uint32_t)got > ask) ? ask : (uint32_t)got;
    if (ctx->acct) stat_add64(&ctx->acct->discarded_resync_frames, ugot);
    remaining -= ugot;
  }
  ctx->pending_next_gap = 1u;
  return disconn;
}

int32_t adsp_aa_duplex_data_callback(struct adsp_aa_duplex_ctx *ctx,
                                     void *audio_data, int32_t num_frames) {
  ADSP_RT_SCOPE_ENTER();
  if (!ctx || !adsp_gate_is_ready(&ctx->gate)) {
    if (ctx && ctx->stats) stat_add64(&ctx->stats->callbacks_rejected_unready, 1u);
    int32_t r = ctx ? duplex_stop(ctx) : ADSP_AA_STOP;
    ADSP_RT_SCOPE_LEAVE();
    return r;
  }
  uint32_t h_max = ctx->h_max;
  int val_err = 0;
  if (num_frames < 0 || (uint32_t)num_frames > h_max) {
    val_err = 1;
  } else if (num_frames > 0 && (audio_data == NULL || (((uintptr_t)audio_data & 3u) != 0u))) {
    val_err = 2;
  }

  int took_gap = 0;
  enum adsp_gate_decision enter = adsp_gate_try_enter(&ctx->gate, &took_gap);
  if (enter == ADSP_GATE_HELD) {
    if (ctx->stats) stat_add64(&ctx->stats->callbacks_rejected_held, 1u);
    int32_t r = duplex_stop(ctx);
    ADSP_RT_SCOPE_LEAVE();
    return r;
  }
  if (enter == ADSP_GATE_CLOSED) {
    if (ctx->stats) stat_add64(&ctx->stats->callbacks_rejected_closed, 1u);
    if (val_err != 0) {
      int32_t r = duplex_stop(ctx);
      ADSP_RT_SCOPE_LEAVE();
      return r;
    }
    if (num_frames > 0) {
      memset(audio_data, 0, (size_t)num_frames * ctx->spk_chans * sizeof(float));
    }
    ADSP_RT_SCOPE_LEAVE();
    return ADSP_AA_CONTINUE;
  }

  if (val_err != 0) {
    adsp_gate_mark_gap(&ctx->gate);
    if (ctx->stats) {
      stat_add64(val_err == 1 ? &ctx->stats->callbacks_oversized : &ctx->stats->callbacks_bad_buffers, 1u);
    }
    int32_t res = duplex_stop(ctx);
    adsp_gate_exit(&ctx->gate);
    ADSP_RT_SCOPE_LEAVE();
    return res;
  }

  uint32_t frames = (uint32_t)num_frames;
  if (frames == 0u) {
    if (took_gap) adsp_gate_mark_gap(&ctx->gate);
    adsp_gate_exit(&ctx->gate);
    ADSP_RT_SCOPE_LEAVE();
    return ADSP_AA_CONTINUE;
  }
  if (ctx->stats) adsp_shim_stats_record_frames(ctx->stats, frames);
  if (took_gap) ctx->pending_next_gap = 1u;

  if (ctx->test_hook) {
    ctx->test_hook(ctx, ctx->test_hook_user, ADSP_AA_DUPLEX_HOOK_BEFORE_READ);
  }

  /* 1. Ordinary non-blocking capture read into capture FIFO: read up to min(h_max, free_cap) so positive
   *    capture clock drift actually accumulates into cap_fifo and triggers fifo_high_water drop control! */
  uint32_t free_cap = adsp_fifo_avail_write(ctx->cap_fifo);
  uint32_t to_read = (h_max < free_cap) ? h_max : free_cap;
  int input_disconn = 0;
  if (to_read > 0u) {
    int32_t r = ctx->in_ops.read_nonblocking(ctx->in_ops.user, ctx->in_stream,
                                             ctx->read_ilv_buf, (int32_t)to_read);
    if (r < 0) {
      __atomic_store_n(&ctx->teardown_req, 1u, __ATOMIC_RELEASE);
      if (ctx->acct) stat_add64(&ctx->acct->capture_read_errors, 1u);
      input_disconn = 1;
      ctx->pending_next_gap = 1u;
    } else if (r > 0) {
      uint32_t ur = ((uint32_t)r > to_read) ? to_read : (uint32_t)r;
      if (ur != (uint32_t)r) ctx->pending_next_gap = 1u;
      adsp_fifo_push(ctx->cap_fifo, ctx->read_ilv_buf, ur);
    }
  }

  /* 2. Query input xrun count ONCE after the ordinary read (never inside recovery drain). */
  if (!input_disconn && ctx->in_ops.get_xrun_count) {
    int32_t xc = ctx->in_ops.get_xrun_count(ctx->in_ops.user, ctx->in_stream);
    if (xc >= 0) {
      if (!ctx->have_xrun_baseline) {
        ctx->last_xrun_count = xc;
        ctx->have_xrun_baseline = 1u;
      } else if (xc > ctx->last_xrun_count) {
        uint64_t delta = (uint64_t)(xc - ctx->last_xrun_count);
        ctx->last_xrun_count = xc;
        if (ctx->acct) {
          stat_add64(&ctx->acct->resync_events, 1u);
          stat_add64(&ctx->acct->xrun_delta_sum, delta);
        }
        if (drain_on_xrun(ctx)) input_disconn = 1;
      }
    }
  }

  /* 3. Assemble `frames` capture samples + exact per-frame validity mask from capture FIFO.
   *    Drift control: high watermark -> drop 1 frame (marks next surviving sample 0.0);
   *    low watermark -> repeat 1 frame (marked 0.0); short FIFO -> zero-fill remaining (marked 0.0). */
  uint32_t ch = ctx->cap_chans;
  uint32_t out_pos = 0u;
  if (input_disconn) {
    /* On input disconnect: discard no FIFO frames silently, just zero-fill entire slice & mark 0.0! */
    memset(ctx->cap_ilv_buf, 0, (size_t)frames * ch * sizeof(float));
    for (uint32_t i = 0u; i < frames; i++) ctx->val_buf[i] = 0.0f;
    if (ctx->acct) stat_add64(&ctx->acct->zero_filled_frames, frames);
    out_pos = frames;
  } else {
    uint32_t fill = adsp_fifo_avail_read(ctx->cap_fifo);
    /* High watermark: drop 1 frame before delivering; next surviving real sample gets 0.0. */
    if (ctx->fifo_high_water > 0u && fill > ctx->fifo_high_water && fill > frames) {
      adsp_fifo_pop(ctx->cap_fifo, NULL, 1u);
      if (ctx->acct) stat_add64(&ctx->acct->dropped_frames, 1u);
      ctx->pending_next_gap = 1u;
      fill--;
    }
    /* Low watermark: repeat last real frame once (marked 0.0) when FIFO is low but non-empty. */
    if (ctx->fifo_low_water > 0u && fill < ctx->fifo_low_water &&
        fill > 0u && ctx->has_last_cap_fr && out_pos < frames) {
      memcpy(ctx->cap_ilv_buf, ctx->last_cap_fr, (size_t)ch * sizeof(float));
      ctx->val_buf[out_pos++] = 0.0f;
      if (ctx->acct) stat_add64(&ctx->acct->repeated_frames, 1u);
    }
    /* Pop available real capture frames from FIFO. */
    uint32_t want = frames - out_pos;
    uint32_t got = adsp_fifo_pop(ctx->cap_fifo, ctx->cap_ilv_buf + (size_t)out_pos * ch, want);
    for (uint32_t i = 0u; i < got; i++) {
      ctx->val_buf[out_pos + i] = ctx->pending_next_gap ? 0.0f : 1.0f;
      ctx->pending_next_gap = 0u;
    }
    if (got > 0u) {
      memcpy(ctx->last_cap_fr,
             ctx->cap_ilv_buf + (size_t)(out_pos + got - 1u) * ch,
             (size_t)ch * sizeof(float));
      ctx->has_last_cap_fr = 1u;
    }
    out_pos += got;
    /* Short read: zero-fill remainder and mark 0.0 (and set pending_next_gap for next surviving frame!). */
    if (out_pos < frames) {
      uint32_t zf = frames - out_pos;
      memset(ctx->cap_ilv_buf + (size_t)out_pos * ch, 0, (size_t)zf * ch * sizeof(float));
      for (uint32_t i = 0u; i < zf; i++) ctx->val_buf[out_pos + i] = 0.0f;
      if (ctx->acct) stat_add64(&ctx->acct->zero_filled_frames, zf);
      ctx->pending_next_gap = 1u;
    }
  }
  if (ctx->acct) stat_add64(&ctx->acct->handoff_frames, frames);

  /* Deinterleave capture + pop & deinterleave far-end. */
  for (uint32_t c = 0u; c < ch; c++) {
    float *dst = ctx->cap_buf + (size_t)c * h_max;
    for (uint32_t i = 0u; i < frames; i++) dst[i] = ctx->cap_ilv_buf[(size_t)i * ch + c];
  }
  uint32_t got_far = adsp_fifo_pop(ctx->far_fifo, ctx->far_ilv_buf, frames);
  if (got_far < frames) {
    uint32_t miss = frames - got_far;
    if (ctx->acct) stat_add64(&ctx->acct->far_end_underflows, miss);
    memset(ctx->far_ilv_buf + (size_t)got_far * ctx->far_chans, 0,
           (size_t)miss * ctx->far_chans * sizeof(float));
  }
  for (uint32_t c = 0u; c < ctx->far_chans; c++) {
    float *dst = ctx->far_buf + (size_t)c * h_max;
    for (uint32_t i = 0u; i < frames; i++) {
      dst[i] = ctx->far_ilv_buf[(size_t)i * ctx->far_chans + c];
    }
  }

  /* 4. Chunk kernel calls <= max_frames. */
  uint32_t done = 0u;
  const float *in_ptrs[ADSP_AA_MAX_CHANS];
  float *out_ptrs[ADSP_AA_MAX_CHANS];
  while (done < frames) {
    uint32_t chunk = frames - done;
    if (chunk > ctx->max_frames) chunk = ctx->max_frames;
    uint32_t idx = 0u;
    for (uint32_t c = 0u; c < ch; c++) in_ptrs[idx++] = ctx->cap_buf + (size_t)c * h_max + done;
    for (uint32_t c = 0u; c < ctx->far_chans; c++) in_ptrs[idx++] = ctx->far_buf + (size_t)c * h_max + done;
    in_ptrs[idx++] = ctx->val_buf + done;

    uint32_t oidx = 0u;
    for (uint32_t c = 0u; c < ctx->spk_chans; c++) out_ptrs[oidx++] = ctx->spk_buf + (size_t)c * h_max + done;
    for (uint32_t c = 0u; c < ctx->send_chans; c++) out_ptrs[oidx++] = ctx->send_buf + (size_t)c * h_max + done;

    if (ctx->acct) stat_add64(&ctx->acct->kernel_attempted_frames, chunk);
    if (ctx->vt.process(ctx->slab, in_ptrs, out_ptrs, chunk) != 0) {
      adsp_gate_mark_gap(&ctx->gate);
      if (ctx->stats) stat_add64(&ctx->stats->chunk_errors, 1u);
      uint32_t rem = frames - done;
      for (uint32_t c = 0u; c < ctx->spk_chans; c++) {
        memset(ctx->spk_buf + (size_t)c * h_max + done, 0, (size_t)rem * sizeof(float));
      }
      break;
    }
    done += chunk;
  }

  /* Interleave speaker into AAudio output buffer & push send frames into send FIFO. */
  float *out_ilv = (float *)audio_data;
  for (uint32_t i = 0u; i < frames; i++) {
    for (uint32_t c = 0u; c < ctx->spk_chans; c++) {
      out_ilv[(size_t)i * ctx->spk_chans + c] = ctx->spk_buf[(size_t)c * h_max + i];
    }
  }
  if (done > 0u) {
    for (uint32_t i = 0u; i < done; i++) {
      for (uint32_t c = 0u; c < ctx->send_chans; c++) {
        ctx->send_ilv_buf[(size_t)i * ctx->send_chans + c] = ctx->send_buf[(size_t)c * h_max + i];
      }
    }
    uint32_t pushed = adsp_fifo_push(ctx->send_fifo, ctx->send_ilv_buf, done);
    if (pushed < done && ctx->acct) stat_add64(&ctx->acct->send_drops, done - pushed);
  }
  if (ctx->acct) {
    stat_add64(&ctx->acct->speaker_frames, frames);
    stat_add64(&ctx->acct->kernel_ok_frames, done);
  }
  if (ctx->stats) {
    stat_add64(&ctx->stats->callbacks_admitted, 1u);
    if (done > 0u) adsp_stat_add(&ctx->stats->frames_rendered, (uint64_t)done);
  }
  adsp_gate_exit(&ctx->gate);
  ADSP_RT_SCOPE_LEAVE();
  return input_disconn ? ADSP_AA_STOP : ADSP_AA_CONTINUE;
}

int adsp_aa_duplex_manager_stop_pair(struct adsp_aa_duplex_manager *mgr, uint64_t timeout_ns) {
  if (!mgr || !mgr->active_ctx) return 0;
  if (mgr->failed_fatal) return -3;
  /* Fail closed if live handles exist with no close hook (never free active_ctx while streams live!). */
  if ((mgr->active_out_stream || mgr->active_in_stream) && !mgr->ops.stop_and_close_stream) {
    mgr->failed_fatal = 1;
    return -4;
  }
  /* Section 8.6: pause control-thread producer before closing callback gate or tearing down handles. */
  if (!adsp_producer_pause_and_wait(&mgr->prod_gate, timeout_ns)) {
    mgr->failed_fatal = 1;
    return -5;
  }
  /* Section 8.5 & 8.6: close output gate and wait for its owner BEFORE closing EITHER stream handle! */
  if (!adsp_gate_close_and_wait(&mgr->active_ctx->gate, timeout_ns)) {
    mgr->failed_fatal = 1;
    return -1;
  }
  int rc_out = 0, rc_in = 0;
  if (mgr->active_out_stream) {
    rc_out = mgr->ops.stop_and_close_stream(mgr->ops.user, mgr->active_out_stream);
    if (rc_out == 0) mgr->active_out_stream = NULL;
  }
  if (mgr->active_in_stream) {
    rc_in = mgr->ops.stop_and_close_stream(mgr->ops.user, mgr->active_in_stream);
    if (rc_in == 0) mgr->active_in_stream = NULL;
  }
  if (rc_out != 0 || rc_in != 0) {
    /* Non-quiescent: keep context alive, disable further closes/restarts! */
    mgr->failed_fatal = 1;
    return -2;
  }
  adsp_aa_duplex_ctx_destroy(mgr->active_ctx);
  if (mgr->active_ctx_owned) free(mgr->active_ctx);
  mgr->active_ctx = NULL;
  mgr->active_ctx_owned = 0;
  return 0;
}
