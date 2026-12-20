/* Self-contained exact IEEE-754 FP8 E4M3FN mock header for GPU-free host testing of ext/ml/hopper. */
#ifndef ALIEN_H100_MOCK_CUDA_FP8_H
#define ALIEN_H100_MOCK_CUDA_FP8_H

#include <math.h>
#include <stdint.h>
#include <string.h>
#include "cuda_runtime.h"

struct __nv_fp8_e4m3 {
    uint8_t __x;

    __host__ __device__ __nv_fp8_e4m3() : __x(0) {}
    __host__ __device__ explicit __nv_fp8_e4m3(float f) : __x(from_float_satfinite(f)) {}

    static __host__ __device__ inline uint8_t from_float_satfinite(float f) {
        uint32_t u = __float_as_uint(f);
        uint8_t sign = (uint8_t)((u >> 24) & 0x80u);
        uint32_t abs_u = u & 0x7FFFFFFFu;
        if (abs_u > 0x7F800000u) return (uint8_t)(sign | 0x7Fu); /* NaN -> 0x7F/0xFF */
        float af = fabsf(f);
        if (af >= 448.0f) return (uint8_t)(sign | 0x7Eu);        /* satfinite clamp +-448.0 */
        if (af == 0.0f) return sign;
        /* E4M3FN: bias=7, exp in [1..15], subnormal exp=0 scale 2^-9, max=0x7E (448.0). */
        int e = 0;
        float frac = frexpf(af, &e); /* af = frac * 2^e, frac in [0.5, 1) */
        int unbiased = e - 1;        /* af = (2*frac) * 2^unbiased, 2*frac in [1, 2) */
        if (unbiased < -6) {
            /* Subnormal: units of 2^-9 */
            float scaled = ldexpf(af, 9);
            int q = (int)nearbyintf(scaled);
            if (q >= 8) return (uint8_t)(sign | 0x08u); /* rounded up to min normal 2^-6 */
            if (q <= 0) return sign;
            return (uint8_t)(sign | (uint8_t)q);
        }
        int biased = unbiased + 7;
        float m_scaled = (2.0f * frac - 1.0f) * 8.0f; /* in [0, 8) */
        int m = (int)nearbyintf(m_scaled);
        if (m >= 8) {
            m = 0;
            biased++;
            if (biased >= 15 && m >= 7) return (uint8_t)(sign | 0x7Eu);
        }
        if (biased == 15 && m >= 7) return (uint8_t)(sign | 0x7Eu);
        if (biased > 15) return (uint8_t)(sign | 0x7Eu);
        return (uint8_t)(sign | ((uint8_t)biased << 3) | (uint8_t)m);
    }

    __host__ __device__ explicit operator float() const {
        uint8_t sign = (__x >> 7) & 1u;
        uint8_t exp = (__x >> 3) & 0x0Fu;
        uint8_t mant = __x & 0x07u;
        if (exp == 15u && mant == 7u) return NAN;
        float v = 0.0f;
        if (exp == 0u) {
            v = ldexpf((float)mant, -9);
        } else {
            v = ldexpf(1.0f + (float)mant * 0.125f, (int)exp - 7);
        }
        return sign ? -v : v;
    }
};

#endif /* ALIEN_H100_MOCK_CUDA_FP8_H */
