#ifndef ALIEN_ML_RT_CUDA_CAST_H
#define ALIEN_ML_RT_CUDA_CAST_H

/* CR9-W1: first-class CUDA CAST between f32, bf16 and f16.
 *
 * Six grid-stride PTX 7.0 kernels convert 8 elements per thread iteration with 128-bit accesses on
 * the 16-bit side (two v4 accesses on the f32 side), then a grid-stride scalar tail covers the
 * remaining n % 8 elements, or all n when either pointer is not 16-byte aligned. Every result is
 * bit-identical to the CPU runtime (rt_f32_to_bf16, rt_f32_to_f16, rt_f16_to_f32, rt_bf16_to_f32 in
 * rt_common.h), not only on finite values:
 *   - f32 -> bf16 is the integer round-to-nearest-even of rt_f32_to_bf16 (subnormals round exactly,
 *     overflow rounds to Inf) and a NaN keeps its sign and top payload bits with the quiet bit set,
 *     the same as alien_dist_f32_to_bf16 on finite inputs;
 *   - f32 -> f16 uses cvt.rn (exact IEEE RNE, f16 subnormals and overflow to Inf) and replaces a NaN
 *     by sign | 0x7e00 | mant >> 13, where the bare cvt would emit the canonical 0x7fff;
 *   - f16 -> f32 widens exactly and quiets a NaN keeping its payload (sign | 0x7fc00000 | mant << 13);
 *   - bf16 -> f32 is the exact 16-bit shift; bf16 <-> f16 widen exactly to f32, then round once.
 * The module loads at CUDA init (module loads are illegal while a CUDA Graph is capturing), so the
 * same kernels serve eager CAST, PLAN_RUN (POP_CAST reaches rt_op_cast) and captured CGRAPH_RUN. */

#define RT_CAST_STR2(x) #x
#define RT_CAST_STR(x) RT_CAST_STR2(x)

/* f32 bits X -> bf16 bits Y (low 16 bits): integer RNE, NaN -> (X >> 16) | 0x40. Temps T, A, pred P. */
#define RT_CAST_PTX_F32_BF16(X, Y, T, A, P)                                                         \
    "  bfe.u32 " T ", " X ", 16, 1; add.u32 " T ", " T ", 32767; add.u32 " T ", " X ", " T ";\n"    \
    "  shr.u32 " Y ", " T ", 16; and.b32 " A ", " X ", 2147483647; setp.gt.u32 " P ", " A             \
    ", 2139095040;\n"                                                                               \
    "  shr.u32 " A ", " X ", 16; or.b32 " A ", " A ", 64; selp.b32 " Y ", " A ", " Y ", " P ";\n"

/* f32 bits X -> f16 bits Y (low 16 bits): cvt.rn, NaN -> sign | 0x7e00 | mant >> 13. Temps T, A, H (.b16), P. */
#define RT_CAST_PTX_F32_F16(X, Y, T, A, H, P)                                                       \
    "  cvt.rn.f16.f32 " H ", " X "; cvt.u32.u16 " Y ", " H ";\n"                                    \
    "  and.b32 " A ", " X ", 2147483647; setp.gt.u32 " P ", " A ", 2139095040;\n"                   \
    "  shr.u32 " A ", " X ", 13; and.b32 " A ", " A ", 1023; or.b32 " A ", " A ", 32256;\n"         \
    "  shr.u32 " T ", " X ", 16; and.b32 " T ", " T ", 32768; or.b32 " A ", " A ", " T ";\n"        \
    "  selp.b32 " Y ", " A ", " Y ", " P ";\n"

/* f16 value H (.b16) with zero-extended bits U -> f32 bits X: exact cvt, NaN quieted keeping the payload. */
#define RT_CAST_PTX_F16_F32(H, U, X, T, A, P)                                                       \
    "  cvt.f32.f16 " X ", " H "; and.b32 " A ", " U ", 32767; setp.gt.u32 " P ", " A ", 31744;\n"   \
    "  and.b32 " A ", " U ", 32768; shl.b32 " A ", " A ", 16; and.b32 " T ", " U ", 1023;\n"        \
    "  shl.b32 " T ", " T ", 13; or.b32 " A ", " A ", " T "; or.b32 " A ", " A ", 2143289344;\n"    \
    "  selp.b32 " X ", " A ", " X ", " P ";\n"

