#ifndef ALIEN_ML_RT_CUDA_RECSYS_QUANT_H
#define ALIEN_ML_RT_CUDA_RECSYS_QUANT_H

/* -------------------------------------------------------------------------
 * RecSys Quantized Overarch Fusion & Fail-Closed Kernels (sm_80+):
 *   1. RQ_BIAS_ACT_QUANT_S8: fused bias + residual + ReLU/SiLU + SmoothQuant
 *      inv_s + dynamic per-row INT8 quant (x_q, x_scale) with strict per-row
 *      fail-closed NaN/Inf isolation (non-finite row -> x_scale[m] = NaN).
 *   2. RQ_BIAS_ACT_BF16: fused bias + residual + ReLU/SiLU -> bf16/f32 with
 *      strict per-row fail-closed NaN/Inf propagation (even across ReLU(-inf)
 *      or pruned 2:4 columns).
 *   3. RQ_TBE_FP8_FWD_BF16: warp-per-bag OCP E4M3FN FP8 TBE forward directly
 *      into pre-allocated bf16 [B, out_F, D] slots (bit-exact to rt_fp8_decode,
 *      100% CUDA-Graph-capturable).
 *   4. RQ_RMSNORM_QUANT: fused residual + RMSNorm -> optional bf16 out +
 *      optional SmoothQuant dynamic per-row INT8 quant with per-row NaN guard.
 *   5. RQ_WUKONG_FM_BF16: Wukong Factorization Machine pairwise dot-interaction
 *      (X[B,F,Dh] x Y[B,Kr,Dh] -> Z[B,F*Kr] bf16) with per-row NaN guard.
 *   6. RQ_HSTU_ATTN_BF16: causal pointwise SiLU HSTU attention ([B,S,H,Dh]
 *      bf16, FP32 accumulation) with per-row NaN guard.
 *   7. RQ_ACT_BWD_BF16: activation backward (none/ReLU/SiLU) + optional dbias.
 *   8. RQ_BCE_KL_GRAD: fused sigmoid BCE + teacher KL distillation gradient
 *      for on-GPU ranker training & 50-step Sparse-LoRA recovery.
 *
 * Wave C8D-1 verb/arity classification, sm_80+ support gating, native scalar
 * f32 scale calculators, and kernel tail parameter schedules live in
 * ext/ml/kernels/rt_c8d1_dcn_hstu_rq_leaves.aln (c8d1_rq_*).
 * Pure-Alien PTX overlay (rt_cuda_recsys_quant_ptx.h) is emitted at build time by
 * ext/ml/kernels/emit_ml_ptx.aln from ext/ml/kernels/emit_recsys_quant*.aln
 * (PTX 7.0, sm_80+; 0 .local, 0 spills, 0 bytes stack frame on sm_80..sm_103a).
 * ------------------------------------------------------------------------- */

#include "rt_common.h"
#include <stddef.h>

#if defined(ALIEN_ML_HAVE_GENERATED_PTX) && !defined(ALIEN_ML_HAVE_W4D_LEAVES)
#error "rt_cuda_recsys_quant.h requires -DALIEN_ML_HAVE_W4D_LEAVES + W4D leaf .o on PTX builds"
#endif
#if defined(ALIEN_ML_HAVE_GENERATED_PTX) && !defined(ALIEN_ML_HAVE_C8D1_LEAVES)
#error "rt_cuda_recsys_quant.h requires -DALIEN_ML_HAVE_C8D1_LEAVES + rt_c8d1_dcn_hstu_rq_leaves.o on PTX builds"
#endif

#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cuda_recsys_quant_ptx.h"
#endif

enum {
    RT_RQ_FN_BIAS_ACT_QUANT_S8 = 0,
    RT_RQ_FN_BIAS_ACT_BF16,
    RT_RQ_FN_TBE_FP8_FWD_BF16,
    RT_RQ_FN_RMSNORM_QUANT_BF16,
    RT_RQ_FN_WUKONG_FM_BF16,
    RT_RQ_FN_HSTU_ATTN_BF16,
    RT_RQ_FN_ACT_BWD_BF16,
    RT_RQ_FN_BCE_KL_GRAD,
    RT_RQ_FN_MSE_GRAD_BF16,
    RT_RQ_FN_COUNT
};

