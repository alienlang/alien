/* AMPK CPU feature detection & tier dispatch (Section 7.1): I8MM needs DotProd+I8MM. Freestanding. */
#include "ampk_kernels.h"
ampk_cpu_features ampk_cpu_from_hwcap(unsigned long h1, unsigned long h2) { return (ampk_cpu_features){(h1 & AMPK_HWCAP_ASIMDDP) != 0, (h2 & AMPK_HWCAP2_I8MM) != 0}; }
#if defined(__aarch64__) && defined(__APPLE__)
int sysctlbyname(const char *, void *, size_t *, void *, size_t);
static int apple_feat(const char *k) { int v = 0; size_t l = sizeof(v); return sysctlbyname(k, &v, &l, 0, 0) == 0 && v != 0; }
ampk_cpu_features ampk_cpu_detect(void) { return (ampk_cpu_features){apple_feat("hw.optional.arm.FEAT_DotProd"), apple_feat("hw.optional.arm.FEAT_I8MM")}; }
#elif defined(__aarch64__) && defined(__linux__)
unsigned long getauxval(unsigned long);
ampk_cpu_features ampk_cpu_detect(void) { return ampk_cpu_from_hwcap(getauxval(AMPK_AT_HWCAP), getauxval(AMPK_AT_HWCAP2)); }
#else
ampk_cpu_features ampk_cpu_detect(void) { return (ampk_cpu_features){0, 0}; }
#endif
#if defined(__wasm_simd128__) && (defined(__wasm_relaxed_simd__) || defined(AMPK_WASM_RELAXED_BUILD))
#define AMPK_DEF_TIER ampk_tier_wasm_relaxed
#elif defined(__wasm_simd128__)
#define AMPK_DEF_TIER ampk_tier_wasm
#else
#define AMPK_DEF_TIER ampk_tier_scalar
#endif
int ampk_tier_supported(const ampk_tier *t, ampk_cpu_features f) {
#if defined(__aarch64__)
    return t == &ampk_tier_scalar || t == &ampk_tier_neon || (t == &ampk_tier_dotprod && f.dotprod) || (t == &ampk_tier_i8mm && f.dotprod && f.i8mm);
#elif defined(__wasm_simd128__)
    (void)f; return t == &ampk_tier_scalar || t == &ampk_tier_wasm || t == &AMPK_DEF_TIER;
#else
    (void)f; return t == &ampk_tier_scalar;
#endif
}
const ampk_tier *ampk_select_tier(ampk_cpu_features f) {
#if defined(__aarch64__)
    return f.dotprod ? (f.i8mm ? &ampk_tier_i8mm : &ampk_tier_dotprod) : &ampk_tier_neon;
#else
    (void)f; return &AMPK_DEF_TIER;
#endif
}
