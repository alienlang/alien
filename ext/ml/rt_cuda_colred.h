/* CR5-W1: deterministic block-tiled CUDA column reduction.
 *
 * Sums axis 1 of a contiguous [outer, alen, inner] tensor into [outer, inner] (axis 0 of an
 * [M, N] matrix when outer == 1): the bias and LayerNorm parameter gradients of every training
 * step. The generated per-output kernels (cuda_op_reduce_sum_* in lib/ml/cuda_ops.aln) give
 * each output column one thread (or one block reading a single strided column) that walks all
 * alen rows serially, so a [16648, 256] reduction keeps one SM busy for milliseconds.
 *
 * The alien_colred_* kernels run 32 x 8 thread blocks: the 32 lanes of a warp read 32 adjacent
 * columns of one row (one coalesced 128/256-byte transaction), the 8 warps take interleaved
 * rows, and grid.y splits the rows into `split` contiguous chunks so every SM streams memory.
 * Each thread keeps four independent accumulators over a fixed row order, the block combines
 * its 8 row lanes in a fixed tree, and when split > 1 a second launch of the same kernel sums
 * the [outer, split, inner] partial buffer in a fixed order as well. No atomics: the result is
 * a pure function of the shape, so eager runs, captures and every CUDA Graph replay agree bit
 * for bit. The geometry depends only on the shape (never on the device's SM count or on
 * allocation pressure: a reduction whose partial buffer cannot be obtained fails instead of
 * switching to another summation order).
 *
 * Accumulator type: the generated warp and block sums and every f64 sum accumulate in their
 * dtype, and so do alien_colred_{f32,f64}. The generic f32 sum (cuda_op_reduce_sum_f32, tagged
 * RT_COLRED_ACC64) widens every element to f64 and rounds once at its store, matching the pure
 * f32 sum; alien_colred_w32* do the same (exact widening loads, f64 lanes, trees and partials,
 * one cvt.rn.f32.f64 at the final store), so rerouting it never loses binary32 accuracy.
 * cuda_op_reduce_wide_sum_f32 (a full reduction to one f32, launched with inner == 1) is never
 * rerouted: it has no columns to tile and already runs one 128-lane f64 tree.
 *
 * Numerical contract (relative to the generated kernel the launch named):
 *  - a finite tiled result is returned as is: the sum of the same values in a fixed pairwise
 *    order, so it can differ from the generated order by rounding only, and is finite only if
 *    every input is finite;
 *  - a non-finite tiled result (an Inf or NaN input, an intermediate overflow, or for ACC64 an
 *    f64 sum beyond the binary32 range) is recomputed by the finishing thread in the generated
 *    kernel's own order and accumulator type (sequential f64 from +0, rounded once, for the
 *    generic f32 kernel; sequential from +0 for the generic f64 kernel; the 32- or 128-lane
 *    strided partials and the warp-shuffle or shared-memory tree of the warp and block
 *    kernels), so it is bit-identical to the generated kernel. A finite exact sum therefore
 *    never turns into NaN or Inf through reassociation; only where the generated order itself
 *    overflows on finite data can the tiled result be the finite, more accurate sum instead
 *    (never for ACC64, whose f64 partial sums of binary32 data cannot overflow);
 *  - an exact zero has the generated kernel's sign: the generic kernel starts at +0 (so -0
 *    inputs sum to +0), the warp and block kernels start at their first element (so a column of
 *    -0 sums to -0, which the tiled kernel reproduces by accumulating from -0).
 *
 * rt_kernel_load tags a kernel for rerouting only when its PTX is byte-for-byte one of the
 * generated sum kernels (SHA-256 of everything after the emitter's fixed .version/.target
 * header, see RT_COLRED_TRUSTED) with the generated block shape and no alias declarations:
 * a user kernel that merely shares a name always runs as loaded. rt_kernel_launch then reroutes
 * a launch only when its arguments prove the generated kernel would compute exactly this
 * reduction (see rt_colred_try_route). ALIEN_ML_COLRED=0 at kernel load disables the rerouting.
 */
#ifndef ALIEN_ML_RT_CUDA_COLRED_H
#define ALIEN_ML_RT_CUDA_COLRED_H

/* One kernel per (input, accumulator, output) type triple. Parameters (all u64): in, out, alen,
 * inner, rows per block, src, salen, mode. Block (32, 8, 1); grid (ceil(inner / 32), split,
 * outer). Block (bx, by, bz) sums rows [by * rpb, min(alen, (by + 1) * rpb)) of columns
 * bx * 32 + [0, 32) of outer slice bz and stores out[(bz * split + by) * inner + col]. The
 * accumulators start at -0 when mode & 8, else at +0 (an empty row range stores that
 * identity). When mode & 7 names a fixup order (RT_COLRED_FIX_*) and the stored sum is not
 * finite, the storing thread instead recomputes the column of the original [outer, salen,
 * inner] tensor src in that order. Inputs (LDI), src elements (LDS) and the result (STO,
 * checked by FIN after any narrowing) may be f32 around an f64 accumulator TA, whose element
 * shift ES_ACC sizes the shared tile (SMEM, row offsets O1..O7); ES_IN, ES_OUT and ES_SRC are
 * the element shifts of in, out and src, and STEP_SH is ES_IN + 3 (8 rows per step). */
