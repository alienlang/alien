/* AMPK v1 package format: byte offsets, kinds, ids and limits (docs/ALIEN-ML-MOBILE-DESIGN.md, Section 4
 * and Appendix A). lib/ml_mobile/ampk_format.aln mirrors every value here; the two must never differ. */
#ifndef AMPK_FORMAT_H
#define AMPK_FORMAT_H

#include <stddef.h>
#include <stdint.h>

/* Prefix: the 128-byte header, 16 section descriptors of 32 bytes, and META's 512-byte fixed prefix. */
#define AMPK_MAGIC 0x4B504D41u /* "AMPK" read as a little-endian u32 */
#define AMPK_MAJOR 1u
#define AMPK_MINOR 0u
#define AMPK_HEADER_BYTES 128u
#define AMPK_SLOTS 16u
#define AMPK_SLOT_BYTES 32u
#define AMPK_TABLE_OFFSET 128u
#define AMPK_META_OFFSET 640u
#define AMPK_META_PREFIX_BYTES 512u
#define AMPK_PREFIX_BYTES 1152u

/* Header fields (Appendix A.1). */
#define AMPK_H_MAGIC 0u
#define AMPK_H_MAJOR 4u
#define AMPK_H_MINOR 6u
#define AMPK_H_HEADER_SIZE 8u
#define AMPK_H_SECTION_COUNT 12u
#define AMPK_H_FILE_SIZE 16u
#define AMPK_H_FLAGS 24u
#define AMPK_H_RESERVED0 28u
#define AMPK_H_PACKER 32u /* 24 bytes: non-NUL ASCII (1 to 127), then zero padding */
#define AMPK_H_PACKER_BYTES 24u
#define AMPK_H_HASH 56u /* XXH64 of the file with these 8 bytes read as zero */
#define AMPK_H_RESERVED1 64u /* through byte 127 */

/* Section descriptor fields (Appendix A.2). */
#define AMPK_S_KIND 0u
#define AMPK_S_FLAGS 4u
#define AMPK_S_OFFSET 8u
#define AMPK_S_SIZE 16u
#define AMPK_S_ALIGN 24u
#define AMPK_S_RESERVED 28u

enum {
    AMPK_SEC_META = 1,
    AMPK_SEC_TENSORS = 2,
    AMPK_SEC_WEIGHTS = 3,
    AMPK_SEC_PLAN = 4,
    AMPK_SEC_MEMPLAN = 5,
    AMPK_SEC_TOKENIZER = 6
};
#define AMPK_SEC_FLAG_OPTIONAL 1u
#define AMPK_ALIGN_MIN 6u
#define AMPK_ALIGN_MAX 16u

/* Limits (Section 4.1). */
#define AMPK_FILE_LIMIT ((uint64_t)1 << 40)
#define AMPK_FILE_LIMIT_WASM32 ((uint64_t)1 << 32)
#define AMPK_VALUE_LIMIT ((uint64_t)1 << 48)
#define AMPK_META_CAP (64u * 1024u)
#define AMPK_TOKENIZER_CAP (48u << 20)
#define AMPK_UNKNOWN_OPTIONAL_CAP (16u << 20)
#define AMPK_TENSOR_COUNT_MAX 16384u
#define AMPK_SPAN_COUNT_MAX 1024u
#define AMPK_PROGRAM_COUNT_MAX 8u
#define AMPK_OP_COUNT_MAX 65536u
#define AMPK_VIEW_COUNT_MAX 65536u
#define AMPK_BUFFER_COUNT_MAX 1024u
#define AMPK_ROLE_COUNT_MAX 32u
#define AMPK_STATIC_REGION_MAX ((uint64_t)4 << 30)
#define AMPK_SPAN_ALIGN (16u * 1024u)
#define AMPK_SPAN_SIZE_MAX ((uint64_t)1 << 30)
#define AMPK_ARRAY_ALIGN 64u
#define AMPK_DIM_MAX 0x7FFFFFFFu

/* Fixed-size records and their length equations (Appendix A.3 to A.6). */
#define AMPK_TENSORS_HEADER 16u
#define AMPK_TENSOR_ENTRY 64u
#define AMPK_SPAN_ENTRY 16u
#define AMPK_PLAN_HEADER 16u
#define AMPK_PROGRAM_ENTRY 16u
#define AMPK_VIEW_ENTRY 32u
#define AMPK_OP_ENTRY 64u
#define AMPK_MEMPLAN_HEADER 16u
#define AMPK_BUFFER_ENTRY 32u
#define AMPK_ROLE_ENTRY 8u

/* META fixed prefix fields (Appendix A.7, in its listing order; offsets within META). */
#define AMPK_M_MODEL_KIND 0u
#define AMPK_M_ARCH 4u
#define AMPK_M_STATIC_REGION 8u /* u64 */
#define AMPK_M_BUFFER_COUNT 16u
#define AMPK_M_ROLE_COUNT 20u
#define AMPK_M_PROGRAM_COUNT 24u
#define AMPK_M_OP_COUNT 28u
#define AMPK_M_VIEW_COUNT 32u
#define AMPK_M_LAYERS 36u
#define AMPK_M_ENCODER_LAYERS 40u
#define AMPK_M_EMBED 44u
#define AMPK_M_FFN 48u
#define AMPK_M_HEADS 52u
#define AMPK_M_KV_HEADS 56u
#define AMPK_M_HEAD_DIM 60u
#define AMPK_M_VOCAB 64u
#define AMPK_M_T_MAX 68u
#define AMPK_M_P 72u
#define AMPK_M_KV_FORMAT 76u
#define AMPK_M_ROPE_MODE 80u
#define AMPK_M_ROPE_BASE 84u /* f32 */
#define AMPK_M_T_SRC 88u
#define AMPK_M_AUDIO_WINDOW 92u
#define AMPK_M_IMAGE_SIZE 96u
#define AMPK_M_EMBEDDING_OUT 100u
#define AMPK_M_VAD_STFT 104u
#define AMPK_M_VAD_CONV_CHANNELS 108u /* u32[4] */
#define AMPK_M_VAD_KERNEL_WIDTHS 124u /* u32[4] */
#define AMPK_M_VAD_LSTM_HIDDEN 140u
#define AMPK_M_VAD_STATE 144u
#define AMPK_M_MEL_BINS 148u
#define AMPK_M_FFT_BINS 152u
#define AMPK_M_PATCH_SIZE 156u
#define AMPK_M_INPUT_CHANNELS 160u
#define AMPK_M_MERGES 164u
#define AMPK_M_SPECIAL_BYTES 168u
#define AMPK_M_MAX_THREADS 172u
#define AMPK_M_NORM_EPS 176u /* f32 */
#define AMPK_M_RESERVED 180u /* through byte 511, zero */

