#ifndef ALIEN_ML_RT_CUDA_INTERACT_BMM_H
#define ALIEN_ML_RT_CUDA_INTERACT_BMM_H

#include "rt_common.h"

/* -------------------------------------------------------------------------
 * BMM-Backed High-F DLRM Interaction (f32 & bf16), Fused Sharded Pack/Unpack,
 * Scaled 2D Slice Copy, and Async Multi-Stream NCCL AllToAll.
 *
 * Targets: sm_80 (Ampere A100) & sm_90 (Hopper H100), 0 register spills.
 *
 *   - Auto-selects cublasGemmStridedBatchedEx + coalesced PTX triu_pack /
 *     triu_unpack_sym + add_dense_skip whenever F > RT_INTERACT_BMM_MIN_F (48)
 *     for DLRM_INTERACT_FWD/BWD and DLRM_INTERACT_FWD_BF16/BWD_BF16.
 *   - Explicit INTERACT_BMM_{FWD,BWD}{,_BF16} (renamed from DLRM_INTERACT_BMM_* at Wave 3 integration: that name belongs to W3-A2 rt_cuda_recsys_fast.h) verbs allow testing the
 *     BMM path at any F >= 2.
 *   - Persistent eager scratch buffer (prepared via INTERACT_BMM_PREPARE or
 *     rt_cuda_interact_bmm_prepare_capture before CGRAPH_BEGIN). Captured BMM ops
 *     use a separate graph scratch owned by their capture stream, so a graph replay
 *     never shares scratch with eager BMM work or with graphs captured on other
 *     streams. A capture promotes the prepared (idle) eager scratch to its graph
 *     scratch, so a prepared capture still allocates nothing; only a missing or
 *     too-small scratch is allocated in relaxed capture mode.
 *   - NCCL_ALLTOALL_ASYNC launches grouped ncclSend/ncclRecv + local self-copy
 *     on S11's dedicated high-priority comm_stream with wait_eid / done_eid
 *     event dependencies for full compute/communication overlap.
 * ------------------------------------------------------------------------- */

#define RT_INTERACT_BMM_MIN_F 48
#define RT_INTERACT_BMM_DEFAULT_SCRATCH_BYTES (24ULL * 1024ULL * 1024ULL)
#define RT_INTERACT_BMM_MAX_RETIRED 32
#define RT_INTERACT_BMM_MAX_GRAPH_WS 32 /* > 15 user + default + comm streams */

typedef struct {
    CUmodule mod;
    CUfunction fn_triu_pack_f32;
    CUfunction fn_triu_pack_bf16;
    CUfunction fn_triu_unpack_sym_f32;
    CUfunction fn_triu_unpack_sym_bf16;
    CUfunction fn_add_dense_skip_f32;
    CUfunction fn_add_dense_skip_bf16;
    CUfunction fn_copy_2d_slice_scaled_f32;
    CUfunction fn_copy_2d_slice_scaled_bf16;
    CUfunction fn_sharded_unpack_f32;
    CUfunction fn_sharded_unpack_bf16;
    CUfunction fn_sharded_pack_scaled_f32;
    CUfunction fn_sharded_pack_scaled_bf16;
    CUdeviceptr scratch_ptr;
    size_t scratch_bytes;
    CUdeviceptr retired_ptrs[RT_INTERACT_BMM_MAX_RETIRED];
    int n_retired;
    /* The scratch is shared by every stream: an eager use on one stream is ordered after the last
     * eager use on any other stream (persist-asan C3). scratch_ev is recorded after each eager use. */
    CUevent scratch_ev;
    CUstream scratch_stream;
    bool scratch_ev_live;
    /* Graph scratch per capture stream (persist-asan C4 X-4): every captured BMM op used to bake in the eager
     * scratch above, so a replay raced eager BMM on any stream and replays of graphs captured on other streams
     * (silently wrong Gram dots). uses = the captures that baked a buffer in. */
    struct {
        CUstream stream;
        CUdeviceptr ptr;
        size_t bytes;
        RtGraphUses uses;
    } gws[RT_INTERACT_BMM_MAX_GRAPH_WS];
    int n_gws;
    CUdeviceptr gretired[RT_INTERACT_BMM_MAX_RETIRED];
    RtGraphUses gretired_uses[RT_INTERACT_BMM_MAX_RETIRED];
    int n_gretired;
} RtInteractBmmState;

