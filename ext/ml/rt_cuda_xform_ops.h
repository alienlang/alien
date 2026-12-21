#ifndef ALIEN_ML_RT_CUDA_XFORM_OPS_H
#define ALIEN_ML_RT_CUDA_XFORM_OPS_H

#include "rt_common.h"

/* -------------------------------------------------------------------------
 * Built-in PTX 7.0 Fused Transformer Kernel Pack (sm_80 / sm_90, 0 spills)
 *
 * Every verb is stream-ordered on st->cu.stream, allocation-free and CUDA-Graph capturable
 * (warm up once before CGRAPH_BEGIN so the module is loaded outside capture).
 * Float tensors may be f32 or bf16 independently (math is f32); index tensors i32 or i64.
 * Pointer tokens are "<handle>" or "<handle>+<element offset>"; "0" means absent (optional).
 * Every access is bounds-checked against the slot; int shape arguments are capped at 2^30.
 * Exact elementwise aliases are supported, for example SOFTMAX y=x, XENT dlogits=logits,
 * BIAS_ACT y=x, CAST dst=src, and ROPE out_g=in_g with matching layout and stride.
 * Shifted writes and aliases with shared inputs (such as biases and optimizer state) are rejected.
 * XFORM_GEMM requires an output view disjoint from both input views.
 *
 *   XFORM_RMSNORM_FWD x w y inv_rms M D eps
 *   XFORM_RESIDUAL_RMSNORM_FWD x r rbias w xsum y inv_rms M D eps
 *       s = x + r + rbias[col]; xsum = s; y = s * rsqrt(mean(s^2) + eps) * w; inv_rms[row]
 *   XFORM_LAYERNORM_FWD x r rbias w b xsum y M D eps          (mean-centred, + b)
 *   XFORM_RMSNORM_BWD dy x w inv_rms dres dx dx2 dw M D accum_dw
 *       dx = inv*(w*dy - xh*mean(w*dy*xh)) + dres (dx2 = copy in a 2nd dtype); dw (+)= sum dy*xh
 *   XFORM_SOFTMAX_FWD x y R C scale causal Sq kv_len kv_add  (online max+sum, warp per row)
 *       valid j < L (L = C or *kv_len + kv_add); causal: j <= row % Sq + L - Sq
 *       NaN in the support propagates; a +Inf maximum retains the existing
 *       IEEE NaN result from +Inf - +Inf (not an extended one-hot definition).
 *   XFORM_SOFTMAX_BWD y dy dx R C scale                       dx = scale*y*(dy - sum(dy*y))
 *   XFORM_XENT_FWD_BWD logits targets loss dlogits N V ignore_index grad_scale
 *       one kernel: online log-sum-exp, loss[0] = mean NLL over non-ignored rows,
 *       dlogits = grad_scale*(softmax - onehot)/n_valid (0 on ignored rows; may alias logits)
 *   XFORM_BIAS_ACT x bias res y M N act     y = act(x + bias) + res; act 0 id,1 gelu,2 gelu-tanh,3 silu,4 relu
 *   XFORM_GELU_FWD x bias y M N approx      XFORM_GELU_BWD x bias dy dx dbias M N approx accum
 *   XFORM_ACT_BWD x bias dy dx dbias M N act accum
 *   XFORM_SWIGLU_FWD gate up y M F ld_in    y = silu(gate)*up (gate/up rows strided by ld_in)
 *   XFORM_SWIGLU_BWD gate up dy dgate dup M F ld_in ld_out
 *   XFORM_ROPE_FWD|BWD in0 in1 in2 out0 out1 out2 cos sin B S H Dh n_rot in_layout in_ld
 *                      out_layout out_ld pos_ptr pos_off
 *       NeoX RoPE fused with head-layout permutes (0 = BSHD token-major w/ stride ld, 1 = BHSD);
 *       up to 3 groups (q,k,v), groups < n_rot rotate; pos = s + pos_off + *pos_ptr
 *   XFORM_KV_APPEND qkv bias q_out kcache vcache cos sin pos_ptr B S H Hkv Dh max_seq ld rope
 *       in-place KV-cache append at GPU-resident position (+ fused qkv bias, RoPE, GQA)
 *   XFORM_DECODE_ATTN q kcache vcache out pos_ptr B S H Hkv Dh max_seq scale
 *       fused causal attention over the cache for decode (S = 1) and prefill (S > 1)
 *   XFORM_ATTN_FWD q k v o lse B H S Dh scale causal
 *   XFORM_ATTN_BWD q k v o do lse dsum dq dk dv B H S Dh scale causal
 *       fused flash-style training attention (head_dim 32): q/k/v/dq/dk/dv BHSD, o/do token-major
 *       [B,S,H*Dh] (no permute kernels), lse/dsum f32 [B*H*S]; replaces 2 BMM + softmax + permute (fwd)
 *       and 4 BMM + softmax_bwd + permute (bwd)
 *   XFORM_EMBED_FWD table ids pos_table out N D S ids_ld pos_ptr [V P]
 *   XFORM_EMBED_BWD dout ids dtable N D S ids_ld accum [V]
 *       V / P = table rows (omitted or 0: rows left in the slot after the offset); under SET_DETERMINISTIC 1
 *       EMBED_BWD sums every dtable element in ascending token order (no atomics: bit-identical run to run)
 *   XFORM_POS_ADVANCE pos inc | XFORM_POS_SET pos value     GPU-resident decode position
 *   XFORM_OPT_BEGIN state lr b1 b2 | XFORM_GRAD_SUMSQ grad n state
 *   XFORM_ADAMW param grad m v shadow n state lr b1 b2 eps wd max_norm
 *       graph-safe AdamW (PyTorch foreach order) + clip_grad_norm + optional bf16 shadow copy
 *   XFORM_CAST src dst n | XFORM_ZERO dst n | XFORM_ARGMAX logits ids N V ids_ld pos_ptr wr_off
 *   XFORM_GEMM A B C batch M N K ta tb lda ldb ldc sA sB sC alpha beta
 *       row-major GEMM with offsets, strides and alpha/beta: matching f32/f16/bf16 or bf16 -> f32
 *   CUDA_BF16_GEMV x w y M N K             packed x[M,K] @ w[N,K]^T, M <= 8
 *       Single-row PTX, or shared cuBLAS for multiple rows when available.
 *   CUDA_RMS_NORM_RESIDUAL x r rbias w xsum y inv_rms M D eps   alias of XFORM_RESIDUAL_RMSNORM_FWD
 *   CUDA_BF16_GATE_UP_SWIGLU gate up y M F ld_in                alias of XFORM_SWIGLU_FWD
 *
 * Pure-Alien PTX overlay (rt_cuda_xform_ops_ptx.h) is emitted at build time by
 * ext/ml/kernels/emit_ml_ptx.aln from ext/ml/kernels/emit_xform_ops*.aln
 * (PTX 7.0, sm_80+; 0 .local, 0 spills, 0 bytes stack frame on sm_80/sm_90a/sm_100a/sm_103a).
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
 * Module loading
 * ------------------------------------------------------------------------- */

enum {
    XF_FN_NORM_FWD = 0,
    XF_FN_RMSNORM_BWD,
    XF_FN_SOFTMAX_FWD,
    XF_FN_SOFTMAX_BWD,
    XF_FN_XENT,
    XF_FN_BIAS_ACT,
    XF_FN_ACT_BWD,
    XF_FN_SWIGLU_FWD,
    XF_FN_SWIGLU_BWD,
    XF_FN_ROPE,
    XF_FN_KV_APPEND,
    XF_FN_DECODE_ATTN,
    XF_FN_EMBED_FWD,
    XF_FN_EMBED_BWD,
    XF_FN_POS_ADVANCE,
    XF_FN_OPT_BEGIN,
    XF_FN_GRAD_SUMSQ,
    XF_FN_ADAMW,
    XF_FN_CAST,
    XF_FN_ARGMAX,
    XF_FN_ATTN_FWD,
    XF_FN_ATTN_BWD_DQ,
    XF_FN_ATTN_BWD_DKDV,
    XF_FN_FAST,
    XF_FN_ROPE_BF16_V8,
    XF_FN_COUNT
};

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

/* Vectorized training kernels of XF_HOT_PTX stored per-session in st->cu.xform_hot_fn. */
enum { XF_HOT_ROPE, XF_HOT_SWIGLU_BWD, XF_HOT_SWIGLU_FWD, XF_HOT_RMS_DX, XF_HOT_RMS_DW, XF_HOT_NORM_FWD,
       XF_HOT_NORM_FWD_V8, XF_HOT_RMS_DX_V8, XF_HOT_RMS_DW_V8, XF_HOT_COUNT };
typedef char rt_xf_hot_fn_table_fits[(XF_HOT_COUNT <= 9) ? 1 : -1];
static const char *const RT_XF_HOT_NAMES[XF_HOT_COUNT] = {
    "alien_xf_rope_v4", "alien_xf_swiglu_bwd_v4", "alien_xf_swiglu_fwd_v4", "alien_xf_rmsnorm_dx_v4",
    "alien_xf_rmsnorm_dw_v4", "alien_xf_norm_fwd_v4",
    "alien_xf_norm_fwd_v8", "alien_xf_rmsnorm_dx_v8", "alien_xf_rmsnorm_dw_v8"};

/* Upper bound for every int shape argument: kernels use 32-bit counters advanced by grid strides,
 * so dims stay <= 2^30 to keep `i + stride` from wrapping (element counts are int64). */
#define XF_MAX_DIM (1 << 30)

#define XF_ERR(code, ...)                                                   \
    do {                                                                    \
        if (errcode) snprintf(errcode, 64, "%s", (code));                   \
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, __VA_ARGS__);      \
    } while (0)

#ifdef ALIEN_ML_HAVE_GENERATED_PTX
/* Only permanent module/JIT incompatibilities suppress future load attempts. */
static bool rt_xf_ptx_permanently_unavailable(CUresult r) {
    enum { NO_BINARY_FOR_GPU = 209, INVALID_PTX = 218, JIT_NOT_FOUND = 221,
           UNSUPPORTED_PTX_VERSION = 222, JIT_DISABLED = 223 };
    return r == NO_BINARY_FOR_GPU || r == INVALID_PTX || r == JIT_NOT_FOUND ||
           r == UNSUPPORTED_PTX_VERSION || r == JIT_DISABLED;
}
#endif

static bool rt_cuda_ensure_xform_mod(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.xform_mod) return true;
    if (!st->is_cuda || !st->cu.loaded) {
        XF_ERR("ERR_NO_CUDA", "CUDA not initialized");
        return false;
    }
    /* This field is otherwise zero before loading and positive after loading. */
    if (st->cu.xform_sm_count < 0) {
        XF_ERR("ERR_CUDA", "XFORM PTX unavailable (cached CUDA error %d)", -st->cu.xform_sm_count);
        return false;
    }
    if (st->cu.is_capturing) {
        /* cuModuleLoadDataEx is not legal inside THREAD_LOCAL stream capture. */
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
        if (rt_xf_ptx_permanently_unavailable(r)) st->cu.xform_sm_count = -r;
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
    /* 16 == CU_DEVICE_ATTRIBUTE_MULTIPROCESSOR_COUNT */
    if (!st->cu.cuDeviceGetAttribute || st->cu.cuDeviceGetAttribute(&sms, 16, st->cu.dev) != CUDA_SUCCESS ||
        sms <= 0) {
        sms = 108;
    }
    st->cu.xform_sm_count = sms;
    st->cu.xform_mod = mod;
    return true;
#endif
}

/* -------------------------------------------------------------------------
 * Argument parsing: pointer tokens are "<handle>" or "<handle>+<elem_offset>"; "0" = absent.
 * ------------------------------------------------------------------------- */

typedef struct {
    bool present;
    RtSlot *slot;
    CUdeviceptr ptr;
    int64_t avail; /* elements from ptr to the end of the slot */
    RtDtype dt;
} XfArg;

enum { XF_F32 = 1, XF_BF16 = 2, XF_I32 = 4, XF_I64 = 8, XF_F16 = 16,
       XF_FLOAT = XF_F32 | XF_BF16, XF_IDX = XF_I32 | XF_I64 };

static bool rt_xf_arg(RtState *st, const char *tok, XfArg *a, char *errcode, char *errbuf, size_t errsz) {
    memset(a, 0, sizeof(*a));
    if (!tok || strcmp(tok, "0") == 0) return true;
    char hbuf[32];
    const char *plus = strchr(tok, '+');
    size_t hl = plus ? (size_t)(plus - tok) : strlen(tok);
    if (hl == 0 || hl >= sizeof(hbuf)) {
        XF_ERR("ERR_PARSE", "bad tensor token '%s'", tok);
        return false;
    }
    memcpy(hbuf, tok, hl);
    hbuf[hl] = '\0';
    uint64_t h = 0;
    int64_t off = 0;
    if (!rt_parse_u64(hbuf, &h) || (plus && (!rt_parse_i64(plus + 1, &off) || off < 0))) {
        XF_ERR("ERR_PARSE", "bad tensor token '%s'", tok);
        return false;
    }
    RtSlot *s = rt_lookup_handle(st, h);
    if (!s || !s->is_cuda || !s->dev_ptr) {
        XF_ERR("ERR_INVALID_ARG", "tensor '%s' is not a live CUDA slot", tok);
        return false;
    }
    if (off > s->numel) {
        XF_ERR("ERR_INVALID_ARG", "offset %" PRId64 " beyond slot numel %" PRId64, off, s->numel);
        return false;
    }
    a->present = true;
    a->slot = s;
    a->dt = s->dtype;
    a->avail = s->numel - off;
    a->ptr = s->dev_ptr + (CUdeviceptr)((uint64_t)off * (uint64_t)rt_dtype_size(s->dtype));
    return true;
}

static int rt_xf_dtmask(RtDtype dt) {
    switch (dt) {
        case DT_F32: return XF_F32;
        case DT_BF16: return XF_BF16;
        case DT_F16: return XF_F16;
        case DT_I32: return XF_I32;
        case DT_I64: return XF_I64;
        default: return 0;
    }
}

/* Validates presence (if required), dtype class, and that at least `need` elements are addressable. */
static bool rt_xf_need(const XfArg *a, bool required, int allowed, int64_t need, const char *name,
                       char *errcode, char *errbuf, size_t errsz) {
    if (!a->present) {
        if (!required) return true;
        XF_ERR("ERR_INVALID_ARG", "%s: missing required tensor", name);
        return false;
    }
    if (!(rt_xf_dtmask(a->dt) & allowed)) {
        XF_ERR("ERR_DTYPE", "%s: unsupported dtype %d", name, (int)a->dt);
        return false;
    }
    if (need < 0 || a->avail < need) {
        XF_ERR("ERR_INVALID_ARG", "%s: needs %" PRId64 " elements, slot has %" PRId64, name, need, a->avail);
        return false;
    }
    return true;
}

/* True iff the byte ranges [a, a+na*es_a) and [b, b+nb*es_b) of two present tensors overlap in memory. */
static bool rt_xf_overlaps(const XfArg *a, int64_t na, const XfArg *b, int64_t nb) {
    if (!a->present || !b->present || na <= 0 || nb <= 0) return false;
    uint64_t ab = (uint64_t)na * (uint64_t)rt_dtype_size(a->dt);
    uint64_t bb = (uint64_t)nb * (uint64_t)rt_dtype_size(b->dt);
    uint64_t a0 = (uint64_t)a->ptr, b0 = (uint64_t)b->ptr;
    return (a0 <= b0) ? ((b0 - a0) < ab) : ((a0 - b0) < bb);
}

/* Equal-stride rectangular views can share a backing allocation without sharing any elements.
 * Test both neighboring row alignments, but only for row deltas that actually exist. */
static bool rt_xf_strided_overlap(const XfArg *a, const XfArg *b, int64_t ld, int64_t w, int64_t T) {
    if (!a->present || !b->present || w <= 0 || T <= 0) return false;
    size_t esa = rt_dtype_size(a->dt);
    uint64_t delta = a->ptr < b->ptr ? (uint64_t)(b->ptr - a->ptr) : (uint64_t)(a->ptr - b->ptr);
    if (a->dt != b->dt || (delta % esa) != 0) {
        int64_t span = (T - 1) * ld + w;
        return rt_xf_overlaps(a, span, b, span);
    }
    uint64_t diff = delta / esa;
    uint64_t rows = diff / (uint64_t)ld;
    int64_t rem = (int64_t)(diff % (uint64_t)ld);
    return (rows < (uint64_t)T && rem < w) || (rows + 1 < (uint64_t)T && ld - rem < w);
}

/* Elementwise and row-local kernels can overwrite an input only with an exact same-width view. */
static bool rt_xf_check_exact_alias(const char *verb, const XfArg *out, int64_t n,
                                    const XfArg *in, int64_t ni, bool exact_allowed,
                                    char *errcode, char *errbuf, size_t errsz) {
    if (!rt_xf_overlaps(out, n, in, ni) ||
        (exact_allowed && out->ptr == in->ptr && n == ni &&
         rt_dtype_size(out->dt) == rt_dtype_size(in->dt))) return true;
    XF_ERR("ERR_INVALID_ARG", "%s: incompatible output/input overlap", verb);
    return false;
}

/* Rejects any overlap between output i (extent no[i]) and the other listed tensors (outputs and inputs)
 * for verbs whose kernels are not alias-safe. */
static bool rt_xf_check_disjoint(const char *verb, const XfArg *const *outs, const int64_t *no, int nouts,
                                 const XfArg *const *ins, const int64_t *ni, int nins,
                                 char *errcode, char *errbuf, size_t errsz) {
    for (int i = 0; i < nouts; ++i) {
        for (int j = i + 1; j < nouts; ++j) {
            if (rt_xf_overlaps(outs[i], no[i], outs[j], no[j])) {
                XF_ERR("ERR_INVALID_ARG", "%s: output tensors %d and %d overlap", verb, i, j);
                return false;
            }
        }
        for (int j = 0; j < nins; ++j) {
            if (rt_xf_overlaps(outs[i], no[i], ins[j], ni[j])) {
                XF_ERR("ERR_INVALID_ARG", "%s: output %d overlaps input %d (not alias-safe)", verb, i, j);
                return false;
            }
        }
    }
    return true;
}

