#ifndef ALIEN_ML_RT_CUDA_QWEN3_VL_TP8_H
#define ALIEN_ML_RT_CUDA_QWEN3_VL_TP8_H

/* -------------------------------------------------------------------------
 * Wave 6: fused-expert W4 loader for the Qwen3-VL-MoE TP x EP engine (lib/ml/qwen3_vl_235b_tp8.aln).
 *
 * Qwen3-VL-MoE checkpoints store each layer's experts as two fused, input-major 3-D tensors:
 *   ...mlp.experts.gate_up_proj [E_all, D, 2 * I_full]   (columns [0, I_full) gate, [I_full, 2 * I_full) up)
 *   ...mlp.experts.down_proj    [E_all, I_full, D]
 * i.e. the transposes of the per-expert nn.Linear weights. Q3VL_LOAD_MOE_FUSED_W4 streams experts [e0, e0 + E) and
 * intermediate rows [i0, i0 + I) of each (the expert-TP slice), transposes every window on the GPU and quantizes it
 * with the safetensors st_quant_w4 kernel and the W4T packer into the exact layout Q3_LOAD_MOE_LAYER_W4 produces from
 * per-expert tensors (gate rows then up rows of [2I, D]; down [D, I]; symmetric INT4, f32 group-128 scales). The
 * quantized weights therefore equal the unfused loader's bit for bit, and the Q3 MoE kernels consume them unchanged.
 *
 * RPC verbs (never during CUDA Graph capture):
 *   Q3VL_PREPARE
 *   Q3VL_LOAD_MOE_FUSED_W4 fid gate_up_name down_name E I D gu_packed gu_scales dn_packed dn_scales e0 i0
 * Names are percent-encoded safetensors tokens; both tensors must be 16-bit floats (bf16 / f16). I_full and E_all
 * come from the tensor shapes, which are checked against D, e0 + E <= E_all and i0 + I <= I_full.
 *
 * RT_Q3VL_PTX is generated from the CUDA C reference source below (nvcc 12.8 -std=c++17 -arch=sm_80 -ptx -O3,
 * ".version" pinned to 7.0; tools/scripts/verify-ptx-repro.aln reproduces it; 0 stack, 0 spills on sm_80 / sm_90).
 * ------------------------------------------------------------------------- */

#if 0
---- q3vl_kernels.cu (CUDA C reference source of RT_Q3VL_PTX) ----
// Alien-ML Qwen3-VL-MoE fused-expert transpose kernel (CUDA C reference source for RT_Q3VL_PTX).
// Device-only build: nvcc -std=c++17 -arch=sm_80 -ptx -O3 q3vl_kernels.cu, ".version" pinned to 7.0.

typedef unsigned short u16;
typedef unsigned int u32;
typedef unsigned long long u64;

static __device__ __forceinline__ u32 vt_tid_x() { u32 r; asm("mov.u32 %0, %%tid.x;" : "=r"(r)); return r; }
static __device__ __forceinline__ u32 vt_tid_y() { u32 r; asm("mov.u32 %0, %%tid.y;" : "=r"(r)); return r; }
static __device__ __forceinline__ u32 vt_bx() { u32 r; asm("mov.u32 %0, %%ctaid.x;" : "=r"(r)); return r; }
static __device__ __forceinline__ u32 vt_by() { u32 r; asm("mov.u32 %0, %%ctaid.y;" : "=r"(r)); return r; }
static __device__ __forceinline__ u32 vt_ny() { u32 r; asm("mov.u32 %0, %%nctaid.y;" : "=r"(r)); return r; }
static __device__ __forceinline__ void vt_bar() { asm volatile("bar.sync 0;" ::: "memory"); }

// 16-bit transpose src [rows, cols] -> dst [cols, rows] through 32 x 33 shared tiles (the pad column keeps the
// column reads conflict-free). Block 32 x 8; grid x covers the columns, grid y strides over the row tiles.
extern "C" __global__ void __launch_bounds__(256)
q3vl_transpose_b16(const u16 *__restrict__ src, u16 *__restrict__ dst, u32 rows, u32 cols) {
    __shared__ u16 tile[32][33];
    const u32 tx = vt_tid_x(), ty = vt_tid_y(), c0 = vt_bx() * 32u, ny = vt_ny();
    for (u32 r0 = vt_by() * 32u; r0 < rows; r0 += ny * 32u) {
        for (u32 j = ty; j < 32u; j += 8u) {
            const u32 r = r0 + j, c = c0 + tx;
            if (r < rows && c < cols) tile[j][tx] = src[(u64)r * cols + c];
        }
        vt_bar();
        for (u32 j = ty; j < 32u; j += 8u) {
            const u32 c = c0 + j, r = r0 + tx;
            if (c < cols && r < rows) dst[(u64)c * rows + r] = tile[tx][j];
        }
        vt_bar();
    }
}
#endif

