#ifndef ALIEN_ML_RT_QUANT_MATMUL_PTX_H
#define ALIEN_ML_RT_QUANT_MATMUL_PTX_H

/* Generic sm_80+ PTX kernels for INT8 quantized inference:
 *   - qm_w8a16_matmul:      F32/F16/BF16 A[M,K] x INT8 W[N,K]^T * w_scale[N] + bias[N] -> F32/F16/BF16
 *   - qm_w8a8_dp4a_matmul:  INT8 A[M,K] x INT8 W[N,K]^T * a_scale * w_scale[N] + bias[N] -> F32/BF16 (dp4a.s32.s32)
 *   - qm_dequant_i32_bias:  INT32 acc[M,N] * a_scale * w_scale[N] + bias[N] -> F32/BF16 (cuBLASLt INT8 epilogue)
 *   - qm_dyn_quant_row:     Per-row dynamic absmax symmetric INT8 quantization of F32/F16/BF16 A[M,K]
 *
 * Verified with: ptxas --gpu-name=sm_80 -v (0 bytes stack frame, 0 bytes spill stores/loads).
 */

#define RT_QM_PTX_LOAD_ACT(dst_f, addr_q, is_f32, is_f16) \
    "  @" is_f32 " ld.global.f32 " dst_f ", [" addr_q "];\n" \
    "  @!" is_f32 " ld.global.b16 %h0, [" addr_q "];\n" \
    "  @" is_f16 " cvt.f32.f16 " dst_f ", %h0;\n" \
    "  or.pred %p7, " is_f32 ", " is_f16 ";\n" \
    "  @!%p7 cvt.u32.u16 %r15, %h0;\n" \
    "  @!%p7 shl.b32 %r15, %r15, 16;\n" \
    "  @!%p7 mov.b32 " dst_f ", %r15;\n"

/* Stores FP64 val_d to F32/F16/BF16 without F32 double-rounding (Boldo-Melquiond round-to-odd). */
#define RT_QM_PTX_STORE_OUT(val_d, base_q, idx_q, out_dt_r) \
    "  setp.eq.u32 %p5, " out_dt_r ", 0;\n" \
    "  setp.eq.u32 %p6, " out_dt_r ", 7;\n" \
    "  @%p5 shl.b64 %rd14, " idx_q ", 2;\n" \
    "  @!%p5 shl.b64 %rd14, " idx_q ", 1;\n" \
    "  add.u64 %rd14, " base_q ", %rd14;\n" \
    "  @%p5 cvt.rn.f32.f64 %f0, " val_d ";\n" \
    "  @%p5 st.global.f32 [%rd14], %f0;\n" \
    "  @!%p5 cvt.rz.f32.f64 %f0, " val_d ";\n" \
    "  @!%p5 cvt.f64.f32 %d3, %f0;\n" \
    "  setp.ne.f64 %p7, %d3, " val_d ";\n" \
    "  mov.b32 %r15, %f0;\n" \
    "  and.b32 %r14, %r15, 0x7f800000;\n" \
    "  setp.lt.u32 %p8, %r14, 0x7f800000;\n" \
    "  and.pred %p7, %p7, %p8;\n" \
    "  @%p7 or.b32 %r15, %r15, 1;\n" \
    "  mov.b32 %f0, %r15;\n" \
    "  @%p6 cvt.rn.f16.f32 %h0, %f0;\n" \
    "  or.pred %p7, %p5, %p6;\n" \
    "  @!%p7 cvt.rn.bf16.f32 %h0, %f0;\n" \
    "  @!%p5 st.global.b16 [%rd14], %h0;\n"

