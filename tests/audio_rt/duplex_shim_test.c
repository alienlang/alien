/* tests/audio_rt/duplex_shim_test.c -- minimal C ABI/vtable/pthread bridge for Pure-Alien
 * tests/audio_rt/duplex_shim_driver.aln (section 8.5 full-duplex certification suite). */
#include <math.h>
#include <pthread.h>
#include <sched.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>

#include "android/adsp_aaudio_duplex.h"
#include "apple/adsp_coreaudio_duplex.h"
#include "linux/adsp_rt_interpose.h"
#include "native/adsp_fifo.h"
#include "native/adsp_gate.h"

ADSP_DECLARE_KERNEL(adsp_w9_aec_16k);

/* Spy kernel recording every frame's validity bit. */
struct spy_slab {
  float last_val[4096];
  uint32_t val_len, total_frames;
  float last_cap0, last_far0;
};

static uint32_t spy_abi(void) { return 1u; }
static uint64_t spy_hash(void) { return 0x55AAu; }
static uint32_t spy_sbytes(void) { return (uint32_t)sizeof(struct spy_slab); }
static uint32_t spy_salign(void) { return 128u; }
static uint32_t spy_maxfr(void) { return 128u; }
static uint32_t spy_cin(void) { return 3u; }
static uint32_t spy_cout(void) { return 2u; }
static uint32_t spy_lat(void) { return 0u; }
static uint32_t spy_ring(void) { return 64u; }
static int32_t  spy_init(void *slab, uint32_t sr) { (void)sr; memset(slab, 0, sizeof(struct spy_slab)); return 0; }
static int32_t  spy_pset(void *s, uint32_t i, double v) { (void)s; (void)i; (void)v; return 0; }
static int32_t  spy_tset(void *s, uint32_t i, const float *d, uint32_t n) { (void)s; (void)i; (void)d; (void)n; return 0; }
static int32_t  spy_bset(void *s, uint32_t i, const double *c, uint32_t n) { (void)s; (void)i; (void)c; (void)n; return 0; }
static int32_t  spy_prefault(const void *s) { (void)s; return 0; }
static int32_t  spy_pos(const void *s, uint32_t *p) { (void)s; if (p) *p = 0u; return 0; }
static int32_t  spy_rpush(void *s, const struct adsp_event *e, uint32_t n) { (void)s; (void)e; (void)n; return 0; }
static int32_t  spy_proc_ilv(void *s, const float *i, float *o, uint32_t n) { (void)s; (void)i; (void)o; (void)n; return 0; }
static int32_t  spy_process(void *slab, const float *const *ins, float *const *outs, uint32_t frames) {
  struct spy_slab *s = (struct spy_slab *)slab;
  for (uint32_t i = 0u; i < frames; i++) {
    if (s->val_len < 4096u) s->last_val[s->val_len++] = ins[2][i];
    outs[0][i] = ins[1][i];
    outs[1][i] = ins[0][i] * 0.5f;
  }
  if (frames > 0u) { s->last_cap0 = ins[0][0]; s->last_far0 = ins[1][0]; }
  s->total_frames += frames;
  return 0;
}

static struct adsp_kernel_vtable g_spy_vt = {
  spy_abi, spy_hash, spy_sbytes, spy_salign, spy_maxfr, spy_cin, spy_cout, spy_lat, spy_ring,
  spy_init, spy_pset, spy_tset, spy_bset, spy_prefault, spy_pos, spy_rpush, spy_process, spy_proc_ilv
};

const struct adsp_kernel_vtable *dup_get_vt(int32_t is_w9) {
  static struct adsp_kernel_vtable w9_vt;
  static int w9_init = 0;
  if (!w9_init) { w9_vt = (struct adsp_kernel_vtable)ADSP_KERNEL_VTABLE(adsp_w9_aec_16k); w9_init = 1; }
  return is_w9 ? &w9_vt : &g_spy_vt;
}

