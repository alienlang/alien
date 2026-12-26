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
extern int64_t w4d_fp8_max_nan_f32_bits(int64_t a, int64_t b);
extern int64_t w4d_fp8_prepare_check(int64_t scratch_bytes, int64_t max_bytes);
extern int64_t w4d_fp8_enter_action(int64_t is_cuda, int64_t cap_st, int64_t forbid_cap, int64_t async_ok);
extern int64_t w4d_fp8_classify_err(int64_t kind, int64_t code, const uint8_t *msg, int64_t mlen);
extern int64_t w4d_fp8_pack_gemm_desc(const uint8_t *desc, int64_t dlen, const uint8_t *slots, int64_t slen,
                                      const uint8_t *plan, int64_t plen, uint8_t *out, int64_t olen);
extern int64_t w4d_fp8_cpu_row_cfg(const uint8_t *, int64_t, const uint8_t *, int64_t, const uint8_t *, int64_t,
                                   const uint8_t *, int64_t, const uint8_t *, int64_t, const uint8_t *, int64_t,
                                   int64_t, uint8_t *, int64_t);
extern int64_t w4d_fp8_cpu_gemm_row(const uint8_t *, int64_t, const uint8_t *, int64_t, const uint8_t *, int64_t,
                                    const uint8_t *, int64_t, uint8_t *, int64_t, const uint8_t *, int64_t,
                                    const uint8_t *, int64_t, uint8_t *, int64_t);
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
        bool no_lt = w4d_fp8_classify_err(1, 0, (const uint8_t *)errbuf, (int64_t)strlen(errbuf)) != 0;
        return ffi_fail(no_lt ? RT_FFI_E_UNSUPPORTED : RT_FFI_E_CUDA, "%s %s",
                        no_lt ? "ERR_UNSUPPORTED" : "ERR_CUDA", errbuf[0] ? errbuf : "fp8_lt engine init failed");
    }
    *out_eng = eng;
    return RT_FFI_OK;
}

static int32_t ffi_fp8_lt_enter(RtFfiState *handle, bool forbid_cap, const char *op,
                                RtState **out_st, bool *out_capturing) {
    RtState *st = NULL;
    int32_t rc = ffi_enter(handle, false, &st);
    if (rc != RT_FFI_OK) return rc;
    if ((rc = ffi_check_poison(st)) != RT_FFI_OK) return ffi_leave(rc);
    int cap_st = st->is_cuda ? rt_cuda_capture_state(st) : 0;
    int64_t async_ok = (st->is_cuda && cap_st == 0) ? (ffi_join_async_if_pending(st) ? 1 : 0) : 1;
    int64_t act = w4d_fp8_enter_action(st->is_cuda ? 1 : 0, (int64_t)cap_st, forbid_cap ? 1 : 0, async_ok);
    if (act == -1) {
        st->poisoned = true;
        return ffi_leave(ffi_fail(RT_FFI_E_POISONED, "ERR_SESSION_POISONED CUDA stream query failed %s %s",
                                  forbid_cap ? "in" : "before", op));
    }
    if (act == -2) {
        return ffi_leave(ffi_fail(RT_FFI_E_UNSUPPORTED,
                                  "ERR_CAPTURE alien_ml_ffi_%s must be called before CUDA Graph capture", op));
    }
    if (act == -3) {
        return ffi_leave(ffi_fail(RT_FFI_E_POISONED, "ERR_SESSION_POISONED async plan join failed before %s", op));
    }
    *out_st = st;
    if (out_capturing) *out_capturing = (act == 1);
    return RT_FFI_OK;
}

/* Double-precision CPU reference wrapper (FP64 GEMM + epilogues + amax in w4d_fp8_cpu_row_cfg/gemm_row). */
/* Reuses ffi_swish_ln_invalidate_writes from rt_ffi_swish_ln.h. */

#define FP8_SL_R(s) ((s) ? (const uint8_t *)(s)->host_ptr : NULL), ((s) ? (int64_t)(s)->nbytes : 0)
#define FP8_SL_W(s) ((s) ? (uint8_t *)(s)->host_ptr : NULL), ((s) ? (int64_t)(s)->nbytes : 0)

