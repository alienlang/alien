/* tests/audio_rt/bridges/a64_smoke_native.h -- C ABI and SDK bindings for a64_smoke_driver.aln.
 * Compile this header as a translation unit. It owns the native register capture and the SDK types. */
#ifndef ALIEN_AUDIO_RT_A64_SMOKE_NATIVE_H
#define ALIEN_AUDIO_RT_A64_SMOKE_NATIVE_H
#ifdef ADSP_SMOKE_PROBE_X18
/* This fixture compiles only when the register allocator has x18 available. */
long smoke_probe_x18(long a) {
  __asm__ volatile("" : : "r"(a) : "x0", "x1", "x2", "x3", "x4", "x5", "x6", "x7", "x8", "x9", "x10", "x11",
    "x12", "x13", "x14", "x15", "x16", "x17", "x19", "x20", "x21", "x22", "x23", "x24", "x25", "x26", "x27",
    "x28", "x30");
  return 0;
}
#else
#if defined(__APPLE__)
#include <TargetConditionals.h>
#include <AudioToolbox/AudioToolbox.h>
#include "apple/adsp_coreaudio.h"
#if TARGET_OS_OSX
#include <signal.h>
#include <sys/time.h>
#include <sys/ucontext.h>
#endif
#else
#include "android/adsp_aaudio.h"
#ifdef __ANDROID__
#include <time.h>
_Static_assert(sizeof(struct timespec) == 16 && offsetof(struct timespec, tv_nsec) == 8, "Android timespec ABI");
#endif
#endif
#include "adsp_fp_a64.h"
#include "a64_smoke_s.h" /* Generated with --emit-header --emit-struct-defs from a64_smoke_s.aln. */
/* 1 for direct NEON kernels with a checked ABI; portable hosts call the C11 kernels directly. */
#if !defined(A64_SMOKE_NATIVE) && defined(__aarch64__) && (defined(__ANDROID__) || defined(__APPLE__))
#define A64_SMOKE_NATIVE 1
#elif !defined(A64_SMOKE_NATIVE)
#define A64_SMOKE_NATIVE 0
#endif
/* Pin adjacent words `a` and `b` of record `t` to byte offset `o`, the number the assembly below uses. */
#define A64_PIN(t, a, b, o) \
  _Static_assert(sizeof(((t *)0)->a) == 8 && offsetof(t, a) == (o) && \
                 sizeof(((t *)0)->b) == 8 && offsetof(t, b) == (o) + 8, #t "." #a "/" #b)
_Static_assert(sizeof(smokeregs) == 320 && sizeof(smokesaved) == 144 && offsetof(smokeregs, loaded) == 0 &&
               sizeof(((smokeregs *)0)->after) == 144 && offsetof(smokeregs, after) == 144, "smokeregs");
A64_PIN(smokesaved, x19, x20, 0); A64_PIN(smokesaved, x21, x22, 16); A64_PIN(smokesaved, x23, x24, 32);
A64_PIN(smokesaved, x25, x26, 48); A64_PIN(smokesaved, x27, x28, 64); A64_PIN(smokesaved, d8, d9, 80);
A64_PIN(smokesaved, d10, d11, 96); A64_PIN(smokesaved, d12, d13, 112); A64_PIN(smokesaved, d14, d15, 128);
A64_PIN(smokeregs, sp_before, sp_after, 288); A64_PIN(smokeregs, x18_before, x18_after, 304);
#if A64_SMOKE_NATIVE
/* `op` x19..x28 and d8..d15 at [b + o .. b + o + 144). */
#define A64_PAIR(op, r, b, o) op " " r ", [" b ", #" o "]\n"
#define A64_SAVED(op, b, o) \
  A64_PAIR(op, "x19, x20", b, o "+0") A64_PAIR(op, "x21, x22", b, o "+16") A64_PAIR(op, "x23, x24", b, o "+32") \
  A64_PAIR(op, "x25, x26", b, o "+48") A64_PAIR(op, "x27, x28", b, o "+64") A64_PAIR(op, "d8, d9", b, o "+80") \
  A64_PAIR(op, "d10, d11", b, o "+96") A64_PAIR(op, "d12, d13", b, o "+112") A64_PAIR(op, "d14, d15", b, o "+128")
/* Load the sentinels in `regs`, call `fn`, and capture what survived. The save area stays clear of the
 * 128-byte red zone. x18 is recorded and then put back, so a caller that keeps a value there survives. */
static __attribute__((noinline)) int32_t call_captured(const void *fn, uint64_t a0, uint64_t a1, uint64_t a2,
                                                       uint64_t a3, smokeregs *regs) {
  register uint64_t x0 __asm__("x0") = a0, x1 __asm__("x1") = a1, x2 __asm__("x2") = a2, x3 __asm__("x3") = a3;
  register const void *x9 __asm__("x9") = fn, *x10 __asm__("x10") = regs;
  __asm__ volatile(
    "sub sp, sp, #288\n" A64_SAVED("stp", "sp", "0") "str x10, [sp, #144]\n"
    "mov x11, sp\n" "str x11, [x10, #288]\n" "str x18, [x10, #304]\n" A64_SAVED("ldp", "x10", "0")
    "blr x9\n"
    "ldr x10, [sp, #144]\n" A64_SAVED("stp", "x10", "144") "mov x11, sp\n" "str x11, [x10, #296]\n"
    "str x18, [x10, #312]\n" "ldr x18, [x10, #304]\n" A64_SAVED("ldp", "sp", "0") "add sp, sp, #288\n"
    : "+r"(x0), "+r"(x1), "+r"(x2), "+r"(x3), "+r"(x9), "+r"(x10) :
    : "x4", "x5", "x6", "x7", "x8", "x11", "x12", "x13", "x14", "x15", "x16", "x17", "x30", "cc", "memory",
      "v0", "v1", "v2", "v3", "v4", "v5", "v6", "v7", "v16", "v17", "v18", "v19", "v20", "v21", "v22",
      "v23", "v24", "v25", "v26", "v27", "v28", "v29", "v30", "v31");
  return (int32_t)x0;
}
#endif
/* Make one plan call: init when `kind` is 0, else process. */
int32_t smoke_call(const struct adsp_kernel_vtable *k, int64_t kind, void *s, const float *const *in,
                         float *const *out, uint32_t n, smokeregs *regs) {
#if A64_SMOKE_NATIVE
  const void *fn = kind ? (const void *)k->process : (const void *)k->init;
  return call_captured(fn, (uintptr_t)s, kind ? (uintptr_t)in : n, (uintptr_t)out, kind ? n : 0, regs);
#else
  return (void)regs, kind ? k->process(s, in, out, n) : k->init(s, n);
#endif
}

ADSP_DECLARE_KERNEL(adsp_w1_biquad8);
ADSP_DECLARE_KERNEL(adsp_w2_svf16);
ADSP_DECLARE_KERNEL(adsp_w3_synth64);
ADSP_DECLARE_KERNEL(adsp_w6_comp_lim);

_Static_assert(ADSP_OK == 0 && ADSP_ERR_ARG == -2, "a64_smoke_s.aln plan return codes");
_Static_assert(sizeof(smokecall) == 64, "a64_smoke_s.aln plan entry");
A64_PIN(smokecall, kind, kernel, 0); A64_PIN(smokecall, arg, want, 16);
A64_PIN(smokecall, msg, dump0, 32); A64_PIN(smokecall, dump1, pad, 48);

const struct adsp_kernel_vtable *smoke_kernel(int32_t k) {
  static const struct adsp_kernel_vtable ks[] = {
    ADSP_KERNEL_VTABLE(adsp_w1_biquad8), ADSP_KERNEL_VTABLE(adsp_w2_svf16),
    ADSP_KERNEL_VTABLE(adsp_w3_synth64), ADSP_KERNEL_VTABLE(adsp_w6_comp_lim)
  };
  return &ks[k];
}

int32_t smoke_init(const struct adsp_kernel_vtable *k, void *p, uint32_t rate) { return k->init(p, rate); }
uint32_t smoke_slab_bytes(const struct adsp_kernel_vtable *k) { return k->slab_bytes(); }
uint32_t smoke_slab_align(const struct adsp_kernel_vtable *k) { return k->slab_align(); }
int32_t smoke_native(void) { return A64_SMOKE_NATIVE; }

uint64_t smoke_fpcr(void) {
#if A64_SMOKE_NATIVE
  return adsp_a64_read_fpcr();
#else
  return 0;
#endif
}
uint64_t smoke_fpsr(void) {
#if A64_SMOKE_NATIVE
  return adsp_a64_read_fpsr();
#else
  return 0;
#endif
}
void smoke_fp_write(uint64_t fpcr, uint64_t fpsr) {
#if A64_SMOKE_NATIVE
  adsp_a64_write_fpcr(fpcr);
  adsp_a64_write_fpsr(fpsr);
#else
  (void)fpcr; (void)fpsr;
#endif
}

/* Supply the real SDK ABI to the hosted driver. Unavailable operations have null slots.
 * sizes: kind, stats, platform ops, manager. fields: manager stats, ctx, unit/stream, min/max frames,
 * ops.user, ops.get_xrun_count, then the seven negotiated AAudio fields. */
struct smoke_sdk {
  uint32_t sizes[4], fields[14];
  void (*ops_init)(void), (*ops_destroy)(void);
  void (*mgr_init)(void), (*mgr_start)(void), (*mgr_stop)(void), (*mgr_destroy)(void);
};
_Static_assert(ADSP_SHIM_LAYOUT, "shim stats ABI");
_Static_assert(offsetof(struct smoke_sdk, ops_init) == 72 && sizeof(struct smoke_sdk) == 120,
               "a64_smoke_driver SDK descriptor");
#define FN(f) ((void (*)(void))(f))
#define MGR_FIELDS(p, unit) offsetof(struct adsp_##p##_manager, stats), \
  offsetof(struct adsp_##p##_manager, active_ctx), offsetof(struct adsp_##p##_manager, unit)
#define AA_INFO(f) offsetof(struct adsp_aa_manager, last_info.f)
const struct smoke_sdk *smoke_sdk(void) {
  static const struct smoke_sdk sdk = {
#if defined(__APPLE__) && TARGET_OS_OSX
    .sizes = {1, sizeof(struct adsp_shim_stats), sizeof(struct adsp_ca_platform_ops), sizeof(struct adsp_ca_manager)},
    .fields = {MGR_FIELDS(ca, active_unit)},
    .ops_init = FN(adsp_ca_apple_ops_init), .ops_destroy = FN(adsp_ca_apple_ops_destroy),
    .mgr_init = FN(adsp_ca_manager_init), .mgr_start = FN(adsp_ca_manager_start_or_restart),
    .mgr_stop = FN(adsp_ca_manager_stop), .mgr_destroy = FN(adsp_ca_manager_destroy)
#elif defined(__APPLE__)
    .sizes = {2, sizeof(struct adsp_shim_stats), sizeof(struct adsp_ca_platform_ops), 0},
    .ops_init = FN(adsp_ca_apple_ops_init), .ops_destroy = FN(adsp_ca_apple_ops_destroy)
#elif defined(__ANDROID__)
    .sizes = {3, sizeof(struct adsp_shim_stats), sizeof(struct adsp_aa_platform_ops), sizeof(struct adsp_aa_manager)},
    .fields = {MGR_FIELDS(aa, active_stream),
      offsetof(struct adsp_shim_stats, min_callback_frames), offsetof(struct adsp_shim_stats, max_callback_frames),
      offsetof(struct adsp_aa_platform_ops, user), offsetof(struct adsp_aa_platform_ops, get_xrun_count),
      AA_INFO(sample_rate), AA_INFO(channel_count), AA_INFO(buffer_capacity), AA_INFO(frames_per_burst),
      AA_INFO(performance_mode), AA_INFO(sharing_mode), AA_INFO(xrun_probe_result)},
    .ops_init = FN(adsp_aa_android_ops_init), .ops_destroy = FN(adsp_aa_android_ops_destroy),
    .mgr_init = FN(adsp_aa_manager_init), .mgr_start = FN(adsp_aa_manager_start_or_restart),
    .mgr_stop = FN(adsp_aa_manager_stop), .mgr_destroy = FN(adsp_aa_manager_destroy)
#else
    .sizes = {0, sizeof(struct adsp_shim_stats), 0, 0}
#endif
  };
  return &sdk;
}
#undef AA_INFO
#undef MGR_FIELDS
#undef FN

#if defined(__APPLE__) && TARGET_OS_OSX
int32_t smoke_mac_render(void *unit, float *left, float *right) {
  struct { AudioBufferList list; AudioBuffer right; } abl = {
    {2u, {{1u, 512u, left}}}, {1u, 512u, right}
  };
  _Static_assert(sizeof(abl) == offsetof(AudioBufferList, mBuffers) + 2u * sizeof(AudioBuffer),
                 "stereo list layout");
  AudioUnitRenderActionFlags flags = 0;
  const AudioTimeStamp ts = {.mSampleTime = 0.0, .mFlags = kAudioTimeStampSampleTimeValid};
  return AudioUnitRender((AudioUnit)unit, &flags, &ts, 0, 128u, &abl.list);
}
#else
int32_t smoke_mac_render(void *unit, float *left, float *right) {
  (void)unit; (void)left; (void)right;
  return -1;
}
#endif

#if defined(__APPLE__) && !TARGET_OS_OSX
_Static_assert(ADSP_CA_OK == 0 && ADSP_CA_ACTION_OUTPUT_IS_SILENCE == 16u, "CoreAudio callback ABI");
#elif !defined(__APPLE__)
_Static_assert(ADSP_AA_CONTINUE == 0, "AAudio success code");
#endif
void *smoke_ctx_create(const struct adsp_kernel_vtable *vt, void *slab, struct adsp_shim_stats *st) {
#if defined(__APPLE__) && TARGET_OS_OSX
  (void)vt; (void)slab; (void)st;
  return NULL;
#else
  adsp_shim_stats_init(st);
#if defined(__APPLE__)
  struct adsp_ca_ctx *ctx = adsp_ca_ctx_create(vt, slab, 48000u, 512u, 2u, 0u, st);
#else
  struct adsp_aa_ctx *ctx = adsp_aa_ctx_create(vt, slab, 48000u, 4096u, 2u, 0u, st);
#endif
  if (ctx) { adsp_gate_publish_ready(&ctx->gate); adsp_gate_open(&ctx->gate); }
  return ctx;
#endif
}
void smoke_ctx_destroy(void *ctx) {
#if defined(__APPLE__) && TARGET_OS_OSX
  (void)ctx;
#elif defined(__APPLE__)
  adsp_ca_ctx_destroy(ctx);
#else
  adsp_aa_ctx_destroy(ctx);
#endif
}
int32_t smoke_ctx_render(void *ctx, uint32_t *flags, float *left, float *right) {
#if defined(__APPLE__) && TARGET_OS_OSX
  (void)ctx; (void)flags; (void)left; (void)right;
  return -1;
#elif defined(__APPLE__)
  struct adsp_ca_buffer bs[2] = {{1u, 512u, left}, {1u, 512u, right}};
  struct adsp_ca_buffer_list bl = {2u, bs};
  return adsp_ca_render_callback(ctx, flags, NULL, 128u, NULL, &bl);
#else
  (void)flags; (void)right;
  return adsp_aa_data_callback(ctx, left, 128);
#endif
}

/* macOS SIGPROF must enter the zero-GC sampler directly. Clang reads the SDK's ucontext and
 * records the actual x29 frame of the C-ABI trampoline while it calls the NEON leaf. */
#if A64_SMOKE_NATIVE && defined(__APPLE__) && TARGET_OS_OSX
static volatile smokebt g_bt;
static struct sigaction g_old_sa;
_Static_assert(sizeof(smokebt) == 48 && _Alignof(smokebt) == 8, "smokebt words");
A64_PIN(smokebt, lo, hi, 0); A64_PIN(smokebt, caller, hits, 16); A64_PIN(smokebt, ok, bad, 32);

static void sigprof_fp_handler(int sig, siginfo_t *si, void *uctx) {
  (void)sig; (void)si;
  const ucontext_t *uc = uctx;
  if (!uc || !uc->uc_mcontext) return;
  const uint64_t fp = uc->uc_mcontext->__ss.__fp;
  adsp_s_smoke_bt_sample((uint8_t *)&g_bt, sizeof(g_bt), (int64_t)uc->uc_mcontext->__ss.__pc,
                         (int64_t)fp, (const uint8_t *)(uintptr_t)fp, 16);
}
void *smoke_bt_state(void) { return (void *)&g_bt; }
void *smoke_bt_process_addr(void) { return (void *)&adsp_w3_synth64_process; }
int32_t smoke_bt_install(void) {
  struct sigaction sa = {.sa_sigaction = sigprof_fp_handler, .sa_flags = SA_SIGINFO};
  return sigaction(SIGPROF, &sa, &g_old_sa);
}
int32_t smoke_bt_timer(int32_t on) {
  const struct itimerval itv = {{0, on ? 100 : 0}, {0, on ? 100 : 0}};
  return setitimer(ITIMER_PROF, &itv, NULL);
}
void smoke_bt_reset(void) { sigaction(SIGPROF, &g_old_sa, NULL); }
__attribute__((noinline)) int32_t smoke_bt_run(void *slab, float *const *outs, uint32_t reps) {
  g_bt.caller = (int64_t)(intptr_t)__builtin_frame_address(0);
  int32_t rc = ADSP_OK;
  for (uint32_t i = 0; i < reps && rc == ADSP_OK; i++) rc = adsp_w3_synth64_process(slab, NULL, outs, 128u);
  return rc;
}
#else
void *smoke_bt_state(void) { return NULL; }
void *smoke_bt_process_addr(void) { return NULL; }
int32_t smoke_bt_install(void) { return -1; }
int32_t smoke_bt_timer(int32_t on) { (void)on; return -1; }
void smoke_bt_reset(void) {}
int32_t smoke_bt_run(void *slab, float *const *outs, uint32_t reps) {
  (void)slab; (void)outs; (void)reps;
  return -1;
}
#endif

extern int32_t adsp_smoke_main(int32_t argc, const void *argv);
int main(int argc, char **argv) { return adsp_smoke_main(argc, argv); }
#endif
#endif /* ADSP_SMOKE_PROBE_X18 */
