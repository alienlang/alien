#ifndef ALIEN_TRAIN_ENGINE_STEP_CUH
#define ALIEN_TRAIN_ENGINE_STEP_CUH

#include "alien_train_cuda.h"
#include "at_arena_manifest.h"
#include "at_flash_attn.cuh"
#include "at_kernels.cuh"
#include "at_fp8.cuh"
#include "at_engine_gemm.cuh"

#include <atomic>
#include <mutex>
#include <vector>
#include <cmath>
#include <cstring>

struct AtTensorEntry {
    uint64_t padded_elem_off;
    uint64_t numel;
};

struct AtEngine {
    AtConfig cfg;
    AtArenaPlan plan;
    AtModelOffsets mo;
    AtPersistLayout pl;
    AtCkptLayerLayout cl;
    AtInputSlotLayout il;

    uint8_t *slab = nullptr;
    at_gemm::LtRunner lt;

    cudaStream_t s_h2d = nullptr;
    cudaStream_t s_compute = nullptr;
    cudaEvent_t ev_h2d_done[2] = {nullptr, nullptr};
    cudaEvent_t ev_slot_free[2] = {nullptr, nullptr};
    cudaEvent_t ev_optim_done[2] = {nullptr, nullptr};
    cudaEvent_t ev_step_start = nullptr;
    cudaEvent_t ev_step_end = nullptr;

    uint8_t *pinned_in[2] = {nullptr, nullptr};
    at_kern::AtDeviceOutputSlot *pinned_out[2] = {nullptr, nullptr};
    at_kern::AtOptimScalars *pinned_opt_sc[2] = {nullptr, nullptr};

    cudaGraphExec_t g_step[2] = {nullptr, nullptr};
    cudaGraphExec_t g_micro_first[2] = {nullptr, nullptr};
    cudaGraphExec_t g_micro_next[2] = {nullptr, nullptr};
    cudaGraphExec_t g_optim[2] = {nullptr, nullptr};
    int graphs_captured = 0;

    int sm_arch = 80;
    int sm_count = 108;
    int use_sm90_fa3 = 0;

    std::atomic<int> poisoned{0};
    std::atomic<int> pending_probe_window{0};
    int probe_slot = 0;
    uint64_t probe_valid_tokens = 0;
    uint64_t window_counter = 0;
    std::atomic<int> busy{0};
    mutable std::mutex state_mu;

    AtStepMetrics last_metrics{};
    AtVramStats vram_stats{};

    /* Preallocated O(M) 2-pass 16-bit LSD radix sort scratch for deterministic embedding backward */
    std::vector<uint64_t> radix_a;
    std::vector<uint64_t> radix_b;
    std::vector<uint32_t> radix_cnt;

    std::vector<AtTensorEntry> base_tensors;
    std::vector<AtTensorEntry> lora_tensors;
    uint64_t logical_base_elems = 0;
    uint64_t logical_lora_elems = 0;

    /* Helper pointer accessors inside single slab */
    template <typename T>
    T *ptr_at(uint64_t byte_off) const {
        return reinterpret_cast<T *>(slab + byte_off);
    }

    __nv_bfloat16 *w_model_bf16() const {
        return (cfg.mode == AT_MODE_PRETRAIN)
            ? ptr_at<__nv_bfloat16>(plan.off_w_bf16)
            : ptr_at<__nv_bfloat16>(plan.off_w_base);
    }
    __nv_bfloat16 *w_train_bf16() const { return ptr_at<__nv_bfloat16>(plan.off_w_bf16); }
    float *w_master_f32() const { return ptr_at<float>(plan.off_w_master); }
    float *grad_f32() const { return ptr_at<float>(plan.off_grad); }
    float *adam_m_f32() const { return ptr_at<float>(plan.off_adam_m); }
    float *adam_v_f32() const { return ptr_at<float>(plan.off_adam_v); }

    template <typename T>
    T *lw_ptr(uint32_t idx) const {
        return ptr_at<T>(plan.off_work + plan.layer_bufs[idx].off);
    }
    template <typename T>
    T *hw_ptr(uint32_t idx) const {
        return ptr_at<T>(plan.off_work + plan.head_bufs[idx].off);
    }
    template <typename T>
    T *persist_ptr(uint64_t sub_off) const {
        return ptr_at<T>(plan.off_persist + sub_off);
    }
    uint8_t *ckpt_layer_base(int l) const {
        return slab + plan.off_ckpt + (uint64_t)l * cl.layer_bytes;
    }
    uint8_t *in_slot_base(int s) const {
        return slab + ((s == 0) ? plan.off_in0 : plan.off_in1);
    }
    at_kern::AtDeviceOutputSlot *out_slot_ptr(int s) const {
        return ptr_at<at_kern::AtDeviceOutputSlot>((s == 0) ? plan.off_out0 : plan.off_out1);
    }
    at_kern::AtOptimScalars *opt_sc_ptr(int os) const {
        return persist_ptr<at_kern::AtOptimScalars>((os == 0) ? pl.off_optim_sc0 : pl.off_optim_sc1);
    }
    at_kern::AtOptimStepState *optim_state_ptr() const {
        return persist_ptr<at_kern::AtOptimStepState>(pl.off_optim_state);
    }

    /* Hopper FP8 static slab accessors (valid when cfg.use_fp8 != 0) */
    uint8_t *w_fp8_layer(int l, uint64_t proj_off) const {
        return slab + plan.off_w_fp8 + (uint64_t)l * mo.fp8_layer_stride + proj_off;
    }
    uint8_t *w_fp8_t_layer(int l, uint64_t proj_off) const {
        return slab + plan.off_w_fp8_t + (uint64_t)l * mo.fp8_layer_stride + proj_off;
    }
    float *fp8_w_inv_scale(int l, int proj_idx) const {
        return ptr_at<float>(plan.off_fp8_scales) + (uint64_t)l * 4u + (uint64_t)proj_idx;
    }
    float *fp8_w_amax(int l, int proj_idx) const {
        return ptr_at<float>(plan.off_fp8_scales) + (uint64_t)cfg.num_layers * 4u + (uint64_t)l * 4u + (uint64_t)proj_idx;
    }
    float *fp8_scratch_amax(int slot) const {
        return ptr_at<float>(plan.off_fp8_scales) + (uint64_t)cfg.num_layers * 8u + (uint64_t)slot;
    }
    float *fp8_scratch_inv_scale(int slot) const {
        return ptr_at<float>(plan.off_fp8_scales) + (uint64_t)cfg.num_layers * 8u + 32u + (uint64_t)slot;
    }
    uint8_t *fp8_work_buf(int idx) const {
        return slab + plan.off_fp8_work + (uint64_t)idx * mo.fp8_act_buf_bytes;
    }
};

static inline void at_build_tensor_tables(AtEngine *eng) {
    const AtConfig &c = eng->cfg;
    const AtModelOffsets &mo = eng->mo;
    const uint64_t L = (uint64_t)c.num_layers;
    const uint64_t H = (uint64_t)c.hidden_size;
    const uint64_t I = (uint64_t)c.intermediate_size;
    const uint64_t Dh = (uint64_t)c.head_dim;
    const uint64_t V = (uint64_t)c.vocab_size;
    const uint64_t r = (uint64_t)c.lora_rank;

    eng->base_tensors.clear();
    eng->lora_tensors.clear();
    eng->logical_base_elems = 0;
    eng->logical_lora_elems = 0;

    auto add_base = [&](uint64_t off, uint64_t numel) {
        eng->base_tensors.push_back(AtTensorEntry{off, numel});
        eng->logical_base_elems += numel;
    };

    /* 2D Decay tensors in exact canonical order */
    add_base(mo.emb_off, V * H);
    if (!c.tie_word_embeddings) add_base(mo.lm_off, V * H);
    for (uint64_t l = 0; l < L; ++l) {
        uint64_t lb = mo.layers_decay_base + l * mo.layer_decay_stride;
        add_base(lb + mo.layer_qkv_off, mo.qkv_dim * H);
        add_base(lb + mo.layer_o_off, H * mo.q_dim);
        add_base(lb + mo.layer_gu_off, 2u * I * H);
        add_base(lb + mo.layer_down_off, H * I);
    }
    /* 1D No-decay RMSNorm tensors in exact canonical order */
    for (uint64_t l = 0; l < L; ++l) {
        uint64_t nb = mo.nodecay_base + l * mo.layer_nodecay_stride;
        add_base(nb + mo.layer_g1_off, H);
        add_base(nb + mo.layer_g2_off, H);
        if (c.has_qk_norm) {
            add_base(nb + mo.layer_qn_off, Dh);
            add_base(nb + mo.layer_kn_off, Dh);
        }
    }
    add_base(mo.gamma_f_off, H);

    if (r > 0) {
        auto add_lora = [&](uint64_t off, uint64_t numel) {
            eng->lora_tensors.push_back(AtTensorEntry{off, numel});
            eng->logical_lora_elems += numel;
        };
        for (uint64_t l = 0; l < L; ++l) {
            uint64_t lb = l * mo.lora_layer_stride;
            add_lora(lb + mo.lora_aqkv_off, 3u * r * H);
            add_lora(lb + mo.lora_bq_off, mo.q_dim * r);
            add_lora(lb + mo.lora_bk_off, mo.kv_dim * r);
            add_lora(lb + mo.lora_bv_off, mo.kv_dim * r);
            add_lora(lb + mo.lora_ao_off, r * mo.q_dim);
            add_lora(lb + mo.lora_bo_off, H * r);
            add_lora(lb + mo.lora_agu_off, 2u * r * H);
            add_lora(lb + mo.lora_bg_off, I * r);
            add_lora(lb + mo.lora_bu_off, I * r);
            add_lora(lb + mo.lora_adown_off, r * I);
            add_lora(lb + mo.lora_bdown_off, H * r);
        }
    }
}

/* Verify all arena spans & sub-field bounds strictly at engine creation */
static inline int32_t at_verify_arena_spans(const AtEngine *eng) {
    const AtArenaPlan &p = eng->plan;
    const uint64_t total = p.total_slab_bytes;
    auto check_span = [&](uint64_t off, uint64_t sz) -> bool {
        if ((off % AT_ALIGN_BYTES) != 0) return false;
        if (off > total || sz > total - off) return false;
        return true;
    };
    if (!check_span(p.off_w_base, p.sz_w_base)) return AT_ERR_PLAN_INVALID;
    if (!check_span(p.off_w_bf16, p.sz_w_bf16)) return AT_ERR_PLAN_INVALID;
    if (!check_span(p.off_w_master, p.sz_w_master)) return AT_ERR_PLAN_INVALID;
    if (!check_span(p.off_grad, p.sz_grad)) return AT_ERR_PLAN_INVALID;
    if (!check_span(p.off_adam_m, p.sz_adam_m)) return AT_ERR_PLAN_INVALID;
    if (!check_span(p.off_adam_v, p.sz_adam_v)) return AT_ERR_PLAN_INVALID;
    if (!check_span(p.off_ckpt, p.sz_ckpt)) return AT_ERR_PLAN_INVALID;
    if (!check_span(p.off_persist, p.sz_persist)) return AT_ERR_PLAN_INVALID;
    if (!check_span(p.off_in0, p.sz_in0)) return AT_ERR_PLAN_INVALID;
    if (!check_span(p.off_in1, p.sz_in1)) return AT_ERR_PLAN_INVALID;
    if (!check_span(p.off_out0, p.sz_out0)) return AT_ERR_PLAN_INVALID;
    if (!check_span(p.off_out1, p.sz_out1)) return AT_ERR_PLAN_INVALID;
    if (!check_span(p.off_work, p.sz_work)) return AT_ERR_PLAN_INVALID;
    if (!check_span(p.off_w_fp8, p.sz_w_fp8)) return AT_ERR_PLAN_INVALID;
    if (!check_span(p.off_w_fp8_t, p.sz_w_fp8_t)) return AT_ERR_PLAN_INVALID;
    if (!check_span(p.off_fp8_scales, p.sz_fp8_scales)) return AT_ERR_PLAN_INVALID;
    if (!check_span(p.off_fp8_work, p.sz_fp8_work)) return AT_ERR_PLAN_INVALID;

    /* Check pairwise disjointness of layer_bufs[32] inside A_work */
    uint64_t prev_end = 0;
    for (uint32_t i = 0; i < AT_LAYER_WORK_BUFS; ++i) {
        const AtBufSpan &sp = p.layer_bufs[i];
        if (sp.off < prev_end) return AT_ERR_PLAN_INVALID;
        if (sp.off > p.sz_work || sp.sz > p.sz_work - sp.off) return AT_ERR_PLAN_INVALID;
        prev_end = sp.off + sp.sz;
    }
    /* Check pairwise disjointness of head_bufs[2] inside A_work */
    prev_end = 0;
    for (uint32_t i = 0; i < AT_HEAD_WORK_BUFS; ++i) {
        const AtBufSpan &sp = p.head_bufs[i];
        if (sp.off < prev_end) return AT_ERR_PLAN_INVALID;
        if (sp.off > p.sz_work || sp.sz > p.sz_work - sp.off) return AT_ERR_PLAN_INVALID;
        prev_end = sp.off + sp.sz;
    }
    return AT_OK;
}