/* Shared entry prologue: %rd0 in, %rd1 out, %rd2 vector count (8 elements each), %rd3 n,
 * %rd4 global thread id, %rd5 grid stride, %rd6 loop index. */
#define RT_CAST_PTX_HEAD(NAME)                                                                      \
    ".visible .entry " NAME "(.param .u64 p_in, .param .u64 p_out, .param .u64 p_nvec, .param .u64 p_n) {\n" \
    "  .reg .pred %p<3>; .reg .b32 %r<40>; .reg .b16 %h<10>; .reg .u64 %rd<12>;\n"                  \
    "  ld.param.u64 %rd0, [p_in]; ld.param.u64 %rd1, [p_out];\n"                                    \
    "  ld.param.u64 %rd2, [p_nvec]; ld.param.u64 %rd3, [p_n];\n"                                    \
    "  mov.u32 %r0, %ctaid.x; mov.u32 %r1, %ntid.x; mov.u32 %r2, %tid.x; mov.u32 %r3, %nctaid.x;\n" \
    "  mul.wide.u32 %rd4, %r0, %r1; cvt.u64.u32 %rd7, %r2; add.u64 %rd4, %rd4, %rd7;\n"             \
    "  mul.wide.u32 %rd5, %r3, %r1; mov.u64 %rd6, %rd4;\n"                                          \
    "L_VEC:\n"                                                                                      \
    "  setp.ge.u64 %p0, %rd6, %rd2; @%p0 bra L_TAIL0;\n"

/* Vector loop step plus the scalar-tail prologue (index n8 + gtid, stride = grid). */
#define RT_CAST_PTX_MID                                                                             \
    "  add.u64 %rd6, %rd6, %rd5; bra L_VEC;\n"                                                      \
    "L_TAIL0:\n"                                                                                    \
    "  shl.b64 %rd7, %rd2, 3; add.u64 %rd6, %rd7, %rd4;\n"                                          \
    "L_TAIL:\n"                                                                                     \
    "  setp.ge.u64 %p0, %rd6, %rd3; @%p0 bra L_END;\n"

#define RT_CAST_PTX_TAIL                                                                            \
    "  add.u64 %rd6, %rd6, %rd5; bra L_TAIL;\n"                                                     \
    "L_END:\n"                                                                                      \
    "  ret;\n"                                                                                      \
    "}\n"

/* 32-bit source vector loads (two v4) and 16-bit destination vector store (one v4) of 8 elements. */
#define RT_CAST_PTX_LD32                                                                            \
    "  shl.b64 %rd7, %rd6, 5; add.u64 %rd8, %rd0, %rd7;\n"                                          \
    "  ld.global.nc.v4.b32 {%r4, %r5, %r6, %r7}, [%rd8];\n"                                         \
    "  ld.global.nc.v4.b32 {%r8, %r9, %r10, %r11}, [%rd8+16];\n"
#define RT_CAST_PTX_ST16                                                                            \
    "  prmt.b32 %r20, %r12, %r13, 0x5410; prmt.b32 %r21, %r14, %r15, 0x5410;\n"                     \
    "  prmt.b32 %r22, %r16, %r17, 0x5410; prmt.b32 %r23, %r18, %r19, 0x5410;\n"                     \
    "  shl.b64 %rd7, %rd6, 4; add.u64 %rd9, %rd1, %rd7;\n"                                          \
    "  st.global.v4.b32 [%rd9], {%r20, %r21, %r22, %r23};\n"
/* 16-bit source vector load (one v4, unpacked to %h0..%h7 and zero-extended %r12..%r19) and 32-bit
 * destination vector stores (two v4 of %r20..%r27). */
