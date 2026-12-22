#ifndef ALIEN_ML_RT_CUDA_QUANT_SUITE_H
#define ALIEN_ML_RT_CUDA_QUANT_SUITE_H

/* -------------------------------------------------------------------------
 * Pure-Alien On-GPU Universal Quantizer & Calibrated Pruning Suite thin shell.
 *
 * Pure-CPU validation, overflow-checked bounds/alignment/overlap guards,
 * blocked Cholesky strip sizing, and scratch/grid/kernel planning live in
 * freestanding Typed Alien-S (ext/ml/kernels/rt_quant_suite_leaves.aln).
 * Pure-Alien PTX overlay (rt_cuda_quant_suite_ptx.h) is emitted by emit_ml_ptx.aln.
 * ------------------------------------------------------------------------- */

#include "rt_common.h"
#include <math.h>
#include <float.h>
#include <stddef.h>

#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cuda_quant_suite_ptx.h"
#endif

#define RT_QS_ERR(code, ...) do { strcpy(errcode, (code)); snprintf(errbuf, errsz, __VA_ARGS__); } while (0)

enum {
    RT_QS_FN_ACCUM_L2 = 0, RT_QS_FN_COL_SQRT, RT_QS_FN_WANDA_BF16, RT_QS_FN_WANDA_F16,
    RT_QS_FN_SP24_APPLY_LORA, RT_QS_FN_SP24_MASK_BF16, RT_QS_FN_SP24_MASK_F32,
    RT_QS_FN_DIAG_SUM, RT_QS_FN_HESSIAN_DAMP, RT_QS_FN_CHOL_PANEL, RT_QS_FN_CHOL_TRSM_R,
    RT_QS_FN_SET_EYE, RT_QS_FN_TRSM_LEFT, RT_QS_FN_TRANSPOSE, RT_QS_FN_BF16_TO_F32,
    RT_QS_FN_GPTQ_BLK128, RT_QS_FN_QUANT_W4_RTN, RT_QS_FN_AWQ_SCALES, RT_QS_FN_AWQ_APPLY_W,
    RT_QS_FN_AWQ_FOLD_NORM, RT_QS_FN_QUANT_MXFP4, RT_QS_FN_TENSOR_AMAX, RT_QS_FN_NVFP4_SET_S2,
    RT_QS_FN_QUANT_NVFP4, RT_QS_FN_MXFP4_GEMV_M1, RT_QS_FN_MXFP4_GEMV_M8,
    RT_QS_FN_MXFP4_GEMM_M16, RT_QS_FN_MXFP4_GEMM_M32, RT_QS_FN_EVAL_LOGITS,
    RT_QS_FN_KL_DISTILL_BWD, RT_QS_FN_COUNT
};

static const char *const RT_QS_FN_NAMES[RT_QS_FN_COUNT] = {
    "qs_accum_l2_sq_bf16", "qs_col_sqrt_f32", "qs_wanda_24_bf16", "qs_wanda_24_f16",
    "qs_sp24_apply_lora_bf16", "qs_sp24_mask_grad_bf16", "qs_sp24_mask_grad_f32",
    "qs_diag_sum_f32", "qs_hessian_damp_f32", "qs_chol_panel_64", "qs_chol_trsm_right_64",
    "qs_set_eye_f32", "qs_trsm_left_lower_64", "qs_transpose_f32", "qs_bf16_to_f32",
    "qs_gptq_block128", "qs_quant_w4_rtn_bf16", "qs_awq_compute_scales", "qs_awq_apply_weight_bf16",
    "qs_awq_fold_norm_bf16", "qs_quant_mxfp4_bf16", "qs_tensor_amax_bf16", "qs_nvfp4_set_s2",
    "qs_quant_nvfp4_bf16", "qs_mxfp4_gemv_m1_bf16", "qs_mxfp4_gemv_m8_bf16",
    "qs_mxfp4_gemm_m16_bf16", "qs_mxfp4_gemm_m32_bf16", "qs_eval_logits", "qs_kl_distill_bwd"
};

/* Pinned flat layouts matching QsSlot / QsArgs / QsPlan in rt_quant_suite_leaves.aln. */
typedef struct { int64_t dev_ptr, numel, nbytes, alloc_bytes, dtype, present, slot_id; } RtQsSlotDesc;
typedef struct { int64_t op, d[11]; } RtQsArgsDesc;
typedef struct { int64_t fn_idx, gx, gy, bx, scratch_a, scratch_b, aux0, aux1, aux2, aux3, aux4, err_code; } RtQsPlanDesc;

_Static_assert(sizeof(RtQsSlotDesc) == 56 && offsetof(RtQsSlotDesc, slot_id) == 48, "RtQsSlotDesc must match QsSlot");
_Static_assert(sizeof(RtQsArgsDesc) == 96 && offsetof(RtQsArgsDesc, d) == 8, "RtQsArgsDesc must match QsArgs");
_Static_assert(sizeof(RtQsPlanDesc) == 96 && offsetof(RtQsPlanDesc, scratch_a) == 32 &&
               offsetof(RtQsPlanDesc, err_code) == 88, "RtQsPlanDesc must match QsPlan");

#ifndef ALIEN_ML_HAVE_W2F_LEAVES
#error "rt_cuda_quant_suite.h requires -DALIEN_ML_HAVE_W2F_LEAVES and rt_quant_suite_leaves.o"
#endif
extern int64_t qs_as_slot_fits(const uint8_t *slot, int64_t slot_len, int64_t dt, int64_t need, int64_t align);
extern int64_t qs_as_slot_overlap(const uint8_t *sa, int64_t sa_len, const uint8_t *sb, int64_t sb_len);
extern int64_t qs_as_chol_strip(int64_t n, int64_t is_hinv);
extern int64_t qs_as_plan_op(const uint8_t *args, int64_t args_len, const uint8_t *slots, int64_t slots_len,
                             uint8_t *plan, int64_t plan_len);

