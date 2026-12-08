/* AMPK PLAN and MEMPLAN: byte layouts and structural validation (docs/ALIEN-ML-MOBILE-DESIGN.md, Sections 6.1
 * to 6.3 and Appendix A.5 and A.6). lib/ml_mobile/ampk_format.aln writes these layouts and
 * lib/ml_mobile/ampk_plan_check.aln mirrors the validation rule for rule and in the same order. */
#ifndef AMPK_PLAN_H
#define AMPK_PLAN_H

#include "ampk_validate.h"

/* PLAN header (16 bytes) and records (Appendix A.5). */
#define AMPK_P_PROGRAMS 0u
#define AMPK_P_OPS 4u
#define AMPK_P_VIEWS 8u
#define AMPK_P_RESERVED 12u

/* Program descriptor (16 bytes). */
#define AMPK_PG_KIND 0u
#define AMPK_PG_FIRST 4u
#define AMPK_PG_COUNT 8u
#define AMPK_PG_RESERVED 12u
enum { AMPK_PROG_STEP = 1, AMPK_PROG_AUDIO_ENCODE = 2, AMPK_PROG_VAD_STEP = 3, AMPK_PROG_IMAGE_ENCODE = 4 };

/* View record (32 bytes): target (bit 31 set: tensor id; clear: buffer id), row mode, u64 byte offset, row
 * stride, row bytes, constant row count, reserved. */
#define AMPK_V_TARGET 0u
#define AMPK_V_MODE 4u
#define AMPK_V_OFFSET 8u
#define AMPK_V_STRIDE 16u
#define AMPK_V_ROW_BYTES 20u
#define AMPK_V_ROWS 24u
#define AMPK_V_RESERVED 28u
#define AMPK_VIEW_TENSOR 0x80000000u
enum { AMPK_ROWS_CONST = 0, AMPK_ROWS_N = 1, AMPK_ROWS_ONE = 2 };

/* Op record (64 bytes): u16 opcode, u16 flags, u8 operand count, u8 and u16 reserved, six u32 view ids, six u32
 * integer immediates and two f32 immediates. */
#define AMPK_O_OPCODE 0u
#define AMPK_O_FLAGS 2u
#define AMPK_O_OPERANDS 4u
#define AMPK_O_RESERVED8 5u
#define AMPK_O_RESERVED16 6u
#define AMPK_O_VIEWS 8u
#define AMPK_O_INTS 32u
#define AMPK_O_F32 56u
#define AMPK_OP_SLOTS 6u

/* Opcodes (Section 6.1), numbered in the order the design lists them. */
enum {
    AMPK_OP_EMBED = 1,
    AMPK_OP_RMSNORM = 2,
    AMPK_OP_LAYERNORM = 3,
    AMPK_OP_HEAD_RMSNORM = 4,
    AMPK_OP_QUANT_A8 = 5,
    AMPK_OP_MATMUL = 6,
    AMPK_OP_ADD = 7,
    AMPK_OP_MUL = 8,
    AMPK_OP_SILU = 9,
    AMPK_OP_SWIGLU = 10,
    AMPK_OP_GELU = 11,
    AMPK_OP_RELU = 12,
    AMPK_OP_SIGMOID = 13,
    AMPK_OP_COPY = 14,
    AMPK_OP_CONCAT = 15,
    AMPK_OP_REFLECT_PAD = 16,
    AMPK_OP_POS_EMBED = 17,
    AMPK_OP_ROPE = 18,
    AMPK_OP_KV_WRITE = 19,
    AMPK_OP_ATTN = 20,
    AMPK_OP_LOGITS = 21,
    AMPK_OP_LOGIT_RULES = 22,
    AMPK_OP_STFT_POWER = 23,
    AMPK_OP_MEL_LOG = 24,
    AMPK_OP_CONV1D = 25,
    AMPK_OP_MAGNITUDE = 26,
    AMPK_OP_CROSS_KV = 27,
    AMPK_OP_CROSS_ATTN = 28,
    AMPK_OP_LSTM = 29,
    AMPK_OP_IMAGE_NORM = 30,
    AMPK_OP_PATCH_EMBED = 31,
    AMPK_OP_CLS_PREPEND = 32,
    AMPK_OP_POOL = 33,
    AMPK_OP_L2_NORM = 34
};
#define AMPK_OP_MAX 34u

/* MEMPLAN header (16 bytes) and records (Appendix A.6). */
#define AMPK_MP_REGION 0u
#define AMPK_MP_BUFFERS 8u
#define AMPK_MP_ROLES 10u
#define AMPK_MP_RESERVED 12u

/* Buffer entry (32 bytes): id, flags (bit 0 persistent), u64 offset in the static region, u64 size, alignment
 * exponent (6..14), reserved. */
