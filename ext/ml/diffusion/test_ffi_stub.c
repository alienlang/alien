/* ext/ml/diffusion/test_ffi_stub.c -- Instrumented host C-ABI stub for Pure-Alien FFI & CLI tests.
 * Replaces -Wl,--unresolved-symbols=ignore-all so symbol typos fail at link time and
 * Alien-side FFI guards are tested against deterministic sentinel status codes and read lengths. */
#include "alien_diffusion_cuda.h"
#include <stdio.h>
#include <string.h>

static char g_last_err[256] = "stub uninitialized";

static void set_stub_err(const char* msg) {
    snprintf(g_last_err, sizeof(g_last_err), "%s", msg ? msg : "");
}

int32_t ad_ffi_create(
    const char* model_dir,
    int32_t arch,
    int32_t quant_mode,
    int32_t load_text_encoders,
    int64_t vram_budget_bytes,
    int64_t* out_handle) {
    (void)arch;
    (void)quant_mode;
    (void)load_text_encoders;
    (void)vram_budget_bytes;
    if (model_dir && strcmp(model_dir, "@stub-mc-fail") == 0) {
        if (out_handle) *out_handle = 1;
        set_stub_err("stub create ok");
        return AD_OK;
    }
    if (out_handle) *out_handle = 0;
    set_stub_err("stub create rejected");
    return AD_ERR_UNSUPPORTED;
}

int32_t ad_ffi_destroy(int64_t handle) {
    (void)handle;
    return AD_OK;
}

int32_t ad_ffi_get_model_config(int64_t handle, AdModelConfig* out_cfg) {
    (void)handle;
    if (out_cfg) memset(out_cfg, 0, sizeof(*out_cfg));
    set_stub_err("stub get_model_config failed");
    return AD_ERR_SAFETENSORS;
}

int32_t ad_ffi_prepare_run(
    int64_t handle,
    const AdRunConfig* run_cfg,
    const AdScheduleTables* sched,
    const AdSlabPlan* plan) {
    (void)handle;
    (void)run_cfg;
    (void)sched;
    (void)plan;
    set_stub_err("stub prepare_run sentinel");
    return -9;
}

int32_t ad_ffi_encode_text(
    int64_t handle,
    int32_t batch_size,
    const int32_t* clip_ids,
    int32_t clip_len,
    const int32_t* t5_ids,
    int32_t t5_len) {
    (void)handle; (void)batch_size; (void)clip_ids; (void)clip_len; (void)t5_ids; (void)t5_len;
    return AD_ERR_UNSUPPORTED;
}

int32_t ad_ffi_load_cond_safetensors(int64_t handle, const char* path, uint32_t required_mask) {
    (void)handle; (void)path; (void)required_mask;
    return AD_ERR_UNSUPPORTED;
}

int32_t ad_ffi_set_latents_host(int64_t handle, const float* z0_f32, int64_t num_elems) {
    (void)handle; (void)z0_f32; (void)num_elems;
    return AD_ERR_UNSUPPORTED;
}

int32_t ad_ffi_set_class_ids(int64_t handle, const int32_t* class_ids, int32_t batch_size) {
    (void)handle; (void)class_ids; (void)batch_size;
    return AD_ERR_UNSUPPORTED;
}

int32_t ad_ffi_run_e2e(int64_t handle) {
    (void)handle;
    return AD_ERR_UNSUPPORTED;
}

int32_t ad_ffi_run_step(int64_t handle, int32_t step_idx, int32_t apply_scheduler_update) {
    (void)handle; (void)step_idx; (void)apply_scheduler_update;
    return AD_ERR_UNSUPPORTED;
}

int32_t ad_ffi_run_vae(int64_t handle) {
    (void)handle;
    return AD_ERR_UNSUPPORTED;
}

int32_t ad_ffi_copy_tensor_out(int64_t handle, int32_t slot_id, void* dst, int64_t dst_bytes) {
    (void)handle; (void)slot_id; (void)dst; (void)dst_bytes;
    return AD_ERR_UNSUPPORTED;
}

int32_t ad_ffi_get_stat_i64(int64_t handle, int32_t stat_id, int64_t* out_val) {
    (void)handle; (void)stat_id;
    if (out_val) *out_val = 0;
    return AD_OK;
}

int32_t ad_ffi_get_stat_f64(int64_t handle, int32_t stat_id, double* out_val) {
    (void)handle; (void)stat_id;
    if (out_val) *out_val = 0.0;
    return AD_OK;
}

int32_t ad_ffi_last_error(int64_t handle, char* dst, int64_t dst_cap) {
    (void)handle;
    if (!dst || dst_cap <= 0) return AD_ERR_INVALID_ARG;
    snprintf(dst, (size_t)dst_cap, "%s", g_last_err);
    return AD_OK;
}

int32_t ad_ffi_read_model_file(
    const char* model_dir,
    const char* subdir,
    const char* leaf,
    int64_t max_bytes,
    uint8_t* dst,
    int64_t dst_cap,
    int64_t* out_len) {
    (void)model_dir;
    if (!out_len || !dst || dst_cap < 0) return AD_ERR_INVALID_ARG;
    if (subdir && strcmp(subdir, "stub") == 0 && leaf) {
        if (strcmp(leaf, "ok") == 0) {
            const char msg[] = "hello";
            int64_t n = (dst_cap >= 5) ? 5 : dst_cap;
            memcpy(dst, msg, (size_t)n);
            *out_len = n;
            return AD_OK;
        }
        if (strcmp(leaf, "exact") == 0) {
            int64_t n = (max_bytes < dst_cap) ? max_bytes : dst_cap;
            memset(dst, 'X', (size_t)n);
            *out_len = n;
            return AD_OK;
        }
        if (strcmp(leaf, "zero") == 0) {
            *out_len = 0;
            return AD_OK;
        }
        if (strcmp(leaf, "over") == 0) {
            memset(dst, 'A', (size_t)dst_cap);
            *out_len = dst_cap + 50;
            return AD_OK;
        }
        if (strcmp(leaf, "neg") == 0) {
            *out_len = -1;
            return AD_OK;
        }
        if (strcmp(leaf, "err") == 0) {
            *out_len = 0;
            return AD_ERR_CUDA;
        }
    }
    *out_len = 0;
    return AD_ERR_IO;
}
