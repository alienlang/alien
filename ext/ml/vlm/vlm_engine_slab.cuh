/* AlienVLM Static Arena Slab Carving & Precomputed RoPE Table Init (<= 200 lines). */
#ifndef ALIEN_VLM_ENGINE_SLAB_CUH
#define ALIEN_VLM_ENGINE_SLAB_CUH

#include <cmath>
#include <vector>
#include "vlm_internal.cuh"

static inline uint64_t vlm_round_half_even_div(uint64_t n, uint64_t f) {
    uint64_t q = n / f, r = n % f, r2 = r * 2ULL;
    if (r2 < f) return q;
    if (r2 > f) return q + 1ULL;
    return (q & 1ULL) ? (q + 1ULL) : q;
}

static inline void vlm_carve_engine_slab(VlmEngine *e) {
    uint8_t *cur = (uint8_t *)e->d_slab;
    const VlmModelConfig &c = e->cfg;
    if (c.family == VLM_FAMILY_QWEN25_VL) {
        uint64_t Hv = c.vit_hidden, Iv = c.vit_inter_pad, Hl = c.llm_hidden, Il = c.llm_inter;
        uint64_t Kvl = (uint64_t)c.llm_kv_heads * c.llm_head_dim, Hm = 4ULL * Hv;
        uint64_t Np = c.max_patches, Mv = c.max_vis, Sp = c.max_prefill, Bm = c.max_batch, V = c.vocab_size;
        /* W_vit */
        e->q_patch_vid = (__nv_bfloat16 *)vlm_carve_ptr(&cur, Hv * 1176ULL * 2ULL);
        e->q_patch_img = (__nv_bfloat16 *)vlm_carve_ptr(&cur, Hv * 592ULL * 2ULL);
        e->q_m_ln = (__nv_bfloat16 *)vlm_carve_ptr(&cur, Hv * 2ULL);
        e->q_m_w0 = (__nv_bfloat16 *)vlm_carve_ptr(&cur, Hm * Hm * 2ULL);
        e->q_m_b0 = (__nv_bfloat16 *)vlm_carve_ptr(&cur, Hm * 2ULL);
        e->q_m_w2 = (__nv_bfloat16 *)vlm_carve_ptr(&cur, Hl * Hm * 2ULL);
        e->q_m_b2 = (__nv_bfloat16 *)vlm_carve_ptr(&cur, Hl * 2ULL);
        for (uint32_t l = 0; l < c.vit_depth; ++l) {
            VlmQwenVitLayerPtrs &w = e->q_vit[l];
            w.norm1  = (__nv_bfloat16 *)vlm_carve_ptr(&cur, Hv * 2ULL);
            w.qkv_w  = (__nv_bfloat16 *)vlm_carve_ptr(&cur, 3ULL * Hv * Hv * 2ULL);
            w.qkv_b  = (__nv_bfloat16 *)vlm_carve_ptr(&cur, 3ULL * Hv * 2ULL);
            w.proj_w = (__nv_bfloat16 *)vlm_carve_ptr(&cur, Hv * Hv * 2ULL);
            w.proj_b = (__nv_bfloat16 *)vlm_carve_ptr(&cur, Hv * 2ULL);
            w.norm2  = (__nv_bfloat16 *)vlm_carve_ptr(&cur, Hv * 2ULL);
            w.gu_w   = (__nv_bfloat16 *)vlm_carve_ptr(&cur, 2ULL * Iv * Hv * 2ULL);
            w.gu_b   = (__nv_bfloat16 *)vlm_carve_ptr(&cur, 2ULL * Iv * 2ULL);
            w.down_w = (__nv_bfloat16 *)vlm_carve_ptr(&cur, Hv * Iv * 2ULL);
            w.down_b = (__nv_bfloat16 *)vlm_carve_ptr(&cur, Hv * 2ULL);
        }
        /* W_llm */
        e->q_embed = (__nv_bfloat16 *)vlm_carve_ptr(&cur, V * Hl * 2ULL);
        e->q_final_norm = (__nv_bfloat16 *)vlm_carve_ptr(&cur, Hl * 2ULL);
        e->q_lm_head = c.tie_word_emb ? e->q_embed : (__nv_bfloat16 *)vlm_carve_ptr(&cur, V * Hl * 2ULL);
        for (uint32_t l = 0; l < c.llm_layers; ++l) {
            VlmQwenLlmLayerPtrs &w = e->q_llm[l];
            w.in_norm   = (__nv_bfloat16 *)vlm_carve_ptr(&cur, Hl * 2ULL);
            w.qkv_w     = (__nv_bfloat16 *)vlm_carve_ptr(&cur, (Hl + 2ULL * Kvl) * Hl * 2ULL);
            w.qkv_b     = (__nv_bfloat16 *)vlm_carve_ptr(&cur, (Hl + 2ULL * Kvl) * 2ULL);
            w.o_w       = (__nv_bfloat16 *)vlm_carve_ptr(&cur, Hl * Hl * 2ULL);
            w.post_norm = (__nv_bfloat16 *)vlm_carve_ptr(&cur, Hl * 2ULL);
            w.gu_w      = (__nv_bfloat16 *)vlm_carve_ptr(&cur, 2ULL * Il * Hl * 2ULL);
            w.down_w    = (__nv_bfloat16 *)vlm_carve_ptr(&cur, Hl * Il * 2ULL);
        }
        /* KV cache */
        e->d_kv_cache = (__nv_bfloat16 *)vlm_carve_ptr(&cur, (uint64_t)c.llm_layers * 2ULL * c.max_pages * c.page_size * Kvl * 2ULL);
        /* A_persist (13 itemized buffers) */
        e->d_vis_embed_buf   = (__nv_bfloat16 *)vlm_carve_ptr(&cur, Mv * Hl * 2ULL);
        e->d_rope3d_cos_sin  = (float *)vlm_carve_ptr(&cur, 2ULL * c.max_rope_pos * (c.llm_head_dim / 2ULL) * 4ULL);
        e->d_rope2d_cos_sin  = (float *)vlm_carve_ptr(&cur, 2ULL * c.max_grid_side * (c.vit_head_dim / 4ULL) * 4ULL);
        e->d_win_idx         = (int32_t *)vlm_carve_ptr(&cur, Mv * 4ULL);
        e->d_rev_idx         = (int32_t *)vlm_carve_ptr(&cur, Mv * 4ULL);
        e->d_cu_seqlens      = (int32_t *)vlm_carve_ptr(&cur, (Np / 4ULL + 1ULL) * 4ULL);
        e->d_cu_win_seqlens  = (int32_t *)vlm_carve_ptr(&cur, (Np / 4ULL + 1ULL) * 4ULL);
        e->d_prefill_tok_ids = (int32_t *)vlm_carve_ptr(&cur, Sp * 4ULL);
        e->d_prefill_pos_3d  = (int32_t *)vlm_carve_ptr(&cur, 3ULL * Sp * 4ULL);
        e->d_vis_scatter_idx = (uint32_t *)vlm_carve_ptr(&cur, Sp * 8ULL);
        e->d_page_table      = (uint32_t *)vlm_carve_ptr(&cur, Bm * c.max_pages * 4ULL);
        e->d_out_tokens      = (int32_t *)vlm_carve_ptr(&cur, Bm * c.max_gen * 4ULL);
        e->d_ctrl            = (VlmDeviceCtrl *)vlm_carve_ptr(&cur, 8192ULL);
        e->d_work_base       = cur;
    } else {
        uint64_t H = c.vit_hidden, I = c.vit_inter;
        e->s_patch_w = (__nv_bfloat16 *)vlm_carve_ptr(&cur, H * 592ULL * 2ULL);
        e->s_patch_b = (__nv_bfloat16 *)vlm_carve_ptr(&cur, H * 2ULL);
        e->s_pos_emb = (__nv_bfloat16 *)vlm_carve_ptr(&cur, 729ULL * H * 2ULL);
        e->s_post_ln_w = (__nv_bfloat16 *)vlm_carve_ptr(&cur, H * 2ULL);
        e->s_post_ln_b = (__nv_bfloat16 *)vlm_carve_ptr(&cur, H * 2ULL);
        e->s_probe = (__nv_bfloat16 *)vlm_carve_ptr(&cur, H * 2ULL);
        e->s_head_in_w = (__nv_bfloat16 *)vlm_carve_ptr(&cur, 3ULL * H * H * 2ULL);
        e->s_head_in_b = (__nv_bfloat16 *)vlm_carve_ptr(&cur, 3ULL * H * 2ULL);
        e->s_head_o_w = (__nv_bfloat16 *)vlm_carve_ptr(&cur, H * H * 2ULL);
        e->s_head_o_b = (__nv_bfloat16 *)vlm_carve_ptr(&cur, H * 2ULL);
        e->s_head_ln_w = (__nv_bfloat16 *)vlm_carve_ptr(&cur, H * 2ULL);
        e->s_head_ln_b = (__nv_bfloat16 *)vlm_carve_ptr(&cur, H * 2ULL);
        e->s_head_fc1_w = (__nv_bfloat16 *)vlm_carve_ptr(&cur, I * H * 2ULL);
        e->s_head_fc1_b = (__nv_bfloat16 *)vlm_carve_ptr(&cur, I * 2ULL);
        e->s_head_fc2_w = (__nv_bfloat16 *)vlm_carve_ptr(&cur, H * I * 2ULL);
        e->s_head_fc2_b = (__nv_bfloat16 *)vlm_carve_ptr(&cur, H * 2ULL);
        for (int l = 0; l < 27; ++l) {
            VlmSiglipLayerPtrs &w = e->s_layers[l];
            w.ln1_w = (__nv_bfloat16 *)vlm_carve_ptr(&cur, H * 2ULL);
            w.ln1_b = (__nv_bfloat16 *)vlm_carve_ptr(&cur, H * 2ULL);
            w.qkv_w = (__nv_bfloat16 *)vlm_carve_ptr(&cur, 3ULL * H * H * 2ULL);
            w.qkv_b = (__nv_bfloat16 *)vlm_carve_ptr(&cur, 3ULL * H * 2ULL);
            w.o_w   = (__nv_bfloat16 *)vlm_carve_ptr(&cur, H * H * 2ULL);
            w.o_b   = (__nv_bfloat16 *)vlm_carve_ptr(&cur, H * 2ULL);
            w.ln2_w = (__nv_bfloat16 *)vlm_carve_ptr(&cur, H * 2ULL);
            w.ln2_b = (__nv_bfloat16 *)vlm_carve_ptr(&cur, H * 2ULL);
            w.fc1_w = (__nv_bfloat16 *)vlm_carve_ptr(&cur, I * H * 2ULL);
            w.fc1_b = (__nv_bfloat16 *)vlm_carve_ptr(&cur, I * 2ULL);
            w.fc2_w = (__nv_bfloat16 *)vlm_carve_ptr(&cur, H * I * 2ULL);
            w.fc2_b = (__nv_bfloat16 *)vlm_carve_ptr(&cur, H * 2ULL);
        }
        e->d_sig_out_map    = (__nv_bfloat16 *)vlm_carve_ptr(&cur, (uint64_t)c.max_batch * H * 2ULL);
        e->d_sig_cu_seqlens = (int32_t *)vlm_carve_ptr(&cur, ((uint64_t)c.max_batch + 1ULL) * 4ULL);
        e->d_work_base      = cur;
    }
}

