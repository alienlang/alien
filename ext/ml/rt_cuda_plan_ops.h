#ifndef ALIEN_ML_RT_CUDA_PLAN_OPS_H
#define ALIEN_ML_RT_CUDA_PLAN_OPS_H

#include "rt_common.h"
#include "rt_fp8.h"
/* CR5-W3: fast TBE PTX body (appended to RT_CUDA_PLAN_RECSYS_PTX) and its per-session binding. */
#include "rt_cuda_tbe_fast.h"
#include "rt_cuda_hstu_fast.h" /* CR6-W2 */
#include "rt_cuda_topk_fast.h" /* CR7-W2 */

/* Built-in PTX 7.0 GPU plan op kernels (sm_80+, 0 spills, stream-ordered & CUDA-Graph-safe):
 * 9 single-table ops + 3 batched multi-table ops (emb_bag_multi, emb_bag_bwd_multi, rwad_multi).
 * Emitted into rt_cuda_plan_ops_ptx.h from ext/ml/kernels/emit_plan_ops*.aln. */
#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cuda_plan_ops_ptx.h"
#endif

/* Lazy module loader. Mirrors rt_cuda_ensure_recsys_mod in rt_cuda_recsys.h. */
__attribute__((unused))
static bool rt_cuda_ensure_plan_ops_mod(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.plan_ops_mod) return true;
    if (!st->is_cuda || !st->cu.loaded) {
        if (errcode) strcpy(errcode, "ERR_NO_CUDA");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "CUDA not initialized");
        return false;
    }
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    if (errcode) strcpy(errcode, "ERR_NO_CUDA");
    if (errbuf && errsz > 0) snprintf(errbuf, errsz, "plan_ops: built without generated PTX overlay");
    return false;
#else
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
#endif
}

/* CR3-W1 begin: alien_topk_f32_radix (deterministic per-row f32 TOPK, 1024-thread CTA/row,
 * 8-bit MSB radix-select + 4096-entry shared bitonic sort; 1 <= K <= N < 2^31, K <= 1024). */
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

/* CR2-W3 begin: built-in PTX 7.0 GPU RecSys plan kernels (TBE, interaction, GEMM epilogue, P2J, HSTU). */

#ifdef ALIEN_ML_HAVE_GENERATED_PTX
static const char RT_CUDA_PLAN_RECSYS_PTX[] =
    RT_CUDA_PLAN_RECSYS_CORE_PTX
    /* CR3-W1: TOPK_F32 and the replay batch copy ride in this module so rt_cuda_shutdown owns
     * their lifetime. */
    RT_CUDA_TOPK_F32_PTX_SRC RT_CUDA_BCOPY_PTX_SRC RT_CUDA_TBE_FAST_PTX_SRC RT_CUDA_HSTU_FAST_PTX_SRC
    RT_CUDA_TOPK_FAST_PTX_SRC; /* CR7-W2 */
#endif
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
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    if (errcode) strcpy(errcode, "ERR_NO_CUDA");
    if (errbuf && errsz > 0) snprintf(errbuf, errsz, "plan_recsys: built without generated PTX overlay");
    return false;
#else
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
    st->cu.fn_pr_topk = topk_fn;
    st->cu.fn_pr_bcopy = bcopy_fn;
    st->cu.bcopy_probe_state = 0;
    (void)rt_tbe_fast_bind(st, mod, NULL); /* CR5-W3 */
    (void)rt_hstu_fast_bind(st, mod, NULL); /* CR6-W2 */
    (void)rt_topk_fast_bind(st, mod, NULL); /* CR7-W2 */
    return true;
#endif
}
/* CR2-W3 end */

#ifndef RT_CUDA_PLAN_OPS_PTX_ONLY

/* Forward declarations shared with rt_cuda_kernels.h / alien_ml_rt.c. */
static bool rt_cuda_alloc_dev(RtState *st, size_t nbytes, CUdeviceptr *out_ptr, size_t *out_alloc);
static void rt_cuda_free_dev(RtState *st, CUdeviceptr ptr, size_t alloc_bytes);

/* CUDA launch wrappers for plan ops (eager + PLAN_RUN dispatch, stream-ordered on st->cu.stream). */

static inline bool rt_cuda_plan_err(char *errcode, char *errbuf, size_t errsz,
                                    const char *code, const char *msg) {
    if (errcode) strcpy(errcode, code);
    if (errbuf && errsz > 0) snprintf(errbuf, errsz, "%s", msg);
    return false;
}
#define CP_E errcode, errbuf, errsz
#define CP_ERR(c, m) rt_cuda_plan_err(errcode, errbuf, errsz, (c), (m))
#define CP_OOM() rt_cuda_plan_err(errcode, NULL, 0, "ERR_OOM", "")

/* Stream-ordered fill of a device f32 buffer via cuMemsetD32Async (CUDA-Graph-capturable). */
static bool rt_cuda_plan_fill_f32(RtState *st, CUdeviceptr dst, int64_t n, float v,
                                  char *errcode, char *errbuf, size_t errsz) {
    if (n <= 0) return true;
    uint32_t bits; memcpy(&bits, &v, 4);
    CUresult r = st->cu.cuMemsetD32Async(dst, bits, (size_t)n, st->cu.stream);
    if (r != CUDA_SUCCESS)
        return CP_ERR("ERR_CUDA", "cuMemsetD32Async(plan fill) failed");
    return true;
}
/* EmbeddingBag/jagged/padded take B and max_len as .s32 params; fail closed above INT32_MAX. */
#define RT_CUDA_PLAN_S32_OK(x) ((x) >= 0 && (x) <= (int64_t)INT32_MAX)
/* EmbeddingBag column tiling: block = D when D <= 1024, else 256-wide tiles over grid.y. */
#define RT_CUDA_PLAN_EMB_MAX_D (65535LL * 256LL)
static inline unsigned int rt_cuda_plan_emb_bx(int64_t D) { return D <= 1024 ? (unsigned int)D : 256u; }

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
        return CP_ERR("ERR_INVALID_ARG", "invalid CUDA embedding_bag args");
    if (!rt_cuda_ensure_plan_ops_mod(st, CP_E)) return false;
    int slot = rt_alloc_slot(st, DT_F32, bd, out_h, errbuf, errsz);
    if (slot < 0) return CP_OOM();
    if (bd == 0) return true;
    RtSlot *out = &st->slots[slot];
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
        return CP_ERR("ERR_CUDA", "embedding_bag launch failed");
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
        return CP_ERR("ERR_INVALID_ARG", "invalid CUDA embedding_bag_bwd args");
    if (!rt_cuda_ensure_plan_ops_mod(st, CP_E)) return false;
    int slot = rt_alloc_slot(st, DT_F32, vd, out_h, errbuf, errsz);
    if (slot < 0) return CP_OOM();
    RtSlot *out = &st->slots[slot];
    if (vd == 0) return true;
    if (!rt_cuda_plan_fill_f32(st, out->dev_ptr, vd, 0.0f, CP_E)) {
        rt_free_slot_idx(st, slot); *out_h = 0; return false;
    }
    int64_t L = values->numel;
    /* Empty bag/index early exit (no launch; avoids gridDimX == 0 and no-op cuda_launches bump). */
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
        return CP_ERR("ERR_CUDA", "embedding_bag_bwd launch failed");
    }
    st->cuda_launches++;
    return true;
}

/* 3. RowWiseAdagrad state update. Grid=(ceil(V/256),1,1) block=(256,1,1); folds wd*w like CPU. */
static bool rt_cuda_op_rowwise_adagrad_state(RtState *st, const RtSlot *weight, const RtSlot *grad,
                                             const RtSlot *sum_sq, int64_t V, int64_t D, double wd,
                                             uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    int64_t vd = 0;
    if (!weight || !grad || !sum_sq || weight->dtype != DT_F32 || grad->dtype != DT_F32 ||
        sum_sq->dtype != DT_F32 || V < 0 || D <= 0 || __builtin_mul_overflow(V, D, &vd) ||
        weight->numel < vd || grad->numel < vd || sum_sq->numel < V)
        return CP_ERR("ERR_INVALID_ARG", "invalid CUDA rowwise_adagrad_state args");
    if (!rt_cuda_ensure_plan_ops_mod(st, CP_E)) return false;
    int slot = rt_alloc_slot(st, DT_F32, V, out_h, errbuf, errsz);
    if (slot < 0) return CP_OOM();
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
        return CP_ERR("ERR_CUDA", "rwad_state launch failed");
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
        return CP_ERR("ERR_INVALID_ARG", "invalid CUDA rowwise_adagrad_param args");
    if (!rt_cuda_ensure_plan_ops_mod(st, CP_E)) return false;
    int slot = rt_alloc_slot(st, DT_F32, vd, out_h, errbuf, errsz);
    if (slot < 0) return CP_OOM();
    if (vd == 0) return true;
    RtSlot *out = &st->slots[slot];
    float lrf = (float)lr, epsf = (float)eps, wdf = (float)wd;
    CUdeviceptr p_w = weight->dev_ptr, p_g = grad->dev_ptr, p_na = new_sum_sq->dev_ptr, p_out = out->dev_ptr;
    void *params[9] = { &p_w, &p_g, &p_na, &p_out, &V, &D, &lrf, &epsf, &wdf };
    unsigned int gx = (unsigned int)((vd + 255) / 256);
    CUresult r = st->cu.cuLaunchKernel(st->cu.fn_plan_rwad_param, gx, 1u, 1u, 256u, 1u, 1u,
                                       0, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) {
        rt_free_slot_idx(st, slot); *out_h = 0;
        return CP_ERR("ERR_CUDA", "rwad_param launch failed");
    }
    st->cuda_launches++;
    return true;
}

/* 5. Jagged -> Padded (f32). Grid=(ceil(B*max_len*D/256),1,1) block=(256,1,1), any D. */
static bool rt_cuda_op_jagged_to_padded(RtState *st, const RtSlot *values, const RtSlot *offsets,
                                        int64_t B, int64_t max_len, int64_t D, const AlienArg *pad_val,
                                        uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    int64_t bm = 0, bmd = 0;
    if (!values || !offsets || !pad_val || values->dtype != DT_F32 || pad_val->dtype != (int32_t)DT_F32 ||
        (offsets->dtype != DT_I32 && offsets->dtype != DT_I64) ||
        !RT_CUDA_PLAN_S32_OK(B) || !RT_CUDA_PLAN_S32_OK(max_len) || D <= 0 || B >= offsets->numel ||
        (values->numel % D) != 0 ||
        __builtin_mul_overflow(B, max_len, &bm) || __builtin_mul_overflow(bm, D, &bmd))
        return CP_ERR("ERR_INVALID_ARG", "invalid CUDA jagged_to_padded args");
    if (!rt_cuda_ensure_plan_ops_mod(st, CP_E)) return false;
    int slot = rt_alloc_slot(st, DT_F32, bmd, out_h, errbuf, errsz);
    if (slot < 0) return CP_OOM();
    if (bmd == 0) return true;
    RtSlot *out = &st->slots[slot];
    int64_t L = values->numel / D;
    int32_t Bi = (int32_t)B, mli = (int32_t)max_len, oi64 = offsets->dtype == DT_I64 ? 1 : 0;
    float pv = pad_val->val.f32;
    CUdeviceptr p_val = values->dev_ptr, p_off = offsets->dev_ptr, p_out = out->dev_ptr;
    void *params[9] = { &p_val, &p_off, &p_out, &D, &L, &Bi, &mli, &oi64, &pv };
    unsigned int gx = (unsigned int)((bmd + 255) / 256);
    CUresult r = st->cu.cuLaunchKernel(st->cu.fn_plan_j2p, gx, 1u, 1u, 256u, 1u, 1u,
                                       0, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) {
        rt_free_slot_idx(st, slot); *out_h = 0;
        return CP_ERR("ERR_CUDA", "jagged_to_padded launch failed");
    }
    st->cuda_launches++;
    return true;
}

/* 6. Padded -> Jagged (device binary-search via alien_pr_p2j_bsearch, CUDA-Graph-safe). */
static bool rt_cuda_op_p2j_bsearch(RtState *st, const RtSlot *dense, const RtSlot *offsets,
                                   int64_t B, int64_t max_len, int64_t D, int64_t L,
                                   uint64_t *out_h, char *errcode, char *errbuf, size_t errsz);
static bool rt_cuda_op_padded_to_jagged(RtState *st, const RtSlot *dense, const RtSlot *offsets,
                                        int64_t B, int64_t max_len, int64_t D, int64_t L,
                                        uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    return rt_cuda_op_p2j_bsearch(st, dense, offsets, B, max_len, D, L, out_h, CP_E);
}

