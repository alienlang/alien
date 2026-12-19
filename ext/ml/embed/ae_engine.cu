#include "ae_engine_loader.cuh"

/* Concrete FlashAttention-2 varlen entry points */
extern "C" __global__ void __launch_bounds__(128, 2)
ae_flash_attn_d64_bidir(const uint16_t *Q, const uint16_t *K, const uint16_t *V,
                        const AeAttnWorkItem *w, const uint32_t *nt, uint16_t *O,
                        uint32_t Hq, uint32_t Hkv, uint32_t qs, uint32_t kvs, float scale_log2e)
{ ae_flash_attn_varlen_fwd_bf16_impl<64, 0>(Q, K, V, w, nt, O, Hq, Hkv, qs, kvs, scale_log2e); }

extern "C" __global__ void __launch_bounds__(128, 2)
ae_flash_attn_d64_causal(const uint16_t *Q, const uint16_t *K, const uint16_t *V,
                         const AeAttnWorkItem *w, const uint32_t *nt, uint16_t *O,
                         uint32_t Hq, uint32_t Hkv, uint32_t qs, uint32_t kvs, float scale_log2e)
{ ae_flash_attn_varlen_fwd_bf16_impl<64, 1>(Q, K, V, w, nt, O, Hq, Hkv, qs, kvs, scale_log2e); }

extern "C" __global__ void __launch_bounds__(128, 2)
ae_flash_attn_d80_bidir(const uint16_t *Q, const uint16_t *K, const uint16_t *V,
                        const AeAttnWorkItem *w, const uint32_t *nt, uint16_t *O,
                        uint32_t Hq, uint32_t Hkv, uint32_t qs, uint32_t kvs, float scale_log2e)
{ ae_flash_attn_varlen_fwd_bf16_impl<80, 0>(Q, K, V, w, nt, O, Hq, Hkv, qs, kvs, scale_log2e); }

extern "C" __global__ void __launch_bounds__(128, 2)
ae_flash_attn_d128_bidir(const uint16_t *Q, const uint16_t *K, const uint16_t *V,
                         const AeAttnWorkItem *w, const uint32_t *nt, uint16_t *O,
                         uint32_t Hq, uint32_t Hkv, uint32_t qs, uint32_t kvs, float scale_log2e)
{ ae_flash_attn_varlen_fwd_bf16_impl<128, 0>(Q, K, V, w, nt, O, Hq, Hkv, qs, kvs, scale_log2e); }

extern "C" __global__ void __launch_bounds__(128, 2)
ae_flash_attn_d128_causal(const uint16_t *Q, const uint16_t *K, const uint16_t *V,
                          const AeAttnWorkItem *w, const uint32_t *nt, uint16_t *O,
                          uint32_t Hq, uint32_t Hkv, uint32_t qs, uint32_t kvs, float scale_log2e)
{ ae_flash_attn_varlen_fwd_bf16_impl<128, 1>(Q, K, V, w, nt, O, Hq, Hkv, qs, kvs, scale_log2e); }

/* RAII CUDA device guard so multi-threaded callers always act on the engine's GPU */
struct AeDeviceGuard {
    int prev = -1;
    bool switched = false;
    explicit AeDeviceGuard(int target) {
        if (cudaGetDevice(&prev) == cudaSuccess && prev != target) {
            if (cudaSetDevice(target) == cudaSuccess) switched = true;
        }
    }
    ~AeDeviceGuard() {
        if (switched && prev >= 0) cudaSetDevice(prev);
    }
};

/* -------------------------------------------------------------------------
 * Helpers: smallest fitting LM bucket & image bucket
 * ------------------------------------------------------------------------- */
extern "C" uint32_t ae_pick_lm_bucket(uint32_t n_tokens) {
    for (uint32_t i = 0u; i < AE_NUM_LM_BUCKETS; ++i) {
        if (AE_LM_BUCKETS[i] >= n_tokens) return AE_LM_BUCKETS[i];
    }
    return 0u;
}

static inline int ae_lm_bucket_index(uint32_t n_tokens) {
    for (int i = 0; i < (int)AE_NUM_LM_BUCKETS; ++i) {
        if (AE_LM_BUCKETS[i] >= n_tokens) return i;
    }
    return -1;
}

static inline int ae_img_bucket_index(uint32_t n_imgs) {
    for (int i = 0; i < (int)AE_NUM_IMG_BUCKETS; ++i) {
        if (AE_IMG_BUCKETS[i] >= n_imgs) return i;
    }
    return -1;
}

/* -------------------------------------------------------------------------
 * LM Forward Pass (Qwen3-Embed BF16 / W8A8 & Qwen3-VL LM with DeepStack)
 * 100% stream-ordered and CUDA-Graph capturable!
 * ------------------------------------------------------------------------- */
static cudaError_t ae_launch_lm_forward(
    AeEngine *eng, uint32_t slot_id, uint32_t T_b, uint32_t n_vis, cudaStream_t stream)
{
    const AeModelConfig &c = eng->cfg;
    AeSlotData &sl = eng->slots[slot_id];
    uint32_t D = c.hidden_size;
    uint32_t Hq = c.num_heads, Hkv = c.num_kv_heads, Dh = c.head_dim;
    uint32_t HqD = Hq * Dh, HkvD = Hkv * Dh, Dqkv = HqD + 2u * HkvD;
    uint32_t FFN = c.intermediate_size;
    uint32_t B_max = eng->opts.max_seqs;

    /* Zero per-item status array and attention output buffer so bucket tail rows are always finite 0.0 */
    cudaError_t ce = cudaMemsetAsync(sl.d_item_status, 0, B_max, stream);
    if (ce != cudaSuccess) return ce;
    ce = cudaMemsetAsync(eng->d_attn_o, 0, (size_t)T_b * HqD * 2u, stream);
    if (ce != cudaSuccess) return ce;

    /* 1. Build FlashAttention worklist ONCE for all L layers! */
    uint32_t max_tiles_b = (T_b + 63u) / 64u + B_max;
    if (max_tiles_b > eng->max_attn_tiles) max_tiles_b = eng->max_attn_tiles;
    ae_flash_tile_sched<<<1, 256, 0, stream>>>(
        sl.d_cu_seqlens, sl.d_num_seqs, eng->d_attn_work, eng->d_attn_ntiles,
        max_tiles_b, c.causal);

    /* 2. Embedding gather (+ optional visual scatter for Qwen3-VL) */
    ae_embed_gather_scatter_bf16<<<T_b, 256, 0, stream>>>(
        sl.d_token_ids, eng->d_tok_emb, nullptr, nullptr, nullptr,
        (c.profile == AE_PROFILE_QWEN3_VL_EMBED) ? sl.d_vis_slot : nullptr,
        (c.profile == AE_PROFILE_QWEN3_VL_EMBED) ? eng->d_vis_embeds : nullptr,
        eng->d_x, T_b, D, 0u, n_vis);

    float scale_log2e = (1.0f / sqrtf((float)Dh)) * 1.4426950408889634f;
    size_t fa_smem = ae_flash_smem_bytes((int)Dh);
    dim3 fa_grid(max_tiles_b, Hq);
    dim3 rope_grid(T_b, (Hq + Hkv + 7u) / 8u);
    uint32_t use_mrope = (c.profile == AE_PROFILE_QWEN3_VL_EMBED) ? 1u : 0u;
    const uint16_t *d_q_in = eng->d_qkv;
    const uint16_t *d_k_in = eng->d_qkv + HqD;
    const uint16_t *d_v_in = eng->d_qkv + HqD + HkvD;

    /* Initial pre-attention norm for layer 0 */
    if (c.precision == AE_PREC_W8A8) {
        ae_rmsnorm_quant_i8<<<T_b, 256, 0, stream>>>(
            eng->d_x, nullptr, eng->lm_layers[0].attn_norm,
            eng->d_act_i8, eng->d_act_scale, T_b, D, c.rms_eps);
    } else {
        ae_rmsnorm_bf16<<<T_b, 256, 0, stream>>>(
            eng->d_x, eng->lm_layers[0].attn_norm, eng->d_norm, T_b, D, c.rms_eps);
    }

    for (uint32_t l = 0u; l < c.num_layers; ++l) {
        const AeLmLayerW &lw = eng->lm_layers[l];

        /* Fused QKV GEMM */
        if (c.precision == AE_PREC_W8A8) {
            ce = eng->blas.gemm_i8_i32(eng->d_act_i8, lw.wq_qkv, eng->d_gemm_i32, T_b, Dqkv, D, stream);
            if (ce != cudaSuccess) return ce;
            ae_w8a8_dequant_i32_bf16<<<T_b, 256, 0, stream>>>(
                eng->d_gemm_i32, eng->d_act_scale, lw.ws_qkv, lw.b_qkv, nullptr, eng->d_qkv, T_b, Dqkv);
        } else {
            ce = eng->blas.gemm_bf16(eng->d_norm, lw.w_qkv, lw.b_qkv, eng->d_qkv, T_b, Dqkv, D, stream);
            if (ce != cudaSuccess) return ce;
        }

        /* In-place QK-RMSNorm + 1D RoPE / 3D MRoPE directly on d_qkv (ZERO V copy, ZERO KV-cache!) */
        ae_qknorm_rope_inplace_bf16<<<rope_grid, 256, 0, stream>>>(
            eng->d_qkv, lw.q_norm, lw.k_norm, sl.d_pos_ids, sl.d_pos_3d,
            eng->d_cos_tab, eng->d_sin_tab,
            T_b, Hq, Hkv, Dh, use_mrope, c.mrope_sec[1], c.mrope_sec[2], c.rms_eps);

        /* Unpadded variable-length FlashAttention-2 reading packed d_qkv directly! */
        if (Dh == 128u) {
            if (c.causal) {
                ae_flash_attn_d128_causal<<<fa_grid, 128, fa_smem, stream>>>(
                    d_q_in, d_k_in, d_v_in, eng->d_attn_work, eng->d_attn_ntiles,
                    eng->d_attn_o, Hq, Hkv, Dqkv, Dqkv, scale_log2e);
            } else {
                ae_flash_attn_d128_bidir<<<fa_grid, 128, fa_smem, stream>>>(
                    d_q_in, d_k_in, d_v_in, eng->d_attn_work, eng->d_attn_ntiles,
                    eng->d_attn_o, Hq, Hkv, Dqkv, Dqkv, scale_log2e);
            }
        } else {
            if (c.causal) {
                ae_flash_attn_d64_causal<<<fa_grid, 128, fa_smem, stream>>>(
                    d_q_in, d_k_in, d_v_in, eng->d_attn_work, eng->d_attn_ntiles,
                    eng->d_attn_o, Hq, Hkv, Dqkv, Dqkv, scale_log2e);
            } else {
                ae_flash_attn_d64_bidir<<<fa_grid, 128, fa_smem, stream>>>(
                    d_q_in, d_k_in, d_v_in, eng->d_attn_work, eng->d_attn_ntiles,
                    eng->d_attn_o, Hq, Hkv, Dqkv, Dqkv, scale_log2e);
            }
        }

        /* O-proj GEMM */
        if (c.precision == AE_PREC_W8A8) {
            ae_quant_token_i8<<<T_b, 256, 0, stream>>>(
                eng->d_attn_o, nullptr, eng->d_act_i8, eng->d_act_scale, T_b, HqD);
            ce = eng->blas.gemm_i8_i32(eng->d_act_i8, lw.wq_o, eng->d_gemm_i32, T_b, D, HqD, stream);
            if (ce != cudaSuccess) return ce;
            ae_w8a8_dequant_i32_bf16<<<T_b, 256, 0, stream>>>(
                eng->d_gemm_i32, eng->d_act_scale, lw.ws_o, lw.b_o, nullptr, eng->d_proj, T_b, D);
            /* Exclusive residual ownership: ae_rmsnorm_quant_i8 adds d_proj to d_x + quantizes */
            ae_rmsnorm_quant_i8<<<T_b, 256, 0, stream>>>(
                eng->d_x, eng->d_proj, lw.mlp_norm, eng->d_act_i8, eng->d_act_scale, T_b, D, c.rms_eps);
        } else {
            ce = eng->blas.gemm_bf16(eng->d_attn_o, lw.w_o, lw.b_o, eng->d_proj, T_b, D, HqD, stream);
            if (ce != cudaSuccess) return ce;
            ae_fused_residual_rmsnorm_bf16<<<T_b, 256, 0, stream>>>(
                eng->d_x, eng->d_proj, lw.mlp_norm, eng->d_norm, T_b, D, c.rms_eps);
        }

        /* Fused Gate+Up GEMM + SwiGLU */
        if (c.precision == AE_PREC_W8A8) {
            ce = eng->blas.gemm_i8_i32(eng->d_act_i8, lw.wq_gate_up, eng->d_gemm_i32, T_b, 2u * FFN, D, stream);
            if (ce != cudaSuccess) return ce;
            ae_w8a8_dequant_i32_bf16<<<T_b, 256, 0, stream>>>(
                eng->d_gemm_i32, eng->d_act_scale, lw.ws_gate_up, nullptr, nullptr, eng->d_gate_up, T_b, 2u * FFN);
            ae_fused_swiglu_quant_i8<<<T_b, 256, 0, stream>>>(
                eng->d_gate_up, nullptr, eng->d_act_i8, eng->d_act_scale, T_b, FFN);
            ce = eng->blas.gemm_i8_i32(eng->d_act_i8, lw.wq_down, eng->d_gemm_i32, T_b, D, FFN, stream);
            if (ce != cudaSuccess) return ce;
            ae_w8a8_dequant_i32_bf16<<<T_b, 256, 0, stream>>>(
                eng->d_gemm_i32, eng->d_act_scale, lw.ws_down, nullptr, nullptr, eng->d_proj, T_b, D);
        } else {
            ce = eng->blas.gemm_bf16(eng->d_norm, lw.w_gate_up, nullptr, eng->d_gate_up, T_b, 2u * FFN, D, stream);
            if (ce != cudaSuccess) return ce;
            ae_fused_swiglu_bf16<<<T_b, 256, 0, stream>>>(eng->d_gate_up, eng->d_ffn, T_b, FFN);
            ce = eng->blas.gemm_bf16(eng->d_ffn, lw.w_down, nullptr, eng->d_proj, T_b, D, FFN, stream);
            if (ce != cudaSuccess) return ce;
        }

        /* Fused Down-proj residual (+ Qwen3-VL DeepStack for blocks 0..2) + next-layer/final RMSNorm */
        const uint16_t *next_gamma = (l + 1u < c.num_layers) ? eng->lm_layers[l + 1u].attn_norm : eng->d_final_norm;
        bool has_ds = (c.profile == AE_PROFILE_QWEN3_VL_EMBED && l < c.v_num_ds_layers && n_vis > 0u);
        if (has_ds) {
            ae_fused_residual_deepstack_rmsnorm_bf16<<<T_b, 256, 0, stream>>>(
                eng->d_x, eng->d_proj, eng->d_ds_embeds[l], sl.d_vis_slot,
                next_gamma, eng->d_norm, T_b, D, n_vis, c.rms_eps);
            if (c.precision == AE_PREC_W8A8 && l + 1u < c.num_layers) {
                ae_quant_token_i8<<<T_b, 256, 0, stream>>>(
                    eng->d_norm, nullptr, eng->d_act_i8, eng->d_act_scale, T_b, D);
            }
        } else if (c.precision == AE_PREC_W8A8 && l + 1u < c.num_layers) {
            ae_rmsnorm_quant_i8<<<T_b, 256, 0, stream>>>(
                eng->d_x, eng->d_proj, next_gamma, eng->d_act_i8, eng->d_act_scale, T_b, D, c.rms_eps);
        } else {
            ae_fused_residual_rmsnorm_bf16<<<T_b, 256, 0, stream>>>(
                eng->d_x, eng->d_proj, next_gamma, eng->d_norm, T_b, D, c.rms_eps);
        }
    }

    /* 3. Segment-aware ragged pooling + Matryoshka slice + FP32 L2 normalization */
    if (c.pool_mode == AE_POOL_MEAN) {
        uint32_t max_ch = (T_b + 511u) / 512u + B_max;
        if (max_ch > eng->max_pool_chunks) max_ch = eng->max_pool_chunks;
        ae_pool_sched<<<1, 256, 0, stream>>>(
            sl.d_cu_seqlens, sl.d_num_seqs, eng->d_pool_chunks,
            eng->d_seq_chunk_off, eng->d_pool_nchunks, max_ch);
        ae_pool_part_mean_f32<<<max_ch, 256, 0, stream>>>(
            eng->d_norm, eng->d_pool_chunks, eng->d_pool_nchunks, eng->d_pool_partials, D);
    }
    ae_pool_finalize_l2<<<B_max, 256, 0, stream>>>(
        eng->d_norm, eng->d_pool_partials, eng->d_seq_chunk_off,
        sl.d_cu_seqlens, sl.d_out_dims, sl.d_num_seqs,
        sl.d_out_embeds, sl.d_item_status, D, c.out_dim_max, c.pool_mode, c.l2_normalize);

    return cudaGetLastError();
}

