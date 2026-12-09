#ifndef ALIEN_ML_RT_CUDA_SHAMPOO_PTX_H
#define ALIEN_ML_RT_CUDA_SHAMPOO_PTX_H

/* Private sm_80+ PTX module. The reduction uses a fixed warp/CTA tree and
 * grid-stride iteration, with FP64 partials for both norms and row means. */
#define RT_SH_PTX_REGS \
    " .reg .pred %p<10>; .reg .u32 %r<24>; .reg .u64 %q<24>;\n" \
    " .reg .f32 %f<24>; .reg .f64 %d<8>; .reg .b16 %h;\n"
#define RT_SH_PTX_READ(out, base, i, type) \
    " setp.eq.u32 %p4," type ",0; setp.eq.u32 %p5," type ",1;\n" \
    " @%p4 shl.b64 %q17," i ",2; @!%p4 shl.b64 %q17," i ",1; add.u64 %q17," base ",%q17;\n" \
    " @%p4 ld.global.f32 " out ",[%q17]; @!%p4 ld.global.b16 %h,[%q17];\n" \
    " @%p5 cvt.u32.u16 %r17,%h; @%p5 shl.b32 %r17,%r17,16; @%p5 mov.b32 " out ",%r17;\n" \
    " or.pred %p6,%p4,%p5; @!%p6 cvt.f32.f16 " out ",%h;\n"
/* Store at the address computed by the last read (or set by the caller). */
#define RT_SH_PTX_WRITE(in, type) \
    " setp.eq.u32 %p4," type ",0; setp.eq.u32 %p5," type ",1;\n" \
    " @%p4 st.global.f32 [%q17]," in "; @%p5 cvt.rn.bf16.f32 %h," in ";\n" \
    " or.pred %p6,%p4,%p5; @!%p6 cvt.rn.f16.f32 %h," in "; @!%p4 st.global.b16 [%q17],%h;\n"
#define RT_SH_PTX_SHFL(delta) \
    " mov.b64 {%r20,%r21},%d0; shfl.sync.down.b32 %r22,%r20," delta ",31,0xffffffff;\n" \
    " shfl.sync.down.b32 %r23,%r21," delta ",31,0xffffffff; mov.b64 %d1,{%r22,%r23}; add.rn.f64 %d0,%d0,%d1;\n"
#define RT_SH_PTX_WARP RT_SH_PTX_SHFL("16") RT_SH_PTX_SHFL("8") RT_SH_PTX_SHFL("4") \
    RT_SH_PTX_SHFL("2") RT_SH_PTX_SHFL("1")
/* Input %d0, %r0 = thread id; result in thread 0's %d0. Shared address in %q20. */
#define RT_SH_PTX_CTA \
    RT_SH_PTX_WARP \
    " mov.u64 %q20,s; shr.u32 %r20,%r0,5; and.b32 %r21,%r0,31;\n" \
    " mad.wide.u32 %q21,%r20,8,%q20; setp.eq.u32 %p7,%r21,0; @%p7 st.shared.f64 [%q21],%d0;\n" \
    " bar.sync 0; setp.ge.u32 %p7,%r0,32; @%p7 bra CTA_DONE;\n" \
    " mov.f64 %d0,0d0000000000000000; setp.lt.u32 %p7,%r0,8; mad.wide.u32 %q21,%r0,8,%q20;\n" \
    " @%p7 ld.shared.f64 %d0,[%q21];\n" RT_SH_PTX_WARP "CTA_DONE:\n"
/* NaN-propagating f64 max: dst = (isnan(a) || isnan(b)) ? (a + b) : max(a, b).
 * Mutually exclusive predicates keep dst == a aliasing safe (never clobbers NaN a). Uses %p9. */
#define RT_SH_PTX_FMAX64_NAN(dst, a, b) \
    " setp.nan.f64 %p9," a "," b "; @!%p9 max.f64 " dst "," a "," b "; @%p9 add.rn.f64 " dst "," a "," b ";\n"
