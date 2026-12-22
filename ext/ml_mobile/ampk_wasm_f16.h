/* Shared WebAssembly SIMD128 f16 <-> f32 helpers (bit-exact across all 65,536 binary16 encodings,
 * zero relaxed-SIMD opcodes). */
#ifndef AMPK_WASM_F16_H
#define AMPK_WASM_F16_H

#include <stdint.h>
#include <wasm_simd128.h>

#include "ampk_numerics.h"

#if defined(__clang__)
#define AMPK_WASM_F16_COLD __attribute__((noinline, minsize, unused))
#else
#define AMPK_WASM_F16_COLD __attribute__((noinline, unused))
#endif

/* Finish one 4-lane slow path given pre-extended (h, ax, non_norm, is_sub) u32x4 vectors. */
static inline __attribute__((always_inline)) v128_t ampk_wasm_f16x4_slow_half(
    v128_t h, v128_t ax, v128_t non_norm, v128_t is_sub) {
    const v128_t bias = wasm_i32x4_splat(0x38000000), smask = wasm_i32x4_splat((int32_t)0x80000000u);
    v128_t norm = wasm_i32x4_add(wasm_i32x4_shl(ax, 13), wasm_i32x4_add(bias, wasm_v128_and(non_norm, bias)));
    v128_t sub = wasm_f32x4_mul(wasm_f32x4_convert_i32x4(ax), wasm_f32x4_splat(0x1.0p-24f));
    return wasm_v128_or(wasm_v128_and(h, smask), wasm_v128_bitselect(sub, norm, is_sub));
}

/* Shared cold branchless SIMD128 fallback for +-0.0/subnormal/Inf/NaN lanes. */
AMPK_WASM_F16_COLD
static v128_t ampk_wasm_f16x4_slow_u32(v128_t h4) {
    const v128_t bias = wasm_i32x4_splat(0x38000000);
    v128_t ax = wasm_v128_and(h4, wasm_i32x4_splat(0x7FFF));
    v128_t t = wasm_i32x4_sub(ax, wasm_i32x4_splat(0x0400));
    v128_t non_norm = wasm_u32x4_ge(t, wasm_i32x4_splat(0x7800));
    v128_t norm = wasm_i32x4_add(wasm_i32x4_shl(ax, 13), wasm_i32x4_add(bias, wasm_v128_and(non_norm, bias)));
    v128_t sub = wasm_f32x4_mul(wasm_f32x4_convert_i32x4(ax), wasm_f32x4_splat(0x1.0p-24f));
    return wasm_v128_or(wasm_i32x4_shl(wasm_v128_xor(h4, ax), 16),
                        wasm_v128_bitselect(sub, norm, wasm_i32x4_shr(t, 31)));
}

/* Slim SIMD128 f16x4 -> f32x4 from u32x4 lanes ([0, 0xFFFF]): 4-op normal hot path + cold fallback. */
static inline v128_t ampk_wasm_f16x4_from_u32x4(v128_t h4) {
    v128_t ax = wasm_v128_and(h4, wasm_i32x4_splat(0x7FFF));
    v128_t non_norm = wasm_u32x4_ge(wasm_i32x4_sub(ax, wasm_i32x4_splat(0x0400)), wasm_i32x4_splat(0x7800));
    if (__builtin_expect(wasm_v128_any_true(non_norm), 0)) return ampk_wasm_f16x4_slow_u32(h4);
    return wasm_v128_or(wasm_i32x4_shl(wasm_v128_xor(h4, ax), 16),
                        wasm_i32x4_add(wasm_i32x4_shl(ax, 13), wasm_i32x4_splat(0x38000000)));
}

static inline v128_t ampk_wasm_f16x4_to_f32x4(const uint8_t *p) {
    return ampk_wasm_f16x4_from_u32x4(wasm_u32x4_extend_low_u16x8(wasm_v128_load64_zero(p)));
}

/* Normal-lane f16x8 -> two f32x4 hot path shared by leaf and compact wideners. */
static inline __attribute__((always_inline)) void ampk_wasm_f16x8_fast_norm(v128_t h8, v128_t *out0, v128_t *out1) {
    const v128_t bias = wasm_i32x4_splat(0x38000000), mask = wasm_i32x4_splat((int32_t)0x8FFFFFFFu);
    *out0 = wasm_i32x4_add(wasm_v128_and(wasm_i32x4_shl(wasm_i32x4_extend_low_i16x8(h8), 13), mask), bias);
    *out1 = wasm_i32x4_add(wasm_v128_and(wasm_i32x4_shl(wasm_i32x4_extend_high_i16x8(h8), 13), mask), bias);
}

