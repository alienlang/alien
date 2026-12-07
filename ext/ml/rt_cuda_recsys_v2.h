#ifndef ALIEN_ML_RT_CUDA_RECSYS_V2_H
#define ALIEN_ML_RT_CUDA_RECSYS_V2_H

#include "rt_common.h"

/* -------------------------------------------------------------------------
 * Built-in PTX 7.0 Mixed-Precision (bf16/f16) RecSys v2 Kernels
 * Targets: sm_80 (Ampere A100) & sm_90 (Hopper H100), 0 register spills
 *
 * All kernels are 100% stream-ordered, CUDA-Graph-capturable, and use full
 * 64-bit u64 byte offsets for multi-GB (>4 GiB) mega-scale embedding tables:
 *   1. TBE_FWD_BF16 / TBE_FWD_F16: 128-bit ld.global.v4.u32 / st.global.v4.u32
 *      vectorized Table-Batched EmbeddingBag Forward (8 halfs/thread, FP32
 *      accumulation, multi-bag warp packing, plus scalar fallback for D%8!=0)
 *   2. TBE_BWD_ADAGRAD_BF16 / TBE_BWD_ADAGRAD_F16: Deadlock-free 2-pass sparse
 *      active-row dedup + exact FP32-accumulated RowWiseAdagrad update directly
 *      on bf16/f16 tables with 64-bit u64 byte offsets
 *   3. DLRM_INTERACT_FWD_BF16 / BWD_BF16: Shared-memory-cached upper-triangular
 *      dot-interaction forward & fused backward in bf16 with FP32 accumulation
 *   4. BIAS_RELU_FWD_BF16 (alias BIAS_RELU_BF16) / RELU_BIAS_BWD_BF16:
 *      Fused MLP bias+ReLU forward and grad+dbias reduce in bf16 (FP32 accum)
 *   5. GEMM_INTO_BF16: Tensor Core cublasGemmEx (bf16/f16 inputs, FP32 accum,
 *      bf16/f16 or f32 output, CUDA-Graph-capturable)
 *   6. BCE_FWD_BWD_BF16, ADAM_STEP_BF16, COPY_2D_TO_3D_BF16, COPY_3D_TO_2D_BF16,
 *      COPY_2D_SLICE_BF16, UNPACK_SHARDED_BF16: Zero-cast end-to-end mixed-
 *      precision DLRM & 2-GPU NCCL sharded embedding helpers
 * ------------------------------------------------------------------------- */