/* Computes FP64 unclipped step in %d2 from f32 %f2 (m), %f3 (vv), and o[16,20,24,28]. Uses %d3,%d7,%f8..%f11. */
#define RT_SH_PTX_STEP_F64 \
    " ld.param.f32 %f8,[o+16]; ld.param.f32 %f9,[o+20]; ld.param.f32 %f10,[o+28]; ld.param.f32 %f11,[o+24];\n" \
    " cvt.f64.f32 %d2,%f2; cvt.f64.f32 %d3,%f8; div.rn.f64 %d2,%d2,%d3;\n" \
    " cvt.f64.f32 %d3,%f3; cvt.f64.f32 %d7,%f9; div.rn.f64 %d3,%d3,%d7; sqrt.rn.f64 %d3,%d3;\n" \
    " cvt.f64.f32 %d7,%f10; add.rn.f64 %d3,%d3,%d7; div.rn.f64 %d2,%d2,%d3;\n" \
    " cvt.f64.f32 %d7,%f11; mul.rn.f64 %d2,%d2,%d7;\n"
#define RT_SH_PTX_MAX64_SHFL(delta) \
    " mov.b64 {%r20,%r21},%d0; shfl.sync.down.b32 %r22,%r20," delta ",31,0xffffffff;\n" \
    " shfl.sync.down.b32 %r23,%r21," delta ",31,0xffffffff; mov.b64 %d1,{%r22,%r23};\n" \
    RT_SH_PTX_FMAX64_NAN("%d0", "%d0", "%d1")
#define RT_SH_PTX_MAX64_WARP RT_SH_PTX_MAX64_SHFL("16") RT_SH_PTX_MAX64_SHFL("8") RT_SH_PTX_MAX64_SHFL("4") \
    RT_SH_PTX_MAX64_SHFL("2") RT_SH_PTX_MAX64_SHFL("1")
/* Input %d0 (>= 0 or NaN), %r0 = thread id; result in thread 0's %d0. Shared address in %q20. */
#define RT_SH_PTX_MAX64_CTA \
    RT_SH_PTX_MAX64_WARP \
    " mov.u64 %q20,s; shr.u32 %r20,%r0,5; and.b32 %r21,%r0,31;\n" \
    " mad.wide.u32 %q21,%r20,8,%q20; setp.eq.u32 %p7,%r21,0; @%p7 st.shared.f64 [%q21],%d0;\n" \
    " bar.sync 0; setp.ge.u32 %p7,%r0,32; @%p7 bra MAX64_CTA_DONE;\n" \
    " mov.f64 %d0,0d0000000000000000; setp.lt.u32 %p7,%r0,8; mad.wide.u32 %q21,%r0,8,%q20;\n" \
    " @%p7 ld.shared.f64 %d0,[%q21];\n" RT_SH_PTX_MAX64_WARP "MAX64_CTA_DONE:\n"
/* Read-only moment computation (does not write m/v; used by tensorwise pass 1 for atomicity). */
#define RT_SH_PTX_MOMENTS_RO \
    " ld.param.f32 %f8,[o+0]; ld.param.f32 %f9,[o+4]; ld.param.f32 %f10,[o+8]; ld.param.f32 %f11,[o+12];\n" \
    " ld.global.f32 %f2,[%q3]; ld.global.f32 %f3,[%q4];\n" \
    " mul.rn.f32 %f2,%f8,%f2; fma.rn.f32 %f2,%f10,%f1,%f2;\n" \
    " mul.rn.f32 %f3,%f9,%f3; mul.rn.f32 %f12,%f1,%f1; fma.rn.f32 %f3,%f11,%f12,%f3;\n"
#define RT_SH_PTX_INDEX \
    " mov.u32 %r0,%tid.x; mov.u32 %r1,%ctaid.x; cvt.u64.u32 %q0,%r0; mad.wide.u32 %q0,%r1,256,%q0;\n"
