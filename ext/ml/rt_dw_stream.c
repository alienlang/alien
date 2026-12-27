#ifndef _GNU_SOURCE
#define _GNU_SOURCE
#endif
/* System adapter for the ALDW stream: file descriptors, threads, memory and typed CUDA driver calls. Wire
 * validation, layouts, transforms, worker state machines and queue transitions are the dw_fs_* leaves in
 * ext/ml/kernels/rt_dw_stream_leaves.aln. */
#include "rt_dw_stream.h"
#include "rt_device_abi.h"

#include <dlfcn.h>
#include <errno.h>
#include <fcntl.h>
#include <fenv.h>
#include <poll.h>
#include <pthread.h>
#include <stdbool.h>
#include <stdlib.h>
#include <string.h>
#include <sys/socket.h>
#include <sys/stat.h>
#include <unistd.h>

#include "rt_dw_stream_ptx.h"

#define DW_ALIGN 256u

/* Layout plan and host slot. Only the leaves read their fields. */
typedef struct { uint64_t opaque[30]; } DwPlan;
typedef struct { uint64_t opaque[3]; } DwHost;
typedef struct { uint64_t options, indices, host_ring, slab_ring, stage; } DwAllocSizes;
typedef struct { uint64_t copy[3][RT_DW_COLUMNS], a[22]; uint32_t blk[4]; uint64_t fault; void *args[3][12]; } DwCudaSubmitPlan;
enum { DW_FILE, DW_FD, DW_SOCKET, DW_MEM };
typedef struct { int32_t fd, kind; int64_t pos, end; const uint8_t *memory; size_t at, len; } DwSource;
enum { DW_CALL_POLL = 16, DW_CALL_PREAD, DW_CALL_RECV, DW_CALL_READ };
typedef struct { struct pollfd fds[2]; uint64_t done, want, total; int32_t call, nfds, timeout, phase; } DwRead;
enum { DW_ACT_WAIT = 1, DW_ACT_EXIT, DW_ACT_RUN, DW_ACT_FINISH };
typedef struct { int32_t act; uint32_t nonempty, notify; int32_t rc; uint64_t host, out, sequence; } DwStep;
enum { OUT_FREE, OUT_FILL, OUT_READY, OUT_LEASED, OUT_FAULTED };
typedef struct {
    rt_dw_gpu_slab_t view;
    int state;
    CUevent ready, consumed;
    bool released;
    CUstream compute;
} DwOutput;

#define DW_CUDA_SYMBOLS(X) \
    X(cuInit, cuInit, (unsigned)) \
    X(cuCtxGetCurrent, cuCtxGetCurrent, (CUcontext *)) \
    X(cuCtxGetDevice, cuCtxGetDevice, (CUdevice *)) \
    X(cuDeviceGetAttribute, cuDeviceGetAttribute, (int *, int, CUdevice)) \
    X(cuCtxPushCurrent, cuCtxPushCurrent_v2, (CUcontext)) \
    X(cuCtxPopCurrent, cuCtxPopCurrent_v2, (CUcontext *)) \
    X(cuMemHostAlloc, cuMemHostAlloc, (void **, size_t, unsigned)) \
    X(cuMemFreeHost, cuMemFreeHost, (void *)) \
    X(cuMemAlloc, cuMemAlloc_v2, (CUdeviceptr *, size_t)) \
    X(cuMemFree, cuMemFree_v2, (CUdeviceptr)) \
    X(cuMemcpyHtoD, cuMemcpyHtoD_v2, (CUdeviceptr, const void *, size_t)) \
    X(cuMemcpyHtoDAsync, cuMemcpyHtoDAsync_v2, (CUdeviceptr, const void *, size_t, CUstream)) \
    X(cuModuleLoadDataEx, cuModuleLoadDataEx, (CUmodule *, const void *, unsigned, CUjit_option *, void **)) \
    X(cuModuleUnload, cuModuleUnload, (CUmodule)) \
    X(cuModuleGetFunction, cuModuleGetFunction, (CUfunction *, CUmodule, const char *)) \
    X(cuStreamCreate, cuStreamCreate, (CUstream *, unsigned)) \
    X(cuStreamDestroy, cuStreamDestroy_v2, (CUstream)) \
    X(cuStreamSynchronize, cuStreamSynchronize, (CUstream)) \
    X(cuStreamWaitEvent, cuStreamWaitEvent, (CUstream, CUevent, unsigned)) \
    X(cuEventCreate, cuEventCreate, (CUevent *, unsigned)) \
    X(cuEventDestroy, cuEventDestroy_v2, (CUevent)) \
    X(cuEventRecord, cuEventRecord, (CUevent, CUstream)) \
    X(cuEventSynchronize, cuEventSynchronize, (CUevent)) \
    X(cuLaunchKernel, cuLaunchKernel, (CUfunction, unsigned, unsigned, unsigned, unsigned, unsigned, unsigned, \
                                    unsigned, CUstream, void **, void **))

