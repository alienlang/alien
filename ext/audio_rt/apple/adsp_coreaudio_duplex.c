/* ext/audio_rt/apple/adsp_coreaudio_duplex.c -- CoreAudio full-duplex render+capture shim (section 8.5 & 8.6). */
#include "adsp_coreaudio_duplex.h"

#include <math.h>
#include <stdlib.h>
#include <string.h>

static int valid_fifo_for(const struct adsp_spsc_fifo *f, uint32_t chans) {
  if (!(f && f->buf && f->cap_frames >= 2u &&
         (f->cap_frames & (f->cap_frames - 1u)) == 0u &&
         f->mask == (f->cap_frames - 1u) && f->chans == chans)) return 0;
  uint32_t used = __atomic_load_n(&f->wr_idx, __ATOMIC_ACQUIRE) - __atomic_load_n(&f->rd_idx, __ATOMIC_ACQUIRE);
  return used <= f->cap_frames;
}

static void stat_add64(uint64_t *p, uint64_t d) {
  if (p && d > 0u) __atomic_fetch_add(p, d, __ATOMIC_RELAXED);
}

static void zero_valid_ca_bufs(struct adsp_ca_buffer_list *io_data, uint32_t spk_chans, uint32_t frames) {
  if (!io_data || !io_data->buffers || frames == 0u) return;
  uint32_t need_bytes = frames * (uint32_t)sizeof(float);
  uint32_t n = io_data->num_buffers < spk_chans ? io_data->num_buffers : spk_chans;
  for (uint32_t c = 0u; c < n; c++) {
    struct adsp_ca_buffer *b = &io_data->buffers[c];
    if (b->num_channels == 1u && b->data != NULL &&
        (((uintptr_t)b->data & 3u) == 0u) && b->data_byte_size >= need_bytes) {
      memset(b->data, 0, need_bytes);
    }
  }
}

static int validate_ca_out(const struct adsp_ca_buffer_list *io_data, uint32_t spk_chans, uint32_t frames) {
  if (!io_data || !io_data->buffers || io_data->num_buffers != spk_chans) return -1;
  uint32_t need = frames * (uint32_t)sizeof(float);
  for (uint32_t c = 0u; c < spk_chans; c++) {
    const struct adsp_ca_buffer *b = &io_data->buffers[c];
    if (b->num_channels != 1u || b->data == NULL ||
        (((uintptr_t)b->data & 3u) != 0u) || b->data_byte_size < need) {
      return -1;
    }
  }
  return 0;
}

