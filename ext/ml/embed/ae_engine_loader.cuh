#ifndef AE_ENGINE_LOADER_CUH
#define AE_ENGINE_LOADER_CUH

#include "ae_engine_state.cuh"

/* Preset configurations matching real pinned HuggingFace checkpoints */
extern "C" void ae_config_init_qwen3_embed_0_6b(AeModelConfig *c) {
    memset(c, 0, sizeof(*c));
    c->struct_size = sizeof(AeModelConfig);
    c->abi_version = AE_ABI_VERSION;
    c->profile = AE_PROFILE_QWEN3_EMBED;
    c->pool_mode = AE_POOL_LAST;
    c->precision = AE_PREC_BF16;
    c->causal = 1u;
    c->qk_norm = 1u;
    c->has_qkv_bias = 0u;
    c->tie_embeddings = 1u;
    c->l2_normalize = 1u;
    c->num_layers = 28u;
    c->hidden_size = 1024u;
    c->num_heads = 16u;
    c->num_kv_heads = 8u;
    c->head_dim = 128u;
    c->intermediate_size = 3072u;
    c->vocab_size = 151669u; /* Exact Qwen/Qwen3-Embedding-0.6B config.json */
    c->max_ctx = 8192u;
    c->pad_id = 151643u;
    c->eos_id = 151643u;
    c->rms_eps = 1e-6f;
    c->rope_theta = 1000000.0f;
    c->out_dim_max = 1024u;
    c->min_allowed_dim = 32u;
}

extern "C" void ae_config_init_qwen3_embed_4b(AeModelConfig *c) {
    ae_config_init_qwen3_embed_0_6b(c);
    c->num_layers = 36u;
    c->hidden_size = 2560u;
    c->num_heads = 32u;
    c->num_kv_heads = 8u;
    c->head_dim = 128u;
    c->intermediate_size = 9728u;
    c->vocab_size = 151669u;
    c->tie_embeddings = 0u;
    c->out_dim_max = 2560u;
}

extern "C" void ae_config_init_roberta_large(AeModelConfig *c) {
    memset(c, 0, sizeof(*c));
    c->struct_size = sizeof(AeModelConfig);
    c->abi_version = AE_ABI_VERSION;
    c->profile = AE_PROFILE_ROBERTA_EMBED;
    c->pool_mode = AE_POOL_MEAN;
    c->precision = AE_PREC_BF16;
    c->causal = 0u;
    c->qk_norm = 0u;
    c->has_qkv_bias = 1u;
    c->l2_normalize = 1u;
    c->num_layers = 24u;
    c->hidden_size = 1024u;
    c->num_heads = 16u;
    c->num_kv_heads = 16u;
    c->head_dim = 64u;
    c->intermediate_size = 4096u;
    c->vocab_size = 50265u;
    c->max_ctx = 512u;
    c->pad_id = 1u;
    c->eos_id = 2u;
    c->pos_table_rows = 514u;
    c->rms_eps = 1e-5f;
    c->out_dim_max = 1024u;
    c->min_allowed_dim = 1024u;
}

extern "C" void ae_config_init_siglip2_so400m_384(AeModelConfig *c) {
    memset(c, 0, sizeof(*c));
    c->struct_size = sizeof(AeModelConfig);
    c->abi_version = AE_ABI_VERSION;
    c->profile = AE_PROFILE_SIGLIP2_VIT;
    c->pool_mode = AE_POOL_SIGLIP_MAP;
    c->precision = AE_PREC_BF16;
    c->causal = 0u;
    c->l2_normalize = 1u;
    c->rms_eps = 1e-6f;
    c->v_depth = 27u;
    c->v_hidden_size = 1152u;
    c->v_intermediate_size = 4304u;
    c->v_num_heads = 16u;
    c->v_head_dim = 72u;
    c->v_head_dim_pad = 80u;
    c->v_patch_size = 14u;
    c->v_temporal_patch = 1u;
    c->v_spatial_merge = 1u;
    c->v_pos_grid_side = 27u;
    c->out_dim_max = 1152u;
    c->min_allowed_dim = 1152u;
    c->img_mean[0] = c->img_mean[1] = c->img_mean[2] = 0.5f;
    c->img_std[0] = c->img_std[1] = c->img_std[2] = 0.5f;
}

extern "C" void ae_config_init_qwen3_vl_8b(AeModelConfig *c) {
    memset(c, 0, sizeof(*c));
    c->struct_size = sizeof(AeModelConfig);
    c->abi_version = AE_ABI_VERSION;
    c->profile = AE_PROFILE_QWEN3_VL_EMBED;
    c->pool_mode = AE_POOL_LAST;
    c->precision = AE_PREC_BF16;
    c->causal = 1u;
    c->qk_norm = 1u;
    c->l2_normalize = 1u;
    c->num_layers = 36u;
    c->hidden_size = 4096u;
    c->num_heads = 32u;
    c->num_kv_heads = 8u;
    c->head_dim = 128u;
    c->intermediate_size = 12288u;
    c->vocab_size = 151936u;
    c->max_ctx = 8704u;
    c->pad_id = 151643u;
    c->eos_id = 151645u;
    c->rms_eps = 1e-6f;
    c->rope_theta = 5000000.0f;
    c->v_depth = 27u;
    c->v_hidden_size = 1152u;
    c->v_intermediate_size = 4304u;
    c->v_num_heads = 16u;
    c->v_head_dim = 72u;
    c->v_head_dim_pad = 80u;
    c->v_patch_size = 16u;
    c->v_temporal_patch = 2u;
    c->v_spatial_merge = 2u;
    c->v_pos_grid_side = 48u;
    c->v_img_tok_id = 151655u;
    c->v_vis_start_id = 151652u;
    c->v_vis_end_id = 151653u;
    c->v_ds_layers[0] = 8u; c->v_ds_layers[1] = 16u; c->v_ds_layers[2] = 24u;
    c->v_num_ds_layers = 3u;
    c->mrope_sec[0] = 24u; c->mrope_sec[1] = 20u; c->mrope_sec[2] = 20u;
    c->out_dim_max = 4096u;
    c->min_allowed_dim = 64u;
    c->img_mean[0] = 0.5f; c->img_mean[1] = 0.5f; c->img_mean[2] = 0.5f;
    c->img_std[0] = 0.5f; c->img_std[1] = 0.5f; c->img_std[2] = 0.5f;
}

