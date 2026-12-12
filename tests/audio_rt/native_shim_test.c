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
#include "apple/adsp_coreaudio_duplex.h"
#include "android/adsp_aaudio.h"
#include "android/adsp_aaudio_duplex.h"
#include "native/adsp_fifo.h"
#include "native/adsp_gate.h"
#include "native/adsp_swap_rack.h"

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

/* H4 mock: request_stop() returns INVALID_STATE while transitioning stream asynchronously to target_state. */
struct mock_aa_inv_state {
  int32_t state;
  int32_t next_after_req_stop;
  int stop_calls;
  int wait_calls;
  int close_calls;
};

static int inv_aa_open(void *u, struct adsp_aa_ctx *ctx, uint32_t req_rate, uint32_t chans,
                       uint32_t h_max, struct adsp_aa_stream_info *info, void **out_st) {
  struct mock_aa_inv_state *m = (struct mock_aa_inv_state *)u;
  (void)ctx; (void)h_max;
  m->state = ADSP_AA_STATE_OPEN;
  info->format = ADSP_AA_FORMAT_PCM_FLOAT;
  info->sample_rate = (int32_t)req_rate;
  info->channel_count = (int32_t)chans;
  info->buffer_capacity = 256;
  *out_st = (void *)0xAA44;
  return 0;
}
static int32_t inv_aa_start(void *u, void *st) {
  (void)st;
  ((struct mock_aa_inv_state *)u)->state = ADSP_AA_STATE_STARTED;
  return ADSP_AA_OK;
}
static int32_t inv_aa_get_state(void *u, void *st) {
  (void)st;
  return ((struct mock_aa_inv_state *)u)->state;
}
static int32_t inv_aa_req_stop(void *u, void *st) {
  (void)st;
  struct mock_aa_inv_state *m = (struct mock_aa_inv_state *)u;
  m->stop_calls++;
  m->state = m->next_after_req_stop;
  return ADSP_AA_ERR_INVALID_STATE;
}
static int32_t inv_aa_wait(void *u, void *st, int32_t cur, int32_t *next, int64_t tmo) {
  (void)st; (void)cur; (void)tmo;
  struct mock_aa_inv_state *m = (struct mock_aa_inv_state *)u;
  m->wait_calls++;
  m->state = ADSP_AA_STATE_STOPPED;
  if (next) *next = ADSP_AA_STATE_STOPPED;
  return ADSP_AA_OK;
}
static int32_t inv_aa_close(void *u, void *st) {
  (void)st;
  struct mock_aa_inv_state *m = (struct mock_aa_inv_state *)u;
  m->close_calls++;
  m->state = ADSP_AA_STATE_CLOSED;
  return ADSP_AA_OK;
}

static void test_aaudio_invalid_state_stop_race(void) {
  struct adsp_kernel_vtable vt = ADSP_KERNEL_VTABLE(adsp_w1_gain_mix);
  struct mock_aa_inv_state ms;
  memset(&ms, 0, sizeof(ms));
  struct adsp_aa_platform_ops ops = {
    &ms, inv_aa_open, inv_aa_start, inv_aa_get_state, inv_aa_req_stop, inv_aa_wait, inv_aa_close, NULL
  };
  struct adsp_aa_manager mgr;
  adsp_aa_manager_init(&mgr, &ops, 512u, 2u, 0u, 50000000ull, 50000000ull);

  /* Case 1: request_stop() returns INVALID_STATE because stream entered STOPPING -> waits & closes cleanly! */
  ms.next_after_req_stop = ADSP_AA_STATE_STOPPING;
  CHECK(adsp_aa_manager_start_or_restart(&mgr, &vt, 48000u, NULL, NULL, NULL, NULL) == 0, "H4 start 1");
  CHECK(adsp_aa_manager_start_or_restart(&mgr, &vt, 48000u, NULL, NULL, NULL, NULL) == 0 &&
        mgr.failed == 0 && ms.stop_calls == 1 && ms.wait_calls == 1 && ms.close_calls == 1,
        "H4 INVALID_STATE -> STOPPING waits, closes, and restarts cleanly");

  /* Case 2: request_stop() returns INVALID_STATE because stream already reached STOPPED -> closes directly! */
  ms.next_after_req_stop = ADSP_AA_STATE_STOPPED;
  CHECK(adsp_aa_manager_stop(&mgr) == 0 && mgr.failed == 0 &&
        ms.stop_calls == 2 && ms.wait_calls == 1 && ms.close_calls == 2,
        "H4 INVALID_STATE -> STOPPED closes cleanly without bricking manager");

  /* Manager remains usable after both races. */
  CHECK(adsp_aa_manager_start_or_restart(&mgr, &vt, 48000u, NULL, NULL, NULL, NULL) == 0 && mgr.failed == 0,
        "H4 manager restarts cleanly after INVALID_STATE stop races");
  adsp_aa_manager_destroy(&mgr);
}

/* ---- Duplex hardening regressions: AAudio over-read/xrun-underflow, CoreAudio non-finite ts, init invariants ---- */
struct dup_spy_slab {
  float last_val0;
  uint32_t total_frames;
};

static uint32_t dup_spy_abi(void) { return ADSP_ABI_VERSION_V1; }
static uint64_t dup_spy_hash(void) { return 0x44555031ull; }
static uint32_t dup_spy_sbytes(void) { return (uint32_t)sizeof(struct dup_spy_slab); }
static uint32_t dup_spy_salign(void) { return 128u; }
static uint32_t dup_spy_mframes(void) { return 64u; }
static uint32_t dup_spy_cin(void) { return 3u; }
static uint32_t dup_spy_cout(void) { return 2u; }
static uint32_t dup_spy_lat(void) { return 0u; }
static uint32_t dup_spy_rcap(void) { return 16u; }
static int32_t dup_spy_init(void *s, uint32_t sr) { (void)sr; memset(s, 0, sizeof(struct dup_spy_slab)); return 0; }
static int32_t dup_spy_ps(void *s, uint32_t id, double v) { (void)s; (void)id; (void)v; return 0; }
static int32_t dup_spy_ts(void *s, uint32_t id, const float *d, uint32_t n) { (void)s; (void)id; (void)d; (void)n; return 0; }
static int32_t dup_spy_bs(void *s, uint32_t id, const double *d, uint32_t n) { (void)s; (void)id; (void)d; (void)n; return 0; }
static int32_t dup_spy_pf(const void *s) { (void)s; return 0; }
static int32_t dup_spy_pos(const void *s, uint32_t *o) { (void)s; if (o) *o = 0u; return 0; }
static int32_t dup_spy_rp(void *s, const struct adsp_event *e, uint32_t n) { (void)s; (void)e; (void)n; return 0; }
static int32_t dup_spy_proc(void *s, const float *const *in, float *const *out, uint32_t n) {
  struct dup_spy_slab *st = (struct dup_spy_slab *)s;
  if (n > 0u) st->last_val0 = in[2][0];
  st->total_frames += n;
  for (uint32_t c = 0u; c < 2u; c++) memset(out[c], 0, (size_t)n * sizeof(float));
  return 0;
}
static int32_t dup_spy_proci(void *s, const float *in, float *out, uint32_t n) {
  (void)s; (void)in; memset(out, 0, (size_t)n * 2u * sizeof(float)); return 0;
}

