#ifndef ALIEN_ML_RT_DEVICE_ABI_H
#define ALIEN_ML_RT_DEVICE_ABI_H

#include <float.h>
#include <limits.h>
#include <stdint.h>

/* PTX scalar storage and the loaded driver interfaces use these exact widths. */
_Static_assert(CHAR_BIT == 8 && sizeof(int) == 4 && sizeof(long long) == 8 &&
               sizeof(uintptr_t) == 8, "CUDA device ABI requires a 64-bit host with 8-bit bytes");
_Static_assert(sizeof(float) == 4 && sizeof(double) == 8 && FLT_RADIX == 2 &&
               FLT_MANT_DIG == 24 && DBL_MANT_DIG == 53, "CUDA device ABI requires binary32 and binary64");

/* Decode a raw wire word without requiring host-native byte order or alignment. */
static inline uint32_t rt_device_le32(const uint8_t bytes[4]) {
    return (uint32_t)bytes[0] | ((uint32_t)bytes[1] << 8) |
           ((uint32_t)bytes[2] << 16) | ((uint32_t)bytes[3] << 24);
}

/* Shared, SDK-header-free ABI types for dlopen callers and test DSOs. Keep
 * opaque handle types identical across translation units, not just the same size. */
typedef int CUresult;
typedef int CUdevice;
typedef unsigned long long CUdeviceptr;
typedef struct CUctx_st *CUcontext;
typedef struct CUmod_st *CUmodule;
typedef struct CUfunc_st *CUfunction;
typedef struct CUstream_st *CUstream;
typedef struct CUevent_st *CUevent;
typedef struct CUgraph_st *CUgraph;
typedef struct CUgraphExec_st *CUgraphExec;
typedef int CUjit_option;
typedef int CUstreamCaptureMode;

#define CUDA_SUCCESS 0
#define RT_CUDA_ERROR_STREAM_CAPTURE_UNSUPPORTED 900
#define CUDA_ERROR_STREAM_CAPTURE_UNSUPPORTED 900
#define RT_CUDA_ERROR_STREAM_CAPTURE_INVALIDATED 901
#define CU_STREAM_CAPTURE_MODE_GLOBAL 0
#define CU_STREAM_CAPTURE_MODE_THREAD_LOCAL 1
#define CU_STREAM_CAPTURE_MODE_RELAXED 2
#define CU_DEVICE_ATTRIBUTE_MAX_SHARED_MEMORY_PER_BLOCK 8
#define CU_DEVICE_ATTRIBUTE_COMPUTE_CAPABILITY_MAJOR 75
#define CU_DEVICE_ATTRIBUTE_COMPUTE_CAPABILITY_MINOR 76
#define CU_DEVICE_ATTRIBUTE_MAX_SHARED_MEMORY_PER_BLOCK_OPTIN 97
#define CU_FUNC_ATTRIBUTE_SHARED_SIZE_BYTES 1
#define CU_FUNC_ATTRIBUTE_MAX_DYNAMIC_SHARED_SIZE_BYTES 8
#define CU_FUNC_ATTRIBUTE_PREFERRED_SHARED_MEMORY_CARVEOUT 9

typedef int cublasStatus_t;
typedef struct cublasContext *cublasHandle_t;
typedef enum {
    CUBLAS_OP_N = 0,
    CUBLAS_OP_T = 1,
    CUBLAS_OP_C = 2
} cublasOperation_t;

typedef enum {
    CUBLAS_DEFAULT_MATH = 0,
    CUBLAS_PEDANTIC_MATH = 2
} cublasMath_t;

typedef enum {
    CUDA_R_32F = 0,
    CUDA_R_64F = 1,
    CUDA_R_16F = 2,
    CUDA_R_8I = 3,
    CUDA_R_32I = 10,
    CUDA_R_16BF = 14,
    CUDA_R_8F_E4M3 = 28
} cudaDataType_t;

typedef enum {
    CUBLAS_COMPUTE_32F = 68,
    CUBLAS_COMPUTE_32F_FAST_TF32 = 77,
    CUBLAS_COMPUTE_32F_PEDANTIC = 69,
    CUBLAS_COMPUTE_64F = 70,
    CUBLAS_COMPUTE_32I = 72
} cublasComputeType_t;

typedef enum {
    CUBLAS_GEMM_DEFAULT = -1,
    CUBLAS_GEMM_DEFAULT_TENSOR_OP = 99
} cublasGemmAlgo_t;

#define CUBLAS_STATUS_SUCCESS 0
#define CUBLAS_STATUS_EXECUTION_FAILED 13

typedef int ncclResult_t;
typedef struct ncclComm *ncclComm_t;
typedef struct { char internal[128]; } ncclUniqueId;

typedef enum {
    ncclInt8 = 0,
    ncclUint8 = 1,
    ncclInt32 = 2,
    ncclUint32 = 3,
    ncclInt64 = 4,
    ncclUint64 = 5,
    ncclFloat16 = 6,
    ncclFloat32 = 7,
    ncclFloat64 = 8,
    ncclBfloat16 = 9
} ncclDataType_t;

typedef enum {
    ncclSum = 0,
    ncclProd = 1,
    ncclMax = 2,
    ncclMin = 3,
    ncclAvg = 4
} ncclRedOp_t;

_Static_assert(sizeof(cublasOperation_t) == 4 && sizeof(cublasMath_t) == 4 &&
               sizeof(cudaDataType_t) == 4 && sizeof(cublasComputeType_t) == 4 &&
               sizeof(cublasGemmAlgo_t) == 4, "cuBLAS ABI requires 32-bit enums");
_Static_assert(sizeof(ncclDataType_t) == 4 && sizeof(ncclRedOp_t) == 4 &&
               sizeof(ncclUniqueId) == 128 && _Alignof(ncclUniqueId) == 1, "NCCL ABI mismatch");

#define ncclSuccess 0

#endif /* ALIEN_ML_RT_DEVICE_ABI_H */
