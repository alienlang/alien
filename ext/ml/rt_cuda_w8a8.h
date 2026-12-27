#ifndef ALIEN_ML_RT_CUDA_W8A8_H
#define ALIEN_ML_RT_CUDA_W8A8_H

/* Native W8A8 SmoothQuant INT8 Tensor Core engine (sm_80+).
 * The verb table, validation, alignment/overlap/alias guards, split-K heuristics, 6-way hybrid
 * Tensor Core / cuBLASLt GEMM planning and kernel parameters live in freestanding Typed Alien-S leaves:
 * ext/ml/kernels/rt_w8a8_leaves.aln. */

#if defined(ALIEN_ML_HAVE_GENERATED_PTX) && !defined(ALIEN_ML_HAVE_W4B_LEAVES)
#error "ext/ml/rt_cuda_w8a8.h requires -DALIEN_ML_HAVE_W4B_LEAVES + rt_w8a8_leaves.o on PTX builds"
#endif

#include <stddef.h>
#include "rt_cuda_mamba2.h" /* RtCuVerb, RtCuStep, rt_cu_verb_* */

#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cuda_w8a8_ptx.h"
#endif

enum { RT_W8A8_FN_COUNT = 12 };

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

extern int64_t w4b_w8a8_verb(const uint8_t *verb, int64_t verb_len);
extern int64_t w4b_w8a8_run(const uint8_t *req, int64_t req_len, uint8_t *q, int64_t q_len);

/* The launch that w4b_w8a8_run queues for a verb, and its plan. */
typedef struct { RtCuStep step; W4bW8Plan plan; } RtW8A8Queue;
_Static_assert(sizeof(RtW8A8Queue) == 112 && offsetof(RtW8A8Queue, plan) == 48, "RtW8A8Queue must match w4b_w8a8_run");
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
    const CUresult r = st->cu.cuModuleLoadDataEx(&ws->mod, RT_W8A8_PTX, 0, NULL, NULL);
    if (!rt_cu_module_fns(st, r, &ws->mod, RT_W8A8_FN_NAMES, RT_W8A8_FN_COUNT, ws->fn, "W8A8 PTX module load failed: %d",
                          "W8A8 kernel resolve '%s' failed: %d", errcode, errbuf, errsz)) { free(ws); return NULL; }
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
/* Words of a verb: up to 6 tensors and 3 integers, then its float, two dtype flags, scratch, semaphores and splits. Until
 * the capture has recorded them, the handles of the tensors are in the last 6 words. A verb with 6 tensors and 3 integers
 * has no float. */
enum { RT_W8A8_W_SCRATCH = 3, RT_W8A8_W_SEMS = 4, RT_W8A8_W_SPLITS = 5, RT_W8A8_W_HANDLES = 9, RT_W8A8_WORDS = 6 + 3 + 6 };

/* Multiplies with cuBLASLt into the stream's scratch, for the queued launch that dequantizes it. w holds the parameter words
 * of W8A8_GEMM_S8_DEQUANT_BF16. */
static RT_NOINLINE int rt_w8a8_gemm_cublaslt(RtState *st, RtW8A8State *ws, size_t need, uint64_t *w, char *errcode, char *errbuf, size_t errsz) {
    const int M = (int)w[6], N = (int)w[7], K = (int)w[8];
    if (!st->cublaslt && !st->cu.is_capturing && !rt_cublaslt_init(st, errbuf, errsz)) { strcpy(errcode, "ERR_CUDA"); return -1; }
    struct RtCublasLt *lt = st->cublaslt;
    if (!lt) { RT_W8A8_ERR("ERR_CAPTURE", "cuBLASLt is cold; call W8A8_PREPARE before capture"); return -1; }
    if (!lt->handle) { RT_W8A8_ERR("ERR_CUDA", "cuBLASLt is not available"); return -1; } /* An earlier load failed. */
    RtLtStreamWs *lt_sw = rt_lt_stream_ws(st, errcode, errbuf, errsz);
    if (!lt_sw) return -1;
    RtW8A8StreamWs *sw = rt_w8a8_stream_ws(st, ws, need, 0u, errcode, errbuf, errsz);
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
                                    (const void *)(uintptr_t)w[1], hit->la,
                                    (const void *)(uintptr_t)w[0], hit->lb,
                                    &beta, cptr, hit->lc, cptr, hit->lc,
                                    &hit->algo, (void *)(uintptr_t)lt_sw->workspace, hit->ws_size, st->cu.stream);
    if (cst != CUBLAS_STATUS_SUCCESS) { RT_W8A8_ERR("ERR_CUDA", "cuBLASLt INT8 matmul failed: %d", cst); return -1; }
    st->cublas_calls++;
    w[9 + RT_W8A8_W_SCRATCH] = (uint64_t)sw->i32_buf;
    return 1;
}

