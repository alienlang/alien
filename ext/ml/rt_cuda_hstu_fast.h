/* CR6-W2 / CR8-W3: shared-memory tiled Flash-style + Tensor-Core (mma.sync m16n8k16) CUDA
 * HSTU_ATTN_FWD and deterministic HSTU_ATTN_BWD.
 *
 * Part 1 (always): RT_CUDA_HSTU_FAST_PTX_SRC (Pure-Alien PTX overlay emitted by emit_ml_ptx.aln
 *   from emit_hstu_fast.aln; PTX 7.0 sm_80, 0 stack / 0 spill; appended to RT_CUDA_PLAN_RECSYS_PTX).
 * Part 2 (with rt_common.h): per-session CUfunction cache keyed on (RtState, CUcontext, CUmodule),
 *   using Typed Alien-S rcf_as_cache_slot and unbound by rt_cuda_shutdown.
 * Part 3 (RT_HSTU_FAST_HOST): host dispatch used by rt_cuda_op_hstu_fwd / rt_cuda_op_hstu_bwd.
 *   Shape/scratch planning, TC/FF auto-dispatch, and launch-step scheduling live in freestanding
 *   Typed Alien-S (ext/ml/kernels/rt_cuda_recsys_fast_leaves.aln). Causal-diagonal tiles skip
 *   masked pairs instead of multiplying by zero so NaN / Inf inputs of masked pairs never leak
 *   (matching the CPU reference's NaN positions). No float atomics are used: every output element
 *   and every bias gradient is summed in a fixed order, so backward is deterministic run to run.
 *   Bias-gradient workspace is a private tail of the backward output allocation so its lifetime
 *   tracks that tensor across eager execution and CUDA Graph capture. ALIEN_ML_HSTU_FAST=0/1/2
 *   and ALIEN_ML_HSTU_TC=0/1/2 control fallback vs strict mode. */

#ifndef RT_CUDA_HSTU_FAST_PTX_DONE
#define RT_CUDA_HSTU_FAST_PTX_DONE 1

#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cuda_hstu_fast_ptx.h"
#else
#define RT_CUDA_HSTU_FF_PTX_SRC ""
#define RT_CUDA_HSTU_TC_PTX_SRC ""
#endif

/* Inside the runtime (rt_common.h included first) expose both CR6 FF and CR8 TC entries; a
 * standalone include (the CR6 libc-only PTX extractor) keeps the 12 CR6 entries. */
#if defined(ALIEN_ML_RT_COMMON_H)
#define RT_CUDA_HSTU_FAST_PTX_SRC RT_CUDA_HSTU_FF_PTX_SRC RT_CUDA_HSTU_TC_PTX_SRC
#else
#define RT_CUDA_HSTU_FAST_PTX_SRC RT_CUDA_HSTU_FF_PTX_SRC
#endif

#endif /* RT_CUDA_HSTU_FAST_PTX_DONE */

/* -------------------------------------------------------------------------
 * Part 2: per-session function binding (needs rt_common.h).
 * ------------------------------------------------------------------------- */
#if defined(ALIEN_ML_RT_COMMON_H) && !defined(RT_CUDA_HSTU_FAST_BIND_DONE)
#define RT_CUDA_HSTU_FAST_BIND_DONE 1

#ifndef ALIEN_ML_HAVE_CUDA_RECSYS_FAST_LEAVES
#error "ext/ml/rt_cuda_hstu_fast.h requires -DALIEN_ML_HAVE_CUDA_RECSYS_FAST_LEAVES + rt_cuda_recsys_fast_leaves.o"
#endif
extern int64_t rcf_as_parse_mode(const uint8_t *s, int64_t n);
extern int64_t rcf_as_hstu_smem(int64_t kind, int64_t v, int64_t nbl);
extern int64_t rcf_as_hstu_shape_plan(const uint8_t *req, int64_t req_n, uint8_t *out, int64_t out_n);
extern int64_t rcf_as_hstu_pick(const uint8_t *req, int64_t req_n, const uint8_t *plan, int64_t plan_n,
                                const uint8_t *fn, int64_t fn_n, uint8_t *out, int64_t out_n);
extern int64_t rcf_as_cache_slot(const uint8_t *tbl, int64_t tbl_n, int64_t stride, int64_t ents,
                                 int64_t st, int64_t ctx, int64_t mod, int64_t next, int64_t op);
