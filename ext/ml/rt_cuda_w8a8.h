#ifndef ALIEN_ML_RT_CUDA_W8A8_H
#define ALIEN_ML_RT_CUDA_W8A8_H

/* Native W8A8 SmoothQuant INT8 Tensor Core engine (sm_80+).
 * Pure-CPU validation, alignment/overlap/alias guards, split-K heuristics, and 6-way hybrid
 * Tensor Core / cuBLASLt GEMM planning live in freestanding Typed Alien-S leaves:
 * ext/ml/kernels/rt_w8a8_leaves.aln. */

#include <stddef.h>
#include "rt_common.h"

#if defined(ALIEN_ML_HAVE_GENERATED_PTX) && !defined(ALIEN_ML_HAVE_W4B_LEAVES)
#error "ext/ml/rt_cuda_w8a8.h requires -DALIEN_ML_HAVE_W4B_LEAVES + rt_w8a8_leaves.o on PTX builds"
#endif

#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cuda_w8a8_ptx.h"
#endif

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
    "w8a8_quant_weight_pc", "w8a8_calib_absmax", "w8a8_smooth_fold_norm",
    "w8a8_rmsnorm_quant_token", "w8a8_silu_mul_quant_token", "w8a8_quant_token",
    "w8a8_gemv_m1", "w8a8_gemm_m16_sk", "w8a8_gemm_64x128",
    "w8a8_gemm_128x128", "w8a8_dequant_i32_bf16", "w8a8_gemm_ref",
};

#define RT_W8A8_LT_CACHE 64
#define RT_W8A8_MAX_STREAMS 20
#define RT_W8A8_SEM_ELEMS 4096u
#define RT_W8A8_DEFAULT_SCRATCH_ELEMS (4ULL * 1024ULL * 1024ULL)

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

#ifdef ALIEN_ML_HAVE_W4B_LEAVES
typedef struct {
    uint32_t present, dtype, esz, pad;
    int64_t numel;
    uint64_t dev_ptr, slot_ptr;
} W4bW8Slot;

typedef struct {
    uint32_t op, sms;
    int64_t p[4];
    uint32_t flags, pad0;
    uint64_t rsv0, rsv1;
    W4bW8Slot slots[6];
} W4bW8Req;

typedef struct {
    uint32_t path, fn_id, gx, gy, bx, aux0, aux1, pad0;
    uint64_t ws_bytes, sem_bytes, mn, pad1;
} W4bW8Plan;

_Static_assert(DT_F32 == 0 && DT_BF16 == 8 && DT_U8 == 9, "W4bW8 RtDtype enum pin");
_Static_assert(sizeof(W4bW8Slot) == 40 && offsetof(W4bW8Slot, dtype) == 4 && offsetof(W4bW8Slot, esz) == 8 &&
               offsetof(W4bW8Slot, numel) == 16 && offsetof(W4bW8Slot, dev_ptr) == 24 &&
               offsetof(W4bW8Slot, slot_ptr) == 32, "W4bW8Slot layout pin");
_Static_assert(sizeof(W4bW8Req) == 304 && offsetof(W4bW8Req, sms) == 4 && offsetof(W4bW8Req, p) == 8 &&
               offsetof(W4bW8Req, flags) == 40 && offsetof(W4bW8Req, slots) == 64, "W4bW8Req layout pin");
_Static_assert(sizeof(W4bW8Plan) == 64 && offsetof(W4bW8Plan, fn_id) == 4 && offsetof(W4bW8Plan, gx) == 8 &&
               offsetof(W4bW8Plan, gy) == 12 && offsetof(W4bW8Plan, bx) == 16 && offsetof(W4bW8Plan, aux0) == 20 &&
               offsetof(W4bW8Plan, aux1) == 24 && offsetof(W4bW8Plan, ws_bytes) == 32 &&
               offsetof(W4bW8Plan, sem_bytes) == 40 && offsetof(W4bW8Plan, mn) == 48 &&
               offsetof(W4bW8Plan, pad1) == 56, "W4bW8Plan layout pin");

