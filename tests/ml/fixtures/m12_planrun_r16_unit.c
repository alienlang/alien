/* tests/ml/fixtures/m12_planrun_r16_unit.c -- Razor-thin C11 ABI bridge for m12_planrun_r16_unit.aln.
 * Provides counting allocator stubs, fault-injecting CUDA graph/kernel/DtoD wrappers, and RtState hooks. */
#define main alien_ml_rt_daemon_main
#include "alien_ml_rt.c"
#undef main
#include <sys/socket.h>

static long g_live_allocs = 0;
static CUresult r16_alloc(CUdeviceptr *p, size_t n) { void *m = malloc(n ? n : 1); if (!m) return 2; *p = (CUdeviceptr)(uintptr_t)m; g_live_allocs++; return CUDA_SUCCESS; }
static CUresult r16_free(CUdeviceptr p) { if (p) { free((void *)(uintptr_t)p); g_live_allocs--; } return CUDA_SUCCESS; }
static CUresult r16_sync(CUstream s) { (void)s; return CUDA_SUCCESS; }
static CUresult r16_exec_destroy(CUgraphExec e) { (void)e; return CUDA_SUCCESS; }
static cublasStatus_t r16_tf_destroy(RtLtTransform t) { (void)t; return CUBLAS_STATUS_SUCCESS; }

void *r16_lt_init(void **lt_out, void **pl_out) {
    RtState *st = (RtState *)calloc(1, sizeof(RtState));
    struct RtCublasLt *lt = (struct RtCublasLt *)calloc(1, sizeof(struct RtCublasLt));
    RtCompiledPlan *pl = (RtCompiledPlan *)calloc(1, sizeof(RtCompiledPlan));
    if (!st || !lt || !pl) { free(st); free(lt); free(pl); return NULL; }
    st->is_cuda = true; st->cu.loaded = true; st->cu.cuMemAlloc_v2 = r16_alloc; st->cu.cuMemFree_v2 = r16_free;
    st->cu.cuStreamSynchronize = r16_sync; st->cu.cuGraphExecDestroy = r16_exec_destroy; st->cublaslt = lt;
    lt->transpose = (RtLtTransform)(uintptr_t)0x10; lt->transform_destroy = r16_tf_destroy; st->plans[1] = pl;
    *lt_out = lt; *pl_out = pl; g_live_allocs = 0; return st;
}
void r16_lt_set_stream(void *vst, uint64_t s) { ((RtState *)vst)->cu.stream = (CUstream)(uintptr_t)s; }
void r16_lt_set_cg(void *vst, void *vpl, uint64_t cg) { rt_plan_cg_set_exec((RtState *)vst, (RtCompiledPlan *)vpl, (CUgraphExec)(uintptr_t)cg); }
void *r16_lt_get_bufs(void *vst) { char e[256]; return rt_lt_stream_bufs((RtState *)vst, e, sizeof(e)); }
int r16_lt_graphs_live(void *vst) { return rt_lt_graphs_live((RtState *)vst) ? 1 : 0; }
void r16_lt_on_stream_free(void *vst, uint64_t s) { rt_cublaslt_on_stream_free((RtState *)vst, (CUstream)(uintptr_t)s); }
void r16_lt_reap(void *vst) { rt_cublaslt_reap_retired((RtState *)vst); }
int r16_lt_prep_tf(void *vst, void *vb, size_t n) { char e[256]; return rt_lt_prepare_transpose((RtState *)vst, (RtLtStreamBufs *)vb, n, e, sizeof(e)) ? 1 : 0; }
int r16_lt_has_prev(void *vb) { RtLtStreamBufs *b = (RtLtStreamBufs *)vb; return (b && b->scratch && b->scratch->previous) ? 1 : 0; }
void r16_lt_cg_destroy(void *vst, void *vpl) { rt_plan_cg_destroy((RtState *)vst, (RtCompiledPlan *)vpl); }
int r16_lt_shutdown(void *vst, void *vpl) {
    RtState *st = (RtState *)vst; rt_cublaslt_shutdown(st);
    int ok = (st->cublaslt == NULL && g_live_allocs == 0) ? 1 : 0;
    st->plans[1] = NULL; free(vpl); free(st); return ok;
}
void r16_lt_stats(void *vst, void *vlt, void *vpl, int64_t *o6) {
    RtState *st = (RtState *)vst; struct RtCublasLt *lt = (struct RtCublasLt *)vlt; RtCompiledPlan *pl = (RtCompiledPlan *)vpl;
    o6[0] = g_live_allocs; o6[1] = lt ? (int64_t)lt->n_bufs : -1; o6[2] = lt ? (int64_t)lt->n_retired : -1;
    o6[3] = (pl && pl->cg_exec) ? 1 : 0; o6[4] = st->cublaslt ? 1 : 0; o6[5] = 0;
}

static CUresult (*g_real_gl)(CUgraphExec, CUstream);
static CUresult (*g_real_lk)(CUfunction, unsigned, unsigned, unsigned, unsigned, unsigned, unsigned, unsigned, CUstream, void **, void **);
static CUresult (*g_real_dtod)(CUdeviceptr, CUdeviceptr, size_t, CUstream);
static int g_lmode = 0; static bool g_fail_dtod = false, g_after_g = false; static long g_gl = 0, g_ek = 0;

