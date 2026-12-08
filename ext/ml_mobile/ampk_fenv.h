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

/* Save the caller's environment into *saved and set the contract values: FPCR = 0 on AArch64
 * (round to nearest, no flush to zero, no default NaN, no traps), MXCSR = 0x1F80 on x86-64. */
void ampk_fenv_enter(ampk_fenv_saved *saved);

/* Restore exactly the environment that ampk_fenv_enter saved, status flags included. */
void ampk_fenv_leave(const ampk_fenv_saved *saved);

/* Read the current raw environment (for tests): control in *control, status in *status. */
void ampk_fenv_read(uint64_t *control, uint64_t *status);

#endif /* AMPK_FENV_H */
