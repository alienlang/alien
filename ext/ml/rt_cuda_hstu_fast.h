/* CR6-W2: shared-memory tiled Flash-style CUDA HSTU_ATTN_FWD and deterministic HSTU_ATTN_BWD.
 *
 * Part 1 (always): RT_CUDA_HSTU_FAST_PTX_SRC, a PTX 7.0 body (no .version header) that
 * rt_cuda_plan_ops.h appends to RT_CUDA_PLAN_RECSYS_PTX, so the kernels share that module's lazy
 * load, CUDA Graph rules and shutdown unload. Every entry has 0 stack frame and 0 spill bytes on
 * sm_80 / 86 / 90 / 100.
 *
 *   alien_hstu_ff_fwd_rN    block = (64-query tile, h, b), 256 threads. Q, K and V tiles of 64 rows
 *                           are staged in shared memory (all loads of a tile issued before its
 *                           stores); each thread computes a 4 x 4 block of S = Q K^T (rows 4ty + a,
 *                           keys tx + 16b) with 128-bit shared loads, applies scale, bias, SiLU, 1/N
 *                           and the masks, writes W to shared memory and accumulates O = W V for RPT
 *                           rows x 4 columns. Warp w owns rows 8w .. 8w + 7 in both phases, so W is
 *                           warp-private (bar.warp.sync only) and a warp skips the 16-key blocks and
 *                           4-key steps that are masked for all its rows (causal, past L).
 *   alien_hstu_ff_dq_rN     backward query pass (same tiling): recomputes S and dW = dO V^T,
 *                           dS = dW * norm * SiLU'(s) * scale and dQ = dS K. Bias gradients:
 *                           relative bias diagonals are summed per tile in a fixed order into a
 *                           per-block shared array, then flushed to a per-block partial row; a
 *                           dense per-(b, h) bias slice is written directly; a broadcast dense
 *                           bias writes per-(b, h) 64 x 64 tile partials.
 *   alien_hstu_ff_dkv_rN    backward key pass: 64 stationary keys, 32-query tiles; dV = W^T dO and
 *                           dK = dS^T Q from the same recomputed tiles.
 *   alien_hstu_ff_dbrel / alien_hstu_ff_dbdense   fixed-order reductions of those partials.
 *   alien_hstu_ff_prep      zeroes the output only when seq_offsets is malformed (otherwise every
 *                           row is written by the kernels above, so no memset is needed).
 *
 * rN is the column variant: r2 (D <= 32), r4 (D <= 64), r8 (D <= 128): every thread owns
 * RPT = N rows x one float4 column of the O / dQ / dK / dV tile. Each per-element epilogue is
 * instantiated per mode (bias none / rel / dense, f32 / bf16, tile crossing the causal diagonal or
 * not) and chosen once per tile. The few accumulation steps that cross the causal diagonal skip the
 * masked pairs instead of multiplying them by zero, so NaN / Inf inputs of masked pairs never leak
 * (exactly the CPU reference's NaN positions). No float atomics are used: every output element and
 * every bias gradient is summed in a fixed order, so the backward is deterministic run to run.
 *
 * Part 2 (with rt_common.h): per-session CUfunction table keyed on (RtState, CUcontext, CUmodule),
 * unbound by rt_cuda_shutdown.
 * Part 3 (RT_HSTU_FAST_HOST): host dispatch used by rt_cuda_op_hstu_fwd / rt_cuda_op_hstu_bwd. The bias
 * gradient workspace is a private tail of the backward output allocation, so its lifetime (eager,
 * caller CGRAPH capture or a plan's own capture) is exactly that of the tensor it belongs to.
 * ALIEN_ML_HSTU_FAST=0 disables the fast kernels (alien_pr_hstu_* path), 1 (default) picks per call
 * with the measured shape rule of rt_hstu_fast_prefer (CR7-W3), 2 always uses the fast kernels for an
 * eligible call and fails it when they are unavailable.
 *
 * CR8-W3 (Part 1b, RT_CUDA_HSTU_TC_PTX_SRC): bf16 calls with D % 8 == 0 and D <= 64 run Tensor-Core kernels
 * (mma.sync m16n8k16 bf16 -> f32) through the same parameters, workspace and reductions; ALIEN_ML_HSTU_TC=0
 * keeps the CR6 kernels, 1 (default) takes them for every eligible call, 2 fails an eligible call without them. */

#ifndef RT_CUDA_HSTU_FAST_PTX_DONE
#define RT_CUDA_HSTU_FAST_PTX_DONE 1

/* Pure-Alien PTX overlay (rt_cuda_hstu_fast_ptx.h) is emitted at build time by
 * ext/ml/kernels/emit_ml_ptx.aln from ext/ml/kernels/emit_hstu_fast.aln
 * (PTX 7.0, sm_80; 18 HSTU Fast FF + Tensor-Core MMA kernels; zero .local). */
#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cuda_hstu_fast_ptx.h"
#else
#define RT_CUDA_HSTU_FF_PTX_SRC ""
#define RT_CUDA_HSTU_TC_PTX_SRC ""
#endif

/* The body appended to RT_CUDA_PLAN_RECSYS_PTX: inside the runtime (rt_common.h included first) the CR6 and CR8
 * entries; a standalone include (the CR6 libc-only extractor) keeps exactly the 12 CR6 entries, and the CR8 test
 * certifies RT_CUDA_HSTU_TC_PTX_SRC on its own. */
