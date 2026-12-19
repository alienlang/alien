/* Minimal pure-OSS CUDA Runtime API mock header for GPU-free AlienVLM host verification. */
#ifndef ALIEN_VLM_MOCK_CUDA_RUNTIME_H
#define ALIEN_VLM_MOCK_CUDA_RUNTIME_H

#include <cmath>
#include <cstddef>
#include <cstdint>

#ifdef __CUDA__
#ifndef __global__
#define __global__ __attribute__((global))
#endif
#ifndef __device__
#define __device__ __attribute__((device))
#endif
#ifndef __host__
#define __host__ __attribute__((host))
#endif
#ifndef __shared__
#define __shared__ __attribute__((shared))
#endif
#ifndef __constant__
#define __constant__ __attribute__((constant))
#endif
#ifndef __launch_bounds__
#define __launch_bounds__(...) __attribute__((launch_bounds(__VA_ARGS__)))
#endif
#else
#ifndef __global__
#define __global__
#endif
#ifndef __device__
#define __device__
#endif
#ifndef __host__
#define __host__
#endif
#ifndef __shared__
#define __shared__
#endif
#ifndef __constant__
#define __constant__
#endif
#ifndef __launch_bounds__
#define __launch_bounds__(...)
#endif
#endif
#ifndef __forceinline__
#define __forceinline__ inline
#endif
#ifndef __align__
#define __align__(n) __attribute__((aligned(n)))
#endif
#ifndef __grid_constant__
#define __grid_constant__
#endif

struct dim3 {
    unsigned int x, y, z;
    __host__ __device__ dim3(unsigned int vx = 1, unsigned int vy = 1, unsigned int vz = 1) : x(vx), y(vy), z(vz) {}
};
struct uint2 { unsigned int x, y; };
struct uint3 { unsigned int x, y, z; };
struct uint4 { unsigned int x, y, z, w; };
struct int2 { int x, y; };
struct int4 { int x, y, z, w; };
struct float2 { float x, y; };
struct float4 { float x, y, z, w; };

static inline __host__ __device__ float2 make_float2(float x, float y) { float2 v{x, y}; return v; }
static inline __host__ __device__ float4 make_float4(float x, float y, float z, float w) { float4 v{x, y, z, w}; return v; }
static inline __host__ __device__ uint4 make_uint4(unsigned x, unsigned y, unsigned z, unsigned w) { uint4 v{x, y, z, w}; return v; }

extern const uint3 threadIdx;
extern const uint3 blockIdx;
extern const dim3 blockDim;
extern const dim3 gridDim;

typedef struct CUstream_st *cudaStream_t;
typedef struct CUevent_st *cudaEvent_t;
typedef struct CUgraph_st *cudaGraph_t;
typedef struct CUgraphExec_st *cudaGraphExec_t;

typedef enum cudaError {
    cudaSuccess = 0,
    cudaErrorInvalidValue = 1,
    cudaErrorMemoryAllocation = 2,
    cudaErrorDeviceUninitialized = 3,
    cudaErrorIllegalAddress = 700,
    cudaErrorHardwareStackError = 702,
    cudaErrorIllegalInstruction = 715,
    cudaErrorMisalignedAddress = 716,
    cudaErrorAssert = 710,
    cudaErrorECCUncorrectable = 214,
    cudaErrorLaunchFailure = 719
} cudaError_t;

typedef enum cudaMemcpyKind {
    cudaMemcpyHostToHost = 0,
    cudaMemcpyHostToDevice = 1,
    cudaMemcpyDeviceToHost = 2,
    cudaMemcpyDeviceToDevice = 3
} cudaMemcpyKind;

typedef enum cudaMemoryType {
    cudaMemoryTypeUnregistered = 0,
    cudaMemoryTypeHost = 1,
    cudaMemoryTypeDevice = 2,
    cudaMemoryTypeManaged = 3
} cudaMemoryType;

typedef enum cudaDataType_t {
    CUDA_R_32F = 0,
    CUDA_R_16BF = 14
} cudaDataType_t;

typedef enum cudaStreamCaptureMode {
    cudaStreamCaptureModeGlobal = 0,
    cudaStreamCaptureModeThreadLocal = 1
} cudaStreamCaptureMode;

typedef enum cudaStreamCaptureStatus {
    cudaStreamCaptureStatusNone = 0,
    cudaStreamCaptureStatusActive = 1
} cudaStreamCaptureStatus;

typedef enum cudaFuncAttribute {
    cudaFuncAttributeMaxDynamicSharedMemorySize = 8
} cudaFuncAttribute;

enum {
    cudaStreamNonBlocking = 1,
    cudaHostAllocDefault = 0
};

struct cudaDeviceProp {
    char name[256];
    size_t totalGlobalMem;
    size_t sharedMemPerBlock;
    size_t sharedMemPerBlockOptin;
    int major;
    int minor;
    int multiProcessorCount;
};

