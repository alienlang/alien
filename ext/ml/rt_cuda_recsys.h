#ifndef ALIEN_ML_RT_CUDA_RECSYS_H
#define ALIEN_ML_RT_CUDA_RECSYS_H

#include "rt_common.h"
#include "rt_cuda_graph.h"

/* -------------------------------------------------------------------------
 * Built-in PTX 7.0 Fused GPU RecSys & Optimizer Kernels (sm_80 / sm_90, 0 spills)
 *
 * All kernels are 100% stream-ordered and CUDA-Graph-capturable:
 *   1. TBE_FWD: Table-Batched EmbeddingBag Forward (T tables x B bags in 1 launch)
 *   2. TBE_BWD_ADAGRAD: 2-pass deadlock-free sparse active-row dedup + exact
 *      sparse RowWiseAdagrad update (zero [V, D] dense grad buffer!)
 *   3. DLRM_INTERACT_FWD / BWD: Fused upper-triangular dot interaction (zero [B, F, F])
 *   4. BIAS_RELU_FWD / RELU_BIAS_BWD: Fused MLP bias+ReLU forward and grad+dbias reduce
 *   5. BCE_FWD_BWD / HINGE_FWD_BWD: Fused weighted BCEWithLogits + within-session hinge
 *   6. ADAM_ADVANCE / ADAM_STEP: Fused in-place Adam / AdamW (CUDA-Graph-safe!)
 *   7. SLICE_2D_TO_3D / SLICE_3D_TO_2D: Dense embedding insert/extract into [B, F, D]
 * ------------------------------------------------------------------------- */

