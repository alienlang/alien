#ifndef ALIEN_ML_RT_CUDA_PLAN_OPS_H
#define ALIEN_ML_RT_CUDA_PLAN_OPS_H

#include "rt_common.h"

/* -------------------------------------------------------------------------
 * Built-in PTX 7.0 GPU Plan Op Kernels (sm_80 / sm_86 / sm_90 / sm_100, 0 register spills)
 *
 * Nine plan ops that previously lived only on the CPU path are lifted into
 * fully stream-ordered, CUDA-Graph-capturable PTX kernels so a single daemon
 * RtCompiledPlan runs end-to-end on the GPU:
 *
 *   1. alien_plan_embedding_bag_f32       (CSR forward, sum/mean, optional weights)
 *   2. alien_plan_embedding_bag_bwd_f32   (CSR backward via atomic adds into [V,D])
 *   3. alien_plan_rowwise_adagrad_state_f32 (acc_new = acc + mean((grad + wd*w)^2, axis=1))
 *   4. alien_plan_rowwise_adagrad_param_f32 (w -= lr * (grad [+ wd * w]) / (sqrt(acc_new)+eps))
 *   5. alien_plan_jagged_to_padded_f32    (values[L,D] + offsets -> [B,max_len,D])
 *   6. alien_plan_padded_to_jagged_f32    ([B,max_len,D] + offsets -> values[L,D])
 *   7. alien_plan_bucketize_f32_i64       (sorted boundaries binary search, left/right)
 *   8. alien_plan_argsort_i64_rank        (stable rank per element, i64 keys)
 *   9. alien_plan_unique_consecutive_i64  (single-block scan: out, inv[N], counts)
 *
 * All kernels: thread-per-output-element (or per-row), no shared memory, no
 * barriers, no spills. Launches use st->cu.stream directly so they are safe
 * inside cuStreamBeginCapture_v2 / cuStreamEndCapture / cuGraphLaunch.
 *
 * Shapes, dtypes and size products are validated on the host like rt_ops.h.
 * Unlike the CPU ops, which read offsets and indices on the host and fail
 * closed with OOB, these stream-ordered kernels cannot report a data error:
 * they skip out-of-range indices and treat a bag with invalid offsets as empty
 * (pure padding for jagged_to_padded), like alien_tbe_fwd_f32. padded_to_jagged
 * validates its offsets on the host because it syncs anyway. Float math uses
 * explicit .rn roundings (never fma or a contractible mul/add pair) in the CPU's
 * operation order, so every kernel except the atomic backward scatter is bit
 * identical to the -ffp-contract=off CPU build (NaN payloads aside).
 * ------------------------------------------------------------------------- */

