/* CR5-W3: warp-per-bag vectorized CUDA TBE_FWD and deterministic sort-based TBE_BWD_ADAGRAD.
 *
 * Part 1 (always): RT_CUDA_TBE_FAST_PTX_SRC, a PTX 7.0 body (no .version header) that
 * rt_cuda_plan_ops.h appends to RT_CUDA_PLAN_RECSYS_PTX, so the kernels share that module's lazy
 * load, CUDA Graph rules and shutdown unload. Every entry is 0-spill on sm_80 / 86 / 90 / 100.
 *
 *   alien_tbe_fwd_v4 / _v8   G = nextpow2(D/4) <= 32 lanes per bag (D=64: 16 lanes, 2 bags per warp),
 *                            128-bit ld.global.nc.v4.f32 row loads, 4-deep row unroll, indices and
 *                            per-sample weights loaded once per group and broadcast with shfl.sync.
 *                            v4: one float4 per lane (D <= 128); v8: two (D <= 256).
 *   alien_tbe_bwd_owner / _keys   warp per bag: claims each index position (red.max of tb + 1, so even
 *                            overlapping malformed bags resolve deterministically), then emits key = global
 *                            row and val = {dout row, scale} for owned valid positions (0xFFFFFFFF = skip).
 *   alien_tbe_rs_hist / _scan / _scatter   stable LSD radix sort (8-bit digits) of (key, val) with
 *                            shared-memory staging so every pass writes coalesced digit runs.
 *   alien_tbe_bwd_heads      appends the first position of every valid row run (block-aggregated
 *                            count = active rows).
 *   alien_tbe_bwd_update_v4 / _v8   group per row run: sums dout * scale in index order (exactly the
 *                            CPU's order) and applies RowWiseAdagrad with the CPU's 16-lane reduction.
 *   alien_tbe_bwd_long_v4 / _v8     hot rows (runs of >= 128 positions): a CTA per run stages dout rows in
 *                            shared memory, one group adds them in the same order, same update.
 *
 * CR8-W3 adds the 16-bit (bf16 / f16) tables (RT_CUDA_TBE_HALF_PTX_SRC): alien_tbe_fwd_bf16 / _f16 (a lane owns
 * 8 columns: one ld.global.nc.v4.u32 = 8 elements per 128-bit row load, 8 rows in flight, exact widening and
 * the same f32 summation order, f32 output) and update / long-run kernels that keep the f32 lane geometry and
 * arithmetic but load 8-byte weight chunks and narrow the updated row with round-to-nearest-even, exactly like
 * alien_pr_tbe_adagrad. The owner, keys, sort and heads stages are shared. RT_CUDA_CR8_EW_PTX_SRC holds the
 * in-place SiLU of the cuBLASLt silu_bias epilogue.
 *
 * Gradients are never materialized and no float atomics are used, so the backward is
 * deterministic and bit-identical to the CPU reference for f32, bf16 and f16 tables with monotone offsets. With
 * malformed overlapping bag offsets (rejected by the CPU op) each index position counts once, for the
 * highest covering valid bag, where the scalar kernels count it once per covering bag.
 *
 * Part 2 (with rt_common.h): per-session CUfunction table, refreshed by rt_cuda_ensure_plan_recsys_mod.
 * Part 3 (RT_TBE_FAST_HOST): host dispatch used by rt_cuda_op_tbe_fwd / rt_cuda_op_tbe_bwd_adagrad.
 * ALIEN_ML_TBE_FAST=0 disables the fast kernels (scalar alien_pr_tbe_* path), 1 (default) enables
 * them, 2 additionally fails an eligible call when the fast kernels are unavailable. */

#ifndef RT_CUDA_TBE_FAST_PTX_DONE
#define RT_CUDA_TBE_FAST_PTX_DONE 1

/* Variant selectors: a kernel body passes PTX text through X2 (kept only by the two-float4 v8
 * variant) or X1 (kept only by the one-float4 v4 variant). */
#define RT_TBF_KEEP(s) s
#define RT_TBF_DROP(s)

/* Loads a 32/64-bit signed offset or index array element: P selects s64, BASE + IDX * size. */
#define RT_TBF_LDI(P, DST, BASE, IDX) \
    "  @" P " shl.b64 %rd40, " IDX ", 3; @!" P " shl.b64 %rd40, " IDX ", 2; add.s64 %rd40, " BASE ", %rd40;\n" \
    "  @" P " ld.global.nc.s64 " DST ", [%rd40]; @!" P " ld.global.nc.s32 %r60, [%rd40];\n" \
    "  @!" P " cvt.s64.s32 " DST ", %r60;\n"

/* Group geometry shared by the per-bag / per-run kernels: %r1 = lg, G = 1 << lg lanes per group.
 * Produces %r5 G, %r6 G-1, %r8 glane, %r9 segment base, %r10 group membermask, %r11 shfl c operand. */
#define RT_TBF_GROUP_GEOM \
    "  mov.u32 %r5, 1; shl.b32 %r5, %r5, %r1; sub.u32 %r6, %r5, 1;\n" \
    "  mov.u32 %r7, %tid.x; and.b32 %r7, %r7, 31; and.b32 %r8, %r7, %r6; sub.u32 %r9, %r7, %r8;\n" \
    "  mov.u32 %r10, 1; shl.b32 %r10, %r10, %r5; sub.u32 %r10, %r10, 1; shl.b32 %r10, %r10, %r9;\n" \
    "  mov.u32 %r11, 32; sub.u32 %r11, %r11, %r5; shl.b32 %r11, %r11, 8; or.b32 %r11, %r11, 31;\n"

/* Predicated in-order accumulate of one float4: A += X. */
#define RT_TBF_ADD4(P, A0, A1, A2, A3, X0, X1, X2, X3) \
    "  @" P " add.rn.f32 " A0 ", " A0 ", " X0 "; @" P " add.rn.f32 " A1 ", " A1 ", " X1 ";\n" \
    "  @" P " add.rn.f32 " A2 ", " A2 ", " X2 "; @" P " add.rn.f32 " A3 ", " A3 ", " X3 ";\n"

/* Predicated scaling of one float4: X *= S. */
#define RT_TBF_SCALE4(P, X0, X1, X2, X3, S) \
    "  @" P " mul.rn.f32 " X0 ", " X0 ", " S "; @" P " mul.rn.f32 " X1 ", " X1 ", " S ";\n" \
    "  @" P " mul.rn.f32 " X2 ", " X2 ", " S "; @" P " mul.rn.f32 " X3 ", " X3 ", " S ";\n"

/* 1. alien_tbe_fwd_v4 / _v8: out[(b*T+t)*D + c] for bag tb = t*B + b handled by group tb; the lane owns
 *    float4 vector glane (and glane + G in v8). Same skip-invalid / MEAN contract and the same
 *    per-column summation order as alien_pr_tbe_fwd (bit-identical results). */
#define RT_TBF_FWD_HEAD(NAME) \
    ".visible .entry " NAME "(\n" \
    "  .param .u64 p_w, .param .u64 p_ro, .param .u64 p_idx, .param .u64 p_bo, .param .u64 p_psw, .param .u64 p_out,\n" \
    "  .param .s64 p_B, .param .s64 p_T, .param .s64 p_D, .param .s64 p_L, .param .s64 p_R,\n" \
    "  .param .s32 p_mode, .param .s32 p_idx64, .param .s32 p_ro64, .param .s32 p_bo64, .param .s32 p_lg\n" \
    ") {\n" \
    "  .reg .pred %p<32>; .reg .b32 %r<64>; .reg .b64 %rd<48>; .reg .f32 %f<64>;\n" \
    "  ld.param.u64 %rd0, [p_w]; ld.param.u64 %rd1, [p_ro]; ld.param.u64 %rd2, [p_idx]; ld.param.u64 %rd3, [p_bo];\n" \
    "  ld.param.u64 %rd4, [p_psw]; ld.param.u64 %rd5, [p_out]; ld.param.s64 %rd6, [p_B]; ld.param.s64 %rd7, [p_T];\n" \
    "  ld.param.s64 %rd8, [p_D]; ld.param.s64 %rd9, [p_L]; ld.param.s64 %rd10, [p_R];\n" \
    "  ld.param.s32 %r0, [p_mode]; ld.param.s32 %r2, [p_idx64]; ld.param.s32 %r3, [p_ro64]; ld.param.s32 %r4, [p_bo64];\n" \
    "  ld.param.s32 %r1, [p_lg];\n" \
    "  setp.ne.s32 %p1, %r2, 0; setp.ne.s32 %p2, %r3, 0; setp.ne.s32 %p3, %r4, 0; setp.ne.u64 %p4, %rd4, 0;\n" \
    RT_TBF_GROUP_GEOM \
    "  mov.u32 %r12, %ctaid.x; mov.u32 %r13, %ntid.x; mov.u32 %r14, %tid.x;\n" \
    "  mul.wide.u32 %rd11, %r12, %r13; cvt.u64.u32 %rd12, %r14; add.s64 %rd11, %rd11, %rd12; shr.u64 %rd12, %rd11, %r1;\n" \
    "  mul.lo.s64 %rd13, %rd6, %rd7; setp.ge.s64 %p0, %rd12, %rd13; @%p0 bra FV_END;\n" \
    "  div.s64 %rd14, %rd12, %rd6; mul.lo.s64 %rd15, %rd14, %rd6; sub.s64 %rd15, %rd12, %rd15;\n" \
    "  mad.lo.s64 %rd16, %rd15, %rd7, %rd14;\n" \
    RT_TBF_LDI("%p3", "%rd17", "%rd3", "%rd12") \
    "  add.s64 %rd41, %rd12, 1;\n" \
    RT_TBF_LDI("%p3", "%rd18", "%rd3", "%rd41") \
    RT_TBF_LDI("%p2", "%rd19", "%rd1", "%rd14") \
    "  add.s64 %rd41, %rd14, 1;\n" \
    RT_TBF_LDI("%p2", "%rd20", "%rd1", "%rd41") \
    "  setp.lt.s64 %p8, %rd17, 0; setp.gt.s64 %p9, %rd18, %rd9; or.pred %p8, %p8, %p9;\n" \
    "  setp.lt.s64 %p9, %rd18, %rd17; or.pred %p8, %p8, %p9; setp.lt.s64 %p9, %rd19, 0; or.pred %p8, %p8, %p9;\n" \
    "  setp.gt.s64 %p9, %rd20, %rd10; or.pred %p8, %p8, %p9; setp.lt.s64 %p9, %rd20, %rd19; or.pred %p8, %p8, %p9;\n" \
    "  shr.s64 %rd21, %rd8, 2; cvt.u64.u32 %rd22, %r8; cvt.u64.u32 %rd23, %r5; add.s64 %rd23, %rd22, %rd23;\n" \
    "  setp.lt.s64 %p10, %rd22, %rd21; setp.lt.s64 %p11, %rd23, %rd21; shl.b64 %rd22, %rd22, 4; shl.b64 %rd23, %rd23, 4;\n" \
    "  cvt.u32.u64 %r15, %rd8; shl.b32 %r15, %r15, 2;\n" \
    "  mov.f32 %f0, 0f00000000; mov.f32 %f1, 0f00000000; mov.f32 %f2, 0f00000000; mov.f32 %f3, 0f00000000;\n" \
    "  mov.f32 %f4, 0f00000000; mov.f32 %f5, 0f00000000; mov.f32 %f6, 0f00000000; mov.f32 %f7, 0f00000000;\n" \
    "  @%p8 bra FV_STORE;\n" \
    "  sub.s64 %rd24, %rd20, %rd19; mov.s64 %rd25, %rd17; cvt.u64.u32 %rd26, %r8; cvt.u64.u32 %rd27, %r5;\n"

/* Chunk loop: each lane loads one index (and psw) of the next G positions, then the group walks them
 * four at a time with broadcast rows. %r16 = this lane's global row (-1 when skipped). */
#define RT_TBF_FWD_CHUNK(X2) \
    "FV_CHUNK:\n" \
    "  setp.ge.s64 %p0, %rd25, %rd18; @%p0 bra FV_MEAN;\n" \
    "  add.s64 %rd28, %rd25, %rd26; setp.lt.s64 %p12, %rd28, %rd18; mov.u32 %r16, -1; mov.f32 %f30, 0f3F800000;\n" \
    "  @!%p12 bra FV_HAVE;\n" \
    RT_TBF_LDI("%p1", "%rd29", "%rd2", "%rd28") \
    "  setp.ge.s64 %p13, %rd29, 0; setp.lt.s64 %p14, %rd29, %rd24; and.pred %p13, %p13, %p14;\n" \
    "  @%p13 add.s64 %rd29, %rd29, %rd19; @%p13 cvt.u32.u64 %r16, %rd29;\n" \
    "  @%p4 shl.b64 %rd40, %rd28, 2; @%p4 add.s64 %rd40, %rd4, %rd40; @%p4 ld.global.nc.f32 %f30, [%rd40];\n" \
    "FV_HAVE:\n" \
    "  sub.s64 %rd29, %rd18, %rd25; min.s64 %rd29, %rd29, %rd27; cvt.u32.u64 %r17, %rd29; mov.u32 %r18, 0;\n" \
    "FV_J:\n" \
    "  setp.ge.u32 %p0, %r18, %r17; @%p0 bra FV_NEXT;\n" \
    "  add.u32 %r19, %r18, 1; add.u32 %r20, %r18, 2; add.u32 %r21, %r18, 3;\n" \
    "  shfl.sync.idx.b32 %r22, %r16, %r18, %r11, %r10; shfl.sync.idx.b32 %r23, %r16, %r19, %r11, %r10;\n" \
    "  shfl.sync.idx.b32 %r24, %r16, %r20, %r11, %r10; shfl.sync.idx.b32 %r25, %r16, %r21, %r11, %r10;\n" \
    "  setp.ge.s32 %p15, %r22, 0;\n" \
    "  setp.ge.s32 %p16, %r23, 0; setp.lt.u32 %p0, %r19, %r17; and.pred %p16, %p16, %p0;\n" \
    "  setp.ge.s32 %p17, %r24, 0; setp.lt.u32 %p0, %r20, %r17; and.pred %p17, %p17, %p0;\n" \
    "  setp.ge.s32 %p18, %r25, 0; setp.lt.u32 %p0, %r21, %r17; and.pred %p18, %p18, %p0;\n" \
    "  mul.wide.u32 %rd31, %r22, %r15; add.s64 %rd31, %rd31, %rd0; mul.wide.u32 %rd32, %r23, %r15; add.s64 %rd32, %rd32, %rd0;\n" \
    "  mul.wide.u32 %rd33, %r24, %r15; add.s64 %rd33, %rd33, %rd0; mul.wide.u32 %rd34, %r25, %r15; add.s64 %rd34, %rd34, %rd0;\n" \
    "  and.pred %p20, %p15, %p10; and.pred %p21, %p16, %p10; and.pred %p22, %p17, %p10; and.pred %p23, %p18, %p10;\n" \
    "  add.s64 %rd35, %rd31, %rd22; @%p20 ld.global.nc.v4.f32 {%f8, %f9, %f10, %f11}, [%rd35];\n" \
    "  add.s64 %rd35, %rd32, %rd22; @%p21 ld.global.nc.v4.f32 {%f12, %f13, %f14, %f15}, [%rd35];\n" \
    "  add.s64 %rd35, %rd33, %rd22; @%p22 ld.global.nc.v4.f32 {%f16, %f17, %f18, %f19}, [%rd35];\n" \
    "  add.s64 %rd35, %rd34, %rd22; @%p23 ld.global.nc.v4.f32 {%f20, %f21, %f22, %f23}, [%rd35];\n" \
    X2("  and.pred %p24, %p15, %p11; and.pred %p25, %p16, %p11; and.pred %p26, %p17, %p11; and.pred %p27, %p18, %p11;\n") \
    X2("  add.s64 %rd35, %rd31, %rd23; @%p24 ld.global.nc.v4.f32 {%f32, %f33, %f34, %f35}, [%rd35];\n") \
    X2("  add.s64 %rd35, %rd32, %rd23; @%p25 ld.global.nc.v4.f32 {%f36, %f37, %f38, %f39}, [%rd35];\n") \
    X2("  add.s64 %rd35, %rd33, %rd23; @%p26 ld.global.nc.v4.f32 {%f40, %f41, %f42, %f43}, [%rd35];\n") \
    X2("  add.s64 %rd35, %rd34, %rd23; @%p27 ld.global.nc.v4.f32 {%f44, %f45, %f46, %f47}, [%rd35];\n") \
    "  @!%p4 bra FV_ACC;\n" \
    "  shfl.sync.idx.b32 %f24, %f30, %r18, %r11, %r10; shfl.sync.idx.b32 %f25, %f30, %r19, %r11, %r10;\n" \
    "  shfl.sync.idx.b32 %f26, %f30, %r20, %r11, %r10; shfl.sync.idx.b32 %f27, %f30, %r21, %r11, %r10;\n" \
    RT_TBF_SCALE4("%p20", "%f8", "%f9", "%f10", "%f11", "%f24") \
    RT_TBF_SCALE4("%p21", "%f12", "%f13", "%f14", "%f15", "%f25") \
    RT_TBF_SCALE4("%p22", "%f16", "%f17", "%f18", "%f19", "%f26") \
    RT_TBF_SCALE4("%p23", "%f20", "%f21", "%f22", "%f23", "%f27") \
    X2(RT_TBF_SCALE4("%p24", "%f32", "%f33", "%f34", "%f35", "%f24")) \
    X2(RT_TBF_SCALE4("%p25", "%f36", "%f37", "%f38", "%f39", "%f25")) \
    X2(RT_TBF_SCALE4("%p26", "%f40", "%f41", "%f42", "%f43", "%f26")) \
    X2(RT_TBF_SCALE4("%p27", "%f44", "%f45", "%f46", "%f47", "%f27")) \
    "FV_ACC:\n" \
    RT_TBF_ADD4("%p20", "%f0", "%f1", "%f2", "%f3", "%f8", "%f9", "%f10", "%f11") \
    RT_TBF_ADD4("%p21", "%f0", "%f1", "%f2", "%f3", "%f12", "%f13", "%f14", "%f15") \
    RT_TBF_ADD4("%p22", "%f0", "%f1", "%f2", "%f3", "%f16", "%f17", "%f18", "%f19") \
    RT_TBF_ADD4("%p23", "%f0", "%f1", "%f2", "%f3", "%f20", "%f21", "%f22", "%f23") \
    X2(RT_TBF_ADD4("%p24", "%f4", "%f5", "%f6", "%f7", "%f32", "%f33", "%f34", "%f35")) \
    X2(RT_TBF_ADD4("%p25", "%f4", "%f5", "%f6", "%f7", "%f36", "%f37", "%f38", "%f39")) \
    X2(RT_TBF_ADD4("%p26", "%f4", "%f5", "%f6", "%f7", "%f40", "%f41", "%f42", "%f43")) \
    X2(RT_TBF_ADD4("%p27", "%f4", "%f5", "%f6", "%f7", "%f44", "%f45", "%f46", "%f47")) \
    "  add.u32 %r18, %r18, 4; bra FV_J;\n" \
    "FV_NEXT:\n" \
    "  add.s64 %rd25, %rd25, %rd27; bra FV_CHUNK;\n"

#define RT_TBF_FWD_TAIL(X2) \
    "FV_MEAN:\n" \
    "  setp.ne.s32 %p0, %r0, 1; @%p0 bra FV_STORE;\n" \
    "  sub.s64 %rd40, %rd18, %rd17; setp.le.s64 %p0, %rd40, 1; @%p0 bra FV_STORE;\n" \
    "  cvt.rn.f32.s64 %f24, %rd40; div.rn.f32 %f24, 0f3F800000, %f24;\n" \
    "  mul.rn.f32 %f0, %f0, %f24; mul.rn.f32 %f1, %f1, %f24; mul.rn.f32 %f2, %f2, %f24; mul.rn.f32 %f3, %f3, %f24;\n" \
    X2("  mul.rn.f32 %f4, %f4, %f24; mul.rn.f32 %f5, %f5, %f24; mul.rn.f32 %f6, %f6, %f24; mul.rn.f32 %f7, %f7, %f24;\n") \
    "FV_STORE:\n" \
    "  mul.lo.s64 %rd40, %rd16, %rd8; shl.b64 %rd40, %rd40, 2; add.s64 %rd40, %rd5, %rd40;\n" \
    "  add.s64 %rd41, %rd40, %rd22; @%p10 st.global.v4.f32 [%rd41], {%f0, %f1, %f2, %f3};\n" \
    X2("  add.s64 %rd41, %rd40, %rd23; @%p11 st.global.v4.f32 [%rd41], {%f4, %f5, %f6, %f7};\n") \
    "FV_END: ret;\n" \
    "}\n\n"