void *dup_slab_alloc(int32_t is_w9, uint32_t sr, int32_t *ml_out) {
  const struct adsp_kernel_vtable *vt = dup_get_vt(is_w9);
  int ml = 0;
  void *s = adsp_slab_alloc(vt->slab_bytes(), vt->slab_align(), &ml);
  if (ml_out) *ml_out = ml;
  if (s && vt->init(s, sr) != 0) { adsp_slab_free(s, vt->slab_bytes(), ml); return NULL; }
  return s;
}
void dup_slab_free(int32_t is_w9, void *s, int32_t ml) {
  const struct adsp_kernel_vtable *vt = dup_get_vt(is_w9);
  adsp_slab_free(s, vt->slab_bytes(), ml);
}
uint32_t dup_spy_val_len(const void *s) { return s ? ((const struct spy_slab *)s)->val_len : 0u; }
int32_t dup_spy_val_check(const void *s, uint32_t lo, uint32_t hi, uint32_t expect_bits) {
  if (!s || lo > hi || hi > 2048u) return 0;
  const struct spy_slab *ss = (const struct spy_slab *)s;
  for (uint32_t i = lo; i < hi; i++) {
    uint32_t bits = 0u;
    memcpy(&bits, &ss->last_val[i], sizeof(bits));
    if (bits != expect_bits) return 0;
  }
  return 1;
}

/* ---- SPSC FIFO stress producer pthread ---- */
struct fifo_stress_arg { struct adsp_spsc_fifo *fifo; uint32_t total; uint32_t abort_flag; pthread_t th; };
static void *fifo_producer_fn(void *p) {
  struct fifo_stress_arg *a = (struct fifo_stress_arg *)p;
  float tmp[32];
  uint32_t sent = 0u;
  while (sent < a->total && !__atomic_load_n(&a->abort_flag, __ATOMIC_ACQUIRE)) {
    uint32_t chunk = (a->total - sent < 17u) ? (a->total - sent) : 17u;
    for (uint32_t i = 0u; i < chunk; i++) tmp[i] = (float)(sent + i);
    uint32_t n = adsp_fifo_push(a->fifo, tmp, chunk);
    if (n == 0u) sched_yield();
    sent += n;
  }
  return NULL;
}
void *dup_fifo_start_prod(struct adsp_spsc_fifo *f, uint32_t total) {
  struct fifo_stress_arg *a = (struct fifo_stress_arg *)calloc(1, sizeof(*a));
  if (!a) return NULL;
  a->fifo = f; a->total = total;
  if (pthread_create(&a->th, NULL, fifo_producer_fn, a) != 0) { free(a); return NULL; }
  return a;
}
void dup_fifo_join_prod(void *h, int32_t abort_it) {
  struct fifo_stress_arg *a = (struct fifo_stress_arg *)h;
  if (!a) return;
  if (abort_it) __atomic_store_n(&a->abort_flag, 1u, __ATOMIC_RELEASE);
  pthread_join(a->th, NULL);
  free(a);
}

/* ---- Struct size & malformed FIFO helpers ---- */
uint64_t dup_sizeof(int32_t which) {
  switch (which) {
    case 0: return sizeof(struct adsp_spsc_fifo);
    case 1: return sizeof(struct adsp_shim_stats);
    case 2: return sizeof(struct adsp_ca_duplex_stats);
    case 3: return sizeof(struct adsp_ca_duplex_ctx);
    case 4: return sizeof(struct adsp_aa_duplex_account);
    case 5: return sizeof(struct adsp_aa_duplex_ctx);
    case 6: return sizeof(struct adsp_aa_duplex_manager);
    default: return 0u;
  }
}

void dup_make_bad_fifo(struct adsp_spsc_fifo *f, int32_t kind, float *bk) {
  if (!f) return;
  memset(f, 0, sizeof(*f));
  switch (kind) {
    case 0: f->chans = 1u; break;                                                /* uninit */
    case 1: f->cap_frames = 1024u; f->mask = 1023u; f->chans = 1u;               /* null buf */
            __atomic_store_n(&f->wr_idx, 600u, __ATOMIC_RELAXED);
            __atomic_store_n(&f->rd_idx, 596u, __ATOMIC_RELAXED); break;
    case 2: f->buf = bk; f->cap_frames = 1u; f->mask = 0u; f->chans = 1u; break; /* cap=1 */
    case 3: f->buf = bk; f->cap_frames = 1000u; f->mask = 999u; f->chans = 1u; break; /* non-pow2 */
    case 4: f->buf = bk; f->cap_frames = 512u; f->mask = 1023u; f->chans = 1u; break; /* bad mask */
    default: f->buf = bk; f->cap_frames = 512u; f->mask = 511u; f->chans = 0u; break; /* ch=0 */
  }
}