/* 7. Bucketize f32 inputs against sorted f32 boundaries -> i64 indices. */
static bool rt_cuda_op_bucketize(RtState *st, const RtSlot *in, const RtSlot *boundaries,
                                 bool right, uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    if (!in || !boundaries || in->dtype != DT_F32 || boundaries->dtype != DT_F32)
        return CP_ERR("ERR_INVALID_ARG", "CUDA bucketize requires f32 input + f32 boundaries");
    if (!rt_cuda_ensure_plan_ops_mod(st, CP_E)) return false;
    int slot = rt_alloc_slot(st, DT_I64, in->numel, out_h, errbuf, errsz);
    if (slot < 0) return CP_OOM();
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
        return CP_ERR("ERR_CUDA", "bucketize launch failed");
    }
    st->cuda_launches++;
    return true;
}

/* 8. Argsort i64 along axis_len for outer rows (inner=1; 1 rank thread/element). */
static bool rt_cuda_op_argsort(RtState *st, const RtSlot *in, int64_t outer, int64_t axis_len,
                               int64_t inner, bool descending, uint64_t *out_h,
                               char *errcode, char *errbuf, size_t errsz) {
    int64_t oa = 0, total = 0;
    if (!in || in->dtype != DT_I64 || outer < 0 || axis_len < 0 || inner != 1 ||
        __builtin_mul_overflow(outer, axis_len, &oa) || __builtin_mul_overflow(oa, inner, &total) ||
        in->numel < total)
        return CP_ERR("ERR_INVALID_ARG", "CUDA argsort requires i64 input and inner=1");
    if (!rt_cuda_ensure_plan_ops_mod(st, CP_E)) return false;
    int slot = rt_alloc_slot(st, DT_I64, total, out_h, errbuf, errsz);
    if (slot < 0) return CP_OOM();
    if (total == 0 || outer == 0 || axis_len == 0) return true;
    RtSlot *out = &st->slots[slot];
    int32_t desc = descending ? 1 : 0;
    CUdeviceptr p_x = in->dev_ptr, p_out = out->dev_ptr;
    void *params[5] = { &p_x, &p_out, &axis_len, &desc, &outer };
    unsigned int gx = (unsigned int)((total + 255) / 256);
    CUresult r = st->cu.cuLaunchKernel(st->cu.fn_plan_argsort, gx, 1u, 1u, 256u, 1u, 1u,
                                       0, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) {
        rt_free_slot_idx(st, slot); *out_h = 0;
        return CP_ERR("ERR_CUDA", "argsort launch failed");
    }
    st->cuda_launches++;
    return true;
}

/* Stream-ordered DtoD copy for eager paths (with legacy-stream / host-bounce fallbacks). */
static CUresult rt_cuda_plan_copy_d2d(RtState *st, CUdeviceptr dst, CUdeviceptr src, size_t nbytes) {
    if (nbytes == 0) return CUDA_SUCCESS;
    if (st->cu.cuMemcpyDtoDAsync_v2) return st->cu.cuMemcpyDtoDAsync_v2(dst, src, nbytes, st->cu.stream);
    if (st->cu.is_capturing) return CUDA_ERROR_STREAM_CAPTURE_UNSUPPORTED;
    CUresult r = rt_cuda_sync(st);
    if (r != CUDA_SUCCESS) return r;
    void *bounce = NULL;
    if (st->cu.cuMemcpyDtoD_v2) {
        r = st->cu.cuMemcpyDtoD_v2(dst, src, nbytes);
    } else {
        bounce = malloc(nbytes);
        if (!bounce) return 2;
        r = st->cu.cuMemcpyDtoH_v2(bounce, src, nbytes);
        if (r == CUDA_SUCCESS) r = st->cu.cuMemcpyHtoD_v2(dst, bounce, nbytes);
    }
    if (r == CUDA_SUCCESS) {
        r = st->cu.cuStreamSynchronize(NULL);
        if (r != CUDA_SUCCESS) st->poisoned = true;
    }
    free(bounce);
    return r;
}
/* 9. UniqueConsecutive i64 (cgraph-unsafe due to DtoH of n_unique). */
static bool rt_cuda_op_unique_consecutive(RtState *st, const RtSlot *in, uint64_t *out_h,
                                          char *errcode, char *errbuf, size_t errsz) {
    if (!in || in->dtype != DT_I64)
        return CP_ERR("ERR_INVALID_ARG", "CUDA unique_consecutive requires i64 input");
    if (st->cu.is_capturing)
        return CP_ERR("ERR_UNSUPPORTED", "unique_consecutive not cgraph-safe");
    if (!rt_cuda_ensure_plan_ops_mod(st, CP_E)) return false;
    int64_t N = in->numel;
    if (N == 0) {
        int slot = rt_alloc_slot(st, DT_I64, 0, out_h, errbuf, errsz);
        if (slot < 0) return CP_OOM();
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
        return CP_ERR("ERR_OOM", "unique_consecutive scratch OOM");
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
        return CP_ERR("ERR_CUDA", "unique_consecutive scan failed");
    }
    st->cuda_launches++;
    int slot = rt_alloc_slot(st, DT_I64, n_unique_host, out_h, errbuf, errsz);
    if (slot < 0) {
        rt_cuda_free_dev(st, p_out, a_out); rt_cuda_free_dev(st, p_inv, a_inv);
        rt_cuda_free_dev(st, p_cnt, a_cnt); rt_cuda_free_dev(st, p_nu, a_nu);
        return CP_OOM();
    }
    RtSlot *out = &st->slots[slot];
    if (n_unique_host > 0 &&
        rt_cuda_plan_copy_d2d(st, out->dev_ptr, p_out, (size_t)n_unique_host * 8) != CUDA_SUCCESS) {
        rt_cuda_free_dev(st, p_out, a_out); rt_cuda_free_dev(st, p_inv, a_inv);
        rt_cuda_free_dev(st, p_cnt, a_cnt); rt_cuda_free_dev(st, p_nu, a_nu);
        rt_free_slot_idx(st, slot); *out_h = 0;
        return CP_ERR("ERR_CUDA", "unique_consecutive final copy failed");
    }
    if (rt_cuda_sync(st) != CUDA_SUCCESS) {
        rt_cuda_free_dev(st, p_out, a_out); rt_cuda_free_dev(st, p_inv, a_inv);
        rt_cuda_free_dev(st, p_cnt, a_cnt); rt_cuda_free_dev(st, p_nu, a_nu);
        rt_free_slot_idx(st, slot); *out_h = 0;
        return CP_ERR("ERR_CUDA", "unique_consecutive sync failed");
    }
    rt_cuda_free_dev(st, p_out, a_out); rt_cuda_free_dev(st, p_inv, a_inv);
    rt_cuda_free_dev(st, p_cnt, a_cnt); rt_cuda_free_dev(st, p_nu, a_nu);
    return true;
}
/* Plan-owned persistent device scratch (allocated outside capture, freed with the plan). */
typedef struct RtCudaScratch {
    CUdeviceptr ptr;
    size_t bytes;
    bool dirty;
    size_t zoff, zbytes; /* last zeroed gradient window */
} RtCudaScratch;
static void rt_cuda_scratch_release(RtState *st, RtCudaScratch *sc) {
    if (!sc) return;
    if (sc->ptr && st && st->is_cuda && st->cu.loaded &&
        !st->cu.is_capturing && !st->cu.capture_stuck && st->cu.cuMemFree_v2) {
        (void)st->cu.cuMemFree_v2(sc->ptr);
    }
    sc->ptr = 0; sc->bytes = 0; sc->dirty = false; sc->zoff = 0; sc->zbytes = 0;
}

/* Grows sc to at least need bytes (never during capture). *fresh reports a new allocation. */
static bool rt_cuda_scratch_ensure(RtState *st, RtCudaScratch *sc, size_t need, bool *fresh,
                                   char *errcode, char *errbuf, size_t errsz) {
    *fresh = false;
    if (sc->ptr && sc->bytes >= need) return true;
    if (st->cu.is_capturing) {
        rt_cgraph_mark_failed(st);
        return CP_ERR("ERR_CUDA", "plan scratch must be reserved before capture");
    }
    if (sc->ptr) {
        if (rt_cuda_sync(st) != CUDA_SUCCESS)
            return CP_ERR("ERR_CUDA", "plan scratch sync failed");
        rt_cuda_scratch_release(st, sc);
    }
    CUdeviceptr p = 0;
    if (st->cu.cuMemAlloc_v2(&p, need ? need : 1) != CUDA_SUCCESS || !p)
        return CP_ERR("ERR_OOM", "plan scratch allocation failed");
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
        return CP_ERR("ERR_CUDA", "cuMemsetD32Async(plan recsys) failed");
    return true;
}

/* Zeroes nbytes (a multiple of 2) with the widest memset the size allows. */
static bool rt_pr_zero_bytes(RtState *st, CUdeviceptr p, size_t nbytes,
                             char *errcode, char *errbuf, size_t errsz) {
    if (nbytes == 0) return true;
    if ((nbytes & 3u) == 0) return rt_pr_memset32(st, p, 0u, nbytes / 4u, CP_E);
    if (st->cu.cuMemsetD8Async && st->cu.cuMemsetD8Async(p, 0, nbytes, st->cu.stream) == CUDA_SUCCESS) return true;
    return CP_ERR("ERR_CUDA", "cuMemsetD8Async(plan recsys) failed");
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
        return CP_ERR("ERR_STALE_HANDLE", msg);
    }
    if (!ro->is_cuda || !idx->is_cuda || !bo->is_cuda || (psw && !psw->is_cuda) ||
        !rt_pr_idx_dt(ro->dtype) || !rt_pr_idx_dt(idx->dtype) || !rt_pr_idx_dt(bo->dtype)) {
        snprintf(msg, sizeof(msg), "%s index/offset tensors must be CUDA i64 or i32", op);
        return CP_ERR("ERR_INVALID_ARG", msg);
    }
    if (psw && (psw->dtype != DT_F32 || psw->numel < idx->numel)) {
        snprintf(msg, sizeof(msg), "%s per_sample_weights must be f32 with numel >= indices.numel", op);
        return CP_ERR("ERR_INVALID_ARG", msg);
    }
    if (B < 0 || T < 0 || __builtin_add_overflow(T, 1, &t1) || __builtin_mul_overflow(T, B, &tb) ||
        __builtin_add_overflow(tb, 1, &tb1) || ro->numel < t1 || bo->numel < tb1) {
        snprintf(msg, sizeof(msg), "%s invalid B/T or short table_row_offsets / bag_offsets", op);
        return CP_ERR("ERR_RANGE", msg);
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
        return CP_ERR("ERR_INVALID_ARG", "invalid CUDA TBE_FWD args");
    int64_t tb = 0, out_n = 0;
    if (!rt_pr_tbe_csr_check("TBE_FWD", ro, idx, bo, psw, B, T, &tb, CP_E)) return false;
    if (__builtin_mul_overflow(tb, D, &out_n))
        return CP_ERR("ERR_RANGE", "CUDA TBE_FWD output shape overflow");
    unsigned int bx = 0, by = 0, gx = 0, gy = 0;
    if (!rt_pr_bag_grid(tb, D, &bx, &by, &gx, &gy))
        return CP_ERR("ERR_INVALID_ARG", "CUDA TBE_FWD grid too large");
    if (!rt_cuda_ensure_plan_recsys_mod(st, CP_E)) return false;
    int slot = rt_alloc_slot_ex(st, DT_F32, out_n, false, out_h, errbuf, errsz);
    if (slot < 0) return CP_OOM();
    if (out_n == 0) return true;
    int fr = rt_tbe_fast_fwd(st, w, ro, idx, bo, psw, B, T, D, mode, st->slots[slot].dev_ptr, CP_E);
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
    if (!rt_pr_launch(st, st->cu.fn_pr_tbe_fwd, gx, gy, 1u, bx, by, 0u, params, "TBE_FWD", CP_E)) {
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
        return CP_ERR("ERR_INVALID_ARG", "invalid CUDA TBE_QUANT_FWD args");
    if (bits == RT_TBE_FP8 && (q->numel % D != 0 || q->numel / D != qp->numel))
        return CP_ERR("ERR_RANGE", "FP8 TBE expects W[R,D] and scale[R]");
    int64_t tb = 0, out_n = 0;
    if (!rt_pr_tbe_csr_check("TBE_QUANT_FWD", ro, idx, bo, psw, B, T, &tb, CP_E)) return false;
    if (__builtin_mul_overflow(tb, D, &out_n))
        return CP_ERR("ERR_RANGE", "CUDA TBE_QUANT_FWD output shape overflow");
    unsigned int bx = 0, by = 0, gx = 0, gy = 0;
    if (!rt_pr_bag_grid(tb, D, &bx, &by, &gx, &gy))
        return CP_ERR("ERR_INVALID_ARG", "CUDA TBE_QUANT_FWD grid too large");
    if (!rt_cuda_ensure_plan_recsys_mod(st, CP_E)) return false;
    int slot = rt_alloc_slot_ex(st, DT_F32, out_n, false, out_h, errbuf, errsz);
    if (slot < 0) return CP_OOM();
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
                      CP_E)) {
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
        return CP_ERR("ERR_INVALID_ARG", "invalid CUDA TBE_QUANT_PACK args");
    if (st->cu.is_capturing)
        return CP_ERR("ERR_UNSUPPORTED", "TBE_QUANT_PACK cannot run during capture");
    int64_t q_stride = rt_tbe_quant_stride(bits, D), w_n = 0, q_n = 0, p_n = 0;
    if (__builtin_mul_overflow(rows, D, &w_n) || w->numel < w_n ||
        __builtin_mul_overflow(rows, q_stride, &q_n) || __builtin_mul_overflow(rows, rt_tbe_quant_params(bits), &p_n))
        return CP_ERR("ERR_RANGE", "TBE_QUANT_PACK shape overflow or weights too small");
    float *hw = (float *)malloc((size_t)(w_n > 0 ? w_n : 1) * sizeof(float));
    uint8_t *hq = (uint8_t *)malloc((size_t)(q_n > 0 ? q_n : 1));
    float *hp = (float *)malloc((size_t)(p_n > 0 ? p_n : 1) * sizeof(float));
    if (!hw || !hq || !hp) {
        free(hw); free(hq); free(hp);
        return CP_ERR("ERR_OOM", "TBE_QUANT_PACK host staging OOM");
    }
    bool ok = rt_cuda_sync(st) == CUDA_SUCCESS &&
              (w_n == 0 || st->cu.cuMemcpyDtoH_v2(hw, w->dev_ptr, (size_t)w_n * sizeof(float)) == CUDA_SUCCESS);
    if (!ok) {
        free(hw); free(hq); free(hp);
        return CP_ERR("ERR_CUDA", "TBE_QUANT_PACK weights download failed");
    }
    for (int64_t i = 0; bits != RT_TBE_FP8 && i < w_n; ++i) {
        if (!isfinite(hw[i])) {
            free(hw); free(hq); free(hp);
            return CP_ERR("ERR_INVALID_ARG", "TBE_QUANT_PACK non-finite weight");
        }
    }
    rt_tbe_quant_pack_rows(hw, rows, D, bits, hq, hp);
    free(hw);
    int qs = rt_alloc_slot_ex(st, DT_U8, q_n, false, out_q_h, errbuf, errsz);
    if (qs < 0) { free(hq); free(hp); return CP_OOM(); }
    int ps = rt_alloc_slot_ex(st, DT_F32, p_n, false, out_p_h, errbuf, errsz);
    if (ps < 0) {
        rt_free_slot_idx(st, qs); *out_q_h = 0; free(hq); free(hp);
        return CP_OOM();
    }
    ok = (q_n == 0 || st->cu.cuMemcpyHtoD_v2(st->slots[qs].dev_ptr, hq, (size_t)q_n) == CUDA_SUCCESS) &&
         (p_n == 0 || st->cu.cuMemcpyHtoD_v2(st->slots[ps].dev_ptr, hp, (size_t)p_n * sizeof(float)) == CUDA_SUCCESS);
    free(hq); free(hp);
    if (!ok) {
        rt_free_slot_idx(st, qs); rt_free_slot_idx(st, ps); *out_q_h = 0; *out_p_h = 0;
        return CP_ERR("ERR_CUDA", "TBE_QUANT_PACK upload failed");
    }
    return true;
}