/* Dtype bit for kernel flags: f32/i32 -> 0, bf16/i64 -> 1 (absent -> 0). */
static int rt_xf_bit(const XfArg *a, int bit) {
    if (!a->present) return 0;
    return (a->dt == DT_BF16 || a->dt == DT_I64) ? (1 << bit) : 0;
}

static CUdeviceptr rt_xf_p(const XfArg *a) { return a->present ? a->ptr : (CUdeviceptr)0; }

static bool rt_xf_int(const char *s, int lo, int hi, int *out) {
    int v = 0;
    if (!rt_parse_int(s, &v) || v < lo || v > hi) return false;
    *out = v;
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

/* Overflow-checked a*b (and a*b*c) in int64. */
static bool rt_xf_mul(int64_t a, int64_t b, int64_t *out) { return !__builtin_mul_overflow(a, b, out); }

static bool rt_xf_launch(RtState *st, int fn, unsigned gx, unsigned gy, unsigned bx, unsigned by,
                         unsigned smem, void **params, const char *name,
                         char *errcode, char *errbuf, size_t errsz) {
    if (gx == 0 || gy == 0) return true;
    CUresult r = st->cu.cuLaunchKernel(st->cu.xform_fn[fn], gx, gy, 1u, bx, by, 1u, smem, st->cu.stream,
                                       params, NULL);
    if (r != CUDA_SUCCESS) {
        rt_cgraph_mark_failed(st);
        XF_ERR("ERR_CUDA", "%s launch failed: %d", name, r);
        return false;
    }
    st->cuda_launches++;
    return true;
}

/* Launch one of the vectorized training kernels of XF_HOT_PTX (handles cached at module load). Every caller
 * has already loaded the module. */
static bool rt_xf_launch_hot(RtState *st, int hot, unsigned gx, unsigned gy, unsigned bx,
                             unsigned by, void **params, const char *verb,
                             char *errcode, char *errbuf, size_t errsz) {
    CUfunction fn = (st->cu.xform_mod && hot >= 0 && hot < XF_HOT_COUNT) ? st->cu.xform_hot_fn[hot] : NULL;
    if (!fn) {
        rt_cgraph_mark_failed(st);
        XF_ERR("ERR_CUDA", "%s: vectorized kernel %s not loaded", verb, RT_XF_HOT_NAMES[hot]);
        return false;
    }
    if (gx == 0 || gy == 0) return true;
    CUresult r = st->cu.cuLaunchKernel(fn, gx, gy, 1u, bx, by, 1u, 0u, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) {
        rt_cgraph_mark_failed(st);
        XF_ERR("ERR_CUDA", "%s launch failed: %d", verb, r);
        return false;
    }
    st->cuda_launches++;
    return true;
}

/* True when an absent tensor or a view whose start is aligned to 4 elements (one vector access). */
static bool rt_xf_al4(const XfArg *a) {
    return !a->present || (a->ptr % (4u * (uint64_t)rt_dtype_size(a->dt))) == 0;
}

/* Launch a warmed, scratch-free fast kernel on the currently selected stream. */
static bool rt_xf_fast(RtState *st, CUdeviceptr p0, CUdeviceptr p1, CUdeviceptr p2, CUdeviceptr p3, CUdeviceptr p4,
                       unsigned a, unsigned b, unsigned c, float eps, float scale, unsigned mode,
                       unsigned gx, unsigned gy, unsigned bx, const char *name,
                       char *errcode, char *errbuf, size_t errsz) {
    if (!rt_cuda_ensure_xform_mod(st, errcode, errbuf, errsz)) return false;
    void *params[] = {&p0, &p1, &p2, &p3, &p4, &a, &b, &c, &eps, &scale, &mode};
    return rt_xf_launch(st, XF_FN_FAST, gx, gy, bx, 1u, 0u, params, name, errcode, errbuf, errsz);
}

/* CUDA_BF16_GEMV x w y M N K, with packed weights [N,K] and FP32 accumulation. */
static bool rt_xf_bf16_gemv(RtState *st, const XfArg *a, unsigned m, unsigned n, unsigned k,
                             char *errcode, char *errbuf, size_t errsz) {
    CUdeviceptr align = a[0].ptr | a[1].ptr;
    unsigned mode = XF_FAST_GEMV_SCALAR, cols = 4u, gy = m;
    if (m > 1u && k % 16u == 0 && (align & 3u) == 0) {
        mode = k % 32u == 0 && (align & 15u) == 0 ? XF_FAST_GEMV_MMA_VEC : XF_FAST_GEMV_MMA;
        cols = 16u;
        gy = 1u;
    } else if (k % 8u == 0 && (align & 15u) == 0) {
        mode = XF_FAST_GEMV_VEC;
    }
    return rt_xf_fast(st, a[0].ptr, a[1].ptr, a[2].ptr, 0, 0, n, k, m, 0.0f, 0.0f, mode,
                       (n + cols - 1u) / cols, gy, 128u, "CUDA_BF16_GEMV", errcode, errbuf, errsz);
}

static bool rt_xf_memset0(RtState *st, const XfArg *a, int64_t n, char *errcode, char *errbuf, size_t errsz) {
    if (!a->present || n <= 0) return true;
    size_t es = rt_dtype_size(a->dt);
    CUresult r;
    if (es == 4 && st->cu.cuMemsetD32Async) {
        r = st->cu.cuMemsetD32Async(a->ptr, 0u, (size_t)n, st->cu.stream);
    } else if (es == 2 && st->cu.cuMemsetD16Async) {
        r = st->cu.cuMemsetD16Async(a->ptr, 0u, (size_t)n, st->cu.stream);
    } else if (st->cu.cuMemsetD8Async) {
        r = st->cu.cuMemsetD8Async(a->ptr, 0u, (size_t)n * es, st->cu.stream);
    } else {
        rt_cgraph_mark_failed(st);
        XF_ERR("ERR_CUDA", "async memset unavailable");
        return false;
    }
    if (r != CUDA_SUCCESS) {
        rt_cgraph_mark_failed(st);
        XF_ERR("ERR_CUDA", "async memset failed: %d", r);
        return false;
    }
    return true;
}

/* After a partial write, discard a captured graph or poison the eager session. */
static bool rt_xf_launch_after_write(RtState *st, bool ok, bool prior_write) {
    if (!ok && prior_write) {
        if (st->cu.is_capturing) rt_cgraph_mark_failed(st);
        else st->poisoned = true;
    }
    return ok;
}

/* Row/thread geometry for the norm kernels: TPR threads per row (multiple of 32), <= 8 cols per thread.
 * Few rows (decode, M <= 64): ~2 cols per thread so a lone row is spread over more warps. */
static bool rt_xf_norm_geom(int D, int M, unsigned *tpr, unsigned *rpb) {
    int t = (D + 7) / 8;
    if (M <= 64) {
        int t2 = (D + 1) / 2;
        t = t2 > 1024 ? 1024 : t2;
        if (t < (D + 7) / 8) t = (D + 7) / 8;
    }
    t = ((t + 31) / 32) * 32;
    if (t < 32) t = 32;
    if (t > 1024 || D > 8 * t) return false;
    int r = 256 / t;
    if (r < 1) r = 1;
    if (r > 32) r = 32;
    *tpr = (unsigned)t;
    *rpb = (unsigned)r;
    return true;
}

/* Parses the first n pointer tokens (toks[3..3+n)) into A[0..n); remaining entries stay absent. */
#define XF_PARSE_ARGS(n)                                                                  \
    XfArg A[8];                                                                           \
    memset(A, 0, sizeof(A));                                                              \
    for (int ai = 0; ai < (n) && ai < 8; ++ai)                                            \
        if (!rt_xf_arg(st, toks[3 + ai], &A[ai], errcode, errbuf, errsz)) return false;

/* -------------------------------------------------------------------------
 * Kernel wrappers (each returns false with errcode/errbuf filled on error)
 * ------------------------------------------------------------------------- */

/* kind: 0 = RMSNORM_FWD, 1 = RESIDUAL_RMSNORM_FWD, 2 = LAYERNORM_FWD.
 * CUDA_RMS_NORM_RESIDUAL is an alias of kind 1 (pass x for xsum to update in place). */
/* Forward declaration for wide BF16 RMSNorm (D > 8192, rt_cublaslt_fp4.h). */
static bool rt_fp4_rmsnorm_wide_bf16(RtState *st, CUdeviceptr px, CUdeviceptr pr, CUdeviceptr pw,
                                     CUdeviceptr pxs, CUdeviceptr py, int M, int D, float eps,
                                     char *errcode, char *errbuf, size_t errsz);

static bool rt_xf_norm_fwd(RtState *st, int kind, char **toks, int ntoks,
                           char *errcode, char *errbuf, size_t errsz) {
    int np = kind == 0 ? 4 : 7; /* pointer args */
    if (ntoks != 3 + np + 3) {
        XF_ERR("ERR_PARSE", "norm fwd expects %d args", np + 3);
        return false;
    }
    XF_PARSE_ARGS(np)
    XfArg x, r = {0}, rb = {0}, w, b = {0}, xs = {0}, y, inv = {0};
    if (kind == 0) {
        x = A[0]; w = A[1]; y = A[2]; inv = A[3];
    } else if (kind == 1) {
        x = A[0]; r = A[1]; rb = A[2]; w = A[3]; xs = A[4]; y = A[5]; inv = A[6];
    } else {
        x = A[0]; r = A[1]; rb = A[2]; w = A[3]; b = A[4]; xs = A[5]; y = A[6];
    }
    int M = 0, D = 0;
    double eps = 0.0;
    if (!rt_xf_int(toks[3 + np], 1, XF_MAX_DIM, &M) || !rt_xf_int(toks[4 + np], 1, XF_MAX_DIM, &D) ||
        !rt_xf_f64(toks[5 + np], &eps) || !(eps >= 0.0)) {
        XF_ERR("ERR_PARSE", "norm fwd: bad M/D/eps");
        return false;
    }
    if (!isfinite((float)eps)) {
        XF_ERR("ERR_INVALID_ARG", "norm fwd: eps must stay finite as f32 (every path passes (float)eps)");
        return false;
    }
    int64_t MD = 0;
    unsigned tpr = 0, rpb = 0;
    bool wide_rms = (kind != 2 && D > 8192 && D <= 65536 && (D & 7) == 0);
    if (!rt_xf_mul(M, D, &MD) || (!wide_rms && !rt_xf_norm_geom(D, M, &tpr, &rpb))) {
        XF_ERR("ERR_INVALID_ARG", "norm fwd: unsupported shape M=%d D=%d (D <= 8192)", M, D);
        return false;
    }
    if (!rt_xf_need(&x, true, XF_FLOAT, MD, "x", errcode, errbuf, errsz) ||
        !rt_xf_need(&r, false, XF_FLOAT, MD, "r", errcode, errbuf, errsz) ||
        !rt_xf_need(&rb, false, XF_FLOAT, D, "rbias", errcode, errbuf, errsz) ||
        !rt_xf_need(&w, false, XF_FLOAT, D, "w", errcode, errbuf, errsz) ||
        !rt_xf_need(&b, false, XF_FLOAT, D, "b", errcode, errbuf, errsz) ||
        !rt_xf_need(&xs, false, XF_FLOAT, MD, "xsum", errcode, errbuf, errsz) ||
        !rt_xf_need(&y, true, XF_FLOAT, MD, "y", errcode, errbuf, errsz) ||
        !rt_xf_need(&inv, false, XF_F32, M, "inv_rms", errcode, errbuf, errsz))
        return false;
    const XfArg *args[] = {&x, &r, &rb, &w, &b, &xs, &y, &inv};
    const int64_t sizes[] = {MD, MD, D, D, D, MD, MD, M};
    for (int i = 5; i < 8; ++i) {
        for (int j = 0; j < i; ++j) {
            if (!rt_xf_check_exact_alias("XFORM_NORM_FWD", args[i], sizes[i], args[j], sizes[j],
                                         i < 7 && j < 2, errcode, errbuf, errsz)) return false;
        }
    }
    if (wide_rms) {
        if (x.dt != DT_BF16 || y.dt != DT_BF16 || rb.present || inv.present ||
            (r.present && r.dt != DT_BF16) || (w.present && w.dt != DT_BF16) ||
            (xs.present && xs.dt != DT_BF16) ||
            ((x.ptr | rt_xf_p(&r) | rt_xf_p(&w) | rt_xf_p(&xs) | y.ptr) & 15u) != 0) {
            XF_ERR("ERR_INVALID_ARG", "norm fwd: D > 8192 requires 16B-aligned bf16 RMSNorm without bias/inv");
            return false;
        }
        return rt_fp4_rmsnorm_wide_bf16(st, x.ptr, rt_xf_p(&r), rt_xf_p(&w), rt_xf_p(&xs), y.ptr,
                                        M, D, (float)eps, errcode, errbuf, errsz);
    }
    unsigned pack = x.dt == DT_BF16 ? 8u : 4u;
    unsigned width = (unsigned)D / pack;
    if (kind == 1 && r.present && !rb.present && w.present && !inv.present && r.dt == x.dt &&
        w.dt == x.dt && y.dt == x.dt && (!xs.present || xs.dt == x.dt) && (unsigned)D % pack == 0 &&
        width <= 1024u && ((x.ptr | r.ptr | w.ptr | y.ptr | rt_xf_p(&xs)) & 15u) == 0) {
        if (x.dt == DT_BF16) {
            bool cap_fail = false;
            int hrc = rt_hopper_soc_res_rmsnorm_bf16(st, x.ptr, r.ptr, w.ptr, rt_xf_p(&xs), y.ptr,
                                                     M, D, (float)eps, rt_cuda_capture_state(st) != 0,
                                                     &cap_fail, errcode, errbuf, errsz);
            if (cap_fail) rt_cgraph_mark_failed(st);
            if (hrc != 0) return hrc > 0;
        }
        unsigned mode = x.dt == DT_BF16 ? XF_FAST_NORM_BF16 : XF_FAST_NORM_F32;
        return rt_xf_fast(st, x.ptr, r.ptr, w.ptr, y.ptr, rt_xf_p(&xs), width, 0, 0,
                           (float)eps, 1.0f / (float)D, mode, (unsigned)M, 1u, (width + 31u) & ~31u,
                           "CUDA_RMS_NORM_RESIDUAL", errcode, errbuf, errsz);
    }
    if (!rt_cuda_ensure_xform_mod(st, errcode, errbuf, errsz)) return false;
    int dt = rt_xf_bit(&x, 0) | rt_xf_bit(&r, 1) | rt_xf_bit(&rb, 2) | rt_xf_bit(&w, 3) | rt_xf_bit(&b, 4) |
             rt_xf_bit(&xs, 5) | rt_xf_bit(&y, 6);
    int ln = kind == 2 ? 1 : 0;
    float feps = (float)eps;
    CUdeviceptr px = rt_xf_p(&x), pr = rt_xf_p(&r), prb = rt_xf_p(&rb), pw = rt_xf_p(&w), pb = rt_xf_p(&b),
                pxs = rt_xf_p(&xs), py = rt_xf_p(&y), pinv = rt_xf_p(&inv);
    void *params[13] = {&px, &pr, &prb, &pw, &pb, &pxs, &py, &pinv, &M, &D, &feps, &dt, &ln};
    /* Training-sized row counts: one block per row, vectorized columns per thread. */
    bool al4 = true;
    for (int i = 0; i < 7; ++i) al4 = al4 && rt_xf_al4(args[i]);
    /* v8 path: 8 elements per thread, handles D up to 8192 (D/8 <= 1024 threads). */
    if (al4 && D % 8 == 0 && D / 8 <= 1024 && D / 4 > 1024)
        return rt_xf_launch_hot(st, XF_HOT_NORM_FWD_V8, (unsigned)M, 1u, (unsigned)((D / 8 + 31) / 32 * 32),
                                1u, params, "XFORM_NORM_FWD", errcode, errbuf, errsz);
    /* v4 path: 4 elements per thread, handles D up to 4096 (D/4 <= 1024 threads). */
    if (al4 && M >= 256 && D % 4 == 0 && D / 4 <= 1024)
        return rt_xf_launch_hot(st, XF_HOT_NORM_FWD, (unsigned)M, 1u, (unsigned)((D / 4 + 31) / 32 * 32),
                                1u, params, "XFORM_NORM_FWD", errcode, errbuf, errsz);
    unsigned gx = (unsigned)(((int64_t)M + rpb - 1) / rpb);
    return rt_xf_launch(st, XF_FN_NORM_FWD, gx, 1u, tpr, rpb, 0u, params, "XFORM_NORM_FWD",
                        errcode, errbuf, errsz);
}

/* Vectorized RMSNorm backward (D % 4 == 0, 4-element aligned views): the weight gradient pass runs
 * first because dx / dx2 may exactly alias dy or x, then one block per row writes dx (+ dres, dx2).
 * p holds dy x w inv dres dx dx2 dw; dt uses the XFORM_RMSNORM_BWD bit layout. */
static bool rt_xf_rmsnorm_bwd_v4(RtState *st, CUdeviceptr *p, int M, int D, int dt, bool zeroed,
                                 char *errcode, char *errbuf, size_t errsz) {
    const char *verb = "XFORM_RMSNORM_BWD";
    if (p[7]) {
        int col_blocks = (D + 127) / 128;
        int64_t want = (4 * (int64_t)st->cu.xform_sm_count + col_blocks - 1) / col_blocks;
        int64_t max_splits = ((int64_t)M + 7) / 8;
        int64_t splits = want < 1 ? 1 : (want > max_splits ? max_splits : want);
        int rows = (int)(((int64_t)M + splits - 1) / splits);
        unsigned gy = (unsigned)(((int64_t)M + rows - 1) / rows);
        int dwdt = dt & 3;
        void *dw_params[8] = {&p[0], &p[1], &p[3], &p[7], &M, &D, &rows, &dwdt};
        if (!rt_xf_launch_hot(st, XF_HOT_RMS_DW, (unsigned)col_blocks, gy, 32u, 8u, dw_params,
                              verb, errcode, errbuf, errsz))
            return rt_xf_launch_after_write(st, false, zeroed);
    }
    unsigned threads = (unsigned)((D / 4 + 31) / 32 * 32);
    void *params[10] = {&p[0], &p[1], &p[2], &p[3], &p[4], &p[5], &p[6], &M, &D, &dt};
    bool ok = rt_xf_launch_hot(st, XF_HOT_RMS_DX, (unsigned)M, 1u, threads, 1u, params, verb,
                               errcode, errbuf, errsz);
    return rt_xf_launch_after_write(st, ok, zeroed || p[7]);
}

/* Vectorized RMSNorm backward v8 (D % 8 == 0, D/8 <= 1024, 4-element aligned views). */
static bool rt_xf_rmsnorm_bwd_v8(RtState *st, CUdeviceptr *p, int M, int D, int dt, bool zeroed,
                                 char *errcode, char *errbuf, size_t errsz) {
    const char *verb = "XFORM_RMSNORM_BWD";
    if (p[7]) {
        int col_blocks = (D + 255) / 256;
        int64_t want = (4 * (int64_t)st->cu.xform_sm_count + col_blocks - 1) / col_blocks;
        int64_t max_splits = ((int64_t)M + 7) / 8;
        int64_t splits = want < 1 ? 1 : (want > max_splits ? max_splits : want);
        int rows = (int)(((int64_t)M + splits - 1) / splits);
        unsigned gy = (unsigned)(((int64_t)M + rows - 1) / rows);
        int dwdt = dt & 3;
        void *dw_params[8] = {&p[0], &p[1], &p[3], &p[7], &M, &D, &rows, &dwdt};
        if (!rt_xf_launch_hot(st, XF_HOT_RMS_DW_V8, (unsigned)col_blocks, gy, 32u, 8u, dw_params,
                              verb, errcode, errbuf, errsz))
            return rt_xf_launch_after_write(st, false, zeroed);
    }
    unsigned threads = (unsigned)((D / 8 + 31) / 32 * 32);
    void *params[10] = {&p[0], &p[1], &p[2], &p[3], &p[4], &p[5], &p[6], &M, &D, &dt};
    bool ok = rt_xf_launch_hot(st, XF_HOT_RMS_DX_V8, (unsigned)M, 1u, threads, 1u, params, verb,
                               errcode, errbuf, errsz);
    return rt_xf_launch_after_write(st, ok, zeroed || p[7]);
}

/* XFORM_RMSNORM_BWD dy x w inv_rms dres dx dx2 dw M D accum_dw */
static bool rt_xf_rmsnorm_bwd(RtState *st, char **toks, int ntoks, char *errcode, char *errbuf, size_t errsz) {
    if (ntoks != 3 + 11) {
        XF_ERR("ERR_PARSE", "XFORM_RMSNORM_BWD expects 11 args");
        return false;
    }
    XF_PARSE_ARGS(8)
    int M = 0, D = 0, accum = 0;
    if (!rt_xf_int(toks[11], 1, XF_MAX_DIM, &M) || !rt_xf_int(toks[12], 1, XF_MAX_DIM, &D) ||
        !rt_xf_int(toks[13], 0, 1, &accum)) {
        XF_ERR("ERR_PARSE", "XFORM_RMSNORM_BWD: bad M/D/accum");
        return false;
    }
    int64_t MD = 0;
    unsigned tpr = 0, rpb = 0;
    if (!rt_xf_mul(M, D, &MD) || !rt_xf_norm_geom(D, 1 << 30, &tpr, &rpb)) {
        XF_ERR("ERR_INVALID_ARG", "XFORM_RMSNORM_BWD: unsupported shape M=%d D=%d (D <= 8192)", M, D);
        return false;
    }
    if (!rt_xf_need(&A[0], true, XF_FLOAT, MD, "dy", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[1], true, XF_FLOAT, MD, "x", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[2], false, XF_FLOAT, D, "w", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[3], true, XF_F32, M, "inv_rms", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[4], false, XF_FLOAT, MD, "dres", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[5], true, XF_FLOAT, MD, "dx", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[6], false, XF_FLOAT, MD, "dx2", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[7], false, XF_F32, D, "dw", errcode, errbuf, errsz))
        return false;
    const char *verb = "XFORM_RMSNORM_BWD";
    if (A[7].present && !A[2].present) {
        XF_ERR("ERR_INVALID_ARG", "XFORM_RMSNORM_BWD: dw requires w");
        return false;
    }
    const int64_t sizes[] = {MD, MD, D, M, MD, MD, MD, D};
    for (int i = 5; i < 8; ++i) {
        for (int j = 0; j < i; ++j) {
            bool exact = i < 7 && (j == 0 || j == 1 || j == 4 || j == 5);
            if (!rt_xf_check_exact_alias(verb, &A[i], sizes[i], &A[j], sizes[j], exact,
                                         errcode, errbuf, errsz)) return false;
        }
    }
    if (!rt_cuda_ensure_xform_mod(st, errcode, errbuf, errsz)) return false;
    bool zeroed = A[7].present && !accum;
    if (zeroed && !rt_xf_memset0(st, &A[7], D, errcode, errbuf, errsz)) return false;
    int dt = rt_xf_bit(&A[0], 0) | rt_xf_bit(&A[1], 1) | rt_xf_bit(&A[2], 2) | rt_xf_bit(&A[4], 3) |
             rt_xf_bit(&A[5], 4) | rt_xf_bit(&A[6], 5);
    CUdeviceptr p[8];
    for (int i = 0; i < 8; ++i) p[i] = rt_xf_p(&A[i]);
    bool al4 = true;
    for (int i = 0; i < 7; ++i) al4 = al4 && (i == 3 || rt_xf_al4(&A[i]));  /* inv_rms is read per row */
    /* v8 path: 8 elements per thread, handles D up to 8192 (D/8 <= 1024 threads). */
    if (al4 && D % 8 == 0 && D / 8 <= 1024 && D / 4 > 1024)
        return rt_xf_rmsnorm_bwd_v8(st, p, M, D, dt, zeroed, errcode, errbuf, errsz);
    /* v4 path: 4 elements per thread, handles D up to 4096. */
    if (al4 && D % 4 == 0 && D / 4 <= 1024)
        return rt_xf_rmsnorm_bwd_v4(st, p, M, D, dt, zeroed, errcode, errbuf, errsz);
    void *params[11] = {&p[0], &p[1], &p[2], &p[3], &p[4], &p[5], &p[6], &p[7], &M, &D, &dt};
    int64_t groups = ((int64_t)M + rpb - 1) / rpb;
    int64_t cap = 2 * (int64_t)st->cu.xform_sm_count;
    unsigned gx = (unsigned)(groups < cap ? groups : cap);
    unsigned smem = A[7].present ? rpb * 8u * tpr * 4u : 0u;
    bool ok = rt_xf_launch(st, XF_FN_RMSNORM_BWD, gx, 1u, tpr, rpb, smem, params, verb,
                           errcode, errbuf, errsz);
    return rt_xf_launch_after_write(st, ok, zeroed);
}

/* XFORM_SOFTMAX_FWD x y R C scale causal Sq kv_len kv_add */
static bool rt_xf_softmax_fwd(RtState *st, char **toks, int ntoks, char *errcode, char *errbuf, size_t errsz) {
    if (ntoks != 3 + 9) {
        XF_ERR("ERR_PARSE", "XFORM_SOFTMAX_FWD expects 9 args");
        return false;
    }
    XfArg x, y, kl;
    if (!rt_xf_arg(st, toks[3], &x, errcode, errbuf, errsz) || !rt_xf_arg(st, toks[4], &y, errcode, errbuf, errsz) ||
        !rt_xf_arg(st, toks[10], &kl, errcode, errbuf, errsz))
        return false;
    int64_t R = 0, RC = 0;
    int C = 0, causal = 0, Sq = 1, kv_add = 0;
    double scale = 1.0;
    if (!rt_parse_i64(toks[5], &R) || R <= 0 || !rt_xf_int(toks[6], 1, XF_MAX_DIM, &C) ||
        !rt_xf_f64(toks[7], &scale) || !isfinite((float)scale) || !rt_xf_int(toks[8], 0, 1, &causal) ||
        !rt_xf_int(toks[9], 1, XF_MAX_DIM, &Sq) || !rt_xf_int(toks[11], -1000000000, 1000000000, &kv_add)) {
        XF_ERR("ERR_PARSE", "XFORM_SOFTMAX_FWD: bad R/C/scale/causal/Sq/kv_add");
        return false;
    }
    if (!rt_xf_mul(R, C, &RC) || R > ((int64_t)INT_MAX * 8)) {
        XF_ERR("ERR_INVALID_ARG", "XFORM_SOFTMAX_FWD: shape overflow");
        return false;
    }
    if (!rt_xf_need(&x, true, XF_FLOAT, RC, "x", errcode, errbuf, errsz) ||
        !rt_xf_need(&y, true, XF_FLOAT, RC, "y", errcode, errbuf, errsz) ||
        !rt_xf_need(&kl, false, XF_I32, 1, "kv_len", errcode, errbuf, errsz) ||
        !rt_xf_check_exact_alias("XFORM_SOFTMAX_FWD", &y, RC, &x, RC, true, errcode, errbuf, errsz))
        return false;
    if (!rt_cuda_ensure_xform_mod(st, errcode, errbuf, errsz)) return false;
    int dt = rt_xf_bit(&x, 0) | rt_xf_bit(&y, 1);
    float fs = (float)scale;
    CUdeviceptr px = x.ptr, py = y.ptr, pk = rt_xf_p(&kl);
    void *params[10] = {&px, &py, &R, &C, &fs, &causal, &Sq, &pk, &kv_add, &dt};
    unsigned gx = (unsigned)((R + 7) / 8);
    return rt_xf_launch(st, XF_FN_SOFTMAX_FWD, gx, 1u, 256u, 1u, 0u, params, "XFORM_SOFTMAX_FWD",
                        errcode, errbuf, errsz);
}

/* XFORM_SOFTMAX_BWD y dy dx R C scale */
static bool rt_xf_softmax_bwd(RtState *st, char **toks, int ntoks, char *errcode, char *errbuf, size_t errsz) {
    if (ntoks != 3 + 6) {
        XF_ERR("ERR_PARSE", "XFORM_SOFTMAX_BWD expects 6 args");
        return false;
    }
    XF_PARSE_ARGS(3)
    int64_t R = 0, RC = 0;
    int C = 0;
    double scale = 1.0;
    if (!rt_parse_i64(toks[6], &R) || R <= 0 || !rt_xf_int(toks[7], 1, XF_MAX_DIM, &C) ||
        !rt_xf_f64(toks[8], &scale) || !isfinite((float)scale)) {
        XF_ERR("ERR_PARSE", "XFORM_SOFTMAX_BWD: bad R/C/scale");
        return false;
    }
    if (!rt_xf_mul(R, C, &RC) || R > ((int64_t)INT_MAX * 8)) {
        XF_ERR("ERR_INVALID_ARG", "XFORM_SOFTMAX_BWD: shape overflow");
        return false;
    }
    if (!rt_xf_need(&A[0], true, XF_FLOAT, RC, "y", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[1], true, XF_FLOAT, RC, "dy", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[2], true, XF_FLOAT, RC, "dx", errcode, errbuf, errsz) ||
        !rt_xf_check_exact_alias("XFORM_SOFTMAX_BWD", &A[2], RC, &A[0], RC, true, errcode, errbuf, errsz) ||
        !rt_xf_check_exact_alias("XFORM_SOFTMAX_BWD", &A[2], RC, &A[1], RC, true, errcode, errbuf, errsz))
        return false;
    if (!rt_cuda_ensure_xform_mod(st, errcode, errbuf, errsz)) return false;
    int dt = rt_xf_bit(&A[0], 0) | rt_xf_bit(&A[1], 1) | rt_xf_bit(&A[2], 2);
    float fs = (float)scale;
    CUdeviceptr p0 = A[0].ptr, p1 = A[1].ptr, p2 = A[2].ptr;
    void *params[7] = {&p0, &p1, &p2, &R, &C, &fs, &dt};
    unsigned gx = (unsigned)((R + 7) / 8);
    return rt_xf_launch(st, XF_FN_SOFTMAX_BWD, gx, 1u, 256u, 1u, 0u, params, "XFORM_SOFTMAX_BWD",
                        errcode, errbuf, errsz);
}

/* XFORM_XENT_FWD_BWD logits targets loss dlogits N V ignore_index grad_scale */
static bool rt_xf_xent(RtState *st, char **toks, int ntoks, char *errcode, char *errbuf, size_t errsz) {
    if (ntoks != 3 + 8) {
        XF_ERR("ERR_PARSE", "XFORM_XENT_FWD_BWD expects 8 args");
        return false;
    }
    XF_PARSE_ARGS(4)
    int N = 0, V = 0;
    int64_t ignore = -100, NV = 0;
    double gs = 1.0;
    if (!rt_xf_int(toks[7], 1, XF_MAX_DIM, &N) || !rt_xf_int(toks[8], 1, XF_MAX_DIM, &V) ||
        !rt_parse_i64(toks[9], &ignore) || !rt_xf_f64(toks[10], &gs) || !isfinite((float)gs) || !rt_xf_mul(N, V, &NV)) {
        XF_ERR("ERR_PARSE", "XFORM_XENT_FWD_BWD: bad N/V/ignore_index/grad_scale");
        return false;
    }
    if (!rt_xf_need(&A[0], true, XF_FLOAT, NV, "logits", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[1], true, XF_IDX, N, "targets", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[2], true, XF_F32, 1, "loss", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[3], false, XF_FLOAT, NV, "dlogits", errcode, errbuf, errsz))
        return false;
    const char *verb = "XFORM_XENT_FWD_BWD";
    if (!rt_xf_check_exact_alias(verb, &A[2], 1, &A[0], NV, false, errcode, errbuf, errsz) ||
        !rt_xf_check_exact_alias(verb, &A[2], 1, &A[3], NV, false, errcode, errbuf, errsz) ||
        !rt_xf_check_exact_alias(verb, &A[3], NV, &A[0], NV, true, errcode, errbuf, errsz) ||
        !rt_cuda_ensure_xform_mod(st, errcode, errbuf, errsz) ||
        !rt_xf_memset0(st, &A[2], 1, errcode, errbuf, errsz)) return false;
    int dt = rt_xf_bit(&A[0], 0) | rt_xf_bit(&A[1], 1) | rt_xf_bit(&A[3], 2);
    float fgs = (float)gs;
    CUdeviceptr p0 = A[0].ptr, p1 = A[1].ptr, p2 = A[2].ptr, p3 = rt_xf_p(&A[3]);
    void *params[9] = {&p0, &p1, &p2, &p3, &N, &V, &ignore, &fgs, &dt};
    int cap = 4 * st->cu.xform_sm_count;
    unsigned gx = (unsigned)(N < cap ? N : cap);
    bool ok = rt_xf_launch(st, XF_FN_XENT, gx, 1u, 256u, 1u, 0u, params, verb, errcode, errbuf, errsz);
    return rt_xf_launch_after_write(st, ok, true);
}

/* Column-strip elementwise grid: 128 threads over columns, rows strided over grid.y. */
static void rt_xf_ew_grid(RtState *st, int M, int N, unsigned *gx, unsigned *gy) {
    unsigned x = (unsigned)(((int64_t)N + 127) / 128);
    int64_t want = (8 * (int64_t)st->cu.xform_sm_count * 4 + x - 1) / x;
    if (want < 1) want = 1;
    if (want > M) want = M;
    if (want > 65535) want = 65535;
    *gx = x;
    *gy = (unsigned)want;
}

/* XFORM_BIAS_ACT x bias res y M N act | XFORM_GELU_FWD x bias y M N approx */
static bool rt_xf_bias_act(RtState *st, bool gelu_alias, char **toks, int ntoks,
                           char *errcode, char *errbuf, size_t errsz) {
    int np = gelu_alias ? 3 : 4;
    if (ntoks != 3 + np + 3) {
        XF_ERR("ERR_PARSE", "%s expects %d args", gelu_alias ? "XFORM_GELU_FWD" : "XFORM_BIAS_ACT", np + 3);
        return false;
    }
    XF_PARSE_ARGS(np)
    XfArg x = A[0], bias = A[1], res = {0}, y;
    if (gelu_alias) y = A[2];
    else { res = A[2]; y = A[3]; }
    int M = 0, N = 0, act = 0;
    int64_t MN = 0;
    if (!rt_xf_int(toks[3 + np], 1, XF_MAX_DIM, &M) || !rt_xf_int(toks[4 + np], 1, XF_MAX_DIM, &N) ||
        !rt_xf_int(toks[5 + np], 0, gelu_alias ? 1 : 4, &act) || !rt_xf_mul(M, N, &MN)) {
        XF_ERR("ERR_PARSE", "bias/act: bad M/N/act");
        return false;
    }
    if (gelu_alias) act = act ? 2 : 1;
    if (!rt_xf_need(&x, true, XF_FLOAT, MN, "x", errcode, errbuf, errsz) ||
        !rt_xf_need(&bias, false, XF_FLOAT, N, "bias", errcode, errbuf, errsz) ||
        !rt_xf_need(&res, false, XF_FLOAT, MN, "res", errcode, errbuf, errsz) ||
        !rt_xf_need(&y, true, XF_FLOAT, MN, "y", errcode, errbuf, errsz))
        return false;
    const char *verb = "XFORM_BIAS_ACT";
    if (!rt_xf_check_exact_alias(verb, &y, MN, &x, MN, true, errcode, errbuf, errsz) ||
        !rt_xf_check_exact_alias(verb, &y, MN, &res, MN, true, errcode, errbuf, errsz) ||
        !rt_xf_check_exact_alias(verb, &y, MN, &bias, N, false, errcode, errbuf, errsz) ||
        !rt_cuda_ensure_xform_mod(st, errcode, errbuf, errsz)) return false;
    int dt = rt_xf_bit(&x, 0) | rt_xf_bit(&bias, 1) | rt_xf_bit(&res, 2) | rt_xf_bit(&y, 3);
    CUdeviceptr p0 = x.ptr, p1 = rt_xf_p(&bias), p2 = rt_xf_p(&res), p3 = y.ptr;
    void *params[8] = {&p0, &p1, &p2, &p3, &M, &N, &act, &dt};
    unsigned gx, gy;
    rt_xf_ew_grid(st, M, N, &gx, &gy);
    return rt_xf_launch(st, XF_FN_BIAS_ACT, gx, gy, 128u, 1u, 0u, params, "XFORM_BIAS_ACT",
                        errcode, errbuf, errsz);
}

/* XFORM_ACT_BWD x bias dy dx dbias M N act accum | XFORM_GELU_BWD ... approx accum */
static bool rt_xf_act_bwd(RtState *st, bool gelu_alias, char **toks, int ntoks,
                          char *errcode, char *errbuf, size_t errsz) {
    if (ntoks != 3 + 9) {
        XF_ERR("ERR_PARSE", "%s expects 9 args", gelu_alias ? "XFORM_GELU_BWD" : "XFORM_ACT_BWD");
        return false;
    }
    XF_PARSE_ARGS(5)
    int M = 0, N = 0, act = 0, accum = 0;
    int64_t MN = 0;
    if (!rt_xf_int(toks[8], 1, XF_MAX_DIM, &M) || !rt_xf_int(toks[9], 1, XF_MAX_DIM, &N) ||
        !rt_xf_int(toks[10], 0, gelu_alias ? 1 : 4, &act) || !rt_xf_int(toks[11], 0, 1, &accum) ||
        !rt_xf_mul(M, N, &MN)) {
        XF_ERR("ERR_PARSE", "act bwd: bad M/N/act/accum");
        return false;
    }
    if (gelu_alias) act = act ? 2 : 1;
    if (!rt_xf_need(&A[0], true, XF_FLOAT, MN, "x", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[1], false, XF_FLOAT, N, "bias", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[2], true, XF_FLOAT, MN, "dy", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[3], false, XF_FLOAT, MN, "dx", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[4], false, XF_F32, N, "dbias", errcode, errbuf, errsz))
        return false;
    const char *verb = "XFORM_ACT_BWD";
    const int64_t sizes[] = {MN, N, MN, MN, N};
    for (int i = 3; i < 5; ++i) {
        for (int j = 0; j < i; ++j) {
            if (!rt_xf_check_exact_alias(verb, &A[i], sizes[i], &A[j], sizes[j], i == 3 && j != 1,
                                         errcode, errbuf, errsz)) return false;
        }
    }
    if (!rt_cuda_ensure_xform_mod(st, errcode, errbuf, errsz)) return false;
    bool zeroed = A[4].present && !accum;
    if (zeroed && !rt_xf_memset0(st, &A[4], N, errcode, errbuf, errsz)) return false;
    int dt = rt_xf_bit(&A[0], 0) | rt_xf_bit(&A[1], 1) | rt_xf_bit(&A[2], 2) | rt_xf_bit(&A[3], 3);
    CUdeviceptr p0 = A[0].ptr, p1 = rt_xf_p(&A[1]), p2 = A[2].ptr, p3 = rt_xf_p(&A[3]), p4 = rt_xf_p(&A[4]);
    void *params[9] = {&p0, &p1, &p2, &p3, &p4, &M, &N, &act, &dt};
    unsigned gx, gy;
    rt_xf_ew_grid(st, M, N, &gx, &gy);
    bool ok = rt_xf_launch(st, XF_FN_ACT_BWD, gx, gy, 128u, 1u, 0u, params, verb, errcode, errbuf, errsz);
    return rt_xf_launch_after_write(st, ok, zeroed);
}

/* Elements spanned by a [M, F] view with row stride ld. */
static bool rt_xf_strided_extent(int M, int F, int ld, int64_t *out) {
    int64_t a = 0;
    if (ld < F || !rt_xf_mul((int64_t)M - 1, ld, &a) || __builtin_add_overflow(a, (int64_t)F, out)) return false;
    return true;
}

/* XFORM_SWIGLU_FWD gate up y M F ld_in */
static bool rt_xf_swiglu_fwd(RtState *st, char **toks, int ntoks, char *errcode, char *errbuf, size_t errsz) {
    if (ntoks != 3 + 6) {
        XF_ERR("ERR_PARSE", "XFORM_SWIGLU_FWD expects 6 args");
        return false;
    }
    XF_PARSE_ARGS(3)
    int M = 0, F = 0, ld = 0;
    int64_t ext = 0, MF = 0;
    if (!rt_xf_int(toks[6], 1, XF_MAX_DIM, &M) || !rt_xf_int(toks[7], 1, XF_MAX_DIM, &F) ||
        !rt_xf_int(toks[8], 1, XF_MAX_DIM, &ld) || !rt_xf_strided_extent(M, F, ld, &ext) || !rt_xf_mul(M, F, &MF)) {
        XF_ERR("ERR_PARSE", "XFORM_SWIGLU_FWD: bad M/F/ld");
        return false;
    }
    if (!rt_xf_need(&A[0], true, XF_FLOAT, ext, "gate", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[1], true, XF_FLOAT, ext, "up", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[2], true, XF_FLOAT, MF, "y", errcode, errbuf, errsz))
        return false;
    /* y may only alias gate or up exactly with ld_in == F (each thread reads then writes one element). */
    for (int i = 0; i < 2; ++i) {
        if (rt_xf_overlaps(&A[2], MF, &A[i], ext) && !(A[2].ptr == A[i].ptr && ld == F && A[2].dt == A[i].dt)) {
            XF_ERR("ERR_INVALID_ARG", "XFORM_SWIGLU_FWD: y overlaps %s with a different layout", i ? "up" : "gate");
            return false;
        }
    }
    unsigned tiles = ((unsigned)F + 1023u) / 1024u;
    uint64_t grid = (uint64_t)M * tiles;
    if (A[0].dt == DT_BF16 && A[1].dt == DT_BF16 && A[2].dt == DT_BF16 &&
        (F | ld) % 8 == 0 && ((A[0].ptr | A[1].ptr | A[2].ptr) & 15u) == 0 && grid <= INT_MAX) {
        return rt_xf_fast(st, A[0].ptr, A[1].ptr, A[2].ptr, 0, 0, (unsigned)F / 8u, (unsigned)ld / 8u, tiles,
                           0.0f, 0.0f, XF_FAST_SWIGLU, (unsigned)grid, 1u, 128u,
                           "CUDA_BF16_GATE_UP_SWIGLU", errcode, errbuf, errsz);
    }
    if (!rt_cuda_ensure_xform_mod(st, errcode, errbuf, errsz)) return false;
    int dt = rt_xf_bit(&A[0], 0) | rt_xf_bit(&A[1], 1) | rt_xf_bit(&A[2], 2);
    CUdeviceptr p0 = A[0].ptr, p1 = A[1].ptr, p2 = A[2].ptr;
    void *params[7] = {&p0, &p1, &p2, &M, &F, &ld, &dt};
    /* Four columns per thread; an exact y alias of gate or up (ld_in == F) stays read-before-write. */
    uint64_t quads = (uint64_t)MF / 4u;
    if (F % 4 == 0 && ld % 4 == 0 && quads < (1ull << 31) && rt_xf_al4(&A[0]) && rt_xf_al4(&A[1]) &&
        rt_xf_al4(&A[2]))
        return rt_xf_launch_hot(st, XF_HOT_SWIGLU_FWD, (unsigned)((quads + 255u) / 256u), 1u, 256u, 1u,
                                params, "XFORM_SWIGLU_FWD", errcode, errbuf, errsz);
    unsigned gx, gy;
    rt_xf_ew_grid(st, M, F, &gx, &gy);
    return rt_xf_launch(st, XF_FN_SWIGLU_FWD, gx, gy, 128u, 1u, 0u, params, "XFORM_SWIGLU_FWD",
                        errcode, errbuf, errsz);
}

/* XFORM_SWIGLU_BWD gate up dy dgate dup M F ld_in ld_out */
static bool rt_xf_swiglu_bwd(RtState *st, char **toks, int ntoks, char *errcode, char *errbuf, size_t errsz) {
    if (ntoks != 3 + 9) {
        XF_ERR("ERR_PARSE", "XFORM_SWIGLU_BWD expects 9 args");
        return false;
    }
    XF_PARSE_ARGS(5)
    int M = 0, F = 0, ldi = 0, ldo = 0;
    int64_t exi = 0, exo = 0, MF = 0;
    if (!rt_xf_int(toks[8], 1, XF_MAX_DIM, &M) || !rt_xf_int(toks[9], 1, XF_MAX_DIM, &F) ||
        !rt_xf_int(toks[10], 1, XF_MAX_DIM, &ldi) || !rt_xf_int(toks[11], 1, XF_MAX_DIM, &ldo) ||
        !rt_xf_strided_extent(M, F, ldi, &exi) || !rt_xf_strided_extent(M, F, ldo, &exo) || !rt_xf_mul(M, F, &MF)) {
        XF_ERR("ERR_PARSE", "XFORM_SWIGLU_BWD: bad M/F/ld");
        return false;
    }
    if (!rt_xf_need(&A[0], true, XF_FLOAT, exi, "gate", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[1], true, XF_FLOAT, exi, "up", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[2], true, XF_FLOAT, MF, "dy", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[3], true, XF_FLOAT, exo, "dgate", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[4], true, XF_FLOAT, exo, "dup", errcode, errbuf, errsz))
        return false;
    const int widths[] = {ldi, ldi, F, ldo, ldo};
    const int64_t sizes[] = {exi, exi, MF, exo, exo};
    for (int i = 3; i < 5; ++i) {
        for (int j = 0; j < i; ++j) {
            bool same_stride = ldo == widths[j];
            bool hit = same_stride ? rt_xf_strided_overlap(&A[i], &A[j], ldo, F, M)
                                   : rt_xf_overlaps(&A[i], sizes[i], &A[j], sizes[j]);
            if (hit && !(j < 3 && same_stride && A[i].ptr == A[j].ptr)) {
                XF_ERR("ERR_INVALID_ARG", "XFORM_SWIGLU_BWD: incompatible output overlap");
                return false;
            }
        }
    }
    if (!rt_cuda_ensure_xform_mod(st, errcode, errbuf, errsz)) return false;
    int dt = rt_xf_bit(&A[0], 0) | rt_xf_bit(&A[1], 1) | rt_xf_bit(&A[2], 2) | rt_xf_bit(&A[3], 3) |
             rt_xf_bit(&A[4], 4);
    CUdeviceptr p0 = A[0].ptr, p1 = A[1].ptr, p2 = A[2].ptr, p3 = A[3].ptr, p4 = A[4].ptr;
    void *params[10] = {&p0, &p1, &p2, &p3, &p4, &M, &F, &ldi, &ldo, &dt};
    /* Four columns per thread: each thread reads all of its inputs before writing, so the exact
     * same-stride aliases accepted above stay safe. */
    uint64_t quads = (uint64_t)MF / 4u;
    bool vec = F % 4 == 0 && ldi % 4 == 0 && ldo % 4 == 0 && quads < (1ull << 31);
    for (int i = 0; i < 5; ++i) vec = vec && rt_xf_al4(&A[i]);
    if (vec)
        return rt_xf_launch_hot(st, XF_HOT_SWIGLU_BWD, (unsigned)((quads + 255u) / 256u), 1u, 256u, 1u,
                                params, "XFORM_SWIGLU_BWD", errcode, errbuf, errsz);
    unsigned gx, gy;
    rt_xf_ew_grid(st, M, F, &gx, &gy);
    return rt_xf_launch(st, XF_FN_SWIGLU_BWD, gx, gy, 128u, 1u, 0u, params, "XFORM_SWIGLU_BWD",
                        errcode, errbuf, errsz);
}

/* Elements spanned by a head-layout view (layout 0 = BSHD with token stride ld, 1 = BHSD packed). */
static bool rt_xf_head_extent(int layout, int B, int S, int H, int Dh, int ld, int64_t *out) {
    int64_t hd = 0, tokens = 0, a = 0;
    if (!rt_xf_mul(H, Dh, &hd) || !rt_xf_mul(B, S, &tokens)) return false;
    if (layout == 0) {
        if (ld < hd || !rt_xf_mul(tokens - 1, ld, &a) || __builtin_add_overflow(a, hd, out)) return false;
        return true;
    }
    return rt_xf_mul(tokens, hd, out);
}

/* XFORM_ROPE_FWD|BWD in0 in1 in2 out0 out1 out2 cos sin B S H Dh n_rot in_layout in_ld out_layout out_ld
 *                    pos_ptr pos_off */
static bool rt_xf_rope(RtState *st, bool bwd, char **toks, int ntoks, char *errcode, char *errbuf, size_t errsz) {
    if (ntoks != 3 + 19) {
        XF_ERR("ERR_PARSE", "XFORM_ROPE_FWD/BWD expects 19 args");
        return false;
    }
    XF_PARSE_ARGS(8)
    XfArg pos;
    if (!rt_xf_arg(st, toks[20], &pos, errcode, errbuf, errsz)) return false;
    int B = 0, S = 0, H = 0, Dh = 0, n_rot = 0, il = 0, ild = 0, ol = 0, old = 0, pos_off = 0;
    if (!rt_xf_int(toks[11], 1, XF_MAX_DIM, &B) || !rt_xf_int(toks[12], 1, XF_MAX_DIM, &S) ||
        !rt_xf_int(toks[13], 1, XF_MAX_DIM, &H) || !rt_xf_int(toks[14], 2, 65536, &Dh) || (Dh & 1) ||
        !rt_xf_int(toks[15], 0, 3, &n_rot) || !rt_xf_int(toks[16], 0, 1, &il) ||
        !rt_xf_int(toks[17], 0, XF_MAX_DIM, &ild) || !rt_xf_int(toks[18], 0, 1, &ol) ||
        !rt_xf_int(toks[19], 0, XF_MAX_DIM, &old) || !rt_xf_int(toks[21], -1000000000, 1000000000, &pos_off)) {
        XF_ERR("ERR_PARSE", "XFORM_ROPE: bad B/S/H/Dh/n_rot/layout/ld/pos_off (Dh even)");
        return false;
    }
    int64_t ein = 0, eout = 0, total = 0;
    int half = Dh / 2;
    if (!rt_xf_head_extent(il, B, S, H, Dh, ild, &ein) || !rt_xf_head_extent(ol, B, S, H, Dh, old, &eout) ||
        !rt_xf_mul((int64_t)B * S, (int64_t)H * half, &total) || total > (int64_t)INT_MAX * 256) {
        XF_ERR("ERR_INVALID_ARG", "XFORM_ROPE: bad layout extents (BSHD needs ld >= H*Dh)");
        return false;
    }
    int ngroups = 0;
    for (int g = 0; g < 3; ++g) {
        if (A[g].present != A[3 + g].present) {
            XF_ERR("ERR_INVALID_ARG", "XFORM_ROPE: group %d needs both in and out", g);
            return false;
        }
        if (!rt_xf_need(&A[g], false, XF_FLOAT, ein, "rope in", errcode, errbuf, errsz) ||
            !rt_xf_need(&A[3 + g], false, XF_FLOAT, eout, "rope out", errcode, errbuf, errsz))
            return false;
        if (A[g].present) {
            ngroups = g + 1;
            if (A[g].dt != A[0].dt || A[3 + g].dt != A[3].dt) {
                XF_ERR("ERR_DTYPE", "XFORM_ROPE: all groups must share in/out dtypes");
                return false;
            }
        }
    }
    if (ngroups == 0 || !A[0].present) {
        XF_ERR("ERR_INVALID_ARG", "XFORM_ROPE: group 0 required");
        return false;
    }
    int P = 0;
    bool need_tab = n_rot > 0;
    if (need_tab) {
        if (!rt_xf_need(&A[6], true, XF_F32, half, "cos", errcode, errbuf, errsz) ||
            !rt_xf_need(&A[7], true, XF_F32, half, "sin", errcode, errbuf, errsz))
            return false;
        int64_t pc = A[6].avail / half, ps = A[7].avail / half;
        int64_t pp = pc < ps ? pc : ps;
        P = (int)(pp > INT_MAX ? INT_MAX : pp);
        if (!pos.present && ((int64_t)pos_off < 0 || (int64_t)pos_off + S > P)) {
            XF_ERR("ERR_INVALID_ARG", "XFORM_ROPE: positions [%d, %d) exceed cos/sin table rows %d",
                   pos_off, pos_off + S, P);
            return false;
        }
    }
    if (!rt_xf_need(&pos, false, XF_I32, 1, "pos_ptr", errcode, errbuf, errsz)) return false;
    /* Outputs must be disjoint from every other tensor; out_g may equal in_g exactly (in-place rotation)
     * only when both views share one layout/stride, since each thread then reads and writes its own pair. */
    for (int g = 0; g < 3; ++g) {
        if (!A[3 + g].present) continue;
        for (int h = 0; h < 8; ++h) {
            if (h == 3 + g) continue;
            int64_t eh = h < 3 ? ein : (h < 6 ? eout : A[h].avail);
            bool strided = ol == 0 && ((h >= 3 && h < 6) || (h < 3 && il == 0 && ild == old));
            bool hit = strided ? rt_xf_strided_overlap(&A[3 + g], &A[h], old, (int64_t)H * Dh, (int64_t)B * S)
                               : rt_xf_overlaps(&A[3 + g], eout, &A[h], eh);
            if (!hit) continue;
            bool inplace = (h == g) && A[3 + g].ptr == A[g].ptr && il == ol && (il == 1 || ild == old) &&
                           rt_dtype_size(A[3 + g].dt) == rt_dtype_size(A[g].dt);
            if (!inplace) {
                XF_ERR("ERR_INVALID_ARG", "XFORM_ROPE: out%d overlaps tensor %d (only exact same-layout in-place is safe)",
                       g, h);
                return false;
            }
        }
        if (rt_xf_overlaps(&A[3 + g], eout, &pos, 1)) {
            XF_ERR("ERR_INVALID_ARG", "XFORM_ROPE: out%d overlaps pos_ptr", g);
            return false;
        }
    }
    if (!rt_cuda_ensure_xform_mod(st, errcode, errbuf, errsz)) return false;
    int dt = rt_xf_bit(&A[0], 0) | rt_xf_bit(&A[3], 1);
    float sign = bwd ? -1.0f : 1.0f;
    CUdeviceptr p[8];
    for (int i = 0; i < 8; ++i) p[i] = rt_xf_p(&A[i]);
    CUdeviceptr pp = rt_xf_p(&pos);
    /* bf16 -> bf16 with 8-pair vectors that stay 16-byte aligned: the vectorized per-token kernel (same bits). */
    bool v8 = dt == 3 && (half & 7) == 0 && (int64_t)B * S <= INT_MAX && (int64_t)H * (half >> 3) <= INT_MAX &&
              (il == 1 || (ild & 7) == 0) && (ol == 1 || (old & 7) == 0) && (!need_tab || ((p[6] | p[7]) & 15u) == 0u);
    for (int g = 0; g < 3 && v8; ++g)
        if (A[g].present && ((p[g] | p[3 + g]) & 15u)) v8 = false;
    if (v8) {
        void *pv[20] = {&p[0], &p[1], &p[2], &p[3], &p[4], &p[5], &p[6], &p[7], &S, &H, &Dh,
                        &n_rot, &il, &ild, &ol, &old, &pp, &pos_off, &P, &sign};
        return rt_xf_launch(st, XF_FN_ROPE_BF16_V8, (unsigned)((int64_t)B * S), (unsigned)ngroups, 128u, 1u, 0u, pv,
                            "XFORM_ROPE", errcode, errbuf, errsz);
    }
    void *params[24] = {&p[0], &p[1], &p[2], &p[3], &p[4], &p[5], &p[6], &p[7], &B, &S, &H, &Dh,
                        &n_rot, &il, &ild, &ol, &old, &pp, &pos_off, &P, &sign, &dt};
    /* Four rotation pairs per thread with the same per-element PTX operations as the scalar kernel. */
    bool vec = Dh % 8 == 0 && total / 4 < (1ll << 31) && (il == 1 || ild % 4 == 0) && (ol == 1 || old % 4 == 0);
    for (int i = 0; i < 8; ++i) vec = vec && rt_xf_al4(&A[i]);
    if (vec)
        return rt_xf_launch_hot(st, XF_HOT_ROPE, (unsigned)((total / 4 + 255) / 256), (unsigned)ngroups,
                                256u, 1u, params, "XFORM_ROPE", errcode, errbuf, errsz);
    unsigned gx = (unsigned)((total + 255) / 256);
    return rt_xf_launch(st, XF_FN_ROPE, gx, (unsigned)ngroups, 256u, 1u, 0u, params, "XFORM_ROPE",
                        errcode, errbuf, errsz);
}

/* XFORM_KV_APPEND qkv bias q_out kcache vcache cos sin pos_ptr B S H Hkv Dh max_seq ld rope */
static bool rt_xf_kv_append(RtState *st, char **toks, int ntoks, char *errcode, char *errbuf, size_t errsz) {
    if (ntoks != 3 + 16) {
        XF_ERR("ERR_PARSE", "XFORM_KV_APPEND expects 16 args");
        return false;
    }
    XF_PARSE_ARGS(8)
    int B = 0, S = 0, H = 0, Hkv = 0, Dh = 0, max_seq = 0, ld = 0, rope = 0;
    if (!rt_xf_int(toks[11], 1, XF_MAX_DIM, &B) || !rt_xf_int(toks[12], 1, XF_MAX_DIM, &S) ||
        !rt_xf_int(toks[13], 1, 65536, &H) || !rt_xf_int(toks[14], 1, 65536, &Hkv) ||
        !rt_xf_int(toks[15], 2, 65536, &Dh) || (Dh & 1) || !rt_xf_int(toks[16], 1, XF_MAX_DIM, &max_seq) ||
        !rt_xf_int(toks[17], 1, XF_MAX_DIM, &ld) || !rt_xf_int(toks[18], 0, 1, &rope) || (H % Hkv) != 0) {
        XF_ERR("ERR_PARSE", "XFORM_KV_APPEND: bad B/S/H/Hkv/Dh/max_seq/ld/rope (H %% Hkv == 0, Dh even)");
        return false;
    }
    int64_t cols = (int64_t)(H + 2 * Hkv) * Dh, ext = 0, qn = 0, cn = 0, total = 0;
    if ((int64_t)B * S > INT_MAX || cols > ld || !rt_xf_strided_extent(B * S, (int)cols, ld, &ext) ||
        !rt_xf_mul((int64_t)B * S, (int64_t)H * Dh, &qn) ||
        !rt_xf_mul((int64_t)B * Hkv, (int64_t)max_seq * Dh, &cn) ||
        !rt_xf_mul((int64_t)B * S, (int64_t)(H + 2 * Hkv) * (Dh / 2), &total)) {
        XF_ERR("ERR_INVALID_ARG", "XFORM_KV_APPEND: bad extents (ld >= (H+2*Hkv)*Dh)");
        return false;
    }
    if (!rt_xf_need(&A[0], true, XF_FLOAT, ext, "qkv", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[1], false, XF_FLOAT, cols, "qkv_bias", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[2], true, XF_FLOAT, qn, "q_out", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[3], true, XF_FLOAT, cn, "kcache", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[4], true, XF_FLOAT, cn, "vcache", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[7], false, XF_I32, 1, "pos_ptr", errcode, errbuf, errsz))
        return false;
    int P = 0;
    if (rope) {
        int half = Dh / 2;
        if (!rt_xf_need(&A[5], true, XF_F32, half, "cos", errcode, errbuf, errsz) ||
            !rt_xf_need(&A[6], true, XF_F32, half, "sin", errcode, errbuf, errsz))
            return false;
        int64_t pc = A[5].avail / half, ps = A[6].avail / half;
        int64_t pp = pc < ps ? pc : ps;
        P = (int)(pp > INT_MAX ? INT_MAX : pp);
    }
    {
        const XfArg *outs[3] = {&A[2], &A[3], &A[4]}, *ins[5] = {&A[0], &A[1], &A[5], &A[6], &A[7]};
        int64_t no[3] = {qn, cn, cn}, ni[5] = {ext, cols, A[5].avail, A[6].avail, 1};
        if (!rt_xf_check_disjoint("XFORM_KV_APPEND", outs, no, 3, ins, ni, 5, errcode, errbuf, errsz)) return false;
    }
    if (!rt_cuda_ensure_xform_mod(st, errcode, errbuf, errsz)) return false;
    int dt = rt_xf_bit(&A[0], 0) | rt_xf_bit(&A[1], 1) | rt_xf_bit(&A[2], 2) | rt_xf_bit(&A[3], 3) |
             rt_xf_bit(&A[4], 4);
    CUdeviceptr p[8];
    for (int i = 0; i < 8; ++i) p[i] = rt_xf_p(&A[i]);
    void *params[18] = {&p[0], &p[1], &p[2], &p[3], &p[4], &p[5], &p[6], &p[7], &B, &S, &H, &Hkv, &Dh,
                        &max_seq, &ld, &rope, &P, &dt};
    unsigned gx = (unsigned)((total + 255) / 256);
    return rt_xf_launch(st, XF_FN_KV_APPEND, gx, 1u, 256u, 1u, 0u, params, "XFORM_KV_APPEND",
                        errcode, errbuf, errsz);
}

/* XFORM_DECODE_ATTN q kcache vcache out pos_ptr B S H Hkv Dh max_seq scale */
static bool rt_xf_decode_attn(RtState *st, char **toks, int ntoks, char *errcode, char *errbuf, size_t errsz) {
    if (ntoks != 3 + 12) {
        XF_ERR("ERR_PARSE", "XFORM_DECODE_ATTN expects 12 args");
        return false;
    }
    XF_PARSE_ARGS(5)
    int B = 0, S = 0, H = 0, Hkv = 0, Dh = 0, max_seq = 0;
    double scale = 1.0;
    if (!rt_xf_int(toks[8], 1, XF_MAX_DIM, &B) || !rt_xf_int(toks[9], 1, XF_MAX_DIM, &S) ||
        !rt_xf_int(toks[10], 1, 65536, &H) || !rt_xf_int(toks[11], 1, 65536, &Hkv) ||
        !rt_xf_int(toks[12], 1, 256, &Dh) || !rt_xf_int(toks[13], 1, 8192, &max_seq) ||
        !rt_xf_f64(toks[14], &scale) || !isfinite((float)scale) || (H % Hkv) != 0) {
        XF_ERR("ERR_PARSE", "XFORM_DECODE_ATTN: bad B/S/H/Hkv/Dh/max_seq/scale (Dh <= 256, max_seq <= 8192)");
        return false;
    }
    int64_t blocks = 0, qn = 0, cn = 0;
    if (!rt_xf_mul((int64_t)B * S, H, &blocks) || blocks > INT_MAX ||
        !rt_xf_mul((int64_t)B * S, (int64_t)H * Dh, &qn) ||
        !rt_xf_mul((int64_t)B * Hkv, (int64_t)max_seq * Dh, &cn)) {
        XF_ERR("ERR_INVALID_ARG", "XFORM_DECODE_ATTN: shape overflow");
        return false;
    }
    if (!rt_xf_need(&A[0], true, XF_FLOAT, qn, "q", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[1], true, XF_FLOAT, cn, "kcache", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[2], true, XF_FLOAT, cn, "vcache", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[3], true, XF_FLOAT, qn, "out", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[4], false, XF_I32, 1, "pos_ptr", errcode, errbuf, errsz))
        return false;
    const char *verb = "XFORM_DECODE_ATTN";
    if (!rt_xf_check_exact_alias(verb, &A[3], qn, &A[0], qn, true, errcode, errbuf, errsz) ||
        !rt_xf_check_exact_alias(verb, &A[3], qn, &A[1], cn, false, errcode, errbuf, errsz) ||
        !rt_xf_check_exact_alias(verb, &A[3], qn, &A[2], cn, false, errcode, errbuf, errsz) ||
        !rt_cuda_ensure_xform_mod(st, errcode, errbuf, errsz)) return false;
    int tpk = 32;
    if (Dh < 32) {
        tpk = 1;
        while (tpk < Dh) tpk <<= 1;
    }
    unsigned bx = 128u;
    unsigned smem = (unsigned)(max_seq + 32 + (Dh > (int)bx ? Dh : (int)bx)) * 4u;
    int dt = rt_xf_bit(&A[0], 0) | rt_xf_bit(&A[1], 1) | rt_xf_bit(&A[2], 2) | rt_xf_bit(&A[3], 3);
    float fs = (float)scale;
    CUdeviceptr p0 = A[0].ptr, p1 = A[1].ptr, p2 = A[2].ptr, p3 = A[3].ptr, p4 = rt_xf_p(&A[4]);
    void *params[14] = {&p0, &p1, &p2, &p3, &p4, &B, &S, &H, &Hkv, &Dh, &max_seq, &fs, &tpk, &dt};
    return rt_xf_launch(st, XF_FN_DECODE_ATTN, (unsigned)blocks, 1u, bx, 1u, smem, params,
                        "XFORM_DECODE_ATTN", errcode, errbuf, errsz);
}

/* XFORM_EMBED_FWD table ids pos_table out N D S ids_ld pos_ptr [V P]
 * V / P = table / pos_table rows (0 or omitted: rows remaining in the slot after the offset). */
static bool rt_xf_embed_fwd(RtState *st, char **toks, int ntoks, char *errcode, char *errbuf, size_t errsz) {
    if (ntoks != 3 + 9 && ntoks != 3 + 11) {
        XF_ERR("ERR_PARSE", "XFORM_EMBED_FWD expects 9 or 11 args");
        return false;
    }
    int Vx = 0, Px = 0;
    if (ntoks == 3 + 11 && (!rt_xf_int(toks[12], 0, XF_MAX_DIM, &Vx) || !rt_xf_int(toks[13], 0, XF_MAX_DIM, &Px))) {
        XF_ERR("ERR_PARSE", "XFORM_EMBED_FWD: bad V/P");
        return false;
    }
    XF_PARSE_ARGS(4)
    XfArg pos;
    if (!rt_xf_arg(st, toks[11], &pos, errcode, errbuf, errsz)) return false;
    int N = 0, D = 0, S = 0, ids_ld = 0;
    int64_t ND = 0;
    if (!rt_xf_int(toks[7], 1, XF_MAX_DIM, &N) || !rt_xf_int(toks[8], 1, XF_MAX_DIM, &D) ||
        !rt_xf_int(toks[9], 1, XF_MAX_DIM, &S) || !rt_xf_int(toks[10], 1, XF_MAX_DIM, &ids_ld) || (N % S) != 0 ||
        !rt_xf_mul(N, D, &ND)) {
        XF_ERR("ERR_PARSE", "XFORM_EMBED_FWD: bad N/D/S/ids_ld (N %% S == 0)");
        return false;
    }
    if (!rt_xf_need(&A[0], true, XF_FLOAT, D, "table", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[1], true, XF_IDX, 1, "ids", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[2], false, XF_FLOAT, D, "pos_table", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[3], true, XF_FLOAT, ND, "out", errcode, errbuf, errsz) ||
        !rt_xf_need(&pos, false, XF_I32, 1, "pos_ptr", errcode, errbuf, errsz))
        return false;
    int64_t vv = A[0].avail / D, pp = A[2].present ? A[2].avail / D : 0;
    if ((Vx > 0 && Vx > vv) || (Px > 0 && Px > pp)) {
        XF_ERR("ERR_INVALID_ARG", "XFORM_EMBED_FWD: V/P exceed the table slots");
        return false;
    }
    if (Vx > 0) vv = Vx;
    if (Px > 0) pp = Px;
    int V = (int)(vv > XF_MAX_DIM ? XF_MAX_DIM : vv), P = (int)(pp > XF_MAX_DIM ? XF_MAX_DIM : pp);
    int64_t T = A[1].avail;
    {
        const XfArg *outs[1] = {&A[3]}, *ins[3] = {&A[0], &A[1], &A[2]};
        int64_t no[1] = {ND}, ni[3] = {(int64_t)V * D, T, (int64_t)P * D};
        if (!rt_xf_check_disjoint("XFORM_EMBED_FWD", outs, no, 1, ins, ni, 3, errcode, errbuf, errsz)) return false;
    }
    if (!rt_cuda_ensure_xform_mod(st, errcode, errbuf, errsz)) return false;
    int dt = rt_xf_bit(&A[0], 0) | rt_xf_bit(&A[1], 1) | rt_xf_bit(&A[2], 2) | rt_xf_bit(&A[3], 3);
    CUdeviceptr p0 = A[0].ptr, p1 = A[1].ptr, p2 = rt_xf_p(&A[2]), p3 = A[3].ptr, p4 = rt_xf_p(&pos);
    void *params[13] = {&p0, &p1, &p2, &p3, &N, &D, &S, &ids_ld, &V, &P, &T, &p4, &dt};
    unsigned gx = (unsigned)(((int64_t)D + 127) / 128);
    unsigned gy = (unsigned)(N < 65535 ? N : 65535);
    return rt_xf_launch(st, XF_FN_EMBED_FWD, gx, gy, 128u, 1u, 0u, params, "XFORM_EMBED_FWD",
                        errcode, errbuf, errsz);
}

/* Deterministic embedding backward module (RT_CUDA_XFORM_DET_PTX): loaded on the first XFORM_EMBED_BWD under
 * SET_DETERMINISTIC 1 (outside capture) into this session's st->cu.xform_det_mod, unloaded at CUDA teardown. */
static bool rt_xf_det_embed_fn(RtState *st, CUfunction *out, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.xform_det_mod && st->cu.xform_det_fn) {
        *out = st->cu.xform_det_fn;
        return true;
    }
    if (st->cu.is_capturing) {
        rt_cgraph_mark_failed(st);
        XF_ERR("ERR_INVALID_ARG", "deterministic XFORM_EMBED_BWD kernel not loaded yet: run it once under "
               "SET_DETERMINISTIC 1 before CGRAPH_BEGIN");
        return false;
    }
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    (void)out;
    XF_ERR("ERR_NO_CUDA", "deterministic XFORM_EMBED_BWD built without generated PTX overlay");
    return false;
#else
    CUmodule mod = NULL;
    CUfunction fn = NULL;
    CUresult r = st->cu.cuModuleLoadDataEx(&mod, RT_CUDA_XFORM_DET_PTX, 0, NULL, NULL);
    if (r == CUDA_SUCCESS && mod) r = st->cu.cuModuleGetFunction(&fn, mod, "alien_xf_embed_bwd_det");
    if (r != CUDA_SUCCESS || !mod || !fn) {
        if (mod) st->cu.cuModuleUnload(mod);
        XF_ERR("ERR_CUDA", "deterministic XFORM_EMBED_BWD module load failed: %d", (int)r);
        return false;
    }
    st->cu.xform_det_mod = mod;
    st->cu.xform_det_fn = fn;
    *out = fn;
    return true;
#endif
}