static const char *const RT_RQ_FN_NAMES[RT_RQ_FN_COUNT] = {
    "rq_bias_act_quant_s8", "rq_bias_act_bf16", "rq_tbe_fp8_fwd_bf16", "rq_rmsnorm_quant_bf16", "rq_wukong_fm_bf16",
    "rq_hstu_attn_bf16",    "rq_act_bwd_bf16",  "rq_bce_kl_grad",      "rq_mse_grad_bf16",
};

typedef struct {
    CUmodule mod;
    CUfunction fn[RT_RQ_FN_COUNT];
} RtRqState;
typedef struct {
    uint64_t present, dtype;
    int64_t numel;
    uint64_t ptr, nbytes, slot_id;
} W4dRqSlot;
typedef struct {
    uint64_t op;
    int64_t p[6];
    uint64_t f0, nslots;
} W4dRqReq;
typedef struct {
    uint64_t gx, gy, bx, aux0, aux1, aux2, aux3;
} W4dRqPlan;
typedef struct {
    uint32_t f_sc_bits, f_invs_bits, need_zero_loss, n_tail;
    uint8_t tags[8];
} RtRqLaunchTail;

_Static_assert(sizeof(W4dRqSlot) == 48 && offsetof(W4dRqSlot, present) == 0 && offsetof(W4dRqSlot, dtype) == 8 &&
                   offsetof(W4dRqSlot, numel) == 16 && offsetof(W4dRqSlot, ptr) == 24 &&
                   offsetof(W4dRqSlot, nbytes) == 32 && offsetof(W4dRqSlot, slot_id) == 40,
               "W4dRqSlot layout");
_Static_assert(sizeof(W4dRqReq) == 72 && offsetof(W4dRqReq, op) == 0 && offsetof(W4dRqReq, p) == 8 &&
                   offsetof(W4dRqReq, f0) == 56 && offsetof(W4dRqReq, nslots) == 64,
               "W4dRqReq layout");
_Static_assert(sizeof(W4dRqPlan) == 56 && offsetof(W4dRqPlan, gx) == 0 && offsetof(W4dRqPlan, gy) == 8 &&
                   offsetof(W4dRqPlan, bx) == 16 && offsetof(W4dRqPlan, aux0) == 24 && offsetof(W4dRqPlan, aux3) == 48,
               "W4dRqPlan layout");
_Static_assert(sizeof(RtRqLaunchTail) == 24 && offsetof(RtRqLaunchTail, tags) == 16, "RtRqLaunchTail layout");
_Static_assert(DT_F32 == 0 && DT_I32 == 2 && DT_I64 == 4 && DT_BF16 == 8 && DT_U8 == 9, "RQ RtDtype pin");

#ifdef ALIEN_ML_HAVE_W4D_LEAVES
#ifndef ALIEN_ML_HAVE_C8D1_LEAVES
#error "rt_cuda_recsys_quant.h requires -DALIEN_ML_HAVE_C8D1_LEAVES + rt_c8d1_dcn_hstu_rq_leaves.o"
#endif
extern int64_t w4d_rq_plan_op(const uint8_t *req, int64_t rlen, const uint8_t *slots, int64_t slen, uint8_t *out,
                              int64_t olen);
extern int64_t c8d1_rq_check_supported(int64_t is_cuda, int64_t loaded, int64_t is_mock,
                                       int64_t has_attr, int64_t rc, int64_t major);
extern int64_t c8d1_rq_classify_verb(const uint8_t *verb, int64_t vlen, int64_t ntoks, uint8_t *out, int64_t olen);
extern int64_t c8d1_rq_build_launch(int64_t op, int64_t u1, int64_t u3, int64_t has_s4, uint8_t *out, int64_t olen);
#endif

