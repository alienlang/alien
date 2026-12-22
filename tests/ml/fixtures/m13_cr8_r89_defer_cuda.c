/* Thin mock_libcuda.c boundary shim for the deferred multi-stream mock CUDA driver.
 * All queue, pin-range, integrity checksum, scatter-row, and event/zombie logic lives in
 * Typed Alien-S (tests/ml/fixtures/m13_cr8_r89_defer_cuda_fs.aln, --lib --freestanding). */
#define cuStreamCreate mock_base_cuStreamCreate
#define cuStreamSynchronize mock_base_cuStreamSynchronize
#define cuStreamDestroy_v2 mock_base_cuStreamDestroy_v2
#define cuStreamWaitEvent mock_base_cuStreamWaitEvent
#define cuEventCreate mock_base_cuEventCreate
#define cuEventRecord mock_base_cuEventRecord
#define cuEventSynchronize mock_base_cuEventSynchronize
#define cuEventQuery mock_base_cuEventQuery
#define cuEventDestroy_v2 mock_base_cuEventDestroy_v2
#define cuEventElapsedTime mock_base_cuEventElapsedTime
#define cuMemHostAlloc mock_base_cuMemHostAlloc
#define cuMemFreeHost mock_base_cuMemFreeHost
#define cuMemcpyHtoDAsync_v2 mock_base_cuMemcpyHtoDAsync_v2
#define cuMemcpyDtoHAsync_v2 mock_base_cuMemcpyDtoHAsync_v2
#define cuMemcpyDtoDAsync_v2 mock_base_cuMemcpyDtoDAsync_v2
#define cuMemcpyHtoD_v2 mock_base_cuMemcpyHtoD_v2
#define cuMemcpyDtoH_v2 mock_base_cuMemcpyDtoH_v2
#define cuMemcpyDtoD_v2 mock_base_cuMemcpyDtoD_v2
#define cuMemsetD8Async mock_base_cuMemsetD8Async
#define cuMemsetD16Async mock_base_cuMemsetD16Async
#define cuMemsetD32Async mock_base_cuMemsetD32Async
#define cuMemsetD8_v2 mock_base_cuMemsetD8_v2
#define cuMemsetD16_v2 mock_base_cuMemsetD16_v2
#define cuMemsetD32_v2 mock_base_cuMemsetD32_v2
#define cuLaunchKernel mock_base_cuLaunchKernel
#define cuGraphLaunch mock_base_cuGraphLaunch
#define cuMemFree_v2 mock_base_cuMemFree_v2
#include "mock_libcuda.c"
#undef cuStreamCreate
#undef cuStreamSynchronize
#undef cuStreamDestroy_v2
#undef cuStreamWaitEvent
#undef cuEventCreate
#undef cuEventRecord
#undef cuEventSynchronize
#undef cuEventQuery
#undef cuEventDestroy_v2
#undef cuEventElapsedTime
#undef cuMemHostAlloc
#undef cuMemFreeHost
#undef cuMemcpyHtoDAsync_v2
#undef cuMemcpyDtoHAsync_v2
#undef cuMemcpyDtoDAsync_v2
#undef cuMemcpyHtoD_v2
#undef cuMemcpyDtoH_v2
#undef cuMemcpyDtoD_v2
#undef cuMemsetD8Async
#undef cuMemsetD16Async
#undef cuMemsetD32Async
#undef cuMemsetD8_v2
#undef cuMemsetD16_v2
#undef cuMemsetD32_v2
#undef cuLaunchKernel
#undef cuGraphLaunch
#undef cuMemFree_v2

#include <stddef.h>
#include <stdio.h>

enum { DF_COPY = 1, DF_MEMSET, DF_HOST, DF_KERNEL, DF_PSCATTER, DF_SCATTER, DF_RECORD, DF_WAIT };
struct DfEvent;
struct DfStream;
typedef struct DfOp {
    int64_t kind; void *dst; const void *src; uint64_t n; unsigned char *snap;
    uint64_t src_pinned, src_hash; struct DfEvent *ev; uint64_t seq; struct DfStream *wstream; struct DfOp *next;
    unsigned int mval, melem, grid; size_t mcount; MockHostFn fn; unsigned char ctx[MOCK_HOST_CTX_MAX];
    MockGraphNode node; uint64_t staging, table;
} DfOp;
typedef struct DfStream { struct CUstream_st base; DfOp *head, *tail; struct DfStream *next_all; uint64_t busy; } DfStream;
typedef struct DfEvent { struct CUevent_st base; uint64_t want, done; struct DfStream *last_stream; struct DfEvent *zombie_next; } DfEvent;
typedef struct DfPin { uintptr_t lo, hi; uint64_t owned; struct DfPin *next; } DfPin;

