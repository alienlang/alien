#ifndef ALIEN_ML_RT_CUDA_BF16_GEMV_H
#define ALIEN_ML_RT_CUDA_BF16_GEMV_H

/* Appended to the xform module so it shares its warmup, teardown and graph lifetime.
 * The mode is CTA-uniform. Separate PTX scopes let the allocator reuse registers.
 * GEMV: x, w, y; n, k, m. Norm: x, residual, w, y, sum; d, eps, 1/d.
 * SwiGLU: gate, up, y; f, ld. All addresses are byte addresses. */
enum {
    XF_FAST_GEMV_VEC = 0, XF_FAST_GEMV_SCALAR = 1, XF_FAST_GEMV_MMA = 2,
    XF_FAST_NORM_F32 = 3, XF_FAST_NORM_BF16 = 4, XF_FAST_SWIGLU = 5, XF_FAST_GEMV_MMA_VEC = 6
};

#define XF_FAST_SHFL_ADD(R, T, MASK) \
    "  shfl.sync.bfly.b32 " T ", " R ", " MASK ", 31, -1; add.f32 " R ", " R ", " T ";\n"
#define XF_FAST_WARP_SUM(R, T) \
    XF_FAST_SHFL_ADD(R, T, "16") XF_FAST_SHFL_ADD(R, T, "8") XF_FAST_SHFL_ADD(R, T, "4") \
    XF_FAST_SHFL_ADD(R, T, "2") XF_FAST_SHFL_ADD(R, T, "1")

/* Unpack both BF16s exactly. Keeping the even/odd chains independent hides FMA latency. */
#define XF_GEMV_FMA(I, E, O) \
    "  shl.b32 %a, %x" I ", 16; shl.b32 %b, %w" I ", 16; fma.rn.f32 " E ", %a, %b, " E ";\n" \
    "  and.b32 %a, %x" I ", 0xffff0000; and.b32 %b, %w" I ", 0xffff0000; fma.rn.f32 " O ", %a, %b, " O ";\n"

/* Single-row fast path: four output columns per CTA, one warp per column. K is
 * split across lanes in 16-byte stripes. Odd or unaligned rows use scalar loads. */
