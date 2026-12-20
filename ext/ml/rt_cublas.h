#ifndef ALIEN_ML_RT_CUBLAS_H
#define ALIEN_ML_RT_CUBLAS_H

#include "rt_common.h"

static bool rt_cublaslt_init(RtState *st, char *errbuf, size_t errsz);
static void rt_lt_warm_graph_workspace(RtState *st);
static CUdeviceptr rt_cublaslt_classic_graph_workspace(RtState *st);
static void rt_cgraph_mark_failed(RtState *st);
static int rt_cublaslt_gemm(RtState *st, const RtSlot *a, const RtSlot *b, RtSlot *c,
                           int m, int n, int k, bool ta, bool tb, int lda, int ldb, int ldc,
                           char *errbuf, size_t errsz);
static void rt_sk_f32_preinit(RtState *st);
static int rt_sk_gemm_f32(RtState *st, CUdeviceptr a, CUdeviceptr b, CUdeviceptr c, int M, int N, int K, bool tb,
                          int lda, int ldb, int ldc, float alpha, float beta, bool defer_m2_8_nt,
                          char *errcode, char *errbuf, size_t errsz);

/* CR11-W8: ALIEN_ML_GEMM_FP32_REDUCTION=1 keeps every bf16 / f16 split-K partial sum in FP32 (cuBLASLt
 * COMPUTE_TYPE reductions, classic cuBLAS without reduced-precision reductions). The default lets both
 * libraries reduce split-K partials in the 16-bit output type, as PyTorch's default cuBLAS settings do. */
static bool rt_gemm_fp32_reduction(void) {
    const char *e = getenv("ALIEN_ML_GEMM_FP32_REDUCTION");
    return e && strcmp(e, "1") == 0;
}

static bool rt_cublas_load_sym(void *h, const char *name, void *dst) {
    void *sym = dlsym(h, name);
    if (!sym) return false;
    memcpy(dst, &sym, sizeof(sym));
    return true;
}

/* Returns the eager workspace needed to restore the handle after recording a graph node. */
static CUdeviceptr rt_cublas_stream_workspace(const CublasApi *cb, CUstream stream) {
    for (int i = 0; i < cb->n_ws; ++i) {
        if (cb->ws[i].stream == stream) return cb->ws[i].ptr;
    }
    return 0;
}

/* (Re)attaches stream's persistent 32 MiB workspace (allocating it on first use, outside
 * capture): cublasSetStream resets cuBLAS to its default pool, which allocates lazily, so this
 * runs at handle creation and after every stream switch. If no workspace can be attached the
 * handle keeps cuBLAS's default pool for that stream. */
static void rt_cublas_attach_workspace(RtState *st, CUstream stream) {
    CublasApi *cb = &st->cublas;
    if (!cb->handle || !cb->cublasSetWorkspace_v2) return;
    CUdeviceptr ws = rt_cublas_stream_workspace(cb, stream);
    if (!ws) {
        if (cb->n_ws >= RT_CUBLAS_MAX_WORKSPACES || st->cu.is_capturing || !st->cu.cuMemAlloc_v2) return;
        if (st->cu.cuMemAlloc_v2(&ws, RT_CUBLAS_WORKSPACE_BYTES) != CUDA_SUCCESS) return;
        cb->ws[cb->n_ws].stream = stream;
        cb->ws[cb->n_ws].ptr = ws;
        cb->n_ws++;
    }
    (void)cb->cublasSetWorkspace_v2(cb->handle, (void *)(uintptr_t)ws, RT_CUBLAS_WORKSPACE_BYTES);
}

/* Binds the cuBLAS handle to stream and restores that stream's persistent workspace. */
static cublasStatus_t rt_cublas_set_stream(RtState *st, CUstream stream) {
    cublasStatus_t s = st->cublas.cublasSetStream_v2(st->cublas.handle, stream);
    if (s == CUBLAS_STATUS_SUCCESS) rt_cublas_attach_workspace(st, stream);
    return s;
}

/* Explicit .13 libraries require a CUDA 13+ driver API (version >= 13000). */
static bool rt_cublas_driver_supports_v13(RtState *st) {
    if (!st || !st->cu.dl_handle) return false;
    CUresult (*cu_driver_get_version)(int *) = NULL;
    if (!rt_cublas_load_sym(st->cu.dl_handle, "cuDriverGetVersion", &cu_driver_get_version)) {
        return false;
    }
    int version = 0;
    return cu_driver_get_version(&version) == CUDA_SUCCESS && version >= 13000;
}

static void rt_cublas_close_library(CublasApi *cb) {
    if (!cb) return;
    if (cb->handle && cb->cublasDestroy_v2) {
        (void)cb->cublasDestroy_v2(cb->handle);
        cb->handle = NULL;
    }
    if (cb->dl_handle) {
        dlclose(cb->dl_handle);
        cb->dl_handle = NULL;
    }
    cb->loaded = false;
}

/* Open and fully configure one cuBLAS library candidate (symbols, handle,
 * stream, and pedantic FP32 math mode); clean up completely on failure. */
