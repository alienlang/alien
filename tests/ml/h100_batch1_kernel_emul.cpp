/* Verbatim CPU CTA/Warp emulator for ext/ml/hopper sm_90a kernels under ASan+UBSan+LSan.
 * Compiles the EXACT production kernel bodies from ext/ml/hopper headers and executes every
 * thread of each CTA concurrently with real __syncthreads(), masked __shfl_*_sync(),
 * __any_sync(), ldmatrix.x4.trans, mma.m16n8k16, and atomic operations. */
#define ALIEN_H100_CPU_EMUL_TU 1

#include <atomic>
#include <cmath>
#include <condition_variable>
#include <cstdint>
#include <cstring>
#include <functional>
#include <mutex>
#include <pthread.h>
#include <vector>

#include "cuda.h"
#include "cuda_runtime.h"
#include "cuda_bf16.h"
#include "cuda_fp16.h"
#include "cuda_fp8.h"

namespace h100_emul {

struct MaskSync {
    std::mutex mu;
    std::condition_variable cv;
    int arrived = 0;
    int gen = 0;
    void sync(int count) {
        std::unique_lock<std::mutex> lk(mu);
        int g = gen;
        if (++arrived == count) {
            arrived = 0;
            ++gen;
            cv.notify_all();
        } else {
            cv.wait(lk, [&]() { return gen != g; });
        }
    }
};

static thread_local dim3 threadIdx{0, 0, 0};
static dim3 blockIdx{0, 0, 0};
static dim3 blockDim{1, 1, 1};
static dim3 gridDim{1, 1, 1};

static constexpr int kMaxWarps = 16;
static pthread_barrier_t g_cta_bar;
static MaskSync g_warp_sync[kMaxWarps];
static MaskSync g_warp_sync_lo16[kMaxWarps];
static uint32_t g_warp_shfl_buf[kMaxWarps][32];
static uint32_t g_warp_shfl_buf_lo16[kMaxWarps][16];
static int g_warp_pred_buf[kMaxWarps][32];
static const void *g_warp_lm_ptrs[kMaxWarps][32];
static float g_warp_mma_a[kMaxWarps][16][16];
static float g_warp_mma_b[kMaxWarps][16][8];

static inline int cur_tid() {
    return (int)(threadIdx.z * blockDim.y * blockDim.x + threadIdx.y * blockDim.x + threadIdx.x);
}
static inline int popcount32(unsigned int m) { return __builtin_popcount(m); }

static inline void __syncthreads() { pthread_barrier_wait(&g_cta_bar); }
static inline void __syncwarp(unsigned int mask = 0xFFFFFFFFu) {
    int w = cur_tid() >> 5;
    g_warp_sync[w].sync(popcount32(mask));
}
static inline void __trap() { __builtin_trap(); }

template <typename T>
static inline T __ldg(const T *p) { return *p; }

static inline uint32_t atomicMax(uint32_t *addr, uint32_t val) {
    uint32_t cur = __atomic_load_n(addr, __ATOMIC_RELAXED);
    while (val > cur) {
        if (__atomic_compare_exchange_n(addr, &cur, val, true, __ATOMIC_RELAXED, __ATOMIC_RELAXED))
            break;
    }
    return cur;
}

static inline int atomicOr(int *addr, int val) {
    return __atomic_fetch_or(addr, val, __ATOMIC_RELAXED);
}

template <typename T>
static inline T __shfl_xor_sync(unsigned int mask, T val, int lane_mask, int width = 32) {
    int t = cur_tid(), w = t >> 5, lane = t & 31;
    uint32_t bits = 0;
    std::memcpy(&bits, &val, sizeof(T));
    int src = (lane & ~(width - 1)) | ((lane ^ lane_mask) & (width - 1));
    uint32_t out_bits = 0;
    if (mask == 0x0000FFFFu) {
        g_warp_shfl_buf_lo16[w][lane] = bits;
        g_warp_sync_lo16[w].sync(16);
        out_bits = g_warp_shfl_buf_lo16[w][src];
        g_warp_sync_lo16[w].sync(16);
    } else {
        int cnt = popcount32(mask);
        g_warp_shfl_buf[w][lane] = bits;
        g_warp_sync[w].sync(cnt);
        out_bits = g_warp_shfl_buf[w][src];
        g_warp_sync[w].sync(cnt);
    }
    T out{};
    std::memcpy(&out, &out_bits, sizeof(T));
    return out;
}

template <typename T>
static inline T __shfl_down_sync(unsigned int mask, T val, unsigned int delta, int width = 32) {
    int t = cur_tid(), w = t >> 5, lane = t & 31;
    int cnt = popcount32(mask);
    uint32_t bits = 0;
    std::memcpy(&bits, &val, sizeof(T));
    g_warp_shfl_buf[w][lane] = bits;
    g_warp_sync[w].sync(cnt);
    int base = lane & ~(width - 1);
    int local = lane & (width - 1);
    int src = (local + (int)delta < width) ? (base + local + (int)delta) : lane;
    uint32_t out_bits = g_warp_shfl_buf[w][src];
    g_warp_sync[w].sync(cnt);
    T out{};
    std::memcpy(&out, &out_bits, sizeof(T));
    return out;
}

static inline int __any_sync(unsigned int mask, int pred) {
    int t = cur_tid(), w = t >> 5, lane = t & 31;
    int cnt = popcount32(mask);
    g_warp_pred_buf[w][lane] = (pred != 0) ? 1 : 0;
    g_warp_sync[w].sync(cnt);
    int any = 0;
    for (int i = 0; i < 32; ++i) {
        if ((mask & (1u << i)) && g_warp_pred_buf[w][i]) { any = 1; break; }
    }
    g_warp_sync[w].sync(cnt);
    return any;
}

static inline void h100_host_emu_ldmatrix_x4_trans(
    uint32_t &r0, uint32_t &r1, uint32_t &r2, uint32_t &r3, const void *smem_ptr) {
    int t = cur_tid(), w = t >> 5, lane = t & 31;
    int grp = lane >> 2, tig = lane & 3;
    g_warp_lm_ptrs[w][lane] = smem_ptr;
    g_warp_sync[w].sync(32);
    uint32_t out[4];
    for (int m = 0; m < 4; ++m) {
        const uint16_t *pa = reinterpret_cast<const uint16_t *>(g_warp_lm_ptrs[w][m * 8 + 2 * tig + 0]);
        const uint16_t *pb = reinterpret_cast<const uint16_t *>(g_warp_lm_ptrs[w][m * 8 + 2 * tig + 1]);
        out[m] = (uint32_t)pa[grp] | ((uint32_t)pb[grp] << 16);
    }
    g_warp_sync[w].sync(32);
    r0 = out[0]; r1 = out[1]; r2 = out[2]; r3 = out[3];
}

template <bool IS_FP16>
static inline void unpack_f16_pair(uint32_t u, float &lo, float &hi) {
    if constexpr (IS_FP16) {
        __half h0{(uint16_t)(u & 0xFFFFu)}, h1{(uint16_t)(u >> 16)};
        lo = __half2float(h0);
        hi = __half2float(h1);
    } else {
        __nv_bfloat16 b0{(uint16_t)(u & 0xFFFFu)}, b1{(uint16_t)(u >> 16)};
        lo = __bfloat162float(b0);
        hi = __bfloat162float(b1);
    }
}

template <bool IS_FP16>
static inline void h100_host_emu_mma_m16n8k16_f32(
    float &d0, float &d1, float &d2, float &d3,
    uint32_t a0, uint32_t a1, uint32_t a2, uint32_t a3,
    uint32_t b0, uint32_t b1) {
    int t = cur_tid(), w = t >> 5, lane = t & 31;
    int grp = lane >> 2, tig = lane & 3;
    float lo, hi;
    unpack_f16_pair<IS_FP16>(a0, lo, hi);
    g_warp_mma_a[w][grp][2 * tig + 0] = lo; g_warp_mma_a[w][grp][2 * tig + 1] = hi;
    unpack_f16_pair<IS_FP16>(a1, lo, hi);
    g_warp_mma_a[w][grp + 8][2 * tig + 0] = lo; g_warp_mma_a[w][grp + 8][2 * tig + 1] = hi;
    unpack_f16_pair<IS_FP16>(a2, lo, hi);
    g_warp_mma_a[w][grp][2 * tig + 8] = lo; g_warp_mma_a[w][grp][2 * tig + 9] = hi;
    unpack_f16_pair<IS_FP16>(a3, lo, hi);
    g_warp_mma_a[w][grp + 8][2 * tig + 8] = lo; g_warp_mma_a[w][grp + 8][2 * tig + 9] = hi;

    unpack_f16_pair<IS_FP16>(b0, lo, hi);
    g_warp_mma_b[w][2 * tig + 0][grp] = lo; g_warp_mma_b[w][2 * tig + 1][grp] = hi;
    unpack_f16_pair<IS_FP16>(b1, lo, hi);
    g_warp_mma_b[w][2 * tig + 8][grp] = lo; g_warp_mma_b[w][2 * tig + 9][grp] = hi;

    g_warp_sync[w].sync(32);

    float s0 = d0, s1 = d1, s2 = d2, s3 = d3;
    for (int k = 0; k < 16; ++k) {
        s0 += g_warp_mma_a[w][grp][k]     * g_warp_mma_b[w][k][2 * tig + 0];
        s1 += g_warp_mma_a[w][grp][k]     * g_warp_mma_b[w][k][2 * tig + 1];
        s2 += g_warp_mma_a[w][grp + 8][k] * g_warp_mma_b[w][k][2 * tig + 0];
        s3 += g_warp_mma_a[w][grp + 8][k] * g_warp_mma_b[w][k][2 * tig + 1];
    }
    d0 = s0; d1 = s1; d2 = s2; d3 = s3;
    g_warp_sync[w].sync(32);
}

static inline int min(int a, int b) { return a < b ? a : b; }

#undef __shared__
#define __shared__ static
#include "h100_flash_decode.cuh"
#include "h100_fp8_quant_wgmma.cuh"
#include "h100_fused_qkv_rope.cuh"
#include "h100_fused_swiglu.cuh"
#include "h100_kv_quant_decode.cuh"
#undef __shared__
#define __shared__

struct ThreadTask {
    dim3 tid;
    const std::function<void()> *fn;
};

static void *cta_worker(void *arg) {
    auto *task = reinterpret_cast<ThreadTask *>(arg);
    threadIdx = task->tid;
    (*task->fn)();
    return nullptr;
}

static void run_grid_mt(dim3 grid, dim3 block, const std::function<void()> &fn) {
    gridDim = grid;
    blockDim = block;
    int n_thr = (int)(block.x * block.y * block.z);
    for (unsigned bz = 0; bz < grid.z; ++bz) {
        blockIdx.z = bz;
        for (unsigned by = 0; by < grid.y; ++by) {
            blockIdx.y = by;
            for (unsigned bx = 0; bx < grid.x; ++bx) {
                blockIdx.x = bx;
                pthread_barrier_init(&g_cta_bar, nullptr, (unsigned)n_thr);
                std::vector<pthread_t> tids((size_t)n_thr);
                std::vector<ThreadTask> tasks((size_t)n_thr);
                int idx = 0;
                for (unsigned tz = 0; tz < block.z; ++tz) {
                    for (unsigned ty = 0; ty < block.y; ++ty) {
                        for (unsigned tx = 0; tx < block.x; ++tx) {
                            tasks[(size_t)idx] = ThreadTask{dim3(tx, ty, tz), &fn};
                            pthread_create(&tids[(size_t)idx], nullptr, cta_worker, &tasks[(size_t)idx]);
                            ++idx;
                        }
                    }
                }
                for (int i = 0; i < n_thr; ++i) pthread_join(tids[(size_t)i], nullptr);
                pthread_barrier_destroy(&g_cta_bar);
            }
        }
    }
}

static void run_grid_seq(dim3 grid, dim3 block, const std::function<void()> &fn) {
    gridDim = grid;
    blockDim = block;
    for (unsigned bz = 0; bz < grid.z; ++bz) {
        blockIdx.z = bz;
        for (unsigned by = 0; by < grid.y; ++by) {
            blockIdx.y = by;
            for (unsigned bx = 0; bx < grid.x; ++bx) {
                blockIdx.x = bx;
                for (unsigned tz = 0; tz < block.z; ++tz) {
                    for (unsigned ty = 0; ty < block.y; ++ty) {
                        for (unsigned tx = 0; tx < block.x; ++tx) {
                            threadIdx = dim3(tx, ty, tz);
                            fn();
                        }
                    }
                }
            }
        }
    }
}

template <typename T>
static inline T arg_as(void **args, int idx) {
    T v{};
    std::memcpy(&v, args[idx], sizeof(T));
    return v;
}

} /* namespace h100_emul */

