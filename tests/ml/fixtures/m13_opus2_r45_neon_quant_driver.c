/* tests/ml/fixtures/m13_opus2_r45_neon_quant_driver.c -- BugSwarm R45-2 regression driver for the
 * ext/ml/rt_neon_ops.h Q8 row quantizer (rt_neon_quantize_row_q8_s8) and its rounding helper
 * (rt_neon_rne_i32).
 *
 * Contract checked (the one rt_ops.h already follows):
 *   - rt_quant_compute_scale_f32: a nonzero finite row whose max|x| / 127 underflows keeps scale
 *     FLT_TRUE_MIN, never 0, so its codes are exact; an all-zero row keeps scale 0 and zero codes;
 *     a row with NaN or Inf is rejected.
 *   - rt_rne_i32: round half to even from the IEEE-754 bits, so NaN and +-Inf give 0, finite values
 *     saturate to INT32_MIN / INT32_MAX, and the current fesetround mode never changes the result.
 * Builds as plain C11 on any host (the quantizer is scalar code on every target).
 * Prints M13_OPUS2_R45_NEON_QUANT_PASSED on success. */
#include <fenv.h>
#include <float.h>
#include <math.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>

#include "ext/ml/rt_neon_ops.h"

static int g_failures = 0;

/* Records one failed expectation with its tag and values. */
static void expect_i64(const char *tag, int64_t got, int64_t want) {
    if (got != want) {
        printf("FAIL %s: got %lld want %lld\n", tag, (long long)got, (long long)want);
        g_failures++;
    }
}

/* Quantizes n values and checks the scale (exact bits) and every code. */
static void check_row(const char *tag, const float *src, int64_t n, float want_scale, const int8_t *want_q) {
    int8_t q[16];
    float scale = -1.0f;
    memset(q, 0x55, sizeof(q));
    if (!rt_neon_quantize_row_q8_s8(src, q, n, &scale)) {
        printf("FAIL %s: finite row rejected\n", tag);
        g_failures++;
        return;
    }
    if (memcmp(&scale, &want_scale, sizeof(scale)) != 0) {
        printf("FAIL %s: scale %a want %a\n", tag, (double)scale, (double)want_scale);
        g_failures++;
    }
    for (int64_t i = 0; i < n; ++i) expect_i64(tag, q[i], want_q[i]);
}

/* rt_neon_rne_i32 must equal rt_rne_i32 (bit-level, mode independent) on a fixed edge table. */
static void check_rne_table(const char *mode) {
    static const struct { float x; int64_t want; } cases[] = {
        { 0.0f, 0 }, { -0.0f, 0 }, { 0.5f, 0 }, { -0.5f, 0 }, { 0.49999997f, 0 }, { 1.5f, 2 },
        { 2.5f, 2 }, { -2.5f, -2 }, { 3.5f, 4 }, { -3.5f, -4 }, { 1.25f, 1 }, { -1.75f, -2 },
        { 126.5f, 126 }, { 127.5f, 128 }, { 8388609.0f, 8388609 }, { 2147483520.0f, 2147483520 },
        { -2147483648.0f, INT32_MIN }, { 2147483648.0f, INT32_MAX }, { 1e10f, INT32_MAX },
        { -1e10f, INT32_MIN }, { FLT_TRUE_MIN, 0 }, { -FLT_MIN, 0 },
    };
    char tag[96];
    for (size_t i = 0; i < sizeof(cases) / sizeof(cases[0]); ++i) {
        volatile float x = cases[i].x;
        snprintf(tag, sizeof(tag), "rne_i32(%a) [%s]", (double)cases[i].x, mode);
        expect_i64(tag, rt_neon_rne_i32(x), cases[i].want);
    }
    volatile float nan_v = NAN, pinf = INFINITY, ninf = -INFINITY;
    snprintf(tag, sizeof(tag), "rne_i32(NaN) [%s]", mode);
    expect_i64(tag, rt_neon_rne_i32(nan_v), 0);
    snprintf(tag, sizeof(tag), "rne_i32(+Inf) [%s]", mode);
    expect_i64(tag, rt_neon_rne_i32(pinf), 0);
    snprintf(tag, sizeof(tag), "rne_i32(-Inf) [%s]", mode);
    expect_i64(tag, rt_neon_rne_i32(ninf), 0);
}

int main(void) {
    /* 1. max|x| = 3 * 2^-149: max|x| / 127 underflows to 0, so the scale must be FLT_TRUE_MIN. */
    const float tiny[5] = { FLT_TRUE_MIN, 0.0f, -FLT_TRUE_MIN, 3.0f * FLT_TRUE_MIN, -0.0f };
    const int8_t tiny_q[5] = { 1, 0, -1, 3, 0 };
    check_row("underflowed scale", tiny, 5, FLT_TRUE_MIN, tiny_q);
    {
        int8_t q[5];
        float scale = 0.0f;
        if (rt_neon_quantize_row_q8_s8(tiny, q, 5, &scale)) {
            for (int i = 0; i < 5; ++i) {
                if ((float)q[i] * scale != tiny[i]) {
                    printf("FAIL underflowed scale: element %d does not dequantize exactly\n", i);
                    g_failures++;
                }
            }
        }
    }
    /* Largest underflowing row: 63 * 2^-149 / 127 is still below half of FLT_TRUE_MIN. */
    const float edge[2] = { 63.0f * FLT_TRUE_MIN, -62.0f * FLT_TRUE_MIN };
    const int8_t edge_q[2] = { 63, -62 };
    check_row("largest underflowed scale", edge, 2, FLT_TRUE_MIN, edge_q);

    /* 2. A normal row is unchanged: scale max|x| / 127 and ties to even. */
    const float unit[7] = { 127.0f, 2.5f, -2.5f, 3.5f, 0.5f, -0.5f, -127.0f };
    const int8_t unit_q[7] = { 127, 2, -2, 4, 0, 0, -127 };
    check_row("normal row", unit, 7, 1.0f, unit_q);

    /* 3. An all-zero row keeps scale 0 and zero codes; NaN and Inf rows are rejected. */
    const float zeros[3] = { 0.0f, -0.0f, 0.0f };
    const int8_t zeros_q[3] = { 0, 0, 0 };
    check_row("zero row", zeros, 3, 0.0f, zeros_q);
    {
        const float bad_nan[2] = { 1.0f, NAN };
        const float bad_inf[2] = { INFINITY, 1.0f };
        int8_t q[2];
        float scale = 0.0f;
        if (rt_neon_quantize_row_q8_s8(bad_nan, q, 2, &scale)) {
            printf("FAIL NaN row accepted\n");
            g_failures++;
        }
        if (rt_neon_quantize_row_q8_s8(bad_inf, q, 2, &scale)) {
            printf("FAIL Inf row accepted\n");
            g_failures++;
        }
    }

    /* 4. rt_rne_i32 parity in every rounding mode. */
    check_rne_table("FE_TONEAREST");
    if (fesetround(FE_UPWARD) == 0) check_rne_table("FE_UPWARD");
    if (fesetround(FE_DOWNWARD) == 0) check_rne_table("FE_DOWNWARD");
    if (fesetround(FE_TOWARDZERO) == 0) check_rne_table("FE_TOWARDZERO");
    fesetround(FE_TONEAREST);

    if (g_failures != 0) {
        printf("M13_OPUS2_R45_NEON_QUANT_FAILED (%d)\n", g_failures);
        return 1;
    }
    printf("M13_OPUS2_R45_NEON_QUANT_PASSED\n");
    return 0;
}