extern int64_t rcf_as_hstu_schedule(const uint8_t *req, int64_t req_n, const uint8_t *pl, int64_t pl_n,
                                    const uint8_t *pk, int64_t pk_n, const uint8_t *ex, int64_t ex_n,
                                    uint8_t *out, int64_t out_n);

#define RT_HSTU_FAST_NV 3  /* Column variants: r2 (D<=32), r4 (D<=64), r8 (D<=128). */
#define RT_HSTU_TC_NV 2    /* CR8-W3 Tensor-Core variants: t2 (D<=32), t4 (D<=64). */
#define RT_HSTU_FAST_ENTS 16
#define RT_HSTU_FAST_MAX_NBL 4095u

typedef struct RtHstuFastFns {
    CUfunction fwd[RT_HSTU_FAST_NV], dq[RT_HSTU_FAST_NV], dkv[RT_HSTU_FAST_NV], dbrel, dbdense, prep;
    unsigned vmask; /* bit v: variant v got its dynamic shared-memory opt-in on this device */
    CUfunction tfwd[RT_HSTU_TC_NV], tdq[RT_HSTU_TC_NV], tdkv[RT_HSTU_TC_NV];
    unsigned tmask; /* bit t: Tensor-Core variant t resolved and got its shared-memory opt-in */
    int sms, smem_sm; /* SM count and shared memory per SM (bytes); 0 when driver cannot say */
} RtHstuFastFns;

/* Per-session function cache keyed by live (st, CUcontext, CUmodule); evicted/stale entries rebind
 * on demand so the 16-slot table bounds memory rather than availability. */
typedef struct RtHstuFastEnt { const RtState *st; CUcontext ctx; CUmodule mod; RtHstuFastFns fn; } RtHstuFastEnt;

_Static_assert(RT_HSTU_FAST_NV == 3 && RT_HSTU_TC_NV == 2 && RT_HSTU_FAST_MAX_NBL == 4095u &&
               sizeof(void *) == 8 && offsetof(RtHstuFastEnt, st) == 0 &&
               offsetof(RtHstuFastEnt, ctx) == 8 && offsetof(RtHstuFastEnt, mod) == 16,
               "HSTU cache/const ABI");
static RtHstuFastEnt g_rt_hstu_fast[RT_HSTU_FAST_ENTS];
static unsigned g_rt_hstu_fast_next;
static pthread_mutex_t g_rt_hstu_fast_mu = PTHREAD_MUTEX_INITIALIZER;

static int64_t rt_hstu_cache_slot(const RtState *st, CUcontext ctx, CUmodule mod, int64_t op) {
    return rcf_as_cache_slot((const uint8_t *)g_rt_hstu_fast, (int64_t)sizeof(g_rt_hstu_fast),
                             (int64_t)sizeof(RtHstuFastEnt), RT_HSTU_FAST_ENTS, (int64_t)(uintptr_t)st,
                             (int64_t)(uintptr_t)ctx, (int64_t)(uintptr_t)mod, (int64_t)g_rt_hstu_fast_next, op);
}

__attribute__((unused)) static int rt_hstu_env_mode(const char *key) {
    const char *e = getenv(key);
    int64_t m = e ? rcf_as_parse_mode((const uint8_t *)e, !e[0] ? 0 : !e[1] ? 1 : !e[2] ? 2 : 3) : 1;
    return m < 0 ? 0 : (int)m;
}
__attribute__((unused)) static int rt_hstu_tc_mode(void) { return rt_hstu_env_mode("ALIEN_ML_HSTU_TC"); }
__attribute__((unused)) static int rt_hstu_fast_mode(void) { return rt_hstu_env_mode("ALIEN_ML_HSTU_FAST"); }

static bool rt_hstu_get_triple(RtState *st, CUmodule mod, const char *pfx, const char *sfx,
                               CUfunction *f0, CUfunction *f1, CUfunction *f2) {
    static const char *const ks[3] = { "fwd", "dq", "dkv" };
    CUfunction *dst[3] = { f0, f1, f2 };
    char name[64];
    for (int i = 0; i < 3; ++i) {
        snprintf(name, sizeof(name), "%s_%s_%s", pfx, ks[i], sfx);
        if (st->cu.cuModuleGetFunction(dst[i], mod, name) != CUDA_SUCCESS || !*dst[i]) return false;
    }
    return true;
}

