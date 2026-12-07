/* CR7-W2: 2-pass multi-CTA radix-select CUDA TOPK_F32 for wide low-batch shapes.
 *
 * Part 1 (always): RT_CUDA_TOPK_FAST_PTX_SRC, a PTX 7.0 body (no .version header) that
 * rt_cuda_plan_ops.h appends to RT_CUDA_PLAN_RECSYS_PTX, so the kernels share that module's lazy
 * load, CUDA Graph rules and shutdown unload. Every entry is 0-spill / 0-stack on sm_80/86/90/100.
 *
 *   alien_topk_f32_stage1   Grid = (P, B, 1), block = (512, 1, 1), ~5.3 KiB shared memory.
 *                           Each CTA scans its contiguous 16-byte-aligned N/P slice with v4.b32
 *                           loads (2048 elements/iter; scalar fallback when unaligned or on tail),
 *                           runs 8-bit MSB warp-aggregated radix-select (CAP = 512), sorts <= 512
 *                           candidates with warp-butterfly bitonic sort (or ordered ballot-select
 *                           on >512 ties), and writes K u64 composites (key << 32 | ~orig_idx).
 *   alien_topk_f32_merge    Grid = (B, 1, 1), block = (512, 1, 1), ~5.1 KiB shared memory.
 *                           Loads all M = P * K (<= 4096) u64 composites per row into 8 registers
 *                           per thread, runs register-resident 8-bit MSB radix-select (falling
 *                           through to ~orig_idx radix-select if >512 candidates tie at the K-th
 *                           key), sorts <= 512 survivors with warp-butterfly bitonic sort, fetches
 *                           exact original f32 bits from x, and writes vals[B, K] and idx[B, K].
 *
 * Semantics are bit-identical to alien_topk_f32_radix and CPU rt_op_topk_f32:
 *   - NaN (any sign/payload) maps to key 0xFFFFFFFF (highest for largest=1, lowest for largest=0),
 *   - -0.0 and +0.0 map to the same key (0x80000000 for largest=1),
 *   - Ties break by smallest original index (~orig_idx descending),
 *   - Output f32 values preserve the exact original bit pattern from x.
 *
 * Part 2 (with rt_common.h): per-session (RtState*, CUcontext, CUmodule) CUfunction cache,
 * refreshed by rt_cuda_ensure_plan_recsys_mod and cleared by rt_topk_fast_unbind on shutdown.
 * Part 3 (RT_TOPK_FAST_HOST): host dispatch used by rt_cuda_topk_f32.
 * ALIEN_ML_TOPK_FAST=0 disables the fast kernels (single-CTA radix path), 1 (default) enables
 * them, 2 additionally fails an eligible call when the fast kernels are unavailable. */

#ifndef RT_CUDA_TOPK_FAST_PTX_DONE
#define RT_CUDA_TOPK_FAST_PTX_DONE 1

#define RT_TKF_CAP "512"

/* Compute TOPK key(U) -> %r31 (flips bits if %r9 == 0 for largest=0). Clobbers %r30, %r32, %p5, %p6. */
#define RT_TKF_KEY(U) \
    "  and.b32 %r30, " U ", 0x7FFFFFFF;\n" \
    "  setp.gt.u32 %p5, %r30, 0x7F800000;\n" \
    "  setp.eq.u32 %p6, %r30, 0;\n" \
    "  selp.b32 %r31, 0, " U ", %p6;\n" \
    "  shr.s32 %r32, %r31, 31;\n" \
    "  or.b32 %r32, %r32, 0x80000000;\n" \
    "  xor.b32 %r31, %r31, %r32;\n" \
    "  selp.b32 %r31, 0xFFFFFFFF, %r31, %p5;\n" \
    "  setp.eq.u32 %p5, %r9, 0;\n" \
    "  @%p5 not.b32 %r31, %r31;\n"

/* Warp-aggregated 8-bit histogram update for key in KEYREG under valid pred PV.
 * Uses %r10=prefix, %r12=mask, %r17=shift, %r13=hist_base, %r8=lanemask_lt. */
#define RT_TKF_HIST_KEY(KEYREG, PV) \
    "  xor.b32 %r33, " KEYREG ", %r10;\n" \
    "  and.b32 %r33, %r33, %r12;\n" \
    "  setp.eq.u32 %p7, %r33, 0;\n" \
    "  and.pred %p7, %p7, " PV ";\n" \
    "  shr.b32 %r34, " KEYREG ", %r17;\n" \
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

#define RT_TKF_HIST(U, PV) RT_TKF_KEY(U) RT_TKF_HIST_KEY("%r31", PV)

/* Warp-aggregated compaction of one element (U, PV, IDX) into tk1_cand when key >= %r10. */
#define RT_TKF_COMP(U, PV, IDX) \
    RT_TKF_KEY(U) \
    "  setp.ge.u32 %p7, %r31, %r10; and.pred %p7, %p7, " PV ";\n" \
    "  vote.sync.ballot.b32 %r40, %p7, 0xFFFFFFFF;\n" \
    "  popc.b32 %r41, %r40; and.b32 %r42, %r40, %r8; popc.b32 %r42, %r42;\n" \
    "  mov.u32 %r43, 0; setp.ne.u32 %p8, %r41, 0; setp.eq.u32 %p9, %r6, 0; and.pred %p8, %p8, %p9;\n" \
    "  @%p8 atom.shared.add.u32 %r43, [%r16+12], %r41;\n" \
    "  shfl.sync.idx.b32 %r43, %r43, 0, 31, 0xFFFFFFFF;\n" \
    "  add.u32 %r43, %r43, %r42; shl.b32 %r43, %r43, 3; add.u32 %r43, %r43, %r14;\n" \
    "  not.b32 %r44, " IDX "; mov.b64 %rd9, {%r44, %r31};\n" \
    "  @%p7 st.shared.u64 [%r43], %rd9;\n"

/* Inclusive warp scan of REG via shfl.up. */
#define RT_TKF_SCAN(REG, T) \
    "  shfl.sync.up.b32 " T "|%p9, " REG ", 1, 0, 0xFFFFFFFF;\n  @%p9 add.u32 " REG ", " REG ", " T ";\n" \
    "  shfl.sync.up.b32 " T "|%p9, " REG ", 2, 0, 0xFFFFFFFF;\n  @%p9 add.u32 " REG ", " REG ", " T ";\n" \
    "  shfl.sync.up.b32 " T "|%p9, " REG ", 4, 0, 0xFFFFFFFF;\n  @%p9 add.u32 " REG ", " REG ", " T ";\n" \
    "  shfl.sync.up.b32 " T "|%p9, " REG ", 8, 0, 0xFFFFFFFF;\n  @%p9 add.u32 " REG ", " REG ", " T ";\n" \
    "  shfl.sync.up.b32 " T "|%p9, " REG ", 16, 0, 0xFFFFFFFF;\n  @%p9 add.u32 " REG ", " REG ", " T ";\n"