typedef struct {
    CUmodule mod;
    CUfunction fn[RT_QS_FN_COUNT];
    CUdeviceptr scratch_a, scratch_b, small_dev;
    size_t scratch_a_bytes, scratch_b_bytes;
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
    free(qs); st->cu.qs_state = NULL; st->cu.qs_teardown = NULL;
}
#endif

static bool rt_qs_supported(RtState *st) {
    if (!st->is_cuda || !st->cu.loaded || st->cu.is_mock) return false;
    int major = 0;
    return st->cu.cuDeviceGetAttribute && st->cu.cuDeviceGetAttribute(&major, 75, st->cu.dev) == CUDA_SUCCESS && major >= 8;
}

static RtQsState *rt_qs_ensure(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.qs_state) return (RtQsState *)st->cu.qs_state;
    if (st->cu.is_capturing) { RT_QS_ERR("ERR_INVALID_ARG", "call QS_PREPARE before capture"); return NULL; }
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    RT_QS_ERR("ERR_NO_CUDA", "quant_suite built without generated PTX overlay"); return NULL;
#else
    RtQsState *qs = (RtQsState *)calloc(1, sizeof(*qs));
    if (!qs) { RT_QS_ERR("ERR_OOM", "quant suite state alloc failed"); return NULL; }
    CUresult r = st->cu.cuModuleLoadDataEx(&qs->mod, RT_QS_PTX, 0, NULL, NULL);
    if (r != CUDA_SUCCESS) { free(qs); RT_QS_ERR("ERR_CUDA", "RT_QS_PTX load: %d", (int)r); return NULL; }
    for (int i = 0; i < RT_QS_FN_COUNT; ++i) {
        r = st->cu.cuModuleGetFunction(&qs->fn[i], qs->mod, RT_QS_FN_NAMES[i]);
        if (r != CUDA_SUCCESS) {
            (void)st->cu.cuModuleUnload(qs->mod); free(qs);
            RT_QS_ERR("ERR_CUDA", "RT_QS_PTX missing %s: %d", RT_QS_FN_NAMES[i], (int)r); return NULL;
        }
    }
    if (st->cu.cuMemAlloc_v2(&qs->small_dev, 64u) != CUDA_SUCCESS) {
        (void)st->cu.cuModuleUnload(qs->mod); free(qs);
        RT_QS_ERR("ERR_OOM", "quant suite scalar scratch alloc failed"); return NULL;
    }
    st->cu.qs_state = qs; st->cu.qs_teardown = rt_qs_teardown; return qs;
#endif
}

static bool rt_qs_ensure_scratch(RtState *st, RtQsState *qs, size_t need_a, size_t need_b,
                                 char *errcode, char *errbuf, size_t errsz) {
    if ((need_a > qs->scratch_a_bytes || need_b > qs->scratch_b_bytes) && st->cu.is_capturing) {
        RT_QS_ERR("ERR_CAPTURE", "quant suite scratch realloc disallowed in capture"); return false;
    }
    if (need_a > qs->scratch_a_bytes) {
        if (qs->scratch_a) { if (!st->poisoned) (void)rt_cuda_sync(st); (void)st->cu.cuMemFree_v2(qs->scratch_a); qs->scratch_a = 0; qs->scratch_a_bytes = 0; }
        if (st->cu.cuMemAlloc_v2(&qs->scratch_a, need_a) != CUDA_SUCCESS) { RT_QS_ERR("ERR_OOM", "scratch_a alloc"); return false; }
        qs->scratch_a_bytes = need_a;
    }
    if (need_b > qs->scratch_b_bytes) {
        if (qs->scratch_b) { if (!st->poisoned) (void)rt_cuda_sync(st); (void)st->cu.cuMemFree_v2(qs->scratch_b); qs->scratch_b = 0; qs->scratch_b_bytes = 0; }
        if (st->cu.cuMemAlloc_v2(&qs->scratch_b, need_b) != CUDA_SUCCESS) { RT_QS_ERR("ERR_OOM", "scratch_b alloc"); return false; }
        qs->scratch_b_bytes = need_b;
    }
    return true;
}

static bool rt_qs_load_slots(RtState *st, char **a, int n, uint32_t opt_mask, RtQsSlotDesc *ds, CUdeviceptr *p) {
    for (int i = 0; i < n; ++i) {
        uint64_t h = 0; memset(&ds[i], 0, sizeof(ds[i])); p[i] = 0;
        if (!rt_parse_u64(a[i], &h)) return false;
        if (h == 0) { if (((opt_mask >> i) & 1u) == 0u) return false; continue; }
        RtSlot *s = rt_lookup_handle(st, h);
        if (!s || !s->dev_ptr) return false;
        ds[i].dev_ptr = (int64_t)(uint64_t)s->dev_ptr; ds[i].numel = s->numel;
        ds[i].nbytes = (int64_t)(uint64_t)s->nbytes; ds[i].alloc_bytes = (int64_t)(uint64_t)s->alloc_bytes;
        ds[i].dtype = (int64_t)s->dtype; ds[i].present = 1; ds[i].slot_id = (int64_t)(uintptr_t)s;
        p[i] = s->dev_ptr;
    }
    return true;
}

static bool rt_qs_parse_ints(char **a, int n, int64_t *out) {
    for (int i = 0; i < n; ++i) { int v = 0; if (!rt_parse_int(a[i], &v)) return false; out[i] = v; }
    return true;
}

