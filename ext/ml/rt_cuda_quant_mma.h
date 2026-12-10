#ifndef ALIEN_ML_RT_CUDA_QUANT_MMA_H
#define ALIEN_ML_RT_CUDA_QUANT_MMA_H

/* Tensor-core W8A16 / W4A16 GEMM for f16 and bf16 activations with M >= 2.
 *
 * Every kernel computes Y[M, N] = X[M, K] @ dequant(W)[N, K]^T in FP32 with the
 * exact QUANT_* weight layouts (W8: signed bytes [N, K], f32 scale [N]; W4: eight
 * low-nibble-first codes per u32 word [N, K / 8], f32 scale and zero [N, groups]).
 * X is the m16n8k16 A operand and W is the B operand. Within each 32-K tile,
 * lane quad t owns the eight consecutive K values 8t..8t+7, and MMA step s uses
 * 8t+4s..8t+4s+3. Permuting K identically in both operands leaves every dot
 * product unchanged, so one 16-byte X load and one 4- or 8-byte weight load
 * feed two MMA steps with no shared-memory round-trip for dequantized weights.
 *
 * Integer codes (q for W8, q - zero for W4) are exact in f16 and bf16, so the
 * tensor cores multiply the raw activations by exact codes. W8 applies its
 * per-row scale once in FP32. W4 accumulates each scale group separately and
 * folds its FP32 group scale afterwards, matching the GEMV contract. A
 * non-finite result, a non-integral or out-of-range zero point, or a scale above
 * 2^80 sends that output through the FP64 quant_exact_half_dot recomputation.
 *
 * Tiles stream through a cp.async multi-stage ring (BK = 32). A CTA holds
 * WK independent K groups of WM x WN warps; WK > 1 splits K inside the CTA and
 * reduces deterministically through shared memory, so no scratch memory and no
 * atomics are needed and every launch is CUDA Graph safe.
 */

#define RQM_S_(x) #x
#define RQM_S(x) RQM_S_(x)

/* Index loops. Each passes three opaque arguments through to F(index, a, b, c). */
#define RQM_I_1(F, a, b, c) F(0, a, b, c)
#define RQM_I_2(F, a, b, c) F(0, a, b, c) F(1, a, b, c)
#define RQM_I_4(F, a, b, c) F(0, a, b, c) F(1, a, b, c) F(2, a, b, c) F(3, a, b, c)
#define RQM_J_1(F, a, b, c) F(0, a, b, c)
#define RQM_J_2(F, a, b, c) F(0, a, b, c) F(1, a, b, c)
#define RQM_J_4(F, a, b, c) F(0, a, b, c) F(1, a, b, c) F(2, a, b, c) F(3, a, b, c)
#define RQM_J_8(F, a, b, c) RQM_J_4(F, a, b, c) F(4, a, b, c) F(5, a, b, c) F(6, a, b, c) F(7, a, b, c)
#define RQM_Q_1(F, a, b, c) F(0, a, b, c)
#define RQM_Q_2(F, a, b, c) F(0, a, b, c) F(1, a, b, c)
#define RQM_Q_4(F, a, b, c) F(0, a, b, c) F(1, a, b, c) F(2, a, b, c) F(3, a, b, c)
#define RQM_Q_8(F, a, b, c) RQM_Q_4(F, a, b, c) F(4, a, b, c) F(5, a, b, c) F(6, a, b, c) F(7, a, b, c)
/* Prologue stages 0..ST-2 of an ST-stage ring. */
#define RQM_PRO_2(F, a, b, c) F(0, a, b, c)
#define RQM_PRO_3(F, a, b, c) F(0, a, b, c) F(1, a, b, c)
#define RQM_PRO_4(F, a, b, c) F(0, a, b, c) F(1, a, b, c) F(2, a, b, c)

/* Pair loop over (i, j): J iterates j outermost and hands I to RQM_PAIR_J. */
#define RQM_PAIR_J(j, I, F, cfg) I(F, j, cfg, ~)
#define RQM_IJ(I, J, F, cfg) J(RQM_PAIR_J, I, F, cfg)

/* Personalities: weight width and activation kind. */
#define RQM_KIND_W8BF "bf16"
#define RQM_KIND_W8HF "f16"
#define RQM_KIND_W4BF "bf16"
#define RQM_KIND_W4HF "f16"
#define RQM_ACC_W8BF "c"
#define RQM_ACC_W8HF "c"
#define RQM_ACC_W4BF "t"
#define RQM_ACC_W4HF "t"
#define RQM_WROWB_W8BF "32"
#define RQM_WROWB_W8HF "32"
#define RQM_WROWB_W4BF "16"
#define RQM_WROWB_W4HF "16"

/* ---- register declarations ---- */
#define RQM_DECL_A(i, a, b, c) \
    "  .reg .b32 %a" #i "_0, %a" #i "_1, %a" #i "_2, %a" #i "_3, %a" #i "_4, %a" #i "_5, %a" #i "_6, %a" #i "_7;\n"
#define RQM_DECL_C(i, j, cfg, u) \
    "  .reg .f32 %c" #i #j "_0, %c" #i #j "_1, %c" #i #j "_2, %c" #i #j "_3;\n" \
    "  .reg .f32 %t" #i #j "_0, %t" #i #j "_1, %t" #i #j "_2, %t" #i #j "_3;\n"
#define RQM_DECL_J(j, a, b, c) \
    "  .reg .b32 %bq" #j "_0, %bq" #j "_1, %bq" #j "_2, %bq" #j "_3;\n" \
    "  .reg .b32 %zn" #j "; .reg .f32 %zr" #j ", %so" #j "0, %so" #j "1;\n" \
    "  .reg .u32 %nb" #j ", %no" #j "0, %no" #j "1;\n"

#define RQM_REGS \
    "  .reg .pred %pa, %pb, %pc, %pf, %bad, %pw<4>, %vx<8>, %vw<4>;\n" \
    "  .reg .u32 %thr, %lane, %warp, %gid, %t4, %kg, %wi, %wm, %wn, %gt, %gt16, %m0, %n0, %nm1;\n" \
    "  .reg .u32 %ktot, %ush, %unit, %umask, %nun, %kt0, %kt1, %nkt, %kt, %ktn, %rd, %wr, %g, %gm1;\n" \
    "  .reg .u32 %sbase, %sx, %sw, %stg, %xs, %ws, %dx, %dw, %kb, %r0, %r1, %r2, %er0, %ec0, %er, %ec;\n" \
    "  .reg .u32 %mk0, %mk1, %mk2, %mk3;\n" \
    "  .reg .u32 %idx, %qsh, %qmask, %kq, %kqe, %sub, %xrow, %wrow, %xcol, %wcol, %dxo, %dwo;\n" \
    "  .reg .u64 %gx<8>, %gw<4>, %xoff, %woff, %addr, %off, %mask, %bit;\n" \
    "  .reg .b32 %w0, %w1, %u, %b0, %b1, %b2, %b3, %one, %magic;\n" \
    "  .reg .f32 %q0, %q1, %q2, %q3, %fz, %f1, %v;\n"

/* ---- cp.async loaders ---- */
#define RQM_SETX(q, RPQ, u1, u2) \
    "  add.u32 %r0, %xrow, " #q "*" RPQ "; add.u32 %r0, %r0, %m0;\n" \
    "  setp.lt.u32 %vx" #q ", %r0, %m; selp.u32 %r0, %r0, 0, %vx" #q ";\n" \
    "  mul.wide.u32 %gx" #q ", %r0, %k; shl.b64 %gx" #q ", %gx" #q ", 1;\n" \
    "  add.u64 %gx" #q ", %gx" #q ", %xoff;\n"

/* W8 tiles hold two 16-byte chunks per weight row; W4 tiles hold one. */
#define RQM_SETW(q, RPQ, WCH, GT) \
    "  add.u32 %r0, %gt, " #q "*" GT "; setp.lt.u32 %pw" #q ", %r0, " WCH ";\n" \
    "  add.u32 %r0, %wrow, " #q "*" RPQ "; add.u32 %r0, %r0, %n0;\n" \
    "  setp.lt.u32 %vw" #q ", %r0, %n; selp.u32 %r0, %r0, 0, %vw" #q ";\n" \
    "  mul.wide.u32 %gw" #q ", %r0, %kb; add.u64 %gw" #q ", %gw" #q ", %woff;\n"

#define RQM_CPX(q, QOFF, XSTEP, u2) \
    "  selp.u32 %r0, 16, 0, %vx" #q ";\n" \
    "  @%pf cp.async.cg.shared.global [%dx + " #q "*" QOFF "], [%gx" #q "], 16, %r0;\n" \
    "  add.u64 %gx" #q ", %gx" #q ", " XSTEP ";\n"

#define RQM_CPW(q, QOFF, WSTEP, u2) \
    "  and.pred %pb, %pf, %pw" #q ";\n" \
    "  selp.u32 %r0, 16, 0, %vw" #q ";\n" \
    "  @%pb cp.async.cg.shared.global [%dw + " #q "*" QOFF "], [%gw" #q "], 16, %r0;\n" \
    "  add.u64 %gw" #q ", %gw" #q ", " WSTEP ";\n"