/* -------------------------------------------------------------------------
 * SigLIP2-SO400M-384 Vision Encoder + Exact MAP Head (NO probe residual!)
 * ------------------------------------------------------------------------- */
static cudaError_t ae_launch_siglip2_forward(
    AeEngine *eng, uint32_t slot_id, uint32_t B_bucket, cudaStream_t stream)
{
    const AeModelConfig &c = eng->cfg;
    AeSlotData &sl = eng->slots[slot_id];
    uint32_t D = c.v_hidden_size;      /* 1152 */
    uint32_t FFN = c.v_intermediate_size; /* 4304 */
    uint32_t H = c.v_num_heads;        /* 16 */
    uint32_t Dh = c.v_head_dim;        /* 72 */
    uint32_t Dhp = c.v_head_dim_pad;   /* 80 */
    uint32_t Np = 729u;                /* 27 * 27 */
    uint32_t total_p = B_bucket * Np;

    cudaError_t ce = cudaMemsetAsync(sl.d_item_status, 0, eng->opts.max_seqs, stream);
    if (ce != cudaSuccess) return ce;
    ce = cudaMemsetAsync(eng->d_v_o_pad, 0, (size_t)total_p * H * Dhp * 2u, stream);
    if (ce != cudaSuccess) return ce;

    /* 1. Patchify [B_real, 384, 384, 3] RGB u8 -> [B_bucket*729, 588] BF16 (dummy rows zero-filled safely!) */
    ae_vit_patchify_siglip2_bf16<<<total_p, 256, 0, stream>>>(
        sl.d_rgb_u8, sl.d_num_seqs, eng->d_v_patches, B_bucket, 384u, 384u);
    ce = eng->blas.gemm_bf16(eng->d_v_patches, eng->d_v_patch_w, nullptr, eng->d_v_x, total_p, D, 588u, stream);
    if (ce != cudaSuccess) return ce;
    ae_vit_add_pos_fixed_bf16<<<total_p, 256, 0, stream>>>(
        eng->d_v_x, eng->d_v_patch_b, eng->d_v_pos_emb, B_bucket, Np, D);

    /* 2. Build per-image bidirectional FlashAttention worklist ONCE for all 27 ViT layers */
    uint32_t max_tiles = B_bucket * 12u; /* ceil(729/64) = 12 tiles per image */
    ae_flash_tile_sched<<<1, 256, 0, stream>>>(
        sl.d_cu_seqlens, sl.d_num_seqs, eng->d_attn_work, eng->d_attn_ntiles, max_tiles, 0u);

    float scale_log2e = (1.0f / sqrtf((float)Dh)) * 1.4426950408889634f;
    size_t fa_smem = ae_flash_smem_bytes((int)Dhp);
    dim3 fa_grid(max_tiles, H);
    dim3 qkv_grid(total_p, (H + 7u) / 8u);

    /* 3. 27 Pre-LayerNorm ViT Blocks */
    for (uint32_t l = 0u; l < c.v_depth; ++l) {
        const AeVitLayerW &vw = eng->vit_layers[l];
        ae_layernorm_bf16<<<total_p, 256, 0, stream>>>(
            eng->d_v_x, nullptr, nullptr, vw.ln1_w, vw.ln1_b, eng->d_v_norm, total_p, D, c.rms_eps);
        ce = eng->blas.gemm_bf16(eng->d_v_norm, vw.w_qkv, nullptr, eng->d_v_qkv, total_p, 3u * D, D, stream);
        if (ce != cudaSuccess) return ce;
        ae_vit_qkv_rope_pad_bf16<<<qkv_grid, 256, 0, stream>>>(
            eng->d_v_qkv, vw.b_qkv, nullptr, nullptr,
            eng->d_v_q, eng->d_v_k, eng->d_v_v, total_p, 0u, H, Dh, Dhp);
        ae_flash_attn_d80_bidir<<<fa_grid, 128, fa_smem, stream>>>(
            eng->d_v_q, eng->d_v_k, eng->d_v_v, eng->d_attn_work, eng->d_attn_ntiles,
            eng->d_v_o_pad, H, H, H * Dhp, H * Dhp, scale_log2e);
        ae_vit_attn_unpad_bf16<<<total_p, 256, 0, stream>>>(
            eng->d_v_o_pad, eng->d_v_o, total_p, H, Dh, Dhp);
        ce = eng->blas.gemm_bf16(eng->d_v_o, vw.w_o, vw.b_o, eng->d_v_norm, total_p, D, D, stream);
        if (ce != cudaSuccess) return ce;
        /* Fused residual add + ln2 */
        ae_layernorm_bf16<<<total_p, 256, 0, stream>>>(
            eng->d_v_x, eng->d_v_norm, eng->d_v_x, vw.ln2_w, vw.ln2_b, eng->d_v_norm, total_p, D, c.rms_eps);
        ce = eng->blas.gemm_bf16(eng->d_v_norm, vw.w_fc1, nullptr, eng->d_v_fc1, total_p, FFN, D, stream);
        if (ce != cudaSuccess) return ce;
        ae_fused_gelu_bf16<<<total_p, 256, 0, stream>>>(eng->d_v_fc1, vw.b_fc1, eng->d_v_fc1, total_p, FFN, 1u);
        ce = eng->blas.gemm_bf16(eng->d_v_fc1, vw.w_fc2, nullptr, eng->d_v_norm, total_p, D, FFN, stream);
        if (ce != cudaSuccess) return ce;
        ae_residual_add_bf16<<<total_p, 256, 0, stream>>>(eng->d_v_x, eng->d_v_norm, vw.b_fc2, total_p, D);
    }

    /* 4. Post-LayerNorm + Exact SigLIP2 MAP Head (NO probe residual!) */
    ae_layernorm_bf16<<<total_p, 256, 0, stream>>>(
        eng->d_v_x, nullptr, nullptr, eng->d_v_post_ln_w, eng->d_v_post_ln_b, eng->d_v_norm, total_p, D, c.rms_eps);

    const AeSiglipMapHeadW &mh = eng->v_map_head;
    ce = eng->blas.gemm_bf16(mh.probe, mh.w_q, mh.b_q, eng->d_v_map_q, 1u, D, D, stream);
    if (ce != cudaSuccess) return ce;
    ce = eng->blas.gemm_bf16(eng->d_v_norm, mh.w_k, mh.b_k, eng->d_v_map_k, total_p, D, D, stream);
    if (ce != cudaSuccess) return ce;
    ce = eng->blas.gemm_bf16(eng->d_v_norm, mh.w_v, mh.b_v, eng->d_v_map_v, total_p, D, D, stream);
    if (ce != cudaSuccess) return ce;

    dim3 map_grid(B_bucket, H);
    ae_vit_map_cross_attn_bf16<<<map_grid, 256, 0, stream>>>(
        eng->d_v_map_q, eng->d_v_map_k, eng->d_v_map_v, eng->d_v_map_ln,
        B_bucket, Np, H, Dh, 1.0f / sqrtf((float)Dh));
    /* a = attn_out @ W_o^T + b_o (stored in d_v_map_out, NO + probe!) */
    ce = eng->blas.gemm_bf16(eng->d_v_map_ln, mh.w_o, mh.b_o, eng->d_v_map_out, B_bucket, D, D, stream);
    if (ce != cudaSuccess) return ce;
    /* h = LayerNorm(a) */
    ae_layernorm_bf16<<<B_bucket, 256, 0, stream>>>(
        eng->d_v_map_out, nullptr, nullptr, mh.ln_w, mh.ln_b, eng->d_v_map_ln, B_bucket, D, c.rms_eps);
    /* out = a + MLP_gelu_tanh(h) */
    ce = eng->blas.gemm_bf16(eng->d_v_map_ln, mh.fc1_w, nullptr, eng->d_v_map_fc1, B_bucket, FFN, D, stream);
    if (ce != cudaSuccess) return ce;
    ae_fused_gelu_bf16<<<B_bucket, 256, 0, stream>>>(eng->d_v_map_fc1, mh.fc1_b, eng->d_v_map_fc1, B_bucket, FFN, 1u);
    ce = eng->blas.gemm_bf16(eng->d_v_map_fc1, mh.fc2_w, nullptr, eng->d_v_map_ln, B_bucket, D, FFN, stream);
    if (ce != cudaSuccess) return ce;
    ae_residual_add_bf16<<<B_bucket, 256, 0, stream>>>(eng->d_v_map_out, eng->d_v_map_ln, mh.fc2_b, B_bucket, D);

    /* Final FP32 L2 norm -> d_out_embeds[slot] (bounds-guarded by d_num_seqs!) */
    ae_l2norm_bf16_to_f32<<<B_bucket, 256, 0, stream>>>(
        eng->d_v_map_out, sl.d_num_seqs, sl.d_out_embeds, sl.d_item_status, D, c.out_dim_max, c.l2_normalize);
    return cudaGetLastError();
}

/* -------------------------------------------------------------------------
 * Qwen3-VL Vision Tower Forward:
 *   Fast path: TRUE BATCHED RAGGED ViT when all num_images share contiguous (H, W)
 *   (e.g. 576x576 product backfill -> runs ALL images in ONE batched 27-layer pass!).
 *   Fallback: per-image loop for heterogeneous mixed resolutions.
 * ------------------------------------------------------------------------- */
