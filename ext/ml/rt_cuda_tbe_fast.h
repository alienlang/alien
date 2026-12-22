/* CR5-W3: warp-per-bag vectorized CUDA TBE_FWD and deterministic sort-based TBE_BWD_ADAGRAD.
 *
 * Part 1 (always): RT_CUDA_TBE_FAST_PTX_SRC, a PTX 7.0 body (no .version header) that
 * rt_cuda_plan_ops.h appends to RT_CUDA_PLAN_RECSYS_PTX, so the kernels share that module's lazy
 * load, CUDA Graph rules and shutdown unload. Every entry is 0-spill on sm_80 / 86 / 90 / 100.
 *
 *   alien_tbe_fwd_v4 / _v8   G = nextpow2(D/4) <= 32 lanes per bag (D=64: 16 lanes, 2 bags per warp),
 *                            128-bit ld.global.nc.v4.f32 row loads, 4-deep row unroll, indices and
 *                            per-sample weights loaded once per group and broadcast with shfl.sync.
 *                            v4: one float4 per lane (D <= 128); v8: two (D <= 256).
 *   alien_tbe_bwd_owner / _keys   warp per bag: claims each index position (red.max of tb + 1, so even
 *                            overlapping malformed bags resolve deterministically), then emits key = global
 *                            row and val = {dout row, scale} for owned valid positions (0xFFFFFFFF = skip).
 *   alien_tbe_rs_hist / _scan / _scatter   stable LSD radix sort (8-bit digits) of (key, val) with
 *                            shared-memory staging so every pass writes coalesced digit runs.
 *   alien_tbe_bwd_heads      appends the first position of every valid row run (block-aggregated
 *                            count = active rows).
 *   alien_tbe_bwd_update_v4 / _v8   group per row run: sums dout * scale in index order (exactly the
 *                            CPU's order) and applies RowWiseAdagrad with the CPU's 16-lane reduction.
 *   alien_tbe_bwd_long_v4 / _v8     hot rows (runs of >= 128 positions): a CTA per run stages dout rows in
 *                            shared memory, one group adds them in the same order, same update.
 *
 * CR8-W3 adds the 16-bit (bf16 / f16) tables (RT_CUDA_TBE_HALF_PTX_SRC): alien_tbe_fwd_bf16 / _f16 (a lane owns
 * 8 columns: one ld.global.nc.v4.u32 = 8 elements per 128-bit row load, 8 rows in flight, exact widening and
 * the same f32 summation order, f32 output) and update / long-run kernels that keep the f32 lane geometry and
 * arithmetic but load 8-byte weight chunks and narrow the updated row with round-to-nearest-even, exactly like
 * alien_pr_tbe_adagrad. The owner, keys, sort and heads stages are shared. RT_CUDA_CR8_EW_PTX_SRC holds the
 * in-place SiLU of the cuBLASLt silu_bias epilogue.
 *
 * Gradients are never materialized and no float atomics are used, so the backward is
 * deterministic and bit-identical to the CPU reference for f32, bf16 and f16 tables with monotone offsets. With
 * malformed overlapping bag offsets (rejected by the CPU op) each index position counts once, for the
 * highest covering valid bag, where the scalar kernels count it once per covering bag.
 *
 * Part 2 (with rt_common.h): per-session CUfunction table, refreshed by rt_cuda_ensure_plan_recsys_mod.
 * Part 3 (RT_TBE_FAST_HOST): host dispatch used by rt_cuda_op_tbe_fwd / rt_cuda_op_tbe_bwd_adagrad.
 * ALIEN_ML_TBE_FAST=0 disables the fast kernels (scalar alien_pr_tbe_* path), 1 (default) enables
 * them, 2 additionally fails an eligible call when the fast kernels are unavailable. */

#ifndef RT_CUDA_TBE_FAST_PTX_DONE
#define RT_CUDA_TBE_FAST_PTX_DONE 1

/* Runs with at least RT_TBF_LONG_MIN sorted positions go to the long-run kernel. */
#define RT_TBF_LONG_MIN 128

/* Pure-Alien PTX overlay (rt_cuda_tbe_fast_ptx.h) is emitted at build time by
 * ext/ml/kernels/emit_ml_ptx.aln from ext/ml/kernels/emit_tbe_fast.aln
 * (PTX 7.0, sm_80; 23 TBE Fast / Half / SiLU kernels; zero .local). */
