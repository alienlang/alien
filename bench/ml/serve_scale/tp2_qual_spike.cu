// Throwaway Empirical Multi-GPU Collective Publication & Ordering Spike
// Targets: 2x NVIDIA PG509-210 (PHB, P2P=1, nativeAtomic=0, CUDA 12.8.93)
// Settles design review findings R2-01, R1-08, R2-S07.
// Strictly throwaway in /tmp/; never touches repo files.

#include <cuda.h>
#include <cuda_bf16.h>
#include <cuda_runtime.h>

#include <algorithm>
#include <chrono>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <thread>
#include <vector>

static constexpr int TP = 2;
static constexpr int H = 5120;
static constexpr int MAX_FUSED_ROWS = 64;
static constexpr int MAX_ROWS = 256;
static constexpr int DEFAULT_LAYERS = 64;
static constexpr int DEFAULT_REPLAYS = 100;
static constexpr int BENCH_WARMUP = 20;
static constexpr int BENCH_SAMPLES = 100;
static constexpr float RMS_EPS = 1e-6f;
static constexpr uint64_t TIMEOUT_NS = 5000000000ULL; // 5s

#define CUDA_CHECK(expr)                                                      \
    do {                                                                      \
        cudaError_t _e = (expr);                                              \
        if (_e != cudaSuccess) {                                              \
            fprintf(stderr, "CUDA error %s:%d: %s (%d)\n", __FILE__,          \
                    __LINE__, cudaGetErrorString(_e), (int)_e);               \
            exit(1);                                                          \
        }                                                                     \
    } while (0)

struct alignas(64) PaddedU32 {
    uint32_t v;
    uint8_t pad[60];
};

// ============================================================================
// Deterministic Hash & Exact IEEE FP32 -> BF16 RN Utilities (Host & Device)
// ============================================================================

__host__ __device__ static inline uint32_t mix32(uint32_t x) {
    x ^= x >> 16;
    x *= 0x7feb352du;
    x ^= x >> 15;
    x *= 0x846ca68bu;
    x ^= x >> 16;
    return x;
}

__host__ __device__ static inline uint16_t gen_bf16_bits(
    uint32_t replay_id, uint32_t layer, uint32_t site,
    uint32_t rank, uint32_t row, uint32_t col
) {
    uint32_t h = mix32(
        replay_id * 0x9e3779b1u ^
        layer * 0x85ebca77u ^
        site * 0xc2b2ae3du ^
        rank * 0x27d4eb2fu ^
        row * 0x165667b1u ^
        col * 0xd3a2646cu
    );
    // Construct well-conditioned finite non-zero BF16 in +/- [0.0625, 0.5)
    // Sign bit from bit 31, exponent in {123, 124, 125} (2^-4 .. 2^-2), 7-bit mantissa.
    uint16_t sign = (uint16_t)((h >> 31) << 15);
    uint16_t exp  = (uint16_t)((123u + ((h >> 8) % 3u)) << 7);
    uint16_t mant = (uint16_t)(h & 0x7fu);
    return (uint16_t)(sign | exp | mant);
}

__host__ __device__ static inline uint16_t gen_init_hidden_bits(uint32_t row, uint32_t col) {
    uint32_t h = mix32(0x51a3f291u ^ (row * 0x1b873593u) ^ (col * 0x85ebca6bu));
    uint16_t sign = (uint16_t)((h >> 31) << 15);
    uint16_t exp  = (uint16_t)((124u + ((h >> 8) % 3u)) << 7);
    uint16_t mant = (uint16_t)(h & 0x7fu);
    return (uint16_t)(sign | exp | mant);
}

__host__ __device__ static inline uint16_t gen_weight_bits(uint32_t col) {
    uint32_t h = mix32(0x3c6ef372u ^ (col * 0x9e3779b9u));
    // Positive weights in [0.5, 2.0)
    uint16_t exp  = (uint16_t)((126u + ((h >> 8) & 1u)) << 7);
    uint16_t mant = (uint16_t)(h & 0x7fu);
    return (uint16_t)(exp | mant);
}

static inline float bf16_bits_to_f32(uint16_t b) {
    uint32_t u = ((uint32_t)b) << 16;
    float f;
    memcpy(&f, &u, sizeof(f));
    return f;
}

static inline uint16_t f32_to_bf16_rn(float f) {
    uint32_t u;
    memcpy(&u, &f, sizeof(u));
    if ((u & 0x7f800000u) == 0x7f800000u) {
        if (u & 0x007fffffu) return (uint16_t)((u >> 16) | 0x0040u);
        return (uint16_t)(u >> 16);
    }
    uint32_t lsb = (u >> 16) & 1u;
    u += 0x7fffu + lsb;
    return (uint16_t)(u >> 16);
}

static inline bool bf16_is_nan_or_inf(uint16_t b) {
    return (b & 0x7f80u) == 0x7f80u;
}

// ============================================================================
// Device Inline PTX Memory-Ordering Helpers (NO __ldg / ld.global.nc!)
// ============================================================================

__device__ __forceinline__ uint64_t dev_globaltimer_ns() {
    uint64_t t;
    asm volatile("mov.u64 %0, %%globaltimer;" : "=l"(t));
    return t;
}

__device__ __forceinline__ void st_release_sys_u32(uint32_t* ptr, uint32_t val) {
    asm volatile("st.release.sys.global.u32 [%0], %1;" :: "l"(ptr), "r"(val) : "memory");
}

__device__ __forceinline__ uint32_t ld_acquire_sys_u32(const uint32_t* ptr) {
    uint32_t val;
    asm volatile("ld.acquire.sys.global.u32 %0, [%1];" : "=r"(val) : "l"(ptr) : "memory");
    return val;
}

__device__ __forceinline__ uint32_t ld_relaxed_sys_u32(const uint32_t* ptr) {
    uint32_t val;
    asm volatile("ld.relaxed.sys.global.u32 %0, [%1];" : "=r"(val) : "l"(ptr) : "memory");
    return val;
}

__device__ __forceinline__ uint4 ld_global_u4_no_nc(const uint4* ptr) {
    uint4 v;
    asm volatile("ld.global.v4.u32 {%0, %1, %2, %3}, [%4];"
                 : "=r"(v.x), "=r"(v.y), "=r"(v.z), "=r"(v.w)
                 : "l"(ptr)
                 : "memory");
    return v;
}

__device__ __forceinline__ void st_global_u4(uint4* ptr, uint4 v) {
    asm volatile("st.global.v4.u32 [%0], {%1, %2, %3, %4};"
                 :: "l"(ptr), "r"(v.x), "r"(v.y), "r"(v.z), "r"(v.w)
                 : "memory");
}

__device__ __forceinline__ float warp_reduce_sum(float v) {
    #pragma unroll
    for (int offset = 16; offset > 0; offset >>= 1) {
        v += __shfl_down_sync(0xffffffffu, v, offset);
    }
    return v;
}

// ============================================================================
// Device Kernels: Payload Generation + Randomized Alternating-Rank Jitter
// ============================================================================

__global__ void k_inc_u32(uint32_t* ptr) {
    if (blockIdx.x == 0 && threadIdx.x == 0) {
        *ptr = (*ptr) + 1u;
    }
}

__global__ void k_gen_payload_and_jitter(
    __nv_bfloat16* __restrict__ out_buf,
    const uint32_t* __restrict__ d_replay_id,
    uint32_t layer,
    uint32_t site,
    uint32_t rank,
    int row_offset,
    int row_count,
    int max_jitter_us,
    uint32_t* __restrict__ d_sig_ep_opt // optional: increment if non-null
) {
    uint32_t replay_id = *d_replay_id;
    // Alternating rank randomized GPU spin delay (0..max_jitter_us) in CTA 0 before work
    if (max_jitter_us > 0 && blockIdx.x == 0 && threadIdx.x == 0) {
        if (((replay_id + layer + site) & 1u) == rank) {
            uint32_t jh = mix32(replay_id * 0x45d9f3bu ^ layer * 0x119de1f3u ^ site * 0x27d4eb2du ^ rank);
            uint64_t delay_ns = (uint64_t)(jh % (uint32_t)(max_jitter_us + 1)) * 1000ULL;
            if (delay_ns > 0) {
                uint64_t t0 = dev_globaltimer_ns();
                while ((dev_globaltimer_ns() - t0) < delay_ns) {
                    // spin
                }
            }
        }
    }
    int local_r = blockIdx.x;
    if (local_r >= row_count) return;
    int row = row_offset + local_r;
    uint16_t* dst = reinterpret_cast<uint16_t*>(out_buf + (size_t)row * H);
    for (int c = threadIdx.x; c < H; c += blockDim.x) {
        dst[c] = gen_bf16_bits(replay_id, layer, site, rank, (uint32_t)row, (uint32_t)c);
    }
    if (d_sig_ep_opt != nullptr && blockIdx.x == 0 && threadIdx.x == 0) {
        *d_sig_ep_opt = (*d_sig_ep_opt) + 1u;
    }
}

// ============================================================================
// Kernel 1: Fused AllReduce + ResidualAdd + RMSNorm (P2PFused & HostFused)
// Supports receiver-HBM flags OR mapped-host flags via identical PTX protocol!
// ============================================================================

