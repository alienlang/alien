#ifndef ALIEN_TRAIN_ENGINE_FFI_CUH
#define ALIEN_TRAIN_ENGINE_FFI_CUH

#include "alien_train_cuda.h"
#include "at_engine_step.cuh"

#include <mutex>
#include <condition_variable>
#include <vector>
#include <cstdlib>
#include <cstring>

namespace at_ffi {

static constexpr int MAX_HANDLES = 64;

struct HandleSlot {
    AtEngine *eng = nullptr;
    uint32_t gen = 1u;
    uint32_t refcount = 0u;
    uint32_t closing = 0u;
    uint32_t lease_committing = 0u;
    int64_t active_lease_token = 0;

    /* Dedicated window-sized host staging buffers (separate from PinnedIn[0..1]) */
    std::vector<int32_t> host_win_ids;
    std::vector<int32_t> host_win_targets;
    std::vector<float>   host_win_lp_old;
    std::vector<float>   host_win_adv;
    size_t window_tokens = 0;
};

static std::mutex g_reg_mu;
static std::condition_variable g_reg_cv;
static HandleSlot g_slots[MAX_HANDLES];
static int64_t g_next_lease_token = 1;

static inline int64_t encode_handle(int idx, uint32_t gen) {
    return (int64_t)(((uint64_t)gen << 16) | (uint64_t)(idx & 0xffff));
}

static inline bool decode_handle(int64_t h, int *out_idx, uint32_t *out_gen) {
    if (h <= 0) return false;
    uint64_t u = (uint64_t)h;
    int idx = (int)(u & 0xffffULL);
    uint32_t gen = (uint32_t)(u >> 16);
    if (idx < 0 || idx >= MAX_HANDLES || gen == 0u) return false;
    *out_idx = idx;
    *out_gen = gen;
    return true;
}

struct HandleGuard {
    HandleSlot *slot = nullptr;
    bool acquire(int64_t h) {
        int idx = 0; uint32_t gen = 0;
        if (!decode_handle(h, &idx, &gen)) return false;
        std::lock_guard<std::mutex> lk(g_reg_mu);
        HandleSlot &s = g_slots[idx];
        if (!s.eng || s.gen != gen || s.closing != 0u) return false;
        s.refcount++;
        slot = &s;
        return true;
    }
    ~HandleGuard() {
        if (slot) {
            std::lock_guard<std::mutex> lk(g_reg_mu);
            slot->refcount--;
            if (slot->refcount == 0u && slot->closing != 0u) {
                g_reg_cv.notify_all();
            }
        }
    }
};

static inline bool in_i32_nonneg(int64_t v) {
    return v >= 0 && v <= (int64_t)INT32_MAX;
}

static inline int32_t fill_preset_config(
    int64_t preset_id, int64_t mode, int64_t B, int64_t T, int64_t K,
    int64_t lora_r, int64_t ckpt_mode, int64_t use_graph, int64_t det, int64_t use_fp8,
    AtConfig *cfg
) {
    if (!in_i32_nonneg(preset_id) || !in_i32_nonneg(mode) || !in_i32_nonneg(B) ||
        !in_i32_nonneg(T) || !in_i32_nonneg(K) || !in_i32_nonneg(lora_r) ||
        !in_i32_nonneg(ckpt_mode) || !in_i32_nonneg(use_graph) || !in_i32_nonneg(det) ||
        !in_i32_nonneg(use_fp8)) {
        return AT_ERR_INVALID_ARG;
    }
    if (B < 1 || T < 1 || K < 1) return AT_ERR_INVALID_ARG;
    uint64_t M_u64 = 0, KM_u64 = 0;
    if (!at_mul_u64((uint64_t)B, (uint64_t)T, &M_u64) || M_u64 > (uint64_t)INT32_MAX) return AT_ERR_BOUNDS;
    if (!at_mul_u64(M_u64, (uint64_t)K, &KM_u64) || KM_u64 > (uint64_t)INT32_MAX) return AT_ERR_BOUNDS;

    std::memset(cfg, 0, sizeof(*cfg));
    cfg->abi_version = AT_ABI_VERSION;
    cfg->struct_size = (uint32_t)sizeof(AtConfig);
    cfg->mode = (int32_t)mode;
    cfg->device_id = 0;
    cfg->ignore_index = -100;
    cfg->batch_size = (int32_t)B;
    cfg->seq_len = (int32_t)T;
    cfg->grad_accum_steps = (int32_t)K;
    cfg->chunk_rows = (mode == AT_MODE_GRPO) ? 512 : 1024;
    if ((uint64_t)cfg->chunk_rows > M_u64) cfg->chunk_rows = (int32_t)M_u64;
    cfg->lora_rank = (int32_t)lora_r;
    cfg->lora_alpha = (lora_r > 0) ? (2.0f * (float)lora_r) : 0.0f;
    cfg->ckpt_mode = (int32_t)ckpt_mode;
    cfg->use_cuda_graph = (int32_t)use_graph;
    cfg->deterministic = (int32_t)det;
    cfg->use_fp8 = (int32_t)use_fp8;
    cfg->rope_scale_type = AT_ROPE_LLAMA3_SMOOTH;
    cfg->rope_orig_max_pos = 8192;
    cfg->rms_eps = 1e-5f;
    cfg->rope_theta = 500000.0f;
    cfg->rope_factor = 8.0f;
    cfg->rope_low_freq_fac = 1.0f;
    cfg->rope_high_freq_fac = 4.0f;
    cfg->z_loss_coef = 0.0f;
    cfg->grpo_clip_eps = 0.2f;
    cfg->grpo_beta_kl = 0.04f;
    cfg->weight_decay = 0.1f;
    cfg->adam_beta1 = 0.9f;
    cfg->adam_beta2 = 0.95f;
    cfg->adam_eps = 1e-8f;
    cfg->max_grad_norm = 1.0f;
    cfg->vram_budget_bytes = 0ULL;

    if (mode == AT_MODE_GRPO) {
        int32_t G = (B >= 8 && (B % 8) == 0) ? 8 : ((B >= 4 && (B % 4) == 0) ? 4 : 2);
        cfg->grpo_group_size = G;
        cfg->grpo_prompts = (int32_t)(B / G);
    }

    switch (preset_id) {
        case AT_PRESET_TINY_TEST:
            cfg->num_layers = 2; cfg->hidden_size = 128; cfg->intermediate_size = 256;
            cfg->num_heads = 2; cfg->num_kv_heads = 2; cfg->head_dim = 64;
            cfg->vocab_size = 1024; cfg->tie_word_embeddings = 1; cfg->has_qk_norm = 0;
            cfg->rope_scale_type = AT_ROPE_NEOX;
            break;
        case AT_PRESET_W1_1B:
            cfg->num_layers = 16; cfg->hidden_size = 2048; cfg->intermediate_size = 8192;
            cfg->num_heads = 32; cfg->num_kv_heads = 8; cfg->head_dim = 64;
            cfg->vocab_size = 128256; cfg->tie_word_embeddings = 1; cfg->has_qk_norm = 0;
            cfg->rope_scale_type = AT_ROPE_LLAMA3_SMOOTH;
            cfg->rope_factor = 32.0f;
            break;
        case AT_PRESET_W2_3B:
            cfg->num_layers = 28; cfg->hidden_size = 3072; cfg->intermediate_size = 8192;
            cfg->num_heads = 24; cfg->num_kv_heads = 8; cfg->head_dim = 128;
            cfg->vocab_size = 128256; cfg->tie_word_embeddings = 1; cfg->has_qk_norm = 0;
            cfg->rope_scale_type = AT_ROPE_LLAMA3_SMOOTH;
            cfg->rope_factor = 32.0f;
            break;
        case AT_PRESET_W3_8B:
            cfg->num_layers = 32; cfg->hidden_size = 4096; cfg->intermediate_size = 14336;
            cfg->num_heads = 32; cfg->num_kv_heads = 8; cfg->head_dim = 128;
            cfg->vocab_size = 128256; cfg->tie_word_embeddings = 0; cfg->has_qk_norm = 0;
            cfg->rope_scale_type = AT_ROPE_LLAMA3_SMOOTH;
            cfg->rope_factor = 8.0f;
            break;
        default:
            return AT_ERR_INVALID_ARG;
    }
    return AT_OK;
}

} /* namespace at_ffi */

