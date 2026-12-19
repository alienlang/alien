#ifndef AD_ENGINE_STATE_CUH
#define AD_ENGINE_STATE_CUH

#include "ad_cublaslt.cuh"
#include "ad_dit_kernels.cuh"
#include "ad_flash_attn.cuh"
#include "ad_flash_attn_sm90.cuh"
#include "ad_text_kernels.cuh"
#include "ad_vae_kernels.cuh"
#include "ad_weights.cuh"

#include <atomic>
#include <chrono>
#include <cmath>
#include <cstdint>
#include <cstring>
#include <cuda_bf16.h>
#include <cuda_runtime.h>
#include <memory>
#include <mutex>
#include <string>
#include <unordered_map>
#include <vector>

namespace ad {

enum class EngineState : int32_t {
    UNPREPARED = 0,
    READY      = 1,
    FAILED     = 2
};

struct AdEngine {
    AdModelConfig mc {};
    AdRunConfig rc {};
    AdSlabPlan slab {};
    AdScheduleTables sched {};
    EngineState state = EngineState::UNPREPARED;
    int64_t vram_budget_bytes = 0;
    bool text_loaded = false;
    bool staging_fence_pending = false;
    bool staging_quarantined = false;

    /* Valid slot bitmask & conditioning readiness */
    uint64_t valid_slots = 0;
    bool has_z0 = false;
    bool has_flux_cond = false;
    bool has_dit_class = false;
    bool has_step_state = false;
    int32_t expected_step_idx = 0;
    int32_t dpm_history_valid_for_step = -1; /* step_idx whose order-2 input prev_x0 is valid, or -1 */
    bool destroyed = false;

    /* Region lookup table indexed by AdSlabRegionId (populated from AdSlabPlan) */
    uint64_t reg_off[AD_REG_COUNT] {};
    uint64_t reg_sz[AD_REG_COUNT] {};

    /* Device & pinned host memory */
    uint8_t* d_weight_slab = nullptr;
    int64_t  weight_slab_bytes = 0;
    uint8_t* d_work_slab = nullptr;
    int64_t  work_slab_bytes = 0;
    uint8_t* d_host_stage = nullptr;
    int64_t  host_stage_bytes = 0;

    /* Weights */
    FluxWeights flux_w {};
    DitWeights  dit_w {};
    VaeWeights  vae_w {};
    ClipWeights clip_w {};
    T5Weights   t5_w {};

    /* Streams, events, cuBLASLt, graphs */
    cudaStream_t stream = nullptr;
    cudaStream_t stream2 = nullptr;
    cudaEvent_t  ev_fork = nullptr;
    cudaEvent_t  ev_join = nullptr;
    cudaEvent_t  ev_mod  = nullptr;
    cudaEvent_t  stage_ev = nullptr;
    cudaEvent_t  t_start = nullptr;
    cudaEvent_t  t_end = nullptr;
    LtPlanCache  lt_cache {};

    cudaGraph_t     g_e2e = nullptr;
    cudaGraphExec_t g_e2e_exec = nullptr;
    cudaGraph_t     g_step = nullptr;
    cudaGraphExec_t g_step_exec = nullptr;
    cudaGraph_t     g_vae = nullptr;
    cudaGraphExec_t g_vae_exec = nullptr;
    int64_t graph_e2e_nodes = 0;
    int64_t graph_step_nodes = 0;
    int64_t graph_vae_nodes = 0;

    /* Telemetry timers (ms) */
    double load_ms = 0.0;
    double plan_select_ms = 0.0;
    double graph_capture_ms = 0.0;
    double text_encode_ms = 0.0;
    double step_ms = 0.0;
    double denoise_ms = 0.0;
    double vae_ms = 0.0;
    double e2e_ms = 0.0;

    std::string model_dir;
    std::string last_err;
    std::mutex  mu;

    void index_slab_regions(const AdSlabPlan& p) {
        std::memset(reg_off, 0, sizeof(reg_off));
        std::memset(reg_sz, 0, sizeof(reg_sz));
        for (uint32_t i = 0; i < p.num_regions; ++i) {
            int32_t id = p.regions[i].region_id;
            if (id >= 0 && id < AD_REG_COUNT) {
                reg_off[id] = p.regions[i].offset;
                reg_sz[id]  = p.regions[i].size;
            }
        }
    }