static inline int32_t at_init_rope_tables(AtEngine *eng) {
    const AtConfig &c = eng->cfg;
    const int T = c.seq_len;
    const int Dh = c.head_dim;
    const int half = Dh / 2;

    std::vector<double> inv_freq(half);
    for (int j = 0; j < half; ++j) {
        double f = 1.0 / std::pow((double)c.rope_theta, (2.0 * (double)j) / (double)Dh);
        if (c.rope_scale_type == AT_ROPE_LLAMA3_SMOOTH) {
            const double low_wl = (double)c.rope_orig_max_pos / (double)c.rope_low_freq_fac;
            const double high_wl = (double)c.rope_orig_max_pos / (double)c.rope_high_freq_fac;
            const double wl = 2.0 * 3.14159265358979323846 / f;
            if (wl > low_wl) {
                f = f / (double)c.rope_factor;
            } else if (wl >= high_wl) {
                double sm = ((double)c.rope_orig_max_pos / wl - (double)c.rope_low_freq_fac)
                          / ((double)c.rope_high_freq_fac - (double)c.rope_low_freq_fac);
                f = (1.0 - sm) * (f / (double)c.rope_factor) + sm * f;
            }
        }
        inv_freq[j] = f;
    }

    std::vector<float> h_cos((size_t)T * half), h_sin((size_t)T * half);
    for (int t = 0; t < T; ++t) {
        for (int j = 0; j < half; ++j) {
            double ang = (double)t * inv_freq[j];
            h_cos[(size_t)t * half + j] = (float)std::cos(ang);
            h_sin[(size_t)t * half + j] = (float)std::sin(ang);
        }
    }
    if (cudaMemcpyAsync(eng->persist_ptr<float>(eng->pl.off_cos_tbl), h_cos.data(), h_cos.size() * sizeof(float), cudaMemcpyHostToDevice, eng->s_compute) != cudaSuccess ||
        cudaMemcpyAsync(eng->persist_ptr<float>(eng->pl.off_sin_tbl), h_sin.data(), h_sin.size() * sizeof(float), cudaMemcpyHostToDevice, eng->s_compute) != cudaSuccess ||
        cudaStreamSynchronize(eng->s_compute) != cudaSuccess) {
        return AT_ERR_CUDA;
    }
    return AT_OK;
}

/* Pre-quantize and transpose all 4 * L linear layer weights into W_fp8 + W_fp8_t.
 * Called once at init/load for frozen LoRA/GRPO base weights, and once per optimizer step in Pretrain. */
static inline void at_refresh_fp8_weights(AtEngine *eng, cudaStream_t stream) {
    if (!eng->cfg.use_fp8) return;
    const AtConfig &c = eng->cfg;
    const AtModelOffsets &mo = eng->mo;
    const int L = c.num_layers;
    const int H = c.hidden_size;
    const int I = c.intermediate_size;
    const int qd = (int)mo.q_dim;
    const int qkvd = (int)mo.qkv_dim;
    const __nv_bfloat16 *wm = eng->w_model_bf16();
    /* Zero all 4 * L weight amax slots in one launch */
    at_fp8::k_fp8_zero_f32<<<1, 32, 0, stream>>>(eng->fp8_w_amax(0, 0), 4 * L);

    for (int l = 0; l < L; ++l) {
        const uint64_t l2b = mo.layers_decay_base + (uint64_t)l * mo.layer_decay_stride;
        const __nv_bfloat16 *w_qkv  = wm + l2b + mo.layer_qkv_off;
        const __nv_bfloat16 *w_o    = wm + l2b + mo.layer_o_off;
        const __nv_bfloat16 *w_gu   = wm + l2b + mo.layer_gu_off;
        const __nv_bfloat16 *w_down = wm + l2b + mo.layer_down_off;

        at_fp8::launch_reduce_amax_bf16_nozero(w_qkv, eng->fp8_w_amax(l, 0), (uint64_t)qkvd * (uint64_t)H, stream);
        at_fp8::launch_transpose_quant<0, 1>(
            w_qkv, eng->w_fp8_layer(l, mo.fp8_qkv_off), eng->w_fp8_t_layer(l, mo.fp8_qkv_off),
            eng->fp8_w_amax(l, 0), eng->fp8_w_inv_scale(l, 0), nullptr, qkvd, H, stream);

        at_fp8::launch_reduce_amax_bf16_nozero(w_o, eng->fp8_w_amax(l, 1), (uint64_t)H * (uint64_t)qd, stream);
        at_fp8::launch_transpose_quant<0, 1>(
            w_o, eng->w_fp8_layer(l, mo.fp8_o_off), eng->w_fp8_t_layer(l, mo.fp8_o_off),
            eng->fp8_w_amax(l, 1), eng->fp8_w_inv_scale(l, 1), nullptr, H, qd, stream);

        at_fp8::launch_reduce_amax_bf16_nozero(w_gu, eng->fp8_w_amax(l, 2), (uint64_t)(2 * I) * (uint64_t)H, stream);
        at_fp8::launch_transpose_quant<0, 1>(
            w_gu, eng->w_fp8_layer(l, mo.fp8_gu_off), eng->w_fp8_t_layer(l, mo.fp8_gu_off),
            eng->fp8_w_amax(l, 2), eng->fp8_w_inv_scale(l, 2), nullptr, 2 * I, H, stream);

        at_fp8::launch_reduce_amax_bf16_nozero(w_down, eng->fp8_w_amax(l, 3), (uint64_t)H * (uint64_t)I, stream);
        at_fp8::launch_transpose_quant<0, 1>(
            w_down, eng->w_fp8_layer(l, mo.fp8_down_off), eng->w_fp8_t_layer(l, mo.fp8_down_off),
            eng->fp8_w_amax(l, 3), eng->fp8_w_inv_scale(l, 3), nullptr, H, I, stream);
    }
}

