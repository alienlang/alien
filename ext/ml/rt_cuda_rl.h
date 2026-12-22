#ifndef ALIEN_ML_RT_CUDA_RL_H
#define ALIEN_ML_RT_CUDA_RL_H

/* -------------------------------------------------------------------------
 * Fused RL post-training (DPO + GRPO) & batched W4A16+LoRA decode kernels.
 * Targets sm_80 (A100) and sm_90 (H100): 0-byte stack frames, 0 spills.
 *
 * Every kernel is stream-ordered and CUDA-Graph capturable.
 * Wire verbs (tensor tokens accept handle or handle+elem_offset; 0 = absent):
 *
 *   RL_WARMUP
 *   RL_LOGPROB_FWD logits targets out_lp N V ignore_index
 *   RL_WEIGHTED_XENT_BWD logits targets weights dlogits N V ignore_index
 *   RL_GRPO_FWD_BWD logits targets lp_old lp_ref adv out_lp metrics dlogits N V ignore_index clip_eps beta_kl inv_nvalid
 *   RL_W4_DECODE_GEMM x packed scales h b y M N K group rank alpha
 *   RL_KV_BROADCAST src dst P G Hkv plen max_seq dh
 *   RL_PACK_QKV q k v qkv B qd kv
 *   RL_TP_LOGPROB_PART logits targets out_lse out_tgt N V_loc v0 ignore
 *   RL_TP_LOGPROB_FINISH mode loc_lse glob_max glob_se glob_tgt targets out_lse out_lp N ignore
 *   RL_TP_GRPO_WEIGHTS lp_theta lp_old lp_ref adv targets weights metrics N ignore clip_eps beta_kl inv_nvalid
 *   RL_TP_SOFTMAX_BWD logits targets glob_lse weights dlogits N V_loc v0 ignore
 *   RL_TP_DPO_WEIGHTS lp_theta lp_ref targets weights metrics n_pairs seq ignore beta
 *   RL_RECORD_TOKS tok_buf gen_ids pos_ptr base_pos_ptr col_off b_gen hb max_steps
 *   RL_LORA_A_BF16 x a16 h16 M R K
 *   RL_LORA_B_ADD_BF16 h16 b16 y M N R scale
 *
 * Pure-Alien PTX overlay (rt_cuda_rl_ptx.h) is emitted at build time by
 * ext/ml/kernels/emit_ml_ptx.aln from ext/ml/kernels/emit_rl.aln
 * (PTX 7.0, sm_80+; 0 .local, 0 spills, 0 bytes stack frame across
 * sm_80/sm_89/sm_90a/sm_100a/sm_103a).
 * ------------------------------------------------------------------------- */

#include <stddef.h>

#if defined(ALIEN_ML_HAVE_GENERATED_PTX) && !defined(ALIEN_ML_HAVE_W4D_LEAVES)
#error "rt_cuda_rl.h requires -DALIEN_ML_HAVE_W4D_LEAVES + W4D leaf .o on PTX builds"
#endif

#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cuda_rl_ptx.h"
#endif

typedef enum {
    RL_FN_LOGPROB = 0,
    RL_FN_WXENT = 1,
    RL_FN_GRPO = 2,
    RL_FN_W4_M1 = 3,
    RL_FN_W4_M8 = 4,
    RL_FN_W4_M16 = 5,
    RL_FN_KV_BCAST = 6,
    RL_FN_PACK_QKV = 7,
    RL_FN_TP_LP_PART = 8,
    RL_FN_TP_LP_FIN = 9,
    RL_FN_TP_GRPO_W = 10,
    RL_FN_TP_SM_BWD = 11,
    RL_FN_TP_DPO_W = 12,
    RL_FN_REC_TOKS = 13,
    RL_FN_LORA_A = 14,
    RL_FN_LORA_B = 15,
    RL_FN_COUNT = 16
} RtRlFn;

typedef struct {
    CUmodule mod;
    CUfunction fn[RL_FN_COUNT];
} RtRlCtx;
typedef struct {
    RtSlot *slot;
    CUdeviceptr ptr;
    int64_t off, rem;
    RtDtype dt;
    bool present;
} RtRlArg;

typedef struct {
    uint64_t present, dtype;
    int64_t rem;
    uint64_t ptr, slot_id;
} W4dRlSlot;
typedef struct {
    uint64_t op;
    int64_t p[6];
    uint64_t f[3], nslots;
} W4dRlReq;
typedef struct {
    uint64_t gx, gy, bx, aux0, aux1;
} W4dRlPlan;

