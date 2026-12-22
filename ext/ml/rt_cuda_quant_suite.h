#ifndef ALIEN_ML_RT_CUDA_QUANT_SUITE_H
#define ALIEN_ML_RT_CUDA_QUANT_SUITE_H

/* -------------------------------------------------------------------------
 * Pure-Alien On-GPU Universal Quantizer & Calibrated Pruning Suite (sm_80+):
 *   - Calibration statistics: per-channel activation L2 norms (Wanda/AWQ) &
 *     cuBLAS BF16->FP32 Hessian accumulation H += X^T X (GPTQ).
 *   - Wanda 2:4 structured pruner packing directly into Ampere mma.sp
 *     compressed values [N, K/2] + warp-layout metadata [N_pad/2, K/16].
 *   - Support-masked Sparse-LoRA helpers (QS_SP24_APPLY_LORA, QS_SP24_MASK_GRAD).
 *   - Blocked FP64-panel / IEEE-FP32-trailing GPU Cholesky inverse
 *     U = chol((H + damp * I)^-1)^T (exact GPTQ OBQ factor).
 *   - Hessian-aware layerwise GPTQ W4A16 g128 quantizer (with optional
 *     Hessian-weighted MSE scale search) -> exact W4T_PACK / L3_W4_GEMM layout.
 *   - AWQ per-channel scaling & RMSNorm weight folding.
 *   - On-GPU OCP MXFP4 (E2M1 + UE8M0 block-32) & NVIDIA NVFP4 (E2M1 +
 *     FP8-E4M3FN block-16 + FP32 macro-scale) quantizers + native dense
 *     MXFP4 GEMV/MMA kernels (M = 1..64).
 *   - On-GPU exact logit evaluator (NLL/PPL, KL, Top-1/Top-5) and fused
 *     KL-distillation + CE backward kernel for Sparse-LoRA recovery.
 *
 * Pure-Alien PTX overlay (rt_cuda_quant_suite_ptx.h) is emitted at build time by
 * ext/ml/kernels/emit_ml_ptx.aln from ext/ml/kernels/emit_quant_suite*.aln
 * (PTX 7.0, sm_80+; 0 .local, 0 spills, 0 bytes stack frame on sm_80/sm_89/sm_90a/sm_100a/sm_103a).
 * ------------------------------------------------------------------------- */

#include "rt_common.h"
#include <math.h>
#include <float.h>

#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cuda_quant_suite_ptx.h"
#endif

/* =========================================================================
 * Host C11 RPC Dispatcher (strict overflow, bounds, alignment & aliasing checks)
 * ========================================================================= */

#define RT_QS_ERR(code, ...) do { strcpy(errcode, (code)); snprintf(errbuf, errsz, __VA_ARGS__); } while (0)

enum {
    RT_QS_FN_ACCUM_L2 = 0,
    RT_QS_FN_COL_SQRT,
    RT_QS_FN_WANDA_BF16,
    RT_QS_FN_WANDA_F16,
    RT_QS_FN_SP24_APPLY_LORA,
    RT_QS_FN_SP24_MASK_BF16,
    RT_QS_FN_SP24_MASK_F32,
    RT_QS_FN_DIAG_SUM,
    RT_QS_FN_HESSIAN_DAMP,
    RT_QS_FN_CHOL_PANEL,
    RT_QS_FN_CHOL_TRSM_R,
    RT_QS_FN_SET_EYE,
    RT_QS_FN_TRSM_LEFT,
    RT_QS_FN_TRANSPOSE,
    RT_QS_FN_BF16_TO_F32,
    RT_QS_FN_GPTQ_BLK128,
    RT_QS_FN_QUANT_W4_RTN,
    RT_QS_FN_AWQ_SCALES,
    RT_QS_FN_AWQ_APPLY_W,
    RT_QS_FN_AWQ_FOLD_NORM,
    RT_QS_FN_QUANT_MXFP4,
    RT_QS_FN_TENSOR_AMAX,
    RT_QS_FN_NVFP4_SET_S2,
    RT_QS_FN_QUANT_NVFP4,
    RT_QS_FN_MXFP4_GEMV_M1,
    RT_QS_FN_MXFP4_GEMV_M8,
    RT_QS_FN_MXFP4_GEMM_M16,
    RT_QS_FN_MXFP4_GEMM_M32,
    RT_QS_FN_EVAL_LOGITS,
    RT_QS_FN_KL_DISTILL_BWD,
    RT_QS_FN_COUNT
};

static const char *const RT_QS_FN_NAMES[RT_QS_FN_COUNT] = {
    "qs_accum_l2_sq_bf16",
    "qs_col_sqrt_f32",
    "qs_wanda_24_bf16",
    "qs_wanda_24_f16",
    "qs_sp24_apply_lora_bf16",
    "qs_sp24_mask_grad_bf16",
    "qs_sp24_mask_grad_f32",
    "qs_diag_sum_f32",
    "qs_hessian_damp_f32",
    "qs_chol_panel_64",
    "qs_chol_trsm_right_64",
    "qs_set_eye_f32",
    "qs_trsm_left_lower_64",
    "qs_transpose_f32",
    "qs_bf16_to_f32",
    "qs_gptq_block128",
    "qs_quant_w4_rtn_bf16",
    "qs_awq_compute_scales",
    "qs_awq_apply_weight_bf16",
    "qs_awq_fold_norm_bf16",
    "qs_quant_mxfp4_bf16",
    "qs_tensor_amax_bf16",
    "qs_nvfp4_set_s2",
    "qs_quant_nvfp4_bf16",
    "qs_mxfp4_gemv_m1_bf16",
    "qs_mxfp4_gemv_m8_bf16",
    "qs_mxfp4_gemm_m16_bf16",
    "qs_mxfp4_gemm_m32_bf16",
    "qs_eval_logits",
    "qs_kl_distill_bwd"
};

typedef struct {
    CUmodule mod;
    CUfunction fn[RT_QS_FN_COUNT];
    CUdeviceptr scratch_a;
    size_t scratch_a_bytes;
    CUdeviceptr scratch_b;
    size_t scratch_b_bytes;
    CUdeviceptr small_dev; /* 16 bytes: scalar/flag scratch */
} RtQsState;

#ifdef ALIEN_ML_HAVE_GENERATED_PTX
static void rt_qs_teardown(void *vst) {
    RtState *st = (RtState *)vst;
    if (!st || !st->cu.qs_state) return;
    RtQsState *qs = (RtQsState *)st->cu.qs_state;
    bool cap_blocked = st->cu.is_capturing || st->cu.capture_stuck;
    if (st->is_cuda && st->cu.loaded && !st->cu.is_mock && !st->poisoned && !cap_blocked) {
        if (qs->scratch_a && st->cu.cuMemFree_v2) (void)st->cu.cuMemFree_v2(qs->scratch_a);
        if (qs->scratch_b && st->cu.cuMemFree_v2) (void)st->cu.cuMemFree_v2(qs->scratch_b);
        if (qs->small_dev && st->cu.cuMemFree_v2) (void)st->cu.cuMemFree_v2(qs->small_dev);
        if (qs->mod && st->cu.cuModuleUnload) (void)st->cu.cuModuleUnload(qs->mod);
    } else if (cap_blocked && qs->mod) {
        (void)rt_cublas_defer_stuck_handle((void *)qs->mod);
    }
    free(qs);
    st->cu.qs_state = NULL;
    st->cu.qs_teardown = NULL;
}
#endif

static bool rt_qs_supported(RtState *st) {
    if (!st->is_cuda || !st->cu.loaded || st->cu.is_mock) return false;
    int major = 0;
    if (st->cu.cuDeviceGetAttribute &&
        st->cu.cuDeviceGetAttribute(&major, 75 /* CU_DEVICE_ATTRIBUTE_COMPUTE_CAPABILITY_MAJOR */, st->cu.dev) ==
            CUDA_SUCCESS) {
        return major >= 8;
    }
    return false;
}

static RtQsState *rt_qs_ensure(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.qs_state) return (RtQsState *)st->cu.qs_state;
    if (st->cu.is_capturing) {
        RT_QS_ERR("ERR_INVALID_ARG", "QS_PREPARE must be called before CUDA Graph capture");
        return NULL;
    }
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    RT_QS_ERR("ERR_NO_CUDA", "quant_suite built without generated PTX overlay");
    return NULL;
#else
    RtQsState *qs = (RtQsState *)calloc(1, sizeof(*qs));
    if (!qs) { RT_QS_ERR("ERR_OOM", "out of host memory for quant suite state"); return NULL; }
    CUresult r = st->cu.cuModuleLoadDataEx(&qs->mod, RT_QS_PTX, 0, NULL, NULL);
    if (r != CUDA_SUCCESS) {
        free(qs);
        RT_QS_ERR("ERR_CUDA", "RT_QS_PTX module load failed: %d", (int)r);
        return NULL;
    }
    for (int i = 0; i < RT_QS_FN_COUNT; ++i) {
        r = st->cu.cuModuleGetFunction(&qs->fn[i], qs->mod, RT_QS_FN_NAMES[i]);
        if (r != CUDA_SUCCESS) {
            (void)st->cu.cuModuleUnload(qs->mod);
            free(qs);
            RT_QS_ERR("ERR_CUDA", "RT_QS_PTX missing kernel %s: %d", RT_QS_FN_NAMES[i], (int)r);
            return NULL;
        }
    }
    r = st->cu.cuMemAlloc_v2(&qs->small_dev, 64u);
    if (r != CUDA_SUCCESS) {
        (void)st->cu.cuModuleUnload(qs->mod);
        free(qs);
        RT_QS_ERR("ERR_OOM", "failed to allocate quant suite scalar scratch");
        return NULL;
    }
    st->cu.qs_state = qs;
    st->cu.qs_teardown = rt_qs_teardown;
    return qs;