/* Forward single layer l (policy or pi_ref no-grad pass) */
static inline cublasStatus_t at_emit_layer_fwd(
    AtEngine *eng,
    int l,
    const __nv_bfloat16 *x_in,
    __nv_bfloat16 *x_out,
    int lora_active,
    int save_ckpt_none,
    int do_bench,
    cudaStream_t stream,
    int skip_norm1 = 0,
    const __nv_bfloat16 *next_g1 = nullptr,
    __nv_bfloat16 *next_x_norm1 = nullptr,
    float *next_inv1 = nullptr
) {
    const AtConfig &c = eng->cfg;
    const AtModelOffsets &mo = eng->mo;
    const int M = (int)mo.M;
    const int H = c.hidden_size;
    const int I = c.intermediate_size;
    const int nh = c.num_heads;
    const int nkv = c.num_kv_heads;
    const int Dh = c.head_dim;
    const int qd = (int)mo.q_dim;
    const int kvd = (int)mo.kv_dim;
    const int qkvd = (int)mo.qkv_dim;
    const int r = c.lora_rank;
    const float lscale = (r > 0) ? (c.lora_alpha / (float)r) : 0.0f;

    const __nv_bfloat16 *wm = eng->w_model_bf16();
    const uint64_t l2b = mo.layers_decay_base + (uint64_t)l * mo.layer_decay_stride;
    const uint64_t l1b = mo.nodecay_base + (uint64_t)l * mo.layer_nodecay_stride;

    const __nv_bfloat16 *w_qkv  = wm + l2b + mo.layer_qkv_off;
    const __nv_bfloat16 *w_o    = wm + l2b + mo.layer_o_off;
    const __nv_bfloat16 *w_gu   = wm + l2b + mo.layer_gu_off;
    const __nv_bfloat16 *w_down = wm + l2b + mo.layer_down_off;
    const __nv_bfloat16 *g1     = wm + l1b + mo.layer_g1_off;
    const __nv_bfloat16 *g2     = wm + l1b + mo.layer_g2_off;
    const __nv_bfloat16 *gqn    = c.has_qk_norm ? (wm + l1b + mo.layer_qn_off) : nullptr;
    const __nv_bfloat16 *gkn    = c.has_qk_norm ? (wm + l1b + mo.layer_kn_off) : nullptr;

    const __nv_bfloat16 *wl = lora_active ? eng->w_train_bf16() : nullptr;
    const uint64_t llb = (uint64_t)l * mo.lora_layer_stride;

    /* Destinations: when save_ckpt_none, write saved tensors directly into A_ckpt[l] */
    uint8_t *cb = save_ckpt_none ? eng->ckpt_layer_base(l) : nullptr;
    __nv_bfloat16 *x_norm1 = eng->lw_ptr<__nv_bfloat16>(AT_LW_X_NORM1);
    __nv_bfloat16 *x_mid   = save_ckpt_none ? reinterpret_cast<__nv_bfloat16 *>(cb + eng->cl.off_x_mid)   : eng->lw_ptr<__nv_bfloat16>(AT_LW_X_MID);
    __nv_bfloat16 *x_norm2 = eng->lw_ptr<__nv_bfloat16>(AT_LW_X_NORM2);
    float *inv1            = save_ckpt_none ? reinterpret_cast<float *>(cb + eng->cl.off_inv_rms1)        : eng->lw_ptr<float>(AT_LW_INV_RMS1);
    float *inv2            = save_ckpt_none ? reinterpret_cast<float *>(cb + eng->cl.off_inv_rms2)        : eng->lw_ptr<float>(AT_LW_INV_RMS2);
    __nv_bfloat16 *qkv     = save_ckpt_none ? reinterpret_cast<__nv_bfloat16 *>(cb + eng->cl.off_qkv)     : eng->lw_ptr<__nv_bfloat16>(AT_LW_QKV);
    __nv_bfloat16 *attn_o  = save_ckpt_none ? reinterpret_cast<__nv_bfloat16 *>(cb + eng->cl.off_attn_o)  : eng->lw_ptr<__nv_bfloat16>(AT_LW_ATTN_O);
    float *fa_m            = save_ckpt_none ? reinterpret_cast<float *>(cb + eng->cl.off_fa_m)            : eng->lw_ptr<float>(AT_LW_FA_M);
    float *fa_logl         = save_ckpt_none ? reinterpret_cast<float *>(cb + eng->cl.off_fa_logl)         : eng->lw_ptr<float>(AT_LW_FA_LOGL);
    __nv_bfloat16 *gu      = save_ckpt_none ? reinterpret_cast<__nv_bfloat16 *>(cb + eng->cl.off_gu)      : eng->lw_ptr<__nv_bfloat16>(AT_LW_GU);
    __nv_bfloat16 *act     = eng->lw_ptr<__nv_bfloat16>(AT_LW_ACT);
    __nv_bfloat16 *attn_p  = eng->lw_ptr<__nv_bfloat16>(AT_LW_ATTN_PROJ);
    __nv_bfloat16 *mlp_p   = eng->lw_ptr<__nv_bfloat16>(AT_LW_MLP_PROJ);

    __nv_bfloat16 *q_raw = c.has_qk_norm ? (save_ckpt_none ? reinterpret_cast<__nv_bfloat16 *>(cb + eng->cl.off_q_raw) : eng->lw_ptr<__nv_bfloat16>(AT_LW_Q_RAW)) : nullptr;
    __nv_bfloat16 *k_raw = c.has_qk_norm ? (save_ckpt_none ? reinterpret_cast<__nv_bfloat16 *>(cb + eng->cl.off_k_raw) : eng->lw_ptr<__nv_bfloat16>(AT_LW_K_RAW)) : nullptr;
    float *inv_q         = c.has_qk_norm ? (save_ckpt_none ? reinterpret_cast<float *>(cb + eng->cl.off_inv_q)         : eng->lw_ptr<float>(AT_LW_INV_Q)) : nullptr;
    float *inv_k         = c.has_qk_norm ? (save_ckpt_none ? reinterpret_cast<float *>(cb + eng->cl.off_inv_k)         : eng->lw_ptr<float>(AT_LW_INV_K)) : nullptr;

    __nv_bfloat16 *u_qkv  = lora_active ? (save_ckpt_none ? reinterpret_cast<__nv_bfloat16 *>(cb + eng->cl.off_u_qkv)  : eng->lw_ptr<__nv_bfloat16>(AT_LW_U_QKV))  : nullptr;
    __nv_bfloat16 *u_o    = lora_active ? (save_ckpt_none ? reinterpret_cast<__nv_bfloat16 *>(cb + eng->cl.off_u_o)    : eng->lw_ptr<__nv_bfloat16>(AT_LW_U_O))    : nullptr;
    __nv_bfloat16 *u_gu   = lora_active ? (save_ckpt_none ? reinterpret_cast<__nv_bfloat16 *>(cb + eng->cl.off_u_gu)   : eng->lw_ptr<__nv_bfloat16>(AT_LW_U_GU))   : nullptr;
    __nv_bfloat16 *u_down = lora_active ? (save_ckpt_none ? reinterpret_cast<__nv_bfloat16 *>(cb + eng->cl.off_u_down) : eng->lw_ptr<__nv_bfloat16>(AT_LW_U_DOWN)) : nullptr;

    cublasStatus_t st = CUBLAS_STATUS_SUCCESS;
    const int fp8 = c.use_fp8;
    const int xn1_slot = (l & 1) ? at_fp8::AT_FP8_SLOT_XNORM1_1 : at_fp8::AT_FP8_SLOT_XNORM1_0;
    const int next_xn1_slot = ((l + 1) & 1) ? at_fp8::AT_FP8_SLOT_XNORM1_1 : at_fp8::AT_FP8_SLOT_XNORM1_0;

    /* 1. RMSNorm 1 (skipped when fused with previous layer's residual add) */
    if (!skip_norm1) {
        if (fp8) {
            at_fp8::k_fp8_zero_f32<<<1, 32, 0, stream>>>(eng->fp8_scratch_amax(xn1_slot), 1);
            at_fp8::k_fp8_rmsnorm_fwd_amax<<<M, 256, 0, stream>>>(
                x_in, g1, x_norm1, inv1, eng->fp8_scratch_amax(xn1_slot), M, H, c.rms_eps);
        } else {
            at_kern::k_rmsnorm_fwd<<<M, 256, 0, stream>>>(x_in, g1, x_norm1, inv1, nullptr, M, H, c.rms_eps, 0);
        }
    }

    /* 2. QKV base + LoRA */
    if (fp8) {
        uint8_t *fp8_a = eng->fp8_work_buf(0);
        at_fp8::launch_quant_1d<0>(
            x_norm1, fp8_a, eng->fp8_scratch_amax(xn1_slot), eng->fp8_scratch_inv_scale(xn1_slot),
            eng->optim_state_ptr(), (uint64_t)M * (uint64_t)H, stream);
        st = eng->lt.run_rowmajor_fp8_tn(
            M, qkvd, H, 0, fp8_a, eng->fp8_scratch_inv_scale(xn1_slot),
            eng->w_fp8_layer(l, mo.fp8_qkv_off), eng->fp8_w_inv_scale(l, 0),
            qkv, 0, 1.0f, 0.0f, 1, stream);
    } else {
        st = eng->lt.run_rowmajor(M, qkvd, H, 0, x_norm1, H, 1, w_qkv, H, qkv, qkvd, 0, 1.0f, 0.0f, stream, do_bench);
    }
    if (st != CUBLAS_STATUS_SUCCESS) return st;
    if (lora_active) {
        st = eng->lt.run_rowmajor(M, 3 * r, H, 0, x_norm1, H, 1, wl + llb + mo.lora_aqkv_off, H, u_qkv, 3 * r, 0, 1.0f, 0.0f, stream, do_bench);
        if (st != CUBLAS_STATUS_SUCCESS) return st;
        st = eng->lt.run_rowmajor(M, qd, r, 0, u_qkv, 3 * r, 1, wl + llb + mo.lora_bq_off, r, qkv, qkvd, 0, lscale, 1.0f, stream, do_bench);
        if (st != CUBLAS_STATUS_SUCCESS) return st;
        st = eng->lt.run_rowmajor(M, kvd, r, 0, u_qkv + r, 3 * r, 1, wl + llb + mo.lora_bk_off, r, qkv + qd, qkvd, 0, lscale, 1.0f, stream, do_bench);
        if (st != CUBLAS_STATUS_SUCCESS) return st;
        st = eng->lt.run_rowmajor(M, kvd, r, 0, u_qkv + 2 * r, 3 * r, 1, wl + llb + mo.lora_bv_off, r, qkv + qd + kvd, qkvd, 0, lscale, 1.0f, stream, do_bench);
        if (st != CUBLAS_STATUS_SUCCESS) return st;
    }

    /* 3. Optional QK-Norm */
    if (c.has_qk_norm) {
        at_kern::k_qknorm_fwd<<<M * (nh + nkv), 128, 0, stream>>>(
            qkv, gqn, gkn, q_raw, k_raw, inv_q, inv_k, M, nh, nkv, Dh, c.rms_eps);
    }

    /* 4. RoPE in-place (1D grid: M so B/T > 65535 never hits gridDim.y limit) */
    at_kern::k_rope_inplace<<<dim3((unsigned int)M, 1u), 256, 0, stream>>>(
        qkv, eng->persist_ptr<float>(eng->pl.off_cos_tbl), eng->persist_ptr<float>(eng->pl.off_sin_tbl),
        c.batch_size, c.seq_len, nh, nkv, Dh);

    /* 5. FlashAttention-2 Forward */
    at_fa::at_fa2_launch_fwd(qkv, attn_o, fa_m, fa_logl, c.batch_size, c.seq_len, nh, nkv, Dh, (eng->use_sm90_fa3 & 1), stream);

    /* 6. O proj base + LoRA */
    if (fp8) {
        uint8_t *fp8_a = eng->fp8_work_buf(0);
        at_fp8::launch_reduce_amax_bf16(attn_o, eng->fp8_scratch_amax(at_fp8::AT_FP8_SLOT_ATTN_O), (uint64_t)M * (uint64_t)qd, stream);
        at_fp8::launch_quant_1d<0>(
            attn_o, fp8_a, eng->fp8_scratch_amax(at_fp8::AT_FP8_SLOT_ATTN_O), eng->fp8_scratch_inv_scale(at_fp8::AT_FP8_SLOT_ATTN_O),
            eng->optim_state_ptr(), (uint64_t)M * (uint64_t)qd, stream);
        st = eng->lt.run_rowmajor_fp8_tn(
            M, H, qd, 0, fp8_a, eng->fp8_scratch_inv_scale(at_fp8::AT_FP8_SLOT_ATTN_O),
            eng->w_fp8_layer(l, mo.fp8_o_off), eng->fp8_w_inv_scale(l, 1),
            attn_p, 0, 1.0f, 0.0f, 1, stream);
    } else {
        st = eng->lt.run_rowmajor(M, H, qd, 0, attn_o, qd, 1, w_o, qd, attn_p, H, 0, 1.0f, 0.0f, stream, do_bench);
    }
    if (st != CUBLAS_STATUS_SUCCESS) return st;
    if (lora_active) {
        st = eng->lt.run_rowmajor(M, r, qd, 0, attn_o, qd, 1, wl + llb + mo.lora_ao_off, qd, u_o, r, 0, 1.0f, 0.0f, stream, do_bench);
        if (st != CUBLAS_STATUS_SUCCESS) return st;
        st = eng->lt.run_rowmajor(M, H, r, 0, u_o, r, 1, wl + llb + mo.lora_bo_off, r, attn_p, H, 0, lscale, 1.0f, stream, do_bench);
        if (st != CUBLAS_STATUS_SUCCESS) return st;
    }

    /* 7. Residual + RMSNorm 2 */
    if (fp8) {
        at_fp8::k_fp8_zero_f32<<<1, 32, 0, stream>>>(eng->fp8_scratch_amax(at_fp8::AT_FP8_SLOT_XNORM2), 1);
        at_fp8::k_fp8_add_rmsnorm_fwd_amax<<<M, 256, 0, stream>>>(
            x_in, attn_p, g2, x_mid, x_norm2, inv2, eng->fp8_scratch_amax(at_fp8::AT_FP8_SLOT_XNORM2), M, H, c.rms_eps);
    } else {
        at_kern::k_add_rmsnorm_fwd<<<M, 256, 0, stream>>>(x_in, attn_p, g2, x_mid, x_norm2, inv2, M, H, c.rms_eps);
    }

    /* 8. Gate/Up proj base + LoRA */
    if (fp8) {
        uint8_t *fp8_a = eng->fp8_work_buf(0);
        at_fp8::launch_quant_1d<0>(
            x_norm2, fp8_a, eng->fp8_scratch_amax(at_fp8::AT_FP8_SLOT_XNORM2), eng->fp8_scratch_inv_scale(at_fp8::AT_FP8_SLOT_XNORM2),
            eng->optim_state_ptr(), (uint64_t)M * (uint64_t)H, stream);
        st = eng->lt.run_rowmajor_fp8_tn(
            M, 2 * I, H, 0, fp8_a, eng->fp8_scratch_inv_scale(at_fp8::AT_FP8_SLOT_XNORM2),
            eng->w_fp8_layer(l, mo.fp8_gu_off), eng->fp8_w_inv_scale(l, 2),
            gu, 0, 1.0f, 0.0f, 1, stream);
    } else {
        st = eng->lt.run_rowmajor(M, 2 * I, H, 0, x_norm2, H, 1, w_gu, H, gu, 2 * I, 0, 1.0f, 0.0f, stream, do_bench);
    }
    if (st != CUBLAS_STATUS_SUCCESS) return st;
    if (lora_active) {
        st = eng->lt.run_rowmajor(M, 2 * r, H, 0, x_norm2, H, 1, wl + llb + mo.lora_agu_off, H, u_gu, 2 * r, 0, 1.0f, 0.0f, stream, do_bench);
        if (st != CUBLAS_STATUS_SUCCESS) return st;
        st = eng->lt.run_rowmajor(M, I, r, 0, u_gu, 2 * r, 1, wl + llb + mo.lora_bg_off, r, gu, 2 * I, 0, lscale, 1.0f, stream, do_bench);
        if (st != CUBLAS_STATUS_SUCCESS) return st;
        st = eng->lt.run_rowmajor(M, I, r, 0, u_gu + r, 2 * r, 1, wl + llb + mo.lora_bu_off, r, gu + I, 2 * I, 0, lscale, 1.0f, stream, do_bench);
        if (st != CUBLAS_STATUS_SUCCESS) return st;
    }

    /* 9. SwiGLU (skip in pretrain recompute x_out==nullptr: k_swiglu_bwd fuses act_out!) */
    if (x_out != nullptr || lora_active) {
        const dim3 swiglu_grid((unsigned int)M, (unsigned int)((I / 8 + 255) / 256));
        if (fp8 && x_out != nullptr) {
            at_fp8::k_fp8_zero_f32<<<1, 32, 0, stream>>>(eng->fp8_scratch_amax(at_fp8::AT_FP8_SLOT_ACT), 1);
            at_fp8::k_fp8_swiglu_fwd_amax<<<swiglu_grid, 256, 0, stream>>>(
                gu, act, eng->fp8_scratch_amax(at_fp8::AT_FP8_SLOT_ACT), M, I);
        } else {
            at_kern::k_swiglu_fwd<<<swiglu_grid, 256, 0, stream>>>(gu, act, M, I);
        }
    }

    /* 10. Down proj base + LoRA */
    if (x_out != nullptr) {
        if (fp8) {
            uint8_t *fp8_a = eng->fp8_work_buf(0);
            at_fp8::launch_quant_1d<0>(
                act, fp8_a, eng->fp8_scratch_amax(at_fp8::AT_FP8_SLOT_ACT), eng->fp8_scratch_inv_scale(at_fp8::AT_FP8_SLOT_ACT),
                eng->optim_state_ptr(), (uint64_t)M * (uint64_t)I, stream);
            st = eng->lt.run_rowmajor_fp8_tn(
                M, H, I, 0, fp8_a, eng->fp8_scratch_inv_scale(at_fp8::AT_FP8_SLOT_ACT),
                eng->w_fp8_layer(l, mo.fp8_down_off), eng->fp8_w_inv_scale(l, 3),
                mlp_p, 0, 1.0f, 0.0f, 1, stream);
        } else {
            st = eng->lt.run_rowmajor(M, H, I, 0, act, I, 1, w_down, I, mlp_p, H, 0, 1.0f, 0.0f, stream, do_bench);
        }
        if (st != CUBLAS_STATUS_SUCCESS) return st;
        if (lora_active) {
            st = eng->lt.run_rowmajor(M, r, I, 0, act, I, 1, wl + llb + mo.lora_adown_off, I, u_down, r, 0, 1.0f, 0.0f, stream, do_bench);
            if (st != CUBLAS_STATUS_SUCCESS) return st;
            st = eng->lt.run_rowmajor(M, H, r, 0, u_down, r, 1, wl + llb + mo.lora_bdown_off, r, mlp_p, H, 0, lscale, 1.0f, stream, do_bench);
            if (st != CUBLAS_STATUS_SUCCESS) return st;
        }
        /* 11. Residual add -> x_out (fused with next layer's RMSNorm 1 when provided) */
        if (next_g1 != nullptr) {
            if (fp8) {
                at_fp8::k_fp8_zero_f32<<<1, 32, 0, stream>>>(eng->fp8_scratch_amax(next_xn1_slot), 1);
                at_fp8::k_fp8_add_rmsnorm_fwd_amax<<<M, 256, 0, stream>>>(
                    x_mid, mlp_p, next_g1, x_out, next_x_norm1, next_inv1, eng->fp8_scratch_amax(next_xn1_slot), M, H, c.rms_eps);
            } else {
                at_kern::k_add_rmsnorm_fwd<<<M, 256, 0, stream>>>(x_mid, mlp_p, next_g1, x_out, next_x_norm1, next_inv1, M, H, c.rms_eps);
            }
        } else {
            const uint64_t mh_total = (uint64_t)M * (uint64_t)H;
            at_kern::k_add_bf16<<<((mh_total + 7ULL) / 8ULL + 255ULL) / 256ULL, 256, 0, stream>>>(x_mid, mlp_p, x_out, mh_total);
        }
    } else if (lora_active) {
        /* Recompute mode (x_out == nullptr): only need step 10a u_down = act @ A_down^T! */
        st = eng->lt.run_rowmajor(M, r, I, 0, act, I, 1, wl + llb + mo.lora_adown_off, I, u_down, r, 0, 1.0f, 0.0f, stream, do_bench);
        if (st != CUBLAS_STATUS_SUCCESS) return st;
    }

    return CUBLAS_STATUS_SUCCESS;
}

