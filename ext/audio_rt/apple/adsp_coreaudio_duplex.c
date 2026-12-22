/* ext/audio_rt/apple/adsp_coreaudio_duplex.c -- Thin C11 CoreAudio full-duplex boundary delegating
 * config/FIFO/buffer-list checks, validity fill/counting, and deinterleave/interleave to Typed Alien-S
 * (`ext/audio_rt/native/adsp_shim_leaf_s.aln`). */
#include "adsp_coreaudio_duplex.h"
#include "../native/adsp_shim_leaf_s.h"
#include <math.h>
#include <stddef.h>
#include <stdlib.h>
#include <string.h>

_Static_assert(sizeof(void *) == 8 && sizeof(float) == 4 &&
                   sizeof(struct adsp_ca_buffer) == 16 && sizeof(struct adsp_spsc_fifo) == 384 &&
                   offsetof(struct adsp_spsc_fifo, buf) == 0 &&
                   offsetof(struct adsp_spsc_fifo, cap_frames) == 8 &&
                   offsetof(struct adsp_spsc_fifo, chans) == 12 &&
                   offsetof(struct adsp_spsc_fifo, mask) == 16 &&
                   ADSP_DEFAULT_H_MAX == 4096u && ADSP_CA_MAX_CHANS == 32u && ADSP_CA_ERR_PARAM == -50,
               "adsp_coreaudio_duplex ABI layout/constant mismatch");

static inline void ca_dup_add(uint64_t *p, uint64_t d) {
  if (p && d > 0u) adsp_stat_add(p, d);
}

static int ca_dup_fifo_ok(const struct adsp_spsc_fifo *f, uint32_t chans) {
  if (!f) return 0;
  uint32_t wr = __atomic_load_n(&f->wr_idx, __ATOMIC_ACQUIRE);
  uint32_t rd = __atomic_load_n(&f->rd_idx, __ATOMIC_ACQUIRE);
  return (int)adsp_s_sh_fifo_ok((const uint8_t *)f, (int64_t)sizeof(*f), (int64_t)chans,
                                (int64_t)((uint64_t)wr | ((uint64_t)rd << 32)), 0, 0);
}

static int64_t ca_dup_check_list(const struct adsp_ca_buffer_list *bl, uint32_t want, uint32_t frames, int64_t mode) {
  if (!bl || !bl->buffers) return adsp_s_sh_ca_bufs_check(NULL, 0, -1, (int64_t)want, (int64_t)frames, mode);
  int64_t nb = (int64_t)bl->num_buffers;
  return adsp_s_sh_ca_bufs_check((const uint8_t *)bl->buffers, nb * 16, nb, (int64_t)want, (int64_t)frames, mode);
}

static void zero_valid_ca_bufs(struct adsp_ca_buffer_list *io_data, uint32_t spk_chans, uint32_t frames) {
  uint32_t mask = (uint32_t)ca_dup_check_list(io_data, spk_chans, frames, 2);
  for (uint32_t c = 0u; mask != 0u; c++, mask >>= 1)
    if (mask & 1u) (void)adsp_s_sh_zero_u32((uint32_t *)io_data->buffers[c].data, 0, (int64_t)frames);
}