#define RT_COLRED_PTX_KERNEL(NAME, REGX, ES_IN, STEP_SH, ES_OUT, ES_SRC, LDI, LDS, STO, FIN, TA, ES_ACC, \
                             ZERO, NZERO, SMEM, O1, O2, O3, O4, O5, O6, O7) \
    ".visible .entry " NAME "(\n" \
    "  .param .u64 p_in, .param .u64 p_out, .param .u64 p_alen, .param .u64 p_inner, .param .u64 p_rpb,\n" \
    "  .param .u64 p_src, .param .u64 p_salen, .param .u64 p_mode\n" \
    ") {\n" \
    "  .shared .align 8 .b8 smem[" SMEM "];\n" \
    "  .reg .pred %p<6>; .reg .u32 %r<16>; .reg .u64 %rd<29>; .reg ." TA " %f<14>;" REGX "\n" \
    "  ld.param.u64 %rd0, [p_in]; ld.param.u64 %rd1, [p_out]; ld.param.u64 %rd2, [p_alen];\n" \
    "  ld.param.u64 %rd3, [p_inner]; ld.param.u64 %rd4, [p_rpb]; ld.param.u64 %rd19, [p_mode];\n" \
    "  mov.u32 %r0, %tid.x; mov.u32 %r1, %tid.y; mov.u32 %r2, %ctaid.x;\n" \
    "  mov.u32 %r3, %ctaid.y; mov.u32 %r4, %ctaid.z; mov.u32 %r5, %nctaid.y;\n" \
    "  cvt.u64.u32 %rd5, %r2; shl.b64 %rd5, %rd5, 5; cvt.u64.u32 %rd6, %r0; add.u64 %rd5, %rd5, %rd6;\n" \
    "  setp.lt.u64 %p0, %rd5, %rd3;\n" \
    "  cvt.u64.u32 %rd7, %r3; mul.lo.u64 %rd8, %rd7, %rd4;\n" \
    "  add.u64 %rd9, %rd8, %rd4; min.u64 %rd9, %rd9, %rd2;\n" \
    "  cvt.u64.u32 %rd10, %r1; add.u64 %rd8, %rd8, %rd10;\n" \
    "  cvt.u64.u32 %rd11, %r4;\n" \
    "  mad.lo.u64 %rd12, %rd11, %rd2, %rd8; mad.lo.u64 %rd12, %rd12, %rd3, %rd5;\n" \
    "  shl.b64 %rd12, %rd12, " ES_IN "; add.u64 %rd12, %rd0, %rd12;\n" \
    "  shl.b64 %rd13, %rd3, " STEP_SH ";\n" \
    "  and.b64 %rd20, %rd19, 8; setp.ne.u64 %p3, %rd20, 0;\n" \
    "  selp." TA " %f0, " NZERO ", " ZERO ", %p3;\n" \
    "  mov." TA " %f1, %f0; mov." TA " %f2, %f0; mov." TA " %f3, %f0;\n" \
    "  @!%p0 bra L_RED;\n" \
    "  add.u64 %rd14, %rd8, 24;\n" \
    "L_U4:\n" \
    "  setp.ge.u64 %p1, %rd14, %rd9; @%p1 bra L_TAIL;\n" \
    "  add.u64 %rd15, %rd12, %rd13; add.u64 %rd16, %rd15, %rd13; add.u64 %rd17, %rd16, %rd13;\n" \
    "  " LDI("%f4", "%h0", "[%rd12]") " " LDI("%f5", "%h1", "[%rd15]") "\n" \
    "  " LDI("%f6", "%h0", "[%rd16]") " " LDI("%f7", "%h1", "[%rd17]") "\n" \
    "  add.rn." TA " %f0, %f0, %f4; add.rn." TA " %f1, %f1, %f5;\n" \
    "  add.rn." TA " %f2, %f2, %f6; add.rn." TA " %f3, %f3, %f7;\n" \
    "  add.u64 %rd12, %rd17, %rd13; add.u64 %rd14, %rd14, 32; bra L_U4;\n" \
    "L_TAIL:\n" \
    "  sub.u64 %rd8, %rd14, 24;\n" \
    "L_T1:\n" \
    "  setp.ge.u64 %p1, %rd8, %rd9; @%p1 bra L_RED;\n" \
    "  " LDI("%f4", "%h0", "[%rd12]") " add.rn." TA " %f0, %f0, %f4;\n" \
    "  add.u64 %rd12, %rd12, %rd13; add.u64 %rd8, %rd8, 8; bra L_T1;\n" \
    "L_RED:\n" \
    "  add.rn." TA " %f0, %f0, %f1; add.rn." TA " %f2, %f2, %f3; add.rn." TA " %f0, %f0, %f2;\n" \
    "  shl.b32 %r6, %r1, 5; add.u32 %r6, %r6, %r0; shl.b32 %r6, %r6, " ES_ACC ";\n" \
    "  mov.u32 %r7, smem; add.u32 %r7, %r7, %r6;\n" \
    "  st.shared." TA " [%r7], %f0;\n" \
    "  bar.sync 0;\n" \
    "  setp.ne.u32 %p2, %r1, 0; @%p2 bra L_END;\n" \
    "  @!%p0 bra L_END;\n" \
    "  ld.shared." TA " %f4, [%r7]; ld.shared." TA " %f5, [%r7+" O1 "];\n" \
    "  ld.shared." TA " %f6, [%r7+" O2 "]; ld.shared." TA " %f7, [%r7+" O3 "];\n" \
    "  ld.shared." TA " %f8, [%r7+" O4 "]; ld.shared." TA " %f9, [%r7+" O5 "];\n" \
    "  ld.shared." TA " %f10, [%r7+" O6 "]; ld.shared." TA " %f11, [%r7+" O7 "];\n" \
    "  add.rn." TA " %f4, %f4, %f5; add.rn." TA " %f6, %f6, %f7; add.rn." TA " %f4, %f4, %f6;\n" \
    "  add.rn." TA " %f8, %f8, %f9; add.rn." TA " %f10, %f10, %f11; add.rn." TA " %f8, %f8, %f10;\n" \
    "  add.rn." TA " %f4, %f4, %f8;\n" \
    "  cvt.u64.u32 %rd18, %r5; mad.lo.u64 %rd18, %rd11, %rd18, %rd7; mad.lo.u64 %rd18, %rd18, %rd3, %rd5;\n" \
    "  shl.b64 %rd18, %rd18, " ES_OUT "; add.u64 %rd18, %rd1, %rd18;\n" \
    "  and.b64 %rd20, %rd19, 7; setp.eq.u64 %p1, %rd20, 0; @%p1 bra L_ST;\n" \
    "  " FIN("%p1", "%f4") " @%p1 bra L_ST;\n" \
    "  ld.param.u64 %rd21, [p_src]; ld.param.u64 %rd22, [p_salen];\n" \
    "  mul.lo.u64 %rd23, %rd11, %rd22; mad.lo.u64 %rd23, %rd23, %rd3, %rd5;\n" \
    "  shl.b64 %rd23, %rd23, " ES_SRC "; add.u64 %rd21, %rd21, %rd23;\n" \
    "  shl.b64 %rd28, %rd3, " ES_SRC ";\n" \
    "  setp.ne.u64 %p1, %rd20, 1; @%p1 bra L_FT;\n" \
    "  mov." TA " %f4, " ZERO "; mov.u64 %rd24, 0;\n" \
    "L_FS:\n" \
    "  setp.ge.u64 %p1, %rd24, %rd22; @%p1 bra L_ST;\n" \
    "  " LDS("%f5", "%h0", "[%rd21]") " add.rn." TA " %f4, %f4, %f5;\n" \
    "  add.u64 %rd21, %rd21, %rd28; add.u64 %rd24, %rd24, 1; bra L_FS;\n" \
    "L_FT:\n" \
    "  setp.eq.u64 %p4, %rd20, 3; selp.u32 %r8, 25, 27, %p4;\n" \
    "  setp.eq.u64 %p4, %rd20, 2; selp.u32 %r9, 32, 128, %p4;\n" \
    "  setp.eq.u64 %p4, %rd20, 4; selp.u32 %r10, 96, 0, %p4;\n" \
    "  cvt.u64.u32 %rd25, %r9; mul.lo.u64 %rd26, %rd25, %rd28; mov.u32 %r11, 0;\n" \
    "L_FJ:\n" \
    "  brev.b32 %r12, %r11; shr.b32 %r12, %r12, %r8; and.b32 %r13, %r11, %r10; or.b32 %r12, %r12, %r13;\n" \
    "  cvt.u64.u32 %rd24, %r12; mad.lo.u64 %rd27, %rd24, %rd28, %rd21;\n" \
    "  " LDS("%f5", "%h0", "[%rd27]") " add.u64 %rd24, %rd24, %rd25;\n" \
    "L_FL:\n" \
    "  setp.ge.u64 %p1, %rd24, %rd22; @%p1 bra L_FC;\n" \
    "  add.u64 %rd27, %rd27, %rd26; " LDS("%f6", "%h1", "[%rd27]") " add.rn." TA " %f5, %f5, %f6;\n" \
    "  add.u64 %rd24, %rd24, %rd25; bra L_FL;\n" \
    "L_FC:\n" \
    "  and.b32 %r13, %r11, 1; setp.eq.u32 %p1, %r13, 0; @%p1 bra L_S0; add.rn." TA " %f5, %f7, %f5;\n" \
    "  and.b32 %r13, %r11, 2; setp.eq.u32 %p1, %r13, 0; @%p1 bra L_S1; add.rn." TA " %f5, %f8, %f5;\n" \
    "  and.b32 %r13, %r11, 4; setp.eq.u32 %p1, %r13, 0; @%p1 bra L_S2; add.rn." TA " %f5, %f9, %f5;\n" \
    "  and.b32 %r13, %r11, 8; setp.eq.u32 %p1, %r13, 0; @%p1 bra L_S3; add.rn." TA " %f5, %f10, %f5;\n" \
    "  and.b32 %r13, %r11, 16; setp.eq.u32 %p1, %r13, 0; @%p1 bra L_S4; add.rn." TA " %f5, %f11, %f5;\n" \
    "  and.b32 %r13, %r11, 32; setp.eq.u32 %p1, %r13, 0; @%p1 bra L_S5; add.rn." TA " %f5, %f12, %f5;\n" \
    "  and.b32 %r13, %r11, 64; setp.eq.u32 %p1, %r13, 0; @%p1 bra L_S6; add.rn." TA " %f5, %f13, %f5;\n" \
    "  bra L_FN;\n" \
    "L_S0: mov." TA " %f7, %f5; bra L_FN;\n" \
    "L_S1: mov." TA " %f8, %f5; bra L_FN;\n" \
    "L_S2: mov." TA " %f9, %f5; bra L_FN;\n" \
    "L_S3: mov." TA " %f10, %f5; bra L_FN;\n" \
    "L_S4: mov." TA " %f11, %f5; bra L_FN;\n" \
    "L_S5: mov." TA " %f12, %f5; bra L_FN;\n" \
    "L_S6: mov." TA " %f13, %f5;\n" \
    "L_FN:\n" \
    "  add.u32 %r11, %r11, 1; setp.lt.u32 %p1, %r11, %r9; @%p1 bra L_FJ;\n" \
    "  mov." TA " %f4, %f5;\n" \
    "L_ST:\n" \
    "  " STO("%f4") "\n" \
    "L_END: ret;\n" \
    "}\n"