static const char RT_CUDA_RECSYS_V2_PTX[] =
    ".version 7.0\n"
    ".target sm_80\n"
    ".address_size 64\n"
    "\n"
    /* 1a. Vectorized TBE Forward BF16: 128-bit ld.global.v4.u32 (8 bf16/thread), 64-bit u64 offsets.
     * All four forward kernels clamp bags to 0 <= start <= end <= nnz, give a table no rows unless
     * row_off <= next_off <= total_rows (as the f32 TBE does), and skip indices outside their table. */
    ".visible .entry alien_v2_tbe_fwd_bf16_vec(\n"
    "  .param .u64 p_tables, .param .u64 p_row_offs, .param .u64 p_indices,\n"
    "  .param .u64 p_offsets, .param .u64 p_out,\n"
    "  .param .s32 p_B, .param .s32 p_T, .param .s32 p_D,\n"
    "  .param .s32 p_out_F, .param .s32 p_out_f_off, .param .s32 p_mode_mean,\n"
    "  .param .u64 p_total_rows, .param .s32 p_nnz_cap\n"
    ") {\n"
    "  .reg .pred %p<6>;\n"
    "  .reg .s32 %r<18>;\n"
    "  .reg .b32 %b<8>;\n"
    "  .reg .u64 %rd<21>;\n"
    "  .reg .f32 %f<12>;\n"
    "  ld.param.u64 %rd0, [p_tables]; ld.param.u64 %rd1, [p_row_offs];\n"
    "  ld.param.u64 %rd2, [p_indices]; ld.param.u64 %rd3, [p_offsets]; ld.param.u64 %rd4, [p_out];\n"
    "  ld.param.s32 %r0, [p_B]; ld.param.s32 %r1, [p_T]; ld.param.s32 %r2, [p_D];\n"
    "  ld.param.s32 %r3, [p_out_F]; ld.param.s32 %r4, [p_out_f_off]; ld.param.s32 %r5, [p_mode_mean];\n"
    "  ld.param.u64 %rd18, [p_total_rows]; ld.param.s32 %r16, [p_nnz_cap];\n"
    "  mov.u32 %r6, %ctaid.x; mov.u32 %r7, %ntid.y; mov.u32 %r8, %tid.y;\n"
    "  mad.lo.s32 %r6, %r6, %r7, %r8;\n"          /* b = ctaid.x * ntid.y + tid.y */
    "  mov.u32 %r7, %ctaid.y;\n"                  /* t = ctaid.y */
    "  mov.u32 %r8, %tid.x;\n"                    /* v = tid.x (0..D/8-1) */
    "  shr.s32 %r9, %r2, 3;\n"                    /* d_vecs = D >> 3 */
    "  setp.ge.s32 %p0, %r6, %r0; setp.ge.s32 %p1, %r7, %r1; setp.ge.s32 %p2, %r8, %r9;\n"
    "  or.pred %p0, %p0, %p1; or.pred %p0, %p0, %p2; @%p0 bra L_END;\n"
    "  mad.lo.s32 %r10, %r7, %r0, %r6;\n"         /* bag_id = t * B + b */
    "  cvt.u64.s32 %rd5, %r10; shl.b64 %rd6, %rd5, 2; add.u64 %rd7, %rd3, %rd6;\n"
    "  ld.global.s32 %r11, [%rd7]; ld.global.s32 %r12, [%rd7 + 4];\n" /* start, end */
    "  max.s32 %r12, %r12, 0; min.s32 %r12, %r12, %r16; max.s32 %r11, %r11, 0; min.s32 %r11, %r11, %r12;\n" /* 0 <= start <= end <= nnz */
    "  cvt.u64.s32 %rd8, %r7; shl.b64 %rd9, %rd8, 3; add.u64 %rd10, %rd1, %rd9;\n"
    "  ld.global.u64 %rd11, [%rd10];\n"           /* row_off (u64) */
    "  mov.u64 %rd19, %rd18; add.s32 %r17, %r7, 1; setp.lt.s32 %p4, %r17, %r1; @%p4 ld.global.u64 %rd19, [%rd10 + 8];\n"
    "  setp.le.u64 %p4, %rd19, %rd18; setp.le.and.u64 %p4, %rd11, %rd19, %p4;\n" /* row_off <= next_off <= total_rows */
    "  sub.u64 %rd19, %rd19, %rd11; @!%p4 mov.u64 %rd19, 0;\n" /* rows in table t (0 when row_offs is malformed) */
    "  cvt.u64.s32 %rd12, %r2; shl.b64 %rd12, %rd12, 1;\n" /* row_bytes = (u64)D * 2 */
    "  cvt.u64.s32 %rd13, %r8; shl.b64 %rd13, %rd13, 4;\n" /* lane_bytes = (u64)v * 16 */
    "  mad.lo.u64 %rd14, %rd11, %rd12, %rd13; add.u64 %rd14, %rd0, %rd14;\n" /* tables_base_lane */
    "  mov.f32 %f0, 0.0; mov.f32 %f1, 0.0; mov.f32 %f2, 0.0; mov.f32 %f3, 0.0;\n"
    "  mov.f32 %f4, 0.0; mov.f32 %f5, 0.0; mov.f32 %f6, 0.0; mov.f32 %f7, 0.0;\n"
    "  mov.s32 %r13, %r11;\n"
    "L_LOOP:\n"
    "  setp.ge.s32 %p1, %r13, %r12; @%p1 bra L_DONE;\n"
    "  cvt.u64.s32 %rd5, %r13; shl.b64 %rd6, %rd5, 2; add.u64 %rd7, %rd2, %rd6;\n"
    "  ld.global.s32 %r14, [%rd7]; cvt.u64.s32 %rd15, %r14; setp.lt.u64 %p4, %rd15, %rd19;\n"
    "  add.u64 %rd20, %rd15, %rd11; setp.lt.u64 %p5, %rd20, %rd18; and.pred %p4, %p4, %p5;\n"
    "  @!%p4 bra L_SKIP;\n" /* skip indices outside their table */
    "  mad.lo.u64 %rd16, %rd15, %rd12, %rd14;\n"  /* 64-bit u64 byte address */
    "  ld.global.v4.u32 {%b0, %b1, %b2, %b3}, [%rd16];\n"
    "  shl.b32 %b4, %b0, 16; mov.b32 %f8, %b4; add.f32 %f0, %f0, %f8;\n"
    "  and.b32 %b5, %b0, 0xffff0000; mov.b32 %f9, %b5; add.f32 %f1, %f1, %f9;\n"
    "  shl.b32 %b4, %b1, 16; mov.b32 %f8, %b4; add.f32 %f2, %f2, %f8;\n"
    "  and.b32 %b5, %b1, 0xffff0000; mov.b32 %f9, %b5; add.f32 %f3, %f3, %f9;\n"
    "  shl.b32 %b4, %b2, 16; mov.b32 %f8, %b4; add.f32 %f4, %f4, %f8;\n"
    "  and.b32 %b5, %b2, 0xffff0000; mov.b32 %f9, %b5; add.f32 %f5, %f5, %f9;\n"
    "  shl.b32 %b4, %b3, 16; mov.b32 %f8, %b4; add.f32 %f6, %f6, %f8;\n"
    "  and.b32 %b5, %b3, 0xffff0000; mov.b32 %f9, %b5; add.f32 %f7, %f7, %f9;\n"
    "L_SKIP:\n"
    "  add.s32 %r13, %r13, 1; bra L_LOOP;\n"
    "L_DONE:\n"
    "  setp.ne.s32 %p2, %r5, 0; @!%p2 bra L_STORE;\n"
    "  sub.s32 %r13, %r12, %r11; setp.le.s32 %p3, %r13, 0; @%p3 bra L_STORE;\n"
    "  cvt.rn.f32.s32 %f10, %r13; rcp.rn.f32 %f11, %f10;\n"
    "  mul.f32 %f0, %f0, %f11; mul.f32 %f1, %f1, %f11;\n"
    "  mul.f32 %f2, %f2, %f11; mul.f32 %f3, %f3, %f11;\n"
    "  mul.f32 %f4, %f4, %f11; mul.f32 %f5, %f5, %f11;\n"
    "  mul.f32 %f6, %f6, %f11; mul.f32 %f7, %f7, %f11;\n"
    "L_STORE:\n"
    "  cvt.rn.bf16x2.f32 %b0, %f1, %f0;\n"
    "  cvt.rn.bf16x2.f32 %b1, %f3, %f2;\n"
    "  cvt.rn.bf16x2.f32 %b2, %f5, %f4;\n"
    "  cvt.rn.bf16x2.f32 %b3, %f7, %f6;\n"
    "  add.s32 %r15, %r7, %r4; cvt.u64.s32 %rd5, %r6; cvt.u64.s32 %rd6, %r3; cvt.u64.s32 %rd7, %r15;\n"
    "  mad.lo.u64 %rd17, %rd5, %rd6, %rd7;\n"
    "  mad.lo.u64 %rd17, %rd17, %rd12, %rd13; add.u64 %rd17, %rd4, %rd17;\n"
    "  st.global.v4.u32 [%rd17], {%b0, %b1, %b2, %b3};\n"
    "L_END: ret;\n"
    "}\n"
    /* 1b. Scalar fallback TBE Forward BF16 (handles arbitrary D, 64-bit u64 offsets) */
    ".visible .entry alien_v2_tbe_fwd_bf16_scalar(\n"
    "  .param .u64 p_tables, .param .u64 p_row_offs, .param .u64 p_indices,\n"
    "  .param .u64 p_offsets, .param .u64 p_out,\n"
    "  .param .s32 p_B, .param .s32 p_T, .param .s32 p_D,\n"
    "  .param .s32 p_out_F, .param .s32 p_out_f_off, .param .s32 p_mode_mean,\n"
    "  .param .u64 p_total_rows, .param .s32 p_nnz_cap\n"
    ") {\n"
    "  .reg .pred %p<6>; .reg .s32 %r<17>; .reg .u32 %u<3>; .reg .u16 %hu<2>; .reg .b16 %hb<2>;\n"
    "  .reg .u64 %rd<18>; .reg .f32 %f<4>;\n"
    "  ld.param.u64 %rd0, [p_tables]; ld.param.u64 %rd1, [p_row_offs];\n"
    "  ld.param.u64 %rd2, [p_indices]; ld.param.u64 %rd3, [p_offsets]; ld.param.u64 %rd4, [p_out];\n"
    "  ld.param.s32 %r0, [p_B]; ld.param.s32 %r1, [p_T]; ld.param.s32 %r2, [p_D];\n"
    "  ld.param.s32 %r3, [p_out_F]; ld.param.s32 %r4, [p_out_f_off]; ld.param.s32 %r5, [p_mode_mean];\n"
    "  ld.param.u64 %rd16, [p_total_rows]; ld.param.s32 %r15, [p_nnz_cap];\n"
    "  mov.u32 %r6, %ctaid.x; mov.u32 %r7, %ctaid.y; mov.u32 %r8, %tid.x;\n"
    "  setp.ge.s32 %p0, %r6, %r0; setp.ge.s32 %p1, %r7, %r1; setp.ge.s32 %p2, %r8, %r2;\n"
    "  or.pred %p0, %p0, %p1; or.pred %p0, %p0, %p2; @%p0 bra L_END;\n"
    "  mad.lo.s32 %r9, %r7, %r0, %r6;\n"
    "  cvt.u64.s32 %rd5, %r9; shl.b64 %rd6, %rd5, 2; add.u64 %rd7, %rd3, %rd6;\n"
    "  ld.global.s32 %r10, [%rd7]; ld.global.s32 %r11, [%rd7 + 4];\n"
    "  max.s32 %r11, %r11, 0; min.s32 %r11, %r11, %r15; max.s32 %r10, %r10, 0; min.s32 %r10, %r10, %r11;\n"
    "  cvt.u64.s32 %rd8, %r7; shl.b64 %rd9, %rd8, 3; add.u64 %rd10, %rd1, %rd9;\n"
    "  ld.global.u64 %rd11, [%rd10];\n"
    "  mov.u64 %rd17, %rd16; add.s32 %r16, %r7, 1; setp.lt.s32 %p4, %r16, %r1; @%p4 ld.global.u64 %rd17, [%rd10 + 8];\n"
    "  setp.le.u64 %p4, %rd17, %rd16; setp.le.and.u64 %p4, %rd11, %rd17, %p4;\n"
    "  sub.u64 %rd17, %rd17, %rd11; @!%p4 mov.u64 %rd17, 0;\n"
    "  cvt.u64.s32 %rd12, %r2; cvt.u64.s32 %rd13, %r8;\n"
    "  mov.f32 %f0, 0.0; mov.s32 %r12, %r10;\n"
    "L_LOOP:\n"
    "  setp.ge.s32 %p1, %r12, %r11; @%p1 bra L_DONE;\n"
    "  cvt.u64.s32 %rd5, %r12; shl.b64 %rd6, %rd5, 2; add.u64 %rd7, %rd2, %rd6;\n"
    "  ld.global.s32 %r13, [%rd7]; cvt.u64.s32 %rd5, %r13; setp.lt.u64 %p4, %rd5, %rd17; add.u64 %rd5, %rd5, %rd11;\n"
    "  setp.lt.u64 %p5, %rd5, %rd16; and.pred %p4, %p4, %p5; @!%p4 bra L_SKIP;\n"
    "  mad.lo.u64 %rd5, %rd5, %rd12, %rd13; shl.b64 %rd6, %rd5, 1; add.u64 %rd7, %rd0, %rd6;\n"
    "  ld.global.u16 %hu0, [%rd7]; cvt.u32.u16 %u0, %hu0; shl.b32 %u1, %u0, 16; mov.b32 %f1, %u1;\n"
    "  add.f32 %f0, %f0, %f1;\n"
    "L_SKIP:\n"
    "  add.s32 %r12, %r12, 1; bra L_LOOP;\n"
    "L_DONE:\n"
    "  setp.ne.s32 %p2, %r5, 0; @!%p2 bra L_STORE;\n"
    "  sub.s32 %r12, %r11, %r10; setp.le.s32 %p3, %r12, 0; @%p3 bra L_STORE;\n"
    "  cvt.rn.f32.s32 %f2, %r12; div.rn.f32 %f0, %f0, %f2;\n"
    "L_STORE:\n"
    "  cvt.rn.bf16.f32 %hb0, %f0;\n"
    "  add.s32 %r14, %r7, %r4; cvt.u64.s32 %rd5, %r6; cvt.u64.s32 %rd6, %r3; cvt.u64.s32 %rd7, %r14;\n"
    "  mad.lo.u64 %rd5, %rd5, %rd6, %rd7; mad.lo.u64 %rd5, %rd5, %rd12, %rd13;\n"
    "  shl.b64 %rd6, %rd5, 1; add.u64 %rd7, %rd4, %rd6; st.global.u16 [%rd7], %hb0;\n"
    "L_END: ret;\n"
    "}\n"
    /* 1c. Vectorized TBE Forward F16: 128-bit ld.global.v4.u32 (8 f16/thread), 64-bit u64 offsets */
    ".visible .entry alien_v2_tbe_fwd_f16_vec(\n"
    "  .param .u64 p_tables, .param .u64 p_row_offs, .param .u64 p_indices,\n"
    "  .param .u64 p_offsets, .param .u64 p_out,\n"
    "  .param .s32 p_B, .param .s32 p_T, .param .s32 p_D,\n"
    "  .param .s32 p_out_F, .param .s32 p_out_f_off, .param .s32 p_mode_mean,\n"
    "  .param .u64 p_total_rows, .param .s32 p_nnz_cap\n"
    ") {\n"
    "  .reg .pred %p<6>;\n"
    "  .reg .s32 %r<18>;\n"
    "  .reg .b32 %b<4>;\n"
    "  .reg .b16 %h<2>;\n"
    "  .reg .u64 %rd<21>;\n"
    "  .reg .f32 %f<12>;\n"
    "  ld.param.u64 %rd0, [p_tables]; ld.param.u64 %rd1, [p_row_offs];\n"
    "  ld.param.u64 %rd2, [p_indices]; ld.param.u64 %rd3, [p_offsets]; ld.param.u64 %rd4, [p_out];\n"
    "  ld.param.s32 %r0, [p_B]; ld.param.s32 %r1, [p_T]; ld.param.s32 %r2, [p_D];\n"
    "  ld.param.s32 %r3, [p_out_F]; ld.param.s32 %r4, [p_out_f_off]; ld.param.s32 %r5, [p_mode_mean];\n"
    "  ld.param.u64 %rd18, [p_total_rows]; ld.param.s32 %r16, [p_nnz_cap];\n"
    "  mov.u32 %r6, %ctaid.x; mov.u32 %r7, %ntid.y; mov.u32 %r8, %tid.y;\n"
    "  mad.lo.s32 %r6, %r6, %r7, %r8;\n"
    "  mov.u32 %r7, %ctaid.y; mov.u32 %r8, %tid.x; shr.s32 %r9, %r2, 3;\n"
    "  setp.ge.s32 %p0, %r6, %r0; setp.ge.s32 %p1, %r7, %r1; setp.ge.s32 %p2, %r8, %r9;\n"
    "  or.pred %p0, %p0, %p1; or.pred %p0, %p0, %p2; @%p0 bra L_END;\n"
    "  mad.lo.s32 %r10, %r7, %r0, %r6;\n"
    "  cvt.u64.s32 %rd5, %r10; shl.b64 %rd6, %rd5, 2; add.u64 %rd7, %rd3, %rd6;\n"
    "  ld.global.s32 %r11, [%rd7]; ld.global.s32 %r12, [%rd7 + 4];\n"
    "  max.s32 %r12, %r12, 0; min.s32 %r12, %r12, %r16; max.s32 %r11, %r11, 0; min.s32 %r11, %r11, %r12;\n" /* 0 <= start <= end <= nnz */
    "  cvt.u64.s32 %rd8, %r7; shl.b64 %rd9, %rd8, 3; add.u64 %rd10, %rd1, %rd9;\n"
    "  ld.global.u64 %rd11, [%rd10];\n"
    "  mov.u64 %rd19, %rd18; add.s32 %r17, %r7, 1; setp.lt.s32 %p4, %r17, %r1; @%p4 ld.global.u64 %rd19, [%rd10 + 8];\n"
    "  setp.le.u64 %p4, %rd19, %rd18; setp.le.and.u64 %p4, %rd11, %rd19, %p4;\n" /* row_off <= next_off <= total_rows */
    "  sub.u64 %rd19, %rd19, %rd11; @!%p4 mov.u64 %rd19, 0;\n" /* rows in table t */
    "  cvt.u64.s32 %rd12, %r2; shl.b64 %rd12, %rd12, 1;\n"
    "  cvt.u64.s32 %rd13, %r8; shl.b64 %rd13, %rd13, 4;\n"
    "  mad.lo.u64 %rd14, %rd11, %rd12, %rd13; add.u64 %rd14, %rd0, %rd14;\n"
    "  mov.f32 %f0, 0.0; mov.f32 %f1, 0.0; mov.f32 %f2, 0.0; mov.f32 %f3, 0.0;\n"
    "  mov.f32 %f4, 0.0; mov.f32 %f5, 0.0; mov.f32 %f6, 0.0; mov.f32 %f7, 0.0;\n"
    "  mov.s32 %r13, %r11;\n"
    "L_LOOP:\n"
    "  setp.ge.s32 %p1, %r13, %r12; @%p1 bra L_DONE;\n"
    "  cvt.u64.s32 %rd5, %r13; shl.b64 %rd6, %rd5, 2; add.u64 %rd7, %rd2, %rd6;\n"
    "  ld.global.s32 %r14, [%rd7]; cvt.u64.s32 %rd15, %r14; setp.lt.u64 %p4, %rd15, %rd19;\n"
    "  add.u64 %rd20, %rd15, %rd11; setp.lt.u64 %p5, %rd20, %rd18; and.pred %p4, %p4, %p5;\n"
    "  @!%p4 bra L_SKIP;\n" /* skip indices outside their table */
    "  mad.lo.u64 %rd16, %rd15, %rd12, %rd14;\n"
    "  ld.global.v4.u32 {%b0, %b1, %b2, %b3}, [%rd16];\n"
    "  mov.b32 {%h0, %h1}, %b0; cvt.f32.f16 %f8, %h0; cvt.f32.f16 %f9, %h1; add.f32 %f0, %f0, %f8; add.f32 %f1, %f1, %f9;\n"
    "  mov.b32 {%h0, %h1}, %b1; cvt.f32.f16 %f8, %h0; cvt.f32.f16 %f9, %h1; add.f32 %f2, %f2, %f8; add.f32 %f3, %f3, %f9;\n"
    "  mov.b32 {%h0, %h1}, %b2; cvt.f32.f16 %f8, %h0; cvt.f32.f16 %f9, %h1; add.f32 %f4, %f4, %f8; add.f32 %f5, %f5, %f9;\n"
    "  mov.b32 {%h0, %h1}, %b3; cvt.f32.f16 %f8, %h0; cvt.f32.f16 %f9, %h1; add.f32 %f6, %f6, %f8; add.f32 %f7, %f7, %f9;\n"
    "L_SKIP:\n"
    "  add.s32 %r13, %r13, 1; bra L_LOOP;\n"
    "L_DONE:\n"
    "  setp.ne.s32 %p2, %r5, 0; @!%p2 bra L_STORE;\n"
    "  sub.s32 %r13, %r12, %r11; setp.le.s32 %p3, %r13, 0; @%p3 bra L_STORE;\n"
    "  cvt.rn.f32.s32 %f10, %r13; rcp.rn.f32 %f11, %f10;\n"
    "  mul.f32 %f0, %f0, %f11; mul.f32 %f1, %f1, %f11;\n"
    "  mul.f32 %f2, %f2, %f11; mul.f32 %f3, %f3, %f11;\n"
    "  mul.f32 %f4, %f4, %f11; mul.f32 %f5, %f5, %f11;\n"
    "  mul.f32 %f6, %f6, %f11; mul.f32 %f7, %f7, %f11;\n"
    "L_STORE:\n"
    "  cvt.rn.f16.f32 %h0, %f0; cvt.rn.f16.f32 %h1, %f1; mov.b32 %b0, {%h0, %h1};\n"
    "  cvt.rn.f16.f32 %h0, %f2; cvt.rn.f16.f32 %h1, %f3; mov.b32 %b1, {%h0, %h1};\n"
    "  cvt.rn.f16.f32 %h0, %f4; cvt.rn.f16.f32 %h1, %f5; mov.b32 %b2, {%h0, %h1};\n"
    "  cvt.rn.f16.f32 %h0, %f6; cvt.rn.f16.f32 %h1, %f7; mov.b32 %b3, {%h0, %h1};\n"
    "  add.s32 %r15, %r7, %r4; cvt.u64.s32 %rd5, %r6; cvt.u64.s32 %rd6, %r3; cvt.u64.s32 %rd7, %r15;\n"
    "  mad.lo.u64 %rd17, %rd5, %rd6, %rd7;\n"
    "  mad.lo.u64 %rd17, %rd17, %rd12, %rd13; add.u64 %rd17, %rd4, %rd17;\n"
    "  st.global.v4.u32 [%rd17], {%b0, %b1, %b2, %b3};\n"
    "L_END: ret;\n"
    "}\n"
    /* 1d. Scalar fallback TBE Forward F16 (handles arbitrary D, 64-bit u64 offsets) */
    ".visible .entry alien_v2_tbe_fwd_f16_scalar(\n"
    "  .param .u64 p_tables, .param .u64 p_row_offs, .param .u64 p_indices,\n"
    "  .param .u64 p_offsets, .param .u64 p_out,\n"
    "  .param .s32 p_B, .param .s32 p_T, .param .s32 p_D,\n"
    "  .param .s32 p_out_F, .param .s32 p_out_f_off, .param .s32 p_mode_mean,\n"
    "  .param .u64 p_total_rows, .param .s32 p_nnz_cap\n"
    ") {\n"
    "  .reg .pred %p<6>; .reg .s32 %r<17>; .reg .b16 %h<2>; .reg .u64 %rd<18>; .reg .f32 %f<4>;\n"
    "  ld.param.u64 %rd0, [p_tables]; ld.param.u64 %rd1, [p_row_offs];\n"
    "  ld.param.u64 %rd2, [p_indices]; ld.param.u64 %rd3, [p_offsets]; ld.param.u64 %rd4, [p_out];\n"
    "  ld.param.s32 %r0, [p_B]; ld.param.s32 %r1, [p_T]; ld.param.s32 %r2, [p_D];\n"
    "  ld.param.s32 %r3, [p_out_F]; ld.param.s32 %r4, [p_out_f_off]; ld.param.s32 %r5, [p_mode_mean];\n"
    "  ld.param.u64 %rd16, [p_total_rows]; ld.param.s32 %r15, [p_nnz_cap];\n"
    "  mov.u32 %r6, %ctaid.x; mov.u32 %r7, %ctaid.y; mov.u32 %r8, %tid.x;\n"
    "  setp.ge.s32 %p0, %r6, %r0; setp.ge.s32 %p1, %r7, %r1; setp.ge.s32 %p2, %r8, %r2;\n"
    "  or.pred %p0, %p0, %p1; or.pred %p0, %p0, %p2; @%p0 bra L_END;\n"
    "  mad.lo.s32 %r9, %r7, %r0, %r6;\n"
    "  cvt.u64.s32 %rd5, %r9; shl.b64 %rd6, %rd5, 2; add.u64 %rd7, %rd3, %rd6;\n"
    "  ld.global.s32 %r10, [%rd7]; ld.global.s32 %r11, [%rd7 + 4];\n"
    "  max.s32 %r11, %r11, 0; min.s32 %r11, %r11, %r15; max.s32 %r10, %r10, 0; min.s32 %r10, %r10, %r11;\n"
    "  cvt.u64.s32 %rd8, %r7; shl.b64 %rd9, %rd8, 3; add.u64 %rd10, %rd1, %rd9;\n"
    "  ld.global.u64 %rd11, [%rd10];\n"
    "  mov.u64 %rd17, %rd16; add.s32 %r16, %r7, 1; setp.lt.s32 %p4, %r16, %r1; @%p4 ld.global.u64 %rd17, [%rd10 + 8];\n"
    "  setp.le.u64 %p4, %rd17, %rd16; setp.le.and.u64 %p4, %rd11, %rd17, %p4;\n"
    "  sub.u64 %rd17, %rd17, %rd11; @!%p4 mov.u64 %rd17, 0;\n"
    "  cvt.u64.s32 %rd12, %r2; cvt.u64.s32 %rd13, %r8;\n"
    "  mov.f32 %f0, 0.0; mov.s32 %r12, %r10;\n"
    "L_LOOP:\n"
    "  setp.ge.s32 %p1, %r12, %r11; @%p1 bra L_DONE;\n"
    "  cvt.u64.s32 %rd5, %r12; shl.b64 %rd6, %rd5, 2; add.u64 %rd7, %rd2, %rd6;\n"
    "  ld.global.s32 %r13, [%rd7]; cvt.u64.s32 %rd5, %r13; setp.lt.u64 %p4, %rd5, %rd17; add.u64 %rd5, %rd5, %rd11;\n"
    "  setp.lt.u64 %p5, %rd5, %rd16; and.pred %p4, %p4, %p5; @!%p4 bra L_SKIP;\n"
    "  mad.lo.u64 %rd5, %rd5, %rd12, %rd13; shl.b64 %rd6, %rd5, 1; add.u64 %rd7, %rd0, %rd6;\n"
    "  ld.global.u16 %h0, [%rd7]; cvt.f32.f16 %f1, %h0;\n"
    "  add.f32 %f0, %f0, %f1;\n"
    "L_SKIP:\n"
    "  add.s32 %r12, %r12, 1; bra L_LOOP;\n"
    "L_DONE:\n"
    "  setp.ne.s32 %p2, %r5, 0; @!%p2 bra L_STORE;\n"
    "  sub.s32 %r12, %r11, %r10; setp.le.s32 %p3, %r12, 0; @%p3 bra L_STORE;\n"
    "  cvt.rn.f32.s32 %f2, %r12; div.rn.f32 %f0, %f0, %f2;\n"
    "L_STORE:\n"
    "  cvt.rn.f16.f32 %h0, %f0;\n"
    "  add.s32 %r14, %r7, %r4; cvt.u64.s32 %rd5, %r6; cvt.u64.s32 %rd6, %r3; cvt.u64.s32 %rd7, %r14;\n"
    "  mad.lo.u64 %rd5, %rd5, %rd6, %rd7; mad.lo.u64 %rd5, %rd5, %rd12, %rd13;\n"
    "  shl.b64 %rd6, %rd5, 1; add.u64 %rd7, %rd4, %rd6; st.global.u16 [%rd7], %h0;\n"
    "L_END: ret;\n"
    "}\n"
    /* 2a. Clear active-row hash table */
    ".visible .entry alien_v2_tbe_ht_clear(\n"
    "  .param .u64 p_ht_keys, .param .u64 p_ht_slots, .param .u64 p_active_cnt, .param .s32 p_cap\n"
    ") {\n"
    "  .reg .pred %p<2>; .reg .s32 %r<6>; .reg .u64 %rd<6>;\n"
    "  ld.param.u64 %rd0, [p_ht_keys]; ld.param.u64 %rd1, [p_ht_slots];\n"
    "  ld.param.u64 %rd2, [p_active_cnt]; ld.param.s32 %r0, [p_cap];\n"
    "  mov.u32 %r1, %ctaid.x; mov.u32 %r2, %ntid.x; mov.u32 %r3, %tid.x;\n"
    "  mad.lo.s32 %r4, %r1, %r2, %r3; setp.ge.s32 %p0, %r4, %r0; @%p0 bra L_END;\n"
    "  setp.eq.s32 %p1, %r4, 0; @%p1 st.global.s32 [%rd2], 0;\n"
    "  cvt.u64.s32 %rd3, %r4; shl.b64 %rd4, %rd3, 2;\n"
    "  add.u64 %rd5, %rd0, %rd4; st.global.s32 [%rd5], -1;\n"
    "  add.u64 %rd5, %rd1, %rd4; st.global.s32 [%rd5], -1;\n"
    "L_END: ret;\n"
    "}\n"
    /* 2b-1. Deadlock-free Pass 1: Warp-parallel CAS-insert (16 threads/bag x 8 bags/blk = 128 threads).
     * Bags are clamped to 0 <= start <= end <= nnz and walked with a u64 lane index (an s32
     * start + tid.x or k += 16 wrapped negative near 2^31), a table gets no rows unless
     * row_off <= next_off <= total_rows, indices outside their table are skipped, and the probe
     * count (<= ht_cap) and active slots (< max_active) are capped, as in the f32 TBE (rt_cuda_recsys.h). */
    ".visible .entry alien_v2_tbe_dedup_insert(\n"
    "  .param .u64 p_row_offs, .param .u64 p_indices, .param .u64 p_offsets,\n"
    "  .param .u64 p_ht_keys, .param .u64 p_ht_slots, .param .u64 p_active_rows,\n"
    "  .param .u64 p_active_cnt, .param .s32 p_B, .param .s32 p_T, .param .s32 p_mask,\n"
    "  .param .u64 p_total_rows, .param .s32 p_nnz_cap, .param .s32 p_max_active\n"
    ") {\n"
    "  .reg .pred %p<7>; .reg .s32 %r<25>; .reg .u32 %u<4>; .reg .u64 %rd<21>;\n"
    "  ld.param.u64 %rd0, [p_row_offs]; ld.param.u64 %rd1, [p_indices]; ld.param.u64 %rd2, [p_offsets];\n"
    "  ld.param.u64 %rd3, [p_ht_keys]; ld.param.u64 %rd4, [p_ht_slots];\n"
    "  ld.param.u64 %rd5, [p_active_rows]; ld.param.u64 %rd6, [p_active_cnt];\n"
    "  ld.param.s32 %r0, [p_B]; ld.param.s32 %r1, [p_T]; ld.param.s32 %r2, [p_mask];\n"
    "  ld.param.u64 %rd15, [p_total_rows]; ld.param.s32 %r18, [p_nnz_cap];\n"
    "  ld.param.s32 %r19, [p_max_active]; add.s32 %r22, %r2, 1;\n"
    "  mov.u32 %r3, %ctaid.x; mov.u32 %r4, %ntid.y; mov.u32 %r5, %tid.y;\n"
    "  mov.u32 %r20, %tid.x; mov.u32 %r21, %ntid.x;\n"
    "  mad.lo.s32 %r6, %r3, %r4, %r5; mul.lo.s32 %r7, %r0, %r1; setp.ge.s32 %p0, %r6, %r7; @%p0 bra L_END;\n"
    "  div.s32 %r8, %r6, %r0;\n"
    "  cvt.u64.s32 %rd8, %r8; shl.b64 %rd9, %rd8, 3; add.u64 %rd10, %rd0, %rd9;\n"
    "  ld.global.u64 %rd11, [%rd10];\n"
    "  mov.u64 %rd16, %rd15; add.s32 %r23, %r8, 1; setp.lt.s32 %p4, %r23, %r1; @%p4 ld.global.u64 %rd16, [%rd10 + 8];\n"
    "  setp.le.u64 %p4, %rd16, %rd15; setp.le.and.u64 %p4, %rd11, %rd16, %p4;\n" /* row_off <= next_off <= total_rows */
    "  sub.u64 %rd16, %rd16, %rd11; @!%p4 mov.u64 %rd16, 0;\n" /* rows in table t */
    "  cvt.u64.s32 %rd8, %r6; shl.b64 %rd9, %rd8, 2; add.u64 %rd10, %rd2, %rd9;\n"
    "  ld.global.s32 %r10, [%rd10]; ld.global.s32 %r11, [%rd10 + 4]; max.s32 %r10, %r10, 0; max.s32 %r11, %r11, 0;\n"
    "  cvt.u64.s32 %rd18, %r10; cvt.u64.s32 %rd19, %r11; cvt.u64.s32 %rd20, %r18;\n"
    "  min.u64 %rd19, %rd19, %rd20; min.u64 %rd18, %rd18, %rd19;\n" /* 0 <= start <= end <= nnz (u64) */
    "  cvt.u64.u32 %rd20, %r20; add.u64 %rd18, %rd18, %rd20; cvt.u64.u32 %rd20, %r21;\n" /* k = start + tid.x */
    "L_K:\n" /* k < end + ntid.x <= 2^31 + 15, so the u64 k never wraps */
    "  setp.ge.u64 %p1, %rd18, %rd19; @%p1 bra L_END;\n"
    "  shl.b64 %rd9, %rd18, 2; add.u64 %rd10, %rd1, %rd9;\n"
    "  ld.global.s32 %r13, [%rd10]; cvt.u64.s32 %rd17, %r13; setp.lt.u64 %p4, %rd17, %rd16;\n"
    "  add.u64 %rd17, %rd17, %rd11; setp.lt.u64 %p5, %rd17, %rd15; and.pred %p4, %p4, %p5;\n"
    "  @!%p4 bra L_NEXT;\n" /* skip indices outside their table */
    "  cvt.s32.u64 %r14, %rd17;\n"
    "  mul.lo.u32 %u0, %r14, 2654435761; shr.u32 %u0, %u0, 3; and.b32 %r15, %u0, %r2; mov.s32 %r24, 0;\n"
    "L_PROBE:\n"
    "  cvt.u64.s32 %rd8, %r15; shl.b64 %rd9, %rd8, 2; add.u64 %rd12, %rd3, %rd9;\n"
    "  atom.global.cas.b32 %r16, [%rd12], -1, %r14;\n"
    "  setp.eq.s32 %p2, %r16, -1; @%p2 bra L_WIN;\n"
    "  setp.eq.s32 %p3, %r16, %r14; @%p3 bra L_NEXT;\n"
    "  add.s32 %r15, %r15, 1; and.b32 %r15, %r15, %r2;\n"
    "  add.s32 %r24, %r24, 1; setp.ge.s32 %p6, %r24, %r22; @%p6 bra L_NEXT; bra L_PROBE;\n"
    "L_WIN:\n"
    "  atom.global.add.s32 %r17, [%rd6], 1; setp.ge.s32 %p6, %r17, %r19; @%p6 bra L_OVF;\n"
    "  cvt.u64.s32 %rd8, %r17; shl.b64 %rd9, %rd8, 2; add.u64 %rd13, %rd5, %rd9;\n"
    "  st.global.s32 [%rd13], %r14;\n"
    "  cvt.u64.s32 %rd8, %r15; shl.b64 %rd9, %rd8, 2; add.u64 %rd14, %rd4, %rd9;\n"
    "  st.global.s32 [%rd14], %r17; bra L_NEXT;\n"
    "L_OVF:\n" /* out of active slots: undo the claim so active_cnt never exceeds max_active */
    "  red.global.add.s32 [%rd6], -1;\n"
    "  cvt.u64.s32 %rd8, %r15; shl.b64 %rd9, %rd8, 2; add.u64 %rd14, %rd4, %rd9; st.global.s32 [%rd14], -1;\n"
    "L_NEXT:\n"
    "  add.u64 %rd18, %rd18, %rd20; bra L_K;\n"
    "L_END: ret;\n"
    "}\n"
    /* 2b-2. Deadlock-free Pass 2: Warp-parallel lookup nnz_slot[k] (16 threads/bag x 8 bags/blk;
     * -1 for an index outside its table or a row without an active slot; bags, tables and the
     * u64 lane index are bounded as in pass 1) */
    ".visible .entry alien_v2_tbe_dedup_lookup(\n"
    "  .param .u64 p_row_offs, .param .u64 p_indices, .param .u64 p_offsets,\n"
    "  .param .u64 p_ht_keys, .param .u64 p_ht_slots, .param .u64 p_nnz_slot,\n"
    "  .param .s32 p_B, .param .s32 p_T, .param .s32 p_mask,\n"
    "  .param .u64 p_total_rows, .param .s32 p_nnz_cap\n"
    ") {\n"
    "  .reg .pred %p<5>; .reg .s32 %r<25>; .reg .u32 %u<4>; .reg .u64 %rd<21>;\n"
    "  ld.param.u64 %rd0, [p_row_offs]; ld.param.u64 %rd1, [p_indices]; ld.param.u64 %rd2, [p_offsets];\n"
    "  ld.param.u64 %rd3, [p_ht_keys]; ld.param.u64 %rd4, [p_ht_slots]; ld.param.u64 %rd5, [p_nnz_slot];\n"
    "  ld.param.s32 %r0, [p_B]; ld.param.s32 %r1, [p_T]; ld.param.s32 %r2, [p_mask];\n"
    "  ld.param.u64 %rd15, [p_total_rows]; ld.param.s32 %r18, [p_nnz_cap]; add.s32 %r22, %r2, 1;\n"
    "  mov.u32 %r3, %ctaid.x; mov.u32 %r4, %ntid.y; mov.u32 %r5, %tid.y;\n"
    "  mov.u32 %r20, %tid.x; mov.u32 %r21, %ntid.x;\n"
    "  mad.lo.s32 %r6, %r3, %r4, %r5; mul.lo.s32 %r7, %r0, %r1; setp.ge.s32 %p0, %r6, %r7; @%p0 bra L_END;\n"
    "  div.s32 %r8, %r6, %r0;\n"
    "  cvt.u64.s32 %rd8, %r8; shl.b64 %rd9, %rd8, 3; add.u64 %rd10, %rd0, %rd9;\n"
    "  ld.global.u64 %rd11, [%rd10];\n"
    "  mov.u64 %rd16, %rd15; add.s32 %r23, %r8, 1; setp.lt.s32 %p3, %r23, %r1; @%p3 ld.global.u64 %rd16, [%rd10 + 8];\n"
    "  setp.le.u64 %p3, %rd16, %rd15; setp.le.and.u64 %p3, %rd11, %rd16, %p3;\n" /* row_off <= next_off <= total_rows */
    "  sub.u64 %rd16, %rd16, %rd11; @!%p3 mov.u64 %rd16, 0;\n" /* rows in table t */
    "  cvt.u64.s32 %rd8, %r6; shl.b64 %rd9, %rd8, 2; add.u64 %rd10, %rd2, %rd9;\n"
    "  ld.global.s32 %r10, [%rd10]; ld.global.s32 %r11, [%rd10 + 4]; max.s32 %r10, %r10, 0; max.s32 %r11, %r11, 0;\n"
    "  cvt.u64.s32 %rd18, %r10; cvt.u64.s32 %rd19, %r11; cvt.u64.s32 %rd20, %r18;\n"
    "  min.u64 %rd19, %rd19, %rd20; min.u64 %rd18, %rd18, %rd19;\n" /* 0 <= start <= end <= nnz (u64) */
    "  cvt.u64.u32 %rd20, %r20; add.u64 %rd18, %rd18, %rd20; cvt.u64.u32 %rd20, %r21;\n" /* k = start + tid.x */
    "L_K:\n"
    "  setp.ge.u64 %p1, %rd18, %rd19; @%p1 bra L_END;\n"
    "  shl.b64 %rd9, %rd18, 2; add.u64 %rd10, %rd1, %rd9; add.u64 %rd14, %rd5, %rd9;\n"
    "  ld.global.s32 %r13, [%rd10]; cvt.u64.s32 %rd17, %r13; setp.lt.u64 %p3, %rd17, %rd16;\n"
    "  add.u64 %rd17, %rd17, %rd11; setp.lt.u64 %p4, %rd17, %rd15; and.pred %p3, %p3, %p4;\n"
    "  @!%p3 bra L_MISS;\n" /* -1: index outside its table */
    "  cvt.s32.u64 %r14, %rd17;\n"
    "  mul.lo.u32 %u0, %r14, 2654435761; shr.u32 %u0, %u0, 3; and.b32 %r15, %u0, %r2; mov.s32 %r24, 0;\n"
    "L_PROBE:\n"
    "  cvt.u64.s32 %rd8, %r15; shl.b64 %rd9, %rd8, 2; add.u64 %rd12, %rd3, %rd9;\n"
    "  ld.global.s32 %r16, [%rd12];\n"
    "  setp.eq.s32 %p2, %r16, %r14; @%p2 bra L_HIT; setp.eq.s32 %p4, %r16, -1; @%p4 bra L_MISS;\n"
    "  add.s32 %r15, %r15, 1; and.b32 %r15, %r15, %r2;\n"
    "  add.s32 %r24, %r24, 1; setp.ge.s32 %p4, %r24, %r22; @%p4 bra L_MISS; bra L_PROBE;\n"
    "L_HIT:\n"
    "  add.u64 %rd13, %rd4, %rd9; ld.global.s32 %r17, [%rd13];\n"
    "  st.global.s32 [%rd14], %r17; bra L_NEXT;\n"
    "L_MISS:\n"
    "  st.global.s32 [%rd14], -1;\n"
    "L_NEXT:\n"
    "  add.u64 %rd18, %rd18, %rd20; bra L_K;\n"
    "L_END: ret;\n"
    "}\n"
    /* 2c-1. Flat 128-bit st.global.v4.f32 zero of active_grads[0..active_cnt * D) when D % 4 == 0 */
    ".visible .entry alien_v2_tbe_bwd_zero_grads_v4(\n"
    "  .param .u64 p_active_grads, .param .u64 p_active_cnt, .param .s32 p_D\n"
    ") {\n"
    "  .reg .pred %p0; .reg .s32 %r<5>; .reg .u64 %rd<7>; .reg .f32 %f0;\n"
    "  ld.param.u64 %rd0, [p_active_grads]; ld.param.u64 %rd1, [p_active_cnt]; ld.param.s32 %r0, [p_D];\n"
    "  ld.global.s32 %r1, [%rd1];\n"
    "  shr.s32 %r0, %r0, 2;\n"
    "  cvt.u64.s32 %rd2, %r1; cvt.u64.s32 %rd3, %r0; mul.lo.u64 %rd4, %rd2, %rd3;\n"
    "  mov.u32 %r2, %ctaid.x; mov.u32 %r3, %ntid.x; mov.u32 %r4, %tid.x;\n"
    "  mad.lo.u32 %r2, %r2, %r3, %r4; cvt.u64.u32 %rd5, %r2;\n"
    "  setp.ge.u64 %p0, %rd5, %rd4; @%p0 bra L_END;\n"
    "  shl.b64 %rd5, %rd5, 4; add.u64 %rd6, %rd0, %rd5;\n"
    "  mov.f32 %f0, 0.0;\n"
    "  st.global.v4.f32 [%rd6], {%f0, %f0, %f0, %f0};\n"
    "L_END: ret;\n"
    "}\n"
    /* 2c-2. Scalar fallback zero active_grads[0..active_cnt * D) */
    ".visible .entry alien_v2_tbe_bwd_zero_grads(\n"
    "  .param .u64 p_active_grads, .param .u64 p_active_cnt, .param .s32 p_D\n"
    ") {\n"
    "  .reg .pred %p<2>; .reg .s32 %r<6>; .reg .u64 %rd<6>;\n"
    "  ld.param.u64 %rd0, [p_active_grads]; ld.param.u64 %rd1, [p_active_cnt]; ld.param.s32 %r0, [p_D];\n"
    "  ld.global.s32 %r1, [%rd1]; mov.u32 %r2, %ctaid.x; mov.u32 %r3, %tid.x; mov.u32 %r4, %ntid.x;\n"
    "  setp.ge.s32 %p0, %r2, %r1; @%p0 bra L_END;\n"
    "  cvt.u64.s32 %rd2, %r2; cvt.u64.s32 %rd3, %r0; mul.lo.u64 %rd2, %rd2, %rd3;\n"
    "L_D:\n"
    "  setp.ge.s32 %p1, %r3, %r0; @%p1 bra L_END;\n"
    "  cvt.u64.s32 %rd4, %r3; add.u64 %rd5, %rd2, %rd4; shl.b64 %rd5, %rd5, 2; add.u64 %rd5, %rd0, %rd5;\n"
    "  st.global.f32 [%rd5], 0.0; add.s32 %r3, %r3, %r4; bra L_D;\n"
    "L_END: ret;\n"
    "}\n"
    /* 2d. Accumulate bf16 bag grads into f32 active_grads[nnz_slot[k], d] (bags clamped to [0, nnz), slot -1 skipped) */
    ".visible .entry alien_v2_tbe_bwd_accum_bf16(\n"
    "  .param .u64 p_dout, .param .u64 p_offsets, .param .u64 p_nnz_slot, .param .u64 p_active_grads,\n"
    "  .param .s32 p_B, .param .s32 p_T, .param .s32 p_D,\n"
    "  .param .s32 p_out_F, .param .s32 p_out_f_off, .param .s32 p_mode_mean, .param .s32 p_nnz_cap\n"
    ") {\n"
    "  .reg .pred %p<5>; .reg .s32 %r<16>; .reg .u32 %u<3>; .reg .u16 %hu0;\n"
    "  .reg .u64 %rd<12>; .reg .f32 %f<4>;\n"
    "  ld.param.u64 %rd0, [p_dout]; ld.param.u64 %rd1, [p_offsets];\n"
    "  ld.param.u64 %rd2, [p_nnz_slot]; ld.param.u64 %rd3, [p_active_grads];\n"
    "  ld.param.s32 %r0, [p_B]; ld.param.s32 %r1, [p_T]; ld.param.s32 %r2, [p_D];\n"
    "  ld.param.s32 %r3, [p_out_F]; ld.param.s32 %r4, [p_out_f_off]; ld.param.s32 %r5, [p_mode_mean];\n"
    "  ld.param.s32 %r15, [p_nnz_cap];\n"
    "  mov.u32 %r6, %ctaid.x; mov.u32 %r7, %ctaid.y; mov.u32 %r8, %tid.x;\n"
    "  setp.ge.s32 %p0, %r6, %r0; setp.ge.s32 %p1, %r7, %r1; setp.ge.s32 %p2, %r8, %r2;\n"
    "  or.pred %p0, %p0, %p1; or.pred %p0, %p0, %p2; @%p0 bra L_END;\n"
    "  mad.lo.s32 %r9, %r7, %r0, %r6;\n"
    "  cvt.u64.s32 %rd4, %r9; shl.b64 %rd5, %rd4, 2; add.u64 %rd6, %rd1, %rd5;\n"
    "  ld.global.s32 %r10, [%rd6]; ld.global.s32 %r11, [%rd6 + 4];\n"
    "  max.s32 %r10, %r10, 0; min.s32 %r11, %r11, %r15;\n"
    "  setp.ge.s32 %p1, %r10, %r11; @%p1 bra L_END;\n"
    "  add.s32 %r12, %r7, %r4; cvt.u64.s32 %rd4, %r6; cvt.u64.s32 %rd5, %r3; cvt.u64.s32 %rd6, %r12;\n"
    "  mad.lo.u64 %rd4, %rd4, %rd5, %rd6; cvt.u64.s32 %rd5, %r2; cvt.u64.s32 %rd6, %r8;\n"
    "  mad.lo.u64 %rd4, %rd4, %rd5, %rd6; shl.b64 %rd7, %rd4, 1; add.u64 %rd8, %rd0, %rd7;\n"
    "  ld.global.u16 %hu0, [%rd8]; cvt.u32.u16 %u0, %hu0; shl.b32 %u1, %u0, 16; mov.b32 %f0, %u1;\n"
    "  setp.ne.s32 %p2, %r5, 0; @!%p2 bra L_LOOP_INIT;\n"
    "  sub.s32 %r13, %r11, %r10; cvt.rn.f32.s32 %f1, %r13; div.rn.f32 %f0, %f0, %f1;\n"
    "L_LOOP_INIT: mov.s32 %r12, %r10;\n"
    "L_LOOP:\n"
    "  setp.ge.s32 %p3, %r12, %r11; @%p3 bra L_END;\n"
    "  cvt.u64.s32 %rd4, %r12; shl.b64 %rd7, %rd4, 2; add.u64 %rd8, %rd2, %rd7;\n"
    "  ld.global.s32 %r14, [%rd8]; setp.lt.s32 %p4, %r14, 0; @%p4 bra L_SKIP; cvt.u64.s32 %rd9, %r14;\n"
    "  mad.lo.u64 %rd9, %rd9, %rd5, %rd6; shl.b64 %rd10, %rd9, 2; add.u64 %rd11, %rd3, %rd10;\n"
    "  atom.global.add.f32 %f2, [%rd11], %f0;\n"
    "L_SKIP:\n"
    "  add.s32 %r12, %r12, 1; bra L_LOOP;\n"
    "L_END: ret;\n"
    "}\n"
    /* 2e-0. Vectorized 128-bit Warp-Shuffle RowWiseAdagrad on BF16 tables (D in {64,128,256}, 0 smem, 0 bar.sync, 1-pass grad read!) */
    ".visible .entry alien_v2_tbe_adagrad_apply_bf16_vec(\n"
    "  .param .u64 p_tables, .param .u64 p_row_acc, .param .u64 p_active_rows,\n"
    "  .param .u64 p_active_grads, .param .u64 p_active_cnt,\n"
    "  .param .s32 p_D, .param .f32 p_lr, .param .f32 p_eps\n"
    ") {\n"
    "  .reg .pred %p<4>; .reg .s32 %r<10>; .reg .b32 %b<6>; .reg .u64 %rd<14>; .reg .f32 %f<18>;\n"
    "  ld.param.u64 %rd0, [p_tables]; ld.param.u64 %rd1, [p_row_acc];\n"
    "  ld.param.u64 %rd2, [p_active_rows]; ld.param.u64 %rd3, [p_active_grads]; ld.param.u64 %rd4, [p_active_cnt];\n"
    "  ld.param.s32 %r0, [p_D]; ld.param.f32 %f10, [p_lr]; ld.param.f32 %f11, [p_eps];\n"
    "  ld.global.s32 %r1, [%rd4];\n"
    "  mov.u32 %r2, %ctaid.x; mov.u32 %r3, %ntid.y; mov.u32 %r4, %tid.y;\n"
    "  mad.lo.s32 %r2, %r2, %r3, %r4;\n"           /* slot_idx = ctaid.x * ntid.y + tid.y */
    "  mov.u32 %r5, %tid.x; mov.u32 %r6, %ntid.x;\n" /* v = tid.x (0..d_vecs-1), d_vecs = D/8 in {8,16,32} */
    "  setp.lt.s32 %p0, %r2, %r1;\n"               /* valid = slot_idx < active_cnt */
    "  mov.f32 %f0, 0.0; mov.f32 %f1, 0.0; mov.f32 %f2, 0.0; mov.f32 %f3, 0.0;\n"
    "  mov.f32 %f4, 0.0; mov.f32 %f5, 0.0; mov.f32 %f6, 0.0; mov.f32 %f7, 0.0;\n"
    "  mov.f32 %f8, 0.0;\n"
    "  cvt.u64.s32 %rd6, %r0;\n"
    "  @!%p0 bra L_SHFL;\n"
    "  cvt.u64.s32 %rd5, %r2; mul.lo.u64 %rd7, %rd5, %rd6;\n" /* slot * D */
    "  cvt.u64.s32 %rd8, %r5; shl.b64 %rd8, %rd8, 3; add.u64 %rd7, %rd7, %rd8;\n"    /* + v*8 */
    "  shl.b64 %rd7, %rd7, 2; add.u64 %rd9, %rd3, %rd7;\n"
    "  ld.global.v4.f32 {%f0, %f1, %f2, %f3}, [%rd9];\n"
    "  ld.global.v4.f32 {%f4, %f5, %f6, %f7}, [%rd9 + 16];\n"
    "  fma.rn.f32 %f8, %f0, %f0, %f8; fma.rn.f32 %f8, %f1, %f1, %f8;\n"
    "  fma.rn.f32 %f8, %f2, %f2, %f8; fma.rn.f32 %f8, %f3, %f3, %f8;\n"
    "  fma.rn.f32 %f8, %f4, %f4, %f8; fma.rn.f32 %f8, %f5, %f5, %f8;\n"
    "  fma.rn.f32 %f8, %f6, %f6, %f8; fma.rn.f32 %f8, %f7, %f7, %f8;\n"
    "L_SHFL:\n"
    "  /* Unconditional full-warp butterfly reduction within aligned d_vecs group (8, 16, or 32) */\n"
    "  setp.ge.s32 %p1, %r6, 32;\n"
    "  shfl.sync.bfly.b32 %f9, %f8, 16, 0x1f, 0xffffffff;\n"
    "  @%p1 add.f32 %f8, %f8, %f9;\n"
    "  setp.ge.s32 %p2, %r6, 16;\n"
    "  shfl.sync.bfly.b32 %f9, %f8, 8, 0x1f, 0xffffffff;\n"
    "  @%p2 add.f32 %f8, %f8, %f9;\n"
    "  shfl.sync.bfly.b32 %f9, %f8, 4, 0x1f, 0xffffffff; add.f32 %f8, %f8, %f9;\n"
    "  shfl.sync.bfly.b32 %f9, %f8, 2, 0x1f, 0xffffffff; add.f32 %f8, %f8, %f9;\n"
    "  shfl.sync.bfly.b32 %f9, %f8, 1, 0x1f, 0xffffffff; add.f32 %f8, %f8, %f9;\n"
    /* Only lane 0 of a d_vecs-wide row group reads and updates row_acc[row] (the other lanes read it
     * while lane 0 stored it, a race), then shfl.sync.idx broadcasts the step within the group. */
    "  mov.f32 %f15, 0.0; @!%p0 bra L_BCAST;\n"
    "  cvt.u64.s32 %rd5, %r2; shl.b64 %rd7, %rd5, 2; add.u64 %rd8, %rd2, %rd7; ld.global.s32 %r7, [%rd8];\n"
    "  setp.ne.s32 %p3, %r5, 0; @%p3 bra L_BCAST;\n"
    "  cvt.rn.f32.s32 %f12, %r0; div.rn.f32 %f8, %f8, %f12;\n"
    "  cvt.u64.s32 %rd5, %r7; shl.b64 %rd7, %rd5, 2; add.u64 %rd8, %rd1, %rd7;\n"
    "  ld.global.f32 %f13, [%rd8]; add.f32 %f13, %f13, %f8; st.global.f32 [%rd8], %f13;\n"
    "  sqrt.rn.f32 %f14, %f13; add.f32 %f14, %f14, %f11; div.rn.f32 %f15, %f10, %f14; neg.f32 %f15, %f15;\n"
    "L_BCAST:\n"
    "  sub.s32 %r8, 32, %r6; shl.b32 %r8, %r8, 8; or.b32 %r8, %r8, 31;\n" /* d_vecs-wide shuffle segments */
    "  shfl.sync.idx.b32 %f15, %f15, 0, %r8, 0xffffffff;\n"
    "  @!%p0 bra L_END;\n"
    "  cvt.u64.s32 %rd5, %r7;\n"
    "  /* 64-bit u64 byte offset into bf16 table: ((u64)row * D + v*8) * 2 */\n"
    "  cvt.u64.s32 %rd10, %r5; shl.b64 %rd10, %rd10, 3;\n"
    "  mad.lo.u64 %rd11, %rd5, %rd6, %rd10; shl.b64 %rd11, %rd11, 1; add.u64 %rd12, %rd0, %rd11;\n"
    "  ld.global.v4.u32 {%b0, %b1, %b2, %b3}, [%rd12];\n"
    "  shl.b32 %b4, %b0, 16; mov.b32 %f16, %b4; fma.rn.f32 %f16, %f15, %f0, %f16;\n"
    "  and.b32 %b5, %b0, 0xffff0000; mov.b32 %f17, %b5; fma.rn.f32 %f17, %f15, %f1, %f17;\n"
    "  cvt.rn.bf16x2.f32 %b0, %f17, %f16;\n"
    "  shl.b32 %b4, %b1, 16; mov.b32 %f16, %b4; fma.rn.f32 %f16, %f15, %f2, %f16;\n"
    "  and.b32 %b5, %b1, 0xffff0000; mov.b32 %f17, %b5; fma.rn.f32 %f17, %f15, %f3, %f17;\n"
    "  cvt.rn.bf16x2.f32 %b1, %f17, %f16;\n"
    "  shl.b32 %b4, %b2, 16; mov.b32 %f16, %b4; fma.rn.f32 %f16, %f15, %f4, %f16;\n"
    "  and.b32 %b5, %b2, 0xffff0000; mov.b32 %f17, %b5; fma.rn.f32 %f17, %f15, %f5, %f17;\n"
    "  cvt.rn.bf16x2.f32 %b2, %f17, %f16;\n"
    "  shl.b32 %b4, %b3, 16; mov.b32 %f16, %b4; fma.rn.f32 %f16, %f15, %f6, %f16;\n"
    "  and.b32 %b5, %b3, 0xffff0000; mov.b32 %f17, %b5; fma.rn.f32 %f17, %f15, %f7, %f17;\n"
    "  cvt.rn.bf16x2.f32 %b3, %f17, %f16;\n"
    "  st.global.v4.u32 [%rd12], {%b0, %b1, %b2, %b3};\n"
    "L_END: ret;\n"
    "}\n"
    /* 2e. Sparse Active-Row-Only RowWiseAdagrad Update on BF16 tables (scalar fallback, 64-bit u64 byte offsets, D<=1024).
     * Both scalar kernels let only thread 0 read and update row_acc[row] (other threads read it while
     * thread 0 stored it, a race across warps) and broadcast the step through s_step + bar.sync. */
    ".visible .entry alien_v2_tbe_adagrad_apply_bf16(\n"
    "  .param .u64 p_tables, .param .u64 p_row_acc, .param .u64 p_active_rows,\n"
    "  .param .u64 p_active_grads, .param .u64 p_active_cnt,\n"
    "  .param .s32 p_D, .param .f32 p_lr, .param .f32 p_eps\n"
    ") {\n"
    "  .shared .align 4 .f32 s_g2[256]; .shared .align 4 .f32 s_step;\n"
    "  .reg .pred %p<3>; .reg .s32 %r<10>; .reg .u32 %u<3>; .reg .u16 %hu0; .reg .b16 %hb0;\n"
    "  .reg .u64 %rd<14>; .reg .f32 %f<11>;\n"
    "  ld.param.u64 %rd0, [p_tables]; ld.param.u64 %rd1, [p_row_acc];\n"
    "  ld.param.u64 %rd2, [p_active_rows]; ld.param.u64 %rd3, [p_active_grads]; ld.param.u64 %rd4, [p_active_cnt];\n"
    "  ld.param.s32 %r0, [p_D]; ld.param.f32 %f0, [p_lr]; ld.param.f32 %f1, [p_eps];\n"
    "  ld.global.s32 %r1, [%rd4]; mov.u32 %r2, %ctaid.x; mov.u32 %r3, %tid.x; mov.u32 %r8, %ntid.x;\n"
    "  setp.ge.s32 %p0, %r2, %r1; @%p0 bra L_END;\n"
    "  cvt.u64.s32 %rd5, %r2; cvt.u64.s32 %rd6, %r0; mul.lo.u64 %rd12, %rd5, %rd6;\n" /* slot * D */
    "  mov.f32 %f3, 0.0; mov.s32 %r9, %r3;\n"
    "L_SUM_D:\n"
    "  setp.ge.s32 %p1, %r9, %r0; @%p1 bra L_STORE_S;\n"
    "  cvt.u64.s32 %rd7, %r9; add.u64 %rd8, %rd12, %rd7; shl.b64 %rd8, %rd8, 2; add.u64 %rd9, %rd3, %rd8;\n"
    "  ld.global.f32 %f2, [%rd9]; fma.rn.f32 %f3, %f2, %f2, %f3;\n"
    "  add.s32 %r9, %r9, %r8; bra L_SUM_D;\n"
    "L_STORE_S:\n"
    "  shl.b32 %r4, %r3, 2; mov.u64 %rd10, s_g2; cvt.u64.u32 %rd11, %r4;\n"
    "  add.u64 %rd10, %rd10, %rd11; st.shared.f32 [%rd10], %f3; bar.sync 0;\n"
    "  shr.s32 %r5, %r8, 1;\n"
    "L_FOLD:\n"
    "  setp.le.s32 %p2, %r5, 0; @%p2 bra L_UPD;\n"
    "  setp.lt.s32 %p2, %r3, %r5; @!%p2 bra L_SYNC;\n"
    "  add.s32 %r6, %r3, %r5; shl.b32 %r6, %r6, 2; mov.u64 %rd11, s_g2; cvt.u64.u32 %rd5, %r6;\n"
    "  add.u64 %rd11, %rd11, %rd5; ld.shared.f32 %f4, [%rd10]; ld.shared.f32 %f5, [%rd11];\n"
    "  add.f32 %f4, %f4, %f5; st.shared.f32 [%rd10], %f4;\n"
    "L_SYNC: bar.sync 0; shr.s32 %r5, %r5, 1; bra L_FOLD;\n"
    "L_UPD:\n"
    "  cvt.u64.s32 %rd5, %r2; shl.b64 %rd7, %rd5, 2; add.u64 %rd8, %rd2, %rd7; ld.global.s32 %r7, [%rd8];\n"
    "  cvt.u64.s32 %rd5, %r7; mul.lo.u64 %rd13, %rd5, %rd6;\n" /* (u64)global_row * (u64)D */
    "  setp.ne.s32 %p2, %r3, 0; @%p2 bra L_STEP;\n"
    "  ld.shared.f32 %f4, [s_g2]; cvt.rn.f32.s32 %f5, %r0; div.rn.f32 %f4, %f4, %f5;\n"
    "  shl.b64 %rd7, %rd5, 2; add.u64 %rd8, %rd1, %rd7;\n"
    "  ld.global.f32 %f6, [%rd8]; add.f32 %f6, %f6, %f4; st.global.f32 [%rd8], %f6;\n"
    "  sqrt.rn.f32 %f7, %f6; add.f32 %f7, %f7, %f1; div.rn.f32 %f8, %f0, %f7; neg.f32 %f8, %f8;\n"
    "  st.shared.f32 [s_step], %f8;\n"
    "L_STEP:\n"
    "  bar.sync 0; ld.shared.f32 %f8, [s_step];\n"
    "  mov.s32 %r9, %r3;\n"
    "L_APPLY_D:\n"
    "  setp.ge.s32 %p1, %r9, %r0; @%p1 bra L_END;\n"
    "  cvt.u64.s32 %rd7, %r9;\n"
    "  add.u64 %rd8, %rd12, %rd7; shl.b64 %rd8, %rd8, 2; add.u64 %rd9, %rd3, %rd8; ld.global.f32 %f2, [%rd9];\n"
    "  add.u64 %rd8, %rd13, %rd7; shl.b64 %rd8, %rd8, 1; add.u64 %rd9, %rd0, %rd8;\n" /* 64-bit u64 bf16 addr */
    "  ld.global.u16 %hu0, [%rd9]; cvt.u32.u16 %u0, %hu0; shl.b32 %u1, %u0, 16; mov.b32 %f9, %u1;\n"
    "  fma.rn.f32 %f10, %f8, %f2, %f9; cvt.rn.bf16.f32 %hb0, %f10; st.global.u16 [%rd9], %hb0;\n"
    "  add.s32 %r9, %r9, %r8; bra L_APPLY_D;\n"
    "L_END: ret;\n"
    "}\n"
    /* 2f. Accumulate f16 bag grads into f32 active_grads (bags clamped to [0, nnz), slot -1 skipped) */
    ".visible .entry alien_v2_tbe_bwd_accum_f16(\n"
    "  .param .u64 p_dout, .param .u64 p_offsets, .param .u64 p_nnz_slot, .param .u64 p_active_grads,\n"
    "  .param .s32 p_B, .param .s32 p_T, .param .s32 p_D,\n"
    "  .param .s32 p_out_F, .param .s32 p_out_f_off, .param .s32 p_mode_mean, .param .s32 p_nnz_cap\n"
    ") {\n"
    "  .reg .pred %p<5>; .reg .s32 %r<16>; .reg .b16 %h0; .reg .u64 %rd<12>; .reg .f32 %f<4>;\n"
    "  ld.param.u64 %rd0, [p_dout]; ld.param.u64 %rd1, [p_offsets];\n"
    "  ld.param.u64 %rd2, [p_nnz_slot]; ld.param.u64 %rd3, [p_active_grads];\n"
    "  ld.param.s32 %r0, [p_B]; ld.param.s32 %r1, [p_T]; ld.param.s32 %r2, [p_D];\n"
    "  ld.param.s32 %r3, [p_out_F]; ld.param.s32 %r4, [p_out_f_off]; ld.param.s32 %r5, [p_mode_mean];\n"
    "  ld.param.s32 %r15, [p_nnz_cap];\n"
    "  mov.u32 %r6, %ctaid.x; mov.u32 %r7, %ctaid.y; mov.u32 %r8, %tid.x;\n"
    "  setp.ge.s32 %p0, %r6, %r0; setp.ge.s32 %p1, %r7, %r1; setp.ge.s32 %p2, %r8, %r2;\n"
    "  or.pred %p0, %p0, %p1; or.pred %p0, %p0, %p2; @%p0 bra L_END;\n"
    "  mad.lo.s32 %r9, %r7, %r0, %r6;\n"
    "  cvt.u64.s32 %rd4, %r9; shl.b64 %rd5, %rd4, 2; add.u64 %rd6, %rd1, %rd5;\n"
    "  ld.global.s32 %r10, [%rd6]; ld.global.s32 %r11, [%rd6 + 4];\n"
    "  max.s32 %r10, %r10, 0; min.s32 %r11, %r11, %r15;\n"
    "  setp.ge.s32 %p1, %r10, %r11; @%p1 bra L_END;\n"
    "  add.s32 %r12, %r7, %r4; cvt.u64.s32 %rd4, %r6; cvt.u64.s32 %rd5, %r3; cvt.u64.s32 %rd6, %r12;\n"
    "  mad.lo.u64 %rd4, %rd4, %rd5, %rd6; cvt.u64.s32 %rd5, %r2; cvt.u64.s32 %rd6, %r8;\n"
    "  mad.lo.u64 %rd4, %rd4, %rd5, %rd6; shl.b64 %rd7, %rd4, 1; add.u64 %rd8, %rd0, %rd7;\n"
    "  ld.global.u16 %h0, [%rd8]; cvt.f32.f16 %f0, %h0;\n"
    "  setp.ne.s32 %p2, %r5, 0; @!%p2 bra L_LOOP_INIT;\n"
    "  sub.s32 %r13, %r11, %r10; cvt.rn.f32.s32 %f1, %r13; div.rn.f32 %f0, %f0, %f1;\n"
    "L_LOOP_INIT: mov.s32 %r12, %r10;\n"
    "L_LOOP:\n"
    "  setp.ge.s32 %p3, %r12, %r11; @%p3 bra L_END;\n"
    "  cvt.u64.s32 %rd4, %r12; shl.b64 %rd7, %rd4, 2; add.u64 %rd8, %rd2, %rd7;\n"
    "  ld.global.s32 %r14, [%rd8]; setp.lt.s32 %p4, %r14, 0; @%p4 bra L_SKIP; cvt.u64.s32 %rd9, %r14;\n"
    "  mad.lo.u64 %rd9, %rd9, %rd5, %rd6; shl.b64 %rd10, %rd9, 2; add.u64 %rd11, %rd3, %rd10;\n"
    "  atom.global.add.f32 %f2, [%rd11], %f0;\n"
    "L_SKIP:\n"
    "  add.s32 %r12, %r12, 1; bra L_LOOP;\n"
    "L_END: ret;\n"
    "}\n"
    /* 2g. Sparse Active-Row-Only RowWiseAdagrad Update on F16 tables (64-bit u64 byte offsets, D<=1024) */
    ".visible .entry alien_v2_tbe_adagrad_apply_f16(\n"
    "  .param .u64 p_tables, .param .u64 p_row_acc, .param .u64 p_active_rows,\n"
    "  .param .u64 p_active_grads, .param .u64 p_active_cnt,\n"
    "  .param .s32 p_D, .param .f32 p_lr, .param .f32 p_eps\n"
    ") {\n"
    "  .shared .align 4 .f32 s_g2[256]; .shared .align 4 .f32 s_step;\n"
    "  .reg .pred %p<3>; .reg .s32 %r<10>; .reg .b16 %h0; .reg .u64 %rd<14>; .reg .f32 %f<11>;\n"
    "  ld.param.u64 %rd0, [p_tables]; ld.param.u64 %rd1, [p_row_acc];\n"
    "  ld.param.u64 %rd2, [p_active_rows]; ld.param.u64 %rd3, [p_active_grads]; ld.param.u64 %rd4, [p_active_cnt];\n"
    "  ld.param.s32 %r0, [p_D]; ld.param.f32 %f0, [p_lr]; ld.param.f32 %f1, [p_eps];\n"
    "  ld.global.s32 %r1, [%rd4]; mov.u32 %r2, %ctaid.x; mov.u32 %r3, %tid.x; mov.u32 %r8, %ntid.x;\n"
    "  setp.ge.s32 %p0, %r2, %r1; @%p0 bra L_END;\n"
    "  cvt.u64.s32 %rd5, %r2; cvt.u64.s32 %rd6, %r0; mul.lo.u64 %rd12, %rd5, %rd6;\n"
    "  mov.f32 %f3, 0.0; mov.s32 %r9, %r3;\n"
    "L_SUM_D:\n"
    "  setp.ge.s32 %p1, %r9, %r0; @%p1 bra L_STORE_S;\n"
    "  cvt.u64.s32 %rd7, %r9; add.u64 %rd8, %rd12, %rd7; shl.b64 %rd8, %rd8, 2; add.u64 %rd9, %rd3, %rd8;\n"
    "  ld.global.f32 %f2, [%rd9]; fma.rn.f32 %f3, %f2, %f2, %f3;\n"
    "  add.s32 %r9, %r9, %r8; bra L_SUM_D;\n"
    "L_STORE_S:\n"
    "  shl.b32 %r4, %r3, 2; mov.u64 %rd10, s_g2; cvt.u64.u32 %rd11, %r4;\n"
    "  add.u64 %rd10, %rd10, %rd11; st.shared.f32 [%rd10], %f3; bar.sync 0;\n"
    "  shr.s32 %r5, %r8, 1;\n"
    "L_FOLD:\n"
    "  setp.le.s32 %p2, %r5, 0; @%p2 bra L_UPD;\n"
    "  setp.lt.s32 %p2, %r3, %r5; @!%p2 bra L_SYNC;\n"
    "  add.s32 %r6, %r3, %r5; shl.b32 %r6, %r6, 2; mov.u64 %rd11, s_g2; cvt.u64.u32 %rd5, %r6;\n"
    "  add.u64 %rd11, %rd11, %rd5; ld.shared.f32 %f4, [%rd10]; ld.shared.f32 %f5, [%rd11];\n"
    "  add.f32 %f4, %f4, %f5; st.shared.f32 [%rd10], %f4;\n"
    "L_SYNC: bar.sync 0; shr.s32 %r5, %r5, 1; bra L_FOLD;\n"
    "L_UPD:\n"
    "  cvt.u64.s32 %rd5, %r2; shl.b64 %rd7, %rd5, 2; add.u64 %rd8, %rd2, %rd7; ld.global.s32 %r7, [%rd8];\n"
    "  cvt.u64.s32 %rd5, %r7; mul.lo.u64 %rd13, %rd5, %rd6;\n"
    "  setp.ne.s32 %p2, %r3, 0; @%p2 bra L_STEP;\n" /* thread 0 alone reads and updates row_acc[row] */
    "  ld.shared.f32 %f4, [s_g2]; cvt.rn.f32.s32 %f5, %r0; div.rn.f32 %f4, %f4, %f5;\n"
    "  shl.b64 %rd7, %rd5, 2; add.u64 %rd8, %rd1, %rd7;\n"
    "  ld.global.f32 %f6, [%rd8]; add.f32 %f6, %f6, %f4; st.global.f32 [%rd8], %f6;\n"
    "  sqrt.rn.f32 %f7, %f6; add.f32 %f7, %f7, %f1; div.rn.f32 %f8, %f0, %f7; neg.f32 %f8, %f8;\n"
    "  st.shared.f32 [s_step], %f8;\n"
    "L_STEP:\n"
    "  bar.sync 0; ld.shared.f32 %f8, [s_step];\n"
    "  mov.s32 %r9, %r3;\n"
    "L_APPLY_D:\n"
    "  setp.ge.s32 %p1, %r9, %r0; @%p1 bra L_END;\n"
    "  cvt.u64.s32 %rd7, %r9;\n"
    "  add.u64 %rd8, %rd12, %rd7; shl.b64 %rd8, %rd8, 2; add.u64 %rd9, %rd3, %rd8; ld.global.f32 %f2, [%rd9];\n"
    "  add.u64 %rd8, %rd13, %rd7; shl.b64 %rd8, %rd8, 1; add.u64 %rd9, %rd0, %rd8;\n"
    "  ld.global.u16 %h0, [%rd9]; cvt.f32.f16 %f9, %h0;\n"
    "  fma.rn.f32 %f10, %f8, %f2, %f9; cvt.rn.f16.f32 %h0, %f10; st.global.u16 [%rd9], %h0;\n"
    "  add.s32 %r9, %r9, %r8; bra L_APPLY_D;\n"
    "L_END: ret;\n"
    "}\n"
    /* 3. Fused DLRM Dot-Interaction Forward BF16 (shared-memory cached when F*D <= 4096, FP32 accum);
     * a pair with pair_i or pair_j outside [0, F) yields 0, as in the f32 kernel (rt_cuda_recsys.h) */
    ".visible .entry alien_v2_dlrm_interact_fwd_bf16(\n"
    "  .param .u64 p_all_f, .param .u64 p_pair_i, .param .u64 p_pair_j, .param .u64 p_out,\n"
    "  .param .s32 p_B, .param .s32 p_F, .param .s32 p_D, .param .s32 p_P\n"
    ") {\n"
    "  .shared .align 16 .f32 s_f[4096];\n"
    "  .reg .pred %p<4>; .reg .s32 %r<16>; .reg .u32 %u<4>; .reg .u16 %hu<2>; .reg .b16 %hb0;\n"
    "  .reg .u64 %rd<16>; .reg .f32 %f<12>;\n"
    "  ld.param.u64 %rd0, [p_all_f]; ld.param.u64 %rd1, [p_pair_i];\n"
    "  ld.param.u64 %rd2, [p_pair_j]; ld.param.u64 %rd3, [p_out];\n"
    "  ld.param.s32 %r0, [p_B]; ld.param.s32 %r1, [p_F]; ld.param.s32 %r2, [p_D]; ld.param.s32 %r3, [p_P];\n"
    "  mov.u32 %r4, %ctaid.x; setp.ge.s32 %p0, %r4, %r0; @%p0 bra L_END;\n"
    "  mul.lo.s32 %r5, %r1, %r2;\n"                /* FD = F * D */
    "  cvt.u64.s32 %rd4, %r4; cvt.u64.s32 %rd5, %r5; mul.lo.u64 %rd6, %rd4, %rd5;\n"
    "  add.s32 %r6, %r2, %r3; cvt.u64.s32 %rd7, %r6; mul.lo.u64 %rd8, %rd4, %rd7;\n"
    "  mov.u32 %r8, %ntid.x;\n"
    "  setp.le.s32 %p3, %r5, 4096; @!%p3 bra L_GLOBAL_PATH;\n"
    "  /* Shared-memory fast path: cooperatively cache sample b as f32 */\n"
    "  mov.u32 %r7, %tid.x; mov.u64 %rd14, s_f;\n"
    "L_LOAD_S:\n"
    "  setp.ge.s32 %p1, %r7, %r5; @%p1 bra L_SYNC_S;\n"
    "  cvt.u64.s32 %rd9, %r7; add.u64 %rd10, %rd6, %rd9; shl.b64 %rd10, %rd10, 1; add.u64 %rd11, %rd0, %rd10;\n"
    "  ld.global.u16 %hu0, [%rd11]; cvt.u32.u16 %u0, %hu0; shl.b32 %u1, %u0, 16; mov.b32 %f0, %u1;\n"
    "  shl.b64 %rd12, %rd9, 2; add.u64 %rd13, %rd14, %rd12; st.shared.f32 [%rd13], %f0;\n"
    "  add.s32 %r7, %r7, %r8; bra L_LOAD_S;\n"
    "L_SYNC_S:\n"
    "  bar.sync 0; mov.u32 %r7, %tid.x;\n"
    "L_SMEM_IDX:\n"
    "  setp.ge.s32 %p1, %r7, %r6; @%p1 bra L_END;\n"
    "  setp.lt.s32 %p2, %r7, %r2; @!%p2 bra L_SMEM_PAIR;\n"
    "  cvt.u64.s32 %rd9, %r7; shl.b64 %rd10, %rd9, 2; add.u64 %rd11, %rd14, %rd10; ld.shared.f32 %f0, [%rd11];\n"
    "  cvt.rn.bf16.f32 %hb0, %f0;\n"
    "  add.u64 %rd12, %rd8, %rd9; shl.b64 %rd12, %rd12, 1; add.u64 %rd13, %rd3, %rd12;\n"
    "  st.global.u16 [%rd13], %hb0; bra L_SMEM_NEXT;\n"
    "L_SMEM_PAIR:\n"
    "  sub.s32 %r9, %r7, %r2; cvt.u64.s32 %rd9, %r9; shl.b64 %rd10, %rd9, 2;\n"
    "  add.u64 %rd11, %rd1, %rd10; ld.global.s32 %r10, [%rd11];\n"
    "  add.u64 %rd11, %rd2, %rd10; ld.global.s32 %r11, [%rd11];\n"
    "  mov.f32 %f0, 0.0; setp.ge.u32 %p2, %r10, %r1; setp.ge.or.u32 %p2, %r11, %r1, %p2; @%p2 bra L_SMEM_ST;\n" /* pair outside [0, F): 0 */
    "  mul.lo.s32 %r10, %r10, %r2; mul.lo.s32 %r11, %r11, %r2;\n"
    "  cvt.u64.s32 %rd10, %r10; shl.b64 %rd10, %rd10, 2; add.u64 %rd10, %rd14, %rd10;\n"
    "  cvt.u64.s32 %rd11, %r11; shl.b64 %rd11, %rd11, 2; add.u64 %rd11, %rd14, %rd11;\n"
    "  mov.s32 %r12, 0;\n"
    "  and.b32 %r15, %r2, 3; setp.ne.s32 %p3, %r15, 0; @%p3 bra L_SMEM_DOT;\n"
    "L_SMEM_DOT4:\n"
    "  setp.ge.s32 %p2, %r12, %r2; @%p2 bra L_SMEM_ST;\n"
    "  ld.shared.v4.f32 {%f4, %f5, %f6, %f7}, [%rd10];\n"
    "  ld.shared.v4.f32 {%f8, %f9, %f10, %f11}, [%rd11];\n"
    "  fma.rn.f32 %f0, %f4, %f8, %f0; fma.rn.f32 %f0, %f5, %f9, %f0;\n"
    "  fma.rn.f32 %f0, %f6, %f10, %f0; fma.rn.f32 %f0, %f7, %f11, %f0;\n"
    "  add.u64 %rd10, %rd10, 16; add.u64 %rd11, %rd11, 16; add.s32 %r12, %r12, 4; bra L_SMEM_DOT4;\n"
    "L_SMEM_DOT:\n"
    "  setp.ge.s32 %p2, %r12, %r2; @%p2 bra L_SMEM_ST;\n"
    "  ld.shared.f32 %f1, [%rd10]; ld.shared.f32 %f2, [%rd11]; fma.rn.f32 %f0, %f1, %f2, %f0;\n"
    "  add.u64 %rd10, %rd10, 4; add.u64 %rd11, %rd11, 4; add.s32 %r12, %r12, 1; bra L_SMEM_DOT;\n"
    "L_SMEM_ST:\n"
    "  cvt.rn.bf16.f32 %hb0, %f0;\n"
    "  cvt.u64.s32 %rd9, %r7; add.u64 %rd12, %rd8, %rd9; shl.b64 %rd12, %rd12, 1;\n"
    "  add.u64 %rd13, %rd3, %rd12; st.global.u16 [%rd13], %hb0;\n"
    "L_SMEM_NEXT: add.s32 %r7, %r7, %r8; bra L_SMEM_IDX;\n"
    "  /* Global fallback when F*D > 4096 */\n"
    "L_GLOBAL_PATH:\n"
    "  mov.u32 %r7, %tid.x;\n"
    "L_G_IDX:\n"
    "  setp.ge.s32 %p1, %r7, %r6; @%p1 bra L_END;\n"
    "  setp.lt.s32 %p2, %r7, %r2; @!%p2 bra L_G_PAIR;\n"
    "  cvt.u64.s32 %rd9, %r7; add.u64 %rd10, %rd6, %rd9; shl.b64 %rd10, %rd10, 1;\n"
    "  add.u64 %rd11, %rd0, %rd10; ld.global.u16 %hu0, [%rd11];\n"
    "  add.u64 %rd12, %rd8, %rd9; shl.b64 %rd12, %rd12, 1; add.u64 %rd13, %rd3, %rd12;\n"
    "  st.global.u16 [%rd13], %hu0; bra L_G_NEXT;\n"
    "L_G_PAIR:\n"
    "  sub.s32 %r9, %r7, %r2; cvt.u64.s32 %rd9, %r9; shl.b64 %rd10, %rd9, 2;\n"
    "  add.u64 %rd11, %rd1, %rd10; ld.global.s32 %r10, [%rd11];\n"
    "  add.u64 %rd11, %rd2, %rd10; ld.global.s32 %r11, [%rd11];\n"
    "  mov.f32 %f0, 0.0; setp.ge.u32 %p2, %r10, %r1; setp.ge.or.u32 %p2, %r11, %r1, %p2; @%p2 bra L_G_ST;\n" /* pair outside [0, F): 0 */
    "  mul.lo.s32 %r10, %r10, %r2; mul.lo.s32 %r11, %r11, %r2;\n"
    "  cvt.u64.s32 %rd10, %r10; cvt.u64.s32 %rd11, %r11;\n"
    "  add.u64 %rd10, %rd6, %rd10; add.u64 %rd11, %rd6, %rd11;\n"
    "  shl.b64 %rd10, %rd10, 1; shl.b64 %rd11, %rd11, 1;\n"
    "  add.u64 %rd10, %rd0, %rd10; add.u64 %rd11, %rd0, %rd11;\n"
    "  mov.s32 %r12, 0;\n"
    "L_G_DOT:\n"
    "  setp.ge.s32 %p2, %r12, %r2; @%p2 bra L_G_ST;\n"
    "  ld.global.u16 %hu0, [%rd10]; cvt.u32.u16 %u0, %hu0; shl.b32 %u1, %u0, 16; mov.b32 %f1, %u1;\n"
    "  ld.global.u16 %hu1, [%rd11]; cvt.u32.u16 %u2, %hu1; shl.b32 %u3, %u2, 16; mov.b32 %f2, %u3;\n"
    "  fma.rn.f32 %f0, %f1, %f2, %f0;\n"
    "  add.u64 %rd10, %rd10, 2; add.u64 %rd11, %rd11, 2; add.s32 %r12, %r12, 1; bra L_G_DOT;\n"
    "L_G_ST:\n"
    "  cvt.rn.bf16.f32 %hb0, %f0;\n"
    "  cvt.u64.s32 %rd9, %r7; add.u64 %rd12, %rd8, %rd9; shl.b64 %rd12, %rd12, 1;\n"
    "  add.u64 %rd13, %rd3, %rd12; st.global.u16 [%rd13], %hb0;\n"
    "L_G_NEXT: add.s32 %r7, %r7, %r8; bra L_G_IDX;\n"
    "L_END: ret;\n"
    "}\n"
    /* 4a. Shared-memory Fused DLRM Dot-Interaction Backward BF16 (F*D <= 4096, D+P <= 1024, 0 global reads in inner loop!) */
    ".visible .entry alien_v2_dlrm_interact_bwd_bf16_smem(\n"
    "  .param .u64 p_all_f, .param .u64 p_dout, .param .u64 p_d_all_f,\n"
    "  .param .s32 p_B, .param .s32 p_F, .param .s32 p_D, .param .s32 p_P\n"
    ") {\n"
    "  .shared .align 16 .f32 s_f[4096];\n"
    "  .shared .align 16 .f32 s_do[1024];\n"
    "  .reg .pred %p<4>; .reg .s32 %r<18>; .reg .u32 %u<2>; .reg .u16 %hu0; .reg .b16 %hb0;\n"
    "  .reg .u64 %rd<16>; .reg .f32 %f<4>;\n"
    "  ld.param.u64 %rd0, [p_all_f]; ld.param.u64 %rd1, [p_dout]; ld.param.u64 %rd2, [p_d_all_f];\n"
    "  ld.param.s32 %r0, [p_B]; ld.param.s32 %r1, [p_F]; ld.param.s32 %r2, [p_D]; ld.param.s32 %r3, [p_P];\n"
    "  mov.u32 %r4, %ctaid.x; setp.ge.s32 %p0, %r4, %r0; @%p0 bra L_END;\n"
    "  mul.lo.s32 %r5, %r1, %r2;\n"                /* FD = F * D */
    "  add.s32 %r6, %r2, %r3;\n"                   /* DP = D + P */
    "  cvt.u64.s32 %rd3, %r4; cvt.u64.s32 %rd4, %r5; mul.lo.u64 %rd5, %rd3, %rd4;\n" /* b * FD */
    "  cvt.u64.s32 %rd6, %r6; mul.lo.u64 %rd7, %rd3, %rd6;\n"                        /* b * DP */
    "  mov.u32 %r7, %tid.x; mov.u32 %r8, %ntid.x;\n"
    "  mov.u64 %rd14, s_f; mov.u64 %rd15, s_do;\n"
    "  /* Load all_f[b] into s_f */\n"
    "  mov.s32 %r9, %r7;\n"
    "L_LD_F:\n"
    "  setp.ge.s32 %p1, %r9, %r5; @%p1 bra L_LD_DO_INIT;\n"
    "  cvt.u64.s32 %rd8, %r9; add.u64 %rd9, %rd5, %rd8; shl.b64 %rd9, %rd9, 1; add.u64 %rd10, %rd0, %rd9;\n"
    "  ld.global.u16 %hu0, [%rd10]; cvt.u32.u16 %u0, %hu0; shl.b32 %u1, %u0, 16; mov.b32 %f0, %u1;\n"
    "  shl.b64 %rd11, %rd8, 2; add.u64 %rd12, %rd14, %rd11; st.shared.f32 [%rd12], %f0;\n"
    "  add.s32 %r9, %r9, %r8; bra L_LD_F;\n"
    "L_LD_DO_INIT:\n"
    "  mov.s32 %r9, %r7;\n"
    "L_LD_DO:\n"
    "  setp.ge.s32 %p1, %r9, %r6; @%p1 bra L_SYNC;\n"
    "  cvt.u64.s32 %rd8, %r9; add.u64 %rd9, %rd7, %rd8; shl.b64 %rd9, %rd9, 1; add.u64 %rd10, %rd1, %rd9;\n"
    "  ld.global.u16 %hu0, [%rd10]; cvt.u32.u16 %u0, %hu0; shl.b32 %u1, %u0, 16; mov.b32 %f0, %u1;\n"
    "  shl.b64 %rd11, %rd8, 2; add.u64 %rd12, %rd15, %rd11; st.shared.f32 [%rd12], %f0;\n"
    "  add.s32 %r9, %r9, %r8; bra L_LD_DO;\n"
    "L_SYNC:\n"
    "  bar.sync 0;\n"
    "  mov.s32 %r9, %r7;\n"
    "L_IDX:\n"
    "  setp.ge.s32 %p1, %r9, %r5; @%p1 bra L_END;\n"
    "  div.s32 %r10, %r9, %r2; rem.s32 %r11, %r9, %r2;\n" /* f, d */
    "  mov.f32 %f0, 0.0; setp.eq.s32 %p2, %r10, 0; @!%p2 bra L_K_INIT;\n"
    "  cvt.u64.s32 %rd8, %r11; shl.b64 %rd8, %rd8, 2; add.u64 %rd9, %rd15, %rd8; ld.shared.f32 %f0, [%rd9];\n"
    "L_K_INIT:\n"
    "  mov.s32 %r12, 0;\n"
    "L_K:\n"
    "  setp.ge.s32 %p2, %r12, %r1; @%p2 bra L_ST;\n"
    "  setp.eq.s32 %p3, %r12, %r10; @%p3 bra L_K_NEXT;\n"
    "  min.s32 %r13, %r10, %r12; max.s32 %r14, %r10, %r12;\n"
    "  add.s32 %r15, %r13, 1; mul.lo.s32 %r15, %r13, %r15; shr.s32 %r15, %r15, 1;\n"
    "  mul.lo.s32 %r16, %r13, %r1; sub.s32 %r16, %r16, %r15;\n"
    "  sub.s32 %r17, %r14, %r13; sub.s32 %r17, %r17, 1; add.s32 %r16, %r16, %r17; add.s32 %r16, %r16, %r2;\n"
    "  cvt.u64.s32 %rd8, %r16; shl.b64 %rd8, %rd8, 2; add.u64 %rd9, %rd15, %rd8; ld.shared.f32 %f1, [%rd9];\n"
    "  mad.lo.s32 %r17, %r12, %r2, %r11; cvt.u64.s32 %rd10, %r17; shl.b64 %rd10, %rd10, 2;\n"
    "  add.u64 %rd11, %rd14, %rd10; ld.shared.f32 %f2, [%rd11];\n"
    "  fma.rn.f32 %f0, %f1, %f2, %f0;\n"
    "L_K_NEXT: add.s32 %r12, %r12, 1; bra L_K;\n"
    "L_ST:\n"
    "  cvt.rn.bf16.f32 %hb0, %f0;\n"
    "  cvt.u64.s32 %rd8, %r9; add.u64 %rd9, %rd5, %rd8; shl.b64 %rd9, %rd9, 1; add.u64 %rd10, %rd2, %rd9;\n"
    "  st.global.u16 [%rd10], %hb0;\n"
    "  add.s32 %r9, %r9, %r8; bra L_IDX;\n"
    "L_END: ret;\n"
    "}\n"
    /* 4b. Global fallback DLRM Dot-Interaction Backward BF16 (FP32 accum) */
    ".visible .entry alien_v2_dlrm_interact_bwd_bf16(\n"
    "  .param .u64 p_all_f, .param .u64 p_dout, .param .u64 p_d_all_f,\n"
    "  .param .s32 p_B, .param .s32 p_F, .param .s32 p_D, .param .s32 p_P\n"
    ") {\n"
    "  .reg .pred %p<4>; .reg .s32 %r<16>; .reg .u32 %u<4>; .reg .u16 %hu<2>; .reg .b16 %hb0;\n"
    "  .reg .u64 %rd<16>; .reg .f32 %f<4>;\n"
    "  ld.param.u64 %rd0, [p_all_f]; ld.param.u64 %rd1, [p_dout]; ld.param.u64 %rd2, [p_d_all_f];\n"
    "  ld.param.s32 %r0, [p_B]; ld.param.s32 %r1, [p_F]; ld.param.s32 %r2, [p_D]; ld.param.s32 %r3, [p_P];\n"
    "  mov.u32 %r4, %ctaid.x; mov.u32 %r5, %ctaid.y; mov.u32 %r6, %tid.x;\n"
    "  setp.ge.s32 %p0, %r4, %r0; setp.ge.s32 %p1, %r5, %r1; setp.ge.s32 %p2, %r6, %r2;\n"
    "  or.pred %p0, %p0, %p1; or.pred %p0, %p0, %p2; @%p0 bra L_END;\n"
    "  add.s32 %r7, %r2, %r3; cvt.u64.s32 %rd3, %r4; cvt.u64.s32 %rd4, %r7; mul.lo.u64 %rd5, %rd3, %rd4;\n"
    "  mul.lo.s32 %r8, %r1, %r2; cvt.u64.s32 %rd6, %r8; mul.lo.u64 %rd7, %rd3, %rd6;\n"
    "  mov.f32 %f0, 0.0; setp.eq.s32 %p1, %r5, 0; @!%p1 bra L_LOOP_INIT;\n"
    "  cvt.u64.s32 %rd8, %r6; add.u64 %rd8, %rd5, %rd8; shl.b64 %rd8, %rd8, 1;\n"
    "  add.u64 %rd9, %rd1, %rd8; ld.global.u16 %hu0, [%rd9];\n"
    "  cvt.u32.u16 %u0, %hu0; shl.b32 %u1, %u0, 16; mov.b32 %f0, %u1;\n"
    "L_LOOP_INIT: mov.s32 %r9, 0;\n"
    "L_K:\n"
    "  setp.ge.s32 %p1, %r9, %r1; @%p1 bra L_STORE;\n"
    "  setp.eq.s32 %p2, %r9, %r5; @%p2 bra L_NEXT;\n"
    "  min.s32 %r10, %r5, %r9; max.s32 %r11, %r5, %r9;\n"
    "  add.s32 %r12, %r10, 1; mul.lo.s32 %r12, %r10, %r12; shr.s32 %r12, %r12, 1;\n"
    "  mul.lo.s32 %r13, %r10, %r1; sub.s32 %r13, %r13, %r12;\n"
    "  sub.s32 %r14, %r11, %r10; sub.s32 %r14, %r14, 1; add.s32 %r13, %r13, %r14; add.s32 %r13, %r13, %r2;\n"
    "  cvt.u64.s32 %rd8, %r13; add.u64 %rd8, %rd5, %rd8; shl.b64 %rd8, %rd8, 1;\n"
    "  add.u64 %rd9, %rd1, %rd8; ld.global.u16 %hu0, [%rd9];\n"
    "  cvt.u32.u16 %u0, %hu0; shl.b32 %u1, %u0, 16; mov.b32 %f1, %u1;\n"
    "  mad.lo.s32 %r15, %r9, %r2, %r6; cvt.u64.s32 %rd10, %r15; add.u64 %rd10, %rd7, %rd10;\n"
    "  shl.b64 %rd10, %rd10, 1; add.u64 %rd11, %rd0, %rd10; ld.global.u16 %hu1, [%rd11];\n"
    "  cvt.u32.u16 %u2, %hu1; shl.b32 %u3, %u2, 16; mov.b32 %f2, %u3;\n"
    "  fma.rn.f32 %f0, %f1, %f2, %f0;\n"
    "L_NEXT: add.s32 %r9, %r9, 1; bra L_K;\n"
    "L_STORE:\n"
    "  cvt.rn.bf16.f32 %hb0, %f0;\n"
    "  mad.lo.s32 %r15, %r5, %r2, %r6; cvt.u64.s32 %rd10, %r15; add.u64 %rd10, %rd7, %rd10;\n"
    "  shl.b64 %rd10, %rd10, 1; add.u64 %rd11, %rd2, %rd10; st.global.u16 [%rd11], %hb0;\n"
    "L_END: ret;\n"
    "}\n"
    /* 5. Fused Bias + optional ReLU Forward BF16 (bias may be bf16 or f32) */
    ".visible .entry alien_v2_bias_relu_fwd_bf16(\n"
    "  .param .u64 p_x, .param .u64 p_bias, .param .u64 p_out,\n"
    "  .param .s32 p_B, .param .s32 p_C, .param .s32 p_do_relu, .param .s32 p_bias_f32\n"
    ") {\n"
    "  .reg .pred %p<3>; .reg .s32 %r<10>; .reg .u32 %u<4>; .reg .u16 %hu<2>; .reg .b16 %hb0;\n"
    "  .reg .u64 %rd<10>; .reg .f32 %f<3>;\n"
    "  ld.param.u64 %rd0, [p_x]; ld.param.u64 %rd1, [p_bias]; ld.param.u64 %rd2, [p_out];\n"
    "  ld.param.s32 %r0, [p_B]; ld.param.s32 %r1, [p_C]; ld.param.s32 %r2, [p_do_relu]; ld.param.s32 %r9, [p_bias_f32];\n"
    "  mov.u32 %r3, %ctaid.x; mov.u32 %r4, %ntid.x; mov.u32 %r5, %tid.x;\n"
    "  mad.lo.s32 %r6, %r3, %r4, %r5; mul.lo.s32 %r7, %r0, %r1; setp.ge.s32 %p0, %r6, %r7; @%p0 bra L_END;\n"
    "  rem.s32 %r7, %r6, %r1; cvt.u64.s32 %rd3, %r6; shl.b64 %rd4, %rd3, 1;\n"
    "  add.u64 %rd5, %rd0, %rd4; ld.global.u16 %hu0, [%rd5];\n"
    "  cvt.u32.u16 %u0, %hu0; shl.b32 %u1, %u0, 16; mov.b32 %f0, %u1;\n"
    "  cvt.u64.s32 %rd6, %r7;\n"
    "  setp.ne.s32 %p2, %r9, 0; @%p2 bra L_B_F32;\n"
    "  shl.b64 %rd6, %rd6, 1; add.u64 %rd7, %rd1, %rd6; ld.global.u16 %hu1, [%rd7];\n"
    "  cvt.u32.u16 %u2, %hu1; shl.b32 %u3, %u2, 16; mov.b32 %f1, %u3; bra L_ADD;\n"
    "L_B_F32:\n"
    "  shl.b64 %rd6, %rd6, 2; add.u64 %rd7, %rd1, %rd6; ld.global.f32 %f1, [%rd7];\n"
    "L_ADD:\n"
    "  add.f32 %f0, %f0, %f1; setp.ne.s32 %p1, %r2, 0; @!%p1 bra L_ST; max.f32 %f0, %f0, 0.0;\n"
    "L_ST:\n"
    "  cvt.rn.bf16.f32 %hb0, %f0; add.u64 %rd5, %rd2, %rd4; st.global.u16 [%rd5], %hb0;\n"
    "L_END: ret;\n"
    "}\n"
    /* 6. Fused ReLU Backward + Bias Grad Reduction BF16 (dbias may be bf16 or f32) */
    ".visible .entry alien_v2_relu_bias_bwd_bf16(\n"
    "  .param .u64 p_y, .param .u64 p_dy, .param .u64 p_dx, .param .u64 p_dbias,\n"
    "  .param .s32 p_B, .param .s32 p_C, .param .s32 p_do_relu, .param .s32 p_dbias_f32\n"
    ") {\n"
    "  .shared .align 4 .f32 s_sum[128];\n"
    "  .reg .pred %p<3>; .reg .s32 %r<10>; .reg .u32 %u<4>; .reg .u16 %hu<2>; .reg .b16 %hb0;\n"
    "  .reg .u64 %rd<10>; .reg .f32 %f<5>;\n"
    "  ld.param.u64 %rd0, [p_y]; ld.param.u64 %rd1, [p_dy]; ld.param.u64 %rd2, [p_dx]; ld.param.u64 %rd3, [p_dbias];\n"
    "  ld.param.s32 %r0, [p_B]; ld.param.s32 %r1, [p_C]; ld.param.s32 %r2, [p_do_relu]; ld.param.s32 %r9, [p_dbias_f32];\n"
    "  mov.u32 %r3, %ctaid.x; mov.u32 %r4, %tid.x; setp.ge.s32 %p0, %r3, %r1; @%p0 bra L_END;\n"
    "  mov.f32 %f0, 0.0; mov.s32 %r5, %r4;\n"
    "L_B:\n"
    "  setp.ge.s32 %p1, %r5, %r0; @%p1 bra L_REDUCE;\n"
    "  mad.lo.s32 %r6, %r5, %r1, %r3; cvt.u64.s32 %rd4, %r6; shl.b64 %rd5, %rd4, 1;\n"
    "  add.u64 %rd6, %rd1, %rd5; ld.global.u16 %hu0, [%rd6];\n"
    "  cvt.u32.u16 %u0, %hu0; shl.b32 %u1, %u0, 16; mov.b32 %f1, %u1;\n"
    "  setp.ne.s32 %p2, %r2, 0; @!%p2 bra L_WR;\n"
    "  add.u64 %rd7, %rd0, %rd5; ld.global.u16 %hu1, [%rd7];\n"
    "  cvt.u32.u16 %u2, %hu1; shl.b32 %u3, %u2, 16; mov.b32 %f2, %u3;\n"
    "  setp.gt.f32 %p2, %f2, 0.0; selp.f32 %f1, %f1, 0.0, %p2;\n"
    "L_WR:\n"
    "  cvt.rn.bf16.f32 %hb0, %f1; add.u64 %rd8, %rd2, %rd5; st.global.u16 [%rd8], %hb0;\n"
    "  add.f32 %f0, %f0, %f1; add.s32 %r5, %r5, 128; bra L_B;\n"
    "L_REDUCE:\n"
    "  shl.b32 %r6, %r4, 2; mov.u64 %rd4, s_sum; cvt.u64.u32 %rd5, %r6; add.u64 %rd4, %rd4, %rd5;\n"
    "  st.shared.f32 [%rd4], %f0; bar.sync 0; mov.s32 %r7, 64;\n"
    "L_FOLD:\n"
    "  setp.le.s32 %p1, %r7, 0; @%p1 bra L_ST_B;\n"
    "  setp.lt.s32 %p1, %r4, %r7; @!%p1 bra L_SYNC;\n"
    "  add.s32 %r8, %r4, %r7; shl.b32 %r8, %r8, 2; mov.u64 %rd6, s_sum; cvt.u64.u32 %rd7, %r8;\n"
    "  add.u64 %rd6, %rd6, %rd7; ld.shared.f32 %f3, [%rd4]; ld.shared.f32 %f4, [%rd6];\n"
    "  add.f32 %f3, %f3, %f4; st.shared.f32 [%rd4], %f3;\n"
    "L_SYNC: bar.sync 0; shr.s32 %r7, %r7, 1; bra L_FOLD;\n"
    "L_ST_B:\n"
    "  setp.ne.s32 %p1, %r4, 0; @%p1 bra L_END;\n"
    "  ld.shared.f32 %f3, [s_sum]; cvt.u64.s32 %rd8, %r3;\n"
    "  setp.ne.s32 %p2, %r9, 0; @%p2 bra L_ST_F32;\n"
    "  cvt.rn.bf16.f32 %hb0, %f3; shl.b64 %rd8, %rd8, 1; add.u64 %rd9, %rd3, %rd8; st.global.u16 [%rd9], %hb0; bra L_END;\n"
    "L_ST_F32:\n"
    "  shl.b64 %rd8, %rd8, 2; add.u64 %rd9, %rd3, %rd8; st.global.f32 [%rd9], %f3;\n"
    "L_END: ret;\n"
    "}\n"
    /* 7. Fused Weighted BCEWithLogits Forward + Backward BF16 (FP32 math, bf16 logits/dlogits) */
    ".visible .entry alien_v2_bce_logits_fwd_bwd_bf16(\n"
    "  .param .u64 p_logits, .param .u64 p_labels, .param .u64 p_dlogits,\n"
    "  .param .u64 p_loss_out, .param .s32 p_B, .param .f32 p_pos_weight\n"
    ") {\n"
    "  .reg .pred %p<3>; .reg .s32 %r<6>; .reg .u32 %u<2>; .reg .u16 %hu0; .reg .b16 %hb0;\n"
    "  .reg .u64 %rd<10>; .reg .f32 %f<12>;\n"
    "  ld.param.u64 %rd0, [p_logits]; ld.param.u64 %rd1, [p_labels];\n"
    "  ld.param.u64 %rd2, [p_dlogits]; ld.param.u64 %rd3, [p_loss_out];\n"
    "  ld.param.s32 %r0, [p_B]; ld.param.f32 %f0, [p_pos_weight];\n"
    "  mov.u32 %r1, %ctaid.x; mov.u32 %r2, %ntid.x; mov.u32 %r3, %tid.x;\n"
    "  mad.lo.s32 %r4, %r1, %r2, %r3; setp.ge.s32 %p0, %r4, %r0; @%p0 bra L_END;\n"
    "  cvt.u64.s32 %rd4, %r4; shl.b64 %rd5, %rd4, 1; shl.b64 %rd9, %rd4, 2;\n"
    "  add.u64 %rd6, %rd0, %rd5; ld.global.u16 %hu0, [%rd6];\n"
    "  cvt.u32.u16 %u0, %hu0; shl.b32 %u1, %u0, 16; mov.b32 %f1, %u1;\n"
    "  add.u64 %rd7, %rd1, %rd9; ld.global.f32 %f2, [%rd7];\n"
    "  setp.gt.f32 %p1, %f2, 0.5; selp.f32 %f3, %f0, 1.0, %p1;\n"
    "  neg.f32 %f4, %f1; mul.f32 %f4, %f4, 0f3fb8aa3b; ex2.approx.f32 %f5, %f4;\n"
    "  add.f32 %f5, %f5, 1.0; rcp.rn.f32 %f6, %f5;\n"
    "  sub.f32 %f7, %f6, %f2; mul.f32 %f7, %f7, %f3; cvt.rn.f32.s32 %f8, %r0; div.rn.f32 %f7, %f7, %f8;\n"
    "  cvt.rn.bf16.f32 %hb0, %f7; add.u64 %rd8, %rd2, %rd5; st.global.u16 [%rd8], %hb0;\n"
    "  max.f32 %f9, %f1, 0.0; neg.f32 %f10, %f1; fma.rn.f32 %f9, %f10, %f2, %f9;\n"
    "  abs.f32 %f10, %f1; neg.f32 %f10, %f10; mul.f32 %f10, %f10, 0f3fb8aa3b;\n"
    "  ex2.approx.f32 %f10, %f10; add.f32 %f10, %f10, 1.0; lg2.approx.f32 %f10, %f10;\n"
    "  mul.f32 %f10, %f10, 0f3f317218; add.f32 %f9, %f9, %f10; mul.f32 %f9, %f9, %f3; div.rn.f32 %f9, %f9, %f8;\n"
    "  atom.global.add.f32 %f11, [%rd3], %f9;\n"
    "L_END: ret;\n"
    "}\n"
    /* 8. Fused Mixed-Precision Adam/AdamW Step: FP32 master + BF16 mirror + BF16 grad (64-bit grid-stride
     * element index: a u32 ctaid.x * ntid.x + tid.x wrapped past 2^32 elements) */
    ".visible .entry alien_v2_adam_step_bf16(\n"
    "  .param .u64 p_param_f32, .param .u64 p_param_bf16, .param .u64 p_grad_bf16,\n"
    "  .param .u64 p_m, .param .u64 p_v, .param .u64 p_step_buf, .param .u64 p_n,\n"
    "  .param .f32 p_lr, .param .f32 p_beta1, .param .f32 p_beta2,\n"
    "  .param .f32 p_eps, .param .f32 p_wd, .param .s32 p_coupled, .param .s32 p_grad_f32\n"
    ") {\n"
    "  .reg .pred %p<3>; .reg .u32 %r<4>; .reg .s32 %rs<3>; .reg .u32 %u<2>; .reg .u16 %hu0; .reg .b16 %hb0;\n"
    "  .reg .u64 %rd<16>; .reg .f32 %f<18>;\n"
    "  ld.param.u64 %rd0, [p_param_f32]; ld.param.u64 %rd12, [p_param_bf16]; ld.param.u64 %rd1, [p_grad_bf16];\n"
    "  ld.param.u64 %rd2, [p_m]; ld.param.u64 %rd3, [p_v];\n"
    "  ld.param.u64 %rd4, [p_step_buf]; ld.param.u64 %rd5, [p_n];\n"
    "  ld.param.f32 %f0, [p_lr]; ld.param.f32 %f1, [p_beta1]; ld.param.f32 %f2, [p_beta2];\n"
    "  ld.param.f32 %f3, [p_eps]; ld.param.f32 %f4, [p_wd];\n"
    "  ld.param.s32 %rs0, [p_coupled]; ld.param.s32 %rs1, [p_grad_f32];\n"
    "  mov.u32 %r0, %ctaid.x; mov.u32 %r1, %ntid.x; mov.u32 %r2, %tid.x; mov.u32 %r3, %nctaid.x;\n"
    "  cvt.u64.u32 %rd6, %r2; mad.wide.u32 %rd6, %r0, %r1, %rd6; mul.wide.u32 %rd15, %r3, %r1;\n" /* i, grid stride */
    "  setp.ge.u64 %p0, %rd6, %rd5; @%p0 bra L_END;\n"
    "  ld.global.f32 %f5, [%rd4]; ld.global.f32 %f6, [%rd4 + 4];\n"
    "L_ELEM:\n"
    "  shl.b64 %rd7, %rd6, 2; shl.b64 %rd13, %rd6, 1;\n"
    "  add.u64 %rd8, %rd0, %rd7; ld.global.f32 %f7, [%rd8];\n"
    "  setp.ne.s32 %p2, %rs1, 0; @%p2 bra L_GF32;\n"
    "  add.u64 %rd9, %rd1, %rd13; ld.global.u16 %hu0, [%rd9];\n"
    "  cvt.u32.u16 %u0, %hu0; shl.b32 %u1, %u0, 16; mov.b32 %f8, %u1; bra L_MV;\n"
    "L_GF32:\n"
    "  add.u64 %rd9, %rd1, %rd7; ld.global.f32 %f8, [%rd9];\n"
    "L_MV:\n"
    "  add.u64 %rd10, %rd2, %rd7; ld.global.f32 %f9, [%rd10];\n"
    "  add.u64 %rd11, %rd3, %rd7; ld.global.f32 %f10, [%rd11];\n"
    "  setp.ne.s32 %p1, %rs0, 0; @!%p1 bra L_DECOUPLED;\n"
    "  fma.rn.f32 %f8, %f4, %f7, %f8; bra L_MOM;\n"
    "L_DECOUPLED:\n"
    "  mul.f32 %f11, %f0, %f4; neg.f32 %f11, %f11; fma.rn.f32 %f7, %f11, %f7, %f7;\n"
    "L_MOM:\n"
    "  sub.f32 %f12, 1.0, %f1; mul.f32 %f9, %f1, %f9; fma.rn.f32 %f9, %f12, %f8, %f9;\n"
    "  sub.f32 %f13, 1.0, %f2; mul.f32 %f10, %f2, %f10; mul.f32 %f14, %f8, %f8; fma.rn.f32 %f10, %f13, %f14, %f10;\n"
    "  st.global.f32 [%rd10], %f9; st.global.f32 [%rd11], %f10;\n"
    "  div.rn.f32 %f15, %f9, %f5; div.rn.f32 %f16, %f10, %f6;\n"
    "  sqrt.rn.f32 %f16, %f16; add.f32 %f16, %f16, %f3;\n"
    "  div.rn.f32 %f17, %f15, %f16; neg.f32 %f17, %f17; fma.rn.f32 %f7, %f0, %f17, %f7;\n"
    "  st.global.f32 [%rd8], %f7;\n"
    "  cvt.rn.bf16.f32 %hb0, %f7; add.u64 %rd14, %rd12, %rd13; st.global.u16 [%rd14], %hb0;\n"
    "  add.u64 %rd6, %rd6, %rd15; setp.lt.u64 %p0, %rd6, %rd5; @%p0 bra L_ELEM;\n"
    "L_END: ret;\n"
    "}\n"
    /* 9. BF16 2D<->3D slice copy helpers */
    ".visible .entry alien_v2_copy_2d_to_3d_bf16(\n"
    "  .param .u64 p_src, .param .u64 p_dst, .param .s32 p_B, .param .s32 p_F, .param .s32 p_D, .param .s32 p_fidx\n"
    ") {\n"
    "  .reg .pred %p0; .reg .s32 %r<10>; .reg .u64 %rd<8>; .reg .u16 %h0;\n"
    "  ld.param.u64 %rd0, [p_src]; ld.param.u64 %rd1, [p_dst];\n"
    "  ld.param.s32 %r0, [p_B]; ld.param.s32 %r1, [p_F]; ld.param.s32 %r2, [p_D]; ld.param.s32 %r3, [p_fidx];\n"
    "  mov.u32 %r4, %ctaid.x; mov.u32 %r5, %ntid.x; mov.u32 %r6, %tid.x;\n"
    "  mad.lo.s32 %r7, %r4, %r5, %r6; mul.lo.s32 %r8, %r0, %r2; setp.ge.s32 %p0, %r7, %r8; @%p0 bra L_END;\n"
    "  div.s32 %r8, %r7, %r2; rem.s32 %r9, %r7, %r2;\n"
    "  cvt.u64.s32 %rd2, %r7; shl.b64 %rd2, %rd2, 1; add.u64 %rd3, %rd0, %rd2; ld.global.u16 %h0, [%rd3];\n"
    "  mad.lo.s32 %r8, %r8, %r1, %r3; mad.lo.s32 %r8, %r8, %r2, %r9;\n"
    "  cvt.u64.s32 %rd4, %r8; shl.b64 %rd4, %rd4, 1; add.u64 %rd5, %rd1, %rd4; st.global.u16 [%rd5], %h0;\n"
    "L_END: ret;\n"
    "}\n"
    ".visible .entry alien_v2_copy_3d_to_2d_bf16(\n"
    "  .param .u64 p_src, .param .u64 p_dst, .param .s32 p_B, .param .s32 p_F, .param .s32 p_D, .param .s32 p_fidx\n"
    ") {\n"
    "  .reg .pred %p0; .reg .s32 %r<10>; .reg .u64 %rd<8>; .reg .u16 %h0;\n"
    "  ld.param.u64 %rd0, [p_src]; ld.param.u64 %rd1, [p_dst];\n"
    "  ld.param.s32 %r0, [p_B]; ld.param.s32 %r1, [p_F]; ld.param.s32 %r2, [p_D]; ld.param.s32 %r3, [p_fidx];\n"
    "  mov.u32 %r4, %ctaid.x; mov.u32 %r5, %ntid.x; mov.u32 %r6, %tid.x;\n"
    "  mad.lo.s32 %r7, %r4, %r5, %r6; mul.lo.s32 %r8, %r0, %r2; setp.ge.s32 %p0, %r7, %r8; @%p0 bra L_END;\n"
    "  div.s32 %r8, %r7, %r2; rem.s32 %r9, %r7, %r2;\n"
    "  mad.lo.s32 %r8, %r8, %r1, %r3; mad.lo.s32 %r8, %r8, %r2, %r9;\n"
    "  cvt.u64.s32 %rd4, %r8; shl.b64 %rd4, %rd4, 1; add.u64 %rd5, %rd0, %rd4; ld.global.u16 %h0, [%rd5];\n"
    "  cvt.u64.s32 %rd2, %r7; shl.b64 %rd2, %rd2, 1; add.u64 %rd3, %rd1, %rd2; st.global.u16 [%rd3], %h0;\n"
    "L_END: ret;\n"
    "}\n"
    /* 10. BF16 2D column-slice copy */
    ".visible .entry alien_v2_copy_2d_slice_bf16(\n"
    "  .param .u64 p_src, .param .u64 p_dst,\n"
    "  .param .s32 p_B, .param .s32 p_ss, .param .s32 p_so,\n"
    "  .param .s32 p_ds, .param .s32 p_do, .param .s32 p_w\n"
    ") {\n"
    "  .reg .pred %p0; .reg .s32 %r<12>; .reg .u64 %rd<8>; .reg .u16 %h0;\n"
    "  ld.param.u64 %rd0, [p_src]; ld.param.u64 %rd1, [p_dst];\n"
    "  ld.param.s32 %r0, [p_B]; ld.param.s32 %r1, [p_ss]; ld.param.s32 %r2, [p_so];\n"
    "  ld.param.s32 %r3, [p_ds]; ld.param.s32 %r4, [p_do]; ld.param.s32 %r5, [p_w];\n"
    "  mov.u32 %r6, %ctaid.x; mov.u32 %r7, %ntid.x; mov.u32 %r8, %tid.x;\n"
    "  mad.lo.s32 %r9, %r6, %r7, %r8; mul.lo.s32 %r10, %r0, %r5; setp.ge.s32 %p0, %r9, %r10; @%p0 bra L_END;\n"
    "  div.s32 %r10, %r9, %r5; rem.s32 %r11, %r9, %r5;\n"
    "  mad.lo.s32 %r6, %r10, %r1, %r2; add.s32 %r6, %r6, %r11;\n"
    "  cvt.u64.s32 %rd2, %r6; shl.b64 %rd2, %rd2, 1; add.u64 %rd3, %rd0, %rd2; ld.global.u16 %h0, [%rd3];\n"
    "  mad.lo.s32 %r7, %r10, %r3, %r4; add.s32 %r7, %r7, %r11;\n"
    "  cvt.u64.s32 %rd4, %r7; shl.b64 %rd4, %rd4, 1; add.u64 %rd5, %rd1, %rd4; st.global.u16 [%rd5], %h0;\n"
    "L_END: ret;\n"
    "}\n"
    /* 10b. Scaled BF16 2D column-slice copy (64-bit offsets, optional scale) */
    ".visible .entry alien_v2_copy_2d_slice_scaled_bf16(\n"
    "  .param .u64 p_src, .param .u64 p_dst,\n"
    "  .param .s32 p_B, .param .u64 p_ss, .param .u64 p_so,\n"
    "  .param .u64 p_ds, .param .u64 p_do, .param .s32 p_w, .param .f32 p_scale\n"
    ") {\n"
    "  .reg .pred %p<2>; .reg .s32 %r<7>; .reg .u32 %u<2>; .reg .u16 %hu0; .reg .b16 %hb0;\n"
    "  .reg .u64 %rd<12>; .reg .f32 %f<2>;\n"
    "  ld.param.u64 %rd0, [p_src]; ld.param.u64 %rd1, [p_dst];\n"
    "  ld.param.s32 %r0, [p_B]; ld.param.u64 %rd2, [p_ss]; ld.param.u64 %rd3, [p_so];\n"
    "  ld.param.u64 %rd4, [p_ds]; ld.param.u64 %rd5, [p_do]; ld.param.s32 %r1, [p_w]; ld.param.f32 %f1, [p_scale];\n"
    "  mov.u32 %r2, %ctaid.y; mov.u32 %r3, %ctaid.x; mov.u32 %r4, %ntid.x; mov.u32 %r5, %tid.x;\n"
    "  mad.lo.s32 %r6, %r3, %r4, %r5;\n"
    "  setp.ge.s32 %p0, %r2, %r0; setp.ge.s32 %p1, %r6, %r1; or.pred %p0, %p0, %p1; @%p0 bra L_END;\n"
    "  cvt.u64.s32 %rd6, %r2; cvt.u64.s32 %rd7, %r6;\n"
    "  mad.lo.u64 %rd8, %rd6, %rd2, %rd3; add.u64 %rd8, %rd8, %rd7; shl.b64 %rd8, %rd8, 1;\n"
    "  add.u64 %rd9, %rd0, %rd8; ld.global.u16 %hu0, [%rd9];\n"
    "  mad.lo.u64 %rd10, %rd6, %rd4, %rd5; add.u64 %rd10, %rd10, %rd7; shl.b64 %rd10, %rd10, 1;\n"
    "  add.u64 %rd11, %rd1, %rd10;\n"
    "  setp.eq.f32 %p0, %f1, 0f3f800000; @%p0 bra L_RAW;\n"
    "  cvt.u32.u16 %u0, %hu0; shl.b32 %u1, %u0, 16; mov.b32 %f0, %u1;\n"
    "  mul.rn.f32 %f0, %f0, %f1; cvt.rn.bf16.f32 %hb0, %f0; st.global.u16 [%rd11], %hb0; bra L_END;\n"
    "L_RAW:\n"
    "  st.global.u16 [%rd11], %hu0;\n"
    "L_END: ret;\n"
    "}\n"
    /* 11. Unpack NCCL AllGather sharded embeddings [W, B, T_local, D] -> all_f [B, F_total, D] at f_off */
    ".visible .entry alien_v2_unpack_sharded_bf16(\n"
    "  .param .u64 p_gathered, .param .u64 p_all_f,\n"
    "  .param .s32 p_W, .param .s32 p_B, .param .s32 p_Tloc, .param .s32 p_D,\n"
    "  .param .s32 p_Ftot, .param .s32 p_foff\n"
    ") {\n"
    "  .reg .pred %p0; .reg .s32 %r<16>; .reg .u64 %rd<10>; .reg .u16 %h0;\n"
    "  ld.param.u64 %rd0, [p_gathered]; ld.param.u64 %rd1, [p_all_f];\n"
    "  ld.param.s32 %r0, [p_W]; ld.param.s32 %r1, [p_B]; ld.param.s32 %r2, [p_Tloc];\n"
    "  ld.param.s32 %r3, [p_D]; ld.param.s32 %r4, [p_Ftot]; ld.param.s32 %r5, [p_foff];\n"
    "  mov.u32 %r6, %ctaid.x; mov.u32 %r7, %ntid.x; mov.u32 %r8, %tid.x;\n"
    "  mad.lo.s32 %r9, %r6, %r7, %r8;\n"
    "  mul.lo.s32 %r10, %r0, %r1; mul.lo.s32 %r10, %r10, %r2; mul.lo.s32 %r10, %r10, %r3;\n"
    "  setp.ge.s32 %p0, %r9, %r10; @%p0 bra L_END;\n"
    "  cvt.u64.s32 %rd2, %r9; shl.b64 %rd2, %rd2, 1; add.u64 %rd3, %rd0, %rd2; ld.global.u16 %h0, [%rd3];\n"
    "  rem.s32 %r11, %r9, %r3; div.s32 %r12, %r9, %r3;\n" /* d, wbt */
    "  rem.s32 %r13, %r12, %r2; div.s32 %r12, %r12, %r2;\n" /* tloc, wb */
    "  rem.s32 %r14, %r12, %r1; div.s32 %r15, %r12, %r1;\n" /* b, w */
    "  mad.lo.s32 %r15, %r15, %r2, %r13; add.s32 %r15, %r15, %r5;\n" /* f = w*Tloc + tloc + foff */
    "  mad.lo.s32 %r14, %r14, %r4, %r15; mad.lo.s32 %r14, %r14, %r3, %r11;\n"
    "  cvt.u64.s32 %rd4, %r14; shl.b64 %rd4, %rd4, 1; add.u64 %rd5, %rd1, %rd4; st.global.u16 [%rd5], %h0;\n"
    "L_END: ret;\n"
    "}\n";

