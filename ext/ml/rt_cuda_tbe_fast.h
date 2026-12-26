/* CR5-W3 / CR8-W3: warp-per-bag vectorized CUDA TBE_FWD (f32 / bf16 / f16) and deterministic
 * radix-sort TBE_BWD_ADAGRAD (with optional stochastic rounding on 16-bit tables), plus the CR8
 * in-place SiLU epilogue.
 *
 * Part 1 (always): RT_CUDA_TBE_FAST_PTX_SRC (Pure-Alien PTX overlay emitted by emit_ml_ptx.aln
 *   from emit_tbe_fast.aln; PTX 7.0 sm_80, 0-spill; appended to RT_CUDA_PLAN_RECSYS_PTX).
 * Part 2 (with rt_common.h): per-session CUfunction cache keyed on (RtState, CUcontext, CUmodule),
 *   using Typed Alien-S rcf_as_cache_slot and unbound by rt_cuda_shutdown.
 * Part 3 (RT_TBE_FAST_HOST): host dispatch used by rt_cuda_op_tbe_fwd / rt_cuda_op_tbe_bwd_adagrad.
 *   Eligibility, 256B-aligned radix scratch layout, SiLU planning, and full backward launch-step
 *   scheduling live in freestanding Typed Alien-S (ext/ml/kernels/rt_cuda_recsys_fast_leaves.aln).
 *   Gradients are never materialized and no float atomics are used, so backward is deterministic
 *   and bit-identical to the CPU reference for f32, bf16, and f16 tables with monotone offsets.
 *   With malformed overlapping bag offsets (rejected by the CPU op) each index position counts
 *   once, for the highest covering valid bag, where the scalar kernels count it once per covering
 *   bag. ALIEN_ML_TBE_FAST=0/1/2 disables, enables (default), or requires the fast kernels. */

#ifndef RT_CUDA_TBE_FAST_PTX_DONE
#define RT_CUDA_TBE_FAST_PTX_DONE 1

/* Runs with at least RT_TBF_LONG_MIN sorted positions go to the long-run kernel. */
#define RT_TBF_LONG_MIN 128

#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cuda_tbe_fast_ptx.h"
#else
#define RT_CUDA_TBE_F32_PTX_SRC ""
#define RT_CUDA_TBE_HALF_PTX_SRC ""
#define RT_CUDA_CR8_EW_PTX_SRC ""
#define RT_CUDA_TBE_SR_PTX_SRC ""
#endif

/* Inside the runtime (rt_common.h included first) expose f32 + half + SiLU entries; a standalone
 * include (the CR5 libc-only PTX extractor) keeps the 12 CR5 f32 entries. */
#if defined(ALIEN_ML_RT_COMMON_H)
#define RT_CUDA_TBE_FAST_PTX_SRC RT_CUDA_TBE_F32_PTX_SRC RT_CUDA_TBE_HALF_PTX_SRC RT_CUDA_CR8_EW_PTX_SRC
#else
#define RT_CUDA_TBE_FAST_PTX_SRC RT_CUDA_TBE_F32_PTX_SRC
#endif

#endif /* RT_CUDA_TBE_FAST_PTX_DONE */

/* -------------------------------------------------------------------------
 * Part 2: per-session function binding (needs rt_common.h).
 * ------------------------------------------------------------------------- */
#if defined(ALIEN_ML_RT_COMMON_H) && !defined(RT_CUDA_TBE_FAST_BIND_DONE)
#define RT_CUDA_TBE_FAST_BIND_DONE 1

#ifndef ALIEN_ML_HAVE_CUDA_RECSYS_FAST_LEAVES
#error "ext/ml/rt_cuda_tbe_fast.h requires -DALIEN_ML_HAVE_CUDA_RECSYS_FAST_LEAVES + rt_cuda_recsys_fast_leaves.o"
#endif
extern int64_t rcf_as_parse_mode(const uint8_t *s, int64_t n);
extern int64_t rcf_as_tbe_fwd_plan(const uint8_t *req, int64_t req_n, uint8_t *out, int64_t out_n);
extern int64_t rcf_as_tbe_bwd_plan(const uint8_t *req, int64_t req_n, uint8_t *out, int64_t out_n);
extern int64_t rcf_as_silu_plan(int64_t x_ptr, int64_t n, int64_t dt, uint8_t *out, int64_t out_n);
extern int64_t rcf_as_cache_slot(const uint8_t *tbl, int64_t tbl_n, int64_t stride, int64_t ents,
                                 int64_t st, int64_t ctx, int64_t mod, int64_t next, int64_t op);