#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cuda_tbe_fast_ptx.h"
#else
#define RT_CUDA_TBE_F32_PTX_SRC ""
#define RT_CUDA_TBE_HALF_PTX_SRC ""
#define RT_CUDA_CR8_EW_PTX_SRC ""
#endif

/* The body appended to RT_CUDA_PLAN_RECSYS_PTX. Inside the runtime (rt_common.h included first) it carries both
 * sets; a standalone include (the CR5 libc-only extractor) keeps exactly the 12 CR5 entries, and the CR8 test
 * certifies RT_CUDA_TBE_HALF_PTX_SRC on its own. */
#if defined(ALIEN_ML_RT_COMMON_H)
#define RT_CUDA_TBE_FAST_PTX_SRC RT_CUDA_TBE_F32_PTX_SRC RT_CUDA_TBE_HALF_PTX_SRC RT_CUDA_CR8_EW_PTX_SRC
#else
#define RT_CUDA_TBE_FAST_PTX_SRC RT_CUDA_TBE_F32_PTX_SRC
#endif

#endif /* RT_CUDA_TBE_FAST_PTX_DONE */

/* -------------------------------------------------------------------------
 * Part 2: per-session function binding (needs rt_common.h; compiled with the PTX-only build too).
 * ------------------------------------------------------------------------- */
#if defined(ALIEN_ML_RT_COMMON_H) && !defined(RT_CUDA_TBE_FAST_BIND_DONE)
#define RT_CUDA_TBE_FAST_BIND_DONE 1

typedef struct RtTbeFastFns {
    CUfunction fwd4, fwd8, owner, keys, hist, scan, scatter, heads, upd4, upd8, long4, long8;
    /* CR8-W3 16-bit tables, [0] bf16 / [1] f16; half is set when all ten resolved. */
    CUfunction fwdh[2], upd4h[2], upd8h[2], long4h[2], long8h[2];
    bool half;
    CUfunction silu; /* CR8-W3 in-place SiLU of the cuBLASLt silu_bias epilogue (optional) */
} RtTbeFastFns;

/* Per-session function cache. rt_tbe_fast_bind refreshes a session's entry on every load of the
 * plan_recsys module, rt_tbe_fast_unbind drops it on rt_cuda_shutdown, and an entry matches only while
 * (st, context, module) is that live triple. An evicted or stale entry is rebound on demand by
 * rt_tbe_fast_select, so the 16-slot capacity bounds memory, never availability. */
typedef struct RtTbeFastEnt {
    const RtState *st;
    CUcontext ctx;
    CUmodule mod;
    RtTbeFastFns fn;
} RtTbeFastEnt;

#define RT_TBE_FAST_ENTS 16
static RtTbeFastEnt g_rt_tbe_fast[RT_TBE_FAST_ENTS];
static unsigned g_rt_tbe_fast_next;
static pthread_mutex_t g_rt_tbe_fast_mu = PTHREAD_MUTEX_INITIALIZER;

/* ALIEN_ML_TBE_FAST: 0 = scalar kernels only, 1 (default) = fast kernels when eligible,
 * 2 = like 1 but an eligible call fails instead of silently using the scalar kernels. */
__attribute__((unused)) static int rt_tbe_fast_mode(void) {
    const char *e = getenv("ALIEN_ML_TBE_FAST");
    if (!e || !e[0]) return 1;
    if (e[0] == '0' && !e[1]) return 0;
    if (e[0] == '2' && !e[1]) return 2;
    return 1;
}

/* Resolves the fast entries of a freshly loaded plan_recsys module for st (called by
 * rt_cuda_ensure_plan_recsys_mod, and by rt_tbe_fast_select on a miss). A module without them leaves st with
 * no entry. Returns whether all 12 resolved; out (optional) receives them even if a later bind evicts the entry. */
