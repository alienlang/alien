#ifndef ALIEN_ML_RT_CUDA_8GPU_SCALE_H
#define ALIEN_ML_RT_CUDA_8GPU_SCALE_H

/* -------------------------------------------------------------------------
 * 8-GPU Scale Extensions for alien-ml-rt:
 *   1. Built-in PTX 7.0 kernels (64-bit addressing, 0 spills sm_80/sm_90):
 *      - RING_ATTN_MERGE:       online-softmax accumulation (f32 / bf16 block -> f32 acc)
 *      - RING_ATTN_LSE_TO_NORM: converts global LSE -> FlashAttention-2 norm contract
 *      - RING_ATTN_SLICE_SEQ:   [BH, S_src, D] <-> [BH, S_dst, D] sequence slice copy
 *      - SCALE8_ADD_INPLACE:    dst += src (f32 or bf16, 64-bit indexed)
 *   2. NCCL_RING_EXCHANGE_ASYNC:
 *      - Non-blocking grouped P2P ring send/recv of 1..4 tensor pairs on pg's comm lane
 *        with wait_eid / done_eid event synchronization and full lane-audit tracking.
 *   3. N-Rank MoE Expert Parallelism (1 <= W <= 16):
 *      - MOE_EP_N_FORWARD: general N-rank EP forward (1..16 GPUs)
 *      - MOE_EP_N_FWD_BWD: general N-rank EP forward + backward with optional
 *        2-chunk pipelined async NCCL_ALLTOALL_ASYNC compute/comm overlap!
 * ------------------------------------------------------------------------- */

#include "rt_common.h"

#define RT_SCALE8_EP_MAX_WORLD 16
#define RT_SCALE8_RING_MAX_PAIRS 4