/* ---- fragment loads, dequantization and MMA ---- */
#define RQM_LDA(i, SX, b, c) \
    "  ld.shared.v4.b32 {%a" #i "_0, %a" #i "_1, %a" #i "_2, %a" #i "_3}, [%xs + " #i "*16*" SX "];\n" \
    "  ld.shared.v4.b32 {%a" #i "_4, %a" #i "_5, %a" #i "_6, %a" #i "_7}, [%xs + " #i "*16*" SX " + 8*" SX "];\n"

#define RQM_RDW_W8BF(j, SW) "  ld.shared.v2.b32 {%w0, %w1}, [%ws + " #j "*8*" SW "];\n"
#define RQM_RDW_W8HF(j, SW) RQM_RDW_W8BF(j, SW)
#define RQM_RDW_W4BF(j, SW) "  ld.shared.b32 %w0, [%ws + " #j "*8*" SW "];\n"
#define RQM_RDW_W4HF(j, SW) RQM_RDW_W4BF(j, SW)

/* Signed byte -> exact BF16: bias the byte by 128, splice it under the
 * 2^23 exponent, subtract 2^23 + 128 in FP32 and keep the upper halves. */
#define RQM_DQ8B(src, d0, d1) \
    "  xor.b32 %u, " src ", 0x80808080;\n" \
    "  prmt.b32 %q0, %u, %magic, 0x7650; prmt.b32 %q1, %u, %magic, 0x7651;\n" \
    "  prmt.b32 %q2, %u, %magic, 0x7652; prmt.b32 %q3, %u, %magic, 0x7653;\n" \
    "  sub.f32 %q0, %q0, 0f4B000080; sub.f32 %q1, %q1, 0f4B000080;\n" \
    "  sub.f32 %q2, %q2, 0f4B000080; sub.f32 %q3, %q3, 0f4B000080;\n" \
    "  prmt.b32 " d0 ", %q0, %q1, 0x7632; prmt.b32 " d1 ", %q2, %q3, 0x7632;\n"

/* Signed byte -> exact FP16: 0x64 << 8 | (q + 128) is 1024 + q + 128. */
#define RQM_DQ8H(src, d0, d1) \
    "  xor.b32 %u, " src ", 0x80808080;\n" \
    "  prmt.b32 " d0 ", %u, %magic, 0x5140; prmt.b32 " d1 ", %u, %magic, 0x5342;\n" \
    "  sub.f16x2 " d0 ", " d0 ", %one; sub.f16x2 " d1 ", " d1 ", %one;\n"

#define RQM_DQ_W8BF(j) RQM_DQ8B("%w0", "%bq" #j "_0", "%bq" #j "_1") RQM_DQ8B("%w1", "%bq" #j "_2", "%bq" #j "_3")
#define RQM_DQ_W8HF(j) RQM_DQ8H("%w0", "%bq" #j "_0", "%bq" #j "_1") RQM_DQ8H("%w1", "%bq" #j "_2", "%bq" #j "_3")

/* Nibble pairs (n_2p, n_2p+1) land in the low nibbles of bytes 0 and 2, are
 * ORed under the 128.0 (bf16) or 1024.0 (f16) exponent and the FMA subtracts
 * that base plus the integer zero point exactly. */
#define RQM_DQ4_PAIR(dst, sel, kind, base, j) \
    "  prmt.b32 " dst ", %w0, %u, " sel ";\n" \
    "  lop3.b32 " dst ", " dst ", 0x000f000f, " base ", 0xea;\n" \
    "  fma.rn." kind "x2 " dst ", " dst ", %one, %zn" #j ";\n"

