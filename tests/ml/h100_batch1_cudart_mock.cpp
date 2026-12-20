/* GPU-free mock CUDA runtime & driver (TMA) implementation for ext/ml/hopper whitebox tests.
 * Faithfully models CUDA grid/block/SMEM limits, per-device cudaFuncSetAttribute state across
 * cudaDeviceReset(), sticky/non-sticky cudaGetLastError() behavior, real cudaMemsetAsync(),
 * TMA descriptor validation, and pluggable verbatim CPU kernel emulation. */
#include "cuda.h"
#include "cuda_runtime.h"

#include <cstring>
#include <unordered_map>
#include <utility>
#include <vector>

const uint3 threadIdx{0, 0, 0};
const uint3 blockIdx{0, 0, 0};
const dim3 blockDim{1, 1, 1};
const dim3 gridDim{1, 1, 1};

namespace {

struct DevState {
    int major = 9;
    int minor = 0;
    std::unordered_map<const void *, int> func_max_smem;
};

struct CallCfg {
    dim3 grid;
    dim3 block;
    size_t smem;
    cudaStream_t stream;
};

static int g_cur_dev = 0;
static DevState g_devs[64];
static cudaError_t g_last_error = cudaSuccess;
static int g_memset_count = 0;
static int g_func_set_attr_count = 0;
static int g_tma_encode_count = 0;
static int g_inject_launch_idx = -1;
static cudaError_t g_inject_launch_err = cudaSuccess;
static int g_inject_set_attr_idx = -1;
static cudaError_t g_inject_set_attr_err = cudaSuccess;
static std::vector<CallCfg> g_cfg_stack;
static std::vector<H100MockLaunchRec> g_launch_log;
static std::unordered_map<const void *, H100MockKernelHandler> g_handlers;

static constexpr int kDefaultMaxDynSmem = 49152;
static constexpr int kH100MaxDynSmem = 232448;
static constexpr int kMaxArgs = 20;
static constexpr size_t kMaxArgBytes = 128;

static CallCfg g_legacy_cfg{};
static bool g_legacy_valid = false;
static int g_legacy_nargs = 0;
alignas(16) static uint8_t g_legacy_arg_buf[kMaxArgs][kMaxArgBytes];

} /* namespace */