static cudaError_t ae_launch_qwen3_vl_vision_group(
    AeEngine *eng, uint32_t slot_id, uint32_t B_img, uint32_t H_i, uint32_t W_i,
    uint64_t rgb_base_off, uint32_t vis_out_off, cudaStream_t stream)
{
    const AeModelConfig &c = eng->cfg;
    AeSlotData &sl = eng->slots[slot_id];
    uint32_t Dv = c.v_hidden_size, FFNv = c.v_intermediate_size, Dt = c.hidden_size;
    uint32_t H = c.v_num_heads, Dh = c.v_head_dim, Dhp = c.v_head_dim_pad;
    uint32_t m_dim = 4u * Dv;
    uint32_t gh = H_i / 16u, gw = W_i / 16u;
    uint32_t N_per = gh * gw;
    uint32_t N_raw = B_img * N_per;
    uint32_t N_vis = N_raw / 4u;

    if (ae_ensure_vit_rope_2d(eng, gh, gw) != AE_OK) return cudaErrorMemoryAllocation;

    float inv_std0 = 1.0f / c.img_std[0], inv_std1 = 1.0f / c.img_std[1], inv_std2 = 1.0f / c.img_std[2];
    float scale_log2e = (1.0f / sqrtf((float)Dh)) * 1.4426950408889634f;
    size_t fa_smem = ae_flash_smem_bytes((int)Dhp);

    ae_vit_patchify_qwen3vl_bf16<<<N_raw, 256, 0, stream>>>(
        sl.d_rgb_u8 + rgb_base_off, eng->d_v_patches, B_img, H_i, W_i,
        c.img_mean[0], c.img_mean[1], c.img_mean[2], inv_std0, inv_std1, inv_std2);
    cudaError_t ce = eng->blas.gemm_bf16(eng->d_v_patches, eng->d_v_patch_w, nullptr, eng->d_v_x, N_raw, Dv, 1536u, stream);
    if (ce != cudaSuccess) return ce;
    ae_vit_add_pos_qwen3vl_bf16<<<N_raw, 256, 0, stream>>>(
        eng->d_v_x, eng->d_v_patch_b, eng->d_v_pos_emb, B_img, gh, gw, c.v_pos_grid_side, Dv);

    /* Populate per-image cu_seqlens directly on S_compute (zero host stack copy, zero B_img<=64 limit!) */
    ae_vit_fill_uniform_cu<<<1, 256, 0, stream>>>(eng->d_v_cu_seqlens, eng->d_v_num_imgs, B_img, N_per);
    uint32_t n_tiles = B_img * ((N_per + 63u) / 64u);
    ae_flash_tile_sched<<<1, 256, 0, stream>>>(
        eng->d_v_cu_seqlens, eng->d_v_num_imgs, eng->d_attn_work, eng->d_attn_ntiles, n_tiles, 0u);

    dim3 fa_grid(n_tiles, H);
    dim3 qkv_grid(N_raw, (H + 7u) / 8u);

    for (uint32_t l = 0u; l < c.v_depth; ++l) {
        const AeVitLayerW &vw = eng->vit_layers[l];
        ae_layernorm_bf16<<<N_raw, 256, 0, stream>>>(
            eng->d_v_x, nullptr, nullptr, vw.ln1_w, vw.ln1_b, eng->d_v_norm, N_raw, Dv, c.rms_eps);
        ce = eng->blas.gemm_bf16(eng->d_v_norm, vw.w_qkv, nullptr, eng->d_v_qkv, N_raw, 3u * Dv, Dv, stream);
        if (ce != cudaSuccess) return ce;
        ae_vit_qkv_rope_pad_bf16<<<qkv_grid, 256, 0, stream>>>(
            eng->d_v_qkv, vw.b_qkv, eng->d_vit_cos_2d, eng->d_vit_sin_2d,
            eng->d_v_q, eng->d_v_k, eng->d_v_v, N_raw, N_per, H, Dh, Dhp);
        ae_flash_attn_d80_bidir<<<fa_grid, 128, fa_smem, stream>>>(
            eng->d_v_q, eng->d_v_k, eng->d_v_v, eng->d_attn_work, eng->d_attn_ntiles,
            eng->d_v_o_pad, H, H, H * Dhp, H * Dhp, scale_log2e);
        ae_vit_attn_unpad_bf16<<<N_raw, 256, 0, stream>>>(
            eng->d_v_o_pad, eng->d_v_o, N_raw, H, Dh, Dhp);
        ce = eng->blas.gemm_bf16(eng->d_v_o, vw.w_o, vw.b_o, eng->d_v_norm, N_raw, Dv, Dv, stream);
        if (ce != cudaSuccess) return ce;
        ae_layernorm_bf16<<<N_raw, 256, 0, stream>>>(
            eng->d_v_x, eng->d_v_norm, eng->d_v_x, vw.ln2_w, vw.ln2_b, eng->d_v_norm, N_raw, Dv, c.rms_eps);
        ce = eng->blas.gemm_bf16(eng->d_v_norm, vw.w_fc1, nullptr, eng->d_v_fc1, N_raw, FFNv, Dv, stream);
        if (ce != cudaSuccess) return ce;
        ae_fused_gelu_bf16<<<N_raw, 256, 0, stream>>>(eng->d_v_fc1, vw.b_fc1, eng->d_v_fc1, N_raw, FFNv, 1u);
        ce = eng->blas.gemm_bf16(eng->d_v_fc1, vw.w_fc2, nullptr, eng->d_v_norm, N_raw, Dv, FFNv, stream);
        if (ce != cudaSuccess) return ce;
        ae_residual_add_bf16<<<N_raw, 256, 0, stream>>>(eng->d_v_x, eng->d_v_norm, vw.b_fc2, N_raw, Dv);

        for (uint32_t k = 0u; k < c.v_num_ds_layers; ++k) {
            if (l == c.v_ds_layers[k]) {
                const AeVitMergerW &dm = eng->v_ds_mergers[k];
                ae_layernorm_bf16<<<N_vis, 256, 0, stream>>>(
                    eng->d_v_x, nullptr, nullptr, dm.ln_w, dm.ln_b, eng->d_v_merger_buf, N_vis, m_dim, c.rms_eps);
                uint16_t *fc1_out = eng->d_v_merger_buf + (size_t)N_vis * m_dim;
                ce = eng->blas.gemm_bf16(eng->d_v_merger_buf, dm.fc1_w, nullptr, fc1_out, N_vis, m_dim, m_dim, stream);
                if (ce != cudaSuccess) return ce;
                ae_fused_gelu_bf16<<<N_vis, 256, 0, stream>>>(fc1_out, dm.fc1_b, fc1_out, N_vis, m_dim, 0u);
                ce = eng->blas.gemm_bf16(fc1_out, dm.fc2_w, dm.fc2_b,
                                         eng->d_ds_embeds[k] + (size_t)vis_out_off * Dt, N_vis, Dt, m_dim, stream);
                if (ce != cudaSuccess) return ce;
            }
        }
    }

    const AeVitMergerW &mm = eng->v_main_merger;
    ae_layernorm_bf16<<<N_raw, 256, 0, stream>>>(
        eng->d_v_x, nullptr, nullptr, mm.ln_w, mm.ln_b, eng->d_v_merger_buf, N_raw, Dv, c.rms_eps);
    uint16_t *fc1_out = eng->d_v_merger_buf + (size_t)N_vis * m_dim;
    ce = eng->blas.gemm_bf16(eng->d_v_merger_buf, mm.fc1_w, nullptr, fc1_out, N_vis, m_dim, m_dim, stream);
    if (ce != cudaSuccess) return ce;
    ae_fused_gelu_bf16<<<N_vis, 256, 0, stream>>>(fc1_out, mm.fc1_b, fc1_out, N_vis, m_dim, 0u);
    ce = eng->blas.gemm_bf16(fc1_out, mm.fc2_w, mm.fc2_b,
                             eng->d_vis_embeds + (size_t)vis_out_off * Dt, N_vis, Dt, m_dim, stream);
    return (ce == cudaSuccess) ? cudaGetLastError() : ce;
}

static cudaError_t ae_launch_qwen3_vl_vision(
    AeEngine *eng, uint32_t slot_id, uint32_t num_images, const AeImgDesc *imgs, cudaStream_t stream)
{
    if (num_images == 0u) return cudaSuccess;
    /* Coalesce contiguous runs of identical-resolution contiguous-RGB images into ONE batched ViT pass! */
    uint32_t vis_off = 0u;
    uint32_t i = 0u;
    while (i < num_images) {
        uint32_t H_i = imgs[i].height, W_i = imgs[i].width;
        uint64_t img_bytes = (uint64_t)H_i * W_i * 3ULL;
        uint32_t run = 1u;
        while (i + run < num_images &&
               imgs[i + run].height == H_i && imgs[i + run].width == W_i &&
               imgs[i + run].rgb_off == imgs[i].rgb_off + run * img_bytes) {
            run++;
        }
        cudaError_t ce = ae_launch_qwen3_vl_vision_group(
            eng, slot_id, run, H_i, W_i, imgs[i].rgb_off, vis_off, stream);
        if (ce != cudaSuccess) return ce;
        vis_off += run * ((H_i / 32u) * (W_i / 32u));
        i += run;
    }
    return cudaSuccess;
}

/* -------------------------------------------------------------------------
 * Engine Lifecycle: Create, Load Safetensors / Synthetic, Warmup Graphs, Destroy
 * ------------------------------------------------------------------------- */
extern "C" int32_t ae_engine_create(
    const AeModelConfig *cfg, const AeRuntimeOpts *opts, AeEngine **out, AeError *err)
{
    if (!cfg || !opts || !out) { ae_set_err(err, AE_ERR_INVALID_ARG, "null argument"); return AE_ERR_INVALID_ARG; }
    if (cfg->struct_size != sizeof(AeModelConfig) || cfg->abi_version != AE_ABI_VERSION ||
        opts->struct_size != sizeof(AeRuntimeOpts) || opts->abi_version != AE_ABI_VERSION) {
        ae_set_err(err, AE_ERR_ABI_MISMATCH, "ABI struct_size or version mismatch");
        return AE_ERR_ABI_MISMATCH;
    }
    /* Strict model config invariant validation before CUDA allocation */
    if (cfg->profile != AE_PROFILE_QWEN3_EMBED &&
        cfg->profile != AE_PROFILE_SIGLIP2_VIT &&
        cfg->profile != AE_PROFILE_QWEN3_VL_EMBED) {
        ae_set_err(err, AE_ERR_INVALID_ARG, "unsupported or unimplemented profile");
        return AE_ERR_INVALID_ARG;
    }
    if (opts->max_seqs == 0u || cfg->out_dim_max == 0u ||
        cfg->min_allowed_dim == 0u || cfg->min_allowed_dim > cfg->out_dim_max ||
        (cfg->precision != AE_PREC_BF16 && cfg->precision != AE_PREC_W8A8) ||
        cfg->pool_mode > AE_POOL_SIGLIP_MAP ||
        !isfinite(cfg->rms_eps) || cfg->rms_eps <= 0.0f) {
        ae_set_err(err, AE_ERR_INVALID_ARG, "invalid engine options, precision, pool_mode, or eps");
        return AE_ERR_INVALID_ARG;
    }
    if (cfg->profile != AE_PROFILE_SIGLIP2_VIT) {
        if (cfg->num_layers == 0u || cfg->hidden_size == 0u || cfg->intermediate_size == 0u ||
            cfg->num_heads == 0u || cfg->num_kv_heads == 0u || (cfg->num_heads % cfg->num_kv_heads) != 0u ||
            (cfg->head_dim != 64u && cfg->head_dim != 128u) ||
            cfg->vocab_size == 0u || cfg->max_ctx == 0u || opts->max_tokens == 0u ||
            cfg->out_dim_max < cfg->hidden_size || cfg->v_num_ds_layers > 3u ||
            !isfinite(cfg->rope_theta) || cfg->rope_theta <= 0.0f) {
            ae_set_err(err, AE_ERR_INVALID_ARG, "invalid LM model geometry");
            return AE_ERR_INVALID_ARG;
        }
        if (cfg->profile == AE_PROFILE_QWEN3_VL_EMBED) {
            bool vl_ok = (cfg->v_head_dim == 72u && cfg->v_head_dim_pad == 80u && cfg->v_depth > 0u &&
                          cfg->v_hidden_size > 0u && cfg->v_intermediate_size > 0u && cfg->v_num_heads > 0u &&
                          cfg->v_hidden_size == cfg->v_num_heads * cfg->v_head_dim &&
                          cfg->v_patch_size == 16u && cfg->v_temporal_patch == 2u && cfg->v_spatial_merge == 2u &&
                          cfg->v_pos_grid_side > 0u);
            for (uint32_t k = 0u; k < cfg->v_num_ds_layers; ++k) {
                if (cfg->v_ds_layers[k] >= cfg->v_depth) vl_ok = false;
            }
            for (int c_i = 0; c_i < 3; ++c_i) {
                if (!isfinite(cfg->img_mean[c_i]) || !isfinite(cfg->img_std[c_i]) || cfg->img_std[c_i] <= 0.0f)
                    vl_ok = false;
            }
            if (!vl_ok) {
                ae_set_err(err, AE_ERR_INVALID_ARG, "unsupported Qwen3-VL vision geometry");
                return AE_ERR_INVALID_ARG;
            }
        }
    } else if (opts->max_images == 0u || cfg->v_hidden_size == 0u || cfg->v_intermediate_size == 0u ||
               cfg->out_dim_max < cfg->v_hidden_size ||
               cfg->v_num_heads == 0u || cfg->v_hidden_size != cfg->v_num_heads * cfg->v_head_dim ||
               cfg->v_head_dim != 72u || cfg->v_head_dim_pad != 80u || cfg->v_patch_size != 14u ||
               cfg->v_temporal_patch != 1u || cfg->v_pos_grid_side != 27u ||
               opts->max_raw_patches < 729u) {
        ae_set_err(err, AE_ERR_INVALID_ARG, "invalid SigLIP2 model geometry");
        return AE_ERR_INVALID_ARG;
    }
    AeDeviceGuard dguard((int)opts->device_id);
    if (cudaSetDevice((int)opts->device_id) != cudaSuccess) {
        ae_set_err(err, AE_ERR_CUDA, "cudaSetDevice failed");
        return AE_ERR_CUDA;
    }

    AeEngine *eng = new AeEngine();
    eng->cfg = *cfg;
    eng->opts = *opts;

    int32_t brc = eng->blas.init();
    if (brc != AE_OK) {
        delete eng;
        ae_set_err(err, brc, "cuBLASLt init failed");
        return brc;
    }
    if (cudaStreamCreateWithFlags(&eng->s_h2d, cudaStreamNonBlocking) != cudaSuccess ||
        cudaStreamCreateWithFlags(&eng->s_compute, cudaStreamNonBlocking) != cudaSuccess ||
        cudaStreamCreateWithFlags(&eng->s_d2h, cudaStreamNonBlocking) != cudaSuccess) {
        ae_engine_destroy(eng);
        ae_set_err(err, AE_ERR_CUDA, "cudaStreamCreate failed");
        return AE_ERR_CUDA;
    }
    if (cfg->profile == AE_PROFILE_QWEN3_EMBED || cfg->profile == AE_PROFILE_QWEN3_VL_EMBED) {
        int32_t rc = ae_build_rope_tables(eng);
        if (rc != AE_OK) { ae_engine_destroy(eng); ae_set_err(err, rc, "RoPE table alloc failed"); return rc; }
    }
    int32_t rc = ae_alloc_arenas_and_slots(eng, err);
    if (rc != AE_OK) { ae_engine_destroy(eng); return rc; }

    *out = eng;
    ae_set_err(err, AE_OK, "");
    return AE_OK;
}

