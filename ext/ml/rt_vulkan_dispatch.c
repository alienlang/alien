#include "rt_vulkan_dispatch.h"

/* All handles are private to the job. Even in-place host operations use a
 * separate GPU destination, leaving the original intact on failure. */
static RtVulkanStatus run(RtVulkanCtx *ctx, const RtVulkanJob *j, const uint64_t *h, uint64_t dst) {
    switch (j->op) {
        case RT_VK_ADD: return rt_vulkan_add_f32(ctx, h[0], h[1], dst, j->n);
        case RT_VK_SWIGLU: return rt_vulkan_swiglu_f32(ctx, h[0], h[1], dst, j->n);
        case RT_VK_RMSNORM: return rt_vulkan_rmsnorm_f32(ctx, h[0], h[1], dst, j->m, j->n, j->eps);
        case RT_VK_SOFTMAX: return rt_vulkan_softmax_f32(ctx, h[0], dst, j->m, j->n);
        case RT_VK_ROPE: return rt_vulkan_rope_f32(ctx, h[0], h[1], h[2], dst, j->m, j->k, j->n, j->tb);
        case RT_VK_GEMM: return rt_vulkan_gemm_f32(ctx, h[0], h[1], dst, j->m, j->n, j->k, j->ta, j->tb);
        case RT_VK_GEMV: return rt_vulkan_gemv_f32(ctx, h[0], h[1], dst, j->n, j->k, j->tb);
        case RT_VK_Q8_GEMV: return rt_vulkan_q8_0_gemv(ctx, h[0], h[1], h[2], dst, j->n, j->k);
        case RT_VK_EMBED: return rt_vulkan_embed_f32(ctx, h[0], h[1], dst, j->m, j->n, j->k, (RtVulkanIdKind)j->g);
        case RT_VK_Q4_GEMV: return rt_vulkan_q4_g32_gemv(ctx, h[0], h[1], h[2], dst, j->n, j->k, j->g);
        case RT_VK_SDPA:
            return rt_vulkan_sdpa_f32(ctx, h[0], h[1], h[2], dst, j->b, j->h, j->h_kv, j->m, j->n, j->kv_cap, j->k,
                                      j->scale, j->tb);
        case RT_VK_CAST_F32_F16: return rt_vulkan_cast_f32_to_f16(ctx, h[0], dst, j->n);
        case RT_VK_CAST_F16_F32: return rt_vulkan_cast_f16_to_f32(ctx, h[0], dst, j->n);
        case RT_VK_COPY_STRIDED: return rt_vulkan_copy_strided_f32(ctx, h[0], dst, &j->copy);
        case RT_VK_Q4_GEMM: return rt_vulkan_q4_g32_gemm(ctx, h[0], h[1], h[2], dst, j->m, j->n, j->k, j->g);
    }
    return RT_VULKAN_ERR_INVALID_ARG;
}

RtVulkanStatus rt_vulkan_run_job(RtVulkanCtx *ctx, const RtVulkanJob *j) {
    if (!ctx || !j || (j->out_bytes && !j->out)) return RT_VULKAN_ERR_INVALID_ARG;
    if (j->out_bytes == 0) return RT_VULKAN_OK;
    uint64_t h[3] = {0}, dst = 0;
    RtVulkanStatus status = RT_VULKAN_OK;
    for (size_t i = 0; i < 3 && status == RT_VULKAN_OK; ++i) {
        if (!j->in[i].present) continue;
        status = rt_vulkan_alloc(ctx, j->in[i].bytes, &h[i]);
        if (status == RT_VULKAN_OK) status = rt_vulkan_upload(ctx, h[i], j->in[i].data, j->in[i].bytes);
    }
    if (status == RT_VULKAN_OK) status = rt_vulkan_alloc(ctx, j->out_bytes, &dst);
    /* Strided copy (and odd-n FP16 cast with trailing bytes) only overwrites a subset of dst;
     * seed dst with the caller's existing output buffer so untouched elements stay intact. */
    if (status == RT_VULKAN_OK &&
        (j->op == RT_VK_COPY_STRIDED ||
         (j->op == RT_VK_CAST_F32_F16 && (j->n & 1u) != 0u && j->out_bytes > (size_t)j->n * 2u))) {
        status = rt_vulkan_upload(ctx, dst, j->out, j->out_bytes);
    }
    if (status == RT_VULKAN_OK) status = run(ctx, j, h, dst);
    if (status == RT_VULKAN_OK) status = rt_vulkan_download(ctx, dst, j->out, j->out_bytes);
    if (dst) (void)rt_vulkan_free(ctx, dst);
    for (size_t i = 0; i < 3; ++i) if (h[i]) (void)rt_vulkan_free(ctx, h[i]);
    return status;
}
