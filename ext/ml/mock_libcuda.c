#define _GNU_SOURCE
#include <errno.h>
#include <fcntl.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include <unistd.h>

#include "rt_device_abi.h"
#include "rt_ptx_entry.h"

#define CUDA_ERROR_INVALID_VALUE 1
#define CUDA_ERROR_OUT_OF_MEMORY 2
#define CUDA_ERROR_ILLEGAL_STATE 401
#define CUDA_ERROR_NOT_FOUND 500
#define CUDA_ERROR_NOT_SUPPORTED 801
#define CUDA_ERROR_STREAM_CAPTURE_UNSUPPORTED 900
#define CUDA_ERROR_STREAM_CAPTURE_INVALIDATED 901
#define CUDA_ERROR_STREAM_CAPTURE_IMPLICIT 906
#define MOCK_FUNC_ATTR_MAX_DYNAMIC_SMEM 8
#define MOCK_DEFAULT_MAX_DYNAMIC_SMEM 49152
#define MOCK_SM80_MAX_DYNAMIC_SMEM 166912
#define MOCK_SM90_MAX_DYNAMIC_SMEM 232448

static int mock_max_dynamic_smem(void) {
    const char *env_maj = getenv("ALIEN_ML_MOCK_CC_MAJOR");
    int maj = (env_maj && env_maj[0] != '\0') ? (int)strtol(env_maj, NULL, 10) : 8;
    return (maj >= 9) ? MOCK_SM90_MAX_DYNAMIC_SMEM : MOCK_SM80_MAX_DYNAMIC_SMEM;
}
#define MOCK_STREAM_NON_BLOCKING 1u
#define MOCK_CAPTURE_MAX_PARAMS 32

struct CUctx_st {
    int dev;
    int refcount;
};

struct CUfunc_st {
    char name[128];
    int max_dynamic_smem;
    struct CUfunc_st *next;
};

struct CUmod_st {
    size_t image_len;
    char *image;
    struct CUfunc_st *funcs;
};

/* Shares the daemon's .entry lexer so whitespace, comments and quoted strings
 * have the same meaning when a test resolves a kernel through the mock. */
static int mock_ptx_has_entry(const char *image, const char *name) {
    return rt_ptx_find_entry(image, name) != NULL;
}

/* Mock CUDA Graphs. Work queued on a capturing stream is recorded instead of
 * executed and replayed by cuGraphLaunch: kernel launches (the nine built-in
 * plan kernels, the alien_pr_* RecSys plan kernels and the f32 vec add / sub /
 * mul / div kernels are emulated on the CPU, others are no-ops), memsets, device
 * copies and host-to-device copies (which re-read their source on every
 * replay). Calls the CUDA driver forbids during capture (synchronizing the
 * capturing stream, legacy-stream work while a blocking stream captures,
 * device-to-host copies, cuMemFree, and cuMemAlloc or module loads outside
 * relaxed mode) fail and invalidate the capture, as on real hardware. */
#define MOCK_STREAM_MAGIC UINT64_C(0x4d4f434b53545231)
#define MOCK_HOST_CTX_MAX 160
typedef void (*MockHostFn)(const void *ctx);

typedef enum {
    MOCK_NODE_LAUNCH = 1,
    MOCK_NODE_MEMCPY_D2D = 2,
    MOCK_NODE_MEMSET = 3,
    MOCK_NODE_MEMCPY_H2D = 4,
    MOCK_NODE_HOST = 5
} MockNodeKind;

typedef struct {
    int kind;
    /* MOCK_NODE_LAUNCH */
    struct CUfunc_st *func;
    unsigned int gx, gy, gz, bx, by, bz;
    int nparam;
    uint64_t params[MOCK_CAPTURE_MAX_PARAMS];
    /* MOCK_NODE_MEMCPY_D2D and MOCK_NODE_MEMCPY_H2D (host_src) */
    CUdeviceptr dst, src;
    const void *host_src;
    size_t nbytes;
    /* MOCK_NODE_MEMSET: memset_n elements of memset_elem (1, 2 or 4) bytes */
    unsigned int memset_val;
    unsigned int memset_elem;
    size_t memset_n;
    /* MOCK_NODE_HOST: host callback and its copied argument block */
    MockHostFn host_fn;
    unsigned char host_ctx[MOCK_HOST_CTX_MAX];
} MockGraphNode;

struct CUgraph_st {
    MockGraphNode *nodes;
    size_t len;
    size_t cap;
};

struct CUgraphExec_st {
    MockGraphNode *nodes; /* owned heap copy */
    size_t len;
};

/* CR2-W3: test-only host-work hook. mock_libcublas.so reaches it through the stream it was
 * given (magic-checked), so its GEMMs are recorded into and replayed by mock CUDA Graphs
 * instead of running once at capture time. */

struct CUstream_st {
    unsigned int flags;
    unsigned int pad;
    uint64_t magic;
    CUresult (*enqueue_host)(CUstream, MockHostFn, const void *, size_t);
};

struct CUevent_st {
    int id;
    unsigned int flags;
    int recorded;
    struct timespec ts;
};

static int mock_fail_nth(const char *env_name, long *counter) {
    const char *v = getenv(env_name);
    if (!v || v[0] == '\0') return 0;
    long target = strtol(v, NULL, 10);
    if (target <= 0) return 0;
    (*counter)++;
    return (*counter == target) ? 1 : 0;
}