/* XFORM_EMBED_BWD dout ids dtable N D S ids_ld accum [V]
 * V = dtable rows (0 or omitted: rows remaining in the slot; accum 0 zeroes exactly V*D elements).
 * SET_DETERMINISTIC 1 replaces the atomic scatter with alien_xf_embed_bwd_det (each element summed in ascending
 * token order); the default path is unchanged. */
static bool rt_xf_embed_bwd(RtState *st, char **toks, int ntoks, char *errcode, char *errbuf, size_t errsz) {
    if (ntoks != 3 + 8 && ntoks != 3 + 9) {
        XF_ERR("ERR_PARSE", "XFORM_EMBED_BWD expects 8 or 9 args");
        return false;
    }
    int Vx = 0;
    if (ntoks == 3 + 9 && !rt_xf_int(toks[11], 0, XF_MAX_DIM, &Vx)) {
        XF_ERR("ERR_PARSE", "XFORM_EMBED_BWD: bad V");
        return false;
    }
    XF_PARSE_ARGS(3)
    int N = 0, D = 0, S = 0, ids_ld = 0, accum = 0;
    int64_t ND = 0, ids_ext = 0;
    if (!rt_xf_int(toks[6], 1, XF_MAX_DIM, &N) || !rt_xf_int(toks[7], 1, XF_MAX_DIM, &D) ||
        !rt_xf_int(toks[8], 1, XF_MAX_DIM, &S) || !rt_xf_int(toks[9], 1, XF_MAX_DIM, &ids_ld) ||
        !rt_xf_int(toks[10], 0, 1, &accum) || (N % S) != 0 || !rt_xf_mul(N, D, &ND) ||
        !rt_xf_strided_extent(N / S, S, ids_ld, &ids_ext)) {
        XF_ERR("ERR_PARSE", "XFORM_EMBED_BWD: bad N/D/S/ids_ld/accum");
        return false;
    }
    if (!rt_xf_need(&A[0], true, XF_FLOAT, ND, "dout", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[1], true, XF_IDX, ids_ext, "ids", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[2], true, XF_F32, D, "dtable", errcode, errbuf, errsz))
        return false;
    int64_t vv = A[2].avail / D;
    if (Vx > 0 && Vx > vv) {
        XF_ERR("ERR_INVALID_ARG", "XFORM_EMBED_BWD: V exceeds the dtable slot");
        return false;
    }
    if (Vx > 0) vv = Vx;
    int V = (int)(vv > XF_MAX_DIM ? XF_MAX_DIM : vv);
    {
        const XfArg *outs[1] = {&A[2]}, *ins[2] = {&A[0], &A[1]};
        int64_t no[1] = {(int64_t)V * D}, ni[2] = {ND, ids_ext};
        if (!rt_xf_check_disjoint("XFORM_EMBED_BWD", outs, no, 1, ins, ni, 2, errcode, errbuf, errsz)) return false;
    }
    if (!rt_cuda_ensure_xform_mod(st, errcode, errbuf, errsz)) return false;
    CUfunction det_fn = NULL;
    if (st->deterministic && !rt_xf_det_embed_fn(st, &det_fn, errcode, errbuf, errsz)) return false;
    if (!accum && !rt_xf_memset0(st, &A[2], (int64_t)V * D, errcode, errbuf, errsz)) return false;
    int dt = rt_xf_bit(&A[0], 0) | rt_xf_bit(&A[1], 1);
    CUdeviceptr p0 = A[0].ptr, p1 = A[1].ptr, p2 = A[2].ptr;
    void *params[9] = {&p0, &p1, &p2, &N, &D, &S, &ids_ld, &V, &dt};
    unsigned gx = (unsigned)(((int64_t)D + 127) / 128);
    if (det_fn) {
        /* One CTA per 32 dtable rows x 128 columns (grid-stride over V beyond 65535 row blocks). */
        unsigned dy = (unsigned)(((int64_t)V + 31) / 32 < 65535 ? ((int64_t)V + 31) / 32 : 65535);
        bool ok = true;
        if (dy > 0u) {
            CUresult r = st->cu.cuLaunchKernel(det_fn, gx, dy, 1u, 128u, 1u, 1u, 0u, st->cu.stream, params, NULL);
            if (r != CUDA_SUCCESS) {
                rt_cgraph_mark_failed(st);
                XF_ERR("ERR_CUDA", "XFORM_EMBED_BWD (deterministic) launch failed: %d", (int)r);
                ok = false;
            } else {
                st->cuda_launches++;
                st->cu.xform_det_launches++;
            }
        }
        return rt_xf_launch_after_write(st, ok, !accum);
    }
    unsigned gy = (unsigned)(N < 65535 ? N : 65535);
    bool ok = rt_xf_launch(st, XF_FN_EMBED_BWD, gx, gy, 128u, 1u, 0u, params, "XFORM_EMBED_BWD",
                           errcode, errbuf, errsz);
    return rt_xf_launch_after_write(st, ok, !accum);
}

