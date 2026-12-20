#ifndef ALIEN_ML_RT_CUDA_QWEN3_TP8_H
#define ALIEN_ML_RT_CUDA_QWEN3_TP8_H

/* -------------------------------------------------------------------------
 * Wave 6: expert-parallel (EP) helper for the Qwen3-MoE TP x EP engine (lib/ml/qwen3_tp8.aln).
 *
 * Every rank routes every token over all E experts (the router and its input are replicated, so the top-K IDs and
 * weights are bit-identical on every rank) but holds only experts [e0, e0 + El). Q3_EP_LOCALIZE rewrites the global
 * top-K IDs into local slots: e0 <= id < e0 + El -> id - e0, anything else -> 0x7fffffff, which every Q3 MoE kernel
 * skips (e >= E). The local MoE then produces this rank's partial [T, D] sum and one all-reduce over the EP group
 * completes it. With a grouped-path workspace (dtmp, [T * K, D] f32) it also zeroes the rows of non-local pairs, since
 * the grouped down kernel writes only local rows and the top-K reduction sums all K rows.
 *
 * RPC verb (stream-ordered, CUDA-Graph capturable once the module is loaded, e.g. by Q3_EP_PREPARE):
 *   Q3_EP_PREPARE
 *   Q3_EP_LOCALIZE ids out dtmp|0 T K e0 El D
 *
 * RT_Q3EP_PTX is generated from the CUDA C reference source below (nvcc 12.8 -std=c++17 -arch=sm_80 -ptx -O3,
 * ".version" pinned to 7.0; tools/scripts/verify-ptx-repro.aln reproduces it; 0 stack, 0 spills on sm_80 / sm_90).
 * ------------------------------------------------------------------------- */

#if 0
---- q3ep_kernels.cu (CUDA C reference source of RT_Q3EP_PTX) ----
// Alien-ML Qwen3-MoE expert-parallel localize kernel (CUDA C reference source for RT_Q3EP_PTX).
// Device-only build: nvcc -std=c++17 -arch=sm_80 -ptx -O3 q3ep_kernels.cu, ".version" pinned to 7.0.

typedef unsigned int u32;
typedef unsigned long long u64;
typedef int i32;

static __device__ __forceinline__ u32 ep_sreg_tid() { u32 r; asm("mov.u32 %0, %%tid.x;" : "=r"(r)); return r; }
static __device__ __forceinline__ u32 ep_sreg_bx() { u32 r; asm("mov.u32 %0, %%ctaid.x;" : "=r"(r)); return r; }
static __device__ __forceinline__ u32 ep_sreg_by() { u32 r; asm("mov.u32 %0, %%ctaid.y;" : "=r"(r)); return r; }
static __device__ __forceinline__ u32 ep_sreg_nx() { u32 r; asm("mov.u32 %0, %%nctaid.x;" : "=r"(r)); return r; }
static __device__ __forceinline__ u32 ep_sreg_ny() { u32 r; asm("mov.u32 %0, %%nctaid.y;" : "=r"(r)); return r; }

extern "C" __global__ void __launch_bounds__(256)
q3ep_localize(const i32 *__restrict__ ids, i32 *__restrict__ out, float *__restrict__ dtmp,
              u32 total, u32 e0, u32 el, u32 D) {
    const u32 tid = ep_sreg_tid(), bx = ep_sreg_bx(), nx = ep_sreg_nx(), ny = ep_sreg_ny();
    for (u32 p = ep_sreg_by(); p < total; p += ny) {
        const u32 e = (u32)ids[p] - e0;  // wraps for ids < e0 (and negative ids), so one compare covers both bounds
        const bool local = e < el;
        if (bx == 0u && tid == 0u) out[p] = local ? (i32)e : 0x7fffffff;
        if (!local && dtmp) {
            float *row = dtmp + (u64)p * (u64)D;
            for (u32 i = bx * 256u + tid; i < D; i += nx * 256u) row[i] = 0.0f;
        }
    }
}
#endif