#endif
}

static bool rt_qs_ensure_scratch(RtState *st, RtQsState *qs, size_t need_a, size_t need_b,
                                 char *errcode, char *errbuf, size_t errsz) {
    if ((need_a > qs->scratch_a_bytes || need_b > qs->scratch_b_bytes) && st->cu.is_capturing) {
        RT_QS_ERR("ERR_CAPTURE", "quant suite scratch reallocation is not allowed during CUDA Graph capture");
        return false;
    }
    if (need_a > qs->scratch_a_bytes) {
        if (qs->scratch_a) {
            if (!st->poisoned) (void)rt_cuda_sync(st);
            (void)st->cu.cuMemFree_v2(qs->scratch_a);
            qs->scratch_a = 0;
            qs->scratch_a_bytes = 0;
        }
        if (st->cu.cuMemAlloc_v2(&qs->scratch_a, need_a) != CUDA_SUCCESS) {
            RT_QS_ERR("ERR_OOM", "quant suite scratch_a allocation (%zu bytes) failed", need_a);
            return false;
        }
        qs->scratch_a_bytes = need_a;
    }
    if (need_b > qs->scratch_b_bytes) {
        if (qs->scratch_b) {
            if (!st->poisoned) (void)rt_cuda_sync(st);
            (void)st->cu.cuMemFree_v2(qs->scratch_b);
            qs->scratch_b = 0;
            qs->scratch_b_bytes = 0;
        }
        if (st->cu.cuMemAlloc_v2(&qs->scratch_b, need_b) != CUDA_SUCCESS) {
            RT_QS_ERR("ERR_OOM", "quant suite scratch_b allocation (%zu bytes) failed", need_b);
            return false;
        }
        qs->scratch_b_bytes = need_b;
    }
    return true;
}

static bool rt_qs_mul_u64(uint64_t a, uint64_t b, uint64_t *res) {
    return !__builtin_mul_overflow(a, b, res);
}

static bool rt_qs_slot(RtState *st, const char *tok, bool allow_zero, RtSlot **out) {
    uint64_t h = 0;
    if (!rt_parse_u64(tok, &h)) return false;
    if (h == 0) {
        if (!allow_zero) return false;
        *out = NULL;
        return true;
    }
    RtSlot *s = rt_lookup_handle(st, h);
    if (!s || !s->dev_ptr) return false;
    *out = s;
    return true;
}

static bool rt_qs_fits(const RtSlot *s, RtDtype dt, uint64_t need, uint64_t align) {
    if (!s || s->dtype != dt || s->numel < 0 || (uint64_t)s->numel < need) return false;
    if (align > 1u && (((uint64_t)s->dev_ptr) & (align - 1u)) != 0u) return false;
    return true;
}

static bool rt_qs_overlap(const RtSlot *a, const RtSlot *b) {
    if (!a || !b) return false;
    if (a == b) return true;
    uint64_t alen = (uint64_t)(a->nbytes > a->alloc_bytes ? a->nbytes : a->alloc_bytes);
    uint64_t blen = (uint64_t)(b->nbytes > b->alloc_bytes ? b->nbytes : b->alloc_bytes);
    if (alen == 0u || blen == 0u) return false;
    uint64_t a0 = (uint64_t)a->dev_ptr, b0 = (uint64_t)b->dev_ptr;
    return (a0 <= b0) ? ((b0 - a0) < alen) : ((a0 - b0) < blen);
}

static int rt_qs_launch(RtState *st, RtQsState *qs, int fn_idx, unsigned gx, unsigned gy, unsigned bx,
                        void **params, char *errcode, char *errbuf, size_t errsz) {
    if (gx == 0 || gy == 0 || bx == 0) return 1;
    CUresult r = st->cu.cuLaunchKernel(qs->fn[fn_idx], gx, gy, 1u, bx, 1u, 1u,
                                       0u, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) {
        RT_QS_ERR("ERR_CUDA", "quant suite kernel %s launch failed: %d", RT_QS_FN_NAMES[fn_idx], (int)r);
        return -1;
    }
    st->cuda_launches++;
    return 1;
}

static bool rt_qs_parse_f32(const char *s, float *out) {
    if (!s || !s[0]) return false;
    char *end = NULL;
    double d = strtod(s, &end);
    if (!end || *end != '\0' || !isfinite(d)) return false;
    *out = (float)d;
    return isfinite(*out);
}

/* QS_ACCUM_L2_SQ x col_sq M K */
static int rt_qs_accum_l2_sq(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *x = NULL, *csq = NULL;
    int M = 0, K = 0;
    uint64_t mk = 0;
    if (!rt_qs_slot(st, a[0], false, &x) || !rt_qs_slot(st, a[1], false, &csq) ||
        !rt_parse_int(a[2], &M) || !rt_parse_int(a[3], &K) || M < 1 || K < 1 ||
        !rt_qs_mul_u64((uint64_t)M, (uint64_t)K, &mk) ||
        !rt_qs_fits(x, DT_BF16, mk, 2u) || !rt_qs_fits(csq, DT_F32, (uint64_t)K, 4u) ||
        rt_qs_overlap(x, csq)) {
        RT_QS_ERR("ERR_INVALID_ARG", "QS_ACCUM_L2_SQ: bad slot, dtype, shape, or aliasing");
        return -1;
    }
    RtQsState *qs = rt_qs_ensure(st, errcode, errbuf, errsz);
    if (!qs) return -1;
    CUdeviceptr px = x->dev_ptr, pc = csq->dev_ptr;
    uint32_t uM = (uint32_t)M, uK = (uint32_t)K;
    void *params[] = {&px, &pc, &uM, &uK};
    return rt_qs_launch(st, qs, RT_QS_FN_ACCUM_L2, (unsigned)((uK + 31u) / 32u), 1u, 256u, params, errcode, errbuf, errsz);
}

/* QS_COL_SQRT col_sq col_norm K eps */
static int rt_qs_col_sqrt(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *csq = NULL, *cn = NULL;
    int K = 0;
    float eps = 0.0f;
    if (!rt_qs_slot(st, a[0], false, &csq) || !rt_qs_slot(st, a[1], false, &cn) ||
        !rt_parse_int(a[2], &K) || K < 1 || !rt_qs_parse_f32(a[3], &eps) || eps < 0.0f ||
        !rt_qs_fits(csq, DT_F32, (uint64_t)K, 4u) || !rt_qs_fits(cn, DT_F32, (uint64_t)K, 4u) ||
        (csq != cn && rt_qs_overlap(csq, cn))) {
        RT_QS_ERR("ERR_INVALID_ARG", "QS_COL_SQRT: bad slot, dtype, K, eps, or overlap");
        return -1;
    }
    RtQsState *qs = rt_qs_ensure(st, errcode, errbuf, errsz);
    if (!qs) return -1;
    CUdeviceptr p0 = csq->dev_ptr, p1 = cn->dev_ptr;
    uint32_t uK = (uint32_t)K;
    void *params[] = {&p0, &p1, &uK, &eps};
    return rt_qs_launch(st, qs, RT_QS_FN_COL_SQRT, (unsigned)((uK + 255u) / 256u), 1u, 256u, params, errcode, errbuf, errsz);
}

/* QS_WANDA_24_PRUNE_COMPRESS w_in act_norm w_comp w_meta N K */
static int rt_qs_wanda_24(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *win = NULL, *an = NULL, *wc = NULL, *wm = NULL;
    int N = 0, K = 0;
    if (!rt_qs_slot(st, a[0], false, &win) || !rt_qs_slot(st, a[1], false, &an) ||
        !rt_qs_slot(st, a[2], false, &wc) || !rt_qs_slot(st, a[3], false, &wm) ||
        !rt_parse_int(a[4], &N) || !rt_parse_int(a[5], &K) ||
        N < 1 || K < 32 || (K & 31) != 0) {
        RT_QS_ERR("ERR_INVALID_ARG", "QS_WANDA_24_PRUNE_COMPRESS expects w_in act_norm w_comp w_meta N K (K%%32==0)");
        return -1;
    }
    if (win->dtype != DT_BF16 && win->dtype != DT_F16) {
        RT_QS_ERR("ERR_INVALID_ARG", "QS_WANDA_24_PRUNE_COMPRESS requires bf16 or f16 weight");
        return -1;
    }
    uint64_t nk = 0, nc = 0, nm = 0;
    uint64_t npad = (((uint64_t)N + 15ULL) / 16ULL) * 16ULL;
    if (!rt_qs_mul_u64((uint64_t)N, (uint64_t)K, &nk) ||
        !rt_qs_mul_u64((uint64_t)N, (uint64_t)(K >> 1), &nc) ||
        !rt_qs_mul_u64(npad >> 1, (uint64_t)(K >> 4), &nm) ||
        !rt_qs_fits(win, win->dtype, nk, 16u) || !rt_qs_fits(an, DT_F32, (uint64_t)K, 16u) ||
        !rt_qs_fits(wc, win->dtype, nc, 16u) || !rt_qs_fits(wm, DT_U32, nm, 4u) ||
        rt_qs_overlap(wc, win) || rt_qs_overlap(wc, an) || rt_qs_overlap(wc, wm) ||
        rt_qs_overlap(wm, win) || rt_qs_overlap(wm, an)) {
        RT_QS_ERR("ERR_INVALID_ARG", "QS_WANDA_24_PRUNE_COMPRESS: bad slot dtype, size, alignment, or alias");
        return -1;
    }
    RtQsState *qs = rt_qs_ensure(st, errcode, errbuf, errsz);
    if (!qs) return -1;
    uint64_t gx64 = (nm + 255ULL) / 256ULL;
    if (gx64 > 0x7FFFFFFFULL) { RT_QS_ERR("ERR_INVALID_ARG", "QS_WANDA_24: grid overflow"); return -1; }
    CUdeviceptr pw = win->dev_ptr, pa = an->dev_ptr, pc = wc->dev_ptr, pm = wm->dev_ptr;
    void *params[] = {&pw, &pa, &pc, &pm, &N, &K};
    int fn = (win->dtype == DT_F16) ? RT_QS_FN_WANDA_F16 : RT_QS_FN_WANDA_BF16;
    return rt_qs_launch(st, qs, fn, (unsigned)gx64, 1u, 256u, params, errcode, errbuf, errsz);
}