/* Warp-0 digit walk over one bin (count Q, bin b0 - J). */
#define RT_TKF_WALK(Q, J) \
    "  add.u32 %r57, %r54, " Q ";\n" \
    "  setp.ge.u32 %p12, %r57, %r11;\n" \
    "  setp.eq.u32 %p13, %r55, 0;\n" \
    "  and.pred %p12, %p12, %p13;\n" \
    "  @%p12 sub.u32 %r56, %r53, " J ";\n" \
    "  @%p12 mov.u32 %r60, " Q ";\n" \
    "  @%p12 mov.u32 %r55, 1;\n" \
    "  setp.eq.u32 %p13, %r55, 0;\n" \
    "  @%p13 mov.u32 %r54, %r57;\n"

/* Load 4 contiguous elements at base + tid*4 (v4.b32 when row_ptr is 16B-aligned and i3 < end). */
#define RT_TKF_LOAD4(LBL) \
    "  shl.b32 %r20, %r3, 2; add.u32 %r20, %r18, %r20;\n" \
    "  add.u32 %r21, %r20, 1; add.u32 %r22, %r20, 2; add.u32 %r23, %r20, 3;\n" \
    "  setp.lt.u32 %p1, %r20, %r5; setp.lt.u32 %p2, %r21, %r5;\n" \
    "  setp.lt.u32 %p3, %r22, %r5; setp.lt.u32 %p4, %r23, %r5;\n" \
    "  mov.b32 %r24, 0; mov.b32 %r25, 0; mov.b32 %r26, 0; mov.b32 %r27, 0;\n" \
    "  mul.wide.u32 %rd4, %r20, 4; add.s64 %rd4, %rd3, %rd4;\n" \
    "  and.pred %p5, %p4, %p15;\n" \
    "  @%p5 ld.global.nc.v4.b32 {%r24, %r25, %r26, %r27}, [%rd4];\n" \
    "  @%p5 bra " LBL ";\n" \
    "  @%p1 ld.global.nc.b32 %r24, [%rd4];\n" \
    "  @%p2 ld.global.nc.b32 %r25, [%rd4+4];\n" \
    "  @%p3 ld.global.nc.b32 %r26, [%rd4+8];\n" \
    "  @%p4 ld.global.nc.b32 %r27, [%rd4+12];\n" \
    LBL ":\n"

/* One warp-butterfly bitonic compare-swap of u64 %rd10 with lane ^ J.
 * ASC_PRED is true iff this lane is in an ascending segment ((tid & K) != 0).
 * Keeps max(%rd10, partner) iff (ASC_PRED == ((tid & J) != 0)), else min. */
#define RT_TKF_BFLY_STEP(J, ASC_PRED) \
    "  mov.b64 {%r22, %r23}, %rd10;\n" \
    "  shfl.sync.bfly.b32 %r24, %r22, " J ", 31, 0xFFFFFFFF;\n" \
    "  shfl.sync.bfly.b32 %r25, %r23, " J ", 31, 0xFFFFFFFF;\n" \
    "  mov.b64 %rd11, {%r24, %r25};\n" \
    "  and.b32 %r26, %r3, " J "; setp.ne.u32 %p2, %r26, 0;\n" \
    "  xor.pred %p3, " ASC_PRED ", %p2;\n" \
    "  max.u64 %rd12, %rd10, %rd11; min.u64 %rd13, %rd10, %rd11;\n" \
    "  selp.b64 %rd10, %rd13, %rd12, %p3;\n"

/* Descending warp-butterfly bitonic sort of shared u64 BASE[0..LEN-1] (32 <= LEN <= 512, pow2)
 * using 512 threads (%r3 = tid). Stages k=2..32 run 100% in registers (0 bar.sync); stages
 * k=64..LEN use shared memory only for j>=32 and warp-butterfly for j=16,8,4,2,1. */
#define RT_TKF_BITONIC_512(BASE, LEN, PFX) \
    "  shl.b32 %r28, %r3, 3; add.u32 %r28, %r28, " BASE ";\n" \
    "  setp.lt.u32 %p0, %r3, " LEN "; mov.b64 %rd10, 0;\n" \
    "  @%p0 ld.shared.u64 %rd10, [%r28];\n" \
    /* k = 2: j = 1 */ \
    "  and.b32 %r21, %r3, 2; setp.ne.u32 %p1, %r21, 0;\n" \
    RT_TKF_BFLY_STEP("1", "%p1") \
    /* k = 4: j = 2, 1 */ \
    "  and.b32 %r21, %r3, 4; setp.ne.u32 %p1, %r21, 0;\n" \
    RT_TKF_BFLY_STEP("2", "%p1") RT_TKF_BFLY_STEP("1", "%p1") \
    /* k = 8: j = 4, 2, 1 */ \
    "  and.b32 %r21, %r3, 8; setp.ne.u32 %p1, %r21, 0;\n" \
    RT_TKF_BFLY_STEP("4", "%p1") RT_TKF_BFLY_STEP("2", "%p1") RT_TKF_BFLY_STEP("1", "%p1") \
    /* k = 16: j = 8, 4, 2, 1 */ \
    "  and.b32 %r21, %r3, 16; setp.ne.u32 %p1, %r21, 0;\n" \
    RT_TKF_BFLY_STEP("8", "%p1") RT_TKF_BFLY_STEP("4", "%p1") RT_TKF_BFLY_STEP("2", "%p1") RT_TKF_BFLY_STEP("1", "%p1") \
    /* k = 32: j = 16, 8, 4, 2, 1 */ \
    "  and.b32 %r21, %r3, 32; setp.ne.u32 %p1, %r21, 0;\n" \
    RT_TKF_BFLY_STEP("16", "%p1") RT_TKF_BFLY_STEP("8", "%p1") RT_TKF_BFLY_STEP("4", "%p1") \
    RT_TKF_BFLY_STEP("2", "%p1") RT_TKF_BFLY_STEP("1", "%p1") \
    "  @%p0 st.shared.u64 [%r28], %rd10;\n" \
    "  bar.sync 0;\n" \
    /* k = 64 .. LEN */ \
    "  mov.u32 %r20, 64;\n" \
    PFX "_BK:\n" \
    "  setp.gt.u32 %p4, %r20, " LEN "; @%p4 bra " PFX "_BDONE;\n" \
    "  shr.u32 %r21, %r20, 1;\n" \
    PFX "_BJ:\n" \
    "  setp.lt.u32 %p4, %r21, 32; @%p4 bra " PFX "_BWARP;\n" \
    "  xor.b32 %r22, %r3, %r21; setp.gt.u32 %p1, %r22, %r3; and.pred %p1, %p1, %p0;\n" \
    "  shl.b32 %r24, %r22, 3; add.u32 %r24, %r24, " BASE ";\n" \
    "  mov.b64 %rd10, 0; mov.b64 %rd11, 0;\n" \
    "  @%p1 ld.shared.u64 %rd10, [%r28]; @%p1 ld.shared.u64 %rd11, [%r24];\n" \
    "  and.b32 %r25, %r3, %r20; setp.eq.u32 %p3, %r25, 0; setp.ne.u32 %p6, %r25, 0;\n" \
    "  setp.lt.u64 %p4, %rd10, %rd11; setp.gt.u64 %p5, %rd10, %rd11;\n" \
    "  and.pred %p4, %p4, %p3; and.pred %p5, %p5, %p6; or.pred %p4, %p4, %p5; and.pred %p4, %p4, %p1;\n" \
    "  @%p4 st.shared.u64 [%r28], %rd11; @%p4 st.shared.u64 [%r24], %rd10;\n" \
    "  bar.sync 0;\n" \
    "  shr.u32 %r21, %r21, 1; bra " PFX "_BJ;\n" \
    PFX "_BWARP:\n" \
    "  mov.b64 %rd10, 0; @%p0 ld.shared.u64 %rd10, [%r28];\n" \
    "  and.b32 %r21, %r3, %r20; setp.ne.u32 %p1, %r21, 0;\n" \
    RT_TKF_BFLY_STEP("16", "%p1") RT_TKF_BFLY_STEP("8", "%p1") RT_TKF_BFLY_STEP("4", "%p1") \
    RT_TKF_BFLY_STEP("2", "%p1") RT_TKF_BFLY_STEP("1", "%p1") \
    "  @%p0 st.shared.u64 [%r28], %rd10;\n" \
    "  bar.sync 0;\n" \
    "  shl.b32 %r20, %r20, 1; bra " PFX "_BK;\n" \
    PFX "_BDONE:\n"