/* XFORM_POS_ADVANCE pos inc | XFORM_POS_SET pos value (graph-capturable memset) */
static bool rt_xf_pos(RtState *st, bool set, char **toks, int ntoks, char *errcode, char *errbuf, size_t errsz) {
    if (ntoks != 5) {
        XF_ERR("ERR_PARSE", "%s expects 2 args", set ? "XFORM_POS_SET" : "XFORM_POS_ADVANCE");
        return false;
    }
    XfArg pos;
    int v = 0;
    if (!rt_xf_arg(st, toks[3], &pos, errcode, errbuf, errsz)) return false;
    if (!rt_xf_int(toks[4], set ? 0 : -1000000000, 1000000000, &v)) {
        XF_ERR("ERR_PARSE", "pos: bad value");
        return false;
    }
    if (!rt_xf_need(&pos, true, XF_I32, 1, "pos", errcode, errbuf, errsz)) return false;
    if (!rt_cuda_ensure_xform_mod(st, errcode, errbuf, errsz)) return false;
    if (set) {
        if (!st->cu.cuMemsetD32Async ||
            st->cu.cuMemsetD32Async(pos.ptr, (unsigned int)v, 1, st->cu.stream) != CUDA_SUCCESS) {
            rt_cgraph_mark_failed(st);
            XF_ERR("ERR_CUDA", "XFORM_POS_SET memset failed");
            return false;
        }
        return true;
    }
    CUdeviceptr p0 = pos.ptr;
    void *params[2] = {&p0, &v};
    return rt_xf_launch(st, XF_FN_POS_ADVANCE, 1u, 1u, 32u, 1u, 0u, params, "XFORM_POS_ADVANCE",
                        errcode, errbuf, errsz);
}

