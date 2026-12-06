#ifndef ALIEN_ML_RT_CUDA_QUANT_W4_TURBO_H
#define ALIEN_ML_RT_CUDA_QUANT_W4_TURBO_H

/* Packed storage is [padded_N/8, padded_K/128, 32 lanes, 4 words].
 * A lane uses four 32-K words for one output row. In each word, the even and
 * odd K members of each of four pairs occupy matching nibbles of its low and
 * high halves. This matches the B fragments of m16n8k16 and gives each warp
 * a coalesced 512-byte load. The wire buffer is padded to 16 rows and 128 K.
 */
#define W4T_PTX_PACK \
    ".version 7.1\n" \
    ".target sm_80\n" \
    ".address_size 64\n" \
    ".visible .entry w4t_pack(\n" \
    "    .param .u64 src, .param .u64 dst, .param .u32 n,\n" \
    "    .param .u32 k, .param .u32 padded_k\n" \
    ") .maxntid 256, 1, 1 {\n" \
    "    .reg .u32 %r<26>;\n" \
    "    .reg .u64 %p<4>;\n" \
    "    .reg .pred %outside, %load;\n" \
    "    ld.param.u64 %p0, [src];\n" \
    "    ld.param.u64 %p1, [dst];\n" \
    "    ld.param.u32 %r0, [n];\n" \
    "    ld.param.u32 %r1, [k];\n" \
    "    ld.param.u32 %r2, [padded_k];\n" \
    "    mov.u32 %r3, %ctaid.x;\n" \
    "    mov.u32 %r4, %tid.x;\n" \
    "    mad.lo.u32 %r5, %r3, 256, %r4;\n" \
    "    and.b32 %r6, %r5, 3;\n" \
    "    bfe.u32 %r7, %r5, 2, 5;\n" \
    "    shr.u32 %r8, %r5, 7;\n" \
    "    shr.u32 %r9, %r2, 7;\n" \
    "    div.u32 %r10, %r8, %r9;\n" \
    "    rem.u32 %r11, %r8, %r9;\n" \
    "    shr.u32 %r12, %r7, 2;\n" \
    "    mad.lo.u32 %r12, %r10, 8, %r12;\n" \
    "    mov.u32 %r14, 0;\n" \
    "    setp.ge.u32 %outside, %r12, %r0;\n" \
    "    @%outside bra pack_store;\n" \
    "    add.u32 %r15, %r1, 7;\n" \
    "    shr.u32 %r15, %r15, 3;\n" \
    "    // Each 32-K word gathers one pair from each of four input words.\n" \
    "    shl.b32 %r16, %r6, 2;\n" \
    "    mad.lo.u32 %r16, %r11, 16, %r16;\n" \
    "    mad.lo.u32 %r17, %r12, %r15, %r16;\n" \
    "    mul.wide.u32 %p2, %r17, 4;\n" \
    "    add.u64 %p2, %p0, %p2;\n" \
    "    and.b32 %r18, %r7, 3;\n" \
    "    shl.b32 %r18, %r18, 3;\n" \
    "    mov.u32 %r19, 0;\n" \
    "    mov.u32 %r20, 0;\n" \
    "    mov.u32 %r21, 0;\n" \
    "    mov.u32 %r22, 0;\n" \
    "    setp.lt.u32 %load, %r16, %r15;\n" \
    "    @%load ld.global.u32 %r19, [%p2];\n" \
    "    add.u32 %r23, %r16, 1;\n" \
    "    setp.lt.u32 %load, %r23, %r15;\n" \
    "    @%load ld.global.u32 %r20, [%p2+4];\n" \
    "    add.u32 %r23, %r16, 2;\n" \
    "    setp.lt.u32 %load, %r23, %r15;\n" \
    "    @%load ld.global.u32 %r21, [%p2+8];\n" \
    "    add.u32 %r23, %r16, 3;\n" \
    "    setp.lt.u32 %load, %r23, %r15;\n" \
    "    @%load ld.global.u32 %r22, [%p2+12];\n" \
    "    bfe.u32 %r19, %r19, %r18, 8;\n" \
    "    bfe.u32 %r20, %r20, %r18, 8;\n" \
    "    bfe.u32 %r21, %r21, %r18, 8;\n" \
    "    bfe.u32 %r22, %r22, %r18, 8;\n" \
    "    shl.b32 %r20, %r20, 8;\n" \
    "    shl.b32 %r21, %r21, 16;\n" \
    "    shl.b32 %r22, %r22, 24;\n" \
    "    lop3.b32 %r24, %r19, %r20, %r21, 0xfe;\n" \
    "    or.b32 %r24, %r24, %r22;\n" \
    "    // Route even and odd nibbles of all four pairs to separate halves.\n" \
    "    and.b32 %r25, %r24, 0x0f0f0f0f;\n" \
    "    shr.u32 %r23, %r24, 4;\n" \
    "    and.b32 %r23, %r23, 0x0f0f0f0f;\n" \
    "    bfe.u32 %r19, %r25, 8, 4;\n" \
    "    bfe.u32 %r20, %r25, 16, 4;\n" \
    "    bfe.u32 %r21, %r25, 24, 4;\n" \
    "    shl.b32 %r19, %r19, 4;\n" \
    "    shl.b32 %r20, %r20, 8;\n" \
    "    shl.b32 %r21, %r21, 12;\n" \
    "    and.b32 %r25, %r25, 15;\n" \
    "    lop3.b32 %r25, %r25, %r19, %r20, 0xfe;\n" \
    "    or.b32 %r25, %r25, %r21;\n" \
    "    bfe.u32 %r19, %r23, 8, 4;\n" \
    "    bfe.u32 %r20, %r23, 16, 4;\n" \
    "    bfe.u32 %r21, %r23, 24, 4;\n" \
    "    shl.b32 %r19, %r19, 4;\n" \
    "    shl.b32 %r20, %r20, 8;\n" \
    "    shl.b32 %r21, %r21, 12;\n" \
    "    and.b32 %r23, %r23, 15;\n" \
    "    lop3.b32 %r23, %r23, %r19, %r20, 0xfe;\n" \
    "    or.b32 %r23, %r23, %r21;\n" \
    "    shl.b32 %r23, %r23, 16;\n" \
    "    or.b32 %r14, %r25, %r23;\n" \
    "pack_store:\n" \
    "    mul.wide.u32 %p3, %r5, 4;\n" \
    "    add.u64 %p3, %p1, %p3;\n" \
    "    st.global.u32 [%p3], %r14;\n" \
    "    ret;\n" \
    "}\n"

#define W4T_PTX_PARAMS \
    "(\n" \
    "    .param .u64 x, .param .u64 packed, .param .u64 scales,\n" \
    "    .param .u64 zeros, .param .u64 bias, .param .u64 residual, .param .u64 out,\n" \
    "    .param .u32 m, .param .u32 n, .param .u32 k, .param .u32 padded_k,\n" \
    "    .param .u32 group_size, .param .u32 dtype\n" \
    ") .maxntid 256, 1, 1 {\n"

/* Low FP16 nibbles become 1024+q, while high nibbles become 1024+16*q.
 * HFMA2 recovers the high pair without an extra shift. BF16 has a 7-bit
 * mantissa, so use two low masks and BF16x2 subtraction via FMA.
 */
#define W4T_PTX_DECODE_F16(word) \
    "    lop3.b32 %b0, " word ", 0x000f000f, 0x64006400, 0xea;\n" \
    "    lop3.b32 %b1, " word ", 0x00f000f0, 0x64006400, 0xea;\n" \
    "    sub.f16x2 %b0, %b0, %hcenter;\n" \
    "    fma.rn.f16x2 %b1, %b1, %hmul, %hneg;\n"

#define W4T_PTX_DECODE_BF16(word) \
    "    lop3.b32 %b0, " word ", 0x000f000f, 0x43004300, 0xea;\n" \
    "    shr.u32 %b1, " word ", 4;\n" \
    "    lop3.b32 %b1, %b1, 0x000f000f, 0x43004300, 0xea;\n" \
    "    fma.rn.bf16x2 %b0, %b0, %hmul, %hneg;\n" \
    "    fma.rn.bf16x2 %b1, %b1, %hmul, %hneg;\n"

/* One warp contracts one 128-K group on the tensor cores. Each group
 * receives its FP32 scale after contraction, preserving the scale's mantissa.
 * Eight warps split K. Scale, split reduction and the epilogue use FP64.
 */