static bool rt_qs_parse_f32(const char *s, float *out) {
    if (!s || !s[0]) return false;
    char *end = NULL; double d = strtod(s, &end);
    if (!end || *end != '\0' || !isfinite(d)) return false;
    *out = (float)d; return isfinite(*out);
}

static int rt_qs_launch(RtState *st, RtQsState *qs, int fn_idx, unsigned gx, unsigned gy, unsigned bx,
                        void **params, char *errcode, char *errbuf, size_t errsz) {
    if (gx == 0 || gy == 0 || bx == 0) return 1;
    CUresult r = st->cu.cuLaunchKernel(qs->fn[fn_idx], gx, gy, 1u, bx, 1u, 1u, 0u, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) { RT_QS_ERR("ERR_CUDA", "quant suite %s failed: %d", RT_QS_FN_NAMES[fn_idx], (int)r); return -1; }
    st->cuda_launches++; return 1;
}

static bool rt_qs_plan(int64_t op, RtQsArgsDesc *ar, const RtQsSlotDesc *ds, int n, RtQsPlanDesc *pl,
                       const char *tag, char *errcode, char *errbuf, size_t errsz) {
    ar->op = op; memset(pl, 0, sizeof(*pl));
    if (qs_as_plan_op((const uint8_t *)ar, (int64_t)sizeof(*ar), (const uint8_t *)ds,
                      (int64_t)((size_t)n * sizeof(RtQsSlotDesc)), (uint8_t *)pl, (int64_t)sizeof(*pl)) != 0) {
        RT_QS_ERR("ERR_INVALID_ARG", "%s: invalid args, dtype, alignment, shape, or alias", tag);
        return false;
    }
    return true;
}

static cublasStatus_t rt_qs_sgemm_fast(RtState *st, cublasOperation_t opA, cublasOperation_t opB,
                                       int m, int n, int k, float alpha, CUdeviceptr A, int lda,
                                       CUdeviceptr B, int ldb, float beta, CUdeviceptr C, int ldc, bool allow_tf32) {
    if (allow_tf32 && st->cublas.cublasGemmEx)
        return st->cublas.cublasGemmEx(st->cublas.handle, opA, opB, m, n, k, &alpha,
                                       (const void *)(uintptr_t)A, CUDA_R_32F, lda, (const void *)(uintptr_t)B, CUDA_R_32F, ldb,
                                       &beta, (void *)(uintptr_t)C, CUDA_R_32F, ldc, CUBLAS_COMPUTE_32F_FAST_TF32, CUBLAS_GEMM_DEFAULT);
    return st->cublas.cublasSgemm_v2(st->cublas.handle, opA, opB, m, n, k, &alpha,
                                     (const float *)(uintptr_t)A, lda, (const float *)(uintptr_t)B, ldb,
                                     &beta, (float *)(uintptr_t)C, ldc);
}

static int rt_qs_blocked_cholesky(RtState *st, RtQsState *qs, CUdeviceptr pA, uint32_t K,
                                  bool *pd_ok, char *errcode, char *errbuf, size_t errsz) {
    uint32_t zf = 0u;
    if (st->cu.cuMemcpyHtoD_v2(qs->small_dev + 8u, &zf, sizeof(zf)) != CUDA_SUCCESS) { RT_QS_ERR("ERR_CUDA", "chol flag"); return -1; }
    (void)rt_cublas_set_stream(st, st->cu.stream);
    CUdeviceptr pf = qs->small_dev + 8u;
    for (uint32_t k0 = 0u; k0 < K; k0 += 64u) {
        uint32_t nb = (K - k0 < 64u) ? (K - k0) : 64u;
        void *p1[] = {&pA, &K, &k0, &pf};
        if (rt_qs_launch(st, qs, RT_QS_FN_CHOL_PANEL, 1u, 1u, 64u, p1, errcode, errbuf, errsz) < 0) return -1;
        if (k0 + nb < K) {
            uint32_t rem = K - (k0 + nb), stp = (uint32_t)qs_as_chol_strip((int64_t)rem, 0);
            void *p2[] = {&pA, &K, &k0};
            if (rt_qs_launch(st, qs, RT_QS_FN_CHOL_TRSM_R, (unsigned)((rem + 63u) / 64u), 1u, 64u, p2, errcode, errbuf, errsz) < 0) return -1;
            CUdeviceptr pL21 = pA + ((uint64_t)(k0 + nb) * (uint64_t)K + (uint64_t)k0) * 4ULL;
            CUdeviceptr pA22 = pA + ((uint64_t)(k0 + nb) * (uint64_t)K + (uint64_t)(k0 + nb)) * 4ULL;
            for (uint32_t s0 = 0u; s0 < rem; s0 += stp) {
                uint32_t nr = (rem - s0 < stp) ? (rem - s0) : stp, nc = s0 + nr;
                CUdeviceptr pLr = pL21 + (uint64_t)s0 * (uint64_t)K * 4ULL, pCr = pA22 + (uint64_t)s0 * (uint64_t)K * 4ULL;
                if (rt_qs_sgemm_fast(st, CUBLAS_OP_T, CUBLAS_OP_N, (int)nc, (int)nr, (int)nb, -1.0f, pL21, (int)K, pLr, (int)K, 1.0f, pCr, (int)K, false) != CUBLAS_STATUS_SUCCESS) {
                    RT_QS_ERR("ERR_CUDA", "chol trailing SGEMM failed"); return -1;
                }
                st->cublas_calls++;
            }
        }
    }
    if (st->cu.cuStreamSynchronize(st->cu.stream) != CUDA_SUCCESS ||
        st->cu.cuMemcpyDtoH_v2(&zf, qs->small_dev + 8u, sizeof(zf)) != CUDA_SUCCESS) { RT_QS_ERR("ERR_CUDA", "chol readback"); return -1; }
    *pd_ok = (zf == 0u); return 1;
}