static int32_t ffi_fp8_lt_gemm_cpu(RtSlot *const *s, const RtFfiFp8LtGemmDesc *desc, const W4dFp8Plan *pl) {
    uint32_t g_amax = 0u;
    for (int64_t r = 0; r < desc->M; ++r) {
        uint8_t cfg[96];
        uint32_t r_amax = 0u;
        if (w4d_fp8_cpu_row_cfg((const uint8_t *)desc, (int64_t)sizeof(*desc), (const uint8_t *)pl,
                                (int64_t)sizeof(*pl), FP8_SL_R(s[5]), FP8_SL_R(s[6]), FP8_SL_R(s[7]), FP8_SL_R(s[8]),
                                r, cfg, (int64_t)sizeof(cfg)) != 0 ||
            w4d_fp8_cpu_gemm_row(cfg, (int64_t)sizeof(cfg), FP8_SL_R(s[0]), FP8_SL_R(s[1]), FP8_SL_R(s[2]),
                                 FP8_SL_W(s[3]), FP8_SL_R(s[4]), FP8_SL_R(s[6]), (uint8_t *)&r_amax, 4) != 0) {
            return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG fp8_lt_gemm_ex CPU bounds error");
        }
        if (s[10] != NULL) memcpy((uint8_t *)s[10]->host_ptr + (size_t)r * 4u, &r_amax, 4u);
        g_amax = (uint32_t)w4d_fp8_max_nan_f32_bits((int64_t)g_amax, (int64_t)r_amax);
    }
    if (s[9] != NULL) memcpy(s[9]->host_ptr, &g_amax, 4u);
    return RT_FFI_OK;
}
#undef FP8_SL_R
#undef FP8_SL_W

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
    int64_t prc = w4d_fp8_prepare_check(scratch_bytes, (int64_t)SIZE_MAX);
    if (prc == -1) return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG fp8_lt_prepare negative scratch_bytes");
    if (prc == -2) return ffi_fail(RT_FFI_E_OOM, "ERR_OOM fp8_lt_prepare scratch_bytes exceeds address space");

    RtState *st = NULL;
    int32_t rc = ffi_fp8_lt_enter(handle, true, "fp8_lt_prepare", &st, NULL);
    if (rc != RT_FFI_OK) return rc;
    if (!st->is_cuda) return ffi_leave(RT_FFI_OK);

    RtFp8LtEngine *eng = NULL;
    rc = ffi_fp8_lt_ensure_engine(st, false, &eng);
    if (rc != RT_FFI_OK) return ffi_leave(rc);

    char errbuf[256] = {0};
    if (!rt_fp8_lt_engine_warmup_stream(st, eng, st->cu.stream, (size_t)scratch_bytes, errbuf, sizeof(errbuf))) {
        bool is_oom = ffi_fp8_lt_err_is_oom(errbuf);
        return ffi_leave(ffi_fail(is_oom ? RT_FFI_E_OOM : RT_FFI_E_CUDA, "%s %s",
                                  is_oom ? "ERR_OOM" : "ERR_CUDA",
                                  errbuf[0] ? errbuf : "fp8_lt_prepare warmup failed"));
    }
    return ffi_leave(RT_FFI_OK);
#endif
}