/* -------------------------------------------------------------------------
 * Kernel 1: alien_topk_f32_stage1 (512 threads = 16 warps, 2048 elems/iter)
 * Registers: %r0=N, %r1=K, %r2=start, %r3=tid, %r4=P, %r5=end, %r6=lane,
 *            %r7=warp, %r8=lanemask_lt, %r9=largest, %r10=prefix, %r11=rem/cnt,
 *            %r12=mask, %r13=hist, %r14=cand, %r15=wsum, %r16=state, %r17=shift.
 * ------------------------------------------------------------------------- */
#define RT_TKF_STAGE1_HEAD \
    ".visible .entry alien_topk_f32_stage1(\n" \
    "  .param .u64 p_x, .param .u64 p_scratch,\n" \
    "  .param .u32 p_N, .param .u32 p_K, .param .u32 p_P,\n" \
    "  .param .u32 p_chunk, .param .u32 p_largest\n" \
    ") .reqntid 512, 1, 1 {\n" \
    "  .reg .pred %p<16>; .reg .b32 %r<64>; .reg .b64 %rd<16>;\n" \
    "  .shared .align 16 .b64 tk1_cand[" RT_TKF_CAP "];\n" \
    "  .shared .align 16 .b32 tk1_hist[256];\n" \
    "  .shared .align 16 .b32 tk1_wsum[32];\n" \
    "  .shared .align 16 .b32 tk1_state[4];\n" \
    "  ld.param.u64 %rd0, [p_x]; ld.param.u64 %rd1, [p_scratch];\n" \
    "  ld.param.u32 %r0, [p_N]; ld.param.u32 %r1, [p_K]; ld.param.u32 %r4, [p_P];\n" \
    "  ld.param.u32 %r28, [p_chunk]; ld.param.u32 %r9, [p_largest];\n" \
    "  mov.u32 %r3, %tid.x; and.b32 %r6, %r3, 31; shr.u32 %r7, %r3, 5; mov.u32 %r8, %lanemask_lt;\n" \
    "  mov.u32 %r13, tk1_hist; mov.u32 %r14, tk1_cand; mov.u32 %r15, tk1_wsum; mov.u32 %r16, tk1_state;\n" \
    "  mov.u32 %r29, %ctaid.x; mov.u32 %r30, %ctaid.y;\n" \
    "  mul.wide.u32 %rd3, %r30, %r0; shl.b64 %rd3, %rd3, 2; add.s64 %rd3, %rd0, %rd3;\n" \
    "  and.b64 %rd4, %rd3, 15; setp.eq.u64 %p15, %rd4, 0;\n" \
    "  mul.wide.u32 %rd2, %r30, %r4; cvt.u64.u32 %rd4, %r29; add.u64 %rd2, %rd2, %rd4;\n" \
    "  cvt.u64.u32 %rd4, %r1; mul.lo.u64 %rd2, %rd2, %rd4; shl.b64 %rd2, %rd2, 3; add.s64 %rd2, %rd1, %rd2;\n" \
    "  mul.wide.u32 %rd4, %r29, %r28; cvt.u64.u32 %rd5, %r0; min.u64 %rd4, %rd4, %rd5; cvt.u32.u64 %r2, %rd4;\n" \
    "  cvt.u64.u32 %rd6, %r28; add.u64 %rd4, %rd4, %rd6; min.u64 %rd4, %rd4, %rd5; cvt.u32.u64 %r5, %rd4;\n" \
    "  sub.u32 %r28, %r5, %r2; setp.gt.u32 %p0, %r28, %r1; @%p0 bra S1_RADIX;\n" \
    "  setp.ge.u32 %p0, %r3, %r1; @%p0 bra S1_END;\n" \
    "  add.u32 %r20, %r2, %r3; setp.lt.u32 %p1, %r20, %r5; mov.b64 %rd9, 0;\n" \
    "  @!%p1 bra S1_DIR_ST;\n" \
    "  mul.wide.u32 %rd4, %r20, 4; add.s64 %rd4, %rd3, %rd4; ld.global.nc.b32 %r24, [%rd4];\n" \
    RT_TKF_KEY("%r24") \
    "  not.b32 %r25, %r20; mov.b64 %rd9, {%r25, %r31};\n" \
    "S1_DIR_ST:\n" \
    "  mul.wide.u32 %rd4, %r3, 8; add.s64 %rd4, %rd2, %rd4; st.global.u64 [%rd4], %rd9; bra S1_END;\n" \
    "S1_RADIX:\n" \
    "  setp.eq.u32 %p0, %r3, 0; mov.u32 %r31, 0;\n" \
    "  @%p0 st.shared.v4.u32 [%r16], {%r31, %r1, %r31, %r31};\n" \
    "  mov.u32 %r17, 24;\n"