/* BEGIN GENERATED RT_Q3VL_PTX (from the q3vl_kernels.cu source above) */
static const char RT_Q3VL_PTX[] =
    ".version 7.0\n"
    ".target sm_80\n"
    ".address_size 64\n"
    ".visible .entry q3vl_transpose_b16(\n"
    "  .param .u64 q3vl_transpose_b16_param_0,\n"
    "  .param .u64 q3vl_transpose_b16_param_1,\n"
    "  .param .u32 q3vl_transpose_b16_param_2,\n"
    "  .param .u32 q3vl_transpose_b16_param_3\n"
    ")\n"
    ".maxntid 256, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<33>;\n"
    "  .reg .b16   %rs<15>;\n"
    "  .reg .b32   %r<91>;\n"
    "  .reg .b64   %rd<76>;\n"
    "  .shared .align 2 .b8 _ZZ18q3vl_transpose_b16E4tile[2112];\n"
    "  ld.param.u64   %rd10, [q3vl_transpose_b16_param_0];\n"
    "  ld.param.u64   %rd11, [q3vl_transpose_b16_param_1];\n"
    "  ld.param.u32   %r34, [q3vl_transpose_b16_param_2];\n"
    "  ld.param.u32   %r35, [q3vl_transpose_b16_param_3];\n"
    "  cvta.to.global.u64   %rd1, %rd10;\n"
    "  cvta.to.global.u64   %rd2, %rd11;\n"
    "  mov.u32 %r36, %tid.x;\n"
    "  mov.u32 %r37, %tid.y;\n"
    "  mov.u32 %r38, %ctaid.x;\n"
    "  shl.b32   %r3, %r38, 5;\n"
    "  mov.u32 %r39, %nctaid.y;\n"
    "  mov.u32 %r40, %ctaid.y;\n"
    "  shl.b32   %r86, %r40, 5;\n"
    "  setp.ge.u32   %p2, %r86, %r34;\n"
    "  @%p2 bra   $L__BB0_43;\n"
    "  setp.gt.u32   %p3, %r37, 31;\n"
    "  mov.u32   %r41, 31;\n"
    "  add.s32   %r42, %r3, %r36;\n"
    "  setp.ge.u32   %p4, %r42, %r35;\n"
    "  cvt.u64.u32   %rd3, %r35;\n"
    "  cvt.u64.u32   %rd4, %r42;\n"
    "  shl.b32   %r6, %r39, 5;\n"
    "  sub.s32   %r43, %r41, %r37;\n"
    "  shr.u32   %r44, %r43, 3;\n"
    "  add.s32   %r45, %r44, 1;\n"
    "  or.pred    %p1, %p3, %p4;\n"
    "  and.b32    %r7, %r45, 3;\n"
    "  mov.u32   %r46, _ZZ18q3vl_transpose_b16E4tile;\n"
    "  mad.lo.s32   %r47, %r36, 66, %r46;\n"
    "  shl.b32   %r48, %r37, 1;\n"
    "  add.s32   %r8, %r47, %r48;\n"
    "  add.s32   %r49, %r37, %r3;\n"
    "  cvt.u64.u32   %rd5, %r34;\n"
    "  mul.wide.u32   %rd6, %r49, %r34;\n"
    "  add.s32   %r9, %r37, 8;\n"
    "  add.s32   %r50, %r9, %r3;\n"
    "  mul.wide.u32   %rd7, %r50, %r34;\n"
    "  add.s32   %r10, %r37, 24;\n"
    "  add.s32   %r11, %r37, 16;\n"
    "  add.s32   %r51, %r11, %r3;\n"
    "  mul.wide.u32   %rd8, %r51, %r34;\n"
    "$L__BB0_2:\n"
    "  @%p1 bra   $L__BB0_22;\n"
    "  setp.eq.s32   %p5, %r7, 0;\n"
    "  mov.u32   %r87, %r37;\n"
    "  @%p5 bra   $L__BB0_12;\n"
    "  add.s32   %r13, %r37, %r86;\n"
    "  setp.ge.u32   %p6, %r13, %r34;\n"
    "  @%p6 bra   $L__BB0_6;\n"
    "  cvt.u64.u32   %rd12, %r13;\n"
    "  mul.lo.s64   %rd13, %rd12, %rd3;\n"
    "  add.s64   %rd14, %rd13, %rd4;\n"
    "  shl.b64   %rd15, %rd14, 1;\n"
    "  add.s64   %rd16, %rd1, %rd15;\n"
    "  ld.global.nc.u16   %rs1, [%rd16];\n"
    "  mad.lo.s32   %r53, %r37, 66, %r46;\n"
    "  shl.b32   %r54, %r36, 1;\n"
    "  add.s32   %r55, %r53, %r54;\n"
    "  st.shared.u16   [%r55], %rs1;\n"
    "$L__BB0_6:\n"
    "  setp.eq.s32   %p7, %r7, 1;\n"
    "  mov.u32   %r87, %r9;\n"
    "  @%p7 bra   $L__BB0_12;\n"
    "  add.s32   %r14, %r9, %r86;\n"
    "  setp.ge.u32   %p8, %r14, %r34;\n"
    "  @%p8 bra   $L__BB0_9;\n"
    "  cvt.u64.u32   %rd17, %r14;\n"
    "  mul.lo.s64   %rd18, %rd17, %rd3;\n"
    "  add.s64   %rd19, %rd18, %rd4;\n"
    "  shl.b64   %rd20, %rd19, 1;\n"
    "  add.s64   %rd21, %rd1, %rd20;\n"
    "  ld.global.nc.u16   %rs2, [%rd21];\n"
    "  mad.lo.s32   %r57, %r37, 66, %r46;\n"
    "  shl.b32   %r58, %r36, 1;\n"
    "  add.s32   %r59, %r57, %r58;\n"
    "  st.shared.u16   [%r59+528], %rs2;\n"
    "$L__BB0_9:\n"
    "  setp.eq.s32   %p9, %r7, 2;\n"
    "  mov.u32   %r87, %r11;\n"
    "  @%p9 bra   $L__BB0_12;\n"
    "  add.s32   %r15, %r11, %r86;\n"
    "  setp.ge.u32   %p10, %r15, %r34;\n"
    "  mov.u32   %r87, %r10;\n"
    "  @%p10 bra   $L__BB0_12;\n"
    "  cvt.u64.u32   %rd22, %r15;\n"
    "  mul.lo.s64   %rd23, %rd22, %rd3;\n"
    "  add.s64   %rd24, %rd23, %rd4;\n"
    "  shl.b64   %rd25, %rd24, 1;\n"
    "  add.s64   %rd26, %rd1, %rd25;\n"
    "  ld.global.nc.u16   %rs3, [%rd26];\n"
    "  mad.lo.s32   %r61, %r37, 66, %r46;\n"
    "  shl.b32   %r62, %r36, 1;\n"
    "  add.s32   %r63, %r61, %r62;\n"
    "  st.shared.u16   [%r63+1056], %rs3;\n"
    "  mov.u32   %r87, %r10;\n"
    "$L__BB0_12:\n"
    "  mov.u32   %r64, 31;\n"
    "  sub.s32   %r65, %r64, %r37;\n"
    "  setp.lt.u32   %p11, %r65, 24;\n"
    "  @%p11 bra   $L__BB0_22;\n"
    "$L__BB0_13:\n"
    "  add.s32   %r18, %r87, %r86;\n"
    "  setp.ge.u32   %p12, %r18, %r34;\n"
    "  mad.lo.s32   %r67, %r87, 66, %r46;\n"
    "  shl.b32   %r68, %r36, 1;\n"
    "  add.s32   %r19, %r67, %r68;\n"
    "  @%p12 bra   $L__BB0_15;\n"
    "  cvt.u64.u32   %rd27, %r18;\n"
    "  mul.lo.s64   %rd28, %rd27, %rd3;\n"
    "  add.s64   %rd29, %rd28, %rd4;\n"
    "  shl.b64   %rd30, %rd29, 1;\n"
    "  add.s64   %rd31, %rd1, %rd30;\n"
    "  ld.global.nc.u16   %rs4, [%rd31];\n"
    "  st.shared.u16   [%r19], %rs4;\n"
    "$L__BB0_15:\n"
    "  add.s32   %r20, %r18, 8;\n"
    "  setp.ge.u32   %p13, %r20, %r34;\n"
    "  @%p13 bra   $L__BB0_17;\n"
    "  cvt.u64.u32   %rd32, %r20;\n"
    "  mul.lo.s64   %rd33, %rd32, %rd3;\n"
    "  add.s64   %rd34, %rd33, %rd4;\n"
    "  shl.b64   %rd35, %rd34, 1;\n"
    "  add.s64   %rd36, %rd1, %rd35;\n"
    "  ld.global.nc.u16   %rs5, [%rd36];\n"
    "  st.shared.u16   [%r19+528], %rs5;\n"
    "$L__BB0_17:\n"
    "  add.s32   %r21, %r18, 16;\n"
    "  setp.ge.u32   %p14, %r21, %r34;\n"
    "  @%p14 bra   $L__BB0_19;\n"
    "  cvt.u64.u32   %rd37, %r21;\n"
    "  mul.lo.s64   %rd38, %rd37, %rd3;\n"
    "  add.s64   %rd39, %rd38, %rd4;\n"
    "  shl.b64   %rd40, %rd39, 1;\n"
    "  add.s64   %rd41, %rd1, %rd40;\n"
    "  ld.global.nc.u16   %rs6, [%rd41];\n"
    "  st.shared.u16   [%r19+1056], %rs6;\n"
    "$L__BB0_19:\n"
    "  add.s32   %r22, %r18, 24;\n"
    "  setp.ge.u32   %p15, %r22, %r34;\n"
    "  @%p15 bra   $L__BB0_21;\n"
    "  cvt.u64.u32   %rd42, %r22;\n"
    "  mul.lo.s64   %rd43, %rd42, %rd3;\n"
    "  add.s64   %rd44, %rd43, %rd4;\n"
    "  shl.b64   %rd45, %rd44, 1;\n"
    "  add.s64   %rd46, %rd1, %rd45;\n"
    "  ld.global.nc.u16   %rs7, [%rd46];\n"
    "  st.shared.u16   [%r19+1584], %rs7;\n"
    "$L__BB0_21:\n"
    "  add.s32   %r23, %r87, 32;\n"
    "  setp.gt.u32   %p16, %r87, -33;\n"
    "  mov.u32   %r87, %r23;\n"
    "  @%p16 bra   $L__BB0_13;\n"
    "$L__BB0_22:\n"
    "  bar.sync 0;\n"
    "  @%p3 bra   $L__BB0_42;\n"
    "  add.s32   %r72, %r86, %r36;\n"
    "  setp.ge.u32   %p18, %r72, %r34;\n"
    "  cvt.u64.u32   %rd9, %r72;\n"
    "  @%p18 bra   $L__BB0_42;\n"
    "  setp.eq.s32   %p19, %r7, 0;\n"
    "  mov.u32   %r89, %r37;\n"
    "  @%p19 bra   $L__BB0_32;\n"
    "  setp.ge.u32   %p20, %r49, %r35;\n"
    "  @%p20 bra   $L__BB0_27;\n"
    "  ld.shared.u16   %rs8, [%r8];\n"
    "  add.s64   %rd47, %rd6, %rd9;\n"
    "  shl.b64   %rd48, %rd47, 1;\n"
    "  add.s64   %rd49, %rd2, %rd48;\n"
    "  st.global.u16   [%rd49], %rs8;\n"
    "$L__BB0_27:\n"
    "  setp.eq.s32   %p21, %r7, 1;\n"
    "  mov.u32   %r89, %r9;\n"
    "  @%p21 bra   $L__BB0_32;\n"
    "  add.s32   %r75, %r49, 8;\n"
    "  setp.ge.u32   %p22, %r75, %r35;\n"
    "  @%p22 bra   $L__BB0_30;\n"
    "  ld.shared.u16   %rs9, [%r8+16];\n"
    "  add.s64   %rd50, %rd7, %rd9;\n"
    "  shl.b64   %rd51, %rd50, 1;\n"
    "  add.s64   %rd52, %rd2, %rd51;\n"
    "  st.global.u16   [%rd52], %rs9;\n"
    "$L__BB0_30:\n"
    "  add.s32   %r76, %r37, 16;\n"
    "  add.s32   %r77, %r76, %r3;\n"
    "  setp.ge.u32   %p23, %r77, %r35;\n"
    "  setp.eq.s32   %p24, %r7, 2;\n"
    "  or.pred    %p25, %p24, %p23;\n"
    "  selp.b32   %r89, %r76, %r10, %p24;\n"
    "  @%p25 bra   $L__BB0_32;\n"
    "  ld.shared.u16   %rs10, [%r8+32];\n"
    "  add.s64   %rd53, %rd8, %rd9;\n"
    "  shl.b64   %rd54, %rd53, 1;\n"
    "  add.s64   %rd55, %rd2, %rd54;\n"
    "  st.global.u16   [%rd55], %rs10;\n"
    "  mov.u32   %r89, %r10;\n"
    "$L__BB0_32:\n"
    "  mov.u32   %r78, 31;\n"
    "  sub.s32   %r79, %r78, %r37;\n"
    "  setp.lt.u32   %p26, %r79, 24;\n"
    "  @%p26 bra   $L__BB0_42;\n"
    "$L__BB0_33:\n"
    "  add.s32   %r27, %r89, %r3;\n"
    "  setp.ge.u32   %p27, %r27, %r35;\n"
    "  shl.b32   %r82, %r89, 1;\n"
    "  add.s32   %r28, %r47, %r82;\n"
    "  @%p27 bra   $L__BB0_35;\n"
    "  ld.shared.u16   %rs11, [%r28];\n"
    "  cvt.u64.u32   %rd56, %r27;\n"
    "  mul.lo.s64   %rd57, %rd56, %rd5;\n"
    "  add.s64   %rd58, %rd57, %rd9;\n"
    "  shl.b64   %rd59, %rd58, 1;\n"
    "  add.s64   %rd60, %rd2, %rd59;\n"
    "  st.global.u16   [%rd60], %rs11;\n"
    "$L__BB0_35:\n"
    "  add.s32   %r29, %r27, 8;\n"
    "  setp.ge.u32   %p28, %r29, %r35;\n"
    "  @%p28 bra   $L__BB0_37;\n"
    "  ld.shared.u16   %rs12, [%r28+16];\n"
    "  cvt.u64.u32   %rd61, %r29;\n"
    "  mul.lo.s64   %rd62, %rd61, %rd5;\n"
    "  add.s64   %rd63, %rd62, %rd9;\n"
    "  shl.b64   %rd64, %rd63, 1;\n"
    "  add.s64   %rd65, %rd2, %rd64;\n"
    "  st.global.u16   [%rd65], %rs12;\n"
    "$L__BB0_37:\n"
    "  add.s32   %r30, %r27, 16;\n"
    "  setp.ge.u32   %p29, %r30, %r35;\n"
    "  @%p29 bra   $L__BB0_39;\n"
    "  ld.shared.u16   %rs13, [%r28+32];\n"
    "  cvt.u64.u32   %rd66, %r30;\n"
    "  mul.lo.s64   %rd67, %rd66, %rd5;\n"
    "  add.s64   %rd68, %rd67, %rd9;\n"
    "  shl.b64   %rd69, %rd68, 1;\n"
    "  add.s64   %rd70, %rd2, %rd69;\n"
    "  st.global.u16   [%rd70], %rs13;\n"
    "$L__BB0_39:\n"
    "  add.s32   %r31, %r27, 24;\n"
    "  setp.ge.u32   %p30, %r31, %r35;\n"
    "  @%p30 bra   $L__BB0_41;\n"
    "  ld.shared.u16   %rs14, [%r28+48];\n"
    "  cvt.u64.u32   %rd71, %r31;\n"
    "  mul.lo.s64   %rd72, %rd71, %rd5;\n"
    "  add.s64   %rd73, %rd72, %rd9;\n"
    "  shl.b64   %rd74, %rd73, 1;\n"
    "  add.s64   %rd75, %rd2, %rd74;\n"
    "  st.global.u16   [%rd75], %rs14;\n"
    "$L__BB0_41:\n"
    "  add.s32   %r32, %r89, 32;\n"
    "  setp.gt.u32   %p31, %r89, -33;\n"
    "  mov.u32   %r89, %r32;\n"
    "  @%p31 bra   $L__BB0_33;\n"
    "$L__BB0_42:\n"
    "  bar.sync 0;\n"
    "  add.s32   %r86, %r86, %r6;\n"
    "  setp.lt.u32   %p32, %r86, %r34;\n"
    "  @%p32 bra   $L__BB0_2;\n"
    "$L__BB0_43:\n"
    "  ret;\n"
    "}\n";
