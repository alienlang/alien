/* tests/audio_rt/duplex_shim_test.c -- minimal C ABI/vtable/pthread bridge for Pure-Alien
 * tests/audio_rt/duplex_shim_driver.aln (trivial callbacks live in audio_test_cb_s.aln). */
#include <math.h>
#include <pthread.h>
#include <sched.h>
#include <stddef.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>

#include "android/adsp_aaudio_duplex.h"
#include "apple/adsp_coreaudio_duplex.h"
#include "linux/adsp_rt_interpose.h"
#include "native/adsp_fifo.h"
#include "native/adsp_gate.h"

ADSP_DECLARE_KERNEL(adsp_w9_aec_16k);
/* Exact `--emit-header` prototypes of audio_test_cb_s.aln (int64_t/pointer args only) behind 1-line exact-signature wrappers
 * (IP widens each integer/pointer arg): no C callback ever reads undefined upper-32-bit or mismatched integer/FP registers. */
#define IP(p) ((int64_t)(uintptr_t)(p))
#define W_K(T, n) extern int64_t atcb_##n(void); static T w_##n(void) { return (T)atcb_##n(); }
#define W_US(R, n, P) extern int64_t atcb_##n(P *, int64_t); static R w_##n(void *u, void *s) { return (R)atcb_##n((P *)u, IP(s)); }
#define W_4(n, B, C, D) extern int64_t atcb_##n(int64_t, int64_t, int64_t, int64_t); static int32_t w_##n(void *s, B b, C c, D d) { return (int32_t)atcb_##n(IP(s), IP(b), IP(c), IP(d)); }
W_K(uint32_t, u32_0) W_K(uint32_t, u32_1) W_K(uint32_t, u32_2) W_K(uint32_t, u32_3) W_K(uint32_t, u32_64) W_K(uint32_t, u32_128) W_K(uint32_t, u32_16400)
W_K(uint64_t, hash_spy) W_US(int32_t, mock_aa_xrun, const uint32_t) W_US(int64_t, mock_aa_fr, const uint64_t) W_US(int32_t, mock_pair_close, uint32_t)
W_4(ok4, uint32_t, const float *, uint32_t) W_4(bs, uint32_t, const double *, uint32_t) W_4(pi, const float *, float *, uint32_t)
extern int64_t atcb_ok1(int64_t), atcb_ok3(int64_t, int64_t, int64_t), atcb_rp(int64_t, int64_t, int64_t), atcb_pos_zero(int64_t, uint32_t *), atcb_zero_16400(uint64_t *, int64_t);
static int32_t w_ok1(const void *s) { return (int32_t)atcb_ok1(IP(s)); } static int32_t w_ok3(void *s, uint32_t id, double v) { (void)v; return (int32_t)atcb_ok3(IP(s), id, 0); }
static int32_t w_rp(void *s, const struct adsp_event *e, uint32_t n) { return (int32_t)atcb_rp(IP(s), IP(e), n); } static int32_t w_pos_zero(const void *s, uint32_t *p) { return (int32_t)atcb_pos_zero(IP(s), p); }
static int32_t w_zero_16400(void *s, uint32_t r) { return (int32_t)atcb_zero_16400((uint64_t *)s, r); }

struct spy_slab { float last_val[4096]; uint32_t val_len, total_frames; float last_cap0, last_far0; };
struct mock_ca_cap { int32_t fail_next; uint32_t seq; };
struct mock_aa_in { int32_t mode; uint32_t pos, avail, calls; int32_t xrun_cnt, xrun_rise_on_drain, disconn_on_read, ret_val; int64_t frames_read_R; float src[4096]; };

