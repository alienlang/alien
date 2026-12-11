/* AMPK floating-point environment save, set and restore (docs/ALIEN-ML-MOBILE-DESIGN.md, Section 5.1).
 * This translation unit is compiled with -frounding-math; Clang also sees FENV_ACCESS. The register
 * writes sit behind compiler barriers, and callers reach these functions across a translation-unit
 * boundary that link-time optimization never crosses (every ml_mobile unit builds with -fno-lto), so no
 * floating-point work moves across them. */
#if defined(__clang__) && !defined(__wasm__)
#pragma STDC FENV_ACCESS ON
#endif

#include "ampk_fenv.h"

#define AMPK_BARRIER() __asm__ __volatile__("" ::: "memory")

#if defined(__aarch64__)

static uint64_t read_fpcr(void) {
    uint64_t v;
    __asm__ __volatile__("mrs %0, fpcr" : "=r"(v));
    return v;
}

static uint64_t read_fpsr(void) {
    uint64_t v;
    __asm__ __volatile__("mrs %0, fpsr" : "=r"(v));
    return v;
}

static void write_fpcr(uint64_t v) {
    __asm__ __volatile__("msr fpcr, %0" ::"r"(v) : "memory");
}

static void write_fpsr(uint64_t v) {
    __asm__ __volatile__("msr fpsr, %0" ::"r"(v) : "memory");
}

void ampk_fenv_enter(ampk_fenv_saved *saved) {
    AMPK_BARRIER();
    saved->control = read_fpcr();
    saved->status = read_fpsr();
    if (saved->control != 0u) write_fpcr(0u);
    AMPK_BARRIER();
}

void ampk_fenv_leave(const ampk_fenv_saved *saved) {
    AMPK_BARRIER();
    if (read_fpcr() != saved->control) write_fpcr(saved->control);
    if (read_fpsr() != saved->status) write_fpsr(saved->status);
    AMPK_BARRIER();
}

void ampk_fenv_read(uint64_t *control, uint64_t *status) {
    AMPK_BARRIER();
    *control = read_fpcr();
    *status = read_fpsr();
}

#elif defined(__x86_64__)

static uint32_t read_mxcsr(void) {
    uint32_t v;
    __asm__ __volatile__("stmxcsr %0" : "=m"(v));
    return v;
}

static void write_mxcsr(uint32_t v) {
    __asm__ __volatile__("ldmxcsr %0" ::"m"(v) : "memory");
}

void ampk_fenv_enter(ampk_fenv_saved *saved) {
    AMPK_BARRIER();
    saved->control = read_mxcsr();
    saved->status = 0;
    if ((uint32_t)saved->control != 0x1F80u) write_mxcsr(0x1F80u);
    AMPK_BARRIER();
}

void ampk_fenv_leave(const ampk_fenv_saved *saved) {
    AMPK_BARRIER();
    if (read_mxcsr() != (uint32_t)saved->control) write_mxcsr((uint32_t)saved->control);
    AMPK_BARRIER();
}

void ampk_fenv_read(uint64_t *control, uint64_t *status) {
    AMPK_BARRIER();
    *control = read_mxcsr();
    *status = 0;
}

#elif defined(__wasm__)

/* WebAssembly has no floating-point environment to switch. */
void ampk_fenv_enter(ampk_fenv_saved *saved) {
    saved->control = 0;
    saved->status = 0;
}

void ampk_fenv_leave(const ampk_fenv_saved *saved) {
    (void)saved;
}

void ampk_fenv_read(uint64_t *control, uint64_t *status) {
    *control = 0;
    *status = 0;
}

#else
#error "ampk_fenv.c supports AArch64, x86-64 and WebAssembly only"
#endif

int ampk_fenv_call(int (*fn)(void *ctx), void *ctx) {
    ampk_fenv_saved env;
    ampk_fenv_enter(&env);
    int rc = fn(ctx);
    ampk_fenv_leave(&env);
    return rc;
}
