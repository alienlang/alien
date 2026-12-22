/* tests/audio_rt/native_shim_test.c -- minimal C ABI/vtable/pthread bridge for Pure-Alien
 * tests/audio_rt/native_shim_driver.aln (trivial/mock callbacks live in audio_test_cb_s.aln). */
#define _POSIX_C_SOURCE 200809L
#include <math.h>
#include <pthread.h>
#include <sched.h>
#include <stddef.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

#include "adsp_abi.h"
#include "apple/adsp_coreaudio.h"
#include "apple/adsp_coreaudio_duplex.h"
#include "android/adsp_aaudio.h"
#include "android/adsp_aaudio_duplex.h"
#include "native/adsp_fifo.h"
#include "native/adsp_gate.h"
#include "native/adsp_swap_rack.h"

ADSP_DECLARE_KERNEL(adsp_w1_gain_mix);
/* Exact `--emit-header` prototypes of audio_test_cb_s.aln (int64_t/pointer args only) behind 1-line exact-signature wrappers
 * (IP widens each integer/pointer arg): no C callback ever reads undefined upper-32-bit or mismatched integer/FP registers. */
#define IP(p) ((int64_t)(uintptr_t)(p))
#define W_K(T, n) extern int64_t atcb_##n(void); static T w_##n(void) { return (T)atcb_##n(); }
#define W_US(n, P) extern int64_t atcb_##n(P *, int64_t); static int32_t w_##n(void *u, void *s) { return (int32_t)atcb_##n((P *)u, IP(s)); }
#define W_4(n, B, C, D) extern int64_t atcb_##n(int64_t, int64_t, int64_t, int64_t); static int32_t w_##n(void *s, B b, C c, D d) { return (int32_t)atcb_##n(IP(s), IP(b), IP(c), IP(d)); }
W_K(uint32_t, u32_0) W_K(uint32_t, u32_1) W_K(uint32_t, u32_2) W_K(uint32_t, u32_3) W_K(uint32_t, u32_8) W_K(uint32_t, u32_16) W_K(uint32_t, u32_17)
W_K(uint32_t, u32_32) W_K(uint32_t, u32_64) W_K(uint32_t, u32_128) W_K(uint32_t, u32_huge) W_K(uint64_t, hash_dup) W_US(dmi_xrun, const uint32_t)
W_US(aa_gstate, const uint32_t) W_US(aa_start, uint32_t) W_US(aa_rstop, uint32_t) W_US(aa_close, uint32_t) W_4(ok4, uint32_t, const float *, uint32_t)
W_4(bs, uint32_t, const double *, uint32_t) W_4(err_pos4, const float *const *, float *const *, uint32_t) W_4(err_unst4, const float *const *, float *const *, uint32_t)
extern int64_t atcb_ok1(int64_t), atcb_ok3(int64_t, int64_t, int64_t), atcb_err_unst2(int64_t, int64_t), atcb_rp(int64_t, int64_t, int64_t), atcb_pos_zero(int64_t, uint32_t *);
extern int64_t atcb_zero_8(uint64_t *, int64_t), atcb_zero_ilv2(int64_t, int64_t, uint32_t *, int64_t), atcb_dmi_read(uint32_t *, int64_t, uint32_t *, int64_t);
extern int64_t atcb_aa_wait(uint64_t *, int64_t, int64_t, uint32_t *, int64_t);
static int32_t w_ok1(const void *s) { return (int32_t)atcb_ok1(IP(s)); } static int32_t w_ok3(void *s, uint32_t id, double v) { (void)v; return (int32_t)atcb_ok3(IP(s), id, 0); }
static int32_t w_rp(void *s, const struct adsp_event *e, uint32_t n) { return (int32_t)atcb_rp(IP(s), IP(e), n); } static int32_t w_err_unst2(void *s, uint32_t r) { return (int32_t)atcb_err_unst2(IP(s), r); }
static int32_t w_pos_zero(const void *s, uint32_t *p) { return (int32_t)atcb_pos_zero(IP(s), p); } static int32_t w_zero_8(void *s, uint32_t r) { return (int32_t)atcb_zero_8((uint64_t *)s, r); }
static int32_t w_zero_ilv2(void *s, const float *i, float *o, uint32_t n) { return (int32_t)atcb_zero_ilv2(IP(s), IP(i), (uint32_t *)(void *)o, n); }
static int32_t w_dmi_read(void *u, void *s, float *d, int32_t n) { return (int32_t)atcb_dmi_read((uint32_t *)u, IP(s), (uint32_t *)(void *)d, n); }
static int32_t w_aa_wait(void *u, void *s, int32_t c, int32_t *n, int64_t t) { return (int32_t)atcb_aa_wait((uint64_t *)u, IP(s), c, (uint32_t *)(void *)n, t); }

