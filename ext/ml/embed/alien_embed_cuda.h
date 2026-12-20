#ifndef ALIEN_EMBED_CUDA_H
#define ALIEN_EMBED_CUDA_H

#include <stddef.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

#define AE_ABI_VERSION 1u
#define AE_NUM_SLOTS 3u
#define AE_NUM_LM_BUCKETS 16u
#define AE_NUM_IMG_BUCKETS 6u
#define AE_MAX_ALLOWED_DIMS 16u
#define AE_ERR_MSG_BYTES 256u

/* Error codes (0 = OK, negative = error) */
enum AeStatusCode {
    AE_OK = 0,
    AE_ERR_INVALID_ARG = -1,
    AE_ERR_ABI_MISMATCH = -2,
    AE_ERR_OOM = -3,
    AE_ERR_CUDA = -4,
    AE_ERR_NOT_READY = -5,
    AE_ERR_NO_FREE_SLOT = -6,
    AE_ERR_INVALID_LEASE = -7,
    AE_ERR_SLOT_BUSY = -8,
    AE_ERR_ENGINE_POISONED = -9,
    AE_ERR_EMPTY_SEQ = -10,
    AE_ERR_INVALID_TOKEN_ID = -11,
    AE_ERR_INVALID_POS = -12,
    AE_ERR_INVALID_DIM = -13,
    AE_ERR_INVALID_VIS_INDEX = -14,
    AE_ERR_ORPHAN_IMAGE_TOKEN = -15,
    AE_ERR_ORPHAN_VISION_MARKER = -16,
    AE_ERR_UNSUPPORTED_MODALITY = -17,
    AE_ERR_UNSUPPORTED_GEOMETRY = -18,
    AE_ERR_PAD_TOKEN_IN_RAGGED = -19,
    AE_ERR_CHECKPOINT_IO = -20,
    AE_ERR_DUP_TENSOR = -21,
    AE_ERR_UNEXPECTED_TENSOR = -22,
    AE_ERR_SCHEMA_MISMATCH = -23,
    AE_ERR_NONFINITE = -24,
    AE_ERR_CAPTURE_FAILED = -25
};

/* Per-item device status flags written into d_item_status[slot][b] */
enum AeItemStatusFlags {
    AE_ITEM_OK = 0u,
    AE_ITEM_ERR_NONFINITE = 1u,
    AE_ITEM_WARN_ZERO_NORM = 2u
};

/* Model profile kinds */
enum AeProfileKind {
    AE_PROFILE_QWEN3_EMBED = 1u,
    AE_PROFILE_ROBERTA_EMBED = 2u,
    AE_PROFILE_SIGLIP2_VIT = 3u,
    AE_PROFILE_QWEN3_VL_EMBED = 4u
};

/* Pooling modes */
enum AePoolMode {
    AE_POOL_LAST = 0u,
    AE_POOL_MEAN = 1u,
    AE_POOL_CLS = 2u,
    AE_POOL_SIGLIP_MAP = 3u
};

/* Compute precision modes */
enum AePrecisionMode {
    AE_PREC_BF16 = 0u,
    AE_PREC_W8A8 = 1u
};

/* Runtime option bitflags */
enum AeRuntimeFlags {
    AE_OPT_NONE = 0u,
    AE_OPT_NO_GRAPH = 1u << 0,
    AE_OPT_SKIP_WARMUP_GRAPHS = 1u << 1
};

/* Batch descriptor flags */
enum AeBatchFlags {
    AE_BATCH_NONE = 0u,
    AE_BATCH_HAS_POS3D = 1u << 0,
    AE_BATCH_HAS_IMAGES = 1u << 1,
    AE_BATCH_FORCE_EAGER = 1u << 2
};

typedef struct AeError {
    uint32_t struct_size;
    uint32_t abi_version;
    int32_t code;
    uint32_t reserved;
    char msg[AE_ERR_MSG_BYTES];
} AeError;

typedef struct AeSlotLease {
    uint32_t struct_size;
    uint32_t abi_version;
    uint32_t slot_id;
    uint32_t reserved;
    uint64_t generation;
} AeSlotLease;

/* Compact 24-byte image descriptor array element inside AeSlotView */
typedef struct AeImgDesc {
    uint32_t owner_seq;
    uint32_t height;
    uint32_t width;
    uint32_t tok_start;
    uint64_t rgb_off;
} AeImgDesc;

