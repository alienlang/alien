#ifndef ALIEN_ML_RT_CUDA_XFORM_OPS_H
#define ALIEN_ML_RT_CUDA_XFORM_OPS_H

#include "rt_common.h"
#include <stddef.h>

/* -------------------------------------------------------------------------
 * Built-in PTX 7.0 Fused Transformer Kernel Pack (thin C11 CUDA launch shell)
 *
 * All pure-CPU token/int parsing, verb dispatch matching, shape/extent overflow
 * guards, tensor dtype/alias/strided-overlap validation, alignment & fast/v4/v8
 * kernel selection, and launch geometry planning live in freestanding Typed Alien-S
 * (ext/ml/kernels/rt_cuda_xform_leaves.aln, compiled via build_fs_leaf_obj.aln).
 * Pure-Alien PTX overlay (rt_cuda_xform_ops_ptx.h) is emitted at build time by
 * ext/ml/kernels/emit_ml_ptx.aln from ext/ml/kernels/emit_xform_ops*.aln.
 * ------------------------------------------------------------------------- */

#include "rt_cuda_bf16_gemv.h"
#undef XF_FAST_PTX
#undef XF_FAST_SWI_PTX
#undef XF_SWI_ELEM
#undef XF_FAST_NORM_PTX
#undef XF_NORM_UNROLL8
#undef XF_NORM_UNROLL4
#undef XF_NORM_MUL
#undef XF_NORM_SQ
#undef XF_FAST_VEC
#undef XF_FAST_PACK
#undef XF_FAST_BF_UNPACK_ALL
#undef XF_FAST_BF_UNPACK
#undef XF_FAST_MMA_PTX
#undef XF_MMA_VEC_LOOP
#undef XF_MMA_LDMATRIX
#undef XF_MMA_STAGE
#undef XF_GEMV_MMA_STORE
#undef XF_MMA_DOT
#undef XF_FAST_GEMV_PTX
#undef XF_GEMV_FMA
#undef XF_FAST_WARP_SUM
#undef XF_FAST_SHFL_ADD

#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cuda_xform_ops_ptx.h"
#endif

/* -------------------------------------------------------------------------
 * Pinned C-ABI layouts & extern decls for rt_cuda_xform_leaves.aln (xf_as_*)
 * ------------------------------------------------------------------------- */

typedef struct {
    int64_t present, ptr, avail, dt;
} XfArgDesc;

typedef struct {
    XfArgDesc args[10];
    int64_t verb, sm_count, flags;
    int64_t p0, p1, p2, p3, p4, p5, p6, p7, p8, p9, p10, p11;
    int64_t err_kind, path, dt;
    int64_t gx, gy, bx, by, smem;
    int64_t o0, o1, o2, o3, o4, o5, o6, o7, o8, o9;
} XfPlan;

_Static_assert(sizeof(XfArgDesc) == 32 && offsetof(XfArgDesc, ptr) == 8 && offsetof(XfArgDesc, dt) == 24,
               "XfArgDesc layout mismatch");
_Static_assert(sizeof(XfPlan) == 584 && offsetof(XfPlan, verb) == 320 && offsetof(XfPlan, err_kind) == 440 &&
               offsetof(XfPlan, o0) == 504 && offsetof(XfPlan, o9) == 576,
               "XfPlan layout mismatch");
_Static_assert(XF_FAST_GEMV_VEC == 0 && XF_FAST_GEMV_SCALAR == 1 && XF_FAST_GEMV_MMA == 2 &&
               XF_FAST_NORM_F32 == 3 && XF_FAST_NORM_BF16 == 4 && XF_FAST_SWIGLU == 5 &&
               XF_FAST_GEMV_MMA_VEC == 6,
               "XF_FAST_* enum constants mismatch");

#if defined(ALIEN_ML_HAVE_GENERATED_PTX) && !defined(ALIEN_ML_HAVE_W2D_LEAVES)
#error "rt_cuda_xform_ops.h requires -DALIEN_ML_HAVE_W2D_LEAVES and rt_cuda_xform_leaves.o when built with generated PTX"
#endif

#define XF_MAX_DIM (1 << 30)

typedef struct {
    bool present;
    RtSlot *slot;
    CUdeviceptr ptr;
    int64_t avail;
    RtDtype dt;
} XfArg;

enum { XF_F32 = 1, XF_BF16 = 2, XF_I32 = 4, XF_I64 = 8, XF_F16 = 16,
       XF_FLOAT = XF_F32 | XF_BF16, XF_IDX = XF_I32 | XF_I64 };

enum {
    XF_FN_NORM_FWD = 0, XF_FN_RMSNORM_BWD, XF_FN_SOFTMAX_FWD, XF_FN_SOFTMAX_BWD,
    XF_FN_XENT, XF_FN_BIAS_ACT, XF_FN_ACT_BWD, XF_FN_SWIGLU_FWD,
    XF_FN_SWIGLU_BWD, XF_FN_ROPE, XF_FN_KV_APPEND, XF_FN_DECODE_ATTN,
    XF_FN_EMBED_FWD, XF_FN_EMBED_BWD, XF_FN_POS_ADVANCE, XF_FN_OPT_BEGIN,
    XF_FN_GRAD_SUMSQ, XF_FN_ADAMW, XF_FN_CAST, XF_FN_ARGMAX,
    XF_FN_ATTN_FWD, XF_FN_ATTN_BWD_DQ, XF_FN_ATTN_BWD_DKDV, XF_FN_FAST,
    XF_FN_ROPE_BF16_V8, XF_FN_COUNT
};

#ifdef ALIEN_ML_HAVE_W2D_LEAVES
extern int64_t xf_as_ptx_perm_unavail(int64_t r);
extern int64_t xf_as_dtmask(int64_t dt);
extern int64_t xf_as_parse_arg_tok(const uint8_t *tok, int64_t tlen, uint8_t *out, int64_t olen);
extern int64_t xf_as_parse_int(const uint8_t *tok, int64_t tlen, int64_t lo, int64_t hi, uint8_t *out, int64_t olen);
extern int64_t xf_as_overlaps(const uint8_t *a, int64_t alen, int64_t na, const uint8_t *b, int64_t blen, int64_t nb);
extern int64_t xf_as_strided_overlap(const uint8_t *a, int64_t alen, const uint8_t *b, int64_t blen, const uint8_t *p, int64_t plen);
extern int64_t xf_as_norm_geom(int64_t d, int64_t m, uint8_t *out, int64_t olen);
extern int64_t xf_as_ew_grid(int64_t sm, int64_t m, int64_t n, uint8_t *out, int64_t olen);
extern int64_t xf_as_plan_bf16_gemv(int64_t align, int64_t m, int64_t n, int64_t k, uint8_t *out, int64_t olen);
extern int64_t xf_as_match_verb(const uint8_t *s, int64_t slen);
extern int64_t xf_as_plan_norm_fwd(uint8_t *pl, int64_t plen);
extern int64_t xf_as_plan_rms_bwd(uint8_t *pl, int64_t plen);
extern int64_t xf_as_plan_elem(uint8_t *pl, int64_t plen);
extern int64_t xf_as_plan_swiglu(uint8_t *pl, int64_t plen);
extern int64_t xf_as_plan_rope(uint8_t *pl, int64_t plen);
extern int64_t xf_as_plan_seq(uint8_t *pl, int64_t plen);
extern int64_t xf_as_plan_opt(uint8_t *pl, int64_t plen);
extern int64_t xf_as_plan_attn(uint8_t *pl, int64_t plen);
extern int64_t xf_as_plan_gemm(uint8_t *pl, int64_t plen);

/* -------------------------------------------------------------------------
 * Module loading
 * ------------------------------------------------------------------------- */

#ifdef ALIEN_ML_HAVE_GENERATED_PTX
static const char *const RT_XF_FN_NAMES[XF_FN_COUNT] = {
    "alien_xf_norm_fwd",    "alien_xf_rmsnorm_bwd", "alien_xf_softmax_fwd", "alien_xf_softmax_bwd",
    "alien_xf_xent_fwd_bwd", "alien_xf_bias_act",   "alien_xf_act_bwd",     "alien_xf_swiglu_fwd",
    "alien_xf_swiglu_bwd",  "alien_xf_rope",        "alien_xf_kv_append",   "alien_xf_decode_attn",
    "alien_xf_embed_fwd",   "alien_xf_embed_bwd",   "alien_xf_pos_advance", "alien_xf_opt_begin",
    "alien_xf_grad_sumsq",  "alien_xf_adamw",       "alien_xf_cast",        "alien_xf_argmax",
    "alien_xf_attn_fwd",    "alien_xf_attn_bwd_dq", "alien_xf_attn_bwd_dkdv", "alien_xf_fast",
    "alien_xf_rope_bf16_v8",
};
#endif

typedef char rt_xf_fn_table_fits[(XF_FN_COUNT <= RT_XFORM_MAX_FNS) ? 1 : -1];

enum {
    XF_HOT_ROPE, XF_HOT_SWIGLU_BWD, XF_HOT_SWIGLU_FWD, XF_HOT_RMS_DX, XF_HOT_RMS_DW,
    XF_HOT_NORM_FWD, XF_HOT_NORM_FWD_V8, XF_HOT_RMS_DX_V8, XF_HOT_RMS_DW_V8, XF_HOT_COUNT
};
typedef char rt_xf_hot_fn_table_fits[(XF_HOT_COUNT <= 9) ? 1 : -1];
static const char *const RT_XF_HOT_NAMES[XF_HOT_COUNT] = {
    "alien_xf_rope_v4", "alien_xf_swiglu_bwd_v4", "alien_xf_swiglu_fwd_v4", "alien_xf_rmsnorm_dx_v4",
    "alien_xf_rmsnorm_dw_v4", "alien_xf_norm_fwd_v4",
    "alien_xf_norm_fwd_v8", "alien_xf_rmsnorm_dx_v8", "alien_xf_rmsnorm_dw_v8"
};

#define XF_ERR(code, ...)                                                   \
    do {                                                                    \
        if (errcode) snprintf(errcode, 64, "%s", (code));                   \
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, __VA_ARGS__);      \
    } while (0)

static bool rt_cuda_ensure_xform_mod(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.xform_mod) return true;
    if (!st->is_cuda || !st->cu.loaded) { XF_ERR("ERR_NO_CUDA", "CUDA not initialized"); return false; }
    if (st->cu.xform_sm_count < 0) {
        XF_ERR("ERR_CUDA", "XFORM PTX unavailable (cached CUDA error %d)", -st->cu.xform_sm_count);
        return false;
    }
    if (st->cu.is_capturing) {
        rt_cgraph_mark_failed(st);
        XF_ERR("ERR_INVALID_ARG", "XFORM kernels not loaded yet: run any XFORM verb once before CGRAPH_BEGIN");
        return false;
    }
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    XF_ERR("ERR_NO_CUDA", "XFORM built without generated PTX overlay");
    return false;
#else
    CUmodule mod = NULL;
    CUresult r = st->cu.cuModuleLoadDataEx(&mod, RT_CUDA_XFORM_PTX, 0, NULL, NULL);
    if (r != CUDA_SUCCESS || !mod) {
        if (xf_as_ptx_perm_unavail((int64_t)r)) st->cu.xform_sm_count = -r;
        XF_ERR("ERR_CUDA", "cuModuleLoadDataEx(xform) failed: %d", r);
        return false;
    }
    for (int i = 0; i < XF_FN_COUNT; ++i) {
        if (st->cu.cuModuleGetFunction(&st->cu.xform_fn[i], mod, RT_XF_FN_NAMES[i]) != CUDA_SUCCESS) {
            st->cu.cuModuleUnload(mod);
            XF_ERR("ERR_CUDA", "cuModuleGetFunction(%s) failed", RT_XF_FN_NAMES[i]);
            return false;
        }
    }
    for (int i = 0; i < XF_HOT_COUNT; ++i) {
        if (st->cu.cuModuleGetFunction(&st->cu.xform_hot_fn[i], mod, RT_XF_HOT_NAMES[i]) != CUDA_SUCCESS) {
            memset(st->cu.xform_hot_fn, 0, sizeof(st->cu.xform_hot_fn));
            st->cu.cuModuleUnload(mod);
            XF_ERR("ERR_CUDA", "cuModuleGetFunction(%s) failed", RT_XF_HOT_NAMES[i]);
            return false;
        }
    }
    int sms = 0;
    if (!st->cu.cuDeviceGetAttribute || st->cu.cuDeviceGetAttribute(&sms, 16, st->cu.dev) != CUDA_SUCCESS || sms <= 0)
        sms = 108;
    st->cu.xform_sm_count = sms;
    st->cu.xform_mod = mod;
    return true;
#endif
}

/* -------------------------------------------------------------------------
 * Thin C11 helpers delegating pure parsing, overlap, and geometry to xf_as_*
 * ------------------------------------------------------------------------- */

static inline XfArgDesc rt_xf_desc(const XfArg *a) {
    return (XfArgDesc){a->present ? 1 : 0, (int64_t)a->ptr, a->avail, (int64_t)a->dt};
}

static bool rt_xf_arg(RtState *st, const char *tok, XfArg *a, char *errcode, char *errbuf, size_t errsz) {
    memset(a, 0, sizeof(*a));
    if (!tok) return true;
    uint64_t ho[2] = {0, 0};
    int64_t rc = xf_as_parse_arg_tok((const uint8_t *)tok, (int64_t)strlen(tok), (uint8_t *)ho, 16);
    if (rc == 0) return true;
    if (rc < 0) { XF_ERR("ERR_PARSE", "bad tensor token '%s'", tok); return false; }
    RtSlot *s = rt_lookup_handle(st, ho[0]);
    if (!s || !s->is_cuda || !s->dev_ptr) { XF_ERR("ERR_INVALID_ARG", "tensor '%s' is not a live CUDA slot", tok); return false; }
    int64_t off = (int64_t)ho[1];
    if (off > s->numel) { XF_ERR("ERR_INVALID_ARG", "offset %" PRId64 " beyond slot numel %" PRId64, off, s->numel); return false; }
    a->present = true; a->slot = s; a->dt = s->dtype; a->avail = s->numel - off;
    a->ptr = s->dev_ptr + (CUdeviceptr)((uint64_t)off * (uint64_t)rt_dtype_size(s->dtype));
    return true;
}

