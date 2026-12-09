/* The registry of compiled-in CPU tiers (docs/ALIEN-ML-MOBILE-DESIGN.md, Section 8). Freestanding:
 * no libc calls, so it links into the WebAssembly and nolibc test builds unchanged. */
#include "ampk_kernels.h"

static const ampk_tier *const ampk_tiers[] = {
    &ampk_tier_scalar,
#if defined(__aarch64__)
    &ampk_tier_neon,
    &ampk_tier_dotprod,
    &ampk_tier_i8mm,
#elif defined(__wasm_simd128__)
    &ampk_tier_wasm,
#if defined(__wasm_relaxed_simd__) || defined(AMPK_WASM_RELAXED_BUILD)
    &ampk_tier_wasm_relaxed,
#endif
#endif
};

static int ampk_name_eq(const char *a, const char *b) {
    while (*a && *a == *b) {
        a++;
        b++;
    }
    return *a == *b;
}

const ampk_tier *ampk_find_tier(const char *name) {
    if (name == 0) return 0;
    for (size_t i = 0; i < sizeof ampk_tiers / sizeof ampk_tiers[0]; i++) {
        if (ampk_name_eq(ampk_tiers[i]->name, name)) return ampk_tiers[i];
    }
    return 0;
}