#define RT_TBF_FWD(NAME, X2) RT_TBF_FWD_HEAD(NAME) RT_TBF_FWD_CHUNK(X2) RT_TBF_FWD_TAIL(X2)

/* CR8-W3: 16-bit (bf16 / f16) weight tables. C names a conversion family: C##_UNP(R, F0, F1) widens the two
 * halves of the 32-bit word R (low half = lower column) exactly to f32, C##_PK(D, HI, LO) narrows two f32
 * to one word with round-to-nearest-even (the scalar kernels' cvt.rn.bf16.f32 / cvt.rn.f16.f32). */
#define RT_TBH_BF_UNP(R, F0, F1) \
    "  shl.b32 %hw19, " R ", 16; mov.b32 " F0 ", %hw19; and.b32 %hw19, " R ", 0xffff0000; mov.b32 " F1 ", %hw19;\n"
#define RT_TBH_HF_UNP(R, F0, F1) \
    "  mov.b32 {%hh0, %hh1}, " R "; cvt.f32.f16 " F0 ", %hh0; cvt.f32.f16 " F1 ", %hh1;\n"
#define RT_TBH_BF_PK(D, HI, LO) "  cvt.rn.bf16x2.f32 " D ", " HI ", " LO ";\n"
#define RT_TBH_HF_PK(D, HI, LO) "  cvt.rn.f16x2.f32 " D ", " HI ", " LO ";\n"
#define RT_TBH_UNP(C, R, F0, F1) C##_UNP(R, F0, F1)
#define RT_TBH_PK(C, D, HI, LO) C##_PK(D, HI, LO)

/* Widens one 128-bit row chunk (R0..R3 = 8 halves) into F + 0 .. F + 7 (register numbers %fN). */
#define RT_TBH_UNP8(C, R0, R1, R2, R3, F0, F1, F2, F3, F4, F5, F6, F7) \
    RT_TBH_UNP(C, R0, F0, F1) RT_TBH_UNP(C, R1, F2, F3) RT_TBH_UNP(C, R2, F4, F5) RT_TBH_UNP(C, R3, F6, F7)

/* Predicated scaling / in-order accumulate of 8 lanes (two float4 halves). */
#define RT_TBH_SCALE8(P, F0, F1, F2, F3, F4, F5, F6, F7, S) \
    RT_TBF_SCALE4(P, F0, F1, F2, F3, S) RT_TBF_SCALE4(P, F4, F5, F6, F7, S)
#define RT_TBH_ADD8(P, F0, F1, F2, F3, F4, F5, F6, F7) \
    RT_TBF_ADD4(P, "%f0", "%f1", "%f2", "%f3", F0, F1, F2, F3) RT_TBF_ADD4(P, "%f4", "%f5", "%f6", "%f7", F4, F5, F6, F7)

/* 1h. alien_tbe_fwd_bf16 / _f16: the f32 forward with 16-bit rows. G = nextpow2(D/8) lanes per bag; the lane owns
 *    the 8 columns of 128-bit chunk glane (one ld.global.nc.v4.u32 per row: twice the columns per load of the
 *    f32 kernel), widens them exactly and accumulates in f32 in index order, so the f32 output is bit-identical
 *    to alien_pr_tbe_fwd. Needs D % 8 == 0 and D <= 256. */
#define RT_TBH_FWD_HEAD(NAME) \
    ".visible .entry " NAME "(\n" \
    "  .param .u64 p_w, .param .u64 p_ro, .param .u64 p_idx, .param .u64 p_bo, .param .u64 p_psw, .param .u64 p_out,\n" \
    "  .param .s64 p_B, .param .s64 p_T, .param .s64 p_D, .param .s64 p_L, .param .s64 p_R,\n" \
    "  .param .s32 p_mode, .param .s32 p_idx64, .param .s32 p_ro64, .param .s32 p_bo64, .param .s32 p_lg\n" \
    ") {\n" \
    "  .reg .pred %p<32>; .reg .b32 %r<64>; .reg .b64 %rd<48>; .reg .f32 %f<48>; .reg .b32 %hw<40>; .reg .b16 %hh<2>;\n" \
    "  ld.param.u64 %rd0, [p_w]; ld.param.u64 %rd1, [p_ro]; ld.param.u64 %rd2, [p_idx]; ld.param.u64 %rd3, [p_bo];\n" \
    "  ld.param.u64 %rd4, [p_psw]; ld.param.u64 %rd5, [p_out]; ld.param.s64 %rd6, [p_B]; ld.param.s64 %rd7, [p_T];\n" \
    "  ld.param.s64 %rd8, [p_D]; ld.param.s64 %rd9, [p_L]; ld.param.s64 %rd10, [p_R];\n" \
    "  ld.param.s32 %r0, [p_mode]; ld.param.s32 %r2, [p_idx64]; ld.param.s32 %r3, [p_ro64]; ld.param.s32 %r4, [p_bo64];\n" \
    "  ld.param.s32 %r1, [p_lg];\n" \
    "  setp.ne.s32 %p1, %r2, 0; setp.ne.s32 %p2, %r3, 0; setp.ne.s32 %p3, %r4, 0; setp.ne.u64 %p4, %rd4, 0;\n" \
    RT_TBF_GROUP_GEOM \
    "  mov.u32 %r12, %ctaid.x; mov.u32 %r13, %ntid.x; mov.u32 %r14, %tid.x;\n" \
    "  mul.wide.u32 %rd11, %r12, %r13; cvt.u64.u32 %rd12, %r14; add.s64 %rd11, %rd11, %rd12; shr.u64 %rd12, %rd11, %r1;\n" \
    "  mul.lo.s64 %rd13, %rd6, %rd7; setp.ge.s64 %p0, %rd12, %rd13; @%p0 bra FH_END;\n" \
    "  div.s64 %rd14, %rd12, %rd6; mul.lo.s64 %rd15, %rd14, %rd6; sub.s64 %rd15, %rd12, %rd15;\n" \
    "  mad.lo.s64 %rd16, %rd15, %rd7, %rd14;\n" \
    RT_TBF_LDI("%p3", "%rd17", "%rd3", "%rd12") \
    "  add.s64 %rd41, %rd12, 1;\n" \
    RT_TBF_LDI("%p3", "%rd18", "%rd3", "%rd41") \
    RT_TBF_LDI("%p2", "%rd19", "%rd1", "%rd14") \
    "  add.s64 %rd41, %rd14, 1;\n" \
    RT_TBF_LDI("%p2", "%rd20", "%rd1", "%rd41") \
    "  setp.lt.s64 %p8, %rd17, 0; setp.gt.s64 %p9, %rd18, %rd9; or.pred %p8, %p8, %p9;\n" \
    "  setp.lt.s64 %p9, %rd18, %rd17; or.pred %p8, %p8, %p9; setp.lt.s64 %p9, %rd19, 0; or.pred %p8, %p8, %p9;\n" \
    "  setp.gt.s64 %p9, %rd20, %rd10; or.pred %p8, %p8, %p9; setp.lt.s64 %p9, %rd20, %rd19; or.pred %p8, %p8, %p9;\n" \
    "  shr.s64 %rd21, %rd8, 3; cvt.u64.u32 %rd22, %r8; setp.lt.s64 %p10, %rd22, %rd21; shl.b64 %rd22, %rd22, 4;\n" \
    "  cvt.u32.u64 %r15, %rd8; shl.b32 %r15, %r15, 1;\n" \
    "  mov.f32 %f0, 0f00000000; mov.f32 %f1, 0f00000000; mov.f32 %f2, 0f00000000; mov.f32 %f3, 0f00000000;\n" \
    "  mov.f32 %f4, 0f00000000; mov.f32 %f5, 0f00000000; mov.f32 %f6, 0f00000000; mov.f32 %f7, 0f00000000;\n" \
    "  @%p8 bra FH_STORE;\n" \
    "  sub.s64 %rd24, %rd20, %rd19; mov.s64 %rd25, %rd17; cvt.u64.u32 %rd26, %r8; cvt.u64.u32 %rd27, %r5;\n"

/* Row r of an 8-row step of the 16-bit forward: lane index source J (register), row predicate P (in-step), the
 * broadcast row RI, its in-group validity PV, row address A, raw words W0..W3 (%hwN). */
#define RT_TBH_ROWLD(J, RI, PV, PA, A, W0, W1, W2, W3) \
    "  shfl.sync.idx.b32 " RI ", %r16, " J ", %r11, %r10; setp.ge.s32 " PV ", " RI ", 0;\n" \
    "  setp.lt.u32 %p0, " J ", %r17; and.pred " PV ", " PV ", %p0; and.pred " PA ", " PV ", %p10;\n" \
    "  mul.wide.u32 " A ", " RI ", %r15; add.s64 " A ", " A ", %rd0; add.s64 " A ", " A ", %rd22;\n" \
    "  @" PA " ld.global.nc.v4.u32 {" W0 ", " W1 ", " W2 ", " W3 "}, [" A "];\n"

/* Widens, scales (psw broadcast from lane J into %f40, when present) and adds one loaded row (raw W0..W3) under PA. */
#define RT_TBH_ROWADD(C, J, PA, W0, W1, W2, W3) \
    RT_TBH_UNP8(C, W0, W1, W2, W3, "%f8", "%f9", "%f10", "%f11", "%f12", "%f13", "%f14", "%f15") \
    "  @%p4 shfl.sync.idx.b32 %f40, %f44, " J ", %r11, %r10; and.pred %p19, " PA ", %p4;\n" \
    RT_TBH_SCALE8("%p19", "%f8", "%f9", "%f10", "%f11", "%f12", "%f13", "%f14", "%f15", "%f40") \
    RT_TBH_ADD8(PA, "%f8", "%f9", "%f10", "%f11", "%f12", "%f13", "%f14", "%f15")

/* Chunk loop of the 16-bit forward (same index / psw broadcast as RT_TBF_FWD_CHUNK): 8 rows per step, all 8
 * 128-bit row loads issued before the first add (twice the f32 kernel's rows in flight, at the same register
 * budget, since a 16-bit row chunk is half the bytes); rows are then added in index order. */
#define RT_TBH_FWD_CHUNK(C) \
    "FH_CHUNK:\n" \
    "  setp.ge.s64 %p0, %rd25, %rd18; @%p0 bra FH_MEAN;\n" \
    "  add.s64 %rd28, %rd25, %rd26; setp.lt.s64 %p12, %rd28, %rd18; mov.u32 %r16, -1; mov.f32 %f44, 0f3F800000;\n" \
    "  @!%p12 bra FH_HAVE;\n" \
    RT_TBF_LDI("%p1", "%rd29", "%rd2", "%rd28") \
    "  setp.ge.s64 %p13, %rd29, 0; setp.lt.s64 %p14, %rd29, %rd24; and.pred %p13, %p13, %p14;\n" \
    "  @%p13 add.s64 %rd29, %rd29, %rd19; @%p13 cvt.u32.u64 %r16, %rd29;\n" \
    "  @%p4 shl.b64 %rd40, %rd28, 2; @%p4 add.s64 %rd40, %rd4, %rd40; @%p4 ld.global.nc.f32 %f44, [%rd40];\n" \
    "FH_HAVE:\n" \
    "  sub.s64 %rd29, %rd18, %rd25; min.s64 %rd29, %rd29, %rd27; cvt.u32.u64 %r17, %rd29; mov.u32 %r18, 0;\n" \
    "FH_J:\n" \
    "  setp.ge.u32 %p0, %r18, %r17; @%p0 bra FH_NEXT;\n" \
    "  add.u32 %r19, %r18, 1; add.u32 %r20, %r18, 2; add.u32 %r21, %r18, 3; add.u32 %r26, %r18, 4;\n" \
    "  add.u32 %r27, %r18, 5; add.u32 %r28, %r18, 6; add.u32 %r29, %r18, 7;\n" \
    RT_TBH_ROWLD("%r18", "%r22", "%p15", "%p20", "%rd31", "%hw0", "%hw1", "%hw2", "%hw3") \
    RT_TBH_ROWLD("%r19", "%r23", "%p16", "%p21", "%rd32", "%hw4", "%hw5", "%hw6", "%hw7") \
    RT_TBH_ROWLD("%r20", "%r24", "%p17", "%p22", "%rd33", "%hw8", "%hw9", "%hw10", "%hw11") \
    RT_TBH_ROWLD("%r21", "%r25", "%p18", "%p23", "%rd34", "%hw12", "%hw13", "%hw14", "%hw15") \
    RT_TBH_ROWLD("%r26", "%r30", "%p24", "%p28", "%rd35", "%hw20", "%hw21", "%hw22", "%hw23") \
    RT_TBH_ROWLD("%r27", "%r31", "%p25", "%p29", "%rd36", "%hw24", "%hw25", "%hw26", "%hw27") \
    RT_TBH_ROWLD("%r28", "%r32", "%p26", "%p30", "%rd37", "%hw28", "%hw29", "%hw30", "%hw31") \
    RT_TBH_ROWLD("%r29", "%r33", "%p27", "%p31", "%rd38", "%hw32", "%hw33", "%hw34", "%hw35") \
    RT_TBH_ROWADD(C, "%r18", "%p20", "%hw0", "%hw1", "%hw2", "%hw3") \
    RT_TBH_ROWADD(C, "%r19", "%p21", "%hw4", "%hw5", "%hw6", "%hw7") \
    RT_TBH_ROWADD(C, "%r20", "%p22", "%hw8", "%hw9", "%hw10", "%hw11") \
    RT_TBH_ROWADD(C, "%r21", "%p23", "%hw12", "%hw13", "%hw14", "%hw15") \
    RT_TBH_ROWADD(C, "%r26", "%p28", "%hw20", "%hw21", "%hw22", "%hw23") \
    RT_TBH_ROWADD(C, "%r27", "%p29", "%hw24", "%hw25", "%hw26", "%hw27") \
    RT_TBH_ROWADD(C, "%r28", "%p30", "%hw28", "%hw29", "%hw30", "%hw31") \
    RT_TBH_ROWADD(C, "%r29", "%p31", "%hw32", "%hw33", "%hw34", "%hw35") \
    "  add.u32 %r18, %r18, 8; bra FH_J;\n" \
    "FH_NEXT:\n" \
    "  add.s64 %rd25, %rd25, %rd27; bra FH_CHUNK;\n"

/* MEAN scaling and the two 128-bit f32 stores of the lane's 8 output columns. */
#define RT_TBH_FWD_TAIL \
    "FH_MEAN:\n" \
    "  setp.ne.s32 %p0, %r0, 1; @%p0 bra FH_STORE;\n" \
    "  sub.s64 %rd40, %rd18, %rd17; setp.le.s64 %p0, %rd40, 1; @%p0 bra FH_STORE;\n" \
    "  cvt.rn.f32.s64 %f45, %rd40; div.rn.f32 %f45, 0f3F800000, %f45;\n" \
    "  mul.rn.f32 %f0, %f0, %f45; mul.rn.f32 %f1, %f1, %f45; mul.rn.f32 %f2, %f2, %f45; mul.rn.f32 %f3, %f3, %f45;\n" \
    "  mul.rn.f32 %f4, %f4, %f45; mul.rn.f32 %f5, %f5, %f45; mul.rn.f32 %f6, %f6, %f45; mul.rn.f32 %f7, %f7, %f45;\n" \
    "FH_STORE:\n" \
    "  mul.lo.s64 %rd40, %rd16, %rd8; shl.b64 %rd40, %rd40, 2; add.s64 %rd40, %rd5, %rd40; shl.b64 %rd41, %rd22, 1;\n" \
    "  add.s64 %rd41, %rd40, %rd41; @%p10 st.global.v4.f32 [%rd41], {%f0, %f1, %f2, %f3};\n" \
    "  @%p10 st.global.v4.f32 [%rd41+16], {%f4, %f5, %f6, %f7};\n" \
    "FH_END: ret;\n" \
    "}\n\n"

#define RT_TBH_FWD(NAME, C) RT_TBH_FWD_HEAD(NAME) RT_TBH_FWD_CHUNK(C) RT_TBH_FWD_TAIL

/* Weight-type hooks of the update / long-run kernels (RT_TBW(WT, hook)): RT_TBW_F32 reproduces the CR5 f32
 * text exactly; the 16-bit families keep the f32 lane geometry (a lane owns float4 columns glane and glane + G)
 * but address 8-byte weight chunks (%hw4 row bytes, %hd0 / %hd1 chunk offsets), prefetch the raw words into
 * %hw0..3 (widened when the run becomes current, so the loads stay in flight) and narrow the updated row
 * with round-to-nearest-even, exactly like alien_pr_tbe_adagrad. */
#define RT_TBW(WT, N) WT##_##N
#define RT_TBW_F32_REGS ""
#define RT_TBW_F32_SETUP ""
#define RT_TBW_F32_ISSUE_W(X2) \
    "  mul.wide.u32 %rd24, %r50, %r18; add.s64 %rd24, %rd24, %rd0; add.s64 %rd25, %rd24, %rd10;\n" \
    "  @%p1 ld.global.v4.f32 {%f80, %f81, %f82, %f83}, [%rd25];\n" \
    X2("  add.s64 %rd26, %rd24, %rd11; @%p2 ld.global.v4.f32 {%f84, %f85, %f86, %f87}, [%rd26];\n")
#define RT_TBW_F32_ROT_W(X2) \
    "  mov.f32 %f48, %f80; mov.f32 %f49, %f81; mov.f32 %f50, %f82; mov.f32 %f51, %f83; mov.f32 %f72, %f88;\n" \
    X2("  mov.f32 %f52, %f84; mov.f32 %f53, %f85; mov.f32 %f54, %f86; mov.f32 %f55, %f87;\n")
#define RT_TBW_F32_WADDR \
    "  mul.wide.u32 %rd19, %r22, %r18; add.s64 %rd19, %rd19, %rd0; add.s64 %rd20, %rd19, %rd10; add.s64 %rd21, %rd19, %rd11;\n"
#define RT_TBW_F32_WST(X2) \
    "  @%p1 st.global.v4.f32 [%rd20], {%f48, %f49, %f50, %f51};\n" \
    X2("  @%p2 st.global.v4.f32 [%rd21], {%f52, %f53, %f54, %f55};\n")
#define RT_TBW_F32_LWLD(X2) \
    "  mov.f32 %f48, 0f00000000; mov.f32 %f49, 0f00000000; mov.f32 %f50, 0f00000000; mov.f32 %f51, 0f00000000;\n" \
    X2("  mov.f32 %f52, 0f00000000; mov.f32 %f53, 0f00000000; mov.f32 %f54, 0f00000000; mov.f32 %f55, 0f00000000;\n") \
    "  and.pred %p30, %p29, %p1; @%p30 ld.global.v4.f32 {%f48, %f49, %f50, %f51}, [%rd20];\n" \
    X2("  and.pred %p31, %p29, %p2; @%p31 ld.global.v4.f32 {%f52, %f53, %f54, %f55}, [%rd21];\n")

#define RT_TBH_REGS "  .reg .b32 %hw<20>; .reg .b64 %hd<2>; .reg .b16 %hh<2>;\n"
#define RT_TBH_SETUP "  shl.b32 %hw4, %r3, 1; mul.wide.u32 %hd0, %r8, 8; mul.wide.u32 %hd1, %r17, 8;\n"
#define RT_TBH_WZERO(X2) "  mov.u32 %hw0, 0; mov.u32 %hw1, 0;\n" X2("  mov.u32 %hw2, 0; mov.u32 %hw3, 0;\n")
#define RT_TBH_ISSUE_W(X2) \
    "  mul.wide.u32 %rd24, %r50, %hw4; add.s64 %rd24, %rd24, %rd0; add.s64 %rd25, %rd24, %hd0;\n" \
    "  @%p1 ld.global.v2.u32 {%hw0, %hw1}, [%rd25];\n" \
    X2("  add.s64 %rd26, %rd24, %hd1; @%p2 ld.global.v2.u32 {%hw2, %hw3}, [%rd26];\n")