#define W4T_PTX_FAST_SETUP \
    "    .reg .u64 %x, %w, %s, %bias, %res, %y, %wp, %xp, %addr, %off, %sp<2>;\n" \
    "    .reg .u32 %m, %n, %k, %groups, %thread, %lane, %warp, %tile;\n" \
    "    .reg .u32 %row<2>, %kg, %idx, %j, %q<4>, %word, %sl, %xidx, %sample, %base;\n" \
    "    .reg .b32 %a<4>, %b<2>, %hcenter, %hmul, %hneg;\n" \
    "    .reg .pred %hasbias, %hasres, %p, %active;\n" \
    "    .reg .f32 %weight<2>, %dot<4>, %f<2>;\n" \
    "    .reg .b16 %half;\n" \
    "    .reg .f64 %sum<2>, %f64a, %f64b, %val;\n" \
    "    .reg .u32 %ki, %tk, %ri, %ri0, %rb, %xb, %kt, %rt, %rj, %rw;\n" \
    "    .reg .b32 %round_bits;\n" \
    "    .reg .pred %inexact;\n" \
    "    .shared .align 16 .b8 buf[4096];\n" \
    "\n" \
    "    ld.param.u64 %x, [x];\n" \
    "    ld.param.u64 %w, [packed];\n" \
    "    ld.param.u64 %s, [scales];\n" \
    "    ld.param.u64 %bias, [bias];\n" \
    "    ld.param.u64 %res, [residual];\n" \
    "    ld.param.u64 %y, [out];\n" \
    "    ld.param.u32 %m, [m];\n" \
    "    ld.param.u32 %n, [n];\n" \
    "    ld.param.u32 %k, [k];\n" \
    "    mov.u32 %thread, %tid.x;\n" \
    "    and.b32 %lane, %thread, 31;\n" \
    "    shr.u32 %warp, %thread, 5;\n" \
    "    mov.u32 %tile, %ctaid.x;\n" \
    "    shr.u32 %groups, %k, 7;\n" \
    "    and.b32 %sl, %lane, 3;\n" \
    "    shl.b32 %sl, %sl, 1;\n" \
    "    shr.u32 %sample, %lane, 2;\n" \
    "    mad.lo.u32 %row0, %tile, 8, %sl;\n" \
    "    add.u32 %row1, %row0, 1;\n" \
    "    mul.lo.u32 %idx, %row0, %groups;\n" \
    "    mul.wide.u32 %off, %idx, 4;\n" \
    "    add.u64 %sp0, %s, %off;\n" \
    "    mul.wide.u32 %off, %groups, 4;\n" \
    "    add.u64 %sp1, %sp0, %off;\n" \
    "    mad.lo.u32 %idx, %tile, %groups, %warp;\n" \
    "    mad.lo.u32 %idx, %idx, 32, %lane;\n" \
    "    mul.wide.u32 %off, %idx, 16;\n" \
    "    add.u64 %wp, %w, %off;\n" \
    "    shl.b32 %kg, %warp, 7;\n" \
    "    setp.lt.u32 %active, %sample, %m;\n" \
    "    mad.lo.u32 %base, %sample, %k, %sl;\n"

#define W4T_PTX_FAST_BEGIN \
    "    mov.b32 %a1, 0;\n" \
    "    mov.b32 %a3, 0;\n" \
    "    mov.f64 %sum0, 0d0000000000000000;\n" \
    "    mov.f64 %sum1, 0d0000000000000000;\n" \
    "    setp.ne.u64 %hasbias, %bias, 0;\n" \
    "    setp.ne.u64 %hasres, %res, 0;\n" \
    "loop:\n" \
    "    setp.ge.u32 %p, %kg, %k;\n" \
    "    @%p bra reduce;\n" \
    "    ld.global.cs.v4.u32 {%q0, %q1, %q2, %q3}, [%wp];\n" \
    "    add.u32 %xidx, %base, %kg;\n" \
    "    mul.wide.u32 %off, %xidx, 2;\n" \
    "    add.u64 %xp, %x, %off;\n" \
    "    shr.u32 %idx, %kg, 7;\n" \
    "    mul.wide.u32 %off, %idx, 4;\n" \
    "    add.u64 %addr, %sp0, %off;\n" \
    "    ld.global.ca.f32 %weight0, [%addr];\n" \
    "    add.u64 %addr, %sp1, %off;\n" \
    "    ld.global.ca.f32 %weight1, [%addr];\n" \
    "    mov.f32 %dot0, 0f00000000;\n" \
    "    mov.f32 %dot1, 0f00000000;\n" \
    "    mov.f32 %dot2, 0f00000000;\n" \
    "    mov.f32 %dot3, 0f00000000;\n"

#define W4T_PTX_MMA(ty, x0, x1) \
    "    mov.b32 %a0, 0;\n" \
    "    mov.b32 %a2, 0;\n" \
    "    @%active ld.global.ca.b32 %a0, [%xp+" x0 "];\n" \
    "    @%active ld.global.ca.b32 %a2, [%xp+" x1 "];\n" \
    "    mma.sync.aligned.m16n8k16.row.col.f32." ty "." ty ".f32 " \
    "{%dot0, %dot1, %dot2, %dot3}, {%a0, %a1, %a2, %a3}, " \
    "{%b0, %b1}, {%dot0, %dot1, %dot2, %dot3};\n"

#define W4T_PTX_FAST_BODY(ty, decode) \
    decode("%q0") W4T_PTX_MMA(ty, "0", "16") \
    "    shr.u32 %word, %q0, 8;\n" \
    decode("%word") W4T_PTX_MMA(ty, "32", "48") \
    decode("%q1") W4T_PTX_MMA(ty, "64", "80") \
    "    shr.u32 %word, %q1, 8;\n" \
    decode("%word") W4T_PTX_MMA(ty, "96", "112") \
    decode("%q2") W4T_PTX_MMA(ty, "128", "144") \
    "    shr.u32 %word, %q2, 8;\n" \
    decode("%word") W4T_PTX_MMA(ty, "160", "176") \
    decode("%q3") W4T_PTX_MMA(ty, "192", "208") \
    "    shr.u32 %word, %q3, 8;\n" \
    decode("%word") W4T_PTX_MMA(ty, "224", "240")

#define W4T_PTX_FAST_FINISH \
    "    @%active cvt.f64.f32 %f64a, %dot0;\n" \
    "    @%active cvt.f64.f32 %f64b, %weight0;\n" \
    "    @%active fma.rn.f64 %sum0, %f64a, %f64b, %sum0;\n" \
    "    @%active cvt.f64.f32 %f64a, %dot1;\n" \
    "    @%active cvt.f64.f32 %f64b, %weight1;\n" \
    "    @%active fma.rn.f64 %sum1, %f64a, %f64b, %sum1;\n" \
    "    add.u32 %kg, %kg, 1024;\n" \
    "    add.u64 %wp, %wp, 4096;\n" \
    "    bra loop;\n" \
    "\n" \
    "reduce:\n" \
    "    mov.u32 %idx, buf;\n" \
    "    mad.lo.u32 %idx, %thread, 16, %idx;\n" \
    "    @%active st.shared.v2.f64 [%idx], {%sum0, %sum1};\n" \
    "    bar.sync 0;\n" \
    "    setp.ne.u32 %p, %warp, 0;\n" \
    "    @%p bra done;\n" \
    "    @!%active bra done;\n"

#define W4T_PTX_FAST_ADD_SPLIT(offset) \
    "    ld.shared.v2.f64 {%f64a, %f64b}, [%idx+" offset "];\n" \
    "    add.f64 %sum0, %sum0, %f64a;\n" \
    "    add.f64 %sum1, %sum1, %f64b;\n"

#define W4T_PTX_FAST_STORE(ty, i) \
    "    mad.lo.u32 %j, %sample, %n, %row" i ";\n" \
    "    mul.wide.u32 %off, %row" i ", 2;\n" \
    "    add.u64 %addr, %bias, %off;\n" \
    "    @%hasbias ld.global.b16 %half, [%addr];\n" \
    "    @%hasbias cvt.f32." ty " %f0, %half;\n" \
    "    @%hasbias cvt.f64.f32 %f64a, %f0;\n" \
    "    @%hasbias add.f64 %sum" i ", %sum" i ", %f64a;\n" \
    "    mul.wide.u32 %off, %j, 2;\n" \
    "    add.u64 %addr, %res, %off;\n" \
    "    @%hasres ld.global.b16 %half, [%addr];\n" \
    "    @%hasres cvt.f32." ty " %f0, %half;\n" \
    "    @%hasres cvt.f64.f32 %f64a, %f0;\n" \
    "    @%hasres add.f64 %sum" i ", %sum" i ", %f64a;\n" \
    "    add.u64 %addr, %y, %off;\n"

