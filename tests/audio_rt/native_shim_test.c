/* tests/audio_rt/native_shim_test.c -- minimal C ABI/vtable/pthread bridge for Pure-Alien
 * tests/audio_rt/native_shim_driver.aln (sections 8.1, 8.2, 8.5, 8.6 & swap-rack suite). */
#define _POSIX_C_SOURCE 200809L

#include <math.h>
#include <pthread.h>
#include <sched.h>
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

static inline void cpu_spin_pause(void) {
#if defined(__x86_64__)
  __asm__ volatile("pause" ::: "memory");
#elif defined(__aarch64__)
  __asm__ volatile("yield" ::: "memory");
#else
  __asm__ volatile("" ::: "memory");
#endif
}

void ns_sleep_ms(uint32_t ms) {
  struct timespec ts = { (time_t)(ms / 1000u), (long)((ms % 1000u) * 1000000u) };
  nanosleep(&ts, NULL);
}

int32_t ns_is_sanitized(void) {
#if defined(__SANITIZE_ADDRESS__) || defined(__SANITIZE_THREAD__)
  return 1;
#elif defined(__has_feature)
#if __has_feature(address_sanitizer) || __has_feature(thread_sanitizer)
  return 1;
#else
  return 0;
#endif
#else
  return 0;
#endif
}

/* ---- Instrumented kernel wrappers ---- */
static uint32_t zero_mf(void) { return 0u; }
static uint32_t alt64_mf(void) { return 64u; }
static uint32_t alt32_mf(void) { return 32u; }
static uint32_t alt1_ch(void) { return 1u; }
static uint32_t huge_align(void) { return 0x80000000u; }
static uint32_t g_dyn_ch_out = 2u;
static uint32_t dyn_ch_out(void) { return g_dyn_ch_out; }
static int g_fail_chunk_at = -1, g_chunk_calls = 0;
static float g_spy_val_seen[512];
static uint32_t g_spy_val_count = 0u, g_fanout_a = 0u, g_fanout_b = 0u;

void ns_set_ctrl(int32_t which, int32_t val) {
  switch (which) {
    case 0: g_fail_chunk_at = val; break;
    case 1: g_chunk_calls = val; break;
    case 2: g_spy_val_count = (uint32_t)val; break;
    case 3: g_dyn_ch_out = (uint32_t)val; break;
    case 4: g_fanout_a = (uint32_t)val; break;
    case 5: g_fanout_b = (uint32_t)val; break;
  }
}
uint32_t ns_get_ctrl(int32_t which) {
  switch (which) {
    case 1: return (uint32_t)g_chunk_calls;
    case 2: return g_spy_val_count;
    case 4: return g_fanout_a;
    case 5: return g_fanout_b;
    default: return 0u;
  }
}
float ns_spy_val_at(uint32_t idx) { return (idx < 512u) ? g_spy_val_seen[idx] : -99.0f; }

static int32_t wrap_proc_fault(void *s, const float *const *i, float *const *o, uint32_t n) {
  int c = __atomic_fetch_add(&g_chunk_calls, 1, __ATOMIC_RELAXED);
  if (g_fail_chunk_at >= 0 && c == g_fail_chunk_at) return ADSP_ERR_ARG;
  int32_t rc = adsp_w1_gain_mix_process(s, i, o, n);
  if (rc == ADSP_OK && o) for (uint32_t f = 0u; f < n; f++) { o[0][f] += 0.25f; o[1][f] += 0.25f; }
  return rc;
}
static int32_t wrap_proc_ilv_fault(void *s, const float *i, float *o, uint32_t n) {
  int c = __atomic_fetch_add(&g_chunk_calls, 1, __ATOMIC_RELAXED);
  if (g_fail_chunk_at >= 0 && c == g_fail_chunk_at) return ADSP_ERR_ARG;
  int32_t rc = adsp_w1_gain_mix_process_interleaved(s, i, o, n);
  if (rc == ADSP_OK && o) for (uint32_t f = 0u; f < n * 2u; f++) o[f] += 0.25f;
  return rc;
}
static int32_t wrap_proc_val_spy(void *s, const float *const *i, float *const *o, uint32_t n) {
  int32_t rc = adsp_w1_gain_mix_process(s, i, o, n);
  if (rc == ADSP_OK && i && i[3] && o)
    for (uint32_t f = 0u; f < n; f++) {
      if (g_spy_val_count < 512u) g_spy_val_seen[g_spy_val_count++] = i[3][f];
      o[0][f] = i[0][f] + 10.0f * i[3][f]; o[1][f] = 77.0f;
    }
  return rc;
}
static int32_t wrap_proc_pos_err(void *s, const float *const *i, float *const *o, uint32_t n) {
  (void)s; (void)i; (void)o; (void)n; return 1;
}
static int32_t wrap_proc_extra_idx(void *s, const float *const *i, float *const *o, uint32_t n) {
  int32_t rc = adsp_w1_gain_mix_process(s, i, o, n);
  if (rc == ADSP_OK && o && o[1]) {
    float mark = (float)(__atomic_fetch_add(&g_chunk_calls, 1, __ATOMIC_RELAXED) + 1) * 10.0f;
    for (uint32_t f = 0u; f < n; f++) o[1][f] = mark;
  }
  return rc;
}
static int32_t swap_kA(void *s, const float *const *i, float *const *o, uint32_t n) {
  int32_t rc = adsp_w1_gain_mix_process(s, i, o, n);
  if (rc == ADSP_OK && o) for (uint32_t f = 0u; f < n; f++) { o[0][f] = 1.0f; o[1][f] = -1.0f; }
  return rc;
}
static int32_t swap_kB(void *s, const float *const *i, float *const *o, uint32_t n) {
  int32_t rc = adsp_w1_gain_mix_process(s, i, o, n);
  if (rc == ADSP_OK && o) for (uint32_t f = 0u; f < n; f++) { o[0][f] = 3.0f; o[1][f] = 5.0f; }
  return rc;
}
static int32_t swap_fail(void *s, const float *const *i, float *const *o, uint32_t n) { (void)s; (void)i; (void)o; (void)n; return ADSP_ERR_UNSTABLE; }
static int32_t swap_init_err(void *s, uint32_t sr) { (void)s; (void)sr; return ADSP_ERR_UNSTABLE; }
static int32_t swap_ip1(void *s, const float *const *i, float *const *o, uint32_t n) {
  (void)s; for (uint32_t f = 0u; f < n; f++) { float x0 = i[0][f], x1 = i[1][f]; o[0][f] = x0; o[1][f] = x1; } return ADSP_OK;
}
static int32_t swap_ip3(void *s, const float *const *i, float *const *o, uint32_t n) {
  (void)s; for (uint32_t f = 0u; f < n; f++) { float x0 = i[0][f], x1 = i[1][f]; o[0][f] = 3.0f * x0; o[1][f] = 3.0f * x1; } return ADSP_OK;
}
static int32_t swap_pa(void *s, const struct adsp_event *e, uint32_t n) { g_fanout_a += n; return adsp_w1_gain_mix_ring_push_n(s, e, n); }
static int32_t swap_pb(void *s, const struct adsp_event *e, uint32_t n) { g_fanout_b += n; return adsp_w1_gain_mix_ring_push_n(s, e, n); }
static uint32_t swap_lat_17(void) { return 17u; }