_Static_assert(offsetof(DfPin, hi) == 8 && offsetof(DfPin, owned) == 16 && offsetof(DfPin, next) == 24 && offsetof(struct CUstream_st, flags) == 0 && offsetof(struct CUstream_st, magic) == 8 && offsetof(struct CUstream_st, enqueue_host) == 16, "DfPin+CUstream_st");
_Static_assert(offsetof(DfStream, head) == 24 && offsetof(DfStream, tail) == 32 && offsetof(DfStream, next_all) == 40 && offsetof(DfStream, busy) == 48, "DfStream");
_Static_assert(offsetof(struct CUevent_st, recorded) == 8 && offsetof(DfEvent, want) == 32 && offsetof(DfEvent, done) == 40 && offsetof(DfEvent, last_stream) == 48 && offsetof(DfEvent, zombie_next) == 56, "DfEvent");
_Static_assert(offsetof(DfOp, dst) == 8 && offsetof(DfOp, src) == 16 && offsetof(DfOp, n) == 24 && offsetof(DfOp, snap) == 32 && offsetof(DfOp, src_pinned) == 40 && offsetof(DfOp, src_hash) == 48 && offsetof(DfOp, ev) == 56 && offsetof(DfOp, seq) == 64 && offsetof(DfOp, wstream) == 72 && offsetof(DfOp, next) == 80, "DfOp");

extern int64_t df_fs_hash(const void *p, int64_t n);
extern int32_t df_fs_scatter_rows(const void *rows, const void *base, uint32_t n, int64_t limit);
extern int32_t df_fs_is_pinned(const DfPin *pins, const void *p, int64_t n);
extern int32_t df_fs_pin_overlap(const DfPin *pins, const void *p, int64_t n);
extern DfPin *df_fs_pin_unlink(DfPin **pp, const void *p, int32_t owned);
extern int32_t df_fs_pending_host(const DfStream *streams, uint64_t lo, uint64_t hi);
extern int32_t df_fs_event_queued(const DfStream *streams, const DfEvent *e);
extern DfEvent *df_fs_reap_all(DfEvent **zpp, const DfStream *streams);
extern int32_t df_fs_stream_push(DfStream *s, DfOp *op);
extern DfOp *df_fs_stream_pop(DfStream *s);
extern int32_t df_fs_stream_unlink(DfStream **pp, DfStream *target);
extern DfStream *df_fs_next_pending(DfStream *streams);
extern int32_t df_fs_exec_copy(DfOp *op);
extern int32_t df_fs_record_apply(DfEvent *ev, uint64_t seq);
extern int32_t df_fs_event_query(const DfEvent *ev);
extern int32_t df_fs_wait_needed(const DfEvent *ev);
extern int32_t df_fs_init_stream(DfStream *s, uint32_t flags, uint64_t magic, void *enq, DfStream **hpp);
extern int32_t df_fs_init_pin(DfPin *q, void *p, int64_t n, int32_t owned, DfPin **hpp);
extern int32_t df_fs_push_copy(DfStream *s, DfOp *op, void *dst, const void *src, int64_t n, int32_t pinned, int64_t hash, void *snap);
extern int32_t df_fs_push_wait(DfStream *s, DfOp *op, DfEvent *ev);
extern int32_t df_fs_push_record(DfStream *s, DfOp *op, DfEvent *ev, uint64_t seq);
extern int32_t df_fs_elapsed_ready(const DfEvent *a, const DfEvent *b);

static DfStream *df_streams;
static uint64_t df_seq;
static DfPin *df_pins;
static DfEvent *df_zombies;

static void df_viol(const char *w) { fprintf(stderr, "MOCK-DEFER VIOLATION: %s\n", w); }
static void *df_alloc(size_t n) { void *p = calloc(1, n); if (!p) abort(); return p; }
static DfStream *df_st(CUstream s) { return (DfStream *)(void *)s; }
static void df_drain_until(DfStream *s, DfEvent *e, uint64_t target);

