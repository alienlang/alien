#ifndef ALIEN_ML_RT_CUDA_XFORM_OPS_H
#define ALIEN_ML_RT_CUDA_XFORM_OPS_H

#ifndef ALIEN_ML_HAVE_W8E_IO_CKPT_LEAVES
#error "ext/ml/rt_cuda_xform_ops.h requires -DALIEN_ML_HAVE_W8E_IO_CKPT_LEAVES and rt_w8e_io_ckpt_leaves_{a,b,c}.o"
#endif

#include "rt_common.h"
#include <stddef.h>

/* -------------------------------------------------------------------------
 * Built-in PTX 7.0 Fused Transformer Kernel Pack (thin C11 CUDA launch shell)
 *
 * All pure-CPU token/verb/int parsing, direct RtSlot resolution/binding,
 * kernel-launch grid & parameter packing, GEMM backend routing, composite
 * sub-plan construction, shape/extent overflow guards, and tensor dtype/alias
 * validation live in freestanding Typed Alien-S (rt_cuda_xform_leaves.aln +
 * rt_w8e_io_ckpt_leaves_c.aln, compiled via build_fs_leaf_obj.aln).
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
 * and rt_w8e_io_ckpt_leaves_c.aln (w8e_xf_*)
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

typedef struct {
    uint64_t handle;
    int64_t eoff, slot;
} W8eXfArgRef;

typedef struct {
    int64_t tok_idx, kind;
} W8eXfFltRef;

typedef struct {
    int64_t vid, ntoks, n_args, n_floats, planner_id, ensure_mod;
    int64_t slot_idx[10];
    W8eXfArgRef refs[10];
    W8eXfFltRef flts[6];
    int64_t extra[6];
    XfPlan pl;
} W8eXfIo;

typedef struct {
    int64_t is_hot, fn_idx, gx, gy, bx, by, smem, n_params;
    uint64_t vals[24];
} W8eXfKernel;

typedef struct {
    int64_t action, pre_zero_idx, pre_zero_n, n_launches;
    W8eXfKernel k[2];
} W8eXfLaunch;

_Static_assert(sizeof(XfArgDesc) == 32 && offsetof(XfArgDesc, present) == 0 && offsetof(XfArgDesc, ptr) == 8 &&
               offsetof(XfArgDesc, avail) == 16 && offsetof(XfArgDesc, dt) == 24,
               "XfArgDesc layout mismatch");
_Static_assert(sizeof(XfPlan) == 584 && offsetof(XfPlan, verb) == 320 && offsetof(XfPlan, flags) == 336 &&
               offsetof(XfPlan, p0) == 344 && offsetof(XfPlan, p11) == 432 && offsetof(XfPlan, err_kind) == 440 &&
               offsetof(XfPlan, path) == 448 && offsetof(XfPlan, dt) == 456 && offsetof(XfPlan, gx) == 464 &&
               offsetof(XfPlan, gy) == 472 && offsetof(XfPlan, bx) == 480 && offsetof(XfPlan, by) == 488 &&
               offsetof(XfPlan, smem) == 496 && offsetof(XfPlan, o0) == 504 && offsetof(XfPlan, o9) == 576,
               "XfPlan layout mismatch");
_Static_assert(sizeof(W8eXfArgRef) == 24 && offsetof(W8eXfArgRef, handle) == 0 && offsetof(W8eXfArgRef, eoff) == 8 &&
               offsetof(W8eXfArgRef, slot) == 16 && sizeof(W8eXfFltRef) == 16 && offsetof(W8eXfFltRef, kind) == 8 &&
               sizeof(W8eXfIo) == 1096 && offsetof(W8eXfIo, vid) == 0 && offsetof(W8eXfIo, ntoks) == 8 &&
               offsetof(W8eXfIo, n_args) == 16 && offsetof(W8eXfIo, n_floats) == 24 &&
               offsetof(W8eXfIo, planner_id) == 32 && offsetof(W8eXfIo, ensure_mod) == 40 &&
               offsetof(W8eXfIo, slot_idx) == 48 && offsetof(W8eXfIo, refs) == 128 &&
               offsetof(W8eXfIo, flts) == 368 && offsetof(W8eXfIo, extra) == 464 && offsetof(W8eXfIo, pl) == 512,
               "W8eXfIo layout mismatch");
_Static_assert(sizeof(W8eXfKernel) == 256 && offsetof(W8eXfKernel, is_hot) == 0 && offsetof(W8eXfKernel, fn_idx) == 8 &&
               offsetof(W8eXfKernel, gx) == 16 && offsetof(W8eXfKernel, gy) == 24 && offsetof(W8eXfKernel, bx) == 32 &&
               offsetof(W8eXfKernel, by) == 40 && offsetof(W8eXfKernel, smem) == 48 &&
               offsetof(W8eXfKernel, n_params) == 56 && offsetof(W8eXfKernel, vals) == 64 &&
               sizeof(W8eXfLaunch) == 544 && offsetof(W8eXfLaunch, action) == 0 &&
               offsetof(W8eXfLaunch, pre_zero_idx) == 8 && offsetof(W8eXfLaunch, pre_zero_n) == 16 &&
               offsetof(W8eXfLaunch, n_launches) == 24 && offsetof(W8eXfLaunch, k) == 32,
               "W8eXfLaunch layout mismatch");
_Static_assert(sizeof(RtSlot) == 224 && RT_MAX_SLOTS == 32768 && RT_HANDLE_SLOT_BITS == 15 &&
               offsetof(RtSlot, in_use) == 0 && offsetof(RtSlot, gen) == 8 && offsetof(RtSlot, dtype) == 20 &&
               offsetof(RtSlot, numel) == 24 && offsetof(RtSlot, is_cuda) == 48 &&
               offsetof(RtSlot, is_optim_state) == 56 && offsetof(RtSlot, dev_ptr) == 104 &&
               offsetof(RtSlot, last_use_epoch) == 160,
               "RtSlot ABI mismatch for w8e_xf_bind_slots");
_Static_assert(DT_F32 == 0 && DT_F64 == 1 && DT_I32 == 2 && DT_U32 == 3 && DT_I64 == 4 && DT_U64 == 5 &&
               DT_BOOL == 6 && DT_F16 == 7 && DT_BF16 == 8 && DT_U8 == 9,
               "RtDtype enum pin for W8E xform leaves");
_Static_assert(XF_FAST_GEMV_VEC == 0 && XF_FAST_GEMV_SCALAR == 1 && XF_FAST_GEMV_MMA == 2 &&
               XF_FAST_NORM_F32 == 3 && XF_FAST_NORM_BF16 == 4 && XF_FAST_SWIGLU == 5 &&
               XF_FAST_GEMV_MMA_VEC == 6,
               "XF_FAST_* enum constants mismatch");
_Static_assert(CUBLAS_OP_N == 0 && CUBLAS_OP_T == 1 && CUDA_R_32F == 0 && CUDA_R_16F == 2 && CUDA_R_16BF == 14,
               "cuBLAS enum constants mismatch");

#if defined(ALIEN_ML_HAVE_GENERATED_PTX) && !defined(ALIEN_ML_HAVE_W2D_LEAVES)
#error "rt_cuda_xform_ops.h requires -DALIEN_ML_HAVE_W2D_LEAVES and rt_cuda_xform_leaves.o when built with generated PTX"
#endif

#define XF_MAX_DIM (1 << 30)
_Static_assert(XF_MAX_DIM == (1 << 30), "XF_MAX_DIM constant pin for W8E xform leaves");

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
_Static_assert(XF_FN_NORM_FWD == 0 && XF_FN_RMSNORM_BWD == 1 && XF_FN_SOFTMAX_FWD == 2 &&
               XF_FN_SOFTMAX_BWD == 3 && XF_FN_XENT == 4 && XF_FN_BIAS_ACT == 5 && XF_FN_ACT_BWD == 6 &&
               XF_FN_SWIGLU_FWD == 7 && XF_FN_SWIGLU_BWD == 8 && XF_FN_ROPE == 9 && XF_FN_KV_APPEND == 10 &&
               XF_FN_DECODE_ATTN == 11 && XF_FN_EMBED_FWD == 12 && XF_FN_EMBED_BWD == 13 &&
               XF_FN_POS_ADVANCE == 14 && XF_FN_OPT_BEGIN == 15 && XF_FN_GRAD_SUMSQ == 16 && XF_FN_ADAMW == 17 &&
               XF_FN_CAST == 18 && XF_FN_ARGMAX == 19 && XF_FN_ATTN_FWD == 20 && XF_FN_ATTN_BWD_DQ == 21 &&
               XF_FN_ATTN_BWD_DKDV == 22 && XF_FN_FAST == 23 && XF_FN_ROPE_BF16_V8 == 24 && XF_FN_COUNT == 25,
               "XF_FN_* enum pin for w8e_xf_build_launch");

extern int64_t w8e_xf_parse_verb(const uint8_t *flat, int64_t flen, const uint8_t *spans, int64_t slen,
                                 uint8_t *io, int64_t ilen);
extern int64_t w8e_xf_bind_slots(uint8_t *st_slots, int64_t slen, uint8_t *io, int64_t ilen, int64_t comp_epoch);
extern int64_t w8e_xf_build_launch(const uint8_t *io, int64_t ilen, const uint8_t *fb, int64_t flen,
                                   uint8_t *out, int64_t olen);
extern int64_t w8e_xf_gemm_route(const uint8_t *pl, int64_t plen, const uint8_t *sm_arch, int64_t slen,
                                 int64_t flags, uint8_t *out, int64_t olen);
extern int64_t w8e_xf_composite_subplans(int64_t kind, const uint8_t *pl, int64_t plen, uint8_t *out, int64_t olen);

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
_Static_assert(XF_HOT_ROPE == 0 && XF_HOT_SWIGLU_BWD == 1 && XF_HOT_SWIGLU_FWD == 2 &&
               XF_HOT_RMS_DX == 3 && XF_HOT_RMS_DW == 4 && XF_HOT_NORM_FWD == 5 &&
               XF_HOT_NORM_FWD_V8 == 6 && XF_HOT_RMS_DX_V8 == 7 && XF_HOT_RMS_DW_V8 == 8 && XF_HOT_COUNT == 9,
               "XF_HOT_* enum pin for w8e_xf_build_launch");
typedef char rt_xf_hot_fn_table_fits[(XF_HOT_COUNT <= 9) ? 1 : -1];
static const char *const RT_XF_HOT_NAMES[XF_HOT_COUNT] = {
    "alien_xf_rope_v4", "alien_xf_swiglu_bwd_v4", "alien_xf_swiglu_fwd_v4", "alien_xf_rmsnorm_dx_v4",
    "alien_xf_rmsnorm_dw_v4", "alien_xf_norm_fwd_v4",
    "alien_xf_norm_fwd_v8", "alien_xf_rmsnorm_dx_v8", "alien_xf_rmsnorm_dw_v8"
};

#if defined(__GNUC__) || defined(__clang__)
__attribute__((format(printf, 5, 6)))
#endif
static bool rt_xf_errf(char *errcode, char *errbuf, size_t errsz, const char *code, const char *fmt, ...) {
    if (errcode) snprintf(errcode, 64, "%s", code);
    if (errbuf && errsz > 0) {
        va_list ap;
        va_start(ap, fmt);
        vsnprintf(errbuf, errsz, fmt, ap);
        va_end(ap);
    }
    return false;
}
#define XF_ERR(code, ...) rt_xf_errf(errcode, errbuf, errsz, (code), __VA_ARGS__)

static bool rt_cuda_ensure_xform_mod(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.xform_mod) return true;
    if (!st->is_cuda || !st->cu.loaded) return XF_ERR("ERR_NO_CUDA", "CUDA not initialized");
    if (st->cu.xform_sm_count < 0)
        return XF_ERR("ERR_CUDA", "XFORM PTX unavailable (cached CUDA error %d)", -st->cu.xform_sm_count);
    if (st->cu.is_capturing) {
        rt_cgraph_mark_failed(st);
        return XF_ERR("ERR_INVALID_ARG", "XFORM kernels not loaded yet: run any XFORM verb once before CGRAPH_BEGIN");
    }
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    return XF_ERR("ERR_NO_CUDA", "XFORM built without generated PTX overlay");
#else
    CUmodule mod = NULL;
    CUresult r = st->cu.cuModuleLoadDataEx(&mod, RT_CUDA_XFORM_PTX, 0, NULL, NULL);
    if (r != CUDA_SUCCESS || !mod) {
        if (xf_as_ptx_perm_unavail((int64_t)r)) st->cu.xform_sm_count = -r;
        return XF_ERR("ERR_CUDA", "cuModuleLoadDataEx(xform) failed: %d", r);
    }
    for (int i = 0; i < XF_FN_COUNT; ++i) {
        if (st->cu.cuModuleGetFunction(&st->cu.xform_fn[i], mod, RT_XF_FN_NAMES[i]) != CUDA_SUCCESS) {
            st->cu.cuModuleUnload(mod);
            return XF_ERR("ERR_CUDA", "cuModuleGetFunction(%s) failed", RT_XF_FN_NAMES[i]);
        }
    }
    for (int i = 0; i < XF_HOT_COUNT; ++i) {
        if (st->cu.cuModuleGetFunction(&st->cu.xform_hot_fn[i], mod, RT_XF_HOT_NAMES[i]) != CUDA_SUCCESS) {
            memset(st->cu.xform_hot_fn, 0, sizeof(st->cu.xform_hot_fn));
            st->cu.cuModuleUnload(mod);
            return XF_ERR("ERR_CUDA", "cuModuleGetFunction(%s) failed", RT_XF_HOT_NAMES[i]);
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
 * Thin C11 helpers shared across sibling CUDA headers (delegating to xf_as_* / w8e_xf_*)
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
    if (!a->present) {
        if (!required) return true;
        return XF_ERR("ERR_INVALID_ARG", "%s: missing required tensor", name);
    }
    if (!((int)xf_as_dtmask((int64_t)a->dt) & allowed))
        return XF_ERR("ERR_DTYPE", "%s: unsupported dtype %d", name, (int)a->dt);
    if (need < 0 || a->avail < need)
        return XF_ERR("ERR_INVALID_ARG", "%s: needs %" PRId64 ", has %" PRId64, name, need, a->avail);
    return true;
}

static bool rt_xf_check_exact_alias(const char *verb, const XfArg *out, int64_t n,
                                    const XfArg *in, int64_t ni, bool exact_allowed,
                                    char *errcode, char *errbuf, size_t errsz) {
    if (!rt_xf_overlaps(out, n, in, ni) ||
        (exact_allowed && out->ptr == in->ptr && n == ni && rt_dtype_size(out->dt) == rt_dtype_size(in->dt)))
        return true;
    return XF_ERR("ERR_INVALID_ARG", "%s: incompatible output/input overlap", verb);
}

static bool rt_xf_check_disjoint(const char *verb, const XfArg *const *outs, const int64_t *no, int nouts,
                                 const XfArg *const *ins, const int64_t *ni, int nins,
                                 char *errcode, char *errbuf, size_t errsz) {
    for (int i = 0; i < nouts; ++i) {
        for (int j = i + 1; j < nouts; ++j)
            if (rt_xf_overlaps(outs[i], no[i], outs[j], no[j]))
                return XF_ERR("ERR_INVALID_ARG", "%s: output overlap", verb);
        for (int j = 0; j < nins; ++j)
            if (rt_xf_overlaps(outs[i], no[i], ins[j], ni[j]))
                return XF_ERR("ERR_INVALID_ARG", "%s: output/input overlap", verb);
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
    if (rc != 0)
        return XF_ERR(rc == 2 ? "ERR_DTYPE" : rc == 3 ? "ERR_PARSE" : "ERR_INVALID_ARG",
                      "%s: validation failed (rc=%lld)", verb, (long long)rc);
    if (ensure_mod) {
        if (!rt_cuda_ensure_xform_mod(st, errcode, errbuf, errsz)) return false;
        if (st->cu.xform_sm_count != pl->sm_count) {
            pl->sm_count = st->cu.xform_sm_count;
            (void)fn((uint8_t *)pl, (int64_t)sizeof(*pl));
        }
    }
    return true;
}

static bool rt_xf_launch_fn(RtState *st, CUfunction fn, unsigned gx, unsigned gy, unsigned bx, unsigned by,
                            unsigned smem, void **params, const char *name, char *errcode, char *errbuf, size_t errsz) {
    if (!fn) {
        rt_cgraph_mark_failed(st);
        XF_ERR("ERR_CUDA", "%s: kernel not loaded", name);
        return false;
    }
    if (gx == 0 || gy == 0) return true;
    CUresult r = st->cu.cuLaunchKernel(fn, gx, gy, 1u, bx, by, 1u, smem, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) { rt_cgraph_mark_failed(st); XF_ERR("ERR_CUDA", "%s launch failed: %d", name, r); return false; }
    st->cuda_launches++;
    return true;
}

static bool rt_xf_launch(RtState *st, int fn, unsigned gx, unsigned gy, unsigned bx, unsigned by,
                         unsigned smem, void **params, const char *name,
                         char *errcode, char *errbuf, size_t errsz) {
    return rt_xf_launch_fn(st, st->cu.xform_fn[fn], gx, gy, bx, by, smem, params, name, errcode, errbuf, errsz);
}

static bool rt_xf_launch_hot(RtState *st, int hot, unsigned gx, unsigned gy, unsigned bx, unsigned by,
                             void **params, const char *verb, char *errcode, char *errbuf, size_t errsz) {
    CUfunction fn = (st->cu.xform_mod && hot >= 0 && hot < XF_HOT_COUNT) ? st->cu.xform_hot_fn[hot] : NULL;
    return rt_xf_launch_fn(st, fn, gx, gy, bx, by, 0u, params, verb, errcode, errbuf, errsz);
}

static bool rt_xf_fast(RtState *st, CUdeviceptr p0, CUdeviceptr p1, CUdeviceptr p2, CUdeviceptr p3, CUdeviceptr p4,
                       unsigned a, unsigned b, unsigned c, float eps, float scale, unsigned mode,
                       unsigned gx, unsigned gy, unsigned bx, const char *name,
                       char *errcode, char *errbuf, size_t errsz) {
    if (!rt_cuda_ensure_xform_mod(st, errcode, errbuf, errsz)) return false;
    void *params[] = {&p0, &p1, &p2, &p3, &p4, &a, &b, &c, &eps, &scale, &mode};
    return rt_xf_launch(st, XF_FN_FAST, gx, gy, bx, 1u, 0u, params, name, errcode, errbuf, errsz);
}

static bool rt_xf_bf16_gemv_desc(RtState *st, const XfArgDesc *a, unsigned m, unsigned n, unsigned k,
                                 char *errcode, char *errbuf, size_t errsz) {
    int64_t out[3] = {0, 0, 0};
    (void)xf_as_plan_bf16_gemv(a[0].ptr | a[1].ptr, m, n, k, (uint8_t *)out, 24);
    return rt_xf_fast(st, (CUdeviceptr)a[0].ptr, (CUdeviceptr)a[1].ptr, (CUdeviceptr)a[2].ptr, 0, 0, n, k, m,
                      0.0f, 0.0f, (unsigned)out[0], (unsigned)out[1], (unsigned)out[2], 128u, "CUDA_BF16_GEMV",
                      errcode, errbuf, errsz);
}

static bool rt_xf_memset0_desc(RtState *st, const XfArgDesc *a, int64_t n, char *errcode, char *errbuf, size_t errsz) {
    if (!a->present || n <= 0) return true;
    size_t es = rt_dtype_size((RtDtype)a->dt);
    CUresult r;
    if (es == 4 && st->cu.cuMemsetD32Async) r = st->cu.cuMemsetD32Async((CUdeviceptr)a->ptr, 0u, (size_t)n, st->cu.stream);
    else if (es == 2 && st->cu.cuMemsetD16Async) r = st->cu.cuMemsetD16Async((CUdeviceptr)a->ptr, 0u, (size_t)n, st->cu.stream);
    else if (st->cu.cuMemsetD8Async) r = st->cu.cuMemsetD8Async((CUdeviceptr)a->ptr, 0u, (size_t)n * es, st->cu.stream);
    else { rt_cgraph_mark_failed(st); XF_ERR("ERR_CUDA", "async memset unavailable"); return false; }
    if (r != CUDA_SUCCESS) { rt_cgraph_mark_failed(st); XF_ERR("ERR_CUDA", "async memset failed: %d", r); return false; }
    return true;
}

static bool rt_xf_memset0(RtState *st, const XfArg *a, int64_t n, char *errcode, char *errbuf, size_t errsz) {
    XfArgDesc d = rt_xf_desc(a);
    return rt_xf_memset0_desc(st, &d, n, errcode, errbuf, errsz);
}

static bool rt_xf_launch_after_write(RtState *st, bool ok, bool prior_write) {
    if (!ok && prior_write) {
        if (st->cu.is_capturing) rt_cgraph_mark_failed(st);
        else st->poisoned = true;
    }
    return ok;
}

static bool rt_fp4_rmsnorm_wide_bf16(RtState *st, CUdeviceptr px, CUdeviceptr pr, CUdeviceptr pw,
                                     CUdeviceptr pxs, CUdeviceptr py, int M, int D, float eps,
                                     char *errcode, char *errbuf, size_t errsz);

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

/* -------------------------------------------------------------------------
 * Unified Alien-S-driven XFORM executor (all 34 verbs via w8e_xf_* + xf_as_*)
 * ------------------------------------------------------------------------- */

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