#define OF(T, f, v) (offsetof(struct T, f) == (v))
_Static_assert(sizeof(struct adsp_spsc_fifo) == 384 && sizeof(struct adsp_shim_stats) == 96 && sizeof(struct adsp_ca_duplex_stats) == 48 &&
                   sizeof(struct adsp_ca_duplex_ctx) == 320 && sizeof(struct adsp_aa_duplex_account) == 112 && sizeof(struct adsp_aa_duplex_ctx) == 400 &&
                   sizeof(struct adsp_aa_duplex_manager) == 336 && OF(adsp_aa_duplex_manager, ops.stop_and_close_stream, 24) &&
                   OF(adsp_aa_duplex_manager, prod_gate, 64) && OF(adsp_aa_duplex_manager, active_ctx, 280) && OF(adsp_aa_duplex_manager, failed_fatal, 328) &&
                   sizeof(struct spy_slab) == 16400 && OF(spy_slab, val_len, 16384) && sizeof(struct mock_aa_in) == 16424 && OF(mock_aa_in, xrun_cnt, 16) &&
                   OF(mock_aa_in, frames_read_R, 32) && OF(mock_aa_in, src, 40) && OF(adsp_aa_duplex_ctx, teardown_req, 12) &&
                   OF(adsp_ca_duplex_stats, ts_discontinuities, 24) && OF(adsp_aa_duplex_account, capture_read_errors, 104) &&
                   OF(adsp_aa_duplex_manager, active_ctx_owned, 288) && OF(adsp_aa_duplex_manager, active_in_stream, 296) &&
                   OF(adsp_aa_duplex_manager, active_out_stream, 304) && OF(adsp_ca_duplex_stats, capture_pull_errors, 0) &&
                   OF(adsp_ca_duplex_stats, far_end_underflows, 8) && OF(adsp_ca_duplex_stats, valid_frames, 32) && OF(adsp_ca_duplex_stats, invalid_frames, 40) &&
                   OF(adsp_shim_stats, frames_rendered, 72) && OF(adsp_shim_stats, min_callback_frames, 88) && OF(adsp_shim_stats, max_callback_frames, 92) &&
                   OF(adsp_spsc_fifo, cap_frames, 8) && OF(adsp_spsc_fifo, chans, 12) && OF(adsp_spsc_fifo, mask, 16) && OF(adsp_spsc_fifo, wr_idx, 128) &&
                   OF(adsp_spsc_fifo, rd_idx, 256) && OF(mock_aa_in, calls, 12) && OF(mock_aa_in, ret_val, 28),
               "duplex_shim_test ABI layout mismatch");

static int32_t spy_proc(void *slab, const float *const *ins, float *const *outs, uint32_t frames) {
  struct spy_slab *s = (struct spy_slab *)slab;
  for (uint32_t i = 0u; i < frames; i++) {
    if (s->val_len < 4096u) s->last_val[s->val_len++] = ins[2][i];
    outs[0][i] = ins[1][i]; outs[1][i] = ins[0][i] * 0.5f;
  }
  if (frames > 0u) { s->last_cap0 = ins[0][0]; s->last_far0 = ins[1][0]; }
  s->total_frames += frames; return 0;
}
static struct adsp_kernel_vtable g_spy_vt = { w_u32_1, w_hash_spy, w_u32_16400, w_u32_128, w_u32_128, w_u32_3, w_u32_2, w_u32_0, w_u32_64,
                                              w_zero_16400, w_ok3, w_ok4, w_bs, w_ok1, w_pos_zero, w_rp, spy_proc, w_pi };
const struct adsp_kernel_vtable *dup_get_vt(int32_t is_w9) {
  static struct adsp_kernel_vtable w9_vt; static int w9_init = 0; if (!w9_init) { w9_vt = (struct adsp_kernel_vtable)ADSP_KERNEL_VTABLE(adsp_w9_aec_16k); w9_init = 1; }
  return is_w9 ? &w9_vt : &g_spy_vt;
}
void dup_rt_scope(int32_t enter) { if (enter) { ADSP_RT_SCOPE_ENTER(); } else { ADSP_RT_SCOPE_LEAVE(); } }

