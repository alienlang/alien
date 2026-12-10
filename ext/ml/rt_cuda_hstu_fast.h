/* CR6-W2: shared-memory tiled Flash-style CUDA HSTU_ATTN_FWD and deterministic HSTU_ATTN_BWD.
 *
 * Part 1 (always): RT_CUDA_HSTU_FAST_PTX_SRC, a PTX 7.0 body (no .version header) that
 * rt_cuda_plan_ops.h appends to RT_CUDA_PLAN_RECSYS_PTX, so the kernels share that module's lazy
 * load, CUDA Graph rules and shutdown unload. Every entry has 0 stack frame and 0 spill bytes on
 * sm_80 / 86 / 90 / 100.
 *
 *   alien_hstu_ff_fwd_rN    block = (64-query tile, h, b), 256 threads. Q, K and V tiles of 64 rows
 *                           are staged in shared memory (all loads of a tile issued before its
 *                           stores); each thread computes a 4 x 4 block of S = Q K^T (rows 4ty + a,
 *                           keys tx + 16b) with 128-bit shared loads, applies scale, bias, SiLU, 1/N
 *                           and the masks, writes W to shared memory and accumulates O = W V for RPT
 *                           rows x 4 columns. Warp w owns rows 8w .. 8w + 7 in both phases, so W is
 *                           warp-private (bar.warp.sync only) and a warp skips the 16-key blocks and
 *                           4-key steps that are masked for all its rows (causal, past L).
 *   alien_hstu_ff_dq_rN     backward query pass (same tiling): recomputes S and dW = dO V^T,
 *                           dS = dW * norm * SiLU'(s) * scale and dQ = dS K. Bias gradients:
 *                           relative bias diagonals are summed per tile in a fixed order into a
 *                           per-block shared array, then flushed to a per-block partial row; a
 *                           dense per-(b, h) bias slice is written directly; a broadcast dense
 *                           bias writes per-(b, h) 64 x 64 tile partials.
 *   alien_hstu_ff_dkv_rN    backward key pass: 64 stationary keys, 32-query tiles; dV = W^T dO and
 *                           dK = dS^T Q from the same recomputed tiles.
 *   alien_hstu_ff_dbrel / alien_hstu_ff_dbdense   fixed-order reductions of those partials.
 *   alien_hstu_ff_prep      zeroes the output only when seq_offsets is malformed (otherwise every
 *                           row is written by the kernels above, so no memset is needed).
 *
 * rN is the column variant: r2 (D <= 32), r4 (D <= 64), r8 (D <= 128): every thread owns
 * RPT = N rows x one float4 column of the O / dQ / dK / dV tile. Each per-element epilogue is
 * instantiated per mode (bias none / rel / dense, f32 / bf16, tile crossing the causal diagonal or
 * not) and chosen once per tile. The few accumulation steps that cross the causal diagonal skip the
 * masked pairs instead of multiplying them by zero, so NaN / Inf inputs of masked pairs never leak
 * (exactly the CPU reference's NaN positions). No float atomics are used: every output element and
 * every bias gradient is summed in a fixed order, so the backward is deterministic run to run.
 *
 * Part 2 (with rt_common.h): per-session CUfunction table keyed on (RtState, CUcontext, CUmodule),
 * unbound by rt_cuda_shutdown.
 * Part 3 (RT_HSTU_FAST_HOST): host dispatch used by rt_cuda_op_hstu_fwd / rt_cuda_op_hstu_bwd. The bias
 * gradient workspace is a private tail of the backward output allocation, so its lifetime (eager,
 * caller CGRAPH capture or a plan's own capture) is exactly that of the tensor it belongs to.
 * ALIEN_ML_HSTU_FAST=0 disables the fast kernels (alien_pr_hstu_* path), 1 (default) picks per call
 * with the measured shape rule of rt_hstu_fast_prefer (CR7-W3), 2 always uses the fast kernels for an
 * eligible call and fails it when they are unavailable.
 *
 * CR8-W3 (Part 1b, RT_CUDA_HSTU_TC_PTX_SRC): bf16 calls with D % 8 == 0 and D <= 64 run Tensor-Core kernels
 * (mma.sync m16n8k16 bf16 -> f32) through the same parameters, workspace and reductions; ALIEN_ML_HSTU_TC=0
 * keeps the CR6 kernels, 1 (default) takes them for every eligible call, 2 fails an eligible call without them. */

#ifndef RT_CUDA_HSTU_FAST_PTX_DONE
#define RT_CUDA_HSTU_FAST_PTX_DONE 1

/* Variant selectors: a body passes PTX text through X (kept only by the variants that need it). */
#define RT_HFF_KEEP(s) s
#define RT_HFF_DROP(s)

/* Per-variant constants: R-layout row stride KS = 16 * (4 * RPT + 1) bytes (odd float4 count, so the
 * strided-row reads of 8 consecutive rows hit 8 distinct bank groups) and its multiples. */
#define RT_HFF_C(V, N) RT_HFF_##N##_##V
#define RT_HFF_KS_r2 "144"
#define RT_HFF_KS2_r2 "288"
#define RT_HFF_KS3_r2 "432"
#define RT_HFF_KS4_r2 "576"
#define RT_HFF_KB1_r2 "2304"
#define RT_HFF_KB2_r2 "4608"
#define RT_HFF_KB3_r2 "6912"
#define RT_HFF_TILE_r2 "9216"
#define RT_HFF_HT_r2 "4608"
#define RT_HFF_VREG_r2 "17408"
#define RT_HFF_LGN_r2 "3"
#define RT_HFF_NM1_r2 "7"
#define RT_HFF_T64_r2 "512"
#define RT_HFF_T32_r2 "256"
#define RT_HFF_RSH_r2 "1"
#define RT_HFF_RS_r2 "32"
#define RT_HFF_KS_r4 "272"
#define RT_HFF_KS2_r4 "544"
#define RT_HFF_KS3_r4 "816"
#define RT_HFF_KS4_r4 "1088"
#define RT_HFF_KB1_r4 "4352"
#define RT_HFF_KB2_r4 "8704"
#define RT_HFF_KB3_r4 "13056"
#define RT_HFF_TILE_r4 "17408"
#define RT_HFF_HT_r4 "8704"
#define RT_HFF_VREG_r4 "17408"
#define RT_HFF_LGN_r4 "4"
#define RT_HFF_NM1_r4 "15"
#define RT_HFF_T64_r4 "1024"
#define RT_HFF_T32_r4 "512"
#define RT_HFF_RSH_r4 "2"
#define RT_HFF_RS_r4 "16"
#define RT_HFF_KS_r8 "528"
#define RT_HFF_KS2_r8 "1056"
#define RT_HFF_KS3_r8 "1584"
#define RT_HFF_KS4_r8 "2112"
#define RT_HFF_KB1_r8 "8448"
#define RT_HFF_KB2_r8 "16896"
#define RT_HFF_KB3_r8 "25344"
#define RT_HFF_TILE_r8 "33792"
#define RT_HFF_HT_r8 "16896"
#define RT_HFF_VREG_r8 "33792"
#define RT_HFF_LGN_r8 "5"
#define RT_HFF_NM1_r8 "31"
#define RT_HFF_T64_r8 "2048"
#define RT_HFF_T32_r8 "1024"
#define RT_HFF_RSH_r8 "3"
#define RT_HFF_RS_r8 "8"

#define RT_HFF_PARAMS \
    "  .param .u64 p_q, .param .u64 p_k, .param .u64 p_v, .param .u64 p_off, .param .u64 p_bias, .param .u64 p_out,\n" \
    "  .param .u64 p_do, .param .u64 p_aux, .param .s32 p_totL,\n" \
    "  .param .s32 p_H, .param .s32 p_D, .param .s32 p_maxS, .param .s32 p_bmode, .param .s32 p_biasH,\n" \
    "  .param .s32 p_dBb, .param .s32 p_dHb, .param .s32 p_norm, .param .s32 p_causal, .param .s32 p_bf16,\n" \
    "  .param .s32 p_off64, .param .s32 p_vec, .param .s32 p_gq, .param .f32 p_scale\n"

#define RT_HFF_REGS \
    "  .reg .pred %p<48>; .reg .b32 %r<128>; .reg .b64 %rd<64>; .reg .f32 %f<48>; .reg .b16 %h<4>;\n" \
    "  .reg .f32 %q<16>; .reg .f32 %k<16>; .reg .f32 %s<16>; .reg .f32 %g<16>; .reg .f32 %o<32>; .reg .f32 %e<32>;\n" \
    "  .reg .f32 %v<16>; .reg .f32 %w<4>; .reg .f32 %x<4>; .reg .f32 %t<4>; .reg .f32 %u<4>;\n"

/* Kernel head: parameters, (b, h) from ctaid.z / ctaid.y, the sequence [s0, s0 + L) of b and its
 * validity (%p7 = skip: negative or decreasing offsets, s1 > total_L, or L > max_S with a bias).
 * Registers: %r0 H, %r1 D, %r2 max_S, %r3 bmode, %r4 bias_H, %r5 dBb, %r6 dHb, %r7 norm, %r12 tid,
 * %r13 h, %r14 b, %r15 nd4 = ceil(D / 4), %r16 s0, %r17 L, %r18 H * D, %r19 total_L, %r20 log2 of the
 * element size, %rd14 h * D, %f0 scale; %p1 bf16, %p3 causal, %p4 vectorizable rows, %p5 rel bias,
 * %p6 dense bias, %p19 D % 4 == 0, %p38 not causal. */
#define RT_HFF_HEAD(NAME, MINB) \
    ".visible .entry " NAME "(\n" RT_HFF_PARAMS ") .maxntid 256, 1, 1 .minnctapersm " MINB " {\n" \
    RT_HFF_REGS RT_HFF_SEQ

/* The parameter and sequence part of RT_HFF_HEAD (shared with the CR8 Tensor-Core kernels). */
#define RT_HFF_SEQ \
    "  ld.param.u64 %rd0, [p_q]; ld.param.u64 %rd1, [p_k]; ld.param.u64 %rd2, [p_v]; ld.param.u64 %rd3, [p_off];\n" \
    "  ld.param.u64 %rd4, [p_bias]; ld.param.u64 %rd5, [p_out]; ld.param.u64 %rd6, [p_do]; ld.param.u64 %rd7, [p_aux];\n" \
    "  ld.param.s32 %r19, [p_totL]; ld.param.s32 %r0, [p_H]; ld.param.s32 %r1, [p_D]; ld.param.s32 %r2, [p_maxS];\n" \
    "  ld.param.s32 %r3, [p_bmode]; ld.param.s32 %r4, [p_biasH]; ld.param.s32 %r5, [p_dBb]; ld.param.s32 %r6, [p_dHb];\n" \
    "  ld.param.s32 %r7, [p_norm]; ld.param.s32 %r8, [p_causal]; ld.param.s32 %r9, [p_bf16]; ld.param.s32 %r10, [p_off64];\n" \
    "  ld.param.s32 %r11, [p_vec]; ld.param.s32 %r31, [p_gq]; ld.param.f32 %f0, [p_scale];\n" \
    "  mov.u32 %r12, %tid.x; mov.u32 %r13, %ctaid.y; mov.u32 %r14, %ctaid.z; mov.b16 %h2, 0;\n" \
    "  setp.ne.s32 %p1, %r9, 0; setp.ne.s32 %p2, %r10, 0; setp.ne.s32 %p3, %r8, 0; setp.ne.s32 %p4, %r11, 0;\n" \
    "  setp.eq.s32 %p5, %r3, 1; setp.eq.s32 %p6, %r3, 2; not.pred %p38, %p3;\n" \
    "  and.b32 %r21, %r1, 3; setp.eq.s32 %p19, %r21, 0;\n" \
    "  add.s32 %r15, %r1, 3; shr.s32 %r15, %r15, 2; mul.lo.s32 %r18, %r0, %r1; selp.b32 %r20, 1, 2, %p1;\n" \
    "  mul.wide.s32 %rd14, %r13, %r1;\n" \
    "  cvt.u64.u32 %rd8, %r14;\n" \
    "  @%p2 shl.b64 %rd9, %rd8, 3; @!%p2 shl.b64 %rd9, %rd8, 2; add.s64 %rd9, %rd3, %rd9;\n" \
    "  @%p2 ld.global.nc.s64 %rd10, [%rd9]; @%p2 ld.global.nc.s64 %rd11, [%rd9+8];\n" \
    "  @!%p2 ld.global.nc.s32 %r16, [%rd9]; @!%p2 ld.global.nc.s32 %r17, [%rd9+4];\n" \
    "  @!%p2 cvt.s64.s32 %rd10, %r16; @!%p2 cvt.s64.s32 %rd11, %r17;\n" \
    "  sub.s64 %rd12, %rd11, %rd10; cvt.s64.s32 %rd13, %r19;\n" \
    "  setp.lt.s64 %p7, %rd10, 0; setp.lt.s64 %p8, %rd11, %rd10; or.pred %p7, %p7, %p8;\n" \
    "  setp.gt.s64 %p8, %rd11, %rd13; or.pred %p7, %p7, %p8;\n" \
    "  cvt.s64.s32 %rd13, %r2; setp.gt.s64 %p8, %rd12, %rd13; setp.ne.s32 %p9, %r3, 0; and.pred %p8, %p8, %p9;\n" \
    "  or.pred %p7, %p7, %p8; cvt.u32.u64 %r16, %rd10; cvt.u32.u64 %r17, %rd12;\n"

/* Norm scale %f1 (1 / max_S, 1 / L or 1, 0 for an empty normalizer) and the bias base %rd15 of (b, h):
 * the rel-bias row (bias_H == 1 ? 0 : h) * (2 max_S - 1), or the dense slice
 * ((dBb ? b : 0) * Hb + (dHb ? h : 0)) * max_S^2 in 64 bits; %rd16 keeps the slice byte offset. */
#define RT_HFF_NORM_BIAS \
    "  mov.f32 %f1, 0f3F800000;\n" \
    "  setp.eq.s32 %p8, %r7, 0; @%p8 cvt.rn.f32.s32 %f2, %r2; @%p8 div.rn.f32 %f1, 0f3F800000, %f2;\n" \
    "  setp.le.s32 %p9, %r2, 0; and.pred %p9, %p9, %p8; @%p9 mov.f32 %f1, 0f00000000;\n" \
    "  setp.eq.s32 %p8, %r7, 1; @%p8 cvt.rn.f32.s32 %f2, %r17; @%p8 div.rn.f32 %f1, 0f3F800000, %f2;\n" \
    "  setp.le.s32 %p9, %r17, 0; and.pred %p9, %p9, %p8; @%p9 mov.f32 %f1, 0f00000000;\n" \
    "  mov.u64 %rd15, 0; shl.b32 %r22, %r2, 1; sub.s32 %r22, %r22, 1;\n" \
    "  setp.eq.s32 %p8, %r4, 1; selp.b32 %r21, 0, %r13, %p8;\n" \
    "  mul.wide.s32 %rd16, %r21, %r22; shl.b64 %rd16, %rd16, 2; @%p5 add.s64 %rd15, %rd4, %rd16;\n" \
    "  setp.ne.s32 %p8, %r6, 0; selp.b32 %r21, %r0, 1, %p8; selp.b32 %r23, %r13, 0, %p8;\n" \
    "  setp.ne.s32 %p9, %r5, 0; selp.b32 %r24, %r14, 0, %p9;\n" \
    "  mul.wide.u32 %rd16, %r24, %r21; cvt.u64.u32 %rd17, %r23; add.s64 %rd16, %rd16, %rd17;\n" \
    "  mul.wide.s32 %rd17, %r2, %r2; mul.lo.s64 %rd16, %rd16, %rd17; shl.b64 %rd16, %rd16, 2;\n" \
    "  @%p6 add.s64 %rd15, %rd4, %rd16;\n"

/* Thread coordinates: %r24 shared base, %r25 ty = tid / 16, %r26 tx = tid % 16 (S-tile block: rows
 * 4ty + a, keys tx + 16b), %r27 / %r28 the output-tile row group / float4 column, %r29 warp. */
#define RT_HFF_COORDS(V) \
    "  mov.u32 %r24, smem_hff; shr.u32 %r25, %r12, 4; and.b32 %r26, %r12, 15;\n" \
    "  shr.u32 %r27, %r12, " RT_HFF_C(V, LGN) "; and.b32 %r28, %r12, " RT_HFF_C(V, NM1) "; shr.u32 %r29, %r12, 5;\n"

/* Loads one float4 chunk %r42 of a row at byte address A into T0..T3 (f32, or bf16 widened), zero
 * beyond D: 128-bit / 64-bit loads when the rows are vectorizable (%p4), element loads otherwise. */
#define RT_HFF_LDC(P, A, T0, T1, T2, T3) \
    "  @%p1 bra " P "_bf;\n" \
    "  mul.wide.u32 %rd42, %r42, 16; add.s64 %rd42, " A ", %rd42;\n" \
    "  @!%p4 bra " P "_fs;\n" \
    "  ld.global.nc.v4.f32 {" T0 ", " T1 ", " T2 ", " T3 "}, [%rd42]; bra " P "_d;\n" \
    P "_fs:\n" \
    "  shl.b32 %r47, %r42, 2; setp.lt.s32 %p13, %r47, %r1; @%p13 ld.global.nc.f32 " T0 ", [%rd42];\n" \
    "  add.s32 %r47, %r47, 1; setp.lt.s32 %p13, %r47, %r1; @%p13 ld.global.nc.f32 " T1 ", [%rd42+4];\n" \
    "  add.s32 %r47, %r47, 1; setp.lt.s32 %p13, %r47, %r1; @%p13 ld.global.nc.f32 " T2 ", [%rd42+8];\n" \
    "  add.s32 %r47, %r47, 1; setp.lt.s32 %p13, %r47, %r1; @%p13 ld.global.nc.f32 " T3 ", [%rd42+12];\n" \
    "  bra " P "_d;\n" \
    P "_bf:\n" \
    "  mul.wide.u32 %rd42, %r42, 8; add.s64 %rd42, " A ", %rd42;\n" \
    "  @!%p4 bra " P "_bs;\n" \
    "  ld.global.nc.v2.b32 {%r48, %r49}, [%rd42];\n" \
    "  shl.b32 %r50, %r48, 16; and.b32 %r51, %r48, 0xffff0000; mov.b32 " T0 ", %r50; mov.b32 " T1 ", %r51;\n" \
    "  shl.b32 %r50, %r49, 16; and.b32 %r51, %r49, 0xffff0000; mov.b32 " T2 ", %r50; mov.b32 " T3 ", %r51;\n" \
    "  bra " P "_d;\n" \
    P "_bs:\n" \
    "  shl.b32 %r47, %r42, 2; setp.lt.s32 %p13, %r47, %r1; @%p13 ld.global.nc.u16 %r50, [%rd42];\n" \
    "  @%p13 shl.b32 %r50, %r50, 16; @%p13 mov.b32 " T0 ", %r50;\n" \
    "  add.s32 %r47, %r47, 1; setp.lt.s32 %p13, %r47, %r1; @%p13 ld.global.nc.u16 %r50, [%rd42+2];\n" \
    "  @%p13 shl.b32 %r50, %r50, 16; @%p13 mov.b32 " T1 ", %r50;\n" \
    "  add.s32 %r47, %r47, 1; setp.lt.s32 %p13, %r47, %r1; @%p13 ld.global.nc.u16 %r50, [%rd42+4];\n" \
    "  @%p13 shl.b32 %r50, %r50, 16; @%p13 mov.b32 " T2 ", %r50;\n" \
    "  add.s32 %r47, %r47, 1; setp.lt.s32 %p13, %r47, %r1; @%p13 ld.global.nc.u16 %r50, [%rd42+6];\n" \
    "  @%p13 shl.b32 %r50, %r50, 16; @%p13 mov.b32 " T3 ", %r50;\n" \
    P "_d:\n"

/* Stages rows [R0, R0 + TOT / NDV) of the sequence (SRC1, and SRC2 through X2) into R-layout tiles at
 * shared offsets DST1 / DST2: rows past L and the columns past D of the last chunk are zero. */
#define RT_HFF_LDT(P, V, TOT, R0, SRC1, DST1, X2, SRC2, DST2) \
    "  mov.u32 %r40, %r12;\n" \
    P "_L:\n" \
    "  setp.ge.u32 %p10, %r40, " TOT "; @%p10 bra " P "_E;\n" \
    "  shr.u32 %r41, %r40, " RT_HFF_C(V, LGN) "; and.b32 %r42, %r40, " RT_HFF_C(V, NM1) ";\n" \
    "  setp.ge.s32 %p11, %r42, %r15; @%p11 bra " P "_N;\n" \
    "  add.s32 %r43, " R0 ", %r41; setp.lt.s32 %p12, %r43, %r17;\n" \
    "  mov.f32 %t0, 0f00000000; mov.f32 %t1, 0f00000000; mov.f32 %t2, 0f00000000; mov.f32 %t3, 0f00000000;\n" \
    X2("  mov.f32 %u0, 0f00000000; mov.f32 %u1, 0f00000000; mov.f32 %u2, 0f00000000; mov.f32 %u3, 0f00000000;\n") \
    "  @!%p12 bra " P "_S;\n" \
    "  add.s32 %r44, %r16, %r43; mul.wide.s32 %rd40, %r44, %r18; add.s64 %rd40, %rd40, %rd14; shl.b64 %rd40, %rd40, %r20;\n" \
    "  add.s64 %rd41, " SRC1 ", %rd40;\n" RT_HFF_LDC(P "a", "%rd41", "%t0", "%t1", "%t2", "%t3") \
    X2("  add.s64 %rd41, " SRC2 ", %rd40;\n" RT_HFF_LDC(P "b", "%rd41", "%u0", "%u1", "%u2", "%u3")) \
    P "_S:\n" \
    "  mul.lo.u32 %r45, %r41, " RT_HFF_C(V, KS) "; shl.b32 %r46, %r42, 4; add.u32 %r45, %r45, %r46;\n" \
    "  add.u32 %r46, %r45, " DST1 "; st.shared.v4.f32 [%r46], {%t0, %t1, %t2, %t3};\n" \
    X2("  add.u32 %r46, %r45, " DST2 "; st.shared.v4.f32 [%r46], {%u0, %u1, %u2, %u3};\n") \
    P "_N:\n" \
    "  add.u32 %r40, %r40, 256; bra " P "_L;\n" \
    P "_E:\n"

/* f32 fast path of RT_HFF_LDT (vectorizable f32 rows): the thread's chunk c = tid % NDV is fixed and
 * its rows advance by RS = 256 / NDV per iteration, so a group of up to four iterations issues all of
 * its 128-bit loads (both tensors) before the shared stores. Setup: %r41 row0, %r42 c, %r43 = L - R0 - row0
 * (rows left), %p11 chunk live, %rd41 / %rd43 the iteration-0 row addresses, %rd60 the RS-row byte
 * stride, %r45 the iteration-0 shared offset. GI = immediate row offset of the group (0 or 4 RS). */
#define RT_HFF_LDF_SETUP(V, R0, SRC1, X2, SRC2) \
    "  shr.u32 %r41, %r12, " RT_HFF_C(V, LGN) "; and.b32 %r42, %r12, " RT_HFF_C(V, NM1) "; setp.lt.s32 %p11, %r42, %r15;\n" \
    "  sub.s32 %r43, %r17, " R0 "; sub.s32 %r43, %r43, %r41; add.s32 %r44, %r16, " R0 "; add.s32 %r44, %r44, %r41;\n" \
    "  mul.wide.s32 %rd40, %r44, %r18; add.s64 %rd40, %rd40, %rd14; shl.b32 %r46, %r42, 2; cvt.u64.u32 %rd42, %r46;\n" \
    "  add.s64 %rd40, %rd40, %rd42; shl.b64 %rd40, %rd40, 2; add.s64 %rd41, " SRC1 ", %rd40;\n" \
    X2("  add.s64 %rd43, " SRC2 ", %rd40;\n") \
    "  mul.wide.s32 %rd60, %r18, " RT_HFF_C(V, RS) "; shl.b64 %rd60, %rd60, 2;\n" \
    "  mul.lo.u32 %r45, %r41, " RT_HFF_C(V, KS) "; shl.b32 %r46, %r42, 4; add.u32 %r45, %r45, %r46;\n"

/* One load of an iteration with RI rows ahead of iteration 0 (live when rows left > RI): tensor 1 into
 * A0..A3, tensor 2 into B0..B3 (when X2); zero when the row or chunk is dead. */
#define RT_HFF_LDF_LD(RI, A0, A1, A2, A3, B0, B1, B2, B3, X2) \
    "  mov.f32 " A0 ", 0f00000000; mov.f32 " A1 ", 0f00000000; mov.f32 " A2 ", 0f00000000; mov.f32 " A3 ", 0f00000000;\n" \
    X2("  mov.f32 " B0 ", 0f00000000; mov.f32 " B1 ", 0f00000000; mov.f32 " B2 ", 0f00000000; mov.f32 " B3 ", 0f00000000;\n") \
    "  setp.gt.s32 %p12, %r43, " RI "; and.pred %p12, %p12, %p11;\n" \
    "  @%p12 ld.global.nc.v4.f32 {" A0 ", " A1 ", " A2 ", " A3 "}, [%rd41];\n" \
    X2("  @%p12 ld.global.nc.v4.f32 {" B0 ", " B1 ", " B2 ", " B3 "}, [%rd43];\n") \
    "  add.s64 %rd41, %rd41, %rd60;\n" X2("  add.s64 %rd43, %rd43, %rd60;\n")

/* Shared stores of one iteration at byte offset SO (live chunks only: the padding chunk stays unwritten). */
#define RT_HFF_LDF_ST(SO, A0, A1, A2, A3, B0, B1, B2, B3, DST1, X2, DST2) \
    "  add.u32 %r46, %r45, " DST1 "; @%p11 st.shared.v4.f32 [%r46+" SO "], {" A0 ", " A1 ", " A2 ", " A3 "};\n" \
    X2("  add.u32 %r46, %r45, " DST2 "; @%p11 st.shared.v4.f32 [%r46+" SO "], {" B0 ", " B1 ", " B2 ", " B3 "};\n")

/* A group of 1, 2 or 4 iterations (X1: iteration 1, X23: iterations 2 and 3): rows-ahead R0..R3, shared
 * offsets S0..S3, all loads issued before the stores (%q / %k hold the staged chunks). */
#define RT_HFF_LDF_GRP(R0, R1, R2, R3, S0, S1, S2, S3, DST1, X2, DST2, X1, X23) \
    RT_HFF_LDF_LD(R0, "%q0", "%q1", "%q2", "%q3", "%k0", "%k1", "%k2", "%k3", X2) \
    X1(RT_HFF_LDF_LD(R1, "%q4", "%q5", "%q6", "%q7", "%k4", "%k5", "%k6", "%k7", X2)) \
    X23(RT_HFF_LDF_LD(R2, "%q8", "%q9", "%q10", "%q11", "%k8", "%k9", "%k10", "%k11", X2) \
        RT_HFF_LDF_LD(R3, "%q12", "%q13", "%q14", "%q15", "%k12", "%k13", "%k14", "%k15", X2)) \
    RT_HFF_LDF_ST(S0, "%q0", "%q1", "%q2", "%q3", "%k0", "%k1", "%k2", "%k3", DST1, X2, DST2) \
    X1(RT_HFF_LDF_ST(S1, "%q4", "%q5", "%q6", "%q7", "%k4", "%k5", "%k6", "%k7", DST1, X2, DST2)) \
    X23(RT_HFF_LDF_ST(S2, "%q8", "%q9", "%q10", "%q11", "%k8", "%k9", "%k10", "%k11", DST1, X2, DST2) \
        RT_HFF_LDF_ST(S3, "%q12", "%q13", "%q14", "%q15", "%k12", "%k13", "%k14", "%k15", DST1, X2, DST2))

/* Whole-tile f32 fast loads per variant: 64-row (T64) and 32-row (T32) tiles. */
#define RT_HFF_LDF64_r2(DST1, X2, DST2) \
    RT_HFF_LDF_GRP("0", "32", "", "", "0", "4608", "", "", DST1, X2, DST2, RT_HFF_KEEP, RT_HFF_DROP)
#define RT_HFF_LDF32_r2(DST1, X2, DST2) \
    RT_HFF_LDF_GRP("0", "", "", "", "0", "", "", "", DST1, X2, DST2, RT_HFF_DROP, RT_HFF_DROP)
#define RT_HFF_LDF64_r4(DST1, X2, DST2) \
    RT_HFF_LDF_GRP("0", "16", "32", "48", "0", "4352", "8704", "13056", DST1, X2, DST2, RT_HFF_KEEP, RT_HFF_KEEP)
#define RT_HFF_LDF32_r4(DST1, X2, DST2) \
    RT_HFF_LDF_GRP("0", "16", "", "", "0", "4352", "", "", DST1, X2, DST2, RT_HFF_KEEP, RT_HFF_DROP)
#define RT_HFF_LDF32_r8(DST1, X2, DST2) \
    RT_HFF_LDF_GRP("0", "8", "16", "24", "0", "4224", "8448", "12672", DST1, X2, DST2, RT_HFF_KEEP, RT_HFF_KEEP)