__attribute__((unused)) static bool rt_tbe_fast_bind(RtState *st, CUmodule mod, RtTbeFastFns *out) {
    RtTbeFastFns fn;
    memset(&fn, 0, sizeof(fn));
    struct { CUfunction *f; const char *name; } tab[] = {
        { &fn.fwd4, "alien_tbe_fwd_v4" }, { &fn.fwd8, "alien_tbe_fwd_v8" }, { &fn.owner, "alien_tbe_bwd_owner" },
        { &fn.keys, "alien_tbe_bwd_keys" },
        { &fn.hist, "alien_tbe_rs_hist" }, { &fn.scan, "alien_tbe_rs_scan" },
        { &fn.scatter, "alien_tbe_rs_scatter" }, { &fn.heads, "alien_tbe_bwd_heads" },
        { &fn.upd4, "alien_tbe_bwd_update_v4" }, { &fn.upd8, "alien_tbe_bwd_update_v8" },
        { &fn.long4, "alien_tbe_bwd_long_v4" }, { &fn.long8, "alien_tbe_bwd_long_v8" },
    };
    struct { CUfunction *f; const char *name; } half[] = {
        { &fn.fwdh[0], "alien_tbe_fwd_bf16" }, { &fn.fwdh[1], "alien_tbe_fwd_f16" },
        { &fn.upd4h[0], "alien_tbe_bwd_update_v4_bf16" }, { &fn.upd8h[0], "alien_tbe_bwd_update_v8_bf16" },
        { &fn.upd4h[1], "alien_tbe_bwd_update_v4_f16" }, { &fn.upd8h[1], "alien_tbe_bwd_update_v8_f16" },
        { &fn.long4h[0], "alien_tbe_bwd_long_v4_bf16" }, { &fn.long8h[0], "alien_tbe_bwd_long_v8_bf16" },
        { &fn.long4h[1], "alien_tbe_bwd_long_v4_f16" }, { &fn.long8h[1], "alien_tbe_bwd_long_v8_f16" },
    };
    bool ok = mod != NULL && st->cu.cuModuleGetFunction != NULL;
    for (size_t i = 0; ok && i < sizeof(tab) / sizeof(tab[0]); ++i)
        ok = st->cu.cuModuleGetFunction(tab[i].f, mod, tab[i].name) == CUDA_SUCCESS && *tab[i].f;
    /* The 16-bit entries are optional: a module without them keeps the f32 kernels (half stays false). */
    fn.half = ok;
    for (size_t i = 0; fn.half && i < sizeof(half) / sizeof(half[0]); ++i)
        fn.half = st->cu.cuModuleGetFunction(half[i].f, mod, half[i].name) == CUDA_SUCCESS && *half[i].f;
    if (ok && st->cu.cuModuleGetFunction(&fn.silu, mod, "alien_cr8_silu_ip") != CUDA_SUCCESS) fn.silu = NULL;
    pthread_mutex_lock(&g_rt_tbe_fast_mu);
    int hit = -1;
    for (int i = 0; i < RT_TBE_FAST_ENTS && hit < 0; ++i)
        if (g_rt_tbe_fast[i].st == st) hit = i;
    for (int i = 0; i < RT_TBE_FAST_ENTS && hit < 0 && ok; ++i)
        if (!g_rt_tbe_fast[i].st) hit = i;
    if (hit < 0 && ok) hit = (int)(g_rt_tbe_fast_next++ % RT_TBE_FAST_ENTS);
    if (hit >= 0) {
        g_rt_tbe_fast[hit].st = ok ? st : NULL;
        g_rt_tbe_fast[hit].ctx = ok ? st->cu.ctx : NULL;
        g_rt_tbe_fast[hit].mod = ok ? mod : NULL;
        g_rt_tbe_fast[hit].fn = fn;
    }
    pthread_mutex_unlock(&g_rt_tbe_fast_mu);
    if (ok && out) *out = fn;
    return ok;
}

/* Drops every entry of st (rt_cuda_shutdown, before its modules and context go away). */
__attribute__((unused)) static void rt_tbe_fast_unbind(const RtState *st) {
    pthread_mutex_lock(&g_rt_tbe_fast_mu);
    for (int i = 0; i < RT_TBE_FAST_ENTS; ++i)
        if (g_rt_tbe_fast[i].st == st) memset(&g_rt_tbe_fast[i], 0, sizeof(g_rt_tbe_fast[i]));
    pthread_mutex_unlock(&g_rt_tbe_fast_mu);
}

