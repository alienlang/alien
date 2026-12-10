#ifndef ALIEN_ML_RT_CUDA_FP8_PTX_H
#define ALIEN_ML_RT_CUDA_FP8_PTX_H

#include "rt_fp8.h"
#include "rt_cuda_fp8_mma.h"
#include "rt_cuda_fp8_lt_ptx.h"

/* Lt wrote unscaled F32 results into C. Keep them only for exact inputs;
 * otherwise the ordinary weight-only path overwrites every logical lane. */
#define RT_FP8_LT_EPILOGUE \
    "  { .reg .b64 gp, row, col, tile_out; .reg .b32 bad; .reg .pred skip, live; .reg .f32 sv, cv;\n" \
    "    ld.param.u64 gp, [guard]; setp.eq.u64 skip, gp, 0; @skip bra FP8_TRY_MMA;\n" \
    "    ld.global.u32 bad, [gp]; setp.ne.u32 skip, bad, 0; @skip bra FP8_MIXED;\n" \
    "    cvt.u64.u32 row, y; add.u64 row, row, mt; cvt.u64.u32 col, x; add.u64 col, col, ntile;\n" \
    "    setp.lt.u64 live, row, M; setp.lt.and.u64 live, col, N, live; @!live ret;\n" \
    "    mad.lo.u64 gp, col, 4, S; ld.global.f32 sv, [gp];\n" \
    "    mad.lo.u64 tile_out, row, N, col; mad.lo.u64 tile_out, tile_out, 4, C;\n" \
    "    ld.global.f32 cv, [tile_out]; mul.rn.f32 cv, cv, sv; st.global.f32 [tile_out], cv; ret; }\n" \
    "FP8_TRY_MMA:\n"

/* One 16x16 output tile per CTA. Cooperatively stage A and scaled W, reading
 * K contiguously for both inputs. Padding W's shared stride makes the
 * transpose on the read side bank-conflict-free within each half warp. */
