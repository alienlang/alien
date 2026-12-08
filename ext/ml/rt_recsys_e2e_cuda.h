#ifndef ALIEN_RT_RECSYS_E2E_CUDA_H
#define ALIEN_RT_RECSYS_E2E_CUDA_H

#include <dlfcn.h>
#include "rt_device_abi.h"

/* The driver, Lt and NCCL are optional runtime dependencies, not link inputs. */
typedef struct RsLtHandle *RsLt;
typedef struct RsLtOp *RsOp;
typedef struct RsLtLayout *RsLayout;
typedef struct RsLtPref *RsPref;
typedef struct { uint64_t words[8]; } RsAlgo;
typedef struct { RsAlgo algo; size_t workspace; int state; float waves; int reserved[4]; } RsHeuristic;
_Static_assert(sizeof(RsHeuristic) == 96, "cuBLASLt heuristic ABI");

typedef struct {
    void *cuda, *lt, *nccl;
    CUresult (*init)(unsigned);
    CUresult (*device)(CUdevice *, int);
    CUresult (*attribute)(int *, int, CUdevice);
    CUresult (*retain)(CUcontext *, CUdevice);
    CUresult (*release)(CUdevice);
    CUresult (*current)(CUcontext);
    CUresult (*sync_ctx)(void);
    CUresult (*stream_create)(CUstream *, unsigned);
    CUresult (*stream_destroy)(CUstream);
    CUresult (*sync)(CUstream);
    CUresult (*event_create)(CUevent *, unsigned);
    CUresult (*event_destroy)(CUevent);
    CUresult (*record)(CUevent, CUstream);
    CUresult (*wait)(CUstream, CUevent, unsigned);
    CUresult (*alloc)(CUdeviceptr *, size_t);
    CUresult (*free_dev)(CUdeviceptr);
    CUresult (*alloc_host)(void **, size_t, unsigned);
    CUresult (*free_host)(void *);
    CUresult (*memset32)(CUdeviceptr, unsigned, size_t, CUstream);
    CUresult (*upload)(CUdeviceptr, const void *, size_t);
    CUresult (*download)(void *, CUdeviceptr, size_t);
    CUresult (*h2d)(CUdeviceptr, const void *, size_t, CUstream);
    CUresult (*d2h)(void *, CUdeviceptr, size_t, CUstream);
    CUresult (*module)(CUmodule *, const void *, unsigned, CUjit_option *, void **);
    CUresult (*unload)(CUmodule);
    CUresult (*function)(CUfunction *, CUmodule, const char *);
    CUresult (*launch)(CUfunction, unsigned, unsigned, unsigned, unsigned, unsigned, unsigned,
                       unsigned, CUstream, void **, void **);
    CUresult (*capture)(CUstream, CUstreamCaptureMode);
    CUresult (*end_capture)(CUstream, CUgraph *);
    CUresult (*graph_destroy)(CUgraph);
    CUresult (*instantiate)(CUgraphExec *, CUgraph, unsigned long long);
    CUresult (*exec_destroy)(CUgraphExec);
    CUresult (*replay)(CUgraphExec, CUstream);
    cublasStatus_t (*lt_create)(RsLt *);
    cublasStatus_t (*lt_destroy)(RsLt);
    cublasStatus_t (*op_create)(RsOp *, cublasComputeType_t, cudaDataType_t);
    cublasStatus_t (*op_destroy)(RsOp);
    cublasStatus_t (*op_set)(RsOp, int, const void *, size_t);
    cublasStatus_t (*layout)(RsLayout *, cudaDataType_t, uint64_t, uint64_t, int64_t);
    cublasStatus_t (*layout_destroy)(RsLayout);
    cublasStatus_t (*pref_create)(RsPref *);
    cublasStatus_t (*pref_destroy)(RsPref);
    cublasStatus_t (*pref_set)(RsPref, int, const void *, size_t);
    cublasStatus_t (*heuristic)(RsLt, RsOp, RsLayout, RsLayout, RsLayout, RsLayout, RsPref, int, RsHeuristic *, int *);
    cublasStatus_t (*matmul)(RsLt, RsOp, const void *, const void *, RsLayout, const void *, RsLayout,
                            const void *, const void *, RsLayout, void *, RsLayout, const RsAlgo *,
                            void *, size_t, CUstream);
    ncclResult_t (*init_all)(ncclComm_t *, int, const int *);
    ncclResult_t (*comm_destroy)(ncclComm_t);
    ncclResult_t (*comm_abort)(ncclComm_t);
    ncclResult_t (*group_start)(void);
    ncclResult_t (*group_end)(void);
    ncclResult_t (*all_reduce)(const void *, void *, size_t, ncclDataType_t, ncclRedOp_t, ncclComm_t, CUstream);
} RsApi;

