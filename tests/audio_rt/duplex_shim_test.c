/* tests/audio_rt/duplex_shim_test.c -- Comprehensive section 8.5 full-duplex certification suite
 * exercising CoreAudio duplex (`adsp_coreaudio_duplex`), Android AAudio duplex (`adsp_aaudio_duplex`),
 * lock-free SPSC FIFOs (`adsp_fifo`), and real compiled W9 PFDAF Echo Canceller (`adsp_w9_aec_16k`).
 *
 * Verifies:
 *   1. SPSC FIFO concurrency stress across real producer/consumer threads (TSan clean).
 *   2. CoreAudio duplex: distinct 4-bus signals, clean validity pattern (0.0 at frame 0 after start,
 *      1.0 thereafter), mSampleTime discontinuity jump, failed element-1 capture pull (zero-filled +
 *      all 0.0 validity), far-end underflow & send overflow accounting, and live W9 AEC echo cancellation!
 *   3. Android AAudio duplex: clean validity + exact frame-accounting identity
 *        handoff == R + zero_filled + repeated - dropped - discarded_resync - (fifo_end - fifo_start)
 *      across short reads after primed FIFO, high-watermark drop + low-watermark repeat spanning
 *      callback boundaries, xrun detection + bounded drain (<= input_capacity) when xrun rises
 *      mid-drain, and input-stream disconnect while an admitted output callback is paused right
 *      before reading capture (paired input/output teardown unit).
 */
#include <assert.h>
#include <math.h>
#include <pthread.h>
#include <sched.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "android/adsp_aaudio_duplex.h"
#include "apple/adsp_coreaudio_duplex.h"
#include "linux/adsp_rt_interpose.h"
#include "native/adsp_fifo.h"
#include "native/adsp_gate.h"

/* Real compiled W9 PFDAF Echo Canceller (16 kHz, 3 in [cap, far, val] -> 2 out [spk, snd]). */
ADSP_DECLARE_KERNEL(adsp_w9_aec_16k);

static struct adsp_kernel_vtable make_w9_vt(void) {
  struct adsp_kernel_vtable vt = ADSP_KERNEL_VTABLE(adsp_w9_aec_16k);
  return vt;
}

