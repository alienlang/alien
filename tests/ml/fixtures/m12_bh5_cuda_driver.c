/* Driver fault injection for host-side CUDA ordering and resource ownership.
 * Build as one translation unit so the tests exercise the daemon's real static helpers. */
#define main alien_ml_rt_main
#include "../../../ext/ml/alien_ml_rt.c"
#undef main

#include <assert.h>

static char code[64], message[256];
static int primary_tag, side_tag, graph_tag, exec_tag, blas_tag, comm_tag, mod_tag;
#define PRIMARY ((CUstream)&primary_tag)
#define SIDE ((CUstream)&side_tag)
#define COMM ((CUstream)&comm_tag)
#define GRAPH ((CUgraph)&graph_tag)
#define EXEC ((CUgraphExec)&exec_tag)

enum { FAKE_INVALID_VALUE = 1, FAKE_OUT_OF_MEMORY = 2, FAKE_BLAS_INVALID_VALUE = 7 };

static bool primary_pending, side_pending, fail_side_sync, fail_destroy, fail_record;
static bool fail_alloc, fail_large_alloc, fail_blas, fail_capture_mode;
static bool fallback_mode, legacy_pending, comm_pending;
static int device_live, host_live, event_live, exec_destroys, pack_calls, comm_aborts;
static const void *pending_upload;

static CUresult fake_sync(CUstream stream) {
    if (stream == PRIMARY) primary_pending = false;
    if (stream == SIDE) {
        if (fail_side_sync) return FAKE_INVALID_VALUE;
        side_pending = false;
    }
    if (stream == COMM) {
        pending_upload = NULL;
        comm_pending = false;
    }
    if (!stream) legacy_pending = false;
    return CUDA_SUCCESS;
}

static CUresult fake_query(CUstream stream) {
    assert(stream == COMM);
    return comm_pending ? RT_CUDA_ERROR_NOT_READY : CUDA_SUCCESS;
}

static ncclResult_t fake_comm_abort(ncclComm_t comm) {
    assert(comm == (ncclComm_t)&comm_tag);
    ++comm_aborts;
    comm_pending = false;
    return ncclSuccess;
}

static CUresult fake_capture_mode(CUstreamCaptureMode *mode) {
    (void)mode;
    return fail_capture_mode ? FAKE_INVALID_VALUE : CUDA_SUCCESS;
}

static CUresult fake_begin(CUstream stream, CUstreamCaptureMode mode) {
    (void)stream; (void)mode;
    assert(!primary_pending && !side_pending);
    return CUDA_SUCCESS;
}

static CUresult fake_end(CUstream stream, CUgraph *out) {
    (void)stream;
    *out = GRAPH;
    return CUDA_SUCCESS;
}

static CUresult fake_instantiate(CUgraphExec *out, CUgraph g, unsigned long long flags) {
    assert(g == GRAPH && flags == 0);
    *out = EXEC;
    return CUDA_SUCCESS;
}

static CUresult fake_destroy_graph(CUgraph g) {
    assert(g == GRAPH);
    return CUDA_SUCCESS;
}

static CUresult fake_destroy_exec(CUgraphExec ex) {
    assert(ex == EXEC);
    assert(!primary_pending && !side_pending);
    ++exec_destroys;
    return fail_destroy ? FAKE_INVALID_VALUE : CUDA_SUCCESS;
}

static CUresult fake_launch_graph(CUgraphExec ex, CUstream stream) {
    assert(ex == EXEC);
    if (stream == PRIMARY) primary_pending = true;
    if (stream == SIDE) side_pending = true;
    return CUDA_SUCCESS;
}

static CUresult fake_alloc(CUdeviceptr *out, size_t size) {
    if ((fail_alloc && device_live == 3) || (fail_large_alloc && size > (1u << 20))) return FAKE_OUT_OF_MEMORY;
    void *p = malloc(size);
    assert(p);
    *out = (CUdeviceptr)(uintptr_t)p;
    ++device_live;
    return CUDA_SUCCESS;
}

static CUresult fake_free(CUdeviceptr ptr) {
    free((void *)(uintptr_t)ptr);
    --device_live;
    return CUDA_SUCCESS;
}