struct dup_spy_slab { float last_val0; uint32_t total_frames; };
struct ns_ctrl_s { int32_t c[6]; float spy[512]; }; /* 0:fail_at 1:calls 2:spy_cnt 3:dyn_co 4:fan_a 5:fan_b */
struct stale_arg { struct adsp_ca_ctx *ctx; uint32_t armed, go; int ok; };
struct live_prod_arg { struct adsp_producer_gate *pg; void *volatile *slab_p; struct adsp_kernel_vtable vt; uint32_t stop; uint64_t ok_p; pthread_t th; };
struct race_arg { struct adsp_ca_ctx *volatile *slot; uint32_t stop; uint64_t calls; };
struct ca_mgr_env { int32_t f[8]; struct adsp_ca_manager mgr; pthread_t stale_th, race_th; struct stale_arg sarg; struct adsp_ca_ctx *volatile race_ctx; struct race_arg rarg; struct adsp_ca_platform_ops ops; };
struct aa_mgr_env { int32_t f[14]; int64_t last_wait_tmo; struct adsp_aa_manager mgr; struct adsp_aa_platform_ops ops; };

#define OF(T, f, v) (offsetof(struct T, f) == (v))
_Static_assert(sizeof(struct adsp_shim_stats) == 96 && sizeof(struct adsp_spsc_fifo) == 384 && sizeof(struct adsp_aa_duplex_ctx) == 400 &&
                   sizeof(struct adsp_aa_duplex_account) == 112 && sizeof(struct adsp_ca_duplex_ctx) == 320 && sizeof(struct adsp_ca_duplex_stats) == 48 &&
                   sizeof(struct adsp_swap_rack) == 496 && sizeof(struct dup_spy_slab) == 8 && sizeof(struct adsp_event) == 24 && OF(ns_ctrl_s, spy, 24) &&
                   OF(ca_mgr_env, mgr, 32) && OF(aa_mgr_env, last_wait_tmo, 56) && OF(aa_mgr_env, mgr, 64) && OF(adsp_ca_manager, active_ctx, 136) &&
                   OF(adsp_ca_manager, retired_ctx, 152) && OF(adsp_ca_manager, slab, 160) && OF(adsp_ca_manager, failed, 200) && OF(adsp_ca_manager, prod_gate, 32) &&
                   OF(adsp_ca_manager, stats, 40) && OF(adsp_aa_manager, active_ctx, 208) && OF(adsp_aa_manager, retired_ctx, 224) && OF(adsp_aa_manager, slab, 232) &&
                   OF(adsp_aa_manager, failed, 280) && OF(adsp_aa_manager, prod_gate, 64) && OF(adsp_ca_ctx, extra_out_buf, 216) &&
                   OF(adsp_ca_ctx, last_frame0_gap, 248) && OF(adsp_aa_ctx, teardown_req, 12) && OF(adsp_aa_ctx, max_frames, 192) &&
                   OF(adsp_aa_ctx, last_frame0_gap, 232) && OF(adsp_ca_duplex_ctx, ts_baseline_valid, 292) && OF(adsp_ca_duplex_stats, ts_discontinuities, 24) &&
                   OF(adsp_aa_duplex_account, discarded_resync_frames, 56) && OF(adsp_swap_rack, active_idx, 416) && OF(adsp_swap_rack, swaps_completed, 456) &&
                   OF(adsp_ca_manager, slab_bytes, 168) && OF(adsp_ca_manager, slab_mlocked, 176) && OF(adsp_ca_manager, stats.restarts, 120) &&
                   OF(adsp_aa_manager, slab_bytes, 240) && OF(adsp_aa_manager, slab_mlocked, 248) && OF(adsp_aa_ctx, sample_rate, 196) &&
                   OF(adsp_ca_ctx, extra_out_chans, 224) && OF(adsp_ca_duplex_ctx, last_frame0_valid, 296) && OF(adsp_shim_stats, callbacks_rejected_unready, 8) &&
                   OF(adsp_shim_stats, chunk_errors, 48) && OF(adsp_shim_stats, ts_discontinuities, 56) && OF(adsp_shim_stats, frames_rendered, 72) &&
                   OF(adsp_shim_stats, restarts, 80) && OF(adsp_shim_stats, min_callback_frames, 88) && OF(adsp_shim_stats, max_callback_frames, 92) &&
                   OF(adsp_spsc_fifo, cap_frames, 8) && OF(adsp_spsc_fifo, chans, 12) && OF(adsp_spsc_fifo, mask, 16) && OF(adsp_spsc_fifo, wr_idx, 128) &&
                   OF(adsp_spsc_fifo, rd_idx, 256) && ADSP_AA_STATE_CLOSED == 12 && ADSP_AA_STATE_DISCONNECTED == 13,
               "native_shim_test ABI layout mismatch (AAUDIO_STREAM_STATE_CLOSED == 12, DISCONNECTED == 13)");

