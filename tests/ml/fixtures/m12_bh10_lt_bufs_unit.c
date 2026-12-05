/* ML-BH10 unit test for the per-stream cuBLASLt buffers in ext/ml/rt_cublaslt.h.
 *
 * cuBLASLt only runs on a physical GPU, so this drives the buffer table directly: the daemon
 * source is compiled in (its main renamed), the CUDA allocator is a counting stub and the cuBLASLt
 * context has stub destroy hooks. Built and run by tests/ml/m12_bh10_cuda_plan_cublaslt_test.aln.
 * Checks: 25 STREAM_CREATE/LT/STREAM_FREE cycles on a recycled CUstream address return all VRAM
 * and never exhaust the 20-entry table; a freed stream's buffers outlive a live CUDA Graph but a
 * recycled address gets fresh ones; a cold stream is refused during capture; the last graph's
 * rt_cgraph_discard and shutdown free everything. */
#define main alien_ml_rt_daemon_main
#include "alien_ml_rt.c"
#undef main

static long g_live_allocs;

/* Counting stand-ins for cuMemAlloc_v2 / cuMemFree_v2 / cuStreamSynchronize. */
static CUresult bh10_alloc(CUdeviceptr *ptr, size_t bytes) {
    void *p = malloc(bytes ? bytes : 1);
    if (!p) return 2;
    *ptr = (CUdeviceptr)(uintptr_t)p;
    g_live_allocs++;
    return CUDA_SUCCESS;
}

static CUresult bh10_free(CUdeviceptr ptr) {
    if (ptr) {
        free((void *)(uintptr_t)ptr);
        g_live_allocs--;
    }
    return CUDA_SUCCESS;
}

static CUresult bh10_sync(CUstream stream) {
    (void)stream;
    return CUDA_SUCCESS;
}

static cublasStatus_t bh10_transform_destroy(RtLtTransform t) {
    (void)t;
    return CUBLAS_STATUS_SUCCESS;
}

#define BH10_CHECK(cond)                                                          \
    do {                                                                          \
        if (!(cond)) {                                                            \
            fprintf(stderr, "BH10_LT_UNIT FAILED line %d: %s\n", __LINE__, #cond); \
            return 1;                                                             \
        }                                                                         \
    } while (0)

int main(void) {
    RtState *st = (RtState *)calloc(1, sizeof(RtState));
    struct RtCublasLt *lt = (struct RtCublasLt *)calloc(1, sizeof(struct RtCublasLt));
    if (!st || !lt) return 1;
    char err[256];
    st->is_cuda = true;
    st->cu.loaded = true;
    st->cu.cuMemAlloc_v2 = bh10_alloc;
    st->cu.cuMemFree_v2 = bh10_free;
    st->cu.cuStreamSynchronize = bh10_sync;
    st->cublaslt = lt;
    /* A dummy transpose descriptor so rt_lt_prepare_transpose skips cuBLASLt descriptor setup. */
    lt->transpose = (RtLtTransform)(uintptr_t)0x10;
    lt->transform_destroy = bh10_transform_destroy;
    CUstream recycled = (CUstream)(uintptr_t)0x1000;

    /* 1. 25 cycles on one recycled address: workspace + scratch are freed every time. */
    for (int cycle = 0; cycle < 25; ++cycle) {
        st->cu.stream = recycled;
        RtLtStreamBufs *bufs = rt_lt_stream_bufs(st, err, sizeof(err));
        BH10_CHECK(bufs != NULL);
        BH10_CHECK(rt_lt_prepare_transpose(st, bufs, 4096, err, sizeof(err)));
        BH10_CHECK(g_live_allocs == 2);
        rt_cublaslt_on_stream_free(st, recycled);
        BH10_CHECK(lt->n_bufs == 0 && lt->n_retired == 0 && g_live_allocs == 0);
    }
    /* 2. 25 distinct streams created and freed one at a time never fill the table either. */
    for (int i = 0; i < 25; ++i) {
        st->cu.stream = (CUstream)(uintptr_t)(0x2000 + 0x10 * i);
        BH10_CHECK(rt_lt_stream_bufs(st, err, sizeof(err)) != NULL);
        rt_cublaslt_on_stream_free(st, st->cu.stream);
    }
    BH10_CHECK(lt->n_bufs == 0 && g_live_allocs == 0);

    /* 3. A live CUDA Graph keeps a freed stream's buffers alive, detached from the table. */
    st->cu.stream = recycled;
    RtLtStreamBufs *old_bufs = rt_lt_stream_bufs(st, err, sizeof(err));
    BH10_CHECK(old_bufs != NULL);
    CUdeviceptr old_ws = old_bufs->workspace;
    st->cgraphs[1].in_use = true;
    rt_cublaslt_on_stream_free(st, recycled);
    BH10_CHECK(lt->n_bufs == 0 && lt->n_retired == 1 && g_live_allocs == 1);
    RtLtStreamBufs *fresh = rt_lt_stream_bufs(st, err, sizeof(err));
    BH10_CHECK(fresh != NULL && fresh->workspace != old_ws && g_live_allocs == 2);

    /* 4. During capture a cold stream is refused and nothing is allocated or reaped. */
    st->cu.is_capturing = true;
    st->cu.stream = (CUstream)(uintptr_t)0x3000;
    BH10_CHECK(rt_lt_stream_bufs(st, err, sizeof(err)) == NULL);
    st->cu.stream = recycled;
    BH10_CHECK(rt_lt_stream_bufs(st, err, sizeof(err)) == fresh);
    BH10_CHECK(!rt_lt_prepare_transpose(st, fresh, 4096, err, sizeof(err)));
    BH10_CHECK(g_live_allocs == 2 && lt->n_retired == 1);
    st->cu.is_capturing = false;

    /* 5. Destroying the last graph reaps the retired buffers; shutdown frees the rest. */
    st->cgraphs[1].id = 1;
    BH10_CHECK(rt_cgraph_discard(st, 1));
    BH10_CHECK(lt->n_retired == 0 && g_live_allocs == 1);
    rt_cublaslt_shutdown(st);
    BH10_CHECK(st->cublaslt == NULL && g_live_allocs == 0);
    free(st);
    printf("BH10_LT_UNIT_PASSED\n");
    return 0;
}