static bool rt_xf_overlaps(const XfArg *a, int64_t na, const XfArg *b, int64_t nb) {
    XfArgDesc da = rt_xf_desc(a), db = rt_xf_desc(b);
    return xf_as_overlaps((const uint8_t *)&da, 32, na, (const uint8_t *)&db, 32, nb) != 0;
}

static bool rt_xf_need(const XfArg *a, bool required, int allowed, int64_t need, const char *name,
                       char *errcode, char *errbuf, size_t errsz) {
    if (!a->present) { if (!required) return true; XF_ERR("ERR_INVALID_ARG", "%s: missing required tensor", name); return false; }
    if (!((int)xf_as_dtmask((int64_t)a->dt) & allowed)) { XF_ERR("ERR_DTYPE", "%s: unsupported dtype %d", name, (int)a->dt); return false; }
    if (need < 0 || a->avail < need) { XF_ERR("ERR_INVALID_ARG", "%s: needs %" PRId64 ", has %" PRId64, name, need, a->avail); return false; }
    return true;
}

static bool rt_xf_check_exact_alias(const char *verb, const XfArg *out, int64_t n,
                                    const XfArg *in, int64_t ni, bool exact_allowed,
                                    char *errcode, char *errbuf, size_t errsz) {
    if (!rt_xf_overlaps(out, n, in, ni) ||
        (exact_allowed && out->ptr == in->ptr && n == ni && rt_dtype_size(out->dt) == rt_dtype_size(in->dt)))
        return true;
    XF_ERR("ERR_INVALID_ARG", "%s: incompatible output/input overlap", verb);
    return false;
}

static bool rt_xf_check_disjoint(const char *verb, const XfArg *const *outs, const int64_t *no, int nouts,
                                 const XfArg *const *ins, const int64_t *ni, int nins,
                                 char *errcode, char *errbuf, size_t errsz) {
    for (int i = 0; i < nouts; ++i) {
        for (int j = i + 1; j < nouts; ++j)
            if (rt_xf_overlaps(outs[i], no[i], outs[j], no[j])) { XF_ERR("ERR_INVALID_ARG", "%s: output overlap", verb); return false; }
        for (int j = 0; j < nins; ++j)
            if (rt_xf_overlaps(outs[i], no[i], ins[j], ni[j])) { XF_ERR("ERR_INVALID_ARG", "%s: output/input overlap", verb); return false; }
    }
    return true;
}

static int rt_xf_bit(const XfArg *a, int bit) {
    return (a->present && (a->dt == DT_BF16 || a->dt == DT_I64)) ? (1 << bit) : 0;
}

static CUdeviceptr rt_xf_p(const XfArg *a) { return a->present ? a->ptr : (CUdeviceptr)0; }

static bool rt_xf_int(const char *s, int lo, int hi, int *out) {
    if (!s || !out) return false;
    int64_t v = 0;
    if (xf_as_parse_int((const uint8_t *)s, (int64_t)strlen(s), lo, hi, (uint8_t *)&v, 8) == 0) return false;
    *out = (int)v;
    return true;
}

static bool rt_xf_f64(const char *s, double *out) {
    if (!s || !*s) return false;
    char *end = NULL;
    errno = 0;
    double v = strtod(s, &end);
    if (!end || *end != '\0' || errno == ERANGE || !isfinite(v)) return false;
    *out = v;
    return true;
}

static bool rt_xf_norm_geom(int D, int M, unsigned *tpr, unsigned *rpb) {
    int64_t g[2] = {0, 0};
    if (xf_as_norm_geom(D, M, (uint8_t *)g, 16) == 0) return false;
    *tpr = (unsigned)g[0];
    *rpb = (unsigned)g[1];
    return true;
}

static void rt_xf_ew_grid(RtState *st, int M, int N, unsigned *gx, unsigned *gy) {
    int64_t g[2] = {0, 0};
    (void)xf_as_ew_grid(st->cu.xform_sm_count, M, N, (uint8_t *)g, 16);
    *gx = (unsigned)g[0];
    *gy = (unsigned)g[1];
}

/* Runs an Alien-S op planner before loading the PTX module; refreshes SM-dependent grids on first load. */
static bool rt_xf_run_plan(RtState *st, XfPlan *pl, int64_t (*fn)(uint8_t *, int64_t), bool ensure_mod,
                           const char *verb, char *errcode, char *errbuf, size_t errsz) {
    pl->sm_count = st->cu.xform_sm_count > 0 ? st->cu.xform_sm_count : 108;
    int64_t rc = fn((uint8_t *)pl, (int64_t)sizeof(*pl));
    if (rc != 0) {
        const char *ec = rc == 2 ? "ERR_DTYPE" : rc == 3 ? "ERR_PARSE" : "ERR_INVALID_ARG";
        XF_ERR(ec, "%s: validation failed (rc=%lld)", verb, (long long)rc);
        return false;
    }
    if (ensure_mod) {
        if (!rt_cuda_ensure_xform_mod(st, errcode, errbuf, errsz)) return false;
        if (st->cu.xform_sm_count != pl->sm_count) {
            pl->sm_count = st->cu.xform_sm_count;
            (void)fn((uint8_t *)pl, (int64_t)sizeof(*pl));
        }
    }
    return true;
}

static bool rt_xf_launch(RtState *st, int fn, unsigned gx, unsigned gy, unsigned bx, unsigned by,
                         unsigned smem, void **params, const char *name,
                         char *errcode, char *errbuf, size_t errsz) {
    if (gx == 0 || gy == 0) return true;
    CUresult r = st->cu.cuLaunchKernel(st->cu.xform_fn[fn], gx, gy, 1u, bx, by, 1u, smem, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) { rt_cgraph_mark_failed(st); XF_ERR("ERR_CUDA", "%s launch failed: %d", name, r); return false; }
    st->cuda_launches++;
    return true;
}

static bool rt_xf_launch_hot(RtState *st, int hot, unsigned gx, unsigned gy, unsigned bx, unsigned by,
                             void **params, const char *verb, char *errcode, char *errbuf, size_t errsz) {
    CUfunction fn = (st->cu.xform_mod && hot >= 0 && hot < XF_HOT_COUNT) ? st->cu.xform_hot_fn[hot] : NULL;
    if (!fn) { rt_cgraph_mark_failed(st); XF_ERR("ERR_CUDA", "%s: vectorized kernel %s not loaded", verb, RT_XF_HOT_NAMES[hot]); return false; }
    if (gx == 0 || gy == 0) return true;
    CUresult r = st->cu.cuLaunchKernel(fn, gx, gy, 1u, bx, by, 1u, 0u, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) { rt_cgraph_mark_failed(st); XF_ERR("ERR_CUDA", "%s launch failed: %d", verb, r); return false; }
    st->cuda_launches++;
    return true;
}

static bool rt_xf_fast(RtState *st, CUdeviceptr p0, CUdeviceptr p1, CUdeviceptr p2, CUdeviceptr p3, CUdeviceptr p4,
                       unsigned a, unsigned b, unsigned c, float eps, float scale, unsigned mode,
                       unsigned gx, unsigned gy, unsigned bx, const char *name,
                       char *errcode, char *errbuf, size_t errsz) {
    if (!rt_cuda_ensure_xform_mod(st, errcode, errbuf, errsz)) return false;
    void *params[] = {&p0, &p1, &p2, &p3, &p4, &a, &b, &c, &eps, &scale, &mode};
    return rt_xf_launch(st, XF_FN_FAST, gx, gy, bx, 1u, 0u, params, name, errcode, errbuf, errsz);
}

static bool rt_xf_bf16_gemv(RtState *st, const XfArg *a, unsigned m, unsigned n, unsigned k,
                            char *errcode, char *errbuf, size_t errsz) {
    int64_t out[3] = {0, 0, 0};
    (void)xf_as_plan_bf16_gemv((int64_t)(a[0].ptr | a[1].ptr), m, n, k, (uint8_t *)out, 24);
    return rt_xf_fast(st, a[0].ptr, a[1].ptr, a[2].ptr, 0, 0, n, k, m, 0.0f, 0.0f, (unsigned)out[0],
                      (unsigned)out[1], (unsigned)out[2], 128u, "CUDA_BF16_GEMV", errcode, errbuf, errsz);
}

static bool rt_xf_memset0(RtState *st, const XfArg *a, int64_t n, char *errcode, char *errbuf, size_t errsz) {
    if (!a->present || n <= 0) return true;
    size_t es = rt_dtype_size(a->dt);
    CUresult r;
    if (es == 4 && st->cu.cuMemsetD32Async) r = st->cu.cuMemsetD32Async(a->ptr, 0u, (size_t)n, st->cu.stream);
    else if (es == 2 && st->cu.cuMemsetD16Async) r = st->cu.cuMemsetD16Async(a->ptr, 0u, (size_t)n, st->cu.stream);
    else if (st->cu.cuMemsetD8Async) r = st->cu.cuMemsetD8Async(a->ptr, 0u, (size_t)n * es, st->cu.stream);
    else { rt_cgraph_mark_failed(st); XF_ERR("ERR_CUDA", "async memset unavailable"); return false; }
    if (r != CUDA_SUCCESS) { rt_cgraph_mark_failed(st); XF_ERR("ERR_CUDA", "async memset failed: %d", r); return false; }
    return true;
}

static bool rt_xf_launch_after_write(RtState *st, bool ok, bool prior_write) {
    if (!ok && prior_write) {
        if (st->cu.is_capturing) rt_cgraph_mark_failed(st);
        else st->poisoned = true;
    }
    return ok;
}

#define XF_PARSE_ARGS(n)                                                                  \
    XfArg A[10];                                                                          \
    memset(A, 0, sizeof(A));                                                              \
    for (int ai = 0; ai < (n) && ai < 10; ++ai)                                           \
        if (!rt_xf_arg(st, toks[3 + ai], &A[ai], errcode, errbuf, errsz)) return false;

static bool rt_fp4_rmsnorm_wide_bf16(RtState *st, CUdeviceptr px, CUdeviceptr pr, CUdeviceptr pw,
                                     CUdeviceptr pxs, CUdeviceptr py, int M, int D, float eps,
                                     char *errcode, char *errbuf, size_t errsz);

/* -------------------------------------------------------------------------
 * Thin CUDA kernel launch wrappers (validation & planning in xf_as_*)
 * ------------------------------------------------------------------------- */

static bool rt_xf_norm_fwd(RtState *st, int kind, char **toks, int ntoks,
                           char *errcode, char *errbuf, size_t errsz) {
    int np = kind == 0 ? 4 : 7;
    if (ntoks != 3 + np + 3) { XF_ERR("ERR_PARSE", "norm fwd expects %d args", np + 3); return false; }
    XF_PARSE_ARGS(np)
    XfArg args[8] = {{0}};
    if (kind == 0) { args[0] = A[0]; args[3] = A[1]; args[6] = A[2]; args[7] = A[3]; }
    else if (kind == 1) { args[0] = A[0]; args[1] = A[1]; args[2] = A[2]; args[3] = A[3]; args[5] = A[4]; args[6] = A[5]; args[7] = A[6]; }
    else { for (int i = 0; i < 7; ++i) args[i] = A[i]; }
    int M = 0, D = 0;
    double eps = 0.0;
    if (!rt_xf_int(toks[3 + np], 1, XF_MAX_DIM, &M) || !rt_xf_int(toks[4 + np], 1, XF_MAX_DIM, &D) ||
        !rt_xf_f64(toks[5 + np], &eps) || !(eps >= 0.0)) {
        XF_ERR("ERR_PARSE", "norm fwd: bad M/D/eps"); return false;
    }
    if (!isfinite((float)eps)) { XF_ERR("ERR_INVALID_ARG", "norm fwd: eps not finite f32"); return false; }
    XfPlan pl;
    memset(&pl, 0, sizeof(pl));
    for (int i = 0; i < 8; ++i) pl.args[i] = rt_xf_desc(&args[i]);
    pl.p0 = kind; pl.p1 = M; pl.p2 = D;
    if (!rt_xf_run_plan(st, &pl, xf_as_plan_norm_fwd, false, "XFORM_NORM_FWD", errcode, errbuf, errsz)) return false;
    CUdeviceptr px = rt_xf_p(&args[0]), pr = rt_xf_p(&args[1]), prb = rt_xf_p(&args[2]), pw = rt_xf_p(&args[3]),
                pb = rt_xf_p(&args[4]), pxs = rt_xf_p(&args[5]), py = rt_xf_p(&args[6]), pinv = rt_xf_p(&args[7]);
    if (pl.path == 4)
        return rt_fp4_rmsnorm_wide_bf16(st, px, pr, pw, pxs, py, M, D, (float)eps, errcode, errbuf, errsz);
    if (pl.path == 3) {
        if (args[0].dt == DT_BF16) {
            bool cap_fail = false;
            int hrc = rt_hopper_soc_res_rmsnorm_bf16(st, px, pr, pw, pxs, py, M, D, (float)eps,
                                                     rt_cuda_capture_state(st) != 0, &cap_fail, errcode, errbuf, errsz);
            if (cap_fail) rt_cgraph_mark_failed(st);
            if (hrc != 0) return hrc > 0;
        }
        return rt_xf_fast(st, px, pr, pw, py, pxs, (unsigned)pl.o0, 0, 0, (float)eps, 1.0f / (float)D,
                          (unsigned)pl.o1, (unsigned)pl.gx, 1u, (unsigned)pl.bx, "CUDA_RMS_NORM_RESIDUAL",
                          errcode, errbuf, errsz);
    }
    if (!rt_cuda_ensure_xform_mod(st, errcode, errbuf, errsz)) return false;
    int dt = (int)pl.dt, ln = (int)pl.o1;
    float feps = (float)eps;
    void *params[13] = {&px, &pr, &prb, &pw, &pb, &pxs, &py, &pinv, &M, &D, &feps, &dt, &ln};
    if (pl.path == 2 || pl.path == 1)
        return rt_xf_launch_hot(st, pl.path == 2 ? XF_HOT_NORM_FWD_V8 : XF_HOT_NORM_FWD,
                                (unsigned)pl.gx, 1u, (unsigned)pl.bx, 1u, params, "XFORM_NORM_FWD",
                                errcode, errbuf, errsz);
    return rt_xf_launch(st, XF_FN_NORM_FWD, (unsigned)pl.gx, 1u, (unsigned)pl.bx, (unsigned)pl.by, 0u, params,
                        "XFORM_NORM_FWD", errcode, errbuf, errsz);
}