/* Optimizer state must be >= 8 f32 elements at an 8-byte aligned address (holds two f64 powers). */
static bool rt_xf_need_state(const XfArg *s, char *errcode, char *errbuf, size_t errsz) {
    if (!rt_xf_need(s, true, XF_F32, 8, "state", errcode, errbuf, errsz)) return false;
    if ((s->ptr & 7u) != 0) {
        XF_ERR("ERR_INVALID_ARG", "optimizer state must be 8-byte aligned (even element offset)");
        return false;
    }
    return true;
}

/* XFORM_OPT_BEGIN state lr b1 b2 */
static bool rt_xf_opt_begin(RtState *st, char **toks, int ntoks, char *errcode, char *errbuf, size_t errsz) {
    if (ntoks != 3 + 4) {
        XF_ERR("ERR_PARSE", "XFORM_OPT_BEGIN expects 4 args");
        return false;
    }
    XfArg s;
    double lr = 0, b1 = 0, b2 = 0;
    if (!rt_xf_arg(st, toks[3], &s, errcode, errbuf, errsz)) return false;
    if (!rt_xf_f64(toks[4], &lr) || !rt_xf_f64(toks[5], &b1) || !rt_xf_f64(toks[6], &b2) ||
        !(lr >= 0.0) || !(b1 >= 0.0 && b1 < 1.0) || !(b2 >= 0.0 && b2 < 1.0)) {
        XF_ERR("ERR_PARSE", "XFORM_OPT_BEGIN: bad lr/b1/b2 (lr >= 0, 0 <= beta < 1)");
        return false;
    }
    if (!rt_xf_need_state(&s, errcode, errbuf, errsz)) return false;
    if (!rt_cuda_ensure_xform_mod(st, errcode, errbuf, errsz)) return false;
    CUdeviceptr p0 = s.ptr;
    void *params[4] = {&p0, &lr, &b1, &b2};
    return rt_xf_launch(st, XF_FN_OPT_BEGIN, 1u, 1u, 32u, 1u, 0u, params, "XFORM_OPT_BEGIN",
                        errcode, errbuf, errsz);
}

