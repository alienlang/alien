/* CPU dispatch test (docs/ALIEN-ML-MOBILE-DESIGN.md, Sections 7.1 and 10.2). It checks the tier that
 * detection plus selection picks for the running CPU against the expected name (run under qemu-aarch64
 * CPU models: cortex-a53 has no DotProd, cortex-a76 has DotProd without I8MM), then the selection rule
 * on forced hwcap masks, including I8MM without DotProd. Usage: dispatch_test EXPECTED_TIER */
#include "harness_io.h"

#include "ampk_kernels.h"

static int names_equal(const char *a, const char *b) {
    while (*a && *a == *b) {
        a++;
        b++;
    }
    return *a == *b;
}

static int expect_tier(const char *what, const ampk_tier *got, const char *want) {
    if (got != 0 && names_equal(got->name, want)) return 0;
    hx_puts(2, "[FAIL] dispatch ");
    hx_puts(2, what);
    hx_puts(2, ": got ");
    hx_puts(2, got == 0 ? "(none)" : got->name);
    hx_puts(2, " want ");
    hx_puts(2, want);
    hx_puts(2, "\n");
    return 1;
}

int hx_main(int argc, char **argv) {
    if (argc != 2) {
        hx_puts(2, "usage: dispatch_test EXPECTED_TIER\n");
        return 2;
    }
#if defined(__aarch64__)
    const char *none = "neon", *dp = "dotprod", *i8 = "neon", *both = "dotprod";
#else
    const char *none = "scalar", *dp = "scalar", *i8 = "scalar", *both = "scalar";
#endif
    int bad = expect_tier("on this CPU", ampk_select_tier(ampk_cpu_detect()), argv[1]);
    bad += expect_tier("forced mask: no features", ampk_select_tier(ampk_cpu_from_hwcap(0, 0)), none);
    bad += expect_tier("forced mask: DotProd", ampk_select_tier(ampk_cpu_from_hwcap(AMPK_HWCAP_ASIMDDP, 0)), dp);
    bad += expect_tier("forced mask: I8MM without DotProd", ampk_select_tier(ampk_cpu_from_hwcap(0, AMPK_HWCAP2_I8MM)), i8);
    bad += expect_tier("forced mask: DotProd and I8MM",
                       ampk_select_tier(ampk_cpu_from_hwcap(AMPK_HWCAP_ASIMDDP, AMPK_HWCAP2_I8MM)), both);
    bad += expect_tier("registry lookup", ampk_find_tier(argv[1]), argv[1]);
    if (bad != 0) return 1;
    hx_puts(1, "[PASS] dispatch selects ");
    hx_puts(1, argv[1]);
    hx_puts(1, " on this CPU, and the forced masks select their tiers\n");
    return 0;
}