/* Backward single layer l (incoming dx_out in A_persist.dx_buf_a -> writes dx_in into A_persist.dx_buf_a) */
static inline cublasStatus_t at_emit_layer_bwd(
    AtEngine *eng,
    int l,
    int first_micro,
    int do_bench,
    cudaStream_t stream
) {
    const AtConfig &c = eng->cfg;
    const AtModelOffsets &mo = eng->mo;
    const float dw_beta = first_micro ? 0.0f : 1.0f;
    const int M = (int)mo.M;
    const int H = c.hidden_size;
    const int I = c.intermediate_size;
    const int nh = c.num_heads;
    const int nkv = c.num_kv_heads;
    const int Dh = c.head_dim;
    const int qd = (int)mo.q_dim;
    const int kvd = (int)mo.kv_dim;
    const int qkvd = (int)mo.qkv_dim;
    const int r = c.lora_rank;
    const int lora_active = (c.mode != AT_MODE_PRETRAIN) ? 1 : 0;
    const int is_pretrain = (c.mode == AT_MODE_PRETRAIN) ? 1 : 0;
    const float lscale = (r > 0) ? (c.lora_alpha / (float)r) : 0.0f;

    const __nv_bfloat16 *wm = eng->w_model_bf16();
    const uint64_t l2b = mo.layers_decay_base + (uint64_t)l * mo.layer_decay_stride;
    const uint64_t l1b = mo.nodecay_base + (uint64_t)l * mo.layer_nodecay_stride;

    const __nv_bfloat16 *w_qkv  = wm + l2b + mo.layer_qkv_off;
    const __nv_bfloat16 *w_o    = wm + l2b + mo.layer_o_off;
    const __nv_bfloat16 *w_gu   = wm + l2b + mo.layer_gu_off;
    const __nv_bfloat16 *w_down = wm + l2b + mo.layer_down_off;
    const __nv_bfloat16 *g1     = wm + l1b + mo.layer_g1_off;
    const __nv_bfloat16 *g2     = wm + l1b + mo.layer_g2_off;
    const __nv_bfloat16 *gqn    = c.has_qk_norm ? (wm + l1b + mo.layer_qn_off) : nullptr;
    const __nv_bfloat16 *gkn    = c.has_qk_norm ? (wm + l1b + mo.layer_kn_off) : nullptr;

    float *grad = eng->grad_f32();
    const __nv_bfloat16 *wl = lora_active ? eng->w_train_bf16() : nullptr;
    const uint64_t llb = (uint64_t)l * mo.lora_layer_stride;

    uint8_t *cb = eng->ckpt_layer_base(l);
    const __nv_bfloat16 *x_in = reinterpret_cast<const __nv_bfloat16 *>(cb + eng->cl.off_x_in);
    const int ckpt_full = (c.ckpt_mode == AT_CKPT_FULL_LAYER) ? 1 : 0;

    cublasStatus_t st = CUBLAS_STATUS_SUCCESS;
    if (ckpt_full) {
        /* Recompute forward activations into A_work (x_out = nullptr -> skips W_down base + residual add, runs step 10a u_down!) */
        st = at_emit_layer_fwd(eng, l, x_in, nullptr, lora_active, 0, do_bench, stream);
        if (st != CUBLAS_STATUS_SUCCESS) return st;
    }

    const __nv_bfloat16 *x_mid  = ckpt_full ? eng->lw_ptr<__nv_bfloat16>(AT_LW_X_MID)    : reinterpret_cast<const __nv_bfloat16 *>(cb + eng->cl.off_x_mid);
    const float *inv1           = ckpt_full ? eng->lw_ptr<float>(AT_LW_INV_RMS1)         : reinterpret_cast<const float *>(cb + eng->cl.off_inv_rms1);
    const float *inv2           = ckpt_full ? eng->lw_ptr<float>(AT_LW_INV_RMS2)         : reinterpret_cast<const float *>(cb + eng->cl.off_inv_rms2);
    const __nv_bfloat16 *qkv    = ckpt_full ? eng->lw_ptr<__nv_bfloat16>(AT_LW_QKV)      : reinterpret_cast<const __nv_bfloat16 *>(cb + eng->cl.off_qkv);
    const __nv_bfloat16 *attn_o = ckpt_full ? eng->lw_ptr<__nv_bfloat16>(AT_LW_ATTN_O)   : reinterpret_cast<const __nv_bfloat16 *>(cb + eng->cl.off_attn_o);
    const float *fa_m           = ckpt_full ? eng->lw_ptr<float>(AT_LW_FA_M)             : reinterpret_cast<const float *>(cb + eng->cl.off_fa_m);
    const float *fa_logl        = ckpt_full ? eng->lw_ptr<float>(AT_LW_FA_LOGL)          : reinterpret_cast<const float *>(cb + eng->cl.off_fa_logl);
    const __nv_bfloat16 *gu     = ckpt_full ? eng->lw_ptr<__nv_bfloat16>(AT_LW_GU)       : reinterpret_cast<const __nv_bfloat16 *>(cb + eng->cl.off_gu);

    const __nv_bfloat16 *q_raw  = c.has_qk_norm ? (ckpt_full ? eng->lw_ptr<__nv_bfloat16>(AT_LW_Q_RAW) : reinterpret_cast<const __nv_bfloat16 *>(cb + eng->cl.off_q_raw)) : nullptr;
    const __nv_bfloat16 *k_raw  = c.has_qk_norm ? (ckpt_full ? eng->lw_ptr<__nv_bfloat16>(AT_LW_K_RAW) : reinterpret_cast<const __nv_bfloat16 *>(cb + eng->cl.off_k_raw)) : nullptr;
    const float *inv_q          = c.has_qk_norm ? (ckpt_full ? eng->lw_ptr<float>(AT_LW_INV_Q)         : reinterpret_cast<const float *>(cb + eng->cl.off_inv_q)) : nullptr;
    const float *inv_k          = c.has_qk_norm ? (ckpt_full ? eng->lw_ptr<float>(AT_LW_INV_K)         : reinterpret_cast<const float *>(cb + eng->cl.off_inv_k)) : nullptr;

    const __nv_bfloat16 *u_qkv  = lora_active ? (ckpt_full ? eng->lw_ptr<__nv_bfloat16>(AT_LW_U_QKV)  : reinterpret_cast<const __nv_bfloat16 *>(cb + eng->cl.off_u_qkv))  : nullptr;
    const __nv_bfloat16 *u_o    = lora_active ? (ckpt_full ? eng->lw_ptr<__nv_bfloat16>(AT_LW_U_O)    : reinterpret_cast<const __nv_bfloat16 *>(cb + eng->cl.off_u_o))    : nullptr;
    const __nv_bfloat16 *u_gu   = lora_active ? (ckpt_full ? eng->lw_ptr<__nv_bfloat16>(AT_LW_U_GU)   : reinterpret_cast<const __nv_bfloat16 *>(cb + eng->cl.off_u_gu))   : nullptr;
    const __nv_bfloat16 *u_down = lora_active ? (ckpt_full ? eng->lw_ptr<__nv_bfloat16>(AT_LW_U_DOWN) : reinterpret_cast<const __nv_bfloat16 *>(cb + eng->cl.off_u_down)) : nullptr;

    __nv_bfloat16 *dx_buf_a = eng->persist_ptr<__nv_bfloat16>(eng->pl.off_dx_buf_a);
    __nv_bfloat16 *dx_buf_b = eng->persist_ptr<__nv_bfloat16>(eng->pl.off_dx_buf_b);
    __nv_bfloat16 *x_norm1  = eng->lw_ptr<__nv_bfloat16>(AT_LW_X_NORM1);
    __nv_bfloat16 *x_norm2  = eng->lw_ptr<__nv_bfloat16>(AT_LW_X_NORM2);
    __nv_bfloat16 *act      = eng->lw_ptr<__nv_bfloat16>(AT_LW_ACT);
    __nv_bfloat16 *d_act    = eng->lw_ptr<__nv_bfloat16>(AT_LW_D_ACT);
    __nv_bfloat16 *dgu      = eng->lw_ptr<__nv_bfloat16>(AT_LW_DGU);
    __nv_bfloat16 *d_xnorm  = eng->lw_ptr<__nv_bfloat16>(AT_LW_D_XNORM);
    __nv_bfloat16 *d_attn_o = eng->lw_ptr<__nv_bfloat16>(AT_LW_D_ATTN_O);
    __nv_bfloat16 *dqkv     = eng->lw_ptr<__nv_bfloat16>(AT_LW_DQKV);
    __nv_bfloat16 *lora_du  = lora_active ? eng->lw_ptr<__nv_bfloat16>(AT_LW_LORA_DU) : nullptr;
    float *fa_delta         = eng->lw_ptr<float>(AT_LW_FA_DELTA);
    float *dq_acc           = eng->lw_ptr<float>(AT_LW_DQ_ACC);
    float *dk_acc           = eng->lw_ptr<float>(AT_LW_DK_ACC);
    float *dv_acc           = eng->lw_ptr<float>(AT_LW_DV_ACC);
    float *rms_part         = eng->lw_ptr<float>(AT_LW_RMS_PART);

    const dim3 swiglu_grid((unsigned int)M, (unsigned int)((I / 8 + 255) / 256));
    const int fp8 = c.use_fp8;
    const int xn1_slot = (l & 1) ? at_fp8::AT_FP8_SLOT_XNORM1_1 : at_fp8::AT_FP8_SLOT_XNORM1_0;

    /* B1a: W_down dX (and LoRA dB_down / lora_du / d_act LoRA) - none read act */
    if (fp8) {
        uint8_t *fp8_a = eng->fp8_work_buf(0);
        at_fp8::launch_reduce_amax_bf16(dx_buf_a, eng->fp8_scratch_amax(at_fp8::AT_FP8_SLOT_DY_DOWN), (uint64_t)M * (uint64_t)H, stream);
        if (is_pretrain) {
            uint8_t *fp8_b = eng->fp8_work_buf(1);
            at_fp8::launch_transpose_quant<1, 1>(
                dx_buf_a, fp8_a, fp8_b, eng->fp8_scratch_amax(at_fp8::AT_FP8_SLOT_DY_DOWN),
                eng->fp8_scratch_inv_scale(at_fp8::AT_FP8_SLOT_DY_DOWN), eng->optim_state_ptr(), M, H, stream);
        } else {
            at_fp8::launch_quant_1d<1>(
                dx_buf_a, fp8_a, eng->fp8_scratch_amax(at_fp8::AT_FP8_SLOT_DY_DOWN),
                eng->fp8_scratch_inv_scale(at_fp8::AT_FP8_SLOT_DY_DOWN), eng->optim_state_ptr(), (uint64_t)M * (uint64_t)H, stream);
        }
        st = eng->lt.run_rowmajor_fp8_tn(
            M, I, H, 1, fp8_a, eng->fp8_scratch_inv_scale(at_fp8::AT_FP8_SLOT_DY_DOWN),
            eng->w_fp8_t_layer(l, mo.fp8_down_off), eng->fp8_w_inv_scale(l, 3),
            d_act, 0, 1.0f, 0.0f, 0, stream);
    } else {
        st = eng->lt.run_rowmajor(M, I, H, 0, dx_buf_a, H, 0, w_down, I, d_act, I, 0, 1.0f, 0.0f, stream, do_bench);
    }
    if (st != CUBLAS_STATUS_SUCCESS) return st;
    if (!is_pretrain) {
        st = eng->lt.run_rowmajor(H, r, M, 1, dx_buf_a, H, 0, u_down, r, grad + llb + mo.lora_bdown_off, r, 1, lscale, dw_beta, stream, do_bench);
        if (st != CUBLAS_STATUS_SUCCESS) return st;
        st = eng->lt.run_rowmajor(M, r, H, 0, dx_buf_a, H, 0, wl + llb + mo.lora_bdown_off, r, lora_du, r, 0, lscale, 0.0f, stream, do_bench);
        if (st != CUBLAS_STATUS_SUCCESS) return st;
        st = eng->lt.run_rowmajor(M, I, r, 0, lora_du, r, 0, wl + llb + mo.lora_adown_off, I, d_act, I, 0, 1.0f, 1.0f, stream, do_bench);
        if (st != CUBLAS_STATUS_SUCCESS) return st;
    }

    /* B2: SwiGLU backward + fused act reconstruction (eliminates separate backward k_swiglu_fwd!) */
    const int need_act_bwd = (!ckpt_full || is_pretrain) ? 1 : 0;
    if (fp8) {
        at_fp8::k_fp8_zero_f32<<<1, 32, 0, stream>>>(eng->fp8_scratch_amax(at_fp8::AT_FP8_SLOT_DY_GU), 1);
        if (is_pretrain) {
            at_fp8::k_fp8_zero_f32<<<1, 32, 0, stream>>>(eng->fp8_scratch_amax(at_fp8::AT_FP8_SLOT_ACT), 1);
        }
        at_fp8::k_fp8_swiglu_bwd_amax<<<swiglu_grid, 256, 0, stream>>>(
            gu, d_act, dgu, need_act_bwd ? act : nullptr,
            eng->fp8_scratch_amax(at_fp8::AT_FP8_SLOT_DY_GU),
            is_pretrain ? eng->fp8_scratch_amax(at_fp8::AT_FP8_SLOT_ACT) : nullptr,
            M, I);
    } else {
        at_kern::k_swiglu_bwd<<<swiglu_grid, 256, 0, stream>>>(gu, d_act, dgu, need_act_bwd ? act : nullptr, M, I);
    }

    /* B1b: W_down / LoRA A_down weight gradient using act */
    if (is_pretrain) {
        if (fp8) {
            uint8_t *fp8_b = eng->fp8_work_buf(1);
            uint8_t *fp8_c = eng->fp8_work_buf(2);
            at_fp8::launch_transpose_quant<0, 0>(
                act, nullptr, fp8_c, eng->fp8_scratch_amax(at_fp8::AT_FP8_SLOT_ACT),
                eng->fp8_scratch_inv_scale(at_fp8::AT_FP8_SLOT_ACT), eng->optim_state_ptr(), M, I, stream);
            st = eng->lt.run_rowmajor_fp8_tn(
                H, I, M, 1, fp8_b, eng->fp8_scratch_inv_scale(at_fp8::AT_FP8_SLOT_DY_DOWN),
                fp8_c, eng->fp8_scratch_inv_scale(at_fp8::AT_FP8_SLOT_ACT),
                grad + l2b + mo.layer_down_off, 1, 1.0f, dw_beta, 0, stream);
        } else {
            st = eng->lt.run_rowmajor(H, I, M, 1, dx_buf_a, H, 0, act, I, grad + l2b + mo.layer_down_off, I, 1, 1.0f, dw_beta, stream, do_bench);
        }
        if (st != CUBLAS_STATUS_SUCCESS) return st;
    } else {
        st = eng->lt.run_rowmajor(r, I, M, 1, lora_du, r, 0, act, I, grad + llb + mo.lora_adown_off, I, 1, 1.0f, dw_beta, stream, do_bench);
        if (st != CUBLAS_STATUS_SUCCESS) return st;
    }

    /* B3a: W_gu dX (and LoRA dBg/dBu/lora_du/d_xnorm LoRA) - none read x_norm2 */
    if (fp8) {
        uint8_t *fp8_a = eng->fp8_work_buf(0);
        if (is_pretrain) {
            uint8_t *fp8_b = eng->fp8_work_buf(1);
            at_fp8::launch_transpose_quant<1, 1>(
                dgu, fp8_a, fp8_b, eng->fp8_scratch_amax(at_fp8::AT_FP8_SLOT_DY_GU),
                eng->fp8_scratch_inv_scale(at_fp8::AT_FP8_SLOT_DY_GU), eng->optim_state_ptr(), M, 2 * I, stream);
        } else {
            at_fp8::launch_quant_1d<1>(
                dgu, fp8_a, eng->fp8_scratch_amax(at_fp8::AT_FP8_SLOT_DY_GU),
                eng->fp8_scratch_inv_scale(at_fp8::AT_FP8_SLOT_DY_GU), eng->optim_state_ptr(), (uint64_t)M * (uint64_t)(2 * I), stream);
        }
        st = eng->lt.run_rowmajor_fp8_tn(
            M, H, 2 * I, 1, fp8_a, eng->fp8_scratch_inv_scale(at_fp8::AT_FP8_SLOT_DY_GU),
            eng->w_fp8_t_layer(l, mo.fp8_gu_off), eng->fp8_w_inv_scale(l, 2),
            d_xnorm, 0, 1.0f, 0.0f, 0, stream);
    } else {
        st = eng->lt.run_rowmajor(M, H, 2 * I, 0, dgu, 2 * I, 0, w_gu, H, d_xnorm, H, 0, 1.0f, 0.0f, stream, do_bench);
    }
    if (st != CUBLAS_STATUS_SUCCESS) return st;
    if (!is_pretrain) {
        st = eng->lt.run_rowmajor(I, r, M, 1, dgu, 2 * I, 0, u_gu, 2 * r, grad + llb + mo.lora_bg_off, r, 1, lscale, dw_beta, stream, do_bench);
        if (st != CUBLAS_STATUS_SUCCESS) return st;
        st = eng->lt.run_rowmajor(I, r, M, 1, dgu + I, 2 * I, 0, u_gu + r, 2 * r, grad + llb + mo.lora_bu_off, r, 1, lscale, dw_beta, stream, do_bench);
        if (st != CUBLAS_STATUS_SUCCESS) return st;
        st = eng->lt.run_rowmajor(M, r, I, 0, dgu, 2 * I, 0, wl + llb + mo.lora_bg_off, r, lora_du, 2 * r, 0, lscale, 0.0f, stream, do_bench);
        if (st != CUBLAS_STATUS_SUCCESS) return st;
        st = eng->lt.run_rowmajor(M, r, I, 0, dgu + I, 2 * I, 0, wl + llb + mo.lora_bu_off, r, lora_du + r, 2 * r, 0, lscale, 0.0f, stream, do_bench);
        if (st != CUBLAS_STATUS_SUCCESS) return st;
        st = eng->lt.run_rowmajor(M, H, 2 * r, 0, lora_du, 2 * r, 0, wl + llb + mo.lora_agu_off, H, d_xnorm, H, 0, 1.0f, 1.0f, stream, do_bench);
        if (st != CUBLAS_STATUS_SUCCESS) return st;
    }

    /* B4: RMSNorm 2 backward + Residual Fork 2 -> dx_buf_b (fuses x_norm2 reconstruction when !ckpt_full) */
    if (is_pretrain) {
        at_kern::k_rmsnorm_bwd_add<<<AT_RMS_BWD_CTAS, 512, 0, stream>>>(
            d_xnorm, dx_buf_a, x_mid, inv2, g2, dx_buf_b, rms_part, (!ckpt_full ? x_norm2 : nullptr), M, H);
        at_kern::k_rmsnorm_bwd_reduce_gamma<<<(H + 255) / 256, 256, 0, stream>>>(
            rms_part, grad + l1b + mo.layer_g2_off, (int)AT_RMS_BWD_CTAS, H, first_micro);
    } else {
        at_kern::k_rmsnorm_bwd_add_nogamma<<<M, 256, 0, stream>>>(
            d_xnorm, dx_buf_a, x_mid, inv2, g2, dx_buf_b, (!ckpt_full ? x_norm2 : nullptr), M, H);
    }

    /* B3b: W_gu / LoRA A_gu weight gradient using x_norm2 */
    if (is_pretrain) {
        if (fp8) {
            uint8_t *fp8_b = eng->fp8_work_buf(1);
            uint8_t *fp8_c = eng->fp8_work_buf(2);
            if (!ckpt_full) {
                at_fp8::launch_reduce_amax_bf16(x_norm2, eng->fp8_scratch_amax(at_fp8::AT_FP8_SLOT_XNORM2), (uint64_t)M * (uint64_t)H, stream);
            }
            at_fp8::launch_transpose_quant<0, 0>(
                x_norm2, nullptr, fp8_c, eng->fp8_scratch_amax(at_fp8::AT_FP8_SLOT_XNORM2),
                eng->fp8_scratch_inv_scale(at_fp8::AT_FP8_SLOT_XNORM2), eng->optim_state_ptr(), M, H, stream);
            st = eng->lt.run_rowmajor_fp8_tn(
                2 * I, H, M, 1, fp8_b, eng->fp8_scratch_inv_scale(at_fp8::AT_FP8_SLOT_DY_GU),
                fp8_c, eng->fp8_scratch_inv_scale(at_fp8::AT_FP8_SLOT_XNORM2),
                grad + l2b + mo.layer_gu_off, 1, 1.0f, dw_beta, 0, stream);
        } else {
            st = eng->lt.run_rowmajor(2 * I, H, M, 1, dgu, 2 * I, 0, x_norm2, H, grad + l2b + mo.layer_gu_off, H, 1, 1.0f, dw_beta, stream, do_bench);
        }
        if (st != CUBLAS_STATUS_SUCCESS) return st;
    } else {
        st = eng->lt.run_rowmajor(2 * r, H, M, 1, lora_du, 2 * r, 0, x_norm2, H, grad + llb + mo.lora_agu_off, H, 1, 1.0f, dw_beta, stream, do_bench);
        if (st != CUBLAS_STATUS_SUCCESS) return st;
    }

    /* B5: W_o backward (incoming dx_mid in dx_buf_b) */
    if (fp8) {
        uint8_t *fp8_a = eng->fp8_work_buf(0);
        at_fp8::launch_reduce_amax_bf16(dx_buf_b, eng->fp8_scratch_amax(at_fp8::AT_FP8_SLOT_DY_O), (uint64_t)M * (uint64_t)H, stream);
        if (is_pretrain) {
            uint8_t *fp8_b = eng->fp8_work_buf(1);
            at_fp8::launch_transpose_quant<1, 1>(
                dx_buf_b, fp8_a, fp8_b, eng->fp8_scratch_amax(at_fp8::AT_FP8_SLOT_DY_O),
                eng->fp8_scratch_inv_scale(at_fp8::AT_FP8_SLOT_DY_O), eng->optim_state_ptr(), M, H, stream);
        } else {
            at_fp8::launch_quant_1d<1>(
                dx_buf_b, fp8_a, eng->fp8_scratch_amax(at_fp8::AT_FP8_SLOT_DY_O),
                eng->fp8_scratch_inv_scale(at_fp8::AT_FP8_SLOT_DY_O), eng->optim_state_ptr(), (uint64_t)M * (uint64_t)H, stream);
        }
        st = eng->lt.run_rowmajor_fp8_tn(
            M, qd, H, 1, fp8_a, eng->fp8_scratch_inv_scale(at_fp8::AT_FP8_SLOT_DY_O),
            eng->w_fp8_t_layer(l, mo.fp8_o_off), eng->fp8_w_inv_scale(l, 1),
            d_attn_o, 0, 1.0f, 0.0f, 0, stream);
    } else {
        st = eng->lt.run_rowmajor(M, qd, H, 0, dx_buf_b, H, 0, w_o, qd, d_attn_o, qd, 0, 1.0f, 0.0f, stream, do_bench);
    }
    if (st != CUBLAS_STATUS_SUCCESS) return st;
    if (is_pretrain) {
        if (fp8) {
            uint8_t *fp8_b = eng->fp8_work_buf(1);
            uint8_t *fp8_c = eng->fp8_work_buf(2);
            if (!ckpt_full) {
                at_fp8::launch_reduce_amax_bf16(attn_o, eng->fp8_scratch_amax(at_fp8::AT_FP8_SLOT_ATTN_O), (uint64_t)M * (uint64_t)qd, stream);
            }
            at_fp8::launch_transpose_quant<0, 0>(
                attn_o, nullptr, fp8_c, eng->fp8_scratch_amax(at_fp8::AT_FP8_SLOT_ATTN_O),
                eng->fp8_scratch_inv_scale(at_fp8::AT_FP8_SLOT_ATTN_O), eng->optim_state_ptr(), M, qd, stream);
            st = eng->lt.run_rowmajor_fp8_tn(
                H, qd, M, 1, fp8_b, eng->fp8_scratch_inv_scale(at_fp8::AT_FP8_SLOT_DY_O),
                fp8_c, eng->fp8_scratch_inv_scale(at_fp8::AT_FP8_SLOT_ATTN_O),
                grad + l2b + mo.layer_o_off, 1, 1.0f, dw_beta, 0, stream);
        } else {
            st = eng->lt.run_rowmajor(H, qd, M, 1, dx_buf_b, H, 0, attn_o, qd, grad + l2b + mo.layer_o_off, qd, 1, 1.0f, dw_beta, stream, do_bench);
        }
        if (st != CUBLAS_STATUS_SUCCESS) return st;
    } else {
        st = eng->lt.run_rowmajor(H, r, M, 1, dx_buf_b, H, 0, u_o, r, grad + llb + mo.lora_bo_off, r, 1, lscale, dw_beta, stream, do_bench);
        if (st != CUBLAS_STATUS_SUCCESS) return st;
        st = eng->lt.run_rowmajor(M, r, H, 0, dx_buf_b, H, 0, wl + llb + mo.lora_bo_off, r, lora_du, r, 0, lscale, 0.0f, stream, do_bench);
        if (st != CUBLAS_STATUS_SUCCESS) return st;
        st = eng->lt.run_rowmajor(r, qd, M, 1, lora_du, r, 0, attn_o, qd, grad + llb + mo.lora_ao_off, qd, 1, 1.0f, dw_beta, stream, do_bench);
        if (st != CUBLAS_STATUS_SUCCESS) return st;
        st = eng->lt.run_rowmajor(M, qd, r, 0, lora_du, r, 0, wl + llb + mo.lora_ao_off, qd, d_attn_o, qd, 0, 1.0f, 1.0f, stream, do_bench);
        if (st != CUBLAS_STATUS_SUCCESS) return st;
    }

    /* B6: FlashAttention-2 (sm_80) / FlashAttention-3 WGMMA (sm_90a) Backward */
    if (at_fa::at_fa2_launch_bwd(
            qkv, attn_o, d_attn_o, fa_m, fa_logl, fa_delta, dq_acc, dk_acc, dv_acc,
            c.batch_size, c.seq_len, nh, nkv, Dh, c.deterministic, (eng->use_sm90_fa3 & 2), stream) != cudaSuccess) {
        return CUBLAS_STATUS_EXECUTION_FAILED;
    }

    /* B7: FP32 RoPE transpose + optional FP32 QK-Norm backward + BF16 dQKV pack */
    if (!c.has_qk_norm) {
        at_kern::k_rope_bwd_pack_fast<<<dim3((unsigned int)M, 1u), 256, 0, stream>>>(
            dq_acc, dk_acc, dv_acc,
            eng->persist_ptr<float>(eng->pl.off_cos_tbl),
            eng->persist_ptr<float>(eng->pl.off_sin_tbl),
            dqkv, c.batch_size, c.seq_len, nh, nkv, Dh);
    } else {
        at_kern::AtQkNormBwdArgs qk{};
        qk.q_raw = q_raw; qk.k_raw = k_raw;
        qk.inv_q = inv_q; qk.inv_k = inv_k;
        qk.q_gamma = gqn; qk.k_gamma = gkn;
        const int need_qkn_grad = (c.has_qk_norm && is_pretrain) ? 1 : 0;
        const int k_part_off = (int)AT_RMS_BWD_CTAS * Dh;
        const int fit_both = (2 * Dh <= H) ? 1 : 0;
        qk.qn_part = need_qkn_grad ? rms_part : nullptr;
        qk.kn_part = (need_qkn_grad && fit_both) ? (rms_part + k_part_off) : nullptr;
        qk.has_qk_norm = c.has_qk_norm;

        at_kern::k_rope_bwd_qknorm_pack<<<AT_RMS_BWD_CTAS, 128, 0, stream>>>(
            dq_acc, dk_acc, dv_acc,
            eng->persist_ptr<float>(eng->pl.off_cos_tbl),
            eng->persist_ptr<float>(eng->pl.off_sin_tbl),
            qk, dqkv, c.batch_size, c.seq_len, nh, nkv, Dh);

        if (need_qkn_grad) {
            at_kern::k_rmsnorm_bwd_reduce_gamma<<<(Dh + 255) / 256, 256, 0, stream>>>(
                rms_part, grad + l1b + mo.layer_qn_off, (int)AT_RMS_BWD_CTAS, Dh, first_micro);
            if (fit_both) {
                at_kern::k_rmsnorm_bwd_reduce_gamma<<<(Dh + 255) / 256, 256, 0, stream>>>(
                    rms_part + k_part_off, grad + l1b + mo.layer_kn_off, (int)AT_RMS_BWD_CTAS, Dh, first_micro);
            } else {
                qk.qn_part = nullptr;
                qk.kn_part = rms_part;
                at_kern::k_rope_bwd_qknorm_pack<<<AT_RMS_BWD_CTAS, 128, 0, stream>>>(
                    dq_acc, dk_acc, dv_acc,
                    eng->persist_ptr<float>(eng->pl.off_cos_tbl),
                    eng->persist_ptr<float>(eng->pl.off_sin_tbl),
                    qk, dqkv, c.batch_size, c.seq_len, nh, nkv, Dh);
                at_kern::k_rmsnorm_bwd_reduce_gamma<<<(Dh + 255) / 256, 256, 0, stream>>>(
                    rms_part, grad + l1b + mo.layer_kn_off, (int)AT_RMS_BWD_CTAS, Dh, first_micro);
            }
        }
    }

    /* B8a: W_qkv dX (and LoRA dBq/dBk/dBv/lora_du/d_xnorm LoRA) - none read x_norm1 */
    if (fp8) {
        uint8_t *fp8_a = eng->fp8_work_buf(0);
        at_fp8::launch_reduce_amax_bf16(dqkv, eng->fp8_scratch_amax(at_fp8::AT_FP8_SLOT_DY_QKV), (uint64_t)M * (uint64_t)qkvd, stream);
        if (is_pretrain) {
            uint8_t *fp8_b = eng->fp8_work_buf(1);
            at_fp8::launch_transpose_quant<1, 1>(
                dqkv, fp8_a, fp8_b, eng->fp8_scratch_amax(at_fp8::AT_FP8_SLOT_DY_QKV),
                eng->fp8_scratch_inv_scale(at_fp8::AT_FP8_SLOT_DY_QKV), eng->optim_state_ptr(), M, qkvd, stream);
        } else {
            at_fp8::launch_quant_1d<1>(
                dqkv, fp8_a, eng->fp8_scratch_amax(at_fp8::AT_FP8_SLOT_DY_QKV),
                eng->fp8_scratch_inv_scale(at_fp8::AT_FP8_SLOT_DY_QKV), eng->optim_state_ptr(), (uint64_t)M * (uint64_t)qkvd, stream);
        }
        st = eng->lt.run_rowmajor_fp8_tn(
            M, H, qkvd, 1, fp8_a, eng->fp8_scratch_inv_scale(at_fp8::AT_FP8_SLOT_DY_QKV),
            eng->w_fp8_t_layer(l, mo.fp8_qkv_off), eng->fp8_w_inv_scale(l, 0),
            d_xnorm, 0, 1.0f, 0.0f, 0, stream);
    } else {
        st = eng->lt.run_rowmajor(M, H, qkvd, 0, dqkv, qkvd, 0, w_qkv, H, d_xnorm, H, 0, 1.0f, 0.0f, stream, do_bench);
    }
    if (st != CUBLAS_STATUS_SUCCESS) return st;
    if (!is_pretrain) {
        st = eng->lt.run_rowmajor(qd, r, M, 1, dqkv, qkvd, 0, u_qkv, 3 * r, grad + llb + mo.lora_bq_off, r, 1, lscale, dw_beta, stream, do_bench);
        if (st != CUBLAS_STATUS_SUCCESS) return st;
        st = eng->lt.run_rowmajor(kvd, r, M, 1, dqkv + qd, qkvd, 0, u_qkv + r, 3 * r, grad + llb + mo.lora_bk_off, r, 1, lscale, dw_beta, stream, do_bench);
        if (st != CUBLAS_STATUS_SUCCESS) return st;
        st = eng->lt.run_rowmajor(kvd, r, M, 1, dqkv + qd + kvd, qkvd, 0, u_qkv + 2 * r, 3 * r, grad + llb + mo.lora_bv_off, r, 1, lscale, dw_beta, stream, do_bench);
        if (st != CUBLAS_STATUS_SUCCESS) return st;

        st = eng->lt.run_rowmajor(M, r, qd, 0, dqkv, qkvd, 0, wl + llb + mo.lora_bq_off, r, lora_du, 3 * r, 0, lscale, 0.0f, stream, do_bench);
        if (st != CUBLAS_STATUS_SUCCESS) return st;
        st = eng->lt.run_rowmajor(M, r, kvd, 0, dqkv + qd, qkvd, 0, wl + llb + mo.lora_bk_off, r, lora_du + r, 3 * r, 0, lscale, 0.0f, stream, do_bench);
        if (st != CUBLAS_STATUS_SUCCESS) return st;
        st = eng->lt.run_rowmajor(M, r, kvd, 0, dqkv + qd + kvd, qkvd, 0, wl + llb + mo.lora_bv_off, r, lora_du + 2 * r, 3 * r, 0, lscale, 0.0f, stream, do_bench);
        if (st != CUBLAS_STATUS_SUCCESS) return st;

        st = eng->lt.run_rowmajor(M, H, 3 * r, 0, lora_du, 3 * r, 0, wl + llb + mo.lora_aqkv_off, H, d_xnorm, H, 0, 1.0f, 1.0f, stream, do_bench);
        if (st != CUBLAS_STATUS_SUCCESS) return st;
    }

    /* B9: RMSNorm 1 backward + Residual Fork 1 -> dx_buf_a (fuses x_norm1 reconstruction when !ckpt_full) */
    if (is_pretrain) {
        at_kern::k_rmsnorm_bwd_add<<<AT_RMS_BWD_CTAS, 512, 0, stream>>>(
            d_xnorm, dx_buf_b, x_in, inv1, g1, dx_buf_a, rms_part, (!ckpt_full ? x_norm1 : nullptr), M, H);
        at_kern::k_rmsnorm_bwd_reduce_gamma<<<(H + 255) / 256, 256, 0, stream>>>(
            rms_part, grad + l1b + mo.layer_g1_off, (int)AT_RMS_BWD_CTAS, H, first_micro);
    } else {
        at_kern::k_rmsnorm_bwd_add_nogamma<<<M, 256, 0, stream>>>(
            d_xnorm, dx_buf_b, x_in, inv1, g1, dx_buf_a, (!ckpt_full ? x_norm1 : nullptr), M, H);
    }

    /* B8b: W_qkv / LoRA A_qkv weight gradient using x_norm1 */
    if (is_pretrain) {
        if (fp8) {
            uint8_t *fp8_b = eng->fp8_work_buf(1);
            uint8_t *fp8_c = eng->fp8_work_buf(2);
            if (!ckpt_full) {
                at_fp8::launch_reduce_amax_bf16(x_norm1, eng->fp8_scratch_amax(xn1_slot), (uint64_t)M * (uint64_t)H, stream);
            }
            at_fp8::launch_transpose_quant<0, 0>(
                x_norm1, nullptr, fp8_c, eng->fp8_scratch_amax(xn1_slot),
                eng->fp8_scratch_inv_scale(xn1_slot), eng->optim_state_ptr(), M, H, stream);
            st = eng->lt.run_rowmajor_fp8_tn(
                qkvd, H, M, 1, fp8_b, eng->fp8_scratch_inv_scale(at_fp8::AT_FP8_SLOT_DY_QKV),
                fp8_c, eng->fp8_scratch_inv_scale(xn1_slot),
                grad + l2b + mo.layer_qkv_off, 1, 1.0f, dw_beta, 0, stream);
        } else {
            st = eng->lt.run_rowmajor(qkvd, H, M, 1, dqkv, qkvd, 0, x_norm1, H, grad + l2b + mo.layer_qkv_off, H, 1, 1.0f, dw_beta, stream, do_bench);
        }
        if (st != CUBLAS_STATUS_SUCCESS) return st;
    } else {
        st = eng->lt.run_rowmajor(3 * r, H, M, 1, lora_du, 3 * r, 0, x_norm1, H, grad + llb + mo.lora_aqkv_off, H, 1, 1.0f, dw_beta, stream, do_bench);
        if (st != CUBLAS_STATUS_SUCCESS) return st;
    }

    return CUBLAS_STATUS_SUCCESS;
}