#define RT_TBH_ROT_W(C, X2) \
    RT_TBH_UNP(C, "%hw0", "%f48", "%f49") RT_TBH_UNP(C, "%hw1", "%f50", "%f51") "  mov.f32 %f72, %f88;\n" \
    X2(RT_TBH_UNP(C, "%hw2", "%f52", "%f53") RT_TBH_UNP(C, "%hw3", "%f54", "%f55"))
#define RT_TBH_WADDR \
    "  mul.wide.u32 %rd19, %r22, %hw4; add.s64 %rd19, %rd19, %rd0; add.s64 %rd20, %rd19, %hd0; add.s64 %rd21, %rd19, %hd1;\n"
#define RT_TBH_WST(C, X2) \
    RT_TBH_PK(C, "%hw5", "%f49", "%f48") RT_TBH_PK(C, "%hw6", "%f51", "%f50") \
    "  @%p1 st.global.v2.u32 [%rd20], {%hw5, %hw6};\n" \
    X2(RT_TBH_PK(C, "%hw7", "%f53", "%f52") RT_TBH_PK(C, "%hw8", "%f55", "%f54") \
       "  @%p2 st.global.v2.u32 [%rd21], {%hw7, %hw8};\n")
#define RT_TBH_LWLD(C, X2) \
    RT_TBH_WZERO(X2) \
    "  and.pred %p30, %p29, %p1; @%p30 ld.global.v2.u32 {%hw0, %hw1}, [%rd20];\n" \
    X2("  and.pred %p31, %p29, %p2; @%p31 ld.global.v2.u32 {%hw2, %hw3}, [%rd21];\n") \
    RT_TBH_UNP(C, "%hw0", "%f48", "%f49") RT_TBH_UNP(C, "%hw1", "%f50", "%f51") \
    X2(RT_TBH_UNP(C, "%hw2", "%f52", "%f53") RT_TBH_UNP(C, "%hw3", "%f54", "%f55"))

#define RT_TBW_BF16_REGS RT_TBH_REGS
#define RT_TBW_BF16_SETUP RT_TBH_SETUP
#define RT_TBW_BF16_WZERO(X2) RT_TBH_WZERO(X2)
#define RT_TBW_BF16_ISSUE_W(X2) RT_TBH_ISSUE_W(X2)
#define RT_TBW_BF16_ROT_W(X2) RT_TBH_ROT_W(RT_TBH_BF, X2)
#define RT_TBW_BF16_WADDR RT_TBH_WADDR
#define RT_TBW_BF16_WST(X2) RT_TBH_WST(RT_TBH_BF, X2)
#define RT_TBW_BF16_LWLD(X2) RT_TBH_LWLD(RT_TBH_BF, X2)
#define RT_TBW_F16_REGS RT_TBH_REGS
#define RT_TBW_F16_SETUP RT_TBH_SETUP
#define RT_TBW_F16_WZERO(X2) RT_TBH_WZERO(X2)
#define RT_TBW_F16_ISSUE_W(X2) RT_TBH_ISSUE_W(X2)
#define RT_TBW_F16_ROT_W(X2) RT_TBH_ROT_W(RT_TBH_HF, X2)
#define RT_TBW_F16_WADDR RT_TBH_WADDR
#define RT_TBW_F16_WST(X2) RT_TBH_WST(RT_TBH_HF, X2)
#define RT_TBW_F16_LWLD(X2) RT_TBH_LWLD(RT_TBH_HF, X2)

/* Warp-per-bag prologue shared by the owner and keys kernels (T * B <= UINT32_MAX, so 32-bit division): bag
 * tb = warp index (exit past T * B), t = tb / B,
 * b = tb - t * B, s0 / s1 = bo[tb], bo[tb + 1] (%rd17 / %rd18), r0 / r1 = ro[t], ro[t + 1] (%rd19 / %rd20); exits
 * when the bag or the table segment is invalid (same contract as alien_pr_tbe_*). %r8 = lane, %r9 = tb + 1. */
#define RT_TBF_BAG_PROLOGUE \
    "  mov.u32 %r5, %ctaid.x; mov.u32 %r6, %ntid.x; mov.u32 %r7, %tid.x; and.b32 %r8, %r7, 31;\n" \
    "  mul.wide.u32 %rd11, %r5, %r6; cvt.u64.u32 %rd12, %r7; add.s64 %rd11, %rd11, %rd12; shr.u64 %rd12, %rd11, 5;\n" \
    "  mul.lo.s64 %rd13, %rd7, %rd8; setp.ge.s64 %p0, %rd12, %rd13; @%p0 bra BG_END;\n" \
    "  cvt.u32.u64 %r10, %rd12; cvt.u32.u64 %r11, %rd7; div.u32 %r12, %r10, %r11; mul.lo.u32 %r13, %r12, %r11;\n" \
    "  sub.u32 %r13, %r10, %r13; cvt.u64.u32 %rd14, %r12; cvt.u64.u32 %rd15, %r13;\n" \
    RT_TBF_LDI("%p3", "%rd17", "%rd3", "%rd12") \
    "  add.s64 %rd41, %rd12, 1;\n" \
    RT_TBF_LDI("%p3", "%rd18", "%rd3", "%rd41") \
    RT_TBF_LDI("%p2", "%rd19", "%rd1", "%rd14") \
    "  add.s64 %rd41, %rd14, 1;\n" \
    RT_TBF_LDI("%p2", "%rd20", "%rd1", "%rd41") \
    "  setp.lt.s64 %p8, %rd17, 0; setp.gt.s64 %p9, %rd18, %rd9; or.pred %p8, %p8, %p9;\n" \
    "  setp.lt.s64 %p9, %rd18, %rd17; or.pred %p8, %p8, %p9; setp.lt.s64 %p9, %rd19, 0; or.pred %p8, %p8, %p9;\n" \
    "  setp.gt.s64 %p9, %rd20, %rd10; or.pred %p8, %p8, %p9; setp.lt.s64 %p9, %rd20, %rd19; or.pred %p8, %p8, %p9;\n" \
    "  @%p8 bra BG_END; cvt.u32.u64 %r9, %rd12; add.u32 %r9, %r9, 1; cvt.u64.u32 %rd21, %r8;\n"

/* 2a. alien_tbe_bwd_owner: warp per valid bag; every position k in [s0, s1) records owner[k] = max(owner[k],
 *    tb + 1) (owner zero-filled). On monotone offsets each position has exactly its own bag; overlapping
 *    malformed bags resolve deterministically to the highest covering bag. */
#define RT_TBF_OWNER \
    ".visible .entry alien_tbe_bwd_owner(\n" \
    "  .param .u64 p_ro, .param .u64 p_bo, .param .u64 p_own,\n" \
    "  .param .s64 p_B, .param .s64 p_T, .param .s64 p_L, .param .s64 p_R, .param .s32 p_ro64, .param .s32 p_bo64\n" \
    ") {\n" \
    "  .reg .pred %p<16>; .reg .b32 %r<64>; .reg .b64 %rd<48>;\n" \
    "  ld.param.u64 %rd1, [p_ro]; ld.param.u64 %rd3, [p_bo]; ld.param.u64 %rd4, [p_own];\n" \
    "  ld.param.s64 %rd7, [p_B]; ld.param.s64 %rd8, [p_T]; ld.param.s64 %rd9, [p_L]; ld.param.s64 %rd10, [p_R];\n" \
    "  ld.param.s32 %r3, [p_ro64]; ld.param.s32 %r4, [p_bo64]; setp.ne.s32 %p2, %r3, 0; setp.ne.s32 %p3, %r4, 0;\n" \
    RT_TBF_BAG_PROLOGUE \
    "  add.s64 %rd22, %rd17, %rd21;\n" \
    "BO_L:\n" \
    "  setp.ge.s64 %p0, %rd22, %rd18; @%p0 bra BG_END;\n" \
    "  shl.b64 %rd23, %rd22, 2; add.s64 %rd23, %rd4, %rd23; red.global.max.u32 [%rd23], %r9;\n" \
    "  add.s64 %rd22, %rd22, 32; bra BO_L;\n" \
    "BG_END: ret;\n" \
    "}\n\n"

/* 2b. alien_tbe_bwd_keys: warp per valid bag; for each position k it owns (owner[k] == tb + 1) with a valid
 *    index, key[k] = ro[t] + idx[k] and val[k] = {b*T + t, scale}, scale = psw[k] * (MEAN ? 1/(s1-s0) : 1)
 *    computed exactly like alien_pr_tbe_accum. Other positions keep the 0xFFFFFFFF key fill (skipped). */
#define RT_TBF_KEYS \
    ".visible .entry alien_tbe_bwd_keys(\n" \
    "  .param .u64 p_ro, .param .u64 p_idx, .param .u64 p_bo, .param .u64 p_psw, .param .u64 p_own, .param .u64 p_key,\n" \
    "  .param .u64 p_val, .param .s64 p_B, .param .s64 p_T, .param .s64 p_L, .param .s64 p_R,\n" \
    "  .param .s32 p_mode, .param .s32 p_idx64, .param .s32 p_ro64, .param .s32 p_bo64\n" \
    ") {\n" \
    "  .reg .pred %p<16>; .reg .b32 %r<64>; .reg .b64 %rd<48>; .reg .f32 %f<8>;\n" \
    "  ld.param.u64 %rd1, [p_ro]; ld.param.u64 %rd2, [p_idx]; ld.param.u64 %rd3, [p_bo]; ld.param.u64 %rd4, [p_psw];\n" \
    "  ld.param.u64 %rd5, [p_own]; ld.param.u64 %rd6, [p_key]; ld.param.u64 %rd16, [p_val];\n" \
    "  ld.param.s64 %rd7, [p_B]; ld.param.s64 %rd8, [p_T]; ld.param.s64 %rd9, [p_L]; ld.param.s64 %rd10, [p_R];\n" \
    "  ld.param.s32 %r0, [p_mode]; ld.param.s32 %r2, [p_idx64]; ld.param.s32 %r3, [p_ro64]; ld.param.s32 %r4, [p_bo64];\n" \
    "  setp.ne.s32 %p1, %r2, 0; setp.ne.s32 %p2, %r3, 0; setp.ne.s32 %p3, %r4, 0; setp.ne.u64 %p4, %rd4, 0;\n" \
    RT_TBF_BAG_PROLOGUE \
    "  mad.lo.s64 %rd24, %rd15, %rd8, %rd14; cvt.u32.u64 %r21, %rd24; sub.s64 %rd25, %rd20, %rd19;\n" \
    "  mov.f32 %f0, 0f3F800000; setp.ne.s32 %p5, %r0, 1;\n" \
    "  sub.s64 %rd26, %rd18, %rd17; @!%p5 cvt.rn.f32.s64 %f1, %rd26; @!%p5 div.rn.f32 %f0, 0f3F800000, %f1;\n" \
    "  add.s64 %rd22, %rd17, %rd21;\n" \
    "KB_L:\n" \
    "  setp.ge.s64 %p0, %rd22, %rd18; @%p0 bra BG_END;\n" \
    "  shl.b64 %rd23, %rd22, 2; add.s64 %rd27, %rd5, %rd23; ld.global.u32 %r10, [%rd27];\n" \
    "  setp.ne.u32 %p6, %r10, %r9; @%p6 bra KB_N;\n" \
    RT_TBF_LDI("%p1", "%rd28", "%rd2", "%rd22") \
    "  setp.lt.s64 %p6, %rd28, 0; setp.ge.s64 %p7, %rd28, %rd25; or.pred %p6, %p6, %p7; @%p6 bra KB_N;\n" \
    "  add.s64 %rd28, %rd28, %rd19; cvt.u32.u64 %r20, %rd28; mov.f32 %f2, %f0;\n" \
    "  @%p4 add.s64 %rd29, %rd4, %rd23; @%p4 ld.global.nc.f32 %f3, [%rd29]; @%p4 mul.rn.f32 %f2, %f3, %f0;\n" \
    "  add.s64 %rd27, %rd6, %rd23; st.global.u32 [%rd27], %r20;\n" \
    "  mov.b32 %r22, %f2; shl.b64 %rd29, %rd22, 3; add.s64 %rd29, %rd16, %rd29; st.global.v2.u32 [%rd29], {%r21, %r22};\n" \
    "KB_N:\n" \
    "  add.s64 %rd22, %rd22, 32; bra KB_L;\n" \
    "BG_END: ret;\n" \
    "}\n\n"

/* 3. alien_tbe_rs_hist: 256-thread CTA per tile of 256 * ipt keys (ipt % 4 == 0); writes the tile's
 *    digit histogram digit-major: hist[d * ntiles + tile]. */
#define RT_TBF_HIST \
    ".visible .entry alien_tbe_rs_hist(\n" \
    "  .param .u64 p_key, .param .u64 p_hist, .param .u32 p_L, .param .u32 p_shift, .param .u32 p_ipt\n" \
    ") {\n" \
    "  .reg .pred %p<8>; .reg .b32 %r<40>; .reg .b64 %rd<16>;\n" \
    "  .shared .align 16 .b32 rh_h[256];\n" \
    "  ld.param.u64 %rd0, [p_key]; ld.param.u64 %rd1, [p_hist];\n" \
    "  ld.param.u32 %r0, [p_L]; ld.param.u32 %r1, [p_shift]; ld.param.u32 %r2, [p_ipt];\n" \
    "  mov.u32 %r3, %tid.x; mov.u32 %r4, %ctaid.x; mov.u32 %r5, rh_h; shl.b32 %r6, %r3, 2; add.u32 %r6, %r5, %r6;\n" \
    "  mov.u32 %r7, 0; st.shared.u32 [%r6], %r7; bar.sync 0;\n" \
    "  mul.lo.u32 %r8, %r4, %r2; shl.b32 %r8, %r8, 8; add.u32 %r8, %r8, %r3; mov.u32 %r9, 0;\n" \
    "RH_L:\n" \
    "  setp.ge.u32 %p0, %r9, %r2; @%p0 bra RH_D;\n" \
    "  add.u32 %r10, %r8, 256; add.u32 %r11, %r8, 512; add.u32 %r12, %r8, 768;\n" \
    "  setp.lt.u32 %p1, %r8, %r0; setp.lt.u32 %p2, %r10, %r0; setp.lt.u32 %p3, %r11, %r0; setp.lt.u32 %p4, %r12, %r0;\n" \
    "  mul.wide.u32 %rd3, %r8, 4; add.s64 %rd3, %rd0, %rd3; @%p1 ld.global.u32 %r13, [%rd3];\n" \
    "  @%p2 ld.global.u32 %r14, [%rd3+1024]; @%p3 ld.global.u32 %r15, [%rd3+2048]; @%p4 ld.global.u32 %r16, [%rd3+3072];\n" \
    RT_TBF_HIST_ONE("%p1", "%r13") RT_TBF_HIST_ONE("%p2", "%r14") RT_TBF_HIST_ONE("%p3", "%r15") \
    RT_TBF_HIST_ONE("%p4", "%r16") \
    "  add.u32 %r8, %r8, 1024; add.u32 %r9, %r9, 4; bra RH_L;\n" \
    "RH_D:\n" \
    "  bar.sync 0; ld.shared.u32 %r20, [%r6]; mov.u32 %r21, %nctaid.x;\n" \
    "  mad.lo.u32 %r21, %r3, %r21, %r4; mul.wide.u32 %rd4, %r21, 4; add.s64 %rd4, %rd1, %rd4; st.global.u32 [%rd4], %r20;\n" \
    "  ret;\n" \
    "}\n\n"

#define RT_TBF_HIST_ONE(P, K) \
    "  @" P " shr.b32 %r17, " K ", %r1; @" P " and.b32 %r17, %r17, 255; @" P " shl.b32 %r17, %r17, 2;\n" \
    "  @" P " add.u32 %r17, %r5, %r17; @" P " red.shared.add.u32 [%r17], 1;\n"

/* Inclusive warp scan of %r20 (u32) with shfl.sync.up; %r22 / %p5 scratch. */
#define RT_TBF_WSCAN \
    "  shfl.sync.up.b32 %r22|%p5, %r20, 1, 0, 0xffffffff; @%p5 add.u32 %r20, %r20, %r22;\n" \
    "  shfl.sync.up.b32 %r22|%p5, %r20, 2, 0, 0xffffffff; @%p5 add.u32 %r20, %r20, %r22;\n" \
    "  shfl.sync.up.b32 %r22|%p5, %r20, 4, 0, 0xffffffff; @%p5 add.u32 %r20, %r20, %r22;\n" \
    "  shfl.sync.up.b32 %r22|%p5, %r20, 8, 0, 0xffffffff; @%p5 add.u32 %r20, %r20, %r22;\n" \
    "  shfl.sync.up.b32 %r22|%p5, %r20, 16, 0, 0xffffffff; @%p5 add.u32 %r20, %r20, %r22;\n"

/* 4. alien_tbe_rs_scan: one 1024-thread CTA, in-place exclusive scan of hist[0, n) (n = 256 * ntiles,
 *    digit-major), so hist[d * ntiles + tile] becomes the output position of the tile's first key with
 *    digit d. Rows of 128 counts (one float4-sized group per lane, fully coalesced) are split into 32
 *    contiguous per-warp ranges: pass 1 sums each range, a CTA scan orders the warps, pass 2 rewrites
 *    each row with a lane scan plus the running warp carry. */
#define RT_TBF_SCAN \
    ".visible .entry alien_tbe_rs_scan(\n" \
    "  .param .u64 p_hist, .param .u32 p_n\n" \
    ") {\n" \
    "  .reg .pred %p<12>; .reg .b32 %r<64>; .reg .b64 %rd<16>;\n" \
    "  .shared .align 16 .b32 rs_w[32];\n" \
    "  ld.param.u64 %rd0, [p_hist]; ld.param.u32 %r0, [p_n];\n" \
    "  mov.u32 %r1, %tid.x; shr.b32 %r24, %r1, 5; and.b32 %r25, %r1, 31;\n" \
    "  shr.b32 %r2, %r0, 7; add.u32 %r3, %r2, 31; shr.b32 %r3, %r3, 5;\n" \
    "  mul.lo.u32 %r4, %r24, %r3; add.u32 %r5, %r4, %r3; min.u32 %r5, %r5, %r2;\n" \
    "  shl.b32 %r6, %r25, 4; cvt.u64.u32 %rd1, %r6; add.s64 %rd1, %rd0, %rd1;\n" \
    "  mov.u32 %r7, 0; mov.u32 %r8, %r4;\n" \
    "RS_SUM:\n" \
    "  setp.ge.u32 %p0, %r8, %r5; @%p0 bra RS_SUMD;\n" \
    "  add.u32 %r9, %r8, 1; add.u32 %r10, %r8, 2; add.u32 %r11, %r8, 3;\n" \
    "  setp.lt.u32 %p1, %r9, %r5; setp.lt.u32 %p2, %r10, %r5; setp.lt.u32 %p3, %r11, %r5;\n" \
    RT_TBF_SCAN_LD \
    "  add.u32 %r7, %r7, %r40; add.u32 %r7, %r7, %r41; add.u32 %r7, %r7, %r42; add.u32 %r7, %r7, %r43;\n" \
    "  add.u32 %r7, %r7, %r44; add.u32 %r7, %r7, %r45; add.u32 %r7, %r7, %r46; add.u32 %r7, %r7, %r47;\n" \
    "  add.u32 %r7, %r7, %r48; add.u32 %r7, %r7, %r49; add.u32 %r7, %r7, %r50; add.u32 %r7, %r7, %r51;\n" \
    "  add.u32 %r7, %r7, %r52; add.u32 %r7, %r7, %r53; add.u32 %r7, %r7, %r54; add.u32 %r7, %r7, %r55;\n" \
    "  add.u32 %r8, %r8, 4; bra RS_SUM;\n" \
    "RS_SUMD:\n" \
    "  mov.u32 %r20, %r7;\n" \
    RT_TBF_WSCAN \
    "  mov.u32 %r23, rs_w; shl.b32 %r26, %r24, 2; add.u32 %r26, %r23, %r26;\n" \
    "  setp.eq.u32 %p6, %r25, 31; @%p6 st.shared.u32 [%r26], %r20; bar.sync 0;\n" \
    "  setp.eq.u32 %p7, %r24, 0; @!%p7 bra RS_WAIT;\n" \
    "  shl.b32 %r27, %r25, 2; add.u32 %r27, %r23, %r27; ld.shared.u32 %r28, [%r27]; mov.u32 %r20, %r28;\n" \
    RT_TBF_WSCAN \
    "  sub.u32 %r20, %r20, %r28; st.shared.u32 [%r27], %r20;\n" \
    "RS_WAIT:\n" \
    "  bar.sync 0; ld.shared.u32 %r30, [%r26]; mov.u32 %r8, %r4;\n" \
    "RS_WR:\n" \
    "  setp.ge.u32 %p0, %r8, %r5; @%p0 bra RS_END;\n" \
    "  add.u32 %r9, %r8, 1; add.u32 %r10, %r8, 2; add.u32 %r11, %r8, 3;\n" \
    "  setp.lt.u32 %p1, %r9, %r5; setp.lt.u32 %p2, %r10, %r5; setp.lt.u32 %p3, %r11, %r5;\n" \
    RT_TBF_SCAN_LD \
    RT_TBF_SCAN_ROW("", "%r40", "%r41", "%r42", "%r43", "0") \
    RT_TBF_SCAN_ROW("@%p1 ", "%r44", "%r45", "%r46", "%r47", "512") \
    RT_TBF_SCAN_ROW("@%p2 ", "%r48", "%r49", "%r50", "%r51", "1024") \
    RT_TBF_SCAN_ROW("@%p3 ", "%r52", "%r53", "%r54", "%r55", "1536") \
    "  add.u32 %r8, %r8, 4; bra RS_WR;\n" \
    "RS_END: ret;\n" \
    "}\n\n"

