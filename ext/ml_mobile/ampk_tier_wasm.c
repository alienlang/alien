/* AMPK WebAssembly tiers (docs/ALIEN-ML-MOBILE-DESIGN.md, Sections 7.9 and 8.1), one object per flag set.
 * -msimd128 gives ampk_tier_wasm (zero relaxed-SIMD opcodes), bit-identical to scalar on every call.
 * -msimd128 -mrelaxed-simd gives ampk_tier_wasm_relaxed: i32x4.relaxed_dot_i8x16_i7x16_add_s strictly on unsigned
 * 4-bit [0,15] / 6-bit [0,63] weights, with A8/Q8_0/f32 from ampk_tier_wasm. No other object gets -mrelaxed-simd. */
#include "ampk_kernels.h"

#if defined(__wasm_simd128__) && defined(__wasm_relaxed_simd__)
ampk_dot_qa8_fn ampk_dot_q4_0_a8_32_wasm_relaxed, ampk_dot_q4_k_a8_256_wasm_relaxed, ampk_dot_q6_k_a8_256_wasm_relaxed;
ampk_dot_qa8_l1_fn ampk_dot_q4_0_l1_a8_32_wasm_relaxed;
ampk_dot_qa8_l1_mt_fn ampk_dot_q4_0_l1_mt_a8_32_wasm_relaxed, ampk_dot_q4_0_l2_a8_32_wasm_relaxed;
ampk_dot_qa8_l3_fn ampk_dot_q4_k_l3_a8_256_wasm_relaxed, ampk_dot_q6_k_l3_a8_256_wasm_relaxed;
ampk_dot_qk_mt_fn ampk_dot_q4_k_mt_a8_256_wasm_relaxed, ampk_dot_q6_k_mt_a8_256_wasm_relaxed;
ampk_dot_qk_4r_fn ampk_dot_q4_k_4r_a8_256_wasm_relaxed, ampk_dot_q6_k_4r_a8_256_wasm_relaxed;

const ampk_tier ampk_tier_wasm_relaxed = AMPK_TIER_INIT(
    "wasm_relaxed", wasm, wasm, ampk_dot_q8_0_4r_a8_32_wasm, wasm_relaxed,
    ampk_dot_q8_0_l2_a8_32_wasm, ampk_dot_q8_0_l2_rg_a8_32_wasm, ampk_dot_q4_0_l2_a8_32_wasm_relaxed,
    wasm_relaxed, ampk_dot_q4_k_4r_a8_256_wasm_relaxed, ampk_dot_q6_k_4r_a8_256_wasm_relaxed);
#elif defined(__wasm_simd128__)
ampk_dot_qa8_fn ampk_dot_q4_0_a8_32_wasm, ampk_dot_q4_k_a8_256_wasm, ampk_dot_q6_k_a8_256_wasm;
ampk_dot_qa8_l1_fn ampk_dot_q4_0_l1_a8_32_wasm;
ampk_dot_qa8_l1_mt_fn ampk_dot_q4_0_l1_mt_a8_32_wasm, ampk_dot_q4_0_l2_a8_32_wasm;
ampk_dot_qa8_l3_fn ampk_dot_q4_k_l3_a8_256_wasm, ampk_dot_q6_k_l3_a8_256_wasm;
ampk_dot_qk_mt_fn ampk_dot_q4_k_mt_a8_256_wasm, ampk_dot_q6_k_mt_a8_256_wasm;
ampk_dot_qk_4r_fn ampk_dot_q4_k_4r_a8_256_wasm, ampk_dot_q6_k_4r_a8_256_wasm;

const ampk_tier ampk_tier_wasm = AMPK_TIER_INIT(
    "wasm_simd128", wasm, wasm, ampk_dot_q8_0_4r_a8_32_wasm, wasm,
    ampk_dot_q8_0_l2_a8_32_wasm, ampk_dot_q8_0_l2_rg_a8_32_wasm, ampk_dot_q4_0_l2_a8_32_wasm,
    wasm, ampk_dot_q4_k_4r_a8_256_wasm, ampk_dot_q6_k_4r_a8_256_wasm);
#endif