static bool rt_xf_rmsnorm_bwd(RtState *st, char **toks, int ntoks, char *errcode, char *errbuf, size_t errsz) {
    if (ntoks != 14) { XF_ERR("ERR_PARSE", "XFORM_RMSNORM_BWD expects 11 args"); return false; }
    XF_PARSE_ARGS(8)
    int M = 0, D = 0, accum = 0;
    if (!rt_xf_int(toks[11], 1, XF_MAX_DIM, &M) || !rt_xf_int(toks[12], 1, XF_MAX_DIM, &D) ||
        !rt_xf_int(toks[13], 0, 1, &accum)) {
        XF_ERR("ERR_PARSE", "XFORM_RMSNORM_BWD: bad M/D/accum"); return false;
    }
    XfPlan pl;
    memset(&pl, 0, sizeof(pl));
    for (int i = 0; i < 8; ++i) pl.args[i] = rt_xf_desc(&A[i]);
    pl.p0 = M; pl.p1 = D; pl.p2 = accum;
    if (!rt_xf_run_plan(st, &pl, xf_as_plan_rms_bwd, true, "XFORM_RMSNORM_BWD", errcode, errbuf, errsz)) return false;
    bool zeroed = pl.o0 != 0;
    if (zeroed && !rt_xf_memset0(st, &A[7], D, errcode, errbuf, errsz)) return false;
    int dt = (int)pl.dt;
    CUdeviceptr p[8];
    for (int i = 0; i < 8; ++i) p[i] = rt_xf_p(&A[i]);
    if (pl.path == 1 || pl.path == 2) {
        if (p[7]) {
            int rows = (int)pl.o3, dwdt = dt & 3;
            void *dw_params[8] = {&p[0], &p[1], &p[3], &p[7], &M, &D, &rows, &dwdt};
            if (!rt_xf_launch_hot(st, pl.path == 2 ? XF_HOT_RMS_DW_V8 : XF_HOT_RMS_DW,
                                  (unsigned)pl.o1, (unsigned)pl.o2, 32u, 8u, dw_params,
                                  "XFORM_RMSNORM_BWD", errcode, errbuf, errsz))
                return rt_xf_launch_after_write(st, false, zeroed);
        }
        void *params[10] = {&p[0], &p[1], &p[2], &p[3], &p[4], &p[5], &p[6], &M, &D, &dt};
        bool ok = rt_xf_launch_hot(st, pl.path == 2 ? XF_HOT_RMS_DX_V8 : XF_HOT_RMS_DX,
                                   (unsigned)pl.gx, 1u, (unsigned)pl.bx, 1u, params,
                                   "XFORM_RMSNORM_BWD", errcode, errbuf, errsz);
        return rt_xf_launch_after_write(st, ok, zeroed || p[7]);
    }
    void *params[11] = {&p[0], &p[1], &p[2], &p[3], &p[4], &p[5], &p[6], &p[7], &M, &D, &dt};
    bool ok = rt_xf_launch(st, XF_FN_RMSNORM_BWD, (unsigned)pl.gx, 1u, (unsigned)pl.bx, (unsigned)pl.by,
                           (unsigned)pl.smem, params, "XFORM_RMSNORM_BWD", errcode, errbuf, errsz);
    return rt_xf_launch_after_write(st, ok, zeroed);
}

static bool rt_xf_softmax_fwd(RtState *st, char **toks, int ntoks, char *errcode, char *errbuf, size_t errsz) {
    if (ntoks != 12) { XF_ERR("ERR_PARSE", "XFORM_SOFTMAX_FWD expects 9 args"); return false; }
    XfArg x, y, kl;
    if (!rt_xf_arg(st, toks[3], &x, errcode, errbuf, errsz) || !rt_xf_arg(st, toks[4], &y, errcode, errbuf, errsz) ||
        !rt_xf_arg(st, toks[10], &kl, errcode, errbuf, errsz)) return false;
    int64_t R = 0;
    int C = 0, causal = 0, Sq = 1, kv_add = 0;
    double scale = 1.0;
    if (!rt_parse_i64(toks[5], &R) || R <= 0 || !rt_xf_int(toks[6], 1, XF_MAX_DIM, &C) ||
        !rt_xf_f64(toks[7], &scale) || !isfinite((float)scale) || !rt_xf_int(toks[8], 0, 1, &causal) ||
        !rt_xf_int(toks[9], 1, XF_MAX_DIM, &Sq) || !rt_xf_int(toks[11], -1000000000, 1000000000, &kv_add)) {
        XF_ERR("ERR_PARSE", "XFORM_SOFTMAX_FWD: bad args"); return false;
    }
    XfPlan pl;
    memset(&pl, 0, sizeof(pl));
    pl.verb = 0; pl.args[0] = rt_xf_desc(&x); pl.args[1] = rt_xf_desc(&y); pl.args[2] = rt_xf_desc(&kl);
    pl.p0 = R; pl.p1 = C;
    if (!rt_xf_run_plan(st, &pl, xf_as_plan_elem, true, "XFORM_SOFTMAX_FWD", errcode, errbuf, errsz)) return false;
    int dt = (int)pl.dt;
    float fs = (float)scale;
    CUdeviceptr px = x.ptr, py = y.ptr, pk = rt_xf_p(&kl);
    void *params[10] = {&px, &py, &R, &C, &fs, &causal, &Sq, &pk, &kv_add, &dt};
    return rt_xf_launch(st, XF_FN_SOFTMAX_FWD, (unsigned)pl.gx, 1u, 256u, 1u, 0u, params, "XFORM_SOFTMAX_FWD",
                        errcode, errbuf, errsz);
}

static bool rt_xf_softmax_bwd(RtState *st, char **toks, int ntoks, char *errcode, char *errbuf, size_t errsz) {
    if (ntoks != 9) { XF_ERR("ERR_PARSE", "XFORM_SOFTMAX_BWD expects 6 args"); return false; }
    XF_PARSE_ARGS(3)
    int64_t R = 0;
    int C = 0;
    double scale = 1.0;
    if (!rt_parse_i64(toks[6], &R) || R <= 0 || !rt_xf_int(toks[7], 1, XF_MAX_DIM, &C) ||
        !rt_xf_f64(toks[8], &scale) || !isfinite((float)scale)) {
        XF_ERR("ERR_PARSE", "XFORM_SOFTMAX_BWD: bad args"); return false;
    }
    XfPlan pl;
    memset(&pl, 0, sizeof(pl));
    pl.verb = 1; pl.p0 = R; pl.p1 = C;
    for (int i = 0; i < 3; ++i) pl.args[i] = rt_xf_desc(&A[i]);
    if (!rt_xf_run_plan(st, &pl, xf_as_plan_elem, true, "XFORM_SOFTMAX_BWD", errcode, errbuf, errsz)) return false;
    int dt = (int)pl.dt;
    float fs = (float)scale;
    CUdeviceptr p0 = A[0].ptr, p1 = A[1].ptr, p2 = A[2].ptr;
    void *params[7] = {&p0, &p1, &p2, &R, &C, &fs, &dt};
    return rt_xf_launch(st, XF_FN_SOFTMAX_BWD, (unsigned)pl.gx, 1u, 256u, 1u, 0u, params, "XFORM_SOFTMAX_BWD",
                        errcode, errbuf, errsz);
}

static bool rt_xf_xent(RtState *st, char **toks, int ntoks, char *errcode, char *errbuf, size_t errsz) {
    if (ntoks != 11) { XF_ERR("ERR_PARSE", "XFORM_XENT_FWD_BWD expects 8 args"); return false; }
    XF_PARSE_ARGS(4)
    int N = 0, V = 0;
    int64_t ignore = -100;
    double gs = 1.0;
    if (!rt_xf_int(toks[7], 1, XF_MAX_DIM, &N) || !rt_xf_int(toks[8], 1, XF_MAX_DIM, &V) ||
        !rt_parse_i64(toks[9], &ignore) || !rt_xf_f64(toks[10], &gs) || !isfinite((float)gs)) {
        XF_ERR("ERR_PARSE", "XFORM_XENT_FWD_BWD: bad args"); return false;
    }
    XfPlan pl;
    memset(&pl, 0, sizeof(pl));
    pl.verb = 2; pl.p0 = N; pl.p1 = V;
    for (int i = 0; i < 4; ++i) pl.args[i] = rt_xf_desc(&A[i]);
    if (!rt_xf_run_plan(st, &pl, xf_as_plan_elem, true, "XFORM_XENT_FWD_BWD", errcode, errbuf, errsz) ||
        !rt_xf_memset0(st, &A[2], 1, errcode, errbuf, errsz)) return false;
    int dt = (int)pl.dt;
    float fgs = (float)gs;
    CUdeviceptr p0 = A[0].ptr, p1 = A[1].ptr, p2 = A[2].ptr, p3 = rt_xf_p(&A[3]);
    void *params[9] = {&p0, &p1, &p2, &p3, &N, &V, &ignore, &fgs, &dt};
    bool ok = rt_xf_launch(st, XF_FN_XENT, (unsigned)pl.gx, 1u, 256u, 1u, 0u, params, "XFORM_XENT_FWD_BWD",
                           errcode, errbuf, errsz);
    return rt_xf_launch_after_write(st, ok, true);
}

static bool rt_xf_bias_act(RtState *st, bool gelu_alias, char **toks, int ntoks,
                           char *errcode, char *errbuf, size_t errsz) {
    int np = gelu_alias ? 3 : 4;
    if (ntoks != 3 + np + 3) { XF_ERR("ERR_PARSE", "bias/act expects %d args", np + 3); return false; }
    XF_PARSE_ARGS(np)
    XfArg x = A[0], bias = A[1], res = gelu_alias ? (XfArg){0} : A[2], y = gelu_alias ? A[2] : A[3];
    int M = 0, N = 0, act = 0;
    if (!rt_xf_int(toks[3 + np], 1, XF_MAX_DIM, &M) || !rt_xf_int(toks[4 + np], 1, XF_MAX_DIM, &N) ||
        !rt_xf_int(toks[5 + np], 0, gelu_alias ? 1 : 4, &act)) {
        XF_ERR("ERR_PARSE", "bias/act: bad M/N/act"); return false;
    }
    XfPlan pl;
    memset(&pl, 0, sizeof(pl));
    pl.verb = 3; pl.p0 = M; pl.p1 = N; pl.p2 = act; pl.p3 = gelu_alias ? 1 : 0;
    pl.args[0] = rt_xf_desc(&x); pl.args[1] = rt_xf_desc(&bias);
    pl.args[2] = rt_xf_desc(&res); pl.args[3] = rt_xf_desc(&y);
    if (!rt_xf_run_plan(st, &pl, xf_as_plan_elem, true, "XFORM_BIAS_ACT", errcode, errbuf, errsz)) return false;
    int dt = (int)pl.dt, eact = (int)pl.o0;
    CUdeviceptr p0 = x.ptr, p1 = rt_xf_p(&bias), p2 = rt_xf_p(&res), p3 = y.ptr;
    void *params[8] = {&p0, &p1, &p2, &p3, &M, &N, &eact, &dt};
    return rt_xf_launch(st, XF_FN_BIAS_ACT, (unsigned)pl.gx, (unsigned)pl.gy, 128u, 1u, 0u, params,
                        "XFORM_BIAS_ACT", errcode, errbuf, errsz);
}

