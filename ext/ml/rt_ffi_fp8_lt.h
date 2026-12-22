#ifndef ALIEN_ML_RT_FFI_FP8_LT_H
#define ALIEN_ML_RT_FFI_FP8_LT_H

/* In-process C ABI bindings for production cuBLASLt FP8 GEMM + epilogues + scaling + amax
 * (ext/ml/rt_cublaslt_fp8.h) with an exact double-precision CPU reference implementation
 * and strict CUDA-Graph capture safety:
 *   - alien_ml_ffi_fp8_lt_prepare
 *   - alien_ml_ffi_fp8_lt_gemm_ex
 *
 * Included by ext/ml/alien_ml_rt_lib.c after ffi_enter/ffi_leave/ffi_fail/ffi_check_poison/
 * ffi_join_async_if_pending and before ALIEN_ML_RT_FFI_SELFTEST.
 */

#include <float.h>
#include <limits.h>
#include <math.h>
#include <stddef.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>

#if defined(__GNUC__) || defined(__clang__)
#pragma GCC diagnostic push
#pragma GCC diagnostic ignored "-Wunused-function"
#endif
#include "rt_cublaslt_fp8.h"
#if defined(__GNUC__) || defined(__clang__)
#pragma GCC diagnostic pop
#endif

_Static_assert(RT_FFI_FP8_DT_E4M3 == (uint32_t)RT_FP8_DT_E4M3 &&
                   RT_FFI_FP8_DT_E5M2 == (uint32_t)RT_FP8_DT_E5M2 &&
                   RT_FFI_FP8_DT_BF16 == (uint32_t)RT_FP8_DT_BF16 &&
                   RT_FFI_FP8_DT_FP16 == (uint32_t)RT_FP8_DT_FP16 &&
                   RT_FFI_FP8_DT_F32 == (uint32_t)RT_FP8_DT_F32,
               "RtFfiFp8Lt dtype enum mismatch");
_Static_assert(RT_FFI_FP8_EPI_NONE == (uint32_t)RT_FP8_EPI_NONE &&
                   RT_FFI_FP8_EPI_BIAS == (uint32_t)RT_FP8_EPI_BIAS &&
                   RT_FFI_FP8_EPI_RELU == (uint32_t)RT_FP8_EPI_RELU &&
                   RT_FFI_FP8_EPI_RELU_BIAS == (uint32_t)RT_FP8_EPI_RELU_BIAS &&
                   RT_FFI_FP8_EPI_GELU == (uint32_t)RT_FP8_EPI_GELU &&
                   RT_FFI_FP8_EPI_GELU_BIAS == (uint32_t)RT_FP8_EPI_GELU_BIAS &&
                   RT_FFI_FP8_EPI_SILU == (uint32_t)RT_FP8_EPI_SILU &&
                   RT_FFI_FP8_EPI_SILU_BIAS == (uint32_t)RT_FP8_EPI_SILU_BIAS,
               "RtFfiFp8Lt epilogue enum mismatch");
_Static_assert(RT_FFI_FP8_SCALE_NONE == (uint32_t)RT_FP8_SCALE_NONE &&
                   RT_FFI_FP8_SCALE_TENSOR == (uint32_t)RT_FP8_SCALE_TENSOR &&
                   RT_FFI_FP8_SCALE_ROWWISE == (uint32_t)RT_FP8_SCALE_ROWWISE,
               "RtFfiFp8Lt scale_mode enum mismatch");
