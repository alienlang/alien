#ifndef ALIEN_ML_RT_CUDA_RECSYS_H
#define ALIEN_ML_RT_CUDA_RECSYS_H

#include "rt_common.h"

/* -------------------------------------------------------------------------
 * Built-in PTX 7.0 Fused GPU RecSys & Optimizer Kernels (sm_80 / sm_90, 0 spills)
 *
 * All kernels are 100% stream-ordered and CUDA-Graph-capturable:
 *   1. TBE_FWD: Table-Batched EmbeddingBag Forward (T tables x B bags in 1 launch)
 *   2. TBE_BWD_ADAGRAD: sparse active-row dedup, CSR-ordered gradient sums,
 *      and RowWiseAdagrad updates without a [V, D] dense gradient buffer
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
    "  .param .s32 p_out_F, .param .s32 p_out_f_off, .param .s32 p_mode_mean,\n"
    "  .param .u64 p_total_rows, .param .s32 p_nnz_cap\n"
    ") {\n"
    "  .reg .pred %p<6>; .reg .s32 %r<16>; .reg .s64 %rd<18>; .reg .f32 %f<4>;\n"
    "  ld.param.u64 %rd0, [p_tables]; ld.param.u64 %rd1, [p_row_offs];\n"
    "  ld.param.u64 %rd2, [p_indices]; ld.param.u64 %rd3, [p_offsets]; ld.param.u64 %rd4, [p_out];\n"
    "  ld.param.s32 %r0, [p_B]; ld.param.s32 %r1, [p_T]; ld.param.s32 %r2, [p_D];\n"
    "  ld.param.s32 %r3, [p_out_F]; ld.param.s32 %r4, [p_out_f_off]; ld.param.s32 %r5, [p_mode_mean];\n"
    "  ld.param.u64 %rd14, [p_total_rows]; ld.param.s32 %r14, [p_nnz_cap];\n"
    "  mov.u32 %r6, %ctaid.x; mov.u32 %r7, %ctaid.y; mov.u32 %r8, %tid.x;\n"
    "  setp.ge.s32 %p0, %r6, %r0; setp.ge.s32 %p1, %r7, %r1; setp.ge.s32 %p2, %r8, %r2;\n"
    "  or.pred %p0, %p0, %p1; or.pred %p0, %p0, %p2; @%p0 bra L_END;\n"
    "  cvt.u64.u32 %rd5, %r6; mad.wide.u32 %rd5, %r7, %r0, %rd5; shl.b64 %rd6, %rd5, 2; add.u64 %rd7, %rd3, %rd6;\n"
    "  ld.global.s32 %r10, [%rd7]; ld.global.s32 %r11, [%rd7 + 4];\n"
    "  max.s32 %r10, %r10, 0; min.s32 %r11, %r11, %r14;\n"
    "  cvt.s64.s32 %rd8, %r7; shl.b64 %rd9, %rd8, 3; add.u64 %rd10, %rd1, %rd9;\n"
    "  ld.global.s64 %rd11, [%rd10];\n"
    "  mov.u64 %rd15, %rd14; add.s32 %r15, %r7, 1; setp.lt.s32 %p4, %r15, %r1;\n"
    "  @%p4 ld.global.s64 %rd15, [%rd10 + 8];\n"
    "  setp.le.u64 %p4, %rd15, %rd14; setp.le.and.u64 %p4, %rd11, %rd15, %p4;\n"
    "  sub.u64 %rd15, %rd15, %rd11; @!%p4 mov.u64 %rd15, 0;\n"
    "  cvt.s64.s32 %rd12, %r2; cvt.s64.s32 %rd13, %r8;\n"
    "  mov.f32 %f0, 0.0; mov.s32 %r12, %r10;\n"
    "L_LOOP:\n"
    "  setp.ge.s32 %p1, %r12, %r11; @%p1 bra L_DONE;\n"
    "  cvt.s64.s32 %rd5, %r12; shl.b64 %rd6, %rd5, 2; add.u64 %rd7, %rd2, %rd6;\n"
    "  ld.global.s32 %r13, [%rd7]; cvt.s64.s32 %rd5, %r13; setp.lt.u64 %p4, %rd5, %rd15;\n"
    "  add.s64 %rd5, %rd5, %rd11; setp.lt.u64 %p5, %rd5, %rd14; and.pred %p4, %p4, %p5; @!%p4 bra L_SKIP;\n"
    "  mad.lo.s64 %rd5, %rd5, %rd12, %rd13; shl.b64 %rd6, %rd5, 2; add.u64 %rd7, %rd0, %rd6;\n"
    "  ld.global.f32 %f1, [%rd7]; add.f32 %f0, %f0, %f1;\n"
    "L_SKIP:\n"
    "  add.s32 %r12, %r12, 1; bra L_LOOP;\n"
    "L_DONE:\n"
    "  setp.ne.s32 %p2, %r5, 0; @!%p2 bra L_STORE;\n"
    "  sub.s32 %r12, %r11, %r10; setp.le.s32 %p3, %r12, 0; @%p3 bra L_STORE;\n"
    "  cvt.rn.f32.s32 %f2, %r12; div.rn.f32 %f0, %f0, %f2;\n"
    "L_STORE:\n"
    "  add.s32 %r12, %r7, %r4; cvt.s64.s32 %rd5, %r12; mul.wide.s32 %rd16, %r6, %r3; add.s64 %rd5, %rd5, %rd16;\n"
    "  mad.lo.s64 %rd5, %rd5, %rd12, %rd13;\n"
    "  shl.b64 %rd6, %rd5, 2; add.u64 %rd7, %rd4, %rd6; st.global.f32 [%rd7], %f0;\n"
    "L_END: ret;\n"
    "}\n"
    /* 2a. Clear active-row hash table */
    ".visible .entry alien_tbe_ht_clear(\n"
    "  .param .u64 p_ht_keys, .param .u64 p_ht_slots, .param .u64 p_active_cnt, .param .s32 p_cap\n"
    ") {\n"
    "  .reg .pred %p<2>; .reg .s32 %r0; .reg .u64 %rd<8>;\n"
    "  ld.param.u64 %rd0, [p_ht_keys]; ld.param.u64 %rd1, [p_ht_slots];\n"
    "  ld.param.u64 %rd2, [p_active_cnt]; ld.param.s32 %r0, [p_cap];\n"
    "  cvt.u64.u32 %rd6, %r0;\n"
    "  .reg .u32 %gx, %bx, %tx, %nx; .reg .u64 %tx64;\n"
    "  mov.u32 %gx, %ctaid.x; mov.u32 %bx, %ntid.x; mov.u32 %tx, %tid.x;\n"
    "  mov.u32 %nx, %nctaid.x; cvt.u64.u32 %tx64, %tx;\n"
    "  mad.wide.u32 %rd3, %gx, %bx, %tx64; mul.wide.u32 %rd7, %nx, %bx;\n"
    "L_GRID: setp.ge.u64 %p0, %rd3, %rd6; @%p0 bra L_END;\n"
    "  setp.eq.u64 %p1, %rd3, 0; @%p1 st.global.s32 [%rd2], 0;\n"
    "  shl.b64 %rd4, %rd3, 2;\n"
    "  add.u64 %rd5, %rd0, %rd4; st.global.s32 [%rd5], -1;\n"
    "  add.u64 %rd5, %rd1, %rd4; st.global.s32 [%rd5], -1;\n"
    "L_GRID_NEXT: add.u64 %rd3, %rd3, %rd7; bra L_GRID;\n"
    "L_END: ret;\n"
    "}\n"
    /* 2b-1. Deadlock-free Pass 1: CAS-insert unique global rows into hash table (zero spin-wait!) */
    ".visible .entry alien_tbe_dedup_insert(\n"
    "  .param .u64 p_row_offs, .param .u64 p_indices, .param .u64 p_offsets,\n"
    "  .param .u64 p_ht_keys, .param .u64 p_ht_slots, .param .u64 p_active_rows,\n"
    "  .param .u64 p_active_cnt, .param .s32 p_B, .param .s32 p_T, .param .s32 p_mask,\n"
    "  .param .u64 p_total_rows, .param .s32 p_nnz_cap, .param .s32 p_max_active\n"
    ") {\n"
    "  .reg .pred %p<6>; .reg .s32 %r<24>; .reg .u32 %u<4>; .reg .s64 %rd<22>;\n"
    "  ld.param.u64 %rd0, [p_row_offs]; ld.param.u64 %rd1, [p_indices]; ld.param.u64 %rd2, [p_offsets];\n"
    "  ld.param.u64 %rd3, [p_ht_keys]; ld.param.u64 %rd4, [p_ht_slots];\n"
    "  ld.param.u64 %rd5, [p_active_rows]; ld.param.u64 %rd6, [p_active_cnt];\n"
    "  ld.param.s32 %r0, [p_B]; ld.param.s32 %r1, [p_T]; ld.param.s32 %r2, [p_mask];\n"
    "  ld.param.u64 %rd15, [p_total_rows]; ld.param.s32 %r18, [p_nnz_cap];\n"
    "  ld.param.s32 %r21, [p_max_active]; add.s32 %r22, %r2, 1;\n"
    "  mul.wide.u32 %rd20, %r0, %r1; cvt.u64.u32 %rd21, %r0;\n"
    "  .reg .u32 %gx, %bx, %tx, %nx; .reg .u64 %tx64;\n"
    "  mov.u32 %gx, %ctaid.x; mov.u32 %bx, %ntid.x; mov.u32 %tx, %tid.x;\n"
    "  mov.u32 %nx, %nctaid.x; cvt.u64.u32 %tx64, %tx;\n"
    "  mad.wide.u32 %rd18, %gx, %bx, %tx64; mul.wide.u32 %rd19, %nx, %bx;\n"
    "L_GRID: setp.ge.u64 %p0, %rd18, %rd20; @%p0 bra L_END;\n"
    "  div.u64 %rd8, %rd18, %rd21; cvt.u32.u64 %r8, %rd8; shl.b64 %rd9, %rd8, 3; add.u64 %rd10, %rd0, %rd9;\n"
    "  ld.global.s64 %rd11, [%rd10];\n"
    "  mov.u64 %rd16, %rd15; add.s32 %r19, %r8, 1; setp.lt.s32 %p4, %r19, %r1;\n"
    "  @%p4 ld.global.s64 %rd16, [%rd10 + 8];\n"
    "  setp.le.u64 %p4, %rd16, %rd15; setp.le.and.u64 %p4, %rd11, %rd16, %p4;\n"
    "  sub.u64 %rd16, %rd16, %rd11; @!%p4 mov.u64 %rd16, 0;\n"
    "  shl.b64 %rd9, %rd18, 2; add.u64 %rd10, %rd2, %rd9;\n"
    "  ld.global.s32 %r10, [%rd10]; ld.global.s32 %r11, [%rd10 + 4];\n"
    "  max.s32 %r10, %r10, 0; min.s32 %r11, %r11, %r18;\n"
    "  mov.s32 %r12, %r10;\n"
    "L_K:\n"
    "  setp.ge.s32 %p1, %r12, %r11; @%p1 bra L_GRID_NEXT;\n"
    "  cvt.s64.s32 %rd8, %r12; shl.b64 %rd9, %rd8, 2; add.u64 %rd10, %rd1, %rd9;\n"
    "  ld.global.s32 %r13, [%rd10]; cvt.s64.s32 %rd17, %r13; setp.lt.u64 %p4, %rd17, %rd16;\n"
    "  add.s64 %rd17, %rd17, %rd11; setp.lt.u64 %p5, %rd17, %rd15; and.pred %p4, %p4, %p5; @!%p4 bra L_NEXT;\n"
    "  cvt.s32.s64 %r14, %rd17;\n"
    "  mul.lo.u32 %u0, %r14, 2654435761; shr.u32 %u0, %u0, 3; and.b32 %r15, %u0, %r2; mov.s32 %r20, 0;\n"
    "L_PROBE:\n"
    "  cvt.s64.s32 %rd8, %r15; shl.b64 %rd9, %rd8, 2; add.u64 %rd12, %rd3, %rd9;\n"
    "  atom.global.cas.b32 %r16, [%rd12], -1, %r14;\n"
    "  setp.eq.s32 %p2, %r16, -1; @%p2 bra L_WIN;\n"
    "  setp.eq.s32 %p3, %r16, %r14; @%p3 bra L_NEXT;\n"
    "  add.s32 %r15, %r15, 1; and.b32 %r15, %r15, %r2;\n"
    "  add.s32 %r20, %r20, 1; setp.ge.s32 %p1, %r20, %r22; @%p1 bra L_NEXT; bra L_PROBE;\n"
    "L_WIN:\n"
    "  atom.global.add.s32 %r17, [%rd6], 1; setp.ge.s32 %p1, %r17, %r21; @%p1 bra L_OVF;\n"
    "  cvt.s64.s32 %rd8, %r17; shl.b64 %rd9, %rd8, 2; add.u64 %rd13, %rd5, %rd9;\n"
    "  st.global.s32 [%rd13], %r14;\n"
    "  cvt.s64.s32 %rd8, %r15; shl.b64 %rd9, %rd8, 2; add.u64 %rd14, %rd4, %rd9;\n"
    "  st.global.s32 [%rd14], %r17; bra L_NEXT;\n"
    "L_OVF:\n"
    "  cvt.s64.s32 %rd8, %r15; shl.b64 %rd9, %rd8, 2; add.u64 %rd14, %rd4, %rd9; st.global.s32 [%rd14], -1;\n"
    "L_NEXT:\n"
    "  add.s32 %r12, %r12, 1; bra L_K;\n"
    "L_GRID_NEXT: add.u64 %rd18, %rd18, %rd19; bra L_GRID;\n"
    "L_END: ret;\n"
    "}\n"
    /* 2b-2. Deadlock-free Pass 2: Read slot for each nnz from populated hash table (-1 = invalid index) */
    ".visible .entry alien_tbe_dedup_lookup(\n"
    "  .param .u64 p_row_offs, .param .u64 p_indices, .param .u64 p_offsets,\n"
    "  .param .u64 p_ht_keys, .param .u64 p_ht_slots, .param .u64 p_nnz_slot,\n"
    "  .param .s32 p_B, .param .s32 p_T, .param .s32 p_mask,\n"
    "  .param .u64 p_total_rows, .param .s32 p_nnz_cap\n"
    ") {\n"
    "  .reg .pred %p<6>; .reg .s32 %r<24>; .reg .u32 %u<4>; .reg .s64 %rd<22>;\n"
    "  ld.param.u64 %rd0, [p_row_offs]; ld.param.u64 %rd1, [p_indices]; ld.param.u64 %rd2, [p_offsets];\n"
    "  ld.param.u64 %rd3, [p_ht_keys]; ld.param.u64 %rd4, [p_ht_slots]; ld.param.u64 %rd5, [p_nnz_slot];\n"
    "  ld.param.s32 %r0, [p_B]; ld.param.s32 %r1, [p_T]; ld.param.s32 %r2, [p_mask];\n"
    "  ld.param.u64 %rd15, [p_total_rows]; ld.param.s32 %r18, [p_nnz_cap]; add.s32 %r22, %r2, 1;\n"
    "  mul.wide.u32 %rd20, %r0, %r1; cvt.u64.u32 %rd21, %r0;\n"
    "  .reg .u32 %gx, %bx, %tx, %nx; .reg .u64 %tx64;\n"
    "  mov.u32 %gx, %ctaid.x; mov.u32 %bx, %ntid.x; mov.u32 %tx, %tid.x;\n"
    "  mov.u32 %nx, %nctaid.x; cvt.u64.u32 %tx64, %tx;\n"
    "  mad.wide.u32 %rd18, %gx, %bx, %tx64; mul.wide.u32 %rd19, %nx, %bx;\n"
    "L_GRID: setp.ge.u64 %p0, %rd18, %rd20; @%p0 bra L_END;\n"
    "  div.u64 %rd8, %rd18, %rd21; cvt.u32.u64 %r8, %rd8; shl.b64 %rd9, %rd8, 3; add.u64 %rd10, %rd0, %rd9;\n"
    "  ld.global.s64 %rd11, [%rd10];\n"
    "  mov.u64 %rd16, %rd15; add.s32 %r19, %r8, 1; setp.lt.s32 %p4, %r19, %r1;\n"
    "  @%p4 ld.global.s64 %rd16, [%rd10 + 8];\n"
    "  setp.le.u64 %p4, %rd16, %rd15; setp.le.and.u64 %p4, %rd11, %rd16, %p4;\n"
    "  sub.u64 %rd16, %rd16, %rd11; @!%p4 mov.u64 %rd16, 0;\n"
    "  shl.b64 %rd9, %rd18, 2; add.u64 %rd10, %rd2, %rd9;\n"
    "  ld.global.s32 %r10, [%rd10]; ld.global.s32 %r11, [%rd10 + 4];\n"
    "  max.s32 %r10, %r10, 0; min.s32 %r11, %r11, %r18;\n"
    "  mov.s32 %r12, %r10;\n"
    "L_K:\n"
    "  setp.ge.s32 %p1, %r12, %r11; @%p1 bra L_GRID_NEXT;\n"
    "  cvt.s64.s32 %rd8, %r12; shl.b64 %rd9, %rd8, 2; add.u64 %rd10, %rd1, %rd9; add.u64 %rd14, %rd5, %rd9;\n"
    "  ld.global.s32 %r13, [%rd10]; cvt.s64.s32 %rd17, %r13; setp.lt.u64 %p4, %rd17, %rd16;\n"
    "  add.s64 %rd17, %rd17, %rd11; setp.lt.u64 %p5, %rd17, %rd15; and.pred %p4, %p4, %p5; @%p4 bra L_VALID;\n"
    "  st.global.s32 [%rd14], -1; bra L_NEXT;\n"
    "L_VALID:\n"
    "  cvt.s32.s64 %r14, %rd17;\n"
    "  mul.lo.u32 %u0, %r14, 2654435761; shr.u32 %u0, %u0, 3; and.b32 %r15, %u0, %r2; mov.s32 %r20, 0;\n"
    "L_PROBE:\n"
    "  cvt.s64.s32 %rd8, %r15; shl.b64 %rd9, %rd8, 2; add.u64 %rd12, %rd3, %rd9;\n"
    "  ld.global.s32 %r16, [%rd12];\n"
    "  setp.eq.s32 %p2, %r16, %r14; @%p2 bra L_HIT; setp.eq.s32 %p3, %r16, -1; @%p3 bra L_MISS;\n"
    "  add.s32 %r15, %r15, 1; and.b32 %r15, %r15, %r2;\n"
    "  add.s32 %r20, %r20, 1; setp.ge.s32 %p3, %r20, %r22; @%p3 bra L_MISS; bra L_PROBE;\n"
    "L_HIT:\n"
    "  add.u64 %rd13, %rd4, %rd9; ld.global.s32 %r17, [%rd13];\n"
    "  st.global.s32 [%rd14], %r17; bra L_NEXT;\n"
    "L_MISS:\n"
    "  st.global.s32 [%rd14], -1;\n"
    "L_NEXT:\n"
    "  add.s32 %r12, %r12, 1; bra L_K;\n"
    "L_GRID_NEXT: add.u64 %rd18, %rd18, %rd19; bra L_GRID;\n"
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
    "  .param .s32 p_out_F, .param .s32 p_out_f_off, .param .s32 p_mode_mean, .param .s32 p_nnz_cap\n"
    ") {\n"
    "  .reg .pred %p<5>; .reg .s32 %r<16>; .reg .s64 %rd<14>; .reg .f32 %f<4>;\n"
    "  ld.param.u64 %rd0, [p_dout]; ld.param.u64 %rd1, [p_offsets];\n"
    "  ld.param.u64 %rd2, [p_nnz_slot]; ld.param.u64 %rd3, [p_active_grads];\n"
    "  ld.param.s32 %r0, [p_B]; ld.param.s32 %r1, [p_T]; ld.param.s32 %r2, [p_D];\n"
    "  ld.param.s32 %r3, [p_out_F]; ld.param.s32 %r4, [p_out_f_off]; ld.param.s32 %r5, [p_mode_mean];\n"
    "  ld.param.s32 %r15, [p_nnz_cap];\n"
    "  mov.u32 %r6, %ctaid.x; mov.u32 %r7, %ctaid.y; mov.u32 %r8, %tid.x;\n"
    "  setp.ge.s32 %p0, %r6, %r0; setp.ge.s32 %p1, %r7, %r1; setp.ge.s32 %p2, %r8, %r2;\n"
    "  or.pred %p0, %p0, %p1; or.pred %p0, %p0, %p2; @%p0 bra L_END;\n"
    "  cvt.u64.u32 %rd4, %r6; mad.wide.u32 %rd4, %r7, %r0, %rd4; shl.b64 %rd5, %rd4, 2; add.u64 %rd6, %rd1, %rd5;\n"
    "  ld.global.s32 %r10, [%rd6]; ld.global.s32 %r11, [%rd6 + 4];\n"
    "  max.s32 %r10, %r10, 0; min.s32 %r11, %r11, %r15;\n"
    "  setp.ge.s32 %p1, %r10, %r11; @%p1 bra L_END;\n"
    "  add.s32 %r12, %r7, %r4; cvt.s64.s32 %rd4, %r12; mul.wide.s32 %rd12, %r6, %r3; add.s64 %rd4, %rd4, %rd12;\n"
    "  cvt.s64.s32 %rd5, %r2; cvt.s64.s32 %rd6, %r8;\n"
    "  mad.lo.s64 %rd4, %rd4, %rd5, %rd6; shl.b64 %rd7, %rd4, 2; add.u64 %rd8, %rd0, %rd7;\n"
    "  ld.global.f32 %f0, [%rd8];\n"
    "  setp.ne.s32 %p2, %r5, 0; @!%p2 bra L_LOOP_INIT;\n"
    "  sub.s32 %r13, %r11, %r10; cvt.rn.f32.s32 %f1, %r13; div.rn.f32 %f0, %f0, %f1;\n"
    "L_LOOP_INIT: mov.s32 %r12, %r10;\n"
    "L_LOOP:\n"
    "  setp.ge.s32 %p3, %r12, %r11; @%p3 bra L_END;\n"
    "  cvt.s64.s32 %rd4, %r12; shl.b64 %rd7, %rd4, 2; add.u64 %rd8, %rd2, %rd7;\n"
    "  ld.global.s32 %r14, [%rd8]; setp.lt.s32 %p4, %r14, 0; @%p4 bra L_SKIP;\n"
    "  cvt.s64.s32 %rd9, %r14;\n"
    "  mad.lo.s64 %rd9, %rd9, %rd5, %rd6; shl.b64 %rd10, %rd9, 2; add.u64 %rd11, %rd3, %rd10;\n"
    "  red.global.add.f32 [%rd11], %f0;\n"
    "L_SKIP:\n"
    "  add.s32 %r12, %r12, 1; bra L_LOOP;\n"
    "L_END: ret;\n"
    "}\n"
    /* 2f. ALIEN_ML_DETERMINISTIC TBE backward (S16): the passes below replace 2b-2d when the
     * session runs in deterministic mode. Pass 1 inserts rows without assigning slots, pass 2
     * links each occurrence into its row list (ht_slots holds list heads), and the accumulate
     * pass sums every row in fixed CSR order, so CUDA Graph replays are bitwise identical. */
    ".visible .entry alien_tbe_dedup_insert_det(\n"
    "  .param .u64 p_row_offs, .param .u64 p_indices, .param .u64 p_offsets,\n"
    "  .param .u64 p_ht_keys, .param .u64 p_ht_slots, .param .u64 p_active_rows,\n"
    "  .param .u64 p_active_cnt, .param .s32 p_B, .param .s32 p_T, .param .s32 p_mask,\n"
    "  .param .u64 p_total_rows, .param .s32 p_nnz_cap, .param .s32 p_max_active\n"
    ") {\n"
    "  .reg .pred %p<6>; .reg .s32 %r<24>; .reg .u32 %u<4>; .reg .s64 %rd<22>;\n"
    "  ld.param.u64 %rd0, [p_row_offs]; ld.param.u64 %rd1, [p_indices]; ld.param.u64 %rd2, [p_offsets];\n"
    "  ld.param.u64 %rd3, [p_ht_keys]; ld.param.u64 %rd4, [p_ht_slots];\n"
    "  ld.param.u64 %rd5, [p_active_rows]; ld.param.u64 %rd6, [p_active_cnt];\n"
    "  ld.param.s32 %r0, [p_B]; ld.param.s32 %r1, [p_T]; ld.param.s32 %r2, [p_mask];\n"
    "  ld.param.u64 %rd15, [p_total_rows]; ld.param.s32 %r18, [p_nnz_cap];\n"
    "  ld.param.s32 %r21, [p_max_active]; add.s32 %r22, %r2, 1;\n"
    "  mul.wide.u32 %rd20, %r0, %r1; cvt.u64.u32 %rd21, %r0;\n"
    "  .reg .u32 %gx, %bx, %tx, %nx; .reg .u64 %tx64;\n"
    "  mov.u32 %gx, %ctaid.x; mov.u32 %bx, %ntid.x; mov.u32 %tx, %tid.x;\n"
    "  mov.u32 %nx, %nctaid.x; cvt.u64.u32 %tx64, %tx;\n"
    "  mad.wide.u32 %rd18, %gx, %bx, %tx64; mul.wide.u32 %rd19, %nx, %bx;\n"
    "L_GRID: setp.ge.u64 %p0, %rd18, %rd20; @%p0 bra L_END;\n"
    "  div.u64 %rd8, %rd18, %rd21; cvt.u32.u64 %r8, %rd8; shl.b64 %rd9, %rd8, 3; add.u64 %rd10, %rd0, %rd9;\n"
    "  ld.global.s64 %rd11, [%rd10];\n"
    "  mov.u64 %rd16, %rd15; add.s32 %r19, %r8, 1; setp.lt.s32 %p4, %r19, %r1;\n"
    "  @%p4 ld.global.s64 %rd16, [%rd10 + 8];\n"
    "  setp.le.u64 %p4, %rd16, %rd15; setp.le.and.u64 %p4, %rd11, %rd16, %p4;\n"
    "  sub.u64 %rd16, %rd16, %rd11; @!%p4 mov.u64 %rd16, 0;\n"
    "  shl.b64 %rd9, %rd18, 2; add.u64 %rd10, %rd2, %rd9;\n"
    "  ld.global.s32 %r10, [%rd10]; ld.global.s32 %r11, [%rd10 + 4];\n"
    "  max.s32 %r10, %r10, 0; min.s32 %r11, %r11, %r18;\n"
    "  mov.s32 %r12, %r10;\n"
    "L_K:\n"
    "  setp.ge.s32 %p1, %r12, %r11; @%p1 bra L_GRID_NEXT;\n"
    "  cvt.s64.s32 %rd8, %r12; shl.b64 %rd9, %rd8, 2; add.u64 %rd10, %rd1, %rd9;\n"
    "  ld.global.s32 %r13, [%rd10]; cvt.s64.s32 %rd17, %r13; setp.lt.u64 %p4, %rd17, %rd16;\n"
    "  add.s64 %rd17, %rd17, %rd11; setp.lt.u64 %p5, %rd17, %rd15; and.pred %p4, %p4, %p5; @!%p4 bra L_NEXT;\n"
    "  cvt.s32.s64 %r14, %rd17;\n"
    "  mul.lo.u32 %u0, %r14, 2654435761; shr.u32 %u0, %u0, 3; and.b32 %r15, %u0, %r2; mov.s32 %r20, 0;\n"
    "L_PROBE:\n"
    "  cvt.s64.s32 %rd8, %r15; shl.b64 %rd9, %rd8, 2; add.u64 %rd12, %rd3, %rd9;\n"
    "  atom.global.cas.b32 %r16, [%rd12], -1, %r14;\n"
    "  setp.eq.s32 %p2, %r16, -1; @%p2 bra L_WIN;\n"
    "  setp.eq.s32 %p3, %r16, %r14; @%p3 bra L_NEXT;\n"
    "  add.s32 %r15, %r15, 1; and.b32 %r15, %r15, %r2;\n"
    "  add.s32 %r20, %r20, 1; setp.ge.s32 %p1, %r20, %r22; @%p1 bra L_NEXT; bra L_PROBE;\n"
    "L_WIN:\n"
    "  atom.global.add.s32 %r17, [%rd6], 1; setp.ge.s32 %p1, %r17, %r21; @%p1 bra L_NEXT;\n"
    "  cvt.s64.s32 %rd8, %r17; shl.b64 %rd9, %rd8, 2; add.u64 %rd13, %rd5, %rd9;\n"
    "  st.global.s32 [%rd13], %r14;\n"
    "L_NEXT:\n"
    "  add.s32 %r12, %r12, 1; bra L_K;\n"
    "L_GRID_NEXT: add.u64 %rd18, %rd18, %rd19; bra L_GRID;\n"
    "L_END: ret;\n"
    "}\n"
    ".visible .entry alien_tbe_dedup_link_det(\n"
    "  .param .u64 p_row_offs, .param .u64 p_indices, .param .u64 p_offsets,\n"
    "  .param .u64 p_ht_keys, .param .u64 p_ht_slots, .param .u64 p_nnz_slot,\n"
    "  .param .s32 p_B, .param .s32 p_T, .param .s32 p_mask,\n"
    "  .param .u64 p_total_rows, .param .s32 p_nnz_cap\n"
    ") {\n"
    "  .reg .pred %p<6>; .reg .s32 %r<24>; .reg .u32 %u<4>; .reg .s64 %rd<22>;\n"
    "  ld.param.u64 %rd0, [p_row_offs]; ld.param.u64 %rd1, [p_indices]; ld.param.u64 %rd2, [p_offsets];\n"
    "  ld.param.u64 %rd3, [p_ht_keys]; ld.param.u64 %rd4, [p_ht_slots]; ld.param.u64 %rd5, [p_nnz_slot];\n"
    "  ld.param.s32 %r0, [p_B]; ld.param.s32 %r1, [p_T]; ld.param.s32 %r2, [p_mask];\n"
    "  ld.param.u64 %rd15, [p_total_rows]; ld.param.s32 %r18, [p_nnz_cap]; add.s32 %r22, %r2, 1;\n"
    "  mul.wide.u32 %rd20, %r0, %r1; cvt.u64.u32 %rd21, %r0;\n"
    "  .reg .u32 %gx, %bx, %tx, %nx; .reg .u64 %tx64;\n"
    "  mov.u32 %gx, %ctaid.x; mov.u32 %bx, %ntid.x; mov.u32 %tx, %tid.x;\n"
    "  mov.u32 %nx, %nctaid.x; cvt.u64.u32 %tx64, %tx;\n"
    "  mad.wide.u32 %rd18, %gx, %bx, %tx64; mul.wide.u32 %rd19, %nx, %bx;\n"
    "L_GRID: setp.ge.u64 %p0, %rd18, %rd20; @%p0 bra L_END;\n"
    "  div.u64 %rd8, %rd18, %rd21; cvt.u32.u64 %r8, %rd8; shl.b64 %rd9, %rd8, 3; add.u64 %rd10, %rd0, %rd9;\n"
    "  ld.global.s64 %rd11, [%rd10];\n"
    "  mov.u64 %rd16, %rd15; add.s32 %r19, %r8, 1; setp.lt.s32 %p4, %r19, %r1;\n"
    "  @%p4 ld.global.s64 %rd16, [%rd10 + 8];\n"
    "  setp.le.u64 %p4, %rd16, %rd15; setp.le.and.u64 %p4, %rd11, %rd16, %p4;\n"
    "  sub.u64 %rd16, %rd16, %rd11; @!%p4 mov.u64 %rd16, 0;\n"
    "  shl.b64 %rd9, %rd18, 2; add.u64 %rd10, %rd2, %rd9;\n"
    "  ld.global.s32 %r10, [%rd10]; ld.global.s32 %r11, [%rd10 + 4];\n"
    "  max.s32 %r10, %r10, 0; min.s32 %r11, %r11, %r18;\n"
    "  mov.s32 %r12, %r10;\n"
    "L_K:\n"
    "  setp.ge.s32 %p1, %r12, %r11; @%p1 bra L_GRID_NEXT;\n"
    "  cvt.s64.s32 %rd8, %r12; shl.b64 %rd9, %rd8, 2; add.u64 %rd10, %rd1, %rd9; add.u64 %rd14, %rd5, %rd9;\n"
    "  ld.global.s32 %r13, [%rd10]; cvt.s64.s32 %rd17, %r13; setp.lt.u64 %p4, %rd17, %rd16;\n"
    "  add.s64 %rd17, %rd17, %rd11; setp.lt.u64 %p5, %rd17, %rd15; and.pred %p4, %p4, %p5; @%p4 bra L_VALID;\n"
    "  st.global.s32 [%rd14], -1; bra L_NEXT;\n"
    "L_VALID:\n"
    "  cvt.s32.s64 %r14, %rd17;\n"
    "  mul.lo.u32 %u0, %r14, 2654435761; shr.u32 %u0, %u0, 3; and.b32 %r15, %u0, %r2; mov.s32 %r20, 0;\n"
    "L_PROBE:\n"
    "  cvt.s64.s32 %rd8, %r15; shl.b64 %rd9, %rd8, 2; add.u64 %rd12, %rd3, %rd9;\n"
    "  ld.global.s32 %r16, [%rd12];\n"
    "  setp.eq.s32 %p2, %r16, %r14; @%p2 bra L_HIT; setp.eq.s32 %p3, %r16, -1; @%p3 bra L_NEXT;\n"
    "  add.s32 %r15, %r15, 1; and.b32 %r15, %r15, %r2;\n"
    "  add.s32 %r20, %r20, 1; setp.ge.s32 %p3, %r20, %r22; @%p3 bra L_NEXT; bra L_PROBE;\n"
    "L_HIT:\n"
    "  // Claim occurrence k exactly once (links[] is pre-set to -2 by the host): malformed,\n"
    "  // overlapping bag ranges can cover k twice, and a second push would close a list cycle.\n"
    "  atom.global.cas.b32 %r19, [%rd14], -2, -3; setp.ne.s32 %p3, %r19, -2; @%p3 bra L_NEXT;\n"
    "  add.u64 %rd13, %rd4, %rd9; atom.global.exch.b32 %r17, [%rd13], %r12;\n"
    "  st.global.s32 [%rd14], %r17;\n"
    "L_NEXT:\n"
    "  add.s32 %r12, %r12, 1; bra L_K;\n"
    "L_GRID_NEXT: add.u64 %rd18, %rd18, %rd19; bra L_GRID;\n"
    "L_END: ret;\n"
    "}\n"
    /* 2f-3. Sort each active row's linked occurrences by CSR position before
     * summing. Integer list construction may race in either order; every
     * floating-point sum then visits the same gradients in CSR order.
     * Sort medium lists in a bounded shared tile. Singletons skip sorting
     * and larger lists use in-place linked merge sort without extra storage.
     */
    ".visible .entry alien_tbe_bwd_accum_det(\n"
    "  .param .u64 p_dout, .param .u64 p_offsets, .param .u64 p_links, .param .u64 p_active_grads,\n"
    "  .param .u64 p_ht_keys, .param .u64 p_ht_heads, .param .u64 p_active_rows, .param .u64 p_active_cnt,\n"
    "  .param .s32 p_B, .param .s32 p_T, .param .s32 p_D, .param .s32 p_out_F,\n"
    "  .param .s32 p_out_f_off, .param .s32 p_mode_mean, .param .s32 p_mask, .param .s32 p_nnz_cap\n"
    ") {\n"
    "  .shared .align 4 .s32 s_head, s_count, s_sorted[512];\n"
    "  .reg .pred %p<5>; .reg .s32 %r<36>; .reg .u32 %u0; .reg .s64 %rd<15>; .reg .f32 %f<3>;\n"
    "  ld.param.u64 %rd0, [p_dout]; ld.param.u64 %rd1, [p_offsets];\n"
    "  ld.param.u64 %rd2, [p_links]; ld.param.u64 %rd3, [p_active_grads];\n"
    "  ld.param.u64 %rd4, [p_ht_keys]; ld.param.u64 %rd5, [p_ht_heads];\n"
    "  ld.param.u64 %rd6, [p_active_rows]; ld.param.u64 %rd7, [p_active_cnt];\n"
    "  ld.param.s32 %r0, [p_B]; ld.param.s32 %r1, [p_T]; ld.param.s32 %r2, [p_D];\n"
    "  ld.param.s32 %r3, [p_out_F]; ld.param.s32 %r4, [p_out_f_off];\n"
    "  ld.param.s32 %r5, [p_mode_mean]; ld.param.s32 %r6, [p_mask];\n"
    "  mov.u32 %r7, %ctaid.x; mov.u32 %r8, %tid.x;\n"
    "  ld.global.s32 %r9, [%rd7]; setp.ge.s32 %p0, %r7, %r9; @%p0 bra L_END;\n"
    "\n"
    "  // Lane 0 owns this list. Find its hash entry by the full global row id.\n"
    "  setp.ne.s32 %p0, %r8, 0; @%p0 bra L_WAIT;\n"
    "  st.shared.s32 [s_count], 0;\n"
    "  mul.wide.s32 %rd8, %r7, 4; add.u64 %rd9, %rd6, %rd8;\n"
    "  ld.global.s32 %r9, [%rd9];\n"
    "  mul.lo.u32 %u0, %r9, 2654435761; shr.u32 %u0, %u0, 3; and.b32 %r10, %u0, %r6;\n"
    "L_PROBE:\n"
    "  mul.wide.s32 %rd8, %r10, 4; add.u64 %rd9, %rd4, %rd8;\n"
    "  ld.global.s32 %r11, [%rd9]; setp.eq.s32 %p0, %r11, %r9; @%p0 bra L_FOUND;\n"
    "  add.s32 %r10, %r10, 1; and.b32 %r10, %r10, %r6; bra L_PROBE;\n"
    "L_FOUND:\n"
    "  add.u64 %rd9, %rd5, %rd8; ld.global.s32 %r10, [%rd9];\n"
    "  setp.lt.s32 %p0, %r10, 0; @%p0 bra L_SORTED;\n"
    "  mul.wide.s32 %rd8, %r10, 4; add.u64 %rd9, %rd2, %rd8;\n"
    "  ld.global.s32 %r11, [%rd9]; setp.lt.s32 %p0, %r11, 0; @%p0 bra L_SORTED;\n"
    "\n"
    "  // Stage at most 512 links once, avoiding repeated dependent global loads\n"
    "  // for common, moderately contended rows.\n"
    "  mov.s32 %r26, 0; mov.s32 %r27, %r10;\n"
    "L_STAGE:\n"
    "  mul.wide.s32 %rd8, %r26, 4; mov.u64 %rd9, s_sorted; add.u64 %rd9, %rd9, %rd8;\n"
    "  st.shared.s32 [%rd9], %r27; add.s32 %r26, %r26, 1;\n"
    "  mul.wide.s32 %rd8, %r27, 4; add.u64 %rd9, %rd2, %rd8; ld.global.s32 %r27, [%rd9];\n"
    "  setp.lt.s32 %p0, %r27, 0; @%p0 bra L_TILE_READY;\n"
    "  setp.lt.s32 %p0, %r26, 512; @%p0 bra L_STAGE;\n"
    "  bra L_LINKED;\n"
    "L_TILE_READY:\n"
    "  st.shared.s32 [s_count], %r26; bra L_WAIT;\n"
    "L_LINKED:\n"
    "  // Merge adjacent sorted runs of width r11, doubling it each pass.\n"
    "  mov.s32 %r11, 1;\n"
    "L_PASS:\n"
    "  mov.s32 %r12, %r10; mov.s32 %r10, -1;\n"
    "  mov.s32 %r13, -1; mov.s32 %r14, 0;\n"
    "L_RUN:\n"
    "  add.s32 %r14, %r14, 1;\n"
    "  mov.s32 %r15, %r12; mov.s32 %r16, 0; mov.s32 %r17, %r11;\n"
    "L_RIGHT:\n"
    "  setp.ge.s32 %p0, %r16, %r11; setp.lt.s32 %p1, %r15, 0;\n"
    "  or.pred %p0, %p0, %p1; @%p0 bra L_MERGE;\n"
    "  mul.wide.s32 %rd8, %r15, 4; add.u64 %rd9, %rd2, %rd8;\n"
    "  ld.global.s32 %r15, [%rd9]; add.s32 %r16, %r16, 1; bra L_RIGHT;\n"
    "L_MERGE:\n"
    "  setp.eq.s32 %p0, %r16, 0; setp.eq.s32 %p1, %r17, 0; setp.lt.s32 %p2, %r15, 0;\n"
    "  or.pred %p1, %p1, %p2; and.pred %p2, %p0, %p1; @%p2 bra L_RUN_END;\n"
    "  @%p0 bra L_TAKE_RIGHT;\n"
    "  setp.lt.s32 %p2, %r12, %r15; or.pred %p1, %p1, %p2; @%p1 bra L_TAKE_LEFT;\n"
    "L_TAKE_RIGHT:\n"
    "  mov.s32 %r18, %r15; mul.wide.s32 %rd8, %r15, 4; add.u64 %rd9, %rd2, %rd8;\n"
    "  ld.global.s32 %r15, [%rd9]; sub.s32 %r17, %r17, 1; bra L_APPEND;\n"
    "L_TAKE_LEFT:\n"
    "  mov.s32 %r18, %r12; mul.wide.s32 %rd8, %r12, 4; add.u64 %rd9, %rd2, %rd8;\n"
    "  ld.global.s32 %r12, [%rd9]; sub.s32 %r16, %r16, 1;\n"
    "L_APPEND:\n"
    "  setp.lt.s32 %p0, %r13, 0; @%p0 mov.s32 %r10, %r18; @%p0 bra L_TAIL;\n"
    "  mul.wide.s32 %rd8, %r13, 4; add.u64 %rd9, %rd2, %rd8; st.global.s32 [%rd9], %r18;\n"
    "L_TAIL:\n"
    "  mov.s32 %r13, %r18; bra L_MERGE;\n"
    "L_RUN_END:\n"
    "  mov.s32 %r12, %r15; setp.ge.s32 %p0, %r12, 0; @%p0 bra L_RUN;\n"
    "  mul.wide.s32 %rd8, %r13, 4; add.u64 %rd9, %rd2, %rd8; st.global.s32 [%rd9], -1;\n"
    "  shl.b32 %r11, %r11, 1; setp.gt.s32 %p0, %r14, 1; @%p0 bra L_PASS;\n"
    "L_SORTED:\n"
    "  st.shared.s32 [s_head], %r10;\n"
    "\n"
    "L_WAIT:\n"
    "  bar.sync 0; ld.shared.s32 %r26, [s_count];\n"
    "  setp.eq.s32 %p0, %r26, 0; @%p0 bra L_LINKED_HEAD;\n"
    "\n"
    "  // Bitonic sort of the shared tile with INT_MAX padding.\n"
    "  mov.u32 %r27, %ntid.x; mov.s32 %r28, 1;\n"
    "  sub.s32 %r29, %r26, 1; clz.b32 %r29, %r29; sub.s32 %r29, 32, %r29;\n"
    "  shl.b32 %r28, %r28, %r29;\n"
    "  add.s32 %r29, %r26, %r8;\n"
    "L_PAD:\n"
    "  setp.ge.s32 %p0, %r29, %r28; @%p0 bra L_TILE_BEGIN;\n"
    "  mul.wide.s32 %rd8, %r29, 4; mov.u64 %rd9, s_sorted; add.u64 %rd9, %rd9, %rd8;\n"
    "  st.shared.s32 [%rd9], 2147483647; add.s32 %r29, %r29, %r27; bra L_PAD;\n"
    "L_TILE_BEGIN:\n"
    "  bar.sync 0; mov.s32 %r30, 2;\n"
    "L_SORT_WIDTH:\n"
    "  shr.s32 %r31, %r30, 1;\n"
    "L_SORT_STRIDE:\n"
    "  mov.s32 %r29, %r8;\n"
    "L_SORT_PAIR:\n"
    "  setp.ge.s32 %p0, %r29, %r28; @%p0 bra L_SORT_SYNC;\n"
    "  xor.b32 %r32, %r29, %r31;\n"
    "  setp.ge.s32 %p0, %r29, %r32; @%p0 bra L_SORT_NEXT;\n"
    "  mul.wide.s32 %rd8, %r29, 4; mul.wide.s32 %rd9, %r32, 4; mov.u64 %rd10, s_sorted;\n"
    "  add.u64 %rd8, %rd10, %rd8; add.u64 %rd9, %rd10, %rd9;\n"
    "  ld.shared.s32 %r33, [%rd8]; ld.shared.s32 %r34, [%rd9];\n"
    "  and.b32 %r35, %r29, %r30; setp.eq.s32 %p0, %r35, 0;\n"
    "  setp.gt.s32 %p1, %r33, %r34; xor.pred %p0, %p0, %p1; @%p0 bra L_SORT_NEXT;\n"
    "  st.shared.s32 [%rd8], %r34; st.shared.s32 [%rd9], %r33;\n"
    "L_SORT_NEXT:\n"
    "  add.s32 %r29, %r29, %r27; bra L_SORT_PAIR;\n"
    "L_SORT_SYNC:\n"
    "  bar.sync 0; shr.s32 %r31, %r31, 1; setp.gt.s32 %p0, %r31, 0; @%p0 bra L_SORT_STRIDE;\n"
    "  shl.b32 %r30, %r30, 1; setp.le.s32 %p0, %r30, %r28; @%p0 bra L_SORT_WIDTH;\n"
    "  ld.shared.s32 %r10, [s_sorted]; mov.s32 %r29, 0; bra L_ACCUM;\n"
    "L_LINKED_HEAD:\n"
    "  ld.shared.s32 %r10, [s_head];\n"
    "\n"
    "  // The owner of each dimension adds bag contributions in ascending CSR order.\n"
    "L_ACCUM:\n"
    "  setp.ge.s32 %p0, %r8, %r2; @%p0 bra L_END;\n"
    "  mul.lo.s32 %r19, %r0, %r1; mov.s32 %r20, 0; mov.s32 %r21, 0; mov.f32 %f0, 0.0;\n"
    "L_OCCURRENCE:\n"
    "  setp.lt.s32 %p0, %r10, 0; @%p0 bra L_STORE;\n"
    "  setp.lt.s32 %p1, %r10, %r21; @%p1 bra L_ADD;\n"
    "  mov.s32 %r22, %r19;\n"
    "  setp.eq.s32 %p1, %r21, 0; @%p1 bra L_BAG_SEARCH;\n"
    "\n"
    "  // The sorted list usually advances only a few bags on hot rows.\n"
    "  // Double the search range to find a tight upper bound, then bisect.\n"
    "  add.s32 %r20, %r20, 1; mov.s32 %r24, 1;\n"
    "L_BAG_NEAR:\n"
    "  sub.s32 %r22, %r19, %r20; min.s32 %r22, %r22, %r24; add.s32 %r22, %r20, %r22;\n"
    "  setp.eq.s32 %p1, %r22, %r19; @%p1 bra L_BAG_SEARCH;\n"
    "  mul.wide.s32 %rd8, %r22, 4; add.u64 %rd9, %rd1, %rd8; ld.global.s32 %r21, [%rd9];\n"
    "  setp.lt.s32 %p1, %r10, %r21; @%p1 bra L_BAG_SEARCH;\n"
    "  mov.s32 %r20, %r22; shl.b32 %r24, %r24, 1; bra L_BAG_NEAR;\n"
    "L_BAG_SEARCH:\n"
    "  setp.ge.s32 %p1, %r20, %r22; @%p1 bra L_BAG_FOUND;\n"
    "  sub.s32 %r23, %r22, %r20; shr.s32 %r23, %r23, 1; add.s32 %r23, %r23, %r20;\n"
    "  add.s32 %r24, %r23, 1; mul.wide.s32 %rd8, %r24, 4; add.u64 %rd9, %rd1, %rd8;\n"
    "  ld.global.s32 %r21, [%rd9]; setp.lt.s32 %p1, %r10, %r21;\n"
    "  @%p1 mov.s32 %r22, %r23; @!%p1 mov.s32 %r20, %r24; bra L_BAG_SEARCH;\n"
    "L_BAG_FOUND:\n"
    "  setp.ge.s32 %p1, %r20, %r19; @%p1 mov.f32 %f1, 0.0; @%p1 bra L_ADD;\n"
    "  mul.wide.s32 %rd8, %r20, 4; add.u64 %rd9, %rd1, %rd8;\n"
    "  ld.global.s32 %r21, [%rd9 + 4];\n"
    "  div.s32 %r23, %r20, %r0; rem.s32 %r24, %r20, %r0;\n"
    "  add.s32 %r25, %r23, %r4; cvt.s64.s32 %rd12, %r25; mul.wide.s32 %rd13, %r24, %r3; add.s64 %rd12, %rd12, %rd13;\n"
    "  cvt.s64.s32 %rd13, %r2; mul.lo.s64 %rd10, %rd12, %rd13; cvt.s64.s32 %rd11, %r8; add.s64 %rd10, %rd10, %rd11;\n"
    "  shl.b64 %rd10, %rd10, 2; add.u64 %rd11, %rd0, %rd10; ld.global.f32 %f1, [%rd11];\n"
    "  setp.eq.s32 %p1, %r5, 0; @%p1 bra L_ADD;\n"
    "  ld.global.s32 %r24, [%rd9]; max.s32 %r24, %r24, 0;\n"
    "  ld.param.s32 %r34, [p_nnz_cap]; min.s32 %r34, %r21, %r34; sub.s32 %r24, %r34, %r24;\n"
    "  setp.le.s32 %p1, %r24, 0; @%p1 mov.f32 %f1, 0.0; @%p1 bra L_ADD;\n"
    "  cvt.rn.f32.s32 %f2, %r24; div.rn.f32 %f1, %f1, %f2;\n"
    "L_ADD:\n"
    "  add.f32 %f0, %f0, %f1;\n"
    "  setp.eq.s32 %p0, %r26, 0; @%p0 bra L_LINKED_NEXT;\n"
    "  add.s32 %r29, %r29, 1; setp.ge.s32 %p0, %r29, %r26; @%p0 bra L_STORE;\n"
    "  mul.wide.s32 %rd8, %r29, 4; mov.u64 %rd9, s_sorted; add.u64 %rd9, %rd9, %rd8;\n"
    "  ld.shared.s32 %r10, [%rd9]; bra L_OCCURRENCE;\n"
    "L_LINKED_NEXT:\n"
    "  mul.wide.s32 %rd8, %r10, 4; add.u64 %rd9, %rd2, %rd8;\n"
    "  ld.global.s32 %r10, [%rd9]; bra L_OCCURRENCE;\n"
    "L_STORE:\n"
    "  mul.wide.s32 %rd10, %r7, %r2; cvt.s64.s32 %rd11, %r8; add.s64 %rd10, %rd10, %rd11;\n"
    "  shl.b64 %rd10, %rd10, 2; add.u64 %rd11, %rd3, %rd10; st.global.f32 [%rd11], %f0;\n"
    "L_END: ret;\n"
    "}\n"
    /* 2e. Exact Sparse Active-Row-Only RowWiseAdagrad Update */
    ".visible .entry alien_tbe_rowwise_adagrad_apply(\n"
    "  .param .u64 p_tables, .param .u64 p_row_acc, .param .u64 p_active_rows,\n"
    "  .param .u64 p_active_grads, .param .u64 p_active_cnt,\n"
    "  .param .s32 p_D, .param .f32 p_lr, .param .f32 p_eps\n"
    ") {\n"
    "  .shared .align 8 .f64 s_g2[256]; .shared .align 4 .f32 s_step;\n"
    "  .reg .pred %p<3>; .reg .s32 %r<8>; .reg .s64 %rd<12>; .reg .f32 %f<10>; .reg .f64 %d<3>;\n"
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
    "  cvt.f64.f32 %d0, %f2; mul.f64 %d0, %d0, %d0;\n"
    "  shl.b32 %r4, %r3, 3; mov.u64 %rd10, s_g2; cvt.u64.u32 %rd11, %r4;\n"
    "  add.u64 %rd10, %rd10, %rd11; st.shared.f64 [%rd10], %d0; bar.sync 0;\n"
    "  mov.u32 %r5, %ntid.x; shr.s32 %r5, %r5, 1;\n"
    "L_FOLD:\n"
    "  setp.le.s32 %p2, %r5, 0; @%p2 bra L_UPD;\n"
    "  setp.lt.s32 %p2, %r3, %r5; @!%p2 bra L_SYNC;\n"
    "  add.s32 %r6, %r3, %r5; shl.b32 %r6, %r6, 3; mov.u64 %rd11, s_g2; cvt.u64.u32 %rd5, %r6;\n"
    "  add.u64 %rd11, %rd11, %rd5; ld.shared.f64 %d0, [%rd10]; ld.shared.f64 %d1, [%rd11];\n"
    "  add.f64 %d0, %d0, %d1; st.shared.f64 [%rd10], %d0;\n"
    "L_SYNC: bar.sync 0; shr.s32 %r5, %r5, 1; bra L_FOLD;\n"
    "L_UPD:\n"
    "  cvt.s64.s32 %rd5, %r2; shl.b64 %rd6, %rd5, 2; add.u64 %rd7, %rd2, %rd6; ld.global.s32 %r7, [%rd7];\n"
    "  // Only lane 0 reads and updates row_acc, then broadcasts the step to all warps.\n"
    "  setp.ne.s32 %p2, %r3, 0; @%p2 bra L_STEP;\n"
    "  ld.shared.f64 %d0, [s_g2]; cvt.rn.f64.s32 %d1, %r0; div.rn.f64 %d2, %d0, %d1;\n"
    "  cvt.rn.f32.f64 %f4, %d2;\n"
    "  cvt.s64.s32 %rd5, %r7; shl.b64 %rd6, %rd5, 2; add.u64 %rd7, %rd1, %rd6;\n"
    "  ld.global.f32 %f6, [%rd7]; add.f32 %f6, %f6, %f4; st.global.f32 [%rd7], %f6;\n"
    "  sqrt.rn.f32 %f7, %f6; add.f32 %f7, %f7, %f1; div.rn.f32 %f8, %f0, %f7;\n"
    "  st.shared.f32 [s_step], %f8;\n"
    "L_STEP:\n"
    "  bar.sync 0; @!%p1 bra L_END; ld.shared.f32 %f8, [s_step];\n"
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
    "  .reg .pred %p<3>; .reg .s32 %r<14>; .reg .s64 %rd<21>; .reg .f32 %f<4>;\n"
    "  ld.param.u64 %rd0, [p_all_f]; ld.param.u64 %rd1, [p_pair_i];\n"
    "  ld.param.u64 %rd2, [p_pair_j]; ld.param.u64 %rd3, [p_out];\n"
    "  ld.param.s32 %r0, [p_B]; ld.param.s32 %r1, [p_F]; ld.param.s32 %r2, [p_D]; ld.param.s32 %r3, [p_P];\n"
    "  mov.u32 %r4, %ctaid.x; setp.ge.s32 %p0, %r4, %r0; @%p0 bra L_END;\n"
    "  mul.wide.u32 %rd5, %r1, %r2; cvt.u64.u32 %rd4, %r4; mul.lo.s64 %rd6, %rd4, %rd5;\n"
    "  cvt.u64.u32 %rd19, %r2; cvt.u64.u32 %rd7, %r3; add.u64 %rd7, %rd7, %rd19; mul.lo.s64 %rd8, %rd4, %rd7;\n"
    "  mov.u32 %r7, %tid.x; mov.u32 %r8, %ntid.x; cvt.u64.u32 %rd9, %r7; cvt.u64.u32 %rd20, %r8;\n"
    "L_IDX:\n"
    "  setp.ge.u64 %p1, %rd9, %rd7; @%p1 bra L_END;\n"
    "  setp.lt.u64 %p2, %rd9, %rd19; @!%p2 bra L_PAIR;\n"
    "  add.s64 %rd10, %rd6, %rd9; shl.b64 %rd10, %rd10, 2;\n"
    "  add.u64 %rd11, %rd0, %rd10; ld.global.f32 %f0, [%rd11];\n"
    "  add.s64 %rd12, %rd8, %rd9; shl.b64 %rd12, %rd12, 2; add.u64 %rd13, %rd3, %rd12;\n"
    "  st.global.f32 [%rd13], %f0; bra L_NEXT;\n"
    "L_PAIR:\n"
    "  sub.u64 %rd10, %rd9, %rd19; shl.b64 %rd10, %rd10, 2;\n"
    "  add.u64 %rd11, %rd1, %rd10; ld.global.s32 %r10, [%rd11];\n"
    "  add.u64 %rd11, %rd2, %rd10; ld.global.s32 %r11, [%rd11];\n"
    "  mov.f32 %f0, 0.0;\n"
    "  setp.ge.u32 %p2, %r10, %r1; @%p2 bra L_STORE_PAIR;\n"
    "  setp.ge.u32 %p2, %r11, %r1; @%p2 bra L_STORE_PAIR;\n"
    "  mul.wide.u32 %rd10, %r10, %r2; mul.wide.u32 %rd11, %r11, %r2;\n"
    "  add.s64 %rd10, %rd6, %rd10; add.s64 %rd11, %rd6, %rd11;\n"
    "  shl.b64 %rd10, %rd10, 2; shl.b64 %rd11, %rd11, 2;\n"
    "  add.u64 %rd10, %rd0, %rd10; add.u64 %rd11, %rd0, %rd11;\n"
    "  mov.s32 %r12, 0;\n"
    "L_DOT:\n"
    "  setp.ge.s32 %p2, %r12, %r2; @%p2 bra L_STORE_PAIR;\n"
    "  ld.global.f32 %f1, [%rd10]; ld.global.f32 %f2, [%rd11]; fma.rn.f32 %f0, %f1, %f2, %f0;\n"
    "  add.u64 %rd10, %rd10, 4; add.u64 %rd11, %rd11, 4; add.s32 %r12, %r12, 1; bra L_DOT;\n"
    "L_STORE_PAIR:\n"
    "  add.s64 %rd12, %rd8, %rd9; shl.b64 %rd12, %rd12, 2;\n"
    "  add.u64 %rd13, %rd3, %rd12; st.global.f32 [%rd13], %f0;\n"
    "L_NEXT: add.u64 %rd9, %rd9, %rd20; bra L_IDX;\n"
    "L_END: ret;\n"
    "}\n"
    /* 4. Fused DLRM Dot-Interaction Backward */
    ".visible .entry alien_dlrm_interact_bwd_f32(\n"
    "  .param .u64 p_all_f, .param .u64 p_dout, .param .u64 p_d_all_f,\n"
    "  .param .s32 p_B, .param .s32 p_F, .param .s32 p_D, .param .s32 p_P\n"
    ") {\n"
    "  .reg .pred %p<4>; .reg .s32 %r<16>; .reg .s64 %rd<18>; .reg .f32 %f<4>;\n"
    "  ld.param.u64 %rd0, [p_all_f]; ld.param.u64 %rd1, [p_dout]; ld.param.u64 %rd2, [p_d_all_f];\n"
    "  ld.param.s32 %r0, [p_B]; ld.param.s32 %r1, [p_F]; ld.param.s32 %r2, [p_D]; ld.param.s32 %r3, [p_P];\n"
    "  mov.u32 %r4, %ctaid.x; mov.u32 %r5, %ctaid.y; mov.u32 %r6, %tid.x;\n"
    "  setp.ge.s32 %p0, %r4, %r0; setp.ge.s32 %p1, %r5, %r1; setp.ge.s32 %p2, %r6, %r2;\n"
    "  or.pred %p0, %p0, %p1; or.pred %p0, %p0, %p2; @%p0 bra L_END;\n"
    "  cvt.u64.u32 %rd3, %r4; cvt.u64.u32 %rd4, %r3; cvt.u64.u32 %rd16, %r2; add.u64 %rd4, %rd4, %rd16; mul.lo.s64 %rd5, %rd3, %rd4;\n"
    "  mul.wide.u32 %rd6, %r1, %r2; cvt.u64.u32 %rd17, %r6; mul.lo.s64 %rd7, %rd3, %rd6;\n"
    "  mov.f32 %f0, 0.0; setp.eq.s32 %p1, %r5, 0; @!%p1 bra L_LOOP_INIT;\n"
    "  add.u64 %rd8, %rd5, %rd17; shl.b64 %rd8, %rd8, 2;\n"
    "  add.u64 %rd9, %rd1, %rd8; ld.global.f32 %f0, [%rd9];\n"
    "L_LOOP_INIT: mov.s32 %r9, 0;\n"
    "L_K:\n"
    "  setp.ge.s32 %p1, %r9, %r1; @%p1 bra L_STORE;\n"
    "  setp.eq.s32 %p2, %r9, %r5; @%p2 bra L_NEXT;\n"
    "  min.s32 %r10, %r5, %r9; max.s32 %r11, %r5, %r9;\n"
    "  add.u32 %r12, %r10, 1; mul.wide.u32 %rd12, %r10, %r12; shr.u64 %rd12, %rd12, 1;\n"
    "  mul.wide.u32 %rd13, %r10, %r1; sub.u64 %rd13, %rd13, %rd12;\n"
    "  sub.u32 %r14, %r11, %r12; cvt.u64.u32 %rd8, %r14; add.u64 %rd8, %rd8, %rd13;\n"
    "  add.u64 %rd8, %rd8, %rd16; add.u64 %rd8, %rd5, %rd8; shl.b64 %rd8, %rd8, 2;\n"
    "  add.u64 %rd9, %rd1, %rd8; ld.global.f32 %f1, [%rd9];\n"
    "  mad.wide.u32 %rd10, %r9, %r2, %rd17; add.s64 %rd10, %rd7, %rd10;\n"
    "  shl.b64 %rd10, %rd10, 2; add.u64 %rd11, %rd0, %rd10; ld.global.f32 %f2, [%rd11];\n"
    "  fma.rn.f32 %f0, %f1, %f2, %f0;\n"
    "L_NEXT: add.s32 %r9, %r9, 1; bra L_K;\n"
    "L_STORE:\n"
    "  mad.wide.u32 %rd10, %r5, %r2, %rd17; add.s64 %rd10, %rd7, %rd10;\n"
    "  shl.b64 %rd10, %rd10, 2; add.u64 %rd11, %rd2, %rd10; st.global.f32 [%rd11], %f0;\n"
    "L_END: ret;\n"
    "}\n"
    /* 5. Fused Bias + ReLU Forward */
    ".visible .entry alien_bias_relu_fwd_f32(\n"
    "  .param .u64 p_x, .param .u64 p_bias, .param .u64 p_out,\n"
    "  .param .s32 p_B, .param .s32 p_C, .param .s32 p_do_relu\n"
    ") {\n"
    "  .reg .pred %p<3>; .reg .s32 %r<3>; .reg .s64 %rd<11>; .reg .f32 %f<4>;\n"
    "  ld.param.u64 %rd0, [p_x]; ld.param.u64 %rd1, [p_bias]; ld.param.u64 %rd2, [p_out];\n"
    "  ld.param.s32 %r0, [p_B]; ld.param.s32 %r1, [p_C]; ld.param.s32 %r2, [p_do_relu];\n"
    "  mul.wide.u32 %rd9, %r0, %r1; cvt.u64.u32 %rd10, %r1;\n"
    "  .reg .u32 %gx, %bx, %tx, %nx; .reg .u64 %tx64;\n"
    "  mov.u32 %gx, %ctaid.x; mov.u32 %bx, %ntid.x; mov.u32 %tx, %tid.x;\n"
    "  mov.u32 %nx, %nctaid.x; cvt.u64.u32 %tx64, %tx;\n"
    "  mad.wide.u32 %rd3, %gx, %bx, %tx64; mul.wide.u32 %rd8, %nx, %bx;\n"
    "L_GRID: setp.ge.u64 %p0, %rd3, %rd9; @%p0 bra L_END;\n"
    "  rem.u64 %rd6, %rd3, %rd10; shl.b64 %rd4, %rd3, 2;\n"
    "  add.u64 %rd5, %rd0, %rd4; ld.global.f32 %f0, [%rd5];\n"
    "  shl.b64 %rd6, %rd6, 2; add.u64 %rd7, %rd1, %rd6; ld.global.f32 %f1, [%rd7];\n"
    "  add.f32 %f0, %f0, %f1; setp.ne.s32 %p1, %r2, 0; @!%p1 bra L_ST; max.NaN.f32 %f0, %f0, 0.0;\n"
    "L_ST: add.u64 %rd5, %rd2, %rd4; st.global.f32 [%rd5], %f0;\n"
    "L_GRID_NEXT: add.u64 %rd3, %rd3, %rd8; bra L_GRID;\n"
    "L_END: ret;\n"
    "}\n"
    /* 6. Fused ReLU Backward + Bias Grad Reduction (coalesced 32x8 2D-tiled with grid.y batch split) */
    ".visible .entry alien_relu_bias_bwd_f32(\n"
    "  .param .u64 p_y, .param .u64 p_dy, .param .u64 p_dx, .param .u64 p_dbias,\n"
    "  .param .s32 p_B, .param .s32 p_C, .param .s32 p_do_relu, .param .s32 p_use_atomic\n"
    ") {\n"
    "  .shared .align 4 .f32 s_sum[256];\n"
    "  .reg .pred %p<4>; .reg .s32 %r<12>; .reg .s64 %rd<13>; .reg .f32 %f<5>;\n"
    "  ld.param.u64 %rd0, [p_y]; ld.param.u64 %rd1, [p_dy]; ld.param.u64 %rd2, [p_dx]; ld.param.u64 %rd3, [p_dbias];\n"
    "  ld.param.s32 %r0, [p_B]; ld.param.s32 %r1, [p_C]; ld.param.s32 %r2, [p_do_relu];\n"
    "  mov.u32 %r3, %ctaid.x; mov.u32 %r4, %tid.x; mov.u32 %r5, %tid.y;\n"
    "  shl.b32 %r6, %r3, 5; add.s32 %r6, %r6, %r4;\n"
    "  setp.lt.s32 %p0, %r6, %r1; mov.f32 %f0, 0.0;\n"
    "  @!%p0 bra L_STORE_S;\n"
    "  mov.u32 %r7, %ctaid.y; shl.b32 %r7, %r7, 3; add.s32 %r7, %r7, %r5;\n"
    "  mov.u32 %r11, %nctaid.y; shl.b32 %r11, %r11, 3;\n"
    "  cvt.s64.s32 %rd4, %r1; cvt.u64.u32 %rd10, %r7; mul.lo.s64 %rd5, %rd10, %rd4;\n"
    "  cvt.s64.s32 %rd6, %r6; add.s64 %rd5, %rd5, %rd6; shl.b64 %rd5, %rd5, 2;\n"
    "  cvt.u64.u32 %rd11, %r11; cvt.u64.u32 %rd12, %r0; mul.lo.s64 %rd9, %rd11, %rd4; shl.b64 %rd9, %rd9, 2;\n"
    "L_B:\n"
    "  setp.ge.u64 %p1, %rd10, %rd12; @%p1 bra L_STORE_S;\n"
    "  add.u64 %rd6, %rd1, %rd5; ld.global.f32 %f1, [%rd6];\n"
    "  setp.ne.s32 %p2, %r2, 0; @!%p2 bra L_WR;\n"
    "  add.u64 %rd7, %rd0, %rd5; ld.global.f32 %f2, [%rd7]; setp.gtu.f32 %p3, %f2, 0.0; selp.f32 %f1, %f1, 0.0, %p3;\n"
    "L_WR:\n"
    "  add.u64 %rd8, %rd2, %rd5; st.global.f32 [%rd8], %f1; add.f32 %f0, %f0, %f1;\n"
    "  add.u64 %rd10, %rd10, %rd11; add.u64 %rd5, %rd5, %rd9; bra L_B;\n"
    "L_STORE_S:\n"
    "  shl.b32 %r8, %r5, 5; add.s32 %r8, %r8, %r4; shl.b32 %r8, %r8, 2;\n"
    "  mov.u64 %rd4, s_sum; cvt.u64.u32 %rd5, %r8; add.u64 %rd4, %rd4, %rd5;\n"
    "  st.shared.f32 [%rd4], %f0;\n"
    "  bar.sync 0;\n"
    "  setp.ne.s32 %p1, %r5, 0; @%p1 bra L_END;\n"
    "  @!%p0 bra L_END;\n"
    "  mov.f32 %f3, 0.0; mov.s32 %r9, 0;\n"
    "  shl.b32 %r10, %r4, 2; mov.u64 %rd6, s_sum; cvt.u64.u32 %rd7, %r10; add.u64 %rd6, %rd6, %rd7;\n"
    "L_SUM8:\n"
    "  setp.ge.s32 %p2, %r9, 8; @%p2 bra L_ST_B;\n"
    "  ld.shared.f32 %f4, [%rd6]; add.f32 %f3, %f3, %f4;\n"
    "  add.u64 %rd6, %rd6, 128; add.s32 %r9, %r9, 1; bra L_SUM8;\n"
    "L_ST_B:\n"
    "  cvt.s64.s32 %rd8, %r6; shl.b64 %rd8, %rd8, 2;\n"
    "  add.u64 %rd9, %rd3, %rd8;\n"
    "  ld.param.s32 %r10, [p_use_atomic];\n"
    "  setp.ne.s32 %p2, %r10, 0; @%p2 bra L_ATOM_B;\n"
    "  st.global.f32 [%rd9], %f3; bra L_END;\n"
    "L_ATOM_B:\n"
    "  atom.global.add.f32 %f4, [%rd9], %f3;\n"
    "L_END: ret;\n"
    "}\n"
    /* 7. Stable weighted BCEWithLogits with a fixed, single-block loss reduction. */
    ".visible .entry alien_bce_logits_fwd_bwd_f32(\n"
    "  .param .u64 p_logits, .param .u64 p_labels, .param .u64 p_dlogits,\n"
    "  .param .u64 p_loss_out, .param .s32 p_B, .param .f32 p_pos_weight\n"
    ") {\n"
    "  .shared .align 8 .f64 s_loss[1024];\n"
    "  .reg .pred %p<3>; .reg .s32 %r<5>; .reg .s64 %rd<12>; .reg .f32 %f<13>; .reg .f64 %d<5>;\n"
    "  ld.param.u64 %rd0, [p_logits]; ld.param.u64 %rd1, [p_labels];\n"
    "  ld.param.u64 %rd2, [p_dlogits]; ld.param.u64 %rd3, [p_loss_out];\n"
    "  ld.param.s32 %r0, [p_B]; ld.param.f32 %f0, [p_pos_weight];\n"
    "  cvt.rn.f32.s32 %f8, %r0; mov.f64 %d0, 0d0000000000000000;\n"
    "  mov.u32 %r1, %ntid.x; mov.u32 %r3, %tid.x; cvt.u64.u32 %rd9, %r3; cvt.u64.u32 %rd10, %r0; cvt.u64.u32 %rd11, %r1;\n"
    "L_SAMPLE:\n"
    "  setp.ge.u64 %p0, %rd9, %rd10; @%p0 bra L_REDUCE;\n"
    "  shl.b64 %rd5, %rd9, 2;\n"
    "  add.u64 %rd6, %rd0, %rd5; ld.global.f32 %f1, [%rd6];\n"
    "  add.u64 %rd7, %rd1, %rd5; ld.global.f32 %f2, [%rd7];\n"
    "  // Tail t=exp(-abs(x)) cannot overflow. Recover sigmoid without exp(-x).\n"
    "  abs.f32 %f4, %f1; neg.f32 %f4, %f4; mul.f32 %f4, %f4, 0f3fb8aa3b;\n"
    "  ex2.approx.f32 %f4, %f4; add.f32 %f5, %f4, 1.0; rcp.rn.f32 %f6, %f5;\n"
    "  mul.f32 %f10, %f6, %f4; setp.lt.f32 %p1, %f1, 0.0;\n"
    "  selp.f32 %f7, %f6, %f10, %p1; selp.f32 %f6, %f10, %f6, %p1;\n"
    "  // Soft labels have a weighted positive term and an unweighted negative term.\n"
    "  mul.f32 %f3, %f0, %f2; sub.f32 %f9, 1.0, %f2; add.f32 %f12, %f3, %f9;\n"
    "  mul.f32 %f7, %f7, %f3; neg.f32 %f7, %f7;\n"
    "  fma.rn.f32 %f7, %f6, %f9, %f7; div.rn.f32 %f7, %f7, %f8;\n"
    "  add.u64 %rd8, %rd2, %rd5; st.global.f32 [%rd8], %f7;\n"
    "  // Use a log1p series for small t so 1+t rounding cannot erase the tail.\n"
    "  setp.lt.f32 %p2, %f4, 0f3a800000;\n"
    "  @%p2 fma.rn.f32 %f10, %f4, -0.5, 1.0;\n"
    "  @%p2 mul.f32 %f10, %f10, %f4;\n"
    "  @!%p2 lg2.approx.f32 %f10, %f5;\n"
    "  @!%p2 mul.f32 %f10, %f10, 0f3f317218;\n"
    "  // Compute the linear term with the appropriate label weight for each sign.\n"
    "  selp.f32 %f7, %f3, %f9, %p1; abs.f32 %f1, %f1;\n"
    "  setp.eq.f32 %p2, %f7, 0.0; @%p2 mov.f32 %f1, 0.0;\n"
    "  // Keep finite linear terms and subnormal means representable through the reduction.\n"
    "  cvt.f64.f32 %d1, %f7; cvt.f64.f32 %d2, %f1; mul.f64 %d3, %d1, %d2;\n"
    "  cvt.f64.f32 %d1, %f10; cvt.f64.f32 %d2, %f12; fma.rn.f64 %d3, %d1, %d2, %d3;\n"
    "  add.f64 %d0, %d0, %d3;\n"
    "  add.u64 %rd9, %rd9, %rd11; bra L_SAMPLE;\n"
    "\n"
    "L_REDUCE:\n"
    "  mul.wide.s32 %rd8, %r3, 8; mov.u64 %rd5, s_loss; add.u64 %rd5, %rd5, %rd8;\n"
    "  st.shared.f64 [%rd5], %d0; bar.sync 0;\n"
    "  shr.s32 %r2, %r1, 1;\n"
    "L_FOLD:\n"
    "  setp.lt.s32 %p0, %r3, %r2; @!%p0 bra L_SYNC;\n"
    "  mul.wide.s32 %rd6, %r2, 8; add.u64 %rd6, %rd5, %rd6; ld.shared.f64 %d1, [%rd6];\n"
    "  add.f64 %d0, %d0, %d1; st.shared.f64 [%rd5], %d0;\n"
    "L_SYNC:\n"
    "  bar.sync 0; shr.s32 %r2, %r2, 1; setp.gt.s32 %p0, %r2, 0; @%p0 bra L_FOLD;\n"
    "  setp.ne.s32 %p0, %r3, 0; @%p0 bra L_END;\n"
    "\n"
    "  cvt.rn.f64.s32 %d4, %r0; div.rn.f64 %d0, %d0, %d4; cvt.rn.f32.f64 %f11, %d0;\n"
    "  st.global.f32 [%rd3], %f11;\n"
    "L_END: ret;\n"
    "}\n"
    /* 8. Fused Within-Session Pairwise Hinge Loss Forward + Backward (accumulates into dlogits & loss) */
    ".visible .entry alien_pairwise_hinge_fwd_bwd_f32(\n"
    "  .param .u64 p_logits, .param .u64 p_labels, .param .u64 p_sess,\n"
    "  .param .u64 p_dlogits, .param .u64 p_loss_out, .param .s32 p_B, .param .f32 p_inv_pairs\n"
    ") {\n"
    "  .shared .align 4 .f32 s_loss[1024];\n"
    "  .reg .pred %p<5>; .reg .s32 %r<10>; .reg .s64 %rd<16>; .reg .f32 %f<12>;\n"
    "  ld.param.u64 %rd0, [p_logits]; ld.param.u64 %rd1, [p_labels]; ld.param.u64 %rd2, [p_sess];\n"
    "  ld.param.u64 %rd3, [p_dlogits]; ld.param.u64 %rd4, [p_loss_out];\n"
    "  ld.param.s32 %r0, [p_B]; ld.param.f32 %f0, [p_inv_pairs];\n"
    "  setp.eq.f32 %p0, %f0, 0.0; @%p0 bra L_END;\n"
    "  mov.u32 %r1, %ntid.x; mov.u32 %r3, %tid.x; cvt.u64.u32 %rd12, %r3; cvt.u64.u32 %rd13, %r0; cvt.u64.u32 %rd14, %r1; mov.f32 %f11, 0.0;\n"
    "L_SAMPLE:\n"
    "  setp.ge.u64 %p0, %rd12, %rd13; @%p0 bra L_REDUCE;\n"
    "  cvt.u32.u64 %r4, %rd12; shl.b64 %rd6, %rd12, 2;\n"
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
    "  sub.f32 %f7, %f1, %f6; sub.f32 %f7, 1.0, %f7; setp.gtu.f32 %p4, %f7, 0.0; @!%p4 bra L_NEXT;\n"
    "  fma.rn.f32 %f4, %f7, %f0, %f4; sub.f32 %f3, %f3, %f0; bra L_NEXT;\n"
    "L_CASE2:\n"
    "  // Case 2: j is positive vs i (y_j > y_i): dl_i += inv_pairs if 1 - (l_j - l_i) > 0\n"
    "  setp.gt.f32 %p3, %f5, %f2; @!%p3 bra L_NEXT;\n"
    "  sub.f32 %f7, %f6, %f1; sub.f32 %f7, 1.0, %f7; setp.gtu.f32 %p4, %f7, 0.0; @!%p4 bra L_NEXT;\n"
    "  add.f32 %f3, %f3, %f0;\n"
    "L_NEXT: add.s32 %r6, %r6, 1; bra L_J;\n"
    "L_DONE:\n"
    "  add.u64 %rd11, %rd3, %rd6; ld.global.f32 %f8, [%rd11]; add.f32 %f8, %f8, %f3; st.global.f32 [%rd11], %f8;\n"
    "  add.f32 %f11, %f11, %f4; add.u64 %rd12, %rd12, %rd14; bra L_SAMPLE;\n"
    "\n"
    "L_REDUCE:\n"
    "  mul.wide.s32 %rd8, %r3, 4; mov.u64 %rd5, s_loss; add.u64 %rd5, %rd5, %rd8;\n"
    "  st.shared.f32 [%rd5], %f11; bar.sync 0;\n"
    "  shr.s32 %r2, %r1, 1;\n"
    "L_FOLD:\n"
    "  setp.lt.s32 %p0, %r3, %r2; @!%p0 bra L_SYNC;\n"
    "  mul.wide.s32 %rd6, %r2, 4; add.u64 %rd6, %rd5, %rd6; ld.shared.f32 %f10, [%rd6];\n"
    "  add.f32 %f11, %f11, %f10; st.shared.f32 [%rd5], %f11;\n"
    "L_SYNC:\n"
    "  bar.sync 0; shr.s32 %r2, %r2, 1; setp.gt.s32 %p0, %r2, 0; @%p0 bra L_FOLD;\n"
    "  setp.ne.s32 %p0, %r3, 0; @%p0 bra L_END;\n"
    "\n"
    "  ld.global.f32 %f9, [%rd4]; add.f32 %f9, %f9, %f11; st.global.f32 [%rd4], %f9;\n"
    "L_END: ret;\n"
    "}\n"
    /* 9. Advance Adam/AdamW Bias Correction Buffer on Device (CUDA-Graph-safe) */
    ".visible .entry alien_adam_step_advance(\n"
    "  .param .u64 p_step_buf, .param .f32 p_beta1, .param .f32 p_beta2\n"
    ") {\n"
    "  .reg .u64 %rd0; .reg .f32 %f<6>;\n"
    "  ld.param.u64 %rd0, [p_step_buf]; ld.param.f32 %f0, [p_beta1]; ld.param.f32 %f1, [p_beta2];\n"
    "  ld.global.f32 %f2, [%rd0 + 8]; ld.global.f32 %f3, [%rd0 + 12];\n"
    "  // Subnormal powers cannot affect 1 - power and otherwise get stuck at a nonzero fixed point.\n"
    "  mul.ftz.f32 %f2, %f2, %f0; mul.ftz.f32 %f3, %f3, %f1;\n"
    "  sub.f32 %f4, 1.0, %f2; sub.f32 %f5, 1.0, %f3;\n"
    "  st.global.f32 [%rd0], %f4; st.global.f32 [%rd0 + 4], %f5;\n"
    "  st.global.f32 [%rd0 + 8], %f2; st.global.f32 [%rd0 + 12], %f3;\n"
    "  ret;\n"
    "}\n"
    /* 10. Fused In-Place Adam / AdamW Step (64-bit grid-stride + FP64 wide-step guard) */
    ".visible .entry alien_adam_step_f32(\n"
    "  .param .u64 p_param, .param .u64 p_grad, .param .u64 p_m, .param .u64 p_v,\n"
    "  .param .u64 p_step_buf, .param .u64 p_n,\n"
    "  .param .f32 p_lr, .param .f32 p_beta1, .param .f32 p_beta2,\n"
    "  .param .f32 p_eps, .param .f32 p_wd, .param .s32 p_coupled\n"
    ") {\n"
    "  .reg .pred %p<3>; .reg .u32 %r<4>; .reg .s32 %rs<3>; .reg .u64 %rd<16>; .reg .f32 %f<18>; .reg .f64 %d<4>;\n"
    "  ld.param.u64 %rd0, [p_param]; ld.param.u64 %rd1, [p_grad];\n"
    "  ld.param.u64 %rd2, [p_m]; ld.param.u64 %rd3, [p_v];\n"
    "  ld.param.u64 %rd4, [p_step_buf]; ld.param.u64 %rd5, [p_n];\n"
    "  ld.param.f32 %f0, [p_lr]; ld.param.f32 %f1, [p_beta1]; ld.param.f32 %f2, [p_beta2];\n"
    "  ld.param.f32 %f3, [p_eps]; ld.param.f32 %f4, [p_wd]; ld.param.s32 %rs0, [p_coupled];\n"
    "  mov.u32 %r0, %ctaid.x; mov.u32 %r1, %ntid.x; mov.u32 %r2, %tid.x; mov.u32 %r3, %nctaid.x;\n"
    "  cvt.u64.u32 %rd12, %r0; cvt.u64.u32 %rd13, %r1; cvt.u64.u32 %rd14, %r2; cvt.u64.u32 %rd15, %r3;\n"
    "  mad.lo.u64 %rd6, %rd12, %rd13, %rd14; mul.lo.u64 %rd15, %rd15, %rd13;\n"
    "  ld.global.f32 %f5, [%rd4]; ld.global.f32 %f6, [%rd4 + 4]; sqrt.rn.f32 %f6, %f6;\n"
    "L_LOOP:\n"
    "  setp.ge.u64 %p0, %rd6, %rd5; @%p0 bra L_END;\n"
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
    "  neg.f32 %f12, %f1; fma.rn.f32 %f12, %f12, %f8, %f8; fma.rn.f32 %f9, %f1, %f9, %f12;\n"
    "  mul.f32 %f14, %f8, %f8; setp.eq.f32 %p2, %f14, 0f7f800000; @%p2 bra L_SCALE_SQUARE;\n"
    "  neg.f32 %f13, %f2; fma.rn.f32 %f13, %f13, %f14, %f14; bra L_ADD_VARIANCE;\n"
    "L_SCALE_SQUARE:\n"
    "  // The square can overflow even when the variance contribution fits in f32.\n"
    "  sub.f32 %f13, 1.0, %f2; mul.f32 %f13, %f13, %f8; mul.f32 %f13, %f13, %f8;\n"
    "L_ADD_VARIANCE:\n"
    "  fma.rn.f32 %f10, %f2, %f10, %f13;\n"
    "  st.global.f32 [%rd10], %f9; st.global.f32 [%rd11], %f10;\n"
    "  div.rn.f32 %f15, %f0, %f5; mul.f32 %f15, %f15, %f9;\n"
    "  sqrt.rn.f32 %f16, %f10; div.rn.f32 %f16, %f16, %f6;\n"
    "  add.f32 %f16, %f16, %f3;\n"
    "  // A nonzero step can fit in f32 even when its numerator is subnormal or overflows.\n"
    "  abs.f32 %f14, %f15; setp.ge.f32 %p0, %f14, 0f00800000;\n"
    "  setp.lt.and.f32 %p0, %f14, 0f7f800000, %p0; setp.eq.f32 %p1, %f9, 0.0; setp.eq.f32 %p2, %f0, 0.0;\n"
    "  or.pred %p0, %p0, %p1; or.pred %p0, %p0, %p2; @!%p0 bra L_UPDATE_WIDE;\n"
    "  div.rn.f32 %f17, %f15, %f16; sub.f32 %f7, %f7, %f17; bra L_STORE;\n"
    "L_UPDATE_WIDE:\n"
    "  cvt.f64.f32 %d0, %f0; cvt.f64.f32 %d1, %f5; cvt.f64.f32 %d2, %f9; cvt.f64.f32 %d3, %f16;\n"
    "  mul.f64 %d0, %d0, %d2; mul.f64 %d1, %d1, %d3; div.rn.f64 %d0, %d0, %d1;\n"
    "  cvt.f64.f32 %d3, %f7; sub.f64 %d3, %d3, %d0; cvt.rn.f32.f64 %f7, %d3;\n"
    "L_STORE:\n"
    "  st.global.f32 [%rd8], %f7;\n"
    "  add.u64 %rd6, %rd6, %rd15; bra L_LOOP;\n"
    "L_END: ret;\n"
    "}\n"
    /* 11. Copy 2D [B, D] into 3D slice [B, F, D] at feature index f_idx (and reverse) */
    ".visible .entry alien_copy_2d_to_3d_f32(\n"
    "  .param .u64 p_src, .param .u64 p_dst, .param .s32 p_B, .param .s32 p_F, .param .s32 p_D, .param .s32 p_fidx\n"
    ") {\n"
    "  .reg .pred %p<2>; .reg .s32 %r<5>; .reg .u64 %rd<10>; .reg .f32 %f0;\n"
    "  ld.param.u64 %rd0, [p_src]; ld.param.u64 %rd1, [p_dst];\n"
    "  ld.param.s32 %r0, [p_B]; ld.param.s32 %r1, [p_F]; ld.param.s32 %r2, [p_D]; ld.param.s32 %r3, [p_fidx];\n"
    "  mul.wide.u32 %rd7, %r0, %r2; cvt.u64.u32 %rd8, %r2;\n"
    "  sub.u32 %r4, %r1, 1; mul.wide.u32 %rd9, %r3, %r2;\n"
    "  .reg .u32 %gx, %bx, %tx, %nx; .reg .u64 %tx64;\n"
    "  mov.u32 %gx, %ctaid.x; mov.u32 %bx, %ntid.x; mov.u32 %tx, %tid.x;\n"
    "  mov.u32 %nx, %nctaid.x; cvt.u64.u32 %tx64, %tx;\n"
    "  mad.wide.u32 %rd2, %gx, %bx, %tx64; mul.wide.u32 %rd6, %nx, %bx;\n"
    "L_GRID: setp.ge.u64 %p0, %rd2, %rd7; @%p0 bra L_END;\n"
    "  div.u64 %rd3, %rd2, %rd8; cvt.u32.u64 %r0, %rd3;\n"
    "  mul.wide.u32 %rd4, %r0, %r4; mad.lo.u64 %rd4, %rd4, %rd8, %rd9;\n"
    "  add.u64 %rd4, %rd4, %rd2; shl.b64 %rd4, %rd4, 2; shl.b64 %rd3, %rd2, 2;\n"
    "  add.u64 %rd3, %rd3, %rd0; add.u64 %rd4, %rd4, %rd1;\n"
    "  ld.global.f32 %f0, [%rd3]; st.global.f32 [%rd4], %f0;\n"
    "L_GRID_NEXT: add.u64 %rd2, %rd2, %rd6; bra L_GRID;\n"
    "L_END: ret;\n"
    "}\n"
    ".visible .entry alien_copy_3d_to_2d_f32(\n"
    "  .param .u64 p_src, .param .u64 p_dst, .param .s32 p_B, .param .s32 p_F, .param .s32 p_D, .param .s32 p_fidx\n"
    ") {\n"
    "  .reg .pred %p<2>; .reg .s32 %r<5>; .reg .u64 %rd<10>; .reg .f32 %f0;\n"
    "  ld.param.u64 %rd0, [p_src]; ld.param.u64 %rd1, [p_dst];\n"
    "  ld.param.s32 %r0, [p_B]; ld.param.s32 %r1, [p_F]; ld.param.s32 %r2, [p_D]; ld.param.s32 %r3, [p_fidx];\n"
    "  mul.wide.u32 %rd7, %r0, %r2; cvt.u64.u32 %rd8, %r2;\n"
    "  sub.u32 %r4, %r1, 1; mul.wide.u32 %rd9, %r3, %r2;\n"
    "  .reg .u32 %gx, %bx, %tx, %nx; .reg .u64 %tx64;\n"
    "  mov.u32 %gx, %ctaid.x; mov.u32 %bx, %ntid.x; mov.u32 %tx, %tid.x;\n"
    "  mov.u32 %nx, %nctaid.x; cvt.u64.u32 %tx64, %tx;\n"
    "  mad.wide.u32 %rd2, %gx, %bx, %tx64; mul.wide.u32 %rd6, %nx, %bx;\n"
    "L_GRID: setp.ge.u64 %p0, %rd2, %rd7; @%p0 bra L_END;\n"
    "  div.u64 %rd3, %rd2, %rd8; cvt.u32.u64 %r0, %rd3;\n"
    "  mul.wide.u32 %rd4, %r0, %r4; mad.lo.u64 %rd4, %rd4, %rd8, %rd9;\n"
    "  add.u64 %rd4, %rd4, %rd2; shl.b64 %rd4, %rd4, 2; shl.b64 %rd3, %rd2, 2;\n"
    "  add.u64 %rd3, %rd3, %rd1; add.u64 %rd4, %rd4, %rd0;\n"
    "  ld.global.f32 %f0, [%rd4]; st.global.f32 [%rd3], %f0;\n"
    "L_GRID_NEXT: add.u64 %rd2, %rd2, %rd6; bra L_GRID;\n"
    "L_END: ret;\n"
    "}\n"
    /* 12. Universal 2D Column-Slice Copy: dst[b, d_off + c] = scale * src[b, s_off + c] for c in [0..width) */
    ".visible .entry alien_copy_2d_slice_f32(\n"
    "  .param .u64 p_src, .param .u64 p_dst,\n"
    "  .param .s32 p_B, .param .s32 p_ss, .param .s32 p_so,\n"
    "  .param .s32 p_ds, .param .s32 p_do, .param .s32 p_w, .param .f32 p_scale\n"
    ") {\n"
    "  .reg .pred %p0; .reg .s32 %r<7>; .reg .u64 %rd<12>; .reg .f32 %f<2>;\n"
    "  ld.param.u64 %rd0, [p_src]; ld.param.u64 %rd1, [p_dst];\n"
    "  ld.param.s32 %r0, [p_B]; ld.param.s32 %r1, [p_ss]; ld.param.s32 %r2, [p_so];\n"
    "  ld.param.s32 %r3, [p_ds]; ld.param.s32 %r4, [p_do]; ld.param.s32 %r5, [p_w];\n"
    "  mul.wide.u32 %rd7, %r0, %r5; cvt.u64.u32 %rd8, %r5;\n"
    "  cvt.u64.u32 %rd9, %r2; cvt.u64.u32 %rd10, %r4;\n"
    "  .reg .u32 %gx, %bx, %tx, %nx; .reg .u64 %tx64;\n"
    "  mov.u32 %gx, %ctaid.x; mov.u32 %bx, %ntid.x; mov.u32 %tx, %tid.x;\n"
    "  mov.u32 %nx, %nctaid.x; cvt.u64.u32 %tx64, %tx;\n"
    "  mad.wide.u32 %rd2, %gx, %bx, %tx64; mul.wide.u32 %rd6, %nx, %bx;\n"
    "L_GRID: setp.ge.u64 %p0, %rd2, %rd7; @%p0 bra L_END;\n"
    "  div.u64 %rd3, %rd2, %rd8; cvt.u32.u64 %r6, %rd3;\n"
    "  mul.wide.u32 %rd3, %r6, %r5; sub.u64 %rd3, %rd2, %rd3;\n"
    "  add.u64 %rd4, %rd9, %rd3; mad.wide.u32 %rd4, %r6, %r1, %rd4;\n"
    "  shl.b64 %rd4, %rd4, 2; add.u64 %rd4, %rd0, %rd4; ld.global.f32 %f0, [%rd4];\n"
    "  ld.param.f32 %f1, [p_scale]; setp.ne.f32 %p0, %f1, 0f3f800000; @%p0 mul.rn.f32 %f0, %f0, %f1;\n"
    "  add.u64 %rd5, %rd10, %rd3; mad.wide.u32 %rd5, %r6, %r3, %rd5;\n"
    "  shl.b64 %rd5, %rd5, 2; add.u64 %rd5, %rd1, %rd5; st.global.f32 [%rd5], %f0;\n"
    "L_GRID_NEXT: add.u64 %rd2, %rd2, %rd6; bra L_GRID;\n"
    "L_END: ret;\n"
    "}\n"
    /* 13. Fast Vectorized Stream-Ordered 64-bit Fill (64-bit grid-stride, v2.u64 = 16B stores).
     * Guards st.global.v2.u64 with a runtime 16B alignment check on p_dst (falling back to
     * %rd9 = 0 for 8B-aligned pointers) and finishes any remaining or unaligned elements in a
     * wrap-free grid-stride scalar u64 tail loop. The host caps gridDim.x via
     * rt_cuda_grid_1d_capped (<= 131072 <= INT32_MAX), so a capped grid writes all 64-bit n. */
    ".visible .entry alien_fill_u64(\n"
    "  .param .u64 p_dst, .param .u64 p_val, .param .u64 p_n\n"
    ") {\n"
    "  .reg .pred %p<2>; .reg .u32 %r<4>; .reg .u64 %rd<13>;\n"
    "  ld.param.u64 %rd0, [p_dst]; ld.param.u64 %rd1, [p_val]; ld.param.u64 %rd2, [p_n];\n"
    "  mov.u32 %r0, %ctaid.x; mov.u32 %r1, %ntid.x; mov.u32 %r2, %tid.x; mov.u32 %r3, %nctaid.x;\n"
    "  cvt.u64.u32 %rd3, %r0; cvt.u64.u32 %rd4, %r1; cvt.u64.u32 %rd5, %r2; cvt.u64.u32 %rd6, %r3;\n"
    "  mul.lo.u64 %rd7, %rd3, %rd4; add.u64 %rd7, %rd7, %rd5; mul.lo.u64 %rd8, %rd6, %rd4;\n"
    "  shr.u64 %rd9, %rd2, 1; and.b64 %rd11, %rd0, 15;\n"
    "  setp.ne.u64 %p0, %rd11, 0; @%p0 mov.u64 %rd9, 0; mov.u64 %rd10, %rd7;\n"
    "  setp.ge.u64 %p0, %rd10, %rd9; @%p0 bra L_T;\n"
    "L_V:\n"
    "  shl.b64 %rd11, %rd10, 4; add.u64 %rd12, %rd0, %rd11;\n"
    "  st.global.v2.u64 [%rd12], {%rd1, %rd1};\n"
    "  sub.u64 %rd11, %rd9, %rd10; setp.le.u64 %p0, %rd11, %rd8; @%p0 bra L_T;\n"
    "  add.u64 %rd10, %rd10, %rd8; bra L_V;\n"
    "L_T:\n"
    "  shl.b64 %rd11, %rd9, 1; add.u64 %rd10, %rd11, %rd7;\n"
    "L_T_L:\n"
    "  setp.ge.u64 %p1, %rd10, %rd2; @%p1 bra L_END;\n"
    "  shl.b64 %rd11, %rd10, 3; add.u64 %rd12, %rd0, %rd11; st.global.u64 [%rd12], %rd1;\n"
    "  sub.u64 %rd11, %rd2, %rd10; setp.le.u64 %p1, %rd11, %rd8; @%p1 bra L_END;\n"
    "  add.u64 %rd10, %rd10, %rd8; bra L_T_L;\n"
    "L_END: ret;\n"
    "}\n";