/* END GENERATED RT_Q3VL_PTX */

typedef struct {
    CUmodule mod;
    CUfunction transpose;
} RtQ3VlState;

#define RT_Q3VL_ERR(code, ...) do { strcpy(errcode, code); snprintf(errbuf, errsz, __VA_ARGS__); } while (0)

/* Loads the transpose module once per session (never during a capture). */
static bool rt_q3vl_ensure_module(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    RtQ3VlState *q = (RtQ3VlState *)st->q3vl_state;
    if (q && q->mod) return true;
    if (st->cu.is_capturing) {
        RT_Q3VL_ERR("ERR_INVALID_ARG", "Q3VL module must be loaded outside CUDA Graph capture");
        return false;
    }
    if (!q) {
        q = (RtQ3VlState *)calloc(1, sizeof(*q));
        if (!q) {
            RT_Q3VL_ERR("ERR_OOM", "Q3VL state allocation failed");
            return false;
        }
        st->q3vl_state = q;
    }
    CUmodule mod = NULL;
    if (st->cu.cuModuleLoadDataEx(&mod, RT_Q3VL_PTX, 0, NULL, NULL) != CUDA_SUCCESS || !mod ||
        st->cu.cuModuleGetFunction(&q->transpose, mod, "q3vl_transpose_b16") != CUDA_SUCCESS) {
        if (mod && st->cu.cuModuleUnload) (void)st->cu.cuModuleUnload(mod);
        RT_Q3VL_ERR("ERR_CUDA", "Q3VL module load failed");
        return false;
    }
    q->mod = mod;
    return true;
}

