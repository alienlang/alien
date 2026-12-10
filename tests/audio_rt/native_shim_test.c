/* tests/audio_rt/native_shim_test.c -- comprehensive section 8.1, 8.2, 8.5, and 8.6 concurrency, quiescence,
 * signal-accuracy, fault-injection, and RT-safety suite for CoreAudio and AAudio shims against a real Alien kernel.
 * Compiled under LD_PRELOAD RT interposer, trap-mode UBSan, Valgrind memcheck, and ASan/TSan where available. */
#define _POSIX_C_SOURCE 200809L

#include <math.h>
#include <pthread.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

#include "adsp_abi.h"
#include "apple/adsp_coreaudio.h"
#include "android/adsp_aaudio.h"
#include "native/adsp_gate.h"

ADSP_DECLARE_KERNEL(adsp_w1_gain_mix);

static int g_fails = 0;

#define CHECK(cond, msg)                                                                  \
  do {                                                                                    \
    if (!(cond)) {                                                                        \
      fprintf(stderr, "[FAIL] %s:%d: %s\n", __FILE__, __LINE__, (msg));                   \
      g_fails++;                                                                          \
    }                                                                                     \
  } while (0)

static void sleep_ms(uint32_t ms) {
  struct timespec ts;
  ts.tv_sec = (time_t)(ms / 1000u);
  ts.tv_nsec = (long)((ms % 1000u) * 1000000u);
  nanosleep(&ts, NULL);
}

/* Pure non-syscall pause spin safe under LD_PRELOAD RT-safety interposer (no sched_yield!). */
static inline void cpu_spin_pause(void) {
#if defined(__x86_64__)
  __asm__ volatile("pause" ::: "memory");
#elif defined(__aarch64__)
  __asm__ volatile("yield" ::: "memory");
#else
  __asm__ volatile("" ::: "memory");
#endif
}

/* ---- Instrumented kernel wrappers (fault injection, 0-capacity, alt max_frames, validity-bus spy) ---- */

static uint32_t zero_max_frames(void) { return 0u; }
static uint32_t alt64_max_frames(void) { return 64u; }

static int g_fail_chunk_at = -1;
static int g_chunk_calls = 0;
static float g_fixed_render_val = 0.25f;

static int32_t wrap_process_fault(void *slab, const float *const *in, float *const *out, uint32_t frames) {
  int call = __atomic_fetch_add(&g_chunk_calls, 1, __ATOMIC_RELAXED);
  if (g_fail_chunk_at >= 0 && call == g_fail_chunk_at) return ADSP_ERR_ARG;
  int32_t rc = adsp_w1_gain_mix_process(slab, in, out, frames);
  if (rc == ADSP_OK && out) {
    for (uint32_t f = 0u; f < frames; f++) {
      out[0][f] += g_fixed_render_val;
      out[1][f] += g_fixed_render_val;
    }
  }
  return rc;
}

static int32_t wrap_process_inter_fault(void *slab, const float *in, float *out, uint32_t frames) {
  int call = __atomic_fetch_add(&g_chunk_calls, 1, __ATOMIC_RELAXED);
  if (g_fail_chunk_at >= 0 && call == g_fail_chunk_at) return ADSP_ERR_ARG;
  int32_t rc = adsp_w1_gain_mix_process_interleaved(slab, in, out, frames);
  if (rc == ADSP_OK && out) {
    for (uint32_t f = 0u; f < frames * 2u; f++) out[f] += g_fixed_render_val;
  }
  return rc;
}

/* Spy process copying validity channel (in[3]) into out[0] and send marker into out[1] for H3/M1 tests. */
static float g_spy_val_seen[512];
static uint32_t g_spy_val_count = 0u;

static int32_t wrap_process_val_spy(void *slab, const float *const *in, float *const *out, uint32_t frames) {
  int32_t rc = adsp_w1_gain_mix_process(slab, in, out, frames);
  if (rc == ADSP_OK && in && in[3] && out) {
    for (uint32_t f = 0u; f < frames; f++) {
      if (g_spy_val_count < 512u) g_spy_val_seen[g_spy_val_count++] = in[3][f];
      out[0][f] = in[0][f] + 10.0f * in[3][f];
      out[1][f] = 77.0f;
    }
  }
  return rc;
}

/* ---- Test 1: Startup validation, ready-unset canaries, CLOSED gate, real nonzero 3-chunk accuracy ---- */