#if defined(ALIEN_ML_RT_COMMON_H)
#define RT_CUDA_HSTU_FAST_PTX_SRC RT_CUDA_HSTU_FF_PTX_SRC RT_CUDA_HSTU_TC_PTX_SRC
#else
#define RT_CUDA_HSTU_FAST_PTX_SRC RT_CUDA_HSTU_FF_PTX_SRC
#endif

#endif /* RT_CUDA_HSTU_FAST_PTX_DONE */

/* -------------------------------------------------------------------------
 * Part 2: per-session function binding (needs rt_common.h; compiled with the PTX-only build too).
 * ------------------------------------------------------------------------- */
#if defined(ALIEN_ML_RT_COMMON_H) && !defined(RT_CUDA_HSTU_FAST_BIND_DONE)
#define RT_CUDA_HSTU_FAST_BIND_DONE 1

/* Column variants: r2 (D <= 32), r4 (D <= 64), r8 (D <= 128). */
#define RT_HSTU_FAST_NV 3

/* CR8-W3 Tensor-Core variants: t2 (D <= 32), t4 (D <= 64). */
#define RT_HSTU_TC_NV 2

typedef struct RtHstuFastFns {
    CUfunction fwd[RT_HSTU_FAST_NV], dq[RT_HSTU_FAST_NV], dkv[RT_HSTU_FAST_NV], dbrel, dbdense, prep;
    unsigned vmask; /* bit v: variant v got its dynamic shared-memory opt-in on this device */
    CUfunction tfwd[RT_HSTU_TC_NV], tdq[RT_HSTU_TC_NV], tdkv[RT_HSTU_TC_NV]; /* CR8-W3 */
    unsigned tmask; /* bit t: Tensor-Core variant t resolved and got its shared-memory opt-in */
    int sms, smem_sm; /* SM count and shared memory per SM (bytes); 0 when the driver cannot say */
} RtHstuFastFns;

/* Per-session function cache, same contract as g_rt_tbe_fast: rt_hstu_fast_bind refreshes a session's
 * entry on every load of the plan_recsys module, rt_hstu_fast_unbind drops it on rt_cuda_shutdown, and
 * an entry matches only while (st, context, module) is that live triple. An evicted or stale entry is
 * rebound on demand by rt_hstu_fast_select, so the 16-slot capacity bounds memory, never availability. */
typedef struct RtHstuFastEnt {
    const RtState *st;
    CUcontext ctx;
    CUmodule mod;
    RtHstuFastFns fn;
} RtHstuFastEnt;

#define RT_HSTU_FAST_ENTS 16
static RtHstuFastEnt g_rt_hstu_fast[RT_HSTU_FAST_ENTS];
static unsigned g_rt_hstu_fast_next;
static pthread_mutex_t g_rt_hstu_fast_mu = PTHREAD_MUTEX_INITIALIZER;

/* Tile row stride (bytes) and the largest dynamic shared memory each kernel of variant v can use
 * (the dQ pass adds the rel-bias diagonal array, at most 2 * 2048 - 1 floats). */
static inline unsigned rt_hstu_fast_tile(int v) { return 64u * 16u * (4u * (2u << v) + 1u); }
static inline unsigned rt_hstu_fast_vreg(int v) { return rt_hstu_fast_tile(v) > 17408u ? rt_hstu_fast_tile(v) : 17408u; }
static inline unsigned rt_hstu_fast_smem_fwd(int v) { return 3u * rt_hstu_fast_tile(v) + 17408u; }
static inline unsigned rt_hstu_fast_smem_dq(int v, unsigned nbl) {
    return 3u * rt_hstu_fast_tile(v) + rt_hstu_fast_vreg(v) + ((nbl * 4u + 15u) & ~15u);
}
static inline unsigned rt_hstu_fast_smem_dkv(int v) { return 3u * rt_hstu_fast_tile(v) + 18432u; }
#define RT_HSTU_FAST_MAX_NBL 4095u

/* Tensor-Core tiles (64 rows of 2 DP + 16 bytes) and the dynamic shared memory of each kernel: forward Q + two K / V
 * buffers; dQ Q, dO, K, V plus, for a rel bias, the 64 x 68 dS_raw staging tile and the diagonal array; dK / dV K,
 * V, Q, dO. */
static inline unsigned rt_hstu_tc_tile(int t) { return 64u * (t ? 144u : 80u); }
static inline unsigned rt_hstu_tc_smem_fwd(int t) { return 5u * rt_hstu_tc_tile(t); }
static inline unsigned rt_hstu_tc_smem_dq(int t, unsigned nbl) {
    return 4u * rt_hstu_tc_tile(t) + (nbl ? 17408u + ((nbl * 4u + 15u) & ~15u) : 0u);
}
static inline unsigned rt_hstu_tc_smem_dkv(int t) { return 4u * rt_hstu_tc_tile(t); }

/* ALIEN_ML_HSTU_TC: 0 = never the Tensor-Core kernels, 1 (default) = for every eligible bf16 call, 2 = like 1 but an
 * eligible call fails when they are unavailable. Applies only when the fast path itself runs (ALIEN_ML_HSTU_FAST). */
