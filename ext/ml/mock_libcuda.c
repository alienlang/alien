#define _GNU_SOURCE
#include <errno.h>
#include <fcntl.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include <unistd.h>

#include "rt_device_abi.h"

#define CUDA_ERROR_INVALID_VALUE 1
#define CUDA_ERROR_OUT_OF_MEMORY 2
#define CUDA_ERROR_ILLEGAL_STATE 401
#define CUDA_ERROR_STREAM_CAPTURE_UNSUPPORTED 900
#define CUDA_ERROR_STREAM_CAPTURE_INVALIDATED 901
#define CUDA_ERROR_STREAM_CAPTURE_IMPLICIT 906
#define MOCK_STREAM_NON_BLOCKING 1u

struct CUctx_st {
    int dev;
    int refcount;
};

struct CUfunc_st {
    char name[128];
    struct CUfunc_st *next;
};

struct CUmod_st {
    size_t image_len;
    struct CUfunc_st *funcs;
};

struct CUstream_st {
    unsigned int flags;
};

struct CUevent_st {
    unsigned int flags;
    int recorded;
    struct timespec ts;
};

static struct CUctx_st g_primary_ctx = {0, 0};
static CUstream g_stream;

/* Mock CUDA Graphs. Work queued on a capturing stream is recorded instead of
 * executed and replayed by cuGraphLaunch. Calls the CUDA driver forbids during
 * capture (synchronizing the capturing stream, legacy-stream copies while a
 * blocking stream captures, cuMemFree, and cuMemAlloc outside relaxed mode)
 * fail and invalidate the capture, as on real hardware. */
enum { MOCK_NODE_MEMSET = 1, MOCK_NODE_MEMCPY_D2D = 2, MOCK_NODE_MEMCPY_H2D = 3, MOCK_NODE_KERNEL = 4 };

struct mock_node {
    int kind;
    CUdeviceptr dst;
    CUdeviceptr src;
    const void *host_src;
    size_t count;
    unsigned int value;
    unsigned int elem_size;
};

struct CUgraph_st {
    struct mock_node *nodes;
    size_t len;
    size_t cap;
};

struct CUgraphExec_st {
    struct mock_node *nodes;
    size_t len;
};

static struct CUgraph_st *g_capture;
static int g_capture_mode;
static int g_capture_invalid;

static int mock_fault(const char *name) {
    const char *setting = getenv(name);
    return setting && strcmp(setting, "1") == 0;
}

static void mock_log_call(const char *name) {
    const char *log_path = getenv("ALIEN_ML_MOCK_CUDA_LOG");
    if (!log_path || log_path[0] == '\0') {
        return;
    }
    int fd = open(log_path, O_WRONLY | O_CREAT | O_APPEND | O_NOFOLLOW | O_CLOEXEC, 0600);
    if (fd < 0) {
        return;
    }
    char buf[128];
    size_t len = strlen(name);
    if (len + 1 >= sizeof(buf)) {
        len = sizeof(buf) - 2;
    }
    memcpy(buf, name, len);
    buf[len] = '\n';
    ssize_t wr = write(fd, buf, len + 1);
    (void)wr;
    close(fd);
}

static int mock_num_gpus(void) {
    const char *env = getenv("ALIEN_ML_MOCK_NUM_GPUS");
    if (!env || env[0] == '\0') {
        return 4;
    }
    errno = 0;
    char *end = NULL;
    long v = strtol(env, &end, 10);
    if (errno != 0 || !end || *end != '\0' || v < 0 || v > 256) {
        return 4;
    }
    return (int)v;
}

static int mock_capturing(CUstream s) {
    return g_capture != NULL && s != NULL && s == g_stream;
}

/* Fails a call that conflicts with the active capture and invalidates it. */
static CUresult mock_capture_violation(CUresult code) {
    if (g_capture) g_capture_invalid = 1;
    return code;
}

/* Legacy-stream work is invalid while a blocking (non-NON_BLOCKING) stream captures. */
static int mock_legacy_conflict(void) {
    return g_capture != NULL && g_stream != NULL && (g_stream->flags & MOCK_STREAM_NON_BLOCKING) == 0;
}