/* Element access of the kernel variants: native loads and stores, or f32 memory around an f64
 * accumulator (exact widening on load; one round-to-nearest narrowing on store, whose finiteness
 * FIN tests, so a sum that overflows binary32 takes the fixup like the generated kernel would). */
#define RT_COLRED_LD32(D, H, A) "ld.global.nc.f32 " D ", " A ";"
#define RT_COLRED_LD64(D, H, A) "ld.global.nc.f64 " D ", " A ";"
#define RT_COLRED_LDW(D, H, A) "ld.global.nc.f32 " H ", " A "; cvt.f64.f32 " D ", " H ";"
#define RT_COLRED_ST32(V) "st.global.f32 [%rd18], " V ";"
#define RT_COLRED_ST64(V) "st.global.f64 [%rd18], " V ";"
#define RT_COLRED_STN(V) "cvt.rn.f32.f64 %h2, " V "; st.global.f32 [%rd18], %h2;"
#define RT_COLRED_FIN32(P, V) "testp.finite.f32 " P ", " V ";"
#define RT_COLRED_FIN64(P, V) "testp.finite.f64 " P ", " V ";"
#define RT_COLRED_FINN(P, V) "cvt.rn.f32.f64 %h2, " V "; testp.finite.f32 " P ", %h2;"
/* Accumulator bundles: type, element shift, +0 and -0 literals, shared tile bytes, row offsets. */
#define RT_COLRED_A32 "f32", "2", "0f00000000", "0f80000000", "1024", "128", "256", "384", "512", "640", "768", "896"
#define RT_COLRED_A64 \
    "f64", "3", "0d0000000000000000", "0d8000000000000000", "2048", "256", "512", "768", "1024", "1280", "1536", "1792"