__global__ void k_fused_ar_add_rmsnorm(
    __nv_bfloat16* __restrict__ norm_out,
    __nv_bfloat16* __restrict__ hidden,
    const __nv_bfloat16* __restrict__ local_in,
    const __nv_bfloat16* __restrict__ weight,
    __nv_bfloat16* my_stage,     // [2][MAX_FUSED_ROWS][H] (slot for peer's payload written here)
    __nv_bfloat16* peer_stage,   // [2][MAX_FUSED_ROWS][H] (slot on peer where we write our payload)
    PaddedU32* my_flags,         // [2][MAX_FUSED_ROWS] (we poll here)
    PaddedU32* peer_flags,       // [2][MAX_FUSED_ROWS] (we st.release.sys here)
    uint32_t* __restrict__ d_epoch, // [MAX_FUSED_ROWS]
    uint32_t* h_abort,
    int num_rows,
    int rank,
    float eps,
    uint64_t timeout_ns
) {
    int t = blockIdx.x;
    if (t >= num_rows) return;

    __shared__ uint32_t sm_ep;
    __shared__ uint32_t sm_abort;
    __shared__ float sm_red[8];

    if (threadIdx.x == 0) {
        uint32_t ep = d_epoch[t] + 1u;
        d_epoch[t] = ep;
        sm_ep = ep;
    }
    __syncthreads();

    uint32_t ep = sm_ep;
    uint32_t buf = ep & 1u;
    int vecs = H >> 3; // 640 uint4s per row

    // 1. Write local_in[t] to peer's staging slice peer_stage[buf][t]
    const uint4* src_u4 = reinterpret_cast<const uint4*>(local_in + (size_t)t * H);
    uint4* dst_peer_u4 = reinterpret_cast<uint4*>(peer_stage + ((size_t)buf * MAX_FUSED_ROWS + t) * H);
    for (int i = threadIdx.x; i < vecs; i += blockDim.x) {
        st_global_u4(dst_peer_u4 + i, src_u4[i]);
    }

    // 2. CTA barrier -> Thread 0 release store to peer flag -> acquire load from own flag
    __syncthreads();

    if (threadIdx.x == 0) {
        st_release_sys_u32(&peer_flags[buf * MAX_FUSED_ROWS + t].v, ep);

        uint32_t abort_local = 0u;
        uint64_t t0 = dev_globaltimer_ns();
        uint32_t iter = 0u;
        const uint32_t* poll_ptr = &my_flags[buf * MAX_FUSED_ROWS + t].v;
        for (;;) {
            uint32_t obs = ld_acquire_sys_u32(poll_ptr);
            if ((int32_t)(obs - ep) >= 0) break;
            if ((++iter & 255u) == 0u) {
                if (ld_relaxed_sys_u32(h_abort) != 0u || (dev_globaltimer_ns() - t0) > timeout_ns) {
                    st_release_sys_u32(h_abort, 2u);
                    abort_local = 1u;
                    break;
                }
            }
        }
        sm_abort = abort_local;
    }
    __syncthreads();

    if (sm_abort != 0u) return;

    // 3. Canonical ascending rank-order reduction (k=0 then k=1) using NON-nc loads!
    const uint4* p0_u4 = (rank == 0)
        ? src_u4
        : reinterpret_cast<const uint4*>(my_stage + ((size_t)buf * MAX_FUSED_ROWS + t) * H);
    const uint4* p1_u4 = (rank == 1)
        ? src_u4
        : reinterpret_cast<const uint4*>(my_stage + ((size_t)buf * MAX_FUSED_ROWS + t) * H);

    uint4* h_u4 = reinterpret_cast<uint4*>(hidden + (size_t)t * H);
    const uint4* w_u4 = reinterpret_cast<const uint4*>(weight);
    uint4* y_u4 = reinterpret_cast<uint4*>(norm_out + (size_t)t * H);

    float sum_sq = 0.0f;
    for (int i = threadIdx.x; i < vecs; i += blockDim.x) {
        uint4 v0 = (rank == 0) ? p0_u4[i] : ld_global_u4_no_nc(p0_u4 + i);
        uint4 v1 = (rank == 1) ? p1_u4[i] : ld_global_u4_no_nc(p1_u4 + i);
        uint4 hv = h_u4[i];
        uint4 sv;

        const __nv_bfloat162* b0 = reinterpret_cast<const __nv_bfloat162*>(&v0);
        const __nv_bfloat162* b1 = reinterpret_cast<const __nv_bfloat162*>(&v1);
        const __nv_bfloat162* bh = reinterpret_cast<const __nv_bfloat162*>(&hv);
        __nv_bfloat162* bs = reinterpret_cast<__nv_bfloat162*>(&sv);

        #pragma unroll
        for (int j = 0; j < 4; ++j) {
            float2 f0 = __bfloat1622float2(b0[j]);
            float2 f1 = __bfloat1622float2(b1[j]);
            float2 fh = __bfloat1622float2(bh[j]);
            float accx = __fadd_rn(f0.x, f1.x);
            float accy = __fadd_rn(f0.y, f1.y);
            float sx = __fadd_rn(fh.x, accx);
            float sy = __fadd_rn(fh.y, accy);
            __nv_bfloat162 hnew = __floats2bfloat162_rn(sx, sy);
            bs[j] = hnew;
            float2 hnew_f = __bfloat1622float2(hnew);
            sum_sq = __fadd_rn(sum_sq, __fmul_rn(hnew_f.x, hnew_f.x));
            sum_sq = __fadd_rn(sum_sq, __fmul_rn(hnew_f.y, hnew_f.y));
        }
        h_u4[i] = sv;
    }

    sum_sq = warp_reduce_sum(sum_sq);
    int lane = threadIdx.x & 31;
    int warp = threadIdx.x >> 5;
    if (lane == 0) sm_red[warp] = sum_sq;
    __syncthreads();
    if (warp == 0) {
        float v = (lane < 8) ? sm_red[lane] : 0.0f;
        v = warp_reduce_sum(v);
        if (lane == 0) {
            sm_red[0] = __fdiv_rn(1.0f, __fsqrt_rn(__fadd_rn(__fdiv_rn(v, (float)H), eps)));
        }
    }
    __syncthreads();
    float inv_rms = sm_red[0];

    for (int i = threadIdx.x; i < vecs; i += blockDim.x) {
        uint4 sv = h_u4[i];
        uint4 wv = w_u4[i];
        uint4 yv;
        const __nv_bfloat162* sp = reinterpret_cast<const __nv_bfloat162*>(&sv);
        const __nv_bfloat162* wp = reinterpret_cast<const __nv_bfloat162*>(&wv);
        __nv_bfloat162* yp = reinterpret_cast<__nv_bfloat162*>(&yv);
        #pragma unroll
        for (int j = 0; j < 4; ++j) {
            float2 sf = __bfloat1622float2(sp[j]);
            float2 wf = __bfloat1622float2(wp[j]);
            float ox = __fmul_rn(__fmul_rn(sf.x, inv_rms), wf.x);
            float oy = __fmul_rn(__fmul_rn(sf.y, inv_rms), wf.y);
            yp[j] = __floats2bfloat162_rn(ox, oy);
        }
        y_u4[i] = yv;
    }
}

// ============================================================================
// Kernels 2 & 3: PeerDMA Wait Flag + Multi-Rank ResidualAdd + RMSNorm
// ============================================================================

__global__ void k_wait_dma_flag(
    const PaddedU32* my_flag,
    uint32_t* __restrict__ d_wait_ep,
    uint32_t* h_abort,
    uint32_t* __restrict__ d_local_abort,
    uint64_t timeout_ns
) {
    if (blockIdx.x != 0 || threadIdx.x != 0) return;
    uint32_t ep = (*d_wait_ep) + 1u;
    *d_wait_ep = ep;
    uint64_t t0 = dev_globaltimer_ns();
    uint32_t iter = 0u;
    for (;;) {
        uint32_t obs = ld_acquire_sys_u32(&my_flag->v);
        if ((int32_t)(obs - ep) >= 0) break;
        if ((++iter & 255u) == 0u) {
            if (ld_relaxed_sys_u32(h_abort) != 0u || (dev_globaltimer_ns() - t0) > timeout_ns) {
                st_release_sys_u32(h_abort, 2u);
                *d_local_abort = 1u;
                break;
            }
        }
    }
}

__global__ void k_add_multi_rmsnorm(
    __nv_bfloat16* __restrict__ norm_out,
    __nv_bfloat16* __restrict__ hidden,
    const __nv_bfloat16* __restrict__ local_proj,
    __nv_bfloat16* peer_recv, // non-const non-restrict + ld_global_u4_no_nc
    const __nv_bfloat16* __restrict__ weight,
    int row_offset,
    int row_count,
    int rank,
    float eps,
    const uint32_t* __restrict__ d_local_abort
) {
    int local_t = blockIdx.x;
    if (local_t >= row_count) return;
    __shared__ uint32_t sm_abort;
    __shared__ float sm_red[8];

    if (threadIdx.x == 0) {
        sm_abort = *d_local_abort;
    }
    __syncthreads();
    if (sm_abort != 0u) return;

    int t = row_offset + local_t;
    int vecs = H >> 3;

    const uint4* local_u4 = reinterpret_cast<const uint4*>(local_proj + (size_t)t * H);
    const uint4* recv_u4  = reinterpret_cast<const uint4*>(peer_recv + (size_t)t * H);
    uint4* h_u4           = reinterpret_cast<uint4*>(hidden + (size_t)t * H);
    const uint4* w_u4     = reinterpret_cast<const uint4*>(weight);
    uint4* y_u4           = reinterpret_cast<uint4*>(norm_out + (size_t)t * H);

    float sum_sq = 0.0f;
    for (int i = threadIdx.x; i < vecs; i += blockDim.x) {
        uint4 v_loc = local_u4[i];
        uint4 v_rem = ld_global_u4_no_nc(recv_u4 + i);
        uint4 v0 = (rank == 0) ? v_loc : v_rem;
        uint4 v1 = (rank == 1) ? v_loc : v_rem;
        uint4 hv = h_u4[i];
        uint4 sv;

        const __nv_bfloat162* b0 = reinterpret_cast<const __nv_bfloat162*>(&v0);
        const __nv_bfloat162* b1 = reinterpret_cast<const __nv_bfloat162*>(&v1);
        const __nv_bfloat162* bh = reinterpret_cast<const __nv_bfloat162*>(&hv);
        __nv_bfloat162* bs = reinterpret_cast<__nv_bfloat162*>(&sv);

        #pragma unroll
        for (int j = 0; j < 4; ++j) {
            float2 f0 = __bfloat1622float2(b0[j]);
            float2 f1 = __bfloat1622float2(b1[j]);
            float2 fh = __bfloat1622float2(bh[j]);
            float accx = __fadd_rn(f0.x, f1.x);
            float accy = __fadd_rn(f0.y, f1.y);
            float sx = __fadd_rn(fh.x, accx);
            float sy = __fadd_rn(fh.y, accy);
            __nv_bfloat162 hnew = __floats2bfloat162_rn(sx, sy);
            bs[j] = hnew;
            float2 hnew_f = __bfloat1622float2(hnew);
            sum_sq = __fadd_rn(sum_sq, __fmul_rn(hnew_f.x, hnew_f.x));
            sum_sq = __fadd_rn(sum_sq, __fmul_rn(hnew_f.y, hnew_f.y));
        }
        h_u4[i] = sv;
    }

    sum_sq = warp_reduce_sum(sum_sq);
    int lane = threadIdx.x & 31;
    int warp = threadIdx.x >> 5;
    if (lane == 0) sm_red[warp] = sum_sq;
    __syncthreads();
    if (warp == 0) {
        float v = (lane < 8) ? sm_red[lane] : 0.0f;
        v = warp_reduce_sum(v);
        if (lane == 0) {
            sm_red[0] = __fdiv_rn(1.0f, __fsqrt_rn(__fadd_rn(__fdiv_rn(v, (float)H), eps)));
        }
    }
    __syncthreads();
    float inv_rms = sm_red[0];

    for (int i = threadIdx.x; i < vecs; i += blockDim.x) {
        uint4 sv = h_u4[i];
        uint4 wv = w_u4[i];
        uint4 yv;
        const __nv_bfloat162* sp = reinterpret_cast<const __nv_bfloat162*>(&sv);
        const __nv_bfloat162* wp = reinterpret_cast<const __nv_bfloat162*>(&wv);
        __nv_bfloat162* yp = reinterpret_cast<__nv_bfloat162*>(&yv);
        #pragma unroll
        for (int j = 0; j < 4; ++j) {
            float2 sf = __bfloat1622float2(sp[j]);
            float2 wf = __bfloat1622float2(wp[j]);
            float ox = __fmul_rn(__fmul_rn(sf.x, inv_rms), wf.x);
            float oy = __fmul_rn(__fmul_rn(sf.y, inv_rms), wf.y);
            yp[j] = __floats2bfloat162_rn(ox, oy);
        }
        y_u4[i] = yv;
    }
}

// ============================================================================
// Independent Host FP32 -> BF16 Reference Oracle (Multi-Threaded)
// Matches exact canonical rank order + GPU warp-tree reduction order!
// ============================================================================