#define RT_TKF_STAGE1_PASS \
    "S1_PASS:\n" \
    "  setp.lt.u32 %p0, %r3, 256; shl.b32 %r30, %r3, 2; add.u32 %r30, %r30, %r13;\n" \
    "  mov.u32 %r31, 0; @%p0 st.shared.u32 [%r30], %r31;\n" \
    "  bar.sync 0;\n" \
    "  ld.shared.u32 %r10, [%r16];\n" \
    "  add.u32 %r30, %r17, 8; mov.b32 %r12, 0xFFFFFFFF; shl.b32 %r12, %r12, %r30;\n" \
    "  mov.u32 %r18, %r2;\n" \
    "S1_H_LOOP:\n" \
    "  setp.ge.u32 %p0, %r18, %r5; @%p0 bra S1_H_DONE;\n" \
    RT_TKF_LOAD4("S1_HL") \
    RT_TKF_HIST("%r24", "%p1") RT_TKF_HIST("%r25", "%p2") RT_TKF_HIST("%r26", "%p3") RT_TKF_HIST("%r27", "%p4") \
    "  add.u32 %r18, %r18, 2048; bra S1_H_LOOP;\n" \
    "S1_H_DONE:\n" \
    "  bar.sync 0;\n" \
    "  setp.ne.u32 %p0, %r7, 0; @%p0 bra S1_SEL_DONE;\n" \
    "  ld.shared.u32 %r11, [%r16+4];\n" \
    "  shl.b32 %r40, %r6, 5; sub.u32 %r40, 992, %r40; add.u32 %r40, %r40, %r13;\n" \
    "  ld.shared.v4.u32 {%r41, %r42, %r43, %r44}, [%r40];\n" \
    "  ld.shared.v4.u32 {%r45, %r46, %r47, %r48}, [%r40+16];\n" \
    "  add.u32 %r49, %r41, %r42; add.u32 %r49, %r49, %r43; add.u32 %r49, %r49, %r44;\n" \
    "  add.u32 %r49, %r49, %r45; add.u32 %r49, %r49, %r46; add.u32 %r49, %r49, %r47; add.u32 %r49, %r49, %r48;\n" \
    "  mov.u32 %r50, %r49;\n" \
    RT_TKF_SCAN("%r50", "%r51") \
    "  sub.u32 %r52, %r50, %r49;\n" \
    "  setp.lt.u32 %p10, %r52, %r11; setp.le.u32 %p11, %r11, %r50; and.pred %p10, %p10, %p11;\n" \
    "  shl.b32 %r53, %r6, 3; sub.u32 %r53, 255, %r53;\n" \
    "  mov.u32 %r54, %r52; mov.u32 %r55, 0; mov.u32 %r56, 0; mov.u32 %r60, 0;\n" \
    RT_TKF_WALK("%r48", "0") RT_TKF_WALK("%r47", "1") RT_TKF_WALK("%r46", "2") RT_TKF_WALK("%r45", "3") \
    RT_TKF_WALK("%r44", "4") RT_TKF_WALK("%r43", "5") RT_TKF_WALK("%r42", "6") RT_TKF_WALK("%r41", "7") \
    "  shl.b32 %r58, %r56, %r17; or.b32 %r58, %r58, %r10; sub.u32 %r59, %r11, %r54;\n" \
    "  sub.u32 %r61, %r1, %r59; add.u32 %r61, %r61, %r60;\n" \
    "  setp.gt.u32 %p11, %r61, " RT_TKF_CAP "; selp.u32 %r61, 0, %r61, %p11;\n" \
    "  @%p10 st.shared.u32 [%r16], %r58;\n" \
    "  @%p10 st.shared.u32 [%r16+4], %r59;\n" \
    "  @%p10 st.shared.u32 [%r16+8], %r61;\n" \
    "S1_SEL_DONE:\n" \
    "  bar.sync 0;\n" \
    "  ld.shared.u32 %r11, [%r16+8]; setp.ne.u32 %p0, %r11, 0; @%p0 bra S1_COMPACT;\n" \
    "  setp.eq.u32 %p0, %r17, 0; @%p0 bra S1_SELECT;\n" \
    "  sub.u32 %r17, %r17, 8; bra S1_PASS;\n"

#define RT_TKF_STAGE1_TAIL \
    "S1_COMPACT:\n" \
    "  ld.shared.u32 %r10, [%r16]; mov.u32 %r18, %r2;\n" \
    "S1_C_LOOP:\n" \
    "  setp.ge.u32 %p0, %r18, %r5; @%p0 bra S1_C_DONE;\n" \
    RT_TKF_LOAD4("S1_CL") \
    RT_TKF_COMP("%r24", "%p1", "%r20") RT_TKF_COMP("%r25", "%p2", "%r21") \
    RT_TKF_COMP("%r26", "%p3", "%r22") RT_TKF_COMP("%r27", "%p4", "%r23") \
    "  add.u32 %r18, %r18, 2048; bra S1_C_LOOP;\n" \
    "S1_C_DONE:\n" \
    "  max.u32 %r19, %r11, 32; sub.u32 %r19, %r19, 1; clz.b32 %r19, %r19; sub.u32 %r19, 32, %r19;\n" \
    "  mov.u32 %r30, 1; shl.b32 %r19, %r30, %r19;\n" \
    "  setp.ge.u32 %p0, %r3, %r11; setp.lt.u32 %p1, %r3, %r19; and.pred %p0, %p0, %p1;\n" \
    "  shl.b32 %r30, %r3, 3; add.u32 %r30, %r30, %r14; mov.b64 %rd8, 0;\n" \
    "  @%p0 st.shared.u64 [%r30], %rd8;\n" \
    "  bar.sync 0;\n" \
    RT_TKF_BITONIC_512("%r14", "%r19", "S1") \
    "  bra S1_WRITE;\n" \
    "S1_SELECT:\n" \
    "  ld.shared.u32 %r10, [%r16]; ld.shared.u32 %r11, [%r16+4];\n" \
    "  sub.u32 %r60, %r1, %r11; mov.u32 %r61, 0; mov.u32 %r62, 0; mov.u32 %r63, 0; mov.u32 %r18, %r2;\n" \
    "S1_S_LOOP:\n" \
    "  setp.ge.u32 %p0, %r18, %r5; @%p0 bra S1_S_DONE;\n" \
    "  setp.eq.u32 %p1, %r61, %r60; setp.ge.u32 %p2, %r62, %r11; and.pred %p1, %p1, %p2; @%p1 bra S1_S_DONE;\n" \
    "  add.u32 %r20, %r18, %r3; setp.lt.u32 %p3, %r20, %r5; mov.b32 %r24, 0;\n" \
    "  mul.wide.u32 %rd4, %r20, 4; add.s64 %rd4, %rd3, %rd4; @%p3 ld.global.nc.b32 %r24, [%rd4];\n" \
    RT_TKF_KEY("%r24") \
    "  setp.gt.u32 %p4, %r31, %r10; and.pred %p4, %p4, %p3;\n" \
    "  setp.eq.u32 %p5, %r31, %r10; and.pred %p5, %p5, %p3;\n" \
    "  vote.sync.ballot.b32 %r40, %p4, 0xFFFFFFFF; vote.sync.ballot.b32 %r41, %p5, 0xFFFFFFFF;\n" \
    "  and.b32 %r42, %r40, %r8; popc.b32 %r42, %r42; and.b32 %r43, %r41, %r8; popc.b32 %r43, %r43;\n" \
    "  popc.b32 %r44, %r40; popc.b32 %r45, %r41; shl.b32 %r44, %r44, 16; or.b32 %r44, %r44, %r45;\n" \
    "  shl.b32 %r46, %r7, 2; add.u32 %r46, %r46, %r15; add.u32 %r46, %r46, %r63;\n" \
    "  setp.eq.u32 %p6, %r6, 0; @%p6 st.shared.u32 [%r46], %r44;\n" \
    "  bar.sync 0;\n" \
    "  setp.lt.u32 %p6, %r6, 16; shl.b32 %r47, %r6, 2; add.u32 %r47, %r47, %r15; add.u32 %r47, %r47, %r63;\n" \
    "  mov.u32 %r48, 0; @%p6 ld.shared.u32 %r48, [%r47]; mov.u32 %r49, %r48;\n" \
    RT_TKF_SCAN("%r49", "%r51") \
    "  sub.u32 %r50, %r49, %r48;\n" \
    "  shfl.sync.idx.b32 %r51, %r49, 15, 31, 0xFFFFFFFF;\n" \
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
    "  xor.b32 %r63, %r63, 64;\n" \
    "  add.u32 %r18, %r18, 512; bra S1_S_LOOP;\n" \
    "S1_S_DONE:\n" \
    "  bar.sync 0;\n" \
    "S1_WRITE:\n" \
    "  setp.ge.u32 %p0, %r3, %r1; @%p0 bra S1_END;\n" \
    "  shl.b32 %r28, %r3, 3; add.u32 %r28, %r28, %r14; ld.shared.u64 %rd9, [%r28];\n" \
    "  mul.wide.u32 %rd4, %r3, 8; add.s64 %rd4, %rd2, %rd4; st.global.u64 [%rd4], %rd9;\n" \
    "S1_END: ret;\n" \
    "}\n\n"

