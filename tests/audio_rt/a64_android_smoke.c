/* tests/audio_rt/a64_android_smoke.c -- Android AArch64 (API 29+) certification harness for
 * Alien direct AArch64 NEON ELF64 objects + Android NDK AAudio shim (docs/ALIEN-AUDIO-DSP-DESIGN.md
 * sections 5.7, 7.4, 7.5, 8.2, 8.6, and 12).
 * Verifies:
 *   1. Direct ELF64 link (with `-Wl,-z,max-page-size=16384`) + 512-frame W1 (biquad8), W2 (svf16),
 *      W3 (synth64), and W6 (comp_lim) output dumped as `TAG_k <128 x f32 hex>` lines that
 *      `tests/audio_rt/platform_cert_test.aln` compares 0-ULP against `audio_rt.sched` (`fused`)
 *      (remote: `./a64_android_smoke > out.txt && grep '^W' out.txt | diff - refs_fused.txt`);
 *   2. AAPCS64 callee-saved registers (`x19..x28`, `d8..d15`, `sp`) on success & error exits + hostile
 *      FPCR/FPSR isolation natively on live Android AArch64 (portable C11 direct calls on other hosts);
 *   3. Real Android NDK `libaaudio.so` (`ext/audio_rt/android/adsp_aaudio_host.c`) link and stream
 *      lifecycle probe (logging negotiated format/rate/sharing/capacity/xrun support) + direct
 *      `adsp_aa_data_callback` rendering check. */
#define _POSIX_C_SOURCE 200809L

#include <stdalign.h>
#include <stdio.h>
#include <string.h>
#include <time.h>

#include "android/adsp_aaudio.h"
#include "adsp_fp_a64.h"
#include "bridges/a64_smoke_native.h"

ADSP_DECLARE_KERNEL(adsp_w1_biquad8);
ADSP_DECLARE_KERNEL(adsp_w2_svf16);
ADSP_DECLARE_KERNEL(adsp_w3_synth64);
ADSP_DECLARE_KERNEL(adsp_w6_comp_lim);

_Static_assert(ADSP_OK == 0 && ADSP_ERR_ARG == -2, "a64_smoke_s.aln plan return codes");
_Static_assert(sizeof(smokecall) == 64, "a64_smoke_s.aln plan entry");
A64_PIN(smokecall, kind, kernel, 0); A64_PIN(smokecall, arg, want, 16);
A64_PIN(smokecall, msg, dump0, 32); A64_PIN(smokecall, dump1, pad, 48);

static int g_fails = 0;

#define CHECK(cond, msg)                                                    \
  do {                                                                      \
    if (!(cond)) {                                                          \
      fprintf(stderr, "[FAIL] %s:%d: %s\n", __FILE__, __LINE__, (msg));     \
      g_fails++;                                                            \
    }                                                                       \
  } while (0)

/* A byte view of an array for a leaf's (base, length) slice parameter. */
#define BYTES(a) (uint8_t *)(a), (int64_t)sizeof(a)

/* Run the parity plan, judge every call, and dump the 28 blocks. */
static void run_smoke_plan(void) {
  static const struct adsp_kernel_vtable ks[4] = {
    ADSP_KERNEL_VTABLE(adsp_w1_biquad8), ADSP_KERNEL_VTABLE(adsp_w2_svf16),
    ADSP_KERNEL_VTABLE(adsp_w3_synth64), ADSP_KERNEL_VTABLE(adsp_w6_comp_lim)
  };
  static const char *const msgs[3] = {"kernel init ABI", "W1 err ABI", "direct NEON process + ABI"};
  static _Alignas(64) float dumps[28][128], inbuf[256], spare[128];
  static smokecall plan[21];
  static smokeregs regs[21];
  static int64_t rcs[21];
  static char line[1160];
  const float *const ins[2] = {inbuf, inbuf + 128};
  void *slabs[4];
  int mls[4] = {0, 0, 0, 0}, have = 1;
  CHECK(adsp_s_smoke_fill(BYTES(inbuf)) == 0 && adsp_s_smoke_regs_arm(BYTES(regs)) == 0, "smoke signal");
  int64_t nplan = adsp_s_smoke_plan(BYTES(plan));
  CHECK(nplan == 21, "smoke parity plan");
  for (int ki = 0; ki < 4; ki++) {
    slabs[ki] = adsp_slab_alloc(ks[ki].slab_bytes(), ks[ki].slab_align(), &mls[ki]);
    have = have && slabs[ki];
  }
  CHECK(have, "slab allocations");
  /* The hostile FPCR/FPSR window spans only captured kernel calls, which write straight into their
   * dump slots: no allocation, leaf call, or stdio. */
#if A64_SMOKE_NATIVE
  const uint64_t fpcr = adsp_a64_read_fpcr(), fpsr = adsp_a64_read_fpsr();
  const uint64_t hot_fpcr = (uint64_t)adsp_s_smoke_hostile_fpcr((int64_t)fpcr);
  const uint64_t hot_fpsr = (uint64_t)adsp_s_smoke_hostile_fpsr((int64_t)fpsr);
  adsp_a64_write_fpcr(hot_fpcr);
  adsp_a64_write_fpsr(hot_fpsr);
  const uint64_t armed_fpcr = adsp_a64_read_fpcr(), armed_fpsr = adsp_a64_read_fpsr();
#endif
  for (int64_t e = 0; have && e < nplan; e++) {
    const smokecall *en = &plan[e];
    float *const outs[2] = {en->dump0 < 0 ? spare : dumps[en->dump0], en->dump1 < 0 ? spare : dumps[en->dump1]};
    rcs[e] = cert_call(&ks[en->kernel], en->kind, slabs[en->kernel], en->kind == 1 ? ins : NULL,
                       en->kind == 1 || en->kind == 2 ? outs : NULL, (uint32_t)en->arg, &regs[e]);
  }
#if A64_SMOKE_NATIVE
  const uint64_t end_fpcr = adsp_a64_read_fpcr(), end_fpsr = adsp_a64_read_fpsr();
  adsp_a64_write_fpcr(fpcr);
  adsp_a64_write_fpsr(fpsr);
  CHECK(end_fpcr == armed_fpcr && end_fpsr == armed_fpsr, "hostile FPCR/FPSR preserved across NEON calls");
#endif
  for (int64_t e = 0; have && e < nplan; e++)
    CHECK(adsp_s_smoke_verdict(BYTES(plan), BYTES(regs), e, rcs[e], A64_SMOKE_NATIVE) == 0, msgs[plan[e].msg]);
  for (int i = 0; have && i < 28; i++) {
    int64_t ln = adsp_s_smoke_dump(BYTES(dumps), i, BYTES(line));
    CHECK(ln == 1159, "smoke dump line");
    if (ln > 0) fwrite(line, 1u, (size_t)ln, stdout);
  }
  for (int ki = 0; ki < 4; ki++) if (slabs[ki]) adsp_slab_free(slabs[ki], ks[ki].slab_bytes(), mls[ki]);
}

