/* Deferred multi-stream mock CUDA driver for ordering tests (tests/ml/m13_cr8_r89_overlap_order_test.aln).
 *
 * Builds on ext/ml/mock_libcuda.c (compile with -Iext/ml; selected entry points are renamed below) and adds the
 * entry points the CR8 bulk lanes need: cuStreamCreateWithPriority, cuStreamWaitEvent, cuMemHostAlloc,
 * cuMemFreeHost, cuMemHostRegister_v2, cuMemHostUnregister, cuEventQuery and cuCtxSynchronize. Every async
 * operation (copies, memsets, kernel launches, cuBLAS host work, event records and stream waits) is queued on
 * its stream and runs LAZILY, only when a host synchronization point needs it: cuStreamSynchronize,
 * cuEventSynchronize, a legacy (NULL-stream) copy or memset, cuMemFree or a pageable D2H. That is a legal CUDA
 * schedule in which every stream runs as late as possible, so a missing cross-stream dependency turns into a
 * deterministic wrong result instead of a race that only a busy GPU shows.
 *
 * H2D from pinned memory (cuMemHostAlloc or registered) reads its source when it executes; the source is hashed at
 * enqueue and a host rewrite in between is reported. H2D from pageable memory is snapshotted at enqueue (driver
 * staging). D2H into pinned memory writes when it executes; D2H into pageable memory completes before returning.
 * Legacy work and cuMemFree conservatively drain every stream. A violation prints "MOCK-DEFER VIOLATION" on
 * stderr. The bulk scatter kernels (alien_bulk_param_scatter, alien_bulk_scatter) are emulated; other kernels
 * keep the base mock's CPU emulation. */
#define cuStreamCreate mock_base_cuStreamCreate
#define cuStreamSynchronize mock_base_cuStreamSynchronize
#define cuStreamDestroy_v2 mock_base_cuStreamDestroy_v2
#define cuEventCreate mock_base_cuEventCreate
#define cuEventRecord mock_base_cuEventRecord
#define cuEventSynchronize mock_base_cuEventSynchronize
#define cuEventDestroy_v2 mock_base_cuEventDestroy_v2
#define cuEventElapsedTime mock_base_cuEventElapsedTime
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
#undef cuEventCreate
#undef cuEventRecord
#undef cuEventSynchronize
#undef cuEventDestroy_v2
#undef cuEventElapsedTime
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

#include <stdio.h>

enum { DF_COPY = 1, DF_MEMSET, DF_HOST, DF_KERNEL, DF_PSCATTER, DF_SCATTER, DF_RECORD, DF_WAIT };

struct DfEvent;
struct DfStream;

typedef struct DfOp {
    int kind;
    void *dst;
    const void *src;
    size_t n;
    unsigned char *snap; /* owned copy: pageable H2D source or a kernel parameter block */
    bool src_pinned;
    uint64_t src_hash;
    unsigned int mval, melem;
    size_t mcount;
    MockHostFn fn;
    unsigned char ctx[MOCK_HOST_CTX_MAX];
    MockGraphNode node;
    unsigned int grid;
    uint64_t staging, table;
    struct DfEvent *ev;
    uint64_t seq;
    struct DfStream *wstream; /* stream holding the record a DF_WAIT waits for */
    struct DfOp *next;
} DfOp;

typedef struct DfStream {
    struct CUstream_st base; /* first: mock_libcublas reads magic and enqueue_host */
    DfOp *head, *tail;
    bool busy;
    struct DfStream *next_all;
} DfStream;

typedef struct DfEvent {
    struct CUevent_st base;
    uint64_t want, done; /* sequence of the newest record, and newest record executed */
    struct DfStream *last_stream;
    struct DfEvent *zombie_next; /* destroyed while a queued record or wait still names it */
} DfEvent;

typedef struct DfPin {
    uintptr_t lo, hi;
    bool owned;
    struct DfPin *next;
} DfPin;

static DfStream *df_streams;
static uint64_t df_seq;
static DfPin *df_pins;
static DfEvent *df_zombies;

static void df_violation(const char *what) {
    fprintf(stderr, "MOCK-DEFER VIOLATION: %s\n", what);
}

