#ifndef ALIEN_ML_RT_CUDA_PLAN_OPS_H
#define ALIEN_ML_RT_CUDA_PLAN_OPS_H

#include "rt_common.h"
#include "rt_fp8.h"
/* CR5-W3: fast TBE PTX body (appended to RT_CUDA_PLAN_RECSYS_PTX) and its per-session binding. */
#include "rt_cuda_tbe_fast.h"
#include "rt_cuda_hstu_fast.h" /* CR6-W2 */
#include "rt_cuda_topk_fast.h" /* CR7-W2 */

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
 * binary-searches its offsets on the device and stores 0 for uncovered rows. Float math uses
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

/* CR3-W1 begin */
/* -------------------------------------------------------------------------
 * alien_topk_f32_radix: deterministic per-row f32 TOPK (values [B, K] f32 + indices [B, K] i64).
 *
 * One 1024-thread CTA per row. Every score maps to a 32-bit key whose unsigned order is TOPK's
 * total order (NaN of any sign or payload highest, then +inf .. -inf, -0.0 == +0.0): the order of
 * the CPU stable descending ARGSORT. 8-bit MSB radix-select passes (warp-aggregated match.any
 * shared histograms, digit chosen by a warp-0 scan) narrow the K-th largest key. As soon as the
 * keys at or above the resolved prefix fit the 4096-entry shared buffer, one scan compacts them
 * as composites (key << 32 | ~index, unique per element, so slot order is irrelevant) and a
 * bitonic sort orders them by value descending, index ascending. Rows whose ties exceed the
 * buffer finish all four passes (exact K-th key T) and take every key > T plus the lowest-index
 * keys == T through block-wide ballot prefix ranks. Output values are the original score bits.
 * Host contract: 1 <= K <= N < 2^31, K <= 1024, S = pow2 >= max(K, 2), blockDim = 1024.
 * ------------------------------------------------------------------------- */
#define RT_TK_CAP "4096"
/* key(U) -> %r31 (clobbers %r30, %r32, %p5, %p6). */
#define RT_TK_KEY(U) \
    "  and.b32 %r30, " U ", 0x7FFFFFFF;\n" \
    "  setp.gt.u32 %p5, %r30, 0x7F800000;\n" \
    "  setp.eq.u32 %p6, %r30, 0;\n" \
    "  selp.b32 %r31, 0, " U ", %p6;\n" \
    "  shr.s32 %r32, %r31, 31;\n" \
    "  or.b32 %r32, %r32, 0x80000000;\n" \
    "  xor.b32 %r31, %r31, %r32;\n" \
    "  selp.b32 %r31, 0xFFFFFFFF, %r31, %p5;\n"
/* Histogram one loaded element: keys matching the radix prefix add to their digit's bin, one
 * shared atomic per distinct digit per warp (match.any leader). */
#define RT_TK_HIST(U, PV) \
    RT_TK_KEY(U) \
    "  xor.b32 %r33, %r31, %r10;\n" \
    "  and.b32 %r33, %r33, %r12;\n" \
    "  setp.eq.u32 %p7, %r33, 0;\n" \
    "  and.pred %p7, %p7, " PV ";\n" \
    "  shr.b32 %r34, %r31, %r9;\n" \
    "  and.b32 %r34, %r34, 255;\n" \
    "  selp.b32 %r34, %r34, 256, %p7;\n" \
    "  match.any.sync.b32 %r35, %r34, 0xFFFFFFFF;\n" \
    "  and.b32 %r36, %r35, %r8;\n" \
    "  setp.eq.u32 %p8, %r36, 0;\n" \
    "  and.pred %p8, %p8, %p7;\n" \
    "  popc.b32 %r37, %r35;\n" \
    "  shl.b32 %r36, %r34, 2;\n" \
    "  add.u32 %r36, %r36, %r13;\n" \
    "  @%p8 red.shared.add.u32 [%r36], %r37;\n"
/* Compaction of one element: keys >= prefix %r10 take a warp-aggregated slot of the buffer. */
#define RT_TK_COMP(U, PV, I) \
    RT_TK_KEY(U) \
    "  setp.ge.u32 %p7, %r31, %r10; and.pred %p7, %p7, " PV ";\n" \
    "  vote.sync.ballot.b32 %r40, %p7, 0xFFFFFFFF;\n" \
    "  popc.b32 %r41, %r40; and.b32 %r42, %r40, %r8; popc.b32 %r42, %r42;\n" \
    "  mov.u32 %r43, 0; setp.ne.u32 %p8, %r41, 0; setp.eq.u32 %p9, %r6, 0; and.pred %p8, %p8, %p9;\n" \
    "  @%p8 atom.shared.add.u32 %r43, [%r16+12], %r41;\n" \
    "  shfl.sync.idx.b32 %r43, %r43, 0, 31, 0xFFFFFFFF;\n" \
    "  add.u32 %r43, %r43, %r42; shl.b32 %r43, %r43, 3; add.u32 %r43, %r43, %r14;\n" \
    "  not.b32 %r44, " I "; mov.b64 %rd9, {%r44, %r31};\n" \
    "  @%p7 st.shared.u64 [%r43], %rd9;\n"
/* Predicated coalesced load of element I (register) into U under PV. */
#define RT_TK_LOAD(I, U, PV, RD) \
    "  setp.lt.u32 " PV ", " I ", %r0;\n" \
    "  mul.wide.u32 " RD ", " I ", 4;\n" \
    "  add.s64 " RD ", %rd3, " RD ";\n" \
    "  mov.b32 " U ", 0;\n" \
    "  @" PV " ld.global.nc.b32 " U ", [" RD "];\n"
/* Four strided elements t + j * ntid + tid per thread and iteration. */
#define RT_TK_LOAD4 \
    "  add.u32 %r20, %r17, %r3; add.u32 %r21, %r20, %r4; add.u32 %r22, %r21, %r4; add.u32 %r23, %r22, %r4;\n" \
    RT_TK_LOAD("%r20", "%r24", "%p1", "%rd4") RT_TK_LOAD("%r21", "%r25", "%p2", "%rd5") \
    RT_TK_LOAD("%r22", "%r26", "%p3", "%rd6") RT_TK_LOAD("%r23", "%r27", "%p4", "%rd7")
/* Warp-0 digit walk over one bin (count Q, bin b0 - J): the first crossing of rem wins. */
#define RT_TK_WALK(Q, J) \
    "  add.u32 %r57, %r54, " Q ";\n" \
    "  setp.ge.u32 %p12, %r57, %r11;\n" \
    "  setp.eq.u32 %p13, %r55, 0;\n" \
    "  and.pred %p12, %p12, %p13;\n" \
    "  @%p12 sub.u32 %r56, %r53, " J ";\n" \
    "  @%p12 mov.u32 %r60, " Q ";\n" \
    "  @%p12 mov.u32 %r55, 1;\n" \
    "  setp.eq.u32 %p13, %r55, 0;\n" \
    "  @%p13 mov.u32 %r54, %r57;\n"
/* Inclusive warp scan of REG via shfl.up. */
#define RT_TK_SCAN(REG, T) \
    "  shfl.sync.up.b32 " T "|%p9, " REG ", 1, 0, 0xFFFFFFFF;\n  @%p9 add.u32 " REG ", " REG ", " T ";\n" \
    "  shfl.sync.up.b32 " T "|%p9, " REG ", 2, 0, 0xFFFFFFFF;\n  @%p9 add.u32 " REG ", " REG ", " T ";\n" \
    "  shfl.sync.up.b32 " T "|%p9, " REG ", 4, 0, 0xFFFFFFFF;\n  @%p9 add.u32 " REG ", " REG ", " T ";\n" \
    "  shfl.sync.up.b32 " T "|%p9, " REG ", 8, 0, 0xFFFFFFFF;\n  @%p9 add.u32 " REG ", " REG ", " T ";\n" \
    "  shfl.sync.up.b32 " T "|%p9, " REG ", 16, 0, 0xFFFFFFFF;\n  @%p9 add.u32 " REG ", " REG ", " T ";\n"

#define RT_TK_PTX_HEAD \
    ".visible .entry alien_topk_f32_radix(\n" \
    "  .param .u64 p_x, .param .u64 p_vals, .param .u64 p_idx,\n" \
    "  .param .u32 p_N, .param .u32 p_K, .param .u32 p_S\n" \
    ") .reqntid 1024, 1, 1 {\n" \
    "  .reg .pred %p<16>; .reg .b32 %r<64>; .reg .b64 %rd<20>;\n" \
    "  .shared .align 16 .b64 tk_cand[" RT_TK_CAP "];\n" \
    "  .shared .align 16 .b32 tk_hist[256];\n" \
    "  .shared .align 16 .b32 tk_wsum[64];\n" \
    "  .shared .align 16 .b32 tk_state[4];\n" \
    "  ld.param.u64 %rd0, [p_x]; ld.param.u64 %rd1, [p_vals]; ld.param.u64 %rd2, [p_idx];\n" \
    "  ld.param.u32 %r0, [p_N]; ld.param.u32 %r1, [p_K]; ld.param.u32 %r2, [p_S];\n" \
    "  mov.u32 %r3, %tid.x; mov.u32 %r4, %ntid.x; mov.u32 %r5, %ctaid.x;\n" \
    "  and.b32 %r6, %r3, 31; shr.u32 %r7, %r3, 5; mov.u32 %r8, %lanemask_lt;\n" \
    "  mov.u32 %r13, tk_hist; mov.u32 %r14, tk_cand; mov.u32 %r15, tk_wsum; mov.u32 %r16, tk_state;\n" \
    "  mul.wide.u32 %rd3, %r5, %r0; shl.b64 %rd3, %rd3, 2; add.s64 %rd3, %rd0, %rd3;\n" \
    "  shl.b32 %r18, %r4, 2;\n" \
    /* Zero the S ordered-path sort slots (entries K..S-1 stay 0, below every real composite); */ \
    /* state = {prefix 0, rem K, compaction total 0, compaction cursor 0}. */ \
    "  setp.lt.u32 %p0, %r3, %r2;\n" \
    "  shl.b32 %r30, %r3, 3; add.u32 %r30, %r30, %r14; mov.b64 %rd8, 0;\n" \
    "  @%p0 st.shared.u64 [%r30], %rd8;\n" \
    "  setp.eq.u32 %p0, %r3, 0; mov.u32 %r31, 0;\n" \
    "  @%p0 st.shared.v4.u32 [%r16], {%r31, %r1, %r31, %r31};\n" \
    "  mov.u32 %r9, 24;\n"

/* Radix pass: zero bins, histogram (4 loads in flight per thread), warp 0 picks the digit and
 * flags compaction when the keys at or above the new prefix fit the buffer. */
#define RT_TK_PTX_PASS \
    "TK_PASS:\n" \
    "  setp.lt.u32 %p0, %r3, 256;\n" \
    "  shl.b32 %r30, %r3, 2; add.u32 %r30, %r30, %r13;\n" \
    "  mov.u32 %r31, 0; @%p0 st.shared.u32 [%r30], %r31;\n" \
    "  bar.sync 0;\n" \
    "  ld.shared.u32 %r10, [%r16];\n" \
    "  add.u32 %r30, %r9, 8; mov.b32 %r12, 0xFFFFFFFF; shl.b32 %r12, %r12, %r30;\n" \
    "  mov.u32 %r17, 0;\n" \
    "TK_H_LOOP:\n" \
    "  setp.ge.u32 %p0, %r17, %r0; @%p0 bra TK_H_DONE;\n" \
    RT_TK_LOAD4 \
    RT_TK_HIST("%r24", "%p1") RT_TK_HIST("%r25", "%p2") RT_TK_HIST("%r26", "%p3") RT_TK_HIST("%r27", "%p4") \
    "  add.u32 %r17, %r17, %r18; bra TK_H_LOOP;\n" \
    "TK_H_DONE:\n" \
    "  bar.sync 0;\n" \
    "  setp.ne.u32 %p0, %r7, 0; @%p0 bra TK_SEL_DONE;\n" \
    "  ld.shared.u32 %r11, [%r16+4];\n" \
    "  shl.b32 %r40, %r6, 5; sub.u32 %r40, 992, %r40; add.u32 %r40, %r40, %r13;\n" \
    "  ld.shared.v4.u32 {%r41, %r42, %r43, %r44}, [%r40];\n" \
    "  ld.shared.v4.u32 {%r45, %r46, %r47, %r48}, [%r40+16];\n" \
    "  add.u32 %r49, %r41, %r42; add.u32 %r49, %r49, %r43; add.u32 %r49, %r49, %r44;\n" \
    "  add.u32 %r49, %r49, %r45; add.u32 %r49, %r49, %r46; add.u32 %r49, %r49, %r47; add.u32 %r49, %r49, %r48;\n" \
    "  mov.u32 %r50, %r49;\n" \
    RT_TK_SCAN("%r50", "%r51") \
    "  sub.u32 %r52, %r50, %r49;\n" \
    "  setp.lt.u32 %p10, %r52, %r11; setp.le.u32 %p11, %r11, %r50; and.pred %p10, %p10, %p11;\n" \
    "  shl.b32 %r53, %r6, 3; sub.u32 %r53, 255, %r53;\n" \
    "  mov.u32 %r54, %r52; mov.u32 %r55, 0; mov.u32 %r56, 0; mov.u32 %r60, 0;\n" \
    RT_TK_WALK("%r48", "0") RT_TK_WALK("%r47", "1") RT_TK_WALK("%r46", "2") RT_TK_WALK("%r45", "3") \
    RT_TK_WALK("%r44", "4") RT_TK_WALK("%r43", "5") RT_TK_WALK("%r42", "6") RT_TK_WALK("%r41", "7") \
    "  shl.b32 %r58, %r56, %r9; or.b32 %r58, %r58, %r10; sub.u32 %r59, %r11, %r54;\n" \
    /* keys >= new prefix: (K - rem') definite + bin count. */ \
    "  sub.u32 %r61, %r1, %r59; add.u32 %r61, %r61, %r60;\n" \
    "  setp.gt.u32 %p11, %r61, " RT_TK_CAP "; selp.u32 %r61, 0, %r61, %p11;\n" \
    "  @%p10 st.shared.u32 [%r16], %r58;\n" \
    "  @%p10 st.shared.u32 [%r16+4], %r59;\n" \
    "  @%p10 st.shared.u32 [%r16+8], %r61;\n" \
    "TK_SEL_DONE:\n" \
    "  bar.sync 0;\n" \
    "  ld.shared.u32 %r11, [%r16+8]; setp.ne.u32 %p0, %r11, 0; @%p0 bra TK_COMPACT;\n" \
    "  setp.eq.u32 %p0, %r9, 0; @%p0 bra TK_PASS_END;\n" \
    "  sub.u32 %r9, %r9, 8; bra TK_PASS;\n"

/* Compaction: every key >= prefix (exactly %r11 of them, <= CAP) lands in the buffer; the unused
 * tail up to the pow2 sort size is zeroed. */
#define RT_TK_PTX_COMPACT \
    "TK_COMPACT:\n" \
    "  ld.shared.u32 %r10, [%r16]; mov.u32 %r17, 0;\n" \
    "TK_C_LOOP:\n" \
    "  setp.ge.u32 %p0, %r17, %r0; @%p0 bra TK_C_DONE;\n" \
    RT_TK_LOAD4 \
    RT_TK_COMP("%r24", "%p1", "%r20") RT_TK_COMP("%r25", "%p2", "%r21") \
    RT_TK_COMP("%r26", "%p3", "%r22") RT_TK_COMP("%r27", "%p4", "%r23") \
    "  add.u32 %r17, %r17, %r18; bra TK_C_LOOP;\n" \
    "TK_C_DONE:\n" \
    "  max.u32 %r19, %r11, 2; sub.u32 %r19, %r19, 1; clz.b32 %r19, %r19; sub.u32 %r19, 32, %r19;\n" \
    "  mov.u32 %r30, 1; shl.b32 %r19, %r30, %r19;\n" \
    "  add.u32 %r20, %r11, %r3;\n" \
    "TK_C_PAD:\n" \
    "  setp.ge.u32 %p0, %r20, %r19; @%p0 bra TK_C_PADDED;\n" \
    "  shl.b32 %r30, %r20, 3; add.u32 %r30, %r30, %r14; st.shared.u64 [%r30], %rd8;\n" \
    "  add.u32 %r20, %r20, %r4; bra TK_C_PAD;\n" \
    "TK_C_PADDED:\n" \
    "  bar.sync 0;\n" \
    "  bra TK_SORT;\n"

/* Ordered selection after four passes: positions come from block-wide ballot prefix counts
 * packed (gt << 16 | eq) into double-buffered per-warp totals, so every thread tracks the same
 * running counts and the early exit (all > T and enough == T found) is block-uniform. */
#define RT_TK_PTX_SELECT \
    "TK_PASS_END:\n" \
    "  ld.shared.u32 %r10, [%r16]; ld.shared.u32 %r11, [%r16+4];\n" \
    "  sub.u32 %r60, %r1, %r11; mov.u32 %r61, 0; mov.u32 %r62, 0; mov.u32 %r63, 0; mov.u32 %r17, 0;\n" \
    "TK_S_LOOP:\n" \
    "  setp.ge.u32 %p0, %r17, %r0; @%p0 bra TK_S_DONE;\n" \
    "  setp.eq.u32 %p1, %r61, %r60; setp.ge.u32 %p2, %r62, %r11; and.pred %p1, %p1, %p2; @%p1 bra TK_S_DONE;\n" \
    "  add.u32 %r20, %r17, %r3;\n" \
    RT_TK_LOAD("%r20", "%r24", "%p3", "%rd4") \
    RT_TK_KEY("%r24") \
    "  setp.gt.u32 %p4, %r31, %r10; and.pred %p4, %p4, %p3;\n" \
    "  setp.eq.u32 %p5, %r31, %r10; and.pred %p5, %p5, %p3;\n" \
    "  vote.sync.ballot.b32 %r40, %p4, 0xFFFFFFFF; vote.sync.ballot.b32 %r41, %p5, 0xFFFFFFFF;\n" \
    "  and.b32 %r42, %r40, %r8; popc.b32 %r42, %r42; and.b32 %r43, %r41, %r8; popc.b32 %r43, %r43;\n" \
    "  popc.b32 %r44, %r40; popc.b32 %r45, %r41; shl.b32 %r44, %r44, 16; or.b32 %r44, %r44, %r45;\n" \
    "  shl.b32 %r46, %r7, 2; add.u32 %r46, %r46, %r15; add.u32 %r46, %r46, %r63;\n" \
    "  setp.eq.u32 %p6, %r6, 0; @%p6 st.shared.u32 [%r46], %r44;\n" \
    "  bar.sync 0;\n" \
    "  shl.b32 %r47, %r6, 2; add.u32 %r47, %r47, %r15; add.u32 %r47, %r47, %r63;\n" \
    "  ld.shared.u32 %r48, [%r47]; mov.u32 %r49, %r48;\n" \
    RT_TK_SCAN("%r49", "%r51") \
    "  sub.u32 %r50, %r49, %r48;\n" \
    "  shfl.sync.idx.b32 %r51, %r49, 31, 31, 0xFFFFFFFF;\n" \
    "  shfl.sync.idx.b32 %r52, %r50, %r7, 31, 0xFFFFFFFF;\n" \
    "  shr.u32 %r53, %r52, 16; and.b32 %r54, %r52, 0xFFFF;\n" \
    "  not.b32 %r55, %r20; mov.b64 %rd9, {%r55, %r31};\n" \
    "  add.u32 %r56, %r61, %r53; add.u32 %r56, %r56, %r42; shl.b32 %r56, %r56, 3; add.u32 %r56, %r56, %r14;\n" \
    "  @%p4 st.shared.u64 [%r56], %rd9;\n" \
    "  add.u32 %r57, %r62, %r54; add.u32 %r57, %r57, %r43;\n" \
    "  setp.lt.u32 %p7, %r57, %r11; and.pred %p7, %p7, %p5;\n" \
    "  add.u32 %r57, %r57, %r60; shl.b32 %r57, %r57, 3; add.u32 %r57, %r57, %r14;\n" \
    "  @%p7 st.shared.u64 [%r57], %rd9;\n" \
    "  shr.u32 %r58, %r51, 16; add.u32 %r61, %r61, %r58; and.b32 %r58, %r51, 0xFFFF; add.u32 %r62, %r62, %r58;\n" \
    "  xor.b32 %r63, %r63, 128;\n" \
    "  add.u32 %r17, %r17, %r4; bra TK_S_LOOP;\n" \
    "TK_S_DONE:\n" \
    "  mov.u32 %r19, %r2;\n" \
    "  bar.sync 0;\n"

/* Descending bitonic sort of the %r19 (pow2) composites, then the K winners are written out. */
#define RT_TK_PTX_SORT \
    "TK_SORT:\n" \
    "  mov.u32 %r20, 2;\n" \
    "TK_BK:\n" \
    "  setp.gt.u32 %p0, %r20, %r19; @%p0 bra TK_B_DONE;\n" \
    "  shr.u32 %r21, %r20, 1;\n" \
    "TK_BJ:\n" \
    "  setp.eq.u32 %p0, %r21, 0; @%p0 bra TK_BJ_DONE;\n" \
    "  mov.u32 %r26, %r3;\n" \
    "TK_BI:\n" \
    "  setp.ge.u32 %p0, %r26, %r19; @%p0 bra TK_BI_DONE;\n" \
    "  xor.b32 %r22, %r26, %r21; setp.gt.u32 %p1, %r22, %r26;\n" \
    "  shl.b32 %r23, %r26, 3; add.u32 %r23, %r23, %r14; shl.b32 %r24, %r22, 3; add.u32 %r24, %r24, %r14;\n" \
    "  mov.b64 %rd10, 0; mov.b64 %rd11, 0;\n" \
    "  @%p1 ld.shared.u64 %rd10, [%r23];\n" \
    "  @%p1 ld.shared.u64 %rd11, [%r24];\n" \
    "  and.b32 %r25, %r26, %r20; setp.eq.u32 %p3, %r25, 0; setp.ne.u32 %p6, %r25, 0;\n" \
    "  setp.lt.u64 %p4, %rd10, %rd11; setp.gt.u64 %p5, %rd10, %rd11;\n" \
    "  and.pred %p4, %p4, %p3; and.pred %p5, %p5, %p6; or.pred %p4, %p4, %p5; and.pred %p4, %p4, %p1;\n" \
    "  @%p4 st.shared.u64 [%r23], %rd11;\n" \
    "  @%p4 st.shared.u64 [%r24], %rd10;\n" \
    "  add.u32 %r26, %r26, %r4; bra TK_BI;\n" \
    "TK_BI_DONE:\n" \
    "  bar.sync 0;\n" \
    "  shr.u32 %r21, %r21, 1; bra TK_BJ;\n" \
    "TK_BJ_DONE:\n" \
    "  shl.b32 %r20, %r20, 1; bra TK_BK;\n" \
    "TK_B_DONE:\n" \
    "  setp.ge.u32 %p0, %r3, %r1; @%p0 bra TK_END;\n" \
    "  shl.b32 %r23, %r3, 3; add.u32 %r23, %r23, %r14; ld.shared.u64 %rd10, [%r23];\n" \
    "  cvt.u32.u64 %r24, %rd10; not.b32 %r24, %r24;\n" \
    "  mul.wide.u32 %rd12, %r24, 4; add.s64 %rd12, %rd3, %rd12; ld.global.nc.b32 %r25, [%rd12];\n" \
    "  mul.wide.u32 %rd13, %r5, %r1; cvt.u64.u32 %rd14, %r3; add.s64 %rd13, %rd13, %rd14;\n" \
    "  shl.b64 %rd15, %rd13, 2; add.s64 %rd15, %rd1, %rd15; st.global.b32 [%rd15], %r25;\n" \
    "  shl.b64 %rd16, %rd13, 3; add.s64 %rd16, %rd2, %rd16; cvt.u64.u32 %rd17, %r24; st.global.u64 [%rd16], %rd17;\n" \
    "TK_END: ret;\n" \
    "}\n" \
    "\n"

#define RT_CUDA_TOPK_F32_PTX_SRC \
    RT_TK_PTX_HEAD RT_TK_PTX_PASS RT_TK_PTX_COMPACT RT_TK_PTX_SELECT RT_TK_PTX_SORT
/* CR3-W1 end */

/* CR3-W1 begin */
/* alien_plan_batch_copy: up to 128 device-to-device copies in one launch (PLAN_RUN replay staging).
 * Grid = (entries, gy), block = 256; entry x = {dst, src, nbytes} in the by-value parameter table,
 * read through a register-addressed ld.param. CTAs (x, 0..gy-1) stride 16-byte vectors over the
 * entry, then single bytes over the tail. Host contract: dst and src 16-byte aligned, no overlap. */
#define RT_CUDA_BCOPY_PTX_SRC \
    ".visible .entry alien_plan_batch_copy(\n" \
    "  .param .align 8 .b8 p_tab[3072], .param .u32 p_n\n" \
    ") {\n" \
    "  .reg .pred %p<4>; .reg .b32 %r<12>; .reg .b64 %rd<20>; .reg .b16 %h<2>;\n" \
    "  ld.param.u32 %r0, [p_n]; mov.u32 %r1, %ctaid.x;\n" \
    "  setp.ge.u32 %p0, %r1, %r0; @%p0 bra BC_END;\n" \
    "  mov.u64 %rd0, p_tab; mul.wide.u32 %rd1, %r1, 24; add.u64 %rd0, %rd0, %rd1;\n" \
    "  ld.param.u64 %rd2, [%rd0]; ld.param.u64 %rd3, [%rd0+8]; ld.param.u64 %rd4, [%rd0+16];\n" \
    "  mov.u32 %r2, %ctaid.y; mov.u32 %r3, %ntid.x; mov.u32 %r4, %tid.x; mov.u32 %r5, %nctaid.y;\n" \
    "  mul.wide.u32 %rd5, %r2, %r3; cvt.u64.u32 %rd6, %r4; add.u64 %rd5, %rd5, %rd6;\n" \
    "  mul.wide.u32 %rd7, %r5, %r3; shr.u64 %rd8, %rd4, 4; mov.u64 %rd9, %rd5;\n" \
    "BC_V:\n" \
    "  setp.ge.u64 %p1, %rd9, %rd8; @%p1 bra BC_T;\n" \
    "  shl.b64 %rd10, %rd9, 4; add.u64 %rd11, %rd3, %rd10; add.u64 %rd12, %rd2, %rd10;\n" \
    "  ld.global.nc.v4.u32 {%r6, %r7, %r8, %r9}, [%rd11];\n" \
    "  st.global.v4.u32 [%rd12], {%r6, %r7, %r8, %r9};\n" \
    "  add.u64 %rd9, %rd9, %rd7; bra BC_V;\n" \
    "BC_T:\n" \
    "  shl.b64 %rd13, %rd8, 4; add.u64 %rd14, %rd13, %rd5;\n" \
    "BC_TL:\n" \
    "  setp.ge.u64 %p2, %rd14, %rd4; @%p2 bra BC_END;\n" \
    "  add.u64 %rd15, %rd3, %rd14; ld.global.nc.u8 %h0, [%rd15];\n" \
    "  add.u64 %rd16, %rd2, %rd14; st.global.u8 [%rd16], %h0;\n" \
    "  add.u64 %rd14, %rd14, %rd7; bra BC_TL;\n" \
    "BC_END: ret;\n" \
    "}\n" \
    "\n"
/* CR3-W1 end */

/* CR2-W3 begin */
/* -------------------------------------------------------------------------
 * Built-in PTX 7.0 GPU Plan RecSys Kernels (sm_80 / sm_86 / sm_90, 0 register spills)
 *
 * Fifteen kernels that move the remaining RecSys plan ops onto the device so a whole
 * DLRM or jagged HSTU PLAN_RUN graph is stream-ordered and CUDA-Graph-capturable:
 * TBE forward (f32 / bf16 / f16 weights), the 4-kernel sparse TBE backward + RowWiseAdagrad
 * (hash dedup, slot assignment, atomic row-gradient accumulation, per-row update), fused
 * INT8 / INT4 TBE dequant forward, DLRM dot-interaction forward / backward, the GEMM_EPI
 * epilogue applied to the cuBLAS product, device-side binary-search PADDED_TO_JAGGED, and
 * jagged Flash-HSTU forward plus the two-pass (dQ / dK dV) backward. No kernel reads offsets
 * or indices on the host: malformed offsets, segments and out-of-range indices contribute
 * nothing instead of failing with ERR_RANGE as the host-validating CPU ops do.
 * ------------------------------------------------------------------------- */

static const char RT_CUDA_PLAN_RECSYS_PTX[] =
    ".version 7.0\n"
    ".target sm_80\n"
    ".address_size 64\n"
    "\n"
    /* 1. alien_pr_tbe_fwd: out[(b*T+t)*D + d] = sum_k w[ro[t] + idx[k], d] (* psw[k]), MEAN scales by 1/(s1-s0). */
    /*    Weights f32 / bf16 / f16 (p_wdt 0/1/2); indices, bag and row offsets i32 or i64. Grid = (ceil(B*T/by), ceil(D/bx)), */
    /*    block = (bx, by). An out-of-range bag, table segment or index contributes nothing (no host validation pass). */
    ".visible .entry alien_pr_tbe_fwd(\n"
    "  .param .u64 p_w, .param .u64 p_ro, .param .u64 p_idx, .param .u64 p_bo, .param .u64 p_psw, .param .u64 p_out,\n"
    "  .param .s64 p_B, .param .s64 p_T, .param .s64 p_D, .param .s64 p_L, .param .s64 p_R,\n"
    "  .param .s32 p_mode, .param .s32 p_wdt, .param .s32 p_idx64, .param .s32 p_ro64, .param .s32 p_bo64\n"
    ") {\n"
    "  .reg .pred %p<12>; .reg .b32 %r<24>; .reg .b64 %rd<40>; .reg .f32 %f<8>; .reg .b16 %h<2>;\n"
    "  ld.param.u64 %rd0, [p_w]; ld.param.u64 %rd1, [p_ro]; ld.param.u64 %rd2, [p_idx]; ld.param.u64 %rd3, [p_bo];\n"
    "  ld.param.u64 %rd4, [p_psw]; ld.param.u64 %rd5, [p_out];\n"
    "  ld.param.s64 %rd6, [p_B]; ld.param.s64 %rd7, [p_T]; ld.param.s64 %rd8, [p_D]; ld.param.s64 %rd9, [p_L]; ld.param.s64 %rd10, [p_R];\n"
    "  ld.param.s32 %r0, [p_mode]; ld.param.s32 %r1, [p_wdt]; ld.param.s32 %r2, [p_idx64]; ld.param.s32 %r3, [p_ro64]; ld.param.s32 %r4, [p_bo64];\n"
    "  setp.ne.s32 %p1, %r2, 0; setp.ne.s32 %p2, %r3, 0; setp.ne.s32 %p3, %r4, 0;\n"
    "  setp.ne.u64 %p4, %rd4, 0;\n"
    "  mov.u32 %r5, %ctaid.x; mov.u32 %r6, %ntid.y; mov.u32 %r7, %tid.y;\n"
    "  mul.wide.u32 %rd11, %r5, %r6; cvt.u64.u32 %rd12, %r7; add.s64 %rd11, %rd11, %rd12;\n"
    "  mov.u32 %r5, %ctaid.y; mov.u32 %r6, %ntid.x; mov.u32 %r7, %tid.x;\n"
    "  mul.wide.u32 %rd12, %r5, %r6; cvt.u64.u32 %rd13, %r7; add.s64 %rd12, %rd12, %rd13;\n"
    "  mul.lo.s64 %rd13, %rd6, %rd7;\n"
    "  setp.ge.s64 %p0, %rd11, %rd13; setp.ge.s64 %p5, %rd12, %rd8; or.pred %p0, %p0, %p5; @%p0 bra TF_END;\n"
    "  mov.f32 %f0, 0f00000000;\n"
    "  div.s64 %rd20, %rd11, %rd7;\n"
    "  mul.lo.s64 %rd21, %rd20, %rd7; sub.s64 %rd21, %rd11, %rd21;\n"
    "  mad.lo.s64 %rd22, %rd21, %rd6, %rd20;\n"
    "  @%p3 shl.b64 %rd30, %rd22, 3;\n"
    "  @!%p3 shl.b64 %rd30, %rd22, 2;\n"
    "  add.s64 %rd30, %rd3, %rd30;\n"
    "  @%p3 ld.global.s64 %rd23, [%rd30];\n"
    "  @!%p3 ld.global.s32 %r20, [%rd30];\n"
    "  @!%p3 cvt.s64.s32 %rd23, %r20;\n"
    "  add.s64 %rd31, %rd22, 1;\n"
    "  @%p3 shl.b64 %rd30, %rd31, 3;\n"
    "  @!%p3 shl.b64 %rd30, %rd31, 2;\n"
    "  add.s64 %rd30, %rd3, %rd30;\n"
    "  @%p3 ld.global.s64 %rd24, [%rd30];\n"
    "  @!%p3 ld.global.s32 %r20, [%rd30];\n"
    "  @!%p3 cvt.s64.s32 %rd24, %r20;\n"
    "  @%p2 shl.b64 %rd30, %rd21, 3;\n"
    "  @!%p2 shl.b64 %rd30, %rd21, 2;\n"
    "  add.s64 %rd30, %rd1, %rd30;\n"
    "  @%p2 ld.global.s64 %rd25, [%rd30];\n"
    "  @!%p2 ld.global.s32 %r20, [%rd30];\n"
    "  @!%p2 cvt.s64.s32 %rd25, %r20;\n"
    "  add.s64 %rd31, %rd21, 1;\n"
    "  @%p2 shl.b64 %rd30, %rd31, 3;\n"
    "  @!%p2 shl.b64 %rd30, %rd31, 2;\n"
    "  add.s64 %rd30, %rd1, %rd30;\n"
    "  @%p2 ld.global.s64 %rd26, [%rd30];\n"
    "  @!%p2 ld.global.s32 %r20, [%rd30];\n"
    "  @!%p2 cvt.s64.s32 %rd26, %r20;\n"
    "  setp.lt.s64 %p8, %rd23, 0; setp.gt.s64 %p9, %rd24, %rd9; or.pred %p8, %p8, %p9;\n"
    "  setp.lt.s64 %p9, %rd24, %rd23; or.pred %p8, %p8, %p9;\n"
    "  setp.lt.s64 %p9, %rd25, 0; or.pred %p8, %p8, %p9;\n"
    "  setp.gt.s64 %p9, %rd26, %rd10; or.pred %p8, %p8, %p9;\n"
    "  setp.lt.s64 %p9, %rd26, %rd25; or.pred %p8, %p8, %p9;\n"
    "  @%p8 bra TF_STORE;\n"
    "  sub.s64 %rd27, %rd26, %rd25;\n"
    "  mov.s64 %rd28, %rd23;\n"
    "TF_LOOP:\n"
    "  setp.ge.s64 %p5, %rd28, %rd24; @%p5 bra TF_MEAN;\n"
    "  @%p1 shl.b64 %rd30, %rd28, 3;\n"
    "  @!%p1 shl.b64 %rd30, %rd28, 2;\n"
    "  add.s64 %rd30, %rd2, %rd30;\n"
    "  @%p1 ld.global.s64 %rd29, [%rd30];\n"
    "  @!%p1 ld.global.s32 %r20, [%rd30];\n"
    "  @!%p1 cvt.s64.s32 %rd29, %r20;\n"
    "  setp.lt.s64 %p5, %rd29, 0; setp.ge.s64 %p6, %rd29, %rd27; or.pred %p5, %p5, %p6; @%p5 bra TF_NEXT;\n"
    "  add.s64 %rd29, %rd29, %rd25; mad.lo.s64 %rd29, %rd29, %rd8, %rd12;\n"
    "  setp.eq.s32 %p5, %r1, 0; @!%p5 bra TF_W16;\n"
    "  shl.b64 %rd30, %rd29, 2; add.s64 %rd30, %rd0, %rd30; ld.global.f32 %f1, [%rd30]; bra TF_WOK;\n"
    "TF_W16:\n"
    "  shl.b64 %rd30, %rd29, 1; add.s64 %rd30, %rd0, %rd30; ld.global.b16 %h0, [%rd30];\n"
    "  setp.eq.s32 %p6, %r1, 1; @!%p6 bra TF_F16;\n"
    "  cvt.u32.u16 %r21, %h0; shl.b32 %r21, %r21, 16; mov.b32 %f1, %r21; bra TF_WOK;\n"
    "TF_F16:\n"
    "  cvt.f32.f16 %f1, %h0;\n"
    "TF_WOK:\n"
    "  @!%p4 bra TF_ADD;\n"
    "  shl.b64 %rd30, %rd28, 2; add.s64 %rd30, %rd4, %rd30; ld.global.f32 %f2, [%rd30]; mul.rn.f32 %f1, %f1, %f2;\n"
    "TF_ADD:\n"
    "  add.rn.f32 %f0, %f0, %f1;\n"
    "TF_NEXT:\n"
    "  add.s64 %rd28, %rd28, 1; bra TF_LOOP;\n"
    "TF_MEAN:\n"
    "  setp.ne.s32 %p5, %r0, 1; @%p5 bra TF_STORE;\n"
    "  sub.s64 %rd30, %rd24, %rd23; setp.le.s64 %p5, %rd30, 1; @%p5 bra TF_STORE;\n"
    "  cvt.rn.f32.s64 %f2, %rd30; div.rn.f32 %f2, 0f3F800000, %f2; mul.rn.f32 %f0, %f0, %f2;\n"
    "TF_STORE:\n"
    "  mad.lo.s64 %rd30, %rd11, %rd8, %rd12; shl.b64 %rd30, %rd30, 2; add.s64 %rd30, %rd5, %rd30;\n"
    "  st.global.f32 [%rd30], %f0;\n"
    "TF_END: ret;\n"
    "}\n"
    "\n"
    /* 2. alien_pr_tbe_insert: thread per bag tb = t*B + b inserts every valid global row ro[t] + idx[k] into the */
    /*    open-addressing i64 hash keys[mask+1] (empty = -1) with a bounded linear-probe CAS loop. */
    ".visible .entry alien_pr_tbe_insert(\n"
    "  .param .u64 p_ro, .param .u64 p_idx, .param .u64 p_bo, .param .u64 p_keys,\n"
    "  .param .s64 p_B, .param .s64 p_T, .param .s64 p_L, .param .s64 p_R, .param .s64 p_mask,\n"
    "  .param .s32 p_idx64, .param .s32 p_ro64, .param .s32 p_bo64\n"
    ") {\n"
    "  .reg .pred %p<12>; .reg .b32 %r<24>; .reg .b64 %rd<40>;\n"
    "  ld.param.u64 %rd1, [p_ro]; ld.param.u64 %rd2, [p_idx]; ld.param.u64 %rd3, [p_bo]; ld.param.u64 %rd4, [p_keys];\n"
    "  ld.param.s64 %rd6, [p_B]; ld.param.s64 %rd7, [p_T]; ld.param.s64 %rd9, [p_L]; ld.param.s64 %rd10, [p_R]; ld.param.s64 %rd5, [p_mask];\n"
    "  ld.param.s32 %r2, [p_idx64]; ld.param.s32 %r3, [p_ro64]; ld.param.s32 %r4, [p_bo64];\n"
    "  setp.ne.s32 %p1, %r2, 0; setp.ne.s32 %p2, %r3, 0; setp.ne.s32 %p3, %r4, 0;\n"
    "  mov.u32 %r5, %ctaid.x; mov.u32 %r6, %ntid.x; mov.u32 %r7, %tid.x;\n"
    "  mul.wide.u32 %rd12, %r5, %r6; cvt.u64.u32 %rd13, %r7; add.s64 %rd12, %rd12, %rd13;\n"
    "  mul.lo.s64 %rd13, %rd6, %rd7; setp.ge.s64 %p0, %rd12, %rd13; @%p0 bra TI_END;\n"
    "  div.s64 %rd21, %rd12, %rd6; mov.s64 %rd22, %rd12;\n"
    "  @%p3 shl.b64 %rd30, %rd22, 3;\n"
    "  @!%p3 shl.b64 %rd30, %rd22, 2;\n"
    "  add.s64 %rd30, %rd3, %rd30;\n"
    "  @%p3 ld.global.s64 %rd23, [%rd30];\n"
    "  @!%p3 ld.global.s32 %r20, [%rd30];\n"
    "  @!%p3 cvt.s64.s32 %rd23, %r20;\n"
    "  add.s64 %rd31, %rd22, 1;\n"
    "  @%p3 shl.b64 %rd30, %rd31, 3;\n"
    "  @!%p3 shl.b64 %rd30, %rd31, 2;\n"
    "  add.s64 %rd30, %rd3, %rd30;\n"
    "  @%p3 ld.global.s64 %rd24, [%rd30];\n"
    "  @!%p3 ld.global.s32 %r20, [%rd30];\n"
    "  @!%p3 cvt.s64.s32 %rd24, %r20;\n"
    "  @%p2 shl.b64 %rd30, %rd21, 3;\n"
    "  @!%p2 shl.b64 %rd30, %rd21, 2;\n"
    "  add.s64 %rd30, %rd1, %rd30;\n"
    "  @%p2 ld.global.s64 %rd25, [%rd30];\n"
    "  @!%p2 ld.global.s32 %r20, [%rd30];\n"
    "  @!%p2 cvt.s64.s32 %rd25, %r20;\n"
    "  add.s64 %rd31, %rd21, 1;\n"
    "  @%p2 shl.b64 %rd30, %rd31, 3;\n"
    "  @!%p2 shl.b64 %rd30, %rd31, 2;\n"
    "  add.s64 %rd30, %rd1, %rd30;\n"
    "  @%p2 ld.global.s64 %rd26, [%rd30];\n"
    "  @!%p2 ld.global.s32 %r20, [%rd30];\n"
    "  @!%p2 cvt.s64.s32 %rd26, %r20;\n"
    "  setp.lt.s64 %p8, %rd23, 0; setp.gt.s64 %p9, %rd24, %rd9; or.pred %p8, %p8, %p9;\n"
    "  setp.lt.s64 %p9, %rd24, %rd23; or.pred %p8, %p8, %p9;\n"
    "  setp.lt.s64 %p9, %rd25, 0; or.pred %p8, %p8, %p9;\n"
    "  setp.gt.s64 %p9, %rd26, %rd10; or.pred %p8, %p8, %p9;\n"
    "  setp.lt.s64 %p9, %rd26, %rd25; or.pred %p8, %p8, %p9;\n"
    "  @%p8 bra TI_END;\n"
    "  sub.s64 %rd27, %rd26, %rd25; mov.s64 %rd28, %rd23;\n"
    "TI_LOOP:\n"
    "  setp.ge.s64 %p5, %rd28, %rd24; @%p5 bra TI_END;\n"
    "  @%p1 shl.b64 %rd30, %rd28, 3;\n"
    "  @!%p1 shl.b64 %rd30, %rd28, 2;\n"
    "  add.s64 %rd30, %rd2, %rd30;\n"
    "  @%p1 ld.global.s64 %rd29, [%rd30];\n"
    "  @!%p1 ld.global.s32 %r20, [%rd30];\n"
    "  @!%p1 cvt.s64.s32 %rd29, %r20;\n"
    "  setp.lt.s64 %p5, %rd29, 0; setp.ge.s64 %p6, %rd29, %rd27; or.pred %p5, %p5, %p6; @%p5 bra TI_NEXT;\n"
    "  add.s64 %rd29, %rd29, %rd25; mov.b64 %rd32, %rd29;\n"
    "  shr.b64 %rd33, %rd32, 33; xor.b64 %rd32, %rd32, %rd33;\n"
    "  mul.lo.s64 %rd32, %rd32, 0xff51afd7ed558ccd;\n"
    "  shr.b64 %rd33, %rd32, 33; xor.b64 %rd32, %rd32, %rd33;\n"
    "  mul.lo.s64 %rd32, %rd32, 0xc4ceb9fe1a85ec53;\n"
    "  shr.b64 %rd33, %rd32, 33; xor.b64 %rd32, %rd32, %rd33;\n"
    "  and.b64 %rd32, %rd32, %rd5; mov.s64 %rd34, 0;\n"
    "TI_PROBE:\n"
    "  setp.gt.s64 %p5, %rd34, %rd5; @%p5 bra TI_NEXT;\n"
    "  shl.b64 %rd30, %rd32, 3; add.s64 %rd30, %rd4, %rd30;\n"
    "  atom.global.cas.b64 %rd35, [%rd30], -1, %rd29;\n"
    "  setp.eq.s64 %p6, %rd35, -1; setp.eq.s64 %p7, %rd35, %rd29; or.pred %p6, %p6, %p7; @%p6 bra TI_NEXT;\n"
    "  add.s64 %rd32, %rd32, 1; and.b64 %rd32, %rd32, %rd5; add.s64 %rd34, %rd34, 1; bra TI_PROBE;\n"
    "TI_NEXT:\n"
    "  add.s64 %rd28, %rd28, 1; bra TI_LOOP;\n"
    "TI_END: ret;\n"
    "}\n"
    "\n"
    /* 3. alien_pr_tbe_assign: thread per hash bucket; every occupied bucket claims a dense active slot and records */
    /*    vals[h] = slot (-1 when rows[] is full), rows[slot] = key. Claims are warp-aggregated: one ballot, then the */
    /*    leader takes n slots with a single atom.add on the unbounded claim counter *p_claim and publishes */
    /*    min(end, rows_cap) into cnt[0] (the op's active-row output) with atom.max, so cnt[0] never exceeds rows_cap */
    /*    even when overlapping malformed bags insert more distinct rows than rows[] holds, and no claim retries. */
    ".visible .entry alien_pr_tbe_assign(\n"
    "  .param .u64 p_keys, .param .u64 p_vals, .param .u64 p_rows, .param .u64 p_cnt, .param .s64 p_cap, .param .s64 p_rows_cap,\n"
    "  .param .u64 p_claim\n"
    ") {\n"
    "  .reg .pred %p<8>; .reg .b32 %r<16>; .reg .b64 %rd<20>;\n"
    "  ld.param.u64 %rd0, [p_keys]; ld.param.u64 %rd1, [p_vals]; ld.param.u64 %rd2, [p_rows]; ld.param.u64 %rd3, [p_cnt];\n"
    "  ld.param.s64 %rd4, [p_cap]; ld.param.s64 %rd5, [p_rows_cap]; ld.param.u64 %rd16, [p_claim];\n"
    "  mov.u32 %r0, %ctaid.x; mov.u32 %r1, %ntid.x; mov.u32 %r2, %tid.x;\n"
    "  mul.wide.u32 %rd6, %r0, %r1; cvt.u64.u32 %rd7, %r2; add.s64 %rd6, %rd6, %rd7;\n"
    "  mov.s64 %rd9, -1; shl.b64 %rd7, %rd6, 3;\n"
    "  setp.lt.s64 %p0, %rd6, %rd4;\n"
    "  @%p0 add.s64 %rd8, %rd0, %rd7;\n"
    "  @%p0 ld.global.s64 %rd9, [%rd8];\n"
    "  setp.ne.s64 %p1, %rd9, -1;\n"
    "  vote.sync.ballot.b32 %r3, %p1, 0xffffffff;\n"
    "  setp.eq.b32 %p2, %r3, 0; @%p2 bra TA_END;\n"
    "  popc.b32 %r4, %r3;\n"
    "  mov.u32 %r5, %lanemask_lt; and.b32 %r6, %r3, %r5; popc.b32 %r6, %r6;\n"
    "  neg.s32 %r7, %r3; and.b32 %r7, %r7, %r3; bfind.u32 %r8, %r7;\n"
    "  and.b32 %r9, %r2, 31; setp.eq.u32 %p3, %r9, %r8;\n"
    "  mov.u32 %r10, 0; mov.u32 %r11, 0;\n"
    "  @!%p3 bra TA_BCAST;\n"
    "  cvt.u64.u32 %rd12, %r4;\n"
    "  atom.global.add.u64 %rd10, [%rd16], %rd12;\n"
    "  setp.ge.s64 %p4, %rd10, %rd5; @%p4 bra TA_BCAST;\n"
    "  sub.s64 %rd13, %rd5, %rd10; min.s64 %rd13, %rd13, %rd12; add.s64 %rd14, %rd10, %rd13;\n"
    "  atom.global.max.s64 %rd15, [%rd3], %rd14;\n"
    "  cvt.u32.u64 %r10, %rd10; cvt.u32.u64 %r11, %rd13;\n"
    "TA_BCAST:\n"
    "  shfl.sync.idx.b32 %r10, %r10, %r8, 31, 0xffffffff;\n"
    "  shfl.sync.idx.b32 %r11, %r11, %r8, 31, 0xffffffff;\n"
    "  @!%p1 bra TA_END;\n"
    "  setp.lt.u32 %p6, %r6, %r11;\n"
    "  mov.s64 %rd10, -1;\n"
    "  @%p6 add.u32 %r12, %r10, %r6;\n"
    "  @%p6 cvt.u64.u32 %rd10, %r12;\n"
    "  add.s64 %rd8, %rd1, %rd7; st.global.s64 [%rd8], %rd10;\n"
    "  @!%p6 bra TA_END;\n"
    "  shl.b64 %rd11, %rd10, 3; add.s64 %rd11, %rd2, %rd11; st.global.s64 [%rd11], %rd9;\n"
    "TA_END: ret;\n"
    "}\n"
    "\n"
    /* 4. alien_pr_tbe_accum: same (bag, d) grid as alien_pr_tbe_fwd. Looks up each occurrence's active slot and adds */
    /*    dout[(b*T+t)*D + d] * (psw[k]) * (MEAN ? 1/(s1-s0) : 1) into grads[slot*D + d] with red.global.add.f32. */
    ".visible .entry alien_pr_tbe_accum(\n"
    "  .param .u64 p_ro, .param .u64 p_idx, .param .u64 p_bo, .param .u64 p_psw, .param .u64 p_dout,\n"
    "  .param .u64 p_keys, .param .u64 p_vals, .param .u64 p_grads,\n"
    "  .param .s64 p_B, .param .s64 p_T, .param .s64 p_D, .param .s64 p_L, .param .s64 p_R, .param .s64 p_mask,\n"
    "  .param .s32 p_mode, .param .s32 p_idx64, .param .s32 p_ro64, .param .s32 p_bo64\n"
    ") {\n"
    "  .reg .pred %p<12>; .reg .b32 %r<24>; .reg .b64 %rd<44>; .reg .f32 %f<8>;\n"
    "  ld.param.u64 %rd1, [p_ro]; ld.param.u64 %rd2, [p_idx]; ld.param.u64 %rd3, [p_bo]; ld.param.u64 %rd4, [p_psw];\n"
    "  ld.param.u64 %rd5, [p_dout]; ld.param.u64 %rd14, [p_keys]; ld.param.u64 %rd15, [p_vals]; ld.param.u64 %rd16, [p_grads];\n"
    "  ld.param.s64 %rd6, [p_B]; ld.param.s64 %rd7, [p_T]; ld.param.s64 %rd8, [p_D]; ld.param.s64 %rd9, [p_L]; ld.param.s64 %rd10, [p_R];\n"
    "  ld.param.s64 %rd17, [p_mask];\n"
    "  ld.param.s32 %r0, [p_mode]; ld.param.s32 %r2, [p_idx64]; ld.param.s32 %r3, [p_ro64]; ld.param.s32 %r4, [p_bo64];\n"
    "  setp.ne.s32 %p1, %r2, 0; setp.ne.s32 %p2, %r3, 0; setp.ne.s32 %p3, %r4, 0; setp.ne.u64 %p4, %rd4, 0;\n"
    "  mov.u32 %r5, %ctaid.x; mov.u32 %r6, %ntid.y; mov.u32 %r7, %tid.y;\n"
    "  mul.wide.u32 %rd11, %r5, %r6; cvt.u64.u32 %rd12, %r7; add.s64 %rd11, %rd11, %rd12;\n"
    "  mov.u32 %r5, %ctaid.y; mov.u32 %r6, %ntid.x; mov.u32 %r7, %tid.x;\n"
    "  mul.wide.u32 %rd12, %r5, %r6; cvt.u64.u32 %rd13, %r7; add.s64 %rd12, %rd12, %rd13;\n"
    "  mul.lo.s64 %rd13, %rd6, %rd7;\n"
    "  setp.ge.s64 %p0, %rd11, %rd13; setp.ge.s64 %p5, %rd12, %rd8; or.pred %p0, %p0, %p5; @%p0 bra TC_END;\n"
    "  div.s64 %rd20, %rd11, %rd7;\n"
    "  mul.lo.s64 %rd21, %rd20, %rd7; sub.s64 %rd21, %rd11, %rd21;\n"
    "  mad.lo.s64 %rd22, %rd21, %rd6, %rd20;\n"
    "  @%p3 shl.b64 %rd30, %rd22, 3;\n"
    "  @!%p3 shl.b64 %rd30, %rd22, 2;\n"
    "  add.s64 %rd30, %rd3, %rd30;\n"
    "  @%p3 ld.global.s64 %rd23, [%rd30];\n"
    "  @!%p3 ld.global.s32 %r20, [%rd30];\n"
    "  @!%p3 cvt.s64.s32 %rd23, %r20;\n"
    "  add.s64 %rd31, %rd22, 1;\n"
    "  @%p3 shl.b64 %rd30, %rd31, 3;\n"
    "  @!%p3 shl.b64 %rd30, %rd31, 2;\n"
    "  add.s64 %rd30, %rd3, %rd30;\n"
    "  @%p3 ld.global.s64 %rd24, [%rd30];\n"
    "  @!%p3 ld.global.s32 %r20, [%rd30];\n"
    "  @!%p3 cvt.s64.s32 %rd24, %r20;\n"
    "  @%p2 shl.b64 %rd30, %rd21, 3;\n"
    "  @!%p2 shl.b64 %rd30, %rd21, 2;\n"
    "  add.s64 %rd30, %rd1, %rd30;\n"
    "  @%p2 ld.global.s64 %rd25, [%rd30];\n"
    "  @!%p2 ld.global.s32 %r20, [%rd30];\n"
    "  @!%p2 cvt.s64.s32 %rd25, %r20;\n"
    "  add.s64 %rd31, %rd21, 1;\n"
    "  @%p2 shl.b64 %rd30, %rd31, 3;\n"
    "  @!%p2 shl.b64 %rd30, %rd31, 2;\n"
    "  add.s64 %rd30, %rd1, %rd30;\n"
    "  @%p2 ld.global.s64 %rd26, [%rd30];\n"
    "  @!%p2 ld.global.s32 %r20, [%rd30];\n"
    "  @!%p2 cvt.s64.s32 %rd26, %r20;\n"
    "  setp.lt.s64 %p8, %rd23, 0; setp.gt.s64 %p9, %rd24, %rd9; or.pred %p8, %p8, %p9;\n"
    "  setp.lt.s64 %p9, %rd24, %rd23; or.pred %p8, %p8, %p9;\n"
    "  setp.lt.s64 %p9, %rd25, 0; or.pred %p8, %p8, %p9;\n"
    "  setp.gt.s64 %p9, %rd26, %rd10; or.pred %p8, %p8, %p9;\n"
    "  setp.lt.s64 %p9, %rd26, %rd25; or.pred %p8, %p8, %p9;\n"
    "  @%p8 bra TC_END;\n"
    "  sub.s64 %rd27, %rd26, %rd25;\n"
    "  mad.lo.s64 %rd30, %rd11, %rd8, %rd12; shl.b64 %rd30, %rd30, 2; add.s64 %rd30, %rd5, %rd30; ld.global.f32 %f0, [%rd30];\n"
    "  mov.f32 %f3, 0f3F800000;\n"
    "  setp.ne.s32 %p5, %r0, 1; @%p5 bra TC_SC_OK;\n"
    "  sub.s64 %rd30, %rd24, %rd23; cvt.rn.f32.s64 %f3, %rd30; div.rn.f32 %f3, 0f3F800000, %f3;\n"
    "TC_SC_OK:\n"
    "  mov.s64 %rd28, %rd23;\n"
    "TC_LOOP:\n"
    "  setp.ge.s64 %p5, %rd28, %rd24; @%p5 bra TC_END;\n"
    "  @%p1 shl.b64 %rd30, %rd28, 3;\n"
    "  @!%p1 shl.b64 %rd30, %rd28, 2;\n"
    "  add.s64 %rd30, %rd2, %rd30;\n"
    "  @%p1 ld.global.s64 %rd29, [%rd30];\n"
    "  @!%p1 ld.global.s32 %r20, [%rd30];\n"
    "  @!%p1 cvt.s64.s32 %rd29, %r20;\n"
    "  setp.lt.s64 %p5, %rd29, 0; setp.ge.s64 %p6, %rd29, %rd27; or.pred %p5, %p5, %p6; @%p5 bra TC_NEXT;\n"
    "  add.s64 %rd29, %rd29, %rd25; mov.b64 %rd32, %rd29;\n"
    "  shr.b64 %rd33, %rd32, 33; xor.b64 %rd32, %rd32, %rd33;\n"
    "  mul.lo.s64 %rd32, %rd32, 0xff51afd7ed558ccd;\n"
    "  shr.b64 %rd33, %rd32, 33; xor.b64 %rd32, %rd32, %rd33;\n"
    "  mul.lo.s64 %rd32, %rd32, 0xc4ceb9fe1a85ec53;\n"
    "  shr.b64 %rd33, %rd32, 33; xor.b64 %rd32, %rd32, %rd33;\n"
    "  and.b64 %rd32, %rd32, %rd17; mov.s64 %rd34, 0;\n"
    "TC_PROBE:\n"
    "  setp.gt.s64 %p5, %rd34, %rd17; @%p5 bra TC_NEXT;\n"
    "  shl.b64 %rd30, %rd32, 3; add.s64 %rd31, %rd14, %rd30; ld.global.s64 %rd35, [%rd31];\n"
    "  setp.eq.s64 %p6, %rd35, %rd29; @%p6 bra TC_FOUND;\n"
    "  setp.eq.s64 %p6, %rd35, -1; @%p6 bra TC_NEXT;\n"
    "  add.s64 %rd32, %rd32, 1; and.b64 %rd32, %rd32, %rd17; add.s64 %rd34, %rd34, 1; bra TC_PROBE;\n"
    "TC_FOUND:\n"
    "  add.s64 %rd31, %rd15, %rd30; ld.global.s64 %rd36, [%rd31];\n"
    "  setp.lt.s64 %p6, %rd36, 0; @%p6 bra TC_NEXT;\n"
    "  mov.f32 %f1, %f3;\n"
    "  @!%p4 bra TC_ADD;\n"
    "  shl.b64 %rd30, %rd28, 2; add.s64 %rd30, %rd4, %rd30; ld.global.f32 %f2, [%rd30]; mul.rn.f32 %f1, %f2, %f3;\n"
    "TC_ADD:\n"
    "  mul.rn.f32 %f1, %f0, %f1;\n"
    "  mad.lo.s64 %rd30, %rd36, %rd8, %rd12; shl.b64 %rd30, %rd30, 2; add.s64 %rd30, %rd16, %rd30;\n"
    "  red.global.add.f32 [%rd30], %f1;\n"
    "TC_NEXT:\n"
    "  add.s64 %rd28, %rd28, 1; bra TC_LOOP;\n"
    "TC_END: ret;\n"
    "}\n"
    "\n"
    /* 5. alien_pr_tbe_adagrad: one warp per active slot (block = ntid.x / 32 warps, slots >= min(cnt[0], rows_cap) */
    /*    exit; a slot whose row is outside [0, R) only re-zeroes its gradient row). Mirrors */
    /*    rt_tbe_adagrad_update_row_ex in RNE mode: 16 lane partials of g_eff^2 summed in lane order plus a sequential tail, */
    /*    acc' = acc + sum * (1/D) (copy when sum == 0), w -= g_eff * (lr / (sqrt(acc') + eps)) with the scalar */
    /*    lr * (g_eff / denom) fallback, RNE narrowing for bf16 / f16 weights. Re-zeroes the slot's gradient row. */
    ".visible .entry alien_pr_tbe_adagrad(\n"
    "  .param .u64 p_w, .param .u64 p_acc, .param .u64 p_rows, .param .u64 p_grads, .param .u64 p_cnt,\n"
    "  .param .s64 p_D, .param .s64 p_rows_cap, .param .s64 p_R,\n"
    "  .param .f32 p_lr, .param .f32 p_eps, .param .f32 p_wd, .param .f32 p_inv_d, .param .s32 p_wdt\n"
    ") {\n"
    "  .reg .pred %p<12>; .reg .b32 %r<24>; .reg .b64 %rd<32>; .reg .f32 %f<24>; .reg .b16 %h<2>;\n"
    "  ld.param.u64 %rd0, [p_w]; ld.param.u64 %rd1, [p_acc]; ld.param.u64 %rd2, [p_rows]; ld.param.u64 %rd3, [p_grads];\n"
    "  ld.param.u64 %rd4, [p_cnt]; ld.param.s64 %rd5, [p_D]; ld.param.s64 %rd20, [p_rows_cap]; ld.param.s64 %rd21, [p_R];\n"
    "  ld.param.f32 %f0, [p_lr]; ld.param.f32 %f1, [p_eps]; ld.param.f32 %f2, [p_wd]; ld.param.f32 %f3, [p_inv_d];\n"
    "  ld.param.s32 %r0, [p_wdt];\n"
    "  mov.u32 %r1, %ctaid.x; mov.u32 %r2, %tid.x; mov.u32 %r4, %ntid.x; shr.u32 %r4, %r4, 5; shr.u32 %r5, %r2, 5;\n"
    "  and.b32 %r2, %r2, 31; mul.wide.u32 %rd6, %r1, %r4; cvt.u64.u32 %rd7, %r5; add.s64 %rd6, %rd6, %rd7; cvt.u64.u32 %rd7, %r2;\n"
    "  ld.global.s64 %rd8, [%rd4]; min.s64 %rd8, %rd8, %rd20; setp.ge.s64 %p0, %rd6, %rd8; @%p0 bra TD_END;\n"
    "  shl.b64 %rd9, %rd6, 3; add.s64 %rd9, %rd2, %rd9; ld.global.s64 %rd10, [%rd9];\n"
    "  mul.lo.s64 %rd11, %rd6, %rd5; shl.b64 %rd11, %rd11, 2; add.s64 %rd11, %rd3, %rd11;\n"
    "  setp.lt.s64 %p0, %rd10, 0; setp.ge.s64 %p1, %rd10, %rd21; or.pred %p0, %p0, %p1; @%p0 bra TD_ZERO;\n"
    "  mul.lo.s64 %rd12, %rd10, %rd5;\n"
    "  setp.ne.f32 %p1, %f2, 0f00000000;\n"
    "  mov.f32 %f4, 0f00000000;\n"
    "  shr.s64 %rd13, %rd5, 4;\n"
    "  setp.ge.s64 %p2, %rd5, 16;\n"
    "  setp.lt.u32 %p3, %r2, 16; and.pred %p3, %p3, %p2; @!%p3 bra TD_LANES_DONE;\n"
    "  mov.s64 %rd14, 0;\n"
    "TD_LANE:\n"
    "  setp.ge.s64 %p4, %rd14, %rd13; @%p4 bra TD_LANES_DONE;\n"
    "  shl.b64 %rd15, %rd14, 4; add.s64 %rd15, %rd15, %rd7;\n"
    "  shl.b64 %rd16, %rd15, 2; add.s64 %rd16, %rd11, %rd16; ld.global.f32 %f5, [%rd16];\n"
    "  @!%p1 bra TD_LANE_G;\n"
    "  add.s64 %rd17, %rd12, %rd15;\n"
    "  setp.eq.s32 %p10, %r0, 0; @!%p10 bra TD_LW_16;\n"
    "  shl.b64 %rd18, %rd17, 2; add.s64 %rd18, %rd0, %rd18; ld.global.f32 %f6, [%rd18]; bra TD_LW_OK;\n"
    "TD_LW_16:\n"
    "  shl.b64 %rd18, %rd17, 1; add.s64 %rd18, %rd0, %rd18; ld.global.b16 %h0, [%rd18];\n"
    "  setp.eq.s32 %p10, %r0, 1; @!%p10 bra TD_LW_F16;\n"
    "  cvt.u32.u16 %r3, %h0; shl.b32 %r3, %r3, 16; mov.b32 %f6, %r3; bra TD_LW_OK;\n"
    "TD_LW_F16:\n"
    "  cvt.f32.f16 %f6, %h0;\n"
    "TD_LW_OK:\n"
    "  mul.rn.f32 %f6, %f2, %f6; add.rn.f32 %f5, %f5, %f6;\n"
    "TD_LANE_G:\n"
    "  mul.rn.f32 %f5, %f5, %f5; add.rn.f32 %f4, %f4, %f5;\n"
    "  add.s64 %rd14, %rd14, 1; bra TD_LANE;\n"
    "TD_LANES_DONE:\n"
    "  mov.f32 %f7, 0f00000000; mov.s64 %rd15, 0;\n"
    "  @!%p2 bra TD_TAIL;\n"
    "  shfl.sync.idx.b32 %f8, %f4, 0, 31, 0xffffffff; add.rn.f32 %f7, %f7, %f8;\n"
    "  shfl.sync.idx.b32 %f8, %f4, 1, 31, 0xffffffff; add.rn.f32 %f7, %f7, %f8;\n"
    "  shfl.sync.idx.b32 %f8, %f4, 2, 31, 0xffffffff; add.rn.f32 %f7, %f7, %f8;\n"
    "  shfl.sync.idx.b32 %f8, %f4, 3, 31, 0xffffffff; add.rn.f32 %f7, %f7, %f8;\n"
    "  shfl.sync.idx.b32 %f8, %f4, 4, 31, 0xffffffff; add.rn.f32 %f7, %f7, %f8;\n"
    "  shfl.sync.idx.b32 %f8, %f4, 5, 31, 0xffffffff; add.rn.f32 %f7, %f7, %f8;\n"
    "  shfl.sync.idx.b32 %f8, %f4, 6, 31, 0xffffffff; add.rn.f32 %f7, %f7, %f8;\n"
    "  shfl.sync.idx.b32 %f8, %f4, 7, 31, 0xffffffff; add.rn.f32 %f7, %f7, %f8;\n"
    "  shfl.sync.idx.b32 %f8, %f4, 8, 31, 0xffffffff; add.rn.f32 %f7, %f7, %f8;\n"
    "  shfl.sync.idx.b32 %f8, %f4, 9, 31, 0xffffffff; add.rn.f32 %f7, %f7, %f8;\n"
    "  shfl.sync.idx.b32 %f8, %f4, 10, 31, 0xffffffff; add.rn.f32 %f7, %f7, %f8;\n"
    "  shfl.sync.idx.b32 %f8, %f4, 11, 31, 0xffffffff; add.rn.f32 %f7, %f7, %f8;\n"
    "  shfl.sync.idx.b32 %f8, %f4, 12, 31, 0xffffffff; add.rn.f32 %f7, %f7, %f8;\n"
    "  shfl.sync.idx.b32 %f8, %f4, 13, 31, 0xffffffff; add.rn.f32 %f7, %f7, %f8;\n"
    "  shfl.sync.idx.b32 %f8, %f4, 14, 31, 0xffffffff; add.rn.f32 %f7, %f7, %f8;\n"
    "  shfl.sync.idx.b32 %f8, %f4, 15, 31, 0xffffffff; add.rn.f32 %f7, %f7, %f8;\n"
    "  shl.b64 %rd15, %rd13, 4;\n"
    "TD_TAIL:\n"
    "  setp.ge.s64 %p4, %rd15, %rd5; @%p4 bra TD_SUMMED;\n"
    "  shl.b64 %rd16, %rd15, 2; add.s64 %rd16, %rd11, %rd16; ld.global.f32 %f5, [%rd16];\n"
    "  @!%p1 bra TD_TAIL_G;\n"
    "  add.s64 %rd17, %rd12, %rd15;\n"
    "  setp.eq.s32 %p10, %r0, 0; @!%p10 bra TD_TW_16;\n"
    "  shl.b64 %rd18, %rd17, 2; add.s64 %rd18, %rd0, %rd18; ld.global.f32 %f6, [%rd18]; bra TD_TW_OK;\n"
    "TD_TW_16:\n"
    "  shl.b64 %rd18, %rd17, 1; add.s64 %rd18, %rd0, %rd18; ld.global.b16 %h0, [%rd18];\n"
    "  setp.eq.s32 %p10, %r0, 1; @!%p10 bra TD_TW_F16;\n"
    "  cvt.u32.u16 %r3, %h0; shl.b32 %r3, %r3, 16; mov.b32 %f6, %r3; bra TD_TW_OK;\n"
    "TD_TW_F16:\n"
    "  cvt.f32.f16 %f6, %h0;\n"
    "TD_TW_OK:\n"
    "  mul.rn.f32 %f6, %f2, %f6; add.rn.f32 %f5, %f5, %f6;\n"
    "TD_TAIL_G:\n"
    "  mul.rn.f32 %f5, %f5, %f5; add.rn.f32 %f7, %f7, %f5;\n"
    "  add.s64 %rd15, %rd15, 1; bra TD_TAIL;\n"
    "TD_SUMMED:\n"
    "  shl.b64 %rd19, %rd10, 2; add.s64 %rd19, %rd1, %rd19; ld.global.f32 %f9, [%rd19];\n"
    "  setp.eq.f32 %p4, %f7, 0f00000000;\n"
    "  mov.f32 %f10, %f9;\n"
    "  @!%p4 mul.rn.f32 %f11, %f7, %f3;\n"
    "  @!%p4 add.rn.f32 %f10, %f9, %f11;\n"
    "  bar.warp.sync 0xffffffff;\n"
    "  setp.eq.u32 %p5, %r2, 0; @%p5 st.global.f32 [%rd19], %f10;\n"
    "  not.pred %p6, %p4; or.pred %p6, %p6, %p1;\n"
    "  @%p6 bra TD_UPD_DECIDED;\n"
    "  mov.pred %p7, 0; mov.s64 %rd15, %rd7;\n"
    "TD_SCAN:\n"
    "  setp.ge.s64 %p4, %rd15, %rd5; @%p4 bra TD_SCAN_DONE;\n"
    "  shl.b64 %rd16, %rd15, 2; add.s64 %rd16, %rd11, %rd16; ld.global.f32 %f5, [%rd16];\n"
    "  setp.neu.f32 %p8, %f5, 0f00000000; or.pred %p7, %p7, %p8;\n"
    "  add.s64 %rd15, %rd15, 32; bra TD_SCAN;\n"
    "TD_SCAN_DONE:\n"
    "  vote.sync.any.pred %p6, %p7, 0xffffffff;\n"
    "TD_UPD_DECIDED:\n"
    "  @!%p6 bra TD_ZERO;\n"
    "  sqrt.rn.f32 %f12, %f10; add.rn.f32 %f12, %f12, %f1; div.rn.f32 %f13, %f0, %f12;\n"
    "  abs.f32 %f14, %f13; setp.lt.f32 %p8, %f14, 0f7F800000;\n"
    "  setp.eq.f32 %p9, %f13, 0f00000000; setp.ne.f32 %p10, %f0, 0f00000000; and.pred %p9, %p9, %p10;\n"
    "  not.pred %p8, %p8; or.pred %p8, %p8, %p9;\n"
    "  mov.s64 %rd15, %rd7;\n"
    "TD_UPD:\n"
    "  setp.ge.s64 %p4, %rd15, %rd5; @%p4 bra TD_ZERO;\n"
    "  shl.b64 %rd16, %rd15, 2; add.s64 %rd16, %rd11, %rd16; ld.global.f32 %f5, [%rd16];\n"
    "  add.s64 %rd17, %rd12, %rd15;\n"
    "  setp.eq.s32 %p10, %r0, 0; @!%p10 bra TD_UW_16;\n"
    "  shl.b64 %rd18, %rd17, 2; add.s64 %rd18, %rd0, %rd18; ld.global.f32 %f6, [%rd18]; bra TD_UW_OK;\n"
    "TD_UW_16:\n"
    "  shl.b64 %rd18, %rd17, 1; add.s64 %rd18, %rd0, %rd18; ld.global.b16 %h0, [%rd18];\n"
    "  setp.eq.s32 %p10, %r0, 1; @!%p10 bra TD_UW_F16;\n"
    "  cvt.u32.u16 %r3, %h0; shl.b32 %r3, %r3, 16; mov.b32 %f6, %r3; bra TD_UW_OK;\n"
    "TD_UW_F16:\n"
    "  cvt.f32.f16 %f6, %h0;\n"
    "TD_UW_OK:\n"
    "  mov.f32 %f15, %f5;\n"
    "  @%p1 mul.rn.f32 %f16, %f2, %f6;\n"
    "  @%p1 add.rn.f32 %f15, %f5, %f16;\n"
    "  @%p8 div.rn.f32 %f17, %f15, %f12;\n"
    "  @%p8 mul.rn.f32 %f17, %f0, %f17;\n"
    "  @!%p8 mul.rn.f32 %f17, %f15, %f13;\n"
    "  sub.rn.f32 %f6, %f6, %f17;\n"
    "  setp.eq.s32 %p10, %r0, 0; @!%p10 bra TD_ST16;\n"
    "  shl.b64 %rd18, %rd17, 2; add.s64 %rd18, %rd0, %rd18; st.global.f32 [%rd18], %f6; bra TD_UNEXT;\n"
    "TD_ST16:\n"
    "  shl.b64 %rd18, %rd17, 1; add.s64 %rd18, %rd0, %rd18;\n"
    "  setp.eq.s32 %p10, %r0, 1;\n"
    "  @%p10 cvt.rn.bf16.f32 %h0, %f6;\n"
    "  @!%p10 cvt.rn.f16.f32 %h0, %f6;\n"
    "  st.global.b16 [%rd18], %h0;\n"
    "TD_UNEXT:\n"
    "  add.s64 %rd15, %rd15, 32; bra TD_UPD;\n"
    "TD_ZERO:\n"
    "  mov.s64 %rd15, %rd7;\n"
    "TD_ZL:\n"
    "  setp.ge.s64 %p4, %rd15, %rd5; @%p4 bra TD_END;\n"
    "  shl.b64 %rd16, %rd15, 2; add.s64 %rd16, %rd11, %rd16; st.global.f32 [%rd16], 0f00000000;\n"
    "  add.s64 %rd15, %rd15, 32; bra TD_ZL;\n"
    "TD_END: ret;\n"
    "}\n"
    "\n"
    /* 6. alien_pr_tbe_quant_fwd: fused in-register row-wise affine INT8 (bits 8) / INT4 (bits 4, low nibble = even */
    /*    column) dequant + SUM / MEAN bag pooling, deq = q * scale + bias (f64 when qmax * scale overflows), same */
    /*    (bag, d) grid and skip-invalid contract as alien_pr_tbe_fwd. FP8 uses a single scale, no bias. */
    ".visible .entry alien_pr_tbe_quant_fwd(\n"
    "  .param .u64 p_q, .param .u64 p_qp, .param .u64 p_ro, .param .u64 p_idx, .param .u64 p_bo, .param .u64 p_psw, .param .u64 p_out,\n"
    "  .param .s64 p_B, .param .s64 p_T, .param .s64 p_D, .param .s64 p_L, .param .s64 p_R, .param .s64 p_qstride,\n"
    "  .param .s32 p_bits, .param .s32 p_mode, .param .s32 p_idx64, .param .s32 p_ro64, .param .s32 p_bo64\n"
    ") {\n"
    "  .reg .pred %p<12>; .reg .b32 %r<24>; .reg .b64 %rd<40>; .reg .f32 %f<12>; .reg .f64 %fd<6>; .reg .b16 %h<2>;\n"
    "  ld.param.u64 %rd0, [p_q]; ld.param.u64 %rd14, [p_qp]; ld.param.u64 %rd1, [p_ro]; ld.param.u64 %rd2, [p_idx];\n"
    "  ld.param.u64 %rd3, [p_bo]; ld.param.u64 %rd4, [p_psw]; ld.param.u64 %rd5, [p_out];\n"
    "  ld.param.s64 %rd6, [p_B]; ld.param.s64 %rd7, [p_T]; ld.param.s64 %rd8, [p_D]; ld.param.s64 %rd9, [p_L]; ld.param.s64 %rd10, [p_R];\n"
    "  ld.param.s64 %rd15, [p_qstride];\n"
    "  ld.param.s32 %r1, [p_bits]; ld.param.s32 %r0, [p_mode]; ld.param.s32 %r2, [p_idx64]; ld.param.s32 %r3, [p_ro64]; ld.param.s32 %r4, [p_bo64];\n"
    "  setp.ne.s32 %p1, %r2, 0; setp.ne.s32 %p2, %r3, 0; setp.ne.s32 %p3, %r4, 0; setp.ne.u64 %p4, %rd4, 0;\n"
    "  setp.ne.s32 %p7, %r1, 4; setp.eq.s32 %p10, %r1, 9;\n"
    "  selp.f32 %f9, 0f437F0000, 0f41700000, %p7;\n"
    "  mov.u32 %r5, %ctaid.x; mov.u32 %r6, %ntid.y; mov.u32 %r7, %tid.y;\n"
    "  mul.wide.u32 %rd11, %r5, %r6; cvt.u64.u32 %rd12, %r7; add.s64 %rd11, %rd11, %rd12;\n"
    "  mov.u32 %r5, %ctaid.y; mov.u32 %r6, %ntid.x; mov.u32 %r7, %tid.x;\n"
    "  mul.wide.u32 %rd12, %r5, %r6; cvt.u64.u32 %rd13, %r7; add.s64 %rd12, %rd12, %rd13;\n"
    "  mul.lo.s64 %rd13, %rd6, %rd7;\n"
    "  setp.ge.s64 %p0, %rd11, %rd13; setp.ge.s64 %p5, %rd12, %rd8; or.pred %p0, %p0, %p5; @%p0 bra TQ_END;\n"
    "  mov.f32 %f0, 0f00000000;\n"
    "  div.s64 %rd20, %rd11, %rd7;\n"
    "  mul.lo.s64 %rd21, %rd20, %rd7; sub.s64 %rd21, %rd11, %rd21;\n"
    "  mad.lo.s64 %rd22, %rd21, %rd6, %rd20;\n"
    "  @%p3 shl.b64 %rd30, %rd22, 3;\n"
    "  @!%p3 shl.b64 %rd30, %rd22, 2;\n"
    "  add.s64 %rd30, %rd3, %rd30;\n"
    "  @%p3 ld.global.s64 %rd23, [%rd30];\n"
    "  @!%p3 ld.global.s32 %r20, [%rd30];\n"
    "  @!%p3 cvt.s64.s32 %rd23, %r20;\n"
    "  add.s64 %rd31, %rd22, 1;\n"
    "  @%p3 shl.b64 %rd30, %rd31, 3;\n"
    "  @!%p3 shl.b64 %rd30, %rd31, 2;\n"
    "  add.s64 %rd30, %rd3, %rd30;\n"
    "  @%p3 ld.global.s64 %rd24, [%rd30];\n"
    "  @!%p3 ld.global.s32 %r20, [%rd30];\n"
    "  @!%p3 cvt.s64.s32 %rd24, %r20;\n"
    "  @%p2 shl.b64 %rd30, %rd21, 3;\n"
    "  @!%p2 shl.b64 %rd30, %rd21, 2;\n"
    "  add.s64 %rd30, %rd1, %rd30;\n"
    "  @%p2 ld.global.s64 %rd25, [%rd30];\n"
    "  @!%p2 ld.global.s32 %r20, [%rd30];\n"
    "  @!%p2 cvt.s64.s32 %rd25, %r20;\n"
    "  add.s64 %rd31, %rd21, 1;\n"
    "  @%p2 shl.b64 %rd30, %rd31, 3;\n"
    "  @!%p2 shl.b64 %rd30, %rd31, 2;\n"
    "  add.s64 %rd30, %rd1, %rd30;\n"
    "  @%p2 ld.global.s64 %rd26, [%rd30];\n"
    "  @!%p2 ld.global.s32 %r20, [%rd30];\n"
    "  @!%p2 cvt.s64.s32 %rd26, %r20;\n"
    "  setp.lt.s64 %p8, %rd23, 0; setp.gt.s64 %p9, %rd24, %rd9; or.pred %p8, %p8, %p9;\n"
    "  setp.lt.s64 %p9, %rd24, %rd23; or.pred %p8, %p8, %p9;\n"
    "  setp.lt.s64 %p9, %rd25, 0; or.pred %p8, %p8, %p9;\n"
    "  setp.gt.s64 %p9, %rd26, %rd10; or.pred %p8, %p8, %p9;\n"
    "  setp.lt.s64 %p9, %rd26, %rd25; or.pred %p8, %p8, %p9;\n"
    "  @%p8 bra TQ_STORE;\n"
    "  sub.s64 %rd27, %rd26, %rd25;\n"
    "  @%p7 mov.s64 %rd16, %rd12;\n"
    "  @!%p7 shr.s64 %rd16, %rd12, 1;\n"
    "  cvt.u32.u64 %r8, %rd12; and.b32 %r8, %r8, 1; shl.b32 %r8, %r8, 2;\n"
    "  mov.s64 %rd28, %rd23;\n"
    "TQ_LOOP:\n"
    "  setp.ge.s64 %p5, %rd28, %rd24; @%p5 bra TQ_MEAN;\n"
    "  @%p1 shl.b64 %rd30, %rd28, 3;\n"
    "  @!%p1 shl.b64 %rd30, %rd28, 2;\n"
    "  add.s64 %rd30, %rd2, %rd30;\n"
    "  @%p1 ld.global.s64 %rd29, [%rd30];\n"
    "  @!%p1 ld.global.s32 %r20, [%rd30];\n"
    "  @!%p1 cvt.s64.s32 %rd29, %r20;\n"
    /* The local-row bound also skips all indices of a zero-row table. */
    "  setp.lt.s64 %p5, %rd29, 0; setp.ge.s64 %p6, %rd29, %rd27; or.pred %p5, %p5, %p6; @%p5 bra TQ_NEXT;\n"
    "  add.s64 %rd29, %rd29, %rd25;\n"
    "  mad.lo.s64 %rd30, %rd29, %rd15, %rd16; add.s64 %rd30, %rd0, %rd30; ld.global.u8 %r9, [%rd30];\n"
    "  @!%p7 shr.b32 %r9, %r9, %r8;\n"
    "  @!%p7 and.b32 %r9, %r9, 15;\n"
    "  @%p10 bra TQ_FP8;\n"
    "  shl.b64 %rd30, %rd29, 3; add.s64 %rd30, %rd14, %rd30; ld.global.v2.f32 {%f1, %f2}, [%rd30];\n"
    "  mul.rn.f32 %f3, %f9, %f1; abs.f32 %f3, %f3; setp.lt.f32 %p6, %f3, 0f7F800000; @!%p6 bra TQ_WIDE;\n"
    "  cvt.rn.f32.u32 %f4, %r9; mul.rn.f32 %f4, %f4, %f1; add.rn.f32 %f4, %f4, %f2; bra TQ_DEQ;\n"
    "TQ_WIDE:\n"
    "  cvt.rn.f64.u32 %fd0, %r9; cvt.f64.f32 %fd1, %f1; cvt.f64.f32 %fd2, %f2;\n"
    "  mul.rn.f64 %fd0, %fd0, %fd1; add.rn.f64 %fd0, %fd0, %fd2; cvt.rn.f32.f64 %f4, %fd0; bra TQ_DEQ;\n"
    "TQ_FP8:\n"
    RT_FP8_PTX_DECODE("%r9", "%f4")
    "  shl.b64 %rd30, %rd29, 2; add.s64 %rd30, %rd14, %rd30; ld.global.f32 %f1, [%rd30];\n"
    "  mul.rn.f32 %f4, %f4, %f1;\n"
    "TQ_DEQ:\n"
    "  @!%p4 bra TQ_ADD;\n"
    "  shl.b64 %rd30, %rd28, 2; add.s64 %rd30, %rd4, %rd30; ld.global.f32 %f5, [%rd30]; mul.rn.f32 %f4, %f4, %f5;\n"
    "TQ_ADD:\n"
    "  add.rn.f32 %f0, %f0, %f4;\n"
    "TQ_NEXT:\n"
    "  add.s64 %rd28, %rd28, 1; bra TQ_LOOP;\n"
    "TQ_MEAN:\n"
    "  setp.ne.s32 %p5, %r0, 1; @%p5 bra TQ_STORE;\n"
    "  sub.s64 %rd30, %rd24, %rd23; setp.le.s64 %p5, %rd30, 1; @%p5 bra TQ_STORE;\n"
    "  cvt.rn.f32.s64 %f2, %rd30; div.rn.f32 %f2, 0f3F800000, %f2; mul.rn.f32 %f0, %f0, %f2;\n"
    "TQ_STORE:\n"
    "  mad.lo.s64 %rd30, %rd11, %rd8, %rd12; shl.b64 %rd30, %rd30, 2; add.s64 %rd30, %rd5, %rd30;\n"
    "  st.global.f32 [%rd30], %f0;\n"
    "TQ_END: ret;\n"
    "}\n"
    "\n"
    /* 7. alien_pr_interact_fwd: thread per out[b, c] of [B, D + P] (P = T(T+1)/2). c < D copies dense[b, c]; */
    /*    otherwise pair p = c - D decodes to (r < s) over the M = T + 1 vectors [dense[b], sparse[b, 0..T-1]] and the */
    /*    dot is summed in ascending K with separate mul / add roundings (bit-identical to rt_op_interact_dot_fwd). */
    ".visible .entry alien_pr_interact_fwd(\n"
    "  .param .u64 p_dense, .param .u64 p_sparse, .param .u64 p_out, .param .s64 p_B, .param .s64 p_T, .param .s64 p_D\n"
    ") {\n"
    "  .reg .pred %p<12>; .reg .b32 %r<8>; .reg .b64 %rd<32>; .reg .f32 %f<6>;\n"
    "  ld.param.u64 %rd0, [p_dense]; ld.param.u64 %rd1, [p_sparse]; ld.param.u64 %rd2, [p_out];\n"
    "  ld.param.s64 %rd3, [p_B]; ld.param.s64 %rd4, [p_T]; ld.param.s64 %rd5, [p_D];\n"
    "  add.s64 %rd6, %rd4, 1;\n"
    "  mul.lo.s64 %rd7, %rd4, %rd6; shr.s64 %rd7, %rd7, 1; add.s64 %rd8, %rd7, %rd5;\n"
    "  mov.u32 %r0, %ctaid.x; mov.u32 %r1, %ntid.x; mov.u32 %r2, %tid.x;\n"
    "  mul.wide.u32 %rd9, %r0, %r1; cvt.u64.u32 %rd10, %r2; add.s64 %rd9, %rd9, %rd10;\n"
    "  mul.lo.s64 %rd10, %rd3, %rd8; setp.ge.s64 %p0, %rd9, %rd10; @%p0 bra IF_END;\n"
    "  div.s64 %rd11, %rd9, %rd8; mul.lo.s64 %rd12, %rd11, %rd8; sub.s64 %rd12, %rd9, %rd12;\n"
    "  setp.ge.s64 %p1, %rd12, %rd5; @%p1 bra IF_PAIR;\n"
    "  mad.lo.s64 %rd13, %rd11, %rd5, %rd12; shl.b64 %rd13, %rd13, 2; add.s64 %rd13, %rd0, %rd13; ld.global.f32 %f0, [%rd13];\n"
    "  bra IF_STORE;\n"
    "IF_PAIR:\n"
    "  sub.s64 %rd14, %rd12, %rd5; mov.s64 %rd15, 0;\n"
    "IF_DEC:\n"
    "  sub.s64 %rd16, %rd6, %rd15; sub.s64 %rd16, %rd16, 1;\n"
    "  setp.lt.s64 %p2, %rd14, %rd16; @%p2 bra IF_DEC_DONE;\n"
    "  setp.le.s64 %p3, %rd16, 0; @%p3 bra IF_DEC_DONE;\n"
    "  sub.s64 %rd14, %rd14, %rd16; add.s64 %rd15, %rd15, 1; bra IF_DEC;\n"
    "IF_DEC_DONE:\n"
    "  add.s64 %rd17, %rd15, %rd14; add.s64 %rd17, %rd17, 1;\n"
    "  setp.eq.s64 %p9, %rd15, 0;\n"
    "  @%p9 mul.lo.s64 %rd20, %rd11, %rd5;\n"
    "  @%p9 shl.b64 %rd20, %rd20, 2;\n"
    "  @%p9 add.s64 %rd18, %rd0, %rd20;\n"
    "  @!%p9 mad.lo.s64 %rd20, %rd11, %rd4, %rd15;\n"
    "  @!%p9 sub.s64 %rd20, %rd20, 1;\n"
    "  @!%p9 mul.lo.s64 %rd20, %rd20, %rd5;\n"
    "  @!%p9 shl.b64 %rd20, %rd20, 2;\n"
    "  @!%p9 add.s64 %rd18, %rd1, %rd20;\n"
    "  setp.eq.s64 %p9, %rd17, 0;\n"
    "  @%p9 mul.lo.s64 %rd20, %rd11, %rd5;\n"
    "  @%p9 shl.b64 %rd20, %rd20, 2;\n"
    "  @%p9 add.s64 %rd19, %rd0, %rd20;\n"
    "  @!%p9 mad.lo.s64 %rd20, %rd11, %rd4, %rd17;\n"
    "  @!%p9 sub.s64 %rd20, %rd20, 1;\n"
    "  @!%p9 mul.lo.s64 %rd20, %rd20, %rd5;\n"
    "  @!%p9 shl.b64 %rd20, %rd20, 2;\n"
    "  @!%p9 add.s64 %rd19, %rd1, %rd20;\n"
    "  mov.f32 %f0, 0f00000000; mov.s64 %rd21, 0;\n"
    "IF_K:\n"
    "  setp.ge.s64 %p2, %rd21, %rd5; @%p2 bra IF_STORE;\n"
    "  shl.b64 %rd22, %rd21, 2; add.s64 %rd23, %rd18, %rd22; add.s64 %rd24, %rd19, %rd22;\n"
    "  ld.global.f32 %f1, [%rd23]; ld.global.f32 %f2, [%rd24]; mul.rn.f32 %f1, %f1, %f2; add.rn.f32 %f0, %f0, %f1;\n"
    "  add.s64 %rd21, %rd21, 1; bra IF_K;\n"
    "IF_STORE:\n"
    "  shl.b64 %rd13, %rd9, 2; add.s64 %rd13, %rd2, %rd13; st.global.f32 [%rd13], %f0;\n"
    "IF_END: ret;\n"
    "}\n"
    "\n"
    /* 8. alien_pr_interact_bwd: thread per packed output element of [d_dense (B*D) | d_sparse (B*T*D)]. Vector i of */
    /*    batch b starts at dout[b, d] (dense) or 0 and adds g(i, j) * v_j[d] for j != i in ascending j, the exact */
    /*    per-element order of rt_op_interact_dot_bwd, so the result is bit-identical. */
    ".visible .entry alien_pr_interact_bwd(\n"
    "  .param .u64 p_dout, .param .u64 p_dense, .param .u64 p_sparse, .param .u64 p_out, .param .s64 p_B, .param .s64 p_T, .param .s64 p_D\n"
    ") {\n"
    "  .reg .pred %p<12>; .reg .b32 %r<8>; .reg .b64 %rd<40>; .reg .f32 %f<6>;\n"
    "  ld.param.u64 %rd0, [p_dout]; ld.param.u64 %rd1, [p_dense]; ld.param.u64 %rd2, [p_sparse]; ld.param.u64 %rd3, [p_out];\n"
    "  ld.param.s64 %rd4, [p_B]; ld.param.s64 %rd5, [p_T]; ld.param.s64 %rd6, [p_D];\n"
    "  add.s64 %rd7, %rd5, 1;\n"
    "  mul.lo.s64 %rd8, %rd5, %rd7; shr.s64 %rd8, %rd8, 1; add.s64 %rd8, %rd8, %rd6;\n"
    "  mul.lo.s64 %rd9, %rd4, %rd6;\n"
    "  mul.lo.s64 %rd10, %rd5, %rd6;\n"
    "  mul.lo.s64 %rd11, %rd4, %rd10; add.s64 %rd11, %rd11, %rd9;\n"
    "  mov.u32 %r0, %ctaid.x; mov.u32 %r1, %ntid.x; mov.u32 %r2, %tid.x;\n"
    "  mul.wide.u32 %rd12, %r0, %r1; cvt.u64.u32 %rd13, %r2; add.s64 %rd12, %rd12, %rd13;\n"
    "  setp.ge.s64 %p0, %rd12, %rd11; @%p0 bra IB_END;\n"
    "  setp.lt.s64 %p1, %rd12, %rd9; @!%p1 bra IB_SP;\n"
    "  div.s64 %rd13, %rd12, %rd6; mul.lo.s64 %rd14, %rd13, %rd6; sub.s64 %rd14, %rd12, %rd14; mov.s64 %rd15, 0;\n"
    "  bra IB_GO;\n"
    "IB_SP:\n"
    "  sub.s64 %rd16, %rd12, %rd9; div.s64 %rd13, %rd16, %rd10; mul.lo.s64 %rd17, %rd13, %rd10; sub.s64 %rd16, %rd16, %rd17;\n"
    "  div.s64 %rd15, %rd16, %rd6; mul.lo.s64 %rd17, %rd15, %rd6; sub.s64 %rd14, %rd16, %rd17; add.s64 %rd15, %rd15, 1;\n"
    "IB_GO:\n"
    "  mul.lo.s64 %rd18, %rd13, %rd8; shl.b64 %rd18, %rd18, 2; add.s64 %rd18, %rd0, %rd18;\n"
    "  shl.b64 %rd19, %rd14, 2;\n"
    "  mov.f32 %f0, 0f00000000;\n"
    "  setp.eq.s64 %p2, %rd15, 0;\n"
    "  @%p2 add.s64 %rd20, %rd18, %rd19;\n"
    "  @%p2 ld.global.f32 %f0, [%rd20];\n"
    "  shl.b64 %rd21, %rd6, 2; add.s64 %rd21, %rd18, %rd21;\n"
    "  mov.s64 %rd22, 0;\n"
    "IB_J:\n"
    "  setp.ge.s64 %p3, %rd22, %rd7; @%p3 bra IB_STORE;\n"
    "  setp.eq.s64 %p3, %rd22, %rd15; @%p3 bra IB_JNEXT;\n"
    "  min.s64 %rd23, %rd22, %rd15; max.s64 %rd24, %rd22, %rd15;\n"
    "  mul.lo.s64 %rd25, %rd23, %rd7; add.s64 %rd26, %rd23, 1; mul.lo.s64 %rd26, %rd26, %rd23; shr.s64 %rd26, %rd26, 1;\n"
    "  sub.s64 %rd25, %rd25, %rd26; add.s64 %rd25, %rd25, %rd24; sub.s64 %rd25, %rd25, %rd23; sub.s64 %rd25, %rd25, 1;\n"
    "  shl.b64 %rd25, %rd25, 2; add.s64 %rd25, %rd21, %rd25; ld.global.f32 %f1, [%rd25];\n"
    "  setp.eq.s64 %p9, %rd22, 0;\n"
    "  @%p9 mul.lo.s64 %rd28, %rd13, %rd6;\n"
    "  @%p9 shl.b64 %rd28, %rd28, 2;\n"
    "  @%p9 add.s64 %rd27, %rd1, %rd28;\n"
    "  @!%p9 mad.lo.s64 %rd28, %rd13, %rd5, %rd22;\n"
    "  @!%p9 sub.s64 %rd28, %rd28, 1;\n"
    "  @!%p9 mul.lo.s64 %rd28, %rd28, %rd6;\n"
    "  @!%p9 shl.b64 %rd28, %rd28, 2;\n"
    "  @!%p9 add.s64 %rd27, %rd2, %rd28;\n"
    "  add.s64 %rd27, %rd27, %rd19; ld.global.f32 %f2, [%rd27];\n"
    "  mul.rn.f32 %f1, %f1, %f2; add.rn.f32 %f0, %f0, %f1;\n"
    "IB_JNEXT:\n"
    "  add.s64 %rd22, %rd22, 1; bra IB_J;\n"
    "IB_STORE:\n"
    "  shl.b64 %rd29, %rd12, 2; add.s64 %rd29, %rd3, %rd29; st.global.f32 [%rd29], %f0;\n"
    "IB_END: ret;\n"
    "}\n"
    "\n"
    /* 9. alien_pr_gemm_epi: fused GEMM epilogue over the cuBLAS result C[M, N] (in place, 64-bit grid-stride), or with */
    /*    p_a != 0 the whole K = 1 GEMM: C[i, j] = A[i] * B[j] computed here (rank-1 updates skip cuBLAS): */
    /*    act 6 (relu_bwd): C = res <= 0 ? 0 : C; else C = act((C + bias[j]) + res[i, j]) for act none / relu / */
    /*    silu / gelu (erf, A&S 7.1.26) / gelu_tanh / sigmoid (0..5), with NaN passing through relu. */
    ".visible .entry alien_pr_gemm_epi(\n"
    "  .param .u64 p_c, .param .u64 p_bias, .param .u64 p_res, .param .s64 p_M, .param .s64 p_N, .param .s32 p_act,\n"
    "  .param .u64 p_a, .param .u64 p_b\n"
    ") {\n"
    "  .reg .pred %p<12>; .reg .b32 %r<12>; .reg .b64 %rd<20>; .reg .f32 %f<24>;\n"
    "  ld.param.u64 %rd0, [p_c]; ld.param.u64 %rd1, [p_bias]; ld.param.u64 %rd2, [p_res];\n"
    "  ld.param.s64 %rd3, [p_M]; ld.param.s64 %rd4, [p_N]; ld.param.s32 %r0, [p_act];\n"
    "  ld.param.u64 %rd14, [p_a]; ld.param.u64 %rd15, [p_b]; setp.ne.u64 %p8, %rd14, 0;\n"
    "  mul.lo.s64 %rd5, %rd3, %rd4;\n"
    "  mov.u32 %r1, %ctaid.x; mov.u32 %r2, %ntid.x; mov.u32 %r3, %tid.x;\n"
    "  mul.wide.u32 %rd6, %r1, %r2; cvt.u64.u32 %rd7, %r3; add.s64 %rd6, %rd6, %rd7;\n"
    "  mov.u32 %r4, %nctaid.x; mul.wide.u32 %rd8, %r4, %r2;\n"
    "  setp.ne.u64 %p1, %rd1, 0; setp.ne.u64 %p2, %rd2, 0;\n"
    "GE_LOOP:\n"
    "  setp.ge.s64 %p0, %rd6, %rd5; @%p0 bra GE_END;\n"
    "  shl.b64 %rd9, %rd6, 2; add.s64 %rd10, %rd0, %rd9;\n"
    "  @%p8 bra GE_K1;\n"
    "  ld.global.f32 %f0, [%rd10]; bra GE_HAVE;\n"
    "GE_K1:\n"
    "  div.s64 %rd16, %rd6, %rd4; mul.lo.s64 %rd17, %rd16, %rd4; sub.s64 %rd17, %rd6, %rd17;\n"
    "  shl.b64 %rd16, %rd16, 2; add.s64 %rd16, %rd14, %rd16; ld.global.f32 %f10, [%rd16];\n"
    "  shl.b64 %rd17, %rd17, 2; add.s64 %rd17, %rd15, %rd17; ld.global.f32 %f11, [%rd17];\n"
    "  mul.rn.f32 %f0, %f10, %f11;\n"
    "GE_HAVE:\n"
    "  setp.ne.s32 %p3, %r0, 6; @%p3 bra GE_FWD;\n"
    "  add.s64 %rd11, %rd2, %rd9; ld.global.f32 %f1, [%rd11]; setp.le.f32 %p4, %f1, 0f00000000;\n"
    "  @%p4 mov.f32 %f0, 0f00000000; bra GE_ST;\n"
    "GE_FWD:\n"
    "  @!%p1 bra GE_RES;\n"
    "  rem.s64 %rd12, %rd6, %rd4; shl.b64 %rd12, %rd12, 2; add.s64 %rd12, %rd1, %rd12; ld.global.f32 %f1, [%rd12]; add.rn.f32 %f0, %f0, %f1;\n"
    "GE_RES:\n"
    "  @!%p2 bra GE_ACT;\n"
    "  add.s64 %rd11, %rd2, %rd9; ld.global.f32 %f1, [%rd11]; add.rn.f32 %f0, %f0, %f1;\n"
    "GE_ACT:\n"
    "  setp.eq.s32 %p3, %r0, 0; @%p3 bra GE_ST;\n"
    "  setp.eq.s32 %p3, %r0, 1; @!%p3 bra GE_NOT_RELU;\n"
    "  setp.gtu.f32 %p4, %f0, 0f00000000; selp.f32 %f0, %f0, 0f00000000, %p4; bra GE_ST;\n"
    "GE_NOT_RELU:\n"
    "  setp.eq.s32 %p3, %r0, 2; setp.eq.s32 %p5, %r0, 5; or.pred %p3, %p3, %p5; @!%p3 bra GE_NOT_SIG;\n"
    "  neg.f32 %f2, %f0;\n"
    "  mul.rn.f32 %f4, %f2, 0f3FB8AA3B; ex2.approx.ftz.f32 %f3, %f4;\n"
    "  add.rn.f32 %f3, %f3, 0f3F800000; rcp.rn.f32 %f3, %f3;\n"
    "  @%p5 mov.f32 %f0, %f3;\n"
    "  @!%p5 mul.rn.f32 %f0, %f0, %f3;\n"
    "  bra GE_ST;\n"
    "GE_NOT_SIG:\n"
    "  setp.eq.s32 %p3, %r0, 3; @!%p3 bra GE_TANH;\n"
    "  mul.rn.f32 %f2, %f0, 0f3F3504F3; abs.f32 %f3, %f2;\n"
    "  fma.rn.f32 %f4, %f3, 0f3EA7BA05, 0f3F800000; rcp.rn.f32 %f4, %f4;\n"
    "  fma.rn.f32 %f5, %f4, 0f3F87DC22, 0fBFBA00E3;\n"
    "  fma.rn.f32 %f5, %f5, %f4, 0f3FB5F0E3;\n"
    "  fma.rn.f32 %f5, %f5, %f4, 0fBE91A98E;\n"
    "  fma.rn.f32 %f5, %f5, %f4, 0f3E827906;\n"
    "  mul.rn.f32 %f5, %f5, %f4;\n"
    "  mul.rn.f32 %f6, %f3, %f3; neg.f32 %f6, %f6;\n"
    "  mul.rn.f32 %f8, %f6, 0f3FB8AA3B; ex2.approx.ftz.f32 %f7, %f8;\n"
    "  mul.rn.f32 %f5, %f5, %f7; sub.rn.f32 %f5, 0f3F800000, %f5;\n"
    "  setp.lt.f32 %p6, %f2, 0f00000000; @%p6 neg.f32 %f5, %f5;\n"
    "  add.rn.f32 %f5, %f5, 0f3F800000; mul.rn.f32 %f9, %f0, 0f3F000000; mul.rn.f32 %f0, %f9, %f5;\n"
    "  bra GE_ST;\n"
    "GE_TANH:\n"
    "  setp.eq.s32 %p3, %r0, 4; @!%p3 bra GE_ST;\n"
    "  abs.f32 %f2, %f0; setp.gt.f32 %p6, %f2, 0f41200000; @!%p6 bra GE_TANH_POLY;\n"
    "  setp.lt.f32 %p7, %f0, 0f00000000; @%p7 mov.f32 %f0, 0f80000000; bra GE_ST;\n"
    "GE_TANH_POLY:\n"
    "  mul.rn.f32 %f3, %f0, %f0; mul.rn.f32 %f3, %f3, %f0; mul.rn.f32 %f3, %f3, 0f3D372713; add.rn.f32 %f3, %f3, %f0;\n"
    "  mul.rn.f32 %f3, %f3, 0f3F4C422A;\n"
    "  abs.f32 %f4, %f3; add.rn.f32 %f4, %f4, %f4;\n"
    "  mul.rn.f32 %f6, %f4, 0f3FB8AA3B; ex2.approx.ftz.f32 %f5, %f6;\n"
    "  add.rn.f32 %f5, %f5, 0f3F800000; rcp.rn.f32 %f5, %f5; add.rn.f32 %f5, %f5, %f5; sub.rn.f32 %f5, 0f3F800000, %f5;\n"
    "  setp.lt.f32 %p7, %f3, 0f00000000; @%p7 neg.f32 %f5, %f5;\n"
    "  add.rn.f32 %f5, %f5, 0f3F800000; mul.rn.f32 %f9, %f0, 0f3F000000; mul.rn.f32 %f0, %f9, %f5;\n"
    "GE_ST:\n"
    "  st.global.f32 [%rd10], %f0;\n"
    "  add.s64 %rd6, %rd6, %rd8; bra GE_LOOP;\n"
    "GE_END: ret;\n"
    "}\n"
    "\n"
    /* 10. alien_pr_p2j_bsearch: device-side padded [B, max_len, D] -> jagged [L, D] for 4- or 8-byte elements. */
    /*     One warp per jagged row l (8 rows per 256-thread block): the warp binary-searches offsets[0..B] for the */
    /*     sequence b holding l (no host batch_id, no DtoH: CUDA-Graph-capturable), then copies the row with */
    /*     coalesced lanes; rows outside [off[b], off[b+1]) or with j >= max_len store 0. */
    ".visible .entry alien_pr_p2j_bsearch(\n"
    "  .param .u64 p_pad, .param .u64 p_off, .param .u64 p_out, .param .s64 p_D, .param .s64 p_L, .param .s64 p_B,\n"
    "  .param .s64 p_max_len, .param .s32 p_off64, .param .s32 p_esz8\n"
    ") {\n"
    "  .reg .pred %p<12>; .reg .b32 %r<12>; .reg .b64 %rd<32>;\n"
    "  ld.param.u64 %rd0, [p_pad]; ld.param.u64 %rd1, [p_off]; ld.param.u64 %rd2, [p_out];\n"
    "  ld.param.s64 %rd3, [p_D]; ld.param.s64 %rd4, [p_L]; ld.param.s64 %rd5, [p_B]; ld.param.s64 %rd6, [p_max_len];\n"
    "  ld.param.s32 %r0, [p_off64]; ld.param.s32 %r1, [p_esz8]; setp.ne.s32 %p1, %r0, 0; setp.ne.s32 %p2, %r1, 0;\n"
    "  mov.u32 %r2, %ctaid.x; mov.u32 %r3, %tid.x; mov.u32 %r4, %ntid.x; shr.u32 %r5, %r4, 5; shr.u32 %r6, %r3, 5;\n"
    "  and.b32 %r7, %r3, 31; mul.wide.u32 %rd9, %r2, %r5; cvt.u64.u32 %rd8, %r6; add.s64 %rd9, %rd9, %rd8;\n"
    "  setp.ge.s64 %p0, %rd9, %rd4; @%p0 bra PJ_END;\n"
    "  mov.s64 %rd11, 0; add.s64 %rd12, %rd5, 1;\n"
    "PJ_BS:\n"
    "  setp.ge.s64 %p3, %rd11, %rd12; @%p3 bra PJ_BS_DONE;\n"
    "  add.s64 %rd13, %rd11, %rd12; shr.s64 %rd13, %rd13, 1;\n"
    "  @%p1 shl.b64 %rd15, %rd13, 3;\n"
    "  @!%p1 shl.b64 %rd15, %rd13, 2;\n"
    "  add.s64 %rd15, %rd1, %rd15;\n"
    "  @%p1 ld.global.s64 %rd14, [%rd15];\n"
    "  @!%p1 ld.global.s32 %r8, [%rd15];\n"
    "  @!%p1 cvt.s64.s32 %rd14, %r8;\n"
    "  setp.gt.s64 %p4, %rd14, %rd9;\n"
    "  @%p4 mov.s64 %rd12, %rd13;\n"
    "  @!%p4 add.s64 %rd11, %rd13, 1;\n"
    "  bra PJ_BS;\n"
    "PJ_BS_DONE:\n"
    "  sub.s64 %rd17, %rd11, 1; mov.pred %p5, 0;\n"
    "  setp.lt.s64 %p3, %rd17, 0; setp.ge.s64 %p4, %rd17, %rd5; or.pred %p3, %p3, %p4; @%p3 bra PJ_COPY;\n"
    "  @%p1 shl.b64 %rd15, %rd17, 3;\n"
    "  @!%p1 shl.b64 %rd15, %rd17, 2;\n"
    "  add.s64 %rd15, %rd1, %rd15;\n"
    "  @%p1 ld.global.s64 %rd18, [%rd15];\n"
    "  @!%p1 ld.global.s32 %r8, [%rd15];\n"
    "  @!%p1 cvt.s64.s32 %rd18, %r8;\n"
    "  add.s64 %rd19, %rd17, 1;\n"
    "  @%p1 shl.b64 %rd15, %rd19, 3;\n"
    "  @!%p1 shl.b64 %rd15, %rd19, 2;\n"
    "  add.s64 %rd15, %rd1, %rd15;\n"
    "  @%p1 ld.global.s64 %rd20, [%rd15];\n"
    "  @!%p1 ld.global.s32 %r8, [%rd15];\n"
    "  @!%p1 cvt.s64.s32 %rd20, %r8;\n"
    "  sub.s64 %rd21, %rd9, %rd18;\n"
    "  setp.ge.s64 %p3, %rd9, %rd18; setp.lt.s64 %p4, %rd9, %rd20; and.pred %p5, %p3, %p4;\n"
    "  setp.lt.s64 %p4, %rd21, %rd6; and.pred %p5, %p5, %p4;\n"
    "PJ_COPY:\n"
    "  mad.lo.s64 %rd22, %rd17, %rd6, %rd21; mul.lo.s64 %rd22, %rd22, %rd3;\n"
    "  mul.lo.s64 %rd23, %rd9, %rd3; cvt.u64.u32 %rd24, %r7;\n"
    "PJ_D:\n"
    "  setp.ge.s64 %p3, %rd24, %rd3; @%p3 bra PJ_END;\n"
    "  mov.b64 %rd16, 0;\n"
    "  add.s64 %rd25, %rd22, %rd24;\n"
    "  @%p2 shl.b64 %rd25, %rd25, 3;\n"
    "  @!%p2 shl.b64 %rd25, %rd25, 2;\n"
    "  add.s64 %rd25, %rd0, %rd25;\n"
    "  and.pred %p6, %p5, %p2; and.pred %p7, %p5, !%p2;\n"
    "  @%p6 ld.global.b64 %rd16, [%rd25];\n"
    "  @%p7 ld.global.b32 %r9, [%rd25];\n"
    "  @%p7 cvt.u64.u32 %rd16, %r9;\n"
    "  add.s64 %rd26, %rd23, %rd24;\n"
    "  @%p2 shl.b64 %rd26, %rd26, 3;\n"
    "  @!%p2 shl.b64 %rd26, %rd26, 2;\n"
    "  add.s64 %rd26, %rd2, %rd26;\n"
    "  @%p2 st.global.b64 [%rd26], %rd16;\n"
    "  cvt.u32.u64 %r10, %rd16;\n"
    "  @!%p2 st.global.b32 [%rd26], %r10;\n"
    "  add.s64 %rd24, %rd24, 32; bra PJ_D;\n"
    "PJ_END: ret;\n"
    "}\n"
    "\n"
    ".extern .shared .align 16 .b8 smem_pr[];\n"
    "\n"
    /* 11. alien_pr_hstu_fwd: jagged Flash-HSTU forward. Grid = (q tiles, H, B); block = KS key splits x QB query rows */
    /*     x G lanes (G = ceil(D / 16) rounded to a power of 2, 16 columns per lane, QB = 32, or 16 at G = 16, KS * QB * G */
    /*     = 256). K / V tiles of QB keys are staged in dynamic shared memory; split s takes keys s, s + KS, ... four */
    /*     at a time, and the split partials are summed in split order. O[i] = sum_j SiLU(scale * q_i . k_j + bias) * */
    /*     norm * v_j over j <= i (causal) or j < L_b; rel ([bias_H, 2 max_S - 1]) or dense ([Bb, Hb, max_S, max_S]) */
    /*     bias; f32 or bf16 Q / K / V / O (bf16 W rounded before W * V). Offsets are read on the device only. */
    ".visible .entry alien_pr_hstu_fwd(\n"
    "  .param .u64 p_q, .param .u64 p_k, .param .u64 p_v, .param .u64 p_off, .param .u64 p_bias, .param .u64 p_out,\n"
    "  .param .u64 p_do, .param .u64 p_dbias, .param .s64 p_totL,\n"
    "  .param .s32 p_H, .param .s32 p_D, .param .s32 p_maxS, .param .s32 p_bmode, .param .s32 p_biasH,\n"
    "  .param .s32 p_dBb, .param .s32 p_dHb, .param .s32 p_norm, .param .s32 p_causal, .param .s32 p_bf16,\n"
    "  .param .s32 p_off64, .param .s32 p_lgG, .param .s32 p_smdb, .param .f32 p_scale\n"
    ") .maxntid 256, 1, 1 .minnctapersm 1 {\n"
    "  .reg .pred %p<32>; .reg .b32 %r<64>; .reg .b64 %rd<48>; .reg .f32 %f<32>; .reg .b16 %h<4>; .reg .b32 %u<8>;\n"
    "  .reg .f32 %a<16>; .reg .f32 %b<16>; .reg .f32 %c<16>; .reg .f32 %t<16>;\n"
    "  .reg .f32 %kv<16>; .reg .f32 %sc<1>; .reg .f32 %st<1>; .reg .f32 %wc<1>;\n"
    "  ld.param.u64 %rd0, [p_q]; ld.param.u64 %rd1, [p_k]; ld.param.u64 %rd2, [p_v]; ld.param.u64 %rd3, [p_off];\n"
    "  ld.param.u64 %rd4, [p_bias]; ld.param.u64 %rd5, [p_out]; ld.param.u64 %rd40, [p_do]; ld.param.u64 %rd41, [p_dbias];\n"
    "  ld.param.s64 %rd6, [p_totL];\n"
    "  ld.param.s32 %r0, [p_H]; ld.param.s32 %r1, [p_D]; ld.param.s32 %r2, [p_maxS]; ld.param.s32 %r3, [p_bmode];\n"
    "  ld.param.s32 %r4, [p_biasH]; ld.param.s32 %r5, [p_dBb]; ld.param.s32 %r6, [p_dHb]; ld.param.s32 %r7, [p_norm];\n"
    "  ld.param.s32 %r8, [p_causal]; ld.param.s32 %r9, [p_bf16]; ld.param.s32 %r10, [p_off64]; ld.param.s32 %r11, [p_lgG];\n"
    "  ld.param.s32 %r30, [p_smdb]; ld.param.f32 %f0, [p_scale];\n"
    "  mov.u32 %r12, %tid.x; mov.u32 %r13, %ctaid.y; mov.u32 %r14, %ctaid.z; mov.u32 %r15, %ntid.x;\n"
    "  mov.u32 %r16, 1; shl.b32 %r16, %r16, %r11; sub.u32 %r18, %r16, 1; and.b32 %r18, %r12, %r18;\n"
    "  setp.eq.s32 %p25, %r11, 4; selp.b32 %r44, 4, 5, %p25; mov.u32 %r19, 1; shl.b32 %r19, %r19, %r44;\n"
    "  shr.u32 %r17, %r12, %r11; sub.u32 %r45, %r19, 1; and.b32 %r17, %r17, %r45;\n"
    "  add.u32 %r45, %r11, %r44; shr.u32 %r40, %r12, %r45; shr.u32 %r41, %r15, %r45;\n"
    "  setp.eq.u32 %p24, %r40, 0; setp.gt.u32 %p26, %r41, 1;\n"
    "  setp.ne.s32 %p1, %r9, 0; setp.ne.s32 %p2, %r10, 0; setp.ne.s32 %p3, %r8, 0;\n"
    "  and.b32 %r20, %r1, 3; setp.eq.s32 %p4, %r20, 0;\n"
    "  setp.ge.s32 %p5, %r11, 1; setp.ge.s32 %p6, %r11, 2; setp.ge.s32 %p7, %r11, 3; setp.ge.s32 %p8, %r11, 4;\n"
    "  mov.b16 %h2, 0;\n"
    "  cvt.u64.u32 %rd7, %r14;\n"
    "  @%p2 shl.b64 %rd9, %rd7, 3;\n"
    "  @!%p2 shl.b64 %rd9, %rd7, 2;\n"
    "  add.s64 %rd9, %rd3, %rd9;\n"
    "  @%p2 ld.global.s64 %rd8, [%rd9];\n"
    "  @!%p2 ld.global.s32 %r20, [%rd9];\n"
    "  @!%p2 cvt.s64.s32 %rd8, %r20;\n"
    "  add.s64 %rd9, %rd7, 1;\n"
    "  @%p2 shl.b64 %rd11, %rd9, 3;\n"
    "  @!%p2 shl.b64 %rd11, %rd9, 2;\n"
    "  add.s64 %rd11, %rd3, %rd11;\n"
    "  @%p2 ld.global.s64 %rd10, [%rd11];\n"
    "  @!%p2 ld.global.s32 %r20, [%rd11];\n"
    "  @!%p2 cvt.s64.s32 %rd10, %r20;\n"
    "  sub.s64 %rd11, %rd10, %rd8;\n"
    "  setp.lt.s64 %p12, %rd8, 0; setp.lt.s64 %p13, %rd10, %rd8; or.pred %p12, %p12, %p13;\n"
    "  setp.gt.s64 %p13, %rd10, %rd6; or.pred %p12, %p12, %p13;\n"
    "  cvt.s64.s32 %rd9, %r2; setp.gt.s64 %p13, %rd11, %rd9; setp.ne.s32 %p14, %r3, 0; and.pred %p13, %p13, %p14; or.pred %p12, %p12, %p13;\n"
    "  @%p12 bra HF_END;\n"
    "  mul.wide.s32 %rd12, %r0, %r1;\n"
    "  selp.b32 %r20, 1, 2, %p1;\n"
    "  mov.f32 %f1, 0f3F800000;\n"
    "  setp.eq.s32 %p12, %r7, 0; @!%p12 bra HF_NM1;\n"
    "  cvt.rn.f32.s32 %f2, %r2; setp.gt.s32 %p13, %r2, 0; div.rn.f32 %f1, 0f3F800000, %f2; @!%p13 mov.f32 %f1, 0f00000000;\n"
    "  bra HF_NMD;\n"
    "HF_NM1:\n"
    "  setp.eq.s32 %p12, %r7, 1; @!%p12 bra HF_NMD;\n"
    "  cvt.rn.f32.s64 %f2, %rd11; setp.gt.s64 %p13, %rd11, 0; div.rn.f32 %f1, 0f3F800000, %f2; @!%p13 mov.f32 %f1, 0f00000000;\n"
    "HF_NMD:\n"
    "  mov.u64 %rd13, 0; mov.u64 %rd42, 0;\n"
    "  cvt.s64.s32 %rd14, %r2;\n"
    "  setp.eq.s32 %p12, %r3, 1; @!%p12 bra HF_BD;\n"
    "  setp.eq.s32 %p13, %r4, 1; selp.b32 %r21, 0, %r13, %p13; cvt.s64.s32 %rd15, %r21;\n"
    "  shl.b64 %rd16, %rd14, 1; sub.s64 %rd16, %rd16, 1;\n"
    "  mul.lo.s64 %rd15, %rd15, %rd16; shl.b64 %rd15, %rd15, 2; add.s64 %rd13, %rd4, %rd15; add.s64 %rd42, %rd41, %rd15;\n"
    "  bra HF_BOK;\n"
    "HF_BD:\n"
    "  setp.eq.s32 %p12, %r3, 2; @!%p12 bra HF_BOK;\n"
    "  setp.ne.s32 %p13, %r6, 0; selp.b32 %r21, %r0, 1, %p13; selp.b32 %r23, %r13, 0, %p13;\n"
    "  setp.ne.s32 %p14, %r5, 0; selp.b32 %r24, %r14, 0, %p14;\n"
    /* Dense bias block b * H + h in 64 bits: B * H can exceed INT32_MAX. */
    "  mul.wide.u32 %rd15, %r24, %r21; cvt.u64.u32 %rd16, %r23; add.u64 %rd15, %rd15, %rd16;\n"
    "  mul.lo.s64 %rd16, %rd14, %rd14; mul.lo.s64 %rd15, %rd15, %rd16; shl.b64 %rd15, %rd15, 2;\n"
    "  add.s64 %rd13, %rd4, %rd15; add.s64 %rd42, %rd41, %rd15;\n"
    "HF_BOK:\n"
    "  shl.b32 %r52, %r18, 2; shl.b32 %r58, %r16, 2;\n"
    "  add.u32 %r53, %r52, %r58; add.u32 %r54, %r53, %r58; add.u32 %r55, %r54, %r58;\n"
    "  setp.lt.u32 %p28, %r52, %r1; setp.lt.u32 %p29, %r53, %r1; setp.lt.u32 %p30, %r54, %r1; setp.lt.u32 %p31, %r55, %r1;\n"
    "  mul.wide.s32 %rd14, %r13, %r1;\n"
    "  mov.u32 %r23, smem_pr; shl.b32 %r24, %r16, 6; shl.b32 %r25, %r18, 4; shl.b32 %r51, %r16, 4;\n"
    "  mul.lo.u32 %r26, %r19, %r24; add.u32 %r26, %r23, %r26;\n"
    "  mad.lo.u32 %r27, %r17, %r24, %r25;\n"
    "  mul.lo.u32 %r42, %r19, %r24; shl.b32 %r42, %r42, 1; add.u32 %r42, %r23, %r42;\n"
    "  mul.lo.u32 %r46, %r19, %r24; mul.lo.u32 %r43, %r40, %r46; add.u32 %r43, %r43, %r27; add.u32 %r43, %r42, %r43;\n"
    "  cvt.u64.u32 %rd16, %r19;\n"
    "  mov.u32 %r28, %ctaid.x; mul.wide.u32 %rd17, %r28, %r19;\n"
    "  mov.u32 %r28, %nctaid.x; mul.wide.u32 %rd18, %r28, %r19;\n"
    "HF_QT:\n"
    "  setp.ge.s64 %p12, %rd17, %rd11; @%p12 bra HF_END;\n"
    "  cvt.u64.u32 %rd19, %r17; add.s64 %rd19, %rd17, %rd19; setp.lt.s64 %p9, %rd19, %rd11;\n"
    "  add.s64 %rd21, %rd8, %rd19; mad.lo.s64 %rd21, %rd21, %rd12, %rd14; shl.b64 %rd21, %rd21, %r20; add.s64 %rd20, %rd0, %rd21;\n"
    "  mov.f32 %a0, 0f00000000; mov.f32 %a1, 0f00000000; mov.f32 %a2, 0f00000000; mov.f32 %a3, 0f00000000;\n"
    "  mov.f32 %a4, 0f00000000; mov.f32 %a5, 0f00000000; mov.f32 %a6, 0f00000000; mov.f32 %a7, 0f00000000;\n"
    "  mov.f32 %a8, 0f00000000; mov.f32 %a9, 0f00000000; mov.f32 %a10, 0f00000000; mov.f32 %a11, 0f00000000;\n"
    "  mov.f32 %a12, 0f00000000; mov.f32 %a13, 0f00000000; mov.f32 %a14, 0f00000000; mov.f32 %a15, 0f00000000;\n"
    "  @!%p9 bra HF_LQ_D;\n"
    "  @%p1 bra HF_LQ_BF;\n"
    "  @!%p4 bra HF_LQ_FS;\n"
    "  @!%p28 bra HF_LQ_V0;\n"
    "  mul.wide.u32 %rd43, %r52, 4; add.s64 %rd43, %rd20, %rd43;\n"
    "  ld.global.v4.f32 {%a0, %a1, %a2, %a3}, [%rd43];\n"
    "HF_LQ_V0:\n"
    "  @!%p29 bra HF_LQ_V1;\n"
    "  mul.wide.u32 %rd43, %r53, 4; add.s64 %rd43, %rd20, %rd43;\n"
    "  ld.global.v4.f32 {%a4, %a5, %a6, %a7}, [%rd43];\n"
    "HF_LQ_V1:\n"
    "  @!%p30 bra HF_LQ_V2;\n"
    "  mul.wide.u32 %rd43, %r54, 4; add.s64 %rd43, %rd20, %rd43;\n"
    "  ld.global.v4.f32 {%a8, %a9, %a10, %a11}, [%rd43];\n"
    "HF_LQ_V2:\n"
    "  @!%p31 bra HF_LQ_V3;\n"
    "  mul.wide.u32 %rd43, %r55, 4; add.s64 %rd43, %rd20, %rd43;\n"
    "  ld.global.v4.f32 {%a12, %a13, %a14, %a15}, [%rd43];\n"
    "HF_LQ_V3:\n"
    "  bra HF_LQ_D;\n"
    "HF_LQ_FS:\n"
    "  mul.wide.u32 %rd43, %r52, 4; add.s64 %rd43, %rd20, %rd43;\n"
    "  add.u32 %r56, %r52, 0; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %a0, [%rd43+0];\n"
    "  add.u32 %r56, %r52, 1; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %a1, [%rd43+4];\n"
    "  add.u32 %r56, %r52, 2; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %a2, [%rd43+8];\n"
    "  add.u32 %r56, %r52, 3; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %a3, [%rd43+12];\n"
    "  mul.wide.u32 %rd43, %r53, 4; add.s64 %rd43, %rd20, %rd43;\n"
    "  add.u32 %r56, %r53, 0; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %a4, [%rd43+0];\n"
    "  add.u32 %r56, %r53, 1; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %a5, [%rd43+4];\n"
    "  add.u32 %r56, %r53, 2; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %a6, [%rd43+8];\n"
    "  add.u32 %r56, %r53, 3; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %a7, [%rd43+12];\n"
    "  mul.wide.u32 %rd43, %r54, 4; add.s64 %rd43, %rd20, %rd43;\n"
    "  add.u32 %r56, %r54, 0; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %a8, [%rd43+0];\n"
    "  add.u32 %r56, %r54, 1; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %a9, [%rd43+4];\n"
    "  add.u32 %r56, %r54, 2; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %a10, [%rd43+8];\n"
    "  add.u32 %r56, %r54, 3; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %a11, [%rd43+12];\n"
    "  mul.wide.u32 %rd43, %r55, 4; add.s64 %rd43, %rd20, %rd43;\n"
    "  add.u32 %r56, %r55, 0; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %a12, [%rd43+0];\n"
    "  add.u32 %r56, %r55, 1; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %a13, [%rd43+4];\n"
    "  add.u32 %r56, %r55, 2; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %a14, [%rd43+8];\n"
    "  add.u32 %r56, %r55, 3; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %a15, [%rd43+12];\n"
    "  bra HF_LQ_D;\n"
    "HF_LQ_BF:\n"
    "  @!%p4 bra HF_LQ_BS;\n"
    "  @!%p28 bra HF_LQ_W0;\n"
    "  mul.wide.u32 %rd43, %r52, 2; add.s64 %rd43, %rd20, %rd43;\n"
    "  ld.global.v2.b32 {%u0, %u1}, [%rd43];\n"
    "  shl.b32 %u4, %u0, 16; and.b32 %u5, %u0, 0xffff0000; mov.b32 %a0, %u4; mov.b32 %a1, %u5;\n"
    "  shl.b32 %u4, %u1, 16; and.b32 %u5, %u1, 0xffff0000; mov.b32 %a2, %u4; mov.b32 %a3, %u5;\n"
    "HF_LQ_W0:\n"
    "  @!%p29 bra HF_LQ_W1;\n"
    "  mul.wide.u32 %rd43, %r53, 2; add.s64 %rd43, %rd20, %rd43;\n"
    "  ld.global.v2.b32 {%u0, %u1}, [%rd43];\n"
    "  shl.b32 %u4, %u0, 16; and.b32 %u5, %u0, 0xffff0000; mov.b32 %a4, %u4; mov.b32 %a5, %u5;\n"
    "  shl.b32 %u4, %u1, 16; and.b32 %u5, %u1, 0xffff0000; mov.b32 %a6, %u4; mov.b32 %a7, %u5;\n"
    "HF_LQ_W1:\n"
    "  @!%p30 bra HF_LQ_W2;\n"
    "  mul.wide.u32 %rd43, %r54, 2; add.s64 %rd43, %rd20, %rd43;\n"
    "  ld.global.v2.b32 {%u0, %u1}, [%rd43];\n"
    "  shl.b32 %u4, %u0, 16; and.b32 %u5, %u0, 0xffff0000; mov.b32 %a8, %u4; mov.b32 %a9, %u5;\n"
    "  shl.b32 %u4, %u1, 16; and.b32 %u5, %u1, 0xffff0000; mov.b32 %a10, %u4; mov.b32 %a11, %u5;\n"
    "HF_LQ_W2:\n"
    "  @!%p31 bra HF_LQ_W3;\n"
    "  mul.wide.u32 %rd43, %r55, 2; add.s64 %rd43, %rd20, %rd43;\n"
    "  ld.global.v2.b32 {%u0, %u1}, [%rd43];\n"
    "  shl.b32 %u4, %u0, 16; and.b32 %u5, %u0, 0xffff0000; mov.b32 %a12, %u4; mov.b32 %a13, %u5;\n"
    "  shl.b32 %u4, %u1, 16; and.b32 %u5, %u1, 0xffff0000; mov.b32 %a14, %u4; mov.b32 %a15, %u5;\n"
    "HF_LQ_W3:\n"
    "  bra HF_LQ_D;\n"
    "HF_LQ_BS:\n"
    "  mul.wide.u32 %rd43, %r52, 2; add.s64 %rd43, %rd20, %rd43;\n"
    "  add.u32 %r56, %r52, 0; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+0]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %a0, %u4;\n"
    "  add.u32 %r56, %r52, 1; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+2]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %a1, %u4;\n"
    "  add.u32 %r56, %r52, 2; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+4]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %a2, %u4;\n"
    "  add.u32 %r56, %r52, 3; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+6]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %a3, %u4;\n"
    "  mul.wide.u32 %rd43, %r53, 2; add.s64 %rd43, %rd20, %rd43;\n"
    "  add.u32 %r56, %r53, 0; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+0]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %a4, %u4;\n"
    "  add.u32 %r56, %r53, 1; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+2]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %a5, %u4;\n"
    "  add.u32 %r56, %r53, 2; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+4]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %a6, %u4;\n"
    "  add.u32 %r56, %r53, 3; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+6]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %a7, %u4;\n"
    "  mul.wide.u32 %rd43, %r54, 2; add.s64 %rd43, %rd20, %rd43;\n"
    "  add.u32 %r56, %r54, 0; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+0]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %a8, %u4;\n"
    "  add.u32 %r56, %r54, 1; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+2]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %a9, %u4;\n"
    "  add.u32 %r56, %r54, 2; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+4]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %a10, %u4;\n"
    "  add.u32 %r56, %r54, 3; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+6]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %a11, %u4;\n"
    "  mul.wide.u32 %rd43, %r55, 2; add.s64 %rd43, %rd20, %rd43;\n"
    "  add.u32 %r56, %r55, 0; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+0]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %a12, %u4;\n"
    "  add.u32 %r56, %r55, 1; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+2]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %a13, %u4;\n"
    "  add.u32 %r56, %r55, 2; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+4]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %a14, %u4;\n"
    "  add.u32 %r56, %r55, 3; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+6]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %a15, %u4;\n"
    "HF_LQ_D:\n"
    "  mov.f32 %c0, 0f00000000; mov.f32 %c1, 0f00000000; mov.f32 %c2, 0f00000000; mov.f32 %c3, 0f00000000;\n"
    "  mov.f32 %c4, 0f00000000; mov.f32 %c5, 0f00000000; mov.f32 %c6, 0f00000000; mov.f32 %c7, 0f00000000;\n"
    "  mov.f32 %c8, 0f00000000; mov.f32 %c9, 0f00000000; mov.f32 %c10, 0f00000000; mov.f32 %c11, 0f00000000;\n"
    "  mov.f32 %c12, 0f00000000; mov.f32 %c13, 0f00000000; mov.f32 %c14, 0f00000000; mov.f32 %c15, 0f00000000;\n"
    "  mov.s64 %rd22, %rd11;\n"
    "  @%p3 add.s64 %rd23, %rd17, %rd16;\n"
    "  @%p3 min.s64 %rd22, %rd22, %rd23;\n"
    "  mov.s64 %rd24, 0;\n"
    "HF_KT:\n"
    "  setp.ge.s64 %p12, %rd24, %rd22; @%p12 bra HF_STORE;\n"
    "  bar.sync 0;\n"
    "  cvt.u64.u32 %rd25, %r17; add.s64 %rd25, %rd24, %rd25; setp.lt.s64 %p10, %rd25, %rd11;\n"
    "  @!%p24 bra HF_LK_SKIP;\n"
    "  add.s64 %rd27, %rd8, %rd25; mad.lo.s64 %rd27, %rd27, %rd12, %rd14; shl.b64 %rd27, %rd27, %r20; add.s64 %rd26, %rd1, %rd27;\n"
    "  mov.f32 %t0, 0f00000000; mov.f32 %t1, 0f00000000; mov.f32 %t2, 0f00000000; mov.f32 %t3, 0f00000000;\n"
    "  mov.f32 %t4, 0f00000000; mov.f32 %t5, 0f00000000; mov.f32 %t6, 0f00000000; mov.f32 %t7, 0f00000000;\n"
    "  mov.f32 %t8, 0f00000000; mov.f32 %t9, 0f00000000; mov.f32 %t10, 0f00000000; mov.f32 %t11, 0f00000000;\n"
    "  mov.f32 %t12, 0f00000000; mov.f32 %t13, 0f00000000; mov.f32 %t14, 0f00000000; mov.f32 %t15, 0f00000000;\n"
    "  @!%p10 bra HF_LK_D;\n"
    "  @%p1 bra HF_LK_BF;\n"
    "  @!%p4 bra HF_LK_FS;\n"
    "  @!%p28 bra HF_LK_V0;\n"
    "  mul.wide.u32 %rd43, %r52, 4; add.s64 %rd43, %rd26, %rd43;\n"
    "  ld.global.v4.f32 {%t0, %t1, %t2, %t3}, [%rd43];\n"
    "HF_LK_V0:\n"
    "  @!%p29 bra HF_LK_V1;\n"
    "  mul.wide.u32 %rd43, %r53, 4; add.s64 %rd43, %rd26, %rd43;\n"
    "  ld.global.v4.f32 {%t4, %t5, %t6, %t7}, [%rd43];\n"
    "HF_LK_V1:\n"
    "  @!%p30 bra HF_LK_V2;\n"
    "  mul.wide.u32 %rd43, %r54, 4; add.s64 %rd43, %rd26, %rd43;\n"
    "  ld.global.v4.f32 {%t8, %t9, %t10, %t11}, [%rd43];\n"
    "HF_LK_V2:\n"
    "  @!%p31 bra HF_LK_V3;\n"
    "  mul.wide.u32 %rd43, %r55, 4; add.s64 %rd43, %rd26, %rd43;\n"
    "  ld.global.v4.f32 {%t12, %t13, %t14, %t15}, [%rd43];\n"
    "HF_LK_V3:\n"
    "  bra HF_LK_D;\n"
    "HF_LK_FS:\n"
    "  mul.wide.u32 %rd43, %r52, 4; add.s64 %rd43, %rd26, %rd43;\n"
    "  add.u32 %r56, %r52, 0; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %t0, [%rd43+0];\n"
    "  add.u32 %r56, %r52, 1; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %t1, [%rd43+4];\n"
    "  add.u32 %r56, %r52, 2; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %t2, [%rd43+8];\n"
    "  add.u32 %r56, %r52, 3; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %t3, [%rd43+12];\n"
    "  mul.wide.u32 %rd43, %r53, 4; add.s64 %rd43, %rd26, %rd43;\n"
    "  add.u32 %r56, %r53, 0; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %t4, [%rd43+0];\n"
    "  add.u32 %r56, %r53, 1; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %t5, [%rd43+4];\n"
    "  add.u32 %r56, %r53, 2; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %t6, [%rd43+8];\n"
    "  add.u32 %r56, %r53, 3; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %t7, [%rd43+12];\n"
    "  mul.wide.u32 %rd43, %r54, 4; add.s64 %rd43, %rd26, %rd43;\n"
    "  add.u32 %r56, %r54, 0; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %t8, [%rd43+0];\n"
    "  add.u32 %r56, %r54, 1; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %t9, [%rd43+4];\n"
    "  add.u32 %r56, %r54, 2; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %t10, [%rd43+8];\n"
    "  add.u32 %r56, %r54, 3; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %t11, [%rd43+12];\n"
    "  mul.wide.u32 %rd43, %r55, 4; add.s64 %rd43, %rd26, %rd43;\n"
    "  add.u32 %r56, %r55, 0; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %t12, [%rd43+0];\n"
    "  add.u32 %r56, %r55, 1; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %t13, [%rd43+4];\n"
    "  add.u32 %r56, %r55, 2; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %t14, [%rd43+8];\n"
    "  add.u32 %r56, %r55, 3; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %t15, [%rd43+12];\n"
    "  bra HF_LK_D;\n"
    "HF_LK_BF:\n"
    "  @!%p4 bra HF_LK_BS;\n"
    "  @!%p28 bra HF_LK_W0;\n"
    "  mul.wide.u32 %rd43, %r52, 2; add.s64 %rd43, %rd26, %rd43;\n"
    "  ld.global.v2.b32 {%u0, %u1}, [%rd43];\n"
    "  shl.b32 %u4, %u0, 16; and.b32 %u5, %u0, 0xffff0000; mov.b32 %t0, %u4; mov.b32 %t1, %u5;\n"
    "  shl.b32 %u4, %u1, 16; and.b32 %u5, %u1, 0xffff0000; mov.b32 %t2, %u4; mov.b32 %t3, %u5;\n"
    "HF_LK_W0:\n"
    "  @!%p29 bra HF_LK_W1;\n"
    "  mul.wide.u32 %rd43, %r53, 2; add.s64 %rd43, %rd26, %rd43;\n"
    "  ld.global.v2.b32 {%u0, %u1}, [%rd43];\n"
    "  shl.b32 %u4, %u0, 16; and.b32 %u5, %u0, 0xffff0000; mov.b32 %t4, %u4; mov.b32 %t5, %u5;\n"
    "  shl.b32 %u4, %u1, 16; and.b32 %u5, %u1, 0xffff0000; mov.b32 %t6, %u4; mov.b32 %t7, %u5;\n"
    "HF_LK_W1:\n"
    "  @!%p30 bra HF_LK_W2;\n"
    "  mul.wide.u32 %rd43, %r54, 2; add.s64 %rd43, %rd26, %rd43;\n"
    "  ld.global.v2.b32 {%u0, %u1}, [%rd43];\n"
    "  shl.b32 %u4, %u0, 16; and.b32 %u5, %u0, 0xffff0000; mov.b32 %t8, %u4; mov.b32 %t9, %u5;\n"
    "  shl.b32 %u4, %u1, 16; and.b32 %u5, %u1, 0xffff0000; mov.b32 %t10, %u4; mov.b32 %t11, %u5;\n"
    "HF_LK_W2:\n"
    "  @!%p31 bra HF_LK_W3;\n"
    "  mul.wide.u32 %rd43, %r55, 2; add.s64 %rd43, %rd26, %rd43;\n"
    "  ld.global.v2.b32 {%u0, %u1}, [%rd43];\n"
    "  shl.b32 %u4, %u0, 16; and.b32 %u5, %u0, 0xffff0000; mov.b32 %t12, %u4; mov.b32 %t13, %u5;\n"
    "  shl.b32 %u4, %u1, 16; and.b32 %u5, %u1, 0xffff0000; mov.b32 %t14, %u4; mov.b32 %t15, %u5;\n"
    "HF_LK_W3:\n"
    "  bra HF_LK_D;\n"
    "HF_LK_BS:\n"
    "  mul.wide.u32 %rd43, %r52, 2; add.s64 %rd43, %rd26, %rd43;\n"
    "  add.u32 %r56, %r52, 0; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+0]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %t0, %u4;\n"
    "  add.u32 %r56, %r52, 1; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+2]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %t1, %u4;\n"
    "  add.u32 %r56, %r52, 2; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+4]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %t2, %u4;\n"
    "  add.u32 %r56, %r52, 3; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+6]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %t3, %u4;\n"
    "  mul.wide.u32 %rd43, %r53, 2; add.s64 %rd43, %rd26, %rd43;\n"
    "  add.u32 %r56, %r53, 0; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+0]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %t4, %u4;\n"
    "  add.u32 %r56, %r53, 1; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+2]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %t5, %u4;\n"
    "  add.u32 %r56, %r53, 2; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+4]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %t6, %u4;\n"
    "  add.u32 %r56, %r53, 3; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+6]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %t7, %u4;\n"
    "  mul.wide.u32 %rd43, %r54, 2; add.s64 %rd43, %rd26, %rd43;\n"
    "  add.u32 %r56, %r54, 0; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+0]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %t8, %u4;\n"
    "  add.u32 %r56, %r54, 1; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+2]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %t9, %u4;\n"
    "  add.u32 %r56, %r54, 2; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+4]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %t10, %u4;\n"
    "  add.u32 %r56, %r54, 3; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+6]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %t11, %u4;\n"
    "  mul.wide.u32 %rd43, %r55, 2; add.s64 %rd43, %rd26, %rd43;\n"
    "  add.u32 %r56, %r55, 0; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+0]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %t12, %u4;\n"
    "  add.u32 %r56, %r55, 1; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+2]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %t13, %u4;\n"
    "  add.u32 %r56, %r55, 2; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+4]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %t14, %u4;\n"
    "  add.u32 %r56, %r55, 3; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+6]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %t15, %u4;\n"
    "HF_LK_D:\n"
    "  add.u32 %r29, %r23, %r27;\n"
    "  mov.u32 %r57, %r29;\n"
    "  st.shared.v4.f32 [%r57], {%t0, %t1, %t2, %t3};\n"
    "  add.u32 %r57, %r57, %r51;\n"
    "  st.shared.v4.f32 [%r57], {%t4, %t5, %t6, %t7};\n"
    "  add.u32 %r57, %r57, %r51;\n"
    "  st.shared.v4.f32 [%r57], {%t8, %t9, %t10, %t11};\n"
    "  add.u32 %r57, %r57, %r51;\n"
    "  st.shared.v4.f32 [%r57], {%t12, %t13, %t14, %t15};\n"
    "HF_LK_SKIP:\n"
    "  @!%p24 bra HF_LV_SKIP;\n"
    "  add.s64 %rd27, %rd8, %rd25; mad.lo.s64 %rd27, %rd27, %rd12, %rd14; shl.b64 %rd27, %rd27, %r20; add.s64 %rd26, %rd2, %rd27;\n"
    "  mov.f32 %t0, 0f00000000; mov.f32 %t1, 0f00000000; mov.f32 %t2, 0f00000000; mov.f32 %t3, 0f00000000;\n"
    "  mov.f32 %t4, 0f00000000; mov.f32 %t5, 0f00000000; mov.f32 %t6, 0f00000000; mov.f32 %t7, 0f00000000;\n"
    "  mov.f32 %t8, 0f00000000; mov.f32 %t9, 0f00000000; mov.f32 %t10, 0f00000000; mov.f32 %t11, 0f00000000;\n"
    "  mov.f32 %t12, 0f00000000; mov.f32 %t13, 0f00000000; mov.f32 %t14, 0f00000000; mov.f32 %t15, 0f00000000;\n"
    "  @!%p10 bra HF_LV_D;\n"
    "  @%p1 bra HF_LV_BF;\n"
    "  @!%p4 bra HF_LV_FS;\n"
    "  @!%p28 bra HF_LV_V0;\n"
    "  mul.wide.u32 %rd43, %r52, 4; add.s64 %rd43, %rd26, %rd43;\n"
    "  ld.global.v4.f32 {%t0, %t1, %t2, %t3}, [%rd43];\n"
    "HF_LV_V0:\n"
    "  @!%p29 bra HF_LV_V1;\n"
    "  mul.wide.u32 %rd43, %r53, 4; add.s64 %rd43, %rd26, %rd43;\n"
    "  ld.global.v4.f32 {%t4, %t5, %t6, %t7}, [%rd43];\n"
    "HF_LV_V1:\n"
    "  @!%p30 bra HF_LV_V2;\n"
    "  mul.wide.u32 %rd43, %r54, 4; add.s64 %rd43, %rd26, %rd43;\n"
    "  ld.global.v4.f32 {%t8, %t9, %t10, %t11}, [%rd43];\n"
    "HF_LV_V2:\n"
    "  @!%p31 bra HF_LV_V3;\n"
    "  mul.wide.u32 %rd43, %r55, 4; add.s64 %rd43, %rd26, %rd43;\n"
    "  ld.global.v4.f32 {%t12, %t13, %t14, %t15}, [%rd43];\n"
    "HF_LV_V3:\n"
    "  bra HF_LV_D;\n"
    "HF_LV_FS:\n"
    "  mul.wide.u32 %rd43, %r52, 4; add.s64 %rd43, %rd26, %rd43;\n"
    "  add.u32 %r56, %r52, 0; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %t0, [%rd43+0];\n"
    "  add.u32 %r56, %r52, 1; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %t1, [%rd43+4];\n"
    "  add.u32 %r56, %r52, 2; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %t2, [%rd43+8];\n"
    "  add.u32 %r56, %r52, 3; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %t3, [%rd43+12];\n"
    "  mul.wide.u32 %rd43, %r53, 4; add.s64 %rd43, %rd26, %rd43;\n"
    "  add.u32 %r56, %r53, 0; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %t4, [%rd43+0];\n"
    "  add.u32 %r56, %r53, 1; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %t5, [%rd43+4];\n"
    "  add.u32 %r56, %r53, 2; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %t6, [%rd43+8];\n"
    "  add.u32 %r56, %r53, 3; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %t7, [%rd43+12];\n"
    "  mul.wide.u32 %rd43, %r54, 4; add.s64 %rd43, %rd26, %rd43;\n"
    "  add.u32 %r56, %r54, 0; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %t8, [%rd43+0];\n"
    "  add.u32 %r56, %r54, 1; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %t9, [%rd43+4];\n"
    "  add.u32 %r56, %r54, 2; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %t10, [%rd43+8];\n"
    "  add.u32 %r56, %r54, 3; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %t11, [%rd43+12];\n"
    "  mul.wide.u32 %rd43, %r55, 4; add.s64 %rd43, %rd26, %rd43;\n"
    "  add.u32 %r56, %r55, 0; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %t12, [%rd43+0];\n"
    "  add.u32 %r56, %r55, 1; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %t13, [%rd43+4];\n"
    "  add.u32 %r56, %r55, 2; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %t14, [%rd43+8];\n"
    "  add.u32 %r56, %r55, 3; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %t15, [%rd43+12];\n"
    "  bra HF_LV_D;\n"
    "HF_LV_BF:\n"
    "  @!%p4 bra HF_LV_BS;\n"
    "  @!%p28 bra HF_LV_W0;\n"
    "  mul.wide.u32 %rd43, %r52, 2; add.s64 %rd43, %rd26, %rd43;\n"
    "  ld.global.v2.b32 {%u0, %u1}, [%rd43];\n"
    "  shl.b32 %u4, %u0, 16; and.b32 %u5, %u0, 0xffff0000; mov.b32 %t0, %u4; mov.b32 %t1, %u5;\n"
    "  shl.b32 %u4, %u1, 16; and.b32 %u5, %u1, 0xffff0000; mov.b32 %t2, %u4; mov.b32 %t3, %u5;\n"
    "HF_LV_W0:\n"
    "  @!%p29 bra HF_LV_W1;\n"
    "  mul.wide.u32 %rd43, %r53, 2; add.s64 %rd43, %rd26, %rd43;\n"
    "  ld.global.v2.b32 {%u0, %u1}, [%rd43];\n"
    "  shl.b32 %u4, %u0, 16; and.b32 %u5, %u0, 0xffff0000; mov.b32 %t4, %u4; mov.b32 %t5, %u5;\n"
    "  shl.b32 %u4, %u1, 16; and.b32 %u5, %u1, 0xffff0000; mov.b32 %t6, %u4; mov.b32 %t7, %u5;\n"
    "HF_LV_W1:\n"
    "  @!%p30 bra HF_LV_W2;\n"
    "  mul.wide.u32 %rd43, %r54, 2; add.s64 %rd43, %rd26, %rd43;\n"
    "  ld.global.v2.b32 {%u0, %u1}, [%rd43];\n"
    "  shl.b32 %u4, %u0, 16; and.b32 %u5, %u0, 0xffff0000; mov.b32 %t8, %u4; mov.b32 %t9, %u5;\n"
    "  shl.b32 %u4, %u1, 16; and.b32 %u5, %u1, 0xffff0000; mov.b32 %t10, %u4; mov.b32 %t11, %u5;\n"
    "HF_LV_W2:\n"
    "  @!%p31 bra HF_LV_W3;\n"
    "  mul.wide.u32 %rd43, %r55, 2; add.s64 %rd43, %rd26, %rd43;\n"
    "  ld.global.v2.b32 {%u0, %u1}, [%rd43];\n"
    "  shl.b32 %u4, %u0, 16; and.b32 %u5, %u0, 0xffff0000; mov.b32 %t12, %u4; mov.b32 %t13, %u5;\n"
    "  shl.b32 %u4, %u1, 16; and.b32 %u5, %u1, 0xffff0000; mov.b32 %t14, %u4; mov.b32 %t15, %u5;\n"
    "HF_LV_W3:\n"
    "  bra HF_LV_D;\n"
    "HF_LV_BS:\n"
    "  mul.wide.u32 %rd43, %r52, 2; add.s64 %rd43, %rd26, %rd43;\n"
    "  add.u32 %r56, %r52, 0; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+0]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %t0, %u4;\n"
    "  add.u32 %r56, %r52, 1; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+2]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %t1, %u4;\n"
    "  add.u32 %r56, %r52, 2; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+4]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %t2, %u4;\n"
    "  add.u32 %r56, %r52, 3; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+6]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %t3, %u4;\n"
    "  mul.wide.u32 %rd43, %r53, 2; add.s64 %rd43, %rd26, %rd43;\n"
    "  add.u32 %r56, %r53, 0; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+0]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %t4, %u4;\n"
    "  add.u32 %r56, %r53, 1; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+2]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %t5, %u4;\n"
    "  add.u32 %r56, %r53, 2; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+4]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %t6, %u4;\n"
    "  add.u32 %r56, %r53, 3; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+6]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %t7, %u4;\n"
    "  mul.wide.u32 %rd43, %r54, 2; add.s64 %rd43, %rd26, %rd43;\n"
    "  add.u32 %r56, %r54, 0; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+0]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %t8, %u4;\n"
    "  add.u32 %r56, %r54, 1; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+2]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %t9, %u4;\n"
    "  add.u32 %r56, %r54, 2; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+4]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %t10, %u4;\n"
    "  add.u32 %r56, %r54, 3; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+6]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %t11, %u4;\n"
    "  mul.wide.u32 %rd43, %r55, 2; add.s64 %rd43, %rd26, %rd43;\n"
    "  add.u32 %r56, %r55, 0; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+0]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %t12, %u4;\n"
    "  add.u32 %r56, %r55, 1; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+2]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %t13, %u4;\n"
    "  add.u32 %r56, %r55, 2; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+4]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %t14, %u4;\n"
    "  add.u32 %r56, %r55, 3; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+6]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %t15, %u4;\n"
    "HF_LV_D:\n"
    "  add.u32 %r29, %r26, %r27;\n"
    "  mov.u32 %r57, %r29;\n"
    "  st.shared.v4.f32 [%r57], {%t0, %t1, %t2, %t3};\n"
    "  add.u32 %r57, %r57, %r51;\n"
    "  st.shared.v4.f32 [%r57], {%t4, %t5, %t6, %t7};\n"
    "  add.u32 %r57, %r57, %r51;\n"
    "  st.shared.v4.f32 [%r57], {%t8, %t9, %t10, %t11};\n"
    "  add.u32 %r57, %r57, %r51;\n"
    "  st.shared.v4.f32 [%r57], {%t12, %t13, %t14, %t15};\n"
    "HF_LV_SKIP:\n"
    "  bar.sync 0;\n"
    "  sub.s64 %rd28, %rd22, %rd24; min.s64 %rd28, %rd28, %rd16; cvt.u32.u64 %r31, %rd28;\n"
    "  mov.u32 %r32, %r40;\n"
    "  mul.lo.u32 %r50, %r41, 1;\n"
    "HF_J:\n"
    "  setp.ge.u32 %p12, %r32, %r31; @%p12 bra HF_KNEXT;\n"
    "  mad.lo.u32 %r36, %r41, 0, %r32; setp.lt.u32 %p19, %r36, %r31; @!%p19 mov.u32 %r36, %r32;\n"
    "  mad.lo.u32 %r29, %r36, %r24, %r25; add.u32 %r33, %r23, %r29;\n"
    "  mov.u32 %r57, %r33;\n"
    "  ld.shared.v4.f32 {%kv0, %kv1, %kv2, %kv3}, [%r57];\n"
    "  add.u32 %r57, %r57, %r51;\n"
    "  ld.shared.v4.f32 {%kv4, %kv5, %kv6, %kv7}, [%r57];\n"
    "  add.u32 %r57, %r57, %r51;\n"
    "  ld.shared.v4.f32 {%kv8, %kv9, %kv10, %kv11}, [%r57];\n"
    "  add.u32 %r57, %r57, %r51;\n"
    "  ld.shared.v4.f32 {%kv12, %kv13, %kv14, %kv15}, [%r57];\n"
    "  mul.rn.f32 %sc0, %a0, %kv0; mul.rn.f32 %st0, %a1, %kv1;\n"
    "  fma.rn.f32 %sc0, %a2, %kv2, %sc0; fma.rn.f32 %st0, %a3, %kv3, %st0;\n"
    "  fma.rn.f32 %sc0, %a4, %kv4, %sc0; fma.rn.f32 %st0, %a5, %kv5, %st0;\n"
    "  fma.rn.f32 %sc0, %a6, %kv6, %sc0; fma.rn.f32 %st0, %a7, %kv7, %st0;\n"
    "  fma.rn.f32 %sc0, %a8, %kv8, %sc0; fma.rn.f32 %st0, %a9, %kv9, %st0;\n"
    "  fma.rn.f32 %sc0, %a10, %kv10, %sc0; fma.rn.f32 %st0, %a11, %kv11, %st0;\n"
    "  fma.rn.f32 %sc0, %a12, %kv12, %sc0; fma.rn.f32 %st0, %a13, %kv13, %st0;\n"
    "  fma.rn.f32 %sc0, %a14, %kv14, %sc0; fma.rn.f32 %st0, %a15, %kv15, %st0;\n"
    "  add.rn.f32 %sc0, %sc0, %st0;\n"
    "  @%p5 shfl.sync.bfly.b32 %st0, %sc0, 1, 31, 0xffffffff;\n"
    "  @%p5 add.rn.f32 %sc0, %sc0, %st0;\n"
    "  @%p6 shfl.sync.bfly.b32 %st0, %sc0, 2, 31, 0xffffffff;\n"
    "  @%p6 add.rn.f32 %sc0, %sc0, %st0;\n"
    "  @%p7 shfl.sync.bfly.b32 %st0, %sc0, 4, 31, 0xffffffff;\n"
    "  @%p7 add.rn.f32 %sc0, %sc0, %st0;\n"
    "  @%p8 shfl.sync.bfly.b32 %st0, %sc0, 8, 31, 0xffffffff;\n"
    "  @%p8 add.rn.f32 %sc0, %sc0, %st0;\n"
    "  mad.lo.u32 %r36, %r41, 0, %r32; cvt.u64.u32 %rd29, %r36; add.s64 %rd29, %rd24, %rd29;\n"
    "  setp.gt.s64 %p11, %rd29, %rd19; and.pred %p11, %p11, %p3; not.pred %p15, %p9; or.pred %p11, %p11, %p15;\n"
    "  not.pred %p16, %p19; or.pred %p19, %p11, %p16;\n"
    "  mov.f32 %wc0, 0f00000000;\n"
    "  @%p19 bra HF_W0_DONE;\n"
    "  mul.rn.f32 %f4, %sc0, %f0;\n"
    "  setp.eq.s32 %p14, %r3, 0; @%p14 bra HF_BA0_BN;\n"
    "  cvt.s64.s32 %rd30, %r2;\n"
    "  setp.eq.s32 %p14, %r3, 1;\n"
    "  @%p14 sub.s64 %rd31, %rd19, %rd29;\n"
    "  @%p14 add.s64 %rd31, %rd31, %rd30;\n"
    "  @%p14 sub.s64 %rd31, %rd31, 1;\n"
    "  @!%p14 mad.lo.s64 %rd31, %rd19, %rd30, %rd29;\n"
    "  shl.b64 %rd31, %rd31, 2; add.s64 %rd32, %rd13, %rd31; ld.global.f32 %f3, [%rd32]; add.rn.f32 %f4, %f4, %f3;\n"
    "HF_BA0_BN:\n"
    "  abs.f32 %f20, %f4; neg.f32 %f20, %f20; mul.rn.f32 %f20, %f20, 0f3FB8AA3B; ex2.approx.ftz.f32 %f20, %f20;\n"
    "  add.rn.f32 %f21, %f20, 0f3F800000; rcp.approx.ftz.f32 %f21, %f21; mul.rn.f32 %f22, %f20, %f21;\n"
    "  setp.ge.f32 %p13, %f4, 0f00000000;\n"
    "  selp.f32 %f23, %f21, %f22, %p13;\n"
    "  mul.rn.f32 %f6, %f4, %f23;\n"
    "  setp.gt.f32 %p13, %f4, 0f42AE0000; @%p13 mov.f32 %f6, %f4;\n"
    "  setp.lt.f32 %p13, %f4, 0fC2AE0000; @%p13 mov.f32 %f6, 0f00000000;\n"
    "  setp.nan.f32 %p13, %f4, %f4; @%p13 mov.f32 %f6, %f4;\n"
    "  mul.rn.f32 %wc0, %f6, %f1;\n"
    "  @%p1 cvt.rn.bf16.f32 %h0, %wc0;\n"
    "  @%p1 mov.b32 %u4, {%h2, %h0};\n"
    "  @%p1 mov.b32 %wc0, %u4;\n"
    "HF_W0_DONE:\n"
    "  @%p19 bra HF_V0_DONE;\n"
    "  mad.lo.u32 %r36, %r41, 0, %r32; mad.lo.u32 %r29, %r36, %r24, %r25; add.u32 %r33, %r26, %r29;\n"
    "  mov.u32 %r57, %r33;\n"
    "  ld.shared.v4.f32 {%kv0, %kv1, %kv2, %kv3}, [%r57];\n"
    "  add.u32 %r57, %r57, %r51;\n"
    "  ld.shared.v4.f32 {%kv4, %kv5, %kv6, %kv7}, [%r57];\n"
    "  add.u32 %r57, %r57, %r51;\n"
    "  ld.shared.v4.f32 {%kv8, %kv9, %kv10, %kv11}, [%r57];\n"
    "  add.u32 %r57, %r57, %r51;\n"
    "  ld.shared.v4.f32 {%kv12, %kv13, %kv14, %kv15}, [%r57];\n"
    "  fma.rn.f32 %c0, %wc0, %kv0, %c0;\n"
    "  fma.rn.f32 %c1, %wc0, %kv1, %c1;\n"
    "  fma.rn.f32 %c2, %wc0, %kv2, %c2;\n"
    "  fma.rn.f32 %c3, %wc0, %kv3, %c3;\n"
    "  fma.rn.f32 %c4, %wc0, %kv4, %c4;\n"
    "  fma.rn.f32 %c5, %wc0, %kv5, %c5;\n"
    "  fma.rn.f32 %c6, %wc0, %kv6, %c6;\n"
    "  fma.rn.f32 %c7, %wc0, %kv7, %c7;\n"
    "  fma.rn.f32 %c8, %wc0, %kv8, %c8;\n"
    "  fma.rn.f32 %c9, %wc0, %kv9, %c9;\n"
    "  fma.rn.f32 %c10, %wc0, %kv10, %c10;\n"
    "  fma.rn.f32 %c11, %wc0, %kv11, %c11;\n"
    "  fma.rn.f32 %c12, %wc0, %kv12, %c12;\n"
    "  fma.rn.f32 %c13, %wc0, %kv13, %c13;\n"
    "  fma.rn.f32 %c14, %wc0, %kv14, %c14;\n"
    "  fma.rn.f32 %c15, %wc0, %kv15, %c15;\n"
    "HF_V0_DONE:\n"
    "  add.u32 %r32, %r32, %r50; bra HF_J;\n"
    "HF_KNEXT:\n"
    "  add.s64 %rd24, %rd24, %rd16; bra HF_KT;\n"
    "HF_STORE:\n"
    "  @!%p26 bra HF_RED_DONE;\n"
    "  bar.sync 0;\n"
    "  @%p24 bra HF_RED_ST0;\n"
    "  add.u32 %r47, %r43, 0;\n"
    "  mov.u32 %r57, %r47;\n"
    "  st.shared.v4.f32 [%r57], {%c0, %c1, %c2, %c3};\n"
    "  add.u32 %r57, %r57, %r51;\n"
    "  st.shared.v4.f32 [%r57], {%c4, %c5, %c6, %c7};\n"
    "  add.u32 %r57, %r57, %r51;\n"
    "  st.shared.v4.f32 [%r57], {%c8, %c9, %c10, %c11};\n"
    "  add.u32 %r57, %r57, %r51;\n"
    "  st.shared.v4.f32 [%r57], {%c12, %c13, %c14, %c15};\n"
    "HF_RED_ST0:\n"
    "  bar.sync 0;\n"
    "  @!%p24 bra HF_RED_DONE;\n"
    "  mov.u32 %r49, 1;\n"
    "HF_RED_L0:\n"
    "  setp.ge.u32 %p27, %r49, %r41; @%p27 bra HF_RED_E0;\n"
    "  mad.lo.u32 %r47, %r49, %r46, %r42; add.u32 %r47, %r47, %r27;\n"
    "  mov.u32 %r57, %r47;\n"
    "  ld.shared.v4.f32 {%t0, %t1, %t2, %t3}, [%r57];\n"
    "  add.u32 %r57, %r57, %r51;\n"
    "  ld.shared.v4.f32 {%t4, %t5, %t6, %t7}, [%r57];\n"
    "  add.u32 %r57, %r57, %r51;\n"
    "  ld.shared.v4.f32 {%t8, %t9, %t10, %t11}, [%r57];\n"
    "  add.u32 %r57, %r57, %r51;\n"
    "  ld.shared.v4.f32 {%t12, %t13, %t14, %t15}, [%r57];\n"
    "  add.rn.f32 %c0, %c0, %t0;\n"
    "  add.rn.f32 %c1, %c1, %t1;\n"
    "  add.rn.f32 %c2, %c2, %t2;\n"
    "  add.rn.f32 %c3, %c3, %t3;\n"
    "  add.rn.f32 %c4, %c4, %t4;\n"
    "  add.rn.f32 %c5, %c5, %t5;\n"
    "  add.rn.f32 %c6, %c6, %t6;\n"
    "  add.rn.f32 %c7, %c7, %t7;\n"
    "  add.rn.f32 %c8, %c8, %t8;\n"
    "  add.rn.f32 %c9, %c9, %t9;\n"
    "  add.rn.f32 %c10, %c10, %t10;\n"
    "  add.rn.f32 %c11, %c11, %t11;\n"
    "  add.rn.f32 %c12, %c12, %t12;\n"
    "  add.rn.f32 %c13, %c13, %t13;\n"
    "  add.rn.f32 %c14, %c14, %t14;\n"
    "  add.rn.f32 %c15, %c15, %t15;\n"
    "  add.u32 %r49, %r49, 1; bra HF_RED_L0;\n"
    "HF_RED_E0:\n"
    "HF_RED_DONE:\n"
    "  @!%p24 bra HF_SNEXT;\n"
    "  @%p1 bra HF_SB;\n"
    "  add.s64 %rd21, %rd8, %rd19; mad.lo.s64 %rd21, %rd21, %rd12, %rd14; shl.b64 %rd21, %rd21, %r20; add.s64 %rd20, %rd5, %rd21;\n"
    "  @!%p9 bra HF_SF_D;\n"
    "  @!%p4 bra HF_SF_FS;\n"
    "  @!%p28 bra HF_SF_V0;\n"
    "  mul.wide.u32 %rd43, %r52, 4; add.s64 %rd43, %rd20, %rd43;\n"
    "  st.global.v4.f32 [%rd43], {%c0, %c1, %c2, %c3};\n"
    "HF_SF_V0:\n"
    "  @!%p29 bra HF_SF_V1;\n"
    "  mul.wide.u32 %rd43, %r53, 4; add.s64 %rd43, %rd20, %rd43;\n"
    "  st.global.v4.f32 [%rd43], {%c4, %c5, %c6, %c7};\n"
    "HF_SF_V1:\n"
    "  @!%p30 bra HF_SF_V2;\n"
    "  mul.wide.u32 %rd43, %r54, 4; add.s64 %rd43, %rd20, %rd43;\n"
    "  st.global.v4.f32 [%rd43], {%c8, %c9, %c10, %c11};\n"
    "HF_SF_V2:\n"
    "  @!%p31 bra HF_SF_V3;\n"
    "  mul.wide.u32 %rd43, %r55, 4; add.s64 %rd43, %rd20, %rd43;\n"
    "  st.global.v4.f32 [%rd43], {%c12, %c13, %c14, %c15};\n"
    "HF_SF_V3:\n"
    "  bra HF_SF_D;\n"
    "HF_SF_FS:\n"
    "  mul.wide.u32 %rd43, %r52, 4; add.s64 %rd43, %rd20, %rd43;\n"
    "  add.u32 %r56, %r52, 0; setp.lt.u32 %p12, %r56, %r1; @%p12 st.global.f32 [%rd43+0], %c0;\n"
    "  add.u32 %r56, %r52, 1; setp.lt.u32 %p12, %r56, %r1; @%p12 st.global.f32 [%rd43+4], %c1;\n"
    "  add.u32 %r56, %r52, 2; setp.lt.u32 %p12, %r56, %r1; @%p12 st.global.f32 [%rd43+8], %c2;\n"
    "  add.u32 %r56, %r52, 3; setp.lt.u32 %p12, %r56, %r1; @%p12 st.global.f32 [%rd43+12], %c3;\n"
    "  mul.wide.u32 %rd43, %r53, 4; add.s64 %rd43, %rd20, %rd43;\n"
    "  add.u32 %r56, %r53, 0; setp.lt.u32 %p12, %r56, %r1; @%p12 st.global.f32 [%rd43+0], %c4;\n"
    "  add.u32 %r56, %r53, 1; setp.lt.u32 %p12, %r56, %r1; @%p12 st.global.f32 [%rd43+4], %c5;\n"
    "  add.u32 %r56, %r53, 2; setp.lt.u32 %p12, %r56, %r1; @%p12 st.global.f32 [%rd43+8], %c6;\n"
    "  add.u32 %r56, %r53, 3; setp.lt.u32 %p12, %r56, %r1; @%p12 st.global.f32 [%rd43+12], %c7;\n"
    "  mul.wide.u32 %rd43, %r54, 4; add.s64 %rd43, %rd20, %rd43;\n"
    "  add.u32 %r56, %r54, 0; setp.lt.u32 %p12, %r56, %r1; @%p12 st.global.f32 [%rd43+0], %c8;\n"
    "  add.u32 %r56, %r54, 1; setp.lt.u32 %p12, %r56, %r1; @%p12 st.global.f32 [%rd43+4], %c9;\n"
    "  add.u32 %r56, %r54, 2; setp.lt.u32 %p12, %r56, %r1; @%p12 st.global.f32 [%rd43+8], %c10;\n"
    "  add.u32 %r56, %r54, 3; setp.lt.u32 %p12, %r56, %r1; @%p12 st.global.f32 [%rd43+12], %c11;\n"
    "  mul.wide.u32 %rd43, %r55, 4; add.s64 %rd43, %rd20, %rd43;\n"
    "  add.u32 %r56, %r55, 0; setp.lt.u32 %p12, %r56, %r1; @%p12 st.global.f32 [%rd43+0], %c12;\n"
    "  add.u32 %r56, %r55, 1; setp.lt.u32 %p12, %r56, %r1; @%p12 st.global.f32 [%rd43+4], %c13;\n"
    "  add.u32 %r56, %r55, 2; setp.lt.u32 %p12, %r56, %r1; @%p12 st.global.f32 [%rd43+8], %c14;\n"
    "  add.u32 %r56, %r55, 3; setp.lt.u32 %p12, %r56, %r1; @%p12 st.global.f32 [%rd43+12], %c15;\n"
    "HF_SF_D:\n"
    "  bra HF_SNEXT;\n"
    "HF_SB:\n"
    "  add.s64 %rd21, %rd8, %rd19; mad.lo.s64 %rd21, %rd21, %rd12, %rd14; shl.b64 %rd21, %rd21, %r20; add.s64 %rd20, %rd5, %rd21;\n"
    "  @!%p9 bra HF_SH_D;\n"
    "  @!%p4 bra HF_SH_BS;\n"
    "  @!%p28 bra HF_SH_V0;\n"
    "  mul.wide.u32 %rd43, %r52, 2; add.s64 %rd43, %rd20, %rd43;\n"
    "  cvt.rn.bf16.f32 %h0, %c0; cvt.rn.bf16.f32 %h1, %c1; mov.b32 %u0, {%h0, %h1};\n"
    "  cvt.rn.bf16.f32 %h0, %c2; cvt.rn.bf16.f32 %h1, %c3; mov.b32 %u1, {%h0, %h1};\n"
    "  st.global.v2.b32 [%rd43], {%u0, %u1};\n"
    "HF_SH_V0:\n"
    "  @!%p29 bra HF_SH_V1;\n"
    "  mul.wide.u32 %rd43, %r53, 2; add.s64 %rd43, %rd20, %rd43;\n"
    "  cvt.rn.bf16.f32 %h0, %c4; cvt.rn.bf16.f32 %h1, %c5; mov.b32 %u0, {%h0, %h1};\n"
    "  cvt.rn.bf16.f32 %h0, %c6; cvt.rn.bf16.f32 %h1, %c7; mov.b32 %u1, {%h0, %h1};\n"
    "  st.global.v2.b32 [%rd43], {%u0, %u1};\n"
    "HF_SH_V1:\n"
    "  @!%p30 bra HF_SH_V2;\n"
    "  mul.wide.u32 %rd43, %r54, 2; add.s64 %rd43, %rd20, %rd43;\n"
    "  cvt.rn.bf16.f32 %h0, %c8; cvt.rn.bf16.f32 %h1, %c9; mov.b32 %u0, {%h0, %h1};\n"
    "  cvt.rn.bf16.f32 %h0, %c10; cvt.rn.bf16.f32 %h1, %c11; mov.b32 %u1, {%h0, %h1};\n"
    "  st.global.v2.b32 [%rd43], {%u0, %u1};\n"
    "HF_SH_V2:\n"
    "  @!%p31 bra HF_SH_V3;\n"
    "  mul.wide.u32 %rd43, %r55, 2; add.s64 %rd43, %rd20, %rd43;\n"
    "  cvt.rn.bf16.f32 %h0, %c12; cvt.rn.bf16.f32 %h1, %c13; mov.b32 %u0, {%h0, %h1};\n"
    "  cvt.rn.bf16.f32 %h0, %c14; cvt.rn.bf16.f32 %h1, %c15; mov.b32 %u1, {%h0, %h1};\n"
    "  st.global.v2.b32 [%rd43], {%u0, %u1};\n"
    "HF_SH_V3:\n"
    "  bra HF_SH_D;\n"
    "HF_SH_BS:\n"
    "  mul.wide.u32 %rd43, %r52, 2; add.s64 %rd43, %rd20, %rd43;\n"
    "  add.u32 %r56, %r52, 0; setp.lt.u32 %p12, %r56, %r1; @%p12 cvt.rn.bf16.f32 %h0, %c0; @%p12 st.global.b16 [%rd43+0], %h0;\n"
    "  add.u32 %r56, %r52, 1; setp.lt.u32 %p12, %r56, %r1; @%p12 cvt.rn.bf16.f32 %h0, %c1; @%p12 st.global.b16 [%rd43+2], %h0;\n"
    "  add.u32 %r56, %r52, 2; setp.lt.u32 %p12, %r56, %r1; @%p12 cvt.rn.bf16.f32 %h0, %c2; @%p12 st.global.b16 [%rd43+4], %h0;\n"
    "  add.u32 %r56, %r52, 3; setp.lt.u32 %p12, %r56, %r1; @%p12 cvt.rn.bf16.f32 %h0, %c3; @%p12 st.global.b16 [%rd43+6], %h0;\n"
    "  mul.wide.u32 %rd43, %r53, 2; add.s64 %rd43, %rd20, %rd43;\n"
    "  add.u32 %r56, %r53, 0; setp.lt.u32 %p12, %r56, %r1; @%p12 cvt.rn.bf16.f32 %h0, %c4; @%p12 st.global.b16 [%rd43+0], %h0;\n"
    "  add.u32 %r56, %r53, 1; setp.lt.u32 %p12, %r56, %r1; @%p12 cvt.rn.bf16.f32 %h0, %c5; @%p12 st.global.b16 [%rd43+2], %h0;\n"
    "  add.u32 %r56, %r53, 2; setp.lt.u32 %p12, %r56, %r1; @%p12 cvt.rn.bf16.f32 %h0, %c6; @%p12 st.global.b16 [%rd43+4], %h0;\n"
    "  add.u32 %r56, %r53, 3; setp.lt.u32 %p12, %r56, %r1; @%p12 cvt.rn.bf16.f32 %h0, %c7; @%p12 st.global.b16 [%rd43+6], %h0;\n"
    "  mul.wide.u32 %rd43, %r54, 2; add.s64 %rd43, %rd20, %rd43;\n"
    "  add.u32 %r56, %r54, 0; setp.lt.u32 %p12, %r56, %r1; @%p12 cvt.rn.bf16.f32 %h0, %c8; @%p12 st.global.b16 [%rd43+0], %h0;\n"
    "  add.u32 %r56, %r54, 1; setp.lt.u32 %p12, %r56, %r1; @%p12 cvt.rn.bf16.f32 %h0, %c9; @%p12 st.global.b16 [%rd43+2], %h0;\n"
    "  add.u32 %r56, %r54, 2; setp.lt.u32 %p12, %r56, %r1; @%p12 cvt.rn.bf16.f32 %h0, %c10; @%p12 st.global.b16 [%rd43+4], %h0;\n"
    "  add.u32 %r56, %r54, 3; setp.lt.u32 %p12, %r56, %r1; @%p12 cvt.rn.bf16.f32 %h0, %c11; @%p12 st.global.b16 [%rd43+6], %h0;\n"
    "  mul.wide.u32 %rd43, %r55, 2; add.s64 %rd43, %rd20, %rd43;\n"
    "  add.u32 %r56, %r55, 0; setp.lt.u32 %p12, %r56, %r1; @%p12 cvt.rn.bf16.f32 %h0, %c12; @%p12 st.global.b16 [%rd43+0], %h0;\n"
    "  add.u32 %r56, %r55, 1; setp.lt.u32 %p12, %r56, %r1; @%p12 cvt.rn.bf16.f32 %h0, %c13; @%p12 st.global.b16 [%rd43+2], %h0;\n"
    "  add.u32 %r56, %r55, 2; setp.lt.u32 %p12, %r56, %r1; @%p12 cvt.rn.bf16.f32 %h0, %c14; @%p12 st.global.b16 [%rd43+4], %h0;\n"
    "  add.u32 %r56, %r55, 3; setp.lt.u32 %p12, %r56, %r1; @%p12 cvt.rn.bf16.f32 %h0, %c15; @%p12 st.global.b16 [%rd43+6], %h0;\n"
    "HF_SH_D:\n"
    "HF_SNEXT:\n"
    "  add.s64 %rd17, %rd17, %rd18; bra HF_QT;\n"
    "HF_END: ret;\n"
    "}\n"
    "\n"
    /* 12. alien_pr_hstu_dq: HSTU backward, query-row pass (same grid / split tiling as alien_pr_hstu_fwd). Recomputes */
    /*     s and dW = dO_i . v_j, ds_raw = dW * norm * SiLU'(s), dQ_i = sum_j (ds_raw * scale) * k_j (f32 output; bf16 */
    /*     rounds the scaled dS operand), and accumulates d_bias (rel: per-block shared-memory diagonal partials when */
    /*     p_smdb, flushed with red.global.add; dense: red.global.add per (i, j)) from the unrounded ds_raw. */
    ".visible .entry alien_pr_hstu_dq(\n"
    "  .param .u64 p_q, .param .u64 p_k, .param .u64 p_v, .param .u64 p_off, .param .u64 p_bias, .param .u64 p_out,\n"
    "  .param .u64 p_do, .param .u64 p_dbias, .param .s64 p_totL,\n"
    "  .param .s32 p_H, .param .s32 p_D, .param .s32 p_maxS, .param .s32 p_bmode, .param .s32 p_biasH,\n"
    "  .param .s32 p_dBb, .param .s32 p_dHb, .param .s32 p_norm, .param .s32 p_causal, .param .s32 p_bf16,\n"
    "  .param .s32 p_off64, .param .s32 p_lgG, .param .s32 p_smdb, .param .f32 p_scale\n"
    ") .maxntid 256, 1, 1 .minnctapersm 1 {\n"
    "  .reg .pred %p<32>; .reg .b32 %r<64>; .reg .b64 %rd<48>; .reg .f32 %f<32>; .reg .b16 %h<4>; .reg .b32 %u<8>;\n"
    "  .reg .f32 %a<16>; .reg .f32 %b<16>; .reg .f32 %c<16>; .reg .f32 %t<16>;\n"
    "  .reg .f32 %kv<16>;\n"
    "  ld.param.u64 %rd0, [p_q]; ld.param.u64 %rd1, [p_k]; ld.param.u64 %rd2, [p_v]; ld.param.u64 %rd3, [p_off];\n"
    "  ld.param.u64 %rd4, [p_bias]; ld.param.u64 %rd5, [p_out]; ld.param.u64 %rd40, [p_do]; ld.param.u64 %rd41, [p_dbias];\n"
    "  ld.param.s64 %rd6, [p_totL];\n"
    "  ld.param.s32 %r0, [p_H]; ld.param.s32 %r1, [p_D]; ld.param.s32 %r2, [p_maxS]; ld.param.s32 %r3, [p_bmode];\n"
    "  ld.param.s32 %r4, [p_biasH]; ld.param.s32 %r5, [p_dBb]; ld.param.s32 %r6, [p_dHb]; ld.param.s32 %r7, [p_norm];\n"
    "  ld.param.s32 %r8, [p_causal]; ld.param.s32 %r9, [p_bf16]; ld.param.s32 %r10, [p_off64]; ld.param.s32 %r11, [p_lgG];\n"
    "  ld.param.s32 %r30, [p_smdb]; ld.param.f32 %f0, [p_scale];\n"
    "  mov.u32 %r12, %tid.x; mov.u32 %r13, %ctaid.y; mov.u32 %r14, %ctaid.z; mov.u32 %r15, %ntid.x;\n"
    "  mov.u32 %r16, 1; shl.b32 %r16, %r16, %r11; sub.u32 %r18, %r16, 1; and.b32 %r18, %r12, %r18;\n"
    "  setp.eq.s32 %p25, %r11, 4; selp.b32 %r44, 4, 5, %p25; mov.u32 %r19, 1; shl.b32 %r19, %r19, %r44;\n"
    "  shr.u32 %r17, %r12, %r11; sub.u32 %r45, %r19, 1; and.b32 %r17, %r17, %r45;\n"
    "  add.u32 %r45, %r11, %r44; shr.u32 %r40, %r12, %r45; shr.u32 %r41, %r15, %r45;\n"
    "  setp.eq.u32 %p24, %r40, 0; setp.gt.u32 %p26, %r41, 1;\n"
    "  setp.ne.s32 %p1, %r9, 0; setp.ne.s32 %p2, %r10, 0; setp.ne.s32 %p3, %r8, 0;\n"
    "  and.b32 %r20, %r1, 3; setp.eq.s32 %p4, %r20, 0;\n"
    "  setp.ge.s32 %p5, %r11, 1; setp.ge.s32 %p6, %r11, 2; setp.ge.s32 %p7, %r11, 3; setp.ge.s32 %p8, %r11, 4;\n"
    "  mov.b16 %h2, 0;\n"
    "  cvt.u64.u32 %rd7, %r14;\n"
    "  @%p2 shl.b64 %rd9, %rd7, 3;\n"
    "  @!%p2 shl.b64 %rd9, %rd7, 2;\n"
    "  add.s64 %rd9, %rd3, %rd9;\n"
    "  @%p2 ld.global.s64 %rd8, [%rd9];\n"
    "  @!%p2 ld.global.s32 %r20, [%rd9];\n"
    "  @!%p2 cvt.s64.s32 %rd8, %r20;\n"
    "  add.s64 %rd9, %rd7, 1;\n"
    "  @%p2 shl.b64 %rd11, %rd9, 3;\n"
    "  @!%p2 shl.b64 %rd11, %rd9, 2;\n"
    "  add.s64 %rd11, %rd3, %rd11;\n"
    "  @%p2 ld.global.s64 %rd10, [%rd11];\n"
    "  @!%p2 ld.global.s32 %r20, [%rd11];\n"
    "  @!%p2 cvt.s64.s32 %rd10, %r20;\n"
    "  sub.s64 %rd11, %rd10, %rd8;\n"
    "  setp.lt.s64 %p12, %rd8, 0; setp.lt.s64 %p13, %rd10, %rd8; or.pred %p12, %p12, %p13;\n"
    "  setp.gt.s64 %p13, %rd10, %rd6; or.pred %p12, %p12, %p13;\n"
    "  cvt.s64.s32 %rd9, %r2; setp.gt.s64 %p13, %rd11, %rd9; setp.ne.s32 %p14, %r3, 0; and.pred %p13, %p13, %p14; or.pred %p12, %p12, %p13;\n"
    "  @%p12 bra HQ_END;\n"
    "  mul.wide.s32 %rd12, %r0, %r1;\n"
    "  selp.b32 %r20, 1, 2, %p1;\n"
    "  mov.f32 %f1, 0f3F800000;\n"
    "  setp.eq.s32 %p12, %r7, 0; @!%p12 bra HQ_NM1;\n"
    "  cvt.rn.f32.s32 %f2, %r2; setp.gt.s32 %p13, %r2, 0; div.rn.f32 %f1, 0f3F800000, %f2; @!%p13 mov.f32 %f1, 0f00000000;\n"
    "  bra HQ_NMD;\n"
    "HQ_NM1:\n"
    "  setp.eq.s32 %p12, %r7, 1; @!%p12 bra HQ_NMD;\n"
    "  cvt.rn.f32.s64 %f2, %rd11; setp.gt.s64 %p13, %rd11, 0; div.rn.f32 %f1, 0f3F800000, %f2; @!%p13 mov.f32 %f1, 0f00000000;\n"
    "HQ_NMD:\n"
    "  mov.u64 %rd13, 0; mov.u64 %rd42, 0;\n"
    "  cvt.s64.s32 %rd14, %r2;\n"
    "  setp.eq.s32 %p12, %r3, 1; @!%p12 bra HQ_BD;\n"
    "  setp.eq.s32 %p13, %r4, 1; selp.b32 %r21, 0, %r13, %p13; cvt.s64.s32 %rd15, %r21;\n"
    "  shl.b64 %rd16, %rd14, 1; sub.s64 %rd16, %rd16, 1;\n"
    "  mul.lo.s64 %rd15, %rd15, %rd16; shl.b64 %rd15, %rd15, 2; add.s64 %rd13, %rd4, %rd15; add.s64 %rd42, %rd41, %rd15;\n"
    "  bra HQ_BOK;\n"
    "HQ_BD:\n"
    "  setp.eq.s32 %p12, %r3, 2; @!%p12 bra HQ_BOK;\n"
    "  setp.ne.s32 %p13, %r6, 0; selp.b32 %r21, %r0, 1, %p13; selp.b32 %r23, %r13, 0, %p13;\n"
    "  setp.ne.s32 %p14, %r5, 0; selp.b32 %r24, %r14, 0, %p14;\n"
    /* Dense bias block b * H + h in 64 bits: B * H can exceed INT32_MAX. */
    "  mul.wide.u32 %rd15, %r24, %r21; cvt.u64.u32 %rd16, %r23; add.u64 %rd15, %rd15, %rd16;\n"
    "  mul.lo.s64 %rd16, %rd14, %rd14; mul.lo.s64 %rd15, %rd15, %rd16; shl.b64 %rd15, %rd15, 2;\n"
    "  add.s64 %rd13, %rd4, %rd15; add.s64 %rd42, %rd41, %rd15;\n"
    "HQ_BOK:\n"
    "  shl.b32 %r52, %r18, 2; shl.b32 %r58, %r16, 2;\n"
    "  add.u32 %r53, %r52, %r58; add.u32 %r54, %r53, %r58; add.u32 %r55, %r54, %r58;\n"
    "  setp.lt.u32 %p28, %r52, %r1; setp.lt.u32 %p29, %r53, %r1; setp.lt.u32 %p30, %r54, %r1; setp.lt.u32 %p31, %r55, %r1;\n"
    "  mul.wide.s32 %rd14, %r13, %r1;\n"
    "  mov.u32 %r23, smem_pr; shl.b32 %r24, %r16, 6; shl.b32 %r25, %r18, 4; shl.b32 %r51, %r16, 4;\n"
    "  mul.lo.u32 %r26, %r19, %r24; add.u32 %r26, %r23, %r26;\n"
    "  mad.lo.u32 %r27, %r17, %r24, %r25;\n"
    "  mul.lo.u32 %r42, %r19, %r24; shl.b32 %r42, %r42, 1; add.u32 %r42, %r23, %r42;\n"
    "  mul.lo.u32 %r46, %r19, %r24; mul.lo.u32 %r43, %r40, %r46; add.u32 %r43, %r43, %r27; add.u32 %r43, %r42, %r43;\n"
    "  cvt.u64.u32 %rd16, %r19;\n"
    "  mov.u32 %r34, %r42; @%p26 mul.lo.u32 %r36, %r41, %r46; @%p26 add.u32 %r34, %r34, %r36;\n"
    "  shl.b32 %r35, %r2, 1; sub.s32 %r35, %r35, 1;\n"
    "  setp.ne.s32 %p16, %r30, 0; setp.eq.s32 %p17, %r3, 1; and.pred %p16, %p16, %p17;\n"
    "  @!%p16 bra HQ_DBZ_DONE;\n"
    "  mov.u32 %r36, %r12;\n"
    "HQ_DBZ:\n"
    "  setp.ge.s32 %p12, %r36, %r35; @%p12 bra HQ_DBZ_SYNC;\n"
    "  shl.b32 %r37, %r36, 2; add.u32 %r37, %r34, %r37; st.shared.f32 [%r37], 0f00000000;\n"
    "  add.u32 %r36, %r36, %r15; bra HQ_DBZ;\n"
    "HQ_DBZ_SYNC:\n"
    "  bar.sync 0;\n"
    "HQ_DBZ_DONE:\n"
    "  setp.eq.u32 %p18, %r18, 0;\n"
    "  mov.u32 %r28, %ctaid.x; mul.wide.u32 %rd17, %r28, %r19;\n"
    "  mov.u32 %r28, %nctaid.x; mul.wide.u32 %rd18, %r28, %r19;\n"
    "HQ_QT:\n"
    "  setp.ge.s64 %p12, %rd17, %rd11; @%p12 bra HQ_FLUSH;\n"
    "  cvt.u64.u32 %rd19, %r17; add.s64 %rd19, %rd17, %rd19; setp.lt.s64 %p9, %rd19, %rd11;\n"
    "  add.s64 %rd21, %rd8, %rd19; mad.lo.s64 %rd21, %rd21, %rd12, %rd14; shl.b64 %rd21, %rd21, %r20; add.s64 %rd20, %rd0, %rd21;\n"
    "  mov.f32 %a0, 0f00000000; mov.f32 %a1, 0f00000000; mov.f32 %a2, 0f00000000; mov.f32 %a3, 0f00000000;\n"
    "  mov.f32 %a4, 0f00000000; mov.f32 %a5, 0f00000000; mov.f32 %a6, 0f00000000; mov.f32 %a7, 0f00000000;\n"
    "  mov.f32 %a8, 0f00000000; mov.f32 %a9, 0f00000000; mov.f32 %a10, 0f00000000; mov.f32 %a11, 0f00000000;\n"
    "  mov.f32 %a12, 0f00000000; mov.f32 %a13, 0f00000000; mov.f32 %a14, 0f00000000; mov.f32 %a15, 0f00000000;\n"
    "  @!%p9 bra HQ_LQ_D;\n"
    "  @%p1 bra HQ_LQ_BF;\n"
    "  @!%p4 bra HQ_LQ_FS;\n"
    "  @!%p28 bra HQ_LQ_V0;\n"
    "  mul.wide.u32 %rd43, %r52, 4; add.s64 %rd43, %rd20, %rd43;\n"
    "  ld.global.v4.f32 {%a0, %a1, %a2, %a3}, [%rd43];\n"
    "HQ_LQ_V0:\n"
    "  @!%p29 bra HQ_LQ_V1;\n"
    "  mul.wide.u32 %rd43, %r53, 4; add.s64 %rd43, %rd20, %rd43;\n"
    "  ld.global.v4.f32 {%a4, %a5, %a6, %a7}, [%rd43];\n"
    "HQ_LQ_V1:\n"
    "  @!%p30 bra HQ_LQ_V2;\n"
    "  mul.wide.u32 %rd43, %r54, 4; add.s64 %rd43, %rd20, %rd43;\n"
    "  ld.global.v4.f32 {%a8, %a9, %a10, %a11}, [%rd43];\n"
    "HQ_LQ_V2:\n"
    "  @!%p31 bra HQ_LQ_V3;\n"
    "  mul.wide.u32 %rd43, %r55, 4; add.s64 %rd43, %rd20, %rd43;\n"
    "  ld.global.v4.f32 {%a12, %a13, %a14, %a15}, [%rd43];\n"
    "HQ_LQ_V3:\n"
    "  bra HQ_LQ_D;\n"
    "HQ_LQ_FS:\n"
    "  mul.wide.u32 %rd43, %r52, 4; add.s64 %rd43, %rd20, %rd43;\n"
    "  add.u32 %r56, %r52, 0; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %a0, [%rd43+0];\n"
    "  add.u32 %r56, %r52, 1; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %a1, [%rd43+4];\n"
    "  add.u32 %r56, %r52, 2; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %a2, [%rd43+8];\n"
    "  add.u32 %r56, %r52, 3; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %a3, [%rd43+12];\n"
    "  mul.wide.u32 %rd43, %r53, 4; add.s64 %rd43, %rd20, %rd43;\n"
    "  add.u32 %r56, %r53, 0; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %a4, [%rd43+0];\n"
    "  add.u32 %r56, %r53, 1; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %a5, [%rd43+4];\n"
    "  add.u32 %r56, %r53, 2; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %a6, [%rd43+8];\n"
    "  add.u32 %r56, %r53, 3; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %a7, [%rd43+12];\n"
    "  mul.wide.u32 %rd43, %r54, 4; add.s64 %rd43, %rd20, %rd43;\n"
    "  add.u32 %r56, %r54, 0; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %a8, [%rd43+0];\n"
    "  add.u32 %r56, %r54, 1; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %a9, [%rd43+4];\n"
    "  add.u32 %r56, %r54, 2; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %a10, [%rd43+8];\n"
    "  add.u32 %r56, %r54, 3; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %a11, [%rd43+12];\n"
    "  mul.wide.u32 %rd43, %r55, 4; add.s64 %rd43, %rd20, %rd43;\n"
    "  add.u32 %r56, %r55, 0; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %a12, [%rd43+0];\n"
    "  add.u32 %r56, %r55, 1; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %a13, [%rd43+4];\n"
    "  add.u32 %r56, %r55, 2; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %a14, [%rd43+8];\n"
    "  add.u32 %r56, %r55, 3; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %a15, [%rd43+12];\n"
    "  bra HQ_LQ_D;\n"
    "HQ_LQ_BF:\n"
    "  @!%p4 bra HQ_LQ_BS;\n"
    "  @!%p28 bra HQ_LQ_W0;\n"
    "  mul.wide.u32 %rd43, %r52, 2; add.s64 %rd43, %rd20, %rd43;\n"
    "  ld.global.v2.b32 {%u0, %u1}, [%rd43];\n"
    "  shl.b32 %u4, %u0, 16; and.b32 %u5, %u0, 0xffff0000; mov.b32 %a0, %u4; mov.b32 %a1, %u5;\n"
    "  shl.b32 %u4, %u1, 16; and.b32 %u5, %u1, 0xffff0000; mov.b32 %a2, %u4; mov.b32 %a3, %u5;\n"
    "HQ_LQ_W0:\n"
    "  @!%p29 bra HQ_LQ_W1;\n"
    "  mul.wide.u32 %rd43, %r53, 2; add.s64 %rd43, %rd20, %rd43;\n"
    "  ld.global.v2.b32 {%u0, %u1}, [%rd43];\n"
    "  shl.b32 %u4, %u0, 16; and.b32 %u5, %u0, 0xffff0000; mov.b32 %a4, %u4; mov.b32 %a5, %u5;\n"
    "  shl.b32 %u4, %u1, 16; and.b32 %u5, %u1, 0xffff0000; mov.b32 %a6, %u4; mov.b32 %a7, %u5;\n"
    "HQ_LQ_W1:\n"
    "  @!%p30 bra HQ_LQ_W2;\n"
    "  mul.wide.u32 %rd43, %r54, 2; add.s64 %rd43, %rd20, %rd43;\n"
    "  ld.global.v2.b32 {%u0, %u1}, [%rd43];\n"
    "  shl.b32 %u4, %u0, 16; and.b32 %u5, %u0, 0xffff0000; mov.b32 %a8, %u4; mov.b32 %a9, %u5;\n"
    "  shl.b32 %u4, %u1, 16; and.b32 %u5, %u1, 0xffff0000; mov.b32 %a10, %u4; mov.b32 %a11, %u5;\n"
    "HQ_LQ_W2:\n"
    "  @!%p31 bra HQ_LQ_W3;\n"
    "  mul.wide.u32 %rd43, %r55, 2; add.s64 %rd43, %rd20, %rd43;\n"
    "  ld.global.v2.b32 {%u0, %u1}, [%rd43];\n"
    "  shl.b32 %u4, %u0, 16; and.b32 %u5, %u0, 0xffff0000; mov.b32 %a12, %u4; mov.b32 %a13, %u5;\n"
    "  shl.b32 %u4, %u1, 16; and.b32 %u5, %u1, 0xffff0000; mov.b32 %a14, %u4; mov.b32 %a15, %u5;\n"
    "HQ_LQ_W3:\n"
    "  bra HQ_LQ_D;\n"
    "HQ_LQ_BS:\n"
    "  mul.wide.u32 %rd43, %r52, 2; add.s64 %rd43, %rd20, %rd43;\n"
    "  add.u32 %r56, %r52, 0; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+0]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %a0, %u4;\n"
    "  add.u32 %r56, %r52, 1; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+2]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %a1, %u4;\n"
    "  add.u32 %r56, %r52, 2; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+4]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %a2, %u4;\n"
    "  add.u32 %r56, %r52, 3; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+6]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %a3, %u4;\n"
    "  mul.wide.u32 %rd43, %r53, 2; add.s64 %rd43, %rd20, %rd43;\n"
    "  add.u32 %r56, %r53, 0; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+0]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %a4, %u4;\n"
    "  add.u32 %r56, %r53, 1; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+2]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %a5, %u4;\n"
    "  add.u32 %r56, %r53, 2; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+4]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %a6, %u4;\n"
    "  add.u32 %r56, %r53, 3; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+6]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %a7, %u4;\n"
    "  mul.wide.u32 %rd43, %r54, 2; add.s64 %rd43, %rd20, %rd43;\n"
    "  add.u32 %r56, %r54, 0; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+0]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %a8, %u4;\n"
    "  add.u32 %r56, %r54, 1; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+2]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %a9, %u4;\n"
    "  add.u32 %r56, %r54, 2; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+4]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %a10, %u4;\n"
    "  add.u32 %r56, %r54, 3; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+6]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %a11, %u4;\n"
    "  mul.wide.u32 %rd43, %r55, 2; add.s64 %rd43, %rd20, %rd43;\n"
    "  add.u32 %r56, %r55, 0; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+0]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %a12, %u4;\n"
    "  add.u32 %r56, %r55, 1; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+2]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %a13, %u4;\n"
    "  add.u32 %r56, %r55, 2; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+4]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %a14, %u4;\n"
    "  add.u32 %r56, %r55, 3; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+6]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %a15, %u4;\n"
    "HQ_LQ_D:\n"
    "  add.s64 %rd21, %rd8, %rd19; mad.lo.s64 %rd21, %rd21, %rd12, %rd14; shl.b64 %rd21, %rd21, %r20; add.s64 %rd20, %rd40, %rd21;\n"
    "  mov.f32 %b0, 0f00000000; mov.f32 %b1, 0f00000000; mov.f32 %b2, 0f00000000; mov.f32 %b3, 0f00000000;\n"
    "  mov.f32 %b4, 0f00000000; mov.f32 %b5, 0f00000000; mov.f32 %b6, 0f00000000; mov.f32 %b7, 0f00000000;\n"
    "  mov.f32 %b8, 0f00000000; mov.f32 %b9, 0f00000000; mov.f32 %b10, 0f00000000; mov.f32 %b11, 0f00000000;\n"
    "  mov.f32 %b12, 0f00000000; mov.f32 %b13, 0f00000000; mov.f32 %b14, 0f00000000; mov.f32 %b15, 0f00000000;\n"
    "  @!%p9 bra HQ_LD_D;\n"
    "  @%p1 bra HQ_LD_BF;\n"
    "  @!%p4 bra HQ_LD_FS;\n"
    "  @!%p28 bra HQ_LD_V0;\n"
    "  mul.wide.u32 %rd43, %r52, 4; add.s64 %rd43, %rd20, %rd43;\n"
    "  ld.global.v4.f32 {%b0, %b1, %b2, %b3}, [%rd43];\n"
    "HQ_LD_V0:\n"
    "  @!%p29 bra HQ_LD_V1;\n"
    "  mul.wide.u32 %rd43, %r53, 4; add.s64 %rd43, %rd20, %rd43;\n"
    "  ld.global.v4.f32 {%b4, %b5, %b6, %b7}, [%rd43];\n"
    "HQ_LD_V1:\n"
    "  @!%p30 bra HQ_LD_V2;\n"
    "  mul.wide.u32 %rd43, %r54, 4; add.s64 %rd43, %rd20, %rd43;\n"
    "  ld.global.v4.f32 {%b8, %b9, %b10, %b11}, [%rd43];\n"
    "HQ_LD_V2:\n"
    "  @!%p31 bra HQ_LD_V3;\n"
    "  mul.wide.u32 %rd43, %r55, 4; add.s64 %rd43, %rd20, %rd43;\n"
    "  ld.global.v4.f32 {%b12, %b13, %b14, %b15}, [%rd43];\n"
    "HQ_LD_V3:\n"
    "  bra HQ_LD_D;\n"
    "HQ_LD_FS:\n"
    "  mul.wide.u32 %rd43, %r52, 4; add.s64 %rd43, %rd20, %rd43;\n"
    "  add.u32 %r56, %r52, 0; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %b0, [%rd43+0];\n"
    "  add.u32 %r56, %r52, 1; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %b1, [%rd43+4];\n"
    "  add.u32 %r56, %r52, 2; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %b2, [%rd43+8];\n"
    "  add.u32 %r56, %r52, 3; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %b3, [%rd43+12];\n"
    "  mul.wide.u32 %rd43, %r53, 4; add.s64 %rd43, %rd20, %rd43;\n"
    "  add.u32 %r56, %r53, 0; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %b4, [%rd43+0];\n"
    "  add.u32 %r56, %r53, 1; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %b5, [%rd43+4];\n"
    "  add.u32 %r56, %r53, 2; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %b6, [%rd43+8];\n"
    "  add.u32 %r56, %r53, 3; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %b7, [%rd43+12];\n"
    "  mul.wide.u32 %rd43, %r54, 4; add.s64 %rd43, %rd20, %rd43;\n"
    "  add.u32 %r56, %r54, 0; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %b8, [%rd43+0];\n"
    "  add.u32 %r56, %r54, 1; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %b9, [%rd43+4];\n"
    "  add.u32 %r56, %r54, 2; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %b10, [%rd43+8];\n"
    "  add.u32 %r56, %r54, 3; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %b11, [%rd43+12];\n"
    "  mul.wide.u32 %rd43, %r55, 4; add.s64 %rd43, %rd20, %rd43;\n"
    "  add.u32 %r56, %r55, 0; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %b12, [%rd43+0];\n"
    "  add.u32 %r56, %r55, 1; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %b13, [%rd43+4];\n"
    "  add.u32 %r56, %r55, 2; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %b14, [%rd43+8];\n"
    "  add.u32 %r56, %r55, 3; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %b15, [%rd43+12];\n"
    "  bra HQ_LD_D;\n"
    "HQ_LD_BF:\n"
    "  @!%p4 bra HQ_LD_BS;\n"
    "  @!%p28 bra HQ_LD_W0;\n"
    "  mul.wide.u32 %rd43, %r52, 2; add.s64 %rd43, %rd20, %rd43;\n"
    "  ld.global.v2.b32 {%u0, %u1}, [%rd43];\n"
    "  shl.b32 %u4, %u0, 16; and.b32 %u5, %u0, 0xffff0000; mov.b32 %b0, %u4; mov.b32 %b1, %u5;\n"
    "  shl.b32 %u4, %u1, 16; and.b32 %u5, %u1, 0xffff0000; mov.b32 %b2, %u4; mov.b32 %b3, %u5;\n"
    "HQ_LD_W0:\n"
    "  @!%p29 bra HQ_LD_W1;\n"
    "  mul.wide.u32 %rd43, %r53, 2; add.s64 %rd43, %rd20, %rd43;\n"
    "  ld.global.v2.b32 {%u0, %u1}, [%rd43];\n"
    "  shl.b32 %u4, %u0, 16; and.b32 %u5, %u0, 0xffff0000; mov.b32 %b4, %u4; mov.b32 %b5, %u5;\n"
    "  shl.b32 %u4, %u1, 16; and.b32 %u5, %u1, 0xffff0000; mov.b32 %b6, %u4; mov.b32 %b7, %u5;\n"
    "HQ_LD_W1:\n"
    "  @!%p30 bra HQ_LD_W2;\n"
    "  mul.wide.u32 %rd43, %r54, 2; add.s64 %rd43, %rd20, %rd43;\n"
    "  ld.global.v2.b32 {%u0, %u1}, [%rd43];\n"
    "  shl.b32 %u4, %u0, 16; and.b32 %u5, %u0, 0xffff0000; mov.b32 %b8, %u4; mov.b32 %b9, %u5;\n"
    "  shl.b32 %u4, %u1, 16; and.b32 %u5, %u1, 0xffff0000; mov.b32 %b10, %u4; mov.b32 %b11, %u5;\n"
    "HQ_LD_W2:\n"
    "  @!%p31 bra HQ_LD_W3;\n"
    "  mul.wide.u32 %rd43, %r55, 2; add.s64 %rd43, %rd20, %rd43;\n"
    "  ld.global.v2.b32 {%u0, %u1}, [%rd43];\n"
    "  shl.b32 %u4, %u0, 16; and.b32 %u5, %u0, 0xffff0000; mov.b32 %b12, %u4; mov.b32 %b13, %u5;\n"
    "  shl.b32 %u4, %u1, 16; and.b32 %u5, %u1, 0xffff0000; mov.b32 %b14, %u4; mov.b32 %b15, %u5;\n"
    "HQ_LD_W3:\n"
    "  bra HQ_LD_D;\n"
    "HQ_LD_BS:\n"
    "  mul.wide.u32 %rd43, %r52, 2; add.s64 %rd43, %rd20, %rd43;\n"
    "  add.u32 %r56, %r52, 0; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+0]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %b0, %u4;\n"
    "  add.u32 %r56, %r52, 1; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+2]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %b1, %u4;\n"
    "  add.u32 %r56, %r52, 2; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+4]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %b2, %u4;\n"
    "  add.u32 %r56, %r52, 3; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+6]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %b3, %u4;\n"
    "  mul.wide.u32 %rd43, %r53, 2; add.s64 %rd43, %rd20, %rd43;\n"
    "  add.u32 %r56, %r53, 0; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+0]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %b4, %u4;\n"
    "  add.u32 %r56, %r53, 1; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+2]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %b5, %u4;\n"
    "  add.u32 %r56, %r53, 2; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+4]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %b6, %u4;\n"
    "  add.u32 %r56, %r53, 3; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+6]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %b7, %u4;\n"
    "  mul.wide.u32 %rd43, %r54, 2; add.s64 %rd43, %rd20, %rd43;\n"
    "  add.u32 %r56, %r54, 0; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+0]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %b8, %u4;\n"
    "  add.u32 %r56, %r54, 1; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+2]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %b9, %u4;\n"
    "  add.u32 %r56, %r54, 2; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+4]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %b10, %u4;\n"
    "  add.u32 %r56, %r54, 3; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+6]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %b11, %u4;\n"
    "  mul.wide.u32 %rd43, %r55, 2; add.s64 %rd43, %rd20, %rd43;\n"
    "  add.u32 %r56, %r55, 0; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+0]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %b12, %u4;\n"
    "  add.u32 %r56, %r55, 1; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+2]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %b13, %u4;\n"
    "  add.u32 %r56, %r55, 2; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+4]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %b14, %u4;\n"
    "  add.u32 %r56, %r55, 3; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+6]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %b15, %u4;\n"
    "HQ_LD_D:\n"
    "  mov.f32 %c0, 0f00000000; mov.f32 %c1, 0f00000000; mov.f32 %c2, 0f00000000; mov.f32 %c3, 0f00000000;\n"
    "  mov.f32 %c4, 0f00000000; mov.f32 %c5, 0f00000000; mov.f32 %c6, 0f00000000; mov.f32 %c7, 0f00000000;\n"
    "  mov.f32 %c8, 0f00000000; mov.f32 %c9, 0f00000000; mov.f32 %c10, 0f00000000; mov.f32 %c11, 0f00000000;\n"
    "  mov.f32 %c12, 0f00000000; mov.f32 %c13, 0f00000000; mov.f32 %c14, 0f00000000; mov.f32 %c15, 0f00000000;\n"
    "  mov.s64 %rd22, %rd11;\n"
    "  @%p3 add.s64 %rd23, %rd17, %rd16;\n"
    "  @%p3 min.s64 %rd22, %rd22, %rd23;\n"
    "  mov.s64 %rd24, 0;\n"
    "HQ_KT:\n"
    "  setp.ge.s64 %p12, %rd24, %rd22; @%p12 bra HQ_STORE;\n"
    "  bar.sync 0;\n"
    "  cvt.u64.u32 %rd25, %r17; add.s64 %rd25, %rd24, %rd25; setp.lt.s64 %p10, %rd25, %rd11;\n"
    "  @!%p24 bra HQ_LK_SKIP;\n"
    "  add.s64 %rd27, %rd8, %rd25; mad.lo.s64 %rd27, %rd27, %rd12, %rd14; shl.b64 %rd27, %rd27, %r20; add.s64 %rd26, %rd1, %rd27;\n"
    "  mov.f32 %t0, 0f00000000; mov.f32 %t1, 0f00000000; mov.f32 %t2, 0f00000000; mov.f32 %t3, 0f00000000;\n"
    "  mov.f32 %t4, 0f00000000; mov.f32 %t5, 0f00000000; mov.f32 %t6, 0f00000000; mov.f32 %t7, 0f00000000;\n"
    "  mov.f32 %t8, 0f00000000; mov.f32 %t9, 0f00000000; mov.f32 %t10, 0f00000000; mov.f32 %t11, 0f00000000;\n"
    "  mov.f32 %t12, 0f00000000; mov.f32 %t13, 0f00000000; mov.f32 %t14, 0f00000000; mov.f32 %t15, 0f00000000;\n"
    "  @!%p10 bra HQ_LK_D;\n"
    "  @%p1 bra HQ_LK_BF;\n"
    "  @!%p4 bra HQ_LK_FS;\n"
    "  @!%p28 bra HQ_LK_V0;\n"
    "  mul.wide.u32 %rd43, %r52, 4; add.s64 %rd43, %rd26, %rd43;\n"
    "  ld.global.v4.f32 {%t0, %t1, %t2, %t3}, [%rd43];\n"
    "HQ_LK_V0:\n"
    "  @!%p29 bra HQ_LK_V1;\n"
    "  mul.wide.u32 %rd43, %r53, 4; add.s64 %rd43, %rd26, %rd43;\n"
    "  ld.global.v4.f32 {%t4, %t5, %t6, %t7}, [%rd43];\n"
    "HQ_LK_V1:\n"
    "  @!%p30 bra HQ_LK_V2;\n"
    "  mul.wide.u32 %rd43, %r54, 4; add.s64 %rd43, %rd26, %rd43;\n"
    "  ld.global.v4.f32 {%t8, %t9, %t10, %t11}, [%rd43];\n"
    "HQ_LK_V2:\n"
    "  @!%p31 bra HQ_LK_V3;\n"
    "  mul.wide.u32 %rd43, %r55, 4; add.s64 %rd43, %rd26, %rd43;\n"
    "  ld.global.v4.f32 {%t12, %t13, %t14, %t15}, [%rd43];\n"
    "HQ_LK_V3:\n"
    "  bra HQ_LK_D;\n"
    "HQ_LK_FS:\n"
    "  mul.wide.u32 %rd43, %r52, 4; add.s64 %rd43, %rd26, %rd43;\n"
    "  add.u32 %r56, %r52, 0; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %t0, [%rd43+0];\n"
    "  add.u32 %r56, %r52, 1; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %t1, [%rd43+4];\n"
    "  add.u32 %r56, %r52, 2; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %t2, [%rd43+8];\n"
    "  add.u32 %r56, %r52, 3; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %t3, [%rd43+12];\n"
    "  mul.wide.u32 %rd43, %r53, 4; add.s64 %rd43, %rd26, %rd43;\n"
    "  add.u32 %r56, %r53, 0; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %t4, [%rd43+0];\n"
    "  add.u32 %r56, %r53, 1; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %t5, [%rd43+4];\n"
    "  add.u32 %r56, %r53, 2; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %t6, [%rd43+8];\n"
    "  add.u32 %r56, %r53, 3; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %t7, [%rd43+12];\n"
    "  mul.wide.u32 %rd43, %r54, 4; add.s64 %rd43, %rd26, %rd43;\n"
    "  add.u32 %r56, %r54, 0; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %t8, [%rd43+0];\n"
    "  add.u32 %r56, %r54, 1; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %t9, [%rd43+4];\n"
    "  add.u32 %r56, %r54, 2; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %t10, [%rd43+8];\n"
    "  add.u32 %r56, %r54, 3; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %t11, [%rd43+12];\n"
    "  mul.wide.u32 %rd43, %r55, 4; add.s64 %rd43, %rd26, %rd43;\n"
    "  add.u32 %r56, %r55, 0; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %t12, [%rd43+0];\n"
    "  add.u32 %r56, %r55, 1; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %t13, [%rd43+4];\n"
    "  add.u32 %r56, %r55, 2; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %t14, [%rd43+8];\n"
    "  add.u32 %r56, %r55, 3; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %t15, [%rd43+12];\n"
    "  bra HQ_LK_D;\n"
    "HQ_LK_BF:\n"
    "  @!%p4 bra HQ_LK_BS;\n"
    "  @!%p28 bra HQ_LK_W0;\n"
    "  mul.wide.u32 %rd43, %r52, 2; add.s64 %rd43, %rd26, %rd43;\n"
    "  ld.global.v2.b32 {%u0, %u1}, [%rd43];\n"
    "  shl.b32 %u4, %u0, 16; and.b32 %u5, %u0, 0xffff0000; mov.b32 %t0, %u4; mov.b32 %t1, %u5;\n"
    "  shl.b32 %u4, %u1, 16; and.b32 %u5, %u1, 0xffff0000; mov.b32 %t2, %u4; mov.b32 %t3, %u5;\n"
    "HQ_LK_W0:\n"
    "  @!%p29 bra HQ_LK_W1;\n"
    "  mul.wide.u32 %rd43, %r53, 2; add.s64 %rd43, %rd26, %rd43;\n"
    "  ld.global.v2.b32 {%u0, %u1}, [%rd43];\n"
    "  shl.b32 %u4, %u0, 16; and.b32 %u5, %u0, 0xffff0000; mov.b32 %t4, %u4; mov.b32 %t5, %u5;\n"
    "  shl.b32 %u4, %u1, 16; and.b32 %u5, %u1, 0xffff0000; mov.b32 %t6, %u4; mov.b32 %t7, %u5;\n"
    "HQ_LK_W1:\n"
    "  @!%p30 bra HQ_LK_W2;\n"
    "  mul.wide.u32 %rd43, %r54, 2; add.s64 %rd43, %rd26, %rd43;\n"
    "  ld.global.v2.b32 {%u0, %u1}, [%rd43];\n"
    "  shl.b32 %u4, %u0, 16; and.b32 %u5, %u0, 0xffff0000; mov.b32 %t8, %u4; mov.b32 %t9, %u5;\n"
    "  shl.b32 %u4, %u1, 16; and.b32 %u5, %u1, 0xffff0000; mov.b32 %t10, %u4; mov.b32 %t11, %u5;\n"
    "HQ_LK_W2:\n"
    "  @!%p31 bra HQ_LK_W3;\n"
    "  mul.wide.u32 %rd43, %r55, 2; add.s64 %rd43, %rd26, %rd43;\n"
    "  ld.global.v2.b32 {%u0, %u1}, [%rd43];\n"
    "  shl.b32 %u4, %u0, 16; and.b32 %u5, %u0, 0xffff0000; mov.b32 %t12, %u4; mov.b32 %t13, %u5;\n"
    "  shl.b32 %u4, %u1, 16; and.b32 %u5, %u1, 0xffff0000; mov.b32 %t14, %u4; mov.b32 %t15, %u5;\n"
    "HQ_LK_W3:\n"
    "  bra HQ_LK_D;\n"
    "HQ_LK_BS:\n"
    "  mul.wide.u32 %rd43, %r52, 2; add.s64 %rd43, %rd26, %rd43;\n"
    "  add.u32 %r56, %r52, 0; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+0]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %t0, %u4;\n"
    "  add.u32 %r56, %r52, 1; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+2]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %t1, %u4;\n"
    "  add.u32 %r56, %r52, 2; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+4]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %t2, %u4;\n"
    "  add.u32 %r56, %r52, 3; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+6]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %t3, %u4;\n"
    "  mul.wide.u32 %rd43, %r53, 2; add.s64 %rd43, %rd26, %rd43;\n"
    "  add.u32 %r56, %r53, 0; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+0]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %t4, %u4;\n"
    "  add.u32 %r56, %r53, 1; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+2]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %t5, %u4;\n"
    "  add.u32 %r56, %r53, 2; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+4]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %t6, %u4;\n"
    "  add.u32 %r56, %r53, 3; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+6]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %t7, %u4;\n"
    "  mul.wide.u32 %rd43, %r54, 2; add.s64 %rd43, %rd26, %rd43;\n"
    "  add.u32 %r56, %r54, 0; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+0]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %t8, %u4;\n"
    "  add.u32 %r56, %r54, 1; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+2]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %t9, %u4;\n"
    "  add.u32 %r56, %r54, 2; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+4]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %t10, %u4;\n"
    "  add.u32 %r56, %r54, 3; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+6]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %t11, %u4;\n"
    "  mul.wide.u32 %rd43, %r55, 2; add.s64 %rd43, %rd26, %rd43;\n"
    "  add.u32 %r56, %r55, 0; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+0]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %t12, %u4;\n"
    "  add.u32 %r56, %r55, 1; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+2]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %t13, %u4;\n"
    "  add.u32 %r56, %r55, 2; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+4]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %t14, %u4;\n"
    "  add.u32 %r56, %r55, 3; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+6]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %t15, %u4;\n"
    "HQ_LK_D:\n"
    "  add.u32 %r29, %r23, %r27;\n"
    "  mov.u32 %r57, %r29;\n"
    "  st.shared.v4.f32 [%r57], {%t0, %t1, %t2, %t3};\n"
    "  add.u32 %r57, %r57, %r51;\n"
    "  st.shared.v4.f32 [%r57], {%t4, %t5, %t6, %t7};\n"
    "  add.u32 %r57, %r57, %r51;\n"
    "  st.shared.v4.f32 [%r57], {%t8, %t9, %t10, %t11};\n"
    "  add.u32 %r57, %r57, %r51;\n"
    "  st.shared.v4.f32 [%r57], {%t12, %t13, %t14, %t15};\n"
    "HQ_LK_SKIP:\n"
    "  @!%p24 bra HQ_LV_SKIP;\n"
    "  add.s64 %rd27, %rd8, %rd25; mad.lo.s64 %rd27, %rd27, %rd12, %rd14; shl.b64 %rd27, %rd27, %r20; add.s64 %rd26, %rd2, %rd27;\n"
    "  mov.f32 %t0, 0f00000000; mov.f32 %t1, 0f00000000; mov.f32 %t2, 0f00000000; mov.f32 %t3, 0f00000000;\n"
    "  mov.f32 %t4, 0f00000000; mov.f32 %t5, 0f00000000; mov.f32 %t6, 0f00000000; mov.f32 %t7, 0f00000000;\n"
    "  mov.f32 %t8, 0f00000000; mov.f32 %t9, 0f00000000; mov.f32 %t10, 0f00000000; mov.f32 %t11, 0f00000000;\n"
    "  mov.f32 %t12, 0f00000000; mov.f32 %t13, 0f00000000; mov.f32 %t14, 0f00000000; mov.f32 %t15, 0f00000000;\n"
    "  @!%p10 bra HQ_LV_D;\n"
    "  @%p1 bra HQ_LV_BF;\n"
    "  @!%p4 bra HQ_LV_FS;\n"
    "  @!%p28 bra HQ_LV_V0;\n"
    "  mul.wide.u32 %rd43, %r52, 4; add.s64 %rd43, %rd26, %rd43;\n"
    "  ld.global.v4.f32 {%t0, %t1, %t2, %t3}, [%rd43];\n"
    "HQ_LV_V0:\n"
    "  @!%p29 bra HQ_LV_V1;\n"
    "  mul.wide.u32 %rd43, %r53, 4; add.s64 %rd43, %rd26, %rd43;\n"
    "  ld.global.v4.f32 {%t4, %t5, %t6, %t7}, [%rd43];\n"
    "HQ_LV_V1:\n"
    "  @!%p30 bra HQ_LV_V2;\n"
    "  mul.wide.u32 %rd43, %r54, 4; add.s64 %rd43, %rd26, %rd43;\n"
    "  ld.global.v4.f32 {%t8, %t9, %t10, %t11}, [%rd43];\n"
    "HQ_LV_V2:\n"
    "  @!%p31 bra HQ_LV_V3;\n"
    "  mul.wide.u32 %rd43, %r55, 4; add.s64 %rd43, %rd26, %rd43;\n"
    "  ld.global.v4.f32 {%t12, %t13, %t14, %t15}, [%rd43];\n"
    "HQ_LV_V3:\n"
    "  bra HQ_LV_D;\n"
    "HQ_LV_FS:\n"
    "  mul.wide.u32 %rd43, %r52, 4; add.s64 %rd43, %rd26, %rd43;\n"
    "  add.u32 %r56, %r52, 0; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %t0, [%rd43+0];\n"
    "  add.u32 %r56, %r52, 1; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %t1, [%rd43+4];\n"
    "  add.u32 %r56, %r52, 2; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %t2, [%rd43+8];\n"
    "  add.u32 %r56, %r52, 3; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %t3, [%rd43+12];\n"
    "  mul.wide.u32 %rd43, %r53, 4; add.s64 %rd43, %rd26, %rd43;\n"
    "  add.u32 %r56, %r53, 0; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %t4, [%rd43+0];\n"
    "  add.u32 %r56, %r53, 1; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %t5, [%rd43+4];\n"
    "  add.u32 %r56, %r53, 2; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %t6, [%rd43+8];\n"
    "  add.u32 %r56, %r53, 3; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %t7, [%rd43+12];\n"
    "  mul.wide.u32 %rd43, %r54, 4; add.s64 %rd43, %rd26, %rd43;\n"
    "  add.u32 %r56, %r54, 0; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %t8, [%rd43+0];\n"
    "  add.u32 %r56, %r54, 1; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %t9, [%rd43+4];\n"
    "  add.u32 %r56, %r54, 2; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %t10, [%rd43+8];\n"
    "  add.u32 %r56, %r54, 3; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %t11, [%rd43+12];\n"
    "  mul.wide.u32 %rd43, %r55, 4; add.s64 %rd43, %rd26, %rd43;\n"
    "  add.u32 %r56, %r55, 0; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %t12, [%rd43+0];\n"
    "  add.u32 %r56, %r55, 1; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %t13, [%rd43+4];\n"
    "  add.u32 %r56, %r55, 2; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %t14, [%rd43+8];\n"
    "  add.u32 %r56, %r55, 3; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %t15, [%rd43+12];\n"
    "  bra HQ_LV_D;\n"
    "HQ_LV_BF:\n"
    "  @!%p4 bra HQ_LV_BS;\n"
    "  @!%p28 bra HQ_LV_W0;\n"
    "  mul.wide.u32 %rd43, %r52, 2; add.s64 %rd43, %rd26, %rd43;\n"
    "  ld.global.v2.b32 {%u0, %u1}, [%rd43];\n"
    "  shl.b32 %u4, %u0, 16; and.b32 %u5, %u0, 0xffff0000; mov.b32 %t0, %u4; mov.b32 %t1, %u5;\n"
    "  shl.b32 %u4, %u1, 16; and.b32 %u5, %u1, 0xffff0000; mov.b32 %t2, %u4; mov.b32 %t3, %u5;\n"
    "HQ_LV_W0:\n"
    "  @!%p29 bra HQ_LV_W1;\n"
    "  mul.wide.u32 %rd43, %r53, 2; add.s64 %rd43, %rd26, %rd43;\n"
    "  ld.global.v2.b32 {%u0, %u1}, [%rd43];\n"
    "  shl.b32 %u4, %u0, 16; and.b32 %u5, %u0, 0xffff0000; mov.b32 %t4, %u4; mov.b32 %t5, %u5;\n"
    "  shl.b32 %u4, %u1, 16; and.b32 %u5, %u1, 0xffff0000; mov.b32 %t6, %u4; mov.b32 %t7, %u5;\n"
    "HQ_LV_W1:\n"
    "  @!%p30 bra HQ_LV_W2;\n"
    "  mul.wide.u32 %rd43, %r54, 2; add.s64 %rd43, %rd26, %rd43;\n"
    "  ld.global.v2.b32 {%u0, %u1}, [%rd43];\n"
    "  shl.b32 %u4, %u0, 16; and.b32 %u5, %u0, 0xffff0000; mov.b32 %t8, %u4; mov.b32 %t9, %u5;\n"
    "  shl.b32 %u4, %u1, 16; and.b32 %u5, %u1, 0xffff0000; mov.b32 %t10, %u4; mov.b32 %t11, %u5;\n"
    "HQ_LV_W2:\n"
    "  @!%p31 bra HQ_LV_W3;\n"
    "  mul.wide.u32 %rd43, %r55, 2; add.s64 %rd43, %rd26, %rd43;\n"
    "  ld.global.v2.b32 {%u0, %u1}, [%rd43];\n"
    "  shl.b32 %u4, %u0, 16; and.b32 %u5, %u0, 0xffff0000; mov.b32 %t12, %u4; mov.b32 %t13, %u5;\n"
    "  shl.b32 %u4, %u1, 16; and.b32 %u5, %u1, 0xffff0000; mov.b32 %t14, %u4; mov.b32 %t15, %u5;\n"
    "HQ_LV_W3:\n"
    "  bra HQ_LV_D;\n"
    "HQ_LV_BS:\n"
    "  mul.wide.u32 %rd43, %r52, 2; add.s64 %rd43, %rd26, %rd43;\n"
    "  add.u32 %r56, %r52, 0; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+0]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %t0, %u4;\n"
    "  add.u32 %r56, %r52, 1; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+2]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %t1, %u4;\n"
    "  add.u32 %r56, %r52, 2; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+4]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %t2, %u4;\n"
    "  add.u32 %r56, %r52, 3; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+6]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %t3, %u4;\n"
    "  mul.wide.u32 %rd43, %r53, 2; add.s64 %rd43, %rd26, %rd43;\n"
    "  add.u32 %r56, %r53, 0; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+0]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %t4, %u4;\n"
    "  add.u32 %r56, %r53, 1; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+2]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %t5, %u4;\n"
    "  add.u32 %r56, %r53, 2; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+4]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %t6, %u4;\n"
    "  add.u32 %r56, %r53, 3; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+6]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %t7, %u4;\n"
    "  mul.wide.u32 %rd43, %r54, 2; add.s64 %rd43, %rd26, %rd43;\n"
    "  add.u32 %r56, %r54, 0; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+0]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %t8, %u4;\n"
    "  add.u32 %r56, %r54, 1; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+2]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %t9, %u4;\n"
    "  add.u32 %r56, %r54, 2; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+4]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %t10, %u4;\n"
    "  add.u32 %r56, %r54, 3; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+6]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %t11, %u4;\n"
    "  mul.wide.u32 %rd43, %r55, 2; add.s64 %rd43, %rd26, %rd43;\n"
    "  add.u32 %r56, %r55, 0; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+0]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %t12, %u4;\n"
    "  add.u32 %r56, %r55, 1; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+2]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %t13, %u4;\n"
    "  add.u32 %r56, %r55, 2; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+4]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %t14, %u4;\n"
    "  add.u32 %r56, %r55, 3; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+6]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %t15, %u4;\n"
    "HQ_LV_D:\n"
    "  add.u32 %r29, %r26, %r27;\n"
    "  mov.u32 %r57, %r29;\n"
    "  st.shared.v4.f32 [%r57], {%t0, %t1, %t2, %t3};\n"
    "  add.u32 %r57, %r57, %r51;\n"
    "  st.shared.v4.f32 [%r57], {%t4, %t5, %t6, %t7};\n"
    "  add.u32 %r57, %r57, %r51;\n"
    "  st.shared.v4.f32 [%r57], {%t8, %t9, %t10, %t11};\n"
    "  add.u32 %r57, %r57, %r51;\n"
    "  st.shared.v4.f32 [%r57], {%t12, %t13, %t14, %t15};\n"
    "HQ_LV_SKIP:\n"
    "  bar.sync 0;\n"
    "  sub.s64 %rd28, %rd22, %rd24; min.s64 %rd28, %rd28, %rd16; cvt.u32.u64 %r31, %rd28;\n"
    "  mov.u32 %r32, %r40;\n"
    "HQ_J:\n"
    "  setp.ge.u32 %p12, %r32, %r31; @%p12 bra HQ_KNEXT;\n"
    "  mad.lo.u32 %r29, %r32, %r24, %r25;\n"
    "  add.u32 %r33, %r26, %r29;\n"
    "  mov.u32 %r57, %r33;\n"
    "  ld.shared.v4.f32 {%t0, %t1, %t2, %t3}, [%r57];\n"
    "  add.u32 %r57, %r57, %r51;\n"
    "  ld.shared.v4.f32 {%t4, %t5, %t6, %t7}, [%r57];\n"
    "  add.u32 %r57, %r57, %r51;\n"
    "  ld.shared.v4.f32 {%t8, %t9, %t10, %t11}, [%r57];\n"
    "  add.u32 %r57, %r57, %r51;\n"
    "  ld.shared.v4.f32 {%t12, %t13, %t14, %t15}, [%r57];\n"
    "  mul.rn.f32 %f7, %b0, %t0; mul.rn.f32 %f5, %b1, %t1;\n"
    "  fma.rn.f32 %f7, %b2, %t2, %f7; fma.rn.f32 %f5, %b3, %t3, %f5;\n"
    "  fma.rn.f32 %f7, %b4, %t4, %f7; fma.rn.f32 %f5, %b5, %t5, %f5;\n"
    "  fma.rn.f32 %f7, %b6, %t6, %f7; fma.rn.f32 %f5, %b7, %t7, %f5;\n"
    "  fma.rn.f32 %f7, %b8, %t8, %f7; fma.rn.f32 %f5, %b9, %t9, %f5;\n"
    "  fma.rn.f32 %f7, %b10, %t10, %f7; fma.rn.f32 %f5, %b11, %t11, %f5;\n"
    "  fma.rn.f32 %f7, %b12, %t12, %f7; fma.rn.f32 %f5, %b13, %t13, %f5;\n"
    "  fma.rn.f32 %f7, %b14, %t14, %f7; fma.rn.f32 %f5, %b15, %t15, %f5;\n"
    "  add.rn.f32 %f7, %f7, %f5;\n"
    "  add.u32 %r33, %r23, %r29;\n"
    "  mov.u32 %r57, %r33;\n"
    "  ld.shared.v4.f32 {%t0, %t1, %t2, %t3}, [%r57];\n"
    "  add.u32 %r57, %r57, %r51;\n"
    "  ld.shared.v4.f32 {%t4, %t5, %t6, %t7}, [%r57];\n"
    "  add.u32 %r57, %r57, %r51;\n"
    "  ld.shared.v4.f32 {%t8, %t9, %t10, %t11}, [%r57];\n"
    "  add.u32 %r57, %r57, %r51;\n"
    "  ld.shared.v4.f32 {%t12, %t13, %t14, %t15}, [%r57];\n"
    "  mul.rn.f32 %f4, %a0, %t0; mul.rn.f32 %f5, %a1, %t1;\n"
    "  fma.rn.f32 %f4, %a2, %t2, %f4; fma.rn.f32 %f5, %a3, %t3, %f5;\n"
    "  fma.rn.f32 %f4, %a4, %t4, %f4; fma.rn.f32 %f5, %a5, %t5, %f5;\n"
    "  fma.rn.f32 %f4, %a6, %t6, %f4; fma.rn.f32 %f5, %a7, %t7, %f5;\n"
    "  fma.rn.f32 %f4, %a8, %t8, %f4; fma.rn.f32 %f5, %a9, %t9, %f5;\n"
    "  fma.rn.f32 %f4, %a10, %t10, %f4; fma.rn.f32 %f5, %a11, %t11, %f5;\n"
    "  fma.rn.f32 %f4, %a12, %t12, %f4; fma.rn.f32 %f5, %a13, %t13, %f5;\n"
    "  fma.rn.f32 %f4, %a14, %t14, %f4; fma.rn.f32 %f5, %a15, %t15, %f5;\n"
    "  add.rn.f32 %f4, %f4, %f5;\n"
    "  @%p5 shfl.sync.bfly.b32 %f5, %f7, 1, 31, 0xffffffff;\n"
    "  @%p5 shfl.sync.bfly.b32 %f12, %f4, 1, 31, 0xffffffff;\n"
    "  @%p5 add.rn.f32 %f7, %f7, %f5;\n"
    "  @%p5 add.rn.f32 %f4, %f4, %f12;\n"
    "  @%p6 shfl.sync.bfly.b32 %f5, %f7, 2, 31, 0xffffffff;\n"
    "  @%p6 shfl.sync.bfly.b32 %f12, %f4, 2, 31, 0xffffffff;\n"
    "  @%p6 add.rn.f32 %f7, %f7, %f5;\n"
    "  @%p6 add.rn.f32 %f4, %f4, %f12;\n"
    "  @%p7 shfl.sync.bfly.b32 %f5, %f7, 4, 31, 0xffffffff;\n"
    "  @%p7 shfl.sync.bfly.b32 %f12, %f4, 4, 31, 0xffffffff;\n"
    "  @%p7 add.rn.f32 %f7, %f7, %f5;\n"
    "  @%p7 add.rn.f32 %f4, %f4, %f12;\n"
    "  @%p8 shfl.sync.bfly.b32 %f5, %f7, 8, 31, 0xffffffff;\n"
    "  @%p8 shfl.sync.bfly.b32 %f12, %f4, 8, 31, 0xffffffff;\n"
    "  @%p8 add.rn.f32 %f7, %f7, %f5;\n"
    "  @%p8 add.rn.f32 %f4, %f4, %f12;\n"
    "  cvt.u64.u32 %rd29, %r32; add.s64 %rd29, %rd24, %rd29;\n"
    "  setp.gt.s64 %p11, %rd29, %rd19; and.pred %p11, %p11, %p3; not.pred %p15, %p9; or.pred %p11, %p11, %p15;\n"
    "  @%p11 bra HQ_JNEXT;\n"
    "  mul.rn.f32 %f4, %f4, %f0;\n"
    "  setp.eq.s32 %p14, %r3, 0; @%p14 bra HQ_BA_BN;\n"
    "  cvt.s64.s32 %rd30, %r2;\n"
    "  setp.eq.s32 %p14, %r3, 1;\n"
    "  @%p14 sub.s64 %rd31, %rd19, %rd29;\n"
    "  @%p14 add.s64 %rd31, %rd31, %rd30;\n"
    "  @%p14 sub.s64 %rd31, %rd31, 1;\n"
    "  @!%p14 mad.lo.s64 %rd31, %rd19, %rd30, %rd29;\n"
    "  shl.b64 %rd31, %rd31, 2; add.s64 %rd32, %rd13, %rd31; ld.global.f32 %f3, [%rd32]; add.rn.f32 %f4, %f4, %f3;\n"
    "HQ_BA_BN:\n"
    "  abs.f32 %f20, %f4; neg.f32 %f20, %f20; mul.rn.f32 %f20, %f20, 0f3FB8AA3B; ex2.approx.ftz.f32 %f20, %f20;\n"
    "  add.rn.f32 %f21, %f20, 0f3F800000; rcp.approx.ftz.f32 %f21, %f21; mul.rn.f32 %f22, %f20, %f21;\n"
    "  setp.ge.f32 %p13, %f4, 0f00000000;\n"
    "  selp.f32 %f23, %f21, %f22, %p13;\n"
    "  mul.rn.f32 %f6, %f4, %f23;\n"
    "  selp.f32 %f24, %f22, %f21, %p13;\n"
    "  fma.rn.f32 %f24, %f4, %f24, 0f3F800000; mul.rn.f32 %f8, %f23, %f24;\n"
    "  setp.gt.f32 %p13, %f4, 0f42AE0000; @%p13 mov.f32 %f6, %f4;\n"
    "  @%p13 mov.f32 %f8, 0f3F800000;\n"
    "  setp.lt.f32 %p13, %f4, 0fC2AE0000; @%p13 mov.f32 %f6, 0f00000000;\n"
    "  @%p13 mov.f32 %f8, 0f00000000;\n"
    "  setp.nan.f32 %p13, %f4, %f4; @%p13 mov.f32 %f6, %f4;\n"
    "  @%p13 mov.f32 %f8, %f4;\n"
    "  mul.rn.f32 %f9, %f7, %f1; mul.rn.f32 %f9, %f9, %f8;\n"
    "  mul.rn.f32 %f10, %f9, %f0;\n"
    "  @%p1 cvt.rn.bf16.f32 %h0, %f10;\n"
    "  @%p1 mov.b32 %u4, {%h2, %h0};\n"
    "  @%p1 mov.b32 %f10, %u4;\n"
    "  fma.rn.f32 %c0, %f10, %t0, %c0;\n"
    "  fma.rn.f32 %c1, %f10, %t1, %c1;\n"
    "  fma.rn.f32 %c2, %f10, %t2, %c2;\n"
    "  fma.rn.f32 %c3, %f10, %t3, %c3;\n"
    "  fma.rn.f32 %c4, %f10, %t4, %c4;\n"
    "  fma.rn.f32 %c5, %f10, %t5, %c5;\n"
    "  fma.rn.f32 %c6, %f10, %t6, %c6;\n"
    "  fma.rn.f32 %c7, %f10, %t7, %c7;\n"
    "  fma.rn.f32 %c8, %f10, %t8, %c8;\n"
    "  fma.rn.f32 %c9, %f10, %t9, %c9;\n"
    "  fma.rn.f32 %c10, %f10, %t10, %c10;\n"
    "  fma.rn.f32 %c11, %f10, %t11, %c11;\n"
    "  fma.rn.f32 %c12, %f10, %t12, %c12;\n"
    "  fma.rn.f32 %c13, %f10, %t13, %c13;\n"
    "  fma.rn.f32 %c14, %f10, %t14, %c14;\n"
    "  fma.rn.f32 %c15, %f10, %t15, %c15;\n"
    "  @!%p18 bra HQ_JNEXT;\n"
    "  setp.eq.s32 %p14, %r3, 0; @%p14 bra HQ_JNEXT;\n"
    "  cvt.s64.s32 %rd30, %r2;\n"
    "  setp.eq.s32 %p14, %r3, 1; @!%p14 bra HQ_DBD;\n"
    "  sub.s64 %rd31, %rd19, %rd29; add.s64 %rd31, %rd31, %rd30; sub.s64 %rd31, %rd31, 1;\n"
    "  @!%p16 bra HQ_DBG;\n"
    "  cvt.u32.u64 %r36, %rd31; shl.b32 %r36, %r36, 2; add.u32 %r36, %r34, %r36; red.shared.add.f32 [%r36], %f9;\n"
    "  bra HQ_JNEXT;\n"
    "HQ_DBD:\n"
    "  mad.lo.s64 %rd31, %rd19, %rd30, %rd29;\n"
    "HQ_DBG:\n"
    "  shl.b64 %rd31, %rd31, 2; add.s64 %rd32, %rd42, %rd31; red.global.add.f32 [%rd32], %f9;\n"
    "HQ_JNEXT:\n"
    "  add.u32 %r32, %r32, %r41; bra HQ_J;\n"
    "HQ_KNEXT:\n"
    "  add.s64 %rd24, %rd24, %rd16; bra HQ_KT;\n"
    "HQ_STORE:\n"
    "  @!%p26 bra HQ_RED_DONE;\n"
    "  bar.sync 0;\n"
    "  @%p24 bra HQ_RED_ST0;\n"
    "  add.u32 %r47, %r43, 0;\n"
    "  mov.u32 %r57, %r47;\n"
    "  st.shared.v4.f32 [%r57], {%c0, %c1, %c2, %c3};\n"
    "  add.u32 %r57, %r57, %r51;\n"
    "  st.shared.v4.f32 [%r57], {%c4, %c5, %c6, %c7};\n"
    "  add.u32 %r57, %r57, %r51;\n"
    "  st.shared.v4.f32 [%r57], {%c8, %c9, %c10, %c11};\n"
    "  add.u32 %r57, %r57, %r51;\n"
    "  st.shared.v4.f32 [%r57], {%c12, %c13, %c14, %c15};\n"
    "HQ_RED_ST0:\n"
    "  bar.sync 0;\n"
    "  @!%p24 bra HQ_RED_DONE;\n"
    "  mov.u32 %r49, 1;\n"
    "HQ_RED_L0:\n"
    "  setp.ge.u32 %p27, %r49, %r41; @%p27 bra HQ_RED_E0;\n"
    "  mad.lo.u32 %r47, %r49, %r46, %r42; add.u32 %r47, %r47, %r27;\n"
    "  mov.u32 %r57, %r47;\n"
    "  ld.shared.v4.f32 {%t0, %t1, %t2, %t3}, [%r57];\n"
    "  add.u32 %r57, %r57, %r51;\n"
    "  ld.shared.v4.f32 {%t4, %t5, %t6, %t7}, [%r57];\n"
    "  add.u32 %r57, %r57, %r51;\n"
    "  ld.shared.v4.f32 {%t8, %t9, %t10, %t11}, [%r57];\n"
    "  add.u32 %r57, %r57, %r51;\n"
    "  ld.shared.v4.f32 {%t12, %t13, %t14, %t15}, [%r57];\n"
    "  add.rn.f32 %c0, %c0, %t0;\n"
    "  add.rn.f32 %c1, %c1, %t1;\n"
    "  add.rn.f32 %c2, %c2, %t2;\n"
    "  add.rn.f32 %c3, %c3, %t3;\n"
    "  add.rn.f32 %c4, %c4, %t4;\n"
    "  add.rn.f32 %c5, %c5, %t5;\n"
    "  add.rn.f32 %c6, %c6, %t6;\n"
    "  add.rn.f32 %c7, %c7, %t7;\n"
    "  add.rn.f32 %c8, %c8, %t8;\n"
    "  add.rn.f32 %c9, %c9, %t9;\n"
    "  add.rn.f32 %c10, %c10, %t10;\n"
    "  add.rn.f32 %c11, %c11, %t11;\n"
    "  add.rn.f32 %c12, %c12, %t12;\n"
    "  add.rn.f32 %c13, %c13, %t13;\n"
    "  add.rn.f32 %c14, %c14, %t14;\n"
    "  add.rn.f32 %c15, %c15, %t15;\n"
    "  add.u32 %r49, %r49, 1; bra HQ_RED_L0;\n"
    "HQ_RED_E0:\n"
    "HQ_RED_DONE:\n"
    "  @!%p24 bra HQ_SNEXT;\n"
    "  add.s64 %rd21, %rd8, %rd19; mad.lo.s64 %rd21, %rd21, %rd12, %rd14; shl.b64 %rd21, %rd21, 2; add.s64 %rd20, %rd5, %rd21;\n"
    "  @!%p9 bra HQ_SF_D;\n"
    "  @!%p4 bra HQ_SF_FS;\n"
    "  @!%p28 bra HQ_SF_V0;\n"
    "  mul.wide.u32 %rd43, %r52, 4; add.s64 %rd43, %rd20, %rd43;\n"
    "  st.global.v4.f32 [%rd43], {%c0, %c1, %c2, %c3};\n"
    "HQ_SF_V0:\n"
    "  @!%p29 bra HQ_SF_V1;\n"
    "  mul.wide.u32 %rd43, %r53, 4; add.s64 %rd43, %rd20, %rd43;\n"
    "  st.global.v4.f32 [%rd43], {%c4, %c5, %c6, %c7};\n"
    "HQ_SF_V1:\n"
    "  @!%p30 bra HQ_SF_V2;\n"
    "  mul.wide.u32 %rd43, %r54, 4; add.s64 %rd43, %rd20, %rd43;\n"
    "  st.global.v4.f32 [%rd43], {%c8, %c9, %c10, %c11};\n"
    "HQ_SF_V2:\n"
    "  @!%p31 bra HQ_SF_V3;\n"
    "  mul.wide.u32 %rd43, %r55, 4; add.s64 %rd43, %rd20, %rd43;\n"
    "  st.global.v4.f32 [%rd43], {%c12, %c13, %c14, %c15};\n"
    "HQ_SF_V3:\n"
    "  bra HQ_SF_D;\n"
    "HQ_SF_FS:\n"
    "  mul.wide.u32 %rd43, %r52, 4; add.s64 %rd43, %rd20, %rd43;\n"
    "  add.u32 %r56, %r52, 0; setp.lt.u32 %p12, %r56, %r1; @%p12 st.global.f32 [%rd43+0], %c0;\n"
    "  add.u32 %r56, %r52, 1; setp.lt.u32 %p12, %r56, %r1; @%p12 st.global.f32 [%rd43+4], %c1;\n"
    "  add.u32 %r56, %r52, 2; setp.lt.u32 %p12, %r56, %r1; @%p12 st.global.f32 [%rd43+8], %c2;\n"
    "  add.u32 %r56, %r52, 3; setp.lt.u32 %p12, %r56, %r1; @%p12 st.global.f32 [%rd43+12], %c3;\n"
    "  mul.wide.u32 %rd43, %r53, 4; add.s64 %rd43, %rd20, %rd43;\n"
    "  add.u32 %r56, %r53, 0; setp.lt.u32 %p12, %r56, %r1; @%p12 st.global.f32 [%rd43+0], %c4;\n"
    "  add.u32 %r56, %r53, 1; setp.lt.u32 %p12, %r56, %r1; @%p12 st.global.f32 [%rd43+4], %c5;\n"
    "  add.u32 %r56, %r53, 2; setp.lt.u32 %p12, %r56, %r1; @%p12 st.global.f32 [%rd43+8], %c6;\n"
    "  add.u32 %r56, %r53, 3; setp.lt.u32 %p12, %r56, %r1; @%p12 st.global.f32 [%rd43+12], %c7;\n"
    "  mul.wide.u32 %rd43, %r54, 4; add.s64 %rd43, %rd20, %rd43;\n"
    "  add.u32 %r56, %r54, 0; setp.lt.u32 %p12, %r56, %r1; @%p12 st.global.f32 [%rd43+0], %c8;\n"
    "  add.u32 %r56, %r54, 1; setp.lt.u32 %p12, %r56, %r1; @%p12 st.global.f32 [%rd43+4], %c9;\n"
    "  add.u32 %r56, %r54, 2; setp.lt.u32 %p12, %r56, %r1; @%p12 st.global.f32 [%rd43+8], %c10;\n"
    "  add.u32 %r56, %r54, 3; setp.lt.u32 %p12, %r56, %r1; @%p12 st.global.f32 [%rd43+12], %c11;\n"
    "  mul.wide.u32 %rd43, %r55, 4; add.s64 %rd43, %rd20, %rd43;\n"
    "  add.u32 %r56, %r55, 0; setp.lt.u32 %p12, %r56, %r1; @%p12 st.global.f32 [%rd43+0], %c12;\n"
    "  add.u32 %r56, %r55, 1; setp.lt.u32 %p12, %r56, %r1; @%p12 st.global.f32 [%rd43+4], %c13;\n"
    "  add.u32 %r56, %r55, 2; setp.lt.u32 %p12, %r56, %r1; @%p12 st.global.f32 [%rd43+8], %c14;\n"
    "  add.u32 %r56, %r55, 3; setp.lt.u32 %p12, %r56, %r1; @%p12 st.global.f32 [%rd43+12], %c15;\n"
    "HQ_SF_D:\n"
    "HQ_SNEXT:\n"
    "  add.s64 %rd17, %rd17, %rd18; bra HQ_QT;\n"
    "HQ_FLUSH:\n"
    "  @!%p16 bra HQ_END;\n"
    "  bar.sync 0;\n"
    "  mov.u32 %r36, %r12;\n"
    "HQ_FL:\n"
    "  setp.ge.s32 %p12, %r36, %r35; @%p12 bra HQ_END;\n"
    "  shl.b32 %r37, %r36, 2; add.u32 %r38, %r34, %r37; ld.shared.f32 %f11, [%r38];\n"
    "  setp.ne.f32 %p13, %f11, 0f00000000; setp.nan.f32 %p14, %f11, %f11; or.pred %p13, %p13, %p14;\n"
    "  cvt.u64.u32 %rd33, %r37; add.s64 %rd33, %rd42, %rd33;\n"
    "  @%p13 red.global.add.f32 [%rd33], %f11;\n"
    "  add.u32 %r36, %r36, %r15; bra HQ_FL;\n"
    "HQ_END: ret;\n"
    "}\n"
    "\n"
    /* 13. alien_pr_hstu_dkv: HSTU backward, key-row pass. Block = KS query splits x QB key rows x G lanes of (b, h); */
    /*     Q / dO tiles of QB queries staged in shared memory over i >= j (causal) or all i. dV_j = sum_i W_ij * dO_i, */
    /*     dK_j = sum_i (ds_raw * scale) * q_i with the same recomputed s / dW and bf16 operand rounding as */
    /*     alien_pr_hstu_dq; split partials summed in split order. f32 dK / dV output. */
    ".visible .entry alien_pr_hstu_dkv(\n"
    "  .param .u64 p_q, .param .u64 p_k, .param .u64 p_v, .param .u64 p_off, .param .u64 p_bias, .param .u64 p_out,\n"
    "  .param .u64 p_do, .param .u64 p_dbias, .param .s64 p_totL,\n"
    "  .param .s32 p_H, .param .s32 p_D, .param .s32 p_maxS, .param .s32 p_bmode, .param .s32 p_biasH,\n"
    "  .param .s32 p_dBb, .param .s32 p_dHb, .param .s32 p_norm, .param .s32 p_causal, .param .s32 p_bf16,\n"
    "  .param .s32 p_off64, .param .s32 p_lgG, .param .s32 p_smdb, .param .f32 p_scale\n"
    ") .maxntid 256, 1, 1 .minnctapersm 1 {\n"
    "  .reg .pred %p<32>; .reg .b32 %r<64>; .reg .b64 %rd<48>; .reg .f32 %f<32>; .reg .b16 %h<4>; .reg .b32 %u<8>;\n"
    "  .reg .f32 %a<16>; .reg .f32 %b<16>; .reg .f32 %c<16>; .reg .f32 %t<16>;\n"
    "  .reg .f32 %kv<16>;\n"
    "  .reg .f32 %y<16>;\n"
    "  ld.param.u64 %rd0, [p_q]; ld.param.u64 %rd1, [p_k]; ld.param.u64 %rd2, [p_v]; ld.param.u64 %rd3, [p_off];\n"
    "  ld.param.u64 %rd4, [p_bias]; ld.param.u64 %rd5, [p_out]; ld.param.u64 %rd40, [p_do]; ld.param.u64 %rd41, [p_dbias];\n"
    "  ld.param.s64 %rd6, [p_totL];\n"
    "  ld.param.s32 %r0, [p_H]; ld.param.s32 %r1, [p_D]; ld.param.s32 %r2, [p_maxS]; ld.param.s32 %r3, [p_bmode];\n"
    "  ld.param.s32 %r4, [p_biasH]; ld.param.s32 %r5, [p_dBb]; ld.param.s32 %r6, [p_dHb]; ld.param.s32 %r7, [p_norm];\n"
    "  ld.param.s32 %r8, [p_causal]; ld.param.s32 %r9, [p_bf16]; ld.param.s32 %r10, [p_off64]; ld.param.s32 %r11, [p_lgG];\n"
    "  ld.param.s32 %r30, [p_smdb]; ld.param.f32 %f0, [p_scale];\n"
    "  mov.u32 %r12, %tid.x; mov.u32 %r13, %ctaid.y; mov.u32 %r14, %ctaid.z; mov.u32 %r15, %ntid.x;\n"
    "  mov.u32 %r16, 1; shl.b32 %r16, %r16, %r11; sub.u32 %r18, %r16, 1; and.b32 %r18, %r12, %r18;\n"
    "  setp.eq.s32 %p25, %r11, 4; selp.b32 %r44, 4, 5, %p25; mov.u32 %r19, 1; shl.b32 %r19, %r19, %r44;\n"
    "  shr.u32 %r17, %r12, %r11; sub.u32 %r45, %r19, 1; and.b32 %r17, %r17, %r45;\n"
    "  add.u32 %r45, %r11, %r44; shr.u32 %r40, %r12, %r45; shr.u32 %r41, %r15, %r45;\n"
    "  setp.eq.u32 %p24, %r40, 0; setp.gt.u32 %p26, %r41, 1;\n"
    "  setp.ne.s32 %p1, %r9, 0; setp.ne.s32 %p2, %r10, 0; setp.ne.s32 %p3, %r8, 0;\n"
    "  and.b32 %r20, %r1, 3; setp.eq.s32 %p4, %r20, 0;\n"
    "  setp.ge.s32 %p5, %r11, 1; setp.ge.s32 %p6, %r11, 2; setp.ge.s32 %p7, %r11, 3; setp.ge.s32 %p8, %r11, 4;\n"
    "  mov.b16 %h2, 0;\n"
    "  cvt.u64.u32 %rd7, %r14;\n"
    "  @%p2 shl.b64 %rd9, %rd7, 3;\n"
    "  @!%p2 shl.b64 %rd9, %rd7, 2;\n"
    "  add.s64 %rd9, %rd3, %rd9;\n"
    "  @%p2 ld.global.s64 %rd8, [%rd9];\n"
    "  @!%p2 ld.global.s32 %r20, [%rd9];\n"
    "  @!%p2 cvt.s64.s32 %rd8, %r20;\n"
    "  add.s64 %rd9, %rd7, 1;\n"
    "  @%p2 shl.b64 %rd11, %rd9, 3;\n"
    "  @!%p2 shl.b64 %rd11, %rd9, 2;\n"
    "  add.s64 %rd11, %rd3, %rd11;\n"
    "  @%p2 ld.global.s64 %rd10, [%rd11];\n"
    "  @!%p2 ld.global.s32 %r20, [%rd11];\n"
    "  @!%p2 cvt.s64.s32 %rd10, %r20;\n"
    "  sub.s64 %rd11, %rd10, %rd8;\n"
    "  setp.lt.s64 %p12, %rd8, 0; setp.lt.s64 %p13, %rd10, %rd8; or.pred %p12, %p12, %p13;\n"
    "  setp.gt.s64 %p13, %rd10, %rd6; or.pred %p12, %p12, %p13;\n"
    "  cvt.s64.s32 %rd9, %r2; setp.gt.s64 %p13, %rd11, %rd9; setp.ne.s32 %p14, %r3, 0; and.pred %p13, %p13, %p14; or.pred %p12, %p12, %p13;\n"
    "  @%p12 bra HK_END;\n"
    "  mul.wide.s32 %rd12, %r0, %r1;\n"
    "  selp.b32 %r20, 1, 2, %p1;\n"
    "  mov.f32 %f1, 0f3F800000;\n"
    "  setp.eq.s32 %p12, %r7, 0; @!%p12 bra HK_NM1;\n"
    "  cvt.rn.f32.s32 %f2, %r2; setp.gt.s32 %p13, %r2, 0; div.rn.f32 %f1, 0f3F800000, %f2; @!%p13 mov.f32 %f1, 0f00000000;\n"
    "  bra HK_NMD;\n"
    "HK_NM1:\n"
    "  setp.eq.s32 %p12, %r7, 1; @!%p12 bra HK_NMD;\n"
    "  cvt.rn.f32.s64 %f2, %rd11; setp.gt.s64 %p13, %rd11, 0; div.rn.f32 %f1, 0f3F800000, %f2; @!%p13 mov.f32 %f1, 0f00000000;\n"
    "HK_NMD:\n"
    "  mov.u64 %rd13, 0; mov.u64 %rd42, 0;\n"
    "  cvt.s64.s32 %rd14, %r2;\n"
    "  setp.eq.s32 %p12, %r3, 1; @!%p12 bra HK_BD;\n"
    "  setp.eq.s32 %p13, %r4, 1; selp.b32 %r21, 0, %r13, %p13; cvt.s64.s32 %rd15, %r21;\n"
    "  shl.b64 %rd16, %rd14, 1; sub.s64 %rd16, %rd16, 1;\n"
    "  mul.lo.s64 %rd15, %rd15, %rd16; shl.b64 %rd15, %rd15, 2; add.s64 %rd13, %rd4, %rd15; add.s64 %rd42, %rd41, %rd15;\n"
    "  bra HK_BOK;\n"
    "HK_BD:\n"
    "  setp.eq.s32 %p12, %r3, 2; @!%p12 bra HK_BOK;\n"
    "  setp.ne.s32 %p13, %r6, 0; selp.b32 %r21, %r0, 1, %p13; selp.b32 %r23, %r13, 0, %p13;\n"
    "  setp.ne.s32 %p14, %r5, 0; selp.b32 %r24, %r14, 0, %p14;\n"
    /* Dense bias block b * H + h in 64 bits: B * H can exceed INT32_MAX. */
    "  mul.wide.u32 %rd15, %r24, %r21; cvt.u64.u32 %rd16, %r23; add.u64 %rd15, %rd15, %rd16;\n"
    "  mul.lo.s64 %rd16, %rd14, %rd14; mul.lo.s64 %rd15, %rd15, %rd16; shl.b64 %rd15, %rd15, 2;\n"
    "  add.s64 %rd13, %rd4, %rd15; add.s64 %rd42, %rd41, %rd15;\n"
    "HK_BOK:\n"
    "  shl.b32 %r52, %r18, 2; shl.b32 %r58, %r16, 2;\n"
    "  add.u32 %r53, %r52, %r58; add.u32 %r54, %r53, %r58; add.u32 %r55, %r54, %r58;\n"
    "  setp.lt.u32 %p28, %r52, %r1; setp.lt.u32 %p29, %r53, %r1; setp.lt.u32 %p30, %r54, %r1; setp.lt.u32 %p31, %r55, %r1;\n"
    "  mul.wide.s32 %rd14, %r13, %r1;\n"
    "  mov.u32 %r23, smem_pr; shl.b32 %r24, %r16, 6; shl.b32 %r25, %r18, 4; shl.b32 %r51, %r16, 4;\n"
    "  mul.lo.u32 %r26, %r19, %r24; add.u32 %r26, %r23, %r26;\n"
    "  mad.lo.u32 %r27, %r17, %r24, %r25;\n"
    "  mul.lo.u32 %r42, %r19, %r24; shl.b32 %r42, %r42, 1; add.u32 %r42, %r23, %r42;\n"
    "  mul.lo.u32 %r46, %r19, %r24; mul.lo.u32 %r43, %r40, %r46; add.u32 %r43, %r43, %r27; add.u32 %r43, %r42, %r43;\n"
    "  cvt.u64.u32 %rd16, %r19;\n"
    "  mov.u32 %r28, %ctaid.x; mul.wide.u32 %rd17, %r28, %r19;\n"
    "  mov.u32 %r28, %nctaid.x; mul.wide.u32 %rd18, %r28, %r19;\n"
    "HK_KT0:\n"
    "  setp.ge.s64 %p12, %rd17, %rd11; @%p12 bra HK_END;\n"
    "  cvt.u64.u32 %rd19, %r17; add.s64 %rd19, %rd17, %rd19; setp.lt.s64 %p9, %rd19, %rd11;\n"
    "  add.s64 %rd21, %rd8, %rd19; mad.lo.s64 %rd21, %rd21, %rd12, %rd14; shl.b64 %rd21, %rd21, %r20; add.s64 %rd20, %rd1, %rd21;\n"
    "  mov.f32 %a0, 0f00000000; mov.f32 %a1, 0f00000000; mov.f32 %a2, 0f00000000; mov.f32 %a3, 0f00000000;\n"
    "  mov.f32 %a4, 0f00000000; mov.f32 %a5, 0f00000000; mov.f32 %a6, 0f00000000; mov.f32 %a7, 0f00000000;\n"
    "  mov.f32 %a8, 0f00000000; mov.f32 %a9, 0f00000000; mov.f32 %a10, 0f00000000; mov.f32 %a11, 0f00000000;\n"
    "  mov.f32 %a12, 0f00000000; mov.f32 %a13, 0f00000000; mov.f32 %a14, 0f00000000; mov.f32 %a15, 0f00000000;\n"
    "  @!%p9 bra HK_LK_D;\n"
    "  @%p1 bra HK_LK_BF;\n"
    "  @!%p4 bra HK_LK_FS;\n"
    "  @!%p28 bra HK_LK_V0;\n"
    "  mul.wide.u32 %rd43, %r52, 4; add.s64 %rd43, %rd20, %rd43;\n"
    "  ld.global.v4.f32 {%a0, %a1, %a2, %a3}, [%rd43];\n"
    "HK_LK_V0:\n"
    "  @!%p29 bra HK_LK_V1;\n"
    "  mul.wide.u32 %rd43, %r53, 4; add.s64 %rd43, %rd20, %rd43;\n"
    "  ld.global.v4.f32 {%a4, %a5, %a6, %a7}, [%rd43];\n"
    "HK_LK_V1:\n"
    "  @!%p30 bra HK_LK_V2;\n"
    "  mul.wide.u32 %rd43, %r54, 4; add.s64 %rd43, %rd20, %rd43;\n"
    "  ld.global.v4.f32 {%a8, %a9, %a10, %a11}, [%rd43];\n"
    "HK_LK_V2:\n"
    "  @!%p31 bra HK_LK_V3;\n"
    "  mul.wide.u32 %rd43, %r55, 4; add.s64 %rd43, %rd20, %rd43;\n"
    "  ld.global.v4.f32 {%a12, %a13, %a14, %a15}, [%rd43];\n"
    "HK_LK_V3:\n"
    "  bra HK_LK_D;\n"
    "HK_LK_FS:\n"
    "  mul.wide.u32 %rd43, %r52, 4; add.s64 %rd43, %rd20, %rd43;\n"
    "  add.u32 %r56, %r52, 0; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %a0, [%rd43+0];\n"
    "  add.u32 %r56, %r52, 1; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %a1, [%rd43+4];\n"
    "  add.u32 %r56, %r52, 2; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %a2, [%rd43+8];\n"
    "  add.u32 %r56, %r52, 3; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %a3, [%rd43+12];\n"
    "  mul.wide.u32 %rd43, %r53, 4; add.s64 %rd43, %rd20, %rd43;\n"
    "  add.u32 %r56, %r53, 0; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %a4, [%rd43+0];\n"
    "  add.u32 %r56, %r53, 1; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %a5, [%rd43+4];\n"
    "  add.u32 %r56, %r53, 2; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %a6, [%rd43+8];\n"
    "  add.u32 %r56, %r53, 3; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %a7, [%rd43+12];\n"
    "  mul.wide.u32 %rd43, %r54, 4; add.s64 %rd43, %rd20, %rd43;\n"
    "  add.u32 %r56, %r54, 0; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %a8, [%rd43+0];\n"
    "  add.u32 %r56, %r54, 1; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %a9, [%rd43+4];\n"
    "  add.u32 %r56, %r54, 2; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %a10, [%rd43+8];\n"
    "  add.u32 %r56, %r54, 3; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %a11, [%rd43+12];\n"
    "  mul.wide.u32 %rd43, %r55, 4; add.s64 %rd43, %rd20, %rd43;\n"
    "  add.u32 %r56, %r55, 0; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %a12, [%rd43+0];\n"
    "  add.u32 %r56, %r55, 1; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %a13, [%rd43+4];\n"
    "  add.u32 %r56, %r55, 2; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %a14, [%rd43+8];\n"
    "  add.u32 %r56, %r55, 3; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %a15, [%rd43+12];\n"
    "  bra HK_LK_D;\n"
    "HK_LK_BF:\n"
    "  @!%p4 bra HK_LK_BS;\n"
    "  @!%p28 bra HK_LK_W0;\n"
    "  mul.wide.u32 %rd43, %r52, 2; add.s64 %rd43, %rd20, %rd43;\n"
    "  ld.global.v2.b32 {%u0, %u1}, [%rd43];\n"
    "  shl.b32 %u4, %u0, 16; and.b32 %u5, %u0, 0xffff0000; mov.b32 %a0, %u4; mov.b32 %a1, %u5;\n"
    "  shl.b32 %u4, %u1, 16; and.b32 %u5, %u1, 0xffff0000; mov.b32 %a2, %u4; mov.b32 %a3, %u5;\n"
    "HK_LK_W0:\n"
    "  @!%p29 bra HK_LK_W1;\n"
    "  mul.wide.u32 %rd43, %r53, 2; add.s64 %rd43, %rd20, %rd43;\n"
    "  ld.global.v2.b32 {%u0, %u1}, [%rd43];\n"
    "  shl.b32 %u4, %u0, 16; and.b32 %u5, %u0, 0xffff0000; mov.b32 %a4, %u4; mov.b32 %a5, %u5;\n"
    "  shl.b32 %u4, %u1, 16; and.b32 %u5, %u1, 0xffff0000; mov.b32 %a6, %u4; mov.b32 %a7, %u5;\n"
    "HK_LK_W1:\n"
    "  @!%p30 bra HK_LK_W2;\n"
    "  mul.wide.u32 %rd43, %r54, 2; add.s64 %rd43, %rd20, %rd43;\n"
    "  ld.global.v2.b32 {%u0, %u1}, [%rd43];\n"
    "  shl.b32 %u4, %u0, 16; and.b32 %u5, %u0, 0xffff0000; mov.b32 %a8, %u4; mov.b32 %a9, %u5;\n"
    "  shl.b32 %u4, %u1, 16; and.b32 %u5, %u1, 0xffff0000; mov.b32 %a10, %u4; mov.b32 %a11, %u5;\n"
    "HK_LK_W2:\n"
    "  @!%p31 bra HK_LK_W3;\n"
    "  mul.wide.u32 %rd43, %r55, 2; add.s64 %rd43, %rd20, %rd43;\n"
    "  ld.global.v2.b32 {%u0, %u1}, [%rd43];\n"
    "  shl.b32 %u4, %u0, 16; and.b32 %u5, %u0, 0xffff0000; mov.b32 %a12, %u4; mov.b32 %a13, %u5;\n"
    "  shl.b32 %u4, %u1, 16; and.b32 %u5, %u1, 0xffff0000; mov.b32 %a14, %u4; mov.b32 %a15, %u5;\n"
    "HK_LK_W3:\n"
    "  bra HK_LK_D;\n"
    "HK_LK_BS:\n"
    "  mul.wide.u32 %rd43, %r52, 2; add.s64 %rd43, %rd20, %rd43;\n"
    "  add.u32 %r56, %r52, 0; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+0]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %a0, %u4;\n"
    "  add.u32 %r56, %r52, 1; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+2]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %a1, %u4;\n"
    "  add.u32 %r56, %r52, 2; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+4]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %a2, %u4;\n"
    "  add.u32 %r56, %r52, 3; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+6]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %a3, %u4;\n"
    "  mul.wide.u32 %rd43, %r53, 2; add.s64 %rd43, %rd20, %rd43;\n"
    "  add.u32 %r56, %r53, 0; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+0]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %a4, %u4;\n"
    "  add.u32 %r56, %r53, 1; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+2]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %a5, %u4;\n"
    "  add.u32 %r56, %r53, 2; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+4]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %a6, %u4;\n"
    "  add.u32 %r56, %r53, 3; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+6]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %a7, %u4;\n"
    "  mul.wide.u32 %rd43, %r54, 2; add.s64 %rd43, %rd20, %rd43;\n"
    "  add.u32 %r56, %r54, 0; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+0]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %a8, %u4;\n"
    "  add.u32 %r56, %r54, 1; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+2]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %a9, %u4;\n"
    "  add.u32 %r56, %r54, 2; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+4]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %a10, %u4;\n"
    "  add.u32 %r56, %r54, 3; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+6]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %a11, %u4;\n"
    "  mul.wide.u32 %rd43, %r55, 2; add.s64 %rd43, %rd20, %rd43;\n"
    "  add.u32 %r56, %r55, 0; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+0]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %a12, %u4;\n"
    "  add.u32 %r56, %r55, 1; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+2]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %a13, %u4;\n"
    "  add.u32 %r56, %r55, 2; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+4]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %a14, %u4;\n"
    "  add.u32 %r56, %r55, 3; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+6]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %a15, %u4;\n"
    "HK_LK_D:\n"
    "  add.s64 %rd21, %rd8, %rd19; mad.lo.s64 %rd21, %rd21, %rd12, %rd14; shl.b64 %rd21, %rd21, %r20; add.s64 %rd20, %rd2, %rd21;\n"
    "  mov.f32 %b0, 0f00000000; mov.f32 %b1, 0f00000000; mov.f32 %b2, 0f00000000; mov.f32 %b3, 0f00000000;\n"
    "  mov.f32 %b4, 0f00000000; mov.f32 %b5, 0f00000000; mov.f32 %b6, 0f00000000; mov.f32 %b7, 0f00000000;\n"
    "  mov.f32 %b8, 0f00000000; mov.f32 %b9, 0f00000000; mov.f32 %b10, 0f00000000; mov.f32 %b11, 0f00000000;\n"
    "  mov.f32 %b12, 0f00000000; mov.f32 %b13, 0f00000000; mov.f32 %b14, 0f00000000; mov.f32 %b15, 0f00000000;\n"
    "  @!%p9 bra HK_LV_D;\n"
    "  @%p1 bra HK_LV_BF;\n"
    "  @!%p4 bra HK_LV_FS;\n"
    "  @!%p28 bra HK_LV_V0;\n"
    "  mul.wide.u32 %rd43, %r52, 4; add.s64 %rd43, %rd20, %rd43;\n"
    "  ld.global.v4.f32 {%b0, %b1, %b2, %b3}, [%rd43];\n"
    "HK_LV_V0:\n"
    "  @!%p29 bra HK_LV_V1;\n"
    "  mul.wide.u32 %rd43, %r53, 4; add.s64 %rd43, %rd20, %rd43;\n"
    "  ld.global.v4.f32 {%b4, %b5, %b6, %b7}, [%rd43];\n"
    "HK_LV_V1:\n"
    "  @!%p30 bra HK_LV_V2;\n"
    "  mul.wide.u32 %rd43, %r54, 4; add.s64 %rd43, %rd20, %rd43;\n"
    "  ld.global.v4.f32 {%b8, %b9, %b10, %b11}, [%rd43];\n"
    "HK_LV_V2:\n"
    "  @!%p31 bra HK_LV_V3;\n"
    "  mul.wide.u32 %rd43, %r55, 4; add.s64 %rd43, %rd20, %rd43;\n"
    "  ld.global.v4.f32 {%b12, %b13, %b14, %b15}, [%rd43];\n"
    "HK_LV_V3:\n"
    "  bra HK_LV_D;\n"
    "HK_LV_FS:\n"
    "  mul.wide.u32 %rd43, %r52, 4; add.s64 %rd43, %rd20, %rd43;\n"
    "  add.u32 %r56, %r52, 0; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %b0, [%rd43+0];\n"
    "  add.u32 %r56, %r52, 1; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %b1, [%rd43+4];\n"
    "  add.u32 %r56, %r52, 2; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %b2, [%rd43+8];\n"
    "  add.u32 %r56, %r52, 3; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %b3, [%rd43+12];\n"
    "  mul.wide.u32 %rd43, %r53, 4; add.s64 %rd43, %rd20, %rd43;\n"
    "  add.u32 %r56, %r53, 0; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %b4, [%rd43+0];\n"
    "  add.u32 %r56, %r53, 1; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %b5, [%rd43+4];\n"
    "  add.u32 %r56, %r53, 2; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %b6, [%rd43+8];\n"
    "  add.u32 %r56, %r53, 3; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %b7, [%rd43+12];\n"
    "  mul.wide.u32 %rd43, %r54, 4; add.s64 %rd43, %rd20, %rd43;\n"
    "  add.u32 %r56, %r54, 0; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %b8, [%rd43+0];\n"
    "  add.u32 %r56, %r54, 1; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %b9, [%rd43+4];\n"
    "  add.u32 %r56, %r54, 2; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %b10, [%rd43+8];\n"
    "  add.u32 %r56, %r54, 3; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %b11, [%rd43+12];\n"
    "  mul.wide.u32 %rd43, %r55, 4; add.s64 %rd43, %rd20, %rd43;\n"
    "  add.u32 %r56, %r55, 0; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %b12, [%rd43+0];\n"
    "  add.u32 %r56, %r55, 1; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %b13, [%rd43+4];\n"
    "  add.u32 %r56, %r55, 2; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %b14, [%rd43+8];\n"
    "  add.u32 %r56, %r55, 3; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %b15, [%rd43+12];\n"
    "  bra HK_LV_D;\n"
    "HK_LV_BF:\n"
    "  @!%p4 bra HK_LV_BS;\n"
    "  @!%p28 bra HK_LV_W0;\n"
    "  mul.wide.u32 %rd43, %r52, 2; add.s64 %rd43, %rd20, %rd43;\n"
    "  ld.global.v2.b32 {%u0, %u1}, [%rd43];\n"
    "  shl.b32 %u4, %u0, 16; and.b32 %u5, %u0, 0xffff0000; mov.b32 %b0, %u4; mov.b32 %b1, %u5;\n"
    "  shl.b32 %u4, %u1, 16; and.b32 %u5, %u1, 0xffff0000; mov.b32 %b2, %u4; mov.b32 %b3, %u5;\n"
    "HK_LV_W0:\n"
    "  @!%p29 bra HK_LV_W1;\n"
    "  mul.wide.u32 %rd43, %r53, 2; add.s64 %rd43, %rd20, %rd43;\n"
    "  ld.global.v2.b32 {%u0, %u1}, [%rd43];\n"
    "  shl.b32 %u4, %u0, 16; and.b32 %u5, %u0, 0xffff0000; mov.b32 %b4, %u4; mov.b32 %b5, %u5;\n"
    "  shl.b32 %u4, %u1, 16; and.b32 %u5, %u1, 0xffff0000; mov.b32 %b6, %u4; mov.b32 %b7, %u5;\n"
    "HK_LV_W1:\n"
    "  @!%p30 bra HK_LV_W2;\n"
    "  mul.wide.u32 %rd43, %r54, 2; add.s64 %rd43, %rd20, %rd43;\n"
    "  ld.global.v2.b32 {%u0, %u1}, [%rd43];\n"
    "  shl.b32 %u4, %u0, 16; and.b32 %u5, %u0, 0xffff0000; mov.b32 %b8, %u4; mov.b32 %b9, %u5;\n"
    "  shl.b32 %u4, %u1, 16; and.b32 %u5, %u1, 0xffff0000; mov.b32 %b10, %u4; mov.b32 %b11, %u5;\n"
    "HK_LV_W2:\n"
    "  @!%p31 bra HK_LV_W3;\n"
    "  mul.wide.u32 %rd43, %r55, 2; add.s64 %rd43, %rd20, %rd43;\n"
    "  ld.global.v2.b32 {%u0, %u1}, [%rd43];\n"
    "  shl.b32 %u4, %u0, 16; and.b32 %u5, %u0, 0xffff0000; mov.b32 %b12, %u4; mov.b32 %b13, %u5;\n"
    "  shl.b32 %u4, %u1, 16; and.b32 %u5, %u1, 0xffff0000; mov.b32 %b14, %u4; mov.b32 %b15, %u5;\n"
    "HK_LV_W3:\n"
    "  bra HK_LV_D;\n"
    "HK_LV_BS:\n"
    "  mul.wide.u32 %rd43, %r52, 2; add.s64 %rd43, %rd20, %rd43;\n"
    "  add.u32 %r56, %r52, 0; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+0]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %b0, %u4;\n"
    "  add.u32 %r56, %r52, 1; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+2]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %b1, %u4;\n"
    "  add.u32 %r56, %r52, 2; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+4]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %b2, %u4;\n"
    "  add.u32 %r56, %r52, 3; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+6]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %b3, %u4;\n"
    "  mul.wide.u32 %rd43, %r53, 2; add.s64 %rd43, %rd20, %rd43;\n"
    "  add.u32 %r56, %r53, 0; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+0]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %b4, %u4;\n"
    "  add.u32 %r56, %r53, 1; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+2]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %b5, %u4;\n"
    "  add.u32 %r56, %r53, 2; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+4]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %b6, %u4;\n"
    "  add.u32 %r56, %r53, 3; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+6]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %b7, %u4;\n"
    "  mul.wide.u32 %rd43, %r54, 2; add.s64 %rd43, %rd20, %rd43;\n"
    "  add.u32 %r56, %r54, 0; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+0]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %b8, %u4;\n"
    "  add.u32 %r56, %r54, 1; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+2]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %b9, %u4;\n"
    "  add.u32 %r56, %r54, 2; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+4]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %b10, %u4;\n"
    "  add.u32 %r56, %r54, 3; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+6]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %b11, %u4;\n"
    "  mul.wide.u32 %rd43, %r55, 2; add.s64 %rd43, %rd20, %rd43;\n"
    "  add.u32 %r56, %r55, 0; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+0]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %b12, %u4;\n"
    "  add.u32 %r56, %r55, 1; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+2]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %b13, %u4;\n"
    "  add.u32 %r56, %r55, 2; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+4]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %b14, %u4;\n"
    "  add.u32 %r56, %r55, 3; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+6]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %b15, %u4;\n"
    "HK_LV_D:\n"
    "  mov.f32 %c0, 0f00000000; mov.f32 %c1, 0f00000000; mov.f32 %c2, 0f00000000; mov.f32 %c3, 0f00000000;\n"
    "  mov.f32 %c4, 0f00000000; mov.f32 %c5, 0f00000000; mov.f32 %c6, 0f00000000; mov.f32 %c7, 0f00000000;\n"
    "  mov.f32 %c8, 0f00000000; mov.f32 %c9, 0f00000000; mov.f32 %c10, 0f00000000; mov.f32 %c11, 0f00000000;\n"
    "  mov.f32 %c12, 0f00000000; mov.f32 %c13, 0f00000000; mov.f32 %c14, 0f00000000; mov.f32 %c15, 0f00000000;\n"
    "  mov.f32 %y0, 0f00000000; mov.f32 %y1, 0f00000000; mov.f32 %y2, 0f00000000; mov.f32 %y3, 0f00000000;\n"
    "  mov.f32 %y4, 0f00000000; mov.f32 %y5, 0f00000000; mov.f32 %y6, 0f00000000; mov.f32 %y7, 0f00000000;\n"
    "  mov.f32 %y8, 0f00000000; mov.f32 %y9, 0f00000000; mov.f32 %y10, 0f00000000; mov.f32 %y11, 0f00000000;\n"
    "  mov.f32 %y12, 0f00000000; mov.f32 %y13, 0f00000000; mov.f32 %y14, 0f00000000; mov.f32 %y15, 0f00000000;\n"
    "  mov.s64 %rd24, 0;\n"
    "  @%p3 mov.s64 %rd24, %rd17;\n"
    "HK_QT:\n"
    "  setp.ge.s64 %p12, %rd24, %rd11; @%p12 bra HK_STORE;\n"
    "  bar.sync 0;\n"
    "  cvt.u64.u32 %rd25, %r17; add.s64 %rd25, %rd24, %rd25; setp.lt.s64 %p10, %rd25, %rd11;\n"
    "  @!%p24 bra HK_LQ_SKIP;\n"
    "  add.s64 %rd27, %rd8, %rd25; mad.lo.s64 %rd27, %rd27, %rd12, %rd14; shl.b64 %rd27, %rd27, %r20; add.s64 %rd26, %rd0, %rd27;\n"
    "  mov.f32 %t0, 0f00000000; mov.f32 %t1, 0f00000000; mov.f32 %t2, 0f00000000; mov.f32 %t3, 0f00000000;\n"
    "  mov.f32 %t4, 0f00000000; mov.f32 %t5, 0f00000000; mov.f32 %t6, 0f00000000; mov.f32 %t7, 0f00000000;\n"
    "  mov.f32 %t8, 0f00000000; mov.f32 %t9, 0f00000000; mov.f32 %t10, 0f00000000; mov.f32 %t11, 0f00000000;\n"
    "  mov.f32 %t12, 0f00000000; mov.f32 %t13, 0f00000000; mov.f32 %t14, 0f00000000; mov.f32 %t15, 0f00000000;\n"
    "  @!%p10 bra HK_LQ_D;\n"
    "  @%p1 bra HK_LQ_BF;\n"
    "  @!%p4 bra HK_LQ_FS;\n"
    "  @!%p28 bra HK_LQ_V0;\n"
    "  mul.wide.u32 %rd43, %r52, 4; add.s64 %rd43, %rd26, %rd43;\n"
    "  ld.global.v4.f32 {%t0, %t1, %t2, %t3}, [%rd43];\n"
    "HK_LQ_V0:\n"
    "  @!%p29 bra HK_LQ_V1;\n"
    "  mul.wide.u32 %rd43, %r53, 4; add.s64 %rd43, %rd26, %rd43;\n"
    "  ld.global.v4.f32 {%t4, %t5, %t6, %t7}, [%rd43];\n"
    "HK_LQ_V1:\n"
    "  @!%p30 bra HK_LQ_V2;\n"
    "  mul.wide.u32 %rd43, %r54, 4; add.s64 %rd43, %rd26, %rd43;\n"
    "  ld.global.v4.f32 {%t8, %t9, %t10, %t11}, [%rd43];\n"
    "HK_LQ_V2:\n"
    "  @!%p31 bra HK_LQ_V3;\n"
    "  mul.wide.u32 %rd43, %r55, 4; add.s64 %rd43, %rd26, %rd43;\n"
    "  ld.global.v4.f32 {%t12, %t13, %t14, %t15}, [%rd43];\n"
    "HK_LQ_V3:\n"
    "  bra HK_LQ_D;\n"
    "HK_LQ_FS:\n"
    "  mul.wide.u32 %rd43, %r52, 4; add.s64 %rd43, %rd26, %rd43;\n"
    "  add.u32 %r56, %r52, 0; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %t0, [%rd43+0];\n"
    "  add.u32 %r56, %r52, 1; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %t1, [%rd43+4];\n"
    "  add.u32 %r56, %r52, 2; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %t2, [%rd43+8];\n"
    "  add.u32 %r56, %r52, 3; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %t3, [%rd43+12];\n"
    "  mul.wide.u32 %rd43, %r53, 4; add.s64 %rd43, %rd26, %rd43;\n"
    "  add.u32 %r56, %r53, 0; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %t4, [%rd43+0];\n"
    "  add.u32 %r56, %r53, 1; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %t5, [%rd43+4];\n"
    "  add.u32 %r56, %r53, 2; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %t6, [%rd43+8];\n"
    "  add.u32 %r56, %r53, 3; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %t7, [%rd43+12];\n"
    "  mul.wide.u32 %rd43, %r54, 4; add.s64 %rd43, %rd26, %rd43;\n"
    "  add.u32 %r56, %r54, 0; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %t8, [%rd43+0];\n"
    "  add.u32 %r56, %r54, 1; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %t9, [%rd43+4];\n"
    "  add.u32 %r56, %r54, 2; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %t10, [%rd43+8];\n"
    "  add.u32 %r56, %r54, 3; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %t11, [%rd43+12];\n"
    "  mul.wide.u32 %rd43, %r55, 4; add.s64 %rd43, %rd26, %rd43;\n"
    "  add.u32 %r56, %r55, 0; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %t12, [%rd43+0];\n"
    "  add.u32 %r56, %r55, 1; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %t13, [%rd43+4];\n"
    "  add.u32 %r56, %r55, 2; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %t14, [%rd43+8];\n"
    "  add.u32 %r56, %r55, 3; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %t15, [%rd43+12];\n"
    "  bra HK_LQ_D;\n"
    "HK_LQ_BF:\n"
    "  @!%p4 bra HK_LQ_BS;\n"
    "  @!%p28 bra HK_LQ_W0;\n"
    "  mul.wide.u32 %rd43, %r52, 2; add.s64 %rd43, %rd26, %rd43;\n"
    "  ld.global.v2.b32 {%u0, %u1}, [%rd43];\n"
    "  shl.b32 %u4, %u0, 16; and.b32 %u5, %u0, 0xffff0000; mov.b32 %t0, %u4; mov.b32 %t1, %u5;\n"
    "  shl.b32 %u4, %u1, 16; and.b32 %u5, %u1, 0xffff0000; mov.b32 %t2, %u4; mov.b32 %t3, %u5;\n"
    "HK_LQ_W0:\n"
    "  @!%p29 bra HK_LQ_W1;\n"
    "  mul.wide.u32 %rd43, %r53, 2; add.s64 %rd43, %rd26, %rd43;\n"
    "  ld.global.v2.b32 {%u0, %u1}, [%rd43];\n"
    "  shl.b32 %u4, %u0, 16; and.b32 %u5, %u0, 0xffff0000; mov.b32 %t4, %u4; mov.b32 %t5, %u5;\n"
    "  shl.b32 %u4, %u1, 16; and.b32 %u5, %u1, 0xffff0000; mov.b32 %t6, %u4; mov.b32 %t7, %u5;\n"
    "HK_LQ_W1:\n"
    "  @!%p30 bra HK_LQ_W2;\n"
    "  mul.wide.u32 %rd43, %r54, 2; add.s64 %rd43, %rd26, %rd43;\n"
    "  ld.global.v2.b32 {%u0, %u1}, [%rd43];\n"
    "  shl.b32 %u4, %u0, 16; and.b32 %u5, %u0, 0xffff0000; mov.b32 %t8, %u4; mov.b32 %t9, %u5;\n"
    "  shl.b32 %u4, %u1, 16; and.b32 %u5, %u1, 0xffff0000; mov.b32 %t10, %u4; mov.b32 %t11, %u5;\n"
    "HK_LQ_W2:\n"
    "  @!%p31 bra HK_LQ_W3;\n"
    "  mul.wide.u32 %rd43, %r55, 2; add.s64 %rd43, %rd26, %rd43;\n"
    "  ld.global.v2.b32 {%u0, %u1}, [%rd43];\n"
    "  shl.b32 %u4, %u0, 16; and.b32 %u5, %u0, 0xffff0000; mov.b32 %t12, %u4; mov.b32 %t13, %u5;\n"
    "  shl.b32 %u4, %u1, 16; and.b32 %u5, %u1, 0xffff0000; mov.b32 %t14, %u4; mov.b32 %t15, %u5;\n"
    "HK_LQ_W3:\n"
    "  bra HK_LQ_D;\n"
    "HK_LQ_BS:\n"
    "  mul.wide.u32 %rd43, %r52, 2; add.s64 %rd43, %rd26, %rd43;\n"
    "  add.u32 %r56, %r52, 0; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+0]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %t0, %u4;\n"
    "  add.u32 %r56, %r52, 1; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+2]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %t1, %u4;\n"
    "  add.u32 %r56, %r52, 2; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+4]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %t2, %u4;\n"
    "  add.u32 %r56, %r52, 3; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+6]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %t3, %u4;\n"
    "  mul.wide.u32 %rd43, %r53, 2; add.s64 %rd43, %rd26, %rd43;\n"
    "  add.u32 %r56, %r53, 0; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+0]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %t4, %u4;\n"
    "  add.u32 %r56, %r53, 1; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+2]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %t5, %u4;\n"
    "  add.u32 %r56, %r53, 2; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+4]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %t6, %u4;\n"
    "  add.u32 %r56, %r53, 3; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+6]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %t7, %u4;\n"
    "  mul.wide.u32 %rd43, %r54, 2; add.s64 %rd43, %rd26, %rd43;\n"
    "  add.u32 %r56, %r54, 0; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+0]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %t8, %u4;\n"
    "  add.u32 %r56, %r54, 1; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+2]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %t9, %u4;\n"
    "  add.u32 %r56, %r54, 2; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+4]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %t10, %u4;\n"
    "  add.u32 %r56, %r54, 3; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+6]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %t11, %u4;\n"
    "  mul.wide.u32 %rd43, %r55, 2; add.s64 %rd43, %rd26, %rd43;\n"
    "  add.u32 %r56, %r55, 0; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+0]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %t12, %u4;\n"
    "  add.u32 %r56, %r55, 1; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+2]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %t13, %u4;\n"
    "  add.u32 %r56, %r55, 2; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+4]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %t14, %u4;\n"
    "  add.u32 %r56, %r55, 3; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+6]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %t15, %u4;\n"
    "HK_LQ_D:\n"
    "  add.u32 %r29, %r23, %r27;\n"
    "  mov.u32 %r57, %r29;\n"
    "  st.shared.v4.f32 [%r57], {%t0, %t1, %t2, %t3};\n"
    "  add.u32 %r57, %r57, %r51;\n"
    "  st.shared.v4.f32 [%r57], {%t4, %t5, %t6, %t7};\n"
    "  add.u32 %r57, %r57, %r51;\n"
    "  st.shared.v4.f32 [%r57], {%t8, %t9, %t10, %t11};\n"
    "  add.u32 %r57, %r57, %r51;\n"
    "  st.shared.v4.f32 [%r57], {%t12, %t13, %t14, %t15};\n"
    "HK_LQ_SKIP:\n"
    "  @!%p24 bra HK_LD_SKIP;\n"
    "  add.s64 %rd27, %rd8, %rd25; mad.lo.s64 %rd27, %rd27, %rd12, %rd14; shl.b64 %rd27, %rd27, %r20; add.s64 %rd26, %rd40, %rd27;\n"
    "  mov.f32 %t0, 0f00000000; mov.f32 %t1, 0f00000000; mov.f32 %t2, 0f00000000; mov.f32 %t3, 0f00000000;\n"
    "  mov.f32 %t4, 0f00000000; mov.f32 %t5, 0f00000000; mov.f32 %t6, 0f00000000; mov.f32 %t7, 0f00000000;\n"
    "  mov.f32 %t8, 0f00000000; mov.f32 %t9, 0f00000000; mov.f32 %t10, 0f00000000; mov.f32 %t11, 0f00000000;\n"
    "  mov.f32 %t12, 0f00000000; mov.f32 %t13, 0f00000000; mov.f32 %t14, 0f00000000; mov.f32 %t15, 0f00000000;\n"
    "  @!%p10 bra HK_LD_D;\n"
    "  @%p1 bra HK_LD_BF;\n"
    "  @!%p4 bra HK_LD_FS;\n"
    "  @!%p28 bra HK_LD_V0;\n"
    "  mul.wide.u32 %rd43, %r52, 4; add.s64 %rd43, %rd26, %rd43;\n"
    "  ld.global.v4.f32 {%t0, %t1, %t2, %t3}, [%rd43];\n"
    "HK_LD_V0:\n"
    "  @!%p29 bra HK_LD_V1;\n"
    "  mul.wide.u32 %rd43, %r53, 4; add.s64 %rd43, %rd26, %rd43;\n"
    "  ld.global.v4.f32 {%t4, %t5, %t6, %t7}, [%rd43];\n"
    "HK_LD_V1:\n"
    "  @!%p30 bra HK_LD_V2;\n"
    "  mul.wide.u32 %rd43, %r54, 4; add.s64 %rd43, %rd26, %rd43;\n"
    "  ld.global.v4.f32 {%t8, %t9, %t10, %t11}, [%rd43];\n"
    "HK_LD_V2:\n"
    "  @!%p31 bra HK_LD_V3;\n"
    "  mul.wide.u32 %rd43, %r55, 4; add.s64 %rd43, %rd26, %rd43;\n"
    "  ld.global.v4.f32 {%t12, %t13, %t14, %t15}, [%rd43];\n"
    "HK_LD_V3:\n"
    "  bra HK_LD_D;\n"
    "HK_LD_FS:\n"
    "  mul.wide.u32 %rd43, %r52, 4; add.s64 %rd43, %rd26, %rd43;\n"
    "  add.u32 %r56, %r52, 0; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %t0, [%rd43+0];\n"
    "  add.u32 %r56, %r52, 1; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %t1, [%rd43+4];\n"
    "  add.u32 %r56, %r52, 2; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %t2, [%rd43+8];\n"
    "  add.u32 %r56, %r52, 3; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %t3, [%rd43+12];\n"
    "  mul.wide.u32 %rd43, %r53, 4; add.s64 %rd43, %rd26, %rd43;\n"
    "  add.u32 %r56, %r53, 0; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %t4, [%rd43+0];\n"
    "  add.u32 %r56, %r53, 1; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %t5, [%rd43+4];\n"
    "  add.u32 %r56, %r53, 2; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %t6, [%rd43+8];\n"
    "  add.u32 %r56, %r53, 3; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %t7, [%rd43+12];\n"
    "  mul.wide.u32 %rd43, %r54, 4; add.s64 %rd43, %rd26, %rd43;\n"
    "  add.u32 %r56, %r54, 0; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %t8, [%rd43+0];\n"
    "  add.u32 %r56, %r54, 1; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %t9, [%rd43+4];\n"
    "  add.u32 %r56, %r54, 2; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %t10, [%rd43+8];\n"
    "  add.u32 %r56, %r54, 3; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %t11, [%rd43+12];\n"
    "  mul.wide.u32 %rd43, %r55, 4; add.s64 %rd43, %rd26, %rd43;\n"
    "  add.u32 %r56, %r55, 0; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %t12, [%rd43+0];\n"
    "  add.u32 %r56, %r55, 1; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %t13, [%rd43+4];\n"
    "  add.u32 %r56, %r55, 2; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %t14, [%rd43+8];\n"
    "  add.u32 %r56, %r55, 3; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.f32 %t15, [%rd43+12];\n"
    "  bra HK_LD_D;\n"
    "HK_LD_BF:\n"
    "  @!%p4 bra HK_LD_BS;\n"
    "  @!%p28 bra HK_LD_W0;\n"
    "  mul.wide.u32 %rd43, %r52, 2; add.s64 %rd43, %rd26, %rd43;\n"
    "  ld.global.v2.b32 {%u0, %u1}, [%rd43];\n"
    "  shl.b32 %u4, %u0, 16; and.b32 %u5, %u0, 0xffff0000; mov.b32 %t0, %u4; mov.b32 %t1, %u5;\n"
    "  shl.b32 %u4, %u1, 16; and.b32 %u5, %u1, 0xffff0000; mov.b32 %t2, %u4; mov.b32 %t3, %u5;\n"
    "HK_LD_W0:\n"
    "  @!%p29 bra HK_LD_W1;\n"
    "  mul.wide.u32 %rd43, %r53, 2; add.s64 %rd43, %rd26, %rd43;\n"
    "  ld.global.v2.b32 {%u0, %u1}, [%rd43];\n"
    "  shl.b32 %u4, %u0, 16; and.b32 %u5, %u0, 0xffff0000; mov.b32 %t4, %u4; mov.b32 %t5, %u5;\n"
    "  shl.b32 %u4, %u1, 16; and.b32 %u5, %u1, 0xffff0000; mov.b32 %t6, %u4; mov.b32 %t7, %u5;\n"
    "HK_LD_W1:\n"
    "  @!%p30 bra HK_LD_W2;\n"
    "  mul.wide.u32 %rd43, %r54, 2; add.s64 %rd43, %rd26, %rd43;\n"
    "  ld.global.v2.b32 {%u0, %u1}, [%rd43];\n"
    "  shl.b32 %u4, %u0, 16; and.b32 %u5, %u0, 0xffff0000; mov.b32 %t8, %u4; mov.b32 %t9, %u5;\n"
    "  shl.b32 %u4, %u1, 16; and.b32 %u5, %u1, 0xffff0000; mov.b32 %t10, %u4; mov.b32 %t11, %u5;\n"
    "HK_LD_W2:\n"
    "  @!%p31 bra HK_LD_W3;\n"
    "  mul.wide.u32 %rd43, %r55, 2; add.s64 %rd43, %rd26, %rd43;\n"
    "  ld.global.v2.b32 {%u0, %u1}, [%rd43];\n"
    "  shl.b32 %u4, %u0, 16; and.b32 %u5, %u0, 0xffff0000; mov.b32 %t12, %u4; mov.b32 %t13, %u5;\n"
    "  shl.b32 %u4, %u1, 16; and.b32 %u5, %u1, 0xffff0000; mov.b32 %t14, %u4; mov.b32 %t15, %u5;\n"
    "HK_LD_W3:\n"
    "  bra HK_LD_D;\n"
    "HK_LD_BS:\n"
    "  mul.wide.u32 %rd43, %r52, 2; add.s64 %rd43, %rd26, %rd43;\n"
    "  add.u32 %r56, %r52, 0; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+0]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %t0, %u4;\n"
    "  add.u32 %r56, %r52, 1; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+2]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %t1, %u4;\n"
    "  add.u32 %r56, %r52, 2; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+4]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %t2, %u4;\n"
    "  add.u32 %r56, %r52, 3; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+6]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %t3, %u4;\n"
    "  mul.wide.u32 %rd43, %r53, 2; add.s64 %rd43, %rd26, %rd43;\n"
    "  add.u32 %r56, %r53, 0; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+0]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %t4, %u4;\n"
    "  add.u32 %r56, %r53, 1; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+2]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %t5, %u4;\n"
    "  add.u32 %r56, %r53, 2; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+4]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %t6, %u4;\n"
    "  add.u32 %r56, %r53, 3; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+6]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %t7, %u4;\n"
    "  mul.wide.u32 %rd43, %r54, 2; add.s64 %rd43, %rd26, %rd43;\n"
    "  add.u32 %r56, %r54, 0; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+0]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %t8, %u4;\n"
    "  add.u32 %r56, %r54, 1; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+2]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %t9, %u4;\n"
    "  add.u32 %r56, %r54, 2; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+4]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %t10, %u4;\n"
    "  add.u32 %r56, %r54, 3; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+6]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %t11, %u4;\n"
    "  mul.wide.u32 %rd43, %r55, 2; add.s64 %rd43, %rd26, %rd43;\n"
    "  add.u32 %r56, %r55, 0; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+0]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %t12, %u4;\n"
    "  add.u32 %r56, %r55, 1; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+2]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %t13, %u4;\n"
    "  add.u32 %r56, %r55, 2; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+4]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %t14, %u4;\n"
    "  add.u32 %r56, %r55, 3; setp.lt.u32 %p12, %r56, %r1; @%p12 ld.global.u16 %u4, [%rd43+6]; @%p12 shl.b32 %u4, %u4, 16; @%p12 mov.b32 %t15, %u4;\n"
    "HK_LD_D:\n"
    "  add.u32 %r29, %r26, %r27;\n"
    "  mov.u32 %r57, %r29;\n"
    "  st.shared.v4.f32 [%r57], {%t0, %t1, %t2, %t3};\n"
    "  add.u32 %r57, %r57, %r51;\n"
    "  st.shared.v4.f32 [%r57], {%t4, %t5, %t6, %t7};\n"
    "  add.u32 %r57, %r57, %r51;\n"
    "  st.shared.v4.f32 [%r57], {%t8, %t9, %t10, %t11};\n"
    "  add.u32 %r57, %r57, %r51;\n"
    "  st.shared.v4.f32 [%r57], {%t12, %t13, %t14, %t15};\n"
    "HK_LD_SKIP:\n"
    "  bar.sync 0;\n"
    "  sub.s64 %rd28, %rd11, %rd24; min.s64 %rd28, %rd28, %rd16; cvt.u32.u64 %r31, %rd28;\n"
    "  mov.u32 %r32, %r40;\n"
    "HK_J:\n"
    "  setp.ge.u32 %p12, %r32, %r31; @%p12 bra HK_KNEXT;\n"
    "  mad.lo.u32 %r29, %r32, %r24, %r25;\n"
    "  add.u32 %r33, %r26, %r29;\n"
    "  mov.u32 %r57, %r33;\n"
    "  ld.shared.v4.f32 {%t0, %t1, %t2, %t3}, [%r57];\n"
    "  add.u32 %r57, %r57, %r51;\n"
    "  ld.shared.v4.f32 {%t4, %t5, %t6, %t7}, [%r57];\n"
    "  add.u32 %r57, %r57, %r51;\n"
    "  ld.shared.v4.f32 {%t8, %t9, %t10, %t11}, [%r57];\n"
    "  add.u32 %r57, %r57, %r51;\n"
    "  ld.shared.v4.f32 {%t12, %t13, %t14, %t15}, [%r57];\n"
    "  mul.rn.f32 %f7, %b0, %t0; mul.rn.f32 %f5, %b1, %t1;\n"
    "  fma.rn.f32 %f7, %b2, %t2, %f7; fma.rn.f32 %f5, %b3, %t3, %f5;\n"
    "  fma.rn.f32 %f7, %b4, %t4, %f7; fma.rn.f32 %f5, %b5, %t5, %f5;\n"
    "  fma.rn.f32 %f7, %b6, %t6, %f7; fma.rn.f32 %f5, %b7, %t7, %f5;\n"
    "  fma.rn.f32 %f7, %b8, %t8, %f7; fma.rn.f32 %f5, %b9, %t9, %f5;\n"
    "  fma.rn.f32 %f7, %b10, %t10, %f7; fma.rn.f32 %f5, %b11, %t11, %f5;\n"
    "  fma.rn.f32 %f7, %b12, %t12, %f7; fma.rn.f32 %f5, %b13, %t13, %f5;\n"
    "  fma.rn.f32 %f7, %b14, %t14, %f7; fma.rn.f32 %f5, %b15, %t15, %f5;\n"
    "  add.rn.f32 %f7, %f7, %f5;\n"
    "  add.u32 %r33, %r23, %r29;\n"
    "  mov.u32 %r57, %r33;\n"
    "  ld.shared.v4.f32 {%t0, %t1, %t2, %t3}, [%r57];\n"
    "  add.u32 %r57, %r57, %r51;\n"
    "  ld.shared.v4.f32 {%t4, %t5, %t6, %t7}, [%r57];\n"
    "  add.u32 %r57, %r57, %r51;\n"
    "  ld.shared.v4.f32 {%t8, %t9, %t10, %t11}, [%r57];\n"
    "  add.u32 %r57, %r57, %r51;\n"
    "  ld.shared.v4.f32 {%t12, %t13, %t14, %t15}, [%r57];\n"
    "  mul.rn.f32 %f4, %a0, %t0; mul.rn.f32 %f5, %a1, %t1;\n"
    "  fma.rn.f32 %f4, %a2, %t2, %f4; fma.rn.f32 %f5, %a3, %t3, %f5;\n"
    "  fma.rn.f32 %f4, %a4, %t4, %f4; fma.rn.f32 %f5, %a5, %t5, %f5;\n"
    "  fma.rn.f32 %f4, %a6, %t6, %f4; fma.rn.f32 %f5, %a7, %t7, %f5;\n"
    "  fma.rn.f32 %f4, %a8, %t8, %f4; fma.rn.f32 %f5, %a9, %t9, %f5;\n"
    "  fma.rn.f32 %f4, %a10, %t10, %f4; fma.rn.f32 %f5, %a11, %t11, %f5;\n"
    "  fma.rn.f32 %f4, %a12, %t12, %f4; fma.rn.f32 %f5, %a13, %t13, %f5;\n"
    "  fma.rn.f32 %f4, %a14, %t14, %f4; fma.rn.f32 %f5, %a15, %t15, %f5;\n"
    "  add.rn.f32 %f4, %f4, %f5;\n"
    "  @%p5 shfl.sync.bfly.b32 %f5, %f7, 1, 31, 0xffffffff;\n"
    "  @%p5 shfl.sync.bfly.b32 %f12, %f4, 1, 31, 0xffffffff;\n"
    "  @%p5 add.rn.f32 %f7, %f7, %f5;\n"
    "  @%p5 add.rn.f32 %f4, %f4, %f12;\n"
    "  @%p6 shfl.sync.bfly.b32 %f5, %f7, 2, 31, 0xffffffff;\n"
    "  @%p6 shfl.sync.bfly.b32 %f12, %f4, 2, 31, 0xffffffff;\n"
    "  @%p6 add.rn.f32 %f7, %f7, %f5;\n"
    "  @%p6 add.rn.f32 %f4, %f4, %f12;\n"
    "  @%p7 shfl.sync.bfly.b32 %f5, %f7, 4, 31, 0xffffffff;\n"
    "  @%p7 shfl.sync.bfly.b32 %f12, %f4, 4, 31, 0xffffffff;\n"
    "  @%p7 add.rn.f32 %f7, %f7, %f5;\n"
    "  @%p7 add.rn.f32 %f4, %f4, %f12;\n"
    "  @%p8 shfl.sync.bfly.b32 %f5, %f7, 8, 31, 0xffffffff;\n"
    "  @%p8 shfl.sync.bfly.b32 %f12, %f4, 8, 31, 0xffffffff;\n"
    "  @%p8 add.rn.f32 %f7, %f7, %f5;\n"
    "  @%p8 add.rn.f32 %f4, %f4, %f12;\n"
    "  cvt.u64.u32 %rd29, %r32; add.s64 %rd29, %rd24, %rd29;\n"
    "  setp.lt.s64 %p11, %rd29, %rd19; and.pred %p11, %p11, %p3; not.pred %p15, %p9; or.pred %p11, %p11, %p15;\n"
    "  @%p11 bra HK_JNEXT;\n"
    "  mul.rn.f32 %f4, %f4, %f0;\n"
    "  setp.eq.s32 %p14, %r3, 0; @%p14 bra HK_BA_BN;\n"
    "  cvt.s64.s32 %rd30, %r2;\n"
    "  setp.eq.s32 %p14, %r3, 1;\n"
    "  @%p14 sub.s64 %rd31, %rd29, %rd19;\n"
    "  @%p14 add.s64 %rd31, %rd31, %rd30;\n"
    "  @%p14 sub.s64 %rd31, %rd31, 1;\n"
    "  @!%p14 mad.lo.s64 %rd31, %rd29, %rd30, %rd19;\n"
    "  shl.b64 %rd31, %rd31, 2; add.s64 %rd32, %rd13, %rd31; ld.global.f32 %f3, [%rd32]; add.rn.f32 %f4, %f4, %f3;\n"
    "HK_BA_BN:\n"
    "  abs.f32 %f20, %f4; neg.f32 %f20, %f20; mul.rn.f32 %f20, %f20, 0f3FB8AA3B; ex2.approx.ftz.f32 %f20, %f20;\n"
    "  add.rn.f32 %f21, %f20, 0f3F800000; rcp.approx.ftz.f32 %f21, %f21; mul.rn.f32 %f22, %f20, %f21;\n"
    "  setp.ge.f32 %p13, %f4, 0f00000000;\n"
    "  selp.f32 %f23, %f21, %f22, %p13;\n"
    "  mul.rn.f32 %f6, %f4, %f23;\n"
    "  selp.f32 %f24, %f22, %f21, %p13;\n"
    "  fma.rn.f32 %f24, %f4, %f24, 0f3F800000; mul.rn.f32 %f8, %f23, %f24;\n"
    "  setp.gt.f32 %p13, %f4, 0f42AE0000; @%p13 mov.f32 %f6, %f4;\n"
    "  @%p13 mov.f32 %f8, 0f3F800000;\n"
    "  setp.lt.f32 %p13, %f4, 0fC2AE0000; @%p13 mov.f32 %f6, 0f00000000;\n"
    "  @%p13 mov.f32 %f8, 0f00000000;\n"
    "  setp.nan.f32 %p13, %f4, %f4; @%p13 mov.f32 %f6, %f4;\n"
    "  @%p13 mov.f32 %f8, %f4;\n"
    "  mul.rn.f32 %f9, %f7, %f1; mul.rn.f32 %f9, %f9, %f8; mul.rn.f32 %f10, %f9, %f0;\n"
    "  mul.rn.f32 %f6, %f6, %f1;\n"
    "  @%p1 cvt.rn.bf16.f32 %h0, %f6;\n"
    "  @%p1 mov.b32 %u4, {%h2, %h0};\n"
    "  @%p1 mov.b32 %f6, %u4;\n"
    "  @%p1 cvt.rn.bf16.f32 %h0, %f10;\n"
    "  @%p1 mov.b32 %u4, {%h2, %h0};\n"
    "  @%p1 mov.b32 %f10, %u4;\n"
    "  fma.rn.f32 %c0, %f10, %t0, %c0;\n"
    "  fma.rn.f32 %c1, %f10, %t1, %c1;\n"
    "  fma.rn.f32 %c2, %f10, %t2, %c2;\n"
    "  fma.rn.f32 %c3, %f10, %t3, %c3;\n"
    "  fma.rn.f32 %c4, %f10, %t4, %c4;\n"
    "  fma.rn.f32 %c5, %f10, %t5, %c5;\n"
    "  fma.rn.f32 %c6, %f10, %t6, %c6;\n"
    "  fma.rn.f32 %c7, %f10, %t7, %c7;\n"
    "  fma.rn.f32 %c8, %f10, %t8, %c8;\n"
    "  fma.rn.f32 %c9, %f10, %t9, %c9;\n"
    "  fma.rn.f32 %c10, %f10, %t10, %c10;\n"
    "  fma.rn.f32 %c11, %f10, %t11, %c11;\n"
    "  fma.rn.f32 %c12, %f10, %t12, %c12;\n"
    "  fma.rn.f32 %c13, %f10, %t13, %c13;\n"
    "  fma.rn.f32 %c14, %f10, %t14, %c14;\n"
    "  fma.rn.f32 %c15, %f10, %t15, %c15;\n"
    "  add.u32 %r33, %r26, %r29;\n"
    "  mov.u32 %r57, %r33;\n"
    "  ld.shared.v4.f32 {%t0, %t1, %t2, %t3}, [%r57];\n"
    "  add.u32 %r57, %r57, %r51;\n"
    "  ld.shared.v4.f32 {%t4, %t5, %t6, %t7}, [%r57];\n"
    "  add.u32 %r57, %r57, %r51;\n"
    "  ld.shared.v4.f32 {%t8, %t9, %t10, %t11}, [%r57];\n"
    "  add.u32 %r57, %r57, %r51;\n"
    "  ld.shared.v4.f32 {%t12, %t13, %t14, %t15}, [%r57];\n"
    "  fma.rn.f32 %y0, %f6, %t0, %y0;\n"
    "  fma.rn.f32 %y1, %f6, %t1, %y1;\n"
    "  fma.rn.f32 %y2, %f6, %t2, %y2;\n"
    "  fma.rn.f32 %y3, %f6, %t3, %y3;\n"
    "  fma.rn.f32 %y4, %f6, %t4, %y4;\n"
    "  fma.rn.f32 %y5, %f6, %t5, %y5;\n"
    "  fma.rn.f32 %y6, %f6, %t6, %y6;\n"
    "  fma.rn.f32 %y7, %f6, %t7, %y7;\n"
    "  fma.rn.f32 %y8, %f6, %t8, %y8;\n"
    "  fma.rn.f32 %y9, %f6, %t9, %y9;\n"
    "  fma.rn.f32 %y10, %f6, %t10, %y10;\n"
    "  fma.rn.f32 %y11, %f6, %t11, %y11;\n"
    "  fma.rn.f32 %y12, %f6, %t12, %y12;\n"
    "  fma.rn.f32 %y13, %f6, %t13, %y13;\n"
    "  fma.rn.f32 %y14, %f6, %t14, %y14;\n"
    "  fma.rn.f32 %y15, %f6, %t15, %y15;\n"
    "HK_JNEXT:\n"
    "  add.u32 %r32, %r32, %r41; bra HK_J;\n"
    "HK_KNEXT:\n"
    "  add.s64 %rd24, %rd24, %rd16; bra HK_QT;\n"
    "HK_STORE:\n"
    "  @!%p26 bra HK_RED_DONE;\n"
    "  bar.sync 0;\n"
    "  @%p24 bra HK_RED_ST0;\n"
    "  add.u32 %r47, %r43, 0;\n"
    "  mov.u32 %r57, %r47;\n"
    "  st.shared.v4.f32 [%r57], {%c0, %c1, %c2, %c3};\n"
    "  add.u32 %r57, %r57, %r51;\n"
    "  st.shared.v4.f32 [%r57], {%c4, %c5, %c6, %c7};\n"
    "  add.u32 %r57, %r57, %r51;\n"
    "  st.shared.v4.f32 [%r57], {%c8, %c9, %c10, %c11};\n"
    "  add.u32 %r57, %r57, %r51;\n"
    "  st.shared.v4.f32 [%r57], {%c12, %c13, %c14, %c15};\n"
    "HK_RED_ST0:\n"
    "  @%p24 bra HK_RED_ST1;\n"
    "  add.u32 %r47, %r43, 0;\n"
    "  mul.lo.u32 %r48, %r41, %r46; add.u32 %r47, %r47, %r48;\n"
    "  mov.u32 %r57, %r47;\n"
    "  st.shared.v4.f32 [%r57], {%y0, %y1, %y2, %y3};\n"
    "  add.u32 %r57, %r57, %r51;\n"
    "  st.shared.v4.f32 [%r57], {%y4, %y5, %y6, %y7};\n"
    "  add.u32 %r57, %r57, %r51;\n"
    "  st.shared.v4.f32 [%r57], {%y8, %y9, %y10, %y11};\n"
    "  add.u32 %r57, %r57, %r51;\n"
    "  st.shared.v4.f32 [%r57], {%y12, %y13, %y14, %y15};\n"
    "HK_RED_ST1:\n"
    "  bar.sync 0;\n"
    "  @!%p24 bra HK_RED_DONE;\n"
    "  mov.u32 %r49, 1;\n"
    "HK_RED_L0:\n"
    "  setp.ge.u32 %p27, %r49, %r41; @%p27 bra HK_RED_E0;\n"
    "  mad.lo.u32 %r47, %r49, %r46, %r42; add.u32 %r47, %r47, %r27;\n"
    "  mov.u32 %r57, %r47;\n"
    "  ld.shared.v4.f32 {%t0, %t1, %t2, %t3}, [%r57];\n"
    "  add.u32 %r57, %r57, %r51;\n"
    "  ld.shared.v4.f32 {%t4, %t5, %t6, %t7}, [%r57];\n"
    "  add.u32 %r57, %r57, %r51;\n"
    "  ld.shared.v4.f32 {%t8, %t9, %t10, %t11}, [%r57];\n"
    "  add.u32 %r57, %r57, %r51;\n"
    "  ld.shared.v4.f32 {%t12, %t13, %t14, %t15}, [%r57];\n"
    "  add.rn.f32 %c0, %c0, %t0;\n"
    "  add.rn.f32 %c1, %c1, %t1;\n"
    "  add.rn.f32 %c2, %c2, %t2;\n"
    "  add.rn.f32 %c3, %c3, %t3;\n"
    "  add.rn.f32 %c4, %c4, %t4;\n"
    "  add.rn.f32 %c5, %c5, %t5;\n"
    "  add.rn.f32 %c6, %c6, %t6;\n"
    "  add.rn.f32 %c7, %c7, %t7;\n"
    "  add.rn.f32 %c8, %c8, %t8;\n"
    "  add.rn.f32 %c9, %c9, %t9;\n"
    "  add.rn.f32 %c10, %c10, %t10;\n"
    "  add.rn.f32 %c11, %c11, %t11;\n"
    "  add.rn.f32 %c12, %c12, %t12;\n"
    "  add.rn.f32 %c13, %c13, %t13;\n"
    "  add.rn.f32 %c14, %c14, %t14;\n"
    "  add.rn.f32 %c15, %c15, %t15;\n"
    "  add.u32 %r49, %r49, 1; bra HK_RED_L0;\n"
    "HK_RED_E0:\n"
    "  mov.u32 %r49, 1;\n"
    "HK_RED_L1:\n"
    "  setp.ge.u32 %p27, %r49, %r41; @%p27 bra HK_RED_E1;\n"
    "  mad.lo.u32 %r47, %r49, %r46, %r42; add.u32 %r47, %r47, %r27;\n"
    "  mul.lo.u32 %r48, %r41, %r46; add.u32 %r47, %r47, %r48;\n"
    "  mov.u32 %r57, %r47;\n"
    "  ld.shared.v4.f32 {%t0, %t1, %t2, %t3}, [%r57];\n"
    "  add.u32 %r57, %r57, %r51;\n"
    "  ld.shared.v4.f32 {%t4, %t5, %t6, %t7}, [%r57];\n"
    "  add.u32 %r57, %r57, %r51;\n"
    "  ld.shared.v4.f32 {%t8, %t9, %t10, %t11}, [%r57];\n"
    "  add.u32 %r57, %r57, %r51;\n"
    "  ld.shared.v4.f32 {%t12, %t13, %t14, %t15}, [%r57];\n"
    "  add.rn.f32 %y0, %y0, %t0;\n"
    "  add.rn.f32 %y1, %y1, %t1;\n"
    "  add.rn.f32 %y2, %y2, %t2;\n"
    "  add.rn.f32 %y3, %y3, %t3;\n"
    "  add.rn.f32 %y4, %y4, %t4;\n"
    "  add.rn.f32 %y5, %y5, %t5;\n"
    "  add.rn.f32 %y6, %y6, %t6;\n"
    "  add.rn.f32 %y7, %y7, %t7;\n"
    "  add.rn.f32 %y8, %y8, %t8;\n"
    "  add.rn.f32 %y9, %y9, %t9;\n"
    "  add.rn.f32 %y10, %y10, %t10;\n"
    "  add.rn.f32 %y11, %y11, %t11;\n"
    "  add.rn.f32 %y12, %y12, %t12;\n"
    "  add.rn.f32 %y13, %y13, %t13;\n"
    "  add.rn.f32 %y14, %y14, %t14;\n"
    "  add.rn.f32 %y15, %y15, %t15;\n"
    "  add.u32 %r49, %r49, 1; bra HK_RED_L1;\n"
    "HK_RED_E1:\n"
    "HK_RED_DONE:\n"
    "  @!%p24 bra HK_SNEXT;\n"
    "  shl.b64 %rd34, %rd6, 2; mul.lo.s64 %rd34, %rd34, %rd12;\n"
    "  add.s64 %rd35, %rd5, %rd34;\n"
    "  add.s64 %rd21, %rd8, %rd19; mad.lo.s64 %rd21, %rd21, %rd12, %rd14; shl.b64 %rd21, %rd21, 2; add.s64 %rd20, %rd35, %rd21;\n"
    "  @!%p9 bra HK_SK_D;\n"
    "  @!%p4 bra HK_SK_FS;\n"
    "  @!%p28 bra HK_SK_V0;\n"
    "  mul.wide.u32 %rd43, %r52, 4; add.s64 %rd43, %rd20, %rd43;\n"
    "  st.global.v4.f32 [%rd43], {%c0, %c1, %c2, %c3};\n"
    "HK_SK_V0:\n"
    "  @!%p29 bra HK_SK_V1;\n"
    "  mul.wide.u32 %rd43, %r53, 4; add.s64 %rd43, %rd20, %rd43;\n"
    "  st.global.v4.f32 [%rd43], {%c4, %c5, %c6, %c7};\n"
    "HK_SK_V1:\n"
    "  @!%p30 bra HK_SK_V2;\n"
    "  mul.wide.u32 %rd43, %r54, 4; add.s64 %rd43, %rd20, %rd43;\n"
    "  st.global.v4.f32 [%rd43], {%c8, %c9, %c10, %c11};\n"
    "HK_SK_V2:\n"
    "  @!%p31 bra HK_SK_V3;\n"
    "  mul.wide.u32 %rd43, %r55, 4; add.s64 %rd43, %rd20, %rd43;\n"
    "  st.global.v4.f32 [%rd43], {%c12, %c13, %c14, %c15};\n"
    "HK_SK_V3:\n"
    "  bra HK_SK_D;\n"
    "HK_SK_FS:\n"
    "  mul.wide.u32 %rd43, %r52, 4; add.s64 %rd43, %rd20, %rd43;\n"
    "  add.u32 %r56, %r52, 0; setp.lt.u32 %p12, %r56, %r1; @%p12 st.global.f32 [%rd43+0], %c0;\n"
    "  add.u32 %r56, %r52, 1; setp.lt.u32 %p12, %r56, %r1; @%p12 st.global.f32 [%rd43+4], %c1;\n"
    "  add.u32 %r56, %r52, 2; setp.lt.u32 %p12, %r56, %r1; @%p12 st.global.f32 [%rd43+8], %c2;\n"
    "  add.u32 %r56, %r52, 3; setp.lt.u32 %p12, %r56, %r1; @%p12 st.global.f32 [%rd43+12], %c3;\n"
    "  mul.wide.u32 %rd43, %r53, 4; add.s64 %rd43, %rd20, %rd43;\n"
    "  add.u32 %r56, %r53, 0; setp.lt.u32 %p12, %r56, %r1; @%p12 st.global.f32 [%rd43+0], %c4;\n"
    "  add.u32 %r56, %r53, 1; setp.lt.u32 %p12, %r56, %r1; @%p12 st.global.f32 [%rd43+4], %c5;\n"
    "  add.u32 %r56, %r53, 2; setp.lt.u32 %p12, %r56, %r1; @%p12 st.global.f32 [%rd43+8], %c6;\n"
    "  add.u32 %r56, %r53, 3; setp.lt.u32 %p12, %r56, %r1; @%p12 st.global.f32 [%rd43+12], %c7;\n"
    "  mul.wide.u32 %rd43, %r54, 4; add.s64 %rd43, %rd20, %rd43;\n"
    "  add.u32 %r56, %r54, 0; setp.lt.u32 %p12, %r56, %r1; @%p12 st.global.f32 [%rd43+0], %c8;\n"
    "  add.u32 %r56, %r54, 1; setp.lt.u32 %p12, %r56, %r1; @%p12 st.global.f32 [%rd43+4], %c9;\n"
    "  add.u32 %r56, %r54, 2; setp.lt.u32 %p12, %r56, %r1; @%p12 st.global.f32 [%rd43+8], %c10;\n"
    "  add.u32 %r56, %r54, 3; setp.lt.u32 %p12, %r56, %r1; @%p12 st.global.f32 [%rd43+12], %c11;\n"
    "  mul.wide.u32 %rd43, %r55, 4; add.s64 %rd43, %rd20, %rd43;\n"
    "  add.u32 %r56, %r55, 0; setp.lt.u32 %p12, %r56, %r1; @%p12 st.global.f32 [%rd43+0], %c12;\n"
    "  add.u32 %r56, %r55, 1; setp.lt.u32 %p12, %r56, %r1; @%p12 st.global.f32 [%rd43+4], %c13;\n"
    "  add.u32 %r56, %r55, 2; setp.lt.u32 %p12, %r56, %r1; @%p12 st.global.f32 [%rd43+8], %c14;\n"
    "  add.u32 %r56, %r55, 3; setp.lt.u32 %p12, %r56, %r1; @%p12 st.global.f32 [%rd43+12], %c15;\n"
    "HK_SK_D:\n"
    "  add.s64 %rd35, %rd35, %rd34;\n"
    "  add.s64 %rd21, %rd8, %rd19; mad.lo.s64 %rd21, %rd21, %rd12, %rd14; shl.b64 %rd21, %rd21, 2; add.s64 %rd20, %rd35, %rd21;\n"
    "  @!%p9 bra HK_SV_D;\n"
    "  @!%p4 bra HK_SV_FS;\n"
    "  @!%p28 bra HK_SV_V0;\n"
    "  mul.wide.u32 %rd43, %r52, 4; add.s64 %rd43, %rd20, %rd43;\n"
    "  st.global.v4.f32 [%rd43], {%y0, %y1, %y2, %y3};\n"
    "HK_SV_V0:\n"
    "  @!%p29 bra HK_SV_V1;\n"
    "  mul.wide.u32 %rd43, %r53, 4; add.s64 %rd43, %rd20, %rd43;\n"
    "  st.global.v4.f32 [%rd43], {%y4, %y5, %y6, %y7};\n"
    "HK_SV_V1:\n"
    "  @!%p30 bra HK_SV_V2;\n"
    "  mul.wide.u32 %rd43, %r54, 4; add.s64 %rd43, %rd20, %rd43;\n"
    "  st.global.v4.f32 [%rd43], {%y8, %y9, %y10, %y11};\n"
    "HK_SV_V2:\n"
    "  @!%p31 bra HK_SV_V3;\n"
    "  mul.wide.u32 %rd43, %r55, 4; add.s64 %rd43, %rd20, %rd43;\n"
    "  st.global.v4.f32 [%rd43], {%y12, %y13, %y14, %y15};\n"
    "HK_SV_V3:\n"
    "  bra HK_SV_D;\n"
    "HK_SV_FS:\n"
    "  mul.wide.u32 %rd43, %r52, 4; add.s64 %rd43, %rd20, %rd43;\n"
    "  add.u32 %r56, %r52, 0; setp.lt.u32 %p12, %r56, %r1; @%p12 st.global.f32 [%rd43+0], %y0;\n"
    "  add.u32 %r56, %r52, 1; setp.lt.u32 %p12, %r56, %r1; @%p12 st.global.f32 [%rd43+4], %y1;\n"
    "  add.u32 %r56, %r52, 2; setp.lt.u32 %p12, %r56, %r1; @%p12 st.global.f32 [%rd43+8], %y2;\n"
    "  add.u32 %r56, %r52, 3; setp.lt.u32 %p12, %r56, %r1; @%p12 st.global.f32 [%rd43+12], %y3;\n"
    "  mul.wide.u32 %rd43, %r53, 4; add.s64 %rd43, %rd20, %rd43;\n"
    "  add.u32 %r56, %r53, 0; setp.lt.u32 %p12, %r56, %r1; @%p12 st.global.f32 [%rd43+0], %y4;\n"
    "  add.u32 %r56, %r53, 1; setp.lt.u32 %p12, %r56, %r1; @%p12 st.global.f32 [%rd43+4], %y5;\n"
    "  add.u32 %r56, %r53, 2; setp.lt.u32 %p12, %r56, %r1; @%p12 st.global.f32 [%rd43+8], %y6;\n"
    "  add.u32 %r56, %r53, 3; setp.lt.u32 %p12, %r56, %r1; @%p12 st.global.f32 [%rd43+12], %y7;\n"
    "  mul.wide.u32 %rd43, %r54, 4; add.s64 %rd43, %rd20, %rd43;\n"
    "  add.u32 %r56, %r54, 0; setp.lt.u32 %p12, %r56, %r1; @%p12 st.global.f32 [%rd43+0], %y8;\n"
    "  add.u32 %r56, %r54, 1; setp.lt.u32 %p12, %r56, %r1; @%p12 st.global.f32 [%rd43+4], %y9;\n"
    "  add.u32 %r56, %r54, 2; setp.lt.u32 %p12, %r56, %r1; @%p12 st.global.f32 [%rd43+8], %y10;\n"
    "  add.u32 %r56, %r54, 3; setp.lt.u32 %p12, %r56, %r1; @%p12 st.global.f32 [%rd43+12], %y11;\n"
    "  mul.wide.u32 %rd43, %r55, 4; add.s64 %rd43, %rd20, %rd43;\n"
    "  add.u32 %r56, %r55, 0; setp.lt.u32 %p12, %r56, %r1; @%p12 st.global.f32 [%rd43+0], %y12;\n"
    "  add.u32 %r56, %r55, 1; setp.lt.u32 %p12, %r56, %r1; @%p12 st.global.f32 [%rd43+4], %y13;\n"
    "  add.u32 %r56, %r55, 2; setp.lt.u32 %p12, %r56, %r1; @%p12 st.global.f32 [%rd43+8], %y14;\n"
    "  add.u32 %r56, %r55, 3; setp.lt.u32 %p12, %r56, %r1; @%p12 st.global.f32 [%rd43+12], %y15;\n"
    "HK_SV_D:\n"
    "HK_SNEXT:\n"
    "  add.s64 %rd17, %rd17, %rd18; bra HK_KT0;\n"
    "HK_END: ret;\n"
    "}\n"
    "\n"
    /* 7b. alien_pr_interact_fwd_smem: block per batch row b (256 threads). Stages the M = T + 1 vectors in shared */
    /*     memory with an odd row pitch D + 1 (conflict-free column reads), then each thread computes whole pair dots in */
    /*     ascending K with separate mul / add roundings. Same output contract as alien_pr_interact_fwd. */
    ".visible .entry alien_pr_interact_fwd_smem(\n"
    "  .param .u64 p_dense, .param .u64 p_sparse, .param .u64 p_out, .param .s64 p_B, .param .s64 p_T, .param .s64 p_D\n"
    ") .maxntid 256, 1, 1 {\n"
    "  .reg .pred %p<8>; .reg .b32 %r<32>; .reg .b64 %rd<24>; .reg .f32 %f<6>;\n"
    "  ld.param.u64 %rd0, [p_dense]; ld.param.u64 %rd1, [p_sparse]; ld.param.u64 %rd2, [p_out];\n"
    "  ld.param.s64 %rd3, [p_B]; ld.param.s64 %rd4, [p_T]; ld.param.s64 %rd5, [p_D];\n"
    "  cvt.u32.u64 %r0, %rd4; cvt.u32.u64 %r1, %rd5; add.u32 %r2, %r0, 1;\n"
    "  mul.lo.u32 %r3, %r0, %r2; shr.u32 %r3, %r3, 1; add.u32 %r4, %r3, %r1;\n"
    "  add.u32 %r5, %r1, 1;\n"
    "  mov.u32 %r6, %ctaid.x; mov.u32 %r7, %tid.x; mov.u32 %r8, %ntid.x; mov.u32 %r9, smem_pr;\n"
    "  cvt.u64.u32 %rd6, %r6;\n"
    "  mul.lo.s64 %rd7, %rd6, %rd5; shl.b64 %rd7, %rd7, 2; add.s64 %rd7, %rd0, %rd7;\n"
    "  mul.lo.s64 %rd8, %rd6, %rd4; mul.lo.s64 %rd8, %rd8, %rd5; shl.b64 %rd8, %rd8, 2; add.s64 %rd8, %rd1, %rd8;\n"
    "  cvt.u64.u32 %rd9, %r4; mul.lo.s64 %rd9, %rd9, %rd6; shl.b64 %rd9, %rd9, 2; add.s64 %rd9, %rd2, %rd9;\n"
    "  mul.lo.u32 %r10, %r2, %r1; mov.u32 %r11, %r7;\n"
    "IFS_LD:\n"
    "  setp.ge.u32 %p0, %r11, %r10; @%p0 bra IFS_LD_DONE;\n"
    "  div.u32 %r12, %r11, %r1; mul.lo.u32 %r13, %r12, %r1; sub.u32 %r13, %r11, %r13;\n"
    "  setp.eq.u32 %p1, %r12, 0;\n"
    "  @%p1 mul.wide.u32 %rd10, %r13, 4;\n"
    "  @%p1 add.s64 %rd10, %rd7, %rd10;\n"
    "  @!%p1 sub.u32 %r14, %r11, %r1;\n"
    "  @!%p1 mul.wide.u32 %rd10, %r14, 4;\n"
    "  @!%p1 add.s64 %rd10, %rd8, %rd10;\n"
    "  ld.global.f32 %f0, [%rd10];\n"
    "  @%p1 mul.wide.u32 %rd11, %r13, 4;\n"
    "  @%p1 add.s64 %rd11, %rd9, %rd11;\n"
    "  @%p1 st.global.f32 [%rd11], %f0;\n"
    "  mad.lo.u32 %r15, %r12, %r5, %r13; shl.b32 %r15, %r15, 2; add.u32 %r15, %r9, %r15; st.shared.f32 [%r15], %f0;\n"
    "  add.u32 %r11, %r11, %r8; bra IFS_LD;\n"
    "IFS_LD_DONE:\n"
    "  bar.sync 0;\n"
    "  mov.u32 %r16, %r7;\n"
    "IFS_P:\n"
    "  setp.ge.u32 %p0, %r16, %r3; @%p0 bra IFS_END;\n"
    "  mov.u32 %r17, 0; mov.u32 %r18, %r16;\n"
    "IFS_DEC:\n"
    "  sub.u32 %r19, %r2, %r17; sub.u32 %r19, %r19, 1; setp.lt.u32 %p2, %r18, %r19; @%p2 bra IFS_DEC_DONE;\n"
    "  sub.u32 %r18, %r18, %r19; add.u32 %r17, %r17, 1; bra IFS_DEC;\n"
    "IFS_DEC_DONE:\n"
    "  add.u32 %r20, %r17, %r18; add.u32 %r20, %r20, 1;\n"
    "  mul.lo.u32 %r21, %r17, %r5; shl.b32 %r21, %r21, 2; add.u32 %r21, %r9, %r21;\n"
    "  mul.lo.u32 %r22, %r20, %r5; shl.b32 %r22, %r22, 2; add.u32 %r22, %r9, %r22;\n"
    "  mov.f32 %f1, 0f00000000; mov.u32 %r23, 0;\n"
    "IFS_K:\n"
    "  setp.ge.u32 %p3, %r23, %r1; @%p3 bra IFS_ST;\n"
    "  ld.shared.f32 %f2, [%r21]; ld.shared.f32 %f3, [%r22]; mul.rn.f32 %f2, %f2, %f3; add.rn.f32 %f1, %f1, %f2;\n"
    "  add.u32 %r21, %r21, 4; add.u32 %r22, %r22, 4; add.u32 %r23, %r23, 1; bra IFS_K;\n"
    "IFS_ST:\n"
    "  add.u32 %r24, %r1, %r16; mul.wide.u32 %rd12, %r24, 4; add.s64 %rd12, %rd9, %rd12; st.global.f32 [%rd12], %f1;\n"
    "  add.u32 %r16, %r16, %r8; bra IFS_P;\n"
    "IFS_END: ret;\n"
    "}\n"
    "\n"
    /* 8b. alien_pr_interact_bwd_smem: block per batch row b (256 threads). Stages the M vectors (pitch D + 1) and the */
    /*     P pair gradients in shared memory; thread (i, d) adds g(i, j) * v_j[d] in ascending j exactly like */
    /*     alien_pr_interact_bwd, walking the pair index incrementally (bit-identical to the CPU op). */
    ".visible .entry alien_pr_interact_bwd_smem(\n"
    "  .param .u64 p_dout, .param .u64 p_dense, .param .u64 p_sparse, .param .u64 p_out, .param .s64 p_B, .param .s64 p_T, .param .s64 p_D\n"
    ") .maxntid 256, 1, 1 {\n"
    "  .reg .pred %p<8>; .reg .b32 %r<40>; .reg .b64 %rd<24>; .reg .f32 %f<6>;\n"
    "  ld.param.u64 %rd13, [p_dout]; ld.param.u64 %rd0, [p_dense]; ld.param.u64 %rd1, [p_sparse]; ld.param.u64 %rd2, [p_out];\n"
    "  ld.param.s64 %rd3, [p_B]; ld.param.s64 %rd4, [p_T]; ld.param.s64 %rd5, [p_D];\n"
    "  cvt.u32.u64 %r0, %rd4; cvt.u32.u64 %r1, %rd5; add.u32 %r2, %r0, 1;\n"
    "  mul.lo.u32 %r3, %r0, %r2; shr.u32 %r3, %r3, 1; add.u32 %r4, %r3, %r1;\n"
    "  add.u32 %r5, %r1, 1;\n"
    "  mov.u32 %r6, %ctaid.x; mov.u32 %r7, %tid.x; mov.u32 %r8, %ntid.x; mov.u32 %r9, smem_pr;\n"
    "  mul.lo.u32 %r25, %r2, %r5; shl.b32 %r25, %r25, 2; add.u32 %r25, %r9, %r25;\n"
    "  cvt.u64.u32 %rd6, %r6;\n"
    "  mul.lo.s64 %rd7, %rd6, %rd5; shl.b64 %rd7, %rd7, 2; add.s64 %rd7, %rd0, %rd7;\n"
    "  mul.lo.s64 %rd8, %rd6, %rd4; mul.lo.s64 %rd8, %rd8, %rd5; shl.b64 %rd8, %rd8, 2; add.s64 %rd8, %rd1, %rd8;\n"
    "  cvt.u64.u32 %rd9, %r4; mul.lo.s64 %rd9, %rd9, %rd6; shl.b64 %rd9, %rd9, 2; add.s64 %rd9, %rd13, %rd9;\n"
    "  mul.lo.u32 %r10, %r2, %r1; mov.u32 %r11, %r7;\n"
    "IBS_LD:\n"
    "  setp.ge.u32 %p0, %r11, %r10; @%p0 bra IBS_LG;\n"
    "  div.u32 %r12, %r11, %r1; mul.lo.u32 %r13, %r12, %r1; sub.u32 %r13, %r11, %r13;\n"
    "  setp.eq.u32 %p1, %r12, 0;\n"
    "  @%p1 mul.wide.u32 %rd10, %r13, 4;\n"
    "  @%p1 add.s64 %rd10, %rd7, %rd10;\n"
    "  @!%p1 sub.u32 %r14, %r11, %r1;\n"
    "  @!%p1 mul.wide.u32 %rd10, %r14, 4;\n"
    "  @!%p1 add.s64 %rd10, %rd8, %rd10;\n"
    "  ld.global.f32 %f0, [%rd10];\n"
    "  mad.lo.u32 %r15, %r12, %r5, %r13; shl.b32 %r15, %r15, 2; add.u32 %r15, %r9, %r15; st.shared.f32 [%r15], %f0;\n"
    "  add.u32 %r11, %r11, %r8; bra IBS_LD;\n"
    "IBS_LG:\n"
    "  mov.u32 %r11, %r7;\n"
    "IBS_LG2:\n"
    "  setp.ge.u32 %p0, %r11, %r3; @%p0 bra IBS_SYNC;\n"
    "  add.u32 %r14, %r1, %r11; mul.wide.u32 %rd10, %r14, 4; add.s64 %rd10, %rd9, %rd10; ld.global.f32 %f0, [%rd10];\n"
    "  shl.b32 %r15, %r11, 2; add.u32 %r15, %r25, %r15; st.shared.f32 [%r15], %f0;\n"
    "  add.u32 %r11, %r11, %r8; bra IBS_LG2;\n"
    "IBS_SYNC:\n"
    "  bar.sync 0;\n"
    "  mov.u32 %r11, %r7;\n"
    "IBS_E:\n"
    "  setp.ge.u32 %p0, %r11, %r10; @%p0 bra IBS_END;\n"
    "  div.u32 %r12, %r11, %r1; mul.lo.u32 %r13, %r12, %r1; sub.u32 %r13, %r11, %r13;\n"
    "  mov.f32 %f1, 0f00000000;\n"
    "  setp.eq.u32 %p1, %r12, 0;\n"
    "  @%p1 mul.wide.u32 %rd10, %r13, 4;\n"
    "  @%p1 add.s64 %rd10, %rd9, %rd10;\n"
    "  @%p1 ld.global.f32 %f1, [%rd10];\n"
    "  sub.u32 %r16, %r12, 1; mov.u32 %r17, 0;\n"
    "  shl.b32 %r18, %r13, 2; add.u32 %r18, %r9, %r18;\n"
    "  shl.b32 %r19, %r5, 2;\n"
    "IBS_JL:\n"
    "  setp.ge.u32 %p2, %r17, %r12; @%p2 bra IBS_JG;\n"
    "  shl.b32 %r20, %r16, 2; add.u32 %r20, %r25, %r20; ld.shared.f32 %f2, [%r20]; ld.shared.f32 %f3, [%r18];\n"
    "  mul.rn.f32 %f2, %f2, %f3; add.rn.f32 %f1, %f1, %f2;\n"
    "  sub.u32 %r21, %r2, %r17; sub.u32 %r21, %r21, 2; add.u32 %r16, %r16, %r21;\n"
    "  add.u32 %r18, %r18, %r19; add.u32 %r17, %r17, 1; bra IBS_JL;\n"
    "IBS_JG:\n"
    "  mul.lo.u32 %r22, %r12, %r2; add.u32 %r23, %r12, 1; mul.lo.u32 %r23, %r23, %r12; shr.u32 %r23, %r23, 1; sub.u32 %r22, %r22, %r23;\n"
    "  add.u32 %r17, %r12, 1; add.u32 %r18, %r18, %r19;\n"
    "IBS_JG2:\n"
    "  setp.ge.u32 %p2, %r17, %r2; @%p2 bra IBS_ST;\n"
    "  shl.b32 %r20, %r22, 2; add.u32 %r20, %r25, %r20; ld.shared.f32 %f2, [%r20]; ld.shared.f32 %f3, [%r18];\n"
    "  mul.rn.f32 %f2, %f2, %f3; add.rn.f32 %f1, %f1, %f2;\n"
    "  add.u32 %r22, %r22, 1; add.u32 %r18, %r18, %r19; add.u32 %r17, %r17, 1; bra IBS_JG2;\n"
    "IBS_ST:\n"
    "  @%p1 mad.lo.s64 %rd11, %rd6, %rd5, 0;\n"
    "  @!%p1 mul.lo.s64 %rd11, %rd3, %rd5;\n"
    "  @!%p1 mad.lo.s64 %rd12, %rd6, %rd4, 0;\n"
    "  @!%p1 cvt.u64.u32 %rd14, %r12;\n"
    "  @!%p1 add.s64 %rd12, %rd12, %rd14;\n"
    "  @!%p1 sub.s64 %rd12, %rd12, 1;\n"
    "  @!%p1 mad.lo.s64 %rd11, %rd12, %rd5, %rd11;\n"
    "  cvt.u64.u32 %rd15, %r13; add.s64 %rd11, %rd11, %rd15; shl.b64 %rd11, %rd11, 2; add.s64 %rd11, %rd2, %rd11;\n"
    "  st.global.f32 [%rd11], %f1;\n"
    "  add.u32 %r11, %r11, %r8; bra IBS_E;\n"
    "IBS_END: ret;\n"
    "}\n"
    "\n"
    /* CR3-W1: TOPK_F32 and the replay batch copy ride in this module so rt_cuda_shutdown owns
     * their lifetime. */
    RT_CUDA_TOPK_F32_PTX_SRC RT_CUDA_BCOPY_PTX_SRC RT_CUDA_TBE_FAST_PTX_SRC RT_CUDA_HSTU_FAST_PTX_SRC
    RT_CUDA_TOPK_FAST_PTX_SRC; /* CR7-W2 */
/* CR3-W1 begin */
/* alien_topk_f32_radix handle of the most recently loaded plan_recsys module. RtState (rt_common.h)
 * has no slot for it; every module load goes through rt_cuda_ensure_plan_recsys_mod, which
 * refreshes this pair, so a matching module pointer always names a live, current function. */
static struct { CUmodule mod; CUfunction fn; } g_rt_topk_fn;
/* Same for alien_plan_batch_copy; ok is -1 until the one-time probe ran on that module, then 1 when
 * the kernel copied correctly (a test driver that does not execute PTX fails it: 0, plain copies). */
static struct { CUmodule mod; CUfunction fn; int ok; } g_rt_bcopy;
/* CR3-W1 end */
/* Lazy loader for RT_CUDA_PLAN_RECSYS_PTX. Must run outside stream capture (the plan
 * warm-up pass and every eager op call it before any capture). */
__attribute__((unused))
static bool rt_cuda_ensure_plan_recsys_mod(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.plan_recsys_mod) return true;
    if (!st->is_cuda || !st->cu.loaded) {
        if (errcode) strcpy(errcode, "ERR_NO_CUDA");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "CUDA not initialized");
        return false;
    }
    if (st->cu.is_capturing) {
        if (errcode) strcpy(errcode, "ERR_CUDA");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "plan_recsys module must load before stream capture");
        return false;
    }
    CUmodule mod = NULL;
    CUresult r = st->cu.cuModuleLoadDataEx(&mod, RT_CUDA_PLAN_RECSYS_PTX, 0, NULL, NULL);
    if (r != CUDA_SUCCESS || !mod) {
        if (errcode) strcpy(errcode, "ERR_CUDA");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "cuModuleLoadDataEx(plan_recsys) failed: %d", r);
        return false;
    }
    CUfunction topk_fn = NULL, bcopy_fn = NULL;
    struct { CUfunction *fn; const char *name; } tab[] = {
        { &st->cu.fn_pr_tbe_fwd, "alien_pr_tbe_fwd" },
        { &st->cu.fn_pr_tbe_insert, "alien_pr_tbe_insert" },
        { &st->cu.fn_pr_tbe_assign, "alien_pr_tbe_assign" },
        { &st->cu.fn_pr_tbe_accum, "alien_pr_tbe_accum" },
        { &st->cu.fn_pr_tbe_adagrad, "alien_pr_tbe_adagrad" },
        { &st->cu.fn_pr_tbe_qfwd, "alien_pr_tbe_quant_fwd" },
        { &st->cu.fn_pr_interact_fwd, "alien_pr_interact_fwd" },
        { &st->cu.fn_pr_interact_bwd, "alien_pr_interact_bwd" },
        { &st->cu.fn_pr_interact_fwd_smem, "alien_pr_interact_fwd_smem" },
        { &st->cu.fn_pr_interact_bwd_smem, "alien_pr_interact_bwd_smem" },
        { &st->cu.fn_pr_gemm_epi, "alien_pr_gemm_epi" },
        { &st->cu.fn_pr_p2j, "alien_pr_p2j_bsearch" },
        { &st->cu.fn_pr_hstu_fwd, "alien_pr_hstu_fwd" },
        { &st->cu.fn_pr_hstu_dq, "alien_pr_hstu_dq" },
        { &st->cu.fn_pr_hstu_dkv, "alien_pr_hstu_dkv" },
        /* CR3-W1 */
        { &topk_fn, "alien_topk_f32_radix" },
        { &bcopy_fn, "alien_plan_batch_copy" },
    };
    for (size_t i = 0; i < sizeof(tab) / sizeof(tab[0]); ++i) {
        if (st->cu.cuModuleGetFunction(tab[i].fn, mod, tab[i].name) != CUDA_SUCCESS) {
            st->cu.cuModuleUnload(mod);
            if (errcode) strcpy(errcode, "ERR_CUDA");
            if (errbuf && errsz > 0) snprintf(errbuf, errsz, "cuModuleGetFunction(%s) failed", tab[i].name);
            return false;
        }
    }
    st->cu.plan_recsys_mod = mod;
    g_rt_topk_fn.mod = mod;
    g_rt_topk_fn.fn = topk_fn;
    g_rt_bcopy.mod = mod;
    g_rt_bcopy.fn = bcopy_fn;
    g_rt_bcopy.ok = -1;
    (void)rt_tbe_fast_bind(st, mod, NULL); /* CR5-W3 */
    (void)rt_hstu_fast_bind(st, mod, NULL); /* CR6-W2 */
    (void)rt_topk_fast_bind(st, mod, NULL); /* CR7-W2 */
    return true;
}
/* CR2-W3 end */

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
 * CPU-side precomputation is strictly required (unique_consecutive n_unique),
 * which is therefore marked cgraph-unsafe in rt_plan_is_cgraph_safe.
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

/* CR2-W3 begin */
static bool rt_cuda_op_p2j_bsearch(RtState *st, const RtSlot *dense, const RtSlot *offsets,
                                   int64_t B, int64_t max_len, int64_t D, int64_t L,
                                   uint64_t *out_h, char *errcode, char *errbuf, size_t errsz);

/* 6. Padded -> Jagged. Each (l, d) thread binary-searches offsets on the device
 * (alien_pr_p2j_bsearch), so no batch_id precompute, no DtoH and no sync: CUDA-Graph-safe.
 * alien_plan_padded_to_jagged_f32 (explicit batch_id input) stays in the module for tooling. */
static bool rt_cuda_op_padded_to_jagged(RtState *st, const RtSlot *dense, const RtSlot *offsets,
                                        int64_t B, int64_t max_len, int64_t D, int64_t L,
                                        uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    return rt_cuda_op_p2j_bsearch(st, dense, offsets, B, max_len, D, L, out_h, errcode, errbuf, errsz);
}
/* CR2-W3 end */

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

/* CR2-W3 begin */
/* -------------------------------------------------------------------------
 * CUDA wrappers for the RecSys plan ops (RT_CUDA_PLAN_RECSYS_PTX).
 *
 * Shapes, dtypes and size products are validated on the host from slot metadata only:
 * offsets and indices never leave the device, so every op below (except the one-time
 * TBE_QUANT_PACK) is stream-ordered and records into a CUDA Graph.
 * ------------------------------------------------------------------------- */

/* Plan-owned persistent device scratch: a captured graph keeps these addresses, so they are
 * allocated outside capture (the warm-up pass) and freed only with the plan. */
typedef struct RtCudaScratch {
    CUdeviceptr ptr;
    size_t bytes;
    bool dirty; /* a failed launch may have left nonzero gradient rows: re-zero on next use */
    /* Gradient window [zoff, zoff + zbytes) the last executed zeroing cleared (zbytes 0: none). The
     * update kernel keeps it zero, but another index count moves the window onto bytes the hash
     * keys (-1 fill, read back as NaN gradients), values or row lists used, so it is re-zeroed. */
    size_t zoff, zbytes;
} RtCudaScratch;

static void rt_cuda_scratch_release(RtState *st, RtCudaScratch *sc) {
    if (!sc) return;
    if (sc->ptr && st && st->is_cuda && st->cu.loaded &&
        !st->cu.is_capturing && !st->cu.capture_stuck && st->cu.cuMemFree_v2) {
        (void)st->cu.cuMemFree_v2(sc->ptr);
    }
    sc->ptr = 0;
    sc->bytes = 0;
    sc->dirty = false;
    sc->zoff = 0;
    sc->zbytes = 0;
}

/* Grows sc to at least need bytes (never during capture). *fresh reports a new allocation. */
static bool rt_cuda_scratch_ensure(RtState *st, RtCudaScratch *sc, size_t need, bool *fresh,
                                   char *errcode, char *errbuf, size_t errsz) {
    *fresh = false;
    if (sc->ptr && sc->bytes >= need) return true;
    if (st->cu.is_capturing) {
        rt_cgraph_mark_failed(st);
        return rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_CUDA", "plan scratch must be reserved before capture");
    }
    if (sc->ptr) {
        if (rt_cuda_sync(st) != CUDA_SUCCESS)
            return rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_CUDA", "plan scratch sync failed");
        rt_cuda_scratch_release(st, sc);
    }
    CUdeviceptr p = 0;
    if (st->cu.cuMemAlloc_v2(&p, need ? need : 1) != CUDA_SUCCESS || !p)
        return rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_OOM", "plan scratch allocation failed");
    sc->ptr = p;
    sc->bytes = need ? need : 1;
    sc->dirty = false;
    sc->zoff = 0;
    sc->zbytes = 0;
    *fresh = true;
    return true;
}

static inline bool rt_pr_idx_dt(RtDtype dt) { return dt == DT_I32 || dt == DT_I64; }

/* One stream-ordered launch on st->cu.stream; empty grids are a no-op. */
static bool rt_pr_launch(RtState *st, CUfunction fn, unsigned int gx, unsigned int gy, unsigned int gz,
                         unsigned int bx, unsigned int by, unsigned int smem, void **params,
                         const char *what, char *errcode, char *errbuf, size_t errsz) {
    if (gx == 0 || gy == 0 || gz == 0) return true;
    CUresult r = st->cu.cuLaunchKernel(fn, gx, gy, gz, bx, by, 1u, smem, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) {
        if (errcode) strcpy(errcode, "ERR_CUDA");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "%s launch failed: %d", what, r);
        return false;
    }
    st->cuda_launches++;
    return true;
}

static bool rt_pr_memset32(RtState *st, CUdeviceptr p, uint32_t v, size_t n,
                           char *errcode, char *errbuf, size_t errsz) {
    if (n == 0) return true;
    if (st->cu.cuMemsetD32Async(p, v, n, st->cu.stream) != CUDA_SUCCESS)
        return rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_CUDA", "cuMemsetD32Async(plan recsys) failed");
    return true;
}

/* Zeroes nbytes (a multiple of 2) with the widest memset the size allows. */
static bool rt_pr_zero_bytes(RtState *st, CUdeviceptr p, size_t nbytes,
                             char *errcode, char *errbuf, size_t errsz) {
    if (nbytes == 0) return true;
    if ((nbytes & 3u) == 0) return rt_pr_memset32(st, p, 0u, nbytes / 4u, errcode, errbuf, errsz);
    if (st->cu.cuMemsetD8Async && st->cu.cuMemsetD8Async(p, 0, nbytes, st->cu.stream) == CUDA_SUCCESS) return true;
    return rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_CUDA", "cuMemsetD8Async(plan recsys) failed");
}

/* Bag grid for the (bag, d) kernels: block (bx, by) with bx a warp multiple covering D. */
static bool rt_pr_bag_grid(int64_t nbags, int64_t D, unsigned int *bx, unsigned int *by,
                           unsigned int *gx, unsigned int *gy) {
    unsigned int x = D >= 256 ? 256u : (unsigned int)(((D + 31) / 32) * 32);
    if (x == 0) x = 32u;
    unsigned int y = 256u / x;
    if (y == 0) y = 1u;
    uint64_t ngx = ((uint64_t)nbags + y - 1) / y, ngy = ((uint64_t)D + x - 1) / x;
    if (ngx > (uint64_t)INT32_MAX || ngy > 65535u) return false;
    *bx = x; *by = y; *gx = (unsigned int)ngx; *gy = (unsigned int)ngy;
    return true;
}

/* Shared TBE CSR metadata checks (no device reads): i32/i64 offsets and indices, optional f32
 * per-sample weights covering every index, table_row_offsets >= T + 1, bag_offsets >= T * B + 1. */
static bool rt_pr_tbe_csr_check(const char *op, const RtSlot *ro, const RtSlot *idx, const RtSlot *bo,
                                const RtSlot *psw, int64_t B, int64_t T, int64_t *out_tb,
                                char *errcode, char *errbuf, size_t errsz) {
    char msg[160];
    int64_t tb = 0, tb1 = 0, t1 = 0;
    if (!ro || !idx || !bo) {
        snprintf(msg, sizeof(msg), "stale %s CSR handle", op);
        return rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_STALE_HANDLE", msg);
    }
    if (!ro->is_cuda || !idx->is_cuda || !bo->is_cuda || (psw && !psw->is_cuda) ||
        !rt_pr_idx_dt(ro->dtype) || !rt_pr_idx_dt(idx->dtype) || !rt_pr_idx_dt(bo->dtype)) {
        snprintf(msg, sizeof(msg), "%s index/offset tensors must be CUDA i64 or i32", op);
        return rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", msg);
    }
    if (psw && (psw->dtype != DT_F32 || psw->numel < idx->numel)) {
        snprintf(msg, sizeof(msg), "%s per_sample_weights must be f32 with numel >= indices.numel", op);
        return rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", msg);
    }
    if (B < 0 || T < 0 || __builtin_add_overflow(T, 1, &t1) || __builtin_mul_overflow(T, B, &tb) ||
        __builtin_add_overflow(tb, 1, &tb1) || ro->numel < t1 || bo->numel < tb1) {
        snprintf(msg, sizeof(msg), "%s invalid B/T or short table_row_offsets / bag_offsets", op);
        return rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_RANGE", msg);
    }
    *out_tb = tb;
    return true;
}

static inline int32_t rt_pr_wdt(RtDtype dt) { return dt == DT_F32 ? 0 : (dt == DT_BF16 ? 1 : 2); }

/* CR5-W3: fast TBE dispatch (warp-per-bag forward, sort-based deterministic backward). */
#define RT_TBE_FAST_HOST 1
#include "rt_cuda_tbe_fast.h"

/* TBE_FWD on CUDA: out [B, T, D] f32 from f32 / bf16 / f16 weights (sum or mean, optional psw). */
static bool rt_cuda_op_tbe_fwd(RtState *st, const RtSlot *w, const RtSlot *ro, const RtSlot *idx,
                               const RtSlot *bo, const RtSlot *psw, int64_t B, int64_t T, int64_t D, int mode,
                               uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    if (!w || !w->is_cuda || (w->dtype != DT_F32 && w->dtype != DT_BF16 && w->dtype != DT_F16) ||
        D < 0 || (mode != 0 && mode != 1))
        return rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "invalid CUDA TBE_FWD args");
    int64_t tb = 0, out_n = 0;
    if (!rt_pr_tbe_csr_check("TBE_FWD", ro, idx, bo, psw, B, T, &tb, errcode, errbuf, errsz)) return false;
    if (__builtin_mul_overflow(tb, D, &out_n))
        return rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_RANGE", "CUDA TBE_FWD output shape overflow");
    unsigned int bx = 0, by = 0, gx = 0, gy = 0;
    if (!rt_pr_bag_grid(tb, D, &bx, &by, &gx, &gy))
        return rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "CUDA TBE_FWD grid too large");
    if (!rt_cuda_ensure_plan_recsys_mod(st, errcode, errbuf, errsz)) return false;
    int slot = rt_alloc_slot_ex(st, DT_F32, out_n, false, out_h, errbuf, errsz);
    if (slot < 0) return rt_cuda_plan_err(errcode, NULL, 0, "ERR_OOM", "");
    if (out_n == 0) return true;
    int fr = rt_tbe_fast_fwd(st, w, ro, idx, bo, psw, B, T, D, mode, st->slots[slot].dev_ptr, errcode, errbuf, errsz);
    if (fr != 0) { /* CR5-W3 */
        if (fr > 0) return true;
        rt_free_slot_idx(st, slot); *out_h = 0;
        return false;
    }
    int64_t L = idx->numel, R = D > 0 ? w->numel / D : 0;
    int32_t mi = mode, wdt = rt_pr_wdt(w->dtype), i64 = idx->dtype == DT_I64, ro64 = ro->dtype == DT_I64,
            bo64 = bo->dtype == DT_I64;
    CUdeviceptr pw = w->dev_ptr, pro = ro->dev_ptr, pidx = idx->dev_ptr, pbo = bo->dev_ptr,
                ppsw = psw ? psw->dev_ptr : (CUdeviceptr)0, pout = st->slots[slot].dev_ptr;
    void *params[16] = { &pw, &pro, &pidx, &pbo, &ppsw, &pout, &B, &T, &D, &L, &R, &mi, &wdt, &i64, &ro64, &bo64 };
    if (!rt_pr_launch(st, st->cu.fn_pr_tbe_fwd, gx, gy, 1u, bx, by, 0u, params, "TBE_FWD", errcode, errbuf, errsz)) {
        rt_free_slot_idx(st, slot); *out_h = 0;
        return false;
    }
    return true;
}

/* TBE_QUANT_FWD on CUDA: fused INT8 / INT4 / FP8 row-wise dequant + bag pooling into [B, T, D] f32. */
static bool rt_cuda_op_tbe_quant_fwd(RtState *st, const RtSlot *q, const RtSlot *qp, const RtSlot *ro,
                                     const RtSlot *idx, const RtSlot *bo, const RtSlot *psw,
                                     int64_t B, int64_t T, int64_t D, int bits, int mode,
                                     uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    if (!q || !qp || !q->is_cuda || !qp->is_cuda || q->dtype != DT_U8 || qp->dtype != DT_F32 ||
        D <= 0 || !rt_tbe_quant_valid(bits) || (mode != 0 && mode != 1))
        return rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "invalid CUDA TBE_QUANT_FWD args");
    if (bits == RT_TBE_FP8 && (q->numel % D != 0 || q->numel / D != qp->numel))
        return rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_RANGE", "FP8 TBE expects W[R,D] and scale[R]");
    int64_t tb = 0, out_n = 0;
    if (!rt_pr_tbe_csr_check("TBE_QUANT_FWD", ro, idx, bo, psw, B, T, &tb, errcode, errbuf, errsz)) return false;
    if (__builtin_mul_overflow(tb, D, &out_n))
        return rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_RANGE", "CUDA TBE_QUANT_FWD output shape overflow");
    unsigned int bx = 0, by = 0, gx = 0, gy = 0;
    if (!rt_pr_bag_grid(tb, D, &bx, &by, &gx, &gy))
        return rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "CUDA TBE_QUANT_FWD grid too large");
    if (!rt_cuda_ensure_plan_recsys_mod(st, errcode, errbuf, errsz)) return false;
    int slot = rt_alloc_slot_ex(st, DT_F32, out_n, false, out_h, errbuf, errsz);
    if (slot < 0) return rt_cuda_plan_err(errcode, NULL, 0, "ERR_OOM", "");
    if (out_n == 0) return true;
    int64_t qstride = rt_tbe_quant_stride(bits, D);
    int64_t rq = q->numel / qstride, rp = qp->numel / rt_tbe_quant_params(bits);
    int64_t L = idx->numel, R = rq < rp ? rq : rp;
    int32_t bi = bits, mi = mode, i64 = idx->dtype == DT_I64, ro64 = ro->dtype == DT_I64, bo64 = bo->dtype == DT_I64;
    CUdeviceptr pq = q->dev_ptr, pqp = qp->dev_ptr, pro = ro->dev_ptr, pidx = idx->dev_ptr, pbo = bo->dev_ptr,
                ppsw = psw ? psw->dev_ptr : (CUdeviceptr)0, pout = st->slots[slot].dev_ptr;
    void *params[18] = { &pq, &pqp, &pro, &pidx, &pbo, &ppsw, &pout, &B, &T, &D, &L, &R, &qstride,
                         &bi, &mi, &i64, &ro64, &bo64 };
    if (!rt_pr_launch(st, st->cu.fn_pr_tbe_qfwd, gx, gy, 1u, bx, by, 0u, params, "TBE_QUANT_FWD",
                      errcode, errbuf, errsz)) {
        rt_free_slot_idx(st, slot); *out_h = 0;
        return false;
    }
    return true;
}

/* TBE_QUANT_PACK on CUDA: one-time host pack (bit-identical to the CPU packer) and upload of
 * [rows, q_stride] u8 codes + f32 (scale only for FP8, scale and bias otherwise). Never captured. */
static bool rt_cuda_op_tbe_quant_pack(RtState *st, const RtSlot *w, int64_t rows, int64_t D, int bits,
                                      uint64_t *out_q_h, uint64_t *out_p_h,
                                      char *errcode, char *errbuf, size_t errsz) {
    if (!w || !w->is_cuda || w->dtype != DT_F32 || rows < 0 || D <= 0 || !rt_tbe_quant_valid(bits))
        return rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "invalid CUDA TBE_QUANT_PACK args");
    if (st->cu.is_capturing)
        return rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_UNSUPPORTED", "TBE_QUANT_PACK cannot run during capture");
    int64_t q_stride = rt_tbe_quant_stride(bits, D), w_n = 0, q_n = 0, p_n = 0;
    if (__builtin_mul_overflow(rows, D, &w_n) || w->numel < w_n ||
        __builtin_mul_overflow(rows, q_stride, &q_n) || __builtin_mul_overflow(rows, rt_tbe_quant_params(bits), &p_n))
        return rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_RANGE", "TBE_QUANT_PACK shape overflow or weights too small");
    float *hw = (float *)malloc((size_t)(w_n > 0 ? w_n : 1) * sizeof(float));
    uint8_t *hq = (uint8_t *)malloc((size_t)(q_n > 0 ? q_n : 1));
    float *hp = (float *)malloc((size_t)(p_n > 0 ? p_n : 1) * sizeof(float));
    if (!hw || !hq || !hp) {
        free(hw); free(hq); free(hp);
        return rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_OOM", "TBE_QUANT_PACK host staging OOM");
    }
    bool ok = rt_cuda_sync(st) == CUDA_SUCCESS &&
              (w_n == 0 || st->cu.cuMemcpyDtoH_v2(hw, w->dev_ptr, (size_t)w_n * sizeof(float)) == CUDA_SUCCESS);
    if (!ok) {
        free(hw); free(hq); free(hp);
        return rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_CUDA", "TBE_QUANT_PACK weights download failed");
    }
    for (int64_t i = 0; bits != RT_TBE_FP8 && i < w_n; ++i) {
        if (!isfinite(hw[i])) {
            free(hw); free(hq); free(hp);
            return rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "TBE_QUANT_PACK non-finite weight");
        }
    }
    rt_tbe_quant_pack_rows(hw, rows, D, bits, hq, hp);
    free(hw);
    int qs = rt_alloc_slot_ex(st, DT_U8, q_n, false, out_q_h, errbuf, errsz);
    if (qs < 0) { free(hq); free(hp); return rt_cuda_plan_err(errcode, NULL, 0, "ERR_OOM", ""); }
    int ps = rt_alloc_slot_ex(st, DT_F32, p_n, false, out_p_h, errbuf, errsz);
    if (ps < 0) {
        rt_free_slot_idx(st, qs); *out_q_h = 0; free(hq); free(hp);
        return rt_cuda_plan_err(errcode, NULL, 0, "ERR_OOM", "");
    }
    ok = (q_n == 0 || st->cu.cuMemcpyHtoD_v2(st->slots[qs].dev_ptr, hq, (size_t)q_n) == CUDA_SUCCESS) &&
         (p_n == 0 || st->cu.cuMemcpyHtoD_v2(st->slots[ps].dev_ptr, hp, (size_t)p_n * sizeof(float)) == CUDA_SUCCESS);
    free(hq); free(hp);
    if (!ok) {
        rt_free_slot_idx(st, qs); rt_free_slot_idx(st, ps); *out_q_h = 0; *out_p_h = 0;
        return rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_CUDA", "TBE_QUANT_PACK upload failed");
    }
    return true;
}

/* Sparse TBE backward + RowWiseAdagrad on CUDA, updating weights / row_acc in place. With
 * ps != NULL (plan mode) the hash / gradient scratch is plan-owned and persistent so a captured
 * graph replays against stable addresses, and cnt_h receives the i64 active-row count (the
 * plan op's output); with ps == NULL (direct verb) a temporary slot holds scratch and count.
 * The update kernel keeps the gradient rows zero between calls; a run whose index count moves
 * the gradient window (ps->zoff / zbytes) clears the new window first. */
static bool rt_cuda_op_tbe_bwd_adagrad(RtState *st, RtSlot *w, RtSlot *acc, const RtSlot *dout,
                                       const RtSlot *ro, const RtSlot *idx, const RtSlot *bo, const RtSlot *psw,
                                       int64_t B, int64_t T, int64_t D, double lr, double eps, double wd,
                                       int mode, int sr_mode, RtCudaScratch *ps, uint64_t *cnt_h,
                                       char *errcode, char *errbuf, size_t errsz) {
    if (!w || !acc || !dout || !w->is_cuda || !acc->is_cuda || !dout->is_cuda ||
        (w->dtype != DT_F32 && w->dtype != DT_BF16 && w->dtype != DT_F16) ||
        acc->dtype != DT_F32 || dout->dtype != DT_F32 || D <= 0 || (mode != 0 && mode != 1) ||
        !isfinite(lr) || lr < 0.0 || lr > FLT_MAX || !isfinite(eps) || eps <= 0.0 || eps > FLT_MAX ||
        !isfinite(wd) || wd < 0.0 || wd > FLT_MAX)
        return rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "invalid CUDA TBE_BWD_ADAGRAD args");
    if (sr_mode != 0)
        return rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_UNSUPPORTED",
                                "CUDA TBE_BWD_ADAGRAD supports round-to-nearest (sr_mode 0) only");
    float lrf = (float)lr, epsf = (float)eps, wdf = (float)wd, inv_d = 1.0f / (float)D;
    if (!isfinite(lrf) || lrf < 0.0f || !isfinite(epsf) || epsf <= 0.0f || !isfinite(wdf) || wdf < 0.0f)
        return rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "invalid narrowed TBE_BWD_ADAGRAD args");
    if (w == acc || w == dout || acc == dout || w->dev_ptr == acc->dev_ptr ||
        w->dev_ptr == dout->dev_ptr || acc->dev_ptr == dout->dev_ptr)
        return rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "TBE_BWD_ADAGRAD in_place handles must not alias");
    int64_t tb = 0, dout_n = 0;
    if (!rt_pr_tbe_csr_check("TBE_BWD_ADAGRAD", ro, idx, bo, psw, B, T, &tb, errcode, errbuf, errsz)) return false;
    if (__builtin_mul_overflow(tb, D, &dout_n) || dout->numel < dout_n)
        return rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_RANGE", "TBE_BWD_ADAGRAD dout shape mismatch");
    if (psw && (psw == w || psw == acc || psw->dev_ptr == w->dev_ptr || psw->dev_ptr == acc->dev_ptr))
        return rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "TBE_BWD_ADAGRAD psw must not alias updated state");
    int64_t L = idx->numel, R = w->numel / D;
    if (acc->numel < R) R = acc->numel;
    RtTbeFastBwdArgs fa = { w, acc, dout, ro, idx, bo, psw, B, T, D, R, lrf, epsf, wdf, inv_d, mode };
    int fr = rt_tbe_fast_bwd(st, &fa, ps, cnt_h, errcode, errbuf, errsz); /* CR5-W3 */
    if (fr != 0) return fr > 0;
    int64_t rows_cap = L < R ? L : R;
    unsigned int bx = 0, by = 0, gx = 0, gy = 0;
    if (!rt_pr_bag_grid(tb, D, &bx, &by, &gx, &gy) || rows_cap > (int64_t)INT32_MAX)
        return rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "CUDA TBE_BWD_ADAGRAD grid too large");
    int64_t cap = 16;
    while (cap < 2 * rows_cap) {
        if (cap > INT64_MAX / 4) return rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_RANGE", "TBE hash capacity overflow");
        cap <<= 1;
    }
    /* Scratch layout (256 B aligned): keys[cap] i64 | vals[cap] i64 | rows[rows_cap] i64 |
     * grads[rows_cap * D] f32 | count i64 (direct mode only), claim i64 (unbounded slot claims).
     * Overlapping malformed bags can insert more than rows_cap distinct rows: assign keeps the count
     * at min(claims, rows_cap) (excess rows get no slot) and the update kernel also bounds its slots
     * by rows_cap and its rows by R. */
    size_t a_keys = 0, a_vals = 0, a_rows = 0, a_grads = 0, a_cnt = 0, total = 0, rcd = 0, gbytes = 0;
    size_t kbytes = 0, rbytes = 0, kalign = 0, ralign = 0, galign = 0;
    size_t rc = (size_t)(rows_cap > 0 ? rows_cap : 1);
    if (__builtin_mul_overflow(rc, (size_t)D, &rcd) || __builtin_mul_overflow(rcd, (size_t)4, &gbytes) ||
        __builtin_mul_overflow((size_t)cap, (size_t)8, &kbytes) ||
        __builtin_mul_overflow(rc, (size_t)8, &rbytes) ||
        kbytes > SIZE_MAX - 255u || rbytes > SIZE_MAX - 255u || gbytes > SIZE_MAX - 255u)
        return rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_RANGE", "TBE scratch size overflow");
    kalign = (kbytes + 255u) & ~(size_t)255u;
    ralign = (rbytes + 255u) & ~(size_t)255u;
    galign = (gbytes + 255u) & ~(size_t)255u;
    if (__builtin_add_overflow(a_keys, kalign, &a_vals) || __builtin_add_overflow(a_vals, kalign, &a_rows) ||
        __builtin_add_overflow(a_rows, ralign, &a_grads) || __builtin_add_overflow(a_grads, galign, &a_cnt) ||
        __builtin_add_overflow(a_cnt, (size_t)256u, &total) || total > (size_t)INT64_MAX)
        return rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_RANGE", "TBE scratch size overflow");
    if (!rt_cuda_ensure_plan_recsys_mod(st, errcode, errbuf, errsz)) return false;
    int cnt_slot = -1, tmp_slot = -1;
    uint64_t tmp_h = 0;
    CUdeviceptr base = 0, p_cnt = 0;
    bool need_zero = false;
    if (ps) {
        bool fresh = false;
        if (!rt_cuda_scratch_ensure(st, ps, total, &fresh, errcode, errbuf, errsz)) return false;
        base = ps->ptr;
        need_zero = fresh || ps->dirty || ps->zoff != a_grads || ps->zbytes != gbytes;
    } else {
        tmp_slot = rt_alloc_slot_ex(st, DT_U8, (int64_t)total, false, &tmp_h, errbuf, errsz);
        if (tmp_slot < 0) return rt_cuda_plan_err(errcode, NULL, 0, "ERR_OOM", "");
        base = st->slots[tmp_slot].dev_ptr;
        need_zero = true;
    }
    if (cnt_h) {
        cnt_slot = rt_alloc_slot_ex(st, DT_I64, 1, false, cnt_h, errbuf, errsz);
        if (cnt_slot < 0) {
            if (tmp_slot >= 0) rt_free_slot_idx(st, tmp_slot);
            return rt_cuda_plan_err(errcode, NULL, 0, "ERR_OOM", "");
        }
        p_cnt = st->slots[cnt_slot].dev_ptr;
    } else {
        p_cnt = base + a_cnt;
    }
    CUdeviceptr p_keys = base + a_keys, p_vals = base + a_vals, p_rows = base + a_rows, p_grads = base + a_grads;
    CUdeviceptr p_claim = base + a_cnt + 8u;
    bool ok = rt_pr_memset32(st, base + a_cnt, 0u, 4u, errcode, errbuf, errsz) &&
              (p_cnt == base + a_cnt || rt_pr_memset32(st, p_cnt, 0u, 2u, errcode, errbuf, errsz));
    if (ok && need_zero) ok = rt_pr_memset32(st, p_grads, 0u, gbytes / 4u, errcode, errbuf, errsz);
    /* Only an executed clear proves the window zero; inside a capture mark dirty if moved/zeroed. */
    if (ok && ps) {
        if (!st->cu.is_capturing) {
            if (need_zero) ps->dirty = false;
            ps->zoff = a_grads;
            ps->zbytes = gbytes;
        } else if (need_zero || ps->zoff != a_grads || ps->zbytes != gbytes) {
            ps->dirty = true;
        }
    }
    /* The plan's pre-capture warm-up only reserves buffers: the first graph launch applies the update. */
    bool run = ok && !st->plan_warmup_dry && tb > 0 && rows_cap > 0;
    if (run) {
        int64_t mask = cap - 1, rows_cap64 = rows_cap;
        int32_t mi = mode, i64 = idx->dtype == DT_I64, ro64 = ro->dtype == DT_I64, bo64 = bo->dtype == DT_I64;
        int32_t wdt = rt_pr_wdt(w->dtype);
        CUdeviceptr pw = w->dev_ptr, pacc = acc->dev_ptr, pdout = dout->dev_ptr, pro = ro->dev_ptr,
                    pidx = idx->dev_ptr, pbo = bo->dev_ptr, ppsw = psw ? psw->dev_ptr : (CUdeviceptr)0;
        void *p_ins[12] = { &pro, &pidx, &pbo, &p_keys, &B, &T, &L, &R, &mask, &i64, &ro64, &bo64 };
        void *p_asg[7] = { &p_keys, &p_vals, &p_rows, &p_cnt, &cap, &rows_cap64, &p_claim };
        void *p_acc[18] = { &pro, &pidx, &pbo, &ppsw, &pdout, &p_keys, &p_vals, &p_grads,
                            &B, &T, &D, &L, &R, &mask, &mi, &i64, &ro64, &bo64 };
        void *p_upd[13] = { &pw, &pacc, &p_rows, &p_grads, &p_cnt, &D, &rows_cap64, &R, &lrf, &epsf, &wdf, &inv_d, &wdt };
        ok = rt_pr_memset32(st, p_keys, 0xFFFFFFFFu, (size_t)cap * 2u, errcode, errbuf, errsz) &&
             rt_pr_launch(st, st->cu.fn_pr_tbe_insert, rt_cuda_grid_1d((uint64_t)tb, 128u), 1u, 1u, 128u, 1u, 0u,
                          p_ins, "TBE_BWD insert", errcode, errbuf, errsz) &&
             rt_pr_launch(st, st->cu.fn_pr_tbe_assign, rt_cuda_grid_1d((uint64_t)cap, 256u), 1u, 1u, 256u, 1u, 0u,
                          p_asg, "TBE_BWD assign", errcode, errbuf, errsz) &&
             rt_pr_launch(st, st->cu.fn_pr_tbe_accum, gx, gy, 1u, bx, by, 0u,
                          p_acc, "TBE_BWD accum", errcode, errbuf, errsz) &&
             rt_pr_launch(st, st->cu.fn_pr_tbe_adagrad, (unsigned int)((rows_cap + 3) / 4), 1u, 1u, 128u, 1u, 0u,
                          p_upd, "TBE_BWD adagrad", errcode, errbuf, errsz);
        if (!ok && ps) ps->dirty = true;
    }
    if (tmp_slot >= 0) {
        /* A later synchronous upload could reuse the pooled scratch: drain the stream first
         * (inside a caller's capture the pool is pinned to the graph instead). */
        if (!st->cu.is_capturing) (void)rt_cuda_sync(st);
        rt_free_slot_idx(st, tmp_slot);
    }
    if (!ok) {
        if (cnt_slot >= 0) { rt_free_slot_idx(st, cnt_slot); *cnt_h = 0; }
        return false;
    }
    return true;
}

/* Direct TBE_BWD_ADAGRAD / TBE_BWD_ADAGRAD_SR verbs on CUDA: in_place updates the caller's
 * weights / row_acc, otherwise fresh device copies are updated and returned. */
static bool rt_cuda_tbe_bwd_direct(RtState *st, RtSlot *w, RtSlot *acc, const RtSlot *dout,
                                   const RtSlot *ro, const RtSlot *idx, const RtSlot *bo, const RtSlot *psw,
                                   int64_t B, int64_t T, int64_t D, double lr, double eps, double wd,
                                   int mode, bool in_place, int sr_mode,
                                   uint64_t *out_w_h, uint64_t *out_acc_h,
                                   char *errcode, char *errbuf, size_t errsz) {
    /* Validate dtypes before the out-of-place copies: ca is an f32 slot sized from acc->numel, so a
     * wider acc would overflow it and a narrower one would be reinterpreted as f32. */
    if (!w || !acc || !dout || !w->is_cuda || !acc->is_cuda || acc->dtype != DT_F32 ||
        (w->dtype != DT_F32 && w->dtype != DT_BF16 && w->dtype != DT_F16))
        return rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "invalid CUDA TBE_BWD_ADAGRAD args");
    if (in_place)
        return rt_cuda_op_tbe_bwd_adagrad(st, w, acc, dout, ro, idx, bo, psw, B, T, D, lr, eps, wd,
                                          mode, sr_mode, NULL, NULL, errcode, errbuf, errsz);
    uint64_t wh = 0, ah = 0;
    int ws = rt_alloc_slot_ex(st, w->dtype, w->numel, false, &wh, errbuf, errsz);
    if (ws < 0) return rt_cuda_plan_err(errcode, NULL, 0, "ERR_OOM", "");
    int as = rt_alloc_slot_ex(st, DT_F32, acc->numel, false, &ah, errbuf, errsz);
    if (as < 0) { rt_free_slot_idx(st, ws); return rt_cuda_plan_err(errcode, NULL, 0, "ERR_OOM", ""); }
    /* Re-resolve: the allocations never move slots, but keep the pointers explicit. cuMemcpyDtoDAsync_v2
     * is an optional driver export (NULL on drivers without it): rt_cuda_plan_copy_d2d falls back to a
     * synchronous copy instead of calling through a NULL pointer. */
    RtSlot *cw = &st->slots[ws], *ca = &st->slots[as];
    bool ok = rt_cuda_plan_copy_d2d(st, cw->dev_ptr, w->dev_ptr, w->nbytes) == CUDA_SUCCESS &&
              rt_cuda_plan_copy_d2d(st, ca->dev_ptr, acc->dev_ptr, acc->nbytes) == CUDA_SUCCESS;
    if (!ok) {
        /* The first copy may still be in flight: drain before the slots return to the pool. */
        if (!st->cu.is_capturing) (void)rt_cuda_sync(st);
        rt_free_slot_idx(st, ws); rt_free_slot_idx(st, as);
        return rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_CUDA", "TBE_BWD_ADAGRAD state copy failed");
    }
    if (!rt_cuda_op_tbe_bwd_adagrad(st, cw, ca, dout, ro, idx, bo, psw, B, T, D, lr, eps, wd,
                                    mode, sr_mode, NULL, NULL, errcode, errbuf, errsz)) {
        if (!st->cu.is_capturing) (void)rt_cuda_sync(st);
        rt_free_slot_idx(st, ws); rt_free_slot_idx(st, as);
        return false;
    }
    *out_w_h = wh;
    *out_acc_h = ah;
    return true;
}

/* Shared-memory budget of the per-batch-row interaction kernels (static 48 KiB launch limit). */
#define RT_PR_INTERACT_SMEM_MAX (48u * 1024u)

/* INTERACT_DOT_FWD on CUDA: out [B, D + T(T+1)/2] with the CPU's exact output contract. */
static bool rt_cuda_op_interact_fwd(RtState *st, const RtSlot *dense, const RtSlot *sparse,
                                    int64_t B, int64_t T, int64_t D,
                                    uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    if (!dense || !sparse) return rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_STALE_HANDLE", "stale INTERACT_DOT_FWD handle");
    if (!dense->is_cuda || !sparse->is_cuda || dense->dtype != DT_F32 || sparse->dtype != DT_F32)
        return rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "INTERACT_DOT_FWD requires f32 CUDA inputs");
    int64_t P = 0, od = 0, dn = 0, sn = 0, on = 0;
    if (!rt_interact_compute_dims(B, T, D, &P, &od, &dn, &sn, &on))
        return rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "INTERACT_DOT_FWD invalid or overflowing dims");
    if (dense->numel < dn || sparse->numel < sn)
        return rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_RANGE", "INTERACT_DOT_FWD input tensor too small");
    if (!rt_cuda_ensure_plan_recsys_mod(st, errcode, errbuf, errsz)) return false;
    int slot = rt_alloc_slot_ex(st, DT_F32, on, false, out_h, errbuf, errsz);
    if (slot < 0) return rt_cuda_plan_err(errcode, NULL, 0, "ERR_OOM", "");
    if (on == 0) return true;
    CUdeviceptr pd = dense->dev_ptr, ps_ = sparse->dev_ptr, po = st->slots[slot].dev_ptr;
    void *params[6] = { &pd, &ps_, &po, &B, &T, &D };
    /* One block per batch row with the M vectors staged in shared memory when they fit. */
    uint64_t smem = (uint64_t)(T + 1) * (uint64_t)(D + 1) * 4u;
    bool use_smem = smem <= RT_PR_INTERACT_SMEM_MAX && B <= (int64_t)INT32_MAX;
    if (!rt_pr_launch(st, use_smem ? st->cu.fn_pr_interact_fwd_smem : st->cu.fn_pr_interact_fwd,
                      use_smem ? (unsigned int)B : rt_cuda_grid_1d((uint64_t)on, 256u), 1u, 1u, 256u, 1u,
                      use_smem ? (unsigned int)smem : 0u, params, "INTERACT_DOT_FWD", errcode, errbuf, errsz)) {
        rt_free_slot_idx(st, slot); *out_h = 0;
        return false;
    }
    return true;
}

/* INTERACT_DOT_BWD on CUDA: packed [d_dense (B*D) | d_sparse (B*T*D)], bit-identical to the CPU. */
static bool rt_cuda_op_interact_bwd(RtState *st, const RtSlot *dout, const RtSlot *dense, const RtSlot *sparse,
                                    int64_t B, int64_t T, int64_t D,
                                    uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    if (!dout || !dense || !sparse) return rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_STALE_HANDLE", "stale INTERACT_DOT_BWD handle");
    if (!dout->is_cuda || !dense->is_cuda || !sparse->is_cuda ||
        dout->dtype != DT_F32 || dense->dtype != DT_F32 || sparse->dtype != DT_F32)
        return rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "INTERACT_DOT_BWD requires f32 CUDA inputs");
    int64_t P = 0, od = 0, dn = 0, sn = 0, don = 0, pn = 0;
    if (!rt_interact_compute_dims(B, T, D, &P, &od, &dn, &sn, &don) || __builtin_add_overflow(dn, sn, &pn))
        return rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "INTERACT_DOT_BWD invalid or overflowing dims");
    if (dout->numel < don || dense->numel < dn || sparse->numel < sn)
        return rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_RANGE", "INTERACT_DOT_BWD input tensor too small");
    if (!rt_cuda_ensure_plan_recsys_mod(st, errcode, errbuf, errsz)) return false;
    int slot = rt_alloc_slot_ex(st, DT_F32, pn, false, out_h, errbuf, errsz);
    if (slot < 0) return rt_cuda_plan_err(errcode, NULL, 0, "ERR_OOM", "");
    if (pn == 0) return true;
    CUdeviceptr pdo = dout->dev_ptr, pd = dense->dev_ptr, ps_ = sparse->dev_ptr, po = st->slots[slot].dev_ptr;
    void *params[7] = { &pdo, &pd, &ps_, &po, &B, &T, &D };
    uint64_t smem = ((uint64_t)(T + 1) * (uint64_t)(D + 1) + (uint64_t)P) * 4u;
    bool use_smem = smem <= RT_PR_INTERACT_SMEM_MAX && B <= (int64_t)INT32_MAX;
    if (!rt_pr_launch(st, use_smem ? st->cu.fn_pr_interact_bwd_smem : st->cu.fn_pr_interact_bwd,
                      use_smem ? (unsigned int)B : rt_cuda_grid_1d((uint64_t)pn, 256u), 1u, 1u, 256u, 1u,
                      use_smem ? (unsigned int)smem : 0u, params, "INTERACT_DOT_BWD", errcode, errbuf, errsz)) {
        rt_free_slot_idx(st, slot); *out_h = 0;
        return false;
    }
    return true;
}

/* GEMM_EPI bias / relu+bias without a residual on physical CUDA: one cuBLASLt matmul with the fused
 * BIAS / RELU_BIAS epilogue (strict f32 compute, cached tuned algorithm). Returns 1 when it ran,
 * 0 when the caller must use cuBLAS + the PTX epilogue (mock CUDA, other activations, residual,
 * a cold shape during capture), -1 on a launch error. */
static int rt_pr_lt_gemm_epi(RtState *st, RtGemmEpiAct act, const RtSlot *a, const RtSlot *b,
                             const RtSlot *bias, const RtSlot *res, RtSlot *out,
                             int64_t M, int64_t N, int64_t K, bool ta, bool tb,
                             char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.is_mock || !bias || res || (act != RT_EPI_NONE && act != RT_EPI_RELU) ||
        M <= 0 || N <= 0 || K <= 0 || M > INT_MAX || N > INT_MAX || K > INT_MAX ||
        out == a || out == b || out == bias || getenv("ALIEN_ML_GEMM_EPI_NO_LT"))
        return 0;
    RtLtKey key;
    memset(&key, 0, sizeof(key));
    key.m = (int)M; key.n = (int)N; key.k = (int)K; key.ta = ta ? 1 : 0; key.tb = tb ? 1 : 0;
    key.dtype = DT_F32; key.ep = act == RT_EPI_RELU ? RT_LT_RELU_BIAS : RT_LT_BIAS;
    if (!rt_lt_slot_fits(a, DT_F32, M * K) || !rt_lt_slot_fits(b, DT_F32, K * N) ||
        !rt_lt_slot_fits(out, DT_F32, M * N) || !rt_lt_slot_fits(bias, DT_F32, N))
        return 0;
    if (!st->cublaslt) {
        char eb[256];
        if (st->cu.is_capturing || !rt_cublaslt_init(st, eb, sizeof(eb))) return 0;
    }
    struct RtCublasLt *lt = st->cublaslt;
    if (lt && lt->reap_pending) rt_cublaslt_reap_retired(st);
    /* CR11-W1: zero-stall route (ALIEN_ML_SYM_GEMM / ALIEN_ML_LT_NO_STALL_CACHE) before any cold preparation. */
    key = rt_lt_packed_defaults(key);
    int sym = rt_lt_sym_route(st, key, false, (RtSlot *)a, (RtSlot *)b, out, (RtSlot *)bias, NULL,
                              errcode, errbuf, errsz);
    if (sym != 0) return sym;
    char bufs_eb[256] = {0};
    RtLtStreamBufs *bufs = rt_lt_stream_bufs(st, bufs_eb, sizeof(bufs_eb));
    if (!bufs) return 0;
    RtLtEntry *hit = NULL, *oldest = &lt->entries[0];
    for (int i = 0; i < RT_LT_CACHE_SIZE; ++i) {
        RtLtEntry *e = &lt->entries[i];
        if (e->used && rt_lt_key_equal(e->key, key)) { hit = e; break; }
        if (e->used < oldest->used) oldest = e;
    }
    if (!hit) {
        if (st->cu.is_capturing) return 0;
        char ec[64] = {0}, eb[256] = {0};
        uint64_t t0 = rt_sym_now_ns();
        lt->sym.lt_cache_misses++;
        const RtSlot *heur_only = rt_lt_should_tune_now(st, false) ? NULL : out;
        bool prepared = rt_lt_entry_prepare_ex(st, bufs, oldest, key, a, b, heur_only, (RtSlot *)bias, NULL, 0,
                                               ec, eb, sizeof(eb));
        rt_sym_gemm_note_stall(&lt->sym, t0);
        if (!prepared) {
            if (st->poisoned) {
                if (errcode) strcpy(errcode, "ERR_SESSION_POISONED");
                if (errbuf && errsz > 0) snprintf(errbuf, errsz, "%s", eb);
                return -1;
            }
            return 0;
        }
        hit = oldest;
        if (!hit->tune_done) hit->hot_calls = 1;
    } else if (!rt_lt_maybe_tune_hot(st, bufs, hit, false, a, b, NULL, (RtSlot *)bias, NULL, errcode, errbuf, errsz)) {
        return -1;
    }
    hit->used = ++lt->clock;
    cublasStatus_t status = rt_lt_bind_aux(lt, hit->op, (RtSlot *)bias, NULL);
    if (status == CUBLAS_STATUS_SUCCESS)
        status = rt_lt_matmul(st, bufs, hit, (const void *)(uintptr_t)b->dev_ptr, a, (void *)(uintptr_t)out->dev_ptr,
                              &hit->algo, hit->workspace_size);
    if (status != CUBLAS_STATUS_SUCCESS) {
        if (errcode) strcpy(errcode, "ERR_CUDA");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "GEMM_EPI cublasLtMatmul failed: status=%d", status);
        return -1;
    }
    st->cublas_calls++;
    return 1;
}

/* GEMM_EPI on CUDA: bias / relu+bias run as one fused cuBLASLt matmul; everything else is a
 * pedantic-f32 cuBLAS C = op(A) @ op(B) followed by the fused PTX epilogue (bias / residual /
 * relu, silu, gelu, gelu_tanh, sigmoid, relu_bwd mask), same contract as the CPU op. */
static bool rt_cuda_op_gemm_epi(RtState *st, const char *act_str, const RtSlot *a, const RtSlot *b,
                                const RtSlot *bias, const RtSlot *res, int64_t M, int64_t N, int64_t K,
                                bool trans_a, bool trans_b,
                                uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    RtGemmEpiAct act = RT_EPI_NONE;
    if (!rt_parse_gemm_epi_act(act_str, &act))
        return rt_cuda_plan_err(errcode, errbuf, errsz, "BAD_OP", "unknown GEMM_EPI activation");
    if (!a || !b || !a->is_cuda || !b->is_cuda || a->dtype != DT_F32 || b->dtype != DT_F32 ||
        (bias && (!bias->is_cuda || bias->dtype != DT_F32)) || (res && (!res->is_cuda || res->dtype != DT_F32)))
        return rt_cuda_plan_err(errcode, errbuf, errsz, "BAD_DTYPE", "GEMM_EPI requires f32 tensors");
    if (act == RT_EPI_RELU_BWD && (!res || bias != NULL))
        return rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "GEMM_EPI relu_bwd requires res and no bias");
    int64_t mk = 0, kn = 0, mn = 0;
    if (M < 0 || N < 0 || K < 0 || __builtin_mul_overflow(M, K, &mk) || __builtin_mul_overflow(K, N, &kn) ||
        __builtin_mul_overflow(M, N, &mn) || a->numel < mk || b->numel < kn ||
        (bias && bias->numel < N) || (res && res->numel < mn))
        return rt_cuda_plan_err(errcode, errbuf, errsz, "SHAPE_MISMATCH", "GEMM_EPI shape mismatch");
    if (!st->cublas.loaded)
        return rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_CUDA", "GEMM_EPI on CUDA requires cuBLAS");
    if (!rt_cuda_ensure_plan_recsys_mod(st, errcode, errbuf, errsz)) return false;
    int slot = rt_alloc_slot_ex(st, DT_F32, mn, false, out_h, errbuf, errsz);
    if (slot < 0) return rt_cuda_plan_err(errcode, NULL, 0, "ALLOC_FAIL", "");
    if (mn == 0) return true;
    RtSlot *out = &st->slots[slot];
    /* K == 1 (scalar scaling, rank-1 products such as SGD updates W + dW @ [-lr]): the epilogue kernel
     * forms C[i, j] = A[i] * B[j] itself, a single rounding exactly like the K = 1 GEMM. */
    bool k1 = (K == 1);
    int lt_rc = k1 ? 0 : rt_pr_lt_gemm_epi(st, act, a, b, bias, res, out, M, N, K, trans_a, trans_b, errcode, errbuf, errsz);
    if (lt_rc < 0) {
        rt_free_slot_idx(st, slot); *out_h = 0;
        return false;
    }
    if (lt_rc > 0) return true;
    if (!k1 && !rt_cublas_gemm(st, (RtSlot *)a, (RtSlot *)b, out, M, N, K, trans_a, trans_b, errbuf, errsz)) {
        rt_free_slot_idx(st, slot); *out_h = 0;
        if (errcode) strcpy(errcode, "ERR_CUDA");
        return false;
    }
    if (!k1 && act == RT_EPI_NONE && !bias && !res) return true;
    int32_t ai = (int32_t)act;
    CUdeviceptr pc = out->dev_ptr, pb = bias ? bias->dev_ptr : (CUdeviceptr)0, pr = res ? res->dev_ptr : (CUdeviceptr)0;
    CUdeviceptr pa = k1 ? a->dev_ptr : (CUdeviceptr)0, pbb = k1 ? b->dev_ptr : (CUdeviceptr)0;
    void *params[8] = { &pc, &pb, &pr, &M, &N, &ai, &pa, &pbb };
    if (!rt_pr_launch(st, st->cu.fn_pr_gemm_epi, rt_cuda_grid_1d_capped((uint64_t)mn, 256u), 1u, 1u, 256u, 1u, 0u,
                      params, "GEMM_EPI epilogue", errcode, errbuf, errsz)) {
        rt_free_slot_idx(st, slot); *out_h = 0;
        return false;
    }
    return true;
}

/* CR10-W1 begin: POP_LT_GEMM ("LT_GEMM ep A B bias|none M N K ta tb [odt]" inside PLAN_BEGIN ... PLAN_END). */

/* Activation of a POP_LT_GEMM epilogue on the reference route; cuBLASLt's GELU epilogue is the tanh form. */
static RtGemmEpiAct rt_pr_lt_epi_act(RtLtEpilogue ep) {
    switch (ep) {
        case RT_LT_RELU: case RT_LT_RELU_BIAS: return RT_EPI_RELU;
        case RT_LT_GELU: case RT_LT_GELU_BIAS: return RT_EPI_GELU_TANH;
        case RT_LT_SILU: case RT_LT_SILU_BIAS: return RT_EPI_SILU;
        default: return RT_EPI_NONE;
    }
}

/* Device temporaries of one POP_LT_GEMM run: views into the op's plan-owned scratch (sized only outside
 * capture, so a captured graph keeps stable addresses and PLAN_FREE releases it) or, inside a caller's
 * CGRAPH capture that must not embed plan memory, pooled slots that CGRAPH_END pins to that graph.
 * Nothing is returned to the pool while the plan's own capture records, so no replayed buffer aliases. */
typedef struct {
    RtState *st;
    RtCudaScratch *sc;
    bool pooled;
    size_t off;
    int n;
    uint64_t hs[4];
    RtSlot views[4];
} RtPrLtTmp;

/* Bytes one temporary of n dt elements takes in the scratch (256-byte aligned for cuBLASLt). */
static size_t rt_pr_lt_tmp_bytes(RtDtype dt, int64_t n) {
    return ((size_t)n * rt_dtype_size(dt) + 255u) & ~(size_t)255u;
}

/* Starts a temporary set needing at most need scratch bytes. */
static bool rt_pr_lt_tmp_begin(RtPrLtTmp *t, RtState *st, RtCudaScratch *sc, size_t need,
                               char *errcode, char *errbuf, size_t errsz) {
    memset(t, 0, sizeof(*t));
    t->st = st;
    t->sc = sc;
    t->pooled = !sc || (st->cu.is_capturing && !st->plan_own_capture);
    if (t->pooled || need == 0) return true;
    bool fresh = false;
    return rt_cuda_scratch_ensure(st, sc, need, &fresh, errcode, errbuf, errsz);
}

/* Returns the next temporary (a scratch view or a pooled slot), or NULL with the error set. */
static RtSlot *rt_pr_tmp_get_ctx(RtPrLtTmp *t, RtDtype dt, int64_t n, const char *what,
                                 char *errcode, char *errbuf, size_t errsz) {
    if (t->n >= 4) {
        if (errcode) strcpy(errcode, "ERR_INVALID_ARG");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "%s temporary overflow", what);
        return NULL;
    }
    if (t->pooled) {
        int s = rt_alloc_slot(t->st, dt, n, &t->hs[t->n], errbuf, errsz);
        if (s < 0) {
            rt_cuda_plan_err(errcode, NULL, 0, t->st->poisoned ? "ERR_SESSION_POISONED" : "ERR_OOM", "");
            return NULL;
        }
        t->n++;
        return &t->st->slots[s];
    }
    size_t bytes = rt_pr_lt_tmp_bytes(dt, n);
    if (!t->sc->ptr || bytes > t->sc->bytes || t->off > t->sc->bytes - bytes) {
        if (t->st->cu.is_capturing) rt_cgraph_mark_failed(t->st);
        if (errcode) strcpy(errcode, "ERR_CAPTURE");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "%s scratch is cold; run the plan eagerly first", what);
        return NULL;
    }
    RtSlot *v = &t->views[t->n++];
    memset(v, 0, sizeof(*v));
    v->in_use = true;
    v->dtype = dt;
    v->numel = n;
    v->nbytes = (size_t)n * rt_dtype_size(dt);
    v->alloc_bytes = bytes;
    v->is_cuda = true;
    v->dev_ptr = t->sc->ptr + t->off;
    t->off += bytes;
    return v;
}

static RtSlot *rt_pr_lt_tmp_get(RtPrLtTmp *t, RtDtype dt, int64_t n, char *errcode, char *errbuf, size_t errsz) {
    return rt_pr_tmp_get_ctx(t, dt, n, "LT_GEMM", errcode, errbuf, errsz);
}

/* Releases the pooled temporaries (scratch views need nothing). */
static void rt_pr_lt_tmp_end(RtPrLtTmp *t) {
    for (int i = 0; i < t->n; ++i)
        if (t->hs[i]) rt_free_slot_idx(t->st, rt_handle_slot(t->hs[i]));
}

/* Casts the first dst->numel elements of src into the existing buffer dst (f32 / bf16 / f16): the CR9 cast
 * kernels, or the legacy half-module kernels when they are off (ALIEN_ML_CUDA_CAST=0) or missing, like CAST. */
static bool rt_pr_cast_into_ctx(RtState *st, const RtSlot *src, RtSlot *dst, const char *what,
                                char *errcode, char *errbuf, size_t errsz) {
    if (src->numel < dst->numel) {
        if (errcode) strcpy(errcode, "SHAPE_MISMATCH");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "%s: cast source too small", what);
        return false;
    }
    int rc = rt_cuda_cast_launch(st, src->dtype, dst->dtype, src->dev_ptr, dst->dev_ptr, (uint64_t)dst->numel,
                                 errcode, errbuf, errsz);
    if (rc == 0) {
        /* The legacy kernels use unconditional vector accesses; slots and scratch views are 256-byte aligned. */
        if (((src->dev_ptr | dst->dev_ptr) & (CUdeviceptr)15) != 0) {
            if (st->cu.is_capturing) rt_cgraph_mark_failed(st);
            if (errcode) strcpy(errcode, "ERR_UNSUPPORTED");
            if (errbuf && errsz > 0) snprintf(errbuf, errsz, "%s: unaligned legacy cast", what);
            return false;
        }
        rc = rt_cuda_half_legacy_launch(st, src->dtype, dst->dtype, src->dev_ptr, dst->dev_ptr, (uint64_t)dst->numel,
                                        errcode, errbuf, errsz) ? 1 : -1;
    }
    if (rc < 0) rt_cgraph_mark_failed(st);
    return rc > 0;
}

static bool rt_pr_lt_cast_into(RtState *st, const RtSlot *src, RtSlot *dst, char *errcode, char *errbuf, size_t errsz) {
    return rt_pr_cast_into_ctx(st, src, dst, "LT_GEMM", errcode, errbuf, errsz);
}

/* Validates POP_LT_GEMM / LT_GEMM_ACC operands against slot metadata before anything is allocated or launched. */
static bool rt_pr_lt_gemm_check(RtState *st, RtLtEpilogue ep, RtDtype odt, const RtSlot *a, const RtSlot *b,
                                const RtSlot *bias, const RtSlot *c_in, const RtSlot *aux,
                                int64_t M, int64_t N, int64_t K, char *errcode, char *errbuf, size_t errsz) {
    int64_t mk = 0, kn = 0, mn = 0;
    bool dt_ok = a && (a->dtype == DT_F32 || a->dtype == DT_BF16 || a->dtype == DT_F16) &&
                 (odt == DT_F32 || odt == DT_BF16 || odt == DT_F16);
    if (!dt_ok || !b || !a->is_cuda || !b->is_cuda || b->dtype != a->dtype ||
        (bias && (!bias->is_cuda || (bias->dtype != DT_F32 && bias->dtype != DT_BF16 && bias->dtype != DT_F16))) ||
        (c_in && (!c_in->is_cuda || (c_in->dtype != DT_F32 && c_in->dtype != DT_BF16 && c_in->dtype != DT_F16))))
        return rt_cuda_plan_err(errcode, errbuf, errsz, "BAD_DTYPE", "LT_GEMM needs matching f32 / bf16 / f16 CUDA A and B");
    bool is_bgrad = ep == RT_LT_BGRADB || ep == RT_LT_DRELU_BGRAD;
    bool need_aux = ep == RT_LT_DRELU_BGRAD;
    if (rt_lt_ep_takes_bias(ep) != (bias != NULL) || (c_in && !rt_lt_ep_forward(ep)) ||
        (need_aux != (aux != NULL)) || (is_bgrad && (bias == a || bias == b || bias == aux || bias->is_kv_pool)))
        return rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "LT_GEMM operand mismatch or alias");
    if (M <= 0 || N <= 0 || K <= 0 || M > INT_MAX || N > INT_MAX || K > INT_MAX ||
        __builtin_mul_overflow(M, K, &mk) || __builtin_mul_overflow(K, N, &kn) || __builtin_mul_overflow(M, N, &mn) ||
        a->numel < mk || b->numel < kn || (bias && bias->numel < N) || (c_in && c_in->numel < mn))
        return rt_cuda_plan_err(errcode, errbuf, errsz, "SHAPE_MISMATCH", "LT_GEMM shape mismatch");
    if (need_aux) {
        int64_t aux_ld = (N + 127) & ~INT64_C(127);
        int64_t aux_len = 0;
        if (!aux->is_cuda || aux->dtype != DT_U8 || __builtin_mul_overflow(M, aux_ld / 8, &aux_len) ||
            aux->numel < aux_len)
            return rt_cuda_plan_err(errcode, errbuf, errsz, "SHAPE_MISMATCH", "LT_GEMM drelu_bgrad aux mask mismatch");
    }
    if (!st->cublas.loaded)
        return rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_CUDA", "LT_GEMM on CUDA requires cuBLAS");
    return true;
}

/* One POP_LT_GEMM / LT_GEMM_ACC evaluation request (operands, shape and the result slot already allocated in odt). */
typedef struct {
    RtLtEpilogue ep;
    int tf32;
    RtSlot *a, *b, *bias, *c_in, *aux, *out;
    int64_t M, N, K;
    bool ta, tb;
    RtCudaScratch *sc;
} RtPrLtReq;

/* cuBLASLt / fused mma route. Returns 1 when it ran, 0 when nothing was enqueued and another route may
 * run (mock CUDA, no cuBLASLt, a shape or alignment Lt refuses), -1 on an error. */
static int rt_pr_lt_gemm_lt(RtState *st, const RtPrLtReq *q, char *errcode, char *errbuf, size_t errsz) {
    const char *no_lt = getenv("ALIEN_ML_PLAN_LT_GEMM_NO_LT"); /* unset, "" or "0" keep cuBLASLt on */
    if (st->cu.is_mock || (no_lt && no_lt[0] && strcmp(no_lt, "0") != 0)) return 0;
    RtDtype dt = q->a->dtype;
    /* Route any mixed-dtype C_in (c_in->dtype != a->dtype) to the classic f32 epilogue so C_in
     * widens to f32 without intermediate narrowing (matching CPU, e.g. f16 A/B + bf16 C_in = 70000). */
    if (q->c_in && q->c_in->dtype != dt) return 0;
    bool is_bgrad = q->ep == RT_LT_BGRADB || q->ep == RT_LT_DRELU_BGRAD;
    /* M1: during CUDA Graph dry warmup, redirect in-place dbias to temp scratch so caller's h: handle is untouched. */
    bool dry_bgrad = is_bgrad && st->plan_warmup_dry;
    bool cast_bias = q->bias && (q->bias->dtype != dt || dry_bgrad);
    bool cast_out = q->out->dtype != dt;
    size_t need = (cast_bias ? rt_pr_lt_tmp_bytes(dt, q->N) : 0) +
                  (cast_out ? rt_pr_lt_tmp_bytes(dt, q->M * q->N) : 0);
    RtPrLtTmp t;
    if (!rt_pr_lt_tmp_begin(&t, st, q->sc, need, errcode, errbuf, errsz)) return -1;
    RtSlot *lb = cast_bias ? rt_pr_lt_tmp_get(&t, dt, q->N, errcode, errbuf, errsz) : q->bias;
    RtSlot *lc = q->c_in;
    RtSlot *d = cast_out ? rt_pr_lt_tmp_get(&t, dt, q->M * q->N, errcode, errbuf, errsz) : q->out;
    if ((cast_bias && !lb) || !d ||
        (cast_bias && !is_bgrad && !rt_pr_lt_cast_into(st, q->bias, lb, errcode, errbuf, errsz))) {
        rt_pr_lt_tmp_end(&t);
        return -1;
    }
    RtLtKey key = {.m = (int)q->M, .n = (int)q->N, .k = (int)q->K, .ta = q->ta ? 1 : 0, .tb = q->tb ? 1 : 0,
                   .ep = q->ep, .tf32 = dt == DT_F32 ? ((q->tf32 || st->tf32) ? 1 : 0) : 0};
    bool launched = false;
    char ec[64] = {0}, eb[256] = {0};
    int rc = lc
        ? rt_cublaslt_gemm_acc(st, key, false, q->a, q->b, lc, d, lb, lb != NULL, &launched, ec, eb, sizeof(eb))
        : rt_cublaslt_exec(st, key, false, q->a, q->b, d, lb, q->aux, lb != NULL, q->aux != NULL,
                           &launched, ec, eb, sizeof(eb));
    if (rc > 0) {
        bool ok = (!cast_out || rt_pr_lt_cast_into(st, d, q->out, errcode, errbuf, errsz)) &&
                  (!(cast_bias && is_bgrad && !dry_bgrad) || rt_pr_lt_cast_into(st, lb, q->bias, errcode, errbuf, errsz));
        rt_pr_lt_tmp_end(&t);
        return ok ? 1 : -1;
    }
    rt_pr_lt_tmp_end(&t);
    if (launched || st->poisoned || st->cu.is_capturing) {
        if (errcode) strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED" : (ec[0] ? ec : "ERR_CUDA"));
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "LT_GEMM: %s", eb);
        return -1;
    }
    return 0;
}

/* Reference route: cuBLAS GEMM in the operand dtype, widened to f32 by the CR9 cast kernels when 16-bit,
 * the f32 bias + residual + activation epilogue kernel in place, then narrowed to the result dtype. */
static bool rt_pr_lt_gemm_classic(RtState *st, const RtPrLtReq *q, char *errcode, char *errbuf, size_t errsz) {
    if (q->ep == RT_LT_BGRADB || q->ep == RT_LT_DRELU_BGRAD)
        return rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_UNSUPPORTED", "LT_GEMM bgradb/drelu_bgrad requires cuBLASLt");
    RtDtype dt = q->a->dtype, odt = q->out->dtype;
    int64_t mn = q->M * q->N;
    RtGemmEpiAct act = rt_pr_lt_epi_act(q->ep);
    bool epi = q->bias || q->c_in || act != RT_EPI_NONE;
    if (epi && !st->cu.fn_pr_gemm_epi)
        return rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_CAPTURE", "LT_GEMM epilogue module is not loaded");
    bool g_tmp = dt != odt;                                  /* G cannot be the result buffer */
    bool w_tmp = epi && dt != DT_F32 && odt != DT_F32;      /* f32 work buffer distinct from G and the result */
    bool b_tmp = q->bias && q->bias->dtype != DT_F32;
    bool c_tmp = q->c_in && q->c_in->dtype != DT_F32;
    size_t need = (g_tmp ? rt_pr_lt_tmp_bytes(dt, mn) : 0) + (w_tmp ? rt_pr_lt_tmp_bytes(DT_F32, mn) : 0) +
                  (b_tmp ? rt_pr_lt_tmp_bytes(DT_F32, q->N) : 0) + (c_tmp ? rt_pr_lt_tmp_bytes(DT_F32, mn) : 0);
    RtPrLtTmp t;
    if (!rt_pr_lt_tmp_begin(&t, st, q->sc, need, errcode, errbuf, errsz)) return false;
    RtSlot *g = g_tmp ? rt_pr_lt_tmp_get(&t, dt, mn, errcode, errbuf, errsz) : q->out;
    RtSlot *w = !epi ? NULL : dt == DT_F32 ? g : odt == DT_F32 ? q->out : rt_pr_lt_tmp_get(&t, DT_F32, mn, errcode, errbuf, errsz);
    RtSlot *bf = b_tmp ? rt_pr_lt_tmp_get(&t, DT_F32, q->N, errcode, errbuf, errsz) : q->bias;
    RtSlot *cf = c_tmp ? rt_pr_lt_tmp_get(&t, DT_F32, mn, errcode, errbuf, errsz) : q->c_in;
    bool ok = g && (!epi || w) && (!b_tmp || bf) && (!c_tmp || cf);
    if (ok && !rt_cublas_gemm(st, q->a, q->b, g, q->M, q->N, q->K, q->ta, q->tb, errbuf, errsz)) {
        if (errcode) strcpy(errcode, "ERR_CUDA");
        ok = false;
    }
    if (ok && epi && w != g) ok = rt_pr_lt_cast_into(st, g, w, errcode, errbuf, errsz);
    if (ok && b_tmp) ok = rt_pr_lt_cast_into(st, q->bias, bf, errcode, errbuf, errsz);
    if (ok && c_tmp) ok = rt_pr_lt_cast_into(st, q->c_in, cf, errcode, errbuf, errsz);
    if (ok && epi) {
        CUdeviceptr pc = w->dev_ptr, pb = bf ? bf->dev_ptr : (CUdeviceptr)0;
        CUdeviceptr pr = cf ? cf->dev_ptr : (CUdeviceptr)0, pa = 0, pbb = 0;
        int64_t M = q->M, N = q->N;
        int32_t ai = (int32_t)act;
        void *params[8] = { &pc, &pb, &pr, &M, &N, &ai, &pa, &pbb };
        ok = rt_pr_launch(st, st->cu.fn_pr_gemm_epi, rt_cuda_grid_1d_capped((uint64_t)mn, 256u), 1u, 1u, 256u, 1u,
                          0u, params, "LT_GEMM epilogue", errcode, errbuf, errsz);
    }
    RtSlot *res = epi ? w : g;
    if (ok && res != q->out) ok = rt_pr_lt_cast_into(st, res, q->out, errcode, errbuf, errsz);
    rt_pr_lt_tmp_end(&t);
    return ok;
}

/* POP_LT_GEMM / LT_GEMM_ACC on CUDA: out = cast_odt(act(op(A) @ op(B) (+ C_in) (+ bias))), or bgradb / drelu_bgrad. */
static bool rt_cuda_op_lt_gemm(RtState *st, RtLtEpilogue ep, int tf32, RtDtype odt, RtSlot *a, RtSlot *b,
                               RtSlot *bias, RtSlot *c_in, RtSlot *aux, bool has_odt, int64_t M, int64_t N,
                               int64_t K, bool ta, bool tb, int *route, RtCudaScratch *sc, uint64_t *out_h,
                               char *errcode, char *errbuf, size_t errsz) {
    if (!has_odt) odt = a ? a->dtype : DT_F32;
    if (!rt_pr_lt_gemm_check(st, ep, odt, a, b, bias, c_in, aux, M, N, K, errcode, errbuf, errsz)) return false;
    if (!st->cu.is_capturing && !rt_cuda_ensure_plan_recsys_mod(st, errcode, errbuf, errsz)) return false;
    int slot = rt_alloc_slot(st, odt, M * N, out_h, errbuf, errsz);
    if (slot < 0) return rt_cuda_plan_err(errcode, NULL, 0, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_OOM", "");
    RtPrLtReq q = {.ep = ep, .tf32 = tf32, .a = a, .b = b, .bias = bias, .c_in = c_in, .aux = aux,
                   .out = &st->slots[slot], .M = M, .N = N, .K = K, .ta = ta, .tb = tb, .sc = sc};
    int rc = *route == 2 ? 0 : rt_pr_lt_gemm_lt(st, &q, errcode, errbuf, errsz);
    if (rc == 0 && st->cu.is_capturing && *route == 1) {
        rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_CAPTURE", "LT_GEMM cuBLASLt route changed inside capture");
        rc = -1;
    }
    if (rc == 0) {
        rc = rt_pr_lt_gemm_classic(st, &q, errcode, errbuf, errsz) ? 2 : -1;
    }
    if (rc < 0) {
        rt_free_slot_idx(st, slot);
        *out_h = 0;
        return false;
    }
    if (!st->cu.is_capturing) *route = rc;
    return true;
}
/* CR10-W1 end */

/* Overflow-checked 256-byte-aligned scratch size for n elements of dt. */
static bool rt_bmm_ex_tmp_bytes(RtDtype dt, int64_t n, size_t *out) {
    if (n < 0) return false;
    size_t es = rt_dtype_size(dt);
    size_t raw = 0, padded = 0;
    if (es == 0 || __builtin_mul_overflow((size_t)n, es, &raw) || raw > RT_MAX_SLOT_BYTES ||
        __builtin_add_overflow(raw, (size_t)255u, &padded)) {
        return false;
    }
    *out = padded & ~(size_t)255u;
    return true;
}

/* Generic CUDA BMM_EX (RPC and compiled plan POP_BMM_EX) using cublasGemmStridedBatchedEx:
 *   row-major C[B,M,N] = alpha * op(A) @ op(B), with A, B in {bf16, f16} and C in {f32, bf16, f16}.
 * Native hardware-supported tuples run directly in one Tensor Core cublasGemmStridedBatchedEx call:
 *   (bf16, bf16) -> bf16 | f32,  (f16, f16) -> f16 | f32.
 * Hardware-unsupported combinations never silently miscompute:
 *   - Cross-16-bit output ((bf16, bf16) -> f16 or (f16, f16) -> bf16) computes Tensor Core BMM into an
 *     FP32 temporary buffer and casts once to the output dtype (no double rounding).
 *   - Mixed A/B inputs ((bf16, f16) or (f16, bf16)) losslessly widen both A and B to FP32, run
 *     pedantic FP32 cublasGemmStridedBatchedEx, and cast once if the output is 16-bit. */
static bool rt_cuda_op_bmm_ex(RtState *st, RtSlot *a, RtSlot *b,
                              int64_t B, int64_t M, int64_t N, int64_t K,
                              bool ta, bool tb, RtDtype out_dt, float alpha,
                              RtCudaScratch *sc, uint64_t *out_h,
                              char *errcode, char *errbuf, size_t errsz) {
    if (!st || !st->is_cuda || !st->cu.loaded || !st->cublas.loaded ||
        !st->cublas.cublasGemmStridedBatchedEx) {
        return rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_NO_CUDA",
                                "cublasGemmStridedBatchedEx not initialized for CUDA BMM_EX");
    }
    if (!a || !b || !a->is_cuda || !b->is_cuda) {
        return rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_INVALID_ARG",
                                "CUDA BMM_EX requires CUDA input slots");
    }
    if ((a->dtype != DT_BF16 && a->dtype != DT_F16) ||
        (b->dtype != DT_BF16 && b->dtype != DT_F16)) {
        return rt_cuda_plan_err(errcode, errbuf, errsz, "BAD_DTYPE",
                                "BMM_EX requires bf16 or f16 input tensors");
    }
    if (out_dt != DT_F32 && out_dt != DT_BF16 && out_dt != DT_F16) {
        return rt_cuda_plan_err(errcode, errbuf, errsz, "BAD_DTYPE",
                                "BMM_EX output dtype must be f32, bf16, or f16");
    }
    if (!isfinite(alpha)) {
        return rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_INVALID_ARG",
                                "BMM_EX alpha must be finite");
    }
    int64_t mk = 0, bmk = 0, kn = 0, bkn = 0, mn = 0, bmn = 0;
    size_t out_bytes = 0;
    if (B < 0 || M < 0 || N < 0 || K < 0 ||
        B > INT_MAX || M > INT_MAX || N > INT_MAX || K > INT_MAX ||
        __builtin_mul_overflow(M, K, &mk) || __builtin_mul_overflow(B, mk, &bmk) ||
        __builtin_mul_overflow(K, N, &kn) || __builtin_mul_overflow(B, kn, &bkn) ||
        __builtin_mul_overflow(M, N, &mn) || __builtin_mul_overflow(B, mn, &bmn) ||
        a->numel < bmk || b->numel < bkn ||
        __builtin_mul_overflow((size_t)bmn, rt_dtype_size(out_dt), &out_bytes) ||
        out_bytes > RT_MAX_SLOT_BYTES) {
        return rt_cuda_plan_err(errcode, errbuf, errsz, "SHAPE_MISMATCH",
                                "CUDA BMM_EX shape mismatch");
    }

    bool need_f32_ab = (a->dtype != b->dtype);
    bool need_f32_out = (out_dt != DT_F32) && (need_f32_ab || out_dt != a->dtype);
    bool zero_out = (K == 0 || alpha == 0.0f);
    size_t need = 0;
    if (bmn > 0 && !zero_out && (need_f32_ab || need_f32_out)) {
        size_t need_a = 0, need_b = 0, need_c = 0, tmp_sum = 0;
        if ((need_f32_ab && (!rt_bmm_ex_tmp_bytes(DT_F32, bmk, &need_a) ||
                             !rt_bmm_ex_tmp_bytes(DT_F32, bkn, &need_b))) ||
            (need_f32_out && !rt_bmm_ex_tmp_bytes(DT_F32, bmn, &need_c)) ||
            __builtin_add_overflow(need_a, need_b, &tmp_sum) ||
            __builtin_add_overflow(tmp_sum, need_c, &need)) {
            return rt_cuda_plan_err(errcode, errbuf, errsz, "SHAPE_MISMATCH",
                                    "CUDA BMM_EX conversion scratch size overflow");
        }
        if (!st->cu.is_capturing) (void)rt_cuda_cast_ensure(st);
    }

    /* Allocate the output tensor first so DLPack direct-output plans can bind it. */
    int out_slot = rt_alloc_slot_ex(st, out_dt, bmn, false, out_h, errbuf, errsz);
    if (out_slot < 0) {
        if (st->cu.is_capturing) rt_cgraph_mark_failed(st);
        return rt_cuda_plan_err(errcode, NULL, 0,
                                st->poisoned ? "ERR_SESSION_POISONED" : "ERR_OOM", "");
    }
    RtSlot *out = &st->slots[out_slot];
    if (bmn == 0) return true;
    if (rt_cublas_slots_overlap(out, a) || rt_cublas_slots_overlap(out, b)) {
        if (st->cu.is_capturing) rt_cgraph_mark_failed(st);
        rt_free_slot_idx(st, out_slot);
        *out_h = 0;
        return rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_INVALID_ARG",
                                "CUDA BMM_EX output aliases input");
    }
    /* BLAS rule: empty K or alpha == 0 yields exact zero without reading A/B (no 0 * NaN). */
    if (zero_out) {
        if (!rt_cublas_zero_slot(st, out, out->nbytes, errbuf, errsz)) {
            rt_free_slot_idx(st, out_slot);
            *out_h = 0;
            return rt_cuda_plan_err(errcode, NULL, 0,
                                    st->poisoned ? "ERR_SESSION_POISONED" : "ERR_CUDA", "");
        }
        return true;
    }

    if (!need_f32_ab && !need_f32_out) {
        if (!rt_cublas_bmm_ex_raw(st, a, b, out, B, M, N, K, ta, tb, alpha, errbuf, errsz)) {
            rt_free_slot_idx(st, out_slot);
            *out_h = 0;
            return rt_cuda_plan_err(errcode, NULL, 0,
                                    st->poisoned ? "ERR_SESSION_POISONED" : "ERR_CUDA", "");
        }
        return true;
    }

    if (errcode) errcode[0] = '\0';
    RtPrLtTmp t;
    if (!rt_pr_lt_tmp_begin(&t, st, sc, need, errcode, errbuf, errsz)) {
        rt_free_slot_idx(st, out_slot);
        *out_h = 0;
        if (errcode && !errcode[0]) strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_OOM");
        return false;
    }
    RtSlot *ga = need_f32_ab ? rt_pr_tmp_get_ctx(&t, DT_F32, bmk, "BMM_EX", errcode, errbuf, errsz) : a;
    RtSlot *gb = (ga && need_f32_ab) ? rt_pr_tmp_get_ctx(&t, DT_F32, bkn, "BMM_EX", errcode, errbuf, errsz) : b;
    RtSlot *gc = (ga && gb && need_f32_out) ? rt_pr_tmp_get_ctx(&t, DT_F32, bmn, "BMM_EX", errcode, errbuf, errsz) : out;
    bool ok = ga != NULL && gb != NULL && gc != NULL;
    if (ok && need_f32_ab) ok = rt_pr_cast_into_ctx(st, a, ga, "BMM_EX", errcode, errbuf, errsz);
    if (ok && need_f32_ab) ok = rt_pr_cast_into_ctx(st, b, gb, "BMM_EX", errcode, errbuf, errsz);
    if (ok && !rt_cublas_bmm_ex_raw(st, ga, gb, gc, B, M, N, K, ta, tb, alpha, errbuf, errsz)) {
        if (errcode) strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_CUDA");
        ok = false;
    }
    if (ok && need_f32_out) ok = rt_pr_cast_into_ctx(st, gc, out, "BMM_EX", errcode, errbuf, errsz);
    rt_pr_lt_tmp_end(&t);
    if (!ok) {
        rt_free_slot_idx(st, out_slot);
        *out_h = 0;
        if (errcode && (!errcode[0] || st->poisoned)) {
            strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_CUDA");
        }
        return false;
    }
    return true;
}

/* Device-side PADDED_TO_JAGGED (f32 / f64 / i32 / i64): binary-search batch ids, no DtoH. */
static bool rt_cuda_op_p2j_bsearch(RtState *st, const RtSlot *dense, const RtSlot *offsets,
                                   int64_t B, int64_t max_len, int64_t D, int64_t L,
                                   uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    int64_t bm = 0, bmd = 0, ld = 0, lbytes = 0;
    /* An output beyond the slot byte limit (L = 2^62) is refused before any allocation. */
    if (!dense || !offsets || !dense->is_cuda || !offsets->is_cuda ||
        (dense->dtype != DT_F32 && dense->dtype != DT_F64 && dense->dtype != DT_I32 && dense->dtype != DT_I64) ||
        !rt_pr_idx_dt(offsets->dtype) ||
        B < 0 || max_len < 0 || D <= 0 || L < 0 || B >= offsets->numel ||
        __builtin_mul_overflow(B, max_len, &bm) || __builtin_mul_overflow(bm, D, &bmd) ||
        __builtin_mul_overflow(L, D, &ld) || dense->numel < bmd ||
        __builtin_mul_overflow(ld, (int64_t)rt_dtype_size(dense->dtype), &lbytes) ||
        (uint64_t)lbytes > RT_MAX_SLOT_BYTES)
        return rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "invalid CUDA padded_to_jagged args");
    if (!rt_cuda_ensure_plan_recsys_mod(st, errcode, errbuf, errsz)) return false;
    int slot = rt_alloc_slot_ex(st, dense->dtype, ld, false, out_h, errbuf, errsz);
    if (slot < 0) return rt_cuda_plan_err(errcode, NULL, 0, "ERR_OOM", "");
    if (ld == 0) return true;
    int32_t o64 = offsets->dtype == DT_I64, e8 = rt_dtype_size(dense->dtype) == 8;
    CUdeviceptr pd = dense->dev_ptr, po = offsets->dev_ptr, pout = st->slots[slot].dev_ptr;
    void *params[9] = { &pd, &po, &pout, &D, &L, &B, &max_len, &o64, &e8 };
    if (!rt_pr_launch(st, st->cu.fn_pr_p2j, rt_cuda_grid_1d((uint64_t)L, 8u), 1u, 1u, 256u, 1u, 0u,
                      params, "padded_to_jagged", errcode, errbuf, errsz)) {
        rt_free_slot_idx(st, slot); *out_h = 0;
        return false;
    }
    return true;
}

/* Launch geometry of the HSTU kernels: G lanes of 16 columns per row (power of 2), QB rows per
 * block (32, or 16 at G = 16) so a block never exceeds 256 threads. */
typedef struct {
    int32_t lgG;
    unsigned int G, QB, KS, threads, smem_tiles, smem_red, gx;
    int32_t bmode, biasH, dBb, dHb;
    int64_t bias_numel, n_qkv;
} RtPrHstuGeo;

/* Host-only HSTU_ATTN validation for CUDA (rt_hstu_validate minus the host offsets scan). */
static bool rt_pr_hstu_check(const RtSlot *dO, const RtSlot *Q, const RtSlot *K, const RtSlot *V,
                             const RtSlot *offs, const RtSlot *bias, int64_t B, int64_t total_L,
                             int64_t H, int64_t D, int64_t max_S, int64_t bias_H, double scale,
                             int64_t norm_mode, int64_t causal, RtPrHstuGeo *g,
                             char *errcode, char *errbuf, size_t errsz) {
    memset(g, 0, sizeof(*g));
    if (!Q || !K || !V || !offs)
        return rt_cuda_plan_err(errcode, errbuf, errsz, "BAD_ARG", "null HSTU_ATTN input slot");
    if (!Q->is_cuda || !K->is_cuda || !V->is_cuda || !offs->is_cuda || (dO && !dO->is_cuda) || (bias && !bias->is_cuda))
        return rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "CUDA HSTU_ATTN requires CUDA slots");
    if ((Q->dtype != DT_F32 && Q->dtype != DT_BF16) || K->dtype != Q->dtype || V->dtype != Q->dtype ||
        (dO && dO->dtype != Q->dtype))
        return rt_cuda_plan_err(errcode, errbuf, errsz, "BAD_DTYPE", "HSTU_ATTN Q/K/V/dO must have matching f32 or bf16 dtype");
    if (!rt_pr_idx_dt(offs->dtype))
        return rt_cuda_plan_err(errcode, errbuf, errsz, "BAD_DTYPE", "HSTU_ATTN seq_offsets must be i64 or i32");
    if (bias && bias->dtype != DT_F32)
        return rt_cuda_plan_err(errcode, errbuf, errsz, "BAD_DTYPE", "HSTU_ATTN rel_bias must be f32");
    if (B < 0 || total_L < 0 || H <= 0 || D <= 0 || max_S < 0 || norm_mode < 0 || norm_mode > 2 ||
        (causal != 0 && causal != 1) || !isfinite(scale) || fabs(scale) > (double)FLT_MAX)
        return rt_cuda_plan_err(errcode, errbuf, errsz, "BAD_ARG", "invalid HSTU_ATTN dimensions or flags");
    if (norm_mode == 0 && max_S <= 0)
        return rt_cuda_plan_err(errcode, errbuf, errsz, "BAD_ARG", "HSTU_ATTN norm_mode=0 requires max_S >= 1");
    if (D > 256 || H > 65535 || B > 65535 || max_S > INT32_MAX / 2)
        return rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_UNSUPPORTED", "CUDA HSTU_ATTN requires D <= 256, H <= 65535, B <= 65535");
    int64_t hd = 0, n = 0;
    if (__builtin_mul_overflow(H, D, &hd) || __builtin_mul_overflow(total_L, hd, &n) || hd > INT32_MAX)
        return rt_cuda_plan_err(errcode, errbuf, errsz, "BAD_ARG", "HSTU_ATTN shape overflow");
    if (Q->numel != n || K->numel != n || V->numel != n || (dO && dO->numel != n))
        return rt_cuda_plan_err(errcode, errbuf, errsz, "BAD_SHAPE", "HSTU_ATTN Q/K/V/dO numel mismatch");
    if (offs->numel < 1 || offs->numel - 1 != B)
        return rt_cuda_plan_err(errcode, errbuf, errsz, "BAD_SHAPE", "HSTU_ATTN seq_offsets length must be B+1");
    g->n_qkv = n;
    if (bias && bias_H < 0) {
        int64_t Bb = 0, Hb = 0, ss = 0, bh = 0, bn = 0;
        if (!hstu_dense_bias_decode(bias_H, B, H, &Bb, &Hb) || max_S <= 0 || B <= 0)
            return rt_cuda_plan_err(errcode, errbuf, errsz, "BAD_ARG",
                                    "HSTU_ATTN dense bias requires bias code in [-4, -1], B >= 1 and max_S >= 1");
        if (Q->dtype != DT_F32)
            return rt_cuda_plan_err(errcode, errbuf, errsz, "BAD_DTYPE", "HSTU_ATTN dense bias requires f32 Q/K/V");
        if (__builtin_mul_overflow(max_S, max_S, &ss) || __builtin_mul_overflow(Bb, Hb, &bh) ||
            __builtin_mul_overflow(bh, ss, &bn) || bias->numel != bn)
            return rt_cuda_plan_err(errcode, errbuf, errsz, "BAD_SHAPE", "HSTU_ATTN dense bias numel must be Bb * Hb * max_S * max_S");
        g->bmode = 2; g->dBb = Bb == B ? 1 : 0; g->dHb = Hb == H ? 1 : 0;
        g->bias_numel = bn;
    } else if (bias) {
        int64_t blen = 0, bn = 0;
        if ((bias_H != 1 && bias_H != H) || max_S <= 0)
            return rt_cuda_plan_err(errcode, errbuf, errsz, "BAD_ARG", "HSTU_ATTN rel_bias requires bias_H in {1, H} and max_S >= 1");
        if (__builtin_mul_overflow(max_S, (int64_t)2, &blen) || __builtin_mul_overflow(bias_H, blen - 1, &bn) ||
            bias->numel != bn)
            return rt_cuda_plan_err(errcode, errbuf, errsz, "BAD_SHAPE", "HSTU_ATTN rel_bias numel mismatch");
        g->bmode = 1; g->biasH = (int32_t)bias_H; g->bias_numel = bn;
    } else if (bias_H != 0) {
        return rt_cuda_plan_err(errcode, errbuf, errsz, "BAD_ARG", "HSTU_ATTN bias_H must be 0 when rel_bias is none");
    }
    unsigned int need = (unsigned int)((D + 15) / 16), G = 1;
    int32_t lg = 0;
    while (G < need) { G <<= 1; lg++; }
    /* KS key (or query) splits per block keep every block at 256 threads: more warps in flight per tile. */
    g->G = G; g->lgG = lg; g->QB = G == 16 ? 16u : 32u; g->KS = 256u / (g->QB * G);
    if (g->KS < 1u) g->KS = 1u;
    g->threads = g->QB * G * g->KS;
    g->smem_tiles = 2u * g->QB * G * 64u;
    g->smem_red = g->KS > 1u ? g->KS * g->QB * G * 64u : 0u;
    int64_t lcap = max_S > 0 ? (max_S < total_L ? max_S : total_L) : total_L;
    int64_t tiles = (lcap + (int64_t)g->QB - 1) / (int64_t)g->QB;
    if (tiles < 1) tiles = 1;
    if (tiles > 1024) tiles = 1024;
    g->gx = (unsigned int)tiles;
    return true;
}

/* CR6-W2: shared-memory tiled fast kernels (rt_cuda_hstu_fast.h Part 3). */
#define RT_HSTU_FAST_HOST 1
#include "rt_cuda_hstu_fast.h"

/* HSTU_ATTN_FWD on CUDA: O [total_L, H, D] (Q's dtype). Rows of malformed sequences stay zero. */
static bool rt_cuda_op_hstu_fwd(RtState *st, const RtSlot *Q, const RtSlot *K, const RtSlot *V,
                                const RtSlot *offs, const RtSlot *bias, int64_t B, int64_t total_L,
                                int64_t H, int64_t D, int64_t max_S, int64_t bias_H, double scale,
                                int64_t norm_mode, int64_t causal,
                                uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    RtPrHstuGeo g;
    if (!rt_pr_hstu_check(NULL, Q, K, V, offs, bias, B, total_L, H, D, max_S, bias_H, scale, norm_mode, causal,
                          &g, errcode, errbuf, errsz)) return false;
    if (!rt_cuda_ensure_plan_recsys_mod(st, errcode, errbuf, errsz)) return false;
    int slot = rt_alloc_slot_ex(st, Q->dtype, g.n_qkv, false, out_h, errbuf, errsz);
    if (slot < 0) return rt_cuda_plan_err(errcode, NULL, 0, "ALLOC_FAIL", "");
    if (g.n_qkv == 0) return true;
    RtSlot *out = &st->slots[slot];
    RtHstuFastArgs fa = { NULL, Q, K, V, offs, bias, &g, B, total_L, H, D, max_S, scale, norm_mode, causal };
    int fr = rt_hstu_fast_fwd(st, &fa, out->dev_ptr, errcode, errbuf, errsz); /* CR6-W2 */
    if (fr != 0) {
        if (fr < 0) { rt_free_slot_idx(st, slot); *out_h = 0; }
        return fr > 0;
    }
    if (!rt_pr_zero_bytes(st, out->dev_ptr, out->nbytes, errcode, errbuf, errsz)) {
        rt_free_slot_idx(st, slot); *out_h = 0;
        return false;
    }
    if (B == 0) return true;
    int32_t Hi = (int32_t)H, Di = (int32_t)D, mS = (int32_t)max_S, nm = (int32_t)norm_mode, ca = (int32_t)causal;
    int32_t bf = Q->dtype == DT_BF16, o64 = offs->dtype == DT_I64, smdb = 0;
    float fs = (float)scale;
    CUdeviceptr pq = Q->dev_ptr, pk = K->dev_ptr, pv = V->dev_ptr, po = offs->dev_ptr,
                pb = bias ? bias->dev_ptr : (CUdeviceptr)0, pout = out->dev_ptr, pdo = 0, pdb = 0;
    void *params[23] = { &pq, &pk, &pv, &po, &pb, &pout, &pdo, &pdb, &total_L, &Hi, &Di, &mS, &g.bmode,
                         &g.biasH, &g.dBb, &g.dHb, &nm, &ca, &bf, &o64, &g.lgG, &smdb, &fs };
    if (!rt_pr_launch(st, st->cu.fn_pr_hstu_fwd, g.gx, (unsigned int)H, (unsigned int)B, g.threads, 1u,
                      g.smem_tiles + g.smem_red, params, "HSTU_ATTN_FWD", errcode, errbuf, errsz)) {
        rt_free_slot_idx(st, slot); *out_h = 0;
        return false;
    }
    return true;
}

/* HSTU_ATTN_BWD on CUDA: packed f32 [dQ | dK | dV | d_bias] (dQ + d_bias pass, then dK / dV pass). */
static bool rt_cuda_op_hstu_bwd(RtState *st, const RtSlot *dO, const RtSlot *Q, const RtSlot *K, const RtSlot *V,
                                const RtSlot *offs, const RtSlot *bias, int64_t B, int64_t total_L,
                                int64_t H, int64_t D, int64_t max_S, int64_t bias_H, double scale,
                                int64_t norm_mode, int64_t causal,
                                uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    if (!dO) return rt_cuda_plan_err(errcode, errbuf, errsz, "BAD_ARG", "null HSTU_ATTN_BWD dO slot");
    RtPrHstuGeo g;
    if (!rt_pr_hstu_check(dO, Q, K, V, offs, bias, B, total_L, H, D, max_S, bias_H, scale, norm_mode, causal,
                          &g, errcode, errbuf, errsz)) return false;
    int64_t three = 0, total = 0;
    if (__builtin_mul_overflow(g.n_qkv, (int64_t)3, &three) || __builtin_add_overflow(three, g.bias_numel, &total))
        return rt_cuda_plan_err(errcode, errbuf, errsz, "BAD_ARG", "HSTU_ATTN_BWD output size overflow");
    if (!rt_cuda_ensure_plan_recsys_mod(st, errcode, errbuf, errsz)) return false;
    RtHstuFastArgs fa = { dO, Q, K, V, offs, bias, &g, B, total_L, H, D, max_S, scale, norm_mode, causal };
    int fr = total > 0 ? rt_hstu_fast_bwd(st, &fa, total, out_h, errcode, errbuf, errsz) : 0; /* CR6-W2 */
    if (fr != 0) return fr > 0;
    int slot = rt_alloc_slot_ex(st, DT_F32, total, false, out_h, errbuf, errsz);
    if (slot < 0) return rt_cuda_plan_err(errcode, NULL, 0, "ALLOC_FAIL", "");
    if (total == 0) return true;
    RtSlot *out = &st->slots[slot];
    if (!rt_pr_zero_bytes(st, out->dev_ptr, out->nbytes, errcode, errbuf, errsz)) {
        rt_free_slot_idx(st, slot); *out_h = 0;
        return false;
    }
    if (B == 0 || g.n_qkv == 0) return true;
    int32_t Hi = (int32_t)H, Di = (int32_t)D, mS = (int32_t)max_S, nm = (int32_t)norm_mode, ca = (int32_t)causal;
    int32_t bf = Q->dtype == DT_BF16, o64 = offs->dtype == DT_I64;
    /* Rel-bias gradients accumulate per block in shared memory when the diagonal table fits. */
    int64_t nb = g.bmode == 1 ? 2 * max_S - 1 : 0;
    int32_t smdb = (g.bmode == 1 && nb * 4 <= 16384) ? 1 : 0;
    unsigned int smem_dq = g.smem_tiles + g.smem_red + (smdb ? (unsigned int)((nb * 4 + 15) & ~(int64_t)15) : 0u);
    float fs = (float)scale;
    CUdeviceptr pq = Q->dev_ptr, pk = K->dev_ptr, pv = V->dev_ptr, po = offs->dev_ptr,
                pb = bias ? bias->dev_ptr : (CUdeviceptr)0, pout = out->dev_ptr, pdo = dO->dev_ptr,
                pdb = bias ? out->dev_ptr + (CUdeviceptr)((size_t)three * 4u) : (CUdeviceptr)0;
    void *params[23] = { &pq, &pk, &pv, &po, &pb, &pout, &pdo, &pdb, &total_L, &Hi, &Di, &mS, &g.bmode,
                         &g.biasH, &g.dBb, &g.dHb, &nm, &ca, &bf, &o64, &g.lgG, &smdb, &fs };
    if (!rt_pr_launch(st, st->cu.fn_pr_hstu_dq, g.gx, (unsigned int)H, (unsigned int)B, g.threads, 1u,
                      smem_dq, params, "HSTU_ATTN_BWD dq", errcode, errbuf, errsz) ||
        !rt_pr_launch(st, st->cu.fn_pr_hstu_dkv, g.gx, (unsigned int)H, (unsigned int)B, g.threads, 1u,
                      g.smem_tiles + 2u * g.smem_red, params, "HSTU_ATTN_BWD dkv", errcode, errbuf, errsz)) {
        rt_free_slot_idx(st, slot); *out_h = 0;
        return false;
    }
    return true;
}
/* CR2-W3 end */

/* CR3-W1 begin */
/* -------------------------------------------------------------------------
 * TOPK_F32: per-row top-K of f32 scores [B, N] -> values [B, K] f32 (a fresh handle) plus
 * indices [B, K] i64 written into a caller-provided i64 tensor. Order: value descending with
 * NaN (any payload) first and -0.0 == +0.0, ties by lowest index; exactly the first K columns
 * of a stable descending ARGSORT. Both backends share the validation and the key mapping.
 * ------------------------------------------------------------------------- */
#define RT_TOPK_CUDA_MAX_K 1024

/* Maps an f32 bit pattern to an unsigned key ordered like TOPK (the kernel's RT_TK_KEY). */
static inline uint32_t rt_topk_f32_key(uint32_t u) {
    uint32_t a = u & 0x7FFFFFFFu;
    if (a > 0x7F800000u) return 0xFFFFFFFFu;
    if (a == 0) u = 0;
    return (u & 0x80000000u) ? ~u : (u | 0x80000000u);
}

/* True when the byte ranges [a, a + na) and [b, b + nb) share a byte. Integer addresses with
 * overflow-free distance tests (no relational comparison of unrelated C pointers); empty ranges
 * never overlap. */
static inline bool rt_topk_ranges_overlap(uint64_t a, uint64_t na, uint64_t b, uint64_t nb) {
    if (na == 0 || nb == 0) return false;
    return a <= b ? b - a < na : a - b < nb;
}

/* Rejects stale handles, dtype / shape / backend mismatches and overlapping in/out buffers. */
static bool rt_topk_check(const RtState *st, const RtSlot *x, int64_t B, int64_t N, int64_t K,
                          const RtSlot *idx, char *errcode, char *errbuf, size_t errsz) {
    int64_t bn = 0, bk = 0;
    if (!x || !idx) return rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_STALE_HANDLE", "TOPK_F32 stale handle");
    if (x->dtype != DT_F32 || idx->dtype != DT_I64)
        return rt_cuda_plan_err(errcode, errbuf, errsz, "BAD_DTYPE", "TOPK_F32 needs f32 scores and an i64 index tensor");
    if (B < 0 || N < 0 || K < 0 || K > N || N > INT32_MAX || B > INT32_MAX ||
        __builtin_mul_overflow(B, N, &bn) || __builtin_mul_overflow(B, K, &bk) ||
        x->numel != bn || idx->numel != bk)
        return rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_INVALID_ARG",
                                "TOPK_F32 needs 0 <= K <= N < 2^31, scores[B*N] and indices[B*K]");
    if (x->is_cuda != st->is_cuda || idx->is_cuda != st->is_cuda)
        return rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "TOPK_F32 tensors are on another backend");
    if (st->is_cuda && K > RT_TOPK_CUDA_MAX_K)
        return rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "CUDA TOPK_F32 supports K <= 1024");
    uint64_t xa = st->is_cuda ? (uint64_t)x->dev_ptr : (uint64_t)(uintptr_t)x->host_ptr;
    uint64_t ia = st->is_cuda ? (uint64_t)idx->dev_ptr : (uint64_t)(uintptr_t)idx->host_ptr;
    if (x == idx || rt_topk_ranges_overlap(xa, x->nbytes, ia, idx->nbytes))
        return rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "TOPK_F32 indices overlap the scores");
    return true;
}

/* Restores the min-heap property below position `i` (root = smallest composite). */
static inline void rt_topk_sift_down(uint64_t *h, int64_t n, int64_t i) {
    uint64_t v = h[i];
    for (;;) {
        int64_t c = 2 * i + 1;
        if (c >= n) break;
        if (c + 1 < n && h[c + 1] < h[c]) c++;
        if (h[c] >= v) break;
        h[i] = h[c];
        i = c;
    }
    h[i] = v;
}

/* One row: keep the K largest composites (key << 32 | ~index, unique) in a min-heap, then
 * heap-sort them descending and emit original value bits and indices. */
static void rt_topk_row(const float *x, int64_t N, int64_t K, uint64_t *h, float *vals, int64_t *idx) {
    int64_t n = 0;
    for (int64_t i = 0; i < N; ++i) {
        uint32_t u;
        memcpy(&u, &x[i], 4);
        uint64_t c = ((uint64_t)rt_topk_f32_key(u) << 32) | (uint32_t)~(uint32_t)i;
        if (n < K) {
            int64_t j = n++;
            while (j > 0 && h[(j - 1) / 2] > c) { h[j] = h[(j - 1) / 2]; j = (j - 1) / 2; }
            h[j] = c;
        } else if (K > 0 && c > h[0]) {
            h[0] = c;
            rt_topk_sift_down(h, n, 0);
        }
    }
    for (int64_t e = n - 1; e > 0; --e) {
        uint64_t t = h[0]; h[0] = h[e]; h[e] = t;
        rt_topk_sift_down(h, e, 0);
    }
    for (int64_t r = 0; r < n; ++r) {
        uint32_t i = ~(uint32_t)h[r];
        memcpy(&vals[r], &x[i], 4);
        idx[r] = (int64_t)i;
    }
}

typedef struct {
    const float *x;
    float *vals;
    int64_t *idx;
    uint64_t *heaps;
    int64_t B, N, K;
} RtTopkTask;

/* Pool worker: a contiguous span of rows with a private K-entry heap. */
static void rt_topk_worker(void *ctx, int tid, int nt) {
    const RtTopkTask *t = (const RtTopkTask *)ctx;
    int64_t r0 = t->B * tid / nt, r1 = t->B * (tid + 1) / nt;
    for (int64_t r = r0; r < r1; ++r)
        rt_topk_row(t->x + r * t->N, t->N, t->K, t->heaps + (size_t)tid * (size_t)t->K,
                    t->vals + r * t->K, t->idx + r * t->K);
}

/* CPU TOPK_F32 (reference semantics). Scratch is reserved before any output byte is written. */
static bool rt_op_topk_f32(RtState *st, const RtSlot *x, int64_t B, int64_t N, int64_t K, RtSlot *idx,
                           uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    if (!rt_topk_check(st, x, B, N, K, idx, errcode, errbuf, errsz)) return false;
    int nt = (B >= 2 && B * N >= 65536) ? (int)(B < RT_POOL_MAX_THREADS ? B : RT_POOL_MAX_THREADS) : 1;
    size_t hbytes = 0;
    if (__builtin_mul_overflow((size_t)nt * (size_t)(K > 0 ? K : 1), sizeof(uint64_t), &hbytes))
        return rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "TOPK_F32 scratch overflow");
    uint64_t *heaps = (uint64_t *)malloc(hbytes);
    if (!heaps) return rt_cuda_plan_err(errcode, errbuf, errsz, "ALLOC_FAIL", "TOPK_F32 scratch OOM");
    int slot = rt_alloc_slot_ex(st, DT_F32, B * K, false, out_h, errbuf, errsz);
    if (slot < 0) { free(heaps); return rt_cuda_plan_err(errcode, NULL, 0, "ALLOC_FAIL", ""); }
    if (B * K > 0) {
        RtTopkTask t = { (const float *)x->host_ptr, (float *)st->slots[slot].host_ptr,
                         (int64_t *)idx->host_ptr, heaps, B, N, K };
        if (nt > 1) rt_pool_run(&st->pool, nt, rt_topk_worker, &t);
        else rt_topk_worker(&t, 0, 1);
    }
    free(heaps);
    return true;
}

/* CR7-W2: 2-pass multi-CTA block-local TOPK_F32 host dispatch (rt_cuda_topk_fast.h Part 3). */
#define RT_TOPK_FAST_HOST 1
#include "rt_cuda_topk_fast.h"

/* CUDA TOPK_F32: stream-ordered launch (CUDA Graph capturable, no host sync).
 * Wide low-batch shapes (N >= 4096, 1 <= K <= 128, 1 <= B <= 64) use the 2-pass multi-CTA
 * block-local kernels; all other shapes use the single-CTA radix kernel. */
static bool rt_cuda_topk_f32(RtState *st, const RtSlot *x, int64_t B, int64_t N, int64_t K, RtSlot *idx,
                             uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    if (!rt_topk_check(st, x, B, N, K, idx, errcode, errbuf, errsz)) return false;
    /* B*K == 0 writes nothing: an empty values tensor, no kernel and no module load (so a no-op
     * TOPK stays legal inside a caller's stream capture even before the module is resident). */
    if (B * K == 0) {
        if (rt_alloc_slot_ex(st, DT_F32, 0, false, out_h, errbuf, errsz) < 0)
            return rt_cuda_plan_err(errcode, NULL, 0, "ERR_OOM", "");
        return true;
    }
    if (!rt_cuda_ensure_plan_recsys_mod(st, errcode, errbuf, errsz)) return false;
    int fr = rt_topk_fast_run(st, x, B, N, K, 1, idx, out_h, errcode, errbuf, errsz);
    if (fr != 0) return fr > 0;
    if (g_rt_topk_fn.mod != st->cu.plan_recsys_mod || !g_rt_topk_fn.fn) {
        CUfunction fn = NULL;
        if (st->cu.cuModuleGetFunction(&fn, st->cu.plan_recsys_mod, "alien_topk_f32_radix") != CUDA_SUCCESS || !fn)
            return rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_CUDA", "cuModuleGetFunction(alien_topk_f32_radix) failed");
        g_rt_topk_fn.mod = st->cu.plan_recsys_mod;
        g_rt_topk_fn.fn = fn;
    }
    int slot = rt_alloc_slot_ex(st, DT_F32, B * K, false, out_h, errbuf, errsz);
    if (slot < 0) return rt_cuda_plan_err(errcode, NULL, 0, "ERR_OOM", "");
    uint32_t n32 = (uint32_t)N, k32 = (uint32_t)K, s32 = 2;
    while (s32 < k32) s32 <<= 1;
    CUdeviceptr px = x->dev_ptr, pv = st->slots[slot].dev_ptr, pi = idx->dev_ptr;
    void *params[6] = { &px, &pv, &pi, &n32, &k32, &s32 };
    CUresult r = st->cu.cuLaunchKernel(g_rt_topk_fn.fn, (unsigned int)B, 1u, 1u, 1024u, 1u, 1u,
                                       0, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) {
        rt_free_slot_idx(st, slot); *out_h = 0;
        return rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_CUDA", "TOPK_F32 launch failed");
    }
    st->cuda_launches++;
    return true;
}
/* CR3-W1 end */

/* CR3-W1 begin */
/* -------------------------------------------------------------------------
 * Batched device-to-device copies for PLAN_RUN replays: staging N plan inputs (and returning M
 * outputs) costs one alien_plan_batch_copy launch per 128 copies instead of N + M
 * cuMemcpyDtoDAsync_v2 calls. Copies over 1 MiB, unaligned ones and drivers that fail the probe
 * use the copy engine as before; every path is stream ordered on st->cu.stream.
 * ------------------------------------------------------------------------- */
typedef struct { CUdeviceptr dst, src; uint64_t nbytes; } RtCudaCopy;
_Static_assert(sizeof(RtCudaCopy) == 24, "batch-copy parameter table entry must be 24 bytes");
#define RT_CUDA_BCOPY_MAX 128
#define RT_CUDA_BCOPY_BIG ((uint64_t)1 << 20)

/* One-time correctness probe: 37 bytes (2 vectors + a 5-byte tail) through the kernel, read back.
 * 1 = the kernel copies correctly, 0 = unsupported (fall back to the copy engine), -1 = the
 * probe's synchronization failed and poisoned the session (nothing more may be submitted). */
static int rt_cuda_bcopy_probe(RtState *st) {
    uint8_t pat[37], got[37];
    for (int i = 0; i < 37; ++i) pat[i] = (uint8_t)(i * 7 + 3);
    CUdeviceptr src = 0, dst = 0;
    size_t sa = 0, da = 0;
    bool ok = rt_cuda_alloc_dev(st, 64, &src, &sa) && rt_cuda_alloc_dev(st, 64, &dst, &da);
    ok = ok && st->cu.cuMemcpyHtoD_v2(src, pat, sizeof(pat)) == CUDA_SUCCESS &&
         st->cu.cuMemsetD8Async(dst, 0, 64, st->cu.stream) == CUDA_SUCCESS;
    RtCudaCopy tab[RT_CUDA_BCOPY_MAX];
    memset(tab, 0, sizeof(tab));
    tab[0] = (RtCudaCopy){ dst, src, sizeof(pat) };
    uint32_t n = 1;
    void *params[2] = { tab, &n };
    ok = ok && st->cu.cuLaunchKernel(g_rt_bcopy.fn, 1u, 1u, 1u, 256u, 1u, 1u, 0, st->cu.stream, params, NULL) == CUDA_SUCCESS;
    ok = ok && rt_cuda_sync(st) == CUDA_SUCCESS && st->cu.cuMemcpyDtoH_v2(got, dst, sizeof(got)) == CUDA_SUCCESS &&
         memcmp(got, pat, sizeof(pat)) == 0;
    if (src) rt_cuda_free_dev(st, src, sa);
    if (dst) rt_cuda_free_dev(st, dst, da);
    if (st->poisoned) return -1; /* the probe's own sync failed: no verdict, the session is dead */
    return ok ? 1 : 0;
}

/* 1 when the batch-copy kernel is loaded for this session and passed its probe, 0 when copies
 * must use the copy engine, -1 when the session is poisoned (callers submit nothing more). Never
 * probes during a stream capture (module loading and the probe's sync are not capturable). */
static int rt_cuda_bcopy_ready(RtState *st) {
    char ec[64], eb[256];
    if (st->poisoned) return -1;
    if (st->cu.is_capturing || !rt_cuda_ensure_plan_recsys_mod(st, ec, eb, sizeof(eb))) return st->poisoned ? -1 : 0;
    if (g_rt_bcopy.mod != st->cu.plan_recsys_mod || !g_rt_bcopy.fn) {
        CUfunction fn = NULL;
        if (st->cu.cuModuleGetFunction(&fn, st->cu.plan_recsys_mod, "alien_plan_batch_copy") != CUDA_SUCCESS || !fn)
            return 0;
        g_rt_bcopy.mod = st->cu.plan_recsys_mod;
        g_rt_bcopy.fn = fn;
        g_rt_bcopy.ok = -1;
    }
    if (g_rt_bcopy.ok < 0) {
        int pr = rt_cuda_bcopy_probe(st);
        if (pr < 0) return -1; /* poisoned: not a capability verdict, nothing is cached */
        g_rt_bcopy.ok = pr;
    }
    return g_rt_bcopy.ok == 1 ? 1 : 0;
}

/* Launches one batch of m <= RT_CUDA_BCOPY_MAX table entries. */
static bool rt_cuda_bcopy_launch(RtState *st, RtCudaCopy *tab, uint32_t m, uint64_t maxb) {
    uint64_t gy = (maxb + 65535u) / 65536u;
    if (gy < 1) gy = 1;
    if (gy > 32) gy = 32;
    void *params[2] = { tab, &m };
    return st->cu.cuLaunchKernel(g_rt_bcopy.fn, m, (unsigned int)gy, 1u, 256u, 1u, 1u,
                                 0, st->cu.stream, params, NULL) == CUDA_SUCCESS;
}

/* Stream-ordered copies c[0..n); *batches counts batch-kernel launches. False on a CUDA error or a
 * poisoned session (then nothing is submitted, not even the copy-engine fallback). */
static bool rt_cuda_copy_many(RtState *st, const RtCudaCopy *c, int n, bool allow_batch, uint64_t *batches) {
    static RtCudaCopy tab[RT_CUDA_BCOPY_MAX];
    if (st->poisoned) return false;
    int ready = (allow_batch && n >= 2) ? rt_cuda_bcopy_ready(st) : 0;
    if (ready < 0) return false;
    bool batch = ready == 1;
    uint32_t m = 0;
    uint64_t maxb = 0;
    for (int i = 0; i < n; ++i) {
        if (c[i].nbytes == 0) continue;
        if (!batch || c[i].nbytes > RT_CUDA_BCOPY_BIG || ((c[i].dst | c[i].src) & 15u) != 0) {
            if (st->cu.cuMemcpyDtoDAsync_v2(c[i].dst, c[i].src, (size_t)c[i].nbytes, st->cu.stream) != CUDA_SUCCESS)
                return false;
            continue;
        }
        tab[m++] = c[i];
        if (c[i].nbytes > maxb) maxb = c[i].nbytes;
        if (m == RT_CUDA_BCOPY_MAX) {
            if (!rt_cuda_bcopy_launch(st, tab, m, maxb)) return false;
            if (batches) (*batches)++;
            m = 0;
            maxb = 0;
        }
    }
    if (m == 1) return st->cu.cuMemcpyDtoDAsync_v2(tab[0].dst, tab[0].src, (size_t)tab[0].nbytes, st->cu.stream) == CUDA_SUCCESS;
    if (m > 1) {
        if (!rt_cuda_bcopy_launch(st, tab, m, maxb)) return false;
        if (batches) (*batches)++;
    }
    return true;
}
/* CR3-W1 end */

#endif /* !RT_CUDA_PLAN_OPS_PTX_ONLY */

#endif /* ALIEN_ML_RT_CUDA_PLAN_OPS_H */
