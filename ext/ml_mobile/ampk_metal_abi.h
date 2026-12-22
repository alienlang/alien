/* Shared POD ABI between AMPK Metal host, embedded MSL kernels, and Linux C++ MSL emulator
 * (Sections 6.3, 7.3-7.4, 8.4): fixed-width POD types with zero implicit padding across C11/C++17/MSL. */
#ifndef AMPK_METAL_ABI_H
#define AMPK_METAL_ABI_H
#if defined(__METAL_VERSION__)
typedef uint ampk_u32; typedef ulong ampk_u64; typedef int ampk_i32;
#else
#include <stdint.h>
typedef uint32_t ampk_u32; typedef uint64_t ampk_u64; typedef int32_t ampk_i32;
#endif
#define AMPK_MTL_F_CHECK_FINITE 0x00010000u
#define AMPK_MTL_MAX_REDUCTION (1u << 20)
#define AMPK_MTL_MAX_HEAD_DIM 256u
#define AMPK_MTL_PIPELINE_COUNT 12u
enum { AMPK_MTL_BUF_SLAB = 0, AMPK_MTL_BUF_WSPAN = 1, AMPK_MTL_BUF_AUXSPAN = 2, AMPK_MTL_BUF_ARGS = 3 };
enum {
    AMPK_MTL_PROBE_CONTRACT = 0, AMPK_MTL_PROBE_DIV_BATCH = 1, AMPK_MTL_PROBE_SQRT_BATCH = 2,
    AMPK_MTL_PROBE_SQRT_RANGE = 3, AMPK_MTL_PROBE_SUBNORMAL = 4, AMPK_MTL_PROBE_FAULT = 5,
    AMPK_MTL_PROBE_FTZ_PARAMS = 6, AMPK_MTL_PROBE_FLOAT_RT = 7, AMPK_MTL_PROBE_PRIMS = 8
};
enum {
    AMPK_MTL_PIPE_EMBED = 0, AMPK_MTL_PIPE_NORM = 1, AMPK_MTL_PIPE_HEAD_RMSNORM = 2, AMPK_MTL_PIPE_QUANT_A8 = 3,
    AMPK_MTL_PIPE_MATMUL_DECODE = 4, AMPK_MTL_PIPE_MATMUL_PREFILL = 5, AMPK_MTL_PIPE_ELEM = 6, AMPK_MTL_PIPE_ROPE = 7,
    AMPK_MTL_PIPE_KV_WRITE = 8, AMPK_MTL_PIPE_ATTN = 9, AMPK_MTL_PIPE_ARGMAX = 10, AMPK_MTL_PIPE_PROBE_MATH = 11
};
/* 64-byte control block in Region 0 of slab (buffer 0); status set via atomic CAS from 0. */
typedef struct { ampk_u32 status, argmax_idx; float argmax_val; ampk_u32 reserved[13]; } ampk_mtl_gpu_ctrl;
/* 144-byte POD op argument block passed at buffer(3) for every STEP kernel and argmax. */
typedef struct {
    ampk_u64 status_off, in0_off, in1_off, out_off, wq_off, ws_off, aux_off, kv_base_off, kv_side_stride, kv_head_stride;
    ampk_u32 in0_stride, in1_stride, out_stride, op, flags, n_rows, pos, dim0, dim1, dim2, dt, layout, kv_row_bytes;
    float f0; ampk_u32 pad0, pad1;
} ampk_mtl_op_args;
/* 32-byte POD probe argument block passed to ampk_k_probe_math at buffer(3). */
typedef struct { ampk_u32 mode, count, base, fault_tg, fault_lane, fault_code, pad0, pad1; } ampk_mtl_probe_args;
#if defined(__cplusplus)
static_assert(sizeof(ampk_mtl_gpu_ctrl) == 64u && sizeof(ampk_mtl_op_args) == 144u && sizeof(ampk_mtl_probe_args) == 32u, "ampk_mtl POD ABI sizes");
#elif !defined(__METAL_VERSION__)
_Static_assert(sizeof(ampk_mtl_gpu_ctrl) == 64u && sizeof(ampk_mtl_op_args) == 144u && sizeof(ampk_mtl_probe_args) == 32u, "ampk_mtl POD ABI sizes");
#endif
#endif /* AMPK_METAL_ABI_H */