static bool rt_xf_act_bwd(RtState *st, bool gelu_alias, char **toks, int ntoks,
                          char *errcode, char *errbuf, size_t errsz) {
    if (ntoks != 12) { XF_ERR("ERR_PARSE", "act bwd expects 9 args"); return false; }
    XF_PARSE_ARGS(5)
    int M = 0, N = 0, act = 0, accum = 0;
    if (!rt_xf_int(toks[8], 1, XF_MAX_DIM, &M) || !rt_xf_int(toks[9], 1, XF_MAX_DIM, &N) ||
        !rt_xf_int(toks[10], 0, gelu_alias ? 1 : 4, &act) || !rt_xf_int(toks[11], 0, 1, &accum)) {
        XF_ERR("ERR_PARSE", "act bwd: bad M/N/act/accum"); return false;
    }
    XfPlan pl;
    memset(&pl, 0, sizeof(pl));
    pl.verb = 4; pl.p0 = M; pl.p1 = N; pl.p2 = act; pl.p3 = accum; pl.p4 = gelu_alias ? 1 : 0;
    for (int i = 0; i < 5; ++i) pl.args[i] = rt_xf_desc(&A[i]);
    if (!rt_xf_run_plan(st, &pl, xf_as_plan_elem, true, "XFORM_ACT_BWD", errcode, errbuf, errsz)) return false;
    bool zeroed = pl.o1 != 0;
    if (zeroed && !rt_xf_memset0(st, &A[4], N, errcode, errbuf, errsz)) return false;
    int dt = (int)pl.dt, eact = (int)pl.o0;
    CUdeviceptr p0 = A[0].ptr, p1 = rt_xf_p(&A[1]), p2 = A[2].ptr, p3 = rt_xf_p(&A[3]), p4 = rt_xf_p(&A[4]);
    void *params[9] = {&p0, &p1, &p2, &p3, &p4, &M, &N, &eact, &dt};
    bool ok = rt_xf_launch(st, XF_FN_ACT_BWD, (unsigned)pl.gx, (unsigned)pl.gy, 128u, 1u, 0u, params,
                           "XFORM_ACT_BWD", errcode, errbuf, errsz);
    return rt_xf_launch_after_write(st, ok, zeroed);
}

static bool rt_xf_swiglu_fwd(RtState *st, char **toks, int ntoks, char *errcode, char *errbuf, size_t errsz) {
    if (ntoks != 9) { XF_ERR("ERR_PARSE", "XFORM_SWIGLU_FWD expects 6 args"); return false; }
    XF_PARSE_ARGS(3)
    int M = 0, F = 0, ld = 0;
    if (!rt_xf_int(toks[6], 1, XF_MAX_DIM, &M) || !rt_xf_int(toks[7], 1, XF_MAX_DIM, &F) ||
        !rt_xf_int(toks[8], 1, XF_MAX_DIM, &ld)) {
        XF_ERR("ERR_PARSE", "XFORM_SWIGLU_FWD: bad M/F/ld"); return false;
    }
    XfPlan pl;
    memset(&pl, 0, sizeof(pl));
    pl.verb = 0; pl.p0 = M; pl.p1 = F; pl.p2 = ld;
    for (int i = 0; i < 3; ++i) pl.args[i] = rt_xf_desc(&A[i]);
    if (!rt_xf_run_plan(st, &pl, xf_as_plan_swiglu, false, "XFORM_SWIGLU_FWD", errcode, errbuf, errsz)) return false;
    if (pl.path == 2)
        return rt_xf_fast(st, A[0].ptr, A[1].ptr, A[2].ptr, 0, 0, (unsigned)pl.o0, (unsigned)pl.o1, (unsigned)pl.o2,
                          0.0f, 0.0f, XF_FAST_SWIGLU, (unsigned)pl.gx, 1u, 128u, "CUDA_BF16_GATE_UP_SWIGLU",
                          errcode, errbuf, errsz);
    if (!rt_cuda_ensure_xform_mod(st, errcode, errbuf, errsz)) return false;
    if (pl.path == 0 && st->cu.xform_sm_count != pl.sm_count) {
        pl.sm_count = st->cu.xform_sm_count;
        (void)xf_as_plan_swiglu((uint8_t *)&pl, (int64_t)sizeof(pl));
    }
    int dt = (int)pl.dt;
    CUdeviceptr p0 = A[0].ptr, p1 = A[1].ptr, p2 = A[2].ptr;
    void *params[7] = {&p0, &p1, &p2, &M, &F, &ld, &dt};
    if (pl.path == 1)
        return rt_xf_launch_hot(st, XF_HOT_SWIGLU_FWD, (unsigned)pl.gx, 1u, 256u, 1u, params,
                                "XFORM_SWIGLU_FWD", errcode, errbuf, errsz);
    return rt_xf_launch(st, XF_FN_SWIGLU_FWD, (unsigned)pl.gx, (unsigned)pl.gy, 128u, 1u, 0u, params,
                        "XFORM_SWIGLU_FWD", errcode, errbuf, errsz);
}

static bool rt_xf_swiglu_bwd(RtState *st, char **toks, int ntoks, char *errcode, char *errbuf, size_t errsz) {
    if (ntoks != 12) { XF_ERR("ERR_PARSE", "XFORM_SWIGLU_BWD expects 9 args"); return false; }
    XF_PARSE_ARGS(5)
    int M = 0, F = 0, ldi = 0, ldo = 0;
    if (!rt_xf_int(toks[8], 1, XF_MAX_DIM, &M) || !rt_xf_int(toks[9], 1, XF_MAX_DIM, &F) ||
        !rt_xf_int(toks[10], 1, XF_MAX_DIM, &ldi) || !rt_xf_int(toks[11], 1, XF_MAX_DIM, &ldo)) {
        XF_ERR("ERR_PARSE", "XFORM_SWIGLU_BWD: bad M/F/ld"); return false;
    }
    XfPlan pl;
    memset(&pl, 0, sizeof(pl));
    pl.verb = 1; pl.p0 = M; pl.p1 = F; pl.p2 = ldi; pl.p3 = ldo;
    for (int i = 0; i < 5; ++i) pl.args[i] = rt_xf_desc(&A[i]);
    if (!rt_xf_run_plan(st, &pl, xf_as_plan_swiglu, true, "XFORM_SWIGLU_BWD", errcode, errbuf, errsz)) return false;
    int dt = (int)pl.dt;
    CUdeviceptr p0 = A[0].ptr, p1 = A[1].ptr, p2 = A[2].ptr, p3 = A[3].ptr, p4 = A[4].ptr;
    void *params[10] = {&p0, &p1, &p2, &p3, &p4, &M, &F, &ldi, &ldo, &dt};
    if (pl.path == 1)
        return rt_xf_launch_hot(st, XF_HOT_SWIGLU_BWD, (unsigned)pl.gx, 1u, 256u, 1u, params,
                                "XFORM_SWIGLU_BWD", errcode, errbuf, errsz);
    return rt_xf_launch(st, XF_FN_SWIGLU_BWD, (unsigned)pl.gx, (unsigned)pl.gy, 128u, 1u, 0u, params,
                        "XFORM_SWIGLU_BWD", errcode, errbuf, errsz);
}

static bool rt_xf_rope(RtState *st, bool bwd, char **toks, int ntoks, char *errcode, char *errbuf, size_t errsz) {
    if (ntoks != 22) { XF_ERR("ERR_PARSE", "XFORM_ROPE_FWD/BWD expects 19 args"); return false; }
    XF_PARSE_ARGS(8)
    XfArg pos;
    if (!rt_xf_arg(st, toks[20], &pos, errcode, errbuf, errsz)) return false;
    int B = 0, S = 0, H = 0, Dh = 0, n_rot = 0, il = 0, ild = 0, ol = 0, old = 0, pos_off = 0;
    if (!rt_xf_int(toks[11], 1, XF_MAX_DIM, &B) || !rt_xf_int(toks[12], 1, XF_MAX_DIM, &S) ||
        !rt_xf_int(toks[13], 1, XF_MAX_DIM, &H) || !rt_xf_int(toks[14], 2, 65536, &Dh) || (Dh & 1) ||
        !rt_xf_int(toks[15], 0, 3, &n_rot) || !rt_xf_int(toks[16], 0, 1, &il) ||
        !rt_xf_int(toks[17], 0, XF_MAX_DIM, &ild) || !rt_xf_int(toks[18], 0, 1, &ol) ||
        !rt_xf_int(toks[19], 0, XF_MAX_DIM, &old) || !rt_xf_int(toks[21], -1000000000, 1000000000, &pos_off)) {
        XF_ERR("ERR_PARSE", "XFORM_ROPE: bad args"); return false;
    }
    XfPlan pl;
    memset(&pl, 0, sizeof(pl));
    for (int i = 0; i < 8; ++i) pl.args[i] = rt_xf_desc(&A[i]);
    pl.args[8] = rt_xf_desc(&pos);
    pl.p0 = B; pl.p1 = S; pl.p2 = H; pl.p3 = Dh; pl.p4 = n_rot;
    pl.p5 = il; pl.p6 = ild; pl.p7 = ol; pl.p8 = old; pl.p9 = pos_off;
    if (!rt_xf_run_plan(st, &pl, xf_as_plan_rope, true, "XFORM_ROPE", errcode, errbuf, errsz)) return false;
    int dt = (int)pl.dt, P = (int)pl.o1;
    float sign = bwd ? -1.0f : 1.0f;
    CUdeviceptr p[8], pp = rt_xf_p(&pos);
    for (int i = 0; i < 8; ++i) p[i] = rt_xf_p(&A[i]);
    if (pl.path == 2) {
        void *pv[20] = {&p[0], &p[1], &p[2], &p[3], &p[4], &p[5], &p[6], &p[7], &S, &H, &Dh,
                        &n_rot, &il, &ild, &ol, &old, &pp, &pos_off, &P, &sign};
        return rt_xf_launch(st, XF_FN_ROPE_BF16_V8, (unsigned)pl.gx, (unsigned)pl.gy, 128u, 1u, 0u, pv,
                            "XFORM_ROPE", errcode, errbuf, errsz);
    }
    void *params[24] = {&p[0], &p[1], &p[2], &p[3], &p[4], &p[5], &p[6], &p[7], &B, &S, &H, &Dh,
                        &n_rot, &il, &ild, &ol, &old, &pp, &pos_off, &P, &sign, &dt};
    if (pl.path == 1)
        return rt_xf_launch_hot(st, XF_HOT_ROPE, (unsigned)pl.gx, (unsigned)pl.gy, 256u, 1u, params,
                                "XFORM_ROPE", errcode, errbuf, errsz);
    return rt_xf_launch(st, XF_FN_ROPE, (unsigned)pl.gx, (unsigned)pl.gy, 256u, 1u, 0u, params,
                        "XFORM_ROPE", errcode, errbuf, errsz);
}

static bool rt_xf_kv_append(RtState *st, char **toks, int ntoks, char *errcode, char *errbuf, size_t errsz) {
    if (ntoks != 19) { XF_ERR("ERR_PARSE", "XFORM_KV_APPEND expects 16 args"); return false; }
    XF_PARSE_ARGS(8)
    int B = 0, S = 0, H = 0, Hkv = 0, Dh = 0, max_seq = 0, ld = 0, rope = 0;
    if (!rt_xf_int(toks[11], 1, XF_MAX_DIM, &B) || !rt_xf_int(toks[12], 1, XF_MAX_DIM, &S) ||
        !rt_xf_int(toks[13], 1, 65536, &H) || !rt_xf_int(toks[14], 1, 65536, &Hkv) ||
        !rt_xf_int(toks[15], 2, 65536, &Dh) || (Dh & 1) || !rt_xf_int(toks[16], 1, XF_MAX_DIM, &max_seq) ||
        !rt_xf_int(toks[17], 1, XF_MAX_DIM, &ld) || !rt_xf_int(toks[18], 0, 1, &rope) || (H % Hkv) != 0) {
        XF_ERR("ERR_PARSE", "XFORM_KV_APPEND: bad args"); return false;
    }
    XfPlan pl;
    memset(&pl, 0, sizeof(pl));
    pl.verb = 1; pl.p0 = B; pl.p1 = S; pl.p2 = H; pl.p3 = Hkv; pl.p4 = Dh; pl.p5 = max_seq; pl.p6 = ld; pl.p7 = rope;
    for (int i = 0; i < 8; ++i) pl.args[i] = rt_xf_desc(&A[i]);
    if (!rt_xf_run_plan(st, &pl, xf_as_plan_seq, true, "XFORM_KV_APPEND", errcode, errbuf, errsz)) return false;
    int P = (int)pl.o0, dt = (int)pl.dt;
    CUdeviceptr p[8];
    for (int i = 0; i < 8; ++i) p[i] = rt_xf_p(&A[i]);
    void *params[18] = {&p[0], &p[1], &p[2], &p[3], &p[4], &p[5], &p[6], &p[7], &B, &S, &H, &Hkv, &Dh,
                        &max_seq, &ld, &rope, &P, &dt};
    return rt_xf_launch(st, XF_FN_KV_APPEND, (unsigned)pl.gx, 1u, 256u, 1u, 0u, params, "XFORM_KV_APPEND",
                        errcode, errbuf, errsz);
}

static bool rt_xf_decode_attn(RtState *st, char **toks, int ntoks, char *errcode, char *errbuf, size_t errsz) {
    if (ntoks != 15) { XF_ERR("ERR_PARSE", "XFORM_DECODE_ATTN expects 12 args"); return false; }
    XF_PARSE_ARGS(5)
    int B = 0, S = 0, H = 0, Hkv = 0, Dh = 0, max_seq = 0;
    double scale = 1.0;
    if (!rt_xf_int(toks[8], 1, XF_MAX_DIM, &B) || !rt_xf_int(toks[9], 1, XF_MAX_DIM, &S) ||
        !rt_xf_int(toks[10], 1, 65536, &H) || !rt_xf_int(toks[11], 1, 65536, &Hkv) ||
        !rt_xf_int(toks[12], 1, 256, &Dh) || !rt_xf_int(toks[13], 1, 8192, &max_seq) ||
        !rt_xf_f64(toks[14], &scale) || !isfinite((float)scale) || (H % Hkv) != 0) {
        XF_ERR("ERR_PARSE", "XFORM_DECODE_ATTN: bad args"); return false;
    }
    XfPlan pl;
    memset(&pl, 0, sizeof(pl));
    pl.verb = 2; pl.p0 = B; pl.p1 = S; pl.p2 = H; pl.p3 = Hkv; pl.p4 = Dh; pl.p5 = max_seq;
    for (int i = 0; i < 5; ++i) pl.args[i] = rt_xf_desc(&A[i]);
    if (!rt_xf_run_plan(st, &pl, xf_as_plan_seq, true, "XFORM_DECODE_ATTN", errcode, errbuf, errsz)) return false;
    int tpk = (int)pl.o0, dt = (int)pl.dt;
    float fs = (float)scale;
    CUdeviceptr p0 = A[0].ptr, p1 = A[1].ptr, p2 = A[2].ptr, p3 = A[3].ptr, p4 = rt_xf_p(&A[4]);
    void *params[14] = {&p0, &p1, &p2, &p3, &p4, &B, &S, &H, &Hkv, &Dh, &max_seq, &fs, &tpk, &dt};
    return rt_xf_launch(st, XF_FN_DECODE_ATTN, (unsigned)pl.gx, 1u, 128u, 1u, (unsigned)pl.smem, params,
                        "XFORM_DECODE_ATTN", errcode, errbuf, errsz);
}