/* Copies st's fast functions when they belong to its current context and plan_recsys module. */
__attribute__((unused)) static bool rt_tbe_fast_lookup(const RtState *st, RtTbeFastFns *out) {
    bool ok = false;
    pthread_mutex_lock(&g_rt_tbe_fast_mu);
    for (int i = 0; i < RT_TBE_FAST_ENTS && !ok; ++i) {
        if (g_rt_tbe_fast[i].st == st && g_rt_tbe_fast[i].mod && g_rt_tbe_fast[i].mod == st->cu.plan_recsys_mod &&
            g_rt_tbe_fast[i].ctx == st->cu.ctx) {
            *out = g_rt_tbe_fast[i].fn;
            ok = true;
        }
    }
    pthread_mutex_unlock(&g_rt_tbe_fast_mu);
    return ok;
}

#endif /* RT_CUDA_TBE_FAST_BIND_DONE */

/* -------------------------------------------------------------------------
 * Part 3: host dispatch (RT_TBE_FAST_HOST; needs the rt_cuda_plan_ops.h launch helpers).
 * ------------------------------------------------------------------------- */
#if defined(RT_TBE_FAST_HOST) && defined(RT_CUDA_TBE_FAST_BIND_DONE) && !defined(RT_CUDA_TBE_FAST_HOST_DONE)
#define RT_CUDA_TBE_FAST_HOST_DONE 1

/* log2 of the lanes per bag / row run: nextpow2(D / 4), capped at 32. */
static inline int rt_tbe_fast_lg(int64_t D) {
    int64_t nvec = D / 4;
    int lg = 0;
    while (lg < 5 && ((int64_t)1 << lg) < nvec) ++lg;
    return lg;
}

static inline bool rt_tbe_fast_al16(CUdeviceptr p) { return (p & (CUdeviceptr)15) == 0; }

/* Shape and layout gate shared by both directions: real driver, f32 / bf16 / f16 table with D % 4 == 0 and
 * 4 <= D <= 256, rows addressable as non-negative i32, 16-byte aligned table base. */
static bool rt_tbe_fast_shape_ok(const RtState *st, const RtSlot *w, int64_t D, int64_t R) {
    return !st->cu.is_mock && (w->dtype == DT_F32 || w->dtype == DT_BF16 || w->dtype == DT_F16) && D >= 4 &&
           D <= 256 && (D & 3) == 0 && R >= 1 && R < (int64_t)INT32_MAX && rt_tbe_fast_al16(w->dev_ptr);
}

/* 16-bit table index (0 bf16, 1 f16) or -1 for f32. */
static inline int rt_tbe_fast_hidx(const RtSlot *w) {
    return w->dtype == DT_BF16 ? 0 : w->dtype == DT_F16 ? 1 : -1;
}

/* Resolves the fast functions for an eligible call. Returns 1 (use them), 0 (scalar path) or -1
 * (strict mode: eligible but unavailable, error set). */
static int rt_tbe_fast_select(RtState *st, bool eligible, bool half, RtTbeFastFns *fn,
                              char *errcode, char *errbuf, size_t errsz) {
    int mode = rt_tbe_fast_mode();
    if (mode == 0 || !eligible) return 0;
    if (rt_tbe_fast_lookup(st, fn) && (!half || fn->half)) return 1;
    /* Miss with a resident module (evicted or stale entry): resolve again, like g_rt_topk_fn / g_rt_bcopy. */
    if (st->cu.plan_recsys_mod && rt_tbe_fast_bind(st, st->cu.plan_recsys_mod, fn) && (!half || fn->half)) return 1;
    if (mode == 2) {
        rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_CUDA", "ALIEN_ML_TBE_FAST=2: fast TBE kernels unavailable");
        return -1;
    }
    return 0;
}