/* Free any loaded or partially-allocated model weights and reset weight fields so a failed load can be retried cleanly. */
static void ae_free_weights(AeEngine *eng) {
    if (!eng) return;
    if (eng->d_tok_emb) { cudaFree(eng->d_tok_emb); eng->d_tok_emb = nullptr; }
    if (eng->d_final_norm) { cudaFree(eng->d_final_norm); eng->d_final_norm = nullptr; }
    for (auto &lw : eng->lm_layers) {
        if (lw.attn_norm) cudaFree(lw.attn_norm);
        if (lw.attn_norm_b) cudaFree(lw.attn_norm_b);
        if (lw.w_qkv) cudaFree(lw.w_qkv);
        if (lw.b_qkv) cudaFree(lw.b_qkv);
        if (lw.q_norm) cudaFree(lw.q_norm);
        if (lw.k_norm) cudaFree(lw.k_norm);
        if (lw.w_o) cudaFree(lw.w_o);
        if (lw.b_o) cudaFree(lw.b_o);
        if (lw.mlp_norm) cudaFree(lw.mlp_norm);
        if (lw.mlp_norm_b) cudaFree(lw.mlp_norm_b);
        if (lw.w_gate_up) cudaFree(lw.w_gate_up);
        if (lw.b_gate_up) cudaFree(lw.b_gate_up);
        if (lw.w_down) cudaFree(lw.w_down);
        if (lw.b_down) cudaFree(lw.b_down);
        if (lw.wq_qkv) cudaFree(lw.wq_qkv); if (lw.ws_qkv) cudaFree(lw.ws_qkv);
        if (lw.wq_o) cudaFree(lw.wq_o);     if (lw.ws_o) cudaFree(lw.ws_o);
        if (lw.wq_gate_up) cudaFree(lw.wq_gate_up); if (lw.ws_gate_up) cudaFree(lw.ws_gate_up);
        if (lw.wq_down) cudaFree(lw.wq_down); if (lw.ws_down) cudaFree(lw.ws_down);
    }
    eng->lm_layers.clear();
    if (eng->d_v_patch_w) { cudaFree(eng->d_v_patch_w); eng->d_v_patch_w = nullptr; }
    if (eng->d_v_patch_b) { cudaFree(eng->d_v_patch_b); eng->d_v_patch_b = nullptr; }
    if (eng->d_v_pos_emb) { cudaFree(eng->d_v_pos_emb); eng->d_v_pos_emb = nullptr; }
    if (eng->d_v_post_ln_w) { cudaFree(eng->d_v_post_ln_w); eng->d_v_post_ln_w = nullptr; }
    if (eng->d_v_post_ln_b) { cudaFree(eng->d_v_post_ln_b); eng->d_v_post_ln_b = nullptr; }
    auto free_merger = [](AeVitMergerW &m) {
        if (m.ln_w) cudaFree(m.ln_w);   if (m.ln_b) cudaFree(m.ln_b);
        if (m.fc1_w) cudaFree(m.fc1_w); if (m.fc1_b) cudaFree(m.fc1_b);
        if (m.fc2_w) cudaFree(m.fc2_w); if (m.fc2_b) cudaFree(m.fc2_b);
        m = AeVitMergerW{};
    };
    free_merger(eng->v_main_merger);
    for (int k = 0; k < 3; ++k) free_merger(eng->v_ds_mergers[k]);
    for (auto &vw : eng->vit_layers) {
        if (vw.ln1_w) cudaFree(vw.ln1_w); if (vw.ln1_b) cudaFree(vw.ln1_b);
        if (vw.w_qkv) cudaFree(vw.w_qkv); if (vw.b_qkv) cudaFree(vw.b_qkv);
        if (vw.w_o) cudaFree(vw.w_o);     if (vw.b_o) cudaFree(vw.b_o);
        if (vw.ln2_w) cudaFree(vw.ln2_w); if (vw.ln2_b) cudaFree(vw.ln2_b);
        if (vw.w_fc1) cudaFree(vw.w_fc1); if (vw.b_fc1) cudaFree(vw.b_fc1);
        if (vw.w_fc2) cudaFree(vw.w_fc2); if (vw.b_fc2) cudaFree(vw.b_fc2);
    }
    eng->vit_layers.clear();
    if (eng->v_map_head.probe) cudaFree(eng->v_map_head.probe);
    /* Note: w_q/w_k/w_v share one contiguous 3*D*D allocation rooted at w_q (and b_q/b_k/b_v at b_q). */
    if (eng->v_map_head.w_q) cudaFree(eng->v_map_head.w_q);
    if (eng->v_map_head.b_q) cudaFree(eng->v_map_head.b_q);
    if (eng->v_map_head.w_o) cudaFree(eng->v_map_head.w_o);
    if (eng->v_map_head.b_o) cudaFree(eng->v_map_head.b_o);
    if (eng->v_map_head.ln_w) cudaFree(eng->v_map_head.ln_w);
    if (eng->v_map_head.ln_b) cudaFree(eng->v_map_head.ln_b);
    if (eng->v_map_head.fc1_w) cudaFree(eng->v_map_head.fc1_w);
    if (eng->v_map_head.fc1_b) cudaFree(eng->v_map_head.fc1_b);
    if (eng->v_map_head.fc2_w) cudaFree(eng->v_map_head.fc2_w);
    if (eng->v_map_head.fc2_b) cudaFree(eng->v_map_head.fc2_b);
    eng->v_map_head = AeSigLipMapHeadW{};
    eng->weights_bytes = 0;
}

extern "C" int32_t ae_engine_load_safetensors(AeEngine *eng, const char *dir_path, AeError *err) {
    if (!eng || !dir_path) { ae_set_err(err, AE_ERR_INVALID_ARG, "null argument"); return AE_ERR_INVALID_ARG; }
    AeDeviceGuard dguard((int)eng->opts.device_id);
    std::lock_guard<std::mutex> lk(eng->mu);
    if (eng->loaded) { ae_set_err(err, AE_ERR_INVALID_ARG, "weights already loaded"); return AE_ERR_INVALID_ARG; }

    if (eng->cfg.profile != AE_PROFILE_QWEN3_EMBED &&
        eng->cfg.profile != AE_PROFILE_SIGLIP2_VIT &&
        eng->cfg.profile != AE_PROFILE_QWEN3_VL_EMBED) {
        ae_set_err(err, AE_ERR_INVALID_ARG, "unsupported profile for safetensors load");
        return AE_ERR_INVALID_ARG;
    }

    AeStArchive ar;
    std::string emsg;
    int32_t rc = ae_st_open_dir(ar, dir_path, emsg);
    if (rc != AE_OK) { ae_set_err(err, rc, emsg.c_str()); return rc; }

    if (eng->cfg.profile == AE_PROFILE_QWEN3_EMBED) {
        std::string pfx = ae_find_prefix(ar, "embed_tokens.weight", {"model.", ""});
        rc = ae_load_qwen3_lm_weights(eng, ar, pfx, emsg);
    } else if (eng->cfg.profile == AE_PROFILE_SIGLIP2_VIT) {
        rc = ae_load_siglip2_weights(eng, ar, emsg);
    } else {
        rc = ae_load_qwen3_vl_weights(eng, ar, emsg);
    }

    if (rc != AE_OK) {
        ae_free_weights(eng);
        ae_set_err(err, rc, emsg.c_str());
        return rc;
    }
    eng->loaded = true;
    eng->is_synthetic = false;
    ae_set_err(err, AE_OK, "");
    return AE_OK;
}

extern "C" int32_t ae_engine_load_synthetic_test_only(AeEngine *eng, uint64_t seed, AeError *err) {
    if (!eng) return AE_ERR_INVALID_ARG;
    AeDeviceGuard dguard((int)eng->opts.device_id);
    std::lock_guard<std::mutex> lk(eng->mu);
    if (eng->loaded) return AE_ERR_INVALID_ARG;
    const AeModelConfig &c = eng->cfg;
    if (c.profile != AE_PROFILE_QWEN3_EMBED || c.precision != AE_PREC_BF16) {
        ae_set_err(err, AE_ERR_INVALID_ARG, "synthetic test loader supports qwen3_embed BF16 only");
        return AE_ERR_INVALID_ARG;
    }
    uint64_t rng = seed ? seed : 0x9e3779b97f4a7c15ULL;

    if (c.profile == AE_PROFILE_QWEN3_EMBED) {
        uint32_t D = c.hidden_size, HqD = c.num_heads * c.head_dim, HkvD = c.num_kv_heads * c.head_dim;
        uint32_t Dqkv = HqD + 2u * HkvD, FFN = c.intermediate_size;
        eng->d_tok_emb = ae_alloc_bf16(eng, (size_t)c.vocab_size * D);
        eng->d_final_norm = ae_alloc_bf16(eng, D);
        if (!eng->d_tok_emb || !eng->d_final_norm) {
            ae_free_weights(eng);
            ae_set_err(err, AE_ERR_OOM, "OOM");
            return AE_ERR_OOM;
        }
        ae_fill_synth_bf16(eng->d_tok_emb, (size_t)c.vocab_size * D, rng, 0.02f);
        ae_fill_ones_bf16(eng->d_final_norm, D);
        eng->lm_layers.resize(c.num_layers);
        for (uint32_t l = 0u; l < c.num_layers; ++l) {
            AeLmLayerW &lw = eng->lm_layers[l];
            lw.attn_norm = ae_alloc_bf16(eng, D);
            lw.mlp_norm = ae_alloc_bf16(eng, D);
            lw.w_qkv = ae_alloc_bf16(eng, (size_t)Dqkv * D);
            lw.w_o = ae_alloc_bf16(eng, (size_t)D * HqD);
            lw.w_gate_up = ae_alloc_bf16(eng, (size_t)2u * FFN * D);
            lw.w_down = ae_alloc_bf16(eng, (size_t)D * FFN);
            if (!lw.attn_norm || !lw.mlp_norm || !lw.w_qkv || !lw.w_o || !lw.w_gate_up || !lw.w_down) {
                ae_free_weights(eng);
                ae_set_err(err, AE_ERR_OOM, "OOM");
                return AE_ERR_OOM;
            }
            ae_fill_ones_bf16(lw.attn_norm, D);
            ae_fill_ones_bf16(lw.mlp_norm, D);
            ae_fill_synth_bf16(lw.w_qkv, (size_t)Dqkv * D, rng, 0.02f);
            ae_fill_synth_bf16(lw.w_o, (size_t)D * HqD, rng, 0.02f);
            ae_fill_synth_bf16(lw.w_gate_up, (size_t)2u * FFN * D, rng, 0.02f);
            ae_fill_synth_bf16(lw.w_down, (size_t)D * FFN, rng, 0.02f);
            if (c.qk_norm) {
                lw.q_norm = ae_alloc_bf16(eng, c.head_dim);
                lw.k_norm = ae_alloc_bf16(eng, c.head_dim);
                if (!lw.q_norm || !lw.k_norm) {
                    ae_free_weights(eng);
                    ae_set_err(err, AE_ERR_OOM, "OOM");
                    return AE_ERR_OOM;
                }
                ae_fill_ones_bf16(lw.q_norm, c.head_dim);
                ae_fill_ones_bf16(lw.k_norm, c.head_dim);
            }
        }
    }
    eng->loaded = true;
    eng->is_synthetic = true;
    ae_set_err(err, AE_OK, "");
    return AE_OK;
}

