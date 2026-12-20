/* AlienMoE -- Public C11 ABI implementation: lifecycle, primary-context binding,
 * zero-allocation forward / forward_routed / gate_dispatch, fault query, W4T packer,
 * and shared-stream pre-join recovery / AMOE_ERR_POISONED quarantine.
 */
#include "amoe_launch.cuh"
#include <stdlib.h>
#include <string.h>

#ifdef AMOE_TEST_FAULT_INJECT
/* Compile-time-gated test-only fault injection (absent from production libs):
 * 1 = inject failure AFTER shared_branch queued work, BEFORE ev_join (eager drains -> AMOE_ERR_CUDA; capture -> AMOE_ERR_CUDA)
 * 2 = inject failure AFTER ev_join recorded, during routed launch (eager drains -> AMOE_ERR_CUDA; capture -> AMOE_ERR_CUDA)
 * 3 = inject failure AFTER shared_branch queued work + drain failure (-> AMOE_ERR_POISONED)
 */
static int g_amoe_test_inject_mode = 0;
static int g_amoe_test_create_fail_step = 0; /* 0=off, 2=fail x_perm clear, 3=fail inter clear, 4=fail inter+drain */
extern "C" void amoe_test_set_fault_inject(int mode) { g_amoe_test_inject_mode = mode; }
extern "C" void amoe_test_set_create_fail(int step) { g_amoe_test_create_fail_step = step; }
#endif

static inline int32_t amoe_drain_or_poison(AlienMoeEngine *eng, cudaStream_t stream,
                                           int capturing, int shared_armed) {
    if (!shared_armed) return AMOE_ERR_CUDA;
    if (capturing) {
        /* Close the forked capture edge so cudaStreamEndCapture() can cleanly
         * terminate and let the caller discard the partial graph without 904. */
        (void)cudaEventRecord(eng->ev_join, eng->shared_stream);
        (void)cudaStreamWaitEvent(stream, eng->ev_join, 0);
        return AMOE_ERR_CUDA;
    }
#ifdef AMOE_TEST_FAULT_INJECT
    if (g_amoe_test_inject_mode == 3) {
        g_amoe_test_inject_mode = 0;
        eng->poisoned = 1;
        return AMOE_ERR_POISONED;
    }
#endif
    if (cudaStreamSynchronize(eng->shared_stream) != cudaSuccess) {
        eng->poisoned = 1;
        return AMOE_ERR_POISONED;
    }
    return AMOE_ERR_CUDA;
}

