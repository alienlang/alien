/* Shared WebAssembly SIMD128 binary16-to-binary32 widening helper (bit-exact across all 65,536
 * binary16 encodings: normal and +-0.0 lanes stay on the fast SIMD path; subnormal/inf/NaN lanes
 * fall back to exact scalar ampk_f16_to_f32). Zero relaxed-SIMD opcodes. */
#ifndef AMPK_WASM_F16_H
#define AMPK_WASM_F16_H

#include <stdint.h>
#include <wasm_simd128.h>

#include "ampk_numerics.h"

/* Cold fallback for subnormal/inf/NaN binary16 lanes in ampk_wasm_f16x4_to_f32x4. */
__attribute__((noinline, unused))
static v128_t ampk_wasm_f16x4_slow(const uint8_t *p) {
    return wasm_f32x4_make(
        ampk_f16_to_f32(ampk_load_u16(p)),
        ampk_f16_to_f32(ampk_load_u16(p + 2u)),
        ampk_f16_to_f32(ampk_load_u16(p + 4u)),
        ampk_f16_to_f32(ampk_load_u16(p + 6u)));
}

/* Fast SIMD128 f16x4 -> f32x4 for normal and +-0.0 lanes (exact fallback for subnormal/inf/NaN). */
static inline v128_t ampk_wasm_f16x4_to_f32x4(const uint8_t *p) {
    v128_t h4 = wasm_u32x4_extend_low_u16x8(wasm_v128_load64_zero(p));
    v128_t ax = wasm_v128_and(h4, wasm_i32x4_splat(0x7FFF));
    v128_t is_zero = wasm_i32x4_eq(ax, wasm_i32x4_splat(0));
    v128_t non_norm = wasm_u32x4_ge(wasm_i32x4_sub(ax, wasm_i32x4_splat(0x0400)),
                                    wasm_i32x4_splat(0x7800));
    if (__builtin_expect(wasm_v128_any_true(wasm_v128_andnot(non_norm, is_zero)), 0)) {
        return ampk_wasm_f16x4_slow(p);
    }
    v128_t mag = wasm_v128_andnot(
        wasm_i32x4_shl(wasm_i32x4_add(ax, wasm_i32x4_splat(0x1C000)), 13), is_zero);
    v128_t sign = wasm_i32x4_shl(wasm_v128_and(h4, wasm_i32x4_splat(0x8000)), 16);
    return wasm_v128_or(sign, mag);
}

/* Fast SIMD128 f16x8 -> two f32x4 for normal and +-0.0 lanes (one 8-lane check, exact fallback for
 * subnormal/inf/NaN). Zero relaxed-SIMD opcodes. */
static inline void ampk_wasm_f16x8_to_f32x4x2(const uint8_t *p, v128_t *out0, v128_t *out1) {
    v128_t h8 = wasm_v128_load(p);
    v128_t ax8 = wasm_v128_and(h8, wasm_i16x8_splat(0x7FFF));
    v128_t z8 = wasm_i16x8_eq(ax8, wasm_i16x8_splat(0));
    v128_t non_norm = wasm_u16x8_ge(wasm_i16x8_sub(ax8, wasm_i16x8_splat(0x0400)),
                                    wasm_i16x8_splat(0x7800));
    if (__builtin_expect(wasm_v128_any_true(wasm_v128_andnot(non_norm, z8)), 0)) {
        *out0 = ampk_wasm_f16x4_slow(p);
        *out1 = ampk_wasm_f16x4_slow(p + 8u);
        return;
    }
    const v128_t bias = wasm_i32x4_splat(0x1C000);
    const v128_t smask = wasm_i32x4_splat((int32_t)0x80000000u);
    v128_t mag0 = wasm_v128_andnot(wasm_i32x4_shl(wasm_i32x4_add(wasm_u32x4_extend_low_u16x8(ax8), bias), 13),
                                   wasm_i32x4_extend_low_i16x8(z8));
    v128_t mag1 = wasm_v128_andnot(wasm_i32x4_shl(wasm_i32x4_add(wasm_u32x4_extend_high_u16x8(ax8), bias), 13),
                                   wasm_i32x4_extend_high_i16x8(z8));
    v128_t s0 = wasm_v128_and(wasm_i32x4_extend_low_i16x8(h8), smask);
    v128_t s1 = wasm_v128_and(wasm_i32x4_extend_high_i16x8(h8), smask);
    *out0 = wasm_v128_or(s0, mag0);
    *out1 = wasm_v128_or(s1, mag1);
}

#endif /* AMPK_WASM_F16_H */