/* Four predicated coalesced row loads (row %r8 + i, lane float4 at %rd1 + row * 512) into %r40..%r55. */
#define RT_TBF_SCAN_LD \
    "  mov.u32 %r44, 0; mov.u32 %r45, 0; mov.u32 %r46, 0; mov.u32 %r47, 0; mov.u32 %r48, 0; mov.u32 %r49, 0;\n" \
    "  mov.u32 %r50, 0; mov.u32 %r51, 0; mov.u32 %r52, 0; mov.u32 %r53, 0; mov.u32 %r54, 0; mov.u32 %r55, 0;\n" \
    "  mul.wide.u32 %rd2, %r8, 512; add.s64 %rd2, %rd1, %rd2;\n" \
    "  ld.global.v4.u32 {%r40, %r41, %r42, %r43}, [%rd2]; @%p1 ld.global.v4.u32 {%r44, %r45, %r46, %r47}, [%rd2+512];\n" \
    "  @%p2 ld.global.v4.u32 {%r48, %r49, %r50, %r51}, [%rd2+1024]; @%p3 ld.global.v4.u32 {%r52, %r53, %r54, %r55}, [%rd2+1536];\n"

/* Rewrites one 128-count row as exclusive offsets: lane sum, warp scan, carry %r30 advanced by the row total. */
#define RT_TBF_SCAN_ROW(P, A, B, C, D, OFF) \
    "  add.u32 %r12, " A ", " B "; add.u32 %r12, %r12, " C "; add.u32 %r12, %r12, " D "; mov.u32 %r20, %r12;\n" \
    RT_TBF_WSCAN \
    "  sub.u32 %r31, %r20, %r12; add.u32 %r31, %r31, %r30; add.u32 %r32, %r31, " A "; add.u32 %r33, %r32, " B ";\n" \
    "  add.u32 %r34, %r33, " C "; " P "st.global.v4.u32 [%rd2+" OFF "], {%r31, %r32, %r33, %r34};\n" \
    "  shfl.sync.idx.b32 %r35, %r20, 31, 31, 0xffffffff; add.u32 %r30, %r30, %r35;\n"

/* 5. alien_tbe_rs_scatter: same tiles as alien_tbe_rs_hist (ipt <= 8), 8 warps; warp w owns the
 *    contiguous sub-range [w * 32 * ipt, (w + 1) * 32 * ipt) of its tile. Phase 1 ranks each key among
 *    equal digits at earlier positions (match.any.sync, per-warp running counters); phase 2 turns the
 *    counters into tile-local and global bases; phase 3 stages (key, val) in shared memory in digit
 *    order; phase 4 writes the staged tile out as coalesced digit runs. Stable: equal keys keep order. */
#define RT_TBF_SCATTER \
    ".visible .entry alien_tbe_rs_scatter(\n" \
    "  .param .u64 p_kin, .param .u64 p_vin, .param .u64 p_kout, .param .u64 p_vout, .param .u64 p_hist,\n" \
    "  .param .u32 p_L, .param .u32 p_shift, .param .u32 p_ipt\n" \
    ") {\n" \
    "  .reg .pred %p<12>; .reg .b32 %r<64>; .reg .b64 %rd<16>;\n" \
    "  .shared .align 16 .b32 rc_cnt[2048];\n" \
    "  .shared .align 16 .b32 rc_rank[2048];\n" \
    "  .shared .align 16 .b32 rc_key[2048];\n" \
    "  .shared .align 16 .b64 rc_val[2048];\n" \
    "  .shared .align 16 .b32 rc_gofs[256];\n" \
    "  .shared .align 16 .b32 rc_w[8];\n" \
    "  ld.param.u64 %rd0, [p_kin]; ld.param.u64 %rd1, [p_vin]; ld.param.u64 %rd2, [p_kout]; ld.param.u64 %rd3, [p_vout];\n" \
    "  ld.param.u64 %rd4, [p_hist]; ld.param.u32 %r0, [p_L]; ld.param.u32 %r1, [p_shift]; ld.param.u32 %r2, [p_ipt];\n" \
    "  mov.u32 %r3, %tid.x; shr.b32 %r4, %r3, 5; and.b32 %r5, %r3, 31; mov.u32 %r6, %lanemask_lt;\n" \
    "  mov.u32 %r7, rc_cnt; mov.u32 %r8, rc_rank; shl.b32 %r9, %r3, 5; add.u32 %r9, %r7, %r9; mov.u32 %r10, 0;\n" \
    "  st.shared.v4.u32 [%r9], {%r10, %r10, %r10, %r10}; st.shared.v4.u32 [%r9+16], {%r10, %r10, %r10, %r10};\n" \
    "  bar.sync 0;\n" \
    "  mov.u32 %r11, %ctaid.x; mul.lo.u32 %r12, %r11, %r2; shl.b32 %r12, %r12, 8; shl.b32 %r13, %r2, 5;\n" \
    "  mad.lo.u32 %r14, %r4, %r13, %r12; add.u32 %r14, %r14, %r5;\n" \
    "  shl.b32 %r15, %r4, 10; add.u32 %r15, %r7, %r15;\n" \
    "  mul.lo.u32 %r16, %r4, %r13; add.u32 %r16, %r16, %r5; shl.b32 %r16, %r16, 2; add.u32 %r16, %r8, %r16;\n" \
    "  setp.lt.u32 %p1, %r14, %r0; mul.wide.u32 %rd5, %r14, 4; add.s64 %rd5, %rd0, %rd5; @%p1 ld.global.u32 %r17, [%rd5];\n" \
    "  mov.u32 %r18, 0; mov.u32 %r19, %r14; mov.u32 %r20, %r16;\n" \
    "RC_P1:\n" \
    "  setp.ge.u32 %p0, %r18, %r2; @%p0 bra RC_P1D;\n" \
    "  mov.u32 %r21, 256; @%p1 shr.b32 %r21, %r17, %r1; @%p1 and.b32 %r21, %r21, 255;\n" \
    "  add.u32 %r22, %r19, 32; add.u32 %r23, %r18, 1; setp.lt.u32 %p2, %r23, %r2; setp.lt.u32 %p3, %r22, %r0;\n" \
    "  and.pred %p2, %p2, %p3; mul.wide.u32 %rd5, %r22, 4; add.s64 %rd5, %rd0, %rd5; @%p2 ld.global.u32 %r24, [%rd5];\n" \
    "  match.any.sync.b32 %r25, %r21, 0xffffffff;\n" \
    "  and.b32 %r26, %r25, %r6; popc.b32 %r27, %r26; popc.b32 %r28, %r25;\n" \
    "  setp.eq.u32 %p4, %r26, 0; and.pred %p4, %p4, %p1;\n" \
    "  shl.b32 %r29, %r21, 2; add.u32 %r29, %r15, %r29; mov.u32 %r30, 0; @%p1 ld.shared.u32 %r30, [%r29];\n" \
    "  add.u32 %r31, %r30, %r27; st.shared.u32 [%r20], %r31;\n" \
    "  bar.warp.sync 0xffffffff;\n" \
    "  add.u32 %r32, %r30, %r28; @%p4 st.shared.u32 [%r29], %r32;\n" \
    "  bar.warp.sync 0xffffffff;\n" \
    "  mov.u32 %r17, %r24; mov.pred %p1, %p2; mov.u32 %r19, %r22; mov.u32 %r18, %r23; add.u32 %r20, %r20, 128;\n" \
    "  bra RC_P1;\n" \
    "RC_P1D:\n" \
    "  bar.sync 0;\n" \
    RT_TBF_SCATTER_BASES \
    RT_TBF_SCATTER_MOVE

/* Phase 2 (thread d = tid): per-warp counts -> tile-local bases (exclusive over digits, then warps) and
 * the digit's global offset gofs[d] = scanned hist[d * ntiles + tile] - local digit start. */
#define RT_TBF_SCATTER_BASES \
    "  shl.b32 %r35, %r3, 2; add.u32 %r35, %r7, %r35;\n" \
    "  ld.shared.u32 %r40, [%r35]; ld.shared.u32 %r41, [%r35+1024]; ld.shared.u32 %r42, [%r35+2048];\n" \
    "  ld.shared.u32 %r43, [%r35+3072]; ld.shared.u32 %r44, [%r35+4096]; ld.shared.u32 %r45, [%r35+5120];\n" \
    "  ld.shared.u32 %r46, [%r35+6144]; ld.shared.u32 %r47, [%r35+7168];\n" \
    "  add.u32 %r36, %r40, %r41; add.u32 %r36, %r36, %r42; add.u32 %r36, %r36, %r43; add.u32 %r36, %r36, %r44;\n" \
    "  add.u32 %r36, %r36, %r45; add.u32 %r36, %r36, %r46; add.u32 %r36, %r36, %r47; mov.u32 %r20, %r36;\n" \
    RT_TBF_WSCAN \
    "  mov.u32 %r37, rc_w; shl.b32 %r38, %r4, 2; add.u32 %r38, %r37, %r38; setp.eq.u32 %p6, %r5, 31;\n" \
    "  @%p6 st.shared.u32 [%r38], %r20; bar.sync 0; mov.u32 %r39, 0; mov.u32 %r48, 0;\n" \
    "RC_WP:\n" \
    "  setp.ge.u32 %p0, %r48, %r4; @%p0 bra RC_WPD;\n" \
    "  shl.b32 %r49, %r48, 2; add.u32 %r49, %r37, %r49; ld.shared.u32 %r50, [%r49]; add.u32 %r39, %r39, %r50;\n" \
    "  add.u32 %r48, %r48, 1; bra RC_WP;\n" \
    "RC_WPD:\n" \
    "  add.u32 %r39, %r39, %r20; sub.u32 %r39, %r39, %r36;\n" \
    "  mov.u32 %r51, %nctaid.x; mad.lo.u32 %r51, %r3, %r51, %r11; mul.wide.u32 %rd6, %r51, 4; add.s64 %rd6, %rd4, %rd6;\n" \
    "  ld.global.u32 %r52, [%rd6]; sub.u32 %r52, %r52, %r39; mov.u32 %r53, rc_gofs; shl.b32 %r54, %r3, 2;\n" \
    "  add.u32 %r54, %r53, %r54; st.shared.u32 [%r54], %r52;\n" \
    "  st.shared.u32 [%r35], %r39; add.u32 %r39, %r39, %r40; st.shared.u32 [%r35+1024], %r39; add.u32 %r39, %r39, %r41;\n" \
    "  st.shared.u32 [%r35+2048], %r39; add.u32 %r39, %r39, %r42; st.shared.u32 [%r35+3072], %r39; add.u32 %r39, %r39, %r43;\n" \
    "  st.shared.u32 [%r35+4096], %r39; add.u32 %r39, %r39, %r44; st.shared.u32 [%r35+5120], %r39; add.u32 %r39, %r39, %r45;\n" \
    "  st.shared.u32 [%r35+6144], %r39; add.u32 %r39, %r39, %r46; st.shared.u32 [%r35+7168], %r39;\n" \
    "  bar.sync 0;\n"

/* Phases 3 and 4: stage each key / val at its tile-local position, then copy the tile out in local order. */
#define RT_TBF_SCATTER_MOVE \
    "  mov.u32 %r55, rc_key; mov.u32 %r56, rc_val; mov.u32 %r18, 0; mov.u32 %r19, %r14; mov.u32 %r20, %r16;\n" \
    "RC_P3:\n" \
    "  setp.ge.u32 %p0, %r18, %r2; @%p0 bra RC_P3D;\n" \
    "  setp.lt.u32 %p1, %r19, %r0; @!%p1 bra RC_P3N;\n" \
    "  mul.wide.u32 %rd5, %r19, 4; add.s64 %rd5, %rd0, %rd5; ld.global.u32 %r17, [%rd5];\n" \
    "  mul.wide.u32 %rd7, %r19, 8; add.s64 %rd7, %rd1, %rd7; ld.global.v2.u32 {%r24, %r25}, [%rd7];\n" \
    "  shr.b32 %r21, %r17, %r1; and.b32 %r21, %r21, 255; shl.b32 %r29, %r21, 2; add.u32 %r29, %r15, %r29;\n" \
    "  ld.shared.u32 %r30, [%r29]; ld.shared.u32 %r31, [%r20]; add.u32 %r32, %r30, %r31;\n" \
    "  shl.b32 %r33, %r32, 2; add.u32 %r33, %r55, %r33; st.shared.u32 [%r33], %r17;\n" \
    "  shl.b32 %r34, %r32, 3; add.u32 %r34, %r56, %r34; st.shared.v2.u32 [%r34], {%r24, %r25};\n" \
    "RC_P3N:\n" \
    "  add.u32 %r18, %r18, 1; add.u32 %r19, %r19, 32; add.u32 %r20, %r20, 128; bra RC_P3;\n" \
    "RC_P3D:\n" \
    "  bar.sync 0; sub.u32 %r57, %r0, %r12; shl.b32 %r58, %r2, 8; min.u32 %r57, %r57, %r58; mov.u32 %r59, %r3;\n" \
    "RC_P4:\n" \
    "  setp.ge.u32 %p0, %r59, %r57; @%p0 bra RC_END;\n" \
    "  shl.b32 %r33, %r59, 2; add.u32 %r33, %r55, %r33; ld.shared.u32 %r17, [%r33];\n" \
    "  shl.b32 %r34, %r59, 3; add.u32 %r34, %r56, %r34; ld.shared.v2.u32 {%r24, %r25}, [%r34];\n" \
    "  shr.b32 %r21, %r17, %r1; and.b32 %r21, %r21, 255; shl.b32 %r21, %r21, 2; add.u32 %r21, %r53, %r21;\n" \
    "  ld.shared.u32 %r30, [%r21]; add.u32 %r30, %r30, %r59;\n" \
    "  mul.wide.u32 %rd8, %r30, 4; add.s64 %rd8, %rd2, %rd8; st.global.u32 [%rd8], %r17;\n" \
    "  mul.wide.u32 %rd9, %r30, 8; add.s64 %rd9, %rd3, %rd9; st.global.v2.u32 [%rd9], {%r24, %r25};\n" \
    "  add.u32 %r59, %r59, 256; bra RC_P4;\n" \
    "RC_END: ret;\n" \
    "}\n\n"

/* 6. alien_tbe_bwd_heads: thread per 4 sorted positions; a valid run head (key < R, key != previous key)
 *    is appended to heads[] as {position, row} after a CTA-wide scan, with one atom.add per CTA on the i64
 *    count *cnt. */
#define RT_TBF_HEADS \
    ".visible .entry alien_tbe_bwd_heads(\n" \
    "  .param .u64 p_key, .param .u64 p_heads, .param .u64 p_cnt, .param .u32 p_L, .param .u32 p_R\n" \
    ") {\n" \
    "  .reg .pred %p<16>; .reg .b32 %r<48>; .reg .b64 %rd<16>;\n" \
    "  .shared .align 16 .b32 hd_w[12];\n" \
    "  ld.param.u64 %rd0, [p_key]; ld.param.u64 %rd1, [p_heads]; ld.param.u64 %rd2, [p_cnt];\n" \
    "  ld.param.u32 %r0, [p_L]; ld.param.u32 %r1, [p_R];\n" \
    "  mov.u32 %r2, %ctaid.x; mov.u32 %r3, %tid.x; shl.b32 %r4, %r2, 8; add.u32 %r4, %r4, %r3; shl.b32 %r4, %r4, 2;\n" \
    "  mov.u32 %r10, -1; mov.u32 %r11, -1; mov.u32 %r12, -1; mov.u32 %r13, -1; mov.u32 %r14, -1;\n" \
    "  mul.wide.u32 %rd3, %r4, 4; add.s64 %rd3, %rd0, %rd3; add.u32 %r5, %r4, 3; setp.lt.u32 %p1, %r5, %r0;\n" \
    "  @%p1 ld.global.v4.u32 {%r11, %r12, %r13, %r14}, [%rd3]; @%p1 bra HD_LD;\n" \
    "  setp.lt.u32 %p2, %r4, %r0; @%p2 ld.global.u32 %r11, [%rd3]; add.u32 %r6, %r4, 1; setp.lt.u32 %p2, %r6, %r0;\n" \
    "  @%p2 ld.global.u32 %r12, [%rd3+4]; add.u32 %r6, %r4, 2; setp.lt.u32 %p2, %r6, %r0; @%p2 ld.global.u32 %r13, [%rd3+8];\n" \
    "HD_LD:\n" \
    "  setp.ne.u32 %p3, %r4, 0; setp.lt.u32 %p4, %r4, %r0; and.pred %p3, %p3, %p4; @%p3 ld.global.u32 %r10, [%rd3+-4];\n" \
    RT_TBF_HD_FLAG("%p6", "%r11", "%r10") RT_TBF_HD_FLAG("%p7", "%r12", "%r11") \
    RT_TBF_HD_FLAG("%p8", "%r13", "%r12") RT_TBF_HD_FLAG("%p9", "%r14", "%r13") \
    "  selp.u32 %r15, 1, 0, %p6; selp.u32 %r16, 1, 0, %p7; selp.u32 %r17, 1, 0, %p8; selp.u32 %r18, 1, 0, %p9;\n" \
    "  add.u32 %r19, %r15, %r16; add.u32 %r19, %r19, %r17; add.u32 %r19, %r19, %r18; mov.u32 %r20, %r19;\n" \
    RT_TBF_WSCAN \
    "  mov.u32 %r23, hd_w; shr.b32 %r24, %r3, 5; and.b32 %r25, %r3, 31; shl.b32 %r26, %r24, 2; add.u32 %r26, %r23, %r26;\n" \
    "  setp.eq.u32 %p10, %r25, 31; @%p10 st.shared.u32 [%r26], %r20; bar.sync 0;\n" \
    "  setp.ne.u32 %p10, %r3, 0; @%p10 bra HD_WAIT;\n" \
    "  mov.u32 %r27, 0; mov.u32 %r28, 0;\n" \
    "HD_TOT:\n" \
    "  setp.ge.u32 %p0, %r28, 8; @%p0 bra HD_TOTD;\n" \
    "  shl.b32 %r29, %r28, 2; add.u32 %r29, %r23, %r29; ld.shared.u32 %r30, [%r29]; st.shared.u32 [%r29], %r27;\n" \
    "  add.u32 %r27, %r27, %r30; add.u32 %r28, %r28, 1; bra HD_TOT;\n" \
    "HD_TOTD:\n" \
    "  mov.u32 %r31, 0; setp.eq.u32 %p11, %r27, 0; cvt.u64.u32 %rd4, %r27;\n" \
    "  @!%p11 atom.global.add.u64 %rd5, [%rd2], %rd4; @!%p11 cvt.u32.u64 %r31, %rd5; st.shared.u32 [%r23+32], %r31;\n" \
    "HD_WAIT:\n" \
    "  bar.sync 0; ld.shared.u32 %r32, [%r26]; ld.shared.u32 %r33, [%r23+32];\n" \
    "  add.u32 %r32, %r32, %r33; add.u32 %r32, %r32, %r20; sub.u32 %r32, %r32, %r19;\n" \
    RT_TBF_HD_PUT("%p6", "0", "%r11") RT_TBF_HD_PUT("%p7", "1", "%r12") RT_TBF_HD_PUT("%p8", "2", "%r13") \
    RT_TBF_HD_PUT("%p9", "3", "%r14") \
    "  ret;\n" \
    "}\n\n"