_Static_assert(sizeof(RtFfiFp8LtGemmDesc) == 160 &&
                   offsetof(RtFfiFp8LtGemmDesc, a_h) == 0 &&
                   offsetof(RtFfiFp8LtGemmDesc, b_h) == 8 &&
                   offsetof(RtFfiFp8LtGemmDesc, c_h) == 16 &&
                   offsetof(RtFfiFp8LtGemmDesc, d_h) == 24 &&
                   offsetof(RtFfiFp8LtGemmDesc, bias_h) == 32 &&
                   offsetof(RtFfiFp8LtGemmDesc, scale_a_h) == 40 &&
                   offsetof(RtFfiFp8LtGemmDesc, scale_b_h) == 48 &&
                   offsetof(RtFfiFp8LtGemmDesc, scale_c_h) == 56 &&
                   offsetof(RtFfiFp8LtGemmDesc, scale_d_h) == 64 &&
                   offsetof(RtFfiFp8LtGemmDesc, amax_d_h) == 72 &&
                   offsetof(RtFfiFp8LtGemmDesc, row_amax_d_h) == 80 &&
                   offsetof(RtFfiFp8LtGemmDesc, M) == 88 &&
                   offsetof(RtFfiFp8LtGemmDesc, N) == 96 &&
                   offsetof(RtFfiFp8LtGemmDesc, K) == 104 &&
                   offsetof(RtFfiFp8LtGemmDesc, alpha) == 112 &&
                   offsetof(RtFfiFp8LtGemmDesc, beta) == 116 &&
                   offsetof(RtFfiFp8LtGemmDesc, a_dtype) == 120 &&
                   offsetof(RtFfiFp8LtGemmDesc, b_dtype) == 124 &&
                   offsetof(RtFfiFp8LtGemmDesc, d_dtype) == 128 &&
                   offsetof(RtFfiFp8LtGemmDesc, bias_dtype) == 132 &&
                   offsetof(RtFfiFp8LtGemmDesc, epilogue) == 136 &&
                   offsetof(RtFfiFp8LtGemmDesc, scale_mode) == 140 &&
                   offsetof(RtFfiFp8LtGemmDesc, trans_a) == 144 &&
                   offsetof(RtFfiFp8LtGemmDesc, trans_b) == 148 &&
                   offsetof(RtFfiFp8LtGemmDesc, fast_accum) == 152 &&
                   offsetof(RtFfiFp8LtGemmDesc, reserved) == 156,
               "RtFfiFp8LtGemmDesc ABI layout mismatch");

typedef struct {
    uint64_t handle;
    uint64_t present;
    uint64_t dtype;
    int64_t numel;
    uint64_t ptr;
    uint64_t nbytes;
} W4dFp8Slot;

typedef struct {
    uint64_t mk;
    uint64_t nk;
    uint64_t mn;
    uint64_t d_rt_dt;
    uint64_t bias_rt_dt;
    uint64_t req_mask;
    uint64_t flags;
} W4dFp8Plan;

_Static_assert(sizeof(W4dFp8Slot) == 48 && offsetof(W4dFp8Slot, handle) == 0 && offsetof(W4dFp8Slot, present) == 8 &&
               offsetof(W4dFp8Slot, dtype) == 16 && offsetof(W4dFp8Slot, numel) == 24 &&
               offsetof(W4dFp8Slot, ptr) == 32 && offsetof(W4dFp8Slot, nbytes) == 40, "W4dFp8Slot layout");
_Static_assert(sizeof(W4dFp8Plan) == 56 && offsetof(W4dFp8Plan, mk) == 0 && offsetof(W4dFp8Plan, nk) == 8 &&
               offsetof(W4dFp8Plan, mn) == 16 && offsetof(W4dFp8Plan, d_rt_dt) == 24 &&
               offsetof(W4dFp8Plan, bias_rt_dt) == 32 && offsetof(W4dFp8Plan, req_mask) == 40 &&
               offsetof(W4dFp8Plan, flags) == 48, "W4dFp8Plan layout");

#ifdef ALIEN_ML_HAVE_W4D_LEAVES
extern int64_t w4d_fp8_validate_desc(const uint8_t *desc, int64_t dlen, uint8_t *plan, int64_t plen);
extern int64_t w4d_fp8_validate_slots(const uint8_t *desc, int64_t dlen, const uint8_t *slots, int64_t slen,
                                      const uint8_t *plan, int64_t plen);
extern int64_t w4d_fp8_err_is_oom(const uint8_t *msg, int64_t mlen);
#endif

/* -------------------------------------------------------------------------
 * Session-scoped RtFp8LtEngine lifecycle (stored on st->cu.fp8_lt_state,
 * torn down by rt_cuda_shutdown AFTER rt_cgraph_shutdown_all and BEFORE
 * rt_cublaslt_shutdown, and notified on STREAM_FREE).
 * ------------------------------------------------------------------------- */