static bool rt_hstu_optin_triple(CUresult (*set_attr)(CUfunction, int, int), int base_kind, int idx,
                                 CUfunction f0, CUfunction f1, CUfunction f2) {
    int64_t sf = rcf_as_hstu_smem(base_kind, idx, 0),
            sq = rcf_as_hstu_smem(base_kind + 1, idx, RT_HSTU_FAST_MAX_NBL),
            sk = rcf_as_hstu_smem(base_kind + 2, idx, 0);
    return set_attr && sf >= 0 && sq >= 0 && sk >= 0 &&
           set_attr(f0, 8, (int)sf) == CUDA_SUCCESS &&
           set_attr(f1, 8, (int)sq) == CUDA_SUCCESS &&
           set_attr(f2, 8, (int)sk) == CUDA_SUCCESS;
}

/* Resolves the fast entries of a freshly loaded plan_recsys module for st and opts each variant
 * into its shared memory. Returns whether all 12 CR6 entries resolved. */
__attribute__((unused)) static bool rt_hstu_fast_bind(RtState *st, CUmodule mod, RtHstuFastFns *out) {
    static const char *const vn[RT_HSTU_FAST_NV] = { "r2", "r4", "r8" };
    static const char *const tn[RT_HSTU_TC_NV] = { "t2", "t4" };
    RtHstuFastFns fn;
    memset(&fn, 0, sizeof(fn));
    bool ok = mod != NULL && st->cu.cuModuleGetFunction != NULL;
    for (int v = 0; ok && v < RT_HSTU_FAST_NV; ++v)
        ok = rt_hstu_get_triple(st, mod, "alien_hstu_ff", vn[v], &fn.fwd[v], &fn.dq[v], &fn.dkv[v]);
    ok = ok && st->cu.cuModuleGetFunction(&fn.dbrel, mod, "alien_hstu_ff_dbrel") == CUDA_SUCCESS && fn.dbrel &&
         st->cu.cuModuleGetFunction(&fn.dbdense, mod, "alien_hstu_ff_dbdense") == CUDA_SUCCESS && fn.dbdense &&
         st->cu.cuModuleGetFunction(&fn.prep, mod, "alien_hstu_ff_prep") == CUDA_SUCCESS && fn.prep;
    CUresult (*set_attr)(CUfunction, int, int) = NULL;
    void *sym = ok && st->cu.dl_handle ? dlsym(st->cu.dl_handle, "cuFuncSetAttribute") : NULL;
    memcpy(&set_attr, &sym, sizeof(set_attr));
    for (int v = 0; ok && v < RT_HSTU_FAST_NV; ++v)
        if (rt_hstu_optin_triple(set_attr, 0, v, fn.fwd[v], fn.dq[v], fn.dkv[v])) fn.vmask |= 1u << v;
    for (int t = 0; ok && t < RT_HSTU_TC_NV; ++t)
        if (rt_hstu_get_triple(st, mod, "alien_hstu_tc", tn[t], &fn.tfwd[t], &fn.tdq[t], &fn.tdkv[t]) &&
            rt_hstu_optin_triple(set_attr, 3, t, fn.tfwd[t], fn.tdq[t], fn.tdkv[t]))
            fn.tmask |= 1u << t;
    /* 16 == MULTIPROCESSOR_COUNT, 81 == MAX_SHARED_MEMORY_PER_MULTIPROCESSOR. */
    if (ok && st->cu.cuDeviceGetAttribute &&
        (st->cu.cuDeviceGetAttribute(&fn.sms, 16, st->cu.dev) != CUDA_SUCCESS ||
         st->cu.cuDeviceGetAttribute(&fn.smem_sm, 81, st->cu.dev) != CUDA_SUCCESS || fn.sms < 0 || fn.smem_sm < 0))
        fn.sms = fn.smem_sm = 0;
    pthread_mutex_lock(&g_rt_hstu_fast_mu);
    int64_t r = rt_hstu_cache_slot(st, NULL, NULL, ok ? 1 : 2);
    if (r >= 0) {
        if (r >> 32) g_rt_hstu_fast_next++;
        g_rt_hstu_fast[(int)(r & 0xffffffffLL)] = (RtHstuFastEnt){ ok ? st : NULL, ok ? st->cu.ctx : NULL,
                                                                   ok ? mod : NULL, fn };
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
    pthread_mutex_lock(&g_rt_hstu_fast_mu);
    int64_t hit = rt_hstu_cache_slot(st, st->cu.ctx, st->cu.plan_recsys_mod, 0);
    if (hit >= 0) *out = g_rt_hstu_fast[hit].fn;
    pthread_mutex_unlock(&g_rt_hstu_fast_mu);
    return hit >= 0;
}

#endif /* RT_CUDA_HSTU_FAST_BIND_DONE */

/* -------------------------------------------------------------------------
 * Part 3: host dispatch (RT_HSTU_FAST_HOST; needs rt_cuda_plan_ops.h launch helpers and RtPrHstuGeo).
 * ------------------------------------------------------------------------- */
#if defined(RT_HSTU_FAST_HOST) && defined(RT_CUDA_HSTU_FAST_BIND_DONE) && !defined(RT_CUDA_HSTU_FAST_HOST_DONE)
#define RT_CUDA_HSTU_FAST_HOST_DONE 1

/* Inputs of one fast HSTU call (already validated by rt_pr_hstu_check). */
typedef struct RtHstuFastArgs {
    const RtSlot *dO, *Q, *K, *V, *offs, *bias;
    const RtPrHstuGeo *g;
    int64_t B, total_L, H, D, max_S;
    double scale;
    int64_t norm_mode, causal;
} RtHstuFastArgs;

typedef struct RcfHstuReq {
    int64_t is_mock, bwd, q_dtype, has_do, bmode, dBb, dHb, causal;
    int64_t nb, total_l, nh, nd, max_s, n_qkv, bias_numel, total_out;
    uint64_t pq, pk, pv, pdo;
} RcfHstuReq;
typedef struct RcfHstuPlan {
    int64_t v, gx, gq, nbl, vec, scratch, tail_off, alloc_numel, nblk, prep_n32, prep_gx, nbytes, tc_var;
} RcfHstuPlan;
typedef struct RcfHstuFnInfo { int64_t fast_mode, tc_mode, sms, smem_sm, tmask; } RcfHstuFnInfo;
typedef struct RcfHstuPickOut { int64_t tv, threads, smem_a, smem_b; } RcfHstuPickOut;
typedef struct RcfHstuSchedIn {
    uint64_t po, pb, pout;
    int64_t bias_h, norm_mode, offs_i64;
    uint64_t scale_bits;
    int64_t tc, pad;
} RcfHstuSchedIn;
typedef struct RcfHstuStep {
    uint64_t kind, gx, gy, gz, bx, smem, nargs, args[23];
} RcfHstuStep;

#define HF_O(T, f, o) (offsetof(T, f) == (o))
_Static_assert(__BYTE_ORDER__ == __ORDER_LITTLE_ENDIAN__ && DT_F32 == 0 && DT_BF16 == 8, "HSTU endian/dtype ABI");
_Static_assert(sizeof(RcfHstuReq) == 160 && HF_O(RcfHstuReq, is_mock, 0) && HF_O(RcfHstuReq, bwd, 8) &&
               HF_O(RcfHstuReq, q_dtype, 16) && HF_O(RcfHstuReq, has_do, 24) && HF_O(RcfHstuReq, bmode, 32) &&
               HF_O(RcfHstuReq, dBb, 40) && HF_O(RcfHstuReq, dHb, 48) && HF_O(RcfHstuReq, causal, 56) &&
               HF_O(RcfHstuReq, nb, 64) && HF_O(RcfHstuReq, total_l, 72) && HF_O(RcfHstuReq, nh, 80) &&
               HF_O(RcfHstuReq, nd, 88) && HF_O(RcfHstuReq, max_s, 96) && HF_O(RcfHstuReq, n_qkv, 104) &&
               HF_O(RcfHstuReq, bias_numel, 112) && HF_O(RcfHstuReq, total_out, 120) && HF_O(RcfHstuReq, pq, 128) &&
               HF_O(RcfHstuReq, pk, 136) && HF_O(RcfHstuReq, pv, 144) && HF_O(RcfHstuReq, pdo, 152), "RcfHstuReq ABI");
_Static_assert(sizeof(RcfHstuPlan) == 104 && HF_O(RcfHstuPlan, v, 0) && HF_O(RcfHstuPlan, gx, 8) &&
               HF_O(RcfHstuPlan, gq, 16) && HF_O(RcfHstuPlan, nbl, 24) && HF_O(RcfHstuPlan, vec, 32) &&
               HF_O(RcfHstuPlan, scratch, 40) && HF_O(RcfHstuPlan, tail_off, 48) &&
               HF_O(RcfHstuPlan, alloc_numel, 56) &&
               HF_O(RcfHstuPlan, nblk, 64) && HF_O(RcfHstuPlan, prep_n32, 72) && HF_O(RcfHstuPlan, prep_gx, 80) &&
               HF_O(RcfHstuPlan, nbytes, 88) && HF_O(RcfHstuPlan, tc_var, 96), "RcfHstuPlan ABI");
_Static_assert(sizeof(RcfHstuFnInfo) == 40 && HF_O(RcfHstuFnInfo, fast_mode, 0) && HF_O(RcfHstuFnInfo, tc_mode, 8) &&
               HF_O(RcfHstuFnInfo, sms, 16) && HF_O(RcfHstuFnInfo, smem_sm, 24) && HF_O(RcfHstuFnInfo, tmask, 32) &&
               sizeof(RcfHstuPickOut) == 32 && HF_O(RcfHstuPickOut, tv, 0) && HF_O(RcfHstuPickOut, threads, 8) &&
               HF_O(RcfHstuPickOut, smem_a, 16) && HF_O(RcfHstuPickOut, smem_b, 24) &&
               sizeof(RcfHstuSchedIn) == 72 && HF_O(RcfHstuSchedIn, po, 0) && HF_O(RcfHstuSchedIn, pb, 8) &&
               HF_O(RcfHstuSchedIn, pout, 16) && HF_O(RcfHstuSchedIn, bias_h, 24) &&
               HF_O(RcfHstuSchedIn, norm_mode, 32) && HF_O(RcfHstuSchedIn, offs_i64, 40) &&
               HF_O(RcfHstuSchedIn, scale_bits, 48) && HF_O(RcfHstuSchedIn, tc, 56) &&
               HF_O(RcfHstuSchedIn, pad, 64) && sizeof(RcfHstuStep) == 240 && HF_O(RcfHstuStep, kind, 0) &&
               HF_O(RcfHstuStep, gx, 8) && HF_O(RcfHstuStep, gy, 16) && HF_O(RcfHstuStep, gz, 24) &&
               HF_O(RcfHstuStep, bx, 32) && HF_O(RcfHstuStep, smem, 40) && HF_O(RcfHstuStep, nargs, 48) &&
               HF_O(RcfHstuStep, args, 56), "RcfHstuSched ABI");
#undef HF_O

/* Legacy dispatch-rule compat view delegating directly to rcf_as_hstu_pick. */
typedef struct RtHstuFastPlan { int v; int32_t bm; unsigned gx, nbl; } RtHstuFastPlan;

__attribute__((unused)) static inline bool rt_hstu_fast_prefer(const RtHstuFastArgs *a, const RtHstuFastPlan *p,
                                                               const RtHstuFastFns *fn, bool bwd) {
    RcfHstuReq req = { 0, bwd ? 1 : 0, 0, 0, p->bm, 0, 0, 0,
                       a->B, a->total_L, a->H, a->D, a->max_S, 0, 0, 0, 0, 0, 0, 0 };
    RcfHstuPlan pl = { p->v, (int64_t)p->gx, 0, (int64_t)p->nbl, 0, 0, 0, 0, 0, 0, 0, 0, -1 };
    RcfHstuFnInfo fi = { 1, 0, fn->sms, fn->smem_sm, 0 };
    RcfHstuPickOut out;
    return rcf_as_hstu_pick((const uint8_t *)&req, (int64_t)sizeof(req), (const uint8_t *)&pl, (int64_t)sizeof(pl),
                            (const uint8_t *)&fi, (int64_t)sizeof(fi), (uint8_t *)&out, (int64_t)sizeof(out)) == 1;
}

/* Resolves fast functions for an eligible call: 1 (use fast), 0 (fallback), -1 (strict mode error). */
static int rt_hstu_fast_select(RtState *st, bool eligible, int v, RtHstuFastFns *fn,
                               char *errcode, char *errbuf, size_t errsz) {
    int mode = rt_hstu_fast_mode();
    if (mode == 0 || !eligible) return 0;
    bool have = rt_hstu_fast_lookup(st, fn);
    if (!have && st->cu.plan_recsys_mod) have = rt_hstu_fast_bind(st, st->cu.plan_recsys_mod, fn);
    if (have && (fn->vmask & (1u << v))) return 1;
    if (mode == 2) {
        rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_CUDA", "ALIEN_ML_HSTU_FAST=2: fast HSTU kernels unavailable");
        return -1;
    }
    return 0;
}

/* Plans, selects, and picks TC (2), FF fast (1), fallback (0), or error (-1). */
static int rt_hstu_fast_prepare(RtState *st, const RtHstuFastArgs *a, bool bwd, int64_t total_out,
                                RcfHstuReq *req, RcfHstuPlan *pl, RtHstuFastFns *fn, RcfHstuPickOut *pk,
                                char *errcode, char *errbuf, size_t errsz) {
    *req = (RcfHstuReq){ st->cu.is_mock ? 1 : 0, bwd ? 1 : 0, (int64_t)a->Q->dtype, a->dO ? 1 : 0, a->g->bmode,
                         a->g->dBb, a->g->dHb, a->causal, a->B, a->total_L, a->H, a->D, a->max_S, a->g->n_qkv,
                         a->g->bias_numel, total_out, (uint64_t)a->Q->dev_ptr, (uint64_t)a->K->dev_ptr,
                         (uint64_t)a->V->dev_ptr, a->dO ? (uint64_t)a->dO->dev_ptr : 0u };
    int64_t sr = rcf_as_hstu_shape_plan((const uint8_t *)req, (int64_t)sizeof(*req),
                                        (uint8_t *)pl, (int64_t)sizeof(*pl));
    if (sr < 0) {
        rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "HSTU fast shape plan failed");
        return -1;
    }
    int sel = rt_hstu_fast_select(st, sr > 0, sr > 0 ? (int)pl->v : 0, fn, errcode, errbuf, errsz);
    if (sel <= 0) return sel;
    RcfHstuFnInfo fi = { rt_hstu_fast_mode(), rt_hstu_tc_mode(), fn->sms, fn->smem_sm, (int64_t)fn->tmask };
    int64_t pr = rcf_as_hstu_pick((const uint8_t *)req, (int64_t)sizeof(*req),
                                  (const uint8_t *)pl, (int64_t)sizeof(*pl),
                                  (const uint8_t *)&fi, (int64_t)sizeof(fi),
                                  (uint8_t *)pk, (int64_t)sizeof(*pk));
    if (pr == -2) {
        rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_CUDA",
                         "ALIEN_ML_HSTU_TC=2: Tensor-Core HSTU kernels unavailable");
        return -1;
    }
    if (pr < 0) { rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "HSTU fast pick failed"); return -1; }
    return (int)pr;
}

