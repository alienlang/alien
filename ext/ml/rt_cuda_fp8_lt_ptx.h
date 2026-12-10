#ifndef ALIEN_ML_RT_CUDA_FP8_LT_PTX_H
#define ALIEN_ML_RT_CUDA_FP8_LT_PTX_H

/* Forms Lt's E4M3 activation operand and rejects any case where using it
 * could lose information. One atomic per rejecting block; the following
 * kernel reads the flag after Lt, in stream order, without a host readback. */
#define RT_FP8_LT_PACK_PTX \
    ".visible .entry alien_fp8_lt_pack(\n" \
    "  .param .u64 a, .param .u64 w, .param .u64 s, .param .u64 dst, .param .u64 guard,\n" \
    "  .param .u64 na, .param .u64 nw, .param .u64 ns, .param .u32 bf\n" \
    ") {\n" \
    "  .reg .b64 A,W,S,D,G,NA,NW,NS,stop,i,inc,j,p;\n" \
    "  .reg .b32 bx,gx,tid,t,v; .reg .b16 h,low,high;\n" \
    "  .reg .pred bf16,bad,more,valid,sub,zero; .reg .f32 x,y;\n" \
    "  ld.param.u64 A,[a]; ld.param.u64 W,[w]; ld.param.u64 S,[s];\n" \
    "  ld.param.u64 D,[dst]; ld.param.u64 G,[guard];\n" \
    "  ld.param.u64 NA,[na]; ld.param.u64 NW,[nw]; ld.param.u64 NS,[ns];\n" \
    "  ld.param.u32 t,[bf]; setp.ne.u32 bf16,t,0; setp.ne.u32 bad,0,0;\n" \
    "  add.u64 NW,NW,NA; add.u64 stop,NW,NS;\n" \
    "  mov.u32 bx,%ntid.x; mov.u32 gx,%nctaid.x; mov.u32 t,%ctaid.x; mov.u32 tid,%tid.x;\n" \
    "  mul.wide.u32 i,t,bx; cvt.u64.u32 j,tid; add.u64 i,i,j; mul.wide.u32 inc,gx,bx;\n" \
    "PACK_LOOP:\n" \
    "  setp.ge.u64 more,i,stop; @more bra PACK_DONE;\n" \
    "  setp.ge.u64 more,i,NA; @more bra PACK_W;\n" \
    "  @!bf16 mad.lo.u64 p,i,4,A; @!bf16 ld.global.f32 x,[p];\n" \
    "  @bf16 mad.lo.u64 p,i,2,A; @bf16 ld.global.u16 t,[p]; @bf16 shl.b32 x,t,16;\n" \
    "  cvt.rn.satfinite.e4m3x2.f32 h,0f00000000,x; cvt.u32.u16 t,h;\n" \
    "  add.u64 p,D,i; st.global.u8 [p],t;\n" \
    "  cvt.rn.f16x2.e4m3x2 v,h; mov.b32 {low,high},v; cvt.f32.f16 y,low;\n" \
    "  setp.neu.or.f32 bad,x,y,bad; bra PACK_CODE;\n" \
    "PACK_W:\n" \
    "  setp.ge.u64 more,i,NW; @more bra PACK_SCALE;\n" \
    "  sub.u64 j,i,NA; add.u64 p,W,j; ld.global.u8 t,[p];\n" \
    "PACK_CODE:\n" \
    "  and.b32 t,t,127; setp.lt.u32 sub,t,8; setp.ne.u32 zero,t,0;\n" \
    "  and.pred valid,sub,zero; or.pred bad,bad,valid; setp.eq.or.u32 bad,t,127,bad; bra PACK_NEXT;\n" \
    "PACK_SCALE:\n" \
    "  sub.u64 j,i,NW; mad.lo.u64 p,j,4,S; ld.global.f32 x,[p];\n" \
    "  setp.ltu.or.f32 bad,x,0f2f800000,bad; setp.gtu.or.f32 bad,x,0f4f800000,bad;\n" \
    "PACK_NEXT:\n" \
    "  add.u64 i,i,inc; bra PACK_LOOP;\n" \
    "PACK_DONE:\n" \
    "  bar.red.or.pred bad,0,bad; setp.eq.and.u32 valid,tid,0,bad;\n" \
    "  @valid red.global.or.b32 [G],1; ret;\n" \
    "}\n"

#endif