static void mock_log_event(const char *kind, int id) {
    const char *path = getenv("ALIEN_ML_MOCK_CUDA_EVENT_LOG");
    if (!path || path[0] == '\0') return;
    int fd = open(path, O_WRONLY | O_CREAT | O_APPEND, 0600);
    if (fd < 0) return;
    char buf[64];
    int pos = 0;
    while (kind[pos] && pos < 32) {
        buf[pos] = kind[pos];
        pos++;
    }
    buf[pos++] = ' ';
    char digits[16];
    int nd = 0;
    unsigned int u = (id < 0) ? 0u : (unsigned int)id;
    do {
        digits[nd++] = (char)('0' + (u % 10u));
        u /= 10u;
    } while (u > 0u && nd < 16);
    while (nd > 0) buf[pos++] = digits[--nd];
    buf[pos++] = '\n';
    ssize_t wr = write(fd, buf, (size_t)pos);
    (void)wr;
    close(fd);
}

static struct CUctx_st g_primary_ctx = {0, 0};
static CUstream g_stream;
static CUstream g_capture_stream;

static struct CUgraph_st *g_capture;
static int g_capture_mode;
static int g_capture_invalid;
/* The calling thread's capture interaction mode (cuThreadExchangeStreamCaptureMode). The mock
 * serves one thread, so a single global stands in for the thread-local value. */
static int g_thread_capture_mode = CU_STREAM_CAPTURE_MODE_GLOBAL;

/* Pure CPU emulation for all 35 built-in alien_plan_*, alien_pr_*, alien_fp8_*,
 * alien_topk_*, alien_vec_*, and alien_cr9_* PTX kernels + parameter schemas lives
 * in zero-UND freestanding Alien-S leaf ext/ml/kernels/mock_libcuda_fs.aln. */
#if defined(__GNUC__) || defined(__clang__)
#define MOCK_CUDA_HIDDEN __attribute__((visibility("hidden")))
#else
#define MOCK_CUDA_HIDDEN
#endif

MOCK_CUDA_HIDDEN extern int32_t mock_cu_fs_kernel_schema(const char *name, int32_t *out_sizes, int32_t max_sizes);
MOCK_CUDA_HIDDEN extern int64_t mock_cu_fs_kernel_scratch_bytes(const char *name, const uint64_t *params);
MOCK_CUDA_HIDDEN extern void mock_cu_fs_dispatch_kernel(const char *name, const uint64_t *params,
                                                        int64_t gx, int64_t gz, void *scratch);

/* Lock-free hardware CAS reservation for alien_pr_tbe_assign stays at the C11
 * atomic boundary so concurrent multi-stream launches (and external atomic cnt
 * readers/writers) never lose reservations on full signed 64-bit counters. */
static void mock_exec_pr_tbe_assign_atomic(const MockGraphNode *n) {
    const int64_t *keys = (const int64_t *)(uintptr_t)n->params[0];
    int64_t *vals = (int64_t *)(uintptr_t)n->params[1];
    int64_t *rows = (int64_t *)(uintptr_t)n->params[2];
    int64_t *cnt = (int64_t *)(uintptr_t)n->params[3];
    int64_t cap = 0, rows_cap = 0;
    memcpy(&cap, &n->params[4], sizeof(cap));
    memcpy(&rows_cap, &n->params[5], sizeof(rows_cap));
    int64_t *claim = (int64_t *)(uintptr_t)n->params[6];
    if (!keys || !vals || !rows || !cnt) return;
    for (int64_t h = 0; h < cap; ++h) {
        if (keys[h] == -1) continue;
        if (claim) __atomic_add_fetch(claim, 1, __ATOMIC_RELAXED);
        int64_t slot = -1, old = __atomic_load_n(cnt, __ATOMIC_RELAXED);
        while (old < rows_cap) {
            if (__atomic_compare_exchange_n(cnt, &old, old + 1, 0, __ATOMIC_RELAXED, __ATOMIC_RELAXED)) {
                slot = old;
                break;
            }
        }
        vals[h] = slot;
        if (slot >= 0) rows[slot] = keys[h];
    }
}

static void mock_dispatch_kernel(struct CUfunc_st *func, const MockGraphNode *n) {
    if (!func) return;
    if (strcmp(func->name, "alien_pr_tbe_assign") == 0) {
        mock_exec_pr_tbe_assign_atomic(n);
        return;
    }
    int64_t need = ((n->gx > 0 || strcmp(func->name, "alien_topk_f32_radix") != 0) &&
                    (n->gz > 0 || strcmp(func->name, "alien_pr_hstu_fwd") != 0))
                       ? mock_cu_fs_kernel_scratch_bytes(func->name, n->params)
                       : 0;
    if (need < 0) return;
    uint64_t sbuf[8] = {0};
    void *scratch = (need > (int64_t)sizeof(sbuf)) ? malloc((size_t)need) : (void *)sbuf;
    if (!scratch) return;
    mock_cu_fs_dispatch_kernel(func->name, n->params, (int64_t)n->gx, (int64_t)n->gz, scratch);
    if (scratch != (void *)sbuf) free(scratch);
}

static void mock_snapshot_params(MockGraphNode *node, const char *name, void **kernelParams) {
    int32_t sizes[MOCK_CAPTURE_MAX_PARAMS];
    int32_t n = mock_cu_fs_kernel_schema(name, sizes, MOCK_CAPTURE_MAX_PARAMS);
    node->nparam = (int)n;
    for (int32_t i = 0; i < n; ++i) {
        node->params[i] = 0;
        if (kernelParams && kernelParams[i]) {
            memcpy(&node->params[i], kernelParams[i], (size_t)sizes[i]);
        }
    }
}

static int mock_stream_valid(CUstream s) {
    return s != NULL && s->magic == MOCK_STREAM_MAGIC;
}

static int mock_capturing(CUstream s) {
    return g_capture != NULL && s != NULL && s == g_capture_stream;
}

/* Fails a call that conflicts with the active capture and invalidates it. */
static CUresult mock_capture_violation(CUresult code) {
    if (g_capture) g_capture_invalid = 1;
    return code;
}