/* Sparse TBE backward + RowWiseAdagrad on CUDA (in-place weights / row_acc; persistent scratch in plan mode). */
static bool rt_cuda_op_tbe_bwd_adagrad(RtState *st, RtSlot *w, RtSlot *acc, const RtSlot *dout,
                                       const RtSlot *ro, const RtSlot *idx, const RtSlot *bo, const RtSlot *psw,
                                       int64_t B, int64_t T, int64_t D, double lr, double eps, double wd,
                                       int mode, int sr_mode, RtCudaScratch *ps, uint64_t *cnt_h, bool *mutated,
                                       char *errcode, char *errbuf, size_t errsz) {
    if (!w || !acc || !dout || !w->is_cuda || !acc->is_cuda || !dout->is_cuda ||
        rt_slot_is_readonly(w) || rt_slot_is_readonly(acc) ||
        (w->dtype != DT_F32 && w->dtype != DT_BF16 && w->dtype != DT_F16) ||
        acc->dtype != DT_F32 || dout->dtype != DT_F32 || D <= 0 || (mode != 0 && mode != 1) ||
        !isfinite(lr) || lr < 0.0 || lr > FLT_MAX || !isfinite(eps) || eps <= 0.0 || eps > FLT_MAX ||
        !isfinite(wd) || wd < 0.0 || wd > FLT_MAX)
        return CP_ERR("ERR_INVALID_ARG", "invalid CUDA TBE_BWD_ADAGRAD args");
    if (sr_mode != 0)
        return CP_ERR("ERR_UNSUPPORTED",
                                "CUDA TBE_BWD_ADAGRAD supports round-to-nearest (sr_mode 0) only");
    float lrf = (float)lr, epsf = (float)eps, wdf = (float)wd, inv_d = 1.0f / (float)D;
    if (!isfinite(lrf) || lrf < 0.0f || !isfinite(epsf) || epsf <= 0.0f || !isfinite(wdf) || wdf < 0.0f)
        return CP_ERR("ERR_INVALID_ARG", "invalid narrowed TBE_BWD_ADAGRAD args");
    if (rt_slots_overlap(w, acc) || rt_slots_overlap(w, dout) || rt_slots_overlap(acc, dout) ||
        rt_slots_overlap(ro, w) || rt_slots_overlap(ro, acc) || rt_slots_overlap(idx, w) || rt_slots_overlap(idx, acc) ||
        rt_slots_overlap(bo, w) || rt_slots_overlap(bo, acc))
        return CP_ERR("ERR_INVALID_ARG", "TBE_BWD_ADAGRAD in_place handles must not alias");
    int64_t tb = 0, dout_n = 0;
    if (!rt_pr_tbe_csr_check("TBE_BWD_ADAGRAD", ro, idx, bo, psw, B, T, &tb, CP_E)) return false;
    if (__builtin_mul_overflow(tb, D, &dout_n) || dout->numel < dout_n)
        return CP_ERR("ERR_RANGE", "TBE_BWD_ADAGRAD dout shape mismatch");
    if (psw && (rt_slots_overlap(psw, w) || rt_slots_overlap(psw, acc)))
        return CP_ERR("ERR_INVALID_ARG", "TBE_BWD_ADAGRAD psw must not alias updated state");
    int64_t L = idx->numel, R = w->numel / D;
    if (acc->numel < R) R = acc->numel;
    RtTbeFastBwdArgs fa = { w, acc, dout, ro, idx, bo, psw, B, T, D, R, lrf, epsf, wdf, inv_d, mode };
    int fr = rt_tbe_fast_bwd(st, &fa, ps, cnt_h, mutated, CP_E); /* CR5-W3 */
    if (fr != 0) return fr > 0;
    int64_t rows_cap = L < R ? L : R;
    unsigned int bx = 0, by = 0, gx = 0, gy = 0;
    if (!rt_pr_bag_grid(tb, D, &bx, &by, &gx, &gy) || rows_cap > (int64_t)INT32_MAX)
        return CP_ERR("ERR_INVALID_ARG", "CUDA TBE_BWD_ADAGRAD grid too large");
    int64_t cap = 16;
    while (cap < 2 * rows_cap) {
        if (cap > INT64_MAX / 4) return CP_ERR("ERR_RANGE", "TBE hash capacity overflow");
        cap <<= 1;
    }
    /* Scratch layout (256B-aligned): keys[cap] | vals[cap] | rows[rows_cap] | grads[rows_cap*D] | count/claim. */
    size_t a_keys = 0, a_vals = 0, a_rows = 0, a_grads = 0, a_cnt = 0, total = 0, rcd = 0, gbytes = 0;
    size_t kbytes = 0, rbytes = 0, kalign = 0, ralign = 0, galign = 0;
    size_t rc = (size_t)(rows_cap > 0 ? rows_cap : 1);
    if (__builtin_mul_overflow(rc, (size_t)D, &rcd) || __builtin_mul_overflow(rcd, (size_t)4, &gbytes) ||
        __builtin_mul_overflow((size_t)cap, (size_t)8, &kbytes) ||
        __builtin_mul_overflow(rc, (size_t)8, &rbytes) ||
        kbytes > SIZE_MAX - 255u || rbytes > SIZE_MAX - 255u || gbytes > SIZE_MAX - 255u)
        return CP_ERR("ERR_RANGE", "TBE scratch size overflow");
    kalign = (kbytes + 255u) & ~(size_t)255u;
    ralign = (rbytes + 255u) & ~(size_t)255u;
    galign = (gbytes + 255u) & ~(size_t)255u;
    if (__builtin_add_overflow(a_keys, kalign, &a_vals) || __builtin_add_overflow(a_vals, kalign, &a_rows) ||
        __builtin_add_overflow(a_rows, ralign, &a_grads) || __builtin_add_overflow(a_grads, galign, &a_cnt) ||
        __builtin_add_overflow(a_cnt, (size_t)256u, &total) || total > (size_t)INT64_MAX)
        return CP_ERR("ERR_RANGE", "TBE scratch size overflow");
    if (!rt_cuda_ensure_plan_recsys_mod(st, CP_E)) return false;
    int cnt_slot = -1, tmp_slot = -1;
    uint64_t tmp_h = 0;
    CUdeviceptr base = 0, p_cnt = 0;
    bool need_zero = false;
    if (ps) {
        bool fresh = false;
        if (!rt_cuda_scratch_ensure(st, ps, total, &fresh, CP_E)) return false;
        base = ps->ptr;
        need_zero = fresh || ps->dirty || ps->zoff != a_grads || ps->zbytes != gbytes;
    } else {
        tmp_slot = rt_alloc_slot_ex(st, DT_U8, (int64_t)total, false, &tmp_h, errbuf, errsz);
        if (tmp_slot < 0) return CP_OOM();
        base = st->slots[tmp_slot].dev_ptr;
        need_zero = true;
    }
    if (cnt_h) {
        cnt_slot = rt_alloc_slot_ex(st, DT_I64, 1, false, cnt_h, errbuf, errsz);
        if (cnt_slot < 0) {
            if (tmp_slot >= 0) rt_free_slot_idx(st, tmp_slot);
            return CP_OOM();
        }
        p_cnt = st->slots[cnt_slot].dev_ptr;
    } else {
        p_cnt = base + a_cnt;
    }
    CUdeviceptr p_keys = base + a_keys, p_vals = base + a_vals, p_rows = base + a_rows, p_grads = base + a_grads;
    CUdeviceptr p_claim = base + a_cnt + 8u;
    bool ok = rt_pr_memset32(st, base + a_cnt, 0u, 4u, CP_E) &&
              (p_cnt == base + a_cnt || rt_pr_memset32(st, p_cnt, 0u, 2u, CP_E));
    if (ok && need_zero) ok = rt_pr_memset32(st, p_grads, 0u, gbytes / 4u, CP_E);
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
        ok = rt_pr_memset32(st, p_keys, 0xFFFFFFFFu, (size_t)cap * 2u, CP_E) &&
             rt_pr_launch(st, st->cu.fn_pr_tbe_insert, rt_cuda_grid_1d((uint64_t)tb, 128u), 1u, 1u, 128u, 1u, 0u,
                          p_ins, "TBE_BWD insert", CP_E) &&
             rt_pr_launch(st, st->cu.fn_pr_tbe_assign, rt_cuda_grid_1d((uint64_t)cap, 256u), 1u, 1u, 256u, 1u, 0u,
                          p_asg, "TBE_BWD assign", CP_E) &&
             rt_pr_launch(st, st->cu.fn_pr_tbe_accum, gx, gy, 1u, bx, by, 0u,
                          p_acc, "TBE_BWD accum", CP_E) &&
             rt_pr_launch(st, st->cu.fn_pr_tbe_adagrad, (unsigned int)((rows_cap + 3) / 4), 1u, 1u, 128u, 1u, 0u,
                          p_upd, "TBE_BWD adagrad", CP_E);
        if (ok && mutated) *mutated = true;
        if (!ok && ps) ps->dirty = true;
    }
    if (tmp_slot >= 0) {
        if (!st->cu.is_capturing) (void)rt_cuda_sync(st);
        rt_free_slot_idx(st, tmp_slot);
    }
    if (!ok) {
        if (cnt_slot >= 0) { rt_free_slot_idx(st, cnt_slot); *cnt_h = 0; }
        return false;
    }
    return true;
}
/* Direct TBE_BWD_ADAGRAD[_SR] verbs on CUDA (in_place or fresh device copies). */
static bool rt_cuda_tbe_bwd_direct(RtState *st, RtSlot *w, RtSlot *acc, const RtSlot *dout,
                                   const RtSlot *ro, const RtSlot *idx, const RtSlot *bo, const RtSlot *psw,
                                   int64_t B, int64_t T, int64_t D, double lr, double eps, double wd,
                                   int mode, bool in_place, int sr_mode,
                                   uint64_t *out_w_h, uint64_t *out_acc_h,
                                   char *errcode, char *errbuf, size_t errsz) {
    if (!w || !acc || !dout || !w->is_cuda || !acc->is_cuda || acc->dtype != DT_F32 ||
        (w->dtype != DT_F32 && w->dtype != DT_BF16 && w->dtype != DT_F16))
        return CP_ERR("ERR_INVALID_ARG", "invalid CUDA TBE_BWD_ADAGRAD args");
    if (in_place)
        return rt_cuda_op_tbe_bwd_adagrad(st, w, acc, dout, ro, idx, bo, psw, B, T, D, lr, eps, wd,
                                          mode, sr_mode, NULL, NULL, NULL, CP_E);
    uint64_t wh = 0, ah = 0;
    int ws = rt_alloc_slot_ex(st, w->dtype, w->numel, false, &wh, errbuf, errsz);
    if (ws < 0) return CP_OOM();
    int as = rt_alloc_slot_ex(st, DT_F32, acc->numel, false, &ah, errbuf, errsz);
    if (as < 0) { rt_free_slot_idx(st, ws); return CP_OOM(); }
    RtSlot *cw = &st->slots[ws], *ca = &st->slots[as];
    bool ok = rt_cuda_plan_copy_d2d(st, cw->dev_ptr, w->dev_ptr, w->nbytes) == CUDA_SUCCESS &&
              rt_cuda_plan_copy_d2d(st, ca->dev_ptr, acc->dev_ptr, acc->nbytes) == CUDA_SUCCESS;
    if (!ok) {
        if (!st->cu.is_capturing) (void)rt_cuda_sync(st);
        rt_free_slot_idx(st, ws); rt_free_slot_idx(st, as);
        return CP_ERR("ERR_CUDA", "TBE_BWD_ADAGRAD state copy failed");
    }
    if (!rt_cuda_op_tbe_bwd_adagrad(st, cw, ca, dout, ro, idx, bo, psw, B, T, D, lr, eps, wd,
                                    mode, sr_mode, NULL, NULL, NULL, CP_E)) {
        if (!st->cu.is_capturing) (void)rt_cuda_sync(st);
        rt_free_slot_idx(st, ws); rt_free_slot_idx(st, as);
        return false;
    }
    *out_w_h = wh; *out_acc_h = ah;
    return true;
}

