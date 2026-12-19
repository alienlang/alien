/* AlienVLM Internal Engine Layout, Context Guard, & Allocation-Kind Span Validator. */
#ifndef ALIEN_VLM_INTERNAL_CUH
#define ALIEN_VLM_INTERNAL_CUH

#include <cuda.h>
#include <cuda_bf16.h>
#include <cuda_runtime.h>
#include <cublasLt.h>
#include <atomic>
#include <cmath>
#include <cstdarg>
#include <cstdio>
#include <cstring>
#include "alien_vlm_cuda.h"

#define VLM_MAX_SEQS 64u
#define VLM_MAX_BUCKETS 4u

struct VlmSeqSlot {
    uint32_t live;
    uint32_t faulted;
    uint64_t seq_gen;
    uint64_t model_gen;
    uint32_t max_slots;
    uint32_t num_pages;
    uint32_t seq_len;
    uint32_t rope_pos;
    int32_t  rope_delta;
    uint32_t has_pending_token;
    uint32_t finished;
    int32_t  cur_tok;
    uint64_t rng_seed;
    uint64_t rng_step;
    uint32_t page_ids[VLM_QWEN_MAX_PAGES_CAP];
};

/* Fixed <= 8192-byte device control struct inside A_persist.decode_state_ctrl. */
struct VlmDeviceCtrl {
    uint32_t active_B;
    uint32_t call_step;
    uint32_t ignore_eos;
    uint32_t num_eos_ids;
    int32_t  eos_ids[8];
    int32_t  pad_id;
    uint32_t max_gen;
    uint32_t max_pages;
    uint32_t vocab_size;
    float    temperature;
    float    top_p;
    int32_t  cur_tok[VLM_QWEN_MAX_BATCH_CAP];
    uint32_t seq_len[VLM_QWEN_MAX_BATCH_CAP];
    uint32_t max_slots[VLM_QWEN_MAX_BATCH_CAP];
    uint32_t rope_pos[VLM_QWEN_MAX_BATCH_CAP];
    uint32_t finished[VLM_QWEN_MAX_BATCH_CAP];
    uint32_t out_lens[VLM_QWEN_MAX_BATCH_CAP];
    uint32_t row_fault[VLM_QWEN_MAX_BATCH_CAP];
    uint32_t step_fault[VLM_QWEN_MAX_BATCH_CAP];
    uint32_t prefill_row_fault[VLM_QWEN_MAX_BATCH_CAP];
    uint64_t rng_seed[VLM_QWEN_MAX_BATCH_CAP];
    uint64_t rng_step[VLM_QWEN_MAX_BATCH_CAP];
    int32_t  prefill_cu_seqlens[VLM_QWEN_MAX_BATCH_CAP + 1u];
    uint32_t encode_nonfinite;
    uint32_t bad_tok_flag;
};

static_assert(sizeof(VlmDeviceCtrl) <= 8192u, "VlmDeviceCtrl fits in 8 KiB decode_state_ctrl");

struct VlmQwenVitLayerPtrs {
    __nv_bfloat16 *norm1, *qkv_w, *qkv_b, *proj_w, *proj_b;
    __nv_bfloat16 *norm2, *gu_w, *gu_b, *down_w, *down_b;
};

struct VlmQwenLlmLayerPtrs {
    __nv_bfloat16 *in_norm, *qkv_w, *qkv_b, *o_w, *post_norm, *gu_w, *down_w;
};

struct VlmSiglipLayerPtrs {
    __nv_bfloat16 *ln1_w, *ln1_b, *qkv_w, *qkv_b, *o_w, *o_b;
    __nv_bfloat16 *ln2_w, *ln2_b, *fc1_w, *fc1_b, *fc2_w, *fc2_b;
};

struct VlmEngine {
    uint64_t       engine_id;
    int32_t        device_id;
    CUcontext      cu_ctx;
    VlmDeviceCaps  caps;
    VlmModelConfig cfg;
    VlmArenaPlan   plan;

    std::atomic<uint32_t> in_flight;
    uint32_t       weights_loaded;
    uint32_t       poisoned;
    uint32_t       context_lost;
    uint32_t       dma_quarantined;
    uint64_t       model_gen;
    uint64_t       vis_epoch_seq;
    VlmVisManifest vis_manifest;

    cudaStream_t   stream;
    cublasLtHandle_t lt_handle;
    void          *d_slab;
    void          *d_workspace;
    void          *h_stage; /* 64 MiB pinned quarantineable host staging */

    /* Carved pointers into d_slab (zero per-request allocation). */
    __nv_bfloat16 *q_patch_vid, *q_patch_img, *q_m_ln, *q_m_w0, *q_m_b0, *q_m_w2, *q_m_b2;
    VlmQwenVitLayerPtrs q_vit[32];
    __nv_bfloat16 *q_embed, *q_final_norm, *q_lm_head;
    VlmQwenLlmLayerPtrs q_llm[36];
    __nv_bfloat16 *d_kv_cache;

    /* SigLIP carved weights */
    __nv_bfloat16 *s_patch_w, *s_patch_b, *s_pos_emb;
    __nv_bfloat16 *s_post_ln_w, *s_post_ln_b;
    __nv_bfloat16 *s_probe, *s_head_in_w, *s_head_in_b, *s_head_o_w, *s_head_o_b;
    __nv_bfloat16 *s_head_ln_w, *s_head_ln_b, *s_head_fc1_w, *s_head_fc1_b, *s_head_fc2_w, *s_head_fc2_b;
    VlmSiglipLayerPtrs s_layers[27];