static bool rt_xf_embed_fwd(RtState *st, char **toks, int ntoks, char *errcode, char *errbuf, size_t errsz) {
    if (ntoks != 12 && ntoks != 14) { XF_ERR("ERR_PARSE", "XFORM_EMBED_FWD expects 9 or 11 args"); return false; }
    int Vx = 0, Px = 0;
    if (ntoks == 14 && (!rt_xf_int(toks[12], 0, XF_MAX_DIM, &Vx) || !rt_xf_int(toks[13], 0, XF_MAX_DIM, &Px))) {
        XF_ERR("ERR_PARSE", "XFORM_EMBED_FWD: bad V/P"); return false;
    }
    XF_PARSE_ARGS(4)
    XfArg pos;
    if (!rt_xf_arg(st, toks[11], &pos, errcode, errbuf, errsz)) return false;
    int N = 0, D = 0, S = 0, ids_ld = 0;
    if (!rt_xf_int(toks[7], 1, XF_MAX_DIM, &N) || !rt_xf_int(toks[8], 1, XF_MAX_DIM, &D) ||
        !rt_xf_int(toks[9], 1, XF_MAX_DIM, &S) || !rt_xf_int(toks[10], 1, XF_MAX_DIM, &ids_ld)) {
        XF_ERR("ERR_PARSE", "XFORM_EMBED_FWD: bad N/D/S/ids_ld"); return false;
    }
    XfPlan pl;
    memset(&pl, 0, sizeof(pl));
    pl.verb = 3; pl.p0 = N; pl.p1 = D; pl.p2 = S; pl.p3 = ids_ld; pl.p4 = Vx; pl.p5 = Px;
    for (int i = 0; i < 4; ++i) pl.args[i] = rt_xf_desc(&A[i]);
    pl.args[4] = rt_xf_desc(&pos);
    if (!rt_xf_run_plan(st, &pl, xf_as_plan_seq, true, "XFORM_EMBED_FWD", errcode, errbuf, errsz)) return false;
    int V = (int)pl.o0, P = (int)pl.o1, dt = (int)pl.dt;
    int64_t T = pl.o2;
    CUdeviceptr p0 = A[0].ptr, p1 = A[1].ptr, p2 = rt_xf_p(&A[2]), p3 = A[3].ptr, p4 = rt_xf_p(&pos);
    void *params[13] = {&p0, &p1, &p2, &p3, &N, &D, &S, &ids_ld, &V, &P, &T, &p4, &dt};
    return rt_xf_launch(st, XF_FN_EMBED_FWD, (unsigned)pl.gx, (unsigned)pl.gy, 128u, 1u, 0u, params,
                        "XFORM_EMBED_FWD", errcode, errbuf, errsz);
}

static bool rt_xf_det_embed_fn(RtState *st, CUfunction *out, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.xform_det_mod && st->cu.xform_det_fn) { *out = st->cu.xform_det_fn; return true; }
    if (st->cu.is_capturing) {
        rt_cgraph_mark_failed(st);
        XF_ERR("ERR_INVALID_ARG", "deterministic XFORM_EMBED_BWD not loaded before CGRAPH_BEGIN");
        return false;
    }
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    (void)out;
    XF_ERR("ERR_NO_CUDA", "deterministic XFORM_EMBED_BWD built without generated PTX overlay");
    return false;
#else
    CUmodule mod = NULL; CUfunction fn = NULL;
    CUresult r = st->cu.cuModuleLoadDataEx(&mod, RT_CUDA_XFORM_DET_PTX, 0, NULL, NULL);
    if (r == CUDA_SUCCESS && mod) r = st->cu.cuModuleGetFunction(&fn, mod, "alien_xf_embed_bwd_det");
    if (r != CUDA_SUCCESS || !mod || !fn) {
        if (mod) st->cu.cuModuleUnload(mod);
        XF_ERR("ERR_CUDA", "deterministic XFORM_EMBED_BWD module load failed: %d", (int)r);
        return false;
    }
    st->cu.xform_det_mod = mod; st->cu.xform_det_fn = fn; *out = fn;
    return true;
#endif
}

static bool rt_xf_embed_bwd(RtState *st, char **toks, int ntoks, char *errcode, char *errbuf, size_t errsz) {
    if (ntoks != 11 && ntoks != 12) { XF_ERR("ERR_PARSE", "XFORM_EMBED_BWD expects 8 or 9 args"); return false; }
    int Vx = 0;
    if (ntoks == 12 && !rt_xf_int(toks[11], 0, XF_MAX_DIM, &Vx)) { XF_ERR("ERR_PARSE", "XFORM_EMBED_BWD: bad V"); return false; }
    XF_PARSE_ARGS(3)
    int N = 0, D = 0, S = 0, ids_ld = 0, accum = 0;
    if (!rt_xf_int(toks[6], 1, XF_MAX_DIM, &N) || !rt_xf_int(toks[7], 1, XF_MAX_DIM, &D) ||
        !rt_xf_int(toks[8], 1, XF_MAX_DIM, &S) || !rt_xf_int(toks[9], 1, XF_MAX_DIM, &ids_ld) ||
        !rt_xf_int(toks[10], 0, 1, &accum)) {
        XF_ERR("ERR_PARSE", "XFORM_EMBED_BWD: bad N/D/S/ids_ld/accum"); return false;
    }
    XfPlan pl;
    memset(&pl, 0, sizeof(pl));
    pl.verb = 4; pl.p0 = N; pl.p1 = D; pl.p2 = S; pl.p3 = ids_ld; pl.p4 = accum; pl.p5 = Vx;
    for (int i = 0; i < 3; ++i) pl.args[i] = rt_xf_desc(&A[i]);
    if (!rt_xf_run_plan(st, &pl, xf_as_plan_seq, true, "XFORM_EMBED_BWD", errcode, errbuf, errsz)) return false;
    CUfunction det_fn = NULL;
    if (st->deterministic && !rt_xf_det_embed_fn(st, &det_fn, errcode, errbuf, errsz)) return false;
    int V = (int)pl.o0, dt = (int)pl.dt;
    if (!accum && !rt_xf_memset0(st, &A[2], (int64_t)V * D, errcode, errbuf, errsz)) return false;
    CUdeviceptr p0 = A[0].ptr, p1 = A[1].ptr, p2 = A[2].ptr;
    void *params[9] = {&p0, &p1, &p2, &N, &D, &S, &ids_ld, &V, &dt};
    if (det_fn) {
        bool ok = true;
        if (pl.o1 > 0) {
            CUresult r = st->cu.cuLaunchKernel(det_fn, (unsigned)pl.gx, (unsigned)pl.o1, 1u, 128u, 1u, 1u, 0u,
                                               st->cu.stream, params, NULL);
            if (r != CUDA_SUCCESS) {
                rt_cgraph_mark_failed(st);
                XF_ERR("ERR_CUDA", "XFORM_EMBED_BWD (deterministic) launch failed: %d", (int)r);
                ok = false;
            } else { st->cuda_launches++; st->cu.xform_det_launches++; }
        }
        return rt_xf_launch_after_write(st, ok, !accum);
    }
    bool ok = rt_xf_launch(st, XF_FN_EMBED_BWD, (unsigned)pl.gx, (unsigned)pl.gy, 128u, 1u, 0u, params,
                           "XFORM_EMBED_BWD", errcode, errbuf, errsz);
    return rt_xf_launch_after_write(st, ok, !accum);
}

static bool rt_xf_pos(RtState *st, bool set, char **toks, int ntoks, char *errcode, char *errbuf, size_t errsz) {
    if (ntoks != 5) { XF_ERR("ERR_PARSE", "pos expects 2 args"); return false; }
    XfArg pos;
    int v = 0;
    if (!rt_xf_arg(st, toks[3], &pos, errcode, errbuf, errsz)) return false;
    if (!rt_xf_int(toks[4], set ? 0 : -1000000000, 1000000000, &v)) { XF_ERR("ERR_PARSE", "pos: bad value"); return false; }
    XfPlan pl;
    memset(&pl, 0, sizeof(pl));
    pl.verb = 0; pl.args[0] = rt_xf_desc(&pos);
    if (!rt_xf_run_plan(st, &pl, xf_as_plan_opt, true, set ? "XFORM_POS_SET" : "XFORM_POS_ADVANCE",
                        errcode, errbuf, errsz)) return false;
    if (set) {
        if (!st->cu.cuMemsetD32Async ||
            st->cu.cuMemsetD32Async(pos.ptr, (unsigned int)v, 1, st->cu.stream) != CUDA_SUCCESS) {
            rt_cgraph_mark_failed(st); XF_ERR("ERR_CUDA", "XFORM_POS_SET memset failed"); return false;
        }
        return true;
    }
    CUdeviceptr p0 = pos.ptr;
    void *params[2] = {&p0, &v};
    return rt_xf_launch(st, XF_FN_POS_ADVANCE, 1u, 1u, 32u, 1u, 0u, params, "XFORM_POS_ADVANCE",
                        errcode, errbuf, errsz);
}

static bool rt_xf_opt_begin(RtState *st, char **toks, int ntoks, char *errcode, char *errbuf, size_t errsz) {
    if (ntoks != 7) { XF_ERR("ERR_PARSE", "XFORM_OPT_BEGIN expects 4 args"); return false; }
    XfArg s;
    double lr = 0, b1 = 0, b2 = 0;
    if (!rt_xf_arg(st, toks[3], &s, errcode, errbuf, errsz)) return false;
    if (!rt_xf_f64(toks[4], &lr) || !rt_xf_f64(toks[5], &b1) || !rt_xf_f64(toks[6], &b2) ||
        !(lr >= 0.0) || !(b1 >= 0.0 && b1 < 1.0) || !(b2 >= 0.0 && b2 < 1.0)) {
        XF_ERR("ERR_PARSE", "XFORM_OPT_BEGIN: bad lr/b1/b2"); return false;
    }
    XfPlan pl;
    memset(&pl, 0, sizeof(pl));
    pl.verb = 1; pl.args[0] = rt_xf_desc(&s);
    if (!rt_xf_run_plan(st, &pl, xf_as_plan_opt, true, "XFORM_OPT_BEGIN", errcode, errbuf, errsz)) return false;
    CUdeviceptr p0 = s.ptr;
    void *params[4] = {&p0, &lr, &b1, &b2};
    return rt_xf_launch(st, XF_FN_OPT_BEGIN, 1u, 1u, 32u, 1u, 0u, params, "XFORM_OPT_BEGIN", errcode, errbuf, errsz);
}

static bool rt_xf_grad_sumsq(RtState *st, char **toks, int ntoks, char *errcode, char *errbuf, size_t errsz) {
    if (ntoks != 6) { XF_ERR("ERR_PARSE", "XFORM_GRAD_SUMSQ expects 3 args"); return false; }
    XfArg g, s;
    int64_t n = 0;
    if (!rt_xf_arg(st, toks[3], &g, errcode, errbuf, errsz) || !rt_xf_arg(st, toks[5], &s, errcode, errbuf, errsz))
        return false;
    if (!rt_parse_i64(toks[4], &n) || n < 0) { XF_ERR("ERR_PARSE", "XFORM_GRAD_SUMSQ: bad n"); return false; }
    XfPlan pl;
    memset(&pl, 0, sizeof(pl));
    pl.verb = 2; pl.p0 = n; pl.args[0] = rt_xf_desc(&g); pl.args[1] = rt_xf_desc(&s);
    if (!rt_xf_run_plan(st, &pl, xf_as_plan_opt, true, "XFORM_GRAD_SUMSQ", errcode, errbuf, errsz)) return false;
    CUdeviceptr p0 = g.ptr, p1 = s.ptr;
    void *params[3] = {&p0, &n, &p1};
    return rt_xf_launch(st, XF_FN_GRAD_SUMSQ, (unsigned)pl.gx, 1u, 256u, 1u, 0u, params, "XFORM_GRAD_SUMSQ",
                        errcode, errbuf, errsz);
}