extern "C" int32_t ae_engine_warmup_graphs(AeEngine *eng, AeError *err) {
    if (!eng) return AE_ERR_INVALID_ARG;
    AeDeviceGuard dguard((int)eng->opts.device_id);
    std::lock_guard<std::mutex> lk(eng->mu);
    if (!eng->loaded) { ae_set_err(err, AE_ERR_NOT_READY, "load weights before warmup"); return AE_ERR_NOT_READY; }
    if (eng->ready) { ae_set_err(err, AE_OK, ""); return AE_OK; } /* One-time transition before acquisition */

    const AeModelConfig &c = eng->cfg;
    bool capture = ((eng->opts.flags & AE_OPT_NO_GRAPH) == 0u) &&
                   ((eng->opts.flags & AE_OPT_SKIP_WARMUP_GRAPHS) == 0u);

    /* Initialize dummy valid device metadata in every slot for clean warmup & graph capture */
    for (uint32_t s = 0u; s < AE_NUM_SLOTS; ++s) {
        AeSlotData &sl = eng->slots[s];
        uint32_t one = 1u;
        int32_t cu[2] = {0, (c.profile == AE_PROFILE_SIGLIP2_VIT) ? 729 : 1};
        int32_t od = (int32_t)c.out_dim_max;
        cudaMemset(sl.d_token_ids, 0, (size_t)eng->opts.max_tokens * 4u);
        cudaMemset(sl.d_pos_ids, 0, (size_t)eng->opts.max_tokens * 4u);
        cudaMemset(sl.d_pos_3d, 0, (size_t)eng->opts.max_tokens * 12u);
        cudaMemset(sl.d_vis_slot, 0xff, (size_t)eng->opts.max_tokens * 4u); /* -1 */
        cudaMemcpy(sl.d_cu_seqlens, cu, sizeof(cu), cudaMemcpyHostToDevice);
        cudaMemcpy(sl.d_num_seqs, &one, sizeof(uint32_t), cudaMemcpyHostToDevice);
        cudaMemcpy(sl.d_out_dims, &od, sizeof(int32_t), cudaMemcpyHostToDevice);
        cudaMemset(sl.d_rgb_u8, 128, 4096u);
    }

    if (c.profile == AE_PROFILE_SIGLIP2_VIT) {
        for (int bi = 0; bi < (int)AE_NUM_IMG_BUCKETS; ++bi) {
            uint32_t B_b = AE_IMG_BUCKETS[bi];
            if (B_b > eng->opts.max_images || B_b > eng->opts.max_seqs ||
                (uint64_t)B_b * 729ULL > eng->opts.max_raw_patches) break;
            /* Pre-warm cuBLASLt algos once on slot 0 eager */
            if (ae_launch_siglip2_forward(eng, 0u, B_b, eng->s_compute) != cudaSuccess ||
                cudaStreamSynchronize(eng->s_compute) != cudaSuccess) {
                ae_set_err(err, AE_ERR_CAPTURE_FAILED, "SigLIP2 warmup failed");
                return AE_ERR_CAPTURE_FAILED;
            }
            if (capture) {
                for (uint32_t s = 0u; s < AE_NUM_SLOTS; ++s) {
                    cudaGraph_t g = nullptr;
                    if (cudaStreamBeginCapture(eng->s_compute, cudaStreamCaptureModeRelaxed) != cudaSuccess)
                        return AE_ERR_CAPTURE_FAILED;
                    cudaError_t lerr = ae_launch_siglip2_forward(eng, s, B_b, eng->s_compute);
                    cudaError_t eerr = cudaStreamEndCapture(eng->s_compute, &g);
                    if (lerr != cudaSuccess || eerr != cudaSuccess || !g) {
                        if (g) cudaGraphDestroy(g);
                        ae_set_err(err, AE_ERR_CAPTURE_FAILED, "SigLIP2 CUDA Graph capture failed");
                        return AE_ERR_CAPTURE_FAILED;
                    }
                    cudaGraphExec_t exec = nullptr;
                    if (cudaGraphInstantiateWithFlags(&exec, g, 0) != cudaSuccess) {
                        cudaGraphDestroy(g);
                        return AE_ERR_CAPTURE_FAILED;
                    }
                    cudaGraphDestroy(g);
                    eng->slots[s].vit_graphs[bi] = exec;
                }
            }
        }
    } else if (c.profile == AE_PROFILE_QWEN3_EMBED || c.profile == AE_PROFILE_QWEN3_VL_EMBED) {
        for (int bi = 0; bi < (int)AE_NUM_LM_BUCKETS; ++bi) {
            uint32_t T_b = AE_LM_BUCKETS[bi];
            if (T_b > eng->opts.max_tokens) break;
            uint32_t warm_nvis = (c.profile == AE_PROFILE_QWEN3_VL_EMBED) ? eng->opts.max_vis_tokens : 0u;
            /* Pre-warm cuBLASLt algos once on slot 0 eager */
            if (ae_launch_lm_forward(eng, 0u, T_b, warm_nvis, eng->s_compute) != cudaSuccess ||
                cudaStreamSynchronize(eng->s_compute) != cudaSuccess) {
                ae_set_err(err, AE_ERR_CAPTURE_FAILED, "LM warmup failed");
                return AE_ERR_CAPTURE_FAILED;
            }
            if (capture) {
                for (uint32_t s = 0u; s < AE_NUM_SLOTS; ++s) {
                    cudaGraph_t g = nullptr;
                    if (cudaStreamBeginCapture(eng->s_compute, cudaStreamCaptureModeRelaxed) != cudaSuccess)
                        return AE_ERR_CAPTURE_FAILED;
                    cudaError_t lerr = ae_launch_lm_forward(eng, s, T_b, warm_nvis, eng->s_compute);
                    cudaError_t eerr = cudaStreamEndCapture(eng->s_compute, &g);
                    if (lerr != cudaSuccess || eerr != cudaSuccess || !g) {
                        if (g) cudaGraphDestroy(g);
                        ae_set_err(err, AE_ERR_CAPTURE_FAILED, "LM CUDA Graph capture failed");
                        return AE_ERR_CAPTURE_FAILED;
                    }
                    cudaGraphExec_t exec = nullptr;
                    if (cudaGraphInstantiateWithFlags(&exec, g, 0) != cudaSuccess) {
                        cudaGraphDestroy(g);
                        return AE_ERR_CAPTURE_FAILED;
                    }
                    cudaGraphDestroy(g);
                    eng->slots[s].lm_graphs[bi] = exec;
                }
            }
        }
    }

    eng->ready = true;
    ae_set_err(err, AE_OK, "");
    return AE_OK;
}

/* -------------------------------------------------------------------------
 * 3-Slot Generation-Tagged Acquisition, Abort, M3 Validation, Submit, Poll, Wait, Release
 * ------------------------------------------------------------------------- */
extern "C" int32_t ae_engine_acquire_slot(
    AeEngine *eng, AeSlotLease *out_lease, AeSlotView *out_view, AeError *err)
{
    if (!eng || !out_lease || !out_view) { ae_set_err(err, AE_ERR_INVALID_ARG, "null arg"); return AE_ERR_INVALID_ARG; }
    if (eng->poisoned.load(std::memory_order_acquire)) {
        ae_set_err(err, AE_ERR_ENGINE_POISONED, "engine poisoned by fatal CUDA error");
        return AE_ERR_ENGINE_POISONED;
    }
    std::lock_guard<std::mutex> lk(eng->mu);
    if (!eng->ready) { ae_set_err(err, AE_ERR_NOT_READY, "engine not warmed up"); return AE_ERR_NOT_READY; }

    for (uint32_t s = 0u; s < AE_NUM_SLOTS; ++s) {
        AeSlotData &sl = eng->slots[s];
        if (sl.state == AE_SLOT_FREE) {
            sl.state = AE_SLOT_FILLING;
            sl.generation++;
            sl.touched_streams = 0u;
            sl.fences_recorded = 0u;

            out_lease->struct_size = sizeof(AeSlotLease);
            out_lease->abi_version = AE_ABI_VERSION;
            out_lease->slot_id = s;
            out_lease->reserved = 0u;
            out_lease->generation = sl.generation;

            out_view->struct_size = sizeof(AeSlotView);
            out_view->abi_version = AE_ABI_VERSION;
            out_view->max_tokens = eng->opts.max_tokens;
            out_view->max_seqs = eng->opts.max_seqs;
            out_view->max_images = eng->opts.max_images;
            out_view->out_dim_stride = eng->cfg.out_dim_max;
            out_view->rgb_cap_bytes = eng->opts.rgb_cap_bytes;
            out_view->token_ids = sl.h_token_ids;
            out_view->cu_seqlens = sl.h_cu_seqlens;
            out_view->pos_ids = sl.h_pos_ids;
            out_view->pos_3d = sl.h_pos_3d;
            out_view->out_dims = sl.h_out_dims;
            out_view->rgb_u8 = sl.h_rgb_u8;
            out_view->img_descs = sl.h_img_descs;
            out_view->out_embeds = sl.h_out_embeds;
            out_view->item_status = sl.h_item_status;
            ae_set_err(err, AE_OK, "");
            return AE_OK;
        }
    }
    ae_set_err(err, AE_ERR_NO_FREE_SLOT, "all 3 slots busy");
    return AE_ERR_NO_FREE_SLOT;
}

extern "C" int32_t ae_engine_abort_slot(AeEngine *eng, AeSlotLease lease, AeError *err) {
    if (!eng) return AE_ERR_INVALID_ARG;
    if (lease.slot_id >= AE_NUM_SLOTS) return AE_ERR_INVALID_LEASE;
    std::lock_guard<std::mutex> lk(eng->mu);
    AeSlotData &sl = eng->slots[lease.slot_id];
    if (sl.generation != lease.generation || sl.state != AE_SLOT_FILLING) {
        ae_set_err(err, AE_ERR_INVALID_LEASE, "abort requires active FILLING lease");
        return AE_ERR_INVALID_LEASE;
    }
    sl.state = AE_SLOT_FREE;
    ae_set_err(err, AE_OK, "");
    return AE_OK;
}

static void ae_recover_partial_submit(AeEngine *eng, AeSlotData &sl) {
    bool ok = true;
    if (sl.touched_streams & AE_STAGE_H2D)     ok &= (cudaStreamSynchronize(eng->s_h2d) == cudaSuccess);
    if (sl.touched_streams & AE_STAGE_COMPUTE) ok &= (cudaStreamSynchronize(eng->s_compute) == cudaSuccess);
    if (sl.touched_streams & AE_STAGE_D2H)     ok &= (cudaStreamSynchronize(eng->s_d2h) == cudaSuccess);
    if (!ok) {
        eng->poisoned.store(true, std::memory_order_release);
        sl.state = AE_SLOT_FAILED;
    } else {
        sl.state = AE_SLOT_FREE;
    }
}

