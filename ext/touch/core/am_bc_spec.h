/*
 * ext/touch/core/am_bc_spec.h -- Phase 0 Frozen AMBC v1 Bytecode Contract
 * (48-byte naturally aligned header, tagged constant pool, length-delimited
 * UTF-8 string section, 36-opcode fixed-frame 32-bit register ISA, verifier).
 */
#ifndef ALIEN_TOUCH_BC_SPEC_H
#define ALIEN_TOUCH_BC_SPEC_H

#include "am_protocol.h"

#ifdef __cplusplus
extern "C" {
#endif

/* ========================================================================= */
/* AMBC v1 Exact 48-Byte Naturally Aligned Header                            */
/* ========================================================================= */

#define AM_BC_MAX_CONSTS        65536U
#define AM_BC_MAX_STRS          65536U
#define AM_BC_MAX_STR_POOL      (2U * 1024U * 1024U)
#define AM_BC_MAX_FNS           4096U
#define AM_BC_MAX_CODE_WORDS    524288U
#define AM_BC_MAX_LOCALS        64U
#define AM_BC_MAX_ARITY         16U
#define AM_BC_ENTRY_ABSENT      0xFFFFU
#define AM_BC_SHA256_BYTES      32U

/* ========================================================================= */
/* AMDP v1 Delta Bytecode Patch (dev-only, Wave 10 Track B)                  */
/*                                                                           */
/* Exact little-endian wire format (matches lib/touch/inc_compile.aln):      */
/*   [0..3]   magic:u32 = 0x50444D41 ("AMDP")                                */
/*   [4..5]   version:u16 = 1                                                */
/*   [6..7]   flags:u16   = 0                                                */
/*   [8..39]  base_sha256[32]                                                */
/*   [40..71] target_sha256[32]                                              */
/*   [72..75] new_const_count:u32                                            */
/*   [76..79] new_str_count:u32                                              */
/*   [80..81] patched_fn_count:u16                                           */
/*   [82..83] reserved:u16 = 0                                               */
/*   body:                                                                   */
/*     new_const_count * 12 bytes (AMBC const entries)                       */
/*     new_str_count records of (len:u32, utf8[len])                         */
/*     patched_fn_count records of (fn_idx:u16, arity:u16, locals:u16,       */
/*                                  reserved:u16=0, word_count:u32,          */
/*                                  words[word_count*4])                     */
/* ========================================================================= */
#define AM_AMDP_MAGIC           0x50444D41U
#define AM_AMDP_VERSION         1U
#define AM_AMDP_HDR_SIZE        84U

typedef struct {
    uint32_t magic;            /* 0..3:   "AMBC" */
    uint16_t version;          /* 4..5:   1 */
    uint16_t flags;            /* 6..7:   0 */
    uint32_t total_bytes;      /* 8..11:  <= 4 MiB, includes trailing 32B SHA-256 */
    uint32_t cap_mask;         /* 12..15: subset of host_policy_mask */
    uint64_t schema_hash;      /* 16..23: 8-byte aligned fast discriminator */
    uint32_t const_count;      /* 24..27: <= 65536 */
    uint32_t str_count;        /* 28..31: <= 65536 */
    uint16_t fn_count;         /* 32..33: 1..4096 */
    uint16_t entry_init;       /* 34..35: arity 0 */
    uint16_t entry_update;     /* 36..37: arity 2 */
    uint16_t entry_view;       /* 38..39: arity 1 */
    uint16_t entry_migrate;    /* 40..41: arity 2 or 0xFFFF */
    uint16_t entry_render_row; /* 42..43: arity 3 or 0xFFFF */
    uint32_t code_words;       /* 44..47: <= 524288 */
} AmBcHeader;

_Static_assert(sizeof(AmBcHeader) == AM_AMBC_HDR_SIZE, "AMBC header must be 48 bytes");
_Static_assert(offsetof(AmBcHeader, schema_hash) == 16, "schema_hash must be 8-byte aligned");
_Static_assert(offsetof(AmBcHeader, code_words) == 44, "code_words must be at offset 44");

/* Tagged 12-byte constant pool entry kinds */
typedef enum {
    AM_CONST_I59 = 1,
    AM_CONST_STR = 2,
    AM_CONST_IMM = 3
} AmBcConstKind;

#define AM_BC_CONST_WIRE_SIZE   12U
#define AM_BC_CONST_PAYLOAD_OFF  4U
#define AM_BC_STR_ENT_WIRE_SIZE  8U
#define AM_BC_FN_ENT_WIRE_SIZE  12U

/* Immediate constants encoded in AM_CONST_IMM payload */
#define AM_BC_IMM_NIL           0
#define AM_BC_IMM_FALSE         1
#define AM_BC_IMM_TRUE          2

/* ========================================================================= */
/* 36-Opcode Fixed-Frame 32-Bit Register ISA (opcodes 0..35)                 */
/*                                                                           */
/* Encodings:                                                                */
/*  ABC : [op:8][a:8][b:8][c:8]                                              */
/*  AD  : [op:8][a:8][imm16:16]  (u16 or signed s16)                         */
/*  CALL: [op:8][dst:6][base:6][fn_idx:12]  (dst,base in 0..63; fn 0..4095)  */
/* ========================================================================= */

typedef enum {
    AM_OP_NOP          = 0,
    AM_OP_MOV          = 1,  /* ABC: r[a] = r[b] */
    AM_OP_LOAD_CONST   = 2,  /* AD(u16): r[a] = const[u16] */
    AM_OP_LOAD_IMM     = 3,  /* AD(s16): r[a] = fixnum(s16) */
    AM_OP_LOAD_NIL     = 4,  /* ABC: r[a] = AM_NIL */
    AM_OP_LOAD_BOOL    = 5,  /* ABC: r[a] = (b != 0) ? AM_TRUE : AM_FALSE */
    AM_OP_ADD          = 6,  /* ABC: r[a] = mob+(r[b], r[c]) */
    AM_OP_SUB          = 7,  /* ABC: r[a] = mob-(r[b], r[c]) */
    AM_OP_MUL          = 8,  /* ABC: r[a] = mob*(r[b], r[c]) */
    AM_OP_DIV          = 9,  /* ABC: r[a] = mob-div-trunc(r[b], r[c]) */
    AM_OP_MOD          = 10, /* ABC: r[a] = mob-mod-trunc(r[b], r[c]) */
    AM_OP_SHL          = 11, /* ABC: r[a] = mob-shl(r[b], r[c]) */
    AM_OP_SHR_A        = 12, /* ABC: r[a] = mob-shr-arith(r[b], r[c]) */
    AM_OP_SHR_L        = 13, /* ABC: r[a] = mob-shr-log(r[b], r[c]) */
    AM_OP_BIT_AND      = 14, /* ABC: r[a] = r[b] & r[c] */
    AM_OP_BIT_OR       = 15, /* ABC: r[a] = r[b] | r[c] */
    AM_OP_BIT_XOR      = 16, /* ABC: r[a] = r[b] ^ r[c] */
    AM_OP_CMP_EQ       = 17, /* ABC: r[a] = val_eq(r[b], r[c]) */
    AM_OP_CMP_LT       = 18, /* ABC: r[a] = r[b] < r[c] */
    AM_OP_CMP_LE       = 19, /* ABC: r[a] = r[b] <= r[c] */
    AM_OP_NOT          = 20, /* ABC: r[a] = !truthy(r[b]) */
    AM_OP_JMP          = 21, /* AD(s16): pc = pc + s16 (in-fn) */
    AM_OP_JMP_IF_FALSE = 22, /* AD(s16): if (!truthy(r[a])) pc = pc + s16 */
    AM_OP_CALL         = 23, /* CALL: r[dst] = call fn[fn_idx](r[base..base+arity-1]) */
    AM_OP_TAIL_CALL    = 24, /* CALL: tail-call fn[fn_idx](r[base..base+arity-1]) */
    AM_OP_RET          = 25, /* ABC: return r[a] */
    AM_OP_TRAP         = 26, /* AD(s16): trap status s16 (negative) */
    AM_OP_STR_OP       = 27, /* ABC: r[a] = str_op(subop=c, window r[b..b+n-1]) */
    AM_OP_MAKE_VEC     = 28, /* ABC: r[a] = vec(r[b..b+c-1]) */
    AM_OP_VEC_GET      = 29, /* ABC: r[a] = vec_get(r[b], r[c]) */
    AM_OP_VEC_LEN      = 30, /* ABC: r[a] = vec_len(r[b]) */
    AM_OP_VEC_SET      = 31, /* ABC: r[a] = vec_set(r[b], r[c], r[c+1]) */
    AM_OP_MAKE_STRUCT  = 32, /* ABC: r[a] = struct(tag=r[b], fields=r[b+1..b+c]) */
    AM_OP_STRUCT_GET   = 33, /* ABC: r[a] = struct_field(r[b], idx=c; 255=tag) */
    AM_OP_MAKE_VNODE   = 34, /* ABC: r[a] = vnode(window r[b..b+c-1]) */
    AM_OP_PRIM         = 35, /* ABC: r[a] = prim(id=c, window r[b..b+n-1]) */
    AM_OP_COUNT        = 36
} AmBcOpcode;

/* Sub-opcodes for AM_OP_STR_OP (c operand) */
typedef enum {
    AM_STR_BYTE_LEN   = 0, /* 1 arg:  r[b] */
    AM_STR_CODEPOINTS = 1, /* 1 arg:  r[b] */
    AM_STR_EQ         = 2, /* 2 args: r[b], r[b+1] */
    AM_STR_CAT        = 3, /* 2 args: r[b], r[b+1] */
    AM_STR_SLICE      = 4, /* 3 args: r[b]=s, r[b+1]=start, r[b+2]=end */
    AM_STR_FROM_INT   = 5, /* 1 arg:  r[b]=i59 */
    AM_STR_STARTS_WITH = 6, /* 2 args: text, prefix */
    AM_STR_SLICE_FLOOR = 7, /* 3 args: s, start, end */
    AM_STR_OP_COUNT   = 8
} AmBcStrSubop;

/* Sub-opcodes for AM_OP_PRIM (c operand) */
typedef enum {
    AM_PRIM_CONS        = 0,  /* 2 args: car, cdr */
    AM_PRIM_CAR         = 1,  /* 1 arg:  pair */
    AM_PRIM_CDR         = 2,  /* 1 arg:  pair */
    AM_PRIM_IS_NIL      = 3,  /* 1 arg:  val */
    AM_PRIM_VEC_PUSH    = 4,  /* 2 args: vec, val */
    AM_PRIM_VEC_SLICE   = 5,  /* 3 args: vec, start, end */
    AM_PRIM_MAKE_EFFECT = 6,  /* 2 args: kind_i59, payload_str */
    AM_PRIM_MOB_CLAMP   = 7,  /* 3 args: x, lo, hi */
    AM_PRIM_MOB_MIN     = 8,  /* 2 args: a, b */
    AM_PRIM_MOB_MAX     = 9,  /* 2 args: a, b */
    AM_PRIM_MOB_ABS     = 10, /* 1 arg:  a */
    AM_PRIM_FREEZE      = 11, /* 1 arg:  val -> promote/freeze marker */
    AM_PRIM_IS_PAIR     = 12, /* 1 arg:  val */
    AM_PRIM_IS_VEC      = 13, /* 1 arg:  val */
    AM_PRIM_IS_STR      = 14, /* 1 arg:  val */
    AM_PRIM_IS_INT      = 15, /* 1 arg:  val */
    AM_PRIM_IS_STRUCT   = 16, /* 1 arg:  val */
    AM_PRIM_COUNT       = 17
} AmBcPrimId;

/* Bit positions shared with the freestanding AMBC verifier. */
#define AM_BC_A_SHIFT 8U
#define AM_BC_B_SHIFT 16U
#define AM_BC_C_SHIFT 24U
#define AM_BC_BYTE_MASK 0xFFU
#define AM_BC_WORD_MASK 0xFFFFU
#define AM_BC_SIGN_BIT 0x8000U
#define AM_BC_CALL_REG_MASK 0x3FU
#define AM_BC_CALL_BASE_SHIFT 14U
#define AM_BC_CALL_FN_SHIFT 20U
#define AM_BC_CALL_FN_MASK 0xFFFU

/* Instruction encoders/decoders */
static inline uint32_t am_bc_enc_abc(uint8_t op, uint8_t a, uint8_t b, uint8_t c) {
    return (uint32_t)op | ((uint32_t)a << AM_BC_A_SHIFT) | ((uint32_t)b << AM_BC_B_SHIFT) |
           ((uint32_t)c << AM_BC_C_SHIFT);
}

static inline uint32_t am_bc_enc_ad_u16(uint8_t op, uint8_t a, uint16_t u) {
    return (uint32_t)op | ((uint32_t)a << AM_BC_A_SHIFT) | ((uint32_t)u << AM_BC_B_SHIFT);
}

static inline uint32_t am_bc_enc_ad_s16(uint8_t op, uint8_t a, int16_t s) {
    uint16_t u = (s >= 0) ? (uint16_t)s : (uint16_t)(AM_BC_WORD_MASK - (uint16_t)(-(s + 1)));
    return am_bc_enc_ad_u16(op, a, u);
}

static inline uint32_t am_bc_enc_call(uint8_t op, uint8_t dst, uint8_t base, uint16_t fn_idx) {
    return (uint32_t)op |
           ((uint32_t)(dst & AM_BC_CALL_REG_MASK) << AM_BC_A_SHIFT) |
           ((uint32_t)(base & AM_BC_CALL_REG_MASK) << AM_BC_CALL_BASE_SHIFT) |
           ((uint32_t)(fn_idx & AM_BC_CALL_FN_MASK) << AM_BC_CALL_FN_SHIFT);
}

static inline uint8_t  am_bc_op(uint32_t w)  { return (uint8_t)(w & AM_BC_BYTE_MASK); }
static inline uint8_t  am_bc_a(uint32_t w)   { return (uint8_t)((w >> AM_BC_A_SHIFT) & AM_BC_BYTE_MASK); }
static inline uint8_t  am_bc_b(uint32_t w)   { return (uint8_t)((w >> AM_BC_B_SHIFT) & AM_BC_BYTE_MASK); }
static inline uint8_t  am_bc_c(uint32_t w)   { return (uint8_t)((w >> AM_BC_C_SHIFT) & AM_BC_BYTE_MASK); }
static inline uint16_t am_bc_u16(uint32_t w) { return (uint16_t)((w >> AM_BC_B_SHIFT) & AM_BC_WORD_MASK); }
static inline int16_t  am_bc_s16(uint32_t w) {
    uint16_t u = am_bc_u16(w);
    return (u < AM_BC_SIGN_BIT) ? (int16_t)u : -(int16_t)(AM_BC_WORD_MASK - u) - 1;
}
static inline uint8_t am_bc_call_dst(uint32_t w) {
    return (uint8_t)((w >> AM_BC_A_SHIFT) & AM_BC_CALL_REG_MASK);
}
static inline uint8_t am_bc_call_base(uint32_t w) {
    return (uint8_t)((w >> AM_BC_CALL_BASE_SHIFT) & AM_BC_CALL_REG_MASK);
}
static inline uint16_t am_bc_call_fn(uint32_t w) {
    return (uint16_t)((w >> AM_BC_CALL_FN_SHIFT) & AM_BC_CALL_FN_MASK);
}

/* Two bits per sub-opcode, least significant first. */
#define AM_BC_ARITY(id, n) (UINT64_C(n) << (2U * (id)))
#define AM_BC_STR_ARITIES (AM_BC_ARITY(AM_STR_BYTE_LEN, 1) | AM_BC_ARITY(AM_STR_CODEPOINTS, 1) | \
                          AM_BC_ARITY(AM_STR_EQ, 2) | AM_BC_ARITY(AM_STR_CAT, 2) | \
                          AM_BC_ARITY(AM_STR_SLICE, 3) | AM_BC_ARITY(AM_STR_FROM_INT, 1) | \
                          AM_BC_ARITY(AM_STR_STARTS_WITH, 2) | AM_BC_ARITY(AM_STR_SLICE_FLOOR, 3))