#define XF_FAST_GEMV_PTX \
    "{\n" \
    "  .reg .pred %p, %scalar; .reg .b16 %hx, %hw; .reg .b32 %a, %b;\n" \
    "  .reg .u32 %n, %k, %col, %row, %lane, %i, %x<4>, %w<4>;\n" \
    "  .reg .u64 %rx, %rw, %ry, %off, %xp, %wp; .reg .f32 %s<4>, %t;\n" \
    "  ld.param.u32 %n, [fast_a]; ld.param.u32 %k, [fast_b];\n" \
    "  mov.u32 %col, %ctaid.x; shl.b32 %col, %col, 2; mov.u32 %i, %tid.x; shr.u32 %i, %i, 5; add.u32 %col, %col, %i;\n" \
    "  setp.ge.u32 %p, %col, %n; @%p ret; mov.u32 %row, %ctaid.y;\n" \
    "  ld.param.u64 %rx, [fast_p0]; ld.param.u64 %rw, [fast_p1]; ld.param.u64 %ry, [fast_p2];\n" \
    "  mul.wide.u32 %off, %row, %k; shl.b64 %off, %off, 1; add.u64 %rx, %rx, %off;\n" \
    "  mul.wide.u32 %off, %col, %k; shl.b64 %off, %off, 1; add.u64 %rw, %rw, %off;\n" \
    "  mov.u32 %lane, %laneid; setp.eq.u32 %scalar, %mode, 1;\n" \
    "  mov.f32 %s0, 0f00000000; mov.f32 %s1, %s0; mov.f32 %s2, %s0; mov.f32 %s3, %s0;\n" \
    "  @%scalar bra.uni FAST_GEMV_SCALAR; shl.b32 %i, %lane, 3;\n" \
    "FAST_GEMV_VEC_LOOP:\n" \
    "  setp.ge.u32 %p, %i, %k; @%p bra FAST_GEMV_MERGE;\n" \
    "  mul.wide.u32 %off, %i, 2; add.u64 %xp, %rx, %off; add.u64 %wp, %rw, %off;\n" \
    "  ld.global.v4.u32 {%x0,%x1,%x2,%x3}, [%xp]; ld.global.cs.v4.u32 {%w0,%w1,%w2,%w3}, [%wp];\n" \
    XF_GEMV_FMA("0", "%s0", "%s1") XF_GEMV_FMA("1", "%s2", "%s3") \
    XF_GEMV_FMA("2", "%s0", "%s1") XF_GEMV_FMA("3", "%s2", "%s3") \
    "  add.u32 %i, %i, 256; bra FAST_GEMV_VEC_LOOP;\n" \
    "FAST_GEMV_SCALAR: mov.u32 %i, %lane;\n" \
    "FAST_GEMV_SCALAR_LOOP:\n" \
    "  setp.ge.u32 %p, %i, %k; @%p bra FAST_GEMV_MERGE;\n" \
    "  mul.wide.u32 %off, %i, 2; add.u64 %xp, %rx, %off; add.u64 %wp, %rw, %off;\n" \
    "  ld.global.b16 %hx, [%xp]; ld.global.b16 %hw, [%wp];\n" \
    "  cvt.u32.u16 %a, %hx; cvt.u32.u16 %b, %hw; shl.b32 %a, %a, 16; shl.b32 %b, %b, 16;\n" \
    "  fma.rn.f32 %s0, %a, %b, %s0; add.u32 %i, %i, 32; bra FAST_GEMV_SCALAR_LOOP;\n" \
    "FAST_GEMV_MERGE:\n" \
    "  add.f32 %s0, %s0, %s1; add.f32 %s2, %s2, %s3; add.f32 %s0, %s0, %s2;\n" \
    XF_FAST_WARP_SUM("%s0", "%t") \
    "  setp.ne.u32 %p, %lane, 0; @%p ret;\n" \
    "  mul.wide.u32 %off, %row, %n; cvt.u64.u32 %xp, %col; add.u64 %off, %off, %xp;\n" \
    "  shl.b64 %off, %off, 1; add.u64 %ry, %ry, %off; cvt.rn.bf16.f32 %hx, %s0; st.global.b16 [%ry], %hx; ret;\n" \
    "}\n"

#define XF_MMA_DOT(D, A, B, C, E, X, Y) \
    "  mma.sync.aligned.m16n8k16.row.col.f32.bf16.bf16.f32 " D ", {" A "," B "," C "," E "}, {" X "," Y "}, " D ";\n"
#define XF_GEMV_MMA_STORE(COL, ROW, VALUE) \
    "  setp.lt.u32 %pc, " COL ", %n; setp.lt.u32 %pr, " ROW ", %m; and.pred %p, %pc, %pr;\n" \
    "  mul.wide.u32 %off, " ROW ", %n; cvt.u64.u32 %ptr, " COL "; add.u64 %off, %off, %ptr;\n" \
    "  shl.b64 %off, %off, 1; add.u64 %ptr, %out, %off; cvt.rn.bf16.f32 %h, " VALUE "; @%p st.global.b16 [%ptr], %h;\n"

/* A warp stages 32 columns of W (two 8-row tiles) and X (one 8-row tile).
 * XOR each row's sector by (row/2)%4 to distribute 16-byte vectors over all bank groups.
 * For K steps 0 and 16, read the corresponding two sectors into MMA fragments. */
#define XF_MMA_STAGE(PRED, BASE, SM_OFF) \
    "  mov.b32 %va, 0; mov.b32 %vb, 0; mov.b32 %vc, 0; mov.b32 %vd, 0;\n" \
    "  add.u64 %ptr, " BASE ", %off; @" PRED " ld.global.v4.u32 {%va,%vb,%vc,%vd}, [%ptr];\n" \
    "  st.shared.v4.b32 [%store" SM_OFF "], {%va,%vb,%vc,%vd};\n"