/* Full microbatch forward + chunked loss + backward into stream */
static inline cublasStatus_t at_emit_microbatch(
    AtEngine *eng,
    int in_slot,
    int reset_window,
    int do_bench,
    cudaStream_t stream
) {
    const AtConfig &c = eng->cfg;
    const AtModelOffsets &mo = eng->mo;
    const int L = c.num_layers;
    const int M = (int)mo.M;
    const int H = c.hidden_size;
    const int V = c.vocab_size;
    const int V_pad = (int)mo.v_pad;
    const int C = (int)mo.chunk_rows;
    const int is_pretrain = (c.mode == AT_MODE_PRETRAIN) ? 1 : 0;
    const int is_grpo = (c.mode == AT_MODE_GRPO) ? 1 : 0;
    const int lora_active = !is_pretrain;
    const int save_ckpt_none = (c.ckpt_mode == AT_CKPT_NONE) ? 1 : 0;

    uint8_t *in_base = eng->in_slot_base(in_slot);
    const int32_t *d_ids = reinterpret_cast<const int32_t *>(in_base + eng->il.off_input_ids);
    const int32_t *d_tgts = reinterpret_cast<const int32_t *>(in_base + eng->il.off_targets);
    const float *d_lpo = is_grpo ? reinterpret_cast<const float *>(in_base + eng->il.off_lp_old) : nullptr;
    const float *d_adv = is_grpo ? reinterpret_cast<const float *>(in_base + eng->il.off_adv) : nullptr;
    const int32_t *d_runs = reinterpret_cast<const int32_t *>(in_base + eng->il.off_embed_runs);
    const at_kern::AtInputScalars *d_in_sc = reinterpret_cast<const at_kern::AtInputScalars *>(in_base + eng->il.off_scalars);

    const __nv_bfloat16 *wm = eng->w_model_bf16();
    const __nv_bfloat16 *w_emb = wm + mo.emb_off;
    const __nv_bfloat16 *w_lm  = wm + mo.lm_off;
    const __nv_bfloat16 *gamma_f = wm + mo.gamma_f_off;

    __nv_bfloat16 *h_L      = eng->persist_ptr<__nv_bfloat16>(eng->pl.off_h_L);
    __nv_bfloat16 *h_final  = eng->persist_ptr<__nv_bfloat16>(eng->pl.off_h_final);
    __nv_bfloat16 *dh_final = eng->persist_ptr<__nv_bfloat16>(eng->pl.off_dh_final);
    __nv_bfloat16 *dx_buf_a = eng->persist_ptr<__nv_bfloat16>(eng->pl.off_dx_buf_a);
    __nv_bfloat16 *dx_buf_b = eng->persist_ptr<__nv_bfloat16>(eng->pl.off_dx_buf_b);
    float *inv_rms_f        = eng->persist_ptr<float>(eng->pl.off_inv_rms_f);
    float *lp_ref           = is_grpo ? eng->persist_ptr<float>(eng->pl.off_lp_ref) : nullptr;
    float *row_metrics      = eng->persist_ptr<float>(eng->pl.off_row_metrics);
    double *win_accum       = eng->persist_ptr<double>(eng->pl.off_window_accum);
    at_kern::AtOptimStepState *state = eng->optim_state_ptr();

    if (reset_window) {
        at_kern::k_reset_window_state<<<1, 32, 0, stream>>>(win_accum, state);
        if (is_pretrain && !c.tie_word_embeddings) {
            /* Only untied w_emb accumulates via scatter-add; all other dW GEMMs overwrite on reset_window via beta=0 */
            if (cudaMemsetAsync(eng->grad_f32() + mo.emb_off, 0, (size_t)V * (size_t)H * sizeof(float), stream) != cudaSuccess) {
                return CUBLAS_STATUS_EXECUTION_FAILED;
            }
        }
    }

    cublasStatus_t st = CUBLAS_STATUS_SUCCESS;

    /* GRPO pi_ref no-grad pass (only when beta_kl > 0): ping-pong in dx_buf_a / dx_buf_b, NEVER touches A_ckpt! */
    if (is_grpo && c.grpo_beta_kl > 0.0f) {
        at_kern::k_embed_fwd<<<M, 256, 0, stream>>>(d_ids, w_emb, dx_buf_a, M, H);
        __nv_bfloat16 *lw_xn1 = eng->lw_ptr<__nv_bfloat16>(AT_LW_X_NORM1);
        float *lw_inv1 = eng->lw_ptr<float>(AT_LW_INV_RMS1);
        for (int l = 0; l < L; ++l) {
            const __nv_bfloat16 *xin = ((l & 1) == 0) ? dx_buf_a : dx_buf_b;
            __nv_bfloat16 *xout = (l == L - 1) ? h_L : (((l & 1) == 0) ? dx_buf_b : dx_buf_a);
            const __nv_bfloat16 *ng1 = (l + 1 < L) ? (wm + mo.nodecay_base + (uint64_t)(l + 1) * mo.layer_nodecay_stride + mo.layer_g1_off) : nullptr;
            st = at_emit_layer_fwd(eng, l, xin, xout, 0, 0, do_bench, stream, (l > 0 ? 1 : 0), ng1, ng1 ? lw_xn1 : nullptr, ng1 ? lw_inv1 : nullptr);
            if (st != CUBLAS_STATUS_SUCCESS) return st;
        }
        at_kern::k_rmsnorm_fwd<<<M, 256, 0, stream>>>(h_L, gamma_f, h_final, inv_rms_f, state, M, H, c.rms_eps, 1);
        float *logits_f32 = eng->hw_ptr<float>(AT_HW_LOGITS_C);
        for (int r0 = 0; r0 < M; r0 += C) {
            const int cur = (r0 + C <= M) ? C : (M - r0);
            st = eng->lt.run_rowmajor(cur, V, H, 0, h_final + (uint64_t)r0 * H, H, 1, w_lm, H, logits_f32, V_pad, 1, 1.0f, 0.0f, stream, do_bench);
            if (st != CUBLAS_STATUS_SUCCESS) return st;
            at_kern::k_chunked_logprob_only<<<cur, 512, 0, stream>>>(
                logits_f32, d_tgts, lp_ref, state, r0, cur, V, V_pad, c.ignore_index);
        }
    }

    /* Policy forward pass */
    __nv_bfloat16 *h0 = reinterpret_cast<__nv_bfloat16 *>(eng->ckpt_layer_base(0) + eng->cl.off_x_in);
    at_kern::k_embed_fwd<<<M, 256, 0, stream>>>(d_ids, w_emb, h0, M, H);
    {
        __nv_bfloat16 *lw_xn1 = eng->lw_ptr<__nv_bfloat16>(AT_LW_X_NORM1);
        float *lw_inv1 = eng->lw_ptr<float>(AT_LW_INV_RMS1);
        for (int l = 0; l < L; ++l) {
            const __nv_bfloat16 *xin = reinterpret_cast<const __nv_bfloat16 *>(eng->ckpt_layer_base(l) + eng->cl.off_x_in);
            __nv_bfloat16 *xout = (l == L - 1) ? h_L : reinterpret_cast<__nv_bfloat16 *>(eng->ckpt_layer_base(l + 1) + eng->cl.off_x_in);
            const __nv_bfloat16 *ng1 = (l + 1 < L) ? (wm + mo.nodecay_base + (uint64_t)(l + 1) * mo.layer_nodecay_stride + mo.layer_g1_off) : nullptr;
            float *ninv1 = ng1 ? (save_ckpt_none ? reinterpret_cast<float *>(eng->ckpt_layer_base(l + 1) + eng->cl.off_inv_rms1) : lw_inv1) : nullptr;
            st = at_emit_layer_fwd(eng, l, xin, xout, lora_active, save_ckpt_none, do_bench, stream, (l > 0 ? 1 : 0), ng1, ng1 ? lw_xn1 : nullptr, ninv1);
            if (st != CUBLAS_STATUS_SUCCESS) return st;
        }
    }

    /* Final RMSNorm with all-row nonfinite check on h_L */
    at_kern::k_rmsnorm_fwd<<<M, 256, 0, stream>>>(h_L, gamma_f, h_final, inv_rms_f, state, M, H, c.rms_eps, 1);

    /* Chunked LM head + Loss + Backward */
    for (int r0 = 0; r0 < M; r0 += C) {
        const int cur = (r0 + C <= M) ? C : (M - r0);
        const __nv_bfloat16 *hf_c = h_final + (uint64_t)r0 * H;
        __nv_bfloat16 *dhf_c = dh_final + (uint64_t)r0 * H;
        __nv_bfloat16 *dlogits_bf16 = nullptr;

        if (is_grpo) {
            float *logits_f32 = eng->hw_ptr<float>(AT_HW_LOGITS_C);
            dlogits_bf16 = eng->hw_ptr<__nv_bfloat16>(AT_HW_DLOGITS_C);
            st = eng->lt.run_rowmajor(cur, V, H, 0, hf_c, H, 1, w_lm, H, logits_f32, V_pad, 1, 1.0f, 0.0f, stream, do_bench);
            if (st != CUBLAS_STATUS_SUCCESS) return st;
            at_kern::k_chunked_grpo_fwd_bwd<<<cur, 512, 0, stream>>>(
                logits_f32, dlogits_bf16, d_tgts, d_lpo, d_adv,
                (c.grpo_beta_kl > 0.0f) ? lp_ref : nullptr,
                d_in_sc, row_metrics, state,
                r0, cur, V, V_pad, c.ignore_index, c.grpo_clip_eps, c.grpo_beta_kl);
        } else {
            dlogits_bf16 = eng->hw_ptr<__nv_bfloat16>(AT_HW_LOGITS_C);
            st = eng->lt.run_rowmajor(cur, V, H, 0, hf_c, H, 1, w_lm, H, dlogits_bf16, V_pad, 0, 1.0f, 0.0f, stream, do_bench);
            if (st != CUBLAS_STATUS_SUCCESS) return st;
            at_kern::k_chunked_xent_zloss_fwd_bwd<<<cur, 512, 0, stream>>>(
                dlogits_bf16, d_tgts, d_in_sc, row_metrics, state,
                r0, cur, V, V_pad, c.ignore_index, c.z_loss_coef);
        }

        /* dh_final_c = dlogits_c @ W_lm */
        st = eng->lt.run_rowmajor(cur, H, V, 0, dlogits_bf16, V_pad, 0, w_lm, H, dhf_c, H, 0, 1.0f, 0.0f, stream, do_bench);
        if (st != CUBLAS_STATUS_SUCCESS) return st;

        /* dW_lm += dlogits_c^T @ h_final_c (only in PRETRAIN; overwrite on first microbatch chunk 0) */
        if (is_pretrain) {
            const float lm_beta = (reset_window && r0 == 0) ? 0.0f : 1.0f;
            st = eng->lt.run_rowmajor(V, H, cur, 1, dlogits_bf16, V_pad, 0, hf_c, H, eng->grad_f32() + mo.lm_off, H, 1, 1.0f, lm_beta, stream, do_bench);
            if (st != CUBLAS_STATUS_SUCCESS) return st;
        }
    }

    /* Fixed-order FP64 window metrics accumulation */
    at_kern::k_reduce_row_metrics<<<1, 256, 0, stream>>>(row_metrics, win_accum, M);

    /* Final RMSNorm backward -> writes dh_L directly into A_persist.dx_buf_a */
    float *rms_part = eng->lw_ptr<float>(AT_LW_RMS_PART);
    if (is_pretrain) {
        at_kern::k_rmsnorm_bwd_add<<<AT_RMS_BWD_CTAS, 512, 0, stream>>>(
            dh_final, nullptr, h_L, inv_rms_f, gamma_f, dx_buf_a, rms_part, nullptr, M, H);
        at_kern::k_rmsnorm_bwd_reduce_gamma<<<(H + 255) / 256, 256, 0, stream>>>(
            rms_part, eng->grad_f32() + mo.gamma_f_off, (int)AT_RMS_BWD_CTAS, H, reset_window);
    } else {
        at_kern::k_rmsnorm_bwd_add_nogamma<<<M, 256, 0, stream>>>(
            dh_final, nullptr, h_L, inv_rms_f, gamma_f, dx_buf_a, nullptr, M, H);
    }

    /* Reverse layer loop L-1 .. 0 */
    for (int l = L - 1; l >= 0; --l) {
        st = at_emit_layer_bwd(eng, l, reset_window, do_bench, stream);
        if (st != CUBLAS_STATUS_SUCCESS) return st;
    }

    /* Embedding backward (PRETRAIN only) */
    if (is_pretrain) {
        if (c.deterministic) {
            at_kern::k_embed_bwd_sorted<<<AT_EMBED_BWD_CTAS, 256, 0, stream>>>(
                d_runs, dx_buf_a, eng->grad_f32() + mo.emb_off, H);
        } else {
            at_kern::k_embed_bwd_atomic<<<M, 256, 0, stream>>>(
                d_ids, dx_buf_a, eng->grad_f32() + mo.emb_off, M, H);
        }
    }

    return CUBLAS_STATUS_SUCCESS;
}