    void* reg_ptr(AdSlabRegionId id) const {
        if (id < 0 || id >= AD_REG_COUNT || reg_sz[id] == 0) return nullptr;
        return static_cast<void*>(d_work_slab + reg_off[id]);
    }
    template <typename T>
    T* reg(AdSlabRegionId id) const { return reinterpret_cast<T*>(reg_ptr(id)); }
    int64_t reg_bytes(AdSlabRegionId id) const {
        return (id >= 0 && id < AD_REG_COUNT) ? static_cast<int64_t>(reg_sz[id]) : 0;
    }

    void set_slot_valid(AdTensorSlotId s, bool v) {
        if (v) valid_slots |= (1ULL << static_cast<int>(s));
        else   valid_slots &= ~(1ULL << static_cast<int>(s));
    }
    bool is_slot_valid(AdTensorSlotId s) const {
        return (valid_slots & (1ULL << static_cast<int>(s))) != 0;
    }

    void invalidate_output_slots() {
        set_slot_valid(AD_SLOT_RAW_MODEL_OUT, false);
        set_slot_valid(AD_SLOT_CFG_EPS, false);
        set_slot_valid(AD_SLOT_VAE_F32, false);
        set_slot_valid(AD_SLOT_RGB8, false);
    }

    void invalidate_dpm_history() {
        dpm_history_valid_for_step = -1;
        set_slot_valid(AD_SLOT_DPM_PREV_X0, false);
    }

    static inline bool is_sticky_cuda_error(cudaError_t ce) {
        return ce == cudaErrorIllegalAddress ||
               ce == cudaErrorIllegalInstruction ||
               ce == cudaErrorMisalignedAddress ||
               ce == cudaErrorAssert ||
               ce == cudaErrorLaunchFailure ||
               ce == cudaErrorHardwareStackError ||
               ce == cudaErrorECCUncorrectable ||
               ce == cudaErrorDeviceUninitialized ||
               ce == cudaErrorSystemNotReady;
    }

    /* Synchronize both primary and secondary streams; quarantine/fail on any sync error. */
    cudaError_t sync_all_streams() {
        cudaError_t e1 = stream  ? cudaStreamSynchronize(stream)  : cudaSuccess;
        cudaError_t e2 = stream2 ? cudaStreamSynchronize(stream2) : cudaSuccess;
        cudaError_t e  = (e1 != cudaSuccess) ? e1 : e2;
        if (e != cudaSuccess) {
            staging_quarantined = true;
            state = EngineState::FAILED;
        }
        return e;
    }

    void classify_cuda_fault(cudaError_t ce) {
        if (ce == cudaSuccess) return;
        cudaError_t se = sync_all_streams();
        if (is_sticky_cuda_error(ce) || se != cudaSuccess) {
            state = EngineState::FAILED;
        }
    }

    int32_t sm_major = 8;
    bool sm90_wgmma_avail = false;
    bool fa2_attr_d128_set = false;
    bool fa2_attr_d72_set  = false;
    bool fa2_attr_d64_set  = false;
    bool fa3_sm90_d128_set = false;
    bool fa3_sm90_d72_set  = false;

    void set_last_error(const char* msg) { last_err = msg ? msg : ""; }

    void destroy_graphs() {
        if (g_e2e_exec)  { cudaGraphExecDestroy(g_e2e_exec);  g_e2e_exec = nullptr; }
        if (g_e2e)       { cudaGraphDestroy(g_e2e);           g_e2e = nullptr; }
        if (g_step_exec) { cudaGraphExecDestroy(g_step_exec); g_step_exec = nullptr; }
        if (g_step)      { cudaGraphDestroy(g_step);          g_step = nullptr; }
        if (g_vae_exec)  { cudaGraphExecDestroy(g_vae_exec);  g_vae_exec = nullptr; }
        if (g_vae)       { cudaGraphDestroy(g_vae);           g_vae = nullptr; }
        graph_e2e_nodes = graph_step_nodes = graph_vae_nodes = 0;
    }

    int32_t drain_staging(char* err, int64_t cap) {
        if (staging_quarantined) {
            set_err(err, cap, "host staging buffer quarantined after synchronization failure");
            return AD_ERR_CUDA;
        }
        if (staging_fence_pending) {
            cudaError_t ce = cudaStreamSynchronize(stream);
            if (ce != cudaSuccess) {
                staging_quarantined = true;
                state = EngineState::FAILED;
                set_err(err, cap, "staging fallback cudaStreamSynchronize failed: %s", cudaGetErrorString(ce));
                return AD_ERR_CUDA;
            }
            staging_fence_pending = false;
        }
        return AD_OK;
    }

