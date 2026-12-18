#ifndef AE_ENGINE_STATE_CUH
#define AE_ENGINE_STATE_CUH

#include <cuda_bf16.h>
#include <cuda_runtime.h>
#include <math.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include <atomic>
#include <mutex>
#include <string>
#include <vector>

#include "ae_engine_gemm.cuh"
#include "ae_flash_varlen.cuh"
#include "ae_kernels.cuh"
#include "ae_safetensors.cuh"
#include "ae_vit_kernels.cuh"
#include "alien_embed_cuda.h"

static constexpr uint32_t AE_LM_BUCKETS[AE_NUM_LM_BUCKETS] = {
    64u, 128u, 192u, 256u, 384u, 512u, 768u, 1024u,
    1536u, 2048u, 3072u, 4096u, 6144u, 8192u, 12288u, 16384u
};

static constexpr uint32_t AE_IMG_BUCKETS[AE_NUM_IMG_BUCKETS] = {
    1u, 2u, 4u, 8u, 16u, 32u
};

enum AeSlotState {
    AE_SLOT_FREE = 0,
    AE_SLOT_FILLING = 1,
    AE_SLOT_SUBMITTED = 2,
    AE_SLOT_DONE = 3,
    AE_SLOT_FAILED = 4
};

enum AeStageBit {
    AE_STAGE_H2D = 1u << 0,
    AE_STAGE_COMPUTE = 1u << 1,
    AE_STAGE_D2H = 1u << 2
};

struct AeLmLayerW {
    uint16_t *attn_norm = nullptr;     /* [D] */
    uint16_t *attn_norm_b = nullptr;   /* optional [D] (RoBERTa) */
    uint16_t *w_qkv = nullptr;         /* [(Hq + 2*Hkv)*Dh, D] */
    uint16_t *b_qkv = nullptr;         /* optional */
    uint16_t *q_norm = nullptr;        /* optional [Dh] */
    uint16_t *k_norm = nullptr;        /* optional [Dh] */
    uint16_t *w_o = nullptr;           /* [D, Hq*Dh] */
    uint16_t *b_o = nullptr;           /* optional [D] */
    uint16_t *mlp_norm = nullptr;      /* [D] */
    uint16_t *mlp_norm_b = nullptr;    /* optional [D] */
    uint16_t *w_gate_up = nullptr;     /* [2*FFN, D] or [FFN, D] (RoBERTa) */
    uint16_t *b_gate_up = nullptr;     /* optional */
    uint16_t *w_down = nullptr;        /* [D, FFN] */
    uint16_t *b_down = nullptr;        /* optional [D] */

    /* Optional W8A8 quantized linear weights (replace BF16 weights on load) */
    int8_t *wq_qkv = nullptr;      float *ws_qkv = nullptr;
    int8_t *wq_o = nullptr;        float *ws_o = nullptr;
    int8_t *wq_gate_up = nullptr;  float *ws_gate_up = nullptr;
    int8_t *wq_down = nullptr;     float *ws_down = nullptr;
};

struct AeVitLayerW {
    uint16_t *ln1_w = nullptr; uint16_t *ln1_b = nullptr;
    uint16_t *w_qkv = nullptr; uint16_t *b_qkv = nullptr;
    uint16_t *w_o = nullptr;   uint16_t *b_o = nullptr;
    uint16_t *ln2_w = nullptr; uint16_t *ln2_b = nullptr;
    uint16_t *w_fc1 = nullptr; uint16_t *b_fc1 = nullptr;
    uint16_t *w_fc2 = nullptr; uint16_t *b_fc2 = nullptr;
};

struct AeVitMergerW {
    uint16_t *ln_w = nullptr;  uint16_t *ln_b = nullptr;
    uint16_t *fc1_w = nullptr; uint16_t *fc1_b = nullptr;
    uint16_t *fc2_w = nullptr; uint16_t *fc2_b = nullptr;
};

struct AeSiglipMapHeadW {
    uint16_t *probe = nullptr;    /* [1, D] */
    uint16_t *w_q = nullptr;      uint16_t *b_q = nullptr;
    uint16_t *w_k = nullptr;      uint16_t *b_k = nullptr;
    uint16_t *w_v = nullptr;      uint16_t *b_v = nullptr;
    uint16_t *w_o = nullptr;      uint16_t *b_o = nullptr;
    uint16_t *ln_w = nullptr;     uint16_t *ln_b = nullptr;
    uint16_t *fc1_w = nullptr;    uint16_t *fc1_b = nullptr;
    uint16_t *fc2_w = nullptr;    uint16_t *fc2_b = nullptr;
};