/* -------------------------------------------------------------------------
 * Kernel 2: alien_topk_f32_merge (register-resident radix-select over M <= 4096 composites)
 * ------------------------------------------------------------------------- */
#define RT_TKF_M_LD(J, RD) \
    "  add.u32 %r28, %r3, " J "; setp.lt.u32 %p0, %r28, %r2; mov.b64 " RD ", 0;\n" \
    "  mul.wide.u32 %rd4, %r28, 8; add.s64 %rd4, %rd5, %rd4;\n" \
    "  @%p0 ld.global.nc.u64 " RD ", [%rd4];\n"

#define RT_TKF_M_HIST(RD) \
    "  mov.b64 {%r30, %r31}, " RD ";\n" \
    "  setp.ne.u64 %p1, " RD ", 0;\n" \
    "  setp.eq.u32 %p2, %r18, 0;\n" \
    "  setp.eq.u32 %p3, %r31, %r19; or.pred %p3, %p2, %p3; and.pred %p1, %p1, %p3;\n" \
    "  selp.b32 %r31, %r31, %r30, %p2;\n" \
    RT_TKF_HIST_KEY("%r31", "%p1")

#define RT_TKF_M_COMP(RD) \
    "  mov.b64 {%r30, %r31}, " RD ";\n" \
    "  setp.ne.u64 %p1, " RD ", 0;\n" \
    "  setp.eq.u32 %p2, %r18, 0;\n" \
    "  setp.eq.u32 %p3, %r31, %r19; or.pred %p3, %p2, %p3;\n" \
    "  selp.b32 %r31, %r31, %r30, %p2;\n" \
    "  setp.ge.u32 %p7, %r31, %r10; and.pred %p7, %p7, %p1; and.pred %p7, %p7, %p3;\n" \
    "  vote.sync.ballot.b32 %r40, %p7, 0xFFFFFFFF;\n" \
    "  popc.b32 %r41, %r40; and.b32 %r42, %r40, %r8; popc.b32 %r42, %r42;\n" \
    "  mov.u32 %r43, 0; setp.ne.u32 %p8, %r41, 0; setp.eq.u32 %p9, %r6, 0; and.pred %p8, %p8, %p9;\n" \
    "  @%p8 atom.shared.add.u32 %r43, [%r16+12], %r41;\n" \
    "  shfl.sync.idx.b32 %r43, %r43, 0, 31, 0xFFFFFFFF;\n" \
    "  add.u32 %r43, %r43, %r42; shl.b32 %r43, %r43, 3; add.u32 %r43, %r43, %r14;\n" \
    "  @%p7 st.shared.u64 [%r43], " RD ";\n"

#define RT_TKF_M_COMP_GT(RD) \
    "  mov.b64 {%r30, %r31}, " RD ";\n" \
    "  setp.ne.u64 %p1, " RD ", 0; setp.gt.u32 %p7, %r31, %r19; and.pred %p7, %p7, %p1;\n" \
    "  vote.sync.ballot.b32 %r40, %p7, 0xFFFFFFFF;\n" \
    "  popc.b32 %r41, %r40; and.b32 %r42, %r40, %r8; popc.b32 %r42, %r42;\n" \
    "  mov.u32 %r43, 0; setp.ne.u32 %p8, %r41, 0; setp.eq.u32 %p9, %r6, 0; and.pred %p8, %p8, %p9;\n" \
    "  @%p8 atom.shared.add.u32 %r43, [%r16+12], %r41;\n" \
    "  shfl.sync.idx.b32 %r43, %r43, 0, 31, 0xFFFFFFFF;\n" \
    "  add.u32 %r43, %r43, %r42; shl.b32 %r43, %r43, 3; add.u32 %r43, %r43, %r14;\n" \
    "  @%p7 st.shared.u64 [%r43], " RD ";\n"

#define RT_TKF_MERGE_HEAD \
    ".visible .entry alien_topk_f32_merge(\n" \
    "  .param .u64 p_x, .param .u64 p_scratch, .param .u64 p_vals, .param .u64 p_idx,\n" \
    "  .param .u32 p_N, .param .u32 p_K, .param .u32 p_M\n" \
    ") .reqntid 512, 1, 1 .minnctapersm 1 {\n" \
    "  .reg .pred %p<16>; .reg .b32 %r<64>; .reg .b64 %rd<24>;\n" \
    "  .shared .align 16 .b64 tk2_cand[" RT_TKF_CAP "];\n" \
    "  .shared .align 16 .b32 tk2_hist[256];\n" \
    "  .shared .align 16 .b32 tk2_state[4];\n" \
    "  ld.param.u64 %rd1, [p_scratch];\n" \
    "  ld.param.u32 %r1, [p_K]; ld.param.u32 %r2, [p_M];\n" \
    "  mov.u32 %r3, %tid.x; mov.u32 %r5, %ctaid.x;\n" \
    "  and.b32 %r6, %r3, 31; shr.u32 %r7, %r3, 5; mov.u32 %r8, %lanemask_lt;\n" \
    "  mov.u32 %r13, tk2_hist; mov.u32 %r14, tk2_cand; mov.u32 %r16, tk2_state;\n" \
    "  mul.wide.u32 %rd5, %r5, %r2; shl.b64 %rd5, %rd5, 3; add.s64 %rd5, %rd1, %rd5;\n" \
    "  setp.gt.u32 %p0, %r2, 512; @%p0 bra M2_RADIX;\n" \
    "  max.u32 %r27, %r2, 32; sub.u32 %r27, %r27, 1; clz.b32 %r27, %r27; sub.u32 %r27, 32, %r27;\n" \
    "  mov.u32 %r30, 1; shl.b32 %r27, %r30, %r27;\n" \
    "  setp.lt.u32 %p0, %r3, %r2; mov.b64 %rd7, 0;\n" \
    "  mul.wide.u32 %rd4, %r3, 8; add.s64 %rd4, %rd5, %rd4; @%p0 ld.global.nc.u64 %rd7, [%rd4];\n" \
    "  shl.b32 %r28, %r3, 3; add.u32 %r28, %r28, %r14; st.shared.u64 [%r28], %rd7;\n" \
    "  bar.sync 0; bra M2_SORT;\n" \
    "M2_RADIX:\n" \
    RT_TKF_M_LD("0", "%rd16") RT_TKF_M_LD("512", "%rd17") RT_TKF_M_LD("1024", "%rd18") RT_TKF_M_LD("1536", "%rd19") \
    RT_TKF_M_LD("2048", "%rd20") RT_TKF_M_LD("2560", "%rd21") RT_TKF_M_LD("3072", "%rd22") RT_TKF_M_LD("3584", "%rd23") \
    "  setp.eq.u32 %p0, %r3, 0; mov.u32 %r31, 0;\n" \
    "  @%p0 st.shared.v4.u32 [%r16], {%r31, %r1, %r31, %r31};\n" \
    "  mov.u32 %r18, 0; mov.u32 %r19, 0; mov.u32 %r29, 0; mov.u32 %r17, 24;\n"