_Static_assert(sizeof(W4dRlSlot) == 40 && offsetof(W4dRlSlot, present) == 0 && offsetof(W4dRlSlot, dtype) == 8 &&
                   offsetof(W4dRlSlot, rem) == 16 && offsetof(W4dRlSlot, ptr) == 24 &&
                   offsetof(W4dRlSlot, slot_id) == 32,
               "W4dRlSlot layout");
_Static_assert(sizeof(W4dRlReq) == 88 && offsetof(W4dRlReq, op) == 0 && offsetof(W4dRlReq, p) == 8 &&
                   offsetof(W4dRlReq, f) == 56 && offsetof(W4dRlReq, nslots) == 80,
               "W4dRlReq layout");
_Static_assert(sizeof(W4dRlPlan) == 40 && offsetof(W4dRlPlan, gx) == 0 && offsetof(W4dRlPlan, gy) == 8 &&
                   offsetof(W4dRlPlan, bx) == 16 && offsetof(W4dRlPlan, aux0) == 24 && offsetof(W4dRlPlan, aux1) == 32,
               "W4dRlPlan layout");
_Static_assert(DT_F32 == 0 && DT_I32 == 2 && DT_U32 == 3 && DT_BF16 == 8, "RL RtDtype pin");

#ifdef ALIEN_ML_HAVE_W4D_LEAVES
extern int64_t w4d_rl_parse_tok(const uint8_t *tok, int64_t tlen, uint8_t *out, int64_t olen);
extern int64_t w4d_rl_plan_op(const uint8_t *req, int64_t rlen, const uint8_t *slots, int64_t slen, uint8_t *out,
                              int64_t olen);
extern int64_t w4d_rl_w4_chunk(int64_t rem);
#endif

static const char *const RT_RL_FN_NAMES[RL_FN_COUNT] = {
    "rl_logprob_fwd",     "rl_weighted_xent_bwd", "rl_grpo_fwd_bwd",      "rl_w4_decode_m1",
    "rl_w4_decode_m8",    "rl_w4_decode_m16",     "rl_kv_broadcast_bf16", "rl_pack_qkv_bf16",
    "rl_tp_logprob_part", "rl_tp_logprob_finish", "rl_tp_grpo_weights",   "rl_tp_softmax_bwd",
    "rl_tp_dpo_weights",  "rl_record_toks",       "rl_lora_a_bf16",       "rl_lora_b_add_bf16"};

static int rt_rl_err(char *code, char *err, size_t sz, const char *c, const char *msg) {
    snprintf(code, 32, "%s", c);
    snprintf(err, sz, "%s", msg);
    return -1;
}

static void rt_cuda_rl_teardown(void *vp) {
    RtState *st = (RtState *)vp;
    if (!st || !st->cu.rl_ctx)
        return;
    RtRlCtx *cx = (RtRlCtx *)st->cu.rl_ctx;
    bool cap_blocked = st->cu.is_capturing || st->cu.capture_stuck;
    if (cx->mod) {
        if (st->cu.loaded && !st->poisoned && !cap_blocked && st->cu.cuModuleUnload) {
            (void)st->cu.cuModuleUnload(cx->mod);
        } else if (cap_blocked) {
#if defined(RT_HAVE_CUBLAS_DEFER_STUCK_HANDLE)
            (void)rt_cublas_defer_stuck_handle((void *)cx->mod);
#elif !defined(RT_STANDALONE_TEST_NO_CUBLAS_DEFER)
#error "rt_cublas.h must be included before rt_cuda_rl.h"
#endif
        }
    }
    free(cx);
    st->cu.rl_ctx = NULL;
    st->cu.rl_teardown = NULL;
}