static bool rt_cublas_open_library(RtState *st, const char *lib_name, CublasApi *out) {
    memset(out, 0, sizeof(*out));
    void *h = dlopen(lib_name, RTLD_NOW | RTLD_LOCAL);
    if (!h) return false;

    CublasApi cb;
    memset(&cb, 0, sizeof(cb));
    cb.dl_handle = h;

    bool ok = true;
    ok = ok && rt_cublas_load_sym(h, "cublasCreate_v2", &cb.cublasCreate_v2);
    ok = ok && rt_cublas_load_sym(h, "cublasDestroy_v2", &cb.cublasDestroy_v2);
    ok = ok && rt_cublas_load_sym(h, "cublasSetStream_v2", &cb.cublasSetStream_v2);
    ok = ok && rt_cublas_load_sym(h, "cublasSgemm_v2", &cb.cublasSgemm_v2);
    ok = ok && rt_cublas_load_sym(h, "cublasDgemm_v2", &cb.cublasDgemm_v2);
    ok = ok && rt_cublas_load_sym(h, "cublasSgemmStridedBatched", &cb.cublasSgemmStridedBatched);
    ok = ok && rt_cublas_load_sym(h, "cublasDgemmStridedBatched", &cb.cublasDgemmStridedBatched);
    /* Only enable the fast path when we can request pedantic IEEE FP32 math. */
    ok = ok && rt_cublas_load_sym(h, "cublasSetMathMode", &cb.cublasSetMathMode);
    if (!ok) {
        rt_cublas_close_library(&cb);
        return false;
    }

    if (cb.cublasCreate_v2(&cb.handle) != CUBLAS_STATUS_SUCCESS || !cb.handle) {
        rt_cublas_close_library(&cb);
        return false;
    }

    if (cb.cublasSetStream_v2(cb.handle, st->cu.stream) != CUBLAS_STATUS_SUCCESS) {
        rt_cublas_close_library(&cb);
        return false;
    }

    if (cb.cublasSetMathMode(cb.handle, CUBLAS_PEDANTIC_MATH) != CUBLAS_STATUS_SUCCESS) {
        rt_cublas_close_library(&cb);
        return false;
    }

    /* Optional: Tensor Core mixed-precision GEMM / StridedBatched GEMM */
    (void)rt_cublas_load_sym(h, "cublasGemmEx", &cb.cublasGemmEx);
    (void)rt_cublas_load_sym(h, "cublasGemmStridedBatchedEx", &cb.cublasGemmStridedBatchedEx);

    /* Persistent 32 MiB VRAM workspace (cublasSetWorkspace_v2, cuBLAS >= 11) attached at handle
     * creation: with the default pool cuBLAS may allocate workspace lazily on the first GEMM of
     * a shape, which inside CUDA Graph capture is an illegal/unsafe allocation. Optional: older
     * libraries (or a failed allocation) keep the default behaviour. */
    (void)rt_cublas_load_sym(h, "cublasSetWorkspace_v2", &cb.cublasSetWorkspace_v2);

    cb.loaded = true;
    *out = cb;
    return true;
}

static bool rt_cublas_init(RtState *st) {
    if (!st) return false;
    memset(&st->cublas, 0, sizeof(st->cublas));

    const char *no_cublas = getenv("ALIEN_ML_NO_CUBLAS");
    if (no_cublas && strcmp(no_cublas, "1") == 0) {
        return false;
    }
    if (!st->is_cuda || !st->cu.loaded) {
        return false;
    }

    const char *allow_mock = getenv("ALIEN_ML_ALLOW_MOCK");
    const char *mock_cublas = getenv("ALIEN_ML_CUBLAS_LIB");
    const char *mock_cuda = getenv("ALIEN_ML_CUDA_LIB");
    bool is_mock_mode = (allow_mock && strcmp(allow_mock, "1") == 0);
    bool mock_cublas_active = is_mock_mode && mock_cublas && mock_cublas[0] != '\0';

    CublasApi cb;
    memset(&cb, 0, sizeof(cb));
    bool loaded = false;

    if (mock_cublas_active) {
        fprintf(stderr, "[alien-ml-rt] WARNING: loading test mock cuBLAS lib: %s\n", mock_cublas);
        loaded = rt_cublas_open_library(st, mock_cublas, &cb);
    } else if (st->cu.is_mock || (is_mock_mode && mock_cuda && mock_cuda[0] != '\0')) {
        /* Mock CUDA active without explicit mock cuBLAS: do not bind system libcublas to mock stream */
        return false;
    } else {
        static const char *const CANDIDATES[] = {
            "libcublas.so.13",
            "libcublas.so.12",
            "libcublas.so.11",
            "libcublas.so"
        };
        size_t first = rt_cublas_driver_supports_v13(st) ? 0 : 1;
        for (size_t i = first; i < sizeof(CANDIDATES) / sizeof(CANDIDATES[0]); ++i) {
            if (rt_cublas_open_library(st, CANDIDATES[i], &cb)) {
                loaded = true;
                break;
            }
        }
    }

    if (!loaded) {
        return false;
    }

    st->cublas = cb;
    rt_cublas_attach_workspace(st, st->cu.stream);
    /* Resolve optional Lt and skinny-M F32 module once, before capture is possible.
     * Pre-loading skinny-M F32 outside capture ensures eager and captured graphs use the
     * exact same kernel even when the first FP32 GEMM occurs inside CUDA Graph capture. */
    if (!mock_cublas_active && !st->cu.is_mock) {
        if (!st->cublaslt) {
            char err[256];
            (void)rt_cublaslt_init(st, err, sizeof(err));
            rt_lt_warm_graph_workspace(st);
        }
        rt_sk_f32_preinit(st);
    }
    return true;
}

/* Process-lifetime deferred owner for handles abandoned while a CUDA Graph capture exit was
 * unconfirmed (is_capturing || capture_stuck): cuBLAS/cuBLASLt handles (cublasDestroy_v2
 * implicitly calls cudaDeviceSynchronize) and NCCL communicators when ncclCommAbort is
 * unavailable. The first 256 handles live in a zero-allocation static inline buffer; additional
 * handles spill into a growable heap array rooted at process lifetime (0 Valgrind/LSan lost
 * bytes). On host OOM during overflow growth, the drop counter is incremented and false is
 * returned (CUDA driver context teardown at process exit remains the fallback owner). */