#define RT_TKF_MERGE_PASS \
    "M2_PASS:\n" \
    "  setp.lt.u32 %p0, %r3, 256; shl.b32 %r30, %r3, 2; add.u32 %r30, %r30, %r13;\n" \
    "  mov.u32 %r31, 0; @%p0 st.shared.u32 [%r30], %r31;\n" \
    "  bar.sync 0;\n" \
    "  ld.shared.u32 %r10, [%r16];\n" \
    "  add.u32 %r30, %r17, 8; mov.b32 %r12, 0xFFFFFFFF; shl.b32 %r12, %r12, %r30;\n" \
    RT_TKF_M_HIST("%rd16") RT_TKF_M_HIST("%rd17") \
    "  setp.le.u32 %p0, %r2, 1024; @%p0 bra M2_HDONE;\n" \
    RT_TKF_M_HIST("%rd18") RT_TKF_M_HIST("%rd19") \
    "  setp.le.u32 %p0, %r2, 2048; @%p0 bra M2_HDONE;\n" \
    RT_TKF_M_HIST("%rd20") RT_TKF_M_HIST("%rd21") \
    "  setp.le.u32 %p0, %r2, 3072; @%p0 bra M2_HDONE;\n" \
    RT_TKF_M_HIST("%rd22") RT_TKF_M_HIST("%rd23") \
    "M2_HDONE:\n" \
    "  bar.sync 0;\n" \
    "  setp.ne.u32 %p0, %r7, 0; @%p0 bra M2_SEL_DONE;\n" \
    "  ld.shared.u32 %r11, [%r16+4];\n" \
    "  shl.b32 %r40, %r6, 5; sub.u32 %r40, 992, %r40; add.u32 %r40, %r40, %r13;\n" \
    "  ld.shared.v4.u32 {%r41, %r42, %r43, %r44}, [%r40];\n" \
    "  ld.shared.v4.u32 {%r45, %r46, %r47, %r48}, [%r40+16];\n" \
    "  add.u32 %r49, %r41, %r42; add.u32 %r49, %r49, %r43; add.u32 %r49, %r49, %r44;\n" \
    "  add.u32 %r49, %r49, %r45; add.u32 %r49, %r49, %r46; add.u32 %r49, %r49, %r47; add.u32 %r49, %r49, %r48;\n" \
    "  mov.u32 %r50, %r49;\n" \
    RT_TKF_SCAN("%r50", "%r51") \
    "  sub.u32 %r52, %r50, %r49;\n" \
    "  setp.lt.u32 %p10, %r52, %r11; setp.le.u32 %p11, %r11, %r50; and.pred %p10, %p10, %p11;\n" \
    "  shl.b32 %r53, %r6, 3; sub.u32 %r53, 255, %r53;\n" \
    "  mov.u32 %r54, %r52; mov.u32 %r55, 0; mov.u32 %r56, 0; mov.u32 %r60, 0;\n" \
    RT_TKF_WALK("%r48", "0") RT_TKF_WALK("%r47", "1") RT_TKF_WALK("%r46", "2") RT_TKF_WALK("%r45", "3") \
    RT_TKF_WALK("%r44", "4") RT_TKF_WALK("%r43", "5") RT_TKF_WALK("%r42", "6") RT_TKF_WALK("%r41", "7") \
    "  shl.b32 %r58, %r56, %r17; or.b32 %r58, %r58, %r10; sub.u32 %r59, %r11, %r54;\n" \
    "  sub.u32 %r61, %r1, %r59; add.u32 %r61, %r61, %r60;\n" \
    "  setp.gt.u32 %p11, %r61, " RT_TKF_CAP "; selp.u32 %r61, 0, %r61, %p11;\n" \
    "  @%p10 st.shared.u32 [%r16], %r58;\n" \
    "  @%p10 st.shared.u32 [%r16+4], %r59;\n" \
    "  @%p10 st.shared.u32 [%r16+8], %r61;\n" \
    "M2_SEL_DONE:\n" \
    "  bar.sync 0;\n" \
    "  ld.shared.u32 %r11, [%r16+8]; setp.ne.u32 %p0, %r11, 0; @%p0 bra M2_COMPACT;\n" \
    "  setp.eq.u32 %p0, %r17, 0; @%p0 bra M2_TIEBREAK;\n" \
    "  sub.u32 %r17, %r17, 8; bra M2_PASS;\n"