/* XFORM_GRAD_SUMSQ grad n state */
static bool rt_xf_grad_sumsq(RtState *st, char **toks, int ntoks, char *errcode, char *errbuf, size_t errsz) {
    if (ntoks != 3 + 3) {
        XF_ERR("ERR_PARSE", "XFORM_GRAD_SUMSQ expects 3 args");
        return false;
    }
    XfArg g, s;
    int64_t n = 0;
    if (!rt_xf_arg(st, toks[3], &g, errcode, errbuf, errsz) || !rt_xf_arg(st, toks[5], &s, errcode, errbuf, errsz))
        return false;
    if (!rt_parse_i64(toks[4], &n) || n < 0) {
        XF_ERR("ERR_PARSE", "XFORM_GRAD_SUMSQ: bad n");
        return false;
    }
    if (!rt_xf_need(&g, true, XF_F32, n, "grad", errcode, errbuf, errsz) ||
        !rt_xf_need_state(&s, errcode, errbuf, errsz) ||
        !rt_xf_check_exact_alias("XFORM_GRAD_SUMSQ", &s, 8, &g, n, false, errcode, errbuf, errsz) ||
        !rt_cuda_ensure_xform_mod(st, errcode, errbuf, errsz)) return false;
    CUdeviceptr p0 = g.ptr, p1 = s.ptr;
    void *params[3] = {&p0, &n, &p1};
    int64_t want = (n + 255) / 256, cap = 2 * (int64_t)st->cu.xform_sm_count;
    unsigned gx = (unsigned)(want < cap ? (want < 1 ? 1 : want) : cap);
    return rt_xf_launch(st, XF_FN_GRAD_SUMSQ, gx, 1u, 256u, 1u, 0u, params, "XFORM_GRAD_SUMSQ",
                        errcode, errbuf, errsz);
}

/* XFORM_ADAMW param grad m v shadow n state lr b1 b2 eps wd max_norm */
static bool rt_xf_adamw(RtState *st, char **toks, int ntoks, char *errcode, char *errbuf, size_t errsz) {
    if (ntoks != 3 + 13) {
        XF_ERR("ERR_PARSE", "XFORM_ADAMW expects 13 args");
        return false;
    }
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
        XF_ERR("ERR_PARSE", "XFORM_ADAMW: bad n/lr/b1/b2/eps/wd/max_norm");
        return false;
    }
    if (!rt_xf_need(&A[0], true, XF_F32, n, "param", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[1], true, XF_F32, n, "grad", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[2], true, XF_F32, n, "m", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[3], true, XF_F32, n, "v", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[4], false, XF_BF16, n, "shadow", errcode, errbuf, errsz) ||
        !rt_xf_need_state(&s, errcode, errbuf, errsz))
        return false;
    const char *verb = "XFORM_ADAMW";
    const XfArg *outs[] = {&A[0], &A[2], &A[3], &A[4]};
    for (int i = 0; i < 4; ++i) {
        if (!rt_xf_check_exact_alias(verb, outs[i], n, &s, 8, false, errcode, errbuf, errsz) ||
            !rt_xf_check_exact_alias(verb, outs[i], n, &A[1], n, true, errcode, errbuf, errsz)) return false;
        for (int j = 0; j < i; ++j) {
            if (!rt_xf_check_exact_alias(verb, outs[i], n, outs[j], n, false,
                                         errcode, errbuf, errsz)) return false;
        }
    }
    if (!rt_cuda_ensure_xform_mod(st, errcode, errbuf, errsz)) return false;
    float decay = (float)(1.0 - lr * wd), omb1 = (float)(1.0 - b1), fb2 = (float)b2, omb2 = (float)(1.0 - b2),
          feps = (float)eps, fmn = (float)mn;
    CUdeviceptr p0 = A[0].ptr, p1 = A[1].ptr, p2 = A[2].ptr, p3 = A[3].ptr, p4 = rt_xf_p(&A[4]), p5 = s.ptr;
    void *params[13] = {&p0, &p1, &p2, &p3, &p4, &n, &p5, &decay, &omb1, &fb2, &omb2, &feps, &fmn};
    int64_t want = (n + 255) / 256, cap = 8 * (int64_t)st->cu.xform_sm_count;
    unsigned gx = (unsigned)(want < cap ? (want < 1 ? 1 : want) : cap);
    return rt_xf_launch(st, XF_FN_ADAMW, gx, 1u, 256u, 1u, 0u, params, "XFORM_ADAMW", errcode, errbuf, errsz);
}

/* XFORM_CAST src dst n */
static bool rt_xf_cast(RtState *st, char **toks, int ntoks, char *errcode, char *errbuf, size_t errsz) {
    if (ntoks != 3 + 3) {
        XF_ERR("ERR_PARSE", "XFORM_CAST expects 3 args");
        return false;
    }
    XfArg a, b;
    int64_t n = 0;
    if (!rt_xf_arg(st, toks[3], &a, errcode, errbuf, errsz) || !rt_xf_arg(st, toks[4], &b, errcode, errbuf, errsz))
        return false;
    if (!rt_parse_i64(toks[5], &n) || n < 0) {
        XF_ERR("ERR_PARSE", "XFORM_CAST: bad n");
        return false;
    }
    if (!rt_xf_need(&a, true, XF_FLOAT, n, "src", errcode, errbuf, errsz) ||
        !rt_xf_need(&b, true, XF_FLOAT, n, "dst", errcode, errbuf, errsz) ||
        !rt_xf_check_exact_alias("XFORM_CAST", &b, n, &a, n, true, errcode, errbuf, errsz) ||
        !rt_cuda_ensure_xform_mod(st, errcode, errbuf, errsz)) return false;
    int dt = rt_xf_bit(&a, 0) | rt_xf_bit(&b, 1);
    CUdeviceptr p0 = a.ptr, p1 = b.ptr;
    void *params[4] = {&p0, &p1, &n, &dt};
    int64_t want = (n + 255) / 256, cap = 8 * (int64_t)st->cu.xform_sm_count;
    unsigned gx = (unsigned)(want < cap ? want : cap);
    return rt_xf_launch(st, XF_FN_CAST, gx, 1u, 256u, 1u, 0u, params, "XFORM_CAST", errcode, errbuf, errsz);
}

/* XFORM_ARGMAX logits ids N V ids_ld pos_ptr wr_off */
static bool rt_xf_argmax(RtState *st, char **toks, int ntoks, char *errcode, char *errbuf, size_t errsz) {
    if (ntoks != 3 + 7) {
        XF_ERR("ERR_PARSE", "XFORM_ARGMAX expects 7 args");
        return false;
    }
    XfArg lg, ids, pos;
    if (!rt_xf_arg(st, toks[3], &lg, errcode, errbuf, errsz) || !rt_xf_arg(st, toks[4], &ids, errcode, errbuf, errsz) ||
        !rt_xf_arg(st, toks[8], &pos, errcode, errbuf, errsz))
        return false;
    int N = 0, V = 0, ids_ld = 0, wr_off = 0;
    int64_t NV = 0, ext = 0;
    if (!rt_xf_int(toks[5], 1, XF_MAX_DIM, &N) || !rt_xf_int(toks[6], 1, XF_MAX_DIM, &V) ||
        !rt_xf_int(toks[7], 1, XF_MAX_DIM, &ids_ld) || !rt_xf_int(toks[9], -1000000000, 1000000000, &wr_off) ||
        !rt_xf_mul(N, V, &NV) || !rt_xf_strided_extent(N, ids_ld, ids_ld, &ext)) {
        XF_ERR("ERR_PARSE", "XFORM_ARGMAX: bad N/V/ids_ld/wr_off");
        return false;
    }
    if (!rt_xf_need(&lg, true, XF_FLOAT, NV, "logits", errcode, errbuf, errsz) ||
        !rt_xf_need(&ids, true, XF_IDX, ext, "ids", errcode, errbuf, errsz) ||
        !rt_xf_need(&pos, false, XF_I32, 1, "pos_ptr", errcode, errbuf, errsz) ||
        !rt_xf_check_exact_alias("XFORM_ARGMAX", &ids, ext, &pos, 1, false, errcode, errbuf, errsz) ||
        !rt_xf_check_exact_alias("XFORM_ARGMAX", &ids, ext, &lg, NV, false, errcode, errbuf, errsz) ||
        !rt_cuda_ensure_xform_mod(st, errcode, errbuf, errsz)) return false;
    int dt = rt_xf_bit(&lg, 0) | rt_xf_bit(&ids, 1);
    int T = ids_ld;
    CUdeviceptr p0 = lg.ptr, p1 = ids.ptr, p2 = rt_xf_p(&pos);
    int sk = rt_sk_argmax(st, p0, lg.dt == DT_BF16, p1, ids.dt == DT_I64, N, V, ids_ld, p2, wr_off, T,
                          errcode, errbuf, errsz); /* two-pass multi-block (rt_cuda_skinny_gemm.h) */
    if (sk != 0) return sk > 0;
    void *params[9] = {&p0, &p1, &N, &V, &ids_ld, &p2, &wr_off, &T, &dt};
    return rt_xf_launch(st, XF_FN_ARGMAX, (unsigned)N, 1u, 256u, 1u, 0u, params, "XFORM_ARGMAX",
                        errcode, errbuf, errsz);
}

/* XFORM_ZERO ptr n (graph-capturable async memset of n elements) */
static bool rt_xf_zero(RtState *st, char **toks, int ntoks, char *errcode, char *errbuf, size_t errsz) {
    if (ntoks != 5) {
        XF_ERR("ERR_PARSE", "XFORM_ZERO expects 2 args");
        return false;
    }
    XfArg a;
    int64_t n = 0;
    if (!rt_xf_arg(st, toks[3], &a, errcode, errbuf, errsz)) return false;
    if (!rt_parse_i64(toks[4], &n) || n < 0) {
        XF_ERR("ERR_PARSE", "XFORM_ZERO: bad n");
        return false;
    }
    if (!rt_xf_need(&a, true, XF_FLOAT | XF_IDX, n, "dst", errcode, errbuf, errsz)) return false;
    if (!rt_xf_memset0(st, &a, n, errcode, errbuf, errsz)) return false;
    if (!st->cu.is_capturing && a.slot) {
        rt_emb_hist_reset_handle(st, rt_slot_handle(st, a.slot), false);
    }
    return true;
}

/* Shared shape parsing/validation for the fused training attention verbs (head_dim 32).
 * BHSD tensors (q, k, v, dq, dk, dv) and token-major tensors (o, do) all hold B*H*S*32 elements. */
static bool rt_xf_attn_shape(char **toks, int at, int *B, int *H, int *S, float *scale, int *causal,
                             int64_t *n, int64_t *rows, char *errcode, char *errbuf, size_t errsz) {
    int Dh = 0;
    double sc = 1.0;
    if (!rt_xf_int(toks[at], 1, XF_MAX_DIM, B) || !rt_xf_int(toks[at + 1], 1, 65535, H) ||
        !rt_xf_int(toks[at + 2], 1, XF_MAX_DIM, S) || !rt_xf_int(toks[at + 3], 1, 4096, &Dh) ||
        !rt_xf_f64(toks[at + 4], &sc) || !isfinite((float)sc) || !rt_xf_int(toks[at + 5], 0, 1, causal)) {
        XF_ERR("ERR_PARSE", "attn: bad B/H/S/Dh/scale/causal");
        return false;
    }
    if (Dh != 32) {
        XF_ERR("ERR_INVALID_ARG", "attn: fused training attention supports head_dim 32 (got %d)", Dh);
        return false;
    }
    if ((int64_t)(*B) * (*H) > 65535 || !rt_xf_mul((int64_t)(*B) * (*H), *S, rows) || !rt_xf_mul(*rows, 32, n) ||
        ((int64_t)(*S) + 31) / 32 > (int64_t)65535 * 1024) {
        XF_ERR("ERR_INVALID_ARG", "attn: shape overflow (B*H <= 65535)");
        return false;
    }
    *scale = (float)sc;
    return true;
}