#define RT_CUBLAS_STUCK_INLINE_CAP 256u
static pthread_mutex_t g_cublas_stuck_mu = PTHREAD_MUTEX_INITIALIZER;
static void *volatile g_cublas_stuck_inline[RT_CUBLAS_STUCK_INLINE_CAP];
static size_t g_cublas_stuck_inline_len = 0;
static void *volatile *volatile g_cublas_stuck_heap = NULL;
static size_t g_cublas_stuck_heap_len = 0;
static size_t g_cublas_stuck_heap_cap = 0;
static size_t g_cublas_stuck_dropped = 0;
#if !defined(_WIN32)
static pthread_mutex_t g_cublas_dso_pin_mu = PTHREAD_MUTEX_INITIALIZER;
static int g_cublas_stuck_dso_pinned = 0;

/* Pins our DSO in process memory once (without holding g_cublas_stuck_mu across dladdr/dlopen)
 * so a subsequent dlclose() cannot unmap g_cublas_stuck_inline / g_cublas_stuck_heap and there is
 * zero lock-order inversion with the dynamic loader lock. */
static void rt_cublas_pin_self_dso_once(void) {
    if (__atomic_load_n(&g_cublas_stuck_dso_pinned, __ATOMIC_ACQUIRE) != 0) return;
    pthread_mutex_lock(&g_cublas_dso_pin_mu);
    if (__atomic_load_n(&g_cublas_stuck_dso_pinned, __ATOMIC_RELAXED) == 0) {
        void (*fn)(void) = rt_cublas_pin_self_dso_once;
        void *addr = NULL;
        memcpy(&addr, &fn, sizeof(addr));
        Dl_info dli;
        memset(&dli, 0, sizeof(dli));
        if (dladdr(addr, &dli) != 0 &&
            dli.dli_fname != NULL && dli.dli_fname[0] != '\0' && dli.dli_fbase != NULL) {
            void *pin = dlopen(dli.dli_fname, RTLD_LAZY | RTLD_NOLOAD | RTLD_NODELETE);
            if (pin) dlclose(pin);
            (void)dlerror();
        }
        __atomic_store_n(&g_cublas_stuck_dso_pinned, 1, __ATOMIC_RELEASE);
    }
    pthread_mutex_unlock(&g_cublas_dso_pin_mu);
}
#endif

#define RT_HAVE_CUBLAS_DEFER_STUCK_HANDLE 1
static bool rt_cublas_defer_stuck_handle(void *h) {
    if (!h) return true;
#if !defined(_WIN32)
    rt_cublas_pin_self_dso_once();
#endif
    bool ok = true;
    pthread_mutex_lock(&g_cublas_stuck_mu);
    if (g_cublas_stuck_inline_len < RT_CUBLAS_STUCK_INLINE_CAP) {
        g_cublas_stuck_inline[g_cublas_stuck_inline_len++] = h;
    } else {
        if (g_cublas_stuck_heap_len >= g_cublas_stuck_heap_cap) {
            size_t new_cap = g_cublas_stuck_heap_cap ? g_cublas_stuck_heap_cap * 2u : 256u;
            void *volatile *cur = g_cublas_stuck_heap;
            void *volatile *grown = NULL;
            if (new_cap > g_cublas_stuck_heap_cap && new_cap <= SIZE_MAX / sizeof(void *)) {
                grown = (void *volatile *)realloc((void *)(uintptr_t)cur, new_cap * sizeof(void *));
            }
            if (!grown) {
                g_cublas_stuck_dropped++;
                ok = false;
            } else {
                g_cublas_stuck_heap = grown;
                g_cublas_stuck_heap_cap = new_cap;
            }
        }
        if (ok) {
            void *volatile *heap = g_cublas_stuck_heap;
            heap[g_cublas_stuck_heap_len++] = h;
        }
    }
    pthread_mutex_unlock(&g_cublas_stuck_mu);
    return ok;
}

static inline size_t rt_cublas_stuck_handle_count(void) {
    pthread_mutex_lock(&g_cublas_stuck_mu);
    size_t n = g_cublas_stuck_inline_len + g_cublas_stuck_heap_len;
    pthread_mutex_unlock(&g_cublas_stuck_mu);
    return n;
}

static inline void *rt_cublas_stuck_handle_at(size_t idx) {
    void *h = NULL;
    pthread_mutex_lock(&g_cublas_stuck_mu);
    if (idx < g_cublas_stuck_inline_len) {
        h = g_cublas_stuck_inline[idx];
    } else {
        size_t eidx = idx - g_cublas_stuck_inline_len;
        void *volatile *heap = g_cublas_stuck_heap;
        if (eidx < g_cublas_stuck_heap_len && heap) {
            h = heap[eidx];
        }
    }
    pthread_mutex_unlock(&g_cublas_stuck_mu);
    return h;
}

static inline size_t rt_cublas_stuck_handle_dropped(void) {
    pthread_mutex_lock(&g_cublas_stuck_mu);
    size_t n = g_cublas_stuck_dropped;
    pthread_mutex_unlock(&g_cublas_stuck_mu);
    return n;
}

static void rt_cublas_shutdown(RtState *st) {
    bool cap_blocked = st->cu.is_capturing || st->cu.capture_stuck;
    if (st->cublas.loaded && st->cublas.handle) {
        if (!cap_blocked && st->cublas.cublasDestroy_v2) {
            (void)st->cublas.cublasDestroy_v2(st->cublas.handle);
        } else if (cap_blocked) {
            (void)rt_cublas_defer_stuck_handle((void *)st->cublas.handle);
        }
        st->cublas.handle = NULL;
    }
    /* The workspace outlives the handle (destroy may still flush work that uses it); every CUDA
     * Graph that captured a cuBLAS GEMM was destroyed before this runs (rt_cuda_shutdown). */
    for (int i = 0; i < st->cublas.n_ws; ++i) {
        if (!cap_blocked && st->cublas.ws[i].ptr && st->cu.loaded && st->cu.cuMemFree_v2) {
            (void)st->cu.cuMemFree_v2(st->cublas.ws[i].ptr);
        }
        st->cublas.ws[i].ptr = 0;
    }
    st->cublas.n_ws = 0;
    if (st->cublas.dl_handle) {
        dlclose(st->cublas.dl_handle);
        st->cublas.dl_handle = NULL;
    }
    st->cublas.loaded = false;
}