/* BEGIN GENERATED RT_Q3EP_PTX (from the q3ep_kernels.cu source above) */
static const char RT_Q3EP_PTX[] =
    ".version 7.0\n"
    ".target sm_80\n"
    ".address_size 64\n"
    ".visible .entry q3ep_localize(\n"
    "  .param .u64 q3ep_localize_param_0,\n"
    "  .param .u64 q3ep_localize_param_1,\n"
    "  .param .u64 q3ep_localize_param_2,\n"
    "  .param .u32 q3ep_localize_param_3,\n"
    "  .param .u32 q3ep_localize_param_4,\n"
    "  .param .u32 q3ep_localize_param_5,\n"
    "  .param .u32 q3ep_localize_param_6\n"
    ")\n"
    ".maxntid 256, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<15>;\n"
    "  .reg .b32   %r<43>;\n"
    "  .reg .b64   %rd<28>;\n"
    "  ld.param.u64   %rd7, [q3ep_localize_param_0];\n"
    "  ld.param.u64   %rd8, [q3ep_localize_param_1];\n"
    "  ld.param.u64   %rd9, [q3ep_localize_param_2];\n"
    "  ld.param.u32   %r18, [q3ep_localize_param_3];\n"
    "  ld.param.u32   %r19, [q3ep_localize_param_4];\n"
    "  ld.param.u32   %r20, [q3ep_localize_param_5];\n"
    "  ld.param.u32   %r21, [q3ep_localize_param_6];\n"
    "  mov.u32 %r22, %tid.x;\n"
    "  mov.u32 %r23, %ctaid.x;\n"
    "  mov.u32 %r24, %nctaid.x;\n"
    "  mov.u32 %r25, %nctaid.y;\n"
    "  mov.u32 %r38, %ctaid.y;\n"
    "  setp.ge.u32   %p1, %r38, %r18;\n"
    "  @%p1 bra   $L__BB0_16;\n"
    "  or.b32    %r27, %r23, %r22;\n"
    "  setp.eq.s32   %p2, %r27, 0;\n"
    "  shl.b32   %r28, %r23, 8;\n"
    "  add.s32   %r6, %r28, %r22;\n"
    "  shl.b32   %r7, %r24, 8;\n"
    "  @%p2 bra   $L__BB0_10;\n"
    "  setp.ne.s64   %p3, %rd9, 0;\n"
    "  @%p3 bra   $L__BB0_4;\n"
    "  bra.uni   $L__BB0_3;\n"
    "$L__BB0_4:\n"
    "  cvt.u64.u32   %rd1, %r21;\n"
    "  cvta.to.global.u64   %rd10, %rd7;\n"
    "  cvta.to.global.u64   %rd15, %rd9;\n"
    "$L__BB0_5:\n"
    "  cvt.u64.u32   %rd2, %r38;\n"
    "  mul.wide.u32   %rd11, %r38, 4;\n"
    "  add.s64   %rd12, %rd10, %rd11;\n"
    "  ld.global.nc.u32   %r29, [%rd12];\n"
    "  sub.s32   %r30, %r29, %r19;\n"
    "  setp.lt.u32   %p5, %r30, %r20;\n"
    "  @%p5 bra   $L__BB0_9;\n"
    "  setp.ge.u32   %p6, %r6, %r21;\n"
    "  @%p6 bra   $L__BB0_9;\n"
    "  mul.lo.s64   %rd3, %rd2, %rd1;\n"
    "  mov.u32   %r40, %r6;\n"
    "$L__BB0_8:\n"
    "  cvt.u64.u32   %rd13, %r40;\n"
    "  add.s64   %rd14, %rd3, %rd13;\n"
    "  shl.b64   %rd16, %rd14, 2;\n"
    "  add.s64   %rd17, %rd15, %rd16;\n"
    "  mov.u32   %r31, 0;\n"
    "  st.global.u32   [%rd17], %r31;\n"
    "  add.s32   %r40, %r40, %r7;\n"
    "  setp.lt.u32   %p7, %r40, %r21;\n"
    "  @%p7 bra   $L__BB0_8;\n"
    "$L__BB0_9:\n"
    "  cvt.u32.u64   %r32, %rd2;\n"
    "  add.s32   %r38, %r32, %r25;\n"
    "  setp.lt.u32   %p8, %r38, %r18;\n"
    "  @%p8 bra   $L__BB0_5;\n"
    "  bra.uni   $L__BB0_16;\n"
    "$L__BB0_3:\n"
    "  add.s32   %r38, %r38, %r25;\n"
    "  setp.lt.u32   %p4, %r38, %r18;\n"
    "  @%p4 bra   $L__BB0_3;\n"
    "  bra.uni   $L__BB0_16;\n"
    "$L__BB0_10:\n"
    "  cvta.to.global.u64   %rd18, %rd7;\n"
    "  cvta.to.global.u64   %rd21, %rd8;\n"
    "  cvta.to.global.u64   %rd5, %rd9;\n"
    "  cvt.u64.u32   %rd23, %r21;\n"
    "$L__BB0_11:\n"
    "  cvt.u64.u32   %rd4, %r38;\n"
    "  mul.wide.u32   %rd19, %r38, 4;\n"
    "  add.s64   %rd20, %rd18, %rd19;\n"
    "  ld.global.nc.u32   %r33, [%rd20];\n"
    "  sub.s32   %r34, %r33, %r19;\n"
    "  setp.lt.u32   %p9, %r34, %r20;\n"
    "  selp.b32   %r35, %r34, 2147483647, %p9;\n"
    "  add.s64   %rd22, %rd21, %rd19;\n"
    "  st.global.u32   [%rd22], %r35;\n"
    "  setp.eq.s64   %p10, %rd9, 0;\n"
    "  or.pred    %p11, %p10, %p9;\n"
    "  @%p11 bra   $L__BB0_15;\n"
    "  setp.ge.u32   %p12, %r6, %r21;\n"
    "  @%p12 bra   $L__BB0_15;\n"
    "  mul.lo.s64   %rd6, %rd4, %rd23;\n"
    "  mov.u32   %r42, %r6;\n"
    "$L__BB0_14:\n"
    "  cvt.u64.u32   %rd24, %r42;\n"
    "  add.s64   %rd25, %rd6, %rd24;\n"
    "  shl.b64   %rd26, %rd25, 2;\n"
    "  add.s64   %rd27, %rd5, %rd26;\n"
    "  mov.u32   %r36, 0;\n"
    "  st.global.u32   [%rd27], %r36;\n"
    "  add.s32   %r42, %r42, %r7;\n"
    "  setp.lt.u32   %p13, %r42, %r21;\n"
    "  @%p13 bra   $L__BB0_14;\n"
    "$L__BB0_15:\n"
    "  cvt.u32.u64   %r37, %rd4;\n"
    "  add.s32   %r38, %r37, %r25;\n"
    "  setp.lt.u32   %p14, %r38, %r18;\n"
    "  @%p14 bra   $L__BB0_11;\n"
    "$L__BB0_16:\n"
    "  ret;\n"
    "}\n";
