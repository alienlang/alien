/* Shared AArch64 baseline ARMv8.0-A binary16 helpers (fcvtl/fcvtn, zero FEAT_FP16 arith).
 * Precondition: caller runs inside ampk_fenv_call (FPCR == 0: AHP/DN/RMode/FZ16 all 0). */
#ifndef AMPK_NEON_F16_H
#define AMPK_NEON_F16_H

#include <arm_neon.h>
#include <stdint.h>
#include "ampk_numerics.h"
static inline float32x4_t ampk_neon_f16x4_to_f32x4(const uint8_t *p) {
    uint16_t tmp[4]; AMPK_MEMCPY(tmp, p, 8);
    return vcvt_f32_f16(vreinterpret_f16_u16(vld1_u16(tmp)));
}
static inline float ampk_neon_f16_to_f32(uint16_t h) {
    return vgetq_lane_f32(vcvt_f32_f16(vreinterpret_f16_u16(vdup_n_u16(h))), 0);
}
#endif /* AMPK_NEON_F16_H */