static int rt_qs_hessian_cholesky_inv(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtQsSlotDesc ds[2]; CUdeviceptr p[2]; RtQsArgsDesc ar = {0}; RtQsPlanDesc pl; float damp_pct = 0.01f;
    if (!rt_qs_load_slots(st, a, 2, 0u, ds, p) || !rt_qs_parse_ints(a + 2, 1, ar.d) ||
        !rt_qs_parse_f32(a[3], &damp_pct) || damp_pct < 0.0f || damp_pct > 10.0f ||
        !rt_qs_plan(7, &ar, ds, 2, &pl, "QS_HESSIAN_CHOLESKY_INV", errcode, errbuf, errsz)) {
        if (!errcode[0]) RT_QS_ERR("ERR_INVALID_ARG", "QS_HESSIAN_CHOLESKY_INV: bad args");
        return -1;
    }
    if (st->cu.is_capturing) { RT_QS_ERR("ERR_INVALID_ARG", "QS_HESSIAN_CHOLESKY_INV outside capture"); return -1; }
    if (!rt_cublas_init(st)) { RT_QS_ERR("ERR_UNSUPPORTED", "QS_HESSIAN_CHOLESKY_INV requires cuBLAS"); return -1; }
    RtQsState *qs = rt_qs_ensure(st, errcode, errbuf, errsz);
    if (!qs || !rt_qs_ensure_scratch(st, qs, (size_t)pl.scratch_a, (size_t)pl.scratch_b, errcode, errbuf, errsz)) return -1;
    uint32_t uK = (uint32_t)ar.d[0]; unsigned gx_kk = (unsigned)pl.aux0, gt = (unsigned)pl.aux1;
    CUdeviceptr pH = p[0], pU = p[1], pL = qs->scratch_a, pX = qs->scratch_b, pSum = qs->small_dev;
    void *pdsum[] = {&pH, &pSum, &uK};
    if (rt_qs_launch(st, qs, RT_QS_FN_DIAG_SUM, 1u, 1u, 256u, pdsum, errcode, errbuf, errsz) < 0) return -1;
    bool pd_ok = false; float cur_damp = (damp_pct > 0.0f) ? damp_pct : 1e-4f;
    for (int att = 0; att < 6; ++att) {
        void *pdamp[] = {&pH, &pL, &pSum, &uK, &cur_damp};
        if (rt_qs_launch(st, qs, RT_QS_FN_HESSIAN_DAMP, gx_kk, 1u, 256u, pdamp, errcode, errbuf, errsz) < 0 ||
            rt_qs_blocked_cholesky(st, qs, pL, uK, &pd_ok, errcode, errbuf, errsz) < 0) return -1;
        if (pd_ok) break;
        cur_damp *= 4.0f;
    }
    if (!pd_ok) { RT_QS_ERR("ERR_INTERNAL", "QS_HESSIAN_CHOLESKY_INV: not positive definite"); return -1; }
    void *peye[] = {&pX, &uK};
    if (rt_qs_launch(st, qs, RT_QS_FN_SET_EYE, gx_kk, 1u, 256u, peye, errcode, errbuf, errsz) < 0) return -1;
    (void)rt_cublas_set_stream(st, st->cu.stream);
    for (uint32_t k0 = 0u; k0 < uK; k0 += 64u) {
        uint32_t nb = (uK - k0 < 64u) ? (uK - k0) : 64u, ncols = k0 + nb;
        void *ptl[] = {&pL, &pX, &uK, &k0};
        if (rt_qs_launch(st, qs, RT_QS_FN_TRSM_LEFT, (unsigned)((ncols + 63u) / 64u), 1u, 64u, ptl, errcode, errbuf, errsz) < 0) return -1;
        if (ncols < uK) {
            uint32_t rem = uK - ncols;
            CUdeviceptr pX1 = pX + (uint64_t)k0 * (uint64_t)uK * 4ULL, pL21 = pL + ((uint64_t)ncols * (uint64_t)uK + (uint64_t)k0) * 4ULL;
            CUdeviceptr pX2 = pX + (uint64_t)ncols * (uint64_t)uK * 4ULL;
            if (rt_qs_sgemm_fast(st, CUBLAS_OP_N, CUBLAS_OP_N, (int)ncols, (int)rem, (int)nb, -1.0f, pX1, (int)uK, pL21, (int)uK, 1.0f, pX2, (int)uK, false) != CUBLAS_STATUS_SUCCESS) {
                RT_QS_ERR("ERR_CUDA", "L_inv trailing SGEMM failed"); return -1;
            }
            st->cublas_calls++;
        }
    }
    uint32_t strip = (uint32_t)qs_as_chol_strip((int64_t)uK, 1);
    for (uint32_t r0 = 0u; r0 < uK; r0 += strip) {
        uint32_t nr = (uK - r0 < strip) ? (uK - r0) : strip, ncols = r0 + nr, klen = uK - r0;
        CUdeviceptr pA = pX + (uint64_t)r0 * (uint64_t)uK * 4ULL, pB = pX + ((uint64_t)r0 * (uint64_t)uK + (uint64_t)r0) * 4ULL;
        CUdeviceptr pC = pL + (uint64_t)r0 * (uint64_t)uK * 4ULL;
        if (rt_qs_sgemm_fast(st, CUBLAS_OP_N, CUBLAS_OP_T, (int)ncols, (int)nr, (int)klen, 1.0f, pA, (int)uK, pB, (int)uK, 0.0f, pC, (int)uK, false) != CUBLAS_STATUS_SUCCESS) {
            RT_QS_ERR("ERR_CUDA", "H_inv SGEMM failed"); return -1;
        }
        st->cublas_calls++;
    }
    if (rt_qs_blocked_cholesky(st, qs, pL, uK, &pd_ok, errcode, errbuf, errsz) < 0) return -1;
    if (!pd_ok) { RT_QS_ERR("ERR_INTERNAL", "QS_HESSIAN_CHOLESKY_INV: H_inv Cholesky failed"); return -1; }
    void *ptr[] = {&pL, &pU, &uK};
    return rt_qs_launch(st, qs, RT_QS_FN_TRANSPOSE, gt, gt, 256u, ptr, errcode, errbuf, errsz);
}