static inline void cpu_spin_pause(void) {
#if defined(__x86_64__)
  __asm__ volatile("pause" ::: "memory");
#elif defined(__aarch64__)
  __asm__ volatile("yield" ::: "memory");
#endif
}
#if defined(__SANITIZE_ADDRESS__) || defined(__SANITIZE_THREAD__)
int32_t ns_is_sanitized(void) { return 1; }
#elif defined(__has_feature)
int32_t ns_is_sanitized(void) { return __has_feature(address_sanitizer) || __has_feature(thread_sanitizer); }
#else
int32_t ns_is_sanitized(void) { return 0; }
#endif

/* ---- Instrumented kernel wrappers ---- */
static struct ns_ctrl_s g_ns = { {-1, 0, 0, 2, 0, 0}, {0} };
void *ns_ctrl_ptr(void) { return &g_ns; }
static uint32_t dyn_ch_out(void) { return (uint32_t)g_ns.c[3]; }
static int32_t wrap_proc_fault(void *s, const float *const *i, float *const *o, uint32_t n) {
  int c = __atomic_fetch_add(&g_ns.c[1], 1, __ATOMIC_RELAXED); if (g_ns.c[0] >= 0 && c == g_ns.c[0]) return ADSP_ERR_ARG;
  int32_t rc = adsp_w1_gain_mix_process(s, i, o, n); if (rc == ADSP_OK && o) for (uint32_t f = 0u; f < n; f++) { o[0][f] += 0.25f; o[1][f] += 0.25f; } return rc;
}
static int32_t wrap_proc_ilv_fault(void *s, const float *i, float *o, uint32_t n) {
  int c = __atomic_fetch_add(&g_ns.c[1], 1, __ATOMIC_RELAXED); if (g_ns.c[0] >= 0 && c == g_ns.c[0]) return ADSP_ERR_ARG;
  int32_t rc = adsp_w1_gain_mix_process_interleaved(s, i, o, n); if (rc == ADSP_OK && o) for (uint32_t f = 0u; f < n * 2u; f++) o[f] += 0.25f; return rc;
}
static int32_t wrap_proc_val_spy(void *s, const float *const *i, float *const *o, uint32_t n) { int32_t rc = adsp_w1_gain_mix_process(s, i, o, n);
  if (rc == ADSP_OK && i && i[3] && o) { for (uint32_t f = 0u; f < n; f++) { if ((uint32_t)g_ns.c[2] < 512u) g_ns.spy[g_ns.c[2]++] = i[3][f]; o[0][f] = i[0][f] + 10.0f * i[3][f]; o[1][f] = 77.0f; } } return rc;
}
static int32_t wrap_proc_extra_idx(void *s, const float *const *i, float *const *o, uint32_t n) { int32_t rc = adsp_w1_gain_mix_process(s, i, o, n);
  if (rc == ADSP_OK && o && o[1]) { float m = (float)(__atomic_fetch_add(&g_ns.c[1], 1, __ATOMIC_RELAXED) + 1) * 10.0f; for (uint32_t f = 0u; f < n; f++) o[1][f] = m; } return rc;
}
static int32_t swap_kA(void *s, const float *const *i, float *const *o, uint32_t n) { int32_t rc = adsp_w1_gain_mix_process(s, i, o, n); if (rc == ADSP_OK && o) for (uint32_t f = 0u; f < n; f++) { o[0][f] = 1.0f; o[1][f] = -1.0f; } return rc; }
static int32_t swap_kB(void *s, const float *const *i, float *const *o, uint32_t n) { int32_t rc = adsp_w1_gain_mix_process(s, i, o, n); if (rc == ADSP_OK && o) for (uint32_t f = 0u; f < n; f++) { o[0][f] = 3.0f; o[1][f] = 5.0f; } return rc; }
static int32_t swap_ip1(void *s, const float *const *i, float *const *o, uint32_t n) { (void)s; for (uint32_t f = 0u; f < n; f++) { float x0 = i[0][f], x1 = i[1][f]; o[0][f] = x0; o[1][f] = x1; } return ADSP_OK; }
static int32_t swap_ip3(void *s, const float *const *i, float *const *o, uint32_t n) { (void)s; for (uint32_t f = 0u; f < n; f++) { float x0 = i[0][f], x1 = i[1][f]; o[0][f] = 3.0f * x0; o[1][f] = 3.0f * x1; } return ADSP_OK; }
static int32_t swap_pa(void *s, const struct adsp_event *e, uint32_t n) { g_ns.c[4] += (int32_t)n; return adsp_w1_gain_mix_ring_push_n(s, e, n); }
static int32_t swap_pb(void *s, const struct adsp_event *e, uint32_t n) { g_ns.c[5] += (int32_t)n; return adsp_w1_gain_mix_ring_push_n(s, e, n); }
static int32_t ds_proc(void *s, const float *const *i, float *const *o, uint32_t n) { struct dup_spy_slab *st = (struct dup_spy_slab *)s; if (n > 0u) st->last_val0 = i[2][0];
  st->total_frames += n; for (uint32_t c = 0u; c < 2u; c++) memset(o[c], 0, (size_t)n * sizeof(float)); return 0; }