#define RT_FP8_QGEMM_PTX(decode, native) \
    ".visible .entry alien_fp8_qgemm(\n" \
    "  .param .u64 a, .param .u64 w, .param .u64 sc, .param .u64 c,\n" \
    "  .param .u64 m, .param .u64 n, .param .u64 k, .param .u64 nt, .param .u32 bf, .param .u64 guard\n" \
    ") {\n" \
    "  .reg .pred pb, pd, pa, pw, pm, pn, pk;\n" \
    "  .reg .b32 x, y, i, j, v, t;\n" \
    "  .reg .b64 A, W, S, C, M, N, K, ai, wi, cx, mt, ntile, block, kk, ka, adr, sa, sw, aa, ww;\n" \
    "  .reg .f32 act, wt, scale, acc;\n" \
    "  .shared .align 4 .b8 asmem[1024], wsmem[1088];\n" \
    "  ld.param.u64 A, [a]; ld.param.u64 W, [w]; ld.param.u64 S, [sc]; ld.param.u64 C, [c];\n" \
    "  ld.param.u64 M, [m]; ld.param.u64 N, [n]; ld.param.u64 K, [k]; ld.param.u64 ntile, [nt];\n" \
    "  ld.param.u32 t, [bf]; setp.ne.u32 pb, t, 0;\n" \
    "  mov.u32 x, %ctaid.x; cvt.u64.u32 block, x;\n" \
    "  div.u64 mt, block, ntile; rem.u64 ntile, block, ntile;\n" \
    "  shl.b64 mt, mt, 4; shl.b64 ntile, ntile, 4;\n" \
    "  mov.u32 x, %tid.x; mov.u32 y, %tid.y;\n" \
    native \
    "  cvt.u64.u32 ai, y; add.u64 ai, ai, mt;\n" \
    "  cvt.u64.u32 wi, y; add.u64 wi, wi, ntile;\n" \
    "  cvt.u64.u32 cx, x; add.u64 cx, cx, ntile;\n" \
    "  setp.lt.u64 pm, ai, M; setp.lt.u64 pn, wi, N;\n" \
    "  mov.f32 scale, 0f00000000; @pn mad.lo.u64 adr, wi, 4, S; @pn ld.global.f32 scale, [adr];\n" \
    "  mov.u64 aa, asmem; mov.u64 ww, wsmem;\n" \
    "  mad.lo.u32 i, y, 16, x; mul.wide.u32 sa, i, 4; add.u64 sa, sa, aa;\n" \
    "  mad.lo.u32 i, y, 17, x; mul.wide.u32 sw, i, 4; add.u64 sw, sw, ww;\n" \
    "  mul.wide.u32 adr, y, 64; add.u64 aa, aa, adr;\n" \
    "  mul.wide.u32 adr, x, 68; add.u64 ww, ww, adr;\n" \
    "  mov.f32 acc, 0f00000000; mov.u64 kk, 0;\n" \
    "LOAD:\n" \
    "  cvt.u64.u32 ka, x; add.u64 ka, ka, kk; setp.lt.u64 pk, ka, K;\n" \
    "  and.pred pa, pm, pk; and.pred pw, pn, pk;\n" \
    "  mov.f32 act, 0f00000000; @!pa bra A_READY;\n" \
    "  mad.lo.u64 adr, ai, K, ka; @pb bra BF16;\n" \
    "  mad.lo.u64 adr, adr, 4, A; ld.global.f32 act, [adr]; bra A_READY;\n" \
    "BF16:\n" \
    "  mad.lo.u64 adr, adr, 2, A; ld.global.u16 v, [adr]; shl.b32 v, v, 16; mov.b32 act, v;\n" \
    "A_READY:\n" \
    "  st.shared.f32 [sa], act;\n" \
    "  mov.f32 wt, 0f00000000; @!pw bra W_READY;\n" \
    "  mad.lo.u64 adr, wi, K, ka; add.u64 adr, W, adr; ld.global.u8 v, [adr];\n" \
    decode("v", "wt") \
    "  mul.rn.f32 wt, wt, scale;\n" \
    "W_READY:\n" \
    "  st.shared.f32 [sw], wt; bar.sync 0;\n" \
    "  mov.u32 i, 0; sub.u64 adr, K, kk; min.u64 adr, adr, 16; cvt.u32.u64 j, adr;\n" \
    "DOT:\n" \
    "  mul.wide.u32 adr, i, 4; add.u64 ka, aa, adr; ld.shared.f32 act, [ka];\n" \
    "  add.u64 ka, ww, adr; ld.shared.f32 wt, [ka]; fma.rn.f32 acc, act, wt, acc;\n" \
    "  add.u32 i, i, 1; setp.lt.u32 pd, i, j; @pd bra DOT;\n" \
    "  bar.sync 0; add.u64 kk, kk, 16; setp.lt.u64 pd, kk, K; @pd bra LOAD;\n" \
    "  setp.lt.u64 pn, cx, N; and.pred pa, pm, pn; @!pa ret;\n" \
    "  mad.lo.u64 adr, ai, N, cx; mad.lo.u64 adr, adr, 4, C; st.global.f32 [adr], acc; ret;\n" \
    "}\n"

static const char RT_CUDA_FP8_PTX[] =
    ".version 7.0\n.target sm_80\n.address_size 64\n" RT_FP8_QGEMM_PTX(RT_FP8_PTX_DECODE, "");

static const char RT_CUDA_FP8_NATIVE_PTX[] =
    ".version 8.4\n.target sm_89\n.address_size 64\n"
    RT_FP8_QGEMM_PTX(RT_FP8_PTX_NATIVE_DECODE, RT_FP8_LT_EPILOGUE RT_FP8_MMA_BODY)
    RT_FP8_LT_PACK_PTX;

#undef RT_FP8_QGEMM_PTX
#endif