static const char RT_CUDA_8GPU_SCALE_PTX[] =
    ".version 7.0\n"
    ".target sm_80\n"
    ".address_size 64\n"
    "\n"
    /* 1. Online-softmax merge: (o_acc f32, lse_acc f32) <- merge(o_blk f32, lse_blk f32) */
    ".visible .entry scale8_ring_merge_f32(\n"
    "  .param .u64 p_o_acc,\n"
    "  .param .u64 p_lse_acc,\n"
    "  .param .u64 p_o_blk,\n"
    "  .param .u64 p_lse_blk,\n"
    "  .param .u64 p_rows,\n"
    "  .param .u32 p_D\n"
    ") {\n"
    "  .reg .pred %p<5>;\n"
    "  .reg .u32 %r<6>;\n"
    "  .reg .u64 %rd<16>;\n"
    "  .reg .f32 %f<14>;\n"
    "  ld.param.u64 %rd0, [p_o_acc];\n"
    "  ld.param.u64 %rd1, [p_lse_acc];\n"
    "  ld.param.u64 %rd2, [p_o_blk];\n"
    "  ld.param.u64 %rd3, [p_lse_blk];\n"
    "  ld.param.u64 %rd4, [p_rows];\n"
    "  ld.param.u32 %r0, [p_D];\n"
    "  mov.u32 %r1, %tid.x;\n"
    "  mov.u32 %r2, %ntid.x;\n"
    "  mov.u32 %r3, %ctaid.x;\n"
    "  mov.u32 %r4, %nctaid.x;\n"
    "  cvt.u64.u32 %rd5, %r3;\n"          /* row = ctaid.x */
    "  cvt.u64.u32 %rd6, %r4;\n"          /* row_stride = nctaid.x */
    "  cvt.u64.u32 %rd7, %r0;\n"          /* D64 */
    "L_ROW_F32:\n"
    "  setp.ge.u64 %p0, %rd5, %rd4;\n"
    "  @%p0 bra L_END_F32;\n"
    "  shl.b64 %rd8, %rd5, 2;\n"
    "  add.u64 %rd9, %rd1, %rd8;\n"       /* &lse_acc[row] */
    "  add.u64 %rd10, %rd3, %rd8;\n"      /* &lse_blk[row] */
    "  ld.global.f32 %f0, [%rd9];\n"      /* a = lse_acc[row] */
    "  ld.global.f32 %f1, [%rd10];\n"     /* b = lse_blk[row] */
    "  setp.le.f32 %p1, %f1, 0fF1C9F2C9;\n" /* b <= -1e30 -> dead */
    "  @%p1 bra L_NEXT_F32;\n"
    "  mul.lo.u64 %rd11, %rd5, %rd7;\n"   /* row * D */
    "  shl.b64 %rd11, %rd11, 2;\n"        /* row * D * 4 */
    "  add.u64 %rd12, %rd0, %rd11;\n"     /* &o_acc[row, 0] */
    "  add.u64 %rd13, %rd2, %rd11;\n"     /* &o_blk[row, 0] */
    "  setp.le.f32 %p2, %f0, 0fF1C9F2C9;\n" /* a <= -1e30 -> first valid block */
    "  @%p2 bra L_COPY_F32;\n"
    "  max.f32 %f2, %f0, %f1;\n"          /* m = max(a, b) */
    "  sub.rn.f32 %f3, %f0, %f2;\n"
    "  mul.rn.f32 %f3, %f3, 0f3FB8AA3B;\n" /* (a - m) * log2(e) */
    "  ex2.approx.f32 %f4, %f3;\n"        /* wa = exp(a - m) */
    "  sub.rn.f32 %f5, %f1, %f2;\n"
    "  mul.rn.f32 %f5, %f5, 0f3FB8AA3B;\n" /* (b - m) * log2(e) */
    "  ex2.approx.f32 %f6, %f5;\n"        /* wb = exp(b - m) */
    "  add.rn.f32 %f7, %f4, %f6;\n"       /* den = wa + wb */
    "  rcp.rn.f32 %f8, %f7;\n"            /* inv = 1 / den */
    "  mul.rn.f32 %f9, %f4, %f8;\n"       /* sa = wa / den */
    "  mul.rn.f32 %f10, %f6, %f8;\n"      /* sb = wb / den */
    "  mov.u32 %r5, %r1;\n"
    "L_D_F32:\n"
    "  setp.ge.u32 %p3, %r5, %r0;\n"
    "  @%p3 bra L_UPD_F32;\n"
    "  cvt.u64.u32 %rd14, %r5;\n"
    "  shl.b64 %rd14, %rd14, 2;\n"
    "  add.u64 %rd15, %rd12, %rd14;\n"
    "  ld.global.f32 %f11, [%rd15];\n"
    "  add.u64 %rd14, %rd13, %rd14;\n"
    "  ld.global.f32 %f12, [%rd14];\n"
    "  mul.rn.f32 %f12, %f12, %f10;\n"
    "  fma.rn.f32 %f11, %f11, %f9, %f12;\n"
    "  st.global.f32 [%rd15], %f11;\n"
    "  add.u32 %r5, %r5, %r2;\n"
    "  bra L_D_F32;\n"
    "L_UPD_F32:\n"
    "  bar.sync 0;\n"
    "  setp.eq.u32 %p4, %r1, 0;\n"
    "  @!%p4 bra L_NEXT_F32;\n"
    "  lg2.approx.f32 %f13, %f7;\n"
    "  mul.rn.f32 %f13, %f13, 0f3F317218;\n" /* log2(den) * ln(2) */
    "  add.rn.f32 %f13, %f2, %f13;\n"
    "  st.global.f32 [%rd9], %f13;\n"
    "  bra L_NEXT_F32;\n"
    "L_COPY_F32:\n"
    "  mov.u32 %r5, %r1;\n"
    "L_CD_F32:\n"
    "  setp.ge.u32 %p3, %r5, %r0;\n"
    "  @%p3 bra L_CUPD_F32;\n"
    "  cvt.u64.u32 %rd14, %r5;\n"
    "  shl.b64 %rd14, %rd14, 2;\n"
    "  add.u64 %rd15, %rd13, %rd14;\n"
    "  ld.global.f32 %f11, [%rd15];\n"
    "  add.u64 %rd14, %rd12, %rd14;\n"
    "  st.global.f32 [%rd14], %f11;\n"
    "  add.u32 %r5, %r5, %r2;\n"
    "  bra L_CD_F32;\n"
    "L_CUPD_F32:\n"
    "  bar.sync 0;\n"
    "  setp.eq.u32 %p4, %r1, 0;\n"
    "  @%p4 st.global.f32 [%rd9], %f1;\n"
    "L_NEXT_F32:\n"
    "  bar.sync 0;\n"
    "  add.u64 %rd5, %rd5, %rd6;\n"
    "  bra L_ROW_F32;\n"
    "L_END_F32:\n"
    "  ret;\n"
    "}\n"
    "\n"
    /* 2. Online-softmax merge: (o_acc f32, lse_acc f32) <- merge(o_blk bf16, lse_blk f32) */
    ".visible .entry scale8_ring_merge_bf16(\n"
    "  .param .u64 p_o_acc,\n"
    "  .param .u64 p_lse_acc,\n"
    "  .param .u64 p_o_blk,\n"
    "  .param .u64 p_lse_blk,\n"
    "  .param .u64 p_rows,\n"
    "  .param .u32 p_D\n"
    ") {\n"
    "  .reg .pred %p<5>;\n"
    "  .reg .u16 %h<2>;\n"
    "  .reg .u32 %r<8>;\n"
    "  .reg .u64 %rd<16>;\n"
    "  .reg .f32 %f<14>;\n"
    "  ld.param.u64 %rd0, [p_o_acc];\n"
    "  ld.param.u64 %rd1, [p_lse_acc];\n"
    "  ld.param.u64 %rd2, [p_o_blk];\n"
    "  ld.param.u64 %rd3, [p_lse_blk];\n"
    "  ld.param.u64 %rd4, [p_rows];\n"
    "  ld.param.u32 %r0, [p_D];\n"
    "  mov.u32 %r1, %tid.x;\n"
    "  mov.u32 %r2, %ntid.x;\n"
    "  mov.u32 %r3, %ctaid.x;\n"
    "  mov.u32 %r4, %nctaid.x;\n"
    "  cvt.u64.u32 %rd5, %r3;\n"
    "  cvt.u64.u32 %rd6, %r4;\n"
    "  cvt.u64.u32 %rd7, %r0;\n"
    "L_ROW_BF16:\n"
    "  setp.ge.u64 %p0, %rd5, %rd4;\n"
    "  @%p0 bra L_END_BF16;\n"
    "  shl.b64 %rd8, %rd5, 2;\n"
    "  add.u64 %rd9, %rd1, %rd8;\n"
    "  add.u64 %rd10, %rd3, %rd8;\n"
    "  ld.global.f32 %f0, [%rd9];\n"
    "  ld.global.f32 %f1, [%rd10];\n"
    "  setp.le.f32 %p1, %f1, 0fF1C9F2C9;\n"
    "  @%p1 bra L_NEXT_BF16;\n"
    "  mul.lo.u64 %rd11, %rd5, %rd7;\n"   /* row * D */
    "  shl.b64 %rd12, %rd11, 2;\n"
    "  add.u64 %rd12, %rd0, %rd12;\n"     /* &o_acc[row, 0] (f32) */
    "  shl.b64 %rd13, %rd11, 1;\n"
    "  add.u64 %rd13, %rd2, %rd13;\n"     /* &o_blk[row, 0] (bf16) */
    "  setp.le.f32 %p2, %f0, 0fF1C9F2C9;\n"
    "  @%p2 bra L_COPY_BF16;\n"
    "  max.f32 %f2, %f0, %f1;\n"
    "  sub.rn.f32 %f3, %f0, %f2;\n"
    "  mul.rn.f32 %f3, %f3, 0f3FB8AA3B;\n"
    "  ex2.approx.f32 %f4, %f3;\n"
    "  sub.rn.f32 %f5, %f1, %f2;\n"
    "  mul.rn.f32 %f5, %f5, 0f3FB8AA3B;\n"
    "  ex2.approx.f32 %f6, %f5;\n"
    "  add.rn.f32 %f7, %f4, %f6;\n"
    "  rcp.rn.f32 %f8, %f7;\n"
    "  mul.rn.f32 %f9, %f4, %f8;\n"
    "  mul.rn.f32 %f10, %f6, %f8;\n"
    "  mov.u32 %r5, %r1;\n"
    "L_D_BF16:\n"
    "  setp.ge.u32 %p3, %r5, %r0;\n"
    "  @%p3 bra L_UPD_BF16;\n"
    "  cvt.u64.u32 %rd14, %r5;\n"
    "  shl.b64 %rd15, %rd14, 2;\n"
    "  add.u64 %rd15, %rd12, %rd15;\n"
    "  ld.global.f32 %f11, [%rd15];\n"
    "  shl.b64 %rd14, %rd14, 1;\n"
    "  add.u64 %rd14, %rd13, %rd14;\n"
    "  ld.global.u16 %h0, [%rd14];\n"
    "  cvt.u32.u16 %r6, %h0;\n"
    "  shl.b32 %r6, %r6, 16;\n"
    "  mov.b32 %f12, %r6;\n"
    "  mul.rn.f32 %f12, %f12, %f10;\n"
    "  fma.rn.f32 %f11, %f11, %f9, %f12;\n"
    "  st.global.f32 [%rd15], %f11;\n"
    "  add.u32 %r5, %r5, %r2;\n"
    "  bra L_D_BF16;\n"
    "L_UPD_BF16:\n"
    "  bar.sync 0;\n"
    "  setp.eq.u32 %p4, %r1, 0;\n"
    "  @!%p4 bra L_NEXT_BF16;\n"
    "  lg2.approx.f32 %f13, %f7;\n"
    "  mul.rn.f32 %f13, %f13, 0f3F317218;\n"
    "  add.rn.f32 %f13, %f2, %f13;\n"
    "  st.global.f32 [%rd9], %f13;\n"
    "  bra L_NEXT_BF16;\n"
    "L_COPY_BF16:\n"
    "  mov.u32 %r5, %r1;\n"
    "L_CD_BF16:\n"
    "  setp.ge.u32 %p3, %r5, %r0;\n"
    "  @%p3 bra L_CUPD_BF16;\n"
    "  cvt.u64.u32 %rd14, %r5;\n"
    "  shl.b64 %rd15, %rd14, 1;\n"
    "  add.u64 %rd15, %rd13, %rd15;\n"
    "  ld.global.u16 %h0, [%rd15];\n"
    "  cvt.u32.u16 %r6, %h0;\n"
    "  shl.b32 %r6, %r6, 16;\n"
    "  mov.b32 %f11, %r6;\n"
    "  shl.b64 %rd14, %rd14, 2;\n"
    "  add.u64 %rd14, %rd12, %rd14;\n"
    "  st.global.f32 [%rd14], %f11;\n"
    "  add.u32 %r5, %r5, %r2;\n"
    "  bra L_CD_BF16;\n"
    "L_CUPD_BF16:\n"
    "  bar.sync 0;\n"
    "  setp.eq.u32 %p4, %r1, 0;\n"
    "  @%p4 st.global.f32 [%rd9], %f1;\n"
    "L_NEXT_BF16:\n"
    "  bar.sync 0;\n"
    "  add.u64 %rd5, %rd5, %rd6;\n"
    "  bra L_ROW_BF16;\n"
    "L_END_BF16:\n"
    "  ret;\n"
    "}\n"
    "\n"
    /* 3. Convert global LSE [rows] -> FlashAttention-2 norm [2*rows] */
    ".visible .entry scale8_ring_lse_to_norm(\n"
    "  .param .u64 p_lse,\n"
    "  .param .u64 p_norm,\n"
    "  .param .u64 p_rows,\n"
    "  .param .u32 p_is_bf16\n"
    ") {\n"
    "  .reg .pred %p<3>;\n"
    "  .reg .u32 %r<5>;\n"
    "  .reg .u64 %rd<10>;\n"
    "  .reg .f32 %f<4>;\n"
    "  ld.param.u64 %rd0, [p_lse];\n"
    "  ld.param.u64 %rd1, [p_norm];\n"
    "  ld.param.u64 %rd2, [p_rows];\n"
    "  ld.param.u32 %r0, [p_is_bf16];\n"
    "  mov.u32 %r1, %ctaid.x;\n"
    "  mov.u32 %r2, %ntid.x;\n"
    "  mov.u32 %r3, %tid.x;\n"
    "  mov.u32 %r4, %nctaid.x;\n"
    "  cvt.u64.u32 %rd3, %r1;\n"
    "  cvt.u64.u32 %rd4, %r2;\n"
    "  cvt.u64.u32 %rd5, %r3;\n"
    "  mad.lo.u64 %rd3, %rd3, %rd4, %rd5;\n"
    "  cvt.u64.u32 %rd6, %r4;\n"
    "  mul.lo.u64 %rd6, %rd6, %rd4;\n"
    "  setp.ne.u32 %p2, %r0, 0;\n"
    "L_LSE:\n"
    "  setp.ge.u64 %p0, %rd3, %rd2;\n"
    "  @%p0 bra L_LSE_END;\n"
    "  shl.b64 %rd7, %rd3, 2;\n"
    "  add.u64 %rd8, %rd0, %rd7;\n"
    "  ld.global.f32 %f0, [%rd8];\n"
    "  setp.le.f32 %p1, %f0, 0fF1C9F2C9;\n"
    "  @%p1 bra L_LSE_DEAD;\n"
    "  mov.f32 %f1, %f0;\n"
    "  @%p2 mul.rn.f32 %f1, %f0, 0f3FB8AA3B;\n"
    "  mov.f32 %f2, 0f3F800000;\n"       /* 1.0f */
    "  bra L_LSE_ST;\n"
    "L_LSE_DEAD:\n"
    "  mov.f32 %f1, 0fFF800000;\n"       /* -inf */
    "  mov.f32 %f2, 0.0;\n"              /* 0.0f */
    "L_LSE_ST:\n"
    "  shl.b64 %rd7, %rd3, 3;\n"
    "  add.u64 %rd9, %rd1, %rd7;\n"
    "  st.global.v2.f32 [%rd9], {%f1, %f2};\n"
    "  add.u64 %rd3, %rd3, %rd6;\n"
    "  bra L_LSE;\n"
    "L_LSE_END:\n"
    "  ret;\n"
    "}\n"
    "\n"
    /* 4. In-place f32 accumulation: dst[i] += src[i] */
    ".visible .entry scale8_add_f32(\n"
    "  .param .u64 p_dst,\n"
    "  .param .u64 p_src,\n"
    "  .param .u64 p_n\n"
    ") {\n"
    "  .reg .pred %p0;\n"
    "  .reg .u32 %r<4>;\n"
    "  .reg .u64 %rd<10>;\n"
    "  .reg .f32 %f<3>;\n"
    "  ld.param.u64 %rd0, [p_dst];\n"
    "  ld.param.u64 %rd1, [p_src];\n"
    "  ld.param.u64 %rd2, [p_n];\n"
    "  mov.u32 %r0, %ctaid.x;\n"
    "  mov.u32 %r1, %ntid.x;\n"
    "  mov.u32 %r2, %tid.x;\n"
    "  mov.u32 %r3, %nctaid.x;\n"
    "  cvt.u64.u32 %rd3, %r0;\n"
    "  cvt.u64.u32 %rd4, %r1;\n"
    "  cvt.u64.u32 %rd5, %r2;\n"
    "  mad.lo.u64 %rd3, %rd3, %rd4, %rd5;\n"
    "  cvt.u64.u32 %rd6, %r3;\n"
    "  mul.lo.u64 %rd6, %rd6, %rd4;\n"
    "L_ADD32:\n"
    "  setp.ge.u64 %p0, %rd3, %rd2;\n"
    "  @%p0 bra L_ADD32_END;\n"
    "  shl.b64 %rd7, %rd3, 2;\n"
    "  add.u64 %rd8, %rd0, %rd7;\n"
    "  add.u64 %rd9, %rd1, %rd7;\n"
    "  ld.global.f32 %f0, [%rd8];\n"
    "  ld.global.f32 %f1, [%rd9];\n"
    "  add.rn.f32 %f2, %f0, %f1;\n"
    "  st.global.f32 [%rd8], %f2;\n"
    "  add.u64 %rd3, %rd3, %rd6;\n"
    "  bra L_ADD32;\n"
    "L_ADD32_END:\n"
    "  ret;\n"
    "}\n"
    "\n"
    /* 5. In-place bf16 accumulation: dst[i] = bf16(f32(dst[i]) + f32(src[i])) */
    ".visible .entry scale8_add_bf16(\n"
    "  .param .u64 p_dst,\n"
    "  .param .u64 p_src,\n"
    "  .param .u64 p_n\n"
    ") {\n"
    "  .reg .pred %p0;\n"
    "  .reg .u16 %h<3>;\n"
    "  .reg .b16 %hb0;\n"
    "  .reg .u32 %r<6>;\n"
    "  .reg .u64 %rd<10>;\n"
    "  .reg .f32 %f<3>;\n"
    "  ld.param.u64 %rd0, [p_dst];\n"
    "  ld.param.u64 %rd1, [p_src];\n"
    "  ld.param.u64 %rd2, [p_n];\n"
    "  mov.u32 %r0, %ctaid.x;\n"
    "  mov.u32 %r1, %ntid.x;\n"
    "  mov.u32 %r2, %tid.x;\n"
    "  mov.u32 %r3, %nctaid.x;\n"
    "  cvt.u64.u32 %rd3, %r0;\n"
    "  cvt.u64.u32 %rd4, %r1;\n"
    "  cvt.u64.u32 %rd5, %r2;\n"
    "  mad.lo.u64 %rd3, %rd3, %rd4, %rd5;\n"
    "  cvt.u64.u32 %rd6, %r3;\n"
    "  mul.lo.u64 %rd6, %rd6, %rd4;\n"
    "L_ADDBF:\n"
    "  setp.ge.u64 %p0, %rd3, %rd2;\n"
    "  @%p0 bra L_ADDBF_END;\n"
    "  shl.b64 %rd7, %rd3, 1;\n"
    "  add.u64 %rd8, %rd0, %rd7;\n"
    "  add.u64 %rd9, %rd1, %rd7;\n"
    "  ld.global.u16 %h0, [%rd8];\n"
    "  ld.global.u16 %h1, [%rd9];\n"
    "  cvt.u32.u16 %r4, %h0; shl.b32 %r4, %r4, 16; mov.b32 %f0, %r4;\n"
    "  cvt.u32.u16 %r5, %h1; shl.b32 %r5, %r5, 16; mov.b32 %f1, %r5;\n"
    "  add.rn.f32 %f2, %f0, %f1;\n"
    "  cvt.rn.bf16.f32 %hb0, %f2;\n"
    "  st.global.u16 [%rd8], %hb0;\n"
    "  add.u64 %rd3, %rd3, %rd6;\n"
    "  bra L_ADDBF;\n"
    "L_ADDBF_END:\n"
    "  ret;\n"
    "}\n"
    "\n"
    /* 6. Sequence slice copy: [BH, S_src, D_words] -> [BH, S_dst, D_words] */
    ".visible .entry scale8_slice_seq(\n"
    "  .param .u64 p_src,\n"
    "  .param .u64 p_dst,\n"
    "  .param .u64 p_bh,\n"
    "  .param .u64 p_s_src,\n"
    "  .param .u64 p_s_dst,\n"
    "  .param .u64 p_src_off,\n"
    "  .param .u64 p_dst_off,\n"
    "  .param .u64 p_s_cnt,\n"
    "  .param .u64 p_dw\n"
    ") {\n"
    "  .reg .pred %p0;\n"
    "  .reg .u32 %r<5>;\n"
    "  .reg .u64 %rd<22>;\n"
    "  ld.param.u64 %rd0, [p_src];\n"
    "  ld.param.u64 %rd1, [p_dst];\n"
    "  ld.param.u64 %rd2, [p_bh];\n"
    "  ld.param.u64 %rd3, [p_s_src];\n"
    "  ld.param.u64 %rd4, [p_s_dst];\n"
    "  ld.param.u64 %rd5, [p_src_off];\n"
    "  ld.param.u64 %rd6, [p_dst_off];\n"
    "  ld.param.u64 %rd7, [p_s_cnt];\n"
    "  ld.param.u64 %rd8, [p_dw];\n"
    "  mul.lo.u64 %rd9, %rd2, %rd7;\n"
    "  mul.lo.u64 %rd9, %rd9, %rd8;\n"      /* total = bh * s_cnt * dw */
    "  mov.u32 %r0, %ctaid.x;\n"
    "  mov.u32 %r1, %ntid.x;\n"
    "  mov.u32 %r2, %tid.x;\n"
    "  mov.u32 %r3, %nctaid.x;\n"
    "  cvt.u64.u32 %rd10, %r0;\n"
    "  cvt.u64.u32 %rd11, %r1;\n"
    "  cvt.u64.u32 %rd12, %r2;\n"
    "  mad.lo.u64 %rd10, %rd10, %rd11, %rd12;\n"
    "  cvt.u64.u32 %rd13, %r3;\n"
    "  mul.lo.u64 %rd13, %rd13, %rd11;\n"
    "L_SL:\n"
    "  setp.ge.u64 %p0, %rd10, %rd9;\n"
    "  @%p0 bra L_SL_END;\n"
    "  div.u64 %rd14, %rd10, %rd8;\n"       /* hs = idx / dw */
    "  rem.u64 %rd15, %rd10, %rd8;\n"       /* w  = idx % dw */
    "  div.u64 %rd16, %rd14, %rd7;\n"       /* h  = hs / s_cnt */
    "  rem.u64 %rd17, %rd14, %rd7;\n"       /* s  = hs % s_cnt */
    "  add.u64 %rd18, %rd5, %rd17;\n"       /* src_off + s */
    "  mad.lo.u64 %rd18, %rd16, %rd3, %rd18;\n"
    "  mad.lo.u64 %rd18, %rd18, %rd8, %rd15;\n"
    "  shl.b64 %rd18, %rd18, 2;\n"
    "  add.u64 %rd18, %rd0, %rd18;\n"
    "  ld.global.u32 %r4, [%rd18];\n"
    "  add.u64 %rd19, %rd6, %rd17;\n"       /* dst_off + s */
    "  mad.lo.u64 %rd19, %rd16, %rd4, %rd19;\n"
    "  mad.lo.u64 %rd19, %rd19, %rd8, %rd15;\n"
    "  shl.b64 %rd19, %rd19, 2;\n"
    "  add.u64 %rd19, %rd1, %rd19;\n"
    "  st.global.u32 [%rd19], %r4;\n"
    "  add.u64 %rd10, %rd10, %rd13;\n"
    "  bra L_SL;\n"
    "L_SL_END:\n"
    "  ret;\n"
    "}\n"
    "\n"
    /* 7. Vectorized in-place f32 accumulation: dst4[i] += src4[i] (n4 = n / 4, 16B aligned). */
    ".visible .entry scale8_add_f32_v4(\n"
    "  .param .u64 p_dst,\n"
    "  .param .u64 p_src,\n"
    "  .param .u64 p_n4\n"
    ") {\n"
    "  .reg .pred %p0;\n"
    "  .reg .u32 %r<4>;\n"
    "  .reg .u64 %rd<10>;\n"
    "  .reg .f32 %f<8>;\n"
    "  ld.param.u64 %rd0, [p_dst];\n"
    "  ld.param.u64 %rd1, [p_src];\n"
    "  ld.param.u64 %rd2, [p_n4];\n"
    "  mov.u32 %r0, %ctaid.x;\n"
    "  mov.u32 %r1, %ntid.x;\n"
    "  mov.u32 %r2, %tid.x;\n"
    "  mov.u32 %r3, %nctaid.x;\n"
    "  cvt.u64.u32 %rd3, %r0;\n"
    "  cvt.u64.u32 %rd4, %r1;\n"
    "  cvt.u64.u32 %rd5, %r2;\n"
    "  mad.lo.u64 %rd3, %rd3, %rd4, %rd5;\n"
    "  cvt.u64.u32 %rd6, %r3;\n"
    "  mul.lo.u64 %rd6, %rd6, %rd4;\n"
    "L_ADD32V4:\n"
    "  setp.ge.u64 %p0, %rd3, %rd2;\n"
    "  @%p0 bra L_ADD32V4_END;\n"
    "  shl.b64 %rd7, %rd3, 4;\n"
    "  add.u64 %rd8, %rd0, %rd7;\n"
    "  add.u64 %rd9, %rd1, %rd7;\n"
    "  ld.global.v4.f32 {%f0, %f1, %f2, %f3}, [%rd8];\n"
    "  ld.global.nc.v4.f32 {%f4, %f5, %f6, %f7}, [%rd9];\n"
    "  add.rn.f32 %f0, %f0, %f4;\n"
    "  add.rn.f32 %f1, %f1, %f5;\n"
    "  add.rn.f32 %f2, %f2, %f6;\n"
    "  add.rn.f32 %f3, %f3, %f7;\n"
    "  st.global.v4.f32 [%rd8], {%f0, %f1, %f2, %f3};\n"
    "  add.u64 %rd3, %rd3, %rd6;\n"
    "  bra L_ADD32V4;\n"
    "L_ADD32V4_END:\n"
    "  ret;\n"
    "}\n"
    "\n"
    /* 8. Vectorized warp-per-row BF16 online Ring-Attention merge (D % 4 == 0, 16B o_acc, 8B o_blk, warp sync before lse_acc store). */
    ".visible .entry scale8_ring_merge_bf16_v4(\n"
    "  .param .u64 p_o_acc,\n"
    "  .param .u64 p_lse_acc,\n"
    "  .param .u64 p_o_blk,\n"
    "  .param .u64 p_lse_blk,\n"
    "  .param .u64 p_rows,\n"
    "  .param .u32 p_D\n"
    ") {\n"
    "  .reg .pred %p<5>;\n"
    "  .reg .u32 %r<16>;\n"
    "  .reg .u64 %rd<16>;\n"
    "  .reg .f32 %f<20>;\n"
    "  ld.param.u64 %rd0, [p_o_acc];\n"
    "  ld.param.u64 %rd1, [p_lse_acc];\n"
    "  ld.param.u64 %rd2, [p_o_blk];\n"
    "  ld.param.u64 %rd3, [p_lse_blk];\n"
    "  ld.param.u64 %rd4, [p_rows];\n"
    "  ld.param.u32 %r0, [p_D];\n"
    "  shr.u32 %r14, %r0, 2;\n"            /* d4 = D / 4 */
    "  mov.u32 %r1, %tid.x;\n"
    "  shr.u32 %r2, %r1, 5;\n"             /* warp = tid >> 5 (0..3) */
    "  and.b32 %r15, %r1, 31;\n"           /* lane = tid & 31 */
    "  mov.u32 %r3, %ctaid.x;\n"
    "  mov.u32 %r4, %nctaid.x;\n"
    "  shl.b32 %r3, %r3, 2;\n"
    "  add.u32 %r3, %r3, %r2;\n"           /* row0 = ctaid.x * 4 + warp */
    "  shl.b32 %r4, %r4, 2;\n"             /* stride = nctaid.x * 4 */
    "  cvt.u64.u32 %rd5, %r3;\n"
    "  cvt.u64.u32 %rd6, %r4;\n"
    "  cvt.u64.u32 %rd7, %r0;\n"
    "L_RV4_ROW:\n"
    "  setp.ge.u64 %p0, %rd5, %rd4;\n"
    "  @%p0 bra L_RV4_END;\n"
    "  shl.b64 %rd8, %rd5, 2;\n"
    "  add.u64 %rd9, %rd1, %rd8;\n"
    "  add.u64 %rd10, %rd3, %rd8;\n"
    "  ld.global.f32 %f0, [%rd9];\n"
    "  ld.global.nc.f32 %f1, [%rd10];\n"
    "  setp.le.f32 %p1, %f1, 0fF1C9F2C9;\n"
    "  @%p1 bra L_RV4_NEXT;\n"
    "  mul.lo.u64 %rd11, %rd5, %rd7;\n"
    "  shl.b64 %rd12, %rd11, 2;\n"
    "  add.u64 %rd12, %rd0, %rd12;\n"
    "  shl.b64 %rd13, %rd11, 1;\n"
    "  add.u64 %rd13, %rd2, %rd13;\n"
    "  setp.le.f32 %p2, %f0, 0fF1C9F2C9;\n"
    "  @%p2 bra L_RV4_COPY;\n"
    "  max.f32 %f2, %f0, %f1;\n"
    "  sub.rn.f32 %f3, %f0, %f2;\n"
    "  mul.rn.f32 %f3, %f3, 0f3FB8AA3B;\n"
    "  ex2.approx.f32 %f4, %f3;\n"
    "  sub.rn.f32 %f5, %f1, %f2;\n"
    "  mul.rn.f32 %f5, %f5, 0f3FB8AA3B;\n"
    "  ex2.approx.f32 %f6, %f5;\n"
    "  add.rn.f32 %f7, %f4, %f6;\n"
    "  rcp.rn.f32 %f8, %f7;\n"
    "  mul.rn.f32 %f9, %f4, %f8;\n"
    "  mul.rn.f32 %f10, %f6, %f8;\n"
    "  mov.u32 %r5, %r15;\n"
    "L_RV4_D:\n"
    "  setp.ge.u32 %p3, %r5, %r14;\n"
    "  @%p3 bra L_RV4_UPD;\n"
    "  cvt.u64.u32 %rd14, %r5;\n"
    "  shl.b64 %rd15, %rd14, 4;\n"
    "  add.u64 %rd15, %rd12, %rd15;\n"
    "  shl.b64 %rd14, %rd14, 3;\n"
    "  add.u64 %rd14, %rd13, %rd14;\n"
    "  ld.global.v4.f32 {%f11, %f12, %f13, %f14}, [%rd15];\n"
    "  ld.global.nc.v2.u32 {%r6, %r7}, [%rd14];\n"
    "  shl.b32 %r8, %r6, 16; mov.b32 %f15, %r8;\n"
    "  and.b32 %r9, %r6, 0xFFFF0000; mov.b32 %f16, %r9;\n"
    "  shl.b32 %r10, %r7, 16; mov.b32 %f17, %r10;\n"
    "  and.b32 %r11, %r7, 0xFFFF0000; mov.b32 %f18, %r11;\n"
    "  mul.rn.f32 %f15, %f15, %f10; fma.rn.f32 %f11, %f11, %f9, %f15;\n"
    "  mul.rn.f32 %f16, %f16, %f10; fma.rn.f32 %f12, %f12, %f9, %f16;\n"
    "  mul.rn.f32 %f17, %f17, %f10; fma.rn.f32 %f13, %f13, %f9, %f17;\n"
    "  mul.rn.f32 %f18, %f18, %f10; fma.rn.f32 %f14, %f14, %f9, %f18;\n"
    "  st.global.v4.f32 [%rd15], {%f11, %f12, %f13, %f14};\n"
    "  add.u32 %r5, %r5, 32;\n"
    "  bra L_RV4_D;\n"
    "L_RV4_UPD:\n"
    "  bar.warp.sync 0xffffffff;\n"
    "  setp.eq.u32 %p4, %r15, 0;\n"
    "  @!%p4 bra L_RV4_NEXT;\n"
    "  lg2.approx.f32 %f19, %f7;\n"
    "  mul.rn.f32 %f19, %f19, 0f3F317218;\n"
    "  add.rn.f32 %f19, %f2, %f19;\n"
    "  st.global.f32 [%rd9], %f19;\n"
    "  bra L_RV4_NEXT;\n"
    "L_RV4_COPY:\n"
    "  mov.u32 %r5, %r15;\n"
    "L_RV4_CD:\n"
    "  setp.ge.u32 %p3, %r5, %r14;\n"
    "  @%p3 bra L_RV4_CUPD;\n"
    "  cvt.u64.u32 %rd14, %r5;\n"
    "  shl.b64 %rd15, %rd14, 4;\n"
    "  add.u64 %rd15, %rd12, %rd15;\n"
    "  shl.b64 %rd14, %rd14, 3;\n"
    "  add.u64 %rd14, %rd13, %rd14;\n"
    "  ld.global.nc.v2.u32 {%r6, %r7}, [%rd14];\n"
    "  shl.b32 %r8, %r6, 16; mov.b32 %f15, %r8;\n"
    "  and.b32 %r9, %r6, 0xFFFF0000; mov.b32 %f16, %r9;\n"
    "  shl.b32 %r10, %r7, 16; mov.b32 %f17, %r10;\n"
    "  and.b32 %r11, %r7, 0xFFFF0000; mov.b32 %f18, %r11;\n"
    "  st.global.v4.f32 [%rd15], {%f15, %f16, %f17, %f18};\n"
    "  add.u32 %r5, %r5, 32;\n"
    "  bra L_RV4_CD;\n"
    "L_RV4_CUPD:\n"
    "  bar.warp.sync 0xffffffff;\n"
    "  setp.eq.u32 %p4, %r15, 0;\n"
    "  @%p4 st.global.f32 [%rd9], %f1;\n"
    "L_RV4_NEXT:\n"
    "  add.u64 %rd5, %rd5, %rd6;\n"
    "  bra L_RV4_ROW;\n"
    "L_RV4_END:\n"
    "  ret;\n"
    "}\n";

