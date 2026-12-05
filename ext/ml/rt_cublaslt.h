#ifndef ALIEN_ML_RT_CUBLASLT_H
#define ALIEN_ML_RT_CUBLASLT_H

/* NVIDIA cuBLASLt 12/13 C ABI. Only the algorithm and heuristic result
 * cross the ABI by size. The other descriptors are library-owned. */
typedef struct cublasLtContext *RtLtHandle;
typedef struct RtLtOpOpaque *RtLtOp;
typedef struct RtLtLayoutOpaque *RtLtLayout;
typedef struct RtLtTransformOpaque *RtLtTransform;
typedef struct RtLtPreferenceOpaque *RtLtPreference;
typedef struct { uint64_t data[8]; } RtLtAlgo;
typedef struct {
    RtLtAlgo algo;
    size_t workspace_size;
    cublasStatus_t state;
    float waves_count;
    int reserved[4];
} RtLtHeuristic;

typedef enum {
    RT_LT_DESC_TRANSA = 3,
    RT_LT_DESC_TRANSB = 4,
    RT_LT_DESC_EPILOGUE = 7,
    RT_LT_DESC_BIAS_POINTER = 8,
    RT_LT_DESC_AUX_POINTER = 11,
    RT_LT_DESC_AUX_LD = 12
} RtLtOpAttr;

typedef enum {
    RT_LT_PREF_MAX_WORKSPACE_BYTES = 1,
    RT_LT_PREF_REDUCTION_SCHEME_MASK = 3
} RtLtPreferenceAttr;

typedef enum { RT_LT_TRANSFORM_TRANSA = 2 } RtLtTransformAttr;

typedef enum {
    RT_LT_NONE = 1,
    RT_LT_BIAS = 4,
    RT_LT_RELU_BIAS = 2 | 4,
    RT_LT_RELU_AUX_BIAS = 2 | 4 | 128,
    RT_LT_GELU_BIAS = 32 | 4,
    RT_LT_GELU_AUX_BIAS = 32 | 4 | 128,
    RT_LT_DRELU_BGRAD = 8 | 16 | 128,
    RT_LT_DGELU_BGRAD = 64 | 16 | 128,
    /* This is Lt BGRADA. The row-major B is passed as Lt's first operand. */
    RT_LT_BGRADB = 256
} RtLtEpilogue;

typedef struct {
    int m, n, k, ta, tb, lda, ldb, ldc;
    RtDtype dtype;
    RtLtEpilogue ep;
} RtLtKey;

/* Plan epilogue callers predate explicit leading dimensions and use packed rows. */
static RtLtKey rt_lt_packed_defaults(RtLtKey key) {
    if (!key.lda) key.lda = key.ta ? key.m : key.k;
    if (!key.ldb) key.ldb = key.tb ? key.k : key.n;
    if (!key.ldc) key.ldc = key.n;
    return key;
}

typedef struct {
    uint64_t used;
    RtLtKey key;
    RtLtOp op;
    RtLtLayout first, second, out, transpose_input;
    RtLtAlgo algo, no_workspace_algo;
    size_t workspace_size;
    bool has_no_workspace_algo, prefer_classic;
} RtLtEntry;

#define RT_LT_CACHE_SIZE 64
#define RT_LT_WORKSPACE_BYTES (32 * 1024 * 1024)
#define RT_LT_TUNE_MIN_FMA (UINT64_C(128) * 1024 * 1024)
#define RT_LT_TUNE_MAX_FMA (UINT64_C(4) * 1024 * 1024 * 1024)
#define RT_LT_PLAIN_TUNE_MAX_FMA (UINT64_C(256) * 1024 * 1024 * 1024)

typedef struct RtLtScratch {
    CUdeviceptr ptr;
    size_t bytes;
    struct RtLtScratch *previous;
} RtLtScratch;

/* cuBLASLt must not share one workspace (nor the BGRADB transpose scratch) between streams that
 * can run concurrently: after STREAM_SET two streams' split-K partials would race. Each stream the
 * dispatcher runs on owns its buffers, allocated outside capture and kept until shutdown. */
typedef struct {
    CUstream stream;
    CUdeviceptr workspace;
    RtLtScratch *scratch;
} RtLtStreamBufs;

struct RtCublasLt {
    void *lib;
    RtLtHandle handle;
    RtLtPreference pref, no_workspace_pref;
    RtLtTransform transpose;
    RtLtStreamBufs bufs[RT_CUBLAS_MAX_WORKSPACES];
    int n_bufs;
    /* Buffers of freed streams that a live CUDA Graph may still replay against: detached from
     * bufs (so a recycled CUstream address gets fresh buffers) and freed once no graph is live. */
    RtLtStreamBufs *retired;
    int n_retired, cap_retired;
    /* Public graph replay may select any stream and run asynchronously. A
     * private workspace lease keeps each graph disjoint from other graphs
     * and eager GEMMs, even after the capture stream is freed. PLAN_RUN
     * replays are synchronous and share one separate workspace. */
    CUdeviceptr graph_ws[RT_MAX_CGRAPHS];
    CUdeviceptr spare_graph_ws, plan_ws;
    RtLtScratch *graph_scratch[RT_MAX_CGRAPHS];
    RtLtStreamBufs spare_transpose;
    CUevent tune_start, tune_stop;
    bool plain_enabled;
    uint64_t clock;
    RtLtEntry entries[RT_LT_CACHE_SIZE];
    cublasStatus_t (*create)(RtLtHandle *);
    cublasStatus_t (*destroy)(RtLtHandle);
    cublasStatus_t (*op_create)(RtLtOp *, cublasComputeType_t, cudaDataType_t);
    cublasStatus_t (*op_destroy)(RtLtOp);
    cublasStatus_t (*op_set)(RtLtOp, RtLtOpAttr, const void *, size_t);
    cublasStatus_t (*layout_create)(RtLtLayout *, cudaDataType_t, uint64_t, uint64_t, int64_t);
    cublasStatus_t (*layout_destroy)(RtLtLayout);
    cublasStatus_t (*pref_create)(RtLtPreference *);
    cublasStatus_t (*pref_destroy)(RtLtPreference);
    cublasStatus_t (*pref_set)(RtLtPreference, RtLtPreferenceAttr, const void *, size_t);
    cublasStatus_t (*transform_create)(RtLtTransform *, cudaDataType_t);
    cublasStatus_t (*transform_destroy)(RtLtTransform);
    cublasStatus_t (*transform_set)(RtLtTransform, RtLtTransformAttr, const void *, size_t);
    cublasStatus_t (*transform)(RtLtHandle, RtLtTransform, const void *, const void *, RtLtLayout,
                                const void *, const void *, RtLtLayout, void *, RtLtLayout, CUstream);
    cublasStatus_t (*heuristic)(RtLtHandle, RtLtOp, RtLtLayout, RtLtLayout,
                               RtLtLayout, RtLtLayout, RtLtPreference, int, RtLtHeuristic *, int *);
    cublasStatus_t (*matmul)(RtLtHandle, RtLtOp, const void *, const void *, RtLtLayout,
                            const void *, RtLtLayout, const void *, const void *, RtLtLayout,
                            void *, RtLtLayout, const RtLtAlgo *, void *, size_t, CUstream);
};

