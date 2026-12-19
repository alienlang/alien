#ifndef ALIEN_DIFFUSION_CUDA_H
#define ALIEN_DIFFUSION_CUDA_H

#include <stddef.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

/* ==========================================================================
 * AlienDiffusion C-ABI Contract (Version 1)
 * Zero implicit padding across every struct; frozen via static_assert.
 * All fallible entry points return int32_t status codes (no C++ exceptions).
 * ========================================================================== */

#define AD_ABI_VERSION              1u

/* Status codes */
#define AD_OK                       0
#define AD_ERR_INVALID_ARG         -1
#define AD_ERR_IO                  -2
#define AD_ERR_SAFETENSORS         -3
#define AD_ERR_OOM                 -4
#define AD_ERR_CUDA                -5
#define AD_ERR_GRAPH               -6
#define AD_ERR_UNSUPPORTED         -7
#define AD_ERR_STATE               -8

/* Architecture IDs */
#define AD_ARCH_FLUX                0
#define AD_ARCH_DIT                 1

/* Scheduler IDs */
#define AD_SCHED_FLOW_EULER         0
#define AD_SCHED_DDIM               1
#define AD_SCHED_DPM2M              2

/* Quantization modes */
#define AD_QUANT_BF16               0
#define AD_QUANT_W4A16              1  /* Deferred post-v1 -> AD_ERR_UNSUPPORTED */

/* Denoising state dtypes */
#define AD_STATE_BF16               0
#define AD_STATE_FP32               1

/* Hard compile-time bounds */
#define AD_MAX_STEPS                256
#define AD_GRAPH_UNROLL_MAX_STEPS   64
#define AD_MAX_BATCH                16
#define AD_MAX_TXT_LEN              512
#define AD_MAX_RESOLUTION           2048
#define AD_SLAB_ALIGN               256u
#define AD_MAX_SLAB_REGIONS         48u
#define AD_MAX_MODEL_FILE_BYTES     (64LL * 1024LL * 1024LL)

/* Phase bitmasks */
#define AD_PHASE_TEXT               1u
#define AD_PHASE_XFORM              2u
#define AD_PHASE_VAE                4u
#define AD_PHASE_ALL                7u

/* Conditioning-file required_mask bit definitions */
#define AD_COND_BIT_Z0              (1u << 0)
#define AD_COND_BIT_FLUX_PAIR       (1u << 1)
#define AD_COND_BIT_DIT_CLASS       (1u << 2)

/* Slab Region IDs (42 canonical regions: 17 persistent + 7 text + 11 xform + 7 vae) */
typedef enum AdSlabRegionId {
    /* Persistent (AD_PHASE_ALL = 7): 0..16 */
    AD_REG_Z0                 = 0,
    AD_REG_LAT_F32            = 1,
    AD_REG_LAT_BF16           = 2,
    AD_REG_PROMPT_EMBEDS      = 3,
    AD_REG_POOLED_EMBEDS      = 4,
    AD_REG_CLASS_IDS          = 5,
    AD_REG_ROPE_COS           = 6,
    AD_REG_ROPE_SIN           = 7,
    AD_REG_POS_EMB            = 8,
    AD_REG_SCHED_TABLES       = 9,
    AD_REG_STEP_IDX           = 10,
    AD_REG_CUBLAS_WS          = 11,
    AD_REG_GEMM_F32_STRIP     = 12,
    AD_REG_RGB8_OUT           = 13,
    AD_REG_RAW_MODEL_OUT      = 14,
    AD_REG_CFG_EPS            = 15,
    AD_REG_DPM_PREV_X0        = 16,

    /* Text-encoder overlay (AD_PHASE_TEXT = 1): 17..23 */
    AD_REG_TXT_TOK_IDS        = 17,
    AD_REG_TXT_HIDDEN         = 18,
    AD_REG_TXT_QKV            = 19,
    AD_REG_TXT_ATTN_OUT       = 20,
    AD_REG_TXT_FFN_A          = 21,
    AD_REG_TXT_FFN_B          = 22,
    AD_REG_T5_BUCKET_LUT      = 23,

    /* Transformer overlay (AD_PHASE_XFORM = 2): 24..34 */
    AD_REG_TXT_STREAM         = 24,
    AD_REG_IMG_STREAM         = 25,
    AD_REG_JOINT_HIDDEN       = 26,
    AD_REG_NORM_TMP           = 27,
    AD_REG_QKV_BUF            = 28,
    AD_REG_Q_PACK             = 29,
    AD_REG_K_PACK             = 30,
    AD_REG_V_PACK             = 31,
    AD_REG_ATTN_MLP_CAT       = 32,
    AD_REG_FF_HIDDEN          = 33,
    AD_REG_MOD_PARAMS         = 34,
    AD_REG_TEMB               = 35,

    /* VAE overlay (AD_PHASE_VAE = 4): 36..42 */
    AD_REG_VAE_PING           = 36,
    AD_REG_VAE_PONG           = 37,
    AD_REG_VAE_RES            = 38,
    AD_REG_VAE_IM2COL         = 39,
    AD_REG_VAE_ATTN_SCRATCH   = 40,
    AD_REG_VAE_GN_STATS       = 41,
    AD_REG_VAE_OUT            = 42,

    AD_REG_COUNT              = 43
} AdSlabRegionId;