#define W4T_PTX_FAST_BF16_RETRY(i) \
    "    testp.finite.f64 %p, %sum" i ";\n" \
    "    @%p bra w4t_retry_done_" i ";\n" \
    "    shr.u32 %tk, %k, 7;\n" \
    "    shr.u32 %ri, %row" i ", 3;\n" \
    "    mul.lo.u32 %ri, %ri, %tk;\n" \
    "    mul.lo.u32 %rb, %row" i ", %tk;\n" \
    "    and.b32 %ri0, %row" i ", 7;\n" \
    "    shl.b32 %ri0, %ri0, 4;\n" \
    "    mul.lo.u32 %xb, %sample, %k;\n" \
    "    mov.u32 %ki, 0;\n" \
    "    mov.f64 %sum" i ", 0d0000000000000000;\n" \
    "w4t_retry_loop_" i ":\n" \
    "    shr.u32 %kt, %ki, 7;\n" \
    "    add.u32 %rt, %ri, %kt;\n" \
    "    shl.b32 %rt, %rt, 7;\n" \
    "    add.u32 %rt, %rt, %ri0;\n" \
    "    bfe.u32 %rj, %ki, 1, 2;\n" \
    "    mad.lo.u32 %rt, %rj, 4, %rt;\n" \
    "    bfe.u32 %rj, %ki, 5, 2;\n" \
    "    add.u32 %rt, %rt, %rj;\n" \
    "    mul.wide.u32 %off, %rt, 4;\n" \
    "    add.u64 %addr, %w, %off;\n" \
    "    ld.global.cg.b32 %rw, [%addr];\n" \
    "    bfe.u32 %rj, %ki, 3, 2;\n" \
    "    and.b32 %rt, %ki, 1;\n" \
    "    shl.b32 %rj, %rj, 2;\n" \
    "    mad.lo.u32 %rj, %rt, 16, %rj;\n" \
    "    bfe.u32 %rw, %rw, %rj, 4;\n" \
    "    cvt.rn.f64.u32 %val, %rw;\n" \
    "    sub.f64 %val, %val, 0d4020000000000000;\n" \
    "    add.u32 %rt, %rb, %kt;\n" \
    "    mul.wide.u32 %off, %rt, 4;\n" \
    "    add.u64 %addr, %s, %off;\n" \
    "    ld.global.ca.f32 %f0, [%addr];\n" \
    "    cvt.f64.f32 %f64a, %f0;\n" \
    "    mul.f64 %val, %val, %f64a;\n" \
    "    add.u32 %rt, %xb, %ki;\n" \
    "    mul.wide.u32 %off, %rt, 2;\n" \
    "    add.u64 %addr, %x, %off;\n" \
    "    ld.global.ca.b16 %half, [%addr];\n" \
    "    cvt.f32.bf16 %f0, %half;\n" \
    "    cvt.f64.f32 %f64a, %f0;\n" \
    "    fma.rn.f64 %sum" i ", %val, %f64a, %sum" i ";\n" \
    "    add.u32 %ki, %ki, 1;\n" \
    "    setp.lt.u32 %p, %ki, %k;\n" \
    "    @%p bra w4t_retry_loop_" i ";\n" \
    "w4t_retry_done_" i ":\n"

#define W4T_PTX_FAST_F16_RETRY(i) \
    ""

#define W4T_PTX_FAST_F16_STORE(i) \
    "    cvt.rn.f16.f64 %half, %sum" i ";\n" \
    "    st.global.b16 [%addr], %half;\n"

#define W4T_PTX_ROUND_BF16(wide, back, pred, f, bits, half) \
    "    cvt.rz.f32.f64 " f ", " wide ";\n" \
    "    cvt.f64.f32 " back ", " f ";\n" \
    "    setp.ne.f64 " pred ", " back ", " wide ";\n" \
    "    mov.b32 " bits ", " f ";\n" \
    "    @" pred " or.b32 " bits ", " bits ", 1;\n" \
    "    mov.b32 " f ", " bits ";\n" \
    "    cvt.rn.bf16.f32 " half ", " f ";\n"

#define W4T_PTX_FAST_BF16_STORE(i) \
    W4T_PTX_ROUND_BF16("%sum" i, "%f64a", "%inexact", "%f0", "%round_bits", "%half") \
    "    st.global.b16 [%addr], %half;\n"

#define W4T_PTX_FAST(name, ty, decode, mul_half, neg_half, retry, store) \
    ".visible .entry " name "\n" \
    W4T_PTX_PARAMS W4T_PTX_FAST_SETUP \
    "    mov.b32 %hcenter, 0x64086408;\n" \
    "    mov.b32 %hmul, " mul_half ";\n" \
    "    mov.b32 %hneg, " neg_half ";\n" \
    W4T_PTX_FAST_BEGIN W4T_PTX_FAST_BODY(ty, decode) W4T_PTX_FAST_FINISH \
    W4T_PTX_FAST_ADD_SPLIT("512") \
    W4T_PTX_FAST_ADD_SPLIT("1024") \
    W4T_PTX_FAST_ADD_SPLIT("1536") \
    W4T_PTX_FAST_ADD_SPLIT("2048") \
    W4T_PTX_FAST_ADD_SPLIT("2560") \
    W4T_PTX_FAST_ADD_SPLIT("3072") \
    W4T_PTX_FAST_ADD_SPLIT("3584") \
    retry("0") W4T_PTX_FAST_STORE(ty, "0") store("0") \
    retry("1") W4T_PTX_FAST_STORE(ty, "1") store("1") \
    "done:\n    ret;\n}\n"

/* General kernel for asymmetric quantization, FP32 activations, other
 * groups and shape tails. Apply the real zero point to each unsigned nibble
 * in FP64 before multiplying, avoiding cancellation against a separate
 * activation sum. One CTA handles one batch item and eight output rows.
 */
#define W4T_PTX_GENERAL_SETUP \
    "    .reg .u64 %x, %w, %s, %z, %bias, %res, %out, %sp, %zp, %wp, %xp, %addr, %off;\n" \
    "    .reg .u32 %n, %k, %pk, %g, %lg, %groups, %thread, %lane, %warp, %tile, %sample;\n" \
    "    .reg .u32 %row, %kg, %idx, %base, %sl, %phase, %xpos, %xidx, %ki, %q<4>, %word, %bits<2>;\n" \
    "    .reg .u32 %etype, %bytes;\n" \
    "    .reg .b16 %h<2>;\n" \
    "    .reg .b32 %qpair, %hmagic, %hmul, %hneg;\n" \
    "    .reg .f32 %f;\n" \
    "    .reg .f64 %zero, %weight, %sum, %vx<2>, %val, %aux;\n" \
    "    .reg .pred %p, %p0, %p1, %rowok, %haszero, %hasbias, %hasres, %isf32, %isbf16;\n" \
    "    .shared .align 8 .b8 buf[2048];\n" \
    "    ld.param.u64 %x, [x];\n" \
    "    ld.param.u64 %w, [packed];\n" \
    "    ld.param.u64 %s, [scales];\n" \
    "    ld.param.u64 %z, [zeros];\n" \
    "    ld.param.u64 %bias, [bias];\n" \
    "    ld.param.u64 %res, [residual];\n" \
    "    ld.param.u64 %out, [out];\n" \
    "    ld.param.u32 %n, [n];\n" \
    "    ld.param.u32 %k, [k];\n" \
    "    ld.param.u32 %pk, [padded_k];\n" \
    "    ld.param.u32 %g, [group_size];\n" \
    "    ld.param.u32 %etype, [dtype];\n" \
    "    setp.eq.u32 %isf32, %etype, 0;\n" \
    "    setp.eq.u32 %isbf16, %etype, 8;\n" \
    "    selp.u32 %bytes, 4, 2, %isf32;\n" \
    "    mov.u32 %tile, %ctaid.x;\n" \
    "    mov.u32 %sample, %ctaid.y;\n" \
    "    mov.u32 %thread, %tid.x;\n" \
    "    and.b32 %lane, %thread, 31;\n" \
    "    shr.u32 %warp, %thread, 5;\n" \
    "    shr.u32 %row, %lane, 2;\n" \
    "    mad.lo.u32 %row, %tile, 8, %row;\n" \
    "    setp.lt.u32 %rowok, %row, %n;\n" \
    "    and.b32 %sl, %lane, 3;\n" \
    "    shl.b32 %sl, %sl, 1;\n" \
    "    mul.lo.u32 %base, %sample, %k;\n" \
    "    clz.b32 %lg, %g;\n" \
    "    sub.u32 %lg, 31, %lg;\n" \
    "    add.u32 %groups, %k, %g;\n" \
    "    sub.u32 %groups, %groups, 1;\n" \
    "    shr.u32 %groups, %groups, %lg;\n" \
    "    mul.lo.u32 %idx, %row, %groups;\n" \
    "    mul.wide.u32 %off, %idx, 4;\n" \
    "    add.u64 %sp, %s, %off;\n" \
    "    add.u64 %zp, %z, %off;\n" \
    "    setp.ne.u64 %p, %z, 0;\n" \
    "    and.pred %haszero, %p, %rowok;\n" \
    "    setp.ne.u64 %hasbias, %bias, 0;\n" \
    "    setp.ne.u64 %hasres, %res, 0;\n" \
    "    shr.u32 %idx, %pk, 7;\n" \
    "    mad.lo.u32 %idx, %tile, %idx, %warp;\n" \
    "    mad.lo.u32 %idx, %idx, 32, %lane;\n" \
    "    mul.wide.u32 %off, %idx, 16;\n" \
    "    add.u64 %wp, %w, %off;\n" \
    "    shl.b32 %kg, %warp, 7;\n" \
    "    mov.b32 %hmagic, 0x64006400;\n" \
    "    mov.b32 %hmul, 0x2c002c00;\n" \
    "    mov.b32 %hneg, 0xd400d400;\n" \
    "    mov.f64 %sum, 0d0000000000000000;\n" \
    "general_loop:\n" \
    "    setp.ge.u32 %p, %kg, %k;\n" \
    "    @%p bra general_reduce;\n" \
    "    ld.global.cg.v4.u32 {%q0, %q1, %q2, %q3}, [%wp];\n" \
    "    add.u32 %xpos, %kg, %sl;\n" \
    "    add.u32 %xidx, %base, %xpos;\n" \
    "    mul.wide.u32 %off, %xidx, %bytes;\n" \
    "    add.u64 %xp, %x, %off;\n" \
    "    mov.u32 %phase, %kg;\n"