#define RT_TKF_MERGE_TAIL \
    "M2_TIEBREAK:\n" \
    "  ld.shared.u32 %r19, [%r16]; ld.shared.u32 %r11, [%r16+4];\n" \
    "  sub.u32 %r29, %r1, %r11;\n" \
    RT_TKF_M_COMP_GT("%rd16") RT_TKF_M_COMP_GT("%rd17") \
    "  setp.le.u32 %p0, %r2, 1024; @%p0 bra M2_TB_GO;\n" \
    RT_TKF_M_COMP_GT("%rd18") RT_TKF_M_COMP_GT("%rd19") \
    "  setp.le.u32 %p0, %r2, 2048; @%p0 bra M2_TB_GO;\n" \
    RT_TKF_M_COMP_GT("%rd20") RT_TKF_M_COMP_GT("%rd21") \
    "  setp.le.u32 %p0, %r2, 3072; @%p0 bra M2_TB_GO;\n" \
    RT_TKF_M_COMP_GT("%rd22") RT_TKF_M_COMP_GT("%rd23") \
    "M2_TB_GO:\n" \
    "  bar.sync 0;\n" \
    "  setp.eq.u32 %p0, %r3, 0; mov.u32 %r31, 0;\n" \
    "  @%p0 st.shared.u32 [%r16], %r31; @%p0 st.shared.u32 [%r16+8], %r31;\n" \
    "  mov.u32 %r18, 1; mov.u32 %r17, 24; bar.sync 0; bra M2_PASS;\n" \
    "M2_COMPACT:\n" \
    "  ld.shared.u32 %r10, [%r16];\n" \
    RT_TKF_M_COMP("%rd16") RT_TKF_M_COMP("%rd17") \
    "  setp.le.u32 %p0, %r2, 1024; @%p0 bra M2_CDONE;\n" \
    RT_TKF_M_COMP("%rd18") RT_TKF_M_COMP("%rd19") \
    "  setp.le.u32 %p0, %r2, 2048; @%p0 bra M2_CDONE;\n" \
    RT_TKF_M_COMP("%rd20") RT_TKF_M_COMP("%rd21") \
    "  setp.le.u32 %p0, %r2, 3072; @%p0 bra M2_CDONE;\n" \
    RT_TKF_M_COMP("%rd22") RT_TKF_M_COMP("%rd23") \
    "M2_CDONE:\n" \
    "  bar.sync 0;\n" \
    "  ld.shared.u32 %r11, [%r16+12];\n" \
    "  max.u32 %r27, %r11, 32; sub.u32 %r27, %r27, 1; clz.b32 %r27, %r27; sub.u32 %r27, 32, %r27;\n" \
    "  mov.u32 %r30, 1; shl.b32 %r27, %r30, %r27;\n" \
    "  setp.ge.u32 %p0, %r3, %r11; setp.lt.u32 %p1, %r3, %r27; and.pred %p0, %p0, %p1;\n" \
    "  shl.b32 %r28, %r3, 3; add.u32 %r28, %r28, %r14; mov.b64 %rd8, 0;\n" \
    "  @%p0 st.shared.u64 [%r28], %rd8;\n" \
    "  bar.sync 0;\n" \
    "M2_SORT:\n" \
    RT_TKF_BITONIC_512("%r14", "%r27", "M2") \
    "  setp.ge.u32 %p0, %r3, %r1; @%p0 bra M2_END;\n" \
    "  ld.param.u64 %rd0, [p_x]; ld.param.u64 %rd2, [p_vals]; ld.param.u64 %rd3, [p_idx]; ld.param.u32 %r0, [p_N];\n" \
    "  shl.b32 %r28, %r3, 3; add.u32 %r28, %r28, %r14; ld.shared.u64 %rd7, [%r28];\n" \
    "  cvt.u32.u64 %r29, %rd7; not.b32 %r29, %r29;\n" \
    "  mul.wide.u32 %rd6, %r5, %r0; cvt.u64.u32 %rd10, %r29; add.u64 %rd6, %rd6, %rd10;\n" \
    "  shl.b64 %rd6, %rd6, 2; add.s64 %rd6, %rd0, %rd6; ld.global.nc.b32 %r30, [%rd6];\n" \
    "  mul.wide.u32 %rd11, %r5, %r1; cvt.u64.u32 %rd12, %r3; add.u64 %rd11, %rd11, %rd12;\n" \
    "  shl.b64 %rd12, %rd11, 2; add.s64 %rd12, %rd2, %rd12; st.global.b32 [%rd12], %r30;\n" \
    "  shl.b64 %rd13, %rd11, 3; add.s64 %rd13, %rd3, %rd13; st.global.u64 [%rd13], %rd10;\n" \
    "M2_END: ret;\n" \
    "}\n\n"

#define RT_CUDA_TOPK_FAST_PTX_SRC \
    RT_TKF_STAGE1_HEAD RT_TKF_STAGE1_PASS RT_TKF_STAGE1_TAIL \
    RT_TKF_MERGE_HEAD RT_TKF_MERGE_PASS RT_TKF_MERGE_TAIL

#endif /* RT_CUDA_TOPK_FAST_PTX_DONE */

/* -------------------------------------------------------------------------
 * Part 2: per-session (RtState*, CUcontext, CUmodule) CUfunction cache.
 * ------------------------------------------------------------------------- */
#if defined(ALIEN_ML_RT_COMMON_H) && !defined(RT_CUDA_TOPK_FAST_BIND_DONE)
#define RT_CUDA_TOPK_FAST_BIND_DONE 1

#define RT_TOPK_FAST_ENTS 32

typedef struct RtTopkFastFns {
    CUfunction stage1;
    CUfunction merge;
} RtTopkFastFns;

typedef struct RtTopkFastEntry {
    const RtState *st;
    CUcontext ctx;
    CUmodule mod;
    RtTopkFastFns fn;
} RtTopkFastEntry;

static pthread_mutex_t g_rt_topk_fast_mu = PTHREAD_MUTEX_INITIALIZER;
static RtTopkFastEntry g_rt_topk_fast[RT_TOPK_FAST_ENTS];
static unsigned g_rt_topk_fast_next = 0;

/* 0 = disabled (single-CTA radix), 1 = default enabled, 2 = strict (error if unavailable). */
static inline int rt_topk_fast_mode(void) {
    const char *v = getenv("ALIEN_ML_TOPK_FAST");
    if (!v || !v[0]) return 1;
    if (strcmp(v, "0") == 0) return 0;
    if (strcmp(v, "2") == 0) return 2;
    return 1;
}

/* Binds the fast 2-pass top-K functions of mod for session st. */
__attribute__((unused)) static bool rt_topk_fast_bind(const RtState *st, CUmodule mod, RtTopkFastFns *out) {
    RtTopkFastFns fn;
    memset(&fn, 0, sizeof(fn));
    bool ok = mod != NULL && st->cu.cuModuleGetFunction != NULL &&
              st->cu.cuModuleGetFunction(&fn.stage1, mod, "alien_topk_f32_stage1") == CUDA_SUCCESS && fn.stage1 &&
              st->cu.cuModuleGetFunction(&fn.merge, mod, "alien_topk_f32_merge") == CUDA_SUCCESS && fn.merge;
    pthread_mutex_lock(&g_rt_topk_fast_mu);
    int hit = -1;
    for (int i = 0; i < RT_TOPK_FAST_ENTS && hit < 0; ++i)
        if (g_rt_topk_fast[i].st == st) hit = i;
    for (int i = 0; i < RT_TOPK_FAST_ENTS && hit < 0 && ok; ++i)
        if (!g_rt_topk_fast[i].st) hit = i;
    if (hit < 0 && ok) hit = (int)(g_rt_topk_fast_next++ % RT_TOPK_FAST_ENTS);
    if (hit >= 0) {
        g_rt_topk_fast[hit].st = ok ? st : NULL;
        g_rt_topk_fast[hit].ctx = ok ? st->cu.ctx : NULL;
        g_rt_topk_fast[hit].mod = ok ? mod : NULL;
        g_rt_topk_fast[hit].fn = fn;
    }
    pthread_mutex_unlock(&g_rt_topk_fast_mu);
    if (ok && out) *out = fn;
    return ok;
}

