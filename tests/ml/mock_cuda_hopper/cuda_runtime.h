/* Self-contained mock cuda_runtime.h for GPU-free host testing of ext/ml/hopper. */
#ifndef ALIEN_H100_MOCK_CUDA_RUNTIME_H
#define ALIEN_H100_MOCK_CUDA_RUNTIME_H

#include <math.h>
#include <stddef.h>
#include <stdint.h>
#include <string.h>

#if defined(__clang__) && defined(__CUDA__)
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
#endif

#ifndef __grid_constant__
#define __grid_constant__
#endif
#ifndef __forceinline__
#define __forceinline__ inline __attribute__((always_inline))
#endif
#ifndef __noinline__
#define __noinline__ __attribute__((noinline))
#endif
#ifndef __launch_bounds__
#define __launch_bounds__(...)
#endif
#ifndef __align__
#define __align__(n) __attribute__((aligned(n)))
#endif

struct uint3 { unsigned int x, y, z; };
struct dim3 {
    unsigned int x, y, z;
    __host__ __device__ dim3(unsigned int vx = 1, unsigned int vy = 1, unsigned int vz = 1)
        : x(vx), y(vy), z(vz) {}
    __host__ __device__ dim3(uint3 v) : x(v.x), y(v.y), z(v.z) {}
};
struct float2 { float x, y; };
struct float4 { float x, y, z, w; };
struct uint2 { unsigned int x, y; };
struct uint4 { unsigned int x, y, z, w; };

static __host__ __device__ inline float2 make_float2(float x, float y) { float2 r{x, y}; return r; }
static __host__ __device__ inline float4 make_float4(float x, float y, float z, float w) { float4 r{x, y, z, w}; return r; }
static __host__ __device__ inline uint2 make_uint2(unsigned int x, unsigned int y) { uint2 r{x, y}; return r; }
static __host__ __device__ inline uint4 make_uint4(unsigned int x, unsigned int y, unsigned int z, unsigned int w) { uint4 r{x, y, z, w}; return r; }

#if !defined(ALIEN_H100_CPU_EMUL_TU)
extern const uint3 threadIdx;
extern const uint3 blockIdx;
extern const dim3 blockDim;
extern const dim3 gridDim;
#endif

typedef int cudaError_t;
typedef void *cudaStream_t;

enum {
    cudaSuccess = 0,
    cudaErrorInvalidValue = 1,
    cudaErrorMemoryAllocation = 2,
    cudaErrorInvalidConfiguration = 9,
    cudaErrorNotSupported = 801
};

enum cudaDeviceAttr {
    cudaDevAttrComputeCapabilityMajor = 75,
    cudaDevAttrComputeCapabilityMinor = 76
};

enum cudaFuncAttribute {
    cudaFuncAttributeMaxDynamicSharedMemorySize = 8
};

#if defined(__clang__) && defined(__CUDA__)
/* Device-side declarations for clang -x cuda --cuda-host-only parsing of ext/ml/hopper headers. */
__device__ void *memcpy(void *dst, const void *src, size_t n);
__device__ float fmaxf(float a, float b);
__device__ float fminf(float a, float b);
__device__ float fabsf(float x);
__device__ double fabs(double x);
__device__ float expf(float x);
__device__ double exp(double x);
__device__ float exp2f(float x);
__device__ float tanhf(float x);
__device__ float sqrtf(float x);
__device__ float rsqrtf(float x);
__device__ float fmaf(float a, float b, float c);
__device__ double fma(double a, double b, double c);
__device__ int ilogb(double x);
__device__ double ldexp(double x, int exp);
__device__ float ldexpf(float x, int exp);
__device__ float frexpf(float x, int *exp);
__device__ float nearbyintf(float x);
__device__ int min(int a, int b);
__device__ float __uint_as_float(uint32_t u);
__device__ uint32_t __float_as_uint(float f);
__device__ int __float2int_rn(float f);
__device__ unsigned int __double2loint(double d);
__device__ unsigned int __double2hiint(double d);
__device__ double __hiloint2double(unsigned int hi, unsigned int lo);
__device__ void __syncthreads(void);
__device__ void __syncwarp(unsigned int mask = 0xFFFFFFFFu);
__device__ void __trap(void);
template <typename T> __device__ T __ldg(const T *p);
template <typename T> __device__ T __shfl_xor_sync(unsigned int mask, T v, int lane_mask, int width = 32);
template <typename T> __device__ T __shfl_down_sync(unsigned int mask, T v, unsigned int delta, int width = 32);
__device__ int __any_sync(unsigned int mask, int pred);
__device__ uint32_t atomicMax(uint32_t *a, uint32_t v);
__device__ int atomicOr(int *a, int v);
__device__ void h100_host_emu_ldmatrix_x4_trans(uint32_t &, uint32_t &, uint32_t &, uint32_t &, const void *);
template <bool IS_FP16>
__device__ void h100_host_emu_mma_m16n8k16_f32(
    float &, float &, float &, float &,
    uint32_t, uint32_t, uint32_t, uint32_t, uint32_t, uint32_t);
