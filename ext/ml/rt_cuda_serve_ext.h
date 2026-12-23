#ifndef ALIEN_ML_RT_CUDA_SERVE_EXT_H
#define ALIEN_ML_RT_CUDA_SERVE_EXT_H

/* -------------------------------------------------------------------------
 * Production serving runtime kernels (Wave 4/5): thin C11 CUDA driver wrappers.
 * Pure-CPU validation, shape/overflow/aliasing/alignment checks and split/chunk/
 * grid planning live in ext/ml/kernels/rt_w4c_mla_serve_leaves.aln (w4c_sv_*).
 * Pure-Alien PTX overlay (rt_cuda_serve_ext_ptx.h) is emitted at build time
 * from ext/ml/kernels/emit_serve_ext.aln (0 .local, 0 spills, 0 B stack).
 * ------------------------------------------------------------------------- */

#include "rt_common.h"

#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#ifndef ALIEN_ML_HAVE_W4C_LEAVES
#error "rt_cuda_serve_ext.h requires -DALIEN_ML_HAVE_W4C_LEAVES + rt_w4c_mla_serve_leaves.o on PTX builds"
#endif
#include "rt_cuda_serve_ext_ptx.h"
#endif
#ifndef ALIEN_ML_HAVE_C8D2A_LEAVES
#error "rt_cuda_serve_ext.h requires -DALIEN_ML_HAVE_C8D2A_LEAVES + rt_c8d2a_ann_serve_leaves.o"
#endif


typedef struct { uint64_t ptr, base, nbytes, avail; uint32_t dtype, flags; } W4cSvSlot;
typedef struct {
    uint8_t vi, nargs;
    int8_t w4c_op;
    uint8_t ns, nt;
    int8_t fidx, si_idx, dt_idx;
    uint8_t sidx[11], tidx[21], pad[8];
} C8d2aSvMeta;
_Static_assert(sizeof(W4cSvSlot) == 40 && offsetof(W4cSvSlot, ptr) == 0 && offsetof(W4cSvSlot, base) == 8 &&
               offsetof(W4cSvSlot, nbytes) == 16 && offsetof(W4cSvSlot, avail) == 24 &&
               offsetof(W4cSvSlot, dtype) == 32 && offsetof(W4cSvSlot, flags) == 36, "W4cSvSlot");
_Static_assert(sizeof(C8d2aSvMeta) == 48 && offsetof(C8d2aSvMeta, sidx) == 8 && offsetof(C8d2aSvMeta, tidx) == 19,
               "C8d2aSvMeta");
_Static_assert(RT_L3_FN_GEMM_M16 == 1 && RT_L3_FN_GEMM_M32 == 2 && RT_L3_FN_GEMM_M64 == 3, "SV L3 GEMM fn pin");

#ifdef ALIEN_ML_HAVE_W4C_LEAVES
extern int64_t w4c_sv_w4_splits(int64_t base_sp, int64_t n, int64_t k, int64_t sms);
extern int64_t w4c_sv_w4_use_tc(int64_t tc_all, int64_t tc_off, int64_t m, int64_t n, int64_t splits);
extern int64_t w4c_sv_lora_maxch(int64_t t, int64_t a);
extern int64_t w4c_sv_plan_op(const uint8_t *req, int64_t req_len, const uint8_t *slots, int64_t slots_len,
                              uint8_t *out, int64_t out_len);
extern int64_t c8d2a_sv_verb_info(const uint8_t *verb, int64_t vlen, int64_t ntoks, uint8_t *out, int64_t olen);
extern int64_t c8d2a_sv_parse_tok(const uint8_t *tok, int64_t tlen, uint8_t *out, int64_t olen);
extern int64_t c8d2a_sv_bind_slot(int64_t is_cuda, uint64_t dev_ptr, int64_t numel, uint64_t nbytes, int64_t dtype,
                                  int64_t esz, uint64_t off, uint8_t *out, int64_t olen);
extern int64_t c8d2a_sv_arg_ok(int64_t present, int64_t opt, int64_t slot_dt, int64_t want_dt, uint64_t avail,
                               uint64_t need);
extern int64_t c8d2a_sv_attn_prep(const uint8_t *dt, int64_t dt_len, uint64_t scale_b, uint8_t *out, int64_t olen);
extern int64_t c8d2a_sv_w4_mode(const uint8_t *mode, int64_t mlen, int64_t cur, uint8_t *out, int64_t olen);
extern int64_t c8d2a_sv_w4_plan(int64_t n_dim, int64_t k_dim, int64_t sp, uint8_t *out, int64_t olen);
extern int64_t c8d2a_sv_w4_gemm_step(int64_t m0, int64_t m_dim, int64_t n_dim, int64_t k_dim, int64_t of,
                                     int64_t has_res, uint64_t px0, uint64_t pr0, uint64_t po0, uint8_t *out,
                                     int64_t olen);
extern int64_t c8d2a_sv_rope_validate(int64_t p_max, int64_t half, uint64_t theta_b, uint64_t fac_b, uint64_t low_b,
                                      uint64_t high_b, uint64_t orig_b, uint8_t *out, int64_t olen);