typedef struct {
    CUmodule mod;
    CUcontext ctx;
    CUfunction fn_merge_f32;
    CUfunction fn_merge_bf16;
    CUfunction fn_merge_bf16_v4;
    CUfunction fn_lse_to_norm;
    CUfunction fn_add_f32;
    CUfunction fn_add_f32_v4;
    CUfunction fn_add_bf16;
    CUfunction fn_slice_seq;
} RtScale8Mod;

static void rt_scale8_shutdown(RtState *st) {
    RtScale8Mod *s8 = st ? (RtScale8Mod *)st->scale8_state : NULL;
    if (!s8) return;
    if (s8->mod && st->is_cuda && st->cu.loaded && !st->poisoned &&
        !st->cu.is_capturing && !st->cu.capture_stuck && st->cu.cuModuleUnload) {
        (void)st->cu.cuModuleUnload(s8->mod);
    } else if (s8->mod && (st->cu.is_capturing || st->cu.capture_stuck)) {
        (void)rt_cublas_defer_stuck_handle((void *)s8->mod);
    }
    free(s8);
    st->scale8_state = NULL;
}

static bool rt_scale8_ensure_mod(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (!st || !st->is_cuda || !st->cu.loaded) {
        strcpy(errcode, "ERR_NO_CUDA");
        snprintf(errbuf, errsz, "8-GPU scale verbs require a CUDA session");
        return false;
    }
    RtScale8Mod *s8 = (RtScale8Mod *)st->scale8_state;
    if (s8 && s8->mod && s8->ctx == st->cu.ctx) return true;
    if (st->cu.is_capturing) {
        strcpy(errcode, "ERR_CAPTURE");
        snprintf(errbuf, errsz, "run SCALE8_PREPARE before CUDA Graph capture");
        return false;
    }
    if (!s8) {
        s8 = (RtScale8Mod *)calloc(1, sizeof(*s8));
        if (!s8) {
            strcpy(errcode, "ERR_OOM");
            snprintf(errbuf, errsz, "scale8 state allocation failed");
            return false;
        }
        st->scale8_state = s8;
    }
    if (s8->mod && st->cu.cuModuleUnload) (void)st->cu.cuModuleUnload(s8->mod);
    memset(s8, 0, sizeof(*s8));
    CUmodule m = NULL;
    CUresult r = st->cu.cuModuleLoadDataEx(&m, RT_CUDA_8GPU_SCALE_PTX, 0, NULL, NULL);
    if (r != CUDA_SUCCESS || !m) {
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "cuModuleLoadDataEx(scale8) failed: %d", (int)r);
        return false;
    }
    const char *names[8] = {
        "scale8_ring_merge_f32", "scale8_ring_merge_bf16", "scale8_ring_lse_to_norm",
        "scale8_add_f32", "scale8_add_bf16", "scale8_slice_seq",
        "scale8_add_f32_v4", "scale8_ring_merge_bf16_v4"
    };
    CUfunction fns[8] = {0};
    for (int i = 0; i < 8; ++i) {
        if (st->cu.cuModuleGetFunction(&fns[i], m, names[i]) != CUDA_SUCCESS || !fns[i]) {
            if (st->cu.cuModuleUnload) (void)st->cu.cuModuleUnload(m);
            strcpy(errcode, "ERR_CUDA");
            snprintf(errbuf, errsz, "cuModuleGetFunction(%s) failed", names[i]);
            return false;
        }
    }
    s8->mod = m;
    s8->ctx = st->cu.ctx;
    s8->fn_merge_f32 = fns[0];
    s8->fn_merge_bf16 = fns[1];
    s8->fn_lse_to_norm = fns[2];
    s8->fn_add_f32 = fns[3];
    s8->fn_add_bf16 = fns[4];
    s8->fn_slice_seq = fns[5];
    s8->fn_add_f32_v4 = fns[6];
    s8->fn_merge_bf16_v4 = fns[7];
    return true;
}

static bool rt_scale8_overlap(const RtSlot *a, const RtSlot *b) {
    if (!a || !b) return false;
    if (a == b) return true;
    if (a->numel < 0 || b->numel < 0) return true;
    uint64_t a0 = (uint64_t)a->dev_ptr, b0 = (uint64_t)b->dev_ptr;
    uint64_t alen = (uint64_t)(a->nbytes > a->alloc_bytes ? a->nbytes : a->alloc_bytes);
    uint64_t blen = (uint64_t)(b->nbytes > b->alloc_bytes ? b->nbytes : b->alloc_bytes);
    uint64_t an = 0, bn = 0;
    if (__builtin_mul_overflow((uint64_t)a->numel, (uint64_t)rt_dtype_size(a->dtype), &an)) return true;
    if (__builtin_mul_overflow((uint64_t)b->numel, (uint64_t)rt_dtype_size(b->dtype), &bn)) return true;
    if (an > alen) alen = an;
    if (bn > blen) blen = bn;
    if (alen == 0u || blen == 0u) return false;
    uint64_t a1 = (a0 <= UINT64_MAX - alen) ? (a0 + alen) : UINT64_MAX;
    uint64_t b1 = (b0 <= UINT64_MAX - blen) ? (b0 + blen) : UINT64_MAX;
    return a0 < b1 && b0 < a1;
}

static bool rt_scale8_add_inplace(RtState *st, uint64_t dst_h, uint64_t src_h, int64_t n,
                                  char *errcode, char *errbuf, size_t errsz) {
    if (n < 0) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "SCALE8_ADD_INPLACE: negative count");
        return false;
    }
    RtSlot *dst = rt_lookup_handle(st, dst_h);
    RtSlot *src = rt_lookup_handle(st, src_h);
    if (!dst || !src) {
        strcpy(errcode, "ERR_STALE_HANDLE");
        snprintf(errbuf, errsz, "SCALE8_ADD_INPLACE: stale handle");
        return false;
    }
    size_t es = rt_dtype_size(dst->dtype);
    if (!dst->is_cuda || !src->is_cuda || dst->dtype != src->dtype ||
        (dst->dtype != DT_F32 && dst->dtype != DT_BF16) || dst->numel < n || src->numel < n ||
        (es > 1u && ((((uint64_t)dst->dev_ptr & (uint64_t)(es - 1u)) != 0ULL) ||
                     (((uint64_t)src->dev_ptr & (uint64_t)(es - 1u)) != 0ULL)))) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "SCALE8_ADD_INPLACE: incompatible slots, alignment or dtype");
        return false;
    }
    if (rt_scale8_overlap(dst, src)) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "SCALE8_ADD_INPLACE: dst and src must not alias");
        return false;
    }
    if (n == 0) return true;
    if (!rt_scale8_ensure_mod(st, errcode, errbuf, errsz)) return false;
    uint64_t un = (uint64_t)n;
    bool use_v4 = (dst->dtype == DT_F32) && ((un & 3ULL) == 0ULL) &&
                  (((uint64_t)dst->dev_ptr & 15ULL) == 0ULL) && (((uint64_t)src->dev_ptr & 15ULL) == 0ULL);
    uint64_t ucnt = use_v4 ? (un >> 2) : un;
    uint64_t gx64 = (ucnt + 255ULL) / 256ULL;
    unsigned int gx = gx64 > 65535ULL ? 65535u : (unsigned int)gx64;
    void *params[3] = { &dst->dev_ptr, &src->dev_ptr, &ucnt };
    RtScale8Mod *s8 = (RtScale8Mod *)st->scale8_state;
    CUfunction fn = (dst->dtype == DT_BF16) ? s8->fn_add_bf16
                                            : (use_v4 ? s8->fn_add_f32_v4 : s8->fn_add_f32);
    CUresult r = st->cu.cuLaunchKernel(fn, gx, 1u, 1u, 256u, 1u, 1u, 0u, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) {
        rt_cgraph_mark_failed(st);
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "SCALE8_ADD_INPLACE launch failed: %d", (int)r);
        return false;
    }
    st->cuda_launches++;
    return true;
}

/* -------------------------------------------------------------------------
 * Async Grouped P2P Ring Exchange (1..4 tensor pairs on pg's comm lane)
 * ------------------------------------------------------------------------- */