#define RT_COLRED_KERNEL(...) RT_COLRED_PTX_KERNEL(__VA_ARGS__)
#define RT_COLRED_HREGS " .reg .f32 %h<3>;"

/* fn_colred slots: f32 and f64 sums in their own type, and the three f32 kernels accumulating in
 * f64 (one pass; pass 1 into f64 partials; pass 2 from f64 partials, fixing up from f32 src). */
enum { RT_COLRED_FN_F32 = 0, RT_COLRED_FN_F64 = 1, RT_COLRED_FN_W = 2, RT_COLRED_FN_W1 = 3, RT_COLRED_FN_W2 = 4,
       RT_COLRED_NFN = 5 };
static const char *const RT_COLRED_FN_NAMES[RT_COLRED_NFN] = {
    "alien_colred_f32", "alien_colred_f64", "alien_colred_w32", "alien_colred_w32p", "alien_colred_w32f",
};

static const char RT_CUDA_COLRED_PTX[] =
    ".version 7.0\n"
    ".target sm_80\n"
    ".address_size 64\n"
    RT_COLRED_KERNEL("alien_colred_f32", "", "2", "5", "2", "2", RT_COLRED_LD32, RT_COLRED_LD32,
                     RT_COLRED_ST32, RT_COLRED_FIN32, RT_COLRED_A32)
    RT_COLRED_KERNEL("alien_colred_f64", "", "3", "6", "3", "3", RT_COLRED_LD64, RT_COLRED_LD64,
                     RT_COLRED_ST64, RT_COLRED_FIN64, RT_COLRED_A64)
    RT_COLRED_KERNEL("alien_colred_w32", RT_COLRED_HREGS, "2", "5", "2", "2", RT_COLRED_LDW, RT_COLRED_LDW,
                     RT_COLRED_STN, RT_COLRED_FINN, RT_COLRED_A64)
    RT_COLRED_KERNEL("alien_colred_w32p", RT_COLRED_HREGS, "2", "5", "3", "2", RT_COLRED_LDW, RT_COLRED_LDW,
                     RT_COLRED_ST64, RT_COLRED_FIN64, RT_COLRED_A64)
    RT_COLRED_KERNEL("alien_colred_w32f", RT_COLRED_HREGS, "3", "6", "2", "2", RT_COLRED_LD64, RT_COLRED_LDW,
                     RT_COLRED_STN, RT_COLRED_FINN, RT_COLRED_A64);

/* Rerouted kernel families: the generated kernel's grid contract and minimum axis length, its
 * dtype, and ACC64 for f32 kernels that accumulate in f64 and round once at the store. */
enum { RT_COLRED_NONE = 0, RT_COLRED_AXIS = 1, RT_COLRED_WARP = 2, RT_COLRED_BLK = 3, RT_COLRED_F64 = 4,
       RT_COLRED_ACC64 = 8 };

/* Kernel mode bits: the fixup order of a non-finite result (low 3 bits) and the -0 identity. */
enum {
    RT_COLRED_FIX_SERIAL = 1,   /* generic kernel: k = 0 .. alen-1 from +0 */
    RT_COLRED_FIX_TREE32 = 2,   /* warp kernels: 32 strided partials, tree 16, 8, 4, 2, 1 */
    RT_COLRED_FIX_TREE128 = 3,  /* block f64: 128 strided partials, tree 64, 32, ..., 1 */
    RT_COLRED_FIX_TREE128W = 4, /* block f32: per-warp tree 16 .. 1, then (w0 + w1) + (w2 + w3) */
    RT_COLRED_NEG_ZERO = 8
};

/* The emitter's fixed PTX headers (lib/ml/ptx_emit.aln emit-ptx); the kernel body after one of
 * them is identical for both targets, so the trusted digests below cover every emitted variant. */
static const char *const RT_COLRED_PTX_HEADERS[] = {
    ".version 7.0\n.target sm_80\n.address_size 64",
    ".version 7.8\n.target sm_90\n.address_size 64",
};

/* The generated sum kernels (unchecked, then checked with the extra error-flag parameter): entry
 * name, PTX parameter count, block x, family tag and SHA-256 of the PTX after the header.
 * tests/ml/m13_cr5_cgraph_colred_test.aln regenerates every variant and fails when a digest is
 * stale (an emitter or cuda_ops.aln change then only disables rerouting until it is refreshed). */
typedef struct {
    const char *name;
    int nparams;
    unsigned bx;
    unsigned char tag;
    const char *sha256;
} RtColredTrusted;