/* Head flag of one position: valid (key < R, which also excludes positions past L) and != previous. */
#define RT_TBF_HD_FLAG(P, K, PREV) \
    "  setp.lt.u32 " P ", " K ", %r1; setp.ne.u32 %p5, " K ", " PREV "; and.pred " P ", " P ", %p5;\n"

/* Appends {position %r4 + OFF, row K} at heads[%r32++] when P. */
#define RT_TBF_HD_PUT(P, OFF, K) \
    "  @" P " add.u32 %r34, %r4, " OFF "; @" P " mul.wide.u32 %rd6, %r32, 8; @" P " add.s64 %rd6, %rd1, %rd6;\n" \
    "  @" P " st.global.v2.u32 [%rd6], {%r34, " K "}; @" P " add.u32 %r32, %r32, 1;\n"

/* 7. alien_tbe_bwd_update_v4 / _v8: grid-stride over row runs, group (G lanes) per run, lane owns float4
 *    vector glane (and glane + G in v8). A run of RT_TBF_LONG_MIN or more positions is appended to the long-run
 *    list for alien_tbe_bwd_long_* instead. Software-pipelined across runs: while run r is gathered and
 *    updated, run r + stride already has its (key, val) chunk, weight row and accumulator loads in flight
 *    and the head of r + 2 * stride is being fetched. Gradient = sum over the run (index order) of
 *    dout[drow] * scale with mul.rn + add.rn; then rt_tbe_adagrad_update_row_ex in RNE f32 mode: g_eff =
 *    g (+ wd * w), 16-lane partials of g_eff^2 in lane order plus the sequential tail, acc' = acc + sum *
 *    (1/D) (copy when sum == 0), w -= g_eff * (lr / (sqrt(acc') + eps)) with the lr * (g_eff / denom)
 *    fallback. Launched as 128-thread CTAs. */
#define RT_TBF_UPD_HEAD(NAME, X2, WT) \
    ".visible .entry " NAME "(\n" \
    "  .param .u64 p_w, .param .u64 p_acc, .param .u64 p_key, .param .u64 p_val, .param .u64 p_heads, .param .u64 p_cnt,\n" \
    "  .param .u64 p_dout, .param .u32 p_L, .param .u32 p_D,\n" \
    "  .param .f32 p_lr, .param .f32 p_eps, .param .f32 p_wd, .param .f32 p_inv_d, .param .s32 p_lg,\n" \
    "  .param .u64 p_long, .param .u64 p_nlong\n" \
    ") {\n" \
    "  .reg .pred %p<32>; .reg .b32 %r<64>; .reg .b64 %rd<48>; .reg .f32 %f<96>;\n" RT_TBW(WT, REGS) \
    "  ld.param.u64 %rd0, [p_w]; ld.param.u64 %rd1, [p_acc]; ld.param.u64 %rd2, [p_key]; ld.param.u64 %rd3, [p_val];\n" \
    "  ld.param.u64 %rd4, [p_heads]; ld.param.u64 %rd5, [p_cnt]; ld.param.u64 %rd6, [p_dout];\n" \
    "  ld.param.u32 %r2, [p_L]; ld.param.u32 %r3, [p_D];\n" \
    "  ld.param.f32 %f0, [p_lr]; ld.param.f32 %f1, [p_eps]; ld.param.f32 %f2, [p_wd]; ld.param.f32 %f3, [p_inv_d];\n" \
    "  ld.param.s32 %r1, [p_lg]; ld.param.u64 %rd30, [p_long]; ld.param.u64 %rd31, [p_nlong];\n" \
    RT_TBF_UPD_SETUP RT_TBW(WT, SETUP) \
    "  mov.u32 %r12, %ctaid.x; mov.u32 %r13, %ntid.x; mov.u32 %r14, %tid.x; mov.u32 %r15, %nctaid.x;\n" \
    "  mul.wide.u32 %rd7, %r12, %r13; cvt.u64.u32 %rd8, %r14; add.s64 %rd7, %rd7, %rd8; shr.u64 %rd7, %rd7, %r1;\n" \
    "  mul.wide.u32 %rd8, %r15, %r13; shr.u64 %rd8, %rd8, %r1;\n" \
    "  ld.global.u64 %rd9, [%rd5];\n" \
    "  setp.ge.s64 %p0, %rd7, %rd9; @%p0 bra UR_END;\n" \
    "  shl.b64 %rd12, %rd7, 3; add.s64 %rd12, %rd4, %rd12; ld.global.v2.u32 {%r47, %r48}, [%rd12];\n" \
    "  mov.s64 %rd23, %rd7;\n" \
    RT_TBW(WT, WZERO)(X2) \
    RT_TBF_UPD_ISSUE(X2, WT) \
    RT_TBF_UPD_ROTATE(X2, WT) \
    "UR_LOOP:\n" \
    "  setp.ge.s64 %p0, %rd7, %rd9; @%p0 bra UR_END;\n" \
    "  setp.eq.u32 %p5, %r25, %r22; vote.sync.ballot.b32 %r28, %p5, %r10; shr.b32 %r28, %r28, %r9;\n" \
    "  and.b32 %r28, %r28, %r20; popc.b32 %r29, %r28;\n" \
    "  setp.eq.u32 %p26, %r29, %r5; @!%p26 bra UR_ISLONG;\n" \
    "  add.u32 %r56, %r21, " RT_TBF_LONG_MIN1 "; setp.lt.u32 %p26, %r56, %r2; mov.u32 %r57, -1;\n" \
    "  mul.wide.u32 %rd13, %r56, 4; add.s64 %rd13, %rd2, %rd13; @%p26 ld.global.u32 %r57, [%rd13];\n" \
    "  setp.eq.u32 %p26, %r57, %r22;\n" \
    "UR_ISLONG:\n" \
    "  add.s64 %rd23, %rd7, %rd8; setp.lt.s64 %p28, %rd23, %rd9; @!%p28 bra UR_NOPF;\n" \
    RT_TBF_UPD_ISSUE(X2, WT) \
    "UR_NOPF:\n" \
    "  @!%p26 bra UR_SHORT;\n" \
    "  setp.eq.u32 %p27, %r8, 0; @%p27 atom.global.add.u32 %r58, [%rd31], 1;\n" \
    "  @%p27 mul.wide.u32 %rd13, %r58, 8; @%p27 add.s64 %rd13, %rd30, %rd13; @%p27 st.global.v2.u32 [%rd13], {%r21, %r22};\n" \
    "  bra UR_NEXT;\n" \
    "UR_SHORT:\n" \
    "  mov.f32 %f8, 0f00000000; mov.f32 %f9, 0f00000000; mov.f32 %f10, 0f00000000; mov.f32 %f11, 0f00000000;\n" \
    "  mov.f32 %f12, 0f00000000; mov.f32 %f13, 0f00000000; mov.f32 %f14, 0f00000000; mov.f32 %f15, 0f00000000;\n" \
    "  mov.u32 %r23, %r21; bra UR_GATHER;\n"

/* Lane geometry (RT_TBF_GROUP_GEOM) plus the per-lane vector predicates and offsets shared by the update and
 * long-run kernels: %r16 nvec, %p1 / %p2 own float4 0 / 1, %rd10 / %rd11 their byte offsets, %r18 row bytes,
 * %r19 = D / 16, %r20 unshifted group mask, %p3 wd != 0. */
#define RT_TBF_UPD_SETUP \
    RT_TBF_GROUP_GEOM \
    "  shr.b32 %r16, %r3, 2; add.u32 %r17, %r8, %r5; setp.lt.u32 %p1, %r8, %r16; setp.lt.u32 %p2, %r17, %r16;\n" \
    "  mul.wide.u32 %rd10, %r8, 16; mul.wide.u32 %rd11, %r17, 16; shl.b32 %r18, %r3, 2; shr.b32 %r19, %r3, 4;\n" \
    "  shr.b32 %r20, %r10, %r9; setp.ne.f32 %p3, %f2, 0f00000000;\n"

/* Zeroes the prefetched weight registers once: a padding lane (!%p1 / !%p2, D / 4 not a power of 2) never
 * loads them, so its g_eff = g + wd * w on the wd != 0 path reads a defined 0 (results are masked anyway). */
#define RT_TBW_F32_WZERO(X2) \
    "  mov.f32 %f80, 0f00000000; mov.f32 %f81, 0f00000000; mov.f32 %f82, 0f00000000; mov.f32 %f83, 0f00000000;\n" \
    X2("  mov.f32 %f84, 0f00000000; mov.f32 %f85, 0f00000000; mov.f32 %f86, 0f00000000; mov.f32 %f87, 0f00000000;\n")

/* Issues the loads of run %rd23 (head {%r47 position, %r48 row} already loaded) into the "next" registers:
 * (key, val) of its first G positions (%r53, %r54 / %r55; key 0xFFFFFFFF past L), weight row (%f80..),
 * accumulator (%f88); then fetches the head of run %rd23 + stride into %r47 / %r48. */
#define RT_TBF_UPD_ISSUE(X2, WT) \
    "  mov.u32 %r49, %r47; mov.u32 %r50, %r48; add.u32 %r24, %r49, %r8; setp.lt.u32 %p30, %r24, %r2;\n" \
    "  mov.u32 %r53, -1; mul.wide.u32 %rd13, %r24, 4; add.s64 %rd13, %rd2, %rd13; @%p30 ld.global.u32 %r53, [%rd13];\n" \
    "  mul.wide.u32 %rd13, %r24, 8; add.s64 %rd13, %rd3, %rd13; @%p30 ld.global.v2.u32 {%r54, %r55}, [%rd13];\n" \
    RT_TBW(WT, ISSUE_W)(X2) \
    "  mul.wide.u32 %rd27, %r50, 4; add.s64 %rd27, %rd1, %rd27; ld.global.f32 %f88, [%rd27];\n" \
    "  add.s64 %rd28, %rd23, %rd8; setp.lt.s64 %p31, %rd28, %rd9; shl.b64 %rd12, %rd28, 3; add.s64 %rd12, %rd4, %rd12;\n" \
    "  @%p31 ld.global.v2.u32 {%r47, %r48}, [%rd12];\n"

/* Makes the prefetched "next" run current: position %r21, row %r22, first-chunk key / val %r25..%r27,
 * weights %f48.. and accumulator %f72 (their addresses are recomputed from the row when stored). */
#define RT_TBF_UPD_ROTATE(X2, WT) \
    "  mov.u32 %r21, %r49; mov.u32 %r22, %r50; mov.u32 %r25, %r53; mov.u32 %r26, %r54; mov.u32 %r27, %r55;\n" \
    RT_TBW(WT, ROT_W)(X2) \
    "  mov.s64 %rd7, %rd23;\n"

/* Run walk: the group sums the dout rows of the m in-run lanes of the current chunk four at a time in index
 * order; a run that fills the chunk continues with the next G positions loaded here. */
#define RT_TBF_UPD_RUN(X2) \
    "UR_CHUNK:\n" \
    "  add.u32 %r24, %r23, %r8; setp.lt.u32 %p4, %r24, %r2; mov.u32 %r25, -1;\n" \
    "  mul.wide.u32 %rd13, %r24, 4; add.s64 %rd13, %rd2, %rd13; @%p4 ld.global.u32 %r25, [%rd13];\n" \
    "  mul.wide.u32 %rd13, %r24, 8; add.s64 %rd13, %rd3, %rd13; @%p4 ld.global.v2.u32 {%r26, %r27}, [%rd13];\n" \
    "  setp.eq.u32 %p5, %r25, %r22; vote.sync.ballot.b32 %r28, %p5, %r10; shr.b32 %r28, %r28, %r9;\n" \
    "  and.b32 %r28, %r28, %r20; popc.b32 %r29, %r28;\n" \
    "UR_GATHER:\n" \
    "  mov.u32 %r30, 0;\n" \
    "UR_J:\n" \
    "  setp.ge.u32 %p0, %r30, %r29; @%p0 bra UR_JD;\n" \
    "  add.u32 %r31, %r30, 1; add.u32 %r32, %r30, 2; add.u32 %r33, %r30, 3;\n" \
    "  shfl.sync.idx.b32 %r34, %r26, %r30, %r11, %r10; shfl.sync.idx.b32 %r35, %r26, %r31, %r11, %r10;\n" \
    "  shfl.sync.idx.b32 %r36, %r26, %r32, %r11, %r10; shfl.sync.idx.b32 %r37, %r26, %r33, %r11, %r10;\n" \
    "  shfl.sync.idx.b32 %f4, %r27, %r30, %r11, %r10; shfl.sync.idx.b32 %f5, %r27, %r31, %r11, %r10;\n" \
    "  shfl.sync.idx.b32 %f6, %r27, %r32, %r11, %r10; shfl.sync.idx.b32 %f7, %r27, %r33, %r11, %r10;\n" \
    "  setp.lt.u32 %p6, %r31, %r29; setp.lt.u32 %p7, %r32, %r29; setp.lt.u32 %p8, %r33, %r29;\n" \
    "  and.pred %p20, %p1, %p1; and.pred %p21, %p6, %p1; and.pred %p22, %p7, %p1; and.pred %p23, %p8, %p1;\n" \
    "  mul.wide.u32 %rd14, %r34, %r18; add.s64 %rd14, %rd14, %rd6; mul.wide.u32 %rd15, %r35, %r18; add.s64 %rd15, %rd15, %rd6;\n" \
    "  mul.wide.u32 %rd16, %r36, %r18; add.s64 %rd16, %rd16, %rd6; mul.wide.u32 %rd17, %r37, %r18; add.s64 %rd17, %rd17, %rd6;\n" \
    "  add.s64 %rd18, %rd14, %rd10; @%p20 ld.global.nc.v4.f32 {%f16, %f17, %f18, %f19}, [%rd18];\n" \
    "  add.s64 %rd18, %rd15, %rd10; @%p21 ld.global.nc.v4.f32 {%f20, %f21, %f22, %f23}, [%rd18];\n" \
    "  add.s64 %rd18, %rd16, %rd10; @%p22 ld.global.nc.v4.f32 {%f24, %f25, %f26, %f27}, [%rd18];\n" \
    "  add.s64 %rd18, %rd17, %rd10; @%p23 ld.global.nc.v4.f32 {%f28, %f29, %f30, %f31}, [%rd18];\n" \
    X2("  and.pred %p24, %p2, %p2; and.pred %p25, %p6, %p2; and.pred %p26, %p7, %p2; and.pred %p27, %p8, %p2;\n") \
    X2("  add.s64 %rd18, %rd14, %rd11; @%p24 ld.global.nc.v4.f32 {%f32, %f33, %f34, %f35}, [%rd18];\n") \
    X2("  add.s64 %rd18, %rd15, %rd11; @%p25 ld.global.nc.v4.f32 {%f36, %f37, %f38, %f39}, [%rd18];\n") \
    X2("  add.s64 %rd18, %rd16, %rd11; @%p26 ld.global.nc.v4.f32 {%f40, %f41, %f42, %f43}, [%rd18];\n") \
    X2("  add.s64 %rd18, %rd17, %rd11; @%p27 ld.global.nc.v4.f32 {%f44, %f45, %f46, %f47}, [%rd18];\n") \
    RT_TBF_SCALE4("%p20", "%f16", "%f17", "%f18", "%f19", "%f4") \
    RT_TBF_SCALE4("%p21", "%f20", "%f21", "%f22", "%f23", "%f5") \
    RT_TBF_SCALE4("%p22", "%f24", "%f25", "%f26", "%f27", "%f6") \
    RT_TBF_SCALE4("%p23", "%f28", "%f29", "%f30", "%f31", "%f7") \
    RT_TBF_ADD4("%p20", "%f8", "%f9", "%f10", "%f11", "%f16", "%f17", "%f18", "%f19") \
    RT_TBF_ADD4("%p21", "%f8", "%f9", "%f10", "%f11", "%f20", "%f21", "%f22", "%f23") \
    RT_TBF_ADD4("%p22", "%f8", "%f9", "%f10", "%f11", "%f24", "%f25", "%f26", "%f27") \
    RT_TBF_ADD4("%p23", "%f8", "%f9", "%f10", "%f11", "%f28", "%f29", "%f30", "%f31") \
    X2(RT_TBF_SCALE4("%p24", "%f32", "%f33", "%f34", "%f35", "%f4")) \
    X2(RT_TBF_SCALE4("%p25", "%f36", "%f37", "%f38", "%f39", "%f5")) \
    X2(RT_TBF_SCALE4("%p26", "%f40", "%f41", "%f42", "%f43", "%f6")) \
    X2(RT_TBF_SCALE4("%p27", "%f44", "%f45", "%f46", "%f47", "%f7")) \
    X2(RT_TBF_ADD4("%p24", "%f12", "%f13", "%f14", "%f15", "%f32", "%f33", "%f34", "%f35")) \
    X2(RT_TBF_ADD4("%p25", "%f12", "%f13", "%f14", "%f15", "%f36", "%f37", "%f38", "%f39")) \
    X2(RT_TBF_ADD4("%p26", "%f12", "%f13", "%f14", "%f15", "%f40", "%f41", "%f42", "%f43")) \
    X2(RT_TBF_ADD4("%p27", "%f12", "%f13", "%f14", "%f15", "%f44", "%f45", "%f46", "%f47")) \
    "  add.u32 %r30, %r30, 4; bra UR_J;\n" \
    "UR_JD:\n" \
    "  setp.eq.u32 %p0, %r29, %r5; @!%p0 bra UR_ADA;\n" \
    "  add.u32 %r23, %r23, %r5; bra UR_CHUNK;\n"

/* Picks the squares of float4 half %r42 (X2: nonzero = second half) into %f64..%f67. */
#define RT_TBF_UPD_PICK(X2, X1) \
    X2("  setp.ne.u32 %p6, %r42, 0; selp.f32 %f64, %f28, %f24, %p6; selp.f32 %f65, %f29, %f25, %p6;\n") \
    X2("  selp.f32 %f66, %f30, %f26, %p6; selp.f32 %f67, %f31, %f27, %p6;\n") \
    X1("  mov.f32 %f64, %f24; mov.f32 %f65, %f25; mov.f32 %f66, %f26; mov.f32 %f67, %f27;\n")

/* Lane-order total: sum += P[4t + c] for c = 0..3 (P0..P3 live in group lane t). */
#define RT_TBF_UPD_LSUM(T) \
    "  shfl.sync.idx.b32 %f68, %f56, " T ", %r11, %r10; shfl.sync.idx.b32 %f69, %f57, " T ", %r11, %r10;\n" \
    "  shfl.sync.idx.b32 %f70, %f58, " T ", %r11, %r10; shfl.sync.idx.b32 %f71, %f59, " T ", %r11, %r10;\n" \
    "  add.rn.f32 %f60, %f60, %f68; add.rn.f32 %f60, %f60, %f69; add.rn.f32 %f60, %f60, %f70; add.rn.f32 %f60, %f60, %f71;\n"