/* 100% leaf SIMD128 f16x8 -> two f32x4 (zero calls/spills in -Oz F16 GEMM). */
static inline __attribute__((always_inline)) void ampk_wasm_f16x8_from_v128(v128_t h8, v128_t *out0, v128_t *out1) {
    v128_t ax8 = wasm_v128_and(h8, wasm_i16x8_splat(0x7FFF));
    v128_t t8 = wasm_i16x8_sub(ax8, wasm_i16x8_splat(0x0400));
    v128_t nn = wasm_u16x8_ge(t8, wasm_i16x8_splat(0x7800));
    if (__builtin_expect(wasm_v128_any_true(nn), 0)) {
        v128_t sub8 = wasm_i16x8_shr(t8, 15);
        *out0 = ampk_wasm_f16x4_slow_half(wasm_i32x4_extend_low_i16x8(h8), wasm_u32x4_extend_low_u16x8(ax8),
                                          wasm_i32x4_extend_low_i16x8(nn), wasm_i32x4_extend_low_i16x8(sub8));
        *out1 = ampk_wasm_f16x4_slow_half(wasm_i32x4_extend_high_i16x8(h8), wasm_u32x4_extend_high_u16x8(ax8),
                                          wasm_i32x4_extend_high_i16x8(nn), wasm_i32x4_extend_high_i16x8(sub8));
        return;
    }
    ampk_wasm_f16x8_fast_norm(h8, out0, out1);
}

/* Compact SIMD128 f16x8 -> two f32x4 for cold/non-leaf callers (4-op normal path + cold fallback). */
static inline void ampk_wasm_f16x8_from_v128_compact(v128_t h8, v128_t *out0, v128_t *out1) {
    v128_t ax8 = wasm_v128_and(h8, wasm_i16x8_splat(0x7FFF));
    v128_t nn = wasm_u16x8_ge(wasm_i16x8_sub(ax8, wasm_i16x8_splat(0x0400)), wasm_i16x8_splat(0x7800));
    if (__builtin_expect(wasm_v128_any_true(nn), 0)) {
        *out0 = ampk_wasm_f16x4_slow_u32(wasm_u32x4_extend_low_u16x8(h8));
        *out1 = ampk_wasm_f16x4_slow_u32(wasm_u32x4_extend_high_u16x8(h8));
        return;
    }
    ampk_wasm_f16x8_fast_norm(h8, out0, out1);
}

static inline void ampk_wasm_f16x8_to_f32x4x2_compact(const uint8_t *p, v128_t *out0, v128_t *out1) {
    ampk_wasm_f16x8_from_v128_compact(wasm_v128_load(p), out0, out1);
}

static inline __attribute__((always_inline)) void ampk_wasm_f16x8_to_f32x4x2(const uint8_t *p, v128_t *out0, v128_t *out1) {
    ampk_wasm_f16x8_from_v128(wasm_v128_load(p), out0, out1);
}

AMPK_WASM_F16_COLD
static int ampk_wasm_f32_to_f16_slow_n(const float *src, uint8_t *dst, uint32_t count) {
    for (uint32_t k = 0u; k < count; k++) {
        uint16_t h = ampk_f32_to_f16(src[k]);
        if ((h & 0x7C00u) == 0x7C00u) return AMPK_ERR_NONFINITE;
        ampk_store_u16(dst + 2u * k, h);
    }
    return AMPK_OK;
}

/* Fast SIMD128 f32 -> f16 row store for normal binary16 and +-0.0 (exact scalar fallback otherwise). */
static inline int ampk_wasm_store_f16_row(const float *src, uint8_t *dst, uint32_t n) {
    uint32_t j = 0u;
    const v128_t abs_mask = wasm_i32x4_splat(0x7FFFFFFF), min_norm = wasm_i32x4_splat(0x38800000);
    const v128_t norm_span = wasm_i32x4_splat(0x0EFFF000), bias = wasm_i32x4_splat(0x38000000);
    const v128_t rbase = wasm_i32x4_splat(0x0FFF), one = wasm_i32x4_splat(1);
    const v128_t zero = wasm_i32x4_splat(0), smask = wasm_i32x4_splat(0x8000);
    for (; j + 4u <= n; j += 4u) {
        v128_t x = wasm_v128_load(src + j), ax = wasm_v128_and(x, abs_mask);
        v128_t is_zero = wasm_i32x4_eq(ax, zero);
        v128_t non_norm = wasm_u32x4_ge(wasm_i32x4_sub(ax, min_norm), norm_span);
        if (__builtin_expect(wasm_v128_any_true(wasm_v128_andnot(non_norm, is_zero)), 0)) {
            int rc = ampk_wasm_f32_to_f16_slow_n(src + j, dst + 2u * j, 4u);
            if (rc != AMPK_OK) return rc;
            continue;
        }
        v128_t lsb = wasm_v128_and(wasm_u32x4_shr(ax, 13), one);
        v128_t mag = wasm_v128_andnot(
            wasm_u32x4_shr(wasm_i32x4_add(wasm_i32x4_sub(ax, bias), wasm_i32x4_add(rbase, lsb)), 13), is_zero);
        v128_t h32 = wasm_v128_or(wasm_v128_and(wasm_u32x4_shr(x, 16), smask), mag);
        wasm_v128_store64_lane(dst + 2u * j, wasm_u16x8_narrow_i32x4(h32, h32), 0);
    }
    return (j < n) ? ampk_wasm_f32_to_f16_slow_n(src + j, dst + 2u * j, n - j) : AMPK_OK;
}

#endif /* AMPK_WASM_F16_H */