/* Duplex spy kernel (3 in, 2 out, max_frames=64). */
struct dup_spy_slab { float last_val0; uint32_t total_frames; };
static uint32_t ds_abi(void) { return ADSP_ABI_VERSION_V1; }
static uint64_t ds_hash(void) { return 0x44555031ull; }
static uint32_t ds_sb(void) { return (uint32_t)sizeof(struct dup_spy_slab); }
static uint32_t ds_sa(void) { return 128u; }
static uint32_t ds_mf(void) { return 64u; }
static uint32_t ds_ci(void) { return 3u; }
static uint32_t ds_co(void) { return 2u; }
static uint32_t ds_lat(void) { return 0u; }
static uint32_t ds_rc(void) { return 16u; }
static int32_t ds_init(void *s, uint32_t sr) { (void)sr; memset(s, 0, sizeof(struct dup_spy_slab)); return 0; }
static int32_t ds_ps(void *s, uint32_t i, double v) { (void)s; (void)i; (void)v; return 0; }
static int32_t ds_ts(void *s, uint32_t i, const float *d, uint32_t n) { (void)s; (void)i; (void)d; (void)n; return 0; }
static int32_t ds_bs(void *s, uint32_t i, const double *d, uint32_t n) { (void)s; (void)i; (void)d; (void)n; return 0; }
static int32_t ds_pf(const void *s) { (void)s; return 0; }
static int32_t ds_pos(const void *s, uint32_t *o) { (void)s; if (o) *o = 0u; return 0; }
static int32_t ds_rp(void *s, const struct adsp_event *e, uint32_t n) { (void)s; (void)e; (void)n; return 0; }
static int32_t ds_proc(void *s, const float *const *i, float *const *o, uint32_t n) {
  struct dup_spy_slab *st = (struct dup_spy_slab *)s;
  if (n > 0u) st->last_val0 = i[2][0];
  st->total_frames += n;
  for (uint32_t c = 0u; c < 2u; c++) memset(o[c], 0, (size_t)n * sizeof(float));
  return 0;
}
static int32_t ds_proci(void *s, const float *i, float *o, uint32_t n) { (void)s; (void)i; memset(o, 0, (size_t)n * 2u * sizeof(float)); return 0; }

const struct adsp_kernel_vtable *ns_vt(int32_t kind) {
  static struct adsp_kernel_vtable vts[19];
  static int inited = 0;
  if (!inited) {
    struct adsp_kernel_vtable base = ADSP_KERNEL_VTABLE(adsp_w1_gain_mix);
    for (int i = 0; i < 19; i++) vts[i] = base;
    vts[1].max_frames = zero_mf;
    vts[2].process = wrap_proc_val_spy;
    vts[3].process = wrap_proc_fault; vts[3].process_interleaved = wrap_proc_ilv_fault;
    vts[4].slab_align = huge_align;
    vts[5].process = wrap_proc_extra_idx;
    vts[6].channels_out = dyn_ch_out; vts[6].process = wrap_proc_pos_err;
    vts[7] = (struct adsp_kernel_vtable){ ds_abi, ds_hash, ds_sb, ds_sa, ds_mf, ds_ci, ds_co, ds_lat, ds_rc,
                                          ds_init, ds_ps, ds_ts, ds_bs, ds_pf, ds_pos, ds_rp, ds_proc, ds_proci };
    vts[8].process = swap_kA; vts[8].latency_frames = swap_lat_17;
    vts[9].process = swap_kB; vts[10].process = swap_fail;
    vts[11].init = swap_init_err; vts[12].process = swap_ip1; vts[13].process = swap_ip3;
    vts[14].process = swap_kA; vts[14].ring_push_n = swap_pa;
    vts[15].process = swap_kB; vts[15].ring_push_n = swap_pb;
    vts[16].max_frames = alt32_mf; vts[17].channels_in = alt1_ch; vts[18].channels_out = alt1_ch;
    inited = 1;
  }
  return (kind >= 0 && kind < 19) ? &vts[kind] : NULL;
}

uint64_t ns_sizeof(int32_t w) {
  switch (w) {
    case 0: return sizeof(struct adsp_shim_stats);
    case 1: return sizeof(struct adsp_spsc_fifo);
    case 2: return sizeof(struct adsp_aa_duplex_ctx);
    case 3: return sizeof(struct adsp_aa_duplex_account);
    case 4: return sizeof(struct adsp_ca_duplex_ctx);
    case 5: return sizeof(struct adsp_ca_duplex_stats);
    case 6: return sizeof(struct adsp_swap_rack);
    case 7: return sizeof(struct dup_spy_slab);
    default: return 0u;
  }
}

