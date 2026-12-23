#ifndef ALIEN_RT_RECSYS_E2E_CUDA_H
#define ALIEN_RT_RECSYS_E2E_CUDA_H

#ifndef ALIEN_ML_HAVE_C7B_LEAVES
#error "ext/ml/rt_recsys_e2e_cuda.h requires -DALIEN_ML_HAVE_C7B_LEAVES + rt_c7b_recsys_e2e_leaves.o"
#endif

#include <dlfcn.h>
#include <stddef.h>
#include "rt_device_abi.h"

/* The driver, Lt and NCCL are optional runtime dependencies, not link inputs. */
typedef struct RsLtHandle *RsLt;
typedef struct RsLtOp *RsOp;
typedef struct RsLtLayout *RsLayout;
typedef struct RsLtPref *RsPref;
typedef struct { uint64_t words[8]; } RsAlgo;
typedef struct { RsAlgo algo; size_t workspace; int state; float waves; int reserved[4]; } RsHeuristic;

_Static_assert(sizeof(size_t) == 8u && sizeof(int) == 4u && sizeof(int64_t) == 8u &&
               sizeof(RsAlgo) == 64u && sizeof(RsHeuristic) == 96u &&
               offsetof(RsHeuristic, workspace) == 64u && offsetof(RsHeuristic, state) == 72u &&
               CUBLAS_OP_N == 0 && CUBLAS_OP_T == 1, "cuBLASLt heuristic ABI");

extern int64_t c7b_rs_api_load_plan(int64_t, int64_t, int64_t, int64_t, int64_t, uint8_t *, int64_t);
extern int64_t c7b_rs_gemm_layout_plan(int64_t, int64_t, int64_t, int64_t, uint8_t *, int64_t);
extern int64_t c7b_rs_gemm_select_heuristic(const uint8_t *, int64_t, int64_t, int64_t);

