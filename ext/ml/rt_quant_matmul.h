#ifndef ALIEN_ML_RT_QUANT_MATMUL_H
#define ALIEN_ML_RT_QUANT_MATMUL_H

/* Generic INT8 quantized inference matmul engine (CPU exact reference + SM80 PTX + cuBLASLt INT8).
 *
 * Supports:
 *   - RT_QM_MODE_W8A16 (0):
 *       BF16/F16/F32 activations A[M, K] x signed INT8 weights W[N, K]^T (in DT_U8)
 *       with per-output-channel F32 w_scale[N] and optional F32 bias[N] -> F32/BF16/F16 out[M, N].
 *   - RT_QM_MODE_W8A8_STATIC (1):
 *       signed INT8 activations A[M, K] (in DT_U8) x signed INT8 weights W[N, K]^T (in DT_U8)
 *       with per-row [M] or per-tensor [1] F32 a_scale, per-output-channel F32 w_scale[N],
 *       and optional F32 bias[N] -> F32/BF16 out[M, N].
 *   - RT_QM_MODE_W8A8_DYNAMIC (2):
 *       BF16/F16/F32 activations A[M, K] dynamically per-row quantized to symmetric INT8 [-127, 127]
 *       x signed INT8 weights W[N, K]^T (in DT_U8) with per-output-channel F32 w_scale[N]
 *       and optional F32 bias[N] -> F32/BF16 out[M, N].
 *
 * CUDA Graph capture contract:
 *   - W8A16 and W8A8_STATIC use scratch-free SM80 PTX kernels during capture (100% capture-safe).
 *   - W8A8_DYNAMIC uses per-stream mutable scratch buffers and fails closed with ERR_CAPTURE
 *     if invoked during CUDA Graph capture so captured graphs never alias resizable scratch.
 */

#include <math.h>
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>

#include "rt_common.h"
#include "rt_quant_matmul_ptx.h"

#define RT_QM_MODE_W8A16        0u
#define RT_QM_MODE_W8A8_STATIC  1u
#define RT_QM_MODE_W8A8_DYNAMIC 2u

#define RT_QM_MAX_MN      1048560
#define RT_QM_MAX_K       1048576
#define RT_QM_MAX_K_S8    131071 /* 131071 * 128 * 128 = 2,147,467,264 < INT32_MAX */
#define RT_QM_MAX_STREAMS 16

#define RT_QM_FN_W8A16      0
#define RT_QM_FN_W8A8_DP4A  1
#define RT_QM_FN_DEQUANT    2
#define RT_QM_FN_DYN_QUANT  3
#define RT_QM_FN_COUNT      4

#define RT_QM_LT_CACHE      16

static const char *const RT_QM_FN_NAMES[RT_QM_FN_COUNT] = {
    "qm_w8a16_matmul",
    "qm_w8a8_dp4a_matmul",
    "qm_dequant_i32_bias",
    "qm_dyn_quant_row"
};

typedef struct {
    uint64_t used;
    int m, n, k;
    RtLtOp op;
    RtLtLayout la, lb, lc;
    RtLtAlgo algo;
    size_t ws_size;
} RtQmLtEntry;

typedef struct {
    CUstream stream;
    uint64_t used;
    CUdeviceptr aq_buf;
    size_t aq_cap;
    CUdeviceptr as_buf;
    size_t as_cap;
    CUdeviceptr i32_buf;
    size_t i32_cap;
} RtQmStreamWs;

typedef struct {
    CUmodule mod;
    CUfunction fn[RT_QM_FN_COUNT];
    RtQmStreamWs sw[RT_QM_MAX_STREAMS];
    int n_sw;
    uint64_t sw_clock;
    RtQmLtEntry lt_cache[RT_QM_LT_CACHE];
    uint64_t lt_clock;
} RtQuantMatmulState;

typedef struct {
    uint64_t present;
    uint64_t dtype;
    int64_t numel;
    uint64_t flags;
} W4dQmSlot;

typedef struct {
    uint64_t mode;
    int64_t m;
    int64_t n;
    int64_t k;
    uint64_t out_dt;
    uint64_t st_cuda;
} W4dQmReq;

typedef struct {
    uint64_t mk;
    uint64_t nk;
    uint64_t mn;
    uint64_t gx;
    uint64_t gy;
    uint64_t dq_gx;
} W4dQmPlan;

_Static_assert(sizeof(W4dQmSlot) == 32 && offsetof(W4dQmSlot, present) == 0 && offsetof(W4dQmSlot, dtype) == 8 &&
               offsetof(W4dQmSlot, numel) == 16 && offsetof(W4dQmSlot, flags) == 24, "W4dQmSlot layout");
_Static_assert(sizeof(W4dQmReq) == 48 && offsetof(W4dQmReq, mode) == 0 && offsetof(W4dQmReq, m) == 8 &&
               offsetof(W4dQmReq, n) == 16 && offsetof(W4dQmReq, k) == 24 && offsetof(W4dQmReq, out_dt) == 32 &&
               offsetof(W4dQmReq, st_cuda) == 40, "W4dQmReq layout");
_Static_assert(sizeof(W4dQmPlan) == 48 && offsetof(W4dQmPlan, mk) == 0 && offsetof(W4dQmPlan, nk) == 8 &&
               offsetof(W4dQmPlan, mn) == 16 && offsetof(W4dQmPlan, gx) == 24 && offsetof(W4dQmPlan, gy) == 32 &&
               offsetof(W4dQmPlan, dq_gx) == 40, "W4dQmPlan layout");