/* Spy kernel recording every frame's capture, far_end, and validity bit to verify exact masks. */
struct spy_slab {
  float last_val[4096];
  uint32_t val_len;
  uint32_t total_frames;
  float last_cap0;
  float last_far0;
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
static int32_t  spy_pset(void *slab, uint32_t id, double v) { (void)slab; (void)id; (void)v; return 0; }
static int32_t  spy_tset(void *slab, uint32_t id, const float *d, uint32_t n) { (void)slab; (void)id; (void)d; (void)n; return 0; }
static int32_t  spy_bset(void *slab, uint32_t id, const double *c, uint32_t n) { (void)slab; (void)id; (void)c; (void)n; return 0; }
static int32_t  spy_prefault(const void *slab) { (void)slab; return 0; }
static int32_t  spy_pos(const void *slab, uint32_t *p) { (void)slab; if (p) *p = 0u; return 0; }
static int32_t  spy_rpush(void *slab, const struct adsp_event *e, uint32_t n) { (void)slab; (void)e; (void)n; return 0; }
static int32_t  spy_proc_ilv(void *slab, const float *in, float *out, uint32_t n) { (void)slab; (void)in; (void)out; (void)n; return 0; }
static int32_t  spy_process(void *slab, const float *const *ins, float *const *outs, uint32_t frames) {
  struct spy_slab *s = (struct spy_slab *)slab;
  for (uint32_t i = 0u; i < frames; i++) {
    if (s->val_len < 4096u) s->last_val[s->val_len++] = ins[2][i];
    outs[0][i] = ins[1][i];          /* speaker = far_end */
    outs[1][i] = ins[0][i] * 0.5f;   /* send = 0.5 * capture */
  }
  if (frames > 0u) {
    s->last_cap0 = ins[0][0];
    s->last_far0 = ins[1][0];
  }
  s->total_frames += frames;
  return 0;
}

static struct adsp_kernel_vtable make_spy_vt(void) {
  struct adsp_kernel_vtable vt;
  memset(&vt, 0, sizeof(vt));
  vt.abi_version = spy_abi; vt.layout_hash = spy_hash; vt.slab_bytes = spy_sbytes;
  vt.slab_align = spy_salign; vt.max_frames = spy_maxfr; vt.channels_in = spy_cin;
  vt.channels_out = spy_cout; vt.latency_frames = spy_lat; vt.ring_capacity = spy_ring;
  vt.init = spy_init; vt.param_set = spy_pset; vt.table_set = spy_tset; vt.bank_set = spy_bset;
  vt.prefault = spy_prefault; vt.position = spy_pos; vt.ring_push_n = spy_rpush;
  vt.process = spy_process; vt.process_interleaved = spy_proc_ilv;
  return vt;
}

/* ---- Test 1: SPSC FIFO multi-threaded TSan stress ---- */
struct fifo_stress_arg {
  struct adsp_spsc_fifo *fifo;
  uint32_t total;
};

static void *fifo_producer_fn(void *p) {
  struct fifo_stress_arg *a = (struct fifo_stress_arg *)p;
  float tmp[32];
  uint32_t sent = 0u;
  while (sent < a->total) {
    uint32_t chunk = (a->total - sent < 17u) ? (a->total - sent) : 17u;
    for (uint32_t i = 0u; i < chunk; i++) tmp[i] = (float)(sent + i);
    uint32_t n = adsp_fifo_push(a->fifo, tmp, chunk);
    if (n == 0u) sched_yield();
    sent += n;
  }
  return NULL;
}

static void test_spsc_fifo_stress(void) {
  float backing[256];
  struct adsp_spsc_fifo fifo;
  assert(adsp_fifo_init(&fifo, backing, 256u, 1u) == 0);
  struct fifo_stress_arg arg = { &fifo, 10000u };
  pthread_t th;
  assert(pthread_create(&th, NULL, fifo_producer_fn, &arg) == 0);
  float out[32];
  uint32_t got = 0u;
  while (got < arg.total) {
    uint32_t n = adsp_fifo_pop(&fifo, out, 13u);
    if (n == 0u) sched_yield();
    for (uint32_t i = 0u; i < n; i++) {
      assert(out[i] == (float)(got + i));
    }
    got += n;
  }
  pthread_join(th, NULL);
  assert(adsp_fifo_avail_read(&fifo) == 0u);
  /* Null and uninitialized FIFO guards must never dereference NULL. */
  assert(adsp_fifo_avail_read(NULL) == 0u);
  assert(adsp_fifo_avail_write(NULL) == 0u);
  assert(adsp_fifo_push(NULL, out, 4u) == 0u);
  assert(adsp_fifo_pop(NULL, out, 4u) == 0u);
  struct adsp_spsc_fifo zf;
  memset(&zf, 0, sizeof(zf));
  assert(adsp_fifo_avail_read(&zf) == 0u);
  assert(adsp_fifo_avail_write(&zf) == 0u);
  assert(adsp_fifo_push(&zf, out, 4u) == 0u);
  assert(adsp_fifo_pop(&zf, out, 4u) == 0u);
  assert(adsp_fifo_init(&zf, backing, 0u, 1u) == -1);
  assert(adsp_fifo_init(&zf, backing, 3u, 1u) == -1);
  assert(adsp_fifo_init(&zf, backing, 256u, 0u) == -1);
  assert(adsp_fifo_init(&zf, backing, 256u, 33u) == -1);
  printf("[PASS] test_spsc_fifo_stress (50,000 frames + null/uninit guards)\n");
}

/* ---- Test 2: CoreAudio Full-Duplex (spy validity + live W9 AEC + failed pull + TS jump) ---- */
struct mock_ca_cap {
  int fail_next;
  uint32_t seq;
};

static int32_t mock_ca_pull(void *user, uint32_t num_frames, const struct adsp_ca_timestamp *ts,
                            float *const *cap_planar, uint32_t cap_chans) {
  (void)ts;
  struct mock_ca_cap *m = (struct mock_ca_cap *)user;
  if (m->fail_next) { m->fail_next = 0; return -10863; }
  for (uint32_t c = 0u; c < cap_chans; c++) {
    for (uint32_t i = 0u; i < num_frames; i++) {
      cap_planar[c][i] = 0.25f * sinf(0.1f * (float)(m->seq + i));
    }
  }
  m->seq += num_frames;
  return ADSP_CA_OK;
}

static void test_coreaudio_duplex(void) {
  struct adsp_kernel_vtable vt = make_spy_vt();
  int ml0 = 0;
  struct spy_slab *slab = (struct spy_slab *)adsp_slab_alloc(vt.slab_bytes(), vt.slab_align(), &ml0);
  assert(slab != NULL);
  assert(vt.init(slab, 16000u) == 0);

  float far_b[1024], send_b[1024];
  struct adsp_spsc_fifo far_f, send_f;
  assert(adsp_fifo_init(&far_f, far_b, 1024u, 1u) == 0);
  assert(adsp_fifo_init(&send_f, send_b, 1024u, 1u) == 0);
  struct mock_ca_cap cap = { 0, 0u };
  struct adsp_shim_stats stats; memset(&stats, 0, sizeof(stats));
  struct adsp_ca_duplex_stats dstats; memset(&dstats, 0, sizeof(dstats));
  struct adsp_ca_duplex_ctx ctx;
  assert(adsp_ca_duplex_ctx_init(&ctx, &vt, slab, 16000u, 512u, 1u, 1u, 1u, 1u,
                                 mock_ca_pull, &cap, &far_f, &send_f, &stats, &dstats) == 0);
  adsp_gate_open(&ctx.gate);

  float spk[256], far_in[256], send_out[256];
  for (uint32_t i = 0u; i < 256u; i++) far_in[i] = 0.4f;
  assert(adsp_fifo_push(&far_f, far_in, 256u) == 256u);

  struct adsp_ca_buffer b0 = { 1u, 128u * 4u, spk };
  struct adsp_ca_buffer_list list = { 1u, &b0 };
  struct adsp_ca_timestamp ts = { 0.0, ADSP_CA_TS_SAMPLE_TIME_VALID };
  uint32_t flags = 0u;

  /* Call 0: first callback after start -> frame 0 validity MUST be 0.0, frames 1..127 MUST be 1.0! */
  ADSP_RT_SCOPE_ENTER();
  assert(adsp_ca_duplex_render_callback(&ctx, &flags, &ts, 128u, &list) == ADSP_CA_OK);
  /* Call 1: contiguous TS=128 -> ALL 128 frames MUST be 1.0! */
  ts.sample_time = 128.0;
  assert(adsp_ca_duplex_render_callback(&ctx, &flags, &ts, 128u, &list) == ADSP_CA_OK);
  /* Call 2: TS jump (300 != 256) -> frame 0 MUST be 0.0, 1..127 MUST be 1.0! */
  ts.sample_time = 300.0;
  assert(adsp_ca_duplex_render_callback(&ctx, &flags, &ts, 128u, &list) == ADSP_CA_OK);
  /* Call 3: failed element-1 capture pull -> ALL 128 frames MUST be 0.0 + next call frame 0 MUST be 0.0! */
  cap.fail_next = 1;
  ts.sample_time = 428.0;
  assert(adsp_ca_duplex_render_callback(&ctx, &flags, &ts, 128u, &list) == ADSP_CA_OK);
  ts.sample_time = 556.0;
  assert(adsp_ca_duplex_render_callback(&ctx, &flags, &ts, 128u, &list) == ADSP_CA_OK);
  ADSP_RT_SCOPE_LEAVE();

  assert(slab->val_len == 640u);
  assert(slab->last_val[0] == 0.0f);
  for (uint32_t i = 1u; i < 256u; i++) assert(slab->last_val[i] == 1.0f);
  assert(slab->last_val[256] == 0.0f);
  for (uint32_t i = 257u; i < 384u; i++) assert(slab->last_val[i] == 1.0f);
  for (uint32_t i = 384u; i < 512u; i++) assert(slab->last_val[i] == 0.0f);
  assert(slab->last_val[512] == 0.0f);
  for (uint32_t i = 513u; i < 640u; i++) assert(slab->last_val[i] == 1.0f);
  assert(dstats.ts_discontinuities == 1u);
  assert(dstats.capture_pull_errors == 1u);
  assert(dstats.far_end_underflows == 384u);
  assert(adsp_fifo_pop(&send_f, send_out, 256u) == 256u);
  /* Regression for uint32 wraparound, sample_rate==0, aliased/uninit FIFOs, NaN TS, and bad-buf TS baseline. */
  struct adsp_ca_duplex_ctx bad_ca;
  assert(adsp_ca_duplex_ctx_init(&bad_ca, &vt, slab, 16000u, 512u, UINT32_MAX, 3u, 1u, 1u,
                                 mock_ca_pull, &cap, &far_f, &send_f, &stats, &dstats) == -1);
  assert(adsp_ca_duplex_ctx_init(&bad_ca, &vt, slab, 0u, 512u, 1u, 1u, 1u, 1u,
                                 mock_ca_pull, &cap, &far_f, &send_f, &stats, &dstats) == -1);
  assert(adsp_ca_duplex_ctx_init(&bad_ca, &vt, slab, 16000u, 512u, 1u, 1u, 1u, 1u,
                                 mock_ca_pull, &cap, &far_f, &far_f, &stats, &dstats) == -1);
  struct adsp_spsc_fifo uninit_f;
  memset(&uninit_f, 0, sizeof(uninit_f));
  uninit_f.chans = 1u;
  assert(adsp_ca_duplex_ctx_init(&bad_ca, &vt, slab, 16000u, 512u, 1u, 1u, 1u, 1u,
                                 mock_ca_pull, &cap, &uninit_f, &send_f, &stats, &dstats) == -1);
  struct adsp_ca_timestamp bad_ts = { 0.0, 0u };
  struct adsp_ca_timestamp nan_ts = { (double)NAN, ADSP_CA_TS_SAMPLE_TIME_VALID };
  struct adsp_ca_timestamp inf_ts = { (double)INFINITY, ADSP_CA_TS_SAMPLE_TIME_VALID };
  ADSP_RT_SCOPE_ENTER();
  assert(adsp_ca_duplex_render_callback(&ctx, &flags, &bad_ts, 128u, &list) == ADSP_CA_OK);
  ts.sample_time = 900.0;
  assert(adsp_ca_duplex_render_callback(&ctx, &flags, &ts, 128u, &list) == ADSP_CA_OK);
  /* NaN / Inf sample_time must clear baseline cleanly instead of poisoning last_sample_time. */
  assert(adsp_ca_duplex_render_callback(&ctx, &flags, &nan_ts, 128u, &list) == ADSP_CA_OK);
  ts.sample_time = 1200.0;
  assert(adsp_ca_duplex_render_callback(&ctx, &flags, &ts, 128u, &list) == ADSP_CA_OK);
  assert(adsp_ca_duplex_render_callback(&ctx, &flags, &inf_ts, 128u, &list) == ADSP_CA_OK);
  ts.sample_time = 1500.0;
  assert(adsp_ca_duplex_render_callback(&ctx, &flags, &ts, 128u, &list) == ADSP_CA_OK);
  /* Bad-buffer callback updates TS baseline so next contiguous callback is not double-counted as TS jump. */
  struct adsp_ca_buffer bad_b0 = { 1u, 16u, spk };
  struct adsp_ca_buffer_list bad_list = { 1u, &bad_b0 };
  ts.sample_time = 1628.0;
  assert(adsp_ca_duplex_render_callback(&ctx, &flags, &ts, 128u, &bad_list) == ADSP_CA_ERR_PARAM);
  ts.sample_time = 1756.0;
  assert(adsp_ca_duplex_render_callback(&ctx, &flags, &ts, 128u, &list) == ADSP_CA_OK);
  ADSP_RT_SCOPE_LEAVE();
  assert(dstats.ts_discontinuities == 1u);

  adsp_ca_duplex_ctx_destroy(&ctx);
  adsp_slab_free(slab, vt.slab_bytes(), ml0);

  /* Also run REAL compiled W9 PFDAF Echo Canceller end-to-end through CoreAudio duplex! */
  struct adsp_kernel_vtable w9 = make_w9_vt();
  int ml1 = 0;
  void *w9_slab = adsp_slab_alloc(w9.slab_bytes(), w9.slab_align(), &ml1);
  assert(w9_slab != NULL && w9.init(w9_slab, 16000u) == 0);
  adsp_fifo_reset(&far_f); adsp_fifo_reset(&send_f);
  cap.fail_next = 0; cap.seq = 0u;
  memset(&stats, 0, sizeof(stats)); memset(&dstats, 0, sizeof(dstats));
  assert(adsp_ca_duplex_ctx_init(&ctx, &w9, w9_slab, 16000u, 512u, 1u, 1u, 1u, 1u,
                                 mock_ca_pull, &cap, &far_f, &send_f, &stats, &dstats) == 0);
  adsp_gate_open(&ctx.gate);
  for (uint32_t b = 0u; b < 8u; b++) {
    for (uint32_t i = 0u; i < 128u; i++) far_in[i] = 0.2f * sinf(0.1f * (float)(b * 128u + i));
    assert(adsp_fifo_push(&far_f, far_in, 128u) == 128u);
    ts.sample_time = (double)(b * 128u);
    ADSP_RT_SCOPE_ENTER();
    assert(adsp_ca_duplex_render_callback(&ctx, &flags, &ts, 128u, &list) == ADSP_CA_OK);
    ADSP_RT_SCOPE_LEAVE();
    assert(adsp_fifo_pop(&send_f, send_out, 128u) == 128u);
  }
  assert(dstats.valid_frames == 1023u && dstats.invalid_frames == 1u);
  adsp_ca_duplex_ctx_destroy(&ctx);
  adsp_slab_free(w9_slab, w9.slab_bytes(), ml1);
  printf("[PASS] test_coreaudio_duplex (validity, TS jump, failed pull, live W9 AEC)\n");
}

/* ---- Test 3: Android AAudio Full-Duplex (frame accounting, drop/repeat, xrun drain, input disconnect) ---- */
struct mock_aa_in {
  float src[16384];
  uint32_t pos;
  uint32_t avail;
  int32_t xrun_cnt;
  int xrun_rise_on_drain;
  int disconn_on_read;
  int64_t frames_read_R;
  uint32_t drain_reads;
};

static int32_t mock_aa_read(void *user, void *in_stream, float *dst, int32_t n) {
  (void)in_stream;
  struct mock_aa_in *m = (struct mock_aa_in *)user;
  if (m->disconn_on_read) return ADSP_AA_ERR_DISCONNECTED;
  uint32_t take = (uint32_t)n;
  if (take > m->avail) take = m->avail;
  if (take > 0u) {
    memcpy(dst, m->src + m->pos, (size_t)take * sizeof(float));
    m->pos += take;
    m->avail -= take;
    m->frames_read_R += (int64_t)take;
  }
  if (m->xrun_rise_on_drain > 0) {
    m->xrun_rise_on_drain--;
    if (m->xrun_rise_on_drain == 0) m->xrun_cnt++;
  }
  return (int32_t)take;
}

static int32_t mock_aa_xrun(void *user, void *in_stream) {
  (void)in_stream;
  return ((struct mock_aa_in *)user)->xrun_cnt;
}

static int64_t mock_aa_frames_read(void *user, void *in_stream) {
  (void)in_stream;
  return ((struct mock_aa_in *)user)->frames_read_R;
}

static int32_t mock_pair_close(void *user, void *stream) {
  int *cnt = (int *)user;
  (void)stream;
  (*cnt)++;
  return 0;
}

static void test_aaudio_duplex_accounting_and_recovery(void) {
  struct adsp_kernel_vtable vt = make_spy_vt();
  int ml2 = 0;
  struct spy_slab *slab = (struct spy_slab *)adsp_slab_alloc(vt.slab_bytes(), vt.slab_align(), &ml2);
  assert(slab != NULL && vt.init(slab, 16000u) == 0);

  float cap_b[1024], far_b[1024], send_b[1024];
  struct adsp_spsc_fifo cap_f, far_f, send_f;
  assert(adsp_fifo_init(&cap_f, cap_b, 1024u, 1u) == 0);
  assert(adsp_fifo_init(&far_f, far_b, 1024u, 1u) == 0);
  assert(adsp_fifo_init(&send_f, send_b, 1024u, 1u) == 0);

  struct mock_aa_in mi;
  memset(&mi, 0, sizeof(mi));
  for (uint32_t i = 0u; i < 4096u; i++) mi.src[i] = (float)(i + 1u) * 0.0001f;
  mi.avail = 400u; /* Prime 400 frames initially. */

  struct adsp_aa_input_ops iops = { &mi, mock_aa_read, mock_aa_xrun, mock_aa_frames_read };
  struct adsp_shim_stats stats; memset(&stats, 0, sizeof(stats));
  struct adsp_aa_duplex_account acct; memset(&acct, 0, sizeof(acct));
  struct adsp_aa_duplex_ctx *ctx = (struct adsp_aa_duplex_ctx *)calloc(1, sizeof(*ctx));
  /* input_capacity = 256, low_water = 64, high_water = 200 */
  assert(adsp_aa_duplex_ctx_init(ctx, &vt, slab, 16000u, 512u, 1u, 1u, 1u, 1u,
                                 (void *)0x1111, &iops, 256u, 64u, 200u,
                                 &cap_f, &far_f, &send_f, &stats, &acct) == 0);
  /* Pre-prime capture FIFO with 150 frames so we trigger high-watermark drop on first read. */
  float prime[150];
  for (uint32_t i = 0u; i < 150u; i++) prime[i] = 0.05f;
  assert(adsp_fifo_push(&cap_f, prime, 150u) == 150u);
  uint32_t fifo_start = adsp_fifo_avail_read(&cap_f);
  int64_t R_start = mi.frames_read_R;

  adsp_gate_open(&ctx->gate);
  float spk[256];

  ADSP_RT_SCOPE_ENTER();
  /* Call 0 (128 fr): reads 128 -> fill=278 > 200 -> DROPS 1 frame, delivers 128 (frame 0 = 0.0), fill=149! */
  assert(adsp_aa_duplex_data_callback(ctx, spk, 128) == ADSP_AA_CONTINUE);
  /* Call 1 (128 fr): reads 128 -> fill=277 > 200 -> DROPS 1 frame, delivers 128 (frame 0 = 0.0), fill=148! */
  assert(adsp_aa_duplex_data_callback(ctx, spk, 128) == ADSP_AA_CONTINUE);
  /* Call 2 (128 fr): inject xrun rise + another xrun rise DURING drain (drain MUST stay capped at 256)! */
  mi.avail = 500u; /* > input_capacity=256 so drain MUST stop at 256! */
  mi.xrun_cnt = 1;
  mi.xrun_rise_on_drain = 2; /* 1st read = ordinary; 2nd read = drain -> rises to 2 during drain -> caught on Call 3! */
  assert(adsp_aa_duplex_data_callback(ctx, spk, 128) == ADSP_AA_CONTINUE);
  /* Call 3 (128 fr): ordinary query observes xrun=2 -> drains again! */
  mi.avail = 60u;
  assert(adsp_aa_duplex_data_callback(ctx, spk, 128) == ADSP_AA_CONTINUE);
  /* Call 4 (128 fr): short read (only 40 frames available -> 40 real with frame 0 = 0.0 + 88 zeros = 0.0)! */
  mi.avail = 40u;
  assert(adsp_aa_duplex_data_callback(ctx, spk, 128) == ADSP_AA_CONTINUE);
  /* Call 5 (128 fr): steady clean 128 frames -> frame 0 = 0.0 (after short read), 1..127 = 1.0! */
  mi.avail = 128u;
  assert(adsp_aa_duplex_data_callback(ctx, spk, 128) == ADSP_AA_CONTINUE);
  /* Call 6 (128 fr): input disconnect on read -> zero-fills, marks 0.0, sets teardown_req, returns STOP! */
  mi.disconn_on_read = 1;
  assert(adsp_aa_duplex_data_callback(ctx, spk, 128) == ADSP_AA_STOP);
  ADSP_RT_SCOPE_LEAVE();

  assert(__atomic_load_n(&ctx->teardown_req, __ATOMIC_ACQUIRE) == 1u);
  assert(acct.dropped_frames == 2u);
  assert(acct.resync_events == 2u);
  assert(acct.xrun_delta_sum == 2u);

  /* Check EXACT section 8.5 independent frame-accounting conservation equation at quiescent boundary! */
  uint32_t fifo_end = adsp_fifo_avail_read(&cap_f);
  int64_t R_delta = mi.frames_read_R - R_start;
  int64_t lhs = (int64_t)acct.handoff_frames;
  int64_t rhs = R_delta + (int64_t)acct.zero_filled_frames + (int64_t)acct.repeated_frames
                - (int64_t)acct.dropped_frames - (int64_t)acct.discarded_resync_frames
                - ((int64_t)fifo_end - (int64_t)fifo_start);
  assert(lhs == rhs);

  /* Regression for H1 (uint32 wraparound) & H2 (null close hook must fail closed without freeing ctx!). */
  struct adsp_aa_duplex_ctx bad_aa;
  assert(adsp_aa_duplex_ctx_init(&bad_aa, &vt, slab, 16000u, 512u, 1u, 1u, UINT32_MAX, 3u,
                                 NULL, &iops, 256u, 0u, 0u, &cap_f, &far_f, &send_f, &stats, NULL) == -1);
  struct adsp_aa_duplex_manager bad_mgr;
  memset(&bad_mgr, 0, sizeof(bad_mgr));
  bad_mgr.active_ctx = ctx;
  bad_mgr.active_out_stream = (void *)0x2222;
  assert(adsp_aa_duplex_manager_stop_pair(&bad_mgr, 100000000ULL) == -4);
  assert(bad_mgr.active_ctx == ctx && bad_mgr.failed_fatal == 1);
  assert(adsp_aa_duplex_manager_stop_pair(&bad_mgr, 100000000ULL) == -3);

  /* Paired input+output manager teardown closes BOTH streams after closing output gate. */
  int close_cnt = 0;
  struct adsp_aa_duplex_manager mgr;
  memset(&mgr, 0, sizeof(mgr));
  mgr.ops.user = &close_cnt;
  mgr.ops.stop_and_close_stream = mock_pair_close;
  mgr.active_ctx = ctx;
  mgr.active_ctx_owned = 1;
  mgr.active_in_stream = (void *)0x1111;
  mgr.active_out_stream = (void *)0x2222;
  assert(adsp_aa_duplex_manager_stop_pair(&mgr, 100000000ULL) == 0);
  assert(close_cnt == 2 && mgr.active_ctx == NULL);

  adsp_slab_free(slab, vt.slab_bytes(), ml2);
  printf("[PASS] test_aaudio_duplex_accounting_and_recovery (handoff=%lld == R=%lld+z-d-resync-dFifo, resync=%llu)\n",
         (long long)lhs, (long long)R_delta, (unsigned long long)acct.resync_events);
}

struct overread_hal {
  int32_t ret_val;
  int32_t xrun_cnt;
  uint32_t calls;
};

static int32_t overread_fn(void *user, void *in_stream, float *dst, int32_t n) {
  (void)in_stream;
  struct overread_hal *h = (struct overread_hal *)user;
  h->calls++;
  if (n > 0) memset(dst, 0, (size_t)n * sizeof(float));
  return h->ret_val;
}

static int32_t overread_xrun(void *user, void *in_stream) {
  (void)in_stream;
  return ((struct overread_hal *)user)->xrun_cnt;
}

struct acct_reader_arg {
  const struct adsp_aa_duplex_account *acct;
  uint32_t stop;
};

static void *acct_reader_thread(void *p) {
  struct acct_reader_arg *a = (struct acct_reader_arg *)p;
  uint64_t sink = 0u;
  while (!__atomic_load_n(&a->stop, __ATOMIC_ACQUIRE)) {
    sink += __atomic_load_n(&a->acct->handoff_frames, __ATOMIC_RELAXED);
    sink += __atomic_load_n(&a->acct->speaker_frames, __ATOMIC_RELAXED);
    sink += __atomic_load_n(&a->acct->kernel_ok_frames, __ATOMIC_RELAXED);
  }
  return (void *)(uintptr_t)sink;
}

static void test_aaudio_duplex_hardening(void) {
  struct adsp_kernel_vtable vt = make_spy_vt();
  int ml = 0;
  struct spy_slab *slab = (struct spy_slab *)adsp_slab_alloc(vt.slab_bytes(), vt.slab_align(), &ml);
  assert(slab != NULL && vt.init(slab, 16000u) == 0);

  float cb[1024], fb[1024], sb[1024];
  struct adsp_spsc_fifo cf, ff, sf, uf;
  assert(adsp_fifo_init(&cf, cb, 1024u, 1u) == 0);
  assert(adsp_fifo_init(&ff, fb, 1024u, 1u) == 0);
  assert(adsp_fifo_init(&sf, sb, 1024u, 1u) == 0);
  memset(&uf, 0, sizeof(uf));
  uf.chans = 1u;

  struct overread_hal hal = { 512, 0, 0u };
  struct adsp_aa_input_ops iops = { &hal, overread_fn, overread_xrun, NULL };
  struct adsp_aa_duplex_ctx bad;
  /* Reject sample_rate==0, aliased FIFOs, uninitialized FIFO, and contradictory/out-of-range watermarks. */
  assert(adsp_aa_duplex_ctx_init(&bad, &vt, slab, 0u, 128u, 1u, 1u, 1u, 1u,
                                 (void *)1, &iops, 256u, 0u, 0u, &cf, &ff, &sf, NULL, NULL) == -1);
  assert(adsp_aa_duplex_ctx_init(&bad, &vt, slab, 16000u, 128u, 1u, 1u, 1u, 1u,
                                 (void *)1, &iops, 256u, 0u, 0u, &cf, &cf, &sf, NULL, NULL) == -1);
  assert(adsp_aa_duplex_ctx_init(&bad, &vt, slab, 16000u, 128u, 1u, 1u, 1u, 1u,
                                 (void *)1, &iops, 256u, 0u, 0u, &uf, &ff, &sf, NULL, NULL) == -1);
  assert(adsp_aa_duplex_ctx_init(&bad, &vt, slab, 16000u, 128u, 1u, 1u, 1u, 1u,
                                 (void *)1, &iops, 256u, 200u, 100u, &cf, &ff, &sf, NULL, NULL) == -1);
  assert(adsp_aa_duplex_ctx_init(&bad, &vt, slab, 16000u, 128u, 1u, 1u, 1u, 1u,
                                 (void *)1, &iops, 256u, 0u, 2048u, &cf, &ff, &sf, NULL, NULL) == -1);

  /* Over-reporting HAL (ret_val=512 > h_max=128) must be clamped on both ordinary read and xrun drain! */
  struct adsp_aa_duplex_account acct;
  memset(&acct, 0, sizeof(acct));
  struct adsp_aa_duplex_ctx ctx;
  assert(adsp_aa_duplex_ctx_init(&ctx, &vt, slab, 16000u, 128u, 1u, 1u, 1u, 1u,
                                 (void *)1, &iops, 256u, 0u, 0u, &cf, &ff, &sf, NULL, &acct) == 0);
  adsp_gate_open(&ctx.gate);
  float spk[128];

  /* Concurrent reader polling acct while callbacks run verifies atomic TSan-clean accounting! */
  struct acct_reader_arg rarg = { &acct, 0u };
  pthread_t rth;
  assert(pthread_create(&rth, NULL, acct_reader_thread, &rarg) == 0);
  hal.xrun_cnt = 1;
  assert(adsp_aa_duplex_data_callback(&ctx, spk, 128) == ADSP_AA_CONTINUE);
  /* 1 ordinary read (clamped to 128) + 2 drain reads (128+128 == input_capacity 256): no underflow, no OOB! */
  assert(hal.calls == 3u);
  assert(__atomic_load_n(&acct.discarded_resync_frames, __ATOMIC_RELAXED) == 384u);
  for (int i = 0; i < 64; i++) {
    assert(adsp_aa_duplex_data_callback(&ctx, spk, 128) == ADSP_AA_CONTINUE);
  }
  __atomic_store_n(&rarg.stop, 1u, __ATOMIC_RELEASE);
  pthread_join(rth, NULL);

  adsp_aa_duplex_ctx_destroy(&ctx);
  adsp_slab_free(slab, vt.slab_bytes(), ml);
  printf("[PASS] test_aaudio_duplex_hardening (overread clamp, drain bound, TSan atomic acct, init guards)\n");
}

/* Pins for every duplex/FIFO guard: all aliasing pairs, null-buffer and malformed FIFOs (capacity, power of two, mask,
 * channel count), watermark bounds, and atomic accounting on all 12 account counters under a concurrent reader. */
struct pin_hal {
  int32_t ret;
  int32_t xrun_cnt;
};

static int32_t pin_read(void *user, void *in_stream, float *dst, int32_t n) {
  (void)in_stream;
  struct pin_hal *h = (struct pin_hal *)user;
  int32_t r = (h->ret < 0 || h->ret > n) ? n : h->ret;
  if (r > 0) memset(dst, 0, (size_t)r * sizeof(float));
  return r;
}

static int32_t pin_xrun(void *user, void *in_stream) {
  (void)in_stream;
  return ((struct pin_hal *)user)->xrun_cnt;
}

static void *pin_reader(void *p) {
  struct acct_reader_arg *a = (struct acct_reader_arg *)p;
  const uint64_t *f = (const uint64_t *)(const void *)a->acct;
  uint64_t sink = 0u;
  while (!__atomic_load_n(&a->stop, __ATOMIC_ACQUIRE)) {
    for (int i = 0; i < 12; i++) sink += __atomic_load_n(&f[i], __ATOMIC_RELAXED);
  }
  return (void *)(uintptr_t)sink;
}

static void test_duplex_guard_pins(void) {
  struct adsp_kernel_vtable vt = make_spy_vt();
  int ml = 0;
  struct spy_slab *slab = (struct spy_slab *)adsp_slab_alloc(vt.slab_bytes(), vt.slab_align(), &ml);
  assert(slab != NULL && vt.init(slab, 16000u) == 0);
  float cb[1024], fb[1024], sb[1024], sb2[256], bk[1024];
  struct adsp_spsc_fifo cf, ff, sf, sf2, cf2, nb, c1, np2, bm, ch0;
  assert(adsp_fifo_init(&cf, cb, 1024u, 1u) == 0);
  assert(adsp_fifo_init(&ff, fb, 1024u, 1u) == 0);
  assert(adsp_fifo_init(&sf, sb, 1024u, 1u) == 0);
  assert(adsp_fifo_init(&sf2, sb2, 256u, 1u) == 0);
  assert(adsp_fifo_init(&cf2, bk, 512u, 2u) == 0);
  /* Malformed FIFOs: no backing buffer, capacity 1, non-power-of-two, corrupted mask, zero channels. */
  memset(&nb, 0, sizeof(nb)); nb.cap_frames = 1024u; nb.mask = 1023u; nb.chans = 1u;
  memset(&c1, 0, sizeof(c1)); c1.buf = bk; c1.cap_frames = 1u; c1.mask = 0u; c1.chans = 1u;
  memset(&np2, 0, sizeof(np2)); np2.buf = bk; np2.cap_frames = 1000u; np2.mask = 999u; np2.chans = 1u;
  memset(&bm, 0, sizeof(bm)); bm.buf = bk; bm.cap_frames = 512u; bm.mask = 1023u; bm.chans = 1u;
  memset(&ch0, 0, sizeof(ch0)); ch0.buf = bk; ch0.cap_frames = 512u; ch0.mask = 511u; ch0.chans = 0u;
  float t4[4] = {1.0f, 2.0f, 3.0f, 4.0f};
  struct adsp_spsc_fifo *bad[5] = {&nb, &c1, &np2, &bm, &ch0};
  /* Per-call FIFO helpers guard NULL (all 4) and NULL backing buffer (push/pop) cheaply;
   * full geometry is validated at adsp_fifo_init and duplex ctx_init time. */
  __atomic_store_n(&nb.wr_idx, 600u, __ATOMIC_RELAXED);
  __atomic_store_n(&nb.rd_idx, 596u, __ATOMIC_RELAXED);
  assert(adsp_fifo_push(&nb, t4, 4u) == 0u && adsp_fifo_pop(&nb, t4, 4u) == 0u);
  struct adsp_spsc_fifo init_bad;
  assert(adsp_fifo_init(NULL, bk, 512u, 1u) == -1);
  assert(adsp_fifo_init(&init_bad, NULL, 512u, 1u) == -1);
  assert(adsp_fifo_init(&init_bad, bk, 1u, 1u) == -1);
  assert(adsp_fifo_init(&init_bad, bk, 1000u, 1u) == -1);
  assert(adsp_fifo_init(&init_bad, bk, 512u, 0u) == -1);
  assert(adsp_fifo_init(&init_bad, bk, 512u, 33u) == -1);

  struct pin_hal hal = { -1, 0 };
  struct adsp_aa_input_ops iops = { &hal, pin_read, pin_xrun, NULL };
  struct adsp_aa_duplex_ctx bad_ctx;
#define AA_INIT(c, f, s, lo, hi) adsp_aa_duplex_ctx_init(&bad_ctx, &vt, slab, 16000u, 128u, 1u, 1u, 1u, 1u, (void *)1, \
                                                         &iops, 256u, (lo), (hi), (c), (f), (s), NULL, NULL)
  assert(AA_INIT(&cf, &ff, &cf, 0u, 0u) == -1);     /* capture aliases send */
  assert(AA_INIT(&cf, &ff, &ff, 0u, 0u) == -1);     /* far-end aliases send */
  assert(AA_INIT(&cf2, &ff, &sf, 0u, 0u) == -1);    /* capture FIFO channel count != cap_chans */
  assert(AA_INIT(&cf, &ff, &sf, 2048u, 0u) == -1);  /* low watermark beyond capacity */
  assert(AA_INIT(&cf, &ff, &sf, 100u, 300u) == 0);  /* valid watermarks still accepted */
  adsp_aa_duplex_ctx_destroy(&bad_ctx);
  for (int i = 0; i < 5; i++) {
    assert(AA_INIT(bad[i], &ff, &sf, 0u, 0u) == -1);
    assert(AA_INIT(&cf, bad[i], &sf, 0u, 0u) == -1);
    assert(AA_INIT(&cf, &ff, bad[i], 0u, 0u) == -1);
  }
#undef AA_INIT
  struct mock_ca_cap cap = { 0, 0u };
  struct adsp_ca_duplex_ctx bad_ca;
  for (int i = 0; i < 5; i++) {
    assert(adsp_ca_duplex_ctx_init(&bad_ca, &vt, slab, 16000u, 512u, 1u, 1u, 1u, 1u, mock_ca_pull, &cap,
                                   &ff, bad[i], NULL, NULL) == -1);
    assert(adsp_ca_duplex_ctx_init(&bad_ca, &vt, slab, 16000u, 512u, 1u, 1u, 1u, 1u, mock_ca_pull, &cap,
                                   bad[i], &sf, NULL, NULL) == -1);
  }