static CUresult mock_record(struct mock_node n) {
    if (g_capture_invalid) return CUDA_ERROR_STREAM_CAPTURE_INVALIDATED;
    if (g_capture->len == g_capture->cap) {
        size_t ncap = g_capture->cap ? g_capture->cap * 2 : 16;
        struct mock_node *nn = (struct mock_node *)realloc(g_capture->nodes, ncap * sizeof(*nn));
        if (!nn) return mock_capture_violation(CUDA_ERROR_OUT_OF_MEMORY);
        g_capture->nodes = nn;
        g_capture->cap = ncap;
    }
    g_capture->nodes[g_capture->len++] = n;
    return CUDA_SUCCESS;
}

static void mock_memset_exec(CUdeviceptr dst, unsigned int value, unsigned int elem_size, size_t count) {
    if (count == 0 || dst == 0) return;
    if (elem_size == 1) {
        memset((void *)(uintptr_t)dst, (int)(value & 0xFFu), count);
    } else if (elem_size == 2) {
        uint16_t *p = (uint16_t *)(uintptr_t)dst;
        for (size_t i = 0; i < count; ++i) p[i] = (uint16_t)value;
    } else {
        uint32_t *p = (uint32_t *)(uintptr_t)dst;
        for (size_t i = 0; i < count; ++i) p[i] = (uint32_t)value;
    }
}

static CUresult mock_memset_async(CUdeviceptr dst, unsigned int value, unsigned int elem_size,
                                  size_t count, CUstream stream) {
    if (!stream || stream != g_stream) return CUDA_ERROR_INVALID_VALUE;
    if (count == 0) return CUDA_SUCCESS;
    if (dst == 0) return CUDA_ERROR_INVALID_VALUE;
    if (mock_capturing(stream)) {
        struct mock_node n = {MOCK_NODE_MEMSET, dst, 0, NULL, count, value, elem_size};
        return mock_record(n);
    }
    mock_memset_exec(dst, value, elem_size, count);
    return CUDA_SUCCESS;
}

CUresult cuInit(unsigned int Flags) {
    (void)Flags;
    mock_log_call("cuInit");
    return CUDA_SUCCESS;
}

CUresult cuDeviceGetCount(int *count) {
    mock_log_call("cuDeviceGetCount");
    if (!count) {
        return CUDA_ERROR_INVALID_VALUE;
    }
    *count = mock_num_gpus();
    return CUDA_SUCCESS;
}

CUresult cuDeviceGet(CUdevice *device, int ordinal) {
    mock_log_call("cuDeviceGet");
    if (!device || ordinal < 0 || ordinal >= mock_num_gpus()) {
        return CUDA_ERROR_INVALID_VALUE;
    }
    *device = ordinal;
    return CUDA_SUCCESS;
}

CUresult cuDeviceGetName(char *name, int len, CUdevice dev) {
    mock_log_call("cuDeviceGetName");
    if (!name || len <= 0 || dev < 0 || dev >= mock_num_gpus()) {
        return CUDA_ERROR_INVALID_VALUE;
    }
    static const char MOCK_NAME[] = "Mock-A100-SXM4-80GB";
    size_t copy_len = sizeof(MOCK_NAME) - 1;
    if (copy_len >= (size_t)len) {
        copy_len = (size_t)len - 1;
    }
    memcpy(name, MOCK_NAME, copy_len);
    name[copy_len] = '\0';
    return CUDA_SUCCESS;
}

CUresult cuDeviceGetAttribute(int *pi, int attrib, CUdevice dev) {
    mock_log_call("cuDeviceGetAttribute");
    if (!pi || dev < 0 || dev >= mock_num_gpus()) {
        return CUDA_ERROR_INVALID_VALUE;
    }
    if (attrib == 75) {
        *pi = 8;
    } else if (attrib == 76) {
        *pi = 0;
    } else {
        *pi = 0;
    }
    return CUDA_SUCCESS;
}

CUresult cuDevicePrimaryCtxRetain(CUcontext *pctx, CUdevice dev) {
    mock_log_call("cuDevicePrimaryCtxRetain");
    if (!pctx || dev < 0) {
        return CUDA_ERROR_INVALID_VALUE;
    }
    g_primary_ctx.dev = dev;
    g_primary_ctx.refcount++;
    *pctx = &g_primary_ctx;
    return CUDA_SUCCESS;
}

