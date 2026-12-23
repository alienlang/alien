#ifndef ALIEN_ML_RT_CUDA_QUANT_SUITE_H
#define ALIEN_ML_RT_CUDA_QUANT_SUITE_H

/* -------------------------------------------------------------------------
 * Pure-Alien On-GPU Universal Quantizer & Calibrated Pruning Suite thin shell.
 *
 * Pure-CPU validation, overflow-checked bounds/alignment/overlap guards,
 * blocked Cholesky/H_inv/GPTQ strip & tile sizing, verb dispatch, and
 * multi-stage scratch/grid/kernel planning live in freestanding Typed Alien-S
 * (ext/ml/kernels/rt_quant_suite_leaves.aln & rt_c8c_w8a8_qs_leaves.aln).
 * Pure-Alien PTX overlay (rt_cuda_quant_suite_ptx.h) is emitted by emit_ml_ptx.aln.
 * ------------------------------------------------------------------------- */

#include "rt_common.h"
#include <math.h>
#include <float.h>
#include <stddef.h>

#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#ifndef ALIEN_ML_HAVE_C8C_QUANT_SAMPLING_LEAVES
#error "Wave C8C requires -DALIEN_ML_HAVE_C8C_QUANT_SAMPLING_LEAVES and rt_c8c_* leaf objects"
#endif
#include "rt_cuda_quant_suite_ptx.h"
#endif

#define RT_QS_ERR(...) rt_op_errf(errcode, errbuf, errsz, __VA_ARGS__)
#define RT_QS_FAIL(...) (RT_QS_ERR(__VA_ARGS__), -1)

_Static_assert(DT_F32 == 0 && DT_F16 == 7 && DT_BF16 == 8 && DT_U8 == 9, "Quant Suite dtype ABI");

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
_Static_assert(RT_QS_FN_ACCUM_L2 == 0 && RT_QS_FN_COL_SQRT == 1 && RT_QS_FN_WANDA_BF16 == 2 &&
               RT_QS_FN_WANDA_F16 == 3 && RT_QS_FN_SP24_APPLY_LORA == 4 && RT_QS_FN_SP24_MASK_BF16 == 5 &&
               RT_QS_FN_SP24_MASK_F32 == 6 && RT_QS_FN_DIAG_SUM == 7 && RT_QS_FN_HESSIAN_DAMP == 8 &&
               RT_QS_FN_CHOL_PANEL == 9 && RT_QS_FN_CHOL_TRSM_R == 10 && RT_QS_FN_SET_EYE == 11 &&
               RT_QS_FN_TRSM_LEFT == 12 && RT_QS_FN_TRANSPOSE == 13 && RT_QS_FN_BF16_TO_F32 == 14 &&
               RT_QS_FN_GPTQ_BLK128 == 15 && RT_QS_FN_QUANT_W4_RTN == 16 && RT_QS_FN_AWQ_SCALES == 17 &&
               RT_QS_FN_AWQ_APPLY_W == 18 && RT_QS_FN_AWQ_FOLD_NORM == 19 && RT_QS_FN_QUANT_MXFP4 == 20 &&
               RT_QS_FN_TENSOR_AMAX == 21 && RT_QS_FN_NVFP4_SET_S2 == 22 && RT_QS_FN_QUANT_NVFP4 == 23 &&
               RT_QS_FN_MXFP4_GEMV_M1 == 24 && RT_QS_FN_MXFP4_GEMV_M8 == 25 && RT_QS_FN_MXFP4_GEMM_M16 == 26 &&
               RT_QS_FN_MXFP4_GEMM_M32 == 27 && RT_QS_FN_EVAL_LOGITS == 28 && RT_QS_FN_KL_DISTILL_BWD == 29 &&
               RT_QS_FN_COUNT == 30,
               "C8C kernel indices");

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

/* Pinned flat layouts matching QsSlot / QsArgs / QsPlan (rt_quant_suite_leaves.aln) and
 * C8cQsVerbSpec / C8cQsLaunchHdr (rt_c8c_w8a8_qs_leaves.aln). */