static const char RT_CUDA_INTERACT_BMM_PTX[] =
    ".version 7.0\n"
    ".target sm_80\n"
    ".address_size 64\n"
    "\n"
    /* 1a. Coalesced Triu Pack F32: out[b, 0..D) = all_f[b, 0, :], out[b, D+p] = dots[b, pair_i[p], pair_j[p]] */
    ".visible .entry alien_bmm_triu_pack_f32(\n"
    "  .param .u64 p_dots, .param .u64 p_all_f, .param .u64 p_pair_i,\n"
    "  .param .u64 p_pair_j, .param .u64 p_out,\n"
    "  .param .s32 p_B, .param .s32 p_F, .param .s32 p_D, .param .s32 p_P\n"
    ") {\n"
    "  .reg .pred %p<5>;\n"
    "  .reg .s32 %r<12>;\n"
    "  .reg .u64 %rd<16>;\n"
    "  .reg .f32 %f0;\n"
    "  ld.param.u64 %rd0, [p_dots]; ld.param.u64 %rd1, [p_all_f];\n"
    "  ld.param.u64 %rd2, [p_pair_i]; ld.param.u64 %rd3, [p_pair_j]; ld.param.u64 %rd4, [p_out];\n"
    "  ld.param.s32 %r0, [p_B]; ld.param.s32 %r1, [p_F]; ld.param.s32 %r2, [p_D]; ld.param.s32 %r3, [p_P];\n"
    "  mov.u32 %r4, %ctaid.y;\n"
    "  mov.u32 %r5, %ctaid.x; mov.u32 %r6, %ntid.x; mov.u32 %r7, %tid.x;\n"
    "  mad.lo.s32 %r8, %r5, %r6, %r7;\n"
    "  add.s32 %r9, %r2, %r3;\n"
    "  setp.ge.s32 %p0, %r4, %r0; setp.ge.s32 %p1, %r8, %r9; or.pred %p0, %p0, %p1; @%p0 bra L_END;\n"
    "  cvt.u64.s32 %rd5, %r4;\n"
    "  setp.lt.s32 %p2, %r8, %r2; @!%p2 bra L_PAIR;\n"
    "  cvt.u64.s32 %rd6, %r1; cvt.u64.s32 %rd7, %r2; mul.lo.u64 %rd8, %rd6, %rd7;\n"
    "  cvt.u64.s32 %rd9, %r8; mad.lo.u64 %rd10, %rd5, %rd8, %rd9;\n"
    "  shl.b64 %rd10, %rd10, 2; add.u64 %rd11, %rd1, %rd10; ld.global.f32 %f0, [%rd11]; bra L_ST;\n"
    "L_PAIR:\n"
    "  sub.s32 %r10, %r8, %r2; cvt.u64.s32 %rd6, %r10; shl.b64 %rd6, %rd6, 2;\n"
    "  add.u64 %rd7, %rd2, %rd6; ld.global.nc.s32 %r10, [%rd7];\n"
    "  add.u64 %rd8, %rd3, %rd6; ld.global.nc.s32 %r11, [%rd8];\n"
    "  setp.lt.s32 %p3, %r10, 0; setp.ge.s32 %p4, %r10, %r1; or.pred %p3, %p3, %p4;\n"
    "  setp.lt.s32 %p4, %r11, 0; or.pred %p3, %p3, %p4; setp.ge.s32 %p4, %r11, %r1; or.pred %p3, %p3, %p4;\n"
    "  mov.f32 %f0, 0.0; @%p3 bra L_ST;\n"
    "  cvt.u64.s32 %rd9, %r1; cvt.u64.s32 %rd10, %r10; cvt.u64.s32 %rd11, %r11;\n"
    "  mad.lo.u64 %rd12, %rd5, %rd9, %rd10; mad.lo.u64 %rd12, %rd12, %rd9, %rd11;\n"
    "  shl.b64 %rd12, %rd12, 2; add.u64 %rd13, %rd0, %rd12; ld.global.f32 %f0, [%rd13];\n"
    "L_ST:\n"
    "  cvt.u64.s32 %rd14, %r9; cvt.u64.s32 %rd15, %r8; mad.lo.u64 %rd14, %rd5, %rd14, %rd15;\n"
    "  shl.b64 %rd14, %rd14, 2; add.u64 %rd14, %rd4, %rd14; st.global.f32 [%rd14], %f0;\n"
    "L_END: ret;\n"
    "}\n"
    /* 1b. Coalesced Triu Pack BF16: raw u16 copies from bf16 dots & all_f */
    ".visible .entry alien_bmm_triu_pack_bf16(\n"
    "  .param .u64 p_dots, .param .u64 p_all_f, .param .u64 p_pair_i,\n"
    "  .param .u64 p_pair_j, .param .u64 p_out,\n"
    "  .param .s32 p_B, .param .s32 p_F, .param .s32 p_D, .param .s32 p_P\n"
    ") {\n"
    "  .reg .pred %p<5>;\n"
    "  .reg .s32 %r<12>;\n"
    "  .reg .u64 %rd<16>;\n"
    "  .reg .u16 %h0;\n"
    "  ld.param.u64 %rd0, [p_dots]; ld.param.u64 %rd1, [p_all_f];\n"
    "  ld.param.u64 %rd2, [p_pair_i]; ld.param.u64 %rd3, [p_pair_j]; ld.param.u64 %rd4, [p_out];\n"
    "  ld.param.s32 %r0, [p_B]; ld.param.s32 %r1, [p_F]; ld.param.s32 %r2, [p_D]; ld.param.s32 %r3, [p_P];\n"
    "  mov.u32 %r4, %ctaid.y;\n"
    "  mov.u32 %r5, %ctaid.x; mov.u32 %r6, %ntid.x; mov.u32 %r7, %tid.x;\n"
    "  mad.lo.s32 %r8, %r5, %r6, %r7;\n"
    "  add.s32 %r9, %r2, %r3;\n"
    "  setp.ge.s32 %p0, %r4, %r0; setp.ge.s32 %p1, %r8, %r9; or.pred %p0, %p0, %p1; @%p0 bra L_END;\n"
    "  cvt.u64.s32 %rd5, %r4;\n"
    "  setp.lt.s32 %p2, %r8, %r2; @!%p2 bra L_PAIR;\n"
    "  cvt.u64.s32 %rd6, %r1; cvt.u64.s32 %rd7, %r2; mul.lo.u64 %rd8, %rd6, %rd7;\n"
    "  cvt.u64.s32 %rd9, %r8; mad.lo.u64 %rd10, %rd5, %rd8, %rd9;\n"
    "  shl.b64 %rd10, %rd10, 1; add.u64 %rd11, %rd1, %rd10; ld.global.u16 %h0, [%rd11]; bra L_ST;\n"
    "L_PAIR:\n"
    "  sub.s32 %r10, %r8, %r2; cvt.u64.s32 %rd6, %r10; shl.b64 %rd6, %rd6, 2;\n"
    "  add.u64 %rd7, %rd2, %rd6; ld.global.nc.s32 %r10, [%rd7];\n"
    "  add.u64 %rd8, %rd3, %rd6; ld.global.nc.s32 %r11, [%rd8];\n"
    "  setp.lt.s32 %p3, %r10, 0; setp.ge.s32 %p4, %r10, %r1; or.pred %p3, %p3, %p4;\n"
    "  setp.lt.s32 %p4, %r11, 0; or.pred %p3, %p3, %p4; setp.ge.s32 %p4, %r11, %r1; or.pred %p3, %p3, %p4;\n"
    "  mov.u16 %h0, 0; @%p3 bra L_ST;\n"
    "  cvt.u64.s32 %rd9, %r1; cvt.u64.s32 %rd10, %r10; cvt.u64.s32 %rd11, %r11;\n"
    "  mad.lo.u64 %rd12, %rd5, %rd9, %rd10; mad.lo.u64 %rd12, %rd12, %rd9, %rd11;\n"
    "  shl.b64 %rd12, %rd12, 1; add.u64 %rd13, %rd0, %rd12; ld.global.u16 %h0, [%rd13];\n"
    "L_ST:\n"
    "  cvt.u64.s32 %rd14, %r9; cvt.u64.s32 %rd15, %r8; mad.lo.u64 %rd14, %rd5, %rd14, %rd15;\n"
    "  shl.b64 %rd14, %rd14, 1; add.u64 %rd14, %rd4, %rd14; st.global.u16 [%rd14], %h0;\n"
    "L_END: ret;\n"
    "}\n"
    /* 2a. Coalesced Triu Unpack Symmetric F32: S[b, i, j] = (i==j ? 0 : dout[b, D + triu(min,max)]) */
    ".visible .entry alien_bmm_triu_unpack_sym_f32(\n"
    "  .param .u64 p_dout, .param .u64 p_S,\n"
    "  .param .s32 p_B, .param .s32 p_F, .param .s32 p_D, .param .s32 p_P\n"
    ") {\n"
    "  .reg .pred %p<3>;\n"
    "  .reg .s32 %r<12>;\n"
    "  .reg .u64 %rd<16>;\n"
    "  .reg .f32 %f0;\n"
    "  ld.param.u64 %rd0, [p_dout]; ld.param.u64 %rd1, [p_S];\n"
    "  ld.param.s32 %r0, [p_B]; ld.param.s32 %r1, [p_F]; ld.param.s32 %r2, [p_D]; ld.param.s32 %r3, [p_P];\n"
    "  mov.u32 %r4, %ctaid.x;\n" /* i */
    "  mov.u32 %r5, %ctaid.y;\n" /* b */
    "  setp.ge.s32 %p0, %r4, %r1; setp.ge.s32 %p1, %r5, %r0; or.pred %p0, %p0, %p1; @%p0 bra L_END;\n"
    "  add.s32 %r6, %r2, %r3;\n" /* D + P */
    "  cvt.u64.s32 %rd2, %r5; cvt.u64.s32 %rd3, %r6; cvt.u64.s32 %rd4, %r2;\n"
    "  mad.lo.u64 %rd5, %rd2, %rd3, %rd4;\n" /* dout_base = b*(D+P) + D */
    "  cvt.u64.s32 %rd6, %r1; cvt.u64.s32 %rd7, %r4;\n"
    "  mad.lo.u64 %rd8, %rd2, %rd6, %rd7; mul.lo.u64 %rd8, %rd8, %rd6;\n" /* s_row_base = (b*F + i)*F */
    "  mov.u32 %r7, %tid.x; mov.u32 %r8, %ntid.x;\n"
    "L_J:\n"
    "  setp.ge.s32 %p1, %r7, %r1; @%p1 bra L_END;\n"
    "  setp.eq.s32 %p2, %r4, %r7; @!%p2 bra L_OFF;\n"
    "  mov.f32 %f0, 0.0; bra L_ST;\n"
    "L_OFF:\n"
    "  min.s32 %r9, %r4, %r7; max.s32 %r10, %r4, %r7;\n"
    "  cvt.u64.s32 %rd9, %r9; add.u64 %rd10, %rd9, 1; mul.lo.u64 %rd10, %rd9, %rd10; shr.u64 %rd10, %rd10, 1;\n"
    "  mul.lo.u64 %rd11, %rd9, %rd6; sub.u64 %rd11, %rd11, %rd10;\n"
    "  sub.s32 %r11, %r10, %r9; sub.s32 %r11, %r11, 1; cvt.u64.s32 %rd12, %r11; add.u64 %rd11, %rd11, %rd12;\n"
    "  add.u64 %rd13, %rd5, %rd11; shl.b64 %rd13, %rd13, 2; add.u64 %rd13, %rd0, %rd13;\n"
    "  ld.global.nc.f32 %f0, [%rd13];\n"
    "L_ST:\n"
    "  cvt.u64.s32 %rd14, %r7; add.u64 %rd14, %rd8, %rd14; shl.b64 %rd14, %rd14, 2; add.u64 %rd15, %rd1, %rd14;\n"
    "  st.global.f32 [%rd15], %f0;\n"
    "  add.s32 %r7, %r7, %r8; bra L_J;\n"
    "L_END: ret;\n"
    "}\n"
    /* 2b. Coalesced Triu Unpack Symmetric BF16 */
    ".visible .entry alien_bmm_triu_unpack_sym_bf16(\n"
    "  .param .u64 p_dout, .param .u64 p_S,\n"
    "  .param .s32 p_B, .param .s32 p_F, .param .s32 p_D, .param .s32 p_P\n"
    ") {\n"
    "  .reg .pred %p<3>;\n"
    "  .reg .s32 %r<12>;\n"
    "  .reg .u64 %rd<16>;\n"
    "  .reg .u16 %h0;\n"
    "  ld.param.u64 %rd0, [p_dout]; ld.param.u64 %rd1, [p_S];\n"
    "  ld.param.s32 %r0, [p_B]; ld.param.s32 %r1, [p_F]; ld.param.s32 %r2, [p_D]; ld.param.s32 %r3, [p_P];\n"
    "  mov.u32 %r4, %ctaid.x; mov.u32 %r5, %ctaid.y;\n"
    "  setp.ge.s32 %p0, %r4, %r1; setp.ge.s32 %p1, %r5, %r0; or.pred %p0, %p0, %p1; @%p0 bra L_END;\n"
    "  add.s32 %r6, %r2, %r3;\n"
    "  cvt.u64.s32 %rd2, %r5; cvt.u64.s32 %rd3, %r6; cvt.u64.s32 %rd4, %r2;\n"
    "  mad.lo.u64 %rd5, %rd2, %rd3, %rd4;\n"
    "  cvt.u64.s32 %rd6, %r1; cvt.u64.s32 %rd7, %r4;\n"
    "  mad.lo.u64 %rd8, %rd2, %rd6, %rd7; mul.lo.u64 %rd8, %rd8, %rd6;\n"
    "  mov.u32 %r7, %tid.x; mov.u32 %r8, %ntid.x;\n"
    "L_J:\n"
    "  setp.ge.s32 %p1, %r7, %r1; @%p1 bra L_END;\n"
    "  setp.eq.s32 %p2, %r4, %r7; @!%p2 bra L_OFF;\n"
    "  mov.u16 %h0, 0; bra L_ST;\n"
    "L_OFF:\n"
    "  min.s32 %r9, %r4, %r7; max.s32 %r10, %r4, %r7;\n"
    "  cvt.u64.s32 %rd9, %r9; add.u64 %rd10, %rd9, 1; mul.lo.u64 %rd10, %rd9, %rd10; shr.u64 %rd10, %rd10, 1;\n"
    "  mul.lo.u64 %rd11, %rd9, %rd6; sub.u64 %rd11, %rd11, %rd10;\n"
    "  sub.s32 %r11, %r10, %r9; sub.s32 %r11, %r11, 1; cvt.u64.s32 %rd12, %r11; add.u64 %rd11, %rd11, %rd12;\n"
    "  add.u64 %rd13, %rd5, %rd11; shl.b64 %rd13, %rd13, 1; add.u64 %rd13, %rd0, %rd13;\n"
    "  ld.global.nc.u16 %h0, [%rd13];\n"
    "L_ST:\n"
    "  cvt.u64.s32 %rd14, %r7; add.u64 %rd14, %rd8, %rd14; shl.b64 %rd14, %rd14, 1; add.u64 %rd15, %rd1, %rd14;\n"
    "  st.global.u16 [%rd15], %h0;\n"
    "  add.s32 %r7, %r7, %r8; bra L_J;\n"
    "L_END: ret;\n"
    "}\n"
    /* 3a. Add Dense Skip Gradient F32: d_all_f[b, 0, d] += dout[b, d] */
    ".visible .entry alien_bmm_add_dense_skip_f32(\n"
    "  .param .u64 p_dout, .param .u64 p_d_all_f,\n"
    "  .param .s32 p_B, .param .s32 p_F, .param .s32 p_D, .param .s32 p_P\n"
    ") {\n"
    "  .reg .pred %p<2>; .reg .s32 %r<10>; .reg .u64 %rd<10>; .reg .f32 %f<2>;\n"
    "  ld.param.u64 %rd0, [p_dout]; ld.param.u64 %rd1, [p_d_all_f];\n"
    "  ld.param.s32 %r0, [p_B]; ld.param.s32 %r1, [p_F]; ld.param.s32 %r2, [p_D]; ld.param.s32 %r3, [p_P];\n"
    "  mov.u32 %r4, %ctaid.y; mov.u32 %r5, %ctaid.x; mov.u32 %r6, %ntid.x; mov.u32 %r7, %tid.x;\n"
    "  mad.lo.s32 %r8, %r5, %r6, %r7;\n"
    "  setp.ge.s32 %p0, %r4, %r0; setp.ge.s32 %p1, %r8, %r2; or.pred %p0, %p0, %p1; @%p0 bra L_END;\n"
    "  add.s32 %r9, %r2, %r3; cvt.u64.s32 %rd2, %r4; cvt.u64.s32 %rd3, %r9; cvt.u64.s32 %rd4, %r8;\n"
    "  mad.lo.u64 %rd5, %rd2, %rd3, %rd4; shl.b64 %rd5, %rd5, 2; add.u64 %rd5, %rd0, %rd5;\n"
    "  ld.global.f32 %f0, [%rd5];\n"
    "  cvt.u64.s32 %rd6, %r1; cvt.u64.s32 %rd7, %r2; mul.lo.u64 %rd8, %rd6, %rd7;\n"
    "  mad.lo.u64 %rd9, %rd2, %rd8, %rd4; shl.b64 %rd9, %rd9, 2; add.u64 %rd9, %rd1, %rd9;\n"
    "  ld.global.f32 %f1, [%rd9]; add.f32 %f1, %f1, %f0; st.global.f32 [%rd9], %f1;\n"
    "L_END: ret;\n"
    "}\n"
    /* 3b. Add Dense Skip Gradient BF16: d_all_f[b, 0, d] += dout[b, d] in FP32 */
    ".visible .entry alien_bmm_add_dense_skip_bf16(\n"
    "  .param .u64 p_dout, .param .u64 p_d_all_f,\n"
    "  .param .s32 p_B, .param .s32 p_F, .param .s32 p_D, .param .s32 p_P\n"
    ") {\n"
    "  .reg .pred %p<2>; .reg .s32 %r<10>; .reg .u32 %u<4>; .reg .u16 %hu<2>; .reg .b16 %hb0;\n"
    "  .reg .u64 %rd<10>; .reg .f32 %f<2>;\n"
    "  ld.param.u64 %rd0, [p_dout]; ld.param.u64 %rd1, [p_d_all_f];\n"
    "  ld.param.s32 %r0, [p_B]; ld.param.s32 %r1, [p_F]; ld.param.s32 %r2, [p_D]; ld.param.s32 %r3, [p_P];\n"
    "  mov.u32 %r4, %ctaid.y; mov.u32 %r5, %ctaid.x; mov.u32 %r6, %ntid.x; mov.u32 %r7, %tid.x;\n"
    "  mad.lo.s32 %r8, %r5, %r6, %r7;\n"
    "  setp.ge.s32 %p0, %r4, %r0; setp.ge.s32 %p1, %r8, %r2; or.pred %p0, %p0, %p1; @%p0 bra L_END;\n"
    "  add.s32 %r9, %r2, %r3; cvt.u64.s32 %rd2, %r4; cvt.u64.s32 %rd3, %r9; cvt.u64.s32 %rd4, %r8;\n"
    "  mad.lo.u64 %rd5, %rd2, %rd3, %rd4; shl.b64 %rd5, %rd5, 1; add.u64 %rd5, %rd0, %rd5;\n"
    "  ld.global.u16 %hu0, [%rd5]; cvt.u32.u16 %u0, %hu0; shl.b32 %u1, %u0, 16; mov.b32 %f0, %u1;\n"
    "  cvt.u64.s32 %rd6, %r1; cvt.u64.s32 %rd7, %r2; mul.lo.u64 %rd8, %rd6, %rd7;\n"
    "  mad.lo.u64 %rd9, %rd2, %rd8, %rd4; shl.b64 %rd9, %rd9, 1; add.u64 %rd9, %rd1, %rd9;\n"
    "  ld.global.u16 %hu1, [%rd9]; cvt.u32.u16 %u2, %hu1; shl.b32 %u3, %u2, 16; mov.b32 %f1, %u3;\n"
    "  add.f32 %f1, %f1, %f0; cvt.rn.bf16.f32 %hb0, %f1; st.global.u16 [%rd9], %hb0;\n"
    "L_END: ret;\n"
    "}\n"
    /* 4a. Coalesced 2D Slice Copy + Optional Scale F32 (div-free, 64-bit offsets) */
    ".visible .entry alien_copy_2d_slice_scaled_f32(\n"
    "  .param .u64 p_src, .param .u64 p_dst,\n"
    "  .param .s32 p_B, .param .u64 p_ss, .param .u64 p_so,\n"
    "  .param .u64 p_ds, .param .u64 p_do, .param .s32 p_w, .param .f32 p_scale\n"
    ") {\n"
    "  .reg .pred %p<2>; .reg .s32 %r<7>; .reg .u64 %rd<12>; .reg .f32 %f<2>;\n"
    "  ld.param.u64 %rd0, [p_src]; ld.param.u64 %rd1, [p_dst];\n"
    "  ld.param.s32 %r0, [p_B]; ld.param.u64 %rd2, [p_ss]; ld.param.u64 %rd3, [p_so];\n"
    "  ld.param.u64 %rd4, [p_ds]; ld.param.u64 %rd5, [p_do]; ld.param.s32 %r1, [p_w]; ld.param.f32 %f1, [p_scale];\n"
    "  mov.u32 %r2, %ctaid.y; mov.u32 %r3, %ctaid.x; mov.u32 %r4, %ntid.x; mov.u32 %r5, %tid.x;\n"
    "  mad.lo.s32 %r6, %r3, %r4, %r5;\n"
    "  setp.ge.s32 %p0, %r2, %r0; setp.ge.s32 %p1, %r6, %r1; or.pred %p0, %p0, %p1; @%p0 bra L_END;\n"
    "  cvt.u64.s32 %rd6, %r2; cvt.u64.s32 %rd7, %r6;\n"
    "  mad.lo.u64 %rd8, %rd6, %rd2, %rd3; add.u64 %rd8, %rd8, %rd7; shl.b64 %rd8, %rd8, 2;\n"
    "  add.u64 %rd9, %rd0, %rd8; ld.global.f32 %f0, [%rd9];\n"
    "  setp.ne.f32 %p0, %f1, 0f3f800000; @%p0 mul.rn.f32 %f0, %f0, %f1;\n"
    "  mad.lo.u64 %rd10, %rd6, %rd4, %rd5; add.u64 %rd10, %rd10, %rd7; shl.b64 %rd10, %rd10, 2;\n"
    "  add.u64 %rd11, %rd1, %rd10; st.global.f32 [%rd11], %f0;\n"
    "L_END: ret;\n"
    "}\n"
    /* 4b. Coalesced 2D Slice Copy + Optional Scale BF16 (div-free, 64-bit offsets) */
    ".visible .entry alien_copy_2d_slice_scaled_bf16(\n"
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
    /* 5a. Single-launch Fused AllToAll Sharded Unpack F32: recv[W, B, Tloc, D] -> all_f[B, Ftot, D] at foff */
    ".visible .entry alien_sharded_unpack_f32(\n"
    "  .param .u64 p_src, .param .u64 p_dst,\n"
    "  .param .s32 p_W, .param .s32 p_B, .param .s32 p_Tloc, .param .s32 p_D, .param .s32 p_Ftot, .param .s32 p_foff\n"
    ") {\n"
    "  .reg .pred %p<3>; .reg .s32 %r<12>; .reg .u64 %rd<12>; .reg .f32 %f0;\n"
    "  ld.param.u64 %rd0, [p_src]; ld.param.u64 %rd1, [p_dst];\n"
    "  ld.param.s32 %r0, [p_W]; ld.param.s32 %r1, [p_B]; ld.param.s32 %r2, [p_Tloc];\n"
    "  ld.param.s32 %r3, [p_D]; ld.param.s32 %r4, [p_Ftot]; ld.param.s32 %r5, [p_foff];\n"
    "  mov.u32 %r6, %ctaid.z; mov.u32 %r7, %ctaid.y;\n"
    "  mov.u32 %r8, %ctaid.x; mov.u32 %r9, %ntid.x; mov.u32 %r10, %tid.x;\n"
    "  mad.lo.s32 %r10, %r8, %r9, %r10;\n"
    "  mul.lo.s32 %r11, %r2, %r3;\n" /* we = Tloc * D */
    "  setp.ge.s32 %p0, %r6, %r0; setp.ge.s32 %p1, %r7, %r1; or.pred %p0, %p0, %p1;\n"
    "  setp.ge.s32 %p2, %r10, %r11; or.pred %p0, %p0, %p2; @%p0 bra L_END;\n"
    "  cvt.u64.s32 %rd2, %r6; cvt.u64.s32 %rd3, %r1; cvt.u64.s32 %rd4, %r7;\n"
    "  cvt.u64.s32 %rd5, %r11; cvt.u64.s32 %rd6, %r10;\n"
    "  mad.lo.u64 %rd7, %rd2, %rd3, %rd4; mad.lo.u64 %rd7, %rd7, %rd5, %rd6;\n"
    "  shl.b64 %rd7, %rd7, 2; add.u64 %rd8, %rd0, %rd7; ld.global.f32 %f0, [%rd8];\n"
    "  mul.lo.s32 %r8, %r4, %r3; mad.lo.s32 %r9, %r6, %r2, %r5; mul.lo.s32 %r9, %r9, %r3;\n"
    "  cvt.u64.s32 %rd9, %r8; cvt.u64.s32 %rd10, %r9;\n"
    "  mad.lo.u64 %rd11, %rd4, %rd9, %rd10; add.u64 %rd11, %rd11, %rd6;\n"
    "  shl.b64 %rd11, %rd11, 2; add.u64 %rd11, %rd1, %rd11; st.global.f32 [%rd11], %f0;\n"
    "L_END: ret;\n"
    "}\n"
    /* 5b. Single-launch Fused AllToAll Sharded Unpack BF16 */
    ".visible .entry alien_sharded_unpack_bf16(\n"
    "  .param .u64 p_src, .param .u64 p_dst,\n"
    "  .param .s32 p_W, .param .s32 p_B, .param .s32 p_Tloc, .param .s32 p_D, .param .s32 p_Ftot, .param .s32 p_foff\n"
    ") {\n"
    "  .reg .pred %p<3>; .reg .s32 %r<12>; .reg .u64 %rd<12>; .reg .u16 %h0;\n"
    "  ld.param.u64 %rd0, [p_src]; ld.param.u64 %rd1, [p_dst];\n"
    "  ld.param.s32 %r0, [p_W]; ld.param.s32 %r1, [p_B]; ld.param.s32 %r2, [p_Tloc];\n"
    "  ld.param.s32 %r3, [p_D]; ld.param.s32 %r4, [p_Ftot]; ld.param.s32 %r5, [p_foff];\n"
    "  mov.u32 %r6, %ctaid.z; mov.u32 %r7, %ctaid.y;\n"
    "  mov.u32 %r8, %ctaid.x; mov.u32 %r9, %ntid.x; mov.u32 %r10, %tid.x;\n"
    "  mad.lo.s32 %r10, %r8, %r9, %r10;\n"
    "  mul.lo.s32 %r11, %r2, %r3;\n"
    "  setp.ge.s32 %p0, %r6, %r0; setp.ge.s32 %p1, %r7, %r1; or.pred %p0, %p0, %p1;\n"
    "  setp.ge.s32 %p2, %r10, %r11; or.pred %p0, %p0, %p2; @%p0 bra L_END;\n"
    "  cvt.u64.s32 %rd2, %r6; cvt.u64.s32 %rd3, %r1; cvt.u64.s32 %rd4, %r7;\n"
    "  cvt.u64.s32 %rd5, %r11; cvt.u64.s32 %rd6, %r10;\n"
    "  mad.lo.u64 %rd7, %rd2, %rd3, %rd4; mad.lo.u64 %rd7, %rd7, %rd5, %rd6;\n"
    "  shl.b64 %rd7, %rd7, 1; add.u64 %rd8, %rd0, %rd7; ld.global.u16 %h0, [%rd8];\n"
    "  mul.lo.s32 %r8, %r4, %r3; mad.lo.s32 %r9, %r6, %r2, %r5; mul.lo.s32 %r9, %r9, %r3;\n"
    "  cvt.u64.s32 %rd9, %r8; cvt.u64.s32 %rd10, %r9;\n"
    "  mad.lo.u64 %rd11, %rd4, %rd9, %rd10; add.u64 %rd11, %rd11, %rd6;\n"
    "  shl.b64 %rd11, %rd11, 1; add.u64 %rd11, %rd1, %rd11; st.global.u16 [%rd11], %h0;\n"
    "L_END: ret;\n"
    "}\n"
    /* 6a. Single-launch Fused AllToAll Sharded Pack + Scale F32: d_all_f[B, Ftot, D] * scale -> send[W, B, Tloc, D] */
    ".visible .entry alien_sharded_pack_scaled_f32(\n"
    "  .param .u64 p_src, .param .u64 p_dst,\n"
    "  .param .s32 p_W, .param .s32 p_B, .param .s32 p_Tloc, .param .s32 p_D,\n"
    "  .param .s32 p_Ftot, .param .s32 p_foff, .param .f32 p_scale\n"
    ") {\n"
    "  .reg .pred %p<3>; .reg .s32 %r<12>; .reg .u64 %rd<12>; .reg .f32 %f<2>;\n"
    "  ld.param.u64 %rd0, [p_src]; ld.param.u64 %rd1, [p_dst];\n"
    "  ld.param.s32 %r0, [p_W]; ld.param.s32 %r1, [p_B]; ld.param.s32 %r2, [p_Tloc];\n"
    "  ld.param.s32 %r3, [p_D]; ld.param.s32 %r4, [p_Ftot]; ld.param.s32 %r5, [p_foff]; ld.param.f32 %f1, [p_scale];\n"
    "  mov.u32 %r6, %ctaid.z; mov.u32 %r7, %ctaid.y;\n"
    "  mov.u32 %r8, %ctaid.x; mov.u32 %r9, %ntid.x; mov.u32 %r10, %tid.x;\n"
    "  mad.lo.s32 %r10, %r8, %r9, %r10;\n"
    "  mul.lo.s32 %r11, %r2, %r3;\n"
    "  setp.ge.s32 %p0, %r6, %r0; setp.ge.s32 %p1, %r7, %r1; or.pred %p0, %p0, %p1;\n"
    "  setp.ge.s32 %p2, %r10, %r11; or.pred %p0, %p0, %p2; @%p0 bra L_END;\n"
    "  cvt.u64.s32 %rd2, %r6; cvt.u64.s32 %rd3, %r1; cvt.u64.s32 %rd4, %r7;\n"
    "  cvt.u64.s32 %rd5, %r11; cvt.u64.s32 %rd6, %r10;\n"
    "  mul.lo.s32 %r8, %r4, %r3; mad.lo.s32 %r9, %r6, %r2, %r5; mul.lo.s32 %r9, %r9, %r3;\n"
    "  cvt.u64.s32 %rd9, %r8; cvt.u64.s32 %rd10, %r9;\n"
    "  mad.lo.u64 %rd11, %rd4, %rd9, %rd10; add.u64 %rd11, %rd11, %rd6;\n"
    "  shl.b64 %rd11, %rd11, 2; add.u64 %rd11, %rd0, %rd11; ld.global.f32 %f0, [%rd11];\n"
    "  setp.ne.f32 %p0, %f1, 0f3f800000; @%p0 mul.rn.f32 %f0, %f0, %f1;\n"
    "  mad.lo.u64 %rd7, %rd2, %rd3, %rd4; mad.lo.u64 %rd7, %rd7, %rd5, %rd6;\n"
    "  shl.b64 %rd7, %rd7, 2; add.u64 %rd8, %rd1, %rd7; st.global.f32 [%rd8], %f0;\n"
    "L_END: ret;\n"
    "}\n"
    /* 6b. Single-launch Fused AllToAll Sharded Pack + Scale BF16 */
    ".visible .entry alien_sharded_pack_scaled_bf16(\n"
    "  .param .u64 p_src, .param .u64 p_dst,\n"
    "  .param .s32 p_W, .param .s32 p_B, .param .s32 p_Tloc, .param .s32 p_D,\n"
    "  .param .s32 p_Ftot, .param .s32 p_foff, .param .f32 p_scale\n"
    ") {\n"
    "  .reg .pred %p<3>; .reg .s32 %r<12>; .reg .u32 %u<2>; .reg .u16 %hu0; .reg .b16 %hb0;\n"
    "  .reg .u64 %rd<12>; .reg .f32 %f<2>;\n"
    "  ld.param.u64 %rd0, [p_src]; ld.param.u64 %rd1, [p_dst];\n"
    "  ld.param.s32 %r0, [p_W]; ld.param.s32 %r1, [p_B]; ld.param.s32 %r2, [p_Tloc];\n"
    "  ld.param.s32 %r3, [p_D]; ld.param.s32 %r4, [p_Ftot]; ld.param.s32 %r5, [p_foff]; ld.param.f32 %f1, [p_scale];\n"
    "  mov.u32 %r6, %ctaid.z; mov.u32 %r7, %ctaid.y;\n"
    "  mov.u32 %r8, %ctaid.x; mov.u32 %r9, %ntid.x; mov.u32 %r10, %tid.x;\n"
    "  mad.lo.s32 %r10, %r8, %r9, %r10;\n"
    "  mul.lo.s32 %r11, %r2, %r3;\n"
    "  setp.ge.s32 %p0, %r6, %r0; setp.ge.s32 %p1, %r7, %r1; or.pred %p0, %p0, %p1;\n"
    "  setp.ge.s32 %p2, %r10, %r11; or.pred %p0, %p0, %p2; @%p0 bra L_END;\n"
    "  cvt.u64.s32 %rd2, %r6; cvt.u64.s32 %rd3, %r1; cvt.u64.s32 %rd4, %r7;\n"
    "  cvt.u64.s32 %rd5, %r11; cvt.u64.s32 %rd6, %r10;\n"
    "  mul.lo.s32 %r8, %r4, %r3; mad.lo.s32 %r9, %r6, %r2, %r5; mul.lo.s32 %r9, %r9, %r3;\n"
    "  cvt.u64.s32 %rd9, %r8; cvt.u64.s32 %rd10, %r9;\n"
    "  mad.lo.u64 %rd11, %rd4, %rd9, %rd10; add.u64 %rd11, %rd11, %rd6;\n"
    "  shl.b64 %rd11, %rd11, 1; add.u64 %rd11, %rd0, %rd11; ld.global.u16 %hu0, [%rd11];\n"
    "  mad.lo.u64 %rd7, %rd2, %rd3, %rd4; mad.lo.u64 %rd7, %rd7, %rd5, %rd6;\n"
    "  shl.b64 %rd7, %rd7, 1; add.u64 %rd8, %rd1, %rd7;\n"
    "  setp.eq.f32 %p0, %f1, 0f3f800000; @%p0 bra L_RAW;\n"
    "  cvt.u32.u16 %u0, %hu0; shl.b32 %u1, %u0, 16; mov.b32 %f0, %u1;\n"
    "  mul.rn.f32 %f0, %f0, %f1; cvt.rn.bf16.f32 %hb0, %f0; st.global.u16 [%rd8], %hb0; bra L_END;\n"
    "L_RAW:\n"
    "  st.global.u16 [%rd8], %hu0;\n"
    "L_END: ret;\n"
    "}\n";