static void *df_alloc(size_t n) {
    void *p = calloc(1, n);
    if (!p) abort();
    return p;
}

static uint64_t df_hash(const void *p, size_t n) {
    const unsigned char *b = (const unsigned char *)p;
    uint64_t h = UINT64_C(1469598103934665603);
    for (size_t i = 0; i < n; ++i) h = (h ^ b[i]) * UINT64_C(1099511628211);
    return h;
}

static bool df_is_pinned(const void *p, size_t n) {
    uintptr_t lo = (uintptr_t)p, hi = lo + n;
    for (DfPin *q = df_pins; q; q = q->next)
        if (lo >= q->lo && hi <= q->hi) return true;
    return false;
}

static DfStream *df_stream(CUstream s) { return (DfStream *)(void *)s; }

static void df_push(CUstream s, DfOp *op) {
    DfStream *ds = df_stream(s);
    op->next = NULL;
    if (ds->tail) ds->tail->next = op;
    else ds->head = op;
    ds->tail = op;
}

static void df_drain_until(DfStream *s, DfEvent *e, uint64_t target);

/* Copies bulk scatter rows (u64 dst, u32 offset, u32 length) from base + offset. */
static void df_scatter_rows(const unsigned char *rows, const unsigned char *base, unsigned int n, size_t limit) {
    for (unsigned int r = 0; r < n; ++r) {
        uint64_t dst;
        uint32_t off, len;
        memcpy(&dst, rows + 16u * r, 8);
        memcpy(&off, rows + 16u * r + 8u, 4);
        memcpy(&len, rows + 16u * r + 12u, 4);
        if (limit && (uint64_t)off + len > limit) {
            df_violation("bulk scatter row outside its parameter block");
            continue;
        }
        if (len) memcpy((void *)(uintptr_t)dst, base + off, len);
    }
}

static void df_exec(DfOp *op) {
    switch (op->kind) {
        case DF_COPY: {
            const void *src = op->snap ? op->snap : op->src;
            if (op->src_pinned && df_hash(src, op->n) != op->src_hash)
                df_violation("pinned H2D source rewritten by the host before its copy executed");
            memmove(op->dst, src, op->n);
            break;
        }
        case DF_MEMSET: mock_memset_exec((CUdeviceptr)(uintptr_t)op->dst, op->mval, op->melem, op->mcount); break;
        case DF_HOST: op->fn(op->ctx); break;
        case DF_KERNEL: mock_dispatch_kernel(op->node.func, &op->node); break;
        case DF_PSCATTER: df_scatter_rows(op->snap + 8, op->snap, op->grid, 4096u); break;
        case DF_SCATTER:
            df_scatter_rows((const unsigned char *)(uintptr_t)op->table, (const unsigned char *)(uintptr_t)op->staging,
                            op->grid, 0);
            break;
        case DF_RECORD:
            if (op->seq > op->ev->done) op->ev->done = op->seq;
            clock_gettime(CLOCK_MONOTONIC, &op->ev->base.ts);
            op->ev->base.recorded = 1;
            break;
        default: break;
    }
}

/* Runs the head op of s (a wait first runs the stream that holds its record). */
static void df_step(DfStream *s) {
    DfOp *op = s->head;
    if (!op) return;
    if (s->busy) {
        df_violation("cyclic stream dependency");
        abort();
    }
    s->busy = true;
    if (op->kind == DF_WAIT) {
        if (op->ev->done < op->seq) df_drain_until(op->wstream, op->ev, op->seq);
    } else {
        df_exec(op);
    }
    s->busy = false;
    s->head = op->next;
    if (!s->head) s->tail = NULL;
    free(op->snap);
    free(op);
}

static void df_drain_until(DfStream *s, DfEvent *e, uint64_t target) {
    while (e->done < target) {
        if (!s || !s->head) {
            df_violation("waited event can never complete");
            e->done = target;
            return;
        }
        df_step(s);
    }
}

static void df_drain(DfStream *s) {
    while (s && s->head) df_step(s);
}

