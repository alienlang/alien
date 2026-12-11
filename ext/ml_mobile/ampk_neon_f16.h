/* Shared AArch64 baseline ARMv8.0-A binary16 conversion helpers (fcvtl / fcvtn).
 * Precondition: caller runs inside ampk_fenv_call (FPCR == 0; specifically FPCR.AHP == 0,
 * FPCR.DN == 0, FPCR.RMode == 0 RNE, and FPCR.FZ16 == 0). Emits only baseline ARMv8-A
 * fcvtl/fcvtn (zero FEAT_FP16 arithmetic). */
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

/* Narrow n binary32 values to little-endian binary16 via baseline ARMv8-A fcvtn (RNE, 0-ULP
 * bit-exact with ampk_f32_to_f16 for all finite in-range values). Rejects NaN, +-Inf, and
 * binary16 overflow (|x| >= 65520, i.e. raw |bits| >= 0x477FF000) on raw input bits BEFORE fcvtn
 * AND rejects any 0x7C00 exponent AFTER fcvtn so FPCR.AHP/RZ/RP/RM/FZ/DN can never silently
 * accept NaN or overflow even without an ampk_fenv_call bracket (defense in depth). */
static inline int ampk_neon_store_f16_row(const float *src, uint8_t *dst, uint32_t n) {
    uint32_t j = 0u;
    const uint32x4_t abs_mask = vdupq_n_u32(0x7FFFFFFFu);
    const uint32x4_t ovf_lim = vdupq_n_u32(0x477FF000u);
    const uint16x4_t exp_mask = vdup_n_u16(0x7C00u);
    for (; j + 4u <= n; j += 4u) {
        float32x4_t vx = vld1q_f32(src + j);
        uint32x4_t bad_in = vcgeq_u32(vandq_u32(vreinterpretq_u32_f32(vx), abs_mask), ovf_lim);
        if (__builtin_expect(vmaxvq_u32(bad_in) != 0u, 0)) {
            return AMPK_ERR_NONFINITE;
        }
        uint16x4_t h4 = vreinterpret_u16_f16(vcvt_f16_f32(vx));
        uint16x4_t bad_out = vceq_u16(vand_u16(h4, exp_mask), exp_mask);
        if (__builtin_expect(vget_lane_u64(vreinterpret_u64_u16(bad_out), 0) != 0u, 0)) {
            return AMPK_ERR_NONFINITE;
        }
        uint16_t tmp[4];
        vst1_u16(tmp, h4);
        AMPK_MEMCPY(dst + 2u * j, tmp, 8u);
    }
    for (; j < n; j++) {
        uint16_t h = ampk_f32_to_f16(src[j]);
        if ((h & 0x7C00u) == 0x7C00u) return AMPK_ERR_NONFINITE;
        ampk_store_u16(dst + 2u * j, h);
    }
    return AMPK_OK;
}

#endif /* AMPK_NEON_F16_H */
