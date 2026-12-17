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

/* Parses a QUANT_MATMUL mode token ("w8a16", "w8a8"/"w8a8_static", "w8a8_dyn"/"w8a8_dynamic"). */
static inline bool rt_qm_parse_mode(const char *s, uint32_t *out_mode) {
    if (!s || !out_mode) return false;
    if (strcmp(s, "w8a16") == 0) { *out_mode = RT_QM_MODE_W8A16; return true; }
    if (strcmp(s, "w8a8") == 0 || strcmp(s, "w8a8_static") == 0) {
        *out_mode = RT_QM_MODE_W8A8_STATIC;
        return true;
    }
    if (strcmp(s, "w8a8_dyn") == 0 || strcmp(s, "w8a8_dynamic") == 0) {
        *out_mode = RT_QM_MODE_W8A8_DYNAMIC;
        return true;
    }
    return false;
}

/* Overflow-checked non-negative int64 multiplication. */
static inline bool rt_qm_mul_i64(int64_t a, int64_t b, int64_t *out) {
    if (a < 0 || b < 0) return false;
    if (a > 0 && b > INT64_MAX / a) return false;
    *out = a * b;
    return true;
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
        strcpy(errcode, "ERR_UNSUPPORTED");
        snprintf(errbuf, errsz, "QUANT_MATMUL CUDA driver symbols unavailable");
        return NULL;
    }
    if (!st->cu.is_mock && st->cu.cuDeviceGetAttribute) {
        int major = 0;
        if (st->cu.cuDeviceGetAttribute(&major, CU_DEVICE_ATTRIBUTE_COMPUTE_CAPABILITY_MAJOR,
                                        st->cu.dev) != CUDA_SUCCESS || major < 8) {
            strcpy(errcode, "ERR_UNSUPPORTED");
            snprintf(errbuf, errsz, "QUANT_MATMUL CUDA path requires sm_80 or later (got sm_%d0)", major);
            return NULL;
        }
    }
    if (rt_qm_stream_is_capturing(st)) {
        strcpy(errcode, "ERR_CAPTURE");
        snprintf(errbuf, errsz, "QUANT_MATMUL PTX module is cold during CUDA Graph capture");
        return NULL;
    }
    RtQuantMatmulState *qs = (RtQuantMatmulState *)calloc(1, sizeof(*qs));
    if (!qs) {
        strcpy(errcode, "ERR_OOM");
        snprintf(errbuf, errsz, "QUANT_MATMUL failed to allocate CUDA state");
        return NULL;
    }
    CUresult r = st->cu.cuModuleLoadDataEx(&qs->mod, rt_quant_matmul_ptx, 0, NULL, NULL);
    if (r != CUDA_SUCCESS) {
        free(qs);
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "QUANT_MATMUL PTX load failed: %d", (int)r);
        return NULL;
    }
    for (int i = 0; i < RT_QM_FN_COUNT; ++i) {
        r = st->cu.cuModuleGetFunction(&qs->fn[i], qs->mod, RT_QM_FN_NAMES[i]);
        if (r != CUDA_SUCCESS) {
            if (st->cu.cuModuleUnload) (void)st->cu.cuModuleUnload(qs->mod);
            free(qs);
            strcpy(errcode, "ERR_CUDA");
            snprintf(errbuf, errsz, "QUANT_MATMUL resolve '%s' failed: %d", RT_QM_FN_NAMES[i], (int)r);
            return NULL;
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
        int oldest = 0;
        for (int i = 1; i < qs->n_sw; ++i) {
            if (qs->sw[i].used < qs->sw[oldest].used) oldest = i;
        }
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
    if (rt_qm_stream_is_capturing(st)) {
        strcpy(errcode, "ERR_CAPTURE");
        snprintf(errbuf, errsz, "QUANT_MATMUL %s scratch cannot grow during CUDA Graph capture", label);
        return false;
    }
    size_t alloc_b = (need + 255u) & ~(size_t)255u;
    if (alloc_b < need) alloc_b = need;
    CUdeviceptr p = 0;
    CUresult r = rt_cuda_mem_alloc_cap_safe(st, &p, alloc_b);
    r = rt_cuda_retry_oom(st, &p, alloc_b, r);
    if (r != CUDA_SUCCESS || !p) {
        strcpy(errcode, r == RT_CUDA_ERROR_OUT_OF_MEMORY ? "ERR_OOM" : "ERR_CUDA");
        snprintf(errbuf, errsz, "QUANT_MATMUL %s scratch alloc (%zu bytes) failed: %d", label, alloc_b, (int)r);
        return false;
    }
    if (*buf) (void)rt_cuda_free_quiesced(st, *buf);
    *buf = p;
    *cap = alloc_b;
    st->cuda_allocs++;
    return true;
}

/* Preloads the quant matmul PTX module before CUDA Graph capture begins. */
static void rt_quant_matmul_prepare_capture(RtState *st) {
    if (!st || !st->is_cuda || !st->cu.loaded || st->cu.is_capturing) return;
    char ec[64] = {0}, eb[256] = {0};
    (void)rt_qm_ensure_cuda(st, ec, eb, sizeof(eb));
}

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
                                   int m, int n, int k, uint32_t as_len, uint32_t out_dt,
                                   char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.is_mock || rt_qm_stream_is_capturing(st) || rt_qm_is_per_thread_stream(st)) return 0;
    if ((k & 3) != 0 || (n & 3) != 0 || m < 16 || ((aq_ptr | wq_ptr) & 15u) != 0) return 0;
    if (!st->cublaslt) {
        char lteb[256] = {0};
        (void)rt_cublaslt_init(st, lteb, sizeof(lteb));
    }
    struct RtCublasLt *lt = st->cublaslt;
    if (!rt_qm_lt_ready(lt)) return 0;

    uint64_t mn = (uint64_t)m * (uint64_t)n;
    if (mn > (UINT64_MAX / 4u)) return 0;
    size_t i32_bytes = (size_t)(mn * 4u);

    RtQmLtEntry *hit = NULL, *oldest = &qs->lt_cache[0];
    for (int i = 0; i < RT_QM_LT_CACHE; ++i) {
        RtQmLtEntry *e = &qs->lt_cache[i];
        if (e->used && e->m == m && e->n == n && e->k == k) { hit = e; break; }
        if (e->used < oldest->used) oldest = e;
    }
    if (!hit) {
        RtQmLtEntry fresh;
        memset(&fresh, 0, sizeof(fresh));
        fresh.m = m; fresh.n = n; fresh.k = k;
        int32_t ta = CUBLAS_OP_T, tb = CUBLAS_OP_N;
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

    uint32_t um = (uint32_t)m, un = (uint32_t)n;
    uint64_t gx64 = (mn + 255u) / 256u;
    if (gx64 == 0u || gx64 > 0x7fffffffULL) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "QUANT_MATMUL dequant grid overflow");
        return -1;
    }
    void *params[] = { &sw->i32_buf, &as_ptr, &ws_ptr, &bias_ptr, &out_ptr, &um, &un, &as_len, &out_dt };
    CUresult r = st->cu.cuLaunchKernel(qs->fn[RT_QM_FN_DEQUANT], (unsigned)gx64, 1u, 1u, 256u, 1u, 1u, 0u,
                                       st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) {
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "QUANT_MATMUL dequant launch failed: %d", (int)r);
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
            strcpy(errcode, "ERR_OOM");
            snprintf(errbuf, errsz, "QUANT_MATMUL CPU dynamic quantization OOM");
            return false;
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
                            char *errcode, char *errbuf, size_t errsz) {
    uint32_t um = (uint32_t)m, un = (uint32_t)n, uk = (uint32_t)k;
    uint32_t a_dt = (uint32_t)sa->dtype;
    uint32_t out_dt = (uint32_t)out->dtype;
    CUdeviceptr bias_ptr = sbias ? sbias->dev_ptr : 0;
    unsigned gx = (unsigned)((un + 15u) / 16u);
    unsigned gy = (unsigned)((um + 15u) / 16u);

    if (mode == RT_QM_MODE_W8A16) {
        CUdeviceptr pa = sa->dev_ptr, pw = sw->dev_ptr, pws = sws->dev_ptr, pout = out->dev_ptr;
        void *params[] = { &pa, &pw, &pws, &bias_ptr, &pout, &um, &un, &uk, &a_dt, &out_dt };
        CUresult r = st->cu.cuLaunchKernel(qs->fn[RT_QM_FN_W8A16], gx, gy, 1u, 16u, 16u, 1u, 0u,
                                           st->cu.stream, params, NULL);
        if (r != CUDA_SUCCESS) {
            strcpy(errcode, "ERR_CUDA");
            snprintf(errbuf, errsz, "QUANT_MATMUL w8a16 launch failed: %d", (int)r);
            return false;
        }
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
        if (r != CUDA_SUCCESS) {
            strcpy(errcode, "ERR_CUDA");
            snprintf(errbuf, errsz, "QUANT_MATMUL dyn_quant launch failed: %d", (int)r);
            return false;
        }
        st->cuda_launches++;
        aq_ptr = sw_ws->aq_buf;
        as_ptr = sw_ws->as_buf;
        as_len = um;
    }

    int lt_res = rt_qm_try_cublaslt_w8a8(st, qs, aq_ptr, sw->dev_ptr, as_ptr, sws->dev_ptr,
                                         bias_ptr, out->dev_ptr, (int)m, (int)n, (int)k, as_len, out_dt,
                                         errcode, errbuf, errsz);
    if (lt_res != 0) return lt_res > 0;

    CUdeviceptr pw = sw->dev_ptr, pws = sws->dev_ptr, pout = out->dev_ptr;
    void *params[] = { &aq_ptr, &pw, &as_ptr, &pws, &bias_ptr, &pout, &um, &un, &uk, &as_len, &out_dt };
    CUresult r = st->cu.cuLaunchKernel(qs->fn[RT_QM_FN_W8A8_DP4A], gx, gy, 1u, 16u, 16u, 1u, 0u,
                                       st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) {
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "QUANT_MATMUL w8a8 dp4a launch failed: %d", (int)r);
        return false;
    }
    st->cuda_launches++;
    return true;
}

