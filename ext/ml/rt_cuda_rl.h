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


/* Pure-Alien PTX emitted into build-time overlay rt_cuda_rl_ptx.h
 * by ext/ml/kernels/emit_ml_ptx.aln (source: ext/ml/kernels/emit_rl.aln). */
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
    int64_t off;
    int64_t rem;
    RtDtype dt;
    bool present;
} RtRlArg;

static const char *const RT_RL_FN_NAMES[RL_FN_COUNT] = {
    "rl_logprob_fwd",
    "rl_weighted_xent_bwd",
    "rl_grpo_fwd_bwd",
    "rl_w4_decode_m1",
    "rl_w4_decode_m8",
    "rl_w4_decode_m16",
    "rl_kv_broadcast_bf16",
    "rl_pack_qkv_bf16",
    "rl_tp_logprob_part",
    "rl_tp_logprob_finish",
    "rl_tp_grpo_weights",
    "rl_tp_softmax_bwd",
    "rl_tp_dpo_weights",
    "rl_record_toks",
    "rl_lora_a_bf16",
    "rl_lora_b_add_bf16"
};

static int rt_rl_err(char *code, char *err, size_t sz, const char *c, const char *msg) {
    snprintf(code, 32, "%s", c);
    snprintf(err, sz, "%s", msg);
    return -1;
}