/* XFORM_ATTN_FWD q k v o lse B H S Dh scale causal */
static bool rt_xf_attn_fwd(RtState *st, char **toks, int ntoks, char *errcode, char *errbuf, size_t errsz) {
    if (ntoks != 3 + 11) {
        XF_ERR("ERR_PARSE", "XFORM_ATTN_FWD expects 11 args");
        return false;
    }
    XF_PARSE_ARGS(5)
    int B = 0, H = 0, S = 0, causal = 0;
    float scale = 1.0f;
    int64_t n = 0, rows = 0;
    if (!rt_xf_attn_shape(toks, 8, &B, &H, &S, &scale, &causal, &n, &rows, errcode, errbuf, errsz)) return false;
    if (!rt_xf_need(&A[0], true, XF_FLOAT, n, "q", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[1], true, XF_FLOAT, n, "k", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[2], true, XF_FLOAT, n, "v", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[3], true, XF_FLOAT, n, "o", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[4], true, XF_F32, rows, "lse", errcode, errbuf, errsz))
        return false;
    {
        const XfArg *outs[2] = {&A[3], &A[4]}, *ins[3] = {&A[0], &A[1], &A[2]};
        int64_t no[2] = {n, rows}, ni[3] = {n, n, n};
        if (!rt_xf_check_disjoint("XFORM_ATTN_FWD", outs, no, 2, ins, ni, 3, errcode, errbuf, errsz)) return false;
    }
    if (!rt_cuda_ensure_xform_mod(st, errcode, errbuf, errsz)) return false;
    int dt = rt_xf_bit(&A[0], 0) | rt_xf_bit(&A[1], 1) | rt_xf_bit(&A[2], 2) | rt_xf_bit(&A[3], 3);
    CUdeviceptr p0 = A[0].ptr, p1 = A[1].ptr, p2 = A[2].ptr, p3 = A[3].ptr, p4 = A[4].ptr;
    void *params[10] = {&p0, &p1, &p2, &p3, &p4, &H, &S, &scale, &causal, &dt};
    return rt_xf_launch(st, XF_FN_ATTN_FWD, (unsigned)(((int64_t)S + 31) / 32), (unsigned)(B * H), 256u, 1u, 0u, params,
                        "XFORM_ATTN_FWD", errcode, errbuf, errsz);
}

/* XFORM_ATTN_BWD q k v o do lse dsum dq dk dv B H S Dh scale causal (dsum: f32 [B*H*S] workspace) */
static bool rt_xf_attn_bwd(RtState *st, char **toks, int ntoks, char *errcode, char *errbuf, size_t errsz) {
    if (ntoks != 3 + 16) {
        XF_ERR("ERR_PARSE", "XFORM_ATTN_BWD expects 16 args");
        return false;
    }
    XfArg A[10];
    for (int ai = 0; ai < 10; ++ai)
        if (!rt_xf_arg(st, toks[3 + ai], &A[ai], errcode, errbuf, errsz)) return false;
    int B = 0, H = 0, S = 0, causal = 0;
    float scale = 1.0f;
    int64_t n = 0, rows = 0;
    if (!rt_xf_attn_shape(toks, 13, &B, &H, &S, &scale, &causal, &n, &rows, errcode, errbuf, errsz)) return false;
    static const char *const names[10] = {"q", "k", "v", "o", "do", "lse", "dsum", "dq", "dk", "dv"};
    for (int i = 0; i < 10; ++i) {
        bool stat = (i == 5 || i == 6);
        if (!rt_xf_need(&A[i], true, stat ? XF_F32 : XF_FLOAT, stat ? rows : n, names[i], errcode, errbuf, errsz))
            return false;
    }
    {
        const XfArg *outs[4] = {&A[7], &A[8], &A[9], &A[6]};
        const XfArg *ins[6] = {&A[0], &A[1], &A[2], &A[3], &A[4], &A[5]};
        int64_t no[4] = {n, n, n, rows}, ni[6] = {n, n, n, n, n, rows};
        if (!rt_xf_check_disjoint("XFORM_ATTN_BWD", outs, no, 4, ins, ni, 6, errcode, errbuf, errsz)) return false;
    }
    if (!rt_cuda_ensure_xform_mod(st, errcode, errbuf, errsz)) return false;
    int dt = rt_xf_bit(&A[0], 0) | rt_xf_bit(&A[1], 1) | rt_xf_bit(&A[2], 2) | rt_xf_bit(&A[3], 3) |
             rt_xf_bit(&A[4], 4) | rt_xf_bit(&A[7], 5) | rt_xf_bit(&A[8], 6) | rt_xf_bit(&A[9], 7);
    CUdeviceptr p[10];
    for (int i = 0; i < 10; ++i) p[i] = A[i].ptr;
    unsigned gx = (unsigned)(((int64_t)S + 31) / 32), gy = (unsigned)(B * H);
    void *pq[14] = {&p[0], &p[1], &p[2], &p[3], &p[4], &p[5], &p[6], &p[7], &H, &S, &scale, &causal, &dt};
    if (!rt_xf_launch(st, XF_FN_ATTN_BWD_DQ, gx, gy, 256u, 1u, 0u, pq, "XFORM_ATTN_BWD(dq)", errcode, errbuf, errsz))
        return false;
    void *pk[13] = {&p[0], &p[1], &p[2], &p[4], &p[5], &p[6], &p[8], &p[9], &H, &S, &scale, &causal, &dt};
    bool ok = rt_xf_launch(st, XF_FN_ATTN_BWD_DKDV, gx, gy, 256u, 1u, 0u, pk, "XFORM_ATTN_BWD(dkdv)",
                           errcode, errbuf, errsz);
    return rt_xf_launch_after_write(st, ok, true);
}

/* Matrix extent for a row-major [rows, cols] view with leading dimension ld. */
static bool rt_xf_mat_extent(int64_t rows, int64_t cols, int64_t ld, int64_t *out) {
    int64_t a = 0;
    if (rows <= 0 || cols <= 0 || ld < cols || !rt_xf_mul(rows - 1, ld, &a) || __builtin_add_overflow(a, cols, out))
        return false;
    return true;
}

static bool rt_xf_batch_extent(int64_t batch, int64_t stride, int64_t one, int64_t *out) {
    int64_t a = 0;
    if (stride < 0 || !rt_xf_mul(batch - 1, stride, &a) || __builtin_add_overflow(a, one, out)) return false;
    return true;
}

/* View metadata for the packed GEMM entry point. The parent slot owns storage. */
static RtSlot rt_xf_gemm_slot(const XfArg *arg) {
    return (RtSlot){.dtype = arg->dt, .numel = arg->avail, .is_cuda = true, .dev_ptr = arg->ptr,
                    .nbytes = (size_t)arg->avail * rt_dtype_size(arg->dt)};
}

/* Use the existing XFORM math policy (no TF32, fast BF16 heuristics) for both cuBLAS paths. */
static bool rt_xf_cublas_default_math(RtState *st) {
    return st->cublas.cublasSetMathMode &&
           st->cublas.cublasSetMathMode(st->cublas.handle, CUBLAS_DEFAULT_MATH) == CUBLAS_STATUS_SUCCESS;
}

static bool rt_xf_cublas_restore_math(RtState *st, bool changed,
                                      char *errcode, char *errbuf, size_t errsz) {
    if (!changed || st->cublas.cublasSetMathMode(st->cublas.handle, CUBLAS_PEDANTIC_MATH) == CUBLAS_STATUS_SUCCESS)
        return true;
    /* The session-wide handle state is no longer trustworthy, even under capture. */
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
    if (!ok) {
        if (errcode) snprintf(errcode, 64, "%s", "ERR_CUDA");
        rt_cgraph_mark_failed(st);
    }
    return ok;
}

static bool rt_xf_gemv_verb(RtState *st, char **toks, int ntoks,
                            char *errcode, char *errbuf, size_t errsz) {
    if (ntoks != 9) {
        XF_ERR("ERR_PARSE", "CUDA_BF16_GEMV expects x w y M N K");
        return false;
    }
    XF_PARSE_ARGS(3)
    int m = 0, n = 0, k = 0;
    if (!rt_xf_int(toks[6], 1, 8, &m) || !rt_xf_int(toks[7], 1, INT_MAX, &n) ||
        !rt_xf_int(toks[8], 1, INT_MAX, &k)) {
        XF_ERR("ERR_PARSE", "CUDA_BF16_GEMV: bad M/N/K");
        return false;
    }
    int64_t nx = (int64_t)m * k, nw = (int64_t)n * k, ny = (int64_t)m * n;
    if (!rt_xf_need(&A[0], true, XF_BF16, nx, "x", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[1], true, XF_BF16, nw, "w", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[2], true, XF_BF16, ny, "y", errcode, errbuf, errsz) ||
        !rt_xf_check_exact_alias("CUDA_BF16_GEMV", &A[2], ny, &A[0], nx, false, errcode, errbuf, errsz) ||
        !rt_xf_check_exact_alias("CUDA_BF16_GEMV", &A[2], ny, &A[1], nw, false, errcode, errbuf, errsz)) return false;
    int sk = m > 1 ? rt_sk_gemm(st, DT_BF16, DT_BF16, A[0].ptr, A[1].ptr, A[2].ptr, m, n, k, errcode, errbuf, errsz) : 0;
    if (sk != 0) return sk > 0;
    if (m > 1 && st->cublas.loaded)
        return rt_xf_gemm_packed(st, A, m, n, k, false, true, false, errcode, errbuf, errsz);
    return rt_xf_bf16_gemv(st, A, (unsigned)m, (unsigned)n, (unsigned)k, errcode, errbuf, errsz);
}

/* XFORM_GEMM A B C batch M N K ta tb lda ldb ldc sA sB sC alpha beta
 * Row-major C[z] = alpha * op(A[z]) @ op(B[z]) + beta * C[z]; ld/stride -1 = packed default.
 * Dtypes: f32 or f16 matching, or bf16 inputs with bf16/f32 output. */