extern int64_t rcf_as_tbe_bwd_schedule(const uint8_t *lo, int64_t lo_n, const uint8_t *in, int64_t in_n,
                                       uint8_t *out, int64_t out_n);

typedef struct RtTbeFastFns {
    CUfunction fwd4, fwd8, owner, keys, hist, scan, scatter, heads, upd4, upd8, long4, long8;
    /* CR8-W3 16-bit tables, [0] bf16 / [1] f16; half is set when all ten resolved. */
    CUfunction fwdh[2], upd4h[2], upd8h[2], long4h[2], long8h[2];
    CUfunction upd4hsr[2], upd8hsr[2], long4hsr[2], long8hsr[2], pr_sr;
    bool half, half_sr;
    CUfunction silu; /* CR8-W3 in-place SiLU of the cuBLASLt silu_bias epilogue (optional) */
} RtTbeFastFns;

/* Per-session function cache keyed by live (st, CUcontext, CUmodule); evicted/stale entries rebind
 * on demand so the 16-slot capacity bounds memory rather than availability. */
typedef struct RtTbeFastEnt { const RtState *st; CUcontext ctx; CUmodule mod; RtTbeFastFns fn; } RtTbeFastEnt;

#define RT_TBE_FAST_ENTS 16
_Static_assert(sizeof(void *) == 8 && offsetof(RtTbeFastEnt, st) == 0 &&
               offsetof(RtTbeFastEnt, ctx) == 8 && offsetof(RtTbeFastEnt, mod) == 16, "TBE cache ABI");
static RtTbeFastEnt g_rt_tbe_fast[RT_TBE_FAST_ENTS];
static unsigned g_rt_tbe_fast_next;
static pthread_mutex_t g_rt_tbe_fast_mu = PTHREAD_MUTEX_INITIALIZER;

static int64_t rt_tbe_cache_slot(const RtState *st, CUcontext ctx, CUmodule mod, int64_t op) {
    return rcf_as_cache_slot((const uint8_t *)g_rt_tbe_fast, (int64_t)sizeof(g_rt_tbe_fast),
                             (int64_t)sizeof(RtTbeFastEnt), RT_TBE_FAST_ENTS, (int64_t)(uintptr_t)st,
                             (int64_t)(uintptr_t)ctx, (int64_t)(uintptr_t)mod, (int64_t)g_rt_tbe_fast_next, op);
}

/* ALIEN_ML_TBE_FAST: 0 = scalar only, 1 (default) = fast when eligible, 2 = fail if unavailable. */
__attribute__((unused)) static int rt_tbe_fast_mode(void) {
    const char *e = getenv("ALIEN_ML_TBE_FAST");
    int64_t m = e ? rcf_as_parse_mode((const uint8_t *)e, !e[0] ? 0 : !e[1] ? 1 : !e[2] ? 2 : 3) : 1;
    return m < 0 ? 0 : (int)m;
}

static bool rt_tbe_bind_syms(RtState *st, CUmodule mod, CUfunction **dst, const char *const *names, size_t n) {
    for (size_t i = 0; i < n; ++i)
        if (st->cu.cuModuleGetFunction(dst[i], mod, names[i]) != CUDA_SUCCESS || !*dst[i]) return false;
    return true;
}

