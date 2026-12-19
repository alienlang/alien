#ifndef AD_C_API_EXEC_CUH
#define AD_C_API_EXEC_CUH

#include "ad_c_api_core.cuh"

#include <cmath>
#include <cstring>

namespace ad {

static inline int32_t check_ready_locked(AdEngine* eng) {
    if (eng->destroyed) return AD_ERR_INVALID_ARG;
    if (eng->state == EngineState::FAILED) {
        eng->set_last_error("engine is in terminal FAILED state");
        return AD_ERR_CUDA;
    }
    if (eng->state != EngineState::READY) {
        eng->set_last_error("engine not READY");
        return AD_ERR_STATE;
    }
    return AD_OK;
}

static inline int32_t set_class_ids_impl(AdEngine* eng, const int32_t* class_ids, int32_t batch_size) {
    char err[256] {};
    if (!eng || !class_ids) return AD_ERR_INVALID_ARG;
    std::lock_guard<std::mutex> lk(eng->mu);
    int32_t st = check_ready_locked(eng);
    if (st != AD_OK) return st;
    if (eng->mc.arch != AD_ARCH_DIT || batch_size != eng->rc.batch_size) {
        eng->set_last_error("invalid arch or batch_size for set_class_ids");
        return AD_ERR_INVALID_ARG;
    }
    std::vector<int32_t> cfg(static_cast<size_t>(2 * batch_size));
    for (int32_t i = 0; i < batch_size; ++i) {
        if (class_ids[i] < 0 || class_ids[i] >= eng->mc.num_classes) {
            set_err(err, sizeof(err), "class_ids[%d]=%d out of [0, %d)", i, class_ids[i], eng->mc.num_classes);
            eng->set_last_error(err);
            return AD_ERR_INVALID_ARG;
        }
        cfg[i] = class_ids[i];
        cfg[batch_size + i] = eng->mc.num_classes;
    }
    eng->has_dit_class = false;
    eng->invalidate_output_slots();
    eng->invalidate_dpm_history();
    cudaError_t ce = cudaMemcpyAsync(eng->reg_ptr(AD_REG_CLASS_IDS), cfg.data(),
                                     cfg.size() * sizeof(int32_t), cudaMemcpyHostToDevice, eng->stream);
    if (ce == cudaSuccess) ce = cudaStreamSynchronize(eng->stream);
    if (ce != cudaSuccess) {
        eng->classify_cuda_fault(ce);
        set_err(err, sizeof(err), "set_class_ids CUDA failed: %s", cudaGetErrorString(ce));
        eng->set_last_error(err);
        return AD_ERR_CUDA;
    }
    eng->has_dit_class = true;
    return AD_OK;
}

static inline int32_t set_latents_host_impl(AdEngine* eng, const float* z0_f32, int64_t num_elems) {
    char err[256] {};
    if (!eng || !z0_f32) return AD_ERR_INVALID_ARG;
    std::lock_guard<std::mutex> lk(eng->mu);
    int32_t st = check_ready_locked(eng);
    if (st != AD_OK) return st;
    const int64_t exp = (eng->mc.arch == AD_ARCH_FLUX)
        ? static_cast<int64_t>(eng->rc.batch_size) * 16 * (eng->rc.height / 8) * (eng->rc.width / 8)
        : static_cast<int64_t>(eng->rc.batch_size) * 4 * 32 * 32;
    if (num_elems != exp) {
        set_err(err, sizeof(err), "z0_f32 num_elems %lld != expected %lld",
                static_cast<long long>(num_elems), static_cast<long long>(exp));
        eng->set_last_error(err);
        return AD_ERR_INVALID_ARG;
    }
    eng->has_z0 = false;
    eng->set_slot_valid(AD_SLOT_LAT_F32, false);
    eng->invalidate_output_slots();
    eng->invalidate_dpm_history();
    cudaError_t ce = cudaMemcpyAsync(eng->reg_ptr(AD_REG_Z0), z0_f32,
                                     static_cast<size_t>(exp) * sizeof(float), cudaMemcpyHostToDevice, eng->stream);
    if (ce == cudaSuccess) {
        /* Eagerly initialize working d_lat_bf16 / d_lat_f32 so run_step(0) or run_vae() sees new z0 immediately */
        ad_step_init_e2e_kernel<<<static_cast<int>((exp + 255) / 256), 256, 0, eng->stream>>>(
            eng->reg<float>(AD_REG_Z0), eng->reg<__nv_bfloat16>(AD_REG_LAT_BF16),
            eng->reg<float>(AD_REG_LAT_F32), eng->reg<float>(AD_REG_DPM_PREV_X0),
            eng->reg<int32_t>(AD_REG_STEP_IDX), exp, eng->rc.state_dtype);
        ce = cudaStreamSynchronize(eng->stream);
    }
    if (ce != cudaSuccess) {
        eng->classify_cuda_fault(ce);
        set_err(err, sizeof(err), "set_latents_host CUDA failed: %s", cudaGetErrorString(ce));
        eng->set_last_error(err);
        return AD_ERR_CUDA;
    }
    eng->has_z0 = true;
    eng->expected_step_idx = 0;
    eng->set_slot_valid(AD_SLOT_LAT_F32, true);
    return AD_OK;
}

static inline int32_t set_step_state_impl(
    AdEngine* eng, int32_t step_idx,
    const float* x_t_f32, int64_t x_elems,
    const float* prev_x0_f32, int64_t prev_elems) {
    char err[256] {};
    if (!eng || !x_t_f32) return AD_ERR_INVALID_ARG;
    std::lock_guard<std::mutex> lk(eng->mu);
    int32_t st = check_ready_locked(eng);
    if (st != AD_OK) return st;
    if (step_idx < 0 || step_idx >= eng->rc.num_steps) {
        set_err(err, sizeof(err), "step_idx %d out of [0, %d)", step_idx, eng->rc.num_steps);
        eng->set_last_error(err);
        return AD_ERR_INVALID_ARG;
    }
    const int64_t exp = (eng->mc.arch == AD_ARCH_FLUX)
        ? static_cast<int64_t>(eng->rc.batch_size) * 16 * (eng->rc.height / 8) * (eng->rc.width / 8)
        : static_cast<int64_t>(eng->rc.batch_size) * 4 * 32 * 32;
    if (x_elems != exp) {
        set_err(err, sizeof(err), "x_t_f32 elems %lld != expected %lld",
                static_cast<long long>(x_elems), static_cast<long long>(exp));
        eng->set_last_error(err);
        return AD_ERR_INVALID_ARG;
    }
    if (prev_x0_f32 != nullptr) {
        if (eng->mc.arch != AD_ARCH_DIT || eng->sched.sched_kind != AD_SCHED_DPM2M) {
            eng->set_last_error("prev_x0_f32 is only valid for DiT DPM-Solver++ 2M");
            return AD_ERR_INVALID_ARG;
        }
        if (prev_elems != exp) {
            set_err(err, sizeof(err), "prev_x0_f32 elems %lld != expected %lld",
                    static_cast<long long>(prev_elems), static_cast<long long>(exp));
            eng->set_last_error(err);
            return AD_ERR_INVALID_ARG;
        }
    }
    eng->has_step_state = false;
    eng->set_slot_valid(AD_SLOT_LAT_F32, false);
    eng->invalidate_output_slots();
    eng->invalidate_dpm_history();

    cudaError_t ce = cudaMemcpyAsync(eng->reg_ptr(AD_REG_LAT_F32), x_t_f32,
                                     static_cast<size_t>(exp) * sizeof(float), cudaMemcpyHostToDevice, eng->stream);
    if (ce == cudaSuccess) {
        ad_f32_to_bf16_kernel<<<static_cast<int>((exp + 255) / 256), 256, 0, eng->stream>>>(
            eng->reg<float>(AD_REG_LAT_F32), eng->reg<__nv_bfloat16>(AD_REG_LAT_BF16), exp);
        if (eng->rc.state_dtype == AD_STATE_BF16) {
            ad_bf16_to_f32_kernel<<<static_cast<int>((exp + 255) / 256), 256, 0, eng->stream>>>(
                eng->reg<__nv_bfloat16>(AD_REG_LAT_BF16), eng->reg<float>(AD_REG_LAT_F32), exp);
        }
    }
    if (ce == cudaSuccess && prev_x0_f32 != nullptr) {
        ce = cudaMemcpyAsync(eng->reg_ptr(AD_REG_DPM_PREV_X0), prev_x0_f32,
                             static_cast<size_t>(exp) * sizeof(float), cudaMemcpyHostToDevice, eng->stream);
    }
    if (ce == cudaSuccess) ce = cudaStreamSynchronize(eng->stream);
    if (ce != cudaSuccess) {
        eng->classify_cuda_fault(ce);
        set_err(err, sizeof(err), "set_step_state CUDA failed: %s", cudaGetErrorString(ce));
        eng->set_last_error(err);
        return AD_ERR_CUDA;
    }
    eng->has_step_state = true;
    eng->expected_step_idx = step_idx;
    eng->set_slot_valid(AD_SLOT_LAT_F32, true);
    if (prev_x0_f32 != nullptr) {
        eng->dpm_history_valid_for_step = step_idx;
        eng->set_slot_valid(AD_SLOT_DPM_PREV_X0, true);
    }
    return AD_OK;
}

static inline int32_t encode_text_impl(
    AdEngine* eng, int32_t batch_size,
    const int32_t* clip_ids, int32_t clip_len,
    const int32_t* t5_ids, int32_t t5_len) {
    char err[256] {};
    if (!eng || !clip_ids || !t5_ids) return AD_ERR_INVALID_ARG;
    std::lock_guard<std::mutex> lk(eng->mu);
    int32_t st = check_ready_locked(eng);
    if (st != AD_OK) return st;
    if (eng->mc.arch != AD_ARCH_FLUX || !eng->text_loaded) {
        eng->set_last_error("text encoders not loaded");
        return AD_ERR_STATE;
    }
    if (batch_size != eng->rc.batch_size || clip_len != 77 || t5_len != eng->rc.txt_len) {
        eng->set_last_error("encode_text shape mismatch");
        return AD_ERR_INVALID_ARG;
    }
    for (int32_t i = 0; i < batch_size * clip_len; ++i) {
        if (clip_ids[i] < 0 || clip_ids[i] >= eng->mc.clip_vocab_size) {
            eng->set_last_error("clip token id out of range");
            return AD_ERR_INVALID_ARG;
        }
    }
    for (int32_t i = 0; i < batch_size * t5_len; ++i) {
        if (t5_ids[i] < 0 || t5_ids[i] >= eng->mc.t5_vocab_size) {
            eng->set_last_error("t5 token id out of range");
            return AD_ERR_INVALID_ARG;
        }
    }
    /* PHASE_TEXT shares overlay space with PHASE_VAE / PHASE_XFORM: invalidate all output slots! */
    eng->has_flux_cond = false;
    eng->set_slot_valid(AD_SLOT_PROMPT_EMBEDS, false);
    eng->set_slot_valid(AD_SLOT_POOLED_EMBEDS, false);
    eng->invalidate_output_slots();

    int32_t* d_tok = eng->reg<int32_t>(AD_REG_TXT_TOK_IDS);
    cudaError_t ce = cudaMemcpyAsync(d_tok, clip_ids, static_cast<size_t>(batch_size) * clip_len * sizeof(int32_t), cudaMemcpyHostToDevice, eng->stream);
    if (ce == cudaSuccess) {
        ce = cudaMemcpyAsync(d_tok + static_cast<int64_t>(batch_size) * 77, t5_ids,
                             static_cast<size_t>(batch_size) * t5_len * sizeof(int32_t), cudaMemcpyHostToDevice, eng->stream);
    }
    if (ce == cudaSuccess) ce = cudaEventRecord(eng->t_start, eng->stream);
    if (ce == cudaSuccess) ce = launch_text_encoders(*eng, clip_len, t5_len, eng->stream);
    if (ce == cudaSuccess) ce = cudaEventRecord(eng->t_end, eng->stream);
    if (ce == cudaSuccess) ce = cudaEventSynchronize(eng->t_end);
    if (ce != cudaSuccess) {
        eng->classify_cuda_fault(ce);
        set_err(err, sizeof(err), "encode_text CUDA failed: %s", cudaGetErrorString(ce));
        eng->set_last_error(err);
        return AD_ERR_CUDA;
    }
    float ms = 0.0f;
    cudaEventElapsedTime(&ms, eng->t_start, eng->t_end);
    eng->text_encode_ms = static_cast<double>(ms);
    eng->has_flux_cond = true;
    eng->set_slot_valid(AD_SLOT_PROMPT_EMBEDS, true);
    eng->set_slot_valid(AD_SLOT_POOLED_EMBEDS, true);
    return AD_OK;
}

static inline int32_t load_cond_safetensors_impl(AdEngine* eng, const char* path, uint32_t required_mask) {
    char err[512] {};
    if (!eng || !path) return AD_ERR_INVALID_ARG;
    std::lock_guard<std::mutex> lk(eng->mu);
    int32_t st = check_ready_locked(eng);
    if (st != AD_OK) return st;
    if (required_mask == 0 || (required_mask & ~7u) != 0) {
        eng->set_last_error("invalid required_mask");
        return AD_ERR_INVALID_ARG;
    }
    const bool want_z0   = (required_mask & AD_COND_BIT_Z0) != 0;
    const bool want_flux = (required_mask & AD_COND_BIT_FLUX_PAIR) != 0;
    const bool want_cls  = (required_mask & AD_COND_BIT_DIT_CLASS) != 0;
    if (want_flux && eng->mc.arch != AD_ARCH_FLUX) { eng->set_last_error("FLUX_PAIR invalid for DiT"); return AD_ERR_INVALID_ARG; }
    if (want_cls && eng->mc.arch != AD_ARCH_DIT)   { eng->set_last_error("DIT_CLASS invalid for FLUX"); return AD_ERR_INVALID_ARG; }

    SafetensorsFile sf;
    int32_t rc = open_safetensors_standalone(path, &sf, err, sizeof(err));
    if (rc != AD_OK) { eng->set_last_error(err); return rc; }

    const int32_t B = eng->rc.batch_size;
    std::vector<float> h_z0;
    std::vector<uint16_t> h_clip, h_t5;
    std::vector<int32_t> h_cls;

    if (want_z0) {
        auto it = sf.tensors.find("z0");
        if (it == sf.tensors.end()) { eng->set_last_error("missing 'z0'"); return AD_ERR_SAFETENSORS; }
        std::vector<uint64_t> exp = (eng->mc.arch == AD_ARCH_FLUX)
            ? std::vector<uint64_t>{static_cast<uint64_t>(B), 16, static_cast<uint64_t>(eng->rc.height / 8), static_cast<uint64_t>(eng->rc.width / 8)}
            : std::vector<uint64_t>{static_cast<uint64_t>(B), 4, 32, 32};
        if (it->second.dtype != StDtype::F32 || it->second.shape != exp) {
            eng->set_last_error("'z0' dtype/shape mismatch");
            return AD_ERR_SAFETENSORS;
        }
        uint64_t nb = it->second.data_end - it->second.data_begin;
        h_z0.resize(static_cast<size_t>(nb / 4));
        rc = read_tensor_bytes(sf, it->second, reinterpret_cast<uint8_t*>(h_z0.data()), err, sizeof(err));
        if (rc != AD_OK) { eng->set_last_error(err); return rc; }
    }
    if (want_flux) {
        auto ic = sf.tensors.find("pooled_prompt_embeds");
        if (ic == sf.tensors.end()) ic = sf.tensors.find("clip_pooled");
        auto it = sf.tensors.find("prompt_embeds");
        if (it == sf.tensors.end()) it = sf.tensors.find("t5_hidden");
        if (ic == sf.tensors.end() || it == sf.tensors.end()) {
            eng->set_last_error("missing FLUX prompt_embeds/pooled_prompt_embeds");
            return AD_ERR_SAFETENSORS;
        }
        auto read_bf = [&](const StTensorEntry& e, const std::vector<uint64_t>& exp, std::vector<uint16_t>* out) -> int32_t {
            if (e.shape != exp) { eng->set_last_error("FLUX cond shape mismatch"); return AD_ERR_SAFETENSORS; }
            uint64_t n = 1; for (auto d : exp) n *= d;
            out->resize(static_cast<size_t>(n));
            if (e.dtype == StDtype::BF16) return read_tensor_bytes(sf, e, reinterpret_cast<uint8_t*>(out->data()), err, sizeof(err));
            if (e.dtype == StDtype::F32) {
                std::vector<float> tmp(static_cast<size_t>(n));
                int32_t r = read_tensor_bytes(sf, e, reinterpret_cast<uint8_t*>(tmp.data()), err, sizeof(err));
                if (r != AD_OK) return r;
                for (size_t i = 0; i < tmp.size(); ++i) {
                    __nv_bfloat16 b = __float2bfloat16_rn(tmp[i]);
                    std::memcpy(&(*out)[i], &b, 2);
                }
                return AD_OK;
            }
            eng->set_last_error("unsupported FLUX cond dtype");
            return AD_ERR_SAFETENSORS;
        };
        rc = read_bf(ic->second, {static_cast<uint64_t>(B), 768}, &h_clip);
        if (rc != AD_OK) { eng->set_last_error(err); return rc; }
        rc = read_bf(it->second, {static_cast<uint64_t>(B), static_cast<uint64_t>(eng->rc.txt_len), 4096}, &h_t5);
        if (rc != AD_OK) { eng->set_last_error(err); return rc; }
    }
    if (want_cls) {
        auto it = sf.tensors.find("class_ids");
        if (it == sf.tensors.end() || it->second.dtype != StDtype::I32 ||
            it->second.shape != std::vector<uint64_t>{static_cast<uint64_t>(B)}) {
            eng->set_last_error("'class_ids' missing or dtype/shape mismatch");
            return AD_ERR_SAFETENSORS;
        }
        h_cls.resize(static_cast<size_t>(2 * B));
        rc = read_tensor_bytes(sf, it->second, reinterpret_cast<uint8_t*>(h_cls.data()), err, sizeof(err));
        if (rc != AD_OK) { eng->set_last_error(err); return rc; }
        for (int32_t i = 0; i < B; ++i) {
            if (h_cls[i] < 0 || h_cls[i] >= eng->mc.num_classes) {
                eng->set_last_error("class_id out of range");
                return AD_ERR_SAFETENSORS;
            }
            h_cls[B + i] = eng->mc.num_classes;
        }
    }

    /* Atomic device upload after all host checks succeeded */
    eng->invalidate_output_slots();
    eng->invalidate_dpm_history();
    if (want_z0)   { eng->has_z0 = false; eng->set_slot_valid(AD_SLOT_LAT_F32, false); }
    if (want_flux) { eng->has_flux_cond = false; eng->set_slot_valid(AD_SLOT_POOLED_EMBEDS, false); eng->set_slot_valid(AD_SLOT_PROMPT_EMBEDS, false); }
    if (want_cls)  { eng->has_dit_class = false; }

    cudaError_t ce = cudaSuccess;
    if (want_z0) {
        ce = cudaMemcpyAsync(eng->reg_ptr(AD_REG_Z0), h_z0.data(), h_z0.size() * 4, cudaMemcpyHostToDevice, eng->stream);
        if (ce == cudaSuccess) {
            int64_t exp = static_cast<int64_t>(h_z0.size());
            ad_step_init_e2e_kernel<<<static_cast<int>((exp + 255) / 256), 256, 0, eng->stream>>>(
                eng->reg<float>(AD_REG_Z0), eng->reg<__nv_bfloat16>(AD_REG_LAT_BF16),
                eng->reg<float>(AD_REG_LAT_F32), eng->reg<float>(AD_REG_DPM_PREV_X0),
                eng->reg<int32_t>(AD_REG_STEP_IDX), exp, eng->rc.state_dtype);
        }
    }
    if (ce == cudaSuccess && want_flux) {
        ce = cudaMemcpyAsync(eng->reg_ptr(AD_REG_POOLED_EMBEDS), h_clip.data(), h_clip.size() * 2, cudaMemcpyHostToDevice, eng->stream);
        if (ce == cudaSuccess) ce = cudaMemcpyAsync(eng->reg_ptr(AD_REG_PROMPT_EMBEDS), h_t5.data(), h_t5.size() * 2, cudaMemcpyHostToDevice, eng->stream);
    }
    if (ce == cudaSuccess && want_cls) {
        ce = cudaMemcpyAsync(eng->reg_ptr(AD_REG_CLASS_IDS), h_cls.data(), h_cls.size() * 4, cudaMemcpyHostToDevice, eng->stream);
    }
    if (ce == cudaSuccess) ce = cudaStreamSynchronize(eng->stream);
    if (ce != cudaSuccess) {
        eng->classify_cuda_fault(ce);
        set_err(err, sizeof(err), "load_cond_safetensors CUDA failed: %s", cudaGetErrorString(ce));
        eng->set_last_error(err);
        return AD_ERR_CUDA;
    }
    if (want_z0)   { eng->has_z0 = true; eng->expected_step_idx = 0; eng->set_slot_valid(AD_SLOT_LAT_F32, true); }
    if (want_flux) { eng->has_flux_cond = true; eng->set_slot_valid(AD_SLOT_POOLED_EMBEDS, true); eng->set_slot_valid(AD_SLOT_PROMPT_EMBEDS, true); }
    if (want_cls)  eng->has_dit_class = true;
    return AD_OK;
}

static inline int32_t copy_tensor_out_impl(AdEngine* eng, int32_t slot_id, void* dst, int64_t dst_bytes) {
    char err[256] {};
    if (!eng || !dst) return AD_ERR_INVALID_ARG;
    std::lock_guard<std::mutex> lk(eng->mu);
    int32_t st = check_ready_locked(eng);
    if (st != AD_OK) return st;
    if (slot_id < 0 || slot_id >= AD_SLOT_COUNT || !eng->is_slot_valid(static_cast<AdTensorSlotId>(slot_id))) {
        set_err(err, sizeof(err), "tensor slot %d not valid", slot_id);
        eng->set_last_error(err);
        return AD_ERR_STATE;
    }
    void* dev_ptr = nullptr;
    int64_t need = 0;
    int32_t is_bf16_to_f32 = 0;
    int32_t r = get_slot_info(*eng, slot_id, &dev_ptr, &need, &is_bf16_to_f32, err, sizeof(err));
    if (r != AD_OK) { eng->set_last_error(err); return r; }
    if (dst_bytes != need) {
        set_err(err, sizeof(err), "slot %d dst_bytes %lld != expected %lld",
                slot_id, static_cast<long long>(dst_bytes), static_cast<long long>(need));
        eng->set_last_error(err);
        return AD_ERR_INVALID_ARG;
    }
    r = eng->drain_staging(err, sizeof(err));
    if (r != AD_OK) { eng->set_last_error(err); return r; }

    size_t copy_bytes = is_bf16_to_f32 ? static_cast<size_t>(need / 2) : static_cast<size_t>(need);
    cudaError_t ce = cudaMemcpyAsync(eng->d_host_stage, dev_ptr, copy_bytes, cudaMemcpyDeviceToHost, eng->stream);
    if (ce != cudaSuccess) {
        set_err(err, sizeof(err), "D2H slot %d failed: %s", slot_id, cudaGetErrorString(ce));
        eng->set_last_error(err);
        return AD_ERR_CUDA;
    }
    r = eng->wait_stage_event(err, sizeof(err));
    if (r != AD_OK) { eng->set_last_error(err); return r; }

    if (is_bf16_to_f32) {
        const __nv_bfloat16* src_b = reinterpret_cast<const __nv_bfloat16*>(eng->d_host_stage);
        float* dst_f = reinterpret_cast<float*>(dst);
        int64_t elems = need / 4;
        for (int64_t i = 0; i < elems; ++i) dst_f[i] = __bfloat162float(src_b[i]);
    } else {
        std::memcpy(dst, eng->d_host_stage, copy_bytes);
    }
    return AD_OK;
}

} /* namespace ad */

#endif /* AD_C_API_EXEC_CUH */
