/* AMPK v1 wire constants and readers still used by the native runtime. */
#ifndef AMPK_FORMAT_H
#define AMPK_FORMAT_H
#include <stddef.h>
#include <stdint.h>
#define AMPK_SLOTS 16u
#define AMPK_SLOT_BYTES 32u
#define AMPK_TABLE_OFFSET 128u
#define AMPK_META_OFFSET 640u
#define AMPK_META_PREFIX_BYTES 512u
#define AMPK_PREFIX_BYTES 1152u
#define AMPK_H_SECTION_COUNT 12u
#define AMPK_S_KIND 0u
#define AMPK_S_FLAGS 4u
#define AMPK_S_OFFSET 8u
#define AMPK_S_SIZE 16u
#define AMPK_S_ALIGN 24u
enum { AMPK_SEC_META = 1, AMPK_SEC_TENSORS = 2, AMPK_SEC_WEIGHTS = 3, AMPK_SEC_PLAN = 4, AMPK_SEC_MEMPLAN = 5, AMPK_SEC_TOKENIZER = 6 };
#define AMPK_FILE_LIMIT ((uint64_t)1 << 40)
#define AMPK_FILE_LIMIT_WASM32 ((uint64_t)1 << 32)
#define AMPK_VALUE_LIMIT ((uint64_t)1 << 48)
#define AMPK_OP_COUNT_MAX 65536u
#define AMPK_VIEW_COUNT_MAX 65536u
#define AMPK_BUFFER_COUNT_MAX 1024u
#define AMPK_STATIC_REGION_MAX ((uint64_t)4 << 30)
#define AMPK_TENSORS_HEADER 16u
#define AMPK_TENSOR_ENTRY 64u
#define AMPK_SPAN_ENTRY 16u
#define AMPK_PLAN_HEADER 16u
#define AMPK_PROGRAM_ENTRY 16u
#define AMPK_VIEW_ENTRY 32u
#define AMPK_OP_ENTRY 64u
#define AMPK_MEMPLAN_HEADER 16u
#define AMPK_BUFFER_ENTRY 32u
#define AMPK_M_MODEL_KIND 0u
#define AMPK_M_ARCH 4u
#define AMPK_M_STATIC_REGION 8u
#define AMPK_M_BUFFER_COUNT 16u
#define AMPK_M_VIEW_COUNT 32u
#define AMPK_M_LAYERS 36u
#define AMPK_M_EMBED 44u
#define AMPK_M_HEADS 52u
#define AMPK_M_KV_HEADS 56u
#define AMPK_M_HEAD_DIM 60u
#define AMPK_M_VOCAB 64u
#define AMPK_M_T_MAX 68u
#define AMPK_M_P 72u
#define AMPK_M_KV_FORMAT 76u
#define AMPK_M_ROPE_MODE 80u
#define AMPK_M_T_SRC 88u
#define AMPK_M_AUDIO_WINDOW 92u
#define AMPK_M_IMAGE_SIZE 96u
#define AMPK_M_EMBEDDING_OUT 100u
#define AMPK_M_MEL_BINS 148u
#define AMPK_M_FFT_BINS 152u
#define AMPK_M_PATCH_SIZE 156u
#define AMPK_M_MERGES 164u
#define AMPK_M_SPECIAL_BYTES 168u
#define AMPK_M_MAX_THREADS 172u
enum { AMPK_KIND_TEXT = 1, AMPK_KIND_WHISPER = 2, AMPK_KIND_VAD = 3, AMPK_KIND_VISION = 4 };
enum { AMPK_ARCH_LLAMA = 1, AMPK_ARCH_CLIP = 8 };
enum { AMPK_ROPE_NORMAL = 1, AMPK_ROPE_NEOX = 2 };
enum { AMPK_DT_F32 = 0, AMPK_DT_F16 = 1, AMPK_DT_Q4_0 = 2, AMPK_DT_Q8_0 = 8, AMPK_DT_Q4_K = 12, AMPK_DT_Q6_K = 14 };
enum { AMPK_LAYOUT_GGUF = 0, AMPK_LAYOUT_I4 = 1, AMPK_LAYOUT_I8 = 2, AMPK_LAYOUT_SPLIT = 3 };
enum { AMPK_CHK_OK = 0, AMPK_CHK_TENSORS_LENGTH = 60 };
static inline uint16_t ampk_le16(const uint8_t *p) { return (uint16_t)(p[0] | (p[1] << 8)); }
static inline uint32_t ampk_le32(const uint8_t *p) { return (uint32_t)p[0] | ((uint32_t)p[1] << 8) | ((uint32_t)p[2] << 16) | ((uint32_t)p[3] << 24); }
static inline uint64_t ampk_le64(const uint8_t *p) { return (uint64_t)ampk_le32(p) | ((uint64_t)ampk_le32(p + 4) << 32); }
#endif /* AMPK_FORMAT_H */