static bool rt_cuda_ensure_recsys_v2_mod(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.recsys_v2_mod) return true;
    if (!st->is_cuda || !st->cu.loaded) {
        if (errcode) strcpy(errcode, "ERR_NO_CUDA");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "CUDA not initialized");
        return false;
    }
    CUmodule mod = NULL;
    CUresult r = st->cu.cuModuleLoadDataEx(&mod, RT_CUDA_RECSYS_V2_PTX, 0, NULL, NULL);
    if (r != CUDA_SUCCESS || !mod) {
        if (errcode) strcpy(errcode, "ERR_CUDA");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "cuModuleLoadDataEx(recsys_v2) failed: %d", r);
        return false;
    }
    bool ok = true;
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_v2_tbe_fwd_bf16_vec,    mod, "alien_v2_tbe_fwd_bf16_vec") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_v2_tbe_fwd_bf16_scalar, mod, "alien_v2_tbe_fwd_bf16_scalar") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_v2_tbe_fwd_f16_vec,     mod, "alien_v2_tbe_fwd_f16_vec") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_v2_tbe_fwd_f16_scalar,  mod, "alien_v2_tbe_fwd_f16_scalar") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_v2_tbe_ht_clear,        mod, "alien_v2_tbe_ht_clear") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_v2_tbe_dedup_insert,    mod, "alien_v2_tbe_dedup_insert") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_v2_tbe_dedup_lookup,    mod, "alien_v2_tbe_dedup_lookup") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_v2_tbe_zero_grads,      mod, "alien_v2_tbe_bwd_zero_grads") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_v2_tbe_zero_grads_v4,   mod, "alien_v2_tbe_bwd_zero_grads_v4") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_v2_tbe_bwd_accum_bf16,  mod, "alien_v2_tbe_bwd_accum_bf16") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_v2_tbe_adagrad_bf16,    mod, "alien_v2_tbe_adagrad_apply_bf16") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_v2_tbe_adagrad_bf16_vec,mod, "alien_v2_tbe_adagrad_apply_bf16_vec") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_v2_tbe_bwd_accum_f16,   mod, "alien_v2_tbe_bwd_accum_f16") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_v2_tbe_adagrad_f16,     mod, "alien_v2_tbe_adagrad_apply_f16") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_v2_interact_fwd_bf16,   mod, "alien_v2_dlrm_interact_fwd_bf16") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_v2_interact_bwd_bf16,   mod, "alien_v2_dlrm_interact_bwd_bf16") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_v2_interact_bwd_bf16_smem, mod, "alien_v2_dlrm_interact_bwd_bf16_smem") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_v2_bias_relu_fwd_bf16,  mod, "alien_v2_bias_relu_fwd_bf16") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_v2_relu_bias_bwd_bf16,  mod, "alien_v2_relu_bias_bwd_bf16") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_v2_bce_fwd_bwd_bf16,    mod, "alien_v2_bce_logits_fwd_bwd_bf16") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_v2_adam_step_bf16,      mod, "alien_v2_adam_step_bf16") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_v2_copy_2d_to_3d_bf16,  mod, "alien_v2_copy_2d_to_3d_bf16") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_v2_copy_3d_to_2d_bf16,  mod, "alien_v2_copy_3d_to_2d_bf16") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_v2_copy_2d_slice_bf16,  mod, "alien_v2_copy_2d_slice_bf16") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_v2_copy_2d_slice_scaled_bf16, mod, "alien_v2_copy_2d_slice_scaled_bf16") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_v2_unpack_sharded_bf16, mod, "alien_v2_unpack_sharded_bf16") == CUDA_SUCCESS);
    if (!ok) {
        st->cu.cuModuleUnload(mod);
        if (errcode) strcpy(errcode, "ERR_CUDA");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "cuModuleGetFunction(recsys_v2) failed");
        return false;
    }
    st->cu.recsys_v2_mod = mod;
    return true;
}