typedef struct {
#define DW_DECLARE(field, symbol, args) CUresult (*field) args;
    DW_CUDA_SYMBOLS(DW_DECLARE)
#undef DW_DECLARE
    void *lib;
    CUcontext ctx;
    CUmodule module;
    CUfunction fn[3]; /* dense, hash, uhm */
    CUstream copy;
    CUevent input_done;
    CUdeviceptr slabs, stage, options;
} DwCuda;

struct rt_dw_stream {
    DwCuda cu;
    rt_dw_source_t source;
    rt_dw_stream_config_t cfg;
    DwHost host[RT_DW_HOST_SLOTS];
    DwOutput output[RT_DW_SLAB_SLOTS];
    DwPlan plan;
    uint8_t *scratch, *indices, *options;
    void *host_ring, *cpu_slabs;
    int cancel[2];
    pthread_mutex_t mutex;
    pthread_cond_t change;
    pthread_t producer, uploader;
    /* The leaves address the queue as one block starting at produced. */
    uint64_t produced, host_done, published, acquired;
    int32_t input_status, final_status;
    bool started, have_producer, have_uploader, stopping, input_ended, finished, cuda_faulted;
};

/* Freestanding zero-UND Alien leaves (ext/ml/kernels/rt_dw_stream_leaves.aln). */
extern uint32_t dw_fs_dense_bits(uint32_t xb, uint32_t mb, uint32_t ib);
extern uint64_t dw_fs_hash_ref(uint64_t id, uint64_t seed, uint64_t rows);
extern int32_t dw_fs_uhm_ref(int64_t *out, uint64_t max_len, const int64_t *ids, uint64_t ilen);
extern int32_t dw_fs_pack_options(uint8_t *options, const rt_dw_stream_config_t *cfg);
extern int32_t dw_fs_plan(DwPlan *plan, const rt_dw_stream_config_t *cfg);
extern int32_t dw_fs_alloc_sizes(const DwPlan *plan, const rt_dw_stream_config_t *cfg, DwAllocSizes *out);
extern int32_t dw_fs_init_slots(const DwPlan *plan, void *hr, uint64_t sb, uint32_t be, DwHost *h, DwOutput *o, uint64_t os);
extern int32_t dw_fs_decode(const DwPlan *plan, const rt_dw_stream_config_t *cfg, uint8_t *idx, DwHost *h, const uint8_t *p, uint64_t n);
extern int32_t dw_fs_bind_view(const DwPlan *plan, int32_t dt, const DwHost *h, rt_dw_gpu_slab_t *v, uint64_t seq);
extern int32_t dw_fs_cpu_transform(const DwPlan *plan, const rt_dw_stream_config_t *cfg, const uint8_t *opt, const DwHost *h, const rt_dw_gpu_slab_t *v);
extern int32_t dw_fs_mem_open_ok(const void *buf, uint64_t len);
extern int32_t dw_fs_read_step(DwSource *s, DwRead *r, uint8_t *scratch, size_t cap, int32_t stop, int64_t n, int32_t err, const uint8_t **frame, size_t *len);
extern int32_t dw_fs_rewind(void *ctx);
extern int32_t dw_fs_cuda_caps_ok(const uint32_t *one_ptr, uint64_t ctx, int32_t major);
extern int32_t dw_fs_cuda_submit_plan(const DwPlan *plan, const rt_dw_stream_config_t *cfg, uint64_t stg, uint64_t opt, const DwHost *h, const rt_dw_gpu_slab_t *v, DwCudaSubmitPlan *out);
extern int32_t dw_fs_produce_next(void *q, uint32_t repeat, DwStep *x, int32_t rc);
extern int32_t dw_fs_upload_next(void *q, DwOutput *o, uint64_t os, int32_t gpu, DwStep *x, int32_t rc);
extern int32_t dw_fs_upload_done(void *q, int32_t rc);
extern int32_t dw_fs_acquire_step(const void *q, uint32_t *slot_out);
extern int32_t dw_fs_acquire_commit(void *q, DwOutput *o, uint64_t os, uint32_t slot, uint64_t cu, rt_dw_gpu_slab_t *v);
extern int32_t dw_fs_release_match(const DwOutput *o, uint64_t os, const rt_dw_gpu_slab_t *slab, uint32_t *slot_out);
extern int32_t dw_fs_release_commit(void *q, DwOutput *o, uint64_t os, uint32_t slot, int32_t faulted);
extern int32_t dw_fs_any_leased(const DwOutput *o, uint64_t os);