#define RT_RQ_ERR(code, fmt, ...)                                                                                      \
    do {                                                                                                               \
        strcpy(errcode, (code));                                                                                       \
        snprintf(errbuf, errsz, fmt, ##__VA_ARGS__);                                                                   \
    } while (0)

static void rt_cuda_rq_teardown(void *vst) {
    RtState *st = (RtState *)vst;
    if (!st || !st->cu.rq_state)
        return;
    RtRqState *rq = (RtRqState *)st->cu.rq_state;
    bool cap_blocked = st->cu.is_capturing || st->cu.capture_stuck;
    if (st->is_cuda && st->cu.loaded && !st->cu.is_mock && !st->poisoned && !cap_blocked && rq->mod &&
        st->cu.cuModuleUnload)
        (void)st->cu.cuModuleUnload(rq->mod);
    else if (cap_blocked && rq->mod)
        (void)rt_cublas_defer_stuck_handle((void *)rq->mod);
    free(rq);
    st->cu.rq_state = NULL;
    st->cu.rq_teardown = NULL;
}

#ifdef ALIEN_ML_HAVE_W4D_LEAVES
static bool rt_rq_supported(RtState *st) {
    if (!st || !st->is_cuda || !st->cu.loaded || st->cu.is_mock || !st->cu.cuDeviceGetAttribute)
        return false;
    int major = 0;
    int rc = (int)st->cu.cuDeviceGetAttribute(&major, 75, st->cu.dev);
    return c8d1_rq_check_supported(1, 1, 0, 1, rc, major) != 0;
}

static RtRqState *rt_rq_ensure(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.rq_state)
        return (RtRqState *)st->cu.rq_state;
    if (st->cu.is_capturing) {
        RT_RQ_ERR("ERR_INVALID_ARG", "RQ_PREPARE must be called before CUDA Graph capture");
        return NULL;
    }
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    (void)RT_RQ_FN_NAMES;
    (void)rt_cuda_rq_teardown;
    RT_RQ_ERR("ERR_NO_CUDA", "RQ kernels built without generated PTX overlay");
    return NULL;
#else
    RtRqState *rq = (RtRqState *)calloc(1, sizeof(*rq));
    if (!rq) {
        RT_RQ_ERR("ERR_OOM", "out of host memory for recsys quant state");
        return NULL;
    }
    CUresult r = st->cu.cuModuleLoadDataEx(&rq->mod, RT_RQ_PTX, 0, NULL, NULL);
    if (r != CUDA_SUCCESS) {
        free(rq);
        RT_RQ_ERR("ERR_CUDA", "RT_RQ_PTX module load failed: %d", (int)r);
        return NULL;
    }
    for (int i = 0; i < RT_RQ_FN_COUNT; ++i) {
        if ((r = st->cu.cuModuleGetFunction(&rq->fn[i], rq->mod, RT_RQ_FN_NAMES[i])) != CUDA_SUCCESS) {
            (void)st->cu.cuModuleUnload(rq->mod);
            free(rq);
            RT_RQ_ERR("ERR_CUDA", "RT_RQ_PTX missing kernel %s: %d", RT_RQ_FN_NAMES[i], (int)r);
            return NULL;
        }
    }
    st->cu.rq_state = rq;
    st->cu.rq_teardown = rt_cuda_rq_teardown;
    return rq;
#endif
}

static inline bool rt_rq_slot(RtState *st, const char *tok, bool optional, RtSlot **out, uint64_t *hid) {
    uint64_t h = 0;
    if (!rt_parse_u64(tok, &h))
        return false;
    *hid = h;
    if (h == 0) {
        if (!optional)
            return false;
        *out = NULL;
        return true;
    }
    RtSlot *s = rt_lookup_handle(st, h);
    if (!s || !s->is_cuda || !s->in_use)
        return false;
    *out = s;
    return true;
}

/* RQ verb wire grammar (unsigned overflow-checked & planned by w4d_rq_plan_op; handles pinned during capture):
 *   RQ_BIAS_ACT_QUANT_S8 x bias|0 res|0 inv_s|0 y_bf16|0 x_q x_scale M K act
 *   RQ_BIAS_ACT_BF16 x bias|0 res|0 out M K act
 *   RQ_TBE_FP8_FWD_BF16 q_tab r_sc row_offs indices offsets out B T D out_F out_f_off mode_mean
 *   RQ_RMSNORM_QUANT x res|0 gamma inv_s|0 out|0 x_q|0 x_scale|0 M K eps
 *   RQ_WUKONG_FM_BF16 x y out B F Kr Dh
 *   RQ_HSTU_ATTN_BF16 q k v out B S H Dh
 *   RQ_ACT_BWD_BF16 x_pre dy dx dbias|0 M K act
 *   RQ_BCE_KL_GRAD logits targets teacher|0 dlogits out_loss|0 N kl_alpha
 *   RQ_MSE_GRAD_BF16 pred ref dy N scale */