static void compute_host_oracle(
    int B, int num_layers, int num_replays, int sites_per_layer,
    const std::vector<uint16_t>& init_hidden,
    const std::vector<uint16_t>& weight_bf16,
    std::vector<uint16_t>& out_hidden,
    std::vector<uint16_t>& out_norm
) {
    out_hidden = init_hidden;
    out_norm.resize((size_t)B * H);

    int num_threads = std::min(B, 32);
    if (num_threads < 1) num_threads = 1;

    auto worker = [&](int tid) {
        float w_f[H];
        for (int c = 0; c < H; ++c) w_f[c] = bf16_bits_to_f32(weight_bf16[c]);

        // Per-thread working buffer for one row
        uint16_t row_h[H];
        for (int row = tid; row < B; row += num_threads) {
            memcpy(row_h, &out_hidden[(size_t)row * H], H * sizeof(uint16_t));

            for (int rep = 1; rep <= num_replays; ++rep) {
                for (int L = 0; L < num_layers; ++L) {
                    for (int site = 0; site < sites_per_layer; ++site) {
                        bool is_final = (rep == num_replays && L == num_layers - 1 && site == sites_per_layer - 1);
                        if (!is_final) {
                            // Only hidden propagates between layers; exact elementwise RN!
                            for (int c = 0; c < H; ++c) {
                                float p0 = bf16_bits_to_f32(gen_bf16_bits(rep, L, site, 0, row, c));
                                float p1 = bf16_bits_to_f32(gen_bf16_bits(rep, L, site, 1, row, c));
                                float fh = bf16_bits_to_f32(row_h[c]);
                                float acc = p0 + p1;
                                row_h[c] = f32_to_bf16_rn(fh + acc);
                            }
                        } else {
                            // Final step: also compute exact GPU warp-tree sum_sq & RMSNorm!
                            float lane_sum[256];
                            for (int t = 0; t < 256; ++t) lane_sum[t] = 0.0f;
                            int vecs = H >> 3;
                            for (int i = 0; i < vecs; ++i) {
                                int t = i & 255;
                                for (int k = 0; k < 8; ++k) {
                                    int c = i * 8 + k;
                                    float p0 = bf16_bits_to_f32(gen_bf16_bits(rep, L, site, 0, row, c));
                                    float p1 = bf16_bits_to_f32(gen_bf16_bits(rep, L, site, 1, row, c));
                                    float fh = bf16_bits_to_f32(row_h[c]);
                                    uint16_t hnew = f32_to_bf16_rn(fh + (p0 + p1));
                                    row_h[c] = hnew;
                                    float hf = bf16_bits_to_f32(hnew);
                                    lane_sum[t] += hf * hf;
                                }
                            }
                            float warp_sum[8];
                            for (int w = 0; w < 8; ++w) {
                                float s[32];
                                for (int l = 0; l < 32; ++l) s[l] = lane_sum[w * 32 + l];
                                for (int off = 16; off > 0; off >>= 1) {
                                    for (int l = 0; l < 32 - off; ++l) s[l] += s[l + off];
                                }
                                warp_sum[w] = s[0];
                            }
                            float s[32];
                            for (int l = 0; l < 32; ++l) s[l] = (l < 8) ? warp_sum[l] : 0.0f;
                            for (int off = 16; off > 0; off >>= 1) {
                                for (int l = 0; l < 32 - off; ++l) s[l] += s[l + off];
                            }
                            float inv_rms = 1.0f / sqrtf(s[0] / (float)H + RMS_EPS);
                            uint16_t* dst_norm = &out_norm[(size_t)row * H];
                            for (int c = 0; c < H; ++c) {
                                float sf = bf16_bits_to_f32(row_h[c]);
                                dst_norm[c] = f32_to_bf16_rn((sf * inv_rms) * w_f[c]);
                            }
                        }
                    }
                }
            }
            memcpy(&out_hidden[(size_t)row * H], row_h, H * sizeof(uint16_t));
        }
    };

    std::vector<std::thread> threads;
    for (int t = 0; t < num_threads; ++t) threads.emplace_back(worker, t);
    for (auto& th : threads) th.join();
}

struct VerifyResult {
    size_t r0_hidden_diff = 0;
    size_t r1_hidden_diff = 0;
    size_t r0_norm_diff = 0;
    size_t r1_norm_diff = 0;
    size_t r0_r1_diff = 0;
    size_t nan_inf_count = 0;
    uint32_t abort_val = 0;
};

static VerifyResult compare_outputs(
    int B,
    const std::vector<uint16_t>& ref_h,
    const std::vector<uint16_t>& ref_n,
    const std::vector<uint16_t>& r0_h,
    const std::vector<uint16_t>& r1_h,
    const std::vector<uint16_t>& r0_n,
    const std::vector<uint16_t>& r1_n,
    uint32_t abort_val
) {
    VerifyResult res;
    res.abort_val = abort_val;
    size_t N = (size_t)B * H;
    for (size_t i = 0; i < N; ++i) {
        if (r0_h[i] != ref_h[i]) res.r0_hidden_diff++;
        if (r1_h[i] != ref_h[i]) res.r1_hidden_diff++;
        if (r0_n[i] != ref_n[i]) res.r0_norm_diff++;
        if (r1_n[i] != ref_n[i]) res.r1_norm_diff++;
        if (r0_h[i] != r1_h[i] || r0_n[i] != r1_n[i]) res.r0_r1_diff++;
        if (bf16_is_nan_or_inf(r0_h[i]) || bf16_is_nan_or_inf(r1_h[i]) ||
            bf16_is_nan_or_inf(r0_n[i]) || bf16_is_nan_or_inf(r1_n[i])) {
            res.nan_inf_count++;
        }
    }
    return res;
}

static double median_of(std::vector<double>& v) {
    std::sort(v.begin(), v.end());
    size_t n = v.size();
    return (n & 1) ? v[n / 2] : 0.5 * (v[n / 2 - 1] + v[n / 2]);
}

// ============================================================================
// Shared Multi-GPU State
// ============================================================================

struct SpikeCtx {
    cudaStream_t compute[TP];
    cudaStream_t comm[TP];

    // Events per rank for mb=2 and single-batch PeerDMA
    cudaEvent_t ev_oa_ready[TP], ev_ob_ready[TP], ev_da_ready[TP], ev_db_ready[TP];
    cudaEvent_t ev_src_done_oa[TP], ev_src_done_ob[TP], ev_src_done_da[TP], ev_src_done_db[TP];
    cudaEvent_t ev_single_ready[TP], ev_single_src_done[TP];
    cudaEvent_t ev_comm_join[TP];

    // Per-rank HBM buffers
    __nv_bfloat16* d_hidden[TP];
    __nv_bfloat16* d_norm[TP];
    __nv_bfloat16* d_weight[TP];
    __nv_bfloat16* d_proj_o[TP];
    __nv_bfloat16* d_proj_d[TP];
    __nv_bfloat16* d_dma_recv_o[TP];
    __nv_bfloat16* d_dma_recv_d[TP];
    __nv_bfloat16* d_dma_recv_single[TP]; // [2 * MAX_ROWS * H]
    __nv_bfloat16* d_p2p_stage[TP];       // [2 * MAX_FUSED_ROWS * H]

    PaddedU32* d_hbm_fused_flags[TP];     // [2 * MAX_FUSED_ROWS]
    PaddedU32* d_hbm_dma_flags[TP];       // [4] (0=OA, 1=OB, 2=DA, 3=DB)
    PaddedU32* d_hbm_single_flags[TP];    // [2] (double-buffered)

    uint32_t* d_epoch[TP];                // [MAX_FUSED_ROWS]
    uint32_t* d_sig_ep[TP];               // [6] (0..3=mb2, 4..5=single buf0/buf1)
    uint32_t* d_wait_ep[TP];              // [6]
    uint32_t* d_replay_id[TP];            // [1]
    uint32_t* d_local_abort[TP];          // [1] local HBM mirror of h_abort (avoids B*PCIe reads!)

    // Mapped portable host memory
    __nv_bfloat16* h_stage_host[TP];      // [2 * MAX_FUSED_ROWS * H]
    __nv_bfloat16* h_stage_dev[TP][TP];   // [owner][accessing_rank]
    PaddedU32* h_fused_flags_host[TP];    // [2 * MAX_FUSED_ROWS]
    PaddedU32* h_fused_flags_dev[TP][TP]; // [owner][accessing_rank]
    PaddedU32* h_dma_flag_host;           // [4] for Method 2 probe
    PaddedU32* h_dma_flag_dev[TP];
    uint32_t* h_abort_host;
    uint32_t* h_abort_dev[TP];

    std::vector<uint16_t> init_hidden_max;
    std::vector<uint16_t> weight_bf16;
};

static void ctx_init(SpikeCtx& c) {
    memset(&c, 0, sizeof(c));
    c.init_hidden_max.resize((size_t)MAX_ROWS * H);
    for (int r = 0; r < MAX_ROWS; ++r) {
        for (int col = 0; col < H; ++col) {
            c.init_hidden_max[(size_t)r * H + col] = gen_init_hidden_bits(r, col);
        }
    }
    c.weight_bf16.resize(H);
    for (int col = 0; col < H; ++col) {
        c.weight_bf16[col] = gen_weight_bits(col);
    }

    CUDA_CHECK(cudaHostAlloc(&c.h_abort_host, 64, cudaHostAllocMapped | cudaHostAllocPortable));
    *c.h_abort_host = 0u;
    CUDA_CHECK(cudaHostAlloc(&c.h_dma_flag_host, 4 * sizeof(PaddedU32), cudaHostAllocMapped | cudaHostAllocPortable));
    memset(c.h_dma_flag_host, 0, 4 * sizeof(PaddedU32));

    for (int r = 0; r < TP; ++r) {
        CUDA_CHECK(cudaHostAlloc(&c.h_stage_host[r], (size_t)2 * MAX_FUSED_ROWS * H * sizeof(__nv_bfloat16),
                                 cudaHostAllocMapped | cudaHostAllocPortable));
        CUDA_CHECK(cudaHostAlloc(&c.h_fused_flags_host[r], 2 * MAX_FUSED_ROWS * sizeof(PaddedU32),
                                 cudaHostAllocMapped | cudaHostAllocPortable));
        memset(c.h_fused_flags_host[r], 0, 2 * MAX_FUSED_ROWS * sizeof(PaddedU32));
    }

    for (int r = 0; r < TP; ++r) {
        CUDA_CHECK(cudaSetDevice(r));
        int least_prio = 0, greatest_prio = 0;
        CUDA_CHECK(cudaDeviceGetStreamPriorityRange(&least_prio, &greatest_prio));
        CUDA_CHECK(cudaStreamCreateWithFlags(&c.compute[r], cudaStreamNonBlocking));
        CUDA_CHECK(cudaStreamCreateWithPriority(&c.comm[r], cudaStreamNonBlocking, greatest_prio));

        CUDA_CHECK(cudaEventCreateWithFlags(&c.ev_oa_ready[r], cudaEventDisableTiming));
        CUDA_CHECK(cudaEventCreateWithFlags(&c.ev_ob_ready[r], cudaEventDisableTiming));
        CUDA_CHECK(cudaEventCreateWithFlags(&c.ev_da_ready[r], cudaEventDisableTiming));
        CUDA_CHECK(cudaEventCreateWithFlags(&c.ev_db_ready[r], cudaEventDisableTiming));
        CUDA_CHECK(cudaEventCreateWithFlags(&c.ev_src_done_oa[r], cudaEventDisableTiming));
        CUDA_CHECK(cudaEventCreateWithFlags(&c.ev_src_done_ob[r], cudaEventDisableTiming));
        CUDA_CHECK(cudaEventCreateWithFlags(&c.ev_src_done_da[r], cudaEventDisableTiming));
        CUDA_CHECK(cudaEventCreateWithFlags(&c.ev_src_done_db[r], cudaEventDisableTiming));
        CUDA_CHECK(cudaEventCreateWithFlags(&c.ev_single_ready[r], cudaEventDisableTiming));
        CUDA_CHECK(cudaEventCreateWithFlags(&c.ev_single_src_done[r], cudaEventDisableTiming));
        CUDA_CHECK(cudaEventCreateWithFlags(&c.ev_comm_join[r], cudaEventDisableTiming));

        size_t full_bytes = (size_t)MAX_ROWS * H * sizeof(__nv_bfloat16);
        size_t stage_bytes = (size_t)2 * MAX_FUSED_ROWS * H * sizeof(__nv_bfloat16);

        CUDA_CHECK(cudaMalloc(&c.d_hidden[r], full_bytes));
        CUDA_CHECK(cudaMalloc(&c.d_norm[r], full_bytes));
        CUDA_CHECK(cudaMalloc(&c.d_weight[r], (size_t)H * sizeof(__nv_bfloat16)));
        CUDA_CHECK(cudaMalloc(&c.d_proj_o[r], full_bytes));
        CUDA_CHECK(cudaMalloc(&c.d_proj_d[r], full_bytes));
        CUDA_CHECK(cudaMalloc(&c.d_dma_recv_o[r], full_bytes));
        CUDA_CHECK(cudaMalloc(&c.d_dma_recv_d[r], full_bytes));
        CUDA_CHECK(cudaMalloc(&c.d_dma_recv_single[r], 2 * full_bytes));
        CUDA_CHECK(cudaMalloc(&c.d_p2p_stage[r], stage_bytes));

        CUDA_CHECK(cudaMalloc(&c.d_hbm_fused_flags[r], 2 * MAX_FUSED_ROWS * sizeof(PaddedU32)));
        CUDA_CHECK(cudaMalloc(&c.d_hbm_dma_flags[r], 4 * sizeof(PaddedU32)));
        CUDA_CHECK(cudaMalloc(&c.d_hbm_single_flags[r], 2 * sizeof(PaddedU32)));

        CUDA_CHECK(cudaMalloc(&c.d_epoch[r], MAX_FUSED_ROWS * sizeof(uint32_t)));
        CUDA_CHECK(cudaMalloc(&c.d_sig_ep[r], 6 * sizeof(uint32_t)));
        CUDA_CHECK(cudaMalloc(&c.d_wait_ep[r], 6 * sizeof(uint32_t)));
        CUDA_CHECK(cudaMalloc(&c.d_replay_id[r], sizeof(uint32_t)));
        CUDA_CHECK(cudaMalloc(&c.d_local_abort[r], sizeof(uint32_t)));

        CUDA_CHECK(cudaMemcpy(c.d_weight[r], c.weight_bf16.data(), (size_t)H * sizeof(uint16_t), cudaMemcpyHostToDevice));

        CUDA_CHECK(cudaHostGetDevicePointer(&c.h_abort_dev[r], c.h_abort_host, 0));
        CUDA_CHECK(cudaHostGetDevicePointer(&c.h_dma_flag_dev[r], c.h_dma_flag_host, 0));
        for (int owner = 0; owner < TP; ++owner) {
            CUDA_CHECK(cudaHostGetDevicePointer(&c.h_stage_dev[owner][r], c.h_stage_host[owner], 0));
            CUDA_CHECK(cudaHostGetDevicePointer(&c.h_fused_flags_dev[owner][r], c.h_fused_flags_host[owner], 0));
        }
    }
}

