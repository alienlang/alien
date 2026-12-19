#ifndef ALIEN_TRAIN_ARENA_MANIFEST_H
#define ALIEN_TRAIN_ARENA_MANIFEST_H

#include "alien_train_cuda.h"

#include <limits.h>
#include <math.h>
#include <string.h>

#ifdef __cplusplus
extern "C" {
#endif

/* Overflow-checked integer arithmetic helpers */
static inline int at_add_u64(uint64_t a, uint64_t b, uint64_t *out) {
    if (a > UINT64_MAX - b) return 0;
    *out = a + b;
    return 1;
}

static inline int at_mul_u64(uint64_t a, uint64_t b, uint64_t *out) {
    if (a != 0 && b > UINT64_MAX / a) return 0;
    *out = a * b;
    return 1;
}

static inline int at_align_up_u64(uint64_t n, uint64_t align, uint64_t *out) {
    uint64_t tmp = 0;
    if (!at_add_u64(n, align - 1u, &tmp)) return 0;
    *out = (tmp / align) * align;
    return 1;
}

static inline int at_align128_u64(uint64_t n, uint64_t *out) {
    return at_align_up_u64(n, (uint64_t)AT_ALIGN_ELEMS, out);
}

static inline int at_align256_u64(uint64_t n, uint64_t *out) {
    return at_align_up_u64(n, (uint64_t)AT_ALIGN_BYTES, out);
}

static inline int at_carve_u64(uint64_t *cursor, uint64_t raw_sz, uint64_t *out_off, uint64_t *out_sz) {
    uint64_t aligned_sz = 0;
    uint64_t next_cur = 0;
    if (!at_align256_u64(raw_sz, &aligned_sz)) return 0;
    if (!at_add_u64(*cursor, aligned_sz, &next_cur)) return 0;
    *out_off = *cursor;
    *out_sz = aligned_sz;
    *cursor = next_cur;
    return 1;
}

static inline int at_is_finite_f32(float x) {
    return isfinite(x) ? 1 : 0;
}

/* Detailed per-tensor flat element offsets (in elements, each aligned to 128) */
typedef struct AtModelOffsets {
    /* Base model tensor offsets (in W_bf16/W_master/G/O_m/O_v for PRETRAIN, or in W_base for LORA/GRPO) */
    uint64_t emb_off;
    uint64_t lm_off;           /* equals emb_off when tied */
    uint64_t layer_qkv_off;    /* per-layer stride inside decay block */
    uint64_t layer_o_off;
    uint64_t layer_gu_off;
    uint64_t layer_down_off;
    uint64_t layer_decay_stride;
    uint64_t layers_decay_base;

    /* 1D RMSNorm offsets (inside nodecay block for PRETRAIN, or after base 2D block for LORA/GRPO) */
    uint64_t nodecay_base;
    uint64_t layer_g1_off;
    uint64_t layer_g2_off;
    uint64_t layer_qn_off;
    uint64_t layer_kn_off;
    uint64_t layer_nodecay_stride;
    uint64_t gamma_f_off;

    /* Trainable LoRA offsets (inside W_bf16/W_master/G/O_m/O_v when mode != PRETRAIN) */
    uint64_t lora_layer_stride;
    uint64_t lora_aqkv_off;    /* [3r, H] */
    uint64_t lora_bq_off;      /* [q_dim, r] */
    uint64_t lora_bk_off;      /* [kv_dim, r] */
    uint64_t lora_bv_off;      /* [kv_dim, r] */
    uint64_t lora_ao_off;      /* [r, q_dim] */
    uint64_t lora_bo_off;      /* [H, r] */
    uint64_t lora_agu_off;     /* [2r, H] */
    uint64_t lora_bg_off;      /* [I, r] */
    uint64_t lora_bu_off;      /* [I, r] */
    uint64_t lora_adown_off;   /* [r, I] */
    uint64_t lora_bdown_off;   /* [H, r] */

    /* Derived dimensions */
    uint64_t M;
    uint64_t q_dim;
    uint64_t kv_dim;
    uint64_t qkv_dim;
    uint64_t v_pad;
    uint64_t chunk_rows;

    /* Per-layer FP8 256B-aligned weight byte offsets and activation staging stride (0 when !use_fp8) */
    uint64_t fp8_qkv_off;
    uint64_t fp8_o_off;
    uint64_t fp8_gu_off;
    uint64_t fp8_down_off;
    uint64_t fp8_layer_stride;
    uint64_t fp8_act_buf_bytes;
} AtModelOffsets;

/* Sub-layout inside A_persist (byte offsets relative to plan->off_persist) */
typedef struct AtPersistLayout {
    uint64_t off_h_L;
    uint64_t off_h_final;
    uint64_t off_dh_final;
    uint64_t off_dx_buf_a;
    uint64_t off_dx_buf_b;
    uint64_t off_inv_rms_f;
    uint64_t off_lp_ref;
    uint64_t off_row_metrics;
    uint64_t off_cos_tbl;
    uint64_t off_sin_tbl;
    uint64_t off_window_accum;   /* [8] double */
    uint64_t off_optim_sc0;      /* slot 0 optim scalar */
    uint64_t off_optim_sc1;      /* slot 1 optim scalar */
    uint64_t off_optim_state;    /* OptimStepState */
    uint64_t off_norm_partials;  /* [256] double */
    uint64_t total_bytes;
} AtPersistLayout;

/* Sub-layout inside one A_ckpt layer entry (byte offsets relative to layer start) */
typedef struct AtCkptLayerLayout {
    uint64_t off_x_in;
    uint64_t off_x_mid;
    uint64_t off_inv_rms1;
    uint64_t off_inv_rms2;
    uint64_t off_qkv;
    uint64_t off_attn_o;
    uint64_t off_fa_m;
    uint64_t off_fa_logl;
    uint64_t off_gu;
    uint64_t off_q_raw;
    uint64_t off_k_raw;
    uint64_t off_inv_q;
    uint64_t off_inv_k;
    uint64_t off_u_qkv;
    uint64_t off_u_o;
    uint64_t off_u_gu;
    uint64_t off_u_down;
    uint64_t layer_bytes;
} AtCkptLayerLayout;

/* Sub-layout inside one InputSlot (byte offsets relative to slot start) */
typedef struct AtInputSlotLayout {
    uint64_t off_input_ids;   /* M * 4 */
    uint64_t off_targets;     /* M * 4 */
    uint64_t off_lp_old;      /* GRPO: M * 4, else 0 */
    uint64_t off_adv;         /* GRPO: M * 4, else 0 */
    uint64_t off_embed_runs;  /* (3*M + 2) * 4 */
    uint64_t off_scalars;     /* 256 B */
    uint64_t total_bytes;
} AtInputSlotLayout;

static inline int32_t at_validate_config(const AtConfig *cfg) {
    if (!cfg) return AT_ERR_INVALID_ARG;
    if (cfg->abi_version != AT_ABI_VERSION || cfg->struct_size != (uint32_t)sizeof(AtConfig)) {
        return AT_ERR_ABI_MISMATCH;
    }
    if (cfg->mode != AT_MODE_PRETRAIN && cfg->mode != AT_MODE_LORA_SFT && cfg->mode != AT_MODE_GRPO) {
        return AT_ERR_INVALID_ARG;
    }
    if (cfg->device_id < 0) return AT_ERR_INVALID_ARG;
    if (cfg->num_layers < 1 || cfg->num_layers > 256) return AT_ERR_INVALID_ARG;
    if (cfg->hidden_size < 64 || cfg->hidden_size > 8192 || (cfg->hidden_size % 8) != 0) {
        return AT_ERR_INVALID_ARG;
    }
    if (cfg->intermediate_size < 8 || (cfg->intermediate_size % 8) != 0) return AT_ERR_INVALID_ARG;
    if ((uint64_t)cfg->intermediate_size * 2u > (uint64_t)INT32_MAX) return AT_ERR_BOUNDS;
    if (cfg->head_dim != 64 && cfg->head_dim != 128) return AT_ERR_UNSUPPORTED;
    if (cfg->num_heads < 1 || cfg->num_kv_heads < 1 || (cfg->num_heads % cfg->num_kv_heads) != 0) {
        return AT_ERR_INVALID_ARG;
    }
    if (cfg->vocab_size < 1) return AT_ERR_INVALID_ARG;
    uint64_t v_pad_chk = 0;
    if (!at_align128_u64((uint64_t)cfg->vocab_size, &v_pad_chk) || v_pad_chk > (uint64_t)INT32_MAX) {
        return AT_ERR_BOUNDS;
    }
    if (cfg->has_qk_norm != 0 && cfg->has_qk_norm != 1) return AT_ERR_INVALID_ARG;
    if (cfg->tie_word_embeddings != 0 && cfg->tie_word_embeddings != 1) return AT_ERR_INVALID_ARG;
    if (cfg->batch_size < 1 || cfg->seq_len < 1 || cfg->grad_accum_steps < 1) return AT_ERR_INVALID_ARG;

    uint64_t M = 0, K_M = 0, bnhT = 0, qd_chk = 0, kvd_chk = 0, qkvd_chk = 0;
    if (!at_mul_u64((uint64_t)cfg->batch_size, (uint64_t)cfg->seq_len, &M)) return AT_ERR_BOUNDS;
    if (!at_mul_u64(M, (uint64_t)cfg->grad_accum_steps, &K_M)) return AT_ERR_BOUNDS;
    if (!at_mul_u64(M, (uint64_t)cfg->num_heads, &bnhT)) return AT_ERR_BOUNDS;
    if (!at_mul_u64((uint64_t)cfg->num_heads, (uint64_t)cfg->head_dim, &qd_chk)) return AT_ERR_BOUNDS;
    if (!at_mul_u64((uint64_t)cfg->num_kv_heads, (uint64_t)cfg->head_dim, &kvd_chk)) return AT_ERR_BOUNDS;
    if (!at_add_u64(qd_chk, 2u * kvd_chk, &qkvd_chk)) return AT_ERR_BOUNDS;
    if (M > (uint64_t)INT32_MAX || K_M > (uint64_t)INT32_MAX ||
        bnhT > (uint64_t)INT32_MAX || qkvd_chk > (uint64_t)INT32_MAX) {
        return AT_ERR_BOUNDS;
    }
    /* Bound CUDA gridDim.y (<= 65535) for FlashAttention-2 (64-row tiles) and SwiGLU (2048-col tiles),
     * plus QK-Norm launch extent M * (nh + nkv) <= INT32_MAX */
    const uint64_t fa_grid_y = ((uint64_t)cfg->seq_len + 63u) / 64u;
    const uint64_t swiglu_grid_y = (((uint64_t)cfg->intermediate_size / 8u) + 255u) / 256u;
    uint64_t bnkv_chk = 0, qkn_grid_x = 0;
    if (!at_mul_u64((uint64_t)cfg->batch_size, (uint64_t)cfg->num_kv_heads, &bnkv_chk)) return AT_ERR_BOUNDS;
    if (!at_mul_u64(M, (uint64_t)cfg->num_heads + (uint64_t)cfg->num_kv_heads, &qkn_grid_x)) return AT_ERR_BOUNDS;
    if (fa_grid_y > 65535u || swiglu_grid_y > 65535u ||
        bnkv_chk > (uint64_t)INT32_MAX || qkn_grid_x > (uint64_t)INT32_MAX) {
        return AT_ERR_BOUNDS;
    }

    if (cfg->ckpt_mode != AT_CKPT_NONE && cfg->ckpt_mode != AT_CKPT_FULL_LAYER) return AT_ERR_INVALID_ARG;
    if (cfg->use_cuda_graph != 0 && cfg->use_cuda_graph != 1) return AT_ERR_INVALID_ARG;
    if (cfg->deterministic != 0 && cfg->deterministic != 1) return AT_ERR_INVALID_ARG;
    if (cfg->use_fp8 != 0 && cfg->use_fp8 != 1) return AT_ERR_INVALID_ARG;
    if (cfg->use_fp8) {
        if ((cfg->hidden_size % 16) != 0 || (cfg->intermediate_size % 16) != 0 ||
            (M % 16u) != 0u || (qd_chk % 16u) != 0u || (kvd_chk % 16u) != 0u) {
            return AT_ERR_UNSUPPORTED;
        }
    }
    if (cfg->rope_scale_type != AT_ROPE_NEOX && cfg->rope_scale_type != AT_ROPE_LLAMA3_SMOOTH) {
        return AT_ERR_UNSUPPORTED;
    }
    if (cfg->rope_scale_type == AT_ROPE_LLAMA3_SMOOTH) {
        if (cfg->rope_orig_max_pos < 1 || !at_is_finite_f32(cfg->rope_factor) || cfg->rope_factor <= 0.0f ||
            !at_is_finite_f32(cfg->rope_low_freq_fac) || cfg->rope_low_freq_fac <= 0.0f ||
            !at_is_finite_f32(cfg->rope_high_freq_fac) || cfg->rope_high_freq_fac <= cfg->rope_low_freq_fac) {
            return AT_ERR_INVALID_ARG;
        }
    }
    if (!at_is_finite_f32(cfg->rms_eps) || cfg->rms_eps <= 0.0f) return AT_ERR_INVALID_ARG;
    if (!at_is_finite_f32(cfg->rope_theta) || cfg->rope_theta <= 0.0f) return AT_ERR_INVALID_ARG;
    if (!at_is_finite_f32(cfg->z_loss_coef) || cfg->z_loss_coef < 0.0f) return AT_ERR_INVALID_ARG;

    if (cfg->mode == AT_MODE_PRETRAIN) {
        if (cfg->lora_rank != 0) return AT_ERR_INVALID_ARG;
    } else {
        if (cfg->lora_rank != 8 && cfg->lora_rank != 16 && cfg->lora_rank != 32 && cfg->lora_rank != 64) {
            return AT_ERR_UNSUPPORTED;
        }
        if (!at_is_finite_f32(cfg->lora_alpha) || cfg->lora_alpha < 0.0f) return AT_ERR_INVALID_ARG;
    }

    if (cfg->mode == AT_MODE_GRPO) {
        if (cfg->grpo_prompts < 1 || cfg->grpo_group_size < 2) return AT_ERR_INVALID_ARG;
        uint64_t pg = 0;
        if (!at_mul_u64((uint64_t)cfg->grpo_prompts, (uint64_t)cfg->grpo_group_size, &pg) ||
            pg != (uint64_t)cfg->batch_size) {
            return AT_ERR_INVALID_ARG;
        }
        if (!at_is_finite_f32(cfg->grpo_clip_eps) || cfg->grpo_clip_eps < 0.0f || cfg->grpo_clip_eps >= 1.0f) {
            return AT_ERR_INVALID_ARG;
        }
        if (!at_is_finite_f32(cfg->grpo_beta_kl) || cfg->grpo_beta_kl < 0.0f) return AT_ERR_INVALID_ARG;
    }

    /* Optimizer hyperparameter validation */
    if (!at_is_finite_f32(cfg->adam_beta1) || cfg->adam_beta1 < 0.0f || cfg->adam_beta1 >= 1.0f) {
        return AT_ERR_INVALID_ARG;
    }
    if (!at_is_finite_f32(cfg->adam_beta2) || cfg->adam_beta2 < 0.0f || cfg->adam_beta2 >= 1.0f) {
        return AT_ERR_INVALID_ARG;
    }
    if (!at_is_finite_f32(cfg->adam_eps) || cfg->adam_eps <= 0.0f) return AT_ERR_INVALID_ARG;
    if (!at_is_finite_f32(cfg->weight_decay) || cfg->weight_decay < 0.0f) return AT_ERR_INVALID_ARG;
    if (!at_is_finite_f32(cfg->max_grad_norm) || cfg->max_grad_norm < 0.0f) return AT_ERR_INVALID_ARG;

    if (cfg->chunk_rows < 0) return AT_ERR_INVALID_ARG;

    return AT_OK;
}

static inline int32_t at_compute_sublayouts(
    const AtConfig *cfg,
    AtModelOffsets *mo,
    AtPersistLayout *pl,
    AtCkptLayerLayout *cl,
    AtInputSlotLayout *il,
    uint64_t *out_n_decay,
    uint64_t *out_n_nodecay,
    uint64_t *out_n_train,
    uint64_t *out_n_base
) {
    int32_t rc = at_validate_config(cfg);
    if (rc != AT_OK) return rc;

    memset(mo, 0, sizeof(*mo));
    memset(pl, 0, sizeof(*pl));
    memset(cl, 0, sizeof(*cl));
    memset(il, 0, sizeof(*il));

    const uint64_t L   = (uint64_t)cfg->num_layers;
    const uint64_t H   = (uint64_t)cfg->hidden_size;
    const uint64_t I   = (uint64_t)cfg->intermediate_size;
    const uint64_t nh  = (uint64_t)cfg->num_heads;
    const uint64_t nkv = (uint64_t)cfg->num_kv_heads;
    const uint64_t Dh  = (uint64_t)cfg->head_dim;
    const uint64_t V   = (uint64_t)cfg->vocab_size;
    const uint64_t B   = (uint64_t)cfg->batch_size;
    const uint64_t T   = (uint64_t)cfg->seq_len;
    const uint64_t r   = (uint64_t)cfg->lora_rank;

    uint64_t M = 0, q_dim = 0, kv_dim = 0, qkv_dim = 0, v_pad = 0;
    if (!at_mul_u64(B, T, &M)) return AT_ERR_BOUNDS;
    if (!at_mul_u64(nh, Dh, &q_dim)) return AT_ERR_BOUNDS;
    if (!at_mul_u64(nkv, Dh, &kv_dim)) return AT_ERR_BOUNDS;
    if (!at_add_u64(q_dim, 2u * kv_dim, &qkv_dim)) return AT_ERR_BOUNDS;
    if (!at_align128_u64(V, &v_pad)) return AT_ERR_BOUNDS;

    uint64_t default_c = (cfg->mode == AT_MODE_GRPO) ? 512u : 1024u;
    uint64_t C = (cfg->chunk_rows > 0) ? (uint64_t)cfg->chunk_rows : default_c;
    if (C > M) C = M;

    mo->M = M;
    mo->q_dim = q_dim;
    mo->kv_dim = kv_dim;
    mo->qkv_dim = qkv_dim;
    mo->v_pad = v_pad;
    mo->chunk_rows = C;

    if (cfg->use_fp8) {
        uint64_t b_qkv = 0, b_o = 0, b_gu = 0, b_down = 0, fp8_cur = 0, fp8_tmp = 0;
        if (!at_mul_u64(qkv_dim, H, &fp8_tmp) || !at_align256_u64(fp8_tmp, &b_qkv)) return AT_ERR_BOUNDS;
        if (!at_mul_u64(H, q_dim, &fp8_tmp) || !at_align256_u64(fp8_tmp, &b_o)) return AT_ERR_BOUNDS;
        if (!at_mul_u64(2u * I, H, &fp8_tmp) || !at_align256_u64(fp8_tmp, &b_gu)) return AT_ERR_BOUNDS;
        if (!at_mul_u64(H, I, &fp8_tmp) || !at_align256_u64(fp8_tmp, &b_down)) return AT_ERR_BOUNDS;
        mo->fp8_qkv_off = fp8_cur;
        if (!at_add_u64(fp8_cur, b_qkv, &fp8_cur)) return AT_ERR_BOUNDS;
        mo->fp8_o_off = fp8_cur;
        if (!at_add_u64(fp8_cur, b_o, &fp8_cur)) return AT_ERR_BOUNDS;
        mo->fp8_gu_off = fp8_cur;
        if (!at_add_u64(fp8_cur, b_gu, &fp8_cur)) return AT_ERR_BOUNDS;
        mo->fp8_down_off = fp8_cur;
        if (!at_add_u64(fp8_cur, b_down, &fp8_cur)) return AT_ERR_BOUNDS;
        mo->fp8_layer_stride = fp8_cur;

        uint64_t max_d = H;
        if (qkv_dim > max_d) max_d = qkv_dim;
        if (2u * I > max_d) max_d = 2u * I;
        if (!at_mul_u64(M, max_d, &fp8_tmp) || !at_align256_u64(fp8_tmp, &mo->fp8_act_buf_bytes)) return AT_ERR_BOUNDS;
    }

    /* Base model tensor counts (128-element padded) */
    uint64_t e_emb = 0, e_qkv = 0, e_o = 0, e_gu = 0, e_down = 0;
    uint64_t tmp = 0;
    if (!at_mul_u64(V, H, &tmp) || !at_align128_u64(tmp, &e_emb)) return AT_ERR_BOUNDS;
    if (!at_mul_u64(qkv_dim, H, &tmp) || !at_align128_u64(tmp, &e_qkv)) return AT_ERR_BOUNDS;
    if (!at_mul_u64(H, q_dim, &tmp) || !at_align128_u64(tmp, &e_o)) return AT_ERR_BOUNDS;
    if (!at_mul_u64(2u * I, H, &tmp) || !at_align128_u64(tmp, &e_gu)) return AT_ERR_BOUNDS;
    if (!at_mul_u64(H, I, &tmp) || !at_align128_u64(tmp, &e_down)) return AT_ERR_BOUNDS;

    uint64_t layer_2d_stride = 0;
    mo->layer_qkv_off = 0;
    if (!at_add_u64(layer_2d_stride, e_qkv, &layer_2d_stride)) return AT_ERR_BOUNDS;
    mo->layer_o_off = layer_2d_stride;
    if (!at_add_u64(layer_2d_stride, e_o, &layer_2d_stride)) return AT_ERR_BOUNDS;
    mo->layer_gu_off = layer_2d_stride;
    if (!at_add_u64(layer_2d_stride, e_gu, &layer_2d_stride)) return AT_ERR_BOUNDS;
    mo->layer_down_off = layer_2d_stride;
    if (!at_add_u64(layer_2d_stride, e_down, &layer_2d_stride)) return AT_ERR_BOUNDS;
    mo->layer_decay_stride = layer_2d_stride;

    uint64_t base_cur = 0;
    mo->emb_off = base_cur;
    if (!at_add_u64(base_cur, e_emb, &base_cur)) return AT_ERR_BOUNDS;
    if (cfg->tie_word_embeddings) {
        mo->lm_off = mo->emb_off;
    } else {
        mo->lm_off = base_cur;
        if (!at_add_u64(base_cur, e_emb, &base_cur)) return AT_ERR_BOUNDS;
    }
    mo->layers_decay_base = base_cur;
    if (!at_mul_u64(L, layer_2d_stride, &tmp) || !at_add_u64(base_cur, tmp, &base_cur)) return AT_ERR_BOUNDS;
    uint64_t base_2d_total = base_cur;

    /* 1D RMSNorm counts */
    uint64_t e_h = 0, e_dh = 0;
    if (!at_align128_u64(H, &e_h)) return AT_ERR_BOUNDS;
    if (!at_align128_u64(Dh, &e_dh)) return AT_ERR_BOUNDS;

    uint64_t layer_1d_stride = 0;
    mo->layer_g1_off = 0;
    if (!at_add_u64(layer_1d_stride, e_h, &layer_1d_stride)) return AT_ERR_BOUNDS;
    mo->layer_g2_off = layer_1d_stride;
    if (!at_add_u64(layer_1d_stride, e_h, &layer_1d_stride)) return AT_ERR_BOUNDS;
    if (cfg->has_qk_norm) {
        mo->layer_qn_off = layer_1d_stride;
        if (!at_add_u64(layer_1d_stride, e_dh, &layer_1d_stride)) return AT_ERR_BOUNDS;
        mo->layer_kn_off = layer_1d_stride;
        if (!at_add_u64(layer_1d_stride, e_dh, &layer_1d_stride)) return AT_ERR_BOUNDS;
    }
    mo->layer_nodecay_stride = layer_1d_stride;
    mo->nodecay_base = base_2d_total;

    uint64_t base_1d_total = 0;
    if (!at_mul_u64(L, layer_1d_stride, &tmp) || !at_add_u64(base_1d_total, tmp, &base_1d_total)) return AT_ERR_BOUNDS;
    mo->gamma_f_off = base_2d_total + base_1d_total;
    if (!at_add_u64(base_1d_total, e_h, &base_1d_total)) return AT_ERR_BOUNDS;

    if (cfg->mode == AT_MODE_PRETRAIN) {
        *out_n_base = 0;
        *out_n_decay = base_2d_total;
        *out_n_nodecay = base_1d_total;
        if (!at_add_u64(*out_n_decay, *out_n_nodecay, out_n_train)) return AT_ERR_BOUNDS;
    } else {
        if (!at_add_u64(base_2d_total, base_1d_total, out_n_base)) return AT_ERR_BOUNDS;
        uint64_t e_aqkv = 0, e_bq = 0, e_bk = 0, e_bv = 0, e_ao = 0, e_bo = 0;
        uint64_t e_agu = 0, e_bg = 0, e_bu = 0, e_adown = 0, e_bdown = 0;
        if (!at_mul_u64(3u * r, H, &tmp) || !at_align128_u64(tmp, &e_aqkv)) return AT_ERR_BOUNDS;
        if (!at_mul_u64(q_dim, r, &tmp) || !at_align128_u64(tmp, &e_bq)) return AT_ERR_BOUNDS;
        if (!at_mul_u64(kv_dim, r, &tmp) || !at_align128_u64(tmp, &e_bk)) return AT_ERR_BOUNDS;
        e_bv = e_bk;
        if (!at_mul_u64(r, q_dim, &tmp) || !at_align128_u64(tmp, &e_ao)) return AT_ERR_BOUNDS;
        if (!at_mul_u64(H, r, &tmp) || !at_align128_u64(tmp, &e_bo)) return AT_ERR_BOUNDS;
        if (!at_mul_u64(2u * r, H, &tmp) || !at_align128_u64(tmp, &e_agu)) return AT_ERR_BOUNDS;
        if (!at_mul_u64(I, r, &tmp) || !at_align128_u64(tmp, &e_bg)) return AT_ERR_BOUNDS;
        e_bu = e_bg;
        if (!at_mul_u64(r, I, &tmp) || !at_align128_u64(tmp, &e_adown)) return AT_ERR_BOUNDS;
        if (!at_mul_u64(H, r, &tmp) || !at_align128_u64(tmp, &e_bdown)) return AT_ERR_BOUNDS;

        uint64_t lcur = 0;
        mo->lora_aqkv_off = lcur;  if (!at_add_u64(lcur, e_aqkv, &lcur)) return AT_ERR_BOUNDS;
        mo->lora_bq_off = lcur;    if (!at_add_u64(lcur, e_bq, &lcur)) return AT_ERR_BOUNDS;
        mo->lora_bk_off = lcur;    if (!at_add_u64(lcur, e_bk, &lcur)) return AT_ERR_BOUNDS;
        mo->lora_bv_off = lcur;    if (!at_add_u64(lcur, e_bv, &lcur)) return AT_ERR_BOUNDS;
        mo->lora_ao_off = lcur;    if (!at_add_u64(lcur, e_ao, &lcur)) return AT_ERR_BOUNDS;
        mo->lora_bo_off = lcur;    if (!at_add_u64(lcur, e_bo, &lcur)) return AT_ERR_BOUNDS;
        mo->lora_agu_off = lcur;   if (!at_add_u64(lcur, e_agu, &lcur)) return AT_ERR_BOUNDS;
        mo->lora_bg_off = lcur;    if (!at_add_u64(lcur, e_bg, &lcur)) return AT_ERR_BOUNDS;
        mo->lora_bu_off = lcur;    if (!at_add_u64(lcur, e_bu, &lcur)) return AT_ERR_BOUNDS;
        mo->lora_adown_off = lcur; if (!at_add_u64(lcur, e_adown, &lcur)) return AT_ERR_BOUNDS;
        mo->lora_bdown_off = lcur; if (!at_add_u64(lcur, e_bdown, &lcur)) return AT_ERR_BOUNDS;
        mo->lora_layer_stride = lcur;

        if (!at_mul_u64(L, lcur, out_n_decay)) return AT_ERR_BOUNDS;
        *out_n_nodecay = 0;
        *out_n_train = *out_n_decay;
    }

    /* A_ckpt per-layer layout */
    {
        uint64_t ccur = 0, dummy_sz = 0;
        uint64_t mh2 = 0, m4 = 0, mqkvd2 = 0, mqd2 = 0, bnhT4 = 0, m2i2 = 0;
        if (!at_mul_u64(M, H * 2u, &mh2)) return AT_ERR_BOUNDS;
        if (!at_mul_u64(M, 4u, &m4)) return AT_ERR_BOUNDS;
        if (!at_mul_u64(M, qkv_dim * 2u, &mqkvd2)) return AT_ERR_BOUNDS;
        if (!at_mul_u64(M, q_dim * 2u, &mqd2)) return AT_ERR_BOUNDS;
        if (!at_mul_u64(M, nh * 4u, &bnhT4)) return AT_ERR_BOUNDS;
        if (!at_mul_u64(M, 2u * I * 2u, &m2i2)) return AT_ERR_BOUNDS;

        if (!at_carve_u64(&ccur, mh2, &cl->off_x_in, &dummy_sz)) return AT_ERR_BOUNDS;
        if (cfg->ckpt_mode == AT_CKPT_NONE) {
            if (!at_carve_u64(&ccur, mh2, &cl->off_x_mid, &dummy_sz)) return AT_ERR_BOUNDS;
            if (!at_carve_u64(&ccur, m4, &cl->off_inv_rms1, &dummy_sz)) return AT_ERR_BOUNDS;
            if (!at_carve_u64(&ccur, m4, &cl->off_inv_rms2, &dummy_sz)) return AT_ERR_BOUNDS;
            if (!at_carve_u64(&ccur, mqkvd2, &cl->off_qkv, &dummy_sz)) return AT_ERR_BOUNDS;
            if (!at_carve_u64(&ccur, mqd2, &cl->off_attn_o, &dummy_sz)) return AT_ERR_BOUNDS;
            if (!at_carve_u64(&ccur, bnhT4, &cl->off_fa_m, &dummy_sz)) return AT_ERR_BOUNDS;
            if (!at_carve_u64(&ccur, bnhT4, &cl->off_fa_logl, &dummy_sz)) return AT_ERR_BOUNDS;
            if (!at_carve_u64(&ccur, m2i2, &cl->off_gu, &dummy_sz)) return AT_ERR_BOUNDS;
            if (cfg->has_qk_norm) {
                uint64_t mkvd2 = 0, mnkv4 = 0;
                if (!at_mul_u64(M, kv_dim * 2u, &mkvd2)) return AT_ERR_BOUNDS;
                if (!at_mul_u64(M, nkv * 4u, &mnkv4)) return AT_ERR_BOUNDS;
                if (!at_carve_u64(&ccur, mqd2, &cl->off_q_raw, &dummy_sz)) return AT_ERR_BOUNDS;
                if (!at_carve_u64(&ccur, mkvd2, &cl->off_k_raw, &dummy_sz)) return AT_ERR_BOUNDS;
                if (!at_carve_u64(&ccur, bnhT4, &cl->off_inv_q, &dummy_sz)) return AT_ERR_BOUNDS;
                if (!at_carve_u64(&ccur, mnkv4, &cl->off_inv_k, &dummy_sz)) return AT_ERR_BOUNDS;
            }
            if (r > 0) {
                uint64_t m3r2 = 0, mr2 = 0, m2r2 = 0;
                if (!at_mul_u64(M, 3u * r * 2u, &m3r2)) return AT_ERR_BOUNDS;
                if (!at_mul_u64(M, r * 2u, &mr2)) return AT_ERR_BOUNDS;
                if (!at_mul_u64(M, 2u * r * 2u, &m2r2)) return AT_ERR_BOUNDS;
                if (!at_carve_u64(&ccur, m3r2, &cl->off_u_qkv, &dummy_sz)) return AT_ERR_BOUNDS;
                if (!at_carve_u64(&ccur, mr2, &cl->off_u_o, &dummy_sz)) return AT_ERR_BOUNDS;
                if (!at_carve_u64(&ccur, m2r2, &cl->off_u_gu, &dummy_sz)) return AT_ERR_BOUNDS;
                if (!at_carve_u64(&ccur, mr2, &cl->off_u_down, &dummy_sz)) return AT_ERR_BOUNDS;
            }
        }
        cl->layer_bytes = ccur;
    }

    /* A_persist sub-layout (exact Section 4 ledger match) */
    {
        uint64_t pcur = 0, dummy_sz = 0;
        uint64_t mh2 = 0, m4 = 0, m16 = 0, tbl_sz = 0;
        if (!at_mul_u64(M, H * 2u, &mh2)) return AT_ERR_BOUNDS;
        if (!at_mul_u64(M, 4u, &m4)) return AT_ERR_BOUNDS;
        if (!at_mul_u64(M, 16u, &m16)) return AT_ERR_BOUNDS;
        if (!at_mul_u64(T, (Dh / 2u) * 4u, &tbl_sz)) return AT_ERR_BOUNDS;

        if (!at_carve_u64(&pcur, mh2, &pl->off_h_L, &dummy_sz)) return AT_ERR_BOUNDS;
        if (!at_carve_u64(&pcur, mh2, &pl->off_h_final, &dummy_sz)) return AT_ERR_BOUNDS;
        if (!at_carve_u64(&pcur, mh2, &pl->off_dh_final, &dummy_sz)) return AT_ERR_BOUNDS;
        if (!at_carve_u64(&pcur, mh2, &pl->off_dx_buf_a, &dummy_sz)) return AT_ERR_BOUNDS;
        if (!at_carve_u64(&pcur, mh2, &pl->off_dx_buf_b, &dummy_sz)) return AT_ERR_BOUNDS;
        if (!at_carve_u64(&pcur, m4, &pl->off_inv_rms_f, &dummy_sz)) return AT_ERR_BOUNDS;
        if (cfg->mode == AT_MODE_GRPO) {
            if (!at_carve_u64(&pcur, m4, &pl->off_lp_ref, &dummy_sz)) return AT_ERR_BOUNDS;
        }
        if (!at_carve_u64(&pcur, m16, &pl->off_row_metrics, &dummy_sz)) return AT_ERR_BOUNDS;
        if (!at_carve_u64(&pcur, tbl_sz, &pl->off_cos_tbl, &dummy_sz)) return AT_ERR_BOUNDS;
        if (!at_carve_u64(&pcur, tbl_sz, &pl->off_sin_tbl, &dummy_sz)) return AT_ERR_BOUNDS;
        if (!at_carve_u64(&pcur, 256u, &pl->off_window_accum, &dummy_sz)) return AT_ERR_BOUNDS;
        if (!at_carve_u64(&pcur, 256u, &pl->off_optim_sc0, &dummy_sz)) return AT_ERR_BOUNDS;
        if (!at_carve_u64(&pcur, 256u, &pl->off_optim_sc1, &dummy_sz)) return AT_ERR_BOUNDS;
        if (!at_carve_u64(&pcur, 2048u, &pl->off_optim_state, &dummy_sz)) return AT_ERR_BOUNDS;
        if (!at_carve_u64(&pcur, 2048u, &pl->off_norm_partials, &dummy_sz)) return AT_ERR_BOUNDS;
        pl->total_bytes = pcur;
    }

    /* InputSlot sub-layout (exact Section 4 ledger match) */
    {
        uint64_t icur = 0;
        uint64_t m4 = 0, runs_b = 0;
        if (!at_mul_u64(M, 4u, &m4)) return AT_ERR_BOUNDS;
        if (!at_mul_u64(3u * M + 2u, 4u, &runs_b)) return AT_ERR_BOUNDS;

        il->off_input_ids = icur;  if (!at_add_u64(icur, m4, &icur)) return AT_ERR_BOUNDS;
        il->off_targets = icur;    if (!at_add_u64(icur, m4, &icur)) return AT_ERR_BOUNDS;
        if (cfg->mode == AT_MODE_GRPO) {
            il->off_lp_old = icur; if (!at_add_u64(icur, m4, &icur)) return AT_ERR_BOUNDS;
            il->off_adv = icur;    if (!at_add_u64(icur, m4, &icur)) return AT_ERR_BOUNDS;
        }
        il->off_embed_runs = icur; if (!at_add_u64(icur, runs_b, &icur)) return AT_ERR_BOUNDS;
        if (!at_align_up_u64(icur, 64u, &icur)) return AT_ERR_BOUNDS;
        il->off_scalars = icur;    if (!at_add_u64(icur, 256u, &icur)) return AT_ERR_BOUNDS;
        if (!at_align256_u64(icur, &il->total_bytes)) return AT_ERR_BOUNDS;
    }

    return AT_OK;
}

static inline int32_t at_compute_plan_impl(const AtConfig *cfg, AtArenaPlan *out_plan) {
    if (!cfg || !out_plan) return AT_ERR_INVALID_ARG;

    AtModelOffsets mo;
    AtPersistLayout pl;
    AtCkptLayerLayout cl;
    AtInputSlotLayout il;
    uint64_t n_decay = 0, n_nodecay = 0, n_train = 0, n_base = 0;

    int32_t rc = at_compute_sublayouts(cfg, &mo, &pl, &cl, &il, &n_decay, &n_nodecay, &n_train, &n_base);
    if (rc != AT_OK) return rc;

    memset(out_plan, 0, sizeof(*out_plan));
    out_plan->abi_version = AT_ABI_VERSION;
    out_plan->struct_size = (uint32_t)sizeof(AtArenaPlan);
    out_plan->n_decay_elems = n_decay;
    out_plan->n_nodecay_elems = n_nodecay;
    out_plan->n_train_elems = n_train;
    out_plan->n_base_elems = n_base;

    const uint64_t L   = (uint64_t)cfg->num_layers;
    const uint64_t H   = (uint64_t)cfg->hidden_size;
    const uint64_t I   = (uint64_t)cfg->intermediate_size;
    const uint64_t nh  = (uint64_t)cfg->num_heads;
    const uint64_t nkv = (uint64_t)cfg->num_kv_heads;
    const uint64_t Dh  = (uint64_t)cfg->head_dim;
    const uint64_t r   = (uint64_t)cfg->lora_rank;
    const uint64_t M   = mo.M;
    const uint64_t qd  = mo.q_dim;
    const uint64_t kvd = mo.kv_dim;
    const uint64_t qkvd = mo.qkv_dim;
    const uint64_t C   = mo.chunk_rows;
    const uint64_t vpad = mo.v_pad;

    uint64_t cur = 0;
    uint64_t tmp = 0;

    /* 1. W_base */
    if (!at_mul_u64(n_base, 2u, &tmp) || !at_carve_u64(&cur, tmp, &out_plan->off_w_base, &out_plan->sz_w_base)) {
        return AT_ERR_BOUNDS;
    }
    /* 2. W_bf16, W_master, G, O_m, O_v */
    if (!at_mul_u64(n_train, 2u, &tmp) || !at_carve_u64(&cur, tmp, &out_plan->off_w_bf16, &out_plan->sz_w_bf16)) {
        return AT_ERR_BOUNDS;
    }
    if (!at_mul_u64(n_train, 4u, &tmp) || !at_carve_u64(&cur, tmp, &out_plan->off_w_master, &out_plan->sz_w_master)) {
        return AT_ERR_BOUNDS;
    }
    if (!at_carve_u64(&cur, tmp, &out_plan->off_grad, &out_plan->sz_grad)) return AT_ERR_BOUNDS;
    if (!at_carve_u64(&cur, tmp, &out_plan->off_adam_m, &out_plan->sz_adam_m)) return AT_ERR_BOUNDS;
    if (!at_carve_u64(&cur, tmp, &out_plan->off_adam_v, &out_plan->sz_adam_v)) return AT_ERR_BOUNDS;

    /* 3. A_ckpt */
    if (!at_mul_u64(L, cl.layer_bytes, &tmp) || !at_carve_u64(&cur, tmp, &out_plan->off_ckpt, &out_plan->sz_ckpt)) {
        return AT_ERR_BOUNDS;
    }
    /* 4. A_persist */
    if (!at_carve_u64(&cur, pl.total_bytes, &out_plan->off_persist, &out_plan->sz_persist)) {
        return AT_ERR_BOUNDS;
    }
    /* 5. InputSlot[0..1] and OutputSlot[0..1] */
    if (!at_carve_u64(&cur, il.total_bytes, &out_plan->off_in0, &out_plan->sz_in0)) return AT_ERR_BOUNDS;
    if (!at_carve_u64(&cur, il.total_bytes, &out_plan->off_in1, &out_plan->sz_in1)) return AT_ERR_BOUNDS;
    if (!at_carve_u64(&cur, 256u, &out_plan->off_out0, &out_plan->sz_out0)) return AT_ERR_BOUNDS;
    if (!at_carve_u64(&cur, 256u, &out_plan->off_out1, &out_plan->sz_out1)) return AT_ERR_BOUNDS;

    /* 6. A_work = max(layer_work_seq[32], head_work_seq[2]) */
    uint64_t lw_raw[AT_LAYER_WORK_BUFS];
    memset(lw_raw, 0, sizeof(lw_raw));

    if (!at_mul_u64(M, H * 2u, &lw_raw[AT_LW_X_NORM1])) return AT_ERR_BOUNDS;
    lw_raw[AT_LW_X_MID] = lw_raw[AT_LW_X_NORM1];
    lw_raw[AT_LW_X_NORM2] = lw_raw[AT_LW_X_NORM1];
    if (!at_mul_u64(M, 4u, &lw_raw[AT_LW_INV_RMS1])) return AT_ERR_BOUNDS;
    lw_raw[AT_LW_INV_RMS2] = lw_raw[AT_LW_INV_RMS1];
    if (!at_mul_u64(M, qkvd * 2u, &lw_raw[AT_LW_QKV])) return AT_ERR_BOUNDS;
    lw_raw[AT_LW_DQKV] = lw_raw[AT_LW_QKV];
    if (!at_mul_u64(M, qd * 2u, &lw_raw[AT_LW_ATTN_O])) return AT_ERR_BOUNDS;
    lw_raw[AT_LW_ATTN_PROJ] = lw_raw[AT_LW_X_NORM1];
    lw_raw[AT_LW_MLP_PROJ] = lw_raw[AT_LW_X_NORM1];
    if (!at_mul_u64(M, nh * 4u, &lw_raw[AT_LW_FA_M])) return AT_ERR_BOUNDS;
    lw_raw[AT_LW_FA_LOGL] = lw_raw[AT_LW_FA_M];
    lw_raw[AT_LW_FA_DELTA] = lw_raw[AT_LW_FA_M];
    if (!at_mul_u64(M, qd * 4u, &lw_raw[AT_LW_DQ_ACC])) return AT_ERR_BOUNDS;
    if (!at_mul_u64(M, kvd * 4u, &lw_raw[AT_LW_DK_ACC])) return AT_ERR_BOUNDS;
    lw_raw[AT_LW_DV_ACC] = lw_raw[AT_LW_DK_ACC];
    if (!at_mul_u64(M, 2u * I * 2u, &lw_raw[AT_LW_GU])) return AT_ERR_BOUNDS;
    lw_raw[AT_LW_DGU] = lw_raw[AT_LW_GU];
    if (!at_mul_u64(M, I * 2u, &lw_raw[AT_LW_ACT])) return AT_ERR_BOUNDS;
    lw_raw[AT_LW_D_ACT] = lw_raw[AT_LW_ACT];
    lw_raw[AT_LW_D_ATTN_O] = lw_raw[AT_LW_ATTN_O];
    lw_raw[AT_LW_D_XNORM] = lw_raw[AT_LW_X_NORM1];
    const uint64_t rms_part_dim = (H >= Dh) ? H : Dh;
    if (!at_mul_u64((uint64_t)AT_RMS_BWD_CTAS, rms_part_dim * 4u, &lw_raw[AT_LW_RMS_PART])) return AT_ERR_BOUNDS;

    if (r > 0) {
        if (!at_mul_u64(M, 3u * r * 2u, &lw_raw[AT_LW_U_QKV])) return AT_ERR_BOUNDS;
        if (!at_mul_u64(M, r * 2u, &lw_raw[AT_LW_U_O])) return AT_ERR_BOUNDS;
        if (!at_mul_u64(M, 2u * r * 2u, &lw_raw[AT_LW_U_GU])) return AT_ERR_BOUNDS;
        lw_raw[AT_LW_U_DOWN] = lw_raw[AT_LW_U_O];
        lw_raw[AT_LW_LORA_DU] = lw_raw[AT_LW_U_QKV];
    }
    if (cfg->has_qk_norm) {
        lw_raw[AT_LW_Q_RAW] = lw_raw[AT_LW_ATTN_O];
        if (!at_mul_u64(M, kvd * 2u, &lw_raw[AT_LW_K_RAW])) return AT_ERR_BOUNDS;
        lw_raw[AT_LW_INV_Q] = lw_raw[AT_LW_FA_M];
        if (!at_mul_u64(M, nkv * 4u, &lw_raw[AT_LW_INV_K])) return AT_ERR_BOUNDS;
    }

    uint64_t lcur = 0;
    for (uint32_t i = 0; i < AT_LAYER_WORK_BUFS; ++i) {
        out_plan->layer_bufs[i].buf_id = i;
        out_plan->layer_bufs[i].phase_id = AT_PHASE_LAYER;
        if (lw_raw[i] > 0) {
            if (!at_carve_u64(&lcur, lw_raw[i], &out_plan->layer_bufs[i].off, &out_plan->layer_bufs[i].sz)) {
                return AT_ERR_BOUNDS;
            }
        } else {
            out_plan->layer_bufs[i].off = lcur;
            out_plan->layer_bufs[i].sz = 0;
        }
    }

    uint64_t hcur = 0;
    uint64_t logits_b = 0, dlogits_b = 0;
    if (cfg->mode == AT_MODE_GRPO) {
        if (!at_mul_u64(C, vpad * 4u, &logits_b)) return AT_ERR_BOUNDS;
        if (!at_mul_u64(C, vpad * 2u, &dlogits_b)) return AT_ERR_BOUNDS;
    } else {
        if (!at_mul_u64(C, vpad * 2u, &logits_b)) return AT_ERR_BOUNDS;
        dlogits_b = 0;
    }

    out_plan->head_bufs[AT_HW_LOGITS_C].buf_id = AT_HW_LOGITS_C;
    out_plan->head_bufs[AT_HW_LOGITS_C].phase_id = AT_PHASE_HEAD;
    if (!at_carve_u64(&hcur, logits_b, &out_plan->head_bufs[AT_HW_LOGITS_C].off, &out_plan->head_bufs[AT_HW_LOGITS_C].sz)) {
        return AT_ERR_BOUNDS;
    }
    out_plan->head_bufs[AT_HW_DLOGITS_C].buf_id = AT_HW_DLOGITS_C;
    out_plan->head_bufs[AT_HW_DLOGITS_C].phase_id = AT_PHASE_HEAD;
    if (dlogits_b > 0) {
        if (!at_carve_u64(&hcur, dlogits_b, &out_plan->head_bufs[AT_HW_DLOGITS_C].off, &out_plan->head_bufs[AT_HW_DLOGITS_C].sz)) {
            return AT_ERR_BOUNDS;
        }
    } else {
        out_plan->head_bufs[AT_HW_DLOGITS_C].off = hcur;
        out_plan->head_bufs[AT_HW_DLOGITS_C].sz = 0;
    }

    uint64_t work_raw = (lcur >= hcur) ? lcur : hcur;
    if (!at_carve_u64(&cur, work_raw, &out_plan->off_work, &out_plan->sz_work)) return AT_ERR_BOUNDS;

    /* 7. Optional Hopper FP8 static regions (zero-sized when !use_fp8) */
    if (cfg->use_fp8) {
        uint64_t w_fp8_raw = 0, sc_raw = 0, fp8_w_raw = 0;
        const uint64_t n_fp8_bufs = (cfg->mode == AT_MODE_PRETRAIN) ? 3u : 1u;
        if (!at_mul_u64(L, mo.fp8_layer_stride, &w_fp8_raw)) return AT_ERR_BOUNDS;
        if (!at_carve_u64(&cur, w_fp8_raw, &out_plan->off_w_fp8, &out_plan->sz_w_fp8)) return AT_ERR_BOUNDS;
        if (!at_carve_u64(&cur, w_fp8_raw, &out_plan->off_w_fp8_t, &out_plan->sz_w_fp8_t)) return AT_ERR_BOUNDS;
        if (!at_mul_u64(8u * L + 64u, 4u, &sc_raw)) return AT_ERR_BOUNDS;
        if (!at_carve_u64(&cur, sc_raw, &out_plan->off_fp8_scales, &out_plan->sz_fp8_scales)) return AT_ERR_BOUNDS;
        if (!at_mul_u64(n_fp8_bufs, mo.fp8_act_buf_bytes, &fp8_w_raw)) return AT_ERR_BOUNDS;
        if (!at_carve_u64(&cur, fp8_w_raw, &out_plan->off_fp8_work, &out_plan->sz_fp8_work)) return AT_ERR_BOUNDS;
    } else {
        out_plan->off_w_fp8 = cur;      out_plan->sz_w_fp8 = 0;
        out_plan->off_w_fp8_t = cur;    out_plan->sz_w_fp8_t = 0;
        out_plan->off_fp8_scales = cur; out_plan->sz_fp8_scales = 0;
        out_plan->off_fp8_work = cur;   out_plan->sz_fp8_work = 0;
    }

    out_plan->total_slab_bytes = cur;

    return AT_OK;
}

#ifdef __cplusplus
}
#endif

#endif /* ALIEN_TRAIN_ARENA_MANIFEST_H */