static CUresult fake_host_alloc(void **out, size_t size, unsigned flags) {
    (void)flags;
    *out = malloc(size);
    assert(*out);
    ++host_live;
    return CUDA_SUCCESS;
}

static CUresult fake_host_free(void *p) {
    assert(p != pending_upload);
    free(p);
    --host_live;
    return CUDA_SUCCESS;
}

static CUresult fake_event_create(CUevent *out, unsigned flags) {
    (void)flags;
    *out = malloc(1);
    assert(*out);
    ++event_live;
    return CUDA_SUCCESS;
}

static CUresult fake_event_destroy(CUevent event) {
    free(event);
    --event_live;
    return CUDA_SUCCESS;
}

static CUresult fake_event_record(CUevent event, CUstream stream) {
    assert(event && stream == COMM && pending_upload);
    return fail_record ? FAKE_INVALID_VALUE : CUDA_SUCCESS;
}

static CUresult fake_upload(CUdeviceptr dst, const void *src, size_t bytes, CUstream stream) {
    (void)dst; (void)bytes;
    assert(!pending_upload && stream == COMM);
    pending_upload = src;
    return CUDA_SUCCESS;
}

static CUresult fake_upload_legacy(CUdeviceptr dst, const void *src, size_t bytes) {
    (void)dst; (void)src; (void)bytes;
    assert(!legacy_pending && !comm_pending);
    legacy_pending = true;
    return CUDA_SUCCESS;
}

static ncclResult_t fake_allreduce(const void *src, void *dst, size_t n, ncclDataType_t dtype,
                                  ncclRedOp_t op, ncclComm_t comm, CUstream stream) {
    (void)src; (void)dst; (void)n; (void)dtype; (void)op; (void)comm; (void)stream;
    return ncclSuccess;
}

static CUresult fake_pack(CUfunction fn, unsigned gx, unsigned gy, unsigned gz,
                          unsigned bx, unsigned by, unsigned bz, unsigned shared,
                          CUstream stream, void **args, void **extra) {
    (void)fn; (void)gx; (void)gy; (void)gz; (void)bx; (void)by; (void)bz; (void)shared;
    (void)stream; (void)args; (void)extra;
    ++pack_calls;
    if (fallback_mode) {
        assert(!legacy_pending);
        comm_pending = true;
        return CUDA_SUCCESS;
    }
    return FAKE_INVALID_VALUE;
}

static cublasStatus_t fake_blas_set(cublasHandle_t handle, CUstream stream) {
    assert(handle == (cublasHandle_t)&blas_tag);
    (void)stream;
    return fail_blas ? FAKE_BLAS_INVALID_VALUE : CUBLAS_STATUS_SUCCESS;
}

static RtState *state_new(void) {
    RtState *st = calloc(1, sizeof(*st));
    assert(st);
    st->is_cuda = st->cu.loaded = true;
    st->cu.stream = PRIMARY;
    st->cu.cuStreamSynchronize = fake_sync;
    st->cu.cuStreamBeginCapture_v2 = fake_begin;
    st->cu.cuStreamEndCapture = fake_end;
    st->cu.cuGraphInstantiateWithFlags = fake_instantiate;
    st->cu.cuGraphDestroy = fake_destroy_graph;
    st->cu.cuGraphExecDestroy = fake_destroy_exec;
    st->cu.cuGraphLaunch = fake_launch_graph;
    st->cu.cuMemAlloc_v2 = fake_alloc;
    st->cu.cuMemFree_v2 = fake_free;
    st->cu.cuEventCreate = fake_event_create;
    st->cu.cuEventDestroy_v2 = fake_event_destroy;
    st->cu.cuEventRecord = fake_event_record;
    st->cu.cuMemcpyHtoDAsync_v2 = fake_upload;
    st->cu.cuLaunchKernel = fake_pack;
    RtCudaStreamsState *ss = rt_streams_ensure(st, code, message, sizeof(message));
    assert(ss);
    ss->stream_used[1] = true;
    ss->streams[1] = SIDE;
    ss->cuMemHostAlloc = fake_host_alloc;
    ss->cuMemFreeHost = fake_host_free;
    return st;
}