/* D=64 additions are also a standalone PTX module for assembler checks. The
 * loader appends their entries to the scalar module so one handle owns both. */
#define RT_TBE_D64_PTX_PREAMBLE ".version 7.0\n.target sm_80\n.address_size 64\n"
/* The scalar D=64 reduction visits offsets 32, 16, 8, 4, 2, 1.
 * With four contiguous columns per lane, the first four offsets correspond
 * to lane XOR 8, 4, 2, 1. The last two are local to a lane. */
#define RT_TBE_ADAGRAD_FOLD(OFFSET, SQUARE) \
    "  mov.b64 {%u2,%u3}, " SQUARE ";\n" \
    "  shfl.sync.bfly.b32 %u2, %u2, " OFFSET ", 31, %u1;\n" \
    "  shfl.sync.bfly.b32 %u3, %u3, " OFFSET ", 31, %u1;\n" \
    "  mov.b64 %d4, {%u2,%u3}; add.f64 " SQUARE ", " SQUARE ", %d4;\n"
#define RT_TBE_ADAGRAD_HALF_WARP(SQUARE) \
    RT_TBE_ADAGRAD_FOLD("8", SQUARE) RT_TBE_ADAGRAD_FOLD("4", SQUARE) \
    RT_TBE_ADAGRAD_FOLD("2", SQUARE) RT_TBE_ADAGRAD_FOLD("1", SQUARE)