/* Stream-ordered transpose of a 16-bit [rows, cols] device matrix into dst [cols, rows]. */
static bool rt_q3vl_transpose(RtState *st, CUdeviceptr src, CUdeviceptr dst, uint32_t rows, uint32_t cols,
                              char *errcode, char *errbuf, size_t errsz) {
    unsigned gx = (cols + 31u) / 32u, gy = (rows + 31u) / 32u;
    if (gy > 65535u) gy = 65535u;
    void *params[] = {&src, &dst, &rows, &cols};
    RtQ3VlState *q = (RtQ3VlState *)st->q3vl_state;
    if (st->cu.cuLaunchKernel(q->transpose, gx, gy, 1, 32, 8, 1, 0, st->cu.stream, params, NULL) != CUDA_SUCCESS) {
        RT_Q3VL_ERR("ERR_CUDA", "Q3VL transpose launch failed");
        return false;
    }
    st->cuda_launches++;
    return true;
}

/* Geometry of one fused-expert load, validated against the checkpoint shapes. */
typedef struct {
    const RtStTensor *gu, *dn;
    const RtStShard *gu_sh, *dn_sh;
    int gu_dt, dn_dt;              /* st_quant_w4 source codes (1 = bf16, 2 = f16) */
    uint32_t E, I, D, e0, i0, I_full;
    uint64_t gu_words, dn_words, gu_sc, dn_sc;   /* per local expert */
} RtQ3VlGeom;

