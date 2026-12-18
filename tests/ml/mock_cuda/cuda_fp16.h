/* Self-contained mock cuda_fp16.h for CPU-only host testing of AlienServe. */
#ifndef AS_MOCK_CUDA_FP16_H
#define AS_MOCK_CUDA_FP16_H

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

static __host__ __device__ inline __half __float2half(float f) {
    uint32_t u = 0;
    memcpy(&u, &f, sizeof(u));
    uint16_t s = (uint16_t)((u >> 16) & 0x8000u);
    int32_t e = (int32_t)((u >> 23) & 0xFFu) - 127 + 15;
    uint32_t m = u & 0x7FFFFFu;
    __half r;
    if (e <= 0) { r.raw = s; }
    else if (e >= 31) { r.raw = (uint16_t)(s | 0x7C00u); }
    else { r.raw = (uint16_t)(s | ((uint16_t)e << 10) | (uint16_t)(m >> 13)); }
    return r;
}

static __host__ __device__ inline __half2 __halves2half2(__half a, __half b) {
    __half2 r{a, b};
    return r;
}

static __host__ __device__ inline __half2 __low2half2(__half2 a) {
    __half2 r{a.x, a.x};
    return r;
}

static __host__ __device__ inline __half2 __high2half2(__half2 a) {
    __half2 r{a.y, a.y};
    return r;
}

static __host__ __device__ inline __half2 __float22half2_rn(float2 a) {
    __half2 r{__float2half(a.x), __float2half(a.y)};
    return r;
}

static __host__ __device__ inline __half2 __floats2half2_rn(float a, float b) {
    __half2 r{__float2half(a), __float2half(b)};
    return r;
}

static __host__ __device__ inline float2 __half22float2(__half2 a) {
    return make_float2(__half2float(a.x), __half2float(a.y));
}

static __host__ __device__ inline __half2 __hadd2(__half2 a, __half2 b) {
    return __halves2half2(__float2half(__half2float(a.x) + __half2float(b.x)),
                          __float2half(__half2float(a.y) + __half2float(b.y)));
}

static __host__ __device__ inline __half2 __hmul2(__half2 a, __half2 b) {
    return __halves2half2(__float2half(__half2float(a.x) * __half2float(b.x)),
                          __float2half(__half2float(a.y) * __half2float(b.y)));
}

#endif /* AS_MOCK_CUDA_FP16_H */