static const char RT_CUDA_TBE_D64_PTX[] =
    RT_TBE_D64_PTX_PREAMBLE
    /* Eight bags per block, with the same CSR order and bounds as scalar. */
    ".visible .entry alien_tbe_fwd_f32_d64(\n"
    "  .param .u64 p_tables, .param .u64 p_row_offs, .param .u64 p_indices,\n"
    "  .param .u64 p_offsets, .param .u64 p_out,\n"
    "  .param .s32 p_B, .param .s32 p_T, .param .s32 p_D,\n"
    "  .param .s32 p_out_F, .param .s32 p_out_f_off, .param .s32 p_mode_mean,\n"
    "  .param .u64 p_total_rows, .param .s32 p_nnz_cap\n"
    ")\n"
    ".reqntid 128\n"
    "{\n"
    "  .reg .pred %p<6>; .reg .s32 %r<16>; .reg .s64 %rd<18>; .reg .f32 %f<9>;\n"
    "  ld.param.u64 %rd0, [p_tables]; ld.param.u64 %rd1, [p_row_offs];\n"
    "  ld.param.u64 %rd2, [p_indices]; ld.param.u64 %rd3, [p_offsets]; ld.param.u64 %rd4, [p_out];\n"
    "  ld.param.s32 %r0, [p_B]; ld.param.s32 %r1, [p_T]; ld.param.s32 %r2, [p_D];\n"
    "  ld.param.s32 %r3, [p_out_F]; ld.param.s32 %r4, [p_out_f_off]; ld.param.s32 %r5, [p_mode_mean];\n"
    "  ld.param.u64 %rd14, [p_total_rows]; ld.param.s32 %r14, [p_nnz_cap];\n"
    "  mov.u32 %r6, %ctaid.x; mov.u32 %r7, %ctaid.y; mov.u32 %r8, %tid.x;\n"
    "  shr.u32 %r9, %r8, 4; mad.lo.s32 %r6, %r6, 8, %r9;\n"
    "  and.b32 %r8, %r8, 15; shl.b32 %r8, %r8, 2;\n"
    "  setp.ge.s32 %p0, %r6, %r0; setp.ge.s32 %p1, %r7, %r1; setp.ge.s32 %p2, %r8, %r2;\n"
    "  or.pred %p0, %p0, %p1; or.pred %p0, %p0, %p2; @%p0 bra L_END;\n"
    "  cvt.u64.u32 %rd5, %r6; mad.wide.u32 %rd5, %r7, %r0, %rd5; shl.b64 %rd6, %rd5, 2; add.u64 %rd7, %rd3, %rd6;\n"
    "  ld.global.s32 %r10, [%rd7]; ld.global.s32 %r11, [%rd7 + 4];\n"
    "  max.s32 %r10, %r10, 0; max.s32 %r11, %r11, 0; min.s32 %r11, %r11, %r14;\n"
    "  cvt.s64.s32 %rd8, %r7; shl.b64 %rd9, %rd8, 3; add.u64 %rd10, %rd1, %rd9;\n"
    "  ld.global.s64 %rd11, [%rd10];\n"
    "  mov.u64 %rd15, %rd14; add.s32 %r15, %r7, 1; setp.lt.s32 %p4, %r15, %r1;\n"
    "  @%p4 ld.global.s64 %rd15, [%rd10 + 8];\n"
    "  setp.le.u64 %p4, %rd15, %rd14; setp.le.and.u64 %p4, %rd11, %rd15, %p4;\n"
    "  sub.u64 %rd15, %rd15, %rd11; @!%p4 mov.u64 %rd15, 0;\n"
    "  cvt.s64.s32 %rd12, %r2; cvt.s64.s32 %rd13, %r8;\n"
    "  mov.f32 %f0, 0.0; mov.f32 %f3, 0.0; mov.f32 %f4, 0.0; mov.f32 %f5, 0.0;\n"
    "  mov.s32 %r12, %r10;\n"
    "L_LOOP:\n"
    "  setp.ge.s32 %p1, %r12, %r11; @%p1 bra L_DONE;\n"
    "  cvt.s64.s32 %rd5, %r12; shl.b64 %rd6, %rd5, 2; add.u64 %rd7, %rd2, %rd6;\n"
    "  ld.global.s32 %r13, [%rd7]; cvt.s64.s32 %rd5, %r13; setp.lt.u64 %p4, %rd5, %rd15;\n"
    "  add.s64 %rd5, %rd5, %rd11; setp.lt.u64 %p5, %rd5, %rd14; and.pred %p4, %p4, %p5; @!%p4 bra L_SKIP;\n"
    "  mad.lo.s64 %rd5, %rd5, %rd12, %rd13; shl.b64 %rd6, %rd5, 2; add.u64 %rd7, %rd0, %rd6;\n"
    "  ld.global.v4.f32 {%f1,%f6,%f7,%f8}, [%rd7];\n"
    "  add.f32 %f0, %f0, %f1; add.f32 %f3, %f3, %f6;\n"
    "  add.f32 %f4, %f4, %f7; add.f32 %f5, %f5, %f8;\n"
    "L_SKIP:\n"
    "  add.s32 %r12, %r12, 1; bra L_LOOP;\n"
    "L_DONE:\n"
    "  setp.ne.s32 %p2, %r5, 0; @!%p2 bra L_STORE;\n"
    "  sub.s32 %r12, %r11, %r10; setp.le.s32 %p3, %r12, 0; @%p3 bra L_STORE;\n"
    "  cvt.rn.f32.s32 %f2, %r12;\n"
    "  div.rn.f32 %f0, %f0, %f2; div.rn.f32 %f3, %f3, %f2;\n"
    "  div.rn.f32 %f4, %f4, %f2; div.rn.f32 %f5, %f5, %f2;\n"
    "L_STORE:\n"
    "  add.s32 %r12, %r7, %r4; cvt.s64.s32 %rd5, %r12; mul.wide.s32 %rd16, %r6, %r3; add.s64 %rd5, %rd5, %rd16;\n"
    "  mad.lo.s64 %rd5, %rd5, %rd12, %rd13;\n"
    "  shl.b64 %rd6, %rd5, 2; add.u64 %rd7, %rd4, %rd6;\n"
    "  st.global.v4.f32 [%rd7], {%f0,%f3,%f4,%f5};\n"
    "L_END: ret;\n"
    "}\n"
    /* Clear eight contiguous D=64 rows with per-lane vector stores. The
     * count can exceed capacity if malformed CSR bags overlap across tables. */
    ".visible .entry alien_tbe_bwd_zero_grads_d64(\n"
    "  .param .u64 p_active_grads, .param .u64 p_active_cnt, .param .u32 p_max_active\n"
    ")\n"
    ".reqntid 128\n"
    "{\n"
    "  .reg .pred %p; .reg .u32 %r<6>; .reg .u64 %rd<3>;\n"
    "  ld.param.u64 %rd0, [p_active_grads]; ld.param.u64 %rd1, [p_active_cnt];\n"
    "  ld.param.u32 %r5, [p_max_active]; ld.global.u32 %r0, [%rd1]; min.u32 %r0, %r0, %r5;\n"
    "  mov.u32 %r1, %ctaid.x; mov.u32 %r2, %tid.x;\n"
    "  shr.u32 %r3, %r2, 4; mad.lo.u32 %r4, %r1, 8, %r3;\n"
    "  setp.ge.u32 %p, %r4, %r0; @%p ret;\n"
    "  mul.wide.u32 %rd2, %r4, 256; add.u64 %rd2, %rd0, %rd2;\n"
    "  and.b32 %r2, %r2, 15; shl.b32 %r2, %r2, 4; cvt.u64.u32 %rd1, %r2; add.u64 %rd2, %rd2, %rd1;\n"
    "  st.global.v4.b32 [%rd2], {0,0,0,0}; ret;\n"
    "}\n"
    /* Vector D=64 update. Each half warp owns one independent row. */
    ".visible .entry alien_tbe_rowwise_adagrad_d64(\n"
    "  .param .u64 p_tables, .param .u64 p_row_acc, .param .u64 p_active_rows,\n"
    "  .param .u64 p_active_grads, .param .u64 p_active_cnt,\n"
    "  .param .u32 p_max_active, .param .f32 p_lr, .param .f32 p_eps\n"
    ")\n"
    ".reqntid 128\n"
    "{\n"
    "  .reg .pred %p<2>; .reg .u32 %r<8>, %u<4>; .reg .u64 %rd<10>;\n"
    "  .reg .f32 %f<13>; .reg .f64 %d<5>;\n"
    "  ld.param.u64 %rd0, [p_tables]; ld.param.u64 %rd1, [p_row_acc];\n"
    "  ld.param.u64 %rd2, [p_active_rows]; ld.param.u64 %rd3, [p_active_grads];\n"
    "  ld.param.u64 %rd4, [p_active_cnt]; ld.param.f32 %f0, [p_lr]; ld.param.f32 %f1, [p_eps];\n"
    "  ld.param.u32 %r7, [p_max_active]; ld.global.u32 %r0, [%rd4]; min.u32 %r0, %r0, %r7;\n"
    "  mov.u32 %r1, %ctaid.x; mov.u32 %r2, %tid.x;\n"
    "  shr.u32 %r3, %r2, 4; mad.lo.u32 %r4, %r1, 8, %r3;\n"
    "  setp.lt.u32 %p0, %r4, %r0; vote.sync.ballot.b32 %u1, %p0, 0xffffffff; @!%p0 ret;\n"
    "  and.b32 %r5, %r2, 15; mul.wide.u32 %rd5, %r5, 16;\n"
    "  mul.wide.u32 %rd6, %r4, 256; add.u64 %rd6, %rd6, %rd5; add.u64 %rd6, %rd3, %rd6;\n"
    "  ld.global.v4.f32 {%f2,%f3,%f4,%f5}, [%rd6];\n"
    "  cvt.f64.f32 %d0, %f2; mul.f64 %d0, %d0, %d0;\n"
    "  cvt.f64.f32 %d1, %f3; mul.f64 %d1, %d1, %d1;\n"
    "  cvt.f64.f32 %d2, %f4; mul.f64 %d2, %d2, %d2;\n"
    "  cvt.f64.f32 %d3, %f5; mul.f64 %d3, %d3, %d3;\n"
    RT_TBE_ADAGRAD_HALF_WARP("%d0")
    RT_TBE_ADAGRAD_HALF_WARP("%d1")
    RT_TBE_ADAGRAD_HALF_WARP("%d2")
    RT_TBE_ADAGRAD_HALF_WARP("%d3")
    "  mul.wide.u32 %rd7, %r4, 4; add.u64 %rd7, %rd2, %rd7; ld.global.u32 %r6, [%rd7];\n"
    "  setp.eq.u32 %p1, %r5, 0; mov.f32 %f7, 0.0; @!%p1 bra L_BROADCAST;\n"
    "  add.f64 %d0, %d0, %d2; add.f64 %d1, %d1, %d3; add.f64 %d0, %d0, %d1;\n"
    "  mul.f64 %d0, %d0, 0d3F90000000000000; cvt.rn.f32.f64 %f6, %d0;\n"
    "  mul.wide.u32 %rd8, %r6, 4; add.u64 %rd8, %rd1, %rd8;\n"
    "  ld.global.f32 %f7, [%rd8]; add.f32 %f7, %f7, %f6; st.global.f32 [%rd8], %f7;\n"
    "  sqrt.rn.f32 %f7, %f7; add.f32 %f7, %f7, %f1; div.rn.f32 %f7, %f0, %f7;\n"
    "L_BROADCAST:\n"
    "  mov.b32 %u0, %f7; shfl.sync.idx.b32 %u0, %u0, 0, 0x100f, %u1;\n"
    "  mov.b32 %f8, %u0; neg.f32 %f8, %f8;\n"
    "  mul.wide.u32 %rd9, %r6, 256; add.u64 %rd9, %rd9, %rd5; add.u64 %rd9, %rd0, %rd9;\n"
    "  ld.global.v4.f32 {%f9,%f10,%f11,%f12}, [%rd9];\n"
    "  fma.rn.f32 %f9, %f8, %f2, %f9; fma.rn.f32 %f10, %f8, %f3, %f10;\n"
    "  fma.rn.f32 %f11, %f8, %f4, %f11; fma.rn.f32 %f12, %f8, %f5, %f12;\n"
    "  st.global.v4.f32 [%rd9], {%f9,%f10,%f11,%f12}; ret;\n"
    "}\n";