const struct adsp_kernel_vtable *ns_vt(int32_t kind) {
  static struct adsp_kernel_vtable vts[19]; static int inited = 0;
  if (!inited) {
    struct adsp_kernel_vtable base = ADSP_KERNEL_VTABLE(adsp_w1_gain_mix);
    for (int i = 0; i < 19; i++) vts[i] = base;
    vts[1].max_frames = w_u32_0; vts[2].process = wrap_proc_val_spy;
    vts[3].process = wrap_proc_fault; vts[3].process_interleaved = wrap_proc_ilv_fault;
    vts[4].slab_align = w_u32_huge; vts[5].process = wrap_proc_extra_idx;
    vts[6].channels_out = dyn_ch_out; vts[6].process = w_err_pos4;
    vts[7] = (struct adsp_kernel_vtable){ w_u32_1, w_hash_dup, w_u32_8, w_u32_128, w_u32_64, w_u32_3, w_u32_2, w_u32_0, w_u32_16,
                                          w_zero_8, w_ok3, w_ok4, w_bs, w_ok1, w_pos_zero, w_rp, ds_proc, w_zero_ilv2 };
    vts[8].process = swap_kA; vts[8].latency_frames = w_u32_17; vts[9].process = swap_kB; vts[10].process = w_err_unst4;
    vts[11].init = w_err_unst2; vts[12].process = swap_ip1; vts[13].process = swap_ip3;
    vts[14].process = swap_kA; vts[14].ring_push_n = swap_pa; vts[15].process = swap_kB; vts[15].ring_push_n = swap_pb;
    vts[16].max_frames = w_u32_32; vts[17].channels_in = w_u32_1; vts[18].channels_out = w_u32_1; inited = 1;
  }
  return (kind >= 0 && kind < 19) ? &vts[kind] : NULL;
}
int32_t ns_gate_op(struct adsp_gate *g, int32_t op) {
  return !g ? -1 : op == 0 ? (adsp_gate_publish_ready(g), 0) : (op == 1 ? adsp_gate_open(g) : (op == 2 ? (adsp_gate_mark_gap(g), 0) : adsp_gate_close_and_wait(g, 10000000ull)));
}
int32_t ns_prod_try(struct adsp_producer_gate *pg) { int32_t ok = adsp_producer_try_enter(pg); if (ok) adsp_producer_leave(pg); return ok; }
#define SR_LD(p, f) __atomic_load_n(&(p)->f, __ATOMIC_RELAXED)
uint32_t ns_sr_act_lat(const struct adsp_swap_rack *r) { return adsp_swap_rack_active_latency(r); }
uint32_t ns_sr_act_idx(const struct adsp_swap_rack *r) { return adsp_swap_rack_active_idx(r); } uint32_t ns_sr_state(const struct adsp_swap_rack *r) { return adsp_swap_rack_state(r); }
void ns_sr_tele(struct adsp_swap_rack *r, uint64_t *o) { o[0] = SR_LD(r, swaps_completed); o[1] = SR_LD(r, xfade_samples_rendered); o[2] = SR_LD(r, swap_errors); o[3] = SR_LD(r, process_errors); }
void ns_read_stats(const struct adsp_shim_stats *s, uint64_t *o) { o[0] = SR_LD(s, callbacks_rejected_unready); o[1] = SR_LD(s, ts_discontinuities); o[2] = SR_LD(s, chunk_errors); o[3] = SR_LD(s, restarts); }
void ns_dup_ca_info(const struct adsp_ca_duplex_ctx *c, const struct adsp_ca_duplex_stats *d, uint64_t *o) { o[0] = c->ts_baseline_valid; o[1] = c->last_frame0_valid; o[2] = SR_LD(d, ts_discontinuities); }
uint64_t ns_dup_acct_disc(const struct adsp_aa_duplex_account *a) { return SR_LD(a, discarded_resync_frames); }