static const RtColredTrusted RT_COLRED_TRUSTED[] = {
    {"cuda_op_reduce_sum_f32", 7, 64, RT_COLRED_AXIS | RT_COLRED_ACC64,
     "d964d6af34df8cfa593629d8b53cdbdcd9d5b8fccedfdb21b0668a485c014828"},
    {"cuda_op_reduce_sum_f64", 7, 64, RT_COLRED_AXIS | RT_COLRED_F64,
     "994de65e4e60ac10a0a3d4b4bc438f8347d235cc6c16b164f3f55336d339d0d9"},
    {"cuda_op_reduce_warp_sum_f32", 7, 32, RT_COLRED_WARP,
     "ae4f9fe3a0f73da3672e9eae595b6de08140d44a88c672809aa680ac4997f5b9"},
    {"cuda_op_reduce_warp_sum_f64", 7, 32, RT_COLRED_WARP | RT_COLRED_F64,
     "e65837797633abdc24c161f23c9b3389af53fa20ce82f034150eecc6f7eb0485"},
    {"cuda_op_reduce_blk_sum_f32", 7, 128, RT_COLRED_BLK,
     "df191c7caffb3c0f4fafc026f91795ba6b0b2dcac5ceb2d03da5696f43b1d358"},
    {"cuda_op_reduce_blk_sum_f64", 7, 128, RT_COLRED_BLK | RT_COLRED_F64,
     "296aab76fdc267404fac4641d32377eee139e2514de58a55f16ef84684500f40"},
    {"cuda_op_reduce_sum_f32", 8, 64, RT_COLRED_AXIS | RT_COLRED_ACC64,
     "1c9cecad7e4f7e291ae8a66cb509a5423f35603cc6cf47bbccb3e7f860a1fc3e"},
    {"cuda_op_reduce_sum_f64", 8, 64, RT_COLRED_AXIS | RT_COLRED_F64,
     "b2fb0adc17bbc2456726a4ed2fe7fdd2552d4ac755cb8f17cf6e8054e95ca7b4"},
    {"cuda_op_reduce_warp_sum_f32", 8, 32, RT_COLRED_WARP,
     "361328660c310585e9885761d1788d534d36f41a0aef3b9c4e340488bc627693"},
    {"cuda_op_reduce_warp_sum_f64", 8, 32, RT_COLRED_WARP | RT_COLRED_F64,
     "f892f40526c97f904b2637b47e48b2e58bddf83628b9fa442025a0c741a6ae37"},
    {"cuda_op_reduce_blk_sum_f32", 8, 128, RT_COLRED_BLK,
     "10a331dae0c23888244c43b3c36a44873013cb7ce09432f643a60a4b776c1c6d"},
    {"cuda_op_reduce_blk_sum_f64", 8, 128, RT_COLRED_BLK | RT_COLRED_F64,
     "cd4e92cc481a218e08c21f776c8e3c5de6443142846ccf5000b9dc9e99aef776"},
};

#ifndef RT_CUDA_COLRED_PTX_ONLY

/* The split heuristic aims for this many blocks in flight (a few per SM on Ampere through
 * Blackwell) while giving every block at least RT_COLRED_MIN_ROWS rows (8 per thread). */
#define RT_COLRED_TARGET_BLOCKS 512u
#define RT_COLRED_MIN_ROWS 64u
#define RT_COLRED_MAX_OUTER 65535
/* Shorter axes stay on the generated kernel: it finishes in a few dependent loads per thread,
 * while the tiled kernel adds a block barrier and a 256-thread tile per 32 columns. A100 sweep of
 * f32 [alen, 1024] (bench_cr5_cgraph_colred.aln marginal graph-replay cost, generated -> tiled):
 * alen 1: 5.45 -> 5.65 us (0.96x), 2: 1.03x, 4: 1.05x, 8: 6.33 -> 4.96 us (1.28x), 16: 1.49x,
 * 32: 2.04x, 64: 3.07x; so axes of 8 rows or more are routed. */
#ifndef RT_COLRED_MIN_ROUTE_ALEN
#define RT_COLRED_MIN_ROUTE_ALEN 8
#endif
/* Smallest session partial buffer (fewer regrowths; the largest split needs < 256 KiB). */
#define RT_COLRED_SESSION_MIN_BYTES ((size_t)64 * 1024)
/* Driver result codes this file reports itself (CUDA_ERROR_INVALID_VALUE, CUDA_ERROR_OUT_OF_MEMORY). */
#define RT_COLRED_CU_INVALID 1
#define RT_COLRED_CU_OOM 2

static void rt_cgraph_mark_failed(RtState *st); /* rt_cuda_graph.h */

/* Launch geometry of one reduction; part_elems is the partial buffer size (0 for one pass). */
typedef struct {
    uint32_t gx, split, gz;
    uint64_t rpb;
    uint64_t part_elems;
} RtColredGeom;

/* Smallest r with r * r >= x (x < 2^62), by bisection: no floating point in the geometry. */
static uint64_t rt_colred_isqrt_ceil(uint64_t x) {
    uint64_t lo = 0, hi = 1u << 31;
    while (lo < hi) {
        uint64_t mid = lo + (hi - lo) / 2u;
        if (mid * mid >= x) hi = mid; else lo = mid + 1u;
    }
    return lo;
}

/* Pure shape -> geometry map, so every run of one shape sums in the same order. Returns false
 * for shapes the grid cannot express (outer > 65535 or more than 2^31 - 1 column tiles).
 * split <= ceil(sqrt(alen)) balances the dependent load rounds of the two passes (rows per
 * thread in pass 1 against partials per thread in pass 2), which bounds latency for tall,
 * narrow matrices such as [16648, 64]. */
static bool rt_colred_geom(int64_t outer, int64_t alen, int64_t inner, RtColredGeom *g) {
    if (outer < 1 || outer > RT_COLRED_MAX_OUTER || alen < 0 || inner < 1) return false;
    uint64_t gx = ((uint64_t)inner + 31u) / 32u;
    if (gx > 0x7fffffffULL) return false;
    uint64_t tiles = gx * (uint64_t)outer;
    uint64_t split = tiles >= RT_COLRED_TARGET_BLOCKS ? 1u : (RT_COLRED_TARGET_BLOCKS + tiles - 1u) / tiles;
    uint64_t max_split = ((uint64_t)alen + RT_COLRED_MIN_ROWS - 1u) / RT_COLRED_MIN_ROWS;
    uint64_t root = rt_colred_isqrt_ceil((uint64_t)alen);
    if (max_split > root) max_split = root;
    if (max_split < 1u) max_split = 1u;
    if (split > max_split) split = max_split;
    uint64_t rpb = alen > 0 ? ((uint64_t)alen + split - 1u) / split : 1u;
    split = alen > 0 ? ((uint64_t)alen + rpb - 1u) / rpb : 1u;
    g->gx = (uint32_t)gx;
    g->split = (uint32_t)split;
    g->gz = (uint32_t)outer;
    g->rpb = rpb;
    /* split > 1 implies tiles < 512, so outer * inner < 16384 and this cannot overflow. */
    g->part_elems = split > 1u ? split * (uint64_t)outer * (uint64_t)inner : 0u;
    return true;
}