static const char RT_CUDA_PLAN_OPS_PTX[] =
    ".version 7.0\n"
    ".target sm_80\n"
    ".address_size 64\n"
    "\n"
    /* 1. EmbeddingBag forward (f32). Grid = (B, ceil(D / bx), 1), block = (bx, 1, 1), bx = min(D, 1024) or 256. */
    ".visible .entry alien_plan_embedding_bag_f32(\n"
    "  .param .u64 p_table, .param .u64 p_values, .param .u64 p_offsets,\n"
    "  .param .u64 p_weights, .param .u64 p_out,\n"
    "  .param .s64 p_V, .param .s64 p_D, .param .s64 p_L, .param .s32 p_B,\n"
    "  .param .s32 p_mode, .param .s32 p_has_w, .param .s32 p_idx_is_i64, .param .s32 p_off_is_i64\n"
    ") {\n"
    "  .reg .pred %p<6>; .reg .s32 %r<16>; .reg .s64 %rd<24>; .reg .f32 %f<6>;\n"
    "  ld.param.u64 %rd0, [p_table]; ld.param.u64 %rd1, [p_values]; ld.param.u64 %rd2, [p_offsets];\n"
    "  ld.param.u64 %rd3, [p_weights]; ld.param.u64 %rd4, [p_out];\n"
    "  ld.param.s64 %rd5, [p_V]; ld.param.s64 %rd6, [p_D]; ld.param.s64 %rd7, [p_L];\n"
    "  ld.param.s32 %r0, [p_B]; ld.param.s32 %r1, [p_mode]; ld.param.s32 %r2, [p_has_w];\n"
    "  ld.param.s32 %r3, [p_idx_is_i64]; ld.param.s32 %r4, [p_off_is_i64];\n"
    "  mov.u32 %r5, %ctaid.x; mov.u32 %r6, %tid.x; mov.u32 %r9, %ctaid.y; mov.u32 %r10, %ntid.x;\n"
    /* d = ctaid.y * ntid.x + tid.x in 64 bits: grid.y tiles D > 1024 columns over several blocks. */
    "  mul.wide.u32 %rd8, %r9, %r10; cvt.u64.u32 %rd17, %r6; add.s64 %rd8, %rd8, %rd17;\n"
    "  setp.ge.s32 %p0, %r5, %r0; setp.ge.s64 %p1, %rd8, %rd6;\n"
    "  or.pred %p0, %p0, %p1; @%p0 bra L1_END;\n"
    "  cvt.s64.s32 %rd9, %r5;\n"
    "  setp.ne.s32 %p0, %r4, 0;\n"
    "  @%p0 bra L1_O64;\n"
    "  shl.b64 %rd10, %rd9, 2; add.s64 %rd10, %rd2, %rd10;\n"
    "  ld.global.s32 %r7, [%rd10]; ld.global.s32 %r8, [%rd10 + 4];\n"
    "  cvt.s64.s32 %rd11, %r7; cvt.s64.s32 %rd12, %r8; bra L1_OFF_OK;\n"
    "L1_O64:\n"
    "  shl.b64 %rd10, %rd9, 3; add.s64 %rd10, %rd2, %rd10;\n"
    "  ld.global.s64 %rd11, [%rd10]; ld.global.s64 %rd12, [%rd10 + 8];\n"
    "L1_OFF_OK:\n"
    "  mov.f32 %f0, 0f00000000;\n"
    "  setp.lt.s64 %p1, %rd11, 0; setp.gt.s64 %p2, %rd12, %rd7; setp.lt.s64 %p3, %rd12, %rd11;\n"
    "  or.pred %p1, %p1, %p2; or.pred %p1, %p1, %p3; @%p1 bra L1_STORE;\n"
    "L1_LOOP:\n"
    "  setp.ge.s64 %p1, %rd11, %rd12; @%p1 bra L1_DONE;\n"
    "  setp.ne.s32 %p2, %r3, 0;\n"
    "  @%p2 bra L1_I64;\n"
    "  shl.b64 %rd13, %rd11, 2; add.s64 %rd13, %rd1, %rd13;\n"
    "  ld.global.s32 %r7, [%rd13]; cvt.s64.s32 %rd14, %r7; bra L1_IDX_OK;\n"
    "L1_I64:\n"
    "  shl.b64 %rd13, %rd11, 3; add.s64 %rd13, %rd1, %rd13;\n"
    "  ld.global.s64 %rd14, [%rd13];\n"
    "L1_IDX_OK:\n"
    "  setp.lt.s64 %p2, %rd14, 0; setp.ge.s64 %p3, %rd14, %rd5; or.pred %p2, %p2, %p3; @%p2 bra L1_NXT;\n"
    "  mul.lo.s64 %rd15, %rd14, %rd6; add.s64 %rd15, %rd15, %rd8;\n"
    "  shl.b64 %rd15, %rd15, 2; add.s64 %rd15, %rd0, %rd15;\n"
    "  ld.global.f32 %f1, [%rd15];\n"
    "  setp.ne.s32 %p2, %r2, 0; @!%p2 bra L1_ADD_U;\n"
    "  shl.b64 %rd16, %rd11, 2; add.s64 %rd16, %rd3, %rd16;\n"
    "  ld.global.f32 %f2, [%rd16]; mul.rn.f32 %f1, %f1, %f2;\n"
    "L1_ADD_U: add.rn.f32 %f0, %f0, %f1;\n"
    "L1_NXT: add.s64 %rd11, %rd11, 1; bra L1_LOOP;\n"
    "L1_DONE:\n"
    "  setp.ne.s32 %p1, %r1, 0; @!%p1 bra L1_STORE;\n"
    "  sub.s64 %rd13, %rd12, %rd11; /* 0 after loop; recompute from offsets below */\n"
    "  setp.ne.s32 %p2, %r4, 0;\n"
    "  @%p2 bra L1_LEN64;\n"
    "  shl.b64 %rd10, %rd9, 2; add.s64 %rd10, %rd2, %rd10;\n"
    "  ld.global.s32 %r7, [%rd10]; ld.global.s32 %r8, [%rd10 + 4];\n"
    "  cvt.s64.s32 %rd11, %r7; cvt.s64.s32 %rd12, %r8; bra L1_LEN_OK;\n"
    "L1_LEN64:\n"
    "  shl.b64 %rd10, %rd9, 3; add.s64 %rd10, %rd2, %rd10;\n"
    "  ld.global.s64 %rd11, [%rd10]; ld.global.s64 %rd12, [%rd10 + 8];\n"
    "L1_LEN_OK:\n"
    "  sub.s64 %rd13, %rd12, %rd11;\n"
    "  setp.le.s64 %p1, %rd13, 1; @%p1 bra L1_STORE;\n"
    "  cvt.rn.f32.s64 %f2, %rd13; rcp.rn.f32 %f2, %f2; mul.rn.f32 %f0, %f0, %f2;\n"
    "L1_STORE:\n"
    "  mul.lo.s64 %rd16, %rd9, %rd6; add.s64 %rd16, %rd16, %rd8;\n"
    "  shl.b64 %rd16, %rd16, 2; add.s64 %rd16, %rd4, %rd16;\n"
    "  st.global.f32 [%rd16], %f0;\n"
    "L1_END: ret;\n"
    "}\n"
    "\n"
    /* 2. EmbeddingBag backward via red.global.add.f32 (same grid as kernel 1). Hardware f32 atomics
     *    flush subnormal operands and results to zero and add in nondeterministic order, so rows hit
     *    from several bags can differ from the CPU's ordered sum in the last bits. */
    ".visible .entry alien_plan_embedding_bag_bwd_f32(\n"
    "  .param .u64 p_dout, .param .u64 p_values, .param .u64 p_offsets,\n"
    "  .param .u64 p_weights, .param .u64 p_dtable,\n"
    "  .param .s64 p_V, .param .s64 p_D, .param .s64 p_L, .param .s32 p_B,\n"
    "  .param .s32 p_mode, .param .s32 p_has_w, .param .s32 p_idx_is_i64, .param .s32 p_off_is_i64\n"
    ") {\n"
    "  .reg .pred %p<6>; .reg .s32 %r<16>; .reg .s64 %rd<24>; .reg .f32 %f<6>;\n"
    "  ld.param.u64 %rd0, [p_dout]; ld.param.u64 %rd1, [p_values]; ld.param.u64 %rd2, [p_offsets];\n"
    "  ld.param.u64 %rd3, [p_weights]; ld.param.u64 %rd4, [p_dtable];\n"
    "  ld.param.s64 %rd5, [p_V]; ld.param.s64 %rd6, [p_D]; ld.param.s64 %rd7, [p_L];\n"
    "  ld.param.s32 %r0, [p_B]; ld.param.s32 %r1, [p_mode]; ld.param.s32 %r2, [p_has_w];\n"
    "  ld.param.s32 %r3, [p_idx_is_i64]; ld.param.s32 %r4, [p_off_is_i64];\n"
    "  mov.u32 %r5, %ctaid.x; mov.u32 %r6, %tid.x; mov.u32 %r9, %ctaid.y; mov.u32 %r10, %ntid.x;\n"
    /* d = ctaid.y * ntid.x + tid.x in 64 bits: grid.y tiles D > 1024 columns over several blocks. */
    "  mul.wide.u32 %rd8, %r9, %r10; cvt.u64.u32 %rd17, %r6; add.s64 %rd8, %rd8, %rd17;\n"
    "  setp.ge.s32 %p0, %r5, %r0; setp.ge.s64 %p1, %rd8, %rd6;\n"
    "  or.pred %p0, %p0, %p1; @%p0 bra L2_END;\n"
    "  cvt.s64.s32 %rd9, %r5;\n"
    "  setp.ne.s32 %p0, %r4, 0;\n"
    "  @%p0 bra L2_O64;\n"
    "  shl.b64 %rd10, %rd9, 2; add.s64 %rd10, %rd2, %rd10;\n"
    "  ld.global.s32 %r7, [%rd10]; ld.global.s32 %r8, [%rd10 + 4];\n"
    "  cvt.s64.s32 %rd11, %r7; cvt.s64.s32 %rd12, %r8; bra L2_OFF_OK;\n"
    "L2_O64:\n"
    "  shl.b64 %rd10, %rd9, 3; add.s64 %rd10, %rd2, %rd10;\n"
    "  ld.global.s64 %rd11, [%rd10]; ld.global.s64 %rd12, [%rd10 + 8];\n"
    "L2_OFF_OK:\n"
    "  setp.lt.s64 %p1, %rd11, 0; setp.gt.s64 %p2, %rd12, %rd7; setp.lt.s64 %p3, %rd12, %rd11;\n"
    "  or.pred %p1, %p1, %p2; or.pred %p1, %p1, %p3; @%p1 bra L2_END;\n"
    "  mul.lo.s64 %rd13, %rd9, %rd6; add.s64 %rd13, %rd13, %rd8;\n"
    "  shl.b64 %rd13, %rd13, 2; add.s64 %rd13, %rd0, %rd13;\n"
    "  ld.global.f32 %f0, [%rd13];\n"
    "  mov.f32 %f3, 0f3f800000;\n"
    "  setp.ne.s32 %p1, %r1, 0; @!%p1 bra L2_LOOP;\n"
    "  sub.s64 %rd14, %rd12, %rd11; setp.le.s64 %p1, %rd14, 1; @%p1 bra L2_LOOP;\n"
    "  cvt.rn.f32.s64 %f3, %rd14; rcp.rn.f32 %f3, %f3;\n"
    "L2_LOOP:\n"
    "  setp.ge.s64 %p1, %rd11, %rd12; @%p1 bra L2_END;\n"
    "  setp.ne.s32 %p2, %r3, 0;\n"
    "  @%p2 bra L2_I64;\n"
    "  shl.b64 %rd15, %rd11, 2; add.s64 %rd15, %rd1, %rd15;\n"
    "  ld.global.s32 %r7, [%rd15]; cvt.s64.s32 %rd16, %r7; bra L2_IDX_OK;\n"
    "L2_I64:\n"
    "  shl.b64 %rd15, %rd11, 3; add.s64 %rd15, %rd1, %rd15;\n"
    "  ld.global.s64 %rd16, [%rd15];\n"
    "L2_IDX_OK:\n"
    "  setp.lt.s64 %p2, %rd16, 0; setp.ge.s64 %p3, %rd16, %rd5; or.pred %p2, %p2, %p3; @%p2 bra L2_NXT;\n"
    "  mov.f32 %f1, %f0; mul.rn.f32 %f1, %f1, %f3;\n"
    "  setp.ne.s32 %p2, %r2, 0; @!%p2 bra L2_STORE;\n"
    "  shl.b64 %rd15, %rd11, 2; add.s64 %rd15, %rd3, %rd15;\n"
    "  ld.global.f32 %f2, [%rd15]; mul.rn.f32 %f1, %f1, %f2;\n"
    "L2_STORE:\n"
    "  mul.lo.s64 %rd15, %rd16, %rd6; add.s64 %rd15, %rd15, %rd8;\n"
    "  shl.b64 %rd15, %rd15, 2; add.s64 %rd15, %rd4, %rd15;\n"
    "  red.global.add.f32 [%rd15], %f1;\n"
    "L2_NXT: add.s64 %rd11, %rd11, 1; bra L2_LOOP;\n"
    "L2_END: ret;\n"
    "}\n"
    "\n"
    /* 3. RowWiseAdagrad state update: new_acc[v] = acc[v] + mean_d(g_eff[v,d]^2), one thread per row.
     *    Bit-exact with the f32 CPU rt_op_rowwise_adagrad_state (separate IEEE roundings, no fma,
     *    true division by (float)D, acc == 0 copies acc[v] verbatim). wd == 0 sums g*g in the CPU's
     *    canonical AVX-512 order: 16 lane partials over the first floor(D/16)*16 columns, the fixed
     *    _mm512_reduce_add_ps tree, then a sequential tail. wd != 0 sums (g + wd*w)^2 sequentially. */
    ".visible .entry alien_plan_rowwise_adagrad_state_f32(\n"
    "  .param .u64 p_acc, .param .u64 p_grad, .param .u64 p_new_acc,\n"
    "  .param .s64 p_V, .param .s64 p_D, .param .u64 p_w, .param .f32 p_wd\n"
    ") {\n"
    "  .reg .pred %p<4>; .reg .s32 %r<4>; .reg .s64 %rd<16>; .reg .f32 %f<32>;\n"
    "  ld.param.u64 %rd0, [p_acc]; ld.param.u64 %rd1, [p_grad]; ld.param.u64 %rd2, [p_new_acc];\n"
    "  ld.param.s64 %rd3, [p_V]; ld.param.s64 %rd4, [p_D]; ld.param.u64 %rd12, [p_w]; ld.param.f32 %f3, [p_wd];\n"
    "  mov.u32 %r0, %ctaid.x; mov.u32 %r1, %ntid.x; mov.u32 %r2, %tid.x;\n"
    /* M-1: true 64-bit gidx = (u64)ctaid * (u64)ntid + (u64)tid (no 32-bit overflow). */
    "  mul.wide.u32 %rd5, %r0, %r1;\n"
    "  cvt.u64.u32 %rd11, %r2;\n"
    "  add.s64 %rd5, %rd5, %rd11;\n"
    "  setp.ge.s64 %p0, %rd5, %rd3; @%p0 bra L3_END;\n"
    "  mul.lo.s64 %rd6, %rd5, %rd4;\n"
    "  mov.s64 %rd7, 0; mov.f32 %f0, 0f00000000;\n"
    "  setp.eq.f32 %p1, %f3, 0f00000000; @!%p1 bra L3_WD;\n"
    "  mov.f32 %f16, 0f00000000; mov.f32 %f17, 0f00000000; mov.f32 %f18, 0f00000000; mov.f32 %f19, 0f00000000; mov.f32 %f20, 0f00000000; mov.f32 %f21, 0f00000000; mov.f32 %f22, 0f00000000; mov.f32 %f23, 0f00000000;\n"
    "  mov.f32 %f24, 0f00000000; mov.f32 %f25, 0f00000000; mov.f32 %f26, 0f00000000; mov.f32 %f27, 0f00000000; mov.f32 %f28, 0f00000000; mov.f32 %f29, 0f00000000; mov.f32 %f30, 0f00000000; mov.f32 %f31, 0f00000000;\n"
    "L3_V16:\n"
    "  add.s64 %rd8, %rd7, 16; setp.gt.s64 %p2, %rd8, %rd4; @%p2 bra L3_TREE;\n"
    "  add.s64 %rd9, %rd6, %rd7; shl.b64 %rd9, %rd9, 2; add.s64 %rd9, %rd1, %rd9;\n"
    "  ld.global.f32 %f1, [%rd9]; mul.rn.f32 %f1, %f1, %f1; add.rn.f32 %f16, %f16, %f1;\n"
    "  ld.global.f32 %f1, [%rd9 + 4]; mul.rn.f32 %f1, %f1, %f1; add.rn.f32 %f17, %f17, %f1;\n"
    "  ld.global.f32 %f1, [%rd9 + 8]; mul.rn.f32 %f1, %f1, %f1; add.rn.f32 %f18, %f18, %f1;\n"
    "  ld.global.f32 %f1, [%rd9 + 12]; mul.rn.f32 %f1, %f1, %f1; add.rn.f32 %f19, %f19, %f1;\n"
    "  ld.global.f32 %f1, [%rd9 + 16]; mul.rn.f32 %f1, %f1, %f1; add.rn.f32 %f20, %f20, %f1;\n"
    "  ld.global.f32 %f1, [%rd9 + 20]; mul.rn.f32 %f1, %f1, %f1; add.rn.f32 %f21, %f21, %f1;\n"
    "  ld.global.f32 %f1, [%rd9 + 24]; mul.rn.f32 %f1, %f1, %f1; add.rn.f32 %f22, %f22, %f1;\n"
    "  ld.global.f32 %f1, [%rd9 + 28]; mul.rn.f32 %f1, %f1, %f1; add.rn.f32 %f23, %f23, %f1;\n"
    "  ld.global.f32 %f1, [%rd9 + 32]; mul.rn.f32 %f1, %f1, %f1; add.rn.f32 %f24, %f24, %f1;\n"
    "  ld.global.f32 %f1, [%rd9 + 36]; mul.rn.f32 %f1, %f1, %f1; add.rn.f32 %f25, %f25, %f1;\n"
    "  ld.global.f32 %f1, [%rd9 + 40]; mul.rn.f32 %f1, %f1, %f1; add.rn.f32 %f26, %f26, %f1;\n"
    "  ld.global.f32 %f1, [%rd9 + 44]; mul.rn.f32 %f1, %f1, %f1; add.rn.f32 %f27, %f27, %f1;\n"
    "  ld.global.f32 %f1, [%rd9 + 48]; mul.rn.f32 %f1, %f1, %f1; add.rn.f32 %f28, %f28, %f1;\n"
    "  ld.global.f32 %f1, [%rd9 + 52]; mul.rn.f32 %f1, %f1, %f1; add.rn.f32 %f29, %f29, %f1;\n"
    "  ld.global.f32 %f1, [%rd9 + 56]; mul.rn.f32 %f1, %f1, %f1; add.rn.f32 %f30, %f30, %f1;\n"
    "  ld.global.f32 %f1, [%rd9 + 60]; mul.rn.f32 %f1, %f1, %f1; add.rn.f32 %f31, %f31, %f1;\n"
    "  mov.s64 %rd7, %rd8; bra L3_V16;\n"
    "L3_TREE:\n"
    "  add.rn.f32 %f16, %f24, %f16; add.rn.f32 %f17, %f25, %f17; add.rn.f32 %f18, %f26, %f18; add.rn.f32 %f19, %f27, %f19;\n"
    "  add.rn.f32 %f20, %f28, %f20; add.rn.f32 %f21, %f29, %f21; add.rn.f32 %f22, %f30, %f22; add.rn.f32 %f23, %f31, %f23;\n"
    "  add.rn.f32 %f16, %f20, %f16; add.rn.f32 %f17, %f21, %f17; add.rn.f32 %f18, %f22, %f18; add.rn.f32 %f19, %f23, %f19;\n"
    "  add.rn.f32 %f16, %f16, %f18; add.rn.f32 %f17, %f17, %f19; add.rn.f32 %f0, %f16, %f17;\n"
    "L3_TAIL:\n"
    "  setp.ge.s64 %p2, %rd7, %rd4; @%p2 bra L3_DONE;\n"
    "  add.s64 %rd9, %rd6, %rd7; shl.b64 %rd9, %rd9, 2; add.s64 %rd9, %rd1, %rd9;\n"
    "  ld.global.f32 %f1, [%rd9]; mul.rn.f32 %f1, %f1, %f1; add.rn.f32 %f0, %f0, %f1;\n"
    "  add.s64 %rd7, %rd7, 1; bra L3_TAIL;\n"
    "L3_WD:\n"
    "  setp.ge.s64 %p2, %rd7, %rd4; @%p2 bra L3_DONE;\n"
    "  add.s64 %rd9, %rd6, %rd7; shl.b64 %rd9, %rd9, 2;\n"
    "  add.s64 %rd10, %rd1, %rd9; ld.global.f32 %f1, [%rd10];\n"
    "  add.s64 %rd10, %rd12, %rd9; ld.global.f32 %f2, [%rd10];\n"
    "  mul.rn.f32 %f2, %f3, %f2; add.rn.f32 %f1, %f1, %f2; mul.rn.f32 %f1, %f1, %f1; add.rn.f32 %f0, %f0, %f1;\n"
    "  add.s64 %rd7, %rd7, 1; bra L3_WD;\n"
    "L3_DONE:\n"
    "  shl.b64 %rd9, %rd5, 2; add.s64 %rd10, %rd0, %rd9; ld.global.f32 %f2, [%rd10];\n"
    "  setp.eq.f32 %p2, %f0, 0f00000000; @%p2 bra L3_STORE;\n"
    "  cvt.rn.f32.s64 %f1, %rd4; div.rn.f32 %f1, %f0, %f1; add.rn.f32 %f2, %f2, %f1;\n"
    "L3_STORE:\n"
    "  add.s64 %rd10, %rd2, %rd9; st.global.f32 [%rd10], %f2;\n"
    "L3_END: ret;\n"
    "}\n"
    "\n"
    /* 4. RowWiseAdagrad param update (1D grid over V*D elements, 64-bit indexing). Mirrors the
     *    f32 CPU rt_op_rowwise_adagrad_param bit for bit (separate IEEE roundings, no fma):
     *      denom = sqrt(new_acc[v]) + eps; scale = lr / denom;
     *      g_eff = (wd == 0) ? g : g + wd * w      (wd == 0 never forms 0 * w, so Inf w stays Inf);
     *      w' = fast_scale ? w - g_eff * scale : w - lr * (g_eff / denom),
     *      fast_scale = isfinite(scale) && (lr == 0 || scale != 0).
     *    The CPU copies an all-zero-grad row verbatim when wd == 0, lr/eps are finite, eps > 0 and
     *    new_acc[v] is finite >= 0; that copy is only observable when the formula changes w's bits
     *    (w == -0.0 or a NaN payload), so only such zero-grad lanes scan their row for a nonzero. */
    ".visible .entry alien_plan_rowwise_adagrad_param_f32(\n"
    "  .param .u64 p_w, .param .u64 p_g, .param .u64 p_new_acc, .param .u64 p_out,\n"
    "  .param .s64 p_V, .param .s64 p_D,\n"
    "  .param .f32 p_lr, .param .f32 p_eps, .param .f32 p_wd\n"
    ") {\n"
    "  .reg .pred %p<8>; .reg .s32 %r<8>; .reg .s64 %rd<20>; .reg .f32 %f<16>;\n"
    "  ld.param.u64 %rd0, [p_w]; ld.param.u64 %rd1, [p_g]; ld.param.u64 %rd2, [p_new_acc];\n"
    "  ld.param.u64 %rd3, [p_out];\n"
    "  ld.param.s64 %rd4, [p_V]; ld.param.s64 %rd5, [p_D];\n"
    "  ld.param.f32 %f0, [p_lr]; ld.param.f32 %f1, [p_eps]; ld.param.f32 %f2, [p_wd];\n"
    "  mov.u32 %r0, %ctaid.x; mov.u32 %r1, %ntid.x; mov.u32 %r2, %tid.x;\n"
    /* M-1: true 64-bit gidx = (u64)ctaid * (u64)ntid + (u64)tid (no 32-bit overflow). */
    "  mul.wide.u32 %rd6, %r0, %r1;\n"
    "  cvt.u64.u32 %rd13, %r2;\n"
    "  add.s64 %rd6, %rd6, %rd13;\n"
    "  mul.lo.s64 %rd7, %rd4, %rd5;\n"
    "  setp.ge.s64 %p0, %rd6, %rd7; @%p0 bra L4_END;\n"
    "  div.s64 %rd8, %rd6, %rd5;\n"
    "  shl.b64 %rd9, %rd8, 2; add.s64 %rd10, %rd2, %rd9;\n"
    "  ld.global.f32 %f3, [%rd10]; sqrt.rn.f32 %f4, %f3; add.rn.f32 %f4, %f4, %f1;\n"
    "  div.rn.f32 %f5, %f0, %f4;\n"
    "  shl.b64 %rd11, %rd6, 2;\n"
    "  add.s64 %rd12, %rd0, %rd11; ld.global.f32 %f6, [%rd12];\n"
    "  add.s64 %rd12, %rd1, %rd11; ld.global.f32 %f7, [%rd12];\n"
    "  mov.f32 %f8, %f7;\n"
    "  setp.eq.f32 %p1, %f2, 0f00000000;\n"
    "  @!%p1 mul.rn.f32 %f9, %f2, %f6;\n"
    "  @!%p1 add.rn.f32 %f8, %f7, %f9;\n"
    "  abs.f32 %f10, %f5; setp.lt.f32 %p2, %f10, 0f7F800000;\n"
    "  setp.eq.f32 %p3, %f0, 0f00000000; setp.ne.f32 %p4, %f5, 0f00000000;\n"
    "  or.pred %p3, %p3, %p4; and.pred %p2, %p2, %p3;\n"
    "  @!%p2 bra L4_SLOW;\n"
    "  mul.rn.f32 %f11, %f8, %f5; bra L4_SUB;\n"
    "L4_SLOW:\n"
    "  div.rn.f32 %f11, %f8, %f4; mul.rn.f32 %f11, %f0, %f11;\n"
    "L4_SUB:\n"
    "  sub.rn.f32 %f12, %f6, %f11;\n"
    "  @!%p1 bra L4_STORE;\n"
    "  setp.eq.f32 %p5, %f7, 0f00000000; @!%p5 bra L4_STORE;\n"
    "  mov.b32 %r3, %f12; mov.b32 %r4, %f6; setp.eq.s32 %p6, %r3, %r4; @%p6 bra L4_STORE;\n"
    "  abs.f32 %f13, %f0; setp.lt.f32 %p6, %f13, 0f7F800000; @!%p6 bra L4_STORE;\n"
    "  abs.f32 %f13, %f1; setp.lt.f32 %p6, %f13, 0f7F800000; @!%p6 bra L4_STORE;\n"
    "  setp.gt.f32 %p6, %f1, 0f00000000; @!%p6 bra L4_STORE;\n"
    "  abs.f32 %f13, %f3; setp.lt.f32 %p6, %f13, 0f7F800000; @!%p6 bra L4_STORE;\n"
    "  setp.ge.f32 %p6, %f3, 0f00000000; @!%p6 bra L4_STORE;\n"
    "  mul.lo.s64 %rd14, %rd8, %rd5; mov.s64 %rd15, 0;\n"
    "L4_SCAN:\n"
    "  setp.ge.s64 %p6, %rd15, %rd5; @%p6 bra L4_COPY;\n"
    "  add.s64 %rd16, %rd14, %rd15; shl.b64 %rd16, %rd16, 2; add.s64 %rd16, %rd1, %rd16;\n"
    /* C `g != 0.0f` is unordered: a NaN grad counts as nonzero and keeps the formula. */
    "  ld.global.f32 %f14, [%rd16]; setp.neu.f32 %p6, %f14, 0f00000000; @%p6 bra L4_STORE;\n"
    "  add.s64 %rd15, %rd15, 1; bra L4_SCAN;\n"
    "L4_COPY:\n"
    "  mov.f32 %f12, %f6;\n"
    "L4_STORE:\n"
    "  add.s64 %rd12, %rd3, %rd11; st.global.f32 [%rd12], %f12;\n"
    "L4_END: ret;\n"
    "}\n"
    "\n"
    /* 5. jagged_to_padded (f32): 1D grid over B*max_len*D, 64-bit indexing.
     *    out[idx] = (j < len_b && src_row in [0,L)) ? values[(off_b+j)*D + d] : pad. */
    ".visible .entry alien_plan_jagged_to_padded_f32(\n"
    "  .param .u64 p_values, .param .u64 p_offsets, .param .u64 p_out,\n"
    "  .param .s64 p_D, .param .s64 p_L, .param .s32 p_B,\n"
    "  .param .s32 p_max_len, .param .s32 p_off_is_i64, .param .f32 p_pad\n"
    ") {\n"
    "  .reg .pred %p<4>; .reg .s32 %r<16>; .reg .s64 %rd<32>; .reg .f32 %f<4>;\n"
    "  ld.param.u64 %rd0, [p_values]; ld.param.u64 %rd1, [p_offsets]; ld.param.u64 %rd2, [p_out];\n"
    "  ld.param.s64 %rd3, [p_D]; ld.param.s64 %rd4, [p_L];\n"
    "  ld.param.s32 %r0, [p_B]; ld.param.s32 %r1, [p_max_len]; ld.param.s32 %r2, [p_off_is_i64];\n"
    "  ld.param.f32 %f0, [p_pad];\n"
    "  mov.u32 %r3, %ctaid.x; mov.u32 %r4, %ntid.x; mov.u32 %r5, %tid.x;\n"
    /* M-1: true 64-bit gidx = (u64)ctaid * (u64)ntid + (u64)tid (no 32-bit overflow). */
    "  mul.wide.u32 %rd5, %r3, %r4;\n"
    "  cvt.u64.u32 %rd24, %r5;\n"
    "  add.s64 %rd5, %rd5, %rd24;\n"
    "  cvt.s64.s32 %rd6, %r0; cvt.s64.s32 %rd7, %r1;\n"
    "  mul.lo.s64 %rd8, %rd6, %rd7; mul.lo.s64 %rd9, %rd8, %rd3;\n"
    "  setp.ge.s64 %p0, %rd5, %rd9; @%p0 bra L5_END;\n"
    "  mul.lo.s64 %rd10, %rd7, %rd3;\n"
    "  div.s64 %rd11, %rd5, %rd10;\n"
    "  mul.lo.s64 %rd12, %rd11, %rd10; sub.s64 %rd13, %rd5, %rd12;\n"
    "  div.s64 %rd14, %rd13, %rd3;\n"
    "  mul.lo.s64 %rd15, %rd14, %rd3; sub.s64 %rd16, %rd13, %rd15;\n"
    "  setp.ne.s32 %p0, %r2, 0;\n"
    "  @%p0 bra L5_O64;\n"
    "  shl.b64 %rd17, %rd11, 2; add.s64 %rd17, %rd1, %rd17;\n"
    "  ld.global.s32 %r7, [%rd17]; ld.global.s32 %r8, [%rd17 + 4];\n"
    "  cvt.s64.s32 %rd18, %r7; cvt.s64.s32 %rd19, %r8; bra L5_OFF_OK;\n"
    "L5_O64:\n"
    "  shl.b64 %rd17, %rd11, 3; add.s64 %rd17, %rd1, %rd17;\n"
    "  ld.global.s64 %rd18, [%rd17]; ld.global.s64 %rd19, [%rd17 + 8];\n"
    "L5_OFF_OK:\n"
    "  sub.s64 %rd20, %rd19, %rd18;\n"
    "  mov.f32 %f1, %f0;\n"
    "  setp.ge.s64 %p0, %rd14, %rd20; @%p0 bra L5_STORE;\n"
    "  setp.lt.s64 %p0, %rd14, 0; @%p0 bra L5_STORE;\n"
    "  add.s64 %rd21, %rd18, %rd14;\n"
    "  setp.lt.s64 %p0, %rd21, 0; @%p0 bra L5_STORE;\n"
    "  setp.ge.s64 %p0, %rd21, %rd4; @%p0 bra L5_STORE;\n"
    "  mul.lo.s64 %rd22, %rd21, %rd3; add.s64 %rd22, %rd22, %rd16;\n"
    "  shl.b64 %rd22, %rd22, 2; add.s64 %rd22, %rd0, %rd22;\n"
    "  ld.global.f32 %f1, [%rd22];\n"
    "L5_STORE:\n"
    "  shl.b64 %rd23, %rd5, 2; add.s64 %rd23, %rd2, %rd23;\n"
    "  st.global.f32 [%rd23], %f1;\n"
    "L5_END: ret;\n"
    "}\n"
    "\n"
    /* 6. padded_to_jagged (f32): 1D grid over L*D, 64-bit indexing.
     *    b = batch_id[l]; if b<0||b>=B or j=l-off_b not in [0,max_len) -> out=0. */
    ".visible .entry alien_plan_padded_to_jagged_f32(\n"
    "  .param .u64 p_padded, .param .u64 p_offsets, .param .u64 p_batch_id, .param .u64 p_out,\n"
    "  .param .s64 p_D, .param .s64 p_L, .param .s32 p_B, .param .s32 p_max_len, .param .s32 p_off_is_i64\n"
    ") {\n"
    "  .reg .pred %p<4>; .reg .s32 %r<16>; .reg .s64 %rd<32>; .reg .f32 %f<2>;\n"
    "  ld.param.u64 %rd0, [p_padded]; ld.param.u64 %rd1, [p_offsets]; ld.param.u64 %rd2, [p_batch_id];\n"
    "  ld.param.u64 %rd3, [p_out];\n"
    "  ld.param.s64 %rd4, [p_D]; ld.param.s64 %rd5, [p_L];\n"
    "  ld.param.s32 %r0, [p_B]; ld.param.s32 %r1, [p_max_len]; ld.param.s32 %r2, [p_off_is_i64];\n"
    "  mov.u32 %r3, %ctaid.x; mov.u32 %r4, %ntid.x; mov.u32 %r5, %tid.x;\n"
    /* M-1: true 64-bit gidx = (u64)ctaid * (u64)ntid + (u64)tid (no 32-bit overflow). */
    "  mul.wide.u32 %rd6, %r3, %r4;\n"
    "  cvt.u64.u32 %rd24, %r5;\n"
    "  add.s64 %rd6, %rd6, %rd24;\n"
    "  mul.lo.s64 %rd7, %rd5, %rd4;\n"
    "  setp.ge.s64 %p0, %rd6, %rd7; @%p0 bra L6_END;\n"
    "  div.s64 %rd8, %rd6, %rd4;\n"
    "  mul.lo.s64 %rd9, %rd8, %rd4; sub.s64 %rd10, %rd6, %rd9;\n"
    "  shl.b64 %rd11, %rd8, 2; add.s64 %rd11, %rd2, %rd11;\n"
    "  ld.global.s32 %r7, [%rd11];\n"
    "  mov.f32 %f0, 0f00000000;\n"
    "  setp.lt.s32 %p0, %r7, 0; @%p0 bra L6_STORE;\n"
    "  setp.ge.s32 %p0, %r7, %r0; @%p0 bra L6_STORE;\n"
    "  cvt.s64.s32 %rd12, %r7;\n"
    "  setp.ne.s32 %p0, %r2, 0;\n"
    "  @%p0 bra L6_O64;\n"
    "  shl.b64 %rd13, %rd12, 2; add.s64 %rd13, %rd1, %rd13;\n"
    "  ld.global.s32 %r8, [%rd13]; cvt.s64.s32 %rd14, %r8; bra L6_OFF_OK;\n"
    "L6_O64:\n"
    "  shl.b64 %rd13, %rd12, 3; add.s64 %rd13, %rd1, %rd13;\n"
    "  ld.global.s64 %rd14, [%rd13];\n"
    "L6_OFF_OK:\n"
    "  sub.s64 %rd15, %rd8, %rd14;\n"
    "  setp.lt.s64 %p0, %rd15, 0; @%p0 bra L6_STORE;\n"
    "  cvt.s64.s32 %rd16, %r1;\n"
    "  setp.ge.s64 %p0, %rd15, %rd16; @%p0 bra L6_STORE;\n"
    "  mul.lo.s64 %rd17, %rd12, %rd16; add.s64 %rd17, %rd17, %rd15;\n"
    "  mul.lo.s64 %rd17, %rd17, %rd4; add.s64 %rd17, %rd17, %rd10;\n"
    "  shl.b64 %rd17, %rd17, 2; add.s64 %rd17, %rd0, %rd17;\n"
    "  ld.global.f32 %f0, [%rd17];\n"
    "L6_STORE:\n"
    "  shl.b64 %rd18, %rd6, 2; add.s64 %rd18, %rd3, %rd18;\n"
    "  st.global.f32 [%rd18], %f0;\n"
    "L6_END: ret;\n"
    "}\n"
    "\n"
    /* 7. bucketize f32 -> i64 via binary search over sorted boundaries */
    ".visible .entry alien_plan_bucketize_f32_i64(\n"
    "  .param .u64 p_x, .param .u64 p_bnd, .param .u64 p_out,\n"
    "  .param .s64 p_N, .param .s64 p_M, .param .s32 p_right\n"
    ") {\n"
    "  .reg .pred %p<4>; .reg .s32 %r<8>; .reg .s64 %rd<16>; .reg .f32 %f<4>;\n"
    "  ld.param.u64 %rd0, [p_x]; ld.param.u64 %rd1, [p_bnd]; ld.param.u64 %rd2, [p_out];\n"
    "  ld.param.s64 %rd3, [p_N]; ld.param.s64 %rd4, [p_M]; ld.param.s32 %r0, [p_right];\n"
    "  mov.u32 %r1, %ctaid.x; mov.u32 %r2, %ntid.x; mov.u32 %r3, %tid.x;\n"
    /* M-1: true 64-bit gidx = (u64)ctaid * (u64)ntid + (u64)tid (no 32-bit overflow). */
    "  mul.wide.u32 %rd5, %r1, %r2;\n"
    "  cvt.u64.u32 %rd14, %r3;\n"
    "  add.s64 %rd5, %rd5, %rd14;\n"
    "  setp.ge.s64 %p0, %rd5, %rd3; @%p0 bra L7_END;\n"
    "  shl.b64 %rd6, %rd5, 2; add.s64 %rd7, %rd0, %rd6; ld.global.f32 %f0, [%rd7];\n"
    "  mov.s64 %rd8, 0; mov.s64 %rd9, %rd4;\n"
    "  setp.neu.f32 %p3, %f0, %f0;\n"
    "  @%p3 mov.s64 %rd8, %rd4;\n"
    "  @%p3 bra L7_DONE;\n"
    "L7_LOOP:\n"
    "  setp.ge.s64 %p1, %rd8, %rd9; @%p1 bra L7_DONE;\n"
    "  add.s64 %rd10, %rd8, %rd9; shr.s64 %rd10, %rd10, 1;\n"
    "  shl.b64 %rd11, %rd10, 2; add.s64 %rd11, %rd1, %rd11; ld.global.f32 %f1, [%rd11];\n"
    /* torch/CPU rt_op_bucketize step: lo = mid + 1 iff !(b >= x) (left) or !(b > x) (right),
     * so a NaN boundary moves lo right; the ordered b < x / b <= x forms did the opposite. */
    "  setp.eq.s32 %p2, %r0, 0;\n"
    "  @%p2 setp.ge.f32 %p3, %f1, %f0;\n"
    "  @!%p2 setp.gt.f32 %p3, %f1, %f0;\n"
    "  @!%p3 add.s64 %rd8, %rd10, 1;\n"
    "  @%p3 mov.s64 %rd9, %rd10;\n"
    "  bra L7_LOOP;\n"
    "L7_DONE:\n"
    "  shl.b64 %rd12, %rd5, 3; add.s64 %rd13, %rd2, %rd12;\n"
    "  st.global.s64 [%rd13], %rd8;\n"
    "L7_END: ret;\n"
    "}\n"
    "\n"
    /* 8. argsort i64 keys -> i64 indices. 1D grid over outer*N (64-bit gidx), one thread per
     *    element: rank(i) = #{j : key_j precedes key_i} + #{j < i : key_j == key_i}, then
     *    out[row, rank(i)] = i. Ranks are distinct, so this is exactly the stable (ascending or
     *    descending) permutation of the CPU merge sort, with O(N) work per thread instead of the
     *    former single-thread O(N^2) insertion sort per row that stalled the stream on long rows. */
    ".visible .entry alien_plan_argsort_i64_rank(\n"
    "  .param .u64 p_x, .param .u64 p_out, .param .s64 p_N, .param .s32 p_desc, .param .s64 p_outer\n"
    ") {\n"
    "  .reg .pred %p<6>; .reg .s32 %r<4>; .reg .s64 %rd<20>;\n"
    "  ld.param.u64 %rd0, [p_x]; ld.param.u64 %rd1, [p_out];\n"
    "  ld.param.s64 %rd2, [p_N]; ld.param.s32 %r0, [p_desc]; ld.param.s64 %rd3, [p_outer];\n"
    "  mov.u32 %r1, %ctaid.x; mov.u32 %r2, %ntid.x; mov.u32 %r3, %tid.x;\n"
    "  mul.wide.u32 %rd4, %r1, %r2;\n"
    "  cvt.u64.u32 %rd5, %r3;\n"
    "  add.s64 %rd4, %rd4, %rd5;\n"
    "  mul.lo.s64 %rd5, %rd3, %rd2;\n"
    "  setp.ge.s64 %p0, %rd4, %rd5; @%p0 bra L8_END;\n"
    "  div.s64 %rd6, %rd4, %rd2;\n"
    "  mul.lo.s64 %rd7, %rd6, %rd2; sub.s64 %rd8, %rd4, %rd7;\n"
    "  shl.b64 %rd9, %rd7, 3; add.s64 %rd10, %rd0, %rd9; add.s64 %rd11, %rd1, %rd9;\n"
    "  shl.b64 %rd12, %rd8, 3; add.s64 %rd12, %rd10, %rd12; ld.global.s64 %rd13, [%rd12];\n"
    "  mov.s64 %rd14, 0; mov.s64 %rd15, 0;\n"
    "  setp.ne.s32 %p1, %r0, 0;\n"
    "L8_LOOP:\n"
    "  setp.ge.s64 %p2, %rd15, %rd2; @%p2 bra L8_PLACE;\n"
    "  shl.b64 %rd16, %rd15, 3; add.s64 %rd16, %rd10, %rd16; ld.global.s64 %rd17, [%rd16];\n"
    "  @!%p1 setp.lt.s64 %p3, %rd17, %rd13;\n"
    "  @%p1 setp.gt.s64 %p3, %rd17, %rd13;\n"
    "  setp.eq.s64 %p4, %rd17, %rd13; setp.lt.s64 %p5, %rd15, %rd8; and.pred %p4, %p4, %p5;\n"
    "  or.pred %p3, %p3, %p4;\n"
    "  @%p3 add.s64 %rd14, %rd14, 1;\n"
    "  add.s64 %rd15, %rd15, 1; bra L8_LOOP;\n"
    "L8_PLACE:\n"
    "  shl.b64 %rd16, %rd14, 3; add.s64 %rd16, %rd11, %rd16; st.global.s64 [%rd16], %rd8;\n"
    "L8_END: ret;\n"
    "}\n"
    "\n"
    /* 9. unique_consecutive i64: single-thread scan.
     *    Writes out[U], inv[N] (dense inverse), counts[U], and total U into n_unique[0].
     *    Caller allocates out[N], inv[N], counts[N], n_unique[1] worst-case. */
    ".visible .entry alien_plan_unique_consecutive_i64(\n"
    "  .param .u64 p_in, .param .u64 p_out, .param .u64 p_inv, .param .u64 p_cnt,\n"
    "  .param .u64 p_n_unique, .param .s64 p_N\n"
    ") {\n"
    "  .reg .pred %p<3>; .reg .s32 %r<4>; .reg .s64 %rd<24>;\n"
    "  ld.param.u64 %rd0, [p_in]; ld.param.u64 %rd1, [p_out]; ld.param.u64 %rd2, [p_inv];\n"
    "  ld.param.u64 %rd3, [p_cnt]; ld.param.u64 %rd4, [p_n_unique]; ld.param.s64 %rd5, [p_N];\n"
    "  mov.u32 %r0, %ctaid.x; mov.u32 %r1, %tid.x; or.b32 %r2, %r0, %r1;\n"
    "  setp.ne.s32 %p0, %r2, 0; @%p0 bra L9_END;\n"
    "  setp.le.s64 %p0, %rd5, 0; @%p0 bra L9_EMPTY;\n"
  /* inv[i-1] is written BEFORE w is incremented so values [10,20,20,30]
   * produce inv = [0,1,1,2] (matches CPU rt_op_unique_consecutive). */
    "  mov.s64 %rd7, 0;              /* w */\n"
    "  st.global.s64 [%rd2], %rd7;   /* inv[0] = 0 */\n"
    "  ld.global.s64 %rd8, [%rd0];   /* cur = in[0] */\n"
    "  mov.s64 %rd9, 1;              /* count */\n"
    "  mov.s64 %rd6, 1;\n"
    "L9_LOOP:\n"
    "  setp.ge.s64 %p0, %rd6, %rd5; @%p0 bra L9_FLUSH;\n"
    "  shl.b64 %rd10, %rd6, 3; add.s64 %rd11, %rd0, %rd10; ld.global.s64 %rd12, [%rd11];\n"
    "  setp.eq.s64 %p1, %rd12, %rd8; @%p1 bra L9_SAMEV;\n"
    "  /* mismatch: emit prev (out[w]=cur, cnt[w]=count), then w++, cur=new, count=1 */\n"
    "  shl.b64 %rd13, %rd7, 3; add.s64 %rd14, %rd1, %rd13; st.global.s64 [%rd14], %rd8;\n"
    "  add.s64 %rd14, %rd3, %rd13; st.global.s64 [%rd14], %rd9;\n"
    "  add.s64 %rd7, %rd7, 1; mov.s64 %rd8, %rd12; mov.s64 %rd9, 1; bra L9_NEXT;\n"
    "L9_SAMEV: add.s64 %rd9, %rd9, 1;\n"
    "L9_NEXT:\n"
    "  /* write inv[i] = w (post-update w, correct for both match and mismatch) */\n"
    "  add.s64 %rd10, %rd2, %rd10; st.global.s64 [%rd10], %rd7;\n"
    "  add.s64 %rd6, %rd6, 1; bra L9_LOOP;\n"
    "L9_FLUSH:\n"
    "  shl.b64 %rd13, %rd7, 3; add.s64 %rd14, %rd1, %rd13; st.global.s64 [%rd14], %rd8;\n"
    "  add.s64 %rd14, %rd3, %rd13; st.global.s64 [%rd14], %rd9;\n"
    "  add.s64 %rd7, %rd7, 1; st.global.s64 [%rd4], %rd7; bra L9_END;\n"
    "L9_EMPTY: mov.s64 %rd7, 0; st.global.s64 [%rd4], %rd7;\n"
    "L9_END: ret;\n"
    "}\n";

