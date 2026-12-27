/* tests/audio_rt/bridges/a64_smoke_native.h -- kernel-call ABI capture shared by a64_mac_smoke.c and
 * a64_android_smoke.c. Sentinels, record layout, and verdicts: tests/audio_rt/compiler/a64_smoke_s.aln. */
#ifndef ALIEN_AUDIO_RT_A64_SMOKE_NATIVE_H
#define ALIEN_AUDIO_RT_A64_SMOKE_NATIVE_H
#include "native/adsp_gate.h"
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
static int32_t cert_call(const struct adsp_kernel_vtable *k, int64_t kind, void *s, const float *const *in,
                         float *const *out, uint32_t n, smokeregs *regs) {
#if A64_SMOKE_NATIVE
  const void *fn = kind ? (const void *)k->process : (const void *)k->init;
  return call_captured(fn, (uintptr_t)s, kind ? (uintptr_t)in : n, (uintptr_t)out, kind ? n : 0, regs);
#else
  return (void)regs, kind ? k->process(s, in, out, n) : k->init(s, n);
#endif
}
#endif