/* Fast TBE_FWD into pout. Returns 1 when launched, 0 when the scalar kernel must run, -1 on error. */
static int rt_tbe_fast_fwd(RtState *st, const RtSlot *w, const RtSlot *ro, const RtSlot *idx, const RtSlot *bo,
                           const RtSlot *psw, int64_t B, int64_t T, int64_t D, int mode, CUdeviceptr pout,
                           char *errcode, char *errbuf, size_t errsz) {
    int64_t R = D > 0 ? w->numel / D : 0, tb = 0;
    bool tb_ok = B > 0 && T > 0 && !__builtin_mul_overflow(B, T, &tb);
    int lg = rt_tbe_fast_lg(D);
    uint64_t gpb = 256u >> lg, ngx = tb_ok ? (((uint64_t)tb + gpb - 1) / gpb) : 0u;
    int hi = rt_tbe_fast_hidx(w);
    /* 16-bit rows: one 128-bit load covers 8 columns, so the lane group is nextpow2(D / 8) wide. */
    if (hi >= 0) {
        lg = rt_tbe_fast_lg(D / 2);
        gpb = 256u >> lg;
        ngx = tb_ok ? (((uint64_t)tb + gpb - 1) / gpb) : 0u;
    }
    bool eligible = tb_ok && rt_tbe_fast_shape_ok(st, w, D, R) && rt_tbe_fast_al16(pout) &&
                    ngx >= 1u && ngx <= (uint64_t)INT32_MAX && (hi < 0 || (D & 7) == 0);
    RtTbeFastFns fn;
    int sel = rt_tbe_fast_select(st, eligible, hi >= 0, &fn, errcode, errbuf, errsz);
    if (sel <= 0) return sel;
    int64_t L = idx->numel;
    int32_t mi = mode, i64 = idx->dtype == DT_I64, ro64 = ro->dtype == DT_I64, bo64 = bo->dtype == DT_I64, lgi = lg;
    CUdeviceptr pw = w->dev_ptr, pro = ro->dev_ptr, pidx = idx->dev_ptr, pbo = bo->dev_ptr,
                ppsw = psw ? psw->dev_ptr : (CUdeviceptr)0;
    void *params[16] = { &pw, &pro, &pidx, &pbo, &ppsw, &pout, &B, &T, &D, &L, &R, &mi, &i64, &ro64, &bo64, &lgi };
    CUfunction f = hi >= 0 ? fn.fwdh[hi] : D <= 128 ? fn.fwd4 : fn.fwd8;
    if (!rt_pr_launch(st, f, (unsigned int)ngx, 1u, 1u, 256u, 1u, 0u, params, "TBE_FWD fast", errcode, errbuf, errsz))
        return -1;
    return 1;
}

/* Device scratch layout of the fast backward (256-byte aligned regions). */
typedef struct RtTbeFastLayout {
    size_t key_a, key_b, val_a, val_b, heads, hist, lng, cnt, total;
    uint32_t ipt, ntiles, passes;
} RtTbeFastLayout;

static inline size_t rt_tbe_fast_up256(size_t x) { return (x + 255u) & ~(size_t)255u; }

/* Plans the radix passes and the scratch regions for L keys below R. */
static void rt_tbe_fast_layout(int64_t L, int64_t R, RtTbeFastLayout *lo) {
    uint32_t bits = 0;
    while (bits < 31 && ((int64_t)1 << bits) <= R) ++bits;
    lo->passes = (bits + 7u) / 8u;
    lo->ipt = 8u; /* tile = 2048 keys: the scatter kernel stages a whole tile in shared memory */
    size_t n = (size_t)(L > 0 ? L : 1), tile = 256u * lo->ipt;
    lo->ntiles = (uint32_t)((n + tile - 1) / tile);
    lo->key_a = 0;
    lo->key_b = lo->key_a + rt_tbe_fast_up256(n * 4u);
    lo->val_a = lo->key_b + rt_tbe_fast_up256(n * 4u);
    lo->val_b = lo->val_a + rt_tbe_fast_up256(n * 8u);
    lo->heads = lo->val_b + rt_tbe_fast_up256(n * 8u);
    lo->hist = lo->heads + rt_tbe_fast_up256(n * 8u);
    lo->lng = lo->hist + rt_tbe_fast_up256((size_t)lo->ntiles * 1024u);
    lo->cnt = lo->lng + rt_tbe_fast_up256((n / RT_TBF_LONG_MIN + 1u) * 8u);
    lo->total = lo->cnt + 256u; /* cnt: i64 active rows (direct mode) at +0, u32 long-run count at +8 */
}

/* Inputs of one fast backward run. */
typedef struct RtTbeFastBwdArgs {
    RtSlot *w, *acc;
    const RtSlot *dout, *ro, *idx, *bo, *psw;
    int64_t B, T, D, R;
    float lr, eps, wd, inv_d;
    int mode;
} RtTbeFastBwdArgs;