typedef struct AeModelConfig {
    uint32_t struct_size;
    uint32_t abi_version;
    uint32_t profile;          /* AeProfileKind */
    uint32_t pool_mode;        /* AePoolMode */
    uint32_t precision;        /* AePrecisionMode */
    uint32_t causal;           /* 0 or 1 */
    uint32_t qk_norm;          /* 0 or 1 */
    uint32_t has_qkv_bias;     /* 0 or 1 */
    uint32_t tie_embeddings;   /* 0 or 1 */
    uint32_t l2_normalize;     /* 0 or 1 */

    /* Text / LM dimensions */
    uint32_t num_layers;
    uint32_t hidden_size;
    uint32_t num_heads;
    uint32_t num_kv_heads;
    uint32_t head_dim;
    uint32_t intermediate_size;
    uint32_t vocab_size;
    uint32_t max_ctx;
    uint32_t pad_id;
    uint32_t eos_id;
    uint32_t pos_table_rows;   /* RoBERTa learned pos table rows (514) */
    uint32_t reserved_0;
    float rms_eps;
    float rope_theta;

    /* Multimodal / Vision dimensions */
    uint32_t v_depth;
    uint32_t v_hidden_size;
    uint32_t v_intermediate_size;
    uint32_t v_num_heads;
    uint32_t v_head_dim;       /* logical head dim (72) */
    uint32_t v_head_dim_pad;   /* physical padded dim (80 or 128) */
    uint32_t v_patch_size;     /* 14 (SigLIP2) or 16 (Qwen3-VL) */
    uint32_t v_temporal_patch; /* 1 (SigLIP2) or 2 (Qwen3-VL) */
    uint32_t v_spatial_merge;  /* 1 (SigLIP2) or 2 (Qwen3-VL) */
    uint32_t v_pos_grid_side;  /* 27 (SigLIP2) or 48 (Qwen3-VL) */
    uint32_t v_img_tok_id;     /* 151655 */
    uint32_t v_vis_start_id;   /* 151652 */
    uint32_t v_vis_end_id;     /* 151653 */
    uint32_t v_ds_layers[3];   /* {8, 16, 24} */
    uint32_t v_num_ds_layers;  /* 0 or 3 */
    uint32_t mrope_sec[3];     /* {24, 20, 20} */

    /* Output dimensions & Matryoshka bounds */
    uint32_t out_dim_max;
    uint32_t min_allowed_dim;
    float img_mean[3];
    float img_std[3];
} AeModelConfig;

typedef struct AeRuntimeOpts {
    uint32_t struct_size;
    uint32_t abi_version;
    uint32_t device_id;        /* relative to CUDA_VISIBLE_DEVICES (0) */
    uint32_t flags;            /* AeRuntimeFlags */
    uint32_t max_tokens;       /* e.g. 16384 */
    uint32_t max_seqs;         /* e.g. 256 */
    uint32_t max_images;       /* e.g. 32 */
    uint32_t max_raw_patches;  /* e.g. 41472 */
    uint32_t max_vis_tokens;   /* e.g. 10368 */
    uint32_t reserved_0;
    uint64_t rgb_cap_bytes;    /* per-slot RGB staging capacity */
} AeRuntimeOpts;

typedef struct AeSlotView {
    uint32_t struct_size;
    uint32_t abi_version;
    uint32_t max_tokens;
    uint32_t max_seqs;
    uint32_t max_images;
    uint32_t out_dim_stride;
    uint64_t rgb_cap_bytes;
    int32_t *token_ids;        /* [max_tokens] */
    int32_t *cu_seqlens;       /* [max_seqs + 1] */
    int32_t *pos_ids;          /* [max_tokens] */
    int32_t *pos_3d;           /* [max_tokens * 3] row-major (t, h, w) */
    int32_t *out_dims;         /* [max_seqs] */
    uint8_t *rgb_u8;           /* [rgb_cap_bytes] */
    AeImgDesc *img_descs;      /* [max_images] */
    float *out_embeds;         /* [max_seqs * out_dim_stride] */
    uint8_t *item_status;      /* [max_seqs] */
} AeSlotView;

typedef struct AeBatchDesc {
    uint32_t struct_size;
    uint32_t abi_version;
    uint32_t num_seqs;
    uint32_t num_tokens;
    uint32_t num_images;
    uint32_t flags;            /* AeBatchFlags */
    uint64_t rgb_used_bytes;
} AeBatchDesc;

typedef struct AeBatchStats {
    uint32_t struct_size;
    uint32_t abi_version;
    uint32_t bucket_tokens;
    uint32_t used_graph;
    uint32_t num_nonfinite;
    uint32_t num_zero_norm;
    float h2d_ms;
    float compute_ms;
    float d2h_ms;
    float total_ms;
} AeBatchStats;

typedef struct AeHbmStats {
    uint32_t struct_size;
    uint32_t abi_version;
    uint64_t weights_bytes;
    uint64_t arena_vis_out_bytes;
    uint64_t arena_work_bytes;
    uint64_t staging_device_bytes;
    uint64_t staging_host_pinned_bytes;
    uint64_t workspace_bytes;
    uint64_t kv_cache_bytes;   /* ALWAYS 0 */
    uint64_t total_allocated_bytes;
    uint64_t cuda_free_bytes;
    uint64_t cuda_total_bytes;
} AeHbmStats;

typedef struct AeEngine AeEngine;