static void rt_lt_entry_destroy(struct RtCublasLt *lt, RtLtEntry *e) {
    if (e->transpose_input) lt->layout_destroy(e->transpose_input);
    if (e->out) lt->layout_destroy(e->out);
    if (e->second) lt->layout_destroy(e->second);
    if (e->first) lt->layout_destroy(e->first);
    if (e->op) lt->op_destroy(e->op);
}

static void rt_lt_free_scratch(RtState *st, RtLtScratch *scratch) {
    while (scratch) {
        RtLtScratch *previous = scratch->previous;
        st->cu.cuMemFree_v2(scratch->ptr);
        free(scratch);
        scratch = previous;
    }
}

/* Frees one stream's workspace and every scratch generation it still holds. */
static void rt_lt_free_bufs(RtState *st, RtLtStreamBufs *bufs) {
    if (bufs->workspace) st->cu.cuMemFree_v2(bufs->workspace);
    rt_lt_free_scratch(st, bufs->scratch);
    bufs->workspace = 0;
    bufs->scratch = NULL;
}

/* rt_cuda_graph.h marks an aborted capture so an incomplete graph cannot replay. */
static void rt_cgraph_mark_failed(RtState *st);

/* rt_plan.h: true while a compiled plan holds an instantiated PLAN_RUN CUDA Graph exec. */
static bool rt_plan_graph_live(const RtCompiledPlan *pl);

/* True while any CUDA Graph exec exists, a CGRAPH_BEGIN / CGRAPH_END graph or a plan's captured
 * PLAN_RUN graph, since a replay may use any stream's Lt buffers. */
static bool rt_lt_graphs_live(const RtState *st) {
    for (int i = 1; i < RT_MAX_CGRAPHS; ++i) {
        if (st->cgraphs[i].in_use) return true;
    }
    for (int i = 0; i < RT_MAX_PLANS; ++i) {
        if (st->plans[i] && rt_plan_graph_live(st->plans[i])) return true;
    }
    return false;
}

/* Frees the retired buffers of freed streams once no CUDA Graph can replay against them. Called
 * from rt_cgraph_discard; a capture defers it because cuMemFree would invalidate the capture. */
static void rt_cublaslt_reap_retired(RtState *st) {
    struct RtCublasLt *lt = st->cublaslt;
    if (!lt || lt->n_retired == 0 || st->cu.is_capturing || rt_lt_graphs_live(st)) return;
    for (int i = 0; i < lt->n_retired; ++i) rt_lt_free_bufs(st, &lt->retired[i]);
    lt->n_retired = 0;
}

/* STREAM_FREE hook (the stream is already synchronized): detaches the stream's workspace and
 * scratch so neither the 20-entry table nor a recycled CUstream address keeps them. They are
 * freed now, or retired until the last live CUDA Graph is destroyed. */
static void rt_cublaslt_on_stream_free(RtState *st, CUstream stream) {
    struct RtCublasLt *lt = st->cublaslt;
    if (!lt) return;
    rt_cublaslt_reap_retired(st);
    for (int i = 0; i < lt->n_bufs; ++i) {
        if (lt->bufs[i].stream != stream) continue;
        RtLtStreamBufs gone = lt->bufs[i];
        lt->bufs[i] = lt->bufs[--lt->n_bufs];
        memset(&lt->bufs[lt->n_bufs], 0, sizeof(lt->bufs[lt->n_bufs]));
        if (!rt_lt_graphs_live(st) && !st->cu.is_capturing) {
            rt_lt_free_bufs(st, &gone);
            return;
        }
        if (lt->n_retired == lt->cap_retired) {
            int cap = lt->cap_retired ? lt->cap_retired * 2 : 8;
            RtLtStreamBufs *grown = (RtLtStreamBufs *)realloc(lt->retired, (size_t)cap * sizeof(*grown));
            if (!grown) return; /* Leak rather than free VRAM a live graph may still use. */
            lt->retired = grown;
            lt->cap_retired = cap;
        }
        gone.stream = NULL;
        lt->retired[lt->n_retired++] = gone;
        return;
    }
}

static void rt_cublaslt_shutdown(RtState *st) {
    struct RtCublasLt *lt = st->cublaslt;
    if (!lt) return;
    for (int i = 0; i < RT_LT_CACHE_SIZE; ++i) rt_lt_entry_destroy(lt, &lt->entries[i]);
    if (lt->pref) lt->pref_destroy(lt->pref);
    if (lt->no_workspace_pref) lt->pref_destroy(lt->no_workspace_pref);
    if (lt->transpose) lt->transform_destroy(lt->transpose);
    if (lt->handle) lt->destroy(lt->handle);
    for (int i = 0; i < lt->n_bufs; ++i) rt_lt_free_bufs(st, &lt->bufs[i]);
    for (int i = 0; i < lt->n_retired; ++i) rt_lt_free_bufs(st, &lt->retired[i]);
    for (int i = 1; i < RT_MAX_CGRAPHS; ++i) {
        if (lt->graph_ws[i]) st->cu.cuMemFree_v2(lt->graph_ws[i]);
        rt_lt_free_scratch(st, lt->graph_scratch[i]);
    }
    rt_lt_free_bufs(st, &lt->spare_transpose);
    if (lt->spare_graph_ws) st->cu.cuMemFree_v2(lt->spare_graph_ws);
    if (lt->plan_ws) st->cu.cuMemFree_v2(lt->plan_ws);
    if (lt->tune_start) st->cu.cuEventDestroy_v2(lt->tune_start);
    if (lt->tune_stop) st->cu.cuEventDestroy_v2(lt->tune_stop);
    free(lt->retired);
    if (lt->lib) dlclose(lt->lib);
    free(lt);
    st->cublaslt = NULL;
}