static int rt_rq_dispatch_op(RtState *st, int op, const int64_t cfg[7], char **a, char *errcode, char *errbuf,
                             size_t errsz) {
    const int ns = (int)cfg[1], ni = (int)cfg[2];
    const int hf = (int)cfg[3], i64_p0 = (int)cfg[4], pin = (int)cfg[5], opt = (int)cfg[6];
    if ((unsigned)ns > 7 || (unsigned)ni > 6) {
        RT_RQ_ERR("ERR_INVALID_ARG", "invalid RQ argument count");
        return -1;
    }
    RtSlot *s[7] = {0};
    uint64_t hs[7] = {0};
    W4dRqSlot sm[7];
    W4dRqReq req;
    W4dRqPlan pl;
    memset(sm, 0, sizeof(sm));
    memset(&req, 0, sizeof(req));
    memset(&pl, 0, sizeof(pl));
    req.op = (uint64_t)op;
    req.nslots = (uint64_t)ns;
    for (int i = 0; i < ns; ++i) {
        if (!rt_rq_slot(st, a[i], (opt & (1 << i)) != 0, &s[i], &hs[i])) {
            RT_RQ_ERR("ERR_INVALID_ARG", "RQ op %d: invalid slot handle", op);
            return -1;
        }
        if (s[i])
            sm[i] = (W4dRqSlot){1u, (uint64_t)s[i]->dtype, s[i]->numel, (uint64_t)s[i]->dev_ptr,
                                (uint64_t)s[i]->nbytes, (uint64_t)(uintptr_t)s[i]};
    }
    uint32_t u[6] = {0};
    uint64_t u64_0 = 0;
    float f0 = 0.0f;
    if (i64_p0) {
        int64_t v = 0;
        if (!rt_parse_i64(a[ns], &v)) {
            RT_RQ_ERR("ERR_INVALID_ARG", "RQ_MSE_GRAD_BF16: bad N");
            return -1;
        }
        req.p[0] = v;
        u64_0 = (uint64_t)v;
    } else {
        for (int i = 0; i < ni; ++i) {
            int iv = 0;
            if (!rt_parse_int(a[ns + i], &iv)) {
                RT_RQ_ERR("ERR_INVALID_ARG", "RQ op %d: bad int arg", op);
                return -1;
            }
            req.p[i] = (int64_t)iv;
            u[i] = (uint32_t)iv;
        }
    }
    if (hf) {
        const char *fs = a[ns + ni];
        char *end = NULL;
        double dv = (fs && fs[0]) ? strtod(fs, &end) : 0.0;
        if (!fs || !fs[0] || !end || *end != '\0' || !isfinite(dv)) {
            RT_RQ_ERR("ERR_INVALID_ARG", "RQ op %d: bad float arg", op);
            return -1;
        }
        f0 = (float)dv;
        uint32_t fb = 0u;
        memcpy(&fb, &f0, 4u);
        req.f0 = (uint64_t)fb;
    }
    if (w4d_rq_plan_op((const uint8_t *)&req, (int64_t)sizeof(req), (const uint8_t *)sm,
                       (int64_t)(sizeof(W4dRqSlot) * (size_t)ns), (uint8_t *)&pl, (int64_t)sizeof(pl)) != 0) {
        RT_RQ_ERR("ERR_INVALID_ARG", "RQ op %d: invalid args, dtype, alignment, or aliasing", op);
        return -1;
    }
    if (pin && !rt_cuda_flash_capture_slots(st, hs, ns, errcode, errbuf, errsz))
        return -1;
    RtRqState *rq = rt_rq_ensure(st, errcode, errbuf, errsz);
    if (!rq)
        return -1;
    RtRqLaunchTail lt = {0};
    if (c8d1_rq_build_launch(op, u[1], u[3], s[4] ? 1 : 0, (uint8_t *)&lt, sizeof(lt)) < 0 ||
        lt.n_tail > sizeof(lt.tags) || ns + (i64_p0 ? 1 : ni) + lt.n_tail > 16) {
        RT_RQ_ERR("ERR_INVALID_ARG", "invalid RQ launch");
        return -1;
    }
    if (lt.need_zero_loss && st->cu.cuMemsetD32Async(s[4]->dev_ptr, 0u, 1u, st->cu.stream) != CUDA_SUCCESS) {
        RT_RQ_ERR("ERR_CUDA", "RQ_BCE_KL_GRAD: failed to zero loss slot");
        return -1;
    }
    CUdeviceptr dp[7];
    for (int i = 0; i < ns; ++i)
        dp[i] = s[i] ? s[i]->dev_ptr : (CUdeviceptr)0;
    uint32_t a0 = (uint32_t)pl.aux0, a1 = (uint32_t)pl.aux1, a2 = (uint32_t)pl.aux2, a3 = (uint32_t)pl.aux3;
    uint64_t trows = pl.aux0, nnz_cap = pl.aux1;
    float f_sc = 0.0f, f_invs = 0.0f;
    memcpy(&f_sc, &lt.f_sc_bits, 4u);
    memcpy(&f_invs, &lt.f_invs_bits, 4u);
    void *tail_lut[10] = {NULL, &a0, &a1, &trows, &nnz_cap, &a2, &a3, &f0, &f_sc, &f_invs};
    void *params[16];
    int np = 0;
    for (int i = 0; i < ns; ++i)
        params[np++] = &dp[i];
    if (i64_p0) {
        params[np++] = &u64_0;
    } else {
        for (int i = 0; i < ni; ++i)
            params[np++] = &u[i];
    }
    for (uint32_t i = 0; i < lt.n_tail; ++i)
        params[np++] = tail_lut[lt.tags[i]];
    CUresult r = st->cu.cuLaunchKernel(rq->fn[op], (unsigned)pl.gx, (unsigned)pl.gy, 1u, (unsigned)pl.bx, 1u, 1u, 0u,
                                       st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) {
        RT_RQ_ERR("ERR_CUDA", "RQ kernel %s launch failed: %d", RT_RQ_FN_NAMES[op], (int)r);
        return -1;
    }
    st->cuda_launches++;
    return 1;
}
#endif