#endif

static __host__ inline float __uint_as_float(uint32_t u) {
    float f = 0.0f;
    memcpy(&f, &u, sizeof(f));
    return f;
}
static __host__ inline uint32_t __float_as_uint(float f) {
    uint32_t u = 0;
    memcpy(&u, &f, sizeof(u));
    return u;
}
static __host__ inline int __float2int_rn(float f) { return (int)nearbyintf(f); }
static __host__ inline float rsqrtf(float x) { return 1.0f / sqrtf(x); }
static __host__ inline unsigned int __double2loint(double d) {
    uint64_t u = 0;
    memcpy(&u, &d, sizeof(u));
    return (unsigned int)(u & 0xFFFFFFFFULL);
}
static __host__ inline unsigned int __double2hiint(double d) {
    uint64_t u = 0;
    memcpy(&u, &d, sizeof(u));
    return (unsigned int)(u >> 32);
}
static __host__ inline double __hiloint2double(unsigned int hi, unsigned int lo) {
    uint64_t u = ((uint64_t)hi << 32) | (uint64_t)lo;
    double d = 0.0;
    memcpy(&d, &u, sizeof(d));
    return d;
}

#ifdef __cplusplus
extern "C" {
#endif

cudaError_t cudaGetDevice(int *device);
cudaError_t cudaDeviceGetAttribute(int *value, enum cudaDeviceAttr attr, int device);
cudaError_t cudaGetLastError(void);
cudaError_t cudaPeekAtLastError(void);
cudaError_t cudaMemsetAsync(void *devPtr, int value, size_t count, cudaStream_t stream);
cudaError_t cudaFuncSetAttribute(const void *func, enum cudaFuncAttribute attr, int value);
const char *cudaGetErrorString(cudaError_t err);

unsigned int cudaConfigureCall(dim3 gridDim, dim3 blockDim, size_t sharedMem = 0, cudaStream_t stream = nullptr);
cudaError_t cudaSetupArgument(const void *arg, size_t size, size_t offset);
cudaError_t cudaLaunch(const void *func);
unsigned int __cudaPushCallConfiguration(dim3 gridDim, dim3 blockDim, size_t sharedMem = 0, cudaStream_t stream = nullptr);
cudaError_t __cudaPopCallConfiguration(dim3 *gridDim, dim3 *blockDim, size_t *sharedMem, void *stream);
cudaError_t cudaLaunchKernel(const void *func, dim3 gridDim, dim3 blockDim, void **args, size_t sharedMem, cudaStream_t stream);

/* Mock inspection & fault-injection helpers. */
typedef struct H100MockLaunchRec {
    const void *func;
    unsigned int gx, gy, gz;
    unsigned int bx, by, bz;
    size_t smem;
    cudaStream_t stream;
    cudaError_t rc;
} H100MockLaunchRec;

void h100_mock_reset(void);
void h100_mock_set_device(int dev, int major, int minor);
void h100_mock_simulate_device_reset(int dev);
void h100_mock_inject_stale_error(cudaError_t err);
void h100_mock_inject_launch_error(int launch_index, cudaError_t err);
void h100_mock_inject_set_attr_error(int call_index, cudaError_t err);
int  h100_mock_launch_count(void);
int  h100_mock_launch_rec(int index, H100MockLaunchRec *out);
int  h100_mock_memset_count(void);
int  h100_mock_func_set_attr_count(void);
int  h100_mock_tma_encode_count(void);

typedef void (*H100MockKernelHandler)(dim3 grid, dim3 block, void **args, size_t smem);
void h100_mock_register_kernel(const void *func, H100MockKernelHandler handler);

#ifdef __cplusplus
}
#endif

template <typename T>
static inline cudaError_t cudaFuncSetAttribute(T *func, enum cudaFuncAttribute attr, int value) {
    return ::cudaFuncSetAttribute(reinterpret_cast<const void *>(func), attr, value);
}

#endif /* ALIEN_H100_MOCK_CUDA_RUNTIME_H */