typedef struct { int64_t dev_ptr, numel, nbytes, alloc_bytes, dtype, present, slot_id; } RtQsSlotDesc;
typedef struct { int64_t op, d[11]; } RtQsArgsDesc;
typedef struct { int64_t fn_idx, gx, gy, bx, scratch_a, scratch_b, aux0, aux1, aux2, aux3, aux4, err_code; } RtQsPlanDesc;
typedef struct { int64_t op, nargs, nsl, opt_mask, ni, f_pos, f_kind, ni_post; } C8cQsVerbSpec;
typedef struct {
    uint32_t fn_idx, gx, gy, bx, np, pad;
    uint8_t k[12];
    uint8_t kpad[4];
    uint64_t v[12];
} C8cQsStage;
typedef struct {
    int64_t nstage, need_scratch, need_memset_off, need_capture;
    C8cQsStage st[3];
    uint64_t pad;
} C8cQsLaunch;

_Static_assert(offsetof(RtQsSlotDesc, dev_ptr) == 0 && offsetof(RtQsSlotDesc, numel) == 8 &&
               offsetof(RtQsSlotDesc, nbytes) == 16 && offsetof(RtQsSlotDesc, alloc_bytes) == 24 &&
               offsetof(RtQsSlotDesc, dtype) == 32 && offsetof(RtQsSlotDesc, present) == 40,
               "RtQsSlotDesc field offsets");
_Static_assert(sizeof(RtQsSlotDesc) == 56 && offsetof(RtQsSlotDesc, slot_id) == 48, "RtQsSlotDesc must match QsSlot");
_Static_assert(offsetof(RtQsArgsDesc, op) == 0,
               "RtQsArgsDesc field offsets");
_Static_assert(sizeof(RtQsArgsDesc) == 96 && offsetof(RtQsArgsDesc, d) == 8, "RtQsArgsDesc must match QsArgs");
_Static_assert(offsetof(RtQsPlanDesc, fn_idx) == 0 && offsetof(RtQsPlanDesc, gx) == 8 &&
               offsetof(RtQsPlanDesc, gy) == 16 && offsetof(RtQsPlanDesc, bx) == 24 &&
               offsetof(RtQsPlanDesc, scratch_b) == 40 && offsetof(RtQsPlanDesc, aux0) == 48 &&
               offsetof(RtQsPlanDesc, aux1) == 56 && offsetof(RtQsPlanDesc, aux2) == 64 &&
               offsetof(RtQsPlanDesc, aux3) == 72 && offsetof(RtQsPlanDesc, aux4) == 80,
               "RtQsPlanDesc field offsets");
_Static_assert(sizeof(RtQsPlanDesc) == 96 && offsetof(RtQsPlanDesc, scratch_a) == 32 &&
               offsetof(RtQsPlanDesc, err_code) == 88, "RtQsPlanDesc must match QsPlan");
_Static_assert(offsetof(C8cQsVerbSpec, op) == 0 && offsetof(C8cQsVerbSpec, nargs) == 8 &&
               offsetof(C8cQsVerbSpec, nsl) == 16 && offsetof(C8cQsVerbSpec, opt_mask) == 24 &&
               offsetof(C8cQsVerbSpec, ni) == 32 && offsetof(C8cQsVerbSpec, f_pos) == 40 &&
               offsetof(C8cQsVerbSpec, f_kind) == 48,
               "C8cQsVerbSpec field offsets");
_Static_assert(sizeof(C8cQsVerbSpec) == 64 && offsetof(C8cQsVerbSpec, ni_post) == 56, "C8cQsVerbSpec layout pin");
_Static_assert(offsetof(C8cQsStage, fn_idx) == 0 && offsetof(C8cQsStage, gx) == 4 && offsetof(C8cQsStage, gy) == 8 &&
               offsetof(C8cQsStage, bx) == 12 && offsetof(C8cQsStage, np) == 16,
               "C8cQsStage field offsets");
_Static_assert(sizeof(C8cQsStage) == 136 && offsetof(C8cQsStage, k) == 24 &&
               offsetof(C8cQsStage, v) == 40, "C8cQsStage layout pin");
_Static_assert(offsetof(C8cQsLaunch, nstage) == 0 && offsetof(C8cQsLaunch, need_scratch) == 8 &&
               offsetof(C8cQsLaunch, need_memset_off) == 16 && offsetof(C8cQsLaunch, need_capture) == 24,
               "C8cQsLaunch field offsets");