CUresult cuCtxSetCurrent(CUcontext ctx) {
    (void)ctx;
    mock_log_call("cuCtxSetCurrent");
    return CUDA_SUCCESS;
}

CUresult cuDevicePrimaryCtxRelease(CUdevice dev) {
    (void)dev;
    mock_log_call("cuDevicePrimaryCtxRelease");
    if (g_primary_ctx.refcount > 0) {
        g_primary_ctx.refcount--;
    }
    return CUDA_SUCCESS;
}

CUresult cuDevicePrimaryCtxRelease_v2(CUdevice dev) {
    return cuDevicePrimaryCtxRelease(dev);
}

CUresult cuMemAlloc_v2(CUdeviceptr *dptr, size_t bytesize) {
    mock_log_call("cuMemAlloc_v2");
    if (!dptr) {
        return CUDA_ERROR_INVALID_VALUE;
    }
    if (g_capture && g_capture_mode != CU_STREAM_CAPTURE_MODE_RELAXED) {
        return mock_capture_violation(CUDA_ERROR_STREAM_CAPTURE_UNSUPPORTED);
    }
    size_t sz = bytesize ? bytesize : 1;
    if (mock_fault("ALIEN_ML_MOCK_CUDA_LIMIT_ALLOC") && sz > 256) {
        return CUDA_ERROR_OUT_OF_MEMORY;
    }
    void *p = malloc(sz);
    if (!p) {
        return CUDA_ERROR_OUT_OF_MEMORY;
    }
    *dptr = (CUdeviceptr)(uintptr_t)p;
    return CUDA_SUCCESS;
}

CUresult cuMemFree_v2(CUdeviceptr dptr) {
    mock_log_call("cuMemFree_v2");
    if (g_capture) {
        return mock_capture_violation(CUDA_ERROR_STREAM_CAPTURE_UNSUPPORTED);
    }
    if (dptr != 0) {
        free((void *)(uintptr_t)dptr);
    }
    return CUDA_SUCCESS;
}

CUresult cuMemcpyHtoD_v2(CUdeviceptr dstDevice, const void *srcHost, size_t ByteCount) {
    mock_log_call("cuMemcpyHtoD_v2");
    if (mock_legacy_conflict()) return mock_capture_violation(CUDA_ERROR_STREAM_CAPTURE_IMPLICIT);
    if (ByteCount == 0) {
        return CUDA_SUCCESS;
    }
    if (dstDevice == 0 || !srcHost) {
        return CUDA_ERROR_INVALID_VALUE;
    }
    memcpy((void *)(uintptr_t)dstDevice, srcHost, ByteCount);
    return CUDA_SUCCESS;
}

CUresult cuMemcpyDtoH_v2(void *dstHost, CUdeviceptr srcDevice, size_t ByteCount) {
    mock_log_call("cuMemcpyDtoH_v2");
    if (mock_legacy_conflict()) return mock_capture_violation(CUDA_ERROR_STREAM_CAPTURE_IMPLICIT);
    if (mock_fault("ALIEN_ML_MOCK_CUDA_FAIL_DTOH")) return CUDA_ERROR_INVALID_VALUE;
    if (ByteCount == 0) {
        return CUDA_SUCCESS;
    }
    if (!dstHost || srcDevice == 0) {
        return CUDA_ERROR_INVALID_VALUE;
    }
    memcpy(dstHost, (const void *)(uintptr_t)srcDevice, ByteCount);
    return CUDA_SUCCESS;
}

CUresult cuMemsetD8_v2(CUdeviceptr dstDevice, unsigned char uc, size_t N) {
    mock_log_call("cuMemsetD8_v2");
    if (mock_legacy_conflict()) return mock_capture_violation(CUDA_ERROR_STREAM_CAPTURE_IMPLICIT);
    if (N == 0) {
        return CUDA_SUCCESS;
    }
    if (dstDevice == 0) {
        return CUDA_ERROR_INVALID_VALUE;
    }
    memset((void *)(uintptr_t)dstDevice, (int)uc, N);
    return CUDA_SUCCESS;
}