/* Stream-ordered launch chain: owner, keys, passes x (hist, scan, scatter), heads, update, long runs. */
static bool rt_tbe_fast_bwd_launch(RtState *st, const RtTbeFastFns *fn, const RtTbeFastLayout *lo,
                                   const RtTbeFastBwdArgs *a, CUdeviceptr base, CUdeviceptr p_cnt,
                                   bool *mutated, char *errcode, char *errbuf, size_t errsz) {
    int64_t B = a->B, T = a->T, L = a->idx->numel, R = a->R;
    uint32_t L32 = (uint32_t)L, R32 = (uint32_t)R, D32 = (uint32_t)a->D, ipt = lo->ipt, ntiles = lo->ntiles,
             nhist = 256u * lo->ntiles;
    int32_t mi = a->mode, i64 = a->idx->dtype == DT_I64, ro64 = a->ro->dtype == DT_I64,
            bo64 = a->bo->dtype == DT_I64, lgi = rt_tbe_fast_lg(a->D);
    float lr = a->lr, eps = a->eps, wd = a->wd, inv_d = a->inv_d;
    CUdeviceptr pro = a->ro->dev_ptr, pidx = a->idx->dev_ptr, pbo = a->bo->dev_ptr,
                ppsw = a->psw ? a->psw->dev_ptr : (CUdeviceptr)0, pw = a->w->dev_ptr, pacc = a->acc->dev_ptr,
                pdout = a->dout->dev_ptr, kin = base + lo->key_a, vin = base + lo->val_a,
                kout = base + lo->key_b, vout = base + lo->val_b, heads = base + lo->heads, hist = base + lo->hist;
    /* Position owners live in key_b (free until the first scatter); unowned positions keep the skip key. */
    void *po[9] = { &pro, &pbo, &kout, &B, &T, &L, &R, &ro64, &bo64 };
    void *pk[15] = { &pro, &pidx, &pbo, &ppsw, &kout, &kin, &vin, &B, &T, &L, &R, &mi, &i64, &ro64, &bo64 };
    unsigned int gb = rt_cuda_grid_1d((uint64_t)(B * T), 8u);
    if (!rt_pr_memset32(st, kout, 0u, (size_t)L, errcode, errbuf, errsz) ||
        !rt_pr_memset32(st, kin, 0xFFFFFFFFu, (size_t)L, errcode, errbuf, errsz) ||
        !rt_pr_launch(st, fn->owner, gb, 1u, 1u, 256u, 1u, 0u, po, "TBE_BWD fast owner", errcode, errbuf, errsz) ||
        !rt_pr_launch(st, fn->keys, gb, 1u, 1u, 256u, 1u, 0u, pk, "TBE_BWD fast keys", errcode, errbuf, errsz))
        return false;
    for (uint32_t p = 0; p < lo->passes; ++p) {
        uint32_t shift = 8u * p;
        void *ph[5] = { &kin, &hist, &L32, &shift, &ipt };
        void *pn[2] = { &hist, &nhist };
        void *pc[8] = { &kin, &vin, &kout, &vout, &hist, &L32, &shift, &ipt };
        if (!rt_pr_launch(st, fn->hist, ntiles, 1u, 1u, 256u, 1u, 0u, ph, "TBE_BWD fast hist", errcode, errbuf, errsz) ||
            !rt_pr_launch(st, fn->scan, 1u, 1u, 1u, 1024u, 1u, 0u, pn, "TBE_BWD fast scan", errcode, errbuf, errsz) ||
            !rt_pr_launch(st, fn->scatter, ntiles, 1u, 1u, 256u, 1u, 0u, pc, "TBE_BWD fast scatter",
                          errcode, errbuf, errsz))
            return false;
        CUdeviceptr tk = kin, tv = vin;
        kin = kout; vin = vout; kout = tk; vout = tv;
    }
    void *pd[5] = { &kin, &heads, &p_cnt, &L32, &R32 };
    unsigned int gh = rt_cuda_grid_1d((uint64_t)L, 1024u);
    if (!rt_pr_launch(st, fn->heads, gh, 1u, 1u, 256u, 1u, 0u, pd, "TBE_BWD fast heads", errcode, errbuf, errsz))
        return false;
    /* 128-thread CTAs pack the register-heavy update warps more densely; the grid strides over the runs. */
    uint64_t runs = (uint64_t)(L < R ? L : R), gpb = 128u >> lgi, ctas = (runs + gpb - 1) / gpb;
    if (ctas > 8192u) ctas = 8192u;
    CUdeviceptr lng = base + lo->lng, nlong = base + lo->cnt + 8u;
    void *pu[16] = { &pw, &pacc, &kin, &vin, &heads, &p_cnt, &pdout, &L32, &D32, &lr, &eps, &wd, &inv_d, &lgi,
                     &lng, &nlong };
    int hi = rt_tbe_fast_hidx(a->w);
    CUfunction fu = hi >= 0 ? (a->D <= 128 ? fn->upd4h[hi] : fn->upd8h[hi]) : a->D <= 128 ? fn->upd4 : fn->upd8;
    CUfunction fl = hi >= 0 ? (a->D <= 128 ? fn->long4h[hi] : fn->long8h[hi]) : a->D <= 128 ? fn->long4 : fn->long8;
    if (!rt_pr_launch(st, fu, (unsigned int)ctas, 1u, 1u, 128u, 1u, 0u, pu, "TBE_BWD fast update", errcode, errbuf, errsz))
        return false;
    if (mutated) *mutated = true;
    /* Deferred runs of >= RT_TBF_LONG_MIN positions: a CTA per run stages S dout rows at a time (S * D <= 4096). */
    uint32_t S = (uint32_t)(4096 / a->D);
    if (S > 64u) S = 64u;
    uint64_t lctas = (uint64_t)L / RT_TBF_LONG_MIN;
    if (lctas > 216u) lctas = 216u;
    void *pl[15] = { &pw, &pacc, &kin, &vin, &lng, &nlong, &pdout, &L32, &D32, &lr, &eps, &wd, &inv_d, &lgi, &S };
    return lctas == 0 || rt_pr_launch(st, fl, (unsigned int)lctas, 1u, 1u, 256u, 1u, 0u, pl, "TBE_BWD fast long runs",
                                      errcode, errbuf, errsz);
}