/* Bytes of one partial sum: the accumulator type of the family (f64 for ACC64 f32 kernels). */
static size_t rt_colred_part_es(unsigned char tag) {
    return (tag & (RT_COLRED_F64 | RT_COLRED_ACC64)) ? 8u : 4u;
}

/* Partial-buffer bytes a reduction of this shape and family needs (0: single pass or unsupported). */
static size_t rt_colred_scratch_bytes(int64_t outer, int64_t alen, int64_t inner, unsigned char tag) {
    RtColredGeom g;
    if (!rt_colred_geom(outer, alen, inner, &g)) return 0;
    return (size_t)g.part_elems * rt_colred_part_es(tag);
}

/* The kernel mode reproducing a family's identity and, for non-finite sums, its exact order. */
static uint64_t rt_colred_mode(unsigned char tag) {
    switch (tag & 3) {
        case RT_COLRED_AXIS: return RT_COLRED_FIX_SERIAL;
        case RT_COLRED_WARP: return RT_COLRED_FIX_TREE32 | RT_COLRED_NEG_ZERO;
        default:
            return ((tag & RT_COLRED_F64) ? RT_COLRED_FIX_TREE128 : RT_COLRED_FIX_TREE128W) | RT_COLRED_NEG_ZERO;
    }
}

/* Loads the kernels once, outside any capture (module loads are illegal while capturing). */
static bool rt_cuda_ensure_colred_mod(RtState *st) {
    if (st->cu.colred_mod) return true;
    if (!st->is_cuda || !st->cu.loaded || st->cu.is_capturing) return false;
    CUmodule mod = NULL;
    if (st->cu.cuModuleLoadDataEx(&mod, RT_CUDA_COLRED_PTX, 0, NULL, NULL) != CUDA_SUCCESS || !mod) return false;
    CUfunction fns[RT_COLRED_NFN] = {NULL};
    for (int i = 0; i < RT_COLRED_NFN; ++i) {
        if (st->cu.cuModuleGetFunction(&fns[i], mod, RT_COLRED_FN_NAMES[i]) != CUDA_SUCCESS || !fns[i]) {
            st->cu.cuModuleUnload(mod);
            return false;
        }
    }
    st->cu.colred_mod = mod;
    for (int i = 0; i < RT_COLRED_NFN; ++i) st->cu.fn_colred[i] = fns[i];
    return true;
}

/* Releases the session partial buffer, its event and the module at CUDA shutdown (after every
 * graph that may reference the module is gone; no graph ever references the session buffer). */
static void rt_cuda_colred_teardown(RtState *st) {
    bool cap_blocked = st->cu.is_capturing || st->cu.capture_stuck;
    if (!cap_blocked && st->colred_ev_pending && st->colred_ev && st->cu.cuEventSynchronize)
        (void)st->cu.cuEventSynchronize(st->colred_ev);
    st->colred_ev_pending = false;
    if (!cap_blocked && st->colred_eager_ws && st->cu.cuMemFree_v2) (void)st->cu.cuMemFree_v2(st->colred_eager_ws);
    st->colred_eager_ws = 0;
    st->colred_eager_bytes = st->colred_eager_alloc = 0;
    if (st->colred_ev) {
        if (!cap_blocked && st->cu.cuEventDestroy_v2) (void)st->cu.cuEventDestroy_v2(st->colred_ev);
        else if (cap_blocked) (void)rt_cublas_defer_stuck_handle((void *)st->colred_ev);
    }
    st->colred_ev = NULL;
    if (st->cu.colred_mod) {
        if (!cap_blocked && st->cu.cuModuleUnload) (void)st->cu.cuModuleUnload(st->cu.colred_mod);
        else if (cap_blocked) (void)rt_cublas_defer_stuck_handle((void *)st->cu.colred_mod);
    }
    st->cu.colred_mod = NULL;
    for (int i = 0; i < RT_COLRED_NFN; ++i) st->cu.fn_colred[i] = NULL;
}

/* Classifies a freshly loaded PTX kernel: RT_COLRED_TRUSTED's tag when the code is exactly one
 * of the generated sum kernels (emitter header, then a body whose SHA-256 is listed for this
 * entry name and parameter count), loaded with the generated block shape and no alias
 * declarations. Anything else, or ALIEN_ML_COLRED=0, yields RT_COLRED_NONE. */
static unsigned char rt_colred_kernel_tag(const uint8_t *code, size_t len, const char *name, int nparams,
                                          uint32_t bx, uint32_t by, uint32_t bz, int naliases) {
    const char *env = getenv("ALIEN_ML_COLRED");
    if (!code || !name || (env && strcmp(env, "0") == 0) || naliases != 0 || by != 1u || bz != 1u)
        return RT_COLRED_NONE;
    size_t skip = 0;
    for (size_t i = 0; i < sizeof(RT_COLRED_PTX_HEADERS) / sizeof(RT_COLRED_PTX_HEADERS[0]) && !skip; ++i) {
        size_t hl = strlen(RT_COLRED_PTX_HEADERS[i]);
        if (len >= hl && memcmp(code, RT_COLRED_PTX_HEADERS[i], hl) == 0) skip = hl;
    }
    if (!skip) return RT_COLRED_NONE;
    char hex[65] = {0};
    bool hashed = false;
    for (size_t i = 0; i < sizeof(RT_COLRED_TRUSTED) / sizeof(RT_COLRED_TRUSTED[0]); ++i) {
        const RtColredTrusted *e = &RT_COLRED_TRUSTED[i];
        if (strcmp(name, e->name) != 0 || nparams != e->nparams || bx != e->bx) continue;
        if (!hashed) {
            RtSha256 ctx;
            rt_sha256_init(&ctx);
            rt_sha256_update(&ctx, code + skip, len - skip);
            rt_sha256_hex(&ctx, hex);
            hashed = true;
        }
        if (strcmp(hex, e->sha256) == 0) return e->tag;
    }
    return RT_COLRED_NONE;
}

