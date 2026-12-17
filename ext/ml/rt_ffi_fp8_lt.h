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

/* -------------------------------------------------------------------------
 * Session-scoped RtFp8LtEngine lifecycle (stored on st->cu.fp8_lt_state,
 * torn down by rt_cuda_shutdown AFTER rt_cgraph_shutdown_all and BEFORE
 * rt_cublaslt_shutdown, and notified on STREAM_FREE).
 * ------------------------------------------------------------------------- */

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

static bool ffi_fp8_lt_has_cuda_driver_apis(const RtState *st) {
    return st != NULL && st->cu.loaded &&
           st->cu.cuMemAlloc_v2 != NULL && st->cu.cuMemFree_v2 != NULL &&
           st->cu.cuModuleLoadDataEx != NULL && st->cu.cuModuleGetFunction != NULL &&
           st->cu.cuLaunchKernel != NULL;
}

static bool ffi_fp8_lt_err_is_oom(const char *msg) {
    if (!msg) return false;
    if (strstr(msg, "OOM") != NULL) return true;
    const char *p = strstr(msg, "CUresult=2");
    if (p) {
        char next = p[10];
        if (next < '0' || next > '9') return true;
    }
    return false;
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

/* Bit-exact match to _sw_e4m3_to_f32 in rt_cublaslt_fp8.h. */
static inline float ffi_fp8_e4m3_to_f32(uint8_t b) {
    uint32_t sign = ((uint32_t)b & 0x80u) << 24;
    uint32_t mag = (uint32_t)b & 0x7fu;
    uint32_t bits;
    if (mag == 0u) {
        bits = sign;
    } else if (mag == 0x7fu) {
        bits = 0x7fc00000u;
    } else {
        uint32_t e = mag >> 3;
        uint32_t m = mag & 7u;
        if (e == 0u) {
            float sub = (float)m * 0x1p-9f;
            memcpy(&bits, &sub, sizeof(bits));
            bits |= sign;
        } else {
            bits = sign | ((e + 120u) << 23) | (m << 20);
        }
    }
    float out;
    memcpy(&out, &bits, sizeof(out));
    return out;
}

/* Bit-exact match to _sw_e5m2_to_f32 in rt_cublaslt_fp8.h (top 8 bits of IEEE binary16). */
static inline float ffi_fp8_e5m2_to_f32(uint8_t b) {
    return rt_f16_to_f32((uint16_t)((uint32_t)b << 8));
}

/* Bit-exact match to _sw_f32_to_e4m3 and sm_89+ cvt.rn.satfinite.e4m3x2.f32. */
static inline uint8_t ffi_fp8_f32_to_e4m3(float src) {
    uint32_t t0;
    memcpy(&t0, &src, sizeof(t0));
    uint32_t sign = (t0 & 0x80000000u) >> 24;
    uint32_t mag = t0 & 0x7fffffffu;
    if (mag > 0x7f800000u) return 0x7fu; /* canonical NaN */
    uint32_t exp = mag >> 23;
    uint32_t frac = mag & 0x007fffffu;
    uint32_t dst;
    if (mag < 0x3c800000u) {
        if (exp < 117u) {
            dst = 0u;
        } else {
            uint32_t sig = frac | 0x00800000u;
            uint32_t shift = 141u - exp; /* 21..24 */
            dst = sig >> shift;
            uint32_t rem = sig << (32u - shift);
            if (rem > 0x80000000u || (rem == 0x80000000u && (dst & 1u))) dst++;
        }
    } else if (exp >= 136u) {
        dst = 0x7eu;
    } else {
        dst = ((exp - 120u) << 3) | (frac >> 20);
        uint32_t tail = (frac & 0x000fffffu) + (dst & 1u);
        if (tail > 0x00080000u) dst++;
    }
    if (dst > 0x7eu) dst = 0x7eu;
    return (uint8_t)(dst | sign);
}

/* Bit-exact match to _sw_f32_to_e5m2 and sm_89+ cvt.rn.satfinite.e5m2x2.f32. */
static inline uint8_t ffi_fp8_f32_to_e5m2(float src) {
    uint32_t t0;
    memcpy(&t0, &src, sizeof(t0));
    uint32_t sign = (t0 & 0x80000000u) >> 24;
    uint32_t mag = t0 & 0x7fffffffu;
    if (mag > 0x7f800000u) return 0x7fu; /* canonical NaN */
    uint32_t exp = mag >> 23;
    uint32_t frac = mag & 0x007fffffu;
    uint32_t dst;
    if (mag < 0x38800000u) {
        if (exp < 110u) {
            dst = 0u;
        } else {
            uint32_t sig = frac | 0x00800000u;
            uint32_t shift = 134u - exp; /* 22..24 */
            dst = sig >> shift;
            uint32_t rem = sig << (32u - shift);
            if (rem > 0x80000000u || (rem == 0x80000000u && (dst & 1u))) dst++;
        }
    } else if (exp >= 143u) {
        dst = 0x7bu;
    } else {
        dst = ((exp - 112u) << 2) | (frac >> 21);
        uint32_t tail = (frac & 0x001fffffu) + (dst & 1u);
        if (tail > 0x00100000u) dst++;
    }
    if (dst > 0x7bu) dst = 0x7bu;
    return (uint8_t)(dst | sign);
}

static inline float ffi_fp8_lt_load_elem(const void *ptr, int64_t idx, uint32_t dt) {
    switch (dt) {
        case RT_FFI_FP8_DT_E4M3: return ffi_fp8_e4m3_to_f32(((const uint8_t *)ptr)[idx]);
        case RT_FFI_FP8_DT_E5M2: return ffi_fp8_e5m2_to_f32(((const uint8_t *)ptr)[idx]);
        case RT_FFI_FP8_DT_BF16: return rt_bf16_to_f32(((const uint16_t *)ptr)[idx]);
        case RT_FFI_FP8_DT_FP16: return rt_f16_to_f32(((const uint16_t *)ptr)[idx]);
        case RT_FFI_FP8_DT_F32:  return ((const float *)ptr)[idx];
        default:                 return 0.0f;
    }
}

static inline void ffi_fp8_lt_store_elem(void *ptr, int64_t idx, uint32_t dt, float val, float sc_d) {
    switch (dt) {
        case RT_FFI_FP8_DT_E4M3: ((uint8_t *)ptr)[idx] = ffi_fp8_f32_to_e4m3(val * sc_d); break;
        case RT_FFI_FP8_DT_E5M2: ((uint8_t *)ptr)[idx] = ffi_fp8_f32_to_e5m2(val * sc_d); break;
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
    /* SILU: x / (1 + exp(-x)), IEEE-safe against -Inf * 0 = NaN. */
    if (v < -88.0) return 0.0;
    if (v >= 0.0) return v / (1.0 + exp(-v));
    double e = exp(v);
    return v * (e / (1.0 + e));
}

static inline float ffi_fp8_lt_max_nan_f32(float a, float b) {
    if (isnan(a) || isnan(b)) return NAN;
    return a >= b ? a : b;
}

/* -------------------------------------------------------------------------
 * Slot validation, dtype mapping, disjointness, and cache invalidation
 * ------------------------------------------------------------------------- */

static inline int ffi_fp8_lt_expected_rt_dtype(uint32_t fp8_dt) {
    switch (fp8_dt) {
        case RT_FFI_FP8_DT_E4M3:
        case RT_FFI_FP8_DT_E5M2: return DT_U8;
        case RT_FFI_FP8_DT_BF16: return DT_BF16;
        case RT_FFI_FP8_DT_FP16: return DT_F16;
        case RT_FFI_FP8_DT_F32:  return DT_F32;
        default:                 return -1;
    }
}

static int32_t ffi_fp8_lt_lookup_slot(RtState *st, uint64_t h, bool required,
                                      const char *name, RtSlot **out_slot) {
    *out_slot = NULL;
    if (h == 0) {
        if (required) {
            return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG fp8_lt missing required %s handle", name);
        }
        return RT_FFI_OK;
    }
    RtSlot *s = rt_lookup_handle(st, h);
    if (s == NULL) {
        return ffi_fail(RT_FFI_E_STALE, "ERR_STALE_HANDLE fp8_lt stale %s handle", name);
    }
    if (s->is_mmap || rt_slot_is_readonly(s) || s->is_kv_pool || s->is_metal) {
        return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG fp8_lt %s rejects mmap, kv_pool, or Metal tensors", name);
    }
    if (s->is_cuda != st->is_cuda) {
        return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG fp8_lt %s backend mismatch", name);
    }
    size_t eb = rt_dtype_size(s->dtype);
    if (eb == 0 || s->numel < 0 || (uint64_t)s->numel > SIZE_MAX / eb ||
        s->nbytes != (size_t)s->numel * eb || (!s->is_external && s->nbytes > s->alloc_bytes)) {
        return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG fp8_lt %s has malformed tensor backing", name);
    }
    if (s->nbytes > 0) {
        if (s->is_cuda) {
            if (!s->dev_ptr || ((uint64_t)s->dev_ptr % eb) != 0 || s->nbytes > UINT64_MAX - (uint64_t)s->dev_ptr) {
                return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG fp8_lt %s misaligned or null CUDA buffer", name);
            }
        } else {
            uintptr_t p = (uintptr_t)s->host_ptr;
            if (!s->host_ptr || (p % eb) != 0 || s->nbytes > UINTPTR_MAX - p) {
                return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG fp8_lt %s misaligned or null host buffer", name);
            }
        }
    }
    *out_slot = s;
    return RT_FFI_OK;
}

static bool ffi_fp8_lt_slots_overlap(const RtSlot *a, const RtSlot *b) {
    if (!a || !b || a->nbytes == 0 || b->nbytes == 0) return false;
    if (a->is_cuda) {
        uint64_t a0 = (uint64_t)a->dev_ptr, a1 = a0 + a->nbytes;
        uint64_t b0 = (uint64_t)b->dev_ptr, b1 = b0 + b->nbytes;
        return a0 < b1 && b0 < a1;
    }
    uintptr_t a0 = (uintptr_t)a->host_ptr, a1 = a0 + a->nbytes;
    uintptr_t b0 = (uintptr_t)b->host_ptr, b1 = b0 + b->nbytes;
    return a0 < b1 && b0 < a1;
}

static bool ffi_fp8_lt_slots_identical_buffer(const RtSlot *a, const RtSlot *b) {
    if (!a || !b || a->nbytes != b->nbytes) return false;
    if (a->is_cuda) return a->dev_ptr == b->dev_ptr;
    return a->host_ptr == b->host_ptr;
}

/* Rejects any writable output overlapping another operand, except exact in-place C == D. */
static int32_t ffi_fp8_lt_check_disjoint(RtSlot *const *slots, const uint64_t *handles,
                                         unsigned count, uint32_t write_mask,
                                         unsigned idx_c, unsigned idx_d) {
    for (unsigned i = 0; i < count; ++i) {
        if (!slots[i] || slots[i]->nbytes == 0) continue;
        for (unsigned j = i + 1; j < count; ++j) {
            if (!slots[j] || slots[j]->nbytes == 0) continue;
            if ((write_mask & ((1u << i) | (1u << j))) == 0u) continue;
            bool is_cd_pair = (i == idx_c && j == idx_d) || (i == idx_d && j == idx_c);
            if (is_cd_pair) {
                if (handles[i] == handles[j] || ffi_fp8_lt_slots_identical_buffer(slots[i], slots[j])) {
                    continue; /* exact in-place residual D = alpha*AB + beta*D is supported */
                }
            }
            if (handles[i] == handles[j] || ffi_fp8_lt_slots_overlap(slots[i], slots[j])) {
                return ffi_fail(RT_FFI_E_INVAL,
                                "ERR_INVALID_ARG fp8_lt writable output overlaps another operand");
            }
        }
    }
    return RT_FFI_OK;
}

static void ffi_fp8_lt_invalidate_writes(RtState *st, RtSlot *const *slots, const uint64_t *handles,
                                         unsigned count, uint32_t write_mask) {
    bool any_written = false;
    bool any_external_cpu = false;
    for (unsigned i = 0; i < count; ++i) {
        if ((write_mask & (1u << i)) == 0u || !slots[i] || slots[i]->nbytes == 0) continue;
        any_written = true;
        if (!st->is_cuda) {
            rt_wpack_invalidate_slot(st, handles[i], slots[i]->host_ptr);
            if (slots[i]->is_external) any_external_cpu = true;
        }
    }
    if (any_written) ht_dense_invalidate(st);
    if (any_external_cpu) rt_wpack_release_state(st);
}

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

RT_FFI_API int32_t alien_ml_ffi_fp8_lt_prepare(RtFfiState *handle, int64_t scratch_bytes) {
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
}

RT_FFI_API int32_t alien_ml_ffi_fp8_lt_gemm_ex(RtFfiState *handle, const RtFfiFp8LtGemmDesc *desc) {
    if (desc == NULL) {
        return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG fp8_lt_gemm_ex NULL desc");
    }
    if (desc->reserved != 0u) {
        return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG fp8_lt_gemm_ex non-zero reserved field");
    }
    if (desc->trans_a > 1u || desc->trans_b > 1u || desc->fast_accum > 1u) {
        return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG fp8_lt_gemm_ex trans/fast_accum flags must be 0 or 1");
    }
    if (desc->M <= 0 || desc->N <= 0 || desc->K <= 0 ||
        desc->M > INT_MAX || desc->N > INT_MAX || desc->K > INT_MAX) {
        return ffi_fail(RT_FFI_E_INVAL,
                        "ERR_SHAPE fp8_lt_gemm_ex dimensions must be in [1, INT_MAX] (got M=%" PRId64
                        " N=%" PRId64 " K=%" PRId64 ")",
                        desc->M, desc->N, desc->K);
    }
    if (!isfinite(desc->alpha) || !isfinite(desc->beta)) {
        return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG fp8_lt_gemm_ex alpha and beta must be finite");
    }
    if ((desc->a_dtype != RT_FFI_FP8_DT_E4M3 && desc->a_dtype != RT_FFI_FP8_DT_E5M2) ||
        (desc->b_dtype != RT_FFI_FP8_DT_E4M3 && desc->b_dtype != RT_FFI_FP8_DT_E5M2)) {
        return ffi_fail(RT_FFI_E_DTYPE, "ERR_DTYPE fp8_lt_gemm_ex a_dtype and b_dtype must be E4M3 or E5M2");
    }
    if (desc->a_dtype == RT_FFI_FP8_DT_E5M2 && desc->b_dtype == RT_FFI_FP8_DT_E5M2) {
        return ffi_fail(RT_FFI_E_DTYPE, "ERR_DTYPE fp8_lt_gemm_ex E5M2 x E5M2 is unsupported");
    }
    int d_rt_dt = ffi_fp8_lt_expected_rt_dtype(desc->d_dtype);
    if (d_rt_dt < 0) {
        return ffi_fail(RT_FFI_E_DTYPE, "ERR_DTYPE fp8_lt_gemm_ex invalid d_dtype %u", desc->d_dtype);
    }
    if (desc->epilogue > RT_FFI_FP8_EPI_SILU_BIAS) {
        return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG fp8_lt_gemm_ex invalid epilogue %u", desc->epilogue);
    }
    if (desc->scale_mode > RT_FFI_FP8_SCALE_ROWWISE) {
        return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG fp8_lt_gemm_ex invalid scale_mode %u", desc->scale_mode);
    }

    bool has_bias = rt_fp8_epi_has_bias((RtFp8Epilogue)desc->epilogue);
    int bias_rt_dt = -1;
    if (has_bias) {
        if (desc->bias_dtype != RT_FFI_FP8_DT_BF16 &&
            desc->bias_dtype != RT_FFI_FP8_DT_FP16 &&
            desc->bias_dtype != RT_FFI_FP8_DT_F32) {
            return ffi_fail(RT_FFI_E_DTYPE, "ERR_DTYPE fp8_lt_gemm_ex bias_dtype must be BF16, FP16, or F32");
        }
        bias_rt_dt = ffi_fp8_lt_expected_rt_dtype(desc->bias_dtype);
    } else if (desc->bias_h != 0) {
        return ffi_fail(RT_FFI_E_INVAL,
                        "ERR_INVALID_ARG fp8_lt_gemm_ex non-bias epilogue forbids non-zero bias_h");
    }

    if (desc->scale_mode == RT_FFI_FP8_SCALE_NONE && (desc->scale_a_h != 0 || desc->scale_b_h != 0)) {
        return ffi_fail(RT_FFI_E_INVAL,
                        "ERR_INVALID_ARG fp8_lt_gemm_ex scale_mode NONE forbids non-zero scale_a_h/scale_b_h");
    }
    bool d_is_fp8 = (desc->d_dtype == RT_FFI_FP8_DT_E4M3 || desc->d_dtype == RT_FFI_FP8_DT_E5M2);
    if (!d_is_fp8 && (desc->scale_c_h != 0 || desc->scale_d_h != 0)) {
        return ffi_fail(RT_FFI_E_INVAL,
                        "ERR_INVALID_ARG fp8_lt_gemm_ex scale_c_h/scale_d_h require FP8 d_dtype");
    }
    if (desc->beta == 0.0f && (desc->c_h != 0 || desc->scale_c_h != 0)) {
        return ffi_fail(RT_FFI_E_INVAL,
                        "ERR_INVALID_ARG fp8_lt_gemm_ex beta == 0 forbids non-zero c_h/scale_c_h");
    }

    int64_t mk = 0, nk = 0, mn = 0;
    if (__builtin_mul_overflow(desc->M, desc->K, &mk) ||
        __builtin_mul_overflow(desc->N, desc->K, &nk) ||
        __builtin_mul_overflow(desc->M, desc->N, &mn)) {
        return ffi_fail(RT_FFI_E_INVAL, "ERR_SHAPE fp8_lt_gemm_ex matrix element count overflow");
    }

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
    for (unsigned i = 0; i < O_COUNT; ++i) {
        bool req = (i == O_A || i == O_B || i == O_D) ||
                   (i == O_C && desc->beta != 0.0f) ||
                   (i == O_BIAS && has_bias) ||
                   ((i == O_SCA || i == O_SCB) && desc->scale_mode == RT_FFI_FP8_SCALE_ROWWISE);
        rc = ffi_fp8_lt_lookup_slot(st, handles[i], req, names[i], &slots[i]);
        if (rc != RT_FFI_OK) return ffi_leave(rc);
    }

    if (slots[O_A]->dtype != DT_U8) {
        return ffi_leave(ffi_fail(RT_FFI_E_DTYPE, "ERR_DTYPE fp8_lt_gemm_ex a must be u8 (OFP8)"));
    }
    if (slots[O_A]->numel != mk) {
        return ffi_leave(ffi_fail(RT_FFI_E_INVAL, "ERR_SHAPE fp8_lt_gemm_ex a numel %" PRId64 " != M*K (%" PRId64 ")",
                                  slots[O_A]->numel, mk));
    }
    if (slots[O_B]->dtype != DT_U8) {
        return ffi_leave(ffi_fail(RT_FFI_E_DTYPE, "ERR_DTYPE fp8_lt_gemm_ex b must be u8 (OFP8)"));
    }
    if (slots[O_B]->numel != nk) {
        return ffi_leave(ffi_fail(RT_FFI_E_INVAL, "ERR_SHAPE fp8_lt_gemm_ex b numel %" PRId64 " != N*K (%" PRId64 ")",
                                  slots[O_B]->numel, nk));
    }
    if (slots[O_D]->dtype != (RtDtype)d_rt_dt) {
        return ffi_leave(ffi_fail(RT_FFI_E_DTYPE, "ERR_DTYPE fp8_lt_gemm_ex d tensor dtype does not match d_dtype"));
    }
    if (slots[O_D]->numel != mn) {
        return ffi_leave(ffi_fail(RT_FFI_E_INVAL, "ERR_SHAPE fp8_lt_gemm_ex d numel %" PRId64 " != M*N (%" PRId64 ")",
                                  slots[O_D]->numel, mn));
    }
    if (slots[O_C]) {
        if (slots[O_C]->dtype != (RtDtype)d_rt_dt) {
            return ffi_leave(ffi_fail(RT_FFI_E_DTYPE, "ERR_DTYPE fp8_lt_gemm_ex c dtype must match d"));
        }
        if (slots[O_C]->numel != mn) {
            return ffi_leave(ffi_fail(RT_FFI_E_INVAL, "ERR_SHAPE fp8_lt_gemm_ex c numel != M*N"));
        }
    }
    if (slots[O_BIAS]) {
        if (slots[O_BIAS]->dtype != (RtDtype)bias_rt_dt) {
            return ffi_leave(ffi_fail(RT_FFI_E_DTYPE, "ERR_DTYPE fp8_lt_gemm_ex bias tensor dtype does not match bias_dtype"));
        }
        if (slots[O_BIAS]->numel != desc->N) {
            return ffi_leave(ffi_fail(RT_FFI_E_INVAL, "ERR_SHAPE fp8_lt_gemm_ex bias numel != N"));
        }
    }
    if (slots[O_SCA]) {
        int64_t want = (desc->scale_mode == RT_FFI_FP8_SCALE_ROWWISE) ? desc->M : 1;
        if (slots[O_SCA]->dtype != DT_F32) {
            return ffi_leave(ffi_fail(RT_FFI_E_DTYPE, "ERR_DTYPE fp8_lt_gemm_ex scale_a must be f32"));
        }
        if (slots[O_SCA]->numel != want) {
            return ffi_leave(ffi_fail(RT_FFI_E_INVAL, "ERR_SHAPE fp8_lt_gemm_ex scale_a numel != %" PRId64, want));
        }
    }
    if (slots[O_SCB]) {
        int64_t want = (desc->scale_mode == RT_FFI_FP8_SCALE_ROWWISE) ? desc->N : 1;
        if (slots[O_SCB]->dtype != DT_F32) {
            return ffi_leave(ffi_fail(RT_FFI_E_DTYPE, "ERR_DTYPE fp8_lt_gemm_ex scale_b must be f32"));
        }
        if (slots[O_SCB]->numel != want) {
            return ffi_leave(ffi_fail(RT_FFI_E_INVAL, "ERR_SHAPE fp8_lt_gemm_ex scale_b numel != %" PRId64, want));
        }
    }
    if (slots[O_SCC]) {
        if (slots[O_SCC]->dtype != DT_F32) {
            return ffi_leave(ffi_fail(RT_FFI_E_DTYPE, "ERR_DTYPE fp8_lt_gemm_ex scale_c must be f32"));
        }
        if (slots[O_SCC]->numel != 1) {
            return ffi_leave(ffi_fail(RT_FFI_E_INVAL, "ERR_SHAPE fp8_lt_gemm_ex scale_c numel != 1"));
        }
    }
    if (slots[O_SCD]) {
        if (slots[O_SCD]->dtype != DT_F32) {
            return ffi_leave(ffi_fail(RT_FFI_E_DTYPE, "ERR_DTYPE fp8_lt_gemm_ex scale_d must be f32"));
        }
        if (slots[O_SCD]->numel != 1) {
            return ffi_leave(ffi_fail(RT_FFI_E_INVAL, "ERR_SHAPE fp8_lt_gemm_ex scale_d numel != 1"));
        }
    }
    if (slots[O_AMAX]) {
        if (slots[O_AMAX]->dtype != DT_F32) {
            return ffi_leave(ffi_fail(RT_FFI_E_DTYPE, "ERR_DTYPE fp8_lt_gemm_ex amax_d must be f32"));
        }
        if (slots[O_AMAX]->numel != 1) {
            return ffi_leave(ffi_fail(RT_FFI_E_INVAL, "ERR_SHAPE fp8_lt_gemm_ex amax_d numel != 1"));
        }
    }
    if (slots[O_RAMAX]) {
        if (slots[O_RAMAX]->dtype != DT_F32) {
            return ffi_leave(ffi_fail(RT_FFI_E_DTYPE, "ERR_DTYPE fp8_lt_gemm_ex row_amax_d must be f32"));
        }
        if (slots[O_RAMAX]->numel != desc->M) {
            return ffi_leave(ffi_fail(RT_FFI_E_INVAL, "ERR_SHAPE fp8_lt_gemm_ex row_amax_d numel != M"));
        }
    }

    rc = ffi_fp8_lt_check_disjoint(slots, handles, O_COUNT, write_mask, O_C, O_D);
    if (rc != RT_FFI_OK) return ffi_leave(rc);

    if (!st->is_cuda) {
        rc = ffi_fp8_lt_gemm_cpu(slots[O_A], slots[O_B], slots[O_C], slots[O_D],
                                 slots[O_BIAS], slots[O_SCA], slots[O_SCB],
                                 slots[O_SCC], slots[O_SCD], slots[O_AMAX], slots[O_RAMAX],
                                 desc);
        if (rc != RT_FFI_OK) return ffi_leave(rc);
        ffi_fp8_lt_invalidate_writes(st, slots, handles, O_COUNT, write_mask);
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
        ffi_fp8_lt_invalidate_writes(st, slots, handles, O_COUNT, write_mask);
        int32_t err_rc = RT_FFI_E_CUDA;
        if (st->poisoned) err_rc = RT_FFI_E_POISONED;
        else if (strcmp(ec, "ERR_CAPTURE") == 0) err_rc = RT_FFI_E_UNSUPPORTED;
        else if (strcmp(ec, "BAD_DTYPE") == 0) err_rc = RT_FFI_E_DTYPE;
        else if (strcmp(ec, "BAD_ARGS") == 0 || strcmp(ec, "BAD_SHAPE") == 0 ||
                 strcmp(ec, "OVERFLOW") == 0) err_rc = RT_FFI_E_INVAL;
        return ffi_leave(ffi_fail(err_rc, "%s %s", ec[0] ? ec : "ERR_CUDA",
                                  eb[0] ? eb : "fp8_lt_gemm_ex failed"));
    }

    ffi_fp8_lt_invalidate_writes(st, slots, handles, O_COUNT, write_mask);
    return ffi_leave(RT_FFI_OK);
}

#endif /* ALIEN_ML_RT_FFI_FP8_LT_H */