/* Lazy module loader. Mirrors rt_cuda_ensure_recsys_mod in rt_cuda_recsys.h. */
__attribute__((unused))
static bool rt_cuda_ensure_plan_ops_mod(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.plan_ops_mod) return true;
    if (!st->is_cuda || !st->cu.loaded) {
        if (errcode) strcpy(errcode, "ERR_NO_CUDA");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "CUDA not initialized");
        return false;
    }
    CUmodule mod = NULL;
    CUresult r = st->cu.cuModuleLoadDataEx(&mod, RT_CUDA_PLAN_OPS_PTX, 0, NULL, NULL);
    if (r != CUDA_SUCCESS || !mod) {
        if (errcode) strcpy(errcode, "ERR_CUDA");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "cuModuleLoadDataEx(plan_ops) failed: %d", r);
        return false;
    }
    bool ok = true;
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_plan_emb_bag,     mod, "alien_plan_embedding_bag_f32") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_plan_emb_bag_bwd, mod, "alien_plan_embedding_bag_bwd_f32") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_plan_rwad_state,  mod, "alien_plan_rowwise_adagrad_state_f32") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_plan_rwad_param,  mod, "alien_plan_rowwise_adagrad_param_f32") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_plan_j2p,         mod, "alien_plan_jagged_to_padded_f32") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_plan_p2j,         mod, "alien_plan_padded_to_jagged_f32") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_plan_bucketize,   mod, "alien_plan_bucketize_f32_i64") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_plan_argsort,     mod, "alien_plan_argsort_i64_rank") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_plan_unique_cons, mod, "alien_plan_unique_consecutive_i64") == CUDA_SUCCESS);
    if (!ok) {
        st->cu.cuModuleUnload(mod);
        if (errcode) strcpy(errcode, "ERR_CUDA");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "cuModuleGetFunction(plan_ops) failed");
        return false;
    }
    st->cu.plan_ops_mod = mod;
    return true;
}

