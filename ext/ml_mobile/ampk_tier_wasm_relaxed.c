/* AMPK WebAssembly Relaxed-SIMD tier (docs/ALIEN-ML-MOBILE-DESIGN.md, Sections 7.9 and 8.1).
 * Built with -msimd128 -mrelaxed-simd ONLY in this TU; uses i32x4.relaxed_dot_i8x16_i7x16_add_s
 * strictly on unsigned 4-bit [0,15] / 6-bit [0,63] weights and shares A8/Q8_0/f32 from SIMD128. */
#include "ampk_kernels.h"

#if defined(__wasm_simd128__) && defined(__wasm_relaxed_simd__)
#define AMPK_WASM_TIER wasm_relaxed
#define AMPK_WASM_RELAXED 1
#include "ampk_wasm_impl.h"

const ampk_tier ampk_tier_wasm_relaxed = AMPK_TIER_INIT(
    "wasm_relaxed", wasm, wasm, ampk_dot_q8_0_4r_a8_32_wasm, wasm_relaxed,
    ampk_dot_q8_0_l2_a8_32_wasm, ampk_dot_q8_0_l2_rg_a8_32_wasm, ampk_dot_q4_0_l2_a8_32_wasm_relaxed,
    wasm_relaxed, ampk_dot_q4_k_4r_a8_256_wasm_relaxed, ampk_dot_q6_k_4r_a8_256_wasm_relaxed);
#else
typedef int ampk_tier_wasm_relaxed_absent;
#endif