static inline int vlm_init_rope_tables(VlmEngine *e, VlmError *err) {
    if (e->cfg.family != VLM_FAMILY_QWEN25_VL) return vlm_drain_stream(e, err, "init_slab_zero");
    uint32_t mr = e->cfg.max_rope_pos, ms = e->cfg.max_grid_side;
    size_t r3_bytes = (size_t)(2ULL * mr * 64ULL * 4ULL);
    size_t r2_bytes = (size_t)(2ULL * ms * 20ULL * 4ULL);
    if (r3_bytes > VLM_HOST_STAGE_BYTES || r2_bytes > VLM_HOST_STAGE_BYTES) {
        vlm_set_err(err, VLM_ERR_BOUNDS, VLM_DMA_DRAINED, "RoPE table exceeds host staging buffer");
        return VLM_ERR_BOUNDS;
    }
    int drc = vlm_drain_stream(e, err, "init_slab_zero");
    if (drc != VLM_OK) return drc;
    float *h3 = (float *)e->h_stage;
    for (uint32_t p = 0; p < mr; ++p) {
        for (uint32_t k = 0; k < 64u; ++k) {
            double ang = (double)p / pow(1000000.0, (double)(2u * k) / 128.0);
            h3[(size_t)p * 64u + k] = (float)cos(ang);
            h3[(size_t)(mr + p) * 64u + k] = (float)sin(ang);
        }
    }
    if (cudaMemcpyAsync(e->d_rope3d_cos_sin, e->h_stage, r3_bytes, cudaMemcpyHostToDevice, e->stream) != cudaSuccess) {
        drc = vlm_drain_stream(e, err, "init_rope3d_abort");
        if (drc != VLM_OK) return drc;
        vlm_set_err(err, VLM_ERR_CUDA, VLM_DMA_DRAINED, "3D RoPE H2D enqueue failed");
        return VLM_ERR_CUDA;
    }
    drc = vlm_drain_stream(e, err, "init_rope3d");
    if (drc != VLM_OK) return drc;
    float *h2 = (float *)e->h_stage;
    for (uint32_t p = 0; p < ms; ++p) {
        for (uint32_t k = 0; k < 20u; ++k) {
            double ang = (double)p / pow(10000.0, (double)(2u * k) / 40.0);
            h2[(size_t)p * 20u + k] = (float)cos(ang);
            h2[(size_t)(ms + p) * 20u + k] = (float)sin(ang);
        }
    }
    if (cudaMemcpyAsync(e->d_rope2d_cos_sin, e->h_stage, r2_bytes, cudaMemcpyHostToDevice, e->stream) != cudaSuccess) {
        drc = vlm_drain_stream(e, err, "init_rope2d_abort");
        if (drc != VLM_OK) return drc;
        vlm_set_err(err, VLM_ERR_CUDA, VLM_DMA_DRAINED, "2D RoPE H2D enqueue failed");
        return VLM_ERR_CUDA;
    }
    return vlm_drain_stream(e, err, "init_rope_tables");
}

#endif /* ALIEN_VLM_ENGINE_SLAB_CUH */