static void test_startup_unready_and_signal_accuracy(void) {
  struct adsp_kernel_vtable vt = ADSP_KERNEL_VTABLE(adsp_w1_gain_mix);
  struct adsp_kernel_vtable vt_zero = vt;
  vt_zero.max_frames = zero_max_frames;
  CHECK(!adsp_validate_kernel_vtable(&vt_zero, 4096u), "zero-capacity kernel must be rejected");
  CHECK(adsp_validate_kernel_vtable(&vt, 4096u), "valid gain_mix kernel must pass validation");

  int ml = 0;
  void *slab = adsp_slab_alloc(vt.slab_bytes(), vt.slab_align(), &ml);
  CHECK(slab != NULL && vt.init(slab, 48000u) == ADSP_OK, "slab alloc & init");

  struct adsp_shim_stats st;
  adsp_shim_stats_init(&st);

  /* CoreAudio ready-unset: must leave nonzero canary untouched & return error. */
  struct adsp_ca_ctx *cctx = adsp_ca_ctx_create(&vt, slab, 48000u, 512u, 2u, 0u, &st);
  float ch0[384], ch1[384];
  for (int i = 0; i < 384; i++) { ch0[i] = 7.5f; ch1[i] = -3.25f; }
  struct adsp_ca_buffer bufs[2] = { {1u, 384u * 4u, ch0}, {1u, 384u * 4u, ch1} };
  struct adsp_ca_buffer_list bl = { 2u, bufs };
  uint32_t flags = ADSP_CA_ACTION_OUTPUT_IS_SILENCE;
  CHECK(adsp_ca_render_callback(cctx, &flags, NULL, 16u, NULL, &bl) == ADSP_CA_ERR_CANNOT_DO, "CA ready-unset err");
  CHECK(ch0[0] == 7.5f && ch1[15] == -3.25f && st.callbacks_rejected_unready == 1u, "CA ready-unset untouched");

  /* AAudio ready-unset: untouched canary + teardown_req + STOP. */
  struct adsp_aa_ctx *actx = adsp_aa_ctx_create(&vt, slab, 48000u, 512u, 2u, 0u, &st);
  float inter[768];
  for (int i = 0; i < 768; i++) inter[i] = 9.25f;
  CHECK(adsp_aa_data_callback(actx, inter, 16) == ADSP_AA_STOP && adsp_aa_ctx_teardown_requested(actx) == 1 &&
        inter[0] == 9.25f && inter[31] == 9.25f, "AA ready-unset untouched + teardown_req");

  /* Closed gate valid callbacks zero output without touching slab. */
  adsp_gate_publish_ready(&cctx->gate);
  flags = 0u;
  CHECK(adsp_ca_render_callback(cctx, &flags, NULL, 16u, NULL, &bl) == ADSP_CA_OK &&
        (flags & ADSP_CA_ACTION_OUTPUT_IS_SILENCE) != 0u && ch0[0] == 0.0f && ch1[15] == 0.0f, "CA closed silence");
  uint32_t pos = 99u;
  CHECK(vt.position(slab, &pos) == ADSP_OK && pos == 0u, "CA closed must not advance pos");

  /* Misaligned CoreAudio mData (L9) rejected without crashing or writing misaligned memory. */
  uint8_t raw_unalign[128];
  memset(raw_unalign, 0x5A, sizeof(raw_unalign));
  struct adsp_ca_buffer mis_bufs[2] = { {1u, 64u, raw_unalign + 1}, {1u, 64u, ch1} };
  struct adsp_ca_buffer_list mis_bl = { 2u, mis_bufs };
  CHECK(adsp_ca_render_callback(cctx, &flags, NULL, 16u, NULL, &mis_bl) == ADSP_CA_ERR_PARAM &&
        raw_unalign[1] == 0x5A, "CA misaligned mData rejected untouched");

  /* Full 3-chunk (384-frame) REAL nonzero signal verification on CoreAudio + OutputIsSilence clearing (L4, M9)! */
  CHECK(adsp_gate_open(&cctx->gate) == 1 && adsp_gate_open(&cctx->gate) == 0, "CA single gate open");
  float in0[384], in1[384], in2[384], in3[384];
  float ref0[384], ref1[384];
  for (uint32_t f = 0u; f < 384u; f++) {
    in0[f] = 0.25f + (float)(f % 17u) * 0.03125f;
    in1[f] = -0.125f + (float)(f % 11u) * 0.0625f;
    in2[f] = 0.5f;
    in3[f] = -0.25f;
  }
  /* Reference direct 3x128 kernel call on a second slab. */
  int ml2 = 0;
  void *slab2 = adsp_slab_alloc(vt.slab_bytes(), vt.slab_align(), &ml2);
  CHECK(vt.init(slab2, 48000u) == ADSP_OK, "ref slab init");
  for (uint32_t off = 0u; off < 384u; off += 128u) {
    const float *ri[4] = { in0 + off, in1 + off, in2 + off, in3 + off };
    float *ro[2] = { ref0 + off, ref1 + off };
    CHECK(vt.process(slab2, ri, ro, 128u) == ADSP_OK, "ref process");
  }
  struct adsp_ca_buffer in_bufs[4] = {
    {1u, 384u * 4u, in0}, {1u, 384u * 4u, in1}, {1u, 384u * 4u, in2}, {1u, 384u * 4u, in3}
  };
  struct adsp_ca_buffer_list in_bl = { 4u, in_bufs };
  flags = ADSP_CA_ACTION_OUTPUT_IS_SILENCE; /* Host pre-sets silence bit; non-silent render MUST clear it (L4)! */
  struct adsp_ca_timestamp ts = { 100.0, ADSP_CA_TS_SAMPLE_TIME_VALID };
  CHECK(adsp_ca_render_callback(cctx, &flags, &ts, 384u, &in_bl, &bl) == ADSP_CA_OK, "CA 3-chunk nonzero render");
  CHECK((flags & ADSP_CA_ACTION_OUTPUT_IS_SILENCE) == 0u, "CA non-silent render clears OutputIsSilence");
  CHECK(cctx->last_frame0_gap == 1u, "first admitted CA call marks gap");
  int bit_ok = 1;
  for (uint32_t f = 0u; f < 384u; f++) {
    if (memcmp(&ch0[f], &ref0[f], 4u) != 0 || memcmp(&ch1[f], &ref1[f], 4u) != 0) { bit_ok = 0; break; }
  }
  CHECK(bit_ok && ref0[0] != 0.0f && ref0[383] != 0.0f, "CA 3-chunk 384-frame bit-exact nonzero audio parity");

  /* Full 3-chunk (384-frame) REAL nonzero signal verification on AAudio (direct_inter=1 AND planar direct_inter=0)! */
  float inter_in[384 * 4];
  for (uint32_t f = 0u; f < 384u; f++) {
    inter_in[f * 4u + 0u] = in0[f]; inter_in[f * 4u + 1u] = in1[f];
    inter_in[f * 4u + 2u] = in2[f]; inter_in[f * 4u + 3u] = in3[f];
  }
  CHECK(vt.init(slab, 48000u) == ADSP_OK, "re-init slab for AA");
  adsp_gate_publish_ready(&actx->gate);
  adsp_gate_open(&actx->gate);
  CHECK(adsp_aa_data_callback_ex(actx, inter_in, inter, 384) == ADSP_AA_CONTINUE, "AA 3-chunk nonzero");
  int aa_ok = 1;
  for (uint32_t f = 0u; f < 384u; f++) {
    if (memcmp(&inter[f * 2u], &ref0[f], 4u) != 0 || memcmp(&inter[f * 2u + 1u], &ref1[f], 4u) != 0) { aa_ok = 0; break; }
  }
  CHECK(aa_ok, "AA 3-chunk 384-frame bit-exact nonzero audio parity");

  /* AAudio zero-frame callback restores GAP (M9). */
  adsp_gate_mark_gap(&actx->gate);
  CHECK(adsp_aa_data_callback(actx, inter, 0) == ADSP_AA_CONTINUE, "AA 0-frame call");
  CHECK(adsp_aa_data_callback(actx, inter, 16) == ADSP_AA_CONTINUE && actx->last_frame0_gap == 1u, "AA 0-frame preserved GAP");

  adsp_ca_ctx_destroy(cctx);
  adsp_aa_ctx_destroy(actx);
  adsp_slab_free(slab, vt.slab_bytes(), ml);
  adsp_slab_free(slab2, vt.slab_bytes(), ml2);
}

/* ---- Test 2: Capture-validity bus (H3: absent capture -> all 0.0; valid capture -> gap frame 0 then 1.0)
 *              + CoreAudio send-channel disjointness (M1) + AAudio planar bridge (M9) ---- */

static void test_validity_bus_and_planar_bridge(void) {
  struct adsp_kernel_vtable vt = ADSP_KERNEL_VTABLE(adsp_w1_gain_mix);
  vt.process = wrap_process_val_spy;

  int ml = 0;
  void *slab = adsp_slab_alloc(vt.slab_bytes(), vt.slab_align(), &ml);
  CHECK(vt.init(slab, 48000u) == ADSP_OK, "init");

  struct adsp_shim_stats st;
  adsp_shim_stats_init(&st);

  /* CoreAudio with speaker_chans=1 (< co=2 -> exercises extra_out_buf) and has_validity_bus=1! */
  struct adsp_ca_ctx *cctx = adsp_ca_ctx_create(&vt, slab, 48000u, 256u, 1u, 1u, &st);
  CHECK(cctx != NULL && cctx->extra_out_chans == 1u, "CA validity+extra_out ctx");
  adsp_gate_publish_ready(&cctx->gate);
  adsp_gate_open(&cctx->gate);

  float out0[64];
  struct adsp_ca_buffer obuf = { 1u, 256u, out0 };
  struct adsp_ca_buffer_list obl = { 1u, &obuf };
  uint32_t fl = 0u;

  /* Absent capture (in_opt == NULL): EVERY validity frame MUST be 0.0 (H3)! */
  g_spy_val_count = 0u;
  CHECK(adsp_ca_render_callback(cctx, &fl, NULL, 64u, NULL, &obl) == ADSP_CA_OK, "CA absent capture");
  CHECK(g_spy_val_count == 64u && g_spy_val_seen[0] == 0.0f && g_spy_val_seen[63] == 0.0f,
        "CA absent capture marks ALL frames 0.0 (never 1.0)");
  CHECK(cctx->extra_out_buf[0] == 77.0f && cctx->extra_out_buf[63] == 77.0f, "CA extra_out_buf received ch1");

  /* Next call WITH valid real capture: frame 0 MUST be 0.0 (pending gap from absent call), frames 1..63 == 1.0! */
  float ci0[64], ci1[64], ci2[64];
  for (int i = 0; i < 64; i++) { ci0[i] = 1.0f; ci1[i] = 0.0f; ci2[i] = 0.0f; }
  struct adsp_ca_buffer ibs[3] = { {1u, 256u, ci0}, {1u, 256u, ci1}, {1u, 256u, ci2} };
  struct adsp_ca_buffer_list ibl = { 3u, ibs };
  g_spy_val_count = 0u;
  CHECK(adsp_ca_render_callback(cctx, &fl, NULL, 64u, &ibl, &obl) == ADSP_CA_OK, "CA valid capture after absent");
  CHECK(g_spy_val_seen[0] == 0.0f && g_spy_val_seen[1] == 1.0f && g_spy_val_seen[63] == 1.0f,
        "CA valid capture after absent: frame0=0.0, 1..63=1.0");
  CHECK(out0[0] == 1.0f && out0[1] == 11.0f, "CA validity bus reached kernel");

  /* Subsequent contiguous valid capture: ALL frames 0..63 == 1.0! */
  g_spy_val_count = 0u;
  CHECK(adsp_ca_render_callback(cctx, &fl, NULL, 64u, &ibl, &obl) == ADSP_CA_OK, "CA contiguous valid capture");
  CHECK(g_spy_val_seen[0] == 1.0f && g_spy_val_seen[63] == 1.0f, "CA contiguous valid capture all 1.0");

  /* AAudio planar bridge (speaker_chans=1, has_validity_bus=1): absent -> all 0.0; valid -> 0.0 then 1.0! */
  struct adsp_aa_ctx *actx = adsp_aa_ctx_create(&vt, slab, 48000u, 256u, 1u, 1u, &st);
  adsp_gate_publish_ready(&actx->gate);
  adsp_gate_open(&actx->gate);
  g_spy_val_count = 0u;
  CHECK(adsp_aa_data_callback_ex(actx, NULL, out0, 64) == ADSP_AA_CONTINUE, "AA absent capture");
  CHECK(g_spy_val_count == 64u && g_spy_val_seen[0] == 0.0f && g_spy_val_seen[63] == 0.0f, "AA absent all 0.0");

  float aa_in[64 * 3];
  for (int i = 0; i < 64; i++) { aa_in[i * 3] = 2.0f; aa_in[i * 3 + 1] = 0.0f; aa_in[i * 3 + 2] = 0.0f; }
  g_spy_val_count = 0u;
  CHECK(adsp_aa_data_callback_ex(actx, aa_in, out0, 64) == ADSP_AA_CONTINUE, "AA valid capture planar");
  CHECK(g_spy_val_seen[0] == 0.0f && g_spy_val_seen[1] == 1.0f && out0[0] == 2.0f && out0[1] == 12.0f,
        "AA planar validity bridge exact");

  adsp_ca_ctx_destroy(cctx);
  adsp_aa_ctx_destroy(actx);
  adsp_slab_free(slab, vt.slab_bytes(), ml);
}