void *ns_slab_alloc(int32_t kind, uint32_t sr, int32_t *ml_out) {
  const struct adsp_kernel_vtable *vt = ns_vt(kind);
  int ml = 0;
  void *s = adsp_slab_alloc(vt->slab_bytes(), vt->slab_align(), &ml);
  if (ml_out) *ml_out = ml;
  if (s && sr > 0u && vt->init(s, sr) != ADSP_OK) { adsp_slab_free(s, vt->slab_bytes(), ml); return NULL; }
  return s;
}
void ns_slab_free(int32_t kind, void *s, int32_t ml) { adsp_slab_free(s, ns_vt(kind)->slab_bytes(), ml); }
int32_t ns_slab_init(int32_t kind, void *s, uint32_t sr) { return ns_vt(kind)->init(s, sr); }
int32_t ns_slab_pos(int32_t kind, const void *s, uint32_t *out) { return ns_vt(kind)->position(s, out); }
int32_t ns_ref_3x128(void *slab, float *i0, float *i1, float *i2, float *i3, float *r0, float *r1) {
  for (uint32_t off = 0u; off < 384u; off += 128u) {
    const float *ri[4] = { i0 + off, i1 + off, i2 + off, i3 + off };
    float *ro[2] = { r0 + off, r1 + off };
    int32_t rc = adsp_w1_gain_mix_process(slab, ri, ro, 128u);
    if (rc != ADSP_OK) return rc;
  }
  return ADSP_OK;
}

/* ---- CoreAudio & AAudio ctx helpers ---- */
int32_t ns_ca_gate_op(struct adsp_ca_ctx *c, int32_t op) {
  if (!c) return -1;
  if (op == 0) { adsp_gate_publish_ready(&c->gate); return 0; }
  return adsp_gate_open(&c->gate);
}
int32_t ns_aa_gate_op(struct adsp_aa_ctx *c, int32_t op) {
  if (!c) return -1;
  if (op == 0) { adsp_gate_publish_ready(&c->gate); return 0; }
  if (op == 1) return adsp_gate_open(&c->gate);
  if (op == 2) { adsp_gate_mark_gap(&c->gate); return 0; }
  if (op == 3) { __atomic_store_n(&c->teardown_req, 0u, __ATOMIC_RELAXED); return 0; }
  return adsp_gate_close_and_wait(&c->gate, 10000000ull);
}
uint32_t ns_ca_ctx_u32(const struct adsp_ca_ctx *c, int32_t fld) {
  if (!c) return 0u;
  if (fld == 0) return c->last_frame0_gap;
  return c->extra_out_chans;
}
float ns_ca_extra_out_at(const struct adsp_ca_ctx *c, uint32_t idx) { return c ? c->extra_out_buf[idx] : 0.0f; }
uint32_t ns_aa_ctx_u32(const struct adsp_aa_ctx *c, int32_t fld) {
  if (!c) return 0u;
  if (fld == 0) return c->last_frame0_gap;
  if (fld == 1) return c->max_frames;
  return c->sample_rate;
}
void ns_read_stats(const struct adsp_shim_stats *s, uint64_t *o4) {
  o4[0] = s->callbacks_rejected_unready; o4[1] = s->ts_discontinuities;
  o4[2] = s->chunk_errors; o4[3] = s->restarts;
}

int32_t ns_ca_cb(struct adsp_ca_ctx *c, uint32_t *fl, int32_t has_ts, double ts_val, uint32_t ts_fl,
                 uint32_t nf, int32_t in_cnt, float *i0, float *i1, float *i2, float *i3,
                 int32_t out_cnt, void *o0, void *o1, uint32_t obytes) {
  struct adsp_ca_buffer ib[4] = { {1u, nf * 4u, i0}, {1u, nf * 4u, i1}, {1u, nf * 4u, i2}, {1u, nf * 4u, i3} };
  struct adsp_ca_buffer_list ibl = { (uint32_t)in_cnt, ib };
  struct adsp_ca_buffer ob[2] = { {1u, obytes, o0}, {1u, obytes, o1} };
  struct adsp_ca_buffer_list obl = { (uint32_t)out_cnt, ob };
  struct adsp_ca_timestamp ts = { ts_val, ts_fl };
  return adsp_ca_render_callback(c, fl, has_ts ? &ts : NULL, nf, in_cnt > 0 ? &ibl : NULL, &obl);
}