struct fifo_stress_arg { struct adsp_spsc_fifo *fifo; uint32_t total, abort_flag; pthread_t th; };
static void *fifo_producer_fn(void *p) {
  struct fifo_stress_arg *a = (struct fifo_stress_arg *)p; float tmp[32]; uint32_t sent = 0u;
  while (sent < a->total && !__atomic_load_n(&a->abort_flag, __ATOMIC_ACQUIRE)) {
    uint32_t ch = (a->total - sent < 17u) ? (a->total - sent) : 17u; for (uint32_t i = 0u; i < ch; i++) tmp[i] = (float)(sent + i);
    uint32_t n = adsp_fifo_push(a->fifo, tmp, ch); if (n == 0u) sched_yield(); sent += n;
  } return NULL;
}
void *dup_fifo_start_prod(struct adsp_spsc_fifo *f, uint32_t total) {
  struct fifo_stress_arg *a = (struct fifo_stress_arg *)calloc(1, sizeof(*a)); if (!a) return NULL; a->fifo = f; a->total = total;
  if (pthread_create(&a->th, NULL, fifo_producer_fn, a) != 0) { free(a); return NULL; } return a;
}
void dup_fifo_join_prod(void *h, int32_t abort_it) {
  struct fifo_stress_arg *a = (struct fifo_stress_arg *)h; if (!a) return; if (abort_it) __atomic_store_n(&a->abort_flag, 1u, __ATOMIC_RELEASE); pthread_join(a->th, NULL); free(a);
}

static int32_t mock_ca_pull(void *u, uint32_t nf, const struct adsp_ca_timestamp *ts, float *const *cp, uint32_t cc) {
  (void)ts; struct mock_ca_cap *m = (struct mock_ca_cap *)u; if (m->fail_next) { m->fail_next = 0; return -10863; }
  for (uint32_t c = 0u; c < cc; c++) for (uint32_t i = 0u; i < nf; i++) cp[c][i] = 0.25f * sinf(0.1f * (float)(m->seq + i));
  m->seq += nf; return ADSP_CA_OK;
}
int32_t dup_ca_init(struct adsp_ca_duplex_ctx *ctx, int32_t is_w9, void *slab, uint32_t sr, uint32_t hmax,
                    uint32_t cc, uint32_t fc, uint32_t sc, uint32_t nc, struct mock_ca_cap *cap,
                    struct adsp_spsc_fifo *ff, struct adsp_spsc_fifo *sf, struct adsp_shim_stats *st, struct adsp_ca_duplex_stats *dst) {
  int32_t rc = adsp_ca_duplex_ctx_init(ctx, dup_get_vt(is_w9), slab, sr, hmax, cc, fc, sc, nc, mock_ca_pull, cap, ff, sf, st, dst);
  if (rc == 0) adsp_gate_open(&ctx->gate); return rc;
}
static int32_t mock_aa_read(void *u, void *in_s, float *dst, int32_t n) {
  (void)in_s; struct mock_aa_in *m = (struct mock_aa_in *)u; m->calls++;
  if (m->mode == 1) { if (n > 0) memset(dst, 0, (size_t)n * sizeof(float)); return m->ret_val; }
  if (m->mode == 2) { int32_t r = (m->ret_val < 0 || m->ret_val > n) ? n : m->ret_val; if (r > 0) memset(dst, 0, (size_t)r * sizeof(float)); return r; }
  if (m->disconn_on_read) return ADSP_AA_ERR_DISCONNECTED;
  uint32_t take = (uint32_t)n > m->avail ? m->avail : (uint32_t)n;
  for (uint32_t i = 0u; i < take; i++) dst[i] = m->src[(m->pos + i) & 4095u];
  m->pos += take; m->avail -= take; m->frames_read_R += (int64_t)take;
  if (m->xrun_rise_on_drain > 0 && --m->xrun_rise_on_drain == 0) m->xrun_cnt++;
  return (int32_t)take;
}
int32_t dup_aa_init(struct adsp_aa_duplex_ctx *ctx, void *slab, uint32_t sr, uint32_t hmax, uint32_t sc, uint32_t nc,
                    struct mock_aa_in *mi, uint32_t icap, uint32_t lo, uint32_t hi, struct adsp_spsc_fifo *cf,
                    struct adsp_spsc_fifo *ff, struct adsp_spsc_fifo *sf, struct adsp_shim_stats *st, struct adsp_aa_duplex_account *acct, int32_t og) {
  if (!ctx || !slab || !mi) return -1;
  struct adsp_aa_input_ops ops = { mi, mock_aa_read, w_mock_aa_xrun, (mi->mode == 0) ? w_mock_aa_fr : NULL };
  int32_t rc = adsp_aa_duplex_ctx_init(ctx, &g_spy_vt, slab, sr, hmax, 1u, 1u, sc, nc, (void *)0x1111, &ops, icap, lo, hi, cf, ff, sf, st, acct);
  if (rc == 0 && og) adsp_gate_open(&ctx->gate); return rc;
}
void *dup_pair_close_fn(void) { return (void *)(uintptr_t)w_mock_pair_close; }
int32_t dup_prod_try(struct adsp_producer_gate *pg) { return adsp_producer_try_enter(pg); }
uint32_t dup_aa_teardown_req(const struct adsp_aa_duplex_ctx *c) { return __atomic_load_n(&c->teardown_req, __ATOMIC_ACQUIRE); }
#define ACC(f) o[i++] = __atomic_load_n(&a->f, __ATOMIC_RELAXED);
void dup_aa_read_acct(const struct adsp_aa_duplex_account *a, uint64_t *o) {
  int i = 0; ACC(handoff_frames) ACC(kernel_attempted_frames) ACC(kernel_ok_frames) ACC(speaker_frames) ACC(zero_filled_frames) ACC(repeated_frames) ACC(dropped_frames)
  ACC(discarded_resync_frames) ACC(resync_events) ACC(xrun_delta_sum) ACC(far_end_underflows) ACC(send_drops) ACC(capture_read_errors) }