/* g_eff = g + wd * w (only on the wd != 0 path). */
#define RT_TBF_GE(GE, G, W) \
    "  mul.rn.f32 %f73, %f2, " W "; add.rn.f32 " GE ", " G ", %f73;\n"

/* g_eff (%f16..%f23; = g when wd == 0), squares (%f24..%f31), the 16 CPU lane partials P[4t + c] in group
 * lanes t = 0..3 (%f56..%f59, 16-column chunks q added in order via shfl.down by 4q), then the lane-order
 * total plus the sequential tail (D % 16 columns) into %f60. */
#define RT_TBF_UPD_ADA(X2, X1) \
    "UR_ADA:\n" \
    "  @%p3 bra UR_GEW;\n" \
    "  mov.f32 %f16, %f8; mov.f32 %f17, %f9; mov.f32 %f18, %f10; mov.f32 %f19, %f11;\n" \
    X2("  mov.f32 %f20, %f12; mov.f32 %f21, %f13; mov.f32 %f22, %f14; mov.f32 %f23, %f15;\n") \
    "  bra UR_GED;\n" \
    "UR_GEW:\n" \
    RT_TBF_GE("%f16", "%f8", "%f48") RT_TBF_GE("%f17", "%f9", "%f49") RT_TBF_GE("%f18", "%f10", "%f50") \
    RT_TBF_GE("%f19", "%f11", "%f51") \
    X2(RT_TBF_GE("%f20", "%f12", "%f52") RT_TBF_GE("%f21", "%f13", "%f53") RT_TBF_GE("%f22", "%f14", "%f54")) \
    X2(RT_TBF_GE("%f23", "%f15", "%f55")) \
    "UR_GED:\n" \
    "  mul.rn.f32 %f24, %f16, %f16; mul.rn.f32 %f25, %f17, %f17; mul.rn.f32 %f26, %f18, %f18; mul.rn.f32 %f27, %f19, %f19;\n" \
    X2("  mul.rn.f32 %f28, %f20, %f20; mul.rn.f32 %f29, %f21, %f21; mul.rn.f32 %f30, %f22, %f22; mul.rn.f32 %f31, %f23, %f23;\n") \
    "  mov.f32 %f56, %f24; mov.f32 %f57, %f25; mov.f32 %f58, %f26; mov.f32 %f59, %f27; mov.u32 %r40, 1;\n" \
    "UR_Q:\n" \
    "  setp.ge.u32 %p0, %r40, %r19; @%p0 bra UR_QD;\n" \
    "  shl.b32 %r41, %r40, 2; shr.b32 %r42, %r41, %r1; and.b32 %r43, %r41, %r6;\n" \
    RT_TBF_UPD_PICK(X2, X1) \
    "  shfl.sync.down.b32 %f68, %f64, %r43, %r11, %r10; shfl.sync.down.b32 %f69, %f65, %r43, %r11, %r10;\n" \
    "  shfl.sync.down.b32 %f70, %f66, %r43, %r11, %r10; shfl.sync.down.b32 %f71, %f67, %r43, %r11, %r10;\n" \
    "  add.rn.f32 %f56, %f56, %f68; add.rn.f32 %f57, %f57, %f69; add.rn.f32 %f58, %f58, %f70; add.rn.f32 %f59, %f59, %f71;\n" \
    "  add.u32 %r40, %r40, 1; bra UR_Q;\n" \
    "UR_QD:\n" \
    "  mov.f32 %f60, 0f00000000; setp.eq.u32 %p0, %r19, 0; @%p0 bra UR_TAIL;\n" \
    RT_TBF_UPD_LSUM("0") RT_TBF_UPD_LSUM("1") RT_TBF_UPD_LSUM("2") RT_TBF_UPD_LSUM("3") \
    "UR_TAIL:\n" \
    "  shl.b32 %r46, %r19, 2;\n" \
    "UR_T:\n" \
    "  setp.ge.u32 %p0, %r46, %r16; @%p0 bra UR_TD;\n" \
    "  shr.b32 %r42, %r46, %r1; and.b32 %r43, %r46, %r6;\n" \
    RT_TBF_UPD_PICK(X2, X1) \
    "  shfl.sync.idx.b32 %f68, %f64, %r43, %r11, %r10; shfl.sync.idx.b32 %f69, %f65, %r43, %r11, %r10;\n" \
    "  shfl.sync.idx.b32 %f70, %f66, %r43, %r11, %r10; shfl.sync.idx.b32 %f71, %f67, %r43, %r11, %r10;\n" \
    "  add.rn.f32 %f60, %f60, %f68; add.rn.f32 %f60, %f60, %f69; add.rn.f32 %f60, %f60, %f70; add.rn.f32 %f60, %f60, %f71;\n" \
    "  add.u32 %r46, %r46, 1; bra UR_T;\n" \
    "UR_TD:\n"

/* Accumulator store, then the CPU's update decision: sum != 0 or wd != 0, else (cold path) any nonzero or
 * NaN gradient in the group; the rare non-finite / underflowed step uses lr * (g_eff / denom). */
#define RT_TBF_UPD_APPLY(X2, WT) \
    RT_TBW(WT, WADDR) \
    "  mul.wide.u32 %rd22, %r22, 4; add.s64 %rd22, %rd1, %rd22;\n" \
    "  setp.eq.f32 %p12, %f60, 0f00000000; mov.f32 %f74, %f72;\n" \
    "  @!%p12 mul.rn.f32 %f75, %f60, %f3; @!%p12 add.rn.f32 %f74, %f72, %f75;\n" \
    "  setp.eq.u32 %p13, %r8, 0; @%p13 st.global.f32 [%rd22], %f74;\n" \
    "  not.pred %p14, %p12; or.pred %p14, %p14, %p3; @%p14 bra UR_UPD;\n" \
    "  setp.neu.f32 %p9, %f8, 0f00000000; setp.neu.f32 %p10, %f9, 0f00000000; or.pred %p9, %p9, %p10;\n" \
    "  setp.neu.f32 %p10, %f10, 0f00000000; or.pred %p9, %p9, %p10; setp.neu.f32 %p10, %f11, 0f00000000; or.pred %p9, %p9, %p10;\n" \
    "  and.pred %p9, %p9, %p1;\n" \
    X2("  setp.neu.f32 %p11, %f12, 0f00000000; setp.neu.f32 %p10, %f13, 0f00000000; or.pred %p11, %p11, %p10;\n") \
    X2("  setp.neu.f32 %p10, %f14, 0f00000000; or.pred %p11, %p11, %p10; setp.neu.f32 %p10, %f15, 0f00000000;\n") \
    X2("  or.pred %p11, %p11, %p10; and.pred %p11, %p11, %p2; or.pred %p9, %p9, %p11;\n") \
    "  vote.sync.any.pred %p9, %p9, %r10; @!%p9 bra UR_NEXT;\n" \
    "UR_UPD:\n" \
    "  sqrt.rn.f32 %f76, %f74; add.rn.f32 %f76, %f76, %f1; div.rn.f32 %f77, %f0, %f76;\n" \
    "  abs.f32 %f78, %f77; setp.lt.f32 %p15, %f78, 0f7F800000;\n" \
    "  setp.eq.f32 %p16, %f77, 0f00000000; setp.ne.f32 %p17, %f0, 0f00000000; and.pred %p16, %p16, %p17;\n" \
    "  not.pred %p15, %p15; or.pred %p15, %p15, %p16; @%p15 bra UR_FB;\n" \
    RT_TBF_WSTEP("%f48", "%f16") RT_TBF_WSTEP("%f49", "%f17") RT_TBF_WSTEP("%f50", "%f18") RT_TBF_WSTEP("%f51", "%f19") \
    X2(RT_TBF_WSTEP("%f52", "%f20") RT_TBF_WSTEP("%f53", "%f21") RT_TBF_WSTEP("%f54", "%f22")) \
    X2(RT_TBF_WSTEP("%f55", "%f23")) \
    "  bra UR_WST;\n" \
    "UR_FB:\n" \
    RT_TBF_WFB("%f48", "%f16") RT_TBF_WFB("%f49", "%f17") RT_TBF_WFB("%f50", "%f18") RT_TBF_WFB("%f51", "%f19") \
    X2(RT_TBF_WFB("%f52", "%f20") RT_TBF_WFB("%f53", "%f21") RT_TBF_WFB("%f54", "%f22")) \
    X2(RT_TBF_WFB("%f55", "%f23")) \
    "UR_WST:\n" \
    RT_TBW(WT, WST)(X2) \
    "UR_NEXT:\n"

/* Update-kernel loop tail: make the prefetched run current and continue. */
#define RT_TBF_UPD_TAIL(X2, WT) \
    "  @!%p28 bra UR_END;\n" \
    RT_TBF_UPD_ROTATE(X2, WT) \
    "  bra UR_LOOP;\n" \
    "UR_END: ret;\n" \
    "}\n\n"

/* w -= g_eff * step. */
#define RT_TBF_WSTEP(W, GE) \
    "  mul.rn.f32 %f79, " GE ", %f77; sub.rn.f32 " W ", " W ", %f79;\n"

/* Fallback: w -= lr * (g_eff / denom). */
#define RT_TBF_WFB(W, GE) \
    "  div.rn.f32 %f79, " GE ", %f76; mul.rn.f32 %f79, %f0, %f79; sub.rn.f32 " W ", " W ", %f79;\n"

#define RT_TBF_UPD_W(NAME, X2, X1, WT) \
    RT_TBF_UPD_HEAD(NAME, X2, WT) RT_TBF_UPD_RUN(X2) RT_TBF_UPD_ADA(X2, X1) RT_TBF_UPD_APPLY(X2, WT) \
    RT_TBF_UPD_TAIL(X2, WT)
#define RT_TBF_UPD(NAME, X2, X1) RT_TBF_UPD_W(NAME, X2, X1, RT_TBW_F32)

/* Runs with at least RT_TBF_LONG_MIN sorted positions go to the long-run kernel (string form: MIN - 1). */
#define RT_TBF_LONG_MIN 128
#define RT_TBF_LONG_MIN1 "127"

/* 8. alien_tbe_bwd_long_v4 / _v8: one 256-thread CTA per deferred long run (grid-stride over the list).
 *    Batches of S positions: threads 0..S-1 fetch (key, val) and bar.red.popc counts the in-run prefix m, all
 *    threads stage the m scaled dout rows (dout * scale, mul.rn) in shared memory, then group 0 (lanes 0..G-1
 *    of warp 0) adds them in index order. Same arithmetic and order as alien_tbe_bwd_update_*, so the row
 *    update is identical; group 0 then applies the shared RowWiseAdagrad code. S * D <= 4096, S <= 64. */
#define RT_TBF_LONG_HEAD(NAME, X2, WT) \
    ".visible .entry " NAME "(\n" \
    "  .param .u64 p_w, .param .u64 p_acc, .param .u64 p_key, .param .u64 p_val, .param .u64 p_long, .param .u64 p_nlong,\n" \
    "  .param .u64 p_dout, .param .u32 p_L, .param .u32 p_D,\n" \
    "  .param .f32 p_lr, .param .f32 p_eps, .param .f32 p_wd, .param .f32 p_inv_d, .param .s32 p_lg, .param .u32 p_S\n" \
    ") {\n" \
    "  .reg .pred %p<32>; .reg .b32 %r<64>; .reg .b64 %rd<48>; .reg .f32 %f<96>;\n" RT_TBW(WT, REGS) \
    "  .shared .align 16 .b32 lr_buf[4096];\n" \
    "  .shared .align 16 .b64 lr_v[64];\n" \
    "  ld.param.u64 %rd0, [p_w]; ld.param.u64 %rd1, [p_acc]; ld.param.u64 %rd2, [p_key]; ld.param.u64 %rd3, [p_val];\n" \
    "  ld.param.u64 %rd4, [p_long]; ld.param.u64 %rd5, [p_nlong]; ld.param.u64 %rd6, [p_dout];\n" \
    "  ld.param.u32 %r2, [p_L]; ld.param.u32 %r3, [p_D]; ld.param.u32 %r59, [p_S];\n" \
    "  ld.param.f32 %f0, [p_lr]; ld.param.f32 %f1, [p_eps]; ld.param.f32 %f2, [p_wd]; ld.param.f32 %f3, [p_inv_d];\n" \
    "  ld.param.s32 %r1, [p_lg];\n" \
    RT_TBF_UPD_SETUP RT_TBW(WT, SETUP) \
    "  mov.u32 %r12, %tid.x; mov.u32 %r13, %ntid.x; setp.lt.u32 %p29, %r12, %r5; mov.u32 %r50, lr_buf; mov.u32 %r51, lr_v;\n" \
    "  ld.global.u32 %r15, [%rd5]; mov.u32 %r14, %ctaid.x;\n" \
    "LR_LOOP:\n" \
    "  setp.ge.u32 %p0, %r14, %r15; @%p0 bra LR_END;\n" \
    "  mul.wide.u32 %rd12, %r14, 8; add.s64 %rd12, %rd4, %rd12; ld.global.v2.u32 {%r21, %r22}, [%rd12];\n" \
    RT_TBW(WT, WADDR) \
    "  mul.wide.u32 %rd22, %r22, 4; add.s64 %rd22, %rd1, %rd22;\n" \
    RT_TBW(WT, LWLD)(X2) \
    "  @%p29 ld.global.f32 %f72, [%rd22];\n" \
    "  mov.f32 %f8, 0f00000000; mov.f32 %f9, 0f00000000; mov.f32 %f10, 0f00000000; mov.f32 %f11, 0f00000000;\n" \
    "  mov.f32 %f12, 0f00000000; mov.f32 %f13, 0f00000000; mov.f32 %f14, 0f00000000; mov.f32 %f15, 0f00000000;\n" \
    "  mov.u32 %r23, %r21;\n"

/* One batch: fetch (key, val) of positions i .. i + S - 1, count the in-run prefix m, stage m scaled dout rows,
 * add them in order in group 0. A full batch (m == S) continues with the next one. */
#define RT_TBF_LONG_BATCH(X2) \
    "LR_BATCH:\n" \
    "  add.u32 %r24, %r23, %r12; setp.lt.u32 %p4, %r12, %r59; setp.lt.u32 %p5, %r24, %r2; and.pred %p4, %p4, %p5;\n" \
    "  mov.u32 %r25, -1; mul.wide.u32 %rd13, %r24, 4; add.s64 %rd13, %rd2, %rd13; @%p4 ld.global.u32 %r25, [%rd13];\n" \
    "  setp.eq.u32 %p5, %r25, %r22; mul.wide.u32 %rd13, %r24, 8; add.s64 %rd13, %rd3, %rd13;\n" \
    "  @%p5 ld.global.v2.u32 {%r26, %r27}, [%rd13]; shl.b32 %r28, %r12, 3; add.u32 %r28, %r51, %r28;\n" \
    "  @%p5 st.shared.v2.u32 [%r28], {%r26, %r27};\n" \
    "  bar.red.popc.u32 %r29, 0, %p5;\n" \
    "  mul.lo.u32 %r30, %r29, %r16; mov.u32 %r31, %r12;\n" \
    "LR_LD:\n" \
    "  setp.ge.u32 %p0, %r31, %r30; @%p0 bra LR_LDD;\n" \
    "  add.u32 %r52, %r31, %r13; add.u32 %r53, %r52, %r13; add.u32 %r54, %r53, %r13;\n" \
    "  setp.lt.u32 %p6, %r52, %r30; setp.lt.u32 %p7, %r53, %r30; setp.lt.u32 %p8, %r54, %r30;\n" \
    RT_TBF_LONG_LD("%r31", "%f16", "%f17", "%f18", "%f19", "%f4", "%rd14", "") \
    RT_TBF_LONG_LD("%r52", "%f20", "%f21", "%f22", "%f23", "%f5", "%rd15", "@%p6 ") \
    RT_TBF_LONG_LD("%r53", "%f24", "%f25", "%f26", "%f27", "%f6", "%rd16", "@%p7 ") \
    RT_TBF_LONG_LD("%r54", "%f28", "%f29", "%f30", "%f31", "%f7", "%rd17", "@%p8 ") \
    RT_TBF_LONG_ST("%r31", "%f16", "%f17", "%f18", "%f19", "%f4", "") \
    RT_TBF_LONG_ST("%r52", "%f20", "%f21", "%f22", "%f23", "%f5", "@%p6 ") \
    RT_TBF_LONG_ST("%r53", "%f24", "%f25", "%f26", "%f27", "%f6", "@%p7 ") \
    RT_TBF_LONG_ST("%r54", "%f28", "%f29", "%f30", "%f31", "%f7", "@%p8 ") \
    "  add.u32 %r31, %r54, %r13; bra LR_LD;\n" \
    "LR_LDD:\n" \
    "  bar.sync 0; @!%p29 bra LR_ADDD; mov.u32 %r38, 0;\n" \
    "  shl.b32 %r41, %r16, 4; shl.b32 %r42, %r5, 4;\n" \
    "LR_ADD:\n" \
    "  setp.ge.u32 %p0, %r38, %r29; @%p0 bra LR_ADDD;\n" \
    "  add.u32 %r43, %r38, 1; add.u32 %r44, %r38, 2; add.u32 %r45, %r38, 3;\n" \
    "  setp.lt.u32 %p6, %r43, %r29; setp.lt.u32 %p7, %r44, %r29; setp.lt.u32 %p8, %r45, %r29;\n" \
    "  and.pred %p20, %p1, %p1; and.pred %p21, %p6, %p1; and.pred %p22, %p7, %p1; and.pred %p23, %p8, %p1;\n" \
    "  mad.lo.u32 %r39, %r38, %r16, %r8; shl.b32 %r39, %r39, 4; add.u32 %r39, %r50, %r39;\n" \
    "  add.u32 %r46, %r39, %r41; add.u32 %r47, %r46, %r41; add.u32 %r48, %r47, %r41;\n" \
    "  @%p20 ld.shared.v4.f32 {%f16, %f17, %f18, %f19}, [%r39]; @%p21 ld.shared.v4.f32 {%f20, %f21, %f22, %f23}, [%r46];\n" \
    "  @%p22 ld.shared.v4.f32 {%f24, %f25, %f26, %f27}, [%r47]; @%p23 ld.shared.v4.f32 {%f28, %f29, %f30, %f31}, [%r48];\n" \
    X2("  and.pred %p24, %p2, %p2; and.pred %p25, %p6, %p2; and.pred %p26, %p7, %p2; and.pred %p27, %p8, %p2;\n") \
    X2("  add.u32 %r39, %r39, %r42; add.u32 %r46, %r46, %r42; add.u32 %r47, %r47, %r42; add.u32 %r48, %r48, %r42;\n") \
    X2("  @%p24 ld.shared.v4.f32 {%f32, %f33, %f34, %f35}, [%r39]; @%p25 ld.shared.v4.f32 {%f36, %f37, %f38, %f39}, [%r46];\n") \
    X2("  @%p26 ld.shared.v4.f32 {%f40, %f41, %f42, %f43}, [%r47]; @%p27 ld.shared.v4.f32 {%f44, %f45, %f46, %f47}, [%r48];\n") \
    RT_TBF_ADD4("%p20", "%f8", "%f9", "%f10", "%f11", "%f16", "%f17", "%f18", "%f19") \
    RT_TBF_ADD4("%p21", "%f8", "%f9", "%f10", "%f11", "%f20", "%f21", "%f22", "%f23") \
    RT_TBF_ADD4("%p22", "%f8", "%f9", "%f10", "%f11", "%f24", "%f25", "%f26", "%f27") \
    RT_TBF_ADD4("%p23", "%f8", "%f9", "%f10", "%f11", "%f28", "%f29", "%f30", "%f31") \
    X2(RT_TBF_ADD4("%p24", "%f12", "%f13", "%f14", "%f15", "%f32", "%f33", "%f34", "%f35")) \
    X2(RT_TBF_ADD4("%p25", "%f12", "%f13", "%f14", "%f15", "%f36", "%f37", "%f38", "%f39")) \
    X2(RT_TBF_ADD4("%p26", "%f12", "%f13", "%f14", "%f15", "%f40", "%f41", "%f42", "%f43")) \
    X2(RT_TBF_ADD4("%p27", "%f12", "%f13", "%f14", "%f15", "%f44", "%f45", "%f46", "%f47")) \
    "  add.u32 %r38, %r38, 4; bra LR_ADD;\n" \
    "LR_ADDD:\n" \
    "  bar.sync 0; setp.eq.u32 %p0, %r29, %r59; @!%p0 bra LR_DONE;\n" \
    "  add.u32 %r23, %r23, %r59; bra LR_BATCH;\n" \
    "LR_DONE:\n" \
    "  @!%p29 bra UR_NEXT;\n" \
    "  bra UR_ADA;\n"

