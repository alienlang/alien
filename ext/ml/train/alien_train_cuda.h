#ifndef ALIEN_TRAIN_CUDA_H
#define ALIEN_TRAIN_CUDA_H

#include <stddef.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

/* Public C-ABI v2 constants (v2 adds optional Hopper FP8 config & 4 static FP8 slab regions) */
#define AT_ABI_VERSION              2u
#define AT_ALIGN_BYTES              256u
#define AT_ALIGN_ELEMS              128u
#define AT_LAYER_WORK_BUFS          32u
#define AT_HEAD_WORK_BUFS           2u
#define AT_RMS_BWD_CTAS             108u
#define AT_EMBED_BWD_CTAS           256u
#define AT_NORM_PART_CTAS           256u
#define AT_CUBLASLT_WORKSPACE_BYTES 33554432ULL

/* Training modes */
#define AT_MODE_PRETRAIN            0
#define AT_MODE_LORA_SFT            1
#define AT_MODE_GRPO                2

/* Activation checkpointing modes */
#define AT_CKPT_NONE                0
#define AT_CKPT_FULL_LAYER          1

/* RoPE scaling modes */
#define AT_ROPE_NEOX                0
#define AT_ROPE_LLAMA3_SMOOTH       1

/* Phase IDs in AtBufSpan */
#define AT_PHASE_LAYER              0u
#define AT_PHASE_HEAD               1u

/* Layer work buffer indices (AT_LAYER_WORK_BUFS == 32) */
#define AT_LW_X_NORM1               0u
#define AT_LW_X_MID                 1u
#define AT_LW_X_NORM2               2u
#define AT_LW_INV_RMS1              3u
#define AT_LW_INV_RMS2              4u
#define AT_LW_QKV                   5u
#define AT_LW_DQKV                  6u
#define AT_LW_ATTN_O                7u
#define AT_LW_ATTN_PROJ             8u
#define AT_LW_MLP_PROJ              9u
#define AT_LW_FA_M                  10u
#define AT_LW_FA_LOGL               11u
#define AT_LW_FA_DELTA              12u
#define AT_LW_DQ_ACC                13u
#define AT_LW_DK_ACC                14u
#define AT_LW_DV_ACC                15u
#define AT_LW_GU                    16u
#define AT_LW_DGU                   17u
#define AT_LW_ACT                   18u
#define AT_LW_D_ACT                 19u
#define AT_LW_D_ATTN_O              20u
#define AT_LW_D_XNORM               21u
#define AT_LW_RMS_PART              22u
#define AT_LW_U_QKV                 23u
#define AT_LW_U_O                   24u
#define AT_LW_U_GU                  25u
#define AT_LW_U_DOWN                26u
#define AT_LW_LORA_DU               27u
#define AT_LW_Q_RAW                 28u
#define AT_LW_K_RAW                 29u
#define AT_LW_INV_Q                 30u
#define AT_LW_INV_K                 31u

/* Head work buffer indices (AT_HEAD_WORK_BUFS == 2) */
#define AT_HW_LOGITS_C              0u
#define AT_HW_DLOGITS_C             1u

/* Error codes */
#define AT_OK                       0
#define AT_ERR_INVALID_ARG          (-1)
#define AT_ERR_ABI_MISMATCH         (-2)
#define AT_ERR_PLAN_INVALID         (-3)
#define AT_ERR_VRAM_EXCEEDED        (-4)
#define AT_ERR_BOUNDS               (-5)
#define AT_ERR_UNSUPPORTED          (-6)
#define AT_ERR_CUDA                 (-7)
#define AT_ERR_CUBLAS               (-8)
#define AT_ERR_NONFINITE            (-9)
#define AT_ERR_POISONED             (-10)
#define AT_ERR_HANDLE               (-11)
#define AT_ERR_OOM_HOST             (-12)
#define AT_ERR_BUSY                 (-13)