/* ---- Pause-hook pthread workers (Test 4 & Test 6) ---- */
struct pause_handle {
  uint32_t entered, release, exited;
  int32_t is_aa, frames, result;
  struct adsp_ca_ctx *cctx; struct adsp_aa_ctx *actx;
  float *b0, *b1;
  pthread_t th;
};
static void hook_ca_pause(struct adsp_ca_ctx *c, void *u, uint32_t st) {
  (void)c; struct pause_handle *h = (struct pause_handle *)u;
  if (st == ADSP_CA_HOOK_AFTER_ADMIT) { __atomic_store_n(&h->entered, 1u, __ATOMIC_RELEASE); while (!__atomic_load_n(&h->release, __ATOMIC_ACQUIRE)) cpu_spin_pause(); }
}
static void hook_aa_pause(struct adsp_aa_ctx *c, void *u, uint32_t st) {
  (void)c; struct pause_handle *h = (struct pause_handle *)u;
  if (st == ADSP_AA_HOOK_AFTER_ADMIT) { __atomic_store_n(&h->entered, 1u, __ATOMIC_RELEASE); while (!__atomic_load_n(&h->release, __ATOMIC_ACQUIRE)) cpu_spin_pause(); }
}
static void *pause_worker_fn(void *u) {
  struct pause_handle *h = (struct pause_handle *)u;
  if (h->is_aa) {
    h->result = adsp_aa_data_callback(h->actx, h->b0, h->frames);
  } else {
    uint32_t fl = 0u;
    h->result = ns_ca_cb(h->cctx, &fl, 0, 0.0, 0u, (uint32_t)h->frames, 0, NULL, NULL, NULL, NULL, 2, h->b0, h->b1, (uint32_t)h->frames * 4u);
  }
  __atomic_store_n(&h->exited, 1u, __ATOMIC_RELEASE);
  return NULL;
}
void *ns_pause_start(int32_t is_aa, void *ctx, float *b0, float *b1, int32_t frames) {
  if (!ctx) return NULL;
  struct pause_handle *h = (struct pause_handle *)calloc(1, sizeof(*h));
  if (!h) return NULL;
  h->is_aa = is_aa; h->frames = frames; h->b0 = b0; h->b1 = b1; h->result = -99;
  if (is_aa) { h->actx = (struct adsp_aa_ctx *)ctx; h->actx->test_hook = hook_aa_pause; h->actx->test_hook_user = h; }
  else { h->cctx = (struct adsp_ca_ctx *)ctx; h->cctx->test_hook = hook_ca_pause; h->cctx->test_hook_user = h; }
  if (pthread_create(&h->th, NULL, pause_worker_fn, h) != 0) {
    if (is_aa) { h->actx->test_hook = NULL; h->actx->test_hook_user = NULL; }
    else { h->cctx->test_hook = NULL; h->cctx->test_hook_user = NULL; }
    free(h);
    return NULL;
  }
  while (!__atomic_load_n(&h->entered, __ATOMIC_ACQUIRE) && !__atomic_load_n(&h->exited, __ATOMIC_ACQUIRE)) sched_yield();
  if (is_aa) { h->actx->test_hook = NULL; h->actx->test_hook_user = NULL; }
  else { h->cctx->test_hook = NULL; h->cctx->test_hook_user = NULL; }
  if (!__atomic_load_n(&h->entered, __ATOMIC_ACQUIRE)) {
    pthread_join(h->th, NULL);
    free(h);
    return NULL;
  }
  return h;
}
void ns_pause_release(void *vh) {
  struct pause_handle *h = (struct pause_handle *)vh;
  if (!h) return;
  __atomic_store_n(&h->release, 1u, __ATOMIC_RELEASE);
  pthread_join(h->th, NULL);
  free(h);
}

