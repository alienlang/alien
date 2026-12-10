/* AMPK PLAN and MEMPLAN: byte layouts and full validation (docs/ALIEN-ML-MOBILE-DESIGN.md, Sections 6.1 to 6.3,
 * Section 7.3 step 6, and Appendix A.5, A.6 and A.9). lib/ml_mobile/ampk_format.aln writes these layouts and
 * lib/ml_mobile/ampk_plan_check.aln + lib/ml_mobile/ampk_plan_ops_check.aln mirror the validation rule for rule
 * and in the same order. */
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

/* Op flags (u16 flags field). Undefined bits for an opcode must be zero. */
#define AMPK_OPF_QUANT_A8_32 1u
#define AMPK_OPF_QUANT_A8_256 2u
#define AMPK_OPF_BIAS 4u
#define AMPK_OPF_FUSED_ROPE 8u
/* CONV1D: one zero frame of padding on each side (whisper.cpp ggml_conv_1d_ph), so
 * out_len = (in_len + 2 - k_w) / stride + 1 and taps outside [0, in_len) read 0. */
#define AMPK_OPF_CONV_PAD1 16u
/* REFLECT_PAD: the right pad is zero-filled instead of reflected (whisper.cpp log_mel_spectrogram). */
#define AMPK_OPF_PAD_ZERO_R 16u

/* Derived activation and role representations (Section 6.2, Appendix A.9). */
enum {
    AMPK_REP_NONE = 0,
    AMPK_REP_F32 = 1,
    AMPK_REP_F16 = 2,
    AMPK_REP_I32 = 3,
    AMPK_REP_U8 = 4,
    AMPK_REP_A8_32 = 5,
    AMPK_REP_A8_256 = 6
};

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

/* TOKENIZER_SCRATCH: working arrays for the 65,536-byte input cap (Section 7.2): 16-byte piece record and
 * 8-byte merge-queue entry per input byte. */
#define AMPK_TOKENIZER_INPUT_CAP 65536u
#define AMPK_TOKENIZER_SCRATCH_PER_BYTE 24u
#define AMPK_TOKENIZER_SCRATCH_BYTES (AMPK_TOKENIZER_SCRATCH_PER_BYTE * AMPK_TOKENIZER_INPUT_CAP)

/* Bounded checking limits (Section 6.3). */
#define AMPK_BUF_MAX_OPS_PER_PROG 256u
#define AMPK_INIT_RECENT_WRITES 16u

/* Validation rules of the PLAN and MEMPLAN sections, in the order they are checked (where: a field offset, a
 * record index, a role, a program kind, a layer or a region id). */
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
    AMPK_CHK_ROLE_SET = 110,
    /* Op semantics and predicates 3 to 7 plus Section 7.3 step 6 canonical/tight layout. */
    AMPK_CHK_OP_ALLOWLIST = 120,
    AMPK_CHK_OP_SIG = 121,
    AMPK_CHK_OP_FOOTPRINT = 122,
    AMPK_CHK_OP_REP_ALIGN = 123,
    AMPK_CHK_OP_ALIAS = 124,
    AMPK_CHK_OP_ROLE = 125,
    AMPK_CHK_OP_SCRATCH = 126,
    AMPK_CHK_BUF_REFS = 127,
    AMPK_CHK_INIT = 128,
    AMPK_CHK_LIVE_OVERLAP = 129,
    AMPK_CHK_REGIONS = 130,
    AMPK_CHK_DATAFLOW = 131,
    AMPK_CHK_CANONICAL = 132
};

/* Per-thread Region 4 scratch budget computed from an accepted META prefix (Section 6.3). */
uint64_t ampk_per_thread_scratch(const ampk_prefix_info *pi);

/* Workspace bytes required by ampk_validate_plan_full for an accepted prefix (strictly within the Section 6.3
 * Region 1 formula 8 * programs * buffers + 256 * buffers + 32 * views, including 7 bytes of alignment slack).
 * Callers must pass storage with no declared C type (such as mmap slab Region 1, malloc or Wasm linear memory). */
size_t ampk_plan_work_bytes(const ampk_prefix_info *pi);

/* Structural PLAN and MEMPLAN validation (predicates 1 and 2: headers, programs, views, op framing, buffers and
 * roles) for a package whose prefix (pi) and TENSORS section (tensors, tensors_len) were already accepted by
 * ampk_validate_prefix and ampk_validate_tensors. Preserved as the 8-argument entry point for structural-only
 * callers; full validation is ampk_validate_plan_full below. */
int ampk_validate_plan(const uint8_t *plan, uint64_t plan_len, const uint8_t *memplan, uint64_t memplan_len,
                       const uint8_t *tensors, uint64_t tensors_len, const ampk_prefix_info *pi, ampk_diag *diag);

/* Validate PLAN and MEMPLAN completely (predicates 1 to 7 and Section 7.3 step 6 canonical/tight layouts) for a
 * package whose prefix (pi) and TENSORS section (tensors, tensors_len) were already accepted by
 * ampk_validate_prefix and ampk_validate_tensors. work must point to at least ampk_plan_work_bytes(pi) bytes of
 * storage with no declared C type (mmap Region 1, malloc or Wasm linear memory). Returns AMPK_OK,
 * AMPK_ERR_FORMAT with diag set, or AMPK_ERR_ARG when pi lacks required sections, TENSORS does not match pi, or
 * work is null / smaller than ampk_plan_work_bytes(pi). */
int ampk_validate_plan_full(const uint8_t *plan, uint64_t plan_len, const uint8_t *memplan, uint64_t memplan_len,
                            const uint8_t *tensors, uint64_t tensors_len, const ampk_prefix_info *pi,
                            void *work, size_t work_bytes, ampk_diag *diag);

/* Internal entry called by ampk_validate_plan_full after predicates 1 and 2 pass (ext/ml_mobile/ampk_plan_ops.c). */
int ampk_validate_plan_ops(const uint8_t *plan, const uint8_t *memplan, const uint8_t *tensors,
                           const ampk_prefix_info *pi, void *work, size_t work_bytes, ampk_diag *diag);

#endif /* AMPK_PLAN_H */