#define AMPK_B_ID 0u
#define AMPK_B_FLAGS 4u
#define AMPK_B_OFFSET 8u
#define AMPK_B_SIZE 16u
#define AMPK_B_ALIGN 24u
#define AMPK_B_RESERVED 28u
#define AMPK_BUF_PERSISTENT 1u
#define AMPK_BUF_ALIGN_MIN 6u
#define AMPK_BUF_ALIGN_MAX 14u

/* Role entry (8 bytes): u16 role, u16 reserved, u32 buffer id. */
#define AMPK_R_ROLE 0u
#define AMPK_R_RESERVED 2u
#define AMPK_R_BUFFER 4u
enum {
    AMPK_ROLE_TOKENS_IN = 1,
    AMPK_ROLE_PCM_IN = 2,
    AMPK_ROLE_RGB_IN = 3,
    AMPK_ROLE_LOGITS_OUT = 4,
    AMPK_ROLE_EMBEDDING_OUT = 5,
    AMPK_ROLE_VAD_PROB_OUT = 6,
    AMPK_ROLE_TOKEN_HISTORY = 7,
    AMPK_ROLE_ENCODER_KV = 8,
    AMPK_ROLE_VAD_STATE = 9,
    AMPK_ROLE_VAD_STAGE = 10,
    AMPK_ROLE_SAMPLER_SCRATCH = 11,
    AMPK_ROLE_TOKENIZER_SCRATCH = 12,
    AMPK_ROLE_LOGIT_MASK = 13
};
#define AMPK_ROLE_MAX 13u

/* TOKENIZER_SCRATCH: the tokenizer's working arrays for the 65,536-byte input cap (Section 7.2): a 16-byte piece
 * record and an 8-byte merge-queue entry per input byte. */
#define AMPK_TOKENIZER_INPUT_CAP 65536u
#define AMPK_TOKENIZER_SCRATCH_PER_BYTE 24u
#define AMPK_TOKENIZER_SCRATCH_BYTES (AMPK_TOKENIZER_SCRATCH_PER_BYTE * AMPK_TOKENIZER_INPUT_CAP)

/* Validation rules of the PLAN and MEMPLAN sections, in the order they are checked (where: a field offset, a
 * record index, a role or a program kind). */
enum ampk_plan_check {
    AMPK_CHK_PLAN_HEADER = 80,
    AMPK_CHK_PROGRAM = 81,
    AMPK_CHK_PROGRAM_COVER = 82,
    AMPK_CHK_PROGRAM_SET = 83,
    AMPK_CHK_VIEW = 84,
    AMPK_CHK_VIEW_TARGET = 85,
    AMPK_CHK_VIEW_ROWS = 86,
    AMPK_CHK_VIEW_BYTES = 87,
    AMPK_CHK_OP_RECORD = 88,
    AMPK_CHK_MEMPLAN_HEADER = 100,
    AMPK_CHK_BUFFER_ID = 101,
    AMPK_CHK_BUFFER_FLAGS = 102,
    AMPK_CHK_BUFFER_ALIGN = 103,
    AMPK_CHK_BUFFER_PLACE = 104,
    AMPK_CHK_ROLE_ENTRY = 105,
    AMPK_CHK_ROLE_DUPLICATE = 106,
    AMPK_CHK_ROLE_SHARED = 107,
    AMPK_CHK_ROLE_PERSISTENT = 108,
    AMPK_CHK_ROLE_SIZE = 109,
    AMPK_CHK_ROLE_SET = 110
};

/* Validate the PLAN and MEMPLAN sections (their slab copies) of a package whose prefix (pi) and TENSORS section
 * (tensors, tensors_len) were accepted: the PLAN header against META's counts and the exact length; program
 * descriptors whose op ranges are disjoint and cover every op (in any descriptor order) with the program set of the
 * model kind; view records (target, row mode and count, row mode n only with a STEP program, tensor views in
 * constant mode with the layout geometry of Section 6.2, buffer view offsets below 2^48); op record framing; the
 * MEMPLAN header against META; buffer entries inside the static region (predicate 1); and the role table:
 * entries, distinct roles on distinct buffers, persistence exactly for role buffers, the exact role sizes over
 * META and the exact role set (predicate 2). Operand signatures, footprints, views inside their buffers, liveness,
 * initialization, aliasing (including of persistent buffers) and the dataflow rules (predicates 3 to 7) are the
 * next stage's. Returns AMPK_OK, AMPK_ERR_FORMAT with diag set, or AMPK_ERR_ARG when pi lacks a TENSORS, PLAN or
 * MEMPLAN section or the TENSORS bytes are not that section's (wrong length or tables). */
int ampk_validate_plan(const uint8_t *plan, uint64_t plan_len, const uint8_t *memplan, uint64_t memplan_len,
                       const uint8_t *tensors, uint64_t tensors_len, const ampk_prefix_info *pi, ampk_diag *diag);

#endif /* AMPK_PLAN_H */