/* Resolves and checks both fused tensors and the destination slots. */
static bool rt_q3vl_geom(RtStFile *f, char **a, RtSlot *const *dst, RtQ3VlGeom *g, char *errcode, char *errbuf,
                         size_t errsz) {
    int E = 0, I = 0, D = 0, e0 = 0, i0 = 0;
    if (!rt_parse_int(a[3], &E) || !rt_parse_int(a[4], &I) || !rt_parse_int(a[5], &D) ||
        !rt_parse_int(a[10], &e0) || !rt_parse_int(a[11], &i0) || E < 1 || E > 256 || I < 128 || (I & 127) ||
        I > (1 << 20) || D < 128 || (D & 127) || D > (1 << 20) || e0 < 0 || e0 > 65536 || i0 < 0 || i0 > (1 << 20)) {
        RT_Q3VL_ERR("ERR_INVALID_ARG", "Q3VL_LOAD_MOE_FUSED_W4 expects fid gu_name dn_name E(1..256) I(%%128) D(%%128) "
                    "pgu sgu pdn sdn e0 i0");
        return false;
    }
    int igu = rt_st_lookup(f, a[1]), idn = rt_st_lookup(f, a[2]);
    if (igu < 0 || idn < 0) {
        RT_Q3VL_ERR("ERR_NOT_FOUND", "Q3VL_LOAD_MOE_FUSED_W4: fused expert tensor not found");
        return false;
    }
    const RtStTensor *tg = &f->tensors[igu], *td = &f->tensors[idn];
    int rg = rt_st_dtypes[tg->dtype].rt, rd = rt_st_dtypes[td->dtype].rt;
    g->gu_dt = (rg == DT_BF16 || rg == DT_F16) ? rt_st_float_code((RtDtype)rg) : -1;
    g->dn_dt = (rd == DT_BF16 || rd == DT_F16) ? rt_st_float_code((RtDtype)rd) : -1;
    uint64_t ea = tg->rank == 3 ? tg->shape[0] : 0, ifull = tg->rank == 3 ? tg->shape[2] / 2u : 0;
    if (tg->rank != 3 || td->rank != 3 || g->gu_dt < 0 || g->dn_dt < 0 || (tg->shape[2] & 1u) ||
        tg->shape[1] != (uint64_t)D || td->shape[0] != ea || td->shape[1] != ifull || td->shape[2] != (uint64_t)D ||
        ifull > (1u << 20) || (uint64_t)e0 + (uint64_t)E > ea || (uint64_t)i0 + (uint64_t)I > ifull) {
        RT_Q3VL_ERR("ERR_INVALID_ARG", "Q3VL_LOAD_MOE_FUSED_W4: need 16-bit gate_up [E_all, D, 2I_full] and down "
                    "[E_all, I_full, D] covering experts [e0, e0 + E) and rows [i0, i0 + I)");
        return false;
    }
    g->gu = tg, g->dn = td, g->gu_sh = &f->shards[tg->shard], g->dn_sh = &f->shards[td->shard];
    g->E = (uint32_t)E, g->I = (uint32_t)I, g->D = (uint32_t)D, g->e0 = (uint32_t)e0, g->i0 = (uint32_t)i0;
    g->I_full = (uint32_t)ifull;
    g->gu_words = rt_w4t_packed_words(2u * g->I, g->D);
    g->dn_words = rt_w4t_packed_words(g->D, g->I);
    g->gu_sc = (uint64_t)(2u * g->I) * (uint64_t)(g->D / 128u);
    g->dn_sc = (uint64_t)g->D * (uint64_t)(g->I / 128u);
    uint64_t need[4];
    if (__builtin_mul_overflow((uint64_t)g->E, g->gu_words, &need[0]) ||
        __builtin_mul_overflow((uint64_t)g->E, g->gu_sc, &need[1]) ||
        __builtin_mul_overflow((uint64_t)g->E, g->dn_words, &need[2]) ||
        __builtin_mul_overflow((uint64_t)g->E, g->dn_sc, &need[3]) ||
        !rt_l3_fits(dst[0], DT_U32, need[0]) || !rt_l3_fits(dst[1], DT_F32, need[1]) ||
        !rt_l3_fits(dst[2], DT_U32, need[2]) || !rt_l3_fits(dst[3], DT_F32, need[3]) ||
        rt_l3_overlap(dst[0], dst[1]) || rt_l3_overlap(dst[0], dst[2]) || rt_l3_overlap(dst[0], dst[3]) ||
        rt_l3_overlap(dst[1], dst[2]) || rt_l3_overlap(dst[1], dst[3]) || rt_l3_overlap(dst[2], dst[3])) {
        RT_Q3VL_ERR("ERR_INVALID_ARG", "Q3VL_LOAD_MOE_FUSED_W4: destination buffers too small or aliased");
        return false;
    }
    return true;
}

