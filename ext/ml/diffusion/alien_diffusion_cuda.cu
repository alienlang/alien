#define AD_EXPORT_C_SYMBOLS
#include "ad_c_api_exec.cuh"

#include <cstdio>
#include <cstring>

using namespace ad;

extern "C" {

int32_t ad_ffi_create(
    const char* model_dir,
    int32_t arch,
    int32_t quant_mode,
    int32_t load_text_encoders,
    int64_t vram_budget_bytes,
    int64_t* out_handle) {
    return create_engine_impl(model_dir, arch, quant_mode, load_text_encoders, vram_budget_bytes, out_handle);
}

int32_t ad_ffi_destroy(int64_t handle) {
    return destroy_engine_impl(handle);
}

int32_t ad_ffi_get_model_config(int64_t handle, AdModelConfig* out_cfg) {
    auto eng = EngineRegistry::inst().get(handle);
    if (!eng || !out_cfg) return AD_ERR_INVALID_ARG;
    std::lock_guard<std::mutex> lk(eng->mu);
    if (eng->destroyed) return AD_ERR_INVALID_ARG;
    *out_cfg = eng->mc;
    return AD_OK;
}

int32_t ad_ffi_prepare_run(
    int64_t handle,
    const AdRunConfig* run_cfg,
    const AdScheduleTables* sched,
    const AdSlabPlan* plan) {
    auto eng = EngineRegistry::inst().get(handle);
    if (!eng) return AD_ERR_INVALID_ARG;
    return prepare_run_impl(eng.get(), run_cfg, sched, plan);
}

int32_t ad_ffi_encode_text(
    int64_t handle,
    int32_t batch_size,
    const int32_t* clip_ids,
    int32_t clip_len,
    const int32_t* t5_ids,
    int32_t t5_len) {
    auto eng = EngineRegistry::inst().get(handle);
    if (!eng) return AD_ERR_INVALID_ARG;
    return encode_text_impl(eng.get(), batch_size, clip_ids, clip_len, t5_ids, t5_len);
}

int32_t ad_ffi_load_cond_safetensors(int64_t handle, const char* path, uint32_t required_mask) {
    auto eng = EngineRegistry::inst().get(handle);
    if (!eng) return AD_ERR_INVALID_ARG;
    return load_cond_safetensors_impl(eng.get(), path, required_mask);
}

int32_t ad_ffi_set_latents_host(int64_t handle, const float* z0_f32, int64_t num_elems) {
    auto eng = EngineRegistry::inst().get(handle);
    if (!eng) return AD_ERR_INVALID_ARG;
    return set_latents_host_impl(eng.get(), z0_f32, num_elems);
}

int32_t ad_ffi_set_class_ids(int64_t handle, const int32_t* class_ids, int32_t batch_size) {
    auto eng = EngineRegistry::inst().get(handle);
    if (!eng) return AD_ERR_INVALID_ARG;
    return set_class_ids_impl(eng.get(), class_ids, batch_size);
}

int32_t ad_ffi_set_step_state(
    int64_t handle,
    int32_t step_idx,
    const float* x_t_f32,
    int64_t x_elems,
    const float* prev_x0_f32,
    int64_t prev_elems) {
    auto eng = EngineRegistry::inst().get(handle);
    if (!eng) return AD_ERR_INVALID_ARG;
    return set_step_state_impl(eng.get(), step_idx, x_t_f32, x_elems, prev_x0_f32, prev_elems);
}

int32_t ad_ffi_run_e2e(int64_t handle) {
    auto eng = EngineRegistry::inst().get(handle);
    if (!eng) return AD_ERR_INVALID_ARG;
    std::lock_guard<std::mutex> lk(eng->mu);
    int32_t st = check_ready_locked(eng.get());
    if (st != AD_OK) return st;
    if (!eng->has_z0) { eng->set_last_error("z0 latent not loaded"); return AD_ERR_STATE; }
    if (eng->mc.arch == AD_ARCH_FLUX && !eng->has_flux_cond) {
        eng->set_last_error("FLUX text conditioning not loaded");
        return AD_ERR_STATE;
    }
    if (eng->mc.arch == AD_ARCH_DIT && !eng->has_dit_class) {
        eng->set_last_error("DiT class IDs not set");
        return AD_ERR_STATE;
    }

    /* Pre-write invalidation of writable output slots (§2.4) */
    eng->set_slot_valid(AD_SLOT_LAT_F32, false);
    eng->invalidate_output_slots();
    eng->invalidate_dpm_history();

    const int32_t is_flux = (eng->mc.arch == AD_ARCH_FLUX);
    const int64_t lat_elems = is_flux
        ? static_cast<int64_t>(eng->rc.batch_size) * 16 * (eng->rc.height / 8) * (eng->rc.width / 8)
        : static_cast<int64_t>(eng->rc.batch_size) * 4 * 32 * 32;

    cudaError_t ce = cudaEventRecord(eng->t_start, eng->stream);
    if (ce == cudaSuccess) {
        if (eng->rc.use_cuda_graph && eng->g_e2e_exec) {
            ce = cudaGraphLaunch(eng->g_e2e_exec, eng->stream);
        } else if (eng->rc.use_cuda_graph && eng->g_step_exec && eng->g_vae_exec) {
            /* Zero-alloc looped CUDA Graph replay for N > 64 (Tier 2 + Tier 3) */
            ad_step_init_e2e_kernel<<<static_cast<int>((lat_elems + 255) / 256), 256, 0, eng->stream>>>(
                eng->reg<float>(AD_REG_Z0), eng->reg<__nv_bfloat16>(AD_REG_LAT_BF16),
                eng->reg<float>(AD_REG_LAT_F32), eng->reg<float>(AD_REG_DPM_PREV_X0),
                eng->reg<int32_t>(AD_REG_STEP_IDX), lat_elems, eng->rc.state_dtype);
            for (int32_t s = 0; s < eng->rc.num_steps && ce == cudaSuccess; ++s) {
                ce = cudaGraphLaunch(eng->g_step_exec, eng->stream);
            }
            if (ce == cudaSuccess) ce = cudaGraphLaunch(eng->g_vae_exec, eng->stream);
        } else {
            ad_step_init_e2e_kernel<<<static_cast<int>((lat_elems + 255) / 256), 256, 0, eng->stream>>>(
                eng->reg<float>(AD_REG_Z0), eng->reg<__nv_bfloat16>(AD_REG_LAT_BF16),
                eng->reg<float>(AD_REG_LAT_F32), eng->reg<float>(AD_REG_DPM_PREV_X0),
                eng->reg<int32_t>(AD_REG_STEP_IDX), lat_elems, eng->rc.state_dtype);
            for (int32_t s = 0; s < eng->rc.num_steps && ce == cudaSuccess; ++s) {
                ce = is_flux
                    ? launch_flux_step(*eng, s, nullptr, 1, eng->stream, false)
                    : launch_dit_step(*eng, s, nullptr, 1, false, eng->stream, false);
            }
            if (ce == cudaSuccess) ce = launch_vae_decode(*eng, eng->stream, false);
        }
    }
    if (ce == cudaSuccess) ce = cudaEventRecord(eng->t_end, eng->stream);
    if (ce == cudaSuccess) ce = cudaEventSynchronize(eng->t_end);
    if (ce != cudaSuccess) {
        eng->classify_cuda_fault(ce);
        char err[256] {};
        set_err(err, sizeof(err), "ad_ffi_run_e2e CUDA failed: %s", cudaGetErrorString(ce));
        eng->set_last_error(err);
        return AD_ERR_CUDA;
    }
    float ms = 0.0f;
    cudaEventElapsedTime(&ms, eng->t_start, eng->t_end);
    eng->e2e_ms = static_cast<double>(ms);

    eng->set_slot_valid(AD_SLOT_LAT_F32, true);
    eng->set_slot_valid(AD_SLOT_RAW_MODEL_OUT, true);
    eng->set_slot_valid(AD_SLOT_VAE_F32, true);
    eng->set_slot_valid(AD_SLOT_RGB8, true);
    return AD_OK;
}

int32_t ad_ffi_run_step(int64_t handle, int32_t step_idx, int32_t apply_scheduler_update) {
    auto eng = EngineRegistry::inst().get(handle);
    if (!eng) return AD_ERR_INVALID_ARG;
    std::lock_guard<std::mutex> lk(eng->mu);
    int32_t st = check_ready_locked(eng.get());
    if (st != AD_OK) return st;
    if (step_idx < 0 || step_idx >= eng->rc.num_steps ||
        (apply_scheduler_update != 0 && apply_scheduler_update != 1)) {
        eng->set_last_error("invalid step_idx or apply_scheduler_update");
        return AD_ERR_INVALID_ARG;
    }
    if (!eng->is_slot_valid(AD_SLOT_LAT_F32)) {
        eng->set_last_error("LAT_F32 not valid before run_step");
        return AD_ERR_STATE;
    }
    if (eng->mc.arch == AD_ARCH_FLUX && !eng->has_flux_cond) {
        eng->set_last_error("FLUX text conditioning not loaded");
        return AD_ERR_STATE;
    }
    if (eng->mc.arch == AD_ARCH_DIT && !eng->has_dit_class) {
        eng->set_last_error("DiT class IDs not set");
        return AD_ERR_STATE;
    }
    if (eng->mc.arch == AD_ARCH_DIT && eng->sched.sched_kind == AD_SCHED_DPM2M &&
        apply_scheduler_update == 1 && eng->sched.step_order[step_idx] == 2 &&
        eng->dpm_history_valid_for_step != step_idx) {
        eng->set_last_error("DPM2M order-2 step requires valid prev_x0 for this exact step_idx");
        return AD_ERR_STATE;
    }

    /* Pre-write invalidation */
    eng->invalidate_output_slots();
    if (apply_scheduler_update) {
        eng->set_slot_valid(AD_SLOT_LAT_F32, false);
        eng->invalidate_dpm_history();
    }

    char err[256] {};
    int32_t dr = eng->drain_staging(err, sizeof(err));
    if (dr != AD_OK) { eng->set_last_error(err); return dr; }
    std::memcpy(eng->d_host_stage, &step_idx, sizeof(int32_t));

    cudaError_t ce = cudaMemcpyAsync(eng->reg_ptr(AD_REG_STEP_IDX), eng->d_host_stage,
                                     sizeof(int32_t), cudaMemcpyHostToDevice, eng->stream);
    if (ce == cudaSuccess) ce = cudaEventRecord(eng->t_start, eng->stream);
    if (ce == cudaSuccess) {
        /* ad_ffi_run_step runs eager with write_debug_eps=true for exact Stage 2 parity */
        ce = (eng->mc.arch == AD_ARCH_FLUX)
            ? launch_flux_step(*eng, step_idx, nullptr, apply_scheduler_update, eng->stream, false)
            : launch_dit_step(*eng, step_idx, nullptr, apply_scheduler_update, true, eng->stream, false);
    }
    if (ce == cudaSuccess) ce = cudaEventRecord(eng->t_end, eng->stream);
    if (ce == cudaSuccess) ce = cudaEventSynchronize(eng->t_end);
    if (ce != cudaSuccess) {
        eng->classify_cuda_fault(ce);
        set_err(err, sizeof(err), "ad_ffi_run_step CUDA failed: %s", cudaGetErrorString(ce));
        eng->set_last_error(err);
        return AD_ERR_CUDA;
    }
    float ms = 0.0f;
    cudaEventElapsedTime(&ms, eng->t_start, eng->t_end);
    eng->step_ms = static_cast<double>(ms);

    eng->set_slot_valid(AD_SLOT_RAW_MODEL_OUT, true);
    if (apply_scheduler_update) {
        eng->set_slot_valid(AD_SLOT_LAT_F32, true);
        eng->expected_step_idx = step_idx + 1;
        if (eng->mc.arch == AD_ARCH_DIT) {
            eng->set_slot_valid(AD_SLOT_CFG_EPS, true);
            if (eng->sched.sched_kind == AD_SCHED_DPM2M && step_idx < eng->rc.num_steps - 1) {
                eng->dpm_history_valid_for_step = step_idx + 1;
                eng->set_slot_valid(AD_SLOT_DPM_PREV_X0, true);
            }
        }
    }
    return AD_OK;
}

int32_t ad_ffi_run_vae(int64_t handle) {
    auto eng = EngineRegistry::inst().get(handle);
    if (!eng) return AD_ERR_INVALID_ARG;
    std::lock_guard<std::mutex> lk(eng->mu);
    int32_t st = check_ready_locked(eng.get());
    if (st != AD_OK) return st;
    if (!eng->is_slot_valid(AD_SLOT_LAT_F32)) { eng->set_last_error("LAT_F32 not valid"); return AD_ERR_STATE; }

    eng->set_slot_valid(AD_SLOT_VAE_F32, false);
    eng->set_slot_valid(AD_SLOT_RGB8, false);

    cudaError_t ce = cudaEventRecord(eng->t_start, eng->stream);
    if (ce == cudaSuccess) {
        if (eng->rc.use_cuda_graph && eng->g_vae_exec) {
            ce = cudaGraphLaunch(eng->g_vae_exec, eng->stream);
        } else {
            ce = launch_vae_decode(*eng, eng->stream, false);
        }
    }
    if (ce == cudaSuccess) ce = cudaEventRecord(eng->t_end, eng->stream);
    if (ce == cudaSuccess) ce = cudaEventSynchronize(eng->t_end);
    if (ce != cudaSuccess) {
        eng->classify_cuda_fault(ce);
        char err[256] {};
        set_err(err, sizeof(err), "ad_ffi_run_vae CUDA failed: %s", cudaGetErrorString(ce));
        eng->set_last_error(err);
        return AD_ERR_CUDA;
    }
    float ms = 0.0f;
    cudaEventElapsedTime(&ms, eng->t_start, eng->t_end);
    eng->vae_ms = static_cast<double>(ms);

    eng->set_slot_valid(AD_SLOT_VAE_F32, true);
    eng->set_slot_valid(AD_SLOT_RGB8, true);
    return AD_OK;
}

int32_t ad_ffi_copy_tensor_out(int64_t handle, int32_t slot_id, void* dst, int64_t dst_bytes) {
    auto eng = EngineRegistry::inst().get(handle);
    if (!eng) return AD_ERR_INVALID_ARG;
    return copy_tensor_out_impl(eng.get(), slot_id, dst, dst_bytes);
}

int32_t ad_ffi_get_stat_i64(int64_t handle, int32_t stat_id, int64_t* out_val) {
    auto eng = EngineRegistry::inst().get(handle);
    if (!eng || !out_val) return AD_ERR_INVALID_ARG;
    std::lock_guard<std::mutex> lk(eng->mu);
    if (eng->destroyed) return AD_ERR_INVALID_ARG;
    switch (stat_id) {
        case AD_STAT_WEIGHT_BYTES:           *out_val = eng->weight_slab_bytes; return AD_OK;
        case AD_STAT_WORK_SLAB_BYTES:        *out_val = eng->work_slab_bytes; return AD_OK;
        case AD_STAT_PEAK_DRIVER_VRAM_BYTES: *out_val = eng->weight_slab_bytes + eng->work_slab_bytes; return AD_OK;
        case AD_STAT_GRAPH_NODES:            *out_val = eng->g_e2e_exec ? eng->graph_e2e_nodes : (eng->graph_step_nodes + eng->graph_vae_nodes); return AD_OK;
        case AD_STAT_AUTOTUNE_SHAPES:        *out_val = eng->lt_cache.autotune_shapes; return AD_OK;
        default: return AD_ERR_INVALID_ARG;
    }
}

int32_t ad_ffi_get_stat_f64(int64_t handle, int32_t stat_id, double* out_val) {
    auto eng = EngineRegistry::inst().get(handle);
    if (!eng || !out_val) return AD_ERR_INVALID_ARG;
    std::lock_guard<std::mutex> lk(eng->mu);
    if (eng->destroyed) return AD_ERR_INVALID_ARG;
    switch (stat_id) {
        case AD_STAT_LOAD_MS:          *out_val = eng->load_ms; return AD_OK;
        case AD_STAT_PLAN_SELECT_MS:   *out_val = eng->plan_select_ms; return AD_OK;
        case AD_STAT_GRAPH_CAPTURE_MS: *out_val = eng->graph_capture_ms; return AD_OK;
        case AD_STAT_TEXT_ENCODE_MS:   *out_val = eng->text_encode_ms; return AD_OK;
        case AD_STAT_STEP_MS:          *out_val = eng->step_ms; return AD_OK;
        case AD_STAT_DENOISE_MS:       *out_val = eng->denoise_ms; return AD_OK;
        case AD_STAT_VAE_MS:           *out_val = eng->vae_ms; return AD_OK;
        case AD_STAT_E2E_MS:           *out_val = eng->e2e_ms; return AD_OK;
        default: return AD_ERR_INVALID_ARG;
    }
}

int32_t ad_ffi_last_error(int64_t handle, char* dst, int64_t dst_cap) {
    if (!dst || dst_cap <= 0) return AD_ERR_INVALID_ARG;
    if (handle == 0) {
        std::lock_guard<std::mutex> lk(EngineRegistry::inst().mu);
        std::snprintf(dst, static_cast<size_t>(dst_cap), "%s", EngineRegistry::inst().global_last_err.c_str());
        return AD_OK;
    }
    auto eng = EngineRegistry::inst().get(handle);
    if (!eng) return AD_ERR_INVALID_ARG;
    std::lock_guard<std::mutex> lk(eng->mu);
    std::snprintf(dst, static_cast<size_t>(dst_cap), "%s", eng->last_err.c_str());
    return AD_OK;
}

} /* extern "C" */