static bool rt_xf_adamw(RtState *st, char **toks, int ntoks, char *errcode, char *errbuf, size_t errsz) {
    if (ntoks != 16) { XF_ERR("ERR_PARSE", "XFORM_ADAMW expects 13 args"); return false; }
    XF_PARSE_ARGS(5)
    XfArg s;
    if (!rt_xf_arg(st, toks[9], &s, errcode, errbuf, errsz)) return false;
    int64_t n = 0;
    double lr = 0, b1 = 0, b2 = 0, eps = 0, wd = 0, mn = 0;
    if (!rt_parse_i64(toks[8], &n) || n < 0 || !rt_xf_f64(toks[10], &lr) || !rt_xf_f64(toks[11], &b1) ||
        !rt_xf_f64(toks[12], &b2) || !rt_xf_f64(toks[13], &eps) || !rt_xf_f64(toks[14], &wd) ||
        !rt_xf_f64(toks[15], &mn) || !(lr >= 0.0) || !(b1 >= 0.0 && b1 < 1.0) || !(b2 >= 0.0 && b2 < 1.0) ||
        !(eps >= 0.0) || !(wd >= 0.0) || !(mn >= 0.0) ||
        !isfinite((float)(1.0 - lr * wd)) || !isfinite((float)eps) || !isfinite((float)mn)) {
        XF_ERR("ERR_PARSE", "XFORM_ADAMW: bad args"); return false;
    }
    XfPlan pl;
    memset(&pl, 0, sizeof(pl));
    pl.verb = 3; pl.p0 = n;
    for (int i = 0; i < 5; ++i) pl.args[i] = rt_xf_desc(&A[i]);
    pl.args[5] = rt_xf_desc(&s);
    if (!rt_xf_run_plan(st, &pl, xf_as_plan_opt, true, "XFORM_ADAMW", errcode, errbuf, errsz)) return false;
    float decay = (float)(1.0 - lr * wd), omb1 = (float)(1.0 - b1), fb2 = (float)b2, omb2 = (float)(1.0 - b2),
          feps = (float)eps, fmn = (float)mn;
    CUdeviceptr p0 = A[0].ptr, p1 = A[1].ptr, p2 = A[2].ptr, p3 = A[3].ptr, p4 = rt_xf_p(&A[4]), p5 = s.ptr;
    void *params[13] = {&p0, &p1, &p2, &p3, &p4, &n, &p5, &decay, &omb1, &fb2, &omb2, &feps, &fmn};
    return rt_xf_launch(st, XF_FN_ADAMW, (unsigned)pl.gx, 1u, 256u, 1u, 0u, params, "XFORM_ADAMW",
                        errcode, errbuf, errsz);
}

static bool rt_xf_cast(RtState *st, char **toks, int ntoks, char *errcode, char *errbuf, size_t errsz) {
    if (ntoks != 6) { XF_ERR("ERR_PARSE", "XFORM_CAST expects 3 args"); return false; }
    XfArg a, b;
    int64_t n = 0;
    if (!rt_xf_arg(st, toks[3], &a, errcode, errbuf, errsz) || !rt_xf_arg(st, toks[4], &b, errcode, errbuf, errsz))
        return false;
    if (!rt_parse_i64(toks[5], &n) || n < 0) { XF_ERR("ERR_PARSE", "XFORM_CAST: bad n"); return false; }
    XfPlan pl;
    memset(&pl, 0, sizeof(pl));
    pl.verb = 4; pl.p0 = n; pl.args[0] = rt_xf_desc(&a); pl.args[1] = rt_xf_desc(&b);
    if (!rt_xf_run_plan(st, &pl, xf_as_plan_opt, true, "XFORM_CAST", errcode, errbuf, errsz)) return false;
    int dt = (int)pl.dt;
    CUdeviceptr p0 = a.ptr, p1 = b.ptr;
    void *params[4] = {&p0, &p1, &n, &dt};
    return rt_xf_launch(st, XF_FN_CAST, (unsigned)pl.gx, 1u, 256u, 1u, 0u, params, "XFORM_CAST",
                        errcode, errbuf, errsz);
}

static bool rt_xf_argmax(RtState *st, char **toks, int ntoks, char *errcode, char *errbuf, size_t errsz) {
    if (ntoks != 10) { XF_ERR("ERR_PARSE", "XFORM_ARGMAX expects 7 args"); return false; }
    XfArg lg, ids, pos;
    if (!rt_xf_arg(st, toks[3], &lg, errcode, errbuf, errsz) || !rt_xf_arg(st, toks[4], &ids, errcode, errbuf, errsz) ||
        !rt_xf_arg(st, toks[8], &pos, errcode, errbuf, errsz)) return false;
    int N = 0, V = 0, ids_ld = 0, wr_off = 0;
    if (!rt_xf_int(toks[5], 1, XF_MAX_DIM, &N) || !rt_xf_int(toks[6], 1, XF_MAX_DIM, &V) ||
        !rt_xf_int(toks[7], 1, XF_MAX_DIM, &ids_ld) || !rt_xf_int(toks[9], -1000000000, 1000000000, &wr_off)) {
        XF_ERR("ERR_PARSE", "XFORM_ARGMAX: bad args"); return false;
    }
    XfPlan pl;
    memset(&pl, 0, sizeof(pl));
    pl.verb = 5; pl.p0 = N; pl.p1 = V; pl.p2 = ids_ld;
    pl.args[0] = rt_xf_desc(&lg); pl.args[1] = rt_xf_desc(&ids); pl.args[2] = rt_xf_desc(&pos);
    if (!rt_xf_run_plan(st, &pl, xf_as_plan_opt, true, "XFORM_ARGMAX", errcode, errbuf, errsz)) return false;
    int dt = (int)pl.dt, T = ids_ld;
    CUdeviceptr p0 = lg.ptr, p1 = ids.ptr, p2 = rt_xf_p(&pos);
    int sk = rt_sk_argmax(st, p0, lg.dt == DT_BF16, p1, ids.dt == DT_I64, N, V, ids_ld, p2, wr_off, T,
                          errcode, errbuf, errsz);
    if (sk != 0) return sk > 0;
    void *params[9] = {&p0, &p1, &N, &V, &ids_ld, &p2, &wr_off, &T, &dt};
    return rt_xf_launch(st, XF_FN_ARGMAX, (unsigned)pl.gx, 1u, 256u, 1u, 0u, params, "XFORM_ARGMAX",
                        errcode, errbuf, errsz);
}

static bool rt_xf_zero(RtState *st, char **toks, int ntoks, char *errcode, char *errbuf, size_t errsz) {
    if (ntoks != 5) { XF_ERR("ERR_PARSE", "XFORM_ZERO expects 2 args"); return false; }
    XfArg a;
    int64_t n = 0;
    if (!rt_xf_arg(st, toks[3], &a, errcode, errbuf, errsz)) return false;
    if (!rt_parse_i64(toks[4], &n) || n < 0) { XF_ERR("ERR_PARSE", "XFORM_ZERO: bad n"); return false; }
    XfPlan pl;
    memset(&pl, 0, sizeof(pl));
    pl.verb = 6; pl.p0 = n; pl.args[0] = rt_xf_desc(&a);
    if (!rt_xf_run_plan(st, &pl, xf_as_plan_opt, false, "XFORM_ZERO", errcode, errbuf, errsz)) return false;
    if (!rt_xf_memset0(st, &a, n, errcode, errbuf, errsz)) return false;
    if (!st->cu.is_capturing && a.slot) rt_emb_hist_reset_handle(st, rt_slot_handle(st, a.slot), false);
    return true;
}

static bool rt_xf_attn(RtState *st, bool bwd, char **toks, int ntoks, char *errcode, char *errbuf, size_t errsz) {
    int np = bwd ? 10 : 5, at = 3 + np;
    if (ntoks != at + 6) { XF_ERR("ERR_PARSE", "%s expects %d args", bwd ? "XFORM_ATTN_BWD" : "XFORM_ATTN_FWD", np + 6); return false; }
    XF_PARSE_ARGS(np)
    int B = 0, H = 0, S = 0, Dh = 0, causal = 0;
    double sc = 1.0;
    if (!rt_xf_int(toks[at], 1, XF_MAX_DIM, &B) || !rt_xf_int(toks[at + 1], 1, 65535, &H) ||
        !rt_xf_int(toks[at + 2], 1, XF_MAX_DIM, &S) || !rt_xf_int(toks[at + 3], 1, 4096, &Dh) ||
        !rt_xf_f64(toks[at + 4], &sc) || !isfinite((float)sc) || !rt_xf_int(toks[at + 5], 0, 1, &causal)) {
        XF_ERR("ERR_PARSE", "attn: bad B/H/S/Dh/scale/causal"); return false;
    }
    XfPlan pl;
    memset(&pl, 0, sizeof(pl));
    pl.verb = bwd ? 1 : 0; pl.p0 = B; pl.p1 = H; pl.p2 = S; pl.p3 = Dh;
    for (int i = 0; i < np; ++i) pl.args[i] = rt_xf_desc(&A[i]);
    if (!rt_xf_run_plan(st, &pl, xf_as_plan_attn, true, bwd ? "XFORM_ATTN_BWD" : "XFORM_ATTN_FWD",
                        errcode, errbuf, errsz)) return false;
    int dt = (int)pl.dt;
    float scale = (float)sc;
    CUdeviceptr p[10];
    for (int i = 0; i < np; ++i) p[i] = A[i].ptr;
    if (!bwd) {
        void *params[10] = {&p[0], &p[1], &p[2], &p[3], &p[4], &H, &S, &scale, &causal, &dt};
        return rt_xf_launch(st, XF_FN_ATTN_FWD, (unsigned)pl.gx, (unsigned)pl.gy, 256u, 1u, 0u, params,
                            "XFORM_ATTN_FWD", errcode, errbuf, errsz);
    }
    void *pq[14] = {&p[0], &p[1], &p[2], &p[3], &p[4], &p[5], &p[6], &p[7], &H, &S, &scale, &causal, &dt};
    if (!rt_xf_launch(st, XF_FN_ATTN_BWD_DQ, (unsigned)pl.gx, (unsigned)pl.gy, 256u, 1u, 0u, pq,
                      "XFORM_ATTN_BWD(dq)", errcode, errbuf, errsz)) return false;
    void *pk[13] = {&p[0], &p[1], &p[2], &p[4], &p[5], &p[6], &p[8], &p[9], &H, &S, &scale, &causal, &dt};
    bool ok = rt_xf_launch(st, XF_FN_ATTN_BWD_DKDV, (unsigned)pl.gx, (unsigned)pl.gy, 256u, 1u, 0u, pk,
                           "XFORM_ATTN_BWD(dkdv)", errcode, errbuf, errsz);
    return rt_xf_launch_after_write(st, ok, true);
}

static RtSlot rt_xf_gemm_slot(const XfArg *arg) {
    return (RtSlot){.dtype = arg->dt, .numel = arg->avail, .is_cuda = true, .dev_ptr = arg->ptr,
                    .nbytes = (size_t)arg->avail * rt_dtype_size(arg->dt)};
}

static bool rt_xf_cublas_default_math(RtState *st) {
    return st->cublas.cublasSetMathMode &&
           st->cublas.cublasSetMathMode(st->cublas.handle, CUBLAS_DEFAULT_MATH) == CUBLAS_STATUS_SUCCESS;
}

static bool rt_xf_cublas_restore_math(RtState *st, bool changed, char *errcode, char *errbuf, size_t errsz) {
    if (!changed || st->cublas.cublasSetMathMode(st->cublas.handle, CUBLAS_PEDANTIC_MATH) == CUBLAS_STATUS_SUCCESS)
        return true;
    st->poisoned = true;
    rt_cgraph_mark_failed(st);
    XF_ERR("ERR_CUDA", "failed to restore CUBLAS_PEDANTIC_MATH after XFORM GEMM");
    return false;
}

static bool rt_xf_gemm_packed(RtState *st, const XfArg *a, int64_t m, int64_t n, int64_t k, bool ta, bool tb,
                              bool force_ieee, char *errcode, char *errbuf, size_t errsz) {
    RtSlot x = rt_xf_gemm_slot(&a[0]), w = rt_xf_gemm_slot(&a[1]), y = rt_xf_gemm_slot(&a[2]);
    bool saved_tf32 = st->tf32;
    if (force_ieee && x.dtype == DT_F32) st->tf32 = false;
    bool changed = rt_xf_cublas_default_math(st);
    bool ok = rt_cublas_gemm(st, &x, &w, &y, m, n, k, ta, tb, errbuf, errsz);
    st->tf32 = saved_tf32;
    if (!rt_xf_cublas_restore_math(st, changed, errcode, errbuf, errsz)) return false;
    if (!ok) { if (errcode) snprintf(errcode, 64, "%s", "ERR_CUDA"); rt_cgraph_mark_failed(st); }
    return ok;
}

static bool rt_xf_gemv_verb(RtState *st, char **toks, int ntoks, char *errcode, char *errbuf, size_t errsz) {
    if (ntoks != 9) { XF_ERR("ERR_PARSE", "CUDA_BF16_GEMV expects x w y M N K"); return false; }
    XF_PARSE_ARGS(3)
    int m = 0, n = 0, k = 0;
    if (!rt_xf_int(toks[6], 1, 8, &m) || !rt_xf_int(toks[7], 1, INT_MAX, &n) || !rt_xf_int(toks[8], 1, INT_MAX, &k)) {
        XF_ERR("ERR_PARSE", "CUDA_BF16_GEMV: bad M/N/K"); return false;
    }
    XfPlan pl;
    memset(&pl, 0, sizeof(pl));
    pl.verb = 0; pl.p0 = m; pl.p1 = n; pl.p2 = k;
    for (int i = 0; i < 3; ++i) pl.args[i] = rt_xf_desc(&A[i]);
    if (!rt_xf_run_plan(st, &pl, xf_as_plan_gemm, false, "CUDA_BF16_GEMV", errcode, errbuf, errsz)) return false;
    int sk = m > 1 ? rt_sk_gemm(st, DT_BF16, DT_BF16, A[0].ptr, A[1].ptr, A[2].ptr, m, n, k, errcode, errbuf, errsz) : 0;
    if (sk != 0) return sk > 0;
    if (m > 1 && st->cublas.loaded) return rt_xf_gemm_packed(st, A, m, n, k, false, true, false, errcode, errbuf, errsz);
    return rt_xf_bf16_gemv(st, A, (unsigned)m, (unsigned)n, (unsigned)k, errcode, errbuf, errsz);
}