static const char RT_CUDA_RECSYS_PTX[] =
    ".version 7.0\n"
    ".target sm_80\n"
    ".address_size 64\n"
    "\n"
    /* 1. Fused Table-Batched EmbeddingBag Forward */
    ".visible .entry alien_tbe_fwd_f32(\n"
    "  .param .u64 p_tables, .param .u64 p_row_offs, .param .u64 p_indices,\n"
    "  .param .u64 p_offsets, .param .u64 p_out,\n"
    "  .param .s32 p_B, .param .s32 p_T, .param .s32 p_D,\n"
    "  .param .s32 p_out_F, .param .s32 p_out_f_off, .param .s32 p_mode_mean, .param .s32 p_nnz, .param .s32 p_rows\n"
    ") {\n"
    "  .reg .pred %p<4>; .reg .s32 %r<16>; .reg .s64 %rd<17>; .reg .f32 %f<4>;\n"
    "  ld.param.u64 %rd0, [p_tables]; ld.param.u64 %rd1, [p_row_offs];\n"
    "  ld.param.u64 %rd2, [p_indices]; ld.param.u64 %rd3, [p_offsets]; ld.param.u64 %rd4, [p_out];\n"
    "  ld.param.s32 %r0, [p_B]; ld.param.s32 %r1, [p_T]; ld.param.s32 %r2, [p_D];\n"
    "  ld.param.s32 %r3, [p_out_F]; ld.param.s32 %r4, [p_out_f_off]; ld.param.s32 %r5, [p_mode_mean];\n"
    "  mov.u32 %r6, %ctaid.x; mov.u32 %r7, %ctaid.y; mov.u32 %r8, %tid.x;\n"
    "  setp.ge.s32 %p0, %r6, %r0; setp.ge.s32 %p1, %r7, %r1; setp.ge.s32 %p2, %r8, %r2;\n"
    "  or.pred %p0, %p0, %p1; or.pred %p0, %p0, %p2; @%p0 bra L_END;\n"
    "  mad.lo.s32 %r9, %r7, %r0, %r6;\n"
    "  cvt.s64.s32 %rd5, %r9; shl.b64 %rd6, %rd5, 2; add.u64 %rd7, %rd3, %rd6;\n"
    "  ld.global.s32 %r10, [%rd7]; ld.global.s32 %r11, [%rd7 + 4];\n"
    "  cvt.s64.s32 %rd8, %r7; shl.b64 %rd9, %rd8, 3; add.u64 %rd10, %rd1, %rd9;\n"
    "  ld.global.s64 %rd11, [%rd10];\n"
    "  cvt.s64.s32 %rd12, %r2; cvt.s64.s32 %rd13, %r8;\n"
    "  mov.f32 %f0, 0.0; mov.s32 %r12, %r10;\n"
    "  ld.param.s32 %r14, [p_nnz]; ld.param.s32 %r15, [p_rows];\n"
    "  setp.lt.s32 %p1, %r10, 0; @%p1 bra L_STORE;\n"
    "  setp.gt.s32 %p1, %r11, %r14; @%p1 bra L_STORE;\n"
    "  setp.le.s32 %p1, %r11, %r10; @%p1 bra L_STORE;\n"
    "  cvt.s64.s32 %rd16, %r15; add.s32 %r15, %r7, 1;\n"
    "  setp.lt.s32 %p1, %r15, %r1; @%p1 ld.global.s64 %rd16, [%rd10 + 8];\n"
    "  setp.lt.s64 %p1, %rd11, 0; @%p1 bra L_STORE;\n"
    "  ld.param.s32 %r15, [p_rows]; cvt.s64.s32 %rd5, %r15;\n"
    "  setp.gt.s64 %p1, %rd16, %rd5; @%p1 bra L_STORE;\n"
    "  setp.le.s64 %p1, %rd16, %rd11; @%p1 bra L_STORE;\n"
    "L_LOOP:\n"
    "  setp.ge.s32 %p1, %r12, %r11; @%p1 bra L_DONE;\n"
    "  cvt.s64.s32 %rd5, %r12; shl.b64 %rd6, %rd5, 2; add.u64 %rd7, %rd2, %rd6;\n"
    "  ld.global.s32 %r13, [%rd7]; setp.lt.s32 %p1, %r13, 0; @%p1 bra L_NEXT;\n"
    "  cvt.s64.s32 %rd5, %r13; add.s64 %rd5, %rd5, %rd11; setp.ge.s64 %p1, %rd5, %rd16; @%p1 bra L_NEXT;\n"
    "  mad.lo.s64 %rd5, %rd5, %rd12, %rd13; shl.b64 %rd6, %rd5, 2; add.u64 %rd7, %rd0, %rd6;\n"
    "  ld.global.f32 %f1, [%rd7]; add.f32 %f0, %f0, %f1;\n"
    "L_NEXT: add.s32 %r12, %r12, 1; bra L_LOOP;\n"
    "L_DONE:\n"
    "  setp.ne.s32 %p2, %r5, 0; @!%p2 bra L_STORE;\n"
    "  sub.s32 %r12, %r11, %r10; setp.le.s32 %p3, %r12, 0; @%p3 bra L_STORE;\n"
    "  cvt.rn.f32.s32 %f2, %r12; div.rn.f32 %f0, %f0, %f2;\n"
    "L_STORE:\n"
    "  add.s32 %r12, %r7, %r4; mad.lo.s32 %r12, %r6, %r3, %r12;\n"
    "  cvt.s64.s32 %rd5, %r12; mad.lo.s64 %rd5, %rd5, %rd12, %rd13;\n"
    "  shl.b64 %rd6, %rd5, 2; add.u64 %rd7, %rd4, %rd6; st.global.f32 [%rd7], %f0;\n"
    "L_END: ret;\n"
    "}\n"
    /* 2a. Clear active-row hash table */
    ".visible .entry alien_tbe_ht_clear(\n"
    "  .param .u64 p_ht_keys, .param .u64 p_ht_slots, .param .u64 p_active_cnt, .param .s32 p_cap\n"
    ") {\n"
    "  .reg .pred %p<2>; .reg .s32 %r<6>; .reg .u64 %rd<6>;\n"
    "  ld.param.u64 %rd0, [p_ht_keys]; ld.param.u64 %rd1, [p_ht_slots];\n"
    "  ld.param.u64 %rd2, [p_active_cnt]; ld.param.s32 %r0, [p_cap];\n"
    "  mov.u32 %r1, %ctaid.x; mov.u32 %r2, %ntid.x; mov.u32 %r3, %tid.x;\n"
    "  mad.lo.s32 %r4, %r1, %r2, %r3; setp.ge.s32 %p0, %r4, %r0; @%p0 bra L_END;\n"
    "  setp.eq.s32 %p1, %r4, 0; @%p1 st.global.s32 [%rd2], 0;\n"
    "  cvt.s64.s32 %rd3, %r4; shl.b64 %rd4, %rd3, 2;\n"
    "  add.u64 %rd5, %rd0, %rd4; st.global.s32 [%rd5], -1;\n"
    "  add.u64 %rd5, %rd1, %rd4; st.global.s32 [%rd5], -1;\n"
    "L_END: ret;\n"
    "}\n"
    /* 2b-1. Deadlock-free Pass 1: CAS-insert unique global rows into hash table (zero spin-wait!) */
    ".visible .entry alien_tbe_dedup_insert(\n"
    "  .param .u64 p_row_offs, .param .u64 p_indices, .param .u64 p_offsets,\n"
    "  .param .u64 p_ht_keys, .param .u64 p_ht_slots, .param .u64 p_active_rows,\n"
    "  .param .u64 p_active_cnt, .param .s32 p_B, .param .s32 p_T, .param .s32 p_mask,\n"
    "  .param .s32 p_nnz, .param .s32 p_rows, .param .s32 p_max_active\n"
    ") {\n"
    "  .reg .pred %p<4>; .reg .s32 %r<21>; .reg .u32 %u<4>; .reg .s64 %rd<18>;\n"
    "  ld.param.u64 %rd0, [p_row_offs]; ld.param.u64 %rd1, [p_indices]; ld.param.u64 %rd2, [p_offsets];\n"
    "  ld.param.u64 %rd3, [p_ht_keys]; ld.param.u64 %rd4, [p_ht_slots];\n"
    "  ld.param.u64 %rd5, [p_active_rows]; ld.param.u64 %rd6, [p_active_cnt];\n"
    "  ld.param.s32 %r0, [p_B]; ld.param.s32 %r1, [p_T]; ld.param.s32 %r2, [p_mask];\n"
    "  mov.u32 %r3, %ctaid.x; mov.u32 %r4, %ntid.x; mov.u32 %r5, %tid.x;\n"
    "  mad.lo.s32 %r6, %r3, %r4, %r5; mul.lo.s32 %r7, %r0, %r1; setp.ge.s32 %p0, %r6, %r7; @%p0 bra L_END;\n"
    "  div.s32 %r8, %r6, %r0;\n"
    "  cvt.s64.s32 %rd8, %r8; shl.b64 %rd9, %rd8, 3; add.u64 %rd10, %rd0, %rd9;\n"
    "  ld.global.s64 %rd11, [%rd10];\n"
    "  ld.param.s32 %r18, [p_rows]; cvt.s64.s32 %rd17, %r18; mov.b64 %rd16, %rd17;\n"
    "  add.s32 %r19, %r8, 1; setp.lt.s32 %p0, %r19, %r1; @%p0 ld.global.s64 %rd16, [%rd10 + 8];\n"
    "  cvt.s64.s32 %rd8, %r6; shl.b64 %rd9, %rd8, 2; add.u64 %rd10, %rd2, %rd9;\n"
    "  ld.global.s32 %r10, [%rd10]; ld.global.s32 %r11, [%rd10 + 4];\n"
    "  ld.param.s32 %r18, [p_nnz]; setp.lt.s32 %p0, %r10, 0; @%p0 bra L_END;\n"
    "  setp.gt.s32 %p0, %r11, %r18; @%p0 bra L_END;\n"
    "  mov.s32 %r12, %r10;\n"
    "L_K:\n"
    "  setp.ge.s32 %p1, %r12, %r11; @%p1 bra L_END;\n"
    "  cvt.s64.s32 %rd8, %r12; shl.b64 %rd9, %rd8, 2; add.u64 %rd10, %rd1, %rd9;\n"
    "  ld.global.s32 %r13, [%rd10];\n"
    "  setp.lt.s32 %p0, %r13, 0; @%p0 bra L_MISS;\n"
    "  setp.lt.s64 %p0, %rd11, 0; @%p0 bra L_MISS;\n"
    "  setp.gt.s64 %p0, %rd16, %rd17; @%p0 bra L_MISS;\n"
    "  setp.le.s64 %p0, %rd16, %rd11; @%p0 bra L_MISS;\n"
    "  cvt.s64.s32 %rd8, %r13; add.s64 %rd8, %rd8, %rd11;\n"
    "  setp.ge.s64 %p0, %rd8, %rd16; @%p0 bra L_MISS;\n"
    "  cvt.s32.s64 %r14, %rd8; mov.b32 %r20, %r2;\n"
    "  mul.lo.u32 %u0, %r14, 2654435761; shr.u32 %u0, %u0, 3; and.b32 %r15, %u0, %r2;\n"
    "L_PROBE:\n"
    "  cvt.s64.s32 %rd8, %r15; shl.b64 %rd9, %rd8, 2; add.u64 %rd12, %rd3, %rd9;\n"
    "  atom.global.cas.b32 %r16, [%rd12], -1, %r14;\n"
    "  setp.eq.s32 %p2, %r16, -1; @%p2 bra L_WIN;\n"
    "  setp.eq.s32 %p3, %r16, %r14; @%p3 bra L_MISS;\n"
    "  setp.eq.s32 %p0, %r20, 0; @%p0 bra L_MISS;\n"
    "  sub.s32 %r20, %r20, 1; add.s32 %r15, %r15, 1; and.b32 %r15, %r15, %r2; bra L_PROBE;\n"
    "L_WIN:\n"
    "  atom.global.add.s32 %r17, [%rd6], 1;\n"
    "  ld.param.s32 %r19, [p_max_active]; setp.ge.s32 %p0, %r17, %r19; @%p0 bra L_MISS;\n"
    "  cvt.s64.s32 %rd8, %r17; shl.b64 %rd9, %rd8, 2; add.u64 %rd13, %rd5, %rd9;\n"
    "  st.global.s32 [%rd13], %r14;\n"
    "  cvt.s64.s32 %rd8, %r15; shl.b64 %rd9, %rd8, 2; add.u64 %rd14, %rd4, %rd9;\n"
    "  st.global.s32 [%rd14], %r17;\n"
    "L_MISS:\n"
    "  add.s32 %r12, %r12, 1; bra L_K;\n"
    "L_END: ret;\n"
    "}\n"
    /* 2b-2. Deadlock-free Pass 2: Read slot for each nnz from populated hash table */
    ".visible .entry alien_tbe_dedup_lookup(\n"
    "  .param .u64 p_row_offs, .param .u64 p_indices, .param .u64 p_offsets,\n"
    "  .param .u64 p_ht_keys, .param .u64 p_ht_slots, .param .u64 p_nnz_slot,\n"
    "  .param .s32 p_B, .param .s32 p_T, .param .s32 p_mask,\n"
    "  .param .s32 p_nnz, .param .s32 p_rows\n"
    ") {\n"
    "  .reg .pred %p<3>; .reg .s32 %r<21>; .reg .u32 %u<4>; .reg .s64 %rd<18>;\n"
    "  ld.param.u64 %rd0, [p_row_offs]; ld.param.u64 %rd1, [p_indices]; ld.param.u64 %rd2, [p_offsets];\n"
    "  ld.param.u64 %rd3, [p_ht_keys]; ld.param.u64 %rd4, [p_ht_slots]; ld.param.u64 %rd5, [p_nnz_slot];\n"
    "  ld.param.s32 %r0, [p_B]; ld.param.s32 %r1, [p_T]; ld.param.s32 %r2, [p_mask];\n"
    "  mov.u32 %r3, %ctaid.x; mov.u32 %r4, %ntid.x; mov.u32 %r5, %tid.x;\n"
    "  mad.lo.s32 %r6, %r3, %r4, %r5; mul.lo.s32 %r7, %r0, %r1; setp.ge.s32 %p0, %r6, %r7; @%p0 bra L_END;\n"
    "  div.s32 %r8, %r6, %r0;\n"
    "  cvt.s64.s32 %rd8, %r8; shl.b64 %rd9, %rd8, 3; add.u64 %rd10, %rd0, %rd9;\n"
    "  ld.global.s64 %rd11, [%rd10];\n"
    "  ld.param.s32 %r18, [p_rows]; cvt.s64.s32 %rd17, %r18; mov.b64 %rd16, %rd17;\n"
    "  add.s32 %r19, %r8, 1; setp.lt.s32 %p0, %r19, %r1; @%p0 ld.global.s64 %rd16, [%rd10 + 8];\n"
    "  cvt.s64.s32 %rd8, %r6; shl.b64 %rd9, %rd8, 2; add.u64 %rd10, %rd2, %rd9;\n"
    "  ld.global.s32 %r10, [%rd10]; ld.global.s32 %r11, [%rd10 + 4];\n"
    "  ld.param.s32 %r18, [p_nnz]; setp.lt.s32 %p0, %r10, 0; @%p0 bra L_END;\n"
    "  setp.gt.s32 %p0, %r11, %r18; @%p0 bra L_END;\n"
    "  mov.s32 %r12, %r10;\n"
    "L_K:\n"
    "  setp.ge.s32 %p1, %r12, %r11; @%p1 bra L_END;\n"
    "  cvt.s64.s32 %rd8, %r12; shl.b64 %rd9, %rd8, 2; add.u64 %rd10, %rd1, %rd9;\n"
    "  ld.global.s32 %r13, [%rd10];\n"
    "  setp.lt.s32 %p0, %r13, 0; @%p0 bra L_MISS;\n"
    "  setp.lt.s64 %p0, %rd11, 0; @%p0 bra L_MISS;\n"
    "  setp.gt.s64 %p0, %rd16, %rd17; @%p0 bra L_MISS;\n"
    "  setp.le.s64 %p0, %rd16, %rd11; @%p0 bra L_MISS;\n"
    "  cvt.s64.s32 %rd8, %r13; add.s64 %rd8, %rd8, %rd11;\n"
    "  setp.ge.s64 %p0, %rd8, %rd16; @%p0 bra L_MISS;\n"
    "  cvt.s32.s64 %r14, %rd8; mov.b32 %r20, %r2;\n"
    "  mul.lo.u32 %u0, %r14, 2654435761; shr.u32 %u0, %u0, 3; and.b32 %r15, %u0, %r2;\n"
    "L_PROBE:\n"
    "  cvt.s64.s32 %rd8, %r15; shl.b64 %rd9, %rd8, 2; add.u64 %rd12, %rd3, %rd9;\n"
    "  ld.global.s32 %r16, [%rd12];\n"
    "  setp.eq.s32 %p0, %r16, -1; @%p0 bra L_MISS;\n"
    "  setp.eq.s32 %p2, %r16, %r14; @%p2 bra L_HIT;\n"
    "  setp.eq.s32 %p0, %r20, 0; @%p0 bra L_MISS;\n"
    "  sub.s32 %r20, %r20, 1; add.s32 %r15, %r15, 1; and.b32 %r15, %r15, %r2; bra L_PROBE;\n"
    "L_HIT:\n"
    "  add.u64 %rd13, %rd4, %rd9; ld.global.s32 %r17, [%rd13];\n"
    "  bra L_WRITE;\n"
    "  L_MISS: mov.s32 %r17, -1;\n"
    "  L_WRITE:\n"
    "  cvt.s64.s32 %rd8, %r12; shl.b64 %rd9, %rd8, 2; add.u64 %rd14, %rd5, %rd9;\n"
    "  atom.global.exch.b32 %r18, [%rd14], %r17;\n"
    "  add.s32 %r12, %r12, 1; bra L_K;\n"
    "L_END: ret;\n"
    "}\n"
    /* 2c. Zero active_grads[0..active_cnt * D) */
    ".visible .entry alien_tbe_bwd_zero_grads(\n"
    "  .param .u64 p_active_grads, .param .u64 p_active_cnt, .param .s32 p_D\n"
    ") {\n"
    "  .reg .pred %p<2>; .reg .s32 %r<5>; .reg .s64 %rd<6>;\n"
    "  ld.param.u64 %rd0, [p_active_grads]; ld.param.u64 %rd1, [p_active_cnt]; ld.param.s32 %r0, [p_D];\n"
    "  ld.global.s32 %r1, [%rd1]; mov.u32 %r2, %ctaid.x; mov.u32 %r3, %tid.x;\n"
    "  setp.ge.s32 %p0, %r2, %r1; setp.ge.s32 %p1, %r3, %r0; or.pred %p0, %p0, %p1; @%p0 bra L_END;\n"
    "  cvt.s64.s32 %rd2, %r2; cvt.s64.s32 %rd3, %r0; cvt.s64.s32 %rd4, %r3;\n"
    "  mad.lo.s64 %rd2, %rd2, %rd3, %rd4; shl.b64 %rd2, %rd2, 2; add.u64 %rd5, %rd0, %rd2;\n"
    "  st.global.f32 [%rd5], 0.0;\n"
    "L_END: ret;\n"
    "}\n"
    /* 2d. Accumulate bag grads into active_grads[nnz_slot[k], d] */
    ".visible .entry alien_tbe_bwd_accum(\n"
    "  .param .u64 p_dout, .param .u64 p_offsets, .param .u64 p_nnz_slot, .param .u64 p_active_grads,\n"
    "  .param .s32 p_B, .param .s32 p_T, .param .s32 p_D,\n"
    "  .param .s32 p_out_F, .param .s32 p_out_f_off, .param .s32 p_mode_mean, .param .s32 p_nnz\n"
    ") {\n"
    "  .reg .pred %p<4>; .reg .s32 %r<16>; .reg .s64 %rd<12>; .reg .f32 %f<4>;\n"
    "  ld.param.u64 %rd0, [p_dout]; ld.param.u64 %rd1, [p_offsets];\n"
    "  ld.param.u64 %rd2, [p_nnz_slot]; ld.param.u64 %rd3, [p_active_grads];\n"
    "  ld.param.s32 %r0, [p_B]; ld.param.s32 %r1, [p_T]; ld.param.s32 %r2, [p_D];\n"
    "  ld.param.s32 %r3, [p_out_F]; ld.param.s32 %r4, [p_out_f_off]; ld.param.s32 %r5, [p_mode_mean];\n"
    "  mov.u32 %r6, %ctaid.x; mov.u32 %r7, %ctaid.y; mov.u32 %r8, %tid.x;\n"
    "  setp.ge.s32 %p0, %r6, %r0; setp.ge.s32 %p1, %r7, %r1; setp.ge.s32 %p2, %r8, %r2;\n"
    "  or.pred %p0, %p0, %p1; or.pred %p0, %p0, %p2; @%p0 bra L_END;\n"
    "  mad.lo.s32 %r9, %r7, %r0, %r6;\n"
    "  cvt.s64.s32 %rd4, %r9; shl.b64 %rd5, %rd4, 2; add.u64 %rd6, %rd1, %rd5;\n"
    "  ld.global.s32 %r10, [%rd6]; ld.global.s32 %r11, [%rd6 + 4];\n"
    "  ld.param.s32 %r15, [p_nnz]; setp.lt.s32 %p1, %r10, 0; @%p1 bra L_END;\n"
    "  setp.gt.s32 %p1, %r11, %r15; @%p1 bra L_END;\n"
    "  setp.ge.s32 %p1, %r10, %r11; @%p1 bra L_END;\n"
    "  add.s32 %r12, %r7, %r4; mad.lo.s32 %r12, %r6, %r3, %r12;\n"
    "  cvt.s64.s32 %rd4, %r12; cvt.s64.s32 %rd5, %r2; cvt.s64.s32 %rd6, %r8;\n"
    "  mad.lo.s64 %rd4, %rd4, %rd5, %rd6; shl.b64 %rd7, %rd4, 2; add.u64 %rd8, %rd0, %rd7;\n"
    "  ld.global.f32 %f0, [%rd8];\n"
    "  setp.ne.s32 %p2, %r5, 0; @!%p2 bra L_LOOP_INIT;\n"
    "  sub.s32 %r13, %r11, %r10; cvt.rn.f32.s32 %f1, %r13; div.rn.f32 %f0, %f0, %f1;\n"
    "L_LOOP_INIT: mov.s32 %r12, %r10;\n"
    "L_LOOP:\n"
    "  setp.ge.s32 %p3, %r12, %r11; @%p3 bra L_END;\n"
    "  cvt.s64.s32 %rd4, %r12; shl.b64 %rd7, %rd4, 2; add.u64 %rd8, %rd2, %rd7;\n"
    "  ld.global.s32 %r14, [%rd8]; setp.lt.s32 %p1, %r14, 0; @%p1 bra L_NEXT; cvt.s64.s32 %rd9, %r14;\n"
    "  mad.lo.s64 %rd9, %rd9, %rd5, %rd6; shl.b64 %rd10, %rd9, 2; add.u64 %rd11, %rd3, %rd10;\n"
    "  atom.global.add.f32 %f2, [%rd11], %f0;\n"
    "L_NEXT: add.s32 %r12, %r12, 1; bra L_LOOP;\n"
    "L_END: ret;\n"
    "}\n"
    /* 2e. Exact Sparse Active-Row-Only RowWiseAdagrad Update */
    ".visible .entry alien_tbe_rowwise_adagrad_apply(\n"
    "  .param .u64 p_tables, .param .u64 p_row_acc, .param .u64 p_active_rows,\n"
    "  .param .u64 p_active_grads, .param .u64 p_active_cnt,\n"
    "  .param .s32 p_D, .param .f32 p_lr, .param .f32 p_eps\n"
    ") {\n"
    "  .shared .align 4 .f32 s_g2[256];\n"
    "  .reg .pred %p<3>; .reg .s32 %r<8>; .reg .s64 %rd<12>; .reg .f32 %f<10>;\n"
    "  ld.param.u64 %rd0, [p_tables]; ld.param.u64 %rd1, [p_row_acc];\n"
    "  ld.param.u64 %rd2, [p_active_rows]; ld.param.u64 %rd3, [p_active_grads]; ld.param.u64 %rd4, [p_active_cnt];\n"
    "  ld.param.s32 %r0, [p_D]; ld.param.f32 %f0, [p_lr]; ld.param.f32 %f1, [p_eps];\n"
    "  ld.global.s32 %r1, [%rd4]; mov.u32 %r2, %ctaid.x; mov.u32 %r3, %tid.x;\n"
    "  setp.ge.s32 %p0, %r2, %r1; @%p0 bra L_END;\n"
    "  mov.f32 %f2, 0.0; setp.lt.s32 %p1, %r3, %r0; @!%p1 bra L_STORE_S;\n"
    "  cvt.s64.s32 %rd5, %r2; cvt.s64.s32 %rd6, %r0; cvt.s64.s32 %rd7, %r3;\n"
    "  mad.lo.s64 %rd5, %rd5, %rd6, %rd7; shl.b64 %rd8, %rd5, 2; add.u64 %rd9, %rd3, %rd8;\n"
    "  ld.global.f32 %f2, [%rd9];\n"
    "L_STORE_S:\n"
    "  mul.f32 %f3, %f2, %f2; shl.b32 %r4, %r3, 2; mov.u64 %rd10, s_g2; cvt.u64.u32 %rd11, %r4;\n"
    "  add.u64 %rd10, %rd10, %rd11; st.shared.f32 [%rd10], %f3; bar.sync 0;\n"
    "  mov.u32 %r5, %ntid.x; shr.s32 %r5, %r5, 1;\n"
    "L_FOLD:\n"
    "  setp.le.s32 %p2, %r5, 0; @%p2 bra L_UPD;\n"
    "  setp.lt.s32 %p2, %r3, %r5; @!%p2 bra L_SYNC;\n"
    "  add.s32 %r6, %r3, %r5; shl.b32 %r6, %r6, 2; mov.u64 %rd11, s_g2; cvt.u64.u32 %rd5, %r6;\n"
    "  add.u64 %rd11, %rd11, %rd5; ld.shared.f32 %f4, [%rd10]; ld.shared.f32 %f5, [%rd11];\n"
    "  add.f32 %f4, %f4, %f5; st.shared.f32 [%rd10], %f4;\n"
    "L_SYNC: bar.sync 0; shr.s32 %r5, %r5, 1; bra L_FOLD;\n"
    "L_UPD:\n"
    "  cvt.s64.s32 %rd5, %r2; shl.b64 %rd6, %rd5, 2; add.u64 %rd7, %rd2, %rd6; ld.global.s32 %r7, [%rd7];\n"
    "  setp.ne.s32 %p2, %r3, 0; @%p2 bra L_BROADCAST;\n"
    "  ld.shared.f32 %f4, [s_g2]; cvt.rn.f32.s32 %f5, %r0; div.rn.f32 %f4, %f4, %f5;\n"
    "  cvt.s64.s32 %rd5, %r7; shl.b64 %rd6, %rd5, 2; add.u64 %rd7, %rd1, %rd6;\n"
    "  ld.global.f32 %f6, [%rd7]; add.f32 %f6, %f6, %f4;\n"
    "  st.global.f32 [%rd7], %f6; st.shared.f32 [s_g2], %f6;\n"
    "L_BROADCAST: bar.sync 0; ld.shared.f32 %f6, [s_g2];\n"
    "  @!%p1 bra L_END;\n"
    "  sqrt.rn.f32 %f7, %f6; add.f32 %f7, %f7, %f1; div.rn.f32 %f8, %f0, %f7;\n"
    "  cvt.s64.s32 %rd5, %r7; cvt.s64.s32 %rd6, %r0; cvt.s64.s32 %rd7, %r3;\n"
    "  mad.lo.s64 %rd5, %rd5, %rd6, %rd7; shl.b64 %rd8, %rd5, 2; add.u64 %rd9, %rd0, %rd8;\n"
    "  ld.global.f32 %f9, [%rd9]; neg.f32 %f8, %f8; fma.rn.f32 %f9, %f8, %f2, %f9;\n"
    "  st.global.f32 [%rd9], %f9;\n"
    "L_END: ret;\n"
    "}\n"
    /* 3. Fused DLRM Dot-Interaction Forward */
    ".visible .entry alien_dlrm_interact_fwd_f32(\n"
    "  .param .u64 p_all_f, .param .u64 p_pair_i, .param .u64 p_pair_j, .param .u64 p_out,\n"
    "  .param .s32 p_B, .param .s32 p_F, .param .s32 p_D, .param .s32 p_P\n"
    ") {\n"
    "  .reg .pred %p<3>; .reg .s32 %r<14>; .reg .s64 %rd<16>; .reg .f32 %f<4>;\n"
    "  ld.param.u64 %rd0, [p_all_f]; ld.param.u64 %rd1, [p_pair_i];\n"
    "  ld.param.u64 %rd2, [p_pair_j]; ld.param.u64 %rd3, [p_out];\n"
    "  ld.param.s32 %r0, [p_B]; ld.param.s32 %r1, [p_F]; ld.param.s32 %r2, [p_D]; ld.param.s32 %r3, [p_P];\n"
    "  mov.u32 %r4, %ctaid.x; setp.ge.s32 %p0, %r4, %r0; @%p0 bra L_END;\n"
    "  mul.lo.s32 %r5, %r1, %r2; cvt.s64.s32 %rd4, %r4; cvt.s64.s32 %rd5, %r5; mul.lo.s64 %rd6, %rd4, %rd5;\n"
    "  add.s32 %r6, %r2, %r3; cvt.s64.s32 %rd7, %r6; mul.lo.s64 %rd8, %rd4, %rd7;\n"
    "  mov.u32 %r7, %tid.x; mov.u32 %r8, %ntid.x;\n"
    "L_IDX:\n"
    "  setp.ge.s32 %p1, %r7, %r6; @%p1 bra L_END;\n"
    "  setp.lt.s32 %p2, %r7, %r2; @!%p2 bra L_PAIR;\n"
    "  cvt.s64.s32 %rd9, %r7; add.s64 %rd10, %rd6, %rd9; shl.b64 %rd10, %rd10, 2;\n"
    "  add.u64 %rd11, %rd0, %rd10; ld.global.f32 %f0, [%rd11];\n"
    "  add.s64 %rd12, %rd8, %rd9; shl.b64 %rd12, %rd12, 2; add.u64 %rd13, %rd3, %rd12;\n"
    "  st.global.f32 [%rd13], %f0; bra L_NEXT;\n"
    "L_PAIR:\n"
    "  sub.s32 %r9, %r7, %r2; cvt.s64.s32 %rd9, %r9; shl.b64 %rd10, %rd9, 2;\n"
    "  add.u64 %rd11, %rd1, %rd10; ld.global.s32 %r10, [%rd11];\n"
    "  add.u64 %rd11, %rd2, %rd10; ld.global.s32 %r11, [%rd11];\n"
    "  mov.f32 %f0, 0.0;\n"
    "  setp.ge.u32 %p2, %r10, %r1; @%p2 bra L_STORE_PAIR;\n"
    "  setp.ge.u32 %p2, %r11, %r1; @%p2 bra L_STORE_PAIR;\n"
    "  mul.lo.s32 %r10, %r10, %r2; mul.lo.s32 %r11, %r11, %r2;\n"
    "  cvt.s64.s32 %rd10, %r10; cvt.s64.s32 %rd11, %r11;\n"
    "  add.s64 %rd10, %rd6, %rd10; add.s64 %rd11, %rd6, %rd11;\n"
    "  shl.b64 %rd10, %rd10, 2; shl.b64 %rd11, %rd11, 2;\n"
    "  add.u64 %rd10, %rd0, %rd10; add.u64 %rd11, %rd0, %rd11;\n"
    "  mov.s32 %r12, 0;\n"
    "L_DOT:\n"
    "  setp.ge.s32 %p2, %r12, %r2; @%p2 bra L_STORE_PAIR;\n"
    "  ld.global.f32 %f1, [%rd10]; ld.global.f32 %f2, [%rd11]; fma.rn.f32 %f0, %f1, %f2, %f0;\n"
    "  add.u64 %rd10, %rd10, 4; add.u64 %rd11, %rd11, 4; add.s32 %r12, %r12, 1; bra L_DOT;\n"
    "L_STORE_PAIR:\n"
    "  cvt.s64.s32 %rd9, %r7; add.s64 %rd12, %rd8, %rd9; shl.b64 %rd12, %rd12, 2;\n"
    "  add.u64 %rd13, %rd3, %rd12; st.global.f32 [%rd13], %f0;\n"
    "L_NEXT: add.s32 %r7, %r7, %r8; bra L_IDX;\n"
    "L_END: ret;\n"
    "}\n"
    /* 4. Fused DLRM Dot-Interaction Backward */
    ".visible .entry alien_dlrm_interact_bwd_f32(\n"
    "  .param .u64 p_all_f, .param .u64 p_dout, .param .u64 p_d_all_f,\n"
    "  .param .s32 p_B, .param .s32 p_F, .param .s32 p_D, .param .s32 p_P\n"
    ") {\n"
    "  .reg .pred %p<4>; .reg .s32 %r<16>; .reg .s64 %rd<16>; .reg .f32 %f<4>;\n"
    "  ld.param.u64 %rd0, [p_all_f]; ld.param.u64 %rd1, [p_dout]; ld.param.u64 %rd2, [p_d_all_f];\n"
    "  ld.param.s32 %r0, [p_B]; ld.param.s32 %r1, [p_F]; ld.param.s32 %r2, [p_D]; ld.param.s32 %r3, [p_P];\n"
    "  mov.u32 %r4, %ctaid.x; mov.u32 %r5, %ctaid.y; mov.u32 %r6, %tid.x;\n"
    "  setp.ge.s32 %p0, %r4, %r0; setp.ge.s32 %p1, %r5, %r1; setp.ge.s32 %p2, %r6, %r2;\n"
    "  or.pred %p0, %p0, %p1; or.pred %p0, %p0, %p2; @%p0 bra L_END;\n"
    "  add.s32 %r7, %r2, %r3; cvt.s64.s32 %rd3, %r4; cvt.s64.s32 %rd4, %r7; mul.lo.s64 %rd5, %rd3, %rd4;\n"
    "  mul.lo.s32 %r8, %r1, %r2; cvt.s64.s32 %rd6, %r8; mul.lo.s64 %rd7, %rd3, %rd6;\n"
    "  mov.f32 %f0, 0.0; setp.eq.s32 %p1, %r5, 0; @!%p1 bra L_LOOP_INIT;\n"
    "  cvt.s64.s32 %rd8, %r6; add.s64 %rd8, %rd5, %rd8; shl.b64 %rd8, %rd8, 2;\n"
    "  add.u64 %rd9, %rd1, %rd8; ld.global.f32 %f0, [%rd9];\n"
    "L_LOOP_INIT: mov.s32 %r9, 0;\n"
    "L_K:\n"
    "  setp.ge.s32 %p1, %r9, %r1; @%p1 bra L_STORE;\n"
    "  setp.eq.s32 %p2, %r9, %r5; @%p2 bra L_NEXT;\n"
    "  min.s32 %r10, %r5, %r9; max.s32 %r11, %r5, %r9;\n"
    "  add.s32 %r12, %r10, 1; mul.lo.s32 %r12, %r10, %r12; shr.s32 %r12, %r12, 1;\n"
    "  mul.lo.s32 %r13, %r10, %r1; sub.s32 %r13, %r13, %r12;\n"
    "  sub.s32 %r14, %r11, %r10; sub.s32 %r14, %r14, 1; add.s32 %r13, %r13, %r14; add.s32 %r13, %r13, %r2;\n"
    "  cvt.s64.s32 %rd8, %r13; add.s64 %rd8, %rd5, %rd8; shl.b64 %rd8, %rd8, 2;\n"
    "  add.u64 %rd9, %rd1, %rd8; ld.global.f32 %f1, [%rd9];\n"
    "  mad.lo.s32 %r15, %r9, %r2, %r6; cvt.s64.s32 %rd10, %r15; add.s64 %rd10, %rd7, %rd10;\n"
    "  shl.b64 %rd10, %rd10, 2; add.u64 %rd11, %rd0, %rd10; ld.global.f32 %f2, [%rd11];\n"
    "  fma.rn.f32 %f0, %f1, %f2, %f0;\n"
    "L_NEXT: add.s32 %r9, %r9, 1; bra L_K;\n"
    "L_STORE:\n"
    "  mad.lo.s32 %r15, %r5, %r2, %r6; cvt.s64.s32 %rd10, %r15; add.s64 %rd10, %rd7, %rd10;\n"
    "  shl.b64 %rd10, %rd10, 2; add.u64 %rd11, %rd2, %rd10; st.global.f32 [%rd11], %f0;\n"
    "L_END: ret;\n"
    "}\n"
    /* 5. Fused Bias + ReLU Forward */
    ".visible .entry alien_bias_relu_fwd_f32(\n"
    "  .param .u64 p_x, .param .u64 p_bias, .param .u64 p_out,\n"
    "  .param .s32 p_B, .param .s32 p_C, .param .s32 p_do_relu\n"
    ") {\n"
    "  .reg .pred %p<3>; .reg .s32 %r<8>; .reg .s64 %rd<8>; .reg .f32 %f<4>;\n"
    "  ld.param.u64 %rd0, [p_x]; ld.param.u64 %rd1, [p_bias]; ld.param.u64 %rd2, [p_out];\n"
    "  ld.param.s32 %r0, [p_B]; ld.param.s32 %r1, [p_C]; ld.param.s32 %r2, [p_do_relu];\n"
    "  mov.u32 %r3, %ctaid.x; mov.u32 %r4, %ntid.x; mov.u32 %r5, %tid.x;\n"
    "  mad.lo.s32 %r6, %r3, %r4, %r5; mul.lo.s32 %r7, %r0, %r1; setp.ge.s32 %p0, %r6, %r7; @%p0 bra L_END;\n"
    "  rem.s32 %r7, %r6, %r1; cvt.s64.s32 %rd3, %r6; shl.b64 %rd4, %rd3, 2;\n"
    "  add.u64 %rd5, %rd0, %rd4; ld.global.f32 %f0, [%rd5];\n"
    "  cvt.s64.s32 %rd6, %r7; shl.b64 %rd6, %rd6, 2; add.u64 %rd7, %rd1, %rd6; ld.global.f32 %f1, [%rd7];\n"
    "  add.f32 %f0, %f0, %f1; setp.ne.s32 %p1, %r2, 0; @!%p1 bra L_ST; max.f32 %f0, %f0, 0.0;\n"
    "L_ST: add.u64 %rd5, %rd2, %rd4; st.global.f32 [%rd5], %f0;\n"
    "L_END: ret;\n"
    "}\n"
    /* 6. Fused ReLU Backward + Bias Grad Reduction */
    ".visible .entry alien_relu_bias_bwd_f32(\n"
    "  .param .u64 p_y, .param .u64 p_dy, .param .u64 p_dx, .param .u64 p_dbias,\n"
    "  .param .s32 p_B, .param .s32 p_C, .param .s32 p_do_relu\n"
    ") {\n"
    "  .shared .align 4 .f32 s_sum[128];\n"
    "  .reg .pred %p<3>; .reg .s32 %r<9>; .reg .s64 %rd<10>; .reg .f32 %f<5>;\n"
    "  ld.param.u64 %rd0, [p_y]; ld.param.u64 %rd1, [p_dy]; ld.param.u64 %rd2, [p_dx]; ld.param.u64 %rd3, [p_dbias];\n"
    "  ld.param.s32 %r0, [p_B]; ld.param.s32 %r1, [p_C]; ld.param.s32 %r2, [p_do_relu];\n"
    "  mov.u32 %r3, %ctaid.x; mov.u32 %r4, %tid.x; setp.ge.s32 %p0, %r3, %r1; @%p0 bra L_END;\n"
    "  mov.f32 %f0, 0.0; mov.s32 %r5, %r4;\n"
    "L_B:\n"
    "  setp.ge.s32 %p1, %r5, %r0; @%p1 bra L_REDUCE;\n"
    "  mad.lo.s32 %r6, %r5, %r1, %r3; cvt.s64.s32 %rd4, %r6; shl.b64 %rd5, %rd4, 2;\n"
    "  add.u64 %rd6, %rd1, %rd5; ld.global.f32 %f1, [%rd6];\n"
    "  setp.ne.s32 %p2, %r2, 0; @!%p2 bra L_WR;\n"
    "  add.u64 %rd7, %rd0, %rd5; ld.global.f32 %f2, [%rd7]; setp.gt.f32 %p2, %f2, 0.0; selp.f32 %f1, %f1, 0.0, %p2;\n"
    "L_WR:\n"
    "  add.u64 %rd8, %rd2, %rd5; st.global.f32 [%rd8], %f1; add.f32 %f0, %f0, %f1;\n"
    "  add.s32 %r5, %r5, 128; bra L_B;\n"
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
    "  ld.shared.f32 %f3, [s_sum]; cvt.s64.s32 %rd8, %r3; shl.b64 %rd8, %rd8, 2;\n"
    "  add.u64 %rd9, %rd3, %rd8; st.global.f32 [%rd9], %f3;\n"
    "L_END: ret;\n"
    "}\n"
    /* 7. Fused Weighted BCEWithLogits Forward + Backward */
    ".visible .entry alien_bce_logits_fwd_bwd_f32(\n"
    "  .param .u64 p_logits, .param .u64 p_labels, .param .u64 p_dlogits,\n"
    "  .param .u64 p_loss_out, .param .s32 p_B, .param .f32 p_pos_weight\n"
    ") {\n"
    "  .reg .pred %p<3>; .reg .s32 %r<6>; .reg .s64 %rd<10>; .reg .f32 %f<12>;\n"
    "  ld.param.u64 %rd0, [p_logits]; ld.param.u64 %rd1, [p_labels];\n"
    "  ld.param.u64 %rd2, [p_dlogits]; ld.param.u64 %rd3, [p_loss_out];\n"
    "  ld.param.s32 %r0, [p_B]; ld.param.f32 %f0, [p_pos_weight];\n"
    "  mov.u32 %r1, %ctaid.x; mov.u32 %r2, %ntid.x; mov.u32 %r3, %tid.x;\n"
    "  mad.lo.s32 %r4, %r1, %r2, %r3; setp.ge.s32 %p0, %r4, %r0; @%p0 bra L_END;\n"
    "  cvt.s64.s32 %rd4, %r4; shl.b64 %rd5, %rd4, 2;\n"
    "  add.u64 %rd6, %rd0, %rd5; ld.global.f32 %f1, [%rd6];\n"
    "  add.u64 %rd7, %rd1, %rd5; ld.global.f32 %f2, [%rd7];\n"
    "  setp.gt.f32 %p1, %f2, 0.5; selp.f32 %f3, %f0, 1.0, %p1;\n"
    "  neg.f32 %f4, %f1; mul.f32 %f4, %f4, 0f3fb8aa3b; ex2.approx.f32 %f5, %f4;\n"
    "  add.f32 %f5, %f5, 1.0; rcp.rn.f32 %f6, %f5;\n"
    "  sub.f32 %f7, %f6, %f2; mul.f32 %f7, %f7, %f3; cvt.rn.f32.s32 %f8, %r0; div.rn.f32 %f7, %f7, %f8;\n"
    "  add.u64 %rd8, %rd2, %rd5; st.global.f32 [%rd8], %f7;\n"
    "  max.f32 %f9, %f1, 0.0; neg.f32 %f10, %f1; fma.rn.f32 %f9, %f10, %f2, %f9;\n"
    "  abs.f32 %f10, %f1; neg.f32 %f10, %f10; mul.f32 %f10, %f10, 0f3fb8aa3b;\n"
    "  ex2.approx.f32 %f10, %f10; add.f32 %f10, %f10, 1.0; lg2.approx.f32 %f10, %f10;\n"
    "  mul.f32 %f10, %f10, 0f3f317218; add.f32 %f9, %f9, %f10; mul.f32 %f9, %f9, %f3; div.rn.f32 %f9, %f9, %f8;\n"
    "  atom.global.add.f32 %f11, [%rd3], %f9;\n"
    "L_END: ret;\n"
    "}\n"
    /* 8. Fused Within-Session Pairwise Hinge Loss Forward + Backward (accumulates into dlogits & loss) */
    ".visible .entry alien_pairwise_hinge_fwd_bwd_f32(\n"
    "  .param .u64 p_logits, .param .u64 p_labels, .param .u64 p_sess,\n"
    "  .param .u64 p_dlogits, .param .u64 p_loss_out, .param .s32 p_B, .param .f32 p_inv_pairs\n"
    ") {\n"
    "  .reg .pred %p<5>; .reg .s32 %r<10>; .reg .s64 %rd<12>; .reg .f32 %f<10>;\n"
    "  ld.param.u64 %rd0, [p_logits]; ld.param.u64 %rd1, [p_labels]; ld.param.u64 %rd2, [p_sess];\n"
    "  ld.param.u64 %rd3, [p_dlogits]; ld.param.u64 %rd4, [p_loss_out];\n"
    "  ld.param.s32 %r0, [p_B]; ld.param.f32 %f0, [p_inv_pairs];\n"
    "  mov.u32 %r1, %ctaid.x; mov.u32 %r2, %ntid.x; mov.u32 %r3, %tid.x;\n"
    "  mad.lo.s32 %r4, %r1, %r2, %r3; setp.ge.s32 %p0, %r4, %r0; @%p0 bra L_END;\n"
    "  cvt.s64.s32 %rd5, %r4; shl.b64 %rd6, %rd5, 2;\n"
    "  add.u64 %rd7, %rd0, %rd6; ld.global.f32 %f1, [%rd7];\n"
    "  add.u64 %rd7, %rd1, %rd6; ld.global.f32 %f2, [%rd7];\n"
    "  add.u64 %rd7, %rd2, %rd6; ld.global.s32 %r5, [%rd7];\n"
    "  mov.f32 %f3, 0.0; mov.f32 %f4, 0.0; mov.s32 %r6, 0;\n"
    "L_J:\n"
    "  setp.ge.s32 %p1, %r6, %r0; @%p1 bra L_DONE;\n"
    "  cvt.s64.s32 %rd8, %r6; shl.b64 %rd9, %rd8, 2;\n"
    "  add.u64 %rd10, %rd2, %rd9; ld.global.s32 %r7, [%rd10];\n"
    "  setp.ne.s32 %p2, %r5, %r7; @%p2 bra L_NEXT;\n"
    "  add.u64 %rd10, %rd1, %rd9; ld.global.f32 %f5, [%rd10];\n"
    "  add.u64 %rd10, %rd0, %rd9; ld.global.f32 %f6, [%rd10];\n"
    "  // Case 1: i is positive vs j (y_i > y_j): loss += max(0, 1 - (l_i - l_j)), dl_i -= inv_pairs\n"
    "  setp.gt.f32 %p3, %f2, %f5; @!%p3 bra L_CASE2;\n"
    "  sub.f32 %f7, %f1, %f6; sub.f32 %f7, 1.0, %f7; setp.gt.f32 %p4, %f7, 0.0; @!%p4 bra L_NEXT;\n"
    "  fma.rn.f32 %f4, %f7, %f0, %f4; sub.f32 %f3, %f3, %f0; bra L_NEXT;\n"
    "L_CASE2:\n"
    "  // Case 2: j is positive vs i (y_j > y_i): dl_i += inv_pairs if 1 - (l_j - l_i) > 0\n"
    "  setp.gt.f32 %p3, %f5, %f2; @!%p3 bra L_NEXT;\n"
    "  sub.f32 %f7, %f6, %f1; sub.f32 %f7, 1.0, %f7; setp.gt.f32 %p4, %f7, 0.0; @!%p4 bra L_NEXT;\n"
    "  add.f32 %f3, %f3, %f0;\n"
    "L_NEXT: add.s32 %r6, %r6, 1; bra L_J;\n"
    "L_DONE:\n"
    "  add.u64 %rd11, %rd3, %rd6; ld.global.f32 %f8, [%rd11]; add.f32 %f8, %f8, %f3; st.global.f32 [%rd11], %f8;\n"
    "  atom.global.add.f32 %f9, [%rd4], %f4;\n"
    "L_END: ret;\n"
    "}\n"
    /* 9. Advance Adam/AdamW Bias Correction Buffer on Device (CUDA-Graph-safe) */
    ".visible .entry alien_adam_step_advance(\n"
    "  .param .u64 p_step_buf, .param .f32 p_beta1, .param .f32 p_beta2\n"
    ") {\n"
    "  .reg .u64 %rd0; .reg .f32 %f<6>;\n"
    "  ld.param.u64 %rd0, [p_step_buf]; ld.param.f32 %f0, [p_beta1]; ld.param.f32 %f1, [p_beta2];\n"
    "  ld.global.f32 %f2, [%rd0 + 8]; ld.global.f32 %f3, [%rd0 + 12];\n"
    "  mul.f32 %f2, %f2, %f0; mul.f32 %f3, %f3, %f1;\n"
    "  sub.f32 %f4, 1.0, %f2; sub.f32 %f5, 1.0, %f3;\n"
    "  st.global.f32 [%rd0], %f4; st.global.f32 [%rd0 + 4], %f5;\n"
    "  st.global.f32 [%rd0 + 8], %f2; st.global.f32 [%rd0 + 12], %f3;\n"
    "  ret;\n"
    "}\n"
    /* 10. Fused In-Place Adam / AdamW Step */
    ".visible .entry alien_adam_step_f32(\n"
    "  .param .u64 p_param, .param .u64 p_grad, .param .u64 p_m, .param .u64 p_v,\n"
    "  .param .u64 p_step_buf, .param .u64 p_n,\n"
    "  .param .f32 p_lr, .param .f32 p_beta1, .param .f32 p_beta2,\n"
    "  .param .f32 p_eps, .param .f32 p_wd, .param .s32 p_coupled\n"
    ") {\n"
    "  .reg .pred %p<3>; .reg .u32 %r<4>; .reg .s32 %rs<3>; .reg .u64 %rd<12>; .reg .f32 %f<18>;\n"
    "  ld.param.u64 %rd0, [p_param]; ld.param.u64 %rd1, [p_grad];\n"
    "  ld.param.u64 %rd2, [p_m]; ld.param.u64 %rd3, [p_v];\n"
    "  ld.param.u64 %rd4, [p_step_buf]; ld.param.u64 %rd5, [p_n];\n"
    "  ld.param.f32 %f0, [p_lr]; ld.param.f32 %f1, [p_beta1]; ld.param.f32 %f2, [p_beta2];\n"
    "  ld.param.f32 %f3, [p_eps]; ld.param.f32 %f4, [p_wd]; ld.param.s32 %rs0, [p_coupled];\n"
    "  mov.u32 %r0, %ctaid.x; mov.u32 %r1, %ntid.x; mov.u32 %r2, %tid.x;\n"
    "  mul.wide.u32 %rd6, %r0, %r1; cvt.u64.u32 %rd7, %r2; add.u64 %rd6, %rd6, %rd7; setp.ge.u64 %p0, %rd6, %rd5; @%p0 bra L_END;\n"
    "  ld.global.f32 %f5, [%rd4]; ld.global.f32 %f6, [%rd4 + 4];\n"
    "  shl.b64 %rd7, %rd6, 2;\n"
    "  add.u64 %rd8, %rd0, %rd7;  ld.global.f32 %f7, [%rd8];\n"
    "  add.u64 %rd9, %rd1, %rd7;  ld.global.f32 %f8, [%rd9];\n"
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
    "L_END: ret;\n"
    "}\n"
    /* 11. Copy 2D [B, D] into 3D slice [B, F, D] at feature index f_idx (and reverse) */
    ".visible .entry alien_copy_2d_to_3d_f32(\n"
    "  .param .u64 p_src, .param .u64 p_dst, .param .s32 p_B, .param .s32 p_F, .param .s32 p_D, .param .s32 p_fidx\n"
    ") {\n"
    "  .reg .pred %p<2>; .reg .s32 %r<10>; .reg .s64 %rd<8>; .reg .f32 %f0;\n"
    "  ld.param.u64 %rd0, [p_src]; ld.param.u64 %rd1, [p_dst];\n"
    "  ld.param.s32 %r0, [p_B]; ld.param.s32 %r1, [p_F]; ld.param.s32 %r2, [p_D]; ld.param.s32 %r3, [p_fidx];\n"
    "  mov.u32 %r4, %ctaid.x; mov.u32 %r5, %ntid.x; mov.u32 %r6, %tid.x;\n"
    "  mad.lo.s32 %r7, %r4, %r5, %r6; mul.lo.s32 %r8, %r0, %r2; setp.ge.s32 %p0, %r7, %r8; @%p0 bra L_END;\n"
    "  div.s32 %r8, %r7, %r2; rem.s32 %r9, %r7, %r2;\n"
    "  cvt.s64.s32 %rd2, %r7; shl.b64 %rd2, %rd2, 2; add.u64 %rd3, %rd0, %rd2; ld.global.f32 %f0, [%rd3];\n"
    "  mad.lo.s32 %r8, %r8, %r1, %r3; mad.lo.s32 %r8, %r8, %r2, %r9;\n"
    "  cvt.s64.s32 %rd4, %r8; shl.b64 %rd4, %rd4, 2; add.u64 %rd5, %rd1, %rd4; st.global.f32 [%rd5], %f0;\n"
    "L_END: ret;\n"
    "}\n"
    ".visible .entry alien_copy_3d_to_2d_f32(\n"
    "  .param .u64 p_src, .param .u64 p_dst, .param .s32 p_B, .param .s32 p_F, .param .s32 p_D, .param .s32 p_fidx\n"
    ") {\n"
    "  .reg .pred %p<2>; .reg .s32 %r<10>; .reg .s64 %rd<8>; .reg .f32 %f0;\n"
    "  ld.param.u64 %rd0, [p_src]; ld.param.u64 %rd1, [p_dst];\n"
    "  ld.param.s32 %r0, [p_B]; ld.param.s32 %r1, [p_F]; ld.param.s32 %r2, [p_D]; ld.param.s32 %r3, [p_fidx];\n"
    "  mov.u32 %r4, %ctaid.x; mov.u32 %r5, %ntid.x; mov.u32 %r6, %tid.x;\n"
    "  mad.lo.s32 %r7, %r4, %r5, %r6; mul.lo.s32 %r8, %r0, %r2; setp.ge.s32 %p0, %r7, %r8; @%p0 bra L_END;\n"
    "  div.s32 %r8, %r7, %r2; rem.s32 %r9, %r7, %r2;\n"
    "  mad.lo.s32 %r8, %r8, %r1, %r3; mad.lo.s32 %r8, %r8, %r2, %r9;\n"
    "  cvt.s64.s32 %rd4, %r8; shl.b64 %rd4, %rd4, 2; add.u64 %rd5, %rd0, %rd4; ld.global.f32 %f0, [%rd5];\n"
    "  cvt.s64.s32 %rd2, %r7; shl.b64 %rd2, %rd2, 2; add.u64 %rd3, %rd1, %rd2; st.global.f32 [%rd3], %f0;\n"
    "L_END: ret;\n"
    "}\n"
    /* 12. Universal 2D Column-Slice Copy: dst[b, d_off + c] = src[b, s_off + c] for c in [0..width) */
    ".visible .entry alien_copy_2d_slice_f32(\n"
    "  .param .u64 p_src, .param .u64 p_dst,\n"
    "  .param .s32 p_B, .param .s32 p_ss, .param .s32 p_so,\n"
    "  .param .s32 p_ds, .param .s32 p_do, .param .s32 p_w\n"
    ") {\n"
    "  .reg .pred %p0; .reg .s32 %r<12>; .reg .s64 %rd<8>; .reg .f32 %f0;\n"
    "  ld.param.u64 %rd0, [p_src]; ld.param.u64 %rd1, [p_dst];\n"
    "  ld.param.s32 %r0, [p_B]; ld.param.s32 %r1, [p_ss]; ld.param.s32 %r2, [p_so];\n"
    "  ld.param.s32 %r3, [p_ds]; ld.param.s32 %r4, [p_do]; ld.param.s32 %r5, [p_w];\n"
    "  mov.u32 %r6, %ctaid.x; mov.u32 %r7, %ntid.x; mov.u32 %r8, %tid.x;\n"
    "  mad.lo.s32 %r9, %r6, %r7, %r8; mul.lo.s32 %r10, %r0, %r5; setp.ge.s32 %p0, %r9, %r10; @%p0 bra L_END;\n"
    "  div.s32 %r10, %r9, %r5; rem.s32 %r11, %r9, %r5;\n"
    "  mad.lo.s32 %r6, %r10, %r1, %r2; add.s32 %r6, %r6, %r11;\n"
    "  cvt.s64.s32 %rd2, %r6; shl.b64 %rd2, %rd2, 2; add.u64 %rd3, %rd0, %rd2; ld.global.f32 %f0, [%rd3];\n"
    "  mad.lo.s32 %r7, %r10, %r3, %r4; add.s32 %r7, %r7, %r11;\n"
    "  cvt.s64.s32 %rd4, %r7; shl.b64 %rd4, %rd4, 2; add.u64 %rd5, %rd1, %rd4; st.global.f32 [%rd5], %f0;\n"
    "L_END: ret;\n"
    "}\n"
    /* 13. Fast Stream-Ordered 64-bit Fill (replaces synchronous cuMemcpyHtoD for f64/i64 FILL!) */
    ".visible .entry alien_fill_u64(\n"
    "  .param .u64 p_dst, .param .u64 p_val, .param .u64 p_n\n"
    ") {\n"
    "  .reg .pred %p0; .reg .u32 %r<4>; .reg .u64 %rd<6>;\n"
    "  ld.param.u64 %rd0, [p_dst]; ld.param.u64 %rd1, [p_val]; ld.param.u64 %rd2, [p_n];\n"
    "  mov.u32 %r0, %ctaid.x; mov.u32 %r1, %ntid.x; mov.u32 %r2, %tid.x;\n"
    "  mul.wide.u32 %rd3, %r0, %r1; cvt.u64.u32 %rd4, %r2; add.u64 %rd3, %rd3, %rd4; setp.ge.u64 %p0, %rd3, %rd2; @%p0 bra L_END;\n"
    "  shl.b64 %rd4, %rd3, 3; add.u64 %rd5, %rd0, %rd4; st.global.u64 [%rd5], %rd1;\n"
    "L_END: ret;\n"
    "}\n";

