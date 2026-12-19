/* Pure-OSS mock CUDA Runtime, Driver, and cuBLASLt implementation for GPU-free AlienVLM verification. */
#ifndef _GNU_SOURCE
#define _GNU_SOURCE
#endif
#include <errno.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include "cuda.h"
#include "cuda_runtime.h"
#include "cublasLt.h"
#include "vlm_cuda_mocks.h"

static int g_ctx_sentinel = 1;
static int g_stream_sentinel = 1;
static int g_event_sentinel = 1;
static int g_graph_sentinel = 1;
static int g_gexec_sentinel = 1;
static int g_lt_sentinel = 1;

CUcontext g_vlm_mock_ctx = (CUcontext)&g_ctx_sentinel;
int g_vlm_mock_fail_h2d = 0;
int g_vlm_mock_fail_dev_props = 0;
int g_vlm_mock_eintr_left = 0;

int g_vlm_mock_vmm_active = 0;
CUdeviceptr g_vlm_mock_vmm_base = 0;
size_t g_vlm_mock_vmm_size = 0;
size_t g_vlm_mock_vmm_gran = (2u << 20);
unsigned long long g_vlm_mock_vmm_access_start = CU_MEM_ACCESS_FLAGS_PROT_READWRITE;
unsigned long long g_vlm_mock_vmm_access_next = CU_MEM_ACCESS_FLAGS_PROT_READWRITE;
int g_vlm_mock_vmm_access_calls = 0;

static CUcontext g_cur_ctx = (CUcontext)&g_ctx_sentinel;

void vlm_mock_reset(void) {
    g_cur_ctx = g_vlm_mock_ctx;
    g_vlm_mock_fail_h2d = 0;
    g_vlm_mock_fail_dev_props = 0;
    g_vlm_mock_eintr_left = 0;
    g_vlm_mock_vmm_active = 0;
    g_vlm_mock_vmm_base = 0;
    g_vlm_mock_vmm_size = 0;
    g_vlm_mock_vmm_gran = (2u << 20);
    g_vlm_mock_vmm_access_start = CU_MEM_ACCESS_FLAGS_PROT_READWRITE;
    g_vlm_mock_vmm_access_next = CU_MEM_ACCESS_FLAGS_PROT_READWRITE;
    g_vlm_mock_vmm_access_calls = 0;
}

#ifdef VLM_MOCK_WRAP_PREAD
extern "C" {
extern ssize_t __real_pread(int fd, void *buf, size_t count, off_t offset);
ssize_t __wrap_pread(int fd, void *buf, size_t count, off_t offset) {
    if (g_vlm_mock_eintr_left > 0) {
        --g_vlm_mock_eintr_left;
        errno = EINTR;
        return -1;
    }
    return __real_pread(fd, buf, count, offset);
}
extern ssize_t __real_pread64(int fd, void *buf, size_t count, off_t offset);
ssize_t __wrap_pread64(int fd, void *buf, size_t count, off_t offset) {
    if (g_vlm_mock_eintr_left > 0) {
        --g_vlm_mock_eintr_left;
        errno = EINTR;
        return -1;
    }
    return __real_pread64(fd, buf, count, offset);
}
}
#endif

/* CUDA Driver API mocks */
CUresult cuCtxGetCurrent(CUcontext *pctx) { if (pctx) *pctx = g_cur_ctx; return CUDA_SUCCESS; }
CUresult cuCtxSetCurrent(CUcontext ctx) { g_cur_ctx = ctx; return CUDA_SUCCESS; }
CUresult cuCtxPushCurrent(CUcontext ctx) { g_cur_ctx = ctx; return CUDA_SUCCESS; }
CUresult cuCtxPopCurrent(CUcontext *pctx) { if (pctx) *pctx = g_cur_ctx; return CUDA_SUCCESS; }