/* Legacy-stream work is invalid while a blocking (non-NON_BLOCKING) stream captures. */
static int mock_legacy_conflict(void) {
    return g_capture != NULL && g_capture_stream != NULL &&
           (g_capture_stream->flags & MOCK_STREAM_NON_BLOCKING) == 0;
}

/* A potentially unsafe call is allowed mid-capture only when the capture or the calling
 * thread's interaction mode is relaxed. */
static int mock_unsafe_call_conflict(void) {
    return g_capture != NULL && g_capture_mode != CU_STREAM_CAPTURE_MODE_RELAXED &&
           g_thread_capture_mode != CU_STREAM_CAPTURE_MODE_RELAXED;
}

static int mock_fault(const char *name);

/* Records n into the active capture. ALIEN_ML_MOCK_CUDA_FAIL_CAPTURE_NODE=1 makes every recording
 * fail and invalidate the capture (a node the driver cannot record), so a captured op fails
 * after it has allocated its output. */
static CUresult mock_record(const MockGraphNode *n) {
    if (g_capture_invalid) return CUDA_ERROR_STREAM_CAPTURE_INVALIDATED;
    if (mock_fault("ALIEN_ML_MOCK_CUDA_FAIL_CAPTURE_NODE")) {
        return mock_capture_violation(CUDA_ERROR_STREAM_CAPTURE_UNSUPPORTED);
    }
    if (g_capture->len == g_capture->cap) {
        size_t ncap = g_capture->cap ? g_capture->cap * 2 : 16;
        MockGraphNode *nn = (MockGraphNode *)realloc(g_capture->nodes, ncap * sizeof(*nn));
        if (!nn) return mock_capture_violation(CUDA_ERROR_OUT_OF_MEMORY);
        g_capture->nodes = nn;
        g_capture->cap = ncap;
    }
    g_capture->nodes[g_capture->len++] = *n;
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
    if (!mock_stream_valid(stream)) return CUDA_ERROR_INVALID_VALUE;
    if (count == 0) return CUDA_SUCCESS;
    if (dst == 0) return CUDA_ERROR_INVALID_VALUE;
    if (mock_capturing(stream)) {
        MockGraphNode n = {0};
        n.kind = MOCK_NODE_MEMSET;
        n.dst = dst;
        n.memset_val = value;
        n.memset_elem = elem_size;
        n.memset_n = count;
        return mock_record(&n);
    }
    mock_memset_exec(dst, value, elem_size, count);
    return CUDA_SUCCESS;
}

static void mock_replay_node(const MockGraphNode *node) {
    switch (node->kind) {
        case MOCK_NODE_LAUNCH: mock_dispatch_kernel(node->func, node); break;
        case MOCK_NODE_MEMCPY_D2D:
            if (node->dst && node->src && node->nbytes > 0)
                memmove((void *)(uintptr_t)node->dst, (const void *)(uintptr_t)node->src, node->nbytes);
            break;
        case MOCK_NODE_MEMCPY_H2D:
            if (node->dst && node->host_src && node->nbytes > 0)
                memcpy((void *)(uintptr_t)node->dst, node->host_src, node->nbytes);
            break;
        case MOCK_NODE_MEMSET:
            mock_memset_exec(node->dst, node->memset_val, node->memset_elem, node->memset_n);
            break;
        case MOCK_NODE_HOST:
            if (node->host_fn) node->host_fn(node->host_ctx);
            break;
        default: break;
    }
}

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