struct AeSlotData {
    AeSlotState state = AE_SLOT_FREE;
    uint64_t generation = 0;
    uint32_t touched_streams = 0;
    uint32_t fences_recorded = 0;
    uint32_t cur_num_seqs = 0;
    uint32_t cur_num_tokens = 0;
    uint32_t cur_bucket_tokens = 0;
    uint32_t cur_used_graph = 0;

    /* Pinned host buffers */
    int32_t *h_token_ids = nullptr;
    int32_t *h_cu_seqlens = nullptr;
    int32_t *h_pos_ids = nullptr;
    int32_t *h_pos_3d = nullptr;
    int32_t *h_vis_slot = nullptr;
    int32_t *h_out_dims = nullptr;
    uint32_t *h_num_seqs = nullptr;
    uint8_t *h_rgb_u8 = nullptr;
    AeImgDesc *h_img_descs = nullptr;
    float *h_out_embeds = nullptr;
    uint8_t *h_item_status = nullptr;

    /* Device staging & private output buffers */
    int32_t *d_token_ids = nullptr;
    int32_t *d_cu_seqlens = nullptr;
    int32_t *d_pos_ids = nullptr;
    int32_t *d_pos_3d = nullptr;
    int32_t *d_vis_slot = nullptr;
    int32_t *d_out_dims = nullptr;
    uint32_t *d_num_seqs = nullptr;
    uint8_t *d_rgb_u8 = nullptr;
    float *d_out_embeds = nullptr;
    uint8_t *d_item_status = nullptr;

    /* Per-slot events */
    cudaEvent_t ev_h2d_start = nullptr;
    cudaEvent_t ev_h2d_done = nullptr;
    cudaEvent_t ev_compute_done = nullptr;
    cudaEvent_t ev_d2h_done = nullptr;

    /* Per-(slot, lm_bucket) captured CUDA Graphs */
    cudaGraphExec_t lm_graphs[AE_NUM_LM_BUCKETS] = {};
    /* Per-(slot, img_bucket) captured SigLIP2 ViT CUDA Graphs */
    cudaGraphExec_t vit_graphs[AE_NUM_IMG_BUCKETS] = {};
};

struct AeEngine {
    AeModelConfig cfg{};
    AeRuntimeOpts opts{};
    AeBlasEngine blas{};

    std::mutex mu;
    bool loaded = false;
    bool ready = false;
    bool is_synthetic = false;
    std::atomic<bool> poisoned{false};

    /* Three non-blocking streams */
    cudaStream_t s_h2d = nullptr;
    cudaStream_t s_compute = nullptr;
    cudaStream_t s_d2h = nullptr;

    /* Model weights (LM) */
    uint16_t *d_tok_emb = nullptr;
    uint16_t *d_pos_emb = nullptr;
    uint16_t *d_type_emb = nullptr;
    uint16_t *d_emb_ln_w = nullptr;
    uint16_t *d_emb_ln_b = nullptr;
    uint16_t *d_final_norm = nullptr;
    std::vector<AeLmLayerW> lm_layers;

    /* Model weights (Vision) */
    uint16_t *d_v_patch_w = nullptr;
    uint16_t *d_v_patch_b = nullptr;
    uint16_t *d_v_pos_emb = nullptr;
    uint16_t *d_v_post_ln_w = nullptr;
    uint16_t *d_v_post_ln_b = nullptr;
    std::vector<AeVitLayerW> vit_layers;
    AeVitMergerW v_main_merger{};
    AeVitMergerW v_ds_mergers[3]{};
    AeSiglipMapHeadW v_map_head{};

    /* Precomputed RoPE tables */
    float *d_cos_tab = nullptr;
    float *d_sin_tab = nullptr;
    /* Cache per-(gh, gw) 2D Vision RoPE tables (never frees or mutates an in-flight table on s_compute!) */
    std::unordered_map<uint64_t, std::pair<float *, float *>> vit_rope_cache;
    float *d_vit_cos_2d = nullptr;
    float *d_vit_sin_2d = nullptr;