_Static_assert(sizeof(C8cQsLaunch) == 448 && offsetof(C8cQsLaunch, st) == 32, "C8cQsLaunch layout pin");

#ifndef ALIEN_ML_HAVE_W2F_LEAVES
#error "rt_cuda_quant_suite.h requires -DALIEN_ML_HAVE_W2F_LEAVES and rt_quant_suite_leaves.o"
#endif
extern int64_t qs_as_slot_fits(const uint8_t *slot, int64_t slot_len, int64_t dt, int64_t need, int64_t align);
extern int64_t qs_as_slot_overlap(const uint8_t *sa, int64_t sa_len, const uint8_t *sb, int64_t sb_len);
extern int64_t qs_as_chol_strip(int64_t n, int64_t is_hinv);
extern int64_t qs_as_plan_op(const uint8_t *args, int64_t args_len, const uint8_t *slots, int64_t slots_len,
                             uint8_t *plan, int64_t plan_len);
extern int64_t c8c_qs_classify_verb(const uint8_t *verb, int64_t vlen, int64_t nargs, uint8_t *out, int64_t olen);
extern int64_t c8c_qs_check_farg(int64_t f64_bits, int64_t f_kind, uint8_t *out, int64_t olen);
extern int64_t c8c_qs_scratch_plan(int64_t cur_a, int64_t cur_b, int64_t need_a, int64_t need_b, int64_t is_cap);
extern int64_t c8c_qs_damp_for_attempt(int64_t damp_f32_bits, int64_t attempt);
extern int64_t c8c_qs_chol_panel_plan(int64_t K, int64_t k0, uint8_t *out, int64_t olen);
extern int64_t c8c_qs_chol_strip_plan(int64_t K, int64_t rem, int64_t stp, int64_t s0, uint8_t *out, int64_t olen);
extern int64_t c8c_qs_hinv_step_plan(int64_t mode, int64_t K, int64_t pos, int64_t aux, uint8_t *out, int64_t olen);
extern int64_t c8c_qs_gptq_step_plan(int64_t K, int64_t col_off, uint8_t *out, int64_t olen);
extern int64_t c8c_qs_build_launch(int64_t op, const uint8_t *ar, int64_t alen, const uint8_t *pl, int64_t plen,
                                   int64_t f32_bits, int64_t scratch_a, int64_t small_dev, uint8_t *out, int64_t olen);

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
    free(qs);
    st->cu.qs_state = NULL;
    st->cu.qs_teardown = NULL;
}
#endif

static bool rt_qs_supported(RtState *st) {
    if (!st->is_cuda || !st->cu.loaded || st->cu.is_mock) return false;
    int major = 0;
    return st->cu.cuDeviceGetAttribute && st->cu.cuDeviceGetAttribute(&major, 75, st->cu.dev) == CUDA_SUCCESS && major >= 8;
}

static RtQsState *rt_qs_ensure(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.qs_state) return (RtQsState *)st->cu.qs_state;
    if (st->cu.is_capturing) {
        RT_QS_ERR("ERR_INVALID_ARG", "call QS_PREPARE before capture");
        return NULL;
    }
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    RT_QS_ERR("ERR_NO_CUDA", "quant_suite built without generated PTX overlay");
    return NULL;
#else
    RtQsState *qs = (RtQsState *)calloc(1, sizeof(*qs));
    if (!qs) {
        RT_QS_ERR("ERR_OOM", "quant suite state alloc failed");
        return NULL;
    }
    CUresult r = st->cu.cuModuleLoadDataEx(&qs->mod, RT_QS_PTX, 0, NULL, NULL);
    if (r != CUDA_SUCCESS) {
        free(qs);
        RT_QS_ERR("ERR_CUDA", "RT_QS_PTX load: %d", (int)r);
        return NULL;
    }
    for (int i = 0; i < RT_QS_FN_COUNT; ++i) {
        r = st->cu.cuModuleGetFunction(&qs->fn[i], qs->mod, RT_QS_FN_NAMES[i]);
        if (r != CUDA_SUCCESS) {
            (void)st->cu.cuModuleUnload(qs->mod);
            free(qs);
            RT_QS_ERR("ERR_CUDA", "RT_QS_PTX missing %s: %d", RT_QS_FN_NAMES[i], (int)r);
            return NULL;
        }
    }
    if (st->cu.cuMemAlloc_v2(&qs->small_dev, 64u) != CUDA_SUCCESS) {
        (void)st->cu.cuModuleUnload(qs->mod);
        free(qs);
        RT_QS_ERR("ERR_OOM", "quant suite scalar scratch alloc failed");
        return NULL;
    }
    st->cu.qs_state = qs;
    st->cu.qs_teardown = rt_qs_teardown;
    return qs;