/* Fast TBE_BWD_ADAGRAD (arguments already validated by rt_cuda_op_tbe_bwd_adagrad). Scratch comes from the
 * plan-owned ps (stable addresses for capture) or a temporary slot; cnt_h receives the active-row count.
 * Returns 1 when handled, 0 when the scalar kernels must run, -1 on error. */
static int rt_tbe_fast_bwd(RtState *st, const RtTbeFastBwdArgs *a, RtCudaScratch *ps, uint64_t *cnt_h,
                           bool *mutated, char *errcode, char *errbuf, size_t errsz) {
    int64_t L = a->idx->numel, tb = 0;
    /* B==0 or T==0 is allowed here (unlike fwd, where out_n==0 returns early) and handled below as an empty no-op. */
    bool tb_ok = a->B >= 0 && a->T >= 0 && !__builtin_mul_overflow(a->B, a->T, &tb);
    bool eligible = tb_ok && L >= 0 && rt_tbe_fast_shape_ok(st, a->w, a->D, a->R) &&
                    rt_tbe_fast_al16(a->dout->dev_ptr) && L < (int64_t)INT32_MAX - 8192 &&
                    tb <= (int64_t)UINT32_MAX;
    if (!eligible || rt_tbe_fast_mode() == 0) return 0;
    if (!rt_cuda_ensure_plan_recsys_mod(st, errcode, errbuf, errsz)) return -1;
    RtTbeFastFns fn;
    int sel = rt_tbe_fast_select(st, eligible, rt_tbe_fast_hidx(a->w) >= 0, &fn, errcode, errbuf, errsz);
    if (sel <= 0) return sel;
    RtTbeFastLayout lo;
    rt_tbe_fast_layout(L, a->R, &lo);
    int cnt_slot = -1, tmp_slot = -1;
    uint64_t tmp_h = 0;
    CUdeviceptr base = 0;
    /* An empty batch launches nothing: no scratch, memset or stream drain, only the zero row count. */
    bool empty = tb == 0 || L == 0;
    if (!empty && ps) {
        bool fresh = false;
        if (!rt_cuda_scratch_ensure(st, ps, lo.total, &fresh, errcode, errbuf, errsz)) return -1;
        base = ps->ptr;
        /* The scalar kernels assume zeroed gradient rows in this scratch: make them re-zero it. */
        ps->dirty = true;
    } else if (!empty) {
        tmp_slot = rt_alloc_slot_ex(st, DT_U8, (int64_t)lo.total, false, &tmp_h, errbuf, errsz);
        if (tmp_slot < 0) {
            rt_cuda_plan_err(errcode, NULL, 0, "ERR_OOM", "");
            return -1;
        }
        base = st->slots[tmp_slot].dev_ptr;
    }
    CUdeviceptr p_cnt = empty ? (CUdeviceptr)0 : base + lo.cnt;
    bool ok = empty || rt_pr_memset32(st, base + lo.cnt, 0u, 4u, errcode, errbuf, errsz);
    if (cnt_h && ok) {
        cnt_slot = rt_alloc_slot_ex(st, DT_I64, 1, false, cnt_h, errbuf, errsz);
        if (cnt_slot < 0) {
            if (tmp_slot >= 0) rt_free_slot_idx(st, tmp_slot);
            rt_cuda_plan_err(errcode, NULL, 0, "ERR_OOM", "");
            return -1;
        }
        p_cnt = st->slots[cnt_slot].dev_ptr;
    }
    if (ok && cnt_slot >= 0) ok = rt_pr_memset32(st, p_cnt, 0u, 2u, errcode, errbuf, errsz);
    /* The plan's pre-capture warm-up only reserves buffers: the first graph launch applies the update. */
    if (ok && !st->plan_warmup_dry && !empty)
        ok = rt_tbe_fast_bwd_launch(st, &fn, &lo, a, base, p_cnt, mutated, errcode, errbuf, errsz);
    if (tmp_slot >= 0) {
        /* A later synchronous upload could reuse the pooled scratch: drain the stream first
         * (inside a caller's capture the pool is pinned to the graph instead). */
        if (!st->cu.is_capturing) (void)rt_cuda_sync(st);
        rt_free_slot_idx(st, tmp_slot);
    }
    if (!ok) {
        if (cnt_slot >= 0) { rt_free_slot_idx(st, cnt_slot); *cnt_h = 0; }
        return -1;
    }
    return 1;
}