/* Host-only teardown for abandoned/poisoned sessions (skips CUDA driver frees). */
static void ffi_fp8_lt_abandon_session(RtState *st) {
    if (!st || !st->cu.fp8_lt_state) return;
    RtFp8LtEngine *eng = (RtFp8LtEngine *)st->cu.fp8_lt_state;
    rt_fp8_lt_engine_abandon_host(eng);
    free(eng);
    st->cu.fp8_lt_state = NULL;
    st->cu.fp8_lt_teardown = NULL;
    st->cu.fp8_lt_on_stream_free = NULL;
}

#ifdef ALIEN_ML_HAVE_W4D_LEAVES
static void ffi_fp8_lt_teardown_hook(void *vp) {
    RtState *st = (RtState *)vp;
    if (!st || !st->cu.fp8_lt_state) return;
    RtFp8LtEngine *eng = (RtFp8LtEngine *)st->cu.fp8_lt_state;
    if (eng->initialized) rt_fp8_lt_engine_free(st, eng);
    free(eng);
    st->cu.fp8_lt_state = NULL;
    st->cu.fp8_lt_teardown = NULL;
    st->cu.fp8_lt_on_stream_free = NULL;
}

static void ffi_fp8_lt_on_stream_free_hook(void *vp, CUstream stream) {
    RtState *st = (RtState *)vp;
    if (!st || !st->cu.fp8_lt_state) return;
    RtFp8LtEngine *eng = (RtFp8LtEngine *)st->cu.fp8_lt_state;
    rt_fp8_lt_on_stream_free(st, eng, stream);
}

static bool ffi_fp8_lt_has_cuda_driver_apis(const RtState *st) {
    return st != NULL && st->cu.loaded &&
           st->cu.cuMemAlloc_v2 != NULL && st->cu.cuMemFree_v2 != NULL &&
           st->cu.cuModuleLoadDataEx != NULL && st->cu.cuModuleGetFunction != NULL &&
           st->cu.cuLaunchKernel != NULL;
}

static bool ffi_fp8_lt_err_is_oom(const char *msg) {
    if (!msg) return false;
    return w4d_fp8_err_is_oom((const uint8_t *)msg, (int64_t)strlen(msg)) != 0;
}

/* Ensures the session's RtFp8LtEngine is initialized on st->cu.fp8_lt_state; never initializes during capture. */
static int32_t ffi_fp8_lt_ensure_engine(RtState *st, bool capturing, RtFp8LtEngine **out_eng) {
    RtFp8LtEngine *eng = (RtFp8LtEngine *)st->cu.fp8_lt_state;
    if (eng != NULL && eng->initialized) {
        *out_eng = eng;
        return RT_FFI_OK;
    }
    if (capturing) {
        return ffi_fail(RT_FFI_E_UNSUPPORTED,
                        "ERR_CAPTURE fp8_lt engine not prepared; call alien_ml_ffi_fp8_lt_prepare before capture");
    }
    if (!ffi_fp8_lt_has_cuda_driver_apis(st)) {
        return ffi_fail(RT_FFI_E_UNSUPPORTED,
                        "ERR_NO_CUDA fp8_lt requires CUDA driver alloc/module/launch APIs");
    }
    if (eng == NULL) {
        eng = (RtFp8LtEngine *)calloc(1, sizeof(*eng));
        if (eng == NULL) {
            return ffi_fail(RT_FFI_E_OOM, "ERR_OOM fp8_lt failed to allocate engine state");
        }
        st->cu.fp8_lt_state = eng;
        st->cu.fp8_lt_teardown = ffi_fp8_lt_teardown_hook;
        st->cu.fp8_lt_on_stream_free = ffi_fp8_lt_on_stream_free_hook;
    }
    char errbuf[256] = {0};
    if (!rt_fp8_lt_engine_init(st, eng, errbuf, sizeof(errbuf))) {
        bool no_lt = strstr(errbuf, "libcublasLt unavailable") != NULL ||
                     strstr(errbuf, "could not load cuBLASLt") != NULL ||
                     strstr(errbuf, "missing cuBLASLt symbol") != NULL;
        return ffi_fail(no_lt ? RT_FFI_E_UNSUPPORTED : RT_FFI_E_CUDA,
                        "%s %s", no_lt ? "ERR_UNSUPPORTED" : "ERR_CUDA",
                        errbuf[0] ? errbuf : "fp8_lt engine init failed");
    }
    *out_eng = eng;
    return RT_FFI_OK;
}

