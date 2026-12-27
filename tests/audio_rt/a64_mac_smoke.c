/* tests/audio_rt/a64_mac_smoke.c -- Apple arm64 (macOS, iOS, iOS Simulator) certification harness for
 * Alien direct AArch64 NEON Mach-O objects + Apple CoreAudio shim (docs/ALIEN-AUDIO-DSP-DESIGN.md
 * sections 5.7, 7.4, 7.5, 8.1, 8.6, and 12).
 * Verifies:
 *   1. Direct Mach-O link + 512-frame W1 (biquad8), W2 (svf16), W3 (synth64), and W6 (comp_lim) output
 *      dumped as `TAG_k <128 x f32 hex>` lines that `tests/audio_rt/platform_cert_test.aln` compares 0-ULP
 *      against `audio_rt.sched` (`fused`) (remote: `./a64_mac_smoke --w3-size N > out.txt && grep '^W' out.txt | diff - refs_fused.txt`);
 *   2. AAPCS64 callee-saved registers (`x19..x28`, `d8..d15`, `sp`) on both success and error exits,
 *      plus hostile FPCR (`FZ | DN | RTZ`) / sticky FPSR (`IOC | IXC`) isolation;
 *   3. Section 7.4 macOS frame-pointer backtrace inside an executing direct NEON leaf kernel
 *      (`adsp_w3_synth64_process`), proving unbroken `x29` frame-chain unwinding back to its caller;
 *   4. Real Apple CoreAudio / AudioToolbox SDK compile, link, and (on macOS) GenericOutput manual-render
 *      `AudioUnitRender` end-to-end execution through `ext/audio_rt/apple/adsp_coreaudio_host.c`. */
#define _DARWIN_C_SOURCE 1

#include <TargetConditionals.h>
#include <AudioToolbox/AudioToolbox.h>
#include <signal.h>
#include <stdalign.h>
#include <stdio.h>
#include <string.h>
#include <sys/time.h>
#include <sys/ucontext.h>

#include "apple/adsp_coreaudio.h"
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

#if A64_SMOKE_NATIVE && TARGET_OS_OSX
/* ---- Section 7.4 macOS frame-pointer backtrace inside an executing direct NEON leaf kernel ----
 * The leaves own this state and every decision about it; the handler only unpacks the signal context.
 * The state is volatile because the handler updates it behind this code's back, even under LTO. */