/* ---- CoreAudio duplex mock capture & RT-scoped callback ---- */
struct mock_ca_cap { int32_t fail_next; uint32_t seq; };
static int32_t mock_ca_pull(void *user, uint32_t nf, const struct adsp_ca_timestamp *ts,
                            float *const *cap_planar, uint32_t cap_chans) {
  (void)ts;
  struct mock_ca_cap *m = (struct mock_ca_cap *)user;
  if (m->fail_next) { m->fail_next = 0; return -10863; }
  for (uint32_t c = 0u; c < cap_chans; c++)
    for (uint32_t i = 0u; i < nf; i++)
      cap_planar[c][i] = 0.25f * sinf(0.1f * (float)(m->seq + i));
  m->seq += nf;
  return ADSP_CA_OK;
}
int32_t dup_ca_init(struct adsp_ca_duplex_ctx *ctx, int32_t is_w9, void *slab,
                    uint32_t sr, uint32_t hmax, uint32_t cap_c, uint32_t far_c, uint32_t spk_c, uint32_t snd_c,
                    struct mock_ca_cap *cap, struct adsp_spsc_fifo *far_f, struct adsp_spsc_fifo *snd_f,
                    struct adsp_shim_stats *st, struct adsp_ca_duplex_stats *dst) {
  int32_t rc = adsp_ca_duplex_ctx_init(ctx, dup_get_vt(is_w9), slab, sr, hmax, cap_c, far_c, spk_c, snd_c,
                                       mock_ca_pull, cap, far_f, snd_f, st, dst);
  if (rc == 0) adsp_gate_open(&ctx->gate);
  return rc;
}
int32_t dup_ca_render_rt(struct adsp_ca_duplex_ctx *ctx, double ts_val, uint32_t ts_flags,
                         uint32_t nf, float *spk, uint32_t buf_bytes) {
  struct adsp_ca_buffer b0 = { 1u, buf_bytes, spk };
  struct adsp_ca_buffer_list list = { 1u, &b0 };
  struct adsp_ca_timestamp ts = { ts_val, ts_flags };
  uint32_t flags = 0u;
  ADSP_RT_SCOPE_ENTER();
  int32_t rc = adsp_ca_duplex_render_callback(ctx, &flags, &ts, nf, &list);
  ADSP_RT_SCOPE_LEAVE();
  return rc;
}
void dup_ca_read_dstats(const struct adsp_ca_duplex_stats *d, uint64_t *out5) {
  out5[0] = d->ts_discontinuities; out5[1] = d->capture_pull_errors;
  out5[2] = d->far_end_underflows; out5[3] = d->valid_frames; out5[4] = d->invalid_frames;
}
void dup_read_shim_stats(const struct adsp_shim_stats *s, uint64_t *out3) {
  out3[0] = s->frames_rendered; out3[1] = s->min_callback_frames; out3[2] = s->max_callback_frames;
}

/* ---- Android AAudio duplex mocks, RT callback, concurrent reader pthread & manager ---- */
struct mock_aa_in {
  int32_t mode; /* 0=normal_src, 1=overread_ret_val, 2=pin_clamped */
  uint32_t pos, avail, calls;
  int32_t xrun_cnt, xrun_rise_on_drain, disconn_on_read, ret_val;
  int64_t frames_read_R;
  float src[4096];
};
static int32_t mock_aa_read(void *user, void *in_s, float *dst, int32_t n) {
  (void)in_s;
  struct mock_aa_in *m = (struct mock_aa_in *)user;
  m->calls++;
  if (m->mode == 1) {
    if (n > 0) memset(dst, 0, (size_t)n * sizeof(float));
    return m->ret_val;
  }
  if (m->mode == 2) {
    int32_t r = (m->ret_val < 0 || m->ret_val > n) ? n : m->ret_val;
    if (r > 0) memset(dst, 0, (size_t)r * sizeof(float));
    return r;
  }
  if (m->disconn_on_read) return ADSP_AA_ERR_DISCONNECTED;
  uint32_t take = (uint32_t)n;
  if (take > m->avail) take = m->avail;
  if (take > 0u) {
    for (uint32_t i = 0u; i < take; i++) dst[i] = m->src[(m->pos + i) & 4095u];
    m->pos += take; m->avail -= take; m->frames_read_R += (int64_t)take;
  }
  if (m->xrun_rise_on_drain > 0 && --m->xrun_rise_on_drain == 0) m->xrun_cnt++;
  return (int32_t)take;
}
static int32_t mock_aa_xrun(void *u, void *s) { (void)s; return ((struct mock_aa_in *)u)->xrun_cnt; }
static int64_t mock_aa_fr_read(void *u, void *s) { (void)s; return ((struct mock_aa_in *)u)->frames_read_R; }
static int32_t mock_pair_close(void *u, void *s) { (void)s; (*(int32_t *)u)++; return 0; }

