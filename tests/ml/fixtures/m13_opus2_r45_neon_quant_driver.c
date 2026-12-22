/* tests/ml/fixtures/m13_opus2_r45_neon_quant_driver.c -- C-ABI shim exporting the static inline ext/ml/rt_neon_ops.h
 * Q8 row quantizer and rt_neon_rne_i32 (plus <fenv.h> mode selection) to the Pure-Alien BugSwarm R45-2 driver
 * tests/ml/fixtures/m13_opus2_r45_neon_quant_driver.aln, which holds every case, expectation and verdict. */
#include <fenv.h>
#include <stdint.h>
#include <string.h>

#include "ext/ml/rt_neon_ops.h"

_Static_assert(sizeof(float) == 4 && sizeof(int8_t) == 1, "IEEE binary32 floats and byte codes");

/* rt_neon_quantize_row_q8_s8 over n host floats; 1 when the row is accepted. */
int32_t r45_quantize(const float *src, int8_t *dst, int64_t n, float *scale) {
    return rt_neon_quantize_row_q8_s8(src, dst, n, scale) ? 1 : 0;
}

/* rt_neon_rne_i32 of the binary32 value with IEEE bits b (through a volatile, as a caller's register value). */
int32_t r45_rne(uint32_t b) {
    float f;
    memcpy(&f, &b, sizeof(f));
    volatile float x = f;
    return rt_neon_rne_i32(x);
}

/* fesetround for mode 0 nearest, 1 upward, 2 downward, 3 toward zero; 0 on success. */
int32_t r45_round(int32_t m) {
    return fesetround(m == 1 ? FE_UPWARD : m == 2 ? FE_DOWNWARD : m == 3 ? FE_TOWARDZERO : FE_TONEAREST);
}