/* Executes the Typed Alien-S HSTU step schedule for forward (2 steps) or backward (3..5 steps).
 * Step 0 runs alien_hstu_ff_prep, which zeroes output only when seq_offsets is malformed
 * (otherwise every row is written by the fast kernels, so no memset is needed). */
static bool rt_hstu_fast_run_sched(RtState *st, const RtHstuFastArgs *a, const RcfHstuReq *req,
                                   const RcfHstuPlan *pl, const RtHstuFastFns *fn, const RcfHstuPickOut *pk,
                                   bool tc, CUdeviceptr pout, char *errcode, char *errbuf, size_t errsz) {
    float fs = (float)a->scale;
    uint32_t fs_bits = 0;
    memcpy(&fs_bits, &fs, sizeof(fs_bits));
    RcfHstuSchedIn ex = { (uint64_t)a->offs->dev_ptr, a->bias ? (uint64_t)a->bias->dev_ptr : 0u, (uint64_t)pout,
                          a->g->biasH, a->norm_mode, a->offs->dtype == DT_I64 ? 1 : 0,
                          (uint64_t)fs_bits, tc ? 1 : 0, 0 };
    RcfHstuStep steps[5];
    int64_t ns = rcf_as_hstu_schedule((const uint8_t *)req, (int64_t)sizeof(*req),
                                      (const uint8_t *)pl, (int64_t)sizeof(*pl),
                                      (const uint8_t *)pk, (int64_t)sizeof(*pk),
                                      (const uint8_t *)&ex, (int64_t)sizeof(ex),
                                      (uint8_t *)steps, (int64_t)sizeof(steps));
    if (ns < 1 || ns > 5) {
        rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "HSTU fast schedule failed");
        return false;
    }
    CUfunction kfn[8] = {
        NULL, fn->prep, NULL, tc ? fn->tfwd[pk->tv] : fn->fwd[pl->v],
        tc ? fn->tdq[pk->tv] : fn->dq[pl->v], tc ? fn->tdkv[pk->tv] : fn->dkv[pl->v], fn->dbrel, fn->dbdense
    };
    const char *tags[8] = {
        NULL, "HSTU fast prep", NULL, tc ? "HSTU_ATTN_FWD tensor-core" : "HSTU_ATTN_FWD fast",
        "HSTU_ATTN_BWD fast dq", "HSTU_ATTN_BWD fast dkv",
        "HSTU_ATTN_BWD fast d_rel_bias", "HSTU_ATTN_BWD fast d_bias"
    };
    for (int64_t i = 0; i < ns; ++i) {
        RcfHstuStep *s = &steps[i];
        if (s->kind < 1 || s->kind > 7) return false;
        if (s->kind == 2) {
            if (!rt_pr_zero_bytes(st, (CUdeviceptr)s->args[0], (size_t)s->args[1], errcode, errbuf, errsz))
                return false;
            continue;
        }
        void *pp[23];
        for (int j = 0; j < 23; ++j) pp[j] = &s->args[j];
        if (!rt_pr_launch(st, kfn[s->kind], (unsigned)s->gx, (unsigned)s->gy, (unsigned)s->gz,
                          (unsigned)s->bx, 1u, (unsigned)s->smem, pp, tags[s->kind], errcode, errbuf, errsz))
            return false;
    }
    return true;
}