struct dup_mock_in { int32_t ret_val; int32_t xruns; int reads; };
static int32_t dup_mock_read(void *u, void *st, float *dst, int32_t nf) {
  (void)st;
  struct dup_mock_in *m = (struct dup_mock_in *)u;
  m->reads++;
  if (dst && nf > 0) memset(dst, 0, (size_t)nf * sizeof(float));
  return m->ret_val;
}
static int32_t dup_mock_xrun(void *u, void *st) { (void)st; return ((struct dup_mock_in *)u)->xruns; }
static int32_t dup_ca_pull(void *u, uint32_t nf, const struct adsp_ca_timestamp *ts, float *const *ch, uint32_t nc) {
  (void)u; (void)ts;
  for (uint32_t c = 0u; c < nc; c++) memset(ch[c], 0, (size_t)nf * sizeof(float));
  return ADSP_CA_OK;
}

static void test_duplex_hardening_regressions(void) {
  struct adsp_kernel_vtable dvt = {
    dup_spy_abi, dup_spy_hash, dup_spy_sbytes, dup_spy_salign, dup_spy_mframes, dup_spy_cin, dup_spy_cout,
    dup_spy_lat, dup_spy_rcap, dup_spy_init, dup_spy_ps, dup_spy_ts, dup_spy_bs, dup_spy_pf, dup_spy_pos,
    dup_spy_rp, dup_spy_proc, dup_spy_proci
  };
  struct dup_spy_slab slab;
  memset(&slab, 0, sizeof(slab));

  struct adsp_spsc_fifo cap, far, snd, bad_f;
  float b1[512], b2[512], b3[512];
  adsp_fifo_init(&cap, b1, 512u, 1u);
  adsp_fifo_init(&far, b2, 512u, 1u);
  adsp_fifo_init(&snd, b3, 512u, 1u);
  memset(&bad_f, 0, sizeof(bad_f));
  bad_f.chans = 1u;

  struct dup_mock_in mi = { 0, 0, 0 };
  struct adsp_aa_input_ops ops = { &mi, dup_mock_read, dup_mock_xrun, NULL };
  struct adsp_aa_duplex_ctx aa_ctx;
  struct adsp_aa_duplex_account acct;
  memset(&acct, 0, sizeof(acct));

  /* 1. Init validation: sample_rate == 0, aliased FIFOs, invalid FIFO struct, inverted watermarks must fail. */
  CHECK(adsp_aa_duplex_ctx_init(&aa_ctx, &dvt, &slab, 0u, 64u, 1u, 1u, 1u, 1u, NULL, &ops, 128u, 0u, 0u,
                                &cap, &far, &snd, NULL, &acct) == -1,
        "AA duplex rejects sample_rate == 0");
  CHECK(adsp_aa_duplex_ctx_init(&aa_ctx, &dvt, &slab, 48000u, 64u, 1u, 1u, 1u, 1u, NULL, &ops, 128u, 0u, 0u,
                                &cap, &cap, &snd, NULL, &acct) == -1,
        "AA duplex rejects aliased FIFOs");
  CHECK(adsp_aa_duplex_ctx_init(&aa_ctx, &dvt, &slab, 48000u, 64u, 1u, 1u, 1u, 1u, NULL, &ops, 128u, 0u, 0u,
                                &bad_f, &far, &snd, NULL, &acct) == -1,
        "AA duplex rejects uninitialized FIFO");
  CHECK(adsp_aa_duplex_ctx_init(&aa_ctx, &dvt, &slab, 48000u, 64u, 1u, 1u, 1u, 1u, NULL, &ops, 128u, 200u, 100u,
                                &cap, &far, &snd, NULL, &acct) == -1,
        "AA duplex rejects fifo_low_water > fifo_high_water");

  /* 2. AAudio over-returning read_nonblocking (r = 256 > to_read = 64 = h_max): no heap over-read, marks gap. */
  CHECK(adsp_aa_duplex_ctx_init(&aa_ctx, &dvt, &slab, 48000u, 64u, 1u, 1u, 1u, 1u, NULL, &ops, 128u, 0u, 0u,
                                &cap, &far, &snd, NULL, &acct) == 0,
        "AA duplex init succeeds for over-read regression");
  adsp_gate_open(&aa_ctx.gate);
  mi.ret_val = 256;
  float out_aa[64];
  memset(out_aa, 0, sizeof(out_aa));
  CHECK(adsp_aa_duplex_data_callback(&aa_ctx, out_aa, 64) == ADSP_AA_CONTINUE &&
        adsp_fifo_avail_read(&cap) == 0u && slab.last_val0 == 0.0f,
        "AA duplex clamps r > to_read without heap over-read and marks gap on frame 0");

  /* 3. AAudio drain_on_xrun with got = 200 > remaining = 128: no uint32 underflow, bounded to input_capacity. */
  memset(&acct, 0, sizeof(acct));
  mi.reads = 0;
  mi.xruns = 1;
  mi.ret_val = 200;
  float fill[512];
  memset(fill, 0, sizeof(fill));
  adsp_fifo_push(&cap, fill, 511u);
  CHECK(adsp_aa_duplex_data_callback(&aa_ctx, out_aa, 64) == ADSP_AA_CONTINUE &&
        mi.reads == 3 && acct.discarded_resync_frames == 640u,
        "AA duplex drain_on_xrun clamps got <= ask and never underflows remaining");
  adsp_aa_duplex_ctx_destroy(&aa_ctx);

  /* 4. CoreAudio duplex init validation + non-finite (NaN/+Inf/-Inf) timestamp handling. */
  struct adsp_ca_duplex_ctx ca_ctx;
  struct adsp_ca_duplex_stats dstats;
  memset(&dstats, 0, sizeof(dstats));
  CHECK(adsp_ca_duplex_ctx_init(&ca_ctx, &dvt, &slab, 0u, 64u, 1u, 1u, 1u, 1u, dup_ca_pull, NULL,
                                &far, &snd, NULL, &dstats) == -1,
        "CA duplex rejects sample_rate == 0");
  CHECK(adsp_ca_duplex_ctx_init(&ca_ctx, &dvt, &slab, 48000u, 64u, 1u, 1u, 1u, 1u, dup_ca_pull, NULL,
                                &far, &far, NULL, &dstats) == -1,
        "CA duplex rejects aliased FIFOs");
  CHECK(adsp_ca_duplex_ctx_init(&ca_ctx, &dvt, &slab, 48000u, 64u, 1u, 1u, 1u, 1u, dup_ca_pull, NULL,
                                &bad_f, &snd, NULL, &dstats) == -1,
        "CA duplex rejects uninitialized FIFO");
  CHECK(adsp_ca_duplex_ctx_init(&ca_ctx, &dvt, &slab, 48000u, 64u, 1u, 1u, 1u, 1u, dup_ca_pull, NULL,
                                &far, &snd, NULL, &dstats) == 0,
        "CA duplex init succeeds for non-finite timestamp regression");
  adsp_gate_open(&ca_ctx.gate);
  float out_ca[64];
  memset(out_ca, 0, sizeof(out_ca));
  struct adsp_ca_buffer bufs[1] = {{ 1u, (uint32_t)sizeof(out_ca), out_ca }};
  struct adsp_ca_buffer_list bl = { 1u, bufs };
  uint32_t flags = 0u;
  struct adsp_ca_timestamp ts_nan = { (double)NAN, ADSP_CA_TS_SAMPLE_TIME_VALID };
  struct adsp_ca_timestamp ts_inf = { (double)INFINITY, ADSP_CA_TS_SAMPLE_TIME_VALID };
  struct adsp_ca_timestamp ts_ninf = { -(double)INFINITY, ADSP_CA_TS_SAMPLE_TIME_VALID };
  struct adsp_ca_timestamp ts_ok = { 1000.0, ADSP_CA_TS_SAMPLE_TIME_VALID };
  CHECK(adsp_ca_duplex_render_callback(&ca_ctx, &flags, &ts_nan, 64u, &bl) == ADSP_CA_OK &&
        ca_ctx.ts_baseline_valid == 0u,
        "CA duplex ignores NaN timestamp without poisoning baseline");
  CHECK(adsp_ca_duplex_render_callback(&ca_ctx, &flags, &ts_inf, 64u, &bl) == ADSP_CA_OK &&
        ca_ctx.ts_baseline_valid == 0u &&
        adsp_ca_duplex_render_callback(&ca_ctx, &flags, &ts_ninf, 64u, &bl) == ADSP_CA_OK &&
        ca_ctx.ts_baseline_valid == 0u,
        "CA duplex ignores +/-Inf timestamps without setting baseline");
  CHECK(adsp_ca_duplex_render_callback(&ca_ctx, &flags, &ts_ok, 64u, &bl) == ADSP_CA_OK &&
        ca_ctx.ts_baseline_valid == 1u && dstats.ts_discontinuities == 0u && ca_ctx.last_frame0_valid == 1u,
        "CA duplex establishes clean baseline on next finite timestamp after NaN/Inf");
  adsp_ca_duplex_ctx_destroy(&ca_ctx);
}