#define RT_CAST_PTX_LD16                                                                            \
    "  shl.b64 %rd7, %rd6, 4; add.u64 %rd8, %rd0, %rd7;\n"                                          \
    "  ld.global.nc.v4.b32 {%r4, %r5, %r6, %r7}, [%rd8];\n"                                         \
    "  mov.b32 {%h0, %h1}, %r4; mov.b32 {%h2, %h3}, %r5; mov.b32 {%h4, %h5}, %r6; mov.b32 {%h6, %h7}, %r7;\n" \
    "  and.b32 %r12, %r4, 65535; shr.u32 %r13, %r4, 16; and.b32 %r14, %r5, 65535; shr.u32 %r15, %r5, 16;\n" \
    "  and.b32 %r16, %r6, 65535; shr.u32 %r17, %r6, 16; and.b32 %r18, %r7, 65535; shr.u32 %r19, %r7, 16;\n"
#define RT_CAST_PTX_ST32                                                                            \
    "  shl.b64 %rd7, %rd6, 5; add.u64 %rd9, %rd1, %rd7;\n"                                          \
    "  st.global.v4.b32 [%rd9], {%r20, %r21, %r22, %r23};\n"                                        \
    "  st.global.v4.b32 [%rd9+16], {%r24, %r25, %r26, %r27};\n"

/* Scalar element access: f32 / 16-bit load into %r4 (and %h8), f32 / 16-bit store of %r12. */
#define RT_CAST_PTX_SLD32                                                                           \
    "  shl.b64 %rd7, %rd6, 2; add.u64 %rd8, %rd0, %rd7; ld.global.nc.b32 %r4, [%rd8];\n"
#define RT_CAST_PTX_SLD16                                                                           \
    "  shl.b64 %rd7, %rd6, 1; add.u64 %rd8, %rd0, %rd7; ld.global.nc.b16 %h8, [%rd8];\n"            \
    "  cvt.u32.u16 %r4, %h8;\n"
#define RT_CAST_PTX_SST16                                                                           \
    "  cvt.u16.u32 %h9, %r12; shl.b64 %rd7, %rd6, 1; add.u64 %rd9, %rd1, %rd7; st.global.b16 [%rd9], %h9;\n"
#define RT_CAST_PTX_SST32                                                                           \
    "  shl.b64 %rd7, %rd6, 2; add.u64 %rd9, %rd1, %rd7; st.global.b32 [%rd9], %r12;\n"

/* Per-lane conversion helpers over the fixed vector registers (input lane i: %r(4+i) for f32 sources,
 * %h(i) / %r(12+i) for 16-bit sources; output lane i: %r(12+i) for 16-bit, %r(20+i) for f32). */
#define RT_CAST_R(n) "%r" RT_CAST_STR(n)
#define RT_CAST_H(n) "%h" RT_CAST_STR(n)
#define RT_CAST_LANE_F32_BF16(i, o) RT_CAST_PTX_F32_BF16(RT_CAST_R(i), RT_CAST_R(o), "%r32", "%r33", "%p1")
#define RT_CAST_LANE_F32_F16(i, o) RT_CAST_PTX_F32_F16(RT_CAST_R(i), RT_CAST_R(o), "%r32", "%r33", "%h9", "%p1")
#define RT_CAST_LANE_F16_F32(h, u, o) RT_CAST_PTX_F16_F32(RT_CAST_H(h), RT_CAST_R(u), RT_CAST_R(o), "%r32", "%r33", "%p1")
#define RT_CAST_LANE_BF16_F32(u, o) "  shl.b32 " RT_CAST_R(o) ", " RT_CAST_R(u) ", 16;\n"

/* The 8 widening lanes of a 16-bit source vector into %r20..%r27. */
#define RT_CAST_WIDEN8_BF16                                                                         \
    RT_CAST_LANE_BF16_F32(12, 20) RT_CAST_LANE_BF16_F32(13, 21) RT_CAST_LANE_BF16_F32(14, 22)       \
    RT_CAST_LANE_BF16_F32(15, 23) RT_CAST_LANE_BF16_F32(16, 24) RT_CAST_LANE_BF16_F32(17, 25)       \
    RT_CAST_LANE_BF16_F32(18, 26) RT_CAST_LANE_BF16_F32(19, 27)
#define RT_CAST_WIDEN8_F16                                                                          \
    RT_CAST_LANE_F16_F32(0, 12, 20) RT_CAST_LANE_F16_F32(1, 13, 21) RT_CAST_LANE_F16_F32(2, 14, 22) \
    RT_CAST_LANE_F16_F32(3, 15, 23) RT_CAST_LANE_F16_F32(4, 16, 24) RT_CAST_LANE_F16_F32(5, 17, 25) \
    RT_CAST_LANE_F16_F32(6, 18, 26) RT_CAST_LANE_F16_F32(7, 19, 27)