/* True while a queued record or wait on any stream names e. */
static bool df_event_queued(const DfEvent *e) {
    for (DfStream *s = df_streams; s; s = s->next_all)
        for (DfOp *op = s->head; op; op = op->next)
            if (op->ev == e) return true;
    return false;
}

/* Frees destroyed events once no queued op names them. */
static void df_reap_events(void) {
    for (DfEvent **pp = &df_zombies; *pp;) {
        DfEvent *e = *pp;
        if (df_event_queued(e)) {
            pp = &e->zombie_next;
        } else {
            *pp = e->zombie_next;
            free(e);
        }
    }
}

static void df_drain_all(void) {
    for (bool again = true; again;) {
        again = false;
        for (DfStream *s = df_streams; s; s = s->next_all) {
            if (s->head) {
                df_drain(s);
                again = true;
            }
        }
    }
    df_reap_events();
}

/* True while a queued copy still reads or writes host bytes in [lo, hi). */
static bool df_pending_host(uintptr_t lo, uintptr_t hi) {
    for (DfStream *s = df_streams; s; s = s->next_all) {
        for (DfOp *op = s->head; op; op = op->next) {
            if (op->kind != DF_COPY) continue;
            uintptr_t d = (uintptr_t)op->dst, r = (uintptr_t)op->src;
            if ((d < hi && d + op->n > lo) || (!op->snap && r < hi && r + op->n > lo)) return true;
        }
    }
    return false;
}

static CUresult df_enqueue_host(CUstream s, MockHostFn fn, const void *ctx, size_t len) {
    if (!s || !fn || len > MOCK_HOST_CTX_MAX) return CUDA_ERROR_INVALID_VALUE;
    if (mock_capturing(s)) return mock_enqueue_host(s, fn, ctx, len);
    DfOp *op = (DfOp *)df_alloc(sizeof(DfOp));
    op->kind = DF_HOST;
    op->fn = fn;
    if (len) memcpy(op->ctx, ctx, len);
    df_push(s, op);
    return CUDA_SUCCESS;
}

static CUstream df_new_stream(unsigned int flags) {
    DfStream *s = (DfStream *)df_alloc(sizeof(DfStream));
    s->base.flags = flags;
    s->base.magic = MOCK_STREAM_MAGIC;
    s->base.enqueue_host = df_enqueue_host;
    s->next_all = df_streams;
    df_streams = s;
    return (CUstream)(void *)s;
}

/* The first stream is the base mock's capture stream; later ones never replace it. */
CUresult cuStreamCreate(CUstream *phStream, unsigned int Flags) {
    mock_log_call("cuStreamCreate");
    if (!phStream) return CUDA_ERROR_INVALID_VALUE;
    if (mock_fault("ALIEN_ML_MOCK_CUDA_FAIL_STREAM_CREATE")) return CUDA_ERROR_OUT_OF_MEMORY;
    *phStream = df_new_stream(Flags);
    if (!g_stream) g_stream = *phStream;
    return CUDA_SUCCESS;
}

CUresult cuStreamCreateWithPriority(CUstream *phStream, unsigned int Flags, int priority) {
    (void)priority;
    mock_log_call("cuStreamCreateWithPriority");
    if (!phStream) return CUDA_ERROR_INVALID_VALUE;
    *phStream = df_new_stream(Flags);
    return CUDA_SUCCESS;
}

CUresult cuCtxGetStreamPriorityRange(int *leastPriority, int *greatestPriority) {
    if (leastPriority) *leastPriority = 0;
    if (greatestPriority) *greatestPriority = -1;
    return CUDA_SUCCESS;
}

CUresult cuStreamSynchronize(CUstream hStream) {
    mock_log_call("cuStreamSynchronize");
    if (mock_fault("ALIEN_ML_MOCK_CUDA_FAIL_SYNC") || g_mock_ctx_fault) return CUDA_ERROR_INVALID_VALUE;
    if (!hStream) {
        if (mock_legacy_conflict()) return mock_capture_violation(CUDA_ERROR_STREAM_CAPTURE_IMPLICIT);
        df_drain_all();
        return CUDA_SUCCESS;
    }
    if (mock_capturing(hStream)) return mock_capture_violation(CUDA_ERROR_STREAM_CAPTURE_UNSUPPORTED);
    df_drain(df_stream(hStream));
    df_reap_events();
    return CUDA_SUCCESS;
}