struct mock_aa_in *dup_aa_mock_new(int32_t mode) {
  struct mock_aa_in *m = (struct mock_aa_in *)calloc(1, sizeof(*m));
  if (!m) return NULL;
  m->mode = mode;
  for (uint32_t i = 0u; i < 4096u; i++) m->src[i] = (float)(i + 1u) * 0.0001f;
  return m;
}
void dup_aa_mock_set(struct mock_aa_in *m, int32_t field, int32_t val) {
  if (!m) return;
  switch (field) {
    case 0: m->mode = val; break; case 1: m->avail = (uint32_t)val; break;
    case 2: m->avail += (uint32_t)val; break; case 3: m->xrun_cnt = val; break;
    case 4: m->xrun_cnt += val; break; case 5: m->xrun_rise_on_drain = val; break;
    case 6: m->disconn_on_read = val; break; case 7: m->ret_val = val; break;
  }
}
int64_t dup_aa_mock_get(const struct mock_aa_in *m, int32_t field) {
  if (!m) return 0;
  return (field == 0) ? m->frames_read_R : (int64_t)m->calls;
}

int32_t dup_aa_init(struct adsp_aa_duplex_ctx *ctx, void *slab, uint32_t sr, uint32_t hmax,
                    uint32_t spk_c, uint32_t send_c, struct mock_aa_in *mi, uint32_t in_cap, uint32_t lo, uint32_t hi,
                    struct adsp_spsc_fifo *cf, struct adsp_spsc_fifo *ff, struct adsp_spsc_fifo *sf,
                    struct adsp_shim_stats *st, struct adsp_aa_duplex_account *acct, int32_t open_gate) {
  if (!ctx || !slab || !mi) return -1;
  struct adsp_aa_input_ops iops = { mi, mock_aa_read, mock_aa_xrun, (mi->mode == 0) ? mock_aa_fr_read : NULL };
  int32_t rc = adsp_aa_duplex_ctx_init(ctx, &g_spy_vt, slab, sr, hmax, 1u, 1u, spk_c, send_c,
                                       (void *)0x1111, &iops, in_cap, lo, hi, cf, ff, sf, st, acct);
  if (rc == 0 && open_gate) adsp_gate_open(&ctx->gate);
  return rc;
}
int32_t dup_aa_cb_rt(struct adsp_aa_duplex_ctx *ctx, float *spk, int32_t nf) {
  ADSP_RT_SCOPE_ENTER();
  int32_t rc = adsp_aa_duplex_data_callback(ctx, spk, nf);
  ADSP_RT_SCOPE_LEAVE();
  return rc;
}
uint32_t dup_aa_teardown_req(const struct adsp_aa_duplex_ctx *ctx) {
  return __atomic_load_n(&ctx->teardown_req, __ATOMIC_ACQUIRE);
}
void dup_aa_read_acct(const struct adsp_aa_duplex_account *a, uint64_t *out13) {
  if (!a || !out13) return;
  out13[0]  = __atomic_load_n(&a->handoff_frames, __ATOMIC_RELAXED);
  out13[1]  = __atomic_load_n(&a->kernel_attempted_frames, __ATOMIC_RELAXED);
  out13[2]  = __atomic_load_n(&a->kernel_ok_frames, __ATOMIC_RELAXED);
  out13[3]  = __atomic_load_n(&a->speaker_frames, __ATOMIC_RELAXED);
  out13[4]  = __atomic_load_n(&a->zero_filled_frames, __ATOMIC_RELAXED);
  out13[5]  = __atomic_load_n(&a->repeated_frames, __ATOMIC_RELAXED);
  out13[6]  = __atomic_load_n(&a->dropped_frames, __ATOMIC_RELAXED);
  out13[7]  = __atomic_load_n(&a->discarded_resync_frames, __ATOMIC_RELAXED);
  out13[8]  = __atomic_load_n(&a->resync_events, __ATOMIC_RELAXED);
  out13[9]  = __atomic_load_n(&a->xrun_delta_sum, __ATOMIC_RELAXED);
  out13[10] = __atomic_load_n(&a->far_end_underflows, __ATOMIC_RELAXED);
  out13[11] = __atomic_load_n(&a->send_drops, __ATOMIC_RELAXED);
  out13[12] = __atomic_load_n(&a->capture_read_errors, __ATOMIC_RELAXED);
}
int32_t dup_aa_stop_pair_check(struct adsp_aa_duplex_ctx *ctx, int32_t owned, int32_t has_close,
                               int32_t *close_cnt_out, int32_t *rc2_out, int32_t *prod_enter_out) {
  struct adsp_aa_duplex_manager mgr;
  memset(&mgr, 0, sizeof(mgr));
  int32_t cc = 0;
  if (has_close) { mgr.ops.user = &cc; mgr.ops.stop_and_close_stream = mock_pair_close; }
  mgr.active_ctx = ctx; mgr.active_ctx_owned = owned;
  mgr.active_in_stream = has_close ? (void *)0x1111 : NULL;
  mgr.active_out_stream = (void *)0x2222;
  int32_t rc1 = adsp_aa_duplex_manager_stop_pair(&mgr, 100000000ULL);
  if (rc2_out) *rc2_out = has_close ? (mgr.active_ctx == NULL ? 0 : 1)
                                    : ((mgr.active_ctx == ctx && mgr.failed_fatal == 1)
                                         ? adsp_aa_duplex_manager_stop_pair(&mgr, 100000000ULL) : -99);
  if (close_cnt_out) *close_cnt_out = cc;
  if (prod_enter_out) *prod_enter_out = adsp_producer_try_enter(&mgr.prod_gate);
  return rc1;
}

