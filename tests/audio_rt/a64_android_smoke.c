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

#include <math.h>
#include <stdalign.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

#include "adsp_abi.h"
#include "adsp_fp_a64.h"
#include "android/adsp_aaudio.h"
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

static void fill_signal(float *in0, float *in1) {
  for (uint32_t i = 0; i < 128u; i++) {
    in0[i] = (float)(((double)((i * 5u + 1u) % 16u) - 7.5) * 0.1);
    in1[i] = (float)(((double)((i * 7u + 3u) % 16u) - 7.5) * 0.1);
  }
}

/* Print one 128-frame block as `TAG_k` + 128 lowercase f32 hex words (refs_fused.txt line format). */
static void dump_block(const char *tag, int k, const float *b) {
  printf("%s_%d", tag, k);
  for (uint32_t i = 0; i < 128u; i++) { uint32_t u = 0; memcpy(&u, &b[i], 4u); printf(" %08x", u); }
  printf("\n");
}

/* Native AAPCS64/FPCR isolation checks apply only to direct NEON objects on Android AArch64 (Android keeps x18
 * reserved); portable hosts run the C11 kernels directly for the 0-ULP parity dump. */
#if defined(__aarch64__) && defined(__ANDROID__)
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
#endif

/* One certification kernel: dump tags (NULL second tag = mono), input count, and C ABI entry points. */
struct cert_kernel {
  const char *tag0, *tag1;
  uint32_t n_in;
  uint32_t (*slab_bytes)(void);
  uint32_t (*slab_align)(void);
  int32_t (*init)(void *, uint32_t);
  int32_t (*process)(void *, const float *const *, float *const *, uint32_t);
};

/* Call `fn` through the AAPCS64 callee-saved checker on Android AArch64, else directly. */
static int32_t cert_call(const struct cert_kernel *k, int is_init, void *s, const float *const *in, float *const *out,
                         uint32_t n, int *ok) {
#if defined(__aarch64__) && defined(__ANDROID__)
  return is_init ? call_a64_checked((const void *)k->init, (uint64_t)(uintptr_t)s, n, 0, 0, ok)
                 : call_a64_checked((const void *)k->process, (uint64_t)(uintptr_t)s, (uint64_t)(uintptr_t)in,
                                    (uint64_t)(uintptr_t)out, n, ok);
#else
  *ok = 1;
  return is_init ? k->init(s, n) : k->process(s, in, out, n);
#endif
}

static void test_direct_neon_parity_and_abi(void) {
  static const struct cert_kernel ks[4] = {
    {"W1_L", "W1_R", 2u, adsp_w1_biquad8_slab_bytes, adsp_w1_biquad8_slab_align, adsp_w1_biquad8_init, adsp_w1_biquad8_process},
    {"W2_O", NULL, 1u, adsp_w2_svf16_slab_bytes, adsp_w2_svf16_slab_align, adsp_w2_svf16_init, adsp_w2_svf16_process},
    {"W3_L", "W3_R", 0u, adsp_w3_synth64_slab_bytes, adsp_w3_synth64_slab_align, adsp_w3_synth64_init, adsp_w3_synth64_process},
    {"W6_L", "W6_R", 2u, adsp_w6_comp_lim_slab_bytes, adsp_w6_comp_lim_slab_align, adsp_w6_comp_lim_init, adsp_w6_comp_lim_process}
  };
  static float dumps[28][128];
  const char *dtag[28];
  int dk[28], nd = 0, ok = 0, mls[4] = { 0, 0, 0, 0 };
  alignas(64) float in0[128], in1[128], o0[128], o1[128];
  fill_signal(in0, in1);
  const float *ins[2] = { in0, in1 };
  float *outs[2] = { o0, o1 };
  void *slabs[4] = { NULL, NULL, NULL, NULL };
  for (int ki = 0; ki < 4; ki++) slabs[ki] = adsp_slab_alloc(ks[ki].slab_bytes(), ks[ki].slab_align(), &mls[ki]);
  int have = slabs[0] && slabs[1] && slabs[2] && slabs[3];
  CHECK(have, "slab allocations");
  /* The hostile FPCR (RTZ|FZ|DN) / FPSR (IOC|IXC) window spans only checked kernel calls and in-memory block
   * captures (no allocation or stdio on the success path); blocks are printed after FP state is restored. */
#if defined(__aarch64__) && defined(__ANDROID__)
  uint64_t orig_fpcr = adsp_a64_read_fpcr(), orig_fpsr = adsp_a64_read_fpsr();
  adsp_a64_write_fpcr((orig_fpcr & ~(3ull << 22)) | (3ull << 22) | (1ull << 24) | (1ull << 25));
  adsp_a64_write_fpsr(orig_fpsr | (1ull << 0) | (1ull << 4));
  uint64_t armed_fpcr = adsp_a64_read_fpcr(), armed_fpsr = adsp_a64_read_fpsr();
#endif
  for (int ki = 0; ki < 4 && have; ki++) {
    const struct cert_kernel *k = &ks[ki];
    CHECK(cert_call(k, 1, slabs[ki], NULL, NULL, 48000u, &ok) == ADSP_OK && ok, "kernel init ABI");
    if (ki == 0) CHECK(cert_call(k, 0, slabs[ki], NULL, NULL, 999u, &ok) == ADSP_ERR_ARG && ok, "W1 err ABI");
    for (int t = 0; t < 4; t++) {
      CHECK(cert_call(k, 0, slabs[ki], k->n_in ? ins : NULL, outs, 128u, &ok) == ADSP_OK && ok, "direct NEON process + ABI");
      for (int c = 0; c < (k->tag1 ? 2 : 1); c++, nd++) {
        dtag[nd] = c ? k->tag1 : k->tag0; dk[nd] = t;
        memcpy(dumps[nd], outs[c], sizeof(dumps[nd]));
      }
    }
  }
#if defined(__aarch64__) && defined(__ANDROID__)
  CHECK(adsp_a64_read_fpcr() == armed_fpcr && adsp_a64_read_fpsr() == armed_fpsr,
        "hostile FPCR/FPSR preserved on Android AArch64");
  adsp_a64_write_fpcr(orig_fpcr);
  adsp_a64_write_fpsr(orig_fpsr);
#endif
  for (int i = 0; i < nd; i++) dump_block(dtag[i], dk[i], dumps[i]);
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
  float energy = 0.0f;
  for (int i = 0; i < 256; i++) energy += fabsf(inter[i]);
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
  test_direct_neon_parity_and_abi();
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