static void df_step(DfStream *s) {
    DfOp *op = s->head;
    if (!op) return;
    if (s->busy) { df_viol("cyclic stream dependency"); abort(); }
    s->busy = 1;
    if (op->kind == DF_WAIT) { if (op->ev->done < op->seq) df_drain_until(op->wstream, op->ev, op->seq); }
    else if (op->kind == DF_COPY) { if (df_fs_exec_copy(op)) df_viol("pinned H2D source rewritten by the host before its copy executed"); }
    else if (op->kind == DF_MEMSET) { mock_memset_exec((CUdeviceptr)(uintptr_t)op->dst, op->mval, op->melem, op->mcount); }
    else if (op->kind == DF_HOST) { op->fn(op->ctx); }
    else if (op->kind == DF_KERNEL) { mock_dispatch_kernel(op->node.func, &op->node); }
    else if (op->kind == DF_PSCATTER) { if (df_fs_scatter_rows(op->snap + 8, op->snap, op->grid, 4096)) df_viol("bulk scatter row outside its parameter block"); }
    else if (op->kind == DF_SCATTER) { (void)df_fs_scatter_rows((const void *)(uintptr_t)op->table, (const void *)(uintptr_t)op->staging, op->grid, 0); }
    else if (op->kind == DF_RECORD) { df_fs_record_apply(op->ev, op->seq); clock_gettime(CLOCK_MONOTONIC, &op->ev->base.ts); }
    s->busy = 0; (void)df_fs_stream_pop(s); free(op->snap); free(op);
}
static void df_drain_until(DfStream *s, DfEvent *e, uint64_t target) {
    while (e->done < target) { if (!s || !s->head) { df_viol("waited event can never complete"); e->done = target; return; } df_step(s); }
}
static void df_drain(DfStream *s) { while (s && s->head) df_step(s); }
static void df_reap(void) { DfEvent *e = df_fs_reap_all(&df_zombies, df_streams); while (e) { DfEvent *n = e->zombie_next; free(e); e = n; } }
static void df_drain_all(void) { DfStream *s; while ((s = df_fs_next_pending(df_streams)) != NULL) df_drain(s); df_reap(); }

static CUresult df_enqueue_host(CUstream s, MockHostFn fn, const void *ctx, size_t len) {
    if (!s || !fn || len > MOCK_HOST_CTX_MAX) return CUDA_ERROR_INVALID_VALUE;
    if (mock_capturing(s)) return mock_enqueue_host(s, fn, ctx, len);
    DfOp *op = (DfOp *)df_alloc(sizeof(DfOp)); op->kind = DF_HOST; op->fn = fn;
    if (len) memcpy(op->ctx, ctx, len);
    df_fs_stream_push(df_st(s), op); return CUDA_SUCCESS;
}
static CUstream df_new_stream(unsigned int fl) {
    DfStream *s = (DfStream *)df_alloc(sizeof(DfStream));
    df_fs_init_stream(s, fl, MOCK_STREAM_MAGIC, (void *)(uintptr_t)df_enqueue_host, &df_streams);
    return (CUstream)(void *)s;
}