/* C-ABI layout pins matching ext/ml/kernels/rt_dw_stream_leaves.aln. */
#define AT(T, f) offsetof(T, f)
#define QUEUE(f) (AT(rt_dw_stream_t, f) - AT(rt_dw_stream_t, produced))
typedef rt_dw_stream_config_t DwCfg;
typedef rt_dw_gpu_slab_t DwSlab;
_Static_assert(sizeof(size_t) == 8 && _Alignof(size_t) == 8 && sizeof(void *) == 8 && sizeof(bool) == 1 && sizeof(int) == 4, "64-bit LP64 ABI");
_Static_assert(sizeof(DwCfg) == 96 && AT(DwCfg, batch_size) == 0 && AT(DwCfg, d_dense) == 4 && AT(DwCfg, n_tables) == 8 &&
               AT(DwCfg, n_uhm_seqs) == 12 && AT(DwCfg, uhm_max_len) == 16 && AT(DwCfg, n_task_labels) == 20 &&
               AT(DwCfg, backend) == 24 && AT(DwCfg, repeat) == 28 && AT(DwCfg, sparse_offset_dtype) == 32 &&
               AT(DwCfg, max_sparse_ids) == 40 && AT(DwCfg, max_uhm_ids) == 48 && AT(DwCfg, max_frame_bytes) == 56 &&
               AT(DwCfg, table_rows) == 64 && AT(DwCfg, hash_seed) == 72 && AT(DwCfg, mean) == 80 && AT(DwCfg, inv_std) == 88, "config layout");
_Static_assert(sizeof(DwPlan) == 240 && sizeof(DwHost) == 24 && AT(DwOutput, view) == 0 && AT(DwOutput, state) == 272 && AT(DwOutput, released) == 296 &&
               AT(DwOutput, compute) == 304 && sizeof(DwAllocSizes) == 40 && AT(DwAllocSizes, stage) == 32 &&
               sizeof(DwCudaSubmitPlan) == 656 && AT(DwCudaSubmitPlan, a) == 168 && AT(DwCudaSubmitPlan, blk) == 344 &&
               AT(DwCudaSubmitPlan, fault) == 360 && AT(DwCudaSubmitPlan, args) == 368, "helper layouts");