/* -------------------------------------------------------------------------
 * Bit-exact OFP8 (E4M3FN & E5M2) codecs and scalar helpers for CPU reference
 * ------------------------------------------------------------------------- */

static inline float ffi_fp8_lt_load_elem(const void *ptr, int64_t idx, uint32_t dt) {
    switch (dt) {
        case RT_FFI_FP8_DT_E4M3: return ffi_ofp8_e4m3_to_f32(((const uint8_t *)ptr)[idx]);
        case RT_FFI_FP8_DT_E5M2: return rt_f16_to_f32((uint16_t)((uint32_t)((const uint8_t *)ptr)[idx] << 8));
        case RT_FFI_FP8_DT_BF16: return rt_bf16_to_f32(((const uint16_t *)ptr)[idx]);
        case RT_FFI_FP8_DT_FP16: return rt_f16_to_f32(((const uint16_t *)ptr)[idx]);
        case RT_FFI_FP8_DT_F32:  return ((const float *)ptr)[idx];
        default:                 return 0.0f;
    }
}

static inline void ffi_fp8_lt_store_elem(void *ptr, int64_t idx, uint32_t dt, float val, float sc_d) {
    switch (dt) {
        case RT_FFI_FP8_DT_E4M3: ((uint8_t *)ptr)[idx] = ffi_swish_ln_f32_to_e4m3(val * sc_d); break;
        case RT_FFI_FP8_DT_E5M2: ((uint8_t *)ptr)[idx] = ffi_swish_ln_f32_to_e5m2(val * sc_d); break;
        case RT_FFI_FP8_DT_BF16: ((uint16_t *)ptr)[idx] = rt_f32_to_bf16(val); break;
        case RT_FFI_FP8_DT_FP16: ((uint16_t *)ptr)[idx] = rt_f32_to_f16(val); break;
        case RT_FFI_FP8_DT_F32:  ((float *)ptr)[idx] = val; break;
        default: break;
    }
}

static inline double ffi_fp8_lt_apply_act(double v, uint32_t epilogue) {
    uint32_t act = epilogue >> 1; /* 0=NONE, 1=RELU, 2=GELU, 3=SILU */
    if (act == 0u || isnan(v)) return v;
    if (act == 1u) {
        return v < 0.0 ? 0.0 : v;
    }
    if (act == 2u) {
        /* Matches cuBLASLt / F.gelu(..., approximate="tanh") and PTX post-epilogue. */
        if (v < -12.0) return 0.0;
        if (v > 12.0) return v;
        double u = 0.7978845608028654 * (v + 0.044715 * v * v * v);
        return 0.5 * v * (1.0 + tanh(u));
    }
    /* SILU: x * sigmoid(x), returning +0.0 for v < -88 (IEEE-safe against -Inf * 0 = NaN and -0.0). */
    if (v < -88.0) return 0.0;
    if (v >= 0.0) return v / (1.0 + exp(-v));
    double e = exp(v);
    return v * (e / (1.0 + e));
}

static inline float ffi_fp8_lt_max_nan_f32(float a, float b) {
    if (isnan(a) || isnan(b)) return NAN;
    return a >= b ? a : b;
}

/* Reuses ffi_swish_ln_invalidate_writes from rt_ffi_swish_ln.h. */

/* -------------------------------------------------------------------------
 * Exact Double-Precision CPU Reference Implementation
 * ------------------------------------------------------------------------- */

