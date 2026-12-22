#ifndef ALIEN_ML_RT_CUDA_W8A8_H
#define ALIEN_ML_RT_CUDA_W8A8_H

/* -------------------------------------------------------------------------
 * Native W8A8 SmoothQuant INT8 Tensor Core engine (sm_80+):
 *   - Per-output-channel symmetric INT8 weight quantization with optional
 *     SmoothQuant diagonal migration folded into RMSNorm & weight columns.
 *   - Single-pass fused RMSNorm (+ optional residual add) -> dynamic per-token
 *     INT8 quantization (x_q, x_scale) in one HBM read/write pass.
 *   - Single-pass fused SiLU(gate) * up (* optional inv_s) -> dynamic per-token
 *     INT8 quantization (x_q, x_scale) with zero BF16 intermediate.
 *   - Single-pass dynamic per-token INT8 quantization for attention output.
 *   - High-throughput INT8 Tensor Core GEMM with fused per-token * per-channel
 *     dequant + optional residual add -> BF16/F32:
 *       * M == 1:          w8a8_gemv_m1 (vectorized dp4a streaming GEMV)
 *       * 2 <= M <= 64:    w8a8_gemm_small_m (mma.sync.m16n8k32 + Split-K)
 *       * 65 <= M <= 256:  w8a8_gemm_64x128 (3-stage cp.async swizzled MMA)
 *       * M > 256:         w8a8_gemm_128x128 (3-stage cp.async swizzled MMA)
 *       * Fallback/mode=2: cuBLASLt CUDA_R_8I x CUDA_R_8I -> CUDA_R_32I +
 *                          vectorized fused dequant epilogue (w8a8_dequant_i32_bf16)
 *
 * Wire verbs (handles are runtime slot handles; 0 = absent optional slot):
 *   W8A8_PREPARE [max_mn]
 *   W8A8_QUANT_WEIGHT_PC W smooth_s|0 W_q w_scale N K
 *   W8A8_CALIB_ABSMAX x act_max M K
 *   W8A8_SMOOTH_FOLD_NORM gamma|0 act_max W smooth_s inv_s|0 gamma_out|0 N K alpha
 *   W8A8_RMSNORM_QUANT_TOKEN x delta|0 gamma x_out|0 x_q x_scale M K eps
 *   W8A8_SILU_MUL_QUANT_TOKEN gate_up inv_s|0 x_q x_scale M I
 *   W8A8_QUANT_TOKEN x inv_s|0 x_q x_scale M K
 *   W8A8_GEMM_S8_DEQUANT_BF16 x_q w_q x_scale w_scale residual|0 out M N K [mode]
 *
 * Pure-Alien PTX overlay (rt_cuda_w8a8_ptx.h) is emitted at build time by
 * ext/ml/kernels/emit_ml_ptx.aln from ext/ml/kernels/emit_w8a8.aln
 * (PTX 7.0, sm_80+; 0 .local, 0 spills, 0 bytes stack frame across
 * sm_80/sm_89/sm_90a/sm_100a/sm_103a).
 * ------------------------------------------------------------------------- */

#include "rt_common.h"


/* Pure-Alien PTX emitted into build-time overlay rt_cuda_w8a8_ptx.h
 * by ext/ml/kernels/emit_ml_ptx.aln (source: ext/ml/kernels/emit_w8a8.aln). */
#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cuda_w8a8_ptx.h"
#endif

/* -------------------------------------------------------------------------
 * Host state, cuBLASLt INT8 plan cache, per-stream scratch, and RPC dispatch
 * ------------------------------------------------------------------------- */

enum {
    RT_W8A8_FN_QUANT_W_PC = 0,
    RT_W8A8_FN_CALIB_ABSMAX,
    RT_W8A8_FN_SMOOTH_FOLD,
    RT_W8A8_FN_RMSNORM_QUANT,
    RT_W8A8_FN_SILU_QUANT,
    RT_W8A8_FN_QUANT_TOK,
    RT_W8A8_FN_GEMV_M1,
    RT_W8A8_FN_GEMM_SMALL_M,
    RT_W8A8_FN_GEMM_64X128,
    RT_W8A8_FN_GEMM_128X128,
    RT_W8A8_FN_DEQUANT_I32,
    RT_W8A8_FN_GEMM_REF,
    RT_W8A8_FN_COUNT
};

static const char *const RT_W8A8_FN_NAMES[RT_W8A8_FN_COUNT] = {
    "w8a8_quant_weight_pc",
    "w8a8_calib_absmax",
    "w8a8_smooth_fold_norm",
    "w8a8_rmsnorm_quant_token",
    "w8a8_silu_mul_quant_token",
    "w8a8_quant_token",
    "w8a8_gemv_m1",
    "w8a8_gemm_m16_sk",
    "w8a8_gemm_64x128",
    "w8a8_gemm_128x128",
    "w8a8_dequant_i32_bf16",
    "w8a8_gemm_ref",
};

#define RT_W8A8_LT_CACHE 64
#define RT_W8A8_MAX_STREAMS 20
#define RT_W8A8_MAX_DIM (1 << 24)
#define RT_W8A8_SEM_ELEMS 4096u
#define RT_W8A8_DEFAULT_SCRATCH_ELEMS (4ULL * 1024ULL * 1024ULL) /* 16 MiB i32 */

typedef struct {
    uint64_t used;
    int m, n, k;
    RtLtOp op;
    RtLtLayout la, lb, lc;
    RtLtAlgo algo;
    size_t ws_size;
} RtW8A8LtEntry;

typedef struct {
    CUstream stream;
    CUdeviceptr i32_buf;
    size_t i32_bytes;
    CUdeviceptr sem_buf;
    size_t sem_bytes;
} RtW8A8StreamWs;

typedef struct {
    CUmodule mod;
    CUfunction fn[RT_W8A8_FN_COUNT];
    RtW8A8StreamWs sw[RT_W8A8_MAX_STREAMS];
    int n_sw;
    RtW8A8LtEntry lt_cache[RT_W8A8_LT_CACHE];
    uint64_t lt_clock;
} RtW8A8State;