static bool rt_cublas_zero_slot(RtState *st, RtSlot *C, size_t zero_bytes,
                                char *errbuf, size_t errsz) {
    if (zero_bytes > C->nbytes) zero_bytes = C->nbytes;
    if (zero_bytes == 0) return true;
    CUresult r = st->cu.cuMemsetD8Async(C->dev_ptr, 0, zero_bytes, st->cu.stream);
    if (r != CUDA_SUCCESS) {
        if (st->cu.is_capturing) rt_cgraph_mark_failed(st);
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "cuMemsetD8Async zeroing C failed: %d", r);
        return false;
    }
    return true;
}

/* CR11-W8: bf16 / f16 Tensor Core GEMMs run under CUBLAS_DEFAULT_MATH, so cuBLAS picks its split-K kernels the
 * way PyTorch's handle does (adding CUBLAS_MATH_DISALLOW_REDUCED_PRECISION_REDUCTION, 16, under
 * ALIEN_ML_GEMM_FP32_REDUCTION=1). The handle otherwise stays CUBLAS_PEDANTIC_MATH: strict IEEE FP32, no TF32.
 * True when the mode changed; a library that refuses it simply keeps pedantic math for the call. */
static bool rt_cublas_math16_enter(RtState *st) {
    cublasMath_t mode = rt_gemm_fp32_reduction() ? (cublasMath_t)16 : CUBLAS_DEFAULT_MATH;
    return st->cublas.cublasSetMathMode(st->cublas.handle, mode) == CUBLAS_STATUS_SUCCESS;
}

/* Restores CUBLAS_PEDANTIC_MATH after a 16-bit call (when entered) and passes its status through. A failed
 * restore would leave later FP32 GEMMs without the pedantic guarantee, so it poisons the session. */
static cublasStatus_t rt_cublas_math16_leave(RtState *st, bool entered, cublasStatus_t status) {
    if (!entered) return status;
    cublasStatus_t restored = st->cublas.cublasSetMathMode(st->cublas.handle, CUBLAS_PEDANTIC_MATH);
    if (restored == CUBLAS_STATUS_SUCCESS) return status;
    st->poisoned = true;
    return status == CUBLAS_STATUS_SUCCESS ? restored : status;
}

/* Enters CUBLAS_DEFAULT_MATH for FP32 Tensor-Core TF32 calls (restored to CUBLAS_PEDANTIC_MATH by
 * rt_cublas_math16_leave). */
static bool rt_cublas_math_tf32_enter(RtState *st) {
    return st->cublas.cublasSetMathMode(st->cublas.handle, CUBLAS_DEFAULT_MATH) == CUBLAS_STATUS_SUCCESS;
}

/* Launches a validated GEMM via classic cuBLAS, also used as the autotune baseline. */
static cublasStatus_t rt_cublas_classic_gemm(RtState *st, const RtSlot *a, const RtSlot *b, const RtSlot *c,
                                             int m, int n, int k, bool ta, bool tb, int lda, int ldb, int ldc) {
    if (!a || !b || !c || a->dtype != b->dtype || a->dtype != c->dtype)
        return (cublasStatus_t)7; /* CUBLAS_STATUS_INVALID_VALUE */
    /* Row-major C[M,N] = op(A) @ op(B) is column-major C[N,M] = op(B) @ op(A). */
    cublasOperation_t opb = tb ? CUBLAS_OP_T : CUBLAS_OP_N;
    cublasOperation_t opa = ta ? CUBLAS_OP_T : CUBLAS_OP_N;
    const void *ap = (const void *)(uintptr_t)a->dev_ptr, *bp = (const void *)(uintptr_t)b->dev_ptr;
    void *cp = (void *)(uintptr_t)c->dev_ptr;
    const float alpha = 1.0f, beta = 0.0f;
    if (a->dtype == DT_F32) {
        if (st->tf32 && st->cublas.cublasGemmEx && !st->cu.is_mock && rt_cublas_math_tf32_enter(st)) {
            cublasStatus_t status = st->cublas.cublasGemmEx(
                st->cublas.handle, opb, opa, n, m, k, &alpha, bp, CUDA_R_32F, ldb, ap, CUDA_R_32F, lda,
                &beta, cp, CUDA_R_32F, ldc, CUBLAS_COMPUTE_32F_FAST_TF32, CUBLAS_GEMM_DEFAULT_TENSOR_OP);
            return rt_cublas_math16_leave(st, true, status);
        }
        return st->cublas.cublasSgemm_v2(st->cublas.handle, opb, opa, n, m, k, &alpha, bp, ldb, ap, lda,
                                         &beta, cp, ldc);
    }
    if (a->dtype == DT_F64) {
        const double d_alpha = 1.0, d_beta = 0.0;
        return st->cublas.cublasDgemm_v2(st->cublas.handle, opb, opa, n, m, k, &d_alpha, bp, ldb, ap, lda,
                                         &d_beta, cp, ldc);
    }
    if (!st->cublas.cublasGemmEx) return (cublasStatus_t)15; /* CUBLAS_STATUS_NOT_SUPPORTED */
    cudaDataType_t dt = a->dtype == DT_F16 ? CUDA_R_16F : CUDA_R_16BF;
    bool entered = rt_cublas_math16_enter(st);
    cublasStatus_t status = st->cublas.cublasGemmEx(st->cublas.handle, opb, opa, n, m, k, &alpha, bp, dt, ldb, ap,
                                                    dt, lda, &beta, cp, dt, ldc, CUBLAS_COMPUTE_32F,
                                                    CUBLAS_GEMM_DEFAULT_TENSOR_OP);
    return rt_cublas_math16_leave(st, entered, status);
}

