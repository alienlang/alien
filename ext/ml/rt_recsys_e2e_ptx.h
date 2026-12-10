#ifndef ALIEN_RT_RECSYS_E2E_PTX_H
#define ALIEN_RT_RECSYS_E2E_PTX_H

/* The two modules are separate so an Ampere driver never has to parse FP8. */
#define RS_PTX_INDEX \
    "mov.u32 r0,%ctaid.x; mov.u32 r1,%ntid.x; mov.u32 i,%tid.x; mad.lo.u32 i,r0,r1,i;\n"
#define RS_PTX_LDF(dst, base, index) \
    "mul.wide.u32 p," index ",4; add.u64 p,p," base "; ld.global.f32 " dst ",[p];\n"
#define RS_PTX_STF(src, base, index) \
    "mul.wide.u32 p," index ",4; add.u64 p,p," base "; st.global.f32 [p]," src ";\n"
#define RS_PTX_LDB(dst, base, index) \
    "mul.wide.u32 p," index ",2; add.u64 p,p," base "; ld.global.b16 h,[p]; cvt.f32.bf16 " dst ",h;\n"
#define RS_PTX_STB(src, base, index) \
    "mul.wide.u32 p," index ",2; add.u64 p,p," base "; cvt.rn.bf16.f32 h," src "; st.global.b16 [p],h;\n"
#define RS_PTX_EXP(dst, src) \
    "mul.f32 " dst "," src ",0f3fb8aa3b; ex2.approx.ftz.f32 " dst "," dst ";\n"
#define RS_PTX_SIGMOID(dst, src) \
    "neg.f32 " dst "," src "; " RS_PTX_EXP(dst, dst) \
    "add.f32 " dst "," dst ",0f3f800000; rcp.approx.ftz.f32 " dst "," dst ";\n"
#define RS_PTX_REDUCE_STEP(reg, step) \
    "shfl.sync.bfly.b32 q," reg "," step ",31,0xffffffff; add.f32 " reg "," reg ",q; "
#define RS_PTX_REDUCE_PAIR(step) RS_PTX_REDUCE_STEP("s", step) RS_PTX_REDUCE_STEP("t", step)
#define RS_PTX_SUM_PAIR \
    RS_PTX_REDUCE_PAIR("16") RS_PTX_REDUCE_PAIR("8") RS_PTX_REDUCE_PAIR("4") \
    RS_PTX_REDUCE_PAIR("2") RS_PTX_REDUCE_PAIR("1")