/* Binds the 8 half-precision (bf16/f16 x v4/v8 x update/long) backward kernels with suffix sfx ("" or "_sr"). */
static bool rt_tbe_bind_half(RtState *st, CUmodule mod, CUfunction u4[2], CUfunction u8[2],
                             CUfunction l4[2], CUfunction l8[2], const char *sfx) {
    const char *dt[2] = { "bf16", "f16" }, *pfx[4] = { "update_v4", "update_v8", "long_v4", "long_v8" };
    CUfunction *dst[4] = { u4, u8, l4, l8 };
    char nm[64];
    for (int k = 0; k < 4; ++k)
        for (int d = 0; d < 2; ++d) {
            snprintf(nm, sizeof(nm), "alien_tbe_bwd_%s_%s%s", pfx[k], dt[d], sfx);
            if (st->cu.cuModuleGetFunction(&dst[k][d], mod, nm) != CUDA_SUCCESS || !dst[k][d]) return false;
        }
    return true;
}

/* Resolves the fast entries of a freshly loaded plan_recsys module for st. Returns whether all 12
 * CR5 f32 entries resolved; out (optional) receives them even if a later bind evicts the entry. */
__attribute__((unused)) static bool rt_tbe_fast_bind(RtState *st, CUmodule mod, RtTbeFastFns *out) {
    RtTbeFastFns fn = { 0 };
    CUfunction *f32_p[12] = { &fn.fwd4, &fn.fwd8, &fn.owner, &fn.keys, &fn.hist, &fn.scan,
                              &fn.scatter, &fn.heads, &fn.upd4, &fn.upd8, &fn.long4, &fn.long8 };
    const char *f32_n[12] = { "alien_tbe_fwd_v4", "alien_tbe_fwd_v8", "alien_tbe_bwd_owner", "alien_tbe_bwd_keys",
                              "alien_tbe_rs_hist", "alien_tbe_rs_scan", "alien_tbe_rs_scatter", "alien_tbe_bwd_heads",
                              "alien_tbe_bwd_update_v4", "alien_tbe_bwd_update_v8",
                              "alien_tbe_bwd_long_v4", "alien_tbe_bwd_long_v8" };
    CUfunction *fh_p[2] = { &fn.fwdh[0], &fn.fwdh[1] };
    const char *fh_n[2] = { "alien_tbe_fwd_bf16", "alien_tbe_fwd_f16" };
    bool ok = mod != NULL && st->cu.cuModuleGetFunction != NULL && rt_tbe_bind_syms(st, mod, f32_p, f32_n, 12);
    fn.half = ok && rt_tbe_bind_syms(st, mod, fh_p, fh_n, 2) &&
              rt_tbe_bind_half(st, mod, fn.upd4h, fn.upd8h, fn.long4h, fn.long8h, "");
    fn.half_sr = fn.half && rt_tbe_bind_half(st, mod, fn.upd4hsr, fn.upd8hsr, fn.long4hsr, fn.long8hsr, "_sr");
    if (ok && st->cu.cuModuleGetFunction(&fn.pr_sr, mod, "alien_pr_tbe_adagrad_sr") != CUDA_SUCCESS) fn.pr_sr = NULL;
    if (ok && st->cu.cuModuleGetFunction(&fn.silu, mod, "alien_cr8_silu_ip") != CUDA_SUCCESS) fn.silu = NULL;
    pthread_mutex_lock(&g_rt_tbe_fast_mu);
    int64_t r = rt_tbe_cache_slot(st, NULL, NULL, ok ? 1 : 2);
    if (r >= 0) {
        if (r >> 32) g_rt_tbe_fast_next++;
        g_rt_tbe_fast[(int)(r & 0xffffffffLL)] = (RtTbeFastEnt){ ok ? st : NULL, ok ? st->cu.ctx : NULL,
                                                                 ok ? mod : NULL, fn };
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
    pthread_mutex_lock(&g_rt_tbe_fast_mu);
    int64_t hit = rt_tbe_cache_slot(st, st->cu.ctx, st->cu.plan_recsys_mod, 0);
    if (hit >= 0) *out = g_rt_tbe_fast[hit].fn;
    pthread_mutex_unlock(&g_rt_tbe_fast_mu);
    return hit >= 0;
}

#endif /* RT_CUDA_TBE_FAST_BIND_DONE */

/* -------------------------------------------------------------------------
 * Part 3: host dispatch (RT_TBE_FAST_HOST; needs rt_cuda_plan_ops.h launch helpers).
 * ------------------------------------------------------------------------- */
#if defined(RT_TBE_FAST_HOST) && defined(RT_CUDA_TBE_FAST_BIND_DONE) && !defined(RT_CUDA_TBE_FAST_HOST_DONE)
#define RT_CUDA_TBE_FAST_HOST_DONE 1

typedef struct RcfTbeReq {
    int64_t is_mock, w_dtype, w_numel;
    uint64_t pw, pout;
    int64_t nb, nt, nd, nl, nr;
} RcfTbeReq;
typedef struct RcfTbeFwdPlan { int64_t nr, hi, lg, ngx, kern_sel; } RcfTbeFwdPlan;
typedef struct RcfTbeBwdPlan {
    int64_t hi, lg, empty, kern_sel;
    uint64_t key_a, key_b, val_a, val_b, heads, hist, lng, cnt, total;
    int64_t ipt, ntiles, passes, nhist, gb, gh, ctas, stage_s, lctas;
} RcfTbeBwdPlan;
typedef struct RcfSiluPlan { int64_t dti, gx; } RcfSiluPlan;
typedef struct RcfTbeBwdIn {
    uint64_t pw, pacc, pdout, pro, pidx, pbo, ppsw, base, p_cnt;
    int64_t nb, nt, nl, nr, nd, w_dtype, mode, dt_flags;
    uint64_t lr_eps, wd_invd;
    int64_t sr_mode;
    uint64_t sr_keys;
} RcfTbeBwdIn;
typedef struct RcfTbeStep { uint64_t kind, fn_id, gx, bx, sets_mut, args[18]; } RcfTbeStep;

#define O(T, f, o) (offsetof(T, f) == (o))
_Static_assert(__BYTE_ORDER__ == __ORDER_LITTLE_ENDIAN__ && DT_F32 == 0 && DT_F16 == 7 &&
               DT_BF16 == 8 && RT_TBF_LONG_MIN == 128 && sizeof(RcfSiluPlan) == 16 &&
               O(RcfSiluPlan, dti, 0) && O(RcfSiluPlan, gx, 8), "TBE const/SiLU ABI");
_Static_assert(sizeof(RcfTbeReq) == 80 && O(RcfTbeReq, is_mock, 0) && O(RcfTbeReq, w_dtype, 8) &&
               O(RcfTbeReq, w_numel, 16) && O(RcfTbeReq, pw, 24) && O(RcfTbeReq, pout, 32) &&
               O(RcfTbeReq, nb, 40) && O(RcfTbeReq, nt, 48) && O(RcfTbeReq, nd, 56) &&
               O(RcfTbeReq, nl, 64) && O(RcfTbeReq, nr, 72) && sizeof(RcfTbeFwdPlan) == 40 &&
               O(RcfTbeFwdPlan, nr, 0) && O(RcfTbeFwdPlan, hi, 8) && O(RcfTbeFwdPlan, lg, 16) &&
               O(RcfTbeFwdPlan, ngx, 24) && O(RcfTbeFwdPlan, kern_sel, 32), "RcfTbeReq/Fwd ABI");
_Static_assert(sizeof(RcfTbeBwdPlan) == 176 && O(RcfTbeBwdPlan, hi, 0) && O(RcfTbeBwdPlan, lg, 8) &&
               O(RcfTbeBwdPlan, empty, 16) && O(RcfTbeBwdPlan, kern_sel, 24) && O(RcfTbeBwdPlan, key_a, 32) &&
               O(RcfTbeBwdPlan, key_b, 40) && O(RcfTbeBwdPlan, val_a, 48) && O(RcfTbeBwdPlan, val_b, 56) &&
               O(RcfTbeBwdPlan, heads, 64) && O(RcfTbeBwdPlan, hist, 72) && O(RcfTbeBwdPlan, lng, 80) &&
               O(RcfTbeBwdPlan, cnt, 88) && O(RcfTbeBwdPlan, total, 96) && O(RcfTbeBwdPlan, ipt, 104) &&
               O(RcfTbeBwdPlan, ntiles, 112) && O(RcfTbeBwdPlan, passes, 120) && O(RcfTbeBwdPlan, nhist, 128) &&
               O(RcfTbeBwdPlan, gb, 136) && O(RcfTbeBwdPlan, gh, 144) && O(RcfTbeBwdPlan, ctas, 152) &&
               O(RcfTbeBwdPlan, stage_s, 160) && O(RcfTbeBwdPlan, lctas, 168), "RcfTbeBwdPlan ABI");
_Static_assert(sizeof(RcfTbeBwdIn) == 168 && O(RcfTbeBwdIn, pw, 0) && O(RcfTbeBwdIn, pacc, 8) &&
               O(RcfTbeBwdIn, pdout, 16) && O(RcfTbeBwdIn, pro, 24) && O(RcfTbeBwdIn, pidx, 32) &&
               O(RcfTbeBwdIn, pbo, 40) && O(RcfTbeBwdIn, ppsw, 48) && O(RcfTbeBwdIn, base, 56) &&
               O(RcfTbeBwdIn, p_cnt, 64) && O(RcfTbeBwdIn, nb, 72) && O(RcfTbeBwdIn, nt, 80) &&
               O(RcfTbeBwdIn, nl, 88) && O(RcfTbeBwdIn, nr, 96) && O(RcfTbeBwdIn, nd, 104) &&
               O(RcfTbeBwdIn, w_dtype, 112) && O(RcfTbeBwdIn, mode, 120) && O(RcfTbeBwdIn, dt_flags, 128) &&
               O(RcfTbeBwdIn, lr_eps, 136) && O(RcfTbeBwdIn, wd_invd, 144) && O(RcfTbeBwdIn, sr_mode, 152) &&
               O(RcfTbeBwdIn, sr_keys, 160) && sizeof(RcfTbeStep) == 184 && O(RcfTbeStep, kind, 0) &&
               O(RcfTbeStep, fn_id, 8) && O(RcfTbeStep, gx, 16) && O(RcfTbeStep, bx, 24) &&
               O(RcfTbeStep, sets_mut, 32) && O(RcfTbeStep, args, 40), "RcfTbeBwdIn/Step ABI");
#undef O

/* Resolves the fast functions for an eligible call: 1 (use them), 0 (scalar path), -1 (strict error). */
static int rt_tbe_fast_select(RtState *st, bool eligible, bool half, bool sr, RtTbeFastFns *fn,
                              char *errcode, char *errbuf, size_t errsz) {
    int mode = rt_tbe_fast_mode();
    if (mode == 0 || !eligible) return 0;
    if (rt_tbe_fast_lookup(st, fn) && (!half || fn->half) && (!sr || fn->half_sr)) return 1;
    if (st->cu.plan_recsys_mod && rt_tbe_fast_bind(st, st->cu.plan_recsys_mod, fn) &&
        (!half || fn->half) && (!sr || fn->half_sr)) return 1;
    if (mode != 2) return 0;
    rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_CUDA", "ALIEN_ML_TBE_FAST=2: fast TBE kernels unavailable");
    return -1;
}

/* Fast TBE_FWD into pout. Returns 1 when launched, 0 when the scalar kernel must run, -1 on error. */
static int rt_tbe_fast_fwd(RtState *st, const RtSlot *w, const RtSlot *ro, const RtSlot *idx, const RtSlot *bo,
                           const RtSlot *psw, int64_t B, int64_t T, int64_t D, int mode, CUdeviceptr pout,
                           char *errcode, char *errbuf, size_t errsz) {
    RcfTbeReq req = { st->cu.is_mock, (int64_t)w->dtype, w->numel, (uint64_t)w->dev_ptr, (uint64_t)pout,
                      B, T, D, 0, 0 };
    RcfTbeFwdPlan fp;
    int64_t frc = rcf_as_tbe_fwd_plan((const uint8_t *)&req, (int64_t)sizeof(req), (uint8_t *)&fp, (int64_t)sizeof(fp));
    if (frc < 0) { rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "TBE_FWD fast plan failed"); return -1; }
    RtTbeFastFns fn;
    int sel = rt_tbe_fast_select(st, frc > 0, frc > 0 && fp.hi >= 0, false, &fn, errcode, errbuf, errsz);
    if (sel <= 0) return sel;
    int64_t L = idx->numel, R = fp.nr;
    int32_t mi = mode, i64 = idx->dtype == DT_I64, ro64 = ro->dtype == DT_I64, bo64 = bo->dtype == DT_I64,
            lgi = (int32_t)fp.lg;
    CUdeviceptr pw = w->dev_ptr, pro = ro->dev_ptr, pidx = idx->dev_ptr, pbo = bo->dev_ptr,
                ppsw = psw ? psw->dev_ptr : (CUdeviceptr)0;
    void *params[16] = { &pw, &pro, &pidx, &pbo, &ppsw, &pout, &B, &T, &D, &L, &R, &mi, &i64, &ro64, &bo64, &lgi };
    CUfunction f = fp.kern_sel == 0 ? fn.fwd4 : fp.kern_sel == 1 ? fn.fwd8 : fn.fwdh[fp.kern_sel - 2];
    return rt_pr_launch(st, f, (unsigned)fp.ngx, 1u, 1u, 256u, 1u, 0u, params, "TBE_FWD fast",
                        errcode, errbuf, errsz) ? 1 : -1;
}