CUresult cuCtxSynchronize(void) {
    df_drain_all();
    return CUDA_SUCCESS;
}

CUresult cuStreamDestroy_v2(CUstream hStream) {
    mock_log_call("cuStreamDestroy_v2");
    if (!hStream) return CUDA_ERROR_INVALID_VALUE;
    DfStream *s = df_stream(hStream);
    df_drain(s);
    if (hStream == g_stream) {
        if (g_capture) {
            free(g_capture->nodes);
            free(g_capture);
            g_capture = NULL;
            g_capture_invalid = 0;
        }
        g_stream = NULL;
    }
    for (DfStream **pp = &df_streams; *pp; pp = &(*pp)->next_all) {
        if (*pp == s) {
            *pp = s->next_all;
            break;
        }
    }
    free(s);
    return CUDA_SUCCESS;
}

CUresult cuStreamWaitEvent(CUstream hStream, CUevent hEvent, unsigned int Flags) {
    (void)Flags;
    mock_log_call("cuStreamWaitEvent");
    if (!hStream || !hEvent) return CUDA_ERROR_INVALID_VALUE;
    DfEvent *e = (DfEvent *)(void *)hEvent;
    if (!e->want || e->done >= e->want) return CUDA_SUCCESS;
    DfOp *op = (DfOp *)df_alloc(sizeof(DfOp));
    op->kind = DF_WAIT;
    op->ev = e;
    op->seq = e->want;
    op->wstream = e->last_stream;
    df_push(hStream, op);
    return CUDA_SUCCESS;
}

CUresult cuEventCreate(CUevent *phEvent, unsigned int Flags) {
    mock_log_call("cuEventCreate");
    if (!phEvent) return CUDA_ERROR_INVALID_VALUE;
    DfEvent *e = (DfEvent *)df_alloc(sizeof(DfEvent));
    e->base.flags = Flags;
    *phEvent = (CUevent)(void *)e;
    return CUDA_SUCCESS;
}

CUresult cuEventRecord(CUevent hEvent, CUstream hStream) {
    mock_log_call("cuEventRecord");
    if (!hEvent) return CUDA_ERROR_INVALID_VALUE;
    DfEvent *e = (DfEvent *)(void *)hEvent;
    if (!hStream || mock_capturing(hStream)) {
        /* The legacy stream completes once every stream drained; a capturing record is immediate (base mock). */
        if (!hStream) df_drain_all();
        e->want = e->done = ++df_seq;
        e->last_stream = NULL;
        clock_gettime(CLOCK_MONOTONIC, &e->base.ts);
        e->base.recorded = 1;
        return CUDA_SUCCESS;
    }
    DfOp *op = (DfOp *)df_alloc(sizeof(DfOp));
    op->kind = DF_RECORD;
    op->ev = e;
    op->seq = ++df_seq;
    e->want = op->seq;
    e->last_stream = df_stream(hStream);
    df_push(hStream, op);
    return CUDA_SUCCESS;
}

CUresult cuEventSynchronize(CUevent hEvent) {
    mock_log_call("cuEventSynchronize");
    if (!hEvent) return CUDA_ERROR_INVALID_VALUE;
    DfEvent *e = (DfEvent *)(void *)hEvent;
    if (e->done < e->want) df_drain_until(e->last_stream, e, e->want);
    return CUDA_SUCCESS;
}

CUresult cuEventQuery(CUevent hEvent) {
    if (!hEvent) return CUDA_ERROR_INVALID_VALUE;
    DfEvent *e = (DfEvent *)(void *)hEvent;
    return e->done >= e->want ? CUDA_SUCCESS : (CUresult)600; /* CUDA_ERROR_NOT_READY */
}

