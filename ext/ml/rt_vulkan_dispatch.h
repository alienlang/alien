#ifndef ALIEN_ML_RT_VULKAN_DISPATCH_H
#define ALIEN_ML_RT_VULKAN_DISPATCH_H

#include "rt_vulkan_ops.h"

/* Tensor slots stay host-owned (including DLPack pins). The daemon validates
 * dtype, extent and aliasing before making these byte views of its slots.
 * Only the active slices are staged; the destination tail is never changed. */
typedef struct {
    const void *data;
    size_t bytes;
    bool present; /* distinguishes a zero-length input from optional RMSNorm weights */
} RtVulkanInput;

typedef enum {
    RT_VK_ADD, RT_VK_SWIGLU, RT_VK_RMSNORM, RT_VK_SOFTMAX,
    RT_VK_ROPE, RT_VK_GEMM, RT_VK_GEMV, RT_VK_Q8_GEMV
} RtVulkanOp;

typedef struct {
    RtVulkanOp op;
    RtVulkanInput in[3];
    void *out;
    size_t out_bytes;
    uint32_t m, n, k; /* row/unary ops use m=rows, n=width; RoPE also uses k=positions */
    bool ta, tb;      /* RoPE uses tb for inverse rotation */
    float eps;
} RtVulkanJob;

/* Submits synchronously; host output changes only on success. Owns and frees
 * all temporary Vulkan handles, including after partial allocation failures. */
RtVulkanStatus rt_vulkan_run_job(RtVulkanCtx *ctx, const RtVulkanJob *job);

#endif