static bool rt_cublaslt_init(RtState *st, char *errbuf, size_t errsz) {
    struct RtCublasLt *lt = calloc(1, sizeof(*lt));
    if (!lt) {
        snprintf(errbuf, errsz, "could not allocate cuBLASLt state");
        return false;
    }
    st->cublaslt = lt;
    static const char *const candidates[] = {"libcublasLt.so.13", "libcublasLt.so.12", "libcublasLt.so"};
    for (size_t i = 0; i < sizeof(candidates) / sizeof(candidates[0]) && !lt->lib; ++i)
        lt->lib = dlopen(candidates[i], RTLD_NOW | RTLD_LOCAL);
    if (!lt->lib) {
        snprintf(errbuf, errsz, "could not load cuBLASLt: %s", dlerror());
        goto fail;
    }
#define RT_LT_LOAD(field, name) \
    if (!(lt->field = dlsym(lt->lib, "cublasLt" name))) { \
        snprintf(errbuf, errsz, "missing cuBLASLt symbol cublasLt%s", name); \
        goto fail; \
    }
    RT_LT_LOAD(create, "Create")
    RT_LT_LOAD(destroy, "Destroy")
    RT_LT_LOAD(op_create, "MatmulDescCreate")
    RT_LT_LOAD(op_destroy, "MatmulDescDestroy")
    RT_LT_LOAD(op_set, "MatmulDescSetAttribute")
    RT_LT_LOAD(layout_create, "MatrixLayoutCreate")
    RT_LT_LOAD(layout_destroy, "MatrixLayoutDestroy")
    RT_LT_LOAD(pref_create, "MatmulPreferenceCreate")
    RT_LT_LOAD(pref_destroy, "MatmulPreferenceDestroy")
    RT_LT_LOAD(pref_set, "MatmulPreferenceSetAttribute")
    RT_LT_LOAD(transform_create, "MatrixTransformDescCreate")
    RT_LT_LOAD(transform_destroy, "MatrixTransformDescDestroy")
    RT_LT_LOAD(transform_set, "MatrixTransformDescSetAttribute")
    RT_LT_LOAD(transform, "MatrixTransform")
    RT_LT_LOAD(heuristic, "MatmulAlgoGetHeuristic")
    RT_LT_LOAD(matmul, "Matmul")
#undef RT_LT_LOAD
    const char *no_lt = getenv("ALIEN_ML_NO_CUBLASLT_GEMM");
    lt->plain_enabled = !no_lt || strcmp(no_lt, "1") != 0;
    const uint64_t workspace = RT_LT_WORKSPACE_BYTES, no_workspace = 0;
    /* Keep split-K intermediates in the FP32 compute type. */
    const uint32_t reduction = 2; /* CUBLASLT_REDUCTION_SCHEME_COMPUTE_TYPE */
    cublasStatus_t status = lt->create(&lt->handle);
    if (status == CUBLAS_STATUS_SUCCESS) status = lt->pref_create(&lt->pref);
    if (status == CUBLAS_STATUS_SUCCESS)
        status = lt->pref_set(lt->pref, RT_LT_PREF_MAX_WORKSPACE_BYTES, &workspace, sizeof(workspace));
    if (status == CUBLAS_STATUS_SUCCESS)
        status = lt->pref_set(lt->pref, RT_LT_PREF_REDUCTION_SCHEME_MASK, &reduction, sizeof(reduction));
    if (status == CUBLAS_STATUS_SUCCESS) status = lt->pref_create(&lt->no_workspace_pref);
    if (status == CUBLAS_STATUS_SUCCESS)
        status = lt->pref_set(lt->no_workspace_pref, RT_LT_PREF_MAX_WORKSPACE_BYTES, &no_workspace, sizeof(no_workspace));
    if (status == CUBLAS_STATUS_SUCCESS)
        status = lt->pref_set(lt->no_workspace_pref, RT_LT_PREF_REDUCTION_SCHEME_MASK, &reduction, sizeof(reduction));
    if (status != CUBLAS_STATUS_SUCCESS) {
        snprintf(errbuf, errsz, "cuBLASLt initialization failed: status=%d", status);
        goto fail;
    }
    return true;

fail:
    rt_cublaslt_shutdown(st);
    return false;
}

/* Returns the current stream's workspace and scratch, allocating the workspace on first use.
 * NULL (with errbuf set) during capture of a stream that never ran cuBLASLt, or on OOM. */
static RtLtStreamBufs *rt_lt_stream_bufs(RtState *st, char *errbuf, size_t errsz) {
    struct RtCublasLt *lt = st->cublaslt;
    for (int i = 0; i < lt->n_bufs; ++i) {
        if (lt->bufs[i].stream == st->cu.stream) return &lt->bufs[i];
    }
    if (st->cu.is_capturing) {
        snprintf(errbuf, errsz, "cuBLASLt has no workspace on this stream; prepare or run it before CUDA Graph capture");
        return NULL;
    }
    if (lt->n_bufs >= RT_CUBLAS_MAX_WORKSPACES) {
        snprintf(errbuf, errsz, "cuBLASLt workspace table is full (%d streams)", RT_CUBLAS_MAX_WORKSPACES);
        return NULL;
    }
    CUdeviceptr workspace = 0;
    CUresult result = st->cu.cuMemAlloc_v2(&workspace, RT_LT_WORKSPACE_BYTES);
    if (result != CUDA_SUCCESS) {
        snprintf(errbuf, errsz, "cuBLASLt workspace allocation failed: CUDA status=%d", result);
        return NULL;
    }
    st->cuda_allocs++;
    RtLtStreamBufs *bufs = &lt->bufs[lt->n_bufs++];
    bufs->stream = st->cu.stream;
    bufs->workspace = workspace;
    bufs->scratch = NULL;
    return bufs;
}

/* Grow geometrically. Keep older addresses while graphs can reference them. */
static bool rt_lt_prepare_transpose(RtState *st, RtLtStreamBufs *bufs, size_t needed, char *errbuf, size_t errsz) {
    struct RtCublasLt *lt = st->cublaslt;
    if (bufs->scratch && bufs->scratch->bytes >= needed) return true;
    if (st->cu.is_capturing) {
        snprintf(errbuf, errsz, "cuBLASLt transpose scratch is cold on this stream; run it before CUDA Graph capture");
        return false;
    }
    if (!lt->transpose) {
        RtLtTransform desc = NULL;
        const int32_t trans = CUBLAS_OP_T;
        cublasStatus_t status = lt->transform_create(&desc, CUDA_R_32F);
        if (status == CUBLAS_STATUS_SUCCESS)
            status = lt->transform_set(desc, RT_LT_TRANSFORM_TRANSA, &trans, sizeof(trans));
        if (status != CUBLAS_STATUS_SUCCESS) {
            if (desc) lt->transform_destroy(desc);
            snprintf(errbuf, errsz, "cuBLASLt transpose setup failed: status=%d", status);
            return false;
        }
        lt->transpose = desc;
    }
    RtLtScratch *scratch = calloc(1, sizeof(*scratch));
    if (!scratch) {
        snprintf(errbuf, errsz, "could not allocate cuBLASLt transpose state");
        return false;
    }
    size_t capacity = bufs->scratch ? bufs->scratch->bytes : 256;
    while (capacity < needed) capacity *= 2;
    CUresult result = st->cu.cuMemAlloc_v2(&scratch->ptr, capacity);
    if (result != CUDA_SUCCESS) {
        snprintf(errbuf, errsz, "cuBLASLt transpose allocation failed: CUDA status=%d", result);
        free(scratch);
        return false;
    }
    scratch->bytes = capacity;
    scratch->previous = bufs->scratch;
    bufs->scratch = scratch;
    st->cuda_allocs++;
    /* Older generations stay while any graph (CGRAPH or plan) may replay against them. */
    if (rt_lt_graphs_live(st)) return true;
    rt_lt_free_scratch(st, scratch->previous);
    scratch->previous = NULL;
    return true;
}