_Static_assert(DT_F32 == 0 && DT_F16 == 7 && DT_BF16 == 8 && DT_U8 == 9, "QM RtDtype pin");

#ifdef ALIEN_ML_HAVE_W4D_LEAVES
extern int64_t w4d_qm_parse_mode(const uint8_t *s, int64_t len);
extern int64_t w4d_qm_validate_op(const uint8_t *req, int64_t rlen, const uint8_t *slots, int64_t slen,
                                  uint8_t *out, int64_t olen);
extern int64_t w4d_qm_lt_plan(int64_t m, int64_t n, int64_t k, int64_t aq_ptr, int64_t wq_ptr);
extern int64_t w4d_qm_lru_pick(const uint8_t *stamps, int64_t slen, int64_t count);
extern int64_t w4d_qm_align256(int64_t need);
#endif

/* Parses a QUANT_MATMUL mode token ("w8a16", "w8a8"/"w8a8_static", "w8a8_dyn"/"w8a8_dynamic"). */
static inline bool rt_qm_parse_mode(const char *s, uint32_t *out_mode) {
    if (!s || !out_mode) return false;
#ifdef ALIEN_ML_HAVE_W4D_LEAVES
    int64_t m = w4d_qm_parse_mode((const uint8_t *)s, (int64_t)strlen(s));
    if (m < 0) return false;
    *out_mode = (uint32_t)m;
    return true;
#else
    if (strcmp(s, "w8a16") == 0) {
        *out_mode = RT_QM_MODE_W8A16;
        return true;
    }
    if (strcmp(s, "w8a8") == 0 || strcmp(s, "w8a8_static") == 0) {
        *out_mode = RT_QM_MODE_W8A8_STATIC;
        return true;
    }
    if (strcmp(s, "w8a8_dyn") == 0 || strcmp(s, "w8a8_dynamic") == 0) {
        *out_mode = RT_QM_MODE_W8A8_DYNAMIC;
        return true;
    }
    return false;
#endif
}

/* Loads one F32, F16, or BF16 activation element from a CPU slot buffer as float. */
static inline float rt_qm_load_act_cpu(const void *ptr, RtDtype dt, int64_t idx) {
    if (dt == DT_F32) return ((const float *)ptr)[idx];
    if (dt == DT_F16) return rt_f16_to_f32(((const uint16_t *)ptr)[idx]);
    return rt_bf16_to_f32(((const uint16_t *)ptr)[idx]);
}

/* Round-to-odd narrowing f64 -> f32 so subsequent RN f32 -> f16/bf16 has zero double-rounding. */
static inline float rt_qm_f64_to_f32_rto(double d) {
    float f = (float)d;
    if (!isfinite(d) || !isfinite(f) || d == 0.0) return f;
    double df = (double)f;
    if (df == d) return f;
    uint32_t u = 0;
    memcpy(&u, &f, sizeof(u));
    uint32_t mag = u & 0x7fffffffu;
    if ((mag & 1u) == 0u) {
        mag = (fabs(df) < fabs(d)) ? (mag + 1u) : (mag - 1u);
        u = (u & 0x80000000u) | mag;
        memcpy(&f, &u, sizeof(f));
    }
    return f;
}

/* Stores one FP64 output value into a CPU slot buffer of dtype F32, F16, or BF16 (no double-rounding). */
static inline void rt_qm_store_out_cpu(void *ptr, RtDtype dt, int64_t idx, double val) {
    if (dt == DT_F32) {
        ((float *)ptr)[idx] = (float)val;
    } else if (dt == DT_F16) {
        ((uint16_t *)ptr)[idx] = rt_f32_to_f16(rt_qm_f64_to_f32_rto(val));
    } else {
        ((uint16_t *)ptr)[idx] = rt_f32_to_bf16(rt_qm_f64_to_f32_rto(val));
    }
}

/* Deterministic IEEE-754 round-to-nearest-even from double to int8 in [-127, 127] (NaN -> 0).
 * Independent of thread FPU rounding mode so CPU matches GPU cvt.rni.s32.f64. */
static inline int8_t rt_qm_round_even_i8_f64(double x) {
    if (isnan(x)) return 0;
    if (x >= 127.0) return 127;
    if (x <= -127.0) return -127;
    double fl = floor(x);
    double diff = x - fl;
    int32_t q;
    if (diff > 0.5) {
        q = (int32_t)fl + 1;
    } else if (diff < 0.5) {
        q = (int32_t)fl;
    } else {
        int32_t fi = (int32_t)fl;
        q = (fi & 1) ? (fi + 1) : fi;
    }
    if (q > 127) q = 127;
    if (q < -127) q = -127;
    return (int8_t)q;
}

/* Releases one cached cuBLASLt INT8 matmul descriptor entry. */
static void rt_qm_lt_entry_destroy(struct RtCublasLt *lt, RtQmLtEntry *e) {
    if (!lt || !e) return;
    if (e->lc && lt->layout_destroy) lt->layout_destroy(e->lc);
    if (e->lb && lt->layout_destroy) lt->layout_destroy(e->lb);
    if (e->la && lt->layout_destroy) lt->layout_destroy(e->la);
    if (e->op && lt->op_destroy) lt->op_destroy(e->op);
    memset(e, 0, sizeof(*e));
}