static bool rt_cuda_ensure_recsys_mod(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.recsys_mod) return true;
    if (!st->is_cuda || !st->cu.loaded) {
        if (errcode) strcpy(errcode, "ERR_NO_CUDA");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "CUDA not initialized");
        return false;
    }
    CUmodule mod = NULL;
    CUresult r = st->cu.cuModuleLoadDataEx(&mod, RT_CUDA_RECSYS_PTX, 0, NULL, NULL);
    if (r != CUDA_SUCCESS || !mod) {
        if (errcode) strcpy(errcode, "ERR_CUDA");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "cuModuleLoadDataEx(recsys) failed: %d", r);
        return false;
    }
    bool ok = true;
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_tbe_fwd,          mod, "alien_tbe_fwd_f32") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_tbe_ht_clear,     mod, "alien_tbe_ht_clear") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_tbe_dedup_insert, mod, "alien_tbe_dedup_insert") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_tbe_dedup_lookup, mod, "alien_tbe_dedup_lookup") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_tbe_zero_grads,   mod, "alien_tbe_bwd_zero_grads") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_tbe_bwd_accum,    mod, "alien_tbe_bwd_accum") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_tbe_adagrad_apply,mod, "alien_tbe_rowwise_adagrad_apply") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_interact_fwd,     mod, "alien_dlrm_interact_fwd_f32") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_interact_bwd,     mod, "alien_dlrm_interact_bwd_f32") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_bias_relu_fwd,    mod, "alien_bias_relu_fwd_f32") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_relu_bias_bwd,    mod, "alien_relu_bias_bwd_f32") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_bce_fwd_bwd,      mod, "alien_bce_logits_fwd_bwd_f32") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_hinge_fwd_bwd,    mod, "alien_pairwise_hinge_fwd_bwd_f32") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_adam_advance,     mod, "alien_adam_step_advance") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_adam_step,        mod, "alien_adam_step_f32") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_copy_2d_to_3d,    mod, "alien_copy_2d_to_3d_f32") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_copy_3d_to_2d,    mod, "alien_copy_3d_to_2d_f32") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_copy_2d_slice,    mod, "alien_copy_2d_slice_f32") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_fill_u64,         mod, "alien_fill_u64") == CUDA_SUCCESS);
    if (!ok) {
        st->cu.cuModuleUnload(mod);
        if (errcode) strcpy(errcode, "ERR_CUDA");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "cuModuleGetFunction(recsys) failed");
        return false;
    }
    st->cu.recsys_mod = mod;
    return true;
}