/* One malformed FIFO per fifo_struct_valid term (each passes every other term), each alias pair, the watermark
 * boundaries, and the over-read gap mark on a callback that does not already carry the gate-open GAP. */
static int dup_aa_init3(struct adsp_aa_duplex_ctx *c, const struct adsp_kernel_vtable *vt, void *slab,
                        const struct adsp_aa_input_ops *ops, uint32_t lw, uint32_t hw, struct adsp_spsc_fifo *cf,
                        struct adsp_spsc_fifo *ff, struct adsp_spsc_fifo *sf) {
  return adsp_aa_duplex_ctx_init(c, vt, slab, 48000u, 64u, 1u, 1u, 1u, 1u, NULL, ops, 128u, lw, hw, cf, ff, sf, NULL, NULL);
}

static void test_duplex_hardening_pins(void) {
  struct adsp_kernel_vtable dvt = {
    dup_spy_abi, dup_spy_hash, dup_spy_sbytes, dup_spy_salign, dup_spy_mframes, dup_spy_cin, dup_spy_cout,
    dup_spy_lat, dup_spy_rcap, dup_spy_init, dup_spy_ps, dup_spy_ts, dup_spy_bs, dup_spy_pf, dup_spy_pos,
    dup_spy_rp, dup_spy_proc, dup_spy_proci
  };
  struct dup_spy_slab slab;
  memset(&slab, 0, sizeof(slab));
  static float b1[512], b2[512], b3[512], bx[1024];
  struct adsp_spsc_fifo cap, far, snd, bad[9];
  adsp_fifo_init(&cap, b1, 512u, 1u);
  adsp_fifo_init(&far, b2, 512u, 1u);
  adsp_fifo_init(&snd, b3, 512u, 1u);
  for (int i = 0; i < 9; i++) adsp_fifo_init(&bad[i], bx, 512u, 1u);
  bad[0].buf = NULL;                              /* only !buf rejects */
  bad[1].cap_frames = 1u; bad[1].mask = 0u;       /* only cap_frames < 2 rejects */
  bad[2].cap_frames = 0u; bad[2].mask = ~0u;      /* only cap_frames < 2 rejects (0 passes pow2 and mask) */
  bad[3].cap_frames = 6u; bad[3].mask = 5u;       /* only the power-of-two term rejects */
  bad[4].mask = 1023u;                            /* only mask == cap_frames - 1 rejects */
  bad[5].chans = 2u;                              /* only the channel match rejects */
  bad[6].wr_idx = 1000u;                          /* only wr_idx - rd_idx <= cap_frames rejects */
  bad[7].rd_idx = 10u; bad[7].wr_idx = 5u;        /* only wrap-under wr_idx - rd_idx <= cap_frames rejects */
  bad[8].wr_idx = 513u;                           /* only used == cap_frames + 1 (one past a full ring) rejects */
  struct dup_mock_in mi = { 64, 0, 0 };
  struct adsp_aa_input_ops ops = { &mi, dup_mock_read, dup_mock_xrun, NULL };
  struct adsp_aa_duplex_ctx aa;
  struct adsp_ca_duplex_ctx ca;
  int rej = 0;
  for (int i = 0; i < 9; i++) {
    rej += dup_aa_init3(&aa, &dvt, &slab, &ops, 0u, 0u, &bad[i], &far, &snd) == -1;
    rej += dup_aa_init3(&aa, &dvt, &slab, &ops, 0u, 0u, &cap, &bad[i], &snd) == -1;
    rej += dup_aa_init3(&aa, &dvt, &slab, &ops, 0u, 0u, &cap, &far, &bad[i]) == -1;
    rej += adsp_ca_duplex_ctx_init(&ca, &dvt, &slab, 48000u, 64u, 1u, 1u, 1u, 1u, dup_ca_pull, NULL, &bad[i], &snd, NULL, NULL) == -1;
    rej += adsp_ca_duplex_ctx_init(&ca, &dvt, &slab, 48000u, 64u, 1u, 1u, 1u, 1u, dup_ca_pull, NULL, &far, &bad[i], NULL, NULL) == -1;
  }
  CHECK(rej == 45, "AA and CA duplex reject each malformed FIFO term (incl. inconsistent ring indices) in every FIFO slot");
  struct adsp_spsc_fifo full_f, wrap_f;
  adsp_fifo_init(&full_f, bx, 512u, 1u);
  full_f.wr_idx = 512u;
  adsp_fifo_init(&wrap_f, bx, 512u, 1u);
  wrap_f.rd_idx = 0xfffffffeu;
  wrap_f.wr_idx = 2u;
  int ok_full = dup_aa_init3(&aa, &dvt, &slab, &ops, 0u, 0u, &full_f, &far, &snd) == 0;
  if (ok_full) adsp_aa_duplex_ctx_destroy(&aa);
  int ok_wrap = adsp_ca_duplex_ctx_init(&ca, &dvt, &slab, 48000u, 64u, 1u, 1u, 1u, 1u, dup_ca_pull, NULL, &wrap_f, &snd, NULL, NULL) == 0;
  if (ok_wrap) adsp_ca_duplex_ctx_destroy(&ca);
  int ok_full_ca = adsp_ca_duplex_ctx_init(&ca, &dvt, &slab, 48000u, 64u, 1u, 1u, 1u, 1u, dup_ca_pull, NULL, &full_f, &snd, NULL, NULL) == 0;
  if (ok_full_ca) adsp_ca_duplex_ctx_destroy(&ca);
  int ok_wrap_aa = dup_aa_init3(&aa, &dvt, &slab, &ops, 0u, 0u, &wrap_f, &far, &snd) == 0;
  if (ok_wrap_aa) adsp_aa_duplex_ctx_destroy(&aa);
  CHECK(ok_full && ok_wrap && ok_full_ca && ok_wrap_aa,
        "AA and CA duplex each accept full-ring (used == cap) and u32-wrapped valid FIFO indices");
  CHECK(dup_aa_init3(&aa, &dvt, &slab, &ops, 0u, 0u, &cap, &far, &cap) == -1 &&
        dup_aa_init3(&aa, &dvt, &slab, &ops, 0u, 0u, &cap, &far, &far) == -1,
        "AA duplex rejects cap == send and far == send aliasing");
  int ok_eq = dup_aa_init3(&aa, &dvt, &slab, &ops, 100u, 100u, &cap, &far, &snd) == 0;
  if (ok_eq) adsp_aa_duplex_ctx_destroy(&aa);
  int ok_lo = dup_aa_init3(&aa, &dvt, &slab, &ops, 100u, 0u, &cap, &far, &snd) == 0;
  if (ok_lo) adsp_aa_duplex_ctx_destroy(&aa);
  CHECK(ok_eq && ok_lo, "AA duplex accepts fifo_low_water == fifo_high_water and a low water with high water 0 (off)");
  /* Gap mark: callback 1 consumes the gate-open GAP with a conforming read; callback 2's read over-returns. */
  CHECK(dup_aa_init3(&aa, &dvt, &slab, &ops, 0u, 0u, &cap, &far, &snd) == 0, "AA duplex init for the gap-mark pin");
  adsp_gate_open(&aa.gate);
  float out[64];
  memset(out, 0, sizeof(out));
  int r1 = adsp_aa_duplex_data_callback(&aa, out, 64) == ADSP_AA_CONTINUE && slab.last_val0 == 0.0f;
  int r2 = adsp_aa_duplex_data_callback(&aa, out, 64) == ADSP_AA_CONTINUE && slab.last_val0 == 1.0f;
  mi.ret_val = 256;
  int r3 = adsp_aa_duplex_data_callback(&aa, out, 64) == ADSP_AA_CONTINUE && slab.last_val0 == 0.0f &&
           adsp_fifo_avail_read(&cap) == 0u;
  CHECK(r1 && r2 && r3, "AA duplex over-returning read marks a gap even when the gate carries no GAP");
  adsp_aa_duplex_ctx_destroy(&aa);
}