/* Session CUDA teardown hook: frees cuBLASLt INT8 cache, per-stream scratch, and PTX module. */
static void rt_quant_matmul_teardown(void *st_ptr) {
    RtState *st = (RtState *)st_ptr;
    if (!st || !st->cu.qm_state) return;
    RtQuantMatmulState *qs = (RtQuantMatmulState *)st->cu.qm_state;
    if (st->cublaslt && st->cublaslt->handle) {
        for (int i = 0; i < RT_QM_LT_CACHE; ++i) {
            if (qs->lt_cache[i].used) rt_qm_lt_entry_destroy(st->cublaslt, &qs->lt_cache[i]);
        }
    }
    bool cap_blocked = st->cu.is_capturing || st->cu.capture_stuck;
    for (int i = 0; i < qs->n_sw; ++i) {
        if (!cap_blocked) {
            if (qs->sw[i].aq_buf) (void)rt_cuda_free_quiesced(st, qs->sw[i].aq_buf);
            if (qs->sw[i].as_buf) (void)rt_cuda_free_quiesced(st, qs->sw[i].as_buf);
            if (qs->sw[i].i32_buf) (void)rt_cuda_free_quiesced(st, qs->sw[i].i32_buf);
        }
    }
    if (qs->mod) {
        if (st->cu.loaded && !st->poisoned && !cap_blocked && st->cu.cuModuleUnload) {
            (void)st->cu.cuModuleUnload(qs->mod);
        } else if (cap_blocked) {
            (void)rt_cublas_defer_stuck_handle((void *)qs->mod);
        }
    }
    free(qs);
    st->cu.qm_state = NULL;
    st->cu.qm_teardown = NULL;
}

/* Returns true iff st's active stream is confirmed capturing (runtime or caller-owned). */
static inline bool rt_qm_stream_is_capturing(const RtState *st) {
    return rt_cuda_capture_state(st) > 0;
}

/* Lazily loads the SM80 quant matmul PTX module on st (fails closed if cold during capture). */
static RtQuantMatmulState *rt_qm_ensure_cuda(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.qm_state) return (RtQuantMatmulState *)st->cu.qm_state;
    if (!st->is_cuda || !st->cu.loaded || !st->cu.cuModuleLoadDataEx ||
        !st->cu.cuModuleGetFunction || !st->cu.cuLaunchKernel) {
        rt_op_errf(errcode, errbuf, errsz, "ERR_UNSUPPORTED", "QUANT_MATMUL CUDA driver symbols unavailable"); return NULL;
    }
    if (!st->cu.is_mock && st->cu.cuDeviceGetAttribute) {
        int major = 0;
        if (st->cu.cuDeviceGetAttribute(&major, CU_DEVICE_ATTRIBUTE_COMPUTE_CAPABILITY_MAJOR,
                                        st->cu.dev) != CUDA_SUCCESS || major < 8) {
            rt_op_errf(errcode, errbuf, errsz, "ERR_UNSUPPORTED", "QUANT_MATMUL CUDA path requires sm_80 or later (got sm_%d0)", major); return NULL;
        }
    }
    if (rt_qm_stream_is_capturing(st)) { rt_op_errf(errcode, errbuf, errsz, "ERR_CAPTURE", "QUANT_MATMUL PTX module is cold during CUDA Graph capture"); return NULL; }
    RtQuantMatmulState *qs = (RtQuantMatmulState *)calloc(1, sizeof(*qs));
    if (!qs) { rt_op_errf(errcode, errbuf, errsz, "ERR_OOM", "QUANT_MATMUL failed to allocate CUDA state"); return NULL; }
    CUresult r = st->cu.cuModuleLoadDataEx(&qs->mod, rt_quant_matmul_ptx, 0, NULL, NULL);
    if (r != CUDA_SUCCESS) {
        free(qs);
        rt_op_errf(errcode, errbuf, errsz, "ERR_CUDA", "QUANT_MATMUL PTX load failed: %d", (int)r); return NULL;
    }
    for (int i = 0; i < RT_QM_FN_COUNT; ++i) {
        r = st->cu.cuModuleGetFunction(&qs->fn[i], qs->mod, RT_QM_FN_NAMES[i]);
        if (r != CUDA_SUCCESS) {
            if (st->cu.cuModuleUnload) (void)st->cu.cuModuleUnload(qs->mod);
            free(qs);
            rt_op_errf(errcode, errbuf, errsz, "ERR_CUDA", "QUANT_MATMUL resolve '%s' failed: %d", RT_QM_FN_NAMES[i], (int)r); return NULL;
        }
    }
    st->cu.qm_state = qs;
    st->cu.qm_teardown = rt_quant_matmul_teardown;
    return qs;
}

/* Returns true when st->cu.stream is CUDA's CU_STREAM_PER_THREAD sentinel (0x2), which aliases
 * distinct per-thread hardware streams under one pointer value. */
static inline bool rt_qm_is_per_thread_stream(const RtState *st) {
    return st && st->is_cuda && ((uintptr_t)st->cu.stream == (uintptr_t)2u);
}