/* Shared-memory budget of the per-batch-row interaction kernels (static 48 KiB launch limit). */
#define RT_PR_INTERACT_SMEM_MAX (48u * 1024u)

/* INTERACT_DOT_FWD on CUDA: out [B, D + T(T+1)/2] with the CPU's exact output contract. */
static bool rt_cuda_op_interact_fwd(RtState *st, const RtSlot *dense, const RtSlot *sparse,
                                    int64_t B, int64_t T, int64_t D,
                                    uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    if (!dense || !sparse) return CP_ERR("ERR_STALE_HANDLE", "stale INTERACT_DOT_FWD handle");
    if (!dense->is_cuda || !sparse->is_cuda || dense->dtype != DT_F32 || sparse->dtype != DT_F32)
        return CP_ERR("ERR_INVALID_ARG", "INTERACT_DOT_FWD requires f32 CUDA inputs");
    int64_t P = 0, od = 0, dn = 0, sn = 0, on = 0;
    if (!rt_interact_compute_dims(B, T, D, &P, &od, &dn, &sn, &on))
        return CP_ERR("ERR_INVALID_ARG", "INTERACT_DOT_FWD invalid or overflowing dims");
    if (dense->numel < dn || sparse->numel < sn)
        return CP_ERR("ERR_RANGE", "INTERACT_DOT_FWD input tensor too small");
    if (!rt_cuda_ensure_plan_recsys_mod(st, CP_E)) return false;
    int slot = rt_alloc_slot_ex(st, DT_F32, on, false, out_h, errbuf, errsz);
    if (slot < 0) return CP_OOM();
    if (on == 0) return true;
    CUdeviceptr pd = dense->dev_ptr, ps_ = sparse->dev_ptr, po = st->slots[slot].dev_ptr;
    void *params[6] = { &pd, &ps_, &po, &B, &T, &D };
    /* One block per batch row with the M vectors staged in shared memory when they fit. */
    uint64_t smem = (uint64_t)(T + 1) * (uint64_t)(D + 1) * 4u;
    bool use_smem = smem <= RT_PR_INTERACT_SMEM_MAX && B <= (int64_t)INT32_MAX;
    if (!rt_pr_launch(st, use_smem ? st->cu.fn_pr_interact_fwd_smem : st->cu.fn_pr_interact_fwd,
                      use_smem ? (unsigned int)B : rt_cuda_grid_1d((uint64_t)on, 256u), 1u, 1u, 256u, 1u,
                      use_smem ? (unsigned int)smem : 0u, params, "INTERACT_DOT_FWD", CP_E)) {
        rt_free_slot_idx(st, slot); *out_h = 0;
        return false;
    }
    return true;
}

/* INTERACT_DOT_BWD on CUDA: packed [d_dense (B*D) | d_sparse (B*T*D)], bit-identical to the CPU. */
static bool rt_cuda_op_interact_bwd(RtState *st, const RtSlot *dout, const RtSlot *dense, const RtSlot *sparse,
                                    int64_t B, int64_t T, int64_t D,
                                    uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    if (!dout || !dense || !sparse) return CP_ERR("ERR_STALE_HANDLE", "stale INTERACT_DOT_BWD handle");
    if (!dout->is_cuda || !dense->is_cuda || !sparse->is_cuda ||
        dout->dtype != DT_F32 || dense->dtype != DT_F32 || sparse->dtype != DT_F32)
        return CP_ERR("ERR_INVALID_ARG", "INTERACT_DOT_BWD requires f32 CUDA inputs");
    int64_t P = 0, od = 0, dn = 0, sn = 0, don = 0, pn = 0;
    if (!rt_interact_compute_dims(B, T, D, &P, &od, &dn, &sn, &don) || __builtin_add_overflow(dn, sn, &pn))
        return CP_ERR("ERR_INVALID_ARG", "INTERACT_DOT_BWD invalid or overflowing dims");
    if (dout->numel < don || dense->numel < dn || sparse->numel < sn)
        return CP_ERR("ERR_RANGE", "INTERACT_DOT_BWD input tensor too small");
    if (!rt_cuda_ensure_plan_recsys_mod(st, CP_E)) return false;
    int slot = rt_alloc_slot_ex(st, DT_F32, pn, false, out_h, errbuf, errsz);
    if (slot < 0) return CP_OOM();
    if (pn == 0) return true;
    CUdeviceptr pdo = dout->dev_ptr, pd = dense->dev_ptr, ps_ = sparse->dev_ptr, po = st->slots[slot].dev_ptr;
    void *params[7] = { &pdo, &pd, &ps_, &po, &B, &T, &D };
    uint64_t smem = ((uint64_t)(T + 1) * (uint64_t)(D + 1) + (uint64_t)P) * 4u;
    bool use_smem = smem <= RT_PR_INTERACT_SMEM_MAX && B <= (int64_t)INT32_MAX;
    if (!rt_pr_launch(st, use_smem ? st->cu.fn_pr_interact_bwd_smem : st->cu.fn_pr_interact_bwd,
                      use_smem ? (unsigned int)B : rt_cuda_grid_1d((uint64_t)pn, 256u), 1u, 1u, 256u, 1u,
                      use_smem ? (unsigned int)smem : 0u, params, "INTERACT_DOT_BWD", CP_E)) {
        rt_free_slot_idx(st, slot); *out_h = 0;
        return false;
    }
    return true;
}

/* GEMM_EPI cuBLASLt fused bias/relu+bias fast path (1=ran, 0=fallback, -1=error). */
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
                              CP_E);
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
    } else if (!rt_lt_maybe_tune_hot(st, bufs, hit, false, a, b, NULL, (RtSlot *)bias, NULL, CP_E)) {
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

/* GEMM_EPI on CUDA: cuBLASLt fused bias/relu+bias, else cuBLAS GEMM + PTX epilogue. */
static bool rt_cuda_op_gemm_epi(RtState *st, const char *act_str, const RtSlot *a, const RtSlot *b,
                                const RtSlot *bias, const RtSlot *res, int64_t M, int64_t N, int64_t K,
                                bool trans_a, bool trans_b,
                                uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    RtGemmEpiAct act = RT_EPI_NONE;
    if (!rt_parse_gemm_epi_act(act_str, &act))
        return CP_ERR("BAD_OP", "unknown GEMM_EPI activation");
    if (!a || !b || !a->is_cuda || !b->is_cuda || a->dtype != DT_F32 || b->dtype != DT_F32 ||
        (bias && (!bias->is_cuda || bias->dtype != DT_F32)) || (res && (!res->is_cuda || res->dtype != DT_F32)))
        return CP_ERR("BAD_DTYPE", "GEMM_EPI requires f32 tensors");
    if (act == RT_EPI_RELU_BWD && (!res || bias != NULL))
        return CP_ERR("ERR_INVALID_ARG", "GEMM_EPI relu_bwd requires res and no bias");
    int64_t mk = 0, kn = 0, mn = 0;
    if (M < 0 || N < 0 || K < 0 || __builtin_mul_overflow(M, K, &mk) || __builtin_mul_overflow(K, N, &kn) ||
        __builtin_mul_overflow(M, N, &mn) || a->numel < mk || b->numel < kn ||
        (bias && bias->numel < N) || (res && res->numel < mn))
        return CP_ERR("SHAPE_MISMATCH", "GEMM_EPI shape mismatch");
    if (!st->cublas.loaded)
        return CP_ERR("ERR_CUDA", "GEMM_EPI on CUDA requires cuBLAS");
    if (!rt_cuda_ensure_plan_recsys_mod(st, CP_E)) return false;
    int slot = rt_alloc_slot_ex(st, DT_F32, mn, false, out_h, errbuf, errsz);
    if (slot < 0) return rt_cuda_plan_err(errcode, NULL, 0, "ALLOC_FAIL", "");
    if (mn == 0) return true;
    RtSlot *out = &st->slots[slot];
    bool k1 = (K == 1);
    int lt_rc = k1 ? 0 : rt_pr_lt_gemm_epi(st, act, a, b, bias, res, out, M, N, K, trans_a, trans_b, CP_E);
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
                      params, "GEMM_EPI epilogue", CP_E)) {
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

/* Device temporaries for POP_LT_GEMM (plan-owned scratch or pooled slots). */
typedef struct {
    RtState *st; RtCudaScratch *sc; bool pooled; size_t off; int n;
    uint64_t hs[4]; RtSlot views[4];
} RtPrLtTmp;
static size_t rt_pr_lt_tmp_bytes(RtDtype dt, int64_t n) {
    return ((size_t)n * rt_dtype_size(dt) + 255u) & ~(size_t)255u;
}
static bool rt_pr_lt_tmp_begin(RtPrLtTmp *t, RtState *st, RtCudaScratch *sc, size_t need,
                               char *errcode, char *errbuf, size_t errsz) {
    memset(t, 0, sizeof(*t)); t->st = st; t->sc = sc;
    t->pooled = !sc || (st->cu.is_capturing && !st->plan_own_capture);
    if (t->pooled || need == 0) return true;
    bool fresh = false;
    return rt_cuda_scratch_ensure(st, sc, need, &fresh, CP_E);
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
    return rt_pr_tmp_get_ctx(t, dt, n, "LT_GEMM", CP_E);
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
                                 CP_E);
    if (rc == 0) {
        /* The legacy kernels use unconditional vector accesses; slots and scratch views are 256-byte aligned. */
        if (((src->dev_ptr | dst->dev_ptr) & (CUdeviceptr)15) != 0) {
            if (st->cu.is_capturing) rt_cgraph_mark_failed(st);
            if (errcode) strcpy(errcode, "ERR_UNSUPPORTED");
            if (errbuf && errsz > 0) snprintf(errbuf, errsz, "%s: unaligned legacy cast", what);
            return false;
        }
        rc = rt_cuda_half_legacy_launch(st, src->dtype, dst->dtype, src->dev_ptr, dst->dev_ptr, (uint64_t)dst->numel,
                                        CP_E) ? 1 : -1;
    }
    if (rc < 0) rt_cgraph_mark_failed(st);
    return rc > 0;
}

