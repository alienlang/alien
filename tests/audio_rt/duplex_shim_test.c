/* tests/audio_rt/duplex_shim_test.c -- minimal C ABI/vtable/pthread bridge for Pure-Alien
 * tests/audio_rt/duplex_shim_driver.aln (trivial/mock/float callbacks live in audio_test_cb_s.aln). */
#include <math.h>
#include <pthread.h>
#include <sched.h>
#include <stddef.h>
#include <stdint.h>
#include <stdlib.h>

#include "android/adsp_aaudio_duplex.h"
#include "apple/adsp_coreaudio_duplex.h"
#include "linux/adsp_rt_interpose.h"
#include "native/adsp_fifo.h"
#include "native/adsp_gate.h"
#include "audio_test_cb_s.h" /* `--emit-header` of audio_test_cb_s.aln, generated next to the build objects. */

ADSP_DECLARE_KERNEL(adsp_w9_aec_16k);
/* audio_test_cb_s.aln `--emit-header` prototypes (any drift is a hard compile error) sit behind 1-line
 * exact-signature wrappers (IP widens each integer/pointer arg): no callback reads undefined upper-32-bit or FP registers. */
#define IP(p) ((int64_t)(uintptr_t)(p))
#define W_K(T, n) static T w_##n(void) { return (T)atcb_##n(); }
#define W_US(R, n, P) static R w_##n(void *u, void *s) { return (R)atcb_##n((P *)u, IP(s)); }
#define W_4(n, B, C, D) static int32_t w_##n(void *s, B b, C c, D d) { return (int32_t)atcb_##n(IP(s), IP(b), IP(c), IP(d)); }
W_K(uint32_t, u32_0) W_K(uint32_t, u32_1) W_K(uint32_t, u32_2) W_K(uint32_t, u32_3) W_K(uint32_t, u32_64) W_K(uint32_t, u32_128) W_K(uint32_t, u32_16400)
W_K(uint64_t, hash_spy) W_US(int32_t, mock_aa_xrun, const uint32_t) W_US(int64_t, mock_aa_fr, const uint64_t) W_US(int32_t, mock_pair_close, uint32_t)
W_4(ok4, uint32_t, const float *, uint32_t) W_4(bs, uint32_t, const double *, uint32_t) W_4(pi, const float *, float *, uint32_t)
static int32_t w_ok1(const void *s) { return (int32_t)atcb_ok1(IP(s)); } static int32_t w_ok3(void *s, uint32_t id, double v) { return (int32_t)atcb_ok3(IP(s), id, v); }
static int32_t w_rp(void *s, const struct adsp_event *e, uint32_t n) { return (int32_t)atcb_rp(IP(s), IP(e), n); } static int32_t w_pos_zero(const void *s, uint32_t *p) { return (int32_t)atcb_pos_zero(IP(s), p); }
static int32_t w_zero_16400(void *s, uint32_t r) { return (int32_t)atcb_zero_16400((uint64_t *)s, r); }
static int32_t spy_proc(void *s, const float *const *i, float *const *o, uint32_t n) { return n ? (int32_t)atcb_spy_proc(s, i[0], i[1], i[2], o[0], o[1], n) : 0; }
static int32_t mock_aa_read(void *u, void *s, float *d, int32_t n) { return (int32_t)atcb_mock_aa_read(u, u, IP(s), d, n); }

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
                   OF(adsp_spsc_fifo, rd_idx, 256) && OF(mock_aa_in, calls, 12) && OF(mock_aa_in, ret_val, 28) && OF(mock_aa_in, pos, 4) &&
                   OF(mock_aa_in, avail, 8) && OF(mock_aa_in, xrun_rise_on_drain, 20) && OF(mock_aa_in, disconn_on_read, 24) &&
                   OF(spy_slab, total_frames, 16388) && OF(spy_slab, last_cap0, 16392) && OF(spy_slab, last_far0, 16396) &&
                   sizeof(struct adsp_aa_input_ops) == 32 && OF(adsp_aa_input_ops, get_xrun_count, 16) &&
                   OF(adsp_aa_input_ops, get_frames_read, 24) && OF(adsp_aa_duplex_ctx, gate, 0) && OF(adsp_ca_duplex_ctx, gate, 0),
               "duplex_shim_test ABI layout mismatch");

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
/* Mock fn pointers for the driver's direct duplex ctx inits: 0 capture pull, 1 AAudio read, 2 xrun, 3 frames read, 4 pair close. */
void *dup_fn(int32_t k) {
  return k == 0 ? (void *)(uintptr_t)mock_ca_pull : k == 1 ? (void *)(uintptr_t)mock_aa_read : k == 2 ? (void *)(uintptr_t)w_mock_aa_xrun
       : k == 3 ? (void *)(uintptr_t)w_mock_aa_fr : (void *)(uintptr_t)w_mock_pair_close;
}
int32_t dup_gate_open(struct adsp_gate *g) { return adsp_gate_open(g); }
uint32_t dup_aa_teardown_req(const struct adsp_aa_duplex_ctx *c) { return __atomic_load_n(&c->teardown_req, __ATOMIC_ACQUIRE); }
#define ACC(f) o[i++] = __atomic_load_n(&a->f, __ATOMIC_RELAXED);
void dup_aa_read_acct(const struct adsp_aa_duplex_account *a, uint64_t *o) {
  int i = 0; ACC(handoff_frames) ACC(kernel_attempted_frames) ACC(kernel_ok_frames) ACC(speaker_frames) ACC(zero_filled_frames) ACC(repeated_frames) ACC(dropped_frames)
  ACC(discarded_resync_frames) ACC(resync_events) ACC(xrun_delta_sum) ACC(far_end_underflows) ACC(send_drops) ACC(capture_read_errors) }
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