#ifdef ALIEN_ML_HAVE_W4D_LEAVES
/* Returns the per-stream scratch record for st->cu.stream, evicting LRU after quiescing on churn. */
static RtQmStreamWs *rt_qm_stream_ws(RtState *st, RtQuantMatmulState *qs) {
    CUstream stream = st->cu.stream;
    for (int i = 0; i < qs->n_sw; ++i) {
        if (qs->sw[i].stream == stream) {
            qs->sw[i].used = ++qs->sw_clock;
            return &qs->sw[i];
        }
    }
    RtQmStreamWs *sw = NULL;
    if (qs->n_sw < RT_QM_MAX_STREAMS) {
        sw = &qs->sw[qs->n_sw++];
    } else {
        uint64_t stamps[RT_QM_MAX_STREAMS];
        for (int i = 0; i < qs->n_sw; ++i) {
            stamps[i] = qs->sw[i].used;
        }
        int oldest = (int)w4d_qm_lru_pick((const uint8_t *)stamps, (int64_t)sizeof(stamps), qs->n_sw);
        sw = &qs->sw[oldest];
        if (sw->aq_buf) (void)rt_cuda_free_quiesced(st, sw->aq_buf);
        if (sw->as_buf) (void)rt_cuda_free_quiesced(st, sw->as_buf);
        if (sw->i32_buf) (void)rt_cuda_free_quiesced(st, sw->i32_buf);
    }
    memset(sw, 0, sizeof(*sw));
    sw->stream = stream;
    sw->used = ++qs->sw_clock;
    return sw;
}

/* Ensures a per-stream device scratch buffer holds at least need bytes (refuses capture resize). */
static bool rt_qm_ensure_buf(RtState *st, CUdeviceptr *buf, size_t *cap, size_t need,
                             const char *label, char *errcode, char *errbuf, size_t errsz) {
    if (need == 0) return true;
    if (*cap >= need && *buf != 0) return true;
    if (rt_qm_stream_is_capturing(st)) return rt_op_errf(errcode, errbuf, errsz, "ERR_CAPTURE", "QUANT_MATMUL %s scratch cannot grow during CUDA Graph capture", label);
    size_t alloc_b = (size_t)w4d_qm_align256((int64_t)need);
    CUdeviceptr p = 0;
    CUresult r = rt_cuda_mem_alloc_cap_safe(st, &p, alloc_b);
    r = rt_cuda_retry_oom(st, &p, alloc_b, r);
    if (r != CUDA_SUCCESS || !p) return rt_op_errf(errcode, errbuf, errsz, r == RT_CUDA_ERROR_OUT_OF_MEMORY ? "ERR_OOM" : "ERR_CUDA", "QUANT_MATMUL %s scratch alloc (%zu bytes) failed: %d", label, alloc_b, (int)r);
    if (*buf) (void)rt_cuda_free_quiesced(st, *buf);
    *buf = p;
    *cap = alloc_b;
    st->cuda_allocs++;
    return true;
}
#endif

/* Preloads the quant matmul PTX module before CUDA Graph capture begins. */
static void rt_quant_matmul_prepare_capture(RtState *st) {
    if (!st || !st->is_cuda || !st->cu.loaded || st->cu.is_capturing) return;
    char ec[64] = {0}, eb[256] = {0};
    (void)rt_qm_ensure_cuda(st, ec, eb, sizeof(eb));
}

#ifdef ALIEN_ML_HAVE_W4D_LEAVES
/* Returns true when st->cublaslt has a live handle and every symbol required for INT8 matmul. */
static bool rt_qm_lt_ready(const struct RtCublasLt *lt) {
    return lt && lt->handle && lt->op_create && lt->op_set && lt->op_destroy &&
           lt->layout_create && lt->layout_destroy && lt->heuristic && lt->matmul && lt->pref;
}

/* Attempts cuBLASLt INT8 (CUBLAS_COMPUTE_32I) + qm_dequant_i32_bias on real CUDA hardware.
 * Skipped during capture and for unaligned pointers; returns 1 if dispatched, 0 to fall back to dp4a,
 * or -1 on a hard kernel/workspace error after dispatch setup. */
