#ifndef AD_C_API_CORE_CUH
#define AD_C_API_CORE_CUH

#include "ad_graphs_io.cuh"

#include <algorithm>
#include <cmath>
#include <cstdio>
#include <cstring>

namespace ad {

static inline int32_t create_engine_impl(
    const char* model_dir,
    int32_t arch,
    int32_t quant_mode,
    int32_t load_text_encoders,
    int64_t vram_budget_bytes,
    int64_t* out_handle) {
    char err[512] {};
    if (!model_dir || !out_handle || vram_budget_bytes <= 0) {
        EngineRegistry::inst().set_global_err("invalid argument to ad_ffi_create");
        return AD_ERR_INVALID_ARG;
    }
    *out_handle = 0;

    auto t0 = std::chrono::steady_clock::now();
    AdModelConfig mc {};
    int32_t rc = load_and_validate_model_config(model_dir, arch, quant_mode, load_text_encoders, &mc, err, sizeof(err));
    if (rc != AD_OK) {
        EngineRegistry::inst().set_global_err(err);
        return rc;
    }

    ScopedFd root_fd;
    rc = open_root_dir(model_dir, &root_fd, err, sizeof(err));
    if (rc != AD_OK) {
        EngineRegistry::inst().set_global_err(err);
        return rc;
    }

    auto eng = std::make_unique<AdEngine>();
    eng->mc = mc;
    eng->vram_budget_bytes = vram_budget_bytes;
    eng->model_dir = model_dir;

    ComponentArchive tf_ar, vae_ar, clip_ar, t5_ar;
    rc = tf_ar.open(root_fd.fd, "transformer", "diffusion_pytorch_model.safetensors",
                    "diffusion_pytorch_model.safetensors.index.json", err, sizeof(err));
    if (rc != AD_OK) { EngineRegistry::inst().set_global_err(err); return rc; }

    rc = vae_ar.open(root_fd.fd, "vae", "diffusion_pytorch_model.safetensors",
                     "diffusion_pytorch_model.safetensors.index.json", err, sizeof(err));
    if (rc != AD_OK) { EngineRegistry::inst().set_global_err(err); return rc; }

    if (mc.arch == AD_ARCH_FLUX && load_text_encoders) {
        rc = clip_ar.open(root_fd.fd, "text_encoder", "model.safetensors",
                          "model.safetensors.index.json", err, sizeof(err));
        if (rc != AD_OK) { EngineRegistry::inst().set_global_err(err); return rc; }
        rc = t5_ar.open(root_fd.fd, "text_encoder_2", "model.safetensors",
                        "model.safetensors.index.json", err, sizeof(err));
        if (rc != AD_OK) { EngineRegistry::inst().set_global_err(err); return rc; }
    }

    WeightSlabBuilder wb;
    std::vector<std::pair<const __nv_bfloat16**, uint64_t>> fixups;
    if (mc.arch == AD_ARCH_FLUX) {
        rc = load_flux_weights(tf_ar, mc, &eng->flux_w, wb, fixups, err, sizeof(err));
    } else {
        rc = load_dit_weights(tf_ar, mc, &eng->dit_w, wb, fixups, err, sizeof(err));
    }
    if (rc != AD_OK) { EngineRegistry::inst().set_global_err(err); return rc; }

    rc = load_vae_weights(vae_ar, mc, &eng->vae_w, wb, fixups, err, sizeof(err));
    if (rc != AD_OK) { EngineRegistry::inst().set_global_err(err); return rc; }

    if (mc.arch == AD_ARCH_FLUX && load_text_encoders) {
        rc = load_clip_and_t5_weights(clip_ar, t5_ar, &eng->clip_w, &eng->t5_w, wb, fixups, err, sizeof(err));
        if (rc != AD_OK) { EngineRegistry::inst().set_global_err(err); return rc; }
        eng->text_loaded = true;
    }

    rc = wb.commit_to_gpu(&eng->d_weight_slab, &eng->weight_slab_bytes,
                          vram_budget_bytes, fixups, err, sizeof(err));
    if (rc != AD_OK) { EngineRegistry::inst().set_global_err(err); return rc; }
    eng->mc.weight_bytes = eng->weight_slab_bytes;

    int dev_id = 0, maj = 8, min = 0;
    if (cudaGetDevice(&dev_id) == cudaSuccess) {
        if (cudaDeviceGetAttribute(&maj, cudaDevAttrComputeCapabilityMajor, dev_id) == cudaSuccess) {
            eng->sm_major = maj;
        }
        cudaDeviceGetAttribute(&min, cudaDevAttrComputeCapabilityMinor, dev_id);
    }

    cudaError_t ce = cudaStreamCreateWithFlags(&eng->stream, cudaStreamNonBlocking);
    if (ce == cudaSuccess) ce = cudaStreamCreateWithFlags(&eng->stream2, cudaStreamNonBlocking);
    if (ce == cudaSuccess) ce = cudaEventCreateWithFlags(&eng->ev_fork, cudaEventDisableTiming);
    if (ce == cudaSuccess) ce = cudaEventCreateWithFlags(&eng->ev_join, cudaEventDisableTiming);
    if (ce == cudaSuccess) ce = cudaEventCreateWithFlags(&eng->ev_mod,  cudaEventDisableTiming);
    if (ce == cudaSuccess) ce = cudaEventCreateWithFlags(&eng->stage_ev, cudaEventDisableTiming);
    if (ce == cudaSuccess) ce = cudaEventCreate(&eng->t_start);
    if (ce == cudaSuccess) ce = cudaEventCreate(&eng->t_end);
    if (ce == cudaSuccess && cublasLtCreate(&eng->lt_cache.lt) != CUBLAS_STATUS_SUCCESS) ce = cudaErrorUnknown;
    if (ce != cudaSuccess) {
        set_err(err, sizeof(err), "CUDA stream/event/cuBLASLt init failed: %s", cudaGetErrorString(ce));
        EngineRegistry::inst().set_global_err(err);
        if (eng->lt_cache.lt) cublasLtDestroy(eng->lt_cache.lt);
        if (eng->t_end) cudaEventDestroy(eng->t_end);
        if (eng->t_start) cudaEventDestroy(eng->t_start);
        if (eng->stage_ev) cudaEventDestroy(eng->stage_ev);
        if (eng->ev_mod)  cudaEventDestroy(eng->ev_mod);
        if (eng->ev_join) cudaEventDestroy(eng->ev_join);
        if (eng->ev_fork) cudaEventDestroy(eng->ev_fork);
        if (eng->stream2) cudaStreamDestroy(eng->stream2);
        if (eng->stream) cudaStreamDestroy(eng->stream);
        if (eng->d_weight_slab) cudaFree(eng->d_weight_slab);
        return AD_ERR_CUDA;
    }

    /* Probe Hopper sm_90a WGMMA cubin on eng->stream using a per-call device flag
     * (no global __device__ mutable state, no explicit cudaDeviceSynchronize, and immediate launch error check). */
    if (maj == 9 && min == 0) {
        int32_t* d_flag = nullptr;
        if (cudaMalloc(&d_flag, sizeof(int32_t)) == cudaSuccess) {
            int32_t h_flag = 0;
            cudaError_t pe = cudaMemsetAsync(d_flag, 0, sizeof(int32_t), eng->stream);
            if (pe == cudaSuccess) {
                ad_sm90_wgmma_probe_kernel<<<1, 1, 0, eng->stream>>>(d_flag);
                pe = cudaGetLastError();
            }
            if (pe == cudaSuccess) {
                pe = cudaMemcpyAsync(&h_flag, d_flag, sizeof(int32_t), cudaMemcpyDeviceToHost, eng->stream);
            }
            if (pe == cudaSuccess) {
                pe = cudaStreamSynchronize(eng->stream);
            }
            if (pe == cudaSuccess && h_flag == 1) {
                eng->sm90_wgmma_avail = true;
            } else if (pe != cudaSuccess) {
                cudaGetLastError();
            }
            cudaFree(d_flag);
        } else {
            cudaGetLastError();
        }
    }

    auto t1 = std::chrono::steady_clock::now();
    eng->load_ms = std::chrono::duration<double, std::milli>(t1 - t0).count();
    eng->state = EngineState::UNPREPARED;
    *out_handle = EngineRegistry::inst().insert(std::shared_ptr<AdEngine>(eng.release()));
    return AD_OK;
}

static inline int32_t destroy_engine_impl(int64_t handle) {
    std::shared_ptr<AdEngine> eng = EngineRegistry::inst().erase(handle);
    if (!eng) return AD_ERR_INVALID_ARG;
    std::lock_guard<std::mutex> lk(eng->mu);
    if (eng->destroyed) return AD_ERR_INVALID_ARG;
    eng->destroyed = true;
    eng->sync_all_streams();
    eng->destroy_graphs();
    /* Respect quarantine invariant: never free pinned host staging if DMA completion could not be established! */
    if (eng->d_host_stage && !eng->staging_quarantined) {
        cudaFreeHost(eng->d_host_stage);
        eng->d_host_stage = nullptr;
    }
    if (eng->d_work_slab)   { cudaFree(eng->d_work_slab);   eng->d_work_slab = nullptr; }
    if (eng->d_weight_slab) { cudaFree(eng->d_weight_slab); eng->d_weight_slab = nullptr; }
    if (eng->lt_cache.lt)   { cublasLtDestroy(eng->lt_cache.lt); eng->lt_cache.lt = nullptr; }
    if (eng->t_end)    { cudaEventDestroy(eng->t_end);    eng->t_end = nullptr; }
    if (eng->t_start)  { cudaEventDestroy(eng->t_start);  eng->t_start = nullptr; }
    if (eng->stage_ev) { cudaEventDestroy(eng->stage_ev); eng->stage_ev = nullptr; }
    if (eng->ev_mod)   { cudaEventDestroy(eng->ev_mod);   eng->ev_mod = nullptr; }
    if (eng->ev_join)  { cudaEventDestroy(eng->ev_join);  eng->ev_join = nullptr; }
    if (eng->ev_fork)  { cudaEventDestroy(eng->ev_fork);  eng->ev_fork = nullptr; }
    if (eng->stream2)  { cudaStreamDestroy(eng->stream2); eng->stream2 = nullptr; }
    if (eng->stream)   { cudaStreamDestroy(eng->stream);  eng->stream = nullptr; }
    return AD_OK;
}

static inline int32_t prepare_run_impl(
    AdEngine* eng,
    const AdRunConfig* rc_in,
    const AdScheduleTables* sched_in,
    const AdSlabPlan* plan_in) {
    char err[512] {};
    if (!eng || !rc_in || !sched_in || !plan_in) return AD_ERR_INVALID_ARG;
    std::lock_guard<std::mutex> lk(eng->mu);
    if (eng->destroyed) return AD_ERR_INVALID_ARG;
    if (eng->state == EngineState::FAILED) {
        eng->set_last_error("engine is in terminal FAILED state");
        return AD_ERR_CUDA;
    }

    int32_t r = validate_run_config(&eng->mc, rc_in, err, sizeof(err));
    if (r != AD_OK) { eng->set_last_error(err); return r; }
    r = ad_validate_schedule(&eng->mc, rc_in, sched_in, err, sizeof(err));
    if (r != AD_OK) { eng->set_last_error(err); return r; }
    /* ad_validate_slab_plan adds model_cfg->weight_bytes internally: pass full vram_budget_bytes! */
    r = ad_validate_slab_plan(&eng->mc, rc_in, plan_in, eng->vram_budget_bytes, err, sizeof(err));
    if (r != AD_OK) { eng->set_last_error(err); return r; }

    if (eng->sync_all_streams() != cudaSuccess) {
        eng->set_last_error("stream synchronization failed before re-prepare");
        return AD_ERR_CUDA;
    }
    r = eng->drain_staging(err, sizeof(err));
    if (r != AD_OK) { eng->set_last_error(err); return r; }

    eng->destroy_graphs();
    eng->valid_slots = 0;
    eng->has_z0 = eng->has_flux_cond = eng->has_dit_class = eng->has_step_state = false;
    eng->expected_step_idx = 0;
    eng->dpm_history_valid_for_step = -1;
    eng->state = EngineState::UNPREPARED;

    int64_t need_work = static_cast<int64_t>(plan_in->total_work_bytes);
    if (!eng->d_work_slab || eng->work_slab_bytes < need_work) {
        if (eng->d_work_slab) { cudaFree(eng->d_work_slab); eng->d_work_slab = nullptr; eng->work_slab_bytes = 0; }
        cudaError_t ce = cudaMalloc(&eng->d_work_slab, static_cast<size_t>(need_work));
        if (ce != cudaSuccess) {
            set_err(err, sizeof(err), "cudaMalloc work slab (%lld B) failed: %s",
                    static_cast<long long>(need_work), cudaGetErrorString(ce));
            eng->set_last_error(err);
            return AD_ERR_OOM;
        }
        eng->work_slab_bytes = need_work;
    }

    int64_t need_stage = std::max<int64_t>(
        static_cast<int64_t>(rc_in->batch_size) * rc_in->height * rc_in->width * 3 * 4,
        static_cast<int64_t>(rc_in->batch_size) * std::max<int32_t>(rc_in->txt_len, 1) * 4096 * 4);
    need_stage = std::max<int64_t>(need_stage, 16LL * 1024LL * 1024LL);
    if (!eng->d_host_stage || eng->host_stage_bytes < need_stage) {
        if (eng->d_host_stage && !eng->staging_quarantined) {
            cudaFreeHost(eng->d_host_stage);
            eng->d_host_stage = nullptr;
            eng->host_stage_bytes = 0;
        }
        cudaError_t ce = cudaMallocHost(&eng->d_host_stage, static_cast<size_t>(need_stage));
        if (ce != cudaSuccess) {
            set_err(err, sizeof(err), "cudaMallocHost staging (%lld B) failed: %s",
                    static_cast<long long>(need_stage), cudaGetErrorString(ce));
            eng->set_last_error(err);
            return AD_ERR_OOM;
        }
        eng->host_stage_bytes = need_stage;
    }

    eng->rc = *rc_in;
    eng->sched = *sched_in;
    eng->slab = *plan_in;
    eng->index_slab_regions(*plan_in);

    /* Wire cuBLASLt workspace & disjoint 16 MiB FP32 strip */
    eng->lt_cache.ws_ptr = eng->reg_ptr(AD_REG_CUBLAS_WS);
    eng->lt_cache.ws_cap = static_cast<size_t>(eng->reg_bytes(AD_REG_CUBLAS_WS));
    eng->lt_cache.f32_strip_ptr = eng->reg<float>(AD_REG_GEMM_F32_STRIP);
    eng->lt_cache.f32_strip_cap = static_cast<size_t>(eng->reg_bytes(AD_REG_GEMM_F32_STRIP));
    eng->lt_cache.deterministic_plan = rc_in->deterministic_plan;
    eng->lt_cache.clear();

    /* Zero work slab, upload schedule tables & geometry tables into persistent slab regions */
    cudaError_t ce = cudaMemsetAsync(eng->d_work_slab, 0, static_cast<size_t>(need_work), eng->stream);
    if (ce == cudaSuccess) {
        ce = cudaMemcpyAsync(eng->reg_ptr(AD_REG_SCHED_TABLES), &eng->sched,
                             sizeof(AdScheduleTables), cudaMemcpyHostToDevice, eng->stream);
    }
    if (ce != cudaSuccess) {
        set_err(err, sizeof(err), "init work slab/schedule failed: %s", cudaGetErrorString(ce));
        eng->set_last_error(err);
        return AD_ERR_CUDA;
    }

    if (eng->mc.arch == AD_ARCH_FLUX) {
        const int32_t Hp = rc_in->height / 16;
        const int32_t Wp = rc_in->width / 16;
        const int32_t S_tot = rc_in->txt_len + Hp * Wp;
        ad_flux_build_rope_kernel<<<S_tot, 64, 0, eng->stream>>>(
            eng->reg<float>(AD_REG_ROPE_COS), eng->reg<float>(AD_REG_ROPE_SIN),
            rc_in->txt_len, Hp, Wp);
        if (eng->text_loaded && eng->reg_ptr(AD_REG_T5_BUCKET_LUT)) {
            const int32_t S = rc_in->txt_len;
            std::vector<int8_t> h_bkt(static_cast<size_t>(2 * S - 1));
            for (int32_t d = -(S - 1); d <= (S - 1); ++d) {
                h_bkt[static_cast<size_t>(d + (S - 1))] = t5_relative_position_bucket_host(d);
            }
            ce = cudaMemcpyAsync(eng->reg_ptr(AD_REG_T5_BUCKET_LUT), h_bkt.data(),
                                 h_bkt.size() * sizeof(int8_t), cudaMemcpyHostToDevice, eng->stream);
            if (ce != cudaSuccess) {
                set_err(err, sizeof(err), "upload T5 bucket LUT failed: %s", cudaGetErrorString(ce));
                eng->set_last_error(err);
                return AD_ERR_CUDA;
            }
        }
    } else {
        r = upload_dit_pos_embed(*eng, err, sizeof(err));
        if (r != AD_OK) { eng->set_last_error(err); return r; }
        std::vector<int32_t> init_cls(static_cast<size_t>(2 * rc_in->batch_size), 1000);
        ce = cudaMemcpyAsync(eng->reg_ptr(AD_REG_CLASS_IDS), init_cls.data(),
                             init_cls.size() * sizeof(int32_t), cudaMemcpyHostToDevice, eng->stream);
        if (ce != cudaSuccess) {
            set_err(err, sizeof(err), "init DiT class IDs failed: %s", cudaGetErrorString(ce));
            eng->set_last_error(err);
            return AD_ERR_CUDA;
        }
    }

    if (rc_in->use_cuda_graph) {
        r = capture_all_graphs(*eng, err, sizeof(err));
        if (r != AD_OK) { eng->set_last_error(err); return r; }
    } else {
        ce = cudaStreamSynchronize(eng->stream);
        if (ce != cudaSuccess) {
            set_err(err, sizeof(err), "prepare sync failed: %s", cudaGetErrorString(ce));
            eng->set_last_error(err);
            return AD_ERR_CUDA;
        }
    }

    eng->state = EngineState::READY;
    return AD_OK;
}

} /* namespace ad */

#endif /* AD_C_API_CORE_CUH */
