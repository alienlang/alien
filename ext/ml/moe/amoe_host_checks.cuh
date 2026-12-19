/* AlienMoE -- Host-side context, weight-span, and virtual-address non-overlap
 * enforcement plus AlienMoeEngine internal struct definition.
 */
#ifndef AMOE_HOST_CHECKS_CUH
#define AMOE_HOST_CHECKS_CUH

#include "amoe_plan.cuh"
#include <cuda.h>
#include <cuda_runtime.h>

struct AlienMoeEngine {
    AlienMoeConfig    cfg;
    AmoeWorkspacePlan plan;
    CUcontext         primary_ctx;
    int32_t           arch_major;
    int32_t           arch_minor;
    int32_t           num_sms;
    int32_t           poisoned;
    int32_t           weights_bound;
    int32_t           owns_arena;
    uint8_t          *arena;
    size_t            arena_bytes;
    cudaStream_t      shared_stream;
    cudaEvent_t       ev_fork;
    cudaEvent_t       ev_join;
    AlienMoeWeights   w;
    CUtensorMap       tmap_x64;
    CUtensorMap       tmap_inter64;
    CUtensorMap       tmap_wgu;
    CUtensorMap       tmap_wd;
    int32_t           tma_act_ready;
    int32_t           tma_w_ready;
    uint32_t          last_dispatch_flags;
};

static inline int32_t amoe_check_device_ctx(const AlienMoeEngine *eng) {
    if (!eng) return AMOE_ERR_INVALID_ARG;
    if (eng->poisoned) return AMOE_ERR_POISONED;
    int dev = -1;
    if (cudaGetDevice(&dev) != cudaSuccess) return AMOE_ERR_CUDA;
    if (dev != eng->cfg.device_id) return AMOE_ERR_DEVICE_MISMATCH;
    CUcontext cur = nullptr;
    if (cuCtxGetCurrent(&cur) != CUDA_SUCCESS) return AMOE_ERR_CUDA;
    if (cur != eng->primary_ctx) return AMOE_ERR_DEVICE_MISMATCH;
    return AMOE_OK;
}

static inline int amoe_stream_capturing(cudaStream_t stream, int *out_cap) {
    cudaStreamCaptureStatus st = cudaStreamCaptureStatusNone;
    cudaError_t err = cudaStreamIsCapturing(stream, &st);
    if (err != cudaSuccess) return 0;
    *out_cap = (st != cudaStreamCaptureStatusNone) ? 1 : 0;
    return 1;
}

static inline int32_t amoe_require_span(const void *ptr, size_t bytes, size_t req,
                                        size_t align, AmoeSpan *out) {
    int r = amoe_span_valid(ptr, bytes, req, align, out);
    if (r == -1) return AMOE_ERR_MISALIGNED;
    if (r == 0) return AMOE_ERR_INVALID_ARG;
    return AMOE_OK;
}

static inline int32_t amoe_require_null_span(const void *ptr, size_t bytes) {
    if (ptr != nullptr || bytes != 0) return AMOE_ERR_INVALID_ARG;
    return AMOE_OK;
}

static inline size_t amoe_weight_bytes(uint64_t E, uint64_t N, uint64_t K, int32_t dtype) {
    if (dtype == AMOE_DTYPE_BF16) return (size_t)(E * N * K * 2ull);
    if (dtype == AMOE_DTYPE_W4A16) return (size_t)(E * N * (K >> 1));
    return (size_t)(E * N * K);
}

static inline size_t amoe_scale_bytes(uint64_t E, uint64_t N, uint64_t K,
                                      int32_t dtype, int32_t fp8_scale_mode) {
    if (dtype == AMOE_DTYPE_BF16) return 0;
    if (dtype == AMOE_DTYPE_W4A16) return (size_t)(E * N * (K >> 7) * 4ull);
    if (fp8_scale_mode == AMOE_FP8_SCALE_BLOCK_128)
        return (size_t)(E * (N >> 7) * (K >> 7) * 4ull);
    return (size_t)(E * N * 4ull);
}