/* Tensor Readback Slot IDs */
typedef enum AdTensorSlotId {
    AD_SLOT_LAT_F32           = 0,
    AD_SLOT_RAW_MODEL_OUT     = 1,
    AD_SLOT_CFG_EPS           = 2,
    AD_SLOT_DPM_PREV_X0       = 3,
    AD_SLOT_PROMPT_EMBEDS     = 4,
    AD_SLOT_POOLED_EMBEDS     = 5,
    AD_SLOT_VAE_F32           = 6,
    AD_SLOT_RGB8              = 7,
    AD_SLOT_COUNT             = 8
} AdTensorSlotId;

/* Stat IDs */
typedef enum AdStatId {
    /* Integer stats (ad_ffi_get_stat_i64) */
    AD_STAT_WEIGHT_BYTES           = 0,
    AD_STAT_WORK_SLAB_BYTES        = 1,
    AD_STAT_PEAK_DRIVER_VRAM_BYTES = 2,
    AD_STAT_GRAPH_NODES            = 3,
    AD_STAT_AUTOTUNE_SHAPES        = 4,
    /* Millisecond double stats (ad_ffi_get_stat_f64) */
    AD_STAT_LOAD_MS                = 100,
    AD_STAT_PLAN_SELECT_MS         = 101,
    AD_STAT_GRAPH_CAPTURE_MS       = 102,
    AD_STAT_TEXT_ENCODE_MS         = 103,
    AD_STAT_STEP_MS                = 104,
    AD_STAT_DENOISE_MS             = 105,
    AD_STAT_VAE_MS                 = 106,
    AD_STAT_E2E_MS                 = 107
} AdStatId;

/* Fixed-width structs (ZERO implicit padding) */

typedef struct AdModelConfig {
    uint32_t abi_version;               /* offset   0 */
    int32_t  arch;                      /* offset   4 */
    int32_t  quant_mode;                /* offset   8 */
    int32_t  has_text_encoders;         /* offset  12 */
    int32_t  num_layers;                /* offset  16 */
    int32_t  num_single_layers;         /* offset  20 */
    int32_t  num_heads;                 /* offset  24 */
    int32_t  head_dim;                  /* offset  28 */
    int32_t  hidden_dim;                /* offset  32 */
    int32_t  in_channels;               /* offset  36 */
    int32_t  out_channels;              /* offset  40 */
    int32_t  patch_size;                /* offset  44 */
    int32_t  sample_size;               /* offset  48 */
    int32_t  joint_attn_dim;            /* offset  52 */
    int32_t  pooled_dim;                /* offset  56 */
    int32_t  axes_dims_rope[3];         /* offset  60..71 */
    int32_t  guidance_embeds;           /* offset  72 */
    int32_t  num_classes;               /* offset  76 */
    int32_t  vae_latent_channels;       /* offset  80 */
    int32_t  vae_block_out_channels[4]; /* offset  84..99 */
    int32_t  vae_layers_per_block;      /* offset 100 */
    int32_t  vae_norm_num_groups;       /* offset 104 */
    int32_t  vae_use_post_quant_conv;   /* offset 108 */
    int32_t  clip_vocab_size;           /* offset 112 */
    int32_t  clip_hidden_dim;           /* offset 116 */
    int32_t  clip_num_layers;           /* offset 120 */
    int32_t  clip_num_heads;            /* offset 124 */
    int32_t  clip_max_len;              /* offset 128 */
    int32_t  clip_eos_token_id;         /* offset 132 */
    int32_t  t5_vocab_size;             /* offset 136 */
    int32_t  t5_hidden_dim;             /* offset 140 */
    int32_t  t5_ff_dim;                 /* offset 144 */
    int32_t  t5_num_layers;             /* offset 148 */
    int32_t  t5_num_heads;              /* offset 152 */
    int32_t  t5_rel_bias_buckets;       /* offset 156 */
    int32_t  use_dynamic_shifting;      /* offset 160 */
    int32_t  base_image_seq_len;        /* offset 164 */
    int32_t  max_image_seq_len;         /* offset 168 */
    int32_t  num_train_timesteps;       /* offset 172 */
    float    norm_eps;                  /* offset 176 */
    float    vae_scaling_factor;        /* offset 180 */
    float    vae_shift_factor;          /* offset 184 */
    int32_t  reserved0;                 /* offset 188 (explicit 8-byte alignment pad) */
    double   sched_shift;               /* offset 192 */
    double   sched_base_shift;          /* offset 200 */
    double   sched_max_shift;           /* offset 208 */
    int64_t  weight_bytes;              /* offset 216 */
} AdModelConfig;                        /* sizeof = 224 */