/* QS_SP24_APPLY_LORA w_base w_meta lora_a lora_b w_out N K R scale */
static int rt_qs_sp24_apply_lora(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *wb = NULL, *wm = NULL, *la = NULL, *lb = NULL, *wo = NULL;
    int N = 0, K = 0, R = 0;
    float scale = 0.0f;
    if (!rt_qs_slot(st, a[0], false, &wb) || !rt_qs_slot(st, a[1], false, &wm) ||
        !rt_qs_slot(st, a[2], false, &la) || !rt_qs_slot(st, a[3], false, &lb) ||
        !rt_qs_slot(st, a[4], false, &wo) ||
        !rt_parse_int(a[5], &N) || !rt_parse_int(a[6], &K) || !rt_parse_int(a[7], &R) ||
        !rt_qs_parse_f32(a[8], &scale) ||
        N < 1 || K < 32 || (K & 31) != 0 || R < 1 || R > 256) {
        RT_QS_ERR("ERR_INVALID_ARG", "QS_SP24_APPLY_LORA: invalid arguments");
        return -1;
    }
    uint64_t nc = 0, nm = 0, rk = 0, nr = 0;
    uint64_t npad = (((uint64_t)N + 15ULL) / 16ULL) * 16ULL;
    if (!rt_qs_mul_u64((uint64_t)N, (uint64_t)(K >> 1), &nc) ||
        !rt_qs_mul_u64(npad >> 1, (uint64_t)(K >> 4), &nm) ||
        !rt_qs_mul_u64((uint64_t)R, (uint64_t)K, &rk) ||
        !rt_qs_mul_u64((uint64_t)N, (uint64_t)R, &nr) ||
        !rt_qs_fits(wb, DT_BF16, nc, 16u) || !rt_qs_fits(wm, DT_U32, nm, 4u) ||
        !rt_qs_fits(la, DT_BF16, rk, 2u) || !rt_qs_fits(lb, DT_BF16, nr, 2u) ||
        !rt_qs_fits(wo, DT_BF16, nc, 16u) ||
        rt_qs_overlap(wo, wm) || rt_qs_overlap(wo, la) || rt_qs_overlap(wo, lb) ||
        (wo != wb && rt_qs_overlap(wo, wb))) {
        RT_QS_ERR("ERR_INVALID_ARG", "QS_SP24_APPLY_LORA: bad slot dtype, size, alignment, or alias");
        return -1;
    }
    RtQsState *qs = rt_qs_ensure(st, errcode, errbuf, errsz);
    if (!qs) return -1;
    uint64_t gx64 = (nm + 255ULL) / 256ULL;
    if (gx64 > 0x7FFFFFFFULL) { RT_QS_ERR("ERR_INVALID_ARG", "QS_SP24_APPLY_LORA: grid overflow"); return -1; }
    CUdeviceptr pwb = wb->dev_ptr, pwm = wm->dev_ptr, pla = la->dev_ptr, plb = lb->dev_ptr, pwo = wo->dev_ptr;
    void *params[] = {&pwb, &pwm, &pla, &plb, &pwo, &N, &K, &R, &scale};
    return rt_qs_launch(st, qs, RT_QS_FN_SP24_APPLY_LORA, (unsigned)gx64, 1u, 256u, params, errcode, errbuf, errsz);
}

/* QS_SP24_MASK_GRAD w_meta grad_dense N K */
static int rt_qs_sp24_mask_grad(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *wm = NULL, *g = NULL;
    int N = 0, K = 0;
    if (!rt_qs_slot(st, a[0], false, &wm) || !rt_qs_slot(st, a[1], false, &g) ||
        !rt_parse_int(a[2], &N) || !rt_parse_int(a[3], &K) ||
        N < 1 || K < 32 || (K & 31) != 0 ||
        (g->dtype != DT_BF16 && g->dtype != DT_F32)) {
        RT_QS_ERR("ERR_INVALID_ARG", "QS_SP24_MASK_GRAD expects w_meta grad(bf16|f32) N K (K%%32==0)");
        return -1;
    }
    uint64_t nk = 0, nm = 0;
    uint64_t npad = (((uint64_t)N + 15ULL) / 16ULL) * 16ULL;
    if (!rt_qs_mul_u64((uint64_t)N, (uint64_t)K, &nk) ||
        !rt_qs_mul_u64(npad >> 1, (uint64_t)(K >> 4), &nm) ||
        !rt_qs_fits(wm, DT_U32, nm, 4u) || !rt_qs_fits(g, g->dtype, nk, 4u) ||
        rt_qs_overlap(wm, g)) {
        RT_QS_ERR("ERR_INVALID_ARG", "QS_SP24_MASK_GRAD: bad slot dtype, size, or overlap");
        return -1;
    }
    RtQsState *qs = rt_qs_ensure(st, errcode, errbuf, errsz);
    if (!qs) return -1;
    uint64_t gx64 = (nm + 255ULL) / 256ULL;
    if (gx64 > 0x7FFFFFFFULL) { RT_QS_ERR("ERR_INVALID_ARG", "QS_SP24_MASK_GRAD: grid overflow"); return -1; }
    CUdeviceptr pwm = wm->dev_ptr, pg = g->dev_ptr;
    void *params[] = {&pwm, &pg, &N, &K};
    int fn = (g->dtype == DT_F32) ? RT_QS_FN_SP24_MASK_F32 : RT_QS_FN_SP24_MASK_BF16;
    return rt_qs_launch(st, qs, fn, (unsigned)gx64, 1u, 256u, params, errcode, errbuf, errsz);
}

/* QS_HESSIAN_ACCUM x H M K : H[K,K] += X^T[K,M] @ X[M,K] via cuBLAS BF16->FP32 Tensor Cores */
static int rt_qs_hessian_accum(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *x = NULL, *H = NULL;
    int M = 0, K = 0;
    uint64_t mk = 0, kk = 0;
    if (!rt_qs_slot(st, a[0], false, &x) || !rt_qs_slot(st, a[1], false, &H) ||
        !rt_parse_int(a[2], &M) || !rt_parse_int(a[3], &K) || M < 1 || K < 1 ||
        !rt_qs_mul_u64((uint64_t)M, (uint64_t)K, &mk) ||
        !rt_qs_mul_u64((uint64_t)K, (uint64_t)K, &kk) ||
        !rt_qs_fits(x, DT_BF16, mk, 4u) || !rt_qs_fits(H, DT_F32, kk, 4u) ||
        rt_qs_overlap(x, H)) {
        RT_QS_ERR("ERR_INVALID_ARG", "QS_HESSIAN_ACCUM: bad slot, dtype, shape, or alias");
        return -1;
    }
    if (!rt_cublas_init(st) || !st->cublas.cublasGemmEx) {
        RT_QS_ERR("ERR_UNSUPPORTED", "QS_HESSIAN_ACCUM requires cuBLAS GemmEx");
        return -1;
    }
    (void)rt_cublas_set_stream(st, st->cu.stream);
    float alpha = 1.0f, beta = 1.0f;
    cublasStatus_t cs = st->cublas.cublasGemmEx(
        st->cublas.handle, CUBLAS_OP_N, CUBLAS_OP_T,
        K, K, M, &alpha,
        (const void *)(uintptr_t)x->dev_ptr, CUDA_R_16BF, K,
        (const void *)(uintptr_t)x->dev_ptr, CUDA_R_16BF, K,
        &beta, (void *)(uintptr_t)H->dev_ptr, CUDA_R_32F, K,
        CUBLAS_COMPUTE_32F, CUBLAS_GEMM_DEFAULT);
    if (cs != CUBLAS_STATUS_SUCCESS) {
        RT_QS_ERR("ERR_CUDA", "QS_HESSIAN_ACCUM cublasGemmEx failed: %d", (int)cs);
        return -1;
    }
    st->cublas_calls++;
    return 1;
}

/* Fast FP32 GEMM helper: uses TF32 Tensor Cores (156 TFLOPS) for large K>=512 matrices when GemmEx is available. */
static cublasStatus_t rt_qs_sgemm_fast(RtState *st, cublasOperation_t opA, cublasOperation_t opB,
                                       int m, int n, int k, float alpha,
                                       CUdeviceptr A, int lda, CUdeviceptr B, int ldb,
                                       float beta, CUdeviceptr C, int ldc, bool allow_tf32) {
    if (allow_tf32 && st->cublas.cublasGemmEx) {
        return st->cublas.cublasGemmEx(
            st->cublas.handle, opA, opB, m, n, k, &alpha,
            (const void *)(uintptr_t)A, CUDA_R_32F, lda,
            (const void *)(uintptr_t)B, CUDA_R_32F, ldb,
            &beta, (void *)(uintptr_t)C, CUDA_R_32F, ldc,
            CUBLAS_COMPUTE_32F_FAST_TF32, CUBLAS_GEMM_DEFAULT);
    }
    return st->cublas.cublasSgemm_v2(
        st->cublas.handle, opA, opB, m, n, k, &alpha,
        (const float *)(uintptr_t)A, lda, (const float *)(uintptr_t)B, ldb,
        &beta, (float *)(uintptr_t)C, ldc);
}

