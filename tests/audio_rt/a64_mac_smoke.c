/* tests/audio_rt/a64_mac_smoke.c -- Apple arm64 (macOS, iOS, iOS Simulator) certification harness for
 * Alien direct AArch64 NEON Mach-O objects + Apple CoreAudio shim (docs/ALIEN-AUDIO-DSP-DESIGN.md
 * sections 5.7, 7.4, 7.5, 8.1, 8.6, and 12).
 * Verifies:
 *   1. Direct Mach-O link + 0-ULP bit-exact 512-frame parity vs `audio_rt.sched` (`fused`) across
 *      W1 (biquad8), W2 (svf16), W3 (synth64), W6 (comp_lim), and gain_mix;
 *   2. AAPCS64 callee-saved registers (`x19..x28`, `d8..d15`, `sp`) on both success and error exits,
 *      plus hostile FPCR (`FZ | DN | RTZ`) / sticky FPSR (`IOC | IXC`) isolation;
 *   3. Section 7.4 macOS frame-pointer backtrace inside an executing direct NEON leaf kernel
 *      (`adsp_w3_synth64_process`), proving unbroken `x29` frame-chain unwinding back to its caller;
 *   4. Real Apple CoreAudio / AudioToolbox SDK compile, link, and (on macOS) GenericOutput manual-render
 *      `AudioUnitRender` end-to-end execution through `ext/audio_rt/apple/adsp_coreaudio_host.c`. */
#define _DARWIN_C_SOURCE 1

#include <TargetConditionals.h>
#include <AudioToolbox/AudioToolbox.h>
#include <math.h>
#include <signal.h>
#include <stdalign.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/time.h>
#include <sys/ucontext.h>

#include "adsp_abi.h"
#include "adsp_fp_a64.h"
#include "apple/adsp_coreaudio.h"
#include "native/adsp_gate.h"

ADSP_DECLARE_KERNEL(adsp_w1_gain_mix);
ADSP_DECLARE_KERNEL(adsp_w1_biquad8);
ADSP_DECLARE_KERNEL(adsp_w2_svf16);
ADSP_DECLARE_KERNEL(adsp_w3_synth64);
ADSP_DECLARE_KERNEL(adsp_w6_comp_lim);

static int g_fails = 0;

#define CHECK(cond, msg)                                                                  \
  do {                                                                                    \
    if (!(cond)) {                                                                        \
      fprintf(stderr, "[FAIL] %s:%d: %s\n", __FILE__, __LINE__, (msg));                   \
      g_fails++;                                                                          \
    }                                                                                     \
  } while (0)

static uint32_t f32_bits(float f) { uint32_t u = 0; memcpy(&u, &f, 4u); return u; }

static void fill_signal(float *in0, float *in1) {
  for (uint32_t i = 0; i < 128u; i++) {
    in0[i] = (float)(((double)((i * 5u + 1u) % 16u) - 7.5) * 0.1);
    in1[i] = (float)(((double)((i * 7u + 3u) % 16u) - 7.5) * 0.1);
  }
}

static int read_hex_line(FILE *fp, const char *want_tag, uint32_t *out, uint32_t n) {
  char tag[64];
  if (fscanf(fp, "%63s", tag) != 1 || strcmp(tag, want_tag) != 0) {
    fprintf(stderr, "[FAIL] ref tag mismatch: want=%s\n", want_tag);
    return 0;
  }
  for (uint32_t i = 0; i < n; i++) {
    if (fscanf(fp, "%x", &out[i]) != 1) return 0;
  }
  return 1;
}

static int verify_hex(const char *tag, const float *got, const uint32_t *want, uint32_t n) {
  for (uint32_t i = 0; i < n; i++) {
    uint32_t ug = f32_bits(got[i]);
    if (ug != want[i]) {
      fprintf(stderr, "[FAIL] %s[%u]: got=0x%08x want=0x%08x\n", tag, i, ug, want[i]);
      return 0;
    }
  }
  return 1;
}