/* -------------------------------------------------------------------------
 * Host-side operand checks. The PTX kernels index raw device pointers with
 * caller-supplied dims, many of them in s32, so every operand is checked for
 * device, dtype, element count and aliasing before launch (as the f32 RecSys
 * ops in rt_cuda_recsys.h do). Products go through rt_rs_mul3 (-1 on overflow).
 * ------------------------------------------------------------------------- */

/* Live CUDA slot of dtype dt holding at least need elements; need < 0 (an overflowed product) never fits. */
static bool rt_rs2_slot(const RtSlot *s, RtDtype dt, int64_t need) {
    return s && s->is_cuda && s->dev_ptr && s->dtype == dt && need >= 0 && s->numel >= need;
}

/* True when no two of the n slots share a device buffer: a kernel that writes one operand while
 * other threads read or write an aliased one races on the GPU. */
static bool rt_rs2_distinct(RtSlot *const *slots, size_t n) {
    for (size_t i = 0; i < n; ++i) {
        for (size_t j = 0; j < i; ++j) {
            if (slots[i]->dev_ptr == slots[j]->dev_ptr) return false;
        }
    }
    return true;
}

/* Reports ERR_INVALID_ARG "<op>: <msg>" and returns false. */
static bool rt_rs2_fail(const char *op, const char *msg, char *errcode, char *errbuf, size_t errsz) {
    strcpy(errcode, "ERR_INVALID_ARG");
    snprintf(errbuf, errsz, "%s: %s", op, msg);
    return false;
}