/* The 8 narrowing lanes from f32 registers base..base+7 into %r12..%r19. */
#define RT_CAST_NARROW8(M, b0, b1, b2, b3, b4, b5, b6, b7)                                          \
    M(b0, 12) M(b1, 13) M(b2, 14) M(b3, 15) M(b4, 16) M(b5, 17) M(b6, 18) M(b7, 19)

static const char RT_CUDA_CAST_PTX[] =
    ".version 7.0\n"
    ".target sm_80\n"
    ".address_size 64\n"
    "\n"
    /* f32 -> bf16 */
    RT_CAST_PTX_HEAD("alien_cr9_cast_f32_bf16") RT_CAST_PTX_LD32
    RT_CAST_NARROW8(RT_CAST_LANE_F32_BF16, 4, 5, 6, 7, 8, 9, 10, 11)
    RT_CAST_PTX_ST16 RT_CAST_PTX_MID RT_CAST_PTX_SLD32 RT_CAST_LANE_F32_BF16(4, 12) RT_CAST_PTX_SST16 RT_CAST_PTX_TAIL
    /* f32 -> f16 */
    RT_CAST_PTX_HEAD("alien_cr9_cast_f32_f16") RT_CAST_PTX_LD32
    RT_CAST_NARROW8(RT_CAST_LANE_F32_F16, 4, 5, 6, 7, 8, 9, 10, 11)
    RT_CAST_PTX_ST16 RT_CAST_PTX_MID RT_CAST_PTX_SLD32 RT_CAST_LANE_F32_F16(4, 12) RT_CAST_PTX_SST16 RT_CAST_PTX_TAIL
    /* bf16 -> f32 */
    RT_CAST_PTX_HEAD("alien_cr9_cast_bf16_f32") RT_CAST_PTX_LD16 RT_CAST_WIDEN8_BF16
    RT_CAST_PTX_ST32 RT_CAST_PTX_MID RT_CAST_PTX_SLD16 "  shl.b32 %r12, %r4, 16;\n" RT_CAST_PTX_SST32 RT_CAST_PTX_TAIL
    /* f16 -> f32 */
    RT_CAST_PTX_HEAD("alien_cr9_cast_f16_f32") RT_CAST_PTX_LD16 RT_CAST_WIDEN8_F16
    RT_CAST_PTX_ST32 RT_CAST_PTX_MID RT_CAST_PTX_SLD16 RT_CAST_LANE_F16_F32(8, 4, 12) RT_CAST_PTX_SST32 RT_CAST_PTX_TAIL
    /* bf16 -> f16: exact widening to f32 (%r20..%r27), then one f16 rounding into %r12..%r19. */
    RT_CAST_PTX_HEAD("alien_cr9_cast_bf16_f16") RT_CAST_PTX_LD16 RT_CAST_WIDEN8_BF16
    RT_CAST_NARROW8(RT_CAST_LANE_F32_F16, 20, 21, 22, 23, 24, 25, 26, 27)
    RT_CAST_PTX_ST16 RT_CAST_PTX_MID RT_CAST_PTX_SLD16 "  shl.b32 %r5, %r4, 16;\n" RT_CAST_LANE_F32_F16(5, 12)
    RT_CAST_PTX_SST16 RT_CAST_PTX_TAIL
    /* f16 -> bf16: exact widening to f32 (%r20..%r27), then the bf16 RNE into %r12..%r19. */
    RT_CAST_PTX_HEAD("alien_cr9_cast_f16_bf16") RT_CAST_PTX_LD16 RT_CAST_WIDEN8_F16
    RT_CAST_NARROW8(RT_CAST_LANE_F32_BF16, 20, 21, 22, 23, 24, 25, 26, 27)
    RT_CAST_PTX_ST16 RT_CAST_PTX_MID RT_CAST_PTX_SLD16 RT_CAST_LANE_F16_F32(8, 4, 5) RT_CAST_LANE_F32_BF16(5, 12)
    RT_CAST_PTX_SST16 RT_CAST_PTX_TAIL;