static int32_t ffi_fp8_lt_gemm_cpu(const RtSlot *sa, const RtSlot *sb, const RtSlot *sc, RtSlot *sd,
                                   const RtSlot *sbias, const RtSlot *ssca, const RtSlot *sscb,
                                   const RtSlot *sscc, const RtSlot *sscd,
                                   RtSlot *samax, RtSlot *sramax,
                                   const RtFfiFp8LtGemmDesc *desc) {
    const int64_t M = desc->M;
    const int64_t N = desc->N;
    const int64_t K = desc->K;
    const bool trans_a = (desc->trans_a != 0u);
    const bool trans_b = (desc->trans_b != 0u);
    const bool d_is_fp8 = (desc->d_dtype == RT_FFI_FP8_DT_E4M3 || desc->d_dtype == RT_FFI_FP8_DT_E5M2);
    const bool has_bias = rt_fp8_epi_has_bias((RtFp8Epilogue)desc->epilogue);
    const bool has_c = (desc->beta != 0.0f && sc != NULL);

    const float *sca_p = ssca ? (const float *)ssca->host_ptr : NULL;
    const float *scb_p = sscb ? (const float *)sscb->host_ptr : NULL;
    const float sc_c = (d_is_fp8 && has_c && sscc != NULL) ? ((const float *)sscc->host_ptr)[0] : 1.0f;
    const float sc_d = (d_is_fp8 && sscd != NULL) ? ((const float *)sscd->host_ptr)[0] : 1.0f;

    double tensor_mul = (double)desc->alpha;
    if (desc->scale_mode == RT_FFI_FP8_SCALE_TENSOR) {
        if (sca_p) tensor_mul *= (double)sca_p[0];
        if (scb_p) tensor_mul *= (double)scb_p[0];
    }

    float global_amax = 0.0f;
    for (int64_t r = 0; r < M; ++r) {
        double row_mul = tensor_mul;
        if (desc->scale_mode == RT_FFI_FP8_SCALE_ROWWISE && sca_p) {
            row_mul *= (double)sca_p[r];
        }
        float row_amax = 0.0f;
        for (int64_t c = 0; c < N; ++c) {
            double acc = 0.0;
            for (int64_t p = 0; p < K; ++p) {
                int64_t a_idx = trans_a ? (p * M + r) : (r * K + p);
                int64_t b_idx = trans_b ? (c * K + p) : (p * N + c);
                double av = (double)ffi_fp8_lt_load_elem(sa->host_ptr, a_idx, desc->a_dtype);
                double bv = (double)ffi_fp8_lt_load_elem(sb->host_ptr, b_idx, desc->b_dtype);
                acc += av * bv;
            }
            double v = acc * row_mul;
            if (desc->scale_mode == RT_FFI_FP8_SCALE_ROWWISE && scb_p) {
                v *= (double)scb_p[c];
            }
            int64_t out_idx = r * N + c;
            if (has_c) {
                double cv = (double)ffi_fp8_lt_load_elem(sc->host_ptr, out_idx, desc->d_dtype);
                if (d_is_fp8) cv *= (double)sc_c;
                v += (double)desc->beta * cv;
            }
            if (has_bias && sbias != NULL) {
                v += (double)ffi_fp8_lt_load_elem(sbias->host_ptr, c, desc->bias_dtype);
            }
            v = ffi_fp8_lt_apply_act(v, desc->epilogue);
            float vf = (float)v;
            float abs_v = isnan(vf) ? NAN : fabsf(vf);
            row_amax = ffi_fp8_lt_max_nan_f32(row_amax, abs_v);
            ffi_fp8_lt_store_elem(sd->host_ptr, out_idx, desc->d_dtype, vf, sc_d);
        }
        if (sramax != NULL) {
            ((float *)sramax->host_ptr)[r] = row_amax;
        }
        global_amax = ffi_fp8_lt_max_nan_f32(global_amax, row_amax);
    }
    if (samax != NULL) {
        ((float *)samax->host_ptr)[0] = global_amax;
    }
    return RT_FFI_OK;
}

/* -------------------------------------------------------------------------
 * Public C ABI Entry Points
 * ------------------------------------------------------------------------- */

#endif

