#ifndef ALIEN_ML_RT_DW_STREAM_PTX_H
#define ALIEN_ML_RT_DW_STREAM_PTX_H

/* Private Wave-12 launches: each slice is pointer + signed numel and the
 * optional checked-fault argument is last (null for validated C launches).
 * All CSR offsets, dimension products and buffer extents are checked before
 * launch. Work is x-only, with 256 threads per block and a grid-stride loop. */
#define DW_SLICE(n) ".param .u64 " #n ", .param .s64 " #n "_n, "
#define DW_GRID ")\n.maxntid 256, 1, 1\n{\n" \
    " .reg .pred %p<4>; .reg .u32 %r<4>; .reg .u64 %a<32>;\n"
#define DW_INDEX \
    " mov.u32 %r0, %ctaid.x; mov.u32 %r1, %tid.x; mov.u32 %r2, %nctaid.x;\n" \
    " shl.b32 %r0, %r0, 8; add.u32 %r0, %r0, %r1; shl.b32 %r2, %r2, 8;\n" \
    " cvt.u64.u32 %a0, %r0; cvt.u64.u32 %a1, %r2;\n"
#define DW_GRID_GUARD \
    " mov.u32 %r0, %ctaid.y; mov.u32 %r1, %ctaid.z; or.b32 %r0, %r0, %r1;\n" \
    " setp.ne.u32 %p0, %r0, 0; @%p0 ret;\n"
#define DW_GET_INDEX(dst, ptr, idx, label) \
    " shl.b64 %a20, " idx ", 2; add.u64 %a20, " ptr ", %a20;\n" \
    " @%p3 bra " label "64; ld.global.u32 %r3, [%a20]; cvt.u64.u32 " dst ", %r3;\n" \
    " bra " label "Done;\n" \
    label "64: add.u64 %a20, %a20, %a20; sub.u64 %a20, %a20, " ptr ";\n" \
    " ld.global.u64 " dst ", [%a20];\n" \
    label "Done:\n"

static const char dw_ptx_header[] = ".version 7.8\n.target sm_80\n.address_size 64\n";