    /* Shared activation arena (exclusively owned by FIFO S_compute) */
    void *d_arena_vis_out = nullptr;
    size_t arena_vis_out_bytes = 0;
    uint16_t *d_vis_embeds = nullptr;
    uint16_t *d_ds_embeds[3] = {};

    void *d_arena_work = nullptr;
    size_t arena_work_bytes = 0;

    /* Non-aliasing LM transient views inside d_arena_work */
    uint16_t *d_x = nullptr;          /* [max_tokens, D] */
    uint16_t *d_norm = nullptr;       /* [max_tokens, D] */
    uint16_t *d_qkv = nullptr;        /* [max_tokens, (Hq+2*Hkv)*Dh] */
    uint16_t *d_q = nullptr;          /* [max_tokens, Hq*Dh] */
    uint16_t *d_k = nullptr;          /* [max_tokens, Hkv*Dh] */
    uint16_t *d_v = nullptr;          /* [max_tokens, Hkv*Dh] */
    uint16_t *d_attn_o = nullptr;     /* [max_tokens, Hq*Dh] */
    uint16_t *d_proj = nullptr;       /* [max_tokens, D] */
    uint16_t *d_gate_up = nullptr;    /* [max_tokens, 2*FFN] */
    uint16_t *d_ffn = nullptr;        /* [max_tokens, FFN] */
    /* W8A8 views (alias inside d_arena_work) */
    int8_t *d_act_i8 = nullptr;       /* [max_tokens, max(D, FFN)] */
    float *d_act_scale = nullptr;     /* [max_tokens] */
    int32_t *d_gemm_i32 = nullptr;    /* [max_tokens, max(D_qkv, 2*FFN)] */
    /* Scheduler & pooling buffers (non-overlapping end of d_arena_work) */
    AeAttnWorkItem *d_attn_work = nullptr;
    uint32_t *d_attn_ntiles = nullptr;
    AePoolChunk *d_pool_chunks = nullptr;
    uint32_t *d_seq_chunk_off = nullptr;
    uint32_t *d_pool_nchunks = nullptr;
    float *d_pool_partials = nullptr;
    uint32_t max_attn_tiles = 0;
    uint32_t max_pool_chunks = 0;

    /* Vision transient views (alias d_arena_work cleanly before LM starts) */
    uint16_t *d_v_patches = nullptr;
    uint16_t *d_v_x = nullptr;
    uint16_t *d_v_norm = nullptr;
    uint16_t *d_v_qkv = nullptr;
    uint16_t *d_v_q = nullptr;
    uint16_t *d_v_k = nullptr;
    uint16_t *d_v_v = nullptr;
    uint16_t *d_v_o_pad = nullptr;
    uint16_t *d_v_o = nullptr;
    uint16_t *d_v_fc1 = nullptr;
    uint16_t *d_v_map_q = nullptr;
    uint16_t *d_v_map_k = nullptr;
    uint16_t *d_v_map_v = nullptr;
    uint16_t *d_v_map_out = nullptr;
    uint16_t *d_v_map_ln = nullptr;
    uint16_t *d_v_map_fc1 = nullptr;
    uint16_t *d_v_merger_buf = nullptr;
    int32_t *d_v_cu_seqlens = nullptr;
    uint32_t *d_v_num_imgs = nullptr;

    /* Accounting */
    uint64_t weights_bytes = 0;
    uint64_t staging_device_bytes = 0;
    uint64_t staging_host_bytes = 0;

    AeSlotData slots[AE_NUM_SLOTS];
};

static inline void ae_set_err(AeError *err, int32_t code, const char *msg) {
    if (!err) return;
    err->struct_size = sizeof(AeError);
    err->abi_version = AE_ABI_VERSION;
    err->code = code;
    snprintf(err->msg, AE_ERR_MSG_BYTES, "%s", msg ? msg : "");
}

static inline size_t ae_align256(size_t n) { return (n + 255u) & ~(size_t)255u; }