#define RT_W8A8_ERR(code, fmt, ...) \
    do { strcpy(errcode, (code)); snprintf(errbuf, errsz, fmt, ##__VA_ARGS__); } while (0)

static void rt_w8a8_lt_entry_destroy(struct RtCublasLt *lt, RtW8A8LtEntry *e) {
    if (!lt || !e) return;
    if (e->lc) lt->layout_destroy(e->lc);
    if (e->lb) lt->layout_destroy(e->lb);
    if (e->la) lt->layout_destroy(e->la);
    if (e->op) lt->op_destroy(e->op);
    memset(e, 0, sizeof(*e));
}

static void rt_cuda_w8a8_teardown(void *st_ptr) {
    RtState *st = (RtState *)st_ptr;
    if (!st || !st->cu.w8a8) return;
    RtW8A8State *ws = (RtW8A8State *)st->cu.w8a8;
    if (st->cublaslt) {
        for (int i = 0; i < RT_W8A8_LT_CACHE; ++i) {
            if (ws->lt_cache[i].used) rt_w8a8_lt_entry_destroy(st->cublaslt, &ws->lt_cache[i]);
        }
    }
    bool cap_blocked = st->cu.is_capturing || st->cu.capture_stuck;
    for (int i = 0; i < ws->n_sw; ++i) {
        if (!cap_blocked) {
            if (ws->sw[i].i32_buf) (void)rt_cuda_free_quiesced(st, ws->sw[i].i32_buf);
            if (ws->sw[i].sem_buf) (void)rt_cuda_free_quiesced(st, ws->sw[i].sem_buf);
        }
    }
    if (ws->mod) {
        if (st->cu.loaded && !st->poisoned && !cap_blocked && st->cu.cuModuleUnload) {
            (void)st->cu.cuModuleUnload(ws->mod);
        } else if (cap_blocked) {
            (void)rt_cublas_defer_stuck_handle((void *)ws->mod);
        }
    }
    free(ws);
    st->cu.w8a8 = NULL;
    st->cu.w8a8_teardown = NULL;
}

static bool rt_w8a8_supported(RtState *st) {
    if (!st || !st->is_cuda || !st->cu.loaded || st->cu.is_mock) return false;
    if (!st->cu.cuDeviceGetAttribute) return true;
    int major = 0;
    if (st->cu.cuDeviceGetAttribute(&major, CU_DEVICE_ATTRIBUTE_COMPUTE_CAPABILITY_MAJOR, st->cu.dev) != CUDA_SUCCESS)
        return false;
    return major >= 8;
}

static RtW8A8State *rt_w8a8_ensure(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.w8a8) return (RtW8A8State *)st->cu.w8a8;
    if (st->cu.is_capturing) {
        RT_W8A8_ERR("ERR_CAPTURE", "W8A8 module is cold; call W8A8_PREPARE before CUDA Graph capture");
        return NULL;
    }
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    (void)rt_cuda_w8a8_teardown;
    RT_W8A8_ERR("ERR_NO_CUDA", "w8a8 built without generated PTX overlay");
    return NULL;
#else
    RtW8A8State *ws = (RtW8A8State *)calloc(1, sizeof(*ws));
    if (!ws) {
        RT_W8A8_ERR("ERR_OOM", "failed to allocate W8A8 runtime state");
        return NULL;
    }
    CUresult r = st->cu.cuModuleLoadDataEx(&ws->mod, RT_W8A8_PTX, 0, NULL, NULL);
    if (r != CUDA_SUCCESS) {
        free(ws);
        RT_W8A8_ERR("ERR_CUDA", "W8A8 PTX module load failed: %d", r);
        return NULL;
    }
    for (int i = 0; i < RT_W8A8_FN_COUNT; ++i) {
        r = st->cu.cuModuleGetFunction(&ws->fn[i], ws->mod, RT_W8A8_FN_NAMES[i]);
        if (r != CUDA_SUCCESS) {
            st->cu.cuModuleUnload(ws->mod);
            free(ws);
            RT_W8A8_ERR("ERR_CUDA", "W8A8 kernel resolve '%s' failed: %d", RT_W8A8_FN_NAMES[i], r);
            return NULL;
        }
    }
    st->cu.w8a8 = ws;
    st->cu.w8a8_teardown = rt_cuda_w8a8_teardown;
    return ws;
#endif
}

static RtW8A8StreamWs *rt_w8a8_stream_ws(RtState *st, RtW8A8State *ws, size_t need_i32_bytes,
                                         size_t need_sem_bytes, char *errcode, char *errbuf, size_t errsz) {
    CUstream stream = st->cu.stream;
    RtW8A8StreamWs *sw = NULL;
    for (int i = 0; i < ws->n_sw; ++i) {
        if (ws->sw[i].stream == stream) {
            sw = &ws->sw[i];
            break;
        }
    }
    if (!sw) {
        if (ws->n_sw >= RT_W8A8_MAX_STREAMS) {
            RT_W8A8_ERR("ERR_OOM", "W8A8 per-stream workspace table full (max %d)", RT_W8A8_MAX_STREAMS);
            return NULL;
        }
        sw = &ws->sw[ws->n_sw++];
        memset(sw, 0, sizeof(*sw));
        sw->stream = stream;
    }
    if (need_i32_bytes > sw->i32_bytes) {
        if (st->cu.is_capturing) {
            RT_W8A8_ERR("ERR_CAPTURE", "W8A8 scratch too small during capture; call W8A8_PREPARE first");
            return NULL;
        }
        size_t alloc_b = need_i32_bytes;
        if (alloc_b < (size_t)RT_W8A8_DEFAULT_SCRATCH_ELEMS * 4u)
            alloc_b = (size_t)RT_W8A8_DEFAULT_SCRATCH_ELEMS * 4u;
        CUdeviceptr p = 0;
        CUresult r = rt_cuda_mem_alloc_cap_safe(st, &p, alloc_b);
        r = rt_cuda_retry_oom(st, &p, alloc_b, r);
        if (r != CUDA_SUCCESS || !p) {
            RT_W8A8_ERR(r == RT_CUDA_ERROR_OUT_OF_MEMORY ? "ERR_OOM" : "ERR_CUDA",
                        "W8A8 scratch alloc (%zu bytes) failed: %d", alloc_b, r);
            return NULL;
        }
        if (sw->i32_buf) (void)rt_cuda_free_quiesced(st, sw->i32_buf);
        sw->i32_buf = p;
        sw->i32_bytes = alloc_b;
        st->cuda_allocs++;
    }
    if (need_sem_bytes > sw->sem_bytes) {
        if (st->cu.is_capturing) {
            RT_W8A8_ERR("ERR_CAPTURE", "W8A8 sem buffer too small during capture; call W8A8_PREPARE first");
            return NULL;
        }
        size_t alloc_b = need_sem_bytes;
        if (alloc_b < (size_t)RT_W8A8_SEM_ELEMS * 4u) alloc_b = (size_t)RT_W8A8_SEM_ELEMS * 4u;
        CUdeviceptr p = 0;
        CUresult r = rt_cuda_mem_alloc_cap_safe(st, &p, alloc_b);
        r = rt_cuda_retry_oom(st, &p, alloc_b, r);
        if (r != CUDA_SUCCESS || !p) {
            RT_W8A8_ERR(r == RT_CUDA_ERROR_OUT_OF_MEMORY ? "ERR_OOM" : "ERR_CUDA",
                        "W8A8 sem alloc (%zu bytes) failed: %d", alloc_b, r);
            return NULL;
        }
        if (sw->sem_buf) (void)rt_cuda_free_quiesced(st, sw->sem_buf);
        sw->sem_buf = p;
        sw->sem_bytes = alloc_b;
        st->cuda_allocs++;
    }
    return sw;
}

static void rt_cuda_w8a8_prepare_capture(RtState *st) {
    if (!rt_w8a8_supported(st) || st->cu.is_capturing) return;
    char code[64] = {0}, buf[256] = {0};
    RtW8A8State *ws = rt_w8a8_ensure(st, code, buf, sizeof(buf));
    if (ws) (void)rt_w8a8_stream_ws(st, ws, (size_t)RT_W8A8_DEFAULT_SCRATCH_ELEMS * 4u,
                                    (size_t)RT_W8A8_SEM_ELEMS * 4u, code, buf, sizeof(buf));
}

static bool rt_w8a8_slot(RtState *st, const char *tok, bool optional, RtSlot **out) {
    uint64_t h = 0;
    if (!rt_parse_u64(tok, &h)) return false;
    if (h == 0) {
        if (!optional) return false;
        *out = NULL;
        return true;
    }
    RtSlot *s = rt_lookup_handle(st, h);
    if (!s || !s->is_cuda || !s->dev_ptr) return false;
    *out = s;
    return true;
}

static bool rt_w8a8_fits(const RtSlot *s, RtDtype dt, uint64_t elems, uint64_t align) {
    if (!s || !s->is_cuda || s->dtype != dt || s->numel < 0 || (uint64_t)s->numel < elems) return false;
    if (align > 1u && (s->dev_ptr % align) != 0) return false;
    return true;
}

static bool rt_w8a8_overlap(const RtSlot *a, const RtSlot *b) {
    if (!a || !b) return false;
    if (a == b) return true;
    uint64_t as = a->dev_ptr, bs = b->dev_ptr;
    uint64_t alen = (uint64_t)a->numel * (uint64_t)rt_dtype_size(a->dtype);
    uint64_t blen = (uint64_t)b->numel * (uint64_t)rt_dtype_size(b->dtype);
    if (alen == 0 || blen == 0) return false;
    uint64_t ae = as + alen, be = bs + blen;
    return (as < be) && (bs < ae);
}

static bool rt_w8a8_mul_u64(uint64_t a, uint64_t b, uint64_t *out) {
    return !__builtin_mul_overflow(a, b, out);
}

static int rt_w8a8_launch(RtState *st, RtW8A8State *ws, int fn_id,
                          unsigned gx, unsigned gy, unsigned bx,
                          void **params, char *errcode, char *errbuf, size_t errsz) {
    if (gx == 0u || gy == 0u || bx == 0u) {
        RT_W8A8_ERR("ERR_INVALID_ARG", "W8A8 invalid launch grid/block");
        return -1;
    }
    CUresult r = st->cu.cuLaunchKernel(ws->fn[fn_id], gx, gy, 1u, bx, 1u, 1u, 0u, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) {
        RT_W8A8_ERR("ERR_CUDA", "W8A8 kernel '%s' launch failed: %d", RT_W8A8_FN_NAMES[fn_id], r);
        return -1;
    }
    st->cuda_launches++;
    return 1;
}

/* W8A8_QUANT_WEIGHT_PC W smooth_s|0 W_q w_scale N K */
static int rt_w8a8_quant_weight_pc(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *W = NULL, *sm = NULL, *Wq = NULL, *wsc = NULL;
    int N = 0, K = 0;
    if (!rt_w8a8_slot(st, a[0], false, &W) || !rt_w8a8_slot(st, a[1], true, &sm) ||
        !rt_w8a8_slot(st, a[2], false, &Wq) || !rt_w8a8_slot(st, a[3], false, &wsc) ||
        !rt_parse_int(a[4], &N) || !rt_parse_int(a[5], &K) ||
        N < 1 || K < 1 || N > RT_W8A8_MAX_DIM || K > RT_W8A8_MAX_DIM) {
        RT_W8A8_ERR("ERR_INVALID_ARG", "W8A8_QUANT_WEIGHT_PC expects W smooth_s|0 W_q w_scale N K");
        return -1;
    }
    if (W->dtype != DT_BF16 && W->dtype != DT_F32) {
        RT_W8A8_ERR("ERR_INVALID_ARG", "W8A8_QUANT_WEIGHT_PC: W must be bf16 or f32");
        return -1;
    }
    uint64_t nk = 0;
    if (!rt_w8a8_mul_u64((uint64_t)N, (uint64_t)K, &nk) ||
        !rt_w8a8_fits(W, W->dtype, nk, 16u) ||
        (sm && !rt_w8a8_fits(sm, DT_F32, (uint64_t)K, 16u)) ||
        !rt_w8a8_fits(Wq, DT_U8, nk, 16u) ||
        !rt_w8a8_fits(wsc, DT_F32, (uint64_t)N, 4u)) {
        RT_W8A8_ERR("ERR_INVALID_ARG", "W8A8_QUANT_WEIGHT_PC: dtype, size, or alignment mismatch");
        return -1;
    }
    if (rt_w8a8_overlap(Wq, W) || rt_w8a8_overlap(Wq, sm) || rt_w8a8_overlap(Wq, wsc) ||
        rt_w8a8_overlap(wsc, W) || rt_w8a8_overlap(wsc, sm)) {
        RT_W8A8_ERR("ERR_INVALID_ARG", "W8A8_QUANT_WEIGHT_PC: output slots must not overlap inputs or each other");
        return -1;
    }
    uint64_t cap_hs[4] = {0};
    (void)rt_parse_u64(a[0], &cap_hs[0]); (void)rt_parse_u64(a[1], &cap_hs[1]);
    (void)rt_parse_u64(a[2], &cap_hs[2]); (void)rt_parse_u64(a[3], &cap_hs[3]);
    if (!rt_cuda_flash_capture_slots(st, cap_hs, 4, errcode, errbuf, errsz)) return -1;
    RtW8A8State *ws = rt_w8a8_ensure(st, errcode, errbuf, errsz);
    if (!ws) return -1;
    CUdeviceptr pW = W->dev_ptr, pSm = sm ? sm->dev_ptr : 0, pWq = Wq->dev_ptr, pSc = wsc->dev_ptr;
    uint32_t uN = (uint32_t)N, uK = (uint32_t)K, is_f32 = (W->dtype == DT_F32) ? 1u : 0u;
    void *params[] = {&pW, &pSm, &pWq, &pSc, &uN, &uK, &is_f32};
    return rt_w8a8_launch(st, ws, RT_W8A8_FN_QUANT_W_PC, uN, 1u, 256u, params, errcode, errbuf, errsz);
}

/* W8A8_CALIB_ABSMAX x act_max M K */
static int rt_w8a8_calib_absmax(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *x = NULL, *amax = NULL;
    int M = 0, K = 0;
    if (!rt_w8a8_slot(st, a[0], false, &x) || !rt_w8a8_slot(st, a[1], false, &amax) ||
        !rt_parse_int(a[2], &M) || !rt_parse_int(a[3], &K) ||
        M < 1 || K < 1 || M > RT_W8A8_MAX_DIM || K > RT_W8A8_MAX_DIM) {
        RT_W8A8_ERR("ERR_INVALID_ARG", "W8A8_CALIB_ABSMAX expects x act_max M K");
        return -1;
    }
    uint64_t mk = 0;
    if (!rt_w8a8_mul_u64((uint64_t)M, (uint64_t)K, &mk) ||
        !rt_w8a8_fits(x, DT_BF16, mk, 4u) || !rt_w8a8_fits(amax, DT_F32, (uint64_t)K, 4u) ||
        rt_w8a8_overlap(x, amax)) {
        RT_W8A8_ERR("ERR_INVALID_ARG", "W8A8_CALIB_ABSMAX: shape, dtype, or overlap mismatch");
        return -1;
    }
    RtW8A8State *ws = rt_w8a8_ensure(st, errcode, errbuf, errsz);
    if (!ws) return -1;
    CUdeviceptr px = x->dev_ptr, pa = amax->dev_ptr;
    uint32_t uM = (uint32_t)M, uK = (uint32_t)K;
    unsigned gx = (unsigned)(((uint64_t)uK + 255u) / 256u);
    void *params[] = {&px, &pa, &uM, &uK};
    return rt_w8a8_launch(st, ws, RT_W8A8_FN_CALIB_ABSMAX, gx, 1u, 256u, params, errcode, errbuf, errsz);
}

/* W8A8_SMOOTH_FOLD_NORM gamma|0 act_max W smooth_s inv_s|0 gamma_out|0 N K alpha */
static int rt_w8a8_smooth_fold_norm(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *gam = NULL, *amax = NULL, *W = NULL, *sm = NULL, *invs = NULL, *gout = NULL;
    int N = 0, K = 0;
    char *end = NULL;
    double alpha = strtod(a[8], &end);
    if (!rt_w8a8_slot(st, a[0], true, &gam) || !rt_w8a8_slot(st, a[1], false, &amax) ||
        !rt_w8a8_slot(st, a[2], false, &W) || !rt_w8a8_slot(st, a[3], false, &sm) ||
        !rt_w8a8_slot(st, a[4], true, &invs) || !rt_w8a8_slot(st, a[5], true, &gout) ||
        !rt_parse_int(a[6], &N) || !rt_parse_int(a[7], &K) ||
        N < 1 || K < 1 || N > RT_W8A8_MAX_DIM || K > RT_W8A8_MAX_DIM ||
        !end || *end || !isfinite(alpha) || alpha < 0.0 || alpha > 1.0) {
        RT_W8A8_ERR("ERR_INVALID_ARG", "W8A8_SMOOTH_FOLD_NORM expects gamma|0 act_max W smooth_s inv_s|0 gamma_out|0 N K alpha");
        return -1;
    }
    uint64_t nk = 0;
    if (!rt_w8a8_mul_u64((uint64_t)N, (uint64_t)K, &nk) ||
        !rt_w8a8_fits(amax, DT_F32, (uint64_t)K, 4u) ||
        !rt_w8a8_fits(W, DT_BF16, nk, 4u) ||
        !rt_w8a8_fits(sm, DT_F32, (uint64_t)K, 4u) ||
        (invs && !rt_w8a8_fits(invs, DT_F32, (uint64_t)K, 4u)) ||
        (gam && (gam->dtype != DT_BF16 && gam->dtype != DT_F32)) ||
        (gam && !rt_w8a8_fits(gam, gam->dtype, (uint64_t)K, 4u)) ||
        (gout && (gout->dtype != DT_BF16 && gout->dtype != DT_F32)) ||
        (gout && !rt_w8a8_fits(gout, gout->dtype, (uint64_t)K, 4u))) {
        RT_W8A8_ERR("ERR_INVALID_ARG", "W8A8_SMOOTH_FOLD_NORM: dtype or shape mismatch");
        return -1;
    }
    if ((gout && !gam) || rt_w8a8_overlap(sm, amax) || rt_w8a8_overlap(sm, W) || rt_w8a8_overlap(sm, gam) ||
        rt_w8a8_overlap(sm, invs) || rt_w8a8_overlap(sm, gout) ||
        (invs && (rt_w8a8_overlap(invs, amax) || rt_w8a8_overlap(invs, W) || rt_w8a8_overlap(invs, gam) || rt_w8a8_overlap(invs, gout))) ||
        (gout && (rt_w8a8_overlap(gout, amax) || rt_w8a8_overlap(gout, W) || (gout != gam && rt_w8a8_overlap(gout, gam))))) {
        RT_W8A8_ERR("ERR_INVALID_ARG", "W8A8_SMOOTH_FOLD_NORM: invalid output aliasing or missing gamma");
        return -1;
    }
    RtW8A8State *ws = rt_w8a8_ensure(st, errcode, errbuf, errsz);
    if (!ws) return -1;
    CUdeviceptr pg = gam ? gam->dev_ptr : 0, pa = amax->dev_ptr, pW = W->dev_ptr;
    CUdeviceptr psm = sm->dev_ptr, pinv = invs ? invs->dev_ptr : 0, pgo = gout ? gout->dev_ptr : 0;
    uint32_t uN = (uint32_t)N, uK = (uint32_t)K;
    float falpha = (float)alpha;
    uint32_t gi_f32 = (gam && gam->dtype == DT_F32) ? 1u : 0u;
    uint32_t go_f32 = (gout && gout->dtype == DT_F32) ? 1u : 0u;
    unsigned gx = (unsigned)(((uint64_t)uK + 255u) / 256u);
    void *params[] = {&pg, &pa, &pW, &psm, &pinv, &pgo, &uN, &uK, &falpha, &gi_f32, &go_f32};
    return rt_w8a8_launch(st, ws, RT_W8A8_FN_SMOOTH_FOLD, gx, 1u, 256u, params, errcode, errbuf, errsz);
}

/* W8A8_RMSNORM_QUANT_TOKEN x delta|0 gamma|0 x_out|0 x_q x_scale M K eps */
static int rt_w8a8_rmsnorm_quant_token(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *x = NULL, *delta = NULL, *gam = NULL, *xout = NULL, *xq = NULL, *xsc = NULL;
    int M = 0, K = 0;
    char *end = NULL;
    double eps = strtod(a[8], &end);
    if (!rt_w8a8_slot(st, a[0], false, &x) || !rt_w8a8_slot(st, a[1], true, &delta) ||
        !rt_w8a8_slot(st, a[2], true, &gam) || !rt_w8a8_slot(st, a[3], true, &xout) ||
        !rt_w8a8_slot(st, a[4], false, &xq) || !rt_w8a8_slot(st, a[5], false, &xsc) ||
        !rt_parse_int(a[6], &M) || !rt_parse_int(a[7], &K) ||
        M < 1 || K < 1 || M > RT_W8A8_MAX_DIM || K > RT_W8A8_MAX_DIM ||
        !end || *end || !isfinite(eps) || eps < 0.0) {
        RT_W8A8_ERR("ERR_INVALID_ARG", "W8A8_RMSNORM_QUANT_TOKEN expects x delta|0 gamma|0 x_out|0 x_q x_scale M K eps>=0");
        return -1;
    }
    uint64_t mk = 0;
    if (!rt_w8a8_mul_u64((uint64_t)M, (uint64_t)K, &mk) ||
        !rt_w8a8_fits(x, DT_BF16, mk, 16u) ||
        (delta && !rt_w8a8_fits(delta, DT_BF16, mk, 16u)) ||
        (gam && (gam->dtype != DT_BF16 && gam->dtype != DT_F32)) ||
        (gam && !rt_w8a8_fits(gam, gam->dtype, (uint64_t)K, 16u)) ||
        (xout && !rt_w8a8_fits(xout, DT_BF16, mk, 16u)) ||
        !rt_w8a8_fits(xq, DT_U8, mk, 16u) ||
        !rt_w8a8_fits(xsc, DT_F32, (uint64_t)M, 4u)) {
        RT_W8A8_ERR("ERR_INVALID_ARG", "W8A8_RMSNORM_QUANT_TOKEN: dtype, size, or alignment mismatch");
        return -1;
    }
    if (xout && ((xout != x && rt_w8a8_overlap(xout, x)) ||
                 (delta && xout != delta && rt_w8a8_overlap(xout, delta)) ||
                 rt_w8a8_overlap(xout, gam) || rt_w8a8_overlap(xout, xq) || rt_w8a8_overlap(xout, xsc))) {
        RT_W8A8_ERR("ERR_INVALID_ARG", "W8A8_RMSNORM_QUANT_TOKEN: invalid x_out aliasing");
        return -1;
    }
    if (rt_w8a8_overlap(xq, x) || rt_w8a8_overlap(xq, delta) || rt_w8a8_overlap(xq, gam) || rt_w8a8_overlap(xq, xsc) ||
        rt_w8a8_overlap(xsc, x) || rt_w8a8_overlap(xsc, delta) || rt_w8a8_overlap(xsc, gam)) {
        RT_W8A8_ERR("ERR_INVALID_ARG", "W8A8_RMSNORM_QUANT_TOKEN: x_q/x_scale must not overlap inputs or each other");
        return -1;
    }
    uint64_t cap_hs[6] = {0};
    for (int i = 0; i < 6; ++i) (void)rt_parse_u64(a[i], &cap_hs[i]);
    if (!rt_cuda_flash_capture_slots(st, cap_hs, 6, errcode, errbuf, errsz)) return -1;
    RtW8A8State *ws = rt_w8a8_ensure(st, errcode, errbuf, errsz);
    if (!ws) return -1;
    CUdeviceptr px = x->dev_ptr, pd = delta ? delta->dev_ptr : 0, pg = gam ? gam->dev_ptr : 0;
    CUdeviceptr pxo = xout ? xout->dev_ptr : 0, pxq = xq->dev_ptr, pxsc = xsc->dev_ptr;
    uint32_t uM = (uint32_t)M, uK = (uint32_t)K, gf32 = (gam && gam->dtype == DT_F32) ? 1u : 0u;
    float feps = (float)eps;
    void *params[] = {&px, &pd, &pg, &pxo, &pxq, &pxsc, &uM, &uK, &feps, &gf32};
    return rt_w8a8_launch(st, ws, RT_W8A8_FN_RMSNORM_QUANT, uM, 1u, 256u, params, errcode, errbuf, errsz);
}

/* W8A8_SILU_MUL_QUANT_TOKEN gate_up inv_s|0 x_q x_scale M I */
static int rt_w8a8_silu_mul_quant_token(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *gu = NULL, *invs = NULL, *xq = NULL, *xsc = NULL;
    int M = 0, I = 0;
    if (!rt_w8a8_slot(st, a[0], false, &gu) || !rt_w8a8_slot(st, a[1], true, &invs) ||
        !rt_w8a8_slot(st, a[2], false, &xq) || !rt_w8a8_slot(st, a[3], false, &xsc) ||
        !rt_parse_int(a[4], &M) || !rt_parse_int(a[5], &I) ||
        M < 1 || I < 1 || M > RT_W8A8_MAX_DIM || I > RT_W8A8_MAX_DIM) {
        RT_W8A8_ERR("ERR_INVALID_ARG", "W8A8_SILU_MUL_QUANT_TOKEN expects gate_up inv_s|0 x_q x_scale M I");
        return -1;
    }
    uint64_t mi = 0, m2i = 0;
    if (!rt_w8a8_mul_u64((uint64_t)M, (uint64_t)I, &mi) || !rt_w8a8_mul_u64(mi, 2u, &m2i) ||
        !rt_w8a8_fits(gu, DT_BF16, m2i, 16u) ||
        (invs && !rt_w8a8_fits(invs, DT_F32, (uint64_t)I, 16u)) ||
        !rt_w8a8_fits(xq, DT_U8, mi, 16u) ||
        !rt_w8a8_fits(xsc, DT_F32, (uint64_t)M, 4u)) {
        RT_W8A8_ERR("ERR_INVALID_ARG", "W8A8_SILU_MUL_QUANT_TOKEN: dtype, size, or alignment mismatch");
        return -1;
    }
    if (rt_w8a8_overlap(xq, gu) || rt_w8a8_overlap(xq, invs) || rt_w8a8_overlap(xq, xsc) ||
        rt_w8a8_overlap(xsc, gu) || rt_w8a8_overlap(xsc, invs)) {
        RT_W8A8_ERR("ERR_INVALID_ARG", "W8A8_SILU_MUL_QUANT_TOKEN: output overlap");
        return -1;
    }
    uint64_t cap_hs[4] = {0};
    for (int i = 0; i < 4; ++i) (void)rt_parse_u64(a[i], &cap_hs[i]);
    if (!rt_cuda_flash_capture_slots(st, cap_hs, 4, errcode, errbuf, errsz)) return -1;
    RtW8A8State *ws = rt_w8a8_ensure(st, errcode, errbuf, errsz);
    if (!ws) return -1;
    CUdeviceptr pgu = gu->dev_ptr, pinv = invs ? invs->dev_ptr : 0, pxq = xq->dev_ptr, pxsc = xsc->dev_ptr;
    uint32_t uM = (uint32_t)M, uI = (uint32_t)I;
    void *params[] = {&pgu, &pinv, &pxq, &pxsc, &uM, &uI};
    return rt_w8a8_launch(st, ws, RT_W8A8_FN_SILU_QUANT, uM, 1u, 512u, params, errcode, errbuf, errsz);
}

/* W8A8_QUANT_TOKEN x inv_s|0 x_q x_scale M K */
static int rt_w8a8_quant_token(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *x = NULL, *invs = NULL, *xq = NULL, *xsc = NULL;
    int M = 0, K = 0;
    if (!rt_w8a8_slot(st, a[0], false, &x) || !rt_w8a8_slot(st, a[1], true, &invs) ||
        !rt_w8a8_slot(st, a[2], false, &xq) || !rt_w8a8_slot(st, a[3], false, &xsc) ||
        !rt_parse_int(a[4], &M) || !rt_parse_int(a[5], &K) ||
        M < 1 || K < 1 || M > RT_W8A8_MAX_DIM || K > RT_W8A8_MAX_DIM) {
        RT_W8A8_ERR("ERR_INVALID_ARG", "W8A8_QUANT_TOKEN expects x inv_s|0 x_q x_scale M K");
        return -1;
    }
    uint64_t mk = 0;
    if (!rt_w8a8_mul_u64((uint64_t)M, (uint64_t)K, &mk) ||
        !rt_w8a8_fits(x, DT_BF16, mk, 16u) ||
        (invs && !rt_w8a8_fits(invs, DT_F32, (uint64_t)K, 16u)) ||
        !rt_w8a8_fits(xq, DT_U8, mk, 16u) ||
        !rt_w8a8_fits(xsc, DT_F32, (uint64_t)M, 4u)) {
        RT_W8A8_ERR("ERR_INVALID_ARG", "W8A8_QUANT_TOKEN: dtype, size, or alignment mismatch");
        return -1;
    }
    if (rt_w8a8_overlap(xq, x) || rt_w8a8_overlap(xq, invs) || rt_w8a8_overlap(xq, xsc) ||
        rt_w8a8_overlap(xsc, x) || rt_w8a8_overlap(xsc, invs)) {
        RT_W8A8_ERR("ERR_INVALID_ARG", "W8A8_QUANT_TOKEN: output overlap");
        return -1;
    }
    uint64_t cap_hs[4] = {0};
    for (int i = 0; i < 4; ++i) (void)rt_parse_u64(a[i], &cap_hs[i]);
    if (!rt_cuda_flash_capture_slots(st, cap_hs, 4, errcode, errbuf, errsz)) return -1;
    RtW8A8State *ws = rt_w8a8_ensure(st, errcode, errbuf, errsz);
    if (!ws) return -1;
    CUdeviceptr px = x->dev_ptr, pinv = invs ? invs->dev_ptr : 0, pxq = xq->dev_ptr, pxsc = xsc->dev_ptr;
    uint32_t uM = (uint32_t)M, uK = (uint32_t)K;
    void *params[] = {&px, &pinv, &pxq, &pxsc, &uM, &uK};
    return rt_w8a8_launch(st, ws, RT_W8A8_FN_QUANT_TOK, uM, 1u, 256u, params, errcode, errbuf, errsz);
}

/* cuBLASLt INT8 GEMM (CUDA_R_8I x CUDA_R_8I -> CUDA_R_32I) + fused vectorized dequant epilogue */
static int rt_w8a8_gemm_cublaslt(RtState *st, RtW8A8State *ws,
                                 const RtSlot *xq, const RtSlot *wq, const RtSlot *xsc, const RtSlot *wsc,
                                 const RtSlot *res, const RtSlot *out,
                                 int M, int N, int K, char *errcode, char *errbuf, size_t errsz) {
    if (!st->cublaslt && !st->cu.is_capturing && !rt_cublaslt_init(st, errbuf, errsz)) {
        strcpy(errcode, "ERR_CUDA");
        return -1;
    }
    struct RtCublasLt *lt = st->cublaslt;
    if (!lt) {
        RT_W8A8_ERR("ERR_CAPTURE", "cuBLASLt is cold; call W8A8_PREPARE before capture");
        return -1;
    }
    uint64_t mn = 0, i32_bytes = 0;
    if (!rt_w8a8_mul_u64((uint64_t)M, (uint64_t)N, &mn) || !rt_w8a8_mul_u64(mn, 4u, &i32_bytes)) {
        RT_W8A8_ERR("ERR_INVALID_ARG", "W8A8_GEMM_S8_DEQUANT_BF16: output size overflow");
        return -1;
    }
    RtLtStreamWs *lt_sw = rt_lt_stream_ws(st, errcode, errbuf, errsz);
    if (!lt_sw) return -1;
    RtW8A8StreamWs *sw = rt_w8a8_stream_ws(st, ws, (size_t)i32_bytes, 0u, errcode, errbuf, errsz);
    if (!sw) return -1;

    RtW8A8LtEntry *hit = NULL, *oldest = &ws->lt_cache[0];
    for (int i = 0; i < RT_W8A8_LT_CACHE; ++i) {
        RtW8A8LtEntry *e = &ws->lt_cache[i];
        if (e->used && e->m == M && e->n == N && e->k == K) { hit = e; break; }
        if (e->used < oldest->used) oldest = e;
    }
    if (!hit) {
        if (st->cu.is_capturing) {
            RT_W8A8_ERR("ERR_CAPTURE", "W8A8 cuBLASLt shape is cold during capture");
            return -1;
        }
        RtW8A8LtEntry fresh;
        memset(&fresh, 0, sizeof(fresh));
        fresh.m = M; fresh.n = N; fresh.k = K;
        int32_t ta = CUBLAS_OP_T, tb = CUBLAS_OP_N;
        cublasStatus_t cst = lt->op_create(&fresh.op, CUBLAS_COMPUTE_32I, CUDA_R_32I);
        if (cst == CUBLAS_STATUS_SUCCESS) cst = lt->op_set(fresh.op, RT_LT_DESC_TRANSA, &ta, sizeof(ta));
        if (cst == CUBLAS_STATUS_SUCCESS) cst = lt->op_set(fresh.op, RT_LT_DESC_TRANSB, &tb, sizeof(tb));
        if (cst == CUBLAS_STATUS_SUCCESS) cst = lt->layout_create(&fresh.la, CUDA_R_8I, (uint64_t)K, (uint64_t)N, K);
        if (cst == CUBLAS_STATUS_SUCCESS) cst = lt->layout_create(&fresh.lb, CUDA_R_8I, (uint64_t)K, (uint64_t)M, K);
        if (cst == CUBLAS_STATUS_SUCCESS) cst = lt->layout_create(&fresh.lc, CUDA_R_32I, (uint64_t)N, (uint64_t)M, N);
        RtLtHeuristic cands[16];
        int cnt = 0;
        if (cst == CUBLAS_STATUS_SUCCESS)
            cst = lt->heuristic(lt->handle, fresh.op, fresh.la, fresh.lb, fresh.lc, fresh.lc,
                                lt->pref, 16, cands, &cnt);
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
            rt_w8a8_lt_entry_destroy(lt, &fresh);
            RT_W8A8_ERR("ERR_UNSUPPORTED", "no cuBLASLt INT8 heuristic for %dx%dx%d (status=%d)", M, N, K, cst);
            return -1;
        }
        fresh.algo = cands[chosen].algo;
        fresh.ws_size = cands[chosen].workspace_size;
        if (oldest->used) rt_w8a8_lt_entry_destroy(lt, oldest);
        *oldest = fresh;
        hit = oldest;
    }
    hit->used = ++ws->lt_clock;

    const int32_t alpha = 1, beta = 0;
    void *cptr = (void *)(uintptr_t)sw->i32_buf;
    cublasStatus_t cst = lt->matmul(lt->handle, hit->op, &alpha,
                                    (const void *)(uintptr_t)wq->dev_ptr, hit->la,
                                    (const void *)(uintptr_t)xq->dev_ptr, hit->lb,
                                    &beta, cptr, hit->lc, cptr, hit->lc,
                                    &hit->algo, (void *)(uintptr_t)lt_sw->workspace, hit->ws_size, st->cu.stream);
    if (cst != CUBLAS_STATUS_SUCCESS) {
        RT_W8A8_ERR("ERR_CUDA", "cuBLASLt INT8 matmul failed: %d", cst);
        return -1;
    }
    st->cublas_calls++;

    CUdeviceptr pacc = sw->i32_buf, pxsc = xsc->dev_ptr, pwsc = wsc->dev_ptr;
    CUdeviceptr pres = res ? res->dev_ptr : 0, pout = out->dev_ptr;
    uint32_t uM = (uint32_t)M, uN = (uint32_t)N, out_f32 = (out->dtype == DT_F32) ? 1u : 0u;
    uint64_t work = (!out_f32 && (uN & 3u) == 0u) ? (mn >> 2) : mn;
    uint64_t gx64 = (work + 255u) / 256u;
    if (gx64 == 0u || gx64 > 0x7fffffffULL) {
        RT_W8A8_ERR("ERR_INVALID_ARG", "W8A8_GEMM_S8_DEQUANT_BF16: dequant grid overflow");
        return -1;
    }
    unsigned gx = (unsigned)gx64;
    void *params[] = {&pacc, &pxsc, &pwsc, &pres, &pout, &uM, &uN, &out_f32};
    return rt_w8a8_launch(st, ws, RT_W8A8_FN_DEQUANT_I32, gx, 1u, 256u, params, errcode, errbuf, errsz);
}