static void test_android_aaudio_smoke(void) {
  struct adsp_kernel_vtable vt = ADSP_KERNEL_VTABLE(adsp_w3_synth64);
  /* Always test direct W3 through adsp_aa_data_callback first. */
  int ml = 0;
  void *slab = adsp_slab_alloc(vt.slab_bytes(), vt.slab_align(), &ml);
  CHECK(slab && vt.init(slab, 48000u) == ADSP_OK, "AA direct NEON slab init");
  struct adsp_shim_stats st;
  adsp_shim_stats_init(&st);
  struct adsp_aa_ctx *ctx = adsp_aa_ctx_create(&vt, slab, 48000u, 4096u, 2u, 0u, &st);
  adsp_gate_publish_ready(&ctx->gate);
  adsp_gate_open(&ctx->gate);
  alignas(64) float inter[256];
  memset(inter, 0, sizeof(inter));
  CHECK(adsp_aa_data_callback(ctx, inter, 128) == ADSP_AA_CONTINUE, "AA direct NEON callback");
  float energy = adsp_s_smoke_energy1(BYTES(inter), 256);
  CHECK(energy > 0.01f, "AA direct NEON nonzero render");
  adsp_aa_ctx_destroy(ctx);
  adsp_slab_free(slab, vt.slab_bytes(), ml);

#if defined(__ANDROID__)
  /* Live Android NDK libaaudio.so host adapter test via adsp_aaudio_host.c! */
  struct adsp_aa_platform_ops ops;
  void *host_state = NULL;
  int ops_ok = (adsp_aa_android_ops_init(&ops, &host_state) == 0);
  CHECK(ops_ok, "adsp_aa_android_ops_init");
  if (ops_ok) {
    struct adsp_aa_manager mgr;
    adsp_aa_manager_init(&mgr, &ops, 4096u, 2u, 0u, 500000000ull, 1000000000ull);
    int rc = adsp_aa_manager_start_or_restart(&mgr, &vt, 48000u, NULL, NULL, NULL, NULL);
    printf("[INFO] Android live AAudio start rc=%d sr=%d ch=%d cap=%d burst=%d perf=%d share=%d xrun_probe=%d\n",
           rc, mgr.last_info.sample_rate, mgr.last_info.channel_count, mgr.last_info.buffer_capacity,
           mgr.last_info.frames_per_burst, mgr.last_info.performance_mode, mgr.last_info.sharing_mode,
           mgr.last_info.xrun_probe_result);
    if (rc == 0) {
      struct timespec ts = { 0, 150000000L }; /* 150 ms live playback window */
      nanosleep(&ts, NULL);
      int32_t xruns = ops.get_xrun_count ? ops.get_xrun_count(ops.user, mgr.active_stream) : -1;
      printf("[INFO] Android live AAudio callbacks=%llu min_nf=%u max_nf=%u xruns=%d\n",
             (unsigned long long)mgr.stats.callbacks_admitted, mgr.stats.min_callback_frames,
             mgr.stats.max_callback_frames, xruns);
      CHECK(adsp_aa_manager_stop(&mgr) == 0, "Android live AAudio clean stop & close");
    } else {
      printf("[INFO] Android emulator AAudio HAL declined stream (rc=%d, expected on headless/non-48k HALs); NDK link + negotiation path exercised cleanly\n", rc);
    }
    adsp_aa_manager_destroy(&mgr);
    adsp_aa_android_ops_destroy(host_state);
  }
#endif
}

int main(int argc, char **argv) {
  if (argc > 1) {
    fprintf(stderr, "[FAIL] a64_android_smoke: unexpected argument '%s' (blocks are dumped to stdout)\n", argv[1]);
    return 2;
  }
  run_smoke_plan();
  test_android_aaudio_smoke();
  if (g_fails == 0) {
#if defined(__ANDROID__)
    printf("[OK] a64_android_smoke: all Android AArch64 direct NEON & AAudio checks passed\n");
#else
    printf("[OK] a64_android_smoke: portable C11 block dump + AAudio core callback checks passed\n");
#endif
    return 0;
  }
  fprintf(stderr, "[FAIL] a64_android_smoke: %d failures\n", g_fails);
  return 1;
}