extern int64_t c8d2a_rope_scale_inv_f64(int64_t half, uint8_t *inv, int64_t inv_len, uint64_t fac_b, uint64_t low_b,
                                        uint64_t high_b, uint64_t orig_b, int64_t mode);
extern int64_t c8d2a_sv_count_csv(const uint8_t *csv, int64_t clen);
extern int64_t c8d2a_sv_parse_csv_i32(const uint8_t *csv, int64_t clen, int64_t n, uint8_t *out, int64_t olen);
extern int64_t c8d2a_sv_fmt_csv_i32(const uint8_t *in_vals, int64_t bytes, int64_t n, uint8_t *out, int64_t olen);
extern int64_t c8d2a_sv_zero_plan(int64_t n, uint64_t avail, int64_t esz, uint8_t *out, int64_t olen);
#endif

#define RT_SV_ERR(code, ...) do { \
        if (errcode) snprintf(errcode, 64, "%s", code); \
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, __VA_ARGS__); \
    } while (0)
#define RT_SV_BAD(...) do { RT_SV_ERR("ERR_INVALID_ARG", __VA_ARGS__); return -1; } while (0)

enum {
    RT_SV_FN_PREP = 0, RT_SV_FN_RMSNORM, RT_SV_FN_ROPE_KV,
    RT_SV_FN_ATTN_BF16_D64, RT_SV_FN_ATTN_BF16_D128, RT_SV_FN_ATTN_INT8_D64, RT_SV_FN_ATTN_INT8_D128,
    RT_SV_FN_ATTN_FP8_D64, RT_SV_FN_ATTN_FP8_D128, RT_SV_FN_SAMPLE, RT_SV_FN_ACCEPT, RT_SV_FN_W4_GEMV, RT_SV_FN_ARGMAX,
    RT_SV_FN_W4_TC, RT_SV_FN_W4_TCF, RT_SV_FN_LORA_FIN, RT_SV_FN_LORA_PLAN, RT_SV_FN_LORA_SHRINK, RT_SV_FN_LORA_EXPAND, RT_SV_NFN
};
_Static_assert(RT_SV_FN_ATTN_BF16_D64 == 3 && RT_SV_NFN <= 19, "RT_SV_FN");

#define RT_SV_TC_STAGE 23040u
#define RT_SV_TC_SMEM (6u * RT_SV_TC_STAGE + 96u)
#define RT_SV_TC_SMEM_FOLD (4u * RT_SV_TC_STAGE + 65536u + 64u)

static inline bool rt_sv_ensure_module(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.sv_mod) return true;
    if (st->cu.is_capturing) { RT_SV_ERR("ERR_CAPTURE", "run SV_PREPARE before CUDA Graph capture"); return false; }
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    RT_SV_ERR("ERR_NO_CUDA", "serve_ext built without generated PTX overlay");
    return false;
#else
    CUmodule mod = NULL;
    CUresult r = st->cu.cuModuleLoadDataEx(&mod, RT_SV_PTX, 0, NULL, NULL);
    if (r != CUDA_SUCCESS) { RT_SV_ERR("ERR_CUDA", "cuModuleLoadDataEx(serve) failed: %d", r); return false; }
    static const char *const names[RT_SV_NFN] = {
        "sv_prep", "sv_rmsnorm", "sv_rope_kv", "sv_attn_bf16_d64", "sv_attn_bf16_d128", "sv_attn_int8_d64",
        "sv_attn_int8_d128", "sv_attn_fp8_d64", "sv_attn_fp8_d128", "sv_sample", "sv_spec_accept", "sv_w4_gemv", "sv_argmax",
        "sv_w4_gemm_tc", "sv_w4_gemm_tcf", "sv_lora_fin", "sv_lora_plan", "sv_lora_shrink", "sv_lora_expand"
    };
    CUfunction fn[RT_SV_NFN];
    for (int i = 0; i < RT_SV_NFN; ++i) {
        if (st->cu.cuModuleGetFunction(&fn[i], mod, names[i]) != CUDA_SUCCESS) {
            st->cu.cuModuleUnload(mod);
            RT_SV_ERR("ERR_CUDA", "cuModuleGetFunction(%s) failed", names[i]);
            return false;
        }
    }
    typedef CUresult (*RtSvSetAttrFn)(CUfunction, int, int);
    RtSvSetAttrFn set_attr = NULL;
    void *sym = st->cu.dl_handle ? dlsym(st->cu.dl_handle, "cuFuncSetAttribute") : NULL;
    memcpy(&set_attr, &sym, sizeof(set_attr));
    st->cu.sv_tc_ok = set_attr && set_attr(fn[RT_SV_FN_W4_TC], 8, (int)RT_SV_TC_SMEM) == CUDA_SUCCESS &&
                      set_attr(fn[RT_SV_FN_W4_TCF], 8, (int)RT_SV_TC_SMEM_FOLD) == CUDA_SUCCESS;
    memcpy(st->cu.sv_fn, fn, sizeof(fn));
    st->cu.sv_mod = mod;
    return true;
#endif
}