/* PTX kernels use typed, flat spans. Slots do not encode tensor rank. */
static bool rt_recsys_slot(const RtSlot *slot, RtDtype dtype, int64_t n) {
    size_t es = rt_dtype_size(dtype);
    return slot && slot->is_cuda && slot->dev_ptr && slot->dtype == dtype &&
           n >= 0 && slot->numel >= n && (uint64_t)n <= slot->nbytes / es;
}

/* The grids with signed 32-bit linear PTX indices use 128/256-thread blocks. */
static unsigned int rt_recsys_grid(int64_t n, unsigned int block) {
    return (unsigned int)(1 + ((uint64_t)n - 1) / block);
}

static bool rt_recsys_distinct(RtSlot *const *slots, size_t n) {
    for (size_t i = 0; i < n; ++i) {
        for (size_t j = 0; j < i; ++j) {
            if (slots[i]->dev_ptr == slots[j]->dev_ptr) return false;
        }
    }
    return true;
}

static bool rt_recsys_tbe_layout(int B, int T, int D, int out_F, int out_f_off, int dim_max) {
    return B > 0 && T > 0 && T <= 65535 && D > 0 && D <= dim_max &&
           out_f_off >= 0 && out_F >= (int64_t)T + out_f_off && (int64_t)B * out_F <= INT_MAX;
}

