/* AMPK CPU kernel entry points shared by every tier (docs/ALIEN-ML-MOBILE-DESIGN.md, Sections 5.4,
 * 5.5 and 8). Each tier provides the same functions with a tier suffix; the results are bit-identical
 * across tiers for every successful call. */
#ifndef AMPK_KERNELS_H
#define AMPK_KERNELS_H

#include <stddef.h>
#include <stdint.h>

#include "ampk_numerics.h"

/* Quantize k binary32 activations (k a multiple of 32) to k / 32 A8_32 blocks (Section 5.4).
 * Returns AMPK_OK, AMPK_ERR_NONFINITE (a NaN or infinite input) or AMPK_ERR_RANGE (scale overflow);
 * on an error the output is unspecified. */
typedef int (*ampk_quant_a8_32_fn)(const float *x, size_t k, uint8_t *out);

/* Dot product of one row of nb Q8_0 (or Q4_0) blocks with nb A8_32 blocks (Section 5.5). */
typedef float (*ampk_dot_qa8_fn)(const uint8_t *w, const uint8_t *a, size_t nb);

/* Dot product of two binary32 vectors of length n with the eight-partial rule (Section 5.5). */
typedef float (*ampk_dot_f32_fn)(const float *x, const float *y, size_t n);

int ampk_quant_a8_32_scalar(const float *x, size_t k, uint8_t *out);
float ampk_dot_q8_0_a8_32_scalar(const uint8_t *w, const uint8_t *a, size_t nb);
float ampk_dot_q4_0_a8_32_scalar(const uint8_t *w, const uint8_t *a, size_t nb);
float ampk_dot_f32_scalar(const float *x, const float *y, size_t n);

#endif /* AMPK_KERNELS_H */
