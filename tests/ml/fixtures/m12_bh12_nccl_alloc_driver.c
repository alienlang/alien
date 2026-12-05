/* Driver fault injection for NCCL P2P error recovery, the CUDA device pool, stream release
 * and the paged-attention workspace. Build as one translation unit so the cases exercise the
 * daemon's real static helpers. Every check keeps its side effects outside assert() so the
 * fixture stays meaningful under -DNDEBUG (CHECK aborts in every build mode). */
#define main alien_ml_rt_main
#include "../../../ext/ml/alien_ml_rt.c"
#undef main

#define CHECK(cond)                                                                    \
    do {                                                                               \
        if (!(cond)) {                                                                 \
            fprintf(stderr, "%s:%d: CHECK failed: %s\n", __FILE__, __LINE__, #cond);   \
            abort();                                                                   \
        }                                                                              \
    } while (0)

static char code[64], message[256];
static int primary_tag, side_tag, comm_tag, blas_tag, nccl_tag;
#define PRIMARY ((CUstream)&primary_tag)
#define SIDE ((CUstream)&side_tag)
#define COMM ((CUstream)&comm_tag)
#define BLAS ((cublasHandle_t)&blas_tag)
#define PG_COMM ((ncclComm_t)&nccl_tag)

enum { FAKE_INVALID_VALUE = 1, FAKE_OUT_OF_MEMORY = 2, FAKE_BLAS_INVALID_VALUE = 7, FAKE_NCCL_ERROR = 3 };

/* Driver state: per-stream pending work, live resources and injected failures. */
static bool primary_pending, side_pending, comm_pending;
static bool fail_primary_sync, fail_side_sync, fail_blas, fail_next_alloc, fail_group_end, fail_init_rank;
static bool legacy_htod_used, blas_destroyed, side_destroyed, abort_requested;
static bool streams_wait_comm; /* default/user streams wait on a comm-stream event */
static int device_live, stream_destroys, comm_aborts, comm_live, query_calls;
static int primary_busy_queries; /* NOT_READY answers left for PRIMARY when not aborted */
static CUstream blas_bound;
static ncclComm_t split_comm;

static CUresult fake_sync(CUstream s) {
    /* Syncing a stream that waits on busy comm work would block on the peer forever. */
    if ((s == PRIMARY || s == SIDE) && streams_wait_comm) CHECK(!comm_pending);
    if (s == PRIMARY) {
        if (fail_primary_sync) return FAKE_INVALID_VALUE;
        primary_pending = false;
    }
    if (s == SIDE) {
        if (fail_side_sync) return FAKE_INVALID_VALUE;
        side_pending = false;
    }
    if (s == COMM) comm_pending = false;
    return CUDA_SUCCESS;
}

static CUresult fake_query(CUstream s) {
    ++query_calls;
    if (s == COMM) return comm_pending ? RT_CUDA_ERROR_NOT_READY : CUDA_SUCCESS;
    CHECK(s == PRIMARY);
    if (!primary_pending) return CUDA_SUCCESS;
    if (abort_requested || primary_busy_queries == 0) {
        primary_pending = false;
        return CUDA_SUCCESS;
    }
    if (primary_busy_queries > 0) --primary_busy_queries; /* -1: busy until aborted */
    return RT_CUDA_ERROR_NOT_READY;
}

static CUresult fake_alloc(CUdeviceptr *out, size_t size) {
    if (fail_next_alloc) {
        fail_next_alloc = false;
        return FAKE_OUT_OF_MEMORY;
    }
    void *p = calloc(1, size);
    CHECK(p != NULL);
    *out = (CUdeviceptr)(uintptr_t)p;
    ++device_live;
    return CUDA_SUCCESS;
}

/* A block may only return to the driver once no stream can still touch it. */
static CUresult fake_free(CUdeviceptr p) {
    CHECK(!primary_pending && !side_pending && !comm_pending);
    free((void *)(uintptr_t)p);
    --device_live;
    return CUDA_SUCCESS;
}

static CUresult fake_htod(CUdeviceptr dst, const void *src, size_t n) {
    legacy_htod_used = true;
    memcpy((void *)(uintptr_t)dst, src, n);
    return CUDA_SUCCESS;
}

static CUresult fake_htod_async(CUdeviceptr dst, const void *src, size_t n, CUstream s) {
    CHECK(s == PRIMARY || s == SIDE);
    memcpy((void *)(uintptr_t)dst, src, n);
    return CUDA_SUCCESS;
}

static CUresult fake_dtoh(void *dst, CUdeviceptr src, size_t n) {
    memcpy(dst, (const void *)(uintptr_t)src, n);
    return CUDA_SUCCESS;
}

static CUresult fake_stream_destroy(CUstream s) {
    if (s == SIDE) {
        /* cuBLAS must never be left bound to a destroyed stream. */
        CHECK(blas_destroyed || blas_bound != SIDE);
        side_destroyed = true;
    }
    ++stream_destroys;
    return CUDA_SUCCESS;
}

static cublasStatus_t fake_blas_set(cublasHandle_t h, CUstream s) {
    CHECK(h == BLAS);
    if (fail_blas) return FAKE_BLAS_INVALID_VALUE;
    blas_bound = s;
    return CUBLAS_STATUS_SUCCESS;
}

static cublasStatus_t fake_blas_destroy(cublasHandle_t h) {
    CHECK(h == BLAS);
    blas_destroyed = true;
    return CUBLAS_STATUS_SUCCESS;
}

static ncclResult_t fake_group_start(void) { return ncclSuccess; }

static ncclResult_t fake_group_end(void) {
    /* The failing group end already launched part of the group on the session stream. */
    if (fail_group_end) {
        primary_pending = true;
        return FAKE_NCCL_ERROR;
    }
    return ncclSuccess;
}

static ncclResult_t fake_send(const void *b, size_t n, ncclDataType_t dt, int peer, ncclComm_t c, CUstream s) {
    (void)b; (void)n; (void)dt; (void)peer;
    CHECK(c == PG_COMM && s == PRIMARY);
    return ncclSuccess;
}

static ncclResult_t fake_recv(void *b, size_t n, ncclDataType_t dt, int peer, ncclComm_t c, CUstream s) {
    (void)b; (void)n; (void)dt; (void)peer;
    CHECK(c == PG_COMM && s == PRIMARY);
    return ncclSuccess;
}

static ncclResult_t fake_comm_abort(ncclComm_t c) {
    ++comm_aborts;
    abort_requested = true;
    if (c == split_comm && split_comm) {
        free(split_comm);
        split_comm = NULL;
        --comm_live;
    }
    return ncclSuccess;
}

/* In-place world-size-1 all-gather: the contribution is already in place. */
static ncclResult_t fake_allgather(const void *sb, void *rb, size_t n, ncclDataType_t dt, ncclComm_t c, CUstream s) {
    (void)sb; (void)rb; (void)n; (void)dt;
    CHECK(c == PG_COMM && s == PRIMARY);
    primary_pending = true;
    return ncclSuccess;
}

static ncclResult_t fake_unique_id(ncclUniqueId *u) {
    memset(u, 0x5a, sizeof(*u));
    return ncclSuccess;
}

static ncclResult_t fake_init_rank(ncclComm_t *out, int n, ncclUniqueId uid, int rank) {
    (void)uid;
    CHECK(n == 1 && rank == 0);
    split_comm = (ncclComm_t)malloc(16);
    CHECK(split_comm != NULL);
    ++comm_live;
    *out = split_comm;
    return fail_init_rank ? FAKE_NCCL_ERROR : ncclSuccess;
}

static RtState *state_new(void) {
    RtState *st = calloc(1, sizeof(*st));
    CHECK(st != NULL);
    st->is_cuda = st->cu.loaded = true;
    st->cu.stream = PRIMARY;
    st->cu.cuStreamSynchronize = fake_sync;
    st->cu.cuMemAlloc_v2 = fake_alloc;
    st->cu.cuMemFree_v2 = fake_free;
    st->cu.cuMemcpyHtoD_v2 = fake_htod;
    st->cu.cuMemcpyHtoDAsync_v2 = fake_htod_async;
    st->cu.cuMemcpyDtoH_v2 = fake_dtoh;
    st->cu.cuStreamDestroy_v2 = fake_stream_destroy;
    RtCudaStreamsState *ss = rt_streams_ensure(st, code, message, sizeof(message));
    CHECK(ss != NULL);
    ss->stream_used[1] = true;
    ss->streams[1] = SIDE;
    /* Optional NCCL and driver entry points are injected, never dlsym'd. */
    g_nccl_p2p.tried = g_nccl_p2p.cu_tried = g_nccl_p2p.p2p_ok = true;
    g_nccl_p2p.cuStreamQuery = fake_query;
    g_nccl_p2p.ncclCommAbort = fake_comm_abort;
    g_nccl_p2p.ncclGroupStart = fake_group_start;
    g_nccl_p2p.ncclGroupEnd = fake_group_end;
    g_nccl_p2p.ncclSend = fake_send;
    g_nccl_p2p.ncclRecv = fake_recv;
    g_nccl.loaded = true;
    g_nccl.ncclAllGather = fake_allgather;
    g_nccl.ncclGetUniqueId = fake_unique_id;
    g_nccl.ncclCommInitRank = fake_init_rank;
    return st;
}

static void state_free(RtState *st) {
    st->poisoned = false; /* Simulate the driver recovering only so teardown can run. */
    primary_pending = side_pending = comm_pending = false;
    fail_primary_sync = fail_side_sync = false;
    rt_cuda_streams_shutdown(st);
    for (int i = 0; i < st->cu_pool_len; ++i) fake_free(st->cu_pool[i].dev_ptr);
    st->cu_pool_len = 0;
    CHECK(st->active_handles == 0);
    CHECK(device_live == 0 && comm_live == 0);
    free(st);
}

static int stream_verb(RtState *st, const char *verb, char *id) {
    char *args[] = {"1", "1", (char *)verb, id};
    char payload[32];
    return rt_cuda_streams_try_dispatch(st, verb, args, 4, payload, sizeof(payload), code, message, sizeof(message));
}

static void bind_blas(RtState *st) {
    st->cublas.loaded = true;
    st->cublas.handle = BLAS;
    st->cublas.cublasSetStream_v2 = fake_blas_set;
    st->cublas.cublasDestroy_v2 = fake_blas_destroy;
    blas_bound = PRIMARY;
}

static RtPagedAttnState *paged_state(RtState *st) {
    RtPagedAttnState *pa = calloc(1, sizeof(*pa));
    CHECK(pa != NULL);
    st->cu.paged_attn = pa;
    bool ok = rt_pa_ensure_ws(st, pa, 4096, code, message, sizeof(message));
    CHECK(ok && pa->ws != 0 && device_live == 1);
    return pa;
}

/* Rev-BH5: an old workspace last used by a decode on a side stream is freed only after
 * every stream drained, not just the selected one. */
static void test_paged_ws_side_stream(RtState *st) {
    RtPagedAttnState *pa = paged_state(st);
    side_pending = true;
    bool ok = rt_pa_ensure_ws(st, pa, 2u << 20, code, message, sizeof(message));
    CHECK(ok && !side_pending && pa->ws_bytes >= (2u << 20) && device_live == 1);
    rt_cuda_paged_attn_teardown(st);
}

/* Rev-BH5: a failed drain poisons the session and keeps the old workspace. */
static void test_paged_ws_sync_error(RtState *st, bool side) {
    RtPagedAttnState *pa = paged_state(st);
    CUdeviceptr old = pa->ws;
    if (side) side_pending = fail_side_sync = true;
    else primary_pending = fail_primary_sync = true;
    bool ok = rt_pa_ensure_ws(st, pa, 2u << 20, code, message, sizeof(message));
    CHECK(!ok && st->poisoned && !strcmp(code, "ERR_SESSION_POISONED"));
    CHECK(pa->ws == old && device_live == 1);
    fail_primary_sync = fail_side_sync = false;
    primary_pending = side_pending = false;
    rt_cuda_paged_attn_teardown(st);
}

/* A comm-stream timeout keeps the workspace and leaves the session usable for a retry. */
static void test_paged_ws_comm_timeout(RtState *st) {
    RtPagedAttnState *pa = paged_state(st);
    RtCudaStreamsState *ss = st->streams_state;
    ss->comm_stream = COMM;
    ss->has_comm_stream = true;
    g_dist_groups[1].active = g_dist_groups[1].is_nccl = true;
    g_dist_groups[1].nccl_comm = PG_COMM;
    g_dist_groups[1].send_fd = g_dist_groups[1].recv_fd = -1;
    CHECK(setenv("ALIEN_ML_NCCL_TIMEOUT_MS", "1", 1) == 0);
    comm_pending = true;
    bool ok = rt_pa_ensure_ws(st, pa, 2u << 20, code, message, sizeof(message));
    CHECK(!ok && !st->poisoned && !strcmp(code, "ERR_DIST_TIMEOUT") && device_live == 1 && comm_aborts == 0);
    comm_pending = false;
    ok = rt_pa_ensure_ws(st, pa, 2u << 20, code, message, sizeof(message));
    CHECK(ok && device_live == 1);
    rt_cuda_paged_attn_teardown(st);
    memset(&g_dist_groups[1], 0, sizeof(g_dist_groups[1]));
}

/* Rev-BH5: STREAM_FREE of the selected stream keeps the stream when cuBLAS cannot be rebound. */
static void test_stream_free_blas(RtState *st) {
    RtCudaStreamsState *ss = st->streams_state;
    bind_blas(st);
    CHECK(stream_verb(st, "STREAM_SET", "1") == 1);
    CHECK(st->cu.stream == SIDE && blas_bound == SIDE);
    fail_blas = true;
    CHECK(stream_verb(st, "STREAM_FREE", "1") < 0);
    CHECK(!strcmp(code, "ERR_CUDA") && !side_destroyed && stream_destroys == 0);
    CHECK(ss->stream_used[1] && ss->streams[1] == SIDE && ss->active_sid == 1 && st->cu.stream == SIDE);
    fail_blas = false;
    CHECK(stream_verb(st, "STREAM_FREE", "1") == 1);
    CHECK(side_destroyed && !ss->stream_used[1] && st->cu.stream == PRIMARY && blas_bound == PRIMARY);
    st->cublas.loaded = false;
}

/* Shutdown with an unbindable cuBLAS handle destroys cuBLAS before its side stream. */
static void test_shutdown_blas(RtState *st) {
    bind_blas(st);
    CHECK(stream_verb(st, "STREAM_SET", "1") == 1);
    fail_blas = true;
    side_pending = true;
    rt_cuda_streams_shutdown(st);
    CHECK(blas_destroyed && side_destroyed && !side_pending && !st->cublas.loaded);
    fail_blas = false;
}

/* Pool drain on OOM frees cached blocks only after every stream drained. */
static void test_alloc_oom_drain(RtState *st) {
    int slot = rt_alloc_slot(st, DT_F32, 64, NULL, message, sizeof(message));
    CHECK(slot > 0);
    rt_free_slot_idx(st, slot);
    CHECK(st->cu_pool_len == 1 && device_live == 1);
    side_pending = true; /* the cached block was last written on stream 1 */
    fail_next_alloc = true;
    slot = rt_alloc_slot(st, DT_F32, 4096, NULL, message, sizeof(message));
    CHECK(slot > 0 && st->cu_pool_len == 0 && device_live == 1 && !side_pending);
    rt_free_slot_idx(st, slot);
}

static void setup_comm_group(RtState *st) {
    RtCudaStreamsState *ss = st->streams_state;
    ss->comm_stream = COMM;
    ss->has_comm_stream = true;
    g_dist_groups[1].active = g_dist_groups[1].is_nccl = true;
    g_dist_groups[1].nccl_comm = PG_COMM;
    g_dist_groups[1].send_fd = g_dist_groups[1].recv_fd = -1;
    CHECK(setenv("ALIEN_ML_NCCL_TIMEOUT_MS", "1", 1) == 0);
}

/* A free with a full pool releases the block only after the default and user streams drained. */
static void test_free_pool_full(RtState *st) {
    CUdeviceptr p = 0;
    CHECK(fake_alloc(&p, 256) == CUDA_SUCCESS);
    st->cu_pool_len = RT_MAX_POOL; /* entries are zero placeholders */
    side_pending = true;
    rt_cuda_free_dev(st, p, 256);
    CHECK(!st->poisoned && !side_pending && device_live == 0);
    st->cu_pool_len = 0;
}

/* A busy comm stream parks pool-full frees (no stall, no poison, no comm wait); the parked
 * list grows past any fixed size and is released once the comm stream is idle. */
static void test_free_pool_full_comm(RtState *st, int n) {
    RtCudaStreamsState *ss = st->streams_state;
    setup_comm_group(st);
    st->cu_pool_len = RT_MAX_POOL;
    comm_pending = true;
    for (int i = 0; i < n; ++i) {
        CUdeviceptr b = 0;
        CHECK(fake_alloc(&b, 256) == CUDA_SUCCESS);
        int q0 = query_calls;
        rt_cuda_free_dev(st, b, 256);
        /* One non-blocking query per free: never the bounded wait loop. */
        CHECK(query_calls == q0 + 1);
        CHECK(!st->poisoned && device_live == i + 1 && comm_aborts == 0);
    }
    CHECK(ss->n_parked == n);
    comm_pending = false;
    CUdeviceptr last = 0;
    CHECK(fake_alloc(&last, 256) == CUDA_SUCCESS);
    rt_cuda_free_dev(st, last, 256);
    CHECK(!st->poisoned && ss->n_parked == 0 && device_live == 0);
    st->cu_pool_len = 0;
    memset(&g_dist_groups[1], 0, sizeof(g_dist_groups[1]));
}

/* The comm stream is queried before any default/user stream sync: those streams may wait on
 * its events, so syncing them first would hang on a dead peer instead of parking. */
static void test_free_pool_full_event_wait(RtState *st) {
    setup_comm_group(st);
    st->cu_pool_len = RT_MAX_POOL;
    comm_pending = streams_wait_comm = true;
    side_pending = true;
    CUdeviceptr p = 0;
    CHECK(fake_alloc(&p, 256) == CUDA_SUCCESS);
    rt_cuda_free_dev(st, p, 256);
    CHECK(!st->poisoned && device_live == 1 && ((RtCudaStreamsState *)st->streams_state)->n_parked == 1);
    comm_pending = false;
    CUdeviceptr q = 0;
    CHECK(fake_alloc(&q, 256) == CUDA_SUCCESS);
    rt_cuda_free_dev(st, q, 256);
    CHECK(!side_pending && device_live == 0);
    streams_wait_comm = false;
    st->cu_pool_len = 0;
    memset(&g_dist_groups[1], 0, sizeof(g_dist_groups[1]));
}

/* OOM recovery reclaims parked blocks even when the pool itself is empty. */
static void test_alloc_oom_parked(RtState *st) {
    setup_comm_group(st);
    st->cu_pool_len = RT_MAX_POOL;
    comm_pending = true;
    CUdeviceptr p = 0;
    CHECK(fake_alloc(&p, 256) == CUDA_SUCCESS);
    rt_cuda_free_dev(st, p, 256);
    CHECK(device_live == 1 && rt_streams_has_parked(st));
    st->cu_pool_len = 0;
    comm_pending = false;
    fail_next_alloc = true;
    int slot = rt_alloc_slot(st, DT_F32, 64, NULL, message, sizeof(message));
    CHECK(slot > 0 && !rt_streams_has_parked(st) && device_live == 1);
    rt_free_slot_idx(st, slot);
    memset(&g_dist_groups[1], 0, sizeof(g_dist_groups[1]));
}

/* A failed stream sync during shutdown poisons, so parked blocks are kept, not freed. */
static void test_shutdown_sync_error(RtState *st, bool side) {
    setup_comm_group(st);
    st->cu_pool_len = RT_MAX_POOL;
    comm_pending = true;
    CUdeviceptr p = 0;
    CHECK(fake_alloc(&p, 256) == CUDA_SUCCESS);
    rt_cuda_free_dev(st, p, 256);
    CHECK(device_live == 1);
    st->cu_pool_len = 0;
    comm_pending = false;
    if (side) fail_side_sync = true;
    else fail_primary_sync = true;
    rt_cuda_streams_shutdown(st);
    CHECK(st->poisoned && device_live == 1);
    fail_side_sync = fail_primary_sync = false;
    fake_free(p);
    memset(&g_dist_groups[1], 0, sizeof(g_dist_groups[1]));
}

/* A poisoned session never frees a pool-full block (a hung stream may still use it). */
static void test_free_pool_full_poisoned(RtState *st) {
    CUdeviceptr p = 0;
    CHECK(fake_alloc(&p, 256) == CUDA_SUCCESS);
    st->cu_pool_len = RT_MAX_POOL;
    st->poisoned = true;
    side_pending = true;
    rt_cuda_free_dev(st, p, 256);
    CHECK(device_live == 1);
    side_pending = false;
    fake_free(p);
    st->cu_pool_len = 0;
}

/* Shutdown releases parked blocks once the comm stream drained. */
static void test_parked_shutdown(RtState *st) {
    setup_comm_group(st);
    st->cu_pool_len = RT_MAX_POOL;
    comm_pending = true;
    CUdeviceptr p = 0;
    CHECK(fake_alloc(&p, 256) == CUDA_SUCCESS);
    rt_cuda_free_dev(st, p, 256);
    CHECK(device_live == 1 && ((RtCudaStreamsState *)st->streams_state)->n_parked == 1);
    st->cu_pool_len = 0;
    comm_pending = false;
    rt_cuda_streams_shutdown(st);
    CHECK(device_live == 0);
    memset(&g_dist_groups[1], 0, sizeof(g_dist_groups[1]));
}

static void setup_pg(int world) {
    RtDistGroup *pg = &g_dist_groups[2];
    memset(pg, 0, sizeof(*pg));
    pg->active = pg->is_nccl = true;
    pg->pg_id = 2;
    pg->rank = 0;
    pg->world_size = world;
    pg->timeout_ms = 5000;
    pg->send_fd = pg->recv_fd = -1;
    pg->nccl_comm = PG_COMM;
}

/* A failing ncclGroupEnd may have launched part of the group: the communicator is aborted
 * and the stream drained before the receive buffer goes back to the pool. */
static void test_group_end_drain(RtState *st) {
    setup_pg(2);
    uint64_t in_h = 0, out_h = 0;
    int in = rt_alloc_slot(st, DT_F32, 16, &in_h, message, sizeof(message));
    CHECK(in > 0);
    fail_group_end = true;
    primary_busy_queries = -1; /* busy until aborted */
    bool ok = rt_nccl_sendrecv(st, 2, 1, in_h, 1, DT_F32, 16, &out_h, code, message, sizeof(message));
    CHECK(!ok && out_h == 0 && !strcmp(code, "ERR_DIST_NCCL"));
    CHECK(comm_aborts == 1 && g_dist_groups[2].nccl_comm == NULL && !primary_pending && !st->poisoned);
    CHECK(st->active_handles == 1);
    rt_free_slot_idx(st, in);
    fail_group_end = false;
    memset(&g_dist_groups[2], 0, sizeof(g_dist_groups[2]));
}

/* A huge (or out-of-range) ALIEN_ML_NCCL_TIMEOUT_MS must not overflow the deadline and
 * turn a healthy wait into an immediate timeout + communicator abort. */
static void test_wait_timeout_overflow(RtState *st, const char *ov) {
    setup_pg(2);
    CHECK(setenv("ALIEN_ML_NCCL_TIMEOUT_MS", ov, 1) == 0);
    primary_pending = true;
    primary_busy_queries = 300;
    bool ok = rt_nccl_wait(st, &g_dist_groups[2], "test", code, message, sizeof(message));
    CHECK(ok && comm_aborts == 0 && !primary_pending && g_dist_groups[2].nccl_comm == PG_COMM);
    memset(&g_dist_groups[2], 0, sizeof(g_dist_groups[2]));
}

/* DIST_SPLIT: a failing ncclCommInitRank that still hands back a communicator must not leak it;
 * scratch uploads are ordered on the session stream rather than the legacy stream. */
static void test_split_init_fail(RtState *st, bool fail) {
    setup_pg(1);
    fail_init_rank = fail;
    int sub_rank = -1, sub_world = 0;
    bool ok = rt_nccl_split(st, 2, 3, 0, 0, &sub_rank, &sub_world, code, message, sizeof(message));
    CHECK(!legacy_htod_used && st->active_handles == 0);
    if (fail) {
        CHECK(!ok && !strcmp(code, "ERR_DIST_NCCL") && comm_live == 0 && !g_dist_groups[3].active);
    } else {
        CHECK(ok && sub_rank == 0 && sub_world == 1 && g_dist_groups[3].active && comm_live == 1);
        CHECK(g_dist_groups[3].nccl_comm == split_comm);
        free(split_comm);
        split_comm = NULL;
        --comm_live;
    }
    fail_init_rank = false;
    memset(&g_dist_groups[2], 0, sizeof(g_dist_groups[2]));
    memset(&g_dist_groups[3], 0, sizeof(g_dist_groups[3]));
}

static CUresult fake_begin(CUstream s, CUstreamCaptureMode m) { (void)s; (void)m; return CUDA_SUCCESS; }
static CUresult fake_end(CUstream s, CUgraph *g) { (void)s; *g = NULL; return CUDA_SUCCESS; }
static CUresult fake_inst(CUgraphExec *e, CUgraph g, unsigned long long f) { (void)g; (void)f; *e = NULL; return CUDA_SUCCESS; }
static CUresult fake_launch(CUgraphExec e, CUstream s) { (void)e; (void)s; return CUDA_SUCCESS; }
static CUresult fake_exec_destroy(CUgraphExec e) { (void)e; return CUDA_SUCCESS; }
static CUresult fake_graph_destroy(CUgraph g) { (void)g; return CUDA_SUCCESS; }
static CUresult fake_dtod_async(CUdeviceptr d, CUdeviceptr s, size_t n, CUstream st) {
    (void)d; (void)s; (void)n; (void)st;
    return CUDA_SUCCESS;
}

/* Compiled-plan graphs replay through cuMemcpyDtoDAsync_v2: a driver without that optional
 * symbol keeps CUDA Graph support for CGRAPH_BEGIN but never enables plan graphs. */
static void test_plan_graph_needs_dtod(RtState *st) {
    st->cu.cuStreamBeginCapture_v2 = fake_begin;
    st->cu.cuStreamEndCapture = fake_end;
    st->cu.cuGraphInstantiateWithFlags = fake_inst;
    st->cu.cuGraphLaunch = fake_launch;
    st->cu.cuGraphExecDestroy = fake_exec_destroy;
    st->cu.cuGraphDestroy = fake_graph_destroy;
    st->cu.cuMemcpyDtoDAsync_v2 = NULL;
    CHECK(rt_cgraph_supported(st) && !rt_cgraph_plan_supported(st));
    st->cu.cuMemcpyDtoDAsync_v2 = fake_dtod_async;
    CHECK(rt_cgraph_plan_supported(st));
}

int main(int argc, char **argv) {
    CHECK(argc == 2);
    RtState *st = state_new();
    const char *t = argv[1];
    if (!strcmp(t, "paged-ws-side-stream")) test_paged_ws_side_stream(st);
    else if (!strcmp(t, "paged-ws-sync-error")) test_paged_ws_sync_error(st, false);
    else if (!strcmp(t, "paged-ws-side-sync-error")) test_paged_ws_sync_error(st, true);
    else if (!strcmp(t, "paged-ws-comm-timeout")) test_paged_ws_comm_timeout(st);
    else if (!strcmp(t, "stream-free-blas")) test_stream_free_blas(st);
    else if (!strcmp(t, "shutdown-blas")) test_shutdown_blas(st);
    else if (!strcmp(t, "alloc-oom-drain")) test_alloc_oom_drain(st);
    else if (!strcmp(t, "free-pool-full")) test_free_pool_full(st);
    else if (!strcmp(t, "free-pool-full-comm-busy")) test_free_pool_full_comm(st, 3);
    else if (!strcmp(t, "free-pool-full-parked-grows")) test_free_pool_full_comm(st, 300);
    else if (!strcmp(t, "free-pool-full-event-wait")) test_free_pool_full_event_wait(st);
    else if (!strcmp(t, "alloc-oom-parked")) test_alloc_oom_parked(st);
    else if (!strcmp(t, "shutdown-side-sync-error")) test_shutdown_sync_error(st, true);
    else if (!strcmp(t, "shutdown-default-sync-error")) test_shutdown_sync_error(st, false);
    else if (!strcmp(t, "free-pool-full-poisoned")) test_free_pool_full_poisoned(st);
    else if (!strcmp(t, "parked-shutdown")) test_parked_shutdown(st);
    else if (!strcmp(t, "nccl-group-end-drain")) test_group_end_drain(st);
    else if (!strcmp(t, "nccl-timeout-huge")) test_wait_timeout_overflow(st, "9223372036854775807");
    else if (!strcmp(t, "nccl-timeout-erange")) test_wait_timeout_overflow(st, "99999999999999999999999");
    else if (!strcmp(t, "split-init-fail")) test_split_init_fail(st, true);
    else if (!strcmp(t, "split-ok")) test_split_init_fail(st, false);
    else if (!strcmp(t, "plan-graph-needs-dtod")) test_plan_graph_needs_dtod(st);
    else CHECK(!"unknown test case");
    state_free(st);
    return 0;
}