#define RT_HFF_LDF64_r8(DST1, X2, DST2) \
    RT_HFF_LDF32_r8(DST1, X2, DST2) \
    RT_HFF_LDF_GRP("32", "40", "48", "56", "16896", "21120", "25344", "29568", DST1, X2, DST2, RT_HFF_KEEP, RT_HFF_KEEP)

/* Fused prologue loads (f32 fast path): two row contexts, A (rows from RA: tensors 1 / 2 into %q / %k at
 * shared D1 / D2) and B (rows from RB: tensors 3 / 4 into %s / %g at D3 / D4), all loads of a group issued
 * before its stores. Context B keeps its own rows-left %r39 and addresses %rd44 / %rd45. */
#define RT_HFF_LDF_SETUPB(V, RB, SRC3, SRC4) \
    "  sub.s32 %r39, %r17, " RB "; sub.s32 %r39, %r39, %r41; add.s32 %r44, %r16, " RB "; add.s32 %r44, %r44, %r41;\n" \
    "  mul.wide.s32 %rd40, %r44, %r18; add.s64 %rd40, %rd40, %rd14; shl.b32 %r46, %r42, 2; cvt.u64.u32 %rd42, %r46;\n" \
    "  add.s64 %rd40, %rd40, %rd42; shl.b64 %rd40, %rd40, 2; add.s64 %rd44, " SRC3 ", %rd40; add.s64 %rd45, " SRC4 ", %rd40;\n"
#define RT_HFF_LDX(RL, RI, AD, R, I0, I1, I2, I3) \
    "  mov.f32 " R I0 ", 0f00000000; mov.f32 " R I1 ", 0f00000000; mov.f32 " R I2 ", 0f00000000; mov.f32 " R I3 ", 0f00000000;\n" \
    "  setp.gt.s32 %p12, " RL ", " RI "; and.pred %p12, %p12, %p11;\n" \
    "  @%p12 ld.global.nc.v4.f32 {" R I0 ", " R I1 ", " R I2 ", " R I3 "}, [" AD "]; add.s64 " AD ", " AD ", %rd60;\n"
#define RT_HFF_STX(SO, DST, R, I0, I1, I2, I3) \
    "  add.u32 %r46, %r45, " DST "; @%p11 st.shared.v4.f32 [%r46+" SO "], {" R I0 ", " R I1 ", " R I2 ", " R I3 "};\n"
/* Iteration k (register indices I0..I3, rows ahead RI, shared offset SO) for the kept tensors. */
#define RT_HFF_LD4(RI, I0, I1, I2, I3, T2, TB) \
    RT_HFF_LDX("%r43", RI, "%rd41", "%q", I0, I1, I2, I3) T2(RT_HFF_LDX("%r43", RI, "%rd43", "%k", I0, I1, I2, I3)) \
    TB(RT_HFF_LDX("%r39", RI, "%rd44", "%s", I0, I1, I2, I3) RT_HFF_LDX("%r39", RI, "%rd45", "%g", I0, I1, I2, I3))
#define RT_HFF_ST4(SO, I0, I1, I2, I3, T2, TB, D1, D2, D3, D4) \
    RT_HFF_STX(SO, D1, "%q", I0, I1, I2, I3) T2(RT_HFF_STX(SO, D2, "%k", I0, I1, I2, I3)) \
    TB(RT_HFF_STX(SO, D3, "%s", I0, I1, I2, I3) RT_HFF_STX(SO, D4, "%g", I0, I1, I2, I3))
/* A group of up to four iterations: XA1 / XA23 keep iterations 1 / 2-3 of context A, XB0 / XB1 / XB23
 * those of context B; T2 keeps tensor 2. */
#define RT_HFF_LDG(R0, R1, R2, R3, S0, S1, S2, S3, T2, XA1, XA23, XB0, XB1, XB23, D1, D2, D3, D4) \
    RT_HFF_LD4(R0, "0", "1", "2", "3", T2, XB0) XA1(RT_HFF_LD4(R1, "4", "5", "6", "7", T2, XB1)) \
    XA23(RT_HFF_LD4(R2, "8", "9", "10", "11", T2, XB23) RT_HFF_LD4(R3, "12", "13", "14", "15", T2, XB23)) \
    RT_HFF_ST4(S0, "0", "1", "2", "3", T2, XB0, D1, D2, D3, D4) XA1(RT_HFF_ST4(S1, "4", "5", "6", "7", T2, XB1, D1, D2, D3, D4)) \
    XA23(RT_HFF_ST4(S2, "8", "9", "10", "11", T2, XB23, D1, D2, D3, D4) \
         RT_HFF_ST4(S3, "12", "13", "14", "15", T2, XB23, D1, D2, D3, D4))
/* Per-variant fused loads: both contexts 64 rows (EQ) or context A 64 rows and B 32 rows (AB). */
#define RT_HFF_LDG_EQ_r2(T2, D1, D2, D3, D4) RT_HFF_LDG("0", "32", "", "", "0", "4608", "", "", T2, RT_HFF_KEEP, \
    RT_HFF_DROP, RT_HFF_KEEP, RT_HFF_KEEP, RT_HFF_DROP, D1, D2, D3, D4)
#define RT_HFF_LDG_EQ_r4(T2, D1, D2, D3, D4) RT_HFF_LDG("0", "16", "32", "48", "0", "4352", "8704", "13056", T2, \
    RT_HFF_KEEP, RT_HFF_KEEP, RT_HFF_KEEP, RT_HFF_KEEP, RT_HFF_KEEP, D1, D2, D3, D4)
#define RT_HFF_LDG_EQ_r8(T2, D1, D2, D3, D4) RT_HFF_LDG("0", "8", "16", "24", "0", "4224", "8448", "12672", T2, \
    RT_HFF_KEEP, RT_HFF_KEEP, RT_HFF_KEEP, RT_HFF_KEEP, RT_HFF_KEEP, D1, D2, D3, D4) \
    RT_HFF_LDG("32", "40", "48", "56", "16896", "21120", "25344", "29568", T2, RT_HFF_KEEP, RT_HFF_KEEP, RT_HFF_KEEP, \
    RT_HFF_KEEP, RT_HFF_KEEP, D1, D2, D3, D4)
#define RT_HFF_LDG_AB_r2(T2, D1, D2, D3, D4) RT_HFF_LDG("0", "32", "", "", "0", "4608", "", "", T2, RT_HFF_KEEP, \
    RT_HFF_DROP, RT_HFF_KEEP, RT_HFF_DROP, RT_HFF_DROP, D1, D2, D3, D4)
#define RT_HFF_LDG_AB_r4(T2, D1, D2, D3, D4) RT_HFF_LDG("0", "16", "32", "48", "0", "4352", "8704", "13056", T2, \
    RT_HFF_KEEP, RT_HFF_KEEP, RT_HFF_KEEP, RT_HFF_KEEP, RT_HFF_DROP, D1, D2, D3, D4)
#define RT_HFF_LDG_AB_r8(T2, D1, D2, D3, D4) RT_HFF_LDG("0", "8", "16", "24", "0", "4224", "8448", "12672", T2, \
    RT_HFF_KEEP, RT_HFF_KEEP, RT_HFF_KEEP, RT_HFF_KEEP, RT_HFF_KEEP, D1, D2, D3, D4) \
    RT_HFF_LDG("32", "40", "48", "56", "16896", "21120", "25344", "29568", T2, RT_HFF_KEEP, RT_HFF_KEEP, RT_HFF_DROP, \
    RT_HFF_DROP, RT_HFF_DROP, D1, D2, D3, D4)

/* Prologue load: context A (tensor 1, tensor 2 via T2: rows from RA) and context B (tensors 3 and 4: rows
 * from RB) in one fused group on the f32 fast path, else two general loads. MODE = EQ or AB. */