/* Drops every entry of st (called from rt_cuda_shutdown before unloading plan_recsys_mod). */
__attribute__((unused)) static void rt_topk_fast_unbind(const RtState *st) {
    pthread_mutex_lock(&g_rt_topk_fast_mu);
    for (int i = 0; i < RT_TOPK_FAST_ENTS; ++i)
        if (g_rt_topk_fast[i].st == st) memset(&g_rt_topk_fast[i], 0, sizeof(g_rt_topk_fast[i]));
    pthread_mutex_unlock(&g_rt_topk_fast_mu);
}

/* Looks up st's fast top-K functions for its current context and plan_recsys module. */
__attribute__((unused)) static bool rt_topk_fast_lookup(const RtState *st, RtTopkFastFns *out) {
    bool ok = false;
    pthread_mutex_lock(&g_rt_topk_fast_mu);
    for (int i = 0; i < RT_TOPK_FAST_ENTS && !ok; ++i) {
        if (g_rt_topk_fast[i].st == st && g_rt_topk_fast[i].mod &&
            g_rt_topk_fast[i].mod == st->cu.plan_recsys_mod && g_rt_topk_fast[i].ctx == st->cu.ctx) {
            *out = g_rt_topk_fast[i].fn;
            ok = true;
        }
    }
    pthread_mutex_unlock(&g_rt_topk_fast_mu);
    return ok;
}

#endif /* RT_CUDA_TOPK_FAST_BIND_DONE */

/* -------------------------------------------------------------------------
 * Part 3: host dispatch (RT_TOPK_FAST_HOST; used by rt_cuda_topk_f32).
 * ------------------------------------------------------------------------- */
#if defined(RT_TOPK_FAST_HOST) && defined(RT_CUDA_TOPK_FAST_BIND_DONE) && !defined(RT_CUDA_TOPK_FAST_HOST_DONE)
#define RT_CUDA_TOPK_FAST_HOST_DONE 1

/* Chooses partition count P (CTAs per row) to saturate SMs in whole waves while keeping P * K <= 4096. */
static inline uint32_t rt_topk_fast_parts(int64_t B, int64_t N, int64_t K) {
    uint32_t p_target = (B == 1) ? 64u : (B <= 4) ? 32u : (B <= 12) ? 18u : (B <= 16) ? 16u : (B <= 32) ? 8u : 4u;
    uint32_t p_max_k = (uint32_t)(4096 / K);
    uint32_t p_max_n = (uint32_t)(N / 512);
    uint32_t P = p_target;
    if (P > p_max_k) P = p_max_k;
    if (P > p_max_n) P = p_max_n;
    return P;
}

/* Resolves fast top-K functions. Returns 1 (use fast), 0 (fallback radix), -1 (strict error). */
static int rt_topk_fast_select(RtState *st, bool eligible, RtTopkFastFns *fn,
                               char *errcode, char *errbuf, size_t errsz) {
    int mode = rt_topk_fast_mode();
    if (mode == 0 || !eligible) return 0;
    if (rt_topk_fast_lookup(st, fn)) return 1;
    if (st->cu.plan_recsys_mod && rt_topk_fast_bind(st, st->cu.plan_recsys_mod, fn)) return 1;
    if (mode == 2) {
        rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_CUDA", "ALIEN_ML_TOPK_FAST=2: fast TOPK kernels unavailable");
        return -1;
    }
    return 0;
}

/* Launches 2-pass multi-CTA TOPK_F32 for wide low-batch shapes (N >= 4096, 1 <= K <= 128, 1 <= B <= 64).
 * Scratch (B * P * K * 8 bytes) lives in an aligned tail of the output vals slot so it is 100%
 * CUDA-Graph capture/replay safe with zero extra cuMemAlloc calls and zero aliasing across ops.
 * Returns 1 when handled, 0 when the single-CTA radix kernel should run, -1 on error. */
static int rt_topk_fast_run(RtState *st, const RtSlot *x, int64_t B, int64_t N, int64_t K, int largest,
                            RtSlot *idx, uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.is_mock || N < 4096 || K < 1 || K > 128 || B < 1 || B > 64) return 0;
    uint32_t P = rt_topk_fast_parts(B, N, K);
    if (P < 2u) return 0;
    RtTopkFastFns fn;
    int sel = rt_topk_fast_select(st, true, &fn, errcode, errbuf, errsz);
    if (sel <= 0) return sel;

    int64_t out_numel = B * K;
    /* Align scratch tail to 16 bytes (4 floats) after vals[B * K]. */
    int64_t tail_off = (out_numel + 3) & ~(int64_t)3;
    int64_t scratch_f32 = B * (int64_t)P * K * 2; /* 2 f32s = 8 bytes per u64 composite */
    int64_t alloc_numel = 0;
    if (__builtin_add_overflow(tail_off, scratch_f32, &alloc_numel)) return 0;

    int slot = rt_alloc_slot_ex(st, DT_F32, alloc_numel, false, out_h, errbuf, errsz);
    if (slot < 0) {
        rt_cuda_plan_err(errcode, NULL, 0, "ERR_OOM", "");
        return -1;
    }
    RtSlot *s = &st->slots[slot];
    size_t keep_bytes = (size_t)out_numel * 4u;
    if (st->active_bytes >= s->nbytes - keep_bytes) st->active_bytes -= s->nbytes - keep_bytes;
    s->numel = out_numel;
    s->nbytes = keep_bytes;

    CUdeviceptr px = x->dev_ptr;
    CUdeviceptr pv = s->dev_ptr;
    CUdeviceptr pi = idx->dev_ptr;
    CUdeviceptr pscr = pv + (CUdeviceptr)((size_t)tail_off * 4u);

    uint32_t n32 = (uint32_t)N, k32 = (uint32_t)K;
    uint32_t n4 = (n32 + 3u) / 4u;
    uint32_t chunk32 = ((n4 + P - 1u) / P) * 4u;
    uint32_t lg32 = largest ? 1u : 0u;
    uint32_t m32 = P * k32;

    void *p1[7] = { &px, &pscr, &n32, &k32, &P, &chunk32, &lg32 };
    CUresult r = st->cu.cuLaunchKernel(fn.stage1, P, (unsigned int)B, 1u, 512u, 1u, 1u,
                                       0, st->cu.stream, p1, NULL);
    if (r != CUDA_SUCCESS) {
        rt_free_slot_idx(st, slot);
        *out_h = 0;
        rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_CUDA", "TOPK_F32 fast stage1 launch failed");
        return -1;
    }
    st->cuda_launches++;

    void *p2a[7] = { &px, &pscr, &pv, &pi, &n32, &k32, &m32 };
    r = st->cu.cuLaunchKernel(fn.merge, (unsigned int)B, 1u, 1u, 512u, 1u, 1u,
                              0, st->cu.stream, p2a, NULL);
    if (r != CUDA_SUCCESS) {
        rt_free_slot_idx(st, slot);
        *out_h = 0;
        rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_CUDA", "TOPK_F32 fast merge launch failed");
        return -1;
    }
    st->cuda_launches++;
    return 1;
}

#endif /* RT_CUDA_TOPK_FAST_HOST_DONE */