CUresult cuPointerGetAttribute(void *data, CUpointer_attribute attr, CUdeviceptr ptr) {
    if (!data) return CUDA_ERROR_INVALID_VALUE;
    if (g_vlm_mock_vmm_active) {
        if (attr == CU_POINTER_ATTRIBUTE_CONTEXT) { *(CUcontext *)data = NULL; return CUDA_SUCCESS; }
        if (attr == CU_POINTER_ATTRIBUTE_IS_MANAGED) { *(unsigned int *)data = 0u; return CUDA_SUCCESS; }
        if (attr == CU_POINTER_ATTRIBUTE_MEMPOOL_HANDLE) { *(CUmemoryPool *)data = NULL; return CUDA_ERROR_INVALID_VALUE; }
        if (attr == CU_POINTER_ATTRIBUTE_RANGE_START_ADDR) { *(CUdeviceptr *)data = g_vlm_mock_vmm_base; return CUDA_SUCCESS; }
        if (attr == CU_POINTER_ATTRIBUTE_RANGE_SIZE) { *(size_t *)data = g_vlm_mock_vmm_size; return CUDA_SUCCESS; }
        return CUDA_ERROR_INVALID_VALUE;
    }
    if (attr == CU_POINTER_ATTRIBUTE_CONTEXT) { *(CUcontext *)data = g_vlm_mock_ctx; return CUDA_SUCCESS; }
    if (attr == CU_POINTER_ATTRIBUTE_IS_MANAGED) { *(unsigned int *)data = 0u; return CUDA_SUCCESS; }
    if (attr == CU_POINTER_ATTRIBUTE_MEMPOOL_HANDLE) { *(CUmemoryPool *)data = NULL; return CUDA_ERROR_INVALID_VALUE; }
    if (attr == CU_POINTER_ATTRIBUTE_RANGE_START_ADDR) { *(CUdeviceptr *)data = ptr; return CUDA_SUCCESS; }
    if (attr == CU_POINTER_ATTRIBUTE_RANGE_SIZE) { *(size_t *)data = (1ULL << 30); return CUDA_SUCCESS; }
    return CUDA_ERROR_INVALID_VALUE;
}

CUresult cuMemGetAddressRange(CUdeviceptr *pbase, size_t *psize, CUdeviceptr dptr) {
    if (g_vlm_mock_vmm_active) return CUDA_ERROR_INVALID_VALUE;
    if (pbase) *pbase = dptr;
    if (psize) *psize = (1ULL << 30);
    return CUDA_SUCCESS;
}

CUresult cuMemGetAllocationGranularity(size_t *granularity, const CUmemAllocationProp *prop,
                                       CUmemAllocationGranularity_flags option) {
    (void)prop; (void)option;
    if (!granularity) return CUDA_ERROR_INVALID_VALUE;
    *granularity = g_vlm_mock_vmm_gran;
    return CUDA_SUCCESS;
}

CUresult cuMemGetAccess(unsigned long long *flags, const CUmemLocation *location, CUdeviceptr ptr) {
    (void)location; (void)ptr;
    if (!flags) return CUDA_ERROR_INVALID_VALUE;
    int idx = g_vlm_mock_vmm_access_calls++;
    *flags = (idx == 0) ? g_vlm_mock_vmm_access_start : g_vlm_mock_vmm_access_next;
    return CUDA_SUCCESS;
}

CUresult cuMemPoolGetAccess(CUmemAccess_flags *flags, CUmemoryPool memPool, CUmemLocation *location) {
    (void)memPool; (void)location;
    if (flags) *flags = CU_MEM_ACCESS_FLAGS_PROT_READWRITE;
    return CUDA_SUCCESS;
}