/* Shared TBE_FWD / TBE_BWD_ADAGRAD (bf16/f16) layout checks. Launches use grid.y = T and the
 * kernels form bag ids in s32 (up to B * T + 63 with the launch rounding); they clamp bag
 * offsets to nnz_cap and skip indices outside their table or past total_rows, both returned
 * here for the launch. */
static bool rt_rs2_tbe_check(const char *op, RtDtype dt, RtSlot *tables, RtSlot *row_offs, RtSlot *indices,
                             RtSlot *offsets, RtSlot *out, int32_t B, int32_t T, int32_t D,
                             int32_t out_F, int32_t out_f_off, uint64_t *total_rows, int32_t *nnz_cap,
                             char *errcode, char *errbuf, size_t errsz) {
    if (B <= 0 || T <= 0 || T > 65535 || D <= 0 || D > 1024 || out_F <= 0 || out_f_off < 0 ||
        (int64_t)out_f_off + (int64_t)T > (int64_t)out_F || (int64_t)B * (int64_t)T > (int64_t)INT32_MAX - 64) {
        return rt_rs2_fail(op, "bad dims (need B > 0, 0 < T <= 65535, 0 < D <= 1024, "
                           "0 <= out_f_off, out_f_off + T <= out_F, B * T <= 2^31 - 65)", errcode, errbuf, errsz);
    }
    if (!rt_rs2_slot(tables, dt, D) || !rt_rs2_slot(row_offs, DT_I64, T) || !rt_rs2_slot(indices, DT_I32, 0) ||
        !rt_rs2_slot(offsets, DT_I32, (int64_t)B * T + 1) || !rt_rs2_slot(out, dt, rt_rs_mul3(B, out_F, D))) {
        return rt_rs2_fail(op, "operands must be CUDA slots of the expected dtypes and sizes", errcode, errbuf, errsz);
    }
    /* A partial trailing row means tables does not hold [rows, D] data (total_rows = numel / D would
     * silently drop it), so reject it as the f32 TBE does. */
    if (tables->numel % D) return rt_rs2_fail(op, "tables must hold whole rows (numel % D == 0)", errcode, errbuf, errsz);
    if (indices->numel > (int64_t)INT32_MAX) return rt_rs2_fail(op, "indices must have <= 2^31-1 elements", errcode, errbuf, errsz);
    *total_rows = (uint64_t)(tables->numel / D);
    *nnz_cap = (int32_t)indices->numel;
    return true;
}