typedef struct { RtSlot *s; CUdeviceptr p; uint64_t avail; } RtSvArg;

#ifdef ALIEN_ML_HAVE_W4C_LEAVES
static bool rt_sv_parse_slot(RtState *st, const char *tok, RtSvArg *out, W4cSvSlot *ws) {
    *out = (RtSvArg){0, 0, 0};
    if (ws) *ws = (W4cSvSlot){0, 0, 0, 0, 0, 0};
    uint64_t pair[2] = {0, 0};
    int64_t prc = c8d2a_sv_parse_tok((const uint8_t *)tok, strnlen(tok, 64), (uint8_t *)pair, 16);
    if (prc < 0)
        return false;
    if (prc == 0)
        return true;
    RtSlot *s = rt_lookup_handle(st, pair[0]);
    W4cSvSlot tmp = {0};
    if (!s || c8d2a_sv_bind_slot(s->is_cuda ? 1 : 0, (uint64_t)s->dev_ptr, s->numel, (uint64_t)s->nbytes,
                                 (int64_t)s->dtype, (int64_t)rt_dtype_size(s->dtype), pair[1],
                                 (uint8_t *)&tmp, (int64_t)sizeof(tmp)) < 0)
        return false;
    out->s = s;
    out->p = (CUdeviceptr)tmp.ptr;
    out->avail = tmp.avail;
    if (ws)
        *ws = tmp;
    return true;
}

static bool rt_sv_arg(RtState *st, const char *tok, bool optional, int dt, uint64_t need, RtSvArg *out) {
    W4cSvSlot ws;
    if (!rt_sv_parse_slot(st, tok, out, &ws)) return false;
    return c8d2a_sv_arg_ok(out->s ? 1 : 0, optional ? 1 : 0, out->s ? (int64_t)out->s->dtype : -1,
                           dt, out->avail, need) != 0;
}

static int rt_sv_launch_smem(RtState *st, int fn, unsigned gx, unsigned gy, unsigned gz, unsigned bx, unsigned smem,
                             void **params, char *errcode, char *errbuf, size_t errsz) {
    CUresult r = st->cu.cuLaunchKernel(st->cu.sv_fn[fn], gx, gy, gz, bx, 1u, 1u, smem, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) { RT_SV_ERR("ERR_CUDA", "serve kernel %d launch failed: %d", fn, r); return -1; }
    st->cuda_launches++;
    return 1;
}

static int rt_sv_launch(RtState *st, int fn, unsigned gx, unsigned gy, unsigned gz, unsigned bx, void **params,
                        char *errcode, char *errbuf, size_t errsz) {
    return rt_sv_launch_smem(st, fn, gx, gy, gz, bx, 0u, params, errcode, errbuf, errsz);
}

static bool rt_sv_u32(const char *s, uint32_t lo, uint32_t hi, uint32_t *out) {
    uint64_t v = 0;
    if (!rt_parse_u64(s, &v) || v < lo || v > hi) return false;
    *out = (uint32_t)v;
    return true;
}

static bool rt_sv_u64_i64(const char *s, int64_t *out) {
    uint64_t v = 0;
    if (!rt_parse_u64(s, &v)) return false;
    *out = (int64_t)v;
    return true;
}

static bool rt_sv_f64(const char *s, double *out) {
    char *end = NULL;
    double v = strtod(s, &end);
    if (!end || end == s || *end || !isfinite(v)) return false;
    *out = v;
    return true;
}

static const char *const rt_sv_plan_error[] = {
    [1] = "SV_PREP: invalid scalar or tensor argument",
    [2] = "SV_RMSNORM: invalid dims / slots / alignment",
    [3] = "SV_ROPE_KV: invalid dims or tensor arguments",
    [4] = "SV_ATTN: invalid dims / slots / aliasing",
    [5] = "SV_SAMPLE: invalid dims or tensor arguments",
    [6] = "SV_SPEC_ACCEPT: invalid dims or tensor arguments",
    [7] = "SV_W4_GEMM: invalid dims / slots / alignment / aliasing",
    [13] = "SV_COPY: invalid slots / element size / overlap",
    [16] = "SV_ARGMAX: invalid dims / slots / aliasing",
    [17] = "SV_LORA_FIN: invalid size / slots / alignment / aliasing",
    [18] = "SV_LORA_PLAN: invalid dims / slots / aliasing",
    [19] = "SV_LORA_SGMV: invalid dims / pools / alignment / aliasing",
};

static uint32_t rt_sv_w4_splits(RtState *st, uint32_t N, uint32_t K) {
    uint32_t sp = rt_l3_default_splits(st, 16u, N, K), sms = (uint32_t)rt_pa_query_sms(st);
    return (uint32_t)w4c_sv_w4_splits((int64_t)sp, (int64_t)N, (int64_t)K, (int64_t)sms);
}

static inline bool rt_sv_w4_use_tc(const RtState *st, uint32_t M, uint32_t N, uint32_t splits) {
    return w4c_sv_w4_use_tc(st->cu.sv_tc_all ? 1 : 0, st->cu.sv_tc_off ? 1 : 0, (int64_t)M, (int64_t)N, (int64_t)splits) != 0;
}