static int rt_qs_gptq_quant_w4(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtQsSlotDesc ds[4]; CUdeviceptr p[4]; RtQsArgsDesc ar = {0}; RtQsPlanDesc pl;
    if (!rt_qs_load_slots(st, a, 4, 1u << 1, ds, p) || !rt_qs_parse_ints(a + 4, 4, ar.d) ||
        !rt_qs_plan(9, &ar, ds, 4, &pl, "QS_GPTQ_QUANT_W4", errcode, errbuf, errsz)) {
        if (!errcode[0]) RT_QS_ERR("ERR_INVALID_ARG", "QS_GPTQ_QUANT_W4: bad args");
        return -1;
    }
    RtQsState *qs = rt_qs_ensure(st, errcode, errbuf, errsz); if (!qs) return -1;
    uint32_t uN = (uint32_t)ar.d[0], uK = (uint32_t)ar.d[1], uGrid = (uint32_t)ar.d[3];
    if (!ds[1].present) {
        void *prtn[] = {&p[0], &p[2], &p[3], &uN, &uK};
        return rt_qs_launch(st, qs, (int)pl.fn_idx, (unsigned)pl.gx, 1u, 256u, prtn, errcode, errbuf, errsz);
    }
    if (!rt_cublas_init(st)) { RT_QS_ERR("ERR_UNSUPPORTED", "QS_GPTQ_QUANT_W4 requires cuBLAS"); return -1; }
    if (!rt_qs_ensure_scratch(st, qs, (size_t)pl.scratch_a, (size_t)pl.scratch_b, errcode, errbuf, errsz)) return -1;
    CUdeviceptr pww = qs->scratch_a, peb = qs->scratch_b; uint64_t nk = (uint64_t)pl.aux0;
    void *pcv[] = {&p[0], &pww, &nk};
    if (rt_qs_launch(st, qs, (int)pl.fn_idx, (unsigned)pl.gx, 1u, 256u, pcv, errcode, errbuf, errsz) < 0) return -1;
    (void)rt_cublas_set_stream(st, st->cu.stream);
    for (uint32_t col_off = 0u; col_off < uK; col_off += 128u) {
        void *pb[] = {&pww, &p[1], &p[2], &p[3], &peb, &uN, &uK, &col_off, &uGrid};
        if (rt_qs_launch(st, qs, RT_QS_FN_GPTQ_BLK128, (unsigned)pl.aux1, 1u, 128u, pb, errcode, errbuf, errsz) < 0) return -1;
        if (col_off + 128u < uK) {
            uint32_t rem = uK - (col_off + 128u);
            CUdeviceptr pU12 = p[1] + ((uint64_t)col_off * (uint64_t)uK + (uint64_t)(col_off + 128u)) * 4ULL;
            CUdeviceptr pW2 = pww + (uint64_t)(col_off + 128u) * 4ULL;
            if (rt_qs_sgemm_fast(st, CUBLAS_OP_N, CUBLAS_OP_N, (int)rem, (int)uN, 128, -1.0f, pU12, (int)uK, peb, 128, 1.0f, pW2, (int)uK, false) != CUBLAS_STATUS_SUCCESS) {
                RT_QS_ERR("ERR_CUDA", "QS_GPTQ_QUANT_W4 trailing SGEMM failed"); return -1;
            }
            st->cublas_calls++;
        }
    }
    return 1;
}

static void rt_cuda_qs_prepare_capture(RtState *st) {
    char ec[64] = {0}, eb[128] = {0};
    if (rt_qs_supported(st)) (void)rt_qs_ensure(st, ec, eb, sizeof(eb));
}