CUresult cuEventElapsedTime(float *pMilliseconds, CUevent hStart, CUevent hEnd) {
    if (!pMilliseconds || !hStart || !hEnd) return CUDA_ERROR_INVALID_VALUE;
    DfEvent *a = (DfEvent *)(void *)hStart, *b = (DfEvent *)(void *)hEnd;
    if (!a->base.recorded || !b->base.recorded || a->done < a->want || b->done < b->want) return (CUresult)600;
    double ms = (double)(b->base.ts.tv_sec - a->base.ts.tv_sec) * 1e3 +
                (double)(b->base.ts.tv_nsec - a->base.ts.tv_nsec) * 1e-6;
    *pMilliseconds = (float)(ms < 0.0 ? 0.0 : ms);
    return CUDA_SUCCESS;
}

/* As in CUDA, a queued record or wait may outlive the handle: free the event once none does. */
CUresult cuEventDestroy_v2(CUevent hEvent) {
    mock_log_call("cuEventDestroy_v2");
    if (!hEvent) return CUDA_ERROR_INVALID_VALUE;
    DfEvent *e = (DfEvent *)(void *)hEvent;
    if (df_event_queued(e)) {
        e->zombie_next = df_zombies;
        df_zombies = e;
    } else {
        free(e);
    }
    return CUDA_SUCCESS;
}

static void df_pin_add(void *p, size_t n, bool owned) {
    DfPin *q = (DfPin *)df_alloc(sizeof(DfPin));
    q->lo = (uintptr_t)p;
    q->hi = q->lo + n;
    q->owned = owned;
    q->next = df_pins;
    df_pins = q;
}

static CUresult df_pin_remove(void *p, bool owned) {
    for (DfPin **pp = &df_pins; *pp; pp = &(*pp)->next) {
        DfPin *q = *pp;
        if (q->lo != (uintptr_t)p || q->owned != owned) continue;
        if (df_pending_host(q->lo, q->hi))
            df_violation(owned ? "cuMemFreeHost with a pending copy" : "cuMemHostUnregister with a pending copy");
        *pp = q->next;
        free(q);
        return CUDA_SUCCESS;
    }
    return CUDA_ERROR_INVALID_VALUE;
}

CUresult cuMemHostAlloc(void **pp, size_t bytesize, unsigned int Flags) {
    (void)Flags;
    mock_log_call("cuMemHostAlloc");
    if (!pp) return CUDA_ERROR_INVALID_VALUE;
    void *p = NULL;
    if (posix_memalign(&p, 4096, bytesize ? bytesize : 1) != 0) return CUDA_ERROR_OUT_OF_MEMORY;
    df_pin_add(p, bytesize, true);
    *pp = p;
    return CUDA_SUCCESS;
}

CUresult cuMemFreeHost(void *p) {
    if (!p || df_pin_remove(p, true) != CUDA_SUCCESS) return CUDA_ERROR_INVALID_VALUE;
    free(p);
    return CUDA_SUCCESS;
}

CUresult cuMemHostRegister_v2(void *p, size_t bytesize, unsigned int Flags) {
    (void)Flags;
    mock_log_call("cuMemHostRegister_v2");
    if (!p || !bytesize) return CUDA_ERROR_INVALID_VALUE;
    for (DfPin *q = df_pins; q; q = q->next)
        if ((uintptr_t)p < q->hi && (uintptr_t)p + bytesize > q->lo) return (CUresult)712; /* already registered */
    df_pin_add(p, bytesize, false);
    return CUDA_SUCCESS;
}

CUresult cuMemHostUnregister(void *p) {
    return p ? df_pin_remove(p, false) : CUDA_ERROR_INVALID_VALUE;
}

static DfOp *df_copy_op(void *dst, const void *src, size_t n) {
    DfOp *op = (DfOp *)df_alloc(sizeof(DfOp));
    op->kind = DF_COPY;
    op->dst = dst;
    op->src = src;
    op->n = n;
    return op;
}