/* Build exact FP64 -> FP32 1D RoPE cos/sin table [max_ctx, Dh/2] */
static inline int32_t ae_build_rope_tables(AeEngine *eng) {
    uint32_t max_ctx = eng->cfg.max_ctx;
    uint32_t half = eng->cfg.head_dim / 2u;
    if (half == 0u || max_ctx == 0u) return AE_OK;
    double theta = (double)eng->cfg.rope_theta;
    std::vector<float> h_cos((size_t)max_ctx * half);
    std::vector<float> h_sin((size_t)max_ctx * half);
    for (uint32_t d = 0u; d < half; ++d) {
        double inv_freq = 1.0 / pow(theta, (2.0 * (double)d) / (double)(2u * half));
        for (uint32_t p = 0u; p < max_ctx; ++p) {
            double ang = (double)p * inv_freq;
            h_cos[(size_t)p * half + d] = (float)cos(ang);
            h_sin[(size_t)p * half + d] = (float)sin(ang);
        }
    }
    size_t nb = (size_t)max_ctx * half * sizeof(float);
    if (cudaMalloc(&eng->d_cos_tab, nb) != cudaSuccess) return AE_ERR_OOM;
    if (cudaMalloc(&eng->d_sin_tab, nb) != cudaSuccess) return AE_ERR_OOM;
    cudaMemcpy(eng->d_cos_tab, h_cos.data(), nb, cudaMemcpyHostToDevice);
    cudaMemcpy(eng->d_sin_tab, h_sin.data(), nb, cudaMemcpyHostToDevice);
    eng->weights_bytes += 2u * nb;
    return AE_OK;
}

/* Build or retrieve cached Qwen3-VL 2D Vision RoPE tables for (gh, gw) in 2x2 merge order.
 * Never frees or overwrites any table potentially referenced by in-flight kernels on s_compute. */
static inline int32_t ae_ensure_vit_rope_2d(AeEngine *eng, uint32_t gh, uint32_t gw) {
    uint64_t key = ((uint64_t)gh << 32) | (uint64_t)gw;
    auto it = eng->vit_rope_cache.find(key);
    if (it != eng->vit_rope_cache.end()) {
        eng->d_vit_cos_2d = it->second.first;
        eng->d_vit_sin_2d = it->second.second;
        return AE_OK;
    }

    uint32_t N = gh * gw;
    uint32_t half = eng->cfg.v_head_dim / 2u; /* 36 */
    uint32_t qtr = half / 2u;                 /* 18 */
    std::vector<float> h_cos((size_t)N * half);
    std::vector<float> h_sin((size_t)N * half);
    uint32_t mgw = gw / 2u;
    for (uint32_t p = 0u; p < N; ++p) {
        uint32_t m_idx = p >> 2;
        uint32_t sub = p & 3u;
        uint32_t r = (m_idx / mgw) * 2u + (sub >> 1);
        uint32_t c = (m_idx % mgw) * 2u + (sub & 1u);
        for (uint32_t d = 0u; d < qtr; ++d) {
            double inv_freq = 1.0 / pow(10000.0, (2.0 * (double)d) / (double)(half));
            double ar = (double)r * inv_freq;
            double ac = (double)c * inv_freq;
            h_cos[(size_t)p * half + d] = (float)cos(ar);
            h_sin[(size_t)p * half + d] = (float)sin(ar);
            h_cos[(size_t)p * half + qtr + d] = (float)cos(ac);
            h_sin[(size_t)p * half + qtr + d] = (float)sin(ac);
        }
    }
    size_t nb = (size_t)N * half * sizeof(float);
    float *dc = nullptr, *ds = nullptr;
    if (cudaMalloc(&dc, nb) != cudaSuccess) return AE_ERR_OOM;
    if (cudaMalloc(&ds, nb) != cudaSuccess) { cudaFree(dc); return AE_ERR_OOM; }
    if (cudaMemcpy(dc, h_cos.data(), nb, cudaMemcpyHostToDevice) != cudaSuccess ||
        cudaMemcpy(ds, h_sin.data(), nb, cudaMemcpyHostToDevice) != cudaSuccess) {
        cudaFree(dc); cudaFree(ds); return AE_ERR_CUDA;
    }
    eng->vit_rope_cache.emplace(key, std::make_pair(dc, ds));
    eng->d_vit_cos_2d = dc;
    eng->d_vit_sin_2d = ds;
    return AE_OK;
}

#endif /* AE_ENGINE_STATE_CUH */