#define W4T_PTX_GENERAL_SCALE \
    "    shr.u32 %idx, %phase, %lg;\n" \
    "    mul.wide.u32 %off, %idx, 4;\n" \
    "    mov.f32 %f, 0f00000000;\n" \
    "    add.u64 %addr, %sp, %off;\n" \
    "    @%rowok ld.global.ca.f32 %f, [%addr];\n" \
    "    cvt.f64.f32 %weight, %f;\n" \
    "    mov.f32 %f, 0f41000000;\n" \
    "    add.u64 %addr, %zp, %off;\n" \
    "    @%haszero ld.global.ca.f32 %f, [%addr];\n" \
    "    cvt.f64.f32 %zero, %f;\n"

#define W4T_PTX_GENERAL_LOAD(label, pred, dst) \
    "    mov.f32 %f, 0f00000000;\n" \
    "    @!" pred " bra load_end_" label ";\n" \
    "    @%isf32 bra load_f32_" label ";\n" \
    "    ld.global.ca.b16 %h0, [%addr];\n" \
    "    @%isbf16 bra load_bf16_" label ";\n" \
    "    cvt.f32.f16 %f, %h0;\n" \
    "    bra load_end_" label ";\n" \
    "load_bf16_" label ":\n" \
    "    mov.b32 %bits0, {0, %h0};\n" \
    "    mov.b32 %f, %bits0;\n" \
    "    bra load_end_" label ";\n" \
    "load_f32_" label ":\n" \
    "    ld.global.ca.f32 %f, [%addr];\n" \
    "load_end_" label ":\n" \
    "    cvt.f64.f32 " dst ", %f;\n"

#define W4T_PTX_GENERAL_PAIR(koffset) \
    "    add.u32 %ki, %xpos, " koffset ";\n" \
    "    setp.lt.u32 %p0, %ki, %k;\n" \
    "    add.u32 %ki, %ki, 1;\n" \
    "    setp.lt.u32 %p1, %ki, %k;\n" \
    "    mul.wide.u32 %off, " koffset ", %bytes;\n" \
    "    add.u64 %addr, %xp, %off;\n" \
    W4T_PTX_GENERAL_LOAD("a" koffset, "%p0", "%vx0") \
    "    cvt.u64.u32 %off, %bytes;\n" \
    "    add.u64 %addr, %addr, %off;\n" \
    W4T_PTX_GENERAL_LOAD("b" koffset, "%p1", "%vx1") \
    "    mov.b32 {%h0, %h1}, %qpair;\n" \
    "    cvt.f32.f16 %f, %h0;\n" \
    "    cvt.f64.f32 %val, %f;\n" \
    "    sub.f64 %val, %val, %zero;\n" \
    "    mul.f64 %val, %val, %weight;\n" \
    "    @%p0 fma.rn.f64 %sum, %val, %vx0, %sum;\n" \
    "    cvt.f32.f16 %f, %h1;\n" \
    "    cvt.f64.f32 %val, %f;\n" \
    "    sub.f64 %val, %val, %zero;\n" \
    "    mul.f64 %val, %val, %weight;\n" \
    "    @%p1 fma.rn.f64 %sum, %val, %vx1, %sum;\n"

#define W4T_PTX_GENERAL_WORD(q, k0, k1, k2, k3) \
    "    lop3.b32 %qpair, " q ", 0x000f000f, %hmagic, 0xea;\n" \
    "    sub.f16x2 %qpair, %qpair, %hmagic;\n" \
    W4T_PTX_GENERAL_PAIR(k0) \
    "    lop3.b32 %qpair, " q ", 0x00f000f0, %hmagic, 0xea;\n" \
    "    fma.rn.f16x2 %qpair, %qpair, %hmul, %hneg;\n" \
    W4T_PTX_GENERAL_PAIR(k1) \
    "    shr.u32 %word, " q ", 8;\n" \
    "    lop3.b32 %qpair, %word, 0x000f000f, %hmagic, 0xea;\n" \
    "    sub.f16x2 %qpair, %qpair, %hmagic;\n" \
    W4T_PTX_GENERAL_PAIR(k2) \
    "    lop3.b32 %qpair, %word, 0x00f000f0, %hmagic, 0xea;\n" \
    "    fma.rn.f16x2 %qpair, %qpair, %hmul, %hneg;\n" \
    W4T_PTX_GENERAL_PAIR(k3)

#define W4T_PTX_GENERAL_NEXT \
    "    add.u32 %phase, %phase, 32;\n" \
    "    setp.ge.u32 %p, %phase, %k;\n" \
    "    @%p bra general_next;\n" \
    W4T_PTX_GENERAL_SCALE

#define W4T_PTX_GENERAL_SHFL(xor) \
    "    mov.b64 {%bits0, %bits1}, %sum;\n" \
    "    shfl.sync.bfly.b32 %bits0, %bits0, " xor " , 31, 0xffffffff;\n" \
    "    shfl.sync.bfly.b32 %bits1, %bits1, " xor " , 31, 0xffffffff;\n" \
    "    mov.b64 %aux, {%bits0, %bits1};\n" \
    "    add.f64 %sum, %sum, %aux;\n"

#define W4T_PTX_GENERAL_END \
    "    mov.u32 %idx, buf;\n" \
    "    mad.lo.u32 %idx, %thread, 8, %idx;\n" \
    "    setp.eq.u32 %p, %sl, 0;\n" \
    "    and.pred %p, %p, %rowok;\n" \
    "    @%p st.shared.f64 [%idx], %sum;\n" \
    "    bar.sync 0;\n" \
    "    setp.eq.u32 %p0, %warp, 0;\n" \
    "    and.pred %p, %p, %p0;\n" \
    "    @!%p bra general_done;\n" \
    "    add.u32 %ki, %idx, 256;\n" \
    "    add.u32 %idx, %idx, 2048;\n" \
    "general_sum:\n" \
    "    ld.shared.f64 %aux, [%ki];\n" \
    "    add.f64 %sum, %sum, %aux;\n" \
    "    add.u32 %ki, %ki, 256;\n" \
    "    setp.lt.u32 %p, %ki, %idx;\n" \
    "    @%p bra general_sum;\n" \
    "    mul.wide.u32 %off, %row, %bytes;\n" \
    "    add.u64 %addr, %bias, %off;\n"

#define W4T_PTX_GENERAL_STORE_HEAD \
    "    add.f64 %sum, %sum, %aux;\n" \
    "    add.u64 %addr, %out, %off;\n" \
    "    @%isf32 bra general_f32;\n" \
    "    @%isbf16 bra general_bf16;\n" \
    "    cvt.rn.f16.f64 %h0, %sum;\n" \
    "    st.global.b16 [%addr], %h0;\n" \
    "    bra general_done;\n" \
    "general_bf16:\n"

#define W4T_PTX_GENERAL_STORE_TAIL \
    "    st.global.b16 [%addr], %h0;\n" \
    "    bra general_done;\n" \
    "general_f32:\n" \
    "    cvt.rn.f32.f64 %f, %sum;\n" \
    "    st.global.f32 [%addr], %f;\n" \
    "general_done:\n" \
    "    ret;\n" \
    "}\n"

