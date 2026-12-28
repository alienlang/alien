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
 * Pure-Alien PTX overlay (rt_cuda_recsys_quant_ptx.h) is built by
 * ext/ml/kernels/emit_ml_ptx.aln from ext/ml/kernels/emit_train_mods/emit_recsys_quant*.aln
 * (PTX 7.0, sm_80+; 0 .local, 0 spills, 0 bytes stack frame on sm_80..sm_103a).
 * ------------------------------------------------------------------------- */

#if defined(ALIEN_ML_HAVE_GENERATED_PTX) && !defined(ALIEN_ML_HAVE_W4D_LEAVES)
#error "rt_cuda_recsys_quant.h requires -DALIEN_ML_HAVE_W4D_LEAVES + W4D leaf .o on PTX builds"
#endif
#include "rt_cuda_rl.h"

#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cuda_recsys_quant_ptx.h"
#endif

/* Pins every tensor that a verb names while a CUDA Graph is being captured. */
static __attribute__((noinline, unused)) bool rt_vf_pin_capture(RtState *st, char **toks, int ntoks, char *errcode,
                                                                char *errbuf, size_t errsz) {
    uint64_t handles[32];
    int nh = 0;
    for (int i = 3; i < ntoks && nh < 32; ++i) {
        uint64_t h = 0;
        if (rt_parse_u64(toks[i], &h) && h > 0 && rt_lookup_handle(st, h) != NULL) handles[nh++] = h;
    }
    return nh == 0 || rt_cuda_flash_capture_slots(st, handles, nh, errcode, errbuf, errsz);
}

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
/* Call frame of one verb. The leaf writes everything from plan on, except the scales that C computes. */
typedef struct {
    W4dRqReq req;
    W4dRqSlot slots[7];
    W4dRqPlan plan;
    float scale, inv_s;
    int64_t nstep;
    RtVfStep step[2];
} RtRqFrame;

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
_Static_assert(offsetof(RtRqFrame, slots) == 72 && offsetof(RtRqFrame, plan) == 408 && offsetof(RtRqFrame, scale) == 464 &&
                   offsetof(RtRqFrame, inv_s) == 468 && offsetof(RtRqFrame, nstep) == 472 &&
                   offsetof(RtRqFrame, step) == 480 && sizeof(RtRqFrame) == 560,
               "RtRqFrame layout");
_Static_assert(DT_F32 == 0 && DT_I32 == 2 && DT_I64 == 4 && DT_BF16 == 8 && DT_U8 == 9, "RQ RtDtype pin");

#define RT_RQ_ERR(code, fmt, ...)                                                                                      \
    do {                                                                                                               \
        strcpy(errcode, (code));                                                                                       \
        snprintf(errbuf, errsz, fmt, ##__VA_ARGS__);                                                                   \
    } while (0)

#ifdef ALIEN_ML_HAVE_W4D_LEAVES
extern int64_t w4d_rq_verb(const uint8_t *verb, int64_t vlen, uint8_t *out, int64_t olen);
extern int64_t w4d_rq_run(const uint8_t *req, int64_t rlen, const uint8_t *slots, int64_t slen, uint8_t *out, int64_t olen);

enum { RT_RQ_FN_COUNT = 9 };
static const char *const RT_RQ_FN_NAMES[RT_RQ_FN_COUNT] = {
    "rq_bias_act_quant_s8", "rq_bias_act_bf16", "rq_tbe_fp8_fwd_bf16", "rq_rmsnorm_quant_bf16", "rq_wukong_fm_bf16",
    "rq_hstu_attn_bf16",    "rq_act_bwd_bf16",  "rq_bce_kl_grad",      "rq_mse_grad_bf16",
};

static void rt_cuda_rq_teardown(void *vst) {
    RtState *st = (RtState *)vst;
    if (!st) return;
    rt_vf_ctx_free(st, &st->cu.rq_state);
    st->cu.rq_teardown = NULL;
}

static bool rt_rq_supported(RtState *st) {
    if (!st || !st->is_cuda || !st->cu.loaded || st->cu.is_mock)
        return false;
    int major = 0;
    return st->cu.cuDeviceGetAttribute && st->cu.cuDeviceGetAttribute(&major, 75, st->cu.dev) == CUDA_SUCCESS &&
           major >= 8;
}

static RtRlCtx *rt_rq_ensure(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.rq_state)
        return (RtRlCtx *)st->cu.rq_state;
    if (st->cu.is_capturing) {
        RT_RQ_ERR("ERR_INVALID_ARG", "RQ_PREPARE must be called before CUDA Graph capture");
        return NULL;
    }
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    (void)rt_cuda_rq_teardown;
    RT_RQ_ERR("ERR_NO_CUDA", "RQ kernels built without generated PTX overlay");
    return NULL;
#else
    RtRlCtx *rq = (RtRlCtx *)calloc(1, RT_VF_CTX_SIZE(RT_RQ_FN_COUNT));
    if (!rq) {
        RT_RQ_ERR("ERR_OOM", "out of host memory for recsys quant state");
        return NULL;
    }
    const CUresult r = st->cu.cuModuleLoadDataEx(&rq->mod, RT_RQ_PTX, 0, NULL, NULL);
    if (!rt_vf_bind(st, r, &rq->mod, RT_RQ_FN_NAMES, RT_RQ_FN_COUNT, rq->fn, false, "RT_RQ_PTX module load failed: %d",
                    "RT_RQ_PTX missing kernel %s: %d", errcode, errbuf, errsz)) {
        free(rq);
        return NULL;
    }
    st->cu.rq_state = rq;
    st->cu.rq_teardown = rt_cuda_rq_teardown;
    return rq;
#endif
}