static bool rt_nccl_ring_exchange_async(RtState *st, int pg_id, int send_peer, int recv_peer,
                                        int wait_eid, int done_eid, int n_pairs,
                                        const uint64_t *send_hs, const uint64_t *recv_hs,
                                        char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.is_capturing) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "NCCL_RING_EXCHANGE_ASYNC is not allowed during CUDA Graph capture");
        return false;
    }
    if (n_pairs < 1 || n_pairs > RT_SCALE8_RING_MAX_PAIRS) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "NCCL_RING_EXCHANGE_ASYNC supports 1..%d pairs", RT_SCALE8_RING_MAX_PAIRS);
        return false;
    }
    RtCudaStreamsState *ss = rt_streams_ensure(st, errcode, errbuf, errsz);
    if (!ss) return false;
    RtDistGroup *pg = rt_dist_get_group(pg_id, errcode, errbuf, errsz);
    if (!pg) return false;
    if (!pg->is_nccl || !pg->nccl_comm || !g_nccl.loaded) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "NCCL_RING_EXCHANGE_ASYNC requires an active nccl process group");
        return false;
    }
    rt_nccl_p2p_resolve(st);
    if (!g_nccl_p2p.ncclGroupStart || !g_nccl_p2p.ncclGroupEnd ||
        !g_nccl_p2p.ncclSend || !g_nccl_p2p.ncclRecv) {
        strcpy(errcode, "ERR_UNSUPPORTED");
        snprintf(errbuf, errsz, "NCCL P2P symbols unavailable for NCCL_RING_EXCHANGE_ASYNC");
        return false;
    }
    int W = pg->world_size;
    if (send_peer < 0 || send_peer >= W || recv_peer < 0 || recv_peer >= W) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "NCCL_RING_EXCHANGE_ASYNC peer out of range");
        return false;
    }
    if (!rt_streams_check_event_opt(ss, wait_eid, "wait", errcode, errbuf, errsz) ||
        !rt_streams_check_event_opt(ss, done_eid, "done", errcode, errbuf, errsz)) {
        return false;
    }
    RtSlot *s_slots[RT_SCALE8_RING_MAX_PAIRS];
    RtSlot *r_slots[RT_SCALE8_RING_MAX_PAIRS];
    ncclDataType_t ndts[RT_SCALE8_RING_MAX_PAIRS];
    int64_t total_numel = 0;
    for (int i = 0; i < n_pairs; ++i) {
        s_slots[i] = rt_lookup_handle(st, send_hs[i]);
        r_slots[i] = rt_lookup_handle(st, recv_hs[i]);
        if (!s_slots[i] || !r_slots[i]) {
            strcpy(errcode, "ERR_STALE_HANDLE");
            snprintf(errbuf, errsz, "stale handle in NCCL_RING_EXCHANGE_ASYNC");
            return false;
        }
        if (!s_slots[i]->is_cuda || !r_slots[i]->is_cuda || s_slots[i] == r_slots[i] ||
            s_slots[i]->dtype != r_slots[i]->dtype || s_slots[i]->numel != r_slots[i]->numel) {
            strcpy(errcode, "ERR_INVALID_ARG");
            snprintf(errbuf, errsz, "NCCL_RING_EXCHANGE_ASYNC requires distinct matching CUDA slots");
            return false;
        }
        if (!rt_dtype_to_nccl(s_slots[i]->dtype, &ndts[i])) {
            strcpy(errcode, "ERR_INVALID_ARG");
            snprintf(errbuf, errsz, "unsupported NCCL dtype in NCCL_RING_EXCHANGE_ASYNC");
            return false;
        }
        for (int j = 0; j < i; ++j) {
            if (r_slots[i] == r_slots[j] || s_slots[i] == r_slots[j] || r_slots[i] == s_slots[j]) {
                strcpy(errcode, "ERR_INVALID_ARG");
                snprintf(errbuf, errsz, "NCCL_RING_EXCHANGE_ASYNC requires non-aliasing recv buffers across pairs");
                return false;
            }
        }
        if (__builtin_add_overflow(total_numel, s_slots[i]->numel, &total_numel)) {
            strcpy(errcode, "ERR_INVALID_ARG");
            snprintf(errbuf, errsz, "NCCL_RING_EXCHANGE_ASYNC total numel overflow");
            return false;
        }
    }
    if (!rt_fx_audit_prepare(st, pg, errcode, errbuf, errsz)) return false;
    if (!rt_streams_ensure_lane(st, ss, pg_id, errcode, errbuf, errsz)) return false;
    RtCommLane *L = &ss->lanes[pg_id];
    if (!rt_streams_wait_event_on(st, ss, L->stream, wait_eid, errcode, errbuf, errsz)) return false;
    ss->comm_seq++;
    L->seq++;
    rt_streams_lane_mark(st, ss, pg_id);
    RtFxAuditRec ar = { pg_id, RT_FX_AUDIT_ASYNC + 6, total_numel, (int32_t)s_slots[0]->dtype, n_pairs, 0 };
    if (!rt_fx_audit_async(st, pg, L->stream, &ar, errcode, errbuf, errsz)) return false;

    CUstream cstream = L->stream;
    if (W == 1 || (send_peer == pg->rank && recv_peer == pg->rank)) {
        for (int i = 0; i < n_pairs; ++i) {
            if (s_slots[i]->nbytes > 0) {
                CUresult cr = st->cu.cuMemcpyDtoDAsync_v2
                    ? st->cu.cuMemcpyDtoDAsync_v2(r_slots[i]->dev_ptr, s_slots[i]->dev_ptr, s_slots[i]->nbytes, cstream)
                    : (CUresult)1;
                if (cr != CUDA_SUCCESS) {
                    strcpy(errcode, "ERR_CUDA");
                    snprintf(errbuf, errsz, "NCCL_RING_EXCHANGE_ASYNC self-copy failed: %d", (int)cr);
                    return false;
                }
            }
        }
    } else if (total_numel > 0) {
        bool ok = (g_nccl_p2p.ncclGroupStart() == ncclSuccess);
        if (ok) {
            for (int i = 0; i < n_pairs; ++i) {
                if (s_slots[i]->numel <= 0) continue;
                if (g_nccl_p2p.ncclSend((const void *)(uintptr_t)s_slots[i]->dev_ptr, (size_t)s_slots[i]->numel,
                                        ndts[i], send_peer, pg->nccl_comm, cstream) != ncclSuccess) ok = false;
                if (g_nccl_p2p.ncclRecv((void *)(uintptr_t)r_slots[i]->dev_ptr, (size_t)r_slots[i]->numel,
                                        ndts[i], recv_peer, pg->nccl_comm, cstream) != ncclSuccess) ok = false;
            }
            if (g_nccl_p2p.ncclGroupEnd() != ncclSuccess) ok = false;
        }
        if (!ok) {
            rt_nccl_abort_comm(pg);
            strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_DIST_NCCL");
            snprintf(errbuf, errsz, "NCCL_RING_EXCHANGE_ASYNC grouped send/recv failed");
            return false;
        }
    }
    rt_streams_note_group_op(st, ss, pg_id);
    return rt_streams_record_done_on_lane(st, ss, pg_id, done_eid, errcode, errbuf, errsz);
}

/* -------------------------------------------------------------------------
 * General N-Rank MoE Expert Parallelism (1 <= W <= 16), Forward + Backward
 * with Optional 2-Chunk Async Pipelined NCCL_ALLTOALL_ASYNC Overlap
 * ------------------------------------------------------------------------- */

static bool rt_moe_epn_add_flush(RtState *st, RtMoeSpanList *plan, unsigned *nr,
                                 CUdeviceptr dst, CUdeviceptr src, size_t bytes,
                                 char *errcode, char *errbuf, size_t errsz) {
    if (!bytes) return true;
    if (*nr >= RT_MOE_MAX_SPANS) {
        if (!rt_moe_copy_spans(st, plan, *nr, errcode, errbuf, errsz)) return false;
        *nr = 0;
    }
    plan->spans[(*nr)++] = (RtMoeSpan){ src, dst, bytes };
    return true;
}

static bool rt_moe_epn_reorder(RtState *st, int W, CUdeviceptr peer_buffer, CUdeviceptr expert_buffer,
                               const int32_t counts[RT_SCALE8_EP_MAX_WORLD][RT_MOE_MAX_EXPERTS + RT_MOE_EP_FIELDS],
                               const int32_t *local_offsets, int first, int experts, int capacity,
                               size_t row_bytes, bool reverse, char *errcode, char *errbuf, size_t errsz) {
    RtMoeSpanList plan = {0};
    unsigned nr = 0;
    int64_t peer_row[RT_SCALE8_EP_MAX_WORLD];
    for (int peer = 0; peer < W; ++peer) peer_row[peer] = (int64_t)peer * capacity;
    for (int expert = 0; expert < experts; ++expert) {
        int64_t expert_row = local_offsets[expert];
        for (int peer = 0; peer < W; ++peer) {
            int n = counts[peer][RT_MOE_EP_FIELDS + first + expert];
            CUdeviceptr p = peer_buffer + (size_t)peer_row[peer] * row_bytes;
            CUdeviceptr x = expert_buffer + (size_t)expert_row * row_bytes;
            if (!rt_moe_epn_add_flush(st, &plan, &nr, reverse ? p : x, reverse ? x : p,
                                      (size_t)n * row_bytes, errcode, errbuf, errsz)) return false;
            peer_row[peer] += n;
            expert_row += n;
        }
    }
    if (reverse) {
        for (int peer = 0; peer < W; ++peer) {
            int64_t pad = (int64_t)(peer + 1) * capacity - peer_row[peer];
            if (!rt_moe_epn_add_flush(st, &plan, &nr, peer_buffer + (size_t)peer_row[peer] * row_bytes,
                                      UINT64_MAX, (size_t)pad * row_bytes, errcode, errbuf, errsz)) return false;
        }
    }
    return nr ? rt_moe_copy_spans(st, &plan, nr, errcode, errbuf, errsz) : true;
}

static bool rt_moe_epn_pack(RtState *st, int W, CUdeviceptr peer_buffer, CUdeviceptr sorted,
                            const int32_t *offsets, int experts, int capacity, size_t row_bytes,
                            bool reverse, char *errcode, char *errbuf, size_t errsz) {
    RtMoeSpanList plan = {0};
    unsigned nr = 0;
    for (int peer = 0; peer < W; ++peer) {
        int n = offsets[(peer + 1) * experts] - offsets[peer * experts];
        CUdeviceptr p = peer_buffer + (size_t)peer * capacity * row_bytes;
        CUdeviceptr x = sorted + (size_t)offsets[peer * experts] * row_bytes;
        if (!rt_moe_epn_add_flush(st, &plan, &nr, reverse ? x : p, reverse ? p : x,
                                  (size_t)n * row_bytes, errcode, errbuf, errsz)) return false;
        if (!reverse) {
            if (!rt_moe_epn_add_flush(st, &plan, &nr, p + (size_t)n * row_bytes, UINT64_MAX,
                                      (size_t)(capacity - n) * row_bytes, errcode, errbuf, errsz)) return false;
        }
    }
    return nr ? rt_moe_copy_spans(st, &plan, nr, errcode, errbuf, errsz) : true;
}

static bool rt_moe_epn_plan(RtState *st, RtDistGroup *pg, int pg_id, int64_t seq, RtDtype dtype,
                            RtMoeLayerShape s, uint64_t count_h,
                            int32_t counts[RT_SCALE8_EP_MAX_WORLD][RT_MOE_MAX_EXPERTS + RT_MOE_EP_FIELDS],
                            int32_t source_offsets[RT_MOE_MAX_EXPERTS + 1],
                            int32_t expert_offsets[RT_MOE_MAX_EXPERTS + 1],
                            int *capacity, char *errcode, char *errbuf, size_t errsz) {
    const int W = pg->world_size;
    const int rank = pg->rank;
    const int fields = RT_MOE_EP_FIELDS;
    const int len = fields + RT_MOE_MAX_EXPERTS;
    int32_t header[RT_MOE_MAX_EXPERTS + RT_MOE_EP_FIELDS] = {
        s.experts, s.dim, s.hidden, s.topk, (int32_t)dtype
    };
    uint64_t send = 0, gathered = 0, out_h = 0;
    bool ok = false;
    CUdeviceptr send_ptr = rt_moe_alloc(st, DT_I32, len, &send, errcode, errbuf, errsz);
    if (!send_ptr || !rt_moe_alloc(st, DT_I32, (int64_t)len * W, &gathered, errcode, errbuf, errsz) ||
        !dist_host_to_slot(st, rt_lookup_handle(st, send), header, sizeof(header), errcode, errbuf, errsz)) goto done;
    if (count_h && !rt_moe_ep_copy(st, send_ptr + fields * sizeof(int32_t),
                                   rt_lookup_handle(st, count_h)->dev_ptr, (size_t)s.experts * sizeof(int32_t),
                                   errcode, errbuf, errsz)) goto done;
    if (!rt_dist_allgather_into(st, pg_id, seq, send, gathered, &out_h, errcode, errbuf, errsz)) goto done;
    if (!rt_moe_sync_ok(st, rt_cu_dtoh(st, counts, rt_lookup_handle(st, gathered)->dev_ptr,
                                       sizeof(int32_t) * (size_t)len * (size_t)W),
                        "MoE EP-N count readback", errcode, errbuf, errsz)) goto done;

    const int local = s.experts / W;
    *capacity = 0;
    for (int peer = 0; peer < W; ++peer) {
        if (memcmp(counts[peer], header, (size_t)fields * sizeof(int32_t)) != 0) {
            rt_dist_abort_group_consistent(pg);
            strcpy(errcode, "ERR_DIST_SCHEDULE_MISMATCH");
            snprintf(errbuf, errsz, "MoE EP-N ranks disagree on layer shape");
            goto done;
        }
        for (int dest = 0; dest < W; ++dest) {
            int64_t bucket = 0;
            for (int j = dest * local; j < (dest + 1) * local; ++j) {
                int32_t n = counts[peer][fields + j];
                if (n < 0) {
                    strcpy(errcode, "ERR_INVALID_ARG");
                    snprintf(errbuf, errsz, "negative MoE EP-N route count");
                    goto done;
                }
                bucket += n;
            }
            if (bucket > INT_MAX) {
                strcpy(errcode, "ERR_INVALID_ARG");
                snprintf(errbuf, errsz, "MoE EP-N bucket overflow");
                goto done;
            }
            if ((int)bucket > *capacity) *capacity = (int)bucket;
        }
    }
    source_offsets[0] = 0;
    for (int j = 0; j < s.experts; ++j) source_offsets[j + 1] = source_offsets[j] + counts[rank][fields + j];
    expert_offsets[0] = 0;
    for (int j = 0; j < local; ++j) {
        int n = 0;
        for (int peer = 0; peer < W; ++peer) n += counts[peer][fields + rank * local + j];
        expert_offsets[j + 1] = expert_offsets[j] + n;
    }
    ok = true;
done:
    rt_moe_drop(st, gathered);
    rt_moe_drop(st, send);
    return ok;
}

static bool rt_moe_epn_forward_impl(RtState *st, RtDistGroup *pg, int pg_id, int64_t seq,
                                    const uint64_t ins[4], RtMoeLayerShape s, uint64_t *out,
                                    char *errcode, char *errbuf, size_t errsz) {
    const int W = pg ? pg->world_size : 1;
    if (W < 1 || W > RT_SCALE8_EP_MAX_WORLD || !rt_moe_route_shape(s.tokens, s.experts, s.topk) ||
        s.dim < 1 || s.hidden < 1 || s.hidden > INT_MAX / 2 || (s.experts % W) != 0)
        return rt_moe_fail(errcode, errbuf, errsz, "ERR_INVALID_ARG", "invalid MoE EP-N shape");
    const int local = s.experts / W;
    int64_t weights;
    if (__builtin_mul_overflow((int64_t)local * s.dim, (int64_t)s.hidden * 2, &weights))
        return rt_moe_fail(errcode, errbuf, errsz, "ERR_INVALID_ARG", "MoE EP-N weight size overflow");
    RtSlot *sx = rt_moe_slot(st, ins[0], -1, (int64_t)s.tokens * s.dim, errcode, errbuf, errsz);
    if (!sx) return false;
    RtDtype dtype = sx->dtype;
    if (dtype != DT_F32 && dtype != DT_BF16)
        return rt_moe_fail(errcode, errbuf, errsz, "ERR_INVALID_ARG", "MoE EP-N requires f32 or bf16");
    if (!rt_moe_slot(st, ins[1], -1, (int64_t)s.tokens * s.experts, errcode, errbuf, errsz)) return false;
    RtSlot *sg = rt_moe_slot(st, ins[2], dtype, weights, errcode, errbuf, errsz);
    RtSlot *sd = rt_moe_slot(st, ins[3], dtype, weights / 2, errcode, errbuf, errsz);
    if (!sg || !sd) return false;

    if (!pg || W == 1) {
        return rt_moe_layer_forward(st, NULL, -1, 0, dtype, ins, s, out, NULL, errcode, errbuf, errsz);
    }

    uint64_t route[7] = {0}, sorted = 0, send = 0, recv = 0, local_x = 0, local_y = 0, returned = 0, out_h = 0;
    int32_t counts[RT_SCALE8_EP_MAX_WORLD][RT_MOE_MAX_EXPERTS + RT_MOE_EP_FIELDS];
    int32_t source_offsets[RT_MOE_MAX_EXPERTS + 1];
    int32_t expert_offsets[RT_MOE_MAX_EXPERTS + 1];
    int capacity = 0;
    bool ok = false;

    if (s.tokens && (!rt_moe_route(st, ins[1], s.tokens, s.experts, s.topk, route, errcode, errbuf, errsz) ||
                     !rt_moe_permute(st, ins[0], route[5], s.tokens, s.topk, s.dim, &sorted,
                                     errcode, errbuf, errsz))) goto done;
    if (!rt_moe_epn_plan(st, pg, pg_id, seq, dtype, s, route[3], counts, source_offsets, expert_offsets,
                         &capacity, errcode, errbuf, errsz)) goto done;
    if (capacity > 0) {
        const int first = pg->rank * local;
        const int rows = expert_offsets[local];
        const size_t row_bytes = (size_t)s.dim * rt_dtype_size(dtype);
        int64_t padded = 0;
        if (__builtin_mul_overflow((int64_t)W * (int64_t)capacity, (int64_t)s.dim, &padded)) {
            rt_moe_fail(errcode, errbuf, errsz, "ERR_INVALID_ARG", "MoE EP-N padded buffer overflow");
            goto done;
        }
        CUdeviceptr p = rt_moe_alloc(st, dtype, padded, &send, errcode, errbuf, errsz);
        if (!p || !rt_moe_alloc(st, dtype, padded, &recv, errcode, errbuf, errsz) ||
            !rt_moe_epn_pack(st, W, p, sorted ? rt_lookup_handle(st, sorted)->dev_ptr : 0, source_offsets,
                             local, capacity, row_bytes, false, errcode, errbuf, errsz) ||
            !rt_nccl_alltoall(st, pg_id, seq + 1, send, recv, &out_h, errcode, errbuf, errsz)) goto done;
        CUdeviceptr x = 0, y = 0;
        if (rows) {
            x = rt_moe_alloc(st, dtype, (int64_t)rows * s.dim, &local_x, errcode, errbuf, errsz);
            y = x ? rt_moe_alloc(st, dtype, (int64_t)rows * s.dim, &local_y, errcode, errbuf, errsz) : 0;
            if (!y || !rt_moe_epn_reorder(st, W, rt_lookup_handle(st, recv)->dev_ptr, x, counts, expert_offsets,
                                          first, local, capacity, row_bytes, false, errcode, errbuf, errsz) ||
                !rt_moe_experts(st, dtype, x, sg->dev_ptr, sd->dev_ptr, y, expert_offsets, rows, local,
                                s.dim, s.hidden, errcode, errbuf, errsz)) goto done;
        }
        if (!rt_moe_epn_reorder(st, W, p, y, counts, expert_offsets, first, local, capacity, row_bytes,
                                true, errcode, errbuf, errsz) ||
            !rt_moe_alloc(st, dtype, padded, &returned, errcode, errbuf, errsz) ||
            !rt_nccl_alltoall(st, pg_id, seq + 2, send, returned, &out_h, errcode, errbuf, errsz) ||
            !rt_moe_epn_pack(st, W, rt_lookup_handle(st, returned)->dev_ptr,
                             sorted ? rt_lookup_handle(st, sorted)->dev_ptr : 0,
                             source_offsets, local, capacity, row_bytes, true, errcode, errbuf, errsz)) goto done;
    }
    ok = s.tokens ? rt_moe_combine(st, sorted, route[5], route[1], s.tokens, s.topk, s.dim, out, errcode, errbuf, errsz)
                  : rt_moe_alloc(st, dtype, 0, out, errcode, errbuf, errsz) != 0;
done:
    rt_moe_drop(st, returned);
    rt_moe_drop(st, local_y);
    rt_moe_drop(st, local_x);
    rt_moe_drop(st, recv);
    rt_moe_drop(st, send);
    rt_moe_drop(st, sorted);
    for (int i = 0; i < 7; ++i) rt_moe_drop(st, route[i]);
    return ok;
}