/* Rejects mmap, KV-pool, Metal, and backend-mismatched slots uniformly across FFI, RPC, and plans. */
static bool rt_qm_check_slot(const RtState *st, const RtSlot *s, const char *name,
                             char *errcode, char *errbuf, size_t errsz) {
    if (!s) return true;
    if (s->is_mmap || s->is_kv_pool || s->is_metal) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "QUANT_MATMUL %s cannot be mmap, kv_pool, or Metal tensor", name);
        return false;
    }
    if (s->is_cuda != st->is_cuda) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "QUANT_MATMUL %s backend mismatch", name);
        return false;
    }
    return true;
}

/* Validates mode-specific operand dtypes and element counts for QUANT_MATMUL. */
static bool rt_qm_validate_operands(uint32_t mode, const RtSlot *sa, const RtSlot *sw,
                                    const RtSlot *sws, const RtSlot *sas, const RtSlot *sbias,
                                    int64_t m, int64_t n, int64_t mk, int64_t nk, RtDtype out_dtype,
                                    char *errcode, char *errbuf, size_t errsz) {
    if (sw->dtype != DT_U8 || sw->numel != nk) {
        strcpy(errcode, "ERR_SHAPE");
        snprintf(errbuf, errsz, "QUANT_MATMUL W must be u8[N*K] (expected %" PRId64 ", got dtype=%d numel=%" PRId64 ")",
                 nk, (int)sw->dtype, sw->numel);
        return false;
    }
    if (sws->dtype != DT_F32 || sws->numel != n) {
        strcpy(errcode, "ERR_SHAPE");
        snprintf(errbuf, errsz, "QUANT_MATMUL w_scale must be f32[N]");
        return false;
    }
    if (sbias && (sbias->dtype != DT_F32 || sbias->numel != n)) {
        strcpy(errcode, "ERR_SHAPE");
        snprintf(errbuf, errsz, "QUANT_MATMUL bias must be f32[N]");
        return false;
    }
    if (mode == RT_QM_MODE_W8A16) {
        if ((sa->dtype != DT_F32 && sa->dtype != DT_F16 && sa->dtype != DT_BF16) || sa->numel != mk) {
            strcpy(errcode, "ERR_DTYPE");
            snprintf(errbuf, errsz, "QUANT_MATMUL w8a16 A must be f32/f16/bf16[M*K]");
            return false;
        }
        if (sas != NULL) {
            strcpy(errcode, "ERR_INVALID_ARG");
            snprintf(errbuf, errsz, "QUANT_MATMUL w8a16 does not accept a_scale");
            return false;
        }
        if (out_dtype != DT_F32 && out_dtype != DT_F16 && out_dtype != DT_BF16) {
            strcpy(errcode, "ERR_DTYPE");
            snprintf(errbuf, errsz, "QUANT_MATMUL w8a16 out_dtype must be f32, f16, or bf16");
            return false;
        }
    } else if (mode == RT_QM_MODE_W8A8_STATIC) {
        if (sa->dtype != DT_U8 || sa->numel != mk) {
            strcpy(errcode, "ERR_DTYPE");
            snprintf(errbuf, errsz, "QUANT_MATMUL w8a8 A must be u8[M*K]");
            return false;
        }
        if (!sas || sas->dtype != DT_F32 || (sas->numel != m && sas->numel != 1)) {
            strcpy(errcode, "ERR_SHAPE");
            snprintf(errbuf, errsz, "QUANT_MATMUL w8a8 a_scale must be f32[M] or f32[1]");
            return false;
        }
        if (out_dtype != DT_F32 && out_dtype != DT_BF16) {
            strcpy(errcode, "ERR_DTYPE");
            snprintf(errbuf, errsz, "QUANT_MATMUL w8a8 out_dtype must be f32 or bf16");
            return false;
        }
    } else {
        if ((sa->dtype != DT_F32 && sa->dtype != DT_F16 && sa->dtype != DT_BF16) || sa->numel != mk) {
            strcpy(errcode, "ERR_DTYPE");
            snprintf(errbuf, errsz, "QUANT_MATMUL w8a8_dyn A must be f32/f16/bf16[M*K]");
            return false;
        }
        if (sas != NULL) {
            strcpy(errcode, "ERR_INVALID_ARG");
            snprintf(errbuf, errsz, "QUANT_MATMUL w8a8_dyn does not accept a_scale");
            return false;
        }
        if (out_dtype != DT_F32 && out_dtype != DT_BF16) {
            strcpy(errcode, "ERR_DTYPE");
            snprintf(errbuf, errsz, "QUANT_MATMUL w8a8_dyn out_dtype must be f32 or bf16");
            return false;
        }
    }
    return true;
}