static cublasStatus_t rt_lt_bind_aux(struct RtCublasLt *lt, RtLtOp op, RtSlot *bias, RtSlot *aux) {
    cublasStatus_t status = CUBLAS_STATUS_SUCCESS;
    if (bias) {
        void *ptr = (void *)(uintptr_t)bias->dev_ptr;
        status = lt->op_set(op, RT_LT_DESC_BIAS_POINTER, &ptr, sizeof(ptr));
    }
    if (status == CUBLAS_STATUS_SUCCESS && aux) {
        void *ptr = (void *)(uintptr_t)aux->dev_ptr;
        status = lt->op_set(op, RT_LT_DESC_AUX_POINTER, &ptr, sizeof(ptr));
    }
    return status;
}

static cublasStatus_t rt_lt_matmul_raw(RtState *st, const RtLtStreamBufs *bufs, const RtLtEntry *e,
                                      const void *first, const RtSlot *a, void *out,
                                      const RtLtAlgo *algo, size_t workspace_size) {
    const float alpha = 1.0f, beta = 0.0f;
    struct RtCublasLt *lt = st->cublaslt;
    return lt->matmul(lt->handle, e->op, &alpha, first, e->first,
                      (const void *)(uintptr_t)a->dev_ptr, e->second, &beta, out, e->out,
                      out, e->out, algo, (void *)(uintptr_t)bufs->workspace, workspace_size, st->cu.stream);
}

/* Tuning must not overwrite the events used for enclosing BATCH_RUN timing. */
static bool rt_lt_tune_events(RtState *st) {
    struct RtCublasLt *lt = st->cublaslt;
    CudaApi *cu = &st->cu;
    if (!cu->has_batch_events || !cu->cuEventElapsedTime || st->cu.is_capturing) return false;
    if (!lt->tune_start && cu->cuEventCreate(&lt->tune_start, 0) != CUDA_SUCCESS) return false;
    if (!lt->tune_stop && cu->cuEventCreate(&lt->tune_stop, 0) != CUDA_SUCCESS) return false;
    return true;
}

static float rt_lt_measure(RtState *st, const RtLtStreamBufs *bufs, const RtLtEntry *e, const RtSlot *a,
                           const RtSlot *b, void *out, const RtLtHeuristic *candidate) {
    CudaApi *cu = &st->cu;
    struct RtCublasLt *lt = st->cublaslt;
    const void *first = (const void *)(uintptr_t)b->dev_ptr;
    if (rt_lt_matmul_raw(st, bufs, e, first, a, out, &candidate->algo, candidate->workspace_size) != CUBLAS_STATUS_SUCCESS ||
        cu->cuEventRecord(lt->tune_start, cu->stream) != CUDA_SUCCESS) goto failed;
    for (int i = 0; i < 6; ++i) {
        if (rt_lt_matmul_raw(st, bufs, e, first, a, out, &candidate->algo, candidate->workspace_size) != CUBLAS_STATUS_SUCCESS)
            goto failed;
    }
    float ms;
    if (cu->cuEventRecord(lt->tune_stop, cu->stream) != CUDA_SUCCESS ||
        cu->cuEventSynchronize(lt->tune_stop) != CUDA_SUCCESS ||
        cu->cuEventElapsedTime(&ms, lt->tune_start, lt->tune_stop) != CUDA_SUCCESS) goto failed;
    return ms;

failed:
    /* A timing error can be an earlier execution fault. */
    (void)rt_cuda_sync(st);
    return INFINITY;
}

static float rt_lt_measure_classic(RtState *st, RtLtKey key, const RtSlot *a,
                                   const RtSlot *b, const RtSlot *out) {
    CudaApi *cu = &st->cu;
    struct RtCublasLt *lt = st->cublaslt;
    for (int i = 0; i <= 6; ++i) {
        if (i == 1 && cu->cuEventRecord(lt->tune_start, cu->stream) != CUDA_SUCCESS) goto failed;
        if (rt_cublas_classic_gemm(st, a, b, out, key.m, key.n, key.k, key.ta, key.tb,
                                   key.lda, key.ldb, key.ldc) != CUBLAS_STATUS_SUCCESS) goto failed;
    }
    float ms;
    if (cu->cuEventRecord(lt->tune_stop, cu->stream) != CUDA_SUCCESS ||
        cu->cuEventSynchronize(lt->tune_stop) != CUDA_SUCCESS ||
        cu->cuEventElapsedTime(&ms, lt->tune_start, lt->tune_stop) != CUDA_SUCCESS) goto failed;
    return ms;

failed:
    (void)rt_cuda_sync(st);
    return INFINITY;
}

/* Don't replace a faster classic kernel just because Lt supplied a heuristic. */
static bool rt_lt_prefer_classic(RtState *st, const RtLtStreamBufs *bufs, const RtLtEntry *e, const RtSlot *a,
                                  const RtSlot *b, const RtSlot *out, const RtLtHeuristic *chosen) {
    RtLtKey key = e->key;
    uint64_t elements = (uint64_t)key.m * key.n;
    if (!out || elements > RT_LT_PLAIN_TUNE_MAX_FMA / (uint64_t)key.k ||
        elements * key.k < RT_LT_TUNE_MIN_FMA || !rt_lt_tune_events(st)) return false;
    void *dst = (void *)(uintptr_t)out->dev_ptr;
    float lt_time = rt_lt_measure(st, bufs, e, a, b, dst, chosen);
    if (st->poisoned) return false;
    float classic = rt_lt_measure_classic(st, key, a, b, out);
    if (!isfinite(classic) || classic >= lt_time * 0.97f) return false;
    float repeat = rt_lt_measure_classic(st, key, a, b, out);
    if (st->poisoned) return false;
    float lt_repeat = rt_lt_measure(st, bufs, e, a, b, dst, chosen);
    return repeat < fminf(lt_time, lt_repeat) * 0.97f;
}

/* Time plain GEMM candidates against its validated destination before writing
 * the final result. Prepare-only and epilogue requests leave slots untouched
 * by using the tail of workspace as D instead. */
