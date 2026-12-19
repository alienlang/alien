/* Minimal pure-OSS CUDA FP8 mock header for GPU-free AlienVLM host verification. */
#ifndef ALIEN_VLM_MOCK_CUDA_FP8_H
#define ALIEN_VLM_MOCK_CUDA_FP8_H

#include <cstdint>
#include "cuda_runtime.h"

struct __nv_fp8_e4m3 {
    uint8_t __x;
    __host__ __device__ operator float() const { return (float)__x; }
};

#endif