static bool rs_status(const char *call, int result) {
    if (!result) return true;
    fprintf(stderr, "%s failed (status %d)\n", call, result);
    return false;
}

static void *rs_library(const char *name) {
    return dlopen(name, RTLD_NOW | RTLD_LOCAL);
}

static void rs_api_close(RsApi *a) {
    if (a->nccl) dlclose(a->nccl);
    if (a->lt) dlclose(a->lt);
    if (a->cuda) dlclose(a->cuda);
}

#define RS_CALL(call) do { if (!rs_status(#call, (call))) return false; } while (0)
#define RS_LOAD(lib, field, name) do { \
    void *symbol = dlsym(a->lib, name); \
    if (!symbol) { fprintf(stderr, "missing symbol: %s\n", name); return false; } \
    _Static_assert(sizeof(symbol) == sizeof(a->field), "dynamic symbol ABI"); \
    memcpy(&a->field, &symbol, sizeof(symbol)); \
} while (0)

static bool rs_api_cuda(RsApi *a, bool graph) {
    a->cuda = rs_library("libcuda.so.1");
    if (!a->cuda) { fprintf(stderr, "cannot load libcuda.so.1: %s\n", dlerror()); return false; }
    RS_LOAD(cuda, init, "cuInit");
    RS_LOAD(cuda, device, "cuDeviceGet");
    RS_LOAD(cuda, attribute, "cuDeviceGetAttribute");
    RS_LOAD(cuda, retain, "cuDevicePrimaryCtxRetain");
    RS_LOAD(cuda, release, "cuDevicePrimaryCtxRelease_v2");
    RS_LOAD(cuda, current, "cuCtxSetCurrent");
    RS_LOAD(cuda, sync_ctx, "cuCtxSynchronize");
    RS_LOAD(cuda, stream_create, "cuStreamCreate");
    RS_LOAD(cuda, stream_destroy, "cuStreamDestroy_v2");
    RS_LOAD(cuda, sync, "cuStreamSynchronize");
    RS_LOAD(cuda, event_create, "cuEventCreate");
    RS_LOAD(cuda, event_destroy, "cuEventDestroy_v2");
    RS_LOAD(cuda, record, "cuEventRecord");
    RS_LOAD(cuda, wait, "cuStreamWaitEvent");
    RS_LOAD(cuda, alloc, "cuMemAlloc_v2");
    RS_LOAD(cuda, free_dev, "cuMemFree_v2");
    RS_LOAD(cuda, alloc_host, "cuMemHostAlloc");
    RS_LOAD(cuda, free_host, "cuMemFreeHost");
    RS_LOAD(cuda, memset32, "cuMemsetD32Async");
    RS_LOAD(cuda, upload, "cuMemcpyHtoD_v2");
    RS_LOAD(cuda, download, "cuMemcpyDtoH_v2");
    RS_LOAD(cuda, h2d, "cuMemcpyHtoDAsync_v2");
    RS_LOAD(cuda, d2h, "cuMemcpyDtoHAsync_v2");
    RS_LOAD(cuda, module, "cuModuleLoadDataEx");
    RS_LOAD(cuda, unload, "cuModuleUnload");
    RS_LOAD(cuda, function, "cuModuleGetFunction");
    RS_LOAD(cuda, launch, "cuLaunchKernel");
    if (graph) {
        RS_LOAD(cuda, capture, "cuStreamBeginCapture_v2");
        RS_LOAD(cuda, end_capture, "cuStreamEndCapture");
        RS_LOAD(cuda, graph_destroy, "cuGraphDestroy");
        RS_LOAD(cuda, instantiate, "cuGraphInstantiateWithFlags");
        RS_LOAD(cuda, exec_destroy, "cuGraphExecDestroy");
        RS_LOAD(cuda, replay, "cuGraphLaunch");
    }
    return rs_status("cuInit", a->init(0));
}