RT_FFI_API int32_t alien_ml_ffi_fp8_lt_prepare(RtFfiState *handle, int64_t scratch_bytes) {
#ifndef ALIEN_ML_HAVE_W4D_LEAVES
    (void)handle;
    (void)scratch_bytes;
    return ffi_fail(RT_FFI_E_UNSUPPORTED, "ERR_UNSUPPORTED fp8_lt_prepare requires -DALIEN_ML_HAVE_W4D_LEAVES");
#else
    if (scratch_bytes < 0) {
        return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG fp8_lt_prepare negative scratch_bytes");
    }
    if ((uint64_t)scratch_bytes > SIZE_MAX) {
        return ffi_fail(RT_FFI_E_OOM, "ERR_OOM fp8_lt_prepare scratch_bytes exceeds address space");
    }

    RtState *st = NULL;
    int32_t rc = ffi_enter(handle, false, &st);
    if (rc != RT_FFI_OK) return rc;
    rc = ffi_check_poison(st);
    if (rc != RT_FFI_OK) return ffi_leave(rc);

    if (!st->is_cuda) {
        return ffi_leave(RT_FFI_OK);
    }

    int cap_st = rt_cuda_capture_state(st);
    if (cap_st < 0) {
        st->poisoned = true;
        return ffi_leave(ffi_fail(RT_FFI_E_POISONED,
                                  "ERR_SESSION_POISONED CUDA stream query failed in fp8_lt_prepare"));
    }
    if (cap_st > 0) {
        return ffi_leave(ffi_fail(RT_FFI_E_UNSUPPORTED,
                                  "ERR_CAPTURE alien_ml_ffi_fp8_lt_prepare must be called before CUDA Graph capture"));
    }
    if (!ffi_join_async_if_pending(st)) {
        return ffi_leave(ffi_fail(RT_FFI_E_POISONED,
                                  "ERR_SESSION_POISONED async plan join failed before fp8_lt_prepare"));
    }

    RtFp8LtEngine *eng = NULL;
    rc = ffi_fp8_lt_ensure_engine(st, false, &eng);
    if (rc != RT_FFI_OK) return ffi_leave(rc);

    char errbuf[256] = {0};
    if (!rt_fp8_lt_engine_warmup_stream(st, eng, st->cu.stream, (size_t)scratch_bytes,
                                        errbuf, sizeof(errbuf))) {
        bool is_oom = ffi_fp8_lt_err_is_oom(errbuf);
        return ffi_leave(ffi_fail(is_oom ? RT_FFI_E_OOM : RT_FFI_E_CUDA,
                                  "%s %s", is_oom ? "ERR_OOM" : "ERR_CUDA",
                                  errbuf[0] ? errbuf : "fp8_lt_prepare warmup failed"));
    }
    return ffi_leave(RT_FFI_OK);
#endif
}