extern "C" void ae_runtime_opts_default(AeRuntimeOpts *o) {
    memset(o, 0, sizeof(*o));
    o->struct_size = sizeof(AeRuntimeOpts);
    o->abi_version = AE_ABI_VERSION;
    o->device_id = 0u;
    o->flags = AE_OPT_NONE;
    o->max_tokens = 16384u;
    o->max_seqs = 256u;
    o->max_images = 32u;
    o->max_raw_patches = 41472u;
    o->max_vis_tokens = 10368u;
    o->rgb_cap_bytes = 32ULL * 576ULL * 576ULL * 3ULL;
}

static inline uint16_t *ae_alloc_bf16(AeEngine *eng, size_t numel) {
    uint16_t *p = nullptr;
    if (cudaMalloc(&p, numel * 2u) != cudaSuccess) return nullptr;
    eng->weights_bytes += numel * 2u;
    return p;
}

/* Checked non-aliasing arena planner (ZERO KV-cache bytes!) */
static inline int32_t ae_alloc_arenas_and_slots(AeEngine *eng, AeError *err) {
    const AeModelConfig &c = eng->cfg;
    const AeRuntimeOpts &o = eng->opts;

    bool has_lm = (c.profile != AE_PROFILE_SIGLIP2_VIT);
    bool has_vit = (c.profile == AE_PROFILE_SIGLIP2_VIT || c.profile == AE_PROFILE_QWEN3_VL_EMBED);

    /* 1. Non-aliasing vision-to-LM output sub-region (Qwen3-VL) */
    if (c.profile == AE_PROFILE_QWEN3_VL_EMBED) {
        size_t one = ae_align256((size_t)o.max_vis_tokens * c.hidden_size * 2u);
        eng->arena_vis_out_bytes = 4u * one;
        if (cudaMalloc(&eng->d_arena_vis_out, eng->arena_vis_out_bytes) != cudaSuccess) {
            ae_set_err(err, AE_ERR_OOM, "OOM allocating d_arena_vis_out");
            return AE_ERR_OOM;
        }
        uint8_t *base = (uint8_t *)eng->d_arena_vis_out;
        eng->d_vis_embeds = (uint16_t *)(base + 0u * one);
        for (int k = 0; k < 3; ++k) eng->d_ds_embeds[k] = (uint16_t *)(base + (k + 1) * one);
    }

    /* 2. Shared transient sub-region d_arena_work = max(LM_peak, ViT_peak) + fixed sched/pool tail */
    size_t lm_peak = 0;
    size_t off_x = 0, off_norm = 0, off_qkv = 0, off_q = 0, off_k = 0, off_v = 0, off_ao = 0;
    size_t off_proj = 0, off_gu = 0, off_ffn = 0, off_i8 = 0, off_sc = 0, off_i32 = 0;
    if (has_lm) {
        uint32_t T = o.max_tokens;
        uint32_t D = c.hidden_size;
        uint32_t HqD = c.num_heads * c.head_dim;
        uint32_t HkvD = c.num_kv_heads * c.head_dim;
        uint32_t Dqkv = HqD + 2u * HkvD;
        uint32_t FFN = c.intermediate_size;
        uint32_t gu_cols = (c.profile == AE_PROFILE_ROBERTA_EMBED) ? FFN : (2u * FFN);

        size_t cur = 0;
        off_x    = cur; cur += ae_align256((size_t)T * D * 2u);
        off_norm = cur; cur += ae_align256((size_t)T * D * 2u);
        off_ao   = cur; cur += ae_align256((size_t)T * HqD * 2u); /* Non-aliasing so tail stays 0.0 across all L layers! */
        size_t sub_base = cur;

        /* Sub-stage A: Attention */
        size_t a_cur = sub_base;
        off_qkv = a_cur; a_cur += ae_align256((size_t)T * Dqkv * 2u);
        off_q   = a_cur; a_cur += ae_align256((size_t)T * HqD * 2u);
        off_k   = a_cur; a_cur += ae_align256((size_t)T * HkvD * 2u);
        off_v   = a_cur; a_cur += ae_align256((size_t)T * HkvD * 2u);
        off_proj = a_cur; a_cur += ae_align256((size_t)T * D * 2u);

        /* Sub-stage B: MLP (aliases Attention QKV/Q/K/V/O cleanly!) */
        size_t m_cur = sub_base;
        off_gu  = m_cur; m_cur += ae_align256((size_t)T * gu_cols * 2u);
        off_ffn = m_cur; m_cur += ae_align256((size_t)T * FFN * 2u);
        /* Keep proj non-overlapping with ffn */
        size_t proj_m = m_cur; m_cur += ae_align256((size_t)T * D * 2u);
        if (proj_m > off_proj) off_proj = proj_m;

        lm_peak = (a_cur > m_cur) ? a_cur : m_cur;

        /* W8A8 scratch (act_i8 + act_scale + gemm_i32) placed above x+norm when enabled */
        if (c.precision == AE_PREC_W8A8) {
            size_t w_cur = lm_peak;
            uint32_t max_k = (D > FFN) ? D : FFN;
            if (HqD > max_k) max_k = HqD;
            uint32_t max_n = (Dqkv > gu_cols) ? Dqkv : gu_cols;
            if (D > max_n) max_n = D;
            off_i8  = w_cur; w_cur += ae_align256((size_t)T * max_k);
            off_sc  = w_cur; w_cur += ae_align256((size_t)T * sizeof(float));
            off_i32 = w_cur; w_cur += ae_align256((size_t)T * max_n * sizeof(int32_t));
            lm_peak = w_cur;
        }
    }

    size_t vit_peak = 0;
    size_t ov_patches = 0, ov_x = 0, ov_norm = 0, ov_qkv = 0, ov_q = 0, ov_k = 0, ov_v = 0;
    size_t ov_opad = 0, ov_o = 0, ov_fc1 = 0, ov_mq = 0, ov_mk = 0, ov_mv = 0, ov_mo = 0, ov_mln = 0, ov_mfc1 = 0, ov_merg = 0;
    if (has_vit) {
        uint32_t P = o.max_raw_patches;
        uint32_t Dv = c.v_hidden_size;
        uint32_t Hv = c.v_num_heads;
        uint32_t Dhp = c.v_head_dim_pad;
        uint32_t FFNv = c.v_intermediate_size;
        uint32_t patch_in = 3u * c.v_temporal_patch * c.v_patch_size * c.v_patch_size;

        size_t cur = 0;
        ov_x    = cur; cur += ae_align256((size_t)P * Dv * 2u);
        ov_norm = cur; cur += ae_align256((size_t)P * Dv * 2u);
        size_t sub = cur;

        size_t a_cur = sub;
        ov_qkv  = a_cur; a_cur += ae_align256((size_t)P * 3u * Dv * 2u);
        ov_q    = a_cur; a_cur += ae_align256((size_t)P * Hv * Dhp * 2u);
        ov_k    = a_cur; a_cur += ae_align256((size_t)P * Hv * Dhp * 2u);
        ov_v    = a_cur; a_cur += ae_align256((size_t)P * Hv * Dhp * 2u);
        ov_opad = a_cur; a_cur += ae_align256((size_t)P * Hv * Dhp * 2u);
        ov_o    = a_cur; a_cur += ae_align256((size_t)P * Dv * 2u);

        size_t m_cur = sub;
        ov_fc1     = m_cur; m_cur += ae_align256((size_t)P * FFNv * 2u);
        ov_patches = sub;
        size_t p_end = sub + ae_align256((size_t)P * patch_in * 2u);

        size_t h_cur = sub;
        ov_mq   = h_cur; h_cur += ae_align256((size_t)Dv * 2u);
        ov_mk   = h_cur; h_cur += ae_align256((size_t)P * Dv * 2u);
        ov_mv   = h_cur; h_cur += ae_align256((size_t)P * Dv * 2u);
        ov_mo   = h_cur; h_cur += ae_align256((size_t)o.max_images * Dv * 2u);
        ov_mln  = h_cur; h_cur += ae_align256((size_t)o.max_images * Dv * 2u);
        ov_mfc1 = h_cur; h_cur += ae_align256((size_t)o.max_images * FFNv * 2u);
        ov_merg = sub;
        size_t merg_end = sub + ae_align256((size_t)o.max_vis_tokens * 4u * Dv * 2u) * 2u;

        vit_peak = a_cur;
        if (m_cur > vit_peak) vit_peak = m_cur;
        if (p_end > vit_peak) vit_peak = p_end;
        if (h_cur > vit_peak) vit_peak = h_cur;
        if (merg_end > vit_peak) vit_peak = merg_end;
    }

    size_t work_body = (lm_peak > vit_peak) ? lm_peak : vit_peak;
    uint32_t max_t_for_sched = o.max_tokens;
    if (has_vit && o.max_raw_patches > max_t_for_sched) max_t_for_sched = o.max_raw_patches;
    eng->max_attn_tiles = (max_t_for_sched + 63u) / 64u + o.max_seqs + o.max_images + 16u;
    eng->max_pool_chunks = (o.max_tokens + 511u) / 512u + o.max_seqs + 16u;

    size_t off_aw = work_body;
    size_t cur = off_aw + ae_align256((size_t)eng->max_attn_tiles * sizeof(AeAttnWorkItem));
    size_t off_ant = cur; cur += ae_align256(sizeof(uint32_t));
    size_t off_pc  = cur; cur += ae_align256((size_t)eng->max_pool_chunks * sizeof(AePoolChunk));
    size_t off_sco = cur; cur += ae_align256((size_t)(o.max_seqs + 1u) * sizeof(uint32_t));
    size_t off_pnc = cur; cur += ae_align256(sizeof(uint32_t));
    size_t off_pp  = cur; cur += ae_align256((size_t)eng->max_pool_chunks * c.out_dim_max * sizeof(float));
    size_t off_vcu = cur; cur += ae_align256((size_t)(o.max_images + 1u) * sizeof(int32_t));
    size_t off_vni = cur; cur += ae_align256(sizeof(uint32_t));

    eng->arena_work_bytes = cur;
    if (cudaMalloc(&eng->d_arena_work, eng->arena_work_bytes) != cudaSuccess) {
        ae_set_err(err, AE_ERR_OOM, "OOM allocating d_arena_work");
        return AE_ERR_OOM;
    }

    uint8_t *wb = (uint8_t *)eng->d_arena_work;
    if (has_lm) {
        eng->d_x = (uint16_t *)(wb + off_x);
        eng->d_norm = (uint16_t *)(wb + off_norm);
        eng->d_qkv = (uint16_t *)(wb + off_qkv);
        eng->d_q = (uint16_t *)(wb + off_q);
        eng->d_k = (uint16_t *)(wb + off_k);
        eng->d_v = (uint16_t *)(wb + off_v);
        eng->d_attn_o = (uint16_t *)(wb + off_ao);
        eng->d_proj = (uint16_t *)(wb + off_proj);
        eng->d_gate_up = (uint16_t *)(wb + off_gu);
        eng->d_ffn = (uint16_t *)(wb + off_ffn);
        if (c.precision == AE_PREC_W8A8) {
            eng->d_act_i8 = (int8_t *)(wb + off_i8);
            eng->d_act_scale = (float *)(wb + off_sc);
            eng->d_gemm_i32 = (int32_t *)(wb + off_i32);
        }
    }
    if (has_vit) {
        eng->d_v_patches = (uint16_t *)(wb + ov_patches);
        eng->d_v_x = (uint16_t *)(wb + ov_x);
        eng->d_v_norm = (uint16_t *)(wb + ov_norm);
        eng->d_v_qkv = (uint16_t *)(wb + ov_qkv);
        eng->d_v_q = (uint16_t *)(wb + ov_q);
        eng->d_v_k = (uint16_t *)(wb + ov_k);
        eng->d_v_v = (uint16_t *)(wb + ov_v);
        eng->d_v_o_pad = (uint16_t *)(wb + ov_opad);
        eng->d_v_o = (uint16_t *)(wb + ov_o);
        eng->d_v_fc1 = (uint16_t *)(wb + ov_fc1);
        eng->d_v_map_q = (uint16_t *)(wb + ov_mq);
        eng->d_v_map_k = (uint16_t *)(wb + ov_mk);
        eng->d_v_map_v = (uint16_t *)(wb + ov_mv);
        eng->d_v_map_out = (uint16_t *)(wb + ov_mo);
        eng->d_v_map_ln = (uint16_t *)(wb + ov_mln);
        eng->d_v_map_fc1 = (uint16_t *)(wb + ov_mfc1);
        eng->d_v_merger_buf = (uint16_t *)(wb + ov_merg);
    }
    eng->d_attn_work = (AeAttnWorkItem *)(wb + off_aw);
    eng->d_attn_ntiles = (uint32_t *)(wb + off_ant);
    eng->d_pool_chunks = (AePoolChunk *)(wb + off_pc);
    eng->d_seq_chunk_off = (uint32_t *)(wb + off_sco);
    eng->d_pool_nchunks = (uint32_t *)(wb + off_pnc);
    eng->d_pool_partials = (float *)(wb + off_pp);
    eng->d_v_cu_seqlens = (int32_t *)(wb + off_vcu);
    eng->d_v_num_imgs = (uint32_t *)(wb + off_vni);

    /* 3. Allocate 3 independent ping-pong slots (pinned host + private device I/O) */
    size_t sz_tok = (size_t)o.max_tokens * sizeof(int32_t);
    size_t sz_cu  = (size_t)(o.max_seqs + 1u) * sizeof(int32_t);
    size_t sz_p3  = (size_t)o.max_tokens * 3u * sizeof(int32_t);
    size_t sz_od  = (size_t)o.max_seqs * sizeof(int32_t);
    size_t sz_out = (size_t)o.max_seqs * c.out_dim_max * sizeof(float);
    size_t sz_st  = (size_t)o.max_seqs * sizeof(uint8_t);
    size_t sz_rgb = has_vit ? (size_t)o.rgb_cap_bytes : 4096u;
    size_t sz_imd = (size_t)(o.max_images > 0u ? o.max_images : 1u) * sizeof(AeImgDesc);

    for (uint32_t s = 0u; s < AE_NUM_SLOTS; ++s) {
        AeSlotData &sl = eng->slots[s];
        if (cudaMallocHost(&sl.h_token_ids, sz_tok) != cudaSuccess ||
            cudaMallocHost(&sl.h_cu_seqlens, sz_cu) != cudaSuccess ||
            cudaMallocHost(&sl.h_pos_ids, sz_tok) != cudaSuccess ||
            cudaMallocHost(&sl.h_pos_3d, sz_p3) != cudaSuccess ||
            cudaMallocHost(&sl.h_vis_slot, sz_tok) != cudaSuccess ||
            cudaMallocHost(&sl.h_out_dims, sz_od) != cudaSuccess ||
            cudaMallocHost(&sl.h_num_seqs, sizeof(uint32_t)) != cudaSuccess ||
            cudaMallocHost(&sl.h_rgb_u8, sz_rgb) != cudaSuccess ||
            cudaMallocHost(&sl.h_img_descs, sz_imd) != cudaSuccess ||
            cudaMallocHost(&sl.h_out_embeds, sz_out) != cudaSuccess ||
            cudaMallocHost(&sl.h_item_status, sz_st) != cudaSuccess) {
            ae_set_err(err, AE_ERR_OOM, "OOM allocating pinned host slot");
            return AE_ERR_OOM;
        }
        if (cudaMalloc(&sl.d_token_ids, sz_tok) != cudaSuccess ||
            cudaMalloc(&sl.d_cu_seqlens, sz_cu) != cudaSuccess ||
            cudaMalloc(&sl.d_pos_ids, sz_tok) != cudaSuccess ||
            cudaMalloc(&sl.d_pos_3d, sz_p3) != cudaSuccess ||
            cudaMalloc(&sl.d_vis_slot, sz_tok) != cudaSuccess ||
            cudaMalloc(&sl.d_out_dims, sz_od) != cudaSuccess ||
            cudaMalloc(&sl.d_num_seqs, sizeof(uint32_t)) != cudaSuccess ||
            cudaMalloc(&sl.d_rgb_u8, sz_rgb) != cudaSuccess ||
            cudaMalloc(&sl.d_out_embeds, sz_out) != cudaSuccess ||
            cudaMalloc(&sl.d_item_status, sz_st) != cudaSuccess) {
            ae_set_err(err, AE_ERR_OOM, "OOM allocating device slot");
            return AE_ERR_OOM;
        }
        cudaEventCreate(&sl.ev_h2d_start);
        cudaEventCreate(&sl.ev_h2d_done);
        cudaEventCreate(&sl.ev_compute_done);
        cudaEventCreate(&sl.ev_d2h_done);
        eng->staging_host_bytes += sz_tok * 3u + sz_cu + sz_p3 + sz_od + sizeof(uint32_t) + sz_rgb + sz_imd + sz_out + sz_st;
        eng->staging_device_bytes += sz_tok * 3u + sz_cu + sz_p3 + sz_od + sizeof(uint32_t) + sz_rgb + sz_out + sz_st;
    }

    /* Opt-in dynamic shared memory for DH_PAD = 128 FlashAttention-2 (> 48 KiB) */
    cudaFuncSetAttribute(ae_flash_attn_d128_causal, cudaFuncAttributeMaxDynamicSharedMemorySize, 65536);
    cudaFuncSetAttribute(ae_flash_attn_d128_bidir, cudaFuncAttributeMaxDynamicSharedMemorySize, 65536);
    return AE_OK;
}