static int rt_qm_try_cublaslt_w8a8(RtState *st, RtQuantMatmulState *qs,
                                   CUdeviceptr aq_ptr, CUdeviceptr wq_ptr,
                                   CUdeviceptr as_ptr, CUdeviceptr ws_ptr,
                                   CUdeviceptr bias_ptr, CUdeviceptr out_ptr,
                                   int m, int n, int k, uint32_t as_len, uint32_t out_dt, uint64_t dq_gx,
                                   char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.is_mock || rt_qm_stream_is_capturing(st) || rt_qm_is_per_thread_stream(st)) return 0;
    size_t i32_bytes = (size_t)w4d_qm_lt_plan(m, n, k, (int64_t)aq_ptr, (int64_t)wq_ptr);
    if (i32_bytes == 0u) return 0;
    if (!st->cublaslt) {
        char lteb[256] = {0};
        (void)rt_cublaslt_init(st, lteb, sizeof(lteb));
    }
    struct RtCublasLt *lt = st->cublaslt;
    if (!rt_qm_lt_ready(lt)) return 0;

    RtQmLtEntry *hit = NULL;
    uint64_t lt_stamps[RT_QM_LT_CACHE];
    for (int i = 0; i < RT_QM_LT_CACHE; ++i) {
        RtQmLtEntry *e = &qs->lt_cache[i];
        lt_stamps[i] = e->used;
        if (e->used && e->m == m && e->n == n && e->k == k) {
            hit = e;
            break;
        }
    }
    if (!hit) {
        int oi = (int)w4d_qm_lru_pick((const uint8_t *)lt_stamps, (int64_t)sizeof(lt_stamps), RT_QM_LT_CACHE);
        RtQmLtEntry *oldest = &qs->lt_cache[oi];
        RtQmLtEntry fresh;
        memset(&fresh, 0, sizeof(fresh));
        fresh.m = m;
        fresh.n = n;
        fresh.k = k;
        int32_t ta = CUBLAS_OP_T;
        int32_t tb = CUBLAS_OP_N;
        cublasStatus_t cst = lt->op_create(&fresh.op, CUBLAS_COMPUTE_32I, CUDA_R_32I);
        if (cst == CUBLAS_STATUS_SUCCESS) cst = lt->op_set(fresh.op, RT_LT_DESC_TRANSA, &ta, sizeof(ta));
        if (cst == CUBLAS_STATUS_SUCCESS) cst = lt->op_set(fresh.op, RT_LT_DESC_TRANSB, &tb, sizeof(tb));
        if (cst == CUBLAS_STATUS_SUCCESS) cst = lt->layout_create(&fresh.la, CUDA_R_8I, (uint64_t)k, (uint64_t)n, k);
        if (cst == CUBLAS_STATUS_SUCCESS) cst = lt->layout_create(&fresh.lb, CUDA_R_8I, (uint64_t)k, (uint64_t)m, k);
        if (cst == CUBLAS_STATUS_SUCCESS) cst = lt->layout_create(&fresh.lc, CUDA_R_32I, (uint64_t)n, (uint64_t)m, n);
        RtLtHeuristic cands[16];
        int cnt = 0;
        if (cst == CUBLAS_STATUS_SUCCESS) {
            cst = lt->heuristic(lt->handle, fresh.op, fresh.la, fresh.lb, fresh.lc, fresh.lc,
                                lt->pref, 16, cands, &cnt);
        }
        int chosen = -1;
        if (cst == CUBLAS_STATUS_SUCCESS) {
            for (int i = 0; i < cnt; ++i) {
                if (cands[i].state == CUBLAS_STATUS_SUCCESS && cands[i].workspace_size <= RT_LT_WORKSPACE_BYTES) {
                    chosen = i;
                    break;
                }
            }
        }
        if (chosen < 0) {
            rt_qm_lt_entry_destroy(lt, &fresh);
            return 0;
        }
        fresh.algo = cands[chosen].algo;
        fresh.ws_size = cands[chosen].workspace_size;
        if (oldest->used) rt_qm_lt_entry_destroy(lt, oldest);
        *oldest = fresh;
        hit = oldest;
    }
    hit->used = ++qs->lt_clock;

    RtLtStreamWs *lt_sw = rt_lt_stream_ws(st, errcode, errbuf, errsz);
    if (!lt_sw) return 0;
    RtQmStreamWs *sw = rt_qm_stream_ws(st, qs);
    /* Optional cuBLASLt i32 scratch: if OOM, fall back cleanly to scratch-free DP4A PTX! */
    char tmp_ec[64] = {0}, tmp_eb[128] = {0};
    if (!rt_qm_ensure_buf(st, &sw->i32_buf, &sw->i32_cap, i32_bytes, "i32", tmp_ec, tmp_eb, sizeof(tmp_eb))) {
        return 0;
    }

    const int32_t alpha = 1, beta = 0;
    void *cptr = (void *)(uintptr_t)sw->i32_buf;
    cublasStatus_t cst = lt->matmul(lt->handle, hit->op, &alpha,
                                    (const void *)(uintptr_t)wq_ptr, hit->la,
                                    (const void *)(uintptr_t)aq_ptr, hit->lb,
                                    &beta, cptr, hit->lc, cptr, hit->lc,
                                    &hit->algo, (void *)(uintptr_t)lt_sw->workspace, hit->ws_size, st->cu.stream);
    if (cst != CUBLAS_STATUS_SUCCESS) return 0; /* Fall back cleanly to dp4a PTX kernel. */
    st->cublas_calls++;

    uint32_t um = (uint32_t)m;
    uint32_t un = (uint32_t)n;
    if (dq_gx == 0u || dq_gx > 0x7fffffffULL) {
        rt_op_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "QUANT_MATMUL dequant grid overflow");
        return -1;
    }
    void *params[] = { &sw->i32_buf, &as_ptr, &ws_ptr, &bias_ptr, &out_ptr, &um, &un, &as_len, &out_dt };
    CUresult r = st->cu.cuLaunchKernel(qs->fn[RT_QM_FN_DEQUANT], (unsigned)dq_gx, 1u, 1u, 256u, 1u, 1u, 0u,
                                       st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) {
        rt_op_errf(errcode, errbuf, errsz, "ERR_CUDA", "QUANT_MATMUL dequant launch failed: %d", (int)r);
        return -1;
    }
    st->cuda_launches++;
    return 1;
}

