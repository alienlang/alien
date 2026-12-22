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
 * Pure-Alien PTX overlay (rt_cuda_recsys_quant_ptx.h) is emitted at build time by
 * ext/ml/kernels/emit_ml_ptx.aln from ext/ml/kernels/emit_recsys_quant*.aln
 * (PTX 7.0, sm_80+; 0 .local, 0 spills, 0 bytes stack frame on sm_80..sm_103a).
 * ------------------------------------------------------------------------- */

#include "rt_common.h"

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
    "rq_bias_act_quant_s8",
    "rq_bias_act_bf16",
    "rq_tbe_fp8_fwd_bf16",
    "rq_rmsnorm_quant_bf16",
    "rq_wukong_fm_bf16",
    "rq_hstu_attn_bf16",
    "rq_act_bwd_bf16",
    "rq_bce_kl_grad",
    "rq_mse_grad_bf16",
};

typedef struct {
    CUmodule mod;
    CUfunction fn[RT_RQ_FN_COUNT];
} RtRqState;

#define RT_RQ_ERR(code, fmt, ...) \
    do { strcpy(errcode, (code)); snprintf(errbuf, errsz, fmt, ##__VA_ARGS__); } while (0)

static void rt_cuda_rq_teardown(void *vst) {
    RtState *st = (RtState *)vst;
    if (!st || !st->cu.rq_state) return;
    RtRqState *rq = (RtRqState *)st->cu.rq_state;
    bool cap_blocked = st->cu.is_capturing || st->cu.capture_stuck;
    if (st->is_cuda && st->cu.loaded && !st->cu.is_mock && !st->poisoned && !cap_blocked &&
        rq->mod && st->cu.cuModuleUnload) {
        (void)st->cu.cuModuleUnload(rq->mod);
    } else if (cap_blocked && rq->mod) {
        (void)rt_cublas_defer_stuck_handle((void *)rq->mod);
    }
    free(rq);
    st->cu.rq_state = NULL;
    st->cu.rq_teardown = NULL;
}

static bool rt_rq_supported(RtState *st) {
    if (!st || !st->is_cuda || !st->cu.loaded || st->cu.is_mock) return false;
    int major = 0;
    if (st->cu.cuDeviceGetAttribute &&
        st->cu.cuDeviceGetAttribute(&major, 75, st->cu.dev) == CUDA_SUCCESS) {
        return major >= 8;
    }
    return false;
}

static RtRqState *rt_rq_ensure(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.rq_state) return (RtRqState *)st->cu.rq_state;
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
    if (!rq) { RT_RQ_ERR("ERR_OOM", "out of host memory for recsys quant state"); return NULL; }
    CUresult r = st->cu.cuModuleLoadDataEx(&rq->mod, RT_RQ_PTX, 0, NULL, NULL);
    if (r != CUDA_SUCCESS) {
        free(rq);
        RT_RQ_ERR("ERR_CUDA", "RT_RQ_PTX module load failed: %d", (int)r);
        return NULL;
    }
    for (int i = 0; i < RT_RQ_FN_COUNT; ++i) {
        r = st->cu.cuModuleGetFunction(&rq->fn[i], rq->mod, RT_RQ_FN_NAMES[i]);
        if (r != CUDA_SUCCESS) {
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

static void rt_cuda_rq_prepare_capture(RtState *st) {
    if (!rt_rq_supported(st) || st->cu.is_capturing) return;
    char ec[64] = {0}, eb[128] = {0};
    (void)rt_rq_ensure(st, ec, eb, sizeof(eb));
}

static bool rt_rq_mul_u64(uint64_t a, uint64_t b, uint64_t *out) {
    return !__builtin_mul_overflow(a, b, out);
}

static bool rt_rq_slot(RtState *st, const char *tok, bool optional, RtSlot **out) {
    uint64_t h = 0;
    if (!rt_parse_u64(tok, &h)) return false;
    if (h == 0) {
        if (!optional) return false;
        *out = NULL;
        return true;
    }
    RtSlot *s = rt_lookup_handle(st, h);
    if (!s || !s->is_cuda || !s->in_use) return false;
    *out = s;
    return true;
}

static bool rt_rq_fits(const RtSlot *s, RtDtype dt, uint64_t elems, uint64_t align) {
    /* Compare unsigned: a product in [2^63, 2^64) must never wrap negative and pass as "fits". */
    if (!s || s->dtype != dt || s->numel < 0 || (uint64_t)s->numel < elems) return false;
    if (align > 1u && ((uint64_t)s->dev_ptr % align) != 0u) return false;
    return true;
}

static bool rt_rq_overlap(const RtSlot *a, const RtSlot *b) {
    if (!a || !b || a->dev_ptr == 0 || b->dev_ptr == 0) return false;
    uint64_t a0 = (uint64_t)a->dev_ptr, a1 = a0 + (uint64_t)a->nbytes;
    uint64_t b0 = (uint64_t)b->dev_ptr, b1 = b0 + (uint64_t)b->nbytes;
    return (a0 < b1) && (b0 < a1);
}

static bool rt_rq_parse_f32(const char *s, float *out) {
    if (!s || !s[0]) return false;
    char *end = NULL;
    double v = strtod(s, &end);
    if (!end || *end != '\0' || !isfinite(v)) return false;
    *out = (float)v;
    return true;
}

static int rt_rq_launch(RtState *st, RtRqState *rq, int fn_id,
                        unsigned gx, unsigned gy, unsigned bx, void **params,
                        char *errcode, char *errbuf, size_t errsz) {
    if (gx == 0u || gx > 0x7fffffffu || gy == 0u || gy > 65535u) {
        RT_RQ_ERR("ERR_INVALID_ARG", "RQ kernel %s grid (%u,%u) out of bounds", RT_RQ_FN_NAMES[fn_id], gx, gy);
        return -1;
    }
    CUresult r = st->cu.cuLaunchKernel(rq->fn[fn_id], gx, gy, 1u, bx, 1u, 1u, 0u,
                                       st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) {
        RT_RQ_ERR("ERR_CUDA", "RQ kernel %s launch failed: %d", RT_RQ_FN_NAMES[fn_id], (int)r);
        return -1;
    }
    st->cuda_launches++;
    return 1;
}

/* RQ_BIAS_ACT_QUANT_S8 x bias|0 res|0 inv_s|0 y_bf16|0 x_q x_scale M K act */
static int rt_rq_bias_act_quant_s8(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *sx = NULL, *sb = NULL, *sr = NULL, *sinv = NULL, *sy = NULL, *sq = NULL, *ss = NULL;
    int M = 0, K = 0, act = 0;
    uint64_t mk = 0;
    if (!rt_rq_slot(st, a[0], false, &sx) || !rt_rq_slot(st, a[1], true, &sb) ||
        !rt_rq_slot(st, a[2], true, &sr) || !rt_rq_slot(st, a[3], true, &sinv) ||
        !rt_rq_slot(st, a[4], true, &sy) || !rt_rq_slot(st, a[5], false, &sq) ||
        !rt_rq_slot(st, a[6], false, &ss) ||
        !rt_parse_int(a[7], &M) || !rt_parse_int(a[8], &K) || !rt_parse_int(a[9], &act) ||
        M < 1 || K < 1 || act < 0 || act > 2 ||
        !rt_rq_mul_u64((uint64_t)M, (uint64_t)K, &mk)) {
        RT_RQ_ERR("ERR_INVALID_ARG", "RQ_BIAS_ACT_QUANT_S8: invalid args");
        return -1;
    }
    uint32_t bias_f32 = 0u;
    if (sb) {
        if (sb->dtype == DT_F32) bias_f32 = 1u;
        else if (sb->dtype != DT_BF16) {
            RT_RQ_ERR("ERR_INVALID_ARG", "RQ_BIAS_ACT_QUANT_S8: bias must be bf16 or f32");
            return -1;
        }
    }
    uint64_t al = ((K & 7) == 0 && K <= 2048) ? 16u : 2u;
    if (!rt_rq_fits(sx, DT_BF16, mk, al) ||
        (sb && !rt_rq_fits(sb, sb->dtype, (uint64_t)K, bias_f32 ? 4u : al)) ||
        (sr && !rt_rq_fits(sr, DT_BF16, mk, al)) ||
        (sinv && !rt_rq_fits(sinv, DT_F32, (uint64_t)K, ((K & 7) == 0 && K <= 2048) ? 16u : 4u)) ||
        (sy && !rt_rq_fits(sy, DT_BF16, mk, al)) ||
        !rt_rq_fits(sq, DT_U8, mk, ((K & 7) == 0 && K <= 2048) ? 8u : 1u) ||
        !rt_rq_fits(ss, DT_F32, (uint64_t)M, 4u)) {
        RT_RQ_ERR("ERR_INVALID_ARG", "RQ_BIAS_ACT_QUANT_S8: dtype, size, or alignment mismatch");
        return -1;
    }
    if (rt_rq_overlap(sq, sx) || rt_rq_overlap(sq, ss) || rt_rq_overlap(ss, sx) ||
        (sb && (rt_rq_overlap(sq, sb) || rt_rq_overlap(ss, sb))) ||
        (sr && (rt_rq_overlap(sq, sr) || rt_rq_overlap(ss, sr))) ||
        (sinv && (rt_rq_overlap(sq, sinv) || rt_rq_overlap(ss, sinv))) ||
        (sy && (rt_rq_overlap(sy, sq) || rt_rq_overlap(sy, ss) || (sy != sx && rt_rq_overlap(sy, sx)) ||
                (sb && rt_rq_overlap(sy, sb)) || (sr && rt_rq_overlap(sy, sr)) ||
                (sinv && rt_rq_overlap(sy, sinv))))) {
        RT_RQ_ERR("ERR_INVALID_ARG", "RQ_BIAS_ACT_QUANT_S8: invalid output aliasing");
        return -1;
    }
    uint64_t hs[7] = {0};
    for (int i = 0; i < 7; ++i) (void)rt_parse_u64(a[i], &hs[i]);
    if (!rt_cuda_flash_capture_slots(st, hs, 7, errcode, errbuf, errsz)) return -1;
    RtRqState *rq = rt_rq_ensure(st, errcode, errbuf, errsz);
    if (!rq) return -1;
    CUdeviceptr px = sx->dev_ptr, pb = sb ? sb->dev_ptr : 0, pr = sr ? sr->dev_ptr : 0;
    CUdeviceptr pi = sinv ? sinv->dev_ptr : 0, py = sy ? sy->dev_ptr : 0;
    CUdeviceptr pq = sq->dev_ptr, ps = ss->dev_ptr;
    uint32_t uM = (uint32_t)M, uK = (uint32_t)K, uAct = (uint32_t)act;
    void *params[] = {&px, &pb, &pr, &pi, &py, &pq, &ps, &uM, &uK, &uAct, &bias_f32};
    return rt_rq_launch(st, rq, RT_RQ_FN_BIAS_ACT_QUANT_S8, (unsigned)uM, 1u, 256u, params, errcode, errbuf, errsz);
}

/* RQ_BIAS_ACT_BF16 x bias|0 res|0 out M K act */
static int rt_rq_bias_act_bf16(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *sx = NULL, *sb = NULL, *sr = NULL, *so = NULL;
    int M = 0, K = 0, act = 0;
    uint64_t mk = 0;
    if (!rt_rq_slot(st, a[0], false, &sx) || !rt_rq_slot(st, a[1], true, &sb) ||
        !rt_rq_slot(st, a[2], true, &sr) || !rt_rq_slot(st, a[3], false, &so) ||
        !rt_parse_int(a[4], &M) || !rt_parse_int(a[5], &K) || !rt_parse_int(a[6], &act) ||
        M < 1 || K < 1 || act < 0 || act > 2 ||
        !rt_rq_mul_u64((uint64_t)M, (uint64_t)K, &mk)) {
        RT_RQ_ERR("ERR_INVALID_ARG", "RQ_BIAS_ACT_BF16: invalid args");
        return -1;
    }
    if (so->dtype != DT_BF16 && so->dtype != DT_F32) {
        RT_RQ_ERR("ERR_INVALID_ARG", "RQ_BIAS_ACT_BF16: out must be bf16 or f32");
        return -1;
    }
    uint32_t out_f32 = (so->dtype == DT_F32) ? 1u : 0u;
    uint32_t bias_f32 = 0u;
    if (sb) {
        if (sb->dtype == DT_F32) bias_f32 = 1u;
        else if (sb->dtype != DT_BF16) {
            RT_RQ_ERR("ERR_INVALID_ARG", "RQ_BIAS_ACT_BF16: bias must be bf16 or f32");
            return -1;
        }
    }
    uint64_t al = (!out_f32 && (K & 7) == 0 && K <= 2048) ? 16u : 2u;
    if (!rt_rq_fits(sx, DT_BF16, mk, al) ||
        (sb && !rt_rq_fits(sb, sb->dtype, (uint64_t)K, bias_f32 ? 4u : al)) ||
        (sr && !rt_rq_fits(sr, DT_BF16, mk, al)) ||
        !rt_rq_fits(so, so->dtype, mk, out_f32 ? 4u : al)) {
        RT_RQ_ERR("ERR_INVALID_ARG", "RQ_BIAS_ACT_BF16: dtype, size, or alignment mismatch");
        return -1;
    }
    if ((so != sx && rt_rq_overlap(so, sx)) || (sb && rt_rq_overlap(so, sb)) ||
        (sr && so != sr && rt_rq_overlap(so, sr))) {
        RT_RQ_ERR("ERR_INVALID_ARG", "RQ_BIAS_ACT_BF16: invalid output aliasing");
        return -1;
    }
    uint64_t hs[4] = {0};
    for (int i = 0; i < 4; ++i) (void)rt_parse_u64(a[i], &hs[i]);
    if (!rt_cuda_flash_capture_slots(st, hs, 4, errcode, errbuf, errsz)) return -1;
    RtRqState *rq = rt_rq_ensure(st, errcode, errbuf, errsz);
    if (!rq) return -1;
    CUdeviceptr px = sx->dev_ptr, pb = sb ? sb->dev_ptr : 0, pr = sr ? sr->dev_ptr : 0, po = so->dev_ptr;
    uint32_t uM = (uint32_t)M, uK = (uint32_t)K, uAct = (uint32_t)act;
    void *params[] = {&px, &pb, &pr, &po, &uM, &uK, &uAct, &bias_f32, &out_f32};
    return rt_rq_launch(st, rq, RT_RQ_FN_BIAS_ACT_BF16, (unsigned)uM, 1u, 256u, params, errcode, errbuf, errsz);
}

/* RQ_TBE_FP8_FWD_BF16 q_tab r_sc row_offs indices offsets out B T D out_F out_f_off mode_mean */
static int rt_rq_tbe_fp8_fwd_bf16(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *sq = NULL, *ssc = NULL, *sro = NULL, *sidx = NULL, *soff = NULL, *so = NULL;
    int B = 0, T = 0, D = 0, out_F = 0, out_f_off = 0, mode_mean = 0;
    if (!rt_rq_slot(st, a[0], false, &sq) || !rt_rq_slot(st, a[1], false, &ssc) ||
        !rt_rq_slot(st, a[2], false, &sro) || !rt_rq_slot(st, a[3], false, &sidx) ||
        !rt_rq_slot(st, a[4], false, &soff) || !rt_rq_slot(st, a[5], false, &so) ||
        !rt_parse_int(a[6], &B) || !rt_parse_int(a[7], &T) || !rt_parse_int(a[8], &D) ||
        !rt_parse_int(a[9], &out_F) || !rt_parse_int(a[10], &out_f_off) || !rt_parse_int(a[11], &mode_mean) ||
        B < 1 || T < 1 || D < 1 || out_F < 1 || out_f_off < 0 ||
        (int64_t)out_f_off + (int64_t)T > (int64_t)out_F ||
        (mode_mean != 0 && mode_mean != 1)) {
        RT_RQ_ERR("ERR_INVALID_ARG", "RQ_TBE_FP8_FWD_BF16: invalid args");
        return -1;
    }
    if (sq->dtype != DT_U8 || ssc->dtype != DT_F32 || sro->dtype != DT_I64 ||
        (sidx->dtype != DT_I32 && sidx->dtype != DT_I64) ||
        (soff->dtype != DT_I32 && soff->dtype != DT_I64) ||
        so->dtype != DT_BF16) {
        RT_RQ_ERR("ERR_INVALID_ARG", "RQ_TBE_FP8_FWD_BF16: dtype mismatch");
        return -1;
    }
    uint64_t tb = 0, out_n = 0, tmp = 0;
    if (!rt_rq_mul_u64((uint64_t)T, (uint64_t)B, &tb) ||
        !rt_rq_mul_u64((uint64_t)B, (uint64_t)out_F, &tmp) ||
        !rt_rq_mul_u64(tmp, (uint64_t)D, &out_n) ||
        tb >= (uint64_t)INT64_MAX || out_n > (uint64_t)INT64_MAX ||
        sro->numel < (int64_t)T + 1 || soff->numel < (int64_t)(tb + 1u) ||
        so->numel < (int64_t)out_n || (sq->numel % D) != 0) {
        RT_RQ_ERR("ERR_INVALID_ARG", "RQ_TBE_FP8_FWD_BF16: shape mismatch");
        return -1;
    }
    uint64_t total_rows = (uint64_t)(sq->numel / D);
    if ((uint64_t)ssc->numel < total_rows) {
        RT_RQ_ERR("ERR_INVALID_ARG", "RQ_TBE_FP8_FWD_BF16: row_scales too small");
        return -1;
    }
    if (rt_rq_overlap(so, sq) || rt_rq_overlap(so, ssc) || rt_rq_overlap(so, sro) ||
        rt_rq_overlap(so, sidx) || rt_rq_overlap(so, soff)) {
        RT_RQ_ERR("ERR_INVALID_ARG", "RQ_TBE_FP8_FWD_BF16: output aliases input");
        return -1;
    }
    uint64_t hs[6] = {0};
    for (int i = 0; i < 6; ++i) (void)rt_parse_u64(a[i], &hs[i]);
    if (!rt_cuda_flash_capture_slots(st, hs, 6, errcode, errbuf, errsz)) return -1;
    RtRqState *rq = rt_rq_ensure(st, errcode, errbuf, errsz);
    if (!rq) return -1;
    CUdeviceptr pq = sq->dev_ptr, psc = ssc->dev_ptr, pro = sro->dev_ptr;
    CUdeviceptr pidx = sidx->dev_ptr, poff = soff->dev_ptr, po = so->dev_ptr;
    uint32_t uB = (uint32_t)B, uT = (uint32_t)T, uD = (uint32_t)D;
    uint32_t uOF = (uint32_t)out_F, uOFO = (uint32_t)out_f_off, uMM = (uint32_t)mode_mean;
    uint64_t nnz_cap = (uint64_t)sidx->numel;
    uint32_t idx_i64 = (sidx->dtype == DT_I64) ? 1u : 0u;
    uint32_t off_i64 = (soff->dtype == DT_I64) ? 1u : 0u;
    uint64_t gx64 = (tb + 7ULL) / 8ULL;
    if (gx64 > 0x7fffffffULL) { RT_RQ_ERR("ERR_INVALID_ARG", "RQ_TBE_FP8_FWD_BF16: grid overflow"); return -1; }
    void *params[] = {&pq, &psc, &pro, &pidx, &poff, &po, &uB, &uT, &uD, &uOF, &uOFO, &uMM,
                      &total_rows, &nnz_cap, &idx_i64, &off_i64};
    return rt_rq_launch(st, rq, RT_RQ_FN_TBE_FP8_FWD_BF16, (unsigned)gx64, 1u, 256u, params, errcode, errbuf, errsz);
}

/* RQ_RMSNORM_QUANT x res|0 gamma inv_s|0 out|0 x_q|0 x_scale|0 M K eps */
static int rt_rq_rmsnorm_quant(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *sx = NULL, *sr = NULL, *sg = NULL, *sinv = NULL, *so = NULL, *sq = NULL, *ss = NULL;
    int M = 0, K = 0;
    float eps = 1e-6f;
    uint64_t mk = 0;
    if (!rt_rq_slot(st, a[0], false, &sx) || !rt_rq_slot(st, a[1], true, &sr) ||
        !rt_rq_slot(st, a[2], false, &sg) || !rt_rq_slot(st, a[3], true, &sinv) ||
        !rt_rq_slot(st, a[4], true, &so) || !rt_rq_slot(st, a[5], true, &sq) ||
        !rt_rq_slot(st, a[6], true, &ss) ||
        !rt_parse_int(a[7], &M) || !rt_parse_int(a[8], &K) || !rt_rq_parse_f32(a[9], &eps) ||
        M < 1 || K < 1 || eps < 0.0f || (sq && !ss) || (!sq && ss) || (!so && !sq) ||
        !rt_rq_mul_u64((uint64_t)M, (uint64_t)K, &mk)) {
        RT_RQ_ERR("ERR_INVALID_ARG", "RQ_RMSNORM_QUANT: invalid args");
        return -1;
    }
    uint64_t al = ((K & 7) == 0 && K <= 2048) ? 16u : 2u;
    if (!rt_rq_fits(sx, DT_BF16, mk, al) || (sr && !rt_rq_fits(sr, DT_BF16, mk, al)) ||
        !rt_rq_fits(sg, DT_BF16, (uint64_t)K, al) ||
        (sinv && !rt_rq_fits(sinv, DT_F32, (uint64_t)K, al >= 16u ? 16u : 4u)) ||
        (so && !rt_rq_fits(so, DT_BF16, mk, al)) ||
        (sq && (!rt_rq_fits(sq, DT_U8, mk, al >= 16u ? 8u : 1u) || !rt_rq_fits(ss, DT_F32, (uint64_t)M, 4u)))) {
        RT_RQ_ERR("ERR_INVALID_ARG", "RQ_RMSNORM_QUANT: dtype or size mismatch");
        return -1;
    }
    if ((so && (rt_rq_overlap(so, sg) || (sinv && rt_rq_overlap(so, sinv)) ||
                (sq && (rt_rq_overlap(so, sq) || rt_rq_overlap(so, ss))) ||
                (so != sx && rt_rq_overlap(so, sx)) || (so != sr && sr && rt_rq_overlap(so, sr)))) ||
        (sq && (rt_rq_overlap(sq, sx) || rt_rq_overlap(sq, sg) || rt_rq_overlap(sq, ss) ||
                (sinv && rt_rq_overlap(sq, sinv)) ||
                rt_rq_overlap(ss, sx) || rt_rq_overlap(ss, sg) ||
                (sinv && rt_rq_overlap(ss, sinv)) ||
                (sr && (rt_rq_overlap(sq, sr) || rt_rq_overlap(ss, sr)))))) {
        RT_RQ_ERR("ERR_INVALID_ARG", "RQ_RMSNORM_QUANT: invalid output aliasing");
        return -1;
    }
    uint64_t hs[7] = {0};
    for (int i = 0; i < 7; ++i) (void)rt_parse_u64(a[i], &hs[i]);
    if (!rt_cuda_flash_capture_slots(st, hs, 7, errcode, errbuf, errsz)) return -1;
    RtRqState *rq = rt_rq_ensure(st, errcode, errbuf, errsz);
    if (!rq) return -1;
    CUdeviceptr px = sx->dev_ptr, pr = sr ? sr->dev_ptr : 0, pg = sg->dev_ptr;
    CUdeviceptr pi = sinv ? sinv->dev_ptr : 0, po = so ? so->dev_ptr : 0;
    CUdeviceptr pq = sq ? sq->dev_ptr : 0, ps = ss ? ss->dev_ptr : 0;
    uint32_t uM = (uint32_t)M, uK = (uint32_t)K;
    void *params[] = {&px, &pr, &pg, &pi, &po, &pq, &ps, &uM, &uK, &eps};
    return rt_rq_launch(st, rq, RT_RQ_FN_RMSNORM_QUANT_BF16, (unsigned)uM, 1u, 256u, params, errcode, errbuf, errsz);
}

/* RQ_WUKONG_FM_BF16 x y out B F Kr Dh */
static int rt_rq_wukong_fm(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *sx = NULL, *sy = NULL, *so = NULL;
    int B = 0, F = 0, Kr = 0, Dh = 0;
    uint64_t bf = 0, bfd = 0, bkr = 0, bkrd = 0, fk = 0, bfk = 0;
    if (!rt_rq_slot(st, a[0], false, &sx) || !rt_rq_slot(st, a[1], false, &sy) ||
        !rt_rq_slot(st, a[2], false, &so) ||
        !rt_parse_int(a[3], &B) || !rt_parse_int(a[4], &F) ||
        !rt_parse_int(a[5], &Kr) || !rt_parse_int(a[6], &Dh) ||
        B < 1 || B > 65535 || F < 1 || Kr < 1 || Dh < 1 ||
        !rt_rq_mul_u64((uint64_t)B, (uint64_t)F, &bf) || !rt_rq_mul_u64(bf, (uint64_t)Dh, &bfd) ||
        !rt_rq_mul_u64((uint64_t)B, (uint64_t)Kr, &bkr) || !rt_rq_mul_u64(bkr, (uint64_t)Dh, &bkrd) ||
        !rt_rq_mul_u64((uint64_t)F, (uint64_t)Kr, &fk) || !rt_rq_mul_u64((uint64_t)B, fk, &bfk) ||
        !rt_rq_fits(sx, DT_BF16, bfd, 2u) || !rt_rq_fits(sy, DT_BF16, bkrd, 2u) ||
        !rt_rq_fits(so, DT_BF16, bfk, 2u) ||
        rt_rq_overlap(so, sx) || rt_rq_overlap(so, sy)) {
        RT_RQ_ERR("ERR_INVALID_ARG", "RQ_WUKONG_FM_BF16: invalid args or aliasing");
        return -1;
    }
    uint64_t hs[3] = {0};
    for (int i = 0; i < 3; ++i) (void)rt_parse_u64(a[i], &hs[i]);
    if (!rt_cuda_flash_capture_slots(st, hs, 3, errcode, errbuf, errsz)) return -1;
    RtRqState *rq = rt_rq_ensure(st, errcode, errbuf, errsz);
    if (!rq) return -1;
    CUdeviceptr px = sx->dev_ptr, py = sy->dev_ptr, po = so->dev_ptr;
    uint32_t uB = (uint32_t)B, uF = (uint32_t)F, uKr = (uint32_t)Kr, uDh = (uint32_t)Dh;
    float sc = 1.0f / sqrtf((float)Dh);
    unsigned gx = 0u, gy = 0u;
    if ((F & 15) == 0 && (Kr & 7) == 0 && (Dh & 15) == 0) {
        uint64_t tpb = (uint64_t)(F >> 4) * (uint64_t)(Kr >> 3);
        uint64_t tw = 0;
        if (!rt_rq_mul_u64((uint64_t)B, tpb, &tw) || ((tw + 7ULL) / 8ULL) > 0x7fffffffULL) {
            RT_RQ_ERR("ERR_INVALID_ARG", "RQ_WUKONG_FM_BF16: grid overflow");
            return -1;
        }
        gx = (unsigned)((tw + 7ULL) / 8ULL);
        gy = 1u;
    } else {
        uint64_t gx64 = (fk + 7ULL) / 8ULL;
        if (gx64 > 0x7fffffffULL) { RT_RQ_ERR("ERR_INVALID_ARG", "RQ_WUKONG_FM_BF16: grid overflow"); return -1; }
        gx = (unsigned)gx64;
        gy = (unsigned)uB;
    }
    void *params[] = {&px, &py, &po, &uB, &uF, &uKr, &uDh, &sc};
    return rt_rq_launch(st, rq, RT_RQ_FN_WUKONG_FM_BF16, gx, gy, 256u, params, errcode, errbuf, errsz);
}

/* RQ_HSTU_ATTN_BF16 q k v out B S H Dh */
static int rt_rq_hstu_attn(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *sq = NULL, *sk = NULL, *sv = NULL, *so = NULL;
    int B = 0, S = 0, H = 0, Dh = 0;
    uint64_t bs = 0, bsh = 0, tot = 0, sh = 0;
    if (!rt_rq_slot(st, a[0], false, &sq) || !rt_rq_slot(st, a[1], false, &sk) ||
        !rt_rq_slot(st, a[2], false, &sv) || !rt_rq_slot(st, a[3], false, &so) ||
        !rt_parse_int(a[4], &B) || !rt_parse_int(a[5], &S) ||
        !rt_parse_int(a[6], &H) || !rt_parse_int(a[7], &Dh) ||
        B < 1 || B > 65535 || S < 1 || H < 1 || Dh < 1 ||
        !rt_rq_mul_u64((uint64_t)B, (uint64_t)S, &bs) ||
        !rt_rq_mul_u64(bs, (uint64_t)H, &bsh) ||
        !rt_rq_mul_u64(bsh, (uint64_t)Dh, &tot) ||
        !rt_rq_mul_u64((uint64_t)S, (uint64_t)H, &sh) ||
        !rt_rq_fits(sq, DT_BF16, tot, 2u) || !rt_rq_fits(sk, DT_BF16, tot, 2u) ||
        !rt_rq_fits(sv, DT_BF16, tot, 2u) || !rt_rq_fits(so, DT_BF16, tot, 2u) ||
        rt_rq_overlap(so, sq) || rt_rq_overlap(so, sk) || rt_rq_overlap(so, sv)) {
        RT_RQ_ERR("ERR_INVALID_ARG", "RQ_HSTU_ATTN_BF16: invalid args or aliasing");
        return -1;
    }
    uint64_t hs[4] = {0};
    for (int i = 0; i < 4; ++i) (void)rt_parse_u64(a[i], &hs[i]);
    if (!rt_cuda_flash_capture_slots(st, hs, 4, errcode, errbuf, errsz)) return -1;
    RtRqState *rq = rt_rq_ensure(st, errcode, errbuf, errsz);
    if (!rq) return -1;
    CUdeviceptr pq = sq->dev_ptr, pk = sk->dev_ptr, pv = sv->dev_ptr, po = so->dev_ptr;
    uint32_t uB = (uint32_t)B, uS = (uint32_t)S, uH = (uint32_t)H, uDh = (uint32_t)Dh;
    float qk_scale = 1.0f / sqrtf((float)Dh);
    float inv_s = 1.0f / (float)S;
    uint64_t gx64 = (sh + 7ULL) / 8ULL;
    if (gx64 > 0x7fffffffULL) { RT_RQ_ERR("ERR_INVALID_ARG", "RQ_HSTU_ATTN_BF16: grid overflow"); return -1; }
    void *params[] = {&pq, &pk, &pv, &po, &uB, &uS, &uH, &uDh, &qk_scale, &inv_s};
    return rt_rq_launch(st, rq, RT_RQ_FN_HSTU_ATTN_BF16, (unsigned)gx64, (unsigned)uB, 256u, params, errcode, errbuf, errsz);
}

/* RQ_ACT_BWD_BF16 x_pre dy dx dbias|0 M K act */
static int rt_rq_act_bwd(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *sx = NULL, *sdy = NULL, *sdx = NULL, *sdb = NULL;
    int M = 0, K = 0, act = 0;
    uint64_t mk = 0;
    if (!rt_rq_slot(st, a[0], false, &sx) || !rt_rq_slot(st, a[1], false, &sdy) ||
        !rt_rq_slot(st, a[2], false, &sdx) || !rt_rq_slot(st, a[3], true, &sdb) ||
        !rt_parse_int(a[4], &M) || !rt_parse_int(a[5], &K) || !rt_parse_int(a[6], &act) ||
        M < 1 || K < 1 || act < 0 || act > 2 ||
        !rt_rq_mul_u64((uint64_t)M, (uint64_t)K, &mk) ||
        !rt_rq_fits(sx, DT_BF16, mk, 2u) || !rt_rq_fits(sdy, DT_BF16, mk, 2u) ||
        !rt_rq_fits(sdx, DT_BF16, mk, 2u) || (sdb && !rt_rq_fits(sdb, DT_F32, (uint64_t)K, 4u)) ||
        (sdx != sdy && rt_rq_overlap(sdx, sdy)) || rt_rq_overlap(sdx, sx) ||
        (sdb && (rt_rq_overlap(sdb, sx) || rt_rq_overlap(sdb, sdy) || rt_rq_overlap(sdb, sdx)))) {
        RT_RQ_ERR("ERR_INVALID_ARG", "RQ_ACT_BWD_BF16: invalid args or aliasing");
        return -1;
    }
    RtRqState *rq = rt_rq_ensure(st, errcode, errbuf, errsz);
    if (!rq) return -1;
    CUdeviceptr px = sx->dev_ptr, pdy = sdy->dev_ptr, pdx = sdx->dev_ptr, pdb = sdb ? sdb->dev_ptr : 0;
    uint32_t uM = (uint32_t)M, uK = (uint32_t)K, uAct = (uint32_t)act;
    uint64_t gx64 = ((uint64_t)K + 255ULL) / 256ULL;
    void *params[] = {&px, &pdy, &pdx, &pdb, &uM, &uK, &uAct};
    return rt_rq_launch(st, rq, RT_RQ_FN_ACT_BWD_BF16, (unsigned)gx64, 1u, 256u, params, errcode, errbuf, errsz);
}

/* RQ_BCE_KL_GRAD logits targets teacher|0 dlogits out_loss|0 N kl_alpha */
static int rt_rq_bce_kl_grad(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *sl = NULL, *stgt = NULL, *stch = NULL, *sdl = NULL, *sol = NULL;
    int N = 0;
    float kl_alpha = 0.0f;
    if (!rt_rq_slot(st, a[0], false, &sl) || !rt_rq_slot(st, a[1], false, &stgt) ||
        !rt_rq_slot(st, a[2], true, &stch) || !rt_rq_slot(st, a[3], false, &sdl) ||
        !rt_rq_slot(st, a[4], true, &sol) ||
        !rt_parse_int(a[5], &N) || !rt_rq_parse_f32(a[6], &kl_alpha) ||
        N < 1 || kl_alpha < 0.0f || kl_alpha > 1.0f ||
        (sdl->dtype != DT_F32 && sdl->dtype != DT_BF16) ||
        !rt_rq_fits(sl, DT_F32, (uint64_t)N, 4u) || !rt_rq_fits(stgt, DT_F32, (uint64_t)N, 4u) ||
        (stch && !rt_rq_fits(stch, DT_F32, (uint64_t)N, 4u)) ||
        !rt_rq_fits(sdl, sdl->dtype, (uint64_t)N, sdl->dtype == DT_F32 ? 4u : 2u) ||
        (sol && !rt_rq_fits(sol, DT_F32, 1u, 4u)) ||
        rt_rq_overlap(sdl, sl) || rt_rq_overlap(sdl, stgt) || (stch && rt_rq_overlap(sdl, stch)) ||
        (sol && (rt_rq_overlap(sol, sl) || rt_rq_overlap(sol, stgt) || rt_rq_overlap(sol, sdl) ||
                (stch && rt_rq_overlap(sol, stch))))) {
        RT_RQ_ERR("ERR_INVALID_ARG", "RQ_BCE_KL_GRAD: invalid args or aliasing");
        return -1;
    }
    RtRqState *rq = rt_rq_ensure(st, errcode, errbuf, errsz);
    if (!rq) return -1;
    if (sol) {
        if (st->cu.cuMemsetD32Async(sol->dev_ptr, 0u, 1u, st->cu.stream) != CUDA_SUCCESS) {
            RT_RQ_ERR("ERR_CUDA", "RQ_BCE_KL_GRAD: failed to zero loss slot");
            return -1;
        }
    }
    CUdeviceptr pl = sl->dev_ptr, pt = stgt->dev_ptr, ptc = stch ? stch->dev_ptr : 0;
    CUdeviceptr pdl = sdl->dev_ptr, pol = sol ? sol->dev_ptr : 0;
    uint32_t uN = (uint32_t)N, d_bf16 = (sdl->dtype == DT_BF16) ? 1u : 0u;
    uint64_t gx64 = ((uint64_t)N + 255ULL) / 256ULL;
    void *params[] = {&pl, &pt, &ptc, &pdl, &pol, &uN, &kl_alpha, &d_bf16};
    return rt_rq_launch(st, rq, RT_RQ_FN_BCE_KL_GRAD, (unsigned)gx64, 1u, 256u, params, errcode, errbuf, errsz);
}

/* RQ_MSE_GRAD_BF16 pred ref dy N scale */
static int rt_rq_mse_grad_bf16(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *sp = NULL, *sr = NULL, *sdy = NULL;
    int64_t N = 0;
    float sc = 0.0f;
    if (!rt_rq_slot(st, a[0], false, &sp) || !rt_rq_slot(st, a[1], false, &sr) ||
        !rt_rq_slot(st, a[2], false, &sdy) ||
        !rt_parse_i64(a[3], &N) || !rt_rq_parse_f32(a[4], &sc) ||
        N < 1 || !rt_rq_fits(sp, DT_BF16, (uint64_t)N, 2u) ||
        !rt_rq_fits(sr, DT_BF16, (uint64_t)N, 2u) ||
        !rt_rq_fits(sdy, DT_BF16, (uint64_t)N, 2u) ||
        (sdy != sp && rt_rq_overlap(sdy, sp)) || rt_rq_overlap(sdy, sr)) {
        RT_RQ_ERR("ERR_INVALID_ARG", "RQ_MSE_GRAD_BF16: invalid args or aliasing");
        return -1;
    }
    RtRqState *rq = rt_rq_ensure(st, errcode, errbuf, errsz);
    if (!rq) return -1;
    CUdeviceptr pp = sp->dev_ptr, pr = sr->dev_ptr, pdy = sdy->dev_ptr;
    uint64_t uN = (uint64_t)N;
    uint64_t gx64 = (uN + 255ULL) / 256ULL;
    if (gx64 > 0x7fffffffULL) { RT_RQ_ERR("ERR_INVALID_ARG", "RQ_MSE_GRAD_BF16: grid overflow"); return -1; }
    void *params[] = {&pp, &pr, &pdy, &uN, &sc};
    return rt_rq_launch(st, rq, RT_RQ_FN_MSE_GRAD_BF16, (unsigned)gx64, 1u, 256u, params, errcode, errbuf, errsz);
}

static int rt_cuda_rq_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                   char *payload, size_t psz, char *errcode, char *errbuf, size_t errsz) {
    if (strncmp(verb, "RQ_", 3) != 0) return 0;
    payload[0] = '\0';
    if (!rt_rq_supported(st)) {
        RT_RQ_ERR("ERR_UNSUPPORTED", "RQ kernels require a real NVIDIA CUDA device with sm_80 or newer");
        return -1;
    }
    /* Pin handle arguments during CUDA graph capture. */
    if (st->cu.is_capturing) {
        uint64_t handles[32]; int nh = 0;
        for (int t = 3; t < ntoks && nh < 32; ++t) {
            uint64_t h = 0;
            if (rt_parse_u64(toks[t], &h) && h > 0 && rt_lookup_handle(st, h) != NULL)
                handles[nh++] = h;
        }
        if (nh > 0 && !rt_cuda_flash_capture_slots(st, handles, nh, errcode, errbuf, errsz))
            return -1;
    }
    char **a = toks + 3;
    int nargs = ntoks - 3;
    if (strcmp(verb, "RQ_PREPARE") == 0) {
        if (nargs != 0) { RT_RQ_ERR("ERR_PARSE", "RQ_PREPARE takes no args"); return -1; }
        if (!rt_rq_ensure(st, errcode, errbuf, errsz)) return -1;
        snprintf(payload, psz, "ready");
        return 1;
    }
    if (strcmp(verb, "RQ_BIAS_ACT_QUANT_S8") == 0) {
        if (nargs != 10) { RT_RQ_ERR("ERR_PARSE", "RQ_BIAS_ACT_QUANT_S8 expects 10 args"); return -1; }
        return rt_rq_bias_act_quant_s8(st, a, errcode, errbuf, errsz);
    }
    if (strcmp(verb, "RQ_BIAS_ACT_BF16") == 0) {
        if (nargs != 7) { RT_RQ_ERR("ERR_PARSE", "RQ_BIAS_ACT_BF16 expects 7 args"); return -1; }
        return rt_rq_bias_act_bf16(st, a, errcode, errbuf, errsz);
    }
    if (strcmp(verb, "RQ_TBE_FP8_FWD_BF16") == 0) {
        if (nargs != 12) { RT_RQ_ERR("ERR_PARSE", "RQ_TBE_FP8_FWD_BF16 expects 12 args"); return -1; }
        return rt_rq_tbe_fp8_fwd_bf16(st, a, errcode, errbuf, errsz);
    }
    if (strcmp(verb, "RQ_RMSNORM_QUANT") == 0) {
        if (nargs != 10) { RT_RQ_ERR("ERR_PARSE", "RQ_RMSNORM_QUANT expects 10 args"); return -1; }
        return rt_rq_rmsnorm_quant(st, a, errcode, errbuf, errsz);
    }
    if (strcmp(verb, "RQ_WUKONG_FM_BF16") == 0) {
        if (nargs != 7) { RT_RQ_ERR("ERR_PARSE", "RQ_WUKONG_FM_BF16 expects 7 args"); return -1; }
        return rt_rq_wukong_fm(st, a, errcode, errbuf, errsz);
    }
    if (strcmp(verb, "RQ_HSTU_ATTN_BF16") == 0) {
        if (nargs != 8) { RT_RQ_ERR("ERR_PARSE", "RQ_HSTU_ATTN_BF16 expects 8 args"); return -1; }
        return rt_rq_hstu_attn(st, a, errcode, errbuf, errsz);
    }
    if (strcmp(verb, "RQ_ACT_BWD_BF16") == 0) {
        if (nargs != 7) { RT_RQ_ERR("ERR_PARSE", "RQ_ACT_BWD_BF16 expects 7 args"); return -1; }
        return rt_rq_act_bwd(st, a, errcode, errbuf, errsz);
    }
    if (strcmp(verb, "RQ_BCE_KL_GRAD") == 0) {
        if (nargs != 7) { RT_RQ_ERR("ERR_PARSE", "RQ_BCE_KL_GRAD expects 7 args"); return -1; }
        return rt_rq_bce_kl_grad(st, a, errcode, errbuf, errsz);
    }
    if (strcmp(verb, "RQ_MSE_GRAD_BF16") == 0) {
        if (nargs != 5) { RT_RQ_ERR("ERR_PARSE", "RQ_MSE_GRAD_BF16 expects 5 args"); return -1; }
        return rt_rq_mse_grad_bf16(st, a, errcode, errbuf, errsz);
    }
    return 0;
}

#endif /* ALIEN_ML_RT_CUDA_RECSYS_QUANT_H */