#if defined(__aarch64__)
/* AAPCS64 callee-saved register (`x19..x28`, `d8..d15`) and `sp` sentinel verifier. */
static __attribute__((noinline)) int32_t call_a64_checked(
    const void *fn, uint64_t a0, uint64_t a1, uint64_t a2, uint64_t a3, int *saved_ok) {
  static const uint64_t SENTS[18] = {
    0xA11E001900001919ull, 0xA11E002000002020ull, 0xA11E002100002121ull, 0xA11E002200002222ull,
    0xA11E002300002323ull, 0xA11E002400002424ull, 0xA11E002500002525ull, 0xA11E002600002626ull,
    0xA11E002700002727ull, 0xA11E002800002828ull,
    0xD008000800080008ull, 0xD009000900090009ull, 0xD00A000A000A000Aull, 0xD00B000B000B000Bull,
    0xD00C000C000C000Cull, 0xD00D000D000D000Dull, 0xD00E000E000E000Eull, 0xD00F000F000F000Full
  };
  uint64_t ret = 0, diff = 0;
  register uint64_t r_fn __asm__("x9") = (uint64_t)(uintptr_t)fn;
  register uint64_t r_st __asm__("x10") = (uint64_t)(uintptr_t)SENTS;
  register uint64_t r_a0 __asm__("x0") = a0;
  register uint64_t r_a1 __asm__("x1") = a1;
  register uint64_t r_a2 __asm__("x2") = a2;
  register uint64_t r_a3 __asm__("x3") = a3;
  __asm__ volatile(
    "sub sp, sp, #176\n"
    "stp x19, x20, [sp, #0]\n"   "stp x21, x22, [sp, #16]\n"
    "stp x23, x24, [sp, #32]\n"  "stp x25, x26, [sp, #48]\n"
    "stp x27, x28, [sp, #64]\n"  "stp d8, d9, [sp, #80]\n"
    "stp d10, d11, [sp, #96]\n"  "stp d12, d13, [sp, #112]\n"
    "stp d14, d15, [sp, #128]\n" "str x10, [sp, #144]\n"
    "mov x11, sp\n"              "str x11, [sp, #152]\n"
    "str x18, [sp, #160]\n"
    "ldp x19, x20, [x10, #0]\n"  "ldp x21, x22, [x10, #16]\n"
    "ldp x23, x24, [x10, #32]\n" "ldp x25, x26, [x10, #48]\n"
    "ldp x27, x28, [x10, #64]\n" "ldp d8, d9, [x10, #80]\n"
    "ldp d10, d11, [x10, #96]\n" "ldp d12, d13, [x10, #112]\n"
    "ldp d14, d15, [x10, #128]\n"
    "blr x9\n"
    "mov x11, sp\n" "ldr x12, [sp, #152]\n" "eor x13, x11, x12\n"
    "ldr x12, [sp, #160]\n" "eor x14, x12, x18\n" "orr x13, x13, x14\n"
    "ldr x10, [sp, #144]\n"
    "ldp x14, x15, [x10, #0]\n"  "eor x14, x14, x19\n" "eor x15, x15, x20\n" "orr x13, x13, x14\n" "orr x13, x13, x15\n"
    "ldp x14, x15, [x10, #16]\n" "eor x14, x14, x21\n" "eor x15, x15, x22\n" "orr x13, x13, x14\n" "orr x13, x13, x15\n"
    "ldp x14, x15, [x10, #32]\n" "eor x14, x14, x23\n" "eor x15, x15, x24\n" "orr x13, x13, x14\n" "orr x13, x13, x15\n"
    "ldp x14, x15, [x10, #48]\n" "eor x14, x14, x25\n" "eor x15, x15, x26\n" "orr x13, x13, x14\n" "orr x13, x13, x15\n"
    "ldp x14, x15, [x10, #64]\n" "eor x14, x14, x27\n" "eor x15, x15, x28\n" "orr x13, x13, x14\n" "orr x13, x13, x15\n"
    "fmov x14, d8\n"  "ldr x15, [x10, #80]\n"  "eor x14, x14, x15\n" "orr x13, x13, x14\n"
    "fmov x14, d9\n"  "ldr x15, [x10, #88]\n"  "eor x14, x14, x15\n" "orr x13, x13, x14\n"
    "fmov x14, d10\n" "ldr x15, [x10, #96]\n"  "eor x14, x14, x15\n" "orr x13, x13, x14\n"
    "fmov x14, d11\n" "ldr x15, [x10, #104]\n" "eor x14, x14, x15\n" "orr x13, x13, x14\n"
    "fmov x14, d12\n" "ldr x15, [x10, #112]\n" "eor x14, x14, x15\n" "orr x13, x13, x14\n"
    "fmov x14, d13\n" "ldr x15, [x10, #120]\n" "eor x14, x14, x15\n" "orr x13, x13, x14\n"
    "fmov x14, d14\n" "ldr x15, [x10, #128]\n" "eor x14, x14, x15\n" "orr x13, x13, x14\n"
    "fmov x14, d15\n" "ldr x15, [x10, #136]\n" "eor x14, x14, x15\n" "orr x13, x13, x14\n"
    "ldp x19, x20, [sp, #0]\n"   "ldp x21, x22, [sp, #16]\n"
    "ldp x23, x24, [sp, #32]\n"  "ldp x25, x26, [sp, #48]\n"
    "ldp x27, x28, [sp, #64]\n"  "ldp d8, d9, [sp, #80]\n"
    "ldp d10, d11, [sp, #96]\n"  "ldp d12, d13, [sp, #112]\n"
    "ldp d14, d15, [sp, #128]\n" "add sp, sp, #176\n"
    "mov %[out_ret], x0\n"       "mov %[out_diff], x13\n"
    : [out_ret] "=r"(ret), [out_diff] "=r"(diff),
      "+r"(r_a0), "+r"(r_a1), "+r"(r_a2), "+r"(r_a3), "+r"(r_fn), "+r"(r_st)
    :
    : "x4", "x5", "x6", "x7", "x8", "x11", "x12", "x13", "x14", "x15", "x16", "x17", "x30",
      "v0", "v1", "v2", "v3", "v4", "v5", "v6", "v7", "v16", "v17", "v18", "v19", "v20", "v21",
      "v22", "v23", "v24", "v25", "v26", "v27", "v28", "v29", "v30", "v31", "cc", "memory");
  *saved_ok = (diff == 0ull) ? 1 : 0;
  return (int32_t)ret;
}

