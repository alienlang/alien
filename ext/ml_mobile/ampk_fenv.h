/* AMPK floating-point environment wrapper (docs/ALIEN-ML-MOBILE-DESIGN.md, Section 5.1). Every
 * executor entry point and every worker saves the caller's control and status registers, sets the
 * fixed contract values, and restores both before returning. */
#ifndef AMPK_FENV_H
#define AMPK_FENV_H

#include <stdint.h>

/* The caller's saved registers: FPCR and FPSR on AArch64, MXCSR on x86-64, nothing elsewhere. */
typedef struct {
    uint64_t control;
    uint64_t status;
} ampk_fenv_saved;

/* Run fn(ctx) inside the bracket and return its result: save the caller's environment, set the contract
 * values (FPCR = 0 on AArch64: round to nearest, no flush to zero, no default NaN, no traps; MXCSR = 0x1F80 on
 * x86-64), call fn out of line from this translation unit, then restore both registers exactly. All floating-
 * point work happens inside fn, whose code the caller's compiler cannot move across the switch (Section 5.1),
 * so every executor entry point runs through this. */
int ampk_fenv_call(int (*fn)(void *ctx), void *ctx);

/* The two halves of the bracket, for ampk_fenv_call and for tests that read the registers. Floating-point
 * work written between them in a caller may be scheduled across them by the caller's compiler; use
 * ampk_fenv_call for real work. */
void ampk_fenv_enter(ampk_fenv_saved *saved);

/* Restore exactly the environment that ampk_fenv_enter saved, status flags included. */
void ampk_fenv_leave(const ampk_fenv_saved *saved);

/* Read the current raw environment (for tests): control in *control, status in *status. */
void ampk_fenv_read(uint64_t *control, uint64_t *status);

#endif /* AMPK_FENV_H */