static bool rt_xf_gemm(RtState *st, char **toks, int ntoks, char *errcode, char *errbuf, size_t errsz) {
    bool force_ieee = (ntoks == 21 && strcmp(toks[20], "ieee") == 0);
    if (ntoks != 20 && !force_ieee) { XF_ERR("ERR_PARSE", "XFORM_GEMM expects 17 args (optional 'ieee')"); return false; }
    XF_PARSE_ARGS(3)
    int64_t v[12];
    for (int i = 0; i < 12; ++i)
        if (!rt_parse_i64(toks[6 + i], &v[i])) { XF_ERR("ERR_PARSE", "XFORM_GEMM: bad integer arg %d", i + 4); return false; }
    double alpha = 1.0, beta = 0.0;
    if (!rt_xf_f64(toks[18], &alpha) || !rt_xf_f64(toks[19], &beta) || !isfinite((float)alpha) || !isfinite((float)beta)) {
        XF_ERR("ERR_PARSE", "XFORM_GEMM: bad alpha/beta"); return false;
    }
    XfPlan pl;
    memset(&pl, 0, sizeof(pl));
    pl.verb = 1; pl.flags = (alpha == 1.0 ? 32 : 0) | (beta == 0.0 ? 64 : 0);
    for (int i = 0; i < 3; ++i) pl.args[i] = rt_xf_desc(&A[i]);
    pl.p0 = v[0]; pl.p1 = v[1]; pl.p2 = v[2]; pl.p3 = v[3]; pl.p4 = v[4]; pl.p5 = v[5];
    pl.p6 = v[6]; pl.p7 = v[7]; pl.p8 = v[8]; pl.p9 = v[9]; pl.p10 = v[10]; pl.p11 = v[11];
    if (!rt_xf_run_plan(st, &pl, xf_as_plan_gemm, false, "XFORM_GEMM", errcode, errbuf, errsz)) return false;
    int64_t batch = v[0], M = v[1], N = v[2], K = v[3];
    bool ta = v[4] != 0, tb = v[5] != 0, packed = pl.o6 != 0, bf16_decode = pl.o7 != 0;
    int64_t lda = pl.o0, ldb = pl.o1, ldc = pl.o2, sA = pl.o3, sB = pl.o4, sC = pl.o5;
    RtDtype dab = A[0].dt, dc = A[2].dt;
    int sk = 0;
    bool use_tf32 = st->tf32 && !force_ieee;
    if (batch == 1 && dab == DT_F32 && dc == DT_F32 && !ta && M <= 64 && !use_tf32)
        sk = rt_sk_gemm_f32(st, A[0].ptr, A[1].ptr, A[2].ptr, (int)M, (int)N, (int)K, tb, (int)lda, (int)ldb,
                            (int)ldc, (float)alpha, (float)beta, true, errcode, errbuf, errsz);
    bool is_blackwell_bf16 = (dab == DT_BF16 && dc == DT_BF16 && M >= 2 &&
                              st->sm_arch[0] == 's' && st->sm_arch[1] == 'm' && st->sm_arch[2] == '_' &&
                              strtoul(st->sm_arch + 3, NULL, 10) >= 100u);
    if (sk == 0 && packed && !ta && !is_blackwell_bf16) {
        if (tb && M <= 8)
            sk = rt_sk_gemm(st, dab, dc, A[0].ptr, A[1].ptr, A[2].ptr, (int)M, (int)N, (int)K, errcode, errbuf, errsz);
        else if (M > 8 && dab == dc && (tb || dab == DT_F32))
            sk = rt_sk_prefill(st, dab, A[0].ptr, A[1].ptr, A[2].ptr, (int)M, (int)N, (int)K, tb,
                               A[1].ptr == A[1].slot->dev_ptr ? (int)(A[1].slot - st->slots) : 0, errcode, errbuf, errsz);
    }
    if (sk != 0) return sk > 0;
    if (packed && bf16_decode && M == 1 && rt_cuda_ensure_xform_mod(st, NULL, NULL, 0))
        return rt_xf_bf16_gemv(st, A, (unsigned)M, (unsigned)N, (unsigned)K, errcode, errbuf, errsz);
    if (!st->cublas.loaded) { XF_ERR("ERR_NO_CUBLAS", "cuBLAS not initialized"); return false; }
    if (packed && dab == dc && (M > 8 || bf16_decode))
        return rt_xf_gemm_packed(st, A, M, N, K, ta, tb, force_ieee, errcode, errbuf, errsz);
    cublasOperation_t opB = tb ? CUBLAS_OP_T : CUBLAS_OP_N, opA = ta ? CUBLAS_OP_T : CUBLAS_OP_N;
    int m = (int)N, n = (int)M, k = (int)K;
    cublasStatus_t status;
    bool mm = rt_xf_cublas_default_math(st);
    float fa = (float)alpha, fb = (float)beta;
    if (dab == DT_F32) {
        const float *pA = (const float *)(uintptr_t)A[0].ptr, *pB = (const float *)(uintptr_t)A[1].ptr;
        float *pC = (float *)(uintptr_t)A[2].ptr;
        if (use_tf32 && !st->cu.is_mock && batch == 1 && st->cublas.cublasGemmEx)
            status = st->cublas.cublasGemmEx(st->cublas.handle, opB, opA, m, n, k, &fa, pB, CUDA_R_32F, (int)ldb,
                                             pA, CUDA_R_32F, (int)lda, &fb, pC, CUDA_R_32F, (int)ldc,
                                             CUBLAS_COMPUTE_32F_FAST_TF32, CUBLAS_GEMM_DEFAULT_TENSOR_OP);
        else if (use_tf32 && !st->cu.is_mock && batch > 1 && st->cublas.cublasGemmStridedBatchedEx)
            status = st->cublas.cublasGemmStridedBatchedEx(st->cublas.handle, opB, opA, m, n, k, &fa, pB, CUDA_R_32F,
                                                           (int)ldb, sB, pA, CUDA_R_32F, (int)lda, sA, &fb, pC,
                                                           CUDA_R_32F, (int)ldc, sC, (int)batch,
                                                           CUBLAS_COMPUTE_32F_FAST_TF32, CUBLAS_GEMM_DEFAULT_TENSOR_OP);
        else if (batch == 1)
            status = st->cublas.cublasSgemm_v2(st->cublas.handle, opB, opA, m, n, k, &fa, pB, (int)ldb, pA, (int)lda, &fb, pC, (int)ldc);
        else if (st->cublas.cublasSgemmStridedBatched)
            status = st->cublas.cublasSgemmStridedBatched(st->cublas.handle, opB, opA, m, n, k, &fa, pB, (int)ldb,
                                                          sB, pA, (int)lda, sA, &fb, pC, (int)ldc, sC, (int)batch);
        else status = (cublasStatus_t)15;
    } else {
        cudaDataType_t tab = dab == DT_F16 ? CUDA_R_16F : CUDA_R_16BF, tc = dc == DT_F32 ? CUDA_R_32F : tab;
        const void *pA = (const void *)(uintptr_t)A[0].ptr, *pB = (const void *)(uintptr_t)A[1].ptr;
        void *pC = (void *)(uintptr_t)A[2].ptr;
        if (batch == 1 && st->cublas.cublasGemmEx)
            status = st->cublas.cublasGemmEx(st->cublas.handle, opB, opA, m, n, k, &fa, pB, tab, (int)ldb, pA, tab,
                                             (int)lda, &fb, pC, tc, (int)ldc, CUBLAS_COMPUTE_32F, CUBLAS_GEMM_DEFAULT_TENSOR_OP);
        else if (st->cublas.cublasGemmStridedBatchedEx)
            status = st->cublas.cublasGemmStridedBatchedEx(st->cublas.handle, opB, opA, m, n, k, &fa, pB, tab,
                                                           (int)ldb, sB, pA, tab, (int)lda, sA, &fb, pC, tc,
                                                           (int)ldc, sC, (int)batch, CUBLAS_COMPUTE_32F, CUBLAS_GEMM_DEFAULT_TENSOR_OP);
        else status = (cublasStatus_t)15;
    }
    if (!rt_xf_cublas_restore_math(st, mm, errcode, errbuf, errsz)) return false;
    if (status != CUBLAS_STATUS_SUCCESS) {
        rt_cgraph_mark_failed(st);
        XF_ERR("ERR_CUDA", "XFORM_GEMM cuBLAS failed: status=%d", (int)status);
        return false;
    }
    st->cublas_calls++;
    return true;
}

static bool rt_xf_static_weights(RtState *st, char **toks, int ntoks, char *errcode, char *errbuf, size_t errsz) {
    if (ntoks != 4) { XF_ERR("ERR_PARSE", "XFORM_STATIC_WEIGHTS expects 1 arg (0 or 1)"); return false; }
    int flag = 0;
    if (!rt_xf_int(toks[3], 0, 1, &flag)) { XF_ERR("ERR_PARSE", "XFORM_STATIC_WEIGHTS: arg must be 0 or 1"); return false; }
    if (st->cu.is_capturing) { rt_cgraph_mark_failed(st); XF_ERR("ERR_INVALID_STATE", "XFORM_STATIC_WEIGHTS illegal during capture"); return false; }
    return rt_sk_set_static_weights(st, flag != 0, errcode, errbuf, errsz);
}

static bool rt_xf_gemm_swiglu(RtState *st, char **toks, int ntoks, char *errcode, char *errbuf, size_t errsz) {
    if (ntoks != 10) { XF_ERR("ERR_PARSE", "XFORM_GEMM_SWIGLU expects 7 args"); return false; }
    XF_PARSE_ARGS(4)
    int M = 0, F = 0, K = 0;
    if (!rt_xf_int(toks[7], 1, XF_MAX_DIM, &M) || !rt_xf_int(toks[8], 1, XF_MAX_DIM, &F) ||
        !rt_xf_int(toks[9], 1, XF_MAX_DIM, &K)) {
        XF_ERR("ERR_PARSE", "XFORM_GEMM_SWIGLU: bad M/F/K"); return false;
    }
    XfPlan pl;
    memset(&pl, 0, sizeof(pl));
    pl.verb = 2; pl.p0 = M; pl.p1 = F; pl.p2 = K;
    for (int i = 0; i < 4; ++i) pl.args[i] = rt_xf_desc(&A[i]);
    if (!rt_xf_run_plan(st, &pl, xf_as_plan_gemm, false, "XFORM_GEMM_SWIGLU", errcode, errbuf, errsz)) return false;
    if (A[0].dt == DT_BF16 && rt_sk_swiglu_arch_ok(st) && M >= 16 && M <= 128) {
        int sk = rt_sk_bf16_gemm_swiglu(st, A[0].ptr, A[1].ptr, A[2].ptr, M, F, K, errcode, errbuf, errsz);
        if (sk != 0) return sk > 0;
    }
    char sm[24], sf[24], sf2[24], sks[24], s_up[64];
    snprintf(sm, sizeof(sm), "%d", M); snprintf(sf, sizeof(sf), "%d", F);
    snprintf(sf2, sizeof(sf2), "%lld", (long long)pl.o0); snprintf(sks, sizeof(sks), "%d", K);
    int64_t ff_off = (int64_t)((A[3].ptr - A[3].slot->dev_ptr) / rt_dtype_size(A[3].dt));
    const char *fp = strchr(toks[6], '+');
    int flen = fp ? (int)(fp - toks[6]) : (int)strlen(toks[6]);
    snprintf(s_up, sizeof(s_up), "%.*s+%lld", flen, toks[6], (long long)(ff_off + F));
    char *gtoks[20] = {toks[0], toks[1], "XFORM_GEMM", toks[3], toks[4], toks[6],
                       "1", sm, sf2, sks, "0", "1", "-1", "-1", "-1", "-1", "-1", "-1", "1.0", "0.0"};
    if (!rt_xf_gemm(st, gtoks, 20, errcode, errbuf, errsz)) return false;
    char *stoks[9] = {toks[0], toks[1], "XFORM_SWIGLU_FWD", toks[6], s_up, toks[5], sm, sf, sf2};
    if (!rt_xf_swiglu_fwd(st, stoks, 9, errcode, errbuf, errsz)) {
        if (st->cu.is_capturing) rt_cgraph_mark_failed(st);
        return false;
    }
    return true;
}

