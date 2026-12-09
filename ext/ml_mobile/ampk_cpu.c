/* AMPK CPU feature detection and tier dispatch (docs/ALIEN-ML-MOBILE-DESIGN.md, Section 7.1). Each tier
 * lists its required features and is selected only when the CPU reports all of them: DotProd for the
 * DotProd tier; the I8MM tier (a later wave) will need DotProd too, so a CPU reporting I8MM without
 * DotProd gets the NEON tier. Baseline unit; no libc headers, so it builds freestanding. */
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

const ampk_tier *ampk_select_tier(ampk_cpu_features f) {
#if defined(__aarch64__)
    if (f.dotprod && f.i8mm) return &ampk_tier_i8mm;
    if (f.dotprod) return &ampk_tier_dotprod;
    return &ampk_tier_neon;
#else
    (void)f;
    return &ampk_tier_scalar;
#endif
}