/* Helper to find key with optional prefix (e.g., "" or "model." or "model.language_model.") */
static inline std::string ae_find_prefix(const AeStArchive &ar, const std::string &suffix,
                                         const std::vector<std::string> &prefixes) {
    for (const auto &p : prefixes) {
        if (ar.tensors.find(p + suffix) != ar.tensors.end()) return p;
    }
    return "";
}

/* Concatenate [A; B; C] along rows into contiguous device BF16 buffer */
static inline int32_t ae_st_upload_concat3_bf16(
    const AeStArchive &ar, const std::string &k0, uint64_t n0,
    const std::string &k1, uint64_t n1,
    const std::string &k2, uint64_t n2,
    uint16_t *d_dst, std::string &err_msg)
{
    int32_t rc = ae_st_upload_bf16(ar, k0, d_dst, n0, err_msg);
    if (rc != AE_OK) return rc;
    rc = ae_st_upload_bf16(ar, k1, d_dst + n0, n1, err_msg);
    if (rc != AE_OK) return rc;
    return ae_st_upload_bf16(ar, k2, d_dst + n0 + n1, n2, err_msg);
}

static inline int32_t ae_st_upload_concat2_bf16(
    const AeStArchive &ar, const std::string &k0, uint64_t n0,
    const std::string &k1, uint64_t n1,
    uint16_t *d_dst, std::string &err_msg)
{
    int32_t rc = ae_st_upload_bf16(ar, k0, d_dst, n0, err_msg);
    if (rc != AE_OK) return rc;
    return ae_st_upload_bf16(ar, k1, d_dst + n0, n1, err_msg);
}