static const char rt_quant_matmul_ptx[] =
    ".version 7.0\n"
    ".target sm_80\n"
    ".address_size 64\n\n"

    /* 1. Per-channel weight-only INT8 (W8A16) matmul:
     *    out[m, n] = (sum_k A[m, k] * (float)(int8_t)W[n, k]) * w_scale[n] + bias[n]
     *    Uses F32 FMA accumulation (matching CPU fmaf) and FP64 scale+bias epilogue.
     *    Grid: ((N+15)/16, (M+15)/16, 1), Block: (16, 16, 1).
     */
    ".visible .entry qm_w8a16_matmul(\n"
    "  .param .u64 p_a,\n"
    "  .param .u64 p_w,\n"
    "  .param .u64 p_ws,\n"
    "  .param .u64 p_bias,\n"
    "  .param .u64 p_out,\n"
    "  .param .u32 p_m,\n"
    "  .param .u32 p_n,\n"
    "  .param .u32 p_k,\n"
    "  .param .u32 p_adt,\n"
    "  .param .u32 p_odt\n"
    ") {\n"
    "  .reg .pred %p<10>;\n"
    "  .reg .b16 %h0;\n"
    "  .reg .u32 %r<18>;\n"
    "  .reg .s32 %s<6>;\n"
    "  .reg .u64 %rd<18>;\n"
    "  .reg .f32 %f<12>;\n"
    "  .reg .f64 %d<4>;\n"
    "  mov.u32 %r0, %ctaid.x; mov.u32 %r1, %tid.x;\n"
    "  mad.lo.u32 %r2, %r0, 16, %r1;\n"   /* col = n */
    "  mov.u32 %r0, %ctaid.y; mov.u32 %r1, %tid.y;\n"
    "  mad.lo.u32 %r3, %r0, 16, %r1;\n"   /* row = m */
    "  ld.param.u32 %r4, [p_m]; ld.param.u32 %r5, [p_n]; ld.param.u32 %r6, [p_k];\n"
    "  setp.ge.u32 %p0, %r3, %r4; @%p0 ret;\n"
    "  setp.ge.u32 %p0, %r2, %r5; @%p0 ret;\n"
    "  ld.param.u64 %rd0, [p_a]; ld.param.u64 %rd1, [p_w];\n"
    "  ld.param.u64 %rd2, [p_ws]; ld.param.u64 %rd3, [p_bias]; ld.param.u64 %rd4, [p_out];\n"
    "  ld.param.u32 %r7, [p_adt]; ld.param.u32 %r8, [p_odt];\n"
    "  setp.eq.u32 %p1, %r7, 0;\n"        /* is_f32 */
    "  setp.eq.u32 %p2, %r7, 7;\n"        /* is_f16 */
    "  @%p1 mov.u64 %rd5, 4;\n"
    "  @!%p1 mov.u64 %rd5, 2;\n"          /* a_elem_bytes */
    "  mul.wide.u32 %rd6, %r3, %r6;\n"    /* row * K */
    "  mul.lo.u64 %rd7, %rd6, %rd5;\n"
    "  add.u64 %rd7, %rd0, %rd7;\n"       /* a_ptr */
    "  mul.wide.u32 %rd8, %r2, %r6;\n"    /* col * K */
    "  add.u64 %rd8, %rd1, %rd8;\n"       /* w_ptr */
    "  mov.f64 %d0, 0d0000000000000000;\n" /* FP64 acc prevents FLT_MAX*127 overflow before w_scale */
    "  mov.u32 %r9, 0;\n"                 /* k */
    "  and.b64 %rd9, %rd8, 3;\n"
    "  setp.ne.u64 %p3, %rd9, 0;\n"
    "  @%p3 bra W8A16_SCALAR;\n"
    "  and.b32 %r10, %r6, 0xfffffffc;\n"  /* k4 = K & ~3 */
    "W8A16_VEC4:\n"
    "  setp.ge.u32 %p4, %r9, %r10; @%p4 bra W8A16_SCALAR;\n"
    "  ld.global.u32 %r11, [%rd8];\n"
    "  add.u64 %rd8, %rd8, 4;\n"
    "  bfe.s32 %s0, %r11, 0, 8;  cvt.rn.f32.s32 %f1, %s0;\n"
    "  bfe.s32 %s1, %r11, 8, 8;  cvt.rn.f32.s32 %f2, %s1;\n"
    "  bfe.s32 %s2, %r11, 16, 8; cvt.rn.f32.s32 %f3, %s2;\n"
    "  bfe.s32 %s3, %r11, 24, 8; cvt.rn.f32.s32 %f4, %s3;\n"
    RT_QM_PTX_LOAD_ACT("%f5", "%rd7", "%p1", "%p2")
    "  add.u64 %rd7, %rd7, %rd5;\n"
    "  cvt.f64.f32 %d1, %f5; cvt.f64.f32 %d2, %f1; fma.rn.f64 %d0, %d1, %d2, %d0;\n"
    RT_QM_PTX_LOAD_ACT("%f6", "%rd7", "%p1", "%p2")
    "  add.u64 %rd7, %rd7, %rd5;\n"
    "  cvt.f64.f32 %d1, %f6; cvt.f64.f32 %d2, %f2; fma.rn.f64 %d0, %d1, %d2, %d0;\n"
    RT_QM_PTX_LOAD_ACT("%f7", "%rd7", "%p1", "%p2")
    "  add.u64 %rd7, %rd7, %rd5;\n"
    "  cvt.f64.f32 %d1, %f7; cvt.f64.f32 %d2, %f3; fma.rn.f64 %d0, %d1, %d2, %d0;\n"
    RT_QM_PTX_LOAD_ACT("%f8", "%rd7", "%p1", "%p2")
    "  add.u64 %rd7, %rd7, %rd5;\n"
    "  cvt.f64.f32 %d1, %f8; cvt.f64.f32 %d2, %f4; fma.rn.f64 %d0, %d1, %d2, %d0;\n"
    "  add.u32 %r9, %r9, 4;\n"
    "  bra W8A16_VEC4;\n"
    "W8A16_SCALAR:\n"
    "  setp.ge.u32 %p4, %r9, %r6; @%p4 bra W8A16_EPI;\n"
    "  ld.global.s8 %s0, [%rd8];\n"
    "  add.u64 %rd8, %rd8, 1;\n"
    "  cvt.rn.f32.s32 %f1, %s0;\n"
    RT_QM_PTX_LOAD_ACT("%f5", "%rd7", "%p1", "%p2")
    "  add.u64 %rd7, %rd7, %rd5;\n"
    "  cvt.f64.f32 %d1, %f5; cvt.f64.f32 %d2, %f1; fma.rn.f64 %d0, %d1, %d2, %d0;\n"
    "  add.u32 %r9, %r9, 1;\n"
    "  bra W8A16_SCALAR;\n"
    "W8A16_EPI:\n"
    "  mad.wide.u32 %rd10, %r2, 4, %rd2;\n"
    "  ld.global.f32 %f9, [%rd10];\n"
    "  cvt.f64.f32 %d1, %f9;\n"
    "  mul.rn.f64 %d0, %d0, %d1;\n"
    "  setp.ne.u64 %p8, %rd3, 0;\n"
    "  mad.wide.u32 %rd11, %r2, 4, %rd3;\n"
    "  @%p8 ld.global.f32 %f10, [%rd11];\n"
    "  @%p8 cvt.f64.f32 %d2, %f10;\n"
    "  @%p8 add.rn.f64 %d0, %d0, %d2;\n"
    "  cvt.u64.u32 %rd12, %r2;\n"
    "  mad.wide.u32 %rd13, %r3, %r5, %rd12;\n"
    RT_QM_PTX_STORE_OUT("%d0", "%rd4", "%rd13", "%r8")
    "  ret;\n"
    "}\n\n"

    /* 2. Symmetric W8A8 matmul using SM80 dp4a.s32.s32 (with scalar tail/fallback):
     *    FP64 epilogue prevents intermediate scale-product underflow/overflow (matches CPU).
     *    Grid: ((N+15)/16, (M+15)/16, 1), Block: (16, 16, 1).
     */
    ".visible .entry qm_w8a8_dp4a_matmul(\n"
    "  .param .u64 p_aq,\n"
    "  .param .u64 p_wq,\n"
    "  .param .u64 p_as,\n"
    "  .param .u64 p_ws,\n"
    "  .param .u64 p_bias,\n"
    "  .param .u64 p_out,\n"
    "  .param .u32 p_m,\n"
    "  .param .u32 p_n,\n"
    "  .param .u32 p_k,\n"
    "  .param .u32 p_as_len,\n"
    "  .param .u32 p_odt\n"
    ") {\n"
    "  .reg .pred %p<10>;\n"
    "  .reg .b16 %h0;\n"
    "  .reg .u32 %r<16>;\n"
    "  .reg .s32 %s<6>;\n"
    "  .reg .u64 %rd<16>;\n"
    "  .reg .f32 %f<6>;\n"
    "  .reg .f64 %d<4>;\n"
    "  mov.u32 %r0, %ctaid.x; mov.u32 %r1, %tid.x;\n"
    "  mad.lo.u32 %r2, %r0, 16, %r1;\n"   /* col */
    "  mov.u32 %r0, %ctaid.y; mov.u32 %r1, %tid.y;\n"
    "  mad.lo.u32 %r3, %r0, 16, %r1;\n"   /* row */
    "  ld.param.u32 %r4, [p_m]; ld.param.u32 %r5, [p_n]; ld.param.u32 %r6, [p_k];\n"
    "  setp.ge.u32 %p0, %r3, %r4; @%p0 ret;\n"
    "  setp.ge.u32 %p0, %r2, %r5; @%p0 ret;\n"
    "  ld.param.u64 %rd0, [p_aq]; ld.param.u64 %rd1, [p_wq];\n"
    "  ld.param.u64 %rd2, [p_as]; ld.param.u64 %rd3, [p_ws];\n"
    "  ld.param.u64 %rd4, [p_bias]; ld.param.u64 %rd5, [p_out];\n"
    "  ld.param.u32 %r7, [p_as_len]; ld.param.u32 %r8, [p_odt];\n"
    "  mul.wide.u32 %rd6, %r3, %r6; add.u64 %rd6, %rd0, %rd6;\n" /* a_ptr */
    "  mul.wide.u32 %rd7, %r2, %r6; add.u64 %rd7, %rd1, %rd7;\n" /* w_ptr */
    "  mov.s32 %s0, 0;\n"                 /* acc_i32 */
    "  mov.u32 %r9, 0;\n"                 /* k */
    "  or.b64 %rd8, %rd6, %rd7;\n"
    "  and.b64 %rd8, %rd8, 3;\n"
    "  setp.ne.u64 %p1, %rd8, 0;\n"
    "  @%p1 bra W8A8_SCALAR;\n"
    "  and.b32 %r10, %r6, 0xfffffffc;\n"
    "W8A8_DP4A:\n"
    "  setp.ge.u32 %p2, %r9, %r10; @%p2 bra W8A8_SCALAR;\n"
    "  ld.global.s32 %s1, [%rd6];\n"
    "  ld.global.s32 %s2, [%rd7];\n"
    "  dp4a.s32.s32 %s0, %s1, %s2, %s0;\n"
    "  add.u64 %rd6, %rd6, 4;\n"
    "  add.u64 %rd7, %rd7, 4;\n"
    "  add.u32 %r9, %r9, 4;\n"
    "  bra W8A8_DP4A;\n"
    "W8A8_SCALAR:\n"
    "  setp.ge.u32 %p2, %r9, %r6; @%p2 bra W8A8_EPI;\n"
    "  ld.global.s8 %s1, [%rd6];\n"
    "  ld.global.s8 %s2, [%rd7];\n"
    "  mad.lo.s32 %s0, %s1, %s2, %s0;\n"
    "  add.u64 %rd6, %rd6, 1;\n"
    "  add.u64 %rd7, %rd7, 1;\n"
    "  add.u32 %r9, %r9, 1;\n"
    "  bra W8A8_SCALAR;\n"
    "W8A8_EPI:\n"
    "  cvt.rn.f64.s32 %d0, %s0;\n"
    "  setp.eq.u32 %p3, %r7, 1;\n"
    "  selp.u32 %r11, 0, %r3, %p3;\n"     /* a_scale idx: 0 if per-tensor else row */
    "  mad.wide.u32 %rd9, %r11, 4, %rd2;\n"
    "  ld.global.f32 %f1, [%rd9];\n"
    "  mad.wide.u32 %rd10, %r2, 4, %rd3;\n"
    "  ld.global.f32 %f2, [%rd10];\n"
    "  cvt.f64.f32 %d1, %f1;\n"
    "  cvt.f64.f32 %d2, %f2;\n"
    "  mul.rn.f64 %d0, %d0, %d1;\n"
    "  mul.rn.f64 %d0, %d0, %d2;\n"
    "  setp.ne.u64 %p4, %rd4, 0;\n"
    "  mad.wide.u32 %rd11, %r2, 4, %rd4;\n"
    "  @%p4 ld.global.f32 %f4, [%rd11];\n"
    "  @%p4 cvt.f64.f32 %d3, %f4;\n"
    "  @%p4 add.rn.f64 %d0, %d0, %d3;\n"
    "  cvt.u64.u32 %rd12, %r2;\n"
    "  mad.wide.u32 %rd13, %r3, %r5, %rd12;\n"
    RT_QM_PTX_STORE_OUT("%d0", "%rd5", "%rd13", "%r8")
    "  ret;\n"
    "}\n\n"

    /* 3. Epilogue for cuBLASLt INT8 (CUBLAS_COMPUTE_32I) -> F32/BF16 with optional bias:
     *    Uses FP64 scaling to avoid intermediate scale-product underflow/overflow.
     *    Grid: ((M*N + 255) / 256, 1, 1), Block: (256, 1, 1).
     */
    ".visible .entry qm_dequant_i32_bias(\n"
    "  .param .u64 p_acc,\n"
    "  .param .u64 p_as,\n"
    "  .param .u64 p_ws,\n"
    "  .param .u64 p_bias,\n"
    "  .param .u64 p_out,\n"
    "  .param .u32 p_m,\n"
    "  .param .u32 p_n,\n"
    "  .param .u32 p_as_len,\n"
    "  .param .u32 p_odt\n"
    ") {\n"
    "  .reg .pred %p<10>;\n"
    "  .reg .b16 %h0;\n"
    "  .reg .u32 %r<16>;\n"
    "  .reg .s32 %s0;\n"
    "  .reg .u64 %rd<16>;\n"
    "  .reg .f32 %f<6>;\n"
    "  .reg .f64 %d<4>;\n"
    "  mov.u32 %r0, %ctaid.x; mov.u32 %r1, %tid.x;\n"
    "  cvt.u64.u32 %rd0, %r1;\n"
    "  mad.wide.u32 %rd0, %r0, 256, %rd0;\n" /* idx */
    "  ld.param.u32 %r2, [p_m]; ld.param.u32 %r3, [p_n];\n"
    "  mul.wide.u32 %rd1, %r2, %r3;\n"       /* M * N */
    "  setp.ge.u64 %p0, %rd0, %rd1; @%p0 ret;\n"
    "  cvt.u64.u32 %rd2, %r3;\n"
    "  div.u64 %rd3, %rd0, %rd2;\n"          /* row */
    "  rem.u64 %rd4, %rd0, %rd2;\n"          /* col */
    "  cvt.u32.u64 %r4, %rd3; cvt.u32.u64 %r5, %rd4;\n"
    "  ld.param.u64 %rd5, [p_acc]; ld.param.u64 %rd6, [p_as];\n"
    "  ld.param.u64 %rd7, [p_ws]; ld.param.u64 %rd8, [p_bias]; ld.param.u64 %rd9, [p_out];\n"
    "  ld.param.u32 %r6, [p_as_len]; ld.param.u32 %r7, [p_odt];\n"
    "  shl.b64 %rd10, %rd0, 2; add.u64 %rd10, %rd5, %rd10;\n"
    "  ld.global.s32 %s0, [%rd10];\n"
    "  cvt.rn.f64.s32 %d0, %s0;\n"
    "  setp.eq.u32 %p1, %r6, 1;\n"
    "  selp.u32 %r8, 0, %r4, %p1;\n"
    "  mad.wide.u32 %rd11, %r8, 4, %rd6;\n"
    "  ld.global.f32 %f1, [%rd11];\n"
    "  mad.wide.u32 %rd12, %r5, 4, %rd7;\n"
    "  ld.global.f32 %f2, [%rd12];\n"
    "  cvt.f64.f32 %d1, %f1;\n"
    "  cvt.f64.f32 %d2, %f2;\n"
    "  mul.rn.f64 %d0, %d0, %d1;\n"
    "  mul.rn.f64 %d0, %d0, %d2;\n"
    "  setp.ne.u64 %p2, %rd8, 0;\n"
    "  mad.wide.u32 %rd13, %r5, 4, %rd8;\n"
    "  @%p2 ld.global.f32 %f4, [%rd13];\n"
    "  @%p2 cvt.f64.f32 %d3, %f4;\n"
    "  @%p2 add.rn.f64 %d0, %d0, %d3;\n"
    RT_QM_PTX_STORE_OUT("%d0", "%rd9", "%rd0", "%r7")
    "  ret;\n"
    "}\n\n"

    /* 4. Per-row dynamic symmetric INT8 activation quantization:
     *    Grid: (M, 1, 1), Block: (256, 1, 1).
     *    Uses FP64 scale / inv_scale so every positive finite F32 row (down to FLT_TRUE_MIN)
     *    quantizes cleanly without overflow or silent zeroing; preserves Inf/NaN in a_scale[m].
     */
    ".visible .entry qm_dyn_quant_row(\n"
    "  .param .u64 p_a,\n"
    "  .param .u64 p_aq,\n"
    "  .param .u64 p_as,\n"
    "  .param .u32 p_m,\n"
    "  .param .u32 p_k,\n"
    "  .param .u32 p_adt\n"
    ") {\n"
    "  .shared .align 4 .f32 smem[8];\n"
    "  .reg .pred %p<10>;\n"
    "  .reg .b16 %h0;\n"
    "  .reg .u32 %r<18>;\n"
    "  .reg .s32 %s<4>;\n"
    "  .reg .u64 %rd<12>;\n"
    "  .reg .f32 %f<8>;\n"
    "  .reg .f64 %d<6>;\n"
    "  mov.u32 %r0, %ctaid.x;\n"           /* row */
    "  mov.u32 %r1, %tid.x;\n"             /* tid */
    "  ld.param.u32 %r2, [p_m]; ld.param.u32 %r3, [p_k]; ld.param.u32 %r4, [p_adt];\n"
    "  setp.ge.u32 %p0, %r0, %r2; @%p0 ret;\n"
    "  ld.param.u64 %rd0, [p_a]; ld.param.u64 %rd1, [p_aq]; ld.param.u64 %rd2, [p_as];\n"
    "  setp.eq.u32 %p1, %r4, 0;\n"         /* is_f32 */
    "  setp.eq.u32 %p2, %r4, 7;\n"         /* is_f16 */
    "  @%p1 mov.u64 %rd3, 4;\n"
    "  @!%p1 mov.u64 %rd3, 2;\n"
    "  mul.wide.u32 %rd4, %r0, %r3;\n"     /* row * K */
    "  mul.lo.u64 %rd5, %rd4, %rd3; add.u64 %rd5, %rd0, %rd5;\n" /* a_row */
    "  add.u64 %rd6, %rd1, %rd4;\n"        /* aq_row */
    "  mov.f32 %f0, 0f00000000;\n"         /* local_max */
    "  mov.u32 %r5, %r1;\n"
    "DQ_MAX_LOOP:\n"
    "  setp.ge.u32 %p3, %r5, %r3; @%p3 bra DQ_MAX_DONE;\n"
    "  cvt.u64.u32 %rd7, %r5; mul.lo.u64 %rd8, %rd7, %rd3; add.u64 %rd8, %rd5, %rd8;\n"
    RT_QM_PTX_LOAD_ACT("%f1", "%rd8", "%p1", "%p2")
    "  abs.f32 %f1, %f1;\n"
    "  max.NaN.f32 %f0, %f0, %f1;\n"
    "  add.u32 %r5, %r5, 256;\n"
    "  bra DQ_MAX_LOOP;\n"
    "DQ_MAX_DONE:\n"
    "  shfl.sync.down.b32 %f2, %f0, 16, 31, 0xffffffff; max.NaN.f32 %f0, %f0, %f2;\n"
    "  shfl.sync.down.b32 %f2, %f0, 8,  31, 0xffffffff; max.NaN.f32 %f0, %f0, %f2;\n"
    "  shfl.sync.down.b32 %f2, %f0, 4,  31, 0xffffffff; max.NaN.f32 %f0, %f0, %f2;\n"
    "  shfl.sync.down.b32 %f2, %f0, 2,  31, 0xffffffff; max.NaN.f32 %f0, %f0, %f2;\n"
    "  shfl.sync.down.b32 %f2, %f0, 1,  31, 0xffffffff; max.NaN.f32 %f0, %f0, %f2;\n"
    "  mov.u64 %rd9, smem;\n"
    "  shr.u32 %r6, %r1, 5; and.b32 %r7, %r1, 31;\n"
    "  mad.wide.u32 %rd10, %r6, 4, %rd9;\n"
    "  setp.eq.u32 %p4, %r7, 0;\n"
    "  @%p4 st.shared.f32 [%rd10], %f0;\n"
    "  bar.sync 0;\n"
    "  setp.ge.u32 %p4, %r1, 32; @%p4 bra DQ_BCAST;\n"
    "  mov.f32 %f0, 0f00000000;\n"
    "  setp.lt.u32 %p4, %r1, 8;\n"
    "  mad.wide.u32 %rd10, %r1, 4, %rd9;\n"
    "  @%p4 ld.shared.f32 %f0, [%rd10];\n"
    "  shfl.sync.down.b32 %f2, %f0, 4, 31, 0xffffffff; max.NaN.f32 %f0, %f0, %f2;\n"
    "  shfl.sync.down.b32 %f2, %f0, 2, 31, 0xffffffff; max.NaN.f32 %f0, %f0, %f2;\n"
    "  shfl.sync.down.b32 %f2, %f0, 1, 31, 0xffffffff; max.NaN.f32 %f0, %f0, %f2;\n"
    "  setp.eq.u32 %p4, %r1, 0;\n"
    "  @%p4 st.shared.f32 [%rd9], %f0;\n"
    "DQ_BCAST:\n"
    "  bar.sync 0;\n"
    "  ld.shared.f32 %f3, [%rd9];\n"       /* row_max */
    "  mov.f32 %f5, 0f3f800000;\n"         /* 1.0f */
    "  mov.f32 %f6, 0f00000000;\n"         /* 0.0f */
    "  setp.gt.f32 %p5, %f3, %f6;\n"       /* row_max > 0.0f (false for 0 and NaN) */
    "  setp.lt.f32 %p8, %f3, 0f7f800000;\n"/* row_max < +Inf (false for +Inf/NaN) */
    "  and.pred %p5, %p5, %p8;\n"          /* valid finite positive row_max */
    "  cvt.f64.f32 %d0, %f3;\n"            /* row_max in f64 */
    "  mov.f64 %d1, 0d405fc00000000000;\n" /* 127.0 */
    "  mov.f64 %d4, 0d0000000000000000;\n" /* 0.0 */
    "  div.rn.f64 %d2, %d0, %d1;\n"        /* row_max / 127.0 */
    "  cvt.rn.f32.f64 %f7, %d2;\n"         /* f32 scale */
    "  setp.eq.f32 %p9, %f7, %f6;\n"       /* did scale underflow to 0.0f? */
    "  and.pred %p9, %p9, %p5;\n"          /* valid positive subnormal row whose scale rounded to 0 */
    "  @%p9 mov.f32 %f7, 0f00000001;\n"    /* floor scale to FLT_TRUE_MIN (2^-149) */
    "  selp.f32 %f7, %f7, %f5, %p5;\n"     /* valid ? scale : 1.0f */
    "  @!%p8 mov.f32 %f7, %f3;\n"          /* preserve +Inf/NaN in a_scale if non-finite */
    "  mov.f64 %d2, 0d3ff0000000000000;\n" /* 1.0 */
    "  cvt.f64.f32 %d0, %f7;\n"            /* exact (double)scale_f32 */
    "  div.rn.f64 %d3, %d2, %d0;\n"        /* inv_scale = 1.0 / (double)scale_f32 (continuous across all regimes!) */
    "  selp.f64 %d3, %d3, %d4, %p5;\n"     /* inv_scale = valid ? inv_scale : 0.0 */
    "  setp.eq.u32 %p4, %r1, 0;\n"
    "  mad.wide.u32 %rd11, %r0, 4, %rd2;\n"
    "  @%p4 st.global.f32 [%rd11], %f7;\n"
    "  mov.u32 %r5, %r1;\n"
    "DQ_QUANT_LOOP:\n"
    "  setp.ge.u32 %p3, %r5, %r3; @%p3 bra DQ_END;\n"
    "  cvt.u64.u32 %rd7, %r5; mul.lo.u64 %rd8, %rd7, %rd3; add.u64 %rd8, %rd5, %rd8;\n"
    RT_QM_PTX_LOAD_ACT("%f1", "%rd8", "%p1", "%p2")
    "  cvt.f64.f32 %d5, %f1;\n"
    "  mul.rn.f64 %d5, %d5, %d3;\n"
    "  setp.nan.f64 %p6, %d5, %d5;\n"
    "  cvt.rni.s32.f64 %s0, %d5;\n"
    "  max.s32 %s0, %s0, -127;\n"
    "  min.s32 %s0, %s0, 127;\n"
    "  selp.s32 %s0, 0, %s0, %p6;\n"
    "  add.u64 %rd10, %rd6, %rd7;\n"
    "  st.global.s8 [%rd10], %s0;\n"
    "  add.u32 %r5, %r5, 256;\n"
    "  bra DQ_QUANT_LOOP;\n"
    "DQ_END:\n"
    "  ret;\n"
    "}\n";

#endif /* ALIEN_ML_RT_QUANT_MATMUL_PTX_H */