static bool rt_recsys_interact_layout(int B, int F, int D, int P) {
    /* Backward computes P's canonical triangular indexing in signed 32-bit. */
    return B > 0 && F > 0 && F <= 46340 && D > 0 && (int64_t)F * D <= INT_MAX &&
           P == (int64_t)F * (F - 1) / 2 && (int64_t)D + P <= INT_MAX - 255;
}

static bool rt_recsys_beta(float v) { return v >= 0.0f && v < 1.0f; }

static unsigned int rt_next_pow2_u32(unsigned int x) {
    unsigned int p = 32u;
    while (p < x && p < 256u) p <<= 1u;
    return p;
}

static bool rt_recsys_tbe_fwd(RtState *st, RtSlot *tables, RtSlot *row_offs,
                              RtSlot *indices, RtSlot *offsets, RtSlot *out,
                              int32_t B, int32_t T, int32_t D, int32_t out_F,
                              int32_t out_f_off, int32_t mode_mean,
                              char *errcode, char *errbuf, size_t errsz) {
    if (!rt_recsys_tbe_layout(B, T, D, out_F, out_f_off, 1024) ||
        !rt_recsys_slot(tables, DT_F32, D) || tables->numel % D || tables->numel / D > INT_MAX ||
        !rt_recsys_slot(row_offs, DT_I64, T) || !rt_recsys_slot(indices, DT_I32, 0) || indices->numel > INT_MAX ||
        !rt_recsys_slot(offsets, DT_I32, (int64_t)B * T + 1) ||
        !rt_recsys_slot(out, DT_F32, (int64_t)B * out_F * D) || out == tables) {
        return rt_cgraph_fail(errcode, errbuf, errsz, "ERR_INVALID_ARG", "bad TBE_FWD layout or slots");
    }
    int32_t nnz = (int32_t)indices->numel, rows = (int32_t)(tables->numel / D);
    if (!rt_cuda_ensure_recsys_mod(st, errcode, errbuf, errsz)) return false;
    CUdeviceptr p0 = tables->dev_ptr, p1 = row_offs->dev_ptr, p2 = indices->dev_ptr,
                p3 = offsets->dev_ptr, p4 = out->dev_ptr;
    void *params[] = { &p0, &p1, &p2, &p3, &p4, &B, &T, &D, &out_F, &out_f_off, &mode_mean, &nnz, &rows };
    CUresult r = st->cu.cuLaunchKernel(st->cu.fn_tbe_fwd, (unsigned int)B, (unsigned int)T, 1u,
                                       (unsigned int)D, 1u, 1u, 0, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) { strcpy(errcode, "ERR_CUDA"); snprintf(errbuf, errsz, "TBE_FWD launch failed: %d", r); return false; }
    st->cuda_launches++;
    return true;
}