/* Allocates a temporary non-timing event slot from RtCudaStreamsState (freed before return). */
static int rt_scale8_temp_event_alloc(RtState *st, RtCudaStreamsState *ss, char *errcode, char *errbuf, size_t errsz) {
    for (int i = 1; i < RT_MAX_EVENTS; ++i) {
        if (!ss->event_used[i]) {
            CUevent ev = NULL;
            if (!st->cu.cuEventCreate || st->cu.cuEventCreate(&ev, 2u /* disable timing */) != CUDA_SUCCESS || !ev) {
                strcpy(errcode, "ERR_CUDA");
                snprintf(errbuf, errsz, "scale8 temp event creation failed");
                return -1;
            }
            ss->events[i] = ev;
            ss->event_used[i] = true;
            ss->event_recorded[i] = false;
            ss->event_captured[i] = false;
            memset(ss->event_dep[i], 0, sizeof(ss->event_dep[i]));
            return i;
        }
    }
    strcpy(errcode, "ERR_OOM");
    snprintf(errbuf, errsz, "scale8: event pool exhausted");
    return -1;
}

static void rt_scale8_temp_event_free(RtState *st, RtCudaStreamsState *ss, int eid) {
    if (!ss || eid < 1 || eid >= RT_MAX_EVENTS || !ss->event_used[eid]) return;
    if (st->cu.cuEventDestroy_v2 && ss->events[eid]) (void)st->cu.cuEventDestroy_v2(ss->events[eid]);
    ss->events[eid] = NULL;
    ss->event_used[eid] = false;
    ss->event_recorded[eid] = false;
    ss->event_captured[eid] = false;
    memset(ss->event_dep[eid], 0, sizeof(ss->event_dep[eid]));
}

static bool rt_scale8_ev_record_compute(RtState *st, RtCudaStreamsState *ss, int eid,
                                        char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.cuEventRecord(ss->events[eid], st->cu.stream) != CUDA_SUCCESS) {
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "scale8 cuEventRecord failed");
        return false;
    }
    ss->event_recorded[eid] = true;
    ss->event_captured[eid] = false;
    uint64_t *sdep = rt_streams_dep_of_stream(ss, st->cu.stream);
    if (sdep) memcpy(ss->event_dep[eid], sdep, sizeof(ss->event_dep[eid]));
    else memset(ss->event_dep[eid], 0, sizeof(ss->event_dep[eid]));
    return true;
}

/* Helper: run one EP-N forward+backward chunk (either full batch or one micro-chunk when overlapping). */
typedef struct {
    int tokens, tok_off;
    uint64_t x_h, logits_h, dy_h;
    uint64_t route[7];
    uint64_t sorted_x, sorted_y, dsorted_y, dweights, dsorted_x;
    uint64_t send_f, recv_f, local_x, local_y, ret_f;
    uint64_t send_b, recv_b, local_dy, local_dx, ret_b, offs_h;
    uint64_t out_h, dx_h, dgate_h, ddown_h;
    int32_t counts[RT_SCALE8_EP_MAX_WORLD][RT_MOE_MAX_EXPERTS + RT_MOE_EP_FIELDS];
    int32_t source_offsets[RT_MOE_MAX_EXPERTS + 1];
    int32_t expert_offsets[RT_MOE_MAX_EXPERTS + 1];
    int capacity, rows;
} RtMoeEpChunk;

static void rt_moe_ep_chunk_drop(RtState *st, RtMoeEpChunk *c, bool drop_views) {
    if (drop_views) {
        rt_moe_drop(st, c->x_h);
        rt_moe_drop(st, c->logits_h);
        rt_moe_drop(st, c->dy_h);
    }
    for (int i = 0; i < 7; ++i) rt_moe_drop(st, c->route[i]);
    rt_moe_drop(st, c->sorted_x);
    rt_moe_drop(st, c->sorted_y);
    rt_moe_drop(st, c->dsorted_y);
    rt_moe_drop(st, c->dweights);
    rt_moe_drop(st, c->dsorted_x);
    rt_moe_drop(st, c->send_f);
    rt_moe_drop(st, c->recv_f);
    rt_moe_drop(st, c->local_x);
    rt_moe_drop(st, c->local_y);
    rt_moe_drop(st, c->ret_f);
    rt_moe_drop(st, c->send_b);
    rt_moe_drop(st, c->recv_b);
    rt_moe_drop(st, c->local_dy);
    rt_moe_drop(st, c->local_dx);
    rt_moe_drop(st, c->ret_b);
    rt_moe_drop(st, c->offs_h);
    rt_moe_drop(st, c->out_h);
    rt_moe_drop(st, c->dx_h);
    rt_moe_drop(st, c->dgate_h);
    rt_moe_drop(st, c->ddown_h);
}