#define RT_SH_PTX_MOMENTS \
    " ld.param.f32 %f8,[o+0]; ld.param.f32 %f9,[o+4]; ld.param.f32 %f10,[o+8]; ld.param.f32 %f11,[o+12];\n" \
    " ld.global.f32 %f2,[%q3]; ld.global.f32 %f3,[%q4];\n" \
    " mul.rn.f32 %f2,%f8,%f2; fma.rn.f32 %f2,%f10,%f1,%f2;\n" \
    " mul.rn.f32 %f3,%f9,%f3; mul.rn.f32 %f12,%f1,%f1; fma.rn.f32 %f3,%f11,%f12,%f3;\n" \
    " st.global.f32 [%q3],%f2; st.global.f32 [%q4],%f3;\n"
#define RT_SH_PTX_DIRECTION \
    " ld.param.f32 %f8,[o+16]; ld.param.f32 %f9,[o+20]; ld.param.f32 %f10,[o+28];\n" \
    " div.rn.f32 %f2,%f2,%f8; div.rn.f32 %f3,%f3,%f9; sqrt.rn.f32 %f3,%f3;\n" \
    " add.rn.f32 %f3,%f3,%f10; div.rn.f32 %f2,%f2,%f3;\n"

static const char rt_shampoo_ptx[] =
    ".version 7.0\n.target sm_80\n.address_size 64\n"
    ".visible .entry sh_adam(.param .u64 w,.param .u64 shadow,.param .u64 g,.param .u64 m,\n"
    " .param .u64 v,.param .u64 vmax,.param .u32 count,.param .u32 type,.param .align 4 .b8 o[48]) {\n"
    RT_SH_PTX_REGS RT_SH_PTX_INDEX
    " ld.param.u32 %r3,[count]; cvt.u64.u32 %q1,%r3; setp.ge.u64 %p0,%q0,%q1; @%p0 ret;\n"
    " ld.param.u32 %r3,[type]; ld.param.u64 %q2,[g];\n"
    RT_SH_PTX_READ("%f1", "%q2", "%q0", "%r3")
    " ld.param.f32 %f6,[o+36]; mul.rn.f32 %f1,%f1,%f6;\n"
    " shl.b64 %q1,%q0,2; ld.param.u64 %q3,[m]; ld.param.u64 %q4,[v];\n"
    " add.u64 %q3,%q3,%q1; add.u64 %q4,%q4,%q1;\n"
    RT_SH_PTX_MOMENTS
    " ld.param.u64 %q5,[vmax]; setp.eq.u64 %p1,%q5,0; @%p1 bra SH_DIR;\n"
    " add.u64 %q5,%q5,%q1; ld.global.f32 %f4,[%q5]; max.NaN.f32 %f3,%f3,%f4; st.global.f32 [%q5],%f3;\n"
    "SH_DIR:\n" RT_SH_PTX_DIRECTION
    " ld.param.u64 %q6,[w]; add.u64 %q6,%q6,%q1; ld.global.f32 %f0,[%q6];\n"
    " ld.param.f32 %f11,[o+24]; ld.param.f32 %f12,[o+32]; ld.param.f32 %f13,[o+40]; ld.param.f32 %f14,[o+44];\n"
    " mul.rn.f32 %f2,%f2,%f11; abs.f32 %f15,%f0; fma.rn.f32 %f15,%f13,%f15,%f14;\n"
    " min.NaN.f32 %f2,%f2,%f15; neg.f32 %f15,%f15; max.NaN.f32 %f2,%f2,%f15;\n"
    " neg.f32 %f12,%f12; fma.rn.f32 %f0,%f12,%f0,%f0; sub.rn.f32 %f0,%f0,%f2; st.global.f32 [%q6],%f0;\n"
    " ld.param.u64 %q7,[shadow]; setp.eq.u64 %p1,%q7,0; @%p1 ret;\n"
    " shl.b64 %q1,%q0,1; add.u64 %q7,%q7,%q1; cvt.rn.bf16.f32 %h,%f0; st.global.b16 [%q7],%h; ret;\n"
    "}\n"
    ".visible .entry sh_norm(.param .u64 x,.param .u64 output,.param .u32 count,\n"
    " .param .u32 type,.param .u32 diag,.param .u32 sum_only) {\n"
    " .shared .align 8 .b8 s[64];\n" RT_SH_PTX_REGS RT_SH_PTX_INDEX
    " mov.u32 %r3,%nctaid.x; mul.wide.u32 %q1,%r3,256;\n"
    " ld.param.u32 %r4,[count]; cvt.u64.u32 %q2,%r4; ld.param.u64 %q3,[x];\n"
    " ld.param.u32 %r5,[type]; ld.param.u32 %r6,[diag]; ld.param.u32 %r7,[sum_only];\n"
    " setp.eq.u32 %p1,%r5,3; setp.ne.u32 %p2,%r7,0; setp.ne.u32 %p3,%r6,0;\n"
    " mov.f64 %d0,0d0000000000000000;\n"
    "NORM_LOOP: setp.ge.u64 %p0,%q0,%q2; @%p0 bra NORM_END; @%p1 bra NORM_F64;\n"
    RT_SH_PTX_READ("%f0", "%q3", "%q0", "%r5")
    " cvt.f64.f32 %d2,%f0; bra NORM_ACC;\n"
    "NORM_F64: shl.b64 %q4,%q0,3; add.u64 %q4,%q3,%q4; ld.global.f64 %d2,[%q4];\n"
    " @!%p3 bra NORM_ACC; cvt.u32.u64 %r8,%q0; rem.u32 %r8,%r8,%r6; setp.eq.u32 %p8,%r8,0;\n"
    " @%p8 sub.rn.f64 %d2,%d2,0d3ff0000000000000;\n"
    "NORM_ACC: @%p2 add.rn.f64 %d0,%d0,%d2; @!%p2 fma.rn.f64 %d0,%d2,%d2,%d0;\n"
    " add.u64 %q0,%q0,%q1; bra NORM_LOOP;\n"
    "NORM_END:\n" RT_SH_PTX_CTA
    " setp.ne.u32 %p0,%r0,0; @%p0 ret; ld.param.u64 %q4,[output];\n"
    " mad.wide.u32 %q4,%r1,8,%q4; st.global.f64 [%q4],%d0; ret;\n"
    "}\n"
    ".visible .entry sh_sparse(.param .u64 w,.param .u64 acc,.param .u64 ids,.param .u64 g,\n"
    " .param .u32 rows,.param .u32 cols,.param .u32 wt,.param .u32 gt,\n"
    " .param .f32 lr,.param .f32 eps,.param .f32 wd) {\n"
    " .shared .align 8 .b8 s[64];\n" RT_SH_PTX_REGS
    " mov.u32 %r0,%tid.x; mov.u32 %r1,%ctaid.x; ld.param.u64 %q3,[ids];\n"
    " mad.wide.u32 %q3,%r1,4,%q3; ld.global.u32 %r2,[%q3]; ld.param.u32 %r3,[rows];\n"
    " setp.ge.u32 %p0,%r2,%r3; @%p0 ret; ld.param.u32 %r4,[cols]; cvt.u64.u32 %q1,%r4;\n"
    " ld.param.u32 %r5,[wt]; ld.param.u32 %r6,[gt]; ld.param.u64 %q3,[w]; ld.param.u64 %q4,[g];\n"
    " mul.wide.u32 %q5,%r2,%r4; mul.wide.u32 %q6,%r1,%r4; cvt.u64.u32 %q0,%r0;\n"
    " ld.param.f32 %f2,[wd]; mov.f64 %d0,0d0000000000000000; mov.u32 %r7,0;\n"
    "ROW_LOOP: setp.ge.u64 %p0,%q0,%q1; @%p0 bra ROW_END;\n"
    " add.u64 %q7,%q6,%q0; add.u64 %q8,%q5,%q0;\n"
    RT_SH_PTX_READ("%f1", "%q4", "%q7", "%r6")
    RT_SH_PTX_READ("%f0", "%q3", "%q8", "%r5")
    " fma.rn.f32 %f1,%f2,%f0,%f1; setp.ne.u32 %p0,%r7,0; @%p0 bra ROW_WRITE;\n"
    " cvt.f64.f32 %d2,%f1; fma.rn.f64 %d0,%d2,%d2,%d0; bra ROW_NEXT;\n"
    "ROW_WRITE: fma.rn.f32 %f0,%f3,%f1,%f0;\n" RT_SH_PTX_WRITE("%f0", "%r5")
    "ROW_NEXT: add.u64 %q0,%q0,256; bra ROW_LOOP;\n"
    "ROW_END: setp.ne.u32 %p0,%r7,0; @%p0 ret;\n" RT_SH_PTX_CTA
    " setp.ne.u32 %p0,%r0,0; @%p0 bra ROW_SYNC;\n"
    " cvt.rn.f64.u32 %d2,%r4; div.rn.f64 %d0,%d0,%d2; cvt.rn.f32.f64 %f4,%d0;\n"
    " ld.param.u64 %q7,[acc]; mad.wide.u32 %q7,%r2,4,%q7; ld.global.f32 %f5,[%q7];\n"
    " add.rn.f32 %f5,%f5,%f4; st.global.f32 [%q7],%f5;\n"
    " ld.param.f32 %f6,[lr]; ld.param.f32 %f7,[eps]; neg.f32 %f6,%f6;\n"
    " sqrt.rn.f32 %f5,%f5; add.rn.f32 %f5,%f5,%f7; div.rn.f32 %f3,%f6,%f5; st.shared.f32 [%q20],%f3;\n"
    "ROW_SYNC: bar.sync 0; ld.shared.f32 %f3,[%q20]; cvt.u64.u32 %q0,%r0; mov.u32 %r7,1; bra ROW_LOOP;\n"
    "}\n"
    /* Prepare a damped FP32/FP64 input, affine-symmetrize FP64, form the
     * scaled FP32 output, or write an exact FP64 identity. */
    ".visible .entry sh_matrix(.param .u64 a,.param .u64 b,.param .u32 n,.param .u32 mode,\n"
    " .param .f64 scale,.param .f64 diag) {\n"
    RT_SH_PTX_REGS RT_SH_PTX_INDEX
    " ld.param.u32 %r3,[n]; mul.wide.u32 %q1,%r3,%r3; setp.ge.u64 %p0,%q0,%q1; @%p0 ret; cvt.u32.u64 %r2,%q0;\n"
    " ld.param.u32 %r4,[mode]; ld.param.u64 %q1,[a]; ld.param.u64 %q2,[b];\n"
    " div.u32 %r5,%r2,%r3; rem.u32 %r6,%r2,%r3; setp.eq.u32 %p1,%r5,%r6;\n"
    " ld.param.f64 %d1,[scale]; ld.param.f64 %d2,[diag];\n"
    " setp.eq.u32 %p2,%r4,0; @%p2 bra MAT_PREP; setp.eq.u32 %p2,%r4,3; @%p2 bra MAT_ID;\n"
    " setp.eq.u32 %p2,%r4,4; @%p2 bra MAT_PREP64;\n"
    " mad.wide.u32 %q3,%r2,8,%q1; mad.lo.u32 %r7,%r6,%r3,%r5; mad.wide.u32 %q4,%r7,8,%q1;\n"
    " ld.global.f64 %d0,[%q3]; ld.global.f64 %d3,[%q4]; add.rn.f64 %d0,%d0,%d3;\n"
    " mul.rn.f64 %d0,%d0,%d1; @%p1 add.rn.f64 %d0,%d0,%d2;\n"
    " setp.eq.u32 %p2,%r4,2; @!%p2 bra MAT_F64;\n"
    " cvt.rn.f32.f64 %f0,%d0; mad.wide.u32 %q3,%r2,4,%q2; st.global.f32 [%q3],%f0; ret;\n"
    "MAT_ID: mov.f64 %d0,0d0000000000000000; @%p1 mov.f64 %d0,0d3ff0000000000000; bra MAT_F64;\n"
    "MAT_PREP64: mad.wide.u32 %q3,%r2,8,%q1; ld.global.f64 %d0,[%q3]; bra MAT_DAMP;\n"
    "MAT_PREP: mad.wide.u32 %q3,%r2,4,%q1; ld.global.f32 %f0,[%q3]; cvt.f64.f32 %d0,%f0;\n"
    "MAT_DAMP: @%p1 add.rn.f64 %d0,%d0,%d2;\n"
    "MAT_F64: mad.wide.u32 %q3,%r2,8,%q2; st.global.f64 [%q3],%d0; ret;\n"
    "}\n"
    ".visible .entry sh_graft(.param .u64 g,.param .u64 m,.param .u64 v,.param .u64 out,\n"
    " .param .u32 count,.param .align 4 .b8 o[48]) {\n"
    RT_SH_PTX_REGS RT_SH_PTX_INDEX
    " ld.param.u32 %r3,[count]; cvt.u64.u32 %q1,%r3; setp.ge.u64 %p0,%q0,%q1; @%p0 ret;\n"
    " ld.param.u64 %q2,[g]; ld.param.u64 %q3,[m]; ld.param.u64 %q4,[v]; ld.param.u64 %q5,[out];\n"
    " shl.b64 %q1,%q0,2; add.u64 %q2,%q2,%q1; ld.global.f32 %f1,[%q2];\n"
    " add.u64 %q3,%q3,%q1; add.u64 %q4,%q4,%q1; add.u64 %q5,%q5,%q1;\n"
    RT_SH_PTX_MOMENTS RT_SH_PTX_DIRECTION
    " st.global.f32 [%q5],%f2; ret;\n"
    "}\n"
    /* Gather FP32 gradients into a packed FP32 or FP64 tile, or update a
     * strided weight tile in place. Only the owning rank calls the latter. */
    ".visible .entry sh_tile(.param .u64 matrix,.param .u64 tile,.param .u32 nr,.param .u32 nc,\n"
    " .param .u32 stride,.param .u32 apply,.param .f32 rate,.param .f32 decay) {\n"
    RT_SH_PTX_REGS RT_SH_PTX_INDEX
    " ld.param.u32 %r3,[nr]; ld.param.u32 %r4,[nc]; mul.wide.u32 %q1,%r3,%r4;\n"
    " setp.ge.u64 %p0,%q0,%q1; @%p0 ret; cvt.u32.u64 %r2,%q0; ld.param.u32 %r3,[stride];\n"
    " div.u32 %r5,%r2,%r4; rem.u32 %r6,%r2,%r4; mul.wide.u32 %q1,%r5,%r3;\n"
    " cvt.u64.u32 %q2,%r6; add.u64 %q1,%q1,%q2; shl.b64 %q1,%q1,2;\n"
    " ld.param.u64 %q2,[matrix]; add.u64 %q2,%q2,%q1; ld.param.u64 %q3,[tile]; mad.wide.u32 %q3,%r2,4,%q3;\n"
    " ld.global.f32 %f0,[%q2]; ld.param.u32 %r3,[apply];\n"
    " setp.eq.u32 %p0,%r3,1; @%p0 bra TILE_APPLY; setp.eq.u32 %p0,%r3,2; @%p0 bra TILE_F64;\n"
    " st.global.f32 [%q3],%f0; ret;\n"
    "TILE_F64: ld.param.u64 %q3,[tile]; mad.wide.u32 %q3,%r2,8,%q3;\n"
    " cvt.f64.f32 %d0,%f0; st.global.f64 [%q3],%d0; ret;\n"
    "TILE_APPLY: ld.global.f32 %f1,[%q3]; ld.param.f32 %f2,[rate]; ld.param.f32 %f3,[decay];\n"
    " fma.rn.f32 %f0,%f3,%f0,%f0; fma.rn.f32 %f0,%f2,%f1,%f0; st.global.f32 [%q2],%f0; ret;\n"
    "}\n"
    /* Tensorwise AdamClippy pass 1 (read-only on user tensors): reduce per-block FP64 max |u_i| / limit_i. */
    ".visible .entry sh_adam_tw_max(.param .u64 w,.param .u64 g,.param .u64 m,.param .u64 v,\n"
    " .param .u64 vmax,.param .u64 output,.param .u32 count,.param .u32 type,.param .align 4 .b8 o[48]) {\n"
    " .shared .align 8 .b8 s[64];\n" RT_SH_PTX_REGS RT_SH_PTX_INDEX
    " mov.u32 %r3,%nctaid.x; mul.wide.u32 %q9,%r3,256;\n"
    " ld.param.u32 %r4,[count]; cvt.u64.u32 %q8,%r4; ld.param.u32 %r8,[type];\n"
    " ld.param.u64 %q10,[g]; ld.param.u64 %q11,[m]; ld.param.u64 %q12,[v];\n"
    " ld.param.u64 %q13,[vmax]; ld.param.u64 %q14,[w];\n"
    " ld.param.f32 %f18,[o+36]; ld.param.f32 %f19,[o+24]; ld.param.f32 %f20,[o+40]; ld.param.f32 %f21,[o+44];\n"
    " mov.f64 %d4,0d0000000000000000; mov.f64 %d5,0d0000000000000000; mov.f64 %d6,0d7ff0000000000000;\n"
    "TW_LOOP: setp.ge.u64 %p0,%q0,%q8; @%p0 bra TW_END;\n"
    RT_SH_PTX_READ("%f1", "%q10", "%q0", "%r8")
    " mul.rn.f32 %f1,%f1,%f18; shl.b64 %q1,%q0,2; add.u64 %q3,%q11,%q1; add.u64 %q4,%q12,%q1;\n"
    RT_SH_PTX_MOMENTS_RO
    " setp.eq.u64 %p1,%q13,0; @%p1 bra TW_DIR;\n"
    " add.u64 %q5,%q13,%q1; ld.global.f32 %f4,[%q5]; max.NaN.f32 %f3,%f3,%f4;\n"
    "TW_DIR:\n" RT_SH_PTX_STEP_F64
    " add.u64 %q6,%q14,%q1; ld.global.f32 %f15,[%q6]; abs.f32 %f15,%f15;\n"
    " cvt.f64.f32 %d3,%f15; cvt.f64.f32 %d7,%f20; cvt.f64.f32 %d1,%f21;\n"
    " fma.rn.f64 %d3,%d7,%d3,%d1; abs.f64 %d2,%d2;\n"
    " setp.eq.f64 %p2,%d3,%d5; @%p2 bra TW_ZLIM; div.rn.f64 %d2,%d2,%d3; bra TW_ACC;\n"
    "TW_ZLIM: setp.gt.f64 %p3,%d2,%d5; @%p3 mov.f64 %d2,%d6;\n"
    "TW_ACC:\n" RT_SH_PTX_FMAX64_NAN("%d4", "%d4", "%d2")
    " add.u64 %q0,%q0,%q9; bra TW_LOOP;\n"
    "TW_END: mov.f64 %d0,%d4;\n" RT_SH_PTX_MAX64_CTA
    " setp.ne.u32 %p0,%r0,0; @%p0 ret; ld.param.u64 %q4,[output];\n"
    " mad.wide.u32 %q4,%r1,8,%q4; st.global.f64 [%q4],%d0; ret;\n"
    "}\n"
    /* Tensorwise AdamClippy stage 2: reduce partial FP64 max_ratio values to one scalar. */
    ".visible .entry sh_adam_tw_reduce(.param .u64 x,.param .u64 output,.param .u32 count) {\n"
    " .shared .align 8 .b8 s[64];\n" RT_SH_PTX_REGS RT_SH_PTX_INDEX
    " ld.param.u32 %r4,[count]; cvt.u64.u32 %q8,%r4; ld.param.u64 %q10,[x];\n"
    " mov.f64 %d0,0d0000000000000000;\n"
    "RED_LOOP: setp.ge.u64 %p0,%q0,%q8; @%p0 bra RED_END;\n"
    " shl.b64 %q1,%q0,3; add.u64 %q2,%q10,%q1; ld.global.f64 %d2,[%q2];\n"
    RT_SH_PTX_FMAX64_NAN("%d0", "%d0", "%d2")
    " add.u64 %q0,%q0,256; bra RED_LOOP;\n"
    "RED_END:\n" RT_SH_PTX_MAX64_CTA
    " setp.ne.u32 %p0,%r0,0; @%p0 ret; ld.param.u64 %q4,[output]; st.global.f64 [%q4],%d0; ret;\n"
    "}\n"
    /* Tensorwise AdamClippy pass 2: commit moments and apply FP64 clip scale min(1, 1/max_ratio) atomically. */
    ".visible .entry sh_adam_tw_apply(.param .u64 w,.param .u64 shadow,.param .u64 g,.param .u64 m,.param .u64 v,\n"
    " .param .u64 vmax,.param .u64 max_ratio_ptr,.param .u32 count,.param .u32 type,.param .align 4 .b8 o[48]) {\n"
    RT_SH_PTX_REGS RT_SH_PTX_INDEX
    " ld.param.u32 %r3,[count]; cvt.u64.u32 %q1,%r3; setp.ge.u64 %p0,%q0,%q1; @%p0 ret;\n"
    " ld.param.u64 %q2,[max_ratio_ptr]; ld.global.f64 %d0,[%q2]; mov.f64 %d2,0d3ff0000000000000;\n"
    " setp.gt.f64 %p2,%d0,%d2; @%p2 div.rn.f64 %d1,%d2,%d0; @%p2 bra TW_SC_DONE;\n"
    " setp.nan.f64 %p3,%d0,%d0; selp.f64 %d1,%d0,%d2,%p3;\n"
    "TW_SC_DONE: ld.param.u32 %r3,[type]; ld.param.u64 %q2,[g];\n"
    RT_SH_PTX_READ("%f1", "%q2", "%q0", "%r3")
    " ld.param.f32 %f6,[o+36]; mul.rn.f32 %f1,%f1,%f6;\n"
    " shl.b64 %q1,%q0,2; ld.param.u64 %q3,[m]; ld.param.u64 %q4,[v];\n"
    " add.u64 %q3,%q3,%q1; add.u64 %q4,%q4,%q1;\n"
    RT_SH_PTX_MOMENTS
    " ld.param.u64 %q5,[vmax]; setp.eq.u64 %p1,%q5,0; @%p1 bra TW_APPLY_DIR;\n"
    " add.u64 %q5,%q5,%q1; ld.global.f32 %f4,[%q5]; max.NaN.f32 %f3,%f3,%f4; st.global.f32 [%q5],%f3;\n"
    "TW_APPLY_DIR:\n" RT_SH_PTX_STEP_F64
    " ld.param.u64 %q6,[w]; add.u64 %q6,%q6,%q1; ld.global.f32 %f0,[%q6];\n"
    " ld.param.f32 %f12,[o+32];\n"
    " mul.rn.f64 %d2,%d2,%d1; cvt.rn.f32.f64 %f2,%d2;\n"
    " neg.f32 %f12,%f12; fma.rn.f32 %f0,%f12,%f0,%f0; sub.rn.f32 %f0,%f0,%f2; st.global.f32 [%q6],%f0;\n"
    " ld.param.u64 %q7,[shadow]; setp.eq.u64 %p1,%q7,0; @%p1 ret;\n"
    " shl.b64 %q1,%q0,1; add.u64 %q7,%q7,%q1; cvt.rn.bf16.f32 %h,%f0; st.global.b16 [%q7],%h; ret;\n"
    "}\n";

#undef RT_SH_PTX_STEP_F64
#undef RT_SH_PTX_DIRECTION
#undef RT_SH_PTX_MOMENTS
#undef RT_SH_PTX_MOMENTS_RO
#undef RT_SH_PTX_INDEX
#undef RT_SH_PTX_MAX64_CTA
#undef RT_SH_PTX_MAX64_WARP
#undef RT_SH_PTX_MAX64_SHFL
#undef RT_SH_PTX_FMAX64_NAN
#undef RT_SH_PTX_CTA
#undef RT_SH_PTX_WARP
#undef RT_SH_PTX_SHFL
#undef RT_SH_PTX_WRITE
#undef RT_SH_PTX_READ
#undef RT_SH_PTX_REGS

#endif