/* Classic-cuBLAS capture discipline shared by GEMM and BMM: inside a capture the handle records against a private
 * graph workspace (split-K or batched kernels may use one even on a cold shape), never the eager stream's pool that
 * a replay could overlap; eager calls bank graph workspaces for later captures. Returns false (graph marked failed)
 * when no private workspace is available; *graph_ws / *original are what rt_cublas_capture_ws_end restores. */
static bool rt_cublas_capture_ws_begin(RtState *st, CUdeviceptr *graph_ws, CUdeviceptr *original, const char *what,
                                       char *errbuf, size_t errsz) {
    CublasApi *cb = &st->cublas;
    *graph_ws = 0;
    *original = 0;
    if (st->cu.is_capturing && !st->cu.is_mock) {
        if (!cb->cublasSetWorkspace_v2) {
            rt_cgraph_mark_failed(st);
            if (errbuf && errsz > 0) snprintf(errbuf, errsz, "cuBLAS %s capture requires cublasSetWorkspace_v2", what);
            return false;
        }
        *graph_ws = rt_cublaslt_classic_graph_workspace(st);
        if (!*graph_ws) {
            rt_cgraph_mark_failed(st);
            if (errbuf && errsz > 0) snprintf(errbuf, errsz, "cuBLAS %s capture needs a private workspace; warm it first", what);
            return false;
        }
        *original = rt_cublas_stream_workspace(cb, st->cu.stream);
        if (cb->cublasSetWorkspace_v2(cb->handle, (void *)(uintptr_t)*graph_ws, RT_CUBLAS_WORKSPACE_BYTES) !=
            CUBLAS_STATUS_SUCCESS) {
            rt_cgraph_mark_failed(st);
            if (errbuf && errsz > 0) snprintf(errbuf, errsz, "cuBLAS %s could not bind its graph workspace", what);
            return false;
        }
    } else if (!st->cu.is_mock) {
        rt_lt_warm_graph_workspace(st);
    }
    return true;
}

/* Restores the stream workspace after a captured call (no-op outside capture); failure poisons the session. */
static bool rt_cublas_capture_ws_end(RtState *st, CUdeviceptr graph_ws, CUdeviceptr original, const char *what,
                                     char *errbuf, size_t errsz) {
    CublasApi *cb = &st->cublas;
    if (graph_ws && cb->cublasSetWorkspace_v2(cb->handle, (void *)(uintptr_t)original,
                                              RT_CUBLAS_WORKSPACE_BYTES) != CUBLAS_STATUS_SUCCESS) {
        st->poisoned = true;
        rt_cgraph_mark_failed(st);
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "cuBLAS %s could not restore stream workspace", what);
        return false;
    }
    return true;
}

static bool rt_cublas_gemm(RtState *st, RtSlot *A, RtSlot *B, RtSlot *C,
                           int64_t M, int64_t N, int64_t K, bool ta, bool tb,
                           char *errbuf, size_t errsz) {
    if (!st || !st->is_cuda || !st->cu.loaded || !st->cublas.loaded) {
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "cuBLAS not initialized");
        return false;
    }
    if (!A || !B || !C || !A->is_cuda || !B->is_cuda || !C->is_cuda) {
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "cuBLAS GEMM requires CUDA slots");
        return false;
    }
    if (A->dtype != B->dtype || A->dtype != C->dtype ||
        (A->dtype != DT_F32 && A->dtype != DT_F64 && A->dtype != DT_F16 && A->dtype != DT_BF16)) {
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "cuBLAS GEMM requires matching f32, f64, f16, or bf16 dtypes");
        return false;
    }
    if (M < 0 || N < 0 || K < 0 ||
        M > INT_MAX || N > INT_MAX || K > INT_MAX) {
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "cuBLAS GEMM dimensions out of int range");
        return false;
    }
    int64_t mk = 0, kn = 0, mn = 0;
    if (__builtin_mul_overflow(M, K, &mk) ||
        __builtin_mul_overflow(K, N, &kn) ||
        __builtin_mul_overflow(M, N, &mn) ||
        A->numel < mk || B->numel < kn || C->numel < mn) {
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "cuBLAS GEMM buffer size mismatch");
        return false;
    }

    if (M == 0 || N == 0) {
        return true;
    }
    if (K > 0 && (C == A || C == B || C->dev_ptr == A->dev_ptr || C->dev_ptr == B->dev_ptr)) {
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "cuBLAS GEMM output aliases input");
        return false;
    }
    if (K == 0) {
        size_t elem_bytes = rt_dtype_size(C->dtype);
        size_t zero_bytes = 0;
        if (__builtin_mul_overflow((size_t)mn, elem_bytes, &zero_bytes)) {
            zero_bytes = C->nbytes;
        }
        return rt_cublas_zero_slot(st, C, zero_bytes, errbuf, errsz);
    }

    int ldb = (int)(tb ? K : N);
    int lda = (int)(ta ? M : K);
    int ldc = (int)N;

    /* Strict IEEE FP32 skinny-M GEMM (1 <= M <= 64, NN/NT): covers GEMM / GEMM_INTO / MATMUL
     * and the non-cuBLASLt GEMM_EPI fallback (fused bias/ReLU GEMM_EPI tries cuBLASLt first).
     * Skipped when st->tf32 is enabled so TF32 Tensor Cores handle FP32 GEMMs consistently. */
    if (A->dtype == DT_F32 && !st->tf32 && !ta && M <= 64 && !st->cu.is_mock) {
        int sk = rt_sk_gemm_f32(st, A->dev_ptr, B->dev_ptr, C->dev_ptr, (int)M, (int)N, (int)K,
                                tb, lda, ldb, ldc, 1.0f, 0.0f, false, NULL, errbuf, errsz);
        if (sk != 0) return sk > 0;
    }

    if (A->dtype != DT_F64) {
        int lt = rt_cublaslt_gemm(st, A, B, C, (int)M, (int)N, (int)K,
                                 ta, tb, lda, ldb, ldc, errbuf, errsz);
        if (lt != 0) return lt > 0;
    }
    if ((A->dtype == DT_F16 || A->dtype == DT_BF16) && !st->cublas.cublasGemmEx) {
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "cublasGemmEx not available for f16/bf16 GEMM");
        return false;
    }
    /* A captured classic GEMM may use split-K, even on a cold shape. Never
     * record it against the eager pool; replay may overlap that stream. */
    CUdeviceptr original = 0, graph_ws = 0;
    if (!rt_cublas_capture_ws_begin(st, &graph_ws, &original, "GEMM", errbuf, errsz)) return false;
    cublasStatus_t status = rt_cublas_classic_gemm(st, A, B, C, (int)M, (int)N, (int)K, ta, tb, lda, ldb, ldc);
    if (!rt_cublas_capture_ws_end(st, graph_ws, original, "GEMM", errbuf, errsz)) return false;
    if (status != CUBLAS_STATUS_SUCCESS) {
        rt_cgraph_mark_failed(st);
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "cuBLAS GEMM failed: status=%d", status);
        return false;
    }
    st->cublas_calls++;
    return true;
}