CUresult cuMemcpyHtoDAsync_v2(CUdeviceptr dstDevice, const void *srcHost, size_t ByteCount, CUstream hStream) {
    mock_log_call("cuMemcpyHtoDAsync_v2");
    if (ByteCount == 0) return CUDA_SUCCESS;
    if (dstDevice == 0 || !srcHost || !hStream) return CUDA_ERROR_INVALID_VALUE;
    if (mock_capturing(hStream)) return mock_base_cuMemcpyHtoDAsync_v2(dstDevice, srcHost, ByteCount, hStream);
    DfOp *op = df_copy_op((void *)(uintptr_t)dstDevice, srcHost, ByteCount);
    if (df_is_pinned(srcHost, ByteCount)) {
        op->src_pinned = true;
        op->src_hash = df_hash(srcHost, ByteCount);
    } else {
        op->snap = (unsigned char *)df_alloc(ByteCount);
        memcpy(op->snap, srcHost, ByteCount);
    }
    df_push(hStream, op);
    return CUDA_SUCCESS;
}

CUresult cuMemcpyDtoHAsync_v2(void *dstHost, CUdeviceptr srcDevice, size_t ByteCount, CUstream hStream) {
    mock_log_call("cuMemcpyDtoHAsync_v2");
    if (hStream && mock_capturing(hStream)) return mock_capture_violation(CUDA_ERROR_STREAM_CAPTURE_UNSUPPORTED);
    if (ByteCount == 0) return CUDA_SUCCESS;
    if (!dstHost || srcDevice == 0 || !hStream) return CUDA_ERROR_INVALID_VALUE;
    bool pinned = df_is_pinned(dstHost, ByteCount);
    df_push(hStream, df_copy_op(dstHost, (const void *)(uintptr_t)srcDevice, ByteCount));
    if (!pinned) df_drain(df_stream(hStream)); /* a pageable D2H returns only once it completed */
    return CUDA_SUCCESS;
}

CUresult cuMemcpyDtoDAsync_v2(CUdeviceptr dstDevice, CUdeviceptr srcDevice, size_t ByteCount, CUstream hStream) {
    mock_log_call("cuMemcpyDtoDAsync_v2");
    if (!hStream) return CUDA_ERROR_INVALID_VALUE;
    if (mock_capturing(hStream)) return mock_base_cuMemcpyDtoDAsync_v2(dstDevice, srcDevice, ByteCount, hStream);
    if (ByteCount == 0) return CUDA_SUCCESS;
    if (dstDevice == 0 || srcDevice == 0) return CUDA_ERROR_INVALID_VALUE;
    df_push(hStream, df_copy_op((void *)(uintptr_t)dstDevice, (const void *)(uintptr_t)srcDevice, ByteCount));
    return CUDA_SUCCESS;
}

CUresult cuMemcpyHtoD_v2(CUdeviceptr dstDevice, const void *srcHost, size_t ByteCount) {
    if (!mock_legacy_conflict()) df_drain_all();
    return mock_base_cuMemcpyHtoD_v2(dstDevice, srcHost, ByteCount);
}

CUresult cuMemcpyDtoH_v2(void *dstHost, CUdeviceptr srcDevice, size_t ByteCount) {
    if (!mock_legacy_conflict()) df_drain_all();
    return mock_base_cuMemcpyDtoH_v2(dstHost, srcDevice, ByteCount);
}

#ifndef ALIEN_ML_MOCK_OMIT_DTOD
CUresult cuMemcpyDtoD_v2(CUdeviceptr dstDevice, CUdeviceptr srcDevice, size_t ByteCount) {
    if (!mock_legacy_conflict()) df_drain_all();
    return mock_base_cuMemcpyDtoD_v2(dstDevice, srcDevice, ByteCount);
}
#endif

CUresult cuMemsetD8_v2(CUdeviceptr dstDevice, unsigned char uc, size_t N) {
    if (!mock_legacy_conflict()) df_drain_all();
    return mock_base_cuMemsetD8_v2(dstDevice, uc, N);
}

CUresult cuMemsetD16_v2(CUdeviceptr dstDevice, unsigned short us, size_t N) {
    if (!mock_legacy_conflict()) df_drain_all();
    return mock_base_cuMemsetD16_v2(dstDevice, us, N);
}

CUresult cuMemsetD32_v2(CUdeviceptr dstDevice, unsigned int ui, size_t N) {
    if (!mock_legacy_conflict()) df_drain_all();
    return mock_base_cuMemsetD32_v2(dstDevice, ui, N);
}