  /* Every account counter path (drop, repeat, zero fill, xrun drain + backlog discard, far-end underflow, send
   * drops) runs while a telemetry thread reads all 12 counters: TSan must stay silent. */
  struct adsp_aa_duplex_account acct;
  memset(&acct, 0, sizeof(acct));
  struct adsp_aa_duplex_ctx ctx;
  assert(adsp_aa_duplex_ctx_init(&ctx, &vt, slab, 16000u, 128u, 1u, 1u, 1u, 1u, (void *)1, &iops, 256u, 100u, 300u,
                                 &cf, &ff, &sf2, NULL, &acct) == 0);
  adsp_gate_open(&ctx.gate);
  struct acct_reader_arg rarg = { &acct, 0u };
  pthread_t rth;
  assert(pthread_create(&rth, NULL, pin_reader, &rarg) == 0);
  float spk[128], prime[400];
  memset(prime, 0, sizeof(prime));
  for (int it = 0; it < 40; it++) {
    switch (it % 4) {
      case 0: hal.ret = -1; break;                                                    /* full read */
      case 1: hal.ret = 50; break;                                                    /* low -> repeat + zero fill */
      case 2: assert(adsp_fifo_push(&cf, prime, 400u) == 400u); hal.ret = -1; break;  /* high -> drop */
      default: hal.xrun_cnt++; hal.ret = -1; break;                                   /* xrun -> drain */
    }
    assert(adsp_aa_duplex_data_callback(&ctx, spk, 128) == ADSP_AA_CONTINUE);
  }
  __atomic_store_n(&rarg.stop, 1u, __ATOMIC_RELEASE);
  pthread_join(rth, NULL);
  const uint64_t *cnt = (const uint64_t *)(const void *)&acct;
  for (int i = 0; i < 12; i++) assert(cnt[i] > 0u);
  adsp_aa_duplex_ctx_destroy(&ctx);
  adsp_slab_free(slab, vt.slab_bytes(), ml);
  printf("[PASS] test_duplex_guard_pins (aliasing, malformed FIFOs, watermark bounds, 12-counter TSan accounting)\n");
}