/* Parses the arguments of a verb in their order: tensors, integers, then a float in the range named by kind or the optional
 * mode. Fills the request of the planner and the words. Returns NULL, or what is wrong. */
static inline const char *rt_w8a8_args(RtState *st, RtCuVerb v, char **a, int nargs, W4bW8Req *req, uint64_t *w) {
    const int ns = v.ns, x = ns + v.ni;
    for (int i = 0; i < ns; ++i) {
        const RtSlot *s;
        if (!rt_cu_verb_slot(st, a[i], v.opt, i, RT_CU_ON_DEV | RT_CU_HAS_PTR, &s, &w[i])) return ": invalid slot handle";
        req->slots[i] = !s ? (W4bW8Slot){0}
                           : (W4bW8Slot){1u, (uint32_t)s->dtype, (uint32_t)rt_dtype_size(s->dtype), 0u, s->numel,
                                         (uint64_t)s->dev_ptr, (uint64_t)(uintptr_t)s};
        w[RT_W8A8_W_HANDLES + i] = w[i];
        w[i] = req->slots[i].dev_ptr;
    }
    int mode = 0; /* only the planner reads it */
    if (!rt_cu_verb_req_ints(a + ns, v.ni, req->p, w + ns) || (nargs > v.nargs && !rt_parse_int(a[x], &mode))) return ": invalid integer arg";
    req->p[3] = mode;
    if (v.kind & 15u) {
        char *end = NULL;
        double d = strtod(a[x], &end);
        if (!end || *end || !isfinite(d) || d < 0.0 || ((v.kind & 15u) == 1u && d > 1.0)) return ": invalid float arg";
        const float f = (float)d;
        memcpy(&w[x], &f, sizeof(f));
    }
    return NULL;
}

/* Reports a refused request. */
static int rt_w8a8_refuse(const char *verb, const char *why, char *errcode, char *errbuf, size_t errsz) {
    strcpy(errcode, "ERR_INVALID_ARG");
    rt_cu_verb_text(errbuf, errsz, verb, why);
    return -1;
}

/* Loads the module and the workspace of this stream for max_mn products. */
static RT_NOINLINE int rt_w8a8_prepare(RtState *st, char **toks, int nargs, char *payload, size_t psz, char *errcode, char *errbuf, size_t errsz) {
    uint64_t max_mn = RT_W8A8_DEFAULT_SCRATCH_ELEMS;
    W4bW8Req req = {.sms = (uint32_t)rt_pa_query_sms(st)};
    RtW8A8Queue q;
    if (nargs == 1 && !rt_parse_u64(toks[3], &max_mn)) { RT_W8A8_ERR("ERR_PARSE", "W8A8_PREPARE expects optional [max_mn]"); return -1; }
    req.p[0] = (int64_t)max_mn;
    if (w4b_w8a8_run((const uint8_t *)&req, (int64_t)sizeof(req), (uint8_t *)&q, (int64_t)sizeof(q)) != 0)
        return rt_w8a8_refuse(toks[2], ": invalid args", errcode, errbuf, errsz);
    RtW8A8State *ws = rt_w8a8_ensure(st, errcode, errbuf, errsz);
    if (!ws || !rt_w8a8_stream_ws(st, ws, (size_t)q.plan.ws_bytes, (size_t)RT_W8A8_SEM_ELEMS * 4u, errcode, errbuf, errsz)) return -1;
    const size_t n = psz < 6 ? psz : 6; /* as snprintf, which takes a quarter of a warm request */
    if (n) { memcpy(payload, "ready", n); payload[n - 1] = '\0'; }
    return 1;
}