typedef RcfTbeBwdPlan RtTbeFastLayout;

/* Plans 256B-aligned radix scratch regions for L keys below R via rcf_as_tbe_bwd_plan. */
__attribute__((unused)) static inline void rt_tbe_fast_layout(int64_t L, int64_t R, RtTbeFastLayout *lo) {
    RcfTbeReq req = { 0, (int64_t)DT_F32, 0, 0, 0, 1, 1, 32, L, R };
    if (rcf_as_tbe_bwd_plan((const uint8_t *)&req, (int64_t)sizeof(req), (uint8_t *)lo, (int64_t)sizeof(*lo)) <= 0)
        memset(lo, 0, sizeof(*lo));
}

typedef struct RtTbeFastBwdArgs {
    RtSlot *w, *acc;
    const RtSlot *dout, *ro, *idx, *bo, *psw;
    int64_t B, T, D, R;
    float lr, eps, wd, inv_d;
    int mode, sr_mode;
    uint32_t sr_k0, sr_k1;
} RtTbeFastBwdArgs;

static inline uint64_t rt_tbe_pack_f32_pair(float lo_f, float hi_f) {
    uint32_t a = 0, b = 0; memcpy(&a, &lo_f, 4); memcpy(&b, &hi_f, 4);
    return (uint64_t)a | ((uint64_t)b << 32);
}