struct acct_reader_arg { const struct adsp_aa_duplex_account *acct; uint32_t stop; int32_t nfields; pthread_t th; };
static void *acct_reader_fn(void *p) {
  struct acct_reader_arg *a = (struct acct_reader_arg *)p;
  const struct adsp_aa_duplex_account *ac = a->acct;
  uint64_t sink = 0u;
  while (!__atomic_load_n(&a->stop, __ATOMIC_ACQUIRE)) {
    sink += __atomic_load_n(&ac->handoff_frames, __ATOMIC_RELAXED);
    sink += __atomic_load_n(&ac->kernel_attempted_frames, __ATOMIC_RELAXED);
    sink += __atomic_load_n(&ac->kernel_ok_frames, __ATOMIC_RELAXED);
    sink += __atomic_load_n(&ac->speaker_frames, __ATOMIC_RELAXED);
    if (a->nfields > 4) {
      sink += __atomic_load_n(&ac->zero_filled_frames, __ATOMIC_RELAXED);
      sink += __atomic_load_n(&ac->repeated_frames, __ATOMIC_RELAXED);
      sink += __atomic_load_n(&ac->dropped_frames, __ATOMIC_RELAXED);
      sink += __atomic_load_n(&ac->discarded_resync_frames, __ATOMIC_RELAXED);
      sink += __atomic_load_n(&ac->resync_events, __ATOMIC_RELAXED);
      sink += __atomic_load_n(&ac->xrun_delta_sum, __ATOMIC_RELAXED);
      sink += __atomic_load_n(&ac->far_end_underflows, __ATOMIC_RELAXED);
      sink += __atomic_load_n(&ac->send_drops, __ATOMIC_RELAXED);
    }
  }
  return (void *)(uintptr_t)sink;
}
void *dup_acct_reader_start(const struct adsp_aa_duplex_account *a, int32_t nfields) {
  if (!a) return NULL;
  struct acct_reader_arg *r = (struct acct_reader_arg *)calloc(1, sizeof(*r));
  if (!r) return NULL;
  r->acct = a; r->nfields = nfields;
  if (pthread_create(&r->th, NULL, acct_reader_fn, r) != 0) { free(r); return NULL; }
  return r;
}
void dup_acct_reader_stop(void *h) {
  struct acct_reader_arg *r = (struct acct_reader_arg *)h;
  if (!r) return;
  __atomic_store_n(&r->stop, 1u, __ATOMIC_RELEASE);
  pthread_join(r->th, NULL);
  free(r);
}