/* Helper: run blocked lower Cholesky in-place on dev matrix A[K,K] (f32 row-major), setting *pd_ok. */
static int rt_qs_blocked_cholesky(RtState *st, RtQsState *qs, CUdeviceptr pA, uint32_t K,
                                  bool *pd_ok, char *errcode, char *errbuf, size_t errsz) {
    uint32_t zero_flag = 0u;
    if (st->cu.cuMemcpyHtoD_v2(qs->small_dev + 8u, &zero_flag, sizeof(zero_flag)) != CUDA_SUCCESS) {
        RT_QS_ERR("ERR_CUDA", "cholesky flag init failed");
        return -1;
    }
    (void)rt_cublas_set_stream(st, st->cu.stream);
    CUdeviceptr pflag = qs->small_dev + 8u;
    for (uint32_t k0 = 0u; k0 < K; k0 += 64u) {
        uint32_t nb = (K - k0 < 64u) ? (K - k0) : 64u;
        void *p1[] = {&pA, &K, &k0, &pflag};
        if (rt_qs_launch(st, qs, RT_QS_FN_CHOL_PANEL, 1u, 1u, 64u, p1, errcode, errbuf, errsz) < 0) return -1;
        if (k0 + nb < K) {
            uint32_t rem = K - (k0 + nb);
            void *p2[] = {&pA, &K, &k0};
            if (rt_qs_launch(st, qs, RT_QS_FN_CHOL_TRSM_R, (unsigned)((rem + 63u) / 64u), 1u, 64u,
                             p2, errcode, errbuf, errsz) < 0) return -1;
            CUdeviceptr pL21 = pA + ((uint64_t)(k0 + nb) * (uint64_t)K + (uint64_t)k0) * 4ULL;
            CUdeviceptr pA22 = pA + ((uint64_t)(k0 + nb) * (uint64_t)K + (uint64_t)(k0 + nb)) * 4ULL;
            uint32_t stp = (rem >= 1024u) ? ((rem + 3u) / 4u) : rem;
            for (uint32_t s0 = 0u; s0 < rem; s0 += stp) {
                uint32_t nr = (rem - s0 < stp) ? (rem - s0) : stp;
                uint32_t nc = s0 + nr;
                CUdeviceptr pLr = pL21 + (uint64_t)s0 * (uint64_t)K * 4ULL;
                CUdeviceptr pCr = pA22 + (uint64_t)s0 * (uint64_t)K * 4ULL;
                cublasStatus_t cs = rt_qs_sgemm_fast(st, CUBLAS_OP_T, CUBLAS_OP_N,
                                                     (int)nc, (int)nr, (int)nb, -1.0f,
                                                     pL21, (int)K, pLr, (int)K, 1.0f, pCr, (int)K, false);
                if (cs != CUBLAS_STATUS_SUCCESS) {
                    RT_QS_ERR("ERR_CUDA", "cholesky trailing SGEMM failed: %d", (int)cs);
                    return -1;
                }
                st->cublas_calls++;
            }
        }
    }
    if (st->cu.cuStreamSynchronize(st->cu.stream) != CUDA_SUCCESS ||
        st->cu.cuMemcpyDtoH_v2(&zero_flag, qs->small_dev + 8u, sizeof(zero_flag)) != CUDA_SUCCESS) {
        RT_QS_ERR("ERR_CUDA", "cholesky flag readback failed");
        return -1;
    }
    *pd_ok = (zero_flag == 0u);
    return 1;
}

/* QS_HESSIAN_CHOLESKY_INV H U K damp_pct */
static int rt_qs_hessian_cholesky_inv(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *H = NULL, *U = NULL;
    int K = 0;
    float damp_pct = 0.01f;
    uint64_t kk = 0, kk_bytes = 0;
    if (!rt_qs_slot(st, a[0], false, &H) || !rt_qs_slot(st, a[1], false, &U) ||
        !rt_parse_int(a[2], &K) || K < 1 || K > 32768 ||
        !rt_qs_parse_f32(a[3], &damp_pct) || damp_pct < 0.0f || damp_pct > 10.0f ||
        !rt_qs_mul_u64((uint64_t)K, (uint64_t)K, &kk) ||
        !rt_qs_mul_u64(kk, 4ULL, &kk_bytes) ||
        !rt_qs_fits(H, DT_F32, kk, 4u) || !rt_qs_fits(U, DT_F32, kk, 4u) ||
        rt_qs_overlap(H, U)) {
        RT_QS_ERR("ERR_INVALID_ARG", "QS_HESSIAN_CHOLESKY_INV expects distinct f32 H[K,K] U[K,K] K damp_pct");
        return -1;
    }
    if (st->cu.is_capturing) {
        RT_QS_ERR("ERR_INVALID_ARG", "QS_HESSIAN_CHOLESKY_INV is synchronous and cannot run inside CUDA Graph capture");
        return -1;
    }
    if (!rt_cublas_init(st)) {
        RT_QS_ERR("ERR_UNSUPPORTED", "QS_HESSIAN_CHOLESKY_INV requires cuBLAS");
        return -1;
    }
    RtQsState *qs = rt_qs_ensure(st, errcode, errbuf, errsz);
    if (!qs) return -1;
    if (!rt_qs_ensure_scratch(st, qs, (size_t)kk_bytes, (size_t)kk_bytes, errcode, errbuf, errsz)) return -1;

    uint32_t uK = (uint32_t)K;
    CUdeviceptr pH = H->dev_ptr, pU = U->dev_ptr;
    CUdeviceptr pL = qs->scratch_a, pX = qs->scratch_b, pSum = qs->small_dev;
    void *pdsum[] = {&pH, &pSum, &uK};
    if (rt_qs_launch(st, qs, RT_QS_FN_DIAG_SUM, 1u, 1u, 256u, pdsum, errcode, errbuf, errsz) < 0) return -1;

    unsigned gx_kk = (unsigned)((kk + 255ULL) / 256ULL);
    bool pd_ok = false;
    float cur_damp = (damp_pct > 0.0f) ? damp_pct : 1e-4f;
    for (int attempt = 0; attempt < 6; ++attempt) {
        void *pdamp[] = {&pH, &pL, &pSum, &uK, &cur_damp};
        if (rt_qs_launch(st, qs, RT_QS_FN_HESSIAN_DAMP, gx_kk, 1u, 256u, pdamp, errcode, errbuf, errsz) < 0) return -1;
        if (rt_qs_blocked_cholesky(st, qs, pL, uK, &pd_ok, errcode, errbuf, errsz) < 0) return -1;
        if (pd_ok) break;
        cur_damp *= 4.0f;
    }
    if (!pd_ok) {
        RT_QS_ERR("ERR_INTERNAL", "QS_HESSIAN_CHOLESKY_INV: Hessian not positive definite even after damping escalation");
        return -1;
    }

    /* Step 2: Solve L @ X = I in-place into pX (lower triangular L_inv, exact IEEE FP32). */
    void *peye[] = {&pX, &uK};
    if (rt_qs_launch(st, qs, RT_QS_FN_SET_EYE, gx_kk, 1u, 256u, peye, errcode, errbuf, errsz) < 0) return -1;
    (void)rt_cublas_set_stream(st, st->cu.stream);
    for (uint32_t k0 = 0u; k0 < uK; k0 += 64u) {
        uint32_t nb = (uK - k0 < 64u) ? (uK - k0) : 64u;
        uint32_t ncols = k0 + nb;
        void *ptl[] = {&pL, &pX, &uK, &k0};
        if (rt_qs_launch(st, qs, RT_QS_FN_TRSM_LEFT, (unsigned)((ncols + 63u) / 64u), 1u, 64u,
                         ptl, errcode, errbuf, errsz) < 0) return -1;
        if (ncols < uK) {
            uint32_t rem = uK - ncols;
            CUdeviceptr pX1 = pX + (uint64_t)k0 * (uint64_t)uK * 4ULL;
            CUdeviceptr pL21 = pL + ((uint64_t)ncols * (uint64_t)uK + (uint64_t)k0) * 4ULL;
            CUdeviceptr pX2 = pX + (uint64_t)ncols * (uint64_t)uK * 4ULL;
            cublasStatus_t cs = rt_qs_sgemm_fast(st, CUBLAS_OP_N, CUBLAS_OP_N,
                                                 (int)ncols, (int)rem, (int)nb, -1.0f,
                                                 pX1, (int)uK, pL21, (int)uK, 1.0f, pX2, (int)uK, false);
            if (cs != CUBLAS_STATUS_SUCCESS) {
                RT_QS_ERR("ERR_CUDA", "L_inv trailing SGEMM failed: %d", (int)cs);
                return -1;
            }
            st->cublas_calls++;
        }
    }

    /* Step 3: Lower triangle of H_inv = L_inv^T @ L_inv into pL (exploiting lower-triangular X: p >= r0, 4.3x fewer FLOPs!). */
    uint32_t strip = (uK >= 1024u) ? ((uK + 7u) / 8u) : uK;
    for (uint32_t r0 = 0u; r0 < uK; r0 += strip) {
        uint32_t nr = (uK - r0 < strip) ? (uK - r0) : strip;
        uint32_t ncols = r0 + nr;
        uint32_t klen = uK - r0;
        CUdeviceptr pA = pX + (uint64_t)r0 * (uint64_t)uK * 4ULL;                      /* X[r0:K, 0:ncols] */
        CUdeviceptr pB = pX + ((uint64_t)r0 * (uint64_t)uK + (uint64_t)r0) * 4ULL;     /* X[r0:K, r0:r0+nr] */
        CUdeviceptr pC = pL + (uint64_t)r0 * (uint64_t)uK * 4ULL;                      /* H_inv[r0:r0+nr, 0:ncols] */
        cublasStatus_t cs = rt_qs_sgemm_fast(st, CUBLAS_OP_N, CUBLAS_OP_T,
                                             (int)ncols, (int)nr, (int)klen, 1.0f,
                                             pA, (int)uK, pB, (int)uK, 0.0f, pC, (int)uK, false);
        if (cs != CUBLAS_STATUS_SUCCESS) {
            RT_QS_ERR("ERR_CUDA", "H_inv SGEMM failed: %d", (int)cs);
            return -1;
        }
        st->cublas_calls++;
    }

    /* Step 4: L2 = chol(H_inv), then U = L2^T (upper triangular with U^T U = H_inv). */
    if (rt_qs_blocked_cholesky(st, qs, pL, uK, &pd_ok, errcode, errbuf, errsz) < 0) return -1;
    if (!pd_ok) {
        RT_QS_ERR("ERR_INTERNAL", "QS_HESSIAN_CHOLESKY_INV: H_inv Cholesky failed");
        return -1;
    }
    unsigned gt = (unsigned)((uK + 31u) / 32u);
    void *ptr[] = {&pL, &pU, &uK};
    return rt_qs_launch(st, qs, RT_QS_FN_TRANSPOSE, gt, gt, 256u, ptr, errcode, errbuf, errsz);
}