static int rt_sv_w4_tc(RtState *st, CUdeviceptr px, CUdeviceptr pp, CUdeviceptr ps, CUdeviceptr pr, CUdeviceptr po,
                       uint32_t M, uint32_t N, uint32_t K, uint32_t of, uint32_t splits, char *errcode, char *errbuf, size_t errsz) {
    void *params[] = {&px, &pp, &ps, &pr, &po, &M, &N, &K, &of, &splits};
    bool fold = splits > 1u;
    return rt_sv_launch_smem(st, fold ? RT_SV_FN_W4_TCF : RT_SV_FN_W4_TC, (N + 127u) / 128u, (M + 127u) / 128u, 1u, 256u,
                             fold ? RT_SV_TC_SMEM_FOLD : RT_SV_TC_SMEM, params, errcode, errbuf, errsz);
}

static int rt_sv_bad_arg(int vi, const char *verb, char *errcode, char *errbuf, size_t errsz) {
    if (vi == 2)
        RT_SV_BAD("SV_RMSNORM expects x rowidx w y R D eps");
    if (vi == 17 || vi == 18)
        RT_SV_BAD("%s: bad argument", verb);
    if (vi == 4 || vi == 6 || vi == 13)
        RT_SV_BAD("%s: invalid argument", verb);
    RT_SV_BAD("%s: invalid tensor argument", verb);
}

/* Unified W4C-planned op dispatcher for all 12 planned SV_* verbs (prep, rmsnorm, rope_kv, attn, sample,
 * spec_accept, w4_gemm, copy, argmax, lora_fin, lora_plan, lora_sgmv). */