#ifndef RT_CUDA_PLAN_OPS_PTX_ONLY

/* Forward declarations shared with rt_cuda_kernels.h / alien_ml_rt.c. */
static bool rt_cuda_alloc_dev(RtState *st, size_t nbytes, CUdeviceptr *out_ptr, size_t *out_alloc);
static void rt_cuda_free_dev(RtState *st, CUdeviceptr ptr, size_t alloc_bytes);

/* -------------------------------------------------------------------------
 * CUDA launch wrappers for every plan op (eager + PLAN_RUN dispatch).
 *
 * All validate shapes/dtypes/bounds (mirroring the CPU rt_op_* contracts),
 * allocate the output slot via rt_alloc_slot, and cuLaunchKernel on
 * st->cu.stream. They never read device memory on the host except where a
 * CPU-side precomputation is strictly required (padded_to_jagged batch_id,
 * unique_consecutive n_unique); those ops are therefore marked
 * cgraph-unsafe in rt_plan_is_cgraph_safe.
 * ------------------------------------------------------------------------- */

static inline bool rt_cuda_plan_err(char *errcode, char *errbuf, size_t errsz,
                                    const char *code, const char *msg) {
    if (errcode) strcpy(errcode, code);
    if (errbuf && errsz > 0) snprintf(errbuf, errsz, "%s", msg);
    return false;
}