RT_FFI_API int32_t alien_ml_ffi_fp8_lt_gemm_ex(RtFfiState *handle, const RtFfiFp8LtGemmDesc *desc) {
    if (desc == NULL) {
        return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG fp8_lt_gemm_ex NULL desc");
    }
#ifndef ALIEN_ML_HAVE_W4D_LEAVES
    (void)handle;
    return ffi_fail(RT_FFI_E_UNSUPPORTED, "ERR_UNSUPPORTED fp8_lt_gemm_ex requires -DALIEN_ML_HAVE_W4D_LEAVES");
#else
    W4dFp8Plan pl;
    memset(&pl, 0, sizeof(pl));
    int64_t drc = w4d_fp8_validate_desc((const uint8_t *)desc, (int64_t)sizeof(*desc),
                                        (uint8_t *)&pl, (int64_t)sizeof(pl));
    if (drc != 0) {
        if (drc == -5 || drc == -6 || drc == -7 || drc == -10) {
            return ffi_fail(RT_FFI_E_DTYPE,
                            "ERR_DTYPE fp8_lt_gemm_ex invalid dtype (%d: a=%u b=%u d=%u bias=%u)",
                            (int)drc, desc->a_dtype, desc->b_dtype, desc->d_dtype, desc->bias_dtype);
        }
        if (drc == -3 || drc == -15) {
            return ffi_fail(RT_FFI_E_INVAL,
                            "ERR_SHAPE fp8_lt_gemm_ex invalid dimensions or overflow (%d: M=%" PRId64 " N=%" PRId64
                            " K=%" PRId64 ")",
                            (int)drc, desc->M, desc->N, desc->K);
        }
        return ffi_fail(RT_FFI_E_INVAL,
                        "ERR_INVALID_ARG fp8_lt_gemm_ex invalid descriptor (%d: epi=%u scale_mode=%u)",
                        (int)drc, desc->epilogue, desc->scale_mode);
    }
    bool has_bias = (pl.flags & 1u) != 0u;

    RtState *st = NULL;
    int32_t rc = ffi_enter(handle, false, &st);
    if (rc != RT_FFI_OK) return rc;
    rc = ffi_check_poison(st);
    if (rc != RT_FFI_OK) return ffi_leave(rc);

    bool capturing = false;
    if (st->is_cuda) {
        int cap_st = rt_cuda_capture_state(st);
        if (cap_st < 0) {
            st->poisoned = true;
            return ffi_leave(ffi_fail(RT_FFI_E_POISONED,
                                      "ERR_SESSION_POISONED CUDA stream query failed before fp8_lt_gemm_ex"));
        }
        capturing = (cap_st > 0);
        if (!capturing && !ffi_join_async_if_pending(st)) {
            return ffi_leave(ffi_fail(RT_FFI_E_POISONED,
                                      "ERR_SESSION_POISONED async plan join failed before fp8_lt_gemm_ex"));
        }
    }

    enum {
        O_A = 0, O_B, O_C, O_D, O_BIAS, O_SCA, O_SCB, O_SCC, O_SCD, O_AMAX, O_RAMAX, O_COUNT
    };
    const uint64_t handles[O_COUNT] = {
        desc->a_h, desc->b_h, desc->c_h, desc->d_h, desc->bias_h,
        desc->scale_a_h, desc->scale_b_h, desc->scale_c_h, desc->scale_d_h,
        desc->amax_d_h, desc->row_amax_d_h
    };
    static const char *const names[O_COUNT] = {
        "a", "b", "c", "d", "bias", "scale_a", "scale_b", "scale_c", "scale_d", "amax_d", "row_amax_d"
    };
    const uint32_t write_mask = (1u << O_D) | (1u << O_AMAX) | (1u << O_RAMAX);

    RtSlot *slots[O_COUNT] = {0};
    W4dFp8Slot sm[O_COUNT];
    memset(sm, 0, sizeof(sm));
    for (unsigned i = 0; i < O_COUNT; ++i) {
        bool req = (pl.req_mask & (1ULL << i)) != 0u;
        rc = ffi_common_lookup_slot(st, handles[i], req, "fp8_lt", names[i], &slots[i]);
        if (rc != RT_FFI_OK) return ffi_leave(rc);
        sm[i].handle = handles[i];
        if (slots[i]) {
            sm[i].present = 1u;
            sm[i].dtype = (uint64_t)slots[i]->dtype;
            sm[i].numel = slots[i]->numel;
            sm[i].ptr = slots[i]->is_cuda ? (uint64_t)slots[i]->dev_ptr
                                          : (uint64_t)(uintptr_t)slots[i]->host_ptr;
            sm[i].nbytes = (uint64_t)slots[i]->nbytes;
        }
    }

    int64_t src = w4d_fp8_validate_slots((const uint8_t *)desc, (int64_t)sizeof(*desc),
                                         (const uint8_t *)sm, (int64_t)sizeof(sm),
                                         (const uint8_t *)&pl, (int64_t)sizeof(pl));
    if (src != 0) {
        if (src <= -100 && src >= -110) {
            return ffi_leave(ffi_fail(RT_FFI_E_DTYPE, "ERR_DTYPE fp8_lt_gemm_ex %s dtype mismatch",
                                      names[-(int)(src + 100)]));
        }
        if (src <= -200 && src >= -210) {
            return ffi_leave(ffi_fail(RT_FFI_E_INVAL, "ERR_SHAPE fp8_lt_gemm_ex %s numel mismatch",
                                      names[-(int)(src + 200)]));
        }
        return ffi_leave(ffi_fail(RT_FFI_E_INVAL,
                                  "ERR_INVALID_ARG fp8_lt writable output overlaps another operand"));
    }

    if (!st->is_cuda) {
        rc = ffi_fp8_lt_gemm_cpu(slots[O_A], slots[O_B], slots[O_C], slots[O_D],
                                 slots[O_BIAS], slots[O_SCA], slots[O_SCB],
                                 slots[O_SCC], slots[O_SCD], slots[O_AMAX], slots[O_RAMAX],
                                 desc);
        if (rc != RT_FFI_OK) return ffi_leave(rc);
        ffi_swish_ln_invalidate_writes(st, slots, handles, O_COUNT, write_mask);
        return ffi_leave(RT_FFI_OK);
    }

    RtFp8LtEngine *eng = NULL;
    rc = ffi_fp8_lt_ensure_engine(st, capturing, &eng);
    if (rc != RT_FFI_OK) return ffi_leave(rc);

    RtFp8GemmDesc gd;
    memset(&gd, 0, sizeof(gd));
    gd.m = desc->M;
    gd.n = desc->N;
    gd.k = desc->K;
    gd.trans_a = (int)desc->trans_a;
    gd.trans_b = (int)desc->trans_b;
    gd.a_dtype = (RtFp8Dtype)desc->a_dtype;
    gd.b_dtype = (RtFp8Dtype)desc->b_dtype;
    gd.d_dtype = (RtFp8Dtype)desc->d_dtype;
    gd.bias_dtype = has_bias ? (RtFp8Dtype)desc->bias_dtype : RT_FP8_DT_F32;
    gd.epilogue = (RtFp8Epilogue)desc->epilogue;
    gd.scale_mode = (RtFp8ScaleMode)desc->scale_mode;
    gd.fast_accum = (int)desc->fast_accum;
    gd.alpha = desc->alpha;
    gd.beta = desc->beta;
    gd.a_ptr = slots[O_A]->dev_ptr;
    gd.b_ptr = slots[O_B]->dev_ptr;
    gd.c_ptr = (desc->beta != 0.0f && slots[O_C]) ? slots[O_C]->dev_ptr : 0;
    gd.d_ptr = slots[O_D]->dev_ptr;
    gd.bias_ptr = (has_bias && slots[O_BIAS]) ? slots[O_BIAS]->dev_ptr : 0;
    gd.scale_a_ptr = slots[O_SCA] ? slots[O_SCA]->dev_ptr : 0;
    gd.scale_b_ptr = slots[O_SCB] ? slots[O_SCB]->dev_ptr : 0;
    gd.scale_c_ptr = slots[O_SCC] ? slots[O_SCC]->dev_ptr : 0;
    gd.scale_d_ptr = slots[O_SCD] ? slots[O_SCD]->dev_ptr : 0;
    gd.amax_d_ptr = slots[O_AMAX] ? slots[O_AMAX]->dev_ptr : 0;
    gd.row_amax_d_ptr = slots[O_RAMAX] ? slots[O_RAMAX]->dev_ptr : 0;

    char ec[64] = {0};
    char eb[256] = {0};
    if (!rt_fp8_lt_gemm_ex_cap(st, eng, &gd, capturing, ec, eb, sizeof(eb))) {
        ffi_swish_ln_invalidate_writes(st, slots, handles, O_COUNT, write_mask);
        int32_t err_rc = RT_FFI_E_CUDA;
        if (st->poisoned) err_rc = RT_FFI_E_POISONED;
        else if (strcmp(ec, "ERR_CAPTURE") == 0) err_rc = RT_FFI_E_UNSUPPORTED;
        else if (strcmp(ec, "BAD_DTYPE") == 0) err_rc = RT_FFI_E_DTYPE;
        else if (strcmp(ec, "BAD_ARGS") == 0 || strcmp(ec, "BAD_SHAPE") == 0 ||
                 strcmp(ec, "OVERFLOW") == 0) err_rc = RT_FFI_E_INVAL;
        return ffi_leave(ffi_fail(err_rc, "%s %s", ec[0] ? ec : "ERR_CUDA",
                                  eb[0] ? eb : "fp8_lt_gemm_ex failed"));
    }

    ffi_swish_ln_invalidate_writes(st, slots, handles, O_COUNT, write_mask);
    return ffi_leave(RT_FFI_OK);
#endif
}

#endif /* ALIEN_ML_RT_FFI_FP8_LT_H */