extern int64_t w4b_w8a8_plan_op(const uint8_t *req, int64_t rlen, uint8_t *out, int64_t olen);
#endif /* ALIEN_ML_HAVE_W4B_LEAVES */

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
        for (int i = 0; i < RT_W8A8_LT_CACHE; ++i)
            if (ws->lt_cache[i].used) rt_w8a8_lt_entry_destroy(st->cublaslt, &ws->lt_cache[i]);
    }
    bool cap_blocked = st->cu.is_capturing || st->cu.capture_stuck;
    for (int i = 0; i < ws->n_sw; ++i) {
        if (!cap_blocked) {
            if (ws->sw[i].i32_buf) (void)rt_cuda_free_quiesced(st, ws->sw[i].i32_buf);
            if (ws->sw[i].sem_buf) (void)rt_cuda_free_quiesced(st, ws->sw[i].sem_buf);
        }
    }
    if (ws->mod) {
        if (st->cu.loaded && !st->poisoned && !cap_blocked && st->cu.cuModuleUnload)
            (void)st->cu.cuModuleUnload(ws->mod);
        else if (cap_blocked)
            (void)rt_cublas_defer_stuck_handle((void *)ws->mod);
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
    if (!ws) { RT_W8A8_ERR("ERR_OOM", "failed to allocate W8A8 runtime state"); return NULL; }
    CUresult r = st->cu.cuModuleLoadDataEx(&ws->mod, RT_W8A8_PTX, 0, NULL, NULL);
    if (r != CUDA_SUCCESS) { free(ws); RT_W8A8_ERR("ERR_CUDA", "W8A8 PTX module load failed: %d", r); return NULL; }
    for (int i = 0; i < RT_W8A8_FN_COUNT; ++i) {
        r = st->cu.cuModuleGetFunction(&ws->fn[i], ws->mod, RT_W8A8_FN_NAMES[i]);
        if (r != CUDA_SUCCESS) {
            st->cu.cuModuleUnload(ws->mod); free(ws);
            RT_W8A8_ERR("ERR_CUDA", "W8A8 kernel resolve '%s' failed: %d", RT_W8A8_FN_NAMES[i], r);
            return NULL;
        }
    }
    st->cu.w8a8 = ws;
    st->cu.w8a8_teardown = rt_cuda_w8a8_teardown;
    return ws;
#endif
}

static bool rt_w8a8_grow_buf(RtState *st, CUdeviceptr *buf, size_t *bytes, size_t need, size_t min_b,
                             const char *what, char *errcode, char *errbuf, size_t errsz) {
    if (need <= *bytes) return true;
    if (st->cu.is_capturing) {
        RT_W8A8_ERR("ERR_CAPTURE", "W8A8 %s too small during capture; call W8A8_PREPARE first", what);
        return false;
    }
    size_t alloc_b = need < min_b ? min_b : need;
    CUdeviceptr p = 0;
    CUresult r = rt_cuda_mem_alloc_cap_safe(st, &p, alloc_b);
    r = rt_cuda_retry_oom(st, &p, alloc_b, r);
    if (r != CUDA_SUCCESS || !p) {
        RT_W8A8_ERR(r == RT_CUDA_ERROR_OUT_OF_MEMORY ? "ERR_OOM" : "ERR_CUDA",
                    "W8A8 %s alloc (%zu bytes) failed: %d", what, alloc_b, r);
        return false;
    }
    if (*buf) (void)rt_cuda_free_quiesced(st, *buf);
    *buf = p;
    *bytes = alloc_b;
    st->cuda_allocs++;
    return true;
}

static RtW8A8StreamWs *rt_w8a8_stream_ws(RtState *st, RtW8A8State *ws, size_t need_i32_bytes,
                                         size_t need_sem_bytes, char *errcode, char *errbuf, size_t errsz) {
    CUstream stream = st->cu.stream;
    RtW8A8StreamWs *sw = NULL;
    for (int i = 0; i < ws->n_sw; ++i)
        if (ws->sw[i].stream == stream) { sw = &ws->sw[i]; break; }
    if (!sw) {
        if (ws->n_sw >= RT_W8A8_MAX_STREAMS) {
            RT_W8A8_ERR("ERR_OOM", "W8A8 per-stream workspace table full (max %d)", RT_W8A8_MAX_STREAMS);
            return NULL;
        }
        sw = &ws->sw[ws->n_sw++];
        memset(sw, 0, sizeof(*sw));
        sw->stream = stream;
    }
    if (!rt_w8a8_grow_buf(st, &sw->i32_buf, &sw->i32_bytes, need_i32_bytes,
                          (size_t)RT_W8A8_DEFAULT_SCRATCH_ELEMS * 4u, "scratch", errcode, errbuf, errsz) ||
        !rt_w8a8_grow_buf(st, &sw->sem_buf, &sw->sem_bytes, need_sem_bytes,
                          (size_t)RT_W8A8_SEM_ELEMS * 4u, "sem buffer", errcode, errbuf, errsz))
        return NULL;
    return sw;
}