static CUresult df_memset_async(CUdeviceptr dst, unsigned int value, unsigned int elem, size_t count, CUstream s) {
    if (!s) return CUDA_ERROR_INVALID_VALUE;
    if (mock_capturing(s)) return mock_memset_async(dst, value, elem, count, s);
    if (count == 0) return CUDA_SUCCESS;
    if (dst == 0) return CUDA_ERROR_INVALID_VALUE;
    DfOp *op = (DfOp *)df_alloc(sizeof(DfOp));
    op->kind = DF_MEMSET;
    op->dst = (void *)(uintptr_t)dst;
    op->mval = value;
    op->melem = elem;
    op->mcount = count;
    df_push(s, op);
    return CUDA_SUCCESS;
}

CUresult cuMemsetD8Async(CUdeviceptr dstDevice, unsigned char uc, size_t N, CUstream hStream) {
    return df_memset_async(dstDevice, uc, 1u, N, hStream);
}

CUresult cuMemsetD16Async(CUdeviceptr dstDevice, unsigned short us, size_t N, CUstream hStream) {
    return df_memset_async(dstDevice, us, 2u, N, hStream);
}

CUresult cuMemsetD32Async(CUdeviceptr dstDevice, unsigned int ui, size_t N, CUstream hStream) {
    return df_memset_async(dstDevice, ui, 4u, N, hStream);
}

CUresult cuMemFree_v2(CUdeviceptr dptr) {
    if (!g_capture) df_drain_all();
    return mock_base_cuMemFree_v2(dptr);
}

CUresult cuLaunchKernel(CUfunction f, unsigned int gridDimX, unsigned int gridDimY, unsigned int gridDimZ,
                        unsigned int blockDimX, unsigned int blockDimY, unsigned int blockDimZ,
                        unsigned int sharedMemBytes, CUstream hStream, void **kernelParams, void **extra) {
    if (!f || !hStream) return CUDA_ERROR_INVALID_VALUE;
    if (mock_capturing(hStream) || strcmp(f->name, "alien_plan_batch_copy") == 0) {
        /* Recorded by the capture, or run in place once the stream drained (the copy table is caller memory). */
        if (!mock_capturing(hStream)) df_drain(df_stream(hStream));
        return mock_base_cuLaunchKernel(f, gridDimX, gridDimY, gridDimZ, blockDimX, blockDimY, blockDimZ,
                                        sharedMemBytes, hStream, kernelParams, extra);
    }
    mock_log_call("cuLaunchKernel");
    if (sharedMemBytes > (unsigned int)f->max_dynamic_smem || !kernelParams) return CUDA_ERROR_INVALID_VALUE;
    DfOp *op = (DfOp *)df_alloc(sizeof(DfOp));
    if (strcmp(f->name, "alien_bulk_param_scatter") == 0) {
        /* The driver snapshots the 4 KiB parameter block at launch. */
        op->kind = DF_PSCATTER;
        op->snap = (unsigned char *)df_alloc(4096u);
        memcpy(op->snap, kernelParams[0], 4096u);
        op->grid = gridDimX;
    } else if (strcmp(f->name, "alien_bulk_scatter") == 0) {
        op->kind = DF_SCATTER;
        memcpy(&op->staging, kernelParams[0], 8);
        memcpy(&op->table, kernelParams[1], 8);
        op->grid = gridDimX;
    } else {
        op->kind = DF_KERNEL;
        op->node.kind = MOCK_NODE_LAUNCH;
        op->node.func = f;
        op->node.gx = gridDimX;
        op->node.gy = gridDimY;
        op->node.gz = gridDimZ;
        op->node.bx = blockDimX;
        op->node.by = blockDimY;
        op->node.bz = blockDimZ;
        mock_snapshot_params(&op->node, f->name, kernelParams);
    }
    df_push(hStream, op);
    return CUDA_SUCCESS;
}

CUresult cuGraphLaunch(CUgraphExec hExec, CUstream hStream) {
    if (hStream && !g_capture) df_drain(df_stream(hStream));
    return mock_base_cuGraphLaunch(hExec, hStream);
}