static void state_free(RtState *st) {
    rt_cgraph_shutdown_all_prepare(st);
    rt_cgraph_shutdown_all(st);
    rt_cuda_streams_shutdown(st);
    for (int i = 0; i < st->cu_pool_len; ++i) fake_free(st->cu_pool[i].dev_ptr);
    assert(st->active_handles == 0);
    assert(device_live == 0 && host_live == 0 && event_live == 0);
    free(st);
}

static int set_stream(RtState *st, char *id) {
    char *args[] = {"1", "1", "STREAM_SET", id};
    char payload[32];
    return rt_cuda_streams_try_dispatch(st, "STREAM_SET", args, 4, payload, sizeof(payload),
                                        code, message, sizeof(message));
}

static int capture(RtState *st) {
    assert(rt_cgraph_begin(st, code, message, sizeof(message)));
    int slot = rt_alloc_slot(st, DT_F32, 8, NULL, message, sizeof(message));
    assert(slot > 0);
    rt_free_slot_idx(st, slot);
    int id = rt_cgraph_end(st, code, message, sizeof(message));
    assert(id > 0 && st->cu_pool_len == 0 && device_live == 1);
    return id;
}

static void test_graph_free(RtState *st, bool fail) {
    int id = capture(st);
    assert(rt_cgraph_run(st, id, false, 1, false, code, message, sizeof(message)));
    assert(set_stream(st, "1") == 1);
    assert(rt_cgraph_run(st, id, false, 1, false, code, message, sizeof(message)));
    assert(set_stream(st, "0") == 1);
    fail_side_sync = fail;
    assert(rt_cgraph_free(st, id, code, message, sizeof(message)) == !fail);
    if (fail) {
        assert(st->poisoned && !strcmp(code, "ERR_SESSION_POISONED"));
        assert(exec_destroys == 0 && st->cu_pool_len == 0);
        /* Simulate the driver recovering only to allow test teardown. */
        fail_side_sync = st->poisoned = false;
    } else {
        assert(exec_destroys == 1 && st->cu_pool_len == 1);
    }
}

static void test_graph_begin(RtState *st, bool fail) {
    if (fail) {
        side_pending = true;
        fail_side_sync = true;
    } else {
        primary_pending = true;
        assert(set_stream(st, "1") == 1);
    }
    assert(rt_cgraph_begin(st, code, message, sizeof(message)) == !fail);
    if (fail) {
        assert(st->poisoned && !st->cu.is_capturing);
        fail_side_sync = st->poisoned = false;
    } else {
        assert(rt_cgraph_abort_capture(st));
    }
}

static void test_graph_destroy_error(RtState *st, bool mode_error) {
    int id = capture(st);
    if (mode_error) {
        assert(rt_cgraph_begin(st, code, message, sizeof(message)));
        st->cu.cuThreadExchangeStreamCaptureMode = fake_capture_mode;
        fail_capture_mode = true;
    } else {
        fail_destroy = true;
    }
    assert(!rt_cgraph_free(st, id, code, message, sizeof(message)));
    assert(st->poisoned && st->cu_pool_len == 0 && exec_destroys == (mode_error ? 0 : 1));
    fail_capture_mode = fail_destroy = false;
    rt_cgraph_shutdown_all(st);
    assert(exec_destroys == 1); /* Only deferred calls are attempted at shutdown. */
}

static void setup_comm(RtState *st) {
    RtCudaStreamsState *ss = st->streams_state;
    ss->comm_stream = COMM;
    ss->has_comm_stream = true;
    g_dist_groups[1].active = g_dist_groups[1].is_nccl = true;
    g_dist_groups[1].nccl_comm = (ncclComm_t)&comm_tag;
    g_nccl.loaded = true;
}