#define XF_MMA_LDMATRIX(OFF) \
    "  add.u32 %addr, %ld_a, " OFF "; ldmatrix.sync.aligned.m8n8.x4.shared.b16 {%a0,%a1,%a2,%a3}, [%addr];\n" \
    "  add.u32 %addr, %ld_b, " OFF "; ldmatrix.sync.aligned.m8n8.x2.shared.b16 {%b0,%b1}, [%addr];\n" \
    XF_MMA_DOT("{%s0,%s1,%s2,%s3}", "%a0", "%a1", "%a2", "%a3", "%b0", "%b1")
#define XF_MMA_VEC_LOOP \
    "FAST_MMA_VEC: {\n" \
    "  .reg .u32 %load_col, %gmod, %sec, %store, %ld_a, %ld_b, %addr, %ld_row, %ld_group;\n" \
    "  .reg .b32 %va, %vb, %vc, %vd;\n" \
    "  shl.b32 %i, %warp, 5; shl.b32 %load_col, %j, 2; shr.u32 %gmod, %g, 1;\n" \
    "  shr.u32 %sec, %j, 1; xor.b32 %sec, %sec, %gmod; shl.b32 %sec, %sec, 4;\n" \
    "  mad.lo.u32 %store, %g, 64, %sm; add.u32 %store, %store, %sec;\n" \
    "  and.b32 %ld_row, %lane, 7; shr.u32 %gmod, %ld_row, 1; shr.u32 %ld_group, %lane, 3;\n" \
    "  shr.u32 %sec, %ld_group, 1; xor.b32 %sec, %sec, %gmod; shl.b32 %sec, %sec, 4;\n" \
    "  mad.lo.u32 %ld_a, %ld_row, 64, %sm; add.u32 %ld_a, %ld_a, %sec;\n" \
    "  and.b32 %addr, %ld_group, 1; mad.lo.u32 %ld_a, %addr, 512, %ld_a;\n" \
    "  xor.b32 %sec, %ld_group, %gmod; shl.b32 %sec, %sec, 4;\n" \
    "  mad.lo.u32 %ld_b, %ld_row, 64, %sm; add.u32 %ld_b, %ld_b, %sec; add.u32 %ld_b, %ld_b, 1024;\n" \
    "FAST_MMA_VEC_LOOP:\n" \
    "  setp.ge.u32 %p, %i, %k; @%p bra.uni FAST_MMA_MERGE;\n" \
    "  add.u32 %smoff, %i, %load_col; mul.wide.u32 %off, %smoff, 2;\n" \
    XF_MMA_STAGE("%q0", "%w0", "") XF_MMA_STAGE("%q1", "%w1", "+512") XF_MMA_STAGE("%qx", "%xrow", "+1024") \
    "  bar.warp.sync -1;\n" \
    XF_MMA_LDMATRIX("0") \
    "  xor.b32 %ld_a, %ld_a, 32; xor.b32 %ld_b, %ld_b, 32;\n" \
    XF_MMA_LDMATRIX("0") \
    "  xor.b32 %ld_a, %ld_a, 32; xor.b32 %ld_b, %ld_b, 32;\n" \
    "  bar.warp.sync -1; add.u32 %i, %i, 128; bra.uni FAST_MMA_VEC_LOOP;\n" \
    "}\n"

/* Four independent K-stripes of the same W[16,K] X[M,K]^T tile. The four
 * partials are reduced in shared memory, avoiding both atomics and workspace.
 * K is divisible by 16; aligned K divisible by 32 uses 128-bit global loads. */