/* Dynamically quantizes CPU float activations A[M,K] per-row to int8 [-127,127] and F32 scales[M]. */
static void rt_qm_dyn_quant_cpu(const RtSlot *sa, int8_t *dyn_aq, float *dyn_as, int64_t m, int64_t k) {
    for (int64_t row = 0; row < m; ++row) {
        int64_t a_off = row * k;
        float rmax = 0.0f;
        bool saw_nan = false;
        for (int64_t j = 0; j < k; ++j) {
            float av = rt_qm_load_act_cpu(sa->host_ptr, sa->dtype, a_off + j);
            if (isnan(av)) {
                saw_nan = true;
                rmax = av;
            } else if (!saw_nan) {
                float ab = fabsf(av);
                if (ab > rmax) rmax = ab;
            }
        }
        float sc = 1.0f;
        double inv_s = 0.0;
        if (!isfinite(rmax)) {
            sc = rmax;
            inv_s = 0.0;
        } else if (rmax > 0.0f) {
            sc = (float)((double)rmax / 127.0);
            if (sc == 0.0f) {
                /* Positive F32 subnormal row: floor scale to FLT_TRUE_MIN (2^-149). */
                sc = ldexpf(1.0f, -149);
            }
            /* Quantize against the actual stored F32 scale so 63u/64u subnormals stay continuous. */
            inv_s = 1.0 / (double)sc;
        }
        dyn_as[row] = sc;
        for (int64_t j = 0; j < k; ++j) {
            double av = (double)rt_qm_load_act_cpu(sa->host_ptr, sa->dtype, a_off + j);
            dyn_aq[a_off + j] = rt_qm_round_even_i8_f64(av * inv_s);
        }
    }
}

/* Exact CPU reference execution for W8A16, W8A8_STATIC, and W8A8_DYNAMIC. */
static bool rt_qm_exec_cpu(uint32_t mode, const RtSlot *sa, const RtSlot *sw,
                           const RtSlot *sws, const RtSlot *sas, const RtSlot *sbias,
                           RtSlot *out, int64_t m, int64_t n, int64_t k,
                           char *errcode, char *errbuf, size_t errsz) {
    const int8_t *w_i8 = (const int8_t *)sw->host_ptr;
    const float *w_scale = (const float *)sws->host_ptr;
    const float *bias = sbias ? (const float *)sbias->host_ptr : NULL;

    if (mode == RT_QM_MODE_W8A16) {
        for (int64_t row = 0; row < m; ++row) {
            int64_t a_off = row * k;
            int64_t o_off = row * n;
            for (int64_t col = 0; col < n; ++col) {
                const int8_t *w_row = w_i8 + col * k;
                double acc = 0.0;
                for (int64_t j = 0; j < k; ++j) {
                    float av = rt_qm_load_act_cpu(sa->host_ptr, sa->dtype, a_off + j);
                    acc = fma((double)av, (double)w_row[j], acc);
                }
                double scaled = acc * (double)w_scale[col] + (bias ? (double)bias[col] : 0.0);
                rt_qm_store_out_cpu(out->host_ptr, out->dtype, o_off + col, scaled);
            }
        }
        return true;
    }

    int8_t *dyn_aq = NULL;
    float *dyn_as = NULL;
    const int8_t *a_i8 = NULL;
    const float *a_scale = NULL;
    int64_t as_len = 0;

    if (mode == RT_QM_MODE_W8A8_STATIC) {
        a_i8 = (const int8_t *)sa->host_ptr;
        a_scale = (const float *)sas->host_ptr;
        as_len = sas->numel;
    } else {
        size_t mk_bytes = (size_t)(m * k);
        size_t m_bytes = (size_t)m * sizeof(float);
        dyn_aq = (int8_t *)malloc(mk_bytes ? mk_bytes : 1u);
        dyn_as = (float *)malloc(m_bytes ? m_bytes : 1u);
        if (!dyn_aq || !dyn_as) {
            free(dyn_aq);
            free(dyn_as);
            return rt_op_errf(errcode, errbuf, errsz, "ERR_OOM", "QUANT_MATMUL CPU dynamic quantization OOM");
        }
        rt_qm_dyn_quant_cpu(sa, dyn_aq, dyn_as, m, k);
        a_i8 = dyn_aq;
        a_scale = dyn_as;
        as_len = m;
    }

    for (int64_t row = 0; row < m; ++row) {
        const int8_t *a_row = a_i8 + row * k;
        float a_sc = (as_len == 1) ? a_scale[0] : a_scale[row];
        int64_t o_off = row * n;
        for (int64_t col = 0; col < n; ++col) {
            const int8_t *w_row = w_i8 + col * k;
            int64_t acc = 0;
            for (int64_t j = 0; j < k; ++j) {
                acc += (int64_t)a_row[j] * (int64_t)w_row[j];
            }
            double scaled = ((double)acc * (double)a_sc) * (double)w_scale[col] +
                            (bias ? (double)bias[col] : 0.0);
            rt_qm_store_out_cpu(out->host_ptr, out->dtype, o_off + col, scaled);
        }
    }
    free(dyn_aq);
    free(dyn_as);
    return true;
}