#if defined(__aarch64__) && TARGET_OS_OSX
/* ---- Section 7.4 macOS frame-pointer backtrace inside an executing direct NEON leaf kernel ---- */
static uintptr_t g_bt_kern_lo = 0;
static uintptr_t g_bt_kern_hi = 0;
static uintptr_t g_bt_caller_fp = 0;
static volatile uint32_t g_bt_body_hits = 0;
static volatile uint32_t g_bt_chain_ok = 0;
static volatile uint32_t g_bt_chain_bad = 0;

static void sigprof_fp_handler(int sig, siginfo_t *si, void *uctx) {
  (void)sig; (void)si;
  if (!uctx) return;
  ucontext_t *uc = (ucontext_t *)uctx;
  if (!uc->uc_mcontext) return;
  uintptr_t pc = (uintptr_t)uc->uc_mcontext->__ss.__pc;
  uintptr_t fp = (uintptr_t)uc->uc_mcontext->__ss.__fp;
  uintptr_t caller_fp = g_bt_caller_fp;
  /* Check body interior (skip first 80 B prologue and last 80 B epilogue so frame record is active). */
  if (pc >= g_bt_kern_lo + 80u && pc + 80u < g_bt_kern_hi) {
    g_bt_body_hits++;
    /* Bounds-check fp against [caller_fp - 65536, caller_fp) before reading the 2-word frame record. */
    if (caller_fp > 65536u && fp >= caller_fp - 65536u && fp < caller_fp && (fp & 15u) == 0u) {
      const uintptr_t *rec = (const uintptr_t *)fp;
      uintptr_t prev_fp = rec[0];
      uintptr_t ret_lr = rec[1];
      if (prev_fp == caller_fp && ret_lr != 0u) {
        g_bt_chain_ok++;
      } else {
        g_bt_chain_bad++;
      }
    } else {
      g_bt_chain_bad++;
    }
  }
}

static __attribute__((noinline)) int32_t fp_bt_trampoline(void *slab, float *const *outs, uint32_t reps) {
  g_bt_caller_fp = (uintptr_t)__builtin_frame_address(0);
  int32_t rc = ADSP_OK;
  for (uint32_t i = 0; i < reps; i++) {
    rc = adsp_w3_synth64_process(slab, NULL, outs, 128u);
    if (rc != ADSP_OK) return rc;
  }
  return rc;
}

