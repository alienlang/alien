#ifndef ALIEN_ML_RT_CUDA_FP8_MMA_H
#define ALIEN_ML_RT_CUDA_FP8_MMA_H

/* A warp lane reads four contiguous activations. Round-trip each through
 * E4M3 before allowing the native path. BF16 is widened without rounding. */
#define RT_FP8_MMA_A4(addr, dst) \
    "    { .reg .b64 mem; .reg .b32 t0, t1; .reg .b16 h0, h1, h2, h3;\n" \
    "      .reg .f32 a0, a1, a2, a3, check; .reg .pred ok;\n" \
    "      @!pb mad.lo.u64 mem, " addr ", 4, A; @pb mad.lo.u64 mem, " addr ", 2, A;\n" \
    "      @!pb ld.global.v4.f32 {a0,a1,a2,a3}, [mem]; @pb ld.global.v2.b32 {t0,t1}, [mem];\n" \
    "      @pb shl.b32 a0, t0, 16; @pb and.b32 a1, t0, 0xffff0000;\n" \
    "      @pb shl.b32 a2, t1, 16; @pb and.b32 a3, t1, 0xffff0000;\n" \
    "      cvt.rn.satfinite.e4m3x2.f32 h0, a1, a0; cvt.rn.satfinite.e4m3x2.f32 h1, a3, a2;\n" \
    "      mov.b32 " dst ", {h0,h1};\n" \
    "      cvt.rn.f16x2.e4m3x2 t0, h0; cvt.rn.f16x2.e4m3x2 t1, h1;\n" \
    "      mov.b32 {h0,h1}, t0; mov.b32 {h2,h3}, t1;\n" \
    "      cvt.f32.f16 check, h0; setp.eq.f32 ok, a0, check; and.pred good, good, ok;\n" \
    "      cvt.f32.f16 check, h1; setp.eq.f32 ok, a1, check; and.pred good, good, ok;\n" \
    "      cvt.f32.f16 check, h2; setp.eq.f32 ok, a2, check; and.pred good, good, ok;\n" \
    "      cvt.f32.f16 check, h3; setp.eq.f32 ok, a3, check; and.pred good, good, ok; }\n" \
    RT_FP8_MMA_NORMAL(dst)

/* Admit only zero and normal finite inputs to MMA. Per-byte high-bit tests
 * don't carry into adjacent bytes: all addends are at most 127. */
#define RT_FP8_MMA_NORMAL(word) \
    "    { .reg .b32 mag, normal, zero, nan; .reg .pred ok;\n" \
    "      and.b32 mag, " word ", 0x7f7f7f7f; and.b32 normal, mag, 0x78787878;\n" \
    "      add.u32 normal, normal, 0x78787878; add.u32 zero, mag, 0x7f7f7f7f;\n" \
    "      not.b32 zero, zero; or.b32 normal, normal, zero; and.b32 normal, normal, 0x80808080;\n" \
    "      setp.eq.u32 ok, normal, 0x80808080; and.pred good, good, ok;\n" \
    "      xor.b32 nan, mag, 0x7f7f7f7f; add.u32 nan, nan, 0x7f7f7f7f;\n" \
    "      and.b32 nan, nan, 0x80808080; setp.eq.u32 ok, nan, 0x80808080; and.pred good, good, ok; }\n"

/* Each of the first two warps computes one m16n8k32 fragment. If any lane
 * cannot use MMA, the whole CTA falls through to mixed-precision FMA and
 * no tentative tensor-core result is stored. Scaling after MMA is safe
 * for bounded scales and normal FP8 inputs (no f32 intermediate underflow
 * or overflow). FP8 tensor-core accumulation can use less than FP32
 * precision internally, even though the accumulator registers are F32. */