static bool rt_xf_gemm(RtState *st, char **toks, int ntoks, char *errcode, char *errbuf, size_t errsz) {
    bool force_ieee = (ntoks == 3 + 18 && strcmp(toks[20], "ieee") == 0);
    if (ntoks != 3 + 17 && !force_ieee) {
        XF_ERR("ERR_PARSE", "XFORM_GEMM expects 17 args (optional 18th 'ieee')");
        return false;
    }
    XF_PARSE_ARGS(3)
    int64_t v[12];
    for (int i = 0; i < 12; ++i) {
        if (!rt_parse_i64(toks[6 + i], &v[i])) {
            XF_ERR("ERR_PARSE", "XFORM_GEMM: bad integer arg %d", i + 4);
            return false;
        }
    }
    double alpha = 1.0, beta = 0.0;
    if (!rt_xf_f64(toks[18], &alpha) || !rt_xf_f64(toks[19], &beta) ||
        !isfinite((float)alpha) || !isfinite((float)beta)) {
        XF_ERR("ERR_PARSE", "XFORM_GEMM: bad alpha/beta");
        return false;
    }
    int64_t batch = v[0], M = v[1], N = v[2], K = v[3];
    bool ta = v[4] != 0, tb = v[5] != 0;
    if (batch < 1 || M < 1 || N < 1 || K < 1 || batch > INT_MAX || M > INT_MAX || N > INT_MAX || K > INT_MAX) {
        XF_ERR("ERR_INVALID_ARG", "XFORM_GEMM: dims must be in [1, INT_MAX]");
        return false;
    }
    int64_t ar = ta ? K : M, ac = ta ? M : K, br = tb ? N : K, bc = tb ? K : N;
    int64_t lda = v[6] < 0 ? ac : v[6], ldb = v[7] < 0 ? bc : v[7], ldc = v[8] < 0 ? N : v[8];
    int64_t eA1 = 0, eB1 = 0, eC1 = 0, eA = 0, eB = 0, eC = 0;
    if (lda > INT_MAX || ldb > INT_MAX || ldc > INT_MAX || !rt_xf_mat_extent(ar, ac, lda, &eA1) ||
        !rt_xf_mat_extent(br, bc, ldb, &eB1) || !rt_xf_mat_extent(M, N, ldc, &eC1)) {
        XF_ERR("ERR_INVALID_ARG", "XFORM_GEMM: bad leading dimensions");
        return false;
    }
    int64_t sA = v[9] < 0 ? eA1 : v[9], sB = v[10] < 0 ? eB1 : v[10], sC = v[11] < 0 ? eC1 : v[11];
    if (batch > 1 && sC < eC1) {
        XF_ERR("ERR_INVALID_ARG", "XFORM_GEMM: C batch stride overlaps");
        return false;
    }
    if (!rt_xf_batch_extent(batch, sA, eA1, &eA) || !rt_xf_batch_extent(batch, sB, eB1, &eB) ||
        !rt_xf_batch_extent(batch, sC, eC1, &eC)) {
        XF_ERR("ERR_INVALID_ARG", "XFORM_GEMM: bad batch strides");
        return false;
    }
    int fl = XF_F32 | XF_BF16 | XF_F16;
    if (!rt_xf_need(&A[0], true, fl, eA, "A", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[1], true, fl, eB, "B", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[2], true, fl, eC, "C", errcode, errbuf, errsz))
        return false;
    RtDtype dab = A[0].dt, dc = A[2].dt;
    if (A[1].dt != dab || (dc != dab && !(dab == DT_BF16 && dc == DT_F32))) {
        XF_ERR("ERR_DTYPE", "XFORM_GEMM: requires matching f32/f16/bf16 or bf16xbf16->f32");
        return false;
    }
    if (!rt_xf_check_exact_alias("XFORM_GEMM", &A[2], eC, &A[0], eA, false, errcode, errbuf, errsz) ||
        !rt_xf_check_exact_alias("XFORM_GEMM", &A[2], eC, &A[1], eB, false, errcode, errbuf, errsz)) return false;
    bool packed = batch == 1 && lda == ac && ldb == bc && ldc == N && alpha == 1.0 && beta == 0.0;
    bool bf16_decode = M <= 8 && !ta && tb && dab == DT_BF16 && dc == DT_BF16;
    /* Skinny-M (1..64) strict FP32 NN/NT, (2..8) BF16 tensor-core, and prefill plans: rt_cuda_skinny_gemm.h. */
    int sk = 0;
    bool use_tf32 = st->tf32 && !force_ieee;
    if (batch == 1 && dab == DT_F32 && dc == DT_F32 && !ta && M <= 64 && !use_tf32) {
        sk = rt_sk_gemm_f32(st, A[0].ptr, A[1].ptr, A[2].ptr, (int)M, (int)N, (int)K, tb, (int)lda, (int)ldb,
                            (int)ldc, (float)alpha, (float)beta, true, errcode, errbuf, errsz);
    }
    /* On Blackwell (sm_100+), native cuBLASLt 13+ tcgen05 beats legacy sm_80 skinny/prefill PTX for M >= 2 BF16. */
    bool is_blackwell_bf16 = (dab == DT_BF16 && dc == DT_BF16 && M >= 2 &&
                              st->sm_arch[0] == 's' && st->sm_arch[1] == 'm' && st->sm_arch[2] == '_' &&
                              strtoul(st->sm_arch + 3, NULL, 10) >= 100u);
    if (sk == 0 && packed && !ta && !is_blackwell_bf16) {
        if (tb && M <= 8)
            sk = rt_sk_gemm(st, dab, dc, A[0].ptr, A[1].ptr, A[2].ptr, (int)M, (int)N, (int)K, errcode, errbuf, errsz);
        else if (M > 8 && dab == dc && (tb || dab == DT_F32))
            sk = rt_sk_prefill(st, dab, A[0].ptr, A[1].ptr, A[2].ptr, (int)M, (int)N, (int)K, tb,
                               A[1].ptr == A[1].slot->dev_ptr ? (int)(A[1].slot - st->slots) : 0,
                               errcode, errbuf, errsz);
    }
    if (sk != 0) return sk > 0;
    /* cuBLAS wins on measured multi-row decode shapes. Also keep the library
     * path if this device cannot load the PTX or a cold graph is capturing. */
    if (packed && bf16_decode && M == 1 && rt_cuda_ensure_xform_mod(st, NULL, NULL, 0)) {
        return rt_xf_bf16_gemv(st, A, (unsigned)M, (unsigned)N, (unsigned)K, errcode, errbuf, errsz);
    }
    if (!st->cublas.loaded) {
        XF_ERR("ERR_NO_CUBLAS", "cuBLAS not initialized");
        return false;
    }
    if (packed && dab == dc && (M > 8 || bf16_decode))
        return rt_xf_gemm_packed(st, A, M, N, K, ta, tb, force_ieee, errcode, errbuf, errsz);
    /* Row-major -> column-major: C^T = op(B)^T op(A)^T */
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
                                                           CUBLAS_COMPUTE_32F_FAST_TF32,
                                                           CUBLAS_GEMM_DEFAULT_TENSOR_OP);
        else if (batch == 1)
            status = st->cublas.cublasSgemm_v2(st->cublas.handle, opB, opA, m, n, k, &fa, pB, (int)ldb, pA,
                                               (int)lda, &fb, pC, (int)ldc);
        else if (st->cublas.cublasSgemmStridedBatched)
            status = st->cublas.cublasSgemmStridedBatched(st->cublas.handle, opB, opA, m, n, k, &fa, pB, (int)ldb,
                                                          sB, pA, (int)lda, sA, &fb, pC, (int)ldc, sC, (int)batch);
        else
            status = (cublasStatus_t)15; /* CUBLAS_STATUS_NOT_SUPPORTED */
    } else {
        cudaDataType_t tab = dab == DT_F16 ? CUDA_R_16F : CUDA_R_16BF;
        cudaDataType_t tc = dc == DT_F32 ? CUDA_R_32F : tab;
        const void *pA = (const void *)(uintptr_t)A[0].ptr, *pB = (const void *)(uintptr_t)A[1].ptr;
        void *pC = (void *)(uintptr_t)A[2].ptr;
        if (batch == 1 && st->cublas.cublasGemmEx)
            status = st->cublas.cublasGemmEx(st->cublas.handle, opB, opA, m, n, k, &fa, pB, tab, (int)ldb, pA, tab,
                                             (int)lda, &fb, pC, tc, (int)ldc, CUBLAS_COMPUTE_32F,
                                             CUBLAS_GEMM_DEFAULT_TENSOR_OP);
        else if (st->cublas.cublasGemmStridedBatchedEx)
            status = st->cublas.cublasGemmStridedBatchedEx(st->cublas.handle, opB, opA, m, n, k, &fa, pB, tab,
                                                           (int)ldb, sB, pA, tab, (int)lda, sA, &fb, pC, tc,
                                                           (int)ldc, sC, (int)batch, CUBLAS_COMPUTE_32F,
                                                           CUBLAS_GEMM_DEFAULT_TENSOR_OP);
        else
            status = (cublasStatus_t)15; /* CUBLAS_STATUS_NOT_SUPPORTED */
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

/* XFORM_STATIC_WEIGHTS <0|1>: declares immutable inference weights for FP32 K-major prefill tuning. */
static bool rt_xf_static_weights(RtState *st, char **toks, int ntoks, char *errcode, char *errbuf, size_t errsz) {
    if (ntoks != 4) {
        XF_ERR("ERR_PARSE", "XFORM_STATIC_WEIGHTS expects 1 arg (0 or 1)");
        return false;
    }
    int flag = 0;
    if (!rt_xf_int(toks[3], 0, 1, &flag)) {
        XF_ERR("ERR_PARSE", "XFORM_STATIC_WEIGHTS: arg must be 0 or 1");
        return false;
    }
    if (st->cu.is_capturing) {
        rt_cgraph_mark_failed(st);
        XF_ERR("ERR_INVALID_STATE", "XFORM_STATIC_WEIGHTS cannot be called during CUDA Graph capture");
        return false;
    }
    return rt_sk_set_static_weights(st, flag != 0, errcode, errbuf, errsz);
}

/* XFORM_GEMM_SWIGLU X W Y FF M F K
 * Computes Y[M, F] = silu(X[M, K] @ W[0..F, K]^T) * (X[M, K] @ W[F..2F, K]^T).
 * Uses the fused BF16 Tensor-Core kernel for 16 <= M <= 128 when eligible (never touching FF);
 * otherwise falls back cleanly to XFORM_GEMM(X, W -> FF) + XFORM_SWIGLU_FWD(FF[0..F], FF[F..2F] -> Y). */
static bool rt_xf_gemm_swiglu(RtState *st, char **toks, int ntoks, char *errcode, char *errbuf, size_t errsz) {
    if (ntoks != 3 + 7) {
        XF_ERR("ERR_PARSE", "XFORM_GEMM_SWIGLU expects 7 args (X W Y FF M F K)");
        return false;
    }
    XF_PARSE_ARGS(4)
    int M = 0, F = 0, K = 0;
    if (!rt_xf_int(toks[7], 1, XF_MAX_DIM, &M) || !rt_xf_int(toks[8], 1, XF_MAX_DIM, &F) ||
        !rt_xf_int(toks[9], 1, XF_MAX_DIM, &K)) {
        XF_ERR("ERR_PARSE", "XFORM_GEMM_SWIGLU: bad M/F/K");
        return false;
    }
    int64_t f2 = 0, mk = 0, f2k = 0, mf = 0, mf2 = 0;
    if (!rt_xf_mul(2, F, &f2) || f2 > XF_MAX_DIM || !rt_xf_mul(M, K, &mk) || !rt_xf_mul(f2, K, &f2k) ||
        !rt_xf_mul(M, F, &mf) || !rt_xf_mul(M, f2, &mf2)) {
        XF_ERR("ERR_INVALID_ARG", "XFORM_GEMM_SWIGLU: dimension overflow");
        return false;
    }
    int fl = XF_F32 | XF_BF16;
    if (!rt_xf_need(&A[0], true, fl, mk, "X", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[1], true, fl, f2k, "W", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[2], true, fl, mf, "Y", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[3], true, fl, mf2, "FF", errcode, errbuf, errsz))
        return false;
    if (A[1].dt != A[0].dt || A[2].dt != A[0].dt || A[3].dt != A[0].dt) {
        XF_ERR("ERR_DTYPE", "XFORM_GEMM_SWIGLU: X, W, Y, FF must share f32 or bf16 dtype");
        return false;
    }
    if (!rt_xf_check_exact_alias("XFORM_GEMM_SWIGLU", &A[2], mf, &A[0], mk, false, errcode, errbuf, errsz) ||
        !rt_xf_check_exact_alias("XFORM_GEMM_SWIGLU", &A[2], mf, &A[1], f2k, false, errcode, errbuf, errsz) ||
        !rt_xf_check_exact_alias("XFORM_GEMM_SWIGLU", &A[2], mf, &A[3], mf2, false, errcode, errbuf, errsz) ||
        !rt_xf_check_exact_alias("XFORM_GEMM_SWIGLU", &A[3], mf2, &A[0], mk, false, errcode, errbuf, errsz) ||
        !rt_xf_check_exact_alias("XFORM_GEMM_SWIGLU", &A[3], mf2, &A[1], f2k, false, errcode, errbuf, errsz))
        return false;
    if (A[0].dt == DT_BF16 && rt_sk_swiglu_arch_ok(st) && M >= 16 && M <= 128) {
        int sk = rt_sk_bf16_gemm_swiglu(st, A[0].ptr, A[1].ptr, A[2].ptr, M, F, K, errcode, errbuf, errsz);
        if (sk != 0) return sk > 0;
    }
    char sm[24], sf[24], sf2[24], sks[24], s_up[64];
    snprintf(sm, sizeof(sm), "%d", M);
    snprintf(sf, sizeof(sf), "%d", F);
    snprintf(sf2, sizeof(sf2), "%lld", (long long)f2);
    snprintf(sks, sizeof(sks), "%d", K);
    size_t es = rt_dtype_size(A[3].dt);
    int64_t ff_off = (int64_t)((A[3].ptr - A[3].slot->dev_ptr) / es);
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

/* XFORM_ROPE_QKV_BSHD qkv q_out k_out v_out cos sin S Hq Hkv Dh ld pos_off
 * Fused single-launch GQA prefill NeoX RoPE (Q/K) + V copy in native BSHD layout for matching f32/bf16. */
static bool rt_xf_rope_qkv_bshd(RtState *st, char **toks, int ntoks, char *errcode, char *errbuf, size_t errsz) {
    if (ntoks != 3 + 12) {
        XF_ERR("ERR_PARSE", "XFORM_ROPE_QKV_BSHD expects 12 args");
        return false;
    }
    XF_PARSE_ARGS(6)
    int S = 0, Hq = 0, Hkv = 0, Dh = 0, ld = 0, pos_off = 0;
    if (!rt_xf_int(toks[9], 1, XF_MAX_DIM, &S) || !rt_xf_int(toks[10], 1, XF_MAX_DIM, &Hq) ||
        !rt_xf_int(toks[11], 1, XF_MAX_DIM, &Hkv) || !rt_xf_int(toks[12], 2, 65536, &Dh) || (Dh & 1) ||
        !rt_xf_int(toks[13], 1, XF_MAX_DIM, &ld) || !rt_xf_int(toks[14], 0, 1000000000, &pos_off)) {
        XF_ERR("ERR_PARSE", "XFORM_ROPE_QKV_BSHD: bad S/Hq/Hkv/Dh/ld/pos_off");
        return false;
    }
    int64_t qcols = 0, kvcols = 0, min_ld = 0, eqkv = 0, eq = 0, ekv = 0, tab_rows = 0, tab_n = 0;
    int64_t ein_q = 0, ein_kv = 0;
    int half = Dh / 2;
    if (!rt_xf_mul(Hq, Dh, &qcols) || !rt_xf_mul(Hkv, Dh, &kvcols) ||
        qcols > XF_MAX_DIM || kvcols > XF_MAX_DIM ||
        (int64_t)Hq + 2 * (int64_t)Hkv > XF_MAX_DIM ||
        !rt_xf_mul((int64_t)Hq + 2 * (int64_t)Hkv, Dh, &min_ld) || (int64_t)ld < min_ld ||
        !rt_xf_mat_extent(S, min_ld, ld, &eqkv) ||
        !rt_xf_head_extent(0, 1, S, Hq, Dh, ld, &ein_q) ||
        !rt_xf_head_extent(0, 1, S, Hkv, Dh, ld, &ein_kv) ||
        !rt_xf_mul(S, qcols, &eq) || !rt_xf_mul(S, kvcols, &ekv) ||
        (eq / 2) > (int64_t)INT_MAX * 256 || (ekv / 2) > (int64_t)INT_MAX * 256 ||
        __builtin_add_overflow((int64_t)pos_off, (int64_t)S, &tab_rows) ||
        tab_rows > INT_MAX || !rt_xf_mul(tab_rows, half, &tab_n)) {
        XF_ERR("ERR_INVALID_ARG", "XFORM_ROPE_QKV_BSHD: bad extents or ld < (Hq+2*Hkv)*Dh");
        return false;
    }
    int fl = XF_F32 | XF_BF16;
    if (!rt_xf_need(&A[0], true, fl, eqkv, "qkv", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[1], true, fl, eq, "q_out", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[2], true, fl, ekv, "k_out", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[3], true, fl, ekv, "v_out", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[4], true, XF_F32, tab_n, "cos", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[5], true, XF_F32, tab_n, "sin", errcode, errbuf, errsz))
        return false;
    if (A[1].dt != A[0].dt || A[2].dt != A[0].dt || A[3].dt != A[0].dt) {
        XF_ERR("ERR_DTYPE", "XFORM_ROPE_QKV_BSHD: qkv, q_out, k_out, v_out must share f32 or bf16 dtype");
        return false;
    }
    /* Match XFORM_ROPE_FWD's alias contract: outputs must be disjoint from qkv, each other, and the
     * full available tail of cos/sin so fused and 2-step fallback paths accept/reject identically. */
    const XfArg *outs[3] = {&A[1], &A[2], &A[3]};
    const int64_t osz[3] = {eq, ekv, ekv};
    const int64_t asz[6] = {eqkv, eq, ekv, ekv, A[4].avail, A[5].avail};
    for (int o = 0; o < 3; ++o) {
        for (int h = 0; h < 6; ++h) {
            if (h == o + 1) continue;
            if (rt_xf_overlaps(outs[o], osz[o], &A[h], asz[h])) {
                XF_ERR("ERR_INVALID_ARG", "XFORM_ROPE_QKV_BSHD: output overlaps another operand");
                return false;
            }
        }
    }
    int sk = rt_sk_rope_qkv_bshd(st, A[0].ptr, A[1].ptr, A[2].ptr, A[3].ptr, A[4].ptr, A[5].ptr,
                                 S, Hq, Hkv, Dh, ld, pos_off, A[0].dt == DT_BF16, errcode, errbuf, errsz);
    if (sk != 0) return sk > 0;
    /* Fallback to two standard XFORM_ROPE_FWD calls on unsupported devices / mocks.
     * Pre-verify the xform module and K/V slice offsets before launching Q so K can never fail validation mid-op. */
    if (A[0].avail < qcols + kvcols + ein_kv || A[0].avail < ein_q) {
        XF_ERR("ERR_INVALID_ARG", "XFORM_ROPE_QKV_BSHD: qkv buffer too small for K/V views");
        return false;
    }
    if (!rt_cuda_ensure_xform_mod(st, errcode, errbuf, errsz)) return false;
    size_t es = rt_dtype_size(A[0].dt);
    int64_t qoff = (int64_t)((A[0].ptr - A[0].slot->dev_ptr) / es);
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

/* -------------------------------------------------------------------------
 * Dispatcher. Returns 1 = handled OK, -1 = handled with error, 0 = not an XFORM verb.
 * ------------------------------------------------------------------------- */
static int rt_cuda_xform_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                      char *payload, size_t payload_sz,
                                      char *errcode, char *errbuf, size_t errsz) {
    const char *v;
    if (strncmp(verb, "XFORM_", 6) == 0) v = verb + 6;
    else if (strcmp(verb, "CUDA_BF16_GEMV") == 0) v = "BF16_GEMV";
    else if (strcmp(verb, "CUDA_RMS_NORM_RESIDUAL") == 0) v = "RESIDUAL_RMSNORM_FWD";
    else if (strcmp(verb, "CUDA_BF16_GATE_UP_SWIGLU") == 0) v = "SWIGLU_FWD";
    else return 0;
    if (payload && payload_sz > 0) payload[0] = '\0';
    bool ok;
    if (strcmp(v, "BF16_GEMV") == 0) ok = rt_xf_gemv_verb(st, toks, ntoks, errcode, errbuf, errsz);
    else if (strcmp(v, "RMSNORM_FWD") == 0) ok = rt_xf_norm_fwd(st, 0, toks, ntoks, errcode, errbuf, errsz);
    else if (strcmp(v, "RESIDUAL_RMSNORM_FWD") == 0) ok = rt_xf_norm_fwd(st, 1, toks, ntoks, errcode, errbuf, errsz);
    else if (strcmp(v, "LAYERNORM_FWD") == 0) ok = rt_xf_norm_fwd(st, 2, toks, ntoks, errcode, errbuf, errsz);
    else if (strcmp(v, "RMSNORM_BWD") == 0) ok = rt_xf_rmsnorm_bwd(st, toks, ntoks, errcode, errbuf, errsz);
    else if (strcmp(v, "SOFTMAX_FWD") == 0) ok = rt_xf_softmax_fwd(st, toks, ntoks, errcode, errbuf, errsz);
    else if (strcmp(v, "SOFTMAX_BWD") == 0) ok = rt_xf_softmax_bwd(st, toks, ntoks, errcode, errbuf, errsz);
    else if (strcmp(v, "XENT_FWD_BWD") == 0) ok = rt_xf_xent(st, toks, ntoks, errcode, errbuf, errsz);
    else if (strcmp(v, "BIAS_ACT") == 0) ok = rt_xf_bias_act(st, false, toks, ntoks, errcode, errbuf, errsz);
    else if (strcmp(v, "GELU_FWD") == 0) ok = rt_xf_bias_act(st, true, toks, ntoks, errcode, errbuf, errsz);
    else if (strcmp(v, "ACT_BWD") == 0) ok = rt_xf_act_bwd(st, false, toks, ntoks, errcode, errbuf, errsz);
    else if (strcmp(v, "GELU_BWD") == 0) ok = rt_xf_act_bwd(st, true, toks, ntoks, errcode, errbuf, errsz);
    else if (strcmp(v, "SWIGLU_FWD") == 0) ok = rt_xf_swiglu_fwd(st, toks, ntoks, errcode, errbuf, errsz);
    else if (strcmp(v, "SWIGLU_BWD") == 0) ok = rt_xf_swiglu_bwd(st, toks, ntoks, errcode, errbuf, errsz);
    else if (strcmp(v, "ROPE_FWD") == 0) ok = rt_xf_rope(st, false, toks, ntoks, errcode, errbuf, errsz);
    else if (strcmp(v, "ROPE_BWD") == 0) ok = rt_xf_rope(st, true, toks, ntoks, errcode, errbuf, errsz);
    else if (strcmp(v, "KV_APPEND") == 0) ok = rt_xf_kv_append(st, toks, ntoks, errcode, errbuf, errsz);
    else if (strcmp(v, "DECODE_ATTN") == 0) ok = rt_xf_decode_attn(st, toks, ntoks, errcode, errbuf, errsz);
    else if (strcmp(v, "EMBED_FWD") == 0) ok = rt_xf_embed_fwd(st, toks, ntoks, errcode, errbuf, errsz);
    else if (strcmp(v, "EMBED_BWD") == 0) ok = rt_xf_embed_bwd(st, toks, ntoks, errcode, errbuf, errsz);
    else if (strcmp(v, "POS_ADVANCE") == 0) ok = rt_xf_pos(st, false, toks, ntoks, errcode, errbuf, errsz);
    else if (strcmp(v, "POS_SET") == 0) ok = rt_xf_pos(st, true, toks, ntoks, errcode, errbuf, errsz);
    else if (strcmp(v, "OPT_BEGIN") == 0) ok = rt_xf_opt_begin(st, toks, ntoks, errcode, errbuf, errsz);
    else if (strcmp(v, "GRAD_SUMSQ") == 0) ok = rt_xf_grad_sumsq(st, toks, ntoks, errcode, errbuf, errsz);
    else if (strcmp(v, "ADAMW") == 0) ok = rt_xf_adamw(st, toks, ntoks, errcode, errbuf, errsz);
    else if (strcmp(v, "CAST") == 0) ok = rt_xf_cast(st, toks, ntoks, errcode, errbuf, errsz);
    else if (strcmp(v, "ARGMAX") == 0) ok = rt_xf_argmax(st, toks, ntoks, errcode, errbuf, errsz);
    else if (strcmp(v, "ZERO") == 0) ok = rt_xf_zero(st, toks, ntoks, errcode, errbuf, errsz);
    else if (strcmp(v, "GEMM") == 0) ok = rt_xf_gemm(st, toks, ntoks, errcode, errbuf, errsz);
    else if (strcmp(v, "GEMM_SWIGLU") == 0) ok = rt_xf_gemm_swiglu(st, toks, ntoks, errcode, errbuf, errsz);
    else if (strcmp(v, "ROPE_QKV_BSHD") == 0) ok = rt_xf_rope_qkv_bshd(st, toks, ntoks, errcode, errbuf, errsz);
    else if (strcmp(v, "STATIC_WEIGHTS") == 0) ok = rt_xf_static_weights(st, toks, ntoks, errcode, errbuf, errsz);
    else if (strcmp(v, "ATTN_FWD") == 0) ok = rt_xf_attn_fwd(st, toks, ntoks, errcode, errbuf, errsz);
    else if (strcmp(v, "ATTN_BWD") == 0) ok = rt_xf_attn_bwd(st, toks, ntoks, errcode, errbuf, errsz);
    else return 0;
    return ok ? 1 : -1;
}

#undef XF_PARSE_ARGS
#undef XF_ERR

#endif /* ALIEN_ML_RT_CUDA_XFORM_OPS_H */