RT_FFI_API int32_t alien_ml_ffi_fp8_lt_gemm_ex(RtFfiState *handle, const RtFfiFp8LtGemmDesc *desc) {
    if (desc == NULL) return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG fp8_lt_gemm_ex NULL desc");
#ifndef ALIEN_ML_HAVE_W4D_LEAVES
    (void)handle;
    return ffi_fail(RT_FFI_E_UNSUPPORTED, "ERR_UNSUPPORTED fp8_lt_gemm_ex requires -DALIEN_ML_HAVE_W4D_LEAVES");
#else
    W4dFp8Plan pl;
    memset(&pl, 0, sizeof(pl));
    int64_t drc = w4d_fp8_validate_desc((const uint8_t *)desc, (int64_t)sizeof(*desc),
                                        (uint8_t *)&pl, (int64_t)sizeof(pl));
    if (drc != 0) {
        int64_t dcls = w4d_fp8_classify_err(0, drc, NULL, 0);
        if (dcls == 3) {
            return ffi_fail(RT_FFI_E_DTYPE,
                            "ERR_DTYPE fp8_lt_gemm_ex invalid dtype (%d: a=%u b=%u d=%u bias=%u)",
                            (int)drc, desc->a_dtype, desc->b_dtype, desc->d_dtype, desc->bias_dtype);
        }
        if (dcls == 2) {
            return ffi_fail(RT_FFI_E_INVAL,
                            "ERR_SHAPE fp8_lt_gemm_ex invalid dimensions or overflow (%d: M=%" PRId64 " N=%" PRId64
                            " K=%" PRId64 ")",
                            (int)drc, desc->M, desc->N, desc->K);
        }
        return ffi_fail(RT_FFI_E_INVAL,
                        "ERR_INVALID_ARG fp8_lt_gemm_ex invalid descriptor (%d: epi=%u scale_mode=%u)",
                        (int)drc, desc->epilogue, desc->scale_mode);
    }

    RtState *st = NULL;
    bool capturing = false;
    int32_t rc = ffi_fp8_lt_enter(handle, false, "fp8_lt_gemm_ex", &st, &capturing);
    if (rc != RT_FFI_OK) return rc;

    enum { O_D = 3, O_AMAX = 9, O_RAMAX = 10, O_COUNT = 11 };
    uint64_t handles[O_COUNT];
    memcpy(handles, desc, sizeof(handles));
    static const char *const names[O_COUNT] = {
        "a", "b", "c", "d", "bias", "scale_a", "scale_b", "scale_c", "scale_d", "amax_d", "row_amax_d"
    };
    const uint32_t write_mask = (1u << O_D) | (1u << O_AMAX) | (1u << O_RAMAX);

    RtSlot *slots[O_COUNT] = {0};
    W4dFp8Slot sm[O_COUNT];
    memset(sm, 0, sizeof(sm));
    for (unsigned i = 0; i < O_COUNT; ++i) {
        rc = ffi_common_lookup_slot(st, handles[i], (pl.req_mask & (1ULL << i)) != 0u, "fp8_lt", names[i], &slots[i]);
        if (rc != RT_FFI_OK) return ffi_leave(rc);
        sm[i].handle = handles[i];
        if (slots[i]) {
            sm[i].present = 1u;
            sm[i].dtype = (uint64_t)slots[i]->dtype;
            sm[i].numel = slots[i]->numel;
            sm[i].ptr = slots[i]->is_cuda ? (uint64_t)slots[i]->dev_ptr : (uint64_t)(uintptr_t)slots[i]->host_ptr;
            sm[i].nbytes = (uint64_t)slots[i]->nbytes;
        }
    }

    int64_t src = w4d_fp8_validate_slots((const uint8_t *)desc, (int64_t)sizeof(*desc), (const uint8_t *)sm,
                                         (int64_t)sizeof(sm), (const uint8_t *)&pl, (int64_t)sizeof(pl));
    if (src != 0) {
        if (src <= -100 && src >= -110) {
            return ffi_leave(ffi_fail(RT_FFI_E_DTYPE, "ERR_DTYPE fp8_lt_gemm_ex %s dtype mismatch",
                                      names[-(int)(src + 100)]));
        }
        if (src <= -200 && src >= -210) {
            return ffi_leave(ffi_fail(RT_FFI_E_INVAL, "ERR_SHAPE fp8_lt_gemm_ex %s numel mismatch",
                                      names[-(int)(src + 200)]));
        }
        return ffi_leave(ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG fp8_lt writable output overlaps another operand"));
    }

    if (!st->is_cuda) {
        rc = ffi_fp8_lt_gemm_cpu(slots, desc, &pl);
        if (rc != RT_FFI_OK) return ffi_leave(rc);
        ffi_swish_ln_invalidate_writes(st, slots, handles, O_COUNT, write_mask);
        return ffi_leave(RT_FFI_OK);
    }

    RtFp8LtEngine *eng = NULL;
    if ((rc = ffi_fp8_lt_ensure_engine(st, capturing, &eng)) != RT_FFI_OK) return ffi_leave(rc);

    RtFp8GemmDesc gd;
    if (w4d_fp8_pack_gemm_desc((const uint8_t *)desc, (int64_t)sizeof(*desc), (const uint8_t *)sm, (int64_t)sizeof(sm),
                               (const uint8_t *)&pl, (int64_t)sizeof(pl), (uint8_t *)&gd, (int64_t)sizeof(gd)) != 0) {
        return ffi_leave(ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG fp8_lt_gemm_ex desc pack failed"));
    }

    char ec[64] = {0}, eb[256] = {0};
    if (!rt_fp8_lt_gemm_ex_cap(st, eng, &gd, capturing, ec, eb, sizeof(eb))) {
        ffi_swish_ln_invalidate_writes(st, slots, handles, O_COUNT, write_mask);
        static const int32_t rc_map[6] = {
            RT_FFI_E_CUDA, RT_FFI_E_INVAL, RT_FFI_E_CUDA, RT_FFI_E_DTYPE, RT_FFI_E_UNSUPPORTED, RT_FFI_E_POISONED
        };
        int64_t ecls = w4d_fp8_classify_err(2, st->poisoned ? 1 : 0, (const uint8_t *)ec, (int64_t)strlen(ec));
        int32_t err_rc = (ecls >= 1 && ecls <= 5) ? rc_map[ecls] : RT_FFI_E_CUDA;
        return ffi_leave(ffi_fail(err_rc, "%s %s", ec[0] ? ec : "ERR_CUDA", eb[0] ? eb : "fp8_lt_gemm_ex failed"));
    }

    ffi_swish_ln_invalidate_writes(st, slots, handles, O_COUNT, write_mask);
    return ffi_leave(RT_FFI_OK);
#endif
}

#endif /* ALIEN_ML_RT_FFI_FP8_LT_H */