static uint32_t rt_w8a8_calc_splits(RtState *st, uint32_t ctas_xy, uint32_t K, uint32_t target_waves) {
    uint32_t sms = (uint32_t)rt_pa_query_sms(st);
    if (sms < 1u) sms = 108u;
    uint32_t num_k = K >> 6;
    uint32_t target = sms * target_waves;
    uint32_t sp = 1u;
    if (ctas_xy < target && num_k >= 4u) {
        sp = (target + ctas_xy - 1u) / ctas_xy;
        if (sp > 8u) sp = 8u;
        if (sp > num_k / 2u) sp = num_k / 2u;
        if (sp < 1u) sp = 1u;
    }
    return sp;
}

static int rt_w8a8_launch_sk(RtState *st, RtW8A8State *ws, int fn_id,
                             uint32_t ctas_xy, uint32_t sp, uint64_t mn,
                             CUdeviceptr pxq, CUdeviceptr pwq, CUdeviceptr pxsc, CUdeviceptr pwsc,
                             CUdeviceptr pres, CUdeviceptr pout,
                             uint32_t uM, uint32_t uN, uint32_t uK, uint32_t out_f32,
                             char *errcode, char *errbuf, size_t errsz) {
    CUdeviceptr pws = 0, psem = 0;
    if (sp > 1u) {
        uint64_t sp_mn = 0, ws_b = 0, sem_b = 0;
        if (!rt_w8a8_mul_u64((uint64_t)sp, mn, &sp_mn) ||
            !rt_w8a8_mul_u64(sp_mn, 4u, &ws_b) ||
            !rt_w8a8_mul_u64((uint64_t)ctas_xy, 4u, &sem_b) ||
            !st->cu.cuMemsetD32Async) {
            sp = 1u;
        } else {
            RtW8A8StreamWs *sw = rt_w8a8_stream_ws(st, ws, (size_t)ws_b, (size_t)sem_b, errcode, errbuf, errsz);
            if (!sw) return -1;
            pws = sw->i32_buf;
            psem = sw->sem_buf;
            CUresult mr = st->cu.cuMemsetD32Async(psem, 0u, (size_t)ctas_xy, st->cu.stream);
            if (mr != CUDA_SUCCESS) {
                RT_W8A8_ERR("ERR_CUDA", "W8A8 sem memset failed: %d", mr);
                return -1;
            }
        }
    }
    void *params[] = {&pxq, &pwq, &pxsc, &pwsc, &pres, &pout, &pws, &psem, &uM, &uN, &uK, &out_f32, &sp};
    return rt_w8a8_launch(st, ws, fn_id, ctas_xy, sp, 256u, params, errcode, errbuf, errsz);
}