static const char dw_ptx_dense[] =
    ".visible .entry dw_stream_dense_preproc_bf16("
    DW_SLICE(x) DW_SLICE(mean) DW_SLICE(inv) DW_SLICE(out) ".param .u64 fault"
    DW_GRID
    " .reg .f32 %f<6>, %x<4>; .reg .f64 %d<9>; .reg .b16 %h; .reg .s32 %e;\n"
    DW_GRID_GUARD DW_INDEX
    " ld.param.u64 %a2, [x]; ld.param.u64 %a3, [mean]; ld.param.u64 %a4, [inv];\n"
    " ld.param.u64 %a5, [out]; ld.param.s64 %a6, [x_n]; ld.param.s64 %a7, [out_n];\n"
    " min.s64 %a6, %a6, %a7; ld.param.s64 %a7, [mean_n]; ld.param.s64 %a8, [inv_n];\n"
    " setp.ne.s64 %p0, %a7, %a8; setp.le.s64 %p1, %a7, 0; or.pred %p0, %p0, %p1; @%p0 ret;\n"
    " shl.b64 %a0, %a0, 2; shl.b64 %a1, %a1, 2;\n"
    "DGroup: setp.ge.s64 %p0, %a0, %a6; @%p0 ret;\n"
    " sub.u64 %a8, %a6, %a0; setp.ge.u64 %p3, %a8, 4; min.u64 %a8, %a8, 4;\n"
    " shl.b64 %a9, %a0, 2; add.u64 %a9, %a2, %a9;\n"
    " @%p3 ld.global.v4.f32 {%x0, %x1, %x2, %x3}, [%a9];\n"
    " mov.u64 %a10, 0;\n"
    "DLane: add.u64 %a11, %a0, %a10;\n"
    " @!%p3 ld.global.f32 %f0, [%a9]; @!%p3 bra DValue;\n"
    " mov.f32 %f0, %x0;\n"
    " setp.eq.u64 %p0, %a10, 1; @%p0 mov.f32 %f0, %x1;\n"
    " setp.eq.u64 %p0, %a10, 2; @%p0 mov.f32 %f0, %x2;\n"
    " setp.eq.u64 %p0, %a10, 3; @%p0 mov.f32 %f0, %x3;\n"
    /* Impute nonfinite input and use the same atanh series as dw_log1p. */
    "DValue: testp.finite.f32 %p0, %f0; @!%p0 mov.f32 %f0, 0f00000000;\n"
    " max.f32 %f0, %f0, 0f00000000; min.f32 %f0, %f0, 0f49742400;\n"
    " cvt.f64.f32 %d0, %f0; mov.s32 %e, 0;\n"
    " setp.lt.f64 %p0, %d0, 0d3FE0000000000000; @!%p0 bra DReduce;\n"
    " add.rn.f64 %d1, %d0, 0d4000000000000000; div.rn.f64 %d2, %d0, %d1; bra DPoly;\n"
    "DReduce: add.rn.f64 %d1, %d0, 0d3FF0000000000000; mov.b64 %a12, %d1;\n"
    " shr.u64 %a13, %a12, 52; cvt.s32.u64 %e, %a13; sub.s32 %e, %e, 1023;\n"
    " and.b64 %a12, %a12, 0x000fffffffffffff; or.b64 %a12, %a12, 0x3ff0000000000000;\n"
    " mov.b64 %d0, %a12; setp.gt.f64 %p0, %d0, 0d3FF6A09E667F3BCD;\n"
    " @%p0 mul.rn.f64 %d0, %d0, 0d3FE0000000000000; @%p0 add.s32 %e, %e, 1;\n"
    " sub.rn.f64 %d1, %d0, 0d3FF0000000000000; add.rn.f64 %d2, %d0, 0d3FF0000000000000;\n"
    " div.rn.f64 %d2, %d1, %d2;\n"
    "DPoly: mul.rn.f64 %d3, %d2, %d2;\n"
    " mov.f64 %d4, 0d3FAAF286BCA1AF28;\n"
    " fma.rn.f64 %d4, %d4, %d3, 0d3FAE1E1E1E1E1E1E;\n"
    " fma.rn.f64 %d4, %d4, %d3, 0d3FB1111111111111;\n"
    " fma.rn.f64 %d4, %d4, %d3, 0d3FB3B13B13B13B14;\n"
    " fma.rn.f64 %d4, %d4, %d3, 0d3FB745D1745D1746;\n"
    " fma.rn.f64 %d4, %d4, %d3, 0d3FBC71C71C71C71C;\n"
    " fma.rn.f64 %d4, %d4, %d3, 0d3FC2492492492492;\n"
    " fma.rn.f64 %d4, %d4, %d3, 0d3FC999999999999A;\n"
    " fma.rn.f64 %d4, %d4, %d3, 0d3FD5555555555555;\n"
    " fma.rn.f64 %d4, %d4, %d3, 0d3FF0000000000000;\n"
    " mul.rn.f64 %d2, %d2, 0d4000000000000000; mul.rn.f64 %d4, %d2, %d4;\n"
    " cvt.rn.f64.s32 %d5, %e; fma.rn.f64 %d4, %d5, 0d3FE62E42FEFA39EF, %d4;\n"
    " cvt.rn.f32.f64 %f0, %d4;\n"
    " rem.u64 %a12, %a11, %a7; shl.b64 %a12, %a12, 2;\n"
    " add.u64 %a13, %a3, %a12; ld.global.f32 %f1, [%a13];\n"
    " add.u64 %a13, %a4, %a12; ld.global.f32 %f2, [%a13];\n"
    " sub.rn.f32 %f0, %f0, %f1; mul.rn.f32 %f0, %f0, %f2;\n"
    " max.f32 %f0, %f0, 0fC1200000; min.f32 %f0, %f0, 0f41200000;\n"
    " cvt.rn.bf16.f32 %h, %f0; shl.b64 %a13, %a11, 1; add.u64 %a13, %a5, %a13;\n"
    " st.global.b16 [%a13], %h; add.u64 %a10, %a10, 1; add.u64 %a9, %a9, 4;\n"
    " setp.lt.u64 %p0, %a10, %a8; @%p0 bra DLane;\n"
    " add.u64 %a0, %a0, %a1; bra DGroup;\n"
    "}\n";