CUresult cuCtxGetDevice(CUdevice *device) {
    mock_log_call("cuCtxGetDevice");
    if (!device) {
        return CUDA_ERROR_INVALID_VALUE;
    }
    *device = g_primary_ctx.dev;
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
    if (attrib == CU_DEVICE_ATTRIBUTE_COMPUTE_CAPABILITY_MAJOR) {
        const char *env_maj = getenv("ALIEN_ML_MOCK_CC_MAJOR");
        *pi = (env_maj && env_maj[0] != '\0') ? (int)strtol(env_maj, NULL, 10) : 8;
    } else if (attrib == CU_DEVICE_ATTRIBUTE_COMPUTE_CAPABILITY_MINOR) {
        const char *env_min = getenv("ALIEN_ML_MOCK_CC_MINOR");
        *pi = (env_min && env_min[0] != '\0') ? (int)strtol(env_min, NULL, 10) : 0;
    } else if (attrib == 16) { /* CU_DEVICE_ATTRIBUTE_MULTIPROCESSOR_COUNT */
        const char *env_sms = getenv("ALIEN_ML_MOCK_SM_COUNT");
        *pi = (env_sms && env_sms[0] != '\0') ? (int)strtol(env_sms, NULL, 10) : 108;
    } else if (attrib == CU_DEVICE_ATTRIBUTE_MAX_SHARED_MEMORY_PER_BLOCK) {
        *pi = MOCK_DEFAULT_MAX_DYNAMIC_SMEM;
    } else if (attrib == CU_DEVICE_ATTRIBUTE_MAX_SHARED_MEMORY_PER_BLOCK_OPTIN) {
        *pi = mock_max_dynamic_smem();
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
    /* Outside relaxed mode the driver forbids cuMemAlloc_v2 during stream capture;
     * enforce the same rule so a missed pool pre-warm is caught at test time. */
    if (mock_unsafe_call_conflict()) return mock_capture_violation(CUDA_ERROR_STREAM_CAPTURE_UNSUPPORTED);
    static long alloc_nth = 0;
    if (mock_fail_nth("ALIEN_ML_MOCK_CUDA_FAIL_ALLOC_NTH", &alloc_nth)) {
        return CUDA_ERROR_OUT_OF_MEMORY;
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
    /* cuMemFree_v2 may synchronize, which a capture forbids. */
    if (g_capture) return mock_capture_violation(CUDA_ERROR_STREAM_CAPTURE_UNSUPPORTED);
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
    if (mock_fault("ALIEN_ML_MOCK_CUDA_TRACE")) {
        char b[128]; snprintf(b, sizeof(b), "memset.d32 %llu %u %zu", (unsigned long long)dstDevice, ui, N);
        mock_log_call(b);
    }
    return mock_memset_async(dstDevice, ui, 4u, N, stream);
}

/* Test hooks: -DALIEN_ML_MOCK_OMIT_DTOD / -DALIEN_ML_MOCK_OMIT_DTOD_ASYNC drop these optional
 * driver exports so tests can cover the daemon's fallbacks for drivers that lack them. */
#ifndef ALIEN_ML_MOCK_OMIT_DTOD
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
#endif

#ifndef ALIEN_ML_MOCK_OMIT_DTOD_ASYNC
CUresult cuMemcpyDtoDAsync_v2(CUdeviceptr dstDevice, CUdeviceptr srcDevice, size_t ByteCount, CUstream hStream) {
    mock_log_call("cuMemcpyDtoDAsync_v2");
    if (!hStream || hStream->magic != MOCK_STREAM_MAGIC || mock_fault("ALIEN_ML_MOCK_CUDA_FAIL_DTOD_ASYNC")) {
        return CUDA_ERROR_INVALID_VALUE;
    }
    if (ByteCount == 0) return CUDA_SUCCESS;
    if (dstDevice == 0 || srcDevice == 0) return CUDA_ERROR_INVALID_VALUE;
    if (mock_capturing(hStream)) {
        MockGraphNode n = {0};
        n.kind = MOCK_NODE_MEMCPY_D2D;
        n.dst = dstDevice;
        n.src = srcDevice;
        n.nbytes = ByteCount;
        return mock_record(&n);
    }
    memmove((void *)(uintptr_t)dstDevice, (const void *)(uintptr_t)srcDevice, ByteCount);
    return CUDA_SUCCESS;
}
#endif

typedef struct {
    void *dst;
    const void *src;
    size_t nbytes;
    CUstream stream;
} MockDeferredCopy;

static MockDeferredCopy *g_deferred_copies = NULL;
static size_t g_deferred_len = 0;
static size_t g_deferred_cap = 0;

static int mock_defer_async_dma_enabled(void) {
    const char *e = getenv("ALIEN_ML_MOCK_CUDA_DEFER_ASYNC_DMA");
    return e && e[0] != '\0' && strcmp(e, "0") != 0;
}

static CUresult mock_defer_copy_push(void *dst, const void *src, size_t nbytes, CUstream stream) {
    if (g_deferred_len == g_deferred_cap) {
        size_t ncap = g_deferred_cap ? g_deferred_cap * 2u : 16u;
        MockDeferredCopy *nb = (MockDeferredCopy *)realloc(g_deferred_copies, ncap * sizeof(*nb));
        if (!nb) return CUDA_ERROR_OUT_OF_MEMORY;
        g_deferred_copies = nb;
        g_deferred_cap = ncap;
    }
    g_deferred_copies[g_deferred_len].dst = dst;
    g_deferred_copies[g_deferred_len].src = src;
    g_deferred_copies[g_deferred_len].nbytes = nbytes;
    g_deferred_copies[g_deferred_len].stream = stream;
    g_deferred_len++;
    return CUDA_SUCCESS;
}

static void mock_defer_copy_flush(CUstream stream) {
    size_t keep = 0;
    for (size_t i = 0; i < g_deferred_len; ++i) {
        if (stream == NULL || g_deferred_copies[i].stream == stream) {
            memcpy(g_deferred_copies[i].dst, g_deferred_copies[i].src, g_deferred_copies[i].nbytes);
        } else {
            g_deferred_copies[keep++] = g_deferred_copies[i];
        }
    }
    g_deferred_len = keep;
    if (g_deferred_len == 0 && g_deferred_copies != NULL) {
        free(g_deferred_copies);
        g_deferred_copies = NULL;
        g_deferred_cap = 0;
    }
}

/* Models real CUDA cuStreamDestroy semantics: destroying a stream returns immediately while
 * queued async copies remain pending until a later device-wide sync (NULL stream) or exit.
 * Clearing the stream tag prevents accidental matching against a future recycled CUstream address. */
static void mock_defer_copy_orphan_stream(CUstream stream) {
    for (size_t i = 0; i < g_deferred_len; ++i) {
        if (g_deferred_copies[i].stream == stream) {
            g_deferred_copies[i].stream = NULL;
        }
    }
}

__attribute__((destructor))
static void mock_defer_copy_atexit_flush(void) {
    if (g_deferred_len > 0) {
        mock_defer_copy_flush(NULL);
    }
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
        MockGraphNode n = {0};
        n.kind = MOCK_NODE_MEMCPY_H2D;
        n.dst = dstDevice;
        n.host_src = srcHost;
        n.nbytes = ByteCount;
        return mock_record(&n);
    }
    if (mock_defer_async_dma_enabled()) {
        return mock_defer_copy_push((void *)(uintptr_t)dstDevice, srcHost, ByteCount, hStream);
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
    if (mock_defer_async_dma_enabled()) {
        return mock_defer_copy_push(dstHost, (const void *)(uintptr_t)srcDevice, ByteCount, hStream);
    }
    memcpy(dstHost, (const void *)(uintptr_t)srcDevice, ByteCount);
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
    /* Outside relaxed mode the driver forbids cuModuleLoadDataEx during stream capture;
     * enforce the same rule so a missing pre-capture ensure_mod call is caught at test time. */
    if (mock_unsafe_call_conflict()) return mock_capture_violation(CUDA_ERROR_STREAM_CAPTURE_UNSUPPORTED);
    struct CUmod_st *m = (struct CUmod_st *)calloc(1, sizeof(*m));
    if (!m) {
        return CUDA_ERROR_OUT_OF_MEMORY;
    }
    m->image_len = strlen((const char *)image);
    m->image = (char *)malloc(m->image_len + 1);
    if (!m->image) {
        free(m);
        return CUDA_ERROR_OUT_OF_MEMORY;
    }
    memcpy(m->image, image, m->image_len + 1);
    *module = m;
    return CUDA_SUCCESS;
}

CUresult cuModuleGetFunction(CUfunction *hfunc, CUmodule hmod, const char *name) {
    mock_log_call("cuModuleGetFunction");
    if (!hfunc || !hmod || !name) {
        return CUDA_ERROR_INVALID_VALUE;
    }
    if (!hmod->image || !mock_ptx_has_entry(hmod->image, name)) {
        return CUDA_ERROR_NOT_FOUND;
    }
    for (struct CUfunc_st *it = hmod->funcs; it; it = it->next) {
        if (strcmp(it->name, name) == 0) {
            *hfunc = it;
            return CUDA_SUCCESS;
        }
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
    f->max_dynamic_smem = MOCK_DEFAULT_MAX_DYNAMIC_SMEM;
    f->next = hmod->funcs;
    hmod->funcs = f;
    *hfunc = f;
    return CUDA_SUCCESS;
}

CUresult cuFuncGetAttribute(int *pi, int attrib, CUfunction hfunc) {
    mock_log_call("cuFuncGetAttribute");
    if (!pi || !hfunc) {
        return CUDA_ERROR_INVALID_VALUE;
    }
    if (attrib == CU_FUNC_ATTRIBUTE_SHARED_SIZE_BYTES) {
        const char *env_s = getenv("ALIEN_ML_MOCK_STATIC_SMEM");
        if (env_s && env_s[0] != '\0') {
            long v = strtol(env_s, NULL, 10);
            if (v >= 0 && v <= mock_max_dynamic_smem()) {
                *pi = (int)v;
                return CUDA_SUCCESS;
            }
        }
        *pi = 0;
        return CUDA_SUCCESS;
    }
    if (attrib == MOCK_FUNC_ATTR_MAX_DYNAMIC_SMEM) {
        *pi = hfunc->max_dynamic_smem;
        return CUDA_SUCCESS;
    }
    return CUDA_ERROR_NOT_SUPPORTED;
}

CUresult cuFuncSetAttribute(CUfunction hfunc, int attrib, int value) {
    mock_log_call("cuFuncSetAttribute");
    if (!hfunc) {
        return CUDA_ERROR_INVALID_VALUE;
    }
    if (attrib == MOCK_FUNC_ATTR_MAX_DYNAMIC_SMEM) {
        if (value < 0 || value > mock_max_dynamic_smem()) {
            return CUDA_ERROR_INVALID_VALUE;
        }
        hfunc->max_dynamic_smem = value;
        return CUDA_SUCCESS;
    }
    if (attrib == CU_FUNC_ATTRIBUTE_PREFERRED_SHARED_MEMORY_CARVEOUT) {
        if (value < 0 || value > 100) {
            return CUDA_ERROR_INVALID_VALUE;
        }
        return CUDA_SUCCESS;
    }
    return CUDA_ERROR_NOT_SUPPORTED;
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
    free(hmod->image);
    free(hmod);
    return CUDA_SUCCESS;
}

/* CR3-W1: sticky device fault (an illegal address in a kernel): every later synchronization fails,
 * like a real faulted context. */
static int g_mock_ctx_fault;

/* CR3-W1: opt-in emulation of alien_plan_batch_copy (ALIEN_ML_MOCK_CUDA_BCOPY=1) so the daemon's
 * batched replay copies run on the mock: params[0] is the by-value {dst, src, nbytes} table,
 * params[1] the u32 entry count. A null address, or ALIEN_ML_MOCK_CUDA_BCOPY_FAULT=1, faults the
 * context instead of copying. Returns 0 (leave the launch to the generic no-op path) when the
 * emulation is off or the stream captures (the daemon never captures this kernel). */
static int mock_bcopy_launch(CUstream s, void **kernelParams) {
    if (!mock_fault("ALIEN_ML_MOCK_CUDA_BCOPY") || mock_capturing(s) || !kernelParams || !kernelParams[0] ||
        !kernelParams[1])
        return 0;
    const unsigned char *tab = (const unsigned char *)kernelParams[0];
    uint32_t m = 0;
    memcpy(&m, kernelParams[1], sizeof(m));
    if (m > 128 || mock_fault("ALIEN_ML_MOCK_CUDA_BCOPY_FAULT")) {
        g_mock_ctx_fault = 1;
        return 1;
    }
    for (uint32_t i = 0; i < m; ++i) {
        uint64_t e[3];
        memcpy(e, tab + (size_t)i * sizeof(e), sizeof(e));
        if (e[2] == 0) continue;
        if (e[0] == 0 || e[1] == 0) {
            g_mock_ctx_fault = 1;
            return 1;
        }
        memmove((void *)(uintptr_t)e[0], (const void *)(uintptr_t)e[1], (size_t)e[2]);
    }
    return 1;
}

CUresult cuLaunchKernel(CUfunction f,
                        unsigned int gridDimX, unsigned int gridDimY, unsigned int gridDimZ,
                        unsigned int blockDimX, unsigned int blockDimY, unsigned int blockDimZ,
                        unsigned int sharedMemBytes, CUstream hStream,
                        void **kernelParams, void **extra) {
    (void)extra;
    mock_log_call("cuLaunchKernel");
    if (f && mock_fault("ALIEN_ML_MOCK_CUDA_TRACE")) mock_log_call(f->name);
    if (!f || !mock_stream_valid(hStream)) {
        return CUDA_ERROR_INVALID_VALUE;
    }
    if (sharedMemBytes > (unsigned int)f->max_dynamic_smem) {
        return CUDA_ERROR_INVALID_VALUE;
    }
    if (strcmp(f->name, "alien_plan_batch_copy") == 0 && mock_bcopy_launch(hStream, kernelParams)) {
        return CUDA_SUCCESS;
    }
    MockGraphNode n = {0};
    n.kind = MOCK_NODE_LAUNCH;
    n.func = f;
    n.gx = gridDimX; n.gy = gridDimY; n.gz = gridDimZ;
    n.bx = blockDimX; n.by = blockDimY; n.bz = blockDimZ;
    mock_snapshot_params(&n, f->name, kernelParams);
    if (mock_capturing(hStream)) return mock_record(&n);
    mock_dispatch_kernel(f, &n);
    return CUDA_SUCCESS;
}

CUresult cuThreadExchangeStreamCaptureMode(CUstreamCaptureMode *mode) {
    mock_log_call("cuThreadExchangeStreamCaptureMode");
    if (!mode || *mode < CU_STREAM_CAPTURE_MODE_GLOBAL || *mode > CU_STREAM_CAPTURE_MODE_RELAXED) {
        return CUDA_ERROR_INVALID_VALUE;
    }
    int prev = g_thread_capture_mode;
    g_thread_capture_mode = (int)*mode;
    *mode = (CUstreamCaptureMode)prev;
    return CUDA_SUCCESS;
}

CUresult cuStreamBeginCapture_v2(CUstream hStream, CUstreamCaptureMode mode) {
    mock_log_call("cuStreamBeginCapture_v2");
    if (!mock_stream_valid(hStream) || mode < CU_STREAM_CAPTURE_MODE_GLOBAL ||
        mode > CU_STREAM_CAPTURE_MODE_RELAXED) {
        return CUDA_ERROR_INVALID_VALUE;
    }
    if (g_capture) return CUDA_ERROR_ILLEGAL_STATE;
    struct CUgraph_st *g = (struct CUgraph_st *)calloc(1, sizeof(*g));
    if (!g) return CUDA_ERROR_OUT_OF_MEMORY;
    g_capture = g;
    g_capture_stream = hStream;
    g_capture_mode = mode;
    g_capture_invalid = 0;
    return CUDA_SUCCESS;
}

CUresult cuStreamEndCapture(CUstream hStream, CUgraph *phGraph) {
    mock_log_call("cuStreamEndCapture");
    if (!phGraph || !mock_stream_valid(hStream)) return CUDA_ERROR_INVALID_VALUE;
    *phGraph = NULL;
    if (!g_capture || hStream != g_capture_stream) return CUDA_ERROR_ILLEGAL_STATE;
    const char *stuck_rc = getenv("ALIEN_ML_MOCK_CUDA_STUCK_END_RC");
    if (stuck_rc && stuck_rc[0] != '\0') {
        int rc = (int)strtol(stuck_rc, NULL, 10);
        if (rc != 0) return (CUresult)rc;
    }
    struct CUgraph_st *g = g_capture;
    int invalid = g_capture_invalid;
    g_capture = NULL;
    g_capture_stream = NULL;
    g_capture_invalid = 0;
    if (invalid) {
        free(g->nodes);
        free(g);
        return CUDA_ERROR_STREAM_CAPTURE_INVALIDATED;
    }
    *phGraph = g;
    return CUDA_SUCCESS;
}

/* Reports CU_STREAM_CAPTURE_STATUS_NONE (0), _ACTIVE (1) or _INVALIDATED (2). */
CUresult cuStreamIsCapturing(CUstream hStream, int *captureStatus) {
    mock_log_call("cuStreamIsCapturing");
    if (!captureStatus || mock_fault("ALIEN_ML_MOCK_CUDA_FAIL_CAP_QUERY") || g_mock_ctx_fault) {
        return CUDA_ERROR_INVALID_VALUE;
    }
    if (hStream && !mock_stream_valid(hStream)) return CUDA_ERROR_INVALID_VALUE;
    *captureStatus = (hStream && mock_capturing(hStream)) ? (g_capture_invalid ? 2 : 1) : 0;
    return CUDA_SUCCESS;
}

CUresult cuGraphInstantiateWithFlags(CUgraphExec *phExec, CUgraph hGraph, unsigned long long flags) {
    (void)flags;
    mock_log_call("cuGraphInstantiateWithFlags");
    if (!phExec || !hGraph) return CUDA_ERROR_INVALID_VALUE;
    struct CUgraphExec_st *e = (struct CUgraphExec_st *)calloc(1, sizeof(*e));
    if (!e) return CUDA_ERROR_OUT_OF_MEMORY;
    if (hGraph->len > 0) {
        e->nodes = (MockGraphNode *)malloc(hGraph->len * sizeof(*e->nodes));
        if (!e->nodes) {
            free(e);
            return CUDA_ERROR_OUT_OF_MEMORY;
        }
        memcpy(e->nodes, hGraph->nodes, hGraph->len * sizeof(*e->nodes));
    }
    e->len = hGraph->len;
    *phExec = e;
    return CUDA_SUCCESS;
}

CUresult cuGraphInstantiate(CUgraphExec *phExec, CUgraph hGraph, void *phErrorNode, char *log, size_t bufsz) {
    (void)phErrorNode; (void)log; (void)bufsz;
    return cuGraphInstantiateWithFlags(phExec, hGraph, 0ULL);
}

CUresult cuGraphLaunch(CUgraphExec hExec, CUstream hStream) {
    mock_log_call("cuGraphLaunch");
    if (!hExec || !mock_stream_valid(hStream)) return CUDA_ERROR_INVALID_VALUE;
    if (g_capture) return mock_capture_violation(CUDA_ERROR_STREAM_CAPTURE_UNSUPPORTED);
    /* ALIEN_ML_MOCK_CUDA_GRAPH_ABORT_LAUNCH=K makes the K-th launch (1-based) replay every node before
     * the graph's last kernel launch and then fail, like a graph aborted mid-run. */
    static long launches = 0;
    const char *abort_at = getenv("ALIEN_ML_MOCK_CUDA_GRAPH_ABORT_LAUNCH");
    size_t end = hExec->len;
    bool aborted = abort_at && abort_at[0] != '\0' && ++launches == strtol(abort_at, NULL, 10);
    if (aborted)
        while (end > 0 && hExec->nodes[end - 1].kind != MOCK_NODE_LAUNCH) end--;
    if (aborted && end > 0) end--;
    for (size_t i = 0; i < end; ++i) mock_replay_node(&hExec->nodes[i]);
    return aborted ? CUDA_ERROR_INVALID_VALUE : CUDA_SUCCESS;
}

CUresult cuGraphDestroy(CUgraph hGraph) {
    mock_log_call("cuGraphDestroy");
    if (!hGraph) return CUDA_ERROR_INVALID_VALUE;
    free(hGraph->nodes);
    free(hGraph);
    return CUDA_SUCCESS;
}

CUresult cuGraphExecDestroy(CUgraphExec hExec) {
    mock_log_call("cuGraphExecDestroy");
    if (!hExec) return CUDA_ERROR_INVALID_VALUE;
    free(hExec->nodes);
    free(hExec);
    return CUDA_SUCCESS;
}

/* Runs host work in stream order: recorded as a MOCK_NODE_HOST while the stream captures. */
static CUresult mock_enqueue_host(CUstream s, MockHostFn fn, const void *ctx, size_t len) {
    if (!mock_stream_valid(s) || !fn || len > MOCK_HOST_CTX_MAX) return CUDA_ERROR_INVALID_VALUE;
    if (mock_capturing(s)) {
        MockGraphNode n;
        memset(&n, 0, sizeof(n));
        n.kind = MOCK_NODE_HOST;
        n.host_fn = fn;
        if (len) memcpy(n.host_ctx, ctx, len);
        return mock_record(&n);
    }
    fn(ctx);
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
    s->magic = MOCK_STREAM_MAGIC;
    s->enqueue_host = mock_enqueue_host;
    *phStream = s;
    if (!g_stream) g_stream = s;
    return CUDA_SUCCESS;
}

CUresult cuStreamSynchronize(CUstream hStream) {
    mock_log_call("cuStreamSynchronize");
    if ((hStream && hStream->magic != MOCK_STREAM_MAGIC) || mock_fault("ALIEN_ML_MOCK_CUDA_FAIL_SYNC") || g_mock_ctx_fault) {
        return CUDA_ERROR_INVALID_VALUE;
    }
    /* NULL is the legacy default stream. Mock work completes synchronously, so draining it only
     * needs the capture rule: legacy-stream work is invalid while a blocking stream captures. */
    if (!hStream) {
        if (mock_legacy_conflict()) return mock_capture_violation(CUDA_ERROR_STREAM_CAPTURE_IMPLICIT);
        if (g_deferred_len > 0) mock_defer_copy_flush(NULL);
        return CUDA_SUCCESS;
    }
    /* The driver forbids synchronizing a stream in capture mode, and it invalidates the capture. */
    if (mock_capturing(hStream)) return mock_capture_violation(CUDA_ERROR_STREAM_CAPTURE_UNSUPPORTED);
    /* ALIEN_ML_MOCK_CUDA_FAIL_SYNC_AFTER=N lets the first N synchronizations
     * succeed and fails every later one (e.g. a batch commit that succeeds
     * followed by a pool-full free that does not). */
    static long syncs_ok = 0;
    const char *after = getenv("ALIEN_ML_MOCK_CUDA_FAIL_SYNC_AFTER");
    if (after && after[0] != '\0') {
        long lim = strtol(after, NULL, 10), cur = __atomic_load_n(&syncs_ok, __ATOMIC_RELAXED);
        while (cur < lim && !__atomic_compare_exchange_n(&syncs_ok, &cur, cur + 1, 0, __ATOMIC_RELAXED, __ATOMIC_RELAXED)) {}
        if (cur >= lim) return CUDA_ERROR_INVALID_VALUE;
    } else __atomic_add_fetch(&syncs_ok, 1, __ATOMIC_RELAXED);
    if (g_deferred_len > 0) mock_defer_copy_flush(hStream);
    return CUDA_SUCCESS;
}

CUresult cuStreamDestroy_v2(CUstream hStream) {
    mock_log_call("cuStreamDestroy_v2");
    if (!hStream) {
        return CUDA_ERROR_INVALID_VALUE;
    }
    if (g_deferred_len > 0) mock_defer_copy_orphan_stream(hStream);
    if (hStream == g_capture_stream && g_capture) {
        /* Destroying a capturing stream abandons (and frees) the partial graph. */
        free(g_capture->nodes);
        free(g_capture);
        g_capture = NULL;
        g_capture_stream = NULL;
        g_capture_invalid = 0;
    }
    if (hStream == g_stream) g_stream = NULL;
    hStream->magic = 0;
    free(hStream);
    return CUDA_SUCCESS;
}

CUresult cuEventCreate(CUevent *phEvent, unsigned int Flags) {
    mock_log_call("cuEventCreate");
    if (!phEvent) {
        return CUDA_ERROR_INVALID_VALUE;
    }
    static long ev_create_nth = 0;
    if (mock_fail_nth("ALIEN_ML_MOCK_CUDA_FAIL_EVENT_CREATE_NTH", &ev_create_nth)) {
        return CUDA_ERROR_OUT_OF_MEMORY;
    }
    struct CUevent_st *e = (struct CUevent_st *)calloc(1, sizeof(*e));
    if (!e) {
        return CUDA_ERROR_OUT_OF_MEMORY;
    }
    static int next_ev_id = 0;
    e->id = ++next_ev_id;
    e->flags = Flags;
    mock_log_event("CREATE", e->id);
    *phEvent = e;
    return CUDA_SUCCESS;
}

CUresult cuEventRecord(CUevent hEvent, CUstream hStream) {
    mock_log_call("cuEventRecord");
    if (!hEvent || (hStream && !mock_stream_valid(hStream))) {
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
    int eid = hEvent->id;
    mock_log_event("DESTROY", eid);
    free(hEvent);
    static long ev_destroy_nth = 0;
    if (mock_fail_nth("ALIEN_ML_MOCK_CUDA_FAIL_EVENT_DESTROY_NTH", &ev_destroy_nth)) {
        return CUDA_ERROR_INVALID_VALUE;
    }
    return CUDA_SUCCESS;
}

CUresult cuStreamWaitEvent(CUstream hStream, CUevent hEvent, unsigned int Flags) {
    (void)Flags;
    mock_log_call("cuStreamWaitEvent");
    if (!hEvent || (hStream && !mock_stream_valid(hStream))) {
        return CUDA_ERROR_INVALID_VALUE;
    }
    return CUDA_SUCCESS;
}

CUresult cuStreamQuery(CUstream hStream) {
    mock_log_call("cuStreamQuery");
    if ((hStream && !mock_stream_valid(hStream)) ||
        mock_fault("ALIEN_ML_MOCK_CUDA_FAIL_SYNC") || g_mock_ctx_fault) {
        return CUDA_ERROR_INVALID_VALUE;
    }
    const char *busy = getenv("ALIEN_ML_MOCK_CUDA_BUSY_FILE");
    if (busy && busy[0] && hStream && access(busy, F_OK) == 0) {
        return (CUresult)600;
    }
    return CUDA_SUCCESS;
}

CUresult cuEventQuery(CUevent hEvent) {
    mock_log_call("cuEventQuery");
    if (!hEvent || mock_fault("ALIEN_ML_MOCK_CUDA_FAIL_SYNC") || g_mock_ctx_fault) {
        return CUDA_ERROR_INVALID_VALUE;
    }
    if (mock_fault("ALIEN_ML_MOCK_CUDA_EVENT_NOT_READY")) {
        return (CUresult)600; /* CUDA_ERROR_NOT_READY */
    }
    return CUDA_SUCCESS;
}

CUresult cuTensorMapEncodeTiled(
    void *tensorMap, int tensorDataType, uint32_t tensorRank, void *globalAddress,
    const uint64_t *globalDim, const uint64_t *globalStrides, const uint32_t *boxDim,
    const uint32_t *elementStrides, int interleave, int swizzle, int l2Promotion, int oobFill
) {
    (void)tensorDataType;
    (void)globalStrides;
    (void)interleave;
    (void)swizzle;
    (void)l2Promotion;
    (void)oobFill;
    mock_log_call("cuTensorMapEncodeTiled");
    if (!tensorMap || !globalAddress || !globalDim || !boxDim || !elementStrides ||
        tensorRank < 1u || tensorRank > 5u) {
        return CUDA_ERROR_INVALID_VALUE;
    }
    if ((((uintptr_t)globalAddress) & 15u) != 0u) {
        return CUDA_ERROR_INVALID_VALUE;
    }
    for (uint32_t i = 0; i < tensorRank; ++i) {
        if (globalDim[i] == 0 || boxDim[i] == 0 || elementStrides[i] == 0) {
            return CUDA_ERROR_INVALID_VALUE;
        }
    }
    memset(tensorMap, 0, 128u);
    return CUDA_SUCCESS;
}

CUresult cuMemGetInfo_v2(size_t *free_out, size_t *total_out) {
    mock_log_call("cuMemGetInfo_v2");
    const char *vf = getenv("ALIEN_ML_MOCK_CUDA_VRAM_FREE");
    size_t free_b = (vf && vf[0]) ? (size_t)strtoull(vf, NULL, 10) : 0u;
    if (free_out) *free_out = free_b;
    if (total_out) *total_out = free_b;
    return CUDA_SUCCESS;
}

#ifdef ALIEN_ML_MOCK_WITH_HOST_ALLOC
/* Opt-in page-locked host allocations (malloc-backed), refused mid-capture like cuMemFree_v2. */
CUresult cuMemHostAlloc(void **pp, size_t bytesize, unsigned int Flags) {
    (void)Flags;
    mock_log_call("cuMemHostAlloc");
    if (g_capture) return mock_capture_violation(CUDA_ERROR_STREAM_CAPTURE_UNSUPPORTED);
    if (!pp) return CUDA_ERROR_INVALID_VALUE;
    *pp = malloc(bytesize ? bytesize : 1);
    return *pp ? CUDA_SUCCESS : CUDA_ERROR_OUT_OF_MEMORY;
}

CUresult cuMemFreeHost(void *p) {
    mock_log_call("cuMemFreeHost");
    if (g_capture) return mock_capture_violation(CUDA_ERROR_STREAM_CAPTURE_UNSUPPORTED);
    free(p);
    return CUDA_SUCCESS;
}
#endif