static int rt_lt_select_algo(RtState *st, const RtLtStreamBufs *bufs, const RtLtEntry *e, const RtSlot *a,
                             const RtSlot *b, const RtSlot *plain_out,
                             const RtLtHeuristic *candidates, int first, int count) {
    RtLtKey key = e->key;
    uint64_t output_elems = (uint64_t)key.m * key.n;
    uint64_t max_fma = plain_out ? RT_LT_PLAIN_TUNE_MAX_FMA : RT_LT_TUNE_MAX_FMA;
    /* Event timing on small GEMMs is sensitive to host enqueue gaps. */
    if (first + 1 >= count || output_elems > max_fma / (uint64_t)key.k ||
        output_elems * key.k < RT_LT_TUNE_MIN_FMA ||
        (key.ep != RT_LT_NONE && key.ep != RT_LT_BIAS && key.ep != RT_LT_RELU_BIAS && key.ep != RT_LT_GELU_BIAS) ||
        !rt_lt_tune_events(st))
        return first;
    size_t available = RT_LT_WORKSPACE_BYTES;
    void *out;
    if (plain_out) {
        out = (void *)(uintptr_t)plain_out->dev_ptr;
    } else {
        uint64_t elems = (uint64_t)(key.m - 1) * key.ldc + key.n;
        size_t elem_bytes = rt_dtype_size(key.dtype);
        if (elems >= available / elem_bytes) return first;
        available = (available - (size_t)elems * elem_bytes) & ~(size_t)255;
        if (candidates[first].workspace_size > available) return first;
        out = (void *)(uintptr_t)(bufs->workspace + available);
    }
    float baseline = rt_lt_measure(st, bufs, e, a, b, out, &candidates[first]);
    if (!isfinite(baseline)) return first;
    float best_time = baseline;
    int best = first;
    for (int i = first + 1; i < count && !st->poisoned; ++i) {
        if (candidates[i].state != CUBLAS_STATUS_SUCCESS || candidates[i].workspace_size > available) continue;
        float ms = rt_lt_measure(st, bufs, e, a, b, out, &candidates[i]);
        if (ms < best_time) {
            best = i;
            best_time = ms;
        }
    }
    /* Recheck both results at steady clocks before choosing a new plan. */
    if (!st->poisoned && best != first && best_time < baseline * 0.95f) {
        float repeat = rt_lt_measure(st, bufs, e, a, b, out, &candidates[first]);
        if (isfinite(repeat) && best_time < repeat * 0.95f) {
            float confirm = rt_lt_measure(st, bufs, e, a, b, out, &candidates[best]);
            if (confirm < fminf(baseline, repeat) * 0.95f) return best;
        }
    }
    return first;
}

/* The main heuristic list may be entirely split-K. Query again at limit 0 so
 * additional captures can still use Lt after the last workspace is leased. */
static void rt_lt_cache_no_workspace(struct RtCublasLt *lt, RtLtEntry *e,
                                     const RtLtHeuristic *results, int first, int count) {
    for (int i = first; i < count; ++i) {
        if (results[i].state == CUBLAS_STATUS_SUCCESS && !results[i].workspace_size) {
            e->no_workspace_algo = results[i].algo;
            e->has_no_workspace_algo = true;
            return;
        }
    }
    RtLtHeuristic candidate;
    int n = 0;
    if (lt->heuristic(lt->handle, e->op, e->first, e->second, e->out, e->out,
                      lt->no_workspace_pref, 1, &candidate, &n) == CUBLAS_STATUS_SUCCESS &&
        n == 1 && candidate.state == CUBLAS_STATUS_SUCCESS && !candidate.workspace_size) {
        e->no_workspace_algo = candidate.algo;
        e->has_no_workspace_algo = true;
    }
}

static bool rt_lt_entry_prepare_ex(RtState *st, const RtLtStreamBufs *bufs, RtLtEntry *e, RtLtKey key,
                                   const RtSlot *a, const RtSlot *b, const RtSlot *plain_out,
                                   RtSlot *bias, RtSlot *aux, int64_t aux_ld,
                                   char *errcode, char *errbuf, size_t errsz) {
    struct RtCublasLt *lt = st->cublaslt;
    key = rt_lt_packed_defaults(key);
    RtLtEntry fresh = {.key = key};
    cudaDataType_t dt = key.dtype == DT_F32 ? CUDA_R_32F :
                        key.dtype == DT_F16 ? CUDA_R_16F : CUDA_R_16BF;
    /* Lt BGRADA needs a non-transposed first operand. Materialize that
     * layout for transposed row-major B, then reduce it in the fused GEMM. */
    bool transpose_first = key.ep == RT_LT_BGRADB && key.tb;
    int32_t trans_first = key.tb && !transpose_first ? CUBLAS_OP_T : CUBLAS_OP_N;
    int32_t trans_second = key.ta ? CUBLAS_OP_T : CUBLAS_OP_N;
    uint32_t epilogue = key.ep;
    /* The row-major D[M,N] is column-major D[N,M]. Swapping B and A
     * keeps the packed length-N bias on the row dimension of that view. */
    uint64_t first_rows = trans_first == CUBLAS_OP_T ? key.k : key.n;
    uint64_t first_cols = trans_first == CUBLAS_OP_T ? key.n : key.k;
    uint64_t second_rows = key.ta ? key.m : key.k;
    uint64_t second_cols = key.ta ? key.k : key.m;
    /* Use full FP32 inputs/intermediates, never COMPUTE_32F_FAST_TF32. */
    cublasStatus_t status = lt->op_create(&fresh.op, CUBLAS_COMPUTE_32F, CUDA_R_32F);
    if (status == CUBLAS_STATUS_SUCCESS)
        status = lt->op_set(fresh.op, RT_LT_DESC_TRANSA, &trans_first, sizeof(trans_first));
    if (status == CUBLAS_STATUS_SUCCESS)
        status = lt->op_set(fresh.op, RT_LT_DESC_TRANSB, &trans_second, sizeof(trans_second));
    if (status == CUBLAS_STATUS_SUCCESS)
        status = lt->op_set(fresh.op, RT_LT_DESC_EPILOGUE, &epilogue, sizeof(epilogue));
    if (status == CUBLAS_STATUS_SUCCESS && aux)
        status = lt->op_set(fresh.op, RT_LT_DESC_AUX_LD, &aux_ld, sizeof(aux_ld));
    if (status == CUBLAS_STATUS_SUCCESS) status = rt_lt_bind_aux(lt, fresh.op, bias, aux);
    if (status == CUBLAS_STATUS_SUCCESS)
        status = lt->layout_create(&fresh.first, dt, first_rows, first_cols, transpose_first ? key.n : key.ldb);
    if (status == CUBLAS_STATUS_SUCCESS)
        status = lt->layout_create(&fresh.second, dt, second_rows, second_cols, key.lda);
    if (status == CUBLAS_STATUS_SUCCESS)
        status = lt->layout_create(&fresh.out, dt, key.n, key.m, key.ldc);

    if (status == CUBLAS_STATUS_SUCCESS && transpose_first)
        status = lt->layout_create(&fresh.transpose_input, dt, key.k, key.n, key.ldb);

    RtLtHeuristic candidates[32];
    int count = 0;
    if (status != CUBLAS_STATUS_SUCCESS) {
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "cuBLASLt descriptor setup failed: status=%d", status);
        rt_lt_entry_destroy(lt, &fresh);
        return false;
    }
    int requested = plain_out ? (int)(sizeof(candidates) / sizeof(candidates[0])) : 8;
    status = lt->heuristic(lt->handle, fresh.op, fresh.first, fresh.second, fresh.out, fresh.out,
                           lt->pref, requested, candidates, &count);
    if (status == CUBLAS_STATUS_SUCCESS) {
        for (int i = 0; i < count; ++i) {
            if (candidates[i].state == CUBLAS_STATUS_SUCCESS &&
                candidates[i].workspace_size <= RT_LT_WORKSPACE_BYTES) {
                int best = rt_lt_select_algo(st, bufs, &fresh, a, b, plain_out, candidates, i, count);
                if (st->poisoned) break;
                fresh.prefer_classic = rt_lt_prefer_classic(st, bufs, &fresh, a, b, plain_out, &candidates[best]);
                if (st->poisoned) break;
                fresh.algo = candidates[best].algo;
                fresh.workspace_size = candidates[best].workspace_size;
                rt_lt_cache_no_workspace(lt, &fresh, candidates, i, count);
                rt_lt_entry_destroy(lt, e);
                *e = fresh;
                return true;
            }
        }
    }
    rt_lt_entry_destroy(lt, &fresh);
    if (st->poisoned) {
        strcpy(errcode, "ERR_SESSION_POISONED");
        snprintf(errbuf, errsz, "CUDA synchronization failed while tuning cuBLASLt");
        return false;
    }
    strcpy(errcode, "ERR_UNSUPPORTED");
    snprintf(errbuf, errsz, "no cuBLASLt heuristic for %dx%dx%d, transposes %d%d, dtype %d, epilogue %u (status=%d)",
             key.m, key.n, key.k, key.ta, key.tb, key.dtype, epilogue, status);
    return false;
}