/* -------------------------------------------------------------------------
 * Lazy State Init, Scratch Buffer Management & Teardown
 * ------------------------------------------------------------------------- */

static void rt_cuda_interact_bmm_teardown(void *vst) {
    RtState *st = (RtState *)vst;
    if (!st || !st->cu.interact_bmm) return;
    RtInteractBmmState *bs = (RtInteractBmmState *)st->cu.interact_bmm;
    bool dev_free_ok = st->cu.loaded && st->cu.cuMemFree_v2 && !st->cu.is_capturing && !st->cu.capture_stuck;
    if (bs->scratch_ptr) {
        if (dev_free_ok) (void)st->cu.cuMemFree_v2(bs->scratch_ptr);
        bs->scratch_ptr = 0;
        bs->scratch_bytes = 0;
    }
    for (int i = 0; i < bs->n_retired; ++i) {
        if (bs->retired_ptrs[i]) {
            if (dev_free_ok) (void)st->cu.cuMemFree_v2(bs->retired_ptrs[i]);
            bs->retired_ptrs[i] = 0;
        }
    }
    bs->n_retired = 0;
    for (int i = 0; i < bs->n_gws; ++i) {
        if (bs->gws[i].ptr && dev_free_ok) (void)st->cu.cuMemFree_v2(bs->gws[i].ptr);
        bs->gws[i].ptr = 0;
    }
    bs->n_gws = 0;
    for (int i = 0; i < bs->n_gretired; ++i) {
        if (bs->gretired[i] && dev_free_ok) (void)st->cu.cuMemFree_v2(bs->gretired[i]);
        bs->gretired[i] = 0;
    }
    bs->n_gretired = 0;
    bool cap_blocked = st->cu.is_capturing || st->cu.capture_stuck;
    if (bs->scratch_ev) {
        if (st->cu.loaded && !cap_blocked && st->cu.cuEventDestroy_v2) {
            (void)st->cu.cuEventDestroy_v2(bs->scratch_ev);
        } else if (cap_blocked) {
            (void)rt_cublas_defer_stuck_handle((void *)bs->scratch_ev);
        }
    }
    bs->scratch_ev = NULL;
    if (bs->mod) {
        if (st->cu.loaded && !cap_blocked && st->cu.cuModuleUnload) {
            (void)st->cu.cuModuleUnload(bs->mod);
        } else if (cap_blocked) {
            (void)rt_cublas_defer_stuck_handle((void *)bs->mod);
        }
        bs->mod = NULL;
    }
    free(bs);
    st->cu.interact_bmm = NULL;
    st->cu.interact_bmm_teardown = NULL;
}