/* One launch of the tiled kernel over [outer, alen, inner] with the given rows per block. */
static CUresult rt_colred_launch1(RtState *st, CUfunction fn, CUdeviceptr in, CUdeviceptr out,
                                  uint64_t alen, uint64_t inner, uint64_t rpb, CUdeviceptr src,
                                  uint64_t salen, uint64_t mode, uint32_t gx, uint32_t split, uint32_t gz) {
    void *params[8] = { &in, &out, &alen, &inner, &rpb, &src, &salen, &mode };
    CUresult r = st->cu.cuLaunchKernel(fn, gx, split, gz, 32u, 8u, 1u, 0, st->cu.stream, params, NULL);
    if (r == CUDA_SUCCESS) st->cuda_launches++;
    return r;
}

/* The session partial buffer for an eager reduction: waits for its last writer when that ran
 * on another stream (STREAM_SET, the comm stream) or before replacing a too small buffer, so a
 * buffer is never written by two streams at once and is only ever pooled once idle. */
static CUresult rt_colred_session_ws(RtState *st, size_t need, CUdeviceptr *out) {
    if (st->colred_ev_pending && (st->colred_ev_stream != st->cu.stream || st->colred_eager_bytes < need)) {
        CUresult r = st->cu.cuEventSynchronize(st->colred_ev);
        if (r != CUDA_SUCCESS) {
            st->poisoned = true;
            return r;
        }
        st->colred_ev_pending = false;
    }
    if (st->colred_eager_bytes < need) {
        if (st->colred_eager_ws) rt_cuda_free_dev(st, st->colred_eager_ws, st->colred_eager_alloc);
        st->colred_eager_ws = 0;
        st->colred_eager_bytes = st->colred_eager_alloc = 0;
        size_t want = need < RT_COLRED_SESSION_MIN_BYTES ? RT_COLRED_SESSION_MIN_BYTES : need;
        CUdeviceptr p = 0;
        size_t alloc = 0;
        if (!rt_cuda_alloc_dev(st, want, &p, &alloc)) return RT_COLRED_CU_OOM;
        st->colred_eager_ws = p;
        st->colred_eager_bytes = want;
        st->colred_eager_alloc = alloc;
    }
    *out = st->colred_eager_ws;
    return CUDA_SUCCESS;
}

/* Marks the session buffer busy until the work just enqueued on st->cu.stream completes. Without
 * an event the writer is drained here instead (a failed drain poisons the session, which keeps
 * the buffer out of every later use until shutdown). */
static CUresult rt_colred_session_retire(RtState *st) {
    if (!st->colred_ev && st->cu.cuEventCreate &&
        st->cu.cuEventCreate(&st->colred_ev, 0x2u /* CU_EVENT_DISABLE_TIMING */) != CUDA_SUCCESS)
        st->colred_ev = NULL;
    if (st->colred_ev && st->cu.cuEventRecord && st->cu.cuEventSynchronize &&
        st->cu.cuEventRecord(st->colred_ev, st->cu.stream) == CUDA_SUCCESS) {
        st->colred_ev_pending = true;
        st->colred_ev_stream = st->cu.stream;
        return CUDA_SUCCESS;
    }
    st->colred_ev_pending = false;
    return rt_cuda_sync(st);
}

/* Finds the partial buffer of a two-pass reduction: plan-owned scratch ws when large enough, the
 * session buffer for eager work, or a pooled block inside a caller's CGRAPH capture (freed back
 * during the capture, so CGRAPH_END pins it to the graph). A plan's own capture must have been
 * lent its scratch before capture; otherwise this fails, so the summation order never depends on
 * whether memory was available. */
static CUresult rt_colred_partials(RtState *st, size_t need, CUdeviceptr ws, size_t ws_bytes,
                                   CUdeviceptr *part, size_t *pooled_alloc, bool *session) {
    *part = 0;
    *pooled_alloc = 0;
    *session = false;
    if (ws && ws_bytes >= need) {
        *part = ws;
        return CUDA_SUCCESS;
    }
    if (!st->cu.is_capturing) {
        CUresult r = rt_colred_session_ws(st, need, part);
        *session = r == CUDA_SUCCESS;
        return r;
    }
    if (st->plan_own_capture || st->cu.capturing_gid <= 0 || st->cu.capturing_gid >= RT_MAX_CGRAPHS)
        return RT_COLRED_CU_OOM;
    return rt_cuda_alloc_dev(st, need, part, pooled_alloc) ? CUDA_SUCCESS : RT_COLRED_CU_OOM;
}

/* Sums axis 1 of [outer, alen, inner] into out on st->cu.stream with the family's mode (tag).
 * *submitted reports whether any launch was enqueued, even when a later one failed. */