    /* Carved A_persist pointers */
    __nv_bfloat16 *d_vis_embed_buf;
    float         *d_rope3d_cos_sin;
    float         *d_rope2d_cos_sin;
    int32_t       *d_win_idx, *d_rev_idx, *d_cu_seqlens, *d_cu_win_seqlens;
    int32_t       *d_prefill_tok_ids, *d_prefill_pos_3d;
    uint32_t      *d_vis_scatter_idx;
    uint32_t      *d_page_table;
    int32_t       *d_out_tokens;
    VlmDeviceCtrl *d_ctrl;
    /* SigLIP A_persist */
    __nv_bfloat16 *d_sig_out_map;
    int32_t       *d_sig_cu_seqlens;

    /* Carved A_work base */
    uint8_t       *d_work_base;

    /* Sequence registry & O(1) eager free-page stack */
    uint64_t       seq_gen_counter;
    VlmSeqSlot     seq_registry[VLM_MAX_SEQS];
    uint32_t       free_page_stack[VLM_QWEN_MAX_PAGES_CAP];
    uint32_t       free_pages;

    /* Model special tokens (from required generation_config.json on Qwen2.5-VL) */
    uint32_t       num_eos_ids;
    int32_t        eos_ids[8];
    int32_t        pad_id;
    int32_t        image_token_id;
    int32_t        video_token_id;

    /* Pre-captured decode CUDA Graphs for clamped B_bucket <= cfg.max_batch */
    cudaGraphExec_t decode_graphs[VLM_MAX_BUCKETS];
    uint32_t        decode_bucket_sizes[VLM_MAX_BUCKETS];
    uint32_t        graphs_ready;

    /* Pre-qualified cuBLASLt algo & descriptor cache (zero alloc after warmup cut!). */
    cublasLtMatmulDesc_t lt_desc_tn;
    cublasLtMatmulDesc_t lt_desc_tn_bias;
    cublasLtMatmulDesc_t lt_desc_tn_gelu_bias;
    struct LtAlgoSlot {
        int M, N, K, out_fp32, epilogue, add_res;
        cublasLtMatmulAlgo_t algo;
        int valid;
    };
    LtAlgoSlot lt_cache[96];
};

static inline void vlm_set_err(VlmError *err, int32_t code, uint32_t dma_state, const char *fmt, ...) {
    if (!err) return;
    err->code = code;
    err->dma_state = dma_state;
    va_list ap;
    va_start(ap, fmt);
    vsnprintf(err->msg, sizeof(err->msg), fmt, ap);
    va_end(ap);
}

static inline int vlm_is_sticky_cuda_err(cudaError_t ce) {
    return ce == cudaErrorIllegalAddress || ce == cudaErrorLaunchFailure ||
           ce == cudaErrorIllegalInstruction || ce == cudaErrorMisalignedAddress ||
           ce == cudaErrorHardwareStackError || ce == cudaErrorAssert ||
           ce == cudaErrorECCUncorrectable || ce == cudaErrorDeviceUninitialized;
}

/* RAII per-call CUDA context push/pop guard. */
struct VlmCtxGuard {
    CUcontext prev_ctx;
    int       pushed;
    int       ok;
    explicit VlmCtxGuard(CUcontext target) : prev_ctx(nullptr), pushed(0), ok(1) {
        if (cuCtxGetCurrent(&prev_ctx) != CUDA_SUCCESS) { ok = 0; return; }
        if (prev_ctx != target) {
            if (cuCtxPushCurrent(target) != CUDA_SUCCESS) { ok = 0; return; }
            pushed = 1;
        }
    }
    ~VlmCtxGuard() {
        if (pushed) {
            CUcontext popped = nullptr;
            (void)cuCtxPopCurrent(&popped);
        }
    }
};

/* RAII atomic in_flight serialization guard. */
struct VlmInFlightGuard {
    std::atomic<uint32_t> *flag;
    int acquired;
    explicit VlmInFlightGuard(std::atomic<uint32_t> *f) : flag(f), acquired(0) {
        uint32_t expected = 0u;
        if (flag->compare_exchange_strong(expected, 1u, std::memory_order_acq_rel)) acquired = 1;
    }
    ~VlmInFlightGuard() {
        if (acquired) flag->store(0u, std::memory_order_release);
    }
};

static inline int vlm_drain_stream(VlmEngine *eng, VlmError *err, const char *where) {
    cudaError_t ce = cudaStreamSynchronize(eng->stream);
    if (ce == cudaSuccess) return VLM_OK;
    eng->dma_quarantined = 1u;
    if (vlm_is_sticky_cuda_err(ce)) {
        eng->context_lost = 1u;
        vlm_set_err(err, VLM_ERR_CONTEXT_LOST, VLM_DMA_UNPROVEN_QUARANTINE,
                    "%s: fatal CUDA context error (%s)", where, cudaGetErrorString(ce));
        return VLM_ERR_CONTEXT_LOST;
    }
    eng->poisoned = 1u;
    vlm_set_err(err, VLM_ERR_CUDA, VLM_DMA_UNPROVEN_QUARANTINE,
                "%s: stream drain failed (%s)", where, cudaGetErrorString(ce));
    return VLM_ERR_CUDA;
}

#include "vlm_span_auth.cuh"

#endif /* ALIEN_VLM_INTERNAL_CUH */