/* Sync-free, stream-ordered fill of a device buffer with any f32 value: the value's
 * 32-bit pattern goes through cuMemsetD32Async (capturable as a memset graph node). */
static bool rt_cuda_plan_fill_f32(RtState *st, CUdeviceptr dst, int64_t n, float v,
                                  char *errcode, char *errbuf, size_t errsz) {
    if (n <= 0) return true;
    uint32_t bits; memcpy(&bits, &v, 4);
    CUresult r = st->cu.cuMemsetD32Async(dst, bits, (size_t)n, st->cu.stream);
    if (r != CUDA_SUCCESS)
        return rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_CUDA", "cuMemsetD32Async(plan fill) failed");
    return true;
}

/* The EmbeddingBag, jagged and padded kernels take B and max_len as .s32 params (EmbeddingBag
 * also launches gridDim.x = B), so a larger value must fail closed: (int32_t) truncation would
 * silently drop bags or, for a negative wrapped max_len, skip every store and return stale VRAM. */
#define RT_CUDA_PLAN_S32_OK(x) ((x) >= 0 && (x) <= (int64_t)INT32_MAX)

/* EmbeddingBag column tiling: block = D threads when D <= 1024, else 256-wide tiles over grid.y
 * (kernels 1 and 2 compute d = ctaid.y * ntid.x + tid.x), so any D the CPU accepts also runs. */
