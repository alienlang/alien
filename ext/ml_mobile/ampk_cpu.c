/* OS feature probes and C ABI access to the linked tier objects. */
#include "ampk_kernels.h"

#if !defined(__ELF__)
/* The Alien-S pointer-table emitter currently supports ELF64 only. */
const ampk_tier ampk_tier_scalar = AMPK_TIER_INIT("scalar", scalar, scalar, NULL, scalar,
    ampk_dot_q8_0_l2_a8_32_scalar, NULL, ampk_dot_q4_0_l2_a8_32_scalar, scalar, NULL, NULL);
#endif

#if defined(__aarch64__)
/* The kernels of both tiers are leaves of ext/ml_mobile/neon. DotProd takes quantization and the f32 dot from NEON. */
const ampk_tier ampk_tier_neon = AMPK_TIER_INIT("neon", neon, neon, NULL, neon,
    ampk_dot_q8_0_l2_a8_32_neon, NULL, ampk_dot_q4_0_l2_a8_32_neon, neon, NULL, NULL);
const ampk_tier ampk_tier_dotprod = AMPK_TIER_INIT("dotprod", neon, dotprod, ampk_dot_q8_0_4r_a8_32_dotprod, dotprod,
    ampk_dot_q8_0_l2_a8_32_dotprod, NULL, ampk_dot_q4_0_l2_a8_32_dotprod, dotprod,
    ampk_dot_q4_k_4r_a8_256_dotprod, ampk_dot_q6_k_4r_a8_256_dotprod);
#endif

static const ampk_tier *const tiers[] = {&ampk_tier_scalar,
#if defined(__aarch64__)
    &ampk_tier_neon, &ampk_tier_dotprod, &ampk_tier_i8mm,
#elif defined(__wasm_simd128__) && (defined(__wasm_relaxed_simd__) || defined(AMPK_WASM_RELAXED_BUILD))
    &ampk_tier_wasm, &ampk_tier_wasm_relaxed,
#elif defined(__wasm_simd128__)
    &ampk_tier_wasm,
#endif
};
#define TIER_COUNT (sizeof tiers / sizeof *tiers)
_Static_assert(offsetof(ampk_tier, name) == 0 && sizeof(ampk_tier) == 22 * sizeof(void *), "tier record ABI");
_Static_assert(sizeof *tiers == sizeof(const char *) && (sizeof *tiers == 4 || sizeof *tiers == 8), "tier pointer stride");
_Static_assert(sizeof(ampk_cpu_features) == 8 && offsetof(ampk_cpu_features, dotprod) == 0 && offsetof(ampk_cpu_features, i8mm) == 4, "packed feature ABI");
_Static_assert(AMPK_HWCAP_ASIMDDP == 1048576ul && AMPK_HWCAP2_I8MM == 8192ul, "HWCAP bit ABI");
#if defined(__aarch64__)
_Static_assert(TIER_COUNT == 4, "AArch64 registry ABI");
#else
_Static_assert(TIER_COUNT >= 1 && TIER_COUNT <= 3, "scalar/Wasm registry ABI");
#endif
#define TIER_REGISTRY (uintptr_t)tiers, TIER_COUNT, sizeof *tiers
uint64_t ampk_cpu_from_hwcap_s(uint64_t, uint64_t);
uint64_t ampk_find_tier_s(const char *, uint64_t, uint64_t, uint64_t);
uint64_t ampk_tier_supported_s(uint64_t, uint64_t, uint64_t, uint64_t, uint64_t);
uint64_t ampk_select_tier_s(uint64_t, uint64_t, uint64_t, uint64_t);
static uint64_t feature_word(ampk_cpu_features f) { return f.dotprod | ((uint64_t)f.i8mm << 32); }
const ampk_tier *ampk_find_tier(const char *n) { return (const void *)(uintptr_t)ampk_find_tier_s(n, TIER_REGISTRY); }
int ampk_tier_supported(const ampk_tier *t, ampk_cpu_features f) { return (int)ampk_tier_supported_s((uintptr_t)t, feature_word(f), TIER_REGISTRY); }
const ampk_tier *ampk_select_tier(ampk_cpu_features f) { return (const void *)(uintptr_t)ampk_select_tier_s(feature_word(f), TIER_REGISTRY); }
ampk_cpu_features ampk_cpu_from_hwcap(unsigned long h1, unsigned long h2) {
    uint64_t bits = ampk_cpu_from_hwcap_s(h1, h2);
    return (ampk_cpu_features){(uint32_t)bits, (uint32_t)(bits >> 32)};
}
#if defined(__aarch64__) && defined(__APPLE__)
int sysctlbyname(const char *, void *, size_t *, void *, size_t);
static int apple_feat(const char *k) { int v = 0; size_t l = sizeof(v); return sysctlbyname(k, &v, &l, 0, 0) == 0 && v != 0; }
ampk_cpu_features ampk_cpu_detect(void) { return (ampk_cpu_features){apple_feat("hw.optional.arm.FEAT_DotProd"), apple_feat("hw.optional.arm.FEAT_I8MM")}; }
#elif defined(__aarch64__) && defined(__linux__)
unsigned long getauxval(unsigned long);
ampk_cpu_features ampk_cpu_detect(void) { return ampk_cpu_from_hwcap(getauxval(16) /* AT_HWCAP */, getauxval(26) /* AT_HWCAP2 */); }
#else
ampk_cpu_features ampk_cpu_detect(void) { return (ampk_cpu_features){0, 0}; }
#endif