static bool rt_recsys_tbe_bwd_adagrad(RtState *st, RtSlot *tables, RtSlot *row_acc,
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
    if (!rt_recsys_tbe_layout(B, T, D, out_F, out_f_off, 256) ||
        ht_cap < 2 || (ht_cap & (ht_cap - 1)) != 0 || max_active <= 0 || !(lr >= 0.0f) || !(eps > 0.0f) ||
        !rt_recsys_slot(tables, DT_F32, D) || tables->numel % D || tables->numel / D > INT_MAX ||
        !rt_recsys_slot(row_offs, DT_I64, T) || !rt_recsys_slot(indices, DT_I32, 0) || indices->numel > INT_MAX ||
        !rt_recsys_slot(offsets, DT_I32, (int64_t)B * T + 1) ||
        !rt_recsys_slot(row_acc, DT_F32, tables->numel / D) ||
        !rt_recsys_slot(dout, DT_F32, (int64_t)B * out_F * D) ||
        !rt_recsys_slot(ht_keys, DT_I32, ht_cap) || !rt_recsys_slot(ht_slots, DT_I32, ht_cap) ||
        !rt_recsys_slot(active_rows, DT_I32, max_active) || !rt_recsys_slot(active_cnt, DT_I32, 1) ||
        !rt_recsys_slot(nnz_slot, DT_I32, indices->numel) ||
        !rt_recsys_slot(active_grads, DT_F32, (int64_t)max_active * D)) {
        return rt_cgraph_fail(errcode, errbuf, errsz, "ERR_INVALID_ARG", "bad TBE_BWD_ADAGRAD layout or slots");
    }
    int32_t nnz = (int32_t)indices->numel, rows = (int32_t)(tables->numel / D);
    int32_t max_unique = nnz < rows ? nnz : rows;
    RtSlot *slots[] = { tables, row_acc, row_offs, indices, offsets, dout, ht_keys, ht_slots,
                        active_rows, active_cnt, nnz_slot, active_grads };
    if (ht_cap < max_unique || max_active < max_unique || !rt_recsys_distinct(slots, sizeof(slots) / sizeof(*slots))) {
        return rt_cgraph_fail(errcode, errbuf, errsz, "ERR_INVALID_ARG", "TBE_BWD_ADAGRAD scratch is undersized or aliased");
    }
    if (!rt_cuda_ensure_recsys_mod(st, errcode, errbuf, errsz)) return false;
    int32_t mask = ht_cap - 1;
    CUdeviceptr pt = tables->dev_ptr, pa = row_acc->dev_ptr, pro = row_offs->dev_ptr,
                pi = indices->dev_ptr, po = offsets->dev_ptr, pdo = dout->dev_ptr,
                phk = ht_keys->dev_ptr, phs = ht_slots->dev_ptr, par = active_rows->dev_ptr,
                pac = active_cnt->dev_ptr, pns = nnz_slot->dev_ptr, pag = active_grads->dev_ptr;
    CUresult r;
    /* 1. Clear hash table + active_cnt */
    {
        void *p[4] = { &phk, &phs, &pac, &ht_cap };
        unsigned int gx = rt_recsys_grid(ht_cap, 256u);
        r = st->cu.cuLaunchKernel(st->cu.fn_tbe_ht_clear, gx, 1u, 1u, 256u, 1u, 1u, 0, st->cu.stream, p, NULL);
        if (r != CUDA_SUCCESS) goto fail;
        st->cuda_launches++;
    }
    /* 2. Pass 1: CAS-insert unique active global rows (deadlock-free) */
    {
        void *p[] = { &pro, &pi, &po, &phk, &phs, &par, &pac, &B, &T, &mask, &nnz, &rows, &max_active };
        unsigned int gx = rt_recsys_grid((int64_t)B * T, 128u);
        r = st->cu.cuLaunchKernel(st->cu.fn_tbe_dedup_insert, gx, 1u, 1u, 128u, 1u, 1u, 0, st->cu.stream, p, NULL);
        if (r != CUDA_SUCCESS) goto fail;
        st->cuda_launches++;
    }
    /* 3. Pass 2: Lookup nnz_slot[k] from populated hash table */
    {
        void *p[] = { &pro, &pi, &po, &phk, &phs, &pns, &B, &T, &mask, &nnz, &rows };
        unsigned int gx = rt_recsys_grid((int64_t)B * T, 128u);
        r = st->cu.cuLaunchKernel(st->cu.fn_tbe_dedup_lookup, gx, 1u, 1u, 128u, 1u, 1u, 0, st->cu.stream, p, NULL);
        if (r != CUDA_SUCCESS) goto fail;
        st->cuda_launches++;
    }
    /* 4. Zero active_grads[0..active_cnt * D) */
    {
        void *p[3] = { &pag, &pac, &D };
        r = st->cu.cuLaunchKernel(st->cu.fn_tbe_zero_grads, (unsigned int)max_active, 1u, 1u,
                                  (unsigned int)D, 1u, 1u, 0, st->cu.stream, p, NULL);
        if (r != CUDA_SUCCESS) goto fail;
        st->cuda_launches++;
    }
    /* 5. Accumulate bag grads into active_grads */
    {
        void *p[] = { &pdo, &po, &pns, &pag, &B, &T, &D, &out_F, &out_f_off, &mode_mean, &nnz };
        r = st->cu.cuLaunchKernel(st->cu.fn_tbe_bwd_accum, (unsigned int)B, (unsigned int)T, 1u,
                                  (unsigned int)D, 1u, 1u, 0, st->cu.stream, p, NULL);
        if (r != CUDA_SUCCESS) goto fail;
        st->cuda_launches++;
    }
    /* 6. Sparse active-row-only RowWiseAdagrad update */
    {
        void *p[8] = { &pt, &pa, &par, &pag, &pac, &D, &lr, &eps };
        unsigned int bx = rt_next_pow2_u32((unsigned int)D);
        r = st->cu.cuLaunchKernel(st->cu.fn_tbe_adagrad_apply, (unsigned int)max_active, 1u, 1u,
                                  bx, 1u, 1u, 0, st->cu.stream, p, NULL);
        if (r != CUDA_SUCCESS) goto fail;
        st->cuda_launches++;
    }
    return true;
fail:
    strcpy(errcode, "ERR_CUDA");
    snprintf(errbuf, errsz, "TBE_BWD_ADAGRAD launch failed: %d", r);
    return false;
}

static bool rt_recsys_interact_fwd(RtState *st, RtSlot *all_f, RtSlot *pair_i, RtSlot *pair_j, RtSlot *out,
                                   int32_t B, int32_t F, int32_t D, int32_t P,
                                   char *errcode, char *errbuf, size_t errsz) {
    if (!rt_recsys_interact_layout(B, F, D, P) ||
        !rt_recsys_slot(all_f, DT_F32, (int64_t)B * F * D) ||
        !rt_recsys_slot(pair_i, DT_I32, P) || !rt_recsys_slot(pair_j, DT_I32, P) ||
        !rt_recsys_slot(out, DT_F32, (int64_t)B * (D + P)) || out == all_f) {
        return rt_cgraph_fail(errcode, errbuf, errsz, "ERR_INVALID_ARG", "bad DLRM_INTERACT_FWD layout or slots");
    }
    if (!rt_cuda_ensure_recsys_mod(st, errcode, errbuf, errsz)) return false;
    CUdeviceptr p0 = all_f->dev_ptr, p1 = pair_i->dev_ptr, p2 = pair_j->dev_ptr, p3 = out->dev_ptr;
    void *params[8] = { &p0, &p1, &p2, &p3, &B, &F, &D, &P };
    CUresult r = st->cu.cuLaunchKernel(st->cu.fn_interact_fwd, (unsigned int)B, 1u, 1u,
                                       256u, 1u, 1u, 0, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) { strcpy(errcode, "ERR_CUDA"); snprintf(errbuf, errsz, "DLRM_INTERACT_FWD failed: %d", r); return false; }
    st->cuda_launches++;
    return true;
}

static bool rt_recsys_interact_bwd(RtState *st, RtSlot *all_f, RtSlot *dout, RtSlot *d_all_f,
                                   int32_t B, int32_t F, int32_t D, int32_t P,
                                   char *errcode, char *errbuf, size_t errsz) {
    if (!rt_recsys_interact_layout(B, F, D, P) || D > 1024 ||
        !rt_recsys_slot(all_f, DT_F32, (int64_t)B * F * D) ||
        !rt_recsys_slot(dout, DT_F32, (int64_t)B * (D + P)) ||
        !rt_recsys_slot(d_all_f, DT_F32, (int64_t)B * F * D) || d_all_f == all_f || d_all_f == dout) {
        return rt_cgraph_fail(errcode, errbuf, errsz, "ERR_INVALID_ARG", "bad DLRM_INTERACT_BWD layout or slots");
    }
    if (!rt_cuda_ensure_recsys_mod(st, errcode, errbuf, errsz)) return false;
    CUdeviceptr p0 = all_f->dev_ptr, p1 = dout->dev_ptr, p2 = d_all_f->dev_ptr;
    void *params[7] = { &p0, &p1, &p2, &B, &F, &D, &P };
    CUresult r = st->cu.cuLaunchKernel(st->cu.fn_interact_bwd, (unsigned int)B, (unsigned int)F, 1u,
                                       (unsigned int)D, 1u, 1u, 0, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) { strcpy(errcode, "ERR_CUDA"); snprintf(errbuf, errsz, "DLRM_INTERACT_BWD failed: %d", r); return false; }
    st->cuda_launches++;
    return true;
}

static bool rt_recsys_bias_relu_fwd(RtState *st, RtSlot *x, RtSlot *bias, RtSlot *out,
                                    int32_t B, int32_t C, int32_t do_relu,
                                    char *errcode, char *errbuf, size_t errsz) {
    int64_t total = (int64_t)B * C;
    if (B <= 0 || C <= 0 || total > INT_MAX || !rt_recsys_slot(x, DT_F32, total) ||
        !rt_recsys_slot(bias, DT_F32, C) || !rt_recsys_slot(out, DT_F32, total) || out == bias) {
        return rt_cgraph_fail(errcode, errbuf, errsz, "ERR_INVALID_ARG", "bad BIAS_RELU_FWD layout or slots");
    }
    if (!rt_cuda_ensure_recsys_mod(st, errcode, errbuf, errsz)) return false;
    CUdeviceptr p0 = x->dev_ptr, p1 = bias->dev_ptr, p2 = out->dev_ptr;
    void *params[6] = { &p0, &p1, &p2, &B, &C, &do_relu };
    unsigned int gx = rt_recsys_grid(total, 256u);
    CUresult r = st->cu.cuLaunchKernel(st->cu.fn_bias_relu_fwd, gx, 1u, 1u, 256u, 1u, 1u, 0, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) { strcpy(errcode, "ERR_CUDA"); snprintf(errbuf, errsz, "BIAS_RELU_FWD failed: %d", r); return false; }
    st->cuda_launches++;
    return true;
}

static bool rt_recsys_relu_bias_bwd(RtState *st, RtSlot *y, RtSlot *dy, RtSlot *dx, RtSlot *dbias,
                                    int32_t B, int32_t C, int32_t do_relu,
                                    char *errcode, char *errbuf, size_t errsz) {
    int64_t total = (int64_t)B * C;
    if (B <= 0 || B > INT_MAX - 127 || C <= 0 || total > INT_MAX ||
        !rt_recsys_slot(y, DT_F32, total) || !rt_recsys_slot(dy, DT_F32, total) ||
        !rt_recsys_slot(dx, DT_F32, total) || !rt_recsys_slot(dbias, DT_F32, C) ||
        dbias == y || dbias == dy || dbias == dx) {
        return rt_cgraph_fail(errcode, errbuf, errsz, "ERR_INVALID_ARG", "bad RELU_BIAS_BWD layout or slots");
    }
    if (!rt_cuda_ensure_recsys_mod(st, errcode, errbuf, errsz)) return false;
    CUdeviceptr p0 = y->dev_ptr, p1 = dy->dev_ptr, p2 = dx->dev_ptr, p3 = dbias->dev_ptr;
    void *params[7] = { &p0, &p1, &p2, &p3, &B, &C, &do_relu };
    CUresult r = st->cu.cuLaunchKernel(st->cu.fn_relu_bias_bwd, (unsigned int)C, 1u, 1u,
                                       128u, 1u, 1u, 0, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) { strcpy(errcode, "ERR_CUDA"); snprintf(errbuf, errsz, "RELU_BIAS_BWD failed: %d", r); return false; }
    st->cuda_launches++;
    return true;
}