CUresult cuTensorMapEncodeTiled(CUtensorMap *tensorMap, CUtensorMapDataType tensorDataType, uint32_t tensorRank,
                                void *globalAddress, const uint64_t *globalDim, const uint64_t *globalStrides,
                                const uint32_t *boxDim, const uint32_t *elementStrides,
                                CUtensorMapInterleave interleave, CUtensorMapSwizzle swizzle,
                                CUtensorMapL2promotion l2Promotion, CUtensorMapFloatOOBfill oobFill) {
    (void)tensorDataType; (void)tensorRank; (void)globalAddress; (void)globalDim; (void)globalStrides;
    (void)boxDim; (void)elementStrides; (void)interleave; (void)swizzle; (void)l2Promotion; (void)oobFill;
    if (tensorMap) memset(tensorMap, 0, sizeof(*tensorMap));
    return CUDA_SUCCESS;
}

/* CUDA Runtime API mocks */
int cudaConfigureCall(dim3 gridDim, dim3 blockDim, size_t sharedMem, cudaStream_t stream) {
    (void)gridDim; (void)blockDim; (void)sharedMem; (void)stream; return 0;
}
int cudaSetupArgument(const void *arg, size_t size, size_t offset) {
    (void)arg; (void)size; (void)offset; return 0;
}
int cudaLaunch(const void *func) { (void)func; return 0; }
cudaError_t cudaLaunchKernel(const void *func, dim3 gridDim, dim3 blockDim, void **args, size_t sharedMem, cudaStream_t stream) {
    (void)func; (void)gridDim; (void)blockDim; (void)args; (void)sharedMem; (void)stream; return cudaSuccess;
}