enum { AMPK_KIND_TEXT = 1, AMPK_KIND_WHISPER = 2, AMPK_KIND_VAD = 3, AMPK_KIND_VISION = 4 };
enum {
    AMPK_ARCH_LLAMA = 1,
    AMPK_ARCH_QWEN2 = 2,
    AMPK_ARCH_QWEN3 = 3,
    AMPK_ARCH_SMOLLM2 = 4,
    AMPK_ARCH_WHISPER = 5,
    AMPK_ARCH_SILERO = 6,
    AMPK_ARCH_SIGLIP = 7,
    AMPK_ARCH_CLIP = 8
};
enum { AMPK_ROPE_NORMAL = 1, AMPK_ROPE_NEOX = 2 };

/* Data types are GGUF type ids; layouts as in Appendix A.4. */
enum { AMPK_DT_F32 = 0, AMPK_DT_F16 = 1, AMPK_DT_Q4_0 = 2, AMPK_DT_Q8_0 = 8, AMPK_DT_Q4_K = 12, AMPK_DT_Q6_K = 14 };
enum { AMPK_LAYOUT_GGUF = 0, AMPK_LAYOUT_I4 = 1, AMPK_LAYOUT_I8 = 2, AMPK_LAYOUT_SPLIT = 3 };

/* The validation checks, numbered so that the C validator and the Alien checker report the same rule for a
 * rejected package (tests compare them). 0 means accepted. */
enum {
    AMPK_CHK_OK = 0,
    /* Header. */
    AMPK_CHK_MAGIC = 1,
    AMPK_CHK_VERSION = 2,
    AMPK_CHK_HEADER_SIZE = 3,
    AMPK_CHK_SECTION_COUNT = 4,
    AMPK_CHK_FILE_SIZE = 5,
    AMPK_CHK_FILE_LIMIT = 6,
    AMPK_CHK_HEADER_FLAGS = 7,
    AMPK_CHK_PACKER_ID = 8,
    AMPK_CHK_HEADER_RESERVED = 9,
    /* Section table and placement. */
    AMPK_CHK_SLOT_UNUSED = 20,
    AMPK_CHK_SLOT_RESERVED = 21,
    AMPK_CHK_SLOT_FLAGS = 22,
    AMPK_CHK_SLOT_ALIGN = 23,
    AMPK_CHK_KIND_UNKNOWN = 24,
    AMPK_CHK_KIND_DUPLICATE = 25,
    AMPK_CHK_KIND_MISSING = 26,
    AMPK_CHK_META_FIRST = 27,
    AMPK_CHK_PLACEMENT = 28,
    AMPK_CHK_WEIGHTS_LAST = 29,
    AMPK_CHK_SPAN = 30,
    AMPK_CHK_FILE_END = 31,
    AMPK_CHK_UNKNOWN_OPTIONAL_CAP = 32,
    AMPK_CHK_SECTION_CAP = 33,
    AMPK_CHK_PLAN_LENGTH = 34,
    AMPK_CHK_MEMPLAN_LENGTH = 35,
    AMPK_CHK_WEIGHTS_SIZE = 36,
    /* META prefix. */
    AMPK_CHK_META_KIND = 40,
    AMPK_CHK_META_ARCH = 41,
    AMPK_CHK_META_COUNTS = 42,
    AMPK_CHK_META_FIELD = 43,
    AMPK_CHK_META_UNUSED = 44,
    AMPK_CHK_META_RESERVED = 45,
    /* TENSORS. */
    AMPK_CHK_TENSORS_LENGTH = 60,
    AMPK_CHK_TENSOR_ID = 61,
    AMPK_CHK_TENSOR_TYPE = 62,
    AMPK_CHK_TENSOR_DIMS = 63,
    AMPK_CHK_TENSOR_SIZE = 64,
    AMPK_CHK_TENSOR_ALIGN = 65,
    AMPK_CHK_TENSOR_SPAN = 66,
    AMPK_CHK_SPAN_TABLE = 67,
    AMPK_CHK_TENSOR_RESERVED = 68,
    AMPK_CHK_TENSOR_OVERLAP = 69
};

/* Little-endian loads of a byte span (unaligned-safe). */
static inline uint16_t ampk_le16(const uint8_t *p) {
    return (uint16_t)(p[0] | (p[1] << 8));
}

static inline uint32_t ampk_le32(const uint8_t *p) {
    return (uint32_t)p[0] | ((uint32_t)p[1] << 8) | ((uint32_t)p[2] << 16) | ((uint32_t)p[3] << 24);
}

static inline uint64_t ampk_le64(const uint8_t *p) {
    return (uint64_t)ampk_le32(p) | ((uint64_t)ampk_le32(p + 4) << 32);
}

#endif /* AMPK_FORMAT_H */
