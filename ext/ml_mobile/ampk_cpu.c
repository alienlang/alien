/* AMPK CPU feature detection and tier dispatch (docs/ALIEN-ML-MOBILE-DESIGN.md, Section 7.1). Each tier
 * lists its required features and is selected (or permitted via force_tier) only when the CPU reports all
 * of them: DotProd for DotProd; BOTH DotProd and I8MM for I8MM (a CPU reporting I8MM without DotProd gets
 * the NEON tier). Baseline unit; no libc headers, so it builds freestanding. */
#include "ampk_kernels.h"

#if defined(__aarch64__) && defined(__APPLE__)
int sysctlbyname(const char *name, void *oldp, size_t *oldlenp, void *newp, size_t newlen);

/* One hw.optional.arm.FEAT_* flag: 1 when the key exists and is nonzero. */
static int ampk_apple_feature(const char *key) {
    int v = 0;
    size_t len = sizeof v;
    if (sysctlbyname(key, &v, &len, 0, 0) != 0) return 0;
    return v != 0;
}
#elif defined(__aarch64__) && defined(__linux__)
unsigned long getauxval(unsigned long type);
#endif

ampk_cpu_features ampk_cpu_from_hwcap(unsigned long hwcap, unsigned long hwcap2) {
    ampk_cpu_features f;
    f.dotprod = (hwcap & AMPK_HWCAP_ASIMDDP) != 0;
    f.i8mm = (hwcap2 & AMPK_HWCAP2_I8MM) != 0;
    return f;
}

ampk_cpu_features ampk_cpu_detect(void) {
#if defined(__aarch64__) && defined(__APPLE__)
    ampk_cpu_features f;
    f.dotprod = ampk_apple_feature("hw.optional.arm.FEAT_DotProd");
    f.i8mm = ampk_apple_feature("hw.optional.arm.FEAT_I8MM");
    return f;
#elif defined(__aarch64__) && defined(__linux__)
    return ampk_cpu_from_hwcap(getauxval(AMPK_AT_HWCAP), getauxval(AMPK_AT_HWCAP2));
#else
    ampk_cpu_features f = {0, 0};
    return f;
#endif
}

int ampk_tier_supported(const ampk_tier *t, ampk_cpu_features f) {
    if (t == &ampk_tier_scalar) return 1;
#if defined(__aarch64__)
    if (t == &ampk_tier_neon) return 1;
    if (t == &ampk_tier_dotprod) return f.dotprod != 0u;
    if (t == &ampk_tier_i8mm) return f.dotprod != 0u && f.i8mm != 0u;
#elif defined(__wasm_simd128__)
    (void)f;
    if (t == &ampk_tier_wasm) return 1;
#if defined(__wasm_relaxed_simd__) || defined(AMPK_WASM_RELAXED_BUILD)
    if (t == &ampk_tier_wasm_relaxed) return 1;
#endif
#else
    (void)f;
#endif
    return 0;
}

const ampk_tier *ampk_select_tier(ampk_cpu_features f) {
#if defined(__aarch64__)
    if (ampk_tier_supported(&ampk_tier_i8mm, f)) return &ampk_tier_i8mm;
    if (ampk_tier_supported(&ampk_tier_dotprod, f)) return &ampk_tier_dotprod;
    return &ampk_tier_neon;
#elif defined(__wasm_simd128__)
    /* On WebAssembly, SIMD128 and Relaxed-SIMD ship as separate .wasm modules selected by the JS/WASI
     * loader via WebAssembly.validate (Section 7.9), so compile-time selection matches the loaded module. */
    (void)f;
#if defined(__wasm_relaxed_simd__) || defined(AMPK_WASM_RELAXED_BUILD)
    return &ampk_tier_wasm_relaxed;
#else
    return &ampk_tier_wasm;
#endif
#else
    (void)f;
    return &ampk_tier_scalar;
#endif
}