static void ctx_reset_state(SpikeCtx& c, int B) {
    *c.h_abort_host = 0u;
    memset(c.h_dma_flag_host, 0, 4 * sizeof(PaddedU32));
    for (int r = 0; r < TP; ++r) {
        memset(c.h_fused_flags_host[r], 0, 2 * MAX_FUSED_ROWS * sizeof(PaddedU32));
        CUDA_CHECK(cudaSetDevice(r));
        CUDA_CHECK(cudaMemcpy(c.d_hidden[r], c.init_hidden_max.data(), (size_t)B * H * sizeof(uint16_t), cudaMemcpyHostToDevice));
        CUDA_CHECK(cudaMemset(c.d_norm[r], 0, (size_t)B * H * sizeof(uint16_t)));
        CUDA_CHECK(cudaMemset(c.d_hbm_fused_flags[r], 0, 2 * MAX_FUSED_ROWS * sizeof(PaddedU32)));
        CUDA_CHECK(cudaMemset(c.d_hbm_dma_flags[r], 0, 4 * sizeof(PaddedU32)));
        CUDA_CHECK(cudaMemset(c.d_hbm_single_flags[r], 0, 2 * sizeof(PaddedU32)));
        CUDA_CHECK(cudaMemset(c.d_epoch[r], 0, MAX_FUSED_ROWS * sizeof(uint32_t)));
        CUDA_CHECK(cudaMemset(c.d_sig_ep[r], 0, 6 * sizeof(uint32_t)));
        CUDA_CHECK(cudaMemset(c.d_wait_ep[r], 0, 6 * sizeof(uint32_t)));
        CUDA_CHECK(cudaMemset(c.d_replay_id[r], 0, sizeof(uint32_t)));
        CUDA_CHECK(cudaMemset(c.d_local_abort[r], 0, sizeof(uint32_t)));
        // Initialize proj_o / proj_d with finite non-zero BF16 for benchmark mode
        CUDA_CHECK(cudaMemcpy(c.d_proj_o[r], c.init_hidden_max.data(), (size_t)B * H * sizeof(uint16_t), cudaMemcpyHostToDevice));
        CUDA_CHECK(cudaMemcpy(c.d_proj_d[r], c.init_hidden_max.data(), (size_t)B * H * sizeof(uint16_t), cudaMemcpyHostToDevice));
        CUDA_CHECK(cudaDeviceSynchronize());
    }
}

static void ctx_destroy(SpikeCtx& c) {
    for (int r = 0; r < TP; ++r) {
        CUDA_CHECK(cudaSetDevice(r));
        cudaFree(c.d_hidden[r]);
        cudaFree(c.d_norm[r]);
        cudaFree(c.d_weight[r]);
        cudaFree(c.d_proj_o[r]);
        cudaFree(c.d_proj_d[r]);
        cudaFree(c.d_dma_recv_o[r]);
        cudaFree(c.d_dma_recv_d[r]);
        cudaFree(c.d_dma_recv_single[r]);
        cudaFree(c.d_p2p_stage[r]);
        cudaFree(c.d_hbm_fused_flags[r]);
        cudaFree(c.d_hbm_dma_flags[r]);
        cudaFree(c.d_hbm_single_flags[r]);
        cudaFree(c.d_epoch[r]);
        cudaFree(c.d_sig_ep[r]);
        cudaFree(c.d_wait_ep[r]);
        cudaFree(c.d_replay_id[r]);
        cudaFree(c.d_local_abort[r]);
        cudaEventDestroy(c.ev_oa_ready[r]);
        cudaEventDestroy(c.ev_ob_ready[r]);
        cudaEventDestroy(c.ev_da_ready[r]);
        cudaEventDestroy(c.ev_db_ready[r]);
        cudaEventDestroy(c.ev_src_done_oa[r]);
        cudaEventDestroy(c.ev_src_done_ob[r]);
        cudaEventDestroy(c.ev_src_done_da[r]);
        cudaEventDestroy(c.ev_src_done_db[r]);
        cudaEventDestroy(c.ev_single_ready[r]);
        cudaEventDestroy(c.ev_single_src_done[r]);
        cudaEventDestroy(c.ev_comm_join[r]);
        cudaStreamDestroy(c.compute[r]);
        cudaStreamDestroy(c.comm[r]);
        cudaFreeHost(c.h_stage_host[r]);
        cudaFreeHost(c.h_fused_flags_host[r]);
    }
    cudaFreeHost(c.h_abort_host);
    cudaFreeHost(c.h_dma_flag_host);
}

// ============================================================================
// Runner A: Fused Megakernel (P2PFused HBM flags, P2PFused Host flags, HostFused)
// ============================================================================

enum FusedMode {
    FUSED_P2P_HBM_FLAGS = 0,
    FUSED_P2P_HOST_FLAGS = 1,
    FUSED_HOST = 2
};

static const char* fused_mode_name(FusedMode m) {
    switch (m) {
        case FUSED_P2P_HBM_FLAGS:  return "P2PFused(HBM-flags)";
        case FUSED_P2P_HOST_FLAGS: return "P2PFused(Host-flags)";
        case FUSED_HOST:           return "HostFused";
    }
    return "?";
}

static VerifyResult run_fused_correctness(
    SpikeCtx& c, FusedMode mode, int B, int num_layers, int num_replays, int max_jitter_us
) {
    ctx_reset_state(c, B);

    cudaGraph_t graphs[TP];
    cudaGraphExec_t execs[TP];

    for (int r = 0; r < TP; ++r) {
        int p = 1 - r;
        CUDA_CHECK(cudaSetDevice(r));
        CUDA_CHECK(cudaStreamBeginCapture(c.compute[r], cudaStreamCaptureModeRelaxed));
        k_inc_u32<<<1, 1, 0, c.compute[r]>>>(c.d_replay_id[r]);

        __nv_bfloat16* my_stage = (mode == FUSED_HOST) ? c.h_stage_dev[r][r] : c.d_p2p_stage[r];
        __nv_bfloat16* peer_stage = (mode == FUSED_HOST) ? c.h_stage_dev[p][r] : c.d_p2p_stage[p];
        PaddedU32* my_flags = (mode == FUSED_P2P_HBM_FLAGS) ? c.d_hbm_fused_flags[r] : c.h_fused_flags_dev[r][r];
        PaddedU32* peer_flags = (mode == FUSED_P2P_HBM_FLAGS) ? c.d_hbm_fused_flags[p] : c.h_fused_flags_dev[p][r];

        for (int L = 0; L < num_layers; ++L) {
            k_gen_payload_and_jitter<<<B, 256, 0, c.compute[r]>>>(
                c.d_proj_o[r], c.d_replay_id[r], (uint32_t)L, 0u, (uint32_t)r, 0, B, max_jitter_us, nullptr
            );
            k_fused_ar_add_rmsnorm<<<B, 256, 0, c.compute[r]>>>(
                c.d_norm[r], c.d_hidden[r], c.d_proj_o[r], c.d_weight[r],
                my_stage, peer_stage, my_flags, peer_flags,
                c.d_epoch[r], c.h_abort_dev[r], B, r, RMS_EPS, TIMEOUT_NS
            );
        }
        CUDA_CHECK(cudaStreamEndCapture(c.compute[r], &graphs[r]));
        CUDA_CHECK(cudaGraphInstantiate(&execs[r], graphs[r], nullptr, nullptr, 0));
    }

    // Launch all replays concurrently across BOTH ranks
    for (int rep = 0; rep < num_replays; ++rep) {
        for (int r = 0; r < TP; ++r) {
            CUDA_CHECK(cudaSetDevice(r));
            CUDA_CHECK(cudaGraphLaunch(execs[r], c.compute[r]));
        }
    }
    for (int r = 0; r < TP; ++r) {
        CUDA_CHECK(cudaSetDevice(r));
        CUDA_CHECK(cudaStreamSynchronize(c.compute[r]));
    }

    // Read back BOTH ranks
    std::vector<uint16_t> r0_h((size_t)B * H), r1_h((size_t)B * H), r0_n((size_t)B * H), r1_n((size_t)B * H);
    CUDA_CHECK(cudaSetDevice(0));
    CUDA_CHECK(cudaMemcpy(r0_h.data(), c.d_hidden[0], (size_t)B * H * 2, cudaMemcpyDeviceToHost));
    CUDA_CHECK(cudaMemcpy(r0_n.data(), c.d_norm[0],   (size_t)B * H * 2, cudaMemcpyDeviceToHost));
    CUDA_CHECK(cudaSetDevice(1));
    CUDA_CHECK(cudaMemcpy(r1_h.data(), c.d_hidden[1], (size_t)B * H * 2, cudaMemcpyDeviceToHost));
    CUDA_CHECK(cudaMemcpy(r1_n.data(), c.d_norm[1],   (size_t)B * H * 2, cudaMemcpyDeviceToHost));

    for (int r = 0; r < TP; ++r) {
        CUDA_CHECK(cudaSetDevice(r));
        cudaGraphExecDestroy(execs[r]);
        cudaGraphDestroy(graphs[r]);
    }

    std::vector<uint16_t> init_h(c.init_hidden_max.begin(), c.init_hidden_max.begin() + (size_t)B * H);
    std::vector<uint16_t> ref_h, ref_n;
    compute_host_oracle(B, num_layers, num_replays, 1, init_h, c.weight_bf16, ref_h, ref_n);
    return compare_outputs(B, ref_h, ref_n, r0_h, r1_h, r0_n, r1_n, *c.h_abort_host);
}

