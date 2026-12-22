/* AMPK FP environment save/set/restore (Section 5.1); compiled with -frounding-math (-fno-lto). */
#if defined(__clang__) && !defined(__wasm__)
#pragma STDC FENV_ACCESS ON
#endif
#include "ampk_fenv.h"
#define AMPK_BARRIER() __asm__ __volatile__("" ::: "memory")
#if defined(__aarch64__)
static uint64_t rd_fpcr(void) { uint64_t v; __asm__ __volatile__("mrs %0, fpcr" : "=r"(v)); return v; }
static uint64_t rd_fpsr(void) { uint64_t v; __asm__ __volatile__("mrs %0, fpsr" : "=r"(v)); return v; }
static void wr_fpcr(uint64_t v) { __asm__ __volatile__("msr fpcr, %0" ::"r"(v) : "memory"); }
static void wr_fpsr(uint64_t v) { __asm__ __volatile__("msr fpsr, %0" ::"r"(v) : "memory"); }
void ampk_fenv_enter(ampk_fenv_saved *s) { AMPK_BARRIER(); s->control = rd_fpcr(); s->status = rd_fpsr(); if (s->control) wr_fpcr(0u); AMPK_BARRIER(); }
void ampk_fenv_leave(const ampk_fenv_saved *s) { AMPK_BARRIER(); if (rd_fpcr() != s->control) wr_fpcr(s->control); if (rd_fpsr() != s->status) wr_fpsr(s->status); AMPK_BARRIER(); }
void ampk_fenv_read(uint64_t *c, uint64_t *st) { AMPK_BARRIER(); *c = rd_fpcr(); *st = rd_fpsr(); }
#elif defined(__x86_64__)
static uint32_t rd_mxcsr(void) { uint32_t v; __asm__ __volatile__("stmxcsr %0" : "=m"(v)); return v; }
static void wr_mxcsr(uint32_t v) { __asm__ __volatile__("ldmxcsr %0" ::"m"(v) : "memory"); }
void ampk_fenv_enter(ampk_fenv_saved *s) { AMPK_BARRIER(); s->control = rd_mxcsr(); s->status = 0; if ((uint32_t)s->control != 0x1F80u) wr_mxcsr(0x1F80u); AMPK_BARRIER(); }
void ampk_fenv_leave(const ampk_fenv_saved *s) { AMPK_BARRIER(); if (rd_mxcsr() != (uint32_t)s->control) wr_mxcsr((uint32_t)s->control); AMPK_BARRIER(); }
void ampk_fenv_read(uint64_t *c, uint64_t *st) { AMPK_BARRIER(); *c = rd_mxcsr(); *st = 0; }
#elif defined(__wasm__)
void ampk_fenv_enter(ampk_fenv_saved *s) { s->control = s->status = 0; }
void ampk_fenv_leave(const ampk_fenv_saved *s) { (void)s; }
void ampk_fenv_read(uint64_t *c, uint64_t *st) { *c = *st = 0; }
#else
#error "ampk_fenv.c supports AArch64, x86-64 and WebAssembly only"
#endif
int ampk_fenv_call(int (*fn)(void *ctx), void *ctx) { ampk_fenv_saved e; ampk_fenv_enter(&e); int rc = fn(ctx); ampk_fenv_leave(&e); return rc; }