static int rt_sv_dispatch_planned(RtState *st, const C8d2aSvMeta *m, const char *verb, char **a,
                                  char *errcode, char *errbuf, size_t errsz) {
    W4cReq req = {.op = (int64_t)m->w4c_op};
    W4cSvSlot ws[21];
    RtSvArg g[21];
    W4cPlan pl = {0};
    double fval = 0.0;
    float sl2 = 0.0f;
    int cap = 0;
    int p0 = (m->dt_idx >= 0) ? 1 : 0;
    for (int i = 0; i < (int)m->ns; ++i)
        if (!rt_sv_u64_i64(a[m->sidx[i]], &req.p[p0 + i])) {
            if (m->vi == 3)
                RT_SV_BAD("SV_ROPE_KV expects T Hq Hkv D");
            if (m->vi == 2 || m->vi == 13 || m->vi == 17 || m->vi == 18)
                return rt_sv_bad_arg(m->vi, verb, errcode, errbuf, errsz);
            RT_SV_BAD("%s: bad scalar argument", verb);
        }
    if (m->fidx >= 0 && (!rt_sv_f64(a[m->fidx], &fval) || (m->vi == 2 && fval < 0.0)))
        return rt_sv_bad_arg(m->vi, verb, errcode, errbuf, errsz);
    if (m->dt_idx >= 0) {
        uint64_t ar[2] = {0, 0};
        (void)c8d2a_sv_attn_prep((const uint8_t *)a[m->dt_idx], strnlen(a[m->dt_idx], 5),
                                 rt_l3_f64_bits(fval), (uint8_t *)ar, 16);
        req.p[0] = (int64_t)ar[0];
        uint32_t fb = (uint32_t)ar[1];
        memcpy(&sl2, &fb, 4u);
    }
    if (m->si_idx >= 0 && !rt_parse_int(a[m->si_idx], &cap))
        return rt_sv_bad_arg(m->vi, verb, errcode, errbuf, errsz);
    bool sem_dirty0 = g_rt_l3_sem_dirty;
    for (int i = 0; i < (int)m->nt; ++i)
        if (!rt_sv_parse_slot(st, a[m->tidx[i]], &g[i], &ws[i]))
            return rt_sv_bad_arg(m->vi, verb, errcode, errbuf, errsz);
    if (m->vi == 7) {
        if (g[6].s && g[6].s == g_rt_l3_sem_slot && g[0].s != g[6].s && g[1].s != g[6].s && g[2].s != g[6].s &&
            g[3].s != g[6].s && g[4].s != g[6].s && g[5].s != g[6].s)
            g_rt_l3_sem_dirty = sem_dirty0;
        req.p[4] = (req.p[1] >= 8 && req.p[1] <= (1 << 24) && req.p[2] >= 128 && req.p[2] <= (1 << 20))
                       ? (int64_t)rt_l3_default_splits(st, 16u, (uint32_t)req.p[1], (uint32_t)req.p[2]) : 1;
        req.p[5] = (int64_t)rt_pa_query_sms(st);
        req.p[6] = (st->cu.sv_gemv_off ? 1 : 0) | (st->cu.sv_tc_off ? 2 : 0) | (st->cu.sv_tc_all ? 4 : 0);
    }
    if (w4c_sv_plan_op((const uint8_t *)&req, (int64_t)sizeof(req), (const uint8_t *)ws,
                       (int64_t)(m->nt * sizeof(*ws)), (uint8_t *)&pl, (int64_t)sizeof(pl)) < 0)
        RT_SV_BAD("%s", rt_sv_plan_error[m->vi]);
    if (m->vi == 13) {
        if (!st->cu.cuMemcpyDtoDAsync_v2 || st->cu.cuMemcpyDtoDAsync_v2(g[0].p, g[1].p, (size_t)pl.v[0], st->cu.stream) != CUDA_SUCCESS) {
            RT_SV_ERR("ERR_CUDA", "SV_COPY failed");
            return -1;
        }
        return 1;
    }
    if (m->vi == 7) {
        uint32_t M = (uint32_t)req.p[0], N = (uint32_t)req.p[1], K = (uint32_t)req.p[2];
        uint32_t splits = (uint32_t)pl.v[0], of = (uint32_t)pl.v[3];
        uint64_t ctas = pl.v[1];
        if (pl.flags & 1u) {
            if (!rt_sv_ensure_module(st, errcode, errbuf, errsz))
                return -1;
            void *params[] = {&g[0].p, &g[1].p, &g[2].p, &g[3].p, &g[4].p, &M, &N, &K, &of, &splits};
            return rt_sv_launch(st, RT_SV_FN_W4_GEMV, (unsigned)pl.gx, 1u, 1u, (unsigned)pl.bx, params, errcode, errbuf, errsz);
        }
        uint32_t mt = 0;
        if (pl.flags & 2u) {
            if (!rt_sv_ensure_module(st, errcode, errbuf, errsz))
                return -1;
            mt = (uint32_t)pl.v[2];
            if (st->cu.sv_tc_ok &&
                rt_sv_w4_tc(st, g[0].p, g[1].p, g[2].p, g[3].p, g[4].p, mt, N, K, of, splits, errcode, errbuf, errsz) < 0)
                return -1;
            if (!st->cu.sv_tc_ok)
                mt = 0;
            if (mt == M)
                return 1;
        }
        if (!rt_l3_ensure_module(st, errcode, errbuf, errsz))
            return -1;
        for (uint32_t m0 = mt; m0 < M;) {
            uint64_t stp[6] = {0};
            if (c8d2a_sv_w4_gemm_step(m0, M, N, K, of, g[3].s != NULL, g[0].p, g[3].p, g[4].p,
                                      (uint8_t *)stp, sizeof(stp)) < 0)
                RT_SV_BAD("SV_W4_GEMM: slice out of bounds");
            uint32_t mm = (uint32_t)stp[0];
            CUdeviceptr px = (CUdeviceptr)stp[1], pr = (CUdeviceptr)stp[2], po = (CUdeviceptr)stp[3];
            CUdeviceptr pw = splits > 1u ? g[5].p : 0, pm = splits > 1u ? g[6].p : 0;
            if (splits > 1u && !rt_l3_sem_zero(st, pm, (size_t)ctas)) {
                RT_SV_ERR("ERR_CUDA", "SV_W4_GEMM: zeroing split-K counters failed");
                return -1;
            }
            void *params[] = {&px, &g[1].p, &g[2].p, &pr, &po, &pw, &pm, &mm, &N, &K, &of, &splits};
            if (rt_l3_launch(st, (int)stp[4], (unsigned)ctas, splits, 256u, params, errcode, errbuf, errsz) < 0)
                return -1;
            m0 = (uint32_t)stp[5];
        }
        return 1;
    }
    if (!rt_sv_ensure_module(st, errcode, errbuf, errsz)) return -1;
    uint32_t u[11];
    for (int i = 0; i < 11; ++i)
        u[i] = (uint32_t)req.p[i];
    uint32_t v0 = (uint32_t)pl.v[0], v1 = (uint32_t)pl.v[1], v2 = (uint32_t)pl.v[2], v3 = (uint32_t)pl.v[3];
    switch (m->vi) {
        case 1: {
            void *params[] = {&u[0], &u[1], &u[2], &u[3], &u[4], &u[5], &g[0].p, &g[1].p, &g[2].p, &g[3].p, &g[4].p,
                              &g[5].p, &g[6].p, &g[7].p, &g[8].p, &g[9].p, &g[10].p, &v0, &u[6], &u[7], &g[11].p,
                              &g[12].p, &u[8], &u[9], &g[13].p, &g[14].p, &g[15].p, &g[16].p, &g[17].p, &g[18].p,
                              &g[19].p, &u[10], &g[20].p, &v1};
            return rt_sv_launch(st, RT_SV_FN_PREP, 1u, 1u, 1u, 1024u, params, errcode, errbuf, errsz);
        }
        case 2: {
            float fe = (float)fval;
            void *params[] = {&g[0].p, &g[1].p, &g[2].p, &g[3].p, &u[1], &fe};
            return rt_sv_launch(st, RT_SV_FN_RMSNORM, (unsigned)pl.gx, 1u, 1u, 256u, params, errcode, errbuf, errsz);
        }
        case 3: {
            void *params[] = {&g[0].p, &u[1], &u[2], &u[3], &g[1].p, &g[2].p, &g[3].p, &g[4].p, &g[5].p, &g[6].p, &g[7].p, &g[8].p, &v0};
            return rt_sv_launch(st, RT_SV_FN_ROPE_KV, (unsigned)pl.gx, (unsigned)pl.gy, 1u, 256u, params, errcode, errbuf, errsz);
        }
        case 4: {
            void *params[] = {&g[0].p, &g[1].p, &g[2].p, &g[3].p, &g[4].p, &g[5].p, &u[1], &g[6].p, &g[7].p, &u[2],
                              &u[3], &sl2, &u[5], &u[6], &v0, &g[8].p, &g[9].p, &g[10].p};
            return rt_sv_launch(st, (int)pl.fn, (unsigned)pl.gx, (unsigned)pl.gy, (unsigned)pl.gz, (unsigned)pl.bx, params, errcode, errbuf, errsz);
        }
        case 5: {
            uint64_t pstride = (uint64_t)req.p[3], poff = (uint64_t)req.p[4];
            void *params[] = {&g[0].p, &u[1], &g[1].p, &v0, &g[2].p, &g[3].p, &g[4].p, &g[5].p, &u[2], &g[6].p,
                              &pstride, &poff, &g[7].p, &u[5], &u[6]};
            return rt_sv_launch(st, RT_SV_FN_SAMPLE, (unsigned)pl.gx, 1u, 1u, 1024u, params, errcode, errbuf, errsz);
        }
        case 6: {
            void *params[] = {&u[0], &u[2], &u[3], &g[0].p, &g[1].p, &g[2].p, &g[3].p, &g[4].p, &g[5].p, &g[6].p,
                              &g[7].p, &g[8].p, &cap, &g[9].p, &g[10].p, &g[11].p};
            return rt_sv_launch(st, RT_SV_FN_ACCEPT, (unsigned)pl.gx, 1u, 1u, 1024u, params, errcode, errbuf, errsz);
        }
        case 16: {
            void *params[] = {&g[0].p, &u[1], &g[1].p, &g[2].p, &g[3].p, &g[4].p, &u[2], &u[3]};
            return rt_sv_launch(st, RT_SV_FN_ARGMAX, (unsigned)pl.gx, (unsigned)pl.gy, 1u, 256u, params, errcode, errbuf, errsz);
        }
        case 17: {
            uint64_t n = (uint64_t)req.p[0];
            void *params[] = {&g[0].p, &g[1].p, &g[2].p, &n};
            return rt_sv_launch(st, RT_SV_FN_LORA_FIN, (unsigned)pl.gx, 1u, 1u, 256u, params, errcode, errbuf, errsz);
        }
        case 18: {
            void *params[] = {&g[0].p, &u[0], &u[1], &g[1].p, &u[2]};
            return rt_sv_launch_smem(st, RT_SV_FN_LORA_PLAN, 1u, 1u, 1u, 256u, (unsigned)pl.smem, params, errcode, errbuf, errsz);
        }
        default: {
            uint32_t bf16b = (uint32_t)pl.flags;
            void *params[] = {&g[0].p, &g[1].p, &g[2].p, &g[3].p, &g[4].p, &g[5].p, &g[6].p, &g[7].p, &g[8].p, &g[9].p,
                              &u[0], &u[1], &u[2], &u[3], &u[4], &u[5], &u[6], &u[7], &bf16b, &v0, &v2, &v3, &v1};
            if (rt_sv_launch(st, RT_SV_FN_LORA_SHRINK, (unsigned)pl.gx, 1u, 1u, 256u, params, errcode, errbuf, errsz) < 0)
                return -1;
            return rt_sv_launch(st, RT_SV_FN_LORA_EXPAND, (unsigned)pl.gy, 1u, 1u, 256u, params, errcode, errbuf, errsz);
        }
    }
}