/* ---- Test 12: Lock-free dual-slot pre-initialized hot-swap rack (adsp_swap_rack) ---- */

static int32_t swap_wrap_process_kA(void *slab, const float *const *in, float *const *out, uint32_t frames) {
  int32_t rc = adsp_w1_gain_mix_process(slab, in, out, frames);
  if (rc == ADSP_OK && out) {
    for (uint32_t f = 0u; f < frames; f++) {
      out[0][f] = 1.0f;
      out[1][f] = -1.0f;
    }
  }
  return rc;
}

static int32_t swap_wrap_process_kB(void *slab, const float *const *in, float *const *out, uint32_t frames) {
  int32_t rc = adsp_w1_gain_mix_process(slab, in, out, frames);
  if (rc == ADSP_OK && out) {
    for (uint32_t f = 0u; f < frames; f++) {
      out[0][f] = 3.0f;
      out[1][f] = 5.0f;
    }
  }
  return rc;
}

static uint32_t swap_alt_ch1(void) { return 1u; }
static uint32_t swap_alt_mf32(void) { return 32u; }

static int swap_cmp_u64(const void *a, const void *b) {
  uint64_t va = *(const uint64_t *)a;
  uint64_t vb = *(const uint64_t *)b;
  return (va < vb) ? -1 : (va > vb ? 1 : 0);
}

static void test_swap_rack_functional_and_xfade(void) {
  struct adsp_kernel_vtable vt_a = ADSP_KERNEL_VTABLE(adsp_w1_gain_mix);
  struct adsp_kernel_vtable vt_b = vt_a;
  vt_a.process = swap_wrap_process_kA;
  vt_b.process = swap_wrap_process_kB;

  struct adsp_swap_rack rack;
  CHECK(adsp_swap_rack_init(&rack, &vt_a, 48000u, 128u) == ADSP_OK, "swap_rack_init slot 0 (kA)");
  CHECK(adsp_swap_rack_active_idx(&rack) == 0u, "initial active_idx == 0");
  CHECK(adsp_swap_rack_state(&rack) == ADSP_SWAP_IDLE, "initial swap_state == IDLE");

  float in0[128], in1[128], out0[128], out1[128];
  for (uint32_t i = 0u; i < 128u; i++) { in0[i] = 0.25f; in1[i] = -0.25f; out0[i] = 0.0f; out1[i] = 0.0f; }
  const float *ins[4] = { in0, in1, in0, in1 };
  float *outs[2] = { out0, out1 };

  /* Baseline process on kA. */
  CHECK(adsp_swap_rack_process(&rack, ins, outs, 32u) == ADSP_OK, "baseline process kA");
  CHECK(fabsf(out0[0] - 1.0f) < 1e-6f && fabsf(out1[31] - (-1.0f)) < 1e-6f, "kA output matches");

  /* Push event safely through producer gate. */
  struct adsp_event ev;
  memset(&ev, 0, sizeof(ev));
  ev.kind = ADSP_EV_PARAM;
  ev.flags = ADSP_EV_FLAG_SINGLE;
  ev.target = 0u;
  ev.when = 0u;
  ev.value = 0.75;
  CHECK(adsp_swap_rack_push_events(&rack, &ev, 1u) == ADSP_OK, "push_events on active slot");

  /* Stage kB with prepare + prepare_param + commit(xfade=64) across 3 chunks: 24 + 24 + 32 = 80 frames. */
  CHECK(adsp_swap_rack_prepare(&rack, &vt_b, 48000u) == ADSP_OK, "prepare kB into standby slot");
  CHECK(adsp_swap_rack_prepare_param(&rack, 0u, 0.5) == ADSP_OK, "prepare_param on standby slot");
  CHECK(adsp_swap_rack_commit(&rack, 64u) == ADSP_OK, "commit xfade=64");
  CHECK(adsp_swap_rack_state(&rack) == ADSP_SWAP_PENDING, "state is PENDING after commit");

  float seq0[80], seq1[80];
  CHECK(adsp_swap_rack_process(&rack, ins, outs, 24u) == ADSP_OK, "xfade chunk 1 (24)");
  CHECK(adsp_swap_rack_state(&rack) == ADSP_SWAP_CROSSFADING, "state is CROSSFADING mid-xfade");
  memcpy(seq0, out0, 24u * sizeof(float));
  memcpy(seq1, out1, 24u * sizeof(float));

  CHECK(adsp_swap_rack_process(&rack, ins, outs, 24u) == ADSP_OK, "xfade chunk 2 (24)");
  CHECK(adsp_swap_rack_state(&rack) == ADSP_SWAP_CROSSFADING, "state still CROSSFADING at 48/64");
  memcpy(seq0 + 24u, out0, 24u * sizeof(float));
  memcpy(seq1 + 24u, out1, 24u * sizeof(float));

  CHECK(adsp_swap_rack_process(&rack, ins, outs, 32u) == ADSP_OK, "xfade chunk 3 (32 -> finishes at 64)");
  CHECK(adsp_swap_rack_state(&rack) == ADSP_SWAP_DONE, "state is DONE after xfade completes");
  CHECK(adsp_swap_rack_active_idx(&rack) == 1u, "active_idx flipped to 1");
  memcpy(seq0 + 48u, out0, 32u * sizeof(float));
  memcpy(seq1 + 48u, out1, 32u * sizeof(float));

  /* Verify strict monotonic continuity across all 64 crossfade samples, bounded step (no click), no NaN,
   * and exact kB values from sample 64..79. */
  int mono_ok = 1;
  int finite_ok = 1;
  float prev0 = 1.0f, prev1 = -1.0f;
  float max_step0 = 0.0f;
  for (uint32_t i = 0u; i < 64u; i++) {
    if (!isfinite(seq0[i]) || !isfinite(seq1[i])) finite_ok = 0;
    if (!(seq0[i] > prev0 && seq0[i] < 3.0f)) mono_ok = 0;
    if (!(seq1[i] > prev1 && seq1[i] < 5.0f)) mono_ok = 0;
    float d0 = seq0[i] - prev0;
    if (d0 > max_step0) max_step0 = d0;
    prev0 = seq0[i];
    prev1 = seq1[i];
  }
  int tail_ok = 1;
  for (uint32_t i = 64u; i < 80u; i++) {
    if (fabsf(seq0[i] - 3.0f) > 1e-6f || fabsf(seq1[i] - 5.0f) > 1e-6f) tail_ok = 0;
  }
  CHECK(finite_ok && mono_ok && max_step0 < 0.1f && tail_ok,
        "64-sample crossfade is finite, strictly monotonic, click-free, and exact post-fade");
  CHECK(__atomic_load_n(&rack.swaps_completed, __ATOMIC_RELAXED) == 1u &&
        __atomic_load_n(&rack.xfade_samples_rendered, __ATOMIC_RELAXED) == 64u,
        "telemetry recorded 1 swap and 64 xfade samples");

  /* Reclaim DONE -> IDLE and verify instant flip (xfade=0) back to warm slot 0 (kA). */
  CHECK(adsp_swap_rack_poll_reclaim(&rack) == 1, "poll_reclaim DONE -> IDLE returns 1");
  CHECK(adsp_swap_rack_state(&rack) == ADSP_SWAP_IDLE, "state is IDLE after reclaim");
  CHECK(adsp_swap_rack_poll_reclaim(&rack) == 0, "second poll_reclaim returns 0");

  CHECK(adsp_swap_rack_commit_warm(&rack, 0u) == ADSP_OK, "commit_warm xfade=0 back to kA");
  CHECK(adsp_swap_rack_process(&rack, ins, outs, 16u) == ADSP_OK, "instant flip process");
  CHECK(adsp_swap_rack_state(&rack) == ADSP_SWAP_DONE && adsp_swap_rack_active_idx(&rack) == 0u,
        "instant flip immediately completes to slot 0");
  CHECK(fabsf(out0[0] - 1.0f) < 1e-6f && fabsf(out1[15] - (-1.0f)) < 1e-6f, "instant flip output is kA");
  CHECK(__atomic_load_n(&rack.xfade_samples_rendered, __ATOMIC_RELAXED) == 64u,
        "instant flip adds 0 xfade samples");

  /* Free standby and verify warm commit is rejected until re-prepared. */
  CHECK(adsp_swap_rack_free_standby(&rack) == ADSP_OK, "free_standby auto-reclaims and frees slot 1");
  CHECK(adsp_swap_rack_commit_warm(&rack, 0u) == ADSP_ERR_ARG, "commit_warm rejected after free_standby");
  CHECK(adsp_swap_rack_prepare(&rack, &vt_b, 48000u) == ADSP_OK, "re-prepare after free_standby succeeds");

  CHECK(adsp_swap_rack_destroy(&rack) == ADSP_OK, "destroy functional rack returns ADSP_OK");
}