static bool rt_xf_gemm_packed_desc(RtState *st, const XfArgDesc *a, int64_t m, int64_t n, int64_t k, bool ta, bool tb,
                                   bool force_ieee, char *errcode, char *errbuf, size_t errsz) {
    RtSlot sl[3];
    for (int i = 0; i < 3; ++i)
        sl[i] = (RtSlot){.dtype = (RtDtype)a[i].dt, .numel = a[i].avail, .is_cuda = true,
                         .dev_ptr = (CUdeviceptr)a[i].ptr,
                         .nbytes = (size_t)a[i].avail * rt_dtype_size((RtDtype)a[i].dt)};
    bool saved_tf32 = st->tf32;
    if (force_ieee && sl[0].dtype == DT_F32) st->tf32 = false;
    bool changed = rt_xf_cublas_default_math(st);
    bool ok = rt_cublas_gemm(st, &sl[0], &sl[1], &sl[2], m, n, k, ta, tb, errbuf, errsz);
    st->tf32 = saved_tf32;
    if (!rt_xf_cublas_restore_math(st, changed, errcode, errbuf, errsz)) return false;
    if (!ok) {
        if (errcode) snprintf(errcode, 64, "%s", "ERR_CUDA");
        rt_cgraph_mark_failed(st);
    }
    return ok;
}