static void test_macos_fp_backtrace(void *w3_slab, uint32_t w3_proc_size) {
  if (w3_proc_size < 256u) {
    fprintf(stderr, "[WARN] skipping FP backtrace: --w3-size not provided\n");
    return;
  }
  alignas(64) float o0[128], o1[128];
  float *outs[2] = { o0, o1 };
  g_bt_kern_lo = (uintptr_t)(const void *)&adsp_w3_synth64_process;
  g_bt_kern_hi = g_bt_kern_lo + (uintptr_t)w3_proc_size;
  g_bt_body_hits = 0u;
  g_bt_chain_ok = 0u;
  g_bt_chain_bad = 0u;

  struct sigaction sa, old_sa;
  memset(&sa, 0, sizeof(sa));
  sa.sa_sigaction = sigprof_fp_handler;
  sa.sa_flags = SA_SIGINFO;
  CHECK(sigaction(SIGPROF, &sa, &old_sa) == 0, "install SIGPROF handler");

  struct itimerval itv, zero;
  memset(&zero, 0, sizeof(zero));
  itv.it_interval.tv_sec = 0; itv.it_interval.tv_usec = 100;
  itv.it_value.tv_sec = 0;    itv.it_value.tv_usec = 100;
  CHECK(setitimer(ITIMER_PROF, &itv, NULL) == 0, "arm ITIMER_PROF");

  /* Loop until we collect >= 10 body hits (typically < 15 ms on Apple Silicon). */
  for (int tries = 0; tries < 200 && g_bt_body_hits < 10u; tries++) {
    CHECK(fp_bt_trampoline(w3_slab, outs, 64u) == ADSP_OK, "fp_bt_trampoline process");
  }

  setitimer(ITIMER_PROF, &zero, NULL);
  sigaction(SIGPROF, &old_sa, NULL);
  printf("[INFO] macOS FP backtrace inside direct NEON adsp_w3_synth64_process: hits=%u ok=%u bad=%u\n",
         g_bt_body_hits, g_bt_chain_ok, g_bt_chain_bad);
  CHECK(g_bt_body_hits >= 5u && g_bt_chain_ok == g_bt_body_hits && g_bt_chain_bad == 0u,
        "section 7.4 macOS frame-pointer backtrace chain unbroken inside direct NEON leaf kernel");
}
#endif
#endif