/* QS_GPTQ_COL_UPDATE w_work u_mat codes scales err_blk N K col_off mse_grid */
static int rt_qs_gptq_col_update(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *ww = NULL, *um = NULL, *cd = NULL, *sc = NULL, *eb = NULL;
    int N = 0, K = 0, col_off = 0, mse_grid = 0;
    uint64_t nk = 0, kk = 0, nc = 0, ns = 0, ne = 0;
    if (!rt_qs_slot(st, a[0], false, &ww) || !rt_qs_slot(st, a[1], false, &um) ||
        !rt_qs_slot(st, a[2], false, &cd) || !rt_qs_slot(st, a[3], false, &sc) ||
        !rt_qs_slot(st, a[4], false, &eb) ||
        !rt_parse_int(a[5], &N) || !rt_parse_int(a[6], &K) ||
        !rt_parse_int(a[7], &col_off) || !rt_parse_int(a[8], &mse_grid) ||
        N < 1 || K < 128 || (K & 127) != 0 || col_off < 0 || (col_off & 127) != 0 ||
        (int64_t)col_off + 128 > (int64_t)K || mse_grid < 0 || mse_grid > 12 ||
        !rt_qs_mul_u64((uint64_t)N, (uint64_t)K, &nk) ||
        !rt_qs_mul_u64((uint64_t)K, (uint64_t)K, &kk) ||
        !rt_qs_mul_u64((uint64_t)N, (uint64_t)(K >> 3), &nc) ||
        !rt_qs_mul_u64((uint64_t)N, (uint64_t)(K >> 7), &ns) ||
        !rt_qs_mul_u64((uint64_t)N, 128ULL, &ne) ||
        !rt_qs_fits(ww, DT_F32, nk, 16u) || !rt_qs_fits(um, DT_F32, kk, 16u) ||
        !rt_qs_fits(cd, DT_U32, nc, 4u) || !rt_qs_fits(sc, DT_F32, ns, 4u) ||
        !rt_qs_fits(eb, DT_F32, ne, 4u) ||
        rt_qs_overlap(ww, um) ||
        rt_qs_overlap(cd, ww) || rt_qs_overlap(cd, um) || rt_qs_overlap(cd, sc) || rt_qs_overlap(cd, eb) ||
        rt_qs_overlap(sc, ww) || rt_qs_overlap(sc, um) || rt_qs_overlap(sc, eb) ||
        rt_qs_overlap(eb, ww) || rt_qs_overlap(eb, um)) {
        RT_QS_ERR("ERR_INVALID_ARG", "QS_GPTQ_COL_UPDATE: bad slot, dtype, alignment, shape, or alias");
        return -1;
    }
    RtQsState *qs = rt_qs_ensure(st, errcode, errbuf, errsz);
    if (!qs) return -1;
    CUdeviceptr pw = ww->dev_ptr, pu = um->dev_ptr, pc = cd->dev_ptr, ps = sc->dev_ptr, pe = eb->dev_ptr;
    uint32_t uN = (uint32_t)N, uK = (uint32_t)K, uOff = (uint32_t)col_off, uGrid = (uint32_t)mse_grid;
    void *params[] = {&pw, &pu, &pc, &ps, &pe, &uN, &uK, &uOff, &uGrid};
    return rt_qs_launch(st, qs, RT_QS_FN_GPTQ_BLK128, (unsigned)((uN + 3u) / 4u), 1u, 128u, params, errcode, errbuf, errsz);
}

/* QS_GPTQ_QUANT_W4 w_bf16 u_mat|0 codes scales N K group mse_grid */
static int rt_qs_gptq_quant_w4(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *wb = NULL, *um = NULL, *cd = NULL, *sc = NULL;
    int N = 0, K = 0, grp = 0, mse_grid = 0;
    uint64_t nk = 0, kk = 0, nc = 0, ns = 0, ww_bytes = 0, eb_bytes = 0;
    if (!rt_qs_slot(st, a[0], false, &wb) || !rt_qs_slot(st, a[1], true, &um) ||
        !rt_qs_slot(st, a[2], false, &cd) || !rt_qs_slot(st, a[3], false, &sc) ||
        !rt_parse_int(a[4], &N) || !rt_parse_int(a[5], &K) ||
        !rt_parse_int(a[6], &grp) || !rt_parse_int(a[7], &mse_grid) ||
        N < 1 || K < 128 || (K & 127) != 0 || grp != 128 || mse_grid < 0 || mse_grid > 12 ||
        !rt_qs_mul_u64((uint64_t)N, (uint64_t)K, &nk) ||
        !rt_qs_mul_u64((uint64_t)K, (uint64_t)K, &kk) ||
        !rt_qs_mul_u64((uint64_t)N, (uint64_t)(K >> 3), &nc) ||
        !rt_qs_mul_u64((uint64_t)N, (uint64_t)(K >> 7), &ns) ||
        !rt_qs_mul_u64(nk, 4ULL, &ww_bytes) ||
        !rt_qs_mul_u64((uint64_t)N, 512ULL, &eb_bytes) ||
        !rt_qs_fits(wb, DT_BF16, nk, 8u) || (um && !rt_qs_fits(um, DT_F32, kk, 16u)) ||
        !rt_qs_fits(cd, DT_U32, nc, 4u) || !rt_qs_fits(sc, DT_F32, ns, 4u) ||
        rt_qs_overlap(cd, wb) || (um && rt_qs_overlap(cd, um)) || rt_qs_overlap(cd, sc) ||
        rt_qs_overlap(sc, wb) || (um && rt_qs_overlap(sc, um))) {
        RT_QS_ERR("ERR_INVALID_ARG", "QS_GPTQ_QUANT_W4: bad slot, dtype, alignment, shape (group=128), or alias");
        return -1;
    }
    RtQsState *qs = rt_qs_ensure(st, errcode, errbuf, errsz);
    if (!qs) return -1;
    if (!um) {
        /* Fast single-pass W4A16 RTN g128 path (1 warp = 1 group of 128). */
        CUdeviceptr pwb = wb->dev_ptr, pc = cd->dev_ptr, ps = sc->dev_ptr;
        uint32_t uN = (uint32_t)N, uK = (uint32_t)K;
        uint64_t gx64 = (ns + 7ULL) / 8ULL;
        if (gx64 > 0x7FFFFFFFULL) { RT_QS_ERR("ERR_INVALID_ARG", "QS_GPTQ_QUANT_W4: grid overflow"); return -1; }
        void *prtn[] = {&pwb, &pc, &ps, &uN, &uK};
        return rt_qs_launch(st, qs, RT_QS_FN_QUANT_W4_RTN, (unsigned)gx64, 1u, 256u, prtn, errcode, errbuf, errsz);
    }
    if (!rt_cublas_init(st)) {
        RT_QS_ERR("ERR_UNSUPPORTED", "QS_GPTQ_QUANT_W4 requires cuBLAS");
        return -1;
    }
    uint64_t gx_cv64 = (nk + 255ULL) / 256ULL;
    if (gx_cv64 > 0x7FFFFFFFULL) { RT_QS_ERR("ERR_INVALID_ARG", "QS_GPTQ_QUANT_W4: grid overflow"); return -1; }
    if (!rt_qs_ensure_scratch(st, qs, (size_t)ww_bytes, (size_t)eb_bytes, errcode, errbuf, errsz)) return -1;

    CUdeviceptr pwb = wb->dev_ptr, pww = qs->scratch_a, peb = qs->scratch_b;
    CUdeviceptr pu = um->dev_ptr, pc = cd->dev_ptr, ps = sc->dev_ptr;
    unsigned gx_cv = (unsigned)gx_cv64;
    void *pcv[] = {&pwb, &pww, &nk};
    if (rt_qs_launch(st, qs, RT_QS_FN_BF16_TO_F32, gx_cv, 1u, 256u, pcv, errcode, errbuf, errsz) < 0) return -1;

    (void)rt_cublas_set_stream(st, st->cu.stream);
    uint32_t uN = (uint32_t)N, uK = (uint32_t)K, uGrid = (uint32_t)mse_grid;
    for (uint32_t col_off = 0u; col_off < uK; col_off += 128u) {
        void *pb[] = {&pww, &pu, &pc, &ps, &peb, &uN, &uK, &col_off, &uGrid};
        if (rt_qs_launch(st, qs, RT_QS_FN_GPTQ_BLK128, (unsigned)((uN + 3u) / 4u), 1u, 128u,
                         pb, errcode, errbuf, errsz) < 0) return -1;
        if (col_off + 128u < uK) {
            uint32_t rem = uK - (col_off + 128u);
            CUdeviceptr pU12 = pu + ((uint64_t)col_off * (uint64_t)uK + (uint64_t)(col_off + 128u)) * 4ULL;
            CUdeviceptr pW2  = pww + (uint64_t)(col_off + 128u) * 4ULL;
            cublasStatus_t cs = rt_qs_sgemm_fast(st, CUBLAS_OP_N, CUBLAS_OP_N,
                                                 (int)rem, (int)uN, 128, -1.0f,
                                                 pU12, (int)uK, peb, 128, 1.0f, pW2, (int)uK, false);
            if (cs != CUBLAS_STATUS_SUCCESS) {
                RT_QS_ERR("ERR_CUDA", "QS_GPTQ_QUANT_W4 trailing SGEMM failed: %d", (int)cs);
                return -1;
            }
            st->cublas_calls++;
        }
    }
    return 1;
}