/* ---- Test 3: Oversized slices, bad buffers, 3-chunk mid-failure, zero-frame timestamp jump ---- */

static void test_validation_chunking_and_timestamps(void) {
  struct adsp_kernel_vtable vt = ADSP_KERNEL_VTABLE(adsp_w1_gain_mix);
  vt.process = wrap_process_fault;
  vt.process_interleaved = wrap_process_inter_fault;

  int ml = 0;
  void *slab = adsp_slab_alloc(vt.slab_bytes(), vt.slab_align(), &ml);
  CHECK(vt.init(slab, 48000u) == ADSP_OK, "init");

  struct adsp_shim_stats st;
  adsp_shim_stats_init(&st);

  struct adsp_ca_ctx *cctx = adsp_ca_ctx_create(&vt, slab, 48000u, 512u, 2u, 0u, &st);
  adsp_gate_publish_ready(&cctx->gate);

  float ch0[512], ch1[512];
  for (int i = 0; i < 512; i++) { ch0[i] = 4.25f; ch1[i] = -2.5f; }
  struct adsp_ca_buffer bufs[2] = { {1u, 2048u, ch0}, {1u, 2048u, ch1} };
  struct adsp_ca_buffer_list bl = { 2u, bufs };
  uint32_t flags = 0u;

  CHECK(adsp_ca_render_callback(cctx, &flags, NULL, 513u, NULL, &bl) == ADSP_CA_ERR_TOO_MANY_FRAMES &&
        ch0[0] == 4.25f && ch1[0] == -2.5f, "CA oversized CLOSED untouched");

  adsp_gate_open(&cctx->gate);
  struct adsp_ca_timestamp ts = { 0.0, ADSP_CA_TS_SAMPLE_TIME_VALID };
  g_fail_chunk_at = -1;
  CHECK(adsp_ca_render_callback(cctx, &flags, &ts, 128u, NULL, &bl) == ADSP_CA_OK && cctx->last_frame0_gap == 1u, "init gap");
  ts.sample_time = 128.0;
  CHECK(adsp_ca_render_callback(cctx, &flags, &ts, 128u, NULL, &bl) == ADSP_CA_OK && cctx->last_frame0_gap == 0u, "clean call");

  /* Oversized while OPEN (L3: updates timestamp baseline so next contiguous call does NOT double-count ts_discontinuities). */
  uint64_t disc_before = st.ts_discontinuities;
  ch0[0] = 6.5f;
  ts.sample_time = 256.0;
  CHECK(adsp_ca_render_callback(cctx, &flags, &ts, 600u, NULL, &bl) == ADSP_CA_ERR_TOO_MANY_FRAMES && ch0[0] == 6.5f,
        "CA oversized OPEN untouched");
  ts.sample_time = 856.0;
  CHECK(adsp_ca_render_callback(cctx, &flags, &ts, 128u, NULL, &bl) == ADSP_CA_OK && cctx->last_frame0_gap == 1u &&
        st.ts_discontinuities == disc_before, "post-oversize gap without false ts discontinuity");

  /* Failed buffer check (ch0 valid, ch1 NULL): zeroes ONLY ch0, sets GAP, returns paramErr. */
  ch0[0] = 3.0f; ch0[127] = 3.0f;
  bufs[1].data = NULL;
  ts.sample_time = 984.0;
  CHECK(adsp_ca_render_callback(cctx, &flags, &ts, 128u, NULL, &bl) == ADSP_CA_ERR_PARAM &&
        ch0[0] == 0.0f && ch0[127] == 0.0f, "CA bad buf zeroes valid ch0 only");
  bufs[1].data = ch1;
  ts.sample_time = 1112.0;
  CHECK(adsp_ca_render_callback(cctx, &flags, &ts, 128u, NULL, &bl) == ADSP_CA_OK && cctx->last_frame0_gap == 1u, "post-badbuf gap");

  /* 3-chunk callback (384 frames) failing on chunk 2: keeps [0..127], zeroes [128..383], clears OutputIsSilence! */
  for (int i = 0; i < 384; i++) { ch0[i] = 9.0f; ch1[i] = 9.0f; }
  g_chunk_calls = 0;
  g_fail_chunk_at = 1;
  flags = ADSP_CA_ACTION_OUTPUT_IS_SILENCE;
  ts.sample_time = 1240.0;
  CHECK(adsp_ca_render_callback(cctx, &flags, &ts, 384u, NULL, &bl) == ADSP_CA_OK && g_chunk_calls == 2, "CA 3-chunk mid-fail");
  CHECK((flags & ADSP_CA_ACTION_OUTPUT_IS_SILENCE) == 0u, "CA mid-fail clears OutputIsSilence");
  CHECK(ch0[0] == 0.25f && ch0[127] == 0.25f && ch0[128] == 0.0f && ch0[383] == 0.0f, "CA mid-fail keeps chunk 1");

  g_fail_chunk_at = -1;
  ts.sample_time = 1624.0;
  CHECK(adsp_ca_render_callback(cctx, &flags, &ts, 128u, NULL, &bl) == ADSP_CA_OK && cctx->last_frame0_gap == 1u, "post-chunk-fail gap");

  /* Chunk-1 failure (off == 0) MUST set OutputIsSilence! */
  g_chunk_calls = 0; g_fail_chunk_at = 0; flags = 0u; ts.sample_time = 1752.0;
  CHECK(adsp_ca_render_callback(cctx, &flags, &ts, 128u, NULL, &bl) == ADSP_CA_OK &&
        (flags & ADSP_CA_ACTION_OUTPUT_IS_SILENCE) != 0u && ch0[0] == 0.0f, "CA chunk-0 fail sets OutputIsSilence");
  g_fail_chunk_at = -1;

  /* Zero-frame callback with jumped valid timestamp + NaN invalid timestamp! */
  ts.sample_time = 2000.0;
  CHECK(adsp_ca_render_callback(cctx, &flags, &ts, 128u, NULL, &bl) == ADSP_CA_OK, "seed baseline 2000");
  ts.sample_time = 2128.0;
  CHECK(adsp_ca_render_callback(cctx, &flags, &ts, 128u, NULL, &bl) == ADSP_CA_OK && cctx->last_frame0_gap == 0u, "contiguous 2128");
  ts.sample_time = 9000.0;
  CHECK(adsp_ca_render_callback(cctx, &flags, &ts, 0u, NULL, &bl) == ADSP_CA_OK, "0-frame jump");
  ts.sample_time = 9000.0;
  CHECK(adsp_ca_render_callback(cctx, &flags, &ts, 128u, NULL, &bl) == ADSP_CA_OK && cctx->last_frame0_gap == 1u, "post 0-frame jump gap");
  struct adsp_ca_timestamp bad_ts = { NAN, ADSP_CA_TS_SAMPLE_TIME_VALID };
  CHECK(adsp_ca_render_callback(cctx, &flags, &bad_ts, 128u, NULL, &bl) == ADSP_CA_OK && cctx->last_frame0_gap == 0u, "NaN ts");
  ts.sample_time = 50000.0;
  CHECK(adsp_ca_render_callback(cctx, &flags, &ts, 128u, NULL, &bl) == ADSP_CA_OK && cctx->last_frame0_gap == 0u, "re-seeded ts");

  /* AAudio 3-chunk mid-failure + oversized before-open! */
  struct adsp_aa_ctx *actx = adsp_aa_ctx_create(&vt, slab, 48000u, 512u, 2u, 0u, &st);
  adsp_gate_publish_ready(&actx->gate);
  float inter[1024];
  for (int i = 0; i < 1024; i++) inter[i] = 8.5f;
  CHECK(adsp_aa_data_callback(actx, inter, 513) == ADSP_AA_STOP && inter[0] == 8.5f &&
        adsp_aa_ctx_teardown_requested(actx) == 1, "AA oversized before-open untouched");
  __atomic_store_n(&actx->teardown_req, 0u, __ATOMIC_RELAXED);
  adsp_gate_open(&actx->gate);
  CHECK(adsp_aa_data_callback(actx, inter, 128) == ADSP_AA_CONTINUE && actx->last_frame0_gap == 1u, "AA initial gap");
  g_chunk_calls = 0; g_fail_chunk_at = 1;
  CHECK(adsp_aa_data_callback(actx, inter, 384) == ADSP_AA_CONTINUE && g_chunk_calls == 2, "AA 3-chunk mid-fail");
  CHECK(inter[0] == 0.25f && inter[255] == 0.25f && inter[256] == 0.0f && inter[767] == 0.0f, "AA keeps chunk 1");
  g_fail_chunk_at = -1;
  CHECK(adsp_aa_data_callback(actx, inter, 128) == ADSP_AA_CONTINUE && actx->last_frame0_gap == 1u, "AA post-fail gap");

  adsp_ca_ctx_destroy(cctx);
  adsp_aa_ctx_destroy(actx);
  adsp_slab_free(slab, vt.slab_bytes(), ml);
}

