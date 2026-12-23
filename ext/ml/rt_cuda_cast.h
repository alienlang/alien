#ifndef ALIEN_ML_RT_CUDA_CAST_H
#define ALIEN_ML_RT_CUDA_CAST_H

#ifndef ALIEN_ML_HAVE_C9A_LEAVES
#error "rt_cuda_cast.h requires ALIEN_ML_HAVE_C9A_LEAVES and rt_c9a_cuda_leaves.o"
#endif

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

/* Pure-Alien PTX overlay (rt_cuda_cast_ptx.h) is emitted at build time by
 * ext/ml/kernels/emit_ml_ptx.aln from ext/ml/kernels/emit_cuda_cast.aln
 * (PTX 7.0, sm_80; all 6 bit-exact vectorized f32/bf16/f16 CAST kernels; zero .local). */
#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cuda_cast_ptx.h"
#else
static const char RT_CUDA_CAST_PTX[] = "";
#endif

#define RT_CUDA_CAST_NFN 6

#ifndef RT_CUDA_CAST_PTX_ONLY

/* Kernel index of a (src, dst) pair, in RT_CUDA_CAST_FN_NAMES order, or -1 when not a 16-bit float pair. */
extern int64_t c9a_cast(int64_t, int64_t, int64_t, int64_t, int64_t, void *, int64_t);
extern int64_t c9a_cache(const void *, int64_t, int64_t, int64_t, int64_t);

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
_Static_assert(sizeof(RtCudaCastEnt) == 72 && RT_CUDA_CAST_ENTS == 64 && RT_CUDA_CAST_NFN == 6 &&
               offsetof(RtCudaCastEnt, st) == 0 && offsetof(RtCudaCastEnt, ctx) == 8 &&
               offsetof(RtCudaCastEnt, mod) == 16 && offsetof(RtCudaCastEnt, fn) == 24, "cast cache ABI");
static RtCudaCastEnt g_rt_cuda_cast[RT_CUDA_CAST_ENTS];
static pthread_mutex_t g_rt_cuda_cast_mu = PTHREAD_MUTEX_INITIALIZER;

/* ALIEN_ML_CUDA_CAST=0 keeps the legacy half-module kernels (canonical-NaN cvt) for A/B checks. */
static bool rt_cuda_cast_enabled(void) {
    return rt_c9a_mode("ALIEN_ML_CUDA_CAST") != 0;
}

static int rt_cast_entry(const RtState *st, int op) {
    return (int)c9a_cache(g_rt_cuda_cast, sizeof(g_rt_cuda_cast), (uintptr_t)st, (uintptr_t)st->cu.ctx, op);
}

/* Copies st's functions for its current context; false when its module is not loaded. */
static bool rt_cuda_cast_lookup(const RtState *st, CUfunction *out) {
    pthread_mutex_lock(&g_rt_cuda_cast_mu);
    int i = rt_cast_entry(st, 0);
    if (i >= 0) memcpy(out, g_rt_cuda_cast[i].fn, sizeof(g_rt_cuda_cast[i].fn));
    pthread_mutex_unlock(&g_rt_cuda_cast_mu);
    return i >= 0;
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
    RtCudaCastEnt ent = {0};
    ent.st = st;
    ent.ctx = st->cu.ctx;
    ent.mod = mod;
    for (int i = 0; i < RT_CUDA_CAST_NFN; ++i) {
        if (st->cu.cuModuleGetFunction(&ent.fn[i], mod, RT_CUDA_CAST_FN_NAMES[i]) != CUDA_SUCCESS || !ent.fn[i]) {
            st->cu.cuModuleUnload(mod);
            return false;
        }
    }
    pthread_mutex_lock(&g_rt_cuda_cast_mu);
    /* A same-session entry left by an earlier context: that module died with its context. */
    int hit = rt_cast_entry(st, 1);
    /* A concurrent ensure already installed a live module for this context: keep it, drop ours. */
    bool dup = hit >= RT_CUDA_CAST_ENTS;
    if (hit >= 0 && !dup) g_rt_cuda_cast[hit] = ent;
    pthread_mutex_unlock(&g_rt_cuda_cast_mu);
    if (hit < 0 || dup) st->cu.cuModuleUnload(mod);
    return hit >= 0;
}

/* Drops st's entry and unloads its module (rt_cuda_shutdown, after every CUDA Graph is destroyed). */
static void rt_cuda_cast_unbind(RtState *st) {
    CUmodule mod = NULL;
    pthread_mutex_lock(&g_rt_cuda_cast_mu);
    int i = rt_cast_entry(st, 2);
    if (i >= 0) {
        if (g_rt_cuda_cast[i].ctx == st->cu.ctx) mod = g_rt_cuda_cast[i].mod;
        memset(&g_rt_cuda_cast[i], 0, sizeof(g_rt_cuda_cast[i]));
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
    uint64_t plan[3] = {0};
    int k = (int)c9a_cast(src, dst, in_p, out_p, n, plan, sizeof(plan));
    CUfunction fns[RT_CUDA_CAST_NFN];
    if (k < 0 || !rt_cuda_cast_enabled()) return 0;
    if (!rt_cuda_cast_lookup(st, fns) && (!rt_cuda_cast_ensure(st) || !rt_cuda_cast_lookup(st, fns))) return 0;
    if (n == 0) return 1;
    void *params[4] = { &in_p, &out_p, &plan[0], &n };
    CUresult r = st->cu.cuLaunchKernel(fns[k], plan[1], 1, 1, plan[2], 1, 1, 0, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) return rt_c9a_error(33, NULL, r, errcode, errbuf, errsz);
    st->cuda_launches++;
    return 1;
}

#endif /* RT_CUDA_CAST_PTX_ONLY */

#endif /* ALIEN_ML_RT_CUDA_CAST_H */