/* FFI field IDs for window staging buffers */
#define AT_FFI_BUF_INPUT_IDS        0
#define AT_FFI_BUF_TARGETS          1
#define AT_FFI_BUF_LP_OLD           2
#define AT_FFI_BUF_ADVANTAGES       3

/* FFI field IDs for at_ffi_last_metric */
#define AT_FFI_METRIC_LOSS          0
#define AT_FFI_METRIC_Z_LOSS        1
#define AT_FFI_METRIC_KL_MEAN       2
#define AT_FFI_METRIC_CLIP_FRAC     3
#define AT_FFI_METRIC_GRAD_NORM     4
#define AT_FFI_METRIC_STEP_WALL_MS  5
#define AT_FFI_METRIC_GPU_EVENT_MS  6
#define AT_FFI_METRIC_HOST_SUB_US   7
#define AT_FFI_METRIC_WINDOW_ID     8
#define AT_FFI_METRIC_OPTIM_STEP    9
#define AT_FFI_METRIC_VALID_TOKENS  10
#define AT_FFI_METRIC_NONFINITE     11
#define AT_FFI_METRIC_SKIPPED       12
#define AT_FFI_METRIC_VALID         13

/* FFI field IDs for at_ffi_vram_stat */
#define AT_FFI_VRAM_STATIC_SLAB     0
#define AT_FFI_VRAM_CUBLASLT_WS     1
#define AT_FFI_VRAM_PINNED_HOST     2
#define AT_FFI_VRAM_DEV_TOTAL       3
#define AT_FFI_VRAM_DEV_FREE_BEFORE 4
#define AT_FFI_VRAM_DEV_FREE_AFTER  5
#define AT_FFI_VRAM_DRIVER_DELTA    6

/* Preset IDs for at_ffi_create_preset */
#define AT_PRESET_TINY_TEST         0
#define AT_PRESET_W1_1B             1
#define AT_PRESET_W2_3B             2
#define AT_PRESET_W3_8B             3

typedef struct AtEngine AtEngine;

typedef struct AtConfig {
    uint32_t abi_version;
    uint32_t struct_size;
    int32_t  mode;
    int32_t  device_id;
    int32_t  num_layers;
    int32_t  hidden_size;
    int32_t  intermediate_size;
    int32_t  num_heads;
    int32_t  num_kv_heads;
    int32_t  head_dim;
    int32_t  vocab_size;
    int32_t  has_qk_norm;
    int32_t  tie_word_embeddings;
    int32_t  ignore_index;
    int32_t  batch_size;
    int32_t  seq_len;
    int32_t  grad_accum_steps;
    int32_t  chunk_rows;
    int32_t  grpo_prompts;
    int32_t  grpo_group_size;
    int32_t  lora_rank;
    int32_t  ckpt_mode;
    int32_t  use_cuda_graph;
    int32_t  deterministic;
    int32_t  use_fp8;
    int32_t  rope_scale_type;
    int32_t  rope_orig_max_pos;
    float    lora_alpha;
    float    rms_eps;
    float    rope_theta;
    float    rope_factor;
    float    rope_low_freq_fac;
    float    rope_high_freq_fac;
    float    z_loss_coef;
    float    grpo_clip_eps;
    float    grpo_beta_kl;
    float    weight_decay;
    float    adam_beta1;
    float    adam_beta2;
    float    adam_eps;
    float    max_grad_norm;
    uint64_t vram_budget_bytes;
} AtConfig;

typedef struct AtBufSpan {
    uint64_t off;
    uint64_t sz;
    uint32_t buf_id;
    uint32_t phase_id;
} AtBufSpan;

