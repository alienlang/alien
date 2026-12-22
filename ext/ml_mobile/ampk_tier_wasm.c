/* AMPK WebAssembly SIMD128 tier (docs/ALIEN-ML-MOBILE-DESIGN.md, Sections 7.9 and 8.1).
 * Built with -msimd128 only (zero relaxed-SIMD opcodes); bit-identical to scalar on every call. */
#include "ampk_kernels.h"

#if defined(__wasm_simd128__)
#define AMPK_WASM_TIER wasm
#include "ampk_wasm_impl.h"

const ampk_tier ampk_tier_wasm = AMPK_TIER_INIT(
    "wasm_simd128", wasm, wasm, ampk_dot_q8_0_4r_a8_32_wasm, wasm,
    ampk_dot_q8_0_l2_a8_32_wasm, ampk_dot_q8_0_l2_rg_a8_32_wasm, ampk_dot_q4_0_l2_a8_32_wasm,
    wasm, ampk_dot_q4_k_4r_a8_256_wasm, ampk_dot_q6_k_4r_a8_256_wasm);
#else
typedef int ampk_tier_wasm_absent;
#endif
