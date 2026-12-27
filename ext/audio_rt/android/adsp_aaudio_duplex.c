/* Android AAudio duplex boundary for SDK/kernel calls, allocation, gates and SPSC I/O. */
#include "adsp_aaudio_duplex.h"
#include <adsp_aaudio_duplex_leaf_s.h>
#include <adsp_shim_leaf_s.h>

#if defined(__BYTE_ORDER__) && defined(__ORDER_LITTLE_ENDIAN__) && __BYTE_ORDER__ != __ORDER_LITTLE_ENDIAN__
#error "adsp_aaudio_duplex requires a little-endian target"
#endif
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
#define CTX(field, offset) ADSP_OFFSET(aa_duplex_ctx, field, offset)
_Static_assert(
  ADSP_SHIM_LAYOUT && sizeof(struct adsp_aa_duplex_ctx) == 400 && CTX(gate, 0) && CTX(teardown_req, 12) &&
  CTX(h_max, 16) && CTX(cap_chans, 20) && CTX(far_chans, 24) && CTX(spk_chans, 28) && CTX(send_chans, 32) &&
  CTX(input_capacity, 36) && CTX(fifo_low_water, 40) && CTX(fifo_high_water, 44) && CTX(vt, 48) &&
  CTX(slab, 192) && CTX(max_frames, 200) && CTX(sample_rate, 204) && CTX(in_stream, 208) &&
  CTX(in_ops, 216) && CTX(cap_fifo, 248) && CTX(far_fifo, 256) && CTX(send_fifo, 264) && CTX(cap_buf, 288) &&
  CTX(far_buf, 304) && CTX(val_buf, 312) && CTX(spk_buf, 320) && CTX(send_buf, 328) && CTX(stats, 368) &&
  CTX(last_xrun_count, 352) && CTX(have_xrun_baseline, 356) &&
  CTX(pending_next_gap, 360) && CTX(has_last_cap_fr, 364) && CTX(acct, 376) && sizeof(struct adsp_aa_input_ops) == 32 && sizeof(struct adsp_aa_duplex_account) == 112 &&
  ADSP_OFFSET(aa_duplex_account, handoff_frames, 0) && ADSP_OFFSET(aa_duplex_account, kernel_attempted_frames, 8) &&
  ADSP_OFFSET(aa_duplex_account, kernel_ok_frames, 16) && ADSP_OFFSET(aa_duplex_account, speaker_frames, 24) &&
  ADSP_OFFSET(aa_duplex_account, zero_filled_frames, 32) && ADSP_OFFSET(aa_duplex_account, repeated_frames, 40) &&
  ADSP_OFFSET(aa_duplex_account, dropped_frames, 48) && ADSP_OFFSET(aa_duplex_account, discarded_resync_frames, 56) &&
  ADSP_OFFSET(aa_duplex_account, resync_events, 64) && ADSP_OFFSET(aa_duplex_account, xrun_delta_sum, 72) &&
  ADSP_OFFSET(aa_duplex_account, far_end_underflows, 80) && ADSP_OFFSET(aa_duplex_account, send_drops, 88) &&
  ADSP_OFFSET(aa_duplex_account, xrun_probe_result, 96) && ADSP_OFFSET(aa_duplex_account, capture_read_errors, 104) &&
  ADSP_OFFSET(shim_stats, chunk_errors, 48) && ADSP_OFFSET(shim_stats, frames_rendered, 72),
  "mobile shim leaf layout mismatch");
#undef CTX

#define CTX_BYTES(ctx) (uint8_t *)(ctx), sizeof(*(ctx))
#define OPTIONAL_BYTES(ptr) (uint8_t *)(ptr), (ptr) ? sizeof(*(ptr)) : 0
#define SAMPLE_BITS(ptr) (uint32_t *)(void *)(ptr)
/* These adjacent words form the shared xrun leaf's little-endian state. */
#define XRUN_STATE(ctx) (uint64_t *)(void *)&(ctx)->last_xrun_count