static bool rt_pr_lt_cast_into(RtState *st, const RtSlot *src, RtSlot *dst, char *errcode, char *errbuf, size_t errsz) {
    return rt_pr_cast_into_ctx(st, src, dst, "LT_GEMM", CP_E);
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
        return CP_ERR("BAD_DTYPE", "LT_GEMM needs matching f32 / bf16 / f16 CUDA A and B");
    bool is_bgrad = ep == RT_LT_BGRADB || ep == RT_LT_DRELU_BGRAD;
    bool need_aux = ep == RT_LT_DRELU_BGRAD;
    if (rt_lt_ep_takes_bias(ep) != (bias != NULL) || (c_in && !rt_lt_ep_forward(ep)) ||
        (need_aux != (aux != NULL)) || (is_bgrad && (bias == a || bias == b || bias == aux || bias->is_kv_pool)))
        return CP_ERR("ERR_INVALID_ARG", "LT_GEMM operand mismatch or alias");
    if (M <= 0 || N <= 0 || K <= 0 || M > INT_MAX || N > INT_MAX || K > INT_MAX ||
        __builtin_mul_overflow(M, K, &mk) || __builtin_mul_overflow(K, N, &kn) || __builtin_mul_overflow(M, N, &mn) ||
        a->numel < mk || b->numel < kn || (bias && bias->numel < N) || (c_in && c_in->numel < mn))
        return CP_ERR("SHAPE_MISMATCH", "LT_GEMM shape mismatch");
    if (need_aux) {
        int64_t aux_ld = (N + 127) & ~INT64_C(127);
        int64_t aux_len = 0;
        if (!aux->is_cuda || aux->dtype != DT_U8 || __builtin_mul_overflow(M, aux_ld / 8, &aux_len) ||
            aux->numel < aux_len)
            return CP_ERR("SHAPE_MISMATCH", "LT_GEMM drelu_bgrad aux mask mismatch");
    }
    if (!st->cublas.loaded)
        return CP_ERR("ERR_CUDA", "LT_GEMM on CUDA requires cuBLAS");
    return true;
}

