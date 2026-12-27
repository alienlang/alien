/* tests/ml/fixtures/m12_planrun_r16_unit.c -- C access to the daemon's static functions and private structs
 * for m12_planrun_r16_unit.aln, which holds the scenarios, the counting allocator, the fault-injecting CUDA
 * callbacks, the socket and every verdict. Including alien_ml_rt.c is the only way to reach those statics,
 * and that is all that keeps this file in C. */
#define main alien_ml_rt_daemon_main
#include "alien_ml_rt.c"
#undef main
#include <sys/socket.h>

/* The widths and signs ml_abi_check.aln maps these types by when it compares the callbacks below with the
 * driver's export-c signatures, plus the success codes the callbacks return. */
_Static_assert(sizeof(size_t) == 8 && (size_t)-1 > 0 && sizeof(CUdeviceptr) == 8 && (CUdeviceptr)-1 > 0 &&
                   sizeof(void *) == 8 && sizeof(CUstream) == 8 && sizeof(CUgraphExec) == 8 &&
                   sizeof(CUfunction) == 8 && sizeof(RtLtTransform) == 8 && sizeof(CUresult) == 4 &&
                   (CUresult)-1 < 0 && sizeof(cublasStatus_t) == 4 && (cublasStatus_t)-1 < 0 &&
                   sizeof(unsigned) == 4 && CUDA_SUCCESS == 0 && CUBLAS_STATUS_SUCCESS == 0,
               "callback widths and success codes");
_Static_assert(AF_UNIX == 1 && SOCK_STREAM == 1, "socketpair constants the Alien side passes");

/* Shared callback words, laid out in m12_planrun_r16_unit.aln: 0 live allocations, 1 graph-launch mode,
 * 2 fail the post-launch copy, 3 a graph has launched, 4 graph launches, 5 eager kernels after one, and
 * 6..8 the mock driver's real graph launch, kernel launch and device copy. */
static int64_t g_words[9];
void *r16_words(void) { return g_words; }

/* The Alien callbacks, declared with the runtime's own types so that installing one fails to compile when a
 * function-pointer field changes shape. ml_abi_check.aln reads the marked block and matches every prototype
 * against the driver's export-c signature, which is the other half of that check.
 * alien-callbacks begin */
CUresult r16a_alloc(CUdeviceptr *, size_t);
CUresult r16a_free(CUdeviceptr);
CUresult r16a_sync(CUstream);
CUresult r16a_exec_destroy(CUgraphExec);
cublasStatus_t r16a_tf_destroy(RtLtTransform);
CUresult r16a_graph_launch(CUgraphExec, CUstream);
CUresult r16a_launch_kernel(CUfunction, unsigned, unsigned, unsigned, unsigned, unsigned, unsigned, unsigned,
                            CUstream, void **, void **);
CUresult r16a_dtod(CUdeviceptr, CUdeviceptr, size_t, CUstream);
/* alien-callbacks end */

/* The allocator's store through the engine's output pointer. It is the one callback write to engine memory,
 * and it stays here because only C carries ASan instrumentation for a too-small slot. */
void r16_store_ptr(CUdeviceptr *p, uint64_t v) { *p = (CUdeviceptr)v; }

void *r16_lt_init(void **lt_out, void **pl_out) {
    RtState *st = (RtState *)calloc(1, sizeof(RtState));
    struct RtCublasLt *lt = (struct RtCublasLt *)calloc(1, sizeof(struct RtCublasLt));
    RtCompiledPlan *pl = (RtCompiledPlan *)calloc(1, sizeof(RtCompiledPlan));
    if (!st || !lt || !pl) { free(st); free(lt); free(pl); return NULL; }
    st->is_cuda = true; st->cu.loaded = true; st->cu.cuMemAlloc_v2 = r16a_alloc; st->cu.cuMemFree_v2 = r16a_free;
    st->cu.cuStreamSynchronize = r16a_sync; st->cu.cuGraphExecDestroy = r16a_exec_destroy; st->cublaslt = lt;
    lt->transpose = (RtLtTransform)(uintptr_t)0x10; lt->transform_destroy = r16a_tf_destroy; st->plans[1] = pl;
    *lt_out = lt; *pl_out = pl; return st;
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
    int cleared = st->cublaslt == NULL ? 1 : 0;
    st->plans[1] = NULL; free(vpl); free(st); return cleared;
}
void r16_lt_stats(void *vst, void *vlt, void *vpl, int64_t *o6) {
    RtState *st = (RtState *)vst; struct RtCublasLt *lt = (struct RtCublasLt *)vlt; RtCompiledPlan *pl = (RtCompiledPlan *)vpl;
    o6[0] = 0; o6[1] = lt ? (int64_t)lt->n_bufs : -1; o6[2] = lt ? (int64_t)lt->n_retired : -1;
    o6[3] = (pl && pl->cg_exec) ? 1 : 0; o6[4] = st->cublaslt ? 1 : 0; o6[5] = 0;
}

/* A mock-CUDA state (the Alien side has already pointed the environment at the mocks), with the Alien fault
 * callbacks in front of the driver's real graph launch, kernel launch and device copy. */
void *r16_session(void) {
    RtState *st = (RtState *)calloc(1, sizeof(RtState)); if (!st) return NULL;
    st->dir_fd = -1; st->lock_fd = -1; st->handle_seed = 4242; char e[256] = {0};
    if (!rt_cuda_init(st, true, 0, e, sizeof(e)) || !st->is_cuda || !st->cu.cuMemcpyDtoDAsync_v2) { free(st); return NULL; }
    g_words[6] = (int64_t)(uintptr_t)st->cu.cuGraphLaunch;
    g_words[7] = (int64_t)(uintptr_t)st->cu.cuLaunchKernel;
    g_words[8] = (int64_t)(uintptr_t)st->cu.cuMemcpyDtoDAsync_v2;
    st->cu.cuGraphLaunch = r16a_graph_launch; st->cu.cuLaunchKernel = r16a_launch_kernel;
    st->cu.cuMemcpyDtoDAsync_v2 = r16a_dtod; g_wire_st = st; return st;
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
/* handle_line writes its reply to fd and may rewrite line, which the caller therefore owns. */
void r16_handle_line(void *vst, int fd, char *line) { (void)handle_line((RtState *)vst, fd, line); }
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
