/* Compiled-in CPU tier registry (docs/ALIEN-ML-MOBILE-DESIGN.md, Section 8); freestanding, zero libc. */
#include "ampk_kernels.h"

#if !defined(__ELF__)
/* The Alien-S pointer-table emitter currently supports ELF64 only. */
const ampk_tier ampk_tier_scalar = AMPK_TIER_INIT("scalar", scalar, scalar, NULL, scalar,
    ampk_dot_q8_0_l2_a8_32_scalar, NULL, ampk_dot_q4_0_l2_a8_32_scalar, scalar, NULL, NULL);
#endif

static const ampk_tier *const ampk_tiers[] = {
    &ampk_tier_scalar,
#if defined(__aarch64__)
    &ampk_tier_neon, &ampk_tier_dotprod, &ampk_tier_i8mm,
#elif defined(__wasm_simd128__)
    &ampk_tier_wasm,
#if defined(__wasm_relaxed_simd__) || defined(AMPK_WASM_RELAXED_BUILD)
    &ampk_tier_wasm_relaxed,
#endif
#endif
};

static int ampk_name_eq(const char *a, const char *b) {
    while (*a && *a == *b) { a++; b++; }
    return *a == *b;
}

const ampk_tier *ampk_find_tier(const char *name) {
    if (!name) return 0;
    for (size_t i = 0; i < sizeof ampk_tiers / sizeof ampk_tiers[0]; i++)
        if (ampk_name_eq(ampk_tiers[i]->name, name)) return ampk_tiers[i];
    return 0;
}