/* ---- Test 4: Multi-threaded §8.6 Gate Races (CoreAudio AND AAudio held/closing/timeout) ---- */

struct pause_sync { uint32_t entered; uint32_t release; };

static void hook_ca_pause(struct adsp_ca_ctx *ctx, void *user, uint32_t stage) {
  (void)ctx;
  struct pause_sync *ps = (struct pause_sync *)user;
  if (stage == ADSP_CA_HOOK_AFTER_ADMIT) {
    __atomic_store_n(&ps->entered, 1u, __ATOMIC_RELEASE);
    while (__atomic_load_n(&ps->release, __ATOMIC_ACQUIRE) == 0u) cpu_spin_pause();
  }
}

static void hook_aa_pause(struct adsp_aa_ctx *ctx, void *user, uint32_t stage) {
  (void)ctx;
  struct pause_sync *ps = (struct pause_sync *)user;
  if (stage == ADSP_AA_HOOK_AFTER_ADMIT) {
    __atomic_store_n(&ps->entered, 1u, __ATOMIC_RELEASE);
    while (__atomic_load_n(&ps->release, __ATOMIC_ACQUIRE) == 0u) cpu_spin_pause();
  }
}

struct ca_thread_arg { struct adsp_ca_ctx *ctx; float *ch0; float *ch1; uint32_t frames; int32_t result; };
static void *ca_worker(void *arg) {
  struct ca_thread_arg *a = (struct ca_thread_arg *)arg;
  struct adsp_ca_buffer bufs[2] = { {1u, a->frames * 4u, a->ch0}, {1u, a->frames * 4u, a->ch1} };
  struct adsp_ca_buffer_list bl = { 2u, bufs };
  uint32_t fl = 0u;
  a->result = adsp_ca_render_callback(a->ctx, &fl, NULL, a->frames, NULL, &bl);
  return NULL;
}

struct aa_thread_arg { struct adsp_aa_ctx *ctx; float *inter; int32_t frames; int32_t result; };
static void *aa_worker(void *arg) {
  struct aa_thread_arg *a = (struct aa_thread_arg *)arg;
  a->result = adsp_aa_data_callback(a->ctx, a->inter, a->frames);
  return NULL;
}

static void test_gate_concurrency_ca_and_aa(void) {
  struct adsp_kernel_vtable vt = ADSP_KERNEL_VTABLE(adsp_w1_gain_mix);
  int ml = 0;
  void *slab = adsp_slab_alloc(vt.slab_bytes(), vt.slab_align(), &ml);
  CHECK(vt.init(slab, 48000u) == ADSP_OK, "init");
  struct adsp_shim_stats st;
  adsp_shim_stats_init(&st);

  /* CoreAudio held + CLOSING + timeout */
  struct adsp_ca_ctx *ctx = adsp_ca_ctx_create(&vt, slab, 48000u, 256u, 2u, 0u, &st);
  adsp_gate_publish_ready(&ctx->gate);
  adsp_gate_open(&ctx->gate);
  float a0[64], a1[64], b0[64], b1[64];
  memset(a0, 0, sizeof(a0)); memset(a1, 0, sizeof(a1));
  struct adsp_ca_buffer bufs[2] = { {1u, 256u, a0}, {1u, 256u, a1} };
  struct adsp_ca_buffer_list bl = { 2u, bufs };
  uint32_t fl = 0u;
  CHECK(adsp_ca_render_callback(ctx, &fl, NULL, 64u, NULL, &bl) == ADSP_CA_OK, "CA warmup");

  struct pause_sync ps = { 0u, 0u };
  ctx->test_hook = hook_ca_pause; ctx->test_hook_user = &ps;
  struct ca_thread_arg targ = { ctx, a0, a1, 64u, -99 };
  pthread_t th;
  CHECK(pthread_create(&th, NULL, ca_worker, &targ) == 0, "CA spawn owner");
  while (__atomic_load_n(&ps.entered, __ATOMIC_ACQUIRE) == 0u) sched_yield();
  ctx->test_hook = NULL;

  for (int i = 0; i < 64; i++) { b0[i] = 5.5f; b1[i] = -4.5f; }
  struct adsp_ca_buffer bbufs[2] = { {1u, 256u, b0}, {1u, 256u, b1} };
  struct adsp_ca_buffer_list bbl = { 2u, bbufs };
  CHECK(adsp_ca_render_callback(ctx, &fl, NULL, 64u, NULL, &bbl) == ADSP_CA_ERR_CANNOT_DO &&
        b0[0] == 5.5f && b1[63] == -4.5f, "CA held-gate untouched");
  bbufs[1].data = NULL;
  CHECK(adsp_ca_render_callback(ctx, &fl, NULL, 64u, NULL, &bbl) == ADSP_CA_ERR_PARAM && b0[0] == 5.5f,
        "CA held-gate bad-buf untouched");

  __atomic_store_n(&ps.release, 1u, __ATOMIC_RELEASE);
  pthread_join(th, NULL);
  CHECK(adsp_ca_render_callback(ctx, &fl, NULL, 64u, NULL, &bl) == ADSP_CA_OK && ctx->last_frame0_gap == 1u,
        "CA held-gate atomically recorded GAP");

  /* AAudio real multi-threaded held-gate overlap (M9)! */
  struct adsp_aa_ctx *actx = adsp_aa_ctx_create(&vt, slab, 48000u, 256u, 2u, 0u, &st);
  adsp_gate_publish_ready(&actx->gate);
  adsp_gate_open(&actx->gate);
  float ai[128], bi[128];
  memset(ai, 0, sizeof(ai));
  for (int i = 0; i < 128; i++) bi[i] = 6.25f;
  CHECK(adsp_aa_data_callback(actx, ai, 64) == ADSP_AA_CONTINUE, "AA warmup");

  ps.entered = 0u; ps.release = 0u;
  actx->test_hook = hook_aa_pause; actx->test_hook_user = &ps;
  struct aa_thread_arg aarg = { actx, ai, 64, -99 };
  CHECK(pthread_create(&th, NULL, aa_worker, &aarg) == 0, "AA spawn owner");
  while (__atomic_load_n(&ps.entered, __ATOMIC_ACQUIRE) == 0u) sched_yield();
  actx->test_hook = NULL;

  CHECK(adsp_aa_data_callback(actx, bi, 64) == ADSP_AA_STOP && bi[0] == 6.25f &&
        adsp_aa_ctx_teardown_requested(actx) == 1, "AA held-gate STOP untouched + teardown_req");
  __atomic_store_n(&ps.release, 1u, __ATOMIC_RELEASE);
  pthread_join(th, NULL);
  CHECK(adsp_aa_data_callback(actx, ai, 64) == ADSP_AA_CONTINUE && actx->last_frame0_gap == 1u,
        "AA held-gate atomically recorded GAP");

  adsp_ca_ctx_destroy(ctx);
  adsp_aa_ctx_destroy(actx);
  adsp_slab_free(slab, vt.slab_bytes(), ml);
}

