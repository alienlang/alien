/* AMPK NEON and DotProd tiers (docs/ALIEN-ML-MOBILE-DESIGN.md, Section 7.1), one object per -march. -march=armv8-a
 * gives ampk_tier_neon (no DotProd, no I8MM, no FP16 arithmetic, no LSE). -march=armv8.2-a+dotprod gives
 * ampk_tier_dotprod, which takes quantization and the f32 dot from ampk_tier_neon. */
#include "ampk_kernels.h"

#if defined(__aarch64__) && defined(__ARM_FEATURE_DOTPROD)
#define AMPK_NEON_TIER dotprod
#define AMPK_NEON_DOTPROD 1
#include "ampk_neon_impl.h"

const ampk_tier ampk_tier_dotprod = AMPK_TIER_INIT(
    "dotprod", neon, dotprod, ampk_dot_q8_0_4r_a8_32_dotprod, dotprod,
    ampk_dot_q8_0_l2_a8_32_dotprod, NULL, ampk_dot_q4_0_l2_a8_32_dotprod,
    dotprod, ampk_dot_q4_k_4r_a8_256_dotprod, ampk_dot_q6_k_4r_a8_256_dotprod);
#elif defined(__aarch64__)
#define AMPK_NEON_TIER neon
#include "ampk_neon_impl.h"

const ampk_tier ampk_tier_neon = AMPK_TIER_INIT(
    "neon", neon, neon, NULL, neon, ampk_dot_q8_0_l2_a8_32_neon, NULL,
    ampk_dot_q4_0_l2_a8_32_neon, neon, NULL, NULL);
#else
typedef int ampk_tier_neon_absent;
#endif