#endif
}

static bool rt_qs_realloc_buf(RtState *st, CUdeviceptr *buf, size_t *bytes, size_t need,
                              const char *what, char *errcode, char *errbuf, size_t errsz) {
    if (*buf) {
        if (!st->poisoned) (void)rt_cuda_sync(st);
        (void)st->cu.cuMemFree_v2(*buf);
        *buf = 0;
        *bytes = 0;
    }
    if (st->cu.cuMemAlloc_v2(buf, need) != CUDA_SUCCESS)
        return RT_QS_ERR("ERR_OOM", "%s alloc", what);
    *bytes = need;
    return true;
}

static bool rt_qs_ensure_scratch(RtState *st, RtQsState *qs, size_t need_a, size_t need_b,
                                 char *errcode, char *errbuf, size_t errsz) {
    int64_t m = c8c_qs_scratch_plan((int64_t)qs->scratch_a_bytes, (int64_t)qs->scratch_b_bytes,
                                    (int64_t)need_a, (int64_t)need_b, st->cu.is_capturing ? 1 : 0);
    if (m < 0)
        return RT_QS_ERR("ERR_CAPTURE", "quant suite scratch realloc disallowed in capture");
    if ((m & 1) && !rt_qs_realloc_buf(st, &qs->scratch_a, &qs->scratch_a_bytes, need_a, "scratch_a", errcode, errbuf, errsz))
        return false;
    if ((m & 2) && !rt_qs_realloc_buf(st, &qs->scratch_b, &qs->scratch_b_bytes, need_b, "scratch_b", errcode, errbuf, errsz))
        return false;
    return true;
}

static bool rt_qs_load_slots(RtState *st, char **a, int n, uint32_t opt_mask, RtQsSlotDesc *ds, CUdeviceptr *p) {
    for (int i = 0; i < n; ++i) {
        uint64_t h = 0;
        memset(&ds[i], 0, sizeof(ds[i]));
        p[i] = 0;
        if (!rt_parse_u64(a[i], &h)) return false;
        if (h == 0) {
            if (((opt_mask >> i) & 1u) == 0u) return false;
            continue;
        }
        RtSlot *s = rt_lookup_handle(st, h);
        if (!s || !s->dev_ptr) return false;
        ds[i] = (RtQsSlotDesc){(int64_t)(uint64_t)s->dev_ptr, s->numel, (int64_t)(uint64_t)s->nbytes,
                               (int64_t)(uint64_t)s->alloc_bytes, (int64_t)s->dtype, 1, (int64_t)(uintptr_t)s};
        p[i] = s->dev_ptr;
    }
    return true;
}

static bool rt_qs_parse_ints(char **a, int n, int64_t *out) {
    for (int i = 0; i < n; ++i) { int v = 0; if (!rt_parse_int(a[i], &v)) return false; out[i] = v; }
    return true;
}

static bool rt_qs_parse_f32_checked(const char *s, int64_t f_kind, uint32_t *out_bits) {
    if (!s || !s[0]) return false;
    char *end = NULL;
    double d = strtod(s, &end);
    if (!end || *end != '\0') return false;
    uint64_t db = 0;
    memcpy(&db, &d, 8u);
    return c8c_qs_check_farg((int64_t)db, f_kind, (uint8_t *)out_bits, 4) != 0;
}