static bool rt_lt_entry_prepare(RtState *st, const RtLtStreamBufs *bufs, RtLtEntry *e, RtLtKey key,
                                const RtSlot *a, const RtSlot *b, RtSlot *bias, RtSlot *aux, int64_t aux_ld,
                                char *errcode, char *errbuf, size_t errsz) {
    return rt_lt_entry_prepare_ex(st, bufs, e, key, a, b, NULL, bias, aux, aux_ld, errcode, errbuf, errsz);
}

static bool rt_lt_key_equal(RtLtKey a, RtLtKey b) {
    b = rt_lt_packed_defaults(b);
    return a.m == b.m && a.n == b.n && a.k == b.k && a.ta == b.ta && a.tb == b.tb &&
           a.lda == b.lda && a.ldb == b.ldb && a.ldc == b.ldc && a.dtype == b.dtype && a.ep == b.ep;
}

/* Find the exact descriptor or the least recently used eviction candidate. */
static RtLtEntry *rt_lt_cache_lookup(struct RtCublasLt *lt, RtLtKey key, RtLtEntry **oldest) {
    *oldest = &lt->entries[0];
    for (int i = 0; i < RT_LT_CACHE_SIZE; ++i) {
        RtLtEntry *e = &lt->entries[i];
        if (e->used && rt_lt_key_equal(e->key, key)) return e;
        if (e->used < (*oldest)->used) *oldest = e;
    }
    return NULL;
}

static RtLtEpilogue rt_lt_parse_epilogue(const char *name) {
    static const struct { const char *name; RtLtEpilogue ep; } epilogues[] = {
        {"none", RT_LT_NONE}, {"bias", RT_LT_BIAS},
        {"relu_bias", RT_LT_RELU_BIAS}, {"relu_aux_bias", RT_LT_RELU_AUX_BIAS},
        {"gelu_bias", RT_LT_GELU_BIAS}, {"gelu_aux_bias", RT_LT_GELU_AUX_BIAS},
        {"bgradb", RT_LT_BGRADB}, {"drelu_bgrad", RT_LT_DRELU_BGRAD}, {"dgelu_bgrad", RT_LT_DGELU_BGRAD}
    };
    for (size_t i = 0; i < sizeof(epilogues) / sizeof(epilogues[0]); ++i) {
        if (strcmp(epilogues[i].name, name) == 0) return epilogues[i].ep;
    }
    return 0;
}

static bool rt_lt_slot_fits(const RtSlot *s, RtDtype dtype, int64_t elems) {
    /* Every slot holds the base of a CUDA allocation. Check the alignment
     * used by the heuristic preferences so it also holds on cache hits. */
    return s && s->is_cuda && s->dtype == dtype && s->numel >= elems &&
           s->dev_ptr && s->dev_ptr % 256 == 0;
}

/* Reserve one graph workspace on an eager call. Recycling only starts after
 * CGRAPH_FREE has drained pending replays and destroyed the exec. The capture
 * path itself only claims an existing allocation. */
static void rt_lt_warm_graph_workspace(RtState *st) {
    struct RtCublasLt *lt = st->cublaslt;
    if (!lt || st->cu.is_capturing) return;
    CUdeviceptr *spare = st->plan_warmup_dry ? &lt->plan_ws : &lt->spare_graph_ws;
    if (*spare) return;
    if (!st->plan_warmup_dry) {
        for (int i = 1; i < RT_MAX_CGRAPHS; ++i) {
            if (lt->graph_ws[i] && !st->cgraphs[i].in_use) {
                *spare = lt->graph_ws[i];
                lt->graph_ws[i] = 0;
                return;
            }
        }
    }
    CUdeviceptr ptr = 0;
    if (st->cu.cuMemAlloc_v2(&ptr, RT_LT_WORKSPACE_BYTES) == CUDA_SUCCESS) {
        *spare = ptr;
        st->cuda_allocs++;
    }
}

/* PLAN_RUN graph launches are synchronized before the daemon accepts another
 * request. Public graphs can overlap each other and eager launches instead. */
static CUdeviceptr rt_lt_claim_graph_workspace(RtState *st) {
    struct RtCublasLt *lt = st->cublaslt;
    if (st->plan_own_capture) return lt->plan_ws;
    int gid = st->cu.capturing_gid;
    if (gid <= 0 || gid >= RT_MAX_CGRAPHS || !st->cgraphs[gid].in_use) return 0;
    /* BEGIN drains all streams before reusing a discarded graph's slot. */
    if (!lt->graph_ws[gid]) {
        lt->graph_ws[gid] = lt->spare_graph_ws;
        lt->spare_graph_ws = 0;
        for (int i = 1; i < RT_MAX_CGRAPHS && !lt->graph_ws[gid]; ++i) {
            if (lt->graph_ws[i] && !st->cgraphs[i].in_use) {
                lt->graph_ws[gid] = lt->graph_ws[i];
                lt->graph_ws[i] = 0;
            }
        }
    }
    return lt->graph_ws[gid];
}