_Static_assert(sizeof(DwSource) == 48 && AT(DwSource, kind) == 4 && AT(DwSource, pos) == 8 && AT(DwSource, end) == 16 &&
               AT(DwSource, memory) == 24 && AT(DwSource, at) == 32 && AT(DwSource, len) == 40 && sizeof(struct pollfd) == 8 &&
               AT(struct pollfd, events) == 4 && AT(struct pollfd, revents) == 6 && sizeof(short) == 2 && POLLIN == 1 && POLLNVAL == 32 &&
               sizeof(DwRead) == 56 && AT(DwRead, done) == 16 && AT(DwRead, want) == 24 && AT(DwRead, total) == 32 && AT(DwRead, call) == 40 &&
               AT(DwRead, nfds) == 44 && AT(DwRead, timeout) == 48 && AT(DwRead, phase) == 52, "source layouts");
_Static_assert(sizeof(DwStep) == 40 && AT(DwStep, nonempty) == 4 && AT(DwStep, notify) == 8 && AT(DwStep, rc) == 12 && AT(DwStep, host) == 16 &&
               AT(DwStep, out) == 24 && AT(DwStep, sequence) == 32, "worker step layout");
_Static_assert(sizeof(RtDlPtrArg) == 24 && AT(RtDlPtrArg, numel) == 8 && AT(RtDlPtrArg, dtype) == 16 && AT(RtDlPtrArg, flags) == 20 &&
               sizeof(DwSlab) == 272 && AT(DwSlab, bytes) == 8 && AT(DwSlab, sequence) == 16 && AT(DwSlab, d_dense_bf16) == 24 &&
               AT(DwSlab, d_weights) == 64 && AT(DwSlab, offsets) == 72 && AT(DwSlab, args) == 120 && AT(DwSlab, backend) == 264, "slab layout");
_Static_assert(QUEUE(host_done) == 8 && QUEUE(published) == 16 && QUEUE(acquired) == 24 && QUEUE(input_status) == 32 &&
               QUEUE(final_status) == 36 && QUEUE(started) == 40 && QUEUE(stopping) == 43 && QUEUE(input_ended) == 44 &&
               QUEUE(finished) == 45 && QUEUE(cuda_faulted) == 46, "queue layout");
_Static_assert(sizeof(rt_dw_shard_hdr_t) == RT_DW_HEADER_BYTES && AT(rt_dw_shard_hdr_t, offsets) == 64, "ALDW v1 layout");
_Static_assert(RT_DW_OK == 0 && RT_DW_AGAIN == 1 && RT_DW_EOF == 2 && RT_DW_INVALID == -1 && RT_DW_IO == -2 && RT_DW_FORMAT == -3 &&
               RT_DW_LIMIT == -4 && RT_DW_CUDA_ERROR == -6 && RT_DW_STOPPED == -9 && OUT_FREE == 0 && OUT_FILL == 1 && OUT_READY == 2 &&
               OUT_LEASED == 3 && OUT_FAULTED == 4 && RT_DW_HEADER_BYTES == 120 && RT_DW_COLUMNS == 7 && RT_DW_ARGS == 6 &&
               RT_DW_HOST_SLOTS == 3 && RT_DW_SLAB_SLOTS == 2 && RT_FFI_F32 == 0 && RT_FFI_I32 == 2 && RT_FFI_I64 == 4 && RT_FFI_BF16 == 8 &&
               DW_FILE == 0 && DW_SOCKET == 2 && DW_MEM == 3 && DW_CALL_READ == 19 && DW_ACT_FINISH == 4, "ALDW constants");
#undef QUEUE
#undef AT

/* Runs the system calls that dw_fs_read_step asks for until it returns a status. It polls the cancellation
 * descriptor before every read, including while waiting for the last bytes of a partial frame. */