static bool rt_xf_rope_qkv_bshd(RtState *st, char **toks, int ntoks, char *errcode, char *errbuf, size_t errsz) {
    if (ntoks != 15) { XF_ERR("ERR_PARSE", "XFORM_ROPE_QKV_BSHD expects 12 args"); return false; }
    XF_PARSE_ARGS(6)
    int S = 0, Hq = 0, Hkv = 0, Dh = 0, ld = 0, pos_off = 0;
    if (!rt_xf_int(toks[9], 1, XF_MAX_DIM, &S) || !rt_xf_int(toks[10], 1, XF_MAX_DIM, &Hq) ||
        !rt_xf_int(toks[11], 1, XF_MAX_DIM, &Hkv) || !rt_xf_int(toks[12], 2, 65536, &Dh) || (Dh & 1) ||
        !rt_xf_int(toks[13], 1, XF_MAX_DIM, &ld) || !rt_xf_int(toks[14], 0, 1000000000, &pos_off)) {
        XF_ERR("ERR_PARSE", "XFORM_ROPE_QKV_BSHD: bad args"); return false;
    }
    XfPlan pl;
    memset(&pl, 0, sizeof(pl));
    pl.verb = 3; pl.p0 = S; pl.p1 = Hq; pl.p2 = Hkv; pl.p3 = Dh; pl.p4 = ld; pl.p5 = pos_off;
    for (int i = 0; i < 6; ++i) pl.args[i] = rt_xf_desc(&A[i]);
    if (!rt_xf_run_plan(st, &pl, xf_as_plan_gemm, false, "XFORM_ROPE_QKV_BSHD", errcode, errbuf, errsz)) return false;
    int sk = rt_sk_rope_qkv_bshd(st, A[0].ptr, A[1].ptr, A[2].ptr, A[3].ptr, A[4].ptr, A[5].ptr,
                                 S, Hq, Hkv, Dh, ld, pos_off, A[0].dt == DT_BF16, errcode, errbuf, errsz);
    if (sk != 0) return sk > 0;
    int64_t qcols = pl.o0, kvcols = pl.o1, ein_q = pl.o2, ein_kv = pl.o3;
    if (A[0].avail < qcols + kvcols + ein_kv || A[0].avail < ein_q) {
        XF_ERR("ERR_INVALID_ARG", "XFORM_ROPE_QKV_BSHD: qkv buffer too small for K/V views"); return false;
    }
    if (!rt_cuda_ensure_xform_mod(st, errcode, errbuf, errsz)) return false;
    int64_t qoff = (int64_t)((A[0].ptr - A[0].slot->dev_ptr) / rt_dtype_size(A[0].dt));
    const char *qp = strchr(toks[3], '+');
    int qlen = qp ? (int)(qp - toks[3]) : (int)strlen(toks[3]);
    char s_kin[64], s_vin[64], s_qld[24], s_kvld[24];
    snprintf(s_kin, sizeof(s_kin), "%.*s+%lld", qlen, toks[3], (long long)(qoff + qcols));
    snprintf(s_vin, sizeof(s_vin), "%.*s+%lld", qlen, toks[3], (long long)(qoff + qcols + kvcols));
    snprintf(s_qld, sizeof(s_qld), "%lld", (long long)qcols);
    snprintf(s_kvld, sizeof(s_kvld), "%lld", (long long)kvcols);
    char *t1[22] = {toks[0], toks[1], "XFORM_ROPE_FWD", toks[3], "0", "0", toks[4], "0", "0",
                    toks[7], toks[8], "1", toks[9], toks[10], toks[12], "1", "0", toks[13], "0", s_qld, "0", toks[14]};
    if (!rt_xf_rope(st, false, t1, 22, errcode, errbuf, errsz)) return false;
    char *t2[22] = {toks[0], toks[1], "XFORM_ROPE_FWD", s_kin, s_vin, "0", toks[5], toks[6], "0",
                    toks[7], toks[8], "1", toks[9], toks[11], toks[12], "1", "0", toks[13], "0", s_kvld, "0", toks[14]};
    if (!rt_xf_rope(st, false, t2, 22, errcode, errbuf, errsz)) {
        if (st->cu.is_capturing) rt_cgraph_mark_failed(st);
        return false;
    }
    return true;
}

/* Dispatcher via xf_as_match_verb. Returns 1 = handled OK, -1 = handled with error, 0 = not XFORM. */
static int rt_cuda_xform_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                      char *payload, size_t payload_sz,
                                      char *errcode, char *errbuf, size_t errsz) {
    int64_t vid = verb ? xf_as_match_verb((const uint8_t *)verb, (int64_t)strlen(verb)) : 0;
    if (vid == 0) return 0;
    if (payload && payload_sz > 0) payload[0] = '\0';
    bool ok = false;
    switch (vid) {
        case 1: ok = rt_xf_gemv_verb(st, toks, ntoks, errcode, errbuf, errsz); break;
        case 2: ok = rt_xf_norm_fwd(st, 0, toks, ntoks, errcode, errbuf, errsz); break;
        case 3: ok = rt_xf_norm_fwd(st, 1, toks, ntoks, errcode, errbuf, errsz); break;
        case 4: ok = rt_xf_norm_fwd(st, 2, toks, ntoks, errcode, errbuf, errsz); break;
        case 5: ok = rt_xf_rmsnorm_bwd(st, toks, ntoks, errcode, errbuf, errsz); break;
        case 6: ok = rt_xf_softmax_fwd(st, toks, ntoks, errcode, errbuf, errsz); break;
        case 7: ok = rt_xf_softmax_bwd(st, toks, ntoks, errcode, errbuf, errsz); break;
        case 8: ok = rt_xf_xent(st, toks, ntoks, errcode, errbuf, errsz); break;
        case 9: ok = rt_xf_bias_act(st, false, toks, ntoks, errcode, errbuf, errsz); break;
        case 10: ok = rt_xf_bias_act(st, true, toks, ntoks, errcode, errbuf, errsz); break;
        case 11: ok = rt_xf_act_bwd(st, false, toks, ntoks, errcode, errbuf, errsz); break;
        case 12: ok = rt_xf_act_bwd(st, true, toks, ntoks, errcode, errbuf, errsz); break;
        case 13: ok = rt_xf_swiglu_fwd(st, toks, ntoks, errcode, errbuf, errsz); break;
        case 14: ok = rt_xf_swiglu_bwd(st, toks, ntoks, errcode, errbuf, errsz); break;
        case 15: ok = rt_xf_rope(st, false, toks, ntoks, errcode, errbuf, errsz); break;
        case 16: ok = rt_xf_rope(st, true, toks, ntoks, errcode, errbuf, errsz); break;
        case 17: ok = rt_xf_kv_append(st, toks, ntoks, errcode, errbuf, errsz); break;
        case 18: ok = rt_xf_decode_attn(st, toks, ntoks, errcode, errbuf, errsz); break;
        case 19: ok = rt_xf_embed_fwd(st, toks, ntoks, errcode, errbuf, errsz); break;
        case 20: ok = rt_xf_embed_bwd(st, toks, ntoks, errcode, errbuf, errsz); break;
        case 21: ok = rt_xf_pos(st, false, toks, ntoks, errcode, errbuf, errsz); break;
        case 22: ok = rt_xf_pos(st, true, toks, ntoks, errcode, errbuf, errsz); break;
        case 23: ok = rt_xf_opt_begin(st, toks, ntoks, errcode, errbuf, errsz); break;
        case 24: ok = rt_xf_grad_sumsq(st, toks, ntoks, errcode, errbuf, errsz); break;
        case 25: ok = rt_xf_adamw(st, toks, ntoks, errcode, errbuf, errsz); break;
        case 26: ok = rt_xf_cast(st, toks, ntoks, errcode, errbuf, errsz); break;
        case 27: ok = rt_xf_argmax(st, toks, ntoks, errcode, errbuf, errsz); break;
        case 28: ok = rt_xf_zero(st, toks, ntoks, errcode, errbuf, errsz); break;
        case 29: ok = rt_xf_gemm(st, toks, ntoks, errcode, errbuf, errsz); break;
        case 30: ok = rt_xf_gemm_swiglu(st, toks, ntoks, errcode, errbuf, errsz); break;
        case 31: ok = rt_xf_rope_qkv_bshd(st, toks, ntoks, errcode, errbuf, errsz); break;
        case 32: ok = rt_xf_static_weights(st, toks, ntoks, errcode, errbuf, errsz); break;
        case 33: ok = rt_xf_attn(st, false, toks, ntoks, errcode, errbuf, errsz); break;
        case 34: ok = rt_xf_attn(st, true, toks, ntoks, errcode, errbuf, errsz); break;
        default: return 0;
    }
    return ok ? 1 : -1;
}

#undef XF_PARSE_ARGS
#undef XF_ERR

#else /* Non-PTX CPU-only build: fail closed with ERR_NO_CUDA on all XFORM ops (zero helper stubs). */
static inline bool rt_xf_no_cuda(char *ec, char *eb, size_t es, const char *op) {
    if (ec) snprintf(ec, 64, "ERR_NO_CUDA");
    if (eb && es > 0) snprintf(eb, es, "%s requires generated PTX and W2D leaves", op ? op : "XFORM");
    return false;
}
static inline bool rt_cuda_ensure_xform_mod(RtState *st, char *ec, char *eb, size_t es) {
    (void)st; return rt_xf_no_cuda(ec, eb, es, "XFORM");
}
static inline bool rt_xf_arg(RtState *st, const char *t, XfArg *a, char *ec, char *eb, size_t es) {
    (void)st; (void)t; if (a) memset(a, 0, sizeof(*a)); return rt_xf_no_cuda(ec, eb, es, "XFORM");
}
static inline bool rt_xf_overlaps(const XfArg *a, int64_t na, const XfArg *b, int64_t nb) {
    (void)a; (void)na; (void)b; (void)nb; return true;
}
static inline bool rt_xf_need(const XfArg *a, bool r, int al, int64_t n, const char *nm, char *ec, char *eb, size_t es) {
    (void)a; (void)r; (void)al; (void)n; return rt_xf_no_cuda(ec, eb, es, nm);
}
static inline bool rt_xf_check_exact_alias(const char *v, const XfArg *o, int64_t n, const XfArg *i, int64_t ni, bool ex,
                                           char *ec, char *eb, size_t es) {
    (void)o; (void)n; (void)i; (void)ni; (void)ex; return rt_xf_no_cuda(ec, eb, es, v);
}
static inline bool rt_xf_check_disjoint(const char *v, const XfArg *const *o, const int64_t *no, int nout,
                                        const XfArg *const *i, const int64_t *ni, int nin, char *ec, char *eb, size_t es) {
    (void)o; (void)no; (void)nout; (void)i; (void)ni; (void)nin; return rt_xf_no_cuda(ec, eb, es, v);
}
static inline int rt_xf_bit(const XfArg *a, int bit) { (void)a; (void)bit; return 0; }
static inline CUdeviceptr rt_xf_p(const XfArg *a) { (void)a; return (CUdeviceptr)0; }
#if defined(__GNUC__) || defined(__clang__)
__attribute__((noinline, unused))
#endif
static bool rt_xf_int(const char *s, int lo, int hi, int *out) { (void)s; (void)lo; (void)hi; if (out) *out = 0; return false; }
static inline bool rt_xf_f64(const char *s, double *out) { (void)s; if (out) *out = 0.0; return false; }
static inline bool rt_xf_norm_geom(int D, int M, unsigned *tpr, unsigned *rpb) {
    (void)D; (void)M; if (tpr) *tpr = 0; if (rpb) *rpb = 0; return false;
}
static inline void rt_xf_ew_grid(RtState *st, int M, int N, unsigned *gx, unsigned *gy) {
    (void)st; (void)M; (void)N; if (gx) *gx = 0; if (gy) *gy = 0;
}
static inline bool rt_xf_launch(RtState *st, int fn, unsigned gx, unsigned gy, unsigned bx, unsigned by,
                                unsigned sm, void **p, const char *nm, char *ec, char *eb, size_t es) {
    (void)st; (void)fn; (void)gx; (void)gy; (void)bx; (void)by; (void)sm; (void)p;
    return rt_xf_no_cuda(ec, eb, es, nm);
}
static inline bool rt_xf_fast(RtState *st, CUdeviceptr p0, CUdeviceptr p1, CUdeviceptr p2, CUdeviceptr p3, CUdeviceptr p4,
                              unsigned a, unsigned b, unsigned c, float e, float s, unsigned m,
                              unsigned gx, unsigned gy, unsigned bx, const char *nm, char *ec, char *eb, size_t es) {
    (void)st; (void)p0; (void)p1; (void)p2; (void)p3; (void)p4; (void)a; (void)b; (void)c;
    (void)e; (void)s; (void)m; (void)gx; (void)gy; (void)bx; return rt_xf_no_cuda(ec, eb, es, nm);
}
static inline bool rt_xf_memset0(RtState *st, const XfArg *a, int64_t n, char *ec, char *eb, size_t es) {
    (void)st; (void)a; (void)n; return rt_xf_no_cuda(ec, eb, es, "XFORM_MEMSET");
}
static inline bool rt_xf_launch_after_write(RtState *st, bool ok, bool pw) { (void)st; (void)pw; return ok; }
static inline bool rt_xf_rmsnorm_bwd(RtState *st, char **t, int n, char *ec, char *eb, size_t es) {
    (void)st; (void)t; (void)n; return rt_xf_no_cuda(ec, eb, es, "XFORM_RMSNORM_BWD");
}
static inline bool rt_xf_swiglu_bwd(RtState *st, char **t, int n, char *ec, char *eb, size_t es) {
    (void)st; (void)t; (void)n; return rt_xf_no_cuda(ec, eb, es, "XFORM_SWIGLU_BWD");
}
static inline bool rt_xf_gemm_packed(RtState *st, const XfArg *a, int64_t m, int64_t n, int64_t k, bool ta, bool tb,
                                     bool fi, char *ec, char *eb, size_t es) {
    (void)st; (void)a; (void)m; (void)n; (void)k; (void)ta; (void)tb; (void)fi;
    return rt_xf_no_cuda(ec, eb, es, "XFORM_GEMM");
}
static inline bool rt_xf_gemm(RtState *st, char **t, int n, char *ec, char *eb, size_t es) {
    (void)st; (void)t; (void)n; return rt_xf_no_cuda(ec, eb, es, "XFORM_GEMM");
}
static inline int rt_cuda_xform_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                             char *payload, size_t payload_sz, char *ec, char *eb, size_t es) {
    (void)rt_sk_prefill; (void)rt_sk_set_static_weights; (void)rt_sk_bf16_gemm_swiglu;
    (void)rt_sk_rope_qkv_bshd; (void)rt_sk_gemm; (void)rt_sk_argmax;
    (void)st; (void)toks; (void)ntoks;
    if (!verb || (strncmp(verb, "XFORM_", 6) != 0 && strcmp(verb, "CUDA_BF16_GEMV") != 0)) return 0;
    if (payload && payload_sz > 0) payload[0] = '\0';
    return rt_xf_no_cuda(ec, eb, es, verb) ? 1 : -1;
}
#endif /* ALIEN_ML_HAVE_W2D_LEAVES */

#endif /* ALIEN_ML_RT_CUDA_XFORM_OPS_H */