#ifdef ALIEN_ML_HAVE_W4D_LEAVES
static RtRlCtx *rt_rl_ensure(RtState *st, char *code, char *err, size_t sz) {
    if (st->cu.rl_ctx)
        return (RtRlCtx *)st->cu.rl_ctx;
    if (st->cu.is_capturing) {
        rt_rl_err(code, err, sz, "ERR_CAPTURE", "RL_WARMUP must run before CUDA Graph capture");
        return NULL;
    }
    if (!st->cu.cuModuleLoadDataEx || !st->cu.cuModuleGetFunction || !st->cu.cuModuleUnload || !st->cu.cuLaunchKernel) {
        rt_rl_err(code, err, sz, "ERR_UNSUPPORTED", "RL requires CUDA driver module/launch symbols");
        return NULL;
    }
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    (void)rt_cuda_rl_teardown;
    rt_rl_err(code, err, sz, "ERR_NO_CUDA", "rl built without generated PTX overlay");
    return NULL;
#else
    RtRlCtx *cx = (RtRlCtx *)calloc(1, sizeof(RtRlCtx));
    if (!cx) {
        rt_rl_err(code, err, sz, "ERR_OOM", "rl ctx alloc failed");
        return NULL;
    }
    CUresult r = st->cu.cuModuleLoadDataEx(&cx->mod, RT_CUDA_RL_PTX, 0, NULL, NULL);
    if (r != CUDA_SUCCESS) {
        free(cx);
        snprintf(code, 32, "ERR_CUDA");
        snprintf(err, sz, "RL cuModuleLoadData failed: %d", (int)r);
        return NULL;
    }
    for (int i = 0; i < RL_FN_COUNT; ++i) {
        if ((r = st->cu.cuModuleGetFunction(&cx->fn[i], cx->mod, RT_RL_FN_NAMES[i])) != CUDA_SUCCESS) {
            st->cu.cuModuleUnload(cx->mod);
            free(cx);
            snprintf(code, 32, "ERR_CUDA");
            snprintf(err, sz, "RL cuModuleGetFunction(%s) failed: %d", RT_RL_FN_NAMES[i], (int)r);
            return NULL;
        }
    }
    st->cu.rl_ctx = cx;
    st->cu.rl_teardown = rt_cuda_rl_teardown;
    return cx;
#endif
}

static inline bool rt_rl_parse_arg(RtState *st, const char *tok, RtRlArg *out, char *code, char *err, size_t sz) {
    memset(out, 0, sizeof(*out));
    uint64_t pair[2] = {0, 0};
    int64_t prc = w4d_rl_parse_tok((const uint8_t *)tok, (int64_t)strlen(tok), (uint8_t *)pair, 16);
    if (prc < 0) {
        rt_rl_err(code, err, sz, "ERR_PARSE", "RL bad handle+offset token");
        return false;
    }
    if (prc == 0)
        return true;
    RtSlot *s = rt_lookup_handle(st, pair[0]);
    if (!s || !s->is_cuda || !s->dev_ptr || s->numel < 0) {
        rt_rl_err(code, err, sz, "ERR_STALE_HANDLE", "RL invalid handle");
        return false;
    }
    int64_t off = (int64_t)pair[1];
    if (off > s->numel) {
        rt_rl_err(code, err, sz, "ERR_INVALID_ARG", "RL offset out of bounds");
        return false;
    }
    out->slot = s;
    out->off = off;
    out->rem = s->numel - off;
    out->dt = s->dtype;
    out->ptr = s->dev_ptr + (CUdeviceptr)((uint64_t)off * (uint64_t)rt_dtype_size(s->dtype));
    out->present = true;
    return true;
}

static inline int rt_rl_launch2(RtState *st, RtRlCtx *cx, RtRlFn fn, unsigned gx, unsigned gy, unsigned bx,
                                void **params, char *code, char *err, size_t sz) {
    CUresult r = st->cu.cuLaunchKernel(cx->fn[fn], gx, gy, 1u, bx, 1u, 1u, 0u, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) {
        snprintf(code, 32, "ERR_CUDA");
        snprintf(err, sz, "RL launch %s failed: %d", RT_RL_FN_NAMES[fn], (int)r);
        return -1;
    }
    st->cuda_launches++;
    return 1;
}

static inline bool rt_rl_f32(const char *s, float *out, uint64_t *bits) {
    float v = 0.0f;
    if (!rt_ext_parse_f32(s, &v) || !isfinite(v))
        return false;
    uint32_t u = 0;
    memcpy(&u, &v, 4u);
    *out = v;
    *bits = (uint64_t)u;
    return true;
}