CUresult cuMemsetD16_v2(CUdeviceptr dstDevice, unsigned short us, size_t N) {
    mock_log_call("cuMemsetD16_v2");
    if (mock_legacy_conflict()) return mock_capture_violation(CUDA_ERROR_STREAM_CAPTURE_IMPLICIT);
    if (N == 0) {
        return CUDA_SUCCESS;
    }
    if (dstDevice == 0) {
        return CUDA_ERROR_INVALID_VALUE;
    }
    uint16_t *p = (uint16_t *)(uintptr_t)dstDevice;
    for (size_t i = 0; i < N; ++i) {
        p[i] = (uint16_t)us;
    }
    return CUDA_SUCCESS;
}

CUresult cuMemsetD32_v2(CUdeviceptr dstDevice, unsigned int ui, size_t N) {
    mock_log_call("cuMemsetD32_v2");
    if (mock_legacy_conflict()) return mock_capture_violation(CUDA_ERROR_STREAM_CAPTURE_IMPLICIT);
    if (N == 0) {
        return CUDA_SUCCESS;
    }
    if (dstDevice == 0) {
        return CUDA_ERROR_INVALID_VALUE;
    }
    uint32_t *p = (uint32_t *)(uintptr_t)dstDevice;
    for (size_t i = 0; i < N; ++i) {
        p[i] = (uint32_t)ui;
    }
    return CUDA_SUCCESS;
}

CUresult cuMemsetD8Async(CUdeviceptr dstDevice, unsigned char uc, size_t N, CUstream stream) {
    mock_log_call("cuMemsetD8Async");
    return mock_memset_async(dstDevice, uc, 1u, N, stream);
}

CUresult cuMemsetD16Async(CUdeviceptr dstDevice, unsigned short us, size_t N, CUstream stream) {
    mock_log_call("cuMemsetD16Async");
    return mock_memset_async(dstDevice, us, 2u, N, stream);
}

CUresult cuMemsetD32Async(CUdeviceptr dstDevice, unsigned int ui, size_t N, CUstream stream) {
    mock_log_call("cuMemsetD32Async");
    return mock_memset_async(dstDevice, ui, 4u, N, stream);
}

CUresult cuMemcpyDtoD_v2(CUdeviceptr dstDevice, CUdeviceptr srcDevice, size_t ByteCount) {
    mock_log_call("cuMemcpyDtoD_v2");
    if (mock_legacy_conflict()) return mock_capture_violation(CUDA_ERROR_STREAM_CAPTURE_IMPLICIT);
    if (ByteCount == 0) {
        return CUDA_SUCCESS;
    }
    if (dstDevice == 0 || srcDevice == 0) {
        return CUDA_ERROR_INVALID_VALUE;
    }
    memmove((void *)(uintptr_t)dstDevice, (const void *)(uintptr_t)srcDevice, ByteCount);
    return CUDA_SUCCESS;
}

CUresult cuMemcpyHtoDAsync_v2(CUdeviceptr dstDevice, const void *srcHost, size_t ByteCount, CUstream hStream) {
    mock_log_call("cuMemcpyHtoDAsync_v2");
    if (ByteCount == 0) {
        return CUDA_SUCCESS;
    }
    if (dstDevice == 0 || !srcHost) {
        return CUDA_ERROR_INVALID_VALUE;
    }
    if (mock_capturing(hStream)) {
        /* A captured HtoD node re-reads srcHost on every replay. */
        struct mock_node n = {MOCK_NODE_MEMCPY_H2D, dstDevice, 0, srcHost, ByteCount, 0, 1};
        return mock_record(n);
    }
    memcpy((void *)(uintptr_t)dstDevice, srcHost, ByteCount);
    return CUDA_SUCCESS;
}

CUresult cuMemcpyDtoHAsync_v2(void *dstHost, CUdeviceptr srcDevice, size_t ByteCount, CUstream hStream) {
    mock_log_call("cuMemcpyDtoHAsync_v2");
    if (mock_capturing(hStream)) return mock_capture_violation(CUDA_ERROR_STREAM_CAPTURE_UNSUPPORTED);
    if (ByteCount == 0) {
        return CUDA_SUCCESS;
    }
    if (!dstHost || srcDevice == 0) {
        return CUDA_ERROR_INVALID_VALUE;
    }
    memcpy(dstHost, (const void *)(uintptr_t)srcDevice, ByteCount);
    return CUDA_SUCCESS;
}