typedef struct AtArenaPlan {
    uint32_t  abi_version;
    uint32_t  struct_size;
    uint64_t  n_decay_elems;
    uint64_t  n_nodecay_elems;
    uint64_t  n_train_elems;
    uint64_t  n_base_elems;
    uint64_t  off_w_base;
    uint64_t  sz_w_base;
    uint64_t  off_w_bf16;
    uint64_t  sz_w_bf16;
    uint64_t  off_w_master;
    uint64_t  sz_w_master;
    uint64_t  off_grad;
    uint64_t  sz_grad;
    uint64_t  off_adam_m;
    uint64_t  sz_adam_m;
    uint64_t  off_adam_v;
    uint64_t  sz_adam_v;
    uint64_t  off_ckpt;
    uint64_t  sz_ckpt;
    uint64_t  off_persist;
    uint64_t  sz_persist;
    uint64_t  off_in0;
    uint64_t  sz_in0;
    uint64_t  off_in1;
    uint64_t  sz_in1;
    uint64_t  off_out0;
    uint64_t  sz_out0;
    uint64_t  off_out1;
    uint64_t  sz_out1;
    uint64_t  off_work;
    uint64_t  sz_work;
    AtBufSpan layer_bufs[AT_LAYER_WORK_BUFS];
    AtBufSpan head_bufs[AT_HEAD_WORK_BUFS];
    uint64_t  off_w_fp8;
    uint64_t  sz_w_fp8;
    uint64_t  off_w_fp8_t;
    uint64_t  sz_w_fp8_t;
    uint64_t  off_fp8_scales;
    uint64_t  sz_fp8_scales;
    uint64_t  off_fp8_work;
    uint64_t  sz_fp8_work;
    uint64_t  total_slab_bytes;
} AtArenaPlan;

typedef struct AtStepMetrics {
    double   loss;
    double   z_loss;
    double   kl_mean;
    double   clip_frac;
    double   grad_norm;
    double   step_wall_ms;
    double   gpu_event_ms;
    double   host_submit_us;
    uint64_t window_id;
    uint64_t optim_step;
    uint64_t valid_tokens;
    uint32_t found_nonfinite;
    uint32_t step_skipped;
    uint32_t metrics_valid;
    uint32_t _pad;
} AtStepMetrics;

typedef struct AtVramStats {
    uint64_t static_slab_bytes;
    uint64_t cublaslt_workspace_bytes;
    uint64_t pinned_host_bytes;
    uint64_t device_total_bytes;
    uint64_t device_free_before_create;
    uint64_t device_free_after_create;
    uint64_t driver_delta_bytes;
    double   init_total_ms;
    double   autotune_ms;
    double   graph_capture_ms;
} AtVramStats;

/* The freestanding arena leaves hard-code these layouts, so the public header pins them. */
#if defined(__STDC_VERSION__) && __STDC_VERSION__ >= 201112L
_Static_assert(sizeof(AtConfig) == 176u && offsetof(AtConfig, mode) == 8u && offsetof(AtConfig, rope_orig_max_pos) == 104u &&
               offsetof(AtConfig, lora_alpha) == 108u && offsetof(AtConfig, vram_budget_bytes) == 168u, "AtConfig ABI pin");
_Static_assert(sizeof(AtArenaPlan) == 1136u && offsetof(AtArenaPlan, n_decay_elems) == 8u && offsetof(AtArenaPlan, off_w_base) == 40u &&
               offsetof(AtArenaPlan, off_work) == 232u && offsetof(AtArenaPlan, layer_bufs) == 248u &&
               offsetof(AtArenaPlan, head_bufs) == 1016u && offsetof(AtArenaPlan, off_w_fp8) == 1064u &&
               offsetof(AtArenaPlan, total_slab_bytes) == 1128u, "AtArenaPlan ABI pin");
#endif

/* Core C-ABI v1 engine functions */
int32_t at_compute_plan(const AtConfig *cfg, AtArenaPlan *out_plan);
int32_t at_engine_create(const AtConfig *cfg, const AtArenaPlan *plan, AtEngine **out_eng);
int32_t at_engine_destroy(AtEngine *eng);
int32_t at_engine_sync(AtEngine *eng);
int32_t at_engine_get_vram_stats(const AtEngine *eng, AtVramStats *out_stats);
int32_t at_engine_get_last_metrics(const AtEngine *eng, AtStepMetrics *out_metrics);