static void test_direct_neon_parity_and_abi(const char *ref_path, uint32_t w3_proc_size) {
  alignas(64) float in0[128], in1[128], o0[128], o1[128];
  fill_signal(in0, in1);
  const float *ins2[2] = { in0, in1 };
  const float *ins1[1] = { in0 };
  float *outs2[2] = { o0, o1 };
  float *outs1[1] = { o0 };

  int ml1 = 0, ml2 = 0, ml3 = 0, ml6 = 0;
  void *s1 = adsp_slab_alloc(adsp_w1_biquad8_slab_bytes(), adsp_w1_biquad8_slab_align(), &ml1);
  void *s2 = adsp_slab_alloc(adsp_w2_svf16_slab_bytes(), adsp_w2_svf16_slab_align(), &ml2);
  void *s3 = adsp_slab_alloc(adsp_w3_synth64_slab_bytes(), adsp_w3_synth64_slab_align(), &ml3);
  void *s6 = adsp_slab_alloc(adsp_w6_comp_lim_slab_bytes(), adsp_w6_comp_lim_slab_align(), &ml6);
  CHECK(s1 && s2 && s3 && s6, "slab allocations");

  /* Verify AAPCS64 callee-saved registers + hostile FPCR/FPSR isolation on Apple Silicon. */
  int ok = 0;
#if defined(__aarch64__)
  uint64_t orig_fpcr = adsp_a64_read_fpcr();
  uint64_t orig_fpsr = adsp_a64_read_fpsr();
  uint64_t hostile_fpcr = (orig_fpcr & ~(3ull << 22)) | (3ull << 22) | (1ull << 24) | (1ull << 25); /* RTZ|FZ|DN */
  uint64_t hostile_fpsr = orig_fpsr | (1ull << 0) | (1ull << 4); /* IOC|IXC */
  adsp_a64_write_fpcr(hostile_fpcr);
  adsp_a64_write_fpsr(hostile_fpsr);
  uint64_t armed_fpcr = adsp_a64_read_fpcr();
  uint64_t armed_fpsr = adsp_a64_read_fpsr();
  CHECK(call_a64_checked((const void *)&adsp_w1_biquad8_init, (uint64_t)(uintptr_t)s1, 48000u, 0, 0, &ok) == ADSP_OK && ok, "W1 init ABI");
  CHECK(call_a64_checked((const void *)&adsp_w1_biquad8_process, (uint64_t)(uintptr_t)s1, 0, 0, 999u, &ok) == ADSP_ERR_ARG && ok, "W1 err ABI");
  CHECK(call_a64_checked((const void *)&adsp_w2_svf16_init, (uint64_t)(uintptr_t)s2, 48000u, 0, 0, &ok) == ADSP_OK && ok, "W2 init ABI");
  CHECK(call_a64_checked((const void *)&adsp_w3_synth64_init, (uint64_t)(uintptr_t)s3, 48000u, 0, 0, &ok) == ADSP_OK && ok, "W3 init ABI");
  CHECK(call_a64_checked((const void *)&adsp_w6_comp_lim_init, (uint64_t)(uintptr_t)s6, 48000u, 0, 0, &ok) == ADSP_OK && ok, "W6 init ABI");
#else
  CHECK(adsp_w1_biquad8_init(s1, 48000u) == ADSP_OK, "W1 init");
  CHECK(adsp_w2_svf16_init(s2, 48000u) == ADSP_OK, "W2 init");
  CHECK(adsp_w3_synth64_init(s3, 48000u) == ADSP_OK, "W3 init");
  CHECK(adsp_w6_comp_lim_init(s6, 48000u) == ADSP_OK, "W6 init");
#endif

  FILE *rfp = ref_path ? fopen(ref_path, "r") : NULL;
  CHECK(!ref_path || rfp != NULL, "open golden sched ref file");
  uint32_t ra[128], rb[128];
  char ta[32], tb[32];

  for (int t = 0; t < 4; t++) {
#if defined(__aarch64__)
    int32_t rc = call_a64_checked((const void *)&adsp_w1_biquad8_process, (uint64_t)(uintptr_t)s1,
                                  (uint64_t)(uintptr_t)ins2, (uint64_t)(uintptr_t)outs2, 128u, &ok);
    CHECK(rc == ADSP_OK && ok, "W1 direct NEON process + ABI");
#else
    CHECK(adsp_w1_biquad8_process(s1, ins2, outs2, 128u) == ADSP_OK, "W1 process");
#endif
    if (rfp) {
      snprintf(ta, sizeof(ta), "W1_L_%d", t); snprintf(tb, sizeof(tb), "W1_R_%d", t);
      CHECK(read_hex_line(rfp, ta, ra, 128u) && read_hex_line(rfp, tb, rb, 128u), "read W1 ref");
      CHECK(verify_hex(ta, o0, ra, 128u) && verify_hex(tb, o1, rb, 128u), "W1 0-ULP direct NEON parity");
    }
  }
  for (int t = 0; t < 4; t++) {
#if defined(__aarch64__)
    int32_t rc = call_a64_checked((const void *)&adsp_w2_svf16_process, (uint64_t)(uintptr_t)s2,
                                  (uint64_t)(uintptr_t)ins1, (uint64_t)(uintptr_t)outs1, 128u, &ok);
    CHECK(rc == ADSP_OK && ok, "W2 direct NEON process + ABI");
#else
    CHECK(adsp_w2_svf16_process(s2, ins1, outs1, 128u) == ADSP_OK, "W2 process");
#endif
    if (rfp) {
      snprintf(ta, sizeof(ta), "W2_O_%d", t);
      CHECK(read_hex_line(rfp, ta, ra, 128u) && verify_hex(ta, o0, ra, 128u), "W2 0-ULP direct NEON parity");
    }
  }
  for (int t = 0; t < 4; t++) {
#if defined(__aarch64__)
    int32_t rc = call_a64_checked((const void *)&adsp_w3_synth64_process, (uint64_t)(uintptr_t)s3,
                                  0u, (uint64_t)(uintptr_t)outs2, 128u, &ok);
    CHECK(rc == ADSP_OK && ok, "W3 direct NEON process + ABI");
#else
    CHECK(adsp_w3_synth64_process(s3, NULL, outs2, 128u) == ADSP_OK, "W3 process");
#endif
    if (rfp) {
      snprintf(ta, sizeof(ta), "W3_L_%d", t); snprintf(tb, sizeof(tb), "W3_R_%d", t);
      CHECK(read_hex_line(rfp, ta, ra, 128u) && read_hex_line(rfp, tb, rb, 128u), "read W3 ref");
      CHECK(verify_hex(ta, o0, ra, 128u) && verify_hex(tb, o1, rb, 128u), "W3 0-ULP direct NEON parity");
    }
  }
  for (int t = 0; t < 4; t++) {
#if defined(__aarch64__)
    int32_t rc = call_a64_checked((const void *)&adsp_w6_comp_lim_process, (uint64_t)(uintptr_t)s6,
                                  (uint64_t)(uintptr_t)ins2, (uint64_t)(uintptr_t)outs2, 128u, &ok);
    CHECK(rc == ADSP_OK && ok, "W6 direct NEON process + ABI");
#else
    CHECK(adsp_w6_comp_lim_process(s6, ins2, outs2, 128u) == ADSP_OK, "W6 process");
#endif
    if (rfp) {
      snprintf(ta, sizeof(ta), "W6_L_%d", t); snprintf(tb, sizeof(tb), "W6_R_%d", t);
      CHECK(read_hex_line(rfp, ta, ra, 128u) && read_hex_line(rfp, tb, rb, 128u), "read W6 ref");
      CHECK(verify_hex(ta, o0, ra, 128u) && verify_hex(tb, o1, rb, 128u), "W6 0-ULP direct NEON parity");
    }
  }
  if (rfp) fclose(rfp);

#if defined(__aarch64__)
  CHECK(adsp_a64_read_fpcr() == armed_fpcr && adsp_a64_read_fpsr() == armed_fpsr,
        "hostile FPCR/FPSR preserved across Apple Silicon NEON calls");
  adsp_a64_write_fpcr(orig_fpcr);
  adsp_a64_write_fpsr(orig_fpsr);
#endif

#if defined(__aarch64__) && TARGET_OS_OSX
  test_macos_fp_backtrace(s3, w3_proc_size);
#else
  (void)w3_proc_size;
#endif

  adsp_slab_free(s1, adsp_w1_biquad8_slab_bytes(), ml1);
  adsp_slab_free(s2, adsp_w2_svf16_slab_bytes(), ml2);
  adsp_slab_free(s3, adsp_w3_synth64_slab_bytes(), ml3);
  adsp_slab_free(s6, adsp_w6_comp_lim_slab_bytes(), ml6);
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
      alignas(64) float c0[128], c1[128];
      memset(c0, 0, sizeof(c0)); memset(c1, 0, sizeof(c1));
      alignas(AudioBufferList) uint8_t abl_mem[sizeof(AudioBufferList) + sizeof(AudioBuffer)];
      AudioBufferList *abl = (AudioBufferList *)abl_mem;
      abl->mNumberBuffers = 2u;
      abl->mBuffers[0].mNumberChannels = 1u; abl->mBuffers[0].mDataByteSize = sizeof(c0); abl->mBuffers[0].mData = c0;
      abl->mBuffers[1].mNumberChannels = 1u; abl->mBuffers[1].mDataByteSize = sizeof(c1); abl->mBuffers[1].mData = c1;
      AudioUnitRenderActionFlags flags = 0;
      AudioTimeStamp ts;
      memset(&ts, 0, sizeof(ts));
      ts.mFlags = kAudioTimeStampSampleTimeValid;
      ts.mSampleTime = 0.0;
      OSStatus st = AudioUnitRender(au, &flags, &ts, 0, 128u, abl);
      float energy = 0.0f;
      for (int i = 0; i < 128; i++) energy += fabsf(c0[i]) + fabsf(c1[i]);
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
  float energy = 0.0f;
  for (int i = 0; i < 128; i++) energy += fabsf(c0[i]) + fabsf(c1[i]);
  CHECK(energy > 0.01f && (fl & ADSP_CA_ACTION_OUTPUT_IS_SILENCE) == 0u, "iOS/Sim nonzero NEON render");
  adsp_ca_ctx_destroy(ctx);
  adsp_slab_free(slab, vt.slab_bytes(), ml);
#endif
}

int main(int argc, char **argv) {
  const char *ref_path = NULL;
  uint32_t w3_size = 0u;
  for (int i = 1; i < argc; i++) {
    if (strcmp(argv[i], "--ref") == 0 && i + 1 < argc) ref_path = argv[++i];
    else if (strcmp(argv[i], "--w3-size") == 0 && i + 1 < argc) w3_size = (uint32_t)strtoul(argv[++i], NULL, 10);
  }
  test_direct_neon_parity_and_abi(ref_path, w3_size);
  test_apple_coreaudio_host_smoke();
  if (g_fails == 0) {
    printf("[OK] a64_mac_smoke: all Apple arm64 direct NEON & CoreAudio checks passed\n");
    return 0;
  }
  fprintf(stderr, "[FAIL] a64_mac_smoke: %d failures\n", g_fails);
  return 1;
}