#define W4T_PTX_GENERAL \
    ".visible .entry w4t_gemv_general\n" W4T_PTX_PARAMS \
    W4T_PTX_GENERAL_SETUP W4T_PTX_GENERAL_SCALE \
    W4T_PTX_GENERAL_WORD("%q0", "0", "8", "16", "24") W4T_PTX_GENERAL_NEXT \
    W4T_PTX_GENERAL_WORD("%q1", "32", "40", "48", "56") W4T_PTX_GENERAL_NEXT \
    W4T_PTX_GENERAL_WORD("%q2", "64", "72", "80", "88") W4T_PTX_GENERAL_NEXT \
    W4T_PTX_GENERAL_WORD("%q3", "96", "104", "112", "120") \
    "general_next:\n    add.u32 %kg, %kg, 1024;\n    add.u64 %wp, %wp, 4096;\n" \
    "    bra general_loop;\ngeneral_reduce:\n" \
    W4T_PTX_GENERAL_SHFL("1") W4T_PTX_GENERAL_SHFL("2") W4T_PTX_GENERAL_END \
    W4T_PTX_GENERAL_LOAD("bias", "%hasbias", "%aux") \
    "    add.f64 %sum, %sum, %aux;\n    mad.lo.u32 %idx, %sample, %n, %row;\n" \
    "    mul.wide.u32 %off, %idx, %bytes;\n    add.u64 %addr, %res, %off;\n" \
    W4T_PTX_GENERAL_LOAD("res", "%hasres", "%aux") W4T_PTX_GENERAL_STORE_HEAD \
    W4T_PTX_ROUND_BF16("%sum", "%aux", "%p", "%f", "%bits0", "%h0") W4T_PTX_GENERAL_STORE_TAIL

/* Batched fast path for 2 <= M <= 8 with the same contract as w4t_gemv_*:
 * weights are the m16n8k16 A operand, built from the matching lanes of two
 * adjacent eight-row tiles, and the M tokens are the B operand. Each warp
 * owns contiguous 128-K groups, prefetches the next group's packed words into
 * registers and stages that group's activations through padded shared rows
 * with cp.async (row stride 272 B keeps the 4-byte B-fragment reads on
 * distinct banks). Dynamic shared memory holds 2 * M rows per warp, so small
 * batches keep the occupancy of the GEMV kernels. Group dots are FP32 tensor-core sums of exact codes,
 * scaled and accumulated in FP64 as in the GEMV kernels. */
#define W4T_MMV_DECODE(ty, dst, word, sh, base) \
    "    shr.u32 %u, " word ", " sh ";\n" \
    "    lop3.b32 " dst ", %u, 0x000f000f, " base ", 0xea;\n" \
    "    fma.rn." ty "x2 " dst ", " dst ", %hmul, %hneg;\n"

#define W4T_MMV_STEP(ty, s, wa, wb, lo, hi, base) \
    W4T_MMV_DECODE(ty, "%a0", wa, lo, base) W4T_MMV_DECODE(ty, "%a2", wa, hi, base) \
    W4T_MMV_DECODE(ty, "%a1", wb, lo, base) W4T_MMV_DECODE(ty, "%a3", wb, hi, base) \
    "    ld.shared.b32 %b0, [%xs+" #s "*32];\n" \
    "    ld.shared.b32 %b1, [%xs+" #s "*32+16];\n" \
    "    mma.sync.aligned.m16n8k16.row.col.f32." ty "." ty ".f32 " \
    "{%d0, %d1, %d2, %d3}, {%a0, %a1, %a2, %a3}, {%b0, %b1}, {%d0, %d1, %d2, %d3};\n"

