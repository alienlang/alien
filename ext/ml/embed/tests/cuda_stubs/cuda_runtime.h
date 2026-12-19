#ifndef AE_HOST_STUB_CUDA_RUNTIME_H
#define AE_HOST_STUB_CUDA_RUNTIME_H

/* Minimal host-side CUDA runtime stub for CPU-only regression testing of
 * ext/ml/embed/ae_safetensors.cuh without requiring the CUDA Toolkit. */

#include <stddef.h>
#include <stdint.h>
#include <string.h>

#ifdef __cplusplus
extern "C" {
#endif

typedef int cudaError_t;
enum { cudaSuccess = 0, cudaErrorMemoryAllocation = 2 };

typedef enum cudaMemcpyKind {
    cudaMemcpyHostToHost = 0,
    cudaMemcpyHostToDevice = 1,
    cudaMemcpyDeviceToHost = 2,
    cudaMemcpyDeviceToDevice = 3
} cudaMemcpyKind;

static inline cudaError_t cudaMemcpy(void *dst, const void *src, size_t count, cudaMemcpyKind kind) {
    (void)kind;
    if (count > 0u) memcpy(dst, src, count);
    return cudaSuccess;
}

#ifdef __cplusplus
}
#endif

#endif /* AE_HOST_STUB_CUDA_RUNTIME_H */
