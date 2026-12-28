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
/* The generated header must give every leaf field the offset C gives it. */
#define BUF(i, f) ADSP_OFFSET(aa_duplex_ctx, f, duplex_ctx_OFF_scratch + 8 * (i))
_Static_assert(
  ADSP_SHIM_LAYOUT && ADSP_LEAF_LAYOUT && ADSP_SIZED(aa_duplex_account, duplex_account) && ADSP_SIZED(aa_input_ops, input_ops) &&
  ADSP_SIZED(aa_duplex_ctx, duplex_ctx) && ADSP_SIZED(aa_duplex_pair_ops, pair_ops) && ADSP_SIZED(aa_duplex_manager, duplex_manager) &&
  ADSP_SAME8(aa_duplex_account, duplex_account, handoff_frames, kernel_attempted_frames, kernel_ok_frames, speaker_frames, zero_filled_frames, repeated_frames, dropped_frames, discarded_resync_frames) &&
  ADSP_SAME4(aa_duplex_account, duplex_account, resync_events, xrun_delta_sum, far_end_underflows, send_drops) &&
  ADSP_SAME(aa_duplex_account, duplex_account, xrun_probe_result) && ADSP_SAME(aa_duplex_account, duplex_account, capture_read_errors) &&
  ADSP_SAME4(aa_input_ops, input_ops, user, read_nonblocking, get_xrun_count, get_frames_read) &&
  ADSP_SAME8(aa_duplex_ctx, duplex_ctx, gate, teardown_req, h_max, cap_chans, far_chans, spk_chans, send_chans, input_capacity) &&
  ADSP_SAME8(aa_duplex_ctx, duplex_ctx, fifo_low_water, fifo_high_water, vt, slab, max_frames, sample_rate, in_stream, in_ops) &&
  ADSP_SAME8(aa_duplex_ctx, duplex_ctx, cap_fifo, far_fifo, send_fifo, last_xrun_count, have_xrun_baseline, pending_next_gap, has_last_cap_fr, stats) &&
  ADSP_SAME(aa_duplex_ctx, duplex_ctx, acct) && ADSP_SAME(aa_duplex_ctx, duplex_ctx, test_hook) &&
  ADSP_SAME(aa_duplex_ctx, duplex_ctx, test_hook_user) && BUF(0, read_ilv_buf) && BUF(1, cap_ilv_buf) && BUF(2, cap_buf) &&
  BUF(3, far_ilv_buf) && BUF(4, far_buf) && BUF(5, val_buf) && BUF(6, spk_buf) && BUF(7, send_buf) && BUF(8, send_ilv_buf) &&
  BUF(9, last_cap_fr) && ADSP_SAME4(aa_duplex_pair_ops, pair_ops, user, open_pair, start_pair, stop_and_close_stream) &&
  ADSP_SAME8(aa_duplex_manager, duplex_manager, ops, in_ops, prod_gate, stats, acct, active_ctx, active_ctx_owned, active_in_stream) &&
  ADSP_SAME4(aa_duplex_manager, duplex_manager, active_out_stream, slab, slab_bytes, restart_count) &&
  ADSP_SAME(aa_duplex_manager, duplex_manager, failed_fatal),
  "AAudio duplex leaf layout mismatch");

#define CTX_BYTES(ctx) (uint8_t *)(ctx), sizeof(*(ctx))
#define OPTIONAL_BYTES(ptr) (uint8_t *)(ptr), (ptr) ? sizeof(*(ptr)) : 0
#define SAMPLE_BITS(ptr) (uint32_t *)(void *)(ptr)
/* These adjacent words form the shared xrun leaf's little-endian state. */
#define XRUN_STATE(ctx) (uint64_t *)(void *)&(ctx)->last_xrun_count
enum { DUPLEX_BUFS = 10 }; /* read_ilv_buf to last_cap_fr, pinned above. */