/* ---- CoreAudio manager mock + concurrent stale thread + live producer + race flood ---- */
struct stale_arg { struct adsp_ca_ctx *ctx; uint32_t armed, go; int ok; };
static void *stale_fn(void *u) {
  struct stale_arg *a = (struct stale_arg *)u;
  __atomic_store_n(&a->armed, 1u, __ATOMIC_RELEASE);
  while (!__atomic_load_n(&a->go, __ATOMIC_ACQUIRE)) sched_yield();
  float z0[16], z1[16]; for (int i = 0; i < 16; i++) { z0[i] = 1.0f; z1[i] = 1.0f; }
  uint32_t fl = 0u;
  int32_t r = ns_ca_cb(a->ctx, &fl, 0, 0.0, 0u, 16u, 0, NULL, NULL, NULL, NULL, 2, z0, z1, 64u);
  __atomic_store_n(&a->ok, (r == ADSP_CA_OK && (fl & ADSP_CA_ACTION_OUTPUT_IS_SILENCE) != 0u && z0[0] == 0.0f) ? 1 : 0, __ATOMIC_RELEASE);
  return NULL;
}
struct live_prod_arg { struct adsp_producer_gate *pg; void *volatile *slab_p; struct adsp_kernel_vtable vt; uint32_t stop; uint64_t ok_p; pthread_t th; };
static void *live_prod_fn(void *u) {
  struct live_prod_arg *a = (struct live_prod_arg *)u;
  struct adsp_event ev; memset(&ev, 0, sizeof(ev));
  ev.kind = ADSP_EV_PARAM; ev.flags = ADSP_EV_FLAG_SINGLE; ev.value = 0.5;
  while (!__atomic_load_n(&a->stop, __ATOMIC_ACQUIRE)) {
    if (adsp_producer_try_enter(a->pg)) {
      void *sl = *a->slab_p; uint32_t pos = 0u;
      if (sl && a->vt.position(sl, &pos) == ADSP_OK) {
        ev.when = pos;
        if (a->vt.ring_push_n(sl, &ev, 1u) == ADSP_OK) __atomic_fetch_add(&a->ok_p, 1u, __ATOMIC_RELAXED);
      }
      adsp_producer_leave(a->pg);
    }
    ns_sleep_ms(1u);
  }
  return NULL;
}
struct race_arg { struct adsp_ca_ctx *volatile *slot; uint32_t stop; uint64_t calls; };
static void *race_audio_fn(void *u) {
  struct race_arg *a = (struct race_arg *)u;
  float b0[64] = {0}, b1[64] = {0};
  while (!__atomic_load_n(&a->stop, __ATOMIC_ACQUIRE)) {
    struct adsp_ca_ctx *c = __atomic_load_n(a->slot, __ATOMIC_ACQUIRE);
    if (c) { uint32_t fl = 0u; (void)ns_ca_cb(c, &fl, 0, 0.0, 0u, 64u, 0, NULL, NULL, NULL, NULL, 2, b0, b1, 256u); __atomic_fetch_add(&a->calls, 1u, __ATOMIC_RELAXED); }
  }
  return NULL;
}
struct ca_mgr_env {
  int stop_calls, dispose_calls, fail_stop, bad_eff_rate, fail_create, stale_on, race_mode, race_run;
  pthread_t stale_th, race_th;
  struct stale_arg sarg;
  struct adsp_ca_ctx *volatile race_ctx;
  struct race_arg rarg;
  struct adsp_ca_platform_ops ops;
  struct adsp_ca_manager mgr;
};
static int mca_create(void *u, struct adsp_ca_ctx *c, uint32_t sr, uint32_t hm, uint32_t *es, uint32_t *eh, void **oh) {
  struct ca_mgr_env *e = (struct ca_mgr_env *)u;
  if (e->fail_create) { *oh = NULL; return -100; }
  *es = e->bad_eff_rate ? (sr + 1000u) : sr; *eh = hm; *oh = (void *)c;
  if (e->race_mode) {
    __atomic_store_n(&e->race_ctx, c, __ATOMIC_RELEASE); e->rarg.slot = &e->race_ctx;
    __atomic_store_n(&e->rarg.stop, 0u, __ATOMIC_RELEASE);
    if (pthread_create(&e->race_th, NULL, race_audio_fn, &e->rarg) != 0) return -1;
    e->race_run = 1;
  }
  return 0;
}
static int mca_stop(void *u, void *h) {
  (void)h; struct ca_mgr_env *e = (struct ca_mgr_env *)u; e->stop_calls++;
  if (e->race_mode && e->race_run) __atomic_store_n(&e->rarg.stop, 1u, __ATOMIC_RELEASE);
  return e->fail_stop ? -1 : 0;
}
static int mca_dispose(void *u, void *h) {
  (void)h; struct ca_mgr_env *e = (struct ca_mgr_env *)u; e->dispose_calls++;
  if (e->stale_on) { __atomic_store_n(&e->sarg.go, 1u, __ATOMIC_RELEASE); pthread_join(e->stale_th, NULL); e->stale_on = 0; }
  if (e->race_mode && e->race_run) { pthread_join(e->race_th, NULL); __atomic_store_n(&e->race_ctx, NULL, __ATOMIC_RELEASE); e->race_run = 0; }
  return 0;
}
void *ns_ca_mgr_new(uint32_t hmax, uint64_t tmo, int32_t race_mode) {
  struct ca_mgr_env *e = (struct ca_mgr_env *)calloc(1, sizeof(*e));
  if (!e) return NULL;
  e->race_mode = race_mode;
  e->ops = (struct adsp_ca_platform_ops){ e, mca_create, mca_stop, mca_dispose };
  adsp_ca_manager_init(&e->mgr, &e->ops, hmax, 2u, 0u, tmo);
  return e;
}
void ns_ca_mgr_set(void *ve, int32_t f, int32_t v) {
  if (!ve) return;
  struct ca_mgr_env *e = (struct ca_mgr_env *)ve;
  if (f == 0) e->bad_eff_rate = v; else if (f == 1) e->fail_stop = v; else e->fail_create = v;
}
int32_t ns_ca_mgr_start(void *ve, uint32_t sr) { return ve ? adsp_ca_manager_start_or_restart(&((struct ca_mgr_env *)ve)->mgr, ns_vt(0), sr, NULL, NULL) : -1; }
int32_t ns_ca_mgr_stop(void *ve) { return ve ? adsp_ca_manager_stop(&((struct ca_mgr_env *)ve)->mgr) : -1; }
void ns_ca_mgr_destroy(void *ve, int32_t cleanup_retired) {
  if (!ve) return;
  struct ca_mgr_env *e = (struct ca_mgr_env *)ve;
  if (cleanup_retired) {
    if (e->mgr.retired_ctx) adsp_ca_ctx_destroy(e->mgr.retired_ctx);
    if (e->mgr.slab) adsp_slab_free(e->mgr.slab, e->mgr.slab_bytes, e->mgr.slab_mlocked);
  } else {
    adsp_ca_manager_destroy(&e->mgr);
  }
}
void ns_ca_mgr_free(void *ve) {
  struct ca_mgr_env *e = (struct ca_mgr_env *)ve;
  if (!e) return;
  if (e->stale_on) { __atomic_store_n(&e->sarg.go, 1u, __ATOMIC_RELEASE); pthread_join(e->stale_th, NULL); e->stale_on = 0; }
  if (e->race_run) { __atomic_store_n(&e->rarg.stop, 1u, __ATOMIC_RELEASE); pthread_join(e->race_th, NULL); __atomic_store_n(&e->race_ctx, NULL, __ATOMIC_RELEASE); e->race_run = 0; }
  free(e);
}
struct adsp_ca_ctx *ns_ca_mgr_active(void *ve) { return ve ? ((struct ca_mgr_env *)ve)->mgr.active_ctx : NULL; }
int32_t ns_ca_mgr_spawn_stale(void *ve) {
  if (!ve) return -1;
  struct ca_mgr_env *e = (struct ca_mgr_env *)ve;
  e->sarg = (struct stale_arg){ e->mgr.active_ctx, 0u, 0u, 0 };
  if (pthread_create(&e->stale_th, NULL, stale_fn, &e->sarg) != 0) return -1;
  while (!__atomic_load_n(&e->sarg.armed, __ATOMIC_ACQUIRE)) sched_yield();
  e->stale_on = 1; return 0;
}
void *ns_ca_mgr_start_prod(void *ve) {
  if (!ve) return NULL;
  struct ca_mgr_env *e = (struct ca_mgr_env *)ve;
  struct live_prod_arg *p = (struct live_prod_arg *)calloc(1, sizeof(*p));
  if (!p) return NULL;
  p->pg = &e->mgr.prod_gate; p->slab_p = (void *volatile *)&e->mgr.slab; p->vt = *ns_vt(0);
  if (pthread_create(&p->th, NULL, live_prod_fn, p) != 0) { free(p); return NULL; }
  return p;
}
uint64_t ns_prod_pushes(void *vp) { return vp ? __atomic_load_n(&((struct live_prod_arg *)vp)->ok_p, __ATOMIC_RELAXED) : 0u; }
void ns_prod_stop(void *vp) {
  if (!vp) return;
  struct live_prod_arg *p = (struct live_prod_arg *)vp;
  __atomic_store_n(&p->stop, 1u, __ATOMIC_RELEASE); pthread_join(p->th, NULL); free(p);
}
void ns_ca_mgr_info(void *ve, uint64_t *o7) {
  if (!ve || !o7) return;
  struct ca_mgr_env *e = (struct ca_mgr_env *)ve;
  o7[0] = (e->mgr.active_ctx != NULL); o7[1] = (uint64_t)e->mgr.failed;
  o7[2] = (e->mgr.retired_ctx != NULL); o7[3] = (uint64_t)e->dispose_calls;
  o7[4] = (uint64_t)__atomic_load_n(&e->sarg.ok, __ATOMIC_ACQUIRE);
  o7[5] = __atomic_load_n(&e->rarg.calls, __ATOMIC_RELAXED);
  o7[6] = e->mgr.stats.restarts;
}
int32_t ns_ca_mgr_prod_try(void *ve) {
  if (!ve) return 0;
  struct ca_mgr_env *e = (struct ca_mgr_env *)ve;
  int32_t ok = adsp_producer_try_enter(&e->mgr.prod_gate);
  if (ok) adsp_producer_leave(&e->mgr.prod_gate);
  return ok;
}