static void test_graph_comm_timeout(RtState *st) {
    int id = capture(st);
    setup_comm(st);
    g_nccl_p2p.cuStreamQuery = fake_query;
    g_nccl_p2p.ncclCommAbort = fake_comm_abort;
    assert(setenv("ALIEN_ML_NCCL_TIMEOUT_MS", "1", 1) == 0);
    comm_pending = true;
    assert(!rt_cgraph_begin(st, code, message, sizeof(message)));
    assert(!strcmp(code, "ERR_DIST_TIMEOUT") && !st->poisoned && !st->cu.is_capturing);
    assert(!rt_cgraph_free(st, id, code, message, sizeof(message)));
    assert(!strcmp(code, "ERR_DIST_TIMEOUT") && !st->poisoned && st->cu_pool_len == 0);
    assert(comm_aborts == 0 && g_dist_groups[1].nccl_comm == (ncclComm_t)&comm_tag);
    comm_pending = false;
    assert(rt_cgraph_free(st, id, code, message, sizeof(message)));
}

static void test_stream_bind(RtState *st) {
    RtCudaStreamsState *ss = st->streams_state;
    st->cublas.loaded = true;
    st->cublas.handle = (cublasHandle_t)&blas_tag;
    st->cublas.cublasSetStream_v2 = fake_blas_set;
    fail_blas = true;
    assert(set_stream(st, "1") < 0);
    assert(st->cu.stream == PRIMARY && ss->active_sid == 0);
    fail_blas = false;
    assert(set_stream(st, "1") == 1);
    assert(st->cu.stream == SIDE && ss->active_sid == 1);
}

static void test_ring_retry(RtState *st) {
    RtCudaStreamsState *ss = st->streams_state;
    fail_alloc = true;
    assert(!rt_streams_ensure_meta_ring(st, ss, code, message, sizeof(message)));
    fail_alloc = false;
    assert(rt_streams_ensure_meta_ring(st, ss, code, message, sizeof(message)));
    assert(device_live == RT_BUCKET_RING && host_live == RT_BUCKET_RING && event_live == RT_BUCKET_RING);
}

static void test_ring_fence(RtState *st, bool record_error, bool drain_timeout) {
    RtCudaStreamsState *ss = st->streams_state;
    ss->bucket_mod = (CUmodule)&mod_tag;
    setup_comm(st);
    uint64_t h[2];
    for (int i = 0; i < 2; ++i) assert(rt_alloc_slot(st, DT_F32, 4, &h[i], message, sizeof(message)) > 0);
    fail_record = record_error;
    if (drain_timeout) {
        g_nccl_p2p.cuStreamQuery = fake_query;
        g_nccl_p2p.ncclCommAbort = fake_comm_abort;
        comm_pending = true;
        assert(setenv("ALIEN_ML_NCCL_TIMEOUT_MS", "1", 1) == 0);
    }
    assert(!rt_streams_bucket_allreduce_async(st, 1, "sum", 0, 0, 2, h, h,
                                             code, message, sizeof(message)));
    if (drain_timeout) {
        assert(pack_calls == 0 && pending_upload && comm_aborts == 0 && !st->poisoned);
        assert(!rt_streams_bucket_allreduce_async(st, 1, "sum", 0, 0, 2, h, h,
                                                 code, message, sizeof(message)));
        assert(pack_calls == 0 && comm_aborts == 0 && !strcmp(code, "ERR_DIST_TIMEOUT"));
        fake_sync(COMM);
        fail_record = false;
        assert(!rt_streams_bucket_allreduce_async(st, 1, "sum", 0, 0, 2, h, h,
                                                 code, message, sizeof(message)));
        assert(pack_calls == 1 && ss->meta_in_flight[1]);
    } else if (record_error) {
        assert(pack_calls == 0 && !pending_upload && !ss->meta_in_flight[0]);
        assert(!strcmp(code, "ERR_CUDA") && strstr(message, "event record"));
    } else {
        assert(pack_calls == 1 && pending_upload && ss->meta_in_flight[0]);
    }
    for (int i = 0; i < 2; ++i) rt_free_slot_idx(st, rt_handle_slot(h[i]));
}