static int dw_read_batch(void *ctx, uint8_t *scratch, size_t cap, int stop, const uint8_t **frame, size_t *len) {
    DwSource *s = ctx;
    DwRead r = {0};
    int64_t n = 0;
    int err = 0, call;
    while ((call = dw_fs_read_step(s, &r, scratch, cap, stop, n, err, frame, len)) >= DW_CALL_POLL) {
        uint8_t *p = call == DW_CALL_POLL ? NULL : scratch + r.done;
        n = call == DW_CALL_POLL ? poll(r.fds, (nfds_t)r.nfds, r.timeout)
            : call == DW_CALL_PREAD ? pread(s->fd, p, (size_t)r.want, (off_t)s->pos)
            : call == DW_CALL_RECV ? recv(s->fd, p, (size_t)r.want, MSG_DONTWAIT) : read(s->fd, p, (size_t)r.want);
        err = n >= 0 ? 0 : errno == EINTR ? 1 : errno == EAGAIN || errno == EWOULDBLOCK ? 2 : 3;
    }
    return call;
}

static void dw_source_close(void *ctx) {
    DwSource *s = ctx;
    if (s->fd >= 0) close(s->fd);
    free(s);
}

/* Takes ownership of spec.fd. A nonzero err reports a failed open through errno. */
static rt_dw_source_t dw_source_open(int err, DwSource spec) {
    DwSource *s = err ? NULL : malloc(sizeof(*s));
    if (!s) {
        if (spec.fd >= 0) close(spec.fd);
        errno = err ? err : ENOMEM;
        return (rt_dw_source_t){0};
    }
    *s = spec;
    return (rt_dw_source_t){dw_read_batch, spec.kind == DW_FILE || spec.kind == DW_MEM ? dw_fs_rewind : NULL, dw_source_close, s};
}

rt_dw_source_t rt_dw_source_file_open(const char *path) {
    struct stat info = {0};
    int fd = path ? open(path, O_RDONLY | O_CLOEXEC | O_NONBLOCK) : -1;
    int err = !path ? EINVAL : fd < 0 || fstat(fd, &info) ? errno : !S_ISREG(info.st_mode) || info.st_size < 0 ? EINVAL : 0;
    return dw_source_open(err, (DwSource){.fd = fd, .kind = DW_FILE, .end = info.st_size});
}

rt_dw_source_t rt_dw_source_fd_open(int fd) {
    int type = 0, copy = fcntl(fd, F_DUPFD_CLOEXEC, 0), err = copy < 0 ? errno : 0;
    socklen_t size = sizeof(type);
    bool sock = !err && getsockopt(copy, SOL_SOCKET, SO_TYPE, &type, &size) == 0;
    return dw_source_open(sock && type != SOCK_STREAM ? EINVAL : err, (DwSource){.fd = copy, .kind = sock ? DW_SOCKET : DW_FD});
}

rt_dw_source_t rt_dw_source_mem_open(const void *buf, size_t len) {
    return dw_source_open(dw_fs_mem_open_ok(buf, len) ? 0 : EINVAL, (DwSource){.fd = -1, .kind = DW_MEM, .memory = buf, .len = len});
}

uint16_t rt_dw_dense_ref(float x, float mean, float inv_std) {
    uint32_t b[3];
    memcpy(b, (float[3]){x, mean, inv_std}, sizeof(b));
    return (uint16_t)dw_fs_dense_bits(b[0], b[1], b[2]);
}

uint64_t rt_dw_hash_ref(uint64_t id, uint64_t seed, uint64_t rows) { return dw_fs_hash_ref(id, seed, rows); }

void rt_dw_uhm_ref(int64_t *out, size_t max_len, const int64_t *ids, size_t len) { (void)dw_fs_uhm_ref(out, max_len, ids, len); }

#include "rt_dw_stream_cuda.h"

/* Called under the mutex. Closing the writer wakes every poller even if
 * the source has not delivered any bytes or still owns its write end. */