static volatile smokebt g_bt;
#define BT_WORDS(a, b) \
  _Static_assert(offsetof(smokebt, a) % 8 == 0 && offsetof(smokebt, b) % 8 == 0 && \
                 sizeof(g_bt.a) == 8 && sizeof(g_bt.b) == 8, "smokebt." #a "/" #b)
_Static_assert(sizeof(smokebt) == 48 && sizeof(smokebt) % 8 == 0 && _Alignof(smokebt) == 8, "smokebt words");
BT_WORDS(lo, hi); BT_WORDS(caller, hits); BT_WORDS(ok, bad);
#define BT_BYTES (uint8_t *)&g_bt, (int64_t)sizeof(g_bt)

static void sigprof_fp_handler(int sig, siginfo_t *si, void *uctx) {
  (void)sig; (void)si;
  const ucontext_t *uc = (const ucontext_t *)uctx;
  if (!uc || !uc->uc_mcontext) return;
  const uint64_t fp = uc->uc_mcontext->__ss.__fp;
  adsp_s_smoke_bt_sample(BT_BYTES, (int64_t)uc->uc_mcontext->__ss.__pc, (int64_t)fp,
                         (const uint8_t *)(uintptr_t)fp, 16);
}

static __attribute__((noinline)) int32_t fp_bt_trampoline(void *slab, float *const *outs, uint32_t reps) {
  g_bt.caller = (int64_t)(intptr_t)__builtin_frame_address(0);
  int32_t rc = ADSP_OK;
  for (uint32_t i = 0; i < reps && rc == ADSP_OK; i++) rc = adsp_w3_synth64_process(slab, NULL, outs, 128u);
  return rc;
}

static void test_macos_fp_backtrace(void *w3_slab, uint32_t w3_proc_size) {
  if (adsp_s_smoke_bt_arm(BT_BYTES, (int64_t)(intptr_t)&adsp_w3_synth64_process, w3_proc_size) != 1) {
    fprintf(stderr, "[WARN] skipping FP backtrace: --w3-size not provided\n");
    return;
  }
  alignas(64) float o0[128], o1[128];
  float *outs[2] = { o0, o1 };
  struct sigaction sa = { .sa_sigaction = sigprof_fp_handler, .sa_flags = SA_SIGINFO }, old_sa;
  const struct itimerval itv = { { 0, 100 }, { 0, 100 } }, off = { { 0, 0 }, { 0, 0 } };
  CHECK(sigaction(SIGPROF, &sa, &old_sa) == 0, "install SIGPROF handler");
  CHECK(setitimer(ITIMER_PROF, &itv, NULL) == 0, "arm ITIMER_PROF");
  /* Usually enough body hits after < 15 ms on Apple Silicon. */
  for (int tries = 0; adsp_s_smoke_bt_more(BT_BYTES, tries); tries++)
    CHECK(fp_bt_trampoline(w3_slab, outs, 64u) == ADSP_OK, "fp_bt_trampoline process");
  setitimer(ITIMER_PROF, &off, NULL);
  sigaction(SIGPROF, &old_sa, NULL);
  printf("[INFO] macOS FP backtrace inside direct NEON adsp_w3_synth64_process: hits=%d ok=%d bad=%d\n",
         (int)g_bt.hits, (int)g_bt.ok, (int)g_bt.bad);
  CHECK(adsp_s_smoke_bt_ok(BT_BYTES) == 1,
        "section 7.4 macOS frame-pointer backtrace chain unbroken inside direct NEON leaf kernel");
}
#endif

/* Run the parity plan, judge every call, and dump the 28 blocks, then sample backtraces on the W3 slab. */
static void run_smoke_plan(uint32_t w3_proc_size) {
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
#if A64_SMOKE_NATIVE && TARGET_OS_OSX
  if (have) test_macos_fp_backtrace(slabs[2], w3_proc_size);
#else
  (void)w3_proc_size;
#endif
  for (int ki = 0; ki < 4; ki++) if (slabs[ki]) adsp_slab_free(slabs[ki], ks[ki].slab_bytes(), mls[ki]);
}

static void test_apple_coreaudio_host_smoke(void) {
  struct adsp_kernel_vtable vt = ADSP_KERNEL_VTABLE(adsp_w3_synth64);
#if TARGET_OS_OSX
  /* Real Apple macOS GenericOutput (manual_render=1) through adsp_coreaudio_host.c + direct NEON W3 synth64! */
  struct adsp_ca_platform_ops ops;
  void *host_state = NULL;
  CHECK(adsp_ca_apple_ops_init(&ops, &host_state, 1) == 0 && host_state != NULL, "adsp_ca_apple_ops_init(manual_render=1)");
  if (host_state) {
    struct adsp_ca_manager mgr;
    adsp_ca_manager_init(&mgr, &ops, 512u, 2u, 0u, 500000000ull);
    int rc = adsp_ca_manager_start_or_restart(&mgr, &vt, 48000u, NULL, NULL);
    if (rc != 0) fprintf(stderr, "[INFO] CoreAudio GenericOutput start_or_restart rc=%d\n", rc);
    CHECK(rc == 0 && mgr.active_ctx != NULL && mgr.active_unit != NULL, "CoreAudio GenericOutput start_or_restart");
    if (rc == 0) {
      AudioUnit au = (AudioUnit)mgr.active_unit;
      alignas(64) float c0[128] = { 0 }, c1[128] = { 0 };
      /* The SDK list ends in a one-element array; the second channel follows it in memory. */
      struct { AudioBufferList list; AudioBuffer right; } abl = {
        { 2u, { { 1u, sizeof(c0), c0 } } }, { 1u, sizeof(c1), c1 }
      };
      _Static_assert(sizeof(abl) == offsetof(AudioBufferList, mBuffers) + 2u * sizeof(AudioBuffer),
                     "stereo list layout");
      AudioUnitRenderActionFlags flags = 0;
      const AudioTimeStamp ts = { .mSampleTime = 0.0, .mFlags = kAudioTimeStampSampleTimeValid };
      OSStatus st = AudioUnitRender(au, &flags, &ts, 0, 128u, &abl.list);
      float energy = adsp_s_smoke_energy2(BYTES(c0), BYTES(c1), 128);
      printf("[INFO] CoreAudio GenericOutput AudioUnitRender: status=%d energy=%.4f calls=%llu\n",
             (int)st, (double)energy, (unsigned long long)mgr.stats.callbacks_admitted);
      CHECK(st == noErr && energy > 0.01f && mgr.stats.callbacks_admitted == 1u,
            "CoreAudio GenericOutput rendered nonzero direct NEON audio");
      CHECK(adsp_ca_manager_stop(&mgr) == 0, "CoreAudio GenericOutput stop + dispose");
    }
    adsp_ca_manager_destroy(&mgr);
    adsp_ca_apple_ops_destroy(host_state);
  }
#else
  /* iOS / iOS Simulator: verify Apple AudioToolbox host links cleanly + direct callback execution with NEON W3! */
  struct adsp_ca_platform_ops ops;
  void *host_state = NULL;
  CHECK(adsp_ca_apple_ops_init(&ops, &host_state, 1) == 0 && host_state != NULL, "iOS/Sim adsp_ca_apple_ops_init linked");
  if (host_state) adsp_ca_apple_ops_destroy(host_state);
  int ml = 0;
  void *slab = adsp_slab_alloc(vt.slab_bytes(), vt.slab_align(), &ml);
  CHECK(slab && vt.init(slab, 48000u) == ADSP_OK, "iOS/Sim slab init");
  struct adsp_shim_stats st;
  adsp_shim_stats_init(&st);
  struct adsp_ca_ctx *ctx = adsp_ca_ctx_create(&vt, slab, 48000u, 512u, 2u, 0u, &st);
  adsp_gate_publish_ready(&ctx->gate);
  adsp_gate_open(&ctx->gate);
  alignas(64) float c0[128], c1[128];
  struct adsp_ca_buffer bs[2] = { {1u, sizeof(c0), c0}, {1u, sizeof(c1), c1} };
  struct adsp_ca_buffer_list bl = { 2u, bs };
  uint32_t fl = ADSP_CA_ACTION_OUTPUT_IS_SILENCE;
  CHECK(adsp_ca_render_callback(ctx, &fl, NULL, 128u, NULL, &bl) == ADSP_CA_OK, "iOS/Sim CA callback");
  float energy = adsp_s_smoke_energy2(BYTES(c0), BYTES(c1), 128);
  CHECK(energy > 0.01f && (fl & ADSP_CA_ACTION_OUTPUT_IS_SILENCE) == 0u, "iOS/Sim nonzero NEON render");
  adsp_ca_ctx_destroy(ctx);
  adsp_slab_free(slab, vt.slab_bytes(), ml);
#endif
}

int main(int argc, char **argv) {
  uint32_t w3_size = 0u;
  for (int i = 1; i < argc; i += 2) {
    const char *val = i + 1 < argc ? argv[i + 1] : "";
    int64_t v = adsp_s_smoke_w3_arg((const uint8_t *)argv[i], (int64_t)strlen(argv[i]),
                                    (const uint8_t *)val, (int64_t)strlen(val));
    if (v < 0) {
      fprintf(stderr, "[FAIL] a64_mac_smoke: unexpected argument '%s' (blocks are dumped to stdout)\n", argv[i]);
      return 2;
    }
    w3_size = (uint32_t)v;
  }
  run_smoke_plan(w3_size);
  test_apple_coreaudio_host_smoke();
  if (g_fails == 0) {
    printf("[OK] a64_mac_smoke: all Apple arm64 direct NEON & CoreAudio checks passed\n");
    return 0;
  }
  fprintf(stderr, "[FAIL] a64_mac_smoke: %d failures\n", g_fails);
  return 1;
}
