/* R16 unit test for PLAN_RUN CUDA Graph failure handling (ext/ml/rt_plan.h) and cuBLASLt buffer
 * liveness under plan graphs (ext/ml/rt_cublaslt.h). Built and run by tests/ml/m12_gpu_plan_recsys_test.aln.
 *
 * The daemon source is compiled in (its main renamed). Scenario "lt" drives the cuBLASLt buffer table
 * with counting allocator stubs; every other scenario starts an in-process mock CUDA session
 * (argv[2] = mock_libcuda.so, argv[3] = mock_libcublas.so) and wraps cuGraphLaunch, cuLaunchKernel and
 * cuMemcpyDtoDAsync_v2 to inject faults and count eager kernel launches after a graph launch:
 *   lt          a live PLAN_RUN graph keeps a freed stream's workspace and older transpose scratch, and
 *               destroying that graph reaps them (HIGH-2).
 *   replay      replay cuGraphLaunch of an in-place TBE plan fails after running: poisoned, no eager rerun.
 *   first       the first launch after capture fails the same way: poisoned, not a retryable ERR_CUDA.
 *   copy        a replay output copy fails after the launch: poisoned, no eager rerun.
 *   slots       a replay with a full slot table fails with ERR_OOM before launching (tables untouched,
 *               graph kept); the next run replays and applies the update once (MEDIUM-3).
 *   pure        a graph that only writes plan buffers still falls back to eager on a failed launch. */
#define main alien_ml_rt_daemon_main
#include "alien_ml_rt.c"
#undef main

#include <sys/socket.h>