/* QS_AWQ_SCALE_WEIGHT w_in act_norm w_out inv_scale N K alpha */
static int rt_qs_awq_scale_weight(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *win = NULL, *an = NULL, *wout = NULL, *invs = NULL;
    int N = 0, K = 0;
    float alpha = 0.5f;
    uint64_t nk = 0;
    if (!rt_qs_slot(st, a[0], false, &win) || !rt_qs_slot(st, a[1], false, &an) ||
        !rt_qs_slot(st, a[2], false, &wout) || !rt_qs_slot(st, a[3], false, &invs) ||
        !rt_parse_int(a[4], &N) || !rt_parse_int(a[5], &K) ||
        !rt_qs_parse_f32(a[6], &alpha) || N < 1 || K < 1 || alpha < 0.0f || alpha > 2.0f ||
        !rt_qs_mul_u64((uint64_t)N, (uint64_t)K, &nk) ||
        !rt_qs_fits(win, DT_BF16, nk, 2u) || !rt_qs_fits(an, DT_F32, (uint64_t)K, 4u) ||
        !rt_qs_fits(wout, DT_BF16, nk, 2u) || !rt_qs_fits(invs, DT_F32, (uint64_t)K, 4u) ||
        rt_qs_overlap(wout, an) || rt_qs_overlap(wout, invs) || rt_qs_overlap(invs, an) ||
        rt_qs_overlap(invs, win) || (wout != win && rt_qs_overlap(wout, win))) {
        RT_QS_ERR("ERR_INVALID_ARG", "QS_AWQ_SCALE_WEIGHT: bad slot, dtype, shape, alpha, or alias");
        return -1;
    }
    uint64_t gx64 = (nk + 255ULL) / 256ULL;
    if (gx64 > 0x7FFFFFFFULL) { RT_QS_ERR("ERR_INVALID_ARG", "QS_AWQ_SCALE_WEIGHT: grid overflow"); return -1; }
    RtQsState *qs = rt_qs_ensure(st, errcode, errbuf, errsz);
    if (!qs) return -1;
    if (!rt_qs_ensure_scratch(st, qs, (size_t)K * 4u, 0u, errcode, errbuf, errsz)) return -1;
    CUdeviceptr pan = an->dev_ptr, psc = qs->scratch_a, pinv = invs->dev_ptr;
    CUdeviceptr pwi = win->dev_ptr, pwo = wout->dev_ptr;
    uint32_t uN = (uint32_t)N, uK = (uint32_t)K;
    void *p1[] = {&pan, &psc, &pinv, &uK, &alpha};
    if (rt_qs_launch(st, qs, RT_QS_FN_AWQ_SCALES, 1u, 1u, 256u, p1, errcode, errbuf, errsz) < 0) return -1;
    void *p2[] = {&pwi, &psc, &pwo, &uN, &uK};
    return rt_qs_launch(st, qs, RT_QS_FN_AWQ_APPLY_W, (unsigned)gx64, 1u, 256u, p2, errcode, errbuf, errsz);
}

/* QS_AWQ_FOLD_NORM norm_in inv_scale norm_out K */
static int rt_qs_awq_fold_norm(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *ni = NULL, *invs = NULL, *no = NULL;
    int K = 0;
    if (!rt_qs_slot(st, a[0], false, &ni) || !rt_qs_slot(st, a[1], false, &invs) ||
        !rt_qs_slot(st, a[2], false, &no) || !rt_parse_int(a[3], &K) || K < 1 ||
        !rt_qs_fits(ni, DT_BF16, (uint64_t)K, 2u) || !rt_qs_fits(invs, DT_F32, (uint64_t)K, 4u) ||
        !rt_qs_fits(no, DT_BF16, (uint64_t)K, 2u) ||
        rt_qs_overlap(no, invs) || (no != ni && rt_qs_overlap(no, ni))) {
        RT_QS_ERR("ERR_INVALID_ARG", "QS_AWQ_FOLD_NORM: bad slot, dtype, K, or alias");
        return -1;
    }
    RtQsState *qs = rt_qs_ensure(st, errcode, errbuf, errsz);
    if (!qs) return -1;
    CUdeviceptr pni = ni->dev_ptr, pinv = invs->dev_ptr, pno = no->dev_ptr;
    uint32_t uK = (uint32_t)K;
    void *params[] = {&pni, &pinv, &pno, &uK};
    return rt_qs_launch(st, qs, RT_QS_FN_AWQ_FOLD_NORM, (unsigned)((uK + 255u) / 256u), 1u, 256u, params, errcode, errbuf, errsz);
}

/* QS_QUANT_MXFP4 w_in blocks scales N K */
static int rt_qs_quant_mxfp4(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *win = NULL, *blk = NULL, *sc = NULL;
    int N = 0, K = 0;
    uint64_t nk = 0, nb = 0, ns = 0;
    if (!rt_qs_slot(st, a[0], false, &win) || !rt_qs_slot(st, a[1], false, &blk) ||
        !rt_qs_slot(st, a[2], false, &sc) ||
        !rt_parse_int(a[3], &N) || !rt_parse_int(a[4], &K) ||
        N < 1 || K < 32 || (K & 31) != 0 ||
        !rt_qs_mul_u64((uint64_t)N, (uint64_t)K, &nk) ||
        !rt_qs_mul_u64((uint64_t)N, (uint64_t)(K >> 1), &nb) ||
        !rt_qs_mul_u64((uint64_t)N, (uint64_t)(K >> 5), &ns) ||
        !rt_qs_fits(win, DT_BF16, nk, 16u) || !rt_qs_fits(blk, DT_U8, nb, 16u) ||
        !rt_qs_fits(sc, DT_U8, ns, 1u) ||
        rt_qs_overlap(blk, win) || rt_qs_overlap(sc, win) || rt_qs_overlap(blk, sc)) {
        RT_QS_ERR("ERR_INVALID_ARG", "QS_QUANT_MXFP4 expects bf16 w_in[N,K], u8 blocks[N,K/2], u8 scales[N,K/32] (K%%32==0)");
        return -1;
    }
    RtQsState *qs = rt_qs_ensure(st, errcode, errbuf, errsz);
    if (!qs) return -1;
    uint64_t gx64 = (ns + 7ULL) / 8ULL; /* 8 warps = 8 blocks of 32 per CTA */
    if (gx64 > 0x7FFFFFFFULL) { RT_QS_ERR("ERR_INVALID_ARG", "QS_QUANT_MXFP4: grid overflow"); return -1; }
    CUdeviceptr pw = win->dev_ptr, pb = blk->dev_ptr, ps = sc->dev_ptr;
    uint32_t uN = (uint32_t)N, uK = (uint32_t)K;
    void *params[] = {&pw, &pb, &ps, &uN, &uK};
    return rt_qs_launch(st, qs, RT_QS_FN_QUANT_MXFP4, (unsigned)gx64, 1u, 256u, params, errcode, errbuf, errsz);
}