int adsp_ca_duplex_ctx_init(struct adsp_ca_duplex_ctx *ctx,
                            const struct adsp_kernel_vtable *vt, void *slab,
                            uint32_t sample_rate, uint32_t h_max,
                            uint32_t cap_chans, uint32_t far_chans,
                            uint32_t spk_chans, uint32_t send_chans,
                            adsp_ca_pull_capture_fn pull_capture, void *pull_user,
                            struct adsp_spsc_fifo *far_fifo, struct adsp_spsc_fifo *send_fifo,
                            struct adsp_shim_stats *stats, struct adsp_ca_duplex_stats *dstats) {
  if (!ctx || !vt || !slab || !pull_capture || !far_fifo || !send_fifo) return -1;
  if (sample_rate == 0u || h_max == 0u || h_max > ADSP_DEFAULT_H_MAX) return -1;
  if (!adsp_validate_kernel_vtable(vt, h_max)) return -1;
  if (cap_chans == 0u || far_chans == 0u || spk_chans == 0u || send_chans == 0u) return -1;
  if (cap_chans >= ADSP_CA_MAX_CHANS || far_chans >= ADSP_CA_MAX_CHANS ||
      spk_chans >= ADSP_CA_MAX_CHANS || send_chans >= ADSP_CA_MAX_CHANS) return -1;
  if (cap_chans + far_chans + 1u > ADSP_CA_MAX_CHANS ||
      spk_chans + send_chans > ADSP_CA_MAX_CHANS) return -1;
  if (cap_chans + far_chans + 1u != vt->channels_in() ||
      spk_chans + send_chans != vt->channels_out()) {
    return -1;
  }
  if (far_fifo == send_fifo || !valid_fifo_for(far_fifo, far_chans) ||
      !valid_fifo_for(send_fifo, send_chans)) {
    return -1;
  }

  memset(ctx, 0, sizeof(*ctx));
  adsp_gate_init(&ctx->gate);
  ctx->h_max = h_max;
  ctx->cap_chans = cap_chans;
  ctx->far_chans = far_chans;
  ctx->spk_chans = spk_chans;
  ctx->send_chans = send_chans;
  ctx->sample_rate = sample_rate;
  ctx->vt = *vt;
  ctx->slab = slab;
  ctx->max_frames = vt->max_frames();
  ctx->pull_capture = pull_capture;
  ctx->pull_user = pull_user;
  ctx->far_fifo = far_fifo;
  ctx->send_fifo = send_fifo;
  ctx->stats = stats;
  ctx->dstats = dstats;

  ctx->cap_buf = (float *)calloc((size_t)cap_chans * h_max, sizeof(float));
  ctx->far_buf = (float *)calloc((size_t)far_chans * h_max, sizeof(float));
  ctx->far_ilv_buf = (float *)calloc((size_t)far_chans * h_max, sizeof(float));
  ctx->val_buf = (float *)calloc(h_max, sizeof(float));
  ctx->send_buf = (float *)calloc((size_t)send_chans * h_max, sizeof(float));
  ctx->send_ilv_buf = (float *)calloc((size_t)send_chans * h_max, sizeof(float));
  if (!ctx->cap_buf || !ctx->far_buf || !ctx->far_ilv_buf ||
      !ctx->val_buf || !ctx->send_buf || !ctx->send_ilv_buf) {
    adsp_ca_duplex_ctx_destroy(ctx);
    return -1;
  }
  adsp_gate_publish_ready(&ctx->gate);
  return 0;
}

void adsp_ca_duplex_ctx_destroy(struct adsp_ca_duplex_ctx *ctx) {
  if (!ctx) return;
  free(ctx->cap_buf);
  free(ctx->far_buf);
  free(ctx->far_ilv_buf);
  free(ctx->val_buf);
  free(ctx->send_buf);
  free(ctx->send_ilv_buf);
  memset(ctx, 0, sizeof(*ctx));
}