static void rt_cuda_w8a8_prepare_capture(RtState *st) {
    if (!rt_w8a8_supported(st) || st->cu.is_capturing) return;
    char code[64] = {0}, buf[256] = {0};
    RtW8A8State *ws = rt_w8a8_ensure(st, code, buf, sizeof(buf));
    if (ws) (void)rt_w8a8_stream_ws(st, ws, (size_t)RT_W8A8_DEFAULT_SCRATCH_ELEMS * 4u,
                                    (size_t)RT_W8A8_SEM_ELEMS * 4u, code, buf, sizeof(buf));
}

#ifdef ALIEN_ML_HAVE_W4B_LEAVES
static bool rt_w8a8_slot(RtState *st, const char *tok, bool optional, RtSlot **out, uint64_t *hout) {
    uint64_t h = 0;
    if (!rt_parse_u64(tok, &h)) return false;
    if (hout) *hout = h;
    if (h == 0) { if (!optional) return false; *out = NULL; return true; }
    RtSlot *s = rt_lookup_handle(st, h);
    if (!s || !s->is_cuda || !s->dev_ptr) return false;
    *out = s;
    return true;
}

static int rt_w8a8_launch(RtState *st, RtW8A8State *ws, int fn_id, unsigned gx, unsigned gy, unsigned bx,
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

static int rt_w8a8_gemm_cublaslt(RtState *st, RtW8A8State *ws, const RtSlot *xq, const RtSlot *wq,
                                 const RtSlot *xsc, const RtSlot *wsc, const RtSlot *res, const RtSlot *out,
                                 int M, int N, int K, const W4bW8Plan *pl, char *errcode, char *errbuf, size_t errsz) {
    if (!st->cublaslt && !st->cu.is_capturing && !rt_cublaslt_init(st, errbuf, errsz)) { strcpy(errcode, "ERR_CUDA"); return -1; }
    struct RtCublasLt *lt = st->cublaslt;
    if (!lt) { RT_W8A8_ERR("ERR_CAPTURE", "cuBLASLt is cold; call W8A8_PREPARE before capture"); return -1; }
    RtLtStreamWs *lt_sw = rt_lt_stream_ws(st, errcode, errbuf, errsz);
    if (!lt_sw) return -1;
    RtW8A8StreamWs *sw = rt_w8a8_stream_ws(st, ws, (size_t)pl->ws_bytes, 0u, errcode, errbuf, errsz);
    if (!sw) return -1;
    RtW8A8LtEntry *hit = NULL, *oldest = &ws->lt_cache[0];
    for (int i = 0; i < RT_W8A8_LT_CACHE; ++i) {
        RtW8A8LtEntry *e = &ws->lt_cache[i];
        if (e->used && e->m == M && e->n == N && e->k == K) { hit = e; break; }
        if (e->used < oldest->used) oldest = e;
    }
    if (!hit) {
        if (st->cu.is_capturing) { RT_W8A8_ERR("ERR_CAPTURE", "W8A8 cuBLASLt shape is cold during capture"); return -1; }
        RtW8A8LtEntry fresh = {0};
        fresh.m = M; fresh.n = N; fresh.k = K;
        int32_t ta = CUBLAS_OP_T, tb = CUBLAS_OP_N;
        cublasStatus_t cst = lt->op_create(&fresh.op, CUBLAS_COMPUTE_32I, CUDA_R_32I);
        if (cst == CUBLAS_STATUS_SUCCESS) cst = lt->op_set(fresh.op, RT_LT_DESC_TRANSA, &ta, sizeof(ta));
        if (cst == CUBLAS_STATUS_SUCCESS) cst = lt->op_set(fresh.op, RT_LT_DESC_TRANSB, &tb, sizeof(tb));
        if (cst == CUBLAS_STATUS_SUCCESS) cst = lt->layout_create(&fresh.la, CUDA_R_8I, (uint64_t)K, (uint64_t)N, K);
        if (cst == CUBLAS_STATUS_SUCCESS) cst = lt->layout_create(&fresh.lb, CUDA_R_8I, (uint64_t)K, (uint64_t)M, K);
        if (cst == CUBLAS_STATUS_SUCCESS) cst = lt->layout_create(&fresh.lc, CUDA_R_32I, (uint64_t)N, (uint64_t)M, N);
        RtLtHeuristic cands[16];
        int cnt = 0, chosen = -1;
        if (cst == CUBLAS_STATUS_SUCCESS)
            cst = lt->heuristic(lt->handle, fresh.op, fresh.la, fresh.lb, fresh.lc, fresh.lc, lt->pref, 16, cands, &cnt);
        if (cst == CUBLAS_STATUS_SUCCESS) {
            for (int i = 0; i < cnt; ++i)
                if (cands[i].state == CUBLAS_STATUS_SUCCESS && cands[i].workspace_size <= RT_LT_WORKSPACE_BYTES) { chosen = i; break; }
        }
        if (chosen < 0) {
            rt_w8a8_lt_entry_destroy(lt, &fresh);
            RT_W8A8_ERR("ERR_UNSUPPORTED", "no cuBLASLt INT8 heuristic for %dx%dx%d (status=%d)", M, N, K, cst);
            return -1;
        }
        fresh.algo = cands[chosen].algo; fresh.ws_size = cands[chosen].workspace_size;
        if (oldest->used) rt_w8a8_lt_entry_destroy(lt, oldest);
        *oldest = fresh; hit = oldest;
    }
    hit->used = ++ws->lt_clock;
    const int32_t alpha = 1, beta = 0;
    void *cptr = (void *)(uintptr_t)sw->i32_buf;
    cublasStatus_t cst = lt->matmul(lt->handle, hit->op, &alpha,
                                    (const void *)(uintptr_t)wq->dev_ptr, hit->la,
                                    (const void *)(uintptr_t)xq->dev_ptr, hit->lb,
                                    &beta, cptr, hit->lc, cptr, hit->lc,
                                    &hit->algo, (void *)(uintptr_t)lt_sw->workspace, hit->ws_size, st->cu.stream);
    if (cst != CUBLAS_STATUS_SUCCESS) { RT_W8A8_ERR("ERR_CUDA", "cuBLASLt INT8 matmul failed: %d", cst); return -1; }
    st->cublas_calls++;
    CUdeviceptr pacc = sw->i32_buf, pxsc = xsc->dev_ptr, pwsc = wsc->dev_ptr;
    CUdeviceptr pres = res ? res->dev_ptr : 0, pout = out->dev_ptr;
    uint32_t uM = (uint32_t)M, uN = (uint32_t)N, out_f32 = pl->aux0;
    void *params[] = {&pacc, &pxsc, &pwsc, &pres, &pout, &uM, &uN, &out_f32};
    return rt_w8a8_launch(st, ws, RT_W8A8_FN_DEQUANT_I32, pl->aux1, 1u, 256u, params, errcode, errbuf, errsz);
}
#endif /* ALIEN_ML_HAVE_W4B_LEAVES */

static int rt_cuda_w8a8_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                     char *payload, size_t psz, char *errcode, char *errbuf, size_t errsz) {
    if (strncmp(verb, "W8A8_", 5) != 0) return 0;
    payload[0] = '\0';
    if (!rt_w8a8_supported(st)) {
        RT_W8A8_ERR("ERR_UNSUPPORTED", "W8A8 kernels require a real NVIDIA CUDA device with sm_80 or newer");
        return -1;
    }
#ifndef ALIEN_ML_HAVE_W4B_LEAVES
    (void)toks; (void)ntoks; (void)psz;
    RT_W8A8_ERR("ERR_NO_CUDA", "w8a8 requires -DALIEN_ML_HAVE_W4B_LEAVES");
    return -1;
#else
    char **a = toks + 3;
    int nargs = ntoks - 3;
    static const struct { const char *name; uint8_t op, lo, hi, nsl, opt, ni, fkind, pin; } tab[] = {
        {"W8A8_PREPARE", 0, 0, 1, 0, 0, 0, 0, 0},
        {"W8A8_QUANT_WEIGHT_PC", 1, 6, 6, 4, 2, 2, 0, 1},
        {"W8A8_CALIB_ABSMAX", 2, 4, 4, 2, 0, 2, 0, 0},
        {"W8A8_SMOOTH_FOLD_NORM", 3, 9, 9, 6, 49, 2, 1, 0},
        {"W8A8_RMSNORM_QUANT_TOKEN", 4, 9, 9, 6, 14, 2, 2, 1},
        {"W8A8_SILU_MUL_QUANT_TOKEN", 5, 6, 6, 4, 2, 2, 0, 1},
        {"W8A8_QUANT_TOKEN", 6, 6, 6, 4, 2, 2, 0, 1},
        {"W8A8_GEMM_S8_DEQUANT_BF16", 7, 9, 10, 6, 16, 3, 0, 1},
    };
    int ti = -1;
    for (int i = 0; i < (int)(sizeof(tab) / sizeof(tab[0])); ++i)
        if (strcmp(verb, tab[i].name) == 0) { ti = i; break; }
    if (ti < 0) { RT_W8A8_ERR("ERR_PARSE", "unknown W8A8 verb"); return -1; }
    if (nargs < tab[ti].lo || nargs > tab[ti].hi) {
        RT_W8A8_ERR("ERR_PARSE", "%s expects %d args", verb, (int)tab[ti].lo);
        return -1;
    }
    W4bW8Req req = {0};
    W4bW8Plan pl = {0};
    RtSlot *sl[6] = {0};
    uint64_t hs[6] = {0};
    CUdeviceptr dp[6] = {0};
    req.op = tab[ti].op;
    req.sms = (uint32_t)rt_pa_query_sms(st);
    req.flags = st->cu.cuMemsetD32Async ? 1u : 0u;
    if (tab[ti].op == 0) {
        uint64_t max_mn = RT_W8A8_DEFAULT_SCRATCH_ELEMS;
        if (nargs == 1 && !rt_parse_u64(a[0], &max_mn)) {
            RT_W8A8_ERR("ERR_PARSE", "W8A8_PREPARE expects optional [max_mn]");
            return -1;
        }
        req.p[0] = (int64_t)max_mn;
    } else {
        for (int i = 0; i < tab[ti].nsl; ++i) {
            if (!rt_w8a8_slot(st, a[i], ((tab[ti].opt >> i) & 1u) != 0u, &sl[i], &hs[i])) {
                RT_W8A8_ERR("ERR_INVALID_ARG", "%s: invalid slot handle", verb);
                return -1;
            }
            if (sl[i]) {
                dp[i] = sl[i]->dev_ptr;
                req.slots[i] = (W4bW8Slot){ 1u, (uint32_t)sl[i]->dtype, (uint32_t)rt_dtype_size(sl[i]->dtype), 0u,
                                            sl[i]->numel, (uint64_t)sl[i]->dev_ptr, (uint64_t)(uintptr_t)sl[i] };
            }
        }
        int ni = tab[ti].ni + ((tab[ti].op == 7 && nargs == 10) ? 1 : 0);
        for (int i = 0; i < ni; ++i) {
            int iv = 0;
            if (!rt_parse_int(a[tab[ti].nsl + i], &iv)) {
                RT_W8A8_ERR("ERR_INVALID_ARG", "%s: invalid integer arg", verb);
                return -1;
            }
            req.p[i] = (int64_t)iv;
        }
    }
    float farg = 0.0f;
    if (tab[ti].fkind != 0) {
        char *end = NULL;
        double dv = strtod(a[tab[ti].nsl + tab[ti].ni], &end);
        bool bad = (!end || *end || !isfinite(dv) || dv < 0.0 || (tab[ti].fkind == 1 && dv > 1.0));
        if (bad) { RT_W8A8_ERR("ERR_INVALID_ARG", "%s: invalid float arg", verb); return -1; }
        farg = (float)dv;
    }
    int64_t rc = w4b_w8a8_plan_op((const uint8_t *)&req, (int64_t)sizeof(req), (uint8_t *)&pl, (int64_t)sizeof(pl));
    if (rc < 0) {
        static const char *const em[6] = {
            "ok", "invalid args", "dtype, size, or alignment mismatch",
            "invalid output aliasing", "cuBLASLt mode requires K%4==0, N%4==0, 256B aligned slots", "grid/size overflow"
        };
        int64_t idx = -rc;
        RT_W8A8_ERR("ERR_INVALID_ARG", "%s: %s", verb, (idx >= 1 && idx <= 5) ? em[idx] : "invalid args");
        return -1;
    }
    if (tab[ti].pin && !rt_cuda_flash_capture_slots(st, hs, tab[ti].nsl, errcode, errbuf, errsz)) return -1;
    RtW8A8State *ws = rt_w8a8_ensure(st, errcode, errbuf, errsz);
    if (!ws) return -1;
    if (tab[ti].op == 0) {
        if (!rt_w8a8_stream_ws(st, ws, (size_t)pl.ws_bytes, (size_t)RT_W8A8_SEM_ELEMS * 4u, errcode, errbuf, errsz)) return -1;
        snprintf(payload, psz, "ready");
        return 1;
    }
    uint32_t u0 = (uint32_t)req.p[0], u1 = (uint32_t)req.p[1], u2 = (uint32_t)req.p[2], a0 = pl.aux0, a1 = pl.aux1;
    switch (tab[ti].op) {
        case 1: { void *p[] = {&dp[0], &dp[1], &dp[2], &dp[3], &u0, &u1, &a0}; return rt_w8a8_launch(st, ws, (int)pl.fn_id, pl.gx, pl.gy, pl.bx, p, errcode, errbuf, errsz); }
        case 2: { void *p[] = {&dp[0], &dp[1], &u0, &u1}; return rt_w8a8_launch(st, ws, (int)pl.fn_id, pl.gx, pl.gy, pl.bx, p, errcode, errbuf, errsz); }
        case 3: { void *p[] = {&dp[0], &dp[1], &dp[2], &dp[3], &dp[4], &dp[5], &u0, &u1, &farg, &a0, &a1}; return rt_w8a8_launch(st, ws, (int)pl.fn_id, pl.gx, pl.gy, pl.bx, p, errcode, errbuf, errsz); }
        case 4: { void *p[] = {&dp[0], &dp[1], &dp[2], &dp[3], &dp[4], &dp[5], &u0, &u1, &farg, &a0}; return rt_w8a8_launch(st, ws, (int)pl.fn_id, pl.gx, pl.gy, pl.bx, p, errcode, errbuf, errsz); }
        case 5: case 6: { void *p[] = {&dp[0], &dp[1], &dp[2], &dp[3], &u0, &u1}; return rt_w8a8_launch(st, ws, (int)pl.fn_id, pl.gx, pl.gy, pl.bx, p, errcode, errbuf, errsz); }
        default: {
            if (pl.path == 2u)
                return rt_w8a8_gemm_cublaslt(st, ws, sl[0], sl[1], sl[2], sl[3], sl[4], sl[5],
                                             (int)req.p[0], (int)req.p[1], (int)req.p[2], &pl, errcode, errbuf, errsz);
            if (pl.path == 1u) {
                CUdeviceptr pws = 0, psem = 0;
                uint32_t sp = pl.gy;
                if (sp > 1u) {
                    RtW8A8StreamWs *sw = rt_w8a8_stream_ws(st, ws, (size_t)pl.ws_bytes, (size_t)pl.sem_bytes, errcode, errbuf, errsz);
                    if (!sw) return -1;
                    pws = sw->i32_buf; psem = sw->sem_buf;
                    CUresult mr = st->cu.cuMemsetD32Async(psem, 0u, (size_t)pl.gx, st->cu.stream);
                    if (mr != CUDA_SUCCESS) { RT_W8A8_ERR("ERR_CUDA", "W8A8 sem memset failed: %d", mr); return -1; }
                }
                void *p[] = {&dp[0], &dp[1], &dp[2], &dp[3], &dp[4], &dp[5], &pws, &psem, &u0, &u1, &u2, &a0, &sp};
                return rt_w8a8_launch(st, ws, (int)pl.fn_id, pl.gx, sp, pl.bx, p, errcode, errbuf, errsz);
            }
            if (pl.fn_id == RT_W8A8_FN_GEMV_M1) {
                void *p[] = {&dp[0], &dp[1], &dp[2], &dp[3], &dp[4], &dp[5], &u1, &u2, &a0};
                return rt_w8a8_launch(st, ws, (int)pl.fn_id, pl.gx, pl.gy, pl.bx, p, errcode, errbuf, errsz);
            }
            void *p[] = {&dp[0], &dp[1], &dp[2], &dp[3], &dp[4], &dp[5], &u0, &u1, &u2, &a0};
            return rt_w8a8_launch(st, ws, (int)pl.fn_id, pl.gx, pl.gy, pl.bx, p, errcode, errbuf, errsz);
        }
    }
#endif
}

#endif /* ALIEN_ML_RT_CUDA_W8A8_H */