static int32_t swap_wrap_process_fail(void *slab, const float *const *in, float *const *out, uint32_t frames) {
  (void)slab; (void)in; (void)out; (void)frames;
  return ADSP_ERR_UNSTABLE;
}

static int32_t swap_wrap_init_err(void *slab, uint32_t sample_rate) {
  (void)slab; (void)sample_rate;
  return ADSP_ERR_UNSTABLE;
}

static int32_t swap_wrap_inplace_1x(void *slab, const float *const *in, float *const *out, uint32_t frames) {
  (void)slab;
  for (uint32_t f = 0u; f < frames; f++) {
    float x0 = in[0][f], x1 = in[1][f];
    out[0][f] = 1.0f * x0;
    out[1][f] = 1.0f * x1;
  }
  return ADSP_OK;
}

static int32_t swap_wrap_inplace_3x(void *slab, const float *const *in, float *const *out, uint32_t frames) {
  (void)slab;
  for (uint32_t f = 0u; f < frames; f++) {
    float x0 = in[0][f], x1 = in[1][f];
    out[0][f] = 3.0f * x0;
    out[1][f] = 3.0f * x1;
  }
  return ADSP_OK;
}

static uint32_t g_fanout_a_hits = 0u;
static uint32_t g_fanout_b_hits = 0u;

static int32_t swap_wrap_push_a(void *slab, const struct adsp_event *evs, uint32_t n) {
  g_fanout_a_hits += n;
  return adsp_w1_gain_mix_ring_push_n(slab, evs, n);
}

static int32_t swap_wrap_push_b(void *slab, const struct adsp_event *evs, uint32_t n) {
  g_fanout_b_hits += n;
  return adsp_w1_gain_mix_ring_push_n(slab, evs, n);
}