/* Long-run kernel loop tail: next list entry for this CTA. */
/* Staging load of item I = row * nvec + vector (row's {drow, scale} from lr_v) into X0..X3 with its scale in S. */
#define RT_TBF_LONG_LD(I, X0, X1, X2, X3, S, A, P) \
    "  div.u32 %r32, " I ", %r16; rem.u32 %r33, " I ", %r16; shl.b32 %r34, %r32, 3; add.u32 %r34, %r51, %r34;\n" \
    "  " P "ld.shared.v2.u32 {%r35, %r36}, [%r34]; mov.b32 " S ", %r36;\n" \
    "  mul.wide.u32 " A ", %r35, %r18; add.s64 " A ", " A ", %rd6; mul.wide.u32 %rd18, %r33, 16; add.s64 " A ", " A ", %rd18;\n" \
    "  " P "ld.global.nc.v4.f32 {" X0 ", " X1 ", " X2 ", " X3 "}, [" A "];\n"

/* Scales staged item I by S (mul.rn, as in the update kernel) and stores it to lr_buf[I]; P is a predicate
 * prefix ("" = always). */
#define RT_TBF_LONG_ST(I, X0, X1, X2, X3, S, P) \
    "  shl.b32 %r37, " I ", 4; add.u32 %r37, %r50, %r37;\n" \
    "  " P "mul.rn.f32 " X0 ", " X0 ", " S "; " P "mul.rn.f32 " X1 ", " X1 ", " S ";\n" \
    "  " P "mul.rn.f32 " X2 ", " X2 ", " S "; " P "mul.rn.f32 " X3 ", " X3 ", " S ";\n" \
    "  " P "st.shared.v4.f32 [%r37], {" X0 ", " X1 ", " X2 ", " X3 "};\n"

#define RT_TBF_LONG_TAIL \
    "  mov.u32 %r13, %nctaid.x; add.u32 %r14, %r14, %r13; mov.u32 %r13, %ntid.x; bra LR_LOOP;\n" \
    "LR_END: ret;\n" \
    "}\n\n"

#define RT_TBF_LONG_W(NAME, X2, X1, WT) \
    RT_TBF_LONG_HEAD(NAME, X2, WT) RT_TBF_LONG_BATCH(X2) RT_TBF_UPD_ADA(X2, X1) RT_TBF_UPD_APPLY(X2, WT) RT_TBF_LONG_TAIL
#define RT_TBF_LONG(NAME, X2, X1) RT_TBF_LONG_W(NAME, X2, X1, RT_TBW_F32)

/* The 12 CR5 f32 entries. */
#define RT_CUDA_TBE_F32_PTX_SRC \
    RT_TBF_FWD("alien_tbe_fwd_v4", RT_TBF_DROP) RT_TBF_FWD("alien_tbe_fwd_v8", RT_TBF_KEEP) \
    RT_TBF_OWNER RT_TBF_KEYS RT_TBF_HIST RT_TBF_SCAN RT_TBF_SCATTER RT_TBF_HEADS \
    RT_TBF_UPD("alien_tbe_bwd_update_v4", RT_TBF_DROP, RT_TBF_KEEP) \
    RT_TBF_UPD("alien_tbe_bwd_update_v8", RT_TBF_KEEP, RT_TBF_DROP) \
    RT_TBF_LONG("alien_tbe_bwd_long_v4", RT_TBF_DROP, RT_TBF_KEEP) RT_TBF_LONG("alien_tbe_bwd_long_v8", RT_TBF_KEEP, RT_TBF_DROP)

/* CR8-W3: the 10 bf16 / f16 table entries (forward and the update / long-run stages; the owner, keys, sort and
 * heads stages are dtype independent and shared with f32). */
#define RT_CUDA_TBE_HALF_PTX_SRC \
    RT_TBH_FWD("alien_tbe_fwd_bf16", RT_TBH_BF) RT_TBH_FWD("alien_tbe_fwd_f16", RT_TBH_HF) \
    RT_TBF_UPD_W("alien_tbe_bwd_update_v4_bf16", RT_TBF_DROP, RT_TBF_KEEP, RT_TBW_BF16) \
    RT_TBF_UPD_W("alien_tbe_bwd_update_v8_bf16", RT_TBF_KEEP, RT_TBF_DROP, RT_TBW_BF16) \
    RT_TBF_UPD_W("alien_tbe_bwd_update_v4_f16", RT_TBF_DROP, RT_TBF_KEEP, RT_TBW_F16) \
    RT_TBF_UPD_W("alien_tbe_bwd_update_v8_f16", RT_TBF_KEEP, RT_TBF_DROP, RT_TBW_F16) \
    RT_TBF_LONG_W("alien_tbe_bwd_long_v4_bf16", RT_TBF_DROP, RT_TBF_KEEP, RT_TBW_BF16) \
    RT_TBF_LONG_W("alien_tbe_bwd_long_v8_bf16", RT_TBF_KEEP, RT_TBF_DROP, RT_TBW_BF16) \
    RT_TBF_LONG_W("alien_tbe_bwd_long_v4_f16", RT_TBF_DROP, RT_TBF_KEEP, RT_TBW_F16) \
    RT_TBF_LONG_W("alien_tbe_bwd_long_v8_f16", RT_TBF_KEEP, RT_TBF_DROP, RT_TBW_F16)

/* CR8-W3: in-place SiLU over n elements of an f32 / bf16 / f16 buffer (p_dt 0 / 1 / 2), the activation half of the
 * cuBLASLt "silu_bias" GEMM epilogue (rt_cublaslt.h). f32 math with the HSTU kernels' SiLU (2^x and reciprocal
 * approximations, 0 below -87, NaN propagates), rounded to nearest even for 16-bit outputs. Grid-stride over 16-byte
 * chunks (4 f32 or 8 16-bit elements, 128-bit loads and stores; the buffer is a 256-byte aligned slot), then the
 * element tail. 256 threads. */
#define RT_CR8_SILU1(X) \
    "  mul.rn.f32 %f1, " X ", 0fBFB8AA3B; ex2.approx.ftz.f32 %f1, %f1; add.rn.f32 %f1, %f1, 0f3F800000;\n" \
    "  rcp.approx.ftz.f32 %f2, %f1; setp.lt.f32 %p4, " X ", 0fC2AE0000; mul.rn.f32 " X ", " X ", %f2;\n" \
    "  @%p4 mov.f32 " X ", 0f00000000;\n"
/* One 32-bit word R of a chunk (label tag T): f32 (%p1) or two 16-bit halves (%p2 bf16, %p3 f16), SiLU in place. */
#define RT_CR8_SILUW(R, T) \
    "  @%p1 mov.b32 %f3, " R ";\n" \
    "  @%p2 shl.b32 %r6, " R ", 16; @%p2 mov.b32 %f3, %r6; @%p2 and.b32 %r6, " R ", 0xffff0000; @%p2 mov.b32 %f4, %r6;\n" \
    "  @%p3 mov.b32 {%h0, %h1}, " R "; @%p3 cvt.f32.f16 %f3, %h0; @%p3 cvt.f32.f16 %f4, %h1;\n" \
    RT_CR8_SILU1("%f3") "  @%p1 mov.b32 " R ", %f3;\n" \
    "  @!%p1 bra SV_D" T ";\n  bra SV_X" T ";\n" \
    "SV_D" T ":\n" RT_CR8_SILU1("%f4") \
    "  @%p2 cvt.rn.bf16x2.f32 " R ", %f4, %f3; @%p3 cvt.rn.f16x2.f32 " R ", %f4, %f3;\n" \
    "SV_X" T ":\n"
#define RT_CUDA_CR8_EW_PTX_SRC \
    ".visible .entry alien_cr8_silu_ip(\n" \
    "  .param .u64 p_x, .param .u64 p_n, .param .s32 p_dt\n" \
    ") {\n" \
    "  .reg .pred %p<8>; .reg .b32 %r<8>; .reg .b64 %rd<12>; .reg .f32 %f<8>; .reg .b16 %h<2>; .reg .b32 %w<4>;\n" \
    "  ld.param.u64 %rd0, [p_x]; ld.param.u64 %rd1, [p_n]; ld.param.s32 %r0, [p_dt];\n" \
    "  mov.u32 %r1, %ctaid.x; mov.u32 %r2, %ntid.x; mov.u32 %r3, %tid.x; mul.wide.u32 %rd2, %r1, %r2; cvt.u64.u32 %rd3, %r3;\n" \
    "  add.s64 %rd2, %rd2, %rd3; mov.u32 %r4, %nctaid.x; mul.wide.u32 %rd4, %r4, %r2; mov.u64 %rd7, %rd2;\n" \
    "  setp.eq.s32 %p1, %r0, 0; setp.eq.s32 %p2, %r0, 1; setp.eq.s32 %p3, %r0, 2;\n" \
    "  @%p1 shr.u64 %rd6, %rd1, 2; @!%p1 shr.u64 %rd6, %rd1, 3;\n" \
    "SV_L:\n" \
    "  setp.ge.u64 %p0, %rd2, %rd6; @%p0 bra SL_T;\n" \
    "  shl.b64 %rd5, %rd2, 4; add.s64 %rd5, %rd5, %rd0; ld.global.v4.b32 {%w0, %w1, %w2, %w3}, [%rd5];\n" \
    RT_CR8_SILUW("%w0", "0") RT_CR8_SILUW("%w1", "1") RT_CR8_SILUW("%w2", "2") RT_CR8_SILUW("%w3", "3") \
    "  st.global.v4.b32 [%rd5], {%w0, %w1, %w2, %w3};\n" \
    "  add.s64 %rd2, %rd2, %rd4; bra SV_L;\n" \
    "SL_T:\n" \
    "  @%p1 shl.b64 %rd8, %rd6, 2; @!%p1 shl.b64 %rd8, %rd6, 3; add.s64 %rd2, %rd8, %rd7;\n" \
    "SL_L:\n" \
    "  setp.ge.u64 %p0, %rd2, %rd1; @%p0 bra SL_E;\n" \
    "  @%p1 shl.b64 %rd5, %rd2, 2; @!%p1 shl.b64 %rd5, %rd2, 1; add.s64 %rd5, %rd5, %rd0;\n" \
    "  @%p1 ld.global.f32 %f0, [%rd5]; @!%p1 ld.global.b16 %h0, [%rd5];\n" \
    "  @%p2 cvt.u32.u16 %r5, %h0; @%p2 shl.b32 %r5, %r5, 16; @%p2 mov.b32 %f0, %r5; @%p3 cvt.f32.f16 %f0, %h0;\n" \
    RT_CR8_SILU1("%f0") \
    "  @%p1 st.global.f32 [%rd5], %f0; @%p2 cvt.rn.bf16.f32 %h1, %f0; @%p3 cvt.rn.f16.f32 %h1, %f0;\n" \
    "  @!%p1 st.global.b16 [%rd5], %h1;\n" \
    "  add.s64 %rd2, %rd2, %rd4; bra SL_L;\n" \
    "SL_E: ret;\n" \
    "}\n\n"

/* The body appended to RT_CUDA_PLAN_RECSYS_PTX. Inside the runtime (rt_common.h included first) it carries both
 * sets; a standalone include (the CR5 libc-only extractor) keeps exactly the 12 CR5 entries, and the CR8 test
 * certifies RT_CUDA_TBE_HALF_PTX_SRC on its own. */
#if defined(ALIEN_ML_RT_COMMON_H)
#define RT_CUDA_TBE_FAST_PTX_SRC RT_CUDA_TBE_F32_PTX_SRC RT_CUDA_TBE_HALF_PTX_SRC RT_CUDA_CR8_EW_PTX_SRC
#else
#define RT_CUDA_TBE_FAST_PTX_SRC RT_CUDA_TBE_F32_PTX_SRC
#endif

#endif /* RT_CUDA_TBE_FAST_PTX_DONE */

/* -------------------------------------------------------------------------
 * Part 2: per-session function binding (needs rt_common.h; compiled with the PTX-only build too).
 * ------------------------------------------------------------------------- */
#if defined(ALIEN_ML_RT_COMMON_H) && !defined(RT_CUDA_TBE_FAST_BIND_DONE)
#define RT_CUDA_TBE_FAST_BIND_DONE 1

typedef struct RtTbeFastFns {
    CUfunction fwd4, fwd8, owner, keys, hist, scan, scatter, heads, upd4, upd8, long4, long8;
    /* CR8-W3 16-bit tables, [0] bf16 / [1] f16; half is set when all ten resolved. */
    CUfunction fwdh[2], upd4h[2], upd8h[2], long4h[2], long8h[2];
    bool half;
    CUfunction silu; /* CR8-W3 in-place SiLU of the cuBLASLt silu_bias epilogue (optional) */
} RtTbeFastFns;

/* Per-session function cache. rt_tbe_fast_bind refreshes a session's entry on every load of the
 * plan_recsys module, rt_tbe_fast_unbind drops it on rt_cuda_shutdown, and an entry matches only while
 * (st, context, module) is that live triple. An evicted or stale entry is rebound on demand by
 * rt_tbe_fast_select, so the 16-slot capacity bounds memory, never availability. */
typedef struct RtTbeFastEnt {
    const RtState *st;
    CUcontext ctx;
    CUmodule mod;
    RtTbeFastFns fn;
} RtTbeFastEnt;

#define RT_TBE_FAST_ENTS 16
static RtTbeFastEnt g_rt_tbe_fast[RT_TBE_FAST_ENTS];
static unsigned g_rt_tbe_fast_next;
static pthread_mutex_t g_rt_tbe_fast_mu = PTHREAD_MUTEX_INITIALIZER;

/* ALIEN_ML_TBE_FAST: 0 = scalar kernels only, 1 (default) = fast kernels when eligible,
 * 2 = like 1 but an eligible call fails instead of silently using the scalar kernels. */
__attribute__((unused)) static int rt_tbe_fast_mode(void) {
    const char *e = getenv("ALIEN_ML_TBE_FAST");
    if (!e || !e[0]) return 1;
    if (e[0] == '0' && !e[1]) return 0;
    if (e[0] == '2' && !e[1]) return 2;
    return 1;
}

/* Resolves the fast entries of a freshly loaded plan_recsys module for st (called by
 * rt_cuda_ensure_plan_recsys_mod, and by rt_tbe_fast_select on a miss). A module without them leaves st with
 * no entry. Returns whether all 12 resolved; out (optional) receives them even if a later bind evicts the entry. */
__attribute__((unused)) static bool rt_tbe_fast_bind(RtState *st, CUmodule mod, RtTbeFastFns *out) {
    RtTbeFastFns fn;
    memset(&fn, 0, sizeof(fn));
    struct { CUfunction *f; const char *name; } tab[] = {
        { &fn.fwd4, "alien_tbe_fwd_v4" }, { &fn.fwd8, "alien_tbe_fwd_v8" }, { &fn.owner, "alien_tbe_bwd_owner" },
        { &fn.keys, "alien_tbe_bwd_keys" },
        { &fn.hist, "alien_tbe_rs_hist" }, { &fn.scan, "alien_tbe_rs_scan" },
        { &fn.scatter, "alien_tbe_rs_scatter" }, { &fn.heads, "alien_tbe_bwd_heads" },
        { &fn.upd4, "alien_tbe_bwd_update_v4" }, { &fn.upd8, "alien_tbe_bwd_update_v8" },
        { &fn.long4, "alien_tbe_bwd_long_v4" }, { &fn.long8, "alien_tbe_bwd_long_v8" },
    };
    struct { CUfunction *f; const char *name; } half[] = {
        { &fn.fwdh[0], "alien_tbe_fwd_bf16" }, { &fn.fwdh[1], "alien_tbe_fwd_f16" },
        { &fn.upd4h[0], "alien_tbe_bwd_update_v4_bf16" }, { &fn.upd8h[0], "alien_tbe_bwd_update_v8_bf16" },
        { &fn.upd4h[1], "alien_tbe_bwd_update_v4_f16" }, { &fn.upd8h[1], "alien_tbe_bwd_update_v8_f16" },
        { &fn.long4h[0], "alien_tbe_bwd_long_v4_bf16" }, { &fn.long8h[0], "alien_tbe_bwd_long_v8_bf16" },
        { &fn.long4h[1], "alien_tbe_bwd_long_v4_f16" }, { &fn.long8h[1], "alien_tbe_bwd_long_v8_f16" },
    };
    bool ok = mod != NULL && st->cu.cuModuleGetFunction != NULL;
    for (size_t i = 0; ok && i < sizeof(tab) / sizeof(tab[0]); ++i)
        ok = st->cu.cuModuleGetFunction(tab[i].f, mod, tab[i].name) == CUDA_SUCCESS && *tab[i].f;
    /* The 16-bit entries are optional: a module without them keeps the f32 kernels (half stays false). */
    fn.half = ok;
    for (size_t i = 0; fn.half && i < sizeof(half) / sizeof(half[0]); ++i)
        fn.half = st->cu.cuModuleGetFunction(half[i].f, mod, half[i].name) == CUDA_SUCCESS && *half[i].f;
    if (ok && st->cu.cuModuleGetFunction(&fn.silu, mod, "alien_cr8_silu_ip") != CUDA_SUCCESS) fn.silu = NULL;
    pthread_mutex_lock(&g_rt_tbe_fast_mu);
    int hit = -1;
    for (int i = 0; i < RT_TBE_FAST_ENTS && hit < 0; ++i)
        if (g_rt_tbe_fast[i].st == st) hit = i;
    for (int i = 0; i < RT_TBE_FAST_ENTS && hit < 0 && ok; ++i)
        if (!g_rt_tbe_fast[i].st) hit = i;
    if (hit < 0 && ok) hit = (int)(g_rt_tbe_fast_next++ % RT_TBE_FAST_ENTS);
    if (hit >= 0) {
        g_rt_tbe_fast[hit].st = ok ? st : NULL;
        g_rt_tbe_fast[hit].ctx = ok ? st->cu.ctx : NULL;
        g_rt_tbe_fast[hit].mod = ok ? mod : NULL;
        g_rt_tbe_fast[hit].fn = fn;
    }
    pthread_mutex_unlock(&g_rt_tbe_fast_mu);
    if (ok && out) *out = fn;
    return ok;
}

/* Drops every entry of st (rt_cuda_shutdown, before its modules and context go away). */
__attribute__((unused)) static void rt_tbe_fast_unbind(const RtState *st) {
    pthread_mutex_lock(&g_rt_tbe_fast_mu);
    for (int i = 0; i < RT_TBE_FAST_ENTS; ++i)
        if (g_rt_tbe_fast[i].st == st) memset(&g_rt_tbe_fast[i], 0, sizeof(g_rt_tbe_fast[i]));
    pthread_mutex_unlock(&g_rt_tbe_fast_mu);
}

/* Copies st's fast functions when they belong to its current context and plan_recsys module. */
__attribute__((unused)) static bool rt_tbe_fast_lookup(const RtState *st, RtTbeFastFns *out) {
    bool ok = false;
    pthread_mutex_lock(&g_rt_tbe_fast_mu);
    for (int i = 0; i < RT_TBE_FAST_ENTS && !ok; ++i) {
        if (g_rt_tbe_fast[i].st == st && g_rt_tbe_fast[i].mod && g_rt_tbe_fast[i].mod == st->cu.plan_recsys_mod &&
            g_rt_tbe_fast[i].ctx == st->cu.ctx) {
            *out = g_rt_tbe_fast[i].fn;
            ok = true;
        }
    }
    pthread_mutex_unlock(&g_rt_tbe_fast_mu);
    return ok;
}

