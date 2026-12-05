#ifndef ALIEN_ML_RT_CUBLASLT_H
#define ALIEN_ML_RT_CUBLASLT_H

/* NVIDIA cuBLASLt 12.8 C ABI. Only the algorithm and heuristic result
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
    int m, n, k, ta, tb;
    RtDtype dtype;
    RtLtEpilogue ep;
} RtLtKey;

typedef struct {
    uint64_t used;
    RtLtKey key;
    RtLtOp op;
    RtLtLayout first, second, out, transpose_input;
    RtLtAlgo algo;
    size_t workspace_size;
} RtLtEntry;

#define RT_LT_CACHE_SIZE 64
#define RT_LT_WORKSPACE_BYTES (32 * 1024 * 1024)
#define RT_LT_TUNE_MIN_FMA (UINT64_C(128) * 1024 * 1024)
#define RT_LT_TUNE_MAX_FMA (UINT64_C(4) * 1024 * 1024 * 1024)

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
    RtLtPreference pref;
    RtLtTransform transpose;
    RtLtStreamBufs bufs[RT_CUBLAS_MAX_WORKSPACES];
    int n_bufs;
    /* Buffers of freed streams that a live CUDA Graph may still replay against: detached from
     * bufs (so a recycled CUstream address gets fresh buffers) and freed once no graph is live. */
    RtLtStreamBufs *retired;
    int n_retired, cap_retired;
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
    if (lt->transpose) lt->transform_destroy(lt->transpose);
    if (lt->handle) lt->destroy(lt->handle);
    for (int i = 0; i < lt->n_bufs; ++i) rt_lt_free_bufs(st, &lt->bufs[i]);
    for (int i = 0; i < lt->n_retired; ++i) rt_lt_free_bufs(st, &lt->retired[i]);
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
    lt->lib = dlopen("libcublasLt.so.12", RTLD_NOW | RTLD_LOCAL);
    if (!lt->lib) {
        snprintf(errbuf, errsz, "could not load libcublasLt.so.12: %s", dlerror());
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
    const uint64_t workspace = RT_LT_WORKSPACE_BYTES;
    /* Keep split-K intermediates in the FP32 compute type. */
    const uint32_t reduction = 2; /* CUBLASLT_REDUCTION_SCHEME_COMPUTE_TYPE */
    cublasStatus_t status = lt->create(&lt->handle);
    if (status == CUBLAS_STATUS_SUCCESS) status = lt->pref_create(&lt->pref);
    if (status == CUBLAS_STATUS_SUCCESS)
        status = lt->pref_set(lt->pref, RT_LT_PREF_MAX_WORKSPACE_BYTES, &workspace, sizeof(workspace));
    if (status == CUBLAS_STATUS_SUCCESS)
        status = lt->pref_set(lt->pref, RT_LT_PREF_REDUCTION_SCHEME_MASK, &reduction, sizeof(reduction));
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

static cublasStatus_t rt_lt_matmul(RtState *st, const RtLtStreamBufs *bufs, const RtLtEntry *e, const void *first,
                                   const RtSlot *a, void *out, const RtLtAlgo *algo, size_t workspace_size) {
    const float alpha = 1.0f, beta = 0.0f;
    struct RtCublasLt *lt = st->cublaslt;
    return lt->matmul(lt->handle, e->op, &alpha, first, e->first,
                      (const void *)(uintptr_t)a->dev_ptr, e->second, &beta, out, e->out,
                      out, e->out, algo, (void *)(uintptr_t)bufs->workspace, workspace_size, st->cu.stream);
}

static float rt_lt_measure(RtState *st, const RtLtStreamBufs *bufs, const RtLtEntry *e, const RtSlot *a,
                           const RtSlot *b, void *out, const RtLtHeuristic *candidate) {
    CudaApi *cu = &st->cu;
    const void *first = (const void *)(uintptr_t)b->dev_ptr;
    if (rt_lt_matmul(st, bufs, e, first, a, out, &candidate->algo, candidate->workspace_size) != CUBLAS_STATUS_SUCCESS ||
        cu->cuEventRecord(cu->ev_start, cu->stream) != CUDA_SUCCESS) goto failed;
    for (int i = 0; i < 6; ++i) {
        if (rt_lt_matmul(st, bufs, e, first, a, out, &candidate->algo, candidate->workspace_size) != CUBLAS_STATUS_SUCCESS)
            goto failed;
    }
    float ms;
    if (cu->cuEventRecord(cu->ev_stop, cu->stream) != CUDA_SUCCESS ||
        cu->cuEventSynchronize(cu->ev_stop) != CUDA_SUCCESS ||
        cu->cuEventElapsedTime(&ms, cu->ev_start, cu->ev_stop) != CUDA_SUCCESS) goto failed;
    return ms;

failed:
    /* A timing error can be an earlier execution fault. */
    (void)rt_cuda_sync(st);
    return INFINITY;
}

/* Use the tail of the workspace as D when a forward GEMM has no auxiliary
 * outputs. This measures split-K and tile choices without modifying slots. */
static int rt_lt_select_algo(RtState *st, const RtLtStreamBufs *bufs, const RtLtEntry *e, const RtSlot *a,
                             const RtSlot *b, const RtLtHeuristic *candidates, int first, int count) {
    RtLtKey key = e->key;
    uint64_t output_elems = (uint64_t)key.m * key.n;
    /* Event timing on small GEMMs is sensitive to host enqueue gaps. */
    if (first + 1 >= count || !st->cu.has_batch_events || !st->cu.cuEventElapsedTime ||
        output_elems > RT_LT_TUNE_MAX_FMA / (uint64_t)key.k || output_elems * key.k < RT_LT_TUNE_MIN_FMA ||
        (key.ep != RT_LT_NONE && key.ep != RT_LT_BIAS && key.ep != RT_LT_RELU_BIAS && key.ep != RT_LT_GELU_BIAS))
        return first;
    size_t bytes = (size_t)key.m * key.n * rt_dtype_size(key.dtype);
    if (bytes >= RT_LT_WORKSPACE_BYTES) return first;
    size_t offset = (RT_LT_WORKSPACE_BYTES - bytes) & ~(size_t)255;
    if (candidates[first].workspace_size > offset) return first;
    void *out = (void *)(uintptr_t)(bufs->workspace + offset);
    float baseline = rt_lt_measure(st, bufs, e, a, b, out, &candidates[first]);
    if (!isfinite(baseline)) return first;
    float best_time = baseline;
    int best = first;
    for (int i = first + 1; i < count && !st->poisoned; ++i) {
        if (candidates[i].state != CUBLAS_STATUS_SUCCESS || candidates[i].workspace_size > offset) continue;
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

static bool rt_lt_entry_prepare(RtState *st, const RtLtStreamBufs *bufs, RtLtEntry *e, RtLtKey key,
                                const RtSlot *a, const RtSlot *b, RtSlot *bias, RtSlot *aux, int64_t aux_ld,
                                char *errcode, char *errbuf, size_t errsz) {
    struct RtCublasLt *lt = st->cublaslt;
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
        status = lt->layout_create(&fresh.first, dt, first_rows, first_cols, (int64_t)first_rows);
    if (status == CUBLAS_STATUS_SUCCESS)
        status = lt->layout_create(&fresh.second, dt, second_rows, second_cols, (int64_t)second_rows);
    if (status == CUBLAS_STATUS_SUCCESS)
        status = lt->layout_create(&fresh.out, dt, key.n, key.m, key.n);

    if (status == CUBLAS_STATUS_SUCCESS && transpose_first)
        status = lt->layout_create(&fresh.transpose_input, dt, key.k, key.n, key.k);

    RtLtHeuristic candidates[8];
    int count = 0;
    if (status != CUBLAS_STATUS_SUCCESS) {
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "cuBLASLt descriptor setup failed: status=%d", status);
        rt_lt_entry_destroy(lt, &fresh);
        return false;
    }
    status = lt->heuristic(lt->handle, fresh.op, fresh.first, fresh.second, fresh.out, fresh.out,
                           lt->pref, (int)(sizeof(candidates) / sizeof(candidates[0])), candidates, &count);
    if (status == CUBLAS_STATUS_SUCCESS) {
        for (int i = 0; i < count; ++i) {
            if (candidates[i].state == CUBLAS_STATUS_SUCCESS &&
                candidates[i].workspace_size <= RT_LT_WORKSPACE_BYTES) {
                int best = rt_lt_select_algo(st, bufs, &fresh, a, b, candidates, i, count);
                if (st->poisoned) break;
                fresh.algo = candidates[best].algo;
                fresh.workspace_size = candidates[best].workspace_size;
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

static bool rt_lt_key_equal(RtLtKey a, RtLtKey b) {
    return a.m == b.m && a.n == b.n && a.k == b.k && a.ta == b.ta && a.tb == b.tb &&
           a.dtype == b.dtype && a.ep == b.ep;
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
    if (lt && !(bufs = rt_lt_stream_bufs(st, errbuf, errsz))) {
        strcpy(errcode, st->cu.is_capturing ? "ERR_CAPTURE" : "ERR_CUDA");
        return -1;
    }
    RtLtEntry *hit = NULL, *oldest = NULL;
    if (lt) {
        oldest = &lt->entries[0];
        for (int i = 0; i < RT_LT_CACHE_SIZE; ++i) {
            RtLtEntry *e = &lt->entries[i];
            if (e->used && rt_lt_key_equal(e->key, key)) {
                hit = e;
                break;
            }
            if (e->used < oldest->used) oldest = e;
        }
    }
    if (!hit && st->cu.is_capturing) {
        strcpy(errcode, "ERR_CAPTURE");
        snprintf(errbuf, errsz, "cuBLASLt shape is cold; prepare or run it before CUDA Graph capture");
        return -1;
    }
    /* The scratch is per stream, so a shape that is warm on another stream may still need it here. */
    if (key.ep == RT_LT_BGRADB && key.tb) {
        size_t bytes = (size_t)key.k * key.n * rt_dtype_size(key.dtype);
        if (!rt_lt_prepare_transpose(st, bufs, bytes, errbuf, errsz)) {
            strcpy(errcode, st->cu.is_capturing ? "ERR_CAPTURE" : "ERR_CUDA");
            return -1;
        }
    }
    if (!hit) {
        if (!rt_lt_entry_prepare(st, bufs, oldest, key, a, b, bias, aux, aux_ld, errcode, errbuf, errsz)) return -1;
        hit = oldest;
    }
    hit->used = ++lt->clock;
    if (prepare) return 1;

    const void *first = (const void *)(uintptr_t)b->dev_ptr;
    if (hit->transpose_input) {
        const float alpha = 1.0f, beta = 0.0f;
        void *transposed = (void *)(uintptr_t)bufs->scratch->ptr;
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