/* Stream-ordered launch chain planned by rcf_as_tbe_bwd_schedule: memset, owner, keys, radix passes,
 * heads, update (sets *mutated on success), and optional long runs.
 * Position owners live in key_b (free until the first scatter); unowned positions keep the skip key. */
static bool rt_tbe_fast_bwd_launch(RtState *st, const RtTbeFastFns *fn, const RtTbeFastLayout *lo,
                                   const RtTbeFastBwdArgs *a, CUdeviceptr base, CUdeviceptr p_cnt,
                                   bool *mutated, char *errcode, char *errbuf, size_t errsz) {
    RcfTbeBwdIn in = {
        (uint64_t)a->w->dev_ptr, (uint64_t)a->acc->dev_ptr, (uint64_t)a->dout->dev_ptr,
        (uint64_t)a->ro->dev_ptr, (uint64_t)a->idx->dev_ptr, (uint64_t)a->bo->dev_ptr,
        a->psw ? (uint64_t)a->psw->dev_ptr : 0u, (uint64_t)base, (uint64_t)p_cnt,
        a->B, a->T, a->idx->numel, a->R, a->D, (int64_t)a->w->dtype, (int64_t)a->mode,
        (a->idx->dtype == DT_I64) | ((a->ro->dtype == DT_I64) << 1) | ((a->bo->dtype == DT_I64) << 2),
        rt_tbe_pack_f32_pair(a->lr, a->eps), rt_tbe_pack_f32_pair(a->wd, a->inv_d),
        (int64_t)a->sr_mode, (uint64_t)a->sr_k0 | ((uint64_t)a->sr_k1 << 32)
    };
    RcfTbeStep steps[19];
    int64_t ns = rcf_as_tbe_bwd_schedule((const uint8_t *)lo, (int64_t)sizeof(*lo), (const uint8_t *)&in,
                                         (int64_t)sizeof(in), (uint8_t *)steps, (int64_t)sizeof(steps));
    if (ns < 1 || ns > 19)
        return rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "TBE_BWD fast schedule failed");
    CUfunction ftab[26] = {
        fn->owner, fn->keys, fn->hist, fn->scan, fn->scatter, fn->heads,
        fn->upd4, fn->upd8, fn->upd4h[0], fn->upd8h[0], fn->upd4h[1], fn->upd8h[1],
        fn->upd4hsr[0], fn->upd8hsr[0], fn->upd4hsr[1], fn->upd8hsr[1],
        fn->long4, fn->long8, fn->long4h[0], fn->long8h[0], fn->long4h[1], fn->long8h[1],
        fn->long4hsr[0], fn->long8hsr[0], fn->long4hsr[1], fn->long8hsr[1]
    };
    static const char *const tags[10] = {
        NULL, NULL, "TBE_BWD fast owner", "TBE_BWD fast keys", "TBE_BWD fast hist", "TBE_BWD fast scan",
        "TBE_BWD fast scatter", "TBE_BWD fast heads", "TBE_BWD fast update", "TBE_BWD fast long runs"
    };
    for (int64_t i = 0; i < ns; ++i) {
        RcfTbeStep *s = &steps[i];
        if (s->kind < 1 || s->kind > 9 || s->fn_id >= 26) return false;
        if (s->kind == 1) {
            if (!rt_pr_memset32(st, (CUdeviceptr)s->args[0], (uint32_t)s->args[1], (size_t)s->args[2],
                                errcode, errbuf, errsz)) return false;
            continue;
        }
        void *pp[18];
        for (int j = 0; j < 18; ++j) pp[j] = &s->args[j];
        if (!rt_pr_launch(st, ftab[s->fn_id], (unsigned)s->gx, 1u, 1u, (unsigned)s->bx, 1u, 0u,
                          pp, tags[s->kind], errcode, errbuf, errsz)) return false;
        if (s->sets_mut && mutated) *mutated = true;
    }
    return true;
}