__attribute__((unused)) static int rt_hstu_tc_mode(void) {
    const char *e = getenv("ALIEN_ML_HSTU_TC");
    if (!e || !e[0]) return 1;
    if (e[0] == '0' && !e[1]) return 0;
    if (e[0] == '2' && !e[1]) return 2;
    return 1;
}

/* ALIEN_ML_HSTU_FAST: 0 = alien_pr_hstu_* kernels only, 1 (default) = fast kernels when eligible and
 * rt_hstu_fast_prefer expects them to win, 2 = fast kernels for every eligible call (an eligible call
 * fails instead of silently using the alien_pr_hstu_* kernels). */
__attribute__((unused)) static int rt_hstu_fast_mode(void) {
    const char *e = getenv("ALIEN_ML_HSTU_FAST");
    if (!e || !e[0]) return 1;
    if (e[0] == '0' && !e[1]) return 0;
    if (e[0] == '2' && !e[1]) return 2;
    return 1;
}

/* Opts the three kernels of variant v into their shared-memory sizes; false when the device (or a
 * driver without cuFuncSetAttribute) cannot give a block that much. */
__attribute__((unused)) static bool rt_hstu_fast_optin(RtState *st, const RtHstuFastFns *fn, int v) {
    CUresult (*set_attr)(CUfunction, int, int) = NULL;
    void *sym = st->cu.dl_handle ? dlsym(st->cu.dl_handle, "cuFuncSetAttribute") : NULL;
    memcpy(&set_attr, &sym, sizeof(set_attr));
    if (!set_attr) return false;
    /* 8 == CU_FUNC_ATTRIBUTE_MAX_DYNAMIC_SHARED_SIZE_BYTES. */
    return set_attr(fn->fwd[v], 8, (int)rt_hstu_fast_smem_fwd(v)) == CUDA_SUCCESS &&
           set_attr(fn->dq[v], 8, (int)rt_hstu_fast_smem_dq(v, RT_HSTU_FAST_MAX_NBL)) == CUDA_SUCCESS &&
           set_attr(fn->dkv[v], 8, (int)rt_hstu_fast_smem_dkv(v)) == CUDA_SUCCESS;
}

/* Resolves Tensor-Core variant t (optional entries: a module without them keeps the CR6 kernels) and opts it into its
 * largest shared memory (dQ with the largest rel-bias diagonal array). */
__attribute__((unused)) static bool rt_hstu_tc_resolve(RtState *st, RtHstuFastFns *fn, CUmodule mod, int t) {
    static const char *const tn[RT_HSTU_TC_NV] = { "t2", "t4" };
    char name[64];
    snprintf(name, sizeof(name), "alien_hstu_tc_fwd_%s", tn[t]);
    bool ok = st->cu.cuModuleGetFunction(&fn->tfwd[t], mod, name) == CUDA_SUCCESS && fn->tfwd[t];
    snprintf(name, sizeof(name), "alien_hstu_tc_dq_%s", tn[t]);
    ok = ok && st->cu.cuModuleGetFunction(&fn->tdq[t], mod, name) == CUDA_SUCCESS && fn->tdq[t];
    snprintf(name, sizeof(name), "alien_hstu_tc_dkv_%s", tn[t]);
    ok = ok && st->cu.cuModuleGetFunction(&fn->tdkv[t], mod, name) == CUDA_SUCCESS && fn->tdkv[t];
    CUresult (*set_attr)(CUfunction, int, int) = NULL;
    void *sym = ok && st->cu.dl_handle ? dlsym(st->cu.dl_handle, "cuFuncSetAttribute") : NULL;
    memcpy(&set_attr, &sym, sizeof(set_attr));
    /* 8 == CU_FUNC_ATTRIBUTE_MAX_DYNAMIC_SHARED_SIZE_BYTES. */
    return ok && set_attr && set_attr(fn->tfwd[t], 8, (int)rt_hstu_tc_smem_fwd(t)) == CUDA_SUCCESS &&
           set_attr(fn->tdq[t], 8, (int)rt_hstu_tc_smem_dq(t, RT_HSTU_FAST_MAX_NBL)) == CUDA_SUCCESS &&
           set_attr(fn->tdkv[t], 8, (int)rt_hstu_tc_smem_dkv(t)) == CUDA_SUCCESS;
}

/* Resolves the fast entries of a freshly loaded plan_recsys module for st (called by
 * rt_cuda_ensure_plan_recsys_mod, and by rt_hstu_fast_select on a miss) and opts each variant into its
 * shared memory. A module without them leaves st with no entry. Returns whether all 12 resolved; out
 * (optional) receives them even if a later bind evicts the entry. */