/* ---- AAudio manager mock (modes: 0=normal, 1=open_strict_rec_tmo, 2=inv_state_race) ---- */
static int select_alt_cb(void *u, uint32_t eff, struct adsp_kernel_vtable *out) {
  (void)u; *out = *ns_vt(0); if (eff == 96000u) out->max_frames = alt64_mf; return 0;
}
static int fail_sel_cb(void *u, uint32_t eff, struct adsp_kernel_vtable *out) { (void)u; (void)eff; (void)out; return -1; }
struct aa_mgr_env {
  int32_t mode, cap, state, req_stop_ret, wait_ret, wait_next, close_ret, next_after_req_stop;
  uint32_t eff_rate;
  int open_calls, start_calls, stop_calls, wait_calls, close_calls;
  int64_t last_wait_tmo;
  struct adsp_aa_platform_ops ops;
  struct adsp_aa_manager mgr;
};
static int maa_open(void *u, struct adsp_aa_ctx *c, uint32_t rr, uint32_t ch, uint32_t hm, struct adsp_aa_stream_info *in, void **os) {
  (void)hm; struct aa_mgr_env *e = (struct aa_mgr_env *)u; e->open_calls++;
  if (e->mode == 2) e->state = ADSP_AA_STATE_OPEN;
  in->format = ADSP_AA_FORMAT_PCM_FLOAT; in->sample_rate = (e->mode == 2) ? (int32_t)rr : (int32_t)e->eff_rate;
  in->channel_count = (int32_t)ch; in->buffer_capacity = e->cap; *os = (e->mode == 2) ? (void *)0xAA44 : (void *)c;
  return 0;
}
static int32_t maa_start(void *u, void *s) { (void)s; struct aa_mgr_env *e = (struct aa_mgr_env *)u; e->start_calls++; if (e->mode == 2) e->state = ADSP_AA_STATE_STARTED; return ADSP_AA_OK; }
static int32_t maa_gstate(void *u, void *s) { (void)s; return ((struct aa_mgr_env *)u)->state; }
static int32_t maa_rstop(void *u, void *s) {
  (void)s; struct aa_mgr_env *e = (struct aa_mgr_env *)u; e->stop_calls++;
  if (e->mode == 1 && e->state == ADSP_AA_STATE_OPEN) return ADSP_AA_ERR_INVALID_STATE;
  if (e->mode == 2) { e->state = e->next_after_req_stop; return ADSP_AA_ERR_INVALID_STATE; }
  return e->req_stop_ret;
}
static int32_t maa_wait(void *u, void *s, int32_t cur, int32_t *nxt, int64_t tmo) {
  (void)s; (void)cur; struct aa_mgr_env *e = (struct aa_mgr_env *)u;
  e->wait_calls++; e->last_wait_tmo = tmo;
  if (e->mode == 2) { e->state = ADSP_AA_STATE_STOPPED; if (nxt) *nxt = ADSP_AA_STATE_STOPPED; return ADSP_AA_OK; }
  if (nxt) *nxt = e->wait_next; return e->wait_ret;
}
static int32_t maa_close(void *u, void *s) {
  (void)s; struct aa_mgr_env *e = (struct aa_mgr_env *)u; e->close_calls++;
  if (e->mode == 2) e->state = ADSP_AA_STATE_CLOSED; return e->close_ret;
}
void *ns_aa_mgr_new(int32_t mode, uint32_t eff_rate, uint64_t gtmo, uint64_t stmo) {
  struct aa_mgr_env *e = (struct aa_mgr_env *)calloc(1, sizeof(*e));
  if (!e) return NULL;
  e->mode = mode; e->eff_rate = eff_rate; e->cap = 256;
  e->state = (mode == 1) ? ADSP_AA_STATE_OPEN : ADSP_AA_STATE_STARTED;
  e->wait_next = ADSP_AA_STATE_STOPPED;
  e->ops = (struct adsp_aa_platform_ops){ e, maa_open, maa_start, maa_gstate, maa_rstop, maa_wait, maa_close, NULL };
  adsp_aa_manager_init(&e->mgr, &e->ops, 512u, 2u, 0u, gtmo, stmo);
  return e;
}
void ns_aa_mgr_set(void *ve, int32_t f, int32_t v) {
  struct aa_mgr_env *e = (struct aa_mgr_env *)ve;
  switch (f) {
    case 0: e->cap = v; break; case 1: e->eff_rate = (uint32_t)v; break; case 2: e->state = v; break;
    case 3: e->req_stop_ret = v; break; case 4: e->wait_ret = v; break; case 5: e->close_ret = v; break;
    case 6: e->next_after_req_stop = v; break; case 7: e->last_wait_tmo = v; break;
  }
}
int32_t ns_aa_mgr_start(void *ve, uint32_t sr, int32_t sel_kind) {
  struct aa_mgr_env *e = (struct aa_mgr_env *)ve;
  int (*sel)(void *, uint32_t, struct adsp_kernel_vtable *) = (sel_kind == 1) ? select_alt_cb : (sel_kind == 2 ? fail_sel_cb : NULL);
  return adsp_aa_manager_start_or_restart(&e->mgr, ns_vt(0), sr, sel, NULL, NULL, NULL);
}
int32_t ns_aa_mgr_poll(void *ve, uint32_t sr, int32_t sel_kind) {
  struct aa_mgr_env *e = (struct aa_mgr_env *)ve;
  return adsp_aa_manager_poll_teardown(&e->mgr, ns_vt(0), sr, sel_kind == 1 ? select_alt_cb : NULL, NULL, NULL, NULL);
}
int32_t ns_aa_mgr_stop(void *ve) { return adsp_aa_manager_stop(&((struct aa_mgr_env *)ve)->mgr); }
void ns_aa_mgr_destroy(void *ve, int32_t cleanup_retired) {
  struct aa_mgr_env *e = (struct aa_mgr_env *)ve;
  if (cleanup_retired) {
    if (e->mgr.retired_ctx) adsp_aa_ctx_destroy(e->mgr.retired_ctx);
    if (e->mgr.slab) adsp_slab_free(e->mgr.slab, e->mgr.slab_bytes, e->mgr.slab_mlocked);
  } else {
    adsp_aa_manager_destroy(&e->mgr);
  }
}
void ns_aa_mgr_free(void *ve) { free(ve); }
struct adsp_aa_ctx *ns_aa_mgr_active(void *ve) { return ((struct aa_mgr_env *)ve)->mgr.active_ctx; }
void ns_aa_mgr_info(void *ve, int64_t *o9) {
  struct aa_mgr_env *e = (struct aa_mgr_env *)ve;
  o9[0] = e->start_calls; o9[1] = e->stop_calls; o9[2] = e->wait_calls; o9[3] = e->close_calls;
  o9[4] = e->mgr.failed; o9[5] = (e->mgr.retired_ctx != NULL); o9[6] = e->last_wait_tmo;
  o9[7] = (e->mgr.active_ctx != NULL) ? (int64_t)e->mgr.active_ctx->sample_rate : 0;
  int32_t pe = adsp_producer_try_enter(&e->mgr.prod_gate);
  if (pe) adsp_producer_leave(&e->mgr.prod_gate);
  o9[8] = pe;
}