/* Fast TBE_BWD_ADAGRAD (arguments already validated by rt_cuda_op_tbe_bwd_adagrad).
 * Returns 1 when handled, 0 when the scalar kernels must run, -1 on error. */
static int rt_tbe_fast_bwd(RtState *st, const RtTbeFastBwdArgs *a, RtCudaScratch *ps, uint64_t *cnt_h,
                           bool *mutated, char *errcode, char *errbuf, size_t errsz) {
    RcfTbeReq req = { st->cu.is_mock, (int64_t)a->w->dtype, a->w->numel, (uint64_t)a->w->dev_ptr,
                      (uint64_t)a->dout->dev_ptr, a->B, a->T, a->D, a->idx->numel, a->R };
    RcfTbeBwdPlan lo;
    int64_t brc = rcf_as_tbe_bwd_plan((const uint8_t *)&req, (int64_t)sizeof(req), (uint8_t *)&lo, (int64_t)sizeof(lo));
    if (brc < 0) { rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "TBE_BWD fast plan failed"); return -1; }
    if (brc == 0 || rt_tbe_fast_mode() == 0) return 0;
    if (!rt_cuda_ensure_plan_recsys_mod(st, errcode, errbuf, errsz)) return -1;
    RtTbeFastFns fn;
    int sel = rt_tbe_fast_select(st, true, lo.hi >= 0, a->sr_mode == 1 && a->w->dtype != DT_F32,
                                 &fn, errcode, errbuf, errsz);
    if (sel <= 0) return sel;
    int cnt_slot = -1, tmp_slot = -1;
    uint64_t tmp_h = 0;
    CUdeviceptr base = 0;
    /* Empty batch (B*T==0 or L==0): zero active_cnt without allocating scratch. */
    bool empty = lo.empty != 0, fresh = false;
    if (!empty && ps) {
        if (!rt_cuda_scratch_ensure(st, ps, (size_t)lo.total, &fresh, errcode, errbuf, errsz)) return -1;
        base = ps->ptr;
        /* Mark shared plan scratch dirty so scalar clear-on-demand sees writes. */
        ps->dirty = true;
    } else if (!empty) {
        tmp_slot = rt_alloc_slot_ex(st, DT_U8, (int64_t)lo.total, false, &tmp_h, errbuf, errsz);
        if (tmp_slot < 0) { rt_cuda_plan_err(errcode, NULL, 0, "ERR_OOM", ""); return -1; }
        base = st->slots[tmp_slot].dev_ptr;
    }
    CUdeviceptr p_cnt = empty ? (CUdeviceptr)0 : base + lo.cnt;
    bool ok = empty || rt_pr_memset32(st, base + lo.cnt, 0u, 4u, errcode, errbuf, errsz);
    if (cnt_h && ok) {
        cnt_slot = rt_alloc_slot_ex(st, DT_I64, 1, false, cnt_h, errbuf, errsz);
        if (cnt_slot < 0) ok = rt_cuda_plan_err(errcode, NULL, 0, "ERR_OOM", "");
        else p_cnt = st->slots[cnt_slot].dev_ptr;
    }
    if (ok && cnt_slot >= 0) ok = rt_pr_memset32(st, p_cnt, 0u, 2u, errcode, errbuf, errsz);
    /* Warmup dry-run sizes scratch without mutating weights; sync before freeing temp scratch outside capture. */
    if (ok && !st->plan_warmup_dry && !empty)
        ok = rt_tbe_fast_bwd_launch(st, &fn, &lo, a, base, p_cnt, mutated, errcode, errbuf, errsz);
    if (tmp_slot >= 0) { if (!st->cu.is_capturing) (void)rt_cuda_sync(st); rt_free_slot_idx(st, tmp_slot); }
    if (!ok) { if (cnt_slot >= 0) { rt_free_slot_idx(st, cnt_slot); *cnt_h = 0; } return -1; }
    return 1;
}

