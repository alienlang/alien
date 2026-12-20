/* Self-contained exact IEEE-754 FP16 mock header for GPU-free host testing of ext/ml/hopper. */
#ifndef ALIEN_H100_MOCK_CUDA_FP16_H
#define ALIEN_H100_MOCK_CUDA_FP16_H

#include <stdint.h>
#include <string.h>
#include "cuda_runtime.h"

struct __half {
    uint16_t raw;
};
struct __half2 {
    __half x;
    __half y;
};

static __host__ __device__ inline float __half2float(__half h) {
    uint32_t s = (uint32_t)(h.raw >> 15) & 1u;
    uint32_t e = (uint32_t)(h.raw >> 10) & 0x1Fu;
    uint32_t m = (uint32_t)h.raw & 0x3FFu;
    uint32_t out = 0;
    if (e == 0) {
        if (m == 0) {
            out = s << 31;
        } else {
            e = 1;
            while ((m & 0x400u) == 0) { m <<= 1; e--; }
            m &= 0x3FFu;
            out = (s << 31) | ((e + 112u) << 23) | (m << 13);
        }
    } else if (e == 31) {
        out = (s << 31) | 0x7F800000u | (m << 13);
    } else {
        out = (s << 31) | ((e + 112u) << 23) | (m << 13);
    }
    float f = 0.0f;
    memcpy(&f, &out, sizeof(f));
    return f;
}

static __host__ __device__ inline __half __float2half_rn(float f) {
    uint32_t u = 0;
    memcpy(&u, &f, sizeof(u));
    uint16_t sign = (uint16_t)((u >> 16) & 0x8000u);
    uint32_t exp = (u >> 23) & 0xFFu;
    uint32_t mant = u & 0x7FFFFFu;
    __half r;
    if (exp == 0xFFu) {
        if (mant != 0) r.raw = (uint16_t)(sign | 0x7E00u | (uint16_t)(mant >> 13));
        else r.raw = (uint16_t)(sign | 0x7C00u);
        return r;
    }
    int32_t he = (int32_t)exp - 127 + 15;
    if (he >= 31) {
        r.raw = (uint16_t)(sign | 0x7C00u);
        return r;
    }
    if (he <= 0) {
        if (he < -10) { r.raw = sign; return r; }
        uint32_t full = mant | 0x800000u;
        uint32_t shift = (uint32_t)(14 - he);
        uint32_t half_bit = 1u << (shift - 1u);
        uint32_t rem_mask = (1u << shift) - 1u;
        uint32_t rem = full & rem_mask;
        uint32_t q = full >> shift;
        if (rem > half_bit || (rem == half_bit && (q & 1u))) q++;
        r.raw = (uint16_t)(sign | (uint16_t)q);
        return r;
    }
    uint32_t rem = mant & 0x1FFFu;
    uint32_t q = mant >> 13;
    if (rem > 0x1000u || (rem == 0x1000u && (q & 1u))) {
        q++;
        if (q == 0x400u) {
            q = 0;
            he++;
            if (he >= 31) { r.raw = (uint16_t)(sign | 0x7C00u); return r; }
        }
    }
    r.raw = (uint16_t)(sign | ((uint16_t)he << 10) | (uint16_t)q);
    return r;
}

static __host__ __device__ inline uint16_t __half_as_ushort(__half h) { return h.raw; }
static __host__ __device__ inline __half __ushort_as_half(uint16_t u) { __half h{u}; return h; }
static __host__ __device__ inline __half2 __halves2half2(__half a, __half b) { __half2 r{a, b}; return r; }
static __host__ __device__ inline __half2 __floats2half2_rn(float a, float b) {
    return __halves2half2(__float2half_rn(a), __float2half_rn(b));
}
static __host__ __device__ inline float2 __half22float2(__half2 a) {
    return make_float2(__half2float(a.x), __half2float(a.y));
}
static __host__ __device__ inline __half2 __hsub2(__half2 a, __half2 b) {
    return __floats2half2_rn(__half2float(a.x) - __half2float(b.x),
                             __half2float(a.y) - __half2float(b.y));
}

#endif /* ALIEN_H100_MOCK_CUDA_FP16_H */