#define W4T_MMV_WORD(ty, s0, s1, i, buf, base) \
    W4T_MMV_STEP(ty, s0, "%w" buf "A" #i, "%w" buf "B" #i, "0", "4", base) \
    W4T_MMV_STEP(ty, s1, "%w" buf "A" #i, "%w" buf "B" #i, "8", "12", base)

/* Fold one group: FP64 dot * scale, as the GEMV kernels do per lane. */
#define W4T_MMV_FOLD(e, r) \
    "    cvt.f64.f32 %f64a, %d" #e "; cvt.f64.f32 %f64b, %sc" r ";\n" \
    "    fma.rn.f64 %sum" #e ", %f64a, %f64b, %sum" #e "; mov.f32 %d" #e ", 0f00000000;\n"

#define W4T_MMV_BODY(ty, buf, base) \
    "    cp.async.wait_group 1;\n    bar.warp.sync -1;\n" \
    "    mad.lo.u32 %xs, %stage, %sst, %xs0;\n" \
    W4T_MMV_WORD(ty, 0, 1, 0, buf, base) W4T_MMV_WORD(ty, 2, 3, 1, buf, base) \
    W4T_MMV_WORD(ty, 4, 5, 2, buf, base) W4T_MMV_WORD(ty, 6, 7, 3, buf, base) \
    "    mov.f32 %sc0, %s" buf "0; mov.f32 %sc1, %s" buf "1;\n" \
    W4T_MMV_FOLD(0, "0") W4T_MMV_FOLD(1, "0") W4T_MMV_FOLD(2, "1") W4T_MMV_FOLD(3, "1") \
    "    bar.warp.sync -1;\n    xor.b32 %stage, %stage, 1;\n"

/* Issues group g's packed words (registers) and activation rows (cp.async
 * into stage stage ^ 1). Rows past M are not copied: their shared slots only
 * feed MMA columns whose outputs are never stored. */
#define W4T_MMV_LOAD(buf) \
    "    @%pn ld.global.cs.v4.u32 {%w" buf "A0, %w" buf "A1, %w" buf "A2, %w" buf "A3}, [%wpa];\n" \
    "    @%pn ld.global.cs.v4.u32 {%w" buf "B0, %w" buf "B1, %w" buf "B2, %w" buf "B3}, [%wpb];\n" \
    "    @%pn ld.global.ca.f32 %s" buf "0, [%spa]; @%pn ld.global.ca.f32 %s" buf "1, [%spb];\n" \
    "    xor.b32 %r0, %stage, 1; mad.lo.u32 %r0, %r0, %sst, %xd0;\n" \
    "    and.pred %p, %pn, %xv0; @%p cp.async.cg.shared.global [%r0], [%xg0], 16;\n" \
    "    and.pred %p, %pn, %xv1; @%p cp.async.cg.shared.global [%r0+544], [%xg1], 16;\n" \
    "    and.pred %p, %pn, %xv2; @%p cp.async.cg.shared.global [%r0+1088], [%xg2], 16;\n" \
    "    and.pred %p, %pn, %xv3; @%p cp.async.cg.shared.global [%r0+1632], [%xg3], 16;\n" \
    "    cp.async.commit_group;\n" \
    "    add.u64 %wpa, %wpa, 512; add.u64 %wpb, %wpb, 512; add.u64 %spa, %spa, 4; add.u64 %spb, %spb, 4;\n" \
    "    add.u64 %xg0, %xg0, 256; add.u64 %xg1, %xg1, 256; add.u64 %xg2, %xg2, 256; add.u64 %xg3, %xg3, 256;\n"

#define W4T_MMV_XPTR(i) \
    "    add.u32 %r0, %lane, " #i "*32; shr.u32 %r1, %r0, 4; setp.lt.u32 %xv" #i ", %r1, %m;\n" \
    "    min.u32 %r1, %r1, %mm1; and.b32 %r0, %r0, 15;\n" \
    "    mad.lo.u32 %r1, %r1, %k, %kg0; mul.wide.u32 %off, %r1, 2; add.u64 %xg" #i ", %x, %off;\n" \
    "    mul.wide.u32 %off, %r0, 16; add.u64 %xg" #i ", %xg" #i ", %off;\n"

/* Rounds, adds bias and residual and stores output e (row, sample). */
#define W4T_MMV_OUT(e, rowreg, coff, ty, store, retry) \
    "    add.u32 %sample, %t2, " coff "; mov.u32 %row, " rowreg ";\n" \
    "    setp.ge.u32 %p, %sample, %m; setp.ge.or.u32 %p, %row, %n, %p; @%p bra out_done" #e ";\n" \
    "    mov.f64 %sum, %sum" #e ";\n" \
    retry(#e) \
    "    mul.wide.u32 %off, %row, 2; add.u64 %addr, %bias, %off;\n" \
    "    @%hasbias ld.global.b16 %half, [%addr]; @%hasbias cvt.f32." ty " %f0, %half;\n" \
    "    @%hasbias cvt.f64.f32 %f64a, %f0; @%hasbias add.f64 %sum, %sum, %f64a;\n" \
    "    mad.lo.u32 %j, %sample, %n, %row; mul.wide.u32 %off, %j, 2; add.u64 %addr, %res, %off;\n" \
    "    @%hasres ld.global.b16 %half, [%addr]; @%hasres cvt.f32." ty " %f0, %half;\n" \
    "    @%hasres cvt.f64.f32 %f64a, %f0; @%hasres add.f64 %sum, %sum, %f64a;\n" \
    "    add.u64 %addr, %y, %off;\n" \
    store \
    "out_done" #e ":\n"

/* BF16 mirrors the GEMV retry: a non-finite FP64 sum is recomputed exactly. */
#define W4T_MMV_RETRY_BF16(e) \
    "    testp.finite.f64 %p, %sum; @%p bra retry_done" e ";\n" \
    "    shr.u32 %ri, %row, 3; mul.lo.u32 %ri, %ri, %groups; mul.lo.u32 %rb, %row, %groups;\n" \
    "    and.b32 %ri0, %row, 7; shl.b32 %ri0, %ri0, 4; mul.lo.u32 %xb, %sample, %k;\n" \
    "    mov.u32 %ki, 0; mov.f64 %sum, 0d0000000000000000;\n" \
    "retry_loop" e ":\n" \
    "    shr.u32 %kt, %ki, 7; add.u32 %rt, %ri, %kt; shl.b32 %rt, %rt, 7; add.u32 %rt, %rt, %ri0;\n" \
    "    bfe.u32 %rj, %ki, 1, 2; mad.lo.u32 %rt, %rj, 4, %rt; bfe.u32 %rj, %ki, 5, 2; add.u32 %rt, %rt, %rj;\n" \
    "    mul.wide.u32 %off, %rt, 4; add.u64 %addr, %w, %off; ld.global.cg.b32 %rw, [%addr];\n" \
    "    bfe.u32 %rj, %ki, 3, 2; and.b32 %rt, %ki, 1; shl.b32 %rj, %rj, 2; mad.lo.u32 %rj, %rt, 16, %rj;\n" \
    "    bfe.u32 %rw, %rw, %rj, 4; cvt.rn.f64.u32 %val, %rw; sub.f64 %val, %val, 0d4020000000000000;\n" \
    "    add.u32 %rt, %rb, %kt; mul.wide.u32 %off, %rt, 4; add.u64 %addr, %s, %off;\n" \
    "    ld.global.ca.f32 %f0, [%addr]; cvt.f64.f32 %f64a, %f0; mul.f64 %val, %val, %f64a;\n" \
    "    add.u32 %rt, %xb, %ki; mul.wide.u32 %off, %rt, 2; add.u64 %addr, %x, %off;\n" \
    "    ld.global.ca.b16 %half, [%addr]; cvt.f32.bf16 %f0, %half; cvt.f64.f32 %f64a, %f0;\n" \
    "    fma.rn.f64 %sum, %val, %f64a, %sum;\n" \
    "    add.u32 %ki, %ki, 1; setp.lt.u32 %p, %ki, %k; @%p bra retry_loop" e ";\n" \
    "retry_done" e ":\n"
#define W4T_MMV_RETRY_F16(e) ""

#define W4T_MMV_OUTS(ty, store, retry) \
    W4T_MMV_OUT(0, "%rowa", "0", ty, store, retry) W4T_MMV_OUT(1, "%rowa", "1", ty, store, retry) \
    W4T_MMV_OUT(2, "%rowb", "0", ty, store, retry) W4T_MMV_OUT(3, "%rowb", "1", ty, store, retry)

#define W4T_PTX_MMV(name, ty, base, mul_half, neg_half, store, retry) \
    ".visible .entry " name "\n" W4T_PTX_PARAMS \
    "    .reg .u64 %x, %w, %s, %bias, %res, %y, %wpa, %wpb, %spa, %spb, %xg0, %xg1, %xg2, %xg3, %addr, %off;\n" \
    "    .reg .u32 %m, %n, %k, %groups, %thread, %lane, %warp, %gid, %t2, %tile, %rowa, %rowb, %mm1, %nm1;\n" \
    "    .reg .u32 %g0, %g1, %g, %kg0, %stage, %sst, %xs, %xs0, %xd0, %r0, %r1, %row, %sample, %j;\n" \
    "    .reg .u32 %ki, %kt, %ri, %ri0, %rb, %xb, %rt, %rj, %rw, %round_bits, %u;\n" \
    "    .reg .b32 %waA<4>, %waB<4>, %wbA<4>, %wbB<4>, %a<4>, %b<2>, %hmul, %hneg;\n" \
    "    .reg .f32 %d<4>, %sa0, %sa1, %sb0, %sb1, %sc0, %sc1, %f<2>;\n" \
    "    .reg .f64 %sum<4>, %sum, %f64a, %f64b, %val;\n" \
    "    .reg .pred %hasbias, %hasres, %p, %pn, %inexact, %xv<4>;\n" \
    "    .reg .b16 %half, %h0;\n" \
    "    ld.param.u64 %x, [x]; ld.param.u64 %w, [packed]; ld.param.u64 %s, [scales];\n" \
    "    ld.param.u64 %bias, [bias]; ld.param.u64 %res, [residual]; ld.param.u64 %y, [out];\n" \
    "    ld.param.u32 %m, [m]; ld.param.u32 %n, [n]; ld.param.u32 %k, [k];\n" \
    "    setp.ne.u64 %hasbias, %bias, 0; setp.ne.u64 %hasres, %res, 0;\n" \
    "    mov.b32 %hmul, " mul_half "; mov.b32 %hneg, " neg_half ";\n" \
    "    mov.u32 %thread, %tid.x; and.b32 %lane, %thread, 31; shr.u32 %warp, %thread, 5;\n" \
    "    shr.u32 %gid, %lane, 2; and.b32 %t2, %lane, 3; shl.b32 %t2, %t2, 1;\n" \
    "    shr.u32 %groups, %k, 7; sub.u32 %mm1, %m, 1; sub.u32 %nm1, %n, 1;\n" \
    "    mul.lo.u32 %g0, %warp, %groups; shr.u32 %g0, %g0, 3;\n" \
    "    add.u32 %g1, %warp, 1; mul.lo.u32 %g1, %g1, %groups; shr.u32 %g1, %g1, 3;\n" \
    "    mov.u32 %tile, %ctaid.x; shl.b32 %rowa, %tile, 4; add.u32 %rowa, %rowa, %gid; add.u32 %rowb, %rowa, 8;\n" \
    "    shl.b32 %r0, %tile, 1; mad.lo.u32 %r0, %r0, %groups, %g0; mad.lo.u32 %r0, %r0, 32, %lane;\n" \
    "    mul.wide.u32 %off, %r0, 16; add.u64 %wpa, %w, %off;\n" \
    "    mul.wide.u32 %off, %groups, 512; add.u64 %wpb, %wpa, %off;\n" \
    "    min.u32 %r0, %rowa, %nm1; mad.lo.u32 %r0, %r0, %groups, %g0; mul.wide.u32 %off, %r0, 4; add.u64 %spa, %s, %off;\n" \
    "    min.u32 %r0, %rowb, %nm1; mad.lo.u32 %r0, %r0, %groups, %g0; mul.wide.u32 %off, %r0, 4; add.u64 %spb, %s, %off;\n" \
    "    shl.b32 %kg0, %g0, 7;\n" \
    W4T_MMV_XPTR(0) W4T_MMV_XPTR(1) W4T_MMV_XPTR(2) W4T_MMV_XPTR(3) \
    "    mul.lo.u32 %sst, %m, 272; mov.u32 %r0, w4t_dyn; shl.b32 %r1, %sst, 1; mad.lo.u32 %r0, %warp, %r1, %r0;\n" \
    "    shr.u32 %r1, %lane, 4; and.b32 %xd0, %lane, 15; shl.b32 %xd0, %xd0, 4; mad.lo.u32 %xd0, %r1, 272, %xd0;\n" \
    "    add.u32 %xd0, %xd0, %r0;\n" \
    "    min.u32 %r1, %gid, %mm1; mad.lo.u32 %xs0, %r1, 272, %r0; shl.b32 %r1, %t2, 1; add.u32 %xs0, %xs0, %r1;\n" \
    "    mov.f32 %d0, 0f00000000; mov.f32 %d1, 0f00000000; mov.f32 %d2, 0f00000000; mov.f32 %d3, 0f00000000;\n" \
    "    mov.f64 %sum0, 0d0000000000000000; mov.f64 %sum1, 0d0000000000000000;\n" \
    "    mov.f64 %sum2, 0d0000000000000000; mov.f64 %sum3, 0d0000000000000000;\n" \
    "    mov.u32 %stage, 1; setp.lt.u32 %pn, %g0, %g1;\n" \
    W4T_MMV_LOAD("a") \
    "    xor.b32 %stage, %stage, 1; mov.u32 %g, %g0;\n" \
    "mmv_loop:\n" \
    "    setp.ge.u32 %p, %g, %g1; @%p bra mmv_done;\n" \
    "    add.u32 %g, %g, 1; setp.lt.u32 %pn, %g, %g1;\n" \
    W4T_MMV_LOAD("b") W4T_MMV_BODY(ty, "a", base) \
    "    setp.ge.u32 %p, %g, %g1; @%p bra mmv_done;\n" \
    "    add.u32 %g, %g, 1; setp.lt.u32 %pn, %g, %g1;\n" \
    W4T_MMV_LOAD("a") W4T_MMV_BODY(ty, "b", base) \
    "    bra mmv_loop;\n" \
    "mmv_done:\n" \
    "    cp.async.wait_group 0;\n    bar.sync 0;\n" \
    "    mov.u32 %r0, w4t_dyn; mad.lo.u32 %r0, %thread, 32, %r0;\n" \
    "    setp.eq.u32 %p, %warp, 0; @%p bra mmv_after_publish;\n" \
    "    st.shared.v2.f64 [%r0], {%sum0, %sum1}; st.shared.v2.f64 [%r0+16], {%sum2, %sum3};\n" \
    "mmv_after_publish:\n" \
    "    bar.sync 0;\n" \
    "    setp.ne.u32 %p, %warp, 0; @%p bra mmv_exit;\n" \
    "    mov.u32 %r1, 1;\n" \
    "mmv_reduce:\n" \
    "    add.u32 %r0, %r0, 1024;\n" \
    "    ld.shared.v2.f64 {%f64a, %f64b}, [%r0]; add.f64 %sum0, %sum0, %f64a; add.f64 %sum1, %sum1, %f64b;\n" \
    "    ld.shared.v2.f64 {%f64a, %f64b}, [%r0+16]; add.f64 %sum2, %sum2, %f64a; add.f64 %sum3, %sum3, %f64b;\n" \
    "    add.u32 %r1, %r1, 1; setp.lt.u32 %p, %r1, 8; @%p bra mmv_reduce;\n" \
    W4T_MMV_OUTS(ty, store, retry) \
    "mmv_exit:\n" \
    "    ret;\n}\n"

static const char RT_CUDA_W4_TURBO_PTX[] =
    W4T_PTX_PACK
    W4T_PTX_FAST("w4t_gemv_f16", "f16", W4T_PTX_DECODE_F16, "0x2c002c00", "0xd480d480",
        W4T_PTX_FAST_F16_RETRY, W4T_PTX_FAST_F16_STORE)
    W4T_PTX_FAST("w4t_gemv_bf16", "bf16", W4T_PTX_DECODE_BF16, "0x3f803f80", "0xc308c308",
        W4T_PTX_FAST_BF16_RETRY, W4T_PTX_FAST_BF16_STORE)
    W4T_PTX_GENERAL
    ".extern .shared .align 16 .b8 w4t_dyn[];\n"
    W4T_PTX_MMV("w4t_mmv_f16", "f16", "0x64006400", "0x3c003c00", "0xe408e408", W4T_PTX_FAST_F16_STORE(""),
        W4T_MMV_RETRY_F16)
    W4T_PTX_MMV("w4t_mmv_bf16", "bf16", "0x43004300", "0x3f803f80", "0xc308c308", W4T_PTX_FAST_BF16_STORE(""),
        W4T_MMV_RETRY_BF16);

#undef W4T_PTX_PACK
#undef W4T_PTX_PARAMS
#undef W4T_PTX_DECODE_F16
#undef W4T_PTX_DECODE_BF16
#undef W4T_PTX_FAST_SETUP
#undef W4T_PTX_FAST_BEGIN
#undef W4T_PTX_MMA
#undef W4T_PTX_FAST_BODY
#undef W4T_PTX_FAST_FINISH
#undef W4T_PTX_FAST_ADD_SPLIT
#undef W4T_PTX_FAST_STORE
#undef W4T_PTX_FAST_BF16_RETRY
#undef W4T_PTX_FAST_F16_RETRY
#undef W4T_PTX_FAST_F16_STORE
#undef W4T_PTX_ROUND_BF16
#undef W4T_PTX_FAST_BF16_STORE
#undef W4T_PTX_FAST
#undef W4T_PTX_GENERAL_SETUP
#undef W4T_PTX_GENERAL_SCALE
#undef W4T_PTX_GENERAL_LOAD
#undef W4T_PTX_GENERAL_PAIR
#undef W4T_PTX_GENERAL_WORD
#undef W4T_PTX_GENERAL_NEXT
#undef W4T_PTX_GENERAL_SHFL
#undef W4T_PTX_GENERAL_END
#undef W4T_PTX_GENERAL_STORE_HEAD
#undef W4T_PTX_GENERAL_STORE_TAIL
#undef W4T_PTX_GENERAL
#undef W4T_MMV_DECODE
#undef W4T_MMV_STEP
#undef W4T_MMV_WORD
#undef W4T_MMV_FOLD
#undef W4T_MMV_BODY
#undef W4T_MMV_LOAD
#undef W4T_MMV_XPTR
#undef W4T_MMV_OUT
#undef W4T_MMV_RETRY_BF16
#undef W4T_MMV_RETRY_F16
#undef W4T_MMV_OUTS
#undef W4T_PTX_MMV

/* W4T consumes caller-owned device buffers. Keep all graph inputs and outputs
 * live through replay. Loading the module is kept outside stream capture. */
/* Smallest batch ever routed to the batched w4t_mmv_* kernels. */
#ifndef RT_W4T_MMV_MIN_M
#define RT_W4T_MMV_MIN_M 2u
#endif

/* A100 crossover of w4t_mmv_* against the per-lane GEMV: each warp must own
 * enough 128-K groups for its prefetch pipeline to pay off at small M. */
static bool rt_w4t_use_mmv(uint32_t m, uint32_t k) {
    if (m < RT_W4T_MMV_MIN_M) return false;
    return m >= 7u || (m >= 3u && k >= 4096u) || k >= 8192u;
}

static bool rt_w4t_supported(const RtState *st) {
    int arch = 0;
    return st->is_cuda && st->cu.loaded && !st->cu.is_mock &&
           strncmp(st->sm_arch, "sm_", 3) == 0 &&
           rt_parse_int(st->sm_arch + 3, &arch) && arch >= 80;
}

static bool rt_w4t_ensure_module(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.w4t_mod) return true;
    if (st->cu.is_capturing) {
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "W4T kernels could not be loaded before capture");
        return false;
    }
    CUmodule mod = NULL;
    CUresult result = st->cu.cuModuleLoadDataEx(&mod, RT_CUDA_W4_TURBO_PTX, 0, NULL, NULL);
    if (result != CUDA_SUCCESS) {
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "cuModuleLoadDataEx(W4T) failed: %d", result);
        return false;
    }

    /* The batched entries are resolved by name per launch; probing them here
     * keeps lazy module loading out of CUDA Graph capture. */
    const char *const names[] = {"w4t_pack", "w4t_gemv_f16", "w4t_gemv_bf16", "w4t_gemv_general",
                                 "w4t_mmv_f16", "w4t_mmv_bf16"};
    CUfunction fn[sizeof(names) / sizeof(names[0])];
    for (size_t i = 0; i < sizeof(names) / sizeof(names[0]); ++i) {
        result = st->cu.cuModuleGetFunction(&fn[i], mod, names[i]);
        if (result != CUDA_SUCCESS) {
            st->cu.cuModuleUnload(mod);
            strcpy(errcode, "ERR_CUDA");
            snprintf(errbuf, errsz, "cuModuleGetFunction(%s) failed: %d", names[i], result);
            return false;
        }
    }
    st->cu.fn_w4t_pack = fn[0];
    memcpy(st->cu.fn_w4t_gemv, fn + 1, sizeof(st->cu.fn_w4t_gemv));
    _Static_assert(sizeof(st->cu.fn_w4t_gemv) / sizeof(CUfunction) + 3 == sizeof(names) / sizeof(names[0]),
                   "W4T probe table covers the GEMV slots plus the two batched entries");
    st->cu.w4t_mod = mod;
    return true;
}