__attribute__((unused)) static bool rt_hstu_fast_bind(RtState *st, CUmodule mod, RtHstuFastFns *out) {
    static const char *const vn[RT_HSTU_FAST_NV] = { "r2", "r4", "r8" };
    RtHstuFastFns fn;
    memset(&fn, 0, sizeof(fn));
    bool ok = mod != NULL && st->cu.cuModuleGetFunction != NULL;
    char name[64];
    for (int v = 0; ok && v < RT_HSTU_FAST_NV; ++v) {
        snprintf(name, sizeof(name), "alien_hstu_ff_fwd_%s", vn[v]);
        ok = st->cu.cuModuleGetFunction(&fn.fwd[v], mod, name) == CUDA_SUCCESS && fn.fwd[v];
        snprintf(name, sizeof(name), "alien_hstu_ff_dq_%s", vn[v]);
        ok = ok && st->cu.cuModuleGetFunction(&fn.dq[v], mod, name) == CUDA_SUCCESS && fn.dq[v];
        snprintf(name, sizeof(name), "alien_hstu_ff_dkv_%s", vn[v]);
        ok = ok && st->cu.cuModuleGetFunction(&fn.dkv[v], mod, name) == CUDA_SUCCESS && fn.dkv[v];
    }
    ok = ok && st->cu.cuModuleGetFunction(&fn.dbrel, mod, "alien_hstu_ff_dbrel") == CUDA_SUCCESS && fn.dbrel;
    ok = ok && st->cu.cuModuleGetFunction(&fn.dbdense, mod, "alien_hstu_ff_dbdense") == CUDA_SUCCESS && fn.dbdense;
    ok = ok && st->cu.cuModuleGetFunction(&fn.prep, mod, "alien_hstu_ff_prep") == CUDA_SUCCESS && fn.prep;
    for (int v = 0; ok && v < RT_HSTU_FAST_NV; ++v)
        if (rt_hstu_fast_optin(st, &fn, v)) fn.vmask |= 1u << v;
    for (int t = 0; ok && t < RT_HSTU_TC_NV; ++t)
        if (rt_hstu_tc_resolve(st, &fn, mod, t)) fn.tmask |= 1u << t;
    /* 16 == MULTIPROCESSOR_COUNT, 81 == MAX_SHARED_MEMORY_PER_MULTIPROCESSOR (for the dispatch rule). */
    if (ok && st->cu.cuDeviceGetAttribute &&
        (st->cu.cuDeviceGetAttribute(&fn.sms, 16, st->cu.dev) != CUDA_SUCCESS ||
         st->cu.cuDeviceGetAttribute(&fn.smem_sm, 81, st->cu.dev) != CUDA_SUCCESS || fn.sms < 0 || fn.smem_sm < 0))
        fn.sms = fn.smem_sm = 0;
    pthread_mutex_lock(&g_rt_hstu_fast_mu);
    int hit = -1;
    for (int i = 0; i < RT_HSTU_FAST_ENTS && hit < 0; ++i)
        if (g_rt_hstu_fast[i].st == st) hit = i;
    for (int i = 0; i < RT_HSTU_FAST_ENTS && hit < 0 && ok; ++i)
        if (!g_rt_hstu_fast[i].st) hit = i;
    if (hit < 0 && ok) hit = (int)(g_rt_hstu_fast_next++ % RT_HSTU_FAST_ENTS);
    if (hit >= 0) {
        g_rt_hstu_fast[hit].st = ok ? st : NULL;
        g_rt_hstu_fast[hit].ctx = ok ? st->cu.ctx : NULL;
        g_rt_hstu_fast[hit].mod = ok ? mod : NULL;
        g_rt_hstu_fast[hit].fn = fn;
    }
    pthread_mutex_unlock(&g_rt_hstu_fast_mu);
    if (ok && out) *out = fn;
    return ok;
}

/* Drops every entry of st (rt_cuda_shutdown, before its modules and context go away). */
__attribute__((unused)) static void rt_hstu_fast_unbind(const RtState *st) {
    pthread_mutex_lock(&g_rt_hstu_fast_mu);
    for (int i = 0; i < RT_HSTU_FAST_ENTS; ++i)
        if (g_rt_hstu_fast[i].st == st) memset(&g_rt_hstu_fast[i], 0, sizeof(g_rt_hstu_fast[i]));
    pthread_mutex_unlock(&g_rt_hstu_fast_mu);
}

/* Copies st's fast functions when they belong to its current context and plan_recsys module. */
__attribute__((unused)) static bool rt_hstu_fast_lookup(const RtState *st, RtHstuFastFns *out) {
    bool ok = false;
    pthread_mutex_lock(&g_rt_hstu_fast_mu);
    for (int i = 0; i < RT_HSTU_FAST_ENTS && !ok; ++i) {
        if (g_rt_hstu_fast[i].st == st && g_rt_hstu_fast[i].mod && g_rt_hstu_fast[i].mod == st->cu.plan_recsys_mod &&
            g_rt_hstu_fast[i].ctx == st->cu.ctx) {
            *out = g_rt_hstu_fast[i].fn;
            ok = true;
        }
    }
    pthread_mutex_unlock(&g_rt_hstu_fast_mu);
    return ok;
}

#endif /* RT_CUDA_HSTU_FAST_BIND_DONE */

/* -------------------------------------------------------------------------
 * Part 3: host dispatch (RT_HSTU_FAST_HOST; needs the rt_cuda_plan_ops.h launch helpers and RtPrHstuGeo).
 * ------------------------------------------------------------------------- */
#if defined(RT_HSTU_FAST_HOST) && defined(RT_CUDA_HSTU_FAST_BIND_DONE) && !defined(RT_CUDA_HSTU_FAST_HOST_DONE)
#define RT_CUDA_HSTU_FAST_HOST_DONE 1

