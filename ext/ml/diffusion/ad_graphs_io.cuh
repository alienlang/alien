#ifndef AD_GRAPHS_IO_CUH
#define AD_GRAPHS_IO_CUH

#include "ad_forward_dit.cuh"
#include "ad_forward_vae_text.cuh"

#include <cmath>
#include <cstdint>
#include <cstring>
#include <vector>

namespace ad {

/* Build DiT 2D sincos positional embedding [256, 1152] BF16 matching diffusers get_2d_sincos_pos_embed */
static inline int32_t upload_dit_pos_embed(AdEngine& eng, char* err, int64_t cap) {
    const int32_t G = 16, D = 1152, half = D / 2, qtr = half / 2;
    std::vector<uint16_t> h_pos(static_cast<size_t>(G * G) * D);
    for (int32_t y = 0; y < G; ++y) {
        for (int32_t x = 0; x < G; ++x) {
            size_t row = static_cast<size_t>(y * G + x) * D;
            double coords[2] = {static_cast<double>(x), static_cast<double>(y)};
            for (int axis = 0; axis < 2; ++axis) {
                for (int i = 0; i < qtr; ++i) {
                    double omega = 1.0 / std::pow(10000.0, static_cast<double>(i) / static_cast<double>(qtr));
                    double ang = coords[axis] * omega;
                    __nv_bfloat16 sb = __float2bfloat16_rn(static_cast<float>(std::sin(ang)));
                    __nv_bfloat16 cb = __float2bfloat16_rn(static_cast<float>(std::cos(ang)));
                    std::memcpy(&h_pos[row + axis * half + i], &sb, 2);
                    std::memcpy(&h_pos[row + axis * half + qtr + i], &cb, 2);
                }
            }
        }
    }
    cudaError_t ce = cudaMemcpyAsync(eng.reg_ptr(AD_REG_POS_EMB), h_pos.data(),
                                     h_pos.size() * sizeof(uint16_t), cudaMemcpyHostToDevice, eng.stream);
    if (ce != cudaSuccess) {
        set_err(err, cap, "upload DiT pos_embed failed: %s", cudaGetErrorString(ce));
        return AD_ERR_CUDA;
    }
    return AD_OK;
}

/* Verify captured CUDA graph contains ZERO MemAlloc / MemFree nodes (§5.2) */
static inline int32_t validate_graph_no_alloc_nodes(cudaGraph_t g, int64_t* out_nodes, char* err, int64_t cap) {
    size_t num_nodes = 0;
    cudaError_t ce = cudaGraphGetNodes(g, nullptr, &num_nodes);
    if (ce != cudaSuccess) {
        set_err(err, cap, "cudaGraphGetNodes count failed: %s", cudaGetErrorString(ce));
        return AD_ERR_GRAPH;
    }
    std::vector<cudaGraphNode_t> nodes(num_nodes);
    if (num_nodes > 0) {
        ce = cudaGraphGetNodes(g, nodes.data(), &num_nodes);
        if (ce != cudaSuccess) {
            set_err(err, cap, "cudaGraphGetNodes fetch failed: %s", cudaGetErrorString(ce));
            return AD_ERR_GRAPH;
        }
        for (size_t i = 0; i < num_nodes; ++i) {
            cudaGraphNodeType ntype {};
            ce = cudaGraphNodeGetType(nodes[i], &ntype);
            if (ce != cudaSuccess) {
                set_err(err, cap, "cudaGraphNodeGetType failed: %s", cudaGetErrorString(ce));
                return AD_ERR_GRAPH;
            }
            if (ntype == cudaGraphNodeTypeMemAlloc || ntype == cudaGraphNodeTypeMemFree) {
                set_err(err, cap, "forbidden cudaGraphNodeTypeMemAlloc/MemFree node detected in captured graph");
                return AD_ERR_GRAPH;
            }
        }
    }
    *out_nodes = static_cast<int64_t>(num_nodes);
    return AD_OK;
}

/* Capture 3-Tier CUDA Graphs (graph_e2e, graph_step, graph_vae) */
static inline int32_t capture_all_graphs(AdEngine& eng, char* err, int64_t cap) {
    eng.destroy_graphs();
    const auto& mc = eng.mc;
    const auto& rc = eng.rc;
    const int32_t is_flux = (mc.arch == AD_ARCH_FLUX);
    const int64_t lat_elems = is_flux
        ? static_cast<int64_t>(rc.batch_size) * 16 * (rc.height / 8) * (rc.width / 8)
        : static_cast<int64_t>(rc.batch_size) * 4 * 32 * 32;

    /* 1. Warm up cuBLASLt plan cache with autotune clobber allowed ONLY during disposable warmup */
    auto t0 = std::chrono::steady_clock::now();
    eng.lt_cache.allow_autotune_clobber = true;
    cudaError_t ce = is_flux
        ? launch_flux_step(eng, 0, nullptr, 1, eng.stream, false)
        : launch_dit_step(eng, 0, nullptr, 1, false, eng.stream, false);
    if (ce == cudaSuccess) ce = launch_vae_decode(eng, eng.stream, false);
    if (ce == cudaSuccess && is_flux && eng.text_loaded && rc.deterministic_plan == 0) {
        /* AD_REG_TXT_TOK_IDS overlaps PHASE_VAE: zero-fill valid token IDs (0) before text warmup! */
        ce = cudaMemsetAsync(eng.reg_ptr(AD_REG_TXT_TOK_IDS), 0,
                             static_cast<size_t>(eng.reg_bytes(AD_REG_TXT_TOK_IDS)), eng.stream);
        if (ce == cudaSuccess) ce = launch_text_encoders(eng, 77, rc.txt_len, eng.stream);
    }
    eng.lt_cache.allow_autotune_clobber = false;
    if (ce == cudaSuccess) ce = eng.sync_all_streams();
    else eng.classify_cuda_fault(ce);
    auto t1 = std::chrono::steady_clock::now();
    eng.plan_select_ms = std::chrono::duration<double, std::milli>(t1 - t0).count();
    if (ce != cudaSuccess) {
        set_err(err, cap, "warm-up pass before graph capture failed: %s", cudaGetErrorString(ce));
        return AD_ERR_CUDA;
    }

    auto capture_one = [&](cudaGraph_t* g_out, cudaGraphExec_t* ge_out, int64_t* n_out, auto fn) -> int32_t {
        cudaError_t c = cudaStreamBeginCapture(eng.stream, cudaStreamCaptureModeThreadLocal);
        if (c != cudaSuccess) {
            eng.classify_cuda_fault(c);
            set_err(err, cap, "cudaStreamBeginCapture failed: %s", cudaGetErrorString(c));
            return (eng.state == EngineState::FAILED) ? AD_ERR_CUDA : AD_ERR_GRAPH;
        }
        cudaError_t body_err = fn();
        cudaGraph_t g = nullptr;
        cudaError_t end_err = cudaStreamEndCapture(eng.stream, &g);
        if (body_err != cudaSuccess || end_err != cudaSuccess || !g) {
            if (g) cudaGraphDestroy(g);
            cudaError_t peek = cudaGetLastError();
            cudaError_t sync_err = eng.sync_all_streams();
            if (sync_err != cudaSuccess || AdEngine::is_sticky_cuda_error(body_err) ||
                AdEngine::is_sticky_cuda_error(end_err) || AdEngine::is_sticky_cuda_error(peek)) {
                eng.state = EngineState::FAILED;
            } else {
                eng.state = EngineState::UNPREPARED;
            }
            set_err(err, cap, "CUDA graph capture failed (body=%s, end=%s)",
                    cudaGetErrorString(body_err), cudaGetErrorString(end_err));
            return (eng.state == EngineState::FAILED) ? AD_ERR_CUDA : AD_ERR_GRAPH;
        }
        int32_t vrc = validate_graph_no_alloc_nodes(g, n_out, err, cap);
        if (vrc != AD_OK) {
            cudaGraphDestroy(g);
            return vrc;
        }
        cudaGraphExec_t ge = nullptr;
        c = cudaGraphInstantiate(&ge, g, nullptr, nullptr, 0);
        if (c == cudaSuccess) c = cudaGraphUpload(ge, eng.stream);
        if (c != cudaSuccess) {
            if (ge) cudaGraphExecDestroy(ge);
            cudaGraphDestroy(g);
            eng.classify_cuda_fault(c);
            set_err(err, cap, "cudaGraphInstantiate/Upload failed: %s", cudaGetErrorString(c));
            return (eng.state == EngineState::FAILED) ? AD_ERR_CUDA : AD_ERR_GRAPH;
        }
        *g_out = g;
        *ge_out = ge;
        return AD_OK;
    };

    auto g0 = std::chrono::steady_clock::now();
    /* Tier 1: graph_e2e (unrolled when num_steps <= AD_GRAPH_UNROLL_MAX_STEPS) */
    if (rc.num_steps <= AD_GRAPH_UNROLL_MAX_STEPS) {
        int32_t r = capture_one(&eng.g_e2e, &eng.g_e2e_exec, &eng.graph_e2e_nodes, [&]() -> cudaError_t {
            ad_step_init_e2e_kernel<<<static_cast<int>((lat_elems + 255) / 256), 256, 0, eng.stream>>>(
                eng.reg<float>(AD_REG_Z0), eng.reg<__nv_bfloat16>(AD_REG_LAT_BF16),
                eng.reg<float>(AD_REG_LAT_F32), eng.reg<float>(AD_REG_DPM_PREV_X0),
                eng.reg<int32_t>(AD_REG_STEP_IDX), lat_elems, rc.state_dtype);
            for (int32_t s = 0; s < rc.num_steps; ++s) {
                cudaError_t c = is_flux
                    ? launch_flux_step(eng, s, nullptr, 1, eng.stream, true)
                    : launch_dit_step(eng, s, nullptr, 1, false, eng.stream, true);
                if (c != cudaSuccess) return c;
            }
            return launch_vae_decode(eng, eng.stream, true);
        });
        if (r != AD_OK) return r;
    }

    /* Tier 2: graph_step (single step indexed via AD_REG_STEP_IDX, apply_sched=1, write_debug_eps=false,
     * followed by 1-thread device increment ad_inc_step_idx_kernel for zero-alloc looped N > 64 E2E!) */
    int32_t r = capture_one(&eng.g_step, &eng.g_step_exec, &eng.graph_step_nodes, [&]() -> cudaError_t {
        int32_t* d_si = eng.reg<int32_t>(AD_REG_STEP_IDX);
        cudaError_t c = is_flux
            ? launch_flux_step(eng, 0, d_si, 1, eng.stream, true)
            : launch_dit_step(eng, 0, d_si, 1, false, eng.stream, true);
        if (c == cudaSuccess) {
            ad_inc_step_idx_kernel<<<1, 1, 0, eng.stream>>>(d_si);
        }
        return c;
    });
    if (r != AD_OK) { eng.destroy_graphs(); return r; }

    /* Tier 3: graph_vae */
    r = capture_one(&eng.g_vae, &eng.g_vae_exec, &eng.graph_vae_nodes, [&]() -> cudaError_t {
        return launch_vae_decode(eng, eng.stream, true);
    });
    if (r != AD_OK) { eng.destroy_graphs(); return r; }

    auto g1 = std::chrono::steady_clock::now();
    eng.graph_capture_ms = std::chrono::duration<double, std::milli>(g1 - g0).count();
    return AD_OK;
}

/* Exact slot byte size & device pointer for AdTensorSlotId (§2.4) */
static inline int32_t get_slot_info(const AdEngine& eng, int32_t slot,
                                    void** dev_ptr, int64_t* nbytes, int32_t* is_bf16_to_f32_download,
                                    char* err, int64_t cap) {
    const auto& mc = eng.mc;
    const auto& rc = eng.rc;
    const int32_t B = rc.batch_size;
    const int32_t is_flux = (mc.arch == AD_ARCH_FLUX);
    const int64_t H_lat = rc.height / 8;
    const int64_t W_lat = rc.width / 8;
    *is_bf16_to_f32_download = 0;

    switch (slot) {
        case AD_SLOT_LAT_F32:
            *dev_ptr = eng.reg_ptr(AD_REG_LAT_F32);
            *nbytes = is_flux ? (B * 16 * H_lat * W_lat * 4) : (static_cast<int64_t>(B) * 4 * 32 * 32 * 4);
            return AD_OK;
        case AD_SLOT_RAW_MODEL_OUT:
            *dev_ptr = eng.reg_ptr(AD_REG_RAW_MODEL_OUT);
            *nbytes = is_flux ? (B * 16 * H_lat * W_lat * 4) : (static_cast<int64_t>(2 * B) * 8 * 32 * 32 * 4);
            return AD_OK;
        case AD_SLOT_CFG_EPS:
            if (is_flux) { set_err(err, cap, "AD_SLOT_CFG_EPS only valid for DiT"); return AD_ERR_INVALID_ARG; }
            *dev_ptr = eng.reg_ptr(AD_REG_CFG_EPS);
            *nbytes = static_cast<int64_t>(B) * 4 * 32 * 32 * 4;
            return AD_OK;
        case AD_SLOT_DPM_PREV_X0:
            if (is_flux) { set_err(err, cap, "AD_SLOT_DPM_PREV_X0 only valid for DiT"); return AD_ERR_INVALID_ARG; }
            *dev_ptr = eng.reg_ptr(AD_REG_DPM_PREV_X0);
            *nbytes = static_cast<int64_t>(B) * 4 * 32 * 32 * 4;
            return AD_OK;
        case AD_SLOT_PROMPT_EMBEDS:
            if (!is_flux) { set_err(err, cap, "AD_SLOT_PROMPT_EMBEDS only valid for FLUX"); return AD_ERR_INVALID_ARG; }
            *dev_ptr = eng.reg_ptr(AD_REG_PROMPT_EMBEDS);
            *nbytes = static_cast<int64_t>(B) * rc.txt_len * 4096 * 4;
            *is_bf16_to_f32_download = 1;
            return AD_OK;
        case AD_SLOT_POOLED_EMBEDS:
            if (!is_flux) { set_err(err, cap, "AD_SLOT_POOLED_EMBEDS only valid for FLUX"); return AD_ERR_INVALID_ARG; }
            *dev_ptr = eng.reg_ptr(AD_REG_POOLED_EMBEDS);
            *nbytes = static_cast<int64_t>(B) * 768 * 4;
            *is_bf16_to_f32_download = 1;
            return AD_OK;
        case AD_SLOT_VAE_F32:
            *dev_ptr = eng.reg_ptr(AD_REG_VAE_OUT);
            *nbytes = static_cast<int64_t>(B) * rc.height * rc.width * 3 * 4;
            *is_bf16_to_f32_download = 1;
            return AD_OK;
        case AD_SLOT_RGB8:
            *dev_ptr = eng.reg_ptr(AD_REG_RGB8_OUT);
            *nbytes = static_cast<int64_t>(B) * rc.height * rc.width * 3;
            return AD_OK;
        default:
            set_err(err, cap, "unknown tensor slot %d", slot);
            return AD_ERR_INVALID_ARG;
    }
}

} /* namespace ad */

#endif /* AD_GRAPHS_IO_CUH */