#define R16_CHECK(cond)                                                            \
    do {                                                                           \
        if (!(cond)) {                                                             \
            fprintf(stderr, "R16_UNIT FAILED line %d: %s\n", __LINE__, #cond);     \
            return 1;                                                              \
        }                                                                          \
    } while (0)

/* ---- scenario "lt": counting allocator stubs (no CUDA library) ---- */

static long g_live_allocs;

static CUresult r16_alloc(CUdeviceptr *ptr, size_t bytes) {
    void *p = malloc(bytes ? bytes : 1);
    if (!p) return 2;
    *ptr = (CUdeviceptr)(uintptr_t)p;
    g_live_allocs++;
    return CUDA_SUCCESS;
}

static CUresult r16_free(CUdeviceptr ptr) {
    if (ptr) {
        free((void *)(uintptr_t)ptr);
        g_live_allocs--;
    }
    return CUDA_SUCCESS;
}

static CUresult r16_sync(CUstream stream) {
    (void)stream;
    return CUDA_SUCCESS;
}

static CUresult r16_exec_destroy(CUgraphExec exec) {
    (void)exec;
    return CUDA_SUCCESS;
}

static cublasStatus_t r16_transform_destroy(RtLtTransform t) {
    (void)t;
    return CUBLAS_STATUS_SUCCESS;
}

static int scenario_lt(void) {
    RtState *st = (RtState *)calloc(1, sizeof(RtState));
    struct RtCublasLt *lt = (struct RtCublasLt *)calloc(1, sizeof(struct RtCublasLt));
    RtCompiledPlan *pl = (RtCompiledPlan *)calloc(1, sizeof(RtCompiledPlan));
    R16_CHECK(st && lt && pl);
    char err[256];
    st->is_cuda = true;
    st->cu.loaded = true;
    st->cu.cuMemAlloc_v2 = r16_alloc;
    st->cu.cuMemFree_v2 = r16_free;
    st->cu.cuStreamSynchronize = r16_sync;
    st->cu.cuGraphExecDestroy = r16_exec_destroy;
    st->cublaslt = lt;
    lt->transpose = (RtLtTransform)(uintptr_t)0x10;
    lt->transform_destroy = r16_transform_destroy;
    st->plans[1] = pl;
    CUstream s1 = (CUstream)(uintptr_t)0x1000, s2 = (CUstream)(uintptr_t)0x2000;

    /* No graph: a freed stream's workspace is released at once. */
    st->cu.stream = s1;
    R16_CHECK(rt_lt_stream_bufs(st, err, sizeof(err)) != NULL && g_live_allocs == 1);
    R16_CHECK(!rt_lt_graphs_live(st));
    rt_cublaslt_on_stream_free(st, s1);
    R16_CHECK(lt->n_bufs == 0 && lt->n_retired == 0 && g_live_allocs == 0);

    /* A captured PLAN_RUN graph counts as live: the workspace it may replay against is retired. */
    st->cu.stream = s1;
    R16_CHECK(rt_lt_stream_bufs(st, err, sizeof(err)) != NULL && g_live_allocs == 1);
    pl->cg_exec = (CUgraphExec)(uintptr_t)0x77;
    R16_CHECK(rt_lt_graphs_live(st));
    rt_cublaslt_on_stream_free(st, s1);
    R16_CHECK(lt->n_bufs == 0 && lt->n_retired == 1 && g_live_allocs == 1);
    /* Reaping is refused while the plan graph lives. */
    rt_cublaslt_reap_retired(st);
    R16_CHECK(lt->n_retired == 1 && g_live_allocs == 1);

    /* Growing transpose scratch keeps the older generation while the plan graph lives. */
    st->cu.stream = s2;
    RtLtStreamBufs *b2 = rt_lt_stream_bufs(st, err, sizeof(err));
    R16_CHECK(b2 != NULL && g_live_allocs == 2);
    R16_CHECK(rt_lt_prepare_transpose(st, b2, 4096, err, sizeof(err)) && g_live_allocs == 3);
    R16_CHECK(rt_lt_prepare_transpose(st, b2, 65536, err, sizeof(err)) && g_live_allocs == 4);
    R16_CHECK(b2->scratch && b2->scratch->previous != NULL);

    /* Destroying the plan graph reaps the retired workspace; shutdown frees the rest. */
    rt_plan_cg_destroy(st, pl);
    R16_CHECK(pl->cg_exec == NULL && !rt_lt_graphs_live(st));
    R16_CHECK(lt->n_retired == 0 && g_live_allocs == 3);
    rt_cublaslt_shutdown(st);
    R16_CHECK(st->cublaslt == NULL && g_live_allocs == 0);
    st->plans[1] = NULL;
    free(pl);
    free(st);
    return 0;
}

/* ---- mock CUDA scenarios: fault-injecting wrappers ---- */

enum { R16_OK = 0, R16_FAIL_AFTER_RUN = 1, R16_FAIL_NO_RUN = 2 };

static CUresult (*g_real_graph_launch)(CUgraphExec, CUstream);
static CUresult (*g_real_launch_kernel)(CUfunction, unsigned int, unsigned int, unsigned int, unsigned int,
                                        unsigned int, unsigned int, unsigned int, CUstream, void **, void **);
static CUresult (*g_real_dtod_async)(CUdeviceptr, CUdeviceptr, size_t, CUstream);
static int g_launch_mode;
static bool g_fail_dtod_after_graph;
static bool g_after_graph;
static long g_graph_launches, g_eager_kernels;

static CUresult r16_graph_launch(CUgraphExec exec, CUstream stream) {
    g_graph_launches++;
    g_after_graph = true;
    if (g_launch_mode == R16_FAIL_NO_RUN) return 1; /* CUDA_ERROR_INVALID_VALUE: nothing ran */
    CUresult r = g_real_graph_launch(exec, stream);
    return g_launch_mode == R16_FAIL_AFTER_RUN ? 719 /* CUDA_ERROR_LAUNCH_FAILED */ : r;
}

static CUresult r16_launch_kernel(CUfunction f, unsigned int gx, unsigned int gy, unsigned int gz, unsigned int bx,
                                  unsigned int by, unsigned int bz, unsigned int smem, CUstream s, void **p,
                                  void **extra) {
    if (g_after_graph) g_eager_kernels++;
    return g_real_launch_kernel(f, gx, gy, gz, bx, by, bz, smem, s, p, extra);
}

static CUresult r16_dtod_async(CUdeviceptr dst, CUdeviceptr src, size_t n, CUstream s) {
    if (g_fail_dtod_after_graph && g_after_graph) return 1;
    return g_real_dtod_async(dst, src, n, s);
}

static void r16_reset_faults(void) {
    g_launch_mode = R16_OK;
    g_fail_dtod_after_graph = false;
    g_after_graph = false;
    g_graph_launches = 0;
    g_eager_kernels = 0;
}

static RtState *r16_session(const char *mock_cuda, const char *mock_cublas) {
    setenv("ALIEN_ML_ALLOW_MOCK", "1", 1);
    setenv("ALIEN_ML_CUDA_LIB", mock_cuda, 1);
    setenv("ALIEN_ML_CUBLAS_LIB", mock_cublas, 1);
    setenv("ALIEN_ML_PLAN_CGRAPH", "1", 1);
    RtState *st = (RtState *)calloc(1, sizeof(RtState));
    if (!st) return NULL;
    st->dir_fd = -1;
    st->lock_fd = -1;
    st->handle_seed = 4242;
    char err[256] = {0};
    if (!rt_cuda_init(st, true, 0, err, sizeof(err)) || !st->is_cuda || !st->cu.cuMemcpyDtoDAsync_v2) {
        fprintf(stderr, "R16_UNIT mock CUDA init failed: %s\n", err);
        free(st);
        return NULL;
    }
    g_real_graph_launch = st->cu.cuGraphLaunch;
    g_real_launch_kernel = st->cu.cuLaunchKernel;
    g_real_dtod_async = st->cu.cuMemcpyDtoDAsync_v2;
    st->cu.cuGraphLaunch = r16_graph_launch;
    st->cu.cuLaunchKernel = r16_launch_kernel;
    st->cu.cuMemcpyDtoDAsync_v2 = r16_dtod_async;
    g_wire_st = st;
    return st;
}

/* Uploads n elements of dt (4- or 8-byte) and returns the handle (0 on failure). */
static uint64_t r16_upload(RtState *st, RtDtype dt, const void *v, int64_t n) {
    uint64_t h = 0;
    char err[256];
    int slot = rt_alloc_slot(st, dt, n, &h, err, sizeof(err));
    if (slot < 0) return 0;
    if (st->cu.cuMemcpyHtoD_v2(st->slots[slot].dev_ptr, v, st->slots[slot].nbytes) != CUDA_SUCCESS) return 0;
    return h;
}

/* Downloads a handle's bytes into out (nbytes). */
static bool r16_download(RtState *st, uint64_t h, void *out, size_t nbytes) {
    RtSlot *s = rt_lookup_handle(st, h);
    return s && s->nbytes == nbytes && rt_cuda_sync(st) == CUDA_SUCCESS &&
           st->cu.cuMemcpyDtoH_v2(out, s->dev_ptr, nbytes) == CUDA_SUCCESS;
}

/* Sends one protocol line through handle_line and returns the reply line in resp. */
static bool r16_rpc(RtState *st, const int *sv, const char *line, char *resp, size_t respsz) {
    char buf[1024];
    snprintf(buf, sizeof(buf), "%s", line);
    (void)handle_line(st, sv[0], buf);
    size_t n = 0;
    while (n + 1 < respsz) {
        ssize_t r = recv(sv[1], resp + n, 1, 0);
        if (r <= 0) return false;
        if (resp[n] == '\n') break;
        n++;
    }
    resp[n] = '\0';
    return true;
}

/* B = 4 bags (T = 1) over 16 rows of D = 4; every row appears at most once per batch. */
typedef struct {
    uint64_t w, acc, dout, ro, idx, bo;
    int pid;
} R16Tbe;

static bool r16_tbe_setup(RtState *st, R16Tbe *t, bool in_place) {
    float w[64], acc[16], dout[16];
    for (int i = 0; i < 64; ++i) w[i] = 0.05f * (float)((i * 7) % 13) - 0.3f;
    for (int i = 0; i < 16; ++i) acc[i] = 0.01f * (float)(i + 1);
    for (int i = 0; i < 16; ++i) dout[i] = 0.125f * (float)((i * 5) % 9) - 0.5f;
    int64_t ro[2] = {0, 16}, idx[6] = {3, 7, 11, 2, 9, 14}, bo[5] = {0, 2, 3, 5, 6};
    t->w = r16_upload(st, DT_F32, w, 64);
    t->acc = r16_upload(st, DT_F32, acc, 16);
    t->dout = r16_upload(st, DT_F32, dout, 16);
    t->ro = r16_upload(st, DT_I64, ro, 2);
    t->idx = r16_upload(st, DT_I64, idx, 6);
    t->bo = r16_upload(st, DT_I64, bo, 5);
    if (!t->w || !t->acc || !t->dout || !t->ro || !t->idx || !t->bo) return false;
    char plan[1024], ec[64] = {0}, eb[256] = {0};
    int failed_at = 0;
    if (in_place)
        snprintf(plan, sizeof(plan),
                 "INPUTS 1\nOUTPUTS 1 0\nNOPS 1\nTBE_BWD_ADAGRAD h:%" PRIu64 " h:%" PRIu64 " p:0 h:%" PRIu64 " h:%" PRIu64
                 " h:%" PRIu64 " none 4 1 4 0.1 1e-5 0.0 0 1\n", t->w, t->acc, t->ro, t->idx, t->bo);
    else
        snprintf(plan, sizeof(plan), "INPUTS 0\nOUTPUTS 1 0\nNOPS 1\nFILL f32 8 2.5\n");
    if (!rt_plan_create_buf(st, plan, strlen(plan), &t->pid, &failed_at, ec, eb, sizeof(eb))) {
        fprintf(stderr, "R16_UNIT plan create failed: %s %s\n", ec, eb);
        return false;
    }
    return true;
}

/* PLAN_RUN of the test plan; on OK frees the outputs and returns true. resp gets the reply line. */
static bool r16_run(RtState *st, const int *sv, const R16Tbe *t, bool in_place, char *resp, size_t respsz) {
    char line[256];
    if (in_place)
        snprintf(line, sizeof(line), "V1 7 PLAN_RUN %d 1 %" PRIu64 " 0", t->pid, t->dout);
    else
        snprintf(line, sizeof(line), "V1 7 PLAN_RUN %d 0 0", t->pid);
    if (!r16_rpc(st, sv, line, resp, respsz) || strncmp(resp, "OK 7 ", 5) != 0) return false;
    uint64_t h = strtoull(resp + 5, NULL, 10);
    if (!in_place) {
        float out[8];
        if (!r16_download(st, h, out, sizeof(out))) return false;
        for (int i = 0; i < 8; ++i)
            if (out[i] != 2.5f) return false;
    }
    if (!rt_lookup_handle(st, h)) return false;
    rt_free_slot_idx(st, rt_handle_slot(h));
    return true;
}

static int scenario_mock(const char *name, const char *mock_cuda, const char *mock_cublas) {
    bool pure = strcmp(name, "pure") == 0, first = strcmp(name, "first") == 0;
    RtState *st = r16_session(mock_cuda, mock_cublas);
    R16_CHECK(st != NULL);
    int sv[2];
    R16_CHECK(socketpair(AF_UNIX, SOCK_STREAM, 0, sv) == 0);
    R16Tbe t;
    memset(&t, 0, sizeof(t));
    R16_CHECK(r16_tbe_setup(st, &t, !pure));
    RtCompiledPlan *pl = rt_plan_lookup(st, t.pid);
    R16_CHECK(pl && pl->cgraph_enable);
    char resp[512];
    float w0[64], w1[64];
    if (first) {
        /* The capture run's first launch fails after the graph ran. */
        r16_reset_faults();
        g_launch_mode = R16_FAIL_AFTER_RUN;
        R16_CHECK(!r16_run(st, sv, &t, true, resp, sizeof(resp)));
        fprintf(stderr, "R16_UNIT first: %s (graph launches %ld, eager kernels after it %ld)\n", resp,
                g_graph_launches, g_eager_kernels);
        R16_CHECK(strstr(resp, "ERR_SESSION_POISONED") != NULL && st->poisoned);
        R16_CHECK(g_graph_launches == 1 && g_eager_kernels == 0);
        return 0;
    }
    /* Capture + first launch, then one replay. */
    r16_reset_faults();
    R16_CHECK(r16_run(st, sv, &t, !pure, resp, sizeof(resp)));
    R16_CHECK(pl->cg_exec != NULL && pl->cg_captures == 1);
    R16_CHECK(r16_run(st, sv, &t, !pure, resp, sizeof(resp)));
    R16_CHECK(pl->cg_replays == 1);
    if (!pure) R16_CHECK(r16_download(st, t.w, w0, sizeof(w0)));
    r16_reset_faults();
    if (strcmp(name, "slots") == 0) {
        /* Simulate a full slot table: no recycled slot and no untouched one left. */
        int head = st->free_slot_head, last = st->last_new_slot;
        st->free_slot_head = 0;
        st->last_new_slot = RT_MAX_SLOTS - 1;
        R16_CHECK(!r16_run(st, sv, &t, true, resp, sizeof(resp)));
        st->free_slot_head = head;
        st->last_new_slot = last;
        R16_CHECK(r16_download(st, t.w, w1, sizeof(w1)));
        fprintf(stderr, "R16_UNIT slots: %s (graph launches %ld, table %s)\n", resp, g_graph_launches,
                memcmp(w0, w1, sizeof(w0)) == 0 ? "untouched" : "UPDATED");
        R16_CHECK(strstr(resp, "ERR_OOM") != NULL && strstr(resp, "POISONED") == NULL && !st->poisoned);
        R16_CHECK(g_graph_launches == 0 && memcmp(w0, w1, sizeof(w0)) == 0);
        R16_CHECK(pl->cg_exec != NULL && !pl->cg_disabled);
        r16_reset_faults();
        R16_CHECK(r16_run(st, sv, &t, true, resp, sizeof(resp)));
        R16_CHECK(pl->cg_replays == 2 && g_graph_launches == 1 && g_eager_kernels == 0);
        R16_CHECK(r16_download(st, t.w, w1, sizeof(w1)) && memcmp(w0, w1, sizeof(w0)) != 0);
        return 0;
    }
    if (strcmp(name, "copy") == 0) g_fail_dtod_after_graph = true;
    else g_launch_mode = pure ? R16_FAIL_NO_RUN : R16_FAIL_AFTER_RUN;
    bool ok = r16_run(st, sv, &t, !pure, resp, sizeof(resp));
    fprintf(stderr, "R16_UNIT %s: %s (graph launches %ld, eager kernels after it %ld)\n", name,
            ok ? "OK" : resp, g_graph_launches, g_eager_kernels);
    if (pure) {
        /* Nothing caller-visible ran: the eager fallback answers the run and the graph is disabled. */
        R16_CHECK(ok && !st->poisoned && pl->cg_disabled && pl->cg_exec == NULL && g_graph_launches == 1);
        return 0;
    }
    R16_CHECK(!ok && strstr(resp, "ERR_SESSION_POISONED") != NULL && st->poisoned);
    R16_CHECK(g_graph_launches == 1 && g_eager_kernels == 0);
    return 0;
}

int main(int argc, char **argv) {
    if (argc < 2) {
        fprintf(stderr, "usage: %s lt | {replay,first,copy,slots,pure} mock_libcuda.so mock_libcublas.so\n", argv[0]);
        return 2;
    }
    int rc;
    if (strcmp(argv[1], "lt") == 0) {
        rc = scenario_lt();
    } else if (argc == 4) {
        rc = scenario_mock(argv[1], argv[2], argv[3]);
    } else {
        fprintf(stderr, "R16_UNIT: scenario %s needs the mock library paths\n", argv[1]);
        return 2;
    }
    if (rc == 0) printf("R16_UNIT_PASSED %s\n", argv[1]);
    fflush(stdout);
    /* The mock sessions are left poisoned or live on purpose: exit without daemon teardown. */
    _exit(rc);
}