/* CUDA SM80 PTX + optional cuBLASLt INT8 execution for W8A16, W8A8_STATIC, and W8A8_DYNAMIC. */
static bool rt_qm_exec_cuda(RtState *st, RtQuantMatmulState *qs, RtQmStreamWs *sw_ws,
                            uint32_t mode, const RtSlot *sa, const RtSlot *sw,
                            const RtSlot *sws, const RtSlot *sas, const RtSlot *sbias,
                            const RtSlot *out, int64_t m, int64_t n, int64_t k,
                            const W4dQmPlan *pl, char *errcode, char *errbuf, size_t errsz) {
    uint32_t um = (uint32_t)m;
    uint32_t un = (uint32_t)n;
    uint32_t uk = (uint32_t)k;
    uint32_t a_dt = (uint32_t)sa->dtype;
    uint32_t out_dt = (uint32_t)out->dtype;
    CUdeviceptr bias_ptr = sbias ? sbias->dev_ptr : 0;
    unsigned gx = (unsigned)pl->gx;
    unsigned gy = (unsigned)pl->gy;

    if (mode == RT_QM_MODE_W8A16) {
        CUdeviceptr pa = sa->dev_ptr, pw = sw->dev_ptr, pws = sws->dev_ptr, pout = out->dev_ptr;
        void *params[] = { &pa, &pw, &pws, &bias_ptr, &pout, &um, &un, &uk, &a_dt, &out_dt };
        CUresult r = st->cu.cuLaunchKernel(qs->fn[RT_QM_FN_W8A16], gx, gy, 1u, 16u, 16u, 1u, 0u,
                                           st->cu.stream, params, NULL);
        if (r != CUDA_SUCCESS) return rt_op_errf(errcode, errbuf, errsz, "ERR_CUDA", "QUANT_MATMUL w8a16 launch failed: %d", (int)r);
        st->cuda_launches++;
        return true;
    }

    CUdeviceptr aq_ptr = 0;
    CUdeviceptr as_ptr = 0;
    uint32_t as_len = 0;

    if (mode == RT_QM_MODE_W8A8_STATIC) {
        aq_ptr = sa->dev_ptr;
        as_ptr = sas->dev_ptr;
        as_len = (uint32_t)sas->numel;
    } else {
        CUdeviceptr pa = sa->dev_ptr;
        void *dq_params[] = { &pa, &sw_ws->aq_buf, &sw_ws->as_buf, &um, &uk, &a_dt };
        CUresult r = st->cu.cuLaunchKernel(qs->fn[RT_QM_FN_DYN_QUANT], um, 1u, 1u, 256u, 1u, 1u, 0u,
                                           st->cu.stream, dq_params, NULL);
        if (r != CUDA_SUCCESS) return rt_op_errf(errcode, errbuf, errsz, "ERR_CUDA", "QUANT_MATMUL dyn_quant launch failed: %d", (int)r);
        st->cuda_launches++;
        aq_ptr = sw_ws->aq_buf;
        as_ptr = sw_ws->as_buf;
        as_len = um;
    }

    int lt_res = rt_qm_try_cublaslt_w8a8(st, qs, aq_ptr, sw->dev_ptr, as_ptr, sws->dev_ptr,
                                         bias_ptr, out->dev_ptr, (int)m, (int)n, (int)k, as_len, out_dt, pl->dq_gx,
                                         errcode, errbuf, errsz);
    if (lt_res != 0) return lt_res > 0;

    CUdeviceptr pw = sw->dev_ptr, pws = sws->dev_ptr, pout = out->dev_ptr;
    void *params[] = { &aq_ptr, &pw, &as_ptr, &pws, &bias_ptr, &pout, &um, &un, &uk, &as_len, &out_dt };
    CUresult r = st->cu.cuLaunchKernel(qs->fn[RT_QM_FN_W8A8_DP4A], gx, gy, 1u, 16u, 16u, 1u, 0u,
                                       st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) return rt_op_errf(errcode, errbuf, errsz, "ERR_CUDA", "QUANT_MATMUL w8a8 dp4a launch failed: %d", (int)r);
    st->cuda_launches++;
    return true;
}
#endif

/* Unified entrypoint for FFI, RPC, BATCH, and compiled PLAN_RUN (POP_QUANT_MATMUL). */
static bool rt_op_quant_matmul(RtState *st, uint32_t mode,
                               RtSlot *sa, RtSlot *sw, RtSlot *sws,
                               RtSlot *sas, RtSlot *sbias,
                               int64_t m, int64_t n, int64_t k, RtDtype out_dtype,
                               uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    if (!st || !out_h) return rt_op_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "QUANT_MATMUL invalid state or output pointer");
    *out_h = 0;
#ifndef ALIEN_ML_HAVE_W4D_LEAVES
    (void)mode;
    (void)sa;
    (void)sw;
    (void)sws;
    (void)sas;
    (void)sbias;
    (void)m;
    (void)n;
    (void)k;
    (void)out_dtype;
    return rt_op_errf(errcode, errbuf, errsz, "ERR_UNSUPPORTED", "QUANT_MATMUL requires -DALIEN_ML_HAVE_W4D_LEAVES");