static CUresult r16_gl(CUgraphExec e, CUstream s) {
    g_gl++; g_after_g = true; if (g_lmode == 2) return 1;
    CUresult r = g_real_gl(e, s); return g_lmode == 1 ? 719 : r;
}
static CUresult r16_lk(CUfunction f, unsigned gx, unsigned gy, unsigned gz, unsigned bx, unsigned by, unsigned bz,
                       unsigned sm, CUstream s, void **p, void **ex) {
    if (g_after_g) g_ek++;
    return g_real_lk(f, gx, gy, gz, bx, by, bz, sm, s, p, ex);
}
static CUresult r16_dtod(CUdeviceptr d, CUdeviceptr s, size_t n, CUstream st) {
    if (g_fail_dtod && g_after_g) return 1;
    return g_real_dtod(d, s, n, st);
}
void r16_set_faults(int mode, int fdtod) { g_lmode = mode; g_fail_dtod = fdtod != 0; g_after_g = false; g_gl = 0; g_ek = 0; }
void r16_fault_counts(int64_t *o2) { o2[0] = g_gl; o2[1] = g_ek; }

void *r16_session(const char *mc, const char *mb, int *sv_out) {
    setenv("ALIEN_ML_ALLOW_MOCK", "1", 1); setenv("ALIEN_ML_CUDA_LIB", mc, 1);
    setenv("ALIEN_ML_CUBLAS_LIB", mb, 1); setenv("ALIEN_ML_PLAN_CGRAPH", "1", 1);
    RtState *st = (RtState *)calloc(1, sizeof(RtState)); if (!st) return NULL;
    st->dir_fd = -1; st->lock_fd = -1; st->handle_seed = 4242; char e[256] = {0};
    if (!rt_cuda_init(st, true, 0, e, sizeof(e)) || !st->is_cuda || !st->cu.cuMemcpyDtoDAsync_v2 ||
        socketpair(AF_UNIX, SOCK_STREAM, 0, sv_out) != 0) { free(st); return NULL; }
    g_real_gl = st->cu.cuGraphLaunch; g_real_lk = st->cu.cuLaunchKernel; g_real_dtod = st->cu.cuMemcpyDtoDAsync_v2;
    st->cu.cuGraphLaunch = r16_gl; st->cu.cuLaunchKernel = r16_lk; st->cu.cuMemcpyDtoDAsync_v2 = r16_dtod;
    g_wire_st = st; return st;
}
uint64_t r16_upload(void *vst, int is_i64, const void *v, int64_t n) {
    RtState *st = (RtState *)vst; uint64_t h = 0; char e[256];
    int sl = rt_alloc_slot(st, is_i64 ? DT_I64 : DT_F32, n, &h, e, sizeof(e));
    if (sl < 0 || st->cu.cuMemcpyHtoD_v2(st->slots[sl].dev_ptr, v, st->slots[sl].nbytes) != CUDA_SUCCESS) return 0;
    return h;
}
int r16_download(void *vst, uint64_t h, void *out, size_t nb) {
    RtState *st = (RtState *)vst; RtSlot *s = rt_lookup_handle(st, h);
    return (s && s->nbytes == nb && rt_cuda_sync(st) == CUDA_SUCCESS &&
            st->cu.cuMemcpyDtoH_v2(out, s->dev_ptr, nb) == CUDA_SUCCESS) ? 1 : 0;
}
int r16_plan_create(void *vst, const char *txt) {
    int pid = -1, fa = 0; char ec[64] = {0}, eb[256] = {0};
    return rt_plan_create_buf((RtState *)vst, txt, strlen(txt), &pid, &fa, ec, eb, sizeof(eb)) ? pid : -1;
}
int r16_rpc(void *vst, int sv0, int sv1, const char *line, char *resp, size_t rsz) {
    char b[1024]; snprintf(b, sizeof(b), "%s", line); (void)handle_line((RtState *)vst, sv0, b);
    size_t n = 0;
    while (n + 1 < rsz) { ssize_t r = recv(sv1, resp + n, 1, 0); if (r <= 0) return 0; if (resp[n] == '\n') break; n++; }
    resp[n] = '\0'; return 1;
}
int r16_free_handle(void *vst, uint64_t h) {
    RtState *st = (RtState *)vst; if (!rt_lookup_handle(st, h)) return 0;
    rt_free_slot_idx(st, rt_handle_slot(h)); return 1;
}
void r16_plan_state(void *vst, int pid, int64_t *o6) {
    RtState *st = (RtState *)vst; RtCompiledPlan *pl = rt_plan_lookup(st, pid);
    o6[0] = (pl && pl->cgraph_enable) ? 1 : 0; o6[1] = (pl && pl->cg_exec) ? 1 : 0;
    o6[2] = pl ? (int64_t)pl->cg_captures : -1; o6[3] = pl ? (int64_t)pl->cg_replays : -1;
    o6[4] = (pl && pl->cg_disabled) ? 1 : 0; o6[5] = st->poisoned ? 1 : 0;
}
void r16_slots_fill(void *vst, int *saved2) {
    RtState *st = (RtState *)vst; saved2[0] = st->free_slot_head; saved2[1] = st->last_new_slot;
    st->free_slot_head = 0; st->last_new_slot = RT_MAX_SLOTS - 1;
}
void r16_slots_restore(void *vst, const int *saved2) {
    RtState *st = (RtState *)vst; st->free_slot_head = saved2[0]; st->last_new_slot = saved2[1];
}