#define RQM_DQ4(kind, base, j) \
    "  shr.u32 %u, %w0, 4;\n" \
    RQM_DQ4_PAIR("%bq" #j "_0", "0x0400", kind, base, j) RQM_DQ4_PAIR("%bq" #j "_1", "0x0501", kind, base, j) \
    RQM_DQ4_PAIR("%bq" #j "_2", "0x0602", kind, base, j) RQM_DQ4_PAIR("%bq" #j "_3", "0x0703", kind, base, j)

#define RQM_DQ_W4BF(j) RQM_DQ4("bf16", "0x43004300", j)
#define RQM_DQ_W4HF(j) RQM_DQ4("f16", "0x64006400", j)

#define RQM_ACC4(p, i, j) "{%" p #i #j "_0, %" p #i #j "_1, %" p #i #j "_2, %" p #i #j "_3}"

#define RQM_MMA2(i, j, cfg, u) \
    "  mma.sync.aligned.m16n8k16.row.col.f32." RQM_KIND_##cfg "." RQM_KIND_##cfg ".f32 " \
    RQM_ACC4(RQM_ACC_##cfg, i, j) ", {%a" #i "_0, %a" #i "_4, %a" #i "_1, %a" #i "_5}, {%bq" #j "_0, %bq" #j "_1}, " \
    RQM_ACC4(RQM_ACC_##cfg, i, j) ";\n" \
    "  mma.sync.aligned.m16n8k16.row.col.f32." RQM_KIND_##cfg "." RQM_KIND_##cfg ".f32 " \
    RQM_ACC4(RQM_ACC_##cfg, i, j) ", {%a" #i "_2, %a" #i "_6, %a" #i "_3, %a" #i "_7}, {%bq" #j "_2, %bq" #j "_3}, " \
    RQM_ACC4(RQM_ACC_##cfg, i, j) ";\n"

/* B-first sub-tile: dequantize every n8 weight fragment once, then stream the
 * m16 activation fragments one row tile at a time through all n8 tiles. */
#define RQM_TILE(j, I, cfg, SW) RQM_RDW_##cfg(j, SW) RQM_DQ_##cfg(j)
#define RQM_ROWMMA(j, i, cfg, u) RQM_MMA2(i, j, cfg, u)
#define RQM_ROWT(i, SX, J, cfg) RQM_LDA(i, SX, ~, ~) J(RQM_ROWMMA, i, cfg, ~)

#define RQM_ZERO_C(i, j, cfg, u) \
    "  mov.f32 %c" #i #j "_0, 0f00000000; mov.f32 %c" #i #j "_1, 0f00000000;\n" \
    "  mov.f32 %c" #i #j "_2, 0f00000000; mov.f32 %c" #i #j "_3, 0f00000000;\n" \
    "  mov.f32 %t" #i #j "_0, 0f00000000; mov.f32 %t" #i #j "_1, 0f00000000;\n" \
    "  mov.f32 %t" #i #j "_2, 0f00000000; mov.f32 %t" #i #j "_3, 0f00000000;\n"

/* ---- W4 group metadata: zero points prefetched one group ahead ---- */
#define RQM_W4_SETJ(j, NT, u1, u2) \
    "  mad.lo.u32 %r0, %wn, " NT "*8, %n0; add.u32 %r0, %r0, %gid; add.u32 %r0, %r0, " #j "*8;\n" \
    "  min.u32 %r0, %r0, %nm1; mul.lo.u32 %nb" #j ", %r0, %groups;\n" \
    "  add.u32 %r0, %ec0, " #j "*8; min.u32 %r1, %r0, %nm1; mul.lo.u32 %no" #j "0, %r1, %groups;\n" \
    "  add.u32 %r0, %r0, 1; min.u32 %r1, %r0, %nm1; mul.lo.u32 %no" #j "1, %r1, %groups;\n" \
    "  add.u32 %r0, %nb" #j ", %g; mad.wide.u32 %addr, %r0, 4, %zero; ld.global.nc.f32 %zr" #j ", [%addr];\n"

#define RQM_W4_CONVZ(j, base, cvt, u2) \
    "  cvt.rni.f32.f32 %f1, %zr" #j "; setp.neu.f32 %pb, %f1, %zr" #j "; or.pred %bad, %bad, %pb;\n" \
    "  setp.lt.f32 %pb, %zr" #j ", 0f00000000; or.pred %bad, %bad, %pb;\n" \
    "  setp.gt.f32 %pb, %zr" #j ", 0f41700000; or.pred %bad, %bad, %pb;\n" \
    "  add.f32 %f1, %zr" #j ", " base "; neg.f32 %f1, %f1; cvt.rn." cvt ".f32 %zn" #j ", %f1, %f1;\n"

#define RQM_W4_NEXT(j, u0, u1, u2) \
    "  add.u32 %r0, %nb" #j ", %r1; mad.wide.u32 %addr, %r0, 4, %zero; ld.global.nc.f32 %zr" #j ", [%addr];\n" \
    "  add.u32 %r0, %no" #j "0, %g; mad.wide.u32 %addr, %r0, 4, %scale; ld.global.nc.f32 %so" #j "0, [%addr];\n" \
    "  add.u32 %r0, %no" #j "1, %g; mad.wide.u32 %addr, %r0, 4, %scale; ld.global.nc.f32 %so" #j "1, [%addr];\n"

#define RQM_CHECK_SCALE(j, u0, u1, u2) \
    "  abs.f32 %f1, %so" #j "0; setp.gtu.f32 %pb, %f1, 0f67800000; or.pred %pb, %pb, %pc;\n" \
    "  @%pb mov.f32 %so" #j "0, 0f7fc00000;\n" \
    "  abs.f32 %f1, %so" #j "1; setp.gtu.f32 %pb, %f1, 0f67800000; or.pred %pb, %pb, %pc;\n" \
    "  @%pb mov.f32 %so" #j "1, 0f7fc00000;\n"

#define RQM_FOLD(i, j, cfg, u) \
    "  fma.rn.f32 %c" #i #j "_0, %t" #i #j "_0, %so" #j "0, %c" #i #j "_0;\n" \
    "  fma.rn.f32 %c" #i #j "_1, %t" #i #j "_1, %so" #j "1, %c" #i #j "_1;\n" \
    "  fma.rn.f32 %c" #i #j "_2, %t" #i #j "_2, %so" #j "0, %c" #i #j "_2;\n" \
    "  fma.rn.f32 %c" #i #j "_3, %t" #i #j "_3, %so" #j "1, %c" #i #j "_3;\n" \
    "  mov.f32 %t" #i #j "_0, 0f00000000; mov.f32 %t" #i #j "_1, 0f00000000;\n" \
    "  mov.f32 %t" #i #j "_2, 0f00000000; mov.f32 %t" #i #j "_3, 0f00000000;\n"

#define RQM_W4_PRE(LKS) \
    "  sub.u32 %qsh, %group_shift, 5; sub.u32 %ush, %qsh, " LKS "; max.s32 %ush, %ush, 0;\n" \
    "  shr.u32 %kb, %k, 1; sub.u32 %gm1, %groups, 1;\n"
#define RQM_W8_PRE(LKS) \
    "  mov.u32 %qsh, 0; mov.u32 %ush, 0; mov.u32 %kb, %k; mov.u32 %gm1, 0;\n"
#define RQM_W4_WOFF(KS) \
    "  mul.wide.u32 %woff, %kt0, 16*" #KS "; add.u64 %woff, %woff, %w; cvt.u64.u32 %off, %wcol; add.u64 %woff, %woff, %off;\n"
#define RQM_W8_WOFF(KS) \
    "  mul.wide.u32 %woff, %kt0, 32*" #KS "; add.u64 %woff, %woff, %w; cvt.u64.u32 %off, %wcol; add.u64 %woff, %woff, %off;\n"

/* Loads the first group's zero points; the loop converts them at each
 * group start and prefetches the next group's zeros with this group's scales. */
#define RQM_W4_INIT(I, J, NT, base) \
    "  shr.u32 %g, %kq, %qsh; min.u32 %g, %g, %gm1;\n" \
    J(RQM_W4_SETJ, NT, ~, ~)

#define RQM_W8_INIT(I, J, NT, base)

#define RQM_W4_META(I, J, base, cvt) \
    "  and.b32 %r0, %kq, %qmask; setp.ne.u32 %pa, %r0, 0; @%pa bra.uni meta_done;\n" \
    "  shr.u32 %g, %kq, %qsh;\n" \
    J(RQM_W4_CONVZ, base, cvt, ~) \
    "  add.u32 %r1, %g, 1; min.u32 %r1, %r1, %gm1;\n" \
    J(RQM_W4_NEXT, ~, ~, ~) \
    "meta_done:\n"

#define RQM_W8_META(I, J, base, cvt)

#define RQM_W4_FLUSH(I, J, cfg) \
    "  add.u32 %r0, %kq, 1; setp.eq.u32 %pa, %r0, %kqe; and.b32 %r0, %r0, %qmask;\n" \
    "  setp.eq.or.u32 %pa, %r0, 0, %pa; @!%pa bra.uni fold_done;\n" \
    "  vote.sync.any.pred %pc, %bad, 0xffffffff;\n" \
    J(RQM_CHECK_SCALE, ~, ~, ~) \
    RQM_IJ(I, J, RQM_FOLD, cfg) \
    "fold_done:\n"

#define RQM_W8_FLUSH(I, J, cfg)

/* ---- epilogue ---- */
#define RQM_W8_SCALEJ(j, u0, u1, u2) \
    "  add.u32 %r0, %ec0, " #j "*8; min.u32 %r1, %r0, %nm1;\n" \
    "  mad.wide.u32 %addr, %r1, 4, %scale; ld.global.nc.f32 %so" #j "0, [%addr];\n" \
    "  add.u32 %r0, %r0, 1; min.u32 %r1, %r0, %nm1;\n" \
    "  mad.wide.u32 %addr, %r1, 4, %scale; ld.global.nc.f32 %so" #j "1, [%addr];\n"

/* Per n8 tile j: W8 loads (and screens) the two output-column scales right
 * before tile j's outputs, keeping only two scales live in the epilogue. */
#define RQM_W8_SCALE1(j) RQM_W8_SCALEJ(j, ~, ~, ~) RQM_CHECK_SCALE(j, ~, ~, ~)
#define RQM_W4_SCALE1(j)
#define RQM_EPI_J(j, I, W, NT) RQM_##W##_SCALE1(j) I(RQM_##W##_EPI_IJ, j, NT, ~)

#define RQM_W8_VALUE(i, j, e, s) "  mul.f32 %v, %c" #i #j "_" #e ", %so" #j s ";\n"
#define RQM_W4_VALUE(i, j, e, s) "  mov.f32 %v, %c" #i #j "_" #e ";\n"

/* Stores one finite output with bias and residual, or flags it for the
 * exact path. Outputs outside [M, N] are skipped. */
#define RQM_EPI1(i, j, e, roff, coff, s, NT, VAL) \
    "  add.u32 %er, %er0, " #i "*16+" roff "; add.u32 %ec, %ec0, " #j "*8+" coff ";\n" \
    "  setp.ge.u32 %pa, %er, %m; setp.ge.or.u32 %pa, %ec, %n, %pa; @%pa bra.uni epi_" #i #j #e ";\n" \
    VAL(i, j, e, s) \
    "  testp.finite.f32 %pb, %v;\n" \
    "  @!%pb or.b32 %mk" #i ", %mk" #i ", 1<<(" #j "*4+" #e ");\n" \
    "  @!%pb bra.uni epi_" #i #j #e ";\n" \
    "  cvt.u64.u32 %col64, %ec;\n" \
    RT_QUANT_EPILOGUE("%er", "%ec", "%v") \
    "epi_" #i #j #e ":\n"

#define RQM_W8_EPI_IJ(i, j, NT, u) \
    RQM_EPI1(i, j, 0, "0", "0", "0", NT, RQM_W8_VALUE) RQM_EPI1(i, j, 1, "0", "1", "1", NT, RQM_W8_VALUE) \
    RQM_EPI1(i, j, 2, "8", "0", "0", NT, RQM_W8_VALUE) RQM_EPI1(i, j, 3, "8", "1", "1", NT, RQM_W8_VALUE)
#define RQM_W4_EPI_IJ(i, j, NT, u) \
    RQM_EPI1(i, j, 0, "0", "0", "0", NT, RQM_W4_VALUE) RQM_EPI1(i, j, 1, "0", "1", "1", NT, RQM_W4_VALUE) \
    RQM_EPI1(i, j, 2, "8", "0", "0", NT, RQM_W4_VALUE) RQM_EPI1(i, j, 3, "8", "1", "1", NT, RQM_W4_VALUE)

/* Recomputes each flagged output with the FP64 exact dot, one at a time.
 * Row tile i keeps its flags in %mk<i>, bit j * 4 + e. */
#define RQM_SLOW_I(i, NT, u1, u2) \
    "  setp.eq.u32 %pa, %mk" #i ", 0; @%pa bra.uni slow_done" #i ";\n" \
    "  mov.u32 %idx, 0;\n" \
    "slow_loop" #i ":\n" \
    "  and.b32 %r0, %mk" #i ", 1; setp.eq.u32 %pa, %r0, 0; @%pa bra.uni slow_next" #i ";\n" \
    "  shr.u32 %r2, %idx, 2; and.b32 %r0, %idx, 3;\n" \
    "  shr.u32 %er, %r0, 1; shl.b32 %er, %er, 3; add.u32 %er, %er, " #i "*16; add.u32 %er, %er, %er0;\n" \
    "  and.b32 %ec, %r0, 1; mad.lo.u32 %ec, %r2, 8, %ec; add.u32 %ec, %ec, %ec0;\n" \
    "  call (%v), quant_exact_half_dot, (%x, %w, %scale, %zero, %er, %ec, %k, %groups, %group_shift, %dtype);\n" \
    "  cvt.u64.u32 %col64, %ec;\n" \
    RT_QUANT_EPILOGUE("%er", "%ec", "%v") \
    "slow_next" #i ":\n" \
    "  shr.b32 %mk" #i ", %mk" #i ", 1; add.u32 %idx, %idx, 1;\n" \
    "  setp.ne.u32 %pa, %mk" #i ", 0; @%pa bra.uni slow_loop" #i ";\n" \
    "slow_done" #i ":\n"
#define RQM_SLOW(I, NT) I(RQM_SLOW_I, NT, ~, ~)

/* ---- split-K reduction through the drained pipeline buffers ---- */
#define RQM_PJ_A(a, b) a
#define RQM_PJ_B(a, b) b
#define RQM_PAIR_J2(j, I, F, p) I(F, j, RQM_PJ_A p, RQM_PJ_B p)
#define RQM_IJ2(I, J, F, NT, SLOT) J(RQM_PAIR_J2, I, F, (NT, SLOT))

#define RQM_RED_ST(i, j, NT, SLOT) \
    "  st.shared.v4.f32 [%r1 + (" #i "*" NT "+" #j ")*" SLOT "], " RQM_ACC4("c", i, j) ";\n"
#define RQM_RED_ADD(i, j, NT, SLOT) \
    "  ld.shared.v4.f32 {%q0, %q1, %q2, %q3}, [%r1 + (" #i "*" NT "+" #j ")*" SLOT "];\n" \
    "  add.f32 %c" #i #j "_0, %c" #i #j "_0, %q0; add.f32 %c" #i #j "_1, %c" #i #j "_1, %q1;\n" \
    "  add.f32 %c" #i #j "_2, %c" #i #j "_2, %q2; add.f32 %c" #i #j "_3, %c" #i #j "_3, %q3;\n"

/* K groups 1..WK-1 publish their FP32 tiles, then group 0 adds them in
 * ascending order, which keeps the result deterministic. */
#define RQM_REDUCE(I, J, NT, SLOT, GROUP, WK) \
    "  bar.sync 0;\n" \
    "  mov.u32 %r2, quant_shared; mad.lo.u32 %r1, %gt, 16, %r2;\n" \
    "  setp.eq.u32 %pa, %kg, 0; @%pa bra.uni red_sync;\n" \
    "  sub.u32 %r0, %kg, 1; mad.lo.u32 %r1, %r0, " GROUP ", %r1;\n" \
    RQM_IJ2(I, J, RQM_RED_ST, NT, SLOT) \
    "red_sync:\n" \
    "  bar.sync 0;\n" \
    "  setp.ne.u32 %pa, %kg, 0; @%pa ret;\n" \
    "  mov.u32 %r2, 1;\n" \
    "red_loop:\n" \
    RQM_IJ2(I, J, RQM_RED_ADD, NT, SLOT) \
    "  add.u32 %r1, %r1, " GROUP "; add.u32 %r2, %r2, 1;\n" \
    "  setp.lt.u32 %pa, %r2, " WK "; @%pa bra.uni red_loop;\n"
#define RQM_NORED(I, J, NT, SLOT, GROUP, WK)

/* Configuration strings. */
#define RQM_BM(MT, WM) "(16*" #MT "*" #WM ")"
#define RQM_BN(NT, WN) "(8*" #NT "*" #WN ")"
#define RQM_GT(WM, WN) "(32*" #WM "*" #WN ")"
#define RQM_STB(BM, BN, SX, SW) "(" BM "*" SX "+" BN "*" SW ")"

/* Issues the cp.async copies of one X and W stage (selected by stage). */
#define RQM_LOADS(stage, QX, QW, XQOFF, WQOFF, XSTEP, WSTEP, STB) \
    "  mad.lo.u32 %dx, " stage ", " STB ", %sbase; add.u32 %dw, %dx, %dwo; add.u32 %dx, %dx, %dxo;\n" \
    RQM_Q_##QX(RQM_CPX, XQOFF, XSTEP, ~) \
    RQM_Q_##QW(RQM_CPW, WQOFF, WSTEP, ~) \
    "  cp.async.commit_group;\n"

/* Stage geometry for BK = 32 * KS. Row strides are padded so the fragment
 * loads hit distinct banks: X rows (16-byte quarter-warp loads) differ in
 * bit 6, W8 rows (8-byte half-warp loads) cover all four 32-byte slots of a
 * 128-byte line and W4 rows (4-byte warp loads) all eight 16-byte slots. */
#define RQM_SX_1 "64"
#define RQM_SX_2 "192"
#define RQM_SX_4 "320"
#define RQM_SW_W8_1 "32"
#define RQM_SW_W8_2 "96"
#define RQM_SW_W8_4 "160"
#define RQM_SW_W4_1 "16"
#define RQM_SW_W4_2 "48"
#define RQM_SW_W4_4 "80"
#define RQM_LKS_1 "0"
#define RQM_LKS_2 "1"
#define RQM_LKS_4 "2"
#define RQM_LCX_1 "2"
#define RQM_LCX_2 "3"
#define RQM_LCX_4 "4"
#define RQM_LCW_W8_1 "1"
#define RQM_LCW_W8_2 "2"
#define RQM_LCW_W8_4 "3"
#define RQM_LCW_W4_1 "0"
#define RQM_LCW_W4_2 "1"
#define RQM_LCW_W4_4 "2"
#define RQM_WSTEPK_W8(KS) "(32*" #KS ")"
#define RQM_WSTEPK_W4(KS) "(16*" #KS ")"

/* Sub-tile sequencing inside one stage: straight-line copies (W8, or a single
 * sub-tile) let ptxas schedule across sub-tiles; W4 with KS > 1 keeps one copy
 * in a loop so its group-boundary labels stay unique. */
#define RQM_KSLOOP_W8_1(body, step) body step
#define RQM_KSLOOP_W8_2(body, step) body step body step
#define RQM_KSLOOP_W8_4(body, step) body step body step body step body step
#define RQM_KSLOOP_W4_1(body, step) body step
#define RQM_KSLOOP_W4_LOOP(body, step, KS) \
    "  mov.u32 %sub, 0;\nsub_loop:\n" body step \
    "  add.u32 %sub, %sub, 1; setp.lt.u32 %pa, %sub, " KS "; @%pa bra.uni sub_loop;\n"
#define RQM_KSLOOP_W4_2(body, step) RQM_KSLOOP_W4_LOOP(body, step, "2")
#define RQM_KSLOOP_W4_4(body, step) RQM_KSLOOP_W4_LOOP(body, step, "4")

#define RQM_KERNEL(name, cfg, W, MT, NT, WM, WN, WK, THR, OCC, ST, KS, QX, QW, SYNC, RED) \
    RQM_KERNEL2(name, cfg, W, MT, NT, WM, WN, WK, THR, OCC, ST, KS, QX, QW, SYNC, RED, \
                RQM_BM(MT, WM), RQM_BN(NT, WN), RQM_GT(WM, WN), RQM_SX_##KS, RQM_SW_##W##_##KS, \
                RQM_LCX_##KS, RQM_LCW_##W##_##KS, RQM_LKS_##KS)

/* One kernel. cfg selects W8/W4 and bf16/f16 and W the matching RQM_W8/RQM_W4
 * sections; MT x NT is the warp tile in m16 x n8 units; the CTA holds WK K
 * groups of WM x WN warps (THR threads); ST is the cp.async ring depth, each
 * stage spanning KS 32-K sub-tiles; QX and QW are 16-byte chunks per thread
 * per stage. */
#define RQM_KERNEL2(name, cfg, W, MT, NT, WM, WN, WK, THR, OCC, ST, KS, QX, QW, SYNC, RED, \
                    BM, BN, GT, SX, SW, LCX, LCW, LKS) \
    ".visible .entry " name "(\n" RT_QUANT_LINEAR_PARAMS ")\n" \
    ".maxntid " #THR ", 1, 1\n.minnctapersm " #OCC "\n{\n" \
    RT_QUANT_LINEAR_REGS RQM_REGS \
    RQM_I_##MT(RQM_DECL_A, ~, ~, ~) \
    RQM_IJ(RQM_I_##MT, RQM_J_##NT, RQM_DECL_C, cfg) \
    RQM_J_##NT(RQM_DECL_J, ~, ~, ~) \
    RT_QUANT_LINEAR_LOAD_PARAMS \
    "  mov.b32 %one, " RQM_ONE_##cfg "; mov.b32 %magic, " RQM_MAGIC_##cfg "; mov.pred %bad, 0;\n" \
    "  mov.u32 %mk0, 0; mov.u32 %mk1, 0; mov.u32 %mk2, 0; mov.u32 %mk3, 0;\n" \
    "  mov.u32 %thr, %tid.x; and.b32 %lane, %thr, 31; shr.u32 %warp, %thr, 5;\n" \
    "  shr.u32 %gid, %lane, 2; and.b32 %t4, %lane, 3;\n" \
    "  div.u32 %kg, %warp, " #WM "*" #WN "; rem.u32 %wi, %warp, " #WM "*" #WN ";\n" \
    "  div.u32 %wm, %wi, " #WN "; rem.u32 %wn, %wi, " #WN ";\n" \
    "  rem.u32 %gt, %thr, " GT "; shl.b32 %gt16, %gt, 4;\n" \
    "  mov.u32 %m0, %ctaid.x; mul.lo.u32 %m0, %m0, " BM ";\n" \
    "  mov.u32 %n0, %ctaid.y; mul.lo.u32 %n0, %n0, " BN "; sub.u32 %nm1, %n, 1;\n" \
    "  mad.lo.u32 %er0, %wm, " #MT "*16, %gid; add.u32 %er0, %er0, %m0;\n" \
    "  mad.lo.u32 %ec0, %wn, " #NT "*8, %n0; mad.lo.u32 %ec0, %t4, 2, %ec0;\n" \
    RQM_##W##_PRE(LKS) \
    "  shl.b32 %unit, 1, %ush; sub.u32 %umask, %unit, 1; shr.u32 %ktot, %k, 5+" LKS ";\n" \
    "  add.u32 %nun, %ktot, %umask; shr.u32 %nun, %nun, %ush;\n" \
    "  mul.lo.u32 %kt0, %kg, %nun; div.u32 %kt0, %kt0, " #WK "; shl.b32 %kt0, %kt0, %ush;\n" \
    "  add.u32 %kt1, %kg, 1; mul.lo.u32 %kt1, %kt1, %nun; div.u32 %kt1, %kt1, " #WK ";\n" \
    "  shl.b32 %kt1, %kt1, %ush; min.u32 %kt1, %kt1, %ktot; min.u32 %kt0, %kt0, %kt1;\n" \
    "  sub.u32 %nkt, %kt1, %kt0;\n" \
    "  shl.b32 %r0, 1, %qsh; sub.u32 %qmask, %r0, 1; shl.b32 %kq, %kt0, " LKS "; shl.b32 %kqe, %kt1, " LKS ";\n" \
    "  shr.u32 %xrow, %gt, " LCX "; and.b32 %xcol, %gt, (1<<" LCX ")-1; shl.b32 %xcol, %xcol, 4;\n" \
    "  shr.u32 %wrow, %gt, " LCW "; and.b32 %wcol, %gt, (1<<" LCW ")-1; shl.b32 %wcol, %wcol, 4;\n" \
    "  mad.lo.u32 %dxo, %xrow, " SX ", %xcol;\n" \
    "  mad.lo.u32 %dwo, %wrow, " SW ", %wcol; add.u32 %dwo, %dwo, " BM "*" SX ";\n" \
    RQM_##W##_WOFF(KS) \
    "  cvt.u64.u32 %xoff, %xcol; add.u64 %xoff, %xoff, %x;\n" \
    "  mul.wide.u32 %off, %kt0, 64*" #KS "; add.u64 %xoff, %xoff, %off;\n" \
    RQM_Q_##QX(RQM_SETX, "(" GT ">>" LCX ")", ~, ~) \
    RQM_Q_##QW(RQM_SETW, "(" GT ">>" LCW ")", "(" BN "<<" LCW ")", GT) \
    RQM_##W##_INIT(~, RQM_J_##NT, #NT, ~) \
    "  mov.u32 %sbase, quant_shared;\n" \
    "  mad.lo.u32 %sbase, %kg, " #ST "*" RQM_STB(BM, BN, SX, SW) ", %sbase;\n" \
    "  mad.lo.u32 %sx, %wm, " #MT "*16, %gid; mul.lo.u32 %sx, %sx, " SX "; mad.lo.u32 %sx, %t4, 16, %sx;\n" \
    "  mad.lo.u32 %sw, %wn, " #NT "*8, %gid; mul.lo.u32 %sw, %sw, " SW ";\n" \
    "  mad.lo.u32 %sw, %t4, " RQM_WROWB_##cfg "/4, %sw; add.u32 %sw, %sw, " BM "*" SX ";\n" \
    RQM_IJ(RQM_I_##MT, RQM_J_##NT, RQM_ZERO_C, cfg) \
    "  mov.u32 %wr, 0;\n" \
    "pro_loop:\n" \
    "  setp.lt.u32 %pf, %wr, %nkt;\n" \
    RQM_LOADS("%wr", QX, QW, "((" GT ">>" LCX ")*" SX ")", "((" GT ">>" LCW ")*" SW ")", \
              "(64*" #KS ")", RQM_WSTEPK_##W(KS), RQM_STB(BM, BN, SX, SW)) \
    "  add.u32 %wr, %wr, 1; setp.lt.u32 %pa, %wr, " #ST "-1; @%pa bra.uni pro_loop;\n" \
    "  mov.u32 %rd, 0; mov.u32 %kt, %kt0;\n" \
    "  setp.ge.u32 %pa, %kt, %kt1; @%pa bra.uni main_done;\n" \
    "main_loop:\n" \
    "  cp.async.wait_group " #ST "-2;\n" \
    "  " SYNC "\n" \
    "  add.u32 %ktn, %kt, " #ST "-1; setp.lt.u32 %pf, %ktn, %kt1;\n" \
    RQM_LOADS("%wr", QX, QW, "((" GT ">>" LCX ")*" SX ")", "((" GT ">>" LCW ")*" SW ")", \
              "(64*" #KS ")", RQM_WSTEPK_##W(KS), RQM_STB(BM, BN, SX, SW)) \
    "  mad.lo.u32 %stg, %rd, " RQM_STB(BM, BN, SX, SW) ", %sbase;\n" \
    "  add.u32 %xs, %stg, %sx; add.u32 %ws, %stg, %sw;\n" \
    RQM_KSLOOP_##W##_##KS( \
        RQM_##W##_META(~, RQM_J_##NT, RQM_BASE_##cfg, RQM_CVT_##cfg) \
        RQM_J_##NT(RQM_TILE, RQM_I_##MT, cfg, SW) \
        RQM_I_##MT(RQM_ROWT, SX, RQM_J_##NT, cfg) \
        RQM_##W##_FLUSH(RQM_I_##MT, RQM_J_##NT, cfg), \
        "  add.u32 %xs, %xs, 64; add.u32 %ws, %ws, " RQM_WROWB_##cfg "; add.u32 %kq, %kq, 1;\n") \
    "  add.u32 %rd, %rd, 1; setp.eq.u32 %pa, %rd, " #ST "; @%pa mov.u32 %rd, 0;\n" \
    "  add.u32 %wr, %wr, 1; setp.eq.u32 %pa, %wr, " #ST "; @%pa mov.u32 %wr, 0;\n" \
    "  add.u32 %kt, %kt, 1; setp.lt.u32 %pa, %kt, %kt1; @%pa bra.uni main_loop;\n" \
    "main_done:\n" \
    "  cp.async.wait_group 0;\n" \
    RED(RQM_I_##MT, RQM_J_##NT, #NT, GT "*16", "(" #MT "*" #NT ")*" GT "*16", #WK) \
    "  mov.pred %pc, 0;\n" \
    RQM_J_##NT(RQM_EPI_J, RQM_I_##MT, W, #NT) \
    RQM_SLOW(RQM_I_##MT, #NT) \
    "  ret;\n}\n"

/* ---- decode kernel (qmmv): weights are the A operand, tokens the B operand ----
 * A CTA owns 16 weight rows and 8 * NTT tokens; its warps split K into
 * contiguous 128-K chunks. Each lane quad streams 128 contiguous bytes per
 * weight row (64 for W4) straight into registers, double-buffered one chunk
 * ahead, so decode-sized M reads weights at full DRAM burst efficiency.
 * Thread quad t owns K 32t..32t+31 of a chunk and MMA step s uses
 * 32t+4s..32t+4s+3. W4 requires group 128: one chunk is one scale group. */
#define RQV_L4(p, a) p "_" #a
#define RQV_L16(p) \
    p "_0, " p "_1, " p "_2, " p "_3, " p "_4, " p "_5, " p "_6, " p "_7, " \
    p "_8, " p "_9, " p "_10, " p "_11, " p "_12, " p "_13, " p "_14, " p "_15"
#define RQV_V4(p, a, b, c, d) "{" p "_" #a ", " p "_" #b ", " p "_" #c ", " p "_" #d "}"

#define RQV_DECLT(j) \
    "  .reg .b32 " RQV_L16("%xa" #j) ";\n" \
    "  .reg .b32 " RQV_L16("%xb" #j) ";\n" \
    "  .reg .f32 %d" #j "_0, %d" #j "_1, %d" #j "_2, %d" #j "_3, %e" #j "_0, %e" #j "_1, %e" #j "_2, %e" #j "_3;\n" \
    "  .reg .u64 %px" #j ";\n"
#define RQV_DECLT_1 RQV_DECLT(0)
#define RQV_DECLT_2 RQV_DECLT(0) RQV_DECLT(1)
#define RQV_DECLT_4 RQV_DECLT_2 RQV_DECLT(2) RQV_DECLT(3)

/* Token pointer for tile j: clamped to M - 1 so tail loads stay in bounds. */
#define RQV_SETT(j) \
    "  add.u32 %r0, %t0, " #j "*8; add.u32 %r0, %r0, %gid; min.u32 %r0, %r0, %mm1;\n" \
    "  mul.wide.u32 %px" #j ", %r0, %k; shl.b64 %px" #j ", %px" #j ", 1; add.u64 %px" #j ", %px" #j ", %x;\n" \
    "  add.u64 %px" #j ", %px" #j ", %off;\n" \
    "  mov.f32 %d" #j "_0, 0f00000000; mov.f32 %d" #j "_1, 0f00000000;\n" \
    "  mov.f32 %d" #j "_2, 0f00000000; mov.f32 %d" #j "_3, 0f00000000;\n" \
    "  mov.f32 %e" #j "_0, 0f00000000; mov.f32 %e" #j "_1, 0f00000000;\n" \
    "  mov.f32 %e" #j "_2, 0f00000000; mov.f32 %e" #j "_3, 0f00000000;\n"
#define RQV_SETT_1 RQV_SETT(0)
#define RQV_SETT_2 RQV_SETT(0) RQV_SETT(1)
#define RQV_SETT_4 RQV_SETT_2 RQV_SETT(2) RQV_SETT(3)

#define RQV_LDX(j, buf) \
    "  @%pn ld.global.nc.v4.u32 " RQV_V4("%x" buf #j, 0, 1, 2, 3) ", [%px" #j "];\n" \
    "  @%pn ld.global.nc.v4.u32 " RQV_V4("%x" buf #j, 4, 5, 6, 7) ", [%px" #j "+16];\n" \
    "  @%pn ld.global.nc.v4.u32 " RQV_V4("%x" buf #j, 8, 9, 10, 11) ", [%px" #j "+32];\n" \
    "  @%pn ld.global.nc.v4.u32 " RQV_V4("%x" buf #j, 12, 13, 14, 15) ", [%px" #j "+48];\n" \
    "  add.u64 %px" #j ", %px" #j ", 256;\n"
#define RQV_LDX_1(buf) RQV_LDX(0, buf)
#define RQV_LDX_2(buf) RQV_LDX(0, buf) RQV_LDX(1, buf)
#define RQV_LDX_4(buf) RQV_LDX_2(buf) RQV_LDX(2, buf) RQV_LDX(3, buf)

#define RQV_LDW_W8(buf) \
    "  @%pn ld.global.cs.v4.u32 " RQV_V4("%w" buf, 0, 1, 2, 3) ", [%pw0];\n" \
    "  @%pn ld.global.cs.v4.u32 " RQV_V4("%w" buf, 4, 5, 6, 7) ", [%pw0+16];\n" \
    "  @%pn ld.global.cs.v4.u32 " RQV_V4("%w" buf, 8, 9, 10, 11) ", [%pw1];\n" \
    "  @%pn ld.global.cs.v4.u32 " RQV_V4("%w" buf, 12, 13, 14, 15) ", [%pw1+16];\n" \
    "  add.u64 %pw0, %pw0, 128; add.u64 %pw1, %pw1, 128;\n"
#define RQV_LDW_W4(buf) \
    "  @%pn ld.global.cs.v4.u32 " RQV_V4("%w" buf, 0, 1, 2, 3) ", [%pw0];\n" \
    "  @%pn ld.global.cs.v4.u32 " RQV_V4("%w" buf, 4, 5, 6, 7) ", [%pw1];\n" \
    "  @%pn ld.global.nc.f32 %z" buf "0, [%pz0]; @%pn ld.global.nc.f32 %z" buf "1, [%pz1];\n" \
    "  @%pn ld.global.nc.f32 %s" buf "0, [%ps0]; @%pn ld.global.nc.f32 %s" buf "1, [%ps1];\n" \
    "  add.u64 %pw0, %pw0, 64; add.u64 %pw1, %pw1, 64;\n" \
    "  add.u64 %pz0, %pz0, 4; add.u64 %pz1, %pz1, 4; add.u64 %ps0, %ps0, 4; add.u64 %ps1, %ps1, 4;\n"

#define RQV_MMA(j, kind, acc, buf, x0, x1) \
    "  mma.sync.aligned.m16n8k16.row.col.f32." kind "." kind ".f32 {%" acc #j "_0, %" acc #j "_1, %" acc #j "_2, %" \
    acc #j "_3}, {%a0, %a1, %a2, %a3}, {%x" buf #j "_" #x0 ", %x" buf #j "_" #x1 "}, {%" acc #j "_0, %" acc #j \
    "_1, %" acc #j "_2, %" acc #j "_3};\n"
#define RQV_MMA_1(kind, acc, buf, x0, x1) RQV_MMA(0, kind, acc, buf, x0, x1)
#define RQV_MMA_2(kind, acc, buf, x0, x1) RQV_MMA(0, kind, acc, buf, x0, x1) RQV_MMA(1, kind, acc, buf, x0, x1)
#define RQV_MMA_4(kind, acc, buf, x0, x1) \
    RQV_MMA_2(kind, acc, buf, x0, x1) RQV_MMA(2, kind, acc, buf, x0, x1) RQV_MMA(3, kind, acc, buf, x0, x1)

/* W8 step s reads word s of each weight row (k 32t+4s..+3). */
#define RQV_STEP8(s, s8, x0, x1, kind, deq, NTT, buf) \
    deq("%w" buf "_" #s, "%a0", "%a2") deq("%w" buf "_" #s8, "%a1", "%a3") \
    RQV_MMA_##NTT(kind, "d", buf, x0, x1)

#define RQV_BODY_W8(kind, deq, NTT, buf) \
    RQV_STEP8(0, 8, 0, 1, kind, deq, NTT, buf) RQV_STEP8(1, 9, 2, 3, kind, deq, NTT, buf) \
    RQV_STEP8(2, 10, 4, 5, kind, deq, NTT, buf) RQV_STEP8(3, 11, 6, 7, kind, deq, NTT, buf) \
    RQV_STEP8(4, 12, 8, 9, kind, deq, NTT, buf) RQV_STEP8(5, 13, 10, 11, kind, deq, NTT, buf) \
    RQV_STEP8(6, 14, 12, 13, kind, deq, NTT, buf) RQV_STEP8(7, 15, 14, 15, kind, deq, NTT, buf)

/* Generic W4 word -> four exact code pairs (k 8i+0,1 / 2,3 / 4,5 / 6,7). */
#define RQV_DQ4(src, zn, kind, base, d0, d1, d2, d3) \
    "  shr.u32 %u, " src ", 4;\n" \
    "  prmt.b32 " d0 ", " src ", %u, 0x0400; lop3.b32 " d0 ", " d0 ", 0x000f000f, " base ", 0xea;\n" \
    "  prmt.b32 " d1 ", " src ", %u, 0x0501; lop3.b32 " d1 ", " d1 ", 0x000f000f, " base ", 0xea;\n" \
    "  prmt.b32 " d2 ", " src ", %u, 0x0602; lop3.b32 " d2 ", " d2 ", 0x000f000f, " base ", 0xea;\n" \
    "  prmt.b32 " d3 ", " src ", %u, 0x0703; lop3.b32 " d3 ", " d3 ", 0x000f000f, " base ", 0xea;\n" \
    "  fma.rn." kind "x2 " d0 ", " d0 ", %one, " zn "; fma.rn." kind "x2 " d1 ", " d1 ", %one, " zn ";\n" \
    "  fma.rn." kind "x2 " d2 ", " d2 ", %one, " zn "; fma.rn." kind "x2 " d3 ", " d3 ", %one, " zn ";\n"

#define RQV_WORD4(i, i4, xa, xb, xc, xd, kind, base, NTT, buf) \
    RQV_DQ4("%w" buf "_" #i, "%zn0", kind, base, "%p0", "%p1", "%p2", "%p3") \
    RQV_DQ4("%w" buf "_" #i4, "%zn1", kind, base, "%p4", "%p5", "%p6", "%p7") \
    "  mov.b32 %a0, %p0; mov.b32 %a1, %p4; mov.b32 %a2, %p1; mov.b32 %a3, %p5;\n" \
    RQV_MMA_##NTT(kind, "e", buf, xa, xb) \
    "  mov.b32 %a0, %p2; mov.b32 %a1, %p6; mov.b32 %a2, %p3; mov.b32 %a3, %p7;\n" \
    RQV_MMA_##NTT(kind, "e", buf, xc, xd)

#define RQV_CONVZ(r, buf, base, cvt) \
    "  cvt.rni.f32.f32 %f1, %z" buf #r "; setp.neu.f32 %pb, %f1, %z" buf #r ";\n" \
    "  setp.lt.or.f32 %pb, %z" buf #r ", 0f00000000, %pb; setp.gt.or.f32 %pb, %z" buf #r ", 0f41700000, %pb;\n" \
    "  abs.f32 %f1, %s" buf #r "; setp.gtu.or.f32 %pb, %f1, 0f67800000, %pb;\n" \
    "  mov.f32 %sr" #r ", %s" buf #r "; @%pb mov.f32 %sr" #r ", 0f7fc00000;\n" \
    "  add.f32 %f1, %z" buf #r ", " base "; neg.f32 %f1, %f1; cvt.rn." cvt ".f32 %zn" #r ", %f1, %f1;\n"

#define RQV_FOLDJ(j) \
    "  fma.rn.f32 %d" #j "_0, %e" #j "_0, %sr0, %d" #j "_0; fma.rn.f32 %d" #j "_1, %e" #j "_1, %sr0, %d" #j "_1;\n" \
    "  fma.rn.f32 %d" #j "_2, %e" #j "_2, %sr1, %d" #j "_2; fma.rn.f32 %d" #j "_3, %e" #j "_3, %sr1, %d" #j "_3;\n" \
    "  mov.f32 %e" #j "_0, 0f00000000; mov.f32 %e" #j "_1, 0f00000000;\n" \
    "  mov.f32 %e" #j "_2, 0f00000000; mov.f32 %e" #j "_3, 0f00000000;\n"
#define RQV_FOLD_1 RQV_FOLDJ(0)
#define RQV_FOLD_2 RQV_FOLDJ(0) RQV_FOLDJ(1)
#define RQV_FOLD_4 RQV_FOLD_2 RQV_FOLDJ(2) RQV_FOLDJ(3)

#define RQV_BODY_W4(kind, base, zbase, cvt, NTT, buf) \
    RQV_CONVZ(0, buf, zbase, cvt) RQV_CONVZ(1, buf, zbase, cvt) \
    RQV_WORD4(0, 4, 0, 1, 2, 3, kind, base, NTT, buf) RQV_WORD4(1, 5, 4, 5, 6, 7, kind, base, NTT, buf) \
    RQV_WORD4(2, 6, 8, 9, 10, 11, kind, base, NTT, buf) RQV_WORD4(3, 7, 12, 13, 14, 15, kind, base, NTT, buf) \
    RQV_FOLD_##NTT

#define RQV_BODY_W8BF(NTT, buf) RQV_BODY_W8("bf16", RQM_DQ8B, NTT, buf)
#define RQV_BODY_W8HF(NTT, buf) RQV_BODY_W8("f16", RQM_DQ8H, NTT, buf)
#define RQV_BODY_W4BF(NTT, buf) RQV_BODY_W4("bf16", "0x43004300", "0f43000000", "bf16x2", NTT, buf)
#define RQV_BODY_W4HF(NTT, buf) RQV_BODY_W4("f16", "0x64006400", "0f44800000", "f16x2", NTT, buf)

/* Weight-row pointers (rows clamped to N - 1) plus W4 metadata pointers. */
#define RQV_SETW_W8 \
    "  mul.wide.u32 %pw0, %rw0, %k; add.u64 %pw0, %pw0, %w; mul.wide.u32 %pw1, %rw1, %k; add.u64 %pw1, %pw1, %w;\n" \
    "  mul.wide.u32 %off, %c0, 128; add.u64 %off, %off, %wq; add.u64 %pw0, %pw0, %off; add.u64 %pw1, %pw1, %off;\n"
#define RQV_SETW_W4 \
    "  shr.u32 %r0, %k, 1;\n" \
    "  mul.wide.u32 %pw0, %rw0, %r0; add.u64 %pw0, %pw0, %w; mul.wide.u32 %pw1, %rw1, %r0; add.u64 %pw1, %pw1, %w;\n" \
    "  mul.wide.u32 %off, %c0, 64; add.u64 %off, %off, %wq; add.u64 %pw0, %pw0, %off; add.u64 %pw1, %pw1, %off;\n" \
    "  mad.lo.u32 %r0, %rw0, %groups, %c0; mad.wide.u32 %pz0, %r0, 4, %zero; mad.wide.u32 %ps0, %r0, 4, %scale;\n" \
    "  mad.lo.u32 %r0, %rw1, %groups, %c0; mad.wide.u32 %pz1, %r0, 4, %zero; mad.wide.u32 %ps1, %r0, 4, %scale;\n"
#define RQV_WQ_W8 "32"
#define RQV_WQ_W4 "16"

#define RQV_RED_STJ(j) "  st.shared.v4.f32 [%r1 + " #j "*512], {%d" #j "_0, %d" #j "_1, %d" #j "_2, %d" #j "_3};\n"
#define RQV_RED_ADDJ(j) \
    "  ld.shared.v4.f32 {%q0, %q1, %q2, %q3}, [%r1 + " #j "*512];\n" \
    "  add.f32 %d" #j "_0, %d" #j "_0, %q0; add.f32 %d" #j "_1, %d" #j "_1, %q1;\n" \
    "  add.f32 %d" #j "_2, %d" #j "_2, %q2; add.f32 %d" #j "_3, %d" #j "_3, %q3;\n"
#define RQV_RED_ST_1 RQV_RED_STJ(0)
#define RQV_RED_ST_2 RQV_RED_STJ(0) RQV_RED_STJ(1)
#define RQV_RED_ST_4 RQV_RED_ST_2 RQV_RED_STJ(2) RQV_RED_STJ(3)
#define RQV_RED_ADD_1 RQV_RED_ADDJ(0)
#define RQV_RED_ADD_2 RQV_RED_ADDJ(0) RQV_RED_ADDJ(1)
#define RQV_RED_ADD_4 RQV_RED_ADD_2 RQV_RED_ADDJ(2) RQV_RED_ADDJ(3)

/* D rows are weight rows (gid, gid + 8) and columns are tokens (2t, 2t + 1). */
#define RQV_W8_VALUE(j, e, r) "  mul.f32 %v, %d" #j "_" #e ", %sr" r ";\n"
#define RQV_W4_VALUE(j, e, r) "  mov.f32 %v, %d" #j "_" #e ";\n"
#define RQV_EPI1(j, e, roff, coff, r, VAL) \
    "  add.u32 %ec, %rn0, " roff "; add.u32 %er, %t0, " #j "*8+" coff "; mad.lo.u32 %er, %t4, 2, %er;\n" \
    "  setp.ge.u32 %pa, %er, %m; setp.ge.or.u32 %pa, %ec, %n, %pa; @%pa bra.uni epi_" #j #e ";\n" \
    VAL(j, e, r) \
    "  testp.finite.f32 %pb, %v; @!%pb or.b64 %mask, %mask, 1<<(" #j "*4+" #e ");\n" \
    "  @!%pb bra.uni epi_" #j #e ";\n" \
    "  cvt.u64.u32 %col64, %ec;\n" \
    RT_QUANT_EPILOGUE("%er", "%ec", "%v") \
    "epi_" #j #e ":\n"
#define RQV_EPIJ(j, VAL) \
    RQV_EPI1(j, 0, "0", "0", "0", VAL) RQV_EPI1(j, 1, "0", "1", "0", VAL) \
    RQV_EPI1(j, 2, "8", "0", "1", VAL) RQV_EPI1(j, 3, "8", "1", "1", VAL)
#define RQV_EPI_1(VAL) RQV_EPIJ(0, VAL)
#define RQV_EPI_2(VAL) RQV_EPIJ(0, VAL) RQV_EPIJ(1, VAL)
#define RQV_EPI_4(VAL) RQV_EPI_2(VAL) RQV_EPIJ(2, VAL) RQV_EPIJ(3, VAL)
#define RQV_EPI_PRE_W8 \
    "  mad.wide.u32 %addr, %rw0, 4, %scale; ld.global.nc.f32 %sr0, [%addr];\n" \
    "  mad.wide.u32 %addr, %rw1, 4, %scale; ld.global.nc.f32 %sr1, [%addr];\n" \
    "  abs.f32 %f1, %sr0; setp.gtu.f32 %pb, %f1, 0f67800000; @%pb mov.f32 %sr0, 0f7fc00000;\n" \
    "  abs.f32 %f1, %sr1; setp.gtu.f32 %pb, %f1, 0f67800000; @%pb mov.f32 %sr1, 0f7fc00000;\n"
#define RQV_EPI_PRE_W4

#define RQV_KERNEL(name, cfg, W, NTT) \
    ".visible .entry " name "(\n" RT_QUANT_LINEAR_PARAMS ")\n" \
    ".maxntid 256, 1, 1\n{\n" \
    RT_QUANT_LINEAR_REGS \
    "  .reg .pred %pa, %pb, %pn;\n" \
    "  .reg .u32 %thr, %lane, %warp, %nw, %gid, %t4, %rn0, %rw0, %rw1, %t0, %mm1, %nch, %c0, %c1, %c, %r0, %r1, %r2;\n" \
    "  .reg .u32 %er, %ec, %idx;\n" \
    "  .reg .u64 %pw0, %pw1, %pz0, %pz1, %ps0, %ps1, %wq, %off, %addr, %mask, %bit;\n" \
    "  .reg .b32 " RQV_L16("%wa") ";\n  .reg .b32 " RQV_L16("%wb") ";\n" \
    "  .reg .b32 %a0, %a1, %a2, %a3, %p0, %p1, %p2, %p3, %p4, %p5, %p6, %p7, %u, %one, %magic, %zn0, %zn1;\n" \
    "  .reg .f32 %q0, %q1, %q2, %q3, %f1, %v, %za0, %za1, %zb0, %zb1, %sa0, %sa1, %sb0, %sb1, %sr0, %sr1;\n" \
    RQV_DECLT_##NTT \
    RT_QUANT_LINEAR_LOAD_PARAMS \
    "  mov.b32 %one, " RQM_ONE_##cfg "; mov.b32 %magic, " RQM_MAGIC_##cfg "; mov.u64 %mask, 0;\n" \
    "  mov.f32 %sr0, 0f00000000; mov.f32 %sr1, 0f00000000;\n" \
    "  mov.u32 %thr, %tid.x; and.b32 %lane, %thr, 31; shr.u32 %warp, %thr, 5; mov.u32 %nw, %ntid.x; shr.u32 %nw, %nw, 5;\n" \
    "  shr.u32 %gid, %lane, 2; and.b32 %t4, %lane, 3;\n" \
    "  mov.u32 %rn0, %ctaid.x; shl.b32 %rn0, %rn0, 4; add.u32 %rn0, %rn0, %gid;\n" \
    "  sub.u32 %r0, %n, 1; min.u32 %rw0, %rn0, %r0; add.u32 %rw1, %rn0, 8; min.u32 %rw1, %rw1, %r0;\n" \
    "  mov.u32 %t0, %ctaid.y; mul.lo.u32 %t0, %t0, " #NTT "*8; sub.u32 %mm1, %m, 1;\n" \
    "  shr.u32 %nch, %k, 7; mul.lo.u32 %c0, %warp, %nch; div.u32 %c0, %c0, %nw;\n" \
    "  add.u32 %c1, %warp, 1; mul.lo.u32 %c1, %c1, %nch; div.u32 %c1, %c1, %nw;\n" \
    "  mul.wide.u32 %wq, %t4, " RQV_WQ_##W ";\n" \
    RQV_SETW_##W \
    "  mul.wide.u32 %off, %t4, 64; mul.wide.u32 %addr, %c0, 256; add.u64 %off, %off, %addr;\n" \
    RQV_SETT_##NTT \
    "  setp.lt.u32 %pn, %c0, %c1;\n" \
    RQV_LDW_##W("a") RQV_LDX_##NTT("a") \
    "  mov.u32 %c, %c0;\n" \
    "chunk_loop:\n" \
    "  setp.ge.u32 %pa, %c, %c1; @%pa bra.uni chunk_done;\n" \
    "  add.u32 %c, %c, 1; setp.lt.u32 %pn, %c, %c1;\n" \
    RQV_LDW_##W("b") RQV_LDX_##NTT("b") \
    RQV_BODY_##cfg(NTT, "a") \
    "  setp.ge.u32 %pa, %c, %c1; @%pa bra.uni chunk_done;\n" \
    "  add.u32 %c, %c, 1; setp.lt.u32 %pn, %c, %c1;\n" \
    RQV_LDW_##W("a") RQV_LDX_##NTT("a") \
    RQV_BODY_##cfg(NTT, "b") \
    "  bra.uni chunk_loop;\n" \
    "chunk_done:\n" \
    "  mov.u32 %r2, quant_shared; mad.lo.u32 %r1, %warp, " #NTT "*512, %r2; mad.lo.u32 %r1, %lane, 16, %r1;\n" \
    "  setp.eq.u32 %pa, %warp, 0; @%pa bra.uni red_sync;\n" \
    RQV_RED_ST_##NTT \
    "red_sync:\n" \
    "  bar.sync 0;\n" \
    "  setp.ne.u32 %pa, %warp, 0; @%pa ret;\n" \
    "  mov.u32 %r0, 1;\n" \
    "red_loop:\n" \
    "  setp.ge.u32 %pa, %r0, %nw; @%pa bra.uni red_done;\n" \
    "  add.u32 %r1, %r1, " #NTT "*512;\n" \
    RQV_RED_ADD_##NTT \
    "  add.u32 %r0, %r0, 1; bra.uni red_loop;\n" \
    "red_done:\n" \
    RQV_EPI_PRE_##W \
    RQV_EPI_##NTT(RQV_##W##_VALUE) \
    "  setp.eq.u64 %pa, %mask, 0; @%pa bra.uni slow_done;\n" \
    "  mov.u32 %idx, 0;\n" \
    "slow_loop:\n" \
    "  and.b64 %bit, %mask, 1; setp.eq.u64 %pa, %bit, 0; @%pa bra.uni slow_next;\n" \
    "  shr.u32 %r1, %idx, 2; and.b32 %r0, %idx, 3;\n" \
    "  shr.u32 %ec, %r0, 1; shl.b32 %ec, %ec, 3; add.u32 %ec, %ec, %rn0;\n" \
    "  and.b32 %er, %r0, 1; mad.lo.u32 %er, %r1, 8, %er; mad.lo.u32 %er, %t4, 2, %er; add.u32 %er, %er, %t0;\n" \
    "  call (%v), quant_exact_half_dot, (%x, %w, %scale, %zero, %er, %ec, %k, %groups, %group_shift, %dtype);\n" \
    "  cvt.u64.u32 %col64, %ec;\n" \
    RT_QUANT_EPILOGUE("%er", "%ec", "%v") \
    "slow_next:\n" \
    "  shr.b64 %mask, %mask, 1; add.u32 %idx, %idx, 1;\n" \
    "  setp.ne.u64 %pa, %mask, 0; @%pa bra.uni slow_loop;\n" \
    "slow_done:\n" \
    "  ret;\n}\n"

/* Per-personality constants: zero-point exponent base, its packed conversion,
 * the FMA unit (W4) or FP16 code offset 1152 (W8), and the dequant magic. */
#define RQM_BASE_W4BF "0f43000000"
#define RQM_BASE_W4HF "0f44800000"
#define RQM_CVT_W4BF "bf16x2"
#define RQM_CVT_W4HF "f16x2"
#define RQM_ONE_W8BF "0"
#define RQM_ONE_W8HF "0x64806480"
#define RQM_ONE_W4BF "0x3f803f80"
#define RQM_ONE_W4HF "0x3c003c00"
#define RQM_MAGIC_W8BF "0x4B000000"
#define RQM_MAGIC_W8HF "0x64646464"
#define RQM_MAGIC_W4BF "0"
#define RQM_MAGIC_W4HF "0"
#define RQM_WROWB_NUM_W8 32
#define RQM_WROWB_NUM_W4 16
#define RQM_SYNC_CTA "bar.sync 0;"
#define RQM_SYNC_WARP "bar.warp.sync -1;"
/* Two-warp K groups synchronize on named barrier 1 + group over 64 threads. */
#define RQM_SYNC_WARP2 "add.u32 %r0, %kg, 1; bar.sync %r0, 64;"
#define RQM_SXN(KS) (64 * (KS) + ((KS) > 1 ? 64 : 0))
#define RQM_SWN_W8(KS) (32 * (KS) + ((KS) > 1 ? 32 : 0))
#define RQM_SWN_W4(KS) (16 * (KS) + ((KS) > 1 ? 16 : 0))

/* Kernel specs: X(id, W, MT, NT, WM, WN, WK, THR, OCC, ST, KS, QX, QW, SYNC, RED) with
 * THR = 32 * WM * WN * WK. A stage holds BM x 32KS activations and BN x 32KS
 * weights; QX and QW (16-byte chunks per thread) must cover its BM * 4KS and
 * BN * (2KS for W8, KS for W4) chunks. */
#define RQM_SPECS(X) \
    X(w8_wide, W8, 4, 4, 2, 2, 1, 128, 3, 4, 1, 4, 1, CTA, RQM_NORED) \
    X(w8_mid, W8, 4, 4, 1, 1, 4, 128, 1, 2, 1, 8, 2, WARP, RQM_REDUCE) \
    X(w8_m32, W8, 2, 2, 1, 4, 1, 128, 1, 4, 4, 4, 4, CTA, RQM_NORED) \
    X(w8_skinny, W8, 2, 4, 1, 1, 4, 128, 1, 4, 1, 4, 2, WARP, RQM_REDUCE) \
    X(w4_wide, W4, 2, 4, 2, 4, 1, 256, 1, 4, 1, 1, 1, CTA, RQM_NORED) \
    X(w4_mid, W4, 4, 4, 1, 1, 4, 128, 1, 2, 1, 8, 1, WARP, RQM_REDUCE) \
    X(w4_skinny, W4, 2, 4, 1, 1, 4, 128, 1, 4, 1, 4, 1, WARP, RQM_REDUCE)

#define RQM_EMIT_ONE(id, cfg, W, MT, NT, WM, WN, WK, THR, OCC, ST, KS, QX, QW, SYNC, RED, kind) \
    RQM_KERNEL("qmma_" #id "_" kind, cfg, W, MT, NT, WM, WN, WK, THR, OCC, ST, KS, QX, QW, RQM_SYNC_##SYNC, RED)
#define RQM_EMIT(id, W, MT, NT, WM, WN, WK, THR, OCC, ST, KS, QX, QW, SYNC, RED) \
    RQM_EMIT_ONE(id, W##BF, W, MT, NT, WM, WN, WK, THR, OCC, ST, KS, QX, QW, SYNC, RED, "bf16") \
    RQM_EMIT_ONE(id, W##HF, W, MT, NT, WM, WN, WK, THR, OCC, ST, KS, QX, QW, SYNC, RED, "f16")

/* Decode kernels: X(id, W, NTT) handle M <= 8 * NTT tokens per CTA row. */
#define RQV_SPECS(X) X(w8_t1, W8, 1) X(w8_t2, W8, 2) X(w4_t1, W4, 1) X(w4_t2, W4, 2)
#define RQV_EMIT(id, W, NTT) \
    RQV_KERNEL("qmmv_" #id "_bf16", W##BF, W, NTT) RQV_KERNEL("qmmv_" #id "_f16", W##HF, W, NTT)

#define RT_QUANT_MMA_PTX RQM_SPECS(RQM_EMIT) RQV_SPECS(RQV_EMIT)

/* Host-side launch geometry generated from the same specs. */
typedef enum {
#define RQM_ENUM(id, W, MT, NT, WM, WN, WK, THR, OCC, ST, KS, QX, QW, SYNC, RED) RT_QMMA_##id,
#define RQV_ENUM(id, W, NTT) RT_QMMV_##id,
    RQM_SPECS(RQM_ENUM) RQV_SPECS(RQV_ENUM)
#undef RQM_ENUM
#undef RQV_ENUM
    RT_QMMA_COUNT
} RtQmmaKernel;

typedef struct {
    const char *entry[2]; /* bf16, f16 */
    uint32_t bm, bn, threads, smem; /* threads == 0: decode kernel, sized per launch */
    uint32_t bk;                     /* K granularity: K must be a multiple of bk */
} RtQmmaSpec;

static const RtQmmaSpec rt_qmma_specs[RT_QMMA_COUNT] = {
#define RQM_ROW(id, W, MT, NT, WM, WN, WK, THR, OCC, ST, KS, QX, QW, SYNC, RED) \
    [RT_QMMA_##id] = { { "qmma_" #id "_bf16", "qmma_" #id "_f16" }, 16 * MT * WM, 8 * NT * WN, THR, \
                       WK * ST * (16 * MT * WM * RQM_SXN(KS) + 8 * NT * WN * RQM_SWN_##W(KS)), 32 * KS },
#define RQV_ROW(id, W, NTT) \
    [RT_QMMV_##id] = { { "qmmv_" #id "_bf16", "qmmv_" #id "_f16" }, 8 * NTT, 16, 0, 0, 128 },
    RQM_SPECS(RQM_ROW) RQV_SPECS(RQV_ROW)
#undef RQM_ROW
#undef RQV_ROW
};

#endif /* ALIEN_ML_RT_CUDA_QUANT_MMA_H */