extern "C" {

int64_t at_ffi_create_preset_fp8(
    int64_t preset_id, int64_t mode, int64_t B, int64_t T, int64_t K,
    int64_t lora_r, int64_t ckpt_mode, int64_t use_graph, int64_t det, int64_t use_fp8
) {
    AtConfig cfg;
    int32_t rc = at_ffi::fill_preset_config(preset_id, mode, B, T, K, lora_r, ckpt_mode, use_graph, det, use_fp8, &cfg);
    if (rc != AT_OK) return (int64_t)rc;

    AtArenaPlan plan;
    rc = at_compute_plan(&cfg, &plan);
    if (rc != AT_OK) return (int64_t)rc;

    AtEngine *eng = nullptr;
    rc = at_engine_create(&cfg, &plan, &eng);
    if (rc != AT_OK) return (int64_t)rc;

    size_t win_toks = (size_t)cfg.grad_accum_steps * (size_t)cfg.batch_size * (size_t)cfg.seq_len;
    std::vector<int32_t> tmp_ids;
    std::vector<int32_t> tmp_tgts;
    std::vector<float> tmp_lpo;
    std::vector<float> tmp_adv;
    try {
        tmp_ids.assign(win_toks, 0);
        tmp_tgts.assign(win_toks, 0);
        if (cfg.mode == AT_MODE_GRPO) {
            tmp_lpo.assign(win_toks, -6.0f);
            tmp_adv.assign(win_toks, 0.0f);
        }
    } catch (const std::bad_alloc &) {
        at_engine_destroy(eng);
        return (int64_t)AT_ERR_OOM_HOST;
    }

    std::lock_guard<std::mutex> lk(at_ffi::g_reg_mu);
    for (int i = 0; i < at_ffi::MAX_HANDLES; ++i) {
        at_ffi::HandleSlot &s = at_ffi::g_slots[i];
        if (!s.eng && s.refcount == 0u && s.closing == 0u) {
            s.host_win_ids = std::move(tmp_ids);
            s.host_win_targets = std::move(tmp_tgts);
            s.host_win_lp_old = std::move(tmp_lpo);
            s.host_win_adv = std::move(tmp_adv);
            s.window_tokens = win_toks;
            s.active_lease_token = 0;
            s.lease_committing = 0u;
            s.eng = eng;
            return at_ffi::encode_handle(i, s.gen);
        }
    }
    at_engine_destroy(eng);
    return (int64_t)AT_ERR_HANDLE;
}

int64_t at_ffi_create_preset(
    int64_t preset_id, int64_t mode, int64_t B, int64_t T, int64_t K,
    int64_t lora_r, int64_t ckpt_mode, int64_t use_graph, int64_t det
) {
    return at_ffi_create_preset_fp8(preset_id, mode, B, T, K, lora_r, ckpt_mode, use_graph, det, 0);
}

int64_t at_ffi_destroy(int64_t h) {
    int idx = 0; uint32_t gen = 0;
    if (!at_ffi::decode_handle(h, &idx, &gen)) return (int64_t)AT_ERR_HANDLE;

    AtEngine *eng_to_free = nullptr;
    {
        std::unique_lock<std::mutex> lk(at_ffi::g_reg_mu);
        at_ffi::HandleSlot &s = at_ffi::g_slots[idx];
        if (!s.eng || s.gen != gen || s.closing != 0u) return (int64_t)AT_ERR_HANDLE;
        if (s.active_lease_token != 0 || s.lease_committing != 0u) return (int64_t)AT_ERR_BUSY;
        s.closing = 1u;
        at_ffi::g_reg_cv.wait(lk, [&]() { return s.refcount == 0u; });
        eng_to_free = s.eng;
        s.eng = nullptr;
        s.host_win_ids.clear();
        s.host_win_targets.clear();
        s.host_win_lp_old.clear();
        s.host_win_adv.clear();
        s.window_tokens = 0;
        s.lease_committing = 0u;
        s.gen++;
        if (s.gen == 0u) s.gen = 1u;
        s.closing = 0u;
    }
    return (int64_t)at_engine_destroy(eng_to_free);
}

int64_t at_ffi_window_acquire(int64_t h) {
    int idx = 0; uint32_t gen = 0;
    if (!at_ffi::decode_handle(h, &idx, &gen)) return (int64_t)AT_ERR_HANDLE;
    std::lock_guard<std::mutex> lk(at_ffi::g_reg_mu);
    at_ffi::HandleSlot &s = at_ffi::g_slots[idx];
    if (!s.eng || s.gen != gen || s.closing != 0u) return (int64_t)AT_ERR_HANDLE;
    if (s.active_lease_token != 0 || s.lease_committing != 0u ||
        s.eng->poisoned.load() || s.eng->pending_probe_window.load() || s.eng->busy.load() != 0) {
        return (int64_t)AT_ERR_INVALID_ARG;
    }
    int64_t tok = at_ffi::g_next_lease_token++;
    if (tok <= 0) { at_ffi::g_next_lease_token = 2; tok = 1; }
    s.active_lease_token = tok;
    return tok;
}

int64_t at_ffi_window_abort(int64_t h, int64_t lease_token) {
    int idx = 0; uint32_t gen = 0;
    if (!at_ffi::decode_handle(h, &idx, &gen) || lease_token <= 0) return (int64_t)AT_ERR_INVALID_ARG;
    std::lock_guard<std::mutex> lk(at_ffi::g_reg_mu);
    at_ffi::HandleSlot &s = at_ffi::g_slots[idx];
    if (!s.eng || s.gen != gen || s.closing != 0u) return (int64_t)AT_ERR_HANDLE;
    if (s.active_lease_token != lease_token || s.lease_committing != 0u) return (int64_t)AT_ERR_INVALID_ARG;
    s.active_lease_token = 0;
    return AT_OK;
}

void *at_ffi_window_buf_ptr(int64_t h, int64_t lease_token, int64_t field_id) {
    int idx = 0; uint32_t gen = 0;
    if (!at_ffi::decode_handle(h, &idx, &gen) || lease_token <= 0) return nullptr;
    std::lock_guard<std::mutex> lk(at_ffi::g_reg_mu);
    at_ffi::HandleSlot &s = at_ffi::g_slots[idx];
    if (!s.eng || s.gen != gen || s.closing != 0u ||
        s.active_lease_token != lease_token || s.lease_committing != 0u) return nullptr;
    switch (field_id) {
        case AT_FFI_BUF_INPUT_IDS:  return s.host_win_ids.data();
        case AT_FFI_BUF_TARGETS:    return s.host_win_targets.data();
        case AT_FFI_BUF_LP_OLD:     return s.host_win_lp_old.empty() ? nullptr : s.host_win_lp_old.data();
        case AT_FFI_BUF_ADVANTAGES: return s.host_win_adv.empty() ? nullptr : s.host_win_adv.data();
        default:                    return nullptr;
    }
}

int64_t at_ffi_window_buf_cap(int64_t h, int64_t field_id) {
    at_ffi::HandleGuard g;
    if (!g.acquire(h)) return (int64_t)AT_ERR_HANDLE;
    switch (field_id) {
        case AT_FFI_BUF_INPUT_IDS:  return (int64_t)(g.slot->host_win_ids.size() * sizeof(int32_t));
        case AT_FFI_BUF_TARGETS:    return (int64_t)(g.slot->host_win_targets.size() * sizeof(int32_t));
        case AT_FFI_BUF_LP_OLD:     return (int64_t)(g.slot->host_win_lp_old.size() * sizeof(float));
        case AT_FFI_BUF_ADVANTAGES: return (int64_t)(g.slot->host_win_adv.size() * sizeof(float));
        default:                    return (int64_t)AT_ERR_INVALID_ARG;
    }
}

int64_t at_ffi_commit_window(
    int64_t h, int64_t lease_token, int64_t num_tokens, double lr, int64_t sync_after
) {
    at_ffi::HandleGuard g;
    if (!g.acquire(h)) return (int64_t)AT_ERR_HANDLE;
    {
        std::lock_guard<std::mutex> lk(at_ffi::g_reg_mu);
        if (lease_token <= 0 || g.slot->active_lease_token != lease_token || g.slot->lease_committing != 0u) {
            return (int64_t)AT_ERR_INVALID_ARG;
        }
        g.slot->lease_committing = 1u;
    }

    int32_t rc = AT_ERR_INVALID_ARG;
    if (num_tokens >= 0 && (size_t)num_tokens == g.slot->window_tokens) {
        AtStepMetrics met{};
        AtEngine *eng = g.slot->eng;
        if (eng->cfg.mode == AT_MODE_PRETRAIN) {
            rc = at_engine_step_pretrain(
                eng, g.slot->host_win_ids.data(), g.slot->host_win_targets.data(),
                (size_t)num_tokens, (float)lr, (int32_t)sync_after, &met);
        } else if (eng->cfg.mode == AT_MODE_LORA_SFT) {
            rc = at_engine_step_lora_sft(
                eng, g.slot->host_win_ids.data(), g.slot->host_win_targets.data(),
                (size_t)num_tokens, (float)lr, (int32_t)sync_after, &met);
        } else {
            rc = at_engine_step_grpo(
                eng, g.slot->host_win_ids.data(), g.slot->host_win_targets.data(),
                g.slot->host_win_lp_old.data(), g.slot->host_win_adv.data(),
                (size_t)num_tokens, (float)lr, (int32_t)sync_after, &met);
        }
    }

    {
        std::lock_guard<std::mutex> lk(at_ffi::g_reg_mu);
        g.slot->lease_committing = 0u;
        if (g.slot->active_lease_token == lease_token) g.slot->active_lease_token = 0;
    }
    return (int64_t)rc;
}

int64_t at_ffi_init_weights(int64_t h, int64_t seed) {
    at_ffi::HandleGuard g;
    if (!g.acquire(h)) return (int64_t)AT_ERR_HANDLE;
    return (int64_t)at_engine_init_weights(g.slot->eng, (uint64_t)seed);
}

int64_t at_ffi_step_synthetic(int64_t h, int64_t step_idx, double lr, int64_t sync_after) {
    int64_t tok = at_ffi_window_acquire(h);
    if (tok <= 0) return tok;

    {
        at_ffi::HandleGuard g;
        if (!g.acquire(h)) {
            at_ffi_window_abort(h, tok);
            return (int64_t)AT_ERR_HANDLE;
        }
        const int V = g.slot->eng->cfg.vocab_size;
        const size_t N = g.slot->window_tokens;
        uint64_t st = (uint64_t)step_idx * 6364136223846793005ULL + 1442695040888963407ULL;
        for (size_t i = 0; i < N; ++i) {
            st = st * 6364136223846793005ULL + 1442695040888963407ULL;
            int32_t id = (int32_t)((st >> 33) % (uint64_t)V);
            st = st * 6364136223846793005ULL + 1442695040888963407ULL;
            int32_t tg = (int32_t)((st >> 33) % (uint64_t)V);
            g.slot->host_win_ids[i] = id;
            g.slot->host_win_targets[i] = tg;
            if (g.slot->eng->cfg.mode == AT_MODE_GRPO) {
                g.slot->host_win_lp_old[i] = -11.7f;
                g.slot->host_win_adv[i] = ((i & 1u) == 0u) ? 0.5f : -0.5f;
            }
        }
    }
    return at_ffi_commit_window(h, tok, (int64_t)(at_ffi_window_buf_cap(h, AT_FFI_BUF_INPUT_IDS) / (int64_t)sizeof(int32_t)), lr, sync_after);
}

int64_t at_ffi_sync(int64_t h) {
    at_ffi::HandleGuard g;
    if (!g.acquire(h)) return (int64_t)AT_ERR_HANDLE;
    return (int64_t)at_engine_sync(g.slot->eng);
}

double at_ffi_last_metric(int64_t h, int64_t field_id) {
    at_ffi::HandleGuard g;
    if (!g.acquire(h)) return 0.0;
    AtStepMetrics m{};
    if (at_engine_get_last_metrics(g.slot->eng, &m) != AT_OK) return 0.0;
    switch (field_id) {
        case AT_FFI_METRIC_LOSS:         return m.loss;
        case AT_FFI_METRIC_Z_LOSS:       return m.z_loss;
        case AT_FFI_METRIC_KL_MEAN:      return m.kl_mean;
        case AT_FFI_METRIC_CLIP_FRAC:    return m.clip_frac;
        case AT_FFI_METRIC_GRAD_NORM:    return m.grad_norm;
        case AT_FFI_METRIC_STEP_WALL_MS: return m.step_wall_ms;
        case AT_FFI_METRIC_GPU_EVENT_MS: return m.gpu_event_ms;
        case AT_FFI_METRIC_HOST_SUB_US:  return m.host_submit_us;
        case AT_FFI_METRIC_WINDOW_ID:    return (double)m.window_id;
        case AT_FFI_METRIC_OPTIM_STEP:   return (double)m.optim_step;
        case AT_FFI_METRIC_VALID_TOKENS: return (double)m.valid_tokens;
        case AT_FFI_METRIC_NONFINITE:    return (double)m.found_nonfinite;
        case AT_FFI_METRIC_SKIPPED:      return (double)m.step_skipped;
        case AT_FFI_METRIC_VALID:        return (double)m.metrics_valid;
        default:                         return 0.0;
    }
}

int64_t at_ffi_vram_stat(int64_t h, int64_t field_id) {
    at_ffi::HandleGuard g;
    if (!g.acquire(h)) return (int64_t)AT_ERR_HANDLE;
    AtVramStats v{};
    if (at_engine_get_vram_stats(g.slot->eng, &v) != AT_OK) return (int64_t)AT_ERR_INVALID_ARG;
    switch (field_id) {
        case AT_FFI_VRAM_STATIC_SLAB:     return (int64_t)v.static_slab_bytes;
        case AT_FFI_VRAM_CUBLASLT_WS:     return (int64_t)v.cublaslt_workspace_bytes;
        case AT_FFI_VRAM_PINNED_HOST:     return (int64_t)v.pinned_host_bytes;
        case AT_FFI_VRAM_DEV_TOTAL:       return (int64_t)v.device_total_bytes;
        case AT_FFI_VRAM_DEV_FREE_BEFORE: return (int64_t)v.device_free_before_create;
        case AT_FFI_VRAM_DEV_FREE_AFTER:  return (int64_t)v.device_free_after_create;
        case AT_FFI_VRAM_DRIVER_DELTA:    return (int64_t)v.driver_delta_bytes;
        default:                          return (int64_t)AT_ERR_INVALID_ARG;
    }
}

} /* extern "C" */

#endif /* ALIEN_TRAIN_ENGINE_FFI_CUH */