/* ---- Duplex hardening & guard-pin helpers (Tests 10 & 11) ---- */
struct dup_mi { int32_t ret_val, xruns, reads; };
static int32_t dmi_read(void *u, void *s, float *d, int32_t nf) {
  (void)s; struct dup_mi *m = (struct dup_mi *)u; m->reads++;
  if (d && nf > 0) memset(d, 0, (size_t)nf * sizeof(float)); return m->ret_val;
}
static int32_t dmi_xrun(void *u, void *s) { (void)s; return ((struct dup_mi *)u)->xruns; }
static int32_t dca_pull(void *u, uint32_t nf, const struct adsp_ca_timestamp *t, float *const *c, uint32_t nc) {
  (void)u; (void)t; for (uint32_t i = 0u; i < nc; i++) memset(c[i], 0, (size_t)nf * sizeof(float)); return ADSP_CA_OK;
}
int32_t ns_dup_aa_init(struct adsp_aa_duplex_ctx *c, void *sl, uint32_t sr, struct dup_mi *mi, uint32_t lw, uint32_t hw,
                       struct adsp_spsc_fifo *cf, struct adsp_spsc_fifo *ff, struct adsp_spsc_fifo *sf,
                       struct adsp_aa_duplex_account *ac, int32_t open_g) {
  struct adsp_aa_input_ops ops = { mi, dmi_read, dmi_xrun, NULL };
  int32_t rc = adsp_aa_duplex_ctx_init(c, ns_vt(7), sl, sr, 64u, 1u, 1u, 1u, 1u, NULL, &ops, 128u, lw, hw, cf, ff, sf, NULL, ac);
  if (rc == 0 && open_g) adsp_gate_open(&c->gate);
  return rc;
}
int32_t ns_dup_ca_init(struct adsp_ca_duplex_ctx *c, void *sl, uint32_t sr, struct adsp_spsc_fifo *ff,
                       struct adsp_spsc_fifo *sf, struct adsp_ca_duplex_stats *ds, int32_t open_g) {
  int32_t rc = adsp_ca_duplex_ctx_init(c, ns_vt(7), sl, sr, 64u, 1u, 1u, 1u, 1u, dca_pull, NULL, ff, sf, NULL, ds);
  if (rc == 0 && open_g) adsp_gate_open(&c->gate);
  return rc;
}
int32_t ns_dup_ca_cb(struct adsp_ca_duplex_ctx *c, double ts_v, float *out) {
  struct adsp_ca_buffer b = { 1u, 64u * 4u, out };
  struct adsp_ca_buffer_list bl = { 1u, &b };
  struct adsp_ca_timestamp ts = { ts_v, ADSP_CA_TS_SAMPLE_TIME_VALID };
  uint32_t fl = 0u;
  return adsp_ca_duplex_render_callback(c, &fl, &ts, 64u, &bl);
}
void ns_dup_ca_info(const struct adsp_ca_duplex_ctx *c, const struct adsp_ca_duplex_stats *d, uint64_t *o3) {
  o3[0] = c->ts_baseline_valid; o3[1] = c->last_frame0_valid; o3[2] = d->ts_discontinuities;
}
uint64_t ns_dup_acct_disc(const struct adsp_aa_duplex_account *a) { return a->discarded_resync_frames; }
float ns_dup_slab_val0(const void *s) { return ((const struct dup_spy_slab *)s)->last_val0; }
void ns_dup_mutate_fifo(struct adsp_spsc_fifo *f, float *bk, int32_t kind) {
  adsp_fifo_init(f, bk, 512u, 1u);
  switch (kind) {
    case 0: f->buf = NULL; break;
    case 1: f->cap_frames = 1u; f->mask = 0u; break;
    case 2: f->cap_frames = 0u; f->mask = ~0u; break;
    case 3: f->cap_frames = 6u; f->mask = 5u; break;
    case 4: f->mask = 1023u; break;
    case 5: f->chans = 2u; break;
    case 6: f->wr_idx = 1000u; break;
    case 7: f->rd_idx = 10u; f->wr_idx = 5u; break;
    case 8: f->wr_idx = 513u; break;
    case 9: f->wr_idx = 512u; break;
    case 10: f->rd_idx = 0xfffffffeu; f->wr_idx = 2u; break;
    default: memset(f, 0, sizeof(*f)); f->chans = 1u; break;
  }
}