/* CR8-W3: in-place SiLU over n elements of x (dtype dt) on the session stream (capturable once the plan_recsys module
 * is resident). Returns false with the error set when the kernel cannot run. */
static bool rt_cr8_silu_inplace(RtState *st, CUdeviceptr x, int64_t n, RtDtype dt, char *errcode, char *errbuf,
                                size_t errsz) {
    if (n <= 0) return true;
    if (dt != DT_F32 && dt != DT_BF16 && dt != DT_F16)
        return rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "SiLU epilogue needs f32 / bf16 / f16");
    if ((x & (CUdeviceptr)15) != 0) /* the kernel's 128-bit chunks */
        return rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "SiLU epilogue needs a 16-byte aligned buffer");
    if (!rt_cuda_ensure_plan_recsys_mod(st, errcode, errbuf, errsz)) return false;
    RtTbeFastFns fn;
    memset(&fn, 0, sizeof(fn));
    bool have = rt_tbe_fast_lookup(st, &fn) || rt_tbe_fast_bind(st, st->cu.plan_recsys_mod, &fn);
    if (!have || !fn.silu)
        return rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_CUDA", "SiLU epilogue kernel unavailable");
    int32_t dti = dt == DT_F32 ? 0 : dt == DT_BF16 ? 1 : 2;
    uint64_t nn = (uint64_t)n, chunks = nn / (dt == DT_F32 ? 4u : 8u) + 1u;
    /* Grid-stride over 16-byte chunks: about one resident wave (1024 x 256 threads), not one thread per element. */
    unsigned int gx = rt_cuda_grid_1d(chunks, 256u);
    if (gx > 1024u) gx = 1024u;
    void *params[3] = { &x, &nn, &dti };
    return rt_pr_launch(st, fn.silu, gx, 1u, 1u, 256u, 1u, 0u, params, "SiLU epilogue", errcode, errbuf, errsz);
}

#endif /* RT_CUDA_TBE_FAST_HOST_DONE */