/* CR8-W3: in-place SiLU over n elements of x (dtype dt) on the session stream. */
static bool rt_cr8_silu_inplace(RtState *st, CUdeviceptr x, int64_t n, RtDtype dt,
                                char *errcode, char *errbuf, size_t errsz) {
    RcfSiluPlan sp;
    int64_t sr = rcf_as_silu_plan((int64_t)x, n, (int64_t)dt, (uint8_t *)&sp, (int64_t)sizeof(sp));
    if (sr == 0) return true;
    if (sr < 0)
        return rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_INVALID_ARG",
                                sr == -2 ? "SiLU epilogue needs f32 / bf16 / f16"
                                         : sr == -3 ? "SiLU epilogue needs a 16-byte aligned buffer"
                                                    : "SiLU epilogue plan failed");
    if (!rt_cuda_ensure_plan_recsys_mod(st, errcode, errbuf, errsz)) return false;
    RtTbeFastFns fn = { 0 };
    bool have = rt_tbe_fast_lookup(st, &fn) || rt_tbe_fast_bind(st, st->cu.plan_recsys_mod, &fn);
    if (!have || !fn.silu)
        return rt_cuda_plan_err(errcode, errbuf, errsz, "ERR_CUDA", "SiLU epilogue kernel unavailable");
    int32_t dti = (int32_t)sp.dti;
    uint64_t nn = (uint64_t)n;
    void *params[3] = { &x, &nn, &dti };
    return rt_pr_launch(st, fn.silu, (unsigned)sp.gx, 1u, 1u, 256u, 1u, 0u, params, "SiLU epilogue",
                        errcode, errbuf, errsz);
}

#endif /* RT_CUDA_TBE_FAST_HOST_DONE */