static int rt_qs_launch(RtState *st, RtQsState *qs, int fn_idx, unsigned gx, unsigned gy, unsigned bx,
                        void **params, char *errcode, char *errbuf, size_t errsz) {
    if (gx == 0 || gy == 0 || bx == 0) return 1;
    CUresult r = st->cu.cuLaunchKernel(qs->fn[fn_idx], gx, gy, 1u, bx, 1u, 1u, 0u, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS)
        return RT_QS_FAIL("ERR_CUDA", "quant suite %s failed: %d", RT_QS_FN_NAMES[fn_idx], (int)r);
    st->cuda_launches++;
    return 1;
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
    if (st->cu.cuMemcpyHtoD_v2(qs->small_dev + 8u, &zf, sizeof(zf)) != CUDA_SUCCESS)
        return RT_QS_FAIL("ERR_CUDA", "chol flag");
    (void)rt_cublas_set_stream(st, st->cu.stream);
    CUdeviceptr pf = qs->small_dev + 8u;
    for (uint32_t k0 = 0u; k0 < K; k0 += 64u) {
        uint64_t cp[6] = {0};
        if (c8c_qs_chol_panel_plan(K, k0, (uint8_t *)cp, (int64_t)sizeof(cp)) != 0)
            return RT_QS_FAIL("ERR_INVALID_ARG", "invalid quant tile plan");
        void *p1[] = {&pA, &K, &k0, &pf};
        if (rt_qs_launch(st, qs, RT_QS_FN_CHOL_PANEL, 1u, 1u, 64u, p1, errcode, errbuf, errsz) < 0) return -1;
        if (cp[1]) {
            uint32_t nb = (uint32_t)cp[0], rem = (uint32_t)cp[2];
            uint32_t stp = (uint32_t)qs_as_chol_strip((int64_t)rem, 0);
            void *p2[] = {&pA, &K, &k0};
            if (rt_qs_launch(st, qs, RT_QS_FN_CHOL_TRSM_R, (unsigned)cp[3], 1u, 64u, p2, errcode, errbuf, errsz) < 0) return -1;
            CUdeviceptr pL21 = pA + cp[4], pA22 = pA + cp[5];
            for (uint32_t s0 = 0u; s0 < rem; s0 += stp) {
                uint64_t sp[4] = {0};
                if (c8c_qs_chol_strip_plan(K, rem, stp, s0, (uint8_t *)sp, (int64_t)sizeof(sp)) != 0)
                    return RT_QS_FAIL("ERR_INVALID_ARG", "invalid quant tile plan");
                if (rt_qs_sgemm_fast(st, CUBLAS_OP_T, CUBLAS_OP_N, (int)sp[1], (int)sp[0], (int)nb, -1.0f,
                                     pL21, (int)K, pL21 + sp[2], (int)K, 1.0f, pA22 + sp[2], (int)K, false) != CUBLAS_STATUS_SUCCESS)
                    return RT_QS_FAIL("ERR_CUDA", "chol trailing SGEMM failed");
                st->cublas_calls++;
            }
        }
    }
    if (st->cu.cuStreamSynchronize(st->cu.stream) != CUDA_SUCCESS ||
        st->cu.cuMemcpyDtoH_v2(&zf, qs->small_dev + 8u, sizeof(zf)) != CUDA_SUCCESS)
            return RT_QS_FAIL("ERR_CUDA", "chol readback");
    *pd_ok = (zf == 0u);
    return 1;
}