#define RT_CUDA_CAST_NFN 6

#ifndef RT_CUDA_CAST_PTX_ONLY

/* Kernel index of a (src, dst) pair, in RT_CUDA_CAST_FN_NAMES order, or -1 when not a 16-bit float pair. */
static int rt_cuda_cast_fn_index(RtDtype src, RtDtype dst) {
    if (src == DT_F32 && dst == DT_BF16) return 0;
    if (src == DT_F32 && dst == DT_F16) return 1;
    if (src == DT_BF16 && dst == DT_F32) return 2;
    if (src == DT_F16 && dst == DT_F32) return 3;
    if (src == DT_BF16 && dst == DT_F16) return 4;
    if (src == DT_F16 && dst == DT_BF16) return 5;
    return -1;
}

static const char *const RT_CUDA_CAST_FN_NAMES[RT_CUDA_CAST_NFN] = {
    "alien_cr9_cast_f32_bf16", "alien_cr9_cast_f32_f16", "alien_cr9_cast_bf16_f32",
    "alien_cr9_cast_f16_f32",  "alien_cr9_cast_bf16_f16", "alien_cr9_cast_f16_bf16",
};

/* Per-session module cache keyed by (session, context): the module belongs to its entry and is
 * unloaded by rt_cuda_cast_unbind at CUDA shutdown, before the context goes away. */
typedef struct RtCudaCastEnt {
    const RtState *st;
    CUcontext ctx;
    CUmodule mod;
    CUfunction fn[RT_CUDA_CAST_NFN];
} RtCudaCastEnt;

#define RT_CUDA_CAST_ENTS 64
static RtCudaCastEnt g_rt_cuda_cast[RT_CUDA_CAST_ENTS];
static pthread_mutex_t g_rt_cuda_cast_mu = PTHREAD_MUTEX_INITIALIZER;

/* ALIEN_ML_CUDA_CAST=0 keeps the legacy half-module kernels (canonical-NaN cvt) for A/B checks. */
static bool rt_cuda_cast_enabled(void) {
    const char *e = getenv("ALIEN_ML_CUDA_CAST");
    return !(e && e[0] == '0' && !e[1]);
}

/* Copies st's functions for its current context; false when its module is not loaded. */
static bool rt_cuda_cast_lookup(const RtState *st, CUfunction *out) {
    bool ok = false;
    pthread_mutex_lock(&g_rt_cuda_cast_mu);
    for (int i = 0; i < RT_CUDA_CAST_ENTS && !ok; ++i) {
        if (g_rt_cuda_cast[i].st == st && g_rt_cuda_cast[i].mod && g_rt_cuda_cast[i].ctx == st->cu.ctx) {
            memcpy(out, g_rt_cuda_cast[i].fn, sizeof(g_rt_cuda_cast[i].fn));
            ok = true;
        }
    }
    pthread_mutex_unlock(&g_rt_cuda_cast_mu);
    return ok;
}

/* Loads the cast module for st outside any capture (at CUDA init and on demand). Returns false
 * without side effects when CUDA is unavailable, a capture is open, or all 64 entries belong to
 * other live sessions (the caller then keeps the legacy kernels). */