static RtInteractBmmState *rt_cuda_interact_bmm_ensure(RtState *st,
                                                       char *errcode, char *errbuf, size_t errsz) {
    if (!st || !st->is_cuda || !st->cu.loaded) {
        if (errcode) strcpy(errcode, "ERR_NO_CUDA");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "CUDA not initialized");
        return NULL;
    }
    if (st->cu.interact_bmm) return (RtInteractBmmState *)st->cu.interact_bmm;
    if (st->cu.is_capturing) {
        if (errcode) strcpy(errcode, "ERR_CUDA");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "cannot load interact_bmm PTX during CUDA Graph capture");
        return NULL;
    }
    RtInteractBmmState *bs = (RtInteractBmmState *)calloc(1, sizeof(RtInteractBmmState));
    if (!bs) {
        if (errcode) strcpy(errcode, "ERR_OOM");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "OOM allocating interact_bmm state");
        return NULL;
    }
    CUresult r = st->cu.cuModuleLoadDataEx(&bs->mod, RT_CUDA_INTERACT_BMM_PTX, 0, NULL, NULL);
    if (r != CUDA_SUCCESS) {
        free(bs);
        if (errcode) strcpy(errcode, "ERR_CUDA");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "interact_bmm cuModuleLoadData failed: %d", r);
        return NULL;
    }
    bool ok = true;
    ok = ok && (st->cu.cuModuleGetFunction(&bs->fn_triu_pack_f32, bs->mod, "alien_bmm_triu_pack_f32") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&bs->fn_triu_pack_bf16, bs->mod, "alien_bmm_triu_pack_bf16") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&bs->fn_triu_unpack_sym_f32, bs->mod, "alien_bmm_triu_unpack_sym_f32") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&bs->fn_triu_unpack_sym_bf16, bs->mod, "alien_bmm_triu_unpack_sym_bf16") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&bs->fn_add_dense_skip_f32, bs->mod, "alien_bmm_add_dense_skip_f32") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&bs->fn_add_dense_skip_bf16, bs->mod, "alien_bmm_add_dense_skip_bf16") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&bs->fn_copy_2d_slice_scaled_f32, bs->mod, "alien_copy_2d_slice_scaled_f32") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&bs->fn_copy_2d_slice_scaled_bf16, bs->mod, "alien_copy_2d_slice_scaled_bf16") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&bs->fn_sharded_unpack_f32, bs->mod, "alien_sharded_unpack_f32") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&bs->fn_sharded_unpack_bf16, bs->mod, "alien_sharded_unpack_bf16") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&bs->fn_sharded_pack_scaled_f32, bs->mod, "alien_sharded_pack_scaled_f32") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&bs->fn_sharded_pack_scaled_bf16, bs->mod, "alien_sharded_pack_scaled_bf16") == CUDA_SUCCESS);
    if (!ok) {
        (void)st->cu.cuModuleUnload(bs->mod);
        free(bs);
        if (errcode) strcpy(errcode, "ERR_CUDA");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "interact_bmm cuModuleGetFunction failed");
        return NULL;
    }
    st->cu.interact_bmm = bs;
    st->cu.interact_bmm_teardown = rt_cuda_interact_bmm_teardown;
    return bs;
}

static bool rt_cuda_interact_bmm_has_live_graphs(const RtState *st) {
    for (int i = 0; i < RT_MAX_CGRAPHS; ++i) {
        if (st->cgraphs[i].in_use) return true;
    }
    return false;
}

/* Frees retired scratch buffers once no CUDA Graph can still reference them (legacy cuMemFree
 * synchronizes pending uses of its allocation). */
static void rt_cuda_interact_bmm_reclaim(RtState *st, RtInteractBmmState *bs) {
    if (bs->n_retired == 0 || st->cu.is_capturing || rt_cuda_interact_bmm_has_live_graphs(st)) return;
    for (int i = 0; i < bs->n_retired; ++i) {
        if (bs->retired_ptrs[i]) (void)rt_cuda_free_quiesced(st, bs->retired_ptrs[i]);
        bs->retired_ptrs[i] = 0;
    }
    bs->n_retired = 0;
}

/* Frees graph scratch no live CUDA Graph can replay into any more: retired buffers, and the buffer of any
 * capture stream (live or destroyed) whose graphs are all gone; the next capture there allocates again.
 * Outside capture only; cuMemFree waits for replays still queued on the buffer. */
static void rt_cuda_interact_bmm_reclaim_graph(RtState *st, RtInteractBmmState *bs) {
    if (st->cu.is_capturing) return;
    for (int i = 0; i < bs->n_gretired;) {
        if (bs->gretired[i] && rt_cgraph_uses_live(st, bs->gretired_uses[i])) {
            ++i;
            continue;
        }
        if (bs->gretired[i]) (void)rt_cuda_free_quiesced(st, bs->gretired[i]);
        bs->gretired[i] = bs->gretired[bs->n_gretired - 1];
        bs->gretired_uses[i] = bs->gretired_uses[bs->n_gretired - 1];
        bs->gretired[--bs->n_gretired] = 0;
    }
    for (int i = 0; i < bs->n_gws; ++i) {
        if (!bs->gws[i].ptr || rt_cgraph_uses_live(st, bs->gws[i].uses)) continue;
        (void)rt_cuda_free_quiesced(st, bs->gws[i].ptr);
        bs->gws[i].ptr = 0;
        bs->gws[i].bytes = 0;
        bs->gws[i].uses = (RtGraphUses){0, 0};
        bs->gws[i].stream = NULL;
    }
}

/* Scratch for one captured BMM op: the capture stream's graph scratch, grown in relaxed capture mode when it
 * is missing or too small. A replaced buffer is retired (the current capture or a live graph may still use
 * it) and freed by rt_cuda_interact_bmm_reclaim_graph once those graphs are gone. Graphs captured on one
 * stream share its graph scratch, like every engine's per-capture-stream workspace. */