static inline int32_t ae_load_qwen3_lm_weights(
    AeEngine *eng, const AeStArchive &ar, const std::string &pfx, std::string &err_msg)
{
    const AeModelConfig &c = eng->cfg;
    uint32_t D = c.hidden_size, HqD = c.num_heads * c.head_dim, HkvD = c.num_kv_heads * c.head_dim;
    uint32_t Dqkv = HqD + 2u * HkvD, FFN = c.intermediate_size;

    eng->d_tok_emb = ae_alloc_bf16(eng, (size_t)c.vocab_size * D);
    eng->d_final_norm = ae_alloc_bf16(eng, D);
    if (!eng->d_tok_emb || !eng->d_final_norm) return AE_ERR_OOM;

    int32_t rc = ae_st_upload_bf16(ar, pfx + "embed_tokens.weight", eng->d_tok_emb, (uint64_t)c.vocab_size * D, err_msg);
    if (rc != AE_OK) return rc;
    rc = ae_st_upload_bf16(ar, pfx + "norm.weight", eng->d_final_norm, D, err_msg);
    if (rc != AE_OK) return rc;

    eng->lm_layers.resize(c.num_layers);
    for (uint32_t l = 0u; l < c.num_layers; ++l) {
        std::string lp = pfx + "layers." + std::to_string(l) + ".";
        AeLmLayerW &lw = eng->lm_layers[l];
        lw.attn_norm = ae_alloc_bf16(eng, D);
        lw.w_qkv = ae_alloc_bf16(eng, (size_t)Dqkv * D);
        lw.w_o = ae_alloc_bf16(eng, (size_t)D * HqD);
        lw.mlp_norm = ae_alloc_bf16(eng, D);
        lw.w_gate_up = ae_alloc_bf16(eng, (size_t)2u * FFN * D);
        lw.w_down = ae_alloc_bf16(eng, (size_t)D * FFN);
        if (c.qk_norm) {
            lw.q_norm = ae_alloc_bf16(eng, c.head_dim);
            lw.k_norm = ae_alloc_bf16(eng, c.head_dim);
            if (!lw.q_norm || !lw.k_norm) return AE_ERR_OOM;
        }
        if (!lw.attn_norm || !lw.w_qkv || !lw.w_o || !lw.mlp_norm || !lw.w_gate_up || !lw.w_down)
            return AE_ERR_OOM;

        if ((rc = ae_st_upload_bf16(ar, lp + "input_layernorm.weight", lw.attn_norm, D, err_msg)) != AE_OK) return rc;
        if ((rc = ae_st_upload_concat3_bf16(
                 ar, lp + "self_attn.q_proj.weight", (uint64_t)HqD * D,
                 lp + "self_attn.k_proj.weight", (uint64_t)HkvD * D,
                 lp + "self_attn.v_proj.weight", (uint64_t)HkvD * D,
                 lw.w_qkv, err_msg)) != AE_OK) return rc;
        if (c.qk_norm) {
            if ((rc = ae_st_upload_bf16(ar, lp + "self_attn.q_norm.weight", lw.q_norm, c.head_dim, err_msg)) != AE_OK) return rc;
            if ((rc = ae_st_upload_bf16(ar, lp + "self_attn.k_norm.weight", lw.k_norm, c.head_dim, err_msg)) != AE_OK) return rc;
        }
        if ((rc = ae_st_upload_bf16(ar, lp + "self_attn.o_proj.weight", lw.w_o, (uint64_t)D * HqD, err_msg)) != AE_OK) return rc;
        if ((rc = ae_st_upload_bf16(ar, lp + "post_attention_layernorm.weight", lw.mlp_norm, D, err_msg)) != AE_OK) return rc;
        if ((rc = ae_st_upload_concat2_bf16(
                 ar, lp + "mlp.gate_proj.weight", (uint64_t)FFN * D,
                 lp + "mlp.up_proj.weight", (uint64_t)FFN * D,
                 lw.w_gate_up, err_msg)) != AE_OK) return rc;
        if ((rc = ae_st_upload_bf16(ar, lp + "mlp.down_proj.weight", lw.w_down, (uint64_t)D * FFN, err_msg)) != AE_OK) return rc;

        /* If W8A8 enabled, quantize BF16 linear weights to INT8+scales and free BF16 copies immediately */
        if (c.precision == AE_PREC_W8A8) {
            if ((rc = ae_quantize_bf16_weight_to_i8_gpu(lw.w_qkv, Dqkv, D, &lw.wq_qkv, &lw.ws_qkv)) != AE_OK) return rc;
            if ((rc = ae_quantize_bf16_weight_to_i8_gpu(lw.w_o, D, HqD, &lw.wq_o, &lw.ws_o)) != AE_OK) return rc;
            if ((rc = ae_quantize_bf16_weight_to_i8_gpu(lw.w_gate_up, 2u * FFN, D, &lw.wq_gate_up, &lw.ws_gate_up)) != AE_OK) return rc;
            if ((rc = ae_quantize_bf16_weight_to_i8_gpu(lw.w_down, D, FFN, &lw.wq_down, &lw.ws_down)) != AE_OK) return rc;
            cudaFree(lw.w_qkv); lw.w_qkv = nullptr;
            cudaFree(lw.w_o); lw.w_o = nullptr;
            cudaFree(lw.w_gate_up); lw.w_gate_up = nullptr;
            cudaFree(lw.w_down); lw.w_down = nullptr;
            /* Adjust weights_bytes to reflect BF16 freed and INT8+f32 allocated */
            uint64_t bf_freed = ((uint64_t)Dqkv * D + (uint64_t)D * HqD + 2ULL * FFN * D + (uint64_t)D * FFN) * 2u;
            uint64_t i8_alloc = (bf_freed / 2u) + ((uint64_t)Dqkv + D + 2u * FFN + D) * 4u;
            eng->weights_bytes = eng->weights_bytes - bf_freed + i8_alloc;
        }
    }
    return AE_OK;
}

