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

#ifndef ALIEN_ML_HAVE_W2F_LEAVES
#error "rt_cuda_quant_suite.h requires -DALIEN_ML_HAVE_W2F_LEAVES and rt_quant_suite_leaves.o"
#endif

#include "rt_cuda_mamba2.h" /* RtCuVerb, RtCuStep, rt_cu_verb_* */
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

extern int64_t qs_as_chol_strip(int64_t n, int64_t is_hinv);
extern int64_t qs_as_verb(const uint8_t *verb, int64_t verb_len);
extern int64_t qs_as_plan_c(const uint8_t *req, int64_t req_len, const uint8_t *slots, int64_t slots_len, uint8_t *plan, int64_t plan_len);
extern int64_t qs_as_run(const uint8_t *req, int64_t req_len, const uint8_t *slots, int64_t slots_len, uint8_t *q, int64_t q_len);

/* The launches that qs_as_run queues for a verb. Its plan has the place of the second and third one. */
typedef union { RtCuStep step[3]; struct { RtCuStep first; RtQsPlanDesc plan; } p; } RtQsQueue;
_Static_assert(sizeof(RtQsQueue) == 144 && offsetof(RtQsQueue, p.plan) == 48, "RtQsQueue must match qs_as_run");

/* Words of a verb after its tensors and integers: float, then n_valid, 1 / n_valid, scratch or the tensor maximum, then aux0
 * to aux2 of the plan or the element count. The ops that run from C have both scratch sizes, aux0, aux1 and gx after the
 * float. No queued verb has more than RT_QS_WORDS words. */
enum { RT_QS_W_N_VALID = 1, RT_QS_W_SCRATCH = 1, RT_QS_W_AUX = 2, RT_QS_WORDS = 13, RT_QS_C_SCRATCH = 1, RT_QS_C_AUX = 3, RT_QS_C_GX = 5 };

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
    const CUresult r = st->cu.cuModuleLoadDataEx(&qs->mod, RT_QS_PTX, 0, NULL, NULL);
    if (!rt_cu_module_fns(st, r, &qs->mod, RT_QS_FN_NAMES, RT_QS_FN_COUNT, qs->fn, "RT_QS_PTX load: %d", "RT_QS_PTX missing %s: %d",
                          errcode, errbuf, errsz)) { free(qs); return NULL; }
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

static RT_NOINLINE int rt_qs_hessian_cholesky_inv(RtState *st, const uint64_t *w, const uint64_t *e, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.is_capturing) { RT_QS_ERR("ERR_INVALID_ARG", "QS_HESSIAN_CHOLESKY_INV outside capture"); return -1; }
    if (!rt_cublas_init(st)) { RT_QS_ERR("ERR_UNSUPPORTED", "QS_HESSIAN_CHOLESKY_INV requires cuBLAS"); return -1; }
    RtQsState *qs = rt_qs_ensure(st, errcode, errbuf, errsz);
    if (!qs || !rt_qs_ensure_scratch(st, qs, (size_t)e[RT_QS_C_SCRATCH], (size_t)e[RT_QS_C_SCRATCH + 1], errcode, errbuf, errsz)) return -1;
    float cur_damp;
    memcpy(&cur_damp, e, sizeof(cur_damp));
    if (!(cur_damp > 0.0f)) cur_damp = 1e-4f;
    uint32_t uK = (uint32_t)w[2]; unsigned gx_kk = (unsigned)e[RT_QS_C_AUX], gt = (unsigned)e[RT_QS_C_AUX + 1];
    CUdeviceptr pH = (CUdeviceptr)w[0], pU = (CUdeviceptr)w[1], pL = qs->scratch_a, pX = qs->scratch_b, pSum = qs->small_dev;
    void *pdsum[] = {&pH, &pSum, &uK};
    if (rt_qs_launch(st, qs, RT_QS_FN_DIAG_SUM, 1u, 1u, 256u, pdsum, errcode, errbuf, errsz) < 0) return -1;
    bool pd_ok = false;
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