static bool rt_cuda_interact_bmm_graph_scratch(RtState *st, RtInteractBmmState *bs, size_t need_bytes,
                                               CUdeviceptr *out, char *errcode, char *errbuf, size_t errsz) {
    int e = 0;
    while (e < bs->n_gws && (!bs->gws[e].ptr || bs->gws[e].stream != st->cu.stream)) ++e;
    if (e < bs->n_gws && bs->gws[e].bytes >= need_bytes) {
        rt_cgraph_note_use(st, &bs->gws[e].uses);
        *out = bs->gws[e].ptr;
        return true;
    }
    if (e < bs->n_gws && bs->n_gretired >= RT_INTERACT_BMM_MAX_RETIRED) {
        if (errcode) strcpy(errcode, "ERR_OOM");
        if (errbuf && errsz > 0)
            snprintf(errbuf, errsz, "interact_bmm graph scratch grew %d times while CUDA graphs are live: free the "
                     "graphs or capture the largest size first", RT_INTERACT_BMM_MAX_RETIRED);
        return false;
    }
    if (e == bs->n_gws) {
        e = 0;
        while (e < bs->n_gws && bs->gws[e].ptr) ++e;
        if (e == bs->n_gws && bs->n_gws >= RT_INTERACT_BMM_MAX_GRAPH_WS) {
            if (errcode) strcpy(errcode, "ERR_OOM");
            if (errbuf && errsz > 0)
                snprintf(errbuf, errsz, "interact_bmm captured on too many streams with live graphs (max %d)",
                         RT_INTERACT_BMM_MAX_GRAPH_WS);
            return false;
        }
    }
    size_t alloc = 0;
    CUdeviceptr ptr = 0;
    if (bs->scratch_ptr && bs->scratch_bytes >= need_bytes) {
        /* Promote the prepared eager scratch instead of allocating inside the capture, so an INTERACT_BMM_PREPARE'd
         * capture still allocates nothing (C4 review R2). It is idle: CGRAPH_BEGIN synchronized every stream,
         * STREAM_SET is refused while capturing, and no graph bakes in the eager scratch. The next eager BMM
         * allocates a fresh eager scratch outside the capture. */
        ptr = bs->scratch_ptr;
        alloc = bs->scratch_bytes;
        bs->scratch_ptr = 0;
        bs->scratch_bytes = 0;
        bs->scratch_ev_live = false;
    } else {
        alloc = (size_t)1 << 20;
        while (alloc < need_bytes && alloc <= SIZE_MAX / 2u) alloc *= 2u;
        if (alloc < need_bytes) alloc = need_bytes;
        CUresult r = rt_cuda_mem_alloc_cap_safe(st, &ptr, alloc);
        if (!st->poisoned && (r != CUDA_SUCCESS || !ptr) && alloc != need_bytes) {
            alloc = (need_bytes + 255u) & ~(size_t)255u;
            if (alloc < need_bytes) alloc = need_bytes;
            ptr = 0;
            r = rt_cuda_mem_alloc_cap_safe(st, &ptr, alloc);
        }
        if (r != CUDA_SUCCESS || !ptr) {
            if (errcode) strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_OOM");
            if (errbuf && errsz > 0)
                snprintf(errbuf, errsz, "interact_bmm graph scratch alloc (%zu bytes) failed: %d", alloc, r);
            return false;
        }
    }
    if (e == bs->n_gws) bs->n_gws++;
    if (bs->gws[e].ptr) {
        bs->gretired_uses[bs->n_gretired] = bs->gws[e].uses;
        bs->gretired[bs->n_gretired++] = bs->gws[e].ptr;
    }
    bs->gws[e].stream = st->cu.stream;
    bs->gws[e].ptr = ptr;
    bs->gws[e].bytes = alloc;
    bs->gws[e].uses = (RtGraphUses){0, 0};
    rt_cgraph_note_use(st, &bs->gws[e].uses);
    *out = ptr;
    return true;
}

static bool rt_cuda_interact_bmm_ensure_scratch(RtState *st, RtInteractBmmState *bs, size_t need_bytes,
                                                char *errcode, char *errbuf, size_t errsz) {
    rt_cuda_interact_bmm_reclaim(st, bs);
    rt_cuda_interact_bmm_reclaim_graph(st, bs);
    if (need_bytes == 0) return true;
    if (bs->scratch_bytes >= need_bytes && bs->scratch_ptr != 0) return true;
    if (st->cu.is_capturing) {
        if (errcode) strcpy(errcode, "ERR_CUDA");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "interact_bmm scratch too small during capture");
        return false;
    }
    size_t alloc_bytes = (need_bytes + 255ULL) & ~255ULL;
    if (alloc_bytes < need_bytes) {
        if (errcode) strcpy(errcode, "ERR_OOM");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "interact_bmm scratch size overflow");
        return false;
    }
    CUdeviceptr ptr = 0;
    CUresult r = st->cu.cuMemAlloc_v2(&ptr, alloc_bytes);
    if (r != CUDA_SUCCESS || ptr == 0) {
        if (errcode) strcpy(errcode, "ERR_OOM");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "interact_bmm scratch alloc (%zu bytes) failed: %d", alloc_bytes, r);
        return false;
    }
    if (bs->scratch_ptr != 0) {
        if (rt_cuda_interact_bmm_has_live_graphs(st)) {
            /* Keep old scratch alive while captured CUDA Graphs may still reference it. With the retire
             * list full, refuse to grow rather than free memory a live graph may replay into. */
            if (bs->n_retired >= RT_INTERACT_BMM_MAX_RETIRED) {
                (void)rt_cuda_free_quiesced(st, ptr);
                if (errcode) strcpy(errcode, "ERR_OOM");
                if (errbuf && errsz > 0)
                    snprintf(errbuf, errsz, "interact_bmm scratch grew %d times while CUDA graphs are live: free the "
                             "graphs or INTERACT_BMM_PREPARE the largest size before capturing", RT_INTERACT_BMM_MAX_RETIRED);
                return false;
            }
            bs->retired_ptrs[bs->n_retired++] = bs->scratch_ptr;
        } else {
            if (rt_cuda_sync_quiesced(st) != CUDA_SUCCESS) {
                (void)rt_cuda_free_quiesced(st, ptr);
                if (errcode) strcpy(errcode, "ERR_CUDA");
                if (errbuf && errsz > 0) snprintf(errbuf, errsz, "stream sync failed before resizing interact_bmm scratch");
                return false;
            }
            (void)rt_cuda_free_quiesced(st, bs->scratch_ptr);
        }
    }
    bs->scratch_ptr = ptr;
    bs->scratch_bytes = alloc_bytes;
    return true;
}

/* Bytes a captured BMM op can use without allocating inside the capture: the capture stream's graph scratch, or
 * the prepared eager scratch it would be promoted from (C4 review R2). DLRM_INTERACT_* routes on this. */
static size_t rt_cuda_interact_bmm_capture_room(const RtState *st, const RtInteractBmmState *bs) {
    if (!bs) return 0;
    size_t room = bs->scratch_ptr ? bs->scratch_bytes : 0;
    for (int e = 0; e < bs->n_gws; ++e)
        if (bs->gws[e].ptr && bs->gws[e].stream == st->cu.stream && bs->gws[e].bytes > room) room = bs->gws[e].bytes;
    return room;
}

/* Scratch of one BMM op: the capture stream's graph scratch while capturing (C4 X-4), else the eager scratch. */
static bool rt_cuda_interact_bmm_op_scratch(RtState *st, RtInteractBmmState *bs, size_t need_bytes, CUdeviceptr *out,
                                            char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.is_capturing) return rt_cuda_interact_bmm_graph_scratch(st, bs, need_bytes, out, errcode, errbuf, errsz);
    if (!rt_cuda_interact_bmm_ensure_scratch(st, bs, need_bytes, errcode, errbuf, errsz)) return false;
    *out = bs->scratch_ptr;
    return true;
}

/* Pre-stage PTX module and a default scratch buffer before CGRAPH_BEGIN so BMM
 * interaction can run inside CUDA Graph capture with zero capture-time allocs. */
static inline void rt_cuda_interact_bmm_prepare_capture(RtState *st) {
    if (!st || !st->is_cuda || !st->cu.loaded || st->cu.is_capturing || st->cu.is_mock) return;
    char ec[64] = {0}, eb[256] = {0};
    RtInteractBmmState *bs = rt_cuda_interact_bmm_ensure(st, ec, eb, sizeof(eb));
    if (!bs) return;
    rt_cuda_interact_bmm_reclaim_graph(st, bs); /* graph scratch of graphs freed since (C4 X-4) */
    if (bs->scratch_bytes == 0 && st->cublas.loaded) {
        (void)rt_cuda_interact_bmm_ensure_scratch(st, bs, RT_INTERACT_BMM_DEFAULT_SCRATCH_BYTES, ec, eb, sizeof(eb));
    }
}

/* Orders this stream's use of the shared scratch after the last eager use on another stream. Captured
 * uses are ordered by their graph's replay stream (replaying a BMM graph concurrently with eager BMM work
 * on another stream is unsupported, like every engine-owned workspace). */
static bool rt_cuda_interact_bmm_scratch_acquire(RtState *st, RtInteractBmmState *bs,
                                                 char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.is_capturing || !bs->scratch_ev_live || bs->scratch_stream == st->cu.stream) return true;
    CUresult r = st->cu.cuStreamWaitEvent ? st->cu.cuStreamWaitEvent(st->cu.stream, bs->scratch_ev, 0)
                                          : (CUresult)801 /* CUDA_ERROR_NOT_SUPPORTED */;
    if (r != CUDA_SUCCESS) {
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "interact_bmm scratch cross-stream wait failed: %d", (int)r);
        return false;
    }
    return true;
}

/* Records the end of an eager scratch use on the current stream. Without a usable event the use is
 * completed on the host instead, so no other stream can overlap it. */
static void rt_cuda_interact_bmm_scratch_release(RtState *st, RtInteractBmmState *bs) {
    if (st->cu.is_capturing) return;
    if (!bs->scratch_ev && (!st->cu.cuEventCreate ||
                            st->cu.cuEventCreate(&bs->scratch_ev, 2u /* CU_EVENT_DISABLE_TIMING */) != CUDA_SUCCESS)) {
        bs->scratch_ev = NULL;
    }
    if (bs->scratch_ev && st->cu.cuEventRecord && st->cu.cuEventRecord(bs->scratch_ev, st->cu.stream) == CUDA_SUCCESS) {
        bs->scratch_stream = st->cu.stream;
        bs->scratch_ev_live = true;
        return;
    }
    bs->scratch_ev_live = false;
    (void)rt_cuda_sync(st);
}

/* -------------------------------------------------------------------------
 * BMM-Backed DLRM Interaction Forward & Backward (f32 and bf16)
 * ------------------------------------------------------------------------- */