/* Upper bound of the bias-gradient workspace carried behind the packed [dQ | dK | dV | d_bias] output. */
#define RT_HSTU_FAST_MAX_SCRATCH ((int64_t)256 * 1024 * 1024)

/* Inputs of one fast HSTU call (already validated by rt_pr_hstu_check). */
typedef struct RtHstuFastArgs {
    const RtSlot *dO, *Q, *K, *V, *offs, *bias;
    const RtPrHstuGeo *g;
    int64_t B, total_L, H, D, max_S;
    double scale;
    int64_t norm_mode, causal;
} RtHstuFastArgs;

/* Launch plan: variant, grid, partial / scratch sizes (floats) and the 23 kernel parameters' storage. */
typedef struct RtHstuFastPlan {
    int v;
    unsigned gx, nbl;
    int64_t ntiles, scratch, gq;
    CUdeviceptr pq, pk, pv, po, pb, pout, pdo, paux;
    int32_t totL, Hi, Di, mS, bm, bH, dBb, dHb, nm, ca, bf, o64, vec, gqi, Bi;
    float fs;
    void *params[23];
} RtHstuFastPlan;

static inline bool rt_hstu_fast_al(CUdeviceptr p, unsigned a) { return (p & (CUdeviceptr)(a - 1u)) == 0; }

/* Shape gate shared by both directions: a real driver, 1 <= D <= 128, B >= 1, total_L <= 2^30 (32-bit row
 * math in the kernels) and, for a rel bias, max_S <= 2048 (the dQ pass keeps the diagonal array in
 * shared memory). Fills the plan's variant, grid and dims. */
static bool rt_hstu_fast_shape(const RtState *st, const RtHstuFastArgs *a, RtHstuFastPlan *p) {
    memset(p, 0, sizeof(*p));
    if (st->cu.is_mock || a->D < 1 || a->D > 128 || a->B < 1 || a->total_L < 1 || a->total_L > ((int64_t)1 << 30) ||
        a->g->n_qkv == 0 || (a->g->bmode == 1 && a->max_S > 2048))
        return false;
    p->v = a->D <= 32 ? 0 : a->D <= 64 ? 1 : 2;
    int64_t lcap = a->max_S > 0 ? (a->max_S < a->total_L ? a->max_S : a->total_L) : a->total_L;
    int64_t tiles = (lcap + 63) / 64;
    p->gx = (unsigned)(tiles < 1 ? 1 : tiles > 65535 ? 65535 : tiles);
    p->gq = (a->max_S + 63) / 64;
    p->nbl = a->g->bmode == 1 ? (unsigned)(2 * a->max_S - 1) : 0u;
    unsigned al = a->Q->dtype == DT_BF16 ? 8u : 16u;
    bool vec = (a->D & 3) == 0 && rt_hstu_fast_al(a->Q->dev_ptr, al) && rt_hstu_fast_al(a->K->dev_ptr, al) &&
               rt_hstu_fast_al(a->V->dev_ptr, al) && (!a->dO || rt_hstu_fast_al(a->dO->dev_ptr, al));
    p->totL = (int32_t)a->total_L; p->Hi = (int32_t)a->H; p->Di = (int32_t)a->D; p->mS = (int32_t)a->max_S;
    p->bm = a->g->bmode; p->bH = a->g->biasH; p->dBb = a->g->dBb; p->dHb = a->g->dHb;
    p->nm = (int32_t)a->norm_mode; p->ca = (int32_t)a->causal; p->bf = a->Q->dtype == DT_BF16;
    p->o64 = a->offs->dtype == DT_I64; p->vec = vec; p->gqi = (int32_t)p->gq; p->fs = (float)a->scale;
    p->pq = a->Q->dev_ptr; p->pk = a->K->dev_ptr; p->pv = a->V->dev_ptr; p->po = a->offs->dev_ptr;
    p->pb = a->bias ? a->bias->dev_ptr : (CUdeviceptr)0; p->pdo = a->dO ? a->dO->dev_ptr : (CUdeviceptr)0;
    void *pp[23] = { &p->pq, &p->pk, &p->pv, &p->po, &p->pb, &p->pout, &p->pdo, &p->paux, &p->totL, &p->Hi, &p->Di,
                     &p->mS, &p->bm, &p->bH, &p->dBb, &p->dHb, &p->nm, &p->ca, &p->bf, &p->o64, &p->vec, &p->gqi, &p->fs };
    memcpy(p->params, pp, sizeof(pp));
    return true;
}

/* Resolves the fast functions for an eligible call. Returns 1 (use them), 0 (alien_pr_hstu_* path) or -1
 * (strict mode: eligible but unavailable, error set). */
static int rt_hstu_fast_select(RtState *st, bool eligible, int v, RtHstuFastFns *fn,
                               char *errcode, char *errbuf, size_t errsz) {
    int mode = rt_hstu_fast_mode();
    if (mode == 0 || !eligible) return 0;
    bool have = rt_hstu_fast_lookup(st, fn);
    /* Miss with a resident module (evicted or stale entry): resolve again, like rt_tbe_fast_select. */
    if (!have && st->cu.plan_recsys_mod) have = rt_hstu_fast_bind(st, st->cu.plan_recsys_mod, fn);
    if (have && (fn->vmask & (1u << v))) return 1;
    if (mode == 2) {
        rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_CUDA", "ALIEN_ML_HSTU_FAST=2: fast HSTU kernels unavailable");
        return -1;
    }
    return 0;
}

