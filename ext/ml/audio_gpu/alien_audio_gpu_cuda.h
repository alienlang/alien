/*
 * alien_audio_gpu_cuda.h -- Public Pure-C11 ABI for AlienAudio-GPU (Whisper-large-v3)
 *
 * Strictly Pure-C11 (no C++ or CUDA headers). Every ABI struct uses explicit
 * fixed-width fields, natural 8-byte alignment, zero implicit padding, and
 * pointer-only parameter passing for scalar c-ptr Alien FFI compatibility.
 * Note: operational CUDA entry points call cudaGetLastError() after pushing
 * the engine's primary context to clear any stale caller-thread runtime error
 * before launching engine kernels.
 */
#ifndef ALIEN_AUDIO_GPU_CUDA_H
#define ALIEN_AUDIO_GPU_CUDA_H

#include <stddef.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

#define AG_ABI_VERSION 1u

/* Whisper-large-v3 fixed architecture constants */
#define AG_WHISPER_N_MELS 128u
#define AG_WHISPER_MAX_MEL_FRAMES 3000u
#define AG_WHISPER_MAX_SOURCE_POS 1500u
#define AG_WHISPER_MAX_TARGET_POS 448u
#define AG_WHISPER_D_MODEL 1280u
#define AG_WHISPER_N_HEADS 20u
#define AG_WHISPER_HEAD_DIM 64u
#define AG_WHISPER_FFN_DIM 5120u
#define AG_WHISPER_ENC_LAYERS 32u
#define AG_WHISPER_DEC_LAYERS 32u
#define AG_WHISPER_VOCAB_SIZE 51866u
#define AG_WHISPER_VOCAB_PAD 51968u
#define AG_WHISPER_SAMPLE_RATE 16000u
#define AG_WHISPER_N_FFT 400u
#define AG_WHISPER_HOP_LEN 160u
#define AG_WHISPER_CHUNK_SAMPLES 480000u
#define AG_WHISPER_REFLECT_HALO 200u
#define AG_WHISPER_MIN_LONGFORM_SAMPLES 201u
#define AG_WHISPER_NUM_SUPPRESS_TOKENS 88u

/* Special token IDs */
#define AG_TOK_EOT 50257
#define AG_TOK_SOT 50258
#define AG_TOK_BLANK 220
#define AG_TOK_NO_SPEECH 50363
#define AG_TOK_NO_TIMESTAMPS 50364
#define AG_TOK_TIMESTAMP_BEGIN 50365
#define AG_TOK_TIMESTAMP_END 51865

/* Error codes (Class 1a / 1b / 2 / 3) */
typedef enum AgStatus {
  AG_OK = 0,
  /* Class 1a: validation / pre-enqueue / non-poisoning */
  AG_ERR_INVALID_ARG = -1,
  AG_ERR_ABI_MISMATCH = -2,
  AG_ERR_BOUNDS = -3,
  AG_ERR_UNSUPPORTED = -4,
  AG_ERR_BUSY = -5,
  AG_ERR_NOT_LOADED = -6,
  AG_ERR_IO = -7,
  AG_ERR_SAFETENSORS = -8,
  AG_ERR_DIGEST_MISMATCH = -9,
  AG_ERR_QUARANTINE_EXHAUSTED = -10,
  AG_ERR_ARCH_UNSUPPORTED = -11,
  AG_ERR_PLAN_MISMATCH = -12,
  /* Class 1b: per-item nonfinite fault (engine remains healthy) */
  AG_ERR_NONFINITE = -50,
  /* Class 2: non-sticky CUDA failure (engine poisoned) */
  AG_ERR_CUDA = -90,
  AG_ERR_POISONED = -100,
  /* Class 3: device/process sticky CUDA fault (fail-closed) */
  AG_ERR_CONTEXT_LOST = -200
} AgStatus;

typedef enum AgErrorClass {
  AG_ERRCLASS_NONE = 0,
  AG_ERRCLASS_1A_CALLER = 1,
  AG_ERRCLASS_1B_NONFINITE = 2,
  AG_ERRCLASS_2_ENGINE_POISONED = 3,
  AG_ERRCLASS_3_CONTEXT_LOST = 4
} AgErrorClass;

typedef enum AgDmaDisposition {
  AG_DMA_NONE = 0,
  AG_DMA_IN_FLIGHT = 1,
  AG_DMA_DRAINED = 2,
  AG_DMA_UNPROVEN_QUARANTINE = 3
} AgDmaDisposition;

typedef enum AgRowStatus {
  AG_ROW_OK = 0,
  AG_ROW_FAULT_NONFINITE = 1,
  AG_ROW_ERR_INTERNAL = 2
} AgRowStatus;

/* AgConfig.option_flags */
#define AG_OPT_FP8_LINEAR (1u << 0)
#define AG_OPT_STRICT_FP16 (1u << 1)
#define AG_OPT_LEGAL_MASK (AG_OPT_FP8_LINEAR | AG_OPT_STRICT_FP16)