/* ABI layout assertions */
#if defined(__STDC_VERSION__) && __STDC_VERSION__ >= 201112L
_Static_assert(sizeof(AeImgDesc) == 24, "AeImgDesc must be 24 bytes");
_Static_assert(sizeof(AeSlotLease) == 24, "AeSlotLease must be 24 bytes");
_Static_assert(sizeof(AeBatchDesc) == 32, "AeBatchDesc must be 32 bytes");
_Static_assert(offsetof(AeError, struct_size) == 0, "struct_size at offset 0");
_Static_assert(offsetof(AeError, abi_version) == 4, "abi_version at offset 4");
_Static_assert(offsetof(AeSlotLease, abi_version) == 4, "AeSlotLease abi_version at offset 4");
#elif defined(__cplusplus)
static_assert(sizeof(AeImgDesc) == 24, "AeImgDesc must be 24 bytes");
static_assert(sizeof(AeSlotLease) == 24, "AeSlotLease must be 24 bytes");
static_assert(sizeof(AeBatchDesc) == 32, "AeBatchDesc must be 32 bytes");
static_assert(offsetof(AeError, struct_size) == 0, "struct_size at offset 0");
static_assert(offsetof(AeError, abi_version) == 4, "abi_version at offset 4");
static_assert(offsetof(AeSlotLease, abi_version) == 4, "AeSlotLease abi_version at offset 4");
#endif

/* Preset config initializers */
void ae_config_init_qwen3_embed_0_6b(AeModelConfig *cfg);
void ae_config_init_qwen3_embed_4b(AeModelConfig *cfg);
void ae_config_init_roberta_large(AeModelConfig *cfg);
void ae_config_init_siglip2_so400m_384(AeModelConfig *cfg);
void ae_config_init_qwen3_vl_8b(AeModelConfig *cfg);
void ae_runtime_opts_default(AeRuntimeOpts *opts);

/* Engine lifecycle & slot API */
int32_t ae_engine_create(const AeModelConfig *cfg, const AeRuntimeOpts *opts,
                         AeEngine **out, AeError *err);
int32_t ae_engine_load_safetensors(AeEngine *eng, const char *dir_path, AeError *err);
int32_t ae_engine_load_synthetic_test_only(AeEngine *eng, uint64_t seed, AeError *err);
int32_t ae_engine_warmup_graphs(AeEngine *eng, AeError *err);

int32_t ae_engine_acquire_slot(AeEngine *eng, AeSlotLease *out_lease,
                               AeSlotView *out_view, AeError *err);
int32_t ae_engine_abort_slot(AeEngine *eng, AeSlotLease lease, AeError *err);
int32_t ae_engine_submit_slot(AeEngine *eng, AeSlotLease lease,
                              const AeBatchDesc *desc, AeError *err);
/* Returns AE_OK when complete, AE_ERR_NOT_READY when still running, or negative error */
int32_t ae_engine_query_slot(AeEngine *eng, AeSlotLease lease,
                             AeBatchStats *stats, AeError *err);
int32_t ae_engine_wait_slot(AeEngine *eng, AeSlotLease lease,
                            AeBatchStats *stats, AeError *err);
int32_t ae_engine_release_slot(AeEngine *eng, AeSlotLease lease, AeError *err);

int32_t ae_engine_get_hbm_stats(AeEngine *eng, AeHbmStats *out, AeError *err);
void ae_engine_destroy(AeEngine *eng);

/* Utility: returns smallest fitting LM bucket >= n_tokens, or 0 if > max_bucket */
uint32_t ae_pick_lm_bucket(uint32_t n_tokens);

/* Flat-argument FFI helpers for Alien (avoiding struct-by-value ABI complexity in .aln) */
int32_t ae_ffi_create_preset(uint32_t profile_id, uint32_t precision,
                             uint32_t max_tokens, uint32_t max_seqs, uint32_t max_images,
                             uint32_t flags, void **out_eng);
int32_t ae_ffi_load_safetensors(void *eng, const char *dir_path);
int32_t ae_ffi_load_synthetic(void *eng, uint64_t seed);
int32_t ae_ffi_warmup(void *eng);
int32_t ae_ffi_acquire_slot(void *eng, uint64_t *out_slot_and_gen, void **out_ptrs_9);
int32_t ae_ffi_abort_slot(void *eng, uint32_t slot_id, uint64_t gen);
int32_t ae_ffi_submit_slot(void *eng, uint32_t slot_id, uint64_t gen,
                           uint32_t num_seqs, uint32_t num_tokens,
                           uint32_t num_images, uint32_t flags, uint64_t rgb_used_bytes);
int32_t ae_ffi_query_slot(void *eng, uint32_t slot_id, uint64_t gen, float *out_stats_4);
int32_t ae_ffi_wait_slot(void *eng, uint32_t slot_id, uint64_t gen, float *out_stats_4);
int32_t ae_ffi_wait_slot_stats(void *eng, uint32_t slot_id, uint64_t gen, AeBatchStats *out_stats);
int32_t ae_ffi_release_slot(void *eng, uint32_t slot_id, uint64_t gen);
int32_t ae_ffi_get_hbm_stats(void *eng, uint64_t *out_u64_10);
void ae_ffi_destroy(void *eng);

#ifdef __cplusplus
}
#endif

#endif /* ALIEN_EMBED_CUDA_H */