CUresult cuMemcpyDtoDAsync_v2(CUdeviceptr dstDevice, CUdeviceptr srcDevice, size_t ByteCount, CUstream hStream) {
    mock_log_call("cuMemcpyDtoDAsync_v2");
    if (!hStream || hStream != g_stream) return CUDA_ERROR_INVALID_VALUE;
    if (ByteCount == 0) {
        return CUDA_SUCCESS;
    }
    if (dstDevice == 0 || srcDevice == 0) {
        return CUDA_ERROR_INVALID_VALUE;
    }
    if (mock_capturing(hStream)) {
        struct mock_node n = {MOCK_NODE_MEMCPY_D2D, dstDevice, srcDevice, NULL, ByteCount, 0, 1};
        return mock_record(n);
    }
    memmove((void *)(uintptr_t)dstDevice, (const void *)(uintptr_t)srcDevice, ByteCount);
    return CUDA_SUCCESS;
}

CUresult cuModuleLoadDataEx(CUmodule *module, const void *image, unsigned int numOptions,
                            CUjit_option *options, void **optionValues) {
    (void)numOptions;
    (void)options;
    (void)optionValues;
    mock_log_call("cuModuleLoadDataEx");
    if (!module || !image) {
        return CUDA_ERROR_INVALID_VALUE;
    }
    struct CUmod_st *m = (struct CUmod_st *)calloc(1, sizeof(*m));
    if (!m) {
        return CUDA_ERROR_OUT_OF_MEMORY;
    }
    m->image_len = strlen((const char *)image);
    *module = m;
    return CUDA_SUCCESS;
}

CUresult cuModuleGetFunction(CUfunction *hfunc, CUmodule hmod, const char *name) {
    mock_log_call("cuModuleGetFunction");
    if (!hfunc || !hmod || !name) {
        return CUDA_ERROR_INVALID_VALUE;
    }
    struct CUfunc_st *f = (struct CUfunc_st *)calloc(1, sizeof(*f));
    if (!f) {
        return CUDA_ERROR_OUT_OF_MEMORY;
    }
    size_t nlen = strlen(name);
    if (nlen >= sizeof(f->name)) {
        nlen = sizeof(f->name) - 1;
    }
    memcpy(f->name, name, nlen);
    f->name[nlen] = '\0';
    f->next = hmod->funcs;
    hmod->funcs = f;
    *hfunc = f;
    return CUDA_SUCCESS;
}

CUresult cuModuleUnload(CUmodule hmod) {
    mock_log_call("cuModuleUnload");
    if (!hmod) {
        return CUDA_ERROR_INVALID_VALUE;
    }
    struct CUfunc_st *cur = hmod->funcs;
    while (cur) {
        struct CUfunc_st *next = cur->next;
        free(cur);
        cur = next;
    }
    free(hmod);
    return CUDA_SUCCESS;
}

CUresult cuLaunchKernel(CUfunction f,
                        unsigned int gridDimX, unsigned int gridDimY, unsigned int gridDimZ,
                        unsigned int blockDimX, unsigned int blockDimY, unsigned int blockDimZ,
                        unsigned int sharedMemBytes, CUstream hStream,
                        void **kernelParams, void **extra) {
    (void)gridDimX;
    (void)gridDimY;
    (void)gridDimZ;
    (void)blockDimX;
    (void)blockDimY;
    (void)blockDimZ;
    (void)sharedMemBytes;
    (void)kernelParams;
    (void)extra;
    mock_log_call("cuLaunchKernel");
    if (!f || !hStream || hStream != g_stream) {
        return CUDA_ERROR_INVALID_VALUE;
    }
    if (mock_capturing(hStream)) {
        struct mock_node n = {MOCK_NODE_KERNEL, 0, 0, NULL, 0, 0, 0};
        return mock_record(n);
    }
    return CUDA_SUCCESS;
}