typedef struct AdRunConfig {
    uint32_t abi_version;               /* offset  0 */
    int32_t  height;                    /* offset  4 */
    int32_t  width;                     /* offset  8 */
    int32_t  batch_size;                /* offset 12 */
    int32_t  txt_len;                   /* offset 16 */
    int32_t  num_steps;                 /* offset 20 */
    int32_t  sched_kind;                /* offset 24 */
    int32_t  state_dtype;               /* offset 28 */
    int32_t  vae_fp32;                  /* offset 32 */
    int32_t  use_cuda_graph;            /* offset 36 */
    int32_t  deterministic_plan;        /* offset 40 */
    float    cfg_scale;                 /* offset 44 */
    float    guidance_scale;            /* offset 48 */
    int32_t  reserved0;                 /* offset 52 (explicit pad to 56) */
} AdRunConfig;                          /* sizeof = 56 */

typedef struct AdScheduleTables {
    uint32_t abi_version;                        /* offset     0 */
    int32_t  num_steps;                          /* offset     4 */
    int32_t  sched_kind;                         /* offset     8 */
    int32_t  reserved;                           /* offset    12 */
    float    sigmas[AD_MAX_STEPS + 1];           /* offset    16 (1028 bytes) */
    float    timesteps[AD_MAX_STEPS];            /* offset  1044 (1024 bytes) */
    int32_t  step_order[AD_MAX_STEPS];           /* offset  2068 (1024 bytes) */
    float    alpha_t[AD_MAX_STEPS];              /* offset  3092 (1024 bytes) */
    float    sigma_t[AD_MAX_STEPS];              /* offset  4116 (1024 bytes) */
    float    inv_alpha[AD_MAX_STEPS];            /* offset  5140 (1024 bytes) */
    float    sigma_over_alpha[AD_MAX_STEPS];     /* offset  6164 (1024 bytes) */
    float    ddim_a_prev[AD_MAX_STEPS];          /* offset  7188 (1024 bytes) */
    float    ddim_b_prev[AD_MAX_STEPS];          /* offset  8212 (1024 bytes) */
    float    dpm_sigma_ratio[AD_MAX_STEPS];      /* offset  9236 (1024 bytes) */
    float    dpm_alpha_expm1[AD_MAX_STEPS];      /* offset 10260 (1024 bytes) */
    float    dpm_inv_r[AD_MAX_STEPS];            /* offset 11284 (1024 bytes) */
    float    dpm_c0[AD_MAX_STEPS];               /* offset 12308 (1024 bytes) */
    float    dpm_c1[AD_MAX_STEPS];               /* offset 13332 (1024 bytes) */
    float    dpm_c2[AD_MAX_STEPS];               /* offset 14356 (1024 bytes) */
    float    guidance_scalar;                    /* offset 15380 (   4 bytes) */
} AdScheduleTables;                              /* sizeof = 15384 */

typedef struct AdSlabRegion {
    int32_t  region_id;                 /* offset  0 */
    uint32_t phase_mask;                /* offset  4 */
    uint64_t offset;                    /* offset  8 */
    uint64_t size;                      /* offset 16 */
} AdSlabRegion;                         /* sizeof = 24 */

typedef struct AdSlabPlan {
    uint32_t     abi_version;                     /* offset   0 */
    uint32_t     num_regions;                     /* offset   4 */
    uint64_t     total_work_bytes;                /* offset   8 */
    AdSlabRegion regions[AD_MAX_SLAB_REGIONS];    /* offset  16 (1152 bytes) */
} AdSlabPlan;                                     /* sizeof = 1168 */

#ifdef __cplusplus
static_assert(offsetof(AdModelConfig, reserved0) == 188, "AdModelConfig.reserved0 offset");
static_assert(offsetof(AdModelConfig, sched_shift) == 192, "AdModelConfig.sched_shift offset");
static_assert(offsetof(AdModelConfig, sched_base_shift) == 200, "AdModelConfig.sched_base_shift offset");
static_assert(offsetof(AdModelConfig, sched_max_shift) == 208, "AdModelConfig.sched_max_shift offset");
static_assert(offsetof(AdModelConfig, weight_bytes) == 216, "AdModelConfig.weight_bytes offset");
static_assert(sizeof(AdModelConfig) == 224, "AdModelConfig sizeof");