static bool rt_moe_epn_fwd_bwd_impl(RtState *st, RtDistGroup *pg, int pg_id, int64_t seq,
                                    const uint64_t ins[5], RtMoeLayerShape s, float aux_grad, int overlap,
                                    uint64_t outs[5], char *errcode, char *errbuf, size_t errsz) {
    const int W = pg ? pg->world_size : 1;
    for (int i = 0; i < 5; ++i) outs[i] = 0;
    if (W < 1 || W > RT_SCALE8_EP_MAX_WORLD || !rt_moe_route_shape(s.tokens, s.experts, s.topk) ||
        s.dim < 1 || s.hidden < 1 || s.hidden > INT_MAX / 2 || (s.experts % W) != 0 || !isfinite(aux_grad))
        return rt_moe_fail(errcode, errbuf, errsz, "ERR_INVALID_ARG", "invalid MoE EP-N fwd/bwd shape");
    const int local = s.experts / W;
    int64_t weights;
    if (__builtin_mul_overflow((int64_t)local * s.dim, (int64_t)s.hidden * 2, &weights))
        return rt_moe_fail(errcode, errbuf, errsz, "ERR_INVALID_ARG", "MoE EP-N weight overflow");
    RtSlot *sx = rt_moe_slot(st, ins[0], -1, (int64_t)s.tokens * s.dim, errcode, errbuf, errsz);
    if (!sx) return false;
    RtDtype dtype = sx->dtype;
    if (dtype != DT_F32 && dtype != DT_BF16)
        return rt_moe_fail(errcode, errbuf, errsz, "ERR_INVALID_ARG", "MoE EP-N requires f32 or bf16");
    RtSlot *sl = rt_moe_slot(st, ins[1], -1, (int64_t)s.tokens * s.experts, errcode, errbuf, errsz);
    RtSlot *sg = rt_moe_slot(st, ins[2], dtype, weights, errcode, errbuf, errsz);
    RtSlot *sd = rt_moe_slot(st, ins[3], dtype, weights / 2, errcode, errbuf, errsz);
    RtSlot *sdy = rt_moe_slot(st, ins[4], dtype, (int64_t)s.tokens * s.dim, errcode, errbuf, errsz);
    if (!sl || !sg || !sd || !sdy) return false;

    /* Single-GPU exact path (W == 1) */
    if (!pg || W == 1) {
        uint64_t route[7] = {0}, sorted_x = 0, sorted_y = 0, ub[2] = {0}, gb[3] = {0};
        bool ok = false;
        if (!rt_moe_route(st, ins[1], s.tokens, s.experts, s.topk, route, errcode, errbuf, errsz) ||
            !rt_moe_permute(st, ins[0], route[5], s.tokens, s.topk, s.dim, &sorted_x, errcode, errbuf, errsz)) goto d1;
        {
            uint64_t gin[4] = { sorted_x, route[4], ins[2], ins[3] };
            if (!rt_moe_grouped(st, dtype, gin, s.tokens * s.topk, s.experts, s.dim, s.hidden, &sorted_y,
                                errcode, errbuf, errsz)) goto d1;
        }
        if (!rt_moe_combine(st, sorted_y, route[5], route[1], s.tokens, s.topk, s.dim, &outs[0],
                            errcode, errbuf, errsz)) goto d1;
        {
            uint64_t uin[4] = { ins[4], sorted_y, route[5], route[1] };
            if (!rt_moe_unperm_bwd(st, uin, s.tokens, s.topk, s.dim, ub, errcode, errbuf, errsz)) goto d1;
            uint64_t rin[5] = { route[2], route[0], route[1], route[3], ub[1] };
            if (!rt_moe_router_bwd(st, rin, s.tokens, s.experts, s.topk, aux_grad, &outs[2],
                                   errcode, errbuf, errsz)) goto d1;
            uint64_t bin[5] = { sorted_x, ub[0], route[4], ins[2], ins[3] };
            if (!rt_moe_grouped_bwd(st, dtype, bin, s.tokens * s.topk, s.experts, s.dim, s.hidden, gb,
                                    errcode, errbuf, errsz)) goto d1;
            if (!rt_moe_combine(st, gb[0], route[5], 0, s.tokens, s.topk, s.dim, &outs[1],
                                errcode, errbuf, errsz)) goto d1;
            outs[3] = gb[1]; gb[1] = 0;
            outs[4] = gb[2]; gb[2] = 0;
            ok = true;
        }
    d1:
        rt_moe_drop(st, gb[0]); rt_moe_drop(st, gb[1]); rt_moe_drop(st, gb[2]);
        rt_moe_drop(st, ub[0]); rt_moe_drop(st, ub[1]);
        rt_moe_drop(st, sorted_y); rt_moe_drop(st, sorted_x);
        for (int i = 0; i < 7; ++i) rt_moe_drop(st, route[i]);
        if (!ok) { for (int i = 0; i < 5; ++i) { rt_moe_drop(st, outs[i]); outs[i] = 0; } }
        return ok;
    }

    /* Multi-GPU EP-N forward + backward: 1-chunk sync or 2-chunk async overlapped NCCL_ALLTOALL_ASYNC */
    if (s.tokens < 1) {
        return rt_moe_fail(errcode, errbuf, errsz, "ERR_INVALID_ARG", "MoE EP-N fwd/bwd requires tokens >= 1");
    }
    if (overlap && st->cu.is_capturing) {
        return rt_moe_fail(errcode, errbuf, errsz, "ERR_INVALID_ARG", "MoE EP-N overlap is not allowed during CUDA Graph capture");
    }
    const int nchunks = (overlap && s.tokens >= 2) ? 2 : 1;
    RtCudaStreamsState *ss = NULL;
    int evs[6] = { -1, -1, -1, -1, -1, -1 };
    RtMoeEpChunk ch[2];
    memset(ch, 0, sizeof(ch));
    uint64_t full_route[7] = {0}, full_dw = 0;
    bool ok = false;
    const size_t row_bytes = (size_t)s.dim * rt_dtype_size(dtype);
    const size_t logit_row_bytes = (size_t)s.experts * rt_dtype_size(sl->dtype);
    const int first = pg->rank * local;

    if (nchunks == 2) {
        ss = rt_streams_ensure(st, errcode, errbuf, errsz);
        if (!ss) return false;
        for (int e = 0; e < 6; ++e) {
            evs[e] = rt_scale8_temp_event_alloc(st, ss, errcode, errbuf, errsz);
            if (evs[e] < 0) goto cleanup;
        }
        /* Full-batch router metadata for exact aux_grad dlogits parity */
        if (!rt_moe_route(st, ins[1], s.tokens, s.experts, s.topk, full_route, errcode, errbuf, errsz)) goto cleanup;
        int t0 = s.tokens / 2, t1 = s.tokens - t0;
        ch[0].tokens = t0; ch[0].tok_off = 0;
        ch[1].tokens = t1; ch[1].tok_off = t0;
        for (int c = 0; c < 2; ++c) {
            CUdeviceptr px = rt_moe_alloc(st, dtype, (int64_t)ch[c].tokens * s.dim, &ch[c].x_h, errcode, errbuf, errsz);
            CUdeviceptr pl = px ? rt_moe_alloc(st, sl->dtype, (int64_t)ch[c].tokens * s.experts, &ch[c].logits_h, errcode, errbuf, errsz) : 0;
            CUdeviceptr pdy = pl ? rt_moe_alloc(st, dtype, (int64_t)ch[c].tokens * s.dim, &ch[c].dy_h, errcode, errbuf, errsz) : 0;
            if (!pdy) goto cleanup;
            if (!rt_moe_ep_copy(st, px, sx->dev_ptr + (size_t)ch[c].tok_off * row_bytes, (size_t)ch[c].tokens * row_bytes, errcode, errbuf, errsz) ||
                !rt_moe_ep_copy(st, pl, sl->dev_ptr + (size_t)ch[c].tok_off * logit_row_bytes, (size_t)ch[c].tokens * logit_row_bytes, errcode, errbuf, errsz) ||
                !rt_moe_ep_copy(st, pdy, sdy->dev_ptr + (size_t)ch[c].tok_off * row_bytes, (size_t)ch[c].tokens * row_bytes, errcode, errbuf, errsz))
                goto cleanup;
        }
    } else {
        ch[0].tokens = s.tokens; ch[0].tok_off = 0;
        ch[0].x_h = ins[0]; ch[0].logits_h = ins[1]; ch[0].dy_h = ins[4];
    }

    /* Route, permute, and plan each chunk */
    for (int c = 0; c < nchunks; ++c) {
        RtMoeLayerShape cs = s;
        cs.tokens = ch[c].tokens;
        if (!rt_moe_route(st, ch[c].logits_h, cs.tokens, cs.experts, cs.topk, ch[c].route, errcode, errbuf, errsz) ||
            !rt_moe_permute(st, ch[c].x_h, ch[c].route[5], cs.tokens, cs.topk, cs.dim, &ch[c].sorted_x, errcode, errbuf, errsz) ||
            !rt_moe_epn_plan(st, pg, pg_id, seq + c, dtype, cs, ch[c].route[3], ch[c].counts,
                             ch[c].source_offsets, ch[c].expert_offsets, &ch[c].capacity, errcode, errbuf, errsz))
            goto cleanup;
        ch[c].rows = ch[c].expert_offsets[local];
        if (!rt_moe_alloc(st, DT_I32, local + 1, &ch[c].offs_h, errcode, errbuf, errsz) ||
            !dist_host_to_slot(st, rt_lookup_handle(st, ch[c].offs_h), ch[c].expert_offsets,
                               (size_t)(local + 1) * sizeof(int32_t), errcode, errbuf, errsz)) goto cleanup;
        int64_t padded = 0;
        if (__builtin_mul_overflow((int64_t)W * (int64_t)ch[c].capacity, (int64_t)s.dim, &padded)) {
            rt_moe_fail(errcode, errbuf, errsz, "ERR_INVALID_ARG", "MoE EP-N padded buffer overflow");
            goto cleanup;
        }
        if (!rt_moe_alloc(st, dtype, padded, &ch[c].send_f, errcode, errbuf, errsz) ||
            !rt_moe_alloc(st, dtype, padded, &ch[c].recv_f, errcode, errbuf, errsz) ||
            !rt_moe_alloc(st, dtype, padded, &ch[c].ret_f, errcode, errbuf, errsz) ||
            !rt_moe_alloc(st, dtype, (int64_t)ch[c].tokens * s.topk * s.dim, &ch[c].sorted_y, errcode, errbuf, errsz) ||
            !rt_moe_alloc(st, dtype, (int64_t)ch[c].tokens * s.topk * s.dim, &ch[c].dsorted_x, errcode, errbuf, errsz) ||
            !rt_moe_alloc(st, dtype, padded, &ch[c].send_b, errcode, errbuf, errsz) ||
            !rt_moe_alloc(st, dtype, padded, &ch[c].recv_b, errcode, errbuf, errsz) ||
            !rt_moe_alloc(st, dtype, padded, &ch[c].ret_b, errcode, errbuf, errsz)) goto cleanup;
        if (ch[c].rows > 0) {
            if (!rt_moe_alloc(st, dtype, (int64_t)ch[c].rows * s.dim, &ch[c].local_x, errcode, errbuf, errsz) ||
                !rt_moe_alloc(st, dtype, (int64_t)ch[c].rows * s.dim, &ch[c].local_y, errcode, errbuf, errsz) ||
                !rt_moe_alloc(st, dtype, (int64_t)ch[c].rows * s.dim, &ch[c].local_dy, errcode, errbuf, errsz))
                goto cleanup;
        }
    }

    if (nchunks == 1) {
        /* 1-chunk forward */
        RtMoeEpChunk *c = &ch[0];
        if (c->capacity > 0) {
            uint64_t tmp_h = 0;
            if (!rt_moe_epn_pack(st, W, rt_lookup_handle(st, c->send_f)->dev_ptr, rt_lookup_handle(st, c->sorted_x)->dev_ptr,
                                 c->source_offsets, local, c->capacity, row_bytes, false, errcode, errbuf, errsz) ||
                !rt_nccl_alltoall(st, pg_id, seq + 2, c->send_f, c->recv_f, &tmp_h, errcode, errbuf, errsz)) goto cleanup;
            if (c->rows > 0) {
                if (!rt_moe_epn_reorder(st, W, rt_lookup_handle(st, c->recv_f)->dev_ptr, rt_lookup_handle(st, c->local_x)->dev_ptr,
                                        c->counts, c->expert_offsets, first, local, c->capacity, row_bytes, false,
                                        errcode, errbuf, errsz) ||
                    !rt_moe_experts(st, dtype, rt_lookup_handle(st, c->local_x)->dev_ptr, sg->dev_ptr, sd->dev_ptr,
                                    rt_lookup_handle(st, c->local_y)->dev_ptr, c->expert_offsets, c->rows, local,
                                    s.dim, s.hidden, errcode, errbuf, errsz)) goto cleanup;
            }
            if (!rt_moe_epn_reorder(st, W, rt_lookup_handle(st, c->send_f)->dev_ptr,
                                    c->rows ? rt_lookup_handle(st, c->local_y)->dev_ptr : 0,
                                    c->counts, c->expert_offsets, first, local, c->capacity, row_bytes, true,
                                    errcode, errbuf, errsz) ||
                !rt_nccl_alltoall(st, pg_id, seq + 3, c->send_f, c->ret_f, &tmp_h, errcode, errbuf, errsz) ||
                !rt_moe_epn_pack(st, W, rt_lookup_handle(st, c->ret_f)->dev_ptr, rt_lookup_handle(st, c->sorted_y)->dev_ptr,
                                 c->source_offsets, local, c->capacity, row_bytes, true, errcode, errbuf, errsz)) goto cleanup;
        }
        if (!rt_moe_combine(st, c->sorted_y, c->route[5], c->route[1], s.tokens, s.topk, s.dim, &outs[0],
                            errcode, errbuf, errsz)) goto cleanup;
        /* 1-chunk backward */
        uint64_t uin[4] = { ins[4], c->sorted_y, c->route[5], c->route[1] }, ub[2] = {0};
        if (!rt_moe_unperm_bwd(st, uin, s.tokens, s.topk, s.dim, ub, errcode, errbuf, errsz)) goto cleanup;
        c->dsorted_y = ub[0]; c->dweights = ub[1];
        uint64_t rin[5] = { c->route[2], c->route[0], c->route[1], c->route[3], c->dweights };
        if (!rt_moe_router_bwd(st, rin, s.tokens, s.experts, s.topk, aux_grad, &outs[2], errcode, errbuf, errsz)) goto cleanup;
        if (c->capacity > 0) {
            uint64_t tmp_h = 0, gb[3] = {0};
            if (!rt_moe_epn_pack(st, W, rt_lookup_handle(st, c->send_b)->dev_ptr, rt_lookup_handle(st, c->dsorted_y)->dev_ptr,
                                 c->source_offsets, local, c->capacity, row_bytes, false, errcode, errbuf, errsz) ||
                !rt_nccl_alltoall(st, pg_id, seq + 4, c->send_b, c->recv_b, &tmp_h, errcode, errbuf, errsz)) goto cleanup;
            if (c->rows > 0) {
                if (!rt_moe_epn_reorder(st, W, rt_lookup_handle(st, c->recv_b)->dev_ptr, rt_lookup_handle(st, c->local_dy)->dev_ptr,
                                        c->counts, c->expert_offsets, first, local, c->capacity, row_bytes, false,
                                        errcode, errbuf, errsz)) goto cleanup;
                uint64_t bin[5] = { c->local_x, c->local_dy, c->offs_h, ins[2], ins[3] };
                if (!rt_moe_grouped_bwd(st, dtype, bin, c->rows, local, s.dim, s.hidden, gb, errcode, errbuf, errsz)) goto cleanup;
                c->local_dx = gb[0]; outs[3] = gb[1]; outs[4] = gb[2];
            } else {
                CUdeviceptr dg = rt_moe_alloc(st, dtype, weights, &outs[3], errcode, errbuf, errsz);
                CUdeviceptr dd = dg ? rt_moe_alloc(st, dtype, weights / 2, &outs[4], errcode, errbuf, errsz) : 0;
                if (!dd || !rt_moe_zero(st, dg, (size_t)weights * rt_dtype_size(dtype), errcode, errbuf, errsz) ||
                    !rt_moe_zero(st, dd, (size_t)(weights / 2) * rt_dtype_size(dtype), errcode, errbuf, errsz)) goto cleanup;
            }
            if (!rt_moe_epn_reorder(st, W, rt_lookup_handle(st, c->send_b)->dev_ptr,
                                    c->rows ? rt_lookup_handle(st, c->local_dx)->dev_ptr : 0,
                                    c->counts, c->expert_offsets, first, local, c->capacity, row_bytes, true,
                                    errcode, errbuf, errsz) ||
                !rt_nccl_alltoall(st, pg_id, seq + 5, c->send_b, c->ret_b, &tmp_h, errcode, errbuf, errsz) ||
                !rt_moe_epn_pack(st, W, rt_lookup_handle(st, c->ret_b)->dev_ptr, rt_lookup_handle(st, c->dsorted_x)->dev_ptr,
                                 c->source_offsets, local, c->capacity, row_bytes, true, errcode, errbuf, errsz)) goto cleanup;
        } else {
            CUdeviceptr dg = rt_moe_alloc(st, dtype, weights, &outs[3], errcode, errbuf, errsz);
            CUdeviceptr dd = dg ? rt_moe_alloc(st, dtype, weights / 2, &outs[4], errcode, errbuf, errsz) : 0;
            if (!dd || !rt_moe_zero(st, dg, (size_t)weights * rt_dtype_size(dtype), errcode, errbuf, errsz) ||
                !rt_moe_zero(st, dd, (size_t)(weights / 2) * rt_dtype_size(dtype), errcode, errbuf, errsz)) goto cleanup;
        }
        if (!rt_moe_combine(st, c->dsorted_x, c->route[5], 0, s.tokens, s.topk, s.dim, &outs[1],
                            errcode, errbuf, errsz)) goto cleanup;
        ok = true;
    } else {
        /* 2-chunk pipelined async overlapped NCCL_ALLTOALL_ASYNC forward + backward! */
        /* evs[0]=pack_a, evs[1]=disp_a, evs[2]=pack_b, evs[3]=disp_b, evs[4]=exp_a/comb_a, evs[5]=exp_b/comb_b */
        /* FWD Stage 1: pack A -> async dispatch A || pack B -> async dispatch B */
        if (ch[0].capacity > 0) {
            if (!rt_moe_epn_pack(st, W, rt_lookup_handle(st, ch[0].send_f)->dev_ptr, rt_lookup_handle(st, ch[0].sorted_x)->dev_ptr,
                                 ch[0].source_offsets, local, ch[0].capacity, row_bytes, false, errcode, errbuf, errsz) ||
                !rt_scale8_ev_record_compute(st, ss, evs[0], errcode, errbuf, errsz) ||
                !rt_nccl_alltoall_async(st, pg_id, ch[0].send_f, ch[0].recv_f, evs[0], evs[1], errcode, errbuf, errsz))
                goto cleanup;
        }
        if (ch[1].capacity > 0) {
            if (!rt_moe_epn_pack(st, W, rt_lookup_handle(st, ch[1].send_f)->dev_ptr, rt_lookup_handle(st, ch[1].sorted_x)->dev_ptr,
                                 ch[1].source_offsets, local, ch[1].capacity, row_bytes, false, errcode, errbuf, errsz) ||
                !rt_scale8_ev_record_compute(st, ss, evs[2], errcode, errbuf, errsz) ||
                !rt_nccl_alltoall_async(st, pg_id, ch[1].send_f, ch[1].recv_f, evs[2], evs[3], errcode, errbuf, errsz))
                goto cleanup;
        }
        /* FWD Stage 2: wait disp A -> experts A (overlaps disp B!) -> async combine A */
        if (ch[0].capacity > 0) {
            if (!rt_streams_wait_event_on(st, ss, st->cu.stream, evs[1], errcode, errbuf, errsz)) goto cleanup;
            if (ch[0].rows > 0) {
                if (!rt_moe_epn_reorder(st, W, rt_lookup_handle(st, ch[0].recv_f)->dev_ptr, rt_lookup_handle(st, ch[0].local_x)->dev_ptr,
                                        ch[0].counts, ch[0].expert_offsets, first, local, ch[0].capacity, row_bytes, false,
                                        errcode, errbuf, errsz) ||
                    !rt_moe_experts(st, dtype, rt_lookup_handle(st, ch[0].local_x)->dev_ptr, sg->dev_ptr, sd->dev_ptr,
                                    rt_lookup_handle(st, ch[0].local_y)->dev_ptr, ch[0].expert_offsets, ch[0].rows, local,
                                    s.dim, s.hidden, errcode, errbuf, errsz)) goto cleanup;
            }
            if (!rt_moe_epn_reorder(st, W, rt_lookup_handle(st, ch[0].send_f)->dev_ptr,
                                    ch[0].rows ? rt_lookup_handle(st, ch[0].local_y)->dev_ptr : 0,
                                    ch[0].counts, ch[0].expert_offsets, first, local, ch[0].capacity, row_bytes, true,
                                    errcode, errbuf, errsz) ||
                !rt_scale8_ev_record_compute(st, ss, evs[0], errcode, errbuf, errsz) ||
                !rt_nccl_alltoall_async(st, pg_id, ch[0].send_f, ch[0].ret_f, evs[0], evs[4], errcode, errbuf, errsz))
                goto cleanup;
        }
        /* FWD Stage 3: wait disp B -> experts B (overlaps combine A!) -> async combine B */
        if (ch[1].capacity > 0) {
            if (!rt_streams_wait_event_on(st, ss, st->cu.stream, evs[3], errcode, errbuf, errsz)) goto cleanup;
            if (ch[1].rows > 0) {
                if (!rt_moe_epn_reorder(st, W, rt_lookup_handle(st, ch[1].recv_f)->dev_ptr, rt_lookup_handle(st, ch[1].local_x)->dev_ptr,
                                        ch[1].counts, ch[1].expert_offsets, first, local, ch[1].capacity, row_bytes, false,
                                        errcode, errbuf, errsz) ||
                    !rt_moe_experts(st, dtype, rt_lookup_handle(st, ch[1].local_x)->dev_ptr, sg->dev_ptr, sd->dev_ptr,
                                    rt_lookup_handle(st, ch[1].local_y)->dev_ptr, ch[1].expert_offsets, ch[1].rows, local,
                                    s.dim, s.hidden, errcode, errbuf, errsz)) goto cleanup;
            }
            if (!rt_moe_epn_reorder(st, W, rt_lookup_handle(st, ch[1].send_f)->dev_ptr,
                                    ch[1].rows ? rt_lookup_handle(st, ch[1].local_y)->dev_ptr : 0,
                                    ch[1].counts, ch[1].expert_offsets, first, local, ch[1].capacity, row_bytes, true,
                                    errcode, errbuf, errsz) ||
                !rt_scale8_ev_record_compute(st, ss, evs[2], errcode, errbuf, errsz) ||
                !rt_nccl_alltoall_async(st, pg_id, ch[1].send_f, ch[1].ret_f, evs[2], evs[5], errcode, errbuf, errsz))
                goto cleanup;
        }
        /* FWD Stage 4 + BWD Stage 1: unpack & combine A + unperm_bwd A + async bwd dispatch A (overlaps combine B!) */
        if (ch[0].capacity > 0 && !rt_streams_wait_event_on(st, ss, st->cu.stream, evs[4], errcode, errbuf, errsz)) goto cleanup;
        if (ch[0].capacity > 0 &&
            !rt_moe_epn_pack(st, W, rt_lookup_handle(st, ch[0].ret_f)->dev_ptr, rt_lookup_handle(st, ch[0].sorted_y)->dev_ptr,
                             ch[0].source_offsets, local, ch[0].capacity, row_bytes, true, errcode, errbuf, errsz)) goto cleanup;
        if (!rt_moe_combine(st, ch[0].sorted_y, ch[0].route[5], ch[0].route[1], ch[0].tokens, s.topk, s.dim, &ch[0].out_h,
                            errcode, errbuf, errsz)) goto cleanup;
        {
            uint64_t uin[4] = { ch[0].dy_h, ch[0].sorted_y, ch[0].route[5], ch[0].route[1] }, ub[2] = {0};
            if (!rt_moe_unperm_bwd(st, uin, ch[0].tokens, s.topk, s.dim, ub, errcode, errbuf, errsz)) goto cleanup;
            ch[0].dsorted_y = ub[0]; ch[0].dweights = ub[1];
        }
        if (ch[0].capacity > 0) {
            if (!rt_moe_epn_pack(st, W, rt_lookup_handle(st, ch[0].send_b)->dev_ptr, rt_lookup_handle(st, ch[0].dsorted_y)->dev_ptr,
                                 ch[0].source_offsets, local, ch[0].capacity, row_bytes, false, errcode, errbuf, errsz) ||
                !rt_scale8_ev_record_compute(st, ss, evs[0], errcode, errbuf, errsz) ||
                !rt_nccl_alltoall_async(st, pg_id, ch[0].send_b, ch[0].recv_b, evs[0], evs[1], errcode, errbuf, errsz))
                goto cleanup;
        }
        /* Finish combine B + unperm_bwd B + async bwd dispatch B (overlaps bwd dispatch A!) */
        if (ch[1].capacity > 0 && !rt_streams_wait_event_on(st, ss, st->cu.stream, evs[5], errcode, errbuf, errsz)) goto cleanup;
        if (ch[1].capacity > 0 &&
            !rt_moe_epn_pack(st, W, rt_lookup_handle(st, ch[1].ret_f)->dev_ptr, rt_lookup_handle(st, ch[1].sorted_y)->dev_ptr,
                             ch[1].source_offsets, local, ch[1].capacity, row_bytes, true, errcode, errbuf, errsz)) goto cleanup;
        if (!rt_moe_combine(st, ch[1].sorted_y, ch[1].route[5], ch[1].route[1], ch[1].tokens, s.topk, s.dim, &ch[1].out_h,
                            errcode, errbuf, errsz)) goto cleanup;
        {
            uint64_t uin[4] = { ch[1].dy_h, ch[1].sorted_y, ch[1].route[5], ch[1].route[1] }, ub[2] = {0};
            if (!rt_moe_unperm_bwd(st, uin, ch[1].tokens, s.topk, s.dim, ub, errcode, errbuf, errsz)) goto cleanup;
            ch[1].dsorted_y = ub[0]; ch[1].dweights = ub[1];
        }
        if (ch[1].capacity > 0) {
            if (!rt_moe_epn_pack(st, W, rt_lookup_handle(st, ch[1].send_b)->dev_ptr, rt_lookup_handle(st, ch[1].dsorted_y)->dev_ptr,
                                 ch[1].source_offsets, local, ch[1].capacity, row_bytes, false, errcode, errbuf, errsz) ||
                !rt_scale8_ev_record_compute(st, ss, evs[2], errcode, errbuf, errsz) ||
                !rt_nccl_alltoall_async(st, pg_id, ch[1].send_b, ch[1].recv_b, evs[2], evs[3], errcode, errbuf, errsz))
                goto cleanup;
        }
        /* Assemble full out and full router backward dlogits */
        CUdeviceptr pout = rt_moe_alloc(st, dtype, (int64_t)s.tokens * s.dim, &outs[0], errcode, errbuf, errsz);
        CUdeviceptr pdw = pout ? rt_moe_alloc(st, DT_F32, (int64_t)s.tokens * s.topk, &full_dw, errcode, errbuf, errsz) : 0;
        if (!pdw) goto cleanup;
        for (int c = 0; c < 2; ++c) {
            if (!rt_moe_ep_copy(st, pout + (size_t)ch[c].tok_off * row_bytes,
                                rt_lookup_handle(st, ch[c].out_h)->dev_ptr, (size_t)ch[c].tokens * row_bytes,
                                errcode, errbuf, errsz) ||
                !rt_moe_ep_copy(st, pdw + (size_t)ch[c].tok_off * (size_t)s.topk * sizeof(float),
                                rt_lookup_handle(st, ch[c].dweights)->dev_ptr,
                                (size_t)ch[c].tokens * (size_t)s.topk * sizeof(float), errcode, errbuf, errsz))
                goto cleanup;
        }
        {
            uint64_t rin[5] = { full_route[2], full_route[0], full_route[1], full_route[3], full_dw };
            if (!rt_moe_router_bwd(st, rin, s.tokens, s.experts, s.topk, aux_grad, &outs[2], errcode, errbuf, errsz))
                goto cleanup;
        }
        /* BWD Stage 2: wait bwd disp A -> experts_bwd A (overlaps bwd disp B!) -> async bwd combine A */
        if (ch[0].capacity > 0 && !rt_streams_wait_event_on(st, ss, st->cu.stream, evs[1], errcode, errbuf, errsz)) goto cleanup;
        if (ch[0].rows > 0) {
            uint64_t gb[3] = {0};
            if (!rt_moe_epn_reorder(st, W, rt_lookup_handle(st, ch[0].recv_b)->dev_ptr, rt_lookup_handle(st, ch[0].local_dy)->dev_ptr,
                                    ch[0].counts, ch[0].expert_offsets, first, local, ch[0].capacity, row_bytes, false,
                                    errcode, errbuf, errsz)) goto cleanup;
            uint64_t bin[5] = { ch[0].local_x, ch[0].local_dy, ch[0].offs_h, ins[2], ins[3] };
            if (!rt_moe_grouped_bwd(st, dtype, bin, ch[0].rows, local, s.dim, s.hidden, gb, errcode, errbuf, errsz)) goto cleanup;
            ch[0].local_dx = gb[0]; ch[0].dgate_h = gb[1]; ch[0].ddown_h = gb[2];
        } else {
            CUdeviceptr dg = rt_moe_alloc(st, dtype, weights, &ch[0].dgate_h, errcode, errbuf, errsz);
            CUdeviceptr dd = dg ? rt_moe_alloc(st, dtype, weights / 2, &ch[0].ddown_h, errcode, errbuf, errsz) : 0;
            if (!dd || !rt_moe_zero(st, dg, (size_t)weights * rt_dtype_size(dtype), errcode, errbuf, errsz) ||
                !rt_moe_zero(st, dd, (size_t)(weights / 2) * rt_dtype_size(dtype), errcode, errbuf, errsz)) goto cleanup;
        }
        if (ch[0].capacity > 0) {
            if (!rt_moe_epn_reorder(st, W, rt_lookup_handle(st, ch[0].send_b)->dev_ptr,
                                    ch[0].rows ? rt_lookup_handle(st, ch[0].local_dx)->dev_ptr : 0,
                                    ch[0].counts, ch[0].expert_offsets, first, local, ch[0].capacity, row_bytes, true,
                                    errcode, errbuf, errsz) ||
                !rt_scale8_ev_record_compute(st, ss, evs[0], errcode, errbuf, errsz) ||
                !rt_nccl_alltoall_async(st, pg_id, ch[0].send_b, ch[0].ret_b, evs[0], evs[4], errcode, errbuf, errsz))
                goto cleanup;
        }
        /* BWD Stage 3: wait bwd disp B -> experts_bwd B (overlaps bwd combine A!) -> async bwd combine B */
        if (ch[1].capacity > 0 && !rt_streams_wait_event_on(st, ss, st->cu.stream, evs[3], errcode, errbuf, errsz)) goto cleanup;
        if (ch[1].rows > 0) {
            uint64_t gb[3] = {0};
            if (!rt_moe_epn_reorder(st, W, rt_lookup_handle(st, ch[1].recv_b)->dev_ptr, rt_lookup_handle(st, ch[1].local_dy)->dev_ptr,
                                    ch[1].counts, ch[1].expert_offsets, first, local, ch[1].capacity, row_bytes, false,
                                    errcode, errbuf, errsz)) goto cleanup;
            uint64_t bin[5] = { ch[1].local_x, ch[1].local_dy, ch[1].offs_h, ins[2], ins[3] };
            if (!rt_moe_grouped_bwd(st, dtype, bin, ch[1].rows, local, s.dim, s.hidden, gb, errcode, errbuf, errsz)) goto cleanup;
            ch[1].local_dx = gb[0]; ch[1].dgate_h = gb[1]; ch[1].ddown_h = gb[2];
            if (!rt_scale8_add_inplace(st, ch[0].dgate_h, ch[1].dgate_h, weights, errcode, errbuf, errsz) ||
                !rt_scale8_add_inplace(st, ch[0].ddown_h, ch[1].ddown_h, weights / 2, errcode, errbuf, errsz)) goto cleanup;
        }
        if (ch[1].capacity > 0) {
            if (!rt_moe_epn_reorder(st, W, rt_lookup_handle(st, ch[1].send_b)->dev_ptr,
                                    ch[1].rows ? rt_lookup_handle(st, ch[1].local_dx)->dev_ptr : 0,
                                    ch[1].counts, ch[1].expert_offsets, first, local, ch[1].capacity, row_bytes, true,
                                    errcode, errbuf, errsz) ||
                !rt_scale8_ev_record_compute(st, ss, evs[2], errcode, errbuf, errsz) ||
                !rt_nccl_alltoall_async(st, pg_id, ch[1].send_b, ch[1].ret_b, evs[2], evs[5], errcode, errbuf, errsz))
                goto cleanup;
        }
        /* BWD Stage 4: unpack + permute_bwd A & B -> assemble full dx */
        if (ch[0].capacity > 0 && !rt_streams_wait_event_on(st, ss, st->cu.stream, evs[4], errcode, errbuf, errsz)) goto cleanup;
        if (ch[0].capacity > 0 &&
            !rt_moe_epn_pack(st, W, rt_lookup_handle(st, ch[0].ret_b)->dev_ptr, rt_lookup_handle(st, ch[0].dsorted_x)->dev_ptr,
                             ch[0].source_offsets, local, ch[0].capacity, row_bytes, true, errcode, errbuf, errsz)) goto cleanup;
        if (!rt_moe_combine(st, ch[0].dsorted_x, ch[0].route[5], 0, ch[0].tokens, s.topk, s.dim, &ch[0].dx_h,
                            errcode, errbuf, errsz)) goto cleanup;
        if (ch[1].capacity > 0 && !rt_streams_wait_event_on(st, ss, st->cu.stream, evs[5], errcode, errbuf, errsz)) goto cleanup;
        if (ch[1].capacity > 0 &&
            !rt_moe_epn_pack(st, W, rt_lookup_handle(st, ch[1].ret_b)->dev_ptr, rt_lookup_handle(st, ch[1].dsorted_x)->dev_ptr,
                             ch[1].source_offsets, local, ch[1].capacity, row_bytes, true, errcode, errbuf, errsz)) goto cleanup;
        if (!rt_moe_combine(st, ch[1].dsorted_x, ch[1].route[5], 0, ch[1].tokens, s.topk, s.dim, &ch[1].dx_h,
                            errcode, errbuf, errsz)) goto cleanup;
        CUdeviceptr pdx = rt_moe_alloc(st, dtype, (int64_t)s.tokens * s.dim, &outs[1], errcode, errbuf, errsz);
        if (!pdx) goto cleanup;
        for (int c = 0; c < 2; ++c) {
            if (!rt_moe_ep_copy(st, pdx + (size_t)ch[c].tok_off * row_bytes,
                                rt_lookup_handle(st, ch[c].dx_h)->dev_ptr, (size_t)ch[c].tokens * row_bytes,
                                errcode, errbuf, errsz)) goto cleanup;
        }
        outs[3] = ch[0].dgate_h; ch[0].dgate_h = 0;
        outs[4] = ch[0].ddown_h; ch[0].ddown_h = 0;
        ok = true;
    }

cleanup:
    if (nchunks == 2 && ss) {
        char ec_cl[64] = {0}, eb_cl[256] = {0};
        (void)rt_streams_wait_bounded(st, ss, NULL, NULL, pg_id, "moe epn overlap cleanup",
                                      ec_cl, eb_cl, sizeof(eb_cl));
        if (!st->poisoned && !st->cu.is_capturing) (void)rt_cuda_sync(st);
        for (int e = 0; e < 6; ++e) rt_scale8_temp_event_free(st, ss, evs[e]);
    }
    rt_moe_drop(st, full_dw);
    for (int i = 0; i < 7; ++i) rt_moe_drop(st, full_route[i]);
    for (int c = 0; c < nchunks; ++c) rt_moe_ep_chunk_drop(st, &ch[c], nchunks == 2);
    if (!ok) {
        for (int i = 0; i < 5; ++i) { rt_moe_drop(st, outs[i]); outs[i] = 0; }
    }
    return ok;
}