#define RT_FP8_MMA_BODY \
    "  { .reg .pred aligned, workers, checkscale, good, all, loop;\n" \
    "    .reg .b32 g, lane, csub, wr, a0p, a1p, a2p, a3p, b0p, b1p;\n" \
    "    .reg .b64 tmp, base, wc, ar, ar2, ck, ek, ai0, ai1, wp, ocol, out0, out1;\n" \
    "    .reg .f32 d0, d1, d2, d3, s0, s1;\n" \
    "    or.b64 tmp, M, N; and.b64 tmp, tmp, 15; setp.eq.u64 aligned, tmp, 0;\n" \
    "    and.b64 tmp, K, 31; setp.eq.and.u64 aligned, tmp, 0, aligned; @!aligned bra FP8_MIXED;\n" \
    "    setp.lt.u32 workers, y, 4; setp.eq.u32 checkscale, y, 0;\n" \
    "    setp.eq.u32 good, 0, 0; @!checkscale bra FP8_SCALE_DONE;\n" \
    "    cvt.u64.u32 tmp, x; add.u64 tmp, tmp, ntile; mad.lo.u64 tmp, tmp, 4, S;\n" \
    "    ld.global.f32 s0, [tmp]; setp.ge.f32 good, s0, 0f2f800000;\n" \
    "    setp.le.and.f32 good, s0, 0f4f800000, good;\n" \
    "FP8_SCALE_DONE:\n" \
    "    bar.red.and.pred all, 0, good; @!all bra FP8_MIXED;\n" \
    "    mov.f32 d0, 0f00000000; mov.f32 d1, d0; mov.f32 d2, d0; mov.f32 d3, d0;\n" \
    "    mov.u64 ck, 0; @!workers bra FP8_MMA_STEP;\n" \
    "    mov.u32 lane, %laneid; shr.u32 g, lane, 2; and.b32 csub, lane, 3;\n" \
    "    shr.u32 wr, y, 1; cvt.u64.u32 ar, g; add.u64 ar, ar, mt;\n" \
    "    mad.lo.u32 wr, wr, 8, g; cvt.u64.u32 wc, wr; add.u64 wc, wc, ntile;\n" \
    "    mul.wide.u32 base, csub, 4; add.u64 ar2, ar, 8;\n" \
    "    mad.lo.u64 ai0, ar, K, base; mad.lo.u64 ai1, ar2, K, base;\n" \
    "    mad.lo.u64 wp, wc, K, base; add.u64 wp, W, wp;\n" \
    "FP8_MMA_STEP:\n" \
    "    setp.eq.u32 good, 0, 0; @!workers bra FP8_MMA_VOTE;\n" \
    "    add.u64 ek, ai0, ck;\n" \
    RT_FP8_MMA_A4("ek", "a0p") \
    "    add.u64 ek, ai1, ck;\n" \
    RT_FP8_MMA_A4("ek", "a1p") \
    "    add.u64 ek, ai0, ck; add.u64 ek, ek, 16;\n" \
    RT_FP8_MMA_A4("ek", "a2p") \
    "    add.u64 ek, ai1, ck; add.u64 ek, ek, 16;\n" \
    RT_FP8_MMA_A4("ek", "a3p") \
    "    add.u64 ek, wp, ck; ld.global.b32 b0p, [ek]; ld.global.b32 b1p, [ek+16];\n" \
    RT_FP8_MMA_NORMAL("b0p") RT_FP8_MMA_NORMAL("b1p") \
    "FP8_MMA_VOTE:\n" \
    "    bar.red.and.pred all, 0, good; @!all bra FP8_MIXED; @!workers bra FP8_MMA_NEXT;\n" \
    "    mma.sync.aligned.m16n8k32.row.col.f32.e4m3.e4m3.f32 {d0,d1,d2,d3}, {a0p,a1p,a2p,a3p}, {b0p,b1p}, {d0,d1,d2,d3};\n" \
    "FP8_MMA_NEXT:\n" \
    "    add.u64 ck, ck, 32; setp.lt.u64 loop, ck, K; @loop bra FP8_MMA_STEP;\n" \
    "    @!workers ret;\n" \
    "    shr.u32 wr, y, 1; mad.lo.u32 wr, wr, 8, csub; add.u32 wr, wr, csub;\n" \
    "    cvt.u64.u32 ocol, wr; add.u64 ocol, ocol, ntile;\n" \
    "    mad.lo.u64 tmp, ocol, 4, S; ld.global.f32 s0, [tmp]; ld.global.f32 s1, [tmp+4];\n" \
    "    mul.rn.f32 d0, d0, s0; mul.rn.f32 d1, d1, s1; mul.rn.f32 d2, d2, s0; mul.rn.f32 d3, d3, s1;\n" \
    "    mad.lo.u64 out0, ar, N, ocol; mad.lo.u64 out1, ar2, N, ocol;\n" \
    "    mad.lo.u64 out0, out0, 4, C; mad.lo.u64 out1, out1, 4, C;\n" \
    "    st.global.v2.f32 [out0], {d0,d1}; st.global.v2.f32 [out1], {d2,d3}; ret;\n" \
    "  }\n" \
    "FP8_MIXED:\n"

#endif