/* 4-launch atomic all-or-nothing AdamW + async D2H into PinnedOut[out_slot] */
static inline cudaError_t at_emit_optimizer(
    AtEngine *eng,
    int out_slot,
    const at_kern::AtOptimScalars *d_opt_sc,
    cudaStream_t stream
) {
    const AtConfig &c = eng->cfg;
    const uint64_t n_decay = eng->plan.n_decay_elems;
    const uint64_t n_train = eng->plan.n_train_elems;
    double *norm_parts = eng->persist_ptr<double>(eng->pl.off_norm_partials);
    double *win_accum = eng->persist_ptr<double>(eng->pl.off_window_accum);
    at_kern::AtOptimStepState *state = eng->optim_state_ptr();
    at_kern::AtDeviceOutputSlot *d_out = eng->out_slot_ptr(out_slot);

    const uint64_t n4 = n_train >> 2;
    const uint64_t grid_n = std::min<uint64_t>((n4 + 255ULL) / 256ULL, 4096ULL);

    at_kern::k_flat_grad_norm_part<<<AT_NORM_PART_CTAS, 512, 0, stream>>>(
        eng->grad_f32(), norm_parts, state, n_train);

    at_kern::k_flat_grad_norm_finish<<<1, 32, 0, stream>>>(
        norm_parts, win_accum, d_opt_sc, state, d_out,
        c.mode, c.max_grad_norm, c.weight_decay, c.adam_beta1, c.adam_beta2, c.adam_eps);

    at_kern::k_flat_adamw_validate<<<(unsigned int)grid_n, 256, 0, stream>>>(
        eng->w_master_f32(), eng->grad_f32(), eng->adam_m_f32(), eng->adam_v_f32(),
        d_opt_sc, state, n_decay, n_train,
        c.weight_decay, c.adam_beta1, c.adam_beta2, c.adam_eps);
    {
        /* Verify validation kernel launched before enqueueing commit (eager mode; capture checks at EndCapture) */
        cudaStreamCaptureStatus cap_st = cudaStreamCaptureStatusNone;
        if (cudaStreamIsCapturing(stream, &cap_st) != cudaSuccess || cap_st == cudaStreamCaptureStatusNone) {
            cudaError_t ve = cudaGetLastError();
            if (ve != cudaSuccess) return ve;
        }
    }

    at_kern::k_flat_adamw_commit<<<(unsigned int)grid_n, 256, 0, stream>>>(
        eng->w_train_bf16(), eng->w_master_f32(), eng->grad_f32(),
        eng->adam_m_f32(), eng->adam_v_f32(),
        d_opt_sc, state, d_out, n_decay, n_train,
        c.weight_decay, c.adam_beta1, c.adam_beta2, c.adam_eps);

    /* Refresh pre-quantized FP8 forward/transposed weight caches after Pretrain weight update.
     * Frozen LoRA/GRPO base weights never change during training steps -> 0.0 ms overhead. */
    if (c.use_fp8 && c.mode == AT_MODE_PRETRAIN) {
        at_refresh_fp8_weights(eng, stream);
    }

    return cudaMemcpyAsync(
        eng->pinned_out[out_slot], d_out, sizeof(at_kern::AtDeviceOutputSlot),
        cudaMemcpyDeviceToHost, stream);
}

