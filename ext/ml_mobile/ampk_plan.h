/* AMPK PLAN and MEMPLAN: byte layouts and full validation (Sections 6.1-6.3, 7.3 step 6, Appendix A.5/A.6/A.9).
 * Mirrored rule-for-rule by lib/ml_mobile/ampk_{format,plan_check,plan_ops_check}.aln. */
#ifndef AMPK_PLAN_H
#define AMPK_PLAN_H

#include "ampk_validate.h"

/* PLAN header (16B) & program descriptor (16B, Appendix A.5). */
#define AMPK_P_PROGRAMS 0u
#define AMPK_P_OPS 4u
#define AMPK_P_VIEWS 8u
#define AMPK_P_RESERVED 12u
#define AMPK_PG_KIND 0u
#define AMPK_PG_FIRST 4u
#define AMPK_PG_COUNT 8u
#define AMPK_PG_RESERVED 12u
enum { AMPK_PROG_STEP = 1, AMPK_PROG_AUDIO_ENCODE = 2, AMPK_PROG_VAD_STEP = 3, AMPK_PROG_IMAGE_ENCODE = 4 };

/* View record (32B): target (bit 31 = tensor), row mode, u64 offset, stride, row_bytes, const rows, reserved. */
#define AMPK_V_TARGET 0u
#define AMPK_V_MODE 4u
#define AMPK_V_OFFSET 8u
#define AMPK_V_STRIDE 16u
#define AMPK_V_ROW_BYTES 20u
#define AMPK_V_ROWS 24u
#define AMPK_V_RESERVED 28u
#define AMPK_VIEW_TENSOR 0x80000000u
enum { AMPK_ROWS_CONST = 0, AMPK_ROWS_N = 1, AMPK_ROWS_ONE = 2 };

/* Op record (64B) & op flags (undefined bits must be zero). */
#define AMPK_O_OPCODE 0u
#define AMPK_O_FLAGS 2u
#define AMPK_O_OPERANDS 4u
#define AMPK_O_RESERVED8 5u
#define AMPK_O_RESERVED16 6u
#define AMPK_O_VIEWS 8u
#define AMPK_O_INTS 32u
#define AMPK_O_F32 56u
#define AMPK_OP_SLOTS 6u
#define AMPK_OPF_QUANT_A8_32 1u
#define AMPK_OPF_QUANT_A8_256 2u
#define AMPK_OPF_BIAS 4u
#define AMPK_OPF_FUSED_ROPE 8u
#define AMPK_OPF_CONV_PAD1 16u
#define AMPK_OPF_PAD_ZERO_R 16u

/* Derived activation and role representations (Section 6.2, Appendix A.9). */
enum { AMPK_REP_NONE = 0, AMPK_REP_F32 = 1, AMPK_REP_F16 = 2, AMPK_REP_I32 = 3, AMPK_REP_U8 = 4, AMPK_REP_A8_32 = 5, AMPK_REP_A8_256 = 6 };

/* Opcodes (Section 6.1). */
enum {
    AMPK_OP_EMBED = 1, AMPK_OP_RMSNORM = 2, AMPK_OP_LAYERNORM = 3, AMPK_OP_HEAD_RMSNORM = 4,
    AMPK_OP_QUANT_A8 = 5, AMPK_OP_MATMUL = 6, AMPK_OP_ADD = 7, AMPK_OP_MUL = 8,
    AMPK_OP_SILU = 9, AMPK_OP_SWIGLU = 10, AMPK_OP_GELU = 11, AMPK_OP_RELU = 12,
    AMPK_OP_SIGMOID = 13, AMPK_OP_COPY = 14, AMPK_OP_CONCAT = 15, AMPK_OP_REFLECT_PAD = 16,
    AMPK_OP_POS_EMBED = 17, AMPK_OP_ROPE = 18, AMPK_OP_KV_WRITE = 19, AMPK_OP_ATTN = 20,
    AMPK_OP_LOGITS = 21, AMPK_OP_LOGIT_RULES = 22, AMPK_OP_STFT_POWER = 23, AMPK_OP_MEL_LOG = 24,
    AMPK_OP_CONV1D = 25, AMPK_OP_MAGNITUDE = 26, AMPK_OP_CROSS_KV = 27, AMPK_OP_CROSS_ATTN = 28,
    AMPK_OP_LSTM = 29, AMPK_OP_IMAGE_NORM = 30, AMPK_OP_PATCH_EMBED = 31, AMPK_OP_CLS_PREPEND = 32,
    AMPK_OP_POOL = 33, AMPK_OP_L2_NORM = 34
};
#define AMPK_OP_MAX 34u