/* ---- Test 5: CoreAudio Manager (true concurrent stale callback during dispose, format mismatch,
 *              live draining producer survival, timeout, stop-without-init GAP, H1 destroy safety) ---- */

struct stale_conc_arg {
  struct adsp_ca_ctx *ctx;
  uint32_t armed;
  uint32_t go;
  int ok;
};

static void *stale_conc_worker(void *arg) {
  struct stale_conc_arg *a = (struct stale_conc_arg *)arg;
  __atomic_store_n(&a->armed, 1u, __ATOMIC_RELEASE);
  while (__atomic_load_n(&a->go, __ATOMIC_ACQUIRE) == 0u) sched_yield();
  float z0[16], z1[16];
  for (int i = 0; i < 16; i++) { z0[i] = 1.0f; z1[i] = 1.0f; }
  struct adsp_ca_buffer bs[2] = { {1u, 64u, z0}, {1u, 64u, z1} };
  struct adsp_ca_buffer_list bl = { 2u, bs };
  uint32_t fl = 0u;
  int32_t r = adsp_ca_render_callback(a->ctx, &fl, NULL, 16u, NULL, &bl);
  a->ok = (r == ADSP_CA_OK && (fl & ADSP_CA_ACTION_OUTPUT_IS_SILENCE) != 0u && z0[0] == 0.0f) ? 1 : 0;
  return NULL;
}

struct mock_ca_plat {
  int stop_calls;
  int dispose_calls;
  int fail_stop;
  int bad_eff_rate;
  int fail_dispose_on_create;
  pthread_t stale_th;
  struct stale_conc_arg sarg;
  int stale_spawned;
};

static int mock_ca_create(void *u, struct adsp_ca_ctx *ctx, uint32_t sr, uint32_t hm,
                          uint32_t *eff_sr, uint32_t *eff_hm, void **out_h) {
  struct mock_ca_plat *mp = (struct mock_ca_plat *)u;
  if (mp->fail_dispose_on_create) { *out_h = NULL; return -100; }
  *eff_sr = mp->bad_eff_rate ? (sr + 1000u) : sr;
  *eff_hm = hm;
  *out_h = (void *)ctx;
  return 0;
}
static int mock_ca_stop(void *u, void *h) {
  (void)h;
  struct mock_ca_plat *mp = (struct mock_ca_plat *)u;
  mp->stop_calls++;
  return mp->fail_stop ? -1 : 0;
}
static int mock_ca_dispose(void *u, void *h) {
  (void)h;
  struct mock_ca_plat *mp = (struct mock_ca_plat *)u;
  mp->dispose_calls++;
  if (mp->stale_spawned) {
    /* Release truly paused concurrent thread right BEFORE dispose finishes (old ctx still alive!). */
    __atomic_store_n(&mp->sarg.go, 1u, __ATOMIC_RELEASE);
    pthread_join(mp->stale_th, NULL);
    mp->stale_spawned = 0;
  }
  return 0;
}

struct live_prod_arg {
  struct adsp_producer_gate *pg;
  void *volatile *slab_ptr;
  struct adsp_kernel_vtable vt;
  uint32_t stop;
  uint64_t ok_pushes;
};

static void *live_producer_worker(void *arg) {
  struct live_prod_arg *a = (struct live_prod_arg *)arg;
  struct adsp_event ev;
  memset(&ev, 0, sizeof(ev));
  ev.kind = ADSP_EV_PARAM; ev.flags = ADSP_EV_FLAG_SINGLE; ev.target = 0u; ev.value = 0.5;
  while (__atomic_load_n(&a->stop, __ATOMIC_ACQUIRE) == 0u) {
    if (adsp_producer_try_enter(a->pg)) {
      void *sl = *a->slab_ptr;
      if (sl) {
        uint32_t pos = 0u;
        if (a->vt.position(sl, &pos) == ADSP_OK) {
          ev.when = pos;
          if (a->vt.ring_push_n(sl, &ev, 1u) == ADSP_OK) __atomic_fetch_add(&a->ok_pushes, 1u, __ATOMIC_RELAXED);
        }
      }
      adsp_producer_leave(a->pg);
    }
    sleep_ms(1u);
  }
  return NULL;
}

static void test_ca_manager_full(void) {
  struct adsp_kernel_vtable vt = ADSP_KERNEL_VTABLE(adsp_w1_gain_mix);
  struct mock_ca_plat mp;
  memset(&mp, 0, sizeof(mp));
  struct adsp_ca_platform_ops ops = { &mp, mock_ca_create, mock_ca_stop, mock_ca_dispose };
  struct adsp_ca_manager mgr;
  adsp_ca_manager_init(&mgr, &ops, 512u, 2u, 0u, 200000000ull);

  /* Effective-format mismatch refuses to open gate & cleans up cleanly (M9). */
  mp.bad_eff_rate = 1;
  CHECK(adsp_ca_manager_start_or_restart(&mgr, &vt, 48000u, NULL, NULL) == -8 && mgr.active_ctx == NULL,
        "CA effective-format mismatch rejected");
  mp.bad_eff_rate = 0;

  CHECK(adsp_ca_manager_start_or_restart(&mgr, &vt, 48000u, NULL, NULL) == 0, "CA start 48k");

  /* Spawn truly paused concurrent stale-callback thread holding active_ctx before restart! */
  mp.sarg.ctx = mgr.active_ctx; mp.sarg.armed = 0u; mp.sarg.go = 0u; mp.sarg.ok = 0;
  CHECK(pthread_create(&mp.stale_th, NULL, stale_conc_worker, &mp.sarg) == 0, "spawn paused stale thread");
  while (__atomic_load_n(&mp.sarg.armed, __ATOMIC_ACQUIRE) == 0u) sched_yield();
  mp.stale_spawned = 1;

  /* Live producer thread pushing real events while audio callback drains ring across restarts! */
  struct live_prod_arg parg = { &mgr.prod_gate, (void *volatile *)&mgr.slab, vt, 0u, 0u };
  pthread_t pth;
  CHECK(pthread_create(&pth, NULL, live_producer_worker, &parg) == 0, "spawn live producer");

  float o0[64], o1[64];
  struct adsp_ca_buffer bs[2] = { {1u, 256u, o0}, {1u, 256u, o1} };
  struct adsp_ca_buffer_list bl = { 2u, bs };
  uint32_t fl = 0u;
  for (int k = 0; k < 5; k++) { (void)adsp_ca_render_callback(mgr.active_ctx, &fl, NULL, 64u, NULL, &bl); sleep_ms(1u); }

  /* Restart 48k -> 96k -> 48k: paused stale thread runs inside dispose_unit, producer survives! */
  CHECK(adsp_ca_manager_start_or_restart(&mgr, &vt, 96000u, NULL, NULL) == 0, "CA restart 96k");
  CHECK(mp.sarg.ok == 1, "concurrent paused stale callback ran safely before dispose completed");
  uint64_t pushes_mid = __atomic_load_n(&parg.ok_pushes, __ATOMIC_RELAXED);
  for (int k = 0; k < 6; k++) { (void)adsp_ca_render_callback(mgr.active_ctx, &fl, NULL, 64u, NULL, &bl); sleep_ms(2u); }
  CHECK(adsp_ca_manager_start_or_restart(&mgr, &vt, 48000u, NULL, NULL) == 0, "CA restart 48k");
  for (int k = 0; k < 6; k++) { (void)adsp_ca_render_callback(mgr.active_ctx, &fl, NULL, 64u, NULL, &bl); sleep_ms(2u); }
  CHECK(__atomic_load_n(&parg.ok_pushes, __ATOMIC_RELAXED) > pushes_mid && pushes_mid > 0u,
        "producer pushed ADSP_OK events both before and after restart");

  /* H1 check: stop() keeps producer paused so destroy() frees slab with ZERO race even before producer joins! */
  CHECK(adsp_ca_manager_stop(&mgr) == 0, "CA final stop keeps producer paused");
  adsp_ca_manager_destroy(&mgr);
  __atomic_store_n(&parg.stop, 1u, __ATOMIC_RELEASE);
  pthread_join(pth, NULL);

  /* M3 check: host create_and_start returning -100 (dispose failed) leaks context & marks mgr failed! */
  adsp_ca_manager_init(&mgr, &ops, 512u, 2u, 0u, 50000000ull);
  mp.fail_dispose_on_create = 1;
  CHECK(adsp_ca_manager_start_or_restart(&mgr, &vt, 48000u, NULL, NULL) == -8 &&
        mgr.failed == 1 && mgr.retired_ctx != NULL, "M3 host dispose failure retains nctx & disables restarts");
  adsp_ca_ctx_destroy(mgr.retired_ctx);
  adsp_slab_free(mgr.slab, mgr.slab_bytes, mgr.slab_mlocked);
}