static int rt_rl_dispatch_op(RtState *st, RtRlCtx *cx, int op, char **a, int na, char *code, char *err, size_t sz) {
    /* Per-op schema (ops 0..13): nargs, ns, nints, nfloats, ign_idx (-1 if none), fn_id, has_bf16_arg, mode_first */
    static const struct {
        uint8_t nargs, ns, ni, nf, fn, has_bf16, mode_first;
        int8_t ign;
    } cfg[] = {
        {6, 3, 3, 0, RL_FN_LOGPROB, 1, 0, 2},    /* 0: LOGPROB_FWD */
        {7, 4, 3, 0, RL_FN_WXENT, 1, 0, 2},      /* 1: WEIGHTED_XENT_BWD */
        {14, 8, 3, 3, RL_FN_GRPO, 1, 0, 2},      /* 2: GRPO_FWD_BWD */
        {12, 6, 5, 1, RL_FN_W4_M1, 0, 0, -1},    /* 3: W4_DECODE_GEMM */
        {8, 2, 6, 0, RL_FN_KV_BCAST, 0, 0, -1},  /* 4: KV_BROADCAST */
        {7, 4, 3, 0, RL_FN_PACK_QKV, 0, 0, -1},  /* 5: PACK_QKV */
        {8, 4, 4, 0, RL_FN_TP_LP_PART, 1, 0, 3}, /* 6: TP_LOGPROB_PART */
        {10, 7, 3, 0, RL_FN_TP_LP_FIN, 0, 1, 2}, /* 7: TP_LOGPROB_FINISH */
        {12, 7, 2, 3, RL_FN_TP_GRPO_W, 0, 0, 1}, /* 8: TP_GRPO_WEIGHTS */
        {9, 5, 4, 0, RL_FN_TP_SM_BWD, 1, 0, 3},  /* 9: TP_SOFTMAX_BWD */
        {9, 5, 3, 1, RL_FN_TP_DPO_W, 0, 0, 2},   /* 10: TP_DPO_WEIGHTS */
        {8, 4, 4, 0, RL_FN_REC_TOKS, 0, 0, -1},  /* 11: RECORD_TOKS */
        {6, 3, 3, 0, RL_FN_LORA_A, 0, 0, -1},    /* 12: LORA_A_BF16 */
        {7, 3, 3, 1, RL_FN_LORA_B, 0, 0, -1},    /* 13: LORA_B_ADD_BF16 */
    };
    if (na != cfg[op].nargs)
        return rt_rl_err(code, err, sz, "ERR_PARSE", "RL wrong argument count");
    const int ns = cfg[op].ns, ni = cfg[op].ni, nf = cfg[op].nf, mf = cfg[op].mode_first;
    RtRlArg args[8];
    W4dRlSlot sm[8];
    W4dRlReq req;
    W4dRlPlan pl;
    memset(args, 0, sizeof(args));
    memset(sm, 0, sizeof(sm));
    memset(&req, 0, sizeof(req));
    memset(&pl, 0, sizeof(pl));
    req.op = (uint64_t)op;
    req.nslots = (uint64_t)ns;
    int iv[6] = {0};
    float fv[3] = {0.0f, 0.0f, 0.0f};
    if (mf) {
        if (!rt_parse_int(a[0], &iv[0]))
            return rt_rl_err(code, err, sz, "ERR_PARSE", "RL_TP_LOGPROB_FINISH bad mode");
        req.p[0] = (int64_t)iv[0];
    }
    for (int i = 0; i < ns; ++i) {
        if (!rt_rl_parse_arg(st, a[i + mf], &args[i], code, err, sz))
            return -1;
        if (args[i].present) {
            sm[i].present = 1u;
            sm[i].dtype = (uint64_t)args[i].dt;
            sm[i].rem = args[i].rem;
            sm[i].ptr = (uint64_t)args[i].ptr;
            sm[i].slot_id = (uint64_t)(uintptr_t)args[i].slot;
        }
    }
    for (int i = mf; i < ni; ++i) {
        int aidx = ns + i;
        if (i == cfg[op].ign) {
            int64_t ig = 0;
            if (!rt_parse_i64(a[aidx], &ig))
                return rt_rl_err(code, err, sz, "ERR_PARSE", "RL bad ignore_index");
            req.p[i] = ig;
            iv[i] = (int)ig;
        } else {
            if (!rt_parse_int(a[aidx], &iv[i]))
                return rt_rl_err(code, err, sz, "ERR_PARSE", "RL bad integer arg");
            req.p[i] = (int64_t)iv[i];
        }
    }
    for (int i = 0; i < nf; ++i) {
        if (!rt_rl_f32(a[ns + ni + i], &fv[i], &req.f[i]))
            return rt_rl_err(code, err, sz, "ERR_PARSE", "RL bad float arg");
    }
    int64_t prc = w4d_rl_plan_op((const uint8_t *)&req, (int64_t)sizeof(req), (const uint8_t *)sm,
                                 (int64_t)(sizeof(W4dRlSlot) * (size_t)ns), (uint8_t *)&pl, (int64_t)sizeof(pl));
    if (prc != 0)
        return rt_rl_err(code, err, sz, prc == -1 ? "ERR_PARSE" : "ERR_INVALID_ARG",
                         prc == -1 ? "RL bad scalar args" : "RL dtype/size/align/aliasing mismatch");
    if (op == 3) {
        int M = iv[0], N = iv[1], K = iv[2], gshift = (int)pl.aux0, R = iv[4];
        float alpha = fv[0];
        for (int m0 = 0; m0 < M;) {
            int64_t cw = w4d_rl_w4_chunk((int64_t)(M - m0));
            int chunk = (int)(cw & 0xff), fn_id = (int)(cw >> 8);
            CUdeviceptr px = args[0].ptr + (CUdeviceptr)((uint64_t)m0 * (uint64_t)K * 2ULL);
            CUdeviceptr ppk = args[1].ptr, psc = args[2].ptr;
            CUdeviceptr ph = (alpha != 0.0f && R > 0 && args[3].present)
                                 ? (args[3].ptr + (CUdeviceptr)((uint64_t)m0 * (uint64_t)R * 4ULL))
                                 : 0;
            CUdeviceptr pb = (alpha != 0.0f && R > 0 && args[4].present) ? args[4].ptr : 0;
            CUdeviceptr py = args[5].ptr + (CUdeviceptr)((uint64_t)m0 * (uint64_t)N * 2ULL);
            void *params[] = {&px, &ppk, &psc, &ph, &pb, &py, &chunk, &N, &K, &gshift, &R, &alpha};
            int rc = rt_rl_launch2(st, cx, (RtRlFn)fn_id, (unsigned)pl.gx, 1u, (unsigned)pl.bx, params, code, err, sz);
            if (rc < 0)
                return rc;
            m0 += chunk;
        }
        return 1;
    }
    CUdeviceptr dp[8];
    for (int i = 0; i < ns; ++i)
        dp[i] = args[i].present ? args[i].ptr : (CUdeviceptr)0;
    int is_bf16 = (int)pl.aux0;
    void *params[20];
    int np = 0;
    if (mf)
        params[np++] = &iv[0];
    for (int i = 0; i < ns; ++i)
        params[np++] = &dp[i];
    for (int i = mf; i < ni; ++i)
        params[np++] = &iv[i];
    for (int i = 0; i < nf; ++i)
        params[np++] = &fv[i];
    if (cfg[op].has_bf16)
        params[np++] = &is_bf16;
    return rt_rl_launch2(st, cx, (RtRlFn)cfg[op].fn, (unsigned)pl.gx, (unsigned)pl.gy, (unsigned)pl.bx, params, code,
                         err, sz);
}
#endif