static double bench_fused(SpikeCtx& c, FusedMode mode, int B, int num_layers) {
    ctx_reset_state(c, B);

    cudaGraph_t graphs[TP];
    cudaGraphExec_t execs[TP];

    for (int r = 0; r < TP; ++r) {
        int p = 1 - r;
        CUDA_CHECK(cudaSetDevice(r));
        CUDA_CHECK(cudaStreamBeginCapture(c.compute[r], cudaStreamCaptureModeRelaxed));

        __nv_bfloat16* my_stage = (mode == FUSED_HOST) ? c.h_stage_dev[r][r] : c.d_p2p_stage[r];
        __nv_bfloat16* peer_stage = (mode == FUSED_HOST) ? c.h_stage_dev[p][r] : c.d_p2p_stage[p];
        PaddedU32* my_flags = (mode == FUSED_P2P_HBM_FLAGS) ? c.d_hbm_fused_flags[r] : c.h_fused_flags_dev[r][r];
        PaddedU32* peer_flags = (mode == FUSED_P2P_HBM_FLAGS) ? c.d_hbm_fused_flags[p] : c.h_fused_flags_dev[p][r];

        for (int L = 0; L < num_layers; ++L) {
            k_fused_ar_add_rmsnorm<<<B, 256, 0, c.compute[r]>>>(
                c.d_norm[r], c.d_hidden[r], c.d_proj_o[r], c.d_weight[r],
                my_stage, peer_stage, my_flags, peer_flags,
                c.d_epoch[r], c.h_abort_dev[r], B, r, RMS_EPS, TIMEOUT_NS
            );
        }
        CUDA_CHECK(cudaStreamEndCapture(c.compute[r], &graphs[r]));
        CUDA_CHECK(cudaGraphInstantiate(&execs[r], graphs[r], nullptr, nullptr, 0));
    }

    auto run_once = [&]() {
        for (int r = 0; r < TP; ++r) {
            CUDA_CHECK(cudaSetDevice(r));
            CUDA_CHECK(cudaGraphLaunch(execs[r], c.compute[r]));
        }
        for (int r = 0; r < TP; ++r) {
            CUDA_CHECK(cudaSetDevice(r));
            CUDA_CHECK(cudaStreamSynchronize(c.compute[r]));
        }
    };

    for (int i = 0; i < BENCH_WARMUP; ++i) run_once();
    std::vector<double> samples;
    samples.reserve(BENCH_SAMPLES);
    for (int i = 0; i < BENCH_SAMPLES; ++i) {
        auto t0 = std::chrono::steady_clock::now();
        run_once();
        auto t1 = std::chrono::steady_clock::now();
        double us = std::chrono::duration<double, std::micro>(t1 - t0).count();
        samples.push_back(us / (double)num_layers);
    }

    for (int r = 0; r < TP; ++r) {
        CUDA_CHECK(cudaSetDevice(r));
        cudaGraphExecDestroy(execs[r]);
        cudaGraphDestroy(graphs[r]);
    }
    if (*c.h_abort_host != 0u) {
        fprintf(stderr, "ERROR: abort triggered during bench_fused (%s B=%d)!\n", fused_mode_name(mode), B);
        exit(2);
    }
    return median_of(samples);
}

// ============================================================================
// Runner B: Single-Batch PeerDMA (Method 1 Same-Stream Peer HBM Flag Copy)
// Supports both Captured and Eager execution!
// ============================================================================

static void emit_single_batch_peerdma_layers(
    SpikeCtx& c, int r, int B, int num_layers, bool correctness_mode, int max_jitter_us
) {
    int p = 1 - r;
    size_t row_bytes = (size_t)B * H * sizeof(__nv_bfloat16);
    if (correctness_mode) {
        k_inc_u32<<<1, 1, 0, c.compute[r]>>>(c.d_replay_id[r]);
    }
    for (int L = 0; L < num_layers; ++L) {
        int buf = L & 1;
        uint32_t* sig_ep_ptr = &c.d_sig_ep[r][4 + buf];
        uint32_t* wait_ep_ptr = &c.d_wait_ep[r][4 + buf];
        __nv_bfloat16* peer_recv = c.d_dma_recv_single[p] + (size_t)buf * MAX_ROWS * H;
        __nv_bfloat16* my_recv   = c.d_dma_recv_single[r] + (size_t)buf * MAX_ROWS * H;

        if (L > 0) {
            CUDA_CHECK(cudaStreamWaitEvent(c.compute[r], c.ev_single_src_done[r], 0));
        }
        if (correctness_mode) {
            k_gen_payload_and_jitter<<<B, 256, 0, c.compute[r]>>>(
                c.d_proj_o[r], c.d_replay_id[r], (uint32_t)L, 0u, (uint32_t)r, 0, B, max_jitter_us, sig_ep_ptr
            );
        } else {
            k_inc_u32<<<1, 1, 0, c.compute[r]>>>(sig_ep_ptr);
        }
        CUDA_CHECK(cudaEventRecord(c.ev_single_ready[r], c.compute[r]));

        CUDA_CHECK(cudaStreamWaitEvent(c.comm[r], c.ev_single_ready[r], 0));
        CUDA_CHECK(cudaMemcpyAsync(peer_recv, c.d_proj_o[r], row_bytes, cudaMemcpyDeviceToDevice, c.comm[r]));
        CUDA_CHECK(cudaMemcpyAsync(&c.d_hbm_single_flags[p][buf].v, sig_ep_ptr, 4, cudaMemcpyDeviceToDevice, c.comm[r]));
        CUDA_CHECK(cudaEventRecord(c.ev_single_src_done[r], c.comm[r]));

        k_wait_dma_flag<<<1, 1, 0, c.compute[r]>>>(&c.d_hbm_single_flags[r][buf], wait_ep_ptr, c.h_abort_dev[r], c.d_local_abort[r], TIMEOUT_NS);
        k_add_multi_rmsnorm<<<B, 256, 0, c.compute[r]>>>(
            c.d_norm[r], c.d_hidden[r], c.d_proj_o[r], my_recv, c.d_weight[r],
            0, B, r, RMS_EPS, c.d_local_abort[r]
        );
    }
    CUDA_CHECK(cudaEventRecord(c.ev_comm_join[r], c.comm[r]));
    CUDA_CHECK(cudaStreamWaitEvent(c.compute[r], c.ev_comm_join[r], 0));
}

static VerifyResult run_single_peerdma_correctness(
    SpikeCtx& c, int B, int num_layers, int num_replays, int max_jitter_us
) {
    ctx_reset_state(c, B);
    cudaGraph_t graphs[TP];
    cudaGraphExec_t execs[TP];
    for (int r = 0; r < TP; ++r) {
        CUDA_CHECK(cudaSetDevice(r));
        CUDA_CHECK(cudaStreamBeginCapture(c.compute[r], cudaStreamCaptureModeRelaxed));
        emit_single_batch_peerdma_layers(c, r, B, num_layers, true, max_jitter_us);
        CUDA_CHECK(cudaStreamEndCapture(c.compute[r], &graphs[r]));
        CUDA_CHECK(cudaGraphInstantiate(&execs[r], graphs[r], nullptr, nullptr, 0));
    }

    for (int rep = 0; rep < num_replays; ++rep) {
        for (int r = 0; r < TP; ++r) {
            CUDA_CHECK(cudaSetDevice(r));
            CUDA_CHECK(cudaGraphLaunch(execs[r], c.compute[r]));
        }
    }
    for (int r = 0; r < TP; ++r) {
        CUDA_CHECK(cudaSetDevice(r));
        CUDA_CHECK(cudaStreamSynchronize(c.compute[r]));
    }

    std::vector<uint16_t> r0_h((size_t)B * H), r1_h((size_t)B * H), r0_n((size_t)B * H), r1_n((size_t)B * H);
    CUDA_CHECK(cudaSetDevice(0));
    CUDA_CHECK(cudaMemcpy(r0_h.data(), c.d_hidden[0], (size_t)B * H * 2, cudaMemcpyDeviceToHost));
    CUDA_CHECK(cudaMemcpy(r0_n.data(), c.d_norm[0],   (size_t)B * H * 2, cudaMemcpyDeviceToHost));
    CUDA_CHECK(cudaSetDevice(1));
    CUDA_CHECK(cudaMemcpy(r1_h.data(), c.d_hidden[1], (size_t)B * H * 2, cudaMemcpyDeviceToHost));
    CUDA_CHECK(cudaMemcpy(r1_n.data(), c.d_norm[1],   (size_t)B * H * 2, cudaMemcpyDeviceToHost));

    for (int r = 0; r < TP; ++r) {
        CUDA_CHECK(cudaSetDevice(r));
        cudaGraphExecDestroy(execs[r]);
        cudaGraphDestroy(graphs[r]);
    }

    std::vector<uint16_t> init_h(c.init_hidden_max.begin(), c.init_hidden_max.begin() + (size_t)B * H);
    std::vector<uint16_t> ref_h, ref_n;
    compute_host_oracle(B, num_layers, num_replays, 1, init_h, c.weight_bf16, ref_h, ref_n);
    return compare_outputs(B, ref_h, ref_n, r0_h, r1_h, r0_n, r1_n, *c.h_abort_host);
}

