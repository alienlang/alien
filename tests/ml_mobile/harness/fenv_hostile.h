/* Raw floating-point environment writes for the ml_mobile tests: a caller environment the executor
 * must neutralize inside its bracket and restore exactly afterwards (docs/ALIEN-ML-MOBILE-DESIGN.md,
 * Sections 5.1 and 10.2). Test-only; the executor itself goes through ampk_fenv.c. */
#ifndef FENV_HOSTILE_H
#define FENV_HOSTILE_H

#include <stdint.h>

#if defined(__aarch64__)
/* FPCR = 0 inside the bracket. */
#define HX_CONTRACT_CONTROL 0u
/* FZ, round toward zero, DN and AHP; sticky IXC, UFC, IDC and QC. */
#define HX_HOSTILE_CONTROL ((1u << 24) | (3u << 22) | (1u << 25) | (1u << 26))
#define HX_HOSTILE_STATUS ((1u << 4) | (1u << 3) | (1u << 7) | (1u << 27))

static inline void hx_fenv_set(uint64_t control, uint64_t status) {
    __asm__ __volatile__("msr fpcr, %0" ::"r"(control) : "memory");
    __asm__ __volatile__("msr fpsr, %0" ::"r"(status) : "memory");
}
#elif defined(__x86_64__)
/* MXCSR = 0x1F80 inside the bracket. */
#define HX_CONTRACT_CONTROL 0x1F80u
/* Round toward zero, FTZ and DAZ; sticky OE, UE and PE. The status lives in MXCSR too. */
#define HX_HOSTILE_CONTROL (0x1F80u | 0x6000u | 0x8000u | 0x0040u | 0x0038u)
#define HX_HOSTILE_STATUS 0u

static inline void hx_fenv_set(uint64_t control, uint64_t status) {
    uint32_t v = (uint32_t)control;
    (void)status;
    __asm__ __volatile__("ldmxcsr %0" ::"m"(v) : "memory");
}
#else
#define HX_NO_FENV 1
#define HX_CONTRACT_CONTROL 0u
#define HX_HOSTILE_CONTROL 0u
#define HX_HOSTILE_STATUS 0u
static inline void hx_fenv_set(uint64_t c, uint64_t s) { (void)c; (void)s; }
#endif

#ifdef HX_BRACKET_IMPL
#include "ampk_fenv.h"
_Static_assert(sizeof(ampk_fenv_saved) == 16 && _Alignof(ampk_fenv_saved) <= 8, "rt_fenv_bracket saved state");
void hx_set_hostile(void) { hx_fenv_set(HX_HOSTILE_CONTROL, HX_HOSTILE_STATUS); }
void hx_reset(void) { hx_fenv_set(HX_CONTRACT_CONTROL, 0); }
void hx_set_mode(uint64_t mode) { hx_fenv_set(mode, 0); }
#endif

#endif /* FENV_HOSTILE_H */