static bool rt_interact_bmm_fwd(RtState *st, RtDtype dt,
                                RtSlot *all_f, RtSlot *pair_i, RtSlot *pair_j, RtSlot *out,
                                int32_t B, int32_t F, int32_t D, int32_t P,
                                char *errcode, char *errbuf, size_t errsz) {
    if (!st || !st->is_cuda || !st->cu.loaded || !st->cublas.loaded || !st->cublas.cublasGemmStridedBatchedEx) {
        strcpy(errcode, "ERR_NO_CUDA");
        snprintf(errbuf, errsz, "cublasGemmStridedBatchedEx not available");
        return false;
    }
    if (dt != DT_F32 && dt != DT_BF16) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "interact_bmm supports f32 or bf16");
        return false;
    }
    if (B <= 0 || F <= 0 || D <= 0 || P < 0 || (int64_t)F * D > INT32_MAX || (int64_t)D + P > INT32_MAX) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "bad INTERACT_BMM_FWD dims");
        return false;
    }
    if (!all_f || !pair_i || !pair_j || !out ||
        !all_f->is_cuda || !pair_i->is_cuda || !pair_j->is_cuda || !out->is_cuda ||
        all_f->dtype != dt || out->dtype != dt || pair_i->dtype != DT_I32 || pair_j->dtype != DT_I32 ||
        all_f->numel < (int64_t)B * (int64_t)F * (int64_t)D ||
        pair_i->numel < (int64_t)P || pair_j->numel < (int64_t)P ||
        out->numel < (int64_t)B * ((int64_t)D + (int64_t)P) || out == all_f) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "bad INTERACT_BMM_FWD slots (out must not alias all_f)");
        return false;
    }
    RtInteractBmmState *bs = rt_cuda_interact_bmm_ensure(st, errcode, errbuf, errsz);
    if (!bs) return false;

    size_t elem_bytes = (dt == DT_F32) ? 4u : 2u;
    uint64_t dots_elems = (uint64_t)B * (uint64_t)F * (uint64_t)F;
    size_t need_bytes = 0;
    if (__builtin_mul_overflow((size_t)dots_elems, elem_bytes, &need_bytes)) {
        strcpy(errcode, "ERR_OOM");
        snprintf(errbuf, errsz, "interact_bmm scratch size overflow");
        return false;
    }
    CUdeviceptr scratch = 0;
    if (!rt_cuda_interact_bmm_op_scratch(st, bs, need_bytes, &scratch, errcode, errbuf, errsz)) return false;
    if (!rt_cuda_interact_bmm_scratch_acquire(st, bs, errcode, errbuf, errsz)) return false;
    bool ok = false;

    /* 1. Batched GEMM: dots[b, F, F] = all_f[b, F, D] @ all_f[b, F, D]^T
     * Column-major view: X_col is D x F (ld = D); C_col[F, F] = X_col^T @ X_col. */
    float alpha = 1.0f, beta = 0.0f;
    long long int strideX = (long long int)F * (long long int)D;
    long long int strideC = (long long int)F * (long long int)F;
    cublasStatus_t status;
    if (dt == DT_F32) {
        status = st->cublas.cublasGemmStridedBatchedEx(
            st->cublas.handle,
            CUBLAS_OP_T, CUBLAS_OP_N,
            F, F, D,
            &alpha,
            (const void *)(uintptr_t)all_f->dev_ptr, CUDA_R_32F, D, strideX,
            (const void *)(uintptr_t)all_f->dev_ptr, CUDA_R_32F, D, strideX,
            &beta,
            (void *)(uintptr_t)scratch, CUDA_R_32F, F, strideC,
            B,
            CUBLAS_COMPUTE_32F_PEDANTIC,
            CUBLAS_GEMM_DEFAULT);
    } else {
        if (st->cublas.cublasSetMathMode) {
            (void)st->cublas.cublasSetMathMode(st->cublas.handle, CUBLAS_DEFAULT_MATH);
        }
        status = st->cublas.cublasGemmStridedBatchedEx(
            st->cublas.handle,
            CUBLAS_OP_T, CUBLAS_OP_N,
            F, F, D,
            &alpha,
            (const void *)(uintptr_t)all_f->dev_ptr, CUDA_R_16BF, D, strideX,
            (const void *)(uintptr_t)all_f->dev_ptr, CUDA_R_16BF, D, strideX,
            &beta,
            (void *)(uintptr_t)scratch, CUDA_R_16BF, F, strideC,
            B,
            CUBLAS_COMPUTE_32F,
            CUBLAS_GEMM_DEFAULT_TENSOR_OP);
        if (st->cublas.cublasSetMathMode) {
            (void)st->cublas.cublasSetMathMode(st->cublas.handle, CUBLAS_PEDANTIC_MATH);
        }
    }
    if (status != CUBLAS_STATUS_SUCCESS) {
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "interact_bmm fwd cublasGemmStridedBatchedEx failed: %d", status);
        goto fwd_done;
    }
    st->cublas_calls++;

    /* 2. Coalesced triu_pack: out[b, 0..D) = all_f[b, 0, :], out[b, D+p] = dots[b, pair_i[p], pair_j[p]] */
    CUfunction fn_pack = (dt == DT_F32) ? bs->fn_triu_pack_f32 : bs->fn_triu_pack_bf16;
    unsigned int gx = (unsigned int)(((int64_t)D + (int64_t)P + 255) / 256);
    for (int32_t b0 = 0; b0 < B; b0 += 65535) {
        int32_t nb = (B - b0 < 65535) ? (B - b0) : 65535;
        CUdeviceptr pd = scratch + (CUdeviceptr)((uint64_t)b0 * (uint64_t)F * (uint64_t)F * elem_bytes);
        CUdeviceptr pa = all_f->dev_ptr + (CUdeviceptr)((uint64_t)b0 * (uint64_t)F * (uint64_t)D * elem_bytes);
        CUdeviceptr ppi = pair_i->dev_ptr;
        CUdeviceptr ppj = pair_j->dev_ptr;
        CUdeviceptr po = out->dev_ptr + (CUdeviceptr)((uint64_t)b0 * (uint64_t)(D + P) * elem_bytes);
        void *params[9] = { &pd, &pa, &ppi, &ppj, &po, &nb, &F, &D, &P };
        CUresult r = st->cu.cuLaunchKernel(fn_pack, gx, (unsigned int)nb, 1u,
                                           256u, 1u, 1u, 0, st->cu.stream, params, NULL);
        if (r != CUDA_SUCCESS) {
            strcpy(errcode, "ERR_CUDA");
            snprintf(errbuf, errsz, "interact_bmm triu_pack failed: %d", r);
            goto fwd_done;
        }
        st->cuda_launches++;
    }
    ok = true;
fwd_done:
    rt_cuda_interact_bmm_scratch_release(st, bs);
    return ok;
}

static bool rt_interact_bmm_bwd(RtState *st, RtDtype dt,
                                RtSlot *all_f, RtSlot *dout, RtSlot *d_all_f,
                                int32_t B, int32_t F, int32_t D, int32_t P,
                                char *errcode, char *errbuf, size_t errsz) {
    if (!st || !st->is_cuda || !st->cu.loaded || !st->cublas.loaded || !st->cublas.cublasGemmStridedBatchedEx) {
        strcpy(errcode, "ERR_NO_CUDA");
        snprintf(errbuf, errsz, "cublasGemmStridedBatchedEx not available");
        return false;
    }
    if (dt != DT_F32 && dt != DT_BF16) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "interact_bmm supports f32 or bf16");
        return false;
    }
    if (B <= 0 || F <= 0 || F > 46340 || D <= 0 || P < 0 ||
        (int64_t)P < (int64_t)F * (F - 1) / 2 || (int64_t)F * D > INT32_MAX || (int64_t)D + P > INT32_MAX) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "bad INTERACT_BMM_BWD dims");
        return false;
    }
    if (!all_f || !dout || !d_all_f ||
        !all_f->is_cuda || !dout->is_cuda || !d_all_f->is_cuda ||
        all_f->dtype != dt || dout->dtype != dt || d_all_f->dtype != dt ||
        all_f->numel < (int64_t)B * (int64_t)F * (int64_t)D ||
        d_all_f->numel < (int64_t)B * (int64_t)F * (int64_t)D ||
        dout->numel < (int64_t)B * ((int64_t)D + (int64_t)P) || d_all_f == all_f || d_all_f == dout) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "bad INTERACT_BMM_BWD slots (d_all_f must not alias all_f or dout)");
        return false;
    }
    RtInteractBmmState *bs = rt_cuda_interact_bmm_ensure(st, errcode, errbuf, errsz);
    if (!bs) return false;

    size_t elem_bytes = (dt == DT_F32) ? 4u : 2u;
    uint64_t s_elems = (uint64_t)B * (uint64_t)F * (uint64_t)F;
    size_t need_bytes = 0;
    if (__builtin_mul_overflow((size_t)s_elems, elem_bytes, &need_bytes)) {
        strcpy(errcode, "ERR_OOM");
        snprintf(errbuf, errsz, "interact_bmm scratch size overflow");
        return false;
    }
    CUdeviceptr scratch = 0;
    if (!rt_cuda_interact_bmm_op_scratch(st, bs, need_bytes, &scratch, errcode, errbuf, errsz)) return false;
    if (!rt_cuda_interact_bmm_scratch_acquire(st, bs, errcode, errbuf, errsz)) return false;
    bool ok = false;

    /* 1. Build symmetric S[B, F, F] from upper-triangular dout[B, D..D+P) */
    CUfunction fn_unpack = (dt == DT_F32) ? bs->fn_triu_unpack_sym_f32 : bs->fn_triu_unpack_sym_bf16;
    unsigned int bx_u = (F <= 64) ? 64u : ((F <= 128) ? 128u : 256u);
    for (int32_t b0 = 0; b0 < B; b0 += 65535) {
        int32_t nb = (B - b0 < 65535) ? (B - b0) : 65535;
        CUdeviceptr pdo = dout->dev_ptr + (CUdeviceptr)((uint64_t)b0 * (uint64_t)(D + P) * elem_bytes);
        CUdeviceptr ps = scratch + (CUdeviceptr)((uint64_t)b0 * (uint64_t)F * (uint64_t)F * elem_bytes);
        void *params[6] = { &pdo, &ps, &nb, &F, &D, &P };
        CUresult r = st->cu.cuLaunchKernel(fn_unpack, (unsigned int)F, (unsigned int)nb, 1u,
                                           bx_u, 1u, 1u, 0, st->cu.stream, params, NULL);
        if (r != CUDA_SUCCESS) {
            strcpy(errcode, "ERR_CUDA");
            snprintf(errbuf, errsz, "interact_bmm triu_unpack_sym failed: %d", r);
            goto bwd_done;
        }
        st->cuda_launches++;
    }

    /* 2. Batched GEMM: d_all_f[b, F, D] = S[b, F, F] @ all_f[b, F, D]
     * Column-major view: C_col[D, F] = all_f_col[D, F] @ S_col[F, F]. */
    float alpha = 1.0f, beta = 0.0f;
    long long int strideX = (long long int)F * (long long int)D;
    long long int strideS = (long long int)F * (long long int)F;
    cublasStatus_t status;
    if (dt == DT_F32) {
        status = st->cublas.cublasGemmStridedBatchedEx(
            st->cublas.handle,
            CUBLAS_OP_N, CUBLAS_OP_N,
            D, F, F,
            &alpha,
            (const void *)(uintptr_t)all_f->dev_ptr, CUDA_R_32F, D, strideX,
            (const void *)(uintptr_t)scratch, CUDA_R_32F, F, strideS,
            &beta,
            (void *)(uintptr_t)d_all_f->dev_ptr, CUDA_R_32F, D, strideX,
            B,
            CUBLAS_COMPUTE_32F_PEDANTIC,
            CUBLAS_GEMM_DEFAULT);
    } else {
        if (st->cublas.cublasSetMathMode) {
            (void)st->cublas.cublasSetMathMode(st->cublas.handle, CUBLAS_DEFAULT_MATH);
        }
        status = st->cublas.cublasGemmStridedBatchedEx(
            st->cublas.handle,
            CUBLAS_OP_N, CUBLAS_OP_N,
            D, F, F,
            &alpha,
            (const void *)(uintptr_t)all_f->dev_ptr, CUDA_R_16BF, D, strideX,
            (const void *)(uintptr_t)scratch, CUDA_R_16BF, F, strideS,
            &beta,
            (void *)(uintptr_t)d_all_f->dev_ptr, CUDA_R_16BF, D, strideX,
            B,
            CUBLAS_COMPUTE_32F,
            CUBLAS_GEMM_DEFAULT_TENSOR_OP);
        if (st->cublas.cublasSetMathMode) {
            (void)st->cublas.cublasSetMathMode(st->cublas.handle, CUBLAS_PEDANTIC_MATH);
        }
    }
    if (status != CUBLAS_STATUS_SUCCESS) {
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "interact_bmm bwd cublasGemmStridedBatchedEx failed: %d", status);
        goto bwd_done;
    }
    st->cublas_calls++;
    /* The dense-skip pass below reads no scratch: the scratch use ends with the GEMM. */
    rt_cuda_interact_bmm_scratch_release(st, bs);

    /* 3. Add dense skip gradient: d_all_f[b, 0, d] += dout[b, d] */
    CUfunction fn_skip = (dt == DT_F32) ? bs->fn_add_dense_skip_f32 : bs->fn_add_dense_skip_bf16;
    unsigned int bx_s = (D <= 64) ? 64u : ((D <= 128) ? 128u : 256u);
    unsigned int gx_s = (unsigned int)(((int64_t)D + (int64_t)bx_s - 1) / (int64_t)bx_s);
    for (int32_t b0 = 0; b0 < B; b0 += 65535) {
        int32_t nb = (B - b0 < 65535) ? (B - b0) : 65535;
        CUdeviceptr pdo = dout->dev_ptr + (CUdeviceptr)((uint64_t)b0 * (uint64_t)(D + P) * elem_bytes);
        CUdeviceptr pdaf = d_all_f->dev_ptr + (CUdeviceptr)((uint64_t)b0 * (uint64_t)F * (uint64_t)D * elem_bytes);
        void *params[6] = { &pdo, &pdaf, &nb, &F, &D, &P };
        CUresult r = st->cu.cuLaunchKernel(fn_skip, gx_s, (unsigned int)nb, 1u,
                                           bx_s, 1u, 1u, 0, st->cu.stream, params, NULL);
        if (r != CUDA_SUCCESS) {
            strcpy(errcode, "ERR_CUDA");
            snprintf(errbuf, errsz, "interact_bmm add_dense_skip failed: %d", r);
            return false;
        }
        st->cuda_launches++;
    }
    return true;
bwd_done:
    rt_cuda_interact_bmm_scratch_release(st, bs);
    return ok;
}

/* -------------------------------------------------------------------------
 * Async Non-Blocking Grouped NCCL AllToAll on Dedicated High-Priority Comm Stream
 * ------------------------------------------------------------------------- */