static bool rs_api_lt(RsApi *a) {
    const char *const names[] = {"libcublasLt.so.13", "libcublasLt.so.12", "libcublasLt.so"};
    for (size_t i = 0; i < sizeof(names) / sizeof(*names) && !a->lt; ++i) a->lt = rs_library(names[i]);
    if (!a->lt) { fprintf(stderr, "cannot load cuBLASLt: %s\n", dlerror()); return false; }
    RS_LOAD(lt, lt_create, "cublasLtCreate");
    RS_LOAD(lt, lt_destroy, "cublasLtDestroy");
    RS_LOAD(lt, op_create, "cublasLtMatmulDescCreate");
    RS_LOAD(lt, op_destroy, "cublasLtMatmulDescDestroy");
    RS_LOAD(lt, op_set, "cublasLtMatmulDescSetAttribute");
    RS_LOAD(lt, layout, "cublasLtMatrixLayoutCreate");
    RS_LOAD(lt, layout_destroy, "cublasLtMatrixLayoutDestroy");
    RS_LOAD(lt, pref_create, "cublasLtMatmulPreferenceCreate");
    RS_LOAD(lt, pref_destroy, "cublasLtMatmulPreferenceDestroy");
    RS_LOAD(lt, pref_set, "cublasLtMatmulPreferenceSetAttribute");
    RS_LOAD(lt, heuristic, "cublasLtMatmulAlgoGetHeuristic");
    RS_LOAD(lt, matmul, "cublasLtMatmul");
    return true;
}

static bool rs_api_nccl(RsApi *a) {
    a->nccl = rs_library("libnccl.so.2");
    if (!a->nccl) { fprintf(stderr, "cannot load libnccl.so.2: %s\n", dlerror()); return false; }
    RS_LOAD(nccl, init_all, "ncclCommInitAll");
    RS_LOAD(nccl, comm_destroy, "ncclCommDestroy");
    RS_LOAD(nccl, comm_abort, "ncclCommAbort");
    RS_LOAD(nccl, group_start, "ncclGroupStart");
    RS_LOAD(nccl, group_end, "ncclGroupEnd");
    RS_LOAD(nccl, all_reduce, "ncclAllReduce");
    return true;
}
#undef RS_LOAD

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
    uint64_t ar = ta ? k : m, br = tb ? n : k;
    cublasOperation_t at = ta ? CUBLAS_OP_T : CUBLAS_OP_N, bt = tb ? CUBLAS_OP_T : CUBLAS_OP_N;
    if (a->op_create(&g->op, CUBLAS_COMPUTE_32F, CUDA_R_32F) ||
        a->op_set(g->op, 3, &at, sizeof(at)) || a->op_set(g->op, 4, &bt, sizeof(bt)) ||
        a->layout(&g->a, dtype, ar, ta ? m : k, (int64_t)ar) ||
        a->layout(&g->b, dtype, br, tb ? k : n, (int64_t)br) ||
        a->layout(&g->c, CUDA_R_32F, m, n, m)) return false;
    RsHeuristic results[8];
    int count = 0;
    if (a->heuristic(lt, g->op, g->a, g->b, g->c, g->c, pref, 8, results, &count) ||
        count < 0 || count > 8) return false;
    for (int i = 0; i < count; ++i) if (!results[i].state && results[i].workspace <= RS_WORKSPACE) {
        g->algo = results[i].algo;
        g->workspace = results[i].workspace;
        return true;
    }
    return false;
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
