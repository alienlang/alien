/* Self-contained CPU mock of CUDA runtime (cudart) and cuBLASLt for host-only testing
 * of ext/ml/serve/alien_serve_cuda.cu without requiring an NVIDIA GPU or CUDA SDK. */
#include <cstdlib>
#include <cstring>
#include <cstdint>
#include <mutex>
#include <unordered_map>
#include <vector>

#include "cuda_runtime.h"
#include "cublasLt.h"

namespace {
static constexpr int kMockMaxKernelArgs = 16;
static constexpr size_t kMockMaxArgBytes = 16;

struct MockCudaState {
    std::mutex mu;
    std::unordered_map<void*, size_t> dev_allocs;
    size_t used_bytes = 0;
    size_t total_bytes = 0;
    uint64_t malloc_calls = 0;
    uint64_t default_stream_syncs = 0;
    int fail_memcpy_async_countdown = 0;
    int fail_default_sync_countdown = 0;
    cudaError_t last_err = cudaSuccess;
    dim3 pending_grid{1, 1, 1};
    dim3 pending_block{1, 1, 1};
    size_t pending_shmem = 0;
    void* pending_stream = nullptr;
    bool pending_valid = false;
    int pending_arg_count = 0;
    alignas(16) uint8_t pending_arg_buf[kMockMaxKernelArgs][kMockMaxArgBytes];
    bool launch_log_enabled = false;
    std::vector<MockCudaLaunchRec> launch_log;
    const void* fail_launch_func = nullptr;
    int fail_launch_countdown = 0;
    bool exec_enabled = false;
    std::unordered_map<const void*, MockCudaKernelExecFn> executors;

    size_t get_total_bytes() {
        if (total_bytes == 0) {
            const char* env = std::getenv("MOCK_CUDA_TOTAL");
            if (env && env[0]) {
                unsigned long long v = std::strtoull(env, nullptr, 10);
                if (v > 0) total_bytes = (size_t)v;
            }
            if (total_bytes == 0) total_bytes = 16ULL * 1024 * 1024 * 1024;
        }
        return total_bytes;
    }
};

MockCudaState& g_state() {
    static MockCudaState st;
    return st;
}

struct MockStream {
    bool capturing = false;
};
struct MockEvent {
    int tag = 1;
};
struct MockGraph {
    int tag = 2;
};
struct MockGraphExec {
    int tag = 3;
};
struct MockLtObj {
    int kind = 0;
};

static bool valid_launch_dims(dim3 g, dim3 b) {
    if (g.x == 0 || g.y == 0 || g.z == 0) return false;
    /* Real CUDA hardware limits across sm_80/sm_90a/sm_100: maxGridSize = (2^31-1, 65535, 65535). */
    if (g.x > 2147483647u || g.y > 65535u || g.z > 65535u) return false;
    if (b.x == 0 || b.y == 0 || b.z == 0) return false;
    uint64_t threads = (uint64_t)b.x * (uint64_t)b.y * (uint64_t)b.z;
    if (threads > 1024ULL || b.x > 1024u || b.y > 1024u || b.z > 64u) return false;
    return true;
}
} /* namespace */