static double bench_single_peerdma(SpikeCtx& c, int B, int num_layers, bool captured) {
    ctx_reset_state(c, B);
    cudaGraph_t graphs[TP] = {};
    cudaGraphExec_t execs[TP] = {};
    if (captured) {
        for (int r = 0; r < TP; ++r) {
            CUDA_CHECK(cudaSetDevice(r));
            CUDA_CHECK(cudaStreamBeginCapture(c.compute[r], cudaStreamCaptureModeRelaxed));
            emit_single_batch_peerdma_layers(c, r, B, num_layers, false, 0);
            CUDA_CHECK(cudaStreamEndCapture(c.compute[r], &graphs[r]));
            CUDA_CHECK(cudaGraphInstantiate(&execs[r], graphs[r], nullptr, nullptr, 0));
        }
    }

    auto run_once = [&]() {
        if (captured) {
            for (int r = 0; r < TP; ++r) {
                CUDA_CHECK(cudaSetDevice(r));
                CUDA_CHECK(cudaGraphLaunch(execs[r], c.compute[r]));
            }
        } else {
            // Launch eagerly interleaved layer-by-layer across both ranks so neither stalls host-side
            for (int L = 0; L < num_layers; ++L) {
                int buf = L & 1;
                size_t row_bytes = (size_t)B * H * sizeof(__nv_bfloat16);
                for (int r = 0; r < TP; ++r) {
                    int p = 1 - r;
                    CUDA_CHECK(cudaSetDevice(r));
                    uint32_t* sig_ep_ptr = &c.d_sig_ep[r][4 + buf];
                    uint32_t* wait_ep_ptr = &c.d_wait_ep[r][4 + buf];
                    __nv_bfloat16* peer_recv = c.d_dma_recv_single[p] + (size_t)buf * MAX_ROWS * H;
                    __nv_bfloat16* my_recv   = c.d_dma_recv_single[r] + (size_t)buf * MAX_ROWS * H;
                    if (L > 0) CUDA_CHECK(cudaStreamWaitEvent(c.compute[r], c.ev_single_src_done[r], 0));
                    k_inc_u32<<<1, 1, 0, c.compute[r]>>>(sig_ep_ptr);
                    CUDA_CHECK(cudaEventRecord(c.ev_single_ready[r], c.compute[r]));
                    CUDA_CHECK(cudaStreamWaitEvent(c.comm[r], c.ev_single_ready[r], 0));
                    CUDA_CHECK(cudaMemcpyAsync(peer_recv, c.d_proj_o[r], row_bytes, cudaMemcpyDeviceToDevice, c.comm[r]));
                    CUDA_CHECK(cudaMemcpyAsync(&c.d_hbm_single_flags[p][buf].v, sig_ep_ptr, 4, cudaMemcpyDeviceToDevice, c.comm[r]));
                    CUDA_CHECK(cudaEventRecord(c.ev_single_src_done[r], c.comm[r]));
                    k_wait_dma_flag<<<1, 1, 0, c.compute[r]>>>(&c.d_hbm_single_flags[r][buf], wait_ep_ptr, c.h_abort_dev[r], c.d_local_abort[r], TIMEOUT_NS);
                    k_add_multi_rmsnorm<<<B, 256, 0, c.compute[r]>>>(
                        c.d_norm[r], c.d_hidden[r], c.d_proj_o[r], my_recv, c.d_weight[r],
                        0, B, r, RMS_EPS, c.d_local_abort[r]
                    );
                }
            }
            for (int r = 0; r < TP; ++r) {
                CUDA_CHECK(cudaSetDevice(r));
                CUDA_CHECK(cudaEventRecord(c.ev_comm_join[r], c.comm[r]));
                CUDA_CHECK(cudaStreamWaitEvent(c.compute[r], c.ev_comm_join[r], 0));
            }
        }
        for (int r = 0; r < TP; ++r) {
            CUDA_CHECK(cudaSetDevice(r));
            CUDA_CHECK(cudaStreamSynchronize(c.compute[r]));
        }
    };

    int warm = captured ? BENCH_WARMUP : 10;
    int samps = captured ? BENCH_SAMPLES : 30;
    for (int i = 0; i < warm; ++i) run_once();
    std::vector<double> samples;
    samples.reserve(samps);
    for (int i = 0; i < samps; ++i) {
        auto t0 = std::chrono::steady_clock::now();
        run_once();
        auto t1 = std::chrono::steady_clock::now();
        double us = std::chrono::duration<double, std::micro>(t1 - t0).count();
        samples.push_back(us / (double)num_layers);
    }

    if (captured) {
        for (int r = 0; r < TP; ++r) {
            CUDA_CHECK(cudaSetDevice(r));
            cudaGraphExecDestroy(execs[r]);
            cudaGraphDestroy(graphs[r]);
        }
    }
    if (*c.h_abort_host != 0u) {
        fprintf(stderr, "ERROR: abort triggered during bench_single_peerdma (B=%d captured=%d)!\n", B, (int)captured);
        exit(2);
    }
    return median_of(samples);
}

// ============================================================================
// Runner C: mb=2 PeerDMA Exact Split O/D + A/B Per-Rank CUDA Graph
// Method 1: Same-Stream Peer HBM Flag Copy
// ============================================================================

static void emit_mb2_peerdma_layers(
    SpikeCtx& c, int r, int B, int num_layers, bool correctness_mode, int max_jitter_us
) {
    int p = 1 - r;
    int B_a = B / 2;
    int B_b = B - B_a;
    size_t bytes_a = (size_t)B_a * H * sizeof(__nv_bfloat16);
    size_t bytes_b = (size_t)B_b * H * sizeof(__nv_bfloat16);

    // Flag indices: 0=O(A), 1=O(B), 2=D(A), 3=D(B)
    if (correctness_mode) {
        k_inc_u32<<<1, 1, 0, c.compute[r]>>>(c.d_replay_id[r]);
    }

    for (int L = 0; L < num_layers; ++L) {
        // 1. compute[r]: Wait own ev_src_done_oa -> O_proj(A) -> record ev_oa_ready
        if (L > 0) CUDA_CHECK(cudaStreamWaitEvent(c.compute[r], c.ev_src_done_oa[r], 0));
        if (correctness_mode) {
            k_gen_payload_and_jitter<<<B_a, 256, 0, c.compute[r]>>>(
                c.d_proj_o[r], c.d_replay_id[r], (uint32_t)L, 0u, (uint32_t)r, 0, B_a, max_jitter_us, &c.d_sig_ep[r][0]
            );
        } else {
            k_inc_u32<<<1, 1, 0, c.compute[r]>>>(&c.d_sig_ep[r][0]);
        }
        CUDA_CHECK(cudaEventRecord(c.ev_oa_ready[r], c.compute[r]));

        // 2. comm[r]: Wait ev_oa_ready -> UVA D2D payload O(A) -> UVA D2D 4B peer HBM flag O(A) -> record ev_src_done_oa
        CUDA_CHECK(cudaStreamWaitEvent(c.comm[r], c.ev_oa_ready[r], 0));
        CUDA_CHECK(cudaMemcpyAsync(c.d_dma_recv_o[p], c.d_proj_o[r], bytes_a, cudaMemcpyDeviceToDevice, c.comm[r]));
        CUDA_CHECK(cudaMemcpyAsync(&c.d_hbm_dma_flags[p][0].v, &c.d_sig_ep[r][0], 4, cudaMemcpyDeviceToDevice, c.comm[r]));
        CUDA_CHECK(cudaEventRecord(c.ev_src_done_oa[r], c.comm[r]));

        // 3. compute[r]: Wait own ev_src_done_ob -> O_proj(B) -> record ev_ob_ready
        if (L > 0) CUDA_CHECK(cudaStreamWaitEvent(c.compute[r], c.ev_src_done_ob[r], 0));
        if (correctness_mode) {
            k_gen_payload_and_jitter<<<B_b, 256, 0, c.compute[r]>>>(
                c.d_proj_o[r], c.d_replay_id[r], (uint32_t)L, 0u, (uint32_t)r, B_a, B_b, max_jitter_us, &c.d_sig_ep[r][1]
            );
        } else {
            k_inc_u32<<<1, 1, 0, c.compute[r]>>>(&c.d_sig_ep[r][1]);
        }
        CUDA_CHECK(cudaEventRecord(c.ev_ob_ready[r], c.compute[r]));

        // 4. comm[r]: Wait ev_ob_ready -> UVA D2D payload O(B) -> UVA D2D 4B peer HBM flag O(B) -> record ev_src_done_ob
        CUDA_CHECK(cudaStreamWaitEvent(c.comm[r], c.ev_ob_ready[r], 0));
        CUDA_CHECK(cudaMemcpyAsync(c.d_dma_recv_o[p] + (size_t)B_a * H, c.d_proj_o[r] + (size_t)B_a * H,
                                   bytes_b, cudaMemcpyDeviceToDevice, c.comm[r]));
        CUDA_CHECK(cudaMemcpyAsync(&c.d_hbm_dma_flags[p][1].v, &c.d_sig_ep[r][1], 4, cudaMemcpyDeviceToDevice, c.comm[r]));
        CUDA_CHECK(cudaEventRecord(c.ev_src_done_ob[r], c.comm[r]));

        // 5. compute[r]: Wait O(A) flag -> k_add_multi_rmsnorm(A) -> Wait own ev_src_done_da -> Down(A) -> record ev_da_ready
        k_wait_dma_flag<<<1, 1, 0, c.compute[r]>>>(&c.d_hbm_dma_flags[r][0], &c.d_wait_ep[r][0], c.h_abort_dev[r], c.d_local_abort[r], TIMEOUT_NS);
        k_add_multi_rmsnorm<<<B_a, 256, 0, c.compute[r]>>>(
            c.d_norm[r], c.d_hidden[r], c.d_proj_o[r], c.d_dma_recv_o[r], c.d_weight[r],
            0, B_a, r, RMS_EPS, c.d_local_abort[r]
        );
        if (L > 0) CUDA_CHECK(cudaStreamWaitEvent(c.compute[r], c.ev_src_done_da[r], 0));
        if (correctness_mode) {
            k_gen_payload_and_jitter<<<B_a, 256, 0, c.compute[r]>>>(
                c.d_proj_d[r], c.d_replay_id[r], (uint32_t)L, 1u, (uint32_t)r, 0, B_a, max_jitter_us, &c.d_sig_ep[r][2]
            );
        } else {
            k_inc_u32<<<1, 1, 0, c.compute[r]>>>(&c.d_sig_ep[r][2]);
        }
        CUDA_CHECK(cudaEventRecord(c.ev_da_ready[r], c.compute[r]));

        // 6. comm[r]: Wait ev_da_ready -> UVA D2D payload D(A) -> UVA D2D 4B peer HBM flag D(A) -> record ev_src_done_da
        CUDA_CHECK(cudaStreamWaitEvent(c.comm[r], c.ev_da_ready[r], 0));
        CUDA_CHECK(cudaMemcpyAsync(c.d_dma_recv_d[p], c.d_proj_d[r], bytes_a, cudaMemcpyDeviceToDevice, c.comm[r]));
        CUDA_CHECK(cudaMemcpyAsync(&c.d_hbm_dma_flags[p][2].v, &c.d_sig_ep[r][2], 4, cudaMemcpyDeviceToDevice, c.comm[r]));
        CUDA_CHECK(cudaEventRecord(c.ev_src_done_da[r], c.comm[r]));

        // 7. compute[r]: Wait O(B) flag -> k_add_multi_rmsnorm(B) -> Wait own ev_src_done_db -> Down(B) -> record ev_db_ready
        k_wait_dma_flag<<<1, 1, 0, c.compute[r]>>>(&c.d_hbm_dma_flags[r][1], &c.d_wait_ep[r][1], c.h_abort_dev[r], c.d_local_abort[r], TIMEOUT_NS);
        k_add_multi_rmsnorm<<<B_b, 256, 0, c.compute[r]>>>(
            c.d_norm[r], c.d_hidden[r], c.d_proj_o[r], c.d_dma_recv_o[r], c.d_weight[r],
            B_a, B_b, r, RMS_EPS, c.d_local_abort[r]
        );
        if (L > 0) CUDA_CHECK(cudaStreamWaitEvent(c.compute[r], c.ev_src_done_db[r], 0));
        if (correctness_mode) {
            k_gen_payload_and_jitter<<<B_b, 256, 0, c.compute[r]>>>(
                c.d_proj_d[r], c.d_replay_id[r], (uint32_t)L, 1u, (uint32_t)r, B_a, B_b, max_jitter_us, &c.d_sig_ep[r][3]
            );
        } else {
            k_inc_u32<<<1, 1, 0, c.compute[r]>>>(&c.d_sig_ep[r][3]);
        }
        CUDA_CHECK(cudaEventRecord(c.ev_db_ready[r], c.compute[r]));

        // 8. comm[r]: Wait ev_db_ready -> UVA D2D payload D(B) -> UVA D2D 4B peer HBM flag D(B) -> record ev_src_done_db
        CUDA_CHECK(cudaStreamWaitEvent(c.comm[r], c.ev_db_ready[r], 0));
        CUDA_CHECK(cudaMemcpyAsync(c.d_dma_recv_d[p] + (size_t)B_a * H, c.d_proj_d[r] + (size_t)B_a * H,
                                   bytes_b, cudaMemcpyDeviceToDevice, c.comm[r]));
        CUDA_CHECK(cudaMemcpyAsync(&c.d_hbm_dma_flags[p][3].v, &c.d_sig_ep[r][3], 4, cudaMemcpyDeviceToDevice, c.comm[r]));
        CUDA_CHECK(cudaEventRecord(c.ev_src_done_db[r], c.comm[r]));

        // 9. compute[r]: Wait D(A) -> k_add_multi_rmsnorm(A), Wait D(B) -> k_add_multi_rmsnorm(B)
        k_wait_dma_flag<<<1, 1, 0, c.compute[r]>>>(&c.d_hbm_dma_flags[r][2], &c.d_wait_ep[r][2], c.h_abort_dev[r], c.d_local_abort[r], TIMEOUT_NS);
        k_add_multi_rmsnorm<<<B_a, 256, 0, c.compute[r]>>>(
            c.d_norm[r], c.d_hidden[r], c.d_proj_d[r], c.d_dma_recv_d[r], c.d_weight[r],
            0, B_a, r, RMS_EPS, c.d_local_abort[r]
        );
        k_wait_dma_flag<<<1, 1, 0, c.compute[r]>>>(&c.d_hbm_dma_flags[r][3], &c.d_wait_ep[r][3], c.h_abort_dev[r], c.d_local_abort[r], TIMEOUT_NS);
        k_add_multi_rmsnorm<<<B_b, 256, 0, c.compute[r]>>>(
            c.d_norm[r], c.d_hidden[r], c.d_proj_d[r], c.d_dma_recv_d[r], c.d_weight[r],
            B_a, B_b, r, RMS_EPS, c.d_local_abort[r]
        );
    }

    // Join comm_stream back to compute_stream before ending capture
    CUDA_CHECK(cudaEventRecord(c.ev_comm_join[r], c.comm[r]));
    CUDA_CHECK(cudaStreamWaitEvent(c.compute[r], c.ev_comm_join[r], 0));
}