static int aa_dup_fifo_ok(const struct adsp_spsc_fifo *f, uint32_t chans, uint32_t lo, uint32_t hi) {
  if (!f) return 0;
  uint32_t wr = __atomic_load_n(&f->wr_idx, __ATOMIC_ACQUIRE);
  uint32_t rd = __atomic_load_n(&f->rd_idx, __ATOMIC_ACQUIRE);
  return (int)adsp_s_sh_fifo_ok((const uint8_t *)f, sizeof(*f), chans,
        adsp_pack_u32(wr, rd), lo, hi);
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
  int64_t dims = adsp_s_aa_duplex_dims(cap_chans, far_chans, spk_chans, send_chans);
  if (dims < 0) return -1;
  int64_t vt_io = adsp_pack_u32(vt->channels_in(), vt->channels_out());
  if (!adsp_s_sh_duplex_cfg_ok(dims, vt_io, h_max, sample_rate, input_capacity))
    return -1;
  if (cap_fifo == far_fifo || cap_fifo == send_fifo || far_fifo == send_fifo ||
      !aa_dup_fifo_ok(cap_fifo, cap_chans, fifo_low_water, fifo_high_water) ||
      !aa_dup_fifo_ok(far_fifo, far_chans, 0u, 0u) || !aa_dup_fifo_ok(send_fifo, send_chans, 0u, 0u)) return -1;

  uint64_t px[7] = {(uintptr_t)slab, (uintptr_t)in_stream, (uintptr_t)cap_fifo,
                    (uintptr_t)far_fifo, (uintptr_t)send_fifo, (uintptr_t)stats,
                    (uintptr_t)acct};
  (void)adsp_s_sh_aa_dup_ctx_init((uint8_t *)ctx, sizeof(*ctx), (const uint8_t *)vt, sizeof(*vt),
        (const uint8_t *)in_ops, sizeof(*in_ops), px, dims,
        adsp_pack_u32(h_max, input_capacity),
        adsp_pack_u32(fifo_low_water, fifo_high_water),
        adsp_pack_u32(vt->max_frames(), sample_rate));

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
    int32_t probe = in_ops->get_xrun_count(in_ops->user, in_stream);
    adsp_s_aa_duplex_xrun(XRUN_STATE(ctx), OPTIONAL_BYTES(acct), probe, 1);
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
  if (backlog) {
    adsp_fifo_pop(ctx->cap_fifo, NULL, backlog);
    if (ctx->acct) adsp_stat_add(&ctx->acct->discarded_resync_frames, backlog);
  }

  uint32_t rem = ctx->input_capacity;
  int disconn = 0;
  for (uint32_t reads = 0; ; ++reads) {
    int32_t ask = (int32_t)adsp_s_aa_duplex_ask(rem, ctx->h_max, reads);
    if (ask == 0) break;
    int32_t got = ctx->in_ops.read_nonblocking(ctx->in_ops.user, ctx->in_stream, ctx->read_ilv_buf, ask);
    if (got < 0) duplex_stop(ctx);
    int64_t used = adsp_s_aa_duplex_read_result(NULL, 0, OPTIONAL_BYTES(ctx->acct), got, ask);
    if (used <= 0) { disconn = used < 0; break; }
    rem -= (uint32_t)used;
  }
  adsp_s_aa_duplex_gap(CTX_BYTES(ctx));
  return disconn;
}