/* END GENERATED RT_Q3EP_PTX */

typedef struct {
    CUmodule mod;
    CUfunction localize;
} RtQ3EpState;

#define RT_Q3EP_ERR(code, ...) do { strcpy(errcode, code); snprintf(errbuf, errsz, __VA_ARGS__); } while (0)

/* Loads the EP module once per session (never during a capture). */
static bool rt_q3ep_ensure_module(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    RtQ3EpState *q = (RtQ3EpState *)st->q3ep_state;
    if (q && q->mod) return true;
    if (st->cu.is_capturing) {
        RT_Q3EP_ERR("ERR_INVALID_ARG", "Q3_EP module must be loaded before CUDA Graph capture (Q3_EP_PREPARE)");
        return false;
    }
    if (!q) {
        q = (RtQ3EpState *)calloc(1, sizeof(*q));
        if (!q) {
            RT_Q3EP_ERR("ERR_OOM", "Q3_EP state allocation failed");
            return false;
        }
        st->q3ep_state = q;
    }
    CUmodule mod = NULL;
    if (st->cu.cuModuleLoadDataEx(&mod, RT_Q3EP_PTX, 0, NULL, NULL) != CUDA_SUCCESS || !mod ||
        st->cu.cuModuleGetFunction(&q->localize, mod, "q3ep_localize") != CUDA_SUCCESS) {
        if (mod && st->cu.cuModuleUnload) (void)st->cu.cuModuleUnload(mod);
        RT_Q3EP_ERR("ERR_CUDA", "Q3_EP module load failed");
        return false;
    }
    q->mod = mod;
    return true;
}