static bool rt_cublas_bmm(RtState *st, RtSlot *A, RtSlot *B, RtSlot *C,
                          int64_t batch, int64_t M, int64_t N, int64_t K, bool ta, bool tb,
                          char *errbuf, size_t errsz) {
    if (!st || !st->is_cuda || !st->cu.loaded || !st->cublas.loaded) {
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "cuBLAS not initialized");
        return false;
    }
    if (!A || !B || !C || !A->is_cuda || !B->is_cuda || !C->is_cuda) {
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "cuBLAS BMM requires CUDA slots");
        return false;
    }
    if (A->dtype != B->dtype || A->dtype != C->dtype ||
        (A->dtype != DT_F32 && A->dtype != DT_F64 && A->dtype != DT_F16 && A->dtype != DT_BF16)) {
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "cuBLAS BMM requires matching f32, f64, f16, or bf16 dtypes");
        return false;
    }
    if ((A->dtype == DT_F16 || A->dtype == DT_BF16) && !st->cublas.cublasGemmStridedBatchedEx) {
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "cublasGemmStridedBatchedEx not available for f16/bf16 BMM");
        return false;
    }
    if (batch < 0 || M < 0 || N < 0 || K < 0 ||
        batch > INT_MAX || M > INT_MAX || N > INT_MAX || K > INT_MAX) {
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "cuBLAS BMM dimensions out of int range");
        return false;
    }
    int64_t mk = 0, bmk = 0, kn = 0, bkn = 0, mn = 0, bmn = 0;
    if (__builtin_mul_overflow(M, K, &mk) || __builtin_mul_overflow(batch, mk, &bmk) ||
        __builtin_mul_overflow(K, N, &kn) || __builtin_mul_overflow(batch, kn, &bkn) ||
        __builtin_mul_overflow(M, N, &mn) || __builtin_mul_overflow(batch, mn, &bmn) ||
        A->numel < bmk || B->numel < bkn || C->numel < bmn) {
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "cuBLAS BMM buffer size mismatch");
        return false;
    }

    if (batch == 0 || M == 0 || N == 0) {
        return true;
    }
    if (K > 0 && (C == A || C == B || C->dev_ptr == A->dev_ptr || C->dev_ptr == B->dev_ptr)) {
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "cuBLAS BMM output aliases input");
        return false;
    }
    if (K == 0) {
        size_t elem_bytes = rt_dtype_size(C->dtype);
        size_t zero_bytes = 0;
        if (__builtin_mul_overflow((size_t)bmn, elem_bytes, &zero_bytes)) {
            zero_bytes = C->nbytes;
        }
        return rt_cublas_zero_slot(st, C, zero_bytes, errbuf, errsz);
    }

    cublasOperation_t opB = tb ? CUBLAS_OP_T : CUBLAS_OP_N;
    cublasOperation_t opA = ta ? CUBLAS_OP_T : CUBLAS_OP_N;
    int m = (int)N;
    int n = (int)M;
    int k = (int)K;
    int ldb = (int)(tb ? K : N);
    int lda = (int)(ta ? M : K);
    int ldc = (int)N;
    long long int strideB = (long long int)kn;
    long long int strideA = (long long int)mk;
    long long int strideC = (long long int)mn;

    /* CR8-W3: a captured BMM (f16 / bf16 Tensor-Core batched kernels included) records against a private graph
     * workspace like GEMM, never the eager stream's pool. */
    CUdeviceptr original = 0, graph_ws = 0;
    if (!rt_cublas_capture_ws_begin(st, &graph_ws, &original, "BMM", errbuf, errsz)) return false;
    cublasStatus_t status;
    if (A->dtype == DT_F32) {
        float alpha = 1.0f;
        float beta = 0.0f;
        if (st->tf32 && st->cublas.cublasGemmStridedBatchedEx && !st->cu.is_mock && rt_cublas_math_tf32_enter(st)) {
            status = rt_cublas_math16_leave(st, true, st->cublas.cublasGemmStridedBatchedEx(
                st->cublas.handle, opB, opA, m, n, k,
                &alpha,
                (const void *)(uintptr_t)B->dev_ptr, CUDA_R_32F, ldb, strideB,
                (const void *)(uintptr_t)A->dev_ptr, CUDA_R_32F, lda, strideA,
                &beta,
                (void *)(uintptr_t)C->dev_ptr, CUDA_R_32F, ldc, strideC,
                (int)batch,
                CUBLAS_COMPUTE_32F_FAST_TF32,
                CUBLAS_GEMM_DEFAULT_TENSOR_OP));
        } else {
            status = st->cublas.cublasSgemmStridedBatched(
                st->cublas.handle, opB, opA, m, n, k,
                &alpha,
                (const float *)(uintptr_t)B->dev_ptr, ldb, strideB,
                (const float *)(uintptr_t)A->dev_ptr, lda, strideA,
                &beta,
                (float *)(uintptr_t)C->dev_ptr, ldc, strideC,
                (int)batch);
        }
    } else if (A->dtype == DT_F64) {
        double alpha = 1.0;
        double beta = 0.0;
        status = st->cublas.cublasDgemmStridedBatched(
            st->cublas.handle, opB, opA, m, n, k,
            &alpha,
            (const double *)(uintptr_t)B->dev_ptr, ldb, strideB,
            (const double *)(uintptr_t)A->dev_ptr, lda, strideA,
            &beta,
            (double *)(uintptr_t)C->dev_ptr, ldc, strideC,
            (int)batch);
    } else {
        cudaDataType_t dt_cu = (A->dtype == DT_F16) ? CUDA_R_16F : CUDA_R_16BF;
        float alpha = 1.0f;
        float beta = 0.0f;
        bool entered = rt_cublas_math16_enter(st);
        status = rt_cublas_math16_leave(st, entered, st->cublas.cublasGemmStridedBatchedEx(
            st->cublas.handle, opB, opA, m, n, k,
            &alpha,
            (const void *)(uintptr_t)B->dev_ptr, dt_cu, ldb, strideB,
            (const void *)(uintptr_t)A->dev_ptr, dt_cu, lda, strideA,
            &beta,
            (void *)(uintptr_t)C->dev_ptr, dt_cu, ldc, strideC,
            (int)batch,
            CUBLAS_COMPUTE_32F,
            CUBLAS_GEMM_DEFAULT_TENSOR_OP));
    }
    if (!rt_cublas_capture_ws_end(st, graph_ws, original, "BMM", errbuf, errsz)) return false;

    if (status != CUBLAS_STATUS_SUCCESS) {
        if (st->cu.is_capturing) rt_cgraph_mark_failed(st);
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "cuBLAS BMM failed: status=%d", status);
        return false;
    }
    st->cublas_calls++;
    return true;
}