static int aa_dup_fifo_ok(const struct adsp_spsc_fifo *f, uint32_t chans, uint32_t lo, uint32_t hi) {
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
  uint64_t px[7] = {(uintptr_t)slab, (uintptr_t)in_stream, (uintptr_t)cap_fifo,
                    (uintptr_t)far_fifo, (uintptr_t)send_fifo, (uintptr_t)stats,
                    (uintptr_t)acct};
  if (!ctx || !adsp_s_aa_duplex_args_ok(OPTIONAL_BYTES(in_ops), px) || !adsp_validate_kernel_vtable(vt, h_max)) return -1;
  int64_t dims = adsp_s_aa_duplex_dims(cap_chans, far_chans, spk_chans, send_chans);
  if (dims < 0 ||
      !adsp_s_sh_duplex_cfg_ok(dims, adsp_pack_u32(vt->channels_in(), vt->channels_out()), h_max, sample_rate, input_capacity) ||
      !adsp_s_aa_duplex_fifos_distinct(px) ||
      !aa_dup_fifo_ok(cap_fifo, cap_chans, fifo_low_water, fifo_high_water) ||
      !aa_dup_fifo_ok(far_fifo, far_chans, 0u, 0u) || !aa_dup_fifo_ok(send_fifo, send_chans, 0u, 0u)) return -1;
  (void)adsp_s_sh_aa_dup_ctx_init((uint8_t *)ctx, sizeof(*ctx), (const uint8_t *)vt, sizeof(*vt),
        (const uint8_t *)in_ops, sizeof(*in_ops), px, dims,
        adsp_pack_u32(h_max, input_capacity),
        adsp_pack_u32(fifo_low_water, fifo_high_water),
        adsp_pack_u32(vt->max_frames(), sample_rate));

  for (int64_t i = 0; i < DUPLEX_BUFS; i++) {
    void *buf = calloc((size_t)adsp_s_aa_duplex_buf_samples(CTX_BYTES(ctx), i), sizeof(float));
    adsp_s_aa_duplex_buf_swap(CTX_BYTES(ctx), i, (int64_t)(uintptr_t)buf);
    if (!buf) { adsp_aa_duplex_ctx_destroy(ctx); return -1; }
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
  for (int64_t i = 0; i < DUPLEX_BUFS; i++) free((void *)(uintptr_t)adsp_s_aa_duplex_buf_swap(CTX_BYTES(ctx), i, 0));
  memset(ctx, 0, sizeof(*ctx));
}

/* One nonblocking read. An error requests teardown first. A drain read is only counted, so the leaf gets no context. */
static int64_t duplex_read(struct adsp_aa_duplex_ctx *ctx, int32_t ask, int drain) {
  int32_t got = ctx->in_ops.read_nonblocking(ctx->in_ops.user, ctx->in_stream, ctx->read_ilv_buf, ask);
  if (got < 0) duplex_stop(ctx);
  return adsp_s_aa_duplex_read_result(drain ? NULL : (uint8_t *)ctx, drain ? 0 : sizeof(*ctx), OPTIONAL_BYTES(ctx->acct), got, ask);
}

static int drain_on_xrun(struct adsp_aa_duplex_ctx *ctx) {
  uint32_t backlog = adsp_fifo_pop(ctx->cap_fifo, NULL, adsp_fifo_avail_read(ctx->cap_fifo)), rem = ctx->input_capacity;
  adsp_s_aa_duplex_read_result(NULL, 0, OPTIONAL_BYTES(ctx->acct), backlog, backlog);
  int64_t used = 1;
  for (uint32_t reads = 0; used > 0; ++reads) {
    int32_t ask = (int32_t)adsp_s_aa_duplex_ask(rem, ctx->h_max, reads);
    if (ask == 0) break;
    used = duplex_read(ctx, ask, 1);
    rem -= (uint32_t)used;
  }
  adsp_s_aa_duplex_gap(CTX_BYTES(ctx));
  return used < 0;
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
  int64_t skip = adsp_s_aa_duplex_admit(CTX_BYTES(ctx), OPTIONAL_BYTES(ctx->stats), act, val_err, num_frames, took_gap);
  if (skip) { /* 1 stop, 2 gap, 4 admitted, 8 rejected */
    if (skip & 2) adsp_gate_mark_gap(&ctx->gate);
    int32_t r = (skip & 1) ? duplex_stop(ctx) : ADSP_AA_CONTINUE;
    if (skip & 4) adsp_gate_exit(&ctx->gate);
    ADSP_RT_SCOPE_LEAVE(); return r;
  }
  uint32_t frames = (uint32_t)num_frames;
  if (ctx->stats) adsp_shim_stats_record_frames(ctx->stats, frames);
  if (ctx->test_hook) ctx->test_hook(ctx, ctx->test_hook_user, ADSP_AA_DUPLEX_HOOK_BEFORE_READ);

  int32_t ask = (int32_t)adsp_s_aa_duplex_ask(adsp_fifo_avail_write(ctx->cap_fifo), h_max, 0);
  int64_t used = ask > 0 ? duplex_read(ctx, ask, 0) : 0;
  if (used > 0) adsp_fifo_push(ctx->cap_fifo, ctx->read_ilv_buf, (uint32_t)used);
  int input_disconn = used < 0;
  if (!input_disconn && ctx->in_ops.get_xrun_count) {
    int32_t count = ctx->in_ops.get_xrun_count(ctx->in_ops.user, ctx->in_stream);
    if (adsp_s_aa_duplex_xrun(XRUN_STATE(ctx), OPTIONAL_BYTES(ctx->acct), count, 0) > 0)
      input_disconn = drain_on_xrun(ctx);
  }

  int64_t got = -1, out_pos = 0;
  if (!input_disconn) {
    int64_t plan = adsp_s_sh_aa_dup_plan((int64_t)((uint64_t)ctx->fifo_low_water | ((uint64_t)ctx->fifo_high_water << 32)),
                                         (int64_t)adsp_fifo_avail_read(ctx->cap_fifo), (int64_t)frames, (int64_t)ctx->has_last_cap_fr);
    if (plan & 1) adsp_fifo_pop(ctx->cap_fifo, NULL, 1u);
    if (plan & 3) out_pos = adsp_s_aa_duplex_capture_start(CTX_BYTES(ctx), OPTIONAL_BYTES(ctx->acct),
        SAMPLE_BITS(ctx->cap_ilv_buf), SAMPLE_BITS(ctx->last_cap_fr), plan);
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

/* Close one stream and forget it. A stream that will not close stays in the manager. */
static int close_stream(struct adsp_aa_duplex_manager *mgr, void **stream) {
  if (*stream && mgr->ops.stop_and_close_stream(mgr->ops.user, *stream) != 0) return 1;
  *stream = NULL; return 0;
}

int adsp_aa_duplex_manager_stop_pair(struct adsp_aa_duplex_manager *mgr, uint64_t timeout_ns) {
  int64_t ready = adsp_s_aa_duplex_stop_ready(OPTIONAL_BYTES(mgr));
  if (ready <= 0) return (int)ready;
  if (!adsp_producer_pause_and_wait(&mgr->prod_gate, timeout_ns)) return (int)adsp_s_aa_duplex_mgr_fail(CTX_BYTES(mgr), -5);
  if (!adsp_gate_close_and_wait(&mgr->active_ctx->gate, timeout_ns)) return (int)adsp_s_aa_duplex_mgr_fail(CTX_BYTES(mgr), -1);
  int open = close_stream(mgr, &mgr->active_out_stream);
  open += close_stream(mgr, &mgr->active_in_stream);
  if (open) return (int)adsp_s_aa_duplex_mgr_fail(CTX_BYTES(mgr), -2);
  adsp_aa_duplex_ctx_destroy(mgr->active_ctx);
  if (mgr->active_ctx_owned) free(mgr->active_ctx);
  mgr->active_ctx = NULL; mgr->active_ctx_owned = 0;
  return 0;
}
