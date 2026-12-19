/* Minimal pure-OSS CUDA BF16 mock header for GPU-free AlienVLM host verification. */
#ifndef ALIEN_VLM_MOCK_CUDA_BF16_H
#define ALIEN_VLM_MOCK_CUDA_BF16_H

#include <cstdint>
#include <cstring>
#include "cuda_runtime.h"

struct __nv_bfloat16 {
    uint16_t raw;
};

struct __nv_bfloat162 {
    __nv_bfloat16 x;
    __nv_bfloat16 y;
};

static inline __host__ __device__ float __bfloat162float(__nv_bfloat16 v) {
    uint32_t u = ((uint32_t)v.raw) << 16;
    float f = 0.0f;
    std::memcpy(&f, &u, sizeof(f));
    return f;
}

static inline __host__ __device__ __nv_bfloat16 __float2bfloat16_rn(float f) {
    uint32_t u = 0;
    std::memcpy(&u, &f, sizeof(u));
    uint32_t lsb = (u >> 16) & 1u;
    uint32_t rb = 0x7FFFu + lsb;
    uint16_t r = (uint16_t)((u + rb) >> 16);
    if ((u & 0x7FFFFFFFu) > 0x7F800000u) r = 0x7FC0u;
    return __nv_bfloat16{r};
}

static inline __host__ __device__ float2 __bfloat1622float2(__nv_bfloat162 v) {
    return make_float2(__bfloat162float(v.x), __bfloat162float(v.y));
}

static inline __host__ __device__ __nv_bfloat162 __floats2bfloat162_rn(float a, float b) {
    return __nv_bfloat162{__float2bfloat16_rn(a), __float2bfloat16_rn(b)};
}

#endif