int32_t at_engine_init_weights(AtEngine *eng, uint64_t seed);
int32_t at_engine_load_weights_f32(AtEngine *eng, const float *flat_params, size_t num_elems);
int32_t at_engine_dump_weights_f32(AtEngine *eng, float *flat_params, size_t num_elems);
int32_t at_engine_load_base_bf16(AtEngine *eng, const uint16_t *base_bf16, size_t num_elems);
int32_t at_engine_load_lora_f32(AtEngine *eng, const float *lora_params, size_t num_elems);
int32_t at_engine_dump_lora_f32(AtEngine *eng, float *lora_params, size_t num_elems);
int32_t at_engine_dump_grads_f32(AtEngine *eng, float *flat_grads, size_t num_elems);

int32_t at_engine_step_pretrain(
    AtEngine *eng,
    const int32_t *input_ids,
    const int32_t *targets,
    size_t num_tokens,
    float lr,
    int32_t sync_after,
    AtStepMetrics *out_metrics
);

int32_t at_engine_step_lora_sft(
    AtEngine *eng,
    const int32_t *input_ids,
    const int32_t *targets,
    size_t num_tokens,
    float lr,
    int32_t sync_after,
    AtStepMetrics *out_metrics
);

int32_t at_engine_step_grpo(
    AtEngine *eng,
    const int32_t *input_ids,
    const int32_t *targets,
    const float *lp_old,
    const float *advantages,
    size_t num_tokens,
    float lr,
    int32_t sync_after,
    AtStepMetrics *out_metrics
);

int32_t at_engine_step_fwd_bwd_only(
    AtEngine *eng,
    const int32_t *input_ids,
    const int32_t *targets,
    const float *lp_old,
    const float *advantages,
    size_t num_tokens,
    AtStepMetrics *out_metrics
);

int32_t at_engine_apply_optim_only(
    AtEngine *eng,
    float lr,
    AtStepMetrics *out_metrics
);

int32_t at_engine_discard_grads(AtEngine *eng);

/* Pure-Alien generation-checked, refcounted, token-bound lease FFI */
int64_t at_ffi_create_preset(
    int64_t preset_id,
    int64_t mode,
    int64_t B,
    int64_t T,
    int64_t K,
    int64_t lora_r,
    int64_t ckpt_mode,
    int64_t use_graph,
    int64_t det
);
int64_t at_ffi_create_preset_fp8(
    int64_t preset_id,
    int64_t mode,
    int64_t B,
    int64_t T,
    int64_t K,
    int64_t lora_r,
    int64_t ckpt_mode,
    int64_t use_graph,
    int64_t det,
    int64_t use_fp8
);
int64_t at_ffi_destroy(int64_t h);
int64_t at_ffi_window_acquire(int64_t h);
int64_t at_ffi_window_abort(int64_t h, int64_t lease_token);
void   *at_ffi_window_buf_ptr(int64_t h, int64_t lease_token, int64_t field_id);
int64_t at_ffi_window_buf_cap(int64_t h, int64_t field_id);
int64_t at_ffi_commit_window(
    int64_t h,
    int64_t lease_token,
    int64_t num_tokens,
    double lr,
    int64_t sync_after
);
int64_t at_ffi_sync(int64_t h);
double  at_ffi_last_metric(int64_t h, int64_t field_id);
int64_t at_ffi_vram_stat(int64_t h, int64_t field_id);
int64_t at_ffi_init_weights(int64_t h, int64_t seed);
int64_t at_ffi_step_synthetic(int64_t h, int64_t step_idx, double lr, int64_t sync_after);

#ifdef __cplusplus
}
#endif

#endif /* ALIEN_TRAIN_CUDA_H */