extern "C" {

int32_t alien_moe_workspace_bytes(const AlienMoeConfig *cfg, size_t *out_bytes) {
    if (!cfg || !out_bytes) return AMOE_ERR_INVALID_ARG;
    AmoeWorkspacePlan plan;
    int32_t st = amoe_plan_workspace(cfg, &plan);
    if (st != AMOE_OK) return st;
    *out_bytes = plan.total_bytes;
    return AMOE_OK;
}

int32_t alien_moe_w4t_bytes(int32_t E, int32_t N, int32_t K,
                            size_t *out_w_bytes, size_t *out_s_bytes) {
    if (!out_w_bytes || !out_s_bytes) return AMOE_ERR_INVALID_ARG;
    int32_t st = amoe_validate_w4_dims(E, N, K);
    if (st != AMOE_OK) return st;
    *out_w_bytes = (size_t)((uint64_t)E * (uint64_t)N * ((uint64_t)K >> 1));
    *out_s_bytes = (size_t)((uint64_t)E * (uint64_t)N * ((uint64_t)K >> 7) * 4ull);
    return AMOE_OK;
}

int32_t alien_moe_create(const AlienMoeConfig *cfg, void *external_workspace_or_null,
                         size_t workspace_bytes, AlienMoeEngine **out_engine) {
    if (!cfg || !out_engine) return AMOE_ERR_INVALID_ARG;
    *out_engine = nullptr;

    AmoeWorkspacePlan plan;
    int32_t st = amoe_plan_workspace(cfg, &plan);
    if (st != AMOE_OK) return st;

    int dev_count = 0;
    if (cudaGetDeviceCount(&dev_count) != cudaSuccess || cfg->device_id >= dev_count)
        return AMOE_ERR_INVALID_ARG;
    if (cudaSetDevice(cfg->device_id) != cudaSuccess) return AMOE_ERR_CUDA;

    cudaDeviceProp prop{};
    if (cudaGetDeviceProperties(&prop, cfg->device_id) != cudaSuccess) return AMOE_ERR_CUDA;
    if (prop.major < 8) return AMOE_ERR_UNSUPPORTED_ARCH;

    if (cudaFree(nullptr) != cudaSuccess) return AMOE_ERR_CUDA;
    CUcontext pctx = nullptr;
    if (cuCtxGetCurrent(&pctx) != CUDA_SUCCESS || !pctx) return AMOE_ERR_CUDA;

    uint8_t *arena = nullptr;
    int32_t owns_arena = 0;
    if (external_workspace_or_null != nullptr) {
        AmoeSpan sp{};
        st = amoe_require_span(external_workspace_or_null, workspace_bytes,
                               plan.total_bytes, AMOE_ALIGN_BYTES, &sp);
        if (st != AMOE_OK) return st;
        arena = static_cast<uint8_t *>(external_workspace_or_null);
    } else {
        if (workspace_bytes != 0) return AMOE_ERR_INVALID_ARG;
        if (plan.total_bytes > 0) {
            if (cudaMalloc(&arena, plan.total_bytes) != cudaSuccess) return AMOE_ERR_OOM;
            owns_arena = 1;
        }
    }

    void *raw_eng = nullptr;
    if (posix_memalign(&raw_eng, 64u, sizeof(AlienMoeEngine)) != 0 || !raw_eng) {
        if (owns_arena) cudaFree(arena);
        return AMOE_ERR_OOM;
    }
    memset(raw_eng, 0, sizeof(AlienMoeEngine));
    AlienMoeEngine *eng = static_cast<AlienMoeEngine *>(raw_eng);
    if (((uintptr_t)eng & 63u) != 0u) {
        free(eng);
        if (owns_arena) cudaFree(arena);
        return AMOE_ERR_MISALIGNED;
    }
    eng->cfg = *cfg;
    eng->plan = plan;
    eng->primary_ctx = pctx;
    eng->arch_major = prop.major;
    eng->arch_minor = prop.minor;
    eng->num_sms = prop.multiProcessorCount;
    eng->arena = arena;
    eng->arena_bytes = external_workspace_or_null ? workspace_bytes : plan.total_bytes;
    eng->owns_arena = owns_arena;

    if (cudaFuncSetAttribute(amoe_sm80_quant_gate_up_kernel<64, 0, AMOE_DTYPE_FP8_E4M3, 1>,
                             cudaFuncAttributeMaxDynamicSharedMemorySize, 65536) != cudaSuccess ||
        cudaFuncSetAttribute(amoe_sm80_bf16_gate_up_prefill64_kernel,
                             cudaFuncAttributeMaxDynamicSharedMemorySize, 81920) != cudaSuccess ||
        cudaFuncSetAttribute(amoe_sm80_bf16_down_prefill64_kernel,
                             cudaFuncAttributeMaxDynamicSharedMemorySize, 81920) != cudaSuccess ||
        cudaFuncSetAttribute(amoe_aux_loss_part_kernel,
                             cudaFuncAttributeMaxDynamicSharedMemorySize, 65536) != cudaSuccess ||
        cudaStreamCreateWithFlags(&eng->shared_stream, cudaStreamNonBlocking) != cudaSuccess ||
        cudaEventCreateWithFlags(&eng->ev_fork, cudaEventDisableTiming) != cudaSuccess ||
        cudaEventCreateWithFlags(&eng->ev_join, cudaEventDisableTiming) != cudaSuccess) {
        if (eng->ev_join) cudaEventDestroy(eng->ev_join);
        if (eng->ev_fork) cudaEventDestroy(eng->ev_fork);
        if (eng->shared_stream) cudaStreamDestroy(eng->shared_stream);
        if (owns_arena) cudaFree(arena);
        free(eng);
        return AMOE_ERR_CUDA;
    }

    {
        cudaError_t init_err = cudaMemsetAsync(eng->arena + plan.off_fault_flag, 0, sizeof(uint32_t), eng->shared_stream);
        if (init_err == cudaSuccess && plan.sz_x_perm > 0) {
#ifdef AMOE_TEST_FAULT_INJECT
            if (g_amoe_test_create_fail_step == 2) { g_amoe_test_create_fail_step = 0; init_err = cudaErrorInvalidValue; } else
#endif
            init_err = cudaMemsetAsync(eng->arena + plan.off_x_perm, 0, plan.sz_x_perm, eng->shared_stream);
        }
        int force_drain_fail = 0;
        if (init_err == cudaSuccess && plan.sz_inter > 0) {
#ifdef AMOE_TEST_FAULT_INJECT
            if (g_amoe_test_create_fail_step == 3 || g_amoe_test_create_fail_step == 4) {
                force_drain_fail = (g_amoe_test_create_fail_step == 4);
                g_amoe_test_create_fail_step = 0;
                init_err = cudaErrorInvalidValue;
            } else
#endif
            init_err = cudaMemsetAsync(eng->arena + plan.off_inter, 0, plan.sz_inter, eng->shared_stream);
        }
        /* Always drain queued init clears BEFORE destroying shared_stream or returning external_workspace. */
        cudaError_t sync_err = cudaStreamSynchronize(eng->shared_stream);
        if (force_drain_fail) sync_err = cudaErrorUnknown;
        if (init_err != cudaSuccess || sync_err != cudaSuccess) {
            /* Match alien_moe_destroy quarantine: if draining shared_stream failed, skip cuda*Destroy/Free. */
            if (sync_err == cudaSuccess) {
                cudaEventDestroy(eng->ev_join);
                cudaEventDestroy(eng->ev_fork);
                cudaStreamDestroy(eng->shared_stream);
                if (owns_arena) cudaFree(arena);
            }
            free(eng);
            return (sync_err != cudaSuccess) ? AMOE_ERR_POISONED : AMOE_ERR_CUDA;
        }
    }

    if (cudaFuncSetAttribute(amoe_sm80_bf16_gate_up_kernel<16, 0>,
                             cudaFuncAttributeMaxDynamicSharedMemorySize, 55296) != cudaSuccess ||
        cudaFuncSetAttribute(amoe_sm80_bf16_gate_up_kernel<16, 1>,
                             cudaFuncAttributeMaxDynamicSharedMemorySize, 55296) != cudaSuccess ||
        cudaFuncSetAttribute(amoe_sm80_bf16_gate_up_kernel<16, 1>,
                             cudaFuncAttributePreferredSharedMemoryCarveout, 100) != cudaSuccess ||
        cudaFuncSetAttribute(amoe_sm80_bf16_down_kernel<16, 0>,
                             cudaFuncAttributeMaxDynamicSharedMemorySize, 30720) != cudaSuccess ||
        cudaFuncSetAttribute(amoe_sm80_bf16_down_kernel<16, 1>,
                             cudaFuncAttributeMaxDynamicSharedMemorySize, 30720) != cudaSuccess ||
        cudaFuncSetAttribute(amoe_sm80_bf16_down_kernel<16, 1>,
                             cudaFuncAttributePreferredSharedMemoryCarveout, 100) != cudaSuccess ||
        cudaFuncSetAttribute(amoe_sm80_bf16_gate_up_prefill64_kernel,
                             cudaFuncAttributeMaxDynamicSharedMemorySize, 73728) != cudaSuccess ||
        cudaFuncSetAttribute(amoe_sm80_bf16_down_prefill64_kernel,
                             cudaFuncAttributeMaxDynamicSharedMemorySize, 73728) != cudaSuccess) {
        if (eng->ev_join) cudaEventDestroy(eng->ev_join);
        if (eng->ev_fork) cudaEventDestroy(eng->ev_fork);
        if (eng->shared_stream) cudaStreamDestroy(eng->shared_stream);
        if (owns_arena) cudaFree(arena);
        free(eng);
        return AMOE_ERR_CUDA;
    }

    if (eng->arch_major >= 9 && cfg->dispatch_only == 0 && cfg->max_tokens > 32 &&
        (cfg->dtype == AMOE_DTYPE_BF16 || cfg->dtype == AMOE_DTYPE_FP8_E4M3)) {
        cudaFuncAttributes fa[9]{};
        int sm90_compiled =
            cudaFuncGetAttributes(&fa[0], amoe_sm90_bf16_gate_up_prefill64_kernel) == cudaSuccess &&
            cudaFuncGetAttributes(&fa[1], amoe_sm90_bf16_down_prefill64_kernel<1>) == cudaSuccess &&
            cudaFuncGetAttributes(&fa[2], amoe_sm90_bf16_down_prefill64_kernel<2>) == cudaSuccess &&
            cudaFuncGetAttributes(&fa[3], amoe_sm90_fp8_gate_up_prefill64_kernel<0>) == cudaSuccess &&
            cudaFuncGetAttributes(&fa[4], amoe_sm90_fp8_gate_up_prefill64_kernel<1>) == cudaSuccess &&
            cudaFuncGetAttributes(&fa[5], amoe_sm90_fp8_down_prefill64_kernel<0>) == cudaSuccess &&
            cudaFuncGetAttributes(&fa[6], amoe_sm90_fp8_down_prefill64_kernel<1>) == cudaSuccess &&
            cudaFuncGetAttributes(&fa[7], amoe_sm90_fp8_down_prefill64_2wg_kernel<0>) == cudaSuccess &&
            cudaFuncGetAttributes(&fa[8], amoe_sm90_fp8_down_prefill64_2wg_kernel<1>) == cudaSuccess;
        for (int i = 0; i < 9 && sm90_compiled; ++i) {
            if (fa[i].binaryVersion < 90) sm90_compiled = 0;
        }
        int is_fp8 = (cfg->dtype == AMOE_DTYPE_FP8_E4M3);
        CUtensorMapDataType cdt = is_fp8 ? CU_TENSOR_MAP_DATA_TYPE_UINT8 : CU_TENSOR_MAP_DATA_TYPE_BFLOAT16;
        uint32_t eb = is_fp8 ? 1u : 2u;
        uint32_t bk = is_fp8 ? 128u : 64u;
        const void *inter_ptr = is_fp8 ? (const void *)(eng->arena + plan.off_inter_fp8)
                                       : (const void *)(eng->arena + plan.off_inter);
        if (sm90_compiled &&
            amoe_build_tma_2d_act(&eng->tmap_x64, eng->arena + plan.off_x_perm,
                (uint64_t)plan.max_padded_rows, (uint64_t)cfg->hidden_dim, bk, 64u, cdt, eb,
                CU_TENSOR_MAP_SWIZZLE_128B) == AMOE_OK &&
            amoe_build_tma_2d_act(&eng->tmap_inter64, inter_ptr,
                (uint64_t)plan.max_padded_rows, (uint64_t)cfg->moe_inter_dim, bk, 64u, cdt, eb,
                CU_TENSOR_MAP_SWIZZLE_128B) == AMOE_OK &&
            cudaFuncSetAttribute(amoe_sm90_bf16_gate_up_prefill64_kernel,
                                 cudaFuncAttributeMaxDynamicSharedMemorySize, 180224) == cudaSuccess &&
            cudaFuncSetAttribute(amoe_sm90_bf16_down_prefill64_kernel<1>,
                                 cudaFuncAttributeMaxDynamicSharedMemorySize, 131072) == cudaSuccess &&
            cudaFuncSetAttribute(amoe_sm90_bf16_down_prefill64_kernel<2>,
                                 cudaFuncAttributeMaxDynamicSharedMemorySize, 180224) == cudaSuccess &&
            cudaFuncSetAttribute(amoe_sm90_fp8_gate_up_prefill64_kernel<0>,
                                 cudaFuncAttributeMaxDynamicSharedMemorySize, 180224) == cudaSuccess &&
            cudaFuncSetAttribute(amoe_sm90_fp8_gate_up_prefill64_kernel<1>,
                                 cudaFuncAttributeMaxDynamicSharedMemorySize, 180224) == cudaSuccess &&
            cudaFuncSetAttribute(amoe_sm90_fp8_down_prefill64_kernel<0>,
                                 cudaFuncAttributeMaxDynamicSharedMemorySize, 131072) == cudaSuccess &&
            cudaFuncSetAttribute(amoe_sm90_fp8_down_prefill64_kernel<1>,
                                 cudaFuncAttributeMaxDynamicSharedMemorySize, 131072) == cudaSuccess &&
            cudaFuncSetAttribute(amoe_sm90_fp8_down_prefill64_2wg_kernel<0>,
                                 cudaFuncAttributeMaxDynamicSharedMemorySize, 180224) == cudaSuccess &&
            cudaFuncSetAttribute(amoe_sm90_fp8_down_prefill64_2wg_kernel<1>,
                                 cudaFuncAttributeMaxDynamicSharedMemorySize, 180224) == cudaSuccess) {
            eng->tma_act_ready = 1;
        }
    }

    *out_engine = eng;
    return AMOE_OK;
}

int32_t alien_moe_set_weights(AlienMoeEngine *eng, const AlienMoeWeights *weights) {
    int32_t st = amoe_check_device_ctx(eng);
    if (st != AMOE_OK) return st;
    st = amoe_validate_weights_and_arena(eng, weights);
    if (st != AMOE_OK) return st;
    eng->w = *weights;
    eng->weights_bound = 1;
    eng->tma_w_ready = 0;
    if (eng->arch_major >= 9 && eng->cfg.dispatch_only == 0 &&
        (eng->cfg.dtype == AMOE_DTYPE_BF16 || eng->cfg.dtype == AMOE_DTYPE_FP8_E4M3)) {
        const AlienMoeConfig &c = eng->cfg;
        int is_fp8 = (c.dtype == AMOE_DTYPE_FP8_E4M3);
        CUtensorMapDataType cdt = is_fp8 ? CU_TENSOR_MAP_DATA_TYPE_UINT8 : CU_TENSOR_MAP_DATA_TYPE_BFLOAT16;
        uint32_t eb = is_fp8 ? 1u : 2u;
        uint32_t bk = is_fp8 ? 128u : 64u;
        uint32_t wgu_bn = is_fp8 ? 64u : 128u;
        if (amoe_build_tma_3d_w(&eng->tmap_wgu, weights->w_gate_up,
                (uint64_t)c.num_experts, (uint64_t)(2 * c.moe_inter_dim), (uint64_t)c.hidden_dim,
                bk, wgu_bn, cdt, eb, CU_TENSOR_MAP_SWIZZLE_128B) == AMOE_OK &&
            amoe_build_tma_3d_w(&eng->tmap_wd, weights->w_down,
                (uint64_t)c.num_experts, (uint64_t)c.hidden_dim, (uint64_t)c.moe_inter_dim,
                bk, 128u, cdt, eb, CU_TENSOR_MAP_SWIZZLE_128B) == AMOE_OK) {
            eng->tma_w_ready = 1;
        }
    }
    return AMOE_OK;
}

static int32_t amoe_forward_impl(
    AlienMoeEngine *eng, const void *x_bf16, size_t x_bytes,
    const void *router_logits, size_t logits_bytes, int32_t logits_is_bf16,
    const int32_t *ext_topk_idx, size_t ext_idx_bytes,
    const float *ext_topk_w, size_t ext_w_bytes,
    void *y_out_bf16, size_t y_out_bytes, int32_t num_tokens, amoe_stream_t stream,
    int pre_routed) {
    int32_t st = amoe_check_device_ctx(eng);
    if (st != AMOE_OK) return st;
    eng->last_dispatch_flags = 0u;
    if (eng->cfg.dispatch_only != 0 || !eng->weights_bound) return AMOE_ERR_NOT_READY;
    if (num_tokens < 0 || num_tokens > eng->cfg.max_tokens) return AMOE_ERR_INVALID_ARG;
    if (!pre_routed && logits_is_bf16 != 0 && logits_is_bf16 != 1) return AMOE_ERR_INVALID_ARG;

    const AlienMoeConfig &c = eng->cfg;
    if (num_tokens == 0) {
        if (x_bytes > 0 && !x_bf16) return AMOE_ERR_INVALID_ARG;
        if (y_out_bytes > 0 && !y_out_bf16) return AMOE_ERR_INVALID_ARG;
        if (!pre_routed) {
            if (logits_bytes > 0 && !router_logits) return AMOE_ERR_INVALID_ARG;
        } else {
            if (ext_idx_bytes > 0 && !ext_topk_idx) return AMOE_ERR_INVALID_ARG;
            if (ext_w_bytes > 0 && !ext_topk_w) return AMOE_ERR_INVALID_ARG;
        }
        return AMOE_OK;
    }

    size_t req_x = (size_t)num_tokens * (size_t)c.hidden_dim * 2u;
    size_t req_y = req_x;
    AmoeSpan sp_x{}, sp_y{}, sp_a{}, sp_b{};
    if ((st = amoe_require_span(x_bf16, x_bytes, req_x, 16u, &sp_x)) != AMOE_OK) return st;
    if ((st = amoe_require_span(y_out_bf16, y_out_bytes, req_y, 16u, &sp_y)) != AMOE_OK) return st;
    if (!pre_routed) {
        size_t req_l = (size_t)num_tokens * (size_t)c.num_experts * (logits_is_bf16 ? 2u : 4u);
        if ((st = amoe_require_span(router_logits, logits_bytes, req_l, 16u, &sp_a)) != AMOE_OK) return st;
    } else {
        size_t req_m = (size_t)num_tokens * (size_t)c.top_k * 4u;
        if ((st = amoe_require_span(ext_topk_idx, ext_idx_bytes, req_m, 16u, &sp_a)) != AMOE_OK) return st;
        if ((st = amoe_require_span(ext_topk_w, ext_w_bytes, req_m, 16u, &sp_b)) != AMOE_OK) return st;
    }

    AmoeSpan arena_sp{(uintptr_t)eng->arena, eng->arena_bytes};
    if (amoe_spans_overlap(arena_sp, sp_x) || amoe_spans_overlap(arena_sp, sp_y) ||
        amoe_spans_overlap(arena_sp, sp_a) || amoe_spans_overlap(arena_sp, sp_b))
        return AMOE_ERR_INVALID_ARG;
    if (amoe_spans_overlap(sp_y, sp_x) || amoe_spans_overlap(sp_y, sp_a) ||
        amoe_spans_overlap(sp_y, sp_b) || amoe_overlaps_bound_weights(eng, sp_y))
        return AMOE_ERR_INVALID_ARG;

    int capturing = 0;
    if (!amoe_stream_capturing(stream, &capturing)) return AMOE_ERR_CUDA;

    int shared_armed = 0;
    if (c.shared_inter_dim > 0) {
        if (cudaEventRecord(eng->ev_fork, stream) != cudaSuccess) return AMOE_ERR_CUDA;
        if (cudaStreamWaitEvent(eng->shared_stream, eng->ev_fork, 0) != cudaSuccess) return AMOE_ERR_CUDA;
        shared_armed = 1;
        if (amoe_launch_shared_branch(eng, static_cast<const uint16_t *>(x_bf16),
                                      num_tokens, eng->shared_stream) != cudaSuccess)
            return amoe_drain_or_poison(eng, stream, capturing, shared_armed);
#ifdef AMOE_TEST_FAULT_INJECT
        if (g_amoe_test_inject_mode == 1 || g_amoe_test_inject_mode == 3) {
            if (g_amoe_test_inject_mode == 1) g_amoe_test_inject_mode = 0;
            return amoe_drain_or_poison(eng, stream, capturing, shared_armed);
        }
#endif
        if (cudaEventRecord(eng->ev_join, eng->shared_stream) != cudaSuccess)
            return amoe_drain_or_poison(eng, stream, capturing, shared_armed);
#ifdef AMOE_TEST_FAULT_INJECT
        if (g_amoe_test_inject_mode == 2) {
            g_amoe_test_inject_mode = 0;
            return amoe_drain_or_poison(eng, stream, capturing, shared_armed);
        }
#endif
    }

    const int32_t *t_idx = ext_topk_idx;
    const float *t_w = ext_topk_w;
    if (!pre_routed) {
        int32_t *d_idx = amoe_ptr<int32_t>(eng, eng->plan.off_topk_idx);
        float *d_w = amoe_ptr<float>(eng, eng->plan.off_topk_w);
        int32_t g = (num_tokens + AMOE_ROUTER_WARPS_PER_CTA - 1) / AMOE_ROUTER_WARPS_PER_CTA;
        size_t r_smem = (size_t)AMOE_ROUTER_WARPS_PER_CTA * (size_t)((c.num_experts + 1) & ~1) * 20u;
        amoe_router_topk_kernel<<<g, AMOE_ROUTER_WARPS_PER_CTA * 32, r_smem, stream>>>(
            router_logits, static_cast<const float *>(eng->w.router_bias), d_idx, d_w,
            num_tokens, c.num_experts, c.top_k, logits_is_bf16, c.router_mode,
            c.renorm, c.n_group, c.topk_group, c.routed_scaling_factor, c.norm_eps);
        if (cudaGetLastError() != cudaSuccess)
            return amoe_drain_or_poison(eng, stream, capturing, shared_armed);
        t_idx = d_idx;
        t_w = d_w;
    }

    int32_t TM = amoe_select_tm(num_tokens, c.top_k, c.num_experts, eng->arch_major >= 9, c.dtype);
    if (amoe_launch_dispatch_meta(eng, t_idx, num_tokens, TM, stream) != cudaSuccess)
        return amoe_drain_or_poison(eng, stream, capturing, shared_armed);
    if (amoe_launch_routed_gemms(eng, static_cast<const uint16_t *>(x_bf16),
                                 num_tokens, TM, pre_routed, stream) != cudaSuccess)
        return amoe_drain_or_poison(eng, stream, capturing, shared_armed);

    const uint16_t *sh_out = nullptr;
    if (c.shared_inter_dim > 0) {
        if (cudaStreamWaitEvent(stream, eng->ev_join, 0) != cudaSuccess)
            return amoe_drain_or_poison(eng, stream, capturing, shared_armed);
        sh_out = amoe_ptr<uint16_t>(eng, eng->plan.off_shared_out);
    }

    amoe_combine_bf16_kernel<<<(uint32_t)num_tokens, 256, 0, stream>>>(
        amoe_ptr<uint16_t>(eng, eng->plan.off_y_perm),
        amoe_ptr<int32_t>(eng, eng->plan.off_slot_map),
        t_w, sh_out, static_cast<uint16_t *>(y_out_bf16),
        num_tokens, c.top_k, c.hidden_dim);
    if (cudaGetLastError() != cudaSuccess) return AMOE_ERR_CUDA;
    return AMOE_OK;
}

int32_t alien_moe_forward(AlienMoeEngine *eng, const void *x_bf16, size_t x_bytes,
                          const void *router_logits, size_t logits_bytes, int32_t logits_is_bf16,
                          void *y_out_bf16, size_t y_out_bytes, int32_t num_tokens,
                          amoe_stream_t stream) {
    return amoe_forward_impl(eng, x_bf16, x_bytes, router_logits, logits_bytes, logits_is_bf16,
                             nullptr, 0, nullptr, 0, y_out_bf16, y_out_bytes, num_tokens, stream, 0);
}

int32_t alien_moe_forward_routed(AlienMoeEngine *eng, const void *x_bf16, size_t x_bytes,
                                 const int32_t *topk_idx, size_t topk_idx_bytes,
                                 const float *topk_w, size_t topk_w_bytes,
                                 void *y_out_bf16, size_t y_out_bytes, int32_t num_tokens,
                                 amoe_stream_t stream) {
    return amoe_forward_impl(eng, x_bf16, x_bytes, nullptr, 0, 0, topk_idx, topk_idx_bytes,
                             topk_w, topk_w_bytes, y_out_bf16, y_out_bytes, num_tokens, stream, 1);
}

int32_t alien_moe_query_fault(AlienMoeEngine *eng, int32_t *out_fault_flag, amoe_stream_t stream) {
    if (!out_fault_flag) return AMOE_ERR_INVALID_ARG;
    int32_t st = amoe_check_device_ctx(eng);
    if (st != AMOE_OK) return st;
    int capturing = 0;
    if (!amoe_stream_capturing(stream, &capturing)) return AMOE_ERR_CUDA;
    if (capturing) return AMOE_ERR_INVALID_ARG;

    uint32_t *dev_ff = amoe_ptr<uint32_t>(eng, eng->plan.off_fault_flag);
    uint32_t host_ff = 0u;
    if (cudaMemcpyAsync(&host_ff, dev_ff, sizeof(uint32_t), cudaMemcpyDeviceToHost, stream) != cudaSuccess ||
        cudaMemsetAsync(dev_ff, 0, sizeof(uint32_t), stream) != cudaSuccess ||
        cudaStreamSynchronize(stream) != cudaSuccess)
        return AMOE_ERR_CUDA;
    *out_fault_flag = (host_ff != 0u) ? 1 : 0;
    return AMOE_OK;
}

int32_t alien_moe_gate_dispatch(
    AlienMoeEngine *eng, const void *x_bf16, size_t x_bytes,
    const void *router_logits, size_t logits_bytes, int32_t logits_is_bf16,
    int32_t num_tokens, float aux_alpha,
    int32_t *out_topk_idx, size_t out_topk_idx_bytes,
    float *out_topk_w, size_t out_topk_w_bytes,
    int32_t *out_counts, size_t out_counts_bytes,
    int32_t *out_offsets, size_t out_offsets_bytes,
    int32_t *out_slot_map, size_t out_slot_map_bytes,
    float *out_w_perm, size_t out_w_perm_bytes,
    void *out_x_perm, size_t out_x_perm_bytes,
    float *out_aux_loss, size_t out_aux_loss_bytes, amoe_stream_t stream) {

    int32_t st = amoe_check_device_ctx(eng);
    if (st != AMOE_OK) return st;
    if (num_tokens < 0 || num_tokens > eng->cfg.max_tokens) return AMOE_ERR_INVALID_ARG;
    if (logits_is_bf16 != 0 && logits_is_bf16 != 1) return AMOE_ERR_INVALID_ARG;
    if (!isfinite(aux_alpha) || aux_alpha < 0.0f || aux_alpha >= 1e4f) return AMOE_ERR_INVALID_ARG;

    const AlienMoeConfig &c = eng->cfg;
    size_t E = (size_t)c.num_experts, D = (size_t)c.hidden_dim, M = (size_t)num_tokens * (size_t)c.top_k;
    AmoeSpan sp_in[2] = {}, sp_out[8] = {};
    if ((st = amoe_require_span(out_counts, out_counts_bytes, E * 4u, 16u, &sp_out[2])) != AMOE_OK) return st;
    if ((st = amoe_require_span(out_offsets, out_offsets_bytes, (E + 1u) * 4u, 16u, &sp_out[3])) != AMOE_OK) return st;
    if (out_aux_loss != nullptr) {
        if ((st = amoe_require_span(out_aux_loss, out_aux_loss_bytes, 4u, 4u, &sp_out[7])) != AMOE_OK) return st;
    } else if (out_aux_loss_bytes != 0) {
        return AMOE_ERR_INVALID_ARG;
    }

    AmoeSpan arena_sp{(uintptr_t)eng->arena, eng->arena_bytes};
    AmoeSpan bias_sp{(uintptr_t)eng->w.router_bias, eng->w.router_bias_bytes};
    for (int i : {2, 3, 7}) {
        if (amoe_spans_overlap(arena_sp, sp_out[i]) ||
            amoe_spans_overlap(bias_sp, sp_out[i]) ||
            (eng->weights_bound && amoe_overlaps_bound_weights(eng, sp_out[i])))
            return AMOE_ERR_INVALID_ARG;
    }
    if (num_tokens == 0) {
        if ((x_bytes > 0 && !x_bf16) ||
            (logits_bytes > 0 && !router_logits) ||
            (out_topk_idx_bytes > 0 && !out_topk_idx) ||
            (out_topk_w_bytes > 0 && !out_topk_w) ||
            (out_slot_map_bytes > 0 && !out_slot_map) ||
            (out_w_perm_bytes > 0 && !out_w_perm) ||
            (out_x_perm_bytes > 0 && !out_x_perm))
            return AMOE_ERR_INVALID_ARG;
        if (amoe_spans_overlap(sp_out[2], sp_out[3]) || amoe_spans_overlap(sp_out[2], sp_out[7]) ||
            amoe_spans_overlap(sp_out[3], sp_out[7])) return AMOE_ERR_INVALID_ARG;
        if (cudaMemsetAsync(out_counts, 0, E * 4u, stream) != cudaSuccess ||
            cudaMemsetAsync(out_offsets, 0, (E + 1u) * 4u, stream) != cudaSuccess ||
            (out_aux_loss && cudaMemsetAsync(out_aux_loss, 0, 4u, stream) != cudaSuccess))
            return AMOE_ERR_CUDA;
        return AMOE_OK;
    }

    if ((st = amoe_require_span(x_bf16, x_bytes, (size_t)num_tokens * D * 2u, 16u, &sp_in[0])) != AMOE_OK) return st;
    if ((st = amoe_require_span(router_logits, logits_bytes, (size_t)num_tokens * E * (logits_is_bf16 ? 2u : 4u), 16u, &sp_in[1])) != AMOE_OK) return st;
    if ((st = amoe_require_span(out_topk_idx, out_topk_idx_bytes, M * 4u, 16u, &sp_out[0])) != AMOE_OK) return st;
    if ((st = amoe_require_span(out_topk_w, out_topk_w_bytes, M * 4u, 16u, &sp_out[1])) != AMOE_OK) return st;
    if ((st = amoe_require_span(out_slot_map, out_slot_map_bytes, M * 4u, 16u, &sp_out[4])) != AMOE_OK) return st;
    if ((st = amoe_require_span(out_w_perm, out_w_perm_bytes, M * 4u, 16u, &sp_out[5])) != AMOE_OK) return st;
    if ((st = amoe_require_span(out_x_perm, out_x_perm_bytes, M * D * 2u, 16u, &sp_out[6])) != AMOE_OK) return st;

    if (amoe_spans_overlap(arena_sp, sp_in[0]) || amoe_spans_overlap(arena_sp, sp_in[1]))
        return AMOE_ERR_INVALID_ARG;
    for (int i = 0; i < 8; ++i) {
        if (amoe_spans_overlap(arena_sp, sp_out[i]) || amoe_spans_overlap(bias_sp, sp_out[i]) ||
            (eng->weights_bound && amoe_overlaps_bound_weights(eng, sp_out[i])) ||
            amoe_spans_overlap(sp_in[0], sp_out[i]) || amoe_spans_overlap(sp_in[1], sp_out[i]))
            return AMOE_ERR_INVALID_ARG;
        for (int j = i + 1; j < 8; ++j)
            if (amoe_spans_overlap(sp_out[i], sp_out[j])) return AMOE_ERR_INVALID_ARG;
    }

    int32_t g = (num_tokens + AMOE_ROUTER_WARPS_PER_CTA - 1) / AMOE_ROUTER_WARPS_PER_CTA;
    size_t r_smem = (size_t)AMOE_ROUTER_WARPS_PER_CTA * (size_t)((c.num_experts + 1) & ~1) * 20u;
    amoe_router_topk_kernel<<<g, AMOE_ROUTER_WARPS_PER_CTA * 32, r_smem, stream>>>(
        router_logits, static_cast<const float *>(eng->w.router_bias), out_topk_idx, out_topk_w,
        num_tokens, c.num_experts, c.top_k, logits_is_bf16, c.router_mode,
        c.renorm, c.n_group, c.topk_group, c.routed_scaling_factor, c.norm_eps);
    if (cudaGetLastError() != cudaSuccess) return AMOE_ERR_CUDA;

    int32_t TM = amoe_select_tm(num_tokens, c.top_k, c.num_experts, eng->arch_major >= 9, c.dtype);
    if (amoe_launch_dispatch_meta(eng, out_topk_idx, num_tokens, TM, stream,
                                  out_counts, out_offsets, out_slot_map, 1) != cudaSuccess)
        return AMOE_ERR_CUDA;

    amoe_permute_m40_kernel<<<(uint32_t)num_tokens, 128, 0, stream>>>(
        static_cast<const uint16_t *>(x_bf16), out_topk_w, out_slot_map,
        static_cast<uint16_t *>(out_x_perm), out_w_perm, num_tokens, c.top_k, c.hidden_dim);
    if (cudaGetLastError() != cudaSuccess) return AMOE_ERR_CUDA;

    if (out_aux_loss != nullptr) {
        int32_t nblks = (num_tokens + 31) / 32;
        double *part_p = amoe_ptr<double>(eng, eng->plan.off_aux_part_p);
        size_t a_smem = 8u * (size_t)((c.num_experts + 1) & ~1) * 16u;
        amoe_aux_loss_part_kernel<<<(uint32_t)nblks, 256, a_smem, stream>>>(
            router_logits, static_cast<const float *>(eng->w.router_bias), part_p,
            num_tokens, c.num_experts, logits_is_bf16, c.router_mode, c.norm_eps);
        if (cudaGetLastError() != cudaSuccess) return AMOE_ERR_CUDA;
        amoe_aux_loss_finalize_kernel<<<1, 512, 0, stream>>>(
            part_p, out_counts, out_aux_loss, num_tokens, c.num_experts, c.top_k, nblks, aux_alpha);
        if (cudaGetLastError() != cudaSuccess) return AMOE_ERR_CUDA;
    }
    return AMOE_OK;
}

int32_t alien_moe_last_dispatch_flags(const AlienMoeEngine *eng, uint32_t *out_flags) {
    if (!eng || !out_flags) return AMOE_ERR_INVALID_ARG;
    if (eng->poisoned) return AMOE_ERR_POISONED;
    *out_flags = eng->last_dispatch_flags;
    return AMOE_OK;
}

int32_t alien_moe_gate_dispatch_args(AlienMoeEngine *eng,
                                     const AlienMoeGateDispatchArgs *a,
                                     amoe_stream_t stream) {
    if (!a) return AMOE_ERR_INVALID_ARG;
    return alien_moe_gate_dispatch(
        eng, a->x_bf16, a->x_bytes, a->router_logits, a->logits_bytes,
        a->logits_is_bf16, a->num_tokens, a->aux_alpha,
        a->out_topk_idx, a->out_topk_idx_bytes,
        a->out_topk_w, a->out_topk_w_bytes,
        a->out_counts, a->out_counts_bytes,
        a->out_offsets, a->out_offsets_bytes,
        a->out_slot_map, a->out_slot_map_bytes,
        a->out_w_perm, a->out_w_perm_bytes,
        a->out_x_perm, a->out_x_perm_bytes,
        a->out_aux_loss, a->out_aux_loss_bytes, stream);
}

int32_t alien_moe_pack_w4(const uint8_t *raw_int4, size_t raw_int4_bytes,
                          const float *raw_scales, size_t raw_scales_bytes,
                          void *out_w4t, size_t out_w4t_bytes,
                          float *out_scales, size_t out_scales_bytes,
                          int32_t E, int32_t N, int32_t K, amoe_stream_t stream) {
    size_t req_w = 0, req_s = 0;
    int32_t st = alien_moe_w4t_bytes(E, N, K, &req_w, &req_s);
    if (st != AMOE_OK) return st;
    AmoeSpan sp_ri{}, sp_rs{}, sp_ow{}, sp_os{};
    if ((st = amoe_require_span(raw_int4, raw_int4_bytes, req_w, 16u, &sp_ri)) != AMOE_OK) return st;
    if ((st = amoe_require_span(raw_scales, raw_scales_bytes, req_s, 16u, &sp_rs)) != AMOE_OK) return st;
    if ((st = amoe_require_span(out_w4t, out_w4t_bytes, req_w, 16u, &sp_ow)) != AMOE_OK) return st;
    if ((st = amoe_require_span(out_scales, out_scales_bytes, req_s, 16u, &sp_os)) != AMOE_OK) return st;
    if (amoe_spans_overlap(sp_ow, sp_os) || amoe_spans_overlap(sp_ow, sp_ri) ||
        amoe_spans_overlap(sp_ow, sp_rs) || amoe_spans_overlap(sp_os, sp_ri) ||
        amoe_spans_overlap(sp_os, sp_rs))
        return AMOE_ERR_INVALID_ARG;

    size_t total_g = (size_t)E * (size_t)N * (size_t)(K >> 7);
    uint32_t grid = (uint32_t)((total_g + 255u) / 256u);
    amoe_pack_w4_kernel<<<grid, 256, 0, stream>>>(
        raw_int4, raw_scales, static_cast<uint8_t *>(out_w4t), out_scales, E, N, K);
    return (cudaGetLastError() == cudaSuccess) ? AMOE_OK : AMOE_ERR_CUDA;
}

void alien_moe_destroy(AlienMoeEngine *eng) {
    if (!eng) return;
    int prev_dev = -1;
    CUcontext prev_ctx = nullptr;
    int had_dev = (cudaGetDevice(&prev_dev) == cudaSuccess);
    int had_ctx = (cuCtxGetCurrent(&prev_ctx) == CUDA_SUCCESS);
    int switched = (cuCtxSetCurrent(eng->primary_ctx) == CUDA_SUCCESS);
    int quarantine = 0;
    if (eng->poisoned) {
        if (cudaStreamSynchronize(eng->shared_stream) != cudaSuccess) quarantine = 1;
    }
    if (!quarantine) {
        if (eng->ev_join) cudaEventDestroy(eng->ev_join);
        if (eng->ev_fork) cudaEventDestroy(eng->ev_fork);
        if (eng->shared_stream) cudaStreamDestroy(eng->shared_stream);
        if (eng->owns_arena && eng->arena) cudaFree(eng->arena);
    }
    if (switched) {
        if (had_ctx && prev_ctx != eng->primary_ctx) cuCtxSetCurrent(prev_ctx);
        else if (had_dev && prev_dev != eng->cfg.device_id) cudaSetDevice(prev_dev);
    }
    free(eng);
}

} /* extern "C" */