/* Scratch for one expert: raw window, its transpose, quantized codes and the non-finite flag. */
typedef struct {
    CUdeviceptr raw, tr, codes, err;
} RtQ3VlScratch;

/* Quantizes `rows` rows of the transposed window tr [rows, k] into codes / scales starting at row roff. */
static bool rt_q3vl_quant(RtState *st, RtStState *s, const RtQ3VlScratch *w, int sdt, CUdeviceptr scales,
                          uint32_t rows, uint32_t k, uint32_t roff, char *errcode, char *errbuf, size_t errsz) {
    uint32_t g128 = 128u;
    CUdeviceptr src = w->tr, codes = w->codes, err = w->err;
    void *qp[] = {&src, &sdt, &codes, &scales, &rows, &k, &g128, &roff, &err};
    return rt_st_launch(st, s->fn_quant, (uint64_t)rows * (k / g128) * 32u, qp, errcode, errbuf, errsz) > 0;
}

/* Packs the quantized codes [n, k] into dst. */
static bool rt_q3vl_pack(RtState *st, const RtQ3VlScratch *w, CUdeviceptr dst, uint32_t n, uint32_t k,
                         uint64_t words, char *errcode, char *errbuf, size_t errsz) {
    CUdeviceptr codes = w->codes;
    void *pp[] = {&codes, &dst, &n, &k, &k};
    return rt_st_launch(st, st->cu.fn_w4t_pack, words, pp, errcode, errbuf, errsz) > 0;
}