static void test_swap_rack_audit_regressions(void) {
  struct adsp_kernel_vtable vt_base = ADSP_KERNEL_VTABLE(adsp_w1_gain_mix);
  struct adsp_kernel_vtable vt_a = vt_base;
  struct adsp_kernel_vtable vt_b = vt_base;
  struct adsp_kernel_vtable vt_fail = vt_base;
  struct adsp_kernel_vtable vt_bad_init = vt_base;
  vt_a.process = swap_wrap_process_kA;
  vt_b.process = swap_wrap_process_kB;
  vt_fail.process = swap_wrap_process_fail;
  vt_bad_init.init = swap_wrap_init_err;

  struct adsp_swap_rack rack;
  CHECK(adsp_swap_rack_destroy(NULL) == ADSP_ERR_ARG, "destroy(NULL) returns ADSP_ERR_ARG");
  CHECK(adsp_swap_rack_init(&rack, &vt_a, 48000u, 64u) == ADSP_OK, "audit reg rack init");
  CHECK(adsp_swap_rack_active_latency(&rack) == vt_a.latency_frames(), "active_latency matches active vtable");

  /* M4: mismatched sample rate rejected with ADSP_ERR_RATE; L4: init error propagated verbatim. */
  CHECK(adsp_swap_rack_prepare(&rack, &vt_b, 44100u) == ADSP_ERR_RATE, "prepare rejects mismatched sample_rate with ADSP_ERR_RATE");
  CHECK(adsp_swap_rack_prepare(&rack, &vt_bad_init, 48000u) == ADSP_ERR_UNSTABLE, "L4: prepare propagates init error code");

  /* L1: oversized xfade_frames rejected fail-closed; H2: abort() cancels PENDING cleanly. */
  CHECK(adsp_swap_rack_prepare(&rack, &vt_b, 48000u) == ADSP_OK, "prepare kB for L1/abort");
  CHECK(adsp_swap_rack_commit(&rack, 48000u * 10u + 1u) == ADSP_ERR_ARG, "L1: commit rejects xfade > 10s");
  CHECK(adsp_swap_rack_commit(&rack, UINT32_MAX) == ADSP_ERR_ARG, "L1: commit rejects UINT32_MAX xfade");
  CHECK(adsp_swap_rack_abort(&rack) == ADSP_ERR_FULL, "abort rejected when IDLE");
  CHECK(adsp_swap_rack_commit(&rack, 48000u * 10u) == ADSP_OK, "L1: commit accepts exact 10s ceiling");
  CHECK(adsp_swap_rack_abort(&rack) == ADSP_OK, "H2: abort transitions PENDING -> IDLE");
  CHECK(adsp_swap_rack_state(&rack) == ADSP_SWAP_IDLE, "state is IDLE after abort");
  CHECK(adsp_swap_rack_commit_warm(&rack, 48000u * 10u + 1u) == ADSP_ERR_ARG, "L1: commit_warm rejects xfade > 10s");

  float in0[64], in1[64], out0[64], out1[64];
  for (uint32_t i = 0u; i < 64u; i++) { in0[i] = 0.5f; in1[i] = -0.5f; }
  const float *ins[4] = { in0, in1, in0, in1 };
  float *outs[2] = { out0, out1 };

  /* H2a: failing NEW kernel during crossfade keeps OLD output, stays on slot 0, transitions to DONE! */
  CHECK(adsp_swap_rack_prepare(&rack, &vt_fail, 48000u) == ADSP_OK, "prepare failing new kernel");
  CHECK(adsp_swap_rack_commit(&rack, 32u) == ADSP_OK, "commit failing new kernel");
  CHECK(adsp_swap_rack_process(&rack, ins, outs, 16u) == ADSP_OK, "H2a: process succeeds with old kernel audio");
  CHECK(fabsf(out0[0] - 1.0f) < 1e-6f && fabsf(out1[15] - (-1.0f)) < 1e-6f, "H2a: output is valid old kernel audio");
  CHECK(adsp_swap_rack_active_idx(&rack) == 0u, "H2a: active_idx rolled back to 0");
  CHECK(adsp_swap_rack_state(&rack) == ADSP_SWAP_DONE, "H2a: state transitioned cleanly to DONE (not stuck)");
  CHECK(__atomic_load_n(&rack.swap_errors, __ATOMIC_RELAXED) == 1u, "H2a: swap_errors == 1");
  CHECK(adsp_swap_rack_poll_reclaim(&rack) == 1, "H2a: control thread reclaims cleanly");

  /* H2b: failing OLD kernel during crossfade promotes NEW output, flips active_idx, transitions to DONE! */
  CHECK(adsp_swap_rack_destroy(&rack) == ADSP_OK, "destroy before H2b");
  CHECK(adsp_swap_rack_init(&rack, &vt_fail, 48000u, 64u) == ADSP_OK, "init rack with failing old kernel");
  CHECK(adsp_swap_rack_prepare(&rack, &vt_b, 48000u) == ADSP_OK, "prepare healthy new kernel");
  CHECK(adsp_swap_rack_commit(&rack, 32u) == ADSP_OK, "commit healthy new kernel");
  CHECK(adsp_swap_rack_process(&rack, ins, outs, 16u) == ADSP_OK, "H2b: process succeeds with new kernel audio");
  CHECK(fabsf(out0[0] - 3.0f) < 1e-6f && fabsf(out1[15] - 5.0f) < 1e-6f, "H2b: output is valid new kernel audio");
  CHECK(adsp_swap_rack_active_idx(&rack) == 1u, "H2b: active_idx promoted to 1");
  CHECK(adsp_swap_rack_state(&rack) == ADSP_SWAP_DONE, "H2b: state transitioned cleanly to DONE");
  CHECK(__atomic_load_n(&rack.swap_errors, __ATOMIC_RELAXED) == 1u, "H2b: swap_errors == 1");
  CHECK(adsp_swap_rack_destroy(&rack) == ADSP_OK, "destroy after H2b");

  /* M2: in-place buffer aliasing (ins[c] == outs[c]) during crossfade! */
  struct adsp_kernel_vtable vt_ip1 = vt_base;
  struct adsp_kernel_vtable vt_ip3 = vt_base;
  vt_ip1.process = swap_wrap_inplace_1x;
  vt_ip3.process = swap_wrap_inplace_3x;
  CHECK(adsp_swap_rack_init(&rack, &vt_ip1, 48000u, 64u) == ADSP_OK, "M2: init in-place rack");
  CHECK(adsp_swap_rack_prepare(&rack, &vt_ip3, 48000u) == ADSP_OK, "M2: prepare 3x in-place kernel");
  CHECK(adsp_swap_rack_commit(&rack, 16u) == ADSP_OK, "M2: commit xfade=16");
  float ip0[32], ip1[32];
  for (uint32_t i = 0u; i < 32u; i++) { ip0[i] = 2.0f; ip1[i] = -2.0f; }
  const float *ip_ins[4] = { ip0, ip1, ip0, ip1 };
  float *ip_outs[2] = { ip0, ip1 };
  CHECK(adsp_swap_rack_process(&rack, ip_ins, ip_outs, 32u) == ADSP_OK, "M2: in-place crossfade process");
  int ip_ok = 1;
  float inv_d = 1.0f / 17.0f;
  for (uint32_t f = 0u; f < 16u; f++) {
    float t = (float)(f + 1u) * inv_d;
    float wn = t * t * (3.0f - 2.0f * t);
    float exp0 = ((1.0f - wn) * 1.0f + wn * 3.0f) * 2.0f;
    float exp1 = ((1.0f - wn) * 1.0f + wn * 3.0f) * (-2.0f);
    if (fabsf(ip0[f] - exp0) > 1e-5f || fabsf(ip1[f] - exp1) > 1e-5f) ip_ok = 0;
  }
  for (uint32_t f = 16u; f < 32u; f++) {
    if (fabsf(ip0[f] - 6.0f) > 1e-5f || fabsf(ip1[f] - (-6.0f)) > 1e-5f) ip_ok = 0;
  }
  CHECK(ip_ok, "M2: in-place ins==outs crossfade matches exact smoothstep blend without corruption");
  CHECK(adsp_swap_rack_destroy(&rack) == ADSP_OK, "destroy after M2");

  /* M1: event fan-out to BOTH slots during PENDING and CROSSFADING! */
  struct adsp_kernel_vtable vt_fa = vt_a;
  struct adsp_kernel_vtable vt_fb = vt_b;
  vt_fa.ring_push_n = swap_wrap_push_a;
  vt_fb.ring_push_n = swap_wrap_push_b;
  g_fanout_a_hits = 0u;
  g_fanout_b_hits = 0u;
  CHECK(adsp_swap_rack_init(&rack, &vt_fa, 48000u, 64u) == ADSP_OK, "M1: init fan-out rack");
  CHECK(adsp_swap_rack_prepare(&rack, &vt_fb, 48000u) == ADSP_OK, "M1: prepare fan-out standby");
  struct adsp_event ev;
  memset(&ev, 0, sizeof(ev));
  ev.kind = ADSP_EV_PARAM; ev.flags = ADSP_EV_FLAG_SINGLE; ev.target = 0u; ev.when = 0u; ev.value = 0.5;
  CHECK(adsp_swap_rack_push_events(&rack, &ev, 1u) == ADSP_OK, "M1: push while IDLE");
  CHECK(g_fanout_a_hits == 1u && g_fanout_b_hits == 0u, "M1: IDLE pushes only to active slot");
  CHECK(adsp_swap_rack_commit(&rack, 32u) == ADSP_OK, "M1: commit PENDING");
  CHECK(adsp_swap_rack_push_events(&rack, &ev, 1u) == ADSP_OK, "M1: push while PENDING");
  CHECK(g_fanout_a_hits == 2u && g_fanout_b_hits == 1u, "M1: PENDING fans out to both slots");
  CHECK(adsp_swap_rack_process(&rack, ins, outs, 16u) == ADSP_OK, "M1: advance to CROSSFADING");
  CHECK(adsp_swap_rack_state(&rack) == ADSP_SWAP_CROSSFADING, "M1: state is CROSSFADING");
  CHECK(adsp_swap_rack_push_events(&rack, &ev, 1u) == ADSP_OK, "M1: push while CROSSFADING");
  CHECK(g_fanout_a_hits == 3u && g_fanout_b_hits == 2u, "M1: CROSSFADING fans out to both slots");
  CHECK(adsp_swap_rack_destroy(&rack) == ADSP_OK, "destroy after M1");
}

