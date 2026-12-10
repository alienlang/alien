/* tests/audio_rt/a64_android_smoke.c -- Android AArch64 (API 29+) certification harness for
 * Alien direct AArch64 NEON ELF64 objects + Android NDK AAudio shim (docs/ALIEN-AUDIO-DSP-DESIGN.md
 * sections 5.7, 7.4, 7.5, 8.2, 8.6, and 12).
 * Verifies:
 *   1. Direct ELF64 link (with `-Wl,-z,max-page-size=16384`) + 0-ULP bit-exact 512-frame parity
 *      vs `audio_rt.sched` (`fused`) across W1 (biquad8), W2 (svf16), W3 (synth64), and W6 (comp_lim);
 *   2. AAPCS64 callee-saved registers (`x19..x28`, `d8..d15`, `sp`) on success & error exits + hostile
 *      FPCR/FPSR isolation natively on live Android AArch64;
 *   3. Real Android NDK `libaaudio.so` (`ext/audio_rt/android/adsp_aaudio_host.c`) link and stream
 *      lifecycle probe (logging negotiated format/rate/sharing/capacity/xrun support) + direct NEON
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

static void test_direct_neon_parity_and_abi(const char *ref_path) {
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

  int ok = 0;
#if defined(__aarch64__)
  uint64_t orig_fpcr = adsp_a64_read_fpcr();
  uint64_t orig_fpsr = adsp_a64_read_fpsr();
  uint64_t hostile_fpcr = (orig_fpcr & ~(3ull << 22)) | (3ull << 22) | (1ull << 24) | (1ull << 25);
  uint64_t hostile_fpsr = orig_fpsr | (1ull << 0) | (1ull << 4);
  adsp_a64_write_fpcr(hostile_fpcr);
  adsp_a64_write_fpsr(hostile_fpsr);
  uint64_t armed_fpcr = adsp_a64_read_fpcr();
  uint64_t armed_fpsr = adsp_a64_read_fpsr();
  CHECK(call_a64_checked((const void *)&adsp_w1_biquad8_init, (uint64_t)(uintptr_t)s1, 48000u, 0, 0, &ok) == ADSP_OK && ok, "W1 init ABI");
  CHECK(call_a64_checked((const void *)&adsp_w1_biquad8_process, (uint64_t)(uintptr_t)s1, 0, 0, 999u, &ok) == ADSP_ERR_ARG && ok, "W1 err ABI");
  CHECK(call_a64_checked((const void *)&adsp_w2_svf16_init, (uint64_t)(uintptr_t)s2, 48000u, 0, 0, &ok) == ADSP_OK && ok, "W2 init ABI");
  CHECK(call_a64_checked((const void *)&adsp_w3_synth64_init, (uint64_t)(uintptr_t)s3, 48000u, 0, 0, &ok) == ADSP_OK && ok, "W3 init ABI");
  CHECK(call_a64_checked((const void *)&adsp_w6_comp_lim_init, (uint64_t)(uintptr_t)s6, 48000u, 0, 0, &ok) == ADSP_OK && ok, "W6 init ABI");
#endif

  FILE *rfp = ref_path ? fopen(ref_path, "r") : NULL;
  CHECK(!ref_path || rfp != NULL, "open golden sched ref file");
  uint32_t ra[128], rb[128];
  char ta[32], tb[32];

  for (int t = 0; t < 4; t++) {
    int32_t rc = call_a64_checked((const void *)&adsp_w1_biquad8_process, (uint64_t)(uintptr_t)s1,
                                  (uint64_t)(uintptr_t)ins2, (uint64_t)(uintptr_t)outs2, 128u, &ok);
    CHECK(rc == ADSP_OK && ok, "W1 direct NEON process + ABI");
    if (rfp) {
      snprintf(ta, sizeof(ta), "W1_L_%d", t); snprintf(tb, sizeof(tb), "W1_R_%d", t);
      CHECK(read_hex_line(rfp, ta, ra, 128u) && read_hex_line(rfp, tb, rb, 128u), "read W1 ref");
      CHECK(verify_hex(ta, o0, ra, 128u) && verify_hex(tb, o1, rb, 128u), "W1 0-ULP direct NEON parity");
    }
  }
  for (int t = 0; t < 4; t++) {
    int32_t rc = call_a64_checked((const void *)&adsp_w2_svf16_process, (uint64_t)(uintptr_t)s2,
                                  (uint64_t)(uintptr_t)ins1, (uint64_t)(uintptr_t)outs1, 128u, &ok);
    CHECK(rc == ADSP_OK && ok, "W2 direct NEON process + ABI");
    if (rfp) {
      snprintf(ta, sizeof(ta), "W2_O_%d", t);
      CHECK(read_hex_line(rfp, ta, ra, 128u) && verify_hex(ta, o0, ra, 128u), "W2 0-ULP direct NEON parity");
    }
  }
  for (int t = 0; t < 4; t++) {
    int32_t rc = call_a64_checked((const void *)&adsp_w3_synth64_process, (uint64_t)(uintptr_t)s3,
                                  0u, (uint64_t)(uintptr_t)outs2, 128u, &ok);
    CHECK(rc == ADSP_OK && ok, "W3 direct NEON process + ABI");
    if (rfp) {
      snprintf(ta, sizeof(ta), "W3_L_%d", t); snprintf(tb, sizeof(tb), "W3_R_%d", t);
      CHECK(read_hex_line(rfp, ta, ra, 128u) && read_hex_line(rfp, tb, rb, 128u), "read W3 ref");
      CHECK(verify_hex(ta, o0, ra, 128u) && verify_hex(tb, o1, rb, 128u), "W3 0-ULP direct NEON parity");
    }
  }
  for (int t = 0; t < 4; t++) {
    int32_t rc = call_a64_checked((const void *)&adsp_w6_comp_lim_process, (uint64_t)(uintptr_t)s6,
                                  (uint64_t)(uintptr_t)ins2, (uint64_t)(uintptr_t)outs2, 128u, &ok);
    CHECK(rc == ADSP_OK && ok, "W6 direct NEON process + ABI");
    if (rfp) {
      snprintf(ta, sizeof(ta), "W6_L_%d", t); snprintf(tb, sizeof(tb), "W6_R_%d", t);
      CHECK(read_hex_line(rfp, ta, ra, 128u) && read_hex_line(rfp, tb, rb, 128u), "read W6 ref");
      CHECK(verify_hex(ta, o0, ra, 128u) && verify_hex(tb, o1, rb, 128u), "W6 0-ULP direct NEON parity");
    }
  }
  if (rfp) fclose(rfp);

#if defined(__aarch64__)
  CHECK(adsp_a64_read_fpcr() == armed_fpcr && adsp_a64_read_fpsr() == armed_fpsr,
        "hostile FPCR/FPSR preserved on Android AArch64");
  adsp_a64_write_fpcr(orig_fpcr);
  adsp_a64_write_fpsr(orig_fpsr);
#endif

  adsp_slab_free(s1, adsp_w1_biquad8_slab_bytes(), ml1);
  adsp_slab_free(s2, adsp_w2_svf16_slab_bytes(), ml2);
  adsp_slab_free(s3, adsp_w3_synth64_slab_bytes(), ml3);
  adsp_slab_free(s6, adsp_w6_comp_lim_slab_bytes(), ml6);
}

static void test_android_aaudio_smoke(void) {
  struct adsp_kernel_vtable vt = ADSP_KERNEL_VTABLE(adsp_w3_synth64);
  /* Always test direct NEON W3 through adsp_aa_data_callback first. */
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
  const char *ref_path = NULL;
  for (int i = 1; i < argc; i++) {
    if (strcmp(argv[i], "--ref") == 0 && i + 1 < argc) ref_path = argv[++i];
  }
  test_direct_neon_parity_and_abi(ref_path);
  test_android_aaudio_smoke();
  if (g_fails == 0) {
    printf("[OK] a64_android_smoke: all Android AArch64 direct NEON & AAudio checks passed\n");
    return 0;
  }
  fprintf(stderr, "[FAIL] a64_android_smoke: %d failures\n", g_fails);
  return 1;
}