static int rt_cuda_qs_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                   char *payload, size_t psz, char *errcode, char *errbuf, size_t errsz) {
    static const struct { const char *name; int nargs; int op; } k_verbs[] = {
        {"QS_PREPARE", 0, 0}, {"QS_ACCUM_L2_SQ", 4, 1}, {"QS_COL_SQRT", 4, 2},
        {"QS_WANDA_24_PRUNE_COMPRESS", 6, 3}, {"QS_SP24_APPLY_LORA", 9, 4}, {"QS_SP24_MASK_GRAD", 4, 5},
        {"QS_HESSIAN_ACCUM", 4, 6}, {"QS_HESSIAN_CHOLESKY_INV", 4, 7}, {"QS_GPTQ_COL_UPDATE", 9, 8},
        {"QS_GPTQ_QUANT_W4", 8, 9}, {"QS_AWQ_SCALE_WEIGHT", 7, 10}, {"QS_AWQ_FOLD_NORM", 4, 11},
        {"QS_QUANT_MXFP4", 5, 12}, {"QS_QUANT_NVFP4", 6, 13}, {"QS_MXFP4_GEMV_BF16", 8, 14},
        {"QS_EVAL_LOGITS", 6, 15}, {"QS_KL_DISTILL_BWD", 9, 16},
    };
    if (strncmp(verb, "QS_", 3) != 0) return 0;
    payload[0] = '\0';
    if (!rt_qs_supported(st)) { RT_QS_ERR("ERR_UNSUPPORTED", "QS requires sm_80+ CUDA"); return -1; }
    int op = -1, nargs = ntoks - 3; char **a = toks + 3;
    for (size_t i = 0; i < sizeof(k_verbs) / sizeof(k_verbs[0]); ++i) {
        if (strcmp(verb, k_verbs[i].name) != 0) continue;
        if (nargs != k_verbs[i].nargs) { RT_QS_ERR("ERR_PARSE", "%s expects %d args", verb, k_verbs[i].nargs); return -1; }
        op = k_verbs[i].op; break;
    }
    if (op < 0) { RT_QS_ERR("ERR_PARSE", "unknown QS verb"); return -1; }
    if (op == 0) { if (!rt_qs_ensure(st, errcode, errbuf, errsz)) return -1; (void)rt_cublas_init(st); snprintf(payload, psz, "ready"); return 1; }
    if (op == 7) return rt_qs_hessian_cholesky_inv(st, a, errcode, errbuf, errsz);
    if (op == 9) return rt_qs_gptq_quant_w4(st, a, errcode, errbuf, errsz);
    RtQsSlotDesc ds[5]; CUdeviceptr p[5]; RtQsArgsDesc ar = {0}; RtQsPlanDesc pl; float fv = 0.0f;
    switch (op) {
        case 1: {
            if (!rt_qs_load_slots(st, a, 2, 0u, ds, p) || !rt_qs_parse_ints(a + 2, 2, ar.d) || !rt_qs_plan(1, &ar, ds, 2, &pl, verb, errcode, errbuf, errsz)) { if (!errcode[0]) RT_QS_ERR("ERR_INVALID_ARG", "%s", verb); return -1; }
            RtQsState *qs = rt_qs_ensure(st, errcode, errbuf, errsz); if (!qs) return -1;
            uint32_t u0 = (uint32_t)ar.d[0], u1 = (uint32_t)ar.d[1]; void *pr[] = {&p[0], &p[1], &u0, &u1};
            return rt_qs_launch(st, qs, (int)pl.fn_idx, (unsigned)pl.gx, 1u, 256u, pr, errcode, errbuf, errsz);
        }
        case 2: {
            if (!rt_qs_load_slots(st, a, 2, 0u, ds, p) || !rt_qs_parse_ints(a + 2, 1, ar.d) || !rt_qs_parse_f32(a[3], &fv) || fv < 0.0f || !rt_qs_plan(2, &ar, ds, 2, &pl, verb, errcode, errbuf, errsz)) { if (!errcode[0]) RT_QS_ERR("ERR_INVALID_ARG", "%s", verb); return -1; }
            RtQsState *qs = rt_qs_ensure(st, errcode, errbuf, errsz); if (!qs) return -1;
            uint32_t uK = (uint32_t)ar.d[0]; void *pr[] = {&p[0], &p[1], &uK, &fv};
            return rt_qs_launch(st, qs, (int)pl.fn_idx, (unsigned)pl.gx, 1u, 256u, pr, errcode, errbuf, errsz);
        }
        case 3: {
            if (!rt_qs_load_slots(st, a, 4, 0u, ds, p) || !rt_qs_parse_ints(a + 4, 2, ar.d) || !rt_qs_plan(3, &ar, ds, 4, &pl, verb, errcode, errbuf, errsz)) { if (!errcode[0]) RT_QS_ERR("ERR_INVALID_ARG", "%s", verb); return -1; }
            RtQsState *qs = rt_qs_ensure(st, errcode, errbuf, errsz); if (!qs) return -1;
            int N = (int)ar.d[0], K = (int)ar.d[1]; void *pr[] = {&p[0], &p[1], &p[2], &p[3], &N, &K};
            return rt_qs_launch(st, qs, (int)pl.fn_idx, (unsigned)pl.gx, 1u, 256u, pr, errcode, errbuf, errsz);
        }
        case 4: {
            if (!rt_qs_load_slots(st, a, 5, 0u, ds, p) || !rt_qs_parse_ints(a + 5, 3, ar.d) || !rt_qs_parse_f32(a[8], &fv) || !rt_qs_plan(4, &ar, ds, 5, &pl, verb, errcode, errbuf, errsz)) { if (!errcode[0]) RT_QS_ERR("ERR_INVALID_ARG", "%s", verb); return -1; }
            RtQsState *qs = rt_qs_ensure(st, errcode, errbuf, errsz); if (!qs) return -1;
            int N = (int)ar.d[0], K = (int)ar.d[1], R = (int)ar.d[2]; void *pr[] = {&p[0], &p[1], &p[2], &p[3], &p[4], &N, &K, &R, &fv};
            return rt_qs_launch(st, qs, (int)pl.fn_idx, (unsigned)pl.gx, 1u, 256u, pr, errcode, errbuf, errsz);
        }
        case 5: {
            if (!rt_qs_load_slots(st, a, 2, 0u, ds, p) || !rt_qs_parse_ints(a + 2, 2, ar.d) || !rt_qs_plan(5, &ar, ds, 2, &pl, verb, errcode, errbuf, errsz)) { if (!errcode[0]) RT_QS_ERR("ERR_INVALID_ARG", "%s", verb); return -1; }
            RtQsState *qs = rt_qs_ensure(st, errcode, errbuf, errsz); if (!qs) return -1;
            int N = (int)ar.d[0], K = (int)ar.d[1]; void *pr[] = {&p[0], &p[1], &N, &K};
            return rt_qs_launch(st, qs, (int)pl.fn_idx, (unsigned)pl.gx, 1u, 256u, pr, errcode, errbuf, errsz);
        }
        case 6: {
            if (!rt_qs_load_slots(st, a, 2, 0u, ds, p) || !rt_qs_parse_ints(a + 2, 2, ar.d) || !rt_qs_plan(6, &ar, ds, 2, &pl, verb, errcode, errbuf, errsz)) { if (!errcode[0]) RT_QS_ERR("ERR_INVALID_ARG", "%s", verb); return -1; }
            if (!rt_cublas_init(st) || !st->cublas.cublasGemmEx) { RT_QS_ERR("ERR_UNSUPPORTED", "QS_HESSIAN_ACCUM requires cuBLAS GemmEx"); return -1; }
            (void)rt_cublas_set_stream(st, st->cu.stream); float al = 1.0f, bt = 1.0f; int M = (int)ar.d[0], K = (int)ar.d[1];
            if (st->cublas.cublasGemmEx(st->cublas.handle, CUBLAS_OP_N, CUBLAS_OP_T, K, K, M, &al, (const void *)(uintptr_t)p[0], CUDA_R_16BF, K, (const void *)(uintptr_t)p[0], CUDA_R_16BF, K, &bt, (void *)(uintptr_t)p[1], CUDA_R_32F, K, CUBLAS_COMPUTE_32F, CUBLAS_GEMM_DEFAULT) != CUBLAS_STATUS_SUCCESS) { RT_QS_ERR("ERR_CUDA", "QS_HESSIAN_ACCUM failed"); return -1; }
            st->cublas_calls++; return 1;
        }
        case 8: {
            if (!rt_qs_load_slots(st, a, 5, 0u, ds, p) || !rt_qs_parse_ints(a + 5, 4, ar.d) || !rt_qs_plan(8, &ar, ds, 5, &pl, verb, errcode, errbuf, errsz)) { if (!errcode[0]) RT_QS_ERR("ERR_INVALID_ARG", "%s", verb); return -1; }
            RtQsState *qs = rt_qs_ensure(st, errcode, errbuf, errsz); if (!qs) return -1;
            uint32_t u0 = (uint32_t)ar.d[0], u1 = (uint32_t)ar.d[1], u2 = (uint32_t)ar.d[2], u3 = (uint32_t)ar.d[3];
            void *pr[] = {&p[0], &p[1], &p[2], &p[3], &p[4], &u0, &u1, &u2, &u3};
            return rt_qs_launch(st, qs, (int)pl.fn_idx, (unsigned)pl.gx, 1u, 128u, pr, errcode, errbuf, errsz);
        }
        case 10: {
            if (!rt_qs_load_slots(st, a, 4, 0u, ds, p) || !rt_qs_parse_ints(a + 4, 2, ar.d) || !rt_qs_parse_f32(a[6], &fv) || fv < 0.0f || fv > 2.0f || !rt_qs_plan(10, &ar, ds, 4, &pl, verb, errcode, errbuf, errsz)) { if (!errcode[0]) RT_QS_ERR("ERR_INVALID_ARG", "%s", verb); return -1; }
            RtQsState *qs = rt_qs_ensure(st, errcode, errbuf, errsz);
            if (!qs || !rt_qs_ensure_scratch(st, qs, (size_t)pl.scratch_a, 0u, errcode, errbuf, errsz)) return -1;
            CUdeviceptr psc = qs->scratch_a; uint32_t uN = (uint32_t)ar.d[0], uK = (uint32_t)ar.d[1];
            void *p1[] = {&p[1], &psc, &p[3], &uK, &fv}, *p2[] = {&p[0], &psc, &p[2], &uN, &uK};
            if (rt_qs_launch(st, qs, RT_QS_FN_AWQ_SCALES, 1u, 1u, 256u, p1, errcode, errbuf, errsz) < 0) return -1;
            return rt_qs_launch(st, qs, (int)pl.fn_idx, (unsigned)pl.gx, 1u, 256u, p2, errcode, errbuf, errsz);
        }
        case 11: {
            if (!rt_qs_load_slots(st, a, 3, 0u, ds, p) || !rt_qs_parse_ints(a + 3, 1, ar.d) || !rt_qs_plan(11, &ar, ds, 3, &pl, verb, errcode, errbuf, errsz)) { if (!errcode[0]) RT_QS_ERR("ERR_INVALID_ARG", "%s", verb); return -1; }
            RtQsState *qs = rt_qs_ensure(st, errcode, errbuf, errsz); if (!qs) return -1;
            uint32_t uK = (uint32_t)ar.d[0]; void *pr[] = {&p[0], &p[1], &p[2], &uK};
            return rt_qs_launch(st, qs, (int)pl.fn_idx, (unsigned)pl.gx, 1u, 256u, pr, errcode, errbuf, errsz);
        }
        case 12: {
            if (!rt_qs_load_slots(st, a, 3, 0u, ds, p) || !rt_qs_parse_ints(a + 3, 2, ar.d) || !rt_qs_plan(12, &ar, ds, 3, &pl, verb, errcode, errbuf, errsz)) { if (!errcode[0]) RT_QS_ERR("ERR_INVALID_ARG", "%s", verb); return -1; }
            RtQsState *qs = rt_qs_ensure(st, errcode, errbuf, errsz); if (!qs) return -1;
            uint32_t uN = (uint32_t)ar.d[0], uK = (uint32_t)ar.d[1]; void *pr[] = {&p[0], &p[1], &p[2], &uN, &uK};
            return rt_qs_launch(st, qs, (int)pl.fn_idx, (unsigned)pl.gx, 1u, 256u, pr, errcode, errbuf, errsz);
        }
        case 13: {
            if (!rt_qs_load_slots(st, a, 4, 0u, ds, p) || !rt_qs_parse_ints(a + 4, 2, ar.d) || !rt_qs_plan(13, &ar, ds, 4, &pl, verb, errcode, errbuf, errsz)) { if (!errcode[0]) RT_QS_ERR("ERR_INVALID_ARG", "%s", verb); return -1; }
            RtQsState *qs = rt_qs_ensure(st, errcode, errbuf, errsz); if (!qs) return -1;
            if (st->cu.cuMemsetD32Async(qs->small_dev + 16u, 0u, 1u, st->cu.stream) != CUDA_SUCCESS) { RT_QS_ERR("ERR_CUDA", "memset"); return -1; }
            CUdeviceptr pa = qs->small_dev + 16u; uint64_t nk = (uint64_t)pl.aux0; uint32_t uN = (uint32_t)ar.d[0], uK = (uint32_t)ar.d[1];
            void *p1[] = {&p[0], &pa, &nk}, *p2[] = {&pa, &p[3]}, *p3[] = {&p[0], &p[1], &p[2], &p[3], &uN, &uK};
            if (rt_qs_launch(st, qs, RT_QS_FN_TENSOR_AMAX, 256u, 1u, 256u, p1, errcode, errbuf, errsz) < 0 ||
                rt_qs_launch(st, qs, RT_QS_FN_NVFP4_SET_S2, 1u, 1u, 1u, p2, errcode, errbuf, errsz) < 0) return -1;
            return rt_qs_launch(st, qs, (int)pl.fn_idx, (unsigned)pl.gx, 1u, 256u, p3, errcode, errbuf, errsz);
        }
        case 14: {
            if (!rt_qs_load_slots(st, a, 5, 1u << 3, ds, p) || !rt_qs_parse_ints(a + 5, 3, ar.d) || !rt_qs_plan(14, &ar, ds, 5, &pl, verb, errcode, errbuf, errsz)) { if (!errcode[0]) RT_QS_ERR("ERR_INVALID_ARG", "%s", verb); return -1; }
            RtQsState *qs = rt_qs_ensure(st, errcode, errbuf, errsz); if (!qs) return -1;
            uint64_t hs[5] = {0}; for (int i = 0; i < 5; ++i) (void)rt_parse_u64(a[i], &hs[i]);
            if (!rt_cuda_flash_capture_slots(st, hs, 5, errcode, errbuf, errsz)) return -1;
            uint32_t uM = (uint32_t)ar.d[0], uN = (uint32_t)ar.d[1], uK = (uint32_t)ar.d[2];
            if (uM == 1u) { void *pr[] = {&p[0], &p[1], &p[2], &p[3], &p[4], &uN, &uK}; return rt_qs_launch(st, qs, (int)pl.fn_idx, (unsigned)pl.gx, (unsigned)pl.gy, 128u, pr, errcode, errbuf, errsz); }
            void *pr[] = {&p[0], &p[1], &p[2], &p[3], &p[4], &uM, &uN, &uK};
            return rt_qs_launch(st, qs, (int)pl.fn_idx, (unsigned)pl.gx, (unsigned)pl.gy, 128u, pr, errcode, errbuf, errsz);
        }
        case 15: {
            if (!rt_qs_load_slots(st, a, 4, 0u, ds, p) || !rt_qs_parse_ints(a + 4, 2, ar.d) || !rt_qs_plan(15, &ar, ds, 4, &pl, verb, errcode, errbuf, errsz)) { if (!errcode[0]) RT_QS_ERR("ERR_INVALID_ARG", "%s", verb); return -1; }
            RtQsState *qs = rt_qs_ensure(st, errcode, errbuf, errsz); if (!qs) return -1;
            uint32_t uT = (uint32_t)ar.d[0], uV = (uint32_t)ar.d[1], rf = (uint32_t)pl.aux0, cf = (uint32_t)pl.aux1;
            void *pr[] = {&p[0], &p[1], &p[2], &p[3], &uT, &uV, &rf, &cf};
            return rt_qs_launch(st, qs, (int)pl.fn_idx, (unsigned)pl.gx, 1u, 256u, pr, errcode, errbuf, errsz);
        }
        default: {
            if (!rt_qs_load_slots(st, a, 5, 0u, ds, p) || !rt_qs_parse_ints(a + 5, 2, ar.d) || !rt_qs_parse_f32(a[7], &fv) || fv < 0.0f || fv > 1.0f || !rt_qs_parse_ints(a + 8, 1, &ar.d[2]) || !rt_qs_plan(16, &ar, ds, 5, &pl, verb, errcode, errbuf, errsz)) { if (!errcode[0]) RT_QS_ERR("ERR_INVALID_ARG", "%s", verb); return -1; }
            RtQsState *qs = rt_qs_ensure(st, errcode, errbuf, errsz); if (!qs) return -1;
            uint32_t uT = (uint32_t)ar.d[0], uV = (uint32_t)ar.d[1], sf = (uint32_t)pl.aux0, tf = (uint32_t)pl.aux1, df = (uint32_t)pl.aux2;
            float inv_tv = 1.0f / (float)ar.d[2];
            void *pr[] = {&p[0], &p[1], &p[2], &p[3], &p[4], &uT, &uV, &sf, &tf, &df, &fv, &inv_tv};
            return rt_qs_launch(st, qs, (int)pl.fn_idx, (unsigned)pl.gx, 1u, 256u, pr, errcode, errbuf, errsz);
        }
    }
}

#endif /* ALIEN_ML_RT_CUDA_QUANT_SUITE_H */