/* One registry for the typed fields and dlsym targets, in load-plan order. */
#define RS_API(X) \
    X(init, cuInit, unsigned) \
    X(device, cuDeviceGet, CUdevice *, int) \
    X(attribute, cuDeviceGetAttribute, int *, int, CUdevice) \
    X(retain, cuDevicePrimaryCtxRetain, CUcontext *, CUdevice) \
    X(release, cuDevicePrimaryCtxRelease_v2, CUdevice) \
    X(current, cuCtxSetCurrent, CUcontext) \
    X(sync_ctx, cuCtxSynchronize, void) \
    X(stream_create, cuStreamCreate, CUstream *, unsigned) \
    X(stream_destroy, cuStreamDestroy_v2, CUstream) \
    X(sync, cuStreamSynchronize, CUstream) \
    X(event_create, cuEventCreate, CUevent *, unsigned) \
    X(event_destroy, cuEventDestroy_v2, CUevent) \
    X(record, cuEventRecord, CUevent, CUstream) \
    X(wait, cuStreamWaitEvent, CUstream, CUevent, unsigned) \
    X(alloc, cuMemAlloc_v2, CUdeviceptr *, size_t) \
    X(free_dev, cuMemFree_v2, CUdeviceptr) \
    X(alloc_host, cuMemHostAlloc, void **, size_t, unsigned) \
    X(free_host, cuMemFreeHost, void *) \
    X(memset32, cuMemsetD32Async, CUdeviceptr, unsigned, size_t, CUstream) \
    X(upload, cuMemcpyHtoD_v2, CUdeviceptr, const void *, size_t) \
    X(download, cuMemcpyDtoH_v2, void *, CUdeviceptr, size_t) \
    X(h2d, cuMemcpyHtoDAsync_v2, CUdeviceptr, const void *, size_t, CUstream) \
    X(d2h, cuMemcpyDtoHAsync_v2, void *, CUdeviceptr, size_t, CUstream) \
    X(module, cuModuleLoadDataEx, CUmodule *, const void *, unsigned, CUjit_option *, void **) \
    X(unload, cuModuleUnload, CUmodule) \
    X(function, cuModuleGetFunction, CUfunction *, CUmodule, const char *) \
    X(launch, cuLaunchKernel, CUfunction, unsigned, unsigned, unsigned, unsigned, unsigned, unsigned, \
      unsigned, CUstream, void **, void **) \
    X(capture, cuStreamBeginCapture_v2, CUstream, CUstreamCaptureMode) \
    X(end_capture, cuStreamEndCapture, CUstream, CUgraph *) \
    X(graph_destroy, cuGraphDestroy, CUgraph) \
    X(instantiate, cuGraphInstantiateWithFlags, CUgraphExec *, CUgraph, unsigned long long) \
    X(exec_destroy, cuGraphExecDestroy, CUgraphExec) \
    X(replay, cuGraphLaunch, CUgraphExec, CUstream) \
    X(lt_create, cublasLtCreate, RsLt *) \
    X(lt_destroy, cublasLtDestroy, RsLt) \
    X(op_create, cublasLtMatmulDescCreate, RsOp *, cublasComputeType_t, cudaDataType_t) \
    X(op_destroy, cublasLtMatmulDescDestroy, RsOp) \
    X(op_set, cublasLtMatmulDescSetAttribute, RsOp, int, const void *, size_t) \
    X(layout, cublasLtMatrixLayoutCreate, RsLayout *, cudaDataType_t, uint64_t, uint64_t, int64_t) \
    X(layout_destroy, cublasLtMatrixLayoutDestroy, RsLayout) \
    X(pref_create, cublasLtMatmulPreferenceCreate, RsPref *) \
    X(pref_destroy, cublasLtMatmulPreferenceDestroy, RsPref) \
    X(pref_set, cublasLtMatmulPreferenceSetAttribute, RsPref, int, const void *, size_t) \
    X(heuristic, cublasLtMatmulAlgoGetHeuristic, RsLt, RsOp, RsLayout, RsLayout, RsLayout, RsLayout, \
      RsPref, int, RsHeuristic *, int *) \
    X(matmul, cublasLtMatmul, RsLt, RsOp, const void *, const void *, RsLayout, const void *, RsLayout, \
      const void *, const void *, RsLayout, void *, RsLayout, const RsAlgo *, void *, size_t, CUstream) \
    X(init_all, ncclCommInitAll, ncclComm_t *, int, const int *) \
    X(comm_destroy, ncclCommDestroy, ncclComm_t) \
    X(comm_abort, ncclCommAbort, ncclComm_t) \
    X(group_start, ncclGroupStart, void) \
    X(group_end, ncclGroupEnd, void) \
    X(all_reduce, ncclAllReduce, const void *, void *, size_t, ncclDataType_t, ncclRedOp_t, ncclComm_t, CUstream)

_Static_assert(_Generic((CUresult)0, int: 1, default: 0) && _Generic((cublasStatus_t)0, int: 1, default: 0) &&
               _Generic((ncclResult_t)0, int: 1, default: 0), "driver status ABI");
#define RS_FIELD(field, symbol, ...) int (*field)(__VA_ARGS__);
typedef struct {
    void *cuda, *lt, *nccl;
    RS_API(RS_FIELD)
} RsApi;
#undef RS_FIELD

static bool rs_status(const char *call, int result) {
    if (!result) return true;
    fprintf(stderr, "%s failed (status %d)\n", call, result);
    return false;
}

static void rs_api_close(RsApi *a) {
    if (a->nccl) dlclose(a->nccl);
    if (a->lt) dlclose(a->lt);
    if (a->cuda) dlclose(a->cuda);
}

#define RS_CALL(call) do { if (!rs_status(#call, (call))) return false; } while (0)