#define XF_FAST_MMA_PTX \
    "FAST_MMA: {\n" \
    "  .reg .pred %p, %pc, %pr, %q0, %q1, %qx; .reg .b16 %h; .reg .b32 %b0, %b1, %a<4>;\n" \
    "  .reg .u32 %n, %k, %m, %t, %warp, %lane, %g, %j, %i, %c0, %c1, %r0, %r1, %sm, %smoff;\n" \
    "  .reg .u64 %x, %w, %out, %xrow, %w0, %w1, %off, %ptr; .reg .f32 %s<4>, %v<4>;\n" \
    "  ld.param.u64 %x, [fast_p0]; ld.param.u64 %w, [fast_p1]; ld.param.u64 %out, [fast_p2];\n" \
    "  ld.param.u32 %n, [fast_a]; ld.param.u32 %k, [fast_b]; ld.param.u32 %m, [fast_c];\n" \
    "  mov.u32 %t, %tid.x; shr.u32 %warp, %t, 5; mov.u32 %lane, %laneid; shr.u32 %g, %lane, 2; and.b32 %j, %lane, 3;\n" \
    "  mov.u32 %c0, %ctaid.x; shl.b32 %c0, %c0, 4; add.u32 %c0, %c0, %g; add.u32 %c1, %c0, 8;\n" \
    "  setp.lt.u32 %q0, %c0, %n; setp.lt.u32 %q1, %c1, %n; setp.lt.u32 %qx, %g, %m;\n" \
    "  mul.wide.u32 %off, %c0, %k; shl.b64 %off, %off, 1; add.u64 %w0, %w, %off;\n" \
    "  mul.wide.u32 %off, %c1, %k; shl.b64 %off, %off, 1; add.u64 %w1, %w, %off;\n" \
    "  mul.wide.u32 %off, %g, %k; shl.b64 %off, %off, 1; add.u64 %xrow, %x, %off;\n" \
    "  mov.u32 %sm, fast_shared; mad.lo.u32 %sm, %warp, 1536, %sm;\n" \
    "  shl.b32 %i, %warp, 4; shl.b32 %j, %j, 1;\n" \
    "  mov.f32 %s0, 0f00000000; mov.f32 %s1, %s0; mov.f32 %s2, %s0; mov.f32 %s3, %s0;\n" \
    "  setp.eq.u32 %p, %mode, 6; @%p bra.uni FAST_MMA_VEC;\n" \
    "  mov.b32 %a0, 0; mov.b32 %a1, 0; mov.b32 %a2, 0; mov.b32 %a3, 0; mov.b32 %b0, 0; mov.b32 %b1, 0;\n" \
    "FAST_MMA_LOOP:\n" \
    "  setp.ge.u32 %p, %i, %k; @%p bra.uni FAST_MMA_MERGE;\n" \
    "  add.u32 %smoff, %i, %j; mul.wide.u32 %off, %smoff, 2;\n" \
    "  add.u64 %ptr, %w0, %off; @%q0 ld.global.nc.b32 %a0, [%ptr]; @%q0 ld.global.nc.b32 %a2, [%ptr+16];\n" \
    "  add.u64 %ptr, %w1, %off; @%q1 ld.global.nc.b32 %a1, [%ptr]; @%q1 ld.global.nc.b32 %a3, [%ptr+16];\n" \
    "  add.u64 %ptr, %xrow, %off; @%qx ld.global.nc.b32 %b0, [%ptr]; @%qx ld.global.nc.b32 %b1, [%ptr+16];\n" \
    XF_MMA_DOT("{%s0,%s1,%s2,%s3}", "%a0", "%a1", "%a2", "%a3", "%b0", "%b1") \
    "  add.u32 %i, %i, 64; bra.uni FAST_MMA_LOOP;\n" \
    XF_MMA_VEC_LOOP \
    "FAST_MMA_MERGE:\n" \
    "  shl.b32 %smoff, %lane, 4; add.u32 %sm, %sm, %smoff;\n" \
    "  st.shared.v4.f32 [%sm], {%s0,%s1,%s2,%s3}; bar.sync 0;\n" \
    "  setp.ne.u32 %p, %warp, 0; @%p ret;\n" \
    "  mov.u32 %i, 1536;\n" \
    "FAST_MMA_ADD:\n" \
    "  add.u32 %smoff, %sm, %i; ld.shared.v4.f32 {%v0,%v1,%v2,%v3}, [%smoff];\n" \
    "  add.f32 %s0, %s0, %v0; add.f32 %s1, %s1, %v1; add.f32 %s2, %s2, %v2; add.f32 %s3, %s3, %v3;\n" \
    "  add.u32 %i, %i, 1536; setp.lt.u32 %p, %i, 6144; @%p bra.uni FAST_MMA_ADD;\n" \
    "  mov.u32 %r0, %j; add.u32 %r1, %r0, 1;\n" \
    XF_GEMV_MMA_STORE("%c0", "%r0", "%s0") XF_GEMV_MMA_STORE("%c0", "%r1", "%s1") \
    XF_GEMV_MMA_STORE("%c1", "%r0", "%s2") XF_GEMV_MMA_STORE("%c1", "%r1", "%s3") \
    "  ret;\n}\n"

