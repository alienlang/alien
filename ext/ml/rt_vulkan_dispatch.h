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
    RT_VK_ROPE, RT_VK_GEMM, RT_VK_GEMV, RT_VK_Q8_GEMV,
    RT_VK_EMBED, RT_VK_Q4_GEMV, RT_VK_SDPA,
    RT_VK_CAST_F32_F16, RT_VK_CAST_F16_F32, RT_VK_COPY_STRIDED, RT_VK_Q4_GEMM
} RtVulkanOp;

/* Field use per op (inputs in[] follow the rt_vulkan_* binding order):
 *   row/unary ops: m = rows, n = width; RoPE also k = positions and tb = inverse rotation
 *   EMBED:  in = {table, ids}, m = T, n = D, k = V, g = RtVulkanIdKind
 *   Q4:     in = {a, W, scales}, n = N, k = K, g = group size (Q4_GEMM also m = M)
 *   SDPA:   in = {Q, K, V}, b/h/h_kv/kv_cap = B/H/H_kv/Sk_cap, m = Sq, n = Sk, k = D, scale, tb = causal
 *   CAST:   in = {x}, n = element count
 *   COPY:   in = {src}, copy = RtVulkanCopy3D descriptor */
typedef struct {
    RtVulkanOp op;
    RtVulkanInput in[3];
    void *out;
    size_t out_bytes;
    uint32_t m, n, k;
    bool ta, tb;
    float eps;
    uint32_t g;
    uint32_t b, h, h_kv, kv_cap;
    float scale;
    RtVulkanCopy3D copy;
} RtVulkanJob;

/* Submits synchronously; host output changes only on success. Owns and frees
 * all temporary Vulkan handles, including after partial allocation failures. */
RtVulkanStatus rt_vulkan_run_job(RtVulkanCtx *ctx, const RtVulkanJob *job);

#endif