static int rt_qs_hessian_cholesky_inv(RtState *st, const RtQsArgsDesc *ar, const RtQsPlanDesc *pl,
                                      const CUdeviceptr *p, uint32_t damp_bits,
                                      char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.is_capturing)
        return RT_QS_FAIL("ERR_INVALID_ARG", "QS_HESSIAN_CHOLESKY_INV outside capture");
    if (!rt_cublas_init(st))
        return RT_QS_FAIL("ERR_UNSUPPORTED", "QS_HESSIAN_CHOLESKY_INV requires cuBLAS");
    RtQsState *qs = rt_qs_ensure(st, errcode, errbuf, errsz);
    if (!qs || !rt_qs_ensure_scratch(st, qs, (size_t)pl->scratch_a, (size_t)pl->scratch_b, errcode, errbuf, errsz)) return -1;
    uint32_t uK = (uint32_t)ar->d[0];
    unsigned gx_kk = (unsigned)pl->aux0, gt = (unsigned)pl->aux1;
    CUdeviceptr pH = p[0], pU = p[1], pL = qs->scratch_a, pX = qs->scratch_b, pSum = qs->small_dev;
    void *pdsum[] = {&pH, &pSum, &uK};
    if (rt_qs_launch(st, qs, RT_QS_FN_DIAG_SUM, 1u, 1u, 256u, pdsum, errcode, errbuf, errsz) < 0) return -1;
    bool pd_ok = false;
    for (int att = 0; att < 6; ++att) {
        uint32_t db = (uint32_t)c8c_qs_damp_for_attempt((int64_t)damp_bits, att);
        float cur_damp = 0.0f;
        memcpy(&cur_damp, &db, 4u);
        void *pdamp[] = {&pH, &pL, &pSum, &uK, &cur_damp};
        if (rt_qs_launch(st, qs, RT_QS_FN_HESSIAN_DAMP, gx_kk, 1u, 256u, pdamp, errcode, errbuf, errsz) < 0 ||
            rt_qs_blocked_cholesky(st, qs, pL, uK, &pd_ok, errcode, errbuf, errsz) < 0) return -1;
        if (pd_ok) break;
    }
    if (!pd_ok)
        return RT_QS_FAIL("ERR_INTERNAL", "QS_HESSIAN_CHOLESKY_INV: not positive definite");
    void *peye[] = {&pX, &uK};
    if (rt_qs_launch(st, qs, RT_QS_FN_SET_EYE, gx_kk, 1u, 256u, peye, errcode, errbuf, errsz) < 0) return -1;
    (void)rt_cublas_set_stream(st, st->cu.stream);
    for (uint32_t k0 = 0u; k0 < uK; k0 += 64u) {
        uint64_t hs[7] = {0};
        if (c8c_qs_hinv_step_plan(0, uK, k0, 0, (uint8_t *)hs, (int64_t)sizeof(hs)) != 0)
            return RT_QS_FAIL("ERR_INVALID_ARG", "invalid quant tile plan");
        void *ptl[] = {&pL, &pX, &uK, &k0};
        if (rt_qs_launch(st, qs, RT_QS_FN_TRSM_LEFT, (unsigned)hs[2], 1u, 64u, ptl, errcode, errbuf, errsz) < 0) return -1;
        if (hs[3]) {
            if (rt_qs_sgemm_fast(st, CUBLAS_OP_N, CUBLAS_OP_N, (int)hs[1], (int)hs[3], (int)hs[0], -1.0f,
                                 pX + hs[4], (int)uK, pL + hs[5], (int)uK, 1.0f, pX + hs[6], (int)uK, false) != CUBLAS_STATUS_SUCCESS)
                return RT_QS_FAIL("ERR_CUDA", "L_inv trailing SGEMM failed");
            st->cublas_calls++;
        }
    }
    uint32_t strip = (uint32_t)qs_as_chol_strip((int64_t)uK, 1);
    for (uint32_t r0 = 0u; r0 < uK; r0 += strip) {
        uint64_t hs[7] = {0};
        if (c8c_qs_hinv_step_plan(1, uK, r0, strip, (uint8_t *)hs, (int64_t)sizeof(hs)) != 0)
            return RT_QS_FAIL("ERR_INVALID_ARG", "invalid quant tile plan");
        if (rt_qs_sgemm_fast(st, CUBLAS_OP_N, CUBLAS_OP_T, (int)hs[1], (int)hs[0], (int)hs[2], 1.0f,
                             pX + hs[3], (int)uK, pX + hs[4], (int)uK, 0.0f, pL + hs[5], (int)uK, false) != CUBLAS_STATUS_SUCCESS)
            return RT_QS_FAIL("ERR_CUDA", "H_inv SGEMM failed");
        st->cublas_calls++;
    }
    if (rt_qs_blocked_cholesky(st, qs, pL, uK, &pd_ok, errcode, errbuf, errsz) < 0) return -1;
    if (!pd_ok)
        return RT_QS_FAIL("ERR_INTERNAL", "QS_HESSIAN_CHOLESKY_INV: H_inv Cholesky failed");
    void *ptr[] = {&pL, &pU, &uK};
    return rt_qs_launch(st, qs, RT_QS_FN_TRANSPOSE, gt, gt, 256u, ptr, errcode, errbuf, errsz);
}