/* ---- Pause-hook, stale, live producer, race, and swap-rack TSan pthread workers ---- */
struct pause_handle { uint32_t entered, release, exited; int32_t is_aa, frames, result; void *ctx; float *b0, *b1; pthread_t th; };
static void hook_ca_pause(struct adsp_ca_ctx *c, void *u, uint32_t st) { (void)c; struct pause_handle *h = (struct pause_handle *)u; if (st == ADSP_CA_HOOK_AFTER_ADMIT) { __atomic_store_n(&h->entered, 1u, __ATOMIC_RELEASE); while (!__atomic_load_n(&h->release, __ATOMIC_ACQUIRE)) cpu_spin_pause(); } }
static void hook_aa_pause(struct adsp_aa_ctx *c, void *u, uint32_t st) { (void)c; struct pause_handle *h = (struct pause_handle *)u; if (st == ADSP_AA_HOOK_AFTER_ADMIT) { __atomic_store_n(&h->entered, 1u, __ATOMIC_RELEASE); while (!__atomic_load_n(&h->release, __ATOMIC_ACQUIRE)) cpu_spin_pause(); } }
static void *pause_worker_fn(void *u) {
  struct pause_handle *h = (struct pause_handle *)u;
  if (h->is_aa) h->result = adsp_aa_data_callback((struct adsp_aa_ctx *)h->ctx, h->b0, h->frames);
  else { uint32_t fl = 0u; struct adsp_ca_buffer ob[2] = {{1u, (uint32_t)h->frames * 4u, h->b0}, {1u, (uint32_t)h->frames * 4u, h->b1}}; struct adsp_ca_buffer_list obl = {2u, ob}; h->result = adsp_ca_render_callback((struct adsp_ca_ctx *)h->ctx, &fl, NULL, (uint32_t)h->frames, NULL, &obl); }
  __atomic_store_n(&h->exited, 1u, __ATOMIC_RELEASE); return NULL;
}
void *ns_pause_start(int32_t is_aa, void *ctx, float *b0, float *b1, int32_t frames) {
  if (!ctx) return NULL;
  struct pause_handle *h = (struct pause_handle *)calloc(1, sizeof(*h)); if (!h) return NULL;
  h->is_aa = is_aa; h->frames = frames; h->b0 = b0; h->b1 = b1; h->ctx = ctx; h->result = -99;
  if (is_aa) { ((struct adsp_aa_ctx *)ctx)->test_hook = hook_aa_pause; ((struct adsp_aa_ctx *)ctx)->test_hook_user = h; }
  else { ((struct adsp_ca_ctx *)ctx)->test_hook = hook_ca_pause; ((struct adsp_ca_ctx *)ctx)->test_hook_user = h; }
  int rc = pthread_create(&h->th, NULL, pause_worker_fn, h);
  if (rc == 0) while (!__atomic_load_n(&h->entered, __ATOMIC_ACQUIRE) && !__atomic_load_n(&h->exited, __ATOMIC_ACQUIRE)) sched_yield();
  if (is_aa) { ((struct adsp_aa_ctx *)ctx)->test_hook = NULL; ((struct adsp_aa_ctx *)ctx)->test_hook_user = NULL; }
  else { ((struct adsp_ca_ctx *)ctx)->test_hook = NULL; ((struct adsp_ca_ctx *)ctx)->test_hook_user = NULL; }
  if (rc != 0 || !__atomic_load_n(&h->entered, __ATOMIC_ACQUIRE)) { if (rc == 0) pthread_join(h->th, NULL); free(h); return NULL; } return h;
}
void ns_pause_release(void *vh) { struct pause_handle *h = (struct pause_handle *)vh; if (!h) return; __atomic_store_n(&h->release, 1u, __ATOMIC_RELEASE); pthread_join(h->th, NULL); free(h); }