static bool rt_cuda_cast_ensure(RtState *st) {
    CUfunction probe[RT_CUDA_CAST_NFN];
    if (!st || !st->is_cuda || !st->cu.loaded) return false;
    if (rt_cuda_cast_lookup(st, probe)) return true;
    if (st->cu.is_capturing || !st->cu.cuModuleLoadDataEx || !st->cu.cuModuleGetFunction || !st->cu.cuModuleUnload)
        return false;
    CUmodule mod = NULL;
    if (st->cu.cuModuleLoadDataEx(&mod, RT_CUDA_CAST_PTX, 0, NULL, NULL) != CUDA_SUCCESS || !mod) return false;
    RtCudaCastEnt ent;
    memset(&ent, 0, sizeof(ent));
    ent.st = st;
    ent.ctx = st->cu.ctx;
    ent.mod = mod;
    for (int i = 0; i < RT_CUDA_CAST_NFN; ++i) {
        if (st->cu.cuModuleGetFunction(&ent.fn[i], mod, RT_CUDA_CAST_FN_NAMES[i]) != CUDA_SUCCESS || !ent.fn[i]) {
            st->cu.cuModuleUnload(mod);
            return false;
        }
    }
    int hit = -1;
    bool dup = false;
    pthread_mutex_lock(&g_rt_cuda_cast_mu);
    /* A same-session entry left by an earlier context: that module died with its context. */
    for (int i = 0; i < RT_CUDA_CAST_ENTS && hit < 0; ++i)
        if (g_rt_cuda_cast[i].st == st) hit = i;
    /* A concurrent ensure already installed a live module for this context: keep it, drop ours. */
    dup = hit >= 0 && g_rt_cuda_cast[hit].mod && g_rt_cuda_cast[hit].ctx == st->cu.ctx;
    for (int i = 0; i < RT_CUDA_CAST_ENTS && hit < 0; ++i)
        if (!g_rt_cuda_cast[i].st) hit = i;
    if (hit >= 0 && !dup) g_rt_cuda_cast[hit] = ent;
    pthread_mutex_unlock(&g_rt_cuda_cast_mu);
    if (hit < 0 || dup) st->cu.cuModuleUnload(mod);
    return hit >= 0;
}

/* Drops st's entry and unloads its module (rt_cuda_shutdown, after every CUDA Graph is destroyed). */
static void rt_cuda_cast_unbind(RtState *st) {
    CUmodule mod = NULL;
    pthread_mutex_lock(&g_rt_cuda_cast_mu);
    for (int i = 0; i < RT_CUDA_CAST_ENTS; ++i) {
        if (g_rt_cuda_cast[i].st == st) {
            if (g_rt_cuda_cast[i].ctx == st->cu.ctx) mod = g_rt_cuda_cast[i].mod;
            memset(&g_rt_cuda_cast[i], 0, sizeof(g_rt_cuda_cast[i]));
        }
    }
    pthread_mutex_unlock(&g_rt_cuda_cast_mu);
    if (mod) {
        bool can_cu = st && st->cu.loaded && !st->cu.is_capturing && !st->cu.capture_stuck;
        if (can_cu && st->cu.cuModuleUnload) {
            (void)st->cu.cuModuleUnload(mod);
        } else if (st && (st->cu.is_capturing || st->cu.capture_stuck)) {
            (void)rt_cublas_defer_stuck_handle((void *)mod);
        }
    }
}

/* Runs one f32 / bf16 / f16 cast of n elements from in_p into out_p on the session stream.
 * Returns 1 when launched (n == 0 launches nothing), 0 when the pair or the module is unavailable
 * (the caller keeps its fallback), -1 on a launch failure (errcode / errbuf set). */
static int rt_cuda_cast_launch(RtState *st, RtDtype src, RtDtype dst, CUdeviceptr in_p, CUdeviceptr out_p,
                               uint64_t n, char *errcode, char *errbuf, size_t errsz) {
    int k = rt_cuda_cast_fn_index(src, dst);
    CUfunction fns[RT_CUDA_CAST_NFN];
    if (k < 0 || !rt_cuda_cast_enabled()) return 0;
    if (!rt_cuda_cast_lookup(st, fns) && (!rt_cuda_cast_ensure(st) || !rt_cuda_cast_lookup(st, fns))) return 0;
    if (n == 0) return 1;
    bool aligned = ((in_p | out_p) & (CUdeviceptr)15) == 0;
    uint64_t nvec = aligned ? (n >> 3) : 0;
    uint64_t rest = n - (nvec << 3);
    uint64_t work = nvec > rest ? nvec : rest;
    unsigned int bx = 256u;
    unsigned int gx = rt_cuda_grid_1d_capped(work, bx);
    void *params[4] = { &in_p, &out_p, &nvec, &n };
    CUresult r = st->cu.cuLaunchKernel(fns[k], gx, 1u, 1u, bx, 1u, 1u, 0, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) {
        if (errcode) strcpy(errcode, "ERR_CUDA");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "CUDA cast launch failed: %d", (int)r);
        return -1;
    }
    st->cuda_launches++;
    return 1;
}

#endif /* RT_CUDA_CAST_PTX_ONLY */

#endif /* ALIEN_ML_RT_CUDA_CAST_H */