/* Q3_EP_LOCALIZE ids out dtmp|0 T K e0 El D */
static int rt_q3ep_localize(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *ids, *out, *dtmp;
    int T = 0, K = 0, e0 = 0, el = 0, D = 0;
    if (!rt_parse_int(a[3], &T) || !rt_parse_int(a[4], &K) || !rt_parse_int(a[5], &e0) || !rt_parse_int(a[6], &el) ||
        !rt_parse_int(a[7], &D) || T < 1 || T > (1 << 20) || K < 1 || K > 16 || e0 < 0 || e0 > 4096 || el < 1 ||
        el > 256 || D < 1 || D > 65536 ||
        !rt_l3_slot(st, a[0], false, &ids) || !rt_l3_slot(st, a[1], false, &out) || !rt_l3_slot(st, a[2], true, &dtmp)) {
        RT_Q3EP_ERR("ERR_INVALID_ARG", "Q3_EP_LOCALIZE expects ids out dtmp|0 T K(1..16) e0 El(1..256) D");
        return -1;
    }
    uint64_t total = (uint64_t)(uint32_t)T * (uint64_t)(uint32_t)K;
    if (total > 0x7fffffffu || !rt_l3_fits(ids, DT_I32, total) || !rt_l3_fits(out, DT_I32, total) ||
        rt_l3_overlap(ids, out) ||
        (dtmp && !rt_l3_fits(dtmp, DT_F32, total * (uint64_t)(uint32_t)D)) ||
        (dtmp && (rt_l3_overlap(dtmp, ids) || rt_l3_overlap(dtmp, out)))) {
        RT_Q3EP_ERR("ERR_INVALID_ARG", "Q3_EP_LOCALIZE: distinct i32 ids/out[T*K], f32 dtmp[T*K*D] required");
        return -1;
    }
    if (!rt_q3ep_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr pi = ids->dev_ptr, po = out->dev_ptr, pd = dtmp ? dtmp->dev_ptr : 0;
    uint32_t ut = (uint32_t)total, ue0 = (uint32_t)e0, uel = (uint32_t)el, ud = (uint32_t)D;
    void *params[] = {&pi, &po, &pd, &ut, &ue0, &uel, &ud};
    unsigned gx = dtmp ? (unsigned)((ud + 255u) / 256u) : 1u, gy = ut < 65535u ? (unsigned)ut : 65535u;
    if (gx > 16u) gx = 16u;
    RtQ3EpState *q = (RtQ3EpState *)st->q3ep_state;
    if (st->cu.cuLaunchKernel(q->localize, gx, gy, 1, 256, 1, 1, 0, st->cu.stream, params, NULL) != CUDA_SUCCESS) {
        RT_Q3EP_ERR("ERR_CUDA", "Q3_EP_LOCALIZE launch failed");
        return -1;
    }
    st->cuda_launches++;
    return 1;
}

/* Returns 1 handled OK, -1 handled error, 0 not a Q3_EP_ verb. */
static int rt_cuda_qwen3_tp8_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks, char *payload,
                                          size_t psz, char *errcode, char *errbuf, size_t errsz) {
    (void)psz;
    if (strncmp(verb, "Q3_EP_", 6) != 0) return 0;
    payload[0] = '\0';
    if (!rt_l3_supported(st)) {
        RT_Q3EP_ERR("ERR_UNSUPPORTED", "Q3_EP verbs require an sm_80+ NVIDIA CUDA device");
        return -1;
    }
    if (strcmp(verb, "Q3_EP_PREPARE") == 0 && ntoks == 3) return rt_q3ep_ensure_module(st, errcode, errbuf, errsz) ? 1 : -1;
    if (strcmp(verb, "Q3_EP_LOCALIZE") == 0 && ntoks == 3 + 8) return rt_q3ep_localize(st, toks + 3, errcode, errbuf, errsz);
    RT_Q3EP_ERR("ERR_PARSE", "unknown Q3_EP verb or wrong argument count");
    return -1;
}

/* Session teardown: unloads the EP module. */
static void rt_q3ep_cleanup(RtState *st) {
    RtQ3EpState *q = st ? (RtQ3EpState *)st->q3ep_state : NULL;
    if (!q) return;
    if (q->mod && st->cu.loaded && st->cu.cuModuleUnload && !st->poisoned &&
        !st->cu.is_capturing && !st->cu.capture_stuck) {
        (void)st->cu.cuModuleUnload(q->mod);
    } else if (q->mod && (st->cu.is_capturing || st->cu.capture_stuck)) {
        (void)rt_cublas_defer_stuck_handle((void *)q->mod);
    }
    free(q);
    st->q3ep_state = NULL;
}

#endif /* ALIEN_ML_RT_CUDA_QWEN3_TP8_H */