#define XF_FAST_BF_UNPACK(V, I, J) \
    "  shl.b32 %" V I ", %" V J ", 16; and.b32 %" V J ", %" V J ", 0xffff0000;\n"
#define XF_FAST_BF_UNPACK_ALL(V) \
    XF_FAST_BF_UNPACK(V, "4", "0") XF_FAST_BF_UNPACK(V, "5", "1") \
    XF_FAST_BF_UNPACK(V, "6", "2") XF_FAST_BF_UNPACK(V, "7", "3")
#define XF_FAST_PACK(V) \
    "  cvt.rn.bf16x2.f32 %" V "0, %" V "0, %" V "4; cvt.rn.bf16x2.f32 %" V "1, %" V "1, %" V "5;\n" \
    "  cvt.rn.bf16x2.f32 %" V "2, %" V "2, %" V "6; cvt.rn.bf16x2.f32 %" V "3, %" V "3, %" V "7;\n"
#define XF_FAST_VEC(V) "{%" V "0,%" V "1,%" V "2,%" V "3}"
#define XF_NORM_SQ(I) \
    "  add.f32 %x" I ", %x" I ", %r" I "; fma.rn.f32 %ss, %x" I ", %x" I ", %ss;\n"
#define XF_NORM_MUL(I) "  mul.f32 %x" I ", %x" I ", %inv; mul.f32 %x" I ", %x" I ", %w" I ";\n"
#define XF_NORM_UNROLL4(F) F("0") F("1") F("2") F("3")
#define XF_NORM_UNROLL8(F) F("4") F("0") F("5") F("1") F("6") F("2") F("7") F("3")

/* One CTA per row, one vector per thread. Prefetch weights before reducing.
 * Keep the unrounded x+r in registers, just like the generic XFORM norm. */