/* -------------------------------------------------------------------------
 * Dispatcher
 * ------------------------------------------------------------------------- */

static int rt_cuda_8gpu_scale_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                           char *payload, size_t payload_sz,
                                           char *errcode, char *errbuf, size_t errsz) {
    if (strcmp(verb, "SCALE8_PREPARE") == 0) {
        if (ntoks != 3) {
            strcpy(errcode, "ERR_PARSE");
            snprintf(errbuf, errsz, "SCALE8_PREPARE takes no arguments");
            return -1;
        }
        return rt_scale8_ensure_mod(st, errcode, errbuf, errsz) ? 1 : -1;
    }

    if (strcmp(verb, "RING_ATTN_MERGE") == 0) {
        uint64_t h_oacc = 0, h_lacc = 0, h_oblk = 0, h_lblk = 0;
        int64_t rows = 0;
        int d = 0;
        if (ntoks != 9 || !rt_parse_u64(toks[3], &h_oacc) || !rt_parse_u64(toks[4], &h_lacc) ||
            !rt_parse_u64(toks[5], &h_oblk) || !rt_parse_u64(toks[6], &h_lblk) ||
            !rt_parse_i64(toks[7], &rows) || !rt_parse_int(toks[8], &d) || rows <= 0 || d <= 0) {
            strcpy(errcode, "ERR_PARSE");
            snprintf(errbuf, errsz, "RING_ATTN_MERGE expects o_acc lse_acc o_blk lse_blk rows D");
            return -1;
        }
        RtSlot *oa = rt_lookup_handle(st, h_oacc), *la = rt_lookup_handle(st, h_lacc);
        RtSlot *ob = rt_lookup_handle(st, h_oblk), *lb = rt_lookup_handle(st, h_lblk);
        if (!oa || !la || !ob || !lb) {
            strcpy(errcode, "ERR_STALE_HANDLE");
            snprintf(errbuf, errsz, "RING_ATTN_MERGE: stale handle");
            return -1;
        }
        int64_t need_od = 0;
        size_t ob_align = (ob->dtype == DT_BF16) ? 2u : 4u;
        if (!oa->is_cuda || !la->is_cuda || !ob->is_cuda || !lb->is_cuda ||
            oa->dtype != DT_F32 || la->dtype != DT_F32 || lb->dtype != DT_F32 ||
            (ob->dtype != DT_F32 && ob->dtype != DT_BF16) ||
            __builtin_mul_overflow(rows, (int64_t)d, &need_od) ||
            oa->numel < need_od || ob->numel < need_od || la->numel < rows || lb->numel < rows ||
            (((uint64_t)oa->dev_ptr & 3ULL) != 0ULL) || (((uint64_t)la->dev_ptr & 3ULL) != 0ULL) ||
            (((uint64_t)lb->dev_ptr & 3ULL) != 0ULL) || (((uint64_t)ob->dev_ptr & (uint64_t)(ob_align - 1u)) != 0ULL) ||
            rt_scale8_overlap(oa, la) || rt_scale8_overlap(oa, ob) || rt_scale8_overlap(oa, lb) ||
            rt_scale8_overlap(la, ob) || rt_scale8_overlap(la, lb)) {
            strcpy(errcode, "ERR_INVALID_ARG");
            snprintf(errbuf, errsz, "RING_ATTN_MERGE: invalid slot dtype, size, alignment, or aliasing");
            return -1;
        }
        if (!rt_scale8_ensure_mod(st, errcode, errbuf, errsz)) return -1;
        uint64_t urows = (uint64_t)rows;
        uint32_t ud = (uint32_t)d;
        bool use_v4 = (ob->dtype == DT_BF16) && ((ud & 3u) == 0u) &&
                      (((uint64_t)oa->dev_ptr & 15ULL) == 0ULL) && (((uint64_t)ob->dev_ptr & 7ULL) == 0ULL);
        unsigned int gx, bx;
        CUfunction fn;
        RtScale8Mod *s8 = (RtScale8Mod *)st->scale8_state;
        if (use_v4) {
            uint64_t gx64 = (urows + 3ULL) / 4ULL;
            gx = (gx64 > 65535ULL) ? 65535u : (unsigned int)gx64;
            bx = 128u;
            fn = s8->fn_merge_bf16_v4;
        } else {
            gx = (urows > 65535ULL) ? 65535u : (unsigned int)urows;
            bx = (ud <= 32u) ? 32u : (ud <= 64u ? 64u : 128u);
            fn = (ob->dtype == DT_BF16) ? s8->fn_merge_bf16 : s8->fn_merge_f32;
        }
        void *params[6] = { &oa->dev_ptr, &la->dev_ptr, &ob->dev_ptr, &lb->dev_ptr, &urows, &ud };
        CUresult r = st->cu.cuLaunchKernel(fn, gx, 1u, 1u, bx, 1u, 1u, 0u, st->cu.stream, params, NULL);
        if (r != CUDA_SUCCESS) {
            rt_cgraph_mark_failed(st);
            strcpy(errcode, "ERR_CUDA");
            snprintf(errbuf, errsz, "RING_ATTN_MERGE launch failed: %d", (int)r);
            return -1;
        }
        st->cuda_launches++;
        return 1;
    }

    if (strcmp(verb, "RING_ATTN_LSE_TO_NORM") == 0) {
        uint64_t h_lse = 0, h_norm = 0;
        int64_t rows = 0;
        int is_bf16 = 0;
        if (ntoks != 7 || !rt_parse_u64(toks[3], &h_lse) || !rt_parse_u64(toks[4], &h_norm) ||
            !rt_parse_i64(toks[5], &rows) || !rt_parse_int(toks[6], &is_bf16) ||
            rows <= 0 || (is_bf16 != 0 && is_bf16 != 1)) {
            strcpy(errcode, "ERR_PARSE");
            snprintf(errbuf, errsz, "RING_ATTN_LSE_TO_NORM expects lse norm rows is_bf16");
            return -1;
        }
        RtSlot *sl = rt_lookup_handle(st, h_lse), *sn = rt_lookup_handle(st, h_norm);
        if (!sl || !sn) {
            strcpy(errcode, "ERR_STALE_HANDLE");
            snprintf(errbuf, errsz, "RING_ATTN_LSE_TO_NORM: stale handle");
            return -1;
        }
        int64_t need_norm = 0;
        if (!sl->is_cuda || !sn->is_cuda || sl->dtype != DT_F32 || sn->dtype != DT_F32 ||
            (((uint64_t)sl->dev_ptr & 3ULL) != 0ULL) || (((uint64_t)sn->dev_ptr & 7ULL) != 0ULL) ||
            rt_scale8_overlap(sl, sn) || __builtin_mul_overflow(rows, (int64_t)2, &need_norm) ||
            sl->numel < rows || sn->numel < need_norm) {
            strcpy(errcode, "ERR_INVALID_ARG");
            snprintf(errbuf, errsz, "RING_ATTN_LSE_TO_NORM: invalid slot dtype, size, alignment, or aliasing");
            return -1;
        }
        if (!rt_scale8_ensure_mod(st, errcode, errbuf, errsz)) return -1;
        uint64_t urows = (uint64_t)rows;
        /* origin/main rt_cuda_flash_attn.h uses natural-log norm (score - rn.x) for both f32 and bf16 */
        uint32_t bf = 0u;
        (void)is_bf16;
        uint64_t gx64 = (urows + 255ULL) / 256ULL;
        unsigned int gx = gx64 > 65535ULL ? 65535u : (unsigned int)gx64;
        void *params[4] = { &sl->dev_ptr, &sn->dev_ptr, &urows, &bf };
        RtScale8Mod *s8 = (RtScale8Mod *)st->scale8_state;
        CUresult r = st->cu.cuLaunchKernel(s8->fn_lse_to_norm, gx, 1u, 1u, 256u, 1u, 1u, 0u,
                                           st->cu.stream, params, NULL);
        if (r != CUDA_SUCCESS) {
            rt_cgraph_mark_failed(st);
            strcpy(errcode, "ERR_CUDA");
            snprintf(errbuf, errsz, "RING_ATTN_LSE_TO_NORM launch failed: %d", (int)r);
            return -1;
        }
        st->cuda_launches++;
        return 1;
    }

    if (strcmp(verb, "SCALE8_ADD_INPLACE") == 0) {
        uint64_t h_dst = 0, h_src = 0;
        int64_t n = 0;
        if (ntoks != 6 || !rt_parse_u64(toks[3], &h_dst) || !rt_parse_u64(toks[4], &h_src) ||
            !rt_parse_i64(toks[5], &n)) {
            strcpy(errcode, "ERR_PARSE");
            snprintf(errbuf, errsz, "SCALE8_ADD_INPLACE expects dst src n");
            return -1;
        }
        return rt_scale8_add_inplace(st, h_dst, h_src, n, errcode, errbuf, errsz) ? 1 : -1;
    }

    if (strcmp(verb, "RING_ATTN_SLICE_SEQ") == 0) {
        uint64_t h_src = 0, h_dst = 0;
        int64_t bh = 0, s_src = 0, s_dst = 0, src_off = 0, dst_off = 0, s_cnt = 0, d = 0;
        int64_t src_end = 0, dst_end = 0;
        if (ntoks != 12 || !rt_parse_u64(toks[3], &h_src) || !rt_parse_u64(toks[4], &h_dst) ||
            !rt_parse_i64(toks[5], &bh) || !rt_parse_i64(toks[6], &s_src) || !rt_parse_i64(toks[7], &s_dst) ||
            !rt_parse_i64(toks[8], &src_off) || !rt_parse_i64(toks[9], &dst_off) ||
            !rt_parse_i64(toks[10], &s_cnt) || !rt_parse_i64(toks[11], &d) ||
            bh <= 0 || s_src <= 0 || s_dst <= 0 || src_off < 0 || dst_off < 0 || s_cnt <= 0 || d <= 0 ||
            __builtin_add_overflow(src_off, s_cnt, &src_end) || src_end > s_src ||
            __builtin_add_overflow(dst_off, s_cnt, &dst_end) || dst_end > s_dst) {
            strcpy(errcode, "ERR_PARSE");
            snprintf(errbuf, errsz, "RING_ATTN_SLICE_SEQ expects src dst bh s_src s_dst src_off dst_off s_cnt d");
            return -1;
        }
        RtSlot *sslot = rt_lookup_handle(st, h_src), *dslot = rt_lookup_handle(st, h_dst);
        if (!sslot || !dslot) {
            strcpy(errcode, "ERR_STALE_HANDLE");
            snprintf(errbuf, errsz, "RING_ATTN_SLICE_SEQ: stale handle");
            return -1;
        }
        size_t es = rt_dtype_size(sslot->dtype);
        int64_t src_bh_s = 0, src_need = 0, dst_bh_s = 0, dst_need = 0;
        uint64_t d_bytes = 0;
        if (!sslot->is_cuda || !dslot->is_cuda || rt_scale8_overlap(sslot, dslot) || sslot->dtype != dslot->dtype ||
            (((uint64_t)sslot->dev_ptr & 3ULL) != 0ULL) || (((uint64_t)dslot->dev_ptr & 3ULL) != 0ULL) ||
            __builtin_mul_overflow((uint64_t)d, (uint64_t)es, &d_bytes) || (d_bytes % 4ULL) != 0ULL ||
            __builtin_mul_overflow(bh, s_src, &src_bh_s) || __builtin_mul_overflow(src_bh_s, d, &src_need) ||
            __builtin_mul_overflow(bh, s_dst, &dst_bh_s) || __builtin_mul_overflow(dst_bh_s, d, &dst_need) ||
            sslot->numel < src_need || dslot->numel < dst_need) {
            strcpy(errcode, "ERR_INVALID_ARG");
            snprintf(errbuf, errsz, "RING_ATTN_SLICE_SEQ: incompatible slots, overflow, aliasing, or unaligned D");
            return -1;
        }
        if (!rt_scale8_ensure_mod(st, errcode, errbuf, errsz)) return -1;
        uint64_t ubh = (uint64_t)bh, uss = (uint64_t)s_src, usd = (uint64_t)s_dst;
        uint64_t uso = (uint64_t)src_off, udo = (uint64_t)dst_off, usc = (uint64_t)s_cnt;
        uint64_t udw = d_bytes / 4ULL;
        uint64_t total_hs = 0, total = 0;
        if (__builtin_mul_overflow(ubh, usc, &total_hs) || __builtin_mul_overflow(total_hs, udw, &total)) {
            strcpy(errcode, "ERR_INVALID_ARG");
            snprintf(errbuf, errsz, "RING_ATTN_SLICE_SEQ: element count overflow");
            return -1;
        }
        uint64_t gx64 = (total - 1ULL) / 256ULL + 1ULL;
        unsigned int gx = gx64 > 65535ULL ? 65535u : (unsigned int)gx64;
        void *params[9] = { &sslot->dev_ptr, &dslot->dev_ptr, &ubh, &uss, &usd, &uso, &udo, &usc, &udw };
        RtScale8Mod *s8 = (RtScale8Mod *)st->scale8_state;
        CUresult r = st->cu.cuLaunchKernel(s8->fn_slice_seq, gx, 1u, 1u, 256u, 1u, 1u, 0u,
                                           st->cu.stream, params, NULL);
        if (r != CUDA_SUCCESS) {
            rt_cgraph_mark_failed(st);
            strcpy(errcode, "ERR_CUDA");
            snprintf(errbuf, errsz, "RING_ATTN_SLICE_SEQ launch failed: %d", (int)r);
            return -1;
        }
        st->cuda_launches++;
        return 1;
    }

    if (strcmp(verb, "NCCL_RING_EXCHANGE_ASYNC") == 0) {
        int pg_id = 0, send_peer = 0, recv_peer = 0, wait_eid = 0, done_eid = 0, n_pairs = 0;
        if (ntoks < 9 || !rt_parse_int(toks[3], &pg_id) || !rt_parse_int(toks[4], &send_peer) ||
            !rt_parse_int(toks[5], &recv_peer) || !rt_parse_int(toks[6], &wait_eid) ||
            !rt_parse_int(toks[7], &done_eid) || !rt_parse_int(toks[8], &n_pairs) ||
            n_pairs < 1 || n_pairs > RT_SCALE8_RING_MAX_PAIRS || ntoks != 9 + 2 * n_pairs) {
            strcpy(errcode, "ERR_PARSE");
            snprintf(errbuf, errsz, "NCCL_RING_EXCHANGE_ASYNC expects pg send_peer recv_peer wait_eid done_eid n s0 r0 ...");
            return -1;
        }
        uint64_t sh[RT_SCALE8_RING_MAX_PAIRS], rh[RT_SCALE8_RING_MAX_PAIRS];
        for (int i = 0; i < n_pairs; ++i) {
            if (!rt_parse_u64(toks[9 + 2 * i], &sh[i]) || !rt_parse_u64(toks[10 + 2 * i], &rh[i])) {
                strcpy(errcode, "ERR_PARSE");
                snprintf(errbuf, errsz, "NCCL_RING_EXCHANGE_ASYNC: invalid handle arg");
                return -1;
            }
        }
        return rt_nccl_ring_exchange_async(st, pg_id, send_peer, recv_peer, wait_eid, done_eid,
                                           n_pairs, sh, rh, errcode, errbuf, errsz) ? 1 : -1;
    }

    if (strcmp(verb, "MOE_EP_N_FORWARD") == 0) {
        int pg_id = -1;
        int64_t seq = 0;
        uint64_t ins[4], out = 0;
        RtMoeLayerShape shape;
        if (ntoks != 14 || !rt_parse_int(toks[3], &pg_id) || !rt_parse_i64(toks[4], &seq) || seq < 0 ||
            !rt_parse_u64(toks[5], &ins[0]) || !rt_parse_u64(toks[6], &ins[1]) ||
            !rt_parse_u64(toks[7], &ins[2]) || !rt_parse_u64(toks[8], &ins[3]) ||
            !rt_parse_int(toks[9], &shape.tokens) || !rt_parse_int(toks[10], &shape.experts) ||
            !rt_parse_int(toks[11], &shape.topk) || !rt_parse_int(toks[12], &shape.dim) ||
            !rt_parse_int(toks[13], &shape.hidden)) {
            strcpy(errcode, "ERR_PARSE");
            snprintf(errbuf, errsz, "MOE_EP_N_FORWARD expects pg seq x logits gate_up down T E K D F");
            return -1;
        }
        RtDistGroup *pg = (pg_id >= 0) ? rt_p2p_group(st, pg_id, errcode, errbuf, errsz) : NULL;
        if (pg_id >= 0 && !pg) return -1;
        bool ok = rt_moe_epn_forward_impl(st, pg, pg_id, seq, ins, shape, &out, errcode, errbuf, errsz);
        if (!rt_moe_finish(st, ok, errcode, errbuf, errsz)) {
            rt_moe_drop(st, out);
            return -1;
        }
        snprintf(payload, payload_sz, "%" PRIu64, out);
        return 1;
    }

    if (strcmp(verb, "MOE_EP_N_FWD_BWD") == 0) {
        int pg_id = -1, overlap = 0;
        int64_t seq = 0;
        uint64_t ins[5], outs[5] = {0};
        RtMoeLayerShape shape;
        char *end = NULL;
        if (ntoks != 17 || !rt_parse_int(toks[3], &pg_id) || !rt_parse_i64(toks[4], &seq) || seq < 0 ||
            !rt_parse_u64(toks[5], &ins[0]) || !rt_parse_u64(toks[6], &ins[1]) ||
            !rt_parse_u64(toks[7], &ins[2]) || !rt_parse_u64(toks[8], &ins[3]) ||
            !rt_parse_u64(toks[9], &ins[4]) ||
            !rt_parse_int(toks[10], &shape.tokens) || !rt_parse_int(toks[11], &shape.experts) ||
            !rt_parse_int(toks[12], &shape.topk) || !rt_parse_int(toks[13], &shape.dim) ||
            !rt_parse_int(toks[14], &shape.hidden) || !rt_parse_int(toks[16], &overlap)) {
            strcpy(errcode, "ERR_PARSE");
            snprintf(errbuf, errsz, "MOE_EP_N_FWD_BWD expects pg seq x logits gate_up down dy T E K D F aux_grad overlap");
            return -1;
        }
        float aux_grad = strtof(toks[15], &end);
        if (end == toks[15] || *end != '\0' || !isfinite(aux_grad)) {
            strcpy(errcode, "ERR_PARSE");
            snprintf(errbuf, errsz, "MOE_EP_N_FWD_BWD: invalid aux_grad");
            return -1;
        }
        RtDistGroup *pg = (pg_id >= 0) ? rt_p2p_group(st, pg_id, errcode, errbuf, errsz) : NULL;
        if (pg_id >= 0 && !pg) return -1;
        bool ok = rt_moe_epn_fwd_bwd_impl(st, pg, pg_id, seq, ins, shape, aux_grad, overlap, outs,
                                          errcode, errbuf, errsz);
        if (!rt_moe_finish(st, ok, errcode, errbuf, errsz)) {
            for (int i = 0; i < 5; ++i) rt_moe_drop(st, outs[i]);
            return -1;
        }
        snprintf(payload, payload_sz, "%" PRIu64 " %" PRIu64 " %" PRIu64 " %" PRIu64 " %" PRIu64,
                 outs[0], outs[1], outs[2], outs[3], outs[4]);
        return 1;
    }

    return 0;
}

#endif /* ALIEN_ML_RT_CUDA_8GPU_SCALE_H */