CUresult cuStreamCreate(CUstream *ph, unsigned int fl) {
    mock_log_call("cuStreamCreate"); if (!ph) return CUDA_ERROR_INVALID_VALUE;
    if (mock_fault("ALIEN_ML_MOCK_CUDA_FAIL_STREAM_CREATE")) return CUDA_ERROR_OUT_OF_MEMORY;
    *ph = df_new_stream(fl); if (!g_stream) g_stream = *ph; return CUDA_SUCCESS;
}
CUresult cuStreamCreateWithPriority(CUstream *ph, unsigned int fl, int pr) { (void)pr; mock_log_call("cuStreamCreateWithPriority"); if (!ph) return CUDA_ERROR_INVALID_VALUE; *ph = df_new_stream(fl); return CUDA_SUCCESS; }
CUresult cuCtxGetStreamPriorityRange(int *lo, int *hi) { if (lo) *lo = 0; if (hi) *hi = -1; return CUDA_SUCCESS; }
CUresult cuCtxSynchronize(void) { df_drain_all(); return CUDA_SUCCESS; }
CUresult cuStreamSynchronize(CUstream s) {
    mock_log_call("cuStreamSynchronize");
    if (mock_fault("ALIEN_ML_MOCK_CUDA_FAIL_SYNC") || g_mock_ctx_fault) return CUDA_ERROR_INVALID_VALUE;
    if (!s) { if (mock_legacy_conflict()) return mock_capture_violation(CUDA_ERROR_STREAM_CAPTURE_IMPLICIT); df_drain_all(); return CUDA_SUCCESS; }
    if (mock_capturing(s)) return mock_capture_violation(CUDA_ERROR_STREAM_CAPTURE_UNSUPPORTED);
    df_drain(df_st(s)); df_reap(); return CUDA_SUCCESS;
}
CUresult cuStreamDestroy_v2(CUstream h) {
    mock_log_call("cuStreamDestroy_v2"); if (!h) return CUDA_ERROR_INVALID_VALUE;
    DfStream *s = df_st(h); df_drain(s);
    if (h == g_stream) { if (g_capture) { free(g_capture->nodes); free(g_capture); g_capture = NULL; g_capture_invalid = 0; } g_stream = NULL; }
    df_fs_stream_unlink(&df_streams, s); free(s); return CUDA_SUCCESS;
}
CUresult cuStreamWaitEvent(CUstream s, CUevent ev, unsigned int fl) {
    (void)fl; mock_log_call("cuStreamWaitEvent"); if (!s || !ev) return CUDA_ERROR_INVALID_VALUE;
    DfEvent *e = (DfEvent *)(void *)ev; if (!df_fs_wait_needed(e)) return CUDA_SUCCESS;
    df_fs_push_wait(df_st(s), (DfOp *)df_alloc(sizeof(DfOp)), e); return CUDA_SUCCESS;
}
CUresult cuEventCreate(CUevent *ph, unsigned int fl) {
    mock_log_call("cuEventCreate"); if (!ph) return CUDA_ERROR_INVALID_VALUE;
    DfEvent *e = (DfEvent *)df_alloc(sizeof(DfEvent)); e->base.flags = fl; *ph = (CUevent)(void *)e; return CUDA_SUCCESS;
}
CUresult cuEventRecord(CUevent ev, CUstream s) {
    mock_log_call("cuEventRecord"); if (!ev) return CUDA_ERROR_INVALID_VALUE;
    DfEvent *e = (DfEvent *)(void *)ev;
    if (!s || mock_capturing(s)) {
        if (!s) df_drain_all();
        e->want = e->done = ++df_seq; e->last_stream = NULL; clock_gettime(CLOCK_MONOTONIC, &e->base.ts); e->base.recorded = 1;
        return CUDA_SUCCESS;
    }
    df_fs_push_record(df_st(s), (DfOp *)df_alloc(sizeof(DfOp)), e, ++df_seq); return CUDA_SUCCESS;
}
CUresult cuEventSynchronize(CUevent ev) {
    mock_log_call("cuEventSynchronize"); if (!ev) return CUDA_ERROR_INVALID_VALUE;
    DfEvent *e = (DfEvent *)(void *)ev; if (e->done < e->want) df_drain_until(e->last_stream, e, e->want); return CUDA_SUCCESS;
}
CUresult cuEventQuery(CUevent ev) { return ev ? (CUresult)df_fs_event_query((const DfEvent *)(void *)ev) : CUDA_ERROR_INVALID_VALUE; }
CUresult cuEventElapsedTime(float *ms_out, CUevent hs, CUevent he) {
    if (!ms_out || !hs || !he) return CUDA_ERROR_INVALID_VALUE;
    DfEvent *a = (DfEvent *)(void *)hs, *b = (DfEvent *)(void *)he;
    if (!df_fs_elapsed_ready(a, b)) return (CUresult)600;
    double ms = (double)(b->base.ts.tv_sec - a->base.ts.tv_sec) * 1e3 + (double)(b->base.ts.tv_nsec - a->base.ts.tv_nsec) * 1e-6;
    *ms_out = (float)(ms < 0.0 ? 0.0 : ms); return CUDA_SUCCESS;
}
CUresult cuEventDestroy_v2(CUevent ev) {
    mock_log_call("cuEventDestroy_v2"); if (!ev) return CUDA_ERROR_INVALID_VALUE;
    DfEvent *e = (DfEvent *)(void *)ev;
    if (df_fs_event_queued(df_streams, e)) { e->zombie_next = df_zombies; df_zombies = e; } else { free(e); }
    return CUDA_SUCCESS;
}
static CUresult df_pin_rm(void *p, int owned) {
    DfPin *q = df_fs_pin_unlink(&df_pins, p, owned);
    if (!q) return CUDA_ERROR_INVALID_VALUE;
    if (df_fs_pending_host(df_streams, (uint64_t)q->lo, (uint64_t)q->hi))
        df_viol(owned ? "cuMemFreeHost with a pending copy" : "cuMemHostUnregister with a pending copy");
    free(q); return CUDA_SUCCESS;
}
CUresult cuMemHostAlloc(void **pp, size_t n, unsigned int fl) {
    (void)fl; mock_log_call("cuMemHostAlloc"); if (!pp) return CUDA_ERROR_INVALID_VALUE;
    void *p = NULL; if (posix_memalign(&p, 4096, n ? n : 1) != 0) return CUDA_ERROR_OUT_OF_MEMORY;
    df_fs_init_pin((DfPin *)df_alloc(sizeof(DfPin)), p, (int64_t)n, 1, &df_pins); *pp = p; return CUDA_SUCCESS;
}
CUresult cuMemFreeHost(void *p) { if (!p || df_pin_rm(p, 1) != CUDA_SUCCESS) return CUDA_ERROR_INVALID_VALUE; free(p); return CUDA_SUCCESS; }
CUresult cuMemHostRegister_v2(void *p, size_t n, unsigned int fl) {
    (void)fl; mock_log_call("cuMemHostRegister_v2"); if (!p || !n) return CUDA_ERROR_INVALID_VALUE;
    if (df_fs_pin_overlap(df_pins, p, (int64_t)n)) return (CUresult)712;
    df_fs_init_pin((DfPin *)df_alloc(sizeof(DfPin)), p, (int64_t)n, 0, &df_pins); return CUDA_SUCCESS;
}
CUresult cuMemHostUnregister(void *p) { return p ? df_pin_rm(p, 0) : CUDA_ERROR_INVALID_VALUE; }