static void dw_stop(rt_dw_stream_t *st) {
    st->stopping = true;
    if (st->cancel[1] >= 0) { close(st->cancel[1]); st->cancel[1] = -1; }
    pthread_cond_broadcast(&st->change);
}

static void *dw_produce(void *arg) {
    rt_dw_stream_t *st = arg;
    rt_dw_source_t *src = &st->source;
    DwStep x = {0};
    int rc = 0, act;
    pthread_mutex_lock(&st->mutex);
    do {
        act = dw_fs_produce_next(&st->produced, st->cfg.repeat, &x, rc);
        if (x.notify) pthread_cond_broadcast(&st->change);
        if (act == DW_ACT_WAIT) pthread_cond_wait(&st->change, &st->mutex);
        if (act < DW_ACT_RUN) continue;
        pthread_mutex_unlock(&st->mutex);
        const uint8_t *frame = NULL;
        size_t len = 0;
        rc = act == DW_ACT_FINISH ? src->rewind(src->ctx)
                                  : src->read_batch(src->ctx, st->scratch, st->cfg.max_frame_bytes, st->cancel[0], &frame, &len);
        if (act == DW_ACT_RUN && rc == RT_DW_OK) rc = dw_fs_decode(&st->plan, &st->cfg, st->indices, &st->host[x.host], frame, len);
        pthread_mutex_lock(&st->mutex);
    } while (act != DW_ACT_EXIT);
    pthread_mutex_unlock(&st->mutex);
    return NULL;
}

static void *dw_upload(void *arg) {
    rt_dw_stream_t *st = arg;
    DwStep x = {0};
    CUcontext ctx;
    bool gpu = st->cfg.backend == RT_DW_CUDA, bound = gpu && !st->cu.cuCtxPushCurrent(st->cu.ctx);
    int act, rc = gpu ? (bound ? RT_DW_OK : RT_DW_CUDA_ERROR) : fesetenv(FE_DFL_ENV) ? RT_DW_INVALID : RT_DW_OK;
    pthread_mutex_lock(&st->mutex);
    do {
        act = dw_fs_upload_next(&st->produced, st->output, sizeof(DwOutput), gpu, &x, rc);
        if (x.notify) pthread_cond_broadcast(&st->change);
        if (act == DW_ACT_WAIT) pthread_cond_wait(&st->change, &st->mutex);
        if (act < DW_ACT_RUN) continue;
        pthread_mutex_unlock(&st->mutex);
        DwHost *h = &st->host[x.host];
        DwOutput *o = &st->output[x.out];
        /* The ready event was recorded before publication. Only this worker
         * waits for DMA, and only to return the pinned storage to the reader. */
        if (act == DW_ACT_FINISH) rc = st->cu.cuEventSynchronize(st->cu.input_done) ? RT_DW_CUDA_ERROR : RT_DW_OK;
        else {
            (void)dw_fs_bind_view(&st->plan, st->cfg.sparse_offset_dtype, h, &o->view, x.sequence);
            rc = gpu ? dw_cuda_submit(st, h, o) : dw_fs_cpu_transform(&st->plan, &st->cfg, st->options, h, &o->view);
        }
        pthread_mutex_lock(&st->mutex);
    } while (act != DW_ACT_EXIT);
    if (bound && st->cu.cuCtxPopCurrent(&ctx)) x.rc = RT_DW_CUDA_ERROR;
    (void)dw_fs_upload_done(&st->produced, x.rc);
    dw_stop(st);
    pthread_mutex_unlock(&st->mutex);
    return NULL;
}

static int dw_cancel_pipe(int fds[2]) {
#ifdef __linux__
    return pipe2(fds, O_CLOEXEC);
#else
    if (pipe(fds)) return -1;
    if (fcntl(fds[0], F_SETFD, FD_CLOEXEC) == 0 && fcntl(fds[1], F_SETFD, FD_CLOEXEC) == 0) return 0;
    close(fds[0]); close(fds[1]);
    fds[0] = fds[1] = -1;
    return -1;
#endif
}