static void rt_cuda_w4_turbo_prepare_capture(RtState *st) {
    if (st->cu.w4t_mod || st->cu.is_capturing || !rt_cgraph_supported(st) || !rt_w4t_supported(st)) return;
    char errcode[64], errbuf[256];
    /* W4T is optional. A load failure must leave other graph operations usable. */
    (void)rt_w4t_ensure_module(st, errcode, errbuf, sizeof(errbuf));
}

static uint32_t rt_w4t_ceil_div(uint32_t value, uint32_t divisor) {
    return 1u + (value - 1u) / divisor;
}

static uint64_t rt_w4t_packed_words(uint32_t n, uint32_t padded_k) {
    return (uint64_t)rt_w4t_ceil_div(n, 16u) * 16u * (padded_k / 8u);
}

static bool rt_w4t_slot(RtState *st, const char *token, bool optional, const RtSlot **out) {
    uint64_t handle = 0;
    if (!rt_parse_u64(token, &handle)) return false;
    *out = rt_lookup_handle(st, handle);
    return (optional && handle == 0) || (*out && (*out)->is_cuda && (*out)->dev_ptr);
}

static bool rt_w4t_matches(const RtSlot *slot, RtDtype dtype, uint64_t numel) {
    return slot->dtype == dtype && (uint64_t)slot->numel == numel;
}

