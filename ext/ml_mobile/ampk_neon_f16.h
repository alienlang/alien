/* Shared AArch64 baseline ARMv8.0-A binary16-to-binary32 widening helpers (fcvtl).
 * Precondition: caller runs inside ampk_fenv_call (FPCR == 0; specifically FPCR.AHP == 0 and
 * FPCR.DN == 0, which control exponent-31 interpretation and NaN payload propagation in fcvtl;
 * FPCR.FZ16 does not affect fcvtl). Emits only baseline ARMv8-A fcvtl (zero FEAT_FP16 arithmetic). */
#ifndef AMPK_NEON_F16_H
#define AMPK_NEON_F16_H

#include <arm_neon.h>
#include <stdint.h>

#include "ampk_numerics.h"

/* Widen 4 little-endian binary16 values at an unaligned byte pointer to float32x4 via fcvtl. */
static inline float32x4_t ampk_neon_f16x4_to_f32x4(const uint8_t *p) {
    uint16_t tmp[4];
    AMPK_MEMCPY(tmp, p, 8);
    return vcvt_f32_f16(vreinterpret_f16_u16(vld1_u16(tmp)));
}

/* Widen one binary16 bit pattern to binary32 via baseline fcvtl (no FEAT_FP16 arithmetic). */
static inline float ampk_neon_f16_to_f32(uint16_t h) {
    return vgetq_lane_f32(vcvt_f32_f16(vreinterpret_f16_u16(vdup_n_u16(h))), 0);
}

#endif /* AMPK_NEON_F16_H */