static inline int32_t amoe_validate_weights_and_arena(
    const AlienMoeEngine *eng, const AlienMoeWeights *w) {
    if (!w) return AMOE_ERR_INVALID_ARG;
    if (w->struct_size != (uint32_t)sizeof(AlienMoeWeights)) return AMOE_ERR_INVALID_ARG;
    if (w->abi_version != ALIEN_MOE_ABI_VERSION) return AMOE_ERR_INVALID_ARG;

    const AlienMoeConfig &c = eng->cfg;
    AmoeSpan arena_sp{(uintptr_t)eng->arena, eng->arena_bytes};
    size_t w_align = (eng->arch_major >= 9) ? 128u : 16u;
    AmoeSpan spans[9];
    int nsp = 0;

    if (c.dispatch_only == 1) {
        if (amoe_require_null_span(w->w_gate_up, w->w_gate_up_bytes) != AMOE_OK ||
            amoe_require_null_span(w->s_gate_up, w->s_gate_up_bytes) != AMOE_OK ||
            amoe_require_null_span(w->w_down, w->w_down_bytes) != AMOE_OK ||
            amoe_require_null_span(w->s_down, w->s_down_bytes) != AMOE_OK ||
            amoe_require_null_span(w->w_shared_gu, w->w_shared_gu_bytes) != AMOE_OK ||
            amoe_require_null_span(w->s_shared_gu, w->s_shared_gu_bytes) != AMOE_OK ||
            amoe_require_null_span(w->w_shared_down, w->w_shared_down_bytes) != AMOE_OK ||
            amoe_require_null_span(w->s_shared_down, w->s_shared_down_bytes) != AMOE_OK)
            return AMOE_ERR_INVALID_ARG;
    } else {
        uint64_t E = (uint64_t)c.num_experts, D = (uint64_t)c.hidden_dim, I = (uint64_t)c.moe_inter_dim;
        size_t req_wgu = amoe_weight_bytes(E, 2 * I, D, c.dtype);
        size_t req_wd  = amoe_weight_bytes(E, D, I, c.dtype);
        size_t req_sgu = amoe_scale_bytes(E, 2 * I, D, c.dtype, c.fp8_scale_mode);
        size_t req_sd  = amoe_scale_bytes(E, D, I, c.dtype, c.fp8_scale_mode);
        int32_t st;
        if ((st = amoe_require_span(w->w_gate_up, w->w_gate_up_bytes, req_wgu, w_align, &spans[nsp++])) != AMOE_OK) return st;
        if ((st = amoe_require_span(w->w_down, w->w_down_bytes, req_wd, w_align, &spans[nsp++])) != AMOE_OK) return st;
        if (req_sgu == 0) {
            if (amoe_require_null_span(w->s_gate_up, w->s_gate_up_bytes) != AMOE_OK ||
                amoe_require_null_span(w->s_down, w->s_down_bytes) != AMOE_OK) return AMOE_ERR_INVALID_ARG;
        } else {
            if ((st = amoe_require_span(w->s_gate_up, w->s_gate_up_bytes, req_sgu, 16u, &spans[nsp++])) != AMOE_OK) return st;
            if ((st = amoe_require_span(w->s_down, w->s_down_bytes, req_sd, 16u, &spans[nsp++])) != AMOE_OK) return st;
        }
        if (c.shared_inter_dim > 0) {
            uint64_t Is = (uint64_t)c.shared_inter_dim;
            size_t rw_sgu = amoe_weight_bytes(1, 2 * Is, D, c.dtype);
            size_t rw_sd  = amoe_weight_bytes(1, D, Is, c.dtype);
            size_t rs_sgu = amoe_scale_bytes(1, 2 * Is, D, c.dtype, c.fp8_scale_mode);
            size_t rs_sd  = amoe_scale_bytes(1, D, Is, c.dtype, c.fp8_scale_mode);
            if ((st = amoe_require_span(w->w_shared_gu, w->w_shared_gu_bytes, rw_sgu, w_align, &spans[nsp++])) != AMOE_OK) return st;
            if ((st = amoe_require_span(w->w_shared_down, w->w_shared_down_bytes, rw_sd, w_align, &spans[nsp++])) != AMOE_OK) return st;
            if (rs_sgu == 0) {
                if (amoe_require_null_span(w->s_shared_gu, w->s_shared_gu_bytes) != AMOE_OK ||
                    amoe_require_null_span(w->s_shared_down, w->s_shared_down_bytes) != AMOE_OK) return AMOE_ERR_INVALID_ARG;
            } else {
                if ((st = amoe_require_span(w->s_shared_gu, w->s_shared_gu_bytes, rs_sgu, 16u, &spans[nsp++])) != AMOE_OK) return st;
                if ((st = amoe_require_span(w->s_shared_down, w->s_shared_down_bytes, rs_sd, 16u, &spans[nsp++])) != AMOE_OK) return st;
            }
        } else {
            if (amoe_require_null_span(w->w_shared_gu, w->w_shared_gu_bytes) != AMOE_OK ||
                amoe_require_null_span(w->s_shared_gu, w->s_shared_gu_bytes) != AMOE_OK ||
                amoe_require_null_span(w->w_shared_down, w->w_shared_down_bytes) != AMOE_OK ||
                amoe_require_null_span(w->s_shared_down, w->s_shared_down_bytes) != AMOE_OK)
                return AMOE_ERR_INVALID_ARG;
        }
    }

    if (c.router_mode == AMOE_ROUTER_SOFTMAX) {
        if (amoe_require_null_span(w->router_bias, w->router_bias_bytes) != AMOE_OK)
            return AMOE_ERR_INVALID_ARG;
    } else if (w->router_bias != nullptr || w->router_bias_bytes != 0) {
        int32_t st = amoe_require_span(w->router_bias, w->router_bias_bytes,
                                       (size_t)c.num_experts * 4u, 16u, &spans[nsp++]);
        if (st != AMOE_OK) return st;
    }

    for (int i = 0; i < nsp; ++i) {
        if (amoe_spans_overlap(arena_sp, spans[i])) return AMOE_ERR_INVALID_ARG;
    }
    return AMOE_OK;
}

static inline int amoe_overlaps_bound_weights(const AlienMoeEngine *eng, AmoeSpan s) {
    if (!eng->weights_bound) return 0;
    const AlienMoeWeights &w = eng->w;
    AmoeSpan ws[9] = {
        {(uintptr_t)w.w_gate_up, w.w_gate_up_bytes},
        {(uintptr_t)w.s_gate_up, w.s_gate_up_bytes},
        {(uintptr_t)w.w_down, w.w_down_bytes},
        {(uintptr_t)w.s_down, w.s_down_bytes},
        {(uintptr_t)w.w_shared_gu, w.w_shared_gu_bytes},
        {(uintptr_t)w.s_shared_gu, w.s_shared_gu_bytes},
        {(uintptr_t)w.w_shared_down, w.w_shared_down_bytes},
        {(uintptr_t)w.s_shared_down, w.s_shared_down_bytes},
        {(uintptr_t)w.router_bias, w.router_bias_bytes}
    };
    for (int i = 0; i < 9; ++i) {
        if (amoe_spans_overlap(s, ws[i])) return 1;
    }
    return 0;
}

#endif /* AMOE_HOST_CHECKS_CUH */