int adsp_ca_duplex_ctx_init(struct adsp_ca_duplex_ctx *ctx, const struct adsp_kernel_vtable *vt, void *slab,
                            uint32_t sample_rate, uint32_t h_max, uint32_t cap_chans, uint32_t far_chans,
                            uint32_t spk_chans, uint32_t send_chans, adsp_ca_pull_capture_fn pull_capture,
                            void *pull_user, struct adsp_spsc_fifo *far_fifo, struct adsp_spsc_fifo *send_fifo,
                            struct adsp_shim_stats *stats, struct adsp_ca_duplex_stats *dstats) {
  if (!ctx || !vt || !slab || !pull_capture || !far_fifo || !send_fifo) return -1;
  if (!adsp_validate_kernel_vtable(vt, h_max)) return -1;
  if ((cap_chans | far_chans | spk_chans | send_chans) > 255u) return -1;
  uint64_t dims = (uint64_t)cap_chans | ((uint64_t)far_chans << 8) |
                  ((uint64_t)spk_chans << 16) | ((uint64_t)send_chans << 24);
  uint64_t vt_io = (uint64_t)vt->channels_in() | ((uint64_t)vt->channels_out() << 32);
  if (!adsp_s_sh_duplex_cfg_ok((int64_t)dims, (int64_t)vt_io, (int64_t)h_max, (int64_t)sample_rate, 0)) return -1;
  if (far_fifo == send_fifo || !ca_dup_fifo_ok(far_fifo, far_chans) || !ca_dup_fifo_ok(send_fifo, send_chans)) return -1;

  memset(ctx, 0, sizeof(*ctx));
  adsp_gate_init(&ctx->gate);
  ctx->h_max = h_max; ctx->cap_chans = cap_chans; ctx->far_chans = far_chans;
  ctx->spk_chans = spk_chans; ctx->send_chans = send_chans; ctx->sample_rate = sample_rate;
  ctx->vt = *vt; ctx->slab = slab; ctx->max_frames = vt->max_frames();
  ctx->pull_capture = pull_capture; ctx->pull_user = pull_user;
  ctx->far_fifo = far_fifo; ctx->send_fifo = send_fifo; ctx->stats = stats; ctx->dstats = dstats;

  ctx->cap_buf = (float *)calloc((size_t)cap_chans * h_max, sizeof(float));
  ctx->far_buf = (float *)calloc((size_t)far_chans * h_max, sizeof(float));
  ctx->far_ilv_buf = (float *)calloc((size_t)far_chans * h_max, sizeof(float));
  ctx->val_buf = (float *)calloc(h_max, sizeof(float));
  ctx->send_buf = (float *)calloc((size_t)send_chans * h_max, sizeof(float));
  ctx->send_ilv_buf = (float *)calloc((size_t)send_chans * h_max, sizeof(float));
  if (!ctx->cap_buf || !ctx->far_buf || !ctx->far_ilv_buf || !ctx->val_buf || !ctx->send_buf || !ctx->send_ilv_buf) {
    adsp_ca_duplex_ctx_destroy(ctx); return -1;
  }
  adsp_gate_publish_ready(&ctx->gate);
  return 0;
}

void adsp_ca_duplex_ctx_destroy(struct adsp_ca_duplex_ctx *ctx) {
  if (!ctx) return;
  free(ctx->cap_buf); free(ctx->far_buf); free(ctx->far_ilv_buf);
  free(ctx->val_buf); free(ctx->send_buf); free(ctx->send_ilv_buf);
  memset(ctx, 0, sizeof(*ctx));
}