/* Host helper: O(M) 2-pass 16-bit LSD radix sort using preallocated engine scratch (zero per-step alloc) */
static inline void at_build_embed_runs(AtEngine *eng, const int32_t *ids, int M, int32_t *out_runs) {
    uint64_t *a = eng->radix_a.data();
    uint64_t *b = eng->radix_b.data();
    uint32_t *cnt = eng->radix_cnt.data();

    /* Pack (token_id << 32) | pos; ascending pos is preserved by stability of LSD radix sort! */
    for (int i = 0; i < M; ++i) {
        a[i] = ((uint64_t)(uint32_t)ids[i] << 32) | (uint64_t)(uint32_t)i;
    }

    /* Pass 1: low 16 bits of token_id */
    std::memset(cnt, 0, 65536u * sizeof(uint32_t));
    for (int i = 0; i < M; ++i) cnt[(a[i] >> 32) & 0xffffu]++;
    uint32_t sum = 0u;
    for (uint32_t k = 0; k < 65536u; ++k) { uint32_t c = cnt[k]; cnt[k] = sum; sum += c; }
    for (int i = 0; i < M; ++i) b[cnt[(a[i] >> 32) & 0xffffu]++] = a[i];

    /* Pass 2: high 16 bits of token_id */
    std::memset(cnt, 0, 65536u * sizeof(uint32_t));
    for (int i = 0; i < M; ++i) cnt[(b[i] >> 48) & 0xffffu]++;
    sum = 0u;
    for (uint32_t k = 0; k < 65536u; ++k) { uint32_t c = cnt[k]; cnt[k] = sum; sum += c; }
    for (int i = 0; i < M; ++i) a[cnt[(b[i] >> 48) & 0xffffu]++] = b[i];

    int n_unique = 0;
    for (int i = 0; i < M; ++i) {
        if (i == 0 || (a[i] >> 32) != (a[i - 1] >> 32)) ++n_unique;
    }
    out_runs[0] = n_unique;
    int32_t *unique_tok = out_runs + 1;
    int32_t *run_offs = out_runs + 1 + n_unique;
    int32_t *sorted_pos = out_runs + 2 + 2 * n_unique;

    int u = 0;
    for (int i = 0; i < M; ++i) {
        if (i == 0 || (a[i] >> 32) != (a[i - 1] >> 32)) {
            unique_tok[u] = (int32_t)(a[i] >> 32);
            run_offs[u] = i;
            ++u;
        }
        sorted_pos[i] = (int32_t)(a[i] & 0xffffffffULL);
    }
    run_offs[n_unique] = M;
}

static inline void at_populate_metrics_from_slot(const at_kern::AtDeviceOutputSlot *slot, AtStepMetrics *dst) {
    dst->loss = slot->loss;
    dst->z_loss = slot->z_loss;
    dst->kl_mean = slot->kl_mean;
    dst->clip_frac = slot->clip_frac;
    dst->grad_norm = slot->grad_norm;
    dst->window_id = slot->window_id;
    dst->optim_step = slot->optim_step;
    dst->valid_tokens = slot->valid_tokens;
    dst->found_nonfinite = slot->found_nonfinite;
    dst->step_skipped = slot->step_skipped;
    dst->metrics_valid = slot->metrics_valid;
    dst->_pad = 0u;
}

#endif /* ALIEN_TRAIN_ENGINE_STEP_CUH */