static void test_swap_rack_negative_controls(void) {
  struct adsp_kernel_vtable vt = ADSP_KERNEL_VTABLE(adsp_w1_gain_mix);
  struct adsp_kernel_vtable vt_bad_mf = vt;
  vt_bad_mf.max_frames = zero_max_frames;
  struct adsp_kernel_vtable vt_small_mf = vt;
  vt_small_mf.max_frames = swap_alt_mf32;
  struct adsp_kernel_vtable vt_bad_cin = vt;
  vt_bad_cin.channels_in = swap_alt_ch1;
  struct adsp_kernel_vtable vt_bad_cout = vt;
  vt_bad_cout.channels_out = swap_alt_ch1;

  struct adsp_swap_rack rack;
  CHECK(adsp_swap_rack_init(NULL, &vt, 48000u, 64u) == ADSP_ERR_ARG, "init rejects NULL rack");
  CHECK(adsp_swap_rack_init(&rack, NULL, 48000u, 64u) == ADSP_ERR_ARG, "init rejects NULL vtable");
  CHECK(adsp_swap_rack_init(&rack, &vt_bad_mf, 48000u, 64u) == ADSP_ERR_ARG, "init rejects invalid vtable");
  CHECK(adsp_swap_rack_init(&rack, &vt, 0u, 64u) == ADSP_ERR_ARG, "init rejects 0 sample_rate");
  CHECK(adsp_swap_rack_init(&rack, &vt_small_mf, 48000u, 64u) == ADSP_ERR_ARG, "init rejects max_frames > kernel max");

  CHECK(adsp_swap_rack_init(&rack, &vt, 48000u, 64u) == ADSP_OK, "init valid rack for negative controls");
  CHECK(adsp_swap_rack_commit(&rack, 0u) == ADSP_ERR_ARG, "commit without prepare rejected");
  CHECK(adsp_swap_rack_commit_warm(&rack, 0u) == ADSP_ERR_ARG, "commit_warm on uninit standby rejected");
  CHECK(adsp_swap_rack_prepare_param(&rack, 0u, 1.0) == ADSP_ERR_ARG, "prepare_param without prepare rejected");
  CHECK(adsp_swap_rack_prepare(&rack, NULL, 48000u) == ADSP_ERR_ARG, "prepare rejects NULL vtable");
  CHECK(adsp_swap_rack_prepare(&rack, &vt_bad_mf, 48000u) == ADSP_ERR_ARG, "prepare rejects invalid vtable");
  CHECK(adsp_swap_rack_prepare(&rack, &vt_bad_cin, 48000u) == ADSP_ERR_ARG, "prepare rejects ch_in mismatch");
  CHECK(adsp_swap_rack_prepare(&rack, &vt_bad_cout, 48000u) == ADSP_ERR_ARG, "prepare rejects ch_out mismatch");
  CHECK(adsp_swap_rack_prepare(&rack, &vt_small_mf, 48000u) == ADSP_ERR_ARG, "prepare rejects insufficient max_frames");

  /* In-flight PENDING and CROSSFADING must reject prepare/prepare_param/commit/free_standby. */
  CHECK(adsp_swap_rack_prepare(&rack, &vt, 48000u) == ADSP_OK, "prepare valid standby");
  CHECK(adsp_swap_rack_commit(&rack, 64u) == ADSP_OK, "commit enters PENDING");
  CHECK(adsp_swap_rack_prepare(&rack, &vt, 48000u) == ADSP_ERR_FULL, "prepare rejected during PENDING");
  CHECK(adsp_swap_rack_prepare_param(&rack, 0u, 1.0) == ADSP_ERR_FULL, "prepare_param rejected during PENDING");
  CHECK(adsp_swap_rack_commit(&rack, 0u) == ADSP_ERR_FULL, "double commit rejected during PENDING");
  CHECK(adsp_swap_rack_free_standby(&rack) == ADSP_ERR_FULL, "free_standby rejected during PENDING");

  float in0[64], out0[64], out1[64];
  memset(in0, 0, sizeof(in0));
  for (uint32_t i = 0u; i < 64u; i++) { out0[i] = 9.0f; out1[i] = -9.0f; }
  const float *ins[4] = { in0, in0, in0, in0 };
  float *outs[2] = { out0, out1 };
  CHECK(adsp_swap_rack_process(&rack, ins, outs, 32u) == ADSP_OK, "advance PENDING -> CROSSFADING");
  CHECK(adsp_swap_rack_prepare(&rack, &vt, 48000u) == ADSP_ERR_FULL, "prepare rejected during CROSSFADING");
  CHECK(adsp_swap_rack_free_standby(&rack) == ADSP_ERR_FULL, "free_standby rejected during CROSSFADING");

  /* Oversized frames and NULL ins must fail and zero-fill valid outs. */
  for (uint32_t i = 0u; i < 64u; i++) { out0[i] = 4.0f; out1[i] = 4.0f; }
  CHECK(adsp_swap_rack_process(&rack, NULL, outs, 32u) == ADSP_ERR_ARG, "process rejects NULL ins");
  CHECK(out0[0] == 0.0f && out1[31] == 0.0f, "process zero-fills outs on NULL ins");
  CHECK(adsp_swap_rack_process(&rack, ins, outs, 128u) == ADSP_ERR_ARG, "process rejects frames > max_frames");

  adsp_swap_rack_destroy(&rack);
}