CUresult cuStreamCreate(CUstream *phStream, unsigned int Flags) {
    mock_log_call("cuStreamCreate");
    if (!phStream) {
        return CUDA_ERROR_INVALID_VALUE;
    }
    if (mock_fault("ALIEN_ML_MOCK_CUDA_FAIL_STREAM_CREATE")) return CUDA_ERROR_OUT_OF_MEMORY;
    struct CUstream_st *s = (struct CUstream_st *)calloc(1, sizeof(*s));
    if (!s) {
        return CUDA_ERROR_OUT_OF_MEMORY;
    }
    s->flags = Flags;
    *phStream = s;
    g_stream = s;
    return CUDA_SUCCESS;
}

CUresult cuStreamSynchronize(CUstream hStream) {
    mock_log_call("cuStreamSynchronize");
    if (!hStream || hStream != g_stream || mock_fault("ALIEN_ML_MOCK_CUDA_FAIL_SYNC")) {
        return CUDA_ERROR_INVALID_VALUE;
    }
    if (mock_capturing(hStream)) return mock_capture_violation(CUDA_ERROR_STREAM_CAPTURE_UNSUPPORTED);
    /* ALIEN_ML_MOCK_CUDA_FAIL_SYNC_AFTER=N lets the first N synchronizations
     * succeed and fails every later one (e.g. a batch commit that succeeds
     * followed by a pool-full free that does not). */
    static long syncs_ok = 0;
    const char *after = getenv("ALIEN_ML_MOCK_CUDA_FAIL_SYNC_AFTER");
    if (after && after[0] != '\0' && syncs_ok >= strtol(after, NULL, 10)) {
        return CUDA_ERROR_INVALID_VALUE;
    }
    syncs_ok++;
    return CUDA_SUCCESS;
}

CUresult cuStreamDestroy_v2(CUstream hStream) {
    mock_log_call("cuStreamDestroy_v2");
    if (!hStream) {
        return CUDA_ERROR_INVALID_VALUE;
    }
    if (hStream == g_stream && g_capture) {
        /* Destroying a capturing stream abandons (and frees) the partial graph. */
        free(g_capture->nodes);
        free(g_capture);
        g_capture = NULL;
        g_capture_invalid = 0;
    }
    g_stream = NULL;
    free(hStream);
    return CUDA_SUCCESS;
}

CUresult cuEventCreate(CUevent *phEvent, unsigned int Flags) {
    mock_log_call("cuEventCreate");
    if (!phEvent) {
        return CUDA_ERROR_INVALID_VALUE;
    }
    struct CUevent_st *e = (struct CUevent_st *)calloc(1, sizeof(*e));
    if (!e) {
        return CUDA_ERROR_OUT_OF_MEMORY;
    }
    e->flags = Flags;
    *phEvent = e;
    return CUDA_SUCCESS;
}

CUresult cuEventRecord(CUevent hEvent, CUstream hStream) {
    (void)hStream;
    mock_log_call("cuEventRecord");
    if (!hEvent) {
        return CUDA_ERROR_INVALID_VALUE;
    }
    clock_gettime(CLOCK_MONOTONIC, &hEvent->ts);
    hEvent->recorded = 1;
    return CUDA_SUCCESS;
}

CUresult cuEventSynchronize(CUevent hEvent) {
    mock_log_call("cuEventSynchronize");
    if (!hEvent) {
        return CUDA_ERROR_INVALID_VALUE;
    }
    return CUDA_SUCCESS;
}

CUresult cuEventElapsedTime(float *pMilliseconds, CUevent hStart, CUevent hEnd) {
    mock_log_call("cuEventElapsedTime");
    if (!pMilliseconds || !hStart || !hEnd || !hStart->recorded || !hEnd->recorded) {
        return CUDA_ERROR_INVALID_VALUE;
    }
    double sec = (double)(hEnd->ts.tv_sec - hStart->ts.tv_sec);
    double nsec = (double)(hEnd->ts.tv_nsec - hStart->ts.tv_nsec);
    double ms = sec * 1000.0 + nsec * 1e-6;
    if (ms < 0.0) {
        ms = 0.0;
    }
    *pMilliseconds = (float)ms;
    return CUDA_SUCCESS;
}

CUresult cuEventDestroy_v2(CUevent hEvent) {
    mock_log_call("cuEventDestroy_v2");
    if (!hEvent) {
        return CUDA_ERROR_INVALID_VALUE;
    }
    free(hEvent);
    return CUDA_SUCCESS;
}