#define RT_CUDA_PLAN_EMB_MAX_D (65535LL * 256LL)
static inline unsigned int rt_cuda_plan_emb_bx(int64_t D) {
    return D <= 1024 ? (unsigned int)D : 256u;
}

/* 1. EmbeddingBag (f32 forward). Grid=(B, ceil(D/bx), 1) block=(bx,1,1). */
static bool rt_cuda_op_embedding_bag(RtState *st, const RtSlot *table, const RtSlot *values,
                                     const RtSlot *offsets, const RtSlot *weights,
                                     int64_t V, int64_t B, int64_t D, int mode,
                                     uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    int64_t vd = 0, bd = 0;
    if (!table || !values || !offsets || table->dtype != DT_F32 ||
        (values->dtype != DT_I32 && values->dtype != DT_I64) ||
        (offsets->dtype != DT_I32 && offsets->dtype != DT_I64) ||
        (weights && (weights->dtype != DT_F32 || weights->numel < values->numel)) ||
        (weights && mode != 0) || (mode != 0 && mode != 1) ||
        V < 0 || B < 0 || B > INT32_MAX || D <= 0 || D > RT_CUDA_PLAN_EMB_MAX_D || B >= offsets->numel ||
        __builtin_mul_overflow(V, D, &vd) || __builtin_mul_overflow(B, D, &bd) ||
        table->numel < vd)
        return rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "invalid CUDA embedding_bag args");
    if (!rt_cuda_ensure_plan_ops_mod(st, errcode, errbuf, errsz)) return false;
    int slot = rt_alloc_slot(st, DT_F32, bd, out_h, errbuf, errsz);
    if (slot < 0) return rt_cuda_plan_err(errcode, NULL, 0, "ERR_OOM", "");
    if (bd == 0) return true;
    RtSlot *out = &st->slots[slot];
    if (!rt_cuda_plan_fill_f32(st, out->dev_ptr, bd, 0.0f, errcode, errbuf, errsz)) {
        rt_free_slot_idx(st, slot); *out_h = 0; return false;
    }
    int64_t L = values->numel;
    int32_t Bi = (int32_t)B, mi = mode, hw = weights ? 1 : 0;
    int32_t ii64 = values->dtype == DT_I64 ? 1 : 0, oi64 = offsets->dtype == DT_I64 ? 1 : 0;
    CUdeviceptr p_tbl = table->dev_ptr, p_val = values->dev_ptr, p_off = offsets->dev_ptr;
    CUdeviceptr p_w = weights ? weights->dev_ptr : (CUdeviceptr)0;
    CUdeviceptr p_out = out->dev_ptr;
    void *params[13] = { &p_tbl, &p_val, &p_off, &p_w, &p_out, &V, &D, &L, &Bi, &mi, &hw, &ii64, &oi64 };
    unsigned int bx = rt_cuda_plan_emb_bx(D), gy = (unsigned int)((D + bx - 1) / bx);
    CUresult r = st->cu.cuLaunchKernel(st->cu.fn_plan_emb_bag, (unsigned int)B, gy, 1u,
                                       bx, 1u, 1u, 0, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) {
        rt_free_slot_idx(st, slot); *out_h = 0;
        return rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_CUDA", "embedding_bag launch failed");
    }
    st->cuda_launches++;
    return true;
}

/* 2. EmbeddingBag backward -> [V,D] grad table via atomic adds. */
static bool rt_cuda_op_embedding_bag_bwd(RtState *st, const RtSlot *grad_out, const RtSlot *values,
                                         const RtSlot *offsets, const RtSlot *weights,
                                         int64_t V, int64_t B, int64_t D, int mode,
                                         uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    int64_t vd = 0, bd = 0;
    if (!grad_out || !values || !offsets || grad_out->dtype != DT_F32 ||
        (values->dtype != DT_I32 && values->dtype != DT_I64) ||
        (offsets->dtype != DT_I32 && offsets->dtype != DT_I64) ||
        (weights && (weights->dtype != DT_F32 || weights->numel < values->numel)) ||
        (weights && mode != 0) || (mode != 0 && mode != 1) ||
        V < 0 || B < 0 || B > INT32_MAX || D <= 0 || D > RT_CUDA_PLAN_EMB_MAX_D || B >= offsets->numel ||
        __builtin_mul_overflow(V, D, &vd) || __builtin_mul_overflow(B, D, &bd) ||
        grad_out->numel < bd)
        return rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "invalid CUDA embedding_bag_bwd args");
    if (!rt_cuda_ensure_plan_ops_mod(st, errcode, errbuf, errsz)) return false;
    int slot = rt_alloc_slot(st, DT_F32, vd, out_h, errbuf, errsz);
    if (slot < 0) return rt_cuda_plan_err(errcode, NULL, 0, "ERR_OOM", "");
    RtSlot *out = &st->slots[slot];
    if (vd == 0) return true;
    if (!rt_cuda_plan_fill_f32(st, out->dev_ptr, vd, 0.0f, errcode, errbuf, errsz)) {
        rt_free_slot_idx(st, slot); *out_h = 0; return false;
    }
    int64_t L = values->numel;
    /* Nothing to scatter: zero grad table already written, zero launches needed
     * (also prevents cuLaunchKernel with gridDimX == 0 when B == 0).
     * L-1: do NOT bump cuda_launches on the early-return no-op path. */
    if (B == 0 || L == 0) return true;
    int32_t Bi = (int32_t)B, mi = mode, hw = weights ? 1 : 0;
    int32_t ii64 = values->dtype == DT_I64 ? 1 : 0, oi64 = offsets->dtype == DT_I64 ? 1 : 0;
    CUdeviceptr p_go = grad_out->dev_ptr, p_val = values->dev_ptr, p_off = offsets->dev_ptr;
    CUdeviceptr p_w = weights ? weights->dev_ptr : (CUdeviceptr)0;
    CUdeviceptr p_dt = out->dev_ptr;
    void *params[13] = { &p_go, &p_val, &p_off, &p_w, &p_dt, &V, &D, &L, &Bi, &mi, &hw, &ii64, &oi64 };
    unsigned int bx = rt_cuda_plan_emb_bx(D), gy = (unsigned int)((D + bx - 1) / bx);
    CUresult r = st->cu.cuLaunchKernel(st->cu.fn_plan_emb_bag_bwd, (unsigned int)B, gy, 1u,
                                       bx, 1u, 1u, 0, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) {
        rt_free_slot_idx(st, slot); *out_h = 0;
        return rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_CUDA", "embedding_bag_bwd launch failed");
    }
    st->cuda_launches++;
    return true;
}

/* 3. RowWiseAdagrad state update. Grid=(ceil(V/256),1,1) block=(256,1,1). The kernel folds wd*w
 * into g_eff exactly like the CPU path (wd == 0 never reads the weights), so any wd is supported. */
static bool rt_cuda_op_rowwise_adagrad_state(RtState *st, const RtSlot *weight, const RtSlot *grad,
                                             const RtSlot *sum_sq, int64_t V, int64_t D, double wd,
                                             uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    int64_t vd = 0;
    if (!weight || !grad || !sum_sq || weight->dtype != DT_F32 || grad->dtype != DT_F32 ||
        sum_sq->dtype != DT_F32 || V < 0 || D <= 0 || __builtin_mul_overflow(V, D, &vd) ||
        weight->numel < vd || grad->numel < vd || sum_sq->numel < V)
        return rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "invalid CUDA rowwise_adagrad_state args");
    if (!rt_cuda_ensure_plan_ops_mod(st, errcode, errbuf, errsz)) return false;
    int slot = rt_alloc_slot(st, DT_F32, V, out_h, errbuf, errsz);
    if (slot < 0) return rt_cuda_plan_err(errcode, NULL, 0, "ERR_OOM", "");
    if (V == 0) return true;
    RtSlot *out = &st->slots[slot];
    float wdf = (float)wd;
    CUdeviceptr p_acc = sum_sq->dev_ptr, p_g = grad->dev_ptr, p_na = out->dev_ptr, p_w = weight->dev_ptr;
    void *params[7] = { &p_acc, &p_g, &p_na, &V, &D, &p_w, &wdf };
    unsigned int gx = (unsigned int)((V + 255) / 256);
    CUresult r = st->cu.cuLaunchKernel(st->cu.fn_plan_rwad_state, gx, 1u, 1u, 256u, 1u, 1u,
                                       0, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) {
        rt_free_slot_idx(st, slot); *out_h = 0;
        return rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_CUDA", "rwad_state launch failed");
    }
    st->cuda_launches++;
    return true;
}

