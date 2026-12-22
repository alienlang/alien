/* AMPK CPU feature detection and tier dispatch (Section 7.1): DotProd requires DotProd; I8MM
 * requires BOTH DotProd and I8MM. Freestanding (zero libc headers). */
#include "ampk_kernels.h"
#if defined(__aarch64__) && defined(__APPLE__)
int sysctlbyname(const char *name, void *oldp, size_t *oldlenp, void *newp, size_t newlen);
static int apple_feat(const char *k) { int v = 0; size_t l = sizeof(v); return sysctlbyname(k, &v, &l, 0, 0) == 0 && v != 0; }
#elif defined(__aarch64__) && defined(__linux__)
unsigned long getauxval(unsigned long type);
#endif
ampk_cpu_features ampk_cpu_from_hwcap(unsigned long hwcap, unsigned long hwcap2) {
    return (ampk_cpu_features){(hwcap & AMPK_HWCAP_ASIMDDP) != 0, (hwcap2 & AMPK_HWCAP2_I8MM) != 0};
}
ampk_cpu_features ampk_cpu_detect(void) {
#if defined(__aarch64__) && defined(__APPLE__)
    return (ampk_cpu_features){apple_feat("hw.optional.arm.FEAT_DotProd"), apple_feat("hw.optional.arm.FEAT_I8MM")};
#elif defined(__aarch64__) && defined(__linux__)
    return ampk_cpu_from_hwcap(getauxval(AMPK_AT_HWCAP), getauxval(AMPK_AT_HWCAP2));
#else
    return (ampk_cpu_features){0, 0};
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
    return ampk_tier_supported(&ampk_tier_dotprod, f) ? &ampk_tier_dotprod : &ampk_tier_neon;
#elif defined(__wasm_simd128__)
    (void)f; /* Wasm SIMD128 & Relaxed-SIMD ship as separate .wasm modules (Section 7.9). */
#if defined(__wasm_relaxed_simd__) || defined(AMPK_WASM_RELAXED_BUILD)
    return &ampk_tier_wasm_relaxed;
#else
    return &ampk_tier_wasm;
#endif
#else
    (void)f; return &ampk_tier_scalar;
#endif
}