static void test_swap_rack_warm_pingpong_bench(void) {
  struct adsp_kernel_vtable vt_a = ADSP_KERNEL_VTABLE(adsp_w1_gain_mix);
  struct adsp_kernel_vtable vt_b = vt_a;
  vt_a.process = swap_wrap_process_kA;
  vt_b.process = swap_wrap_process_kB;

  struct adsp_swap_rack rack;
  CHECK(adsp_swap_rack_init(&rack, &vt_a, 48000u, 64u) == ADSP_OK, "bench rack init");
  CHECK(adsp_swap_rack_prepare(&rack, &vt_b, 48000u) == ADSP_OK, "bench rack prepare kB");
  CHECK(adsp_swap_rack_commit(&rack, 0u) == ADSP_OK, "bench initial commit");

  float in0[64], out0[64], out1[64];
  memset(in0, 0, sizeof(in0));
  const float *ins[4] = { in0, in0, in0, in0 };
  float *outs[2] = { out0, out1 };
  CHECK(adsp_swap_rack_process(&rack, ins, outs, 16u) == ADSP_OK, "bench warm-up process");
  CHECK(adsp_swap_rack_poll_reclaim(&rack) == 1, "bench warm-up reclaim");

  enum { N_SWAPS = 1000 };
  uint64_t lat_ns[N_SWAPS];
  int toggle_ok = 1;
  for (int i = 0; i < N_SWAPS; i++) {
    uint64_t t0 = adsp_monotonic_ns();
    int rc = adsp_swap_rack_commit_warm(&rack, 0u);
    uint64_t t1 = adsp_monotonic_ns();
    lat_ns[i] = (t1 >= t0) ? (t1 - t0) : 0u;
    if (rc != ADSP_OK) toggle_ok = 0;
    if (adsp_swap_rack_process(&rack, ins, outs, 16u) != ADSP_OK) toggle_ok = 0;
    float expect0 = (i % 2 == 0) ? 1.0f : 3.0f;
    if (fabsf(out0[0] - expect0) > 1e-6f) toggle_ok = 0;
    if (adsp_swap_rack_poll_reclaim(&rack) != 1) toggle_ok = 0;
  }
  CHECK(toggle_ok, "1000x warm ping-pong toggles matched alternating kA/kB outputs");
  CHECK(__atomic_load_n(&rack.swaps_completed, __ATOMIC_RELAXED) == (uint64_t)(N_SWAPS + 1),
        "swaps_completed == 1001");

  qsort(lat_ns, (size_t)N_SWAPS, sizeof(uint64_t), swap_cmp_u64);
  uint64_t med_ns = lat_ns[N_SWAPS / 2];
  uint64_t p99_ns = lat_ns[(N_SWAPS * 99) / 100];
  printf("[BENCH] adsp_swap_rack_commit_warm (1000x): median=%llu ns (%.3f us) p99=%llu ns (%.3f us)\n",
         (unsigned long long)med_ns, (double)med_ns / 1000.0,
         (unsigned long long)p99_ns, (double)p99_ns / 1000.0);

#if !defined(__SANITIZE_ADDRESS__) && !defined(__SANITIZE_THREAD__)
#if defined(__has_feature)
#if !__has_feature(address_sanitizer) && !__has_feature(thread_sanitizer)
  CHECK(med_ns < 1000u, "adsp_swap_rack_commit_warm median latency strictly < 1.0 us (1000 ns)");
#endif
#else
  CHECK(med_ns < 1000u, "adsp_swap_rack_commit_warm median latency strictly < 1.0 us (1000 ns)");
#endif
#endif

  adsp_swap_rack_destroy(&rack);
}

struct swap_stress_ctx {
  struct adsp_swap_rack *rack;
  int stop;
  int rt_err;
};

static void *swap_stress_rt_thread(void *arg) {
  struct swap_stress_ctx *ctx = (struct swap_stress_ctx *)arg;
  float in0[64], in1[64], out0[64], out1[64];
  for (uint32_t i = 0u; i < 64u; i++) { in0[i] = 0.25f; in1[i] = -0.25f; }
  const float *ins[4] = { in0, in1, in0, in1 };
  float *outs[2] = { out0, out1 };

  while (!__atomic_load_n(&ctx->stop, __ATOMIC_ACQUIRE)) {
    int32_t rc = adsp_swap_rack_process(ctx->rack, ins, outs, 32u);
    if (rc != ADSP_OK || !isfinite(out0[0]) || !isfinite(out1[31])) {
      __atomic_store_n(&ctx->rt_err, 1, __ATOMIC_RELEASE);
    }
    cpu_spin_pause();
  }
  return NULL;
}

static void *swap_stress_prod_thread(void *arg) {
  struct swap_stress_ctx *ctx = (struct swap_stress_ctx *)arg;
  struct adsp_event ev;
  memset(&ev, 0, sizeof(ev));
  ev.kind = ADSP_EV_PARAM;
  ev.flags = ADSP_EV_FLAG_SINGLE;
  ev.target = 0u;
  ev.when = 0u;
  ev.value = 0.5;

  while (!__atomic_load_n(&ctx->stop, __ATOMIC_ACQUIRE)) {
    (void)adsp_swap_rack_push_events(ctx->rack, &ev, 1u);
    cpu_spin_pause();
  }
  return NULL;
}

static void test_swap_rack_tsan_stress(void) {
  struct adsp_kernel_vtable vt_a = ADSP_KERNEL_VTABLE(adsp_w1_gain_mix);
  struct adsp_kernel_vtable vt_b = vt_a;
  vt_a.process = swap_wrap_process_kA;
  vt_b.process = swap_wrap_process_kB;

  struct adsp_swap_rack rack;
  CHECK(adsp_swap_rack_init(&rack, &vt_a, 48000u, 64u) == ADSP_OK, "tsan stress rack init");

  struct swap_stress_ctx ctx = { &rack, 0, 0 };
  pthread_t rt_tid, prod_tid;
  CHECK(pthread_create(&rt_tid, NULL, swap_stress_rt_thread, &ctx) == 0, "spawn swap RT thread");
  CHECK(pthread_create(&prod_tid, NULL, swap_stress_prod_thread, &ctx) == 0, "spawn swap producer thread");

  const int total_cycles = 500;
  int ctrl_ok = 1;
  for (int i = 0; i < total_cycles; i++) {
    const struct adsp_kernel_vtable *next_vt = (i % 2 == 0) ? &vt_b : &vt_a;
    if (i < 100 || (i % 5 == 0)) {
      /* Full prepare + prepare_param + commit(xfade=48) cycle. */
      if (adsp_swap_rack_prepare(&rack, next_vt, 48000u) != ADSP_OK) { ctrl_ok = 0; break; }
      if (adsp_swap_rack_prepare_param(&rack, 0u, 0.5) != ADSP_OK) { ctrl_ok = 0; break; }
      if (adsp_swap_rack_commit(&rack, 48u) != ADSP_OK) { ctrl_ok = 0; break; }
    } else {
      /* Warm ping-pong commit with crossfade. */
      if (adsp_swap_rack_commit_warm(&rack, 48u) != ADSP_OK) { ctrl_ok = 0; break; }
    }
    uint64_t t0 = adsp_monotonic_ns();
    while (!adsp_swap_rack_poll_reclaim(&rack)) {
      if (adsp_monotonic_ns() - t0 > 5000000000ull) { ctrl_ok = 0; break; }
      cpu_spin_pause();
    }
    if (!ctrl_ok) break;
  }

  __atomic_store_n(&ctx.stop, 1, __ATOMIC_RELEASE);
  pthread_join(rt_tid, NULL);
  pthread_join(prod_tid, NULL);

  CHECK(ctrl_ok && __atomic_load_n(&ctx.rt_err, __ATOMIC_ACQUIRE) == 0,
        "500 concurrent prepare/commit/reclaim swaps with RT + producer threads had zero errors");
  CHECK(__atomic_load_n(&rack.swaps_completed, __ATOMIC_RELAXED) == (uint64_t)total_cycles,
        "tsan stress swaps_completed == 500");
  CHECK(__atomic_load_n(&rack.process_errors, __ATOMIC_RELAXED) == 0u,
        "tsan stress process_errors == 0");

  adsp_swap_rack_destroy(&rack);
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
  test_aaudio_invalid_state_stop_race();
  test_duplex_hardening_regressions();
  test_duplex_hardening_pins();
  test_swap_rack_functional_and_xfade();
  test_swap_rack_audit_regressions();
  test_swap_rack_negative_controls();
  test_swap_rack_warm_pingpong_bench();
  test_swap_rack_tsan_stress();
  if (g_fails == 0) {
    printf("[OK] native_shim_test: all CoreAudio, AAudio, validity-bus, swap-rack, and section 8.6 checks passed\n");
    return 0;
  }
  fprintf(stderr, "[FAIL] native_shim_test: %d failures\n", g_fails);
  return 1;
}