static bool rt_recsys_v2_tbe_fwd(RtState *st, RtDtype expect_dt,
                                 RtSlot *tables, RtSlot *row_offs,
                                 RtSlot *indices, RtSlot *offsets, RtSlot *out,
                                 int32_t B, int32_t T, int32_t D, int32_t out_F,
                                 int32_t out_f_off, int32_t mode_mean,
                                 char *errcode, char *errbuf, size_t errsz) {
    if (!rt_cuda_ensure_recsys_v2_mod(st, errcode, errbuf, errsz)) return false;
    const char *op = expect_dt == DT_BF16 ? "TBE_FWD_BF16" : "TBE_FWD_F16";
    uint64_t total_rows = 0;
    int32_t nnz_cap = 0;
    if (!rt_rs2_tbe_check(op, expect_dt, tables, row_offs, indices, offsets, out, B, T, D, out_F, out_f_off,
                          &total_rows, &nnz_cap, errcode, errbuf, errsz)) {
        return false;
    }
    if (out == tables) return rt_rs2_fail(op, "out must not alias tables", errcode, errbuf, errsz);
    CUdeviceptr p0 = tables->dev_ptr, p1 = row_offs->dev_ptr, p2 = indices->dev_ptr,
                p3 = offsets->dev_ptr, p4 = out->dev_ptr;
    void *params[13] = { &p0, &p1, &p2, &p3, &p4, &B, &T, &D, &out_F, &out_f_off, &mode_mean,
                         &total_rows, &nnz_cap };
    bool use_vec = ((D & 7) == 0) && ((p0 & 15ULL) == 0ULL) && ((p4 & 15ULL) == 0ULL);
    CUresult r;
    if (use_vec) {
        unsigned int d_vecs = (unsigned int)(D >> 3);
        unsigned int bags_per_blk = (d_vecs < 128u) ? (128u / d_vecs) : 1u;
        if (bags_per_blk > 32u) bags_per_blk = 32u;
        if (bags_per_blk > (unsigned int)B) bags_per_blk = (unsigned int)B;
        unsigned int gx = ((unsigned int)B + bags_per_blk - 1u) / bags_per_blk;
        CUfunction fn = (expect_dt == DT_BF16) ? st->cu.fn_v2_tbe_fwd_bf16_vec : st->cu.fn_v2_tbe_fwd_f16_vec;
        r = st->cu.cuLaunchKernel(fn, gx, (unsigned int)T, 1u,
                                  d_vecs, bags_per_blk, 1u, 0, st->cu.stream, params, NULL);
    } else {
        CUfunction fn = (expect_dt == DT_BF16) ? st->cu.fn_v2_tbe_fwd_bf16_scalar : st->cu.fn_v2_tbe_fwd_f16_scalar;
        r = st->cu.cuLaunchKernel(fn, (unsigned int)B, (unsigned int)T, 1u,
                                  (unsigned int)D, 1u, 1u, 0, st->cu.stream, params, NULL);
    }
    if (r != CUDA_SUCCESS) {
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "TBE_FWD_%s launch failed: %d", expect_dt == DT_BF16 ? "BF16" : "F16", r);
        return false;
    }
    st->cuda_launches++;
    return true;
}