/* ---- Test 6: AAudio Manager (split open/start, bad capacity never starts, alt max_frames,
 *              timeout, failed request_stop/close, disconnect before/during wait, live retired ctx) ---- */

struct mock_aa_plat {
  uint32_t eff_rate;
  int32_t cap;
  int32_t state;
  int32_t req_stop_ret;
  int32_t wait_ret;
  int32_t wait_next_state;
  int32_t close_ret;
  int open_calls;
  int start_calls;
  int stop_calls;
  int close_calls;
};

static int mock_aa_open(void *u, struct adsp_aa_ctx *ctx, uint32_t req_rate, uint32_t chans,
                        uint32_t h_max, struct adsp_aa_stream_info *info, void **out_s) {
  struct mock_aa_plat *mp = (struct mock_aa_plat *)u;
  (void)req_rate; (void)h_max;
  mp->open_calls++;
  info->format = ADSP_AA_FORMAT_PCM_FLOAT;
  info->sample_rate = (int32_t)mp->eff_rate;
  info->channel_count = (int32_t)chans;
  info->buffer_capacity = mp->cap;
  *out_s = (void *)ctx;
  return 0;
}
static int32_t mock_aa_start(void *u, void *s) { (void)s; ((struct mock_aa_plat *)u)->start_calls++; return ADSP_AA_OK; }
static int32_t mock_aa_get_state(void *u, void *s) { (void)s; return ((struct mock_aa_plat *)u)->state; }
static int32_t mock_aa_req_stop(void *u, void *s) { (void)s; struct mock_aa_plat *m = (struct mock_aa_plat *)u; m->stop_calls++; return m->req_stop_ret; }
static int32_t mock_aa_wait(void *u, void *s, int32_t in_st, int32_t *nxt, int64_t tmo) {
  (void)s; (void)in_st; (void)tmo;
  struct mock_aa_plat *m = (struct mock_aa_plat *)u;
  if (nxt) *nxt = m->wait_next_state;
  return m->wait_ret;
}
static int32_t mock_aa_close(void *u, void *s) { (void)s; struct mock_aa_plat *m = (struct mock_aa_plat *)u; m->close_calls++; return m->close_ret; }

static int select_alt_rate_kernel(void *u, uint32_t eff_rate, struct adsp_kernel_vtable *out_vt) {
  (void)u;
  struct adsp_kernel_vtable vt = ADSP_KERNEL_VTABLE(adsp_w1_gain_mix);
  if (eff_rate == 96000u) vt.max_frames = alt64_max_frames;
  *out_vt = vt;
  return 0;
}

static void test_aa_manager_full(void) {
  struct adsp_kernel_vtable vt = ADSP_KERNEL_VTABLE(adsp_w1_gain_mix);
  struct mock_aa_plat mp = { 48000u, 256, ADSP_AA_STATE_STARTED, ADSP_AA_OK, ADSP_AA_OK, ADSP_AA_STATE_STOPPED, ADSP_AA_OK, 0, 0, 0, 0 };
  struct adsp_aa_platform_ops ops = { &mp, mock_aa_open, mock_aa_start, mock_aa_get_state, mock_aa_req_stop, mock_aa_wait, mock_aa_close, NULL };
  struct adsp_aa_manager mgr;
  adsp_aa_manager_init(&mgr, &ops, 512u, 2u, 0u, 20000000ull, 200000000ull);

  /* M4 check: negotiated capacity > H_max MUST close without EVER calling start_stream! */
  mp.cap = 1024;
  CHECK(adsp_aa_manager_start_or_restart(&mgr, &vt, 48000u, select_alt_rate_kernel, NULL, NULL, NULL) == -6, "AA cap>H_max rejected");
  CHECK(mp.start_calls == 0 && mp.close_calls == 1, "AA cap>H_max closed WITHOUT starting");
  mp.cap = 256;

  /* Start 48k -> reopen into 96k (different max_frames=64) -> disconnect before stop -> disconnect during wait! */
  CHECK(adsp_aa_manager_start_or_restart(&mgr, &vt, 48000u, select_alt_rate_kernel, NULL, NULL, NULL) == 0 &&
        mgr.active_ctx->max_frames == 128u && mp.start_calls == 1, "AA start 48k");
  float inter[128];
  memset(inter, 0, sizeof(inter));
  CHECK(adsp_aa_data_callback(mgr.active_ctx, inter, 999) == ADSP_AA_STOP, "AA oversize STOP");
  mp.eff_rate = 96000u;
  CHECK(adsp_aa_manager_poll_teardown(&mgr, &vt, 96000u, select_alt_rate_kernel, NULL, NULL, NULL) == 1 &&
        mgr.active_ctx->max_frames == 64u, "AA reopen alt max_frames=64");

  /* Real retired-context teardown no-op (context WAS opened, then closed via close_and_wait -> poll_teardown returns 0!). */
  CHECK(adsp_gate_close_and_wait(&mgr.active_ctx->gate, 10000000ull) == 1, "close active gate");
  adsp_aa_error_callback(mgr.active_ctx, ADSP_AA_ERR_DISCONNECTED);
  CHECK(adsp_aa_manager_poll_teardown(&mgr, &vt, 48000u, select_alt_rate_kernel, NULL, NULL, NULL) == 0,
        "already-closed active context teardown_req starts nothing new");
  /* Re-open via full start_or_restart. */
  mp.state = ADSP_AA_STATE_DISCONNECTED;
  int stops_before = mp.stop_calls;
  mp.eff_rate = 48000u;
  CHECK(adsp_aa_manager_start_or_restart(&mgr, &vt, 48000u, select_alt_rate_kernel, NULL, NULL, NULL) == 0 &&
        mp.stop_calls == stops_before, "already-disconnected skips request_stop");

  /* M5 check: real CLOSED (12) is terminal for stop phase! */
  mp.state = ADSP_AA_STATE_CLOSED;
  stops_before = mp.stop_calls;
  CHECK(adsp_aa_manager_start_or_restart(&mgr, &vt, 48000u, select_alt_rate_kernel, NULL, NULL, NULL) == 0 &&
        mp.stop_calls == stops_before, "AA STATE_CLOSED (12) is terminal");

  /* Disconnect during wait_for_state_change proceeds cleanly to close. */
  mp.state = ADSP_AA_STATE_STARTED;
  mp.wait_ret = ADSP_AA_ERR_DISCONNECTED;
  CHECK(adsp_aa_manager_stop(&mgr) == 0 && mgr.failed == 0 && mgr.retired_ctx == NULL, "disconnect during wait closes");

  /* AAudio gate-wait timeout -> calls ZERO stop/close, marks failed=1! */
  mp.wait_ret = ADSP_AA_OK;
  CHECK(adsp_aa_manager_start_or_restart(&mgr, &vt, 48000u, select_alt_rate_kernel, NULL, NULL, NULL) == 0, "AA restart for timeout");
  struct pause_sync ps = { 0u, 0u };
  mgr.active_ctx->test_hook = hook_aa_pause; mgr.active_ctx->test_hook_user = &ps;
  struct aa_thread_arg aarg = { mgr.active_ctx, inter, 64, -99 };
  pthread_t th;
  CHECK(pthread_create(&th, NULL, aa_worker, &aarg) == 0, "AA spawn paused owner");
  while (__atomic_load_n(&ps.entered, __ATOMIC_ACQUIRE) == 0u) sched_yield();
  stops_before = mp.stop_calls; int closes_before = mp.close_calls;
  CHECK(adsp_aa_manager_stop(&mgr) == -10 && mp.stop_calls == stops_before && mp.close_calls == closes_before &&
        mgr.failed == 1, "AA gate-wait timeout calls ZERO stop/close");
  __atomic_store_n(&ps.release, 1u, __ATOMIC_RELEASE);
  pthread_join(th, NULL);
  adsp_aa_ctx_destroy(mgr.retired_ctx);
  adsp_slab_free(mgr.slab, mgr.slab_bytes, mgr.slab_mlocked);

  /* AAudio failed request_stop & failed close_stream keep retired_ctx and set failed=1 (M9)! */
  adsp_aa_manager_init(&mgr, &ops, 512u, 2u, 0u, 50000000ull, 50000000ull);
  mp.req_stop_ret = ADSP_AA_ERR_INVALID_STATE;
  CHECK(adsp_aa_manager_start_or_restart(&mgr, &vt, 48000u, NULL, NULL, NULL, NULL) == 0, "AA start for req_stop fail");
  CHECK(adsp_aa_manager_stop(&mgr) == -11 && mgr.failed == 1 && mgr.retired_ctx != NULL, "AA failed req_stop sticky");
  adsp_aa_ctx_destroy(mgr.retired_ctx);
  adsp_slab_free(mgr.slab, mgr.slab_bytes, mgr.slab_mlocked);

  adsp_aa_manager_init(&mgr, &ops, 512u, 2u, 0u, 50000000ull, 50000000ull);
  mp.req_stop_ret = ADSP_AA_OK; mp.close_ret = ADSP_AA_ERR_INVALID_HANDLE;
  CHECK(adsp_aa_manager_start_or_restart(&mgr, &vt, 48000u, NULL, NULL, NULL, NULL) == 0, "AA start for close fail");
  CHECK(adsp_aa_manager_stop(&mgr) == -14 && mgr.failed == 1 && mgr.retired_ctx != NULL, "AA failed close sticky");
  adsp_aa_ctx_destroy(mgr.retired_ctx);
  adsp_slab_free(mgr.slab, mgr.slab_bytes, mgr.slab_mlocked);
}