static bool rt_nccl_alltoall_async(RtState *st, int pg_id, uint64_t in_h, uint64_t out_h,
                                   int wait_eid, int done_eid,
                                   char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.is_capturing) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "NCCL_ALLTOALL_ASYNC is not allowed during CUDA Graph capture");
        return false;
    }
    RtCudaStreamsState *ss = rt_streams_ensure(st, errcode, errbuf, errsz);
    if (!ss) return false;
    RtDistGroup *pg = rt_dist_get_group(pg_id, errcode, errbuf, errsz);
    if (!pg) return false;
    if (!pg->is_nccl || !pg->nccl_comm || !g_nccl.loaded) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "NCCL_ALLTOALL_ASYNC requires an active nccl process group");
        return false;
    }
    rt_nccl_p2p_resolve(st);
    if (!g_nccl_p2p.ncclGroupStart || !g_nccl_p2p.ncclGroupEnd ||
        !g_nccl_p2p.ncclSend || !g_nccl_p2p.ncclRecv) {
        strcpy(errcode, "ERR_UNSUPPORTED");
        snprintf(errbuf, errsz, "NCCL P2P symbols unavailable for NCCL_ALLTOALL_ASYNC");
        return false;
    }
    if (!rt_streams_check_event_opt(ss, wait_eid, "wait", errcode, errbuf, errsz) ||
        !rt_streams_check_event_opt(ss, done_eid, "done", errcode, errbuf, errsz)) {
        return false;
    }
    RtSlot *in = rt_lookup_handle(st, in_h);
    RtSlot *out = rt_lookup_handle(st, out_h);
    if (!in || !out) {
        strcpy(errcode, "ERR_STALE_HANDLE");
        snprintf(errbuf, errsz, "stale handle in NCCL_ALLTOALL_ASYNC");
        return false;
    }
    if (!in->is_cuda || !out->is_cuda || in == out ||
        in->dtype != out->dtype || in->numel != out->numel) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "NCCL_ALLTOALL_ASYNC requires distinct matching CUDA slots");
        return false;
    }
    ncclDataType_t ndt = ncclFloat32;
    if (!rt_dtype_to_nccl(in->dtype, &ndt)) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "unsupported NCCL dtype in NCCL_ALLTOALL_ASYNC");
        return false;
    }
    int W = pg->world_size;
    int r = pg->rank;
    if (W <= 0 || (in->numel % (int64_t)W) != 0) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "NCCL_ALLTOALL_ASYNC requires numel divisible by world_size");
        return false;
    }
    /* persist-dist C5: the group's own comm lane (C2), like every other async collective: a deferred
     * schedule-audit record (C3), the lane launch mark before the first NCCL op, and a tracked submission,
     * so host waits on done_eid / the lane are comm-aware and bounded (C3 H3) and freed in/out blocks are
     * fenced until the lane passed them. */
    if (!rt_fx_audit_prepare(st, pg, errcode, errbuf, errsz)) return false;
    if (!rt_streams_ensure_lane(st, ss, pg_id, errcode, errbuf, errsz)) return false;
    RtCommLane *L = &ss->lanes[pg_id];
    if (!rt_streams_wait_event_on(st, ss, L->stream, wait_eid, errcode, errbuf, errsz)) return false;
    ss->comm_seq++;
    L->seq++;
    rt_streams_lane_mark(st, ss, pg_id);
    RtFxAuditRec ar = { pg_id, RT_FX_AUDIT_ASYNC + 5 /* all-to-all */, in->numel, (int32_t)in->dtype, 0, 0 };
    if (!rt_fx_audit_async(st, pg, L->stream, &ar, errcode, errbuf, errsz)) return false;

    int64_t chunk = in->numel / (int64_t)W;
    size_t cbytes = (size_t)chunk * rt_dtype_size(in->dtype);
    CUstream cstream = L->stream;
    if (cbytes > 0) {
        CUdeviceptr d = out->dev_ptr + cbytes * (size_t)r;
        CUdeviceptr s = in->dev_ptr + cbytes * (size_t)r;
        CUresult cr = (CUresult)1;
        if (st->cu.cuMemcpyDtoDAsync_v2) cr = st->cu.cuMemcpyDtoDAsync_v2(d, s, cbytes, cstream);
        if (cr != CUDA_SUCCESS) {
            strcpy(errcode, "ERR_CUDA");
            snprintf(errbuf, errsz, "NCCL_ALLTOALL_ASYNC self-copy failed: %d", (int)cr);
            return false;
        }
    }
    if (W > 1 && chunk > 0) {
        const uint8_t *sb = (const uint8_t *)(uintptr_t)in->dev_ptr;
        uint8_t *rb = (uint8_t *)(uintptr_t)out->dev_ptr;
        bool ok = (g_nccl_p2p.ncclGroupStart() == ncclSuccess);
        if (ok) {
            for (int k = 1; k < W; ++k) {
                int to = (r + k) % W;
                int from = (r - k + W) % W;
                if (g_nccl_p2p.ncclSend((const void *)(sb + cbytes * (size_t)to), (size_t)chunk, ndt, to,
                                        pg->nccl_comm, cstream) != ncclSuccess) ok = false;
                if (g_nccl_p2p.ncclRecv((void *)(rb + cbytes * (size_t)from), (size_t)chunk, ndt, from,
                                        pg->nccl_comm, cstream) != ncclSuccess) ok = false;
            }
            if (g_nccl_p2p.ncclGroupEnd() != ncclSuccess) ok = false;
        }
        if (!ok) {
            rt_nccl_abort_comm(pg);
            strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_DIST_NCCL");
            snprintf(errbuf, errsz, "NCCL_ALLTOALL_ASYNC grouped ncclSend/ncclRecv failed");
            return false;
        }
    }
    rt_streams_note_group_op(st, ss, pg_id);
    return rt_streams_record_done_on_lane(st, ss, pg_id, done_eid, errcode, errbuf, errsz);
}

/* -------------------------------------------------------------------------
 * Coalesced Scaled 2D Slice Copy & Fused AllToAll Sharded Pack/Unpack
 * ------------------------------------------------------------------------- */

static bool rt_interact_bmm_copy_2d_slice_scaled(RtState *st, RtDtype expect_dt,
                                                 RtSlot *src, RtSlot *dst,
                                                 int32_t B, int64_t ss, int64_t so,
                                                 int64_t ds, int64_t doff, int32_t w, float scale,
                                                 bool check_scale_alias,
                                                 char *errcode, char *errbuf, size_t errsz) {
    if (!src || !dst || !src->is_cuda || !dst->is_cuda ||
        src->dtype != expect_dt || dst->dtype != expect_dt || !isfinite(scale) ||
        B <= 0 || w <= 0 || ss < 0 || ds < 0 || so < 0 || doff < 0) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "bad COPY_2D_SLICE args");
        return false;
    }
    int64_t src_span = 0, dst_span = 0, src_end = 0, dst_end = 0;
    if (__builtin_mul_overflow((int64_t)(B - 1), ss, &src_span) ||
        __builtin_mul_overflow((int64_t)(B - 1), ds, &dst_span) ||
        __builtin_add_overflow(src_span, so, &src_end) ||
        __builtin_add_overflow(src_end, (int64_t)w, &src_end) ||
        __builtin_add_overflow(dst_span, doff, &dst_end) ||
        __builtin_add_overflow(dst_end, (int64_t)w, &dst_end) ||
        src_end > src->numel || dst_end > dst->numel ||
        (check_scale_alias && ((B > 1 && ds < w) || (src == dst && (ss != ds || so != doff))))) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "bad COPY_2D_SLICE bounds/aliasing");
        return false;
    }
    RtInteractBmmState *bs = rt_cuda_interact_bmm_ensure(st, errcode, errbuf, errsz);
    if (!bs) return false;
    CUfunction fn = (expect_dt == DT_F32) ? bs->fn_copy_2d_slice_scaled_f32 : bs->fn_copy_2d_slice_scaled_bf16;
    size_t elem_bytes = (expect_dt == DT_F32) ? 4u : 2u;
    unsigned int gx = (unsigned int)(((int64_t)w + 255) / 256);
    uint64_t uss = (uint64_t)ss, uds = (uint64_t)ds;
    for (int32_t b0 = 0; b0 < B; b0 += 65535) {
        int32_t nb = (B - b0 < 65535) ? (B - b0) : 65535;
        uint64_t uso = (uint64_t)so + (uint64_t)b0 * uss;
        uint64_t udo = (uint64_t)doff + (uint64_t)b0 * uds;
        CUdeviceptr p0 = src->dev_ptr, p1 = dst->dev_ptr;
        (void)elem_bytes;
        void *params[9] = { &p0, &p1, &nb, &uss, &uso, &uds, &udo, &w, &scale };
        CUresult r = st->cu.cuLaunchKernel(fn, gx, (unsigned int)nb, 1u,
                                           256u, 1u, 1u, 0, st->cu.stream, params, NULL);
        if (r != CUDA_SUCCESS) {
            strcpy(errcode, "ERR_CUDA");
            snprintf(errbuf, errsz, "COPY_2D_SLICE_SCALED failed: %d", r);
            return false;
        }
        st->cuda_launches++;
    }
    return true;
}

static bool rt_interact_bmm_sharded_xfer(RtState *st, bool is_pack,
                                         RtSlot *src, RtSlot *dst,
                                         int32_t W, int32_t B, int32_t Tloc, int32_t D,
                                         int32_t Ftot, int32_t foff, float scale,
                                         char *errcode, char *errbuf, size_t errsz) {
    if (!src || !dst || !src->is_cuda || !dst->is_cuda || src == dst ||
        src->dtype != dst->dtype || (src->dtype != DT_F32 && src->dtype != DT_BF16) ||
        !isfinite(scale) || W <= 0 || W > 65535 || B <= 0 || Tloc <= 0 || D <= 0 ||
        foff < 0 || (int64_t)foff + (int64_t)W * (int64_t)Tloc > (int64_t)Ftot ||
        (int64_t)Tloc * (int64_t)D > INT32_MAX || (int64_t)Ftot * (int64_t)D > INT32_MAX) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "bad SHARDED_%s args", is_pack ? "PACK_SCALED" : "UNPACK");
        return false;
    }
    int64_t n_sharded = (int64_t)W * (int64_t)B * (int64_t)Tloc * (int64_t)D;
    int64_t n_full = (int64_t)B * (int64_t)Ftot * (int64_t)D;
    if ((is_pack ? (src->numel < n_full || dst->numel < n_sharded)
                 : (src->numel < n_sharded || dst->numel < n_full))) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "SHARDED_%s buffer too small", is_pack ? "PACK_SCALED" : "UNPACK");
        return false;
    }
    RtInteractBmmState *bs = rt_cuda_interact_bmm_ensure(st, errcode, errbuf, errsz);
    if (!bs) return false;
    bool is_f32 = (src->dtype == DT_F32);
    CUfunction fn = is_pack
        ? (is_f32 ? bs->fn_sharded_pack_scaled_f32 : bs->fn_sharded_pack_scaled_bf16)
        : (is_f32 ? bs->fn_sharded_unpack_f32 : bs->fn_sharded_unpack_bf16);
    unsigned int gx = (unsigned int)(((int64_t)Tloc * (int64_t)D + 255) / 256);
    CUdeviceptr p0 = src->dev_ptr, p1 = dst->dev_ptr;
    if (B <= 65535) {
        void *params_pack[9] = { &p0, &p1, &W, &B, &Tloc, &D, &Ftot, &foff, &scale };
        void *params_unpack[8] = { &p0, &p1, &W, &B, &Tloc, &D, &Ftot, &foff };
        CUresult r = st->cu.cuLaunchKernel(fn, gx, (unsigned int)B, (unsigned int)W,
                                           256u, 1u, 1u, 0, st->cu.stream,
                                           is_pack ? params_pack : params_unpack, NULL);
        if (r != CUDA_SUCCESS) {
            strcpy(errcode, "ERR_CUDA");
            snprintf(errbuf, errsz, "SHARDED_%s failed: %d", is_pack ? "PACK_SCALED" : "UNPACK", r);
            return false;
        }
        st->cuda_launches++;
        return true;
    }
    /* Fallback for B > 65535: chunk over W ranks using copy_2d_slice_scaled */
    int32_t we = Tloc * D;
    int64_t full_stride = (int64_t)Ftot * (int64_t)D;
    for (int32_t k = 0; k < W; ++k) {
        int64_t sh_off = (int64_t)k * (int64_t)B * (int64_t)we;
        int64_t fl_off = ((int64_t)foff + (int64_t)k * (int64_t)Tloc) * (int64_t)D;
        bool ok = is_pack
            ? rt_interact_bmm_copy_2d_slice_scaled(st, src->dtype, src, dst, B, full_stride, fl_off, we, sh_off, we, scale, false, errcode, errbuf, errsz)
            : rt_interact_bmm_copy_2d_slice_scaled(st, src->dtype, src, dst, B, we, sh_off, full_stride, fl_off, we, 1.0f, false, errcode, errbuf, errsz);
        if (!ok) return false;
    }
    return true;
}