/* True when two CUDA slots refer to the same slot or overlapping device byte ranges. */
static bool rt_cublas_slots_overlap(const RtSlot *a, const RtSlot *b) {
    if (!a || !b) return false;
    if (a == b) return true;
    if (!a->is_cuda || !b->is_cuda || !a->dev_ptr || !b->dev_ptr) return false;
    size_t na = a->nbytes ? a->nbytes : 1u;
    size_t nb = b->nbytes ? b->nbytes : 1u;
    if (a->dev_ptr <= b->dev_ptr) return (size_t)(b->dev_ptr - a->dev_ptr) < na;
    return (size_t)(a->dev_ptr - b->dev_ptr) < nb;
}

/* Low-level row-major batched GEMM via cublasGemmStridedBatchedEx with explicit output dtype
 * and FP32 alpha scale (beta = 0). Supports only hardware-valid cuBLAS dtype tuples:
 *   - (bf16, bf16) -> bf16 | f32  (CUBLAS_COMPUTE_32F, Tensor Core)
 *   - (f16,  f16)  -> f16  | f32  (CUBLAS_COMPUTE_32F, Tensor Core)
 *   - (f32,  f32)  -> f32         (CUBLAS_COMPUTE_32F_PEDANTIC, used after lossless A/B widening)
 * Mixed A/B formats and cross-16-bit outputs are handled explicitly by rt_cuda_op_bmm_ex. */