/* MEMPLAN header (16B), buffer entry (32B), and role entry (8B, Appendix A.6). */
#define AMPK_MP_REGION 0u
#define AMPK_MP_BUFFERS 8u
#define AMPK_MP_ROLES 10u
#define AMPK_MP_RESERVED 12u
#define AMPK_B_ID 0u
#define AMPK_B_FLAGS 4u
#define AMPK_B_OFFSET 8u
#define AMPK_B_SIZE 16u
#define AMPK_B_ALIGN 24u
#define AMPK_B_RESERVED 28u
#define AMPK_BUF_PERSISTENT 1u
#define AMPK_BUF_ALIGN_MIN 6u
#define AMPK_BUF_ALIGN_MAX 14u
#define AMPK_R_ROLE 0u
#define AMPK_R_RESERVED 2u
#define AMPK_R_BUFFER 4u

enum {
    AMPK_ROLE_TOKENS_IN = 1, AMPK_ROLE_PCM_IN = 2, AMPK_ROLE_RGB_IN = 3, AMPK_ROLE_LOGITS_OUT = 4,
    AMPK_ROLE_EMBEDDING_OUT = 5, AMPK_ROLE_VAD_PROB_OUT = 6, AMPK_ROLE_TOKEN_HISTORY = 7,
    AMPK_ROLE_ENCODER_KV = 8, AMPK_ROLE_VAD_STATE = 9, AMPK_ROLE_VAD_STAGE = 10,
    AMPK_ROLE_SAMPLER_SCRATCH = 11, AMPK_ROLE_TOKENIZER_SCRATCH = 12, AMPK_ROLE_LOGIT_MASK = 13
};
#define AMPK_ROLE_MAX 13u

/* TOKENIZER_SCRATCH & bounded checking limits (Sections 6.3, 7.2). */
#define AMPK_TOKENIZER_INPUT_CAP 65536u
#define AMPK_TOKENIZER_SCRATCH_PER_BYTE 24u
#define AMPK_TOKENIZER_SCRATCH_BYTES (AMPK_TOKENIZER_SCRATCH_PER_BYTE * AMPK_TOKENIZER_INPUT_CAP)
#define AMPK_BUF_MAX_OPS_PER_PROG 256u
#define AMPK_INIT_RECENT_WRITES 16u

/* PLAN/MEMPLAN validation rule ids in check order. */
enum ampk_plan_check {
    AMPK_CHK_PLAN_HEADER = 80, AMPK_CHK_PROGRAM = 81, AMPK_CHK_PROGRAM_COVER = 82, AMPK_CHK_PROGRAM_SET = 83,
    AMPK_CHK_VIEW = 84, AMPK_CHK_VIEW_TARGET = 85, AMPK_CHK_VIEW_ROWS = 86, AMPK_CHK_VIEW_BYTES = 87,
    AMPK_CHK_OP_RECORD = 88, AMPK_CHK_MEMPLAN_HEADER = 100, AMPK_CHK_BUFFER_ID = 101,
    AMPK_CHK_BUFFER_FLAGS = 102, AMPK_CHK_BUFFER_ALIGN = 103, AMPK_CHK_BUFFER_PLACE = 104,
    AMPK_CHK_ROLE_ENTRY = 105, AMPK_CHK_ROLE_DUPLICATE = 106, AMPK_CHK_ROLE_SHARED = 107,
    AMPK_CHK_ROLE_PERSISTENT = 108, AMPK_CHK_ROLE_SIZE = 109, AMPK_CHK_ROLE_SET = 110,
    AMPK_CHK_OP_ALLOWLIST = 120, AMPK_CHK_OP_SIG = 121, AMPK_CHK_OP_FOOTPRINT = 122, AMPK_CHK_OP_REP_ALIGN = 123,
    AMPK_CHK_OP_ALIAS = 124, AMPK_CHK_OP_ROLE = 125, AMPK_CHK_OP_SCRATCH = 126, AMPK_CHK_BUF_REFS = 127,
    AMPK_CHK_INIT = 128, AMPK_CHK_LIVE_OVERLAP = 129, AMPK_CHK_REGIONS = 130, AMPK_CHK_DATAFLOW = 131,
    AMPK_CHK_CANONICAL = 132
};

/* Per-thread Region 4 scratch budget & Region 1 workspace size for ampk_validate_plan_full. */
uint64_t ampk_per_thread_scratch(const ampk_prefix_info *pi);
size_t ampk_plan_work_bytes(const ampk_prefix_info *pi);

/* Structural (predicates 1-2) and full (predicates 1-7 + canonical/tight layout) PLAN/MEMPLAN validation. */
int ampk_validate_plan(const uint8_t *plan, uint64_t plan_len, const uint8_t *memplan, uint64_t memplan_len,
                       const uint8_t *tensors, uint64_t tensors_len, const ampk_prefix_info *pi, ampk_diag *diag);
int ampk_validate_plan_full(const uint8_t *plan, uint64_t plan_len, const uint8_t *memplan, uint64_t memplan_len,
                            const uint8_t *tensors, uint64_t tensors_len, const ampk_prefix_info *pi,
                            void *work, size_t work_bytes, ampk_diag *diag);
int ampk_validate_plan_ops(const uint8_t *plan, const uint8_t *memplan, const uint8_t *tensors,
                           const ampk_prefix_info *pi, void *work, size_t work_bytes, ampk_diag *diag);

#endif /* AMPK_PLAN_H */