static int rt_w4t_launch(RtState *st, CUfunction fn, uint32_t gx, uint32_t gy, uint32_t smem, void **params,
                         char *errcode, char *errbuf, size_t errsz) {
    CUresult result = st->cu.cuLaunchKernel(fn, gx, gy, 1u, 256u, 1u, 1u, smem,
                                           st->cu.stream, params, NULL);
    if (result != CUDA_SUCCESS) {
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "W4T kernel launch failed: %d", result);
        return -1;
    }
    st->cuda_launches++;
    return 1;
}

static int rt_w4t_pack(RtState *st, char **args, char *errcode, char *errbuf, size_t errsz) {
    const RtSlot *src, *dst;
    int rows, cols;
    if (!rt_parse_int(args[2], &rows) || !rt_parse_int(args[3], &cols) || rows < 1 || cols < 1 ||
        !rt_w4t_slot(st, args[0], false, &src) || !rt_w4t_slot(st, args[1], false, &dst)) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "W4T_PACK requires live device buffers and positive N and K");
        return -1;
    }
    uint32_t n = (uint32_t)rows, k = (uint32_t)cols;
    uint32_t padded_k = rt_w4t_ceil_div(k, 128u) * 128u;
    uint64_t words = rt_w4t_packed_words(n, padded_k);
    if (words > UINT32_MAX || src == dst ||
        !rt_w4t_matches(src, DT_U32, (uint64_t)n * rt_w4t_ceil_div(k, 8u)) ||
        !rt_w4t_matches(dst, DT_U32, words)) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "W4T_PACK requires distinct u32 input and padded output of the exact sizes");
        return -1;
    }
    if (!rt_w4t_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr p_src = src->dev_ptr, p_dst = dst->dev_ptr;
    void *params[] = {&p_src, &p_dst, &n, &k, &padded_k};
    return rt_w4t_launch(st, st->cu.fn_w4t_pack, rt_w4t_ceil_div((uint32_t)words, 256u), 1u, 0u, params,
                         errcode, errbuf, errsz);
}

static int rt_w4t_gemv(RtState *st, char **args, char *errcode, char *errbuf, size_t errsz) {
    const RtSlot *x, *packed, *scales, *zeros, *bias, *residual, *out;
    int batch, rows, cols, group_size;
    if (!rt_parse_int(args[7], &batch) || !rt_parse_int(args[8], &rows) ||
        !rt_parse_int(args[9], &cols) || !rt_parse_int(args[10], &group_size) ||
        batch < 1 || batch > 8 || rows < 1 || cols < 1 ||
        (group_size != 32 && group_size != 64 && group_size != 128)) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "W4T_GEMV requires M in [1,8], positive N and K, and group size 32, 64 or 128");
        return -1;
    }
    if (!rt_w4t_slot(st, args[0], false, &x) || !rt_w4t_slot(st, args[1], false, &packed) ||
        !rt_w4t_slot(st, args[2], false, &scales) || !rt_w4t_slot(st, args[3], true, &zeros) ||
        !rt_w4t_slot(st, args[4], true, &bias) || !rt_w4t_slot(st, args[5], true, &residual) ||
        !rt_w4t_slot(st, args[6], false, &out)) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "W4T_GEMV requires live device buffers or 0 for zeros, bias and residual");
        return -1;
    }
    RtDtype dt = x->dtype;
    if (dt != DT_F16 && dt != DT_BF16 && dt != DT_F32) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "W4T_GEMV activation dtype must be f16, bf16 or f32");
        return -1;
    }
    uint32_t m = (uint32_t)batch, n = (uint32_t)rows, k = (uint32_t)cols;
    uint32_t group = (uint32_t)group_size;
    uint32_t padded_k = rt_w4t_ceil_div(k, 128u) * 128u;
    uint64_t weights = rt_w4t_packed_words(n, padded_k);
    uint64_t groups = (uint64_t)n * rt_w4t_ceil_div(k, group);
    uint64_t nx = (uint64_t)m * k, ny = (uint64_t)m * n;
    if (weights > UINT32_MAX || groups > UINT32_MAX || nx > UINT32_MAX || ny > UINT32_MAX ||
        !rt_w4t_matches(x, dt, nx) || !rt_w4t_matches(packed, DT_U32, weights) ||
        !rt_w4t_matches(scales, DT_F32, groups) || (zeros && !rt_w4t_matches(zeros, DT_F32, groups)) ||
        (bias && !rt_w4t_matches(bias, dt, n)) || (residual && !rt_w4t_matches(residual, dt, ny)) ||
        !rt_w4t_matches(out, dt, ny)) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "W4T_GEMV buffer dtype or element count does not match the declared shape");
        return -1;
    }
    if (out == x || out == packed || out == scales || out == zeros || out == bias || out == residual) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "W4T_GEMV output must be distinct from all inputs");
        return -1;
    }

    if (!rt_w4t_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr p_x = x->dev_ptr, p_w = packed->dev_ptr, p_s = scales->dev_ptr;
    CUdeviceptr p_z = zeros ? zeros->dev_ptr : 0, p_b = bias ? bias->dev_ptr : 0;
    CUdeviceptr p_r = residual ? residual->dev_ptr : 0, p_y = out->dev_ptr;
    uint32_t dtype = (uint32_t)dt;
    void *params[] = {&p_x, &p_w, &p_s, &p_z, &p_b, &p_r, &p_y, &m, &n, &k, &padded_k, &group, &dtype};
    bool fast = dt != DT_F32 && !zeros && group == 128u && n % 8u == 0 && k % 128u == 0;
    if (fast && rt_w4t_use_mmv(m, k) && (p_x & 15u) == 0) {
        /* Batched tokens share each weight load across the tensor-core B operand. */
        CUfunction mmv = NULL;
        CUresult r = st->cu.cuModuleGetFunction(&mmv, st->cu.w4t_mod, dt == DT_F16 ? "w4t_mmv_f16" : "w4t_mmv_bf16");
        if (r != CUDA_SUCCESS) {
            strcpy(errcode, "ERR_CUDA");
            snprintf(errbuf, errsz, "cuModuleGetFunction(w4t_mmv) failed: %d", r);
            return -1;
        }
        /* Eight warps x two stages x M rows of 272 B, and at least the 8 KB FP64 reduction. */
        uint32_t smem = 8u * 2u * m * 272u;
        return rt_w4t_launch(st, mmv, rt_w4t_ceil_div(n, 16u), 1u, smem < 8192u ? 8192u : smem, params,
                             errcode, errbuf, errsz);
    }
    unsigned int index = fast ? (dt == DT_F16 ? 0u : 1u) : 2u;
    return rt_w4t_launch(st, st->cu.fn_w4t_gemv[index], rt_w4t_ceil_div(n, 8u),
                         fast ? 1u : m, 0u, params, errcode, errbuf, errsz);
}

/* Returns 1 for success, -1 for a handled error, 0 for another dispatcher. */
static int rt_cuda_w4_turbo_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                         char *errcode, char *errbuf, size_t errsz) {
    bool is_pack = strcmp(verb, "W4T_PACK") == 0;
    if (!is_pack && strcmp(verb, "W4T_GEMV") != 0) return 0;
    if (ntoks != (is_pack ? 7 : 14)) {
        strcpy(errcode, "ERR_PARSE");
        snprintf(errbuf, errsz, "%s", is_pack ? "W4T_PACK expects src dst N K"
                                             : "W4T_GEMV expects x packed scales zeros bias residual out M N K group");
        return -1;
    }
    if (!rt_w4t_supported(st)) {
        strcpy(errcode, "ERR_UNSUPPORTED");
        snprintf(errbuf, errsz, "W4T requires a real NVIDIA CUDA device with sm_80 or newer");
        return -1;
    }
    return is_pack ? rt_w4t_pack(st, toks + 3, errcode, errbuf, errsz)
                   : rt_w4t_gemv(st, toks + 3, errcode, errbuf, errsz);
}

#endif /* ALIEN_ML_RT_CUDA_QUANT_W4_TURBO_H */