/* Loads local expert e (checkpoint expert e0 + e): gate / up column windows and down row window. */
static bool rt_q3vl_load_expert(RtState *st, RtStState *s, const RtQ3VlGeom *g, const RtQ3VlScratch *w,
                                RtSlot *const *dst, uint32_t e, char *errcode, char *errbuf, size_t errsz) {
    const uint64_t es = 2u, ge = (uint64_t)g->e0 + e, I = g->I, D = g->D, If = g->I_full;
    const uint64_t gu_row = 2u * If * es;                       /* one [D] row of the [D, 2I_full] expert slab */
    const uint64_t gu_off = g->gu_sh->data_off + g->gu->begin + ge * D * gu_row;
    const uint64_t dn_off = g->dn_sh->data_off + g->dn->begin + (ge * If + g->i0) * D * es;
    CUdeviceptr pgu = dst[0]->dev_ptr + (uint64_t)e * g->gu_words * 4u, sgu = dst[1]->dev_ptr + (uint64_t)e * g->gu_sc * 4u;
    CUdeviceptr pdn = dst[2]->dev_ptr + (uint64_t)e * g->dn_words * 4u, sdn = dst[3]->dev_ptr + (uint64_t)e * g->dn_sc * 4u;
    for (uint32_t half = 0; half < 2u; ++half) {                /* 0: gate columns, 1: up columns */
        uint64_t col = ((uint64_t)half * If + g->i0) * es;
        if (!rt_st_upload_strided_rows(st, s, g->gu_sh, gu_off, D, gu_row, col, I * es, I * es, w->raw, errcode, errbuf,
                                       errsz) ||
            !rt_q3vl_transpose(st, w->raw, w->tr, (uint32_t)D, (uint32_t)I, errcode, errbuf, errsz) ||
            !rt_q3vl_quant(st, s, w, g->gu_dt, sgu, (uint32_t)I, (uint32_t)D, half * (uint32_t)I, errcode, errbuf, errsz))
            return false;
    }
    if (!rt_q3vl_pack(st, w, pgu, 2u * (uint32_t)I, (uint32_t)D, g->gu_words, errcode, errbuf, errsz)) return false;
    return rt_st_upload(st, s, g->dn_sh, dn_off, I * D * es, w->raw, NULL, errcode, errbuf, errsz) &&
           rt_q3vl_transpose(st, w->raw, w->tr, (uint32_t)I, (uint32_t)D, errcode, errbuf, errsz) &&
           rt_q3vl_quant(st, s, w, g->dn_dt, sdn, (uint32_t)D, (uint32_t)I, 0u, errcode, errbuf, errsz) &&
           rt_q3vl_pack(st, w, pdn, (uint32_t)D, (uint32_t)I, g->dn_words, errcode, errbuf, errsz);
}

/* Reads back the non-finite flag after the whole layer (one sync per call). */
static bool rt_q3vl_check_flag(RtState *st, CUdeviceptr err, char *errcode, char *errbuf, size_t errsz) {
    uint32_t flag = 0;
    bool cp = st->cu.cuMemcpyDtoHAsync_v2 && st->cu.cuMemcpyDtoHAsync_v2(&flag, err, 4, st->cu.stream) == CUDA_SUCCESS;
    if (!cp || rt_cuda_sync(st) != CUDA_SUCCESS) {
        st->poisoned = true;
        RT_Q3VL_ERR("ERR_SESSION_POISONED", "Q3VL_LOAD_MOE_FUSED_W4: error-flag readback failed");
        return false;
    }
    if (flag) {
        RT_Q3VL_ERR("ERR_INVALID_ARG", "Q3VL_LOAD_MOE_FUSED_W4: non-finite expert weights");
        return false;
    }
    return true;
}