/* 4. RowWiseAdagrad param update. Grid=(ceil(V*D/256),1,1) block=(256,1,1). */
static bool rt_cuda_op_rowwise_adagrad_param(RtState *st, const RtSlot *weight, const RtSlot *grad,
                                             const RtSlot *new_sum_sq, int64_t V, int64_t D,
                                             double lr, double wd, double eps,
                                             uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    int64_t vd = 0;
    if (!weight || !grad || !new_sum_sq || weight->dtype != DT_F32 || grad->dtype != DT_F32 ||
        new_sum_sq->dtype != DT_F32 || V < 0 || D <= 0 || __builtin_mul_overflow(V, D, &vd) ||
        weight->numel < vd || grad->numel < vd || new_sum_sq->numel < V)
        return rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "invalid CUDA rowwise_adagrad_param args");
    if (!rt_cuda_ensure_plan_ops_mod(st, errcode, errbuf, errsz)) return false;
    int slot = rt_alloc_slot(st, DT_F32, vd, out_h, errbuf, errsz);
    if (slot < 0) return rt_cuda_plan_err(errcode, NULL, 0, "ERR_OOM", "");
    if (vd == 0) return true;
    RtSlot *out = &st->slots[slot];
    float lrf = (float)lr, epsf = (float)eps, wdf = (float)wd;
    CUdeviceptr p_w = weight->dev_ptr, p_g = grad->dev_ptr, p_na = new_sum_sq->dev_ptr, p_out = out->dev_ptr;
    void *params[9] = { &p_w, &p_g, &p_na, &p_out, &V, &D, &lrf, &epsf, &wdf };
    /* 1D grid over V*D with 256-wide blocks keeps gridDim.y == 1, avoiding the
     * 65535 cap, and ensures 64-bit index multiplies for D > 65535 / V*D > 2**31. */
    unsigned int gx = (unsigned int)((vd + 255) / 256);
    CUresult r = st->cu.cuLaunchKernel(st->cu.fn_plan_rwad_param,
                                       gx, 1u, 1u, 256u, 1u, 1u,
                                       0, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) {
        rt_free_slot_idx(st, slot); *out_h = 0;
        return rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_CUDA", "rwad_param launch failed");
    }
    st->cuda_launches++;
    return true;
}

/* 5. Jagged -> Padded (f32). Grid=(ceil(B*max_len*D/256),1,1) block=(256,1,1), any D. */
static bool rt_cuda_op_jagged_to_padded(RtState *st, const RtSlot *values, const RtSlot *offsets,
                                        int64_t B, int64_t max_len, int64_t D, const AlienArg *pad_val,
                                        uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    int64_t bm = 0, bmd = 0;
    /* The pad scalar was parsed for the OP's declared dtype: reading a non-f32 AlienArg through
     * val.f32 would silently reinterpret its bits (the CPU op rejects the same mismatch). */
    if (!values || !offsets || !pad_val || values->dtype != DT_F32 || pad_val->dtype != (int32_t)DT_F32 ||
        (offsets->dtype != DT_I32 && offsets->dtype != DT_I64) ||
        !RT_CUDA_PLAN_S32_OK(B) || !RT_CUDA_PLAN_S32_OK(max_len) || D <= 0 || B >= offsets->numel ||
        (values->numel % D) != 0 ||
        __builtin_mul_overflow(B, max_len, &bm) || __builtin_mul_overflow(bm, D, &bmd))
        return rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "invalid CUDA jagged_to_padded args");
    if (!rt_cuda_ensure_plan_ops_mod(st, errcode, errbuf, errsz)) return false;
    int slot = rt_alloc_slot(st, DT_F32, bmd, out_h, errbuf, errsz);
    if (slot < 0) return rt_cuda_plan_err(errcode, NULL, 0, "ERR_OOM", "");
    if (bmd == 0) return true;
    RtSlot *out = &st->slots[slot];
    int64_t L = values->numel / D;
    int32_t Bi = (int32_t)B, mli = (int32_t)max_len, oi64 = offsets->dtype == DT_I64 ? 1 : 0;
    float pv = pad_val->val.f32;
    CUdeviceptr p_val = values->dev_ptr, p_off = offsets->dev_ptr, p_out = out->dev_ptr;
    void *params[9] = { &p_val, &p_off, &p_out, &D, &L, &Bi, &mli, &oi64, &pv };
    /* 1D grid over B*max_len*D keeps gridDim.y <= 65535 even for huge max_len or D. */
    unsigned int gx = (unsigned int)((bmd + 255) / 256);
    CUresult r = st->cu.cuLaunchKernel(st->cu.fn_plan_j2p,
                                       gx, 1u, 1u, 256u, 1u, 1u,
                                       0, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) {
        rt_free_slot_idx(st, slot); *out_h = 0;
        return rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_CUDA", "jagged_to_padded launch failed");
    }
    st->cuda_launches++;
    return true;
}

/* 6. Padded -> Jagged (f32). Precomputes batch_id[L] on the host from offsets
 * (synchronous DtoH), uploads once, then launches. cgraph-unsafe. */
static bool rt_cuda_op_padded_to_jagged(RtState *st, const RtSlot *dense, const RtSlot *offsets,
                                        int64_t B, int64_t max_len, int64_t D, int64_t L,
                                        uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    int64_t bm = 0, bmd = 0, ld = 0;
    if (!dense || !offsets || dense->dtype != DT_F32 ||
        (offsets->dtype != DT_I32 && offsets->dtype != DT_I64) ||
        !RT_CUDA_PLAN_S32_OK(B) || !RT_CUDA_PLAN_S32_OK(max_len) || D <= 0 || L < 0 || B >= offsets->numel ||
        /* The output must fit a slot, which also bounds the host batch_id[L] buffer below:
         * L = 2^62 made (size_t)L * 4 wrap to 0 and the -1 prefill smash the heap. */
        L > (int64_t)(RT_MAX_SLOT_BYTES / sizeof(float)) ||
        __builtin_mul_overflow(B, max_len, &bm) || __builtin_mul_overflow(bm, D, &bmd) ||
        __builtin_mul_overflow(L, D, &ld) || ld > (int64_t)(RT_MAX_SLOT_BYTES / sizeof(float)) ||
        dense->numel < bmd)
        return rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "invalid CUDA padded_to_jagged args");
    if (st->cu.is_capturing)
        return rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_UNSUPPORTED", "padded_to_jagged not cgraph-safe");
    if (!rt_cuda_ensure_plan_ops_mod(st, errcode, errbuf, errsz)) return false;
    /* DtoH offsets to compute batch_id[L] on host. */
    size_t off_es = offsets->dtype == DT_I64 ? 8 : 4;
    size_t off_bytes = (size_t)(B + 1) * off_es;
    void *host_off = malloc(off_bytes > 0 ? off_bytes : 1);
    if (!host_off) return rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_OOM", "padded_to_jagged offsets OOM");
    if (rt_cuda_sync(st) != CUDA_SUCCESS ||
        st->cu.cuMemcpyDtoH_v2(host_off, offsets->dev_ptr, off_bytes) != CUDA_SUCCESS) {
        free(host_off);
        return rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_CUDA", "padded_to_jagged offsets DtoH failed");
    }
    /* Validate monotone offsets 0 <= off[0] <= off[1] <= ... <= L. */
    int64_t prev = 0;
    for (int64_t b = 0; b <= B; ++b) {
        int64_t v = offsets->dtype == DT_I64 ? ((int64_t *)host_off)[b] : (int64_t)((int32_t *)host_off)[b];
        if (v < prev || v > L) {
            free(host_off);
            return rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "padded_to_jagged non-monotonic or OOB offset");
        }
        prev = v;
    }
    int32_t *batch_id = (int32_t *)malloc((size_t)(L > 0 ? L : 1) * 4);
    if (!batch_id) {
        free(host_off);
        return rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_OOM", "padded_to_jagged batch_id OOM");
    }
    /* Pre-fill with -1 sentinel so rows beyond offsets[B-1]..L (if any) take the
     * b < 0 branch in the PTX kernel and store 0.0 instead of reading padded. */
    for (int64_t j = 0; j < L; ++j) batch_id[j] = -1;
    for (int64_t b = 0; b < B; ++b) {
        int64_t s0 = offsets->dtype == DT_I64 ? ((int64_t *)host_off)[b] : (int64_t)((int32_t *)host_off)[b];
        int64_t s1 = offsets->dtype == DT_I64 ? ((int64_t *)host_off)[b + 1] : (int64_t)((int32_t *)host_off)[b + 1];
        for (int64_t j = s0; j < s1 && j < L; ++j) batch_id[j] = (int32_t)b;
    }
    free(host_off);
    int slot = rt_alloc_slot(st, DT_F32, ld, out_h, errbuf, errsz);
    if (slot < 0) { free(batch_id); return rt_cuda_plan_err(errcode, NULL, 0, "ERR_OOM", ""); }
    RtSlot *out = &st->slots[slot];
    if (ld == 0) { free(batch_id); return true; }
    CUdeviceptr p_bid = 0; size_t bid_alloc = 0;
    /* Synchronous HtoD so `batch_id` stays alive on the host until the driver has
     * consumed it (no UAF on host free, even on a stream with pending async work). */
    if (!rt_cuda_alloc_dev(st, (size_t)L * 4, &p_bid, &bid_alloc) ||
        st->cu.cuMemcpyHtoD_v2(p_bid, batch_id, (size_t)L * 4) != CUDA_SUCCESS) {
        free(batch_id);
        if (p_bid) rt_cuda_free_dev(st, p_bid, bid_alloc);
        rt_free_slot_idx(st, slot); *out_h = 0;
        return rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_CUDA", "padded_to_jagged batch_id upload failed");
    }
    free(batch_id);
    int32_t Bi = (int32_t)B, mli = (int32_t)max_len, oi64 = offsets->dtype == DT_I64 ? 1 : 0;
    CUdeviceptr p_d = dense->dev_ptr, p_off = offsets->dev_ptr, p_out = out->dev_ptr;
    void *params[9] = { &p_d, &p_off, &p_bid, &p_out, &D, &L, &Bi, &mli, &oi64 };
    /* 1D grid over L*D (no inner block over D any more). */
    unsigned int gx = (unsigned int)((ld + 255) / 256);
    CUresult r = st->cu.cuLaunchKernel(st->cu.fn_plan_p2j,
                                       gx, 1u, 1u, 256u, 1u, 1u, 0, st->cu.stream, params, NULL);
    if (r == CUDA_SUCCESS) r = rt_cuda_sync(st);
    rt_cuda_free_dev(st, p_bid, bid_alloc);
    if (r != CUDA_SUCCESS) {
        rt_free_slot_idx(st, slot); *out_h = 0;
        return rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_CUDA", "padded_to_jagged launch failed");
    }
    st->cuda_launches++;
    return true;
}