static bool rt_recsys_bce_fwd_bwd(RtState *st, RtSlot *logits, RtSlot *labels,
                                  RtSlot *dlogits, RtSlot *loss_out,
                                  int32_t B, float pos_weight,
                                  char *errcode, char *errbuf, size_t errsz) {
    if (B <= 0 || !(pos_weight >= 0.0f) || !rt_recsys_slot(logits, DT_F32, B) ||
        !rt_recsys_slot(labels, DT_F32, B) || !rt_recsys_slot(dlogits, DT_F32, B) ||
        !rt_recsys_slot(loss_out, DT_F32, 1) || loss_out == logits || loss_out == labels || loss_out == dlogits) {
        return rt_cgraph_fail(errcode, errbuf, errsz, "ERR_INVALID_ARG", "bad BCE_FWD_BWD layout or slots");
    }
    if (!rt_cuda_ensure_recsys_mod(st, errcode, errbuf, errsz)) return false;
    if (!st->cu.cuMemsetD32Async || st->cu.cuMemsetD32Async(loss_out->dev_ptr, 0, 1, st->cu.stream) != CUDA_SUCCESS) {
        strcpy(errcode, "ERR_CUDA"); snprintf(errbuf, errsz, "BCE_FWD_BWD zero loss failed"); return false;
    }
    CUdeviceptr p0 = logits->dev_ptr, p1 = labels->dev_ptr, p2 = dlogits->dev_ptr, p3 = loss_out->dev_ptr;
    void *params[6] = { &p0, &p1, &p2, &p3, &B, &pos_weight };
    unsigned int gx = rt_recsys_grid(B, 256u);
    CUresult r = st->cu.cuLaunchKernel(st->cu.fn_bce_fwd_bwd, gx, 1u, 1u, 256u, 1u, 1u, 0, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) { strcpy(errcode, "ERR_CUDA"); snprintf(errbuf, errsz, "BCE_FWD_BWD failed: %d", r); return false; }
    st->cuda_launches++;
    return true;
}

static bool rt_recsys_hinge_fwd_bwd(RtState *st, RtSlot *logits, RtSlot *labels, RtSlot *sess_ids,
                                    RtSlot *dlogits, RtSlot *loss_out,
                                    int32_t B, float inv_pairs,
                                    char *errcode, char *errbuf, size_t errsz) {
    if (B <= 0 || !(inv_pairs >= 0.0f) || !rt_recsys_slot(logits, DT_F32, B) ||
        !rt_recsys_slot(labels, DT_F32, B) || !rt_recsys_slot(sess_ids, DT_I32, B) ||
        !rt_recsys_slot(dlogits, DT_F32, B) || !rt_recsys_slot(loss_out, DT_F32, 1) ||
        dlogits == logits || dlogits == labels || loss_out == logits || loss_out == labels || loss_out == dlogits) {
        return rt_cgraph_fail(errcode, errbuf, errsz, "ERR_INVALID_ARG", "bad HINGE_FWD_BWD layout or slots");
    }
    if (!rt_cuda_ensure_recsys_mod(st, errcode, errbuf, errsz)) return false;
    CUdeviceptr p0 = logits->dev_ptr, p1 = labels->dev_ptr, p2 = sess_ids->dev_ptr,
                p3 = dlogits->dev_ptr, p4 = loss_out->dev_ptr;
    void *params[7] = { &p0, &p1, &p2, &p3, &p4, &B, &inv_pairs };
    unsigned int gx = rt_recsys_grid(B, 256u);
    CUresult r = st->cu.cuLaunchKernel(st->cu.fn_hinge_fwd_bwd, gx, 1u, 1u, 256u, 1u, 1u, 0, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) { strcpy(errcode, "ERR_CUDA"); snprintf(errbuf, errsz, "HINGE_FWD_BWD failed: %d", r); return false; }
    st->cuda_launches++;
    return true;
}

static bool rt_recsys_adam_advance(RtState *st, RtSlot *step_buf, float beta1, float beta2,
                                   char *errcode, char *errbuf, size_t errsz) {
    if (!rt_recsys_slot(step_buf, DT_F32, 4) || !rt_recsys_beta(beta1) || !rt_recsys_beta(beta2)) {
        return rt_cgraph_fail(errcode, errbuf, errsz, "ERR_INVALID_ARG", "bad ADAM_ADVANCE args");
    }
    if (!rt_cuda_ensure_recsys_mod(st, errcode, errbuf, errsz)) return false;
    CUdeviceptr p0 = step_buf->dev_ptr;
    void *params[3] = { &p0, &beta1, &beta2 };
    CUresult r = st->cu.cuLaunchKernel(st->cu.fn_adam_advance, 1u, 1u, 1u, 1u, 1u, 1u, 0, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) { strcpy(errcode, "ERR_CUDA"); snprintf(errbuf, errsz, "ADAM_ADVANCE failed: %d", r); return false; }
    st->cuda_launches++;
    return true;
}

static bool rt_recsys_adam_step(RtState *st, RtSlot *param, RtSlot *grad, RtSlot *m, RtSlot *v,
                                RtSlot *step_buf, float lr, float beta1, float beta2,
                                float eps, float wd, int32_t coupled,
                                char *errcode, char *errbuf, size_t errsz) {
    if (!param || !rt_recsys_slot(param, DT_F32, param->numel) ||
        !rt_recsys_slot(grad, DT_F32, param->numel) || grad->numel != param->numel ||
        !rt_recsys_slot(m, DT_F32, param->numel) || m->numel != param->numel ||
        !rt_recsys_slot(v, DT_F32, param->numel) || v->numel != param->numel ||
        !rt_recsys_slot(step_buf, DT_F32, 4) || !rt_recsys_beta(beta1) || !rt_recsys_beta(beta2) ||
        !(lr >= 0.0f) || !(eps > 0.0f) || !(wd >= 0.0f)) {
        return rt_cgraph_fail(errcode, errbuf, errsz, "ERR_INVALID_ARG", "bad ADAM_STEP dtype, shape or coefficients");
    }
    RtSlot *slots[] = { param, grad, m, v, step_buf };
    if (!rt_recsys_distinct(slots, sizeof(slots) / sizeof(*slots))) {
        return rt_cgraph_fail(errcode, errbuf, errsz, "ERR_INVALID_ARG", "ADAM_STEP slots must be distinct");
    }
    if (!rt_cuda_ensure_recsys_mod(st, errcode, errbuf, errsz)) return false;
    if (param->numel == 0) return true;
    uint64_t n = (uint64_t)param->numel;
    CUdeviceptr p0 = param->dev_ptr, p1 = grad->dev_ptr, p2 = m->dev_ptr, p3 = v->dev_ptr, p4 = step_buf->dev_ptr;
    void *params[12] = { &p0, &p1, &p2, &p3, &p4, &n, &lr, &beta1, &beta2, &eps, &wd, &coupled };
    unsigned int gx = (unsigned int)((n + 255ULL) / 256ULL);
    CUresult r = st->cu.cuLaunchKernel(st->cu.fn_adam_step, gx, 1u, 1u, 256u, 1u, 1u, 0, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) { strcpy(errcode, "ERR_CUDA"); snprintf(errbuf, errsz, "ADAM_STEP failed: %d", r); return false; }
    st->cuda_launches++;
    return true;
}

static bool rt_recsys_copy_slice(RtState *st, bool to_3d, RtSlot *src, RtSlot *dst,
                                 int32_t B, int32_t F, int32_t D, int32_t fidx,
                                 char *errcode, char *errbuf, size_t errsz) {
    int64_t total = (int64_t)B * D;
    if (B <= 0 || F <= 0 || D <= 0 || fidx < 0 || fidx >= F || total > INT_MAX || total * F > INT_MAX ||
        !rt_recsys_slot(src, DT_F32, to_3d ? total : total * F) ||
        !rt_recsys_slot(dst, DT_F32, to_3d ? total * F : total) || src == dst) {
        return rt_cgraph_fail(errcode, errbuf, errsz, "ERR_INVALID_ARG", "bad COPY_SLICE layout or slots");
    }
    if (!rt_cuda_ensure_recsys_mod(st, errcode, errbuf, errsz)) return false;
    CUdeviceptr p0 = src->dev_ptr, p1 = dst->dev_ptr;
    void *params[6] = { &p0, &p1, &B, &F, &D, &fidx };
    unsigned int gx = rt_recsys_grid(total, 256u);
    CUfunction fn = to_3d ? st->cu.fn_copy_2d_to_3d : st->cu.fn_copy_3d_to_2d;
    CUresult r = st->cu.cuLaunchKernel(fn, gx, 1u, 1u, 256u, 1u, 1u, 0, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) { strcpy(errcode, "ERR_CUDA"); snprintf(errbuf, errsz, "COPY_SLICE failed: %d", r); return false; }
    st->cuda_launches++;
    return true;
}

/* -------------------------------------------------------------------------
 * Unified RPC Dispatcher for CUDA Graphs + In-Place GEMM/Copy + Fused RecSys
 * Returns: 1 = handled OK (payload filled), -1 = handled ERROR, 0 = unknown verb
 * ------------------------------------------------------------------------- */

static RtSlot *rt_ext_slot(RtState *st, const char *tok) {
    uint64_t h = 0;
    if (!rt_parse_u64(tok, &h)) return NULL;
    return rt_lookup_handle(st, h);
}

static bool rt_ext_parse_f32(const char *s, float *out) {
    if (!s || !*s) return false;
    char *end = NULL;
    float v = strtof(s, &end);
    if (end == s || *end != '\0' || !isfinite(v)) return false;
    *out = v;
    return true;
}