#define RT_HFF_LOAD2C(P, V, MODE, NRB, RA, S1, D1, T2, S2, D2, RB, S3, D3, S4, D4) \
    "  @%p1 bra " P "_G; @!%p4 bra " P "_G;\n" \
    RT_HFF_LDF_SETUP(V, RA, S1, T2, S2) RT_HFF_LDF_SETUPB(V, RB, S3, S4) \
    RT_HFF_LDG_##MODE##_##V(T2, D1, D2, D3, D4) "  bra " P "_E;\n" \
    P "_G:\n" \
    RT_HFF_LDT(P "g", V, RT_HFF_C(V, T64), RA, S1, D1, T2, S2, D2) \
    RT_HFF_LDT(P "h", V, RT_HFF_C(V, T##NRB), RB, S3, D3, RT_HFF_KEEP, S4, D4) \
    P "_E:\n"

/* Tile load dispatch: the f32 fast path for vectorizable f32 rows, the general loop otherwise.
 * NR = 64 or 32 rows. */
#define RT_HFF_LOAD(P, V, NR, R0, SRC1, DST1, X2, SRC2, DST2) \
    "  @%p1 bra " P "_G; @!%p4 bra " P "_G;\n" \
    RT_HFF_LDF_SETUP(V, R0, SRC1, X2, SRC2) RT_HFF_LDF##NR##_##V(DST1, X2, DST2) "  bra " P "_E;\n" \
    P "_G:\n" \
    RT_HFF_LDT(P "g", V, RT_HFF_C(V, T##NR), R0, SRC1, DST1, X2, SRC2, DST2) \
    P "_E:\n"

/* d = fma(x, y, d). */
#define RT_HFF_FM(D, X, Y) "  fma.rn.f32 " D ", " X ", " Y ", " D ";\n"
#define RT_HFF_FM4(ACC, I0, I1, I2, I3, X, Y0, Y1, Y2, Y3) \
    RT_HFF_FM(ACC I0, X, Y0) RT_HFF_FM(ACC I1, X, Y1) RT_HFF_FM(ACC I2, X, Y2) RT_HFF_FM(ACC I3, X, Y3)

/* Key block b of one d step: loads k[b] = B[tx + 16b][4 d4 .. 4 d4 + 3] (at [%r53 + KOFF]) and accumulates
 * ACC[4a + b] (indices I0..I3 for a = 0..3) += q[a][c] * k[b][c], c = 0..3. */
#define RT_HFF_MMB(ACC, I0, I1, I2, I3, KOFF) \
    "  ld.shared.v4.f32 {%k0, %k1, %k2, %k3}, [%r53+" KOFF "];\n" \
    RT_HFF_FM4(ACC, I0, I1, I2, I3, "%k0", "%q0", "%q4", "%q8", "%q12") \
    RT_HFF_FM4(ACC, I0, I1, I2, I3, "%k1", "%q1", "%q5", "%q9", "%q13") \
    RT_HFF_FM4(ACC, I0, I1, I2, I3, "%k2", "%q2", "%q6", "%q10", "%q14") \
    RT_HFF_FM4(ACC, I0, I1, I2, I3, "%k3", "%q3", "%q7", "%q11", "%q15")

/* ACC[4a + b] = sum over d < D of A[4ty + a][d] * B[tx + 16b][d] for the key blocks b kept by X1..X3
 * (b = 0 always): A rows broadcast, B rows strided; ABASE / BBASE are this thread's row-0 addresses. */
#define RT_HFF_MMQ(P, V, ABASE, BBASE, ACC, X1, X2, X3) \
    P "_B:\n" \
    "  mov.u32 %r52, " ABASE "; mov.u32 %r53, " BBASE "; mov.u32 %r54, 0;\n" \
    P "_D:\n" \
    "  .pragma \"nounroll\";\n" \
    "  setp.ge.s32 %p14, %r54, %r15; @%p14 bra " P "_E;\n" \
    "  ld.shared.v4.f32 {%q0, %q1, %q2, %q3}, [%r52]; ld.shared.v4.f32 {%q4, %q5, %q6, %q7}, [%r52+" RT_HFF_C(V, KS) "];\n" \
    "  ld.shared.v4.f32 {%q8, %q9, %q10, %q11}, [%r52+" RT_HFF_C(V, KS2) "];\n" \
    "  ld.shared.v4.f32 {%q12, %q13, %q14, %q15}, [%r52+" RT_HFF_C(V, KS3) "];\n" \
    RT_HFF_MMB(ACC, "0", "4", "8", "12", "0") \
    X1(RT_HFF_MMB(ACC, "1", "5", "9", "13", RT_HFF_C(V, KB1))) \
    X2(RT_HFF_MMB(ACC, "2", "6", "10", "14", RT_HFF_C(V, KB2))) \
    X3(RT_HFF_MMB(ACC, "3", "7", "11", "15", RT_HFF_C(V, KB3))) \
    "  add.u32 %r52, %r52, 16; add.u32 %r53, %r53, 16; add.s32 %r54, %r54, 1; bra " P "_D;\n" \
    P "_E:\n"

/* Zeroes the 16 S-block accumulators ACC0..ACC15. */
#define RT_HFF_Z16(ACC) \
    "  mov.f32 " ACC "0, 0f00000000; mov.f32 " ACC "1, 0f00000000; mov.f32 " ACC "2, 0f00000000; mov.f32 " ACC "3, 0f00000000;\n" \
    "  mov.f32 " ACC "4, 0f00000000; mov.f32 " ACC "5, 0f00000000; mov.f32 " ACC "6, 0f00000000; mov.f32 " ACC "7, 0f00000000;\n" \
    "  mov.f32 " ACC "8, 0f00000000; mov.f32 " ACC "9, 0f00000000; mov.f32 " ACC "10, 0f00000000; mov.f32 " ACC "11, 0f00000000;\n" \
    "  mov.f32 " ACC "12, 0f00000000; mov.f32 " ACC "13, 0f00000000; mov.f32 " ACC "14, 0f00000000; mov.f32 " ACC "15, 0f00000000;\n"

/* The S block over the warp's live key blocks %r36 (1..4; blocks past it stay zero and are masked). */
#define RT_HFF_MMN(P, V, ABASE, BBASE, ACC) \
    RT_HFF_Z16(ACC) \
    "  setp.eq.s32 %p14, %r36, 1; @%p14 bra " P "1_B;\n" \
    "  setp.eq.s32 %p14, %r36, 2; @%p14 bra " P "2_B;\n" \
    "  setp.eq.s32 %p14, %r36, 3; @%p14 bra " P "3_B;\n" \
    RT_HFF_MMQ(P "4", V, ABASE, BBASE, ACC, RT_HFF_KEEP, RT_HFF_KEEP, RT_HFF_KEEP) "  bra " P "_X;\n" \
    RT_HFF_MMQ(P "3", V, ABASE, BBASE, ACC, RT_HFF_KEEP, RT_HFF_KEEP, RT_HFF_DROP) "  bra " P "_X;\n" \
    RT_HFF_MMQ(P "2", V, ABASE, BBASE, ACC, RT_HFF_KEEP, RT_HFF_DROP, RT_HFF_DROP) "  bra " P "_X;\n" \
    RT_HFF_MMQ(P "1", V, ABASE, BBASE, ACC, RT_HFF_DROP, RT_HFF_DROP, RT_HFF_DROP) \
    P "_X:\n"

/* One output-tile row: ACC[I0..I3] += W[jj] * VR[4jj + c] over jj = 0..3. */
#define RT_HFF_PVR(ACC, I0, I1, I2, I3, W, VR) \
    RT_HFF_FM4(ACC, I0, I1, I2, I3, W "0", VR "0", VR "1", VR "2", VR "3") \
    RT_HFF_FM4(ACC, I0, I1, I2, I3, W "1", VR "4", VR "5", VR "6", VR "7") \
    RT_HFF_FM4(ACC, I0, I1, I2, I3, W "2", VR "8", VR "9", VR "10", VR "11") \
    RT_HFF_FM4(ACC, I0, I1, I2, I3, W "3", VR "12", VR "13", VR "14", VR "15")

/* Loads the four rows j .. j + 3 (one float4 column each) of an R-layout tile at BASE into VR. */
#define RT_HFF_LDV4(V, VR, BASE) \
    "  ld.shared.v4.f32 {" VR "0, " VR "1, " VR "2, " VR "3}, [" BASE "];\n" \
    "  ld.shared.v4.f32 {" VR "4, " VR "5, " VR "6, " VR "7}, [" BASE "+" RT_HFF_C(V, KS) "];\n" \
    "  ld.shared.v4.f32 {" VR "8, " VR "9, " VR "10, " VR "11}, [" BASE "+" RT_HFF_C(V, KS2) "];\n" \
    "  ld.shared.v4.f32 {" VR "12, " VR "13, " VR "14, " VR "15}, [" BASE "+" RT_HFF_C(V, KS3) "];\n"

/* Output-tile row a of a W-like tile at %r55 (row stride TS): load W[a][j .. j + 3], accumulate. */
#define RT_HFF_PVA(ACC, TOFF, I0, I1, I2, I3, W, VR) \
    "  ld.shared.v4.f32 {" W "0, " W "1, " W "2, " W "3}, [%r55+" TOFF "];\n" RT_HFF_PVR(ACC, I0, I1, I2, I3, W, VR)

/* Masked form of RT_HFF_PVA for the steps that cross the causal diagonal: key jj of the step contributes
 * only when %r39 CMP Kjj (Kjj = a - jj). Skipping (rather than multiplying by the masked zero) keeps a
 * non-finite X row of a masked pair out of the sum, like the CPU reference. */
#define RT_HFF_PVM(ACC, TOFF, I0, I1, I2, I3, W, VR, CMP, K0, K1, K2, K3) \
    "  ld.shared.v4.f32 {" W "0, " W "1, " W "2, " W "3}, [%r55+" TOFF "];\n" \
    "  setp." CMP ".s32 %p16, %r39, " K0 ";\n" RT_HFF_PVQ("@%p16 ", ACC, I0, I1, I2, I3, W "0", VR "0", VR "1", VR "2", VR "3") \
    "  setp." CMP ".s32 %p16, %r39, " K1 ";\n" RT_HFF_PVQ("@%p16 ", ACC, I0, I1, I2, I3, W "1", VR "4", VR "5", VR "6", VR "7") \
    "  setp." CMP ".s32 %p16, %r39, " K2 ";\n" RT_HFF_PVQ("@%p16 ", ACC, I0, I1, I2, I3, W "2", VR "8", VR "9", VR "10", VR "11") \
    "  setp." CMP ".s32 %p16, %r39, " K3 ";\n" RT_HFF_PVQ("@%p16 ", ACC, I0, I1, I2, I3, W "3", VR "12", VR "13", VR "14", VR "15")
#define RT_HFF_PVQ(G, ACC, I0, I1, I2, I3, X, Y0, Y1, Y2, Y3) \
    "  " G "fma.rn.f32 " ACC I0 ", " X ", " Y0 ", " ACC I0 "; " G "fma.rn.f32 " ACC I1 ", " X ", " Y1 ", " ACC I1 ";\n" \
    "  " G "fma.rn.f32 " ACC I2 ", " X ", " Y2 ", " ACC I2 "; " G "fma.rn.f32 " ACC I3 ", " X ", " Y3 ", " ACC I3 ";\n"

/* All RPT rows of a masked step (row a of the T tile at %r55 + Ta, immediates a .. a - 3). */
#define RT_HFF_PVMALL(ACC, W, VR, CMP, X4, X8, T1, T2, T3, T4, T5, T6, T7) \
    RT_HFF_PVM(ACC, "0", "0", "1", "2", "3", W, VR, CMP, "0", "-1", "-2", "-3") \
    RT_HFF_PVM(ACC, T1, "4", "5", "6", "7", W, VR, CMP, "1", "0", "-1", "-2") \
    X4(RT_HFF_PVM(ACC, T2, "8", "9", "10", "11", W, VR, CMP, "2", "1", "0", "-1") \
       RT_HFF_PVM(ACC, T3, "12", "13", "14", "15", W, VR, CMP, "3", "2", "1", "0")) \
    X8(RT_HFF_PVM(ACC, T4, "16", "17", "18", "19", W, VR, CMP, "4", "3", "2", "1") \
       RT_HFF_PVM(ACC, T5, "20", "21", "22", "23", W, VR, CMP, "5", "4", "3", "2") \
       RT_HFF_PVM(ACC, T6, "24", "25", "26", "27", W, VR, CMP, "6", "5", "4", "3") \
       RT_HFF_PVM(ACC, T7, "28", "29", "30", "31", W, VR, CMP, "7", "6", "5", "4"))

/* ACC[4a + c] += sum over j < %r35 (a multiple of 4) of T[RPT ty' + a][j] * X[j][4 tx' + c]: TBASE / XBASE are
 * this thread's shared addresses of T row RPT ty' and of X row 0, column tx'. Keys [JN, %r35) (JN = %r37, the
 * first key masked for some row of the warp) take the masked steps, with %r38 = RPT ty' + dq. */
#define RT_HFF_PV(P, V, TBASE, XBASE, JN, X4, X8, T1, T2, T3, T4, T5, T6, T7) \
    "  mov.u32 %r55, " TBASE "; mov.u32 %r56, " XBASE "; mov.u32 %r57, 0;\n" \
    P "_J:\n" \
    "  .pragma \"nounroll\";\n" \
    "  setp.ge.s32 %p15, %r57, " JN "; @%p15 bra " P "_M;\n" \
    RT_HFF_LDV4(V, "%v", "%r56") \
    RT_HFF_PVA("%o", "0", "0", "1", "2", "3", "%w", "%v") RT_HFF_PVA("%o", T1, "4", "5", "6", "7", "%w", "%v") \
    X4(RT_HFF_PVA("%o", T2, "8", "9", "10", "11", "%w", "%v") RT_HFF_PVA("%o", T3, "12", "13", "14", "15", "%w", "%v")) \
    X8(RT_HFF_PVA("%o", T4, "16", "17", "18", "19", "%w", "%v") RT_HFF_PVA("%o", T5, "20", "21", "22", "23", "%w", "%v") \
       RT_HFF_PVA("%o", T6, "24", "25", "26", "27", "%w", "%v") RT_HFF_PVA("%o", T7, "28", "29", "30", "31", "%w", "%v")) \
    "  add.u32 %r55, %r55, 16; add.u32 %r56, %r56, " RT_HFF_C(V, KS4) "; add.s32 %r57, %r57, 4; bra " P "_J;\n" \
    P "_M:\n" \
    "  .pragma \"nounroll\";\n" \
    "  setp.ge.s32 %p15, %r57, %r35; @%p15 bra " P "_X;\n" \
    RT_HFF_LDV4(V, "%v", "%r56") "  sub.s32 %r39, %r57, %r38;\n" \
    RT_HFF_PVMALL("%o", "%w", "%v", "le", X4, X8, T1, T2, T3, T4, T5, T6, T7) \
    "  add.u32 %r55, %r55, 16; add.u32 %r56, %r56, " RT_HFF_C(V, KS4) "; add.s32 %r57, %r57, 4; bra " P "_M;\n" \
    P "_X:\n"

/* Zeroes ACC[0 .. 4 RPT). */
#define RT_HFF_Z4(ACC, I0, I1, I2, I3) \
    "  mov.f32 " ACC I0 ", 0f00000000; mov.f32 " ACC I1 ", 0f00000000; mov.f32 " ACC I2 ", 0f00000000; mov.f32 " ACC I3 ", 0f00000000;\n"
#define RT_HFF_ZACC(ACC, X4, X8) \
    RT_HFF_Z4(ACC, "0", "1", "2", "3") RT_HFF_Z4(ACC, "4", "5", "6", "7") \
    X4(RT_HFF_Z4(ACC, "8", "9", "10", "11") RT_HFF_Z4(ACC, "12", "13", "14", "15")) \
    X8(RT_HFF_Z4(ACC, "16", "17", "18", "19") RT_HFF_Z4(ACC, "20", "21", "22", "23") \
       RT_HFF_Z4(ACC, "24", "25", "26", "27") RT_HFF_Z4(ACC, "28", "29", "30", "31"))

/* SiLU(S) = s * sig(s) into OUT, sig = 1 / (1 + 2^(-s log2 e)) (%f23), with the reference special cases
 * (s < -87: 0; s > 87 gives s and NaN propagates through sig); with DOUT also SiLU'(s) =
 * sig * (1 + s * (1 - sig)) (s > 87: 1, s < -87: 0). */
#define RT_HFF_SIG(S) \
    "  mul.rn.f32 %f20, " S ", 0fBFB8AA3B; ex2.approx.ftz.f32 %f20, %f20; add.rn.f32 %f20, %f20, 0f3F800000;\n" \
    "  rcp.approx.ftz.f32 %f23, %f20;\n"
#define RT_HFF_SILU(S, OUT) \
    RT_HFF_SIG(S) "  mul.rn.f32 " OUT ", " S ", %f23; setp.lt.f32 %p21, " S ", 0fC2AE0000; @%p21 mov.f32 " OUT ", 0f00000000;\n"
#define RT_HFF_SILU2(S, OUT, DOUT) \
    RT_HFF_SIG(S) "  mul.rn.f32 " OUT ", " S ", %f23; sub.rn.f32 %f27, 0f3F800000, %f23;\n" \
    "  fma.rn.f32 %f27, " S ", %f27, 0f3F800000; mul.rn.f32 " DOUT ", %f23, %f27;\n" \
    "  setp.gt.f32 %p21, " S ", 0f42AE0000; @%p21 mov.f32 " DOUT ", 0f3F800000;\n" \
    "  setp.lt.f32 %p21, " S ", 0fC2AE0000; @%p21 mov.f32 " OUT ", 0f00000000; @%p21 mov.f32 " DOUT ", 0f00000000;\n"

/* bf16 operand rounding of X in place (kept by XB in the bf16 epilogues). */
#define RT_HFF_RBF(X, XB) XB("  cvt.rn.bf16.f32 %h0, " X "; mov.b32 %r62, {%h2, %h0}; mov.b32 " X ", %r62;\n")

/* Epilogue variants: every per-element epilogue is instantiated per mode and selected once per tile, so
 * the common path carries no per-element bias, bf16 or causal work. XC keeps the causal check (only the
 * tiles crossing the diagonal), XR the rel-bias add, XD the dense-bias add, XB the bf16 rounding. */

/* Validity of element (a, b) of an S block: %p36 = row PA and key PB (and with XC the causal test
 * %r61 >= CI). */
#define RT_HFF_VAL(PA, PB, CI, XC) \
    "  and.pred %p36, " PA ", " PB ";\n" XC("  setp.ge.s32 %p37, %r61, " CI "; and.pred %p36, %p36, %p37;\n")

/* Bias prefetch of element (a, b) into QR (0 when masked): the rel bias [%rd49 + RI] (XR) or the dense
 * bias [DR + DI] (XD). All of a tile's prefetches are issued before its first SiLU, so the global loads
 * overlap. */
#define RT_HFF_BL(PA, PB, CI, RI, DR, DI, QR, XC, XR, XD) \
    XR(RT_HFF_VAL(PA, PB, CI, XC) "  mov.f32 " QR ", 0f00000000; @%p36 ld.global.nc.f32 " QR ", [%rd49+" RI "];\n") \
    XD(RT_HFF_VAL(PA, PB, CI, XC) "  mov.f32 " QR ", 0f00000000; @%p36 ld.global.nc.f32 " QR ", [" DR "+" DI "];\n")

/* Element (a, b) of an S block: %p36 = valid, %f24 = scale * acc (+ the prefetched bias QR). */
#define RT_HFF_SV(S, PA, PB, CI, QR, XC, XR, XD) \
    RT_HFF_VAL(PA, PB, CI, XC) "  mul.rn.f32 %f24, " S ", %f0;\n" \
    XR("  add.rn.f32 %f24, %f24, " QR ";\n") XD("  add.rn.f32 %f24, %f24, " QR ";\n")

/* Forward element: W = SiLU(s) * norm (bf16-rounded), 0 when masked, stored at [%r63 + WO]. */
#define RT_HFF_EF(S, PA, PB, CI, QR, WO, XC, XR, XD, XB) \
    RT_HFF_SV(S, PA, PB, CI, QR, XC, XR, XD) RT_HFF_SILU("%f24", "%f26") "  mul.rn.f32 %f26, %f26, %f1;\n" \
    RT_HFF_RBF("%f26", XB) "  selp.f32 %f26, %f26, 0f00000000, %p36; st.shared.f32 [%r63+" WO "], %f26;\n"

/* The four forward elements (rows a = 0..3) of key block b: accumulators S0..S3 (= ACC[4a + b]), key
 * predicate PB, causal immediates C0..C3 = 16b - a, rel offsets R0..R3 = 4a - 64b + 192, dense offset
 * DI = 64b, W offsets W0..W3 = 272a + 64b. */
#define RT_HFF_EFB(S0, S1, S2, S3, PB, C0, C1, C2, C3, R0, R1, R2, R3, DI, W0, W1, W2, W3, XC, XR, XD, XB) \
    RT_HFF_EF("%s" S0, "%p24", PB, C0, "%q" S0, W0, XC, XR, XD, XB) RT_HFF_EF("%s" S1, "%p25", PB, C1, "%q" S1, W1, XC, XR, XD, XB) \
    RT_HFF_EF("%s" S2, "%p26", PB, C2, "%q" S2, W2, XC, XR, XD, XB) RT_HFF_EF("%s" S3, "%p27", PB, C3, "%q" S3, W3, XC, XR, XD, XB)

/* Bias prefetches of the 16 elements of a query-major S block into %q0..15 (index 4a + b). */
#define RT_HFF_BLB(B, PB, C0, C1, C2, C3, R0, R1, R2, R3, DI, XC, XR, XD) \
    RT_HFF_BL("%p24", PB, C0, R0, "%rd50", DI, "%q" #B, XC, XR, XD) \
    RT_HFF_BL("%p25", PB, C1, R1, "%rd51", DI, "%q" RT_HFF_I4(B), XC, XR, XD) \
    RT_HFF_BL("%p26", PB, C2, R2, "%rd52", DI, "%q" RT_HFF_I8(B), XC, XR, XD) \
    RT_HFF_BL("%p27", PB, C3, R3, "%rd53", DI, "%q" RT_HFF_I12(B), XC, XR, XD)
#define RT_HFF_BLQ(XC, XR, XD) \
    RT_HFF_BLB(0, "%p28", "0", "-1", "-2", "-3", "192", "196", "200", "204", "0", XC, XR, XD) \
    RT_HFF_BLB(1, "%p29", "16", "15", "14", "13", "128", "132", "136", "140", "64", XC, XR, XD) \
    RT_HFF_BLB(2, "%p30", "32", "31", "30", "29", "64", "68", "72", "76", "128", XC, XR, XD) \
    RT_HFF_BLB(3, "%p31", "48", "47", "46", "45", "0", "4", "8", "12", "192", XC, XR, XD)

/* Forward epilogue (one mode) over the warp's %r36 live key blocks (W columns past them are never read). */
#define RT_HFF_EFALL(P, XC, XR, XD, XB) \
    P ":\n" \
    RT_HFF_BLQ(XC, XR, XD) \
    RT_HFF_EFB("0", "4", "8", "12", "%p28", "0", "-1", "-2", "-3", "192", "196", "200", "204", "0", \
               "0", "272", "544", "816", XC, XR, XD, XB) \
    "  setp.lt.s32 %p14, %r36, 2; @%p14 bra FWE_X;\n" \
    RT_HFF_EFB("1", "5", "9", "13", "%p29", "16", "15", "14", "13", "128", "132", "136", "140", "64", \
               "64", "336", "608", "880", XC, XR, XD, XB) \
    "  setp.lt.s32 %p14, %r36, 3; @%p14 bra FWE_X;\n" \
    RT_HFF_EFB("2", "6", "10", "14", "%p30", "32", "31", "30", "29", "64", "68", "72", "76", "128", \
               "128", "400", "672", "944", XC, XR, XD, XB) \
    "  setp.lt.s32 %p14, %r36, 4; @%p14 bra FWE_X;\n" \
    RT_HFF_EFB("3", "7", "11", "15", "%p31", "48", "47", "46", "45", "0", "4", "8", "12", "192", \
               "192", "464", "736", "1008", XC, XR, XD, XB) \
    "  bra FWE_X;\n"

/* Mode dispatch: P "C" when %p46 (a tile crossing the diagonal) else P "N", then by bias (%p5 rel, %p6
 * dense) and bf16 (%p1); each variant body is MAC(label, XC, XR, XD, XB) and ends at its exit label. */
#define RT_HFF_DISP(P, MAC) \
    "  @%p46 bra " P "C;\n" \
    "  @%p6 bra " P "ND; @%p5 bra " P "NR; @%p1 bra " P "NNB;\n" \
    MAC(P "NN", RT_HFF_DROP, RT_HFF_DROP, RT_HFF_DROP, RT_HFF_DROP) \
    MAC(P "NNB", RT_HFF_DROP, RT_HFF_DROP, RT_HFF_DROP, RT_HFF_KEEP) \
    P "NR: @%p1 bra " P "NRB;\n" \
    MAC(P "NRF", RT_HFF_DROP, RT_HFF_KEEP, RT_HFF_DROP, RT_HFF_DROP) \
    MAC(P "NRB", RT_HFF_DROP, RT_HFF_KEEP, RT_HFF_DROP, RT_HFF_KEEP) \
    MAC(P "ND", RT_HFF_DROP, RT_HFF_DROP, RT_HFF_KEEP, RT_HFF_DROP) \
    P "C: @%p6 bra " P "CD; @%p5 bra " P "CR; @%p1 bra " P "CNB;\n" \
    MAC(P "CN", RT_HFF_KEEP, RT_HFF_DROP, RT_HFF_DROP, RT_HFF_DROP) \
    MAC(P "CNB", RT_HFF_KEEP, RT_HFF_DROP, RT_HFF_DROP, RT_HFF_KEEP) \
    P "CR: @%p1 bra " P "CRB;\n" \
    MAC(P "CRF", RT_HFF_KEEP, RT_HFF_KEEP, RT_HFF_DROP, RT_HFF_DROP) \
    MAC(P "CRB", RT_HFF_KEEP, RT_HFF_KEEP, RT_HFF_DROP, RT_HFF_KEEP) \
    MAC(P "CD", RT_HFF_KEEP, RT_HFF_DROP, RT_HFF_KEEP, RT_HFF_DROP)

/* Stores output-tile row %r66 + A (columns 4 tx' .. 4 tx' + 3 < D) of O0..O3 into BASE: f32 when F32 (bwd
 * gradients, or %p1 clear), else bf16; 128-bit / 64-bit stores when D % 4 == 0 (%p19). */
#define RT_HFF_STO(P, A, BASE, O0, O1, O2, O3, BFP) \
    "  add.s32 %r67, %r66, " A "; setp.lt.s32 %p16, %r67, %r17; shl.b32 %r64, %r28, 2; setp.lt.s32 %p17, %r64, %r1;\n" \
    "  and.pred %p16, %p16, %p17; @!%p16 bra " P "_d;\n" \
    "  add.s32 %r65, %r16, %r67; mul.wide.s32 %rd44, %r65, %r18; add.s64 %rd44, %rd44, %rd14; cvt.u64.u32 %rd45, %r64;\n" \
    "  add.s64 %rd44, %rd44, %rd45;\n" \
    "  @" BFP " bra " P "_b;\n" \
    "  shl.b64 %rd44, %rd44, 2; add.s64 %rd44, " BASE ", %rd44;\n" \
    "  @!%p19 bra " P "_fs; st.global.v4.f32 [%rd44], {" O0 ", " O1 ", " O2 ", " O3 "}; bra " P "_d;\n" \
    P "_fs:\n" \
    "  st.global.f32 [%rd44], " O0 "; add.s32 %r68, %r64, 1; setp.lt.s32 %p17, %r68, %r1; @%p17 st.global.f32 [%rd44+4], " O1 ";\n" \
    "  add.s32 %r68, %r64, 2; setp.lt.s32 %p17, %r68, %r1; @%p17 st.global.f32 [%rd44+8], " O2 ";\n" \
    "  add.s32 %r68, %r64, 3; setp.lt.s32 %p17, %r68, %r1; @%p17 st.global.f32 [%rd44+12], " O3 ";\n" \
    "  bra " P "_d;\n" \
    P "_b:\n" \
    "  shl.b64 %rd44, %rd44, 1; add.s64 %rd44, " BASE ", %rd44;\n" \
    "  cvt.rn.bf16.f32 %h0, " O0 "; cvt.rn.bf16.f32 %h1, " O1 "; mov.b32 %r68, {%h0, %h1};\n" \
    "  cvt.rn.bf16.f32 %h0, " O2 "; cvt.rn.bf16.f32 %h3, " O3 "; mov.b32 %r69, {%h0, %h3};\n" \
    "  @!%p19 bra " P "_bs; st.global.v2.b32 [%rd44], {%r68, %r69}; bra " P "_d;\n" \
    P "_bs:\n" \
    "  cvt.rn.bf16.f32 %h0, " O0 "; st.global.b16 [%rd44], %h0;\n" \
    "  add.s32 %r68, %r64, 1; setp.lt.s32 %p17, %r68, %r1; cvt.rn.bf16.f32 %h0, " O1 "; @%p17 st.global.b16 [%rd44+2], %h0;\n" \
    "  add.s32 %r68, %r64, 2; setp.lt.s32 %p17, %r68, %r1; cvt.rn.bf16.f32 %h0, " O2 "; @%p17 st.global.b16 [%rd44+4], %h0;\n" \
    "  add.s32 %r68, %r64, 3; setp.lt.s32 %p17, %r68, %r1; cvt.rn.bf16.f32 %h0, " O3 "; @%p17 st.global.b16 [%rd44+6], %h0;\n" \
    P "_d:\n"

/* Stores the thread's RPT output rows of ACC (row a = ACC[4a .. 4a + 3]) through RT_HFF_STO. */
#define RT_HFF_STALL(P, BASE, ACC, BFP, X4, X8) \
    RT_HFF_STO(P "0", "0", BASE, ACC "0", ACC "1", ACC "2", ACC "3", BFP) \
    RT_HFF_STO(P "1", "1", BASE, ACC "4", ACC "5", ACC "6", ACC "7", BFP) \
    X4(RT_HFF_STO(P "2", "2", BASE, ACC "8", ACC "9", ACC "10", ACC "11", BFP) \
       RT_HFF_STO(P "3", "3", BASE, ACC "12", ACC "13", ACC "14", ACC "15", BFP)) \
    X8(RT_HFF_STO(P "4", "4", BASE, ACC "16", ACC "17", ACC "18", ACC "19", BFP) \
       RT_HFF_STO(P "5", "5", BASE, ACC "20", ACC "21", ACC "22", ACC "23", BFP) \
       RT_HFF_STO(P "6", "6", BASE, ACC "24", ACC "25", ACC "26", ACC "27", BFP) \
       RT_HFF_STO(P "7", "7", BASE, ACC "28", ACC "29", ACC "30", ACC "31", BFP))

/* Query-tile setup shared by the forward and dQ kernels: S-block row predicates %p24..27 for rows
 * q0 + 4ty + a (%r82 = q0 + 4ty). */
#define RT_HFF_QROWS \
    "  add.s32 %r82, %r30, %r74; setp.lt.s32 %p24, %r82, %r17; add.s32 %r83, %r82, 1; setp.lt.s32 %p25, %r83, %r17;\n" \
    "  add.s32 %r83, %r82, 2; setp.lt.s32 %p26, %r83, %r17; add.s32 %r83, %r82, 3; setp.lt.s32 %p27, %r83, %r17;\n"

/* Key-tile epilogue setup (query-major blocks): key predicates %p28..31 for k0 + tx + 16b, %r86 = dq = q0 - k0,
 * %r61 = dq - (tx - 4ty), the rel-bias base %rd49 and the dense-bias row pointers %rd50..53 (rows q0 + 4ty + a). */
#define RT_HFF_KCOLS \
    "  add.s32 %r84, %r32, %r26; setp.lt.s32 %p28, %r84, %r17; add.s32 %r85, %r84, 16; setp.lt.s32 %p29, %r85, %r17;\n" \
    "  add.s32 %r85, %r84, 32; setp.lt.s32 %p30, %r85, %r17; add.s32 %r85, %r84, 48; setp.lt.s32 %p31, %r85, %r17;\n" \
    "  sub.s32 %r86, %r30, %r32; sub.s32 %r61, %r86, %r75;\n" \
    "  add.s32 %r87, %r61, %r2; sub.s32 %r87, %r87, 1; mul.wide.s32 %rd46, %r87, 4; add.s64 %rd49, %rd15, %rd46;\n" \
    "  sub.s64 %rd49, %rd49, 192;\n" \
    "  mul.wide.s32 %rd46, %r82, %r2; cvt.s64.s32 %rd47, %r84; add.s64 %rd46, %rd46, %rd47; shl.b64 %rd46, %rd46, 2;\n" \
    "  add.s64 %rd50, %rd15, %rd46; mul.wide.s32 %rd47, %r2, 4; add.s64 %rd51, %rd50, %rd47; add.s64 %rd52, %rd51, %rd47;\n" \
    "  add.s64 %rd53, %rd52, %rd47;\n"

/* Live keys of the warp's rows 8w .. 8w + 7 in this key tile: %r35 = min(64, kend - k0), for causal at
 * most dq + 8w + 8, 0 when the warp's rows start at or past L; %r36 = live 16-key blocks, %r35 rounded
 * up to 4 (the extra W entries are masked zeros, their X rows zero-filled); %r37 = first key masked for
 * row 8w (causal: dq + 8w), %r38 = RPT ty' + dq for the masked steps. */
#define RT_HFF_JN(V) \
    "  sub.s32 %r35, %r33, %r32; min.s32 %r35, %r35, 64; shl.b32 %r88, %r29, 3; add.s32 %r89, %r88, %r86;\n" \
    "  add.s32 %r89, %r89, 8; @%p3 min.s32 %r35, %r35, %r89; add.s32 %r89, %r30, %r88; setp.ge.s32 %p14, %r89, %r17;\n" \
    "  @%p14 mov.u32 %r35, 0; max.s32 %r35, %r35, 0; add.s32 %r36, %r35, 15; shr.s32 %r36, %r36, 4;\n" \
    "  add.s32 %r35, %r35, 3; and.b32 %r35, %r35, 0xfffffffc; add.s32 %r37, %r88, %r86; @!%p3 mov.u32 %r37, %r35;\n" \
    "  min.s32 %r37, %r37, %r35; shl.b32 %r38, %r27, " RT_HFF_C(V, RSH) "; add.s32 %r38, %r38, %r86;\n"

/* 1. alien_hstu_ff_fwd_rN: O[i] = sum_j SiLU(scale q_i . k_j + bias) * norm * v_j over valid keys. Shared:
 *    Q at 0, K at TILE, V at 2 TILE, W (64 x 68 floats) at 3 TILE. */
#define RT_HFF_FWD(NAME, V, X4, X8, MINB) \
    RT_HFF_HEAD(NAME, MINB) \
    "  @%p7 bra FW_END;\n" \
    RT_HFF_NORM_BIAS RT_HFF_COORDS(V) \
    "  shl.b32 %r74, %r25, 2; sub.s32 %r75, %r26, %r74; mad.lo.u32 %r70, %r74, " RT_HFF_C(V, KS) ", %r24;\n" \
    "  add.u32 %r76, %r24, " RT_HFF_C(V, TILE) "; mad.lo.u32 %r71, %r26, " RT_HFF_C(V, KS) ", %r76;\n" \
    "  add.u32 %r77, %r76, " RT_HFF_C(V, TILE) "; shl.b32 %r78, %r28, 4; add.u32 %r73, %r77, %r78;\n" \
    "  add.u32 %r79, %r77, " RT_HFF_C(V, TILE) "; shl.b32 %r80, %r27, " RT_HFF_C(V, RSH) "; mad.lo.u32 %r72, %r80, 272, %r79;\n" \
    "  mad.lo.u32 %r63, %r74, 272, %r79; shl.b32 %r81, %r26, 2; add.u32 %r63, %r63, %r81;\n" \
    "  mov.u32 %r30, %ctaid.x; shl.b32 %r30, %r30, 6; mov.u32 %r34, %nctaid.x; shl.b32 %r34, %r34, 6;\n" \
    "FW_QT:\n" \
    "  setp.ge.s32 %p8, %r30, %r17; @%p8 bra FW_END;\n" \
    "  bar.sync 0;\n" \
    "  mov.u32 %r32, 0;\n" \
    RT_HFF_LOAD2C("FWQ", V, EQ, 64, "%r30", "%rd0", "%r24", RT_HFF_DROP, "", "", "%r32", "%rd1", "%r76", "%rd2", "%r77") \
    RT_HFF_QROWS RT_HFF_ZACC("%o", X4, X8) \
    "  add.s32 %r33, %r30, 64; min.s32 %r33, %r33, %r17; selp.b32 %r33, %r33, %r17, %p3;\n" \
    "FW_KT:\n" \
    "  setp.ge.s32 %p8, %r32, %r33; @%p8 bra FW_ST;\n" \
    "  setp.eq.s32 %p8, %r32, 0; @%p8 bra FW_K0;\n" \
    "  bar.sync 0;\n" \
    RT_HFF_LOAD("FWK", V, 64, "%r32", "%rd1", "%r76", RT_HFF_KEEP, "%rd2", "%r77") \
    "FW_K0:\n" \
    "  bar.sync 0;\n" \
    "  sub.s32 %r86, %r30, %r32;\n" RT_HFF_JN(V) \
    "  setp.eq.s32 %p14, %r36, 0; @%p14 bra FW_KN;\n" \
    RT_HFF_MMN("FWM", V, "%r70", "%r71", "%s") \
    RT_HFF_KCOLS "  setp.eq.s32 %p46, %r86, 0; and.pred %p46, %p46, %p3;\n" RT_HFF_DISP("FWE", RT_HFF_EFALL) \
    "FWE_X:\n" \
    "  bar.warp.sync 0xffffffff;\n" \
    RT_HFF_PV("FWP", V, "%r72", "%r73", "%r37", X4, X8, "272", "544", "816", "1088", "1360", "1632", "1904") \
    "FW_KN:\n" \
    "  add.s32 %r32, %r32, 64; bra FW_KT;\n" \
    "FW_ST:\n" \
    "  shl.b32 %r80, %r27, " RT_HFF_C(V, RSH) "; add.s32 %r66, %r30, %r80;\n" \
    RT_HFF_STALL("FWS", "%rd5", "%o", "%p1", X4, X8) \
    "  add.s32 %r30, %r30, %r34; bra FW_QT;\n" \
    "FW_END: ret;\n" \
    "}\n\n"

/* Complement of a variant selector. */
#define RT_HFF_NOT(X) RT_HFF_NOT_##X
#define RT_HFF_NOT_RT_HFF_KEEP RT_HFF_DROP
#define RT_HFF_NOT_RT_HFF_DROP RT_HFF_KEEP

/* SiLU'(S) only (see RT_HFF_SILU2). */
#define RT_HFF_SILUD(S, DOUT) \
    RT_HFF_SIG(S) "  sub.rn.f32 %f27, 0f3F800000, %f23; fma.rn.f32 %f27, " S ", %f27, 0f3F800000;\n" \
    "  mul.rn.f32 " DOUT ", %f23, %f27; setp.gt.f32 %p21, " S ", 0f42AE0000; @%p21 mov.f32 " DOUT ", 0f3F800000;\n" \
    "  setp.lt.f32 %p21, " S ", 0fC2AE0000; @%p21 mov.f32 " DOUT ", 0f00000000;\n"

/* dQ-pass element: dS_raw = dW * norm * SiLU'(s), dS = dS_raw * scale (bf16-rounded), both 0 when masked.
 * Shared [%r63 + WO] gets dS_raw for a rel bias (XR: summed per diagonal, then rewritten) or dS; G keeps dS.
 * A dense bias gradient goes straight to its slice (XDD: [DR + %rd58 + DI]) or to the (b, h) tile
 * partial (XS: [%rd61 + SI]). */
#define RT_HFF_EQ(S, G, PA, PB, CI, QR, DR, DI, WO, SI, XC, XR, XD, XB, XS, XDD) \
    RT_HFF_SV(S, PA, PB, CI, QR, XC, XR, XD) RT_HFF_SILUD("%f24", "%f28") \
    "  mul.rn.f32 %f29, " G ", %f1; mul.rn.f32 %f29, %f29, %f28; mul.rn.f32 %f30, %f29, %f0;\n" RT_HFF_RBF("%f30", XB) \
    "  selp.f32 %f30, %f30, 0f00000000, %p36; mov.f32 " G ", %f30;\n" \
    XR("  selp.f32 %f29, %f29, 0f00000000, %p36; st.shared.f32 [%r63+" WO "], %f29;\n") \
    RT_HFF_NOT(XR)("  st.shared.f32 [%r63+" WO "], %f30;\n") \
    XDD("  @%p36 add.s64 %rd59, " DR ", %rd58; @%p36 st.global.f32 [%rd59+" DI "], %f29;\n") \
    XS("  @%p36 st.global.f32 [%rd61+" SI "], %f29;\n")

/* The four dQ-pass elements (rows a = 0..3) of key block b (see RT_HFF_EFB; SI = 256a + 64b). */
#define RT_HFF_EQB(B, PB, C0, C1, C2, C3, R0, R1, R2, R3, DI, W0, W1, W2, W3, S0, S1, S2, S3, XC, XR, XD, XB, XS, XDD) \
    RT_HFF_EQ("%s" #B, "%g" #B, "%p24", PB, C0, "%q" #B, "%rd50", DI, W0, S0, XC, XR, XD, XB, XS, XDD) \
    RT_HFF_EQ("%s" RT_HFF_I4(B), "%g" RT_HFF_I4(B), "%p25", PB, C1, "%q" RT_HFF_I4(B), "%rd51", DI, W1, S1, XC, XR, XD, XB, \
              XS, XDD) \
    RT_HFF_EQ("%s" RT_HFF_I8(B), "%g" RT_HFF_I8(B), "%p26", PB, C2, "%q" RT_HFF_I8(B), "%rd52", DI, W2, S2, XC, XR, XD, XB, \
              XS, XDD) \
    RT_HFF_EQ("%s" RT_HFF_I12(B), "%g" RT_HFF_I12(B), "%p27", PB, C3, "%q" RT_HFF_I12(B), "%rd53", DI, W3, S3, XC, XR, XD, \
              XB, XS, XDD)
#define RT_HFF_I4(B) RT_HFF_I4_##B
#define RT_HFF_I8(B) RT_HFF_I8_##B
#define RT_HFF_I12(B) RT_HFF_I12_##B
#define RT_HFF_I4_0 "4"
#define RT_HFF_I4_1 "5"
#define RT_HFF_I4_2 "6"
#define RT_HFF_I4_3 "7"
#define RT_HFF_I8_0 "8"
#define RT_HFF_I8_1 "9"
#define RT_HFF_I8_2 "10"
#define RT_HFF_I8_3 "11"
#define RT_HFF_I12_0 "12"
#define RT_HFF_I12_1 "13"
#define RT_HFF_I12_2 "14"
#define RT_HFF_I12_3 "15"

/* dQ-pass epilogue (one mode) over the warp's live key blocks. */
#define RT_HFF_EQALL(P, XC, XR, XD, XB, XS, XDD) \
    P ":\n" RT_HFF_BLQ(XC, XR, XD) \
    RT_HFF_EQB(0, "%p28", "0", "-1", "-2", "-3", "192", "196", "200", "204", "0", "0", "272", "544", "816", \
               "0", "256", "512", "768", XC, XR, XD, XB, XS, XDD) \
    "  setp.lt.s32 %p14, %r36, 2; @%p14 bra DQE_X;\n" \
    RT_HFF_EQB(1, "%p29", "16", "15", "14", "13", "128", "132", "136", "140", "64", "64", "336", "608", "880", \
               "64", "320", "576", "832", XC, XR, XD, XB, XS, XDD) \
    "  setp.lt.s32 %p14, %r36, 3; @%p14 bra DQE_X;\n" \
    RT_HFF_EQB(2, "%p30", "32", "31", "30", "29", "64", "68", "72", "76", "128", "128", "400", "672", "944", \
               "128", "384", "640", "896", XC, XR, XD, XB, XS, XDD) \
    "  setp.lt.s32 %p14, %r36, 4; @%p14 bra DQE_X;\n" \
    RT_HFF_EQB(3, "%p31", "48", "47", "46", "45", "0", "4", "8", "12", "192", "192", "464", "736", "1008", \
               "192", "448", "704", "960", XC, XR, XD, XB, XS, XDD) \
    "  bra DQE_X;\n"

/* dQ-pass mode body for RT_HFF_DISP: a dense bias splits into the tile-partial (scratch) and the direct
 * per-(b, h) slice (%p40) variants. */
#define RT_HFF_EQM(P, XC, XR, XD, XB) \
    P ":\n" XD("  @%p40 bra " P "d;\n") \
    RT_HFF_EQALL(P "s", XC, XR, XD, XB, XD, RT_HFF_DROP) \
    XD(RT_HFF_EQALL(P "d", XC, XR, XD, XB, RT_HFF_DROP, RT_HFF_KEEP))

/* Rewrites the warp's live dS entries from G (after the rel-bias diagonal pass read dS_raw). */
#define RT_HFF_RW4(B, W0, W1, W2, W3) \
    "  st.shared.f32 [%r63+" W0 "], %g" #B "; st.shared.f32 [%r63+" W1 "], %g" RT_HFF_I4(B) ";\n" \
    "  st.shared.f32 [%r63+" W2 "], %g" RT_HFF_I8(B) "; st.shared.f32 [%r63+" W3 "], %g" RT_HFF_I12(B) ";\n"
#define RT_HFF_RWALL \
    "  setp.lt.s32 %p14, %r36, 1; @%p14 bra DQR_X;\n" RT_HFF_RW4(0, "0", "272", "544", "816") \
    "  setp.lt.s32 %p14, %r36, 2; @%p14 bra DQR_X;\n" RT_HFF_RW4(1, "64", "336", "608", "880") \
    "  setp.lt.s32 %p14, %r36, 3; @%p14 bra DQR_X;\n" RT_HFF_RW4(2, "128", "400", "672", "944") \
    "  setp.lt.s32 %p14, %r36, 4; @%p14 bra DQR_X;\n" RT_HFF_RW4(3, "192", "464", "736", "1008") \
    "DQR_X:\n"

/* Rel-bias diagonal pass over the dS_raw tile at %r79 (stride 272): threads 2d and 2d + 1 sum diagonal
 * r - c = d - 63 over rows [0, 32) and [32, 64) (valid entries only, row order), the pair adds
 * lower + upper half and accumulates into the block's diagonal array %r92[dq + r - c + max_S - 1]. */
#define RT_HFF_DIAG \
    "  setp.lt.u32 %p42, %r12, 254; shr.u32 %r93, %r12, 1; and.b32 %r94, %r12, 1; sub.s32 %r95, %r93, 63;\n" \
    "  shl.b32 %r96, %r94, 5; mov.f32 %f32, 0f00000000; mov.u32 %r97, 0;\n" \
    "DG_L:\n" \
    "  .pragma \"nounroll\";\n" \
    "  setp.ge.u32 %p43, %r97, 32; @%p43 bra DG_E;\n" \
    "  add.s32 %r98, %r96, %r97; sub.s32 %r99, %r98, %r95; setp.ge.s32 %p44, %r99, 0; setp.lt.s32 %p45, %r99, 64;\n" \
    "  and.pred %p44, %p44, %p45; and.pred %p44, %p44, %p42; add.s32 %r100, %r30, %r98; setp.lt.s32 %p45, %r100, %r17;\n" \
    "  and.pred %p44, %p44, %p45; add.s32 %r101, %r32, %r99; setp.lt.s32 %p45, %r101, %r17; and.pred %p44, %p44, %p45;\n" \
    "  setp.le.s32 %p45, %r101, %r100; or.pred %p45, %p45, %p38; and.pred %p44, %p44, %p45;\n" \
    "  mad.lo.s32 %r102, %r98, 272, %r79; shl.b32 %r103, %r99, 2; add.s32 %r102, %r102, %r103;\n" \
    "  @%p44 ld.shared.f32 %f33, [%r102]; @%p44 add.rn.f32 %f32, %f32, %f33;\n" \
    "  add.u32 %r97, %r97, 1; bra DG_L;\n" \
    "DG_E:\n" \
    "  shfl.sync.bfly.b32 %f34, %f32, 1, 31, 0xffffffff; add.rn.f32 %f35, %f32, %f34;\n" \
    "  add.s32 %r104, %r86, %r95; add.s32 %r104, %r104, %r2; sub.s32 %r104, %r104, 1;\n" \
    "  setp.eq.u32 %p43, %r94, 0; and.pred %p43, %p43, %p42; setp.ge.s32 %p44, %r104, 0; and.pred %p43, %p43, %p44;\n" \
    "  setp.lt.s32 %p44, %r104, %r22; and.pred %p43, %p43, %p44;\n" \
    "  shl.b32 %r105, %r104, 2; add.u32 %r105, %r105, %r92;\n" \
    "  @%p43 ld.shared.f32 %f36, [%r105]; @%p43 add.rn.f32 %f36, %f36, %f35; @%p43 st.shared.f32 [%r105], %f36;\n"

/* 2. alien_hstu_ff_dq_rN: dQ = dS K over valid keys (f32), plus the bias gradients. Shared: Q at 0, dO at
 *    TILE, K at 2 TILE, V (then dS, stride 272) at 3 TILE, the rel diagonal array (2 max_S - 1 floats)
 *    at 3 TILE + VREG. aux: rel partial rows [(h B + b) gx + x][2 max_S - 1], the dense slices (direct)
 *    or the dense tile partials [(h B + b) ntiles + tile][64][64]. */
#define RT_HFF_DQ(NAME, V, X4, X8, MINB) \
    RT_HFF_HEAD(NAME, MINB) \
    RT_HFF_NORM_BIAS RT_HFF_COORDS(V) \
    "  setp.ne.s32 %p47, %r12, %r12; setp.ne.s32 %p8, %r5, 0; setp.ne.s32 %p9, %r6, 0; and.pred %p8, %p8, %p9;\n" \
    "  and.pred %p40, %p6, %p8; not.pred %p8, %p8; and.pred %p41, %p6, %p8; sub.s64 %rd58, %rd7, %rd4;\n" \
    "  shl.b32 %r74, %r25, 2; sub.s32 %r75, %r26, %r74; mad.lo.u32 %r70, %r74, " RT_HFF_C(V, KS) ", %r24;\n" \
    "  add.u32 %r76, %r24, " RT_HFF_C(V, TILE) "; mad.lo.u32 %r90, %r74, " RT_HFF_C(V, KS) ", %r76;\n" \
    "  add.u32 %r77, %r76, " RT_HFF_C(V, TILE) "; mad.lo.u32 %r71, %r26, " RT_HFF_C(V, KS) ", %r77;\n" \
    "  shl.b32 %r78, %r28, 4; add.u32 %r73, %r77, %r78;\n" \
    "  add.u32 %r79, %r77, " RT_HFF_C(V, TILE) "; mad.lo.u32 %r91, %r26, " RT_HFF_C(V, KS) ", %r79;\n" \
    "  add.u32 %r92, %r79, " RT_HFF_C(V, VREG) "; shl.b32 %r80, %r27, " RT_HFF_C(V, RSH) "; mad.lo.u32 %r72, %r80, 272, %r79;\n" \
    "  mad.lo.u32 %r63, %r74, 272, %r79; shl.b32 %r81, %r26, 2; add.u32 %r63, %r63, %r81;\n" \
    "  @!%p5 bra DQ_Z1; mov.u32 %r40, %r12;\n" \
    "DQ_Z0:\n" \
    "  setp.ge.s32 %p8, %r40, %r22; @%p8 bra DQ_Z1; shl.b32 %r41, %r40, 2; add.u32 %r41, %r41, %r92;\n" \
    "  st.shared.f32 [%r41], 0f00000000; add.u32 %r40, %r40, 256; bra DQ_Z0;\n" \
    "DQ_Z1:\n" \
    "  @%p7 bra DQ_FL;\n" \
    "  mov.u32 %r30, %ctaid.x; shl.b32 %r30, %r30, 6; mov.u32 %r34, %nctaid.x; shl.b32 %r34, %r34, 6;\n" \
    "DQ_QT:\n" \
    "  setp.ge.s32 %p8, %r30, %r17; @%p8 bra DQ_FL;\n" \
    "  bar.sync 0;\n" \
    "  mov.u32 %r32, 0;\n" \
    RT_HFF_LOAD2C("DQQ", V, EQ, 64, "%r30", "%rd0", "%r24", RT_HFF_KEEP, "%rd6", "%r76", "%r32", "%rd1", "%r77", "%rd2", "%r79") \
    RT_HFF_QROWS RT_HFF_ZACC("%o", X4, X8) \
    "  add.s32 %r33, %r30, 64; min.s32 %r33, %r33, %r17; selp.b32 %r33, %r33, %r17, %p3;\n" \
    "DQ_KT:\n" \
    "  setp.ge.s32 %p8, %r32, %r33; @%p8 bra DQ_ST;\n" \
    "  setp.eq.s32 %p8, %r32, 0; @%p8 bra DQ_K0;\n" \
    "  bar.sync 0;\n" \
    RT_HFF_LOAD("DQK", V, 64, "%r32", "%rd1", "%r77", RT_HFF_KEEP, "%rd2", "%r79") \
    "DQ_K0:\n" \
    "  bar.sync 0;\n" \
    "  sub.s32 %r86, %r30, %r32;\n" RT_HFF_JN(V) \
    "  setp.eq.s32 %p14, %r36, 0; @%p14 bra DQ_S1;\n" \
    RT_HFF_MMN("DQM", V, "%r70", "%r71", "%s") RT_HFF_MMN("DQN", V, "%r90", "%r91", "%g") \
    "DQ_S1:\n" \
    "  bar.sync 0;\n" \
    "  setp.eq.s32 %p14, %r36, 0; @%p14 bra DQ_E1;\n" \
    RT_HFF_KCOLS \
    "  shr.s32 %r106, %r30, 6; shr.s32 %r107, %r32, 6; add.s32 %r108, %r106, 1; mul.lo.s32 %r108, %r108, %r106;\n" \
    "  shr.s32 %r108, %r108, 1; mul.lo.s32 %r109, %r106, %r31; selp.b32 %r108, %r108, %r109, %p3; add.s32 %r108, %r108, %r107;\n" \
    "  add.s32 %r109, %r31, 1; mul.lo.s32 %r109, %r109, %r31; shr.s32 %r109, %r109, 1; mul.lo.s32 %r110, %r31, %r31;\n" \
    "  selp.b32 %r109, %r109, %r110, %p3; mov.u32 %r110, %nctaid.z; mul.lo.s32 %r110, %r110, %r13; add.s32 %r110, %r110, %r14;\n" \
    "  mul.wide.s32 %rd61, %r110, %r109; cvt.s64.s32 %rd62, %r108; add.s64 %rd61, %rd61, %rd62; shl.b64 %rd61, %rd61, 14;\n" \
    "  add.s64 %rd61, %rd61, %rd7; shl.b32 %r111, %r74, 6; add.s32 %r111, %r111, %r26; mul.wide.s32 %rd62, %r111, 4;\n" \
    "  add.s64 %rd61, %rd61, %rd62;\n" \
    "  setp.eq.s32 %p46, %r86, 0; and.pred %p46, %p46, %p3;\n" RT_HFF_DISP("DQE", RT_HFF_EQM) \
    "DQE_X:\n" \
    "DQ_E1:\n" \
    "  @!%p5 bra DQ_R1;\n" \
    "  bar.sync 0;\n" RT_HFF_DIAG "  bar.sync 0;\n" \
    "  setp.eq.s32 %p14, %r36, 0; @%p14 bra DQ_R1;\n" RT_HFF_RWALL \
    "DQ_R1:\n" \
    "  bar.warp.sync 0xffffffff;\n" \
    "  setp.eq.s32 %p14, %r36, 0; @%p14 bra DQ_KN;\n" \
    RT_HFF_PV("DQP", V, "%r72", "%r73", "%r37", X4, X8, "272", "544", "816", "1088", "1360", "1632", "1904") \
    "DQ_KN:\n" \
    "  add.s32 %r32, %r32, 64; bra DQ_KT;\n" \
    "DQ_ST:\n" \
    "  shl.b32 %r80, %r27, " RT_HFF_C(V, RSH) "; add.s32 %r66, %r30, %r80;\n" \
    RT_HFF_STALL("DQS", "%rd5", "%o", "%p47", X4, X8) \
    "  add.s32 %r30, %r30, %r34; bra DQ_QT;\n" \
    "DQ_FL:\n" \
    "  @!%p5 bra DQ_END;\n" \
    "  bar.sync 0;\n" \
    "  mov.u32 %r40, %nctaid.z; mul.lo.s32 %r40, %r40, %r13; add.s32 %r40, %r40, %r14; mov.u32 %r41, %nctaid.x;\n" \
    "  mov.u32 %r42, %ctaid.x; mul.wide.s32 %rd40, %r40, %r41; cvt.u64.u32 %rd41, %r42; add.s64 %rd40, %rd40, %rd41;\n" \
    "  cvt.s64.s32 %rd41, %r22; mul.lo.s64 %rd40, %rd40, %rd41; shl.b64 %rd40, %rd40, 2; add.s64 %rd40, %rd40, %rd7;\n" \
    "  mov.u32 %r40, %r12;\n" \
    "DQ_F0:\n" \
    "  setp.ge.s32 %p8, %r40, %r22; @%p8 bra DQ_END; shl.b32 %r41, %r40, 2; add.u32 %r42, %r41, %r92;\n" \
    "  ld.shared.f32 %f2, [%r42]; mul.wide.u32 %rd41, %r41, 1; add.s64 %rd41, %rd41, %rd40; st.global.f32 [%rd41], %f2;\n" \
    "  add.u32 %r40, %r40, 256; bra DQ_F0;\n" \
    "DQ_END: ret;\n" \
    "}\n\n"

/* Key-major S^T block (keys 4ty + a broadcast from A, queries tx + 16b strided from B) for the live
 * query blocks X0 (b = 0) / X1 (b = 1): ACC[4a + b]. */
#define RT_HFF_MMK(P, V, ABASE, BBASE, ACC, X0, X1) \
    P "_B:\n" \
    "  mov.u32 %r52, " ABASE "; mov.u32 %r53, " BBASE "; mov.u32 %r54, 0;\n" \
    P "_D:\n" \
    "  .pragma \"nounroll\";\n" \
    "  setp.ge.s32 %p14, %r54, %r15; @%p14 bra " P "_E;\n" \
    "  ld.shared.v4.f32 {%q0, %q1, %q2, %q3}, [%r52]; ld.shared.v4.f32 {%q4, %q5, %q6, %q7}, [%r52+" RT_HFF_C(V, KS) "];\n" \
    "  ld.shared.v4.f32 {%q8, %q9, %q10, %q11}, [%r52+" RT_HFF_C(V, KS2) "];\n" \
    "  ld.shared.v4.f32 {%q12, %q13, %q14, %q15}, [%r52+" RT_HFF_C(V, KS3) "];\n" \
    X0(RT_HFF_MMB(ACC, "0", "4", "8", "12", "0")) \
    X1(RT_HFF_MMB(ACC, "1", "5", "9", "13", RT_HFF_C(V, KB1))) \
    "  add.u32 %r52, %r52, 16; add.u32 %r53, %r53, 16; add.s32 %r54, %r54, 1; bra " P "_D;\n" \
    P "_E:\n"

/* The S^T block over the warp's live query-block mask %r36 (1: b = 0, 2: b = 1, 3: both). */
#define RT_HFF_MMKN(P, V, ABASE, BBASE, ACC) \
    RT_HFF_Z16(ACC) \
    "  setp.eq.s32 %p14, %r36, 1; @%p14 bra " P "1_B;\n" \
    "  setp.eq.s32 %p14, %r36, 2; @%p14 bra " P "2_B;\n" \
    RT_HFF_MMK(P "3", V, ABASE, BBASE, ACC, RT_HFF_KEEP, RT_HFF_KEEP) "  bra " P "_X;\n" \
    RT_HFF_MMK(P "2", V, ABASE, BBASE, ACC, RT_HFF_DROP, RT_HFF_KEEP) "  bra " P "_X;\n" \
    RT_HFF_MMK(P "1", V, ABASE, BBASE, ACC, RT_HFF_KEEP, RT_HFF_DROP) \
    P "_X:\n"

/* dK / dV-pass element (key a, query b): W^T = SiLU(s) * norm and dS^T = dW * norm * SiLU'(s) * scale (both
 * bf16-rounded, 0 when masked) into the W^T tile [%r63 + WO] and the dS^T tile [%r63 + WO2]. */
#define RT_HFF_EK(S, G, PA, PB, CI, QR, WO, WO2, XC, XR, XD, XB) \
    RT_HFF_SV(S, PA, PB, CI, QR, XC, XR, XD) RT_HFF_SILU2("%f24", "%f26", "%f28") \
    "  mul.rn.f32 %f26, %f26, %f1;\n" RT_HFF_RBF("%f26", XB) \
    "  mul.rn.f32 %f29, " G ", %f1; mul.rn.f32 %f29, %f29, %f28; mul.rn.f32 %f30, %f29, %f0;\n" RT_HFF_RBF("%f30", XB) \
    "  selp.f32 %f26, %f26, 0f00000000, %p36; selp.f32 %f30, %f30, 0f00000000, %p36;\n" \
    "  st.shared.f32 [%r63+" WO "], %f26; st.shared.f32 [%r63+" WO2 "], %f30;\n"

/* dK / dV-pass epilogue (one mode): query block 0 then 1 of the live mask %r36 (keys a = 0..3: rows %p24..27;
 * rel offsets 4(16b - a) + 12; dense offsets 4a on the query row pointer %rd50 / %rd51). */
#define RT_HFF_EKALL(P, XC, XR, XD, XB) \
    P ":\n" \
    RT_HFF_BL("%p24", "%p28", "0", "12", "%rd50", "0", "%q0", XC, XR, XD) \
    RT_HFF_BL("%p25", "%p28", "1", "8", "%rd50", "4", "%q4", XC, XR, XD) \
    RT_HFF_BL("%p26", "%p28", "2", "4", "%rd50", "8", "%q8", XC, XR, XD) \
    RT_HFF_BL("%p27", "%p28", "3", "0", "%rd50", "12", "%q12", XC, XR, XD) \
    RT_HFF_BL("%p24", "%p29", "-16", "76", "%rd51", "0", "%q1", XC, XR, XD) \
    RT_HFF_BL("%p25", "%p29", "-15", "72", "%rd51", "4", "%q5", XC, XR, XD) \
    RT_HFF_BL("%p26", "%p29", "-14", "68", "%rd51", "8", "%q9", XC, XR, XD) \
    RT_HFF_BL("%p27", "%p29", "-13", "64", "%rd51", "12", "%q13", XC, XR, XD) \
    "  and.b32 %r88, %r36, 1; setp.eq.s32 %p14, %r88, 0; @%p14 bra " P "_1;\n" \
    RT_HFF_EK("%s0", "%g0", "%p24", "%p28", "0", "%q0", "0", "9216", XC, XR, XD, XB) \
    RT_HFF_EK("%s4", "%g4", "%p25", "%p28", "1", "%q4", "144", "9360", XC, XR, XD, XB) \
    RT_HFF_EK("%s8", "%g8", "%p26", "%p28", "2", "%q8", "288", "9504", XC, XR, XD, XB) \
    RT_HFF_EK("%s12", "%g12", "%p27", "%p28", "3", "%q12", "432", "9648", XC, XR, XD, XB) \
    P "_1:\n" \
    "  and.b32 %r88, %r36, 2; setp.eq.s32 %p14, %r88, 0; @%p14 bra DKE_X;\n" \
    RT_HFF_EK("%s1", "%g1", "%p24", "%p29", "-16", "%q1", "64", "9280", XC, XR, XD, XB) \
    RT_HFF_EK("%s5", "%g5", "%p25", "%p29", "-15", "%q5", "208", "9424", XC, XR, XD, XB) \
    RT_HFF_EK("%s9", "%g9", "%p26", "%p29", "-14", "%q9", "352", "9568", XC, XR, XD, XB) \
    RT_HFF_EK("%s13", "%g13", "%p27", "%p29", "-13", "%q13", "496", "9712", XC, XR, XD, XB) \
    "  bra DKE_X;\n"

/* Key row a of the dV (or dK) accumulation: ACC[a] += T[a][i .. i + 3] X[i .. i + 3] (T at %r55 + TO). */
#define RT_HFF_PVB_A(ACC, TO, I0, I1, I2, I3, W, VR) \
    "  ld.shared.v4.f32 {" W "0, " W "1, " W "2, " W "3}, [%r55+" TO "];\n" RT_HFF_PVR(ACC, I0, I1, I2, I3, W, VR)

/* ACC += T X over queries [%r57, %r35) of the 32-query tile: T rows (W^T for dV, dS^T for dK) at TBASE and
 * X rows (dO / Q) at XBASE, both offset to the range start. Queries [%r57, %r37) are masked for some key of
 * the warp and take the masked steps (%r38 = k0 - q0 + RPT ty'). */
#define RT_HFF_PVB(P, V, X4, X8, ACC, TBASE, XBASE) \
    "  mov.u32 %r55, " TBASE "; mov.u32 %r56, " XBASE "; mov.u32 %r58, %r57;\n" \
    P "_M:\n" \
    "  .pragma \"nounroll\";\n" \
    "  setp.ge.s32 %p15, %r58, %r37; @%p15 bra " P "_J;\n" \
    RT_HFF_LDV4(V, "%v", "%r56") "  sub.s32 %r39, %r58, %r38;\n" \
    RT_HFF_PVMALL(ACC, "%w", "%v", "ge", X4, X8, "144", "288", "432", "576", "720", "864", "1008") \
    "  add.u32 %r55, %r55, 16; add.u32 %r56, %r56, " RT_HFF_C(V, KS4) "; add.s32 %r58, %r58, 4; bra " P "_M;\n" \
    P "_J:\n" \
    "  .pragma \"nounroll\";\n" \
    "  setp.ge.s32 %p15, %r58, %r35; @%p15 bra " P "_E;\n" \
    RT_HFF_LDV4(V, "%v", "%r56") \
    RT_HFF_PVB_A(ACC, "0", "0", "1", "2", "3", "%w", "%v") RT_HFF_PVB_A(ACC, "144", "4", "5", "6", "7", "%w", "%v") \
    X4(RT_HFF_PVB_A(ACC, "288", "8", "9", "10", "11", "%w", "%v") RT_HFF_PVB_A(ACC, "432", "12", "13", "14", "15", "%w", "%v")) \
    X8(RT_HFF_PVB_A(ACC, "576", "16", "17", "18", "19", "%w", "%v") RT_HFF_PVB_A(ACC, "720", "20", "21", "22", "23", "%w", "%v") \
       RT_HFF_PVB_A(ACC, "864", "24", "25", "26", "27", "%w", "%v") RT_HFF_PVB_A(ACC, "1008", "28", "29", "30", "31", "%w", "%v")) \
    "  add.u32 %r55, %r55, 16; add.u32 %r56, %r56, " RT_HFF_C(V, KS4) "; add.s32 %r58, %r58, 4; bra " P "_J;\n" \
    P "_E:\n"

/* Warp work of a 32-query tile: keys k0 + 8w .. + 7 (%r89 = k0 + 8w): live query-block mask %r36 (block b
 * live when q0 + 16b < L and, for causal, q0 + 16b + 15 >= k0 + 8w; 0 when the warp's keys start at or
 * past L), query range [%r57, %r35) = [causal ? max(0, k0 + 8w - q0) & ~3 : 0, round4(min(32, L - q0))). */
#define RT_HFF_QWORK(V) \
    "  sub.s32 %r35, %r17, %r30; min.s32 %r35, %r35, 32; add.s32 %r35, %r35, 3; and.b32 %r35, %r35, 0xfffffffc;\n" \
    "  sub.s32 %r57, %r89, %r30; max.s32 %r57, %r57, 0; and.b32 %r57, %r57, 0xfffffffc; selp.b32 %r57, %r57, 0, %p3;\n" \
    "  setp.lt.s32 %p8, %r30, %r17; add.s32 %r88, %r30, 15; setp.ge.s32 %p9, %r88, %r89; or.pred %p9, %p9, %p38;\n" \
    "  and.pred %p8, %p8, %p9; selp.b32 %r36, 1, 0, %p8;\n" \
    "  add.s32 %r88, %r30, 16; setp.lt.s32 %p8, %r88, %r17; add.s32 %r88, %r30, 31; setp.ge.s32 %p9, %r88, %r89;\n" \
    "  or.pred %p9, %p9, %p38; and.pred %p8, %p8, %p9; @%p8 or.b32 %r36, %r36, 2;\n" \
    "  setp.ge.s32 %p8, %r89, %r17; @%p8 mov.u32 %r36, 0;\n" \
    "  sub.s32 %r37, %r89, %r30; add.s32 %r37, %r37, 10; and.b32 %r37, %r37, 0xfffffffc; max.s32 %r37, %r37, %r57;\n" \
    "  min.s32 %r37, %r37, %r35; @!%p3 mov.u32 %r37, %r57; sub.s32 %r38, %r32, %r30; shl.b32 %r88, %r27, " RT_HFF_C(V, RSH) ";\n" \
    "  add.s32 %r38, %r38, %r88;\n"

/* 3. alien_hstu_ff_dkv_rN: dK = dS^T Q and dV = W^T dO (f32) for 64 stationary keys over 32-query tiles.
 *    Shared: K at 0, V at TILE (64 rows), Q at 2 TILE, dO at 2 TILE + HT (32 rows), W^T at 2 TILE + 2 HT and
 *    dS^T at + 9216 (64 x 36 floats each; rows are warp-private). */
#define RT_HFF_DKV(NAME, V, X4, X8, MINB) \
    RT_HFF_HEAD(NAME, MINB) \
    "  @%p7 bra DK_END;\n" \
    RT_HFF_NORM_BIAS RT_HFF_COORDS(V) \
    "  setp.ne.s32 %p47, %r12, %r12; shl.b32 %r74, %r25, 2; sub.s32 %r75, %r26, %r74;\n" \
    "  mad.lo.u32 %r70, %r74, " RT_HFF_C(V, KS) ", %r24; add.u32 %r76, %r24, " RT_HFF_C(V, TILE) ";\n" \
    "  mad.lo.u32 %r90, %r74, " RT_HFF_C(V, KS) ", %r76; add.u32 %r77, %r76, " RT_HFF_C(V, TILE) ";\n" \
    "  mad.lo.u32 %r71, %r26, " RT_HFF_C(V, KS) ", %r77; add.u32 %r78, %r77, " RT_HFF_C(V, HT) ";\n" \
    "  mad.lo.u32 %r91, %r26, " RT_HFF_C(V, KS) ", %r78; add.u32 %r79, %r78, " RT_HFF_C(V, HT) ";\n" \
    "  shl.b32 %r80, %r28, 4; add.u32 %r73, %r78, %r80; add.u32 %r81, %r77, %r80;\n" \
    "  shl.b32 %r80, %r27, " RT_HFF_C(V, RSH) "; mad.lo.u32 %r72, %r80, 144, %r79;\n" \
    "  mad.lo.u32 %r63, %r74, 144, %r79; shl.b32 %r80, %r26, 2; add.u32 %r63, %r63, %r80;\n" \
    "  mul.wide.s32 %rd56, %r19, %r18; shl.b64 %rd56, %rd56, 2; add.s64 %rd57, %rd56, %rd56;\n" \
    "  add.s64 %rd56, %rd56, %rd5; add.s64 %rd57, %rd57, %rd5;\n" \
    "  mov.u32 %r32, %ctaid.x; shl.b32 %r32, %r32, 6; mov.u32 %r34, %nctaid.x; shl.b32 %r34, %r34, 6;\n" \
    "DK_KT:\n" \
    "  setp.ge.s32 %p8, %r32, %r17; @%p8 bra DK_END;\n" \
    "  bar.sync 0;\n" \
    "  selp.b32 %r30, %r32, 0, %p3;\n" \
    RT_HFF_LOAD2C("DKK", V, AB, 32, "%r32", "%rd1", "%r24", RT_HFF_KEEP, "%rd2", "%r76", "%r30", "%rd0", "%r77", "%rd6", "%r78") \
    "  add.s32 %r82, %r32, %r74; setp.lt.s32 %p24, %r82, %r17; add.s32 %r83, %r82, 1; setp.lt.s32 %p25, %r83, %r17;\n" \
    "  add.s32 %r83, %r82, 2; setp.lt.s32 %p26, %r83, %r17; add.s32 %r83, %r82, 3; setp.lt.s32 %p27, %r83, %r17;\n" \
    RT_HFF_ZACC("%o", X4, X8) RT_HFF_ZACC("%e", X4, X8) \
    "  shl.b32 %r89, %r29, 3; add.s32 %r89, %r89, %r32; selp.b32 %r30, %r32, 0, %p3; selp.b32 %r97, %r32, 0, %p3;\n" \
    "DK_QT:\n" \
    "  setp.ge.s32 %p8, %r30, %r17; @%p8 bra DK_ST;\n" \
    "  setp.eq.s32 %p8, %r30, %r97; @%p8 bra DK_Q0;\n" \
    "  bar.sync 0;\n" \
    RT_HFF_LOAD("DKQ", V, 32, "%r30", "%rd0", "%r77", RT_HFF_KEEP, "%rd6", "%r78") \
    "DK_Q0:\n" \
    "  bar.sync 0;\n" \
    RT_HFF_QWORK(V) \
    "  setp.eq.s32 %p14, %r36, 0; @%p14 bra DK_QN; setp.ge.s32 %p14, %r57, %r35; @%p14 bra DK_QN;\n" \
    "  sub.s32 %r86, %r30, %r32; add.s32 %r61, %r86, %r75;\n" \
    "  add.s32 %r84, %r30, %r26; setp.lt.s32 %p28, %r84, %r17; add.s32 %r85, %r84, 16; setp.lt.s32 %p29, %r85, %r17;\n" \
    "  add.s32 %r87, %r61, %r2; sub.s32 %r87, %r87, 1; mul.wide.s32 %rd46, %r87, 4; add.s64 %rd49, %rd15, %rd46;\n" \
    "  sub.s64 %rd49, %rd49, 12;\n" \
    "  mul.wide.s32 %rd46, %r84, %r2; cvt.s64.s32 %rd47, %r82; add.s64 %rd46, %rd46, %rd47; shl.b64 %rd46, %rd46, 2;\n" \
    "  add.s64 %rd50, %rd15, %rd46; mul.wide.s32 %rd47, %r2, 64; add.s64 %rd51, %rd50, %rd47;\n" \
    RT_HFF_MMKN("DKM", V, "%r70", "%r71", "%s") RT_HFF_MMKN("DKN", V, "%r90", "%r91", "%g") \
    "  setp.lt.s32 %p46, %r86, 63; and.pred %p46, %p46, %p3;\n" RT_HFF_DISP("DKE", RT_HFF_EKALL) \
    "DKE_X:\n" \
    "  bar.warp.sync 0xffffffff;\n" \
    "  shl.b32 %r88, %r57, 2; add.u32 %r92, %r72, %r88; add.u32 %r93, %r92, 9216;\n" \
    "  mul.lo.u32 %r88, %r57, " RT_HFF_C(V, KS) "; add.u32 %r94, %r73, %r88; add.u32 %r95, %r81, %r88;\n" \
    RT_HFF_PVB("DKP", V, X4, X8, "%o", "%r92", "%r94") RT_HFF_PVB("DKR", V, X4, X8, "%e", "%r93", "%r95") \
    "DK_QN:\n" \
    "  add.s32 %r30, %r30, 32; bra DK_QT;\n" \
    "DK_ST:\n" \
    "  shl.b32 %r80, %r27, " RT_HFF_C(V, RSH) "; add.s32 %r66, %r32, %r80;\n" \
    RT_HFF_STALL("DKS", "%rd56", "%e", "%p47", X4, X8) RT_HFF_STALL("DVS", "%rd57", "%o", "%p47", X4, X8) \
    "  add.s32 %r32, %r32, %r34; bra DK_KT;\n" \
    "DK_END: ret;\n" \
    "}\n\n"

/* 4. alien_hstu_ff_dbrel: d_rel_bias[hb][d] = sum over the partial rows of head hb (all rows when
 *    bias_H == 1) of part[row][d]. Block = 32 outputs x 8 warps; warp w sums rows w, w + 8, ... in order
 *    and warp 0 adds the 8 warp sums in warp order (fixed order: deterministic). Dynamic shared: 1 KB. */
#define RT_HFF_DBREL \
    ".visible .entry alien_hstu_ff_dbrel(\n" \
    "  .param .u64 p_part, .param .u64 p_out, .param .s32 p_B, .param .s32 p_H, .param .s32 p_gx, .param .s32 p_nb,\n" \
    "  .param .s32 p_biasH\n" \
    ") .maxntid 256, 1, 1 {\n" \
    "  .reg .pred %p<8>; .reg .b32 %r<32>; .reg .b64 %rd<16>; .reg .f32 %f<16>;\n" \
    "  ld.param.u64 %rd0, [p_part]; ld.param.u64 %rd1, [p_out]; ld.param.s32 %r0, [p_B]; ld.param.s32 %r1, [p_H];\n" \
    "  ld.param.s32 %r2, [p_gx]; ld.param.s32 %r3, [p_nb]; ld.param.s32 %r4, [p_biasH];\n" \
    "  mov.u32 %r5, %tid.x; and.b32 %r6, %r5, 31; shr.u32 %r7, %r5, 5; mov.u32 %r8, %ctaid.x;\n" \
    "  shl.b32 %r9, %r8, 5; add.s32 %r9, %r9, %r6; mul.lo.s32 %r10, %r4, %r3; setp.lt.s32 %p0, %r9, %r10;\n" \
    "  selp.b32 %r11, %r9, 0, %p0; div.s32 %r12, %r11, %r3; mul.lo.s32 %r13, %r12, %r3; sub.s32 %r13, %r11, %r13;\n" \
    "  mul.lo.s32 %r14, %r0, %r2; setp.eq.s32 %p1, %r4, 1; mul.lo.s32 %r15, %r12, %r14; selp.b32 %r15, 0, %r15, %p1;\n" \
    "  mul.lo.s32 %r16, %r14, %r1; selp.b32 %r16, %r16, %r14, %p1; @!%p0 mov.u32 %r16, 0;\n" \
    "  mov.f32 %f0, 0f00000000; mov.u32 %r17, %r7;\n" \
    "BR_L:\n" \
    "  setp.ge.s32 %p2, %r17, %r16; @%p2 bra BR_E;\n" \
    "  add.s32 %r18, %r15, %r17; mul.wide.s32 %rd2, %r18, %r3; cvt.s64.s32 %rd3, %r13; add.s64 %rd2, %rd2, %rd3;\n" \
    "  shl.b64 %rd2, %rd2, 2; add.s64 %rd2, %rd0, %rd2; mul.wide.s32 %rd3, %r3, 32;\n" \
    "  mov.f32 %f1, 0f00000000; mov.f32 %f2, 0f00000000; mov.f32 %f3, 0f00000000;\n" \
    "  ld.global.f32 %f4, [%rd2]; add.s32 %r19, %r17, 8; setp.lt.s32 %p3, %r19, %r16; add.s64 %rd2, %rd2, %rd3;\n" \
    "  @%p3 ld.global.f32 %f1, [%rd2]; add.s32 %r19, %r17, 16; setp.lt.s32 %p4, %r19, %r16; add.s64 %rd2, %rd2, %rd3;\n" \
    "  @%p4 ld.global.f32 %f2, [%rd2]; add.s32 %r19, %r17, 24; setp.lt.s32 %p5, %r19, %r16; add.s64 %rd2, %rd2, %rd3;\n" \
    "  @%p5 ld.global.f32 %f3, [%rd2];\n" \
    "  add.rn.f32 %f0, %f0, %f4; @%p3 add.rn.f32 %f0, %f0, %f1; @%p4 add.rn.f32 %f0, %f0, %f2; @%p5 add.rn.f32 %f0, %f0, %f3;\n" \
    "  add.s32 %r17, %r17, 32; bra BR_L;\n" \
    "BR_E:\n" \
    "  mov.u32 %r20, smem_hff; shl.b32 %r21, %r5, 2; add.u32 %r21, %r21, %r20; st.shared.f32 [%r21], %f0;\n" \
    "  bar.sync 0;\n" \
    "  setp.ne.u32 %p2, %r7, 0; @%p2 bra BR_END; @!%p0 bra BR_END;\n" \
    "  shl.b32 %r21, %r6, 2; add.u32 %r21, %r21, %r20; ld.shared.f32 %f0, [%r21];\n" \
    "  ld.shared.f32 %f1, [%r21+128]; add.rn.f32 %f0, %f0, %f1; ld.shared.f32 %f1, [%r21+256]; add.rn.f32 %f0, %f0, %f1;\n" \
    "  ld.shared.f32 %f1, [%r21+384]; add.rn.f32 %f0, %f0, %f1; ld.shared.f32 %f1, [%r21+512]; add.rn.f32 %f0, %f0, %f1;\n" \
    "  ld.shared.f32 %f1, [%r21+640]; add.rn.f32 %f0, %f0, %f1; ld.shared.f32 %f1, [%r21+768]; add.rn.f32 %f0, %f0, %f1;\n" \
    "  ld.shared.f32 %f1, [%r21+896]; add.rn.f32 %f0, %f0, %f1;\n" \
    "  mul.wide.s32 %rd4, %r9, 4; add.s64 %rd4, %rd1, %rd4; st.global.f32 [%rd4], %f0;\n" \
    "BR_END: ret;\n" \
    "}\n\n"

/* Reads seq_offsets[b], [b + 1] (P64 i64 else i32; %rd2 base) into %rd5 / %rd6 and sets %p7 = the
 * sequence is one the dQ pass processed (0 <= s0 <= s1 <= total_L %r0, L <= max_S %r3), %rd7 = L. */
#define RT_HFF_SEQOK(B) \
    "  cvt.s64.s32 %rd3, " B "; @%p5 shl.b64 %rd4, %rd3, 3; @!%p5 shl.b64 %rd4, %rd3, 2; add.s64 %rd4, %rd2, %rd4;\n" \
    "  @%p5 ld.global.nc.s64 %rd5, [%rd4]; @%p5 ld.global.nc.s64 %rd6, [%rd4+8];\n" \
    "  @!%p5 ld.global.nc.s32 %r37, [%rd4]; @!%p5 ld.global.nc.s32 %r38, [%rd4+4];\n" \
    "  @!%p5 cvt.s64.s32 %rd5, %r37; @!%p5 cvt.s64.s32 %rd6, %r38;\n" \
    "  sub.s64 %rd7, %rd6, %rd5; setp.ge.s64 %p7, %rd5, 0; setp.ge.s64 %p8, %rd6, %rd5; and.pred %p7, %p7, %p8;\n" \
    "  cvt.s64.s32 %rd8, %r0; setp.le.s64 %p8, %rd6, %rd8; and.pred %p7, %p7, %p8;\n" \
    "  cvt.s64.s32 %rd8, %r3; setp.le.s64 %p8, %rd7, %rd8; and.pred %p7, %p7, %p8;\n"

/* One broadcast-dense term (b = %r35, h = %r36) of element (i, j): added when L_b (%r42) > max(i, j). */
#define RT_HFF_DBTERM \
    "  setp.gt.s32 %p9, %r42, %r43; and.pred %p9, %p9, %p0;\n" \
    "  mul.lo.s32 %r39, %r36, %r1; add.s32 %r39, %r39, %r35; mul.wide.s32 %rd9, %r39, %r31; cvt.s64.s32 %rd10, %r30;\n" \
    "  add.s64 %rd9, %rd9, %rd10; shl.b64 %rd9, %rd9, 12; cvt.s64.s32 %rd10, %r33; add.s64 %rd9, %rd9, %rd10;\n" \
    "  shl.b64 %rd9, %rd9, 2; add.s64 %rd9, %rd0, %rd9;\n" \
    "  @%p9 ld.global.f32 %f1, [%rd9]; @%p9 add.rn.f32 %f0, %f0, %f1;\n"

/* Term k of an 8-term group (b_local = %r49 + K8, K8 = 8k, lim at [%r41 + 4 %r49 + SO], SO = 32k): value F
 * (0 when the term does not contribute); %rd9 walks the group's partial addresses (stride %rd12 = 8
 * sequences). The group's values are then added in k order. */
#define RT_HFF_DBT8(K8, SO, P, F) \
    "  add.s32 %r51, %r49, " K8 "; setp.lt.s32 " P ", %r51, %r48;\n" \
    "  shl.b32 %r47, %r49, 2; add.u32 %r47, %r47, %r41; mov.u32 %r42, 0; @" P " ld.shared.u32 %r42, [%r47+" SO "];\n" \
    "  setp.gt.s32 %p16, %r42, %r43; and.pred " P ", " P ", %p16; and.pred " P ", " P ", %p0;\n" \
    "  mov.f32 " F ", 0f00000000; @" P " ld.global.f32 " F ", [%rd9]; add.s64 %rd9, %rd9, %rd12;\n"

/* 5. alien_hstu_ff_dbdense: broadcast dense d_bias[slice][i][j] = sum over the (b, h) of the slice with
 *    i, j < L_b of their tile partial (0 for causal j > i). Per-sample slices (dBb) loop over h with the
 *    lane's own L_b; otherwise b runs over 256-sequence chunks whose lengths are staged in shared memory
 *    (after 1 KB of warp sums) and warp w takes the terms t = w, w + 8, ... (t = b * nH + h). Warp sums are
 *    added in warp order: a fixed order, deterministic. Dynamic shared: 2 KB. */
#define RT_HFF_DBDENSE \
    ".visible .entry alien_hstu_ff_dbdense(\n" \
    "  .param .u64 p_part, .param .u64 p_out, .param .u64 p_off, .param .s32 p_totL, .param .s32 p_B, .param .s32 p_H,\n" \
    "  .param .s32 p_maxS, .param .s32 p_dBb, .param .s32 p_dHb, .param .s32 p_causal, .param .s32 p_off64,\n" \
    "  .param .s32 p_gq, .param .s32 p_nel\n" \
    ") .maxntid 256, 1, 1 {\n" \
    "  .reg .pred %p<20>; .reg .b32 %r<64>; .reg .b64 %rd<16>; .reg .f32 %f<16>;\n" \
    "  ld.param.u64 %rd0, [p_part]; ld.param.u64 %rd1, [p_out]; ld.param.u64 %rd2, [p_off]; ld.param.s32 %r0, [p_totL];\n" \
    "  ld.param.s32 %r1, [p_B]; ld.param.s32 %r2, [p_H]; ld.param.s32 %r3, [p_maxS]; ld.param.s32 %r4, [p_dBb];\n" \
    "  ld.param.s32 %r5, [p_dHb]; ld.param.s32 %r6, [p_causal]; ld.param.s32 %r7, [p_off64]; ld.param.s32 %r8, [p_gq];\n" \
    "  ld.param.s32 %r9, [p_nel];\n" \
    "  mov.u32 %r10, %tid.x; and.b32 %r11, %r10, 31; shr.u32 %r12, %r10, 5; mov.u32 %r13, %ctaid.x;\n" \
    "  shl.b32 %r14, %r13, 5; add.s32 %r14, %r14, %r11; setp.lt.s32 %p10, %r14, %r9; selp.b32 %r15, %r14, 0, %p10;\n" \
    "  mul.lo.s32 %r16, %r3, %r3; div.s32 %r17, %r15, %r16; mul.lo.s32 %r18, %r17, %r16; sub.s32 %r18, %r15, %r18;\n" \
    "  div.s32 %r19, %r18, %r3; mul.lo.s32 %r20, %r19, %r3; sub.s32 %r20, %r18, %r20; max.s32 %r43, %r19, %r20;\n" \
    "  setp.ne.s32 %p1, %r6, 0; setp.gt.s32 %p2, %r20, %r19; and.pred %p2, %p2, %p1; not.pred %p11, %p2;\n" \
    "  and.pred %p0, %p10, %p11; setp.ne.s32 %p3, %r5, 0; setp.ne.s32 %p4, %r4, 0; setp.ne.s32 %p5, %r7, 0;\n" \
    "  selp.b32 %r21, %r2, 1, %p3; div.s32 %r22, %r17, %r21; mul.lo.s32 %r23, %r22, %r21; sub.s32 %r23, %r17, %r23;\n" \
    "  selp.b32 %r24, 1, %r2, %p3;\n" \
    "  shr.s32 %r28, %r19, 6; shr.s32 %r29, %r20, 6; add.s32 %r30, %r28, 1; mul.lo.s32 %r30, %r30, %r28; shr.s32 %r30, %r30, 1;\n" \
    "  mul.lo.s32 %r31, %r28, %r8; selp.b32 %r30, %r30, %r31, %p1; add.s32 %r30, %r30, %r29;\n" \
    "  add.s32 %r31, %r8, 1; mul.lo.s32 %r31, %r31, %r8; shr.s32 %r31, %r31, 1; mul.lo.s32 %r32, %r8, %r8;\n" \
    "  selp.b32 %r31, %r31, %r32, %p1;\n" \
    "  and.b32 %r33, %r19, 63; shl.b32 %r33, %r33, 6; and.b32 %r34, %r20, 63; add.s32 %r33, %r33, %r34;\n" \
    "  mov.f32 %f0, 0f00000000; mov.u32 %r40, smem_hff; add.u32 %r41, %r40, 1024;\n" \
    "  @!%p4 bra BD_C;\n" \
    RT_HFF_SEQOK("%r22") \
    "  cvt.u32.u64 %r42, %rd7; @!%p7 mov.u32 %r42, 0; mov.u32 %r35, %r22; mov.u32 %r44, %r12;\n" \
    "BD_H:\n" \
    "  setp.ge.s32 %p6, %r44, %r24; @%p6 bra BD_E; selp.b32 %r36, %r23, %r44, %p3;\n" RT_HFF_DBTERM \
    "  add.s32 %r44, %r44, 8; bra BD_H;\n" \
    "BD_C:\n" \
    "  mov.u32 %r45, 0;\n" \
    "BD_K:\n" \
    "  setp.ge.s32 %p6, %r45, %r1; @%p6 bra BD_E;\n" \
    "  bar.sync 0; add.s32 %r46, %r45, %r10; mov.u32 %r42, 0; setp.lt.s32 %p6, %r46, %r1; @!%p6 bra BD_S;\n" \
    RT_HFF_SEQOK("%r46") \
    "  cvt.u32.u64 %r42, %rd7; @!%p7 mov.u32 %r42, 0;\n" \
    "BD_S:\n" \
    "  shl.b32 %r47, %r10, 2; add.u32 %r47, %r47, %r41; st.shared.u32 [%r47], %r42; bar.sync 0;\n" \
    "  sub.s32 %r48, %r1, %r45; min.s32 %r48, %r48, 256; mov.u32 %r50, 0;\n" \
    "BD_HL:\n" \
    "  setp.ge.s32 %p6, %r50, %r24; @%p6 bra BD_KN; selp.b32 %r36, %r23, %r50, %p3; mov.u32 %r49, %r12;\n" \
    "  mul.lo.s32 %r39, %r36, %r1; add.s32 %r39, %r39, %r45; add.s32 %r39, %r39, %r49; mul.wide.s32 %rd9, %r39, %r31;\n" \
    "  cvt.s64.s32 %rd10, %r30; add.s64 %rd9, %rd9, %rd10; shl.b64 %rd9, %rd9, 12; cvt.s64.s32 %rd10, %r33;\n" \
    "  add.s64 %rd9, %rd9, %rd10; shl.b64 %rd9, %rd9, 2; add.s64 %rd9, %rd0, %rd9; mul.wide.s32 %rd12, %r31, 131072;\n" \
    "BD_L:\n" \
    "  setp.ge.s32 %p6, %r49, %r48; @%p6 bra BD_HN;\n" \
    RT_HFF_DBT8("0", "0", "%p8", "%f1") RT_HFF_DBT8("8", "32", "%p8", "%f2") RT_HFF_DBT8("16", "64", "%p8", "%f3") \
    RT_HFF_DBT8("24", "96", "%p8", "%f4") RT_HFF_DBT8("32", "128", "%p8", "%f5") RT_HFF_DBT8("40", "160", "%p8", "%f6") \
    RT_HFF_DBT8("48", "192", "%p8", "%f7") RT_HFF_DBT8("56", "224", "%p8", "%f8") \
    "  add.rn.f32 %f0, %f0, %f1; add.rn.f32 %f0, %f0, %f2; add.rn.f32 %f0, %f0, %f3; add.rn.f32 %f0, %f0, %f4;\n" \
    "  add.rn.f32 %f0, %f0, %f5; add.rn.f32 %f0, %f0, %f6; add.rn.f32 %f0, %f0, %f7; add.rn.f32 %f0, %f0, %f8;\n" \
    "  add.s32 %r49, %r49, 64; bra BD_L;\n" \
    "BD_HN:\n" \
    "  add.s32 %r50, %r50, 1; bra BD_HL;\n" \
    "BD_KN:\n" \
    "  add.s32 %r45, %r45, 256; bra BD_K;\n" \
    "BD_E:\n" \
    "  shl.b32 %r47, %r10, 2; add.u32 %r47, %r47, %r40; st.shared.f32 [%r47], %f0;\n" \
    "  bar.sync 0;\n" \
    "  setp.ne.u32 %p6, %r12, 0; @%p6 bra BD_END; @!%p10 bra BD_END;\n" \
    "  shl.b32 %r47, %r11, 2; add.u32 %r47, %r47, %r40; ld.shared.f32 %f0, [%r47];\n" \
    "  ld.shared.f32 %f1, [%r47+128]; add.rn.f32 %f0, %f0, %f1; ld.shared.f32 %f1, [%r47+256]; add.rn.f32 %f0, %f0, %f1;\n" \
    "  ld.shared.f32 %f1, [%r47+384]; add.rn.f32 %f0, %f0, %f1; ld.shared.f32 %f1, [%r47+512]; add.rn.f32 %f0, %f0, %f1;\n" \
    "  ld.shared.f32 %f1, [%r47+640]; add.rn.f32 %f0, %f0, %f1; ld.shared.f32 %f1, [%r47+768]; add.rn.f32 %f0, %f0, %f1;\n" \
    "  ld.shared.f32 %f1, [%r47+896]; add.rn.f32 %f0, %f0, %f1; @%p2 mov.f32 %f0, 0f00000000;\n" \
    "  mul.wide.s32 %rd11, %r14, 4; add.s64 %rd11, %rd1, %rd11; st.global.f32 [%rd11], %f0;\n" \
    "BD_END: ret;\n" \
    "}\n\n"

/* 6. alien_hstu_ff_prep: zeroes the n32 32-bit words at p_out unless seq_offsets is well formed (off[0] == 0,
 *    off[B] == total_L, non-decreasing, and L <= max_S when p_lim): then every output row belongs to a
 *    sequence the fast kernels write in full, so the usual memset is skipped. Grid-stride zeroing. */
#define RT_HFF_PREP \
    ".visible .entry alien_hstu_ff_prep(\n" \
    "  .param .u64 p_off, .param .u64 p_out, .param .u64 p_n32, .param .s32 p_totL, .param .s32 p_B,\n" \
    "  .param .s32 p_maxS, .param .s32 p_lim, .param .s32 p_off64\n" \
    ") .maxntid 256, 1, 1 {\n" \
    "  .reg .pred %p<16>; .reg .b32 %r<48>; .reg .b64 %rd<16>; .reg .f32 %f<4>;\n" \
    "  ld.param.u64 %rd2, [p_off]; ld.param.u64 %rd11, [p_out]; ld.param.u64 %rd12, [p_n32]; ld.param.s32 %r0, [p_totL];\n" \
    "  ld.param.s32 %r1, [p_B]; ld.param.s32 %r3, [p_maxS]; ld.param.s32 %r4, [p_lim]; ld.param.s32 %r7, [p_off64];\n" \
    "  setp.ne.s32 %p5, %r7, 0; setp.eq.s32 %p6, %r4, 0; mov.u32 %r10, %tid.x; mov.pred %p12, 0;\n" \
    "  @%p6 mov.u32 %r3, 2147483647; mov.u32 %r20, %r10;\n" \
    "PP_L:\n" \
    "  setp.ge.s32 %p9, %r20, %r1; @%p9 bra PP_E;\n" \
    RT_HFF_SEQOK("%r20") \
    "  not.pred %p7, %p7; or.pred %p12, %p12, %p7;\n" \
    "  setp.eq.s32 %p9, %r20, 0; setp.ne.s64 %p10, %rd5, 0; and.pred %p9, %p9, %p10; or.pred %p12, %p12, %p9;\n" \
    "  add.s32 %r21, %r20, 1; setp.eq.s32 %p9, %r21, %r1; cvt.s64.s32 %rd8, %r0; setp.ne.s64 %p10, %rd6, %rd8;\n" \
    "  and.pred %p9, %p9, %p10; or.pred %p12, %p12, %p9;\n" \
    "  add.s32 %r20, %r20, 256; bra PP_L;\n" \
    "PP_E:\n" \
    "  bar.red.or.pred %p13, 0, %p12; @!%p13 bra PP_END;\n" \
    "  mov.u32 %r22, %ctaid.x; mov.u32 %r23, %nctaid.x; mul.wide.u32 %rd13, %r22, 256; cvt.u64.u32 %rd14, %r10;\n" \
    "  add.s64 %rd13, %rd13, %rd14; mul.wide.u32 %rd14, %r23, 256;\n" \
    "PP_Z:\n" \
    "  setp.ge.u64 %p9, %rd13, %rd12; @%p9 bra PP_END; shl.b64 %rd15, %rd13, 2; add.s64 %rd15, %rd15, %rd11;\n" \
    "  st.global.u32 [%rd15], 0; add.s64 %rd13, %rd13, %rd14; bra PP_Z;\n" \
    "PP_END: ret;\n" \
    "}\n\n"

/* -------------------------------------------------------------------------
 * Part 1b (CR8-W3): Tensor-Core bf16 HSTU kernels, RT_CUDA_HSTU_TC_PTX_SRC.
 *
 *   alien_hstu_tc_fwd_tN    block = (64-query tile, h, b), 128 threads (4 warps x 16 query rows). Q, K and V
 *                           tiles are staged in shared memory with cp.async (zero-filled past L and D; K / V
 *                           double-buffered so the next key tile loads while this one is used). Each warp keeps
 *                           its Q rows as ldmatrix A fragments and walks the key tile 16 keys at a time:
 *                           S = Q K^T with mma.sync.m16n8k16.row.col.f32.bf16.bf16.f32 (f32 accumulate), the
 *                           elementwise W = SiLU(scale s + bias) * norm in f32, rounded to bf16 exactly like
 *                           the CR6 bf16 epilogue, then O += W V with W reused in registers as the next A
 *                           fragment (the accumulator layout of two n8 tiles is the m16k16 A layout).
 *   alien_hstu_tc_dq_tN     backward query pass: S, dW = dO V^T, dS = dW * norm * SiLU'(s) * scale (bf16) and
 *                           dQ = dS K, all on Tensor Cores; a rel bias stages dS_raw and sums its diagonals
 *                           per tile in a fixed order into the block's shared diagonal array (flushed to the
 *                           same per-block partial rows as the CR6 kernels, reduced by alien_hstu_ff_dbrel).
 *   alien_hstu_tc_dkv_tN    backward key pass: 64 stationary keys (K, V as A fragments), 64-query tiles;
 *                           S^T = K Q^T, dW^T = V dO^T, dV = W^T dO and dK = dS^T Q.
 *
 * tN is the padded head width: t2 (D <= 32) or t4 (D <= 64), D % 8 == 0 (16-byte rows chunks). Causal key
 * blocks entirely above the diagonal are skipped. The one 16 x 16 block of a warp that straddles the causal
 * diagonal is multiplied on Tensor Cores with its masked weights zero, which is exact unless the B operand
 * rows of that block hold a NaN / Inf (0 * Inf would leak into a masked pair): the warp checks the staged
 * rows and then takes a scalar path that skips the masked pairs, exactly like the CR6 kernels. No float
 * atomics: every output element and every bias-gradient diagonal is summed in a fixed order.
 * ------------------------------------------------------------------------- */

/* Per-variant constants: padded width DP, shared row stride RS = 2 DP + 16 bytes (odd 16-byte count: the 8
 * rows of an ldmatrix 8 x 8 read hit distinct banks), the 64-row tile size, 16 RS, and the cp.async geometry
 * (16-byte chunks per row = DP / 8, rows per thread step RSTEP = 128 / chunks). */
#define RT_HTC_C(V, N) RT_HTC_##N##_##V
#define RT_HTC_RS_t2 "80"
#define RT_HTC_TILE_t2 "5120"
#define RT_HTC_KB_t2 "1280"
#define RT_HTC_CM1_t2 "3"
#define RT_HTC_LGC_t2 "2"
#define RT_HTC_RST2_t2 "64"
#define RT_HTC_HALF_t2 "32"
#define RT_HTC_X4_t2 RT_HFF_DROP
#define RT_HTC_RS_t4 "144"
#define RT_HTC_TILE_t4 "9216"
#define RT_HTC_KB_t4 "2304"
#define RT_HTC_CM1_t4 "7"
#define RT_HTC_LGC_t4 "3"
#define RT_HTC_RST2_t4 "32"
#define RT_HTC_HALF_t4 "64"
#define RT_HTC_X4_t4 RT_HFF_KEEP
/* A thread's cp.async row steps: (rows ahead of its first row, shared offset), 2 (t2) or 4 (t4) of them. */
#define RT_HTC_ROWS_t2(P) P("0", "0") P("32", "2560")
#define RT_HTC_ROWS_t4(P) P("0", "0") P("16", "2304") P("32", "4608") P("48", "6912")

#define RT_HTC_REGS \
    "  .reg .b32 %qa<32>; .reg .b32 %kb<8>; .reg .f32 %sc<8>; .reg .f32 %dw<8>; .reg .b32 %wa<4>; .reg .b32 %wb<4>;\n" \
    "  .reg .f32 %oa<32>; .reg .f32 %ob<32>; .reg .b32 %tc<72>; .reg .b64 %tl<8>; .reg .pred %tp<16>;\n" \
    "  .reg .pred %te<16>; .reg .f32 %tf<24>;\n"

#define RT_HTC_HEAD(NAME, MINB) \
    ".visible .entry " NAME "(\n" RT_HFF_PARAMS ") .maxntid 128, 1, 1 .minnctapersm " MINB " {\n" RT_HFF_REGS RT_HTC_REGS \
    RT_HFF_SEQ

/* Thread geometry: %tc0 warp, %tc1 lane, %tc2 g = lane / 4, %tc3 t = lane % 4, %tc4 shared base; ldmatrix lane
 * offsets %tc5 (A: row 16w + lane % 16, column chunk lane / 16), %tc6 (non-transposed B: row lane % 8 + 8 (lane / 16),
 * chunk (lane / 8) % 2), %tc7 (transposed B: row lane % 8 + 8 ((lane / 8) % 2), chunk lane / 16). cp.async: %tc8 chunk
 * c = tid % (DP / 8), %tc9 row = tid / (DP / 8), %tp1 = 8c < D, %tc11 its shared offset, %tl1 the 2-row-step global
 * stride, %tl2 = (hD + 8c) * 2. */
#define RT_HTC_GEOM(V) \
    "  shr.u32 %tc0, %r12, 5; and.b32 %tc1, %r12, 31; shr.u32 %tc2, %tc1, 2; and.b32 %tc3, %tc1, 3; mov.u32 %tc4, smem_htc;\n" \
    "  shl.b32 %tc5, %tc0, 4; and.b32 %tc10, %tc1, 15; add.u32 %tc5, %tc5, %tc10; mul.lo.u32 %tc5, %tc5, " RT_HTC_C(V, RS) ";\n" \
    "  shr.u32 %tc10, %tc1, 4; shl.b32 %tc10, %tc10, 4; add.u32 %tc5, %tc5, %tc10;\n" \
    "  and.b32 %tc6, %tc1, 7; shr.u32 %tc10, %tc1, 4; shl.b32 %tc10, %tc10, 3; add.u32 %tc6, %tc6, %tc10;\n" \
    "  mul.lo.u32 %tc6, %tc6, " RT_HTC_C(V, RS) "; shr.u32 %tc10, %tc1, 3; and.b32 %tc10, %tc10, 1; shl.b32 %tc10, %tc10, 4;\n" \
    "  add.u32 %tc6, %tc6, %tc10;\n" \
    "  and.b32 %tc7, %tc1, 7; shr.u32 %tc10, %tc1, 3; and.b32 %tc10, %tc10, 1; shl.b32 %tc10, %tc10, 3; add.u32 %tc7, %tc7, %tc10;\n" \
    "  mul.lo.u32 %tc7, %tc7, " RT_HTC_C(V, RS) "; shr.u32 %tc10, %tc1, 4; shl.b32 %tc10, %tc10, 4; add.u32 %tc7, %tc7, %tc10;\n" \
    "  and.b32 %tc8, %r12, " RT_HTC_C(V, CM1) "; shr.u32 %tc9, %r12, " RT_HTC_C(V, LGC) "; shl.b32 %tc10, %tc8, 3;\n" \
    "  setp.lt.s32 %tp1, %tc10, %r1; mul.lo.u32 %tc11, %tc9, " RT_HTC_C(V, RS) "; shl.b32 %tc12, %tc8, 4; add.u32 %tc11, %tc11, %tc12;\n" \
    "  mul.wide.s32 %tl1, %r18, " RT_HTC_C(V, RST2) "; cvt.u64.u32 %tl2, %tc10; add.s64 %tl2, %tl2, %rd14; shl.b64 %tl2, %tl2, 1;\n"

/* One cp.async of a thread's row step (rows ahead RI of its first row, shared offset SO): 16 bytes, or a zero fill
 * past L / D (then the source is the tensor base, never read). */
#define RT_HTC_CPA(RI, SO) \
    "  setp.gt.s32 %tp2, %tc15, " RI "; and.pred %tp2, %tp2, %tp1; selp.u32 %tc17, 16, 0, %tp2; selp.b64 %tl4, %tl3, %tl0, %tp2;\n" \
    "  cp.async.cg.shared.global [%tc16+" SO "], [%tl4], 16, %tc17; add.s64 %tl3, %tl3, %tl1;\n"

/* Issues the cp.async loads of sequence rows [R0, R0 + 64) of the tensor at SRC into the tile at DST. */
#define RT_HTC_LDT(V, R0, SRC, DST) \
    "  mov.u64 %tl0, " SRC "; add.s32 %tc13, " R0 ", %tc9; add.s32 %tc14, %r16, %tc13; mul.wide.s32 %tl3, %tc14, %r18;\n" \
    "  shl.b64 %tl3, %tl3, 1; add.s64 %tl3, %tl3, %tl2; add.s64 %tl3, %tl3, %tl0; sub.s32 %tc15, %r17, %tc13;\n" \
    "  add.u32 %tc16, " DST ", %tc11;\n" RT_HTC_C(V, ROWS)(RT_HTC_CPA)

/* ldmatrix A fragments of the warp's 16 rows of the tile at BASE (+ %tc5) into %qa R.. (4 registers per 16 columns). */
#define RT_HTC_LDA1(R0, R1, R2, R3, OFF) \
    "  ldmatrix.sync.aligned.m8n8.x4.shared.b16 {%qa" R0 ", %qa" R1 ", %qa" R2 ", %qa" R3 "}, [%tc10+" OFF "];\n"
#define RT_HTC_LDA(V, BASE, R0, R1, R2, R3, R4, R5, R6, R7, R8, R9, R10, R11, R12, R13, R14, R15) \
    "  add.u32 %tc10, " BASE ", %tc5;\n" RT_HTC_LDA1(R0, R1, R2, R3, "0") RT_HTC_LDA1(R4, R5, R6, R7, "32") \
    RT_HTC_C(V, X4)(RT_HTC_LDA1(R8, R9, R10, R11, "64") RT_HTC_LDA1(R12, R13, R14, R15, "96"))
#define RT_HTC_LDA_LO(V, BASE) RT_HTC_LDA(V, BASE, "0", "1", "2", "3", "4", "5", "6", "7", "8", "9", "10", "11", \
                                           "12", "13", "14", "15")
#define RT_HTC_LDA_HI(V, BASE) RT_HTC_LDA(V, BASE, "16", "17", "18", "19", "20", "21", "22", "23", "24", "25", "26", \
                                           "27", "28", "29", "30", "31")

/* One m16n8k16 bf16 MMA: D (= C) += A B. */
#define RT_HTC_MMA(D0, D1, D2, D3, A0, A1, A2, A3, B0, B1) \
    "  mma.sync.aligned.m16n8k16.row.col.f32.bf16.bf16.f32 {" D0 ", " D1 ", " D2 ", " D3 "}, {" A0 ", " A1 ", " A2 ", " A3 "}, " \
    "{" B0 ", " B1 "}, {" D0 ", " D1 ", " D2 ", " D3 "};\n"

/* One 16-column step of a two-n-tile product ACC0..7 += A(%qa R..R+3) B, B from the non-transposed tile rows at
 * [%tc10 + OFF] (ldmatrix x4: n-tile 0 b0, b1, n-tile 1 b0, b1). */
#define RT_HTC_MS1(ACC, R0, R1, R2, R3, OFF) \
    "  ldmatrix.sync.aligned.m8n8.x4.shared.b16 {%kb0, %kb1, %kb2, %kb3}, [%tc10+" OFF "];\n" \
    RT_HTC_MMA(ACC "0", ACC "1", ACC "2", ACC "3", "%qa" R0, "%qa" R1, "%qa" R2, "%qa" R3, "%kb0", "%kb1") \
    RT_HTC_MMA(ACC "4", ACC "5", ACC "6", ACC "7", "%qa" R0, "%qa" R1, "%qa" R2, "%qa" R3, "%kb2", "%kb3")

/* Zeroes 8 accumulators. */
#define RT_HTC_Z8(A) \
    "  mov.f32 " A "0, 0f00000000; mov.f32 " A "1, 0f00000000; mov.f32 " A "2, 0f00000000; mov.f32 " A "3, 0f00000000;\n" \
    "  mov.f32 " A "4, 0f00000000; mov.f32 " A "5, 0f00000000; mov.f32 " A "6, 0f00000000; mov.f32 " A "7, 0f00000000;\n"

/* ACC0..7 = (16 rows of the A set LO / HI) x (16 rows at BASE)^T over the padded width. */
#define RT_HTC_MMS_LO(V, ACC, BASE) \
    RT_HTC_Z8(ACC) "  mov.u32 %tc10, " BASE ";\n" RT_HTC_MS1(ACC, "0", "1", "2", "3", "0") \
    RT_HTC_MS1(ACC, "4", "5", "6", "7", "32") \
    RT_HTC_C(V, X4)(RT_HTC_MS1(ACC, "8", "9", "10", "11", "64") RT_HTC_MS1(ACC, "12", "13", "14", "15", "96"))
#define RT_HTC_MMS_HI(V, ACC, BASE) \
    RT_HTC_Z8(ACC) "  mov.u32 %tc10, " BASE ";\n" RT_HTC_MS1(ACC, "16", "17", "18", "19", "0") \
    RT_HTC_MS1(ACC, "20", "21", "22", "23", "32") \
    RT_HTC_C(V, X4)(RT_HTC_MS1(ACC, "24", "25", "26", "27", "64") RT_HTC_MS1(ACC, "28", "29", "30", "31", "96"))

/* ACC (n-tiles 2p, 2p + 1 at ACC 8p .. 8p + 7) += A(W .. W3 packed) B, B from the transposed tile at [%tc10 + 32p]. */
#define RT_HTC_MP1(ACC, A, I0, I1, I2, I3, I4, I5, I6, I7, OFF) \
    "  ldmatrix.sync.aligned.m8n8.x4.trans.shared.b16 {%kb4, %kb5, %kb6, %kb7}, [%tc10+" OFF "];\n" \
    RT_HTC_MMA(ACC I0, ACC I1, ACC I2, ACC I3, A "0", A "1", A "2", A "3", "%kb4", "%kb5") \
    RT_HTC_MMA(ACC I4, ACC I5, ACC I6, ACC I7, A "0", A "1", A "2", A "3", "%kb6", "%kb7")
#define RT_HTC_MMP(V, ACC, A, BASE) \
    "  mov.u32 %tc10, " BASE ";\n" \
    RT_HTC_MP1(ACC, A, "0", "1", "2", "3", "4", "5", "6", "7", "0") \
    RT_HTC_MP1(ACC, A, "8", "9", "10", "11", "12", "13", "14", "15", "32") \
    RT_HTC_C(V, X4)(RT_HTC_MP1(ACC, A, "16", "17", "18", "19", "20", "21", "22", "23", "64") \
                    RT_HTC_MP1(ACC, A, "24", "25", "26", "27", "28", "29", "30", "31", "96"))

/* Packs the 8 f32 of a two-n-tile accumulator into the m16k16 bf16 A fragment A0..A3 (cvt.rn: round to nearest even). */
#define RT_HTC_PACK(A, S) \
    "  cvt.rn.bf16x2.f32 " A "0, " S "1, " S "0; cvt.rn.bf16x2.f32 " A "1, " S "3, " S "2;\n" \
    "  cvt.rn.bf16x2.f32 " A "2, " S "5, " S "4; cvt.rn.bf16x2.f32 " A "3, " S "7, " S "6;\n"

/* Zeroes the 4 * DP / 8 accumulators of an output fragment set. */
#define RT_HTC_Z4(A, I0, I1, I2, I3) \
    "  mov.f32 " A I0 ", 0f00000000; mov.f32 " A I1 ", 0f00000000; mov.f32 " A I2 ", 0f00000000; mov.f32 " A I3 ", 0f00000000;\n"
#define RT_HTC_ZACC(V, A) \
    RT_HTC_Z4(A, "0", "1", "2", "3") RT_HTC_Z4(A, "4", "5", "6", "7") RT_HTC_Z4(A, "8", "9", "10", "11") \
    RT_HTC_Z4(A, "12", "13", "14", "15") \
    RT_HTC_C(V, X4)(RT_HTC_Z4(A, "16", "17", "18", "19") RT_HTC_Z4(A, "20", "21", "22", "23") \
                    RT_HTC_Z4(A, "24", "25", "26", "27") RT_HTC_Z4(A, "28", "29", "30", "31"))

/* Elementwise epilogues. Element I = 0..7 of a two-n-tile block: row g + 8 (I / 2 % 2), column 2t + I % 2 + 8 (I / 4).
 * Thread values per 16-column step: %tc20 rows left past the thread's first row, %tc21 columns left past its first
 * column, %tc22 the causal distance, %tl5 the rel-bias pointer of the thread's first element. XE keeps the
 * bounds / causal tests (edge blocks), XR the rel-bias add. Phase 1 sets %te I (valid) and prefetches the bias. */
#define RT_HTC_P1(I, KOE, T, BO, RO, CMP, XE, XR) \
    XE("  setp.gt.s32 %te" I ", %tc20, " RO "; setp.gt.s32 %te15, %tc21, " KOE "; and.pred %te" I ", %te" I ", %te15;\n" \
       "  setp." CMP ".s32 %te15, %tc22, " T "; or.pred %te15, %te15, %p38; and.pred %te" I ", %te" I ", %te15;\n") \
    XR(XE("  mov.f32 %tf" I ", 0f00000000; @%te" I " ld.global.nc.f32 %tf" I ", [%tl5" BO "];\n") \
       RT_HFF_NOT(XE)("  ld.global.nc.f32 %tf" I ", [%tl5" BO "];\n"))

/* Phase 1 with rows = queries (forward, dQ): causal when %tc22 = row - column >= T, bias at -4 T. */
#define RT_HTC_P1Q(XE, XR) \
    RT_HTC_P1("0", "0", "0", "+0", "0", "ge", XE, XR) RT_HTC_P1("1", "1", "1", "+-4", "0", "ge", XE, XR) \
    RT_HTC_P1("2", "0", "-8", "+32", "8", "ge", XE, XR) RT_HTC_P1("3", "1", "-7", "+28", "8", "ge", XE, XR) \
    RT_HTC_P1("4", "8", "8", "+-32", "0", "ge", XE, XR) RT_HTC_P1("5", "9", "9", "+-36", "0", "ge", XE, XR) \
    RT_HTC_P1("6", "8", "0", "+0", "8", "ge", XE, XR) RT_HTC_P1("7", "9", "1", "+-4", "8", "ge", XE, XR)

/* Phase 1 with rows = keys (dK / dV): causal when %tc22 = key - query <= T, bias at +4 T. */
#define RT_HTC_P1K(XE, XR) \
    RT_HTC_P1("0", "0", "0", "+0", "0", "le", XE, XR) RT_HTC_P1("1", "1", "1", "+4", "0", "le", XE, XR) \
    RT_HTC_P1("2", "0", "-8", "+-32", "8", "le", XE, XR) RT_HTC_P1("3", "1", "-7", "+-28", "8", "le", XE, XR) \
    RT_HTC_P1("4", "8", "8", "+32", "0", "le", XE, XR) RT_HTC_P1("5", "9", "9", "+36", "0", "le", XE, XR) \
    RT_HTC_P1("6", "8", "0", "+0", "8", "le", XE, XR) RT_HTC_P1("7", "9", "1", "+4", "8", "le", XE, XR)

/* s = scale * acc (+ bias) into %f24. */
#define RT_HTC_SV(I, XR) "  mul.rn.f32 %f24, %sc" I ", %f0;\n" XR("  add.rn.f32 %f24, %f24, %tf" I ";\n")

/* Forward element: W = SiLU(s) * norm in %sc I (0 when masked; bf16 rounding happens in RT_HTC_PACK). */
#define RT_HTC_F2(I, XE, XR) \
    RT_HTC_SV(I, XR) RT_HFF_SILU("%f24", "%f26") "  mul.rn.f32 %sc" I ", %f26, %f1;\n" \
    XE("  selp.f32 %sc" I ", %sc" I ", 0f00000000, %te" I ";\n")

/* dQ-pass element: dS_raw = dW * norm * SiLU'(s), dS = dS_raw * scale into %dw I (both 0 when masked); XR stages
 * dS_raw at [%tc57 + SO] for the diagonal sums. */
#define RT_HTC_Q2(I, SO, XE, XR) \
    RT_HTC_SV(I, XR) RT_HFF_SILUD("%f24", "%f28") \
    "  mul.rn.f32 %f29, %dw" I ", %f1; mul.rn.f32 %f29, %f29, %f28; mul.rn.f32 %dw" I ", %f29, %f0;\n" \
    XE("  selp.f32 %dw" I ", %dw" I ", 0f00000000, %te" I "; selp.f32 %f29, %f29, 0f00000000, %te" I ";\n") \
    XR("  st.shared.f32 [%tc57+" SO "], %f29;\n")

/* dK / dV-pass element: W^T = SiLU(s) * norm into %sc I and dS^T = dW * norm * SiLU'(s) * scale into %dw I. */
#define RT_HTC_K2(I, XE, XR) \
    RT_HTC_SV(I, XR) RT_HFF_SILU2("%f24", "%f26", "%f28") "  mul.rn.f32 %sc" I ", %f26, %f1;\n" \
    "  mul.rn.f32 %f29, %dw" I ", %f1; mul.rn.f32 %f29, %f29, %f28; mul.rn.f32 %dw" I ", %f29, %f0;\n" \
    XE("  selp.f32 %sc" I ", %sc" I ", 0f00000000, %te" I "; selp.f32 %dw" I ", %dw" I ", 0f00000000, %te" I ";\n")

/* Mode bodies (label LBL, exit XL) for RT_HTC_DISP. */
#define RT_HTC_FEM(LBL, XL, XE, XR) \
    LBL ":\n" RT_HTC_P1Q(XE, XR) RT_HTC_F2("0", XE, XR) RT_HTC_F2("1", XE, XR) RT_HTC_F2("2", XE, XR) \
    RT_HTC_F2("3", XE, XR) RT_HTC_F2("4", XE, XR) RT_HTC_F2("5", XE, XR) RT_HTC_F2("6", XE, XR) RT_HTC_F2("7", XE, XR) \
    "  bra " XL ";\n"
#define RT_HTC_QEM(LBL, XL, XE, XR) \
    LBL ":\n" RT_HTC_P1Q(XE, XR) RT_HTC_Q2("0", "0", XE, XR) RT_HTC_Q2("1", "4", XE, XR) RT_HTC_Q2("2", "2176", XE, XR) \
    RT_HTC_Q2("3", "2180", XE, XR) RT_HTC_Q2("4", "32", XE, XR) RT_HTC_Q2("5", "36", XE, XR) \
    RT_HTC_Q2("6", "2208", XE, XR) RT_HTC_Q2("7", "2212", XE, XR) "  bra " XL ";\n"
#define RT_HTC_KEM(LBL, XL, XE, XR) \
    LBL ":\n" RT_HTC_P1K(XE, XR) RT_HTC_K2("0", XE, XR) RT_HTC_K2("1", XE, XR) RT_HTC_K2("2", XE, XR) \
    RT_HTC_K2("3", XE, XR) RT_HTC_K2("4", XE, XR) RT_HTC_K2("5", XE, XR) RT_HTC_K2("6", XE, XR) RT_HTC_K2("7", XE, XR) \
    "  bra " XL ";\n"

/* Mode dispatch: interior blocks (%tp7: no bounds or causal test) or edge blocks, each with or without a rel bias. */
#define RT_HTC_DISP(P, MAC) \
    "  @!%tp7 bra " P "E;\n  @%p5 bra " P "IR;\n" \
    MAC(P "IN", P "X", RT_HFF_DROP, RT_HFF_DROP) MAC(P "IR", P "X", RT_HFF_DROP, RT_HFF_KEEP) \
    P "E:\n  @%p5 bra " P "ER;\n" \
    MAC(P "EN", P "X", RT_HFF_KEEP, RT_HFF_DROP) MAC(P "ER", P "X", RT_HFF_KEEP, RT_HFF_KEEP) \
    P "X:\n"

/* Non-finite check of the 16 staged rows at BB (a warp's diagonal block): FLAG = some bf16 has an all-ones exponent
 * (NaN / Inf). Lane l reads half (l % 2) of row l / 2. */
#define RT_HTC_NFW(R) \
    "  and.b32 %tc31, " R ", 0x7f80; setp.eq.u32 %tp11, %tc31, 0x7f80; or.pred %tp10, %tp10, %tp11;\n" \
    "  and.b32 %tc31, " R ", 0x7f800000; setp.eq.u32 %tp11, %tc31, 0x7f800000; or.pred %tp10, %tp10, %tp11;\n"
#define RT_HTC_NFL(OFF) \
    "  ld.shared.v4.b32 {%tc32, %tc33, %tc34, %tc35}, [%tc30+" OFF "];\n" \
    RT_HTC_NFW("%tc32") RT_HTC_NFW("%tc33") RT_HTC_NFW("%tc34") RT_HTC_NFW("%tc35")
#define RT_HTC_NF(V, BB, FLAG) \
    "  shr.u32 %tc30, %tc1, 1; mul.lo.u32 %tc30, %tc30, " RT_HTC_C(V, RS) "; and.b32 %tc31, %tc1, 1;\n" \
    "  mul.lo.u32 %tc31, %tc31, " RT_HTC_C(V, HALF) "; add.u32 %tc30, %tc30, %tc31; add.u32 %tc30, %tc30, " BB ";\n" \
    "  mov.pred %tp10, 0;\n" RT_HTC_NFL("0") RT_HTC_NFL("16") RT_HTC_C(V, X4)(RT_HTC_NFL("32") RT_HTC_NFL("48")) \
    "  vote.sync.any.pred " FLAG ", %tp10, 0xffffffff;\n"

/* Scalar path of a diagonal block: ACC += A B over the 16 columns k of A (packed bf16 fragments A0..A3), B row k at
 * BROW + k RS, skipping the masked pairs (CMP "le": k <= row, forward and dQ; "ge": k >= row, dK / dV). Element A[r][k]
 * comes from lane 4 (r % 8) + (k % 8) / 2 of fragment A0 / A1 (k < 8) or A2 / A3. */
#define RT_HTC_DS1(ACC, I0, I1, I2, I3, OFF) \
    "  ld.shared.b32 %tc51, [%tc49+" OFF "]; shl.b32 %tc52, %tc51, 16; mov.b32 %tf22, %tc52;\n" \
    "  and.b32 %tc52, %tc51, 0xffff0000; mov.b32 %tf23, %tc52;\n" \
    "  @%tp13 fma.rn.f32 " ACC I0 ", %tf20, %tf22, " ACC I0 "; @%tp13 fma.rn.f32 " ACC I1 ", %tf20, %tf23, " ACC I1 ";\n" \
    "  @%tp14 fma.rn.f32 " ACC I2 ", %tf21, %tf22, " ACC I2 "; @%tp14 fma.rn.f32 " ACC I3 ", %tf21, %tf23, " ACC I3 ";\n"
#define RT_HTC_DSC(V, P, ACC, A, BROW, CMP) \
    "  mov.u32 %tc40, 0;\n" \
    P "_L:\n" \
    "  setp.ge.u32 %tp12, %tc40, 16; @%tp12 bra " P "_E;\n" \
    "  and.b32 %tc41, %tc40, 7; shr.u32 %tc41, %tc41, 1; shl.b32 %tc42, %tc2, 2; add.u32 %tc41, %tc41, %tc42;\n" \
    "  shfl.sync.idx.b32 %tc43, " A "0, %tc41, 31, 0xffffffff; shfl.sync.idx.b32 %tc44, " A "2, %tc41, 31, 0xffffffff;\n" \
    "  shfl.sync.idx.b32 %tc45, " A "1, %tc41, 31, 0xffffffff; shfl.sync.idx.b32 %tc46, " A "3, %tc41, 31, 0xffffffff;\n" \
    "  setp.ge.u32 %tp12, %tc40, 8; selp.b32 %tc43, %tc44, %tc43, %tp12; selp.b32 %tc45, %tc46, %tc45, %tp12;\n" \
    "  and.b32 %tc47, %tc40, 1; setp.ne.u32 %tp12, %tc47, 0;\n" \
    "  shl.b32 %tc44, %tc43, 16; and.b32 %tc46, %tc43, 0xffff0000; selp.b32 %tc43, %tc46, %tc44, %tp12; mov.b32 %tf20, %tc43;\n" \
    "  shl.b32 %tc44, %tc45, 16; and.b32 %tc46, %tc45, 0xffff0000; selp.b32 %tc45, %tc46, %tc44, %tp12; mov.b32 %tf21, %tc45;\n" \
    "  add.u32 %tc48, %tc2, 8; setp." CMP ".u32 %tp13, %tc40, %tc2; setp." CMP ".u32 %tp14, %tc40, %tc48;\n" \
    "  mad.lo.u32 %tc49, %tc40, " RT_HTC_C(V, RS) ", " BROW "; shl.b32 %tc50, %tc3, 2; add.u32 %tc49, %tc49, %tc50;\n" \
    RT_HTC_DS1(ACC, "0", "1", "2", "3", "0") RT_HTC_DS1(ACC, "4", "5", "6", "7", "16") \
    RT_HTC_DS1(ACC, "8", "9", "10", "11", "32") RT_HTC_DS1(ACC, "12", "13", "14", "15", "48") \
    RT_HTC_C(V, X4)(RT_HTC_DS1(ACC, "16", "17", "18", "19", "64") RT_HTC_DS1(ACC, "20", "21", "22", "23", "80") \
                    RT_HTC_DS1(ACC, "24", "25", "26", "27", "96") RT_HTC_DS1(ACC, "28", "29", "30", "31", "112")) \
    "  add.u32 %tc40, %tc40, 1; bra " P "_L;\n" \
    P "_E:\n"

/* Output rows of the thread (sequence row %tc53 and %tc53 + 8, %tc20 rows left): %tl6 / %tl7 point at their column 2t
 * in BASE (element size 1 << LG), %tp12 / %tp13 = row in range. */
#define RT_HTC_SROW(BASE, LG) \
    "  add.s32 %tc39, %r16, %tc53; mul.wide.s32 %tl6, %tc39, %r18; add.s64 %tl6, %tl6, %rd14; shl.b32 %tc39, %tc3, 1;\n" \
    "  cvt.u64.u32 %tl7, %tc39; add.s64 %tl6, %tl6, %tl7; shl.b64 %tl6, %tl6, " LG "; add.s64 %tl6, %tl6, " BASE ";\n" \
    "  mul.wide.s32 %tl7, %r18, 8; shl.b64 %tl7, %tl7, " LG "; add.s64 %tl7, %tl7, %tl6;\n" \
    "  setp.gt.s32 %tp12, %tc20, 0; setp.gt.s32 %tp13, %tc20, 8;\n"
/* f32 (SF1) / bf16 (SB1) stores of n-tile n (columns 8n + 2t, + 1 < D, N8 = 8n, OFF its byte offset). */
#define RT_HTC_SF1(ACC, I0, I1, I2, I3, N8, OFF) \
    "  setp.gt.s32 %tp14, %r1, " N8 "; and.pred %tp15, %tp12, %tp14; and.pred %tp14, %tp13, %tp14;\n" \
    "  @%tp15 st.global.v2.f32 [%tl6+" OFF "], {" ACC I0 ", " ACC I1 "};\n" \
    "  @%tp14 st.global.v2.f32 [%tl7+" OFF "], {" ACC I2 ", " ACC I3 "};\n"
#define RT_HTC_SB1(ACC, I0, I1, I2, I3, N8, OFF) \
    "  setp.gt.s32 %tp14, %r1, " N8 "; and.pred %tp15, %tp12, %tp14; and.pred %tp14, %tp13, %tp14;\n" \
    "  cvt.rn.bf16x2.f32 %tc40, " ACC I1 ", " ACC I0 "; cvt.rn.bf16x2.f32 %tc41, " ACC I3 ", " ACC I2 ";\n" \
    "  @%tp15 st.global.b32 [%tl6+" OFF "], %tc40; @%tp14 st.global.b32 [%tl7+" OFF "], %tc41;\n"
#define RT_HTC_STF(V, BASE, ACC) \
    RT_HTC_SROW(BASE, "2") RT_HTC_SF1(ACC, "0", "1", "2", "3", "0", "0") RT_HTC_SF1(ACC, "4", "5", "6", "7", "8", "32") \
    RT_HTC_SF1(ACC, "8", "9", "10", "11", "16", "64") RT_HTC_SF1(ACC, "12", "13", "14", "15", "24", "96") \
    RT_HTC_C(V, X4)(RT_HTC_SF1(ACC, "16", "17", "18", "19", "32", "128") RT_HTC_SF1(ACC, "20", "21", "22", "23", "40", "160") \
                    RT_HTC_SF1(ACC, "24", "25", "26", "27", "48", "192") RT_HTC_SF1(ACC, "28", "29", "30", "31", "56", "224"))
#define RT_HTC_STB(V, BASE, ACC) \
    RT_HTC_SROW(BASE, "1") RT_HTC_SB1(ACC, "0", "1", "2", "3", "0", "0") RT_HTC_SB1(ACC, "4", "5", "6", "7", "8", "16") \
    RT_HTC_SB1(ACC, "8", "9", "10", "11", "16", "32") RT_HTC_SB1(ACC, "12", "13", "14", "15", "24", "48") \
    RT_HTC_C(V, X4)(RT_HTC_SB1(ACC, "16", "17", "18", "19", "32", "64") RT_HTC_SB1(ACC, "20", "21", "22", "23", "40", "80") \
                    RT_HTC_SB1(ACC, "24", "25", "26", "27", "48", "96") RT_HTC_SB1(ACC, "28", "29", "30", "31", "56", "112"))

/* Per 16-column step %tc25 with rows = queries (rows start %tc37, thread row %tc53, thread column base %tc54 =
 * k0 + 2t): %tc55 = 16 kk, %tc21 columns left, %tc22 = row - column, %tl5 rel-bias pointer, %tc58 = kk * 16 RS;
 * %tp7 = interior block (all 16 rows < L, all 16 keys < L and, for causal, below the diagonal). */
#define RT_HTC_KKQ(V) \
    "  shl.b32 %tc55, %tc25, 4; add.s32 %tc56, %tc54, %tc55; sub.s32 %tc21, %r17, %tc56; sub.s32 %tc22, %tc53, %tc56;\n" \
    "  add.s32 %tc57, %tc22, %r2; sub.s32 %tc57, %tc57, 1; mul.wide.s32 %tl5, %tc57, 4; add.s64 %tl5, %tl5, %rd15;\n" \
    "  mul.lo.u32 %tc58, %tc25, " RT_HTC_C(V, KB) ";\n" \
    "  add.s32 %tc61, %tc37, 16; setp.le.s32 %tp7, %tc61, %r17; add.s32 %tc61, %r32, %tc55; add.s32 %tc62, %tc61, 16;\n" \
    "  setp.le.s32 %tp8, %tc62, %r17; and.pred %tp7, %tp7, %tp8; add.s32 %tc62, %tc61, 15; setp.le.s32 %tp8, %tc62, %tc37;\n" \
    "  or.pred %tp8, %tp8, %p38; and.pred %tp7, %tp7, %tp8;\n"

/* Same with rows = keys (rows start %tc37 = k0 + 16w, thread key %tc53, thread query base %tc54 = q0 + 2t):
 * %tc22 = key - query, %tl5 = bias + 4 (max_S - 1 - %tc22); interior when the 16 queries are at or past the
 * warp's last key. */
#define RT_HTC_KKK(V) \
    "  shl.b32 %tc55, %tc25, 4; add.s32 %tc56, %tc54, %tc55; sub.s32 %tc21, %r17, %tc56; sub.s32 %tc22, %tc53, %tc56;\n" \
    "  sub.s32 %tc57, %r2, %tc22; sub.s32 %tc57, %tc57, 1; mul.wide.s32 %tl5, %tc57, 4; add.s64 %tl5, %tl5, %rd15;\n" \
    "  mul.lo.u32 %tc58, %tc25, " RT_HTC_C(V, KB) ";\n" \
    "  add.s32 %tc61, %tc37, 16; setp.le.s32 %tp7, %tc61, %r17; add.s32 %tc61, %r30, %tc55; add.s32 %tc62, %tc61, 16;\n" \
    "  setp.le.s32 %tp8, %tc62, %r17; and.pred %tp7, %tp7, %tp8; add.s32 %tc62, %tc37, 15; setp.ge.s32 %tp8, %tc61, %tc62;\n" \
    "  or.pred %tp8, %tp8, %p38; and.pred %tp7, %tp7, %tp8;\n"

/* 1. alien_hstu_tc_fwd_tN. Shared: Q at 0, K / V double buffers at TILE .. 5 TILE (%tc64 / %tc65 current,
 *    %tc66 / %tc67 next). One warp's work on the current key tile k0 = %r32: nks 16-key steps (keys < L; for the
 *    diagonal tile only the steps at or below the warp's rows). */
#define RT_HTC_FWD_TILE(V) \
    "  setp.ge.s32 %tp4, %tc37, %r17; @%tp4 bra FT_KN;\n" \
    "  sub.s32 %tc38, %r17, %r32; min.s32 %tc38, %tc38, 64; add.s32 %tc38, %tc38, 15; shr.s32 %tc38, %tc38, 4;\n" \
    "  setp.eq.s32 %tp5, %r32, %r30; and.pred %tp5, %tp5, %p3; add.u32 %tc39, %tc0, 1; @%tp5 min.s32 %tc38, %tc38, %tc39;\n" \
    "  mov.pred %tp6, 0; @!%tp5 bra FT_NF;\n" \
    "  mul.lo.u32 %tc39, %tc0, " RT_HTC_C(V, KB) "; add.u32 %tc39, %tc39, %tc65;\n" RT_HTC_NF(V, "%tc39", "%tp6") \
    "FT_NF:\n" \
    "  shl.b32 %tc54, %tc3, 1; add.s32 %tc54, %tc54, %r32; mov.u32 %tc25, 0;\n" \
    "FT_KK:\n" \
    "  .pragma \"nounroll\";\n" \
    "  setp.ge.s32 %tp4, %tc25, %tc38; @%tp4 bra FT_KN;\n" \
    RT_HTC_KKQ(V) \
    "  add.u32 %tc59, %tc64, %tc6; add.u32 %tc59, %tc59, %tc58;\n" RT_HTC_MMS_LO(V, "%sc", "%tc59") \
    RT_HTC_DISP("FTE", RT_HTC_FEM) RT_HTC_PACK("%wa", "%sc") \
    "  setp.eq.u32 %tp9, %tc25, %tc0; and.pred %tp9, %tp9, %tp6; @!%tp9 bra FT_MM;\n" \
    "  add.u32 %tc39, %tc65, %tc58;\n" RT_HTC_DSC(V, "FTD", "%oa", "%wa", "%tc39", "le") \
    "  bra FT_KX;\n" \
    "FT_MM:\n" \
    "  add.u32 %tc60, %tc65, %tc7; add.u32 %tc60, %tc60, %tc58;\n" RT_HTC_MMP(V, "%oa", "%wa", "%tc60") \
    "FT_KX:\n" \
    "  add.s32 %tc25, %tc25, 1; bra FT_KK;\n"

#define RT_HTC_FWD(NAME, V) \
    RT_HTC_HEAD(NAME, "4") \
    "  @%p7 bra FT_END;\n" \
    RT_HFF_NORM_BIAS RT_HTC_GEOM(V) \
    "  add.u32 %tc26, %tc4, " RT_HTC_C(V, TILE) "; add.u32 %tc27, %tc26, " RT_HTC_C(V, TILE) ";\n" \
    "  add.u32 %tc28, %tc27, " RT_HTC_C(V, TILE) "; add.u32 %tc29, %tc28, " RT_HTC_C(V, TILE) ";\n" \
    "  mov.u32 %r30, %ctaid.x; shl.b32 %r30, %r30, 6; mov.u32 %r34, %nctaid.x; shl.b32 %r34, %r34, 6;\n" \
    "FT_QT:\n" \
    "  setp.ge.s32 %p8, %r30, %r17; @%p8 bra FT_END;\n" \
    "  bar.sync 0;\n" \
    "  add.s32 %r33, %r30, 64; min.s32 %r33, %r33, %r17; selp.b32 %r33, %r33, %r17, %p3; mov.u32 %r32, 0;\n" \
    RT_HTC_LDT(V, "%r30", "%rd0", "%tc4") RT_HTC_LDT(V, "%r32", "%rd1", "%tc26") RT_HTC_LDT(V, "%r32", "%rd2", "%tc27") \
    "  cp.async.commit_group;\n" \
    RT_HTC_ZACC(V, "%oa") \
    "  mov.u32 %tc64, %tc26; mov.u32 %tc65, %tc27; mov.u32 %tc66, %tc28; mov.u32 %tc67, %tc29;\n" \
    "  shl.b32 %tc37, %tc0, 4; add.s32 %tc37, %tc37, %r30; add.s32 %tc53, %tc37, %tc2; sub.s32 %tc20, %r17, %tc53;\n" \
    "FT_KT:\n" \
    "  setp.ge.s32 %p8, %r32, %r33; @%p8 bra FT_ST;\n" \
    "  add.s32 %tc36, %r32, 64; setp.lt.s32 %tp3, %tc36, %r33; @!%tp3 bra FT_W0;\n" \
    RT_HTC_LDT(V, "%tc36", "%rd1", "%tc66") RT_HTC_LDT(V, "%tc36", "%rd2", "%tc67") \
    "  cp.async.commit_group; cp.async.wait_group 1; bra FT_W1;\n" \
    "FT_W0:\n" \
    "  cp.async.wait_group 0;\n" \
    "FT_W1:\n" \
    "  bar.sync 0;\n" \
    "  setp.ne.s32 %tp4, %r32, 0; @%tp4 bra FT_QD;\n" RT_HTC_LDA_LO(V, "%tc4") \
    "FT_QD:\n" \
    RT_HTC_FWD_TILE(V) \
    "FT_KN:\n" \
    "  bar.sync 0;\n" \
    "  mov.u32 %tc39, %tc64; mov.u32 %tc64, %tc66; mov.u32 %tc66, %tc39;\n" \
    "  mov.u32 %tc39, %tc65; mov.u32 %tc65, %tc67; mov.u32 %tc67, %tc39;\n" \
    "  add.s32 %r32, %r32, 64; bra FT_KT;\n" \
    "FT_ST:\n" \
    RT_HTC_STB(V, "%rd5", "%oa") \
    "  add.s32 %r30, %r30, %r34; bra FT_QT;\n" \
    "FT_END: ret;\n" \
    "}\n\n"

/* Rel-bias diagonal pass of the dQ kernel over the staged dS_raw tile (stride 68 floats): thread d < 127 sums
 * diagonal r - c = d - 63 over its valid rows in row order (rows < L - q0, columns < L - k0, causal columns at
 * or below the row) and adds the sum into the block's diagonal array at (q0 - k0) + (r - c) + max_S - 1. */
#define RT_HTC_DIAG \
    "  setp.lt.u32 %tp12, %r12, 127; sub.s32 %tc40, %r12, 63; max.s32 %tc41, %tc40, 0; add.s32 %tc42, %tc40, 64;\n" \
    "  min.s32 %tc42, %tc42, 64; sub.s32 %tc43, %r17, %r30; min.s32 %tc42, %tc42, %tc43; sub.s32 %tc43, %r17, %r32;\n" \
    "  add.s32 %tc43, %tc43, %tc40; min.s32 %tc42, %tc42, %tc43; sub.s32 %tc43, %r32, %r30; setp.lt.s32 %tp13, %tc40, %tc43;\n" \
    "  and.pred %tp13, %tp13, %p3; @%tp13 mov.u32 %tc42, 0; @!%tp12 mov.u32 %tc42, 0;\n" \
    "  mov.f32 %tf20, 0f00000000; mad.lo.u32 %tc44, %tc41, 272, %tc29; sub.s32 %tc45, %tc41, %tc40; shl.b32 %tc45, %tc45, 2;\n" \
    "  add.u32 %tc44, %tc44, %tc45;\n" \
    "DG_L:\n" \
    "  .pragma \"nounroll\";\n" \
    "  setp.ge.s32 %tp14, %tc41, %tc42; @%tp14 bra DG_E;\n" \
    "  ld.shared.f32 %tf21, [%tc44]; add.rn.f32 %tf20, %tf20, %tf21; add.u32 %tc44, %tc44, 276; add.s32 %tc41, %tc41, 1;\n" \
    "  bra DG_L;\n" \
    "DG_E:\n" \
    "  sub.s32 %tc46, %r30, %r32; add.s32 %tc46, %tc46, %tc40; add.s32 %tc46, %tc46, %r2; sub.s32 %tc46, %tc46, 1;\n" \
    "  setp.ge.s32 %tp14, %tc46, 0; and.pred %tp14, %tp14, %tp12; setp.lt.s32 %tp15, %tc46, %r22; and.pred %tp14, %tp14, %tp15;\n" \
    "  shl.b32 %tc46, %tc46, 2; add.u32 %tc46, %tc46, %tc68;\n" \
    "  @%tp14 ld.shared.f32 %tf21, [%tc46]; @%tp14 add.rn.f32 %tf21, %tf21, %tf20; @%tp14 st.shared.f32 [%tc46], %tf21;\n"

/* One warp's dQ work on key tile k0 = %r32 (Q at %tc4, dO at %tc26, K at %tc27, V at %tc28, staging at %tc29). */
#define RT_HTC_DQ_TILE(V) \
    "  setp.ge.s32 %tp4, %tc37, %r17; @%tp4 bra DT_KD;\n" \
    "  sub.s32 %tc38, %r17, %r32; min.s32 %tc38, %tc38, 64; add.s32 %tc38, %tc38, 15; shr.s32 %tc38, %tc38, 4;\n" \
    "  setp.eq.s32 %tp5, %r32, %r30; and.pred %tp5, %tp5, %p3; add.u32 %tc39, %tc0, 1; @%tp5 min.s32 %tc38, %tc38, %tc39;\n" \
    "  mov.pred %tp6, 0; @!%tp5 bra DT_NF;\n" \
    "  mul.lo.u32 %tc39, %tc0, " RT_HTC_C(V, KB) "; add.u32 %tc39, %tc39, %tc27;\n" RT_HTC_NF(V, "%tc39", "%tp6") \
    "DT_NF:\n" \
    "  shl.b32 %tc54, %tc3, 1; add.s32 %tc54, %tc54, %r32; mov.u32 %tc25, 0;\n" \
    "DT_KK:\n" \
    "  .pragma \"nounroll\";\n" \
    "  setp.ge.s32 %tp4, %tc25, %tc38; @%tp4 bra DT_KD;\n" \
    RT_HTC_KKQ(V) \
    "  add.u32 %tc59, %tc27, %tc6; add.u32 %tc59, %tc59, %tc58;\n" RT_HTC_MMS_LO(V, "%sc", "%tc59") \
    "  add.u32 %tc59, %tc28, %tc6; add.u32 %tc59, %tc59, %tc58;\n" RT_HTC_MMS_HI(V, "%dw", "%tc59") \
    "  shl.b32 %tc57, %tc55, 2; add.u32 %tc57, %tc57, %tc23;\n" \
    RT_HTC_DISP("DTE", RT_HTC_QEM) RT_HTC_PACK("%wa", "%dw") \
    "  setp.eq.u32 %tp9, %tc25, %tc0; and.pred %tp9, %tp9, %tp6; @!%tp9 bra DT_MM;\n" \
    "  add.u32 %tc39, %tc27, %tc58;\n" RT_HTC_DSC(V, "DTD", "%oa", "%wa", "%tc39", "le") \
    "  bra DT_KX;\n" \
    "DT_MM:\n" \
    "  add.u32 %tc60, %tc27, %tc7; add.u32 %tc60, %tc60, %tc58;\n" RT_HTC_MMP(V, "%oa", "%wa", "%tc60") \
    "DT_KX:\n" \
    "  add.s32 %tc25, %tc25, 1; bra DT_KK;\n" \
    "DT_KD:\n"

/* 2. alien_hstu_tc_dq_tN: dQ (f32) and the rel-bias partial rows. Shared: Q, dO, K, V tiles, the dS_raw staging
 *    tile (64 x 68 floats) and the diagonal array (2 max_S - 1 floats). */
#define RT_HTC_DQ(NAME, V) \
    RT_HTC_HEAD(NAME, "3") \
    RT_HFF_NORM_BIAS RT_HTC_GEOM(V) \
    "  add.u32 %tc26, %tc4, " RT_HTC_C(V, TILE) "; add.u32 %tc27, %tc26, " RT_HTC_C(V, TILE) ";\n" \
    "  add.u32 %tc28, %tc27, " RT_HTC_C(V, TILE) "; add.u32 %tc29, %tc28, " RT_HTC_C(V, TILE) "; add.u32 %tc68, %tc29, 17408;\n" \
    "  @!%p5 bra DT_Z1; mov.u32 %tc40, %r12;\n" \
    "DT_Z0:\n" \
    "  setp.ge.s32 %p8, %tc40, %r22; @%p8 bra DT_Z1; shl.b32 %tc41, %tc40, 2; add.u32 %tc41, %tc41, %tc68;\n" \
    "  st.shared.f32 [%tc41], 0f00000000; add.u32 %tc40, %tc40, 128; bra DT_Z0;\n" \
    "DT_Z1:\n" \
    "  @%p7 bra DT_FL;\n" \
    "  shl.b32 %tc23, %tc0, 4; add.u32 %tc23, %tc23, %tc2; mul.lo.u32 %tc23, %tc23, 272; shl.b32 %tc39, %tc3, 3;\n" \
    "  add.u32 %tc23, %tc23, %tc39; add.u32 %tc23, %tc23, %tc29;\n" \
    "  mov.u32 %r30, %ctaid.x; shl.b32 %r30, %r30, 6; mov.u32 %r34, %nctaid.x; shl.b32 %r34, %r34, 6;\n" \
    "DT_QT:\n" \
    "  setp.ge.s32 %p8, %r30, %r17; @%p8 bra DT_FL;\n" \
    "  bar.sync 0;\n" \
    "  add.s32 %r33, %r30, 64; min.s32 %r33, %r33, %r17; selp.b32 %r33, %r33, %r17, %p3; mov.u32 %r32, 0;\n" \
    RT_HTC_LDT(V, "%r30", "%rd0", "%tc4") RT_HTC_LDT(V, "%r30", "%rd6", "%tc26") \
    RT_HTC_LDT(V, "%r32", "%rd1", "%tc27") RT_HTC_LDT(V, "%r32", "%rd2", "%tc28") \
    "  cp.async.commit_group; cp.async.wait_group 0; bar.sync 0;\n" \
    RT_HTC_LDA_LO(V, "%tc4") RT_HTC_LDA_HI(V, "%tc26") RT_HTC_ZACC(V, "%oa") \
    "  shl.b32 %tc37, %tc0, 4; add.s32 %tc37, %tc37, %r30; add.s32 %tc53, %tc37, %tc2; sub.s32 %tc20, %r17, %tc53;\n" \
    "  bra DT_K0;\n" \
    "DT_KT:\n" \
    "  setp.ge.s32 %p8, %r32, %r33; @%p8 bra DT_ST;\n" \
    "  bar.sync 0;\n" \
    RT_HTC_LDT(V, "%r32", "%rd1", "%tc27") RT_HTC_LDT(V, "%r32", "%rd2", "%tc28") \
    "  cp.async.commit_group; cp.async.wait_group 0; bar.sync 0;\n" \
    "DT_K0:\n" \
    RT_HTC_DQ_TILE(V) \
    "  @!%p5 bra DT_KN;\n" \
    "  bar.sync 0;\n" RT_HTC_DIAG \
    "DT_KN:\n" \
    "  add.s32 %r32, %r32, 64; bra DT_KT;\n" \
    "DT_ST:\n" \
    RT_HTC_STF(V, "%rd5", "%oa") \
    "  add.s32 %r30, %r30, %r34; bra DT_QT;\n" \
    "DT_FL:\n" \
    "  @!%p5 bra DT_END;\n" \
    "  bar.sync 0;\n" \
    "  mov.u32 %tc40, %nctaid.z; mul.lo.s32 %tc40, %tc40, %r13; add.s32 %tc40, %tc40, %r14; mov.u32 %tc41, %nctaid.x;\n" \
    "  mov.u32 %tc42, %ctaid.x; mul.wide.s32 %tl6, %tc40, %tc41; cvt.u64.u32 %tl7, %tc42; add.s64 %tl6, %tl6, %tl7;\n" \
    "  cvt.s64.s32 %tl7, %r22; mul.lo.s64 %tl6, %tl6, %tl7; shl.b64 %tl6, %tl6, 2; add.s64 %tl6, %tl6, %rd7;\n" \
    "  mov.u32 %tc40, %r12;\n" \
    "DT_F0:\n" \
    "  setp.ge.s32 %p8, %tc40, %r22; @%p8 bra DT_END; shl.b32 %tc41, %tc40, 2; add.u32 %tc42, %tc41, %tc68;\n" \
    "  ld.shared.f32 %tf20, [%tc42]; cvt.u64.u32 %tl7, %tc41; add.s64 %tl7, %tl7, %tl6; st.global.f32 [%tl7], %tf20;\n" \
    "  add.u32 %tc40, %tc40, 128; bra DT_F0;\n" \
    "DT_END: ret;\n" \
    "}\n\n"

/* One warp's dK / dV work on query tile q0 = %r30 (K at %tc4, V at %tc26, Q at %tc27, dO at %tc28): query steps
 * from the warp's diagonal block (diagonal tile) or 0 up to the live 16-query steps. */
#define RT_HTC_DKV_TILE(V) \
    "  setp.ge.s32 %tp4, %tc37, %r17; @%tp4 bra DV_QN;\n" \
    "  sub.s32 %tc38, %r17, %r30; min.s32 %tc38, %tc38, 64; add.s32 %tc38, %tc38, 15; shr.s32 %tc38, %tc38, 4;\n" \
    "  setp.eq.s32 %tp5, %r30, %r32; and.pred %tp5, %tp5, %p3; mov.u32 %tc25, 0; @%tp5 mov.u32 %tc25, %tc0;\n" \
    "  mov.pred %tp6, 0; @!%tp5 bra DV_NF;\n" \
    "  mul.lo.u32 %tc39, %tc0, " RT_HTC_C(V, KB) "; add.u32 %tc63, %tc39, %tc27;\n" RT_HTC_NF(V, "%tc63", "%tp6") \
    "  add.u32 %tc63, %tc39, %tc28;\n" RT_HTC_NF(V, "%tc63", "%tp8") "  or.pred %tp6, %tp6, %tp8;\n" \
    "DV_NF:\n" \
    "  shl.b32 %tc54, %tc3, 1; add.s32 %tc54, %tc54, %r30;\n" \
    "DV_KK:\n" \
    "  .pragma \"nounroll\";\n" \
    "  setp.ge.s32 %tp4, %tc25, %tc38; @%tp4 bra DV_QN;\n" \
    RT_HTC_KKK(V) \
    "  add.u32 %tc59, %tc27, %tc6; add.u32 %tc59, %tc59, %tc58;\n" RT_HTC_MMS_LO(V, "%sc", "%tc59") \
    "  add.u32 %tc59, %tc28, %tc6; add.u32 %tc59, %tc59, %tc58;\n" RT_HTC_MMS_HI(V, "%dw", "%tc59") \
    RT_HTC_DISP("DVE", RT_HTC_KEM) RT_HTC_PACK("%wa", "%sc") RT_HTC_PACK("%wb", "%dw") \
    "  setp.eq.u32 %tp9, %tc25, %tc0; and.pred %tp9, %tp9, %tp6; @!%tp9 bra DV_MM;\n" \
    "  add.u32 %tc39, %tc28, %tc58;\n" RT_HTC_DSC(V, "DVA", "%oa", "%wa", "%tc39", "ge") \
    "  add.u32 %tc39, %tc27, %tc58;\n" RT_HTC_DSC(V, "DVB", "%ob", "%wb", "%tc39", "ge") \
    "  bra DV_KX;\n" \
    "DV_MM:\n" \
    "  add.u32 %tc60, %tc28, %tc7; add.u32 %tc60, %tc60, %tc58;\n" RT_HTC_MMP(V, "%oa", "%wa", "%tc60") \
    "  add.u32 %tc60, %tc27, %tc7; add.u32 %tc60, %tc60, %tc58;\n" RT_HTC_MMP(V, "%ob", "%wb", "%tc60") \
    "DV_KX:\n" \
    "  add.s32 %tc25, %tc25, 1; bra DV_KK;\n"

/* 3. alien_hstu_tc_dkv_tN: dK = dS^T Q and dV = W^T dO (f32) for 64 stationary keys over 64-query tiles. Shared: K,
 *    V, Q, dO tiles. */
#define RT_HTC_DKV(NAME, V) \
    RT_HTC_HEAD(NAME, "2") \
    "  @%p7 bra DV_END;\n" \
    RT_HFF_NORM_BIAS RT_HTC_GEOM(V) \
    "  add.u32 %tc26, %tc4, " RT_HTC_C(V, TILE) "; add.u32 %tc27, %tc26, " RT_HTC_C(V, TILE) ";\n" \
    "  add.u32 %tc28, %tc27, " RT_HTC_C(V, TILE) ";\n" \
    "  mul.wide.s32 %rd56, %r19, %r18; shl.b64 %rd56, %rd56, 2; add.s64 %rd57, %rd56, %rd56; add.s64 %rd56, %rd56, %rd5;\n" \
    "  add.s64 %rd57, %rd57, %rd5;\n" \
    "  mov.u32 %r32, %ctaid.x; shl.b32 %r32, %r32, 6; mov.u32 %r34, %nctaid.x; shl.b32 %r34, %r34, 6;\n" \
    "DV_KT:\n" \
    "  setp.ge.s32 %p8, %r32, %r17; @%p8 bra DV_END;\n" \
    "  bar.sync 0;\n" \
    "  selp.b32 %r30, %r32, 0, %p3;\n" \
    RT_HTC_LDT(V, "%r32", "%rd1", "%tc4") RT_HTC_LDT(V, "%r32", "%rd2", "%tc26") \
    RT_HTC_LDT(V, "%r30", "%rd0", "%tc27") RT_HTC_LDT(V, "%r30", "%rd6", "%tc28") \
    "  cp.async.commit_group; cp.async.wait_group 0; bar.sync 0;\n" \
    RT_HTC_LDA_LO(V, "%tc4") RT_HTC_LDA_HI(V, "%tc26") RT_HTC_ZACC(V, "%oa") RT_HTC_ZACC(V, "%ob") \
    "  shl.b32 %tc37, %tc0, 4; add.s32 %tc37, %tc37, %r32; add.s32 %tc53, %tc37, %tc2; sub.s32 %tc20, %r17, %tc53;\n" \
    "  bra DV_Q0;\n" \
    "DV_QT:\n" \
    "  setp.ge.s32 %p8, %r30, %r17; @%p8 bra DV_ST;\n" \
    "  bar.sync 0;\n" \
    RT_HTC_LDT(V, "%r30", "%rd0", "%tc27") RT_HTC_LDT(V, "%r30", "%rd6", "%tc28") \
    "  cp.async.commit_group; cp.async.wait_group 0; bar.sync 0;\n" \
    "DV_Q0:\n" \
    RT_HTC_DKV_TILE(V) \
    "DV_QN:\n" \
    "  add.s32 %r30, %r30, 64; bra DV_QT;\n" \
    "DV_ST:\n" \
    RT_HTC_STF(V, "%rd56", "%ob") RT_HTC_STF(V, "%rd57", "%oa") \
    "  add.s32 %r32, %r32, %r34; bra DV_KT;\n" \
    "DV_END: ret;\n" \
    "}\n\n"

/* The 6 CR8 Tensor-Core entries (their own .extern alias of the dynamic shared window). */
#define RT_CUDA_HSTU_TC_PTX_SRC \
    ".extern .shared .align 16 .b8 smem_htc[];\n\n" \
    RT_HTC_FWD("alien_hstu_tc_fwd_t2", t2) RT_HTC_FWD("alien_hstu_tc_fwd_t4", t4) \
    RT_HTC_DQ("alien_hstu_tc_dq_t2", t2) RT_HTC_DQ("alien_hstu_tc_dq_t4", t4) \
    RT_HTC_DKV("alien_hstu_tc_dkv_t2", t2) RT_HTC_DKV("alien_hstu_tc_dkv_t4", t4)

/* The 12 CR6 entries. */
#define RT_CUDA_HSTU_FF_PTX_SRC \
    ".extern .shared .align 16 .b8 smem_hff[];\n\n" \
    RT_HFF_FWD("alien_hstu_ff_fwd_r2", r2, RT_HFF_DROP, RT_HFF_DROP, "2") \
    RT_HFF_FWD("alien_hstu_ff_fwd_r4", r4, RT_HFF_KEEP, RT_HFF_DROP, "2") \
    RT_HFF_FWD("alien_hstu_ff_fwd_r8", r8, RT_HFF_KEEP, RT_HFF_KEEP, "1") \
    RT_HFF_DQ("alien_hstu_ff_dq_r2", r2, RT_HFF_DROP, RT_HFF_DROP, "2") \
    RT_HFF_DQ("alien_hstu_ff_dq_r4", r4, RT_HFF_KEEP, RT_HFF_DROP, "2") \
    RT_HFF_DQ("alien_hstu_ff_dq_r8", r8, RT_HFF_KEEP, RT_HFF_KEEP, "1") \
    RT_HFF_DKV("alien_hstu_ff_dkv_r2", r2, RT_HFF_DROP, RT_HFF_DROP, "2") \
    RT_HFF_DKV("alien_hstu_ff_dkv_r4", r4, RT_HFF_KEEP, RT_HFF_DROP, "2") \
    RT_HFF_DKV("alien_hstu_ff_dkv_r8", r8, RT_HFF_KEEP, RT_HFF_KEEP, "1") \
    RT_HFF_DBREL RT_HFF_DBDENSE RT_HFF_PREP

/* The body appended to RT_CUDA_PLAN_RECSYS_PTX: inside the runtime (rt_common.h included first) the CR6 and CR8
 * entries; a standalone include (the CR6 libc-only extractor) keeps exactly the 12 CR6 entries, and the CR8 test
 * certifies RT_CUDA_HSTU_TC_PTX_SRC on its own. */
#if defined(ALIEN_ML_RT_COMMON_H)
#define RT_CUDA_HSTU_FAST_PTX_SRC RT_CUDA_HSTU_FF_PTX_SRC RT_CUDA_HSTU_TC_PTX_SRC
#else
#define RT_CUDA_HSTU_FAST_PTX_SRC RT_CUDA_HSTU_FF_PTX_SRC
#endif

#endif /* RT_CUDA_HSTU_FAST_PTX_DONE */

/* -------------------------------------------------------------------------
 * Part 2: per-session function binding (needs rt_common.h; compiled with the PTX-only build too).
 * ------------------------------------------------------------------------- */
#if defined(ALIEN_ML_RT_COMMON_H) && !defined(RT_CUDA_HSTU_FAST_BIND_DONE)
#define RT_CUDA_HSTU_FAST_BIND_DONE 1

/* Column variants: r2 (D <= 32), r4 (D <= 64), r8 (D <= 128). */
#define RT_HSTU_FAST_NV 3

/* CR8-W3 Tensor-Core variants: t2 (D <= 32), t4 (D <= 64). */
#define RT_HSTU_TC_NV 2

typedef struct RtHstuFastFns {
    CUfunction fwd[RT_HSTU_FAST_NV], dq[RT_HSTU_FAST_NV], dkv[RT_HSTU_FAST_NV], dbrel, dbdense, prep;
    unsigned vmask; /* bit v: variant v got its dynamic shared-memory opt-in on this device */
    CUfunction tfwd[RT_HSTU_TC_NV], tdq[RT_HSTU_TC_NV], tdkv[RT_HSTU_TC_NV]; /* CR8-W3 */
    unsigned tmask; /* bit t: Tensor-Core variant t resolved and got its shared-memory opt-in */
    int sms, smem_sm; /* SM count and shared memory per SM (bytes); 0 when the driver cannot say */
} RtHstuFastFns;

/* Per-session function cache, same contract as g_rt_tbe_fast: rt_hstu_fast_bind refreshes a session's
 * entry on every load of the plan_recsys module, rt_hstu_fast_unbind drops it on rt_cuda_shutdown, and
 * an entry matches only while (st, context, module) is that live triple. An evicted or stale entry is
 * rebound on demand by rt_hstu_fast_select, so the 16-slot capacity bounds memory, never availability. */
typedef struct RtHstuFastEnt {
    const RtState *st;
    CUcontext ctx;
    CUmodule mod;
    RtHstuFastFns fn;
} RtHstuFastEnt;

#define RT_HSTU_FAST_ENTS 16
static RtHstuFastEnt g_rt_hstu_fast[RT_HSTU_FAST_ENTS];
static unsigned g_rt_hstu_fast_next;
static pthread_mutex_t g_rt_hstu_fast_mu = PTHREAD_MUTEX_INITIALIZER;

/* Tile row stride (bytes) and the largest dynamic shared memory each kernel of variant v can use
 * (the dQ pass adds the rel-bias diagonal array, at most 2 * 2048 - 1 floats). */
static inline unsigned rt_hstu_fast_tile(int v) { return 64u * 16u * (4u * (2u << v) + 1u); }
static inline unsigned rt_hstu_fast_vreg(int v) { return rt_hstu_fast_tile(v) > 17408u ? rt_hstu_fast_tile(v) : 17408u; }
static inline unsigned rt_hstu_fast_smem_fwd(int v) { return 3u * rt_hstu_fast_tile(v) + 17408u; }
static inline unsigned rt_hstu_fast_smem_dq(int v, unsigned nbl) {
    return 3u * rt_hstu_fast_tile(v) + rt_hstu_fast_vreg(v) + ((nbl * 4u + 15u) & ~15u);
}
static inline unsigned rt_hstu_fast_smem_dkv(int v) { return 3u * rt_hstu_fast_tile(v) + 18432u; }
#define RT_HSTU_FAST_MAX_NBL 4095u

/* Tensor-Core tiles (64 rows of 2 DP + 16 bytes) and the dynamic shared memory of each kernel: forward Q + two K / V
 * buffers; dQ Q, dO, K, V plus, for a rel bias, the 64 x 68 dS_raw staging tile and the diagonal array; dK / dV K,
 * V, Q, dO. */
static inline unsigned rt_hstu_tc_tile(int t) { return 64u * (t ? 144u : 80u); }
static inline unsigned rt_hstu_tc_smem_fwd(int t) { return 5u * rt_hstu_tc_tile(t); }
static inline unsigned rt_hstu_tc_smem_dq(int t, unsigned nbl) {
    return 4u * rt_hstu_tc_tile(t) + (nbl ? 17408u + ((nbl * 4u + 15u) & ~15u) : 0u);
}
static inline unsigned rt_hstu_tc_smem_dkv(int t) { return 4u * rt_hstu_tc_tile(t); }

/* ALIEN_ML_HSTU_TC: 0 = never the Tensor-Core kernels, 1 (default) = for every eligible bf16 call, 2 = like 1 but an
 * eligible call fails when they are unavailable. Applies only when the fast path itself runs (ALIEN_ML_HSTU_FAST). */
__attribute__((unused)) static int rt_hstu_tc_mode(void) {
    const char *e = getenv("ALIEN_ML_HSTU_TC");
    if (!e || !e[0]) return 1;
    if (e[0] == '0' && !e[1]) return 0;
    if (e[0] == '2' && !e[1]) return 2;
    return 1;
}

/* ALIEN_ML_HSTU_FAST: 0 = alien_pr_hstu_* kernels only, 1 (default) = fast kernels when eligible and
 * rt_hstu_fast_prefer expects them to win, 2 = fast kernels for every eligible call (an eligible call
 * fails instead of silently using the alien_pr_hstu_* kernels). */
__attribute__((unused)) static int rt_hstu_fast_mode(void) {
    const char *e = getenv("ALIEN_ML_HSTU_FAST");
    if (!e || !e[0]) return 1;
    if (e[0] == '0' && !e[1]) return 0;
    if (e[0] == '2' && !e[1]) return 2;
    return 1;
}

/* Opts the three kernels of variant v into their shared-memory sizes; false when the device (or a
 * driver without cuFuncSetAttribute) cannot give a block that much. */
__attribute__((unused)) static bool rt_hstu_fast_optin(RtState *st, const RtHstuFastFns *fn, int v) {
    CUresult (*set_attr)(CUfunction, int, int) = NULL;
    void *sym = st->cu.dl_handle ? dlsym(st->cu.dl_handle, "cuFuncSetAttribute") : NULL;
    memcpy(&set_attr, &sym, sizeof(set_attr));
    if (!set_attr) return false;
    /* 8 == CU_FUNC_ATTRIBUTE_MAX_DYNAMIC_SHARED_SIZE_BYTES. */
    return set_attr(fn->fwd[v], 8, (int)rt_hstu_fast_smem_fwd(v)) == CUDA_SUCCESS &&
           set_attr(fn->dq[v], 8, (int)rt_hstu_fast_smem_dq(v, RT_HSTU_FAST_MAX_NBL)) == CUDA_SUCCESS &&
           set_attr(fn->dkv[v], 8, (int)rt_hstu_fast_smem_dkv(v)) == CUDA_SUCCESS;
}

/* Resolves Tensor-Core variant t (optional entries: a module without them keeps the CR6 kernels) and opts it into its
 * largest shared memory (dQ with the largest rel-bias diagonal array). */
__attribute__((unused)) static bool rt_hstu_tc_resolve(RtState *st, RtHstuFastFns *fn, CUmodule mod, int t) {
    static const char *const tn[RT_HSTU_TC_NV] = { "t2", "t4" };
    char name[64];
    snprintf(name, sizeof(name), "alien_hstu_tc_fwd_%s", tn[t]);
    bool ok = st->cu.cuModuleGetFunction(&fn->tfwd[t], mod, name) == CUDA_SUCCESS && fn->tfwd[t];
    snprintf(name, sizeof(name), "alien_hstu_tc_dq_%s", tn[t]);
    ok = ok && st->cu.cuModuleGetFunction(&fn->tdq[t], mod, name) == CUDA_SUCCESS && fn->tdq[t];
    snprintf(name, sizeof(name), "alien_hstu_tc_dkv_%s", tn[t]);
    ok = ok && st->cu.cuModuleGetFunction(&fn->tdkv[t], mod, name) == CUDA_SUCCESS && fn->tdkv[t];
    CUresult (*set_attr)(CUfunction, int, int) = NULL;
    void *sym = ok && st->cu.dl_handle ? dlsym(st->cu.dl_handle, "cuFuncSetAttribute") : NULL;
    memcpy(&set_attr, &sym, sizeof(set_attr));
    /* 8 == CU_FUNC_ATTRIBUTE_MAX_DYNAMIC_SHARED_SIZE_BYTES. */
    return ok && set_attr && set_attr(fn->tfwd[t], 8, (int)rt_hstu_tc_smem_fwd(t)) == CUDA_SUCCESS &&
           set_attr(fn->tdq[t], 8, (int)rt_hstu_tc_smem_dq(t, RT_HSTU_FAST_MAX_NBL)) == CUDA_SUCCESS &&
           set_attr(fn->tdkv[t], 8, (int)rt_hstu_tc_smem_dkv(t)) == CUDA_SUCCESS;
}

/* Resolves the fast entries of a freshly loaded plan_recsys module for st (called by
 * rt_cuda_ensure_plan_recsys_mod, and by rt_hstu_fast_select on a miss) and opts each variant into its
 * shared memory. A module without them leaves st with no entry. Returns whether all 12 resolved; out
 * (optional) receives them even if a later bind evicts the entry. */
__attribute__((unused)) static bool rt_hstu_fast_bind(RtState *st, CUmodule mod, RtHstuFastFns *out) {
    static const char *const vn[RT_HSTU_FAST_NV] = { "r2", "r4", "r8" };
    RtHstuFastFns fn;
    memset(&fn, 0, sizeof(fn));
    bool ok = mod != NULL && st->cu.cuModuleGetFunction != NULL;
    char name[64];
    for (int v = 0; ok && v < RT_HSTU_FAST_NV; ++v) {
        snprintf(name, sizeof(name), "alien_hstu_ff_fwd_%s", vn[v]);
        ok = st->cu.cuModuleGetFunction(&fn.fwd[v], mod, name) == CUDA_SUCCESS && fn.fwd[v];
        snprintf(name, sizeof(name), "alien_hstu_ff_dq_%s", vn[v]);
        ok = ok && st->cu.cuModuleGetFunction(&fn.dq[v], mod, name) == CUDA_SUCCESS && fn.dq[v];
        snprintf(name, sizeof(name), "alien_hstu_ff_dkv_%s", vn[v]);
        ok = ok && st->cu.cuModuleGetFunction(&fn.dkv[v], mod, name) == CUDA_SUCCESS && fn.dkv[v];
    }
    ok = ok && st->cu.cuModuleGetFunction(&fn.dbrel, mod, "alien_hstu_ff_dbrel") == CUDA_SUCCESS && fn.dbrel;
    ok = ok && st->cu.cuModuleGetFunction(&fn.dbdense, mod, "alien_hstu_ff_dbdense") == CUDA_SUCCESS && fn.dbdense;
    ok = ok && st->cu.cuModuleGetFunction(&fn.prep, mod, "alien_hstu_ff_prep") == CUDA_SUCCESS && fn.prep;
    for (int v = 0; ok && v < RT_HSTU_FAST_NV; ++v)
        if (rt_hstu_fast_optin(st, &fn, v)) fn.vmask |= 1u << v;
    for (int t = 0; ok && t < RT_HSTU_TC_NV; ++t)
        if (rt_hstu_tc_resolve(st, &fn, mod, t)) fn.tmask |= 1u << t;
    /* 16 == MULTIPROCESSOR_COUNT, 81 == MAX_SHARED_MEMORY_PER_MULTIPROCESSOR (for the dispatch rule). */
    if (ok && st->cu.cuDeviceGetAttribute &&
        (st->cu.cuDeviceGetAttribute(&fn.sms, 16, st->cu.dev) != CUDA_SUCCESS ||
         st->cu.cuDeviceGetAttribute(&fn.smem_sm, 81, st->cu.dev) != CUDA_SUCCESS || fn.sms < 0 || fn.smem_sm < 0))
        fn.sms = fn.smem_sm = 0;
    pthread_mutex_lock(&g_rt_hstu_fast_mu);
    int hit = -1;
    for (int i = 0; i < RT_HSTU_FAST_ENTS && hit < 0; ++i)
        if (g_rt_hstu_fast[i].st == st) hit = i;
    for (int i = 0; i < RT_HSTU_FAST_ENTS && hit < 0 && ok; ++i)
        if (!g_rt_hstu_fast[i].st) hit = i;
    if (hit < 0 && ok) hit = (int)(g_rt_hstu_fast_next++ % RT_HSTU_FAST_ENTS);
    if (hit >= 0) {
        g_rt_hstu_fast[hit].st = ok ? st : NULL;
        g_rt_hstu_fast[hit].ctx = ok ? st->cu.ctx : NULL;
        g_rt_hstu_fast[hit].mod = ok ? mod : NULL;
        g_rt_hstu_fast[hit].fn = fn;
    }
    pthread_mutex_unlock(&g_rt_hstu_fast_mu);
    if (ok && out) *out = fn;
    return ok;
}

/* Drops every entry of st (rt_cuda_shutdown, before its modules and context go away). */
__attribute__((unused)) static void rt_hstu_fast_unbind(const RtState *st) {
    pthread_mutex_lock(&g_rt_hstu_fast_mu);
    for (int i = 0; i < RT_HSTU_FAST_ENTS; ++i)
        if (g_rt_hstu_fast[i].st == st) memset(&g_rt_hstu_fast[i], 0, sizeof(g_rt_hstu_fast[i]));
    pthread_mutex_unlock(&g_rt_hstu_fast_mu);
}

/* Copies st's fast functions when they belong to its current context and plan_recsys module. */
__attribute__((unused)) static bool rt_hstu_fast_lookup(const RtState *st, RtHstuFastFns *out) {
    bool ok = false;
    pthread_mutex_lock(&g_rt_hstu_fast_mu);
    for (int i = 0; i < RT_HSTU_FAST_ENTS && !ok; ++i) {
        if (g_rt_hstu_fast[i].st == st && g_rt_hstu_fast[i].mod && g_rt_hstu_fast[i].mod == st->cu.plan_recsys_mod &&
            g_rt_hstu_fast[i].ctx == st->cu.ctx) {
            *out = g_rt_hstu_fast[i].fn;
            ok = true;
        }
    }
    pthread_mutex_unlock(&g_rt_hstu_fast_mu);
    return ok;
}

#endif /* RT_CUDA_HSTU_FAST_BIND_DONE */

/* -------------------------------------------------------------------------
 * Part 3: host dispatch (RT_HSTU_FAST_HOST; needs the rt_cuda_plan_ops.h launch helpers and RtPrHstuGeo).
 * ------------------------------------------------------------------------- */
#if defined(RT_HSTU_FAST_HOST) && defined(RT_CUDA_HSTU_FAST_BIND_DONE) && !defined(RT_CUDA_HSTU_FAST_HOST_DONE)
#define RT_CUDA_HSTU_FAST_HOST_DONE 1

/* Upper bound of the bias-gradient workspace carried behind the packed [dQ | dK | dV | d_bias] output. */
#define RT_HSTU_FAST_MAX_SCRATCH ((int64_t)256 * 1024 * 1024)

/* Inputs of one fast HSTU call (already validated by rt_pr_hstu_check). */
typedef struct RtHstuFastArgs {
    const RtSlot *dO, *Q, *K, *V, *offs, *bias;
    const RtPrHstuGeo *g;
    int64_t B, total_L, H, D, max_S;
    double scale;
    int64_t norm_mode, causal;
} RtHstuFastArgs;

/* Launch plan: variant, grid, partial / scratch sizes (floats) and the 23 kernel parameters' storage. */
typedef struct RtHstuFastPlan {
    int v;
    unsigned gx, nbl;
    int64_t ntiles, scratch, gq;
    CUdeviceptr pq, pk, pv, po, pb, pout, pdo, paux;
    int32_t totL, Hi, Di, mS, bm, bH, dBb, dHb, nm, ca, bf, o64, vec, gqi, Bi;
    float fs;
    void *params[23];
} RtHstuFastPlan;

static inline bool rt_hstu_fast_al(CUdeviceptr p, unsigned a) { return (p & (CUdeviceptr)(a - 1u)) == 0; }

/* Shape gate shared by both directions: a real driver, 1 <= D <= 128, B >= 1, total_L <= 2^30 (32-bit row
 * math in the kernels) and, for a rel bias, max_S <= 2048 (the dQ pass keeps the diagonal array in
 * shared memory). Fills the plan's variant, grid and dims. */
static bool rt_hstu_fast_shape(const RtState *st, const RtHstuFastArgs *a, RtHstuFastPlan *p) {
    memset(p, 0, sizeof(*p));
    if (st->cu.is_mock || a->D < 1 || a->D > 128 || a->B < 1 || a->total_L < 1 || a->total_L > ((int64_t)1 << 30) ||
        a->g->n_qkv == 0 || (a->g->bmode == 1 && a->max_S > 2048))
        return false;
    p->v = a->D <= 32 ? 0 : a->D <= 64 ? 1 : 2;
    int64_t lcap = a->max_S > 0 ? (a->max_S < a->total_L ? a->max_S : a->total_L) : a->total_L;
    int64_t tiles = (lcap + 63) / 64;
    p->gx = (unsigned)(tiles < 1 ? 1 : tiles > 65535 ? 65535 : tiles);
    p->gq = (a->max_S + 63) / 64;
    p->nbl = a->g->bmode == 1 ? (unsigned)(2 * a->max_S - 1) : 0u;
    unsigned al = a->Q->dtype == DT_BF16 ? 8u : 16u;
    bool vec = (a->D & 3) == 0 && rt_hstu_fast_al(a->Q->dev_ptr, al) && rt_hstu_fast_al(a->K->dev_ptr, al) &&
               rt_hstu_fast_al(a->V->dev_ptr, al) && (!a->dO || rt_hstu_fast_al(a->dO->dev_ptr, al));
    p->totL = (int32_t)a->total_L; p->Hi = (int32_t)a->H; p->Di = (int32_t)a->D; p->mS = (int32_t)a->max_S;
    p->bm = a->g->bmode; p->bH = a->g->biasH; p->dBb = a->g->dBb; p->dHb = a->g->dHb;
    p->nm = (int32_t)a->norm_mode; p->ca = (int32_t)a->causal; p->bf = a->Q->dtype == DT_BF16;
    p->o64 = a->offs->dtype == DT_I64; p->vec = vec; p->gqi = (int32_t)p->gq; p->fs = (float)a->scale;
    p->pq = a->Q->dev_ptr; p->pk = a->K->dev_ptr; p->pv = a->V->dev_ptr; p->po = a->offs->dev_ptr;
    p->pb = a->bias ? a->bias->dev_ptr : (CUdeviceptr)0; p->pdo = a->dO ? a->dO->dev_ptr : (CUdeviceptr)0;
    void *pp[23] = { &p->pq, &p->pk, &p->pv, &p->po, &p->pb, &p->pout, &p->pdo, &p->paux, &p->totL, &p->Hi, &p->Di,
                     &p->mS, &p->bm, &p->bH, &p->dBb, &p->dHb, &p->nm, &p->ca, &p->bf, &p->o64, &p->vec, &p->gqi, &p->fs };
    memcpy(p->params, pp, sizeof(pp));
    return true;
}

/* Resolves the fast functions for an eligible call. Returns 1 (use them), 0 (alien_pr_hstu_* path) or -1
 * (strict mode: eligible but unavailable, error set). */
static int rt_hstu_fast_select(RtState *st, bool eligible, int v, RtHstuFastFns *fn,
                               char *errcode, char *errbuf, size_t errsz) {
    int mode = rt_hstu_fast_mode();
    if (mode == 0 || !eligible) return 0;
    bool have = rt_hstu_fast_lookup(st, fn);
    /* Miss with a resident module (evicted or stale entry): resolve again, like rt_tbe_fast_select. */
    if (!have && st->cu.plan_recsys_mod) have = rt_hstu_fast_bind(st, st->cu.plan_recsys_mod, fn);
    if (have && (fn->vmask & (1u << v))) return 1;
    if (mode == 2) {
        rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_CUDA", "ALIEN_ML_HSTU_FAST=2: fast HSTU kernels unavailable");
        return -1;
    }
    return 0;
}

/* CR7-W3 auto dispatch (ALIEN_ML_HSTU_FAST=1), from an A100 grid of 70+ shapes (bench_cr7_zerocopy_dl.aln).
 * The fast kernels give every (64-query tile, h, b) one block and win from 1.1x on tiny shapes to 2.8x on
 * large ones, with two measured exceptions, both on sparse tiles (longest sequence well under 64 rows):
 *  A. the r8 variant (D > 64) keeps one block per SM resident; with more blocks than SMs and sequences of
 *     at most 24 rows its extra waves cost more than they save (0.66x..0.92x forward and backward);
 *  B. a backward with a bias gradient adds one launch (the fixed-order reduction or the slice memset):
 *     with sequences of at most 20 rows and fewer than 128 (b, h) pairs to amortize it, 0.62x..0.96x.
 * The longest sequence is estimated host-side (offsets stay on the device) as twice the mean length,
 * capped by max_S and total_L. */
#define RT_HSTU_AUTO_WAVE_SEQ 24
#define RT_HSTU_AUTO_BIAS_SEQ 20
#define RT_HSTU_AUTO_BIAS_BH 128

/* Estimated longest sequence: min(max_S, total_L, 2 * ceil(total_L / B)); B >= 1 and total_L >= 1. */
static int64_t rt_hstu_fast_seq_est(const RtHstuFastArgs *a) {
    int64_t s = a->max_S > 0 && a->max_S < a->total_L ? a->max_S : a->total_L;
    int64_t m = 2 * ((a->total_L - 1) / a->B + 1);
    return m < s ? m : s;
}

/* True when the fast kernels are expected to beat the alien_pr_hstu_* kernels for this call (rules A, B
 * above). Pure: depends only on the shape, the plan's variant and grid, and the device's SM resources. */
static bool rt_hstu_fast_prefer(const RtHstuFastArgs *a, const RtHstuFastPlan *p, const RtHstuFastFns *fn, bool bwd) {
    int64_t seq = rt_hstu_fast_seq_est(a), bh = 0, blocks = 0;
    bool big = __builtin_mul_overflow(a->B, a->H, &bh) || __builtin_mul_overflow(bh, (int64_t)p->gx, &blocks);
    if (p->v == 2 && seq <= RT_HSTU_AUTO_WAVE_SEQ && fn->sms > 0 && fn->smem_sm > 0) {
        unsigned dq = rt_hstu_fast_smem_dq(p->v, p->nbl), dkv = rt_hstu_fast_smem_dkv(p->v);
        unsigned smem = (bwd ? (dq > dkv ? dq : dkv) : rt_hstu_fast_smem_fwd(p->v)) + 1024u; /* + per-block reserve */
        if ((unsigned)fn->smem_sm / smem <= 1u && (big || blocks > fn->sms)) return false;
    }
    return !(bwd && p->bm != 0 && seq <= RT_HSTU_AUTO_BIAS_SEQ && !big && bh < RT_HSTU_AUTO_BIAS_BH);
}

/* CR8-W3: Tensor-Core variant of an eligible call (bf16, D % 8 == 0, D <= 64, no dense bias, 16-byte aligned Q / K /
 * V / dO), or -1. */
static int rt_hstu_tc_variant(const RtHstuFastArgs *a) {
    if (a->Q->dtype != DT_BF16 || (a->D & 7) != 0 || a->D > 64 || a->g->bmode == 2 ||
        !rt_hstu_fast_al(a->Q->dev_ptr, 16u) || !rt_hstu_fast_al(a->K->dev_ptr, 16u) ||
        !rt_hstu_fast_al(a->V->dev_ptr, 16u) || (a->dO && !rt_hstu_fast_al(a->dO->dev_ptr, 16u)))
        return -1;
    return a->D <= 32 ? 0 : 1;
}

/* Decides the Tensor-Core path after a successful rt_hstu_fast_select: 1 = use variant *tv, 0 = the CR6 kernels,
 * -1 = ALIEN_ML_HSTU_TC=2 and an eligible call cannot get them (error set). */
static int rt_hstu_tc_pick(const RtHstuFastArgs *a, const RtHstuFastFns *fn, int *tv,
                           char *errcode, char *errbuf, size_t errsz) {
    int mode = rt_hstu_tc_mode();
    *tv = mode ? rt_hstu_tc_variant(a) : -1;
    if (*tv < 0) return 0;
    if (fn->tmask & (1u << *tv)) return 1;
    if (mode == 2) {
        rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_CUDA", "ALIEN_ML_HSTU_TC=2: Tensor-Core HSTU kernels unavailable");
        return -1;
    }
    return 0;
}

/* Zeroes n32 words at out unless the offsets are well formed (then the fast kernels write every row). */
static bool rt_hstu_fast_prep(RtState *st, const RtHstuFastFns *fn, RtHstuFastPlan *p, CUdeviceptr out, uint64_t n32,
                              char *errcode, char *errbuf, size_t errsz) {
    CUdeviceptr pout = out;
    uint64_t n = n32;
    int32_t lim = p->bm != 0;
    void *pp[8] = { &p->po, &pout, &n, &p->totL, &p->Bi, &p->mS, &lim, &p->o64 };
    uint64_t want = (n32 + 255u) / 256u;
    unsigned gx = (unsigned)(want < 1u ? 1u : want > 128u ? 128u : want);
    return rt_pr_launch(st, fn->prep, gx, 1u, 1u, 256u, 1u, 0u, pp, "HSTU fast prep", errcode, errbuf, errsz);
}

/* Fast HSTU_ATTN_FWD into the zero-or-written output out (Q's dtype). Returns 1 when launched, 0 when
 * the alien_pr_hstu_fwd kernel must run, -1 on error. */
static int rt_hstu_fast_fwd(RtState *st, const RtHstuFastArgs *a, CUdeviceptr out, char *errcode, char *errbuf, size_t errsz) {
    RtHstuFastPlan p;
    bool eligible = rt_hstu_fast_shape(st, a, &p);
    RtHstuFastFns fn;
    int sel = rt_hstu_fast_select(st, eligible, p.v, &fn, errcode, errbuf, errsz);
    if (sel <= 0) return sel;
    int tv = -1, tc = rt_hstu_tc_pick(a, &fn, &tv, errcode, errbuf, errsz); /* CR8-W3 */
    if (tc < 0) return -1;
    if (!tc && rt_hstu_fast_mode() == 1 && !rt_hstu_fast_prefer(a, &p, &fn, false)) return 0; /* CR7-W3 */
    p.Bi = (int32_t)a->B;
    p.pout = out;
    /* An odd bf16 element count ends mid-word: zero it with the byte-exact memset instead of the prep kernel. */
    uint64_t nbytes = (uint64_t)a->g->n_qkv * (a->Q->dtype == DT_BF16 ? 2u : 4u);
    bool zeroed = (nbytes & 3u) == 0 ? rt_hstu_fast_prep(st, &fn, &p, out, nbytes / 4u, errcode, errbuf, errsz)
                                     : rt_pr_zero_bytes(st, out, (size_t)nbytes, errcode, errbuf, errsz);
    CUfunction f = tc ? fn.tfwd[tv] : fn.fwd[p.v];
    unsigned threads = tc ? 128u : 256u, smem = tc ? rt_hstu_tc_smem_fwd(tv) : rt_hstu_fast_smem_fwd(p.v);
    if (!zeroed || !rt_pr_launch(st, f, p.gx, (unsigned int)a->H, (unsigned int)a->B, threads, 1u, smem, p.params,
                                 tc ? "HSTU_ATTN_FWD tensor-core" : "HSTU_ATTN_FWD fast", errcode, errbuf, errsz))
        return -1;
    return 1;
}

/* Bias-gradient workspace (floats) of the dQ pass: rel partial rows [H * B * gx][2 max_S - 1] (gx lowered
 * to fit the cap), dense broadcast tile partials [B * H][ntiles][64 * 64], none for a dense per-(b, h)
 * slice. False when it cannot fit RT_HSTU_FAST_MAX_SCRATCH. */
static bool rt_hstu_fast_scratch(const RtHstuFastArgs *a, RtHstuFastPlan *p) {
    int64_t bh = a->B * a->H, cap = RT_HSTU_FAST_MAX_SCRATCH / 4;
    p->ntiles = a->causal ? p->gq * (p->gq + 1) / 2 : p->gq * p->gq;
    p->scratch = 0;
    if (p->bm == 1) {
        int64_t row = bh * (int64_t)p->nbl, gmax = row > 0 ? cap / row : 0;
        if (gmax < 1) return false;
        if ((int64_t)p->gx > gmax) p->gx = (unsigned)gmax;
        p->scratch = row * (int64_t)p->gx;
    } else if (p->bm == 2 && !(p->dBb && p->dHb)) {
        if (p->ntiles > cap / 4096 || bh > cap / 4096 / p->ntiles) return false;
        p->scratch = bh * p->ntiles * 4096;
    }
    return true;
}

/* Allocates the packed f32 [dQ | dK | dV | d_bias] output with the workspace as a private tail: numel /
 * nbytes describe only the gradients, alloc_bytes the whole block, so freeing, pooling and plan capture
 * move the workspace with the tensor it belongs to (its lifetime covers every launch that uses it). */
static int rt_hstu_fast_alloc_out(RtState *st, int64_t total, int64_t scratch, uint64_t *out_h, int64_t *tail_off,
                                  char *errcode, char *errbuf, size_t errsz) {
    int64_t off = (total + 3) & ~(int64_t)3, all = off + scratch;
    int slot = rt_alloc_slot_ex(st, DT_F32, scratch > 0 ? all : total, false, out_h, errbuf, errsz);
    if (slot < 0) {
        rt_cuda_plan_err(errcode, NULL, 0, "ALLOC_FAIL", "");
        return -1;
    }
    RtSlot *s = &st->slots[slot];
    if (scratch > 0) {
        size_t keep = (size_t)total * 4u;
        if (st->active_bytes >= s->nbytes - keep) st->active_bytes -= s->nbytes - keep;
        s->numel = total;
        s->nbytes = keep;
    }
    *tail_off = off;
    return slot;
}

/* The two backward passes and the bias-gradient reduction (stream-ordered, capture-safe). */
static bool rt_hstu_fast_bwd_launch(RtState *st, const RtHstuFastFns *fn, RtHstuFastPlan *p, const RtHstuFastArgs *a,
                                    int tv, CUdeviceptr base, int64_t tail_off, char *errcode, char *errbuf, size_t errsz) {
    int64_t n = a->g->n_qkv;
    CUdeviceptr dbias = base + (CUdeviceptr)((size_t)n * 12u), tail = base + (CUdeviceptr)((size_t)tail_off * 4u);
    p->pout = base;
    p->paux = p->bm == 1 || p->scratch > 0 ? tail : p->bm == 2 ? dbias : (CUdeviceptr)0;
    unsigned gy = (unsigned)a->H, gz = (unsigned)a->B;
    if (!rt_hstu_fast_prep(st, fn, p, base, (uint64_t)n * 3u, errcode, errbuf, errsz)) return false;
    /* A per-(b, h) dense slice is written only inside each sequence: zero the rest first. */
    if (p->bm == 2 && p->scratch == 0 &&
        !rt_pr_zero_bytes(st, dbias, (size_t)a->g->bias_numel * 4u, errcode, errbuf, errsz))
        return false;
    /* tv >= 0: the CR8-W3 Tensor-Core passes (128 threads), same parameters and bias-gradient workspace. */
    bool tc = tv >= 0;
    CUfunction fq = tc ? fn->tdq[tv] : fn->dq[p->v], fk = tc ? fn->tdkv[tv] : fn->dkv[p->v];
    unsigned threads = tc ? 128u : 256u;
    unsigned sq = tc ? rt_hstu_tc_smem_dq(tv, p->nbl) : rt_hstu_fast_smem_dq(p->v, p->nbl);
    unsigned sk = tc ? rt_hstu_tc_smem_dkv(tv) : rt_hstu_fast_smem_dkv(p->v);
    if (!rt_pr_launch(st, fq, p->gx, gy, gz, threads, 1u, sq, p->params, "HSTU_ATTN_BWD fast dq", errcode, errbuf, errsz) ||
        !rt_pr_launch(st, fk, p->gx, gy, gz, threads, 1u, sk, p->params, "HSTU_ATTN_BWD fast dkv", errcode, errbuf, errsz))
        return false;
    int32_t Bi = p->Bi, gxi = (int32_t)p->gx, nbi = (int32_t)p->nbl, nel = (int32_t)a->g->bias_numel;
    unsigned nblk = (unsigned)((a->g->bias_numel + 31) / 32);
    if (p->bm == 1) {
        void *pr[7] = { &tail, &dbias, &Bi, &p->Hi, &gxi, &nbi, &p->bH };
        return rt_pr_launch(st, fn->dbrel, nblk, 1u, 1u, 256u, 1u, 1024u, pr, "HSTU_ATTN_BWD fast d_rel_bias",
                            errcode, errbuf, errsz);
    }
    if (p->bm == 2 && p->scratch > 0) {
        void *pd[13] = { &tail, &dbias, &p->po, &p->totL, &Bi, &p->Hi, &p->mS, &p->dBb, &p->dHb, &p->ca, &p->o64,
                         &p->gqi, &nel };
        return rt_pr_launch(st, fn->dbdense, nblk, 1u, 1u, 256u, 1u, 2048u, pd, "HSTU_ATTN_BWD fast d_bias",
                            errcode, errbuf, errsz);
    }
    return true;
}

/* Fast HSTU_ATTN_BWD: allocates and fills the packed f32 output. Returns 1 when handled, 0 when the
 * alien_pr_hstu_* kernels must run (nothing allocated), -1 on error (nothing left allocated). */
static int rt_hstu_fast_bwd(RtState *st, const RtHstuFastArgs *a, int64_t total, uint64_t *out_h,
                            char *errcode, char *errbuf, size_t errsz) {
    RtHstuFastPlan p;
    bool eligible = rt_hstu_fast_shape(st, a, &p) && rt_hstu_fast_scratch(a, &p) && a->g->bias_numel < INT32_MAX;
    RtHstuFastFns fn;
    int sel = rt_hstu_fast_select(st, eligible, p.v, &fn, errcode, errbuf, errsz);
    if (sel <= 0) return sel;
    int tv = -1, tc = rt_hstu_tc_pick(a, &fn, &tv, errcode, errbuf, errsz); /* CR8-W3 */
    if (tc < 0) return -1;
    if (!tc) tv = -1;
    if (!tc && rt_hstu_fast_mode() == 1 && !rt_hstu_fast_prefer(a, &p, &fn, true)) return 0; /* CR7-W3 */
    p.Bi = (int32_t)a->B;
    int64_t tail_off = 0;
    int slot = rt_hstu_fast_alloc_out(st, total, p.scratch, out_h, &tail_off, errcode, errbuf, errsz);
    if (slot < 0) return -1;
    if (!rt_hstu_fast_bwd_launch(st, &fn, &p, a, tv, st->slots[slot].dev_ptr, tail_off, errcode, errbuf, errsz)) {
        rt_free_slot_idx(st, slot);
        *out_h = 0;
        return -1;
    }
    return 1;
}

#endif /* RT_CUDA_HSTU_FAST_HOST_DONE */