static int rt_rq_slot(RtState *st, const char *tok, unsigned kind, void *dst) {
    uint64_t h = 0;
    if (tok[0] == '0' && tok[1] == '\0') return kind == RT_VF_OPT ? 0 : RT_VF_SLOT; /* the usual absent tensor */
    if (!rt_parse_u64(tok, &h)) return RT_VF_SLOT;
    if (h == 0) return kind == RT_VF_OPT ? 0 : RT_VF_SLOT;
    const RtSlot *s = rt_lookup_handle(st, h);
    if (!s || !s->is_cuda || !s->in_use) return RT_VF_SLOT;
    *(W4dRqSlot *)dst = (W4dRqSlot){1u, (uint64_t)s->dtype, s->numel, (uint64_t)s->dev_ptr, (uint64_t)s->nbytes,
                                    (uint64_t)(uintptr_t)s};
    return 0;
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
/* Copies a message and puts the op number in it. */
static __attribute__((cold, noinline)) int rt_rq_bad(int op, const char *msg, char *errcode, char *errbuf, size_t errsz) {
    rt_rl_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", msg);
    if (errsz > strlen("RQ op _")) errbuf[strlen("RQ op ")] = (char)('0' + op); /* unless the cut dropped it */
    return -1;
}

RT_NOINLINE static int rt_rq_op(RtState *st, int op, const RtVfVerb *v, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtRqFrame fr;
    memset(&fr, 0, offsetof(RtRqFrame, scale));
    fr.req.op = (uint64_t)op;
    fr.req.nslots = v->nslots;
    const int bad = rt_vf_args(st, a, v, rt_rq_slot, fr.slots, sizeof(fr.slots[0]), fr.req.p, &fr.req.f0);
    if (bad == RT_VF_I64) {
        RT_RQ_ERR("ERR_INVALID_ARG", "RQ_MSE_GRAD_BF16: bad N");
        return -1;
    }
    if (bad)
        return rt_rq_bad(op, bad == RT_VF_SLOT ? "RQ op _: invalid slot handle" : bad == RT_VF_INT ? "RQ op _: bad int arg"
                                                                                : "RQ op _: bad float arg", errcode, errbuf, errsz);
    if (w4d_rq_run((const uint8_t *)&fr.req, (int64_t)sizeof(fr.req), (const uint8_t *)fr.slots, (int64_t)sizeof(fr.slots),
                   (uint8_t *)&fr.plan, (int64_t)(sizeof(fr) - offsetof(RtRqFrame, plan))) != 0)
        return rt_rq_bad(op, "RQ op _: invalid args, dtype, alignment, or aliasing", errcode, errbuf, errsz);
    const RtRlCtx *rq = rt_rq_ensure(st, errcode, errbuf, errsz);
    if (!rq)
        return -1;
    if (op == 4 || op == 5) fr.scale = 1.0f / sqrtf((float)(uint32_t)fr.req.p[3]);
    if (op == 5) fr.inv_s = 1.0f / (float)(uint32_t)fr.req.p[1];
    const RtVfStep *at = NULL;
    const CUresult r = rt_vf_submit(st, rq->fn, &fr, fr.step, fr.nstep, true, &at);
    if (r == CUDA_SUCCESS) return 1;
    if (at->fn < 0) RT_RQ_ERR("ERR_CUDA", "RQ_BCE_KL_GRAD: failed to zero loss slot");
    else RT_RQ_ERR("ERR_CUDA", "RQ kernel %s launch failed: %d", RT_RQ_FN_NAMES[op], (int)r);
    return -1;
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
    (void)psz;
    (void)st;
    (void)toks;
    (void)ntoks;
    RT_RQ_ERR("ERR_NO_CUDA", "RQ kernels require -DALIEN_ML_HAVE_W4D_LEAVES");
    return -1;
#else
    if (!rt_rq_supported(st))
        return rt_rl_err_cold(errcode, errbuf, errsz, "ERR_UNSUPPORTED",
                              "RQ kernels require a real NVIDIA CUDA device with sm_80 or newer");
    if (st->cu.is_capturing && ntoks > 3 && !rt_vf_pin_capture(st, toks, ntoks, errcode, errbuf, errsz)) return -1;
    if (ntoks == 3 && strcmp(verb, "RQ_PREPARE") == 0) {
        if (!rt_rq_ensure(st, errcode, errbuf, errsz)) return -1;
        snprintf(payload, psz, "ready");
        return 1;
    }
    RtVfVerb v;
    const int64_t op = w4d_rq_verb((const uint8_t *)verb, (int64_t)strlen(verb), (uint8_t *)&v, (int64_t)sizeof(v));
    if (op < 0) return strcmp(verb, "RQ_PREPARE") ? 0 : rt_rl_err(errcode, errbuf, errsz, "ERR_PARSE", "RQ_PREPARE takes no args");
    if (ntoks != 3 + v.nargs) {
        RT_RQ_ERR("ERR_PARSE", "%s expects %d args", verb, v.nargs);
        return -1;
    }
    return rt_rq_op(st, (int)op, &v, toks + 3, errcode, errbuf, errsz);
#endif
}

#endif /* ALIEN_ML_RT_CUDA_RECSYS_QUANT_H */