#define AM_BC_PRIM_ARITIES (AM_BC_ARITY(AM_PRIM_CONS, 2) | AM_BC_ARITY(AM_PRIM_CAR, 1) | \
                           AM_BC_ARITY(AM_PRIM_CDR, 1) | AM_BC_ARITY(AM_PRIM_IS_NIL, 1) | \
                           AM_BC_ARITY(AM_PRIM_VEC_PUSH, 2) | AM_BC_ARITY(AM_PRIM_VEC_SLICE, 3) | \
                           AM_BC_ARITY(AM_PRIM_MAKE_EFFECT, 2) | AM_BC_ARITY(AM_PRIM_MOB_CLAMP, 3) | \
                           AM_BC_ARITY(AM_PRIM_MOB_MIN, 2) | AM_BC_ARITY(AM_PRIM_MOB_MAX, 2) | \
                           AM_BC_ARITY(AM_PRIM_MOB_ABS, 1) | AM_BC_ARITY(AM_PRIM_FREEZE, 1) | \
                           AM_BC_ARITY(AM_PRIM_IS_PAIR, 1) | AM_BC_ARITY(AM_PRIM_IS_VEC, 1) | \
                           AM_BC_ARITY(AM_PRIM_IS_STR, 1) | AM_BC_ARITY(AM_PRIM_IS_INT, 1) | \
                           AM_BC_ARITY(AM_PRIM_IS_STRUCT, 1))