#define XF_FAST_NORM_PTX \
    "FAST_NORM: {\n" \
    "  .reg .pred %p, %in, %bf, %first, %has_sum, %do_sum;\n" \
    "  .reg .u32 %t, %row, %width, %lane, %warp, %nw, %sm, %u;\n" \
    "  .reg .u64 %xp, %rp, %wp, %yp, %sp, %off, %co;\n" \
    "  .reg .b32 %x<8>, %r<8>, %w<8>; .reg .f32 %ss, %temp, %eps, %inv, %invd;\n" \
    "  ld.param.u64 %xp, [fast_p0]; ld.param.u64 %rp, [fast_p1]; ld.param.u64 %wp, [fast_p2];\n" \
    "  ld.param.u64 %yp, [fast_p3]; ld.param.u64 %sp, [fast_p4];\n" \
    "  ld.param.u32 %width, [fast_a]; ld.param.f32 %eps, [fast_eps]; ld.param.f32 %invd, [fast_scale];\n" \
    "  mov.u32 %t, %tid.x; mov.u32 %row, %ctaid.x; setp.lt.u32 %in, %t, %width;\n" \
    "  setp.eq.u32 %bf, %mode, 4; setp.ne.u64 %has_sum, %sp, 0; and.pred %do_sum, %in, %has_sum;\n" \
    "  mul.wide.u32 %off, %row, %width; cvt.u64.u32 %co, %t; add.u64 %off, %off, %co;\n" \
    "  shl.b64 %off, %off, 4; shl.b64 %co, %co, 4;\n" \
    "  add.u64 %xp, %xp, %off; add.u64 %rp, %rp, %off; add.u64 %wp, %wp, %co;\n" \
    "  add.u64 %yp, %yp, %off; add.u64 %sp, %sp, %off;\n" \
    "  mov.f32 %ss, 0f00000000; @!%in bra FAST_NORM_REDUCE;\n" \
    "  ld.global.v4.u32 " XF_FAST_VEC("x") ", [%xp]; ld.global.v4.u32 " XF_FAST_VEC("r") ", [%rp];\n" \
    "  ld.global.v4.u32 " XF_FAST_VEC("w") ", [%wp]; @%bf bra FAST_NORM_BF_ADD;\n" \
    XF_NORM_UNROLL4(XF_NORM_SQ) \
    "  @%do_sum st.global.v4.u32 [%sp], " XF_FAST_VEC("x") "; bra FAST_NORM_REDUCE;\n" \
    "FAST_NORM_BF_ADD:\n" \
    XF_FAST_BF_UNPACK_ALL("x") XF_FAST_BF_UNPACK_ALL("r") XF_FAST_BF_UNPACK_ALL("w") \
    XF_NORM_UNROLL8(XF_NORM_SQ) \
    "  @!%do_sum bra FAST_NORM_REDUCE;\n" \
    "  cvt.rn.bf16x2.f32 %r0, %x0, %x4; cvt.rn.bf16x2.f32 %r1, %x1, %x5;\n" \
    "  cvt.rn.bf16x2.f32 %r2, %x2, %x6; cvt.rn.bf16x2.f32 %r3, %x3, %x7;\n" \
    "  st.global.v4.u32 [%sp], " XF_FAST_VEC("r") ";\n" \
    "FAST_NORM_REDUCE:\n" \
    XF_FAST_WARP_SUM("%ss", "%temp") \
    "  mov.u32 %nw, %ntid.x; shr.u32 %nw, %nw, 5; setp.eq.u32 %p, %nw, 1; @%p bra.uni FAST_NORM_OUT;\n" \
    "  mov.u32 %lane, %laneid; shr.u32 %warp, %t, 5; mov.u32 %sm, fast_shared;\n" \
    "  mad.lo.u32 %u, %warp, 4, %sm; setp.eq.u32 %first, %lane, 0; @%first st.shared.f32 [%u], %ss;\n" \
    "  bar.sync 0; mad.lo.u32 %u, %lane, 4, %sm; setp.lt.u32 %p, %lane, %nw;\n" \
    "  mov.f32 %ss, 0f00000000; @%p ld.shared.f32 %ss, [%u];\n" \
    XF_FAST_WARP_SUM("%ss", "%temp") \
    "FAST_NORM_OUT:\n" \
    "  @!%in ret; mul.f32 %ss, %ss, %invd; add.f32 %ss, %ss, %eps; rsqrt.approx.f32 %inv, %ss;\n" \
    "  @%bf bra FAST_NORM_BF_OUT;\n" \
    XF_NORM_UNROLL4(XF_NORM_MUL) \
    "  st.global.v4.u32 [%yp], " XF_FAST_VEC("x") "; ret;\n" \
    "FAST_NORM_BF_OUT:\n" \
    XF_NORM_UNROLL8(XF_NORM_MUL) XF_FAST_PACK("x") \
    "  st.global.v4.u32 [%yp], " XF_FAST_VEC("x") "; ret;\n" \
    "}\n"