extern "C" {

void h100_mock_reset(void) {
    g_cur_dev = 0;
    for (int i = 0; i < 64; ++i) {
        g_devs[i].major = 9;
        g_devs[i].minor = 0;
        g_devs[i].func_max_smem.clear();
    }
    g_last_error = cudaSuccess;
    g_memset_count = 0;
    g_func_set_attr_count = 0;
    g_tma_encode_count = 0;
    g_inject_launch_idx = -1;
    g_inject_launch_err = cudaSuccess;
    g_inject_set_attr_idx = -1;
    g_inject_set_attr_err = cudaSuccess;
    g_cfg_stack.clear();
    g_launch_log.clear();
    g_legacy_valid = false;
    g_legacy_nargs = 0;
}

void h100_mock_set_device(int dev, int major, int minor) {
    if (dev < 0 || dev >= 64) return;
    g_cur_dev = dev;
    g_devs[dev].major = major;
    g_devs[dev].minor = minor;
}

void h100_mock_simulate_device_reset(int dev) {
    if (dev < 0 || dev >= 64) return;
    g_devs[dev].func_max_smem.clear();
}

void h100_mock_inject_stale_error(cudaError_t err) {
    g_last_error = err;
}

void h100_mock_inject_launch_error(int launch_index, cudaError_t err) {
    g_inject_launch_idx = launch_index;
    g_inject_launch_err = err;
}

void h100_mock_inject_set_attr_error(int call_index, cudaError_t err) {
    g_inject_set_attr_idx = call_index;
    g_inject_set_attr_err = err;
}

int h100_mock_launch_count(void) { return (int)g_launch_log.size(); }

int h100_mock_launch_rec(int index, H100MockLaunchRec *out) {
    if (!out || index < 0 || index >= (int)g_launch_log.size()) return 0;
    *out = g_launch_log[(size_t)index];
    return 1;
}

int h100_mock_memset_count(void) { return g_memset_count; }
int h100_mock_func_set_attr_count(void) { return g_func_set_attr_count; }
int h100_mock_tma_encode_count(void) { return g_tma_encode_count; }

void h100_mock_register_kernel(const void *func, H100MockKernelHandler handler) {
    g_handlers[func] = handler;
}

cudaError_t cudaGetDevice(int *device) {
    if (!device) {
        g_last_error = cudaErrorInvalidValue;
        return cudaErrorInvalidValue;
    }
    *device = g_cur_dev;
    return cudaSuccess;
}

cudaError_t cudaDeviceGetAttribute(int *value, enum cudaDeviceAttr attr, int device) {
    if (!value || device < 0 || device >= 64) {
        g_last_error = cudaErrorInvalidValue;
        return cudaErrorInvalidValue;
    }
    if (attr == cudaDevAttrComputeCapabilityMajor) *value = g_devs[device].major;
    else if (attr == cudaDevAttrComputeCapabilityMinor) *value = g_devs[device].minor;
    else {
        g_last_error = cudaErrorInvalidValue;
        return cudaErrorInvalidValue;
    }
    return cudaSuccess;
}

cudaError_t cudaGetLastError(void) {
    cudaError_t e = g_last_error;
    g_last_error = cudaSuccess;
    return e;
}

cudaError_t cudaPeekAtLastError(void) {
    return g_last_error;
}

cudaError_t cudaMemsetAsync(void *devPtr, int value, size_t count, cudaStream_t /*stream*/) {
    if (count > 0 && !devPtr) {
        g_last_error = cudaErrorInvalidValue;
        return cudaErrorInvalidValue;
    }
    if (count > 0) std::memset(devPtr, value, count);
    ++g_memset_count;
    return cudaSuccess;
}

cudaError_t cudaFuncSetAttribute(const void *func, enum cudaFuncAttribute attr, int value) {
    int call_idx = g_func_set_attr_count++;
    if (g_inject_set_attr_idx >= 0 && call_idx == g_inject_set_attr_idx) {
        cudaError_t err = g_inject_set_attr_err;
        g_inject_set_attr_idx = -1;
        g_last_error = err;
        return err;
    }
    if (!func || attr != cudaFuncAttributeMaxDynamicSharedMemorySize ||
        value < 0 || value > kH100MaxDynSmem) {
        g_last_error = cudaErrorInvalidValue;
        return cudaErrorInvalidValue;
    }
    g_devs[g_cur_dev].func_max_smem[func] = value;
    return cudaSuccess;
}

const char *cudaGetErrorString(cudaError_t err) {
    switch (err) {
        case cudaSuccess: return "no error";
        case cudaErrorInvalidValue: return "invalid argument";
        case cudaErrorMemoryAllocation: return "out of memory";
        case cudaErrorInvalidConfiguration: return "invalid configuration argument";
        case cudaErrorNotSupported: return "operation not supported";
        default: return "unknown error";
    }
}

unsigned int cudaConfigureCall(dim3 grid, dim3 block, size_t sharedMem, cudaStream_t stream) {
    g_legacy_cfg = CallCfg{grid, block, sharedMem, stream};
    g_legacy_valid = true;
    g_legacy_nargs = 0;
    return 0u;
}

cudaError_t cudaSetupArgument(const void *arg, size_t size, size_t /*offset*/) {
    if (arg && size > 0 && size <= kMaxArgBytes && g_legacy_nargs < kMaxArgs) {
        std::memset(g_legacy_arg_buf[g_legacy_nargs], 0, kMaxArgBytes);
        std::memcpy(g_legacy_arg_buf[g_legacy_nargs], arg, size);
        ++g_legacy_nargs;
    }
    return cudaSuccess;
}

cudaError_t cudaLaunch(const void *func) {
    if (!g_legacy_valid) {
        g_last_error = cudaErrorInvalidConfiguration;
        return cudaErrorInvalidConfiguration;
    }
    CallCfg c = g_legacy_cfg;
    int n = g_legacy_nargs;
    g_legacy_valid = false;
    g_legacy_nargs = 0;
    alignas(16) uint8_t local_buf[kMaxArgs][kMaxArgBytes];
    void *arg_ptrs[kMaxArgs];
    for (int i = 0; i < n; ++i) {
        std::memcpy(local_buf[i], g_legacy_arg_buf[i], kMaxArgBytes);
        arg_ptrs[i] = local_buf[i];
    }
    return cudaLaunchKernel(func, c.grid, c.block, arg_ptrs, c.smem, c.stream);
}

unsigned int __cudaPushCallConfiguration(dim3 grid, dim3 block, size_t sharedMem, cudaStream_t stream) {
    g_cfg_stack.push_back(CallCfg{grid, block, sharedMem, stream});
    return 0u;
}

cudaError_t __cudaPopCallConfiguration(dim3 *grid, dim3 *block, size_t *sharedMem, void *stream) {
    if (g_cfg_stack.empty()) {
        g_last_error = cudaErrorInvalidConfiguration;
        return cudaErrorInvalidConfiguration;
    }
    CallCfg c = g_cfg_stack.back();
    g_cfg_stack.pop_back();
    if (grid) *grid = c.grid;
    if (block) *block = c.block;
    if (sharedMem) *sharedMem = c.smem;
    if (stream) std::memcpy(stream, &c.stream, sizeof(cudaStream_t));
    return cudaSuccess;
}

cudaError_t cudaLaunchKernel(const void *func, dim3 grid, dim3 block, void **args, size_t sharedMem, cudaStream_t stream) {
    int launch_idx = (int)g_launch_log.size();
    cudaError_t rc = cudaSuccess;

    if (g_inject_launch_idx >= 0 && launch_idx == g_inject_launch_idx) {
        rc = g_inject_launch_err;
        g_inject_launch_idx = -1;
    } else if (!func || grid.x == 0 || grid.y == 0 || grid.z == 0 ||
               grid.x > 2147483647u || grid.y > 65535u || grid.z > 65535u ||
               block.x == 0 || block.y == 0 || block.z == 0 ||
               (uint64_t)block.x * (uint64_t)block.y * (uint64_t)block.z > 1024u) {
        rc = cudaErrorInvalidConfiguration;
    } else {
        int max_smem = kDefaultMaxDynSmem;
        auto it_s = g_devs[g_cur_dev].func_max_smem.find(func);
        if (it_s != g_devs[g_cur_dev].func_max_smem.end()) max_smem = it_s->second;
        if (sharedMem > (size_t)max_smem) rc = cudaErrorInvalidValue;
    }

    g_launch_log.push_back(H100MockLaunchRec{
        func, grid.x, grid.y, grid.z, block.x, block.y, block.z, sharedMem, stream, rc});
    if (rc != cudaSuccess) {
        g_last_error = rc;
        return rc;
    }

    auto it = g_handlers.find(func);
    if (it != g_handlers.end() && it->second) {
        it->second(grid, block, args, sharedMem);
    }
    return cudaSuccess;
}

CUresult cuTensorMapEncodeTiled(
    CUtensorMap *tensorMap,
    CUtensorMapDataType tensorDataType,
    uint32_t tensorRank,
    void *globalAddress,
    const uint64_t *globalDim,
    const uint64_t *globalStrides,
    const uint32_t *boxDim,
    const uint32_t *elementStrides,
    CUtensorMapInterleave interleave,
    CUtensorMapSwizzle swizzle,
    CUtensorMapL2promotion /*l2Promotion*/,
    CUtensorMapFloatOOBfill /*oobFill*/) {
    ++g_tma_encode_count;
    if (!tensorMap || !globalAddress || !globalDim || !globalStrides || !boxDim || !elementStrides)
        return CUDA_ERROR_INVALID_VALUE;
    if (tensorDataType != CU_TENSOR_MAP_DATA_TYPE_UINT8 || tensorRank != 2u ||
        interleave != CU_TENSOR_MAP_INTERLEAVE_NONE)
        return CUDA_ERROR_INVALID_VALUE;
    if (((uintptr_t)globalAddress & 15u) != 0u) return CUDA_ERROR_INVALID_VALUE;
    if (globalDim[0] == 0u || globalDim[1] == 0u ||
        globalDim[0] > (1ULL << 32) || globalDim[1] > (1ULL << 32))
        return CUDA_ERROR_INVALID_VALUE;
    if (globalStrides[0] == 0u || (globalStrides[0] & 15u) != 0u || globalStrides[0] >= (1ULL << 40))
        return CUDA_ERROR_INVALID_VALUE;
    if (boxDim[0] == 0u || boxDim[0] > 256u || boxDim[1] == 0u || boxDim[1] > 256u)
        return CUDA_ERROR_INVALID_VALUE;
    if (swizzle == CU_TENSOR_MAP_SWIZZLE_128B && boxDim[0] > 128u)
        return CUDA_ERROR_INVALID_VALUE;
    if (elementStrides[0] == 0u || elementStrides[0] > 8u ||
        elementStrides[1] == 0u || elementStrides[1] > 8u)
        return CUDA_ERROR_INVALID_VALUE;

    std::memset(tensorMap, 0, sizeof(*tensorMap));
    tensorMap->opaque[0] = (uint64_t)(uintptr_t)globalAddress;
    tensorMap->opaque[1] = globalDim[0];
    tensorMap->opaque[2] = globalDim[1];
    tensorMap->opaque[3] = globalStrides[0];
    tensorMap->opaque[4] = ((uint64_t)boxDim[1] << 32) | boxDim[0];
    return CUDA_SUCCESS;
}

} /* extern "C" */