/* POP_LT_GEMM / LT_GEMM_ACC evaluation request. */
typedef struct {
    RtLtEpilogue ep; int tf32; RtSlot *a, *b, *bias, *c_in, *aux, *out;
    int64_t M, N, K; bool ta, tb; RtCudaScratch *sc;
} RtPrLtReq;
/* cuBLASLt / fused mma route (1=ran, 0=fallback, -1=error). */
static int rt_pr_lt_gemm_lt(RtState *st, const RtPrLtReq *q, char *errcode, char *errbuf, size_t errsz) {
    const char *no_lt = getenv("ALIEN_ML_PLAN_LT_GEMM_NO_LT");
    if (st->cu.is_mock || (no_lt && no_lt[0] && strcmp(no_lt, "0") != 0)) return 0;
    RtDtype dt = q->a->dtype;
    if (q->c_in && q->c_in->dtype != dt) return 0;
    bool is_bgrad = q->ep == RT_LT_BGRADB || q->ep == RT_LT_DRELU_BGRAD;
    bool dry_bgrad = is_bgrad && st->plan_warmup_dry;
    bool cast_bias = q->bias && (q->bias->dtype != dt || dry_bgrad);
    bool cast_out = q->out->dtype != dt;
    size_t need = (cast_bias ? rt_pr_lt_tmp_bytes(dt, q->N) : 0) +
                  (cast_out ? rt_pr_lt_tmp_bytes(dt, q->M * q->N) : 0);
    RtPrLtTmp t;
    if (!rt_pr_lt_tmp_begin(&t, st, q->sc, need, CP_E)) return -1;
    RtSlot *lb = cast_bias ? rt_pr_lt_tmp_get(&t, dt, q->N, CP_E) : q->bias;
    RtSlot *lc = q->c_in;
    RtSlot *d = cast_out ? rt_pr_lt_tmp_get(&t, dt, q->M * q->N, CP_E) : q->out;
    if ((cast_bias && !lb) || !d ||
        (cast_bias && !is_bgrad && !rt_pr_lt_cast_into(st, q->bias, lb, CP_E))) {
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
        bool ok = (!cast_out || rt_pr_lt_cast_into(st, d, q->out, CP_E)) &&
                  (!(cast_bias && is_bgrad && !dry_bgrad) || rt_pr_lt_cast_into(st, lb, q->bias, CP_E));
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

/* Reference route: cuBLAS GEMM + cast + f32 PTX epilogue + output cast. */
static bool rt_pr_lt_gemm_classic(RtState *st, const RtPrLtReq *q, char *errcode, char *errbuf, size_t errsz) {
    if (q->ep == RT_LT_BGRADB || q->ep == RT_LT_DRELU_BGRAD)
        return CP_ERR("ERR_UNSUPPORTED", "LT_GEMM bgradb/drelu_bgrad requires cuBLASLt");
    RtDtype dt = q->a->dtype, odt = q->out->dtype;
    int64_t mn = q->M * q->N;
    RtGemmEpiAct act = rt_pr_lt_epi_act(q->ep);
    bool epi = q->bias || q->c_in || act != RT_EPI_NONE;
    if (epi && !st->cu.fn_pr_gemm_epi)
        return CP_ERR("ERR_CAPTURE", "LT_GEMM epilogue module is not loaded");
    bool g_tmp = dt != odt;                                  /* G cannot be the result buffer */
    bool w_tmp = epi && dt != DT_F32 && odt != DT_F32;      /* f32 work buffer distinct from G and the result */
    bool b_tmp = q->bias && q->bias->dtype != DT_F32;
    bool c_tmp = q->c_in && q->c_in->dtype != DT_F32;
    size_t need = (g_tmp ? rt_pr_lt_tmp_bytes(dt, mn) : 0) + (w_tmp ? rt_pr_lt_tmp_bytes(DT_F32, mn) : 0) +
                  (b_tmp ? rt_pr_lt_tmp_bytes(DT_F32, q->N) : 0) + (c_tmp ? rt_pr_lt_tmp_bytes(DT_F32, mn) : 0);
    RtPrLtTmp t;
    if (!rt_pr_lt_tmp_begin(&t, st, q->sc, need, CP_E)) return false;
    RtSlot *g = g_tmp ? rt_pr_lt_tmp_get(&t, dt, mn, CP_E) : q->out;
    RtSlot *w = !epi ? NULL : dt == DT_F32 ? g : odt == DT_F32 ? q->out : rt_pr_lt_tmp_get(&t, DT_F32, mn, CP_E);
    RtSlot *bf = b_tmp ? rt_pr_lt_tmp_get(&t, DT_F32, q->N, CP_E) : q->bias;
    RtSlot *cf = c_tmp ? rt_pr_lt_tmp_get(&t, DT_F32, mn, CP_E) : q->c_in;
    bool ok = g && (!epi || w) && (!b_tmp || bf) && (!c_tmp || cf);
    if (ok && !rt_cublas_gemm(st, q->a, q->b, g, q->M, q->N, q->K, q->ta, q->tb, errbuf, errsz)) {
        if (errcode) strcpy(errcode, "ERR_CUDA");
        ok = false;
    }
    if (ok && epi && w != g) ok = rt_pr_lt_cast_into(st, g, w, CP_E);
    if (ok && b_tmp) ok = rt_pr_lt_cast_into(st, q->bias, bf, CP_E);
    if (ok && c_tmp) ok = rt_pr_lt_cast_into(st, q->c_in, cf, CP_E);
    if (ok && epi) {
        CUdeviceptr pc = w->dev_ptr, pb = bf ? bf->dev_ptr : (CUdeviceptr)0;
        CUdeviceptr pr = cf ? cf->dev_ptr : (CUdeviceptr)0, pa = 0, pbb = 0;
        int64_t M = q->M, N = q->N;
        int32_t ai = (int32_t)act;
        void *params[8] = { &pc, &pb, &pr, &M, &N, &ai, &pa, &pbb };
        ok = rt_pr_launch(st, st->cu.fn_pr_gemm_epi, rt_cuda_grid_1d_capped((uint64_t)mn, 256u), 1u, 1u, 256u, 1u,
                          0u, params, "LT_GEMM epilogue", CP_E);
    }
    RtSlot *res = epi ? w : g;
    if (ok && res != q->out) ok = rt_pr_lt_cast_into(st, res, q->out, CP_E);
    rt_pr_lt_tmp_end(&t);
    return ok;
}

/* POP_LT_GEMM / LT_GEMM_ACC on CUDA: out = cast_odt(act(op(A) @ op(B) (+ C_in) (+ bias))), or bgradb / drelu_bgrad. */
static bool rt_cuda_op_lt_gemm(RtState *st, RtLtEpilogue ep, int tf32, RtDtype odt, RtSlot *a, RtSlot *b,
                               RtSlot *bias, RtSlot *c_in, RtSlot *aux, bool has_odt, int64_t M, int64_t N,
                               int64_t K, bool ta, bool tb, int *route, RtCudaScratch *sc, uint64_t *out_h,
                               char *errcode, char *errbuf, size_t errsz) {
    if (!has_odt) odt = a ? a->dtype : DT_F32;
    if (!rt_pr_lt_gemm_check(st, ep, odt, a, b, bias, c_in, aux, M, N, K, CP_E)) return false;
    if (!st->cu.is_capturing && !rt_cuda_ensure_plan_recsys_mod(st, CP_E)) return false;
    int slot = rt_alloc_slot(st, odt, M * N, out_h, errbuf, errsz);
    if (slot < 0) return rt_cuda_plan_err(errcode, NULL, 0, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_OOM", "");
    RtPrLtReq q = {.ep = ep, .tf32 = tf32, .a = a, .b = b, .bias = bias, .c_in = c_in, .aux = aux,
                   .out = &st->slots[slot], .M = M, .N = N, .K = K, .ta = ta, .tb = tb, .sc = sc};
    int rc = *route == 2 ? 0 : rt_pr_lt_gemm_lt(st, &q, CP_E);
    if (rc == 0 && st->cu.is_capturing && *route == 1) {
        CP_ERR("ERR_CAPTURE", "LT_GEMM cuBLASLt route changed inside capture");
        rc = -1;
    }
    if (rc == 0) {
        rc = rt_pr_lt_gemm_classic(st, &q, CP_E) ? 2 : -1;
    }
    if (rc < 0) { rt_free_slot_idx(st, slot); *out_h = 0; return false; }
    if (!st->cu.is_capturing) *route = rc;
    return true;
}
/* Overflow-checked 256-byte-aligned scratch size for n elements of dt. */
static bool rt_bmm_ex_tmp_bytes(RtDtype dt, int64_t n, size_t *out) {
    if (n < 0) return false;
    size_t es = rt_dtype_size(dt), raw = 0, padded = 0;
    if (es == 0 || __builtin_mul_overflow((size_t)n, es, &raw) || raw > RT_MAX_SLOT_BYTES ||
        __builtin_add_overflow(raw, (size_t)255u, &padded)) return false;
    *out = padded & ~(size_t)255u;
    return true;
}

/* Generic CUDA BMM_EX via cublasGemmStridedBatchedEx: C[B,M,N] = alpha * op(A) @ op(B) (bf16/f16 -> f32/bf16/f16). */
static bool rt_cuda_op_bmm_ex(RtState *st, RtSlot *a, RtSlot *b,
                              int64_t B, int64_t M, int64_t N, int64_t K,
                              bool ta, bool tb, RtDtype out_dt, float alpha,
                              RtCudaScratch *sc, uint64_t *out_h,
                              char *errcode, char *errbuf, size_t errsz) {
    if (!st || !st->is_cuda || !st->cu.loaded || !st->cublas.loaded ||
        !st->cublas.cublasGemmStridedBatchedEx) {
        return CP_ERR("ERR_NO_CUDA",
                                "cublasGemmStridedBatchedEx not initialized for CUDA BMM_EX");
    }
    if (!a || !b || !a->is_cuda || !b->is_cuda) {
        return CP_ERR("ERR_INVALID_ARG",
                                "CUDA BMM_EX requires CUDA input slots");
    }
    if ((a->dtype != DT_BF16 && a->dtype != DT_F16) ||
        (b->dtype != DT_BF16 && b->dtype != DT_F16)) {
        return CP_ERR("BAD_DTYPE",
                                "BMM_EX requires bf16 or f16 input tensors");
    }
    if (out_dt != DT_F32 && out_dt != DT_BF16 && out_dt != DT_F16) {
        return CP_ERR("BAD_DTYPE",
                                "BMM_EX output dtype must be f32, bf16, or f16");
    }
    if (!isfinite(alpha)) {
        return CP_ERR("ERR_INVALID_ARG",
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
        return CP_ERR("SHAPE_MISMATCH",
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
            return CP_ERR("SHAPE_MISMATCH",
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
        return CP_ERR("ERR_INVALID_ARG",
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
    if (!rt_pr_lt_tmp_begin(&t, st, sc, need, CP_E)) {
        rt_free_slot_idx(st, out_slot);
        *out_h = 0;
        if (errcode && !errcode[0]) strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_OOM");
        return false;
    }
    RtSlot *ga = need_f32_ab ? rt_pr_tmp_get_ctx(&t, DT_F32, bmk, "BMM_EX", CP_E) : a;
    RtSlot *gb = (ga && need_f32_ab) ? rt_pr_tmp_get_ctx(&t, DT_F32, bkn, "BMM_EX", CP_E) : b;
    RtSlot *gc = (ga && gb && need_f32_out) ? rt_pr_tmp_get_ctx(&t, DT_F32, bmn, "BMM_EX", CP_E) : out;
    bool ok = ga != NULL && gb != NULL && gc != NULL;
    if (ok && need_f32_ab) ok = rt_pr_cast_into_ctx(st, a, ga, "BMM_EX", CP_E);
    if (ok && need_f32_ab) ok = rt_pr_cast_into_ctx(st, b, gb, "BMM_EX", CP_E);
    if (ok && !rt_cublas_bmm_ex_raw(st, ga, gb, gc, B, M, N, K, ta, tb, alpha, errbuf, errsz)) {
        if (errcode) strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_CUDA");
        ok = false;
    }
    if (ok && need_f32_out) ok = rt_pr_cast_into_ctx(st, gc, out, "BMM_EX", CP_E);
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
        return CP_ERR("ERR_INVALID_ARG", "invalid CUDA padded_to_jagged args");
    if (!rt_cuda_ensure_plan_recsys_mod(st, CP_E)) return false;
    int slot = rt_alloc_slot_ex(st, dense->dtype, ld, false, out_h, errbuf, errsz);
    if (slot < 0) return CP_OOM();
    if (ld == 0) return true;
    int32_t o64 = offsets->dtype == DT_I64, e8 = rt_dtype_size(dense->dtype) == 8;
    CUdeviceptr pd = dense->dev_ptr, po = offsets->dev_ptr, pout = st->slots[slot].dev_ptr;
    void *params[9] = { &pd, &po, &pout, &D, &L, &B, &max_len, &o64, &e8 };
    if (!rt_pr_launch(st, st->cu.fn_pr_p2j, rt_cuda_grid_1d((uint64_t)L, 8u), 1u, 1u, 256u, 1u, 0u,
                      params, "padded_to_jagged", CP_E)) {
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
        return CP_ERR("BAD_ARG", "null HSTU_ATTN input slot");
    if (!Q->is_cuda || !K->is_cuda || !V->is_cuda || !offs->is_cuda || (dO && !dO->is_cuda) || (bias && !bias->is_cuda))
        return CP_ERR("ERR_INVALID_ARG", "CUDA HSTU_ATTN requires CUDA slots");
    if ((Q->dtype != DT_F32 && Q->dtype != DT_BF16) || K->dtype != Q->dtype || V->dtype != Q->dtype ||
        (dO && dO->dtype != Q->dtype))
        return CP_ERR("BAD_DTYPE", "HSTU_ATTN Q/K/V/dO must have matching f32 or bf16 dtype");
    if (!rt_pr_idx_dt(offs->dtype))
        return CP_ERR("BAD_DTYPE", "HSTU_ATTN seq_offsets must be i64 or i32");
    if (bias && bias->dtype != DT_F32)
        return CP_ERR("BAD_DTYPE", "HSTU_ATTN rel_bias must be f32");
    if (B < 0 || total_L < 0 || H <= 0 || D <= 0 || max_S < 0 || norm_mode < 0 || norm_mode > 2 ||
        (causal != 0 && causal != 1) || !isfinite(scale) || fabs(scale) > (double)FLT_MAX)
        return CP_ERR("BAD_ARG", "invalid HSTU_ATTN dimensions or flags");
    if (norm_mode == 0 && max_S <= 0)
        return CP_ERR("BAD_ARG", "HSTU_ATTN norm_mode=0 requires max_S >= 1");
    if (D > 256 || H > 65535 || B > 65535 || max_S > INT32_MAX / 2)
        return CP_ERR("ERR_UNSUPPORTED", "CUDA HSTU_ATTN requires D <= 256, H <= 65535, B <= 65535");
    int64_t hd = 0, n = 0;
    if (__builtin_mul_overflow(H, D, &hd) || __builtin_mul_overflow(total_L, hd, &n) || hd > INT32_MAX)
        return CP_ERR("BAD_ARG", "HSTU_ATTN shape overflow");
    if (Q->numel != n || K->numel != n || V->numel != n || (dO && dO->numel != n))
        return CP_ERR("BAD_SHAPE", "HSTU_ATTN Q/K/V/dO numel mismatch");
    if (offs->numel < 1 || offs->numel - 1 != B)
        return CP_ERR("BAD_SHAPE", "HSTU_ATTN seq_offsets length must be B+1");
    g->n_qkv = n;
    if (bias && bias_H < 0) {
        int64_t Bb = 0, Hb = 0, ss = 0, bh = 0, bn = 0;
        if (!hstu_dense_bias_decode(bias_H, B, H, &Bb, &Hb) || max_S <= 0 || B <= 0)
            return CP_ERR("BAD_ARG",
                                    "HSTU_ATTN dense bias requires bias code in [-4, -1], B >= 1 and max_S >= 1");
        if (Q->dtype != DT_F32)
            return CP_ERR("BAD_DTYPE", "HSTU_ATTN dense bias requires f32 Q/K/V");
        if (__builtin_mul_overflow(max_S, max_S, &ss) || __builtin_mul_overflow(Bb, Hb, &bh) ||
            __builtin_mul_overflow(bh, ss, &bn) || bias->numel != bn)
            return CP_ERR("BAD_SHAPE", "HSTU_ATTN dense bias numel must be Bb * Hb * max_S * max_S");
        g->bmode = 2; g->dBb = Bb == B ? 1 : 0; g->dHb = Hb == H ? 1 : 0;
        g->bias_numel = bn;
    } else if (bias) {
        int64_t blen = 0, bn = 0;
        if ((bias_H != 1 && bias_H != H) || max_S <= 0)
            return CP_ERR("BAD_ARG", "HSTU_ATTN rel_bias requires bias_H in {1, H} and max_S >= 1");
        if (__builtin_mul_overflow(max_S, (int64_t)2, &blen) || __builtin_mul_overflow(bias_H, blen - 1, &bn) ||
            bias->numel != bn)
            return CP_ERR("BAD_SHAPE", "HSTU_ATTN rel_bias numel mismatch");
        g->bmode = 1; g->biasH = (int32_t)bias_H; g->bias_numel = bn;
    } else if (bias_H != 0) {
        return CP_ERR("BAD_ARG", "HSTU_ATTN bias_H must be 0 when rel_bias is none");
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
                          &g, CP_E)) return false;
    if (!rt_cuda_ensure_plan_recsys_mod(st, CP_E)) return false;
    int slot = rt_alloc_slot_ex(st, Q->dtype, g.n_qkv, false, out_h, errbuf, errsz);
    if (slot < 0) return rt_cuda_plan_err(errcode, NULL, 0, "ALLOC_FAIL", "");
    if (g.n_qkv == 0) return true;
    RtSlot *out = &st->slots[slot];
    RtHstuFastArgs fa = { NULL, Q, K, V, offs, bias, &g, B, total_L, H, D, max_S, scale, norm_mode, causal };
    int fr = rt_hstu_fast_fwd(st, &fa, out->dev_ptr, CP_E); /* CR6-W2 */
    if (fr != 0) {
        if (fr < 0) { rt_free_slot_idx(st, slot); *out_h = 0; }
        return fr > 0;
    }
    if (!rt_pr_zero_bytes(st, out->dev_ptr, out->nbytes, CP_E)) {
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
                      g.smem_tiles + g.smem_red, params, "HSTU_ATTN_FWD", CP_E)) {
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
    if (!dO) return CP_ERR("BAD_ARG", "null HSTU_ATTN_BWD dO slot");
    RtPrHstuGeo g;
    if (!rt_pr_hstu_check(dO, Q, K, V, offs, bias, B, total_L, H, D, max_S, bias_H, scale, norm_mode, causal,
                          &g, CP_E)) return false;
    int64_t three = 0, total = 0;
    if (__builtin_mul_overflow(g.n_qkv, (int64_t)3, &three) || __builtin_add_overflow(three, g.bias_numel, &total))
        return CP_ERR("BAD_ARG", "HSTU_ATTN_BWD output size overflow");
    if (!rt_cuda_ensure_plan_recsys_mod(st, CP_E)) return false;
    RtHstuFastArgs fa = { dO, Q, K, V, offs, bias, &g, B, total_L, H, D, max_S, scale, norm_mode, causal };
    int fr = total > 0 ? rt_hstu_fast_bwd(st, &fa, total, out_h, CP_E) : 0; /* CR6-W2 */
    if (fr != 0) return fr > 0;
    int slot = rt_alloc_slot_ex(st, DT_F32, total, false, out_h, errbuf, errsz);
    if (slot < 0) return rt_cuda_plan_err(errcode, NULL, 0, "ALLOC_FAIL", "");
    if (total == 0) return true;
    RtSlot *out = &st->slots[slot];
    if (!rt_pr_zero_bytes(st, out->dev_ptr, out->nbytes, CP_E)) {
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
                      smem_dq, params, "HSTU_ATTN_BWD dq", CP_E) ||
        !rt_pr_launch(st, st->cu.fn_pr_hstu_dkv, g.gx, (unsigned int)H, (unsigned int)B, g.threads, 1u,
                      g.smem_tiles + 2u * g.smem_red, params, "HSTU_ATTN_BWD dkv", CP_E)) {
        rt_free_slot_idx(st, slot); *out_h = 0;
        return false;
    }
    return true;
}
/* CR2-W3 end */

/* CR3-W1 begin: TOPK_F32 (per-row descending f32 top-K with NaN first, -0==+0, stable tie-break). */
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
    if (!x || !idx) return CP_ERR("ERR_STALE_HANDLE", "TOPK_F32 stale handle");
    if (x->dtype != DT_F32 || idx->dtype != DT_I64)
        return CP_ERR("BAD_DTYPE", "TOPK_F32 needs f32 scores and an i64 index tensor");
    if (B < 0 || N < 0 || K < 0 || K > N || N > INT32_MAX || B > INT32_MAX ||
        __builtin_mul_overflow(B, N, &bn) || __builtin_mul_overflow(B, K, &bk) ||
        x->numel != bn || idx->numel != bk)
        return CP_ERR("ERR_INVALID_ARG",
                                "TOPK_F32 needs 0 <= K <= N < 2^31, scores[B*N] and indices[B*K]");
    if (x->is_cuda != st->is_cuda || idx->is_cuda != st->is_cuda)
        return CP_ERR("ERR_INVALID_ARG", "TOPK_F32 tensors are on another backend");
    if (st->is_cuda && K > RT_TOPK_CUDA_MAX_K)
        return CP_ERR("ERR_INVALID_ARG", "CUDA TOPK_F32 supports K <= 1024");
    uint64_t xa = st->is_cuda ? (uint64_t)x->dev_ptr : (uint64_t)(uintptr_t)x->host_ptr;
    uint64_t ia = st->is_cuda ? (uint64_t)idx->dev_ptr : (uint64_t)(uintptr_t)idx->host_ptr;
    if (x == idx || rt_topk_ranges_overlap(xa, x->nbytes, ia, idx->nbytes))
        return CP_ERR("ERR_INVALID_ARG", "TOPK_F32 indices overlap the scores");
    return true;
}

/* Min-heap sift-down (root = smallest composite). */
static inline void rt_topk_sift_down(uint64_t *h, int64_t n, int64_t i) {
    uint64_t v = h[i];
    for (;;) {
        int64_t c = 2 * i + 1;
        if (c >= n) break;
        if (c + 1 < n && h[c + 1] < h[c]) c++;
        if (h[c] >= v) break;
        h[i] = h[c]; i = c;
    }
    h[i] = v;
}
/* One row top-K via min-heap of composites (key << 32 | ~index), heap-sorted descending. */
static void rt_topk_row(const float *x, int64_t N, int64_t K, uint64_t *h, float *vals, int64_t *idx) {
    int64_t n = 0;
    for (int64_t i = 0; i < N; ++i) {
        uint32_t u; memcpy(&u, &x[i], 4);
        uint64_t c = ((uint64_t)rt_topk_f32_key(u) << 32) | (uint32_t)~(uint32_t)i;
        if (n < K) {
            int64_t j = n++;
            while (j > 0 && h[(j - 1) / 2] > c) { h[j] = h[(j - 1) / 2]; j = (j - 1) / 2; }
            h[j] = c;
        } else if (K > 0 && c > h[0]) { h[0] = c; rt_topk_sift_down(h, n, 0); }
    }
    for (int64_t e = n - 1; e > 0; --e) {
        uint64_t t = h[0]; h[0] = h[e]; h[e] = t;
        rt_topk_sift_down(h, e, 0);
    }
    for (int64_t r = 0; r < n; ++r) {
        uint32_t i = ~(uint32_t)h[r]; memcpy(&vals[r], &x[i], 4); idx[r] = (int64_t)i;
    }
}
typedef struct { const float *x; float *vals; int64_t *idx; uint64_t *heaps; int64_t B, N, K; } RtTopkTask;
static void rt_topk_worker(void *ctx, int tid, int nt) {
    const RtTopkTask *t = (const RtTopkTask *)ctx;
    int64_t r0 = t->B * tid / nt, r1 = t->B * (tid + 1) / nt;
    for (int64_t r = r0; r < r1; ++r)
        rt_topk_row(t->x + r * t->N, t->N, t->K, t->heaps + (size_t)tid * (size_t)t->K,
                    t->vals + r * t->K, t->idx + r * t->K);
}
/* CPU TOPK_F32 reference. */
static bool rt_op_topk_f32(RtState *st, const RtSlot *x, int64_t B, int64_t N, int64_t K, RtSlot *idx,
                           uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    if (!rt_topk_check(st, x, B, N, K, idx, CP_E)) return false;
    int nt = (B >= 2 && B * N >= 65536) ? (int)(B < RT_POOL_MAX_THREADS ? B : RT_POOL_MAX_THREADS) : 1;
    size_t hbytes = 0;
    if (__builtin_mul_overflow((size_t)nt * (size_t)(K > 0 ? K : 1), sizeof(uint64_t), &hbytes))
        return CP_ERR("ERR_INVALID_ARG", "TOPK_F32 scratch overflow");
    uint64_t *heaps = (uint64_t *)malloc(hbytes);
    if (!heaps) return CP_ERR("ALLOC_FAIL", "TOPK_F32 scratch OOM");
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

#define RT_TOPK_FAST_HOST 1
#include "rt_cuda_topk_fast.h"
/* CUDA TOPK_F32: stream-ordered launch (2-pass fast path on wide low-batch, else radix CTA). */
static bool rt_cuda_topk_f32(RtState *st, const RtSlot *x, int64_t B, int64_t N, int64_t K, RtSlot *idx,
                             uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    if (!rt_topk_check(st, x, B, N, K, idx, CP_E)) return false;
    if (B * K == 0) {
        if (rt_alloc_slot_ex(st, DT_F32, 0, false, out_h, errbuf, errsz) < 0)
            return CP_OOM();
        return true;
    }
    if (!rt_cuda_ensure_plan_recsys_mod(st, CP_E)) return false;
    int fr = rt_topk_fast_run(st, x, B, N, K, 1, idx, out_h, CP_E);
    if (fr != 0) return fr > 0;
    if (!st->cu.fn_pr_topk) {
        CUfunction fn = NULL;
        if (st->cu.cuModuleGetFunction(&fn, st->cu.plan_recsys_mod, "alien_topk_f32_radix") != CUDA_SUCCESS || !fn)
            return CP_ERR("ERR_CUDA", "cuModuleGetFunction(alien_topk_f32_radix) failed");
        st->cu.fn_pr_topk = fn;
    }
    int slot = rt_alloc_slot_ex(st, DT_F32, B * K, false, out_h, errbuf, errsz);
    if (slot < 0) return CP_OOM();
    uint32_t n32 = (uint32_t)N, k32 = (uint32_t)K, s32 = 2;
    while (s32 < k32) s32 <<= 1;
    CUdeviceptr px = x->dev_ptr, pv = st->slots[slot].dev_ptr, pi = idx->dev_ptr;
    void *params[6] = { &px, &pv, &pi, &n32, &k32, &s32 };
    CUresult r = st->cu.cuLaunchKernel(st->cu.fn_pr_topk, (unsigned int)B, 1u, 1u, 1024u, 1u, 1u,
                                       0, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) {
        rt_free_slot_idx(st, slot); *out_h = 0;
        return CP_ERR("ERR_CUDA", "TOPK_F32 launch failed");
    }
    st->cuda_launches++;
    return true;
}
/* CR3-W1 end */

/* CR3-W1 begin: batched DtoD copies for PLAN_RUN replays (up to 128 copies/launch via alien_plan_batch_copy). */
typedef struct { CUdeviceptr dst, src; uint64_t nbytes; } RtCudaCopy;
_Static_assert(sizeof(RtCudaCopy) == 24, "batch-copy parameter table entry must be 24 bytes");
#define RT_CUDA_BCOPY_MAX 128
#define RT_CUDA_BCOPY_BIG ((uint64_t)1 << 20)

/* One-time correctness probe (1 = ok, 0 = fallback to copy engine, -1 = session poisoned). */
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
    ok = ok && st->cu.cuLaunchKernel(st->cu.fn_pr_bcopy, 1u, 1u, 1u, 256u, 1u, 1u, 0, st->cu.stream, params, NULL) == CUDA_SUCCESS;
    ok = ok && rt_cuda_sync(st) == CUDA_SUCCESS && st->cu.cuMemcpyDtoH_v2(got, dst, sizeof(got)) == CUDA_SUCCESS &&
         memcmp(got, pat, sizeof(pat)) == 0;
    if (src) rt_cuda_free_dev(st, src, sa);
    if (dst) rt_cuda_free_dev(st, dst, da);
    if (st->poisoned) return -1; /* the probe's own sync failed: no verdict, the session is dead */
    return ok ? 1 : 0;
}

/* 1 if batch-copy kernel is ready, 0 to use copy engine, -1 if session poisoned. Never probes during capture. */
static int rt_cuda_bcopy_ready(RtState *st) {
    char ec[64], eb[256];
    if (st->poisoned) return -1;
    if (st->cu.is_capturing || !rt_cuda_ensure_plan_recsys_mod(st, ec, eb, sizeof(eb))) return st->poisoned ? -1 : 0;
    if (!st->cu.fn_pr_bcopy) {
        CUfunction fn = NULL;
        if (st->cu.cuModuleGetFunction(&fn, st->cu.plan_recsys_mod, "alien_plan_batch_copy") != CUDA_SUCCESS || !fn)
            return 0;
        st->cu.fn_pr_bcopy = fn;
        st->cu.bcopy_probe_state = 0;
    }
    if (st->cu.bcopy_probe_state == 0) {
        int pr = rt_cuda_bcopy_probe(st);
        if (pr < 0) return -1; /* poisoned: not a capability verdict, nothing is cached */
        st->cu.bcopy_probe_state = pr ? 1 : -1;
    }
    return st->cu.bcopy_probe_state == 1 ? 1 : 0;
}

/* Launches one batch of m <= RT_CUDA_BCOPY_MAX entries (zeroes unused tail of fixed 3,072 B param). */
static bool rt_cuda_bcopy_launch(RtState *st, RtCudaCopy *tab, uint32_t m, uint64_t maxb) {
    if (m < RT_CUDA_BCOPY_MAX) memset(tab + m, 0, (size_t)(RT_CUDA_BCOPY_MAX - m) * sizeof(tab[0]));
    uint64_t gy = (maxb + 65535u) / 65536u;
    if (gy < 1) gy = 1;
    if (gy > 32) gy = 32;
    void *params[2] = { tab, &m };
    return st->cu.cuLaunchKernel(st->cu.fn_pr_bcopy, m, (unsigned int)gy, 1u, 256u, 1u, 1u,
                                 0, st->cu.stream, params, NULL) == CUDA_SUCCESS;
}
/* Stream-ordered copies c[0..n); *batches counts batch-kernel launches. */
static bool rt_cuda_copy_many(RtState *st, const RtCudaCopy *c, int n, bool allow_batch, uint64_t *batches) {
    RtCudaCopy tab[RT_CUDA_BCOPY_MAX];
    if (st->poisoned) return false;
    int ready = (allow_batch && n >= 2) ? rt_cuda_bcopy_ready(st) : 0;
    if (ready < 0) return false;
    bool batch = ready == 1;
    uint32_t m = 0; uint64_t maxb = 0;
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
            m = 0; maxb = 0;
        }
    }
    if (m == 1) return st->cu.cuMemcpyDtoDAsync_v2(tab[0].dst, tab[0].src, (size_t)tab[0].nbytes, st->cu.stream) == CUDA_SUCCESS;
    if (m > 1) {
        if (!rt_cuda_bcopy_launch(st, tab, m, maxb)) return false;
        if (batches) (*batches)++;
    }
    return true;
}

/* Batched multi-table EmbeddingBag fwd/bwd + RowwiseAdagrad descriptors, CUDA launchers & CPU refs. */
typedef struct {
    uint64_t p0, p_vals, p_offs, p_w, p_out; /* p0: table(fwd)/dout(bwd); p_out: out(fwd)/dtable(bwd) */
    int64_t  V, D, L, B;
    uint64_t flags, rsv[6]; /* flags: bit0=mean, bit1=has_w, bit2=idx_i64, bit3=off_i64 */
} RtPlanEmbMultiDesc;
_Static_assert(sizeof(RtPlanEmbMultiDesc) == 128, "RtPlanEmbMultiDesc must be 128 B");

typedef struct {
    uint64_t p_w, p_g, p_acc;
    int64_t  V, D;
    uint64_t flags, sr_seed, rsv0; /* flags: bit0=lr_from_state, bit1=w_is_f16_sr */
} RtPlanRwadMultiDesc;
_Static_assert(sizeof(RtPlanRwadMultiDesc) == 64, "RtPlanRwadMultiDesc must be 64 B");

#define RT_PLAN_EMB_F_MEAN      1ULL
#define RT_PLAN_EMB_F_HAS_W     2ULL
#define RT_PLAN_EMB_F_IDX_I64   4ULL
#define RT_PLAN_EMB_F_OFF_I64   8ULL
#define RT_PLAN_RWAD_F_LR_STATE 1ULL
#define RT_PLAN_RWAD_F_F16_SR   2ULL

__attribute__((unused))
static bool rt_cuda_plan_multi_get_fns(RtState *st, CUfunction *fwd, CUfunction *bwd, CUfunction *rwad,
                                       char *ec, char *eb, size_t esz) {
    if (!rt_cuda_ensure_plan_ops_mod(st, ec, eb, esz)) return false;
    CUmodule mod = st->cu.plan_ops_mod;
    if (fwd && !*fwd && st->cu.cuModuleGetFunction(fwd, mod, "alien_plan_emb_bag_multi_f32") != CUDA_SUCCESS)
        return rt_cuda_plan_err(ec, eb, esz, "ERR_CUDA", "cuModuleGetFunction(emb_bag_multi) failed");
    if (bwd && !*bwd && st->cu.cuModuleGetFunction(bwd, mod, "alien_plan_emb_bag_bwd_multi_f32") != CUDA_SUCCESS)
        return rt_cuda_plan_err(ec, eb, esz, "ERR_CUDA", "cuModuleGetFunction(emb_bag_bwd_multi) failed");
    if (rwad && !*rwad && st->cu.cuModuleGetFunction(rwad, mod, "alien_plan_rwad_multi_f32") != CUDA_SUCCESS)
        return rt_cuda_plan_err(ec, eb, esz, "ERR_CUDA", "cuModuleGetFunction(rwad_multi) failed");
    return true;
}

__attribute__((unused))
static bool rt_plan_emb_multi_build_blk(const RtPlanEmbMultiDesc *d, int K, bool is_bwd,
                                        uint64_t *blk, uint32_t *out_nblk, uint32_t *out_gy) {
    if (K < 0 || K > 65535 || (K > 0 && !d) || !out_nblk) return false;
    uint64_t tot = 0;
    for (int t = 0; t < K; ++t) {
        if (d[t].V < 0 || d[t].D < 0 || d[t].L < 0 || d[t].B < 0) return false;
        if (d[t].D == 0 || (is_bwd ? d[t].V == 0 : d[t].B == 0)) continue;
        uint64_t ct = ((uint64_t)d[t].D + 63ULL) / 64ULL;
        if (!is_bwd && (ct > 65535ULL || (uint64_t)d[t].B > (uint64_t)UINT32_MAX)) return false;
        uint64_t cnt = is_bwd ? ct : (uint64_t)d[t].B * ct;
        if (cnt > (uint64_t)INT32_MAX || tot > (uint64_t)INT32_MAX - cnt) return false;
        if (blk) {
            if (is_bwd) { for (uint64_t i = 0; i < ct; ++i) blk[tot + i] = ((uint64_t)(uint32_t)t << 32) | i; }
            else { for (uint64_t b = 0, p = tot; b < (uint64_t)d[t].B; ++b) for (uint64_t c = 0; c < ct; ++c) blk[p++] = ((uint64_t)(uint16_t)t << 48) | ((uint64_t)(uint16_t)c << 32) | (uint32_t)b; }
        }
        tot += cnt;
    }
    *out_nblk = (uint32_t)tot; if (out_gy) *out_gy = 1u;
    return true;
}

__attribute__((unused))
static bool rt_plan_rwad_multi_build_blk(const RtPlanRwadMultiDesc *d, int K, uint64_t *blk, uint32_t *out_nblk) {
    if (K < 0 || (K > 0 && !d) || !out_nblk) return false;
    uint64_t tot = 0;
    for (int t = 0; t < K; ++t) {
        if (d[t].V < 0 || d[t].D < 0) return false;
        if (d[t].V == 0 || d[t].D == 0) continue;
        uint64_t ng = ((uint64_t)d[t].V + 3ULL) / 4ULL;
        if (ng > (uint64_t)UINT32_MAX || tot > (uint64_t)UINT32_MAX - ng) return false;
        if (blk) { for (uint64_t g = 0; g < ng; ++g) blk[tot + g] = ((uint64_t)(uint32_t)t << 32) | g; }
        tot += ng;
    }
    *out_nblk = (uint32_t)tot;
    return true;
}

__attribute__((unused))
static bool rt_cuda_launch_emb_bag_multi_dev(RtState *st, CUfunction fn, CUdeviceptr d_desc, CUdeviceptr d_blk,
                                             uint32_t nblk, uint32_t gy, bool is_bwd,
                                             char *ec, char *eb, size_t esz) {
    if (nblk == 0 || (!is_bwd && gy == 0)) return true;
    void *params[3] = { &d_desc, &d_blk, &nblk };
    if (st->cu.cuLaunchKernel(fn, nblk, is_bwd ? 1u : gy, 1u, 64u, 1u, 1u, 0, st->cu.stream, params, NULL) != CUDA_SUCCESS)
        return rt_cuda_plan_err(ec, eb, esz, "ERR_CUDA", is_bwd ? "emb_bag_bwd_multi launch failed" : "emb_bag_multi launch failed");
    st->cuda_launches++;
    return true;
}

__attribute__((unused))
static bool rt_cuda_launch_rwad_multi_dev(RtState *st, CUfunction fn, CUdeviceptr d_desc, CUdeviceptr d_blk,
                                          CUdeviceptr d_state, uint32_t nblk, float lr, float eps, float wd,
                                          char *ec, char *eb, size_t esz) {
    if (nblk == 0) return true;
    void *params[7] = { &d_desc, &d_blk, &d_state, &nblk, &lr, &eps, &wd };
    if (st->cu.cuLaunchKernel(fn, nblk, 1u, 1u, 128u, 1u, 1u, 0, st->cu.stream, params, NULL) != CUDA_SUCCESS)
        return rt_cuda_plan_err(ec, eb, esz, "ERR_CUDA", "rwad_multi launch failed");
    st->cuda_launches++;
    return true;
}

static inline uint32_t rt_plan_philox4x32_u32(uint32_t c0, uint32_t c1, uint32_t c2, uint32_t c3,
                                              uint32_t k0, uint32_t k1) {
    for (int r = 0; r < 10; ++r) {
        uint64_t p0 = (uint64_t)UINT32_C(0xD2511F53) * c0, p1 = (uint64_t)UINT32_C(0xCD9E8D57) * c2;
        c0 = (uint32_t)(p1 >> 32) ^ c1 ^ k0; c1 = (uint32_t)p1;
        c2 = (uint32_t)(p0 >> 32) ^ c3 ^ k1; c3 = (uint32_t)p0;
        k0 += UINT32_C(0x9E3779B9); k1 += UINT32_C(0xBB67AE85);
    }
    return c0;
}

static inline uint16_t rt_plan_f32_to_f16_sr(float f, uint32_t rnd) {
    uint32_t u; memcpy(&u, &f, 4);
    uint16_t s16 = (uint16_t)((u >> 16) & 0x8000u);
    uint32_t a = u & 0x7FFFFFFFu;
    if (a >= 0x7F800000u) return rt_f32_to_f16(f);
    if (a == 0u) return s16;
    if (a >= 0x47800000u) return (uint16_t)(s16 | 0x7C00u);
    if (a >= 0x38800000u) {
        uint32_t rn = a + (rnd & 0x1FFFu), e32 = (rn >> 23) & 0xFFu;
        return e32 >= 143u ? (uint16_t)(s16 | 0x7C00u) : (uint16_t)(s16 | ((e32 - 112u) << 10) | ((rn >> 13) & 0x3FFu));
    }
    /* Subnormal tail: exact 24-bit mid-bin bounded-precision SR (error <= 2^-25 for all f32). */
    float af; memcpy(&af, &a, 4);
    float sc = af * 16777216.0f; uint32_t q = (uint32_t)sc;
    float fr24 = (sc - (float)q) * 16777216.0f; uint32_t su = (uint32_t)fr24, sk = rnd >> 8;
    if (su > sk || (su == sk && (fr24 - (float)su) > 0.5f)) q++;
    return (uint16_t)(s16 | (uint16_t)q);
}

__attribute__((unused))
static void rt_cpu_emb_bag_multi_f32(const RtPlanEmbMultiDesc *d, int K) {
    for (int ti = 0; ti < K; ++ti) {
        const RtPlanEmbMultiDesc *t = &d[ti];
        if (t->B <= 0 || t->D <= 0) continue;
        const float *tbl = (const float *)(uintptr_t)t->p0, *wt = (const float *)(uintptr_t)t->p_w;
        float *out = (float *)(uintptr_t)t->p_out;
        bool mean = (t->flags & RT_PLAN_EMB_F_MEAN) != 0, hw = (t->flags & RT_PLAN_EMB_F_HAS_W) != 0;
        bool i64 = (t->flags & RT_PLAN_EMB_F_IDX_I64) != 0, o64 = (t->flags & RT_PLAN_EMB_F_OFF_I64) != 0;
        for (int64_t b = 0; b < t->B; ++b) {
            int64_t s = o64 ? ((const int64_t *)(uintptr_t)t->p_offs)[b] : ((const int32_t *)(uintptr_t)t->p_offs)[b];
            int64_t e = o64 ? ((const int64_t *)(uintptr_t)t->p_offs)[b + 1] : ((const int32_t *)(uintptr_t)t->p_offs)[b + 1];
            for (int64_t c = 0; c < t->D; ++c) {
                float acc = 0.0f;
                if (s >= 0 && e <= t->L && s < e) {
                    for (int64_t p = s; p < e; ++p) {
                        int64_t ix = i64 ? ((const int64_t *)(uintptr_t)t->p_vals)[p] : ((const int32_t *)(uintptr_t)t->p_vals)[p];
                        if (ix >= 0 && ix < t->V) { float v = tbl[ix * t->D + c]; if (hw) v *= wt[p]; acc += v; }
                    }
                    if (mean && (e - s) > 1) acc *= (1.0f / (float)(e - s));
                }
                out[b * t->D + c] = acc;
            }
        }
    }
}

__attribute__((unused))
static void rt_cpu_emb_bag_bwd_multi_f32(const RtPlanEmbMultiDesc *d, int K) {
    for (int ti = 0; ti < K; ++ti) {
        const RtPlanEmbMultiDesc *t = &d[ti];
        const float *dout = (const float *)(uintptr_t)t->p0, *wt = (const float *)(uintptr_t)t->p_w;
        float *dtbl = (float *)(uintptr_t)t->p_out;
        bool mean = (t->flags & RT_PLAN_EMB_F_MEAN) != 0, hw = (t->flags & RT_PLAN_EMB_F_HAS_W) != 0;
        bool i64 = (t->flags & RT_PLAN_EMB_F_IDX_I64) != 0, o64 = (t->flags & RT_PLAN_EMB_F_OFF_I64) != 0;
        if (t->V > 0 && t->D > 0) memset(dtbl, 0, (size_t)t->V * (size_t)t->D * sizeof(float));
        if (t->V <= 0 || t->D <= 0 || t->L <= 0 || t->B <= 0) continue;
        for (int64_t b = 0; b < t->B; ++b) {
            int64_t s = o64 ? ((const int64_t *)(uintptr_t)t->p_offs)[b] : ((const int32_t *)(uintptr_t)t->p_offs)[b];
            int64_t e = o64 ? ((const int64_t *)(uintptr_t)t->p_offs)[b + 1] : ((const int32_t *)(uintptr_t)t->p_offs)[b + 1];
            if (s < 0 || e > t->L || s >= e) continue;
            float inv = (mean && (e - s) > 1) ? (1.0f / (float)(e - s)) : 1.0f;
            for (int64_t p = s; p < e; ++p) {
                int64_t ix = i64 ? ((const int64_t *)(uintptr_t)t->p_vals)[p] : ((const int32_t *)(uintptr_t)t->p_vals)[p];
                if (ix < 0 || ix >= t->V) continue;
                float pw = hw ? wt[p] : 1.0f;
                for (int64_t c = 0; c < t->D; ++c) {
                    float g = dout[b * t->D + c]; if (mean && (e - s) > 1) g *= inv; if (hw) g *= pw;
                    dtbl[ix * t->D + c] += g;
                }
            }
        }
    }
}

__attribute__((unused))
static void rt_cpu_rwad_multi_f32(const RtPlanRwadMultiDesc *d, int K, const uint8_t *state_buf,
                                  float lr, float eps, float wd) {
    bool has_wd = (wd != 0.0f);
    for (int ti = 0; ti < K; ++ti) {
        const RtPlanRwadMultiDesc *t = &d[ti];
        if (t->V <= 0 || t->D <= 0) continue;
        bool is_f16 = (t->flags & RT_PLAN_RWAD_F_F16_SR) != 0;
        float lr_eff = lr; uint32_t sr_step = 0;
        if (state_buf && (t->flags & RT_PLAN_RWAD_F_LR_STATE)) { double l64; memcpy(&l64, state_buf + 88, 8); lr_eff = (float)l64; }
        if (state_buf && is_f16) { float sf; uint32_t sk = 0; memcpy(&sf, state_buf + 48, 4); memcpy(&sk, state_buf + 76, 4); sr_step = ((isfinite(sf) && sf >= 0.0f && sf <= 16777216.0f) ? (uint32_t)sf : 0u) + sk; }
        const float *g = (const float *)(uintptr_t)t->p_g; float *acc = (float *)(uintptr_t)t->p_acc;
        float *wf32 = (float *)(uintptr_t)t->p_w; uint16_t *wf16 = (uint16_t *)(uintptr_t)t->p_w;
        uint32_t k0 = (uint32_t)t->sr_seed, k1 = (uint32_t)(t->sr_seed >> 32) ^ UINT32_C(0x52574144);
        for (int64_t r = 0; r < t->V; ++r) {
            float ls[32] = {0}; bool any_nz = false; int64_t base = r * t->D;
            for (int64_t c = 0; c < t->D; ++c) {
                float gv = g[base + c]; if (gv != 0.0f) any_nz = true;
                float ge = has_wd ? (gv + wd * (is_f16 ? rt_f16_to_f32(wf16[base + c]) : wf32[base + c])) : gv;
                ls[c & 31] += ge * ge;
            }
            for (int s = 16; s >= 1; s >>= 1) for (int l = 0; l < 32; ++l) if (l < (l ^ s)) ls[l] = ls[l ^ s] = ls[l] + ls[l ^ s];
            float sum_sq = ls[0];
            if (!has_wd && !any_nz) continue;
            float av = acc[r];
            if (sum_sq != 0.0f) { av += sum_sq / (float)t->D; acc[r] = av; }
            float dn = sqrtf(av) + eps, sc = lr_eff / dn;
            bool fast_sc = isfinite(sc) && (lr_eff == 0.0f || sc != 0.0f);
            for (int64_t c = 0; c < t->D; ++c) {
                float gv = g[base + c], wv = is_f16 ? rt_f16_to_f32(wf16[base + c]) : wf32[base + c];
                float ge = has_wd ? (gv + wd * wv) : gv;
                float wn = wv - (fast_sc ? (ge * sc) : (lr_eff * (ge / dn)));
                if (is_f16) wf16[base + c] = rt_plan_f32_to_f16_sr(wn, rt_plan_philox4x32_u32((uint32_t)c, (uint32_t)r, (uint32_t)((uint64_t)r >> 32), sr_step, k0, k1));
                else wf32[base + c] = wn;
            }
        }
    }
}

#endif /* !RT_CUDA_PLAN_OPS_PTX_ONLY */

#undef CP_ERR
#undef CP_OOM
#undef CP_E
#endif /* ALIEN_ML_RT_CUDA_PLAN_OPS_H */