static int rt_sv_rope_table(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    uint64_t P = 0, half = 0, n = 0;
    double theta = 0, factor = 0, lowf = 0, highf = 0, orig = 0;
    if (!rt_parse_u64(a[2], &P) || !rt_parse_u64(a[3], &half) || !rt_sv_f64(a[4], &theta) ||
        !rt_sv_f64(a[5], &factor) || !rt_sv_f64(a[6], &lowf) || !rt_sv_f64(a[7], &highf) || !rt_sv_f64(a[8], &orig) ||
        c8d2a_sv_rope_validate((int64_t)P, (int64_t)half, rt_l3_f64_bits(theta), rt_l3_f64_bits(factor),
                               rt_l3_f64_bits(lowf), rt_l3_f64_bits(highf), rt_l3_f64_bits(orig), (uint8_t *)&n, 8) < 0)
        RT_SV_BAD("SV_ROPE_TABLE expects cos sin P half theta>1 factor low_ff high_ff orig_ctx");
    RtSvArg c, s;
    if (!rt_sv_arg(st, a[0], false, DT_F32, n, &c) || !rt_sv_arg(st, a[1], false, DT_F32, n, &s) || c.s == s.s)
        RT_SV_BAD("SV_ROPE_TABLE: distinct cos sin f32[P*half]");
    if (st->cu.is_capturing) { RT_SV_ERR("ERR_CAPTURE", "SV_ROPE_TABLE uploads synchronously; build tables before capture"); return -1; }
    float *hc = NULL, *hs = NULL;
    if (!rt_l3_build_rope_host((size_t)P, (size_t)half, theta, true, factor, lowf, highf, orig, 1, &hc, &hs)) {
        RT_SV_ERR("ERR_OOM", "SV_ROPE_TABLE host buffers");
        return -1;
    }
    bool cp1 = st->cu.cuMemcpyHtoDAsync_v2 && st->cu.cuMemcpyHtoDAsync_v2(c.p, hc, (size_t)n * 4u, st->cu.stream) == CUDA_SUCCESS;
    bool cp2 = cp1 && st->cu.cuMemcpyHtoDAsync_v2(s.p, hs, (size_t)n * 4u, st->cu.stream) == CUDA_SUCCESS;
    CUresult sr = cp1 ? rt_cuda_sync(st) : CUDA_SUCCESS;
    free(hc);
    free(hs);
    if (!cp2 || sr != CUDA_SUCCESS) { st->poisoned = true; RT_SV_ERR("ERR_SESSION_POISONED", "SV_ROPE_TABLE upload failed"); return -1; }
    return 1;
}

