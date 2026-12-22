/* tests/ml/alien_serve_cudart_mock.cpp -- Razor-thin C++ ABI shim for alien_serve_cudart_mock.aln.
 * Provides mutex lock/unlock, by-value dim3 unpackers, and executor callback invocation. */
#ifdef AS_ALN_CUDART_MOCK
#include <cstddef>
#include <cstdint>
#include <cstring>
#include <mutex>
#include "cuda_runtime.h"
#include "cublasLt.h"

static_assert(sizeof(dim3) == 12 && offsetof(dim3, x) == 0 && offsetof(dim3, y) == 4 && offsetof(dim3, z) == 8,
              "dim3 ABI mismatch with alien_serve_cudart_mock.aln");
static_assert(sizeof(MockCudaLaunchRec) == 32 && offsetof(MockCudaLaunchRec, func) == 0 &&
              offsetof(MockCudaLaunchRec, grid) == 8 && offsetof(MockCudaLaunchRec, block) == 20,
              "MockCudaLaunchRec layout mismatch with alien_serve_cudart_mock.aln");
static_assert(sizeof(cublasLtMatmulAlgo_t) == 64 && sizeof(cublasLtMatmulHeuristicResult_t) == 96 &&
              offsetof(cublasLtMatmulHeuristicResult_t, algo) == 0 &&
              offsetof(cublasLtMatmulHeuristicResult_t, workspaceSize) == 64 &&
              offsetof(cublasLtMatmulHeuristicResult_t, state) == 72 &&
              offsetof(cublasLtMatmulHeuristicResult_t, wavesCount) == 76 &&
              offsetof(cublasLtMatmulHeuristicResult_t, reserved) == 80,
              "cublasLtMatmulHeuristicResult_t layout mismatch with alien_serve_cudart_mock.aln");

namespace {
static std::mutex g_cm_mu;
static uint64_t g_cm_state[32];
}

extern "C" {
void cm_lock(void) { g_cm_mu.lock(); }
void cm_unlock(void) { g_cm_mu.unlock(); }
void* cm_state(void) { return g_cm_state; }
const char* cm_err_str(int err) {
    switch (err) {
        case cudaSuccess: return "no error";
        case cudaErrorMemoryAllocation: return "out of memory";
        case cudaErrorInvalidValue: return "invalid argument";
        case cudaErrorNotReady: return "device not ready";
        default: return "mock cuda error";
    }
}
void cm_invoke_exec(void* fn, unsigned gx, unsigned gy, unsigned gz,
                    unsigned bx, unsigned by, unsigned bz, void* const* args, int nargs) {
    if (fn) reinterpret_cast<MockCudaKernelExecFn>(fn)(dim3{gx, gy, gz}, dim3{bx, by, bz}, args, nargs);
}

unsigned int aln_cuda_configure_call(unsigned gx, unsigned gy, unsigned gz,
                                     unsigned bx, unsigned by, unsigned bz, size_t shmem, void* stream);
void aln_cuda_pop_call_cfg(unsigned* g3, unsigned* b3, size_t* shmem, void** stream);
cudaError_t aln_cuda_launch_kernel(const void* func, unsigned gx, unsigned gy, unsigned gz,
                                   unsigned bx, unsigned by, unsigned bz, void** args);

unsigned int cudaConfigureCall(dim3 g, dim3 b, size_t shmem, cudaStream_t stream) {
    return aln_cuda_configure_call(g.x, g.y, g.z, b.x, b.y, b.z, shmem, stream);
}
int __cudaPushCallConfiguration(dim3 g, dim3 b, size_t shmem, void* stream) {
    return (int)aln_cuda_configure_call(g.x, g.y, g.z, b.x, b.y, b.z, shmem, stream);
}
unsigned int __cudaPopCallConfiguration(dim3* g, dim3* b, size_t* shmem, void** stream) {
    unsigned g3[3] = {1, 1, 1}, b3[3] = {1, 1, 1};
    aln_cuda_pop_call_cfg(g3, b3, shmem, stream);
    if (g) *g = dim3{g3[0], g3[1], g3[2]};
    if (b) *b = dim3{b3[0], b3[1], b3[2]};
    return 0;
}
cudaError_t cudaLaunchKernel(const void* func, dim3 g, dim3 b, void** args, size_t shmem, cudaStream_t stream) {
    (void)shmem; (void)stream;
    return aln_cuda_launch_kernel(func, g.x, g.y, g.z, b.x, b.y, b.z, args);
}
}
#else
extern int as_cudart_mock_makefile_stub;
int as_cudart_mock_makefile_stub = 0;
#endif