static const char rs_ptx[] =
    ".version 7.1\n.target sm_80\n.address_size 64\n"
    /* Mix each ID once, then share buckets between forward and backward.
     * Hash salt is fixed at zero for reproducible checkpoint lookup. */
    ".visible .entry rs_hash(.param .u64 x,.param .u64 y,.param .u32 n,.param .u32 rows) {\n"
    " .reg .u32 i,r0,r1,N,R,b; .reg .u64 X,Y,p,id,h,u; .reg .pred end;\n"
    RS_PTX_INDEX
    " ld.param.u32 N,[n]; setp.ge.u32 end,i,N; @end ret; ld.param.u64 X,[x]; ld.param.u64 Y,[y];\n"
    " mul.wide.u32 p,i,8; add.u64 p,p,X; ld.global.u64 id,[p]; mov.u32 b,0xffffffff;\n"
    " setp.eq.u64 end,id,0xffffffffffffffff; @end bra STORE;\n"
    " shr.u64 u,id,33; xor.b64 h,id,u; mul.lo.u64 h,h,0xff51afd7ed558ccd;\n"
    " shr.u64 u,h,33; xor.b64 h,h,u; mul.lo.u64 h,h,0xc4ceb9fe1a85ec53;\n"
    " shr.u64 u,h,33; xor.b64 h,h,u; ld.param.u32 R,[rows]; cvt.u64.u32 u,R;\n"
    " rem.u64 h,h,u; cvt.u32.u64 b,h;\n"
    "STORE: mul.wide.u32 p,i,4; add.u64 p,p,Y; st.global.u32 [p],b; ret; }\n"
    /* One column of the packed input. Sparse columns read fixed-size bags
     * (table, sample, position); UINT32_MAX is reserved for padding. */
    ".visible .entry rs_input(.param .u64 x,.param .u64 ids,.param .u64 w,.param .u64 y,\n"
    " .param .u32 n,.param .u32 stride,.param .u32 dense,.param .u32 dim,.param .u32 width,\n"
    " .param .u32 rows,.param .u32 batch,.param .u32 pool,.param .f32 mean,.param .f32 inv) {\n"
    " .reg .u32 i,r0,r1,N,K,D,F,E,R,B,P,b,c,t,j,k,count,id; .reg .u64 X,I,W,Y,p,q;\n"
    " .reg .f32 v,s,m,z; .reg .b16 h; .reg .pred pred;\n"
    RS_PTX_INDEX
    " ld.param.u32 N,[n]; setp.ge.u32 pred,i,N; @pred ret;\n"
    " ld.param.u32 K,[stride]; ld.param.u32 D,[dense]; ld.param.u32 E,[width];\n"
    " div.u32 b,i,K; rem.u32 c,i,K; mov.f32 s,0f00000000;\n"
    " setp.ge.u32 pred,c,E; @pred bra WRITE; setp.ge.u32 pred,c,D; @pred bra BAG;\n"
    " ld.param.u64 X,[x]; mad.lo.u32 j,b,D,c;\n"
    RS_PTX_LDF("v", "X", "j")
    " testp.finite.f32 pred,v; @!pred mov.f32 v,0f00000000; max.f32 v,v,0f00000000;\n"
    " add.f32 v,v,0f3f800000; lg2.approx.f32 v,v; mul.f32 v,v,0f3f317218;\n"
    " ld.param.f32 m,[mean]; ld.param.f32 z,[inv]; sub.f32 v,v,m; mul.f32 s,v,z; bra WRITE;\n"
    "BAG: ld.param.u32 F,[dim]; ld.param.u32 R,[rows]; ld.param.u32 B,[batch]; ld.param.u32 P,[pool];\n"
    " ld.param.u64 I,[ids]; ld.param.u64 W,[w]; sub.u32 c,c,D; div.u32 t,c,F; rem.u32 c,c,F;\n"
    " mad.lo.u32 j,t,B,b; mul.lo.u32 j,j,P; mul.wide.u32 q,j,4; add.u64 q,q,I;\n"
    " mov.u32 k,0; mov.u32 count,0;\n"
    "LOOP: setp.eq.u32 pred,k,P; @pred bra MEAN; ld.global.u32 id,[q];\n"
    " setp.eq.u32 pred,id,0xffffffff; @pred bra NEXT;\n"
    " mad.lo.u32 j,t,R,id; mad.lo.u32 j,j,F,c;\n"
    RS_PTX_LDB("v", "W", "j")
    " add.f32 s,s,v; add.u32 count,count,1;\n"
    "NEXT: add.u64 q,q,4; add.u32 k,k,1; bra LOOP;\n"
    "MEAN: max.u32 count,count,1; cvt.rn.f32.u32 v,count; div.rn.f32 s,s,v;\n"
    "WRITE: ld.param.u64 Y,[y]; " RS_PTX_STB("s", "Y", "i") "ret; }\n"
    /* Round weight tiles to BF16 outside Lt. Padded columns stay zero. */
    ".visible .entry rs_pack(.param .u64 x,.param .u64 y,.param .u32 n,\n"
    " .param .u32 width,.param .u32 stride) {\n"
    " .reg .u32 i,r0,r1,N,W,K,j; .reg .u64 X,Y,p; .reg .f32 v; .reg .b16 h; .reg .pred b;\n"
    RS_PTX_INDEX
    " ld.param.u32 N,[n]; setp.ge.u32 b,i,N; @b ret; ld.param.u64 X,[x]; ld.param.u64 Y,[y];\n"
    " ld.param.u32 W,[width]; ld.param.u32 K,[stride]; rem.u32 j,i,K;\n"
    " mov.f32 v,0f00000000; setp.ge.u32 b,j,W; @b bra OUT;\n"
    RS_PTX_LDF("v", "X", "i")
    "OUT: " RS_PTX_STB("v", "Y", "i") "ret; }\n"
    /* One warp per sample. Exclude padded columns from both reductions.
     * Backward uses the saved mean and reciprocal stddev, and recomputes
     * Swish from the original FP32 preactivation, not the rounded output. */
    ".visible .entry rs_norm(.param .u64 x,.param .u64 y,.param .u64 grad,.param .u64 stats,\n"
    " .param .u32 width,.param .u32 stride,.param .u32 backward) {\n"
    " .reg .u32 row,lane,j,i,base,W,K,B; .reg .u64 X,Y,G,S,p;\n"
    " .reg .f32 v,a,d,z,s,t,q,inv,m,r; .reg .b16 h; .reg .pred end,back,pad;\n"
    " mov.u32 row,%ctaid.x; mov.u32 lane,%tid.x; ld.param.u32 W,[width]; ld.param.u32 K,[stride];\n"
    " ld.param.u32 B,[backward]; ld.param.u64 X,[x]; ld.param.u64 Y,[y];\n"
    " ld.param.u64 G,[grad]; ld.param.u64 S,[stats]; mad.wide.u32 S,row,8,S;\n"
    " mul.lo.u32 base,row,K; cvt.rn.f32.u32 inv,W; rcp.rn.f32 inv,inv; setp.ne.u32 back,B,0;\n"
    " @back ld.global.f32 m,[S]; @back ld.global.f32 r,[S+4];\n"
    " mov.f32 s,0f00000000; mov.f32 t,s; mov.u32 j,lane;\n"
    "REDUCE: setp.ge.u32 end,j,W; @end bra SUM; add.u32 i,base,j;\n"
    RS_PTX_LDF("v", "X", "i") RS_PTX_SIGMOID("a", "v")
    " mul.f32 z,v,a; @back bra BACK_REDUCE; add.f32 s,s,z; fma.rn.f32 t,z,z,t; bra STEP;\n"
    "BACK_REDUCE: " RS_PTX_LDF("d", "G", "i")
    " sub.f32 z,z,m; mul.f32 z,z,r; add.f32 s,s,d; fma.rn.f32 t,d,z,t;\n"
    "STEP: add.u32 j,j,32; bra REDUCE;\n"
    "SUM: " RS_PTX_SUM_PAIR
    " mul.f32 s,s,inv; mul.f32 t,t,inv; @back bra PREP_OUT;\n"
    " mov.f32 m,s; neg.f32 q,m; fma.rn.f32 t,m,q,t; max.NaN.f32 t,t,0f00000000;\n"
    " add.f32 t,t,0f3727c5ac; rsqrt.approx.f32 r,t; setp.eq.u32 end,lane,0;\n"
    " @end st.global.f32 [S],m; @end st.global.f32 [S+4],r;\n"
    "PREP_OUT: mov.u32 j,lane;\n"
    "WRITE: setp.ge.u32 end,j,K; @end ret; add.u32 i,base,j;\n"
    " setp.ge.u32 pad,j,W; mov.f32 z,0f00000000; @pad bra STORE;\n"
    RS_PTX_LDF("v", "X", "i") RS_PTX_SIGMOID("a", "v")
    " mul.f32 z,v,a; sub.f32 z,z,m; mul.f32 z,z,r; @!back bra STORE;\n"
    RS_PTX_LDF("d", "G", "i")
    " sub.f32 d,d,s; neg.f32 q,t; fma.rn.f32 d,z,q,d; mul.f32 d,d,r;\n"
    " sub.f32 q,0f3f800000,a; fma.rn.f32 q,v,q,0f3f800000; mul.f32 a,a,q; mul.f32 z,d,a;\n"
    "STORE: " RS_PTX_STB("z", "Y", "i")
    " add.u32 j,j,32; bra WRITE; }\n"
    /* Binary click, soft binary target and seven-class cross entropy. Each
     * gradient uses its sample weight divided by batch size. For clicks use
     * d(clamp(logit, -8.1, 8.1)), negative weight 0.8432 and scale 2.4126. */
    ".visible .entry rs_loss_grad(.param .u64 x,.param .u64 labels,.param .u64 weights,\n"
    " .param .u64 y,.param .u32 batch,.param .u32 stride) {\n"
    " .reg .u32 i,r0,r1,B,K,j,k,l,base,label; .reg .u64 X,L,W,Y,p,q; .reg .f32 v,s,t,w,g,a;\n"
    " .reg .pred b,c; .reg .b16 h;\n"
    RS_PTX_INDEX
    " ld.param.u32 B,[batch]; setp.ge.u32 b,i,B; @b ret; ld.param.u32 K,[stride];\n"
    " ld.param.u64 X,[x]; ld.param.u64 L,[labels]; ld.param.u64 W,[weights]; ld.param.u64 Y,[y];\n"
    " mul.lo.u32 base,i,K; mul.lo.u32 j,i,3; cvt.rn.f32.u32 a,B; rcp.rn.f32 a,a;\n"
    " mov.u32 k,0;\n"
    "BINARY: add.u32 l,base,k; " RS_PTX_LDF("v", "X", "l")
    RS_PTX_LDF("t", "L", "j") RS_PTX_LDF("w", "W", "j")
    " mul.f32 w,w,a; setp.ne.u32 b,k,0; @b bra SIG;\n"
    " abs.f32 s,v; setp.gt.f32 c,s,0f4101999a; @c mov.f32 w,0f00000000;\n"
    " sub.f32 g,0f3f800000,t; mul.f32 g,g,0f3f57dbf5; mul.f32 w,w,0f401a680a;\n"
    " max.NaN.f32 v,v,0fc101999a; min.NaN.f32 v,v,0f4101999a;\n"
    "SIG: " RS_PTX_SIGMOID("s", "v")
    " @b sub.f32 s,s,t; @!b add.f32 g,g,t; @!b neg.f32 t,t; @!b fma.rn.f32 s,s,g,t;\n"
    " mul.f32 s,s,w; " RS_PTX_STB("s", "Y", "l")
    " add.u32 k,k,1; add.u32 j,j,1; setp.lt.u32 b,k,2; @b bra BINARY;\n"
    RS_PTX_LDF("t", "L", "j") RS_PTX_LDF("w", "W", "j")
    " cvt.rzi.u32.f32 label,t; add.u32 label,label,2; mul.f32 w,w,a;\n"
    " add.u32 l,base,2; " RS_PTX_LDF("g", "X", "l")
    " mov.u32 k,3;\n"
    "MAXIMUM: add.u32 l,base,k; " RS_PTX_LDF("v", "X", "l")
    " max.NaN.f32 g,g,v; add.u32 k,k,1; setp.lt.u32 b,k,9; @b bra MAXIMUM;\n"
    " mov.f32 s,0f00000000; mov.u32 k,2;\n"
    "SUM: add.u32 l,base,k; " RS_PTX_LDF("v", "X", "l")
    " sub.f32 v,v,g; " RS_PTX_EXP("v", "v")
    " add.f32 s,s,v; add.u32 k,k,1; setp.lt.u32 b,k,9; @b bra SUM;\n"
    " rcp.rn.f32 s,s; mov.u32 k,2;\n"
    "WRITE: add.u32 l,base,k; " RS_PTX_LDF("v", "X", "l")
    " sub.f32 v,v,g; " RS_PTX_EXP("v", "v")
    " mul.f32 v,v,s; setp.eq.u32 b,k,label; @b sub.f32 v,v,0f3f800000;\n"
    " mul.f32 v,v,w; " RS_PTX_STB("v", "Y", "l")
    " add.u32 k,k,1; setp.lt.u32 b,k,9; @b bra WRITE; mov.f32 v,0f00000000;\n"
    "PAD: setp.ge.u32 b,k,K; @b ret; add.u32 l,base,k; " RS_PTX_STB("v", "Y", "l")
    " add.u32 k,k,1; bra PAD; }\n"
    /* Moments, AMSGrad maximum and binary32 training weights. Clip the
     * gradient and keep weights representable by the BF16 forward pass. */
    ".visible .entry rs_adam(.param .u64 w,.param .u64 g,.param .u64 m,.param .u64 v,\n"
    " .param .u64 vmax,.param .u64 power,.param .u64 error,.param .u32 n,.param .f32 lr) {\n"
    " .reg .u32 i,r0,r1,N; .reg .u64 W,G,M,V,X,P,p; .reg .f32 d,a,b,c,x,y,z,b1,b2,R; .reg .pred end;\n"
    RS_PTX_INDEX
    " ld.param.u32 N,[n]; setp.ge.u32 end,i,N; @end ret;\n"
    " ld.param.u64 W,[w]; ld.param.u64 G,[g]; ld.param.u64 M,[m]; ld.param.u64 V,[v];\n"
    " ld.param.u64 X,[vmax]; ld.param.u64 P,[power]; ld.param.f32 R,[lr];\n"
    RS_PTX_LDF("d", "G", "i") RS_PTX_LDF("a", "M", "i") RS_PTX_LDF("b", "V", "i")
    RS_PTX_LDF("c", "X", "i") RS_PTX_LDF("x", "W", "i")
    " testp.finite.f32 end,d; @!end bra ERROR; max.f32 d,d,0fbf800000; min.f32 d,d,0f3f800000;\n"
    " mul.f32 a,a,0f3f666666; fma.rn.f32 a,d,0f3dcccccd,a;\n"
    " mul.f32 d,d,d; mul.f32 b,b,0f3f7fbe77; fma.rn.f32 b,d,0f3a83126f,b; max.NaN.f32 c,c,b;\n"
    " ld.global.f32 b1,[P]; ld.global.f32 b2,[P+4]; sub.f32 b1,0f3f800000,b1; sub.f32 b2,0f3f800000,b2;\n"
    " div.rn.f32 y,a,b1; div.rn.f32 z,c,b2; sqrt.rn.f32 z,z; add.f32 z,z,0f322bcc77;\n"
    " neg.f32 y,y; div.rn.f32 y,y,z; fma.rn.f32 x,R,y,x; abs.f32 y,x;\n"
    " setp.lt.f32 end,y,0f7f7f8000; @!end bra ERROR;\n"
    RS_PTX_STF("a", "M", "i") RS_PTX_STF("b", "V", "i") RS_PTX_STF("c", "X", "i")
    RS_PTX_STF("x", "W", "i") "ret;\n"
    "ERROR: ld.param.u64 p,[error]; red.global.or.b32 [p],1; ret; }\n"
    ".visible .entry rs_power(.param .u64 ptr) {\n"
    " .reg .u64 p; .reg .f32 a,b; ld.param.u64 p,[ptr]; ld.global.f32 a,[p]; ld.global.f32 b,[p+4];\n"
    " mul.f32 a,a,0f3f666666; mul.f32 b,b,0f3f7fbe77; st.global.f32 [p],a; st.global.f32 [p+4],b; ret; }\n"
    /* Build occurrence lists without any floating-point atomics. Every
     * position belongs to at most one row; a second launch traverses the
     * completed list. The link stores both the next position and bag size. */
    ".visible .entry rs_links(.param .u64 ids,.param .u64 head,.param .u64 links,\n"
    " .param .u32 bags,.param .u32 batch,.param .u32 pool,.param .u32 rows) {\n"
    " .reg .u32 i,r0,r1,N,B,P,R,t,j,k,c,h,id; .reg .u64 I,H,L,p,q; .reg .pred b;\n"
    RS_PTX_INDEX
    " ld.param.u32 N,[bags]; setp.ge.u32 b,i,N; @b ret; ld.param.u32 B,[batch]; ld.param.u32 P,[pool];\n"
    " ld.param.u32 R,[rows]; ld.param.u64 I,[ids]; ld.param.u64 H,[head]; ld.param.u64 L,[links];\n"
    " div.u32 t,i,B; mul.lo.u32 j,i,P; mul.wide.u32 q,j,4; add.u64 q,q,I; mov.u32 k,0; mov.u32 c,0;\n"
    "COUNT: mul.wide.u32 p,k,4; add.u64 p,p,q; ld.global.u32 id,[p];\n"
    " setp.ne.u32 b,id,0xffffffff; @b add.u32 c,c,1; add.u32 k,k,1; setp.lt.u32 b,k,P; @b bra COUNT;\n"
    " mov.u32 k,0;\n"
    "LINK: ld.global.u32 id,[q]; setp.eq.u32 b,id,0xffffffff; @b bra NEXT;\n"
    " mad.lo.u32 h,t,R,id; mul.wide.u32 p,h,4; add.u64 p,p,H; atom.global.exch.b32 h,[p],j;\n"
    " mul.wide.u32 p,j,8; add.u64 p,p,L; st.global.u32 [p],h; st.global.u32 [p+4],c;\n"
    "NEXT: add.u64 q,q,4; add.u32 j,j,1; add.u32 k,k,1; setp.lt.u32 b,k,P; @b bra LINK; ret; }\n"
    ".visible .entry rs_sparse_grad(.param .u64 head,.param .u64 links,.param .u64 dx,.param .u64 out,\n"
    " .param .u32 n,.param .u32 dim,.param .u32 rows,.param .u32 pool,.param .u32 batch,\n"
    " .param .u32 dense,.param .u32 stride) {\n"
    " .reg .u32 i,r0,r1,N,D,R,P,B,F,K,t,c,j,b,k,h; .reg .u64 H,L,X,Y,p; .reg .f32 s,v,f; .reg .pred done;\n"
    RS_PTX_INDEX
    " ld.param.u32 N,[n]; setp.ge.u32 done,i,N; @done ret;\n"
    " ld.param.u64 H,[head]; ld.param.u64 L,[links]; ld.param.u64 X,[dx]; ld.param.u64 Y,[out];\n"
    " ld.param.u32 D,[dim]; ld.param.u32 R,[rows]; ld.param.u32 P,[pool]; ld.param.u32 B,[batch];\n"
    " ld.param.u32 F,[dense]; ld.param.u32 K,[stride];\n"
    " div.u32 j,i,D; rem.u32 c,i,D; div.u32 t,j,R; mad.lo.u32 c,t,D,c; add.u32 c,c,F;\n"
    " mul.wide.u32 p,j,4; add.u64 p,p,H; ld.global.u32 h,[p]; mov.f32 s,0f00000000;\n"
    "LOOP: setp.eq.u32 done,h,0xffffffff; @done bra OUT; div.u32 b,h,P; rem.u32 b,b,B;\n"
    " mad.lo.u32 j,b,K,c; " RS_PTX_LDF("v", "X", "j")
    " mul.wide.u32 p,h,8; add.u64 p,p,L; ld.global.u32 h,[p]; ld.global.u32 k,[p+4];\n"
    " cvt.rn.f32.u32 f,k; div.rn.f32 v,v,f; add.f32 s,s,v; bra LOOP;\n"
    "OUT: " RS_PTX_STF("s", "Y", "i") "ret; }\n"
    /* One warp owns each row. The FP32 weight retains sub-BF16 updates;
     * the BF16 copy is used by the next forward pass. */
    ".visible .entry rs_adagrad(.param .u64 w,.param .u64 full,.param .u64 g,.param .u64 v,.param .u64 error,\n"
    " .param .u32 dim,.param .f32 lr) {\n"
    " .reg .u32 i,lane,D,j,c,k; .reg .u64 W,F,G,V,p; .reg .f32 s,a,b,d,R,q; .reg .b16 h; .reg .pred end;\n"
    " mov.u32 i,%ctaid.x; mov.u32 lane,%tid.x; ld.param.u32 D,[dim];\n"
    " ld.param.u64 W,[w]; ld.param.u64 F,[full]; ld.param.u64 G,[g]; ld.param.u64 V,[v]; ld.param.f32 R,[lr];\n"
    " mul.lo.u32 j,i,D; mov.u32 c,lane; mov.f32 s,0f00000000;\n"
    "SUM: setp.ge.u32 end,c,D; @end bra REDUCE; add.u32 k,j,c; " RS_PTX_LDF("d", "G", "k")
    " fma.rn.f32 s,d,d,s; add.u32 c,c,32; bra SUM;\n"
    "REDUCE: " RS_PTX_REDUCE_STEP("s", "16") RS_PTX_REDUCE_STEP("s", "8") RS_PTX_REDUCE_STEP("s", "4")
    RS_PTX_REDUCE_STEP("s", "2") RS_PTX_REDUCE_STEP("s", "1")
    " testp.finite.f32 end,s; @!end bra ERROR; setp.eq.f32 end,s,0f00000000; @end ret;\n"
    " mov.f32 a,0f00000000; setp.ne.u32 end,lane,0; @end bra BROADCAST;\n"
    " cvt.rn.f32.u32 d,D; div.rn.f32 s,s,d; " RS_PTX_LDF("a", "V", "i")
    " add.f32 s,s,a; testp.finite.f32 end,s; @!end bra INVALID_VARIANCE;\n"
    RS_PTX_STF("s", "V", "i")
    " sqrt.rn.f32 a,s; add.f32 a,a,0f322bcc77; bra BROADCAST;\n"
    "INVALID_VARIANCE: mov.f32 a,0f7fc00000;\n"
    "BROADCAST: shfl.sync.idx.b32 a,a,0,31,0xffffffff; testp.finite.f32 end,a; @!end bra ERROR;\n"
    " mov.u32 c,lane; neg.f32 R,R;\n"
    "WRITE: setp.ge.u32 end,c,D; @end ret; add.u32 k,j,c; " RS_PTX_LDF("d", "G", "k") RS_PTX_LDF("b", "F", "k")
    " div.rn.f32 d,d,a; fma.rn.f32 b,R,d,b; abs.f32 q,b; setp.lt.f32 end,q,0f7f7f8000; @!end bra ERROR;\n"
    RS_PTX_STF("b", "F", "k") RS_PTX_STB("b", "W", "k")
    " add.u32 c,c,32; bra WRITE;\n"
    "ERROR: ld.param.u64 p,[error]; red.global.or.b32 [p],1; ret; }\n";

#undef RS_PTX_SUM_PAIR
#undef RS_PTX_REDUCE_PAIR
#undef RS_PTX_REDUCE_STEP
#undef RS_PTX_SIGMOID
#undef RS_PTX_EXP
#undef RS_PTX_STB
#undef RS_PTX_LDB
#undef RS_PTX_STF
#undef RS_PTX_LDF
#undef RS_PTX_INDEX

#endif