struct cudaPointerAttributes {
    cudaMemoryType type;
    int device;
    void *devicePointer;
    void *hostPointer;
};

#ifdef __cplusplus
extern "C" {
#endif

int cudaConfigureCall(dim3 gridDim, dim3 blockDim, size_t sharedMem = 0, cudaStream_t stream = 0);
int cudaSetupArgument(const void *arg, size_t size, size_t offset);
int cudaLaunch(const void *func);
cudaError_t cudaLaunchKernel(const void *func, dim3 gridDim, dim3 blockDim, void **args, size_t sharedMem, cudaStream_t stream);

cudaError_t cudaGetDeviceProperties(struct cudaDeviceProp *prop, int device);
cudaError_t cudaSetDevice(int device);
cudaError_t cudaMalloc(void **devPtr, size_t size);
cudaError_t cudaMallocAsync(void **devPtr, size_t size, cudaStream_t hStream);
cudaError_t cudaFree(void *devPtr);
cudaError_t cudaHostAlloc(void **pHost, size_t size, unsigned int flags);
cudaError_t cudaFreeHost(void *ptr);
cudaError_t cudaStreamCreateWithFlags(cudaStream_t *pStream, unsigned int flags);
cudaError_t cudaStreamDestroy(cudaStream_t stream);
cudaError_t cudaStreamSynchronize(cudaStream_t stream);
cudaError_t cudaStreamIsCapturing(cudaStream_t stream, cudaStreamCaptureStatus *pCaptureStatus);
cudaError_t cudaStreamBeginCapture(cudaStream_t stream, cudaStreamCaptureMode mode);
cudaError_t cudaStreamEndCapture(cudaStream_t stream, cudaGraph_t *pGraph);
cudaError_t cudaGraphInstantiate(cudaGraphExec_t *pGraphExec, cudaGraph_t graph, unsigned long long flags = 0);
cudaError_t cudaGraphUpload(cudaGraphExec_t graphExec, cudaStream_t stream);
cudaError_t cudaGraphLaunch(cudaGraphExec_t graphExec, cudaStream_t stream);
cudaError_t cudaGraphDestroy(cudaGraph_t graph);
cudaError_t cudaGraphExecDestroy(cudaGraphExec_t graphExec);
cudaError_t cudaEventCreate(cudaEvent_t *event);
cudaError_t cudaEventDestroy(cudaEvent_t event);
cudaError_t cudaEventRecord(cudaEvent_t event, cudaStream_t stream = 0);
cudaError_t cudaEventSynchronize(cudaEvent_t event);
cudaError_t cudaEventElapsedTime(float *ms, cudaEvent_t start, cudaEvent_t end);
cudaError_t cudaMemcpyAsync(void *dst, const void *src, size_t count, cudaMemcpyKind kind, cudaStream_t stream = 0);
cudaError_t cudaMemcpy2DAsync(void *dst, size_t dpitch, const void *src, size_t spitch, size_t width, size_t height,
                              cudaMemcpyKind kind, cudaStream_t stream = 0);
cudaError_t cudaMemsetAsync(void *devPtr, int value, size_t count, cudaStream_t stream = 0);
cudaError_t cudaPointerGetAttributes(struct cudaPointerAttributes *attributes, const void *ptr);
cudaError_t cudaGetLastError(void);
const char *cudaGetErrorString(cudaError_t error);
cudaError_t cudaFuncSetAttribute(const void *func, cudaFuncAttribute attr, int value);

#ifdef __cplusplus
}
template <typename T>
static inline cudaError_t cudaFuncSetAttribute(T *func, cudaFuncAttribute attr, int value) {
    return cudaFuncSetAttribute((const void *)func, attr, value);
}
#endif