/* External signature retained for m20_rt_cpu_selftest_ffi_test / m20_rt_cpu_ws_cabi_test. */
static inline bool rt_xf_gemm_packed(RtState *st, const XfArg *a, int64_t m, int64_t n, int64_t k, bool ta, bool tb,
                                     bool force_ieee, char *errcode, char *errbuf, size_t errsz) {
    XfArgDesc d[3] = {rt_xf_desc(&a[0]), rt_xf_desc(&a[1]), rt_xf_desc(&a[2])};
    return rt_xf_gemm_packed_desc(st, d, m, n, k, ta, tb, force_ieee, errcode, errbuf, errsz);
}

static bool rt_xf_exec_gemm_plan(RtState *st, XfPlan *pl, float fa, float fb, bool force_ieee, int b_slot_idx,
                                 char *errcode, char *errbuf, size_t errsz) {
    if (!rt_xf_run_plan(st, pl, xf_as_plan_gemm, false, "XFORM_GEMM", errcode, errbuf, errsz)) return false;
    int64_t rflags = (st->tf32 ? 1 : 0) | (force_ieee ? 2 : 0) | (st->cu.is_mock ? 4 : 0) |
                     (st->cublas.loaded ? 8 : 0) | (st->cublas.cublasGemmEx ? 16 : 0) |
                     (st->cublas.cublasGemmStridedBatchedEx ? 32 : 0) |
                     (st->cublas.cublasSgemmStridedBatched ? 64 : 0);
    int64_t rt[8] = {0};
    if (w8e_xf_gemm_route((const uint8_t *)pl, (int64_t)sizeof(*pl),
                          (const uint8_t *)st->sm_arch, (int64_t)strlen(st->sm_arch), rflags, (uint8_t *)rt, 64) != 0)
        return XF_ERR("ERR_INVALID_ARG", "XFORM_GEMM: route planning failed");
    int64_t batch = pl->p0, M = pl->p1, N = pl->p2, K = pl->p3;
    bool ta = pl->p4 != 0, tb = pl->p5 != 0;
    int64_t lda = pl->o0, ldb = pl->o1, ldc = pl->o2, sA = pl->o3, sB = pl->o4, sC = pl->o5;
    CUdeviceptr pa = (CUdeviceptr)pl->args[0].ptr, pb = (CUdeviceptr)pl->args[1].ptr, pc = (CUdeviceptr)pl->args[2].ptr;
    RtDtype dab = (RtDtype)pl->args[0].dt, dc = (RtDtype)pl->args[2].dt;
    int sk = 0;
    if (rt[0] & 1)
        sk = rt_sk_gemm_f32(st, pa, pb, pc, (int)M, (int)N, (int)K, tb, (int)lda, (int)ldb, (int)ldc, fa, fb, true,
                            errcode, errbuf, errsz);
    if (sk == 0 && (rt[0] & 2))
        sk = rt_sk_gemm(st, dab, dc, pa, pb, pc, (int)M, (int)N, (int)K, errcode, errbuf, errsz);
    else if (sk == 0 && (rt[0] & 4))
        sk = rt_sk_prefill(st, dab, pa, pb, pc, (int)M, (int)N, (int)K, tb, b_slot_idx, errcode, errbuf, errsz);
    if (sk != 0) return sk > 0;
    if (rt[1] && rt_cuda_ensure_xform_mod(st, NULL, NULL, 0))
        return rt_xf_bf16_gemv_desc(st, pl->args, (unsigned)M, (unsigned)N, (unsigned)K, errcode, errbuf, errsz);
    if (!st->cublas.loaded) { XF_ERR("ERR_NO_CUBLAS", "cuBLAS not initialized"); return false; }
    if (rt[2]) return rt_xf_gemm_packed_desc(st, pl->args, M, N, K, ta, tb, force_ieee, errcode, errbuf, errsz);
    cublasOperation_t opB = (cublasOperation_t)rt[4], opA = (cublasOperation_t)rt[5];
    cudaDataType_t tab = (cudaDataType_t)rt[6], tc = (cudaDataType_t)rt[7];
    int m = (int)N, n = (int)M, k = (int)K;
    bool mm = rt_xf_cublas_default_math(st);
    cublasStatus_t status = (cublasStatus_t)15;
    const void *vpA = (const void *)(uintptr_t)pa, *vpB = (const void *)(uintptr_t)pb;
    void *vpC = (void *)(uintptr_t)pc;
    if (rt[3] == 1 || rt[3] == 5)
        status = st->cublas.cublasGemmEx(st->cublas.handle, opB, opA, m, n, k, &fa, vpB, tab, (int)ldb,
                                         vpA, tab, (int)lda, &fb, vpC, tc, (int)ldc,
                                         rt[3] == 1 ? CUBLAS_COMPUTE_32F_FAST_TF32 : CUBLAS_COMPUTE_32F,
                                         CUBLAS_GEMM_DEFAULT_TENSOR_OP);
    else if (rt[3] == 2 || rt[3] == 6)
        status = st->cublas.cublasGemmStridedBatchedEx(st->cublas.handle, opB, opA, m, n, k, &fa, vpB, tab,
                                                       (int)ldb, sB, vpA, tab, (int)lda, sA, &fb, vpC, tc,
                                                       (int)ldc, sC, (int)batch,
                                                       rt[3] == 2 ? CUBLAS_COMPUTE_32F_FAST_TF32 : CUBLAS_COMPUTE_32F,
                                                       CUBLAS_GEMM_DEFAULT_TENSOR_OP);
    else if (rt[3] == 3)
        status = st->cublas.cublasSgemm_v2(st->cublas.handle, opB, opA, m, n, k, &fa, (const float *)vpB, (int)ldb,
                                           (const float *)vpA, (int)lda, &fb, (float *)vpC, (int)ldc);
    else if (rt[3] == 4)
        status = st->cublas.cublasSgemmStridedBatched(st->cublas.handle, opB, opA, m, n, k, &fa, (const float *)vpB,
                                                      (int)ldb, sB, (const float *)vpA, (int)lda, sA, &fb,
                                                      (float *)vpC, (int)ldc, sC, (int)batch);
    if (!rt_xf_cublas_restore_math(st, mm, errcode, errbuf, errsz)) return false;
    if (status != CUBLAS_STATUS_SUCCESS) {
        rt_cgraph_mark_failed(st);
        XF_ERR("ERR_CUDA", "XFORM_GEMM cuBLAS failed: status=%d", (int)status);
        return false;
    }
    st->cublas_calls++;
    return true;
}

