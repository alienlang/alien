/* AArch64 Advanced SIMD helpers of ampk_tier_i8mm.c (docs/ALIEN-ML-MOBILE-DESIGN.md, Sections 4.3 and 7.1). The kernels
 * of the NEON and DotProd tiers are Typed Alien-S, in ext/ml_mobile/neon. */
#ifndef AMPK_NEON_IMPL_H
#define AMPK_NEON_IMPL_H

#include <arm_neon.h>
#include "ampk_kernels.h"

#define AMPK_NEON_NOINLINE __attribute__((noinline))
#define AMPK_NEON_INLINE static inline __attribute__((always_inline))
#if defined(__clang__)
#define AMPK_NEON_COLD __attribute__((minsize))
#define AMPK_NEON_COLD_NOINLINE __attribute__((noinline, minsize))
#define AMPK_NEON_NOUNROLL _Pragma("clang loop unroll(disable)")
#define AMPK_NEON_UNROLL_FULL _Pragma("clang loop unroll(full)")
#else
#define AMPK_NEON_COLD
#define AMPK_NEON_COLD_NOINLINE __attribute__((noinline))
#define AMPK_NEON_NOUNROLL
#define AMPK_NEON_UNROLL_FULL
#endif

/* Shared AArch64 baseline ARMv8.0-A binary16 helpers (fcvtl/fcvtn, zero FEAT_FP16 arith).
 * Precondition: caller runs inside ampk_fenv_call (FPCR == 0: AHP/DN/RMode/FZ16 all 0). */
AMPK_NEON_INLINE float32x4_t ampk_neon_f16x4_to_f32x4(const uint8_t *p) {
    uint16_t tmp[4]; AMPK_MEMCPY(tmp, p, 8);
    return vcvt_f32_f16(vreinterpret_f16_u16(vld1_u16(tmp)));
}
AMPK_NEON_INLINE float ampk_neon_f16_to_f32(uint16_t h) {
    return vgetq_lane_f32(vcvt_f32_f16(vreinterpret_f16_u16(vdup_n_u16(h))), 0);
}
AMPK_NEON_INLINE int8x16_t ampk_neon_ld_s8(const uint8_t *p) { return vld1q_s8((const int8_t *)(p)); }
AMPK_NEON_INLINE uint16_t n_ld_u16(const uint8_t *p) { uint16_t v; AMPK_MEMCPY(&v, p, 2); return v; }
AMPK_NEON_INLINE uint32_t n_ld_u32(const uint8_t *p) { uint32_t v; AMPK_MEMCPY(&v, p, 4); return v; }
AMPK_NEON_INLINE float32x4_t ampk_neon_f16x4_ptrs(const uint8_t *p0, const uint8_t *p1, const uint8_t *p2, const uint8_t *p3) {
    uint16x4_t v = vset_lane_u16(n_ld_u16(p0), vdup_n_u16(0), 0);
    v = vset_lane_u16(n_ld_u16(p1), v, 1); v = vset_lane_u16(n_ld_u16(p2), v, 2);
    return vcvt_f32_f16(vreinterpret_f16_u16(vset_lane_u16(n_ld_u16(p3), v, 3)));
}
AMPK_NEON_INLINE uint32x4_t n_u32x4_ptrs(const uint8_t *p0, const uint8_t *p1, const uint8_t *p2, const uint8_t *p3) {
    uint32x4_t v = vsetq_lane_u32(n_ld_u32(p0), vdupq_n_u32(0), 0);
    v = vsetq_lane_u32(n_ld_u32(p1), v, 1); v = vsetq_lane_u32(n_ld_u32(p2), v, 2);
    return vsetq_lane_u32(n_ld_u32(p3), v, 3);
}
AMPK_NEON_INLINE void ampk_neon_q4k_load_dm(const uint8_t *h0, const uint8_t *h1, const uint8_t *h2, const uint8_t *h3, float32x4_t *vdw, float32x4_t *vdm) {
    uint32x4_t d = n_u32x4_ptrs(h0, h1, h2, h3);
    *vdw = vcvt_f32_f16(vreinterpret_f16_u16(vmovn_u32(d))); *vdm = vcvt_f32_f16(vreinterpret_f16_u16(vshrn_n_u32(d, 16)));
}
AMPK_NEON_INLINE int32x4_t ampk_neon_sum4_s8x16(int8x16_t x0, int8x16_t x1, int8x16_t x2, int8x16_t x3) {
    return vpaddq_s32(vpaddlq_s16(vpaddq_s16(vpaddlq_s8(x0), vpaddlq_s8(x1))), vpaddlq_s16(vpaddq_s16(vpaddlq_s8(x2), vpaddlq_s8(x3))));
}
AMPK_NEON_INLINE void ampk_neon_pf4(const uint8_t *p, size_t rs, size_t off2) {
    if (off2) {
        const uint8_t *p1 = p + rs, *p2 = p1 + rs, *p3 = p2 + rs;
        __builtin_prefetch(p, 0, 0); __builtin_prefetch(p + off2, 0, 0); __builtin_prefetch(p1, 0, 0); __builtin_prefetch(p1 + off2, 0, 0);
        __builtin_prefetch(p2, 0, 0); __builtin_prefetch(p2 + off2, 0, 0); __builtin_prefetch(p3, 0, 0); __builtin_prefetch(p3 + off2, 0, 0);
    } else { __builtin_prefetch(p, 0, 0); __builtin_prefetch(p + rs, 0, 0); __builtin_prefetch(p + 2u * rs, 0, 0); __builtin_prefetch(p + 3u * rs, 0, 0); }
}

#endif /* AMPK_NEON_IMPL_H */