/* -------------------------------------------------------------------------
 * RPC Dispatcher: 1 = handled OK, -1 = handled ERROR, 0 = pass through
 * ------------------------------------------------------------------------- */

static int rt_cuda_interact_bmm_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                             char *payload, size_t payload_sz,
                                             char *errcode, char *errbuf, size_t errsz) {
    (void)payload_sz;
    payload[0] = '\0';

    if (strcmp(verb, "INTERACT_BMM_PREPARE") == 0) {
        int64_t bytes = 0;
        if (ntoks != 4 || !rt_parse_i64(toks[3], &bytes) || bytes < 0) {
            strcpy(errcode, "ERR_PARSE");
            snprintf(errbuf, errsz, "INTERACT_BMM_PREPARE expects non-negative bytes");
            return -1;
        }
        RtInteractBmmState *bs = rt_cuda_interact_bmm_ensure(st, errcode, errbuf, errsz);
        if (!bs) return -1;
        /* bytes == 0 only loads the module and reclaims scratch retired while graphs were live. */
        if (!rt_cuda_interact_bmm_ensure_scratch(st, bs, (size_t)bytes, errcode, errbuf, errsz)) {
            return -1;
        }
        return 1;
    }

    /* Auto-selected high-F BMM interaction (F > 48) for existing DLRM_INTERACT_* verbs */
    if (strcmp(verb, "DLRM_INTERACT_FWD") == 0 || strcmp(verb, "DLRM_INTERACT_FWD_BF16") == 0) {
        int B = 0, F = 0, D = 0, P = 0;
        if (ntoks != 11 || !rt_parse_int(toks[7], &B) || !rt_parse_int(toks[8], &F) ||
            !rt_parse_int(toks[9], &D) || !rt_parse_int(toks[10], &P)) {
            return 0; /* Let existing handler report parse error */
        }
        if (B <= 0 || F <= RT_INTERACT_BMM_MIN_F || D <= 0 || P < 0 ||
            !st->cublas.loaded || !st->cublas.cublasGemmStridedBatchedEx || st->cu.is_mock) {
            return 0; /* Keep scalar/smem kernel for F <= 48, invalid dims, or mock */
        }
        RtDtype dt = (strcmp(verb, "DLRM_INTERACT_FWD_BF16") == 0) ? DT_BF16 : DT_F32;
        size_t ff = 0, bff = 0, need = 0;
        if (__builtin_mul_overflow((size_t)F, (size_t)F, &ff) ||
            __builtin_mul_overflow((size_t)B, ff, &bff) ||
            __builtin_mul_overflow(bff, (dt == DT_F32 ? 4u : 2u), &need)) {
            return 0;
        }
        RtInteractBmmState *bs = (RtInteractBmmState *)st->cu.interact_bmm;
        if (st->cu.is_capturing && rt_cuda_interact_bmm_capture_room(st, bs) < need) {
            return 0; /* Safe fallback to scalar kernel if unprepared during capture */
        }
        return rt_interact_bmm_fwd(st, dt, rt_ext_slot(st, toks[3]), rt_ext_slot(st, toks[4]),
                                   rt_ext_slot(st, toks[5]), rt_ext_slot(st, toks[6]),
                                   B, F, D, P, errcode, errbuf, errsz) ? 1 : -1;
    }

    if (strcmp(verb, "DLRM_INTERACT_BWD") == 0 || strcmp(verb, "DLRM_INTERACT_BWD_BF16") == 0) {
        int B = 0, F = 0, D = 0, P = 0;
        if (ntoks != 10 || !rt_parse_int(toks[6], &B) || !rt_parse_int(toks[7], &F) ||
            !rt_parse_int(toks[8], &D) || !rt_parse_int(toks[9], &P)) {
            return 0;
        }
        if (B <= 0 || F <= RT_INTERACT_BMM_MIN_F || D <= 0 || P < 0 ||
            !st->cublas.loaded || !st->cublas.cublasGemmStridedBatchedEx || st->cu.is_mock) {
            return 0;
        }
        RtDtype dt = (strcmp(verb, "DLRM_INTERACT_BWD_BF16") == 0) ? DT_BF16 : DT_F32;
        size_t ff = 0, bff = 0, need = 0;
        if (__builtin_mul_overflow((size_t)F, (size_t)F, &ff) ||
            __builtin_mul_overflow((size_t)B, ff, &bff) ||
            __builtin_mul_overflow(bff, (dt == DT_F32 ? 4u : 2u), &need)) {
            return 0;
        }
        RtInteractBmmState *bs = (RtInteractBmmState *)st->cu.interact_bmm;
        if (st->cu.is_capturing && rt_cuda_interact_bmm_capture_room(st, bs) < need) {
            return 0;
        }
        return rt_interact_bmm_bwd(st, dt, rt_ext_slot(st, toks[3]), rt_ext_slot(st, toks[4]),
                                   rt_ext_slot(st, toks[5]), B, F, D, P, errcode, errbuf, errsz) ? 1 : -1;
    }

    /* Explicit BMM interaction verbs (force BMM path at any F >= 2 for parity testing) */
    if (strcmp(verb, "INTERACT_BMM_FWD") == 0 || strcmp(verb, "INTERACT_BMM_FWD_BF16") == 0) {
        int B = 0, F = 0, D = 0, P = 0;
        if (ntoks != 11 || !rt_parse_int(toks[7], &B) || !rt_parse_int(toks[8], &F) ||
            !rt_parse_int(toks[9], &D) || !rt_parse_int(toks[10], &P)) {
            strcpy(errcode, "ERR_PARSE"); return -1;
        }
        RtDtype dt = (strcmp(verb, "INTERACT_BMM_FWD_BF16") == 0) ? DT_BF16 : DT_F32;
        return rt_interact_bmm_fwd(st, dt, rt_ext_slot(st, toks[3]), rt_ext_slot(st, toks[4]),
                                   rt_ext_slot(st, toks[5]), rt_ext_slot(st, toks[6]),
                                   B, F, D, P, errcode, errbuf, errsz) ? 1 : -1;
    }

    if (strcmp(verb, "INTERACT_BMM_BWD") == 0 || strcmp(verb, "INTERACT_BMM_BWD_BF16") == 0) {
        int B = 0, F = 0, D = 0, P = 0;
        if (ntoks != 10 || !rt_parse_int(toks[6], &B) || !rt_parse_int(toks[7], &F) ||
            !rt_parse_int(toks[8], &D) || !rt_parse_int(toks[9], &P)) {
            strcpy(errcode, "ERR_PARSE"); return -1;
        }
        RtDtype dt = (strcmp(verb, "INTERACT_BMM_BWD_BF16") == 0) ? DT_BF16 : DT_F32;
        return rt_interact_bmm_bwd(st, dt, rt_ext_slot(st, toks[3]), rt_ext_slot(st, toks[4]),
                                   rt_ext_slot(st, toks[5]), B, F, D, P, errcode, errbuf, errsz) ? 1 : -1;
    }

    /* Async grouped NCCL AllToAll on dedicated high-priority comm_stream */
    if (strcmp(verb, "NCCL_ALLTOALL_ASYNC") == 0) {
        int pg_id = 0, wait_eid = 0, done_eid = 0;
        uint64_t in_h = 0, out_h = 0;
        if (ntoks != 8 || !rt_parse_int(toks[3], &pg_id) ||
            !rt_parse_u64(toks[4], &in_h) || !rt_parse_u64(toks[5], &out_h) ||
            !rt_parse_int(toks[6], &wait_eid) || !rt_parse_int(toks[7], &done_eid)) {
            strcpy(errcode, "ERR_PARSE");
            snprintf(errbuf, errsz, "NCCL_ALLTOALL_ASYNC expects pg in_h out_h wait_eid done_eid");
            return -1;
        }
        return rt_nccl_alltoall_async(st, pg_id, in_h, out_h, wait_eid, done_eid,
                                      errcode, errbuf, errsz) ? 1 : -1;
    }

    /* 12-arg scaled COPY_2D_SLICE (f32) and flexible 11/12-arg COPY_2D_SLICE_BF16 */
    if (strcmp(verb, "COPY_2D_SLICE") == 0 && ntoks == 12) {
        int B = 0, w = 0;
        int64_t ss = 0, so = 0, ds = 0, doff = 0;
        float scale = 1.0f;
        if (!rt_parse_int(toks[5], &B) || !rt_parse_i64(toks[6], &ss) ||
            !rt_parse_i64(toks[7], &so) || !rt_parse_i64(toks[8], &ds) ||
            !rt_parse_i64(toks[9], &doff) || !rt_parse_int(toks[10], &w) ||
            !rt_ext_parse_f32(toks[11], &scale)) {
            strcpy(errcode, "ERR_PARSE"); return -1;
        }
        return rt_interact_bmm_copy_2d_slice_scaled(st, DT_F32, rt_ext_slot(st, toks[3]), rt_ext_slot(st, toks[4]),
                                                    B, ss, so, ds, doff, w, scale, true,
                                                    errcode, errbuf, errsz) ? 1 : -1;
    }

    if (strcmp(verb, "COPY_2D_SLICE_BF16") == 0 && (ntoks == 11 || ntoks == 12)) {
        int B = 0, w = 0;
        int64_t ss = 0, so = 0, ds = 0, doff = 0;
        float scale = 1.0f;
        if (!rt_parse_int(toks[5], &B) || !rt_parse_i64(toks[6], &ss) ||
            !rt_parse_i64(toks[7], &so) || !rt_parse_i64(toks[8], &ds) ||
            !rt_parse_i64(toks[9], &doff) || !rt_parse_int(toks[10], &w) ||
            (ntoks == 12 && !rt_ext_parse_f32(toks[11], &scale))) {
            strcpy(errcode, "ERR_PARSE"); return -1;
        }
        return rt_interact_bmm_copy_2d_slice_scaled(st, DT_BF16, rt_ext_slot(st, toks[3]), rt_ext_slot(st, toks[4]),
                                                    B, ss, so, ds, doff, w, scale, ntoks == 12,
                                                    errcode, errbuf, errsz) ? 1 : -1;
    }

    /* Single-launch fused AllToAll sharded unpack & scaled pack (f32 or bf16) */
    if (strcmp(verb, "SHARDED_UNPACK") == 0) {
        int W = 0, B = 0, Tloc = 0, D = 0, Ftot = 0, foff = 0;
        if (ntoks != 11 || !rt_parse_int(toks[5], &W) || !rt_parse_int(toks[6], &B) ||
            !rt_parse_int(toks[7], &Tloc) || !rt_parse_int(toks[8], &D) ||
            !rt_parse_int(toks[9], &Ftot) || !rt_parse_int(toks[10], &foff)) {
            strcpy(errcode, "ERR_PARSE"); return -1;
        }
        return rt_interact_bmm_sharded_xfer(st, false, rt_ext_slot(st, toks[3]), rt_ext_slot(st, toks[4]),
                                            W, B, Tloc, D, Ftot, foff, 1.0f,
                                            errcode, errbuf, errsz) ? 1 : -1;
    }

    if (strcmp(verb, "SHARDED_PACK_SCALED") == 0) {
        int W = 0, B = 0, Tloc = 0, D = 0, Ftot = 0, foff = 0;
        float scale = 1.0f;
        if (ntoks != 12 || !rt_parse_int(toks[5], &W) || !rt_parse_int(toks[6], &B) ||
            !rt_parse_int(toks[7], &Tloc) || !rt_parse_int(toks[8], &D) ||
            !rt_parse_int(toks[9], &Ftot) || !rt_parse_int(toks[10], &foff) ||
            !rt_ext_parse_f32(toks[11], &scale)) {
            strcpy(errcode, "ERR_PARSE"); return -1;
        }
        return rt_interact_bmm_sharded_xfer(st, true, rt_ext_slot(st, toks[3]), rt_ext_slot(st, toks[4]),
                                            W, B, Tloc, D, Ftot, foff, scale,
                                            errcode, errbuf, errsz) ? 1 : -1;
    }

    return 0;
}

#endif /* ALIEN_ML_RT_CUDA_INTERACT_BMM_H */