static RT_NOINLINE int rt_qs_gptq_quant_w4(RtState *st, const uint64_t *w, const uint64_t *e, char *errcode, char *errbuf, size_t errsz) {
    CUdeviceptr p[4];
    for (int i = 0; i < 4; ++i) p[i] = (CUdeviceptr)w[i];
    RtQsState *qs = rt_qs_ensure(st, errcode, errbuf, errsz); if (!qs) return -1;
    uint32_t uN = (uint32_t)w[4], uK = (uint32_t)w[5], uGrid = (uint32_t)w[7];
    if (!p[1]) {
        void *prtn[] = {&p[0], &p[2], &p[3], &uN, &uK};
        return rt_qs_launch(st, qs, RT_QS_FN_QUANT_W4_RTN, (unsigned)e[RT_QS_C_GX], 1u, 256u, prtn, errcode, errbuf, errsz);
    }
    if (!rt_cublas_init(st)) { RT_QS_ERR("ERR_UNSUPPORTED", "QS_GPTQ_QUANT_W4 requires cuBLAS"); return -1; }
    if (!rt_qs_ensure_scratch(st, qs, (size_t)e[RT_QS_C_SCRATCH], (size_t)e[RT_QS_C_SCRATCH + 1], errcode, errbuf, errsz)) return -1;
    CUdeviceptr pww = qs->scratch_a, peb = qs->scratch_b; uint64_t nk = e[RT_QS_C_AUX];
    void *pcv[] = {&p[0], &pww, &nk};
    if (rt_qs_launch(st, qs, RT_QS_FN_BF16_TO_F32, (unsigned)e[RT_QS_C_GX], 1u, 256u, pcv, errcode, errbuf, errsz) < 0) return -1;
    (void)rt_cublas_set_stream(st, st->cu.stream);
    for (uint32_t col_off = 0u; col_off < uK; col_off += 128u) {
        void *pb[] = {&pww, &p[1], &p[2], &p[3], &peb, &uN, &uK, &col_off, &uGrid};
        if (rt_qs_launch(st, qs, RT_QS_FN_GPTQ_BLK128, (unsigned)e[RT_QS_C_AUX + 1], 1u, 128u, pb, errcode, errbuf, errsz) < 0) return -1;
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

/* Parses the arguments of a verb in their order: tensors, integers, then a float in the range named by kind. Fills the words,
 * with slots for the tensors, and the integers of the request. */
static inline bool rt_qs_args(RtState *st, RtCuVerb v, char **a, RtQsArgsDesc *req, uint64_t *w) {
    static const float k_min[6] = {0.0f, -FLT_MAX}, k_max[6] = {0.0f, FLT_MAX, FLT_MAX, 2.0f, 1.0f, 10.0f};
    const int ns = v.ns, x = ns + v.ni;
    float f;
    req->op = v.op;
    if (!rt_cu_verb_slots(st, a, v, RT_CU_HAS_PTR, w) || !rt_cu_verb_req_ints(a + ns, v.ni, req->d, w + ns)) return false;
    if (!v.kind) {
        if (v.op == 14 && st->cu.is_capturing) /* its slots are gone when the capture records them */
            for (int i = 0; i < ns; ++i) w[x + i] = rt_slot_handle(st, rt_cu_verb_at(&w[i]));
        return true;
    }
    if (!rt_qs_parse_f32(a[x], &f) || f < k_min[v.kind] || f > k_max[v.kind]) return false;
    memcpy(&w[x], &f, sizeof(f));
    return v.kind != 4 || rt_cu_verb_req_ints(a + x + 1, 1, &req->d[2], &w[x + RT_QS_W_N_VALID]);
}

/* Describes the tensors to the planner and turns their words into device pointers. */
static inline void rt_qs_slots(int ns, RtQsSlotDesc *slots, uint64_t *w) {
    for (int i = 0; i < ns; ++i) {
        const RtSlot *s = rt_cu_verb_at(&w[i]);
        if (!s) { slots[i] = (RtQsSlotDesc){0}; continue; } /* w[i] is 0 */
        volatile RtQsSlotDesc *o = &slots[i]; /* plain stores are cheaper here than building vectors */
        o->dev_ptr = (int64_t)(uint64_t)s->dev_ptr; o->numel = s->numel; o->nbytes = (int64_t)(uint64_t)s->nbytes;
        o->alloc_bytes = (int64_t)(uint64_t)s->alloc_bytes; o->dtype = (int64_t)s->dtype; o->present = 1; o->slot_id = (int64_t)(uintptr_t)s;
        w[i] = (uint64_t)s->dev_ptr;
    }
}

static RT_NOINLINE int rt_qs_hessian_accum(RtState *st, const uint64_t *w, char *errcode, char *errbuf, size_t errsz) {
    if (!rt_cublas_init(st) || !st->cublas.cublasGemmEx) { RT_QS_ERR("ERR_UNSUPPORTED", "QS_HESSIAN_ACCUM requires cuBLAS GemmEx"); return -1; }
    (void)rt_cublas_set_stream(st, st->cu.stream);
    const float al = 1.0f, bt = 1.0f;
    const int M = (int)w[2], K = (int)w[3];
    const void *x = (const void *)(uintptr_t)w[0];
    if (st->cublas.cublasGemmEx(st->cublas.handle, CUBLAS_OP_N, CUBLAS_OP_T, K, K, M, &al, x, CUDA_R_16BF, K, x, CUDA_R_16BF, K, &bt,
                                (void *)(uintptr_t)w[1], CUDA_R_32F, K, CUBLAS_COMPUTE_32F,
                                CUBLAS_GEMM_DEFAULT) != CUBLAS_STATUS_SUCCESS) { RT_QS_ERR("ERR_CUDA", "QS_HESSIAN_ACCUM failed"); return -1; }
    st->cublas_calls++; return 1;
}

/* Prepares what the launches of ops 10 to 16 need: scratch, a cleared maximum, capture records, dtype flags or 1 / n_valid.
 * need is the scratch size or element count, e holds the words after the integers. */
static RT_NOINLINE bool rt_qs_prologue(RtState *st, RtQsState *qs, int op, const RtQsPlanDesc *pl, int64_t need, uint64_t *e,
                                       char *errcode, char *errbuf, size_t errsz) {
    if (op == 10) {
        if (!rt_qs_ensure_scratch(st, qs, (size_t)need, 0u, errcode, errbuf, errsz)) return false;
        e[RT_QS_W_SCRATCH] = (uint64_t)qs->scratch_a;
    } else if (op == 13) {
        e[RT_QS_W_SCRATCH] = (uint64_t)qs->small_dev + 16u;
        e[RT_QS_W_AUX] = (uint64_t)need;
        if (st->cu.cuMemsetD32Async((CUdeviceptr)e[RT_QS_W_SCRATCH], 0u, 1u, st->cu.stream) != CUDA_SUCCESS) { RT_QS_ERR("ERR_CUDA", "memset"); return false; }
    } else if (op == 14) {
        return rt_cuda_flash_capture_slots(st, e, 5, errcode, errbuf, errsz); /* the handles from rt_qs_args */
    } else if (op >= 15) {
        e[RT_QS_W_AUX] = (uint64_t)pl->aux0; e[RT_QS_W_AUX + 1] = (uint64_t)pl->aux1;
        if (op == 16) {
            e[RT_QS_W_AUX + 2] = (uint64_t)pl->aux2;
            const float inv = 1.0f / (float)(int64_t)e[RT_QS_W_N_VALID];
            memcpy(&e[RT_QS_W_N_VALID], &inv, sizeof(inv));
        }
    }
    return true;
}

/* Reports a request with bad arguments, or one that the planner refused. */
static RT_NOINLINE int rt_qs_refuse(int op, bool parsed, const char *verb, char *errcode, char *errbuf, size_t errsz) {
    if (parsed) { RT_QS_ERR("ERR_INVALID_ARG", "%s: invalid args, dtype, alignment, shape, or alias", verb); return -1; }
    if (errcode[0]) return -1;
    strcpy(errcode, "ERR_INVALID_ARG");
    rt_cu_verb_text(errbuf, errsz, verb, op == 7 || op == 9 ? ": bad args" : "");
    return -1;
}

/* Plans one of the ops that run from C, for rt_qs_exec_c. Returns false for a request that the planner refuses. */
static RT_NOINLINE bool rt_qs_plan_c(int ns, int ni, const RtQsArgsDesc *req, uint64_t *w) {
    uint64_t *e = w + ns + ni;
    RtQsPlanDesc pl;
    RtQsSlotDesc slots[ns];
    rt_qs_slots(ns, slots, w);
    memset(&pl, 0, sizeof(pl));
    if (qs_as_plan_c((const uint8_t *)req, (int64_t)sizeof(*req), (const uint8_t *)slots, (int64_t)sizeof(slots), (uint8_t *)&pl, (int64_t)sizeof(pl)) != 0) return false;
    e[RT_QS_C_SCRATCH] = (uint64_t)pl.scratch_a; e[RT_QS_C_SCRATCH + 1] = (uint64_t)pl.scratch_b;
    e[RT_QS_C_AUX] = (uint64_t)pl.aux0; e[RT_QS_C_AUX + 1] = (uint64_t)pl.aux1; e[RT_QS_C_GX] = (uint64_t)pl.gx;
    return true;
}

/* Runs one of the ops 6, 7 and 9, whose driver calls stay in C. */
static RT_NOINLINE int rt_qs_exec_c(RtState *st, int64_t word, char **toks, char *errcode, char *errbuf, size_t errsz) {
    const RtCuVerb v = rt_cu_verb(word);
    const int x = v.ns + v.ni;
    uint64_t w[x + 6];
    bool parsed, ok = false;
    {
        RtQsArgsDesc req[rt_cu_verb_one(v)];
        parsed = rt_qs_args(st, v, toks + 3, req, w);
        if (parsed) ok = rt_qs_plan_c(v.ns, v.ni, req, w);
    }
    if (!ok) return rt_qs_refuse(v.op, parsed, toks[2], errcode, errbuf, errsz);
    return v.op == 6 ? rt_qs_hessian_accum(st, w, errcode, errbuf, errsz)
         : v.op == 7 ? rt_qs_hessian_cholesky_inv(st, w, &w[x], errcode, errbuf, errsz)
                     : rt_qs_gptq_quant_w4(st, w, &w[x], errcode, errbuf, errsz);
}

/* Plans one verb, then submits the launches that the leaf queued. */
static RT_NOINLINE int rt_qs_exec(RtState *st, int64_t word, char **toks, char *errcode, char *errbuf, size_t errsz) {
    const RtCuVerb v = rt_cu_verb(word);
    RtQsQueue q;
    RtQsArgsDesc req;
    uint64_t w[RT_QS_WORDS];
    int64_t n = -1; /* launches, plus 256 times what rt_qs_prologue needs */
    const bool parsed = rt_qs_args(st, v, toks + 3, &req, w);
    if (parsed) {
        RtQsSlotDesc slots[v.ns];
        rt_qs_slots(v.ns, slots, w);
        n = qs_as_run((const uint8_t *)&req, (int64_t)sizeof(req), (const uint8_t *)slots, (int64_t)sizeof(slots), (uint8_t *)&q, (int64_t)sizeof(q));
    }
    if (n < 0) return rt_qs_refuse(v.op, parsed, toks[2], errcode, errbuf, errsz);
    RtQsState *qs = rt_qs_ensure(st, errcode, errbuf, errsz);
    if (!qs) return -1;
    if (v.op >= 10 && !rt_qs_prologue(st, qs, v.op, &q.p.plan, n >> 8, &w[v.ns + v.ni], errcode, errbuf, errsz)) return -1;
    const RtCuStep *s = q.step;
    do {
        CUresult r = rt_cu_verb_submit(st, qs->fn, w, s, 12);
        if (r != CUDA_SUCCESS) { RT_QS_ERR("ERR_CUDA", "quant suite %s failed: %d", RT_QS_FN_NAMES[s->fn], (int)r); return -1; }
        ++s;
    } while ((--n & 255) != 0);
    return 1;
}

/* Runs a QS_* request. */
static RT_NOINLINE int rt_qs_request(RtState *st, const char *verb, char **toks, int ntoks,
                                     char *payload, size_t psz, char *errcode, char *errbuf, size_t errsz) {
    payload[0] = '\0';
    if (!rt_qs_supported(st)) { RT_QS_ERR("ERR_UNSUPPORTED", "QS requires sm_80+ CUDA"); return -1; }
    if (ntoks == 3 && strcmp(verb, "QS_PREPARE") == 0) {
        if (!rt_qs_ensure(st, errcode, errbuf, errsz)) return -1;
        (void)rt_cublas_init(st); snprintf(payload, psz, "ready"); return 1;
    }
    const int64_t word = qs_as_verb((const uint8_t *)verb, (int64_t)strlen(verb));
    if (word < 0) { RT_QS_ERR("ERR_PARSE", "unknown QS verb"); return -1; }
    const RtCuVerb v = rt_cu_verb(word);
    if (ntoks != 3 + v.nargs) { RT_QS_ERR("ERR_PARSE", "%s expects %d args", verb, (int)v.nargs); return -1; }
    if (v.extra) return rt_qs_exec_c(st, word, toks, errcode, errbuf, errsz);
    return rt_qs_exec(st, word, toks, errcode, errbuf, errsz);
}

static int rt_cuda_qs_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                   char *payload, size_t psz, char *errcode, char *errbuf, size_t errsz) {
    if (verb[0] != 'Q' || verb[1] != 'S' || verb[2] != '_') return 0;
    return rt_qs_request(st, verb, toks, ntoks, payload, psz, errcode, errbuf, errsz);
}

#endif /* ALIEN_ML_RT_CUDA_QUANT_SUITE_H */