#else
    const RtSlot *sarr[5] = { sa, sw, sws, sas, sbias };
    W4dQmSlot sm[5];
    memset(sm, 0, sizeof(sm));
    for (int i = 0; i < 5; ++i) {
        if (!sarr[i]) continue;
        sm[i].present = 1u;
        sm[i].dtype = (uint64_t)sarr[i]->dtype;
        sm[i].numel = sarr[i]->numel;
        sm[i].flags = (sarr[i]->is_mmap ? 1u : 0u) |
                      (sarr[i]->is_kv_pool ? 2u : 0u) |
                      (sarr[i]->is_metal ? 4u : 0u) |
                      (sarr[i]->is_cuda ? 8u : 0u);
    }
    W4dQmReq req = { (uint64_t)mode, m, n, k, (uint64_t)out_dtype, st->is_cuda ? 1u : 0u };
    W4dQmPlan pl;
    memset(&pl, 0, sizeof(pl));
    int64_t vrc = w4d_qm_validate_op((const uint8_t *)&req, (int64_t)sizeof(req),
                                     (const uint8_t *)sm, (int64_t)sizeof(sm),
                                     (uint8_t *)&pl, (int64_t)sizeof(pl));
    if (vrc != 0) {
        static const char *const qm_err_codes[13] = {
            "ERR_INVALID_ARG", "ERR_INVALID_ARG", "ERR_INVALID_ARG", "ERR_STALE_HANDLE",
            "ERR_INVALID_ARG", "ERR_INVALID_ARG", "ERR_SHAPE", "ERR_SHAPE",
            "ERR_SHAPE", "ERR_DTYPE", "ERR_INVALID_ARG", "ERR_DTYPE", "ERR_SHAPE"
        };
        static const char *const qm_err_msgs[13] = {
            "QUANT_MATMUL unknown mode",
            "QUANT_MATMUL dims out of range",
            "QUANT_MATMUL dimension product overflow",
            "QUANT_MATMUL missing required input handle",
            "QUANT_MATMUL operand cannot be mmap, kv_pool, or Metal tensor",
            "QUANT_MATMUL operand backend mismatch",
            "QUANT_MATMUL W must be u8[N*K]",
            "QUANT_MATMUL w_scale must be f32[N]",
            "QUANT_MATMUL bias must be f32[N]",
            "QUANT_MATMUL A dtype or shape mismatch",
            "QUANT_MATMUL mode does not accept a_scale",
            "QUANT_MATMUL unsupported out_dtype for mode",
            "QUANT_MATMUL a_scale must be f32[M] or f32[1]"
        };
        int idx = (vrc <= -1 && vrc >= -13) ? (int)(-vrc - 1) : 0;
        return rt_op_errf(errcode, errbuf, errsz, qm_err_codes[idx],
                          "%s (M=%" PRId64 " N=%" PRId64 " K=%" PRId64 " out_dt=%d A:%d[%" PRId64 "] W:%d[%" PRId64
                          "] ws:%d[%" PRId64 "] as:%d[%" PRId64 "] b:%d[%" PRId64 "])",
                          qm_err_msgs[idx], m, n, k, (int)out_dtype,
                          sa ? (int)sa->dtype : -1, sa ? sa->numel : -1,
                          sw ? (int)sw->dtype : -1, sw ? sw->numel : -1,
                          sws ? (int)sws->dtype : -1, sws ? sws->numel : -1,
                          sas ? (int)sas->dtype : -1, sas ? sas->numel : -1,
                          sbias ? (int)sbias->dtype : -1, sbias ? sbias->numel : -1);
    }

    RtQuantMatmulState *qs = NULL;
    RtQmStreamWs *sw_ws = NULL;
    if (st->is_cuda) {
        int cap_st = rt_cuda_capture_state(st);
        if (cap_st < 0) {
            st->poisoned = true;
            return rt_op_errf(errcode, errbuf, errsz, "ERR_SESSION_POISONED", "CUDA stream fault detected before QUANT_MATMUL");
        }
        if (cap_st > 0 && (!st->cu.is_capturing || mode == RT_QM_MODE_W8A8_DYNAMIC)) {
            strcpy(errcode, "ERR_CAPTURE");
            snprintf(errbuf, errsz, "%s",
                     !st->cu.is_capturing
                         ? "QUANT_MATMUL is not allowed during caller-owned external CUDA Graph capture"
                         : "QUANT_MATMUL w8a8_dyn is not allowed during CUDA Graph capture");
            return false;
        }
        if (mode == RT_QM_MODE_W8A8_DYNAMIC && rt_qm_is_per_thread_stream(st)) return rt_op_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "QUANT_MATMUL w8a8_dyn requires an explicit CUDA stream, not CU_STREAM_PER_THREAD");
        qs = rt_qm_ensure_cuda(st, errcode, errbuf, errsz);
        if (!qs) return false;
        if (mode == RT_QM_MODE_W8A8_DYNAMIC) {
            sw_ws = rt_qm_stream_ws(st, qs);
            if (!rt_qm_ensure_buf(st, &sw_ws->aq_buf, &sw_ws->aq_cap, (size_t)pl.mk, "aq",
                                  errcode, errbuf, errsz) ||
                !rt_qm_ensure_buf(st, &sw_ws->as_buf, &sw_ws->as_cap, (size_t)m * 4u, "as",
                                  errcode, errbuf, errsz)) {
                return false;
            }
        }
    }

    int out_slot = rt_alloc_slot_ex(st, out_dtype, (int64_t)pl.mn, false, out_h, errbuf, errsz);
    if (out_slot < 0) {
        strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_OOM");
        return false;
    }
    RtSlot *out = &st->slots[out_slot];

    bool ok;
    if (st->is_cuda) {
        ok = rt_qm_exec_cuda(st, qs, sw_ws, mode, sa, sw, sws, sas, sbias, out, m, n, k,
                             &pl, errcode, errbuf, errsz);
    } else {
        ok = rt_qm_exec_cpu(mode, sa, sw, sws, sas, sbias, out, m, n, k, errcode, errbuf, errsz);
    }
    if (!ok) {
        rt_free_slot_idx(st, out_slot);
        *out_h = 0;
        return false;
    }
    return true;
#endif
}

#endif /* ALIEN_ML_RT_QUANT_MATMUL_H */