/* CR7-W3 auto dispatch (ALIEN_ML_HSTU_FAST=1), from an A100 grid of 70+ shapes (bench_cr7_zerocopy_dl.aln).
 * The fast kernels give every (64-query tile, h, b) one block and win from 1.1x on tiny shapes to 2.8x on
 * large ones, with two measured exceptions, both on sparse tiles (longest sequence well under 64 rows):
 *  A. the r8 variant (D > 64) keeps one block per SM resident; with more blocks than SMs and sequences of
 *     at most 24 rows its extra waves cost more than they save (0.66x..0.92x forward and backward);
 *  B. a backward with a bias gradient adds one launch (the fixed-order reduction or the slice memset):
 *     with sequences of at most 20 rows and fewer than 128 (b, h) pairs to amortize it, 0.62x..0.96x.
 * The longest sequence is estimated host-side (offsets stay on the device) as twice the mean length,
 * capped by max_S and total_L. */
#define RT_HSTU_AUTO_WAVE_SEQ 24
#define RT_HSTU_AUTO_BIAS_SEQ 20
#define RT_HSTU_AUTO_BIAS_BH 128

/* Estimated longest sequence: min(max_S, total_L, 2 * ceil(total_L / B)); B >= 1 and total_L >= 1. */
static int64_t rt_hstu_fast_seq_est(const RtHstuFastArgs *a) {
    int64_t s = a->max_S > 0 && a->max_S < a->total_L ? a->max_S : a->total_L;
    int64_t m = 2 * ((a->total_L - 1) / a->B + 1);
    return m < s ? m : s;
}

/* True when the fast kernels are expected to beat the alien_pr_hstu_* kernels for this call (rules A, B
 * above). Pure: depends only on the shape, the plan's variant and grid, and the device's SM resources. */
static bool rt_hstu_fast_prefer(const RtHstuFastArgs *a, const RtHstuFastPlan *p, const RtHstuFastFns *fn, bool bwd) {
    int64_t seq = rt_hstu_fast_seq_est(a), bh = 0, blocks = 0;
    bool big = __builtin_mul_overflow(a->B, a->H, &bh) || __builtin_mul_overflow(bh, (int64_t)p->gx, &blocks);
    if (p->v == 2 && seq <= RT_HSTU_AUTO_WAVE_SEQ && fn->sms > 0 && fn->smem_sm > 0) {
        unsigned dq = rt_hstu_fast_smem_dq(p->v, p->nbl), dkv = rt_hstu_fast_smem_dkv(p->v);
        unsigned smem = (bwd ? (dq > dkv ? dq : dkv) : rt_hstu_fast_smem_fwd(p->v)) + 1024u; /* + per-block reserve */
        if ((unsigned)fn->smem_sm / smem <= 1u && (big || blocks > fn->sms)) return false;
    }
    return !(bwd && p->bm != 0 && seq <= RT_HSTU_AUTO_BIAS_SEQ && !big && bh < RT_HSTU_AUTO_BIAS_BH);
}

/* CR8-W3: Tensor-Core variant of an eligible call (bf16, D % 8 == 0, D <= 64, no dense bias, 16-byte aligned Q / K /
 * V / dO), or -1. */
static int rt_hstu_tc_variant(const RtHstuFastArgs *a) {
    if (a->Q->dtype != DT_BF16 || (a->D & 7) != 0 || a->D > 64 || a->g->bmode == 2 ||
        !rt_hstu_fast_al(a->Q->dev_ptr, 16u) || !rt_hstu_fast_al(a->K->dev_ptr, 16u) ||
        !rt_hstu_fast_al(a->V->dev_ptr, 16u) || (a->dO && !rt_hstu_fast_al(a->dO->dev_ptr, 16u)))
        return -1;
    return a->D <= 32 ? 0 : 1;
}

/* Decides the Tensor-Core path after a successful rt_hstu_fast_select: 1 = use variant *tv, 0 = the CR6 kernels,
 * -1 = ALIEN_ML_HSTU_TC=2 and an eligible call cannot get them (error set). */
static int rt_hstu_tc_pick(const RtHstuFastArgs *a, const RtHstuFastFns *fn, int *tv,
                           char *errcode, char *errbuf, size_t errsz) {
    int mode = rt_hstu_tc_mode();
    *tv = mode ? rt_hstu_tc_variant(a) : -1;
    if (*tv < 0) return 0;
    if (fn->tmask & (1u << *tv)) return 1;
    if (mode == 2) {
        rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_CUDA", "ALIEN_ML_HSTU_TC=2: Tensor-Core HSTU kernels unavailable");
        return -1;
    }
    return 0;
}