static bool rt_cuda_ensure_recsys_mod(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.recsys_mod) return true;
    if (!st->is_cuda || !st->cu.loaded) {
        if (errcode) strcpy(errcode, "ERR_NO_CUDA");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "CUDA not initialized");
        return false;
    }
    CUmodule mod = NULL;
    const size_t scalar_len = sizeof(RT_CUDA_RECSYS_PTX) - 1;
    const size_t preamble_len = sizeof(RT_TBE_D64_PTX_PREAMBLE) - 1;
    const size_t vec_len = sizeof(RT_CUDA_TBE_D64_PTX) - preamble_len;
    char *ptx = malloc(scalar_len + vec_len);
    if (!ptx) {
        if (errcode) strcpy(errcode, "ERR_OOM");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "cannot assemble RecSys PTX module");
        return false;
    }
    memcpy(ptx, RT_CUDA_RECSYS_PTX, scalar_len);
    memcpy(ptx + scalar_len, RT_CUDA_TBE_D64_PTX + preamble_len, vec_len);
    CUresult r = st->cu.cuModuleLoadDataEx(&mod, ptx, 0, NULL, NULL);
    free(ptx);
    if (r != CUDA_SUCCESS || !mod) {
        if (errcode) strcpy(errcode, "ERR_CUDA");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "cuModuleLoadDataEx(recsys) failed: %d", r);
        return false;
    }
    bool ok = true;
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_tbe_fwd,          mod, "alien_tbe_fwd_f32") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_tbe_fwd_d64, mod, "alien_tbe_fwd_f32_d64") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_tbe_ht_clear,     mod, "alien_tbe_ht_clear") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_tbe_dedup_insert, mod, "alien_tbe_dedup_insert") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_tbe_dedup_lookup, mod, "alien_tbe_dedup_lookup") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_tbe_zero_grads,   mod, "alien_tbe_bwd_zero_grads") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_tbe_bwd_accum,    mod, "alien_tbe_bwd_accum") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_tbe_dedup_insert_det, mod, "alien_tbe_dedup_insert_det") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_tbe_dedup_link_det,   mod, "alien_tbe_dedup_link_det") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_tbe_bwd_accum_det,    mod, "alien_tbe_bwd_accum_det") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_tbe_adagrad_apply,mod, "alien_tbe_rowwise_adagrad_apply") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_tbe_zero_grads_d64, mod, "alien_tbe_bwd_zero_grads_d64") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_tbe_adagrad_d64, mod, "alien_tbe_rowwise_adagrad_d64") == CUDA_SUCCESS);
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