/* Plans one verb, then submits the launch that the leaf queued. */
static RT_NOINLINE int rt_w8a8_exec(RtState *st, int64_t word, char **toks, int nargs, char *errcode, char *errbuf, size_t errsz) {
    const RtCuVerb v = rt_cu_verb(word);
    static const char *const k_plan[5] = {
        ": invalid args", ": dtype, size, or alignment mismatch", ": invalid output aliasing",
        ": cuBLASLt mode requires K%4==0, N%4==0, 256B aligned slots", ": grid/size overflow"
    };
    const int x = v.ns + v.ni;
    RtW8A8Queue q;
    uint64_t w[RT_W8A8_WORDS];
    const uint32_t sms = (uint32_t)rt_pa_query_sms(st);
    const char *why;
    {
        W4bW8Req req[rt_cu_verb_one(v)];
        req->op = v.op; req->sms = sms; req->flags = st->cu.cuMemsetD32Async ? 1u : 0u;
        why = rt_w8a8_args(st, v, toks + 3, nargs, req, w);
        if (!why) {
            memset(&q.plan, 0, sizeof(q.plan));
            const int64_t rc = w4b_w8a8_run((const uint8_t *)req, (int64_t)sizeof(req), (uint8_t *)&q, (int64_t)sizeof(q));
            if (rc != 0) why = k_plan[rc < 0 && rc >= -5 ? -1 - rc : 0];
        }
    }
    if (why) return rt_w8a8_refuse(toks[2], why, errcode, errbuf, errsz);
    if ((v.kind & 16u) && !rt_cuda_flash_capture_slots(st, &w[RT_W8A8_W_HANDLES], v.ns, errcode, errbuf, errsz)) return -1;
    RtW8A8State *ws = rt_w8a8_ensure(st, errcode, errbuf, errsz);
    if (!ws) return -1;
    w[x + 1] = q.plan.aux0; w[x + 2] = q.plan.aux1; w[x + RT_W8A8_W_SPLITS] = q.plan.gy;
    w[x + RT_W8A8_W_SCRATCH] = w[x + RT_W8A8_W_SEMS] = 0;
    if (q.plan.path == 2u && rt_w8a8_gemm_cublaslt(st, ws, (size_t)q.plan.ws_bytes, w, errcode, errbuf, errsz) < 0) return -1;
    if (q.plan.path == 1u && q.plan.gy > 1u) {
        RtW8A8StreamWs *sw = rt_w8a8_stream_ws(st, ws, (size_t)q.plan.ws_bytes, (size_t)q.plan.sem_bytes, errcode, errbuf, errsz);
        if (!sw) return -1;
        w[x + RT_W8A8_W_SCRATCH] = (uint64_t)sw->i32_buf; w[x + RT_W8A8_W_SEMS] = (uint64_t)sw->sem_buf;
        CUresult mr = st->cu.cuMemsetD32Async(sw->sem_buf, 0u, (size_t)q.plan.gx, st->cu.stream);
        if (mr != CUDA_SUCCESS) { RT_W8A8_ERR("ERR_CUDA", "W8A8 sem memset failed: %d", mr); return -1; }
    }
    CUresult r = rt_cu_verb_launch(st, ws->fn, w, &q.step);
    if (r != CUDA_SUCCESS) { RT_W8A8_ERR("ERR_CUDA", "W8A8 kernel '%s' launch failed: %d", RT_W8A8_FN_NAMES[q.step.fn], r); return -1; }
    return 1;
}
#endif /* ALIEN_ML_HAVE_W4B_LEAVES */

/* Runs a W8A8_* request. */
static RT_NOINLINE int rt_w8a8_request(RtState *st, const char *verb, char **toks, int ntoks,
                                       char *payload, size_t psz, char *errcode, char *errbuf, size_t errsz) {
    payload[0] = '\0';
    if (!rt_w8a8_supported(st)) {
        RT_W8A8_ERR("ERR_UNSUPPORTED", "W8A8 kernels require a real NVIDIA CUDA device with sm_80 or newer");
        return -1;
    }
#ifndef ALIEN_ML_HAVE_W4B_LEAVES
    (void)verb; (void)toks; (void)ntoks; (void)psz;
    RT_W8A8_ERR("ERR_NO_CUDA", "w8a8 requires -DALIEN_ML_HAVE_W4B_LEAVES");
    return -1;
#else
    const int nargs = ntoks - 3;
    const int64_t word = w4b_w8a8_verb((const uint8_t *)verb, (int64_t)strlen(verb));
    const RtCuVerb v = rt_cu_verb(word);
    if (word < 0) { RT_W8A8_ERR("ERR_PARSE", "unknown W8A8 verb"); return -1; }
    if (nargs < v.nargs || nargs > v.nargs + v.extra) { RT_W8A8_ERR("ERR_PARSE", "%s expects %d args", verb, (int)v.nargs); return -1; }
    if (v.op == 0) return rt_w8a8_prepare(st, toks, nargs, payload, psz, errcode, errbuf, errsz);
    return rt_w8a8_exec(st, word, toks, nargs, errcode, errbuf, errsz);
#endif
}

static int rt_cuda_w8a8_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                     char *payload, size_t psz, char *errcode, char *errbuf, size_t errsz) {
    if (verb[0] != 'W' || verb[1] != '8' || verb[2] != 'A' || verb[3] != '8' || verb[4] != '_') return 0;
    return rt_w8a8_request(st, verb, toks, ntoks, payload, psz, errcode, errbuf, errsz);
}

#endif /* ALIEN_ML_RT_CUDA_W8A8_H */