#ifdef __CUDA__
/* Minimal device-only math & intrinsics declared for clang --cuda-host-only semantic checking. */
static inline __host__ __device__ float rsqrtf(float x) { return 1.0f / std::sqrt(x); }
static inline __device__ float fabsf(float x) { return x < 0.0f ? -x : x; }
static inline __device__ float floorf(float x) { return __builtin_floorf(x); }
static inline __device__ float ceilf(float x) { return __builtin_ceilf(x); }
static inline __device__ float tanhf(float x) { return __builtin_tanhf(x); }
static inline __device__ float erff(float x) { return __builtin_erff(x); }
static inline __device__ float sqrtf(float x) { return __builtin_sqrtf(x); }
static inline __device__ float expf(float x) { return __builtin_expf(x); }
static inline __device__ float exp2f(float x) { return __builtin_exp2f(x); }
static inline __device__ float logf(float x) { return __builtin_logf(x); }
static inline __device__ float log2f(float x) { return __builtin_log2f(x); }
static inline __device__ double exp(double x) { return __builtin_exp(x); }
static inline __device__ double floor(double x) { return __builtin_floor(x); }
static inline __device__ double ceil(double x) { return __builtin_ceil(x); }
static inline __device__ long long __double_as_longlong(double d) { long long r; __builtin_memcpy(&r, &d, 8); return r; }
static inline __device__ double fabs(double x) { return x < 0.0 ? -x : x; }
static inline __device__ double sqrt(double x) { return __builtin_sqrt(x); }
static inline __device__ void *memcpy(void *d, const void *s, size_t n) { return __builtin_memcpy(d, s, n); }
static inline __device__ void *memset(void *d, int c, size_t n) { return __builtin_memset(d, c, n); }
static inline __device__ size_t __cvta_generic_to_shared(const void *p) { return (size_t)p; }
template <typename T> static inline __device__ T __ldg(const T *p) { return *p; }
static inline __device__ int __any_sync(unsigned, int p) { return p != 0; }
static inline __device__ int __all_sync(unsigned, int p) { return p != 0; }
static inline __device__ int atomicExch(int *a, int v) { int o = *a; *a = v; return o; }
static inline __device__ unsigned atomicExch(unsigned *a, unsigned v) { unsigned o = *a; *a = v; return o; }
static inline __device__ float fmaf(float a, float b, float c) { return __builtin_fmaf(a, b, c); }
static inline __device__ double fma(double a, double b, double c) { return __builtin_fma(a, b, c); }
static inline __device__ float fmaxf(float a, float b) { return __builtin_fmaxf(a, b); }
static inline __device__ float fminf(float a, float b) { return __builtin_fminf(a, b); }
static inline __device__ float powf(float a, float b) { return __builtin_powf(a, b); }
static inline __device__ float sinf(float x) { return __builtin_sinf(x); }
static inline __device__ float cosf(float x) { return __builtin_cosf(x); }
static inline __device__ int isfinite(float x) { return __builtin_isfinite(x); }
static inline __device__ int isnan(float x) { return __builtin_isnan(x); }
static inline __device__ int isinf(float x) { return __builtin_isinf(x); }
static inline __device__ int __syncthreads_or(int p) { return p; }
static inline __device__ int __syncthreads_and(int p) { return p; }
static inline __device__ float __shfl_down_sync(unsigned, float v, int, int = 32) { return v; }
static inline __device__ int __shfl_down_sync(unsigned, int v, int, int = 32) { return v; }
static inline __device__ unsigned __shfl_down_sync(unsigned, unsigned v, int, int = 32) { return v; }
static inline __device__ float __shfl_xor_sync(unsigned, float v, int, int = 32) { return v; }
static inline __device__ float __shfl_sync(unsigned, float v, int, int = 32) { return v; }
static inline __device__ int __shfl_sync(unsigned, int v, int, int = 32) { return v; }
static inline __device__ unsigned __shfl_sync(unsigned, unsigned v, int, int = 32) { return v; }
static inline __device__ unsigned __ballot_sync(unsigned, int p) { return p ? 1u : 0u; }
static inline __device__ int __popc(unsigned x) { return __builtin_popcount(x); }
static inline __device__ int __clz(int x) { return x ? __builtin_clz((unsigned)x) : 32; }
static inline __device__ unsigned atomicAdd(unsigned *a, unsigned v) { unsigned o = *a; *a += v; return o; }
static inline __device__ int atomicAdd(int *a, int v) { int o = *a; *a += v; return o; }
static inline __device__ unsigned long long atomicAdd(unsigned long long *a, unsigned long long v) { unsigned long long o = *a; *a += v; return o; }
static inline __device__ unsigned atomicMax(unsigned *a, unsigned v) { unsigned o = *a; if (v > o) *a = v; return o; }
static inline __device__ unsigned atomicCAS(unsigned *a, unsigned c, unsigned v) { unsigned o = *a; if (o == c) *a = v; return o; }
static inline __device__ float __expf(float x) { return __builtin_expf(x); }
static inline __device__ float __logf(float x) { return __builtin_logf(x); }
static inline __device__ float __fdividef(float a, float b) { return a / b; }
static inline __device__ float __fmaf_rn(float a, float b, float c) { return a * b + c; }
static inline __device__ float __uint_as_float(unsigned x) { float f; __builtin_memcpy(&f, &x, 4); return f; }
static inline __device__ unsigned __float_as_uint(float f) { unsigned x; __builtin_memcpy(&x, &f, 4); return x; }
static inline __device__ float __int_as_float(int x) { float f; __builtin_memcpy(&f, &x, 4); return f; }
static inline __device__ int __float_as_int(float f) { int x; __builtin_memcpy(&x, &f, 4); return x; }
static inline __device__ void __sincosf(float x, float *s, float *c) { *s = __builtin_sinf(x); *c = __builtin_cosf(x); }
static inline __device__ int min(int a, int b) { return a < b ? a : b; }
static inline __device__ int max(int a, int b) { return a > b ? a : b; }
#endif

#endif