static void *stale_fn(void *u) {
  struct stale_arg *a = (struct stale_arg *)u; __atomic_store_n(&a->armed, 1u, __ATOMIC_RELEASE);
  while (!__atomic_load_n(&a->go, __ATOMIC_ACQUIRE)) sched_yield();
  float z0[16], z1[16]; for (int i = 0; i < 16; i++) z0[i] = z1[i] = 1.0f;
  uint32_t fl = 0u; struct adsp_ca_buffer ob[2] = {{1u, 64u, z0}, {1u, 64u, z1}}; struct adsp_ca_buffer_list obl = {2u, ob};
  int32_t r = adsp_ca_render_callback(a->ctx, &fl, NULL, 16u, NULL, &obl);
  __atomic_store_n(&a->ok, (r == ADSP_CA_OK && (fl & ADSP_CA_ACTION_OUTPUT_IS_SILENCE) != 0u && z0[0] == 0.0f) ? 1 : 0, __ATOMIC_RELEASE); return NULL;
}
static void *live_prod_fn(void *u) {
  struct live_prod_arg *a = (struct live_prod_arg *)u; struct adsp_event ev = {.kind = ADSP_EV_PARAM, .flags = ADSP_EV_FLAG_SINGLE, .value = 0.5};
  struct timespec ts = {0, 1000000};
  while (!__atomic_load_n(&a->stop, __ATOMIC_ACQUIRE)) {
    if (adsp_producer_try_enter(a->pg)) {
      void *sl = *a->slab_p; uint32_t pos = 0u;
      if (sl && a->vt.position(sl, &pos) == ADSP_OK) { ev.when = pos; if (a->vt.ring_push_n(sl, &ev, 1u) == ADSP_OK) __atomic_fetch_add(&a->ok_p, 1u, __ATOMIC_RELAXED); }
      adsp_producer_leave(a->pg);
    }
    nanosleep(&ts, NULL);
  } return NULL;
}
static void *race_audio_fn(void *u) {
  struct race_arg *a = (struct race_arg *)u; float b0[64] = {0}, b1[64] = {0};
  struct adsp_ca_buffer ob[2] = {{1u, 256u, b0}, {1u, 256u, b1}}; struct adsp_ca_buffer_list obl = {2u, ob};
  while (!__atomic_load_n(&a->stop, __ATOMIC_ACQUIRE)) {
    struct adsp_ca_ctx *c = __atomic_load_n(a->slot, __ATOMIC_ACQUIRE);
    if (c) { uint32_t fl = 0u; (void)adsp_ca_render_callback(c, &fl, NULL, 64u, NULL, &obl); __atomic_fetch_add(&a->calls, 1u, __ATOMIC_RELAXED); }
  } return NULL;
}
static int mca_create(void *u, struct adsp_ca_ctx *c, uint32_t sr, uint32_t hm, uint32_t *es, uint32_t *eh, void **oh) {
  struct ca_mgr_env *e = (struct ca_mgr_env *)u; if (e->f[2]) { *oh = NULL; return -100; }
  *es = e->f[0] ? (sr + 1000u) : sr; *eh = hm; *oh = (void *)c;
  if (e->f[6]) { __atomic_store_n(&e->race_ctx, c, __ATOMIC_RELEASE); e->rarg.slot = &e->race_ctx; __atomic_store_n(&e->rarg.stop, 0u, __ATOMIC_RELEASE); if (pthread_create(&e->race_th, NULL, race_audio_fn, &e->rarg) != 0) return -1; e->f[7] = 1; } return 0;
}
static int mca_stop(void *u, void *h) { (void)h; struct ca_mgr_env *e = (struct ca_mgr_env *)u; e->f[3]++; if (e->f[6] && e->f[7]) __atomic_store_n(&e->rarg.stop, 1u, __ATOMIC_RELEASE); return e->f[1] ? -1 : 0; }
static int mca_dispose(void *u, void *h) {
  (void)h; struct ca_mgr_env *e = (struct ca_mgr_env *)u; e->f[4]++;
  if (e->f[5]) { __atomic_store_n(&e->sarg.go, 1u, __ATOMIC_RELEASE); pthread_join(e->stale_th, NULL); e->f[5] = 0; }
  if (e->f[6] && e->f[7]) { pthread_join(e->race_th, NULL); __atomic_store_n(&e->race_ctx, NULL, __ATOMIC_RELEASE); e->f[7] = 0; } return 0;
}
void *ns_ca_mgr_new(uint32_t hmax, uint64_t tmo, int32_t rm) {
  struct ca_mgr_env *e = (struct ca_mgr_env *)calloc(1, sizeof(*e)); if (!e) return NULL;
  e->f[6] = rm; e->ops = (struct adsp_ca_platform_ops){ e, mca_create, mca_stop, mca_dispose };
  adsp_ca_manager_init(&e->mgr, &e->ops, hmax, 2u, 0u, tmo); return e;
}
void ns_ca_mgr_free(void *ve) {
  struct ca_mgr_env *e = (struct ca_mgr_env *)ve; if (!e) return;
  if (e->f[5]) { __atomic_store_n(&e->sarg.go, 1u, __ATOMIC_RELEASE); pthread_join(e->stale_th, NULL); e->f[5] = 0; }
  if (e->f[7]) { __atomic_store_n(&e->rarg.stop, 1u, __ATOMIC_RELEASE); pthread_join(e->race_th, NULL); __atomic_store_n(&e->race_ctx, NULL, __ATOMIC_RELEASE); e->f[7] = 0; } free(e);
}
int32_t ns_ca_mgr_spawn_stale(void *ve) {
  if (!ve) return -1; struct ca_mgr_env *e = (struct ca_mgr_env *)ve;
  e->sarg = (struct stale_arg){ e->mgr.active_ctx, 0u, 0u, 0 };
  if (pthread_create(&e->stale_th, NULL, stale_fn, &e->sarg) != 0) return -1;
  while (!__atomic_load_n(&e->sarg.armed, __ATOMIC_ACQUIRE)) sched_yield(); e->f[5] = 1; return 0;
}
void *ns_ca_mgr_start_prod(void *ve) {
  if (!ve) return NULL; struct ca_mgr_env *e = (struct ca_mgr_env *)ve;
  struct live_prod_arg *p = (struct live_prod_arg *)calloc(1, sizeof(*p)); if (!p) return NULL;
  p->pg = &e->mgr.prod_gate; p->slab_p = (void *volatile *)&e->mgr.slab; p->vt = *ns_vt(0);
  if (pthread_create(&p->th, NULL, live_prod_fn, p) != 0) { free(p); return NULL; } return p;
}
uint64_t ns_prod_pushes(void *vp) { return vp ? __atomic_load_n(&((struct live_prod_arg *)vp)->ok_p, __ATOMIC_RELAXED) : 0u; }
void ns_prod_stop(void *vp) { if (!vp) return; struct live_prod_arg *p = (struct live_prod_arg *)vp; __atomic_store_n(&p->stop, 1u, __ATOMIC_RELEASE); pthread_join(p->th, NULL); free(p); }
void ns_ca_mgr_atomic_info(void *ve, uint64_t *o2) { struct ca_mgr_env *e = (struct ca_mgr_env *)ve; o2[0] = (uint64_t)__atomic_load_n(&e->sarg.ok, __ATOMIC_ACQUIRE); o2[1] = __atomic_load_n(&e->rarg.calls, __ATOMIC_RELAXED); }