/* AgModelLoadReq.load_flags */
#define AG_LOAD_REQUIRE_VERIFIED_MANIFEST (1u << 0)
#define AG_LOAD_CUSTOM_PINNED (1u << 1)
#define AG_LOAD_LEGAL_MASK (AG_LOAD_REQUIRE_VERIFIED_MANIFEST | AG_LOAD_CUSTOM_PINNED)

/* AgTranscribeReq.decode_flags */
#define AG_DEC_TIMESTAMPS (1u << 0)
#define AG_DEC_SUPPRESS_BLANK (1u << 1)
#define AG_DEC_FIXED_STEPS_BENCH (1u << 2)
#define AG_REQ_LONGFORM_WINDOW (1u << 3)
#define AG_DEC_LEGAL_MASK                                                      \
  (AG_DEC_TIMESTAMPS | AG_DEC_SUPPRESS_BLANK | AG_DEC_FIXED_STEPS_BENCH |      \
   AG_REQ_LONGFORM_WINDOW)

/* AgTranscribeReq.early_stopping_mode */
#define AG_EARLY_STOP_FALSE 0u
#define AG_EARLY_STOP_TRUE 1u
#define AG_EARLY_STOP_NEVER 2u

/* AgTranscribeOut.out_flags */
#define AG_OUT_C_WEIGHTS_AND_SUPPRESS_VERIFIED (1u << 0)
#define AG_OUT_USED_FP8_LINEAR (1u << 1)

/* Opaque engine handle */
typedef struct AgEngine AgEngine;

typedef struct AgBufSpan {
  void* ptr;
  uint64_t bytes;
} AgBufSpan;

typedef struct AudioArenaPlan {
  uint64_t abi_version;
  uint64_t flags;
  uint64_t max_batch;
  uint64_t max_beams;
  uint64_t max_prompt_tokens;
  uint64_t max_new_tokens;
  uint64_t weights_off;
  uint64_t weights_bytes;
  uint64_t weights_fp8_off;
  uint64_t weights_fp8_bytes;
  uint64_t persist_off;
  uint64_t persist_bytes;
  uint64_t kv_cross_off;
  uint64_t kv_cross_bytes;
  uint64_t kv_self_off;
  uint64_t kv_self_bytes;
  uint64_t work_off;
  uint64_t work_bytes;
  uint64_t work_h0_off;
  uint64_t work_h0_bytes;
  uint64_t work_h1_off;
  uint64_t work_h1_bytes;
  uint64_t cublas_ws_off;
  uint64_t cublas_ws_bytes;
  uint64_t total_slab_bytes;
  uint64_t host_stage_bytes;
  uint64_t reserved0;
  uint64_t reserved1;
  uint64_t plan_sha256[4];
} AudioArenaPlan;

typedef struct AgConfig {
  uint32_t abi_version;
  uint32_t device_id;
  uint32_t max_batch;
  uint32_t max_beams;
  uint32_t max_prompt_tokens;
  uint32_t max_new_tokens;
  uint32_t max_mel_frames;
  uint32_t max_source_pos;
  uint32_t max_target_pos;
  uint32_t vocab_size;
  uint32_t option_flags;
  uint32_t burst_k;
  uint64_t max_device_quarantine_bytes;
  uint64_t reserved0;
} AgConfig;

typedef struct AgModelLoadReq {
  uint32_t abi_version;
  uint32_t load_flags;
  AgBufSpan safetensors_path_utf8;
  AgBufSpan suppress_token_ids_i32;
  uint8_t expected_model_sha256[32];
  uint32_t reserved0;
  uint32_t reserved1;
} AgModelLoadReq;

typedef struct AgMelPassReq {
  uint32_t abi_version;
  uint32_t flags;
  AgBufSpan pcm_f32;
  uint64_t total_samples;
  uint64_t chunk_sample_origin;
  uint32_t chunk_samples;
  uint32_t left_halo_samples;
  uint32_t right_halo_samples;
  float running_m_max_in;
  uint64_t reserved0;
} AgMelPassReq;

typedef struct AgTranscribeReq {
  uint32_t abi_version;
  uint32_t batch_size;
  AgBufSpan pcm_f32;
  AgBufSpan pcm_sample_lens_u32;
  AgBufSpan prompt_tokens_i32;
  uint32_t prompt_len;
  uint32_t max_new_tokens;
  uint32_t beam_size;
  uint32_t decode_flags;
  uint32_t early_stopping_mode;
  uint32_t max_initial_timestamp_index;
  float length_penalty;
  float m_global;
  uint64_t total_samples;
  uint64_t seek_frame;
  uint32_t chunk_samples;
  uint32_t left_halo_samples;
  uint32_t right_halo_samples;
  uint32_t reserved0;
} AgTranscribeReq;