static int rt_sv_set(RtState *st, char **a, bool is_f32, char *errcode, char *errbuf, size_t errsz) {
    const char *csv = a[1];
    if (!*csv)
        RT_SV_BAD("SV_SET: empty value list");
    size_t clen = strlen(csv);
    int64_t cnt = c8d2a_sv_count_csv((const uint8_t *)csv, (int64_t)clen);
    if (cnt < 1 || (uint64_t)cnt > SIZE_MAX / 4 || cnt > INT64_MAX / 4)
        RT_SV_BAD("SV_SET: invalid value count");
    uint64_t n = (uint64_t)cnt;
    RtSvArg d;
    if (!rt_sv_arg(st, a[0], false, is_f32 ? DT_F32 : DT_I32, n, &d) || rt_dtype_size(d.s->dtype) != 4u)
        RT_SV_BAD("SV_SET: destination must be a %s slot with room for %" PRIu64 " values", is_f32 ? "f32" : "i32|u32", n);
    if (st->cu.is_capturing) { RT_SV_ERR("ERR_CAPTURE", "SV_SET uploads synchronously; not allowed during capture"); return -1; }
    uint32_t *buf = (uint32_t *)malloc((size_t)n * 4u);
    if (!buf) { RT_SV_ERR("ERR_OOM", "SV_SET host buffer"); return -1; }
    if (!is_f32) {
        int64_t prc = c8d2a_sv_parse_csv_i32((const uint8_t *)csv, (int64_t)clen, cnt, (uint8_t *)buf, (int64_t)(n * 4u));
        if (prc < 0) {
            free(buf);
            RT_SV_BAD("SV_SET: malformed value %" PRIu64, (uint64_t)(-prc - 1));
        }
    } else {
        const char *p = csv;
        for (uint64_t i = 0; i < n; ++i) {
            char *end = NULL;
            float f = strtof(p, &end);
            memcpy(&buf[i], &f, 4);
            if (!end || end == p || (*end != ',' && *end != '\0') || (*end == '\0' && i + 1 != n)) {
                free(buf);
                RT_SV_BAD("SV_SET: malformed value %" PRIu64, i);
            }
            p = end + (*end == ',' ? 1 : 0);
        }
    }
    bool ok = st->cu.cuMemcpyHtoDAsync_v2 && st->cu.cuMemcpyHtoDAsync_v2(d.p, buf, (size_t)n * 4u, st->cu.stream) == CUDA_SUCCESS &&
              rt_cuda_sync(st) == CUDA_SUCCESS;
    free(buf);
    if (!ok) { st->poisoned = true; RT_SV_ERR("ERR_SESSION_POISONED", "SV_SET upload failed"); return -1; }
    return 1;
}

static int rt_sv_get(RtState *st, char **a, char *payload, size_t psz, char *errcode, char *errbuf, size_t errsz) {
    uint32_t n;
    if (!rt_sv_u32(a[1], 1, 4096, &n)) RT_SV_BAD("SV_GET_I32: 1 <= n <= 4096");
    RtSvArg s;
    if (!rt_sv_arg(st, a[0], false, DT_I32, n, &s)) RT_SV_BAD("SV_GET_I32: source must be i32|u32 with n values");
    if (st->cu.is_capturing) { RT_SV_ERR("ERR_CAPTURE", "SV_GET_I32 is synchronous; not allowed during capture"); return -1; }
    int32_t buf[4096];
    bool ok = st->cu.cuMemcpyDtoHAsync_v2 && st->cu.cuMemcpyDtoHAsync_v2(buf, s.p, (size_t)n * 4u, st->cu.stream) == CUDA_SUCCESS &&
              rt_cuda_sync(st) == CUDA_SUCCESS;
    if (!ok) { st->poisoned = true; RT_SV_ERR("ERR_SESSION_POISONED", "SV_GET_I32 download failed"); return -1; }
    if (c8d2a_sv_fmt_csv_i32((const uint8_t *)buf, n * 4, n, (uint8_t *)payload, (int64_t)psz) < 0)
        RT_SV_BAD("SV_GET_I32: reply too large");
    return 1;
}