static void dw_join(rt_dw_stream_t *st) {
    if (st->have_producer) pthread_join(st->producer, NULL);
    if (st->have_uploader) pthread_join(st->uploader, NULL);
}

static void dw_free(rt_dw_stream_t *st, bool copy_drained) {
    if (st->cu.lib) dw_cuda_free(st, copy_drained);
    else free(st->host_ring);
    free(st->cpu_slabs);
    free(st->indices);
    free(st->scratch);
    free(st->options);
    for (int i = 0; i < 2; ++i)
        if (st->cancel[i] >= 0) close(st->cancel[i]);
    pthread_cond_destroy(&st->change);
    pthread_mutex_destroy(&st->mutex);
    free(st);
}

/* Allocates everything whose size the plan fixes, and selects the backend. The caller frees st on failure. */
static int dw_setup(rt_dw_stream_t *st) {
    const uint32_t backend = st->cfg.backend;
    DwAllocSizes sz;
    int rc = dw_fs_plan(&st->plan, &st->cfg);
    if (rc != RT_DW_OK) return rc;
    (void)dw_fs_alloc_sizes(&st->plan, &st->cfg, &sz);
    if (dw_cancel_pipe(st->cancel)) return RT_DW_IO;
    /* Memory sources return borrowed frames, so they need no scratch. */
    bool scratch = st->source.read_batch != dw_read_batch || ((DwSource *)st->source.ctx)->kind != DW_MEM;
    st->options = malloc(sz.options ? (size_t)sz.options : 1);
    st->indices = malloc((size_t)sz.indices);
    if (scratch) st->scratch = malloc(st->cfg.max_frame_bytes);
    if (!st->options || !st->indices || (scratch && !st->scratch)) return RT_DW_NOMEM;
    (void)dw_fs_pack_options(st->options, &st->cfg);
    rc = backend == RT_DW_CPU ? RT_DW_UNAVAILABLE : dw_cuda_open(&st->cu);
    if (rc == RT_DW_UNAVAILABLE && backend != RT_DW_CUDA) {
        st->cfg.backend = RT_DW_CPU;
        st->host_ring = aligned_alloc(DW_ALIGN, (size_t)sz.host_ring);
        st->cpu_slabs = aligned_alloc(DW_ALIGN, (size_t)sz.slab_ring);
        rc = st->host_ring && st->cpu_slabs ? RT_DW_OK : RT_DW_NOMEM;
    } else if (rc == RT_DW_OK) {
        st->cfg.backend = RT_DW_CUDA;
        rc = dw_cuda_setup(st, &sz);
    }
    if (rc == RT_DW_OK)
        (void)dw_fs_init_slots(&st->plan, st->host_ring, st->cu.slabs ? st->cu.slabs : (uintptr_t)st->cpu_slabs,
                               st->cfg.backend, st->host, st->output, sizeof(DwOutput));
    return rc;
}

int rt_dw_stream_create(rt_dw_stream_t **out, rt_dw_source_t source, const rt_dw_stream_config_t *config) {
    if (!out) return RT_DW_INVALID;
    *out = NULL;
    if (!config || !source.read_batch || (config->repeat && !source.rewind)) return RT_DW_INVALID;
    rt_dw_stream_t *st = calloc(1, sizeof(*st));
    if (!st) return RT_DW_NOMEM;
    st->cancel[0] = st->cancel[1] = -1;
    if (pthread_mutex_init(&st->mutex, NULL)) { free(st); return RT_DW_IO; }
    if (pthread_cond_init(&st->change, NULL)) { pthread_mutex_destroy(&st->mutex); free(st); return RT_DW_IO; }
    st->cfg = *config;
    st->source = source;
    int rc = dw_setup(st);
    if (rc == RT_DW_OK) *out = st;
    else dw_free(st, false);
    return rc;
}