static bool rt_xf_exec_planned(RtState *st, W8eXfIo *io, const uint64_t *fb, const char *verb,
                               char *errcode, char *errbuf, size_t errsz) {
    W8eXfLaunch L;
    if (w8e_xf_build_launch((const uint8_t *)io, (int64_t)sizeof(*io), (const uint8_t *)fb, 64,
                            (uint8_t *)&L, (int64_t)sizeof(L)) != 0) {
        XF_ERR("ERR_INVALID_ARG", "%s: launch build failed", verb);
        return false;
    }
    if (L.action == 1 || L.action == 2) {
        float feps = 0.0f;
        uint32_t u = (uint32_t)fb[0];
        memcpy(&feps, &u, 4);
        CUdeviceptr px = (CUdeviceptr)io->pl.args[0].ptr, pr = (CUdeviceptr)io->pl.args[1].ptr,
                    pw = (CUdeviceptr)io->pl.args[3].ptr, pxs = (CUdeviceptr)io->pl.args[5].ptr,
                    py = (CUdeviceptr)io->pl.args[6].ptr;
        if (L.action == 1)
            return rt_fp4_rmsnorm_wide_bf16(st, px, pr, pw, pxs, py, (int)io->pl.p1, (int)io->pl.p2, feps,
                                            errcode, errbuf, errsz);
        if (io->pl.args[0].dt == DT_BF16) {
            bool cap_fail = false;
            int hrc = rt_hopper_soc_res_rmsnorm_bf16(st, px, pr, pw, pxs, py, (int)io->pl.p1, (int)io->pl.p2, feps,
                                                     rt_cuda_capture_state(st) != 0, &cap_fail, errcode, errbuf, errsz);
            if (cap_fail) rt_cgraph_mark_failed(st);
            if (hrc != 0) return hrc > 0;
        }
        return rt_xf_fast(st, px, pr, pw, py, pxs, (unsigned)io->pl.o0, 0, 0, feps, 1.0f / (float)io->pl.p2,
                          (unsigned)io->pl.o1, (unsigned)io->pl.gx, 1u, (unsigned)io->pl.bx, "CUDA_RMS_NORM_RESIDUAL",
                          errcode, errbuf, errsz);
    }
    if (L.action == 3)
        return rt_xf_fast(st, (CUdeviceptr)io->pl.args[0].ptr, (CUdeviceptr)io->pl.args[1].ptr,
                          (CUdeviceptr)io->pl.args[2].ptr, 0, 0, (unsigned)io->pl.o0, (unsigned)io->pl.o1,
                          (unsigned)io->pl.o2, 0.0f, 0.0f, XF_FAST_SWIGLU, (unsigned)io->pl.gx, 1u, 128u,
                          "CUDA_BF16_GATE_UP_SWIGLU", errcode, errbuf, errsz);
    if (L.action == 4) {
        if (!st->cu.cuMemsetD32Async ||
            st->cu.cuMemsetD32Async((CUdeviceptr)io->pl.args[0].ptr, (unsigned int)io->extra[0], 1, st->cu.stream) != CUDA_SUCCESS) {
            rt_cgraph_mark_failed(st);
            XF_ERR("ERR_CUDA", "XFORM_POS_SET memset failed");
            return false;
        }
        return true;
    }
    if (L.action == 5) {
        if (!rt_xf_memset0_desc(st, &io->pl.args[0], L.pre_zero_n, errcode, errbuf, errsz)) return false;
        if (!st->cu.is_capturing && io->slot_idx[0] > 0)
            rt_emb_hist_reset_handle(st, rt_slot_handle(st, &st->slots[io->slot_idx[0]]), false);
        return true;
    }
    if (L.action == 6) {
        int sk = rt_sk_argmax(st, (CUdeviceptr)io->pl.args[0].ptr, io->pl.args[0].dt == DT_BF16,
                              (CUdeviceptr)io->pl.args[1].ptr, io->pl.args[1].dt == DT_I64,
                              (int)io->pl.p0, (int)io->pl.p1, (int)io->pl.p2,
                              io->pl.args[2].present ? (CUdeviceptr)io->pl.args[2].ptr : 0,
                              (int)io->extra[0], (int)io->pl.p2, errcode, errbuf, errsz);
        if (sk != 0) return sk > 0;
    }
    if (!io->ensure_mod) {
        if (!rt_cuda_ensure_xform_mod(st, errcode, errbuf, errsz)) return false;
        if (io->vid == 13 && io->pl.path == 0 && st->cu.xform_sm_count != io->pl.sm_count) {
            io->pl.sm_count = st->cu.xform_sm_count;
            if (xf_as_plan_swiglu((uint8_t *)&io->pl, (int64_t)sizeof(io->pl)) != 0 ||
                w8e_xf_build_launch((const uint8_t *)io, (int64_t)sizeof(*io), (const uint8_t *)fb, 64,
                                    (uint8_t *)&L, (int64_t)sizeof(L)) != 0)
                return XF_ERR("ERR_INVALID_ARG", "%s: swiglu replan failed", verb);
        }
    }
    CUfunction det_fn = NULL;
    if (L.action == 7 && st->deterministic && !rt_xf_det_embed_fn(st, &det_fn, errcode, errbuf, errsz)) return false;
    bool prior_write = L.pre_zero_idx >= 0;
    if (prior_write && !rt_xf_memset0_desc(st, &io->pl.args[L.pre_zero_idx], L.pre_zero_n, errcode, errbuf, errsz))
        return false;
    for (int i = 0; i < L.n_launches; ++i) {
        W8eXfKernel *K = &L.k[i];
        void *params[24];
        for (int j = 0; j < K->n_params && j < 24; ++j) params[j] = &K->vals[j];
        bool ok;
        if (L.action == 7 && det_fn) {
            ok = true;
            if (io->pl.o1 > 0) {
                CUresult r = st->cu.cuLaunchKernel(det_fn, (unsigned)K->gx, (unsigned)io->pl.o1, 1u,
                                                   128u, 1u, 1u, 0u, st->cu.stream, params, NULL);
                if (r != CUDA_SUCCESS) {
                    rt_cgraph_mark_failed(st);
                    XF_ERR("ERR_CUDA", "XFORM_EMBED_BWD (deterministic) launch failed: %d", (int)r);
                    ok = false;
                } else {
                    st->cuda_launches++;
                    st->cu.xform_det_launches++;
                }
            }
        } else if (K->is_hot) {
            ok = rt_xf_launch_hot(st, (int)K->fn_idx, (unsigned)K->gx, (unsigned)K->gy,
                                  (unsigned)K->bx, (unsigned)K->by, params, verb, errcode, errbuf, errsz);
        } else {
            ok = rt_xf_launch(st, (int)K->fn_idx, (unsigned)K->gx, (unsigned)K->gy,
                              (unsigned)K->bx, (unsigned)K->by, (unsigned)K->smem, params, verb, errcode, errbuf, errsz);
        }
        if (!ok) return rt_xf_launch_after_write(st, false, prior_write);
        prior_write = true;
    }
    return true;
}