#ifdef AG_ENABLE_BENCH_HOOKS
typedef struct AgFeatureBenchReq {
  uint32_t abi_version;
  uint32_t batch_size;
  AgBufSpan features_f16;
  AgBufSpan prompt_tokens_i32;
  uint32_t prompt_len;
  uint32_t max_new_tokens;
  uint32_t beam_size;
  uint32_t decode_flags;
  uint32_t early_stopping_mode;
  uint32_t max_initial_timestamp_index;
  float length_penalty;
  uint32_t reserved0;
  uint64_t reserved1;
} AgFeatureBenchReq;
#endif

typedef struct AgTranscribeOut {
  uint32_t abi_version;
  uint32_t out_flags;
  AgBufSpan token_ids_i32;
  AgBufSpan token_lens_u32;
  AgBufSpan row_status_i32;
  AgBufSpan seq_scores_f32;
  uint64_t model_gen_used;
} AgTranscribeOut;

typedef struct AgError {
  uint32_t abi_version;
  int32_t code;
  uint32_t error_class;
  uint32_t dma_disposition;
  uint32_t caller_ctx_restored;
  int32_t cuda_error;
  uint64_t detail_u64;
  char message[128];
} AgError;

#if defined(__STDC_VERSION__) && __STDC_VERSION__ >= 201112L
_Static_assert(sizeof(AgBufSpan) == 16, "AgBufSpan size");
_Static_assert(_Alignof(AgBufSpan) == 8, "AgBufSpan align");
_Static_assert(sizeof(AudioArenaPlan) == 256, "AudioArenaPlan size");
_Static_assert(_Alignof(AudioArenaPlan) == 8, "AudioArenaPlan align");
_Static_assert(offsetof(AudioArenaPlan, plan_sha256) == 224, "plan_sha256 off");
_Static_assert(sizeof(AgConfig) == 64, "AgConfig size");
_Static_assert(_Alignof(AgConfig) == 8, "AgConfig align");
_Static_assert(offsetof(AgConfig, burst_k) == 44, "burst_k off");
_Static_assert(offsetof(AgConfig, max_device_quarantine_bytes) == 48, "quar off");
_Static_assert(sizeof(AgModelLoadReq) == 80, "AgModelLoadReq size");
_Static_assert(_Alignof(AgModelLoadReq) == 8, "AgModelLoadReq align");
_Static_assert(offsetof(AgModelLoadReq, expected_model_sha256) == 40, "sha off");
_Static_assert(sizeof(AgMelPassReq) == 64, "AgMelPassReq size");
_Static_assert(_Alignof(AgMelPassReq) == 8, "AgMelPassReq align");
_Static_assert(offsetof(AgMelPassReq, running_m_max_in) == 52, "m_max off");
_Static_assert(sizeof(AgTranscribeReq) == 120, "AgTranscribeReq size");
_Static_assert(_Alignof(AgTranscribeReq) == 8, "AgTranscribeReq align");
_Static_assert(offsetof(AgTranscribeReq, m_global) == 84, "m_global off");
_Static_assert(offsetof(AgTranscribeReq, total_samples) == 88, "total_samples off");
_Static_assert(sizeof(AgTranscribeOut) == 80, "AgTranscribeOut size");
_Static_assert(_Alignof(AgTranscribeOut) == 8, "AgTranscribeOut align");
_Static_assert(offsetof(AgTranscribeOut, model_gen_used) == 72, "model_gen off");
_Static_assert(sizeof(AgError) == 160, "AgError size");
_Static_assert(_Alignof(AgError) == 8, "AgError align");
_Static_assert(offsetof(AgError, message) == 32, "message off");
#ifdef AG_ENABLE_BENCH_HOOKS
_Static_assert(sizeof(AgFeatureBenchReq) == 80, "AgFeatureBenchReq size");
_Static_assert(_Alignof(AgFeatureBenchReq) == 8, "AgFeatureBenchReq align");
#endif
#endif

/* Public C11 entry points (pointer-only, zero by-value structs) */
int32_t ag_plan_compute(const AgConfig* cfg, AudioArenaPlan* out_plan,
                        AgError* out_err);

int32_t ag_engine_create(const AgConfig* cfg,
                         const AudioArenaPlan* expected_plan,
                         AgEngine** out_eng, AgError* out_err);

int32_t ag_engine_destroy(AgEngine* eng, AgError* out_err);

int32_t ag_engine_load_model(AgEngine* eng, const AgModelLoadReq* req,
                             AgError* out_err);

int32_t ag_engine_mel_global_max(AgEngine* eng, const AgMelPassReq* req,
                                 float* out_m_global, AgError* out_err);

int32_t ag_engine_transcribe(AgEngine* eng, const AgTranscribeReq* req,
                             AgTranscribeOut* out, AgError* out_err);

#ifdef AG_ENABLE_BENCH_HOOKS
int32_t ag_engine_transcribe_features_bench(AgEngine* eng,
                                            const AgFeatureBenchReq* req,
                                            AgTranscribeOut* out,
                                            AgError* out_err);
#endif

#ifdef AG_ENABLE_TEST_HOOKS
void ag_test_trigger_alloc_hooks(void);
#endif

#ifdef __cplusplus
}
#endif

#endif /* ALIEN_AUDIO_GPU_CUDA_H */