/* W8A8_GEMM_S8_DEQUANT_BF16 x_q w_q x_scale w_scale residual|0 out M N K [mode] */
static int rt_w8a8_gemm_s8(RtState *st, char **a, int nargs, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *xq = NULL, *wq = NULL, *xsc = NULL, *wsc = NULL, *res = NULL, *out = NULL;
    int M = 0, N = 0, K = 0, mode = 0;
    if (!rt_w8a8_slot(st, a[0], false, &xq) || !rt_w8a8_slot(st, a[1], false, &wq) ||
        !rt_w8a8_slot(st, a[2], false, &xsc) || !rt_w8a8_slot(st, a[3], false, &wsc) ||
        !rt_w8a8_slot(st, a[4], true, &res) || !rt_w8a8_slot(st, a[5], false, &out) ||
        !rt_parse_int(a[6], &M) || !rt_parse_int(a[7], &N) || !rt_parse_int(a[8], &K) ||
        (nargs == 10 && !rt_parse_int(a[9], &mode)) ||
        M < 1 || N < 1 || K < 1 || M > RT_W8A8_MAX_DIM || N > RT_W8A8_MAX_DIM || K > RT_W8A8_MAX_DIM ||
        mode < 0 || mode > 2) {
        RT_W8A8_ERR("ERR_INVALID_ARG", "W8A8_GEMM_S8_DEQUANT_BF16 expects x_q w_q x_scale w_scale res|0 out M N K [0|1|2]");
        return -1;
    }
    if (out->dtype != DT_BF16 && out->dtype != DT_F32) {
        RT_W8A8_ERR("ERR_INVALID_ARG", "W8A8_GEMM_S8_DEQUANT_BF16: out must be bf16 or f32");
        return -1;
    }
    uint64_t mk = 0, nk = 0, mn = 0;
    if (!rt_w8a8_mul_u64((uint64_t)M, (uint64_t)K, &mk) ||
        !rt_w8a8_mul_u64((uint64_t)N, (uint64_t)K, &nk) ||
        !rt_w8a8_mul_u64((uint64_t)M, (uint64_t)N, &mn) ||
        !rt_w8a8_fits(xq, DT_U8, mk, 16u) ||
        !rt_w8a8_fits(wq, DT_U8, nk, 16u) ||
        !rt_w8a8_fits(xsc, DT_F32, (uint64_t)M, 4u) ||
        !rt_w8a8_fits(wsc, DT_F32, (uint64_t)N, 4u) ||
        (res && !rt_w8a8_fits(res, DT_BF16, mn, 4u)) ||
        !rt_w8a8_fits(out, out->dtype, mn, 4u)) {
        RT_W8A8_ERR("ERR_INVALID_ARG", "W8A8_GEMM_S8_DEQUANT_BF16: dtype, size, or alignment mismatch");
        return -1;
    }
    /* In-place out == residual is safe (each thread owns disjoint outputs); all other output overlaps rejected. */
    if (rt_w8a8_overlap(out, xq) || rt_w8a8_overlap(out, wq) ||
        rt_w8a8_overlap(out, xsc) || rt_w8a8_overlap(out, wsc) ||
        (res && out != res && rt_w8a8_overlap(out, res))) {
        RT_W8A8_ERR("ERR_INVALID_ARG", "W8A8_GEMM_S8_DEQUANT_BF16: invalid output aliasing");
        return -1;
    }
    uint64_t cap_hs[6] = {0};
    for (int i = 0; i < 6; ++i) (void)rt_parse_u64(a[i], &cap_hs[i]);
    if (!rt_cuda_flash_capture_slots(st, cap_hs, 6, errcode, errbuf, errsz)) return -1;

    RtW8A8State *ws = rt_w8a8_ensure(st, errcode, errbuf, errsz);
    if (!ws) return -1;

    CUdeviceptr pxq = xq->dev_ptr, pwq = wq->dev_ptr, pxsc = xsc->dev_ptr, pwsc = wsc->dev_ptr;
    CUdeviceptr pres = res ? res->dev_ptr : 0, pout = out->dev_ptr;
    uint32_t uM = (uint32_t)M, uN = (uint32_t)N, uK = (uint32_t)K;
    uint32_t out_f32 = (out->dtype == DT_F32) ? 1u : 0u;

    /* Explicit cuBLASLt mode=2 (requires K%4==0, N%4==0, 256B aligned) */
    if (mode == 2) {
        if ((uK & 3u) != 0u || (uN & 3u) != 0u || (xq->dev_ptr % 256u) != 0u || (wq->dev_ptr % 256u) != 0u) {
            RT_W8A8_ERR("ERR_INVALID_ARG", "W8A8 cuBLASLt mode requires K%%4==0, N%%4==0, 256B aligned slots");
            return -1;
        }
        return rt_w8a8_gemm_cublaslt(st, ws, xq, wq, xsc, wsc, res, out, M, N, K, errcode, errbuf, errsz);
    }

    /* Fast path 1: M == 1 vectorized dp4a streaming GEMV */
    if (uM == 1u && (uK & 15u) == 0u) {
        unsigned gx = (unsigned)((uN + 3u) / 4u);
        void *params[] = {&pxq, &pwq, &pxsc, &pwsc, &pres, &pout, &uN, &uK, &out_f32};
        return rt_w8a8_launch(st, ws, RT_W8A8_FN_GEMV_M1, gx, 1u, 128u, params, errcode, errbuf, errsz);
    }

    /* Fast paths 2-4: Hybrid optimal dispatch (mode 0 = auto, mode 1 = force custom MMA) */
    if ((uK & 63u) == 0u && (uN & 1u) == 0u) {
        if (uM <= 24u) {
            if (uM <= 16u) {
                uint32_t ctas_n = (uN + 127u) >> 7;
                uint32_t sp = rt_w8a8_calc_splits(st, ctas_n, uK, 1u);
                return rt_w8a8_launch_sk(st, ws, RT_W8A8_FN_GEMM_SMALL_M, ctas_n, sp, mn,
                                         pxq, pwq, pxsc, pwsc, pres, pout, uM, uN, uK, out_f32, errcode, errbuf, errsz);
            }
        }
        /* For 25 <= M <= 128 with < 64 128x128 tiles (and tall-K M <= 256 with <= 64 tiles), M*N*4 fits inside
         * A100's 40 MB L2 cache, so cuBLASLt INT8 + L2-resident fused w8a8_dequant_i32_bf16 hits 100-285 TOPS. */
        uint64_t tiles_128 = (uint64_t)((uM + 127u) >> 7) * (uint64_t)((uN + 127u) >> 7);
        bool lt_ok = ((uK & 3u) == 0u && (uN & 3u) == 0u &&
                      (xq->dev_ptr % 256u) == 0u && (wq->dev_ptr % 256u) == 0u);
        if (mode == 0 && lt_ok &&
            ((uM >= 25u && uM <= 96u) || (uM <= 128u && tiles_128 < 64u) ||
             (uM <= 256u && tiles_128 <= 64u))) {
            return rt_w8a8_gemm_cublaslt(st, ws, xq, wq, xsc, wsc, res, out, M, N, K, errcode, errbuf, errsz);
        }
        if (uM <= 64u || (uM <= 256u && tiles_128 < 64u)) {
            uint64_t ctas_xy64 = (uint64_t)((uM + 63u) >> 6) * (uint64_t)((uN + 127u) >> 7);
            if (ctas_xy64 == 0u || ctas_xy64 > 0x7fffffffULL) {
                RT_W8A8_ERR("ERR_INVALID_ARG", "W8A8_GEMM_S8_DEQUANT_BF16: grid overflow");
                return -1;
            }
            uint32_t ctas_xy = (uint32_t)ctas_xy64;
            uint32_t sp = rt_w8a8_calc_splits(st, ctas_xy, uK, 2u);
            return rt_w8a8_launch_sk(st, ws, RT_W8A8_FN_GEMM_64X128, ctas_xy, sp, mn,
                                     pxq, pwq, pxsc, pwsc, pres, pout, uM, uN, uK, out_f32, errcode, errbuf, errsz);
        }

        if (tiles_128 == 0u || tiles_128 > 0x7fffffffULL) {
            RT_W8A8_ERR("ERR_INVALID_ARG", "W8A8_GEMM_S8_DEQUANT_BF16: 128x128 grid overflow");
            return -1;
        }
        unsigned gx = (unsigned)tiles_128;
        void *params[] = {&pxq, &pwq, &pxsc, &pwsc, &pres, &pout, &uM, &uN, &uK, &out_f32};
        return rt_w8a8_launch(st, ws, RT_W8A8_FN_GEMM_128X128, gx, 1u, 256u, params, errcode, errbuf, errsz);
    }

    /* Fallback 5: cuBLASLt INT8 when K%4==0 && N%4==0 (unless mode==1 forces scalar ref) */
    if (mode == 0 && (uK & 3u) == 0u && (uN & 3u) == 0u &&
        (xq->dev_ptr % 256u) == 0u && (wq->dev_ptr % 256u) == 0u) {
        return rt_w8a8_gemm_cublaslt(st, ws, xq, wq, xsc, wsc, res, out, M, N, K, errcode, errbuf, errsz);
    }

    /* General exact fallback for arbitrary small/unaligned (M, N, K) */
    uint64_t ref_gx = (mn + 255u) / 256u;
    if (ref_gx == 0u || ref_gx > 0x7fffffffULL) {
        RT_W8A8_ERR("ERR_INVALID_ARG", "W8A8_GEMM_S8_DEQUANT_BF16: fallback grid overflow");
        return -1;
    }
    unsigned gx = (unsigned)ref_gx;
    void *params[] = {&pxq, &pwq, &pxsc, &pwsc, &pres, &pout, &uM, &uN, &uK, &out_f32};
    return rt_w8a8_launch(st, ws, RT_W8A8_FN_GEMM_REF, gx, 1u, 256u, params, errcode, errbuf, errsz);
}