static int rt_cuda_ext_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                    char *payload, size_t payload_sz,
                                    char *errcode, char *errbuf, size_t errsz) {
    payload[0] = '\0';
    if (strcmp(verb, "CGRAPH_BEGIN") == 0) {
        if (ntoks != 3) { strcpy(errcode, "ERR_PARSE"); snprintf(errbuf, errsz, "CGRAPH_BEGIN takes no args"); return -1; }
        return rt_cgraph_begin(st, errcode, errbuf, errsz) ? 1 : -1;
    }
    if (strcmp(verb, "CGRAPH_END") == 0) {
        if (ntoks != 3) { strcpy(errcode, "ERR_PARSE"); snprintf(errbuf, errsz, "CGRAPH_END takes no args"); return -1; }
        int gid = rt_cgraph_end(st, errcode, errbuf, errsz);
        if (gid < 0) return -1;
        snprintf(payload, payload_sz, "%d", gid);
        return 1;
    }
    if (strcmp(verb, "CGRAPH_RUN") == 0) {
        int gid = 0, do_sync = 1, repeat = 1;
        if (ntoks < 4 || ntoks > 6 || !rt_parse_int(toks[3], &gid)) {
            strcpy(errcode, "ERR_PARSE"); snprintf(errbuf, errsz, "CGRAPH_RUN expects gid [sync] [repeat]"); return -1;
        }
        if (ntoks >= 5 && (!rt_parse_int(toks[4], &do_sync) || (do_sync != 0 && do_sync != 1))) { strcpy(errcode, "ERR_PARSE"); return -1; }
        if (ntoks >= 6 && !rt_parse_int(toks[5], &repeat)) { strcpy(errcode, "ERR_PARSE"); return -1; }
        return rt_cgraph_run(st, gid, do_sync != 0, repeat, errcode, errbuf, errsz) ? 1 : -1;
    }
    if (strcmp(verb, "CGRAPH_FREE") == 0) {
        int gid = 0;
        if (ntoks != 4 || !rt_parse_int(toks[3], &gid)) { strcpy(errcode, "ERR_PARSE"); return -1; }
        return rt_cgraph_free(st, gid, errcode, errbuf, errsz) ? 1 : -1;
    }
    if (strcmp(verb, "COPY_INTO") == 0) {
        if (ntoks != 5) { strcpy(errcode, "ERR_PARSE"); return -1; }
        RtSlot *src = rt_ext_slot(st, toks[3]);
        RtSlot *dst = rt_ext_slot(st, toks[4]);
        return rt_cuda_copy_into(st, src, dst, errcode, errbuf, errsz) ? 1 : -1;
    }
    if (strcmp(verb, "GEMM_INTO") == 0) {
        int64_t M = 0, N = 0, K = 0, ta = 0, tb = 0;
        if (ntoks != 11 ||
            !rt_parse_i64(toks[6], &M) || !rt_parse_i64(toks[7], &N) || !rt_parse_i64(toks[8], &K) ||
            !rt_parse_i64(toks[9], &ta) || !rt_parse_i64(toks[10], &tb)) {
            strcpy(errcode, "ERR_PARSE"); snprintf(errbuf, errsz, "GEMM_INTO expects A B C M N K ta tb"); return -1;
        }
        RtSlot *sa = rt_ext_slot(st, toks[3]);
        RtSlot *sb = rt_ext_slot(st, toks[4]);
        RtSlot *sc = rt_ext_slot(st, toks[5]);
        if (sc && (sc == sa || sc == sb) && M > 0 && N > 0 && K > 0) {
            strcpy(errcode, "ERR_INVALID_ARG"); snprintf(errbuf, errsz, "GEMM output aliases input"); return -1;
        }
        if (!rt_cublas_gemm(st, sa, sb, sc, M, N, K, ta != 0, tb != 0, errbuf, errsz)) {
            strcpy(errcode, "ERR_CUDA");
            return -1;
        }
        return 1;
    }
    if (strcmp(verb, "BMM_INTO") == 0) {
        int64_t B = 0, M = 0, N = 0, K = 0, ta = 0, tb = 0;
        if (ntoks != 12 ||
            !rt_parse_i64(toks[6], &B) || !rt_parse_i64(toks[7], &M) ||
            !rt_parse_i64(toks[8], &N) || !rt_parse_i64(toks[9], &K) ||
            !rt_parse_i64(toks[10], &ta) || !rt_parse_i64(toks[11], &tb)) {
            strcpy(errcode, "ERR_PARSE"); snprintf(errbuf, errsz, "BMM_INTO expects A B C B M N K ta tb"); return -1;
        }
        RtSlot *sa = rt_ext_slot(st, toks[3]);
        RtSlot *sb = rt_ext_slot(st, toks[4]);
        RtSlot *sc = rt_ext_slot(st, toks[5]);
        if (sc && (sc == sa || sc == sb) && M > 0 && N > 0 && K > 0) {
            strcpy(errcode, "ERR_INVALID_ARG"); snprintf(errbuf, errsz, "GEMM output aliases input"); return -1;
        }
        if (!rt_cublas_bmm(st, sa, sb, sc, B, M, N, K, ta != 0, tb != 0, errbuf, errsz)) {
            strcpy(errcode, "ERR_CUDA");
            return -1;
        }
        return 1;
    }
    if (strcmp(verb, "TBE_FWD") == 0) {
        int B = 0, T = 0, D = 0, out_F = 0, out_f_off = 0, mode_mean = 0;
        if (ntoks != 14 ||
            !rt_parse_int(toks[8], &B) || !rt_parse_int(toks[9], &T) || !rt_parse_int(toks[10], &D) ||
            !rt_parse_int(toks[11], &out_F) || !rt_parse_int(toks[12], &out_f_off) || !rt_parse_int(toks[13], &mode_mean)) {
            strcpy(errcode, "ERR_PARSE"); snprintf(errbuf, errsz, "TBE_FWD expects 11 args"); return -1;
        }
        return rt_recsys_tbe_fwd(st, rt_ext_slot(st, toks[3]), rt_ext_slot(st, toks[4]),
                                 rt_ext_slot(st, toks[5]), rt_ext_slot(st, toks[6]), rt_ext_slot(st, toks[7]),
                                 B, T, D, out_F, out_f_off, mode_mean, errcode, errbuf, errsz) ? 1 : -1;
    }
    if (strcmp(verb, "TBE_BWD_ADAGRAD") == 0) {
        int B = 0, T = 0, D = 0, out_F = 0, out_f_off = 0, mode_mean = 0, ht_cap = 0, max_active = 0;
        float lr = 0.0f, eps = 0.0f;
        if (ntoks != 25 ||
            !rt_parse_int(toks[15], &B) || !rt_parse_int(toks[16], &T) || !rt_parse_int(toks[17], &D) ||
            !rt_parse_int(toks[18], &out_F) || !rt_parse_int(toks[19], &out_f_off) || !rt_parse_int(toks[20], &mode_mean) ||
            !rt_parse_int(toks[21], &ht_cap) || !rt_parse_int(toks[22], &max_active) ||
            !rt_ext_parse_f32(toks[23], &lr) || !rt_ext_parse_f32(toks[24], &eps)) {
            strcpy(errcode, "ERR_PARSE"); snprintf(errbuf, errsz, "TBE_BWD_ADAGRAD expects 22 args"); return -1;
        }
        return rt_recsys_tbe_bwd_adagrad(st,
            rt_ext_slot(st, toks[3]),  rt_ext_slot(st, toks[4]),  rt_ext_slot(st, toks[5]),
            rt_ext_slot(st, toks[6]),  rt_ext_slot(st, toks[7]),  rt_ext_slot(st, toks[8]),
            rt_ext_slot(st, toks[9]),  rt_ext_slot(st, toks[10]), rt_ext_slot(st, toks[11]),
            rt_ext_slot(st, toks[12]), rt_ext_slot(st, toks[13]), rt_ext_slot(st, toks[14]),
            B, T, D, out_F, out_f_off, mode_mean, ht_cap, max_active, lr, eps,
            errcode, errbuf, errsz) ? 1 : -1;
    }
    if (strcmp(verb, "DLRM_INTERACT_FWD") == 0) {
        int B = 0, F = 0, D = 0, P = 0;
        if (ntoks != 11 || !rt_parse_int(toks[7], &B) || !rt_parse_int(toks[8], &F) ||
            !rt_parse_int(toks[9], &D) || !rt_parse_int(toks[10], &P)) {
            strcpy(errcode, "ERR_PARSE"); return -1;
        }
        return rt_recsys_interact_fwd(st, rt_ext_slot(st, toks[3]), rt_ext_slot(st, toks[4]),
                                      rt_ext_slot(st, toks[5]), rt_ext_slot(st, toks[6]),
                                      B, F, D, P, errcode, errbuf, errsz) ? 1 : -1;
    }
    if (strcmp(verb, "DLRM_INTERACT_BWD") == 0) {
        int B = 0, F = 0, D = 0, P = 0;
        if (ntoks != 10 || !rt_parse_int(toks[6], &B) || !rt_parse_int(toks[7], &F) ||
            !rt_parse_int(toks[8], &D) || !rt_parse_int(toks[9], &P)) {
            strcpy(errcode, "ERR_PARSE"); return -1;
        }
        return rt_recsys_interact_bwd(st, rt_ext_slot(st, toks[3]), rt_ext_slot(st, toks[4]),
                                      rt_ext_slot(st, toks[5]), B, F, D, P, errcode, errbuf, errsz) ? 1 : -1;
    }
    if (strcmp(verb, "BIAS_RELU_FWD") == 0) {
        int B = 0, C = 0, do_relu = 1;
        if (ntoks != 9 || !rt_parse_int(toks[6], &B) || !rt_parse_int(toks[7], &C) || !rt_parse_int(toks[8], &do_relu)) {
            strcpy(errcode, "ERR_PARSE"); return -1;
        }
        return rt_recsys_bias_relu_fwd(st, rt_ext_slot(st, toks[3]), rt_ext_slot(st, toks[4]),
                                       rt_ext_slot(st, toks[5]), B, C, do_relu, errcode, errbuf, errsz) ? 1 : -1;
    }
    if (strcmp(verb, "RELU_BIAS_BWD") == 0) {
        int B = 0, C = 0, do_relu = 1;
        if (ntoks != 10 || !rt_parse_int(toks[7], &B) || !rt_parse_int(toks[8], &C) || !rt_parse_int(toks[9], &do_relu)) {
            strcpy(errcode, "ERR_PARSE"); return -1;
        }
        return rt_recsys_relu_bias_bwd(st, rt_ext_slot(st, toks[3]), rt_ext_slot(st, toks[4]),
                                       rt_ext_slot(st, toks[5]), rt_ext_slot(st, toks[6]),
                                       B, C, do_relu, errcode, errbuf, errsz) ? 1 : -1;
    }
    if (strcmp(verb, "BCE_FWD_BWD") == 0) {
        int B = 0; float pw = 1.0f;
        if (ntoks != 9 || !rt_parse_int(toks[7], &B) || !rt_ext_parse_f32(toks[8], &pw)) {
            strcpy(errcode, "ERR_PARSE"); return -1;
        }
        return rt_recsys_bce_fwd_bwd(st, rt_ext_slot(st, toks[3]), rt_ext_slot(st, toks[4]),
                                     rt_ext_slot(st, toks[5]), rt_ext_slot(st, toks[6]),
                                     B, pw, errcode, errbuf, errsz) ? 1 : -1;
    }
    if (strcmp(verb, "HINGE_FWD_BWD") == 0) {
        int B = 0; float inv_p = 1.0f;
        if (ntoks != 10 || !rt_parse_int(toks[8], &B) || !rt_ext_parse_f32(toks[9], &inv_p)) {
            strcpy(errcode, "ERR_PARSE"); return -1;
        }
        return rt_recsys_hinge_fwd_bwd(st, rt_ext_slot(st, toks[3]), rt_ext_slot(st, toks[4]),
                                       rt_ext_slot(st, toks[5]), rt_ext_slot(st, toks[6]),
                                       rt_ext_slot(st, toks[7]), B, inv_p, errcode, errbuf, errsz) ? 1 : -1;
    }
    if (strcmp(verb, "ADAM_ADVANCE") == 0) {
        float b1 = 0.9f, b2 = 0.999f;
        if (ntoks != 6 || !rt_ext_parse_f32(toks[4], &b1) || !rt_ext_parse_f32(toks[5], &b2)) {
            strcpy(errcode, "ERR_PARSE"); return -1;
        }
        return rt_recsys_adam_advance(st, rt_ext_slot(st, toks[3]), b1, b2, errcode, errbuf, errsz) ? 1 : -1;
    }
    if (strcmp(verb, "ADAM_STEP") == 0) {
        float lr = 0.0f, b1 = 0.0f, b2 = 0.0f, eps = 0.0f, wd = 0.0f;
        int coupled = 0;
        if (ntoks != 14 ||
            !rt_ext_parse_f32(toks[8], &lr) || !rt_ext_parse_f32(toks[9], &b1) ||
            !rt_ext_parse_f32(toks[10], &b2) || !rt_ext_parse_f32(toks[11], &eps) ||
            !rt_ext_parse_f32(toks[12], &wd) || !rt_parse_int(toks[13], &coupled)) {
            strcpy(errcode, "ERR_PARSE"); return -1;
        }
        return rt_recsys_adam_step(st, rt_ext_slot(st, toks[3]), rt_ext_slot(st, toks[4]),
                                   rt_ext_slot(st, toks[5]), rt_ext_slot(st, toks[6]),
                                   rt_ext_slot(st, toks[7]), lr, b1, b2, eps, wd, coupled,
                                   errcode, errbuf, errsz) ? 1 : -1;
    }
    if (strcmp(verb, "COPY_2D_TO_3D") == 0 || strcmp(verb, "COPY_3D_TO_2D") == 0) {
        int B = 0, F = 0, D = 0, fidx = 0;
        if (ntoks != 9 || !rt_parse_int(toks[5], &B) || !rt_parse_int(toks[6], &F) ||
            !rt_parse_int(toks[7], &D) || !rt_parse_int(toks[8], &fidx)) {
            strcpy(errcode, "ERR_PARSE"); return -1;
        }
        bool to_3d = (strcmp(verb, "COPY_2D_TO_3D") == 0);
        return rt_recsys_copy_slice(st, to_3d, rt_ext_slot(st, toks[3]), rt_ext_slot(st, toks[4]),
                                    B, F, D, fidx, errcode, errbuf, errsz) ? 1 : -1;
    }
    if (strcmp(verb, "COPY_2D_SLICE") == 0) {
        int B = 0, ss = 0, so = 0, ds = 0, doff = 0, w = 0;
        if (ntoks != 11 || !rt_parse_int(toks[5], &B) || !rt_parse_int(toks[6], &ss) ||
            !rt_parse_int(toks[7], &so) || !rt_parse_int(toks[8], &ds) ||
            !rt_parse_int(toks[9], &doff) || !rt_parse_int(toks[10], &w)) {
            strcpy(errcode, "ERR_PARSE"); return -1;
        }
        RtSlot *src = rt_ext_slot(st, toks[3]);
        RtSlot *dst = rt_ext_slot(st, toks[4]);
        int64_t src_n = (int64_t)B * ss, dst_n = (int64_t)B * ds;
        if (B <= 0 || w <= 0 || so < 0 || doff < 0 || ss < (int64_t)so + w || ds < (int64_t)doff + w ||
            src_n > INT_MAX || dst_n > INT_MAX || !rt_recsys_slot(src, DT_F32, src_n) ||
            !rt_recsys_slot(dst, DT_F32, dst_n) || src == dst) {
            strcpy(errcode, "ERR_INVALID_ARG"); snprintf(errbuf, errsz, "bad COPY_2D_SLICE layout or slots"); return -1;
        }
        if (!rt_cuda_ensure_recsys_mod(st, errcode, errbuf, errsz)) return -1;
        CUdeviceptr p0 = src->dev_ptr, p1 = dst->dev_ptr;
        void *params[8] = { &p0, &p1, &B, &ss, &so, &ds, &doff, &w };
        unsigned int gx = rt_recsys_grid((int64_t)B * w, 256u);
        CUresult r = st->cu.cuLaunchKernel(st->cu.fn_copy_2d_slice, gx, 1u, 1u, 256u, 1u, 1u, 0, st->cu.stream, params, NULL);
        if (r != CUDA_SUCCESS) { strcpy(errcode, "ERR_CUDA"); snprintf(errbuf, errsz, "COPY_2D_SLICE failed: %d", r); return -1; }
        st->cuda_launches++;
        return 1;
    }
    return 0;
}

static int rt_cuda_ext_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                    char *payload, size_t payload_sz,
                                    char *errcode, char *errbuf, size_t errsz) {
    int result = rt_cuda_ext_dispatch(st, verb, toks, ntoks, payload, payload_sz, errcode, errbuf, errsz);
    /* A capture can contain a prefix of a failed multi-node op. Never publish it. */
    if (result < 0 && st->cu.is_capturing && strncmp(verb, "CGRAPH_", 7) != 0) rt_cgraph_mark_failed(st);
    return result;
}

#endif /* ALIEN_ML_RT_CUDA_RECSYS_H */
