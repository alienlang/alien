/* AMPK DotProd tier: the NEON kernels with sdot block sums (docs/ALIEN-ML-MOBILE-DESIGN.md, Section 7.1).
 * Built with -march=armv8.2-a+dotprod; dispatch selects it only when the CPU reports DotProd. */
#include "ampk_kernels.h"

#if defined(__aarch64__)
#if !defined(__ARM_FEATURE_DOTPROD)
#error "ampk_tier_dotprod.c needs -march=armv8.2-a+dotprod"
#endif
#define AMPK_NEON_TIER dotprod
#define AMPK_NEON_DOTPROD 1
#include "ampk_neon_impl.h"

const ampk_tier ampk_tier_dotprod = {
    "dotprod",
    ampk_quant_a8_32_dotprod,
    ampk_dot_q8_0_a8_32_dotprod,
    ampk_dot_q4_0_a8_32_dotprod,
    ampk_dot_q8_0_l1_a8_32_dotprod,
    ampk_dot_q4_0_l1_a8_32_dotprod,
    ampk_dot_f32_dotprod,
};
#else
/* Other targets compile this unit to nothing. */
typedef int ampk_tier_dotprod_absent;
#endif