static void test_ring_fallback(RtState *st) {
    RtCudaStreamsState *ss = st->streams_state;
    ss->bucket_mod = (CUmodule)&mod_tag;
    ss->cuMemHostAlloc = NULL;
    st->cu.cuMemcpyHtoD_v2 = fake_upload_legacy;
    setup_comm(st);
    g_nccl.ncclAllReduce = fake_allreduce;
    fallback_mode = true;
    uint64_t h[2];
    for (int i = 0; i < 2; ++i) assert(rt_alloc_slot(st, DT_F32, 4, &h[i], message, sizeof(message)) > 0);
    for (int i = 0; i <= RT_BUCKET_RING; ++i) {
        assert(rt_streams_bucket_allreduce_async(st, 1, "sum", 0, 0, 2, h, h,
                                                code, message, sizeof(message)));
        assert(!legacy_pending && comm_pending);
    }
    assert(pack_calls == 2 * (RT_BUCKET_RING + 1));
    for (int i = 0; i < 2; ++i) rt_free_slot_idx(st, rt_handle_slot(h[i]));
}

static void test_paged_workspace_retry(RtState *st) {
    RtPagedAttnState *pa = calloc(1, sizeof(*pa));
    assert(pa);
    st->cu.paged_attn = pa;
    assert(rt_pa_ensure_ws(st, pa, 4096, code, message, sizeof(message)));
    fail_large_alloc = true;
    assert(!rt_pa_ensure_ws(st, pa, 2u << 20, code, message, sizeof(message)));
    assert(!strcmp(code, "ERR_OOM") && pa->ws == 0 && device_live == 0);
    assert(rt_pa_ensure_ws(st, pa, 4096, code, message, sizeof(message)));
    assert(pa->ws && pa->ws_bytes >= 4096 && device_live == 1);
    rt_cuda_paged_attn_teardown(st);
}

static void test_rep_history_bound(RtState *st) {
    RtCudaSamplingCtx cx = {0};
    st->cu.sampling = &cx;
    /* Fake large CUDA slots: the launch stub reads no tensor memory. */
    RtSlot x = { .is_cuda = true, .dev_ptr = 256, .dtype = DT_F32, .numel = 16 };
    RtSlot h = { .is_cuda = true, .dev_ptr = 512, .dtype = DT_I32, .numel = INT32_MAX };
    assert(!rt_sampling_rep_penalty(st, &x, &h, 1, 16, INT32_MAX - 254, 1.0f, 0.0f, 0.0f,
                                    code, message, sizeof(message)));
    assert(pack_calls == 0 && !strcmp(code, "ERR_INVALID_ARG"));
    assert(!rt_sampling_rep_penalty(st, &x, &h, 1, 16, INT32_MAX - 255, 1.0f, 0.0f, 0.0f,
                                    code, message, sizeof(message)));
    assert(pack_calls == 1 && !strcmp(code, "ERR_CUDA"));
    st->cu.sampling = NULL;
}

int main(int argc, char **argv) {
    assert(argc == 2);
    RtState *st = state_new();
    if (!strcmp(argv[1], "graph-free")) test_graph_free(st, false);
    else if (!strcmp(argv[1], "graph-free-sync-error")) test_graph_free(st, true);
    else if (!strcmp(argv[1], "graph-begin")) test_graph_begin(st, false);
    else if (!strcmp(argv[1], "graph-begin-sync-error")) test_graph_begin(st, true);
    else if (!strcmp(argv[1], "graph-destroy-error")) test_graph_destroy_error(st, false);
    else if (!strcmp(argv[1], "graph-capture-mode-error")) test_graph_destroy_error(st, true);
    else if (!strcmp(argv[1], "graph-comm-timeout")) test_graph_comm_timeout(st);
    else if (!strcmp(argv[1], "stream-bind")) test_stream_bind(st);
    else if (!strcmp(argv[1], "ring-retry")) test_ring_retry(st);
    else if (!strcmp(argv[1], "ring-pack-error")) test_ring_fence(st, false, false);
    else if (!strcmp(argv[1], "ring-event-error")) test_ring_fence(st, true, false);
    else if (!strcmp(argv[1], "ring-event-timeout")) test_ring_fence(st, true, true);
    else if (!strcmp(argv[1], "ring-pageable-fallback")) test_ring_fallback(st);
    else if (!strcmp(argv[1], "paged-workspace-retry")) test_paged_workspace_retry(st);
    else if (!strcmp(argv[1], "rep-history-bound")) test_rep_history_bound(st);
    else assert(!"unknown test case");
    state_free(st);
    return 0;
}