static void rt_cuda_rl_teardown(void *vp) {
    RtState *st = (RtState *)vp;
    if (!st || !st->cu.rl_ctx) return;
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

static RtRlCtx *rt_rl_ensure(RtState *st, char *code, char *err, size_t sz) {
    if (st->cu.rl_ctx) return (RtRlCtx *)st->cu.rl_ctx;
    if (st->cu.is_capturing) {
        rt_rl_err(code, err, sz, "ERR_CAPTURE", "RL_WARMUP must run before CUDA Graph capture");
        return NULL;
    }
    if (!st->cu.cuModuleLoadDataEx || !st->cu.cuModuleGetFunction ||
        !st->cu.cuModuleUnload || !st->cu.cuLaunchKernel) {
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
        r = st->cu.cuModuleGetFunction(&cx->fn[i], cx->mod, RT_RL_FN_NAMES[i]);
        if (r != CUDA_SUCCESS) {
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

static bool rt_rl_parse_arg(RtState *st, const char *tok, RtRlArg *out, char *code, char *err, size_t sz) {
    memset(out, 0, sizeof(*out));
    if (strcmp(tok, "0") == 0) return true;
    const char *plus = strchr(tok, '+');
    char hbuf[64];
    int64_t off = 0;
    if (plus) {
        size_t n = (size_t)(plus - tok);
        if (n == 0 || n >= sizeof(hbuf) || !rt_parse_i64(plus + 1, &off) || off < 0) {
            rt_rl_err(code, err, sz, "ERR_PARSE", "RL bad handle+offset token");
            return false;
        }
        memcpy(hbuf, tok, n);
        hbuf[n] = '\0';
    } else {
        size_t n = strlen(tok);
        if (n == 0 || n >= sizeof(hbuf)) {
            rt_rl_err(code, err, sz, "ERR_PARSE", "RL bad handle token");
            return false;
        }
        memcpy(hbuf, tok, n + 1);
    }
    uint64_t hid = 0;
    if (!rt_parse_u64(hbuf, &hid) || hid == 0) {
        rt_rl_err(code, err, sz, "ERR_PARSE", "RL bad handle");
        return false;
    }
    RtSlot *s = rt_lookup_handle(st, hid);
    if (!s || !s->is_cuda || !s->dev_ptr || s->numel < 0) {
        rt_rl_err(code, err, sz, "ERR_STALE_HANDLE", "RL invalid handle");
        return false;
    }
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

/* True when the bytes a kernel touches through a (na elements) and b (nb elements) overlap, or when both tokens name
 * the same slot. Slot identity alone is not enough: distinct handles can alias one device buffer (two DLPack
 * wrap_cuda / from_dlpack imports of one tensor, or of overlapping views). */
static bool rt_rl_overlap(const RtRlArg *a, int64_t na, const RtRlArg *b, int64_t nb) {
    if (!a->present || !b->present) return false;
    if (a->slot == b->slot) return true;
    uint64_t ea = (uint64_t)(na > 0 ? na : 1) * (uint64_t)rt_dtype_size(a->dt);
    uint64_t eb = (uint64_t)(nb > 0 ? nb : 1) * (uint64_t)rt_dtype_size(b->dt);
    uint64_t pa = (uint64_t)a->ptr, pb = (uint64_t)b->ptr;
    return pa <= pb ? (pb - pa) < ea : (pa - pb) < eb;
}

static int rt_rl_launch2(RtState *st, RtRlCtx *cx, RtRlFn fn, unsigned gx, unsigned gy, unsigned bx,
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

static int rt_rl_launch(RtState *st, RtRlCtx *cx, RtRlFn fn, unsigned gx, unsigned bx,
                        void **params, char *code, char *err, size_t sz) {
    return rt_rl_launch2(st, cx, fn, gx, 1u, bx, params, code, err, sz);
}

static bool rt_rl_f32(const char *s, float *out) {
    float v = 0.0f;
    if (!rt_ext_parse_f32(s, &v) || !isfinite(v)) return false;
    *out = v;
    return true;
}

static int rt_rl_dispatch_logprob(RtState *st, RtRlCtx *cx, char **a, int na, char *code, char *err, size_t sz) {
    if (na != 6) return rt_rl_err(code, err, sz, "ERR_PARSE", "RL_LOGPROB_FWD expects logits targets out_lp N V ignore");
    RtRlArg lg, tg, lp;
    int N = 0, V = 0;
    int64_t ign64 = -100;
    if (!rt_rl_parse_arg(st, a[0], &lg, code, err, sz) || !rt_rl_parse_arg(st, a[1], &tg, code, err, sz) ||
        !rt_rl_parse_arg(st, a[2], &lp, code, err, sz)) return -1;
    if (!rt_parse_int(a[3], &N) || !rt_parse_int(a[4], &V) || !rt_parse_i64(a[5], &ign64) ||
        N <= 0 || V <= 0 || N > INT32_MAX - 65535 || V > INT32_MAX - 1024 ||
        ign64 < INT32_MIN || ign64 > INT32_MAX)
        return rt_rl_err(code, err, sz, "ERR_PARSE", "RL_LOGPROB_FWD bad N/V/ignore");
    int64_t nv = (int64_t)N * (int64_t)V;
    if (!lg.present || !tg.present || !lp.present || (lg.dt != DT_BF16 && lg.dt != DT_F32) ||
        tg.dt != DT_I32 || lp.dt != DT_F32 || lg.rem < nv || tg.rem < N || lp.rem < N ||
        rt_rl_overlap(&lp, N, &lg, nv) || rt_rl_overlap(&lp, N, &tg, N))
        return rt_rl_err(code, err, sz, "ERR_INVALID_ARG", "RL_LOGPROB_FWD dtype/size/aliasing mismatch");
    int ign = (int)ign64, is_bf16 = lg.dt == DT_BF16 ? 1 : 0;
    CUdeviceptr p0 = lg.ptr, p1 = tg.ptr, p2 = lp.ptr;
    void *params[] = {&p0, &p1, &p2, &N, &V, &ign, &is_bf16};
    unsigned gx = (unsigned)(N < 65535 ? N : 65535);
    return rt_rl_launch(st, cx, RL_FN_LOGPROB, gx, 256u, params, code, err, sz);
}

static int rt_rl_dispatch_wxent(RtState *st, RtRlCtx *cx, char **a, int na, char *code, char *err, size_t sz) {
    if (na != 7) return rt_rl_err(code, err, sz, "ERR_PARSE", "RL_WEIGHTED_XENT_BWD expects logits targets weights dlogits N V ignore");
    RtRlArg lg, tg, wt, dl;
    int N = 0, V = 0;
    int64_t ign64 = -100;
    if (!rt_rl_parse_arg(st, a[0], &lg, code, err, sz) || !rt_rl_parse_arg(st, a[1], &tg, code, err, sz) ||
        !rt_rl_parse_arg(st, a[2], &wt, code, err, sz) || !rt_rl_parse_arg(st, a[3], &dl, code, err, sz)) return -1;
    if (!rt_parse_int(a[4], &N) || !rt_parse_int(a[5], &V) || !rt_parse_i64(a[6], &ign64) ||
        N <= 0 || V <= 0 || N > INT32_MAX - 65535 || V > INT32_MAX - 1024 ||
        ign64 < INT32_MIN || ign64 > INT32_MAX)
        return rt_rl_err(code, err, sz, "ERR_PARSE", "RL_WEIGHTED_XENT_BWD bad N/V/ignore");
    int64_t nv = (int64_t)N * (int64_t)V;
    if (!lg.present || !tg.present || !wt.present || !dl.present || (lg.dt != DT_BF16 && lg.dt != DT_F32) ||
        dl.dt != lg.dt || tg.dt != DT_I32 || wt.dt != DT_F32 ||
        lg.rem < nv || dl.rem < nv || tg.rem < N || wt.rem < N ||
        (dl.ptr != lg.ptr && rt_rl_overlap(&dl, nv, &lg, nv)) || rt_rl_overlap(&dl, nv, &tg, N) ||
        rt_rl_overlap(&dl, nv, &wt, N))
        return rt_rl_err(code, err, sz, "ERR_INVALID_ARG", "RL_WEIGHTED_XENT_BWD dtype/size/aliasing mismatch");
    int ign = (int)ign64, is_bf16 = lg.dt == DT_BF16 ? 1 : 0;
    CUdeviceptr p0 = lg.ptr, p1 = tg.ptr, p2 = wt.ptr, p3 = dl.ptr;
    void *params[] = {&p0, &p1, &p2, &p3, &N, &V, &ign, &is_bf16};
    unsigned gx = (unsigned)(N < 65535 ? N : 65535);
    return rt_rl_launch(st, cx, RL_FN_WXENT, gx, 256u, params, code, err, sz);
}

static int rt_rl_dispatch_grpo(RtState *st, RtRlCtx *cx, char **a, int na, char *code, char *err, size_t sz) {
    if (na != 14) return rt_rl_err(code, err, sz, "ERR_PARSE", "RL_GRPO_FWD_BWD expects 14 args");
    RtRlArg lg, tg, lpo, lpr, adv, olp, met, dl;
    int N = 0, V = 0;
    int64_t ign64 = -100;
    float ceps = 0.2f, bkl = 0.04f, inv_nv = 1.0f;
    if (!rt_rl_parse_arg(st, a[0], &lg, code, err, sz) || !rt_rl_parse_arg(st, a[1], &tg, code, err, sz) ||
        !rt_rl_parse_arg(st, a[2], &lpo, code, err, sz) || !rt_rl_parse_arg(st, a[3], &lpr, code, err, sz) ||
        !rt_rl_parse_arg(st, a[4], &adv, code, err, sz) || !rt_rl_parse_arg(st, a[5], &olp, code, err, sz) ||
        !rt_rl_parse_arg(st, a[6], &met, code, err, sz) || !rt_rl_parse_arg(st, a[7], &dl, code, err, sz)) return -1;
    if (!rt_parse_int(a[8], &N) || !rt_parse_int(a[9], &V) || !rt_parse_i64(a[10], &ign64) ||
        !rt_rl_f32(a[11], &ceps) || !rt_rl_f32(a[12], &bkl) || !rt_rl_f32(a[13], &inv_nv) ||
        N <= 0 || V <= 0 || N > INT32_MAX - 65535 || V > INT32_MAX - 1024 ||
        ceps < 0.0f || bkl < 0.0f || inv_nv < 0.0f || ign64 < INT32_MIN || ign64 > INT32_MAX)
        return rt_rl_err(code, err, sz, "ERR_PARSE", "RL_GRPO_FWD_BWD bad scalar args");
    int64_t nv = (int64_t)N * (int64_t)V;
    if (!lg.present || !tg.present || !lpr.present || !adv.present || !met.present ||
        (lg.dt != DT_BF16 && lg.dt != DT_F32) || tg.dt != DT_I32 || lpr.dt != DT_F32 ||
        adv.dt != DT_F32 || met.dt != DT_F32 || lg.rem < nv || tg.rem < N || lpr.rem < N ||
        adv.rem < N || met.rem < 4 || (lpo.present && (lpo.dt != DT_F32 || lpo.rem < N)) ||
        (olp.present && (olp.dt != DT_F32 || olp.rem < N)) ||
        (dl.present && (dl.dt != lg.dt || dl.rem < nv)) ||
        (dl.present && ((dl.ptr != lg.ptr && rt_rl_overlap(&dl, nv, &lg, nv)) || rt_rl_overlap(&dl, nv, &tg, N) ||
                        rt_rl_overlap(&dl, nv, &lpr, N) || rt_rl_overlap(&dl, nv, &adv, N) ||
                        rt_rl_overlap(&dl, nv, &met, 4) || rt_rl_overlap(&dl, nv, &lpo, N) ||
                        rt_rl_overlap(&dl, nv, &olp, N))) ||
        rt_rl_overlap(&olp, N, &lg, nv) || rt_rl_overlap(&olp, N, &tg, N) || rt_rl_overlap(&olp, N, &met, 4) ||
        rt_rl_overlap(&olp, N, &lpr, N) || rt_rl_overlap(&olp, N, &adv, N) || rt_rl_overlap(&olp, N, &lpo, N) ||
        rt_rl_overlap(&met, 4, &lg, nv) || rt_rl_overlap(&met, 4, &tg, N) || rt_rl_overlap(&met, 4, &lpr, N) ||
        rt_rl_overlap(&met, 4, &adv, N) || rt_rl_overlap(&met, 4, &lpo, N))
        return rt_rl_err(code, err, sz, "ERR_INVALID_ARG", "RL_GRPO_FWD_BWD dtype/size/aliasing mismatch");
    int ign = (int)ign64, is_bf16 = lg.dt == DT_BF16 ? 1 : 0;
    CUdeviceptr p0 = lg.ptr, p1 = tg.ptr, p2 = lpo.present ? lpo.ptr : 0, p3 = lpr.ptr, p4 = adv.ptr;
    CUdeviceptr p5 = olp.present ? olp.ptr : 0, p6 = met.ptr, p7 = dl.present ? dl.ptr : 0;
    void *params[] = {&p0, &p1, &p2, &p3, &p4, &p5, &p6, &p7, &N, &V, &ign, &ceps, &bkl, &inv_nv, &is_bf16};
    unsigned gx = (unsigned)(N < 65535 ? N : 65535);
    return rt_rl_launch(st, cx, RL_FN_GRPO, gx, 256u, params, code, err, sz);
}

static int rt_rl_dispatch_w4dec(RtState *st, RtRlCtx *cx, char **a, int na, char *code, char *err, size_t sz) {
    if (na != 12) return rt_rl_err(code, err, sz, "ERR_PARSE", "RL_W4_DECODE_GEMM expects 12 args");
    RtRlArg x, pk, sc, h, b, y;
    int M = 0, N = 0, K = 0, grp = 0, R = 0;
    float alpha = 0.0f;
    if (!rt_rl_parse_arg(st, a[0], &x, code, err, sz) || !rt_rl_parse_arg(st, a[1], &pk, code, err, sz) ||
        !rt_rl_parse_arg(st, a[2], &sc, code, err, sz) || !rt_rl_parse_arg(st, a[3], &h, code, err, sz) ||
        !rt_rl_parse_arg(st, a[4], &b, code, err, sz) || !rt_rl_parse_arg(st, a[5], &y, code, err, sz)) return -1;
    if (!rt_parse_int(a[6], &M) || !rt_parse_int(a[7], &N) || !rt_parse_int(a[8], &K) ||
        !rt_parse_int(a[9], &grp) || !rt_parse_int(a[10], &R) || !rt_rl_f32(a[11], &alpha) ||
        M <= 0 || N <= 0 || K <= 0 || (K & 7) != 0 || (grp != 32 && grp != 64 && grp != 128) ||
        (K % grp) != 0 || R < 0 || R > INT32_MAX - 31)
        return rt_rl_err(code, err, sz, "ERR_PARSE", "RL_W4_DECODE_GEMM bad dims/group");
    int64_t ng = (int64_t)N * (int64_t)(K / grp);
    if (!x.present || !pk.present || !sc.present || !y.present || x.dt != DT_BF16 || y.dt != DT_BF16 ||
        (pk.dt != DT_I32 && pk.dt != DT_U32) || sc.dt != DT_F32 || ((uint64_t)x.ptr & 15ULL) != 0ULL ||
        x.rem < (int64_t)M * K || pk.rem < (int64_t)N * (K / 8) || sc.rem < ng || y.rem < (int64_t)M * N ||
        rt_rl_overlap(&y, (int64_t)M * N, &x, (int64_t)M * K) ||
        rt_rl_overlap(&y, (int64_t)M * N, &pk, (int64_t)N * (K / 8)) || rt_rl_overlap(&y, (int64_t)M * N, &sc, ng))
        return rt_rl_err(code, err, sz, "ERR_INVALID_ARG", "RL_W4_DECODE_GEMM dtype/size/align/aliasing mismatch");
    if (alpha != 0.0f && R > 0) {
        if (!h.present || !b.present || h.dt != DT_F32 || b.dt != DT_BF16 ||
            h.rem < (int64_t)M * R || b.rem < (int64_t)N * R ||
            rt_rl_overlap(&y, (int64_t)M * N, &h, (int64_t)M * R) || rt_rl_overlap(&y, (int64_t)M * N, &b, (int64_t)N * R))
            return rt_rl_err(code, err, sz, "ERR_INVALID_ARG", "RL_W4_DECODE_GEMM bad h/b adapter slots");
    }
    int gshift = grp == 32 ? 5 : (grp == 64 ? 6 : 7);
    uint64_t gx64 = ((uint64_t)(uint32_t)N + 3ULL) / 4ULL;
    if (gx64 > 0x7fffffffULL) return rt_rl_err(code, err, sz, "ERR_INVALID_ARG", "RL_W4_DECODE_GEMM grid overflow");
    unsigned gx = (unsigned)gx64;
    for (int m0 = 0; m0 < M; ) {
        int rem = M - m0;
        int chunk = rem == 1 ? 1 : (rem <= 8 ? rem : (rem <= 16 ? rem : 16));
        RtRlFn fn = chunk == 1 ? RL_FN_W4_M1 : (chunk <= 8 ? RL_FN_W4_M8 : RL_FN_W4_M16);
        CUdeviceptr px = x.ptr + (CUdeviceptr)((uint64_t)m0 * (uint64_t)K * 2ULL);
        CUdeviceptr py = y.ptr + (CUdeviceptr)((uint64_t)m0 * (uint64_t)N * 2ULL);
        CUdeviceptr ph = (alpha != 0.0f && R > 0 && h.present) ? (h.ptr + (CUdeviceptr)((uint64_t)m0 * (uint64_t)R * 4ULL)) : 0;
        CUdeviceptr pb = (alpha != 0.0f && R > 0 && b.present) ? b.ptr : 0;
        CUdeviceptr ppk = pk.ptr, psc = sc.ptr;
        void *params[] = {&px, &ppk, &psc, &ph, &pb, &py, &chunk, &N, &K, &gshift, &R, &alpha};
        int rc = rt_rl_launch(st, cx, fn, gx, 128u, params, code, err, sz);
        if (rc < 0) return rc;
        m0 += chunk;
    }
    return 1;
}

static int rt_rl_dispatch_kv_bcast(RtState *st, RtRlCtx *cx, char **a, int na, char *code, char *err, size_t sz) {
    if (na != 8) return rt_rl_err(code, err, sz, "ERR_PARSE", "RL_KV_BROADCAST expects src dst P G Hkv plen max_seq dh");
    RtRlArg src, dst;
    int P = 0, G = 0, Hkv = 0, plen = 0, mseq = 0, dh = 0;
    if (!rt_rl_parse_arg(st, a[0], &src, code, err, sz) || !rt_rl_parse_arg(st, a[1], &dst, code, err, sz)) return -1;
    if (!rt_parse_int(a[2], &P) || !rt_parse_int(a[3], &G) || !rt_parse_int(a[4], &Hkv) ||
        !rt_parse_int(a[5], &plen) || !rt_parse_int(a[6], &mseq) || !rt_parse_int(a[7], &dh) ||
        P <= 0 || G <= 0 || Hkv <= 0 || plen <= 0 || mseq < plen || dh <= 0)
        return rt_rl_err(code, err, sz, "ERR_PARSE", "RL_KV_BROADCAST bad dims");
    int64_t ph = 0, sn0 = 0, sn = 0, pg = 0, pgh = 0, pghm = 0, dn = 0;
    if (__builtin_mul_overflow((int64_t)P, (int64_t)Hkv, &ph) ||
        __builtin_mul_overflow(ph, (int64_t)plen, &sn0) ||
        __builtin_mul_overflow(sn0, (int64_t)dh, &sn) ||
        __builtin_mul_overflow((int64_t)P, (int64_t)G, &pg) ||
        __builtin_mul_overflow(pg, (int64_t)Hkv, &pgh) ||
        __builtin_mul_overflow(pgh, (int64_t)mseq, &pghm) ||
        __builtin_mul_overflow(pghm, (int64_t)dh, &dn))
        return rt_rl_err(code, err, sz, "ERR_INVALID_ARG", "RL_KV_BROADCAST element count overflow");
    if (!src.present || !dst.present || rt_rl_overlap(&dst, dn, &src, sn) ||
        src.dt != DT_BF16 || dst.dt != DT_BF16 || src.rem < sn || dst.rem < dn)
        return rt_rl_err(code, err, sz, "ERR_INVALID_ARG", "RL_KV_BROADCAST dtype/size/aliasing mismatch");
    bool v8 = ((dh & 7) == 0 && (((uint64_t)src.ptr & 15ULL) == 0ULL) && (((uint64_t)dst.ptr & 15ULL) == 0ULL));
    uint64_t work = (uint64_t)pgh * (uint64_t)plen * (uint64_t)(v8 ? (dh >> 3) : dh);
    uint64_t gx64 = (work + 255ULL) / 256ULL;
    if (gx64 > 0x7fffffffULL) return rt_rl_err(code, err, sz, "ERR_INVALID_ARG", "RL_KV_BROADCAST grid overflow");
    unsigned gx = (unsigned)gx64;
    CUdeviceptr p0 = src.ptr, p1 = dst.ptr;
    void *params[] = {&p0, &p1, &P, &G, &Hkv, &plen, &mseq, &dh};
    return rt_rl_launch(st, cx, RL_FN_KV_BCAST, gx, 256u, params, code, err, sz);
}

static int rt_rl_dispatch_pack_qkv(RtState *st, RtRlCtx *cx, char **a, int na, char *code, char *err, size_t sz) {
    if (na != 7) return rt_rl_err(code, err, sz, "ERR_PARSE", "RL_PACK_QKV expects q k v qkv B qd kv");
    RtRlArg q, k, v, qkv;
    int B = 0, qd = 0, kv = 0;
    if (!rt_rl_parse_arg(st, a[0], &q, code, err, sz) || !rt_rl_parse_arg(st, a[1], &k, code, err, sz) ||
        !rt_rl_parse_arg(st, a[2], &v, code, err, sz) || !rt_rl_parse_arg(st, a[3], &qkv, code, err, sz)) return -1;
    if (!rt_parse_int(a[4], &B) || !rt_parse_int(a[5], &qd) || !rt_parse_int(a[6], &kv) || B <= 0 || qd <= 0 || kv <= 0)
        return rt_rl_err(code, err, sz, "ERR_PARSE", "RL_PACK_QKV bad dims");
    int64_t ld64 = (int64_t)qd + 2LL * (int64_t)kv;
    int64_t qkv_need = 0;
    if (ld64 > INT32_MAX || __builtin_mul_overflow((int64_t)B, ld64, &qkv_need))
        return rt_rl_err(code, err, sz, "ERR_INVALID_ARG", "RL_PACK_QKV size overflow");
    if (!q.present || !k.present || !v.present || !qkv.present ||
        q.dt != DT_BF16 || k.dt != DT_BF16 || v.dt != DT_BF16 || qkv.dt != DT_BF16 ||
        rt_rl_overlap(&qkv, qkv_need, &q, (int64_t)B * qd) || rt_rl_overlap(&qkv, qkv_need, &k, (int64_t)B * kv) ||
        rt_rl_overlap(&qkv, qkv_need, &v, (int64_t)B * kv) ||
        q.rem < (int64_t)B * qd || k.rem < (int64_t)B * kv || v.rem < (int64_t)B * kv ||
        qkv.rem < qkv_need)
        return rt_rl_err(code, err, sz, "ERR_INVALID_ARG", "RL_PACK_QKV dtype/size/aliasing mismatch");
    uint64_t work = (uint64_t)qkv_need;
    uint64_t gx64 = (work + 255ULL) / 256ULL;
    if (gx64 > 0x7fffffffULL) return rt_rl_err(code, err, sz, "ERR_INVALID_ARG", "RL_PACK_QKV grid overflow");
    unsigned gx = (unsigned)gx64;
    CUdeviceptr p0 = q.ptr, p1 = k.ptr, p2 = v.ptr, p3 = qkv.ptr;
    void *params[] = {&p0, &p1, &p2, &p3, &B, &qd, &kv};
    return rt_rl_launch(st, cx, RL_FN_PACK_QKV, gx, 256u, params, code, err, sz);
}

static int rt_rl_dispatch_tp_lp_part(RtState *st, RtRlCtx *cx, char **a, int na, char *code, char *err, size_t sz) {
    if (na != 8) return rt_rl_err(code, err, sz, "ERR_PARSE", "RL_TP_LOGPROB_PART expects 8 args");
    RtRlArg lg, tg, olse, otgt;
    int N = 0, V = 0, v0 = 0;
    int64_t ign64 = -100;
    if (!rt_rl_parse_arg(st, a[0], &lg, code, err, sz) || !rt_rl_parse_arg(st, a[1], &tg, code, err, sz) ||
        !rt_rl_parse_arg(st, a[2], &olse, code, err, sz) || !rt_rl_parse_arg(st, a[3], &otgt, code, err, sz)) return -1;
    if (!rt_parse_int(a[4], &N) || !rt_parse_int(a[5], &V) || !rt_parse_int(a[6], &v0) ||
        !rt_parse_i64(a[7], &ign64) || N <= 0 || V <= 0 || v0 < 0 ||
        N > INT32_MAX - 65535 || V > INT32_MAX - 1024 || (int64_t)v0 + (int64_t)V > INT32_MAX ||
        ign64 < INT32_MIN || ign64 > INT32_MAX)
        return rt_rl_err(code, err, sz, "ERR_PARSE", "RL_TP_LOGPROB_PART bad N/V/v0/ignore");
    int64_t nv = (int64_t)N * (int64_t)V;
    if (!lg.present || !tg.present || !olse.present || !otgt.present ||
        (lg.dt != DT_BF16 && lg.dt != DT_F32) || tg.dt != DT_I32 || olse.dt != DT_F32 || otgt.dt != DT_F32 ||
        lg.rem < nv || tg.rem < N || olse.rem < N || otgt.rem < N ||
        rt_rl_overlap(&olse, N, &otgt, N) || rt_rl_overlap(&olse, N, &lg, nv) || rt_rl_overlap(&olse, N, &tg, N) ||
        rt_rl_overlap(&otgt, N, &lg, nv) || rt_rl_overlap(&otgt, N, &tg, N))
        return rt_rl_err(code, err, sz, "ERR_INVALID_ARG", "RL_TP_LOGPROB_PART dtype/size/aliasing mismatch");
    int ign = (int)ign64, is_bf16 = lg.dt == DT_BF16 ? 1 : 0;
    CUdeviceptr p0 = lg.ptr, p1 = tg.ptr, p2 = olse.ptr, p3 = otgt.ptr;
    void *params[] = {&p0, &p1, &p2, &p3, &N, &V, &v0, &ign, &is_bf16};
    unsigned gx = (unsigned)(N < 65535 ? N : 65535);
    return rt_rl_launch(st, cx, RL_FN_TP_LP_PART, gx, 256u, params, code, err, sz);
}

static int rt_rl_dispatch_tp_lp_fin(RtState *st, RtRlCtx *cx, char **a, int na, char *code, char *err, size_t sz) {
    if (na != 10) return rt_rl_err(code, err, sz, "ERR_PARSE", "RL_TP_LOGPROB_FINISH expects 10 args");
    RtRlArg llse, gmax, gse, gtgt, tg, olse, olp;
    int mode = -1, N = 0;
    int64_t ign64 = -100;
    if (!rt_parse_int(a[0], &mode) || (mode != 0 && mode != 1) ||
        !rt_rl_parse_arg(st, a[1], &llse, code, err, sz) || !rt_rl_parse_arg(st, a[2], &gmax, code, err, sz) ||
        !rt_rl_parse_arg(st, a[3], &gse, code, err, sz) || !rt_rl_parse_arg(st, a[4], &gtgt, code, err, sz) ||
        !rt_rl_parse_arg(st, a[5], &tg, code, err, sz) || !rt_rl_parse_arg(st, a[6], &olse, code, err, sz) ||
        !rt_rl_parse_arg(st, a[7], &olp, code, err, sz) ||
        !rt_parse_int(a[8], &N) || !rt_parse_i64(a[9], &ign64) || N <= 0 || N > INT32_MAX - 256 ||
        ign64 < INT32_MIN || ign64 > INT32_MAX)
        return rt_rl_err(code, err, sz, "ERR_PARSE", "RL_TP_LOGPROB_FINISH bad args");
    if (mode == 0) {
        if (!llse.present || !gmax.present || !gse.present ||
            llse.dt != DT_F32 || gmax.dt != DT_F32 || gse.dt != DT_F32 ||
            llse.rem < N || gmax.rem < N || gse.rem < N ||
            rt_rl_overlap(&gse, N, &llse, N) || rt_rl_overlap(&gse, N, &gmax, N))
            return rt_rl_err(code, err, sz, "ERR_INVALID_ARG", "RL_TP_LOGPROB_FINISH mode 0 mismatch");
    } else {
        if (!gmax.present || !gse.present || !gtgt.present || !tg.present || !olse.present || !olp.present ||
            gmax.dt != DT_F32 || gse.dt != DT_F32 || gtgt.dt != DT_F32 || tg.dt != DT_I32 ||
            olse.dt != DT_F32 || olp.dt != DT_F32 ||
            gmax.rem < N || gse.rem < N || gtgt.rem < N || tg.rem < N || olse.rem < N || olp.rem < N ||
            rt_rl_overlap(&olse, N, &olp, N) || rt_rl_overlap(&olse, N, &gmax, N) || rt_rl_overlap(&olse, N, &gse, N) ||
            rt_rl_overlap(&olse, N, &gtgt, N) || rt_rl_overlap(&olse, N, &tg, N) ||
            rt_rl_overlap(&olp, N, &gmax, N) || rt_rl_overlap(&olp, N, &gse, N) ||
            rt_rl_overlap(&olp, N, &gtgt, N) || rt_rl_overlap(&olp, N, &tg, N))
            return rt_rl_err(code, err, sz, "ERR_INVALID_ARG", "RL_TP_LOGPROB_FINISH mode 1 mismatch");
    }
    int ign = (int)ign64;
    CUdeviceptr p0 = llse.present ? llse.ptr : 0, p1 = gmax.ptr, p2 = gse.ptr;
    CUdeviceptr p3 = gtgt.present ? gtgt.ptr : 0, p4 = tg.present ? tg.ptr : 0;
    CUdeviceptr p5 = olse.present ? olse.ptr : 0, p6 = olp.present ? olp.ptr : 0;
    void *params[] = {&mode, &p0, &p1, &p2, &p3, &p4, &p5, &p6, &N, &ign};
    unsigned gx = (unsigned)(((uint64_t)(uint32_t)N + 255ULL) / 256ULL);
    return rt_rl_launch(st, cx, RL_FN_TP_LP_FIN, gx, 256u, params, code, err, sz);
}

static int rt_rl_dispatch_tp_grpo_w(RtState *st, RtRlCtx *cx, char **a, int na, char *code, char *err, size_t sz) {
    if (na != 12) return rt_rl_err(code, err, sz, "ERR_PARSE", "RL_TP_GRPO_WEIGHTS expects 12 args");
    RtRlArg lpt, lpo, lpr, adv, tg, wt, met;
    int N = 0;
    int64_t ign64 = -100;
    float ceps = 0.2f, bkl = 0.04f, inv_nv = 1.0f;
    if (!rt_rl_parse_arg(st, a[0], &lpt, code, err, sz) || !rt_rl_parse_arg(st, a[1], &lpo, code, err, sz) ||
        !rt_rl_parse_arg(st, a[2], &lpr, code, err, sz) || !rt_rl_parse_arg(st, a[3], &adv, code, err, sz) ||
        !rt_rl_parse_arg(st, a[4], &tg, code, err, sz) || !rt_rl_parse_arg(st, a[5], &wt, code, err, sz) ||
        !rt_rl_parse_arg(st, a[6], &met, code, err, sz)) return -1;
    if (!rt_parse_int(a[7], &N) || !rt_parse_i64(a[8], &ign64) ||
        !rt_rl_f32(a[9], &ceps) || !rt_rl_f32(a[10], &bkl) || !rt_rl_f32(a[11], &inv_nv) ||
        N <= 0 || N > INT32_MAX - 256 || ceps < 0.0f || bkl < 0.0f || inv_nv < 0.0f ||
        ign64 < INT32_MIN || ign64 > INT32_MAX)
        return rt_rl_err(code, err, sz, "ERR_PARSE", "RL_TP_GRPO_WEIGHTS bad scalar args");
    if (!lpt.present || !lpr.present || !adv.present || !tg.present || !wt.present || !met.present ||
        lpt.dt != DT_F32 || lpr.dt != DT_F32 || adv.dt != DT_F32 || tg.dt != DT_I32 ||
        wt.dt != DT_F32 || met.dt != DT_F32 ||
        lpt.rem < N || lpr.rem < N || adv.rem < N || tg.rem < N || wt.rem < N || met.rem < 4 ||
        (lpo.present && (lpo.dt != DT_F32 || lpo.rem < N)) ||
        rt_rl_overlap(&wt, N, &met, 4) || rt_rl_overlap(&wt, N, &lpt, N) || rt_rl_overlap(&wt, N, &lpo, N) ||
        rt_rl_overlap(&wt, N, &lpr, N) || rt_rl_overlap(&wt, N, &adv, N) || rt_rl_overlap(&wt, N, &tg, N) ||
        rt_rl_overlap(&met, 4, &lpt, N) || rt_rl_overlap(&met, 4, &lpo, N) || rt_rl_overlap(&met, 4, &lpr, N) ||
        rt_rl_overlap(&met, 4, &adv, N) || rt_rl_overlap(&met, 4, &tg, N))
        return rt_rl_err(code, err, sz, "ERR_INVALID_ARG", "RL_TP_GRPO_WEIGHTS dtype/size/aliasing mismatch");
    int ign = (int)ign64;
    CUdeviceptr p0 = lpt.ptr, p1 = lpo.present ? lpo.ptr : 0, p2 = lpr.ptr, p3 = adv.ptr;
    CUdeviceptr p4 = tg.ptr, p5 = wt.ptr, p6 = met.ptr;
    void *params[] = {&p0, &p1, &p2, &p3, &p4, &p5, &p6, &N, &ign, &ceps, &bkl, &inv_nv};
    unsigned gx = (unsigned)(((uint64_t)(uint32_t)N + 255ULL) / 256ULL);
    return rt_rl_launch(st, cx, RL_FN_TP_GRPO_W, gx, 256u, params, code, err, sz);
}

static int rt_rl_dispatch_tp_sm_bwd(RtState *st, RtRlCtx *cx, char **a, int na, char *code, char *err, size_t sz) {
    if (na != 9) return rt_rl_err(code, err, sz, "ERR_PARSE", "RL_TP_SOFTMAX_BWD expects 9 args");
    RtRlArg lg, tg, glse, wt, dl;
    int N = 0, V = 0, v0 = 0;
    int64_t ign64 = -100;
    if (!rt_rl_parse_arg(st, a[0], &lg, code, err, sz) || !rt_rl_parse_arg(st, a[1], &tg, code, err, sz) ||
        !rt_rl_parse_arg(st, a[2], &glse, code, err, sz) || !rt_rl_parse_arg(st, a[3], &wt, code, err, sz) ||
        !rt_rl_parse_arg(st, a[4], &dl, code, err, sz)) return -1;
    if (!rt_parse_int(a[5], &N) || !rt_parse_int(a[6], &V) || !rt_parse_int(a[7], &v0) ||
        !rt_parse_i64(a[8], &ign64) || N <= 0 || V <= 0 || v0 < 0 ||
        N > INT32_MAX - 65535 || V > INT32_MAX - 1024 || (int64_t)v0 + (int64_t)V > INT32_MAX ||
        ign64 < INT32_MIN || ign64 > INT32_MAX)
        return rt_rl_err(code, err, sz, "ERR_PARSE", "RL_TP_SOFTMAX_BWD bad N/V/v0/ignore");
    int64_t nv = (int64_t)N * (int64_t)V;
    if (!lg.present || !tg.present || !glse.present || !wt.present || !dl.present ||
        (lg.dt != DT_BF16 && lg.dt != DT_F32) || dl.dt != lg.dt || tg.dt != DT_I32 ||
        glse.dt != DT_F32 || wt.dt != DT_F32 ||
        lg.rem < nv || dl.rem < nv || tg.rem < N || glse.rem < N || wt.rem < N ||
        (dl.ptr != lg.ptr && rt_rl_overlap(&dl, nv, &lg, nv)) ||
        rt_rl_overlap(&dl, nv, &tg, N) || rt_rl_overlap(&dl, nv, &glse, N) || rt_rl_overlap(&dl, nv, &wt, N))
        return rt_rl_err(code, err, sz, "ERR_INVALID_ARG", "RL_TP_SOFTMAX_BWD dtype/size/aliasing mismatch");
    int ign = (int)ign64, is_bf16 = lg.dt == DT_BF16 ? 1 : 0;
    CUdeviceptr p0 = lg.ptr, p1 = tg.ptr, p2 = glse.ptr, p3 = wt.ptr, p4 = dl.ptr;
    void *params[] = {&p0, &p1, &p2, &p3, &p4, &N, &V, &v0, &ign, &is_bf16};
    unsigned gx = (unsigned)(N < 65535 ? N : 65535);
    return rt_rl_launch(st, cx, RL_FN_TP_SM_BWD, gx, 256u, params, code, err, sz);
}

static int rt_rl_dispatch_tp_dpo_w(RtState *st, RtRlCtx *cx, char **a, int na, char *code, char *err, size_t sz) {
    if (na != 9) return rt_rl_err(code, err, sz, "ERR_PARSE", "RL_TP_DPO_WEIGHTS expects 9 args");
    RtRlArg lpt, lpr, tg, wt, met;
    int np = 0, seq = 0;
    int64_t ign64 = -100;
    float beta = 0.1f;
    if (!rt_rl_parse_arg(st, a[0], &lpt, code, err, sz) || !rt_rl_parse_arg(st, a[1], &lpr, code, err, sz) ||
        !rt_rl_parse_arg(st, a[2], &tg, code, err, sz) || !rt_rl_parse_arg(st, a[3], &wt, code, err, sz) ||
        !rt_rl_parse_arg(st, a[4], &met, code, err, sz)) return -1;
    if (!rt_parse_int(a[5], &np) || !rt_parse_int(a[6], &seq) || !rt_parse_i64(a[7], &ign64) ||
        !rt_rl_f32(a[8], &beta) || np <= 0 || np > 65535 || seq <= 0 || seq > (1 << 20) ||
        beta < 0.0f || ign64 < INT32_MIN || ign64 > INT32_MAX)
        return rt_rl_err(code, err, sz, "ERR_PARSE", "RL_TP_DPO_WEIGHTS bad scalar args");
    int64_t m = 2LL * (int64_t)np * (int64_t)seq;
    if (!lpt.present || !lpr.present || !tg.present || !wt.present || !met.present ||
        lpt.dt != DT_F32 || lpr.dt != DT_F32 || tg.dt != DT_I32 || wt.dt != DT_F32 || met.dt != DT_F32 ||
        lpt.rem < m || lpr.rem < m || tg.rem < m || wt.rem < m || met.rem < 3 ||
        rt_rl_overlap(&wt, m, &met, 3) || rt_rl_overlap(&wt, m, &lpt, m) || rt_rl_overlap(&wt, m, &lpr, m) ||
        rt_rl_overlap(&wt, m, &tg, m) || rt_rl_overlap(&met, 3, &lpt, m) || rt_rl_overlap(&met, 3, &lpr, m) ||
        rt_rl_overlap(&met, 3, &tg, m))
        return rt_rl_err(code, err, sz, "ERR_INVALID_ARG", "RL_TP_DPO_WEIGHTS dtype/size/aliasing mismatch");
    int ign = (int)ign64;
    CUdeviceptr p0 = lpt.ptr, p1 = lpr.ptr, p2 = tg.ptr, p3 = wt.ptr, p4 = met.ptr;
    void *params[] = {&p0, &p1, &p2, &p3, &p4, &np, &seq, &ign, &beta};
    return rt_rl_launch(st, cx, RL_FN_TP_DPO_W, (unsigned)np, 256u, params, code, err, sz);
}

static int rt_rl_dispatch_rec_toks(RtState *st, RtRlCtx *cx, char **a, int na, char *code, char *err, size_t sz) {
    if (na != 8) return rt_rl_err(code, err, sz, "ERR_PARSE", "RL_RECORD_TOKS expects 8 args");
    RtRlArg tk, gi, pos, bpos;
    int col_off = 0, b_gen = 0, hb = 0, msteps = 0;
    if (!rt_rl_parse_arg(st, a[0], &tk, code, err, sz) || !rt_rl_parse_arg(st, a[1], &gi, code, err, sz) ||
        !rt_rl_parse_arg(st, a[2], &pos, code, err, sz) || !rt_rl_parse_arg(st, a[3], &bpos, code, err, sz)) return -1;
    if (!rt_parse_int(a[4], &col_off) || !rt_parse_int(a[5], &b_gen) || !rt_parse_int(a[6], &hb) ||
        !rt_parse_int(a[7], &msteps) || col_off < 0 || hb <= 0 || hb > INT32_MAX - 64 || b_gen <= 0 || msteps <= 0 ||
        (int64_t)col_off + (int64_t)hb > (int64_t)b_gen || msteps > (1 << 20))
        return rt_rl_err(code, err, sz, "ERR_PARSE", "RL_RECORD_TOKS bad scalar args");
    int64_t gtot = (int64_t)msteps * (int64_t)b_gen;
    if (!tk.present || !gi.present || !pos.present || !bpos.present ||
        tk.dt != DT_I32 || gi.dt != DT_I32 || pos.dt != DT_I32 || bpos.dt != DT_I32 ||
        tk.rem < hb || gi.rem < gtot || pos.rem < 1 || bpos.rem < 1 ||
        rt_rl_overlap(&gi, gtot, &tk, hb) || rt_rl_overlap(&gi, gtot, &pos, 1) || rt_rl_overlap(&gi, gtot, &bpos, 1))
        return rt_rl_err(code, err, sz, "ERR_INVALID_ARG", "RL_RECORD_TOKS dtype/size/aliasing mismatch");
    CUdeviceptr p0 = tk.ptr, p1 = gi.ptr, p2 = pos.ptr, p3 = bpos.ptr;
    void *params[] = {&p0, &p1, &p2, &p3, &col_off, &b_gen, &hb, &msteps};
    unsigned gx = (unsigned)(((uint64_t)(uint32_t)hb + 63ULL) / 64ULL);
    return rt_rl_launch(st, cx, RL_FN_REC_TOKS, gx, 64u, params, code, err, sz);
}

static int rt_rl_dispatch_lora_a(RtState *st, RtRlCtx *cx, char **a, int na, char *code, char *err, size_t sz) {
    if (na != 6) return rt_rl_err(code, err, sz, "ERR_PARSE", "RL_LORA_A_BF16 expects x a16 h16 M R K");
    RtRlArg x, a16, h16;
    int M = 0, R = 0, K = 0;
    if (!rt_rl_parse_arg(st, a[0], &x, code, err, sz) || !rt_rl_parse_arg(st, a[1], &a16, code, err, sz) ||
        !rt_rl_parse_arg(st, a[2], &h16, code, err, sz)) return -1;
    if (!rt_parse_int(a[3], &M) || !rt_parse_int(a[4], &R) || !rt_parse_int(a[5], &K) ||
        M < 1 || M > 32 || R < 1 || R > 32 || K < 8 || (K & 7) || K > (1 << 20))
        return rt_rl_err(code, err, sz, "ERR_PARSE", "RL_LORA_A_BF16 bad M/R/K");
    int64_t nx = (int64_t)M * (int64_t)K, na16 = (int64_t)R * (int64_t)K, nh = (int64_t)M * (int64_t)R;
    if (!x.present || !a16.present || !h16.present || x.dt != DT_BF16 || a16.dt != DT_BF16 || h16.dt != DT_BF16 ||
        x.rem < nx || a16.rem < na16 || h16.rem < nh || ((uint64_t)x.ptr & 15ULL) || ((uint64_t)a16.ptr & 15ULL) ||
        rt_rl_overlap(&h16, nh, &x, nx) || rt_rl_overlap(&h16, nh, &a16, na16))
        return rt_rl_err(code, err, sz, "ERR_INVALID_ARG", "RL_LORA_A_BF16 dtype/size/align/aliasing mismatch");
    CUdeviceptr p0 = x.ptr, p1 = a16.ptr, p2 = h16.ptr;
    void *params[] = {&p0, &p1, &p2, &M, &R, &K};
    return rt_rl_launch2(st, cx, RL_FN_LORA_A, (unsigned)R, (unsigned)M, 256u, params, code, err, sz);
}

static int rt_rl_dispatch_lora_b(RtState *st, RtRlCtx *cx, char **a, int na, char *code, char *err, size_t sz) {
    if (na != 7) return rt_rl_err(code, err, sz, "ERR_PARSE", "RL_LORA_B_ADD_BF16 expects h16 b16 y M N R scale");
    RtRlArg h16, b16, y;
    int M = 0, N = 0, R = 0;
    float scale = 1.0f;
    if (!rt_rl_parse_arg(st, a[0], &h16, code, err, sz) || !rt_rl_parse_arg(st, a[1], &b16, code, err, sz) ||
        !rt_rl_parse_arg(st, a[2], &y, code, err, sz)) return -1;
    if (!rt_parse_int(a[3], &M) || !rt_parse_int(a[4], &N) || !rt_parse_int(a[5], &R) || !rt_rl_f32(a[6], &scale) ||
        M < 1 || M > 32 || R < 1 || R > 32 || N < 1 || N > (1 << 20))
        return rt_rl_err(code, err, sz, "ERR_PARSE", "RL_LORA_B_ADD_BF16 bad M/N/R/scale");
    int64_t nh = (int64_t)M * (int64_t)R, nb = (int64_t)N * (int64_t)R, ny = (int64_t)M * (int64_t)N;
    if (!h16.present || !b16.present || !y.present || h16.dt != DT_BF16 || b16.dt != DT_BF16 || y.dt != DT_BF16 ||
        h16.rem < nh || b16.rem < nb || y.rem < ny ||
        rt_rl_overlap(&y, ny, &h16, nh) || rt_rl_overlap(&y, ny, &b16, nb))
        return rt_rl_err(code, err, sz, "ERR_INVALID_ARG", "RL_LORA_B_ADD_BF16 dtype/size/aliasing mismatch");
    CUdeviceptr p0 = h16.ptr, p1 = b16.ptr, p2 = y.ptr;
    void *params[] = {&p0, &p1, &p2, &M, &N, &R, &scale};
    return rt_rl_launch(st, cx, RL_FN_LORA_B, (unsigned)((N + 127) / 128), 128u, params, code, err, sz);
}

static int rt_cuda_rl_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                   char *code, char *err, size_t sz) {
    if (strncmp(verb, "RL_", 3) != 0) return 0;
    int arch = 0;
    if (!st->is_cuda || !st->cu.loaded || st->cu.is_mock ||
        strncmp(st->sm_arch, "sm_", 3) != 0 || !rt_parse_int(st->sm_arch + 3, &arch) || arch < 80)
        return rt_rl_err(code, err, sz, "ERR_UNSUPPORTED", "RL kernels require CUDA sm_80 or newer");
    RtRlCtx *cx = rt_rl_ensure(st, code, err, sz);
    if (!cx) return -1;
    if (strcmp(verb, "RL_WARMUP") == 0) return ntoks == 3 ? 1 : rt_rl_err(code, err, sz, "ERR_PARSE", "RL_WARMUP takes 0 args");
    if (strcmp(verb, "RL_LOGPROB_FWD") == 0) return rt_rl_dispatch_logprob(st, cx, toks + 3, ntoks - 3, code, err, sz);
    if (strcmp(verb, "RL_WEIGHTED_XENT_BWD") == 0) return rt_rl_dispatch_wxent(st, cx, toks + 3, ntoks - 3, code, err, sz);
    if (strcmp(verb, "RL_GRPO_FWD_BWD") == 0) return rt_rl_dispatch_grpo(st, cx, toks + 3, ntoks - 3, code, err, sz);
    if (strcmp(verb, "RL_W4_DECODE_GEMM") == 0) return rt_rl_dispatch_w4dec(st, cx, toks + 3, ntoks - 3, code, err, sz);
    if (strcmp(verb, "RL_KV_BROADCAST") == 0) return rt_rl_dispatch_kv_bcast(st, cx, toks + 3, ntoks - 3, code, err, sz);
    if (strcmp(verb, "RL_PACK_QKV") == 0) return rt_rl_dispatch_pack_qkv(st, cx, toks + 3, ntoks - 3, code, err, sz);
    if (strcmp(verb, "RL_TP_LOGPROB_PART") == 0) return rt_rl_dispatch_tp_lp_part(st, cx, toks + 3, ntoks - 3, code, err, sz);
    if (strcmp(verb, "RL_TP_LOGPROB_FINISH") == 0) return rt_rl_dispatch_tp_lp_fin(st, cx, toks + 3, ntoks - 3, code, err, sz);
    if (strcmp(verb, "RL_TP_GRPO_WEIGHTS") == 0) return rt_rl_dispatch_tp_grpo_w(st, cx, toks + 3, ntoks - 3, code, err, sz);
    if (strcmp(verb, "RL_TP_SOFTMAX_BWD") == 0) return rt_rl_dispatch_tp_sm_bwd(st, cx, toks + 3, ntoks - 3, code, err, sz);
    if (strcmp(verb, "RL_TP_DPO_WEIGHTS") == 0) return rt_rl_dispatch_tp_dpo_w(st, cx, toks + 3, ntoks - 3, code, err, sz);
    if (strcmp(verb, "RL_RECORD_TOKS") == 0) return rt_rl_dispatch_rec_toks(st, cx, toks + 3, ntoks - 3, code, err, sz);
    if (strcmp(verb, "RL_LORA_A_BF16") == 0) return rt_rl_dispatch_lora_a(st, cx, toks + 3, ntoks - 3, code, err, sz);
    if (strcmp(verb, "RL_LORA_B_ADD_BF16") == 0) return rt_rl_dispatch_lora_b(st, cx, toks + 3, ntoks - 3, code, err, sz);
    return rt_rl_err(code, err, sz, "ERR_PARSE", "unknown RL verb");
}

#endif /* ALIEN_ML_RT_CUDA_RL_H */
