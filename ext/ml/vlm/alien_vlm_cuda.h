/* AlienVLM Pure C11 Public ABI (`ext/ml/vlm/alien_vlm_cuda.h`).
 * All handles (`VlmSeqHandle*`) and span descriptors (`const VlmBufSpan*`) are passed
 * strictly by pointer (zero by-value aggregates; scalar c-ptr compatible with Pure Alien FFI).
 * Compiles cleanly under `gcc -std=c11 -Wall -Wextra -Werror -pedantic`.
 */
#ifndef ALIEN_VLM_CUDA_H
#define ALIEN_VLM_CUDA_H

#include <stddef.h>
#include <stdint.h>
#include "vlm_arena_manifest.h"

#ifdef __cplusplus
extern "C" {
#endif

typedef struct VlmEngine VlmEngine;

enum VlmStatus {
    VLM_OK               = 0,
    /* Class 1: Recoverable (never poisons engine) */
    VLM_ERR_INVALID_ARG  = -1,
    VLM_ERR_BOUNDS       = -2,
    VLM_ERR_BUSY         = -3,
    VLM_ERR_NOT_LOADED   = -4,
    VLM_ERR_OOM_KV       = -5,
    VLM_ERR_UNSUPPORTED  = -6,
    VLM_ERR_NONFINITE    = -7,
    VLM_ERR_IO           = -8,
    /* Class 2: Engine-poisoning */
    VLM_ERR_POISONED     = -100,
    VLM_ERR_CUDA         = -101,
    /* Class 3: Context-fatal */
    VLM_ERR_CONTEXT_LOST = -200
};

enum VlmDmaDisposition {
    VLM_DMA_DRAINED             = 0u,
    VLM_DMA_UNPROVEN_QUARANTINE = 1u
};

enum VlmMemDomain {
    VLM_MEM_HOST   = 0u,
    VLM_MEM_DEVICE = 1u
};

enum VlmMediaKind {
    VLM_MEDIA_IMAGE = 0u,
    VLM_MEDIA_VIDEO = 1u
};

enum VlmRowStatus {
    VLM_ROW_OK                 = 0u,
    VLM_ROW_EOS                = 1u,
    VLM_ROW_FAULT_NONFINITE    = 2u,
    VLM_ROW_INACTIVE_PRIOR_EOS = 3u
};

enum VlmOptFlags {
    VLM_OPT_NONE      = 0u,
    VLM_OPT_FORCE_FA2 = 1u << 1
};

typedef struct VlmError {
    int32_t  code;
    uint32_t dma_state;
    char     msg[192];
} VlmError;

typedef struct VlmBufSpan {
    void    *ptr;
    size_t   capacity_bytes;
    uint32_t mem_domain;
    uint32_t reserved;
} VlmBufSpan;

typedef struct VlmSeqHandle {
    uint64_t engine_id;
    uint64_t seq_gen;
    uint32_t slot_idx;
    uint32_t reserved;
} VlmSeqHandle;

typedef struct VlmMediaDesc {
    uint32_t media_kind;
    uint32_t h_in;
    uint32_t w_in;
    uint32_t h_out;
    uint32_t w_out;
    uint32_t t_frames;
    float    second_per_grid_t;
    uint32_t reserved;
} VlmMediaDesc;

typedef struct VlmVisMediaEntry {
    uint32_t media_kind;
    uint32_t grid_t;
    uint32_t llm_h;
    uint32_t llm_w;
    float    second_per_grid_t;
    uint32_t embed_offset;
    uint32_t embed_count;
    uint32_t reserved;
} VlmVisMediaEntry;

typedef struct VlmVisManifest {
    uint64_t         model_gen;
    uint64_t         vis_epoch;
    uint32_t         num_media;
    uint32_t         total_vis_tokens;
    VlmVisMediaEntry entries[VLM_QWEN_MAX_MEDIA_CAP];
} VlmVisManifest;

typedef struct VlmTensorSpec {
    const char *name;
    uint32_t    shard_idx;
    uint32_t    dtype; /* 0 = BF16, 1 = F32, 2 = F16 */
    uint64_t    file_offset;
    uint64_t    byte_len;
    uint32_t    ndim;
    uint32_t    shape[5];
} VlmTensorSpec;

typedef struct VlmWeightManifest {
    uint32_t             struct_size;
    uint32_t             abi_version;
    uint32_t             num_shards;
    uint32_t             num_tensors;
    const char * const  *shard_paths;
    const VlmTensorSpec *tensors;
    uint32_t             num_eos_ids;
    int32_t              eos_ids[8];
    int32_t              pad_id;
    int32_t              image_token_id;
    int32_t              video_token_id;
    uint32_t             reserved;
} VlmWeightManifest;

typedef struct VlmEncodeRequest {
    uint32_t            num_media;
    uint32_t            opt_flags;
    const VlmMediaDesc *media;
    const VlmBufSpan   *rgb_in;
    const VlmBufSpan   *out_vis; /* optional export span; may be NULL for Qwen persist-only */
} VlmEncodeRequest;

typedef struct VlmPrefillRow {
    const VlmSeqHandle     *seq;
    uint32_t                seq_len;
    uint32_t                media_start;
    uint32_t                media_count;
    uint32_t                reserved;
    const VlmVisMediaEntry *expected_media;
} VlmPrefillRow;

typedef struct VlmPrefillRequest {
    uint32_t              batch_size;
    uint32_t              emit_first_token;
    uint32_t              ignore_eos;
    uint32_t              opt_flags;
    float                 temperature;
    float                 top_p;
    uint64_t              vis_epoch;
    const VlmBufSpan     *vis_override;          /* NULL -> use engine A_persist.vis_embed_buf */
    const VlmVisManifest *vis_override_manifest; /* required if vis_override != NULL */
    const VlmPrefillRow  *rows;
    const VlmBufSpan     *input_ids;             /* concatenated sum_b seq_len int32 */
    const VlmBufSpan     *out_first_tokens;      /* optional [B] int32 if emit_first_token == 1 */
    const VlmBufSpan     *out_logits;            /* optional [B, V] fp32 */
    const VlmBufSpan     *out_row_status;        /* required [B] uint32 */
} VlmPrefillRequest;

typedef struct VlmDecodeRequest {
    uint32_t                   batch_size;
    uint32_t                   replay_steps;
    uint32_t                   ignore_eos;
    uint32_t                   opt_flags;
    float                      temperature;
    float                      top_p;
    const VlmSeqHandle * const *seqs;
    const VlmBufSpan          *out_tokens;     /* [B, replay_steps] int32 */
    const VlmBufSpan          *out_lens;       /* [B] uint32 */
    const VlmBufSpan          *out_row_status; /* [B] uint32 */
} VlmDecodeRequest;

typedef struct VlmDeviceCaps {
    int32_t  device_id;
    int32_t  cc_major;
    int32_t  cc_minor;
    int32_t  sm_count;
    uint64_t optin_smem_bytes;
    uint64_t total_vram_bytes;
    int32_t  cublaslt_version;
    int32_t  fp8_outer_vec_supported;
    int32_t  fa3_supported;
    int32_t  reserved;
} VlmDeviceCaps;

#if defined(__STDC_VERSION__) && __STDC_VERSION__ >= 201112L
_Static_assert(sizeof(VlmBufSpan) == 24u, "VlmBufSpan exact 24-byte layout");
_Static_assert(sizeof(VlmSeqHandle) == 24u, "VlmSeqHandle exact 24-byte layout");
#endif

/* Pure math helpers (no CUDA context required). */
int vlm_smart_resize(uint32_t h_in, uint32_t w_in, uint32_t min_pixels, uint32_t max_pixels,
                     uint32_t *h_out, uint32_t *w_out);

/* Engine lifecycle & queries. */
int  vlm_query_device_caps(int32_t device_id, VlmDeviceCaps *out_caps, VlmError *err);
int  vlm_engine_create(int32_t device_id, const VlmModelConfig *cfg,
                       const VlmArenaPlan *expected_plan, VlmEngine **out_eng, VlmError *err);
void vlm_engine_destroy(VlmEngine *eng); /* NULL-safe, single-use; honors dma_quarantined */

/* Checkpoint loading (single-fd pread snapshot, F32->BF16 RNE for SigLIP, reload retirement). */
int  vlm_engine_load_safetensors(VlmEngine *eng, const VlmWeightManifest *manifest, VlmError *err);
int  vlm_engine_load_model_dir(VlmEngine *eng, const char *model_dir, VlmError *err);

/* Sequence registry (eager full physical page reservation). */
int  vlm_seq_alloc(VlmEngine *eng, uint32_t max_slots, uint64_t rng_seed,
                   VlmSeqHandle *out_handle, VlmError *err);
int  vlm_seq_free(VlmEngine *eng, const VlmSeqHandle *handle, VlmError *err);

/* Inference execution (externally serialized, synchronous stream drain before return). */
int  vlm_engine_required_encode_bytes(const VlmEngine *eng, uint32_t num_media,
                                      const VlmMediaDesc *media, uint64_t *out_bytes, VlmError *err);
int  vlm_engine_encode_images(VlmEngine *eng, const VlmEncodeRequest *req,
                              VlmVisManifest *out_manifest, VlmError *err);
int  vlm_engine_prefill(VlmEngine *eng, const VlmPrefillRequest *req, VlmError *err);
int  vlm_engine_decode(VlmEngine *eng, const VlmDecodeRequest *req, VlmError *err);

#ifdef __cplusplus
}
#endif
#endif /* ALIEN_VLM_CUDA_H */