static bool rt_xf_dispatch_vid(RtState *st, int64_t vid, const char *verb, char **toks, int ntoks,
                               char *errcode, char *errbuf, size_t errsz) {
    static int64_t (*const PLANNERS[10])(uint8_t *, int64_t) = {
        NULL, xf_as_plan_norm_fwd, xf_as_plan_rms_bwd, xf_as_plan_elem, xf_as_plan_swiglu,
        xf_as_plan_rope, xf_as_plan_seq, xf_as_plan_opt, xf_as_plan_attn, xf_as_plan_gemm
    };
    if (ntoks < 4 || ntoks > 24) return XF_ERR("ERR_PARSE", "%s: bad arg count", verb);
    uint8_t fbuf[1536]; uint32_t spans[48]; size_t total = 0; fbuf[0] = 0; spans[0] = 0;
    for (int i = 0; i < ntoks; ++i) {
        size_t sl = toks[i] ? strlen(toks[i]) : 0;
        if (sl > (size_t)INT32_MAX - total) return XF_ERR("ERR_PARSE", "%s: args too long", verb);
        spans[2 * i] = (uint32_t)total; spans[2 * i + 1] = (uint32_t)sl; total += sl;
    }
    uint8_t *flat = total <= sizeof(fbuf) ? fbuf : (uint8_t *)malloc(total);
    if (!flat) return XF_ERR("ERR_OOM", "%s: args alloc failed", verb);
    for (int i = 0; i < ntoks; ++i) if (spans[2 * i + 1]) memcpy(flat + spans[2 * i], toks[i], spans[2 * i + 1]);
    W8eXfIo io; io.vid = vid; io.ntoks = ntoks;
    int64_t prc = w8e_xf_parse_verb(flat, total, (const uint8_t *)spans, ntoks * 8, (uint8_t *)&io, sizeof(io));
    if (flat != fbuf) free(flat);
    if (prc == -1) return XF_ERR("ERR_PARSE", "%s: bad arguments", verb);
    int64_t keep_n = 0;
    const char *bad_tok = NULL;
    for (int64_t i = 0; i < io.n_args; ++i) {
        const char *t = toks[io.refs[i].handle];
        uint64_t ho[2] = {0, 0};
        int64_t arc = xf_as_parse_arg_tok((const uint8_t *)t, (int64_t)strlen(t), (uint8_t *)ho, 16);
        if (arc < 0) { bad_tok = t; break; }
        if (arc > 0) io.refs[keep_n++] = (W8eXfArgRef){ho[0], (int64_t)ho[1], io.refs[i].slot};
    }
    io.n_args = keep_n;
    if (vid == 32) {
        if (st->cu.is_capturing) {
            rt_cgraph_mark_failed(st);
            return XF_ERR("ERR_INVALID_STATE", "XFORM_STATIC_WEIGHTS illegal during capture");
        }
        return rt_sk_set_static_weights(st, io.extra[0] != 0, errcode, errbuf, errsz);
    }
    int64_t brc = w8e_xf_bind_slots((uint8_t *)st->slots, (int64_t)sizeof(st->slots),
                                    (uint8_t *)&io, (int64_t)sizeof(io), (int64_t)st->comp_epoch);
    if (brc != 0) return XF_ERR("ERR_INVALID_ARG", "%s: invalid CUDA slot or offset (rc=%lld)", verb, (long long)brc);
    if (bad_tok) return XF_ERR("ERR_PARSE", "bad tensor token '%s'", bad_tok);
    if (prc != 0) return XF_ERR("ERR_PARSE", "%s: bad arguments", verb);
    double fvals[6] = {0};
    uint64_t fb[8] = {0};
    for (int i = 0; i < io.n_floats; ++i) {
        double v = 0.0;
        int64_t k = io.flts[i].kind;
        if (!rt_xf_f64(toks[io.flts[i].tok_idx], &v) || (k >= 1 && !(v >= 0.0)) || (k == 3 && !(v < 1.0)))
            return XF_ERR("ERR_PARSE", "%s: bad float arg", verb);
        if ((k == 0 || k == 2) && !isfinite((float)v))
            return XF_ERR((vid >= 2 && vid <= 4) ? "ERR_INVALID_ARG" : "ERR_PARSE", "%s: float out of f32 range", verb);
        fvals[i] = v;
        if (vid == 23) {
            memcpy(&fb[i], &v, 8);
        } else {
            float fv = (float)v;
            uint32_t u = 0;
            memcpy(&u, &fv, 4);
            fb[i] = u;
        }
    }
    if (vid == 25) {
        float av[6] = {(float)(1.0 - fvals[0] * fvals[4]), (float)(1.0 - fvals[1]), (float)fvals[2],
                       (float)(1.0 - fvals[2]), (float)fvals[3], (float)fvals[5]};
        if (!isfinite(av[0])) return XF_ERR("ERR_PARSE", "XFORM_ADAMW: bad decay");
        for (int i = 0; i < 6; ++i) {
            uint32_t u = 0;
            memcpy(&u, &av[i], 4);
            fb[i] = u;
        }
    }
    if (vid == 29) {
        io.pl.flags = (fvals[0] == 1.0 ? 32 : 0) | (fvals[1] == 0.0 ? 64 : 0);
        int bslot = (io.refs[1].eoff == 0) ? (int)io.slot_idx[1] : 0;
        return rt_xf_exec_gemm_plan(st, &io.pl, (float)fvals[0], (float)fvals[1], io.extra[0] != 0, bslot,
                                    errcode, errbuf, errsz);
    }
    if (!rt_xf_run_plan(st, &io.pl, PLANNERS[io.planner_id], io.ensure_mod != 0, verb, errcode, errbuf, errsz))
        return false;
    if (vid == 1) {
        int m = (int)io.pl.p0, n = (int)io.pl.p1, k = (int)io.pl.p2;
        int sk = m > 1 ? rt_sk_gemm(st, DT_BF16, DT_BF16, (CUdeviceptr)io.pl.args[0].ptr,
                                    (CUdeviceptr)io.pl.args[1].ptr, (CUdeviceptr)io.pl.args[2].ptr,
                                    m, n, k, errcode, errbuf, errsz) : 0;
        if (sk != 0) return sk > 0;
        if (m > 1 && st->cublas.loaded)
            return rt_xf_gemm_packed_desc(st, io.pl.args, m, n, k, false, true, false, errcode, errbuf, errsz);
        return rt_xf_bf16_gemv_desc(st, io.pl.args, (unsigned)m, (unsigned)n, (unsigned)k, errcode, errbuf, errsz);
    }
    if (vid == 30 || vid == 31) {
        if (vid == 30 && io.pl.args[0].dt == DT_BF16 && rt_sk_swiglu_arch_ok(st) &&
            io.pl.p0 >= 16 && io.pl.p0 <= 128) {
            int sk = rt_sk_bf16_gemm_swiglu(st, (CUdeviceptr)io.pl.args[0].ptr, (CUdeviceptr)io.pl.args[1].ptr,
                                            (CUdeviceptr)io.pl.args[2].ptr, (int)io.pl.p0, (int)io.pl.p1,
                                            (int)io.pl.p2, errcode, errbuf, errsz);
            if (sk != 0) return sk > 0;
        } else if (vid == 31) {
            int sk = rt_sk_rope_qkv_bshd(st, (CUdeviceptr)io.pl.args[0].ptr, (CUdeviceptr)io.pl.args[1].ptr,
                                         (CUdeviceptr)io.pl.args[2].ptr, (CUdeviceptr)io.pl.args[3].ptr,
                                         (CUdeviceptr)io.pl.args[4].ptr, (CUdeviceptr)io.pl.args[5].ptr,
                                         (int)io.pl.p0, (int)io.pl.p1, (int)io.pl.p2, (int)io.pl.p3,
                                         (int)io.pl.p4, (int)io.pl.p5, io.pl.args[0].dt == DT_BF16,
                                         errcode, errbuf, errsz);
            if (sk != 0) return sk > 0;
        }
        XfPlan sub[2];
        if (w8e_xf_composite_subplans(vid == 31 ? 1 : 0, (const uint8_t *)&io.pl, (int64_t)sizeof(io.pl),
                                      (uint8_t *)sub, (int64_t)sizeof(sub)) != 0) {
            XF_ERR("ERR_INVALID_ARG", "%s: composite sub-plan failed", verb);
            return false;
        }
        if (vid == 30) {
            int bslot = (io.refs[1].eoff == 0) ? (int)io.slot_idx[1] : 0;
            if (!rt_xf_exec_gemm_plan(st, &sub[0], 1.0f, 0.0f, false, bslot, errcode, errbuf, errsz)) return false;
        } else if (!rt_cuda_ensure_xform_mod(st, errcode, errbuf, errsz)) return false;
        for (int s = (vid == 30 ? 1 : 0); s < 2; ++s) {
            W8eXfIo cio = {.vid = vid == 30 ? 13 : 15, .ensure_mod = vid == 31 ? 1 : 0, .pl = sub[s]};
            if (!rt_xf_run_plan(st, &cio.pl, vid == 30 ? xf_as_plan_swiglu : xf_as_plan_rope,
                                cio.ensure_mod != 0, verb, errcode, errbuf, errsz) ||
                !rt_xf_exec_planned(st, &cio, fb, verb, errcode, errbuf, errsz)) {
                if ((vid == 30 || s > 0) && st->cu.is_capturing) rt_cgraph_mark_failed(st);
                return false;
            }
        }
        return true;
    }
    return rt_xf_exec_planned(st, &io, fb, verb, errcode, errbuf, errsz);
}