static VerifyResult run_mb2_peerdma_correctness(
    SpikeCtx& c, int B, int num_layers, int num_replays, int max_jitter_us
) {
    ctx_reset_state(c, B);
    cudaGraph_t graphs[TP];
    cudaGraphExec_t execs[TP];
    for (int r = 0; r < TP; ++r) {
        CUDA_CHECK(cudaSetDevice(r));
        CUDA_CHECK(cudaStreamBeginCapture(c.compute[r], cudaStreamCaptureModeRelaxed));
        emit_mb2_peerdma_layers(c, r, B, num_layers, true, max_jitter_us);
        CUDA_CHECK(cudaStreamEndCapture(c.compute[r], &graphs[r]));
        CUDA_CHECK(cudaGraphInstantiate(&execs[r], graphs[r], nullptr, nullptr, 0));
    }

    for (int rep = 0; rep < num_replays; ++rep) {
        for (int r = 0; r < TP; ++r) {
            CUDA_CHECK(cudaSetDevice(r));
            CUDA_CHECK(cudaGraphLaunch(execs[r], c.compute[r]));
        }
    }
    for (int r = 0; r < TP; ++r) {
        CUDA_CHECK(cudaSetDevice(r));
        CUDA_CHECK(cudaStreamSynchronize(c.compute[r]));
    }

    std::vector<uint16_t> r0_h((size_t)B * H), r1_h((size_t)B * H), r0_n((size_t)B * H), r1_n((size_t)B * H);
    CUDA_CHECK(cudaSetDevice(0));
    CUDA_CHECK(cudaMemcpy(r0_h.data(), c.d_hidden[0], (size_t)B * H * 2, cudaMemcpyDeviceToHost));
    CUDA_CHECK(cudaMemcpy(r0_n.data(), c.d_norm[0],   (size_t)B * H * 2, cudaMemcpyDeviceToHost));
    CUDA_CHECK(cudaSetDevice(1));
    CUDA_CHECK(cudaMemcpy(r1_h.data(), c.d_hidden[1], (size_t)B * H * 2, cudaMemcpyDeviceToHost));
    CUDA_CHECK(cudaMemcpy(r1_n.data(), c.d_norm[1],   (size_t)B * H * 2, cudaMemcpyDeviceToHost));

    for (int r = 0; r < TP; ++r) {
        CUDA_CHECK(cudaSetDevice(r));
        cudaGraphExecDestroy(execs[r]);
        cudaGraphDestroy(graphs[r]);
    }

    std::vector<uint16_t> init_h(c.init_hidden_max.begin(), c.init_hidden_max.begin() + (size_t)B * H);
    std::vector<uint16_t> ref_h, ref_n;
    // 2 sites per layer (O and D)
    compute_host_oracle(B, num_layers, num_replays, 2, init_h, c.weight_bf16, ref_h, ref_n);
    return compare_outputs(B, ref_h, ref_n, r0_h, r1_h, r0_n, r1_n, *c.h_abort_host);
}

static double bench_mb2_peerdma(SpikeCtx& c, int B, int num_layers) {
    ctx_reset_state(c, B);
    cudaGraph_t graphs[TP];
    cudaGraphExec_t execs[TP];
    for (int r = 0; r < TP; ++r) {
        CUDA_CHECK(cudaSetDevice(r));
        CUDA_CHECK(cudaStreamBeginCapture(c.compute[r], cudaStreamCaptureModeRelaxed));
        emit_mb2_peerdma_layers(c, r, B, num_layers, false, 0);
        CUDA_CHECK(cudaStreamEndCapture(c.compute[r], &graphs[r]));
        CUDA_CHECK(cudaGraphInstantiate(&execs[r], graphs[r], nullptr, nullptr, 0));
    }

    auto run_once = [&]() {
        for (int r = 0; r < TP; ++r) {
            CUDA_CHECK(cudaSetDevice(r));
            CUDA_CHECK(cudaGraphLaunch(execs[r], c.compute[r]));
        }
        for (int r = 0; r < TP; ++r) {
            CUDA_CHECK(cudaSetDevice(r));
            CUDA_CHECK(cudaStreamSynchronize(c.compute[r]));
        }
    };

    for (int i = 0; i < BENCH_WARMUP; ++i) run_once();
    std::vector<double> samples;
    samples.reserve(BENCH_SAMPLES);
    for (int i = 0; i < BENCH_SAMPLES; ++i) {
        auto t0 = std::chrono::steady_clock::now();
        run_once();
        auto t1 = std::chrono::steady_clock::now();
        double us = std::chrono::duration<double, std::micro>(t1 - t0).count();
        // Normalize to per-collective (2 collectives O+D per layer) for 1:1 comparison!
        samples.push_back(us / (double)(num_layers * 2));
    }

    for (int r = 0; r < TP; ++r) {
        CUDA_CHECK(cudaSetDevice(r));
        cudaGraphExecDestroy(execs[r]);
        cudaGraphDestroy(graphs[r]);
    }
    if (*c.h_abort_host != 0u) {
        fprintf(stderr, "ERROR: abort triggered during bench_mb2_peerdma (B=%d)!\n", B);
        exit(2);
    }
    return median_of(samples);
}

// ============================================================================
// Method 2 Probe: Driver API cuStreamWriteValue32 (Eager & CUDA Graph Capture)
// Tests: (1) Own HBM, (2) Peer HBM, (3) Mapped Host Flag
// ============================================================================

static const char* cu_err_name(CUresult r) {
    const char* name = nullptr;
    if (cuGetErrorName(r, &name) == CUDA_SUCCESS && name) return name;
    return "UNKNOWN";
}

static void probe_cu_stream_write_value32(SpikeCtx& c) {
    printf("\n=== Method 2 Probe: Driver API cuStreamWriteValue32 & cuStreamWaitValue32 (CUDA 12.8) ===\n");
    CUDA_CHECK(cudaSetDevice(0));

    CUdevice dev0 = 0, dev1 = 1;
    int can_mem_ops_0 = 0, can_mem_ops_1 = 0;
    CUresult ar0 = cuDeviceGetAttribute(&can_mem_ops_0, CU_DEVICE_ATTRIBUTE_CAN_USE_STREAM_MEM_OPS_V1, dev0);
    CUresult ar1 = cuDeviceGetAttribute(&can_mem_ops_1, CU_DEVICE_ATTRIBUTE_CAN_USE_STREAM_MEM_OPS_V1, dev1);
    printf("CU_DEVICE_ATTRIBUTE_CAN_USE_STREAM_MEM_OPS_V1: dev0=%d (%s), dev1=%d (%s)\n",
           can_mem_ops_0, cu_err_name(ar0), can_mem_ops_1, cu_err_name(ar1));

    struct TargetCase {
        const char* label;
        CUdeviceptr ptr;
        uint32_t* host_or_dev_verify;
        bool is_host;
        int owner_dev;
    };
    TargetCase cases[3] = {
        {"Own-HBM (dev0->dev0)",      (CUdeviceptr)&c.d_hbm_dma_flags[0][0].v, &c.d_hbm_dma_flags[0][0].v, false, 0},
        {"Peer-HBM (dev0->dev1)",     (CUdeviceptr)&c.d_hbm_dma_flags[1][0].v, &c.d_hbm_dma_flags[1][0].v, false, 1},
        {"Mapped-Host (dev0->host)",  (CUdeviceptr)&c.h_dma_flag_dev[0][0].v,  &c.h_dma_flag_host[0].v,    true,  0},
    };

    for (int i = 0; i < 3; ++i) {
        auto& tc = cases[i];
        // Reset target to 0
        if (tc.is_host) {
            *tc.host_or_dev_verify = 0u;
        } else {
            CUDA_CHECK(cudaSetDevice(tc.owner_dev));
            CUDA_CHECK(cudaMemset(tc.host_or_dev_verify, 0, sizeof(uint32_t)));
            CUDA_CHECK(cudaDeviceSynchronize());
        }
        CUDA_CHECK(cudaSetDevice(0));

        // 1. Eager cuStreamWriteValue32 (CU_STREAM_WRITE_VALUE_DEFAULT = 0)
        CUresult er = cuStreamWriteValue32((CUstream)c.comm[0], tc.ptr, 0x1234u, CU_STREAM_WRITE_VALUE_DEFAULT);
        cudaError_t sync_e = cudaStreamSynchronize(c.comm[0]);
        uint32_t readback_eager = 0;
        if (er == CUDA_SUCCESS && sync_e == cudaSuccess) {
            if (tc.is_host) {
                readback_eager = *tc.host_or_dev_verify;
            } else {
                CUDA_CHECK(cudaSetDevice(tc.owner_dev));
                CUDA_CHECK(cudaMemcpy(&readback_eager, tc.host_or_dev_verify, 4, cudaMemcpyDeviceToHost));
                CUDA_CHECK(cudaSetDevice(0));
            }
        } else {
            cudaGetLastError(); // clear sticky if any
        }

        // 2. CUDA Graph Capture of cuStreamWriteValue32
        if (tc.is_host) {
            *tc.host_or_dev_verify = 0u;
        } else {
            CUDA_CHECK(cudaSetDevice(tc.owner_dev));
            CUDA_CHECK(cudaMemset(tc.host_or_dev_verify, 0, sizeof(uint32_t)));
            CUDA_CHECK(cudaDeviceSynchronize());
            CUDA_CHECK(cudaSetDevice(0));
        }

        cudaError_t cap_begin = cudaStreamBeginCapture(c.comm[0], cudaStreamCaptureModeRelaxed);
        CUresult cap_wr = cuStreamWriteValue32((CUstream)c.comm[0], tc.ptr, 0x5678u, CU_STREAM_WRITE_VALUE_DEFAULT);
        cudaGraph_t g = nullptr;
        cudaError_t cap_end = cudaStreamEndCapture(c.comm[0], &g);
        cudaGraphExec_t ge = nullptr;
        cudaError_t inst_e = cudaErrorUnknown;
        cudaError_t launch_e = cudaErrorUnknown;
        uint32_t readback_cap = 0;
        if (cap_begin == cudaSuccess && cap_wr == CUDA_SUCCESS && cap_end == cudaSuccess && g != nullptr) {
            inst_e = cudaGraphInstantiate(&ge, g, nullptr, nullptr, 0);
            if (inst_e == cudaSuccess) {
                launch_e = cudaGraphLaunch(ge, c.comm[0]);
                cudaError_t ls = cudaStreamSynchronize(c.comm[0]);
                if (launch_e == cudaSuccess && ls == cudaSuccess) {
                    if (tc.is_host) {
                        readback_cap = *tc.host_or_dev_verify;
                    } else {
                        CUDA_CHECK(cudaSetDevice(tc.owner_dev));
                        CUDA_CHECK(cudaMemcpy(&readback_cap, tc.host_or_dev_verify, 4, cudaMemcpyDeviceToHost));
                        CUDA_CHECK(cudaSetDevice(0));
                    }
                }
                cudaGraphExecDestroy(ge);
            }
            cudaGraphDestroy(g);
        } else {
            cudaGetLastError();
        }

        printf("  %-26s | Eager: %s (sync=%s, val=0x%x) | Capture: wr=%s end=%s inst=%s launch=%s (val=0x%x)\n",
               tc.label,
               cu_err_name(er), cudaGetErrorName(sync_e), readback_eager,
               cu_err_name(cap_wr), cudaGetErrorName(cap_end),
               (cap_wr == CUDA_SUCCESS && cap_end == cudaSuccess) ? cudaGetErrorName(inst_e) : "N/A",
               (inst_e == cudaSuccess) ? cudaGetErrorName(launch_e) : "N/A",
               readback_cap);
    }

    // 3. Also test cuStreamWaitValue32 capture on Own-HBM and Mapped-Host
    for (int is_host = 0; is_host <= 1; ++is_host) {
        CUdeviceptr wptr = is_host ? (CUdeviceptr)&c.h_dma_flag_dev[0][1].v : (CUdeviceptr)&c.d_hbm_dma_flags[0][1].v;
        if (is_host) c.h_dma_flag_host[1].v = 1u;
        else {
            uint32_t one = 1u;
            CUDA_CHECK(cudaMemcpy(&c.d_hbm_dma_flags[0][1].v, &one, 4, cudaMemcpyHostToDevice));
        }
        CUDA_CHECK(cudaStreamBeginCapture(c.compute[0], cudaStreamCaptureModeRelaxed));
        CUresult cap_wt = cuStreamWaitValue32((CUstream)c.compute[0], wptr, 1u, CU_STREAM_WAIT_VALUE_GEQ);
        cudaGraph_t g = nullptr;
        cudaError_t cap_end = cudaStreamEndCapture(c.compute[0], &g);
        cudaGraphExec_t ge = nullptr;
        cudaError_t inst_e = cudaErrorUnknown, launch_e = cudaErrorUnknown;
        if (cap_wt == CUDA_SUCCESS && cap_end == cudaSuccess && g) {
            inst_e = cudaGraphInstantiate(&ge, g, nullptr, nullptr, 0);
            if (inst_e == cudaSuccess) {
                launch_e = cudaGraphLaunch(ge, c.compute[0]);
                cudaStreamSynchronize(c.compute[0]);
                cudaGraphExecDestroy(ge);
            }
            cudaGraphDestroy(g);
        } else {
            cudaGetLastError();
        }
        printf("  WaitValue32 %-14s | Capture: wt=%s end=%s inst=%s launch=%s\n",
               is_host ? "(Mapped-Host)" : "(Own-HBM)",
               cu_err_name(cap_wt), cudaGetErrorName(cap_end),
               (cap_wt == CUDA_SUCCESS && cap_end == cudaSuccess) ? cudaGetErrorName(inst_e) : "N/A",
               (inst_e == cudaSuccess) ? cudaGetErrorName(launch_e) : "N/A");
    }
}