cudaError_t cudaGetDeviceProperties(struct cudaDeviceProp *prop, int device) {
    if (g_vlm_mock_fail_dev_props || device < 0 || !prop) return cudaErrorInvalidValue;
    memset(prop, 0, sizeof(*prop));
    strcpy(prop->name, "Mock-A100");
    prop->totalGlobalMem = (80ULL << 30);
    prop->sharedMemPerBlock = 49152u;
    prop->sharedMemPerBlockOptin = 166912u;
    prop->major = 8;
    prop->minor = 0;
    prop->multiProcessorCount = 108;
    return cudaSuccess;
}
cudaError_t cudaSetDevice(int device) { return (device >= 0) ? cudaSuccess : cudaErrorInvalidValue; }
cudaError_t cudaMalloc(void **devPtr, size_t size) {
    if (!devPtr) return cudaErrorInvalidValue;
    *devPtr = calloc(1, size ? size : 1);
    return *devPtr ? cudaSuccess : cudaErrorMemoryAllocation;
}
cudaError_t cudaMallocAsync(void **devPtr, size_t size, cudaStream_t hStream) { (void)hStream; return cudaMalloc(devPtr, size); }
cudaError_t cudaFree(void *devPtr) { free(devPtr); return cudaSuccess; }
cudaError_t cudaHostAlloc(void **pHost, size_t size, unsigned int flags) { (void)flags; return cudaMalloc(pHost, size); }
cudaError_t cudaFreeHost(void *ptr) { free(ptr); return cudaSuccess; }
cudaError_t cudaStreamCreateWithFlags(cudaStream_t *pStream, unsigned int flags) {
    (void)flags; if (pStream) *pStream = (cudaStream_t)&g_stream_sentinel; return cudaSuccess;
}
cudaError_t cudaStreamDestroy(cudaStream_t stream) { (void)stream; return cudaSuccess; }
cudaError_t cudaStreamSynchronize(cudaStream_t stream) { (void)stream; return cudaSuccess; }
cudaError_t cudaStreamIsCapturing(cudaStream_t stream, cudaStreamCaptureStatus *pCaptureStatus) {
    (void)stream; if (pCaptureStatus) *pCaptureStatus = cudaStreamCaptureStatusNone; return cudaSuccess;
}
cudaError_t cudaStreamBeginCapture(cudaStream_t stream, cudaStreamCaptureMode mode) { (void)stream; (void)mode; return cudaSuccess; }
cudaError_t cudaStreamEndCapture(cudaStream_t stream, cudaGraph_t *pGraph) {
    (void)stream; if (pGraph) *pGraph = (cudaGraph_t)&g_graph_sentinel; return cudaSuccess;
}
cudaError_t cudaGraphInstantiate(cudaGraphExec_t *pGraphExec, cudaGraph_t graph, unsigned long long flags) {
    (void)graph; (void)flags; if (pGraphExec) *pGraphExec = (cudaGraphExec_t)&g_gexec_sentinel; return cudaSuccess;
}
cudaError_t cudaGraphUpload(cudaGraphExec_t graphExec, cudaStream_t stream) { (void)graphExec; (void)stream; return cudaSuccess; }
cudaError_t cudaGraphLaunch(cudaGraphExec_t graphExec, cudaStream_t stream) { (void)graphExec; (void)stream; return cudaSuccess; }
cudaError_t cudaGraphDestroy(cudaGraph_t graph) { (void)graph; return cudaSuccess; }
cudaError_t cudaGraphExecDestroy(cudaGraphExec_t graphExec) { (void)graphExec; return cudaSuccess; }
cudaError_t cudaEventCreate(cudaEvent_t *event) { if (event) *event = (cudaEvent_t)&g_event_sentinel; return cudaSuccess; }
cudaError_t cudaEventDestroy(cudaEvent_t event) { (void)event; return cudaSuccess; }
cudaError_t cudaEventRecord(cudaEvent_t event, cudaStream_t stream) { (void)event; (void)stream; return cudaSuccess; }
cudaError_t cudaEventSynchronize(cudaEvent_t event) { (void)event; return cudaSuccess; }
cudaError_t cudaEventElapsedTime(float *ms, cudaEvent_t start, cudaEvent_t end) {
    (void)start; (void)end; if (ms) *ms = 0.0f; return cudaSuccess;
}
cudaError_t cudaMemcpyAsync(void *dst, const void *src, size_t count, cudaMemcpyKind kind, cudaStream_t stream) {
    (void)stream;
    if (g_vlm_mock_fail_h2d && kind == cudaMemcpyHostToDevice) return cudaErrorLaunchFailure;
    if (count && dst && src) memmove(dst, src, count);
    return cudaSuccess;
}
cudaError_t cudaMemcpy2DAsync(void *dst, size_t dpitch, const void *src, size_t spitch, size_t width, size_t height,
                              cudaMemcpyKind kind, cudaStream_t stream) {
    (void)kind; (void)stream;
    if (dst && src) {
        const uint8_t *s = (const uint8_t *)src;
        uint8_t *d = (uint8_t *)dst;
        for (size_t r = 0; r < height; ++r) memmove(d + r * dpitch, s + r * spitch, width);
    }
    return cudaSuccess;
}
cudaError_t cudaMemsetAsync(void *devPtr, int value, size_t count, cudaStream_t stream) {
    (void)stream; if (count && devPtr) memset(devPtr, value, count); return cudaSuccess;
}
cudaError_t cudaPointerGetAttributes(struct cudaPointerAttributes *attributes, const void *ptr) {
    if (!attributes) return cudaErrorInvalidValue;
    memset(attributes, 0, sizeof(*attributes));
    if (g_vlm_mock_vmm_active) {
        attributes->type = cudaMemoryTypeDevice;
        attributes->device = 0;
        attributes->devicePointer = (void *)ptr;
        return cudaSuccess;
    }
    attributes->type = cudaMemoryTypeUnregistered;
    attributes->device = -1;
    attributes->hostPointer = (void *)ptr;
    return cudaSuccess;
}
cudaError_t cudaGetLastError(void) { return cudaSuccess; }
const char *cudaGetErrorString(cudaError_t error) { (void)error; return "mock_cuda_error"; }
cudaError_t cudaFuncSetAttribute(const void *func, cudaFuncAttribute attr, int value) {
    (void)func; (void)attr; (void)value; return cudaSuccess;
}