/* Evaluate exp(-abs(g)) to keep the reciprocal denominator in [1,2]. */
#define XF_SWI_ELEM(I) \
    "  abs.f32 %ex, %x" I "; mul.f32 %ex, %ex, 0fBFB8AA3B; ex2.approx.f32 %ex, %ex;\n" \
    "  setp.le.f32 %over, %x" I ", 0fC2B20000; @%over mov.f32 %ex, 0f00000000;\n" \
    "  add.f32 %de, %ex, 0f3F800000; rcp.approx.f32 %de, %de;\n" \
    "  setp.lt.f32 %neg, %x" I ", 0f00000000; @%neg mul.f32 %x" I ", %x" I ", %ex;\n" \
    "  mul.f32 %x" I ", %x" I ", %de; mul.f32 %x" I ", %x" I ", %u" I ";\n"
#define XF_FAST_SWI_PTX \
    "FAST_SWI: {\n" \
    "  .reg .pred %p, %neg, %over; .reg .u32 %row, %f, %ld, %col, %t; .reg .u64 %gp, %up, %yp, %off, %co;\n" \
    "  .reg .b32 %x<8>, %u<8>; .reg .f32 %ex, %de;\n" \
    "  ld.param.u64 %gp, [fast_p0]; ld.param.u64 %up, [fast_p1]; ld.param.u64 %yp, [fast_p2];\n" \
    "  ld.param.u32 %f, [fast_a]; ld.param.u32 %ld, [fast_b]; ld.param.u32 %t, [fast_c];\n" \
    "  mov.u32 %row, %ctaid.x; div.u32 %col, %row, %t; mul.lo.u32 %t, %col, %t; sub.u32 %row, %row, %t;\n" \
    "  shl.b32 %row, %row, 7; mov.u32 %t, %tid.x; add.u32 %row, %row, %t;\n" \
    "  setp.ge.u32 %p, %row, %f; @%p ret;\n" \
    "  cvt.u64.u32 %co, %row; mul.wide.u32 %off, %col, %ld; add.u64 %off, %off, %co; shl.b64 %off, %off, 4;\n" \
    "  add.u64 %gp, %gp, %off; add.u64 %up, %up, %off;\n" \
    "  mul.wide.u32 %off, %col, %f; add.u64 %off, %off, %co; shl.b64 %off, %off, 4; add.u64 %yp, %yp, %off;\n" \
    "  ld.global.v4.u32 " XF_FAST_VEC("x") ", [%gp]; ld.global.v4.u32 " XF_FAST_VEC("u") ", [%up];\n" \
    XF_FAST_BF_UNPACK_ALL("x") XF_FAST_BF_UNPACK_ALL("u") XF_NORM_UNROLL8(XF_SWI_ELEM) XF_FAST_PACK("x") \
    "  st.global.v4.u32 [%yp], " XF_FAST_VEC("x") "; ret;\n" \
    "}\n"

#define XF_FAST_PTX \
    ".visible .entry alien_xf_fast(\n" \
    "  .param .u64 fast_p0, .param .u64 fast_p1, .param .u64 fast_p2, .param .u64 fast_p3, .param .u64 fast_p4,\n" \
    "  .param .u32 fast_a, .param .u32 fast_b, .param .u32 fast_c,\n" \
    "  .param .f32 fast_eps, .param .f32 fast_scale, .param .u32 fast_mode\n" \
    ")\n.maxntid 1024, 1, 1\n.maxnreg 40\n{\n" \
    "  .shared .align 64 .b8 fast_shared[6144]; .reg .u32 %mode; .reg .pred %test, %is_mma;\n" \
    "  ld.param.u32 %mode, [fast_mode];\n" \
    "  setp.eq.u32 %test, %mode, 2; setp.eq.u32 %is_mma, %mode, 6; or.pred %test, %test, %is_mma;\n" \
    "  @%test bra.uni FAST_MMA;\n" \
    "  setp.eq.u32 %test, %mode, 5; @%test bra.uni FAST_SWI;\n" \
    "  setp.ge.u32 %test, %mode, 3; @%test bra.uni FAST_NORM;\n" \
    XF_FAST_GEMV_PTX XF_FAST_MMA_PTX XF_FAST_NORM_PTX XF_FAST_SWI_PTX \
    "}\n"

#endif /* ALIEN_ML_RT_CUDA_BF16_GEMV_H */