/* The classic fallback may share a lease with preceding Lt nodes on this graph. */
static CUdeviceptr rt_cublaslt_classic_graph_workspace(RtState *st) {
    _Static_assert(RT_LT_WORKSPACE_BYTES >= RT_CUBLAS_WORKSPACE_BYTES, "classic workspace fits Lt lease");
    if (!st->cublaslt || !st->cublas.cublasSetWorkspace_v2 ||
        !rt_cublas_stream_workspace(&st->cublas, st->cu.stream)) return 0;
    return rt_lt_claim_graph_workspace(st);
}

/* Lease transpose scratch independently of eager work. Larger generations may
 * join the lease, but a captured transform keeps its original address. */
static RtLtScratch *rt_lt_claim_graph_transpose(RtState *st, size_t bytes) {
    struct RtCublasLt *lt = st->cublaslt;
    int gid = st->cu.capturing_gid;
    if (gid <= 0 || gid >= RT_MAX_CGRAPHS || !st->cgraphs[gid].in_use) return NULL;
    RtLtScratch *held = lt->graph_scratch[gid];
    if (held && held->bytes >= bytes) return held;
    RtLtScratch **source = &lt->spare_transpose.scratch;
    if (!*source || (*source)->bytes < bytes) {
        for (int i = 1; i < RT_MAX_CGRAPHS; ++i) {
            if (!st->cgraphs[i].in_use && lt->graph_scratch[i] && lt->graph_scratch[i]->bytes >= bytes) {
                source = &lt->graph_scratch[i];
                break;
            }
        }
    }
    RtLtScratch *fresh = *source;
    if (!fresh || fresh->bytes < bytes) return NULL;
    *source = NULL;
    RtLtScratch *last = fresh;
    while (last->previous) last = last->previous;
    last->previous = held;
    lt->graph_scratch[gid] = fresh;
    return fresh;
}

/* Use private storage for all captured Lt matmuls (including plan epilogues),
 * not the eager stream's workspace. Public graphs can replay on other streams. */
static cublasStatus_t rt_lt_matmul(RtState *st, const RtLtStreamBufs *eager, const RtLtEntry *e,
                                   const void *first, const RtSlot *a, void *out,
                                   const RtLtAlgo *algo, size_t bytes) {
    RtLtStreamBufs lease = {0};
    if (bytes && st->cu.is_capturing) {
        lease.workspace = rt_lt_claim_graph_workspace(st);
        if (!lease.workspace) {
            if (!e->has_no_workspace_algo) return (cublasStatus_t)15; /* CUBLAS_STATUS_NOT_SUPPORTED */
            algo = &e->no_workspace_algo;
            bytes = 0;
        }
    } else if (bytes) {
        if (!eager) return (cublasStatus_t)15;
        lease.workspace = eager->workspace;
        rt_lt_warm_graph_workspace(st);
    }
    return rt_lt_matmul_raw(st, &lease, e, first, a, out, algo, bytes);
}

/* Dispatch a prepared plain GEMM. Failure must not trigger a second launch. */
static int rt_lt_run_plain(RtState *st, const RtLtStreamBufs *eager, const RtLtEntry *hit,
                           const RtSlot *a, const RtSlot *b, RtSlot *d,
                           char *errbuf, size_t errsz) {
    cublasStatus_t status = rt_lt_matmul(st, eager, hit, (const void *)(uintptr_t)b->dev_ptr, a,
                                         (void *)(uintptr_t)d->dev_ptr, &hit->algo, hit->workspace_size);
    if (status != CUBLAS_STATUS_SUCCESS) {
        if (errbuf && errsz) snprintf(errbuf, errsz, "cublasLtMatmul failed: status=%d", status);
        rt_cgraph_mark_failed(st);
        return -1;
    }
    st->cublas_calls++;
    return 1;
}

/* rt_cublas_gemm validates spans and aliases before calling this optional
 * route. A cold capture or unsupported shape may use the classic cuBLAS path;
 * never fall back after attempting a launch. */
static int rt_cublaslt_gemm(RtState *st, const RtSlot *a, const RtSlot *b, RtSlot *c,
                           int m, int n, int k, bool ta, bool tb, int lda, int ldb, int ldc,
                           char *errbuf, size_t errsz) {
    struct RtCublasLt *lt = st->cublaslt;
    if (!lt || !lt->plain_enabled || st->cu.is_mock ||
        !rt_lt_slot_fits(a, a->dtype, 0) || !rt_lt_slot_fits(b, a->dtype, 0) ||
        !rt_lt_slot_fits(c, a->dtype, 0)) return 0;
    RtLtKey key = {.m = m, .n = n, .k = k, .ta = ta, .tb = tb, .lda = lda, .ldb = ldb,
                   .ldc = ldc, .dtype = a->dtype, .ep = RT_LT_NONE};
    RtLtEntry *oldest = NULL, *hit = rt_lt_cache_lookup(lt, key, &oldest);
    RtLtStreamBufs *bufs = NULL;
    if (!st->cu.is_capturing && (!hit || (!hit->prefer_classic && hit->workspace_size))) {
        char ec[64], details[256];
        bufs = rt_lt_stream_bufs(st, details, sizeof(details));
        if (!bufs) return 0;
        if (!hit && !rt_lt_entry_prepare_ex(st, bufs, oldest, key, a, b, c, NULL, NULL, 0,
                                            ec, details, sizeof(details))) {
            if (!st->poisoned) return 0;
            if (errbuf && errsz) snprintf(errbuf, errsz, "%s", details);
            return -1;
        }
        if (!hit) hit = oldest;
    }
    if (!hit) return 0;
    hit->used = ++lt->clock;
    if (hit->prefer_classic) {
        if (!st->cu.is_capturing || rt_cublaslt_classic_graph_workspace(st)) return 0;
        /* No isolated classic workspace: try the capture-safe Lt variant. */
    }
    return rt_lt_run_plain(st, bufs, hit, a, b, c, errbuf, errsz);
}