static int rt_qs_gptq_quant_w4(RtState *st, const RtQsArgsDesc *ar, const RtQsPlanDesc *pl,
                               const RtQsSlotDesc *ds, const CUdeviceptr *p,
                               char *errcode, char *errbuf, size_t errsz) {
    RtQsState *qs = rt_qs_ensure(st, errcode, errbuf, errsz);
    if (!qs) return -1;
    uint32_t uN = (uint32_t)ar->d[0], uK = (uint32_t)ar->d[1], uGrid = (uint32_t)ar->d[3];
    CUdeviceptr p0 = p[0], p1 = p[1], p2 = p[2], p3 = p[3];
    if (!ds[1].present) {
        void *prtn[] = {&p0, &p2, &p3, &uN, &uK};
        return rt_qs_launch(st, qs, (int)pl->fn_idx, (unsigned)pl->gx, 1u, 256u, prtn, errcode, errbuf, errsz);
    }
    if (!rt_cublas_init(st))
        return RT_QS_FAIL("ERR_UNSUPPORTED", "QS_GPTQ_QUANT_W4 requires cuBLAS");
    if (!rt_qs_ensure_scratch(st, qs, (size_t)pl->scratch_a, (size_t)pl->scratch_b, errcode, errbuf, errsz)) return -1;
    CUdeviceptr pww = qs->scratch_a, peb = qs->scratch_b;
    uint64_t nk = (uint64_t)pl->aux0;
    void *pcv[] = {&p0, &pww, &nk};
    if (rt_qs_launch(st, qs, (int)pl->fn_idx, (unsigned)pl->gx, 1u, 256u, pcv, errcode, errbuf, errsz) < 0) return -1;
    (void)rt_cublas_set_stream(st, st->cu.stream);
    for (uint32_t col_off = 0u; col_off < uK; col_off += 128u) {
        void *pb[] = {&pww, &p1, &p2, &p3, &peb, &uN, &uK, &col_off, &uGrid};
        if (rt_qs_launch(st, qs, RT_QS_FN_GPTQ_BLK128, (unsigned)pl->aux1, 1u, 128u, pb, errcode, errbuf, errsz) < 0) return -1;
        uint64_t gs[4] = {0};
        if (c8c_qs_gptq_step_plan(uK, col_off, (uint8_t *)gs, (int64_t)sizeof(gs)) != 0)
            return RT_QS_FAIL("ERR_INVALID_ARG", "invalid quant tile plan");
        if (gs[0]) {
            if (rt_qs_sgemm_fast(st, CUBLAS_OP_N, CUBLAS_OP_N, (int)gs[1], (int)uN, 128, -1.0f,
                                 p1 + gs[2], (int)uK, peb, 128, 1.0f, pww + gs[3], (int)uK, false) != CUBLAS_STATUS_SUCCESS)
                return RT_QS_FAIL("ERR_CUDA", "QS_GPTQ_QUANT_W4 trailing SGEMM failed");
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
    C8cQsVerbSpec sp;
    int64_t cls = c8c_qs_classify_verb((const uint8_t *)verb, (int64_t)strnlen(verb, 33u), (int64_t)(ntoks - 3),
                                       (uint8_t *)&sp, (int64_t)sizeof(sp));
    if (cls == 0) return 0;
    payload[0] = '\0';
    if (!rt_qs_supported(st))
        return RT_QS_FAIL("ERR_UNSUPPORTED", "QS requires sm_80+ CUDA");
    if (cls == -2)
        return RT_QS_FAIL("ERR_PARSE", "unknown QS verb");
    if (cls == -1)
        return RT_QS_FAIL("ERR_PARSE", "%s expects %lld args", verb, (long long)sp.nargs);
    if (sp.op == 0) {
        if (!rt_qs_ensure(st, errcode, errbuf, errsz)) return -1;
        (void)rt_cublas_init(st);
        snprintf(payload, psz, "ready");
        return 1;
    }
    char **a = toks + 3;
    RtQsSlotDesc ds[5];
    CUdeviceptr p[5];
    RtQsArgsDesc ar = {.op = sp.op};
    RtQsPlanDesc pl = {0};
    uint32_t fb = 0u;
    if (!rt_qs_load_slots(st, a, (int)sp.nsl, (uint32_t)sp.opt_mask, ds, p) ||
        !rt_qs_parse_ints(a + sp.nsl, (int)sp.ni, ar.d) ||
        (sp.f_pos >= 0 && !rt_qs_parse_f32_checked(a[sp.f_pos], sp.f_kind, &fb)) ||
        (sp.ni_post > 0 && !rt_qs_parse_ints(a + sp.f_pos + 1, (int)sp.ni_post, ar.d + sp.ni)) ||
        qs_as_plan_op((const uint8_t *)&ar, (int64_t)sizeof(ar), (const uint8_t *)ds,
                      (int64_t)((size_t)sp.nsl * sizeof(RtQsSlotDesc)),
                      (uint8_t *)&pl, (int64_t)sizeof(pl)) != 0)
        return RT_QS_FAIL("ERR_INVALID_ARG", "%s: invalid args, dtype, alignment, shape, or alias", verb);
    if (sp.op == 6) {
        if (!rt_cublas_init(st) || !st->cublas.cublasGemmEx)
            return RT_QS_FAIL("ERR_UNSUPPORTED", "QS_HESSIAN_ACCUM requires cuBLAS GemmEx");
        (void)rt_cublas_set_stream(st, st->cu.stream);
        float al = 1.0f, bt = 1.0f;
        int M = (int)ar.d[0], K = (int)ar.d[1];
        if (st->cublas.cublasGemmEx(st->cublas.handle, CUBLAS_OP_N, CUBLAS_OP_T, K, K, M, &al,
                                    (const void *)(uintptr_t)p[0], CUDA_R_16BF, K,
                                    (const void *)(uintptr_t)p[0], CUDA_R_16BF, K, &bt,
                                    (void *)(uintptr_t)p[1], CUDA_R_32F, K, CUBLAS_COMPUTE_32F, CUBLAS_GEMM_DEFAULT) != CUBLAS_STATUS_SUCCESS)
            return RT_QS_FAIL("ERR_CUDA", "QS_HESSIAN_ACCUM failed");
        st->cublas_calls++;
        return 1;
    }
    if (sp.op == 7) return rt_qs_hessian_cholesky_inv(st, &ar, &pl, p, fb, errcode, errbuf, errsz);
    if (sp.op == 9) return rt_qs_gptq_quant_w4(st, &ar, &pl, ds, p, errcode, errbuf, errsz);
    RtQsState *qs = rt_qs_ensure(st, errcode, errbuf, errsz);
    if (!qs) return -1;
    if (sp.op == 10 && !rt_qs_ensure_scratch(st, qs, (size_t)pl.scratch_a, 0u, errcode, errbuf, errsz)) return -1;
    C8cQsLaunch kd;
    if (c8c_qs_build_launch(sp.op, (const uint8_t *)&ar, (int64_t)sizeof(ar), (const uint8_t *)&pl,
                            (int64_t)sizeof(pl), (int64_t)fb, (int64_t)(uint64_t)qs->scratch_a,
                            (int64_t)(uint64_t)qs->small_dev, (uint8_t *)&kd, (int64_t)sizeof(kd)) != 0)
        return RT_QS_FAIL("ERR_INVALID_ARG", "%s: launch build failed", verb);
    if (kd.need_capture) {
        uint64_t hs[5] = {0};
        for (int i = 0; i < (int)sp.nsl; ++i) (void)rt_parse_u64(a[i], &hs[i]);
        if (!rt_cuda_flash_capture_slots(st, hs, (int)sp.nsl, errcode, errbuf, errsz)) return -1;
    }
    if (kd.need_memset_off &&
        st->cu.cuMemsetD32Async(qs->small_dev + (uint64_t)kd.need_memset_off, 0u, 1u, st->cu.stream) != CUDA_SUCCESS)
        return RT_QS_FAIL("ERR_CUDA", "memset");
    for (int s = 0; s < (int)kd.nstage; ++s) {
        const C8cQsStage *cs = &kd.st[s];
        uint32_t bits[12];
        void *pr[12];
        for (uint32_t i = 0; i < cs->np; ++i) {
            bits[i] = (uint32_t)cs->v[i];
            if (cs->k[i] == 0) pr[i] = &p[cs->v[i]];
            else if (cs->k[i] == 1 || cs->k[i] == 3) pr[i] = &bits[i];
            else pr[i] = (void *)&cs->v[i];
        }
        if (rt_qs_launch(st, qs, (int)cs->fn_idx, cs->gx, cs->gy, cs->bx, pr, errcode, errbuf, errsz) < 0) return -1;
    }
    return 1;
}

#undef RT_QS_FAIL
#undef RT_QS_ERR
#endif /* ALIEN_ML_RT_CUDA_QUANT_SUITE_H */