static CUresult rt_cuda_colred_sum(RtState *st, unsigned char tag, CUdeviceptr in, CUdeviceptr out,
                                   int64_t outer, int64_t alen, int64_t inner,
                                   CUdeviceptr ws, size_t ws_bytes, bool *submitted) {
    /* One pass, pass 1 (into partials) and pass 2 (partials into out): the same kernel except for
     * ACC64 f32 sums, whose partials are f64 so the whole sum rounds to binary32 only once. */
    int k1 = (tag & RT_COLRED_F64) ? RT_COLRED_FN_F64 : RT_COLRED_FN_F32, kp = k1, k2 = k1;
    if (tag & RT_COLRED_ACC64) {
        k1 = RT_COLRED_FN_W;
        kp = RT_COLRED_FN_W1;
        k2 = RT_COLRED_FN_W2;
    }
    RtColredGeom g;
    *submitted = false;
    if (!st->cu.fn_colred[k1] || !st->cu.fn_colred[kp] || !st->cu.fn_colred[k2] ||
        !rt_colred_geom(outer, alen, inner, &g))
        return RT_COLRED_CU_INVALID;
    uint64_t mode = rt_colred_mode(tag), ua = (uint64_t)alen, ui = (uint64_t)inner;
    size_t need = (size_t)g.part_elems * rt_colred_part_es(tag);
    CUdeviceptr part = 0;
    size_t pooled_alloc = 0;
    bool session = false;
    CUresult r = need > 0 ? rt_colred_partials(st, need, ws, ws_bytes, &part, &pooled_alloc, &session)
                          : CUDA_SUCCESS;
    if (r != CUDA_SUCCESS) return r;
    if (need == 0) {
        r = rt_colred_launch1(st, st->cu.fn_colred[k1], in, out, ua, ui, g.rpb, in, ua, mode, g.gx, 1u, g.gz);
        *submitted = r == CUDA_SUCCESS;
    } else {
        r = rt_colred_launch1(st, st->cu.fn_colred[kp], in, part, ua, ui, g.rpb, in, ua, mode & RT_COLRED_NEG_ZERO,
                              g.gx, g.split, g.gz);
        *submitted = r == CUDA_SUCCESS;
        if (r == CUDA_SUCCESS)
            r = rt_colred_launch1(st, st->cu.fn_colred[k2], part, out, (uint64_t)g.split, ui, (uint64_t)g.split,
                                  in, ua, mode, g.gx, 1u, g.gz);
    }
    if (session && *submitted) {
        CUresult q = rt_colred_session_retire(st);
        if (r == CUDA_SUCCESS) r = q;
    }
    /* Only inside a caller's capture: nothing ran yet, the block is pinned by CGRAPH_END, and an
     * error marks the capture failed (rt_colred_kernel_hook) so the graph is never published. */
    if (pooled_alloc) rt_cuda_free_dev(st, part, pooled_alloc);
    if (r == CUDA_SUCCESS) st->colred_launches++;
    return r;
}

/* Proves a generated-kernel launch is exactly "out[o, i] = sum_k in[o, k, i]" over valid,
 * distinct buffers, with a grid covering every output, so rerouting it cannot change which
 * outputs are written. Fills the shape and buffers; false keeps the generated kernel. */
static bool rt_colred_try_route(const RtKernel *k, uint32_t gx, uint32_t gy, uint32_t gz, int nargs,
                                const AlienArg *args, RtSlot *const *slots, int64_t dims[3],
                                CUdeviceptr *in, CUdeviceptr *out) {
    if (!k->colred || nargs != 5 || !args || !slots || !slots[0] || !slots[1]) return false;
    int fam = k->colred & 3, dt = (k->colred & RT_COLRED_F64) ? 1 : 0;
    if (args[0].kind != 1 || args[1].kind != 2 || args[0].dtype != dt || args[1].dtype != dt) return false;
    for (int i = 2; i < 5; ++i) {
        if (args[i].kind != 0 || args[i].dtype != 4) return false;
        dims[i - 2] = args[i].val.i64;
    }
    int64_t outer = dims[0], alen = dims[1], inner = dims[2], oa = 0, total = 0, outs = 0;
    if (outer < 1 || outer > RT_COLRED_MAX_OUTER || alen < RT_COLRED_MIN_ROUTE_ALEN || inner < 2 ||
        (inner < 32 && alen < 64) ||
        __builtin_mul_overflow(outer, alen, &oa) || __builtin_mul_overflow(oa, inner, &total) ||
        __builtin_mul_overflow(outer, inner, &outs) ||
        args[0].len < total || args[1].len < outs || slots[0]->numel < total || slots[1]->numel < outs)
        return false;
    uint64_t cover = fam == RT_COLRED_AXIS ? (uint64_t)gx * (uint64_t)k->bx : (uint64_t)gx;
    if (gy != 1u || gz != 1u || cover < (uint64_t)outs) return false;
    /* The warp and block kernels store nothing for shorter axes (and their fixup needs every lane). */
    if ((fam == RT_COLRED_WARP && alen < 32) || (fam == RT_COLRED_BLK && alen < 128)) return false;
    *in = slots[0]->dev_ptr;
    *out = slots[1]->dev_ptr;
    return *in != 0 && *out != 0 && *in != *out;
}

/* rt_kernel_launch hook: returns true when the launch was rerouted (its outcome in *ok, with
 * the checked error flag 0 since every access was bounds-proven), false to run the kernel. A
 * failure after a submitted launch still honours the requested sync, and inside a caller's
 * capture marks it failed so a half-recorded reduction is never published. */
static bool rt_colred_kernel_hook(RtState *st, const RtKernel *k, uint32_t gx, uint32_t gy, uint32_t gz,
                                  bool checked, bool sync_after, int nargs, const AlienArg *args,
                                  RtSlot *const *slots, bool *submitted, bool *ok,
                                  char *errcode, char *errbuf, size_t errsz) {
    int64_t dims[3];
    CUdeviceptr in = 0, out = 0;
    if (!rt_colred_try_route(k, gx, gy, gz, nargs, args, slots, dims, &in, &out)) return false;
    if (!rt_cuda_ensure_colred_mod(st)) return false;
    bool sub = false;
    CUresult r = rt_cuda_colred_sum(st, k->colred, in, out, dims[0], dims[1], dims[2],
                                    st->colred_ws, st->colred_ws_bytes, &sub);
    if (sub && submitted) *submitted = true;
    if (sub && (checked || sync_after) && !st->cu.is_capturing) {
        CUresult q = rt_cuda_sync(st);
        if (r == CUDA_SUCCESS) r = q;
    }
    if (r != CUDA_SUCCESS) rt_cgraph_mark_failed(st);
    *ok = (r == CUDA_SUCCESS && !st->poisoned);
    if (!*ok) {
        if (errcode)
            strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED" : r == RT_COLRED_CU_OOM ? "ERR_OOM" : "ERR_CUDA");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "CUDA column reduction launch/sync failed: %d", r);
    }
    return true;
}

#endif /* !RT_CUDA_COLRED_PTX_ONLY */
#endif /* ALIEN_ML_RT_CUDA_COLRED_H */