/* Fast HSTU_ATTN_FWD into out (Q's dtype). Returns 1 when launched, 0 for fallback, -1 on error. */
static int rt_hstu_fast_fwd(RtState *st, const RtHstuFastArgs *a, CUdeviceptr out,
                            char *errcode, char *errbuf, size_t errsz) {
    RcfHstuReq req;
    RcfHstuPlan pl;
    RtHstuFastFns fn;
    RcfHstuPickOut pk;
    int pick = rt_hstu_fast_prepare(st, a, false, 0, &req, &pl, &fn, &pk, errcode, errbuf, errsz);
    if (pick <= 0) return pick;
    return rt_hstu_fast_run_sched(st, a, &req, &pl, &fn, &pk, pick == 2, out, errcode, errbuf, errsz) ? 1 : -1;
}

/* Fast HSTU_ATTN_BWD: allocates and fills the packed f32 [dQ | dK | dV | d_bias] output.
 * Returns 1 when handled, 0 for fallback (nothing allocated), -1 on error (nothing left allocated). */
static int rt_hstu_fast_bwd(RtState *st, const RtHstuFastArgs *a, int64_t total, uint64_t *out_h,
                            char *errcode, char *errbuf, size_t errsz) {
    RcfHstuReq req;
    RcfHstuPlan pl;
    RtHstuFastFns fn;
    RcfHstuPickOut pk;
    int pick = rt_hstu_fast_prepare(st, a, true, total, &req, &pl, &fn, &pk, errcode, errbuf, errsz);
    if (pick <= 0) return pick;
    int slot = rt_alloc_slot_ex(st, DT_F32, pl.alloc_numel, false, out_h, errbuf, errsz);
    if (slot < 0) { rt_cuda_plan_err(errcode, NULL, 0, "ALLOC_FAIL", ""); return -1; }
    RtSlot *s = &st->slots[slot];
    if (pl.scratch > 0) {
        size_t keep = (size_t)total * 4u;
        if (st->active_bytes >= s->nbytes - keep) st->active_bytes -= s->nbytes - keep;
        s->numel = total;
        s->nbytes = keep;
    }
    if (!rt_hstu_fast_run_sched(st, a, &req, &pl, &fn, &pk, pick == 2, s->dev_ptr, errcode, errbuf, errsz)) {
        rt_free_slot_idx(st, slot);
        *out_h = 0;
        return -1;
    }
    return 1;
}

#endif /* RT_CUDA_HSTU_FAST_HOST_DONE */