extern "C" int32_t ae_engine_submit_slot(
    AeEngine *eng, AeSlotLease lease, const AeBatchDesc *desc, AeError *err)
{
    if (!eng || !desc) return AE_ERR_INVALID_ARG;
    if (eng->poisoned.load(std::memory_order_acquire)) {
        ae_set_err(err, AE_ERR_ENGINE_POISONED, "engine poisoned");
        return AE_ERR_ENGINE_POISONED;
    }
    if (desc->struct_size != sizeof(AeBatchDesc) || desc->abi_version != AE_ABI_VERSION) {
        ae_set_err(err, AE_ERR_ABI_MISMATCH, "AeBatchDesc ABI mismatch");
        return AE_ERR_ABI_MISMATCH;
    }
    if (lease.slot_id >= AE_NUM_SLOTS) return AE_ERR_INVALID_LEASE;

    std::lock_guard<std::mutex> lk(eng->mu);
    AeSlotData &sl = eng->slots[lease.slot_id];
    if (sl.generation != lease.generation || sl.state != AE_SLOT_FILLING) {
        ae_set_err(err, AE_ERR_INVALID_LEASE, "submit requires matching FILLING lease");
        return AE_ERR_INVALID_LEASE;
    }

    const AeModelConfig &c = eng->cfg;
    const AeRuntimeOpts &o = eng->opts;
    uint32_t B = desc->num_seqs;
    uint32_t T_real = desc->num_tokens;
    uint32_t n_imgs = desc->num_images;

    /* --- Invariant M3: Overflow-Free Descriptor & Endpoint Bounds Validation --- */
    if (B == 0u || B > o.max_seqs) { ae_set_err(err, AE_ERR_EMPTY_SEQ, "invalid num_seqs"); return AE_ERR_EMPTY_SEQ; }
    if (n_imgs > o.max_images || desc->rgb_used_bytes > o.rgb_cap_bytes) {
        ae_set_err(err, AE_ERR_INVALID_VIS_INDEX, "image count or rgb span exceeds slot cap");
        return AE_ERR_INVALID_VIS_INDEX;
    }

    if (c.profile == AE_PROFILE_SIGLIP2_VIT) {
        if (n_imgs != B) { ae_set_err(err, AE_ERR_INVALID_VIS_INDEX, "SigLIP2 requires num_images == num_seqs"); return AE_ERR_INVALID_VIS_INDEX; }
        if ((uint64_t)B * 729ULL > o.max_raw_patches) {
            ae_set_err(err, AE_ERR_INVALID_VIS_INDEX, "SigLIP2 batch exceeds max_raw_patches");
            return AE_ERR_INVALID_VIS_INDEX;
        }
        int ibi = ae_img_bucket_index(B);
        bool can_bucket = (ibi >= 0 && AE_IMG_BUCKETS[ibi] <= o.max_images &&
                           AE_IMG_BUCKETS[ibi] <= o.max_seqs &&
                           (uint64_t)AE_IMG_BUCKETS[ibi] * 729ULL <= o.max_raw_patches);
        uint32_t B_b = can_bucket ? AE_IMG_BUCKETS[ibi] : B;

        for (uint32_t i = 0u; i < B; ++i) {
            const AeImgDesc &im = sl.h_img_descs[i];
            if (im.height != 384u || im.width != 384u) {
                ae_set_err(err, AE_ERR_UNSUPPORTED_GEOMETRY, "SigLIP2 requires exact 384x384 RGB");
                return AE_ERR_UNSUPPORTED_GEOMETRY;
            }
            uint64_t expected_off = (uint64_t)i * 384ULL * 384ULL * 3ULL;
            if (im.rgb_off != expected_off || im.rgb_off > desc->rgb_used_bytes ||
                (384ULL * 384ULL * 3ULL) > desc->rgb_used_bytes - im.rgb_off) {
                ae_set_err(err, AE_ERR_INVALID_VIS_INDEX, "SigLIP2 requires contiguous packed 384x384 RGB offsets");
                return AE_ERR_INVALID_VIS_INDEX;
            }
        }
        /* Build per-image cu_seqlens [0, 729, 1458, ...] with zero-length dummy tail */
        for (uint32_t i = 0u; i <= B; ++i) sl.h_cu_seqlens[i] = (int32_t)(i * 729u);
        for (uint32_t i = B + 1u; i <= o.max_seqs; ++i) sl.h_cu_seqlens[i] = (int32_t)(B * 729u);
        *sl.h_num_seqs = B;

        AeDeviceGuard dguard((int)o.device_id);
        sl.state = AE_SLOT_SUBMITTED;
        sl.cur_num_seqs = B;
        sl.cur_num_tokens = B * 729u;
        sl.cur_bucket_tokens = B_b * 729u;
        sl.touched_streams = 0u;
        sl.fences_recorded = 0u;

        /* Stage 1: H2D */
        sl.touched_streams |= AE_STAGE_H2D;
        cudaError_t ce = cudaEventRecord(sl.ev_h2d_start, eng->s_h2d);
        if (ce == cudaSuccess) ce = cudaMemcpyAsync(sl.d_rgb_u8, sl.h_rgb_u8, desc->rgb_used_bytes, cudaMemcpyHostToDevice, eng->s_h2d);
        if (ce == cudaSuccess) ce = cudaMemcpyAsync(sl.d_cu_seqlens, sl.h_cu_seqlens, (size_t)(o.max_seqs + 1u) * 4u, cudaMemcpyHostToDevice, eng->s_h2d);
        if (ce == cudaSuccess) ce = cudaMemcpyAsync(sl.d_num_seqs, sl.h_num_seqs, sizeof(uint32_t), cudaMemcpyHostToDevice, eng->s_h2d);
        if (ce == cudaSuccess) ce = cudaEventRecord(sl.ev_h2d_done, eng->s_h2d);
        if (ce != cudaSuccess) { ae_recover_partial_submit(eng, sl); ae_set_err(err, AE_ERR_CUDA, "H2D failed"); return AE_ERR_CUDA; }
        sl.fences_recorded |= AE_STAGE_H2D;

        /* Stage 2: Compute */
        sl.touched_streams |= AE_STAGE_COMPUTE;
        ce = cudaStreamWaitEvent(eng->s_compute, sl.ev_h2d_done, 0u);
        bool use_g = can_bucket && ((desc->flags & AE_BATCH_FORCE_EAGER) == 0u) && (sl.vit_graphs[ibi] != nullptr);
        sl.cur_used_graph = use_g ? 1u : 0u;
        if (ce == cudaSuccess) {
            ce = use_g ? cudaGraphLaunch(sl.vit_graphs[ibi], eng->s_compute)
                       : ae_launch_siglip2_forward(eng, lease.slot_id, B_b, eng->s_compute);
        }
        if (ce == cudaSuccess) ce = cudaEventRecord(sl.ev_compute_done, eng->s_compute);
        if (ce != cudaSuccess) { ae_recover_partial_submit(eng, sl); ae_set_err(err, AE_ERR_CUDA, "SigLIP2 compute failed"); return AE_ERR_CUDA; }
        sl.fences_recorded |= AE_STAGE_COMPUTE;

        /* Stage 3: D2H */
        sl.touched_streams |= AE_STAGE_D2H;
        ce = cudaStreamWaitEvent(eng->s_d2h, sl.ev_compute_done, 0u);
        if (ce == cudaSuccess) ce = cudaMemcpyAsync(sl.h_out_embeds, sl.d_out_embeds, (size_t)B * c.out_dim_max * sizeof(float), cudaMemcpyDeviceToHost, eng->s_d2h);
        if (ce == cudaSuccess) ce = cudaMemcpyAsync(sl.h_item_status, sl.d_item_status, B, cudaMemcpyDeviceToHost, eng->s_d2h);
        if (ce == cudaSuccess) ce = cudaEventRecord(sl.ev_d2h_done, eng->s_d2h);
        if (ce != cudaSuccess) { ae_recover_partial_submit(eng, sl); ae_set_err(err, AE_ERR_CUDA, "D2H failed"); return AE_ERR_CUDA; }
        sl.fences_recorded |= AE_STAGE_D2H;
        ae_set_err(err, AE_OK, "");
        return AE_OK;
    }

    /* --- Text & Multimodal LM Validation --- */
    if (T_real < B || T_real > o.max_tokens) { ae_set_err(err, AE_ERR_INVALID_ARG, "num_tokens out of [B, max_tokens]"); return AE_ERR_INVALID_ARG; }
    if (c.profile != AE_PROFILE_QWEN3_VL_EMBED && n_imgs > 0u) {
        ae_set_err(err, AE_ERR_UNSUPPORTED_MODALITY, "images submitted to text-only profile");
        return AE_ERR_UNSUPPORTED_MODALITY;
    }

    int bi = ae_lm_bucket_index(T_real);
    bool fit_bucket = (bi >= 0 && AE_LM_BUCKETS[bi] <= o.max_tokens);
    uint32_t T_b = fit_bucket ? AE_LM_BUCKETS[bi] : T_real;
    AeDeviceGuard dguard((int)o.device_id);

    /* Bounded endpoint validation BEFORE any subtraction */
    if (sl.h_cu_seqlens[0] != 0) { ae_set_err(err, AE_ERR_INVALID_ARG, "cu_seqlens[0] != 0"); return AE_ERR_INVALID_ARG; }
    for (uint32_t b = 0u; b < B; ++b) {
        int32_t s0 = sl.h_cu_seqlens[b];
        int32_t s1 = sl.h_cu_seqlens[b + 1u];
        if (s0 < 0 || s1 <= s0 || (uint32_t)s1 > T_real) {
            ae_set_err(err, AE_ERR_EMPTY_SEQ, "non-monotonic or empty cu_seqlens");
            return AE_ERR_EMPTY_SEQ;
        }
        if ((uint32_t)(s1 - s0) > c.max_ctx) {
            ae_set_err(err, AE_ERR_INVALID_POS, "sequence length exceeds max_ctx");
            return AE_ERR_INVALID_POS;
        }
        int32_t od = sl.h_out_dims[b];
        if (od <= 0 || (uint32_t)od < c.min_allowed_dim || (uint32_t)od > c.out_dim_max) {
            ae_set_err(err, AE_ERR_INVALID_DIM, "out_dim outside allowed range");
            return AE_ERR_INVALID_DIM;
        }
    }
    if ((uint32_t)sl.h_cu_seqlens[B] != T_real) {
        ae_set_err(err, AE_ERR_INVALID_ARG, "cu_seqlens[B] != num_tokens");
        return AE_ERR_INVALID_ARG;
    }

    bool use_pos3d = (c.profile == AE_PROFILE_QWEN3_VL_EMBED);
    for (uint32_t t = 0u; t < T_real; ++t) {
        int32_t tid = sl.h_token_ids[t];
        if (tid < 0 || (uint32_t)tid >= c.vocab_size) {
            ae_set_err(err, AE_ERR_INVALID_TOKEN_ID, "token_id out of [0, vocab_size)");
            return AE_ERR_INVALID_TOKEN_ID;
        }
        if (c.profile == AE_PROFILE_ROBERTA_EMBED && (uint32_t)tid == c.pad_id) {
            ae_set_err(err, AE_ERR_PAD_TOKEN_IN_RAGGED, "pad_id forbidden in ragged RoBERTa input");
            return AE_ERR_PAD_TOKEN_IN_RAGGED;
        }
        if (use_pos3d) {
            for (uint32_t ax = 0u; ax < 3u; ++ax) {
                int32_t p = sl.h_pos_3d[t * 3u + ax];
                if (p < 0 || (uint32_t)p >= c.max_ctx) {
                    ae_set_err(err, AE_ERR_INVALID_POS, "pos_3d coordinate out of [0, max_ctx)");
                    return AE_ERR_INVALID_POS;
                }
            }
        } else {
            int32_t p = sl.h_pos_ids[t];
            if (p < 0 || (uint32_t)p >= c.max_ctx) {
                ae_set_err(err, AE_ERR_INVALID_POS, "pos_id out of [0, max_ctx)");
                return AE_ERR_INVALID_POS;
            }
        }
    }

    /* Qwen3-VL Vision Bijection Construction + Converse Completeness Scan */
    uint32_t total_vis_merged = 0u;
    if (c.profile == AE_PROFILE_QWEN3_VL_EMBED) {
        for (uint32_t t = 0u; t < T_b; ++t) sl.h_vis_slot[t] = -1;
        uint32_t raw_patches = 0u;
        for (uint32_t i = 0u; i < n_imgs; ++i) {
            const AeImgDesc &im = sl.h_img_descs[i];
            if (im.owner_seq >= B) { ae_set_err(err, AE_ERR_INVALID_VIS_INDEX, "image owner_seq OOB"); return AE_ERR_INVALID_VIS_INDEX; }
            if (im.height == 0u || im.height > 4096u || im.width == 0u || im.width > 4096u ||
                (im.height % 32u) != 0u || (im.width % 32u) != 0u) {
                ae_set_err(err, AE_ERR_UNSUPPORTED_GEOMETRY, "Qwen3-VL image must be non-zero <=4096 multiple of 32");
                return AE_ERR_UNSUPPORTED_GEOMETRY;
            }
            uint64_t img_bytes = (uint64_t)im.height * (uint64_t)im.width * 3ULL;
            if (im.rgb_off > desc->rgb_used_bytes || img_bytes > desc->rgb_used_bytes - im.rgb_off) {
                ae_set_err(err, AE_ERR_INVALID_VIS_INDEX, "Qwen3-VL RGB span OOB");
                return AE_ERR_INVALID_VIS_INDEX;
            }
            uint32_t n_raw = (im.height / 16u) * (im.width / 16u);
            uint32_t n_vis = n_raw / 4u;
            if (raw_patches + n_raw > o.max_raw_patches || total_vis_merged + n_vis > o.max_vis_tokens) {
                ae_set_err(err, AE_ERR_INVALID_VIS_INDEX, "vision patch/token budget exceeded");
                return AE_ERR_INVALID_VIS_INDEX;
            }
            uint32_t seq_s = (uint32_t)sl.h_cu_seqlens[im.owner_seq];
            uint32_t seq_e = (uint32_t)sl.h_cu_seqlens[im.owner_seq + 1u];
            /* Check tok_start BEFORE addition to prevent unsigned wrap! */
            if (im.tok_start < seq_s + 1u || im.tok_start >= seq_e || n_vis > seq_e - 1u - im.tok_start) {
                ae_set_err(err, AE_ERR_INVALID_VIS_INDEX, "image marker span outside owning sequence");
                return AE_ERR_INVALID_VIS_INDEX;
            }
            if ((uint32_t)sl.h_token_ids[im.tok_start - 1u] != c.v_vis_start_id ||
                (uint32_t)sl.h_token_ids[im.tok_start + n_vis] != c.v_vis_end_id) {
                ae_set_err(err, AE_ERR_ORPHAN_VISION_MARKER, "missing vision_start/vision_end markers");
                return AE_ERR_ORPHAN_VISION_MARKER;
            }
            for (uint32_t j = 0u; j < n_vis; ++j) {
                uint32_t t = im.tok_start + j;
                if ((uint32_t)sl.h_token_ids[t] != c.v_img_tok_id || sl.h_vis_slot[t] != -1) {
                    ae_set_err(err, AE_ERR_INVALID_VIS_INDEX, "duplicate or non-image-pad visual target");
                    return AE_ERR_INVALID_VIS_INDEX;
                }
                sl.h_vis_slot[t] = (int32_t)(total_vis_merged + j);
            }
            raw_patches += n_raw;
            total_vis_merged += n_vis;
        }
        /* Converse completeness scan (runs EVEN when n_imgs == 0!) */
        for (uint32_t t = 0u; t < T_real; ++t) {
            uint32_t tid = (uint32_t)sl.h_token_ids[t];
            if (tid == c.v_img_tok_id && sl.h_vis_slot[t] == -1) {
                ae_set_err(err, AE_ERR_ORPHAN_IMAGE_TOKEN, "orphan <|image_pad|> token without declared image");
                return AE_ERR_ORPHAN_IMAGE_TOKEN;
            }
            if (tid == c.v_vis_start_id && (t + 1u >= T_real || sl.h_vis_slot[t + 1u] == -1)) {
                ae_set_err(err, AE_ERR_ORPHAN_VISION_MARKER, "orphan <|vision_start|> marker");
                return AE_ERR_ORPHAN_VISION_MARKER;
            }
            if (tid == c.v_vis_end_id && (t == 0u || sl.h_vis_slot[t - 1u] == -1)) {
                ae_set_err(err, AE_ERR_ORPHAN_VISION_MARKER, "orphan <|vision_end|> marker");
                return AE_ERR_ORPHAN_VISION_MARKER;
            }
        }
    }

    /* Deterministic Bucket Tail Sanitization [T_real, T_b) */
    for (uint32_t t = T_real; t < T_b; ++t) {
        sl.h_token_ids[t] = 0;
        sl.h_pos_ids[t] = 0;
        sl.h_pos_3d[t * 3u + 0u] = 0;
        sl.h_pos_3d[t * 3u + 1u] = 0;
        sl.h_pos_3d[t * 3u + 2u] = 0;
    }
    for (uint32_t b = B + 1u; b <= o.max_seqs; ++b) sl.h_cu_seqlens[b] = (int32_t)T_real;
    for (uint32_t b = B; b < o.max_seqs; ++b) sl.h_out_dims[b] = (int32_t)c.out_dim_max;
    *sl.h_num_seqs = B;

    /* Transition FILLING -> SUBMITTED (host buffers now strictly read-only!) */
    sl.state = AE_SLOT_SUBMITTED;
    sl.cur_num_seqs = B;
    sl.cur_num_tokens = T_real;
    sl.cur_bucket_tokens = T_b;
    sl.touched_streams = 0u;
    sl.fences_recorded = 0u;

    /* Stage 1: H2D on S_h2d */
    sl.touched_streams |= AE_STAGE_H2D;
    cudaError_t ce = cudaEventRecord(sl.ev_h2d_start, eng->s_h2d);
    if (ce == cudaSuccess) ce = cudaMemcpyAsync(sl.d_token_ids, sl.h_token_ids, (size_t)T_b * 4u, cudaMemcpyHostToDevice, eng->s_h2d);
    if (ce == cudaSuccess) ce = cudaMemcpyAsync(sl.d_cu_seqlens, sl.h_cu_seqlens, (size_t)(o.max_seqs + 1u) * 4u, cudaMemcpyHostToDevice, eng->s_h2d);
    if (ce == cudaSuccess) ce = cudaMemcpyAsync(sl.d_out_dims, sl.h_out_dims, (size_t)o.max_seqs * 4u, cudaMemcpyHostToDevice, eng->s_h2d);
    if (ce == cudaSuccess) ce = cudaMemcpyAsync(sl.d_num_seqs, sl.h_num_seqs, sizeof(uint32_t), cudaMemcpyHostToDevice, eng->s_h2d);
    if (ce == cudaSuccess) {
        ce = use_pos3d
            ? cudaMemcpyAsync(sl.d_pos_3d, sl.h_pos_3d, (size_t)T_b * 12u, cudaMemcpyHostToDevice, eng->s_h2d)
            : cudaMemcpyAsync(sl.d_pos_ids, sl.h_pos_ids, (size_t)T_b * 4u, cudaMemcpyHostToDevice, eng->s_h2d);
    }
    if (ce == cudaSuccess && c.profile == AE_PROFILE_QWEN3_VL_EMBED) {
        ce = cudaMemcpyAsync(sl.d_vis_slot, sl.h_vis_slot, (size_t)T_b * 4u, cudaMemcpyHostToDevice, eng->s_h2d);
        if (ce == cudaSuccess && n_imgs > 0u) {
            ce = cudaMemcpyAsync(sl.d_rgb_u8, sl.h_rgb_u8, desc->rgb_used_bytes, cudaMemcpyHostToDevice, eng->s_h2d);
        }
    }
    if (ce == cudaSuccess) ce = cudaEventRecord(sl.ev_h2d_done, eng->s_h2d);
    if (ce != cudaSuccess) { ae_recover_partial_submit(eng, sl); ae_set_err(err, AE_ERR_CUDA, "H2D failed"); return AE_ERR_CUDA; }
    sl.fences_recorded |= AE_STAGE_H2D;

    /* Stage 2: Compute on S_compute (waits ev_h2d_done[s]) */
    sl.touched_streams |= AE_STAGE_COMPUTE;
    ce = cudaStreamWaitEvent(eng->s_compute, sl.ev_h2d_done, 0u);
    if (ce == cudaSuccess && c.profile == AE_PROFILE_QWEN3_VL_EMBED && n_imgs > 0u) {
        ce = ae_launch_qwen3_vl_vision(eng, lease.slot_id, n_imgs, sl.h_img_descs, eng->s_compute);
    }
    bool use_g = fit_bucket && ((desc->flags & AE_BATCH_FORCE_EAGER) == 0u) && (sl.lm_graphs[bi] != nullptr);
    sl.cur_used_graph = use_g ? 1u : 0u;
    if (ce == cudaSuccess) {
        ce = use_g ? cudaGraphLaunch(sl.lm_graphs[bi], eng->s_compute)
                   : ae_launch_lm_forward(eng, lease.slot_id, T_b, total_vis_merged, eng->s_compute);
    }
    if (ce == cudaSuccess) ce = cudaEventRecord(sl.ev_compute_done, eng->s_compute);
    if (ce != cudaSuccess) { ae_recover_partial_submit(eng, sl); ae_set_err(err, AE_ERR_CUDA, "compute failed"); return AE_ERR_CUDA; }
    sl.fences_recorded |= AE_STAGE_COMPUTE;

    /* Stage 3: D2H on S_d2h (waits ev_compute_done[s]) */
    sl.touched_streams |= AE_STAGE_D2H;
    ce = cudaStreamWaitEvent(eng->s_d2h, sl.ev_compute_done, 0u);
    if (ce == cudaSuccess) ce = cudaMemcpyAsync(sl.h_out_embeds, sl.d_out_embeds, (size_t)B * c.out_dim_max * sizeof(float), cudaMemcpyDeviceToHost, eng->s_d2h);
    if (ce == cudaSuccess) ce = cudaMemcpyAsync(sl.h_item_status, sl.d_item_status, B, cudaMemcpyDeviceToHost, eng->s_d2h);
    if (ce == cudaSuccess) ce = cudaEventRecord(sl.ev_d2h_done, eng->s_d2h);
    if (ce != cudaSuccess) { ae_recover_partial_submit(eng, sl); ae_set_err(err, AE_ERR_CUDA, "D2H failed"); return AE_ERR_CUDA; }
    sl.fences_recorded |= AE_STAGE_D2H;

    ae_set_err(err, AE_OK, "");
    return AE_OK;
}