/* ---- Test 7: Concurrent callback flood vs repeated CoreAudio restarts ---- */

struct race_audio_arg { struct adsp_ca_ctx *volatile *ctx_slot; uint32_t stop; uint64_t calls; };
static void *race_audio_worker(void *arg) {
  struct race_audio_arg *a = (struct race_audio_arg *)arg;
  float b0[64], b1[64];
  memset(b0, 0, sizeof(b0)); memset(b1, 0, sizeof(b1));
  struct adsp_ca_buffer bufs[2] = { {1u, 256u, b0}, {1u, 256u, b1} };
  struct adsp_ca_buffer_list bl = { 2u, bufs };
  while (__atomic_load_n(&a->stop, __ATOMIC_ACQUIRE) == 0u) {
    struct adsp_ca_ctx *c = __atomic_load_n(a->ctx_slot, __ATOMIC_ACQUIRE);
    if (c) { uint32_t fl = 0u; (void)adsp_ca_render_callback(c, &fl, NULL, 64u, NULL, &bl); a->calls++; }
  }
  return NULL;
}
struct race_plat { struct adsp_ca_ctx *volatile cur_ctx; pthread_t audio_th; struct race_audio_arg rarg; int running; };
static int race_create(void *u, struct adsp_ca_ctx *ctx, uint32_t sr, uint32_t hm,
                       uint32_t *eff_sr, uint32_t *eff_hm, void **out_h) {
  struct race_plat *rp = (struct race_plat *)u;
  *eff_sr = sr; *eff_hm = hm; *out_h = (void *)ctx;
  __atomic_store_n(&rp->cur_ctx, ctx, __ATOMIC_RELEASE);
  rp->rarg.ctx_slot = &rp->cur_ctx;
  __atomic_store_n(&rp->rarg.stop, 0u, __ATOMIC_RELEASE);
  if (pthread_create(&rp->audio_th, NULL, race_audio_worker, &rp->rarg) != 0) return -1;
  rp->running = 1;
  return 0;
}
static int race_stop(void *u, void *h) { (void)h; struct race_plat *rp = (struct race_plat *)u; if (rp->running) __atomic_store_n(&rp->rarg.stop, 1u, __ATOMIC_RELEASE); return 0; }
static int race_dispose(void *u, void *h) {
  (void)h; struct race_plat *rp = (struct race_plat *)u;
  if (rp->running) { pthread_join(rp->audio_th, NULL); __atomic_store_n(&rp->cur_ctx, NULL, __ATOMIC_RELEASE); rp->running = 0; }
  return 0;
}

static void test_concurrent_restart_stress(void) {
  struct adsp_kernel_vtable vt = ADSP_KERNEL_VTABLE(adsp_w1_gain_mix);
  struct race_plat rp;
  memset(&rp, 0, sizeof(rp));
  struct adsp_ca_platform_ops ops = { &rp, race_create, race_stop, race_dispose };
  struct adsp_ca_manager mgr;
  adsp_ca_manager_init(&mgr, &ops, 256u, 2u, 0u, 500000000ull);
  uint32_t rates[2] = { 48000u, 96000u };
  for (int i = 0; i < 12; i++) {
    CHECK(adsp_ca_manager_start_or_restart(&mgr, &vt, rates[i & 1], NULL, NULL) == 0, "stress restart");
    sleep_ms(2u);
  }
  CHECK(adsp_ca_manager_stop(&mgr) == 0 && rp.rarg.calls > 0u && mgr.stats.restarts == 11u, "stress ok");
  adsp_ca_manager_destroy(&mgr);
}

static uint32_t g_dyn_ch_out = 2u;
static uint32_t dyn_channels_out(void) { return g_dyn_ch_out; }
static uint32_t huge_slab_align(void) { return 0x80000000u; }

static int32_t wrap_process_pos_err(void *slab, const float *const *in, float *const *out, uint32_t frames) {
  (void)slab; (void)in; (void)out; (void)frames;
  return 1; /* Positive non-ADSP_OK status must fail closed as chunk error. */
}

static int32_t wrap_process_extra_idx(void *slab, const float *const *in, float *const *out, uint32_t frames) {
  int32_t rc = adsp_w1_gain_mix_process(slab, in, out, frames);
  if (rc == ADSP_OK && out && out[1]) {
    int call = __atomic_fetch_add(&g_chunk_calls, 1, __ATOMIC_RELAXED);
    float mark = (float)(call + 1) * 10.0f;
    for (uint32_t f = 0u; f < frames; f++) out[1][f] = mark;
  }
  return rc;
}

static int fail_selector_cb(void *u, uint32_t eff_rate, struct adsp_kernel_vtable *out_vt) {
  (void)u; (void)eff_rate; (void)out_vt;
  return -1;
}

static int64_t g_last_wait_tmo = 0;
static int32_t mock_aa_req_stop_open_strict(void *u, void *s) {
  (void)s;
  struct mock_aa_plat *m = (struct mock_aa_plat *)u;
  m->stop_calls++;
  if (m->state == ADSP_AA_STATE_OPEN) return ADSP_AA_ERR_INVALID_STATE;
  return m->req_stop_ret;
}
static int32_t mock_aa_wait_rec_tmo(void *u, void *s, int32_t in_st, int32_t *nxt, int64_t tmo) {
  (void)s; (void)in_st;
  g_last_wait_tmo = tmo;
  struct mock_aa_plat *m = (struct mock_aa_plat *)u;
  if (nxt) *nxt = m->wait_next_state;
  return m->wait_ret;
}

/* ---- Test 8: Regression pins for extra_out chunking, OPEN abort, stop_unit/failed quarantine,
 *              negotiated sample_rate, immutable output_chans, positive rc error, huge align, tmo clamp ---- */