static_assert(offsetof(AdRunConfig, cfg_scale) == 44, "AdRunConfig.cfg_scale offset");
static_assert(offsetof(AdRunConfig, guidance_scale) == 48, "AdRunConfig.guidance_scale offset");
static_assert(offsetof(AdRunConfig, reserved0) == 52, "AdRunConfig.reserved0 offset");
static_assert(sizeof(AdRunConfig) == 56, "AdRunConfig sizeof");

static_assert(offsetof(AdScheduleTables, sigmas) == 16, "AdScheduleTables.sigmas offset");
static_assert(offsetof(AdScheduleTables, timesteps) == 1044, "AdScheduleTables.timesteps offset");
static_assert(offsetof(AdScheduleTables, step_order) == 2068, "AdScheduleTables.step_order offset");
static_assert(offsetof(AdScheduleTables, dpm_c2) == 14356, "AdScheduleTables.dpm_c2 offset");
static_assert(offsetof(AdScheduleTables, guidance_scalar) == 15380, "AdScheduleTables.guidance_scalar offset");
static_assert(sizeof(AdScheduleTables) == 15384, "AdScheduleTables sizeof");

static_assert(offsetof(AdSlabRegion, offset) == 8, "AdSlabRegion.offset");
static_assert(offsetof(AdSlabRegion, size) == 16, "AdSlabRegion.size");
static_assert(sizeof(AdSlabRegion) == 24, "AdSlabRegion sizeof");

static_assert(offsetof(AdSlabPlan, total_work_bytes) == 8, "AdSlabPlan.total_work_bytes offset");
static_assert(offsetof(AdSlabPlan, regions) == 16, "AdSlabPlan.regions offset");
static_assert(sizeof(AdSlabPlan) == 1168, "AdSlabPlan sizeof");
#endif

/* ==========================================================================
 * Public C-ABI Entry Points
 * ========================================================================== */

int32_t ad_ffi_create(
    const char* model_dir,
    int32_t arch,
    int32_t quant_mode,
    int32_t load_text_encoders,
    int64_t vram_budget_bytes,
    int64_t* out_handle);

int32_t ad_ffi_destroy(int64_t handle);

int32_t ad_ffi_get_model_config(int64_t handle, AdModelConfig* out_cfg);

int32_t ad_ffi_prepare_run(
    int64_t handle,
    const AdRunConfig* run_cfg,
    const AdScheduleTables* sched,
    const AdSlabPlan* plan);

int32_t ad_ffi_encode_text(
    int64_t handle,
    int32_t batch_size,
    const int32_t* clip_ids,
    int32_t clip_len,
    const int32_t* t5_ids,
    int32_t t5_len);

int32_t ad_ffi_load_cond_safetensors(
    int64_t handle,
    const char* path,
    uint32_t required_mask);

int32_t ad_ffi_set_latents_host(
    int64_t handle,
    const float* z0_f32,
    int64_t num_elems);

int32_t ad_ffi_set_class_ids(
    int64_t handle,
    const int32_t* class_ids,
    int32_t batch_size);

int32_t ad_ffi_set_step_state(
    int64_t handle,
    int32_t step_idx,
    const float* x_t_f32,
    int64_t x_elems,
    const float* prev_x0_f32,
    int64_t prev_elems);

int32_t ad_ffi_run_e2e(int64_t handle);

int32_t ad_ffi_run_step(
    int64_t handle,
    int32_t step_idx,
    int32_t apply_scheduler_update);

int32_t ad_ffi_run_vae(int64_t handle);

int32_t ad_ffi_copy_tensor_out(
    int64_t handle,
    int32_t slot_id,
    void* dst,
    int64_t dst_bytes);

int32_t ad_ffi_get_stat_i64(int64_t handle, int32_t stat_id, int64_t* out_val);
int32_t ad_ffi_get_stat_f64(int64_t handle, int32_t stat_id, double* out_val);

int32_t ad_ffi_last_error(int64_t handle, char* dst, int64_t dst_cap);

/* Descriptor-relative regular-file read helper for CLI tokenizer assets */
int32_t ad_ffi_read_model_file(
    const char* model_dir,
    const char* subdir,
    const char* leaf,
    int64_t max_bytes,
    uint8_t* dst,
    int64_t dst_cap,
    int64_t* out_len);

/* Host-testable validation entry points (also used internally by ad_ffi_prepare_run) */
int32_t ad_validate_slab_plan(
    const AdModelConfig* model_cfg,
    const AdRunConfig* run_cfg,
    const AdSlabPlan* plan,
    int64_t vram_budget_bytes,
    char* err_buf,
    int64_t err_cap);

int32_t ad_validate_schedule(
    const AdModelConfig* model_cfg,
    const AdRunConfig* run_cfg,
    const AdScheduleTables* sched,
    char* err_buf,
    int64_t err_cap);

#ifdef __cplusplus
}
#endif

#endif /* ALIEN_DIFFUSION_CUDA_H */