/* Zeroes n32 words at out unless the offsets are well formed (then the fast kernels write every row). */
static bool rt_hstu_fast_prep(RtState *st, const RtHstuFastFns *fn, RtHstuFastPlan *p, CUdeviceptr out, uint64_t n32,
                              char *errcode, char *errbuf, size_t errsz) {
    CUdeviceptr pout = out;
    uint64_t n = n32;
    int32_t lim = p->bm != 0;
    void *pp[8] = { &p->po, &pout, &n, &p->totL, &p->Bi, &p->mS, &lim, &p->o64 };
    uint64_t want = (n32 + 255u) / 256u;
    unsigned gx = (unsigned)(want < 1u ? 1u : want > 128u ? 128u : want);
    return rt_pr_launch(st, fn->prep, gx, 1u, 1u, 256u, 1u, 0u, pp, "HSTU fast prep", errcode, errbuf, errsz);
}

/* Fast HSTU_ATTN_FWD into the zero-or-written output out (Q's dtype). Returns 1 when launched, 0 when
 * the alien_pr_hstu_fwd kernel must run, -1 on error. */
static int rt_hstu_fast_fwd(RtState *st, const RtHstuFastArgs *a, CUdeviceptr out, char *errcode, char *errbuf, size_t errsz) {
    RtHstuFastPlan p;
    bool eligible = rt_hstu_fast_shape(st, a, &p);
    RtHstuFastFns fn;
    int sel = rt_hstu_fast_select(st, eligible, p.v, &fn, errcode, errbuf, errsz);
    if (sel <= 0) return sel;
    int tv = -1, tc = rt_hstu_tc_pick(a, &fn, &tv, errcode, errbuf, errsz); /* CR8-W3 */
    if (tc < 0) return -1;
    if (!tc && rt_hstu_fast_mode() == 1 && !rt_hstu_fast_prefer(a, &p, &fn, false)) return 0; /* CR7-W3 */
    p.Bi = (int32_t)a->B;
    p.pout = out;
    /* An odd bf16 element count ends mid-word: zero it with the byte-exact memset instead of the prep kernel. */
    uint64_t nbytes = (uint64_t)a->g->n_qkv * (a->Q->dtype == DT_BF16 ? 2u : 4u);
    bool zeroed = (nbytes & 3u) == 0 ? rt_hstu_fast_prep(st, &fn, &p, out, nbytes / 4u, errcode, errbuf, errsz)
                                     : rt_pr_zero_bytes(st, out, (size_t)nbytes, errcode, errbuf, errsz);
    CUfunction f = tc ? fn.tfwd[tv] : fn.fwd[p.v];
    unsigned threads = tc ? 128u : 256u, smem = tc ? rt_hstu_tc_smem_fwd(tv) : rt_hstu_fast_smem_fwd(p.v);
    if (!zeroed || !rt_pr_launch(st, f, p.gx, (unsigned int)a->H, (unsigned int)a->B, threads, 1u, smem, p.params,
                                 tc ? "HSTU_ATTN_FWD tensor-core" : "HSTU_ATTN_FWD fast", errcode, errbuf, errsz))
        return -1;
    return 1;
}

/* Bias-gradient workspace (floats) of the dQ pass: rel partial rows [H * B * gx][2 max_S - 1] (gx lowered
 * to fit the cap), dense broadcast tile partials [B * H][ntiles][64 * 64], none for a dense per-(b, h)
 * slice. False when it cannot fit RT_HSTU_FAST_MAX_SCRATCH. */
static bool rt_hstu_fast_scratch(const RtHstuFastArgs *a, RtHstuFastPlan *p) {
    int64_t bh = a->B * a->H, cap = RT_HSTU_FAST_MAX_SCRATCH / 4;
    p->ntiles = a->causal ? p->gq * (p->gq + 1) / 2 : p->gq * p->gq;
    p->scratch = 0;
    if (p->bm == 1) {
        int64_t row = bh * (int64_t)p->nbl, gmax = row > 0 ? cap / row : 0;
        if (gmax < 1) return false;
        if ((int64_t)p->gx > gmax) p->gx = (unsigned)gmax;
        p->scratch = row * (int64_t)p->gx;
    } else if (p->bm == 2 && !(p->dBb && p->dHb)) {
        if (p->ntiles > cap / 4096 || bh > cap / 4096 / p->ntiles) return false;
        p->scratch = bh * p->ntiles * 4096;
    }
    return true;
}

/* Allocates the packed f32 [dQ | dK | dV | d_bias] output with the workspace as a private tail: numel /
 * nbytes describe only the gradients, alloc_bytes the whole block, so freeing, pooling and plan capture
 * move the workspace with the tensor it belongs to (its lifetime covers every launch that uses it). */
static int rt_hstu_fast_alloc_out(RtState *st, int64_t total, int64_t scratch, uint64_t *out_h, int64_t *tail_off,
                                  char *errcode, char *errbuf, size_t errsz) {
    int64_t off = (total + 3) & ~(int64_t)3, all = off + scratch;
    int slot = rt_alloc_slot_ex(st, DT_F32, scratch > 0 ? all : total, false, out_h, errbuf, errsz);
    if (slot < 0) {
        rt_cuda_plan_err(errcode, NULL, 0, "ALLOC_FAIL", "");
        return -1;
    }
    RtSlot *s = &st->slots[slot];
    if (scratch > 0) {
        size_t keep = (size_t)total * 4u;
        if (st->active_bytes >= s->nbytes - keep) st->active_bytes -= s->nbytes - keep;
        s->numel = total;
        s->nbytes = keep;
    }
    *tail_off = off;
    return slot;
}