static inline int32_t ae_load_siglip2_weights(
    AeEngine *eng, const AeStArchive &ar, std::string &err_msg)
{
    const AeModelConfig &c = eng->cfg;
    uint32_t D = c.v_hidden_size, FFN = c.v_intermediate_size, Np = c.v_pos_grid_side * c.v_pos_grid_side;
    uint32_t pin = 3u * c.v_patch_size * c.v_patch_size;
    std::string pfx = ae_find_prefix(ar, "embeddings.patch_embedding.weight", {"vision_model.", ""});

    eng->d_v_patch_w = ae_alloc_bf16(eng, (size_t)D * pin);
    eng->d_v_patch_b = ae_alloc_bf16(eng, D);
    eng->d_v_pos_emb = ae_alloc_bf16(eng, (size_t)Np * D);
    eng->d_v_post_ln_w = ae_alloc_bf16(eng, D);
    eng->d_v_post_ln_b = ae_alloc_bf16(eng, D);
    if (!eng->d_v_patch_w || !eng->d_v_patch_b || !eng->d_v_pos_emb || !eng->d_v_post_ln_w || !eng->d_v_post_ln_b)
        return AE_ERR_OOM;

    int32_t rc;
    if ((rc = ae_st_upload_bf16(ar, pfx + "embeddings.patch_embedding.weight", eng->d_v_patch_w, (uint64_t)D * pin, err_msg)) != AE_OK) return rc;
    if ((rc = ae_st_upload_bf16(ar, pfx + "embeddings.patch_embedding.bias", eng->d_v_patch_b, D, err_msg)) != AE_OK) return rc;
    if ((rc = ae_st_upload_bf16(ar, pfx + "embeddings.position_embedding.weight", eng->d_v_pos_emb, (uint64_t)Np * D, err_msg)) != AE_OK) return rc;
    if ((rc = ae_st_upload_bf16(ar, pfx + "post_layernorm.weight", eng->d_v_post_ln_w, D, err_msg)) != AE_OK) return rc;
    if ((rc = ae_st_upload_bf16(ar, pfx + "post_layernorm.bias", eng->d_v_post_ln_b, D, err_msg)) != AE_OK) return rc;

    eng->vit_layers.resize(c.v_depth);
    for (uint32_t l = 0u; l < c.v_depth; ++l) {
        std::string lp = pfx + "encoder.layers." + std::to_string(l) + ".";
        AeVitLayerW &vw = eng->vit_layers[l];
        vw.ln1_w = ae_alloc_bf16(eng, D); vw.ln1_b = ae_alloc_bf16(eng, D);
        vw.w_qkv = ae_alloc_bf16(eng, (size_t)3u * D * D); vw.b_qkv = ae_alloc_bf16(eng, 3u * D);
        vw.w_o   = ae_alloc_bf16(eng, (size_t)D * D); vw.b_o = ae_alloc_bf16(eng, D);
        vw.ln2_w = ae_alloc_bf16(eng, D); vw.ln2_b = ae_alloc_bf16(eng, D);
        vw.w_fc1 = ae_alloc_bf16(eng, (size_t)FFN * D); vw.b_fc1 = ae_alloc_bf16(eng, FFN);
        vw.w_fc2 = ae_alloc_bf16(eng, (size_t)D * FFN); vw.b_fc2 = ae_alloc_bf16(eng, D);
        if (!vw.ln1_w || !vw.ln1_b || !vw.w_qkv || !vw.b_qkv || !vw.w_o || !vw.b_o ||
            !vw.ln2_w || !vw.ln2_b || !vw.w_fc1 || !vw.b_fc1 || !vw.w_fc2 || !vw.b_fc2)
            return AE_ERR_OOM;
        if ((rc = ae_st_upload_bf16(ar, lp + "layer_norm1.weight", vw.ln1_w, D, err_msg)) != AE_OK) return rc;
        if ((rc = ae_st_upload_bf16(ar, lp + "layer_norm1.bias", vw.ln1_b, D, err_msg)) != AE_OK) return rc;
        if ((rc = ae_st_upload_concat3_bf16(
                 ar, lp + "self_attn.q_proj.weight", (uint64_t)D * D,
                 lp + "self_attn.k_proj.weight", (uint64_t)D * D,
                 lp + "self_attn.v_proj.weight", (uint64_t)D * D,
                 vw.w_qkv, err_msg)) != AE_OK) return rc;
        if ((rc = ae_st_upload_concat3_bf16(
                 ar, lp + "self_attn.q_proj.bias", D,
                 lp + "self_attn.k_proj.bias", D,
                 lp + "self_attn.v_proj.bias", D,
                 vw.b_qkv, err_msg)) != AE_OK) return rc;
        if ((rc = ae_st_upload_bf16(ar, lp + "self_attn.out_proj.weight", vw.w_o, (uint64_t)D * D, err_msg)) != AE_OK) return rc;
        if ((rc = ae_st_upload_bf16(ar, lp + "self_attn.out_proj.bias", vw.b_o, D, err_msg)) != AE_OK) return rc;
        if ((rc = ae_st_upload_bf16(ar, lp + "layer_norm2.weight", vw.ln2_w, D, err_msg)) != AE_OK) return rc;
        if ((rc = ae_st_upload_bf16(ar, lp + "layer_norm2.bias", vw.ln2_b, D, err_msg)) != AE_OK) return rc;
        if ((rc = ae_st_upload_bf16(ar, lp + "mlp.fc1.weight", vw.w_fc1, (uint64_t)FFN * D, err_msg)) != AE_OK) return rc;
        if ((rc = ae_st_upload_bf16(ar, lp + "mlp.fc1.bias", vw.b_fc1, FFN, err_msg)) != AE_OK) return rc;
        if ((rc = ae_st_upload_bf16(ar, lp + "mlp.fc2.weight", vw.w_fc2, (uint64_t)D * FFN, err_msg)) != AE_OK) return rc;
        if ((rc = ae_st_upload_bf16(ar, lp + "mlp.fc2.bias", vw.b_fc2, D, err_msg)) != AE_OK) return rc;
    }

    /* MAP head: head.attention.in_proj_weight [3*D, D] -> split into w_q, w_k, w_v */
    AeSiglipMapHeadW &mh = eng->v_map_head;
    mh.probe = ae_alloc_bf16(eng, D);
    uint16_t *d_in_proj_w = ae_alloc_bf16(eng, (size_t)3u * D * D);
    uint16_t *d_in_proj_b = ae_alloc_bf16(eng, 3u * D);
    if (!mh.probe || !d_in_proj_w || !d_in_proj_b) {
        mh.w_q = d_in_proj_w;
        mh.b_q = d_in_proj_b;
        return AE_ERR_OOM;
    }
    mh.w_q = d_in_proj_w; mh.w_k = d_in_proj_w + (size_t)D * D; mh.w_v = d_in_proj_w + (size_t)2u * D * D;
    mh.b_q = d_in_proj_b; mh.b_k = d_in_proj_b + D;             mh.b_v = d_in_proj_b + 2u * D;
    mh.w_o = ae_alloc_bf16(eng, (size_t)D * D); mh.b_o = ae_alloc_bf16(eng, D);
    mh.ln_w = ae_alloc_bf16(eng, D); mh.ln_b = ae_alloc_bf16(eng, D);
    mh.fc1_w = ae_alloc_bf16(eng, (size_t)FFN * D); mh.fc1_b = ae_alloc_bf16(eng, FFN);
    mh.fc2_w = ae_alloc_bf16(eng, (size_t)D * FFN); mh.fc2_b = ae_alloc_bf16(eng, D);
    if (!mh.w_o || !mh.b_o || !mh.ln_w || !mh.ln_b || !mh.fc1_w || !mh.fc1_b || !mh.fc2_w || !mh.fc2_b)
        return AE_ERR_OOM;

    std::string hp = pfx + "head.";
    if ((rc = ae_st_upload_bf16(ar, hp + "probe", mh.probe, D, err_msg)) != AE_OK) return rc;
    if ((rc = ae_st_upload_bf16(ar, hp + "attention.in_proj_weight", d_in_proj_w, (uint64_t)3u * D * D, err_msg)) != AE_OK) return rc;
    if ((rc = ae_st_upload_bf16(ar, hp + "attention.in_proj_bias", d_in_proj_b, 3u * D, err_msg)) != AE_OK) return rc;
    if ((rc = ae_st_upload_bf16(ar, hp + "attention.out_proj.weight", mh.w_o, (uint64_t)D * D, err_msg)) != AE_OK) return rc;
    if ((rc = ae_st_upload_bf16(ar, hp + "attention.out_proj.bias", mh.b_o, D, err_msg)) != AE_OK) return rc;
    if ((rc = ae_st_upload_bf16(ar, hp + "layernorm.weight", mh.ln_w, D, err_msg)) != AE_OK) return rc;
    if ((rc = ae_st_upload_bf16(ar, hp + "layernorm.bias", mh.ln_b, D, err_msg)) != AE_OK) return rc;
    if ((rc = ae_st_upload_bf16(ar, hp + "mlp.fc1.weight", mh.fc1_w, (uint64_t)FFN * D, err_msg)) != AE_OK) return rc;
    if ((rc = ae_st_upload_bf16(ar, hp + "mlp.fc1.bias", mh.fc1_b, FFN, err_msg)) != AE_OK) return rc;
    if ((rc = ae_st_upload_bf16(ar, hp + "mlp.fc2.weight", mh.fc2_w, (uint64_t)D * FFN, err_msg)) != AE_OK) return rc;
    if ((rc = ae_st_upload_bf16(ar, hp + "mlp.fc2.bias", mh.fc2_b, D, err_msg)) != AE_OK) return rc;
    return AE_OK;
}