/* cuBLASLt mocks */
size_t cublasLtGetVersion(void) { return 120801u; }
cublasStatus_t cublasLtCreate(cublasLtHandle_t *h) { if (h) *h = (cublasLtHandle_t)&g_lt_sentinel; return CUBLAS_STATUS_SUCCESS; }
cublasStatus_t cublasLtDestroy(cublasLtHandle_t h) { (void)h; return CUBLAS_STATUS_SUCCESS; }
cublasStatus_t cublasLtMatmulDescCreate(cublasLtMatmulDesc_t *d, cublasComputeType_t c, cudaDataType_t s) {
    (void)c; (void)s; if (d) *d = (cublasLtMatmulDesc_t)&g_lt_sentinel; return CUBLAS_STATUS_SUCCESS;
}
cublasStatus_t cublasLtMatmulDescDestroy(cublasLtMatmulDesc_t d) { (void)d; return CUBLAS_STATUS_SUCCESS; }
cublasStatus_t cublasLtMatmulDescSetAttribute(cublasLtMatmulDesc_t d, cublasLtMatmulDescAttributes_t a, const void *b, size_t sz) {
    (void)d; (void)a; (void)b; (void)sz; return CUBLAS_STATUS_SUCCESS;
}
cublasStatus_t cublasLtMatrixLayoutCreate(cublasLtMatrixLayout_t *l, cudaDataType_t t, uint64_t r, uint64_t c, int64_t ld) {
    (void)t; (void)r; (void)c; (void)ld; if (l) *l = (cublasLtMatrixLayout_t)&g_lt_sentinel; return CUBLAS_STATUS_SUCCESS;
}
cublasStatus_t cublasLtMatrixLayoutDestroy(cublasLtMatrixLayout_t l) { (void)l; return CUBLAS_STATUS_SUCCESS; }
cublasStatus_t cublasLtMatmulPreferenceCreate(cublasLtMatmulPreference_t *p) {
    if (p) *p = (cublasLtMatmulPreference_t)&g_lt_sentinel; return CUBLAS_STATUS_SUCCESS;
}
cublasStatus_t cublasLtMatmulPreferenceDestroy(cublasLtMatmulPreference_t p) { (void)p; return CUBLAS_STATUS_SUCCESS; }
cublasStatus_t cublasLtMatmulPreferenceSetAttribute(cublasLtMatmulPreference_t p, cublasLtMatmulPreferenceAttributes_t a, const void *b, size_t sz) {
    (void)p; (void)a; (void)b; (void)sz; return CUBLAS_STATUS_SUCCESS;
}
cublasStatus_t cublasLtMatmulAlgoGetHeuristic(cublasLtHandle_t h, cublasLtMatmulDesc_t o,
                                             cublasLtMatrixLayout_t a, cublasLtMatrixLayout_t b,
                                             cublasLtMatrixLayout_t c, cublasLtMatrixLayout_t d,
                                             cublasLtMatmulPreference_t p, int req,
                                             cublasLtMatmulHeuristicResult_t arr[], int *ret) {
    (void)h; (void)o; (void)a; (void)b; (void)c; (void)d; (void)p; (void)req;
    if (arr && req > 0) memset(&arr[0], 0, sizeof(arr[0]));
    if (ret) *ret = 1;
    return CUBLAS_STATUS_SUCCESS;
}
cublasStatus_t cublasLtMatmul(cublasLtHandle_t h, cublasLtMatmulDesc_t c,
                              const void *al, const void *A, cublasLtMatrixLayout_t Ad,
                              const void *B, cublasLtMatrixLayout_t Bd,
                              const void *be, const void *C, cublasLtMatrixLayout_t Cd,
                              void *D, cublasLtMatrixLayout_t Dd,
                              const cublasLtMatmulAlgo_t *algo, void *ws, size_t wssz, cudaStream_t st) {
    (void)h; (void)c; (void)al; (void)A; (void)Ad; (void)B; (void)Bd; (void)be;
    (void)C; (void)Cd; (void)D; (void)Dd; (void)algo; (void)ws; (void)wssz; (void)st;
    return CUBLAS_STATUS_SUCCESS;
}