/* Returns 1 handled OK, -1 handled error, 0 not a W8A8_ verb. */
static int rt_cuda_w8a8_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                     char *payload, size_t psz, char *errcode, char *errbuf, size_t errsz) {
    if (strncmp(verb, "W8A8_", 5) != 0) return 0;
    payload[0] = '\0';
    if (!rt_w8a8_supported(st)) {
        RT_W8A8_ERR("ERR_UNSUPPORTED", "W8A8 kernels require a real NVIDIA CUDA device with sm_80 or newer");
        return -1;
    }
    char **a = toks + 3;
    int nargs = ntoks - 3;
    if (strcmp(verb, "W8A8_PREPARE") == 0) {
        uint64_t max_mn = RT_W8A8_DEFAULT_SCRATCH_ELEMS;
        if (nargs > 1 || (nargs == 1 && !rt_parse_u64(a[0], &max_mn))) {
            RT_W8A8_ERR("ERR_PARSE", "W8A8_PREPARE expects optional [max_mn]");
            return -1;
        }
        uint64_t scratch_b = 0;
        if (max_mn > (uint64_t)(1ULL << 29) || !rt_w8a8_mul_u64(max_mn, 4u, &scratch_b)) {
            RT_W8A8_ERR("ERR_INVALID_ARG", "W8A8_PREPARE: max_mn out of range");
            return -1;
        }
        RtW8A8State *ws = rt_w8a8_ensure(st, errcode, errbuf, errsz);
        if (!ws) return -1;
        if (!rt_w8a8_stream_ws(st, ws, (size_t)scratch_b, (size_t)RT_W8A8_SEM_ELEMS * 4u, errcode, errbuf, errsz))
            return -1;
        snprintf(payload, psz, "ready");
        return 1;
    }
    if (strcmp(verb, "W8A8_QUANT_WEIGHT_PC") == 0) {
        if (nargs != 6) { RT_W8A8_ERR("ERR_PARSE", "W8A8_QUANT_WEIGHT_PC expects 6 args"); return -1; }
        return rt_w8a8_quant_weight_pc(st, a, errcode, errbuf, errsz);
    }
    if (strcmp(verb, "W8A8_CALIB_ABSMAX") == 0) {
        if (nargs != 4) { RT_W8A8_ERR("ERR_PARSE", "W8A8_CALIB_ABSMAX expects 4 args"); return -1; }
        return rt_w8a8_calib_absmax(st, a, errcode, errbuf, errsz);
    }
    if (strcmp(verb, "W8A8_SMOOTH_FOLD_NORM") == 0) {
        if (nargs != 9) { RT_W8A8_ERR("ERR_PARSE", "W8A8_SMOOTH_FOLD_NORM expects 9 args"); return -1; }
        return rt_w8a8_smooth_fold_norm(st, a, errcode, errbuf, errsz);
    }
    if (strcmp(verb, "W8A8_RMSNORM_QUANT_TOKEN") == 0) {
        if (nargs != 9) { RT_W8A8_ERR("ERR_PARSE", "W8A8_RMSNORM_QUANT_TOKEN expects 9 args"); return -1; }
        return rt_w8a8_rmsnorm_quant_token(st, a, errcode, errbuf, errsz);
    }
    if (strcmp(verb, "W8A8_SILU_MUL_QUANT_TOKEN") == 0) {
        if (nargs != 6) { RT_W8A8_ERR("ERR_PARSE", "W8A8_SILU_MUL_QUANT_TOKEN expects 6 args"); return -1; }
        return rt_w8a8_silu_mul_quant_token(st, a, errcode, errbuf, errsz);
    }
    if (strcmp(verb, "W8A8_QUANT_TOKEN") == 0) {
        if (nargs != 6) { RT_W8A8_ERR("ERR_PARSE", "W8A8_QUANT_TOKEN expects 6 args"); return -1; }
        return rt_w8a8_quant_token(st, a, errcode, errbuf, errsz);
    }
    if (strcmp(verb, "W8A8_GEMM_S8_DEQUANT_BF16") == 0) {
        if (nargs != 9 && nargs != 10) {
            RT_W8A8_ERR("ERR_PARSE", "W8A8_GEMM_S8_DEQUANT_BF16 expects 9 or 10 args");
            return -1;
        }
        return rt_w8a8_gemm_s8(st, a, nargs, errcode, errbuf, errsz);
    }
    RT_W8A8_ERR("ERR_PARSE", "unknown W8A8 verb");
    return -1;
}

#endif /* ALIEN_ML_RT_CUDA_W8A8_H */