    int32_t wait_stage_event(char* err, int64_t cap) {
        cudaError_t ce = cudaEventRecord(stage_ev, stream);
        if (ce != cudaSuccess) {
            staging_fence_pending = true;
            cudaError_t s2 = cudaStreamSynchronize(stream);
            if (s2 != cudaSuccess) {
                staging_quarantined = true;
                state = EngineState::FAILED;
                set_err(err, cap, "cudaEventRecord + fallback stream sync failed: %s", cudaGetErrorString(s2));
                return AD_ERR_CUDA;
            }
            staging_fence_pending = false;
            return AD_OK;
        }
        ce = cudaEventSynchronize(stage_ev);
        if (ce != cudaSuccess) {
            staging_quarantined = true;
            state = EngineState::FAILED;
            set_err(err, cap, "cudaEventSynchronize failed: %s", cudaGetErrorString(ce));
            return AD_ERR_CUDA;
        }
        return AD_OK;
    }
};

/* Global handle table (int64_t handle -> std::shared_ptr<AdEngine>) so concurrent destroy never races */
struct EngineRegistry {
    std::mutex mu;
    int64_t next_id = 1;
    std::unordered_map<int64_t, std::shared_ptr<AdEngine>> map;
    std::string global_last_err;

    static EngineRegistry& inst() {
        static EngineRegistry r;
        return r;
    }
    int64_t insert(std::shared_ptr<AdEngine> e) {
        std::lock_guard<std::mutex> lk(mu);
        int64_t id = next_id++;
        map[id] = std::move(e);
        return id;
    }
    std::shared_ptr<AdEngine> get(int64_t id) {
        std::lock_guard<std::mutex> lk(mu);
        auto it = map.find(id);
        return (it == map.end()) ? nullptr : it->second;
    }
    std::shared_ptr<AdEngine> erase(int64_t id) {
        std::lock_guard<std::mutex> lk(mu);
        auto it = map.find(id);
        if (it == map.end()) return nullptr;
        auto e = std::move(it->second);
        map.erase(it);
        return e;
    }
    void set_global_err(const char* msg) {
        std::lock_guard<std::mutex> lk(mu);
        global_last_err = msg ? msg : "";
    }
};

static inline cudaError_t launch_fa2_d128_flux(
    AdEngine& eng,
    const __nv_bfloat16* Q, const __nv_bfloat16* K, const __nv_bfloat16* V, __nv_bfloat16* O,
    int32_t B, int32_t H, int32_t S, int32_t ld_o, float scale, cudaStream_t stream) {
    if (eng.sm90_wgmma_avail) {
        /* Hopper sm_90a native WGMMA FA3 (BR=128 2-WG, BC=64, 96 KiB SMEM -> 2 CTAs/SM on 228 KiB H100!) */
        constexpr size_t smem90 = 96u * 1024u;
        if (!eng.fa3_sm90_d128_set) {
            cudaError_t e = cudaFuncSetAttribute(ad_fa3_wgmma_d128_bhsd_bf16_kernel<true>,
                                 cudaFuncAttributeMaxDynamicSharedMemorySize, static_cast<int>(smem90));
            if (e == cudaSuccess) e = cudaFuncSetAttribute(ad_fa3_wgmma_d128_bhsd_bf16_kernel<true>,
                                 cudaFuncAttributePreferredSharedMemoryCarveout, cudaSharedmemCarveoutMaxShared);
            if (e == cudaSuccess) e = cudaFuncSetAttribute(ad_fa3_wgmma_d128_bhsd_bf16_kernel<false>,
                                 cudaFuncAttributeMaxDynamicSharedMemorySize, static_cast<int>(smem90));
            if (e == cudaSuccess) e = cudaFuncSetAttribute(ad_fa3_wgmma_d128_bhsd_bf16_kernel<false>,
                                 cudaFuncAttributePreferredSharedMemoryCarveout, cudaSharedmemCarveoutMaxShared);
            if (e != cudaSuccess) return e;
            eng.fa3_sm90_d128_set = true;
        }
        dim3 grid(static_cast<uint32_t>((S + 127) / 128), static_cast<uint32_t>(H), static_cast<uint32_t>(B));
        if ((S & 63) == 0) {
            ad_fa3_wgmma_d128_bhsd_bf16_kernel<true><<<grid, 256, smem90, stream>>>(
                Q, K, V, O, B, H, S, S, ld_o, scale);
        } else {
            ad_fa3_wgmma_d128_bhsd_bf16_kernel<false><<<grid, 256, smem90, stream>>>(
                Q, K, V, O, B, H, S, S, ld_o, scale);
        }
        return cudaGetLastError();
    }
    constexpr size_t smem = static_cast<size_t>(256 * 128) * sizeof(__nv_bfloat16); /* 64 KB exact -> 2 CTAs/SM! */
    if (!eng.fa2_attr_d128_set) {
        cudaError_t e = cudaFuncSetAttribute(ad_flash_attn_d128_bc64_8w_bhsd_bf16_kernel<true>,
                             cudaFuncAttributeMaxDynamicSharedMemorySize, static_cast<int>(smem));
        if (e == cudaSuccess) e = cudaFuncSetAttribute(ad_flash_attn_d128_bc64_8w_bhsd_bf16_kernel<true>,
                             cudaFuncAttributePreferredSharedMemoryCarveout,
                             cudaSharedmemCarveoutMaxShared);
        if (e == cudaSuccess) e = cudaFuncSetAttribute(ad_flash_attn_d128_bc64_8w_bhsd_bf16_kernel<false>,
                             cudaFuncAttributeMaxDynamicSharedMemorySize, static_cast<int>(smem));
        if (e == cudaSuccess) e = cudaFuncSetAttribute(ad_flash_attn_d128_bc64_8w_bhsd_bf16_kernel<false>,
                             cudaFuncAttributePreferredSharedMemoryCarveout,
                             cudaSharedmemCarveoutMaxShared);
        if (e != cudaSuccess) return e;
        eng.fa2_attr_d128_set = true;
    }
    dim3 grid(static_cast<uint32_t>((S + 127) / 128), static_cast<uint32_t>(H), static_cast<uint32_t>(B));
    if ((S & 63) == 0) {
        ad_flash_attn_d128_bc64_8w_bhsd_bf16_kernel<true><<<grid, 128, smem, stream>>>(
            Q, K, V, O, B, H, S, S, ld_o, scale);
    } else {
        ad_flash_attn_d128_bc64_8w_bhsd_bf16_kernel<false><<<grid, 128, smem, stream>>>(
            Q, K, V, O, B, H, S, S, ld_o, scale);
    }
    return cudaGetLastError();
}

/* Launchers for custom sm_80 / sm_90a FlashAttention */
template <int D_REAL, int D_PAD, int BR, int BC>
static inline cudaError_t launch_fa2_tpl(
    AdEngine& eng,
    const __nv_bfloat16* Q, const __nv_bfloat16* K, const __nv_bfloat16* V, __nv_bfloat16* O,
    int32_t B, int32_t H, int32_t S, int32_t ld_o, float scale,
    int32_t is_causal, const __nv_bfloat16* t5_rel_bias, const int8_t* t5_bucket_lut,
    cudaStream_t stream, int32_t row_stride_qkv = 0) {
    if (D_REAL == 72 && eng.sm90_wgmma_avail && !is_causal && !t5_rel_bias) {
        constexpr size_t smem90 = 96u * 1024u;
        if (!eng.fa3_sm90_d72_set) {
            cudaError_t e = cudaFuncSetAttribute(ad_fa3_wgmma_d72_bf16_kernel,
                                 cudaFuncAttributeMaxDynamicSharedMemorySize, static_cast<int>(smem90));
            if (e == cudaSuccess) e = cudaFuncSetAttribute(ad_fa3_wgmma_d72_bf16_kernel,
                                 cudaFuncAttributePreferredSharedMemoryCarveout, cudaSharedmemCarveoutMaxShared);
            if (e != cudaSuccess) return e;
            eng.fa3_sm90_d72_set = true;
        }
        int32_t stride = (row_stride_qkv > 0) ? row_stride_qkv : (H * D_REAL);
        dim3 grid(static_cast<uint32_t>((S + 127) / 128), static_cast<uint32_t>(H), static_cast<uint32_t>(B));
        ad_fa3_wgmma_d72_bf16_kernel<<<grid, 256, smem90, stream>>>(
            Q, K, V, O, B, H, S, S, stride, ld_o, scale);
        return cudaGetLastError();
    }
    constexpr int NTHREADS = (BR / 16) * 32;
    size_t smem = flash_attn_smem_bytes<D_PAD, BR, BC>();
    bool& attr_set = (D_REAL == 72) ? eng.fa2_attr_d72_set : eng.fa2_attr_d64_set;
    if (!attr_set) {
        if (smem > 48u * 1024u) {
            cudaError_t e = cudaFuncSetAttribute(ad_flash_attn_bf16_kernel<D_REAL, D_PAD, BR, BC>,
                                 cudaFuncAttributeMaxDynamicSharedMemorySize, static_cast<int>(smem));
            if (e == cudaSuccess) e = cudaFuncSetAttribute(ad_flash_attn_bf16_kernel<D_REAL, D_PAD, BR, BC>,
                                 cudaFuncAttributePreferredSharedMemoryCarveout,
                                 cudaSharedmemCarveoutMaxShared);
            if (e != cudaSuccess) return e;
        }
        attr_set = true;
    }
    int64_t total_work = static_cast<int64_t>(B) * H * ((S + BR - 1) / BR);
    int grid = static_cast<int>(total_work > 65535 ? 65535 : total_work);
    ad_flash_attn_bf16_kernel<D_REAL, D_PAD, BR, BC><<<grid, NTHREADS, smem, stream>>>(
        Q, K, V, O, t5_rel_bias, t5_bucket_lut, B, H, S, S, ld_o, scale, is_causal, row_stride_qkv);
    return cudaGetLastError();
}

/* Weight loaders for FLUX, DiT, CLIP, T5 */
static inline int32_t load_flux_weights(
    const ComponentArchive& ar, const AdModelConfig& mc, FluxWeights* fw,
    WeightSlabBuilder& wb, std::vector<std::pair<const __nv_bfloat16**, uint64_t>>& fx,
    char* err, int64_t cap) {
    auto lin = [&](const std::string& pfx, uint64_t o, uint64_t i, LinearW* lw) -> int32_t {
        int32_t r = wb.add_tensor(ar, pfx + ".weight", {o, i}, &lw->w, fx, err, cap);
        if (r != AD_OK) return r;
        return wb.add_tensor(ar, pfx + ".bias", {o}, &lw->b, fx, err, cap);
    };
    int32_t r = lin("time_text_embed.timestep_embedder.linear_1", 3072, 256, &fw->time_lin1); if (r != AD_OK) return r;
    r = lin("time_text_embed.timestep_embedder.linear_2", 3072, 3072, &fw->time_lin2); if (r != AD_OK) return r;
    if (mc.guidance_embeds) {
        r = lin("time_text_embed.guidance_embedder.linear_1", 3072, 256, &fw->guid_lin1); if (r != AD_OK) return r;
        r = lin("time_text_embed.guidance_embedder.linear_2", 3072, 3072, &fw->guid_lin2); if (r != AD_OK) return r;
    }
    r = lin("time_text_embed.text_embedder.linear_1", 3072, 768, &fw->text_lin1); if (r != AD_OK) return r;
    r = lin("time_text_embed.text_embedder.linear_2", 3072, 3072, &fw->text_lin2); if (r != AD_OK) return r;
    r = lin("x_embedder", 3072, 64, &fw->x_emb); if (r != AD_OK) return r;
    r = lin("context_embedder", 3072, 4096, &fw->ctx_emb); if (r != AD_OK) return r;

    fw->dbl.resize(static_cast<size_t>(mc.num_layers));
    for (int32_t i = 0; i < mc.num_layers; ++i) {
        auto& b = fw->dbl[i];
        std::string p = "transformer_blocks." + std::to_string(i) + ".";
        r = lin(p + "norm1.linear", 18432, 3072, &b.norm1_lin); if (r != AD_OK) return r;
        r = lin(p + "norm1_context.linear", 18432, 3072, &b.norm1_ctx_lin); if (r != AD_OK) return r;
        r = wb.add_fused_rows(ar, {p + "attn.to_q.weight", p + "attn.to_k.weight", p + "attn.to_v.weight"},
                              {{3072, 3072}, {3072, 3072}, {3072, 3072}}, &b.qkv_img.w, fx, err, cap); if (r != AD_OK) return r;
        r = wb.add_fused_rows(ar, {p + "attn.to_q.bias", p + "attn.to_k.bias", p + "attn.to_v.bias"},
                              {{3072}, {3072}, {3072}}, &b.qkv_img.b, fx, err, cap); if (r != AD_OK) return r;
        r = wb.add_fused_rows(ar, {p + "attn.add_q_proj.weight", p + "attn.add_k_proj.weight", p + "attn.add_v_proj.weight"},
                              {{3072, 3072}, {3072, 3072}, {3072, 3072}}, &b.qkv_txt.w, fx, err, cap); if (r != AD_OK) return r;
        r = wb.add_fused_rows(ar, {p + "attn.add_q_proj.bias", p + "attn.add_k_proj.bias", p + "attn.add_v_proj.bias"},
                              {{3072}, {3072}, {3072}}, &b.qkv_txt.b, fx, err, cap); if (r != AD_OK) return r;
        r = wb.add_tensor(ar, p + "attn.norm_q.weight", {128}, &b.norm_q, fx, err, cap); if (r != AD_OK) return r;
        r = wb.add_tensor(ar, p + "attn.norm_k.weight", {128}, &b.norm_k, fx, err, cap); if (r != AD_OK) return r;
        r = wb.add_tensor(ar, p + "attn.norm_added_q.weight", {128}, &b.norm_added_q, fx, err, cap); if (r != AD_OK) return r;
        r = wb.add_tensor(ar, p + "attn.norm_added_k.weight", {128}, &b.norm_added_k, fx, err, cap); if (r != AD_OK) return r;
        r = lin(p + "attn.to_out.0", 3072, 3072, &b.to_out); if (r != AD_OK) return r;
        r = lin(p + "attn.to_add_out", 3072, 3072, &b.to_add_out); if (r != AD_OK) return r;
        r = lin(p + "ff.net.0.proj", 12288, 3072, &b.ff0); if (r != AD_OK) return r;
        r = lin(p + "ff.net.2", 3072, 12288, &b.ff2); if (r != AD_OK) return r;
        r = lin(p + "ff_context.net.0.proj", 12288, 3072, &b.ff_ctx0); if (r != AD_OK) return r;
        r = lin(p + "ff_context.net.2", 3072, 12288, &b.ff_ctx2); if (r != AD_OK) return r;
    }

    fw->sgl.resize(static_cast<size_t>(mc.num_single_layers));
    for (int32_t i = 0; i < mc.num_single_layers; ++i) {
        auto& b = fw->sgl[i];
        std::string p = "single_transformer_blocks." + std::to_string(i) + ".";
        r = lin(p + "norm.linear", 9216, 3072, &b.norm_lin); if (r != AD_OK) return r;
        r = wb.add_fused_rows(ar, {p + "attn.to_q.weight", p + "attn.to_k.weight", p + "attn.to_v.weight", p + "proj_mlp.weight"},
                              {{3072, 3072}, {3072, 3072}, {3072, 3072}, {12288, 3072}}, &b.qkv_mlp.w, fx, err, cap); if (r != AD_OK) return r;
        r = wb.add_fused_rows(ar, {p + "attn.to_q.bias", p + "attn.to_k.bias", p + "attn.to_v.bias", p + "proj_mlp.bias"},
                              {{3072}, {3072}, {3072}, {12288}}, &b.qkv_mlp.b, fx, err, cap); if (r != AD_OK) return r;
        r = wb.add_tensor(ar, p + "attn.norm_q.weight", {128}, &b.norm_q, fx, err, cap); if (r != AD_OK) return r;
        r = wb.add_tensor(ar, p + "attn.norm_k.weight", {128}, &b.norm_k, fx, err, cap); if (r != AD_OK) return r;
        r = wb.add_split_cols(ar, p + "proj_out.weight", 3072, 3072, 12288,
                              &b.proj_out_attn.w, &b.proj_out_mlp.w, fx, err, cap); if (r != AD_OK) return r;
        r = wb.add_tensor(ar, p + "proj_out.bias", {3072}, &b.proj_out_attn.b, fx, err, cap); if (r != AD_OK) return r;
        b.proj_out_mlp.b = nullptr;
    }

    r = lin("norm_out.linear", 6144, 3072, &fw->norm_out_lin); if (r != AD_OK) return r;
    return lin("proj_out", 64, 3072, &fw->proj_out);
}

static inline int32_t load_dit_weights(
    const ComponentArchive& ar, const AdModelConfig& mc, DitWeights* dw,
    WeightSlabBuilder& wb, std::vector<std::pair<const __nv_bfloat16**, uint64_t>>& fx,
    char* err, int64_t cap) {
    auto lin = [&](const std::string& pfx, uint64_t o, uint64_t i, LinearW* lw) -> int32_t {
        int32_t r = wb.add_tensor(ar, pfx + ".weight", {o, i}, &lw->w, fx, err, cap);
        if (r != AD_OK) return r;
        return wb.add_tensor(ar, pfx + ".bias", {o}, &lw->b, fx, err, cap);
    };
    int32_t r = wb.add_tensor(ar, "pos_embed.proj.weight", {1152, 4, 2, 2}, &dw->pos_emb_proj.w, fx, err, cap); if (r != AD_OK) return r;
    r = wb.add_tensor(ar, "pos_embed.proj.bias", {1152}, &dw->pos_emb_proj.b, fx, err, cap); if (r != AD_OK) return r;

    dw->blocks.resize(static_cast<size_t>(mc.num_layers));
    for (int32_t i = 0; i < mc.num_layers; ++i) {
        auto& b = dw->blocks[i];
        std::string p = "transformer_blocks." + std::to_string(i) + ".";
        r = lin(p + "norm1.emb.timestep_embedder.linear_1", 1152, 256, &b.time_lin1); if (r != AD_OK) return r;
        r = lin(p + "norm1.emb.timestep_embedder.linear_2", 1152, 1152, &b.time_lin2); if (r != AD_OK) return r;
        r = wb.add_tensor(ar, p + "norm1.emb.class_embedder.embedding_table.weight", {1001, 1152}, &b.class_emb, fx, err, cap); if (r != AD_OK) return r;
        r = lin(p + "norm1.linear", 6912, 1152, &b.norm1_lin); if (r != AD_OK) return r;
        r = wb.add_fused_rows(ar, {p + "attn1.to_q.weight", p + "attn1.to_k.weight", p + "attn1.to_v.weight"},
                              {{1152, 1152}, {1152, 1152}, {1152, 1152}}, &b.qkv.w, fx, err, cap); if (r != AD_OK) return r;
        r = wb.add_fused_rows(ar, {p + "attn1.to_q.bias", p + "attn1.to_k.bias", p + "attn1.to_v.bias"},
                              {{1152}, {1152}, {1152}}, &b.qkv.b, fx, err, cap); if (r != AD_OK) return r;
        r = lin(p + "attn1.to_out.0", 1152, 1152, &b.to_out); if (r != AD_OK) return r;
        r = lin(p + "ff.net.0.proj", 4608, 1152, &b.ff0); if (r != AD_OK) return r;
        r = lin(p + "ff.net.2", 1152, 4608, &b.ff2); if (r != AD_OK) return r;
    }
    r = lin("proj_out_1", 2304, 1152, &dw->proj_out_1); if (r != AD_OK) return r;
    return lin("proj_out_2", 32, 1152, &dw->proj_out_2);
}

static inline int32_t load_clip_and_t5_weights(
    const ComponentArchive& clip_ar, const ComponentArchive& t5_ar,
    ClipWeights* cw, T5Weights* tw,
    WeightSlabBuilder& wb, std::vector<std::pair<const __nv_bfloat16**, uint64_t>>& fx,
    char* err, int64_t cap) {
    auto clin = [&](const std::string& pfx, uint64_t o, uint64_t i, LinearW* lw) -> int32_t {
        int32_t r = wb.add_tensor(clip_ar, pfx + ".weight", {o, i}, &lw->w, fx, err, cap);
        if (r != AD_OK) return r;
        return wb.add_tensor(clip_ar, pfx + ".bias", {o}, &lw->b, fx, err, cap);
    };
    int32_t r = wb.add_tensor(clip_ar, "text_model.embeddings.token_embedding.weight", {49408, 768}, &cw->tok_emb, fx, err, cap); if (r != AD_OK) return r;
    r = wb.add_tensor(clip_ar, "text_model.embeddings.position_embedding.weight", {77, 768}, &cw->pos_emb, fx, err, cap); if (r != AD_OK) return r;
    cw->layers.resize(12);
    for (int i = 0; i < 12; ++i) {
        auto& l = cw->layers[i];
        std::string p = "text_model.encoder.layers." + std::to_string(i) + ".";
        r = wb.add_tensor(clip_ar, p + "layer_norm1.weight", {768}, &l.ln1.w, fx, err, cap); if (r != AD_OK) return r;
        r = wb.add_tensor(clip_ar, p + "layer_norm1.bias", {768}, &l.ln1.b, fx, err, cap); if (r != AD_OK) return r;
        r = wb.add_fused_rows(clip_ar, {p + "self_attn.q_proj.weight", p + "self_attn.k_proj.weight", p + "self_attn.v_proj.weight"},
                              {{768, 768}, {768, 768}, {768, 768}}, &l.qkv.w, fx, err, cap); if (r != AD_OK) return r;
        r = wb.add_fused_rows(clip_ar, {p + "self_attn.q_proj.bias", p + "self_attn.k_proj.bias", p + "self_attn.v_proj.bias"},
                              {{768}, {768}, {768}}, &l.qkv.b, fx, err, cap); if (r != AD_OK) return r;
        r = clin(p + "self_attn.out_proj", 768, 768, &l.out_proj); if (r != AD_OK) return r;
        r = wb.add_tensor(clip_ar, p + "layer_norm2.weight", {768}, &l.ln2.w, fx, err, cap); if (r != AD_OK) return r;
        r = wb.add_tensor(clip_ar, p + "layer_norm2.bias", {768}, &l.ln2.b, fx, err, cap); if (r != AD_OK) return r;
        r = clin(p + "mlp.fc1", 3072, 768, &l.fc1); if (r != AD_OK) return r;
        r = clin(p + "mlp.fc2", 768, 3072, &l.fc2); if (r != AD_OK) return r;
    }
    r = wb.add_tensor(clip_ar, "text_model.final_layer_norm.weight", {768}, &cw->final_ln.w, fx, err, cap); if (r != AD_OK) return r;
    r = wb.add_tensor(clip_ar, "text_model.final_layer_norm.bias", {768}, &cw->final_ln.b, fx, err, cap); if (r != AD_OK) return r;

    r = wb.add_tensor(t5_ar, "shared.weight", {32128, 4096}, &tw->shared, fx, err, cap); if (r != AD_OK) return r;
    r = wb.add_tensor(t5_ar, "encoder.block.0.layer.0.SelfAttention.relative_attention_bias.weight", {32, 64}, &tw->rel_bias, fx, err, cap); if (r != AD_OK) return r;
    tw->layers.resize(24);
    for (int i = 0; i < 24; ++i) {
        auto& l = tw->layers[i];
        std::string p = "encoder.block." + std::to_string(i) + ".layer.";
        r = wb.add_tensor(t5_ar, p + "0.layer_norm.weight", {4096}, &l.attn_ln, fx, err, cap); if (r != AD_OK) return r;
        r = wb.add_fused_rows(t5_ar, {p + "0.SelfAttention.q.weight", p + "0.SelfAttention.k.weight", p + "0.SelfAttention.v.weight"},
                              {{4096, 4096}, {4096, 4096}, {4096, 4096}}, &l.qkv.w, fx, err, cap); if (r != AD_OK) return r;
        l.qkv.b = nullptr;
        r = wb.add_tensor(t5_ar, p + "0.SelfAttention.o.weight", {4096, 4096}, &l.o_proj.w, fx, err, cap); if (r != AD_OK) return r;
        l.o_proj.b = nullptr;
        r = wb.add_tensor(t5_ar, p + "1.layer_norm.weight", {4096}, &l.ff_ln, fx, err, cap); if (r != AD_OK) return r;
        r = wb.add_tensor(t5_ar, p + "1.DenseReluDense.wi_0.weight", {10240, 4096}, &l.wi_0.w, fx, err, cap); if (r != AD_OK) return r;
        r = wb.add_tensor(t5_ar, p + "1.DenseReluDense.wi_1.weight", {10240, 4096}, &l.wi_1.w, fx, err, cap); if (r != AD_OK) return r;
        r = wb.add_tensor(t5_ar, p + "1.DenseReluDense.wo.weight", {4096, 10240}, &l.wo.w, fx, err, cap); if (r != AD_OK) return r;
    }
    return wb.add_tensor(t5_ar, "encoder.final_layer_norm.weight", {4096}, &tw->final_ln, fx, err, cap);
}

} /* namespace ad */

#endif /* AD_ENGINE_STATE_CUH */