/* ========================================================================= */
/* AmstVal runtime ADT tag layout (shared by am_vm.c and aot_c11.aln)        */
/* ========================================================================= */

#define AM_AMST_TYPE_ID         0x7F00U /* Reserved struct type_id for AmstVal ADT */
#define AM_AMST_CTOR_NIL        0U      /* (AmstNil) */
#define AM_AMST_CTOR_BOOL       1U      /* (AmstBool b) */
#define AM_AMST_CTOR_I59        2U      /* (AmstI59 n) */
#define AM_AMST_CTOR_UTF8       3U      /* (AmstUtf8 s) */
#define AM_AMST_CTOR_LIST       4U      /* (AmstList vec_of_amst) */
#define AM_AMST_CTOR_VEC        5U      /* (AmstVec vec_of_amst) */
#define AM_AMST_CTOR_STRUCT     6U      /* (AmstStruct type_name fields_vec) */
#define AM_AMST_CTOR_ADT        7U      /* (AmstAdt type_name ctor_name vals_vec) */

static inline uint32_t am_struct_tag(uint16_t type_id, uint16_t ctor_id) {
    return ((uint32_t)type_id << 16) | (uint32_t)ctor_id;
}

#ifdef __cplusplus
}
#endif

#endif /* ALIEN_TOUCH_BC_SPEC_H */