static unsigned int rt_next_pow2_u32(unsigned int x) {
    unsigned int p = 32u;
    while (p < x && p < 256u) p <<= 1u;
    return p;
}

/* Overflow-checked a*b*c for non-negative operands; -1 on overflow or negative input. */
static int64_t rt_rs_mul3(int64_t a, int64_t b, int64_t c) {
    int64_t t = 0;
    if (a < 0 || b < 0 || c < 0 || __builtin_mul_overflow(a, b, &t) || __builtin_mul_overflow(t, c, &t)) return -1;
    return t;
}

/* A RecSys operand must be a live CUDA slot of the kernel's dtype holding at least `need`
 * elements: the PTX kernels index raw device pointers with caller-supplied dims, so an
 * undersized or mistyped slot would read or write past its allocation on the GPU. */
static bool rt_rs_slot_ok(const RtSlot *s, RtDtype dt, int64_t need, const char *op, const char *what,
                          char *errcode, char *errbuf, size_t errsz) {
    if (s && s->is_cuda && s->dtype == dt && need >= 0 && s->numel >= need &&
        (!need || (s->dev_ptr && (uint64_t)need <= s->nbytes / rt_dtype_size(dt)))) return true;
    strcpy(errcode, "ERR_INVALID_ARG");
    snprintf(errbuf, errsz, "%s: operand %s must be a CUDA %s slot with >= %lld elements",
             op, what, dt == DT_F32 ? "f32" : (dt == DT_I32 ? "i32" : "i64"), (long long)need);
    return false;
}