/* Returns 1 on success, -1 for a rejected request, and 0 for another verb. */
static int rt_cublaslt_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                     char *errcode, char *errbuf, size_t errsz) {
    bool prepare = strcmp(verb, "LT_GEMM_PREPARE") == 0;
    if (!prepare && strcmp(verb, "LT_GEMM") != 0) return 0;

    RtLtKey key;
    uint64_t ah, bh, dh, biash, auxh;
    if (ntoks != 14 || !(key.ep = rt_lt_parse_epilogue(toks[3])) ||
        !rt_parse_u64(toks[4], &ah) || !rt_parse_u64(toks[5], &bh) || !rt_parse_u64(toks[6], &dh) ||
        !rt_parse_int(toks[7], &key.m) || !rt_parse_int(toks[8], &key.n) || !rt_parse_int(toks[9], &key.k) ||
        !rt_parse_int(toks[10], &key.ta) || !rt_parse_int(toks[11], &key.tb) ||
        !rt_parse_u64(toks[12], &biash) || !rt_parse_u64(toks[13], &auxh)) {
        strcpy(errcode, "ERR_PARSE");
        snprintf(errbuf, errsz, "%s expects ep A B D M N K ta tb bias aux", verb);
        return -1;
    }
    if (!st->is_cuda || !st->cu.loaded || st->cu.is_mock) {
        strcpy(errcode, "ERR_UNSUPPORTED");
        snprintf(errbuf, errsz, "cuBLASLt requires a physical CUDA backend");
        return -1;
    }

    RtSlot *a = rt_lookup_handle(st, ah);
    RtSlot *b = rt_lookup_handle(st, bh);
    RtSlot *d = rt_lookup_handle(st, dh);
    RtSlot *bias = rt_lookup_handle(st, biash);
    RtSlot *aux = rt_lookup_handle(st, auxh);
    if (key.m <= 0 || key.n <= 0 || key.k <= 0 || (key.ta & ~1) || (key.tb & ~1) ||
        !a || (a->dtype != DT_F32 && a->dtype != DT_F16 && a->dtype != DT_BF16)) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "cuBLASLt requires positive dimensions, 0/1 transpose flags and f32/f16/bf16 slots");
        return -1;
    }
    key.dtype = a->dtype;
    key.lda = key.ta ? key.m : key.k;
    key.ldb = key.tb ? key.k : key.n;
    key.ldc = key.n;
    bool relu_aux = key.ep == RT_LT_RELU_AUX_BIAS || key.ep == RT_LT_DRELU_BGRAD;
    bool gelu_aux = key.ep == RT_LT_GELU_AUX_BIAS || key.ep == RT_LT_DGELU_BGRAD;
    bool bias_out = key.ep == RT_LT_BGRADB || key.ep == RT_LT_DRELU_BGRAD || key.ep == RT_LT_DGELU_BGRAD;
    bool aux_out = key.ep == RT_LT_RELU_AUX_BIAS || key.ep == RT_LT_GELU_AUX_BIAS;
    int64_t aux_ld = relu_aux ? (((int64_t)key.n + 127) & ~INT64_C(127)) :
                     gelu_aux ? (((int64_t)key.n + 7) & ~INT64_C(7)) : 0;
    int64_t aux_len = key.m * (relu_aux ? aux_ld / 8 : aux_ld);
    if (!rt_lt_slot_fits(a, key.dtype, (int64_t)key.m * key.k) ||
        !rt_lt_slot_fits(b, key.dtype, (int64_t)key.k * key.n) ||
        !rt_lt_slot_fits(d, key.dtype, (int64_t)key.m * key.n) ||
        (key.ep != RT_LT_NONE ? !rt_lt_slot_fits(bias, key.dtype, key.n) : biash != 0) ||
        (aux_ld ? !rt_lt_slot_fits(aux, relu_aux ? DT_U8 : key.dtype, aux_len) : auxh != 0) ||
        d == a || d == b || d == bias || d == aux ||
        (bias_out && (bias == a || bias == b || bias == aux)) ||
        (aux_out && (aux == a || aux == b || aux == bias))) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "cuBLASLt slot dtype, size, alignment, or output alias mismatch");
        return -1;
    }

    if (!st->cublaslt && !st->cu.is_capturing && !rt_cublaslt_init(st, errbuf, errsz)) {
        strcpy(errcode, "ERR_CUDA");
        return -1;
    }
    struct RtCublasLt *lt = st->cublaslt;
    rt_cublaslt_reap_retired(st);
    RtLtStreamBufs *bufs = NULL;
    if (lt && !st->cu.is_capturing && !(bufs = rt_lt_stream_bufs(st, errbuf, errsz))) {
        strcpy(errcode, "ERR_CUDA");
        return -1;
    }
    RtLtEntry *oldest = NULL;
    RtLtEntry *hit = lt ? rt_lt_cache_lookup(lt, key, &oldest) : NULL;
    if (!hit && st->cu.is_capturing) {
        strcpy(errcode, "ERR_CAPTURE");
        snprintf(errbuf, errsz, "cuBLASLt shape is cold; prepare or run it before CUDA Graph capture");
        return -1;
    }
    RtLtScratch *transpose = NULL;
    if (key.ep == RT_LT_BGRADB && key.tb) {
        size_t bytes = (size_t)key.k * key.n * rt_dtype_size(key.dtype);
        if (st->cu.is_capturing) {
            transpose = rt_lt_claim_graph_transpose(st, bytes);
            if (!transpose) {
                strcpy(errcode, "ERR_CAPTURE");
                snprintf(errbuf, errsz, "cuBLASLt transpose scratch is cold; prepare it before capture");
                return -1;
            }
        } else {
            if (!rt_lt_prepare_transpose(st, bufs, bytes, errbuf, errsz) ||
                (!rt_lt_prepare_transpose(st, &lt->spare_transpose, bytes, errbuf, errsz) && prepare)) {
                strcpy(errcode, "ERR_CUDA");
                return -1;
            }
            transpose = bufs->scratch;
        }
    }
    if (!hit) {
        if (!rt_lt_entry_prepare(st, bufs, oldest, key, a, b, bias, aux, aux_ld, errcode, errbuf, errsz)) return -1;
        hit = oldest;
    }
    hit->used = ++lt->clock;
    if (prepare) {
        if (hit->workspace_size) rt_lt_warm_graph_workspace(st);
        return 1;
    }

    if (st->cu.is_capturing && hit->workspace_size && !hit->has_no_workspace_algo &&
        !rt_lt_claim_graph_workspace(st)) {
        strcpy(errcode, "ERR_CAPTURE");
        snprintf(errbuf, errsz, "cuBLASLt graph workspace is cold; prepare it before capture");
        return -1;
    }
    const void *first = (const void *)(uintptr_t)b->dev_ptr;
    if (hit->transpose_input) {
        const float alpha = 1.0f, beta = 0.0f;
        void *transposed = (void *)(uintptr_t)transpose->ptr;
        cublasStatus_t status = lt->transform(lt->handle, lt->transpose, &alpha, first, hit->transpose_input,
                                              &beta, NULL, NULL, transposed, hit->first, st->cu.stream);
        if (status != CUBLAS_STATUS_SUCCESS) {
            strcpy(errcode, "ERR_CUDA");
            snprintf(errbuf, errsz, "cublasLtMatrixTransform failed: status=%d", status);
            return -1;
        }
        st->cuda_launches++;
        first = transposed;
    }
    void *out = (void *)(uintptr_t)d->dev_ptr;
    cublasStatus_t status = rt_lt_bind_aux(lt, hit->op, bias, aux);
    if (status == CUBLAS_STATUS_SUCCESS)
        status = rt_lt_matmul(st, bufs, hit, first, a, out, &hit->algo, hit->workspace_size);
    if (status != CUBLAS_STATUS_SUCCESS) {
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "cublasLtMatmul failed: status=%d", status);
        return -1;
    }
    st->cublas_calls++;
    return 1;
}

#endif