static void test_hardening_regressions(void) {
  struct adsp_kernel_vtable vt = ADSP_KERNEL_VTABLE(adsp_w1_gain_mix);

  /* F11: huge slab_align / slab_bytes rejected. */
  struct adsp_kernel_vtable vt_ha = vt;
  vt_ha.slab_align = huge_slab_align;
  CHECK(!adsp_validate_kernel_vtable(&vt_ha, 4096u), "huge slab_align rejected by validator");
  int ml = 0;
  CHECK(adsp_slab_alloc(4096u, 0x80000000u, &ml) == NULL, "huge slab_align rejected by slab_alloc");
  CHECK(adsp_slab_alloc(67108865u, 128u, &ml) == NULL, "oversized slab_bytes rejected by slab_alloc");

  void *slab = adsp_slab_alloc(vt.slab_bytes(), vt.slab_align(), &ml);
  CHECK(slab != NULL && vt.init(slab, 48000u) == ADSP_OK, "slab alloc/init");
  struct adsp_shim_stats st;
  adsp_shim_stats_init(&st);

  /* F6: CoreAudio 3-chunk render (384 frames, max_frames=128) must advance extra_out_buf by +off! */
  struct adsp_kernel_vtable vt_ex = vt;
  vt_ex.process = wrap_process_extra_idx;
  struct adsp_ca_ctx *cctx = adsp_ca_ctx_create(&vt_ex, slab, 48000u, 512u, 1u, 0u, &st);
  CHECK(cctx != NULL, "CA extra_out ctx");
  adsp_gate_publish_ready(&cctx->gate);
  adsp_gate_open(&cctx->gate);
  float out0[384];
  memset(out0, 0, sizeof(out0));
  struct adsp_ca_buffer ob = { 1u, 384u * 4u, out0 };
  struct adsp_ca_buffer_list obl = { 1u, &ob };
  uint32_t fl = 0u;
  g_chunk_calls = 0;
  CHECK(adsp_ca_render_callback(cctx, &fl, NULL, 384u, NULL, &obl) == ADSP_CA_OK && g_chunk_calls == 3,
        "CA 3-chunk extra_out render");
  CHECK(cctx->extra_out_buf[0] == 10.0f && cctx->extra_out_buf[127] == 10.0f &&
        cctx->extra_out_buf[128] == 20.0f && cctx->extra_out_buf[255] == 20.0f &&
        cctx->extra_out_buf[256] == 30.0f && cctx->extra_out_buf[383] == 30.0f,
        "CA extra_out_buf preserves all 3 chunks at +off");
  adsp_ca_ctx_destroy(cctx);

  /* F9: Dynamic channels_out() mutating to > MAX_CHANS after ctx_create cannot overflow callback,
   * and positive nonzero rc fails closed as chunk error! */
  struct adsp_kernel_vtable vt_dyn = vt;
  g_dyn_ch_out = 2u;
  vt_dyn.channels_out = dyn_channels_out;
  vt_dyn.process = wrap_process_pos_err;
  struct adsp_ca_ctx *cctx2 = adsp_ca_ctx_create(&vt_dyn, slab, 48000u, 256u, 1u, 0u, &st);
  struct adsp_aa_ctx *actx2 = adsp_aa_ctx_create(&vt_dyn, slab, 48000u, 256u, 1u, 0u, &st);
  CHECK(cctx2 != NULL && actx2 != NULL, "dyn ctx create");
  g_dyn_ch_out = 64u; /* Would stack-overflow out_ptrs[32] if callback re-called vt.channels_out()! */
  adsp_gate_publish_ready(&cctx2->gate); adsp_gate_open(&cctx2->gate);
  adsp_gate_publish_ready(&actx2->gate); adsp_gate_open(&actx2->gate);
  for (int i = 0; i < 64; i++) out0[i] = 5.0f;
  uint64_t ce0 = st.chunk_errors;
  CHECK(adsp_ca_render_callback(cctx2, &fl, NULL, 64u, NULL, &obl) == ADSP_CA_OK &&
        out0[0] == 0.0f && st.chunk_errors == ce0 + 1u, "CA immutable output_chans + pos rc error");
  for (int i = 0; i < 64; i++) out0[i] = 5.0f;
  CHECK(adsp_aa_data_callback(actx2, out0, 64) == ADSP_AA_CONTINUE &&
        out0[0] == 0.0f && st.chunk_errors == ce0 + 2u, "AA immutable output_chans + pos rc error");
  adsp_ca_ctx_destroy(cctx2);
  adsp_aa_ctx_destroy(actx2);
  adsp_slab_free(slab, vt.slab_bytes(), ml);

  /* F8 (CoreAudio): eff_rate mismatch + stop_unit failure must NOT dispose, must set failed=1 & keep prod paused! */
  struct mock_ca_plat cmp;
  memset(&cmp, 0, sizeof(cmp));
  cmp.bad_eff_rate = 1;
  cmp.fail_stop = 1;
  struct adsp_ca_platform_ops cops = { &cmp, mock_ca_create, mock_ca_stop, mock_ca_dispose };
  struct adsp_ca_manager cmgr;
  adsp_ca_manager_init(&cmgr, &cops, 512u, 2u, 0u, 50000000ull);
  CHECK(adsp_ca_manager_start_or_restart(&cmgr, &vt, 48000u, NULL, NULL) == -8 &&
        cmgr.failed == 1 && cmgr.retired_ctx != NULL && cmp.dispose_calls == 0 &&
        adsp_producer_try_enter(&cmgr.prod_gate) == 0,
        "CA mismatch stop_unit fail skips dispose, sets failed=1, keeps producer paused");
  adsp_ca_ctx_destroy(cmgr.retired_ctx);
  adsp_slab_free(cmgr.slab, cmgr.slab_bytes, cmgr.slab_mlocked);

  /* F7 + F8 (AAudio): OPEN stream abort skips request_stop, closes cleanly, keeps mgr usable;
   * selector==NULL syncs negotiated eff_rate; STOPPING skips request_stop; UINT64_MAX tmo clamps to INT64_MAX;
   * failed close keeps producer paused! */
  struct mock_aa_plat amp = { 44100u, 256, ADSP_AA_STATE_OPEN, ADSP_AA_OK, ADSP_AA_OK, ADSP_AA_STATE_STOPPED, ADSP_AA_OK, 0, 0, 0, 0 };
  struct adsp_aa_platform_ops aops = { &amp, mock_aa_open, mock_aa_start, mock_aa_get_state, mock_aa_req_stop_open_strict, mock_aa_wait_rec_tmo, mock_aa_close, NULL };
  struct adsp_aa_manager amgr;
  adsp_aa_manager_init(&amgr, &aops, 512u, 2u, 0u, 50000000ull, UINT64_MAX);
  CHECK(adsp_aa_manager_start_or_restart(&amgr, &vt, 48000u, fail_selector_cb, NULL, NULL, NULL) == -7 &&
        amp.stop_calls == 0 && amp.close_calls == 1 && amgr.failed == 0 && amgr.retired_ctx == NULL,
        "AA OPEN abort skips request_stop, closes stream, stays healthy");
  /* Now start with selector==NULL and negotiated eff_rate=44100 != req_rate=48000 -> sample_rate must sync to 44100! */
  CHECK(adsp_aa_manager_start_or_restart(&amgr, &vt, 48000u, NULL, NULL, NULL, NULL) == 0 &&
        amgr.active_ctx != NULL && amgr.active_ctx->sample_rate == 44100u,
        "AA selector==NULL updates ctx->sample_rate to negotiated eff_rate");
  /* Stop from STOPPING state skips request_stop and clamps UINT64_MAX timeout to INT64_MAX (> 0). */
  amp.state = ADSP_AA_STATE_STOPPING;
  g_last_wait_tmo = -1;
  CHECK(adsp_aa_manager_stop(&amgr) == 0 && amp.stop_calls == 0 && g_last_wait_tmo == INT64_MAX,
        "AA STOPPING skips request_stop and clamps timeout to INT64_MAX");
  /* Failed close on cap>H_max sets failed=1 and keeps producer paused! */
  amp.cap = 1024;
  amp.close_ret = ADSP_AA_ERR_INVALID_HANDLE;
  CHECK(adsp_aa_manager_start_or_restart(&amgr, &vt, 48000u, NULL, NULL, NULL, NULL) == -6 &&
        amgr.failed == 1 && amgr.retired_ctx != NULL && adsp_producer_try_enter(&amgr.prod_gate) == 0,
        "AA failed close sets failed=1 and keeps producer paused");
  adsp_aa_ctx_destroy(amgr.retired_ctx);
  adsp_slab_free(amgr.slab, amgr.slab_bytes, amgr.slab_mlocked);
}

int main(void) {
  test_startup_unready_and_signal_accuracy();
  test_validity_bus_and_planar_bridge();
  test_validation_chunking_and_timestamps();
  test_gate_concurrency_ca_and_aa();
  test_ca_manager_full();
  test_aa_manager_full();
  test_concurrent_restart_stress();
  test_hardening_regressions();
  if (g_fails == 0) {
    printf("[OK] native_shim_test: all CoreAudio, AAudio, validity-bus, and section 8.6 checks passed\n");
    return 0;
  }
  fprintf(stderr, "[FAIL] native_shim_test: %d failures\n", g_fails);
  return 1;
}
