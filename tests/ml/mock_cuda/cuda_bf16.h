/* Self-contained mock cuda_bf16.h for CPU-only host testing of AlienServe. */
#ifndef AS_MOCK_CUDA_BF16_H
#define AS_MOCK_CUDA_BF16_H

#include <stdint.h>
#include <string.h>
#include "cuda_runtime.h"

struct __nv_bfloat16 {
    uint16_t raw;
};
struct __nv_bfloat162 {
    __nv_bfloat16 x;
    __nv_bfloat16 y;
};

static __host__ __device__ inline float __bfloat162float(__nv_bfloat16 a) {
    uint32_t u = (uint32_t)a.raw << 16;
    float f = 0.0f;
    memcpy(&f, &u, sizeof(f));
    return f;
}

static __host__ __device__ inline __nv_bfloat16 __float2bfloat16(float f) {
    uint32_t u = 0;
    memcpy(&u, &f, sizeof(u));
    __nv_bfloat16 r;
    if ((u & 0x7FFFFFFFu) > 0x7F800000u) {
        r.raw = (uint16_t)((u >> 16) | 0x0040u);
        return r;
    }
    uint32_t lsb = (u >> 16) & 1u;
    uint32_t round_bias = 0x7FFFu + lsb;
    r.raw = (uint16_t)((u + round_bias) >> 16);
    return r;
}

static __host__ __device__ inline __nv_bfloat16 __float2bfloat16_rn(float f) {
    return __float2bfloat16(f);
}

static __host__ __device__ inline float2 __bfloat1622float2(__nv_bfloat162 a) {
    return make_float2(__bfloat162float(a.x), __bfloat162float(a.y));
}

static __host__ __device__ inline __nv_bfloat162 __floats2bfloat162_rn(float a, float b) {
    __nv_bfloat162 r;
    r.x = __float2bfloat16(a);
    r.y = __float2bfloat16(b);
    return r;
}

static __host__ __device__ inline __nv_bfloat162 __float22bfloat162_rn(float2 a) {
    return __floats2bfloat162_rn(a.x, a.y);
}

static __host__ __device__ inline __nv_bfloat162 __halves2bfloat162(__nv_bfloat16 a, __nv_bfloat16 b) {
    __nv_bfloat162 r{a, b};
    return r;
}

#endif /* AS_MOCK_CUDA_BF16_H */