CUresult cuMemcpyHtoDAsync_v2(CUdeviceptr d, const void *s, size_t n, CUstream st) {
    mock_log_call("cuMemcpyHtoDAsync_v2"); if (n == 0) return CUDA_SUCCESS;
    if (!d || !s || !st) return CUDA_ERROR_INVALID_VALUE;
    if (mock_capturing(st)) return mock_base_cuMemcpyHtoDAsync_v2(d, s, n, st);
    int pin = df_fs_is_pinned(df_pins, s, (int64_t)n);
    void *snap = NULL; int64_t h = 0;
    if (pin) h = df_fs_hash(s, (int64_t)n); else { snap = df_alloc(n); memcpy(snap, s, n); }
    df_fs_push_copy(df_st(st), (DfOp *)df_alloc(sizeof(DfOp)), (void *)(uintptr_t)d, s, (int64_t)n, pin, h, snap);
    return CUDA_SUCCESS;
}
CUresult cuMemcpyDtoHAsync_v2(void *d, CUdeviceptr s, size_t n, CUstream st) {
    mock_log_call("cuMemcpyDtoHAsync_v2"); if (st && mock_capturing(st)) return mock_capture_violation(CUDA_ERROR_STREAM_CAPTURE_UNSUPPORTED);
    if (n == 0) return CUDA_SUCCESS;
    if (!d || !s || !st) return CUDA_ERROR_INVALID_VALUE;
    int pin = df_fs_is_pinned(df_pins, d, (int64_t)n);
    df_fs_push_copy(df_st(st), (DfOp *)df_alloc(sizeof(DfOp)), d, (const void *)(uintptr_t)s, (int64_t)n, 0, 0, NULL);
    if (!pin) df_drain(df_st(st));
    return CUDA_SUCCESS;
}
CUresult cuMemcpyDtoDAsync_v2(CUdeviceptr d, CUdeviceptr s, size_t n, CUstream st) {
    mock_log_call("cuMemcpyDtoDAsync_v2"); if (!st) return CUDA_ERROR_INVALID_VALUE;
    if (mock_capturing(st)) return mock_base_cuMemcpyDtoDAsync_v2(d, s, n, st);
    if (n == 0) return CUDA_SUCCESS;
    if (!d || !s) return CUDA_ERROR_INVALID_VALUE;
    df_fs_push_copy(df_st(st), (DfOp *)df_alloc(sizeof(DfOp)), (void *)(uintptr_t)d, (const void *)(uintptr_t)s, (int64_t)n, 0, 0, NULL);
    return CUDA_SUCCESS;
}
CUresult cuMemcpyHtoD_v2(CUdeviceptr d, const void *s, size_t n) { if (!mock_legacy_conflict()) df_drain_all(); return mock_base_cuMemcpyHtoD_v2(d, s, n); }
CUresult cuMemcpyDtoH_v2(void *d, CUdeviceptr s, size_t n) { if (!mock_legacy_conflict()) df_drain_all(); return mock_base_cuMemcpyDtoH_v2(d, s, n); }
#ifndef ALIEN_ML_MOCK_OMIT_DTOD
CUresult cuMemcpyDtoD_v2(CUdeviceptr d, CUdeviceptr s, size_t n) { if (!mock_legacy_conflict()) df_drain_all(); return mock_base_cuMemcpyDtoD_v2(d, s, n); }
#endif
CUresult cuMemsetD8_v2(CUdeviceptr d, unsigned char v, size_t n) { if (!mock_legacy_conflict()) df_drain_all(); return mock_base_cuMemsetD8_v2(d, v, n); }
CUresult cuMemsetD16_v2(CUdeviceptr d, unsigned short v, size_t n) { if (!mock_legacy_conflict()) df_drain_all(); return mock_base_cuMemsetD16_v2(d, v, n); }
CUresult cuMemsetD32_v2(CUdeviceptr d, unsigned int v, size_t n) { if (!mock_legacy_conflict()) df_drain_all(); return mock_base_cuMemsetD32_v2(d, v, n); }
static CUresult df_ms_a(CUdeviceptr d, unsigned int v, unsigned int e, size_t n, CUstream s) {
    if (!s) return CUDA_ERROR_INVALID_VALUE;
    if (mock_capturing(s)) return mock_memset_async(d, v, e, n, s);
    if (n == 0) return CUDA_SUCCESS;
    if (!d) return CUDA_ERROR_INVALID_VALUE;
    DfOp *o = (DfOp *)df_alloc(sizeof(DfOp));
    o->kind = DF_MEMSET; o->dst = (void *)(uintptr_t)d; o->mval = v; o->melem = e; o->mcount = n;
    df_fs_stream_push(df_st(s), o); return CUDA_SUCCESS;
}
CUresult cuMemsetD8Async(CUdeviceptr d, unsigned char v, size_t n, CUstream s) { return df_ms_a(d, v, 1u, n, s); }
CUresult cuMemsetD16Async(CUdeviceptr d, unsigned short v, size_t n, CUstream s) { return df_ms_a(d, v, 2u, n, s); }
CUresult cuMemsetD32Async(CUdeviceptr d, unsigned int v, size_t n, CUstream s) { return df_ms_a(d, v, 4u, n, s); }
CUresult cuMemFree_v2(CUdeviceptr p) { if (!g_capture) df_drain_all(); return mock_base_cuMemFree_v2(p); }
CUresult cuGraphLaunch(CUgraphExec ex, CUstream s) { if (s && !g_capture) df_drain(df_st(s)); return mock_base_cuGraphLaunch(ex, s); }
CUresult cuLaunchKernel(CUfunction f, unsigned gx, unsigned gy, unsigned gz, unsigned bx, unsigned by, unsigned bz,
                        unsigned sh, CUstream s, void **kp, void **ex) {
    if (!f || !s) return CUDA_ERROR_INVALID_VALUE;
    if (mock_capturing(s) || strcmp(f->name, "alien_plan_batch_copy") == 0) {
        if (!mock_capturing(s)) df_drain(df_st(s));
        return mock_base_cuLaunchKernel(f, gx, gy, gz, bx, by, bz, sh, s, kp, ex);
    }
    mock_log_call("cuLaunchKernel");
    if (sh > (unsigned)f->max_dynamic_smem || !kp) return CUDA_ERROR_INVALID_VALUE;
    DfOp *o = (DfOp *)df_alloc(sizeof(DfOp));
    if (strcmp(f->name, "alien_bulk_param_scatter") == 0) {
        o->kind = DF_PSCATTER; o->snap = (unsigned char *)df_alloc(4096u); memcpy(o->snap, kp[0], 4096u); o->grid = gx;
    } else if (strcmp(f->name, "alien_bulk_scatter") == 0) {
        o->kind = DF_SCATTER; memcpy(&o->staging, kp[0], 8); memcpy(&o->table, kp[1], 8); o->grid = gx;
    } else {
        o->kind = DF_KERNEL; o->node.kind = MOCK_NODE_LAUNCH; o->node.func = f;
        o->node.gx = gx; o->node.gy = gy; o->node.gz = gz; o->node.bx = bx; o->node.by = by; o->node.bz = bz;
        mock_snapshot_params(&o->node, f->name, kp);
    }
    df_fs_stream_push(df_st(s), o); return CUDA_SUCCESS;
}