/* ---- AAudio manager mock & duplex/swap-rack stress helpers ---- */
static int select_alt_cb(void *u, uint32_t eff, struct adsp_kernel_vtable *out) { (void)u; *out = *ns_vt(0); if (eff == 96000u) out->max_frames = w_u32_64; return 0; }
static int fail_sel_cb(void *u, uint32_t eff, struct adsp_kernel_vtable *out) { (void)u; (void)eff; (void)out; return -1; }
static int maa_open(void *u, struct adsp_aa_ctx *c, uint32_t rr, uint32_t ch, uint32_t hm, struct adsp_aa_stream_info *in, void **os) {
  (void)hm; struct aa_mgr_env *e = (struct aa_mgr_env *)u; e->f[9]++; if (e->f[7] == 2) e->f[2] = ADSP_AA_STATE_OPEN;
  in->format = ADSP_AA_FORMAT_PCM_FLOAT; in->sample_rate = (e->f[7] == 2) ? (int32_t)rr : e->f[1];
  in->channel_count = (int32_t)ch; in->buffer_capacity = e->f[0]; *os = (e->f[7] == 2) ? (void *)0xAA44 : (void *)c; return 0;
}
void *ns_aa_mgr_new(int32_t m, uint32_t er, uint64_t gt, uint64_t st) {
  struct aa_mgr_env *e = (struct aa_mgr_env *)calloc(1, sizeof(*e)); if (!e) return NULL;
  e->f[7] = m; e->f[1] = (int32_t)er; e->f[0] = 256; e->f[2] = (m == 1) ? ADSP_AA_STATE_OPEN : ADSP_AA_STATE_STARTED; e->f[8] = ADSP_AA_STATE_STOPPED;
  e->ops = (struct adsp_aa_platform_ops){ e, maa_open, w_aa_start, w_aa_gstate, w_aa_rstop, w_aa_wait, w_aa_close, NULL };
  adsp_aa_manager_init(&e->mgr, &e->ops, 512u, 2u, 0u, gt, st); return e;
}
int32_t ns_aa_mgr_start(void *ve, uint32_t sr, int32_t sk) { return adsp_aa_manager_start_or_restart(&((struct aa_mgr_env *)ve)->mgr, ns_vt(0), sr, sk==1?select_alt_cb:(sk==2?fail_sel_cb:NULL), NULL, NULL, NULL); }
int32_t ns_aa_mgr_poll(void *ve, uint32_t sr, int32_t sk) { return adsp_aa_manager_poll_teardown(&((struct aa_mgr_env *)ve)->mgr, ns_vt(0), sr, sk==1?select_alt_cb:NULL, NULL, NULL, NULL); }
static int32_t dca_pull(void *u, uint32_t nf, const struct adsp_ca_timestamp *t, float *const *c, uint32_t nc) { (void)u; (void)t; for (uint32_t i = 0u; i < nc; i++) memset(c[i], 0, (size_t)nf * sizeof(float)); return ADSP_CA_OK; }
void *ns_dca_pull_fn(void) { return (void *)(uintptr_t)dca_pull; }
int32_t ns_dup_aa_init(struct adsp_aa_duplex_ctx *c, void *sl, uint32_t sr, void *mi, uint32_t lw, uint32_t hw,
                       struct adsp_spsc_fifo *cf, struct adsp_spsc_fifo *ff, struct adsp_spsc_fifo *sf, struct adsp_aa_duplex_account *ac, int32_t og) {
  struct adsp_aa_input_ops ops = { mi, w_dmi_read, w_dmi_xrun, NULL };
  int32_t rc = adsp_aa_duplex_ctx_init(c, ns_vt(7), sl, sr, 64u, 1u, 1u, 1u, 1u, NULL, &ops, 128u, lw, hw, cf, ff, sf, NULL, ac);
  if (rc == 0 && og) adsp_gate_open(&c->gate); return rc;
}
struct swap_stress_h { struct adsp_swap_rack *rack; int stop, rt_err; pthread_t rt_t, pr_t; };
static void *ss_rt(void *u) {
  struct swap_stress_h *c = (struct swap_stress_h *)u; float i0[64], i1[64], o0[64], o1[64];
  for (uint32_t i = 0u; i < 64u; i++) { i0[i] = 0.25f; i1[i] = -0.25f; }
  const float *ins[4] = { i0, i1, i0, i1 }; float *outs[2] = { o0, o1 };
  while (!__atomic_load_n(&c->stop, __ATOMIC_ACQUIRE)) { if (adsp_swap_rack_process(c->rack, ins, outs, 32u) != ADSP_OK || !isfinite(o0[0]) || !isfinite(o1[31])) __atomic_store_n(&c->rt_err, 1, __ATOMIC_RELEASE); cpu_spin_pause(); }
  return NULL;
}
static void *ss_pr(void *u) {
  struct swap_stress_h *c = (struct swap_stress_h *)u; struct adsp_event ev = {.kind = ADSP_EV_PARAM, .flags = ADSP_EV_FLAG_SINGLE, .value = 0.5};
  while (!__atomic_load_n(&c->stop, __ATOMIC_ACQUIRE)) { (void)adsp_swap_rack_push_events(c->rack, &ev, 1u); cpu_spin_pause(); }
  return NULL;
}
void *ns_swap_stress_start(struct adsp_swap_rack *r) {
  struct swap_stress_h *h = (struct swap_stress_h *)calloc(1, sizeof(*h)); if (!h) return NULL; h->rack = r;
  if (pthread_create(&h->rt_t, NULL, ss_rt, h) != 0) { free(h); return NULL; }
  if (pthread_create(&h->pr_t, NULL, ss_pr, h) != 0) { __atomic_store_n(&h->stop, 1, __ATOMIC_RELEASE); pthread_join(h->rt_t, NULL); free(h); return NULL; } return h;
}
int32_t ns_swap_stress_stop(void *vh) {
  struct swap_stress_h *h = (struct swap_stress_h *)vh; if (!h) return 1;
  __atomic_store_n(&h->stop, 1, __ATOMIC_RELEASE); pthread_join(h->rt_t, NULL); pthread_join(h->pr_t, NULL);
  int32_t err = __atomic_load_n(&h->rt_err, __ATOMIC_ACQUIRE); free(h); return err;
}