static bool rt_recsys_v2_tbe_bwd_adagrad(RtState *st, RtDtype expect_dt,
                                         RtSlot *tables, RtSlot *row_acc,
                                         RtSlot *row_offs, RtSlot *indices, RtSlot *offsets,
                                         RtSlot *dout,
                                         RtSlot *ht_keys, RtSlot *ht_slots,
                                         RtSlot *active_rows, RtSlot *active_cnt,
                                         RtSlot *nnz_slot, RtSlot *active_grads,
                                         int32_t B, int32_t T, int32_t D,
                                         int32_t out_F, int32_t out_f_off, int32_t mode_mean,
                                         int32_t ht_cap, int32_t max_active,
                                         float lr, float eps,
                                         char *errcode, char *errbuf, size_t errsz) {
    if (!rt_cuda_ensure_recsys_v2_mod(st, errcode, errbuf, errsz)) return false;
    const char *op = expect_dt == DT_BF16 ? "TBE_BWD_ADAGRAD_BF16" : "TBE_BWD_ADAGRAD_F16";
    uint64_t total_rows = 0;
    int32_t nnz_cap = 0;
    if (!rt_rs2_tbe_check(op, expect_dt, tables, row_offs, indices, offsets, dout, B, T, D, out_F, out_f_off,
                          &total_rows, &nnz_cap, errcode, errbuf, errsz)) {
        return false;
    }
    /* Hash keys and active rows are s32 global row ids. */
    if (total_rows > (uint64_t)INT32_MAX) {
        return rt_rs2_fail(op, "total table rows must be <= 2^31-1", errcode, errbuf, errsz);
    }
    /* Unique active rows are bounded by min(nnz, total_rows). The open-addressing insert only
     * terminates while an empty bucket remains, and every active row needs an active_rows /
     * active_grads slot, so both capacities must cover that bound (else GPU hang / OOB write). */
    int64_t uniq = (int64_t)nnz_cap < (int64_t)total_rows ? (int64_t)nnz_cap : (int64_t)total_rows;
    if (ht_cap < 2 || (ht_cap & (ht_cap - 1)) != 0 || (int64_t)ht_cap <= uniq ||
        max_active <= 0 || (int64_t)max_active < uniq) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "%s: need power-of-2 ht_cap > %lld and max_active >= %lld (min(nnz, total_rows))",
                 op, (long long)uniq, (long long)uniq);
        return false;
    }
    if (!(lr >= 0.0f) || !(eps > 0.0f) || !isfinite(lr) || !isfinite(eps))
        return rt_rs2_fail(op, "need finite lr >= 0 and eps > 0", errcode, errbuf, errsz);
    if (!rt_rs2_slot(row_acc, DT_F32, (int64_t)total_rows) ||
        !rt_rs2_slot(ht_keys, DT_I32, ht_cap) || !rt_rs2_slot(ht_slots, DT_I32, ht_cap) ||
        !rt_rs2_slot(active_rows, DT_I32, max_active) || !rt_rs2_slot(active_cnt, DT_I32, 1) ||
        !rt_rs2_slot(nnz_slot, DT_I32, nnz_cap) ||
        !rt_rs2_slot(active_grads, DT_F32, rt_rs_mul3(max_active, D, 1))) {
        return rt_rs2_fail(op, "row_acc/active_grads must be f32 and ht_keys/ht_slots/active_rows/active_cnt/nnz_slot "
                           "i32 CUDA slots holding >= total_rows, max_active*D, ht_cap, ht_cap, max_active, 1 and nnz "
                           "elements", errcode, errbuf, errsz);
    }
    RtSlot *slots[12] = { tables, row_acc, row_offs, indices, offsets, dout, ht_keys, ht_slots,
                          active_rows, active_cnt, nnz_slot, active_grads };
    if (!rt_rs2_distinct(slots, 12)) return rt_rs2_fail(op, "operands must be 12 distinct slots", errcode, errbuf, errsz);
    int32_t mask = ht_cap - 1;
    CUdeviceptr pt = tables->dev_ptr, pa = row_acc->dev_ptr, pro = row_offs->dev_ptr,
                pi = indices->dev_ptr, po = offsets->dev_ptr, pdo = dout->dev_ptr,
                phk = ht_keys->dev_ptr, phs = ht_slots->dev_ptr, par = active_rows->dev_ptr,
                pac = active_cnt->dev_ptr, pns = nnz_slot->dev_ptr, pag = active_grads->dev_ptr;
    CUresult r;
    /* 1. Clear hash table + active_cnt */
    {
        void *p[4] = { &phk, &phs, &pac, &ht_cap };
        unsigned int gx = (unsigned int)((ht_cap + 255) / 256);
        r = st->cu.cuLaunchKernel(st->cu.fn_v2_tbe_ht_clear, gx, 1u, 1u, 256u, 1u, 1u, 0, st->cu.stream, p, NULL);
        if (r != CUDA_SUCCESS) goto fail;
        st->cuda_launches++;
    }
    /* 2. Pass 1: Warp-parallel CAS-insert unique active global rows (16 threads/bag x 8 bags/blk);
     * invalid indices are skipped and the probe count and active slots are capped on device. */
    {
        void *p[13] = { &pro, &pi, &po, &phk, &phs, &par, &pac, &B, &T, &mask, &total_rows, &nnz_cap, &max_active };
        unsigned int gx = (unsigned int)(((int64_t)B * (int64_t)T + 7) / 8);
        r = st->cu.cuLaunchKernel(st->cu.fn_v2_tbe_dedup_insert, gx, 1u, 1u, 16u, 8u, 1u, 0, st->cu.stream, p, NULL);
        if (r != CUDA_SUCCESS) goto fail;
        st->cuda_launches++;
    }
    /* 3. Pass 2: Warp-parallel lookup nnz_slot[k] (16 threads/bag x 8 bags/blk; -1 = invalid index) */
    {
        void *p[11] = { &pro, &pi, &po, &phk, &phs, &pns, &B, &T, &mask, &total_rows, &nnz_cap };
        unsigned int gx = (unsigned int)(((int64_t)B * (int64_t)T + 7) / 8);
        r = st->cu.cuLaunchKernel(st->cu.fn_v2_tbe_dedup_lookup, gx, 1u, 1u, 16u, 8u, 1u, 0, st->cu.stream, p, NULL);
        if (r != CUDA_SUCCESS) goto fail;
        st->cuda_launches++;
    }
    /* 4. Zero active_grads[0..active_cnt * D) (128-bit v4.f32 flat path when D%4==0) */
    {
        void *p[3] = { &pag, &pac, &D };
        if ((D & 3) == 0 && (pag & 15ULL) == 0ULL) {
            uint64_t total_v4 = (uint64_t)max_active * (uint64_t)(D >> 2);
            unsigned int gx = (unsigned int)((total_v4 + 255ULL) / 256ULL);
            r = st->cu.cuLaunchKernel(st->cu.fn_v2_tbe_zero_grads_v4, gx, 1u, 1u,
                                      256u, 1u, 1u, 0, st->cu.stream, p, NULL);
        } else {
            unsigned int bx = (D < 256) ? (unsigned int)D : 256u;
            r = st->cu.cuLaunchKernel(st->cu.fn_v2_tbe_zero_grads, (unsigned int)max_active, 1u, 1u,
                                      bx, 1u, 1u, 0, st->cu.stream, p, NULL);
        }
        if (r != CUDA_SUCCESS) goto fail;
        st->cuda_launches++;
    }
    /* 5. Accumulate bf16/f16 bag grads into f32 active_grads */
    {
        void *p[11] = { &pdo, &po, &pns, &pag, &B, &T, &D, &out_F, &out_f_off, &mode_mean, &nnz_cap };
        CUfunction fn = (expect_dt == DT_BF16) ? st->cu.fn_v2_tbe_bwd_accum_bf16 : st->cu.fn_v2_tbe_bwd_accum_f16;
        r = st->cu.cuLaunchKernel(fn, (unsigned int)B, (unsigned int)T, 1u,
                                  (unsigned int)D, 1u, 1u, 0, st->cu.stream, p, NULL);
        if (r != CUDA_SUCCESS) goto fail;
        st->cuda_launches++;
    }
    /* 6. Sparse active-row-only RowWiseAdagrad update (128-bit warp-shuffle fast path for D in {64,128,256}) */
    {
        void *p[8] = { &pt, &pa, &par, &pag, &pac, &D, &lr, &eps };
        if (expect_dt == DT_BF16 && (D == 64 || D == 128 || D == 256) &&
            (pt & 15ULL) == 0ULL && (pag & 15ULL) == 0ULL) {
            unsigned int d_vecs = (unsigned int)(D >> 3); /* 8, 16, or 32 */
            unsigned int rows_per_blk = 128u / d_vecs;    /* 16, 8, or 4 -> always 128 threads = 4 full warps */
            unsigned int gx = ((unsigned int)max_active + rows_per_blk - 1u) / rows_per_blk;
            r = st->cu.cuLaunchKernel(st->cu.fn_v2_tbe_adagrad_bf16_vec, gx, 1u, 1u,
                                      d_vecs, rows_per_blk, 1u, 0, st->cu.stream, p, NULL);
        } else {
            unsigned int bx = 32u;
            unsigned int d_cap = (D < 256) ? (unsigned int)D : 256u;
            while (bx < d_cap && bx < 256u) bx <<= 1u;
            CUfunction fn = (expect_dt == DT_BF16) ? st->cu.fn_v2_tbe_adagrad_bf16 : st->cu.fn_v2_tbe_adagrad_f16;
            r = st->cu.cuLaunchKernel(fn, (unsigned int)max_active, 1u, 1u,
                                      bx, 1u, 1u, 0, st->cu.stream, p, NULL);
        }
        if (r != CUDA_SUCCESS) goto fail;
        st->cuda_launches++;
    }
    return true;
fail:
    strcpy(errcode, "ERR_CUDA");
    snprintf(errbuf, errsz, "TBE_BWD_ADAGRAD_%s launch failed: %d", expect_dt == DT_BF16 ? "BF16" : "F16", r);
    return false;
}

static bool rt_recsys_v2_interact_fwd_bf16(RtState *st, RtSlot *all_f, RtSlot *pair_i, RtSlot *pair_j, RtSlot *out,
                                           int32_t B, int32_t F, int32_t D, int32_t P,
                                           char *errcode, char *errbuf, size_t errsz) {
    if (!rt_cuda_ensure_recsys_v2_mod(st, errcode, errbuf, errsz)) return false;
    const char *op = "DLRM_INTERACT_FWD_BF16";
    /* The kernel forms F*D and D+P in s32 and strides its output index past D+P by up to 256. */
    if (B <= 0 || F <= 0 || D <= 0 || P < 0 || (int64_t)F * D > INT32_MAX || (int64_t)D + P > (int64_t)INT32_MAX - 256) {
        return rt_rs2_fail(op, "bad dims (need B, F, D > 0, P >= 0, F*D <= 2^31-1 and D+P <= 2^31-257)",
                           errcode, errbuf, errsz);
    }
    if (!rt_rs2_slot(all_f, DT_BF16, rt_rs_mul3(B, F, D)) || !rt_rs2_slot(pair_i, DT_I32, P) ||
        !rt_rs2_slot(pair_j, DT_I32, P) || !rt_rs2_slot(out, DT_BF16, rt_rs_mul3(B, (int64_t)D + P, 1))) {
        return rt_rs2_fail(op, "operands must be CUDA slots of the expected dtypes and sizes", errcode, errbuf, errsz);
    }
    if (out == all_f) return rt_rs2_fail(op, "out must not alias all_f", errcode, errbuf, errsz);
    CUdeviceptr p0 = all_f->dev_ptr, p1 = pair_i->dev_ptr, p2 = pair_j->dev_ptr, p3 = out->dev_ptr;
    void *params[8] = { &p0, &p1, &p2, &p3, &B, &F, &D, &P };
    CUresult r = st->cu.cuLaunchKernel(st->cu.fn_v2_interact_fwd_bf16, (unsigned int)B, 1u, 1u,
                                       256u, 1u, 1u, 0, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) { strcpy(errcode, "ERR_CUDA"); snprintf(errbuf, errsz, "DLRM_INTERACT_FWD_BF16 failed: %d", r); return false; }
    st->cuda_launches++;
    return true;
}

static bool rt_recsys_v2_interact_bwd_bf16(RtState *st, RtSlot *all_f, RtSlot *dout, RtSlot *d_all_f,
                                           int32_t B, int32_t F, int32_t D, int32_t P,
                                           char *errcode, char *errbuf, size_t errsz) {
    if (!rt_cuda_ensure_recsys_v2_mod(st, errcode, errbuf, errsz)) return false;
    const char *op = "DLRM_INTERACT_BWD_BF16";
    /* Both kernels read dout at the canonical upper-triangular pair index of every (i, j), i < j,
     * computed in s32 (i * (i + 1) needs F <= 46340), so P must cover all F*(F-1)/2 pairs. */
    if (B <= 0 || F <= 0 || F > 46340 || D <= 0 || D > 1024 || P < 0 ||
        (int64_t)P < (int64_t)F * (F - 1) / 2 || (int64_t)F * D > INT32_MAX || (int64_t)D + P > INT32_MAX) {
        return rt_rs2_fail(op, "bad dims (need B > 0, 0 < F <= 46340, 0 < D <= 1024, P >= F*(F-1)/2, "
                           "F*D and D+P <= 2^31-1)", errcode, errbuf, errsz);
    }
    if (!rt_rs2_slot(all_f, DT_BF16, rt_rs_mul3(B, F, D)) || !rt_rs2_slot(d_all_f, DT_BF16, rt_rs_mul3(B, F, D)) ||
        !rt_rs2_slot(dout, DT_BF16, rt_rs_mul3(B, (int64_t)D + P, 1))) {
        return rt_rs2_fail(op, "operands must be bf16 CUDA slots of the expected sizes", errcode, errbuf, errsz);
    }
    if (d_all_f == all_f || d_all_f == dout) {
        return rt_rs2_fail(op, "d_all_f must not alias all_f or dout", errcode, errbuf, errsz);
    }
    CUdeviceptr p0 = all_f->dev_ptr, p1 = dout->dev_ptr, p2 = d_all_f->dev_ptr;
    void *params[7] = { &p0, &p1, &p2, &B, &F, &D, &P };
    CUresult r;
    if ((int64_t)F * (int64_t)D <= 4096 && (int64_t)D + (int64_t)P <= 1024) {
        r = st->cu.cuLaunchKernel(st->cu.fn_v2_interact_bwd_bf16_smem, (unsigned int)B, 1u, 1u,
                                  256u, 1u, 1u, 0, st->cu.stream, params, NULL);
    } else {
        r = st->cu.cuLaunchKernel(st->cu.fn_v2_interact_bwd_bf16, (unsigned int)B, (unsigned int)F, 1u,
                                  (unsigned int)D, 1u, 1u, 0, st->cu.stream, params, NULL);
    }
    if (r != CUDA_SUCCESS) { strcpy(errcode, "ERR_CUDA"); snprintf(errbuf, errsz, "DLRM_INTERACT_BWD_BF16 failed: %d", r); return false; }
    st->cuda_launches++;
    return true;
}

static bool rt_recsys_v2_bias_relu_fwd_bf16(RtState *st, RtSlot *x, RtSlot *bias, RtSlot *out,
                                            int32_t B, int32_t C, int32_t do_relu,
                                            char *errcode, char *errbuf, size_t errsz) {
    if (!rt_cuda_ensure_recsys_v2_mod(st, errcode, errbuf, errsz)) return false;
    const char *op = "BIAS_RELU_BF16";
    /* The kernel's flat thread index and B*C are s32 (with up to 255 threads past the end). */
    if (B <= 0 || C <= 0 || (int64_t)B * C > (int64_t)INT32_MAX - 255) {
        return rt_rs2_fail(op, "bad dims (need B, C > 0 and B*C <= 2^31-256)", errcode, errbuf, errsz);
    }
    if (!rt_rs2_slot(x, DT_BF16, (int64_t)B * C) || !rt_rs2_slot(out, DT_BF16, (int64_t)B * C) ||
        !(rt_rs2_slot(bias, DT_BF16, C) || rt_rs2_slot(bias, DT_F32, C))) {
        return rt_rs2_fail(op, "operands must be CUDA slots of the expected dtypes and sizes", errcode, errbuf, errsz);
    }
    /* Thread b * C + c reads bias[c] while thread c writes out[c]; with B == 1 each thread reads and
     * writes only its own element, so an in-place out == bias is safe (as in the f32 BIAS_RELU_FWD). */
    if (B > 1 && out == bias) return rt_rs2_fail(op, "out must not alias bias when B > 1", errcode, errbuf, errsz);
    int32_t bias_f32 = (bias->dtype == DT_F32) ? 1 : 0;
    CUdeviceptr p0 = x->dev_ptr, p1 = bias->dev_ptr, p2 = out->dev_ptr;
    void *params[7] = { &p0, &p1, &p2, &B, &C, &do_relu, &bias_f32 };
    uint64_t total = (uint64_t)B * (uint64_t)C;
    unsigned int gx = (unsigned int)((total + 255ULL) / 256ULL);
    CUresult r = st->cu.cuLaunchKernel(st->cu.fn_v2_bias_relu_fwd_bf16, gx, 1u, 1u, 256u, 1u, 1u, 0, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) { strcpy(errcode, "ERR_CUDA"); snprintf(errbuf, errsz, "BIAS_RELU_BF16 failed: %d", r); return false; }
    st->cuda_launches++;
    return true;
}

static bool rt_recsys_v2_relu_bias_bwd_bf16(RtState *st, RtSlot *y, RtSlot *dy, RtSlot *dx, RtSlot *dbias,
                                            int32_t B, int32_t C, int32_t do_relu,
                                            char *errcode, char *errbuf, size_t errsz) {
    if (!rt_cuda_ensure_recsys_v2_mod(st, errcode, errbuf, errsz)) return false;
    const char *op = "RELU_BIAS_BWD_BF16";
    /* The kernel walks rows b += 128 (up to B + 127) and indexes b * C + c in s32. */
    if (B <= 0 || C <= 0 || B > INT32_MAX - 128 || (int64_t)B * C > INT32_MAX) {
        return rt_rs2_fail(op, "bad dims (need 0 < B <= 2^31-129, C > 0, B*C <= 2^31-1)", errcode, errbuf, errsz);
    }
    if (!rt_rs2_slot(y, DT_BF16, (int64_t)B * C) || !rt_rs2_slot(dy, DT_BF16, (int64_t)B * C) ||
        !rt_rs2_slot(dx, DT_BF16, (int64_t)B * C) ||
        !(rt_rs2_slot(dbias, DT_BF16, C) || rt_rs2_slot(dbias, DT_F32, C))) {
        return rt_rs2_fail(op, "operands must be CUDA slots of the expected dtypes and sizes", errcode, errbuf, errsz);
    }
    if (dbias == y || dbias == dy || dbias == dx) {
        return rt_rs2_fail(op, "dbias must not alias y, dy or dx", errcode, errbuf, errsz);
    }
    int32_t dbias_f32 = (dbias->dtype == DT_F32) ? 1 : 0;
    CUdeviceptr p0 = y->dev_ptr, p1 = dy->dev_ptr, p2 = dx->dev_ptr, p3 = dbias->dev_ptr;
    void *params[8] = { &p0, &p1, &p2, &p3, &B, &C, &do_relu, &dbias_f32 };
    CUresult r = st->cu.cuLaunchKernel(st->cu.fn_v2_relu_bias_bwd_bf16, (unsigned int)C, 1u, 1u,
                                       128u, 1u, 1u, 0, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) { strcpy(errcode, "ERR_CUDA"); snprintf(errbuf, errsz, "RELU_BIAS_BWD_BF16 failed: %d", r); return false; }
    st->cuda_launches++;
    return true;
}

static bool rt_recsys_v2_gemm_into_bf16(RtState *st, RtSlot *A, RtSlot *B, RtSlot *C,
                                        int64_t M, int64_t N, int64_t K, bool ta, bool tb,
                                        char *errcode, char *errbuf, size_t errsz) {
    if (!st || !st->is_cuda || !st->cu.loaded || !st->cublas.loaded || !st->cublas.cublasGemmEx) {
        strcpy(errcode, "ERR_NO_CUDA"); snprintf(errbuf, errsz, "cublasGemmEx not available"); return false;
    }
    if (!A || !B || !C || !A->is_cuda || !B->is_cuda || !C->is_cuda ||
        A->dtype != B->dtype || (A->dtype != DT_BF16 && A->dtype != DT_F16) ||
        (C->dtype != A->dtype && C->dtype != DT_F32)) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "GEMM_INTO_BF16 requires bf16/f16 A,B and matching or f32 C");
        return false;
    }
    if (C == A || C == B) {
        strcpy(errcode, "ERR_INVALID_ARG"); snprintf(errbuf, errsz, "GEMM_INTO_BF16 output C must not alias A or B"); return false;
    }
    if (M < 0 || N < 0 || K < 0 || M > INT_MAX || N > INT_MAX || K > INT_MAX) {
        strcpy(errcode, "ERR_INVALID_ARG"); snprintf(errbuf, errsz, "GEMM_INTO_BF16 dims out of range"); return false;
    }
    int64_t mk = 0, kn = 0, mn = 0;
    if (__builtin_mul_overflow(M, K, &mk) || __builtin_mul_overflow(K, N, &kn) ||
        __builtin_mul_overflow(M, N, &mn) || A->numel < mk || B->numel < kn || C->numel < mn) {
        strcpy(errcode, "ERR_INVALID_ARG"); snprintf(errbuf, errsz, "GEMM_INTO_BF16 buffer mismatch"); return false;
    }
    if (M == 0 || N == 0) return true;
    if (K == 0) {
        size_t zero_bytes = (size_t)mn * rt_dtype_size(C->dtype);
        if (!rt_cublas_zero_slot(st, C, zero_bytes, errbuf, errsz)) { strcpy(errcode, "ERR_CUDA"); return false; }
        return true;
    }
    cublasOperation_t opB = tb ? CUBLAS_OP_T : CUBLAS_OP_N;
    cublasOperation_t opA = ta ? CUBLAS_OP_T : CUBLAS_OP_N;
    int m = (int)N, n = (int)M, k = (int)K;
    int ldb = (int)(tb ? K : N);
    int lda = (int)(ta ? M : K);
    int ldc = (int)N;
    cudaDataType_t dt_ab = (A->dtype == DT_BF16) ? CUDA_R_16BF : CUDA_R_16F;
    cudaDataType_t dt_c = (C->dtype == DT_F32) ? CUDA_R_32F : dt_ab;
    float alpha = 1.0f, beta = 0.0f;
    /* Enable Tensor Core math mode for bf16/f16 GemmEx, then restore pedantic IEEE mode for f32 Sgemm */
    if (st->cublas.cublasSetMathMode) {
        (void)st->cublas.cublasSetMathMode(st->cublas.handle, CUBLAS_DEFAULT_MATH);
    }
    cublasStatus_t status = st->cublas.cublasGemmEx(
        st->cublas.handle, opB, opA, m, n, k,
        &alpha,
        (const void *)(uintptr_t)B->dev_ptr, dt_ab, ldb,
        (const void *)(uintptr_t)A->dev_ptr, dt_ab, lda,
        &beta,
        (void *)(uintptr_t)C->dev_ptr, dt_c, ldc,
        CUBLAS_COMPUTE_32F,
        CUBLAS_GEMM_DEFAULT_TENSOR_OP);
    if (st->cublas.cublasSetMathMode) {
        (void)st->cublas.cublasSetMathMode(st->cublas.handle, CUBLAS_PEDANTIC_MATH);
    }
    if (status != CUBLAS_STATUS_SUCCESS) {
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "GEMM_INTO_BF16 cublasGemmEx failed: status=%d", status);
        return false;
    }
    st->cublas_calls++;
    return true;
}