/* ---- Swap rack helpers + timed warm commit + TSan stress threads (Tests 12-16) ---- */
uint32_t ns_sr_act_idx(const struct adsp_swap_rack *r) { return adsp_swap_rack_active_idx(r); }
uint32_t ns_sr_state(const struct adsp_swap_rack *r) { return adsp_swap_rack_state(r); }
uint32_t ns_sr_act_lat(const struct adsp_swap_rack *r) { return adsp_swap_rack_active_latency(r); }
int32_t ns_swap_proc(struct adsp_swap_rack *r, float *i0, float *i1, float *o0, float *o1, uint32_t nf, int32_t null_ins) {
  const float *ins[4] = { i0, i1, i0, i1 };
  float *outs[2] = { o0, o1 };
  return adsp_swap_rack_process(r, null_ins ? NULL : ins, outs, nf);
}
int32_t ns_swap_push1(struct adsp_swap_rack *r, double val) {
  struct adsp_event ev; memset(&ev, 0, sizeof(ev));
  ev.kind = ADSP_EV_PARAM; ev.flags = ADSP_EV_FLAG_SINGLE; ev.value = val;
  return adsp_swap_rack_push_events(r, &ev, 1u);
}
int32_t ns_swap_commit_warm_timed(struct adsp_swap_rack *r, uint32_t xf, uint64_t *dt_ns) {
  uint64_t t0 = adsp_monotonic_ns();
  int32_t rc = adsp_swap_rack_commit_warm(r, xf);
  uint64_t t1 = adsp_monotonic_ns();
  if (dt_ns) *dt_ns = (t1 >= t0) ? (t1 - t0) : 0u;
  return rc;
}
void ns_swap_stats(const struct adsp_swap_rack *r, uint64_t *o4) {
  o4[0] = __atomic_load_n(&r->swaps_completed, __ATOMIC_RELAXED);
  o4[1] = __atomic_load_n(&r->xfade_samples_rendered, __ATOMIC_RELAXED);
  o4[2] = __atomic_load_n(&r->swap_errors, __ATOMIC_RELAXED);
  o4[3] = __atomic_load_n(&r->process_errors, __ATOMIC_RELAXED);
}
struct swap_stress_h { struct adsp_swap_rack *rack; int stop, rt_err; pthread_t rt_t, pr_t; };
static void *ss_rt(void *u) {
  struct swap_stress_h *c = (struct swap_stress_h *)u;
  float i0[64], i1[64], o0[64], o1[64];
  for (uint32_t i = 0u; i < 64u; i++) { i0[i] = 0.25f; i1[i] = -0.25f; }
  const float *ins[4] = { i0, i1, i0, i1 }; float *outs[2] = { o0, o1 };
  while (!__atomic_load_n(&c->stop, __ATOMIC_ACQUIRE)) {
    if (adsp_swap_rack_process(c->rack, ins, outs, 32u) != ADSP_OK || !isfinite(o0[0]) || !isfinite(o1[31]))
      __atomic_store_n(&c->rt_err, 1, __ATOMIC_RELEASE);
    cpu_spin_pause();
  }
  return NULL;
}
static void *ss_pr(void *u) {
  struct swap_stress_h *c = (struct swap_stress_h *)u;
  struct adsp_event ev; memset(&ev, 0, sizeof(ev));
  ev.kind = ADSP_EV_PARAM; ev.flags = ADSP_EV_FLAG_SINGLE; ev.value = 0.5;
  while (!__atomic_load_n(&c->stop, __ATOMIC_ACQUIRE)) { (void)adsp_swap_rack_push_events(c->rack, &ev, 1u); cpu_spin_pause(); }
  return NULL;
}
void *ns_swap_stress_start(struct adsp_swap_rack *r) {
  struct swap_stress_h *h = (struct swap_stress_h *)calloc(1, sizeof(*h));
  if (!h) return NULL;
  h->rack = r;
  if (pthread_create(&h->rt_t, NULL, ss_rt, h) != 0) { free(h); return NULL; }
  if (pthread_create(&h->pr_t, NULL, ss_pr, h) != 0) {
    __atomic_store_n(&h->stop, 1, __ATOMIC_RELEASE); pthread_join(h->rt_t, NULL); free(h); return NULL;
  }
  return h;
}
int32_t ns_swap_stress_stop(void *vh) {
  struct swap_stress_h *h = (struct swap_stress_h *)vh;
  if (!h) return 1;
  __atomic_store_n(&h->stop, 1, __ATOMIC_RELEASE);
  pthread_join(h->rt_t, NULL); pthread_join(h->pr_t, NULL);
  int32_t err = __atomic_load_n(&h->rt_err, __ATOMIC_ACQUIRE);
  free(h);
  return err;
}