// ============================================================================
// Main
// ============================================================================

int main(int argc, char** argv) {
    bool memcheck_mode = false;
    bool skip_bench = false;
    for (int i = 1; i < argc; ++i) {
        if (strcmp(argv[i], "--memcheck") == 0) memcheck_mode = true;
        if (strcmp(argv[i], "--skip-bench") == 0) skip_bench = true;
    }

    int ndev = 0;
    CUDA_CHECK(cudaGetDeviceCount(&ndev));
    if (ndev < 2) {
        fprintf(stderr, "Need >= 2 GPUs, found %d\n", ndev);
        return 1;
    }

    printf("=== Device, P2P & Occupancy Probe ===\n");
    for (int r = 0; r < TP; ++r) {
        cudaDeviceProp prop;
        CUDA_CHECK(cudaGetDeviceProperties(&prop, r));
        int occ_fused = 0, occ_multi = 0;
        CUDA_CHECK(cudaSetDevice(r));
        CUDA_CHECK(cudaOccupancyMaxActiveBlocksPerMultiprocessor(&occ_fused, k_fused_ar_add_rmsnorm, 256, 0));
        CUDA_CHECK(cudaOccupancyMaxActiveBlocksPerMultiprocessor(&occ_multi, k_add_multi_rmsnorm, 256, 0));
        printf("GPU %d: %s | CC %d.%d | SMs=%d | busWidth=%d-bit | HBM=%.1f GiB | hostNativeAtomic=%d | fused_blks/SM=%d (max_coresident=%d) | multi_blks/SM=%d\n",
               r, prop.name, prop.major, prop.minor, prop.multiProcessorCount, prop.memoryBusWidth,
               prop.totalGlobalMem / (1024.0 * 1024.0 * 1024.0), prop.hostNativeAtomicSupported,
               occ_fused, occ_fused * prop.multiProcessorCount, occ_multi);
    }

    for (int r = 0; r < TP; ++r) {
        int p = 1 - r;
        int can = 0, access = 0, atomic = 0, perf = 0;
        CUDA_CHECK(cudaDeviceCanAccessPeer(&can, r, p));
        CUDA_CHECK(cudaDeviceGetP2PAttribute(&access, cudaDevP2PAttrAccessSupported, r, p));
        CUDA_CHECK(cudaDeviceGetP2PAttribute(&atomic, cudaDevP2PAttrNativeAtomicSupported, r, p));
        CUDA_CHECK(cudaDeviceGetP2PAttribute(&perf, cudaDevP2PAttrPerformanceRank, r, p));
        printf("P2P %d->%d: canAccess=%d, accessSupported=%d, nativeAtomic=%d, perfRank=%d\n",
               r, p, can, access, atomic, perf);
        CUDA_CHECK(cudaSetDevice(r));
        cudaError_t pe = cudaDeviceEnablePeerAccess(p, 0);
        if (pe != cudaSuccess && pe != cudaErrorPeerAccessAlreadyEnabled) CUDA_CHECK(pe);
    }

    SpikeCtx ctx;
    ctx_init(ctx);

    // Probe Method 2 (cuStreamWriteValue32)
    probe_cu_stream_write_value32(ctx);

    int num_layers  = memcheck_mode ? 4 : DEFAULT_LAYERS;
    int num_replays = memcheck_mode ? 5 : DEFAULT_REPLAYS;
    int max_jitter  = memcheck_mode ? 50 : 500;

    printf("\n=== Correctness & Perturbation Qualification (%d layers x %d replays, H=%d, 0..%d us random alternating-rank spin) ===\n",
           num_layers, num_replays, H, max_jitter);

    int all_failures = 0;
    auto check_and_print = [&](const char* label, int B, const VerifyResult& vr) {
        bool ok = (vr.r0_hidden_diff == 0 && vr.r1_hidden_diff == 0 &&
                   vr.r0_norm_diff == 0 && vr.r1_norm_diff == 0 &&
                   vr.r0_r1_diff == 0 && vr.nan_inf_count == 0 && vr.abort_val == 0);
        if (!ok) all_failures++;
        printf("  [%s] %-26s B=%-3d | diff(r0_h=%zu r1_h=%zu r0_n=%zu r1_n=%zu r0_vs_r1=%zu) | NaN/Inf=%zu | abort=%u\n",
               ok ? "PASS" : "FAIL", label, B,
               vr.r0_hidden_diff, vr.r1_hidden_diff, vr.r0_norm_diff, vr.r1_norm_diff,
               vr.r0_r1_diff, vr.nan_inf_count, vr.abort_val);
        fflush(stdout);
    };

    std::vector<int> fused_bs = memcheck_mode ? std::vector<int>{1, 16, 64}
                                              : std::vector<int>{1, 4, 16, 24, 32, 48, 64};
    std::vector<int> dma_bs   = memcheck_mode ? std::vector<int>{32, 64}
                                              : std::vector<int>{32, 48, 64, 128, 256};

    for (FusedMode fm : {FUSED_P2P_HBM_FLAGS, FUSED_P2P_HOST_FLAGS, FUSED_HOST}) {
        for (int B : fused_bs) {
            VerifyResult vr = run_fused_correctness(ctx, fm, B, num_layers, num_replays, max_jitter);
            check_and_print(fused_mode_name(fm), B, vr);
        }
    }

    for (int B : dma_bs) {
        VerifyResult vr = run_single_peerdma_correctness(ctx, B, num_layers, num_replays, max_jitter);
        check_and_print("PeerDMA-single(captured)", B, vr);
    }

    for (int B : dma_bs) {
        VerifyResult vr = run_mb2_peerdma_correctness(ctx, B, num_layers, num_replays, max_jitter);
        check_and_print("PeerDMA-mb2-M1(captured)", B, vr);
    }

    if (!memcheck_mode && !skip_bench) {
        printf("\n=== Matched All-Rank Performance Benchmarks (64 layers, median us/collective, BOTH ranks synchronized) ===\n");
        printf("  (Note: PeerDMA mb=2 runs 64 O+D layers = 128 collectives; reported as us/collective = total_us/128 AND raw us/O+D-layer = total_us/64)\n");
        std::vector<int> all_bs = {1, 4, 16, 24, 32, 48, 64, 128, 256};
        for (int B : all_bs) {
            double p2p_hbm = -1.0, p2p_host = -1.0, host_fused = -1.0;
            if (B <= MAX_FUSED_ROWS) {
                p2p_hbm    = bench_fused(ctx, FUSED_P2P_HBM_FLAGS, B, DEFAULT_LAYERS);
                p2p_host   = bench_fused(ctx, FUSED_P2P_HOST_FLAGS, B, DEFAULT_LAYERS);
                host_fused = bench_fused(ctx, FUSED_HOST, B, DEFAULT_LAYERS);
            }
            double dma_cap   = bench_single_peerdma(ctx, B, DEFAULT_LAYERS, true);
            double dma_eager = bench_single_peerdma(ctx, B, DEFAULT_LAYERS, false);
            double dma_mb2   = (B >= 2) ? bench_mb2_peerdma(ctx, B, DEFAULT_LAYERS) : -1.0;

            printf("  B=%-3d (%4d KiB): P2PFused(HBM)=%7.2f | P2PFused(Host)=%7.2f | HostFused=%7.2f | PeerDMA-1x(cap)=%7.2f | PeerDMA-1x(eager)=%7.2f | PeerDMA-mb2(cap)=%7.2f us/coll (%.2f us/OD-layer)\n",
                   B, (B * H * 2) / 1024,
                   p2p_hbm, p2p_host, host_fused, dma_cap, dma_eager, dma_mb2,
                   (dma_mb2 > 0) ? (dma_mb2 * 2.0) : -1.0);
            fflush(stdout);
        }
    }

    ctx_destroy(ctx);
    printf("\nSUMMARY: total_failures=%d\n", all_failures);
    return all_failures == 0 ? 0 : 1;
}