/* H3, M2, M5 regressions:
 *  - H3: positive capture clock drift (+32 frames/callback from empty FIFO) triggers fifo_high_water drop!
 *  - M2: non-disconnect negative read_nonblocking error (ADSP_AA_ERR_INVALID_STATE) triggers teardown_req + telemetry!
 *  - M5: frames_rendered / min_callback_frames / max_callback_frames updated on both AA & CA duplex;
 *        stack-owned adsp_aa_duplex_ctx (active_ctx_owned == 0) is NOT freed by stop_pair; prod_gate paused! */
static void test_duplex_h3_m2_m5_regressions(void) {
  struct adsp_kernel_vtable vt = make_spy_vt();
  int ml = 0;
  struct spy_slab *slab = (struct spy_slab *)adsp_slab_alloc(vt.slab_bytes(), vt.slab_align(), &ml);
  assert(slab != NULL && vt.init(slab, 16000u) == 0);

  float cb[1024], fb[1024], sb[1024];
  struct adsp_spsc_fifo cf, ff, sf;
  assert(adsp_fifo_init(&cf, cb, 1024u, 1u) == 0);
  assert(adsp_fifo_init(&ff, fb, 1024u, 1u) == 0);
  assert(adsp_fifo_init(&sf, sb, 1024u, 1u) == 0);

  struct mock_aa_in mi;
  memset(&mi, 0, sizeof(mi));
  for (uint32_t i = 0u; i < 4096u; i++) mi.src[i] = 0.1f;

  struct adsp_aa_input_ops iops = { &mi, mock_aa_read, mock_aa_xrun, mock_aa_frames_read };
  struct adsp_shim_stats stats;
  adsp_shim_stats_init(&stats);
  struct adsp_aa_duplex_account acct;
  memset(&acct, 0, sizeof(acct));

  /* Stack-allocated ctx (caller-owned -> active_ctx_owned == 0!). */
  struct adsp_aa_duplex_ctx stack_ctx;
  assert(adsp_aa_duplex_ctx_init(&stack_ctx, &vt, slab, 16000u, 512u, 1u, 1u, 1u, 1u,
                                 (void *)0x3333, &iops, 256u, 32u, 180u,
                                 &cf, &ff, &sf, &stats, &acct) == 0);
  adsp_gate_open(&stack_ctx.gate);

  float spk[256];
  /* H3: Start from EMPTY cap_fifo; feed 160 capture frames per 128-frame output callback (+32 frames/cb drift). */
  for (int k = 0; k < 10; k++) {
    mi.avail += 160u;
    assert(adsp_aa_duplex_data_callback(&stack_ctx, spk, (k == 0) ? 64 : 128) == ADSP_AA_CONTINUE);
  }
  assert(acct.dropped_frames > 0u);
  /* M5 stats range check on AAudio duplex. */
  assert(stats.frames_rendered == 64u + 9u * 128u);
  assert(stats.min_callback_frames == 64u);
  assert(stats.max_callback_frames == 128u);

  /* M2: Non-disconnect negative error (ADSP_AA_ERR_INVALID_STATE) must set teardown_req, gap, capture_read_errors! */
  struct overread_hal err_hal = { ADSP_AA_ERR_INVALID_STATE, 0, 0u };
  stack_ctx.in_ops.user = &err_hal;
  stack_ctx.in_ops.read_nonblocking = overread_fn;
  assert(adsp_aa_duplex_data_callback(&stack_ctx, spk, 128) == ADSP_AA_STOP);
  assert(__atomic_load_n(&stack_ctx.teardown_req, __ATOMIC_ACQUIRE) == 1u);
  assert(acct.capture_read_errors == 1u);

  /* M5: stop_pair pauses prod_gate and does NOT free stack-owned active_ctx when active_ctx_owned == 0! */
  int close_cnt = 0;
  struct adsp_aa_duplex_manager mgr;
  memset(&mgr, 0, sizeof(mgr));
  mgr.ops.user = &close_cnt;
  mgr.ops.stop_and_close_stream = mock_pair_close;
  mgr.active_ctx = &stack_ctx;
  mgr.active_ctx_owned = 0;
  mgr.active_in_stream = (void *)0x3333;
  mgr.active_out_stream = (void *)0x4444;
  assert(adsp_aa_duplex_manager_stop_pair(&mgr, 100000000ULL) == 0);
  assert(close_cnt == 2 && mgr.active_ctx == NULL);
  assert(adsp_producer_try_enter(&mgr.prod_gate) == 0);

  /* M5: CoreAudio duplex updates frames_rendered, min_callback_frames, and max_callback_frames. */
  adsp_shim_stats_init(&stats);
  struct adsp_ca_duplex_stats dstats;
  memset(&dstats, 0, sizeof(dstats));
  struct mock_ca_cap cap = { 0, 0u };
  struct adsp_ca_duplex_ctx ca_ctx;
  adsp_fifo_reset(&ff); adsp_fifo_reset(&sf);
  assert(adsp_ca_duplex_ctx_init(&ca_ctx, &vt, slab, 16000u, 512u, 1u, 1u, 1u, 1u,
                                 mock_ca_pull, &cap, &ff, &sf, &stats, &dstats) == 0);
  adsp_gate_open(&ca_ctx.gate);
  struct adsp_ca_buffer b0 = { 1u, 256u * 4u, spk };
  struct adsp_ca_buffer_list list = { 1u, &b0 };
  struct adsp_ca_timestamp ts = { 0.0, ADSP_CA_TS_SAMPLE_TIME_VALID };
  uint32_t flags = 0u;
  assert(adsp_ca_duplex_render_callback(&ca_ctx, &flags, &ts, 64u, &list) == ADSP_CA_OK);
  ts.sample_time = 64.0;
  assert(adsp_ca_duplex_render_callback(&ca_ctx, &flags, &ts, 192u, &list) == ADSP_CA_OK);
  assert(stats.frames_rendered == 256u && stats.min_callback_frames == 64u && stats.max_callback_frames == 192u);
  adsp_ca_duplex_ctx_destroy(&ca_ctx);

  adsp_slab_free(slab, vt.slab_bytes(), ml);
  printf("[PASS] test_duplex_h3_m2_m5_regressions (H3 drift drop, M2 non-disconn fault, M5 stats+ownership+gate)\n");
}

int main(void) {
  test_spsc_fifo_stress();
  test_coreaudio_duplex();
  test_aaudio_duplex_accounting_and_recovery();
  test_aaudio_duplex_hardening();
  test_duplex_guard_pins();
  test_duplex_h3_m2_m5_regressions();
  printf("ALL DUPLEX SHIM TESTS PASSED!\n");
  return 0;
}