static void rt_cuda_rq_prepare_capture(RtState *st) {
#ifdef ALIEN_ML_HAVE_W4D_LEAVES
    if (!rt_rq_supported(st) || st->cu.is_capturing)
        return;
    char ec[64] = {0}, eb[128] = {0};
    (void)rt_rq_ensure(st, ec, eb, sizeof(eb));
#else
    (void)st;
#endif
}

static int rt_cuda_rq_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks, char *payload, size_t psz,
                                   char *errcode, char *errbuf, size_t errsz) {
    if (strncmp(verb, "RQ_", 3) != 0)
        return 0;
    payload[0] = '\0';
#ifndef ALIEN_ML_HAVE_W4D_LEAVES
    (void)st;
    (void)toks;
    (void)ntoks;
    (void)psz;
    (void)RT_RQ_FN_NAMES;
    (void)rt_cuda_rq_teardown;
    RT_RQ_ERR("ERR_NO_CUDA", "RQ kernels require -DALIEN_ML_HAVE_W4D_LEAVES");
    return -1;
#else
    if (!rt_rq_supported(st)) {
        RT_RQ_ERR("ERR_UNSUPPORTED", "RQ kernels require a real NVIDIA CUDA device with sm_80 or newer");
        return -1;
    }
    if (st->cu.is_capturing) {
        uint64_t handles[32];
        int nh = 0;
        for (int t = 3; t < ntoks && nh < 32; ++t) {
            uint64_t h = 0;
            if (rt_parse_u64(toks[t], &h) && h > 0 && rt_lookup_handle(st, h) != NULL)
                handles[nh++] = h;
        }
        if (nh > 0 && !rt_cuda_flash_capture_slots(st, handles, nh, errcode, errbuf, errsz))
            return -1;
    }
    int64_t cfg[7] = {0};
    int64_t vrc = c8d1_rq_classify_verb((const uint8_t *)verb, (int64_t)strnlen(verb, 36u), ntoks,
                                        (uint8_t *)cfg, (int64_t)sizeof(cfg));
    if (vrc == 0)
        return 0;
    if (vrc < 0) {
        RT_RQ_ERR("ERR_PARSE", "%s expects %d args", verb, (int)cfg[0]);
        return -1;
    }
    if (vrc == 100) {
        if (!rt_rq_ensure(st, errcode, errbuf, errsz))
            return -1;
        snprintf(payload, psz, "ready");
        return 1;
    }
    return rt_rq_dispatch_op(st, (int)(vrc - 1), cfg, toks + 3, errcode, errbuf, errsz);
#endif
}

#endif /* ALIEN_ML_RT_CUDA_RECSYS_QUANT_H */