void dup_ca_dstats(const struct adsp_ca_duplex_stats *d, uint64_t *o) { o[0] = __atomic_load_n(&d->ts_discontinuities, __ATOMIC_RELAXED); o[1] = __atomic_load_n(&d->capture_pull_errors, __ATOMIC_RELAXED); o[2] = __atomic_load_n(&d->far_end_underflows, __ATOMIC_RELAXED); o[3] = __atomic_load_n(&d->valid_frames, __ATOMIC_RELAXED); o[4] = __atomic_load_n(&d->invalid_frames, __ATOMIC_RELAXED); }
void dup_shim_stats(const struct adsp_shim_stats *s, uint64_t *o) { o[0] = __atomic_load_n(&s->frames_rendered, __ATOMIC_RELAXED); o[1] = __atomic_load_n(&s->min_callback_frames, __ATOMIC_RELAXED); o[2] = __atomic_load_n(&s->max_callback_frames, __ATOMIC_RELAXED); }
struct acct_reader_arg { const struct adsp_aa_duplex_account *acct; uint32_t stop; int32_t nfields; pthread_t th; };
static void *acct_reader_fn(void *p) {
  struct acct_reader_arg *a = (struct acct_reader_arg *)p; uint64_t sink = 0u, buf[13];
  while (!__atomic_load_n(&a->stop, __ATOMIC_ACQUIRE)) { dup_aa_read_acct(a->acct, buf); for (int32_t i = 0; i < a->nfields && i < 13; i++) sink += buf[i]; }
  return (void *)(uintptr_t)sink;
}
void *dup_acct_reader_start(const struct adsp_aa_duplex_account *a, int32_t nf) {
  if (!a) return NULL; struct acct_reader_arg *r = (struct acct_reader_arg *)calloc(1, sizeof(*r)); if (!r) return NULL;
  r->acct = a; r->nfields = nf; if (pthread_create(&r->th, NULL, acct_reader_fn, r) != 0) { free(r); return NULL; } return r;
}
void dup_acct_reader_stop(void *h) { struct acct_reader_arg *r = (struct acct_reader_arg *)h; if (!r) return; __atomic_store_n(&r->stop, 1u, __ATOMIC_RELEASE); pthread_join(r->th, NULL); free(r); }
