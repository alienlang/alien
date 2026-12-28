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

/* Finish four lanes whose sign is bit 31 and whose other 15 bits are bits 13-27. Scaling by 2^112 is exact for every
 * finite value. It leaves only infinities and NaNs with every bit of 65536 set, and there or-ing in the normal bias
 * makes the exponent field 0xFF. Comparing before the scaling lets LLVM narrow the test to a slower i16x8 one. */
static inline __attribute__((always_inline)) v128_t ampk_wasm_f16x4_scale(v128_t t) {
    const v128_t top = wasm_f32x4_splat(65536.0f); v128_t r = wasm_f32x4_mul(t, wasm_f32x4_splat(0x1p112f));
    return wasm_v128_or(r, wasm_v128_and(wasm_i32x4_eq(wasm_v128_and(r, top), top), wasm_i32x4_splat(0x38000000)));
}
/* Branch-free f16x4 -> f32x4 from u32x4 lanes ([0, 0xFFFF]), inline or as one shared copy per unit. */
static inline __attribute__((always_inline)) v128_t ampk_wasm_f16x4_inline(v128_t h4) {
    return ampk_wasm_f16x4_scale(wasm_v128_and(wasm_i32x4_shr(wasm_i32x4_shl(h4, 16), 3), wasm_i32x4_splat((int32_t)0x8FFFFFFFu)));
}
AMPK_WASM_F16_COLD static v128_t ampk_wasm_f16x4_from_u32x4(v128_t h4) { return ampk_wasm_f16x4_inline(h4); }
/* Move eight halves to the sign and bits 13-27 of two vectors. */
static inline __attribute__((always_inline)) void ampk_wasm_f16x8_shift(v128_t h8, v128_t *t0, v128_t *t1) {
    const v128_t mask = wasm_i32x4_splat((int32_t)0x8FFFFFFFu);
    *t0 = wasm_v128_and(wasm_i32x4_shl(wasm_i32x4_extend_low_i16x8(h8), 13), mask);
    *t1 = wasm_v128_and(wasm_i32x4_shl(wasm_i32x4_extend_high_i16x8(h8), 13), mask);
}
/* f16x8 -> two f32x4 for hot loops. Normal lanes only need a new exponent bias. The other path must stay inline: V8 keeps
 * no vector register across a call, so a call here costs every loop that widens. */
static inline __attribute__((always_inline)) void ampk_wasm_f16x8_from_v128(v128_t h8, v128_t *o0, v128_t *o1) {
    const v128_t bias = wasm_i32x4_splat(0x38000000);
    v128_t normal = wasm_v128_and(wasm_i16x8_add(h8, wasm_i16x8_splat(0x0400)), wasm_i16x8_splat(0x7800)), t0, t1;
    ampk_wasm_f16x8_shift(h8, &t0, &t1);
    if (__builtin_expect(!wasm_i16x8_all_true(normal), 0)) {
        *o0 = ampk_wasm_f16x4_scale(t0); *o1 = ampk_wasm_f16x4_scale(t1);
        return;
    }
    *o0 = wasm_i32x4_add(t0, bias); *o1 = wasm_i32x4_add(t1, bias);
}
static inline __attribute__((always_inline)) void ampk_wasm_f16x8_to_f32x4x2(const uint8_t *p, v128_t *o0, v128_t *o1) { ampk_wasm_f16x8_from_v128(wasm_v128_load(p), o0, o1); }
#define ampk_wasm_f16x8_to_f32x4x2_compact ampk_wasm_f16x8_to_f32x4x2 /* the name in ampk_text_gemm.h */

/* ampk_wasm_fp_s.als: narrow n values to packed binary16, stopping with AMPK_ERR_NONFINITE at the first that is not
 * finite there. The src and dst rows must not overlap. */
size_t ampk_wasm_store_f16_row(const float *restrict src, uint8_t *restrict dst, size_t n);
#endif /* AMPK_WASM_F16_H */