#endif /* RT_CUDA_TBE_FAST_BIND_DONE */

/* -------------------------------------------------------------------------
 * Part 3: host dispatch (RT_TBE_FAST_HOST; needs the rt_cuda_plan_ops.h launch helpers).
 * ------------------------------------------------------------------------- */
#if defined(RT_TBE_FAST_HOST) && defined(RT_CUDA_TBE_FAST_BIND_DONE) && !defined(RT_CUDA_TBE_FAST_HOST_DONE)
#define RT_CUDA_TBE_FAST_HOST_DONE 1

/* log2 of the lanes per bag / row run: nextpow2(D / 4), capped at 32. */
static inline int rt_tbe_fast_lg(int64_t D) {
    int64_t nvec = D / 4;
    int lg = 0;
    while (lg < 5 && ((int64_t)1 << lg) < nvec) ++lg;
    return lg;
}

static inline bool rt_tbe_fast_al16(CUdeviceptr p) { return (p & (CUdeviceptr)15) == 0; }

/* Shape and layout gate shared by both directions: real driver, f32 / bf16 / f16 table with D % 4 == 0 and
 * 4 <= D <= 256, rows addressable as non-negative i32, 16-byte aligned table base. */
static bool rt_tbe_fast_shape_ok(const RtState *st, const RtSlot *w, int64_t D, int64_t R) {
    return !st->cu.is_mock && (w->dtype == DT_F32 || w->dtype == DT_BF16 || w->dtype == DT_F16) && D >= 4 &&
           D <= 256 && (D & 3) == 0 && R >= 1 && R < (int64_t)INT32_MAX && rt_tbe_fast_al16(w->dev_ptr);
}

/* 16-bit table index (0 bf16, 1 f16) or -1 for f32. */
static inline int rt_tbe_fast_hidx(const RtSlot *w) {
    return w->dtype == DT_BF16 ? 0 : w->dtype == DT_F16 ? 1 : -1;
}

/* Resolves the fast functions for an eligible call. Returns 1 (use them), 0 (scalar path) or -1
 * (strict mode: eligible but unavailable, error set). */
static int rt_tbe_fast_select(RtState *st, bool eligible, bool half, RtTbeFastFns *fn,
                              char *errcode, char *errbuf, size_t errsz) {
    int mode = rt_tbe_fast_mode();
    if (mode == 0 || !eligible) return 0;
    if (rt_tbe_fast_lookup(st, fn) && (!half || fn->half)) return 1;
    /* Miss with a resident module (evicted or stale entry): resolve again, like g_rt_topk_fn / g_rt_bcopy. */
    if (st->cu.plan_recsys_mod && rt_tbe_fast_bind(st, st->cu.plan_recsys_mod, fn) && (!half || fn->half)) return 1;
    if (mode == 2) {
        rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_CUDA", "ALIEN_ML_TBE_FAST=2: fast TBE kernels unavailable");
        return -1;
    }
    return 0;
}

/* Fast TBE_FWD into pout. Returns 1 when launched, 0 when the scalar kernel must run, -1 on error. */
static int rt_tbe_fast_fwd(RtState *st, const RtSlot *w, const RtSlot *ro, const RtSlot *idx, const RtSlot *bo,
                           const RtSlot *psw, int64_t B, int64_t T, int64_t D, int mode, CUdeviceptr pout,
                           char *errcode, char *errbuf, size_t errsz) {
    int64_t R = D > 0 ? w->numel / D : 0, tb = 0;
    bool tb_ok = B > 0 && T > 0 && !__builtin_mul_overflow(B, T, &tb);
    int lg = rt_tbe_fast_lg(D);
    uint64_t gpb = 256u >> lg, ngx = tb_ok ? (((uint64_t)tb + gpb - 1) / gpb) : 0u;
    int hi = rt_tbe_fast_hidx(w);
    /* 16-bit rows: one 128-bit load covers 8 columns, so the lane group is nextpow2(D / 8) wide. */
    if (hi >= 0) {
        lg = rt_tbe_fast_lg(D / 2);
        gpb = 256u >> lg;
        ngx = tb_ok ? (((uint64_t)tb + gpb - 1) / gpb) : 0u;
    }
    bool eligible = tb_ok && rt_tbe_fast_shape_ok(st, w, D, R) && rt_tbe_fast_al16(pout) &&
                    ngx >= 1u && ngx <= (uint64_t)INT32_MAX && (hi < 0 || (D & 7) == 0);
    RtTbeFastFns fn;
    int sel = rt_tbe_fast_select(st, eligible, hi >= 0, &fn, errcode, errbuf, errsz);
    if (sel <= 0) return sel;
    int64_t L = idx->numel;
    int32_t mi = mode, i64 = idx->dtype == DT_I64, ro64 = ro->dtype == DT_I64, bo64 = bo->dtype == DT_I64, lgi = lg;
    CUdeviceptr pw = w->dev_ptr, pro = ro->dev_ptr, pidx = idx->dev_ptr, pbo = bo->dev_ptr,
                ppsw = psw ? psw->dev_ptr : (CUdeviceptr)0;
    void *params[16] = { &pw, &pro, &pidx, &pbo, &ppsw, &pout, &B, &T, &D, &L, &R, &mi, &i64, &ro64, &bo64, &lgi };
    CUfunction f = hi >= 0 ? fn.fwdh[hi] : D <= 128 ? fn.fwd4 : fn.fwd8;
    if (!rt_pr_launch(st, f, (unsigned int)ngx, 1u, 1u, 256u, 1u, 0u, params, "TBE_FWD fast", errcode, errbuf, errsz))
        return -1;
    return 1;
}

/* Device scratch layout of the fast backward (256-byte aligned regions). */
typedef struct RtTbeFastLayout {
    size_t key_a, key_b, val_a, val_b, heads, hist, lng, cnt, total;
    uint32_t ipt, ntiles, passes;
} RtTbeFastLayout;

static inline size_t rt_tbe_fast_up256(size_t x) { return (x + 255u) & ~(size_t)255u; }

/* Plans the radix passes and the scratch regions for L keys below R. */
static void rt_tbe_fast_layout(int64_t L, int64_t R, RtTbeFastLayout *lo) {
    uint32_t bits = 0;
    while (bits < 31 && ((int64_t)1 << bits) <= R) ++bits;
    lo->passes = (bits + 7u) / 8u;
    lo->ipt = 8u; /* tile = 2048 keys: the scatter kernel stages a whole tile in shared memory */
    size_t n = (size_t)(L > 0 ? L : 1), tile = 256u * lo->ipt;
    lo->ntiles = (uint32_t)((n + tile - 1) / tile);
    lo->key_a = 0;
    lo->key_b = lo->key_a + rt_tbe_fast_up256(n * 4u);
    lo->val_a = lo->key_b + rt_tbe_fast_up256(n * 4u);
    lo->val_b = lo->val_a + rt_tbe_fast_up256(n * 8u);
    lo->heads = lo->val_b + rt_tbe_fast_up256(n * 8u);
    lo->hist = lo->heads + rt_tbe_fast_up256(n * 8u);
    lo->lng = lo->hist + rt_tbe_fast_up256((size_t)lo->ntiles * 1024u);
    lo->cnt = lo->lng + rt_tbe_fast_up256((n / RT_TBF_LONG_MIN + 1u) * 8u);
    lo->total = lo->cnt + 256u; /* cnt: i64 active rows (direct mode) at +0, u32 long-run count at +8 */
}

/* Inputs of one fast backward run. */
typedef struct RtTbeFastBwdArgs {
    RtSlot *w, *acc;
    const RtSlot *dout, *ro, *idx, *bo, *psw;
    int64_t B, T, D, R;
    float lr, eps, wd, inv_d;
    int mode;
} RtTbeFastBwdArgs;

/* Stream-ordered launch chain: owner, keys, passes x (hist, scan, scatter), heads, update, long runs. */
static bool rt_tbe_fast_bwd_launch(RtState *st, const RtTbeFastFns *fn, const RtTbeFastLayout *lo,
                                   const RtTbeFastBwdArgs *a, CUdeviceptr base, CUdeviceptr p_cnt,
                                   bool *mutated, char *errcode, char *errbuf, size_t errsz) {
    int64_t B = a->B, T = a->T, L = a->idx->numel, R = a->R;
    uint32_t L32 = (uint32_t)L, R32 = (uint32_t)R, D32 = (uint32_t)a->D, ipt = lo->ipt, ntiles = lo->ntiles,
             nhist = 256u * lo->ntiles;
    int32_t mi = a->mode, i64 = a->idx->dtype == DT_I64, ro64 = a->ro->dtype == DT_I64,
            bo64 = a->bo->dtype == DT_I64, lgi = rt_tbe_fast_lg(a->D);
    float lr = a->lr, eps = a->eps, wd = a->wd, inv_d = a->inv_d;
    CUdeviceptr pro = a->ro->dev_ptr, pidx = a->idx->dev_ptr, pbo = a->bo->dev_ptr,
                ppsw = a->psw ? a->psw->dev_ptr : (CUdeviceptr)0, pw = a->w->dev_ptr, pacc = a->acc->dev_ptr,
                pdout = a->dout->dev_ptr, kin = base + lo->key_a, vin = base + lo->val_a,
                kout = base + lo->key_b, vout = base + lo->val_b, heads = base + lo->heads, hist = base + lo->hist;
    /* Position owners live in key_b (free until the first scatter); unowned positions keep the skip key. */
    void *po[9] = { &pro, &pbo, &kout, &B, &T, &L, &R, &ro64, &bo64 };
    void *pk[15] = { &pro, &pidx, &pbo, &ppsw, &kout, &kin, &vin, &B, &T, &L, &R, &mi, &i64, &ro64, &bo64 };
    unsigned int gb = rt_cuda_grid_1d((uint64_t)(B * T), 8u);
    if (!rt_pr_memset32(st, kout, 0u, (size_t)L, errcode, errbuf, errsz) ||
        !rt_pr_memset32(st, kin, 0xFFFFFFFFu, (size_t)L, errcode, errbuf, errsz) ||
        !rt_pr_launch(st, fn->owner, gb, 1u, 1u, 256u, 1u, 0u, po, "TBE_BWD fast owner", errcode, errbuf, errsz) ||
        !rt_pr_launch(st, fn->keys, gb, 1u, 1u, 256u, 1u, 0u, pk, "TBE_BWD fast keys", errcode, errbuf, errsz))
        return false;
    for (uint32_t p = 0; p < lo->passes; ++p) {
        uint32_t shift = 8u * p;
        void *ph[5] = { &kin, &hist, &L32, &shift, &ipt };
        void *pn[2] = { &hist, &nhist };
        void *pc[8] = { &kin, &vin, &kout, &vout, &hist, &L32, &shift, &ipt };
        if (!rt_pr_launch(st, fn->hist, ntiles, 1u, 1u, 256u, 1u, 0u, ph, "TBE_BWD fast hist", errcode, errbuf, errsz) ||
            !rt_pr_launch(st, fn->scan, 1u, 1u, 1u, 1024u, 1u, 0u, pn, "TBE_BWD fast scan", errcode, errbuf, errsz) ||
            !rt_pr_launch(st, fn->scatter, ntiles, 1u, 1u, 256u, 1u, 0u, pc, "TBE_BWD fast scatter",
                          errcode, errbuf, errsz))
            return false;
        CUdeviceptr tk = kin, tv = vin;
        kin = kout; vin = vout; kout = tk; vout = tv;
    }
    void *pd[5] = { &kin, &heads, &p_cnt, &L32, &R32 };
    unsigned int gh = rt_cuda_grid_1d((uint64_t)L, 1024u);
    if (!rt_pr_launch(st, fn->heads, gh, 1u, 1u, 256u, 1u, 0u, pd, "TBE_BWD fast heads", errcode, errbuf, errsz))
        return false;
    /* 128-thread CTAs pack the register-heavy update warps more densely; the grid strides over the runs. */
    uint64_t runs = (uint64_t)(L < R ? L : R), gpb = 128u >> lgi, ctas = (runs + gpb - 1) / gpb;
    if (ctas > 8192u) ctas = 8192u;
    CUdeviceptr lng = base + lo->lng, nlong = base + lo->cnt + 8u;
    void *pu[16] = { &pw, &pacc, &kin, &vin, &heads, &p_cnt, &pdout, &L32, &D32, &lr, &eps, &wd, &inv_d, &lgi,
                     &lng, &nlong };
    int hi = rt_tbe_fast_hidx(a->w);
    CUfunction fu = hi >= 0 ? (a->D <= 128 ? fn->upd4h[hi] : fn->upd8h[hi]) : a->D <= 128 ? fn->upd4 : fn->upd8;
    CUfunction fl = hi >= 0 ? (a->D <= 128 ? fn->long4h[hi] : fn->long8h[hi]) : a->D <= 128 ? fn->long4 : fn->long8;
    if (!rt_pr_launch(st, fu, (unsigned int)ctas, 1u, 1u, 128u, 1u, 0u, pu, "TBE_BWD fast update", errcode, errbuf, errsz))
        return false;
    if (mutated) *mutated = true;
    /* Deferred runs of >= RT_TBF_LONG_MIN positions: a CTA per run stages S dout rows at a time (S * D <= 4096). */
    uint32_t S = (uint32_t)(4096 / a->D);
    if (S > 64u) S = 64u;
    uint64_t lctas = (uint64_t)L / RT_TBF_LONG_MIN;
    if (lctas > 216u) lctas = 216u;
    void *pl[15] = { &pw, &pacc, &kin, &vin, &lng, &nlong, &pdout, &L32, &D32, &lr, &eps, &wd, &inv_d, &lgi, &S };
    return lctas == 0 || rt_pr_launch(st, fl, (unsigned int)lctas, 1u, 1u, 256u, 1u, 0u, pl, "TBE_BWD fast long runs",
                                      errcode, errbuf, errsz);
}

/* Fast TBE_BWD_ADAGRAD (arguments already validated by rt_cuda_op_tbe_bwd_adagrad). Scratch comes from the
 * plan-owned ps (stable addresses for capture) or a temporary slot; cnt_h receives the active-row count.
 * Returns 1 when handled, 0 when the scalar kernels must run, -1 on error. */
static int rt_tbe_fast_bwd(RtState *st, const RtTbeFastBwdArgs *a, RtCudaScratch *ps, uint64_t *cnt_h,
                           bool *mutated, char *errcode, char *errbuf, size_t errsz) {
    int64_t L = a->idx->numel, tb = 0;
    /* B==0 or T==0 is allowed here (unlike fwd, where out_n==0 returns early) and handled below as an empty no-op. */
    bool tb_ok = a->B >= 0 && a->T >= 0 && !__builtin_mul_overflow(a->B, a->T, &tb);
    bool eligible = tb_ok && L >= 0 && rt_tbe_fast_shape_ok(st, a->w, a->D, a->R) &&
                    rt_tbe_fast_al16(a->dout->dev_ptr) && L < (int64_t)INT32_MAX - 8192 &&
                    tb <= (int64_t)UINT32_MAX;
    if (!eligible || rt_tbe_fast_mode() == 0) return 0;
    if (!rt_cuda_ensure_plan_recsys_mod(st, errcode, errbuf, errsz)) return -1;
    RtTbeFastFns fn;
    int sel = rt_tbe_fast_select(st, eligible, rt_tbe_fast_hidx(a->w) >= 0, &fn, errcode, errbuf, errsz);
    if (sel <= 0) return sel;
    RtTbeFastLayout lo;
    rt_tbe_fast_layout(L, a->R, &lo);
    int cnt_slot = -1, tmp_slot = -1;
    uint64_t tmp_h = 0;
    CUdeviceptr base = 0;
    /* An empty batch launches nothing: no scratch, memset or stream drain, only the zero row count. */
    bool empty = tb == 0 || L == 0;
    if (!empty && ps) {
        bool fresh = false;
        if (!rt_cuda_scratch_ensure(st, ps, lo.total, &fresh, errcode, errbuf, errsz)) return -1;
        base = ps->ptr;
        /* The scalar kernels assume zeroed gradient rows in this scratch: make them re-zero it. */
        ps->dirty = true;
    } else if (!empty) {
        tmp_slot = rt_alloc_slot_ex(st, DT_U8, (int64_t)lo.total, false, &tmp_h, errbuf, errsz);
        if (tmp_slot < 0) {
            rt_cuda_plan_err(errcode, NULL, 0, "ERR_OOM", "");
            return -1;
        }
        base = st->slots[tmp_slot].dev_ptr;
    }
    CUdeviceptr p_cnt = empty ? (CUdeviceptr)0 : base + lo.cnt;
    bool ok = empty || rt_pr_memset32(st, base + lo.cnt, 0u, 4u, errcode, errbuf, errsz);
    if (cnt_h && ok) {
        cnt_slot = rt_alloc_slot_ex(st, DT_I64, 1, false, cnt_h, errbuf, errsz);
        if (cnt_slot < 0) {
            if (tmp_slot >= 0) rt_free_slot_idx(st, tmp_slot);
            rt_cuda_plan_err(errcode, NULL, 0, "ERR_OOM", "");
            return -1;
        }
        p_cnt = st->slots[cnt_slot].dev_ptr;
    }
    if (ok && cnt_slot >= 0) ok = rt_pr_memset32(st, p_cnt, 0u, 2u, errcode, errbuf, errsz);
    /* The plan's pre-capture warm-up only reserves buffers: the first graph launch applies the update. */
    if (ok && !st->plan_warmup_dry && !empty)
        ok = rt_tbe_fast_bwd_launch(st, &fn, &lo, a, base, p_cnt, mutated, errcode, errbuf, errsz);
    if (tmp_slot >= 0) {
        /* A later synchronous upload could reuse the pooled scratch: drain the stream first
         * (inside a caller's capture the pool is pinned to the graph instead). */
        if (!st->cu.is_capturing) (void)rt_cuda_sync(st);
        rt_free_slot_idx(st, tmp_slot);
    }
    if (!ok) {
        if (cnt_slot >= 0) { rt_free_slot_idx(st, cnt_slot); *cnt_h = 0; }
        return -1;
    }
    return 1;
}

/* CR8-W3: in-place SiLU over n elements of x (dtype dt) on the session stream (capturable once the plan_recsys module
 * is resident). Returns false with the error set when the kernel cannot run. */
static bool rt_cr8_silu_inplace(RtState *st, CUdeviceptr x, int64_t n, RtDtype dt, char *errcode, char *errbuf,
                                size_t errsz) {
    if (n <= 0) return true;
    if (dt != DT_F32 && dt != DT_BF16 && dt != DT_F16)
        return rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "SiLU epilogue needs f32 / bf16 / f16");
    if ((x & (CUdeviceptr)15) != 0) /* the kernel's 128-bit chunks */
        return rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "SiLU epilogue needs a 16-byte aligned buffer");
    if (!rt_cuda_ensure_plan_recsys_mod(st, errcode, errbuf, errsz)) return false;
    RtTbeFastFns fn;
    memset(&fn, 0, sizeof(fn));
    bool have = rt_tbe_fast_lookup(st, &fn) || rt_tbe_fast_bind(st, st->cu.plan_recsys_mod, &fn);
    if (!have || !fn.silu)
        return rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_CUDA", "SiLU epilogue kernel unavailable");
    int32_t dti = dt == DT_F32 ? 0 : dt == DT_BF16 ? 1 : 2;
    uint64_t nn = (uint64_t)n, chunks = nn / (dt == DT_F32 ? 4u : 8u) + 1u;
    /* Grid-stride over 16-byte chunks: about one resident wave (1024 x 256 threads), not one thread per element. */
    unsigned int gx = rt_cuda_grid_1d(chunks, 256u);
    if (gx > 1024u) gx = 1024u;
    void *params[3] = { &x, &nn, &dti };
    return rt_pr_launch(st, fn.silu, gx, 1u, 1u, 256u, 1u, 0u, params, "SiLU epilogue", errcode, errbuf, errsz);
}

#endif /* RT_CUDA_TBE_FAST_HOST_DONE */