static bool rt_recsys_v2_bce_fwd_bwd_bf16(RtState *st, RtSlot *logits, RtSlot *labels,
                                          RtSlot *dlogits, RtSlot *loss_out,
                                          int32_t B, float pos_weight,
                                          char *errcode, char *errbuf, size_t errsz) {
    if (!rt_cuda_ensure_recsys_v2_mod(st, errcode, errbuf, errsz)) return false;
    const char *op = "BCE_FWD_BWD_BF16";
    /* The kernel's flat thread index is s32 (with up to 255 threads past B); pos_weight scales the
     * positive-label terms and must be finite and >= 0 (as in the f32 BCE_FWD_BWD). */
    if (B <= 0 || B > INT32_MAX - 255) return rt_rs2_fail(op, "need 0 < B <= 2^31-256", errcode, errbuf, errsz);
    if (!(pos_weight >= 0.0f) || !isfinite(pos_weight)) {
        return rt_rs2_fail(op, "pos_weight must be finite and >= 0", errcode, errbuf, errsz);
    }
    if (!rt_rs2_slot(logits, DT_BF16, B) || !rt_rs2_slot(labels, DT_F32, B) ||
        !rt_rs2_slot(dlogits, DT_BF16, B) || !rt_rs2_slot(loss_out, DT_F32, 1)) {
        return rt_rs2_fail(op, "operands must be CUDA slots of the expected dtypes and sizes", errcode, errbuf, errsz);
    }
    if (loss_out == labels) return rt_rs2_fail(op, "loss_out must not alias labels", errcode, errbuf, errsz);
    if (st->cu.cuMemsetD32Async(loss_out->dev_ptr, 0, 1, st->cu.stream) != CUDA_SUCCESS) {
        strcpy(errcode, "ERR_CUDA"); snprintf(errbuf, errsz, "BCE_FWD_BWD_BF16 zero loss failed"); return false;
    }
    CUdeviceptr p0 = logits->dev_ptr, p1 = labels->dev_ptr, p2 = dlogits->dev_ptr, p3 = loss_out->dev_ptr;
    void *params[6] = { &p0, &p1, &p2, &p3, &B, &pos_weight };
    unsigned int gx = (unsigned int)(((int64_t)B + 255) / 256);
    CUresult r = st->cu.cuLaunchKernel(st->cu.fn_v2_bce_fwd_bwd_bf16, gx, 1u, 1u, 256u, 1u, 1u, 0, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) { strcpy(errcode, "ERR_CUDA"); snprintf(errbuf, errsz, "BCE_FWD_BWD_BF16 failed: %d", r); return false; }
    st->cuda_launches++;
    return true;
}

static bool rt_recsys_v2_adam_step_bf16(RtState *st, RtSlot *param_f32, RtSlot *param_bf16,
                                        RtSlot *grad, RtSlot *m, RtSlot *v, RtSlot *step_buf,
                                        float lr, float beta1, float beta2,
                                        float eps, float wd, int32_t coupled,
                                        char *errcode, char *errbuf, size_t errsz) {
    if (!rt_cuda_ensure_recsys_v2_mod(st, errcode, errbuf, errsz)) return false;
    if (!param_f32 || !param_bf16 || !grad || !m || !v || !step_buf ||
        !param_f32->is_cuda || !param_bf16->is_cuda || !grad->is_cuda ||
        !m->is_cuda || !v->is_cuda || !step_buf->is_cuda ||
        param_f32->dtype != DT_F32 || param_bf16->dtype != DT_BF16 ||
        (grad->dtype != DT_BF16 && grad->dtype != DT_F32) ||
        m->dtype != DT_F32 || v->dtype != DT_F32 || step_buf->dtype != DT_F32 ||
        param_f32->numel != param_bf16->numel || param_f32->numel != grad->numel ||
        param_f32->numel != m->numel || param_f32->numel != v->numel || step_buf->numel < 4) {
        strcpy(errcode, "ERR_INVALID_ARG"); snprintf(errbuf, errsz, "bad ADAM_STEP_BF16 args"); return false;
    }
    RtSlot *slots[6] = { param_f32, param_bf16, grad, m, v, step_buf };
    if (!rt_rs2_distinct(slots, 6)) {
        strcpy(errcode, "ERR_INVALID_ARG"); snprintf(errbuf, errsz, "ADAM_STEP_BF16 slots must be distinct"); return false;
    }
    /* As the f32 ADAM_STEP: lr, wd >= 0, eps > 0 and 0 <= beta1, beta2 < 1, all finite (a negative lr or
     * wd ascends the loss, eps <= 0 can divide by zero, and beta >= 1 stalls or flips the moments). */
    if (!(lr >= 0.0f) || !(eps > 0.0f) || !(wd >= 0.0f) || !isfinite(lr) || !isfinite(eps) || !isfinite(wd) ||
        !(beta1 >= 0.0f && beta1 < 1.0f && beta2 >= 0.0f && beta2 < 1.0f)) {
        return rt_rs2_fail("ADAM_STEP_BF16", "need finite lr >= 0, eps > 0, wd >= 0 and 0 <= beta1, beta2 < 1",
                           errcode, errbuf, errsz);
    }
    if (param_f32->numel == 0) return true;
    uint64_t n = (uint64_t)param_f32->numel;
    int32_t grad_f32 = (grad->dtype == DT_F32) ? 1 : 0;
    CUdeviceptr p0 = param_f32->dev_ptr, p1 = param_bf16->dev_ptr, p2 = grad->dev_ptr,
                p3 = m->dev_ptr, p4 = v->dev_ptr, p5 = step_buf->dev_ptr;
    void *params[14] = { &p0, &p1, &p2, &p3, &p4, &p5, &n, &lr, &beta1, &beta2, &eps, &wd, &coupled, &grad_f32 };
    /* The kernel walks a 64-bit grid-stride element index, so the grid is capped. */
    unsigned int gx = rt_cuda_grid_1d_capped(n, 256u);
    CUresult r = st->cu.cuLaunchKernel(st->cu.fn_v2_adam_step_bf16, gx, 1u, 1u, 256u, 1u, 1u, 0, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) { strcpy(errcode, "ERR_CUDA"); snprintf(errbuf, errsz, "ADAM_STEP_BF16 failed: %d", r); return false; }
    st->cuda_launches++;
    return true;
}

static int rt_cuda_recsys_v2_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                          char *payload, size_t payload_sz,
                                          char *errcode, char *errbuf, size_t errsz) {
    (void)payload_sz;
    payload[0] = '\0';
    if (strcmp(verb, "TBE_FWD_BF16") == 0 || strcmp(verb, "TBE_FWD_F16") == 0) {
        int B = 0, T = 0, D = 0, out_F = 0, out_f_off = 0, mode_mean = 0;
        if (ntoks != 14 ||
            !rt_parse_int(toks[8], &B) || !rt_parse_int(toks[9], &T) || !rt_parse_int(toks[10], &D) ||
            !rt_parse_int(toks[11], &out_F) || !rt_parse_int(toks[12], &out_f_off) || !rt_parse_int(toks[13], &mode_mean)) {
            strcpy(errcode, "ERR_PARSE"); snprintf(errbuf, errsz, "%s expects 11 args", verb); return -1;
        }
        RtDtype dt = (strcmp(verb, "TBE_FWD_BF16") == 0) ? DT_BF16 : DT_F16;
        return rt_recsys_v2_tbe_fwd(st, dt, rt_ext_slot(st, toks[3]), rt_ext_slot(st, toks[4]),
                                    rt_ext_slot(st, toks[5]), rt_ext_slot(st, toks[6]), rt_ext_slot(st, toks[7]),
                                    B, T, D, out_F, out_f_off, mode_mean, errcode, errbuf, errsz) ? 1 : -1;
    }
    if (strcmp(verb, "TBE_BWD_ADAGRAD_BF16") == 0 || strcmp(verb, "TBE_BWD_ADAGRAD_F16") == 0) {
        int B = 0, T = 0, D = 0, out_F = 0, out_f_off = 0, mode_mean = 0, ht_cap = 0, max_active = 0;
        float lr = 0.0f, eps = 0.0f;
        if (ntoks != 25 ||
            !rt_parse_int(toks[15], &B) || !rt_parse_int(toks[16], &T) || !rt_parse_int(toks[17], &D) ||
            !rt_parse_int(toks[18], &out_F) || !rt_parse_int(toks[19], &out_f_off) || !rt_parse_int(toks[20], &mode_mean) ||
            !rt_parse_int(toks[21], &ht_cap) || !rt_parse_int(toks[22], &max_active) ||
            !rt_ext_parse_f32(toks[23], &lr) || !rt_ext_parse_f32(toks[24], &eps)) {
            strcpy(errcode, "ERR_PARSE"); snprintf(errbuf, errsz, "%s expects 22 args", verb); return -1;
        }
        RtDtype dt = (strcmp(verb, "TBE_BWD_ADAGRAD_BF16") == 0) ? DT_BF16 : DT_F16;
        return rt_recsys_v2_tbe_bwd_adagrad(st, dt,
            rt_ext_slot(st, toks[3]),  rt_ext_slot(st, toks[4]),  rt_ext_slot(st, toks[5]),
            rt_ext_slot(st, toks[6]),  rt_ext_slot(st, toks[7]),  rt_ext_slot(st, toks[8]),
            rt_ext_slot(st, toks[9]),  rt_ext_slot(st, toks[10]), rt_ext_slot(st, toks[11]),
            rt_ext_slot(st, toks[12]), rt_ext_slot(st, toks[13]), rt_ext_slot(st, toks[14]),
            B, T, D, out_F, out_f_off, mode_mean, ht_cap, max_active, lr, eps,
            errcode, errbuf, errsz) ? 1 : -1;
    }
    if (strcmp(verb, "DLRM_INTERACT_FWD_BF16") == 0) {
        int B = 0, F = 0, D = 0, P = 0;
        if (ntoks != 11 || !rt_parse_int(toks[7], &B) || !rt_parse_int(toks[8], &F) ||
            !rt_parse_int(toks[9], &D) || !rt_parse_int(toks[10], &P)) {
            strcpy(errcode, "ERR_PARSE"); return -1;
        }
        return rt_recsys_v2_interact_fwd_bf16(st, rt_ext_slot(st, toks[3]), rt_ext_slot(st, toks[4]),
                                              rt_ext_slot(st, toks[5]), rt_ext_slot(st, toks[6]),
                                              B, F, D, P, errcode, errbuf, errsz) ? 1 : -1;
    }
    if (strcmp(verb, "DLRM_INTERACT_BWD_BF16") == 0) {
        int B = 0, F = 0, D = 0, P = 0;
        if (ntoks != 10 || !rt_parse_int(toks[6], &B) || !rt_parse_int(toks[7], &F) ||
            !rt_parse_int(toks[8], &D) || !rt_parse_int(toks[9], &P)) {
            strcpy(errcode, "ERR_PARSE"); return -1;
        }
        return rt_recsys_v2_interact_bwd_bf16(st, rt_ext_slot(st, toks[3]), rt_ext_slot(st, toks[4]),
                                              rt_ext_slot(st, toks[5]), B, F, D, P, errcode, errbuf, errsz) ? 1 : -1;
    }
    if (strcmp(verb, "BIAS_RELU_BF16") == 0 || strcmp(verb, "BIAS_RELU_FWD_BF16") == 0) {
        int B = 0, C = 0, do_relu = 1;
        if (ntoks != 9 || !rt_parse_int(toks[6], &B) || !rt_parse_int(toks[7], &C) || !rt_parse_int(toks[8], &do_relu)) {
            strcpy(errcode, "ERR_PARSE"); return -1;
        }
        return rt_recsys_v2_bias_relu_fwd_bf16(st, rt_ext_slot(st, toks[3]), rt_ext_slot(st, toks[4]),
                                               rt_ext_slot(st, toks[5]), B, C, do_relu, errcode, errbuf, errsz) ? 1 : -1;
    }
    if (strcmp(verb, "RELU_BIAS_BWD_BF16") == 0) {
        int B = 0, C = 0, do_relu = 1;
        if (ntoks != 10 || !rt_parse_int(toks[7], &B) || !rt_parse_int(toks[8], &C) || !rt_parse_int(toks[9], &do_relu)) {
            strcpy(errcode, "ERR_PARSE"); return -1;
        }
        return rt_recsys_v2_relu_bias_bwd_bf16(st, rt_ext_slot(st, toks[3]), rt_ext_slot(st, toks[4]),
                                               rt_ext_slot(st, toks[5]), rt_ext_slot(st, toks[6]),
                                               B, C, do_relu, errcode, errbuf, errsz) ? 1 : -1;
    }
    if (strcmp(verb, "GEMM_INTO_BF16") == 0) {
        int64_t M = 0, N = 0, K = 0, ta = 0, tb = 0;
        if (ntoks != 11 ||
            !rt_parse_i64(toks[6], &M) || !rt_parse_i64(toks[7], &N) || !rt_parse_i64(toks[8], &K) ||
            !rt_parse_i64(toks[9], &ta) || !rt_parse_i64(toks[10], &tb)) {
            strcpy(errcode, "ERR_PARSE"); snprintf(errbuf, errsz, "GEMM_INTO_BF16 expects A B C M N K ta tb"); return -1;
        }
        return rt_recsys_v2_gemm_into_bf16(st, rt_ext_slot(st, toks[3]), rt_ext_slot(st, toks[4]),
                                           rt_ext_slot(st, toks[5]), M, N, K, ta != 0, tb != 0,
                                           errcode, errbuf, errsz) ? 1 : -1;
    }
    if (strcmp(verb, "BCE_FWD_BWD_BF16") == 0) {
        int B = 0; float pw = 1.0f;
        if (ntoks != 9 || !rt_parse_int(toks[7], &B) || !rt_ext_parse_f32(toks[8], &pw)) {
            strcpy(errcode, "ERR_PARSE"); return -1;
        }
        return rt_recsys_v2_bce_fwd_bwd_bf16(st, rt_ext_slot(st, toks[3]), rt_ext_slot(st, toks[4]),
                                             rt_ext_slot(st, toks[5]), rt_ext_slot(st, toks[6]),
                                             B, pw, errcode, errbuf, errsz) ? 1 : -1;
    }
    if (strcmp(verb, "ADAM_STEP_BF16") == 0) {
        float lr = 0.0f, b1 = 0.0f, b2 = 0.0f, eps = 0.0f, wd = 0.0f;
        int coupled = 0;
        if (ntoks != 15 ||
            !rt_ext_parse_f32(toks[9], &lr) || !rt_ext_parse_f32(toks[10], &b1) ||
            !rt_ext_parse_f32(toks[11], &b2) || !rt_ext_parse_f32(toks[12], &eps) ||
            !rt_ext_parse_f32(toks[13], &wd) || !rt_parse_int(toks[14], &coupled)) {
            strcpy(errcode, "ERR_PARSE"); return -1;
        }
        return rt_recsys_v2_adam_step_bf16(st, rt_ext_slot(st, toks[3]), rt_ext_slot(st, toks[4]),
                                           rt_ext_slot(st, toks[5]), rt_ext_slot(st, toks[6]),
                                           rt_ext_slot(st, toks[7]), rt_ext_slot(st, toks[8]),
                                           lr, b1, b2, eps, wd, coupled,
                                           errcode, errbuf, errsz) ? 1 : -1;
    }
    if (strcmp(verb, "COPY_2D_TO_3D_BF16") == 0 || strcmp(verb, "COPY_3D_TO_2D_BF16") == 0) {
        int B = 0, F = 0, D = 0, fidx = 0;
        if (ntoks != 9 || !rt_parse_int(toks[5], &B) || !rt_parse_int(toks[6], &F) ||
            !rt_parse_int(toks[7], &D) || !rt_parse_int(toks[8], &fidx)) {
            strcpy(errcode, "ERR_PARSE"); return -1;
        }
        if (!rt_cuda_ensure_recsys_v2_mod(st, errcode, errbuf, errsz)) return -1;
        RtSlot *src = rt_ext_slot(st, toks[3]), *dst = rt_ext_slot(st, toks[4]);
        bool to_3d = (strcmp(verb, "COPY_2D_TO_3D_BF16") == 0);
        /* The kernels index the 3D side as (b * F + fidx) * D + d in s32, and for F > 1 the 2D and 3D
         * views of one buffer overlap (with F == 1 both are the same [B, D] layout, an identity copy). */
        int64_t n2 = rt_rs_mul3(B, D, 1), n3 = rt_rs_mul3(B, F, D);
        if (B <= 0 || F <= 0 || D <= 0 || fidx < 0 || fidx >= F || n3 > (int64_t)INT32_MAX - 255 ||
            !rt_rs2_slot(src, DT_BF16, to_3d ? n2 : n3) || !rt_rs2_slot(dst, DT_BF16, to_3d ? n3 : n2) ||
            (F > 1 && src == dst)) {
            (void)rt_rs2_fail(verb, "need B, F, D > 0, 0 <= fidx < F, B*F*D <= 2^31-256 and bf16 CUDA slots "
                               "of the expected sizes that are distinct when F > 1", errcode, errbuf, errsz);
            return -1;
        }
        CUdeviceptr p0 = src->dev_ptr, p1 = dst->dev_ptr;
        void *params[6] = { &p0, &p1, &B, &F, &D, &fidx };
        unsigned int gx = (unsigned int)(((uint64_t)B * (uint64_t)D + 255ULL) / 256ULL);
        CUfunction fn = to_3d ? st->cu.fn_v2_copy_2d_to_3d_bf16 : st->cu.fn_v2_copy_3d_to_2d_bf16;
        CUresult r = st->cu.cuLaunchKernel(fn, gx, 1u, 1u, 256u, 1u, 1u, 0, st->cu.stream, params, NULL);
        if (r != CUDA_SUCCESS) { strcpy(errcode, "ERR_CUDA"); snprintf(errbuf, errsz, "%s failed: %d", verb, r); return -1; }
        st->cuda_launches++;
        return 1;
    }
    if (strcmp(verb, "COPY_2D_SLICE_BF16") == 0) {
        int B = 0, w = 0;
        int64_t ss = 0, so = 0, ds = 0, doff = 0;
        float scale = 1.0f;
        if ((ntoks != 11 && ntoks != 12) || !rt_parse_int(toks[5], &B) || !rt_parse_i64(toks[6], &ss) ||
            !rt_parse_i64(toks[7], &so) || !rt_parse_i64(toks[8], &ds) ||
            !rt_parse_i64(toks[9], &doff) || !rt_parse_int(toks[10], &w) ||
            (ntoks == 12 && (!rt_ext_parse_f32(toks[11], &scale) || !isfinite(scale)))) {
            strcpy(errcode, "ERR_PARSE"); return -1;
        }
        if (!rt_cuda_ensure_recsys_v2_mod(st, errcode, errbuf, errsz)) return -1;
        RtSlot *src = rt_ext_slot(st, toks[3]), *dst = rt_ext_slot(st, toks[4]);
        /* Overflow-safe size checks: reject if (B-1)*stride + offset + w overflows int64. */
        int64_t sneed = -1, dneed = -1;
        if (B > 0 && ss >= 0) {
            int64_t t1, t2;
            if (__builtin_mul_overflow((int64_t)(B - 1), ss, &t1) ||
                __builtin_add_overflow(t1, so, &t2) ||
                __builtin_add_overflow(t2, (int64_t)w, &sneed)) sneed = -1;
        }
        if (B > 0 && ds >= 0) {
            int64_t t1, t2;
            if (__builtin_mul_overflow((int64_t)(B - 1), ds, &t1) ||
                __builtin_add_overflow(t1, doff, &t2) ||
                __builtin_add_overflow(t2, (int64_t)w, &dneed)) dneed = -1;
        }
        if (B <= 0 || w <= 0 || ss < 0 || ds < 0 || so < 0 || doff < 0 ||
            B > 65535 || /* gridDim.y limit */
            (B > 1 && ds < w) || /* distinct rows require nonzero dst stride */
            src == dst || /* overlapping src/dst always rejected */
            !rt_rs2_slot(src, DT_BF16, sneed) || !rt_rs2_slot(dst, DT_BF16, dneed)) {
            (void)rt_rs2_fail(verb, "bad COPY_2D_SLICE_BF16 args", errcode, errbuf, errsz);
            return -1;
        }
        CUdeviceptr p0 = src->dev_ptr, p1 = dst->dev_ptr;
        uint64_t uss = (uint64_t)ss, uso = (uint64_t)so, uds = (uint64_t)ds, udo = (uint64_t)doff;
        void *params[9] = { &p0, &p1, &B, &uss, &uso, &uds, &udo, &w, &scale };
        unsigned int gx = (unsigned int)(((uint64_t)w + 255ULL) / 256ULL);
        CUresult r = st->cu.cuLaunchKernel(st->cu.fn_v2_copy_2d_slice_scaled_bf16, gx, (unsigned int)B, 1u, 256u, 1u, 1u, 0, st->cu.stream, params, NULL);
        if (r != CUDA_SUCCESS) { strcpy(errcode, "ERR_CUDA"); snprintf(errbuf, errsz, "COPY_2D_SLICE_BF16 failed: %d", r); return -1; }
        st->cuda_launches++;
        return 1;
    }
    if (strcmp(verb, "UNPACK_SHARDED_BF16") == 0) {
        int W = 0, B = 0, Tloc = 0, D = 0, Ftot = 0, foff = 0;
        if (ntoks != 11 || !rt_parse_int(toks[5], &W) || !rt_parse_int(toks[6], &B) ||
            !rt_parse_int(toks[7], &Tloc) || !rt_parse_int(toks[8], &D) ||
            !rt_parse_int(toks[9], &Ftot) || !rt_parse_int(toks[10], &foff)) {
            strcpy(errcode, "ERR_PARSE"); return -1;
        }
        if (!rt_cuda_ensure_recsys_v2_mod(st, errcode, errbuf, errsz)) return -1;
        RtSlot *src = rt_ext_slot(st, toks[3]), *dst = rt_ext_slot(st, toks[4]);
        /* The kernel forms W*B*Tloc*D and (b * Ftot + f) * D + d in s32. */
        int64_t n_src = rt_rs_mul3(rt_rs_mul3(W, B, Tloc), D, 1), n_dst = rt_rs_mul3(B, Ftot, D);
        if (W <= 0 || B <= 0 || Tloc <= 0 || D <= 0 || foff < 0 ||
            (int64_t)foff + (int64_t)W * Tloc > Ftot || n_src > (int64_t)INT32_MAX - 255 || n_dst > INT32_MAX ||
            !rt_rs2_slot(src, DT_BF16, n_src) || !rt_rs2_slot(dst, DT_BF16, n_dst) || src == dst) {
            (void)rt_rs2_fail(verb, "need W, B, Tloc, D > 0, 0 <= foff, foff + W*Tloc <= Ftot, W*B*Tloc*D and "
                               "B*Ftot*D <= 2^31-1 and distinct bf16 CUDA slots of the expected sizes",
                               errcode, errbuf, errsz);
            return -1;
        }
        CUdeviceptr p0 = src->dev_ptr, p1 = dst->dev_ptr;
        void *params[8] = { &p0, &p1, &W, &B, &Tloc, &D, &Ftot, &foff };
        uint64_t total = (uint64_t)W * (uint64_t)B * (uint64_t)Tloc * (uint64_t)D;
        unsigned int gx = (unsigned int)((total + 255ULL) / 256ULL);
        CUresult r = st->cu.cuLaunchKernel(st->cu.fn_v2_unpack_sharded_bf16, gx, 1u, 1u, 256u, 1u, 1u, 0, st->cu.stream, params, NULL);
        if (r != CUDA_SUCCESS) { strcpy(errcode, "ERR_CUDA"); snprintf(errbuf, errsz, "UNPACK_SHARDED_BF16 failed: %d", r); return -1; }
        st->cuda_launches++;
        return 1;
    }
    return 0;
}

#endif /* ALIEN_ML_RT_CUDA_RECSYS_V2_H */
