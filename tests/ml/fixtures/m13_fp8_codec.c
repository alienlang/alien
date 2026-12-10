/* Standalone reference codec test and extractor of exactly the PTX used by the daemon. */
#include "rt_common.h"
#include "rt_cuda_fp8_ptx.h"
#define RT_CUDA_PLAN_OPS_PTX_ONLY 1
#include "rt_cuda_plan_ops.h"

#include <assert.h>
#include <fenv.h>

/* Independent exponent/mantissa oracle, exercising both NaN encodings. */
static double reference(unsigned code) {
    unsigned exp = (code >> 3) & 15, mant = code & 7;
    double v = (code & 127) == 127 ? NAN : exp == 0 ? ldexp(mant, -9) : ldexp(8 + mant, (int)exp - 10);
    return code & 128 ? -v : v;
}

static void check_codec(void) {
    for (unsigned i = 0; i < 256; ++i) {
        double want = reference(i);
        float got = rt_fp8_decode((uint8_t)i);
        assert(isnan(want) ? isnan(got) : got == want);
        assert(!!signbit(got) == (i >= 128));
        assert(rt_fp8_encode(got) == i);
    }
    for (unsigned i = 0; i < 126; ++i) {
        double mid = (reference(i) + reference(i + 1)) * 0.5;
        assert(rt_fp8_encode(mid) == i + (i & 1));
        assert(rt_fp8_encode(-mid) == 128 + i + (i & 1));
        assert(rt_fp8_encode(nextafter(mid, 0.0)) == i);
        assert(rt_fp8_encode(nextafter(mid, INFINITY)) == i + 1);
    }
    assert(rt_fp8_encode(449.0) == 126 && rt_fp8_encode(-449.0) == 254);
    assert(rt_fp8_encode(INFINITY) == 126 && rt_fp8_encode(-INFINITY) == 254);
}

static void check_scale(void) {
    uint8_t q[5];
    float s;
    float edge[] = { FLT_MAX, -FLT_MAX, NAN, -INFINITY, -0.0f };
    rt_fp8_pack_row(edge, 5, q, &s);
    assert(isfinite(s) && isfinite(rt_fp8_decode(q[0]) * s));
    assert(q[0] == 126 && q[1] == 254 && q[2] == 127 && q[3] == 254 && q[4] == 128);
    float tiny[] = { 0.0f, FLT_TRUE_MIN, -FLT_TRUE_MIN };
    rt_fp8_pack_row(tiny, 3, q, &s);
    assert(s == FLT_TRUE_MIN && q[0] == 0 && q[1] == 56 && q[2] == 184);
}

/* The default and all non-exact opt-ins stay on the portable CUDA path. */
static void check_native_policy(void) {
    const int native_archs[] = {89, 90, 100};
    for (unsigned i = 0; i < sizeof(native_archs) / sizeof(native_archs[0]); ++i) {
        int arch = native_archs[i];
        assert(!rt_fp8_native_allowed(NULL, arch, false));
        assert(!rt_fp8_native_allowed("0", arch, false));
        assert(!rt_fp8_native_allowed("01", arch, false));
        assert(rt_fp8_native_allowed("1", arch, false));
        assert(!rt_fp8_native_allowed("1", arch, true));
    }
    assert(!rt_fp8_native_allowed("1", 80, false));
    assert(!rt_fp8_native_allowed("1", 86, false));
}

int main(int argc, char **argv) {
    if (argc == 2) {
        if (strcmp(argv[1], "tbe") == 0) fputs(RT_CUDA_PLAN_RECSYS_PTX, stdout);
        else if (strcmp(argv[1], "qgemm") == 0) fputs(RT_CUDA_FP8_PTX, stdout);
        else if (strcmp(argv[1], "native") == 0) fputs(RT_CUDA_FP8_NATIVE_PTX, stdout);
        else return 2;
        return 0;
    }
    check_codec();
    assert(fesetround(FE_UPWARD) == 0);
    check_codec();
    assert(fesetround(FE_DOWNWARD) == 0);
    check_codec();
    assert(fesetround(FE_TONEAREST) == 0);
    check_scale();
    check_native_policy();
    return 0;
}