extern "C" {

void h100_emul_flash_decode_f16_dense(dim3 g, dim3 b, void **a, size_t) {
    h100_emul::run_grid_mt(g, b, [&]() {
        h100_emul::k_h100_flash_decode_tc2w_splitk<true, false>(
            h100_emul::arg_as<const uint16_t *>(a, 0), h100_emul::arg_as<const uint16_t *>(a, 1),
            h100_emul::arg_as<const uint16_t *>(a, 2), h100_emul::arg_as<const int32_t *>(a, 3),
            h100_emul::arg_as<float *>(a, 4), h100_emul::arg_as<float *>(a, 5),
            h100_emul::arg_as<int>(a, 6), h100_emul::arg_as<int>(a, 7), h100_emul::arg_as<int>(a, 8),
            h100_emul::arg_as<int>(a, 9), h100_emul::arg_as<int>(a, 10), h100_emul::arg_as<int>(a, 11),
            h100_emul::arg_as<int>(a, 12), h100_emul::arg_as<int>(a, 13), h100_emul::arg_as<float>(a, 14));
    });
}

void h100_emul_flash_decode_bf16_dense(dim3 g, dim3 b, void **a, size_t) {
    h100_emul::run_grid_mt(g, b, [&]() {
        h100_emul::k_h100_flash_decode_tc2w_splitk<false, false>(
            h100_emul::arg_as<const uint16_t *>(a, 0), h100_emul::arg_as<const uint16_t *>(a, 1),
            h100_emul::arg_as<const uint16_t *>(a, 2), h100_emul::arg_as<const int32_t *>(a, 3),
            h100_emul::arg_as<float *>(a, 4), h100_emul::arg_as<float *>(a, 5),
            h100_emul::arg_as<int>(a, 6), h100_emul::arg_as<int>(a, 7), h100_emul::arg_as<int>(a, 8),
            h100_emul::arg_as<int>(a, 9), h100_emul::arg_as<int>(a, 10), h100_emul::arg_as<int>(a, 11),
            h100_emul::arg_as<int>(a, 12), h100_emul::arg_as<int>(a, 13), h100_emul::arg_as<float>(a, 14));
    });
}

void h100_emul_flash_decode_bf16_paged(dim3 g, dim3 b, void **a, size_t) {
    h100_emul::run_grid_mt(g, b, [&]() {
        h100_emul::k_h100_flash_decode_tc2w_splitk<false, true>(
            h100_emul::arg_as<const uint16_t *>(a, 0), h100_emul::arg_as<const uint16_t *>(a, 1),
            h100_emul::arg_as<const uint16_t *>(a, 2), h100_emul::arg_as<const int32_t *>(a, 3),
            h100_emul::arg_as<float *>(a, 4), h100_emul::arg_as<float *>(a, 5),
            h100_emul::arg_as<int>(a, 6), h100_emul::arg_as<int>(a, 7), h100_emul::arg_as<int>(a, 8),
            h100_emul::arg_as<int>(a, 9), h100_emul::arg_as<int>(a, 10), h100_emul::arg_as<int>(a, 11),
            h100_emul::arg_as<int>(a, 12), h100_emul::arg_as<int>(a, 13), h100_emul::arg_as<float>(a, 14));
    });
}

void h100_emul_flash_decode_reduce_bf16(dim3 g, dim3 b, void **a, size_t) {
    h100_emul::run_grid_mt(g, b, [&]() {
        h100_emul::k_h100_flash_decode_reduce<false>(
            h100_emul::arg_as<const float *>(a, 0), h100_emul::arg_as<const float *>(a, 1),
            h100_emul::arg_as<uint16_t *>(a, 2), h100_emul::arg_as<int>(a, 3),
            h100_emul::arg_as<int>(a, 4), h100_emul::arg_as<int>(a, 5));
    });
}

void h100_emul_flash_decode_reduce_fp16(dim3 g, dim3 b, void **a, size_t) {
    h100_emul::run_grid_mt(g, b, [&]() {
        h100_emul::k_h100_flash_decode_reduce<true>(
            h100_emul::arg_as<const float *>(a, 0), h100_emul::arg_as<const float *>(a, 1),
            h100_emul::arg_as<uint16_t *>(a, 2), h100_emul::arg_as<int>(a, 3),
            h100_emul::arg_as<int>(a, 4), h100_emul::arg_as<int>(a, 5));
    });
}

void h100_emul_kvq_write_i8(dim3 g, dim3 b, void **a, size_t) {
    h100_emul::run_grid_mt(g, b, [&]() {
        h100_emul::k_h100_kvq_write_paged<false>(
            h100_emul::arg_as<const __nv_bfloat16 *>(a, 0), h100_emul::arg_as<const __nv_bfloat16 *>(a, 1),
            h100_emul::arg_as<uint8_t *>(a, 2), h100_emul::arg_as<uint8_t *>(a, 3),
            h100_emul::arg_as<float *>(a, 4), h100_emul::arg_as<float *>(a, 5),
            h100_emul::arg_as<const int32_t *>(a, 6), h100_emul::arg_as<int>(a, 7),
            h100_emul::arg_as<int>(a, 8), h100_emul::arg_as<int>(a, 9), h100_emul::arg_as<int>(a, 10));
    });
}

void h100_emul_kvq_write_fp8(dim3 g, dim3 b, void **a, size_t) {
    h100_emul::run_grid_mt(g, b, [&]() {
        h100_emul::k_h100_kvq_write_paged<true>(
            h100_emul::arg_as<const __nv_bfloat16 *>(a, 0), h100_emul::arg_as<const __nv_bfloat16 *>(a, 1),
            h100_emul::arg_as<uint8_t *>(a, 2), h100_emul::arg_as<uint8_t *>(a, 3),
            h100_emul::arg_as<float *>(a, 4), h100_emul::arg_as<float *>(a, 5),
            h100_emul::arg_as<const int32_t *>(a, 6), h100_emul::arg_as<int>(a, 7),
            h100_emul::arg_as<int>(a, 8), h100_emul::arg_as<int>(a, 9), h100_emul::arg_as<int>(a, 10));
    });
}

void h100_emul_kvq_decode_i8(dim3 g, dim3 b, void **a, size_t) {
    h100_emul::run_grid_mt(g, b, [&]() {
        h100_emul::k_h100_kvq_decode_tc2w_splitk<false>(
            h100_emul::arg_as<const __nv_bfloat16 *>(a, 0), h100_emul::arg_as<const uint8_t *>(a, 1),
            h100_emul::arg_as<const uint8_t *>(a, 2), h100_emul::arg_as<const float *>(a, 3),
            h100_emul::arg_as<const float *>(a, 4), h100_emul::arg_as<const int32_t *>(a, 5),
            h100_emul::arg_as<const int32_t *>(a, 6), h100_emul::arg_as<float *>(a, 7),
            h100_emul::arg_as<float *>(a, 8), h100_emul::arg_as<int>(a, 9),
            h100_emul::arg_as<int>(a, 10), h100_emul::arg_as<int>(a, 11),
            h100_emul::arg_as<int>(a, 12), h100_emul::arg_as<int>(a, 13),
            h100_emul::arg_as<int>(a, 14), h100_emul::arg_as<float>(a, 15));
    });
}

void h100_emul_kvq_decode_fp8(dim3 g, dim3 b, void **a, size_t) {
    h100_emul::run_grid_mt(g, b, [&]() {
        h100_emul::k_h100_kvq_decode_tc2w_splitk<true>(
            h100_emul::arg_as<const __nv_bfloat16 *>(a, 0), h100_emul::arg_as<const uint8_t *>(a, 1),
            h100_emul::arg_as<const uint8_t *>(a, 2), h100_emul::arg_as<const float *>(a, 3),
            h100_emul::arg_as<const float *>(a, 4), h100_emul::arg_as<const int32_t *>(a, 5),
            h100_emul::arg_as<const int32_t *>(a, 6), h100_emul::arg_as<float *>(a, 7),
            h100_emul::arg_as<float *>(a, 8), h100_emul::arg_as<int>(a, 9),
            h100_emul::arg_as<int>(a, 10), h100_emul::arg_as<int>(a, 11),
            h100_emul::arg_as<int>(a, 12), h100_emul::arg_as<int>(a, 13),
            h100_emul::arg_as<int>(a, 14), h100_emul::arg_as<float>(a, 15));
    });
}

void h100_emul_fp8_amax(dim3 g, dim3 b, void **a, size_t) {
    h100_emul::run_grid_mt(g, b, [&]() {
        h100_emul::k_h100_fp8_amax_bf16(
            h100_emul::arg_as<const __nv_bfloat16 *>(a, 0),
            h100_emul::arg_as<uint32_t *>(a, 1), h100_emul::arg_as<int64_t>(a, 2));
    });
}

void h100_emul_fp8_quant_tensor(dim3 g, dim3 b, void **a, size_t) {
    h100_emul::run_grid_seq(g, b, [&]() {
        h100_emul::k_h100_fp8_quant_tensor_bf16(
            h100_emul::arg_as<const __nv_bfloat16 *>(a, 0), h100_emul::arg_as<const uint32_t *>(a, 1),
            h100_emul::arg_as<__nv_fp8_e4m3 *>(a, 2), h100_emul::arg_as<float *>(a, 3),
            h100_emul::arg_as<float *>(a, 4), h100_emul::arg_as<float *>(a, 5),
            h100_emul::arg_as<int64_t>(a, 6));
    });
}

void h100_emul_fp8_dequant(dim3 g, dim3 b, void **a, size_t) {
    h100_emul::run_grid_seq(g, b, [&]() {
        h100_emul::k_h100_fp8_dequant_bf16(
            h100_emul::arg_as<const __nv_fp8_e4m3 *>(a, 0), h100_emul::arg_as<const float *>(a, 1),
            h100_emul::arg_as<__nv_bfloat16 *>(a, 2), h100_emul::arg_as<int64_t>(a, 3));
    });
}

void h100_emul_fp8_transpose_dual(dim3 g, dim3 b, void **a, size_t) {
    h100_emul::run_grid_mt(g, b, [&]() {
        h100_emul::k_h100_fp8_quant_transpose_bf16<true>(
            h100_emul::arg_as<const __nv_bfloat16 *>(a, 0), h100_emul::arg_as<const uint32_t *>(a, 1),
            h100_emul::arg_as<__nv_fp8_e4m3 *>(a, 2), h100_emul::arg_as<__nv_fp8_e4m3 *>(a, 3),
            h100_emul::arg_as<float *>(a, 4), h100_emul::arg_as<float *>(a, 5),
            h100_emul::arg_as<float *>(a, 6), h100_emul::arg_as<int>(a, 7), h100_emul::arg_as<int>(a, 8));
    });
}

void h100_emul_fp8_transpose_only(dim3 g, dim3 b, void **a, size_t) {
    h100_emul::run_grid_mt(g, b, [&]() {
        h100_emul::k_h100_fp8_quant_transpose_bf16<false>(
            h100_emul::arg_as<const __nv_bfloat16 *>(a, 0), h100_emul::arg_as<const uint32_t *>(a, 1),
            h100_emul::arg_as<__nv_fp8_e4m3 *>(a, 2), h100_emul::arg_as<__nv_fp8_e4m3 *>(a, 3),
            h100_emul::arg_as<float *>(a, 4), h100_emul::arg_as<float *>(a, 5),
            h100_emul::arg_as<float *>(a, 6), h100_emul::arg_as<int>(a, 7), h100_emul::arg_as<int>(a, 8));
    });
}

void h100_emul_qkv_rope_fwd_128_qkn_save(dim3 g, dim3 b, void **a, size_t) {
    h100_emul::run_grid_mt(g, b, [&]() {
        h100_emul::k_h100_fused_qkv_rope_fwd_bf16<128, true, true>(
            h100_emul::arg_as<const __nv_bfloat16 *>(a, 0), h100_emul::arg_as<const float *>(a, 1),
            h100_emul::arg_as<const float *>(a, 2), h100_emul::arg_as<const __nv_bfloat16 *>(a, 3),
            h100_emul::arg_as<const __nv_bfloat16 *>(a, 4), h100_emul::arg_as<__nv_bfloat16 *>(a, 5),
            h100_emul::arg_as<__nv_bfloat16 *>(a, 6), h100_emul::arg_as<__nv_bfloat16 *>(a, 7),
            h100_emul::arg_as<float *>(a, 8), h100_emul::arg_as<float *>(a, 9),
            h100_emul::arg_as<int>(a, 10), h100_emul::arg_as<int>(a, 11), h100_emul::arg_as<int>(a, 12));
    });
}

void h100_emul_qkv_rope_bwd_128_qkn(dim3 g, dim3 b, void **a, size_t) {
    h100_emul::run_grid_mt(g, b, [&]() {
        h100_emul::k_h100_fused_qkv_rope_bwd_bf16<128, true>(
            h100_emul::arg_as<const __nv_bfloat16 *>(a, 0), h100_emul::arg_as<const float *>(a, 1),
            h100_emul::arg_as<const float *>(a, 2), h100_emul::arg_as<const __nv_bfloat16 *>(a, 3),
            h100_emul::arg_as<const __nv_bfloat16 *>(a, 4), h100_emul::arg_as<const float *>(a, 5),
            h100_emul::arg_as<const float *>(a, 6), h100_emul::arg_as<const __nv_bfloat16 *>(a, 7),
            h100_emul::arg_as<const __nv_bfloat16 *>(a, 8), h100_emul::arg_as<const __nv_bfloat16 *>(a, 9),
            h100_emul::arg_as<__nv_bfloat16 *>(a, 10), h100_emul::arg_as<float *>(a, 11),
            h100_emul::arg_as<int>(a, 12), h100_emul::arg_as<int>(a, 13),
            h100_emul::arg_as<int>(a, 14), h100_emul::arg_as<int>(a, 15));
    });
}

void h100_emul_qkv_rope_dw_tree(dim3 g, dim3 b, void **a, size_t) {
    h100_emul::run_grid_mt(g, b, [&]() {
        h100_emul::k_h100_qkv_rope_dw_tree_step(
            h100_emul::arg_as<const float *>(a, 0), h100_emul::arg_as<float *>(a, 1),
            h100_emul::arg_as<__nv_bfloat16 *>(a, 2), h100_emul::arg_as<int64_t>(a, 3),
            h100_emul::arg_as<int>(a, 4));
    });
}

void h100_emul_swiglu_fwd_0_bias(dim3 g, dim3 b, void **a, size_t) {
    h100_emul::run_grid_seq(g, b, [&]() {
        h100_emul::k_h100_fused_swiglu_fwd_bf16<0, true>(
            h100_emul::arg_as<const __nv_bfloat16 *>(a, 0), h100_emul::arg_as<const __nv_bfloat16 *>(a, 1),
            h100_emul::arg_as<__nv_bfloat16 *>(a, 2), h100_emul::arg_as<int>(a, 3), h100_emul::arg_as<int>(a, 4));
    });
}

void h100_emul_swiglu_bwd_0_nobias(dim3 g, dim3 b, void **a, size_t) {
    h100_emul::run_grid_seq(g, b, [&]() {
        h100_emul::k_h100_fused_swiglu_bwd_nobias_bf16<0>(
            h100_emul::arg_as<const __nv_bfloat16 *>(a, 0), h100_emul::arg_as<const __nv_bfloat16 *>(a, 1),
            h100_emul::arg_as<__nv_bfloat16 *>(a, 2), h100_emul::arg_as<int>(a, 3), h100_emul::arg_as<int>(a, 4));
    });
}

void h100_emul_swiglu_bwd_0_bias_s1(dim3 g, dim3 b, void **a, size_t) {
    h100_emul::run_grid_seq(g, b, [&]() {
        h100_emul::k_h100_fused_swiglu_bwd_bias_s1_bf16<0>(
            h100_emul::arg_as<const __nv_bfloat16 *>(a, 0), h100_emul::arg_as<const __nv_bfloat16 *>(a, 1),
            h100_emul::arg_as<const __nv_bfloat16 *>(a, 2), h100_emul::arg_as<__nv_bfloat16 *>(a, 3),
            h100_emul::arg_as<float *>(a, 4), h100_emul::arg_as<int>(a, 5),
            h100_emul::arg_as<int>(a, 6), h100_emul::arg_as<int>(a, 7));
    });
}

void h100_emul_swiglu_dbias_s2(dim3 g, dim3 b, void **a, size_t) {
    h100_emul::run_grid_seq(g, b, [&]() {
        h100_emul::k_h100_fused_swiglu_dbias_s2_bf16(
            h100_emul::arg_as<const float *>(a, 0), h100_emul::arg_as<__nv_bfloat16 *>(a, 1),
            h100_emul::arg_as<int64_t>(a, 2), h100_emul::arg_as<int>(a, 3));
    });
}

void h100_emul_act_fwd_bwd(int act, float g, float u, float dy, float *dg_out, float *du_out) {
    float dg = 0.0f, du = 0.0f;
    h100_emul::h100_act_fwd_bwd(act, g, u, dy, dg, du);
    *dg_out = dg;
    *du_out = du;
}

float h100_emul_act_fwd_prod(int act, float g, float u) {
    return h100_emul::h100_act_fwd_prod(act, g, u);
}

void h100_emul_swizzle_tile(int64_t linear, int num_m, int num_n, int *bm, int *bn) {
    int obm = 0, obn = 0;
    h100_emul::h100_swizzle_tile(linear, num_m, num_n, obm, obn);
    *bm = obm;
    *bn = obn;
}

int h100_emul_wgmma_producer_needs_wait(int *issued, int stages) {
    return h100_emul::h100_wgmma_producer_needs_wait(*issued, stages) ? 1 : 0;
}

void h100_emul_qkv_rope_fwd_256_qkn_save(dim3 g, dim3 b, void **a, size_t) {
    h100_emul::run_grid_mt(g, b, [&]() {
        h100_emul::k_h100_fused_qkv_rope_fwd_bf16<256, true, true>(
            h100_emul::arg_as<const __nv_bfloat16 *>(a, 0), h100_emul::arg_as<const float *>(a, 1),
            h100_emul::arg_as<const float *>(a, 2), h100_emul::arg_as<const __nv_bfloat16 *>(a, 3),
            h100_emul::arg_as<const __nv_bfloat16 *>(a, 4), h100_emul::arg_as<__nv_bfloat16 *>(a, 5),
            h100_emul::arg_as<__nv_bfloat16 *>(a, 6), h100_emul::arg_as<__nv_bfloat16 *>(a, 7),
            h100_emul::arg_as<float *>(a, 8), h100_emul::arg_as<float *>(a, 9),
            h100_emul::arg_as<int>(a, 10), h100_emul::arg_as<int>(a, 11), h100_emul::arg_as<int>(a, 12));
    });
}

void h100_emul_qkv_rope_bwd_256_qkn(dim3 g, dim3 b, void **a, size_t) {
    h100_emul::run_grid_mt(g, b, [&]() {
        h100_emul::k_h100_fused_qkv_rope_bwd_bf16<256, true>(
            h100_emul::arg_as<const __nv_bfloat16 *>(a, 0), h100_emul::arg_as<const float *>(a, 1),
            h100_emul::arg_as<const float *>(a, 2), h100_emul::arg_as<const __nv_bfloat16 *>(a, 3),
            h100_emul::arg_as<const __nv_bfloat16 *>(a, 4), h100_emul::arg_as<const float *>(a, 5),
            h100_emul::arg_as<const float *>(a, 6), h100_emul::arg_as<const __nv_bfloat16 *>(a, 7),
            h100_emul::arg_as<const __nv_bfloat16 *>(a, 8), h100_emul::arg_as<const __nv_bfloat16 *>(a, 9),
            h100_emul::arg_as<__nv_bfloat16 *>(a, 10), h100_emul::arg_as<float *>(a, 11),
            h100_emul::arg_as<int>(a, 12), h100_emul::arg_as<int>(a, 13),
            h100_emul::arg_as<int>(a, 14), h100_emul::arg_as<int>(a, 15));
    });
}

} /* extern "C" */