/* Unified entrypoint for FFI, RPC, BATCH, and compiled PLAN_RUN (POP_QUANT_MATMUL). */
static bool rt_op_quant_matmul(RtState *st, uint32_t mode,
                               RtSlot *sa, RtSlot *sw, RtSlot *sws,
                               RtSlot *sas, RtSlot *sbias,
                               int64_t m, int64_t n, int64_t k, RtDtype out_dtype,
                               uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    if (!st || !out_h) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "QUANT_MATMUL invalid state or output pointer");
        return false;
    }
    *out_h = 0;
    if (mode > RT_QM_MODE_W8A8_DYNAMIC) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "QUANT_MATMUL unknown mode %u", mode);
        return false;
    }
    int64_t k_max = (mode == RT_QM_MODE_W8A16) ? RT_QM_MAX_K : RT_QM_MAX_K_S8;
    if (m <= 0 || n <= 0 || k <= 0 || m > RT_QM_MAX_MN || n > RT_QM_MAX_MN || k > k_max) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "QUANT_MATMUL dims (%" PRId64 ", %" PRId64 ", %" PRId64 ") out of range", m, n, k);
        return false;
    }
    int64_t mk = 0, nk = 0, mn = 0;
    if (!rt_qm_mul_i64(m, k, &mk) || !rt_qm_mul_i64(n, k, &nk) || !rt_qm_mul_i64(m, n, &mn)) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "QUANT_MATMUL dimension product overflow");
        return false;
    }
    if (!sa || !sw || !sws) {
        strcpy(errcode, "ERR_STALE_HANDLE");
        snprintf(errbuf, errsz, "QUANT_MATMUL missing required input handle");
        return false;
    }
    if (!rt_qm_check_slot(st, sa, "A", errcode, errbuf, errsz) ||
        !rt_qm_check_slot(st, sw, "W", errcode, errbuf, errsz) ||
        !rt_qm_check_slot(st, sws, "w_scale", errcode, errbuf, errsz) ||
        !rt_qm_check_slot(st, sas, "a_scale", errcode, errbuf, errsz) ||
        !rt_qm_check_slot(st, sbias, "bias", errcode, errbuf, errsz)) {
        return false;
    }
    if (!rt_qm_validate_operands(mode, sa, sw, sws, sas, sbias, m, n, mk, nk, out_dtype,
                                 errcode, errbuf, errsz)) {
        return false;
    }

    RtQuantMatmulState *qs = NULL;
    RtQmStreamWs *sw_ws = NULL;
    if (st->is_cuda) {
        int cap_st = rt_cuda_capture_state(st);
        if (cap_st < 0) {
            st->poisoned = true;
            strcpy(errcode, "ERR_SESSION_POISONED");
            snprintf(errbuf, errsz, "CUDA stream fault detected before QUANT_MATMUL");
            return false;
        }
        if (cap_st > 0 && (!st->cu.is_capturing || mode == RT_QM_MODE_W8A8_DYNAMIC)) {
            strcpy(errcode, "ERR_CAPTURE");
            snprintf(errbuf, errsz, "%s",
                     !st->cu.is_capturing
                         ? "QUANT_MATMUL is not allowed during caller-owned external CUDA Graph capture"
                         : "QUANT_MATMUL w8a8_dyn is not allowed during CUDA Graph capture");
            return false;
        }
        if (mode == RT_QM_MODE_W8A8_DYNAMIC && rt_qm_is_per_thread_stream(st)) {
            strcpy(errcode, "ERR_INVALID_ARG");
            snprintf(errbuf, errsz, "QUANT_MATMUL w8a8_dyn requires an explicit CUDA stream, not CU_STREAM_PER_THREAD");
            return false;
        }
        qs = rt_qm_ensure_cuda(st, errcode, errbuf, errsz);
        if (!qs) return false;
        if (mode == RT_QM_MODE_W8A8_DYNAMIC) {
            sw_ws = rt_qm_stream_ws(st, qs);
            if (!rt_qm_ensure_buf(st, &sw_ws->aq_buf, &sw_ws->aq_cap, (size_t)mk, "aq",
                                  errcode, errbuf, errsz) ||
                !rt_qm_ensure_buf(st, &sw_ws->as_buf, &sw_ws->as_cap, (size_t)m * 4u, "as",
                                  errcode, errbuf, errsz)) {
                return false;
            }
        }
    }

    int out_slot = rt_alloc_slot_ex(st, out_dtype, mn, false, out_h, errbuf, errsz);
    if (out_slot < 0) {
        strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_OOM");
        return false;
    }
    RtSlot *out = &st->slots[out_slot];

    bool ok;
    if (st->is_cuda) {
        ok = rt_qm_exec_cuda(st, qs, sw_ws, mode, sa, sw, sws, sas, sbias, out, m, n, k,
                             errcode, errbuf, errsz);
    } else {
        ok = rt_qm_exec_cpu(mode, sa, sw, sws, sas, sbias, out, m, n, k, errcode, errbuf, errsz);
    }
    if (!ok) {
        rt_free_slot_idx(st, out_slot);
        *out_h = 0;
        return false;
    }
    return true;
}

#endif /* ALIEN_ML_RT_QUANT_MATMUL_H */