static bool rt_rs_fail(const char *msg, char *errcode, char *errbuf, size_t errsz) {
    strcpy(errcode, "ERR_INVALID_ARG");
    snprintf(errbuf, errsz, "%s", msg);
    return false;
}

static bool rt_recsys_distinct(RtSlot *const *slots, size_t n) {
    for (size_t i = 0; i < n; ++i) {
        for (size_t j = 0; j < i; ++j) {
            if (slots[i] == slots[j] || slots[i]->dev_ptr == slots[j]->dev_ptr) return false;
        }
    }
    return true;
}

/* Shared TBE operand checks; yields the total table rows and the indices capacity the
 * kernels clamp bag offsets and per-table index ranges against. */
static bool rt_rs_tbe_check(const char *op, RtSlot *tables, RtSlot *row_offs, RtSlot *indices,
                            RtSlot *offsets, RtSlot *out, int32_t B, int32_t T, int32_t D, int32_t d_max,
                            int32_t out_F, int32_t out_f_off, uint64_t *total_rows, int32_t *nnz_cap,
                            char *errcode, char *errbuf, size_t errsz) {
    if (B <= 0 || T <= 0 || T > 65535 || D <= 0 || D > d_max || out_F <= 0 || out_f_off < 0 ||
        (int64_t)out_f_off + (int64_t)T > (int64_t)out_F) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "%s: bad dims (need B>0, 0<T<=65535, 0<D<=%d, 0<=out_f_off, out_f_off+T<=out_F)", op, d_max);
        return false;
    }
    int64_t bags = (int64_t)B * (int64_t)T;
    if (!rt_rs_slot_ok(tables, DT_F32, D, op, "tables", errcode, errbuf, errsz) ||
        !rt_rs_slot_ok(row_offs, DT_I64, T, op, "row_offs", errcode, errbuf, errsz) ||
        !rt_rs_slot_ok(indices, DT_I32, 0, op, "indices", errcode, errbuf, errsz) ||
        !rt_rs_slot_ok(offsets, DT_I32, bags + 1, op, "offsets", errcode, errbuf, errsz) ||
        !rt_rs_slot_ok(out, DT_F32, rt_rs_mul3(B, out_F, D), op, "out/dout", errcode, errbuf, errsz)) {
        return false;
    }
    if (tables->numel % D) return rt_rs_fail("TBE: partial table row", errcode, errbuf, errsz);
    if (indices->numel > (int64_t)INT32_MAX) return rt_rs_fail("TBE: indices must have <= 2^31-1 elements", errcode, errbuf, errsz);
    if (!rt_rs_slot_ok(tables, DT_F32, tables->numel, op, "tables", errcode, errbuf, errsz) ||
        !rt_rs_slot_ok(indices, DT_I32, indices->numel, op, "indices", errcode, errbuf, errsz)) return false;
    *total_rows = (uint64_t)(tables->numel / D);
    *nnz_cap = (int32_t)indices->numel;
    return true;
}