static void ae_populate_stats(const AeSlotData &sl, AeBatchStats *stats) {
    if (!stats) return;
    stats->struct_size = sizeof(AeBatchStats);
    stats->abi_version = AE_ABI_VERSION;
    stats->bucket_tokens = sl.cur_bucket_tokens;
    stats->used_graph = sl.cur_used_graph;
    uint32_t nf = 0u, zn = 0u;
    for (uint32_t b = 0u; b < sl.cur_num_seqs; ++b) {
        if (sl.h_item_status[b] == AE_ITEM_ERR_NONFINITE) nf++;
        if (sl.h_item_status[b] == AE_ITEM_WARN_ZERO_NORM) zn++;
    }
    stats->num_nonfinite = nf;
    stats->num_zero_norm = zn;
    cudaEventElapsedTime(&stats->h2d_ms, sl.ev_h2d_start, sl.ev_h2d_done);
    cudaEventElapsedTime(&stats->compute_ms, sl.ev_h2d_done, sl.ev_compute_done);
    cudaEventElapsedTime(&stats->d2h_ms, sl.ev_compute_done, sl.ev_d2h_done);
    cudaEventElapsedTime(&stats->total_ms, sl.ev_h2d_start, sl.ev_d2h_done);
}

extern "C" int32_t ae_engine_query_slot(
    AeEngine *eng, AeSlotLease lease, AeBatchStats *stats, AeError *err)
{
    if (!eng || lease.slot_id >= AE_NUM_SLOTS) return AE_ERR_INVALID_LEASE;
    std::lock_guard<std::mutex> lk(eng->mu);
    AeSlotData &sl = eng->slots[lease.slot_id];
    if (sl.generation != lease.generation || (sl.state != AE_SLOT_SUBMITTED && sl.state != AE_SLOT_DONE)) {
        ae_set_err(err, AE_ERR_INVALID_LEASE, "query requires SUBMITTED or DONE lease");
        return AE_ERR_INVALID_LEASE;
    }
    if (sl.state == AE_SLOT_DONE) {
        ae_populate_stats(sl, stats);
        ae_set_err(err, AE_OK, "");
        return AE_OK;
    }
    cudaError_t ce = cudaEventQuery(sl.ev_d2h_done);
    if (ce == cudaErrorNotReady) {
        ae_set_err(err, AE_ERR_NOT_READY, "in flight");
        return AE_ERR_NOT_READY;
    }
    if (ce != cudaSuccess) {
        eng->poisoned.store(true, std::memory_order_release);
        sl.state = AE_SLOT_FAILED;
        ae_set_err(err, AE_ERR_ENGINE_POISONED, cudaGetErrorString(ce));
        return AE_ERR_ENGINE_POISONED;
    }
    sl.state = AE_SLOT_DONE;
    ae_populate_stats(sl, stats);
    ae_set_err(err, AE_OK, "");
    return AE_OK;
}

extern "C" int32_t ae_engine_wait_slot(
    AeEngine *eng, AeSlotLease lease, AeBatchStats *stats, AeError *err)
{
    if (!eng || lease.slot_id >= AE_NUM_SLOTS) return AE_ERR_INVALID_LEASE;
    cudaEvent_t ev = nullptr;
    {
        std::lock_guard<std::mutex> lk(eng->mu);
        AeSlotData &sl = eng->slots[lease.slot_id];
        if (sl.generation != lease.generation || (sl.state != AE_SLOT_SUBMITTED && sl.state != AE_SLOT_DONE)) {
            ae_set_err(err, AE_ERR_INVALID_LEASE, "wait requires SUBMITTED or DONE lease");
            return AE_ERR_INVALID_LEASE;
        }
        if (sl.state == AE_SLOT_DONE) {
            ae_populate_stats(sl, stats);
            ae_set_err(err, AE_OK, "");
            return AE_OK;
        }
        ev = sl.ev_d2h_done;
    }
    cudaError_t ce = cudaEventSynchronize(ev);
    std::lock_guard<std::mutex> lk(eng->mu);
    AeSlotData &sl = eng->slots[lease.slot_id];
    /* Revalidate BOTH generation AND active state (rejects FREE/released lease!) */
    if (sl.generation != lease.generation ||
        (sl.state != AE_SLOT_SUBMITTED && sl.state != AE_SLOT_DONE)) {
        ae_set_err(err, AE_ERR_INVALID_LEASE, "slot lease superseded or released during wait");
        return AE_ERR_INVALID_LEASE;
    }
    if (ce != cudaSuccess) {
        eng->poisoned.store(true, std::memory_order_release);
        sl.state = AE_SLOT_FAILED;
        ae_set_err(err, AE_ERR_ENGINE_POISONED, cudaGetErrorString(ce));
        return AE_ERR_ENGINE_POISONED;
    }
    if (sl.state == AE_SLOT_SUBMITTED) sl.state = AE_SLOT_DONE;
    ae_populate_stats(sl, stats);
    ae_set_err(err, AE_OK, "");
    return AE_OK;
}