/* QS_QUANT_NVFP4 w_in w_u8 s1_u8 s2_f32 N K */
static int rt_qs_quant_nvfp4(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *win = NULL, *wu = NULL, *s1 = NULL, *s2 = NULL;
    int N = 0, K = 0;
    uint64_t nk = 0, nb = 0, ns1 = 0;
    if (!rt_qs_slot(st, a[0], false, &win) || !rt_qs_slot(st, a[1], false, &wu) ||
        !rt_qs_slot(st, a[2], false, &s1) || !rt_qs_slot(st, a[3], false, &s2) ||
        !rt_parse_int(a[4], &N) || !rt_parse_int(a[5], &K) ||
        N < 1 || K < 16 || (K & 15) != 0 ||
        !rt_qs_mul_u64((uint64_t)N, (uint64_t)K, &nk) ||
        !rt_qs_mul_u64((uint64_t)N, (uint64_t)(K >> 1), &nb) ||
        !rt_qs_mul_u64((uint64_t)N, (uint64_t)(K >> 4), &ns1) ||
        !rt_qs_fits(win, DT_BF16, nk, 16u) || !rt_qs_fits(wu, DT_U8, nb, 8u) ||
        !rt_qs_fits(s1, DT_U8, ns1, 1u) || !rt_qs_fits(s2, DT_F32, 1u, 4u) ||
        rt_qs_overlap(wu, win) || rt_qs_overlap(s1, win) || rt_qs_overlap(s2, win) ||
        rt_qs_overlap(wu, s1) || rt_qs_overlap(wu, s2) || rt_qs_overlap(s1, s2)) {
        RT_QS_ERR("ERR_INVALID_ARG", "QS_QUANT_NVFP4 expects bf16 w_in[N,K], u8 w[N,K/2], u8 s1[N,K/16], f32 s2[1] (K%%16==0)");
        return -1;
    }
    RtQsState *qs = rt_qs_ensure(st, errcode, errbuf, errsz);
    if (!qs) return -1;
    if (st->cu.cuMemsetD32Async(qs->small_dev + 16u, 0u, 1u, st->cu.stream) != CUDA_SUCCESS) {
        RT_QS_ERR("ERR_CUDA", "QS_QUANT_NVFP4 memset failed");
        return -1;
    }
    CUdeviceptr pw = win->dev_ptr, pwu = wu->dev_ptr, ps1 = s1->dev_ptr, ps2 = s2->dev_ptr;
    CUdeviceptr pamax = qs->small_dev + 16u;
    void *p1[] = {&pw, &pamax, &nk};
    if (rt_qs_launch(st, qs, RT_QS_FN_TENSOR_AMAX, 256u, 1u, 256u, p1, errcode, errbuf, errsz) < 0) return -1;
    void *p2[] = {&pamax, &ps2};
    if (rt_qs_launch(st, qs, RT_QS_FN_NVFP4_SET_S2, 1u, 1u, 1u, p2, errcode, errbuf, errsz) < 0) return -1;
    uint64_t gx64 = (ns1 + 15ULL) / 16ULL; /* 16 half-warps = 16 blocks of 16 per CTA */
    if (gx64 > 0x7FFFFFFFULL) { RT_QS_ERR("ERR_INVALID_ARG", "QS_QUANT_NVFP4: grid overflow"); return -1; }
    uint32_t uN = (uint32_t)N, uK = (uint32_t)K;
    void *p3[] = {&pw, &pwu, &ps1, &ps2, &uN, &uK};
    return rt_qs_launch(st, qs, RT_QS_FN_QUANT_NVFP4, (unsigned)gx64, 1u, 256u, p3, errcode, errbuf, errsz);
}

/* QS_MXFP4_GEMV_BF16 x blocks scales res|0 out M N K */
static int rt_qs_mxfp4_gemv(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *x = NULL, *blk = NULL, *sc = NULL, *res = NULL, *out = NULL;
    int M = 0, N = 0, K = 0;
    uint64_t mk = 0, mn = 0, nb = 0, ns = 0;
    if (!rt_qs_slot(st, a[0], false, &x) || !rt_qs_slot(st, a[1], false, &blk) ||
        !rt_qs_slot(st, a[2], false, &sc) || !rt_qs_slot(st, a[3], true, &res) ||
        !rt_qs_slot(st, a[4], false, &out) ||
        !rt_parse_int(a[5], &M) || !rt_parse_int(a[6], &N) || !rt_parse_int(a[7], &K) ||
        M < 1 || M > 64 || N < 1 || K < 32 || (K & 31) != 0) {
        RT_QS_ERR("ERR_INVALID_ARG", "QS_MXFP4_GEMV_BF16 expects x blocks scales res|0 out M(1..64) N K(K%%32==0)");
        return -1;
    }
    if (M > 8 && ((K & 63) != 0 || (N & 7) != 0)) {
        RT_QS_ERR("ERR_INVALID_ARG", "QS_MXFP4_GEMV_BF16 for M>8 requires N%%8==0 and K%%64==0");
        return -1;
    }
    if (!rt_qs_mul_u64((uint64_t)M, (uint64_t)K, &mk) ||
        !rt_qs_mul_u64((uint64_t)M, (uint64_t)N, &mn) ||
        !rt_qs_mul_u64((uint64_t)N, (uint64_t)(K >> 1), &nb) ||
        !rt_qs_mul_u64((uint64_t)N, (uint64_t)(K >> 5), &ns) ||
        !rt_qs_fits(x, DT_BF16, mk, 16u) || !rt_qs_fits(blk, DT_U8, nb, 16u) ||
        !rt_qs_fits(sc, DT_U8, ns, 1u) || !rt_qs_fits(out, DT_BF16, mn, 2u) ||
        (res && !rt_qs_fits(res, DT_BF16, mn, 2u)) ||
        rt_qs_overlap(out, x) || rt_qs_overlap(out, blk) || rt_qs_overlap(out, sc) ||
        (res && res != out && rt_qs_overlap(out, res))) {
        RT_QS_ERR("ERR_INVALID_ARG", "QS_MXFP4_GEMV_BF16: bad slot dtype, size, alignment, or alias");
        return -1;
    }
    RtQsState *qs = rt_qs_ensure(st, errcode, errbuf, errsz);
    if (!qs) return -1;
    uint64_t cap_hs[5] = {0};
    for (int i = 0; i < 5; ++i) (void)rt_parse_u64(a[i], &cap_hs[i]);
    if (!rt_cuda_flash_capture_slots(st, cap_hs, 5, errcode, errbuf, errsz)) return -1;
    CUdeviceptr px = x->dev_ptr, pb = blk->dev_ptr, ps = sc->dev_ptr;
    CUdeviceptr pr = res ? res->dev_ptr : 0, po = out->dev_ptr;
    uint32_t uM = (uint32_t)M, uN = (uint32_t)N, uK = (uint32_t)K;
    if (uM == 1u) {
        void *params[] = {&px, &pb, &ps, &pr, &po, &uN, &uK};
        return rt_qs_launch(st, qs, RT_QS_FN_MXFP4_GEMV_M1, (unsigned)((uN + 3u) / 4u), 1u, 128u, params, errcode, errbuf, errsz);
    }
    if (uM <= 8u) {
        void *params[] = {&px, &pb, &ps, &pr, &po, &uM, &uN, &uK};
        return rt_qs_launch(st, qs, RT_QS_FN_MXFP4_GEMV_M8, (unsigned)((uN + 3u) / 4u), 1u, 128u, params, errcode, errbuf, errsz);
    }
    void *params[] = {&px, &pb, &ps, &pr, &po, &uM, &uN, &uK};
    unsigned gx = (unsigned)((uN + 31u) / 32u);
    if (uM <= 16u) {
        return rt_qs_launch(st, qs, RT_QS_FN_MXFP4_GEMM_M16, gx, 1u, 128u, params, errcode, errbuf, errsz);
    }
    unsigned gy = (unsigned)((uM + 31u) / 32u);
    return rt_qs_launch(st, qs, RT_QS_FN_MXFP4_GEMM_M32, gx, gy, 128u, params, errcode, errbuf, errsz);
}

/* QS_EVAL_LOGITS ref_logits cand_logits targets out_metrics T V */
static int rt_qs_eval_logits(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *rl = NULL, *cl = NULL, *tg = NULL, *om = NULL;
    int T = 0, V = 0;
    uint64_t tv = 0, t4 = 0;
    if (!rt_qs_slot(st, a[0], false, &rl) || !rt_qs_slot(st, a[1], false, &cl) ||
        !rt_qs_slot(st, a[2], false, &tg) || !rt_qs_slot(st, a[3], false, &om) ||
        !rt_parse_int(a[4], &T) || !rt_parse_int(a[5], &V) || T < 1 || T > 0x3FFFFFFF || V < 1 ||
        (rl->dtype != DT_F32 && rl->dtype != DT_BF16) ||
        (cl->dtype != DT_F32 && cl->dtype != DT_BF16) ||
        !rt_qs_mul_u64((uint64_t)T, (uint64_t)V, &tv) ||
        !rt_qs_mul_u64((uint64_t)T, 4ULL, &t4) ||
        !rt_qs_fits(rl, rl->dtype, tv, 2u) || !rt_qs_fits(cl, cl->dtype, tv, 2u) ||
        !rt_qs_fits(tg, DT_I32, (uint64_t)T, 4u) || !rt_qs_fits(om, DT_F32, t4, 4u) ||
        rt_qs_overlap(om, rl) || rt_qs_overlap(om, cl) || rt_qs_overlap(om, tg)) {
        RT_QS_ERR("ERR_INVALID_ARG", "QS_EVAL_LOGITS: bad slot, dtype, shape, or alias");
        return -1;
    }
    RtQsState *qs = rt_qs_ensure(st, errcode, errbuf, errsz);
    if (!qs) return -1;
    CUdeviceptr pr = rl->dev_ptr, pc = cl->dev_ptr, pt = tg->dev_ptr, po = om->dev_ptr;
    uint32_t uT = (uint32_t)T, uV = (uint32_t)V;
    uint32_t rf = (rl->dtype == DT_F32) ? 1u : 0u, cf = (cl->dtype == DT_F32) ? 1u : 0u;
    void *params[] = {&pr, &pc, &pt, &po, &uT, &uV, &rf, &cf};
    return rt_qs_launch(st, qs, RT_QS_FN_EVAL_LOGITS, (unsigned)uT, 1u, 256u, params, errcode, errbuf, errsz);
}