static int rt_sv_zero(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    uint64_t n = 0, nb = 0;
    RtSvArg d;
    if (!rt_parse_u64(a[1], &n) || !rt_sv_arg(st, a[0], false, -1, 0, &d) ||
        c8d2a_sv_zero_plan((int64_t)n, d.avail, (int64_t)rt_dtype_size(d.s->dtype), (uint8_t *)&nb, 8) < 0)
        RT_SV_BAD("SV_ZERO: slot with n >= 1 elements after offset required");
    if (!st->cu.cuMemsetD8Async || st->cu.cuMemsetD8Async(d.p, 0, (size_t)nb, st->cu.stream) != CUDA_SUCCESS) {
        RT_SV_ERR("ERR_CUDA", "SV_ZERO failed");
        return -1;
    }
    return 1;
}

#endif

static int rt_cuda_serve_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                      char *payload, size_t psz, char *errcode, char *errbuf, size_t errsz) {
    if (strncmp(verb, "SV_", 3) != 0) return 0;
    payload[0] = '\0';
#ifndef ALIEN_ML_HAVE_W4C_LEAVES
    (void)st; (void)toks; (void)ntoks; (void)psz;
    RT_SV_ERR("ERR_NO_CUDA", "serve_ext requires -DALIEN_ML_HAVE_W4C_LEAVES + rt_w4c_mla_serve_leaves.o");
    return -1;
#else
    C8d2aSvMeta meta = {0};
    int64_t vi = c8d2a_sv_verb_info((const uint8_t *)verb, strnlen(verb, 15), (int64_t)ntoks,
                                    (uint8_t *)&meta, (int64_t)sizeof(meta));
    if (vi == -1) {
        RT_SV_ERR("ERR_PARSE", "unknown SV verb");
        return -1;
    }
    if (vi == -2) {
        RT_SV_ERR("ERR_PARSE", "%s expects %d arguments", verb, (int)meta.nargs);
        return -1;
    }
    if (!rt_l3_supported(st)) { RT_SV_ERR("ERR_UNSUPPORTED", "SV kernels require a real NVIDIA CUDA device with sm_80 or newer"); return -1; }
    char **a = toks + 3;
    if (meta.w4c_op >= 0)
        return rt_sv_dispatch_planned(st, &meta, verb, a, errcode, errbuf, errsz);
    switch (vi) {
        case 0: return rt_sv_ensure_module(st, errcode, errbuf, errsz) && rt_l3_ensure_module(st, errcode, errbuf, errsz) ? 1 : -1;
        case 8: {
            uint64_t N = 0, K = 0, ws = 0;
            if (!rt_parse_u64(a[0], &N) || !rt_parse_u64(a[1], &K) ||
                c8d2a_sv_w4_plan((int64_t)N, (int64_t)K, 0, (uint8_t *)&ws, 8) < 0)
                RT_SV_BAD("SV_W4_PLAN expects N K (N %% 8 == 0, K %% 128 == 0)");
            uint32_t sp = rt_sv_w4_splits(st, (uint32_t)N, (uint32_t)K);
            (void)c8d2a_sv_w4_plan((int64_t)N, (int64_t)K, (int64_t)sp, (uint8_t *)&ws, 8);
            snprintf(payload, psz, "%u %" PRIu64, sp, ws);
            return 1;
        }
        case 9: return rt_sv_rope_table(st, a, errcode, errbuf, errsz);
        case 10: return rt_sv_set(st, a, false, errcode, errbuf, errsz);
        case 11: return rt_sv_set(st, a, true, errcode, errbuf, errsz);
        case 12: return rt_sv_get(st, a, payload, psz, errcode, errbuf, errsz);
        case 14: return rt_sv_zero(st, a, errcode, errbuf, errsz);
        default: {
            int64_t cur = (st->cu.sv_gemv_off ? 1 : 0) | (st->cu.sv_tc_off ? 2 : 0) | (st->cu.sv_tc_all ? 4 : 0);
            uint64_t nf = 0;
            if (c8d2a_sv_w4_mode((const uint8_t *)a[0], strnlen(a[0], 6), cur, (uint8_t *)&nf, 8) < 0)
                RT_SV_BAD("SV_W4_MODE expects gemv|l3|tc|tcall|slice");
            st->cu.sv_gemv_off = (nf & 1u) != 0;
            st->cu.sv_tc_off = (nf & 2u) != 0;
            st->cu.sv_tc_all = (nf & 4u) != 0;
            return 1;
        }
    }
#endif
}

#ifndef ALIEN_ML_HAVE_W4C_LEAVES
static inline bool rt_sv_w4_use_tc(const RtState *st, uint32_t M, uint32_t N, uint32_t splits) {
    (void)st; (void)M; (void)N; (void)splits; return false;
}
#endif

#endif /* ALIEN_ML_RT_CUDA_SERVE_EXT_H */