static bool rs_api_open(RsApi *a, bool graph, bool train, uint32_t gpus) {
    static const char *const libs[] = {
        "libcuda.so.1", "libcublasLt.so.13", "libcublasLt.so.12", "libcublasLt.so", "libnccl.so.2"
    };
    void **slots[] = {&a->cuda, &a->lt, &a->nccl};
#define RS_BIND(field, symbol, ...) {offsetof(RsApi, field), #symbol},
    static const struct {
        size_t offset;
        const char *name;
    } bindings[] = {RS_API(RS_BIND)};
#undef RS_BIND
#define RS_CHECK(field, symbol, ...) _Static_assert(sizeof(a->field) == sizeof(void *), #symbol);
    RS_API(RS_CHECK)
#undef RS_CHECK
#undef RS_API
    enum { n = sizeof(bindings) / sizeof(*bindings) };
    _Static_assert(n == 51, "RecSys load plan ABI");
    for (int kind = 0; kind < 3; ++kind) {
        int64_t p[4];
        int64_t count = c7b_rs_api_load_plan(kind, graph, train, gpus, n, (uint8_t *)p, sizeof(p));
        if (count < 0)
            return false;
        if (!count)
            continue;
        void **lib = slots[kind];
        for (int64_t i = 0; i < p[3] && !*lib; ++i)
            *lib = dlopen(libs[p[2] + i], RTLD_NOW | RTLD_LOCAL);
        if (!*lib) {
            fprintf(stderr, "cannot load %s: %s\n", kind == 1 ? "cuBLASLt" : libs[p[2]], dlerror());
            return false;
        }
        for (int64_t i = p[0]; i < p[0] + count; ++i) {
            void *symbol = dlsym(*lib, bindings[i].name);
            if (!symbol) {
                fprintf(stderr, "missing symbol: %s\n", bindings[i].name);
                return false;
            }
            memcpy((uint8_t *)a + bindings[i].offset, &symbol, sizeof(symbol));
        }
        if (!kind && !rs_status("cuInit", a->init(0)))
            return false;
    }
    return true;
}

#define RS_WORKSPACE (4u * 1024 * 1024)
typedef struct { RsOp op; RsLayout a, b, c; RsAlgo algo; size_t workspace; } RsGemm;

static void rs_gemm_close(RsApi *a, RsGemm *g) {
    if (g->c) a->layout_destroy(g->c);
    if (g->b) a->layout_destroy(g->b);
    if (g->a) a->layout_destroy(g->a);
    if (g->op) a->op_destroy(g->op);
    *g = (RsGemm){0};
}

/* Column-major C[M,N] = op(A)[M,K] * op(B)[K,N]. Each operand is packed.
 * The first eligible heuristic owns at most the reserved workspace. */
static bool rs_gemm_prepare(RsApi *a, RsLt lt, RsPref pref, RsGemm *g, uint32_t m, uint32_t n,
                            uint32_t k, bool ta, bool tb, cudaDataType_t dtype) {
    uint64_t pl[8];
    if (!c7b_rs_gemm_layout_plan(m, n, k, (ta ? 1 : 0) | (tb ? 2 : 0), (uint8_t *)pl, (int64_t)sizeof(pl)))
        return false;
    cublasOperation_t at = (cublasOperation_t)pl[0], bt = (cublasOperation_t)pl[1];
    if (a->op_create(&g->op, CUBLAS_COMPUTE_32F, CUDA_R_32F) ||
        a->op_set(g->op, 3, &at, sizeof(at)) || a->op_set(g->op, 4, &bt, sizeof(bt)) ||
        a->layout(&g->a, dtype, pl[2], pl[3], (int64_t)pl[2]) ||
        a->layout(&g->b, dtype, pl[4], pl[5], (int64_t)pl[4]) ||
        a->layout(&g->c, CUDA_R_32F, pl[6], pl[7], (int64_t)pl[6]))
        return false;
    RsHeuristic results[8];
    int count = 0;
    if (a->heuristic(lt, g->op, g->a, g->b, g->c, g->c, pref, 8, results, &count))
        return false;
    int64_t idx = c7b_rs_gemm_select_heuristic((const uint8_t *)results, sizeof(results), count, RS_WORKSPACE);
    if (idx < 0)
        return false;
    g->algo = results[idx].algo;
    g->workspace = results[idx].workspace;
    return true;
}

static void *rs_ptr(CUdeviceptr x) { return (void *)(uintptr_t)x; }

static bool rs_gemm_run(RsApi *a, RsLt lt, const RsGemm *g, CUdeviceptr x, CUdeviceptr y,
                        CUdeviceptr out, CUdeviceptr workspace, CUstream stream) {
    const float alpha = 1.0f, beta = 0.0f;
    return rs_status("cublasLtMatmul", a->matmul(lt, g->op, &alpha, rs_ptr(x), g->a, rs_ptr(y), g->b,
                      &beta, rs_ptr(out), g->c, rs_ptr(out), g->c, &g->algo,
                      rs_ptr(workspace), g->workspace, stream));
}

#endif