/* QS_KL_DISTILL_BWD student_logits teacher_logits targets d_logits out_loss T V kl_weight total_valid */
static int rt_qs_kl_distill_bwd(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *sl = NULL, *tl = NULL, *tg = NULL, *dl = NULL, *ol = NULL;
    int T = 0, V = 0, tvalid = 0;
    float kl_w = 0.7f;
    uint64_t tv = 0;
    if (!rt_qs_slot(st, a[0], false, &sl) || !rt_qs_slot(st, a[1], false, &tl) ||
        !rt_qs_slot(st, a[2], false, &tg) || !rt_qs_slot(st, a[3], false, &dl) ||
        !rt_qs_slot(st, a[4], false, &ol) ||
        !rt_parse_int(a[5], &T) || !rt_parse_int(a[6], &V) ||
        !rt_qs_parse_f32(a[7], &kl_w) || !rt_parse_int(a[8], &tvalid) ||
        T < 1 || V < 1 || tvalid < 1 || kl_w < 0.0f || kl_w > 1.0f ||
        (sl->dtype != DT_F32 && sl->dtype != DT_BF16) ||
        (tl->dtype != DT_F32 && tl->dtype != DT_BF16) ||
        (dl->dtype != DT_F32 && dl->dtype != DT_BF16) ||
        !rt_qs_mul_u64((uint64_t)T, (uint64_t)V, &tv) ||
        !rt_qs_fits(sl, sl->dtype, tv, 2u) || !rt_qs_fits(tl, tl->dtype, tv, 2u) ||
        !rt_qs_fits(tg, DT_I32, (uint64_t)T, 4u) || !rt_qs_fits(dl, dl->dtype, tv, 2u) ||
        !rt_qs_fits(ol, DT_F32, (uint64_t)T, 4u) ||
        rt_qs_overlap(dl, tl) || rt_qs_overlap(dl, tg) || rt_qs_overlap(dl, ol) ||
        (dl != sl && rt_qs_overlap(dl, sl)) ||
        (dl == sl && dl->dtype != sl->dtype) ||
        rt_qs_overlap(ol, sl) || rt_qs_overlap(ol, tl) || rt_qs_overlap(ol, tg)) {
        RT_QS_ERR("ERR_INVALID_ARG", "QS_KL_DISTILL_BWD: bad slot, dtype, shape, kl_w, or alias");
        return -1;
    }
    RtQsState *qs = rt_qs_ensure(st, errcode, errbuf, errsz);
    if (!qs) return -1;
    CUdeviceptr ps = sl->dev_ptr, pt = tl->dev_ptr, ptg = tg->dev_ptr, pd = dl->dev_ptr, po = ol->dev_ptr;
    uint32_t uT = (uint32_t)T, uV = (uint32_t)V;
    uint32_t sf = (sl->dtype == DT_F32) ? 1u : 0u;
    uint32_t tf = (tl->dtype == DT_F32) ? 1u : 0u;
    uint32_t df = (dl->dtype == DT_F32) ? 1u : 0u;
    float inv_tv = 1.0f / (float)tvalid;
    void *params[] = {&ps, &pt, &ptg, &pd, &po, &uT, &uV, &sf, &tf, &df, &kl_w, &inv_tv};
    return rt_qs_launch(st, qs, RT_QS_FN_KL_DISTILL_BWD, (unsigned)uT, 1u, 256u, params, errcode, errbuf, errsz);
}

static void rt_cuda_qs_prepare_capture(RtState *st) {
    char ec[64] = {0}, eb[128] = {0};
    if (rt_qs_supported(st)) (void)rt_qs_ensure(st, ec, eb, sizeof(eb));
}

/* Returns 1 handled OK, -1 handled error, 0 not a QS_ verb. */
static int rt_cuda_qs_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                   char *payload, size_t psz, char *errcode, char *errbuf, size_t errsz) {
    if (strncmp(verb, "QS_", 3) != 0) return 0;
    payload[0] = '\0';
    if (!rt_qs_supported(st)) {
        RT_QS_ERR("ERR_UNSUPPORTED", "QS kernels require a real NVIDIA CUDA device with sm_80 or newer");
        return -1;
    }
    char **a = toks + 3;
    int nargs = ntoks - 3;
    if (strcmp(verb, "QS_PREPARE") == 0) {
        if (nargs != 0) { RT_QS_ERR("ERR_PARSE", "QS_PREPARE expects 0 args"); return -1; }
        if (!rt_qs_ensure(st, errcode, errbuf, errsz)) return -1;
        (void)rt_cublas_init(st);
        snprintf(payload, psz, "ready");
        return 1;
    }
    if (strcmp(verb, "QS_ACCUM_L2_SQ") == 0) {
        if (nargs != 4) { RT_QS_ERR("ERR_PARSE", "QS_ACCUM_L2_SQ expects 4 args"); return -1; }
        return rt_qs_accum_l2_sq(st, a, errcode, errbuf, errsz);
    }
    if (strcmp(verb, "QS_COL_SQRT") == 0) {
        if (nargs != 4) { RT_QS_ERR("ERR_PARSE", "QS_COL_SQRT expects 4 args"); return -1; }
        return rt_qs_col_sqrt(st, a, errcode, errbuf, errsz);
    }
    if (strcmp(verb, "QS_WANDA_24_PRUNE_COMPRESS") == 0) {
        if (nargs != 6) { RT_QS_ERR("ERR_PARSE", "QS_WANDA_24_PRUNE_COMPRESS expects 6 args"); return -1; }
        return rt_qs_wanda_24(st, a, errcode, errbuf, errsz);
    }
    if (strcmp(verb, "QS_SP24_APPLY_LORA") == 0) {
        if (nargs != 9) { RT_QS_ERR("ERR_PARSE", "QS_SP24_APPLY_LORA expects 9 args"); return -1; }
        return rt_qs_sp24_apply_lora(st, a, errcode, errbuf, errsz);
    }
    if (strcmp(verb, "QS_SP24_MASK_GRAD") == 0) {
        if (nargs != 4) { RT_QS_ERR("ERR_PARSE", "QS_SP24_MASK_GRAD expects 4 args"); return -1; }
        return rt_qs_sp24_mask_grad(st, a, errcode, errbuf, errsz);
    }
    if (strcmp(verb, "QS_HESSIAN_ACCUM") == 0) {
        if (nargs != 4) { RT_QS_ERR("ERR_PARSE", "QS_HESSIAN_ACCUM expects 4 args"); return -1; }
        return rt_qs_hessian_accum(st, a, errcode, errbuf, errsz);
    }
    if (strcmp(verb, "QS_HESSIAN_CHOLESKY_INV") == 0) {
        if (nargs != 4) { RT_QS_ERR("ERR_PARSE", "QS_HESSIAN_CHOLESKY_INV expects 4 args"); return -1; }
        return rt_qs_hessian_cholesky_inv(st, a, errcode, errbuf, errsz);
    }
    if (strcmp(verb, "QS_GPTQ_COL_UPDATE") == 0) {
        if (nargs != 9) { RT_QS_ERR("ERR_PARSE", "QS_GPTQ_COL_UPDATE expects 9 args"); return -1; }
        return rt_qs_gptq_col_update(st, a, errcode, errbuf, errsz);
    }
    if (strcmp(verb, "QS_GPTQ_QUANT_W4") == 0) {
        if (nargs != 8) { RT_QS_ERR("ERR_PARSE", "QS_GPTQ_QUANT_W4 expects 8 args"); return -1; }
        return rt_qs_gptq_quant_w4(st, a, errcode, errbuf, errsz);
    }
    if (strcmp(verb, "QS_AWQ_SCALE_WEIGHT") == 0) {
        if (nargs != 7) { RT_QS_ERR("ERR_PARSE", "QS_AWQ_SCALE_WEIGHT expects 7 args"); return -1; }
        return rt_qs_awq_scale_weight(st, a, errcode, errbuf, errsz);
    }
    if (strcmp(verb, "QS_AWQ_FOLD_NORM") == 0) {
        if (nargs != 4) { RT_QS_ERR("ERR_PARSE", "QS_AWQ_FOLD_NORM expects 4 args"); return -1; }
        return rt_qs_awq_fold_norm(st, a, errcode, errbuf, errsz);
    }
    if (strcmp(verb, "QS_QUANT_MXFP4") == 0) {
        if (nargs != 5) { RT_QS_ERR("ERR_PARSE", "QS_QUANT_MXFP4 expects 5 args"); return -1; }
        return rt_qs_quant_mxfp4(st, a, errcode, errbuf, errsz);
    }
    if (strcmp(verb, "QS_QUANT_NVFP4") == 0) {
        if (nargs != 6) { RT_QS_ERR("ERR_PARSE", "QS_QUANT_NVFP4 expects 6 args"); return -1; }
        return rt_qs_quant_nvfp4(st, a, errcode, errbuf, errsz);
    }
    if (strcmp(verb, "QS_MXFP4_GEMV_BF16") == 0) {
        if (nargs != 8) { RT_QS_ERR("ERR_PARSE", "QS_MXFP4_GEMV_BF16 expects 8 args"); return -1; }
        return rt_qs_mxfp4_gemv(st, a, errcode, errbuf, errsz);
    }
    if (strcmp(verb, "QS_EVAL_LOGITS") == 0) {
        if (nargs != 6) { RT_QS_ERR("ERR_PARSE", "QS_EVAL_LOGITS expects 6 args"); return -1; }
        return rt_qs_eval_logits(st, a, errcode, errbuf, errsz);
    }
    if (strcmp(verb, "QS_KL_DISTILL_BWD") == 0) {
        if (nargs != 9) { RT_QS_ERR("ERR_PARSE", "QS_KL_DISTILL_BWD expects 9 args"); return -1; }
        return rt_qs_kl_distill_bwd(st, a, errcode, errbuf, errsz);
    }
    RT_QS_ERR("ERR_PARSE", "unknown QS verb");
    return -1;
}

#endif /* ALIEN_ML_RT_CUDA_QUANT_SUITE_H */