/* Q3VL_LOAD_MOE_FUSED_W4 fid gate_up_name down_name E I D gu_packed gu_scales dn_packed dn_scales e0 i0 */
static int rt_q3vl_load_moe_fused_w4(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.is_capturing) {
        RT_Q3VL_ERR("ERR_INVALID_ARG", "Q3VL_LOAD_MOE_FUSED_W4 is not allowed during CUDA Graph capture");
        return -1;
    }
    if (!rt_st_cuda_ok(st) || !rt_w4t_supported(st)) {
        RT_Q3VL_ERR("ERR_UNSUPPORTED", "Q3VL_LOAD_MOE_FUSED_W4 requires an sm_80+ CUDA device");
        return -1;
    }
    RtStState *s = rt_st_state(st);
    RtStFile *f = s ? rt_st_file(s, a[0]) : NULL;
    RtSlot *dst[4] = {NULL, NULL, NULL, NULL};
    if (!f || !rt_l3_slot(st, a[6], false, &dst[0]) || !rt_l3_slot(st, a[7], false, &dst[1]) ||
        !rt_l3_slot(st, a[8], false, &dst[2]) || !rt_l3_slot(st, a[9], false, &dst[3])) {
        RT_Q3VL_ERR("ERR_INVALID_ARG", "Q3VL_LOAD_MOE_FUSED_W4: invalid fid or destination handle");
        return -1;
    }
    RtQ3VlGeom g = {0};
    if (!rt_q3vl_geom(f, a, dst, &g, errcode, errbuf, errsz)) return -1;
    if (!rt_st_ensure_module(st, s, errcode, errbuf, errsz) || !rt_w4t_ensure_module(st, errcode, errbuf, errsz) ||
        !rt_q3vl_ensure_module(st, errcode, errbuf, errsz))
        return -1;
    const uint64_t win = (uint64_t)g.I * g.D * 2u;                     /* bytes of one 16-bit [I, D] window */
    const uint64_t code_words = (uint64_t)(2u * g.I) * (uint64_t)(g.D / 8u);
    RtQ3VlScratch w = {0, 0, 0, 0};
    size_t raw_a = 0, tr_a = 0, codes_a = 0, err_a = 0;
    bool ok = rt_cuda_alloc_dev(st, (size_t)win, &w.raw, &raw_a) && rt_cuda_alloc_dev(st, (size_t)win, &w.tr, &tr_a) &&
              rt_cuda_alloc_dev(st, (size_t)(code_words * 4u), &w.codes, &codes_a) &&
              rt_cuda_alloc_dev(st, 4, &w.err, &err_a);
    if (!ok) RT_Q3VL_ERR("ERR_OOM", "Q3VL_LOAD_MOE_FUSED_W4: temporary device buffer allocation failed");
    if (ok && st->cu.cuMemsetD32Async(w.err, 0u, 1, st->cu.stream) != CUDA_SUCCESS) {
        RT_Q3VL_ERR("ERR_CUDA", "Q3VL_LOAD_MOE_FUSED_W4: cuMemsetD32Async failed");
        ok = false;
    }
    for (uint32_t e = 0; ok && e < g.E; ++e) ok = rt_q3vl_load_expert(st, s, &g, &w, dst, e, errcode, errbuf, errsz);
    if (ok) {
        ok = rt_q3vl_check_flag(st, w.err, errcode, errbuf, errsz);
    } else if (!st->poisoned && (w.raw || w.tr || w.codes || w.err)) {
        (void)rt_cuda_sync(st);
    }
    if (w.raw) rt_cuda_free_dev(st, w.raw, raw_a);
    if (w.tr) rt_cuda_free_dev(st, w.tr, tr_a);
    if (w.codes) rt_cuda_free_dev(st, w.codes, codes_a);
    if (w.err) rt_cuda_free_dev(st, w.err, err_a);
    if (ok) s->tensors_loaded += 2u;
    return ok ? 1 : -1;
}

/* Returns 1 handled OK, -1 handled error, 0 not a Q3VL_ verb. */
static int rt_cuda_qwen3_vl_tp8_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks, char *payload,
                                             size_t psz, char *errcode, char *errbuf, size_t errsz) {
    (void)psz;
    if (strncmp(verb, "Q3VL_", 5) != 0) return 0;
    payload[0] = '\0';
    if (!rt_l3_supported(st)) {
        RT_Q3VL_ERR("ERR_UNSUPPORTED", "Q3VL verbs require an sm_80+ NVIDIA CUDA device");
        return -1;
    }
    if (strcmp(verb, "Q3VL_PREPARE") == 0 && ntoks == 3) return rt_q3vl_ensure_module(st, errcode, errbuf, errsz) ? 1 : -1;
    if (strcmp(verb, "Q3VL_LOAD_MOE_FUSED_W4") == 0 && ntoks == 3 + 12)
        return rt_q3vl_load_moe_fused_w4(st, toks + 3, errcode, errbuf, errsz);
    RT_Q3VL_ERR("ERR_PARSE", "unknown Q3VL verb or wrong argument count");
    return -1;
}

/* Session teardown: unloads the transpose module. */
static void rt_q3vl_cleanup(RtState *st) {
    RtQ3VlState *q = st ? (RtQ3VlState *)st->q3vl_state : NULL;
    if (!q) return;
    if (q->mod && st->cu.loaded && st->cu.cuModuleUnload && !st->poisoned &&
        !st->cu.is_capturing && !st->cu.capture_stuck) {
        (void)st->cu.cuModuleUnload(q->mod);
    } else if (q->mod && (st->cu.is_capturing || st->cu.capture_stuck)) {
        (void)rt_cublas_defer_stuck_handle((void *)q->mod);
    }
    free(q);
    st->q3vl_state = NULL;
}

#endif /* ALIEN_ML_RT_CUDA_QWEN3_VL_TP8_H */