/* External callers (rt_cuda_optim.h, m15_quant_dist_ffi_test) invoke NORM_FWD / RMSNORM_BWD / SWIGLU_BWD directly. */
static inline bool rt_xf_norm_fwd(RtState *st, int kind, char **toks, int ntoks, char *errcode, char *errbuf, size_t errsz) {
    static const char *const VN[3] = {"XFORM_RMSNORM_FWD", "XFORM_RES_RMSNORM_FWD", "XFORM_LAYERNORM_FWD"};
    if (kind < 0 || kind > 2) return XF_ERR("ERR_INVALID_ARG", "XFORM_NORM_FWD: invalid kind");
    return rt_xf_dispatch_vid(st, 2 + kind, VN[kind], toks, ntoks, errcode, errbuf, errsz);
}
static bool rt_xf_rmsnorm_bwd(RtState *st, char **toks, int ntoks, char *errcode, char *errbuf, size_t errsz) {
    return rt_xf_dispatch_vid(st, 5, "XFORM_RMSNORM_BWD", toks, ntoks, errcode, errbuf, errsz);
}
static bool rt_xf_swiglu_bwd(RtState *st, char **toks, int ntoks, char *errcode, char *errbuf, size_t errsz) {
    return rt_xf_dispatch_vid(st, 14, "XFORM_SWIGLU_BWD", toks, ntoks, errcode, errbuf, errsz);
}

/* Dispatcher via xf_as_match_verb. Returns 1 = handled OK, -1 = handled with error, 0 = not XFORM. */
static int rt_cuda_xform_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                      char *payload, size_t payload_sz,
                                      char *errcode, char *errbuf, size_t errsz) {
    int64_t vid = verb ? xf_as_match_verb((const uint8_t *)verb, (int64_t)strlen(verb)) : 0;
    if (vid == 0) return 0;
    if (payload && payload_sz > 0) payload[0] = '\0';
    return rt_xf_dispatch_vid(st, vid, verb, toks, ntoks, errcode, errbuf, errsz) ? 1 : -1;
}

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
static inline bool rt_xf_norm_fwd(RtState *st, int kind, char **t, int n, char *ec, char *eb, size_t es) {
    (void)st; (void)kind; (void)t; (void)n; return rt_xf_no_cuda(ec, eb, es, "XFORM_NORM_FWD");
}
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