int32_t adsp_aa_duplex_data_callback(struct adsp_aa_duplex_ctx *ctx, void *audio_data, int32_t num_frames) {
  ADSP_RT_SCOPE_ENTER();
  if (!ctx || !adsp_gate_is_ready(&ctx->gate)) {
    if (ctx && ctx->stats) adsp_stat_add(&ctx->stats->callbacks_rejected_unready, 1u);
    int32_t r = ctx ? duplex_stop(ctx) : ADSP_AA_STOP;
    ADSP_RT_SCOPE_LEAVE(); return r;
  }
  uint32_t h_max = ctx->h_max;
  int val_err = (int)adsp_s_sh_aa_validate_cb(num_frames, h_max, (int64_t)(uintptr_t)audio_data);
  int took_gap = 0;
  enum adsp_gate_decision enter = adsp_gate_try_enter(&ctx->gate, &took_gap);
  int64_t act = adsp_s_sh_aa_dup_cb_gate((uint8_t *)ctx->stats, ctx->stats ? sizeof(*ctx->stats) : 0,
        (uint32_t *)audio_data, enter, val_err,
        adsp_pack_u32(num_frames > 0 ? num_frames : 0, ctx->spk_chans));
  if (act != 0) {
    int32_t r = (act == 1) ? duplex_stop(ctx) : ADSP_AA_CONTINUE;
    ADSP_RT_SCOPE_LEAVE(); return r;
  }
  if (val_err != 0) {
    adsp_gate_mark_gap(&ctx->gate);
    if (ctx->stats) adsp_stat_add(val_err == 1 ? &ctx->stats->callbacks_oversized : &ctx->stats->callbacks_bad_buffers, 1u);
    int32_t res = duplex_stop(ctx); adsp_gate_exit(&ctx->gate); ADSP_RT_SCOPE_LEAVE(); return res;
  }
  uint32_t frames = (uint32_t)num_frames;
  if (frames == 0u) {
    if (took_gap) adsp_gate_mark_gap(&ctx->gate);
    adsp_gate_exit(&ctx->gate); ADSP_RT_SCOPE_LEAVE(); return ADSP_AA_CONTINUE;
  }
  if (ctx->stats) adsp_shim_stats_record_frames(ctx->stats, frames);
  if (took_gap) adsp_s_aa_duplex_gap(CTX_BYTES(ctx));
  if (ctx->test_hook) ctx->test_hook(ctx, ctx->test_hook_user, ADSP_AA_DUPLEX_HOOK_BEFORE_READ);

  int32_t ask = (int32_t)adsp_s_aa_duplex_ask(adsp_fifo_avail_write(ctx->cap_fifo), h_max, 0);
  int input_disconn = 0;
  if (ask > 0) {
    int32_t got = ctx->in_ops.read_nonblocking(ctx->in_ops.user, ctx->in_stream, ctx->read_ilv_buf, ask);
    if (got < 0) duplex_stop(ctx);
    int64_t used = adsp_s_aa_duplex_read_result(CTX_BYTES(ctx), OPTIONAL_BYTES(ctx->acct), got, ask);
    if (used > 0) adsp_fifo_push(ctx->cap_fifo, ctx->read_ilv_buf, (uint32_t)used);
    input_disconn = used < 0;
  }
  if (!input_disconn && ctx->in_ops.get_xrun_count) {
    int32_t count = ctx->in_ops.get_xrun_count(ctx->in_ops.user, ctx->in_stream);
    if (adsp_s_aa_duplex_xrun(XRUN_STATE(ctx), OPTIONAL_BYTES(ctx->acct), count, 0) > 0)
      input_disconn = drain_on_xrun(ctx);
  }

  int64_t got = -1, out_pos = 0;
  if (!input_disconn) {
    int64_t plan = adsp_s_sh_aa_dup_plan((int64_t)((uint64_t)ctx->fifo_low_water | ((uint64_t)ctx->fifo_high_water << 32)),
                                         (int64_t)adsp_fifo_avail_read(ctx->cap_fifo), (int64_t)frames, (int64_t)ctx->has_last_cap_fr);
    if ((uint32_t)plan) {
      if (plan & 1) adsp_fifo_pop(ctx->cap_fifo, NULL, 1u);
      out_pos = adsp_s_aa_duplex_capture_start(CTX_BYTES(ctx), OPTIONAL_BYTES(ctx->acct),
          SAMPLE_BITS(ctx->cap_ilv_buf), SAMPLE_BITS(ctx->last_cap_fr), plan);
    }
    got = adsp_fifo_pop(ctx->cap_fifo, ctx->cap_ilv_buf + (size_t)out_pos * ctx->cap_chans,
        (uint32_t)((uint64_t)plan >> 32));
  }
  adsp_s_aa_duplex_capture_end(CTX_BYTES(ctx), OPTIONAL_BYTES(ctx->acct), SAMPLE_BITS(ctx->cap_ilv_buf),
      SAMPLE_BITS(ctx->last_cap_fr), SAMPLE_BITS(ctx->val_buf), SAMPLE_BITS(ctx->cap_buf), frames, got, out_pos);

  uint32_t got_far = adsp_fifo_pop(ctx->far_fifo, ctx->far_ilv_buf, frames);
  adsp_s_sh_dup_far_finish(SAMPLE_BITS(ctx->far_ilv_buf), SAMPLE_BITS(ctx->far_buf), OPTIONAL_BYTES(ctx->acct),
      adsp_pack_u32(frames, got_far), adsp_pack_u32(ctx->far_chans, h_max),
      offsetof(struct adsp_aa_duplex_account, far_end_underflows));

  uint32_t done = 0u;
  const float *in_ptrs[ADSP_AA_MAX_CHANS];
  float *out_ptrs[ADSP_AA_MAX_CHANS];
  while (done < frames) {
    uint32_t chunk = (uint32_t)adsp_s_aa_duplex_chunk(CTX_BYTES(ctx), OPTIONAL_BYTES(ctx->acct),
        (uint64_t *)(void *)in_ptrs, (uint64_t *)(void *)out_ptrs, done, frames);
    if (ctx->vt.process(ctx->slab, in_ptrs, out_ptrs, chunk) != 0) {
      adsp_gate_mark_gap(&ctx->gate);
      adsp_s_aa_duplex_chunk_error(CTX_BYTES(ctx), OPTIONAL_BYTES(ctx->stats), SAMPLE_BITS(ctx->spk_buf), done, frames);
      break;
    }
    done += chunk;
  }
  adsp_s_sh_interleave((uint32_t *)audio_data, SAMPLE_BITS(ctx->spk_buf),
      adsp_pack_u32(ctx->spk_chans, h_max), frames);
  uint32_t pushed = 0;
  if (done > 0u) {
    adsp_s_sh_interleave(SAMPLE_BITS(ctx->send_ilv_buf), SAMPLE_BITS(ctx->send_buf),
        adsp_pack_u32(ctx->send_chans, h_max), done);
    pushed = adsp_fifo_push(ctx->send_fifo, ctx->send_ilv_buf, done);
  }
  adsp_s_aa_duplex_complete(OPTIONAL_BYTES(ctx->acct), OPTIONAL_BYTES(ctx->stats), frames, done, pushed);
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