CUresult cuStreamBeginCapture_v2(CUstream hStream, CUstreamCaptureMode mode) {
    mock_log_call("cuStreamBeginCapture_v2");
    if (!hStream || hStream != g_stream || mode < CU_STREAM_CAPTURE_MODE_GLOBAL ||
        mode > CU_STREAM_CAPTURE_MODE_RELAXED) {
        return CUDA_ERROR_INVALID_VALUE;
    }
    if (g_capture) return CUDA_ERROR_ILLEGAL_STATE;
    struct CUgraph_st *g = (struct CUgraph_st *)calloc(1, sizeof(*g));
    if (!g) return CUDA_ERROR_OUT_OF_MEMORY;
    g_capture = g;
    g_capture_mode = mode;
    g_capture_invalid = 0;
    return CUDA_SUCCESS;
}

CUresult cuStreamEndCapture(CUstream hStream, CUgraph *phGraph) {
    mock_log_call("cuStreamEndCapture");
    if (!phGraph || !hStream || hStream != g_stream) return CUDA_ERROR_INVALID_VALUE;
    *phGraph = NULL;
    if (!g_capture) return CUDA_ERROR_ILLEGAL_STATE;
    struct CUgraph_st *g = g_capture;
    int invalid = g_capture_invalid;
    g_capture = NULL;
    g_capture_invalid = 0;
    if (invalid) {
        free(g->nodes);
        free(g);
        return CUDA_ERROR_STREAM_CAPTURE_INVALIDATED;
    }
    *phGraph = g;
    return CUDA_SUCCESS;
}

CUresult cuGraphInstantiateWithFlags(CUgraphExec *phGraphExec, CUgraph hGraph, unsigned long long flags) {
    (void)flags;
    mock_log_call("cuGraphInstantiateWithFlags");
    if (!phGraphExec || !hGraph) return CUDA_ERROR_INVALID_VALUE;
    struct CUgraphExec_st *e = (struct CUgraphExec_st *)calloc(1, sizeof(*e));
    if (!e) return CUDA_ERROR_OUT_OF_MEMORY;
    if (hGraph->len > 0) {
        e->nodes = (struct mock_node *)malloc(hGraph->len * sizeof(*e->nodes));
        if (!e->nodes) {
            free(e);
            return CUDA_ERROR_OUT_OF_MEMORY;
        }
        memcpy(e->nodes, hGraph->nodes, hGraph->len * sizeof(*e->nodes));
    }
    e->len = hGraph->len;
    *phGraphExec = e;
    return CUDA_SUCCESS;
}

CUresult cuGraphLaunch(CUgraphExec hGraphExec, CUstream hStream) {
    mock_log_call("cuGraphLaunch");
    if (!hGraphExec || !hStream || hStream != g_stream) return CUDA_ERROR_INVALID_VALUE;
    if (g_capture) return mock_capture_violation(CUDA_ERROR_STREAM_CAPTURE_UNSUPPORTED);
    for (size_t i = 0; i < hGraphExec->len; ++i) {
        const struct mock_node *n = &hGraphExec->nodes[i];
        if (n->kind == MOCK_NODE_MEMSET) {
            mock_memset_exec(n->dst, n->value, n->elem_size, n->count);
        } else if (n->kind == MOCK_NODE_MEMCPY_D2D) {
            memmove((void *)(uintptr_t)n->dst, (const void *)(uintptr_t)n->src, n->count);
        } else if (n->kind == MOCK_NODE_MEMCPY_H2D) {
            memcpy((void *)(uintptr_t)n->dst, n->host_src, n->count);
        }
    }
    return CUDA_SUCCESS;
}

CUresult cuGraphExecDestroy(CUgraphExec hGraphExec) {
    mock_log_call("cuGraphExecDestroy");
    if (!hGraphExec) return CUDA_ERROR_INVALID_VALUE;
    free(hGraphExec->nodes);
    free(hGraphExec);
    return CUDA_SUCCESS;
}

CUresult cuGraphDestroy(CUgraph hGraph) {
    mock_log_call("cuGraphDestroy");
    if (!hGraph) return CUDA_ERROR_INVALID_VALUE;
    free(hGraph->nodes);
    free(hGraph);
    return CUDA_SUCCESS;
}