static inline int32_t ae_load_qwen3_vl_weights(
    AeEngine *eng, const AeStArchive &ar, std::string &err_msg)
{
    const AeModelConfig &c = eng->cfg;
    uint32_t Dv = c.v_hidden_size, FFNv = c.v_intermediate_size, Dt = c.hidden_size;
    uint32_t pin = 3u * c.v_temporal_patch * c.v_patch_size * c.v_patch_size;
    uint32_t npos = c.v_pos_grid_side * c.v_pos_grid_side;
    std::string vpfx = ae_find_prefix(ar, "patch_embed.proj.weight", {"model.visual.", "visual."});
    std::string lpfx = ae_find_prefix(ar, "embed_tokens.weight", {"model.language_model.", "language_model.model.", "model.", ""});

    eng->d_v_patch_w = ae_alloc_bf16(eng, (size_t)Dv * pin);
    eng->d_v_patch_b = ae_alloc_bf16(eng, Dv);
    eng->d_v_pos_emb = ae_alloc_bf16(eng, (size_t)npos * Dv);
    if (!eng->d_v_patch_w || !eng->d_v_patch_b || !eng->d_v_pos_emb) return AE_ERR_OOM;
    int32_t rc;
    if ((rc = ae_st_upload_bf16(ar, vpfx + "patch_embed.proj.weight", eng->d_v_patch_w, (uint64_t)Dv * pin, err_msg)) != AE_OK) return rc;
    if ((rc = ae_st_upload_bf16(ar, vpfx + "patch_embed.proj.bias", eng->d_v_patch_b, Dv, err_msg)) != AE_OK) return rc;
    if ((rc = ae_st_upload_bf16(ar, vpfx + "pos_embed.weight", eng->d_v_pos_emb, (uint64_t)npos * Dv, err_msg)) != AE_OK) return rc;

    eng->vit_layers.resize(c.v_depth);
    for (uint32_t l = 0u; l < c.v_depth; ++l) {
        std::string lp = vpfx + "blocks." + std::to_string(l) + ".";
        AeVitLayerW &vw = eng->vit_layers[l];
        vw.ln1_w = ae_alloc_bf16(eng, Dv); vw.ln1_b = ae_alloc_bf16(eng, Dv);
        vw.w_qkv = ae_alloc_bf16(eng, (size_t)3u * Dv * Dv); vw.b_qkv = ae_alloc_bf16(eng, 3u * Dv);
        vw.w_o   = ae_alloc_bf16(eng, (size_t)Dv * Dv); vw.b_o = ae_alloc_bf16(eng, Dv);
        vw.ln2_w = ae_alloc_bf16(eng, Dv); vw.ln2_b = ae_alloc_bf16(eng, Dv);
        vw.w_fc1 = ae_alloc_bf16(eng, (size_t)FFNv * Dv); vw.b_fc1 = ae_alloc_bf16(eng, FFNv);
        vw.w_fc2 = ae_alloc_bf16(eng, (size_t)Dv * FFNv); vw.b_fc2 = ae_alloc_bf16(eng, Dv);
        if (!vw.ln1_w || !vw.ln1_b || !vw.w_qkv || !vw.b_qkv || !vw.w_o || !vw.b_o ||
            !vw.ln2_w || !vw.ln2_b || !vw.w_fc1 || !vw.b_fc1 || !vw.w_fc2 || !vw.b_fc2)
            return AE_ERR_OOM;
        if ((rc = ae_st_upload_bf16(ar, lp + "norm1.weight", vw.ln1_w, Dv, err_msg)) != AE_OK) return rc;
        if ((rc = ae_st_upload_bf16(ar, lp + "norm1.bias", vw.ln1_b, Dv, err_msg)) != AE_OK) return rc;
        if ((rc = ae_st_upload_bf16(ar, lp + "attn.qkv.weight", vw.w_qkv, (uint64_t)3u * Dv * Dv, err_msg)) != AE_OK) return rc;
        if ((rc = ae_st_upload_bf16(ar, lp + "attn.qkv.bias", vw.b_qkv, 3u * Dv, err_msg)) != AE_OK) return rc;
        if ((rc = ae_st_upload_bf16(ar, lp + "attn.proj.weight", vw.w_o, (uint64_t)Dv * Dv, err_msg)) != AE_OK) return rc;
        if ((rc = ae_st_upload_bf16(ar, lp + "attn.proj.bias", vw.b_o, Dv, err_msg)) != AE_OK) return rc;
        if ((rc = ae_st_upload_bf16(ar, lp + "norm2.weight", vw.ln2_w, Dv, err_msg)) != AE_OK) return rc;
        if ((rc = ae_st_upload_bf16(ar, lp + "norm2.bias", vw.ln2_b, Dv, err_msg)) != AE_OK) return rc;
        if ((rc = ae_st_upload_bf16(ar, lp + "mlp.linear_fc1.weight", vw.w_fc1, (uint64_t)FFNv * Dv, err_msg)) != AE_OK) return rc;
        if ((rc = ae_st_upload_bf16(ar, lp + "mlp.linear_fc1.bias", vw.b_fc1, FFNv, err_msg)) != AE_OK) return rc;
        if ((rc = ae_st_upload_bf16(ar, lp + "mlp.linear_fc2.weight", vw.w_fc2, (uint64_t)Dv * FFNv, err_msg)) != AE_OK) return rc;
        if ((rc = ae_st_upload_bf16(ar, lp + "mlp.linear_fc2.bias", vw.b_fc2, Dv, err_msg)) != AE_OK) return rc;
    }

    uint32_t m_dim = 4u * Dv;
    /* Main merger (pre-merge LN on Dv=1152) */
    eng->v_main_merger.ln_w  = ae_alloc_bf16(eng, Dv);
    eng->v_main_merger.ln_b  = ae_alloc_bf16(eng, Dv);
    eng->v_main_merger.fc1_w = ae_alloc_bf16(eng, (size_t)m_dim * m_dim);
    eng->v_main_merger.fc1_b = ae_alloc_bf16(eng, m_dim);
    eng->v_main_merger.fc2_w = ae_alloc_bf16(eng, (size_t)Dt * m_dim);
    eng->v_main_merger.fc2_b = ae_alloc_bf16(eng, Dt);
    if (!eng->v_main_merger.ln_w || !eng->v_main_merger.ln_b ||
        !eng->v_main_merger.fc1_w || !eng->v_main_merger.fc1_b ||
        !eng->v_main_merger.fc2_w || !eng->v_main_merger.fc2_b)
        return AE_ERR_OOM;
    if ((rc = ae_st_upload_bf16(ar, vpfx + "merger.norm.weight", eng->v_main_merger.ln_w, Dv, err_msg)) != AE_OK) return rc;
    if ((rc = ae_st_upload_bf16(ar, vpfx + "merger.norm.bias", eng->v_main_merger.ln_b, Dv, err_msg)) != AE_OK) return rc;
    if ((rc = ae_st_upload_bf16(ar, vpfx + "merger.linear_fc1.weight", eng->v_main_merger.fc1_w, (uint64_t)m_dim * m_dim, err_msg)) != AE_OK) return rc;
    if ((rc = ae_st_upload_bf16(ar, vpfx + "merger.linear_fc1.bias", eng->v_main_merger.fc1_b, m_dim, err_msg)) != AE_OK) return rc;
    if ((rc = ae_st_upload_bf16(ar, vpfx + "merger.linear_fc2.weight", eng->v_main_merger.fc2_w, (uint64_t)Dt * m_dim, err_msg)) != AE_OK) return rc;
    if ((rc = ae_st_upload_bf16(ar, vpfx + "merger.linear_fc2.bias", eng->v_main_merger.fc2_b, Dt, err_msg)) != AE_OK) return rc;

    /* DeepStack mergers (post-merge LN on 4*Dv=4608) */
    for (uint32_t k = 0u; k < c.v_num_ds_layers; ++k) {
        std::string dp = vpfx + "deepstack_merger_list." + std::to_string(k) + ".";
        AeVitMergerW &dm = eng->v_ds_mergers[k];
        dm.ln_w  = ae_alloc_bf16(eng, m_dim);
        dm.ln_b  = ae_alloc_bf16(eng, m_dim);
        dm.fc1_w = ae_alloc_bf16(eng, (size_t)m_dim * m_dim);
        dm.fc1_b = ae_alloc_bf16(eng, m_dim);
        dm.fc2_w = ae_alloc_bf16(eng, (size_t)Dt * m_dim);
        dm.fc2_b = ae_alloc_bf16(eng, Dt);
        if (!dm.ln_w || !dm.ln_b || !dm.fc1_w || !dm.fc1_b || !dm.fc2_w || !dm.fc2_b)
            return AE_ERR_OOM;
        if ((rc = ae_st_upload_bf16(ar, dp + "norm.weight", dm.ln_w, m_dim, err_msg)) != AE_OK) return rc;
        if ((rc = ae_st_upload_bf16(ar, dp + "norm.bias", dm.ln_b, m_dim, err_msg)) != AE_OK) return rc;
        if ((rc = ae_st_upload_bf16(ar, dp + "linear_fc1.weight", dm.fc1_w, (uint64_t)m_dim * m_dim, err_msg)) != AE_OK) return rc;
        if ((rc = ae_st_upload_bf16(ar, dp + "linear_fc1.bias", dm.fc1_b, m_dim, err_msg)) != AE_OK) return rc;
        if ((rc = ae_st_upload_bf16(ar, dp + "linear_fc2.weight", dm.fc2_w, (uint64_t)Dt * m_dim, err_msg)) != AE_OK) return rc;
        if ((rc = ae_st_upload_bf16(ar, dp + "linear_fc2.bias", dm.fc2_b, Dt, err_msg)) != AE_OK) return rc;
    }

    return ae_load_qwen3_lm_weights(eng, ar, lpfx, err_msg);
}

/* Deterministic synthetic weights strictly for kernel/plumbing unit tests */
static inline void ae_fill_synth_bf16(uint16_t *d_ptr, size_t n, uint64_t &rng, float scale) {
    std::vector<uint16_t> h(n);
    for (size_t i = 0; i < n; ++i) {
        rng = rng * 6364136223846793005ULL + 1442695040888963407ULL;
        float u = (float)((int32_t)(rng >> 33) & 0xffff) / 32768.0f - 1.0f;
        __nv_bfloat16 b = __float2bfloat16_rn(u * scale);
        memcpy(&h[i], &b, 2);
    }
    cudaMemcpy(d_ptr, h.data(), n * 2u, cudaMemcpyHostToDevice);
}

static inline void ae_fill_ones_bf16(uint16_t *d_ptr, size_t n) {
    std::vector<uint16_t> h(n);
    __nv_bfloat16 one = __float2bfloat16_rn(1.0f);
    uint16_t u1; memcpy(&u1, &one, 2);
    for (size_t i = 0; i < n; ++i) h[i] = u1;
    cudaMemcpy(d_ptr, h.data(), n * 2u, cudaMemcpyHostToDevice);
}

#endif /* AE_ENGINE_LOADER_CUH */
