/* Verbatim CPU grid/block emulator for the 4 AlienServe AWQ weight-conversion kernels:
 * k_awq_repack, k_awq_build_marlin, k_awq_dequant_to_bf16, and k_awq_dequant_to_fp32.
 * Compiles the exact kernel bodies directly from ext/ml/serve/as_kernels.cuh so host
 * tests execute real production launch geometry against real production kernel indexing. */
#include <cmath>
#include <cstdint>
#include <cstring>

#include "cuda_runtime.h"
#include "cuda_fp16.h"
#include "cuda_bf16.h"
#include "alien_serve_cuda.h"

namespace as_awq_emul {

static dim3 threadIdx{0, 0, 0};
static dim3 blockIdx{0, 0, 0};
static dim3 blockDim{1, 1, 1};
static dim3 gridDim{1, 1, 1};

template <typename T>
static inline T __ldg(const T* ptr) {
    return *ptr;
}

#define AS_HOST_AWQ_EMUL_ONLY 1
#include "as_kernels.cuh"
#undef AS_HOST_AWQ_EMUL_ONLY

template <typename Fn>
static void run_grid(dim3 grid, dim3 block, Fn&& fn) {
    gridDim = grid;
    blockDim = block;
    for (unsigned int bz = 0; bz < grid.z; ++bz) {
        blockIdx.z = bz;
        for (unsigned int by = 0; by < grid.y; ++by) {
            blockIdx.y = by;
            for (unsigned int bx = 0; bx < grid.x; ++bx) {
                blockIdx.x = bx;
                for (unsigned int tz = 0; tz < block.z; ++tz) {
                    threadIdx.z = tz;
                    for (unsigned int ty = 0; ty < block.y; ++ty) {
                        threadIdx.y = ty;
                        for (unsigned int tx = 0; tx < block.x; ++tx) {
                            threadIdx.x = tx;
                            fn();
                        }
                    }
                }
            }
        }
    }
}

template <typename T>
static inline T load_arg(void* const* args, int idx) {
    T v{};
    std::memcpy(&v, args[idx], sizeof(T));
    return v;
}

} /* namespace as_awq_emul */

extern "C" {

void as_awq_emul_exec_repack(dim3 grid, dim3 block, void* const* args, int nargs) {
    if (!args || nargs < 8) return;
    auto* qw_packed = as_awq_emul::load_arg<uint32_t*>(args, 0);
    auto* scales_t  = as_awq_emul::load_arg<float*>(args, 1);
    auto* zeros_t   = as_awq_emul::load_arg<uint8_t*>(args, 2);
    auto* qweight   = as_awq_emul::load_arg<const int32_t*>(args, 3);
    auto* qzeros    = as_awq_emul::load_arg<const int32_t*>(args, 4);
    auto* scales    = as_awq_emul::load_arg<const float*>(args, 5);
    auto  N         = as_awq_emul::load_arg<int32_t>(args, 6);
    auto  K         = as_awq_emul::load_arg<int32_t>(args, 7);
    as_awq_emul::run_grid(grid, block, [&]() {
        as_awq_emul::k_awq_repack(qw_packed, scales_t, zeros_t, qweight, qzeros, scales, N, K);
    });
}

void as_awq_emul_exec_build_marlin(dim3 grid, dim3 block, void* const* args, int nargs) {
    if (!args || nargs < 8) return;
    auto* qw_marlin  = as_awq_emul::load_arg<uint4*>(args, 0);
    auto* sz_col     = as_awq_emul::load_arg<uint32_t*>(args, 1);
    auto* sz_row     = as_awq_emul::load_arg<uint32_t*>(args, 2);
    auto* qw_row     = as_awq_emul::load_arg<const uint32_t*>(args, 3);
    auto* scales_row = as_awq_emul::load_arg<const float*>(args, 4);
    auto* zeros_row  = as_awq_emul::load_arg<const uint8_t*>(args, 5);
    auto  N          = as_awq_emul::load_arg<int32_t>(args, 6);
    auto  K          = as_awq_emul::load_arg<int32_t>(args, 7);
    as_awq_emul::run_grid(grid, block, [&]() {
        as_awq_emul::k_awq_build_marlin(qw_marlin, sz_col, sz_row, qw_row, scales_row, zeros_row, N, K);
    });
}

void as_awq_emul_exec_dequant_to_bf16(dim3 grid, dim3 block, void* const* args, int nargs) {
    if (!args || nargs < 5) return;
    auto* dst       = as_awq_emul::load_arg<__nv_bfloat16*>(args, 0);
    auto* qw_packed = as_awq_emul::load_arg<const uint32_t*>(args, 1);
    auto* sz_row    = as_awq_emul::load_arg<const uint32_t*>(args, 2);
    auto  N         = as_awq_emul::load_arg<int32_t>(args, 3);
    auto  K         = as_awq_emul::load_arg<int32_t>(args, 4);
    as_awq_emul::run_grid(grid, block, [&]() {
        as_awq_emul::k_awq_dequant_to_bf16(dst, qw_packed, sz_row, N, K);
    });
}

void as_awq_emul_exec_dequant_to_fp32(dim3 grid, dim3 block, void* const* args, int nargs) {
    if (!args || nargs < 6) return;
    auto* dst       = as_awq_emul::load_arg<float*>(args, 0);
    auto* qw_packed = as_awq_emul::load_arg<const uint32_t*>(args, 1);
    auto* scales_t  = as_awq_emul::load_arg<const float*>(args, 2);
    auto* zeros_t   = as_awq_emul::load_arg<const uint8_t*>(args, 3);
    auto  N         = as_awq_emul::load_arg<int32_t>(args, 4);
    auto  K         = as_awq_emul::load_arg<int32_t>(args, 5);
    as_awq_emul::run_grid(grid, block, [&]() {
        as_awq_emul::k_awq_dequant_to_fp32(dst, qw_packed, scales_t, zeros_t, N, K);
    });
}

} /* extern "C" */