static bool rt_recsys_tbe_fwd(RtState *st, RtSlot *tables, RtSlot *row_offs,
                              RtSlot *indices, RtSlot *offsets, RtSlot *out,
                              int32_t B, int32_t T, int32_t D, int32_t out_F,
                              int32_t out_f_off, int32_t mode_mean,
                              char *errcode, char *errbuf, size_t errsz) {
    if (!rt_cuda_ensure_recsys_mod(st, errcode, errbuf, errsz)) return false;
    uint64_t total_rows = 0;
    int32_t nnz_cap = 0;
    if (!rt_rs_tbe_check("TBE_FWD", tables, row_offs, indices, offsets, out, B, T, D, 1024,
                         out_F, out_f_off, &total_rows, &nnz_cap, errcode, errbuf, errsz)) {
        return false;
    }
    /* After the operand checks, so two stale handles report the operand instead of an alias. */
    RtSlot *fwd_slots[] = { tables, out };
    if (!rt_recsys_distinct(fwd_slots, sizeof(fwd_slots) / sizeof(*fwd_slots))) {
        return rt_rs_fail("TBE_FWD: output aliases tables", errcode, errbuf, errsz);
    }
    CUdeviceptr p0 = tables->dev_ptr, p1 = row_offs->dev_ptr, p2 = indices->dev_ptr,
                p3 = offsets->dev_ptr, p4 = out->dev_ptr;
    if (((p0 | p2 | p3 | p4) & 3u) || (p1 & 7u)) {
        return rt_rs_fail("TBE_FWD: operands must be naturally aligned", errcode, errbuf, errsz);
    }
    void *params[13] = { &p0, &p1, &p2, &p3, &p4, &B, &T, &D, &out_F, &out_f_off, &mode_mean,
                         &total_rows, &nnz_cap };
    /* rt_rs_tbe_check bounded out_f_off + T by out_F. Both offsets are in
     * whole features, so at D=64 even an odd feature index preserves alignment. */
    const bool vector = D == 64 && B >= 8 && ((p0 | p4) & 15u) == 0;
    const unsigned int batch = (unsigned int)B;
    CUresult r = st->cu.cuLaunchKernel(vector ? st->cu.fn_tbe_fwd_d64 : st->cu.fn_tbe_fwd,
                                      vector ? (batch + 7u) / 8u : batch, (unsigned int)T, 1u,
                                      vector ? 128u : (unsigned int)D, 1u, 1u, 0, st->cu.stream, params, NULL);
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
    if (!rt_cuda_ensure_recsys_mod(st, errcode, errbuf, errsz)) return false;
    const char *op = "TBE_BWD_ADAGRAD";
    uint64_t total_rows = 0;
    int32_t nnz_cap = 0;
    if (!rt_rs_tbe_check(op, tables, row_offs, indices, offsets, dout, B, T, D, 256,
                         out_F, out_f_off, &total_rows, &nnz_cap, errcode, errbuf, errsz)) {
        return false;
    }
    /* Deterministic CSR reverse lookup still stores bag ordinals in s32. */
    if (st->deterministic && (int64_t)B * T >= INT32_MAX) {
        return rt_rs_fail("TBE_BWD_ADAGRAD: deterministic B*T must be < 2^31-1", errcode, errbuf, errsz);
    }
    /* Hash keys and active rows are 32-bit global row ids. */
    if (total_rows > (uint64_t)INT32_MAX) return rt_rs_fail("TBE_BWD_ADAGRAD: total table rows must be <= 2^31-1", errcode, errbuf, errsz);
    /* Unique active rows are bounded by min(nnz, total_rows). The open-addressing insert only
     * terminates while an empty bucket remains, and every active row needs an active_rows /
     * active_grads slot, so both capacities must cover that bound (else GPU hang / OOB write). */
    int64_t uniq = indices->numel < (int64_t)total_rows ? indices->numel : (int64_t)total_rows;
    if (ht_cap < 2 || (ht_cap & (ht_cap - 1)) != 0 || (int64_t)ht_cap <= uniq || max_active <= 0 || (int64_t)max_active < uniq) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "%s: need power-of-2 ht_cap > %lld and max_active >= %lld (min(nnz, total_rows))",
                 op, (long long)uniq, (long long)uniq);
        return false;
    }
    if (!rt_rs_slot_ok(row_acc, DT_F32, (int64_t)total_rows, op, "row_acc", errcode, errbuf, errsz) ||
        !rt_rs_slot_ok(ht_keys, DT_I32, ht_cap, op, "ht_keys", errcode, errbuf, errsz) ||
        !rt_rs_slot_ok(ht_slots, DT_I32, ht_cap, op, "ht_slots", errcode, errbuf, errsz) ||
        !rt_rs_slot_ok(active_rows, DT_I32, max_active, op, "active_rows", errcode, errbuf, errsz) ||
        !rt_rs_slot_ok(active_cnt, DT_I32, 1, op, "active_cnt", errcode, errbuf, errsz) ||
        !rt_rs_slot_ok(nnz_slot, DT_I32, indices->numel, op, "nnz_slot", errcode, errbuf, errsz) ||
        !rt_rs_slot_ok(active_grads, DT_F32, rt_rs_mul3(max_active, D, 1), op, "active_grads", errcode, errbuf, errsz)) {
        return false;
    }
    /* #168 also required finite coefficients (its parser rejected inf and nan; the current one
     * accepts both, and 1e39 rounds to inf): an infinite lr turns every touched row into inf/NaN. */
    if (!(lr >= 0.0f) || !(eps > 0.0f) || !isfinite(lr) || !isfinite(eps)) {
        return rt_rs_fail("TBE_BWD_ADAGRAD: need finite lr >= 0 and eps > 0", errcode, errbuf, errsz);
    }
    /* Hash/work buffers and input/output tensors have distinct roles across the five kernels. */
    RtSlot *slots[] = { tables, row_acc, row_offs, indices, offsets, dout, ht_keys, ht_slots,
                        active_rows, active_cnt, nnz_slot, active_grads };
    if (!rt_recsys_distinct(slots, sizeof(slots) / sizeof(*slots))) {
        return rt_rs_fail("TBE_BWD_ADAGRAD scratch or operand slots must be distinct", errcode, errbuf, errsz);
    }
    int32_t mask = ht_cap - 1;
    CUdeviceptr pt = tables->dev_ptr, pa = row_acc->dev_ptr, pro = row_offs->dev_ptr,
                pi = indices->dev_ptr, po = offsets->dev_ptr, pdo = dout->dev_ptr,
                phk = ht_keys->dev_ptr, phs = ht_slots->dev_ptr, par = active_rows->dev_ptr,
                pac = active_cnt->dev_ptr, pns = nnz_slot->dev_ptr, pag = active_grads->dev_ptr;
    if (((pt | pa | pi | po | pdo | phk | phs | par | pac | pns | pag) & 3u) || (pro & 7u)) {
        return rt_rs_fail("TBE_BWD_ADAGRAD: operands must be naturally aligned", errcode, errbuf, errsz);
    }
    unsigned int bag_blocks = rt_cuda_grid_1d((uint64_t)B * (uint64_t)T, 128u);
    CUresult r;
    /* 1. Clear hash table + active_cnt */
    {
        void *p[4] = { &phk, &phs, &pac, &ht_cap };
        unsigned int gx = rt_cuda_grid_1d((uint64_t)ht_cap, 256u);
        r = st->cu.cuLaunchKernel(st->cu.fn_tbe_ht_clear, gx, 1u, 1u, 256u, 1u, 1u, 0, st->cu.stream, p, NULL);
        if (r != CUDA_SUCCESS) goto fail;
        st->cuda_launches++;
    }
    /* Default: S8 fast path (slot lookup + atomic red.add accumulation). Deterministic mode
     * (ALIEN_ML_DETERMINISTIC=1 / SET_DETERMINISTIC 1): S16 linked occurrence lists summed per
     * active row in fixed CSR order, so CUDA Graph replays are bitwise identical. */
    const bool det = st->deterministic;
    const unsigned int active = (unsigned int)max_active;
    const bool vec_zero = D == 64 && active >= 8 && (pag & 15u) == 0;
    const bool vec_apply = vec_zero && (pt & 15u) == 0;
    const unsigned int vec_grid = (active + 7u) / 8u;
    /* 2. Pass 1: CAS-insert unique active global rows (deadlock-free, invalid indices skipped) */
    {
        /* Device-side caps (S7 follow-up): probe count <= ht_cap and active slot < max_active keep
         * malformed or overlapping offsets from hanging the probe or writing past active_rows. */
        void *p[13] = { &pro, &pi, &po, &phk, &phs, &par, &pac, &B, &T, &mask, &total_rows, &nnz_cap, &max_active };
        r = st->cu.cuLaunchKernel(det ? st->cu.fn_tbe_dedup_insert_det : st->cu.fn_tbe_dedup_insert,
                                  bag_blocks, 1u, 1u, 128u, 1u, 1u, 0, st->cu.stream, p, NULL);
        if (r != CUDA_SUCCESS) goto fail;
        st->cuda_launches++;
    }
    /* 3. Pass 2: the fast path looks up nnz_slot[k] (-1 for invalid indices); the deterministic
     * path links occurrence k into its row list (ht_slots = list heads, nnz_slot = next links),
     * claiming each k once from the -2 "unclaimed" state so overlapping bags cannot form cycles. */
    if (det && indices->numel > 0) {
        r = st->cu.cuMemsetD32Async(pns, 0xFFFFFFFEu, (size_t)indices->numel, st->cu.stream);
        if (r != CUDA_SUCCESS) goto fail;
    }
    {
        void *p[11] = { &pro, &pi, &po, &phk, &phs, &pns, &B, &T, &mask, &total_rows, &nnz_cap };
        r = st->cu.cuLaunchKernel(det ? st->cu.fn_tbe_dedup_link_det : st->cu.fn_tbe_dedup_lookup,
                                  bag_blocks, 1u, 1u, 128u, 1u, 1u, 0, st->cu.stream, p, NULL);
        if (r != CUDA_SUCCESS) goto fail;
        st->cuda_launches++;
    }
    if (det) {
        /* 4. Sum each active row in fixed CSR order (writes every active_grads row in full). */
        void *p[16] = { &pdo, &po, &pns, &pag, &phk, &phs, &par, &pac,
                        &B, &T, &D, &out_F, &out_f_off, &mode_mean, &mask, &nnz_cap };
        unsigned int bx = rt_next_pow2_u32((unsigned int)D);
        r = st->cu.cuLaunchKernel(st->cu.fn_tbe_bwd_accum_det, (unsigned int)max_active, 1u, 1u,
                                  bx, 1u, 1u, 0, st->cu.stream, p, NULL);
        if (r != CUDA_SUCCESS) goto fail;
        st->cuda_launches++;
    } else {
        /* 4a. Zero active_grads[0..active_cnt * D) */
        void *pz[3] = { &pag, &pac, vec_zero ? &max_active : &D };
        CUfunction zero = vec_zero ? st->cu.fn_tbe_zero_grads_d64 : st->cu.fn_tbe_zero_grads;
        r = st->cu.cuLaunchKernel(zero, vec_zero ? vec_grid : active, 1u, 1u,
                                  vec_zero ? 128u : (unsigned int)D, 1u, 1u, 0, st->cu.stream, pz, NULL);
        if (r != CUDA_SUCCESS) goto fail;
        st->cuda_launches++;
        /* 4b. Accumulate bag grads into active_grads */
        void *p[11] = { &pdo, &po, &pns, &pag, &B, &T, &D, &out_F, &out_f_off, &mode_mean, &nnz_cap };
        r = st->cu.cuLaunchKernel(st->cu.fn_tbe_bwd_accum, (unsigned int)B, (unsigned int)T, 1u,
                                  (unsigned int)D, 1u, 1u, 0, st->cu.stream, p, NULL);
        if (r != CUDA_SUCCESS) goto fail;
        st->cuda_launches++;
    }
    /* 5. Sparse active-row-only RowWiseAdagrad update */
    {
        void *p[8] = { &pt, &pa, &par, &pag, &pac, vec_apply ? &max_active : &D, &lr, &eps };
        CUfunction apply = vec_apply ? st->cu.fn_tbe_adagrad_d64 : st->cu.fn_tbe_adagrad_apply;
        unsigned int bx = vec_apply ? 128u : rt_next_pow2_u32((unsigned int)D);
        r = st->cu.cuLaunchKernel(apply, vec_apply ? vec_grid : active, 1u, 1u,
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
    if (!rt_cuda_ensure_recsys_mod(st, errcode, errbuf, errsz)) return false;
    const char *op = "DLRM_INTERACT_FWD";
    if (B <= 0 || F <= 0 || D <= 0 || P < 0 || out == all_f) {
        return rt_rs_fail("bad DLRM_INTERACT_FWD args", errcode, errbuf, errsz);
    }
    if (!rt_rs_slot_ok(all_f, DT_F32, rt_rs_mul3(B, F, D), op, "all_f", errcode, errbuf, errsz) ||
        !rt_rs_slot_ok(pair_i, DT_I32, P, op, "pair_i", errcode, errbuf, errsz) ||
        !rt_rs_slot_ok(pair_j, DT_I32, P, op, "pair_j", errcode, errbuf, errsz) ||
        !rt_rs_slot_ok(out, DT_F32, rt_rs_mul3(B, (int64_t)D + P, 1), op, "out", errcode, errbuf, errsz)) {
        return false;
    }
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
    if (!rt_cuda_ensure_recsys_mod(st, errcode, errbuf, errsz)) return false;
    const char *op = "DLRM_INTERACT_BWD";
    /* The backward kernel addresses dout with the full upper-triangular pair layout. */
    if (B <= 0 || F <= 0 || F > 65535 || D <= 0 || D > 1024 ||
        (int64_t)P < (int64_t)F * (F - 1) / 2 || d_all_f == all_f || d_all_f == dout) {
        return rt_rs_fail("bad DLRM_INTERACT_BWD args (need P >= F*(F-1)/2, D <= 1024)", errcode, errbuf, errsz);
    }
    if (!rt_rs_slot_ok(all_f, DT_F32, rt_rs_mul3(B, F, D), op, "all_f", errcode, errbuf, errsz) ||
        !rt_rs_slot_ok(dout, DT_F32, rt_rs_mul3(B, (int64_t)D + P, 1), op, "dout", errcode, errbuf, errsz) ||
        !rt_rs_slot_ok(d_all_f, DT_F32, rt_rs_mul3(B, F, D), op, "d_all_f", errcode, errbuf, errsz)) {
        return false;
    }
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
    if (!rt_cuda_ensure_recsys_mod(st, errcode, errbuf, errsz)) return false;
    const char *op = "BIAS_RELU_FWD";
    if (B <= 0 || C <= 0 || (B > 1 && out == bias)) return rt_rs_fail("bad BIAS_RELU_FWD args", errcode, errbuf, errsz);
    if (!rt_rs_slot_ok(x, DT_F32, rt_rs_mul3(B, C, 1), op, "x", errcode, errbuf, errsz) ||
        !rt_rs_slot_ok(bias, DT_F32, C, op, "bias", errcode, errbuf, errsz) ||
        !rt_rs_slot_ok(out, DT_F32, rt_rs_mul3(B, C, 1), op, "out", errcode, errbuf, errsz)) {
        return false;
    }
    CUdeviceptr p0 = x->dev_ptr, p1 = bias->dev_ptr, p2 = out->dev_ptr;
    void *params[6] = { &p0, &p1, &p2, &B, &C, &do_relu };
    unsigned int gx = rt_cuda_grid_1d((uint64_t)B * (uint64_t)C, 256u);
    CUresult r = st->cu.cuLaunchKernel(st->cu.fn_bias_relu_fwd, gx, 1u, 1u, 256u, 1u, 1u, 0, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) { strcpy(errcode, "ERR_CUDA"); snprintf(errbuf, errsz, "BIAS_RELU_FWD failed: %d", r); return false; }
    st->cuda_launches++;
    return true;
}

static bool rt_recsys_relu_bias_bwd(RtState *st, RtSlot *y, RtSlot *dy, RtSlot *dx, RtSlot *dbias,
                                    int32_t B, int32_t C, int32_t do_relu,
                                    char *errcode, char *errbuf, size_t errsz) {
    if (!rt_cuda_ensure_recsys_mod(st, errcode, errbuf, errsz)) return false;
    const char *op = "RELU_BIAS_BWD";
    if (B <= 0 || C <= 0 || dbias == dy || dbias == dx || (do_relu && dbias == y)) {
        return rt_rs_fail("bad RELU_BIAS_BWD args", errcode, errbuf, errsz);
    }
    int64_t bc = rt_rs_mul3(B, C, 1);
    if (!rt_rs_slot_ok(y, DT_F32, do_relu ? bc : 0, op, "y", errcode, errbuf, errsz) ||
        !rt_rs_slot_ok(dy, DT_F32, bc, op, "dy", errcode, errbuf, errsz) ||
        !rt_rs_slot_ok(dx, DT_F32, bc, op, "dx", errcode, errbuf, errsz) ||
        !rt_rs_slot_ok(dbias, DT_F32, C, op, "dbias", errcode, errbuf, errsz)) {
        return false;
    }
    CUdeviceptr p0 = y->dev_ptr, p1 = dy->dev_ptr, p2 = dx->dev_ptr, p3 = dbias->dev_ptr;
    unsigned int gx = rt_cuda_grid_1d((uint64_t)C, 32u);
    unsigned int gy = 1u;
    int32_t use_atomic = 0;
    /* The grid.y batch split accumulates dbias with atomics; deterministic mode keeps one
     * block row per column tile so the reduction order is fixed. */
    if (B > 64 && !st->deterministic) {
        gy = rt_cuda_grid_1d((uint64_t)B, 64u);
        if (gy > 16u) gy = 16u;
        if (gy > 1u) {
            if (st->cu.cuMemsetD32Async(dbias->dev_ptr, 0, (size_t)C, st->cu.stream) != CUDA_SUCCESS) {
                strcpy(errcode, "ERR_CUDA"); snprintf(errbuf, errsz, "RELU_BIAS_BWD zero dbias failed"); return false;
            }
            use_atomic = 1;
        }
    }
    void *params[8] = { &p0, &p1, &p2, &p3, &B, &C, &do_relu, &use_atomic };
    CUresult r = st->cu.cuLaunchKernel(st->cu.fn_relu_bias_bwd, gx, gy, 1u,
                                       32u, 8u, 1u, 0, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) { strcpy(errcode, "ERR_CUDA"); snprintf(errbuf, errsz, "RELU_BIAS_BWD failed: %d", r); return false; }
    st->cuda_launches++;
    return true;
}

static unsigned int rt_recsys_loss_block_size(int32_t batch) {
    if (batch > 512) return 1024u;
    if (batch > 256) return 512u;
    return rt_next_pow2_u32((unsigned int)batch);
}

static bool rt_recsys_bce_fwd_bwd(RtState *st, RtSlot *logits, RtSlot *labels,
                                  RtSlot *dlogits, RtSlot *loss_out,
                                  int32_t B, float pos_weight,
                                  char *errcode, char *errbuf, size_t errsz) {
    if (!rt_cuda_ensure_recsys_mod(st, errcode, errbuf, errsz)) return false;
    const char *op = "BCE_FWD_BWD";
    /* A non-finite weight turns every label-0 term into inf * 0 = NaN (#168 rejected it). */
    if (B <= 0 || !(pos_weight >= 0.0f) || !isfinite(pos_weight) ||
        loss_out == logits || loss_out == labels || loss_out == dlogits) {
        return rt_rs_fail("bad BCE_FWD_BWD args", errcode, errbuf, errsz);
    }
    if (!rt_rs_slot_ok(logits, DT_F32, B, op, "logits", errcode, errbuf, errsz) ||
        !rt_rs_slot_ok(labels, DT_F32, B, op, "labels", errcode, errbuf, errsz) ||
        !rt_rs_slot_ok(dlogits, DT_F32, B, op, "dlogits", errcode, errbuf, errsz) ||
        !rt_rs_slot_ok(loss_out, DT_F32, 1, op, "loss_out", errcode, errbuf, errsz)) {
        return false;
    }
    CUdeviceptr p0 = logits->dev_ptr, p1 = labels->dev_ptr, p2 = dlogits->dev_ptr, p3 = loss_out->dev_ptr;
    void *params[6] = { &p0, &p1, &p2, &p3, &B, &pos_weight };
    unsigned int bx = rt_recsys_loss_block_size(B);
    CUresult r = st->cu.cuLaunchKernel(st->cu.fn_bce_fwd_bwd, 1u, 1u, 1u, bx, 1u, 1u, 0, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) { strcpy(errcode, "ERR_CUDA"); snprintf(errbuf, errsz, "BCE_FWD_BWD failed: %d", r); return false; }
    st->cuda_launches++;
    return true;
}

static bool rt_recsys_hinge_fwd_bwd(RtState *st, RtSlot *logits, RtSlot *labels, RtSlot *sess_ids,
                                    RtSlot *dlogits, RtSlot *loss_out,
                                    int32_t B, float inv_pairs,
                                    char *errcode, char *errbuf, size_t errsz) {
    if (!rt_cuda_ensure_recsys_mod(st, errcode, errbuf, errsz)) return false;
    const char *op = "HINGE_FWD_BWD";
    /* Each sample scans logits and labels for its partners while updating dlogits. */
    if (B <= 0 || !(inv_pairs >= 0.0f) || loss_out == logits || loss_out == labels ||
        loss_out == dlogits || dlogits == logits || dlogits == labels) {
        return rt_rs_fail("bad HINGE_FWD_BWD args", errcode, errbuf, errsz);
    }
    if (!rt_rs_slot_ok(logits, DT_F32, B, op, "logits", errcode, errbuf, errsz) ||
        !rt_rs_slot_ok(labels, DT_F32, B, op, "labels", errcode, errbuf, errsz) ||
        !rt_rs_slot_ok(sess_ids, DT_I32, B, op, "sess_ids", errcode, errbuf, errsz) ||
        !rt_rs_slot_ok(dlogits, DT_F32, B, op, "dlogits", errcode, errbuf, errsz) ||
        !rt_rs_slot_ok(loss_out, DT_F32, 1, op, "loss_out", errcode, errbuf, errsz)) {
        return false;
    }
    CUdeviceptr p0 = logits->dev_ptr, p1 = labels->dev_ptr, p2 = sess_ids->dev_ptr,
                p3 = dlogits->dev_ptr, p4 = loss_out->dev_ptr;
    void *params[7] = { &p0, &p1, &p2, &p3, &p4, &B, &inv_pairs };
    unsigned int bx = rt_recsys_loss_block_size(B);
    CUresult r = st->cu.cuLaunchKernel(st->cu.fn_hinge_fwd_bwd, 1u, 1u, 1u, bx, 1u, 1u, 0, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) { strcpy(errcode, "ERR_CUDA"); snprintf(errbuf, errsz, "HINGE_FWD_BWD failed: %d", r); return false; }
    st->cuda_launches++;
    return true;
}

static bool rt_recsys_adam_advance(RtState *st, RtSlot *step_buf, float beta1, float beta2,
                                   char *errcode, char *errbuf, size_t errsz) {
    if (!rt_cuda_ensure_recsys_mod(st, errcode, errbuf, errsz)) return false;
    if (!rt_rs_slot_ok(step_buf, DT_F32, 4, "ADAM_ADVANCE", "step_buf", errcode, errbuf, errsz)) return false;
    if (!(beta1 >= 0.0f && beta1 < 1.0f && beta2 >= 0.0f && beta2 < 1.0f)) {
        strcpy(errcode, "ERR_INVALID_ARG"); snprintf(errbuf, errsz, "bad ADAM_ADVANCE args"); return false;
    }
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
    if (!rt_cuda_ensure_recsys_mod(st, errcode, errbuf, errsz)) return false;
    const char *op = "ADAM_STEP";
    if (!param || !rt_rs_slot_ok(param, DT_F32, param->numel, op, "param", errcode, errbuf, errsz)) return false;
    if (!rt_rs_slot_ok(grad, DT_F32, param->numel, op, "grad", errcode, errbuf, errsz) ||
        !rt_rs_slot_ok(m, DT_F32, param->numel, op, "m", errcode, errbuf, errsz) ||
        !rt_rs_slot_ok(v, DT_F32, param->numel, op, "v", errcode, errbuf, errsz) ||
        !rt_rs_slot_ok(step_buf, DT_F32, 4, op, "step_buf", errcode, errbuf, errsz)) {
        return false;
    }
    /* Check scalar args and aliases only after operand validation so a bad step_buf retains its diagnostic.
     * As in #168, the coefficients must be finite and grad, m and v must have exactly param's numel. */
    if (!(lr >= 0.0f) || !(eps > 0.0f) || !(wd >= 0.0f) || !isfinite(lr) || !isfinite(eps) || !isfinite(wd) ||
        !(beta1 >= 0.0f && beta1 < 1.0f && beta2 >= 0.0f && beta2 < 1.0f)) {
        return rt_rs_fail("bad ADAM_STEP args", errcode, errbuf, errsz);
    }
    if (grad->numel != param->numel || m->numel != param->numel || v->numel != param->numel) {
        return rt_rs_fail("ADAM_STEP: grad, m and v must have param's element count", errcode, errbuf, errsz);
    }
    RtSlot *slots[] = { param, grad, m, v, step_buf };
    if (!rt_recsys_distinct(slots, sizeof(slots) / sizeof(*slots))) {
        return rt_rs_fail("ADAM_STEP slots must be distinct", errcode, errbuf, errsz);
    }
    if (param->numel == 0) return true;
    uint64_t n = (uint64_t)param->numel;
    CUdeviceptr p0 = param->dev_ptr, p1 = grad->dev_ptr, p2 = m->dev_ptr, p3 = v->dev_ptr, p4 = step_buf->dev_ptr;
    void *params[12] = { &p0, &p1, &p2, &p3, &p4, &n, &lr, &beta1, &beta2, &eps, &wd, &coupled };
    unsigned int gx = rt_cuda_grid_1d_capped(n, 256u);
    CUresult r = st->cu.cuLaunchKernel(st->cu.fn_adam_step, gx, 1u, 1u, 256u, 1u, 1u, 0, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) { strcpy(errcode, "ERR_CUDA"); snprintf(errbuf, errsz, "ADAM_STEP failed: %d", r); return false; }
    st->cuda_launches++;
    return true;
}

static bool rt_recsys_copy_slice(RtState *st, bool to_3d, RtSlot *src, RtSlot *dst,
                                 int32_t B, int32_t F, int32_t D, int32_t fidx,
                                 char *errcode, char *errbuf, size_t errsz) {
    if (!rt_cuda_ensure_recsys_mod(st, errcode, errbuf, errsz)) return false;
    const char *op = to_3d ? "COPY_2D_TO_3D" : "COPY_3D_TO_2D";
    if (B <= 0 || F <= 0 || D <= 0 || fidx < 0 || fidx >= F || (F > 1 && src == dst)) return rt_rs_fail("bad COPY_SLICE args", errcode, errbuf, errsz);
    int64_t n2 = rt_rs_mul3(B, D, 1), n3 = rt_rs_mul3(B, F, D);
    if (!rt_rs_slot_ok(src, DT_F32, to_3d ? n2 : n3, op, "src", errcode, errbuf, errsz) ||
        !rt_rs_slot_ok(dst, DT_F32, to_3d ? n3 : n2, op, "dst", errcode, errbuf, errsz)) {
        return false;
    }
    if (src == dst || src->dev_ptr == dst->dev_ptr) {
        return rt_rs_fail("COPY_SLICE src and dst must be distinct", errcode, errbuf, errsz);
    }
    CUfunction fn = to_3d ? st->cu.fn_copy_2d_to_3d : st->cu.fn_copy_3d_to_2d;
    CUdeviceptr p0 = src->dev_ptr, p1 = dst->dev_ptr;
    void *params[6] = { &p0, &p1, &B, &F, &D, &fidx };
    unsigned int gx = rt_cuda_grid_1d((uint64_t)n2, 256u);
    CUresult r = st->cu.cuLaunchKernel(fn, gx, 1u, 1u, 256u, 1u, 1u, 0, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) { strcpy(errcode, "ERR_CUDA"); snprintf(errbuf, errsz, "COPY_SLICE failed: %d", r); return false; }
    st->cuda_launches++;
    return true;
}

/* dst[b, doff + c] = scale * src[b, soff + c] for c < w over B rows with row strides ss / ds. */
static bool rt_recsys_copy_2d_slice(RtState *st, RtSlot *src, RtSlot *dst, int32_t B, int32_t ss, int32_t so,
                                    int32_t ds, int32_t doff, int32_t w, float scale, bool scaled,
                                    char *errcode, char *errbuf, size_t errsz) {
    if (!rt_cuda_ensure_recsys_mod(st, errcode, errbuf, errsz)) return false;
    const char *op = "COPY_2D_SLICE";
    /* Overlapping destination rows (B > 1, ds < w) are deterministic only for an unscaled copy with
     * matching row strides, where every writer of a dst element stores the same src element
     * (ss == ds == 0 broadcasts one row); #168's ds >= doff + w rejected every overlap. */
    if (B <= 0 || w <= 0 || ss < 0 || so < 0 || ds < 0 || doff < 0 || !isfinite(scale) ||
        (int64_t)so + w > INT32_MAX || (int64_t)doff + w > INT32_MAX ||
        (!scaled && B > 1 && ds < w && ss != ds) ||
        (!scaled && src && dst && (src == dst || src->dev_ptr == dst->dev_ptr)) ||
        (scaled && ((B > 1 && ds < w) || (src && dst && (src == dst || src->dev_ptr == dst->dev_ptr) && (ss != ds || so != doff))))) {
        return rt_rs_fail("bad COPY_2D_SLICE args", errcode, errbuf, errsz);
    }
    int64_t sneed = rt_rs_mul3(B - 1, ss, 1), dneed = rt_rs_mul3(B - 1, ds, 1);
    if (!rt_rs_slot_ok(src, DT_F32, sneed < 0 ? -1 : sneed + so + w, op, "src", errcode, errbuf, errsz) ||
        !rt_rs_slot_ok(dst, DT_F32, dneed < 0 ? -1 : dneed + doff + w, op, "dst", errcode, errbuf, errsz)) {
        return false;
    }
    CUdeviceptr p0 = src->dev_ptr, p1 = dst->dev_ptr;
    void *params[9] = { &p0, &p1, &B, &ss, &so, &ds, &doff, &w, &scale };
    unsigned int gx = rt_cuda_grid_1d((uint64_t)B * (uint64_t)w, 256u);
    CUresult r = st->cu.cuLaunchKernel(st->cu.fn_copy_2d_slice, gx, 1u, 1u, 256u, 1u, 1u, 0, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) { strcpy(errcode, "ERR_CUDA"); snprintf(errbuf, errsz, "COPY_2D_SLICE failed: %d", r); return false; }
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
    double v = strtod(s, &end);
    if (!end || *end != '\0') return false;
    *out = (float)v;
    return true;
}

static int rt_cuda_ext_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                char *payload, size_t payload_sz,
                                char *errcode, char *errbuf, size_t errsz) {
    payload[0] = '\0';
    if (strcmp(verb, "CGRAPH_BEGIN") == 0) {
        int pg_id = -1;
        if (ntoks == 4) {
            if (!rt_parse_int(toks[3], &pg_id) || pg_id < 0) {
                strcpy(errcode, "ERR_PARSE"); snprintf(errbuf, errsz, "CGRAPH_BEGIN expects optional pg_id"); return -1;
            }
        } else if (ntoks != 3) {
            strcpy(errcode, "ERR_PARSE"); snprintf(errbuf, errsz, "CGRAPH_BEGIN takes 0 or 1 args"); return -1;
        }
        return rt_cgraph_begin_decl(st, pg_id, errcode, errbuf, errsz) ? 1 : -1;
    }
    if (strcmp(verb, "CGRAPH_END") == 0) {
        if (ntoks != 3) { strcpy(errcode, "ERR_PARSE"); snprintf(errbuf, errsz, "CGRAPH_END takes no args"); return -1; }
        int gid = rt_cgraph_end(st, errcode, errbuf, errsz);
        if (gid < 0) return -1;
        snprintf(payload, payload_sz, "%d", gid);
        return 1;
    }
    if (strcmp(verb, "CGRAPH_RUN") == 0 || strcmp(verb, "CGRAPH_RUN_MANY") == 0) {
        bool many = (strcmp(verb, "CGRAPH_RUN_MANY") == 0);
        int gid = 0, do_sync = 1, repeat = 1;
        if (ntoks < 4 || ntoks > 6 || !rt_parse_int(toks[3], &gid)) {
            strcpy(errcode, "ERR_PARSE"); snprintf(errbuf, errsz, "CGRAPH_RUN expects gid [sync] [repeat]"); return -1;
        }
        if (ntoks >= 5 && (!rt_parse_int(toks[4], &do_sync) || (do_sync != 0 && do_sync != 1))) {
            strcpy(errcode, "ERR_PARSE"); snprintf(errbuf, errsz, "CGRAPH_RUN sync must be 0 or 1"); return -1;
        }
        if (ntoks >= 6 && !rt_parse_int(toks[5], &repeat)) { strcpy(errcode, "ERR_PARSE"); return -1; }
        if (!rt_p2p_ar_check_poison(st, errcode, errbuf, errsz)) return -1;
        if (!rt_dma_cap_check_poison(st, -1, errcode, errbuf, errsz)) return -1;
        if (!rt_p2p_ar_order_before_graph(st, st->cu.stream, errcode, errbuf, errsz)) return -1;
        if (!rt_cgraph_run(st, gid, do_sync != 0, repeat, !many, errcode, errbuf, errsz)) return -1;
        if (do_sync != 0) rt_p2p_ar_on_stream_sync(st->cu.stream);
        if (!rt_dma_cap_check_poison(st, -1, errcode, errbuf, errsz)) return -1;
        return rt_p2p_ar_check_poison(st, errcode, errbuf, errsz) ? 1 : -1;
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
        if (sc && ((sa && (sc == sa || sc->dev_ptr == sa->dev_ptr)) ||
                   (sb && (sc == sb || sc->dev_ptr == sb->dev_ptr))) && M > 0 && N > 0 && K > 0) {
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
        if (sc && ((sa && (sc == sa || sc->dev_ptr == sa->dev_ptr)) ||
                   (sb && (sc == sb || sc->dev_ptr == sb->dev_ptr))) && B > 0 && M > 0 && N > 0 && K > 0) {
            strcpy(errcode, "ERR_INVALID_ARG"); snprintf(errbuf, errsz, "BMM output aliases input"); return -1;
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
        float scale = 1.0f;
        if ((ntoks != 11 && ntoks != 12) || !rt_parse_int(toks[5], &B) || !rt_parse_int(toks[6], &ss) ||
            !rt_parse_int(toks[7], &so) || !rt_parse_int(toks[8], &ds) ||
            !rt_parse_int(toks[9], &doff) || !rt_parse_int(toks[10], &w) ||
            (ntoks == 12 && (!rt_ext_parse_f32(toks[11], &scale) || !isfinite(scale)))) {
            strcpy(errcode, "ERR_PARSE"); return -1;
        }
        return rt_recsys_copy_2d_slice(st, rt_ext_slot(st, toks[3]), rt_ext_slot(st, toks[4]),
                                       B, ss, so, ds, doff, w, scale, ntoks == 12, errcode, errbuf, errsz) ? 1 : -1;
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