int32_t adsp_ca_duplex_render_callback(struct adsp_ca_duplex_ctx *ctx, uint32_t *io_action_flags,
                                       const struct adsp_ca_timestamp *ts, uint32_t num_frames,
                                       struct adsp_ca_buffer_list *io_data) {
  ADSP_RT_SCOPE_ENTER();
  if (!ctx || !adsp_gate_is_ready(&ctx->gate)) {
    if (ctx && ctx->stats) ca_dup_add(&ctx->stats->callbacks_rejected_unready, 1u);
    ADSP_RT_SCOPE_LEAVE(); return ADSP_CA_ERR_CANNOT_DO;
  }
  uint32_t h_max = ctx->h_max, spk_chans = ctx->spk_chans;
  int32_t val_err = (num_frames > h_max) ? ADSP_CA_ERR_TOO_MANY_FRAMES
                    : (num_frames > 0u ? (int32_t)ca_dup_check_list(io_data, spk_chans, num_frames, 0) : ADSP_CA_OK);
  int took_gap = 0;
  enum adsp_gate_decision enter = adsp_gate_try_enter(&ctx->gate, &took_gap);
  if (enter == ADSP_GATE_HELD) {
    if (ctx->stats) ca_dup_add(&ctx->stats->callbacks_rejected_held, 1u);
    ADSP_RT_SCOPE_LEAVE(); return (val_err != ADSP_CA_OK) ? val_err : ADSP_CA_ERR_CANNOT_DO;
  }
  if (enter == ADSP_GATE_CLOSED) {
    if (ctx->stats) ca_dup_add(&ctx->stats->callbacks_rejected_closed, 1u);
    if (val_err == ADSP_CA_ERR_TOO_MANY_FRAMES) { ADSP_RT_SCOPE_LEAVE(); return val_err; }
    if (val_err != ADSP_CA_OK) { zero_valid_ca_bufs(io_data, spk_chans, num_frames); ADSP_RT_SCOPE_LEAVE(); return val_err; }
    if (num_frames > 0u) {
      zero_valid_ca_bufs(io_data, spk_chans, num_frames);
      if (io_action_flags) *io_action_flags |= ADSP_CA_ACTION_OUTPUT_IS_SILENCE;
    }
    ADSP_RT_SCOPE_LEAVE(); return ADSP_CA_OK;
  }

  int ts_gap = 0;
  if (ts && (ts->flags & ADSP_CA_TS_SAMPLE_TIME_VALID) != 0u && isfinite(ts->sample_time)) {
    if (ctx->ts_baseline_valid && ts->sample_time != (ctx->last_sample_time + (double)ctx->last_frames)) {
      ts_gap = 1;
      if (ctx->dstats) ca_dup_add(&ctx->dstats->ts_discontinuities, 1u);
    }
    ctx->last_sample_time = ts->sample_time; ctx->last_frames = num_frames; ctx->ts_baseline_valid = 1u;
  } else {
    ctx->ts_baseline_valid = 0u;
  }
  if (val_err != ADSP_CA_OK) {
    adsp_gate_mark_gap(&ctx->gate);
    if (val_err == ADSP_CA_ERR_PARAM) {
      if (ctx->stats) ca_dup_add(&ctx->stats->callbacks_bad_buffers, 1u);
      zero_valid_ca_bufs(io_data, spk_chans, num_frames);
    } else if (ctx->stats) ca_dup_add(&ctx->stats->callbacks_oversized, 1u);
    adsp_gate_exit(&ctx->gate); ADSP_RT_SCOPE_LEAVE(); return val_err;
  }
  if (num_frames == 0u) {
    if (took_gap || ts_gap) adsp_gate_mark_gap(&ctx->gate);
    adsp_gate_exit(&ctx->gate); ADSP_RT_SCOPE_LEAVE(); return ADSP_CA_OK;
  }
  if (ctx->stats) adsp_shim_stats_record_frames(ctx->stats, num_frames);

  float *cap_ptrs[ADSP_CA_MAX_CHANS];
  int64_t p_stride = (int64_t)h_max * 4;
  (void)adsp_s_sh_fill_ptrs((uint64_t *)(void *)cap_ptrs, (int64_t)(uintptr_t)ctx->cap_buf, (int64_t)ctx->cap_chans, p_stride, 0);
  int cap_failed = (ctx->pull_capture(ctx->pull_user, num_frames, ts, cap_ptrs, ctx->cap_chans) != ADSP_CA_OK);
  if (cap_failed) {
    if (ctx->dstats) ca_dup_add(&ctx->dstats->capture_pull_errors, 1u);
    for (uint32_t c = 0u; c < ctx->cap_chans; c++) (void)adsp_s_sh_zero_u32((uint32_t *)(void *)cap_ptrs[c], 0, (int64_t)num_frames);
    adsp_gate_mark_gap(&ctx->gate);
  }
  (void)adsp_s_sh_val_fill((uint32_t *)(void *)ctx->val_buf, (int64_t)num_frames,
                           cap_failed ? 0 : ((took_gap || ts_gap) ? 2 : 1));
  ctx->last_frame0_valid = (ctx->val_buf[0] > 0.5f) ? 1u : 0u;

  uint32_t got_far = adsp_fifo_pop(ctx->far_fifo, ctx->far_ilv_buf, num_frames);
  if (got_far < num_frames) {
    uint32_t miss = num_frames - got_far;
    if (ctx->dstats) ca_dup_add(&ctx->dstats->far_end_underflows, miss);
    (void)adsp_s_sh_zero_u32((uint32_t *)(void *)ctx->far_ilv_buf, (int64_t)got_far * (int64_t)ctx->far_chans,
                             (int64_t)miss * (int64_t)ctx->far_chans);
  }
  (void)adsp_s_sh_deinterleave((uint32_t *)(void *)ctx->far_buf, (const uint32_t *)(const void *)ctx->far_ilv_buf,
                               (int64_t)ctx->far_chans | ((int64_t)h_max << 32), (int64_t)num_frames);

  uint32_t done = 0u;
  int chunk_err = 0;
  const float *in_ptrs[ADSP_CA_MAX_CHANS];
  float *out_ptrs[ADSP_CA_MAX_CHANS];
  while (done < num_frames) {
    uint32_t chunk = (num_frames - done > ctx->max_frames) ? ctx->max_frames : (num_frames - done);
    (void)adsp_s_sh_fill_ptrs((uint64_t *)(void *)in_ptrs, (int64_t)(uintptr_t)(ctx->cap_buf + done), (int64_t)ctx->cap_chans, p_stride, 0);
    (void)adsp_s_sh_fill_ptrs((uint64_t *)(void *)in_ptrs, (int64_t)(uintptr_t)(ctx->far_buf + done), (int64_t)ctx->far_chans, p_stride, (int64_t)ctx->cap_chans);
    in_ptrs[ctx->cap_chans + ctx->far_chans] = ctx->val_buf + done;
    for (uint32_t c = 0u; c < spk_chans; c++) out_ptrs[c] = ((float *)io_data->buffers[c].data) + done;
    (void)adsp_s_sh_fill_ptrs((uint64_t *)(void *)out_ptrs, (int64_t)(uintptr_t)(ctx->send_buf + done), (int64_t)ctx->send_chans, p_stride, (int64_t)spk_chans);
    if (ctx->vt.process(ctx->slab, in_ptrs, out_ptrs, chunk) != 0) {
      chunk_err = 1; adsp_gate_mark_gap(&ctx->gate);
      if (ctx->stats) ca_dup_add(&ctx->stats->chunk_errors, 1u);
      for (uint32_t c = 0u; c < spk_chans; c++)
        (void)adsp_s_sh_zero_u32((uint32_t *)io_data->buffers[c].data, (int64_t)done, (int64_t)(num_frames - done));
      break;
    }
    done += chunk;
  }
  if (done > 0u) {
    if (ctx->dstats) {
      uint64_t vf = (uint64_t)adsp_s_sh_val_count((const uint32_t *)(const void *)ctx->val_buf, (int64_t)done);
      ca_dup_add(&ctx->dstats->valid_frames, vf);
      ca_dup_add(&ctx->dstats->invalid_frames, (uint64_t)done - vf);
    }
    (void)adsp_s_sh_interleave((uint32_t *)(void *)ctx->send_ilv_buf, (const uint32_t *)(const void *)ctx->send_buf,
                               (int64_t)ctx->send_chans | ((int64_t)h_max << 32), (int64_t)done);
    uint32_t pushed = adsp_fifo_push(ctx->send_fifo, ctx->send_ilv_buf, done);
    if (pushed < done && ctx->dstats) ca_dup_add(&ctx->dstats->send_drops, done - pushed);
  }
  if (io_action_flags) {
    if (chunk_err && done == 0u) *io_action_flags |= ADSP_CA_ACTION_OUTPUT_IS_SILENCE;
    else *io_action_flags &= ~ADSP_CA_ACTION_OUTPUT_IS_SILENCE;
  }
  if (ctx->stats) { ca_dup_add(&ctx->stats->callbacks_admitted, 1u); ca_dup_add(&ctx->stats->frames_rendered, done); }
  adsp_gate_exit(&ctx->gate); ADSP_RT_SCOPE_LEAVE();
  return ADSP_CA_OK;
}