int rt_dw_stream_start(rt_dw_stream_t *st) {
    if (!st) return RT_DW_INVALID;
    pthread_mutex_lock(&st->mutex);
    bool invalid = st->started || st->stopping;
    pthread_mutex_unlock(&st->mutex);
    if (invalid) return RT_DW_INVALID;
    if (pthread_create(&st->producer, NULL, dw_produce, st)) return RT_DW_IO;
    st->have_producer = true;
    if (pthread_create(&st->uploader, NULL, dw_upload, st)) {
        pthread_mutex_lock(&st->mutex);
        dw_stop(st);
        pthread_mutex_unlock(&st->mutex);
        pthread_join(st->producer, NULL);
        st->have_producer = false;
        return RT_DW_IO;
    }
    st->have_uploader = st->started = true;
    return RT_DW_OK;
}

int rt_dw_stream_acquire_gpu_batch(rt_dw_stream_t *st, uint64_t stream, rt_dw_gpu_slab_t *out) {
    if (!st || !out || !st->started || (stream && st->cfg.backend != RT_DW_CUDA)) return RT_DW_INVALID;
    int lock = pthread_mutex_trylock(&st->mutex);
    if (lock) return lock == EBUSY ? RT_DW_AGAIN : RT_DW_IO;
    uint32_t slot = 0;
    int rc = dw_fs_acquire_step(&st->produced, &slot);
    if (rc == RT_DW_OK && st->cu.lib && st->cu.cuStreamWaitEvent((CUstream)(uintptr_t)stream, st->output[slot].ready, 0))
        rc = RT_DW_CUDA_ERROR;
    if (rc == RT_DW_OK) (void)dw_fs_acquire_commit(&st->produced, st->output, sizeof(DwOutput), slot, stream, out);
    pthread_mutex_unlock(&st->mutex);
    return rc;
}

int rt_dw_stream_release_gpu_batch(rt_dw_stream_t *st, const rt_dw_gpu_slab_t *slab) {
    if (!st || !slab || !st->started) return RT_DW_INVALID;
    pthread_mutex_lock(&st->mutex);
    uint32_t slot = 0;
    int rc = RT_DW_INVALID;
    if (dw_fs_release_match(st->output, sizeof(DwOutput), slab, &slot)) {
        bool faulted = st->cu.lib && st->cu.cuEventRecord(st->output[slot].consumed, st->output[slot].compute);
        rc = dw_fs_release_commit(&st->produced, st->output, sizeof(DwOutput), slot, faulted);
        if (faulted) dw_stop(st);
        else pthread_cond_broadcast(&st->change);
    }
    pthread_mutex_unlock(&st->mutex);
    return rc;
}

int rt_dw_stream_destroy(rt_dw_stream_t *st) {
    if (!st) return RT_DW_INVALID;
    pthread_mutex_lock(&st->mutex);
    CUcontext cur = NULL;
    const bool gpu = st->cu.lib != NULL, faulted = st->cuda_faulted;
    const bool ctx_ok = !gpu || (!st->cu.cuCtxGetCurrent(&cur) && cur == st->cu.ctx);
    int rc = !ctx_ok && !faulted ? RT_DW_INVALID : dw_fs_any_leased(st->output, sizeof(DwOutput)) ? RT_DW_BUSY : RT_DW_OK;
    if (rc == RT_DW_OK) dw_stop(st);
    pthread_mutex_unlock(&st->mutex);
    if (rc != RT_DW_OK) return rc;
    dw_join(st);
    if (gpu) rc = faulted ? RT_DW_CUDA_ERROR : dw_cuda_drain(st);
    if (rc != RT_DW_OK) st->cuda_faulted = true;
    bool copy_drained = rc != RT_DW_OK && ctx_ok && (!st->cu.copy || !st->cu.cuStreamSynchronize(st->cu.copy));
    if (st->source.close) st->source.close(st->source.ctx);
    dw_free(st, copy_drained);
    return rc;
}