/* The two backward passes and the bias-gradient reduction (stream-ordered, capture-safe). */
static bool rt_hstu_fast_bwd_launch(RtState *st, const RtHstuFastFns *fn, RtHstuFastPlan *p, const RtHstuFastArgs *a,
                                    int tv, CUdeviceptr base, int64_t tail_off, char *errcode, char *errbuf, size_t errsz) {
    int64_t n = a->g->n_qkv;
    CUdeviceptr dbias = base + (CUdeviceptr)((size_t)n * 12u), tail = base + (CUdeviceptr)((size_t)tail_off * 4u);
    p->pout = base;
    p->paux = p->bm == 1 || p->scratch > 0 ? tail : p->bm == 2 ? dbias : (CUdeviceptr)0;
    unsigned gy = (unsigned)a->H, gz = (unsigned)a->B;
    if (!rt_hstu_fast_prep(st, fn, p, base, (uint64_t)n * 3u, errcode, errbuf, errsz)) return false;
    /* A per-(b, h) dense slice is written only inside each sequence: zero the rest first. */
    if (p->bm == 2 && p->scratch == 0 &&
        !rt_pr_zero_bytes(st, dbias, (size_t)a->g->bias_numel * 4u, errcode, errbuf, errsz))
        return false;
    /* tv >= 0: the CR8-W3 Tensor-Core passes (128 threads), same parameters and bias-gradient workspace. */
    bool tc = tv >= 0;
    CUfunction fq = tc ? fn->tdq[tv] : fn->dq[p->v], fk = tc ? fn->tdkv[tv] : fn->dkv[p->v];
    unsigned threads = tc ? 128u : 256u;
    unsigned sq = tc ? rt_hstu_tc_smem_dq(tv, p->nbl) : rt_hstu_fast_smem_dq(p->v, p->nbl);
    unsigned sk = tc ? rt_hstu_tc_smem_dkv(tv) : rt_hstu_fast_smem_dkv(p->v);
    if (!rt_pr_launch(st, fq, p->gx, gy, gz, threads, 1u, sq, p->params, "HSTU_ATTN_BWD fast dq", errcode, errbuf, errsz) ||
        !rt_pr_launch(st, fk, p->gx, gy, gz, threads, 1u, sk, p->params, "HSTU_ATTN_BWD fast dkv", errcode, errbuf, errsz))
        return false;
    int32_t Bi = p->Bi, gxi = (int32_t)p->gx, nbi = (int32_t)p->nbl, nel = (int32_t)a->g->bias_numel;
    unsigned nblk = (unsigned)((a->g->bias_numel + 31) / 32);
    if (p->bm == 1) {
        void *pr[7] = { &tail, &dbias, &Bi, &p->Hi, &gxi, &nbi, &p->bH };
        return rt_pr_launch(st, fn->dbrel, nblk, 1u, 1u, 256u, 1u, 1024u, pr, "HSTU_ATTN_BWD fast d_rel_bias",
                            errcode, errbuf, errsz);
    }
    if (p->bm == 2 && p->scratch > 0) {
        void *pd[13] = { &tail, &dbias, &p->po, &p->totL, &Bi, &p->Hi, &p->mS, &p->dBb, &p->dHb, &p->ca, &p->o64,
                         &p->gqi, &nel };
        return rt_pr_launch(st, fn->dbdense, nblk, 1u, 1u, 256u, 1u, 2048u, pd, "HSTU_ATTN_BWD fast d_bias",
                            errcode, errbuf, errsz);
    }
    return true;
}

/* Fast HSTU_ATTN_BWD: allocates and fills the packed f32 output. Returns 1 when handled, 0 when the
 * alien_pr_hstu_* kernels must run (nothing allocated), -1 on error (nothing left allocated). */
static int rt_hstu_fast_bwd(RtState *st, const RtHstuFastArgs *a, int64_t total, uint64_t *out_h,
                            char *errcode, char *errbuf, size_t errsz) {
    RtHstuFastPlan p;
    bool eligible = rt_hstu_fast_shape(st, a, &p) && rt_hstu_fast_scratch(a, &p) && a->g->bias_numel < INT32_MAX;
    RtHstuFastFns fn;
    int sel = rt_hstu_fast_select(st, eligible, p.v, &fn, errcode, errbuf, errsz);
    if (sel <= 0) return sel;
    int tv = -1, tc = rt_hstu_tc_pick(a, &fn, &tv, errcode, errbuf, errsz); /* CR8-W3 */
    if (tc < 0) return -1;
    if (!tc) tv = -1;
    if (!tc && rt_hstu_fast_mode() == 1 && !rt_hstu_fast_prefer(a, &p, &fn, true)) return 0; /* CR7-W3 */
    p.Bi = (int32_t)a->B;
    int64_t tail_off = 0;
    int slot = rt_hstu_fast_alloc_out(st, total, p.scratch, out_h, &tail_off, errcode, errbuf, errsz);
    if (slot < 0) return -1;
    if (!rt_hstu_fast_bwd_launch(st, &fn, &p, a, tv, st->slots[slot].dev_ptr, tail_off, errcode, errbuf, errsz)) {
        rt_free_slot_idx(st, slot);
        *out_h = 0;
        return -1;
    }
    return 1;
}

#endif /* RT_CUDA_HSTU_FAST_HOST_DONE */