extern "C" {

cudaError_t cudaMalloc(void** devPtr, size_t size) {
    if (!devPtr) return cudaErrorInvalidValue;
    *devPtr = nullptr;
    auto& st = g_state();
    std::lock_guard<std::mutex> lk(st.mu);
    st.malloc_calls++;
    size_t total = st.get_total_bytes();
    if (size > total || st.used_bytes > total - size) {
        st.last_err = cudaErrorMemoryAllocation;
        return cudaErrorMemoryAllocation;
    }
    void* p = std::calloc(1, size ? size : 1);
    if (!p) {
        st.last_err = cudaErrorMemoryAllocation;
        return cudaErrorMemoryAllocation;
    }
    st.dev_allocs[p] = size;
    st.used_bytes += size;
    *devPtr = p;
    return cudaSuccess;
}

cudaError_t cudaFree(void* devPtr) {
    if (!devPtr) return cudaSuccess;
    auto& st = g_state();
    std::lock_guard<std::mutex> lk(st.mu);
    auto it = st.dev_allocs.find(devPtr);
    if (it != st.dev_allocs.end()) {
        st.used_bytes -= it->second;
        st.dev_allocs.erase(it);
    }
    std::free(devPtr);
    return cudaSuccess;
}

cudaError_t cudaHostAlloc(void** pHost, size_t size, unsigned int flags) {
    (void)flags;
    if (!pHost) return cudaErrorInvalidValue;
    *pHost = std::calloc(1, size ? size : 1);
    return *pHost ? cudaSuccess : cudaErrorMemoryAllocation;
}

cudaError_t cudaFreeHost(void* ptr) {
    std::free(ptr);
    return cudaSuccess;
}

cudaError_t cudaMemcpy(void* dst, const void* src, size_t count, enum cudaMemcpyKind kind) {
    (void)kind;
    if (count > 0 && (!dst || !src)) return cudaErrorInvalidValue;
    if (count > 0) std::memcpy(dst, src, count);
    return cudaSuccess;
}

cudaError_t cudaMemcpyAsync(void* dst, const void* src, size_t count, enum cudaMemcpyKind kind, cudaStream_t stream) {
    (void)stream;
    {
        auto& st = g_state();
        std::lock_guard<std::mutex> lk(st.mu);
        if (st.fail_memcpy_async_countdown > 0) {
            if (--st.fail_memcpy_async_countdown == 0) {
                st.last_err = cudaErrorInvalidValue;
                return cudaErrorInvalidValue;
            }
        }
    }
    return cudaMemcpy(dst, src, count, kind);
}

cudaError_t cudaMemset(void* devPtr, int value, size_t count) {
    if (count > 0 && !devPtr) return cudaErrorInvalidValue;
    if (count > 0) std::memset(devPtr, value, count);
    return cudaSuccess;
}

cudaError_t cudaMemsetAsync(void* devPtr, int value, size_t count, cudaStream_t stream) {
    (void)stream;
    return cudaMemset(devPtr, value, count);
}

cudaError_t cudaMemGetInfo(size_t* free_b, size_t* total_b) {
    auto& st = g_state();
    std::lock_guard<std::mutex> lk(st.mu);
    size_t tot = st.get_total_bytes();
    size_t fr = (tot > st.used_bytes) ? (tot - st.used_bytes) : 0;
    if (free_b) *free_b = fr;
    if (total_b) *total_b = tot;
    return cudaSuccess;
}

cudaError_t cudaGetLastError(void) {
    auto& st = g_state();
    std::lock_guard<std::mutex> lk(st.mu);
    cudaError_t e = st.last_err;
    st.last_err = cudaSuccess;
    return e;
}

const char* cudaGetErrorString(cudaError_t error) {
    switch (error) {
        case cudaSuccess: return "no error";
        case cudaErrorMemoryAllocation: return "out of memory";
        case cudaErrorInvalidValue: return "invalid argument";
        case cudaErrorNotReady: return "device not ready";
        default: return "mock cuda error";
    }
}

cudaError_t cudaStreamCreateWithFlags(cudaStream_t* pStream, unsigned int flags) {
    (void)flags;
    if (!pStream) return cudaErrorInvalidValue;
    *pStream = new MockStream();
    return cudaSuccess;
}

cudaError_t cudaStreamDestroy(cudaStream_t stream) {
    delete static_cast<MockStream*>(stream);
    return cudaSuccess;
}

cudaError_t cudaStreamSynchronize(cudaStream_t stream) {
    if (stream == nullptr) {
        auto& st = g_state();
        std::lock_guard<std::mutex> lk(st.mu);
        st.default_stream_syncs++;
        if (st.fail_default_sync_countdown > 0) {
            if (--st.fail_default_sync_countdown == 0) {
                st.last_err = cudaErrorInvalidValue;
                return cudaErrorInvalidValue;
            }
        }
    }
    return cudaSuccess;
}

cudaError_t cudaStreamBeginCapture(cudaStream_t stream, enum cudaStreamCaptureMode mode) {
    (void)mode;
    if (stream) static_cast<MockStream*>(stream)->capturing = true;
    return cudaSuccess;
}

cudaError_t cudaStreamEndCapture(cudaStream_t stream, cudaGraph_t* pGraph) {
    if (stream) static_cast<MockStream*>(stream)->capturing = false;
    if (pGraph) *pGraph = new MockGraph();
    return cudaSuccess;
}

cudaError_t cudaStreamIsCapturing(cudaStream_t stream, enum cudaStreamCaptureStatus* pCaptureStatus) {
    if (pCaptureStatus) {
        bool cap = stream && static_cast<MockStream*>(stream)->capturing;
        *pCaptureStatus = cap ? cudaStreamCaptureStatusActive : cudaStreamCaptureStatusNone;
    }
    return cudaSuccess;
}

cudaError_t cudaEventCreate(cudaEvent_t* event) {
    if (!event) return cudaErrorInvalidValue;
    *event = new MockEvent();
    return cudaSuccess;
}

cudaError_t cudaEventCreateWithFlags(cudaEvent_t* event, unsigned int flags) {
    (void)flags;
    return cudaEventCreate(event);
}

cudaError_t cudaEventDestroy(cudaEvent_t event) {
    delete static_cast<MockEvent*>(event);
    return cudaSuccess;
}

cudaError_t cudaEventRecord(cudaEvent_t event, cudaStream_t stream) {
    (void)event; (void)stream;
    return cudaSuccess;
}

cudaError_t cudaEventSynchronize(cudaEvent_t event) {
    (void)event;
    return cudaSuccess;
}

cudaError_t cudaEventQuery(cudaEvent_t event) {
    (void)event;
    return cudaSuccess;
}

cudaError_t cudaEventElapsedTime(float* ms, cudaEvent_t start, cudaEvent_t end) {
    (void)start; (void)end;
    if (ms) *ms = 0.0f;
    return cudaSuccess;
}

cudaError_t cudaGraphDestroy(cudaGraph_t graph) {
    delete static_cast<MockGraph*>(graph);
    return cudaSuccess;
}

cudaError_t cudaGraphInstantiate(cudaGraphExec_t* pGraphExec, cudaGraph_t graph, unsigned long long flags) {
    (void)graph; (void)flags;
    if (pGraphExec) *pGraphExec = new MockGraphExec();
    return cudaSuccess;
}

cudaError_t cudaGraphExecDestroy(cudaGraphExec_t graphExec) {
    delete static_cast<MockGraphExec*>(graphExec);
    return cudaSuccess;
}

cudaError_t cudaGraphLaunch(cudaGraphExec_t graphExec, cudaStream_t stream) {
    (void)graphExec; (void)stream;
    return cudaSuccess;
}

unsigned int cudaConfigureCall(dim3 gridDim, dim3 blockDim, size_t sharedMem, cudaStream_t stream) {
    auto& st = g_state();
    std::lock_guard<std::mutex> lk(st.mu);
    st.pending_grid = gridDim;
    st.pending_block = blockDim;
    st.pending_shmem = sharedMem;
    st.pending_stream = stream;
    st.pending_arg_count = 0;
    if (!valid_launch_dims(gridDim, blockDim)) {
        st.pending_valid = false;
        st.last_err = cudaErrorInvalidValue;
        return 1;
    }
    st.pending_valid = true;
    return 0;
}

cudaError_t cudaSetupArgument(const void* arg, size_t size, size_t offset) {
    (void)offset;
    auto& st = g_state();
    std::lock_guard<std::mutex> lk(st.mu);
    if (arg && size > 0 && size <= kMockMaxArgBytes && st.pending_arg_count < kMockMaxKernelArgs) {
        std::memset(st.pending_arg_buf[st.pending_arg_count], 0, kMockMaxArgBytes);
        std::memcpy(st.pending_arg_buf[st.pending_arg_count], arg, size);
        st.pending_arg_count++;
    }
    return cudaSuccess;
}

cudaError_t cudaLaunch(const void* func) {
    dim3 g{1, 1, 1};
    dim3 b{1, 1, 1};
    MockCudaKernelExecFn exec_fn = nullptr;
    int nargs = 0;
    alignas(16) uint8_t local_args[kMockMaxKernelArgs][kMockMaxArgBytes];
    void* arg_ptrs[kMockMaxKernelArgs];
    {
        auto& st = g_state();
        std::lock_guard<std::mutex> lk(st.mu);
        if (!st.pending_valid) {
            st.pending_arg_count = 0;
            return cudaErrorInvalidValue;
        }
        g = st.pending_grid;
        b = st.pending_block;
        nargs = st.pending_arg_count;
        st.pending_arg_count = 0;
        st.pending_valid = false;
        if (st.launch_log_enabled) {
            st.launch_log.push_back(MockCudaLaunchRec{func, g, b});
        }
        if (st.fail_launch_countdown > 0 && st.fail_launch_func == func) {
            if (--st.fail_launch_countdown == 0) {
                st.fail_launch_func = nullptr;
                st.last_err = cudaErrorInvalidValue;
                return cudaErrorInvalidValue;
            }
        }
        if (st.exec_enabled) {
            auto it = st.executors.find(func);
            if (it != st.executors.end()) {
                exec_fn = it->second;
                for (int i = 0; i < nargs; ++i) {
                    std::memcpy(local_args[i], st.pending_arg_buf[i], kMockMaxArgBytes);
                    arg_ptrs[i] = local_args[i];
                }
            }
        }
    }
    if (exec_fn) {
        exec_fn(g, b, arg_ptrs, nargs);
    }
    return cudaSuccess;
}

int __cudaPushCallConfiguration(dim3 gridDim, dim3 blockDim, size_t sharedMem, void* stream) {
    return (int)cudaConfigureCall(gridDim, blockDim, sharedMem, stream);
}

unsigned int __cudaPopCallConfiguration(dim3* gridDim, dim3* blockDim, size_t* sharedMem, void** stream) {
    auto& st = g_state();
    std::lock_guard<std::mutex> lk(st.mu);
    if (gridDim) *gridDim = st.pending_grid;
    if (blockDim) *blockDim = st.pending_block;
    if (sharedMem) *sharedMem = st.pending_shmem;
    if (stream) *stream = st.pending_stream;
    return 0;
}

cudaError_t cudaLaunchKernel(const void* func, dim3 gridDim, dim3 blockDim, void** args, size_t sharedMem, cudaStream_t stream) {
    (void)sharedMem; (void)stream;
    if (!valid_launch_dims(gridDim, blockDim)) {
        auto& st = g_state();
        std::lock_guard<std::mutex> lk(st.mu);
        st.last_err = cudaErrorInvalidValue;
        return cudaErrorInvalidValue;
    }
    MockCudaKernelExecFn exec_fn = nullptr;
    {
        auto& st = g_state();
        std::lock_guard<std::mutex> lk(st.mu);
        if (st.launch_log_enabled) {
            st.launch_log.push_back(MockCudaLaunchRec{func, gridDim, blockDim});
        }
        if (st.fail_launch_countdown > 0 && st.fail_launch_func == func) {
            if (--st.fail_launch_countdown == 0) {
                st.fail_launch_func = nullptr;
                st.last_err = cudaErrorInvalidValue;
                return cudaErrorInvalidValue;
            }
        }
        if (st.exec_enabled && args) {
            auto it = st.executors.find(func);
            if (it != st.executors.end()) exec_fn = it->second;
        }
    }
    if (exec_fn && args) {
        exec_fn(gridDim, blockDim, args, kMockMaxKernelArgs);
    }
    return cudaSuccess;
}

cudaError_t cudaFuncSetAttribute(const void* func, enum cudaFuncAttribute attr, int value) {
    (void)func; (void)attr; (void)value;
    return cudaSuccess;
}

uint64_t mock_cuda_malloc_count(void) {
    auto& st = g_state();
    std::lock_guard<std::mutex> lk(st.mu);
    return st.malloc_calls;
}

uint64_t mock_cuda_default_stream_sync_count(void) {
    auto& st = g_state();
    std::lock_guard<std::mutex> lk(st.mu);
    return st.default_stream_syncs;
}

void mock_cuda_fail_next_memcpy_async(int countdown) {
    auto& st = g_state();
    std::lock_guard<std::mutex> lk(st.mu);
    st.fail_memcpy_async_countdown = countdown;
}

void mock_cuda_fail_next_default_sync(int countdown) {
    auto& st = g_state();
    std::lock_guard<std::mutex> lk(st.mu);
    st.fail_default_sync_countdown = countdown;
}

void mock_cuda_set_total_bytes(size_t bytes) {
    auto& st = g_state();
    std::lock_guard<std::mutex> lk(st.mu);
    st.total_bytes = bytes;
}

size_t mock_cuda_alloc_size(const void* devPtr) {
    if (!devPtr) return 0;
    auto& st = g_state();
    std::lock_guard<std::mutex> lk(st.mu);
    auto it = st.dev_allocs.find(const_cast<void*>(devPtr));
    return (it != st.dev_allocs.end()) ? it->second : 0;
}

void mock_cuda_launch_log_reset(void) {
    auto& st = g_state();
    std::lock_guard<std::mutex> lk(st.mu);
    st.launch_log.clear();
}

void mock_cuda_launch_log_enable(int enable) {
    auto& st = g_state();
    std::lock_guard<std::mutex> lk(st.mu);
    st.launch_log_enabled = (enable != 0);
}

size_t mock_cuda_launch_log_count(void) {
    auto& st = g_state();
    std::lock_guard<std::mutex> lk(st.mu);
    return st.launch_log.size();
}

int mock_cuda_launch_log_get(size_t idx, MockCudaLaunchRec* out) {
    auto& st = g_state();
    std::lock_guard<std::mutex> lk(st.mu);
    if (!out || idx >= st.launch_log.size()) return 0;
    *out = st.launch_log[idx];
    return 1;
}

void mock_cuda_fail_next_launch_of(const void* func, int countdown) {
    auto& st = g_state();
    std::lock_guard<std::mutex> lk(st.mu);
    st.fail_launch_func = (countdown > 0) ? func : nullptr;
    st.fail_launch_countdown = (countdown > 0) ? countdown : 0;
}

void mock_cuda_register_executor(const void* func, MockCudaKernelExecFn fn) {
    auto& st = g_state();
    std::lock_guard<std::mutex> lk(st.mu);
    if (fn) st.executors[func] = fn;
    else st.executors.erase(func);
}

void mock_cuda_set_exec_enabled(int enable) {
    auto& st = g_state();
    std::lock_guard<std::mutex> lk(st.mu);
    st.exec_enabled = (enable != 0);
}

cublasStatus_t cublasLtCreate(cublasLtHandle_t* lightHandle) {
    if (!lightHandle) return CUBLAS_STATUS_INVALID_VALUE;
    *lightHandle = new MockLtObj{1};
    return CUBLAS_STATUS_SUCCESS;
}
cublasStatus_t cublasLtDestroy(cublasLtHandle_t lightHandle) {
    delete static_cast<MockLtObj*>(lightHandle);
    return CUBLAS_STATUS_SUCCESS;
}
cublasStatus_t cublasLtMatmulDescCreate(cublasLtMatmulDesc_t* matmulDesc, cublasComputeType_t computeType, cudaDataType scaleType) {
    (void)computeType; (void)scaleType;
    if (!matmulDesc) return CUBLAS_STATUS_INVALID_VALUE;
    *matmulDesc = new MockLtObj{2};
    return CUBLAS_STATUS_SUCCESS;
}
cublasStatus_t cublasLtMatmulDescDestroy(cublasLtMatmulDesc_t matmulDesc) {
    delete static_cast<MockLtObj*>(matmulDesc);
    return CUBLAS_STATUS_SUCCESS;
}
cublasStatus_t cublasLtMatmulDescSetAttribute(cublasLtMatmulDesc_t matmulDesc, cublasLtMatmulDescAttributes_t attr, const void* buf, size_t sizeInBytes) {
    (void)matmulDesc; (void)attr; (void)buf; (void)sizeInBytes;
    return CUBLAS_STATUS_SUCCESS;
}
cublasStatus_t cublasLtMatrixLayoutCreate(cublasLtMatrixLayout_t* matLayout, cudaDataType type, uint64_t rows, uint64_t cols, int64_t ld) {
    (void)type; (void)rows; (void)cols; (void)ld;
    if (!matLayout) return CUBLAS_STATUS_INVALID_VALUE;
    *matLayout = new MockLtObj{3};
    return CUBLAS_STATUS_SUCCESS;
}
cublasStatus_t cublasLtMatrixLayoutDestroy(cublasLtMatrixLayout_t matLayout) {
    delete static_cast<MockLtObj*>(matLayout);
    return CUBLAS_STATUS_SUCCESS;
}
cublasStatus_t cublasLtMatmulPreferenceCreate(cublasLtMatmulPreference_t* pref) {
    if (!pref) return CUBLAS_STATUS_INVALID_VALUE;
    *pref = new MockLtObj{4};
    return CUBLAS_STATUS_SUCCESS;
}
cublasStatus_t cublasLtMatmulPreferenceDestroy(cublasLtMatmulPreference_t pref) {
    delete static_cast<MockLtObj*>(pref);
    return CUBLAS_STATUS_SUCCESS;
}
cublasStatus_t cublasLtMatmulPreferenceSetAttribute(cublasLtMatmulPreference_t pref, cublasLtMatmulPreferenceAttributes_t attr, const void* buf, size_t sizeInBytes) {
    (void)pref; (void)attr; (void)buf; (void)sizeInBytes;
    return CUBLAS_STATUS_SUCCESS;
}
cublasStatus_t cublasLtMatmulAlgoGetHeuristic(
    cublasLtHandle_t lightHandle, cublasLtMatmulDesc_t operationDesc,
    cublasLtMatrixLayout_t Adesc, cublasLtMatrixLayout_t Bdesc,
    cublasLtMatrixLayout_t Cdesc, cublasLtMatrixLayout_t Ddesc,
    cublasLtMatmulPreference_t preference, int requestedAlgoCount,
    cublasLtMatmulHeuristicResult_t heuristicResultsArray[], int* returnAlgoCount) {
    (void)lightHandle; (void)operationDesc; (void)Adesc; (void)Bdesc;
    (void)Cdesc; (void)Ddesc; (void)preference;
    if (requestedAlgoCount > 0 && heuristicResultsArray) {
        std::memset(&heuristicResultsArray[0], 0, sizeof(heuristicResultsArray[0]));
        heuristicResultsArray[0].state = CUBLAS_STATUS_SUCCESS;
    }
    if (returnAlgoCount) *returnAlgoCount = (requestedAlgoCount > 0) ? 1 : 0;
    return CUBLAS_STATUS_SUCCESS;
}
cublasStatus_t cublasLtMatmulAlgoConfigGetAttribute(
    const cublasLtMatmulAlgo_t* algo, cublasLtMatmulAlgoConfigAttributes_t attr,
    void* buf, size_t sizeInBytes, size_t* sizeWritten) {
    (void)algo;
    if (attr == CUBLASLT_ALGO_CONFIG_SPLITK_NUM && buf && sizeInBytes >= sizeof(int32_t)) {
        int32_t sk = 1;
        std::memcpy(buf, &sk, sizeof(sk));
        if (sizeWritten) *sizeWritten = sizeof(sk);
        return CUBLAS_STATUS_SUCCESS;
    }
    if (attr == CUBLASLT_ALGO_CONFIG_REDUCTION_SCHEME && buf && sizeInBytes >= sizeof(uint32_t)) {
        uint32_t rs = CUBLASLT_REDUCTION_SCHEME_NONE;
        std::memcpy(buf, &rs, sizeof(rs));
        if (sizeWritten) *sizeWritten = sizeof(rs);
        return CUBLAS_STATUS_SUCCESS;
    }
    return CUBLAS_STATUS_INVALID_VALUE;
}
cublasStatus_t cublasLtMatmul(
    cublasLtHandle_t lightHandle, cublasLtMatmulDesc_t computeDesc,
    const void* alpha, const void* A, cublasLtMatrixLayout_t Adesc,
    const void* B, cublasLtMatrixLayout_t Bdesc,
    const void* beta, const void* C, cublasLtMatrixLayout_t Cdesc,
    void* D, cublasLtMatrixLayout_t Ddesc,
    const cublasLtMatmulAlgo_t* algo, void* workspace, size_t workspaceSizeInBytes,
    cudaStream_t stream) {
    (void)lightHandle; (void)computeDesc; (void)alpha; (void)A; (void)Adesc;
    (void)B; (void)Bdesc; (void)beta; (void)C; (void)Cdesc;
    (void)D; (void)Ddesc; (void)algo; (void)workspace; (void)workspaceSizeInBytes; (void)stream;
    return CUBLAS_STATUS_SUCCESS;
}

} /* extern "C" */