static int rt_cuda_rl_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks, char *code, char *err,
                                   size_t sz) {
    if (strncmp(verb, "RL_", 3) != 0)
        return 0;
#ifndef ALIEN_ML_HAVE_W4D_LEAVES
    (void)st;
    (void)toks;
    (void)ntoks;
    (void)rt_cuda_rl_teardown;
    return rt_rl_err(code, err, sz, "ERR_NO_CUDA", "RL kernels require -DALIEN_ML_HAVE_W4D_LEAVES");
#else
    int arch = 0;
    if (!st->is_cuda || !st->cu.loaded || st->cu.is_mock || strncmp(st->sm_arch, "sm_", 3) != 0 ||
        !rt_parse_int(st->sm_arch + 3, &arch) || arch < 80)
        return rt_rl_err(code, err, sz, "ERR_UNSUPPORTED", "RL kernels require CUDA sm_80 or newer");
    RtRlCtx *cx = rt_rl_ensure(st, code, err, sz);
    if (!cx)
        return -1;
    if (strcmp(verb, "RL_WARMUP") == 0)
        return ntoks == 3 ? 1 : rt_rl_err(code, err, sz, "ERR_PARSE", "RL_WARMUP takes 0 args");
    static const char *const verbs[14] = {
        "RL_LOGPROB_FWD",    "RL_WEIGHTED_XENT_BWD", "RL_GRPO_FWD_BWD",      "RL_W4_DECODE_GEMM",  "RL_KV_BROADCAST",
        "RL_PACK_QKV",       "RL_TP_LOGPROB_PART",   "RL_TP_LOGPROB_FINISH", "RL_TP_GRPO_WEIGHTS", "RL_TP_SOFTMAX_BWD",
        "RL_TP_DPO_WEIGHTS", "RL_RECORD_TOKS",       "RL_LORA_A_BF16",       "RL_LORA_B_ADD_BF16"};
    for (int i = 0; i < 14; ++i)
        if (strcmp(verb, verbs[i]) == 0)
            return rt_rl_dispatch_op(st, cx, i, toks + 3, ntoks - 3, code, err, sz);
    return rt_rl_err(code, err, sz, "ERR_PARSE", "unknown RL verb");
#endif
}

#endif /* ALIEN_ML_RT_CUDA_RL_H */