extern "C" int32_t ae_engine_release_slot(AeEngine *eng, AeSlotLease lease, AeError *err) {
    if (!eng || lease.slot_id >= AE_NUM_SLOTS) return AE_ERR_INVALID_LEASE;
    std::lock_guard<std::mutex> lk(eng->mu);
    AeSlotData &sl = eng->slots[lease.slot_id];
    if (sl.generation != lease.generation || sl.state != AE_SLOT_DONE) {
        ae_set_err(err, AE_ERR_INVALID_LEASE, "release requires DONE lease");
        return AE_ERR_INVALID_LEASE;
    }
    sl.state = AE_SLOT_FREE;
    ae_set_err(err, AE_OK, "");
    return AE_OK;
}

extern "C" int32_t ae_engine_get_hbm_stats(AeEngine *eng, AeHbmStats *out, AeError *err) {
    if (!eng || !out) return AE_ERR_INVALID_ARG;
    out->struct_size = sizeof(AeHbmStats);
    out->abi_version = AE_ABI_VERSION;
    out->weights_bytes = eng->weights_bytes;
    out->arena_vis_out_bytes = eng->arena_vis_out_bytes;
    out->arena_work_bytes = eng->arena_work_bytes;
    out->staging_device_bytes = eng->staging_device_bytes;
    out->staging_host_pinned_bytes = eng->staging_host_bytes;
    out->workspace_bytes = eng->blas.workspace_bytes;
    out->kv_cache_bytes = 0ULL; /* STRICT ZERO KV CACHE */
    out->total_allocated_bytes = eng->weights_bytes + eng->arena_vis_out_bytes +
                                 eng->arena_work_bytes + eng->staging_device_bytes +
                                 eng->blas.workspace_bytes;
    size_t free_b = 0, tot_b = 0;
    cudaMemGetInfo(&free_b, &tot_b);
    out->cuda_free_bytes = (uint64_t)free_b;
    out->cuda_total_bytes = (uint64_t)tot_b;
    ae_set_err(err, AE_OK, "");
    return AE_OK;
}

extern "C" void ae_engine_destroy(AeEngine *eng) {
    if (!eng) return;
    if (eng->s_h2d) cudaStreamSynchronize(eng->s_h2d);
    if (eng->s_compute) cudaStreamSynchronize(eng->s_compute);
    if (eng->s_d2h) cudaStreamSynchronize(eng->s_d2h);

    for (uint32_t s = 0u; s < AE_NUM_SLOTS; ++s) {
        AeSlotData &sl = eng->slots[s];
        for (uint32_t i = 0u; i < AE_NUM_LM_BUCKETS; ++i)
            if (sl.lm_graphs[i]) cudaGraphExecDestroy(sl.lm_graphs[i]);
        for (uint32_t i = 0u; i < AE_NUM_IMG_BUCKETS; ++i)
            if (sl.vit_graphs[i]) cudaGraphExecDestroy(sl.vit_graphs[i]);
        if (sl.ev_h2d_start) cudaEventDestroy(sl.ev_h2d_start);
        if (sl.ev_h2d_done) cudaEventDestroy(sl.ev_h2d_done);
        if (sl.ev_compute_done) cudaEventDestroy(sl.ev_compute_done);
        if (sl.ev_d2h_done) cudaEventDestroy(sl.ev_d2h_done);
        if (sl.h_token_ids) cudaFreeHost(sl.h_token_ids);
        if (sl.h_cu_seqlens) cudaFreeHost(sl.h_cu_seqlens);
        if (sl.h_pos_ids) cudaFreeHost(sl.h_pos_ids);
        if (sl.h_pos_3d) cudaFreeHost(sl.h_pos_3d);
        if (sl.h_vis_slot) cudaFreeHost(sl.h_vis_slot);
        if (sl.h_out_dims) cudaFreeHost(sl.h_out_dims);
        if (sl.h_num_seqs) cudaFreeHost(sl.h_num_seqs);
        if (sl.h_rgb_u8) cudaFreeHost(sl.h_rgb_u8);
        if (sl.h_img_descs) cudaFreeHost(sl.h_img_descs);
        if (sl.h_out_embeds) cudaFreeHost(sl.h_out_embeds);
        if (sl.h_item_status) cudaFreeHost(sl.h_item_status);
        if (sl.d_token_ids) cudaFree(sl.d_token_ids);
        if (sl.d_cu_seqlens) cudaFree(sl.d_cu_seqlens);
        if (sl.d_pos_ids) cudaFree(sl.d_pos_ids);
        if (sl.d_pos_3d) cudaFree(sl.d_pos_3d);
        if (sl.d_vis_slot) cudaFree(sl.d_vis_slot);
        if (sl.d_out_dims) cudaFree(sl.d_out_dims);
        if (sl.d_num_seqs) cudaFree(sl.d_num_seqs);
        if (sl.d_rgb_u8) cudaFree(sl.d_rgb_u8);
        if (sl.d_out_embeds) cudaFree(sl.d_out_embeds);
        if (sl.d_item_status) cudaFree(sl.d_item_status);
    }

    if (eng->d_arena_vis_out) cudaFree(eng->d_arena_vis_out);
    if (eng->d_arena_work) cudaFree(eng->d_arena_work);
    if (eng->d_cos_tab) cudaFree(eng->d_cos_tab);
    if (eng->d_sin_tab) cudaFree(eng->d_sin_tab);
    for (auto &kv : eng->vit_rope_cache) {
        if (kv.second.first) cudaFree(kv.second.first);
        if (kv.second.second) cudaFree(kv.second.second);
    }
    eng->vit_rope_cache.clear();
    eng->d_vit_cos_2d = nullptr;
    eng->d_vit_sin_2d = nullptr;
    ae_free_weights(eng);

    eng->blas.destroy();
    if (eng->s_h2d) cudaStreamDestroy(eng->s_h2d);
    if (eng->s_compute) cudaStreamDestroy(eng->s_compute);
    if (eng->s_d2h) cudaStreamDestroy(eng->s_d2h);
    delete eng;
}

/* -------------------------------------------------------------------------
 * Flat-argument C-ABI helpers for Pure Alien (.aln) extern-c FFI
 * ------------------------------------------------------------------------- */
extern "C" int32_t ae_ffi_create_preset(
    uint32_t profile_id, uint32_t precision,
    uint32_t max_tokens, uint32_t max_seqs, uint32_t max_images,
    uint32_t flags, void **out_eng)
{
    if (!out_eng) return AE_ERR_INVALID_ARG;
    AeModelConfig cfg;
    if (profile_id == AE_PROFILE_QWEN3_EMBED) ae_config_init_qwen3_embed_0_6b(&cfg);
    else if (profile_id == AE_PROFILE_SIGLIP2_VIT) ae_config_init_siglip2_so400m_384(&cfg);
    else if (profile_id == AE_PROFILE_QWEN3_VL_EMBED) ae_config_init_qwen3_vl_8b(&cfg);
    else return AE_ERR_INVALID_ARG;
    cfg.precision = precision;

    AeRuntimeOpts opts;
    ae_runtime_opts_default(&opts);
    opts.flags = flags;
    if (max_tokens > 0u) opts.max_tokens = max_tokens;
    if (max_seqs > 0u) opts.max_seqs = max_seqs;
    if (max_images > 0u) opts.max_images = max_images;

    AeEngine *eng = nullptr;
    AeError err{};
    int32_t rc = ae_engine_create(&cfg, &opts, &eng, &err);
    if (rc != AE_OK) fprintf(stderr, "[AlienEmbed] create error %d: %s\n", rc, err.msg);
    *out_eng = eng;
    return rc;
}

extern "C" int32_t ae_ffi_load_safetensors(void *eng, const char *dir_path) {
    AeError err{};
    int32_t rc = ae_engine_load_safetensors((AeEngine *)eng, dir_path, &err);
    if (rc != AE_OK) fprintf(stderr, "[AlienEmbed] load error %d: %s\n", rc, err.msg);
    return rc;
}

extern "C" int32_t ae_ffi_load_synthetic(void *eng, uint64_t seed) {
    AeError err{};
    return ae_engine_load_synthetic_test_only((AeEngine *)eng, seed, &err);
}

extern "C" int32_t ae_ffi_warmup(void *eng) {
    AeError err{};
    int32_t rc = ae_engine_warmup_graphs((AeEngine *)eng, &err);
    if (rc != AE_OK) fprintf(stderr, "[AlienEmbed] warmup error %d: %s\n", rc, err.msg);
    return rc;
}

extern "C" int32_t ae_ffi_acquire_slot(void *eng, uint64_t *out_slot_and_gen, void **out_ptrs_9) {
    if (!eng || !out_slot_and_gen || !out_ptrs_9) return AE_ERR_INVALID_ARG;
    AeSlotLease lease{};
    AeSlotView view{};
    AeError err{};
    int32_t rc = ae_engine_acquire_slot((AeEngine *)eng, &lease, &view, &err);
    if (rc != AE_OK) return rc;
    out_slot_and_gen[0] = (uint64_t)lease.slot_id;
    out_slot_and_gen[1] = lease.generation;
    out_ptrs_9[0] = view.token_ids;
    out_ptrs_9[1] = view.cu_seqlens;
    out_ptrs_9[2] = view.pos_ids;
    out_ptrs_9[3] = view.pos_3d;
    out_ptrs_9[4] = view.out_dims;
    out_ptrs_9[5] = view.rgb_u8;
    out_ptrs_9[6] = view.img_descs;
    out_ptrs_9[7] = view.out_embeds;
    out_ptrs_9[8] = view.item_status;
    return AE_OK;
}

extern "C" int32_t ae_ffi_abort_slot(void *eng, uint32_t slot_id, uint64_t gen) {
    AeSlotLease lease{sizeof(AeSlotLease), AE_ABI_VERSION, slot_id, 0u, gen};
    AeError err{};
    return ae_engine_abort_slot((AeEngine *)eng, lease, &err);
}

extern "C" int32_t ae_ffi_submit_slot(
    void *eng, uint32_t slot_id, uint64_t gen,
    uint32_t num_seqs, uint32_t num_tokens, uint32_t num_images, uint32_t flags, uint64_t rgb_used_bytes)
{
    AeSlotLease lease{sizeof(AeSlotLease), AE_ABI_VERSION, slot_id, 0u, gen};
    AeBatchDesc desc{sizeof(AeBatchDesc), AE_ABI_VERSION, num_seqs, num_tokens, num_images, flags, rgb_used_bytes};
    AeError err{};
    int32_t rc = ae_engine_submit_slot((AeEngine *)eng, lease, &desc, &err);
    if (rc != AE_OK) fprintf(stderr, "[AlienEmbed] submit error %d: %s\n", rc, err.msg);
    return rc;
}

extern "C" int32_t ae_ffi_query_slot(void *eng, uint32_t slot_id, uint64_t gen, float *out_stats_4) {
    AeSlotLease lease{sizeof(AeSlotLease), AE_ABI_VERSION, slot_id, 0u, gen};
    AeBatchStats st{};
    AeError err{};
    int32_t rc = ae_engine_query_slot((AeEngine *)eng, lease, &st, &err);
    if (rc == AE_OK && out_stats_4) {
        out_stats_4[0] = st.h2d_ms; out_stats_4[1] = st.compute_ms;
        out_stats_4[2] = st.d2h_ms; out_stats_4[3] = st.total_ms;
    }
    return rc;
}

extern "C" int32_t ae_ffi_wait_slot(void *eng, uint32_t slot_id, uint64_t gen, float *out_stats_4) {
    AeSlotLease lease{sizeof(AeSlotLease), AE_ABI_VERSION, slot_id, 0u, gen};
    AeBatchStats st{};
    AeError err{};
    int32_t rc = ae_engine_wait_slot((AeEngine *)eng, lease, &st, &err);
    if (rc == AE_OK && out_stats_4) {
        out_stats_4[0] = st.h2d_ms; out_stats_4[1] = st.compute_ms;
        out_stats_4[2] = st.d2h_ms; out_stats_4[3] = st.total_ms;
    }
    return rc;
}

extern "C" int32_t ae_ffi_release_slot(void *eng, uint32_t slot_id, uint64_t gen) {
    AeSlotLease lease{sizeof(AeSlotLease), AE_ABI_VERSION, slot_id, 0u, gen};
    AeError err{};
    return ae_engine_release_slot((AeEngine *)eng, lease, &err);
}

extern "C" int32_t ae_ffi_get_hbm_stats(void *eng, uint64_t *out_u64_10) {
    AeHbmStats hs{};
    AeError err{};
    int32_t rc = ae_engine_get_hbm_stats((AeEngine *)eng, &hs, &err);
    if (rc == AE_OK && out_u64_10) {
        out_u64_10[0] = hs.weights_bytes;
        out_u64_10[1] = hs.arena_vis_out_bytes;
        out_u64_10[2] = hs.arena_work_bytes;
        out_u64_10[3] = hs.staging_device_bytes;
        out_u64_10[4] = hs.staging_host_pinned_bytes;
        out_u64_10[5] = hs.workspace_bytes;
        out_u64_10[6] = hs.kv_cache_bytes;
        out_u64_10[7] = hs.total_allocated_bytes;
        out_u64_10[8] = hs.cuda_free_bytes;
        out_u64_10[9] = hs.cuda_total_bytes;
    }
    return rc;
}

extern "C" void ae_ffi_destroy(void *eng) { ae_engine_destroy((AeEngine *)eng); }