static bool rt_cublas_bmm_ex_raw(RtState *st, const RtSlot *A, const RtSlot *B, RtSlot *C,
                                 int64_t batch, int64_t M, int64_t N, int64_t K,
                                 bool ta, bool tb, float alpha,
                                 char *errbuf, size_t errsz) {
    if (!st || !st->is_cuda || !st->cu.loaded || !st->cublas.loaded) {
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "cuBLAS not initialized");
        return false;
    }
    if (!st->cublas.cublasGemmStridedBatchedEx) {
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "cublasGemmStridedBatchedEx not available");
        return false;
    }
    if (!A || !B || !C || !A->is_cuda || !B->is_cuda || !C->is_cuda) {
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "cuBLAS BMM_EX requires CUDA slots");
        return false;
    }
    if (!isfinite(alpha)) {
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "cuBLAS BMM_EX alpha must be finite");
        return false;
    }
    cudaDataType_t dt_ab = CUDA_R_32F, dt_c = CUDA_R_32F;
    bool is_half = false;
    if (A->dtype == DT_BF16 && B->dtype == DT_BF16 && (C->dtype == DT_BF16 || C->dtype == DT_F32)) {
        dt_ab = CUDA_R_16BF;
        dt_c = (C->dtype == DT_F32) ? CUDA_R_32F : CUDA_R_16BF;
        is_half = true;
    } else if (A->dtype == DT_F16 && B->dtype == DT_F16 && (C->dtype == DT_F16 || C->dtype == DT_F32)) {
        dt_ab = CUDA_R_16F;
        dt_c = (C->dtype == DT_F32) ? CUDA_R_32F : CUDA_R_16F;
        is_half = true;
    } else if (A->dtype == DT_F32 && B->dtype == DT_F32 && C->dtype == DT_F32) {
        dt_ab = CUDA_R_32F;
        dt_c = CUDA_R_32F;
        is_half = false;
    } else {
        if (errbuf && errsz > 0) {
            snprintf(errbuf, errsz, "unsupported cublasGemmStridedBatchedEx dtype combination");
        }
        return false;
    }
    if (batch < 0 || M < 0 || N < 0 || K < 0 ||
        batch > INT_MAX || M > INT_MAX || N > INT_MAX || K > INT_MAX) {
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "cuBLAS BMM_EX dimensions out of int range");
        return false;
    }
    int64_t mk = 0, bmk = 0, kn = 0, bkn = 0, mn = 0, bmn = 0;
    if (__builtin_mul_overflow(M, K, &mk) || __builtin_mul_overflow(batch, mk, &bmk) ||
        __builtin_mul_overflow(K, N, &kn) || __builtin_mul_overflow(batch, kn, &bkn) ||
        __builtin_mul_overflow(M, N, &mn) || __builtin_mul_overflow(batch, mn, &bmn) ||
        A->numel < bmk || B->numel < bkn || C->numel < bmn) {
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "cuBLAS BMM_EX buffer size mismatch");
        return false;
    }
    if (batch == 0 || M == 0 || N == 0) {
        return true;
    }
    if (rt_cublas_slots_overlap(C, A) || rt_cublas_slots_overlap(C, B)) {
        if (st->cu.is_capturing) rt_cgraph_mark_failed(st);
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "cuBLAS BMM_EX output aliases input");
        return false;
    }
    /* BLAS rule: empty K or alpha == 0 yields exact zero without reading A/B (no 0 * NaN). */
    if (K == 0 || alpha == 0.0f) {
        size_t elem_bytes = rt_dtype_size(C->dtype);
        size_t zero_bytes = 0;
        if (__builtin_mul_overflow((size_t)bmn, elem_bytes, &zero_bytes)) {
            zero_bytes = C->nbytes;
        }
        return rt_cublas_zero_slot(st, C, zero_bytes, errbuf, errsz);
    }

    /* Row-major C[M,N] = alpha * op(A) @ op(B) is column-major C[N,M] = alpha * op(B) @ op(A). */
    cublasOperation_t opB = tb ? CUBLAS_OP_T : CUBLAS_OP_N;
    cublasOperation_t opA = ta ? CUBLAS_OP_T : CUBLAS_OP_N;
    int m = (int)N;
    int n = (int)M;
    int k = (int)K;
    int ldb = (int)(tb ? K : N);
    int lda = (int)(ta ? M : K);
    int ldc = (int)N;
    long long int strideB = (long long int)kn;
    long long int strideA = (long long int)mk;
    long long int strideC = (long long int)mn;
    float beta = 0.0f;

    CUdeviceptr original = 0, graph_ws = 0;
    if (!rt_cublas_capture_ws_begin(st, &graph_ws, &original, "BMM_EX", errbuf, errsz)) return false;
    cublasStatus_t status;
    if (is_half) {
        bool entered = rt_cublas_math16_enter(st);
        status = rt_cublas_math16_leave(st, entered, st->cublas.cublasGemmStridedBatchedEx(
            st->cublas.handle, opB, opA, m, n, k,
            &alpha,
            (const void *)(uintptr_t)B->dev_ptr, dt_ab, ldb, strideB,
            (const void *)(uintptr_t)A->dev_ptr, dt_ab, lda, strideA,
            &beta,
            (void *)(uintptr_t)C->dev_ptr, dt_c, ldc, strideC,
            (int)batch,
            CUBLAS_COMPUTE_32F,
            CUBLAS_GEMM_DEFAULT_TENSOR_OP));
    } else if (st->tf32 && !st->cu.is_mock && rt_cublas_math_tf32_enter(st)) {
        status = rt_cublas_math16_leave(st, true, st->cublas.cublasGemmStridedBatchedEx(
            st->cublas.handle, opB, opA, m, n, k,
            &alpha,
            (const void *)(uintptr_t)B->dev_ptr, CUDA_R_32F, ldb, strideB,
            (const void *)(uintptr_t)A->dev_ptr, CUDA_R_32F, lda, strideA,
            &beta,
            (void *)(uintptr_t)C->dev_ptr, CUDA_R_32F, ldc, strideC,
            (int)batch,
            CUBLAS_COMPUTE_32F_FAST_TF32,
            CUBLAS_GEMM_DEFAULT_TENSOR_OP));
    } else {
        status = st->cublas.cublasGemmStridedBatchedEx(
            st->cublas.handle, opB, opA, m, n, k,
            &alpha,
            (const void *)(uintptr_t)B->dev_ptr, CUDA_R_32F, ldb, strideB,
            (const void *)(uintptr_t)A->dev_ptr, CUDA_R_32F, lda, strideA,
            &beta,
            (void *)(uintptr_t)C->dev_ptr, CUDA_R_32F, ldc, strideC,
            (int)batch,
            CUBLAS_COMPUTE_32F_PEDANTIC,
            CUBLAS_GEMM_DEFAULT);
    }
    if (!rt_cublas_capture_ws_end(st, graph_ws, original, "BMM_EX", errbuf, errsz)) return false;

    if (status != CUBLAS_STATUS_SUCCESS) {
        if (st->cu.is_capturing) rt_cgraph_mark_failed(st);
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "cuBLAS BMM_EX failed: status=%d", status);
        return false;
    }
    st->cublas_calls++;
    return true;
}

#endif /* ALIEN_ML_RT_CUBLAS_H */