int32_t adsp_ca_duplex_render_callback(struct adsp_ca_duplex_ctx *ctx,
                                       uint32_t *io_action_flags,
                                       const struct adsp_ca_timestamp *ts,
                                       uint32_t num_frames,
                                       struct adsp_ca_buffer_list *io_data) {
  ADSP_RT_SCOPE_ENTER();
  if (!ctx || !adsp_gate_is_ready(&ctx->gate)) {
    if (ctx && ctx->stats) stat_add64(&ctx->stats->callbacks_rejected_unready, 1u);
    ADSP_RT_SCOPE_LEAVE();
    return ADSP_CA_ERR_CANNOT_DO;
  }
  uint32_t h_max = ctx->h_max;
  uint32_t spk_chans = ctx->spk_chans;
  int32_t val_err = ADSP_CA_OK;
  if (num_frames > h_max) {
    val_err = ADSP_CA_ERR_TOO_MANY_FRAMES;
  } else if (num_frames > 0u && validate_ca_out(io_data, spk_chans, num_frames) != 0) {
    val_err = ADSP_CA_ERR_PARAM;
  }

  int took_gap = 0;
  enum adsp_gate_decision enter = adsp_gate_try_enter(&ctx->gate, &took_gap);
  if (enter == ADSP_GATE_HELD) {
    if (ctx->stats) stat_add64(&ctx->stats->callbacks_rejected_held, 1u);
    ADSP_RT_SCOPE_LEAVE();
    return (val_err != ADSP_CA_OK) ? val_err : ADSP_CA_ERR_CANNOT_DO;
  }
  if (enter == ADSP_GATE_CLOSED) {
    if (ctx->stats) stat_add64(&ctx->stats->callbacks_rejected_closed, 1u);
    if (val_err == ADSP_CA_ERR_TOO_MANY_FRAMES) {
      ADSP_RT_SCOPE_LEAVE();
      return val_err;
    }
    if (val_err != ADSP_CA_OK) {
      zero_valid_ca_bufs(io_data, spk_chans, num_frames);
      ADSP_RT_SCOPE_LEAVE();
      return val_err;
    }
    if (num_frames > 0u) {
      zero_valid_ca_bufs(io_data, spk_chans, num_frames);
      if (io_action_flags) *io_action_flags |= ADSP_CA_ACTION_OUTPUT_IS_SILENCE;
    }
    ADSP_RT_SCOPE_LEAVE();
    return ADSP_CA_OK;
  }

  /* Admitted (holding ownership bit B). Update timestamp baseline on every admitted callback
   * (section 2.4 & 8.5): invalid/non-finite timestamps clear baseline cleanly without poisoning
   * last_sample_time, and host-caused bad-buffer/oversized slices do not double-count as TS jumps. */
  int ts_gap = 0;
  if (ts && (ts->flags & ADSP_CA_TS_SAMPLE_TIME_VALID) != 0u && isfinite(ts->sample_time)) {
    if (ctx->ts_baseline_valid) {
      double expected = ctx->last_sample_time + (double)ctx->last_frames;
      if (ts->sample_time != expected) {
        ts_gap = 1;
        if (ctx->dstats) stat_add64(&ctx->dstats->ts_discontinuities, 1u);
      }
    }
    ctx->last_sample_time = ts->sample_time;
    ctx->last_frames = num_frames;
    ctx->ts_baseline_valid = 1u;
  } else {
    ctx->ts_baseline_valid = 0u;
  }

  if (val_err != ADSP_CA_OK) {
    adsp_gate_mark_gap(&ctx->gate);
    if (val_err == ADSP_CA_ERR_PARAM) {
      if (ctx->stats) stat_add64(&ctx->stats->callbacks_bad_buffers, 1u);
      zero_valid_ca_bufs(io_data, spk_chans, num_frames);
    } else if (ctx->stats) {
      stat_add64(&ctx->stats->callbacks_oversized, 1u);
    }
    adsp_gate_exit(&ctx->gate);
    ADSP_RT_SCOPE_LEAVE();
    return val_err;
  }

  if (num_frames == 0u) {
    if (took_gap || ts_gap) adsp_gate_mark_gap(&ctx->gate);
    adsp_gate_exit(&ctx->gate);
    ADSP_RT_SCOPE_LEAVE();
    return ADSP_CA_OK;
  }

  if (ctx->stats) adsp_shim_stats_record_frames(ctx->stats, num_frames);

  /* Pull capture from element 1. */
  float *cap_ptrs[ADSP_CA_MAX_CHANS];
  for (uint32_t c = 0u; c < ctx->cap_chans; c++) {
    cap_ptrs[c] = ctx->cap_buf + (size_t)c * h_max;
  }
  int32_t pull_rc = ctx->pull_capture(ctx->pull_user, num_frames, ts, cap_ptrs, ctx->cap_chans);
  int cap_failed = (pull_rc != ADSP_CA_OK);
  if (cap_failed) {
    if (ctx->dstats) stat_add64(&ctx->dstats->capture_pull_errors, 1u);
    for (uint32_t c = 0u; c < ctx->cap_chans; c++) {
      memset(cap_ptrs[c], 0, (size_t)num_frames * sizeof(float));
    }
    for (uint32_t i = 0u; i < num_frames; i++) ctx->val_buf[i] = 0.0f;
    adsp_gate_mark_gap(&ctx->gate);
  } else {
    for (uint32_t i = 0u; i < num_frames; i++) ctx->val_buf[i] = 1.0f;
    if (took_gap || ts_gap) ctx->val_buf[0] = 0.0f;
  }
  ctx->last_frame0_valid = (ctx->val_buf[0] > 0.5f) ? 1u : 0u;

  /* Pop far-end frames from lock-free SPSC FIFO (zero-fill underflow). */
  uint32_t got_far = adsp_fifo_pop(ctx->far_fifo, ctx->far_ilv_buf, num_frames);
  if (got_far < num_frames) {
    uint32_t miss = num_frames - got_far;
    if (ctx->dstats) stat_add64(&ctx->dstats->far_end_underflows, miss);
    memset(ctx->far_ilv_buf + (size_t)got_far * ctx->far_chans, 0,
           (size_t)miss * ctx->far_chans * sizeof(float));
  }
  for (uint32_t c = 0u; c < ctx->far_chans; c++) {
    float *dst = ctx->far_buf + (size_t)c * h_max;
    for (uint32_t i = 0u; i < num_frames; i++) {
      dst[i] = ctx->far_ilv_buf[(size_t)i * ctx->far_chans + c];
    }
  }

  /* Chunk into kernel calls of <= max_frames. */
  uint32_t done = 0u;
  int chunk_err = 0;
  const float *in_ptrs[ADSP_CA_MAX_CHANS];
  float *out_ptrs[ADSP_CA_MAX_CHANS];
  while (done < num_frames) {
    uint32_t chunk = num_frames - done;
    if (chunk > ctx->max_frames) chunk = ctx->max_frames;
    uint32_t idx = 0u;
    for (uint32_t c = 0u; c < ctx->cap_chans; c++) in_ptrs[idx++] = cap_ptrs[c] + done;
    for (uint32_t c = 0u; c < ctx->far_chans; c++) in_ptrs[idx++] = ctx->far_buf + (size_t)c * h_max + done;
    in_ptrs[idx++] = ctx->val_buf + done;

    uint32_t oidx = 0u;
    for (uint32_t c = 0u; c < spk_chans; c++) {
      out_ptrs[oidx++] = ((float *)io_data->buffers[c].data) + done;
    }
    for (uint32_t c = 0u; c < ctx->send_chans; c++) {
      out_ptrs[oidx++] = ctx->send_buf + (size_t)c * h_max + done;
    }
    if (ctx->vt.process(ctx->slab, in_ptrs, out_ptrs, chunk) != 0) {
      chunk_err = 1;
      adsp_gate_mark_gap(&ctx->gate);
      if (ctx->stats) stat_add64(&ctx->stats->chunk_errors, 1u);
      uint32_t rem = num_frames - done;
      for (uint32_t c = 0u; c < spk_chans; c++) {
        memset(((float *)io_data->buffers[c].data) + done, 0, (size_t)rem * sizeof(float));
      }
      break;
    }
    done += chunk;
  }

  /* Count validity frames & push completed send frames into send FIFO. */
  if (done > 0u) {
    if (ctx->dstats) {
      uint64_t vf = 0u, invf = 0u;
      for (uint32_t i = 0u; i < done; i++) {
        if (ctx->val_buf[i] > 0.5f) vf++; else invf++;
      }
      stat_add64(&ctx->dstats->valid_frames, vf);
      stat_add64(&ctx->dstats->invalid_frames, invf);
    }
    for (uint32_t i = 0u; i < done; i++) {
      for (uint32_t c = 0u; c < ctx->send_chans; c++) {
        ctx->send_ilv_buf[(size_t)i * ctx->send_chans + c] =
            ctx->send_buf[(size_t)c * h_max + i];
      }
    }
    uint32_t pushed = adsp_fifo_push(ctx->send_fifo, ctx->send_ilv_buf, done);
    if (pushed < done && ctx->dstats) {
      stat_add64(&ctx->dstats->send_drops, done - pushed);
    }
  }
  if (io_action_flags) {
    if (chunk_err && done == 0u) {
      *io_action_flags |= ADSP_CA_ACTION_OUTPUT_IS_SILENCE;
    } else {
      *io_action_flags &= ~ADSP_CA_ACTION_OUTPUT_IS_SILENCE;
    }
  }
  if (ctx->stats) {
    stat_add64(&ctx->stats->callbacks_admitted, 1u);
    if (done > 0u) adsp_stat_add(&ctx->stats->frames_rendered, (uint64_t)done);
  }
  adsp_gate_exit(&ctx->gate);
  ADSP_RT_SCOPE_LEAVE();
  return ADSP_CA_OK;
}