/* 7. Bucketize f32 inputs against sorted f32 boundaries -> i64 indices. */
static bool rt_cuda_op_bucketize(RtState *st, const RtSlot *in, const RtSlot *boundaries,
                                 bool right, uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    if (!in || !boundaries || in->dtype != DT_F32 || boundaries->dtype != DT_F32)
        return rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "CUDA bucketize requires f32 input + f32 boundaries");
    if (!rt_cuda_ensure_plan_ops_mod(st, errcode, errbuf, errsz)) return false;
    int slot = rt_alloc_slot(st, DT_I64, in->numel, out_h, errbuf, errsz);
    if (slot < 0) return rt_cuda_plan_err(errcode, NULL, 0, "ERR_OOM", "");
    if (in->numel == 0) return true;
    RtSlot *out = &st->slots[slot];
    int64_t N = in->numel, M = boundaries->numel;
    int32_t ri = right ? 1 : 0;
    CUdeviceptr p_x = in->dev_ptr, p_b = boundaries->dev_ptr, p_out = out->dev_ptr;
    void *params[6] = { &p_x, &p_b, &p_out, &N, &M, &ri };
    unsigned int gx = (unsigned int)((N + 255) / 256);
    CUresult r = st->cu.cuLaunchKernel(st->cu.fn_plan_bucketize, gx, 1u, 1u, 256u, 1u, 1u,
                                       0, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) {
        rt_free_slot_idx(st, slot); *out_h = 0;
        return rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_CUDA", "bucketize launch failed");
    }
    st->cuda_launches++;
    return true;
}

/* 8. Argsort i64 along axis_len for `outer` rows (inner=1 required).
 * Grid=(ceil(outer*axis_len/256),1,1) block=(256,1,1): one rank thread per element. */
static bool rt_cuda_op_argsort(RtState *st, const RtSlot *in, int64_t outer, int64_t axis_len,
                               int64_t inner, bool descending, uint64_t *out_h,
                               char *errcode, char *errbuf, size_t errsz) {
    int64_t oa = 0, total = 0;
    if (!in || in->dtype != DT_I64 || outer < 0 || axis_len < 0 || inner != 1 ||
        __builtin_mul_overflow(outer, axis_len, &oa) || __builtin_mul_overflow(oa, inner, &total) ||
        in->numel < total)
        return rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "CUDA argsort requires i64 input and inner=1");
    if (!rt_cuda_ensure_plan_ops_mod(st, errcode, errbuf, errsz)) return false;
    int slot = rt_alloc_slot(st, DT_I64, total, out_h, errbuf, errsz);
    if (slot < 0) return rt_cuda_plan_err(errcode, NULL, 0, "ERR_OOM", "");
    if (total == 0 || outer == 0 || axis_len == 0) return true;
    RtSlot *out = &st->slots[slot];
    int32_t desc = descending ? 1 : 0;
    CUdeviceptr p_x = in->dev_ptr, p_out = out->dev_ptr;
    void *params[5] = { &p_x, &p_out, &axis_len, &desc, &outer };
    /* One thread per element over the flat outer*axis_len index space (gridDim.y stays 1). */
    unsigned int gx = (unsigned int)((total + 255) / 256);
    CUresult r = st->cu.cuLaunchKernel(st->cu.fn_plan_argsort,
                                       gx, 1u, 1u, 256u, 1u, 1u,
                                       0, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) {
        rt_free_slot_idx(st, slot); *out_h = 0;
        return rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_CUDA", "argsort launch failed");
    }
    st->cuda_launches++;
    return true;
}

/* Copies nbytes between device buffers in stream order for the eager (never capturing) paths.
 * cuMemcpyDtoDAsync_v2 and cuMemcpyDtoD_v2 are optional driver symbols (NULL when absent, which
 * used to crash UNIQUE_CONSECUTIVE), so fall back to the legacy-stream copy, which the blocking
 * st->cu.stream orders against, and then to a synchronous bounce through host memory. */
static CUresult rt_cuda_plan_copy_d2d(RtState *st, CUdeviceptr dst, CUdeviceptr src, size_t nbytes) {
    if (nbytes == 0) return CUDA_SUCCESS;
    if (st->cu.cuMemcpyDtoDAsync_v2) return st->cu.cuMemcpyDtoDAsync_v2(dst, src, nbytes, st->cu.stream);
    if (st->cu.is_capturing) return CUDA_ERROR_STREAM_CAPTURE_UNSUPPORTED;
    /* The legacy-stream copies below do not order against a CU_STREAM_NON_BLOCKING st->cu.stream
     * (user STREAM_SET streams): drain it first, and drain the legacy stream after the copy so
     * neither buffer goes back to the stream-ordered pool while the copy may still run. */
    CUresult r = rt_cuda_sync(st);
    if (r != CUDA_SUCCESS) return r;
    void *bounce = NULL;
    if (st->cu.cuMemcpyDtoD_v2) {
        r = st->cu.cuMemcpyDtoD_v2(dst, src, nbytes);
    } else {
        bounce = malloc(nbytes);
        if (!bounce) return 2; /* CUDA_ERROR_OUT_OF_MEMORY */
        r = st->cu.cuMemcpyDtoH_v2(bounce, src, nbytes);
        if (r == CUDA_SUCCESS) r = st->cu.cuMemcpyHtoD_v2(dst, bounce, nbytes);
    }
    /* Pageable HtoD and DtoD may return before the copy lands; bounce stays alive until then. */
    if (r == CUDA_SUCCESS) {
        r = st->cu.cuStreamSynchronize(NULL);
        if (r != CUDA_SUCCESS) st->poisoned = true;
    }
    free(bounce);
    return r;
}

/* 9. UniqueConsecutive i64. Allocates worst-case N, launches scan kernel, syncs,
 * DtoH's n_unique, then D2D copies the first n_unique elements into a right-sized
 * final slot. cgraph-unsafe because of the DtoH of n_unique. */
static bool rt_cuda_op_unique_consecutive(RtState *st, const RtSlot *in, uint64_t *out_h,
                                          char *errcode, char *errbuf, size_t errsz) {
    if (!in || in->dtype != DT_I64)
        return rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "CUDA unique_consecutive requires i64 input");
    if (st->cu.is_capturing)
        return rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_UNSUPPORTED", "unique_consecutive not cgraph-safe");
    if (!rt_cuda_ensure_plan_ops_mod(st, errcode, errbuf, errsz)) return false;
    int64_t N = in->numel;
    if (N == 0) {
        int slot = rt_alloc_slot(st, DT_I64, 0, out_h, errbuf, errsz);
        if (slot < 0) return rt_cuda_plan_err(errcode, NULL, 0, "ERR_OOM", "");
        return true;
    }
    CUdeviceptr p_out = 0, p_inv = 0, p_cnt = 0, p_nu = 0;
    size_t a_out = 0, a_inv = 0, a_cnt = 0, a_nu = 0;
    if (!rt_cuda_alloc_dev(st, (size_t)N * 8, &p_out, &a_out) ||
        !rt_cuda_alloc_dev(st, (size_t)N * 8, &p_inv, &a_inv) ||
        !rt_cuda_alloc_dev(st, (size_t)N * 8, &p_cnt, &a_cnt) ||
        !rt_cuda_alloc_dev(st, 8, &p_nu, &a_nu)) {
        if (p_out) rt_cuda_free_dev(st, p_out, a_out);
        if (p_inv) rt_cuda_free_dev(st, p_inv, a_inv);
        if (p_cnt) rt_cuda_free_dev(st, p_cnt, a_cnt);
        if (p_nu) rt_cuda_free_dev(st, p_nu, a_nu);
        return rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_OOM", "unique_consecutive scratch OOM");
    }
    CUdeviceptr p_in = in->dev_ptr;
    void *params[6] = { &p_in, &p_out, &p_inv, &p_cnt, &p_nu, &N };
    CUresult r = st->cu.cuLaunchKernel(st->cu.fn_plan_unique_cons, 1u, 1u, 1u, 1u, 1u, 1u,
                                       0, st->cu.stream, params, NULL);
    int64_t n_unique_host = 0;
    if (r == CUDA_SUCCESS) r = rt_cuda_sync(st);
    if (r == CUDA_SUCCESS) r = st->cu.cuMemcpyDtoH_v2(&n_unique_host, p_nu, 8);
    if (r != CUDA_SUCCESS || n_unique_host < 0 || n_unique_host > N) {
        rt_cuda_free_dev(st, p_out, a_out); rt_cuda_free_dev(st, p_inv, a_inv);
        rt_cuda_free_dev(st, p_cnt, a_cnt); rt_cuda_free_dev(st, p_nu, a_nu);
        return rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_CUDA", "unique_consecutive scan failed");
    }
    st->cuda_launches++;
    int slot = rt_alloc_slot(st, DT_I64, n_unique_host, out_h, errbuf, errsz);
    if (slot < 0) {
        rt_cuda_free_dev(st, p_out, a_out); rt_cuda_free_dev(st, p_inv, a_inv);
        rt_cuda_free_dev(st, p_cnt, a_cnt); rt_cuda_free_dev(st, p_nu, a_nu);
        return rt_cuda_plan_err(errcode, NULL, 0, "ERR_OOM", "");
    }
    RtSlot *out = &st->slots[slot];
    if (n_unique_host > 0 &&
        rt_cuda_plan_copy_d2d(st, out->dev_ptr, p_out, (size_t)n_unique_host * 8) != CUDA_SUCCESS) {
        rt_cuda_free_dev(st, p_out, a_out); rt_cuda_free_dev(st, p_inv, a_inv);
        rt_cuda_free_dev(st, p_cnt, a_cnt); rt_cuda_free_dev(st, p_nu, a_nu);
        rt_free_slot_idx(st, slot); *out_h = 0;
        return rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_CUDA", "unique_consecutive final copy failed");
    }
    /* Sync before returning the scratch allocations to the pool: the pool is purely
     * stream-ordered, so a later reuse could race the pending async DtoD without this. */
    if (rt_cuda_sync(st) != CUDA_SUCCESS) {
        rt_cuda_free_dev(st, p_out, a_out); rt_cuda_free_dev(st, p_inv, a_inv);
        rt_cuda_free_dev(st, p_cnt, a_cnt); rt_cuda_free_dev(st, p_nu, a_nu);
        rt_free_slot_idx(st, slot); *out_h = 0;
        return rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_CUDA", "unique_consecutive sync failed");
    }
    rt_cuda_free_dev(st, p_out, a_out); rt_cuda_free_dev(st, p_inv, a_inv);
    rt_cuda_free_dev(st, p_cnt, a_cnt); rt_cuda_free_dev(st, p_nu, a_nu);
    return true;
}

#endif /* !RT_CUDA_PLAN_OPS_PTX_ONLY */

#endif /* ALIEN_ML_RT_CUDA_PLAN_OPS_H */
