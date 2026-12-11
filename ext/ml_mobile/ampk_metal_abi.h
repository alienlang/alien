/* Shared POD ABI between AMPK Metal host (ampk_metal.m, ampk_metal_meta.c), embedded MSL
 * kernels (ampk_metal_kernels.metal / ampk_metal_msl.h) and the Linux C++ MSL emulator
 * (docs/ALIEN-ML-MOBILE-DESIGN.md, Sections 6.3, 7.3, 7.4 and 8.4).
 * Pure fixed-width POD types with zero implicit padding so C11, C++17 and MSL agree byte-for-byte. */
#ifndef AMPK_METAL_ABI_H
#define AMPK_METAL_ABI_H

#if defined(__METAL_VERSION__)
typedef uint ampk_u32;
typedef ulong ampk_u64;
typedef int ampk_i32;
#else
#include <stdint.h>
typedef uint32_t ampk_u32;
typedef uint64_t ampk_u64;
typedef int32_t ampk_i32;
#endif

/* Buffer binding slots for every STEP Metal compute kernel. */
#define AMPK_MTL_BUF_SLAB 0u
#define AMPK_MTL_BUF_WSPAN 1u
#define AMPK_MTL_BUF_AUXSPAN 2u
#define AMPK_MTL_BUF_ARGS 3u

/* Extra op flag bits carried in ampk_mtl_op_args.flags (above AMPK_OPF_* in ampk_plan.h). */
#define AMPK_MTL_F_CHECK_FINITE 0x00010000u

/* Probe modes for ampk_k_probe_math. */
#define AMPK_MTL_PROBE_CONTRACT 0u
#define AMPK_MTL_PROBE_DIV_BATCH 1u
#define AMPK_MTL_PROBE_SQRT_BATCH 2u
#define AMPK_MTL_PROBE_SQRT_RANGE 3u
#define AMPK_MTL_PROBE_SUBNORMAL 4u
#define AMPK_MTL_PROBE_FAULT 5u
#define AMPK_MTL_PROBE_FTZ_PARAMS 6u
#define AMPK_MTL_PROBE_FLOAT_RT 7u
#define AMPK_MTL_PROBE_PRIMS 8u

/* Maximum Metal reduction length allowed by Section 8.4 (2^20). */
#define AMPK_MTL_MAX_REDUCTION (1u << 20)
/* Maximum head_dim supported by fixed 256-float threadgroup buffers in ampk_k_kv_write / ampk_k_attn. */
#define AMPK_MTL_MAX_HEAD_DIM 256u

/* Number of named pipelines in the Metal text shader library. */
#define AMPK_MTL_PIPELINE_COUNT 12u

/* Canonical pipeline indices and symbol names. */
enum {
    AMPK_MTL_PIPE_EMBED = 0,
    AMPK_MTL_PIPE_NORM = 1,
    AMPK_MTL_PIPE_HEAD_RMSNORM = 2,
    AMPK_MTL_PIPE_QUANT_A8 = 3,
    AMPK_MTL_PIPE_MATMUL_DECODE = 4,
    AMPK_MTL_PIPE_MATMUL_PREFILL = 5,
    AMPK_MTL_PIPE_ELEM = 6,
    AMPK_MTL_PIPE_ROPE = 7,
    AMPK_MTL_PIPE_KV_WRITE = 8,
    AMPK_MTL_PIPE_ATTN = 9,
    AMPK_MTL_PIPE_ARGMAX = 10,
    AMPK_MTL_PIPE_PROBE_MATH = 11
};

/* 64-byte control block stored at a 64-byte-aligned offset inside Region 0 of slab (buffer 0).
 * status is written via atomic CAS from 0 on the first GPU check-point failure (Section 6.3). */
typedef struct {
    ampk_u32 status;
    ampk_u32 argmax_idx;
    float argmax_val;
    ampk_u32 reserved[13];
} ampk_mtl_gpu_ctrl;

/* 144-byte POD op argument block passed at buffer(3) for every STEP kernel and argmax.
 * All 8-byte fields precede 4-byte fields so layout is identical across C11, C++17 and MSL. */
typedef struct {
    ampk_u64 status_off;     /* byte offset of ampk_mtl_gpu_ctrl in slab */
    ampk_u64 in0_off;        /* primary input view offset in slab (TOKENS_IN / x / K / Q / LOGITS_OUT) */
    ampk_u64 in1_off;        /* secondary input view offset in slab (ADD/MUL B / KV_WRITE V) */
    ampk_u64 out_off;        /* output view offset in slab */
    ampk_u64 wq_off;         /* primary tensor quant/data offset inside w_span (buffer 1) */
    ampk_u64 ws_off;         /* primary tensor scale/header offset inside w_span (buffer 1) */
    ampk_u64 aux_off;        /* optional bias or RoPE sin table offset inside aux_span (buffer 2) */
    ampk_u64 kv_base_off;    /* Region 3 layer K base offset in slab */
    ampk_u64 kv_side_stride; /* bytes from K side to V side of one layer */
    ampk_u64 kv_head_stride; /* bytes between consecutive KV heads */
    ampk_u32 in0_stride;     /* row byte stride of in0 */
    ampk_u32 in1_stride;     /* row byte stride of in1 */
    ampk_u32 out_stride;     /* row byte stride of out */
    ampk_u32 op;             /* AMPK_OP_* */
    ampk_u32 flags;          /* AMPK_OPF_* | AMPK_MTL_F_* */
    ampk_u32 n_rows;         /* token count n in [1, P] */
    ampk_u32 pos;            /* starting token position */
    ampk_u32 dim0;           /* primary dim (K / dim / heads / vocab) */
    ampk_u32 dim1;           /* secondary dim (N/rows / kv_heads / n_heads / gelu_variant) */
    ampk_u32 dim2;           /* tertiary dim (head_dim) */
    ampk_u32 dt;             /* weight or KV dtype (AMPK_DT_*) */
    ampk_u32 layout;         /* weight layout (AMPK_LAYOUT_*) or rope_mode (AMPK_ROPE_*) */
    ampk_u32 kv_row_bytes;   /* bytes per KV row in Region 3 */
    float f0;                /* norm epsilon or attention scale */
    ampk_u32 pad0;
    ampk_u32 pad1;
} ampk_mtl_op_args;

/* 32-byte POD probe argument block passed to ampk_k_probe_math at buffer(3). */
typedef struct {
    ampk_u32 mode;
    ampk_u32 count;
    ampk_u32 base;
    ampk_u32 fault_tg;
    ampk_u32 fault_lane;
    ampk_u32 fault_code;
    ampk_u32 pad0;
    ampk_u32 pad1;
} ampk_mtl_probe_args;

#if defined(__cplusplus)
static_assert(sizeof(ampk_mtl_gpu_ctrl) == 64u, "ampk_mtl_gpu_ctrl must be 64 bytes");
static_assert(sizeof(ampk_mtl_op_args) == 144u, "ampk_mtl_op_args must be 144 bytes");
static_assert(sizeof(ampk_mtl_probe_args) == 32u, "ampk_mtl_probe_args must be 32 bytes");
#elif !defined(__METAL_VERSION__)
_Static_assert(sizeof(ampk_mtl_gpu_ctrl) == 64u, "ampk_mtl_gpu_ctrl must be 64 bytes");
_Static_assert(sizeof(ampk_mtl_op_args) == 144u, "ampk_mtl_op_args must be 144 bytes");
_Static_assert(sizeof(ampk_mtl_probe_args) == 32u, "ampk_mtl_probe_args must be 32 bytes");
#endif

#endif /* AMPK_METAL_ABI_H */