static const char dw_ptx_hash[] =
    ".visible .entry dw_stream_jagged_hash_mod("
    DW_SLICE(ids) DW_SLICE(offs) DW_SLICE(rows) DW_SLICE(out)
    ".param .s64 batch, .param .u64 seed, .param .u32 wide, .param .u64 fault"
    DW_GRID DW_GRID_GUARD DW_INDEX
    " ld.param.u64 %a2, [ids]; ld.param.u64 %a3, [offs]; ld.param.u64 %a4, [rows];\n"
    " ld.param.u64 %a5, [out]; ld.param.s64 %a6, [ids_n]; ld.param.s64 %a7, [out_n];\n"
    " min.s64 %a6, %a6, %a7; ld.param.s64 %a7, [offs_n]; sub.s64 %a7, %a7, 1;\n"
    " ld.param.s64 %a8, [batch]; ld.param.u64 %a9, [seed]; ld.param.u32 %r3, [wide];\n"
    " setp.ne.u32 %p3, %r3, 0;\n"
    "HLoop: setp.ge.s64 %p0, %a0, %a6; @%p0 ret;\n"
    " mov.u64 %a10, 0; mov.u64 %a11, %a7;\n"
    "HFind: setp.ge.u64 %p0, %a10, %a11; @%p0 bra HFound;\n"
    " add.u64 %a12, %a10, %a11; shr.u64 %a12, %a12, 1; add.u64 %a13, %a12, 1;\n"
    DW_GET_INDEX("%a14", "%a3", "%a13", "HIndex")
    " setp.le.u64 %p0, %a14, %a0; @%p0 mov.u64 %a10, %a13; @!%p0 mov.u64 %a11, %a12;\n"
    " bra HFind;\n"
    "HFound: div.u64 %a10, %a10, %a8; shl.b64 %a10, %a10, 3; add.u64 %a10, %a4, %a10;\n"
    " ld.global.u64 %a11, [%a10]; shl.b64 %a12, %a0, 3; add.u64 %a13, %a2, %a12;\n"
    " ld.global.u64 %a14, [%a13]; xor.b64 %a14, %a14, %a9;\n"
    " shr.u64 %a15, %a14, 33; xor.b64 %a14, %a14, %a15; mul.lo.u64 %a14, %a14, 0xff51afd7ed558ccd;\n"
    " shr.u64 %a15, %a14, 33; xor.b64 %a14, %a14, %a15; mul.lo.u64 %a14, %a14, 0xc4ceb9fe1a85ec53;\n"
    " shr.u64 %a15, %a14, 33; xor.b64 %a14, %a14, %a15; rem.u64 %a14, %a14, %a11;\n"
    " add.u64 %a13, %a5, %a12; st.global.u64 [%a13], %a14;\n"
    " add.u64 %a0, %a0, %a1; bra HLoop;\n"
    "}\n";

static const char dw_ptx_uhm[] =
    ".visible .entry dw_stream_uhm_trunc_pad("
    DW_SLICE(offs) DW_SLICE(ids) DW_SLICE(out) ".param .s64 maxlen, .param .u64 fault"
    DW_GRID DW_GRID_GUARD DW_INDEX
    " ld.param.u64 %a2, [offs]; ld.param.u64 %a3, [ids]; ld.param.u64 %a4, [out];\n"
    " ld.param.s64 %a5, [out_n]; ld.param.s64 %a6, [maxlen];\n"
    "ULoop: setp.ge.s64 %p0, %a0, %a5; @%p0 ret;\n"
    " div.u64 %a7, %a0, %a6; mul.lo.u64 %a8, %a7, %a6; sub.u64 %a8, %a0, %a8;\n"
    " shl.b64 %a7, %a7, 3; add.u64 %a7, %a2, %a7;\n"
    " ld.global.u64 %a9, [%a7]; ld.global.u64 %a10, [%a7+8];\n"
    " sub.u64 %a11, %a10, %a9; min.u64 %a11, %a11, %a6;\n"
    " setp.lt.u64 %p0, %a8, %a11; sub.u64 %a12, %a10, %a11; add.u64 %a12, %a12, %a8;\n"
    " shl.b64 %a12, %a12, 3; add.u64 %a12, %a3, %a12;\n"
    " mov.u64 %a13, 0; @%p0 ld.global.u64 %a13, [%a12];\n"
    " shl.b64 %a14, %a0, 3; add.u64 %a14, %a4, %a14; st.global.u64 [%a14], %a13;\n"
    " add.u64 %a0, %a0, %a1; bra ULoop;\n"
    "}\n";

#undef DW_GET_INDEX
#undef DW_GRID_GUARD
#undef DW_INDEX
#undef DW_GRID
#undef DW_SLICE
#endif
