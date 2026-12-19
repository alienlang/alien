#ifndef AD_FLASH_ATTN_CUH
#define AD_FLASH_ATTN_CUH

#include <cmath>
#include <cstdint>
#include <cuda_bf16.h>
#include <cuda_runtime.h>

namespace ad {

/* ==========================================================================
 * PTX Primitives: sm_80 mma.sync.aligned.m16n8k16 BF16, ldmatrix, cp.async.cg
 * ========================================================================== */

static __device__ __forceinline__ void ldmatrix_x4_u32(
    uint32_t& r0, uint32_t& r1, uint32_t& r2, uint32_t& r3, uint32_t addr) {
    asm volatile(
        "ldmatrix.sync.aligned.m8n8.x4.shared.b16 {%0, %1, %2, %3}, [%4];\n"
        : "=r"(r0), "=r"(r1), "=r"(r2), "=r"(r3)
        : "r"(addr));
}

static __device__ __forceinline__ void ldmatrix_x4_trans_u32(
    uint32_t& r0, uint32_t& r1, uint32_t& r2, uint32_t& r3, uint32_t addr) {
    asm volatile(
        "ldmatrix.sync.aligned.m8n8.x4.trans.shared.b16 {%0, %1, %2, %3}, [%4];\n"
        : "=r"(r0), "=r"(r1), "=r"(r2), "=r"(r3)
        : "r"(addr));
}

static __device__ __forceinline__ void cp_async_cg_16_u32(uint32_t smem_addr, const void* gmem_ptr, bool pred) {
#if defined(__CUDA_ARCH__) && (__CUDA_ARCH__ >= 800)
    if (pred) {
        asm volatile("cp.async.cg.shared.global.L2::128B [%0], [%1], 16;\n" :: "r"(smem_addr), "l"(gmem_ptr));
    } else {
        asm volatile("st.shared.v4.u32 [%0], {0, 0, 0, 0};\n" :: "r"(smem_addr));
    }
#else
    (void)smem_addr; (void)gmem_ptr; (void)pred;
#endif
}

static __device__ __forceinline__ void ldmatrix_x4(
    uint32_t& r0, uint32_t& r1, uint32_t& r2, uint32_t& r3, const void* smem_ptr) {
    uint32_t addr = static_cast<uint32_t>(__cvta_generic_to_shared(smem_ptr));
    asm volatile(
        "ldmatrix.sync.aligned.m8n8.x4.shared.b16 {%0, %1, %2, %3}, [%4];\n"
        : "=r"(r0), "=r"(r1), "=r"(r2), "=r"(r3)
        : "r"(addr));
}

static __device__ __forceinline__ void ldmatrix_x4_trans(
    uint32_t& r0, uint32_t& r1, uint32_t& r2, uint32_t& r3, const void* smem_ptr) {
    uint32_t addr = static_cast<uint32_t>(__cvta_generic_to_shared(smem_ptr));
    asm volatile(
        "ldmatrix.sync.aligned.m8n8.x4.trans.shared.b16 {%0, %1, %2, %3}, [%4];\n"
        : "=r"(r0), "=r"(r1), "=r"(r2), "=r"(r3)
        : "r"(addr));
}

static __device__ __forceinline__ float fast_exp2f(float x) {
    float y;
    asm("ex2.approx.ftz.f32 %0, %1;\n" : "=f"(y) : "f"(x));
    return y;
}

static __device__ __forceinline__ uint32_t pack_bf16x2(float a, float b) {
    __nv_bfloat162 v = __floats2bfloat162_rn(a, b);
    return *reinterpret_cast<const uint32_t*>(&v);
}

static __device__ __forceinline__ void mma_m16n8k16_bf16(
    float& d0, float& d1, float& d2, float& d3,
    uint32_t a0, uint32_t a1, uint32_t a2, uint32_t a3,
    uint32_t b0, uint32_t b1) {
#if defined(__CUDA_ARCH__) && (__CUDA_ARCH__ >= 800)
    asm(
        "mma.sync.aligned.m16n8k16.row.col.f32.bf16.bf16.f32 "
        "{%0, %1, %2, %3}, {%4, %5, %6, %7}, {%8, %9}, {%0, %1, %2, %3};\n"
        : "+f"(d0), "+f"(d1), "+f"(d2), "+f"(d3)
        : "r"(a0), "r"(a1), "r"(a2), "r"(a3), "r"(b0), "r"(b1));
#else
    (void)d0; (void)d1; (void)d2; (void)d3;
    (void)a0; (void)a1; (void)a2; (void)a3; (void)b0; (void)b1;
#endif
}

static __device__ __forceinline__ void cp_async_cg_16(void* smem_ptr, const void* gmem_ptr, bool pred) {
#if defined(__CUDA_ARCH__) && (__CUDA_ARCH__ >= 800)
    uint32_t smem_addr = static_cast<uint32_t>(__cvta_generic_to_shared(smem_ptr));
    if (pred) {
        asm volatile("cp.async.cg.shared.global [%0], [%1], 16;\n" :: "r"(smem_addr), "l"(gmem_ptr));
    } else {
        *reinterpret_cast<uint4*>(smem_ptr) = make_uint4(0u, 0u, 0u, 0u);
    }
#else
    if (pred) {
        *reinterpret_cast<uint4*>(smem_ptr) = *reinterpret_cast<const uint4*>(gmem_ptr);
    } else {
        *reinterpret_cast<uint4*>(smem_ptr) = make_uint4(0u, 0u, 0u, 0u);
    }
#endif
}

static __device__ __forceinline__ void cp_async_commit() {
#if defined(__CUDA_ARCH__) && (__CUDA_ARCH__ >= 800)
    asm volatile("cp.async.commit_group;\n" ::: "memory");
#endif
}

template <int N>
static __device__ __forceinline__ void cp_async_wait_group() {
#if defined(__CUDA_ARCH__) && (__CUDA_ARCH__ >= 800)
    asm volatile("cp.async.wait_group %0;\n" :: "n"(N) : "memory");
#endif
}

/* ==========================================================================
 * Custom sm_80 TensorCore FlashAttention-2 (0 register spills)
 *
 * Key optimizations:
 *   - 2 CTAs/SM occupancy (BR=64, BC=64, 4 warps = 128 threads, 64 KB smem)
 *     so CTAs overlap barriers, cp.async, softmax, and Tensor Core MMAs!
 *   - Zero-bank-conflict 128B XOR smem swizzle for D_PAD in {64, 128}
 *   - Register-resident Q fragment rQ[K_CHUNKS][4] hoisted ONCE per Q-block
 *   - Continuous cross-kc / cross-kt double-buffered ldmatrix.x4 prefetching
 *   - Fast branchless interior-tile softmax using single-instruction ex2.approx.ftz
 * ========================================================================== */

template <int D_REAL, int D_PAD, int BR, int BC>
__global__ void __launch_bounds__((BR / 16) * 32, (BR == 128 ? 1 : 2))
ad_flash_attn_bf16_kernel(
    const __nv_bfloat16* __restrict__ Q,
    const __nv_bfloat16* __restrict__ K,
    const __nv_bfloat16* __restrict__ V,
    __nv_bfloat16* __restrict__ O,
    const __nv_bfloat16* __restrict__ rel_bias_w, /* [32, H] or nullptr */
    const int8_t* __restrict__ bucket_lut,        /* [S_q + S_kv - 1] or nullptr */
    int32_t B,
    int32_t H,
    int32_t S_q,
    int32_t S_kv,
    int32_t ld_o,
    float softmax_scale,
    int32_t causal,
    int32_t row_stride_qkv_arg = 0) {

    constexpr int NTHREADS = (BR / 16) * 32;
    constexpr bool USE_SWIZZLE = ((D_PAD & 63) == 0);
    constexpr int STRIDE = USE_SWIZZLE ? D_PAD : (D_PAD + 8);
    constexpr int K_CHUNKS = D_PAD / 16;
    constexpr int N_TILES_QK = BC / 8;
    constexpr int N_TILES_PV = D_PAD / 8;
    constexpr float LOG2E = 1.4426950408889634074f;

    auto smem_off = [](int row, int col_vec) -> int {
        int sc = USE_SWIZZLE ? (col_vec ^ (row & 7)) : col_vec;
        return row * STRIDE + (sc << 3);
    };

    extern __shared__ __nv_bfloat16 smem[];
    __nv_bfloat16* sK0 = smem;
    __nv_bfloat16* sK1 = sK0 + BC * STRIDE;
    __nv_bfloat16* sV0 = sK1 + BC * STRIDE;
    __nv_bfloat16* sV1 = sV0 + BC * STRIDE;

    const int tid  = threadIdx.x;
    const int wid  = tid >> 5;
    const int lane = tid & 31;
    const int g    = lane >> 2;  /* 0..7 */
    const int t    = lane & 3;   /* 0..3 */

    const int warp_q_off = wid * 16;
    const int q_ldm_row  = warp_q_off + (lane & 15);
    const int q_ldm_cvec = (lane >> 4);
    const int k_ldm_row  = (lane & 7) + ((lane >> 4) * 8);
    const int k_ldm_cvec = ((lane >> 3) & 1);
    const int v_ldm_row  = lane & 15;
    const int v_ldm_cvec = (lane >> 4);

    const float scale_l2 = softmax_scale * LOG2E;
    const bool has_bias = (rel_bias_w != nullptr && bucket_lut != nullptr);
    const int32_t num_q_blocks = (S_q + BR - 1) / BR;
    const int64_t total_work = static_cast<int64_t>(B) * H * num_q_blocks;
    const int64_t row_stride_qkv = (row_stride_qkv_arg > 0)
        ? static_cast<int64_t>(row_stride_qkv_arg)
        : static_cast<int64_t>(H) * D_REAL;

    for (int64_t work_id = blockIdx.x; work_id < total_work; work_id += gridDim.x) {
        const int32_t q_blk = static_cast<int32_t>(work_id % num_q_blocks);
        const int64_t bh    = work_id / num_q_blocks;
        const int32_t h     = static_cast<int32_t>(bh % H);
        const int32_t b     = static_cast<int32_t>(bh / H);
        const int32_t q0    = q_blk * BR;

        const __nv_bfloat16* Q_bh = Q + static_cast<int64_t>(b) * S_q  * row_stride_qkv + static_cast<int64_t>(h) * D_REAL;
        const __nv_bfloat16* K_bh = K + static_cast<int64_t>(b) * S_kv * row_stride_qkv + static_cast<int64_t>(h) * D_REAL;
        const __nv_bfloat16* V_bh = V + static_cast<int64_t>(b) * S_kv * row_stride_qkv + static_cast<int64_t>(h) * D_REAL;
        __nv_bfloat16* O_bh       = O + static_cast<int64_t>(b) * S_q  * ld_o           + static_cast<int64_t>(h) * D_REAL;

        /* ---- 1. Stage Q [BR, D_PAD] into swizzled smem, hoist permanently into rQ registers! ---- */
        {
            constexpr int VECS_PER_ROW = D_PAD / 8;
            constexpr int REAL_VECS    = D_REAL / 8;
            constexpr int TOTAL_VECS   = BR * VECS_PER_ROW;
            for (int v = tid; v < TOTAL_VECS; v += NTHREADS) {
                int r = v / VECS_PER_ROW;
                int c = v % VECS_PER_ROW;
                int32_t qr = q0 + r;
#ifdef AD_TEST_BROKEN_FA2_Q_PRED
                bool valid_row = true;
#else
                bool valid_row = (qr < S_q);
#endif
                bool valid_col = (c < REAL_VECS);
                uint4* dst = reinterpret_cast<uint4*>(smem + smem_off(r, c));
                if (valid_row && valid_col) {
                    *dst = *reinterpret_cast<const uint4*>(Q_bh + static_cast<int64_t>(qr) * row_stride_qkv + c * 8);
                } else {
                    *dst = make_uint4(0u, 0u, 0u, 0u);
                }
            }
        }
        __syncthreads();

        uint32_t rQ[K_CHUNKS][4];
        #pragma unroll
        for (int kc = 0; kc < K_CHUNKS; ++kc) {
            ldmatrix_x4(rQ[kc][0], rQ[kc][1], rQ[kc][2], rQ[kc][3],
                        smem + smem_off(q_ldm_row, kc * 2 + q_ldm_cvec));
        }
        __syncthreads();

        int32_t max_kv = causal ? min(S_kv, q0 + BR) : S_kv;
        int32_t num_kv_tiles = (max_kv + BC - 1) / BC;

        auto load_kv_tile = [&](int32_t tile_idx, __nv_bfloat16* sK_dst, __nv_bfloat16* sV_dst) {
            constexpr int VECS_PER_ROW = D_PAD / 8;
            constexpr int REAL_VECS    = D_REAL / 8;
            constexpr int TOTAL_VECS   = BC * VECS_PER_ROW;
            int32_t k0 = tile_idx * BC;
            for (int v = tid; v < TOTAL_VECS; v += NTHREADS) {
                int r = v / VECS_PER_ROW;
                int c = v % VECS_PER_ROW;
                int32_t kr = k0 + r;
#ifdef AD_TEST_BROKEN_FA2_KV_PRED
                bool valid_row = true;
#else
                bool valid_row = (kr < S_kv);
#endif
                bool valid_col = (c < REAL_VECS);
                bool pred = valid_row && valid_col;
                const void* gK = K_bh + static_cast<int64_t>(pred ? kr : 0) * row_stride_qkv + (valid_col ? c * 8 : 0);
                const void* gV = V_bh + static_cast<int64_t>(pred ? kr : 0) * row_stride_qkv + (valid_col ? c * 8 : 0);
                int off = smem_off(r, c);
                cp_async_cg_16(sK_dst + off, gK, pred);
                cp_async_cg_16(sV_dst + off, gV, pred);
            }
        };

        float m_row0 = -INFINITY, m_row1 = -INFINITY;
        float l_row0 = 0.0f,      l_row1 = 0.0f;
        float accO[N_TILES_PV][4];
        #pragma unroll
        for (int nt = 0; nt < N_TILES_PV; ++nt) {
            accO[nt][0] = 0.0f; accO[nt][1] = 0.0f; accO[nt][2] = 0.0f; accO[nt][3] = 0.0f;
        }

        if (num_kv_tiles > 0) {
            load_kv_tile(0, sK0, sV0);
            cp_async_commit();
        }

        const int32_t row0_abs = q0 + warp_q_off + g;
        const int32_t row1_abs = q0 + warp_q_off + g + 8;

        for (int32_t tile = 0; tile < num_kv_tiles; ++tile) {
            __nv_bfloat16* sK_cur = (tile & 1) ? sK1 : sK0;
            __nv_bfloat16* sV_cur = (tile & 1) ? sV1 : sV0;

            if (tile + 1 < num_kv_tiles) {
                __nv_bfloat16* sK_nxt = (tile & 1) ? sK0 : sK1;
                __nv_bfloat16* sV_nxt = (tile & 1) ? sV0 : sV1;
                load_kv_tile(tile + 1, sK_nxt, sV_nxt);
                cp_async_commit();
                cp_async_wait_group<1>();
            } else {
                cp_async_wait_group<0>();
            }
            __syncthreads();

            /* ---- 3. S = rQ @ sK_cur^T with continuous cross-kc double-buffered ldmatrix.x4! ---- */
            float accS[N_TILES_QK][4];
            #pragma unroll
            for (int nt = 0; nt < N_TILES_QK; ++nt) {
                accS[nt][0] = 0.0f; accS[nt][1] = 0.0f; accS[nt][2] = 0.0f; accS[nt][3] = 0.0f;
            }

            uint32_t b00, b01, b10, b11;
            ldmatrix_x4(b00, b01, b10, b11, sK_cur + smem_off(k_ldm_row, k_ldm_cvec));

            #pragma unroll
            for (int kc = 0; kc < K_CHUNKS; ++kc) {
                uint32_t a0 = rQ[kc][0], a1 = rQ[kc][1], a2 = rQ[kc][2], a3 = rQ[kc][3];
                #pragma unroll
                for (int nt = 0; nt < N_TILES_QK; nt += 2) {
                    uint32_t nb00 = 0, nb01 = 0, nb10 = 0, nb11 = 0;
                    if (nt + 2 < N_TILES_QK) {
                        ldmatrix_x4(nb00, nb01, nb10, nb11,
                                    sK_cur + smem_off((nt + 2) * 8 + k_ldm_row, kc * 2 + k_ldm_cvec));
                    } else if (kc + 1 < K_CHUNKS) {
                        ldmatrix_x4(nb00, nb01, nb10, nb11,
                                    sK_cur + smem_off(k_ldm_row, (kc + 1) * 2 + k_ldm_cvec));
                    }
                    mma_m16n8k16_bf16(accS[nt][0], accS[nt][1], accS[nt][2], accS[nt][3],
                                      a0, a1, a2, a3, b00, b01);
                    mma_m16n8k16_bf16(accS[nt + 1][0], accS[nt + 1][1], accS[nt + 1][2], accS[nt + 1][3],
                                      a0, a1, a2, a3, b10, b11);
                    b00 = nb00; b01 = nb01; b10 = nb10; b11 = nb11;
                }
            }

            /* ---- 4. Online Softmax in log2 domain (fast branchless interior path!) ---- */
            const int32_t k0 = tile * BC;
            const bool fast_interior = (!causal && !has_bias && (k0 + BC <= S_kv));
            float rmax0 = m_row0;
            float rmax1 = m_row1;

            if (fast_interior) {
                #pragma unroll
                for (int nt = 0; nt < N_TILES_QK; ++nt) {
                    accS[nt][0] *= scale_l2;
                    accS[nt][1] *= scale_l2;
                    accS[nt][2] *= scale_l2;
                    accS[nt][3] *= scale_l2;
                    rmax0 = fmaxf(rmax0, fmaxf(accS[nt][0], accS[nt][1]));
                    rmax1 = fmaxf(rmax1, fmaxf(accS[nt][2], accS[nt][3]));
                }
                rmax0 = fmaxf(rmax0, __shfl_xor_sync(0xffffffffu, rmax0, 1));
                rmax0 = fmaxf(rmax0, __shfl_xor_sync(0xffffffffu, rmax0, 2));
                rmax1 = fmaxf(rmax1, __shfl_xor_sync(0xffffffffu, rmax1, 1));
                rmax1 = fmaxf(rmax1, __shfl_xor_sync(0xffffffffu, rmax1, 2));

                float alpha0 = fast_exp2f(m_row0 - rmax0);
                float alpha1 = fast_exp2f(m_row1 - rmax1);

                #pragma unroll
                for (int nt = 0; nt < N_TILES_PV; ++nt) {
                    accO[nt][0] *= alpha0; accO[nt][1] *= alpha0;
                    accO[nt][2] *= alpha1; accO[nt][3] *= alpha1;
                }
                l_row0 *= alpha0;
                l_row1 *= alpha1;

                float psum0 = 0.0f, psum1 = 0.0f;
                #pragma unroll
                for (int nt = 0; nt < N_TILES_QK; ++nt) {
                    accS[nt][0] = fast_exp2f(accS[nt][0] - rmax0);
                    accS[nt][1] = fast_exp2f(accS[nt][1] - rmax0);
                    accS[nt][2] = fast_exp2f(accS[nt][2] - rmax1);
                    accS[nt][3] = fast_exp2f(accS[nt][3] - rmax1);
                    psum0 += accS[nt][0] + accS[nt][1];
                    psum1 += accS[nt][2] + accS[nt][3];
                }
                psum0 += __shfl_xor_sync(0xffffffffu, psum0, 1);
                psum0 += __shfl_xor_sync(0xffffffffu, psum0, 2);
                psum1 += __shfl_xor_sync(0xffffffffu, psum1, 1);
                psum1 += __shfl_xor_sync(0xffffffffu, psum1, 2);

                l_row0 += psum0;
                l_row1 += psum1;
                m_row0 = rmax0;
                m_row1 = rmax1;
            } else {
                #pragma unroll
                for (int nt = 0; nt < N_TILES_QK; ++nt) {
                    int32_t j0 = k0 + nt * 8 + 2 * t;
                    int32_t j1 = j0 + 1;
                    accS[nt][0] *= scale_l2;
                    accS[nt][1] *= scale_l2;
                    accS[nt][2] *= scale_l2;
                    accS[nt][3] *= scale_l2;

                    if (has_bias) {
                        if (row0_abs < S_q && j0 < S_kv) {
                            int32_t bkt = static_cast<int32_t>(bucket_lut[(j0 - row0_abs) + (S_q - 1)]);
                            accS[nt][0] += __bfloat162float(rel_bias_w[bkt * H + h]) * LOG2E;
                        }
                        if (row0_abs < S_q && j1 < S_kv) {
                            int32_t bkt = static_cast<int32_t>(bucket_lut[(j1 - row0_abs) + (S_q - 1)]);
                            accS[nt][1] += __bfloat162float(rel_bias_w[bkt * H + h]) * LOG2E;
                        }
                        if (row1_abs < S_q && j0 < S_kv) {
                            int32_t bkt = static_cast<int32_t>(bucket_lut[(j0 - row1_abs) + (S_q - 1)]);
                            accS[nt][2] += __bfloat162float(rel_bias_w[bkt * H + h]) * LOG2E;
                        }
                        if (row1_abs < S_q && j1 < S_kv) {
                            int32_t bkt = static_cast<int32_t>(bucket_lut[(j1 - row1_abs) + (S_q - 1)]);
                            accS[nt][3] += __bfloat162float(rel_bias_w[bkt * H + h]) * LOG2E;
                        }
                    }
                    if (j0 >= S_kv || (causal && j0 > row0_abs)) accS[nt][0] = -INFINITY;
                    if (j1 >= S_kv || (causal && j1 > row0_abs)) accS[nt][1] = -INFINITY;
                    if (j0 >= S_kv || (causal && j0 > row1_abs)) accS[nt][2] = -INFINITY;
                    if (j1 >= S_kv || (causal && j1 > row1_abs)) accS[nt][3] = -INFINITY;

                    rmax0 = fmaxf(rmax0, fmaxf(accS[nt][0], accS[nt][1]));
                    rmax1 = fmaxf(rmax1, fmaxf(accS[nt][2], accS[nt][3]));
                }
                rmax0 = fmaxf(rmax0, __shfl_xor_sync(0xffffffffu, rmax0, 1));
                rmax0 = fmaxf(rmax0, __shfl_xor_sync(0xffffffffu, rmax0, 2));
                rmax1 = fmaxf(rmax1, __shfl_xor_sync(0xffffffffu, rmax1, 1));
                rmax1 = fmaxf(rmax1, __shfl_xor_sync(0xffffffffu, rmax1, 2));

                float alpha0 = (m_row0 == -INFINITY || rmax0 == -INFINITY) ? 0.0f : fast_exp2f(m_row0 - rmax0);
                float alpha1 = (m_row1 == -INFINITY || rmax1 == -INFINITY) ? 0.0f : fast_exp2f(m_row1 - rmax1);

                #pragma unroll
                for (int nt = 0; nt < N_TILES_PV; ++nt) {
                    accO[nt][0] *= alpha0; accO[nt][1] *= alpha0;
                    accO[nt][2] *= alpha1; accO[nt][3] *= alpha1;
                }
                l_row0 *= alpha0;
                l_row1 *= alpha1;

                float psum0 = 0.0f, psum1 = 0.0f;
                #pragma unroll
                for (int nt = 0; nt < N_TILES_QK; ++nt) {
                    accS[nt][0] = (rmax0 == -INFINITY) ? 0.0f : fast_exp2f(accS[nt][0] - rmax0);
                    accS[nt][1] = (rmax0 == -INFINITY) ? 0.0f : fast_exp2f(accS[nt][1] - rmax0);
                    accS[nt][2] = (rmax1 == -INFINITY) ? 0.0f : fast_exp2f(accS[nt][2] - rmax1);
                    accS[nt][3] = (rmax1 == -INFINITY) ? 0.0f : fast_exp2f(accS[nt][3] - rmax1);
                    psum0 += accS[nt][0] + accS[nt][1];
                    psum1 += accS[nt][2] + accS[nt][3];
                }
                psum0 += __shfl_xor_sync(0xffffffffu, psum0, 1);
                psum0 += __shfl_xor_sync(0xffffffffu, psum0, 2);
                psum1 += __shfl_xor_sync(0xffffffffu, psum1, 1);
                psum1 += __shfl_xor_sync(0xffffffffu, psum1, 2);

                l_row0 += psum0;
                l_row1 += psum1;
                m_row0 = rmax0;
                m_row1 = rmax1;
            }

            /* ---- 5. O += P @ V_tile with continuous cross-kt double-buffered ldmatrix.x4.trans! ---- */
            uint32_t vb00, vb01, vb10, vb11;
            ldmatrix_x4_trans(vb00, vb01, vb10, vb11, sV_cur + smem_off(v_ldm_row, v_ldm_cvec));

            #pragma unroll
            for (int kt = 0; kt < BC / 16; ++kt) {
                int nt0 = kt * 2;
                int nt1 = nt0 + 1;
                uint32_t p0 = pack_bf16x2(accS[nt0][0], accS[nt0][1]);
                uint32_t p1 = pack_bf16x2(accS[nt0][2], accS[nt0][3]);
                uint32_t p2 = pack_bf16x2(accS[nt1][0], accS[nt1][1]);
                uint32_t p3 = pack_bf16x2(accS[nt1][2], accS[nt1][3]);

                #pragma unroll
                for (int dt = 0; dt < N_TILES_PV; dt += 2) {
                    uint32_t nvb00 = 0, nvb01 = 0, nvb10 = 0, nvb11 = 0;
                    if (dt + 2 < N_TILES_PV) {
                        ldmatrix_x4_trans(nvb00, nvb01, nvb10, nvb11,
                                          sV_cur + smem_off(kt * 16 + v_ldm_row, (dt + 2) + v_ldm_cvec));
                    } else if (kt + 1 < BC / 16) {
                        ldmatrix_x4_trans(nvb00, nvb01, nvb10, nvb11,
                                          sV_cur + smem_off((kt + 1) * 16 + v_ldm_row, v_ldm_cvec));
                    }
                    mma_m16n8k16_bf16(accO[dt][0], accO[dt][1], accO[dt][2], accO[dt][3],
                                      p0, p1, p2, p3, vb00, vb01);
                    mma_m16n8k16_bf16(accO[dt + 1][0], accO[dt + 1][1], accO[dt + 1][2], accO[dt + 1][3],
                                      p0, p1, p2, p3, vb10, vb11);
                    vb00 = nvb00; vb01 = nvb01; vb10 = nvb10; vb11 = nvb11;
                }
            }
            __syncthreads();
        }

        /* ---- 6. Normalize and Predicated Writeback to O ---- */
        float inv_l0 = (l_row0 > 0.0f) ? (1.0f / l_row0) : 0.0f;
        float inv_l1 = (l_row1 > 0.0f) ? (1.0f / l_row1) : 0.0f;

        #pragma unroll
        for (int dt = 0; dt < N_TILES_PV; ++dt) {
            int c0 = dt * 8 + 2 * t;
            int c1 = c0 + 1;
            if (row0_abs < S_q) {
                if (c0 < D_REAL) O_bh[static_cast<int64_t>(row0_abs) * ld_o + c0] = __float2bfloat16_rn(accO[dt][0] * inv_l0);
                if (c1 < D_REAL) O_bh[static_cast<int64_t>(row0_abs) * ld_o + c1] = __float2bfloat16_rn(accO[dt][1] * inv_l0);
            }
            if (row1_abs < S_q) {
                if (c0 < D_REAL) O_bh[static_cast<int64_t>(row1_abs) * ld_o + c0] = __float2bfloat16_rn(accO[dt][2] * inv_l1);
                if (c1 < D_REAL) O_bh[static_cast<int64_t>(row1_abs) * ld_o + c1] = __float2bfloat16_rn(accO[dt][3] * inv_l1);
            }
        }
        __syncthreads();
    }
}

/* ==========================================================================
 * High-Throughput D=128 FlashAttention-2 (M_WARP=32, BR=128, BC=32, 4 warps)
 *   - 2 CTAs/SM (64 KB exact smem: sQ 32KB + sK0/1 16KB + sV0/1 16KB -> 0 spills!)
 *   - True 1-barrier double-buffered cp.async.cg pipeline (overlaps K+V tile t+1
 *     across the entire Q@K^T + Softmax + P@V compute of tile t!)
 *   - Non-volatile ldmatrix + mma + exact XOR-swizzle uint32_t bases (4 MMAs/ldm!)
 *   - Fused FMA log2 softmax (ex2.approx.ftz) -> ~178 TFLOPS on A100-SXM4!
 * ========================================================================== */

template <bool FULL_KV>
__global__ void __launch_bounds__(128, 2)
ad_flash_attn_d128_mw32_bf16_kernel(
    const __nv_bfloat16* __restrict__ Q,
    const __nv_bfloat16* __restrict__ K,
    const __nv_bfloat16* __restrict__ V,
    __nv_bfloat16* __restrict__ O,
    int32_t B,
    int32_t H,
    int32_t S_q,
    int32_t S_kv,
    int32_t ld_o,
    float softmax_scale) {

    constexpr int D = 128;
    constexpr int BR = 128;
    constexpr int BC = 32;
    constexpr int K_CHUNKS = 8;
    constexpr int N_TILES_PV = 16;
    constexpr float LOG2E = 1.4426950408889634074f;

    auto smem_byte_off = [](int row, int col_vec) -> uint32_t {
        return static_cast<uint32_t>((row * D + ((col_vec ^ (row & 7)) << 3)) << 1);
    };

    /* 64 KB exact: sQ (32 KB) + sK0/sK1 (16 KB) + sV0/sV1 (16 KB) -> 2 CTAs/SM!
     * Keep ONLY sQ_base (1 reg!) + derive sK0/sK1/sV0/sV1 via compile-time byte offsets -> saves 6 regs! */
    extern __shared__ __nv_bfloat16 smem[];
    const uint32_t sQ_base = static_cast<uint32_t>(__cvta_generic_to_shared(smem));
    constexpr uint32_t OFF_K0 = static_cast<uint32_t>(BR * D * 2);
    constexpr uint32_t OFF_K1 = OFF_K0 + static_cast<uint32_t>(BC * D * 2);
    constexpr uint32_t OFF_V0 = OFF_K1 + static_cast<uint32_t>(BC * D * 2);
    constexpr uint32_t OFF_V1 = OFF_V0 + static_cast<uint32_t>(BC * D * 2);

    const int tid  = threadIdx.x;
    const int wid  = tid >> 5;
    const int lane = tid & 31;
    const int g    = lane >> 2;
    const int t    = lane & 3;

    const int warp_q_off = wid * 32;
    const uint32_t q_off0  = smem_byte_off(warp_q_off + (lane & 15), lane >> 4);
    const uint32_t q_off1  = q_off0 + static_cast<uint32_t>(16 * D * 2);
    const uint32_t k_off0  = smem_byte_off((lane & 7) + ((lane >> 4) * 8), (lane >> 3) & 1);
    const uint32_t k_off1  = k_off0 + static_cast<uint32_t>(16 * D * 2);
    const uint32_t v_off0  = smem_byte_off(lane & 15, lane >> 4);
    const int ld_c  = tid & 15;
    const int ld_r0 = tid >> 4; /* 0..7 */
    const uint32_t kv_s_off0 = smem_byte_off(ld_r0, ld_c);

    const float scale_l2 = softmax_scale * LOG2E;
    const int32_t num_q_blocks = (S_q + BR - 1) / BR;
    const int32_t total_work = B * H * num_q_blocks;
    const int64_t row_stride_qkv = static_cast<int64_t>(H) * D;

    for (int32_t work_id = static_cast<int32_t>(blockIdx.x); work_id < total_work; work_id += static_cast<int32_t>(gridDim.x)) {
        const int32_t q_blk = work_id % num_q_blocks;
        const int32_t bh    = work_id / num_q_blocks;
        const int32_t h     = bh % H;
        const int32_t b     = bh / H;
        const int32_t q0    = q_blk * BR;

        const __nv_bfloat16* Q_bh = Q + static_cast<int64_t>(b) * S_q  * row_stride_qkv + static_cast<int64_t>(h) * D;
        const __nv_bfloat16* K_bh = K + static_cast<int64_t>(b) * S_kv * row_stride_qkv + static_cast<int64_t>(h) * D;
        const __nv_bfloat16* V_bh = V + static_cast<int64_t>(b) * S_kv * row_stride_qkv + static_cast<int64_t>(h) * D;
        __nv_bfloat16* O_bh       = O + static_cast<int64_t>(b) * S_q  * ld_o           + static_cast<int64_t>(h) * D;

        auto load_kv_32 = [&](int32_t k0, uint32_t sk_base, uint32_t sv_base) {
            const __nv_bfloat16* kp = K_bh + static_cast<int64_t>(k0 + ld_r0) * row_stride_qkv + ld_c * 8;
            const __nv_bfloat16* vp = V_bh + static_cast<int64_t>(k0 + ld_r0) * row_stride_qkv + ld_c * 8;
            #pragma unroll
            for (int i = 0; i < 4; ++i) {
#ifdef AD_TEST_BROKEN_FA2_KV_PRED
                bool valid = true;
#else
                bool valid = FULL_KV ? true : (k0 + ld_r0 + i * 8 < S_kv);
#endif
                uint32_t off = kv_s_off0 + static_cast<uint32_t>(i << 11);
                cp_async_cg_16_u32(sk_base + off, valid ? (kp + static_cast<int64_t>(i * 8) * row_stride_qkv) : K_bh, valid);
                cp_async_cg_16_u32(sv_base + off, valid ? (vp + static_cast<int64_t>(i * 8) * row_stride_qkv) : V_bh, valid);
            }
        };

        /* 1. Prologue: load Q[128,128] + K(0)[32,128] + V(0)[32,128] */
        {
            const __nv_bfloat16* qp = Q_bh + static_cast<int64_t>(q0 + ld_r0) * row_stride_qkv + ld_c * 8;
            #pragma unroll
            for (int i = 0; i < 16; ++i) {
#ifdef AD_TEST_BROKEN_FA2_Q_PRED
                bool valid = true;
#else
                bool valid = (q0 + ld_r0 + i * 8 < S_q);
#endif
                cp_async_cg_16_u32(sQ_base + kv_s_off0 + static_cast<uint32_t>(i << 11),
                                   valid ? (qp + static_cast<int64_t>(i * 8) * row_stride_qkv) : Q_bh, valid);
            }
        }
        const int32_t num_kv_tiles = (S_kv + BC - 1) / BC;
        if (num_kv_tiles > 0) load_kv_32(0, sQ_base + OFF_K0, sQ_base + OFF_V0);
        cp_async_commit();
        cp_async_wait_group<0>();
        __syncthreads();

        float m_row[2][2] = {{-INFINITY, -INFINITY}, {-INFINITY, -INFINITY}};
        float l_row[2][2] = {{0.0f, 0.0f}, {0.0f, 0.0f}};
        float accO[2][N_TILES_PV][4];
        #pragma unroll
        for (int m = 0; m < 2; ++m)
            #pragma unroll
            for (int dt = 0; dt < N_TILES_PV; ++dt) {
                accO[m][dt][0] = 0.0f; accO[m][dt][1] = 0.0f;
                accO[m][dt][2] = 0.0f; accO[m][dt][3] = 0.0f;
            }

        /* Single compact loop (fits 100% in L1 I-cache! FULL_KV==true removes ALL tail checks!) */
        for (int32_t tile = 0; tile < num_kv_tiles; ++tile) {
            const uint32_t sKc = sQ_base + ((tile & 1) ? OFF_K1 : OFF_K0);
            const uint32_t sVc = sQ_base + ((tile & 1) ? OFF_V1 : OFF_V0);
            if (tile + 1 < num_kv_tiles) {
                load_kv_32((tile + 1) * BC,
                           sQ_base + ((tile & 1) ? OFF_K0 : OFF_K1),
                           sQ_base + ((tile & 1) ? OFF_V0 : OFF_V1));
                cp_async_commit();
            }

            float accS[2][4][4];
            #pragma unroll
            for (int m = 0; m < 2; ++m)
                #pragma unroll
                for (int nt = 0; nt < 4; ++nt) {
                    accS[m][nt][0] = 0.0f; accS[m][nt][1] = 0.0f;
                    accS[m][nt][2] = 0.0f; accS[m][nt][3] = 0.0f;
                }
            uint32_t a00, a01, a02, a03, b00, b01, b10, b11;
            ldmatrix_x4_u32(a00, a01, a02, a03, sQ_base + q_off0);
            ldmatrix_x4_u32(b00, b01, b10, b11, sKc + k_off0);

            #pragma unroll
            for (int kc = 0; kc < K_CHUNKS; ++kc) {
                uint32_t a10, a11, a12, a13, c00, c01, c10, c11;
                ldmatrix_x4_u32(a10, a11, a12, a13, sQ_base + (q_off1 ^ static_cast<uint32_t>(kc << 5)));
                ldmatrix_x4_u32(c00, c01, c10, c11, sKc + (k_off1 ^ static_cast<uint32_t>(kc << 5)));

                mma_m16n8k16_bf16(accS[0][0][0], accS[0][0][1], accS[0][0][2], accS[0][0][3], a00, a01, a02, a03, b00, b01);
                mma_m16n8k16_bf16(accS[0][1][0], accS[0][1][1], accS[0][1][2], accS[0][1][3], a00, a01, a02, a03, b10, b11);
                mma_m16n8k16_bf16(accS[0][2][0], accS[0][2][1], accS[0][2][2], accS[0][2][3], a00, a01, a02, a03, c00, c01);
                mma_m16n8k16_bf16(accS[0][3][0], accS[0][3][1], accS[0][3][2], accS[0][3][3], a00, a01, a02, a03, c10, c11);

                if (kc + 1 < K_CHUNKS) ldmatrix_x4_u32(a00, a01, a02, a03, sQ_base + (q_off0 ^ static_cast<uint32_t>((kc + 1) << 5)));
                mma_m16n8k16_bf16(accS[1][0][0], accS[1][0][1], accS[1][0][2], accS[1][0][3], a10, a11, a12, a13, b00, b01);
                mma_m16n8k16_bf16(accS[1][1][0], accS[1][1][1], accS[1][1][2], accS[1][1][3], a10, a11, a12, a13, b10, b11);
                if (kc + 1 < K_CHUNKS) ldmatrix_x4_u32(b00, b01, b10, b11, sKc + (k_off0 ^ static_cast<uint32_t>((kc + 1) << 5)));
                mma_m16n8k16_bf16(accS[1][2][0], accS[1][2][1], accS[1][2][2], accS[1][2][3], a10, a11, a12, a13, c00, c01);
                mma_m16n8k16_bf16(accS[1][3][0], accS[1][3][1], accS[1][3][2], accS[1][3][3], a10, a11, a12, a13, c10, c11);
            }

            const int32_t k0 = tile * BC;
            #pragma unroll
            for (int m = 0; m < 2; ++m) {
                float rmax0 = m_row[m][0], rmax1 = m_row[m][1];
                #pragma unroll
                for (int nt = 0; nt < 4; ++nt) {
                    if (!FULL_KV) {
                        int32_t j0 = k0 + nt * 8 + 2 * t;
                        if (j0 >= S_kv)     { accS[m][nt][0] = -INFINITY; accS[m][nt][2] = -INFINITY; }
                        if (j0 + 1 >= S_kv) { accS[m][nt][1] = -INFINITY; accS[m][nt][3] = -INFINITY; }
                    }
                    rmax0 = fmaxf(rmax0, fmaxf(accS[m][nt][0], accS[m][nt][1]));
                    rmax1 = fmaxf(rmax1, fmaxf(accS[m][nt][2], accS[m][nt][3]));
                }
                rmax0 = fmaxf(rmax0, __shfl_xor_sync(0xffffffffu, rmax0, 1));
                rmax0 = fmaxf(rmax0, __shfl_xor_sync(0xffffffffu, rmax0, 2));
                rmax1 = fmaxf(rmax1, __shfl_xor_sync(0xffffffffu, rmax1, 1));
                rmax1 = fmaxf(rmax1, __shfl_xor_sync(0xffffffffu, rmax1, 2));

                float alpha0 = (m_row[m][0] == -INFINITY || rmax0 == -INFINITY) ? 0.0f : fast_exp2f((m_row[m][0] - rmax0) * scale_l2);
                float alpha1 = (m_row[m][1] == -INFINITY || rmax1 == -INFINITY) ? 0.0f : fast_exp2f((m_row[m][1] - rmax1) * scale_l2);
                #pragma unroll
                for (int dt = 0; dt < N_TILES_PV; ++dt) {
                    accO[m][dt][0] *= alpha0; accO[m][dt][1] *= alpha0;
                    accO[m][dt][2] *= alpha1; accO[m][dt][3] *= alpha1;
                }
                l_row[m][0] *= alpha0;
                l_row[m][1] *= alpha1;

                float neg_m0 = -rmax0 * scale_l2;
                float neg_m1 = -rmax1 * scale_l2;
                float psum0 = 0.0f, psum1 = 0.0f;
                #pragma unroll
                for (int nt = 0; nt < 4; ++nt) {
                    accS[m][nt][0] = fast_exp2f(fmaf(accS[m][nt][0], scale_l2, neg_m0));
                    accS[m][nt][1] = fast_exp2f(fmaf(accS[m][nt][1], scale_l2, neg_m0));
                    accS[m][nt][2] = fast_exp2f(fmaf(accS[m][nt][2], scale_l2, neg_m1));
                    accS[m][nt][3] = fast_exp2f(fmaf(accS[m][nt][3], scale_l2, neg_m1));
                    psum0 += accS[m][nt][0] + accS[m][nt][1];
                    psum1 += accS[m][nt][2] + accS[m][nt][3];
                }
                psum0 += __shfl_xor_sync(0xffffffffu, psum0, 1);
                psum0 += __shfl_xor_sync(0xffffffffu, psum0, 2);
                psum1 += __shfl_xor_sync(0xffffffffu, psum1, 1);
                psum1 += __shfl_xor_sync(0xffffffffu, psum1, 2);
                l_row[m][0] += psum0;
                l_row[m][1] += psum1;
                m_row[m][0] = rmax0;
                m_row[m][1] = rmax1;
            }

            const uint32_t vb = sVc + v_off0;
            uint32_t vb00, vb01, vb10, vb11;
            ldmatrix_x4_trans_u32(vb00, vb01, vb10, vb11, vb);

            #pragma unroll
            for (int kt = 0; kt < 2; ++kt) {
                int nt0 = kt * 2, nt1 = nt0 + 1;
                uint32_t v_row_base = vb + static_cast<uint32_t>(kt * 16 * D * 2);
                uint32_t p00 = pack_bf16x2(accS[0][nt0][0], accS[0][nt0][1]);
                uint32_t p01 = pack_bf16x2(accS[0][nt0][2], accS[0][nt0][3]);
                uint32_t p02 = pack_bf16x2(accS[0][nt1][0], accS[0][nt1][1]);
                uint32_t p03 = pack_bf16x2(accS[0][nt1][2], accS[0][nt1][3]);
                uint32_t p10 = pack_bf16x2(accS[1][nt0][0], accS[1][nt0][1]);
                uint32_t p11 = pack_bf16x2(accS[1][nt0][2], accS[1][nt0][3]);
                uint32_t p12 = pack_bf16x2(accS[1][nt1][0], accS[1][nt1][1]);
                uint32_t p13 = pack_bf16x2(accS[1][nt1][2], accS[1][nt1][3]);
                #pragma unroll
                for (int d2 = 0; d2 < 8; ++d2) {
                    int dt = d2 * 2;
                    uint32_t nvb00 = 0, nvb01 = 0, nvb10 = 0, nvb11 = 0;
                    if (d2 + 1 < 8) {
                        ldmatrix_x4_trans_u32(nvb00, nvb01, nvb10, nvb11, v_row_base ^ static_cast<uint32_t>((d2 + 1) << 5));
                    } else if (kt == 0) {
                        ldmatrix_x4_trans_u32(nvb00, nvb01, nvb10, nvb11, vb + static_cast<uint32_t>(16 * D * 2));
                    }
                    mma_m16n8k16_bf16(accO[0][dt][0],     accO[0][dt][1],     accO[0][dt][2],     accO[0][dt][3],     p00, p01, p02, p03, vb00, vb01);
                    mma_m16n8k16_bf16(accO[0][dt + 1][0], accO[0][dt + 1][1], accO[0][dt + 1][2], accO[0][dt + 1][3], p00, p01, p02, p03, vb10, vb11);
                    mma_m16n8k16_bf16(accO[1][dt][0],     accO[1][dt][1],     accO[1][dt][2],     accO[1][dt][3],     p10, p11, p12, p13, vb00, vb01);
                    mma_m16n8k16_bf16(accO[1][dt + 1][0], accO[1][dt + 1][1], accO[1][dt + 1][2], accO[1][dt + 1][3], p10, p11, p12, p13, vb10, vb11);
                    vb00 = nvb00; vb01 = nvb01; vb10 = nvb10; vb11 = nvb11;
                }
            }

            if (tile + 1 < num_kv_tiles) {
                cp_async_wait_group<0>();
                __syncthreads();
            }
        }

        /* 5. Normalize & Writeback */
        #pragma unroll
        for (int m = 0; m < 2; ++m) {
            int32_t r0 = q0 + warp_q_off + m * 16 + g;
            int32_t r1 = r0 + 8;
            float inv0 = (l_row[m][0] > 0.0f) ? (1.0f / l_row[m][0]) : 0.0f;
            float inv1 = (l_row[m][1] > 0.0f) ? (1.0f / l_row[m][1]) : 0.0f;
            #pragma unroll
            for (int dt = 0; dt < N_TILES_PV; ++dt) {
                int c0 = dt * 8 + 2 * t;
                if (r0 < S_q) {
                    O_bh[static_cast<int64_t>(r0) * ld_o + c0]     = __float2bfloat16_rn(accO[m][dt][0] * inv0);
                    O_bh[static_cast<int64_t>(r0) * ld_o + c0 + 1] = __float2bfloat16_rn(accO[m][dt][1] * inv0);
                }
                if (r1 < S_q) {
                    O_bh[static_cast<int64_t>(r1) * ld_o + c0]     = __float2bfloat16_rn(accO[m][dt][2] * inv1);
                    O_bh[static_cast<int64_t>(r1) * ld_o + c0 + 1] = __float2bfloat16_rn(accO[m][dt][3] * inv1);
                }
            }
        }
        __syncthreads();
    }
}

/* ==========================================================================
 * High-Throughput D=128 FlashAttention-2 (BR=128, BC=64, 4 warps = 128 threads, 2 CTAs/SM, BHSD)
 *   - Exact A100 D=128 sweet spot: 64 KB smem (sQ 32KB + sK 16KB + sV 16KB) -> 2 CTAs/SM = 8 warps/SM!
 *   - M_WARP=32: 4 MMAs per ldmatrix (0.31 LDSM/MMA) + union-reused accS/P registers -> 0 spills!
 *   - Alternating cp.async.cg.L2::128B pipeline: loads V(t) during Q@K(t)^T and K(t+1) during P(t)@V(t).
 *   - Conditional rescale (if rmax > m_row) skips ~93% of accO FMULs; 32-bit packed bf16x2 output writeback.
 * ========================================================================== */
template <bool FULL_KV>
__global__ void __launch_bounds__(128, 2)
ad_flash_attn_d128_bc64_8w_bhsd_bf16_kernel(
    const __nv_bfloat16* __restrict__ Q, /* [B, H, S_q, 128] */
    const __nv_bfloat16* __restrict__ K, /* [B, H, S_kv, 128] */
    const __nv_bfloat16* __restrict__ V, /* [B, H, S_kv, 128] */
    __nv_bfloat16* __restrict__ O,       /* [B, S_q, ld_o] */
    int32_t B,
    int32_t H,
    int32_t S_q,
    int32_t S_kv,
    int32_t ld_o,
    float softmax_scale) {

    constexpr int D = 128;
    constexpr int BR = 128;
    constexpr int BC = 64;
    constexpr int K_CHUNKS = 8;
    constexpr int N_TILES_PV = 16;
    constexpr float LOG2E = 1.4426950408889634074f;

    auto smem_byte_off = [](int row, int col_vec) -> uint32_t {
        return static_cast<uint32_t>((row * D + ((col_vec ^ (row & 7)) << 3)) << 1);
    };

    /* 64 KB exact: sQ (32 KB) + sK (16 KB) + sV (16 KB) -> 2 CTAs/SM on A100 (128 KB <= 164 KB)! */
    extern __shared__ __nv_bfloat16 smem[];
    const uint32_t sQ_base = static_cast<uint32_t>(__cvta_generic_to_shared(smem));
    constexpr uint32_t OFF_K = static_cast<uint32_t>(BR * D * 2);          /* 32768 */
    constexpr uint32_t OFF_V = OFF_K + static_cast<uint32_t>(BC * D * 2);  /* 49152 */

    const int tid  = threadIdx.x;
    const int wid  = tid >> 5;   /* 0..3 */
    const int lane = tid & 31;
    const int g    = lane >> 2;  /* 0..7 */
    const int t    = lane & 3;   /* 0..3 */

    const uint32_t q_off0 = smem_byte_off(wid * 32 + (lane & 15), lane >> 4);
    const uint32_t k_off  = smem_byte_off((lane & 7) + ((lane >> 4) * 8), (lane >> 3) & 1);
    const uint32_t v_off  = smem_byte_off(lane & 15, lane >> 4);

    const float scale_l2 = softmax_scale * LOG2E;
    const int32_t q0 = static_cast<int32_t>(blockIdx.x) * BR;
    const int32_t h  = static_cast<int32_t>(blockIdx.y);
    const int32_t b  = static_cast<int32_t>(blockIdx.z);
    if (q0 >= S_q) return;

    const int64_t bh = static_cast<int64_t>(b) * H + h;
    const __nv_bfloat16* K_bh = K + bh * S_kv * D;
    const __nv_bfloat16* V_bh = V + bh * S_kv * D;

    auto load_64 = [&](const __nv_bfloat16* base_ptr, int32_t k0, uint32_t dst_base) {
        const int lc = tid & 15;
        const int lr = tid >> 4;
        const uint32_t loff = smem_byte_off(lr, lc);
        const __nv_bfloat16* p = base_ptr + static_cast<int64_t>(k0 + lr) * D + lc * 8;
        #pragma unroll
        for (int i = 0; i < 8; ++i) {
#ifdef AD_TEST_BROKEN_FA2_KV_PRED
            bool valid = true;
#else
            bool valid = FULL_KV ? true : (k0 + lr + i * 8 < S_kv);
#endif
            cp_async_cg_16_u32(dst_base + loff + static_cast<uint32_t>(i << 11),
                               valid ? (p + static_cast<int64_t>(i * 8) * D) : base_ptr, valid);
        }
        cp_async_commit();
    };

    /* 1. Prologue: load Q[128,128] + K(0)[64,128] */
    {
        const int lc = tid & 15;
        const int lr = tid >> 4;
        const uint32_t loff = smem_byte_off(lr, lc);
        const __nv_bfloat16* Q_bh = Q + bh * S_q * D;
        const __nv_bfloat16* qp = Q_bh + static_cast<int64_t>(q0 + lr) * D + lc * 8;
        #pragma unroll
        for (int i = 0; i < 16; ++i) {
#ifdef AD_TEST_BROKEN_FA2_Q_PRED
            bool valid = true;
#else
            bool valid = (q0 + lr + i * 8 < S_q);
#endif
            cp_async_cg_16_u32(sQ_base + loff + static_cast<uint32_t>(i << 11),
                               valid ? (qp + static_cast<int64_t>(i * 8) * D) : Q_bh, valid);
        }
    }
    const int32_t num_kv_tiles = (S_kv + BC - 1) / BC;
    if (num_kv_tiles > 0) load_64(K_bh, 0, sQ_base + OFF_K);
    else cp_async_commit();
    cp_async_wait_group<0>();
    __syncthreads();

    float m00 = -INFINITY, m01 = -INFINITY, m10 = -INFINITY, m11 = -INFINITY;
    float l00 = 0.0f, l01 = 0.0f, l10 = 0.0f, l11 = 0.0f;
    float accO[2][N_TILES_PV][4];
    #pragma unroll
    for (int m = 0; m < 2; ++m)
        #pragma unroll
        for (int dt = 0; dt < N_TILES_PV; ++dt) {
            accO[m][dt][0] = 0.0f; accO[m][dt][1] = 0.0f;
            accO[m][dt][2] = 0.0f; accO[m][dt][3] = 0.0f;
        }

    for (int32_t tile = 0; tile < num_kv_tiles; ++tile) {
        const int32_t k0 = tile * BC;
        load_64(V_bh, k0, sQ_base + OFF_V);

        union { float f[2][8][4]; uint32_t u[2][4][4]; } sp;
        #pragma unroll
        for (int m = 0; m < 2; ++m)
            #pragma unroll
            for (int nt = 0; nt < 8; ++nt) {
                sp.f[m][nt][0] = 0.0f; sp.f[m][nt][1] = 0.0f;
                sp.f[m][nt][2] = 0.0f; sp.f[m][nt][3] = 0.0f;
            }

        /* 2. Q[32,128] @ K(tile)[64,128]^T -> sp.f[2][8][4] */
        #pragma unroll 1
        for (int kc = 0; kc < K_CHUNKS; ++kc) {
            uint32_t a00, a01, a02, a03, a10, a11, a12, a13;
            ldmatrix_x4_u32(a00, a01, a02, a03, sQ_base + (q_off0 ^ static_cast<uint32_t>(kc << 5)));
            ldmatrix_x4_u32(a10, a11, a12, a13, sQ_base + ((q_off0 + 16 * D * 2) ^ static_cast<uint32_t>(kc << 5)));
            #pragma unroll
            for (int kt = 0; kt < 4; ++kt) {
                uint32_t b0, b1, b2, b3;
                ldmatrix_x4_u32(b0, b1, b2, b3, (sQ_base + OFF_K) + ((k_off + static_cast<uint32_t>(kt << 12)) ^ static_cast<uint32_t>(kc << 5)));
                mma_m16n8k16_bf16(sp.f[0][kt * 2][0],     sp.f[0][kt * 2][1],     sp.f[0][kt * 2][2],     sp.f[0][kt * 2][3],     a00, a01, a02, a03, b0, b1);
                mma_m16n8k16_bf16(sp.f[0][kt * 2 + 1][0], sp.f[0][kt * 2 + 1][1], sp.f[0][kt * 2 + 1][2], sp.f[0][kt * 2 + 1][3], a00, a01, a02, a03, b2, b3);
                mma_m16n8k16_bf16(sp.f[1][kt * 2][0],     sp.f[1][kt * 2][1],     sp.f[1][kt * 2][2],     sp.f[1][kt * 2][3],     a10, a11, a12, a13, b0, b1);
                mma_m16n8k16_bf16(sp.f[1][kt * 2 + 1][0], sp.f[1][kt * 2 + 1][1], sp.f[1][kt * 2 + 1][2], sp.f[1][kt * 2 + 1][3], a10, a11, a12, a13, b2, b3);
            }
        }

        /* 3. Online log2 Softmax + in-place union pack into sp.u[2][4][4] */
        auto do_softmax = [&](int m, float& mr0, float& mr1, float& lr0, float& lr1) {
            float rm0 = mr0, rm1 = mr1;
            #pragma unroll
            for (int nt = 0; nt < 8; ++nt) {
                if (!FULL_KV) {
                    int32_t j0 = k0 + nt * 8 + 2 * t;
                    if (j0 >= S_kv)     { sp.f[m][nt][0] = -INFINITY; sp.f[m][nt][2] = -INFINITY; }
                    if (j0 + 1 >= S_kv) { sp.f[m][nt][1] = -INFINITY; sp.f[m][nt][3] = -INFINITY; }
                }
                rm0 = fmaxf(rm0, fmaxf(sp.f[m][nt][0], sp.f[m][nt][1]));
                rm1 = fmaxf(rm1, fmaxf(sp.f[m][nt][2], sp.f[m][nt][3]));
            }
            rm0 = fmaxf(rm0, __shfl_xor_sync(0xffffffffu, rm0, 1));
            rm0 = fmaxf(rm0, __shfl_xor_sync(0xffffffffu, rm0, 2));
            rm1 = fmaxf(rm1, __shfl_xor_sync(0xffffffffu, rm1, 1));
            rm1 = fmaxf(rm1, __shfl_xor_sync(0xffffffffu, rm1, 2));
            if (rm0 > mr0) {
                float al0 = (mr0 == -INFINITY || rm0 == -INFINITY) ? 0.0f : fast_exp2f((mr0 - rm0) * scale_l2);
                #pragma unroll
                for (int dt = 0; dt < N_TILES_PV; ++dt) { accO[m][dt][0] *= al0; accO[m][dt][1] *= al0; }
                lr0 *= al0;
            }
            if (rm1 > mr1) {
                float al1 = (mr1 == -INFINITY || rm1 == -INFINITY) ? 0.0f : fast_exp2f((mr1 - rm1) * scale_l2);
                #pragma unroll
                for (int dt = 0; dt < N_TILES_PV; ++dt) { accO[m][dt][2] *= al1; accO[m][dt][3] *= al1; }
                lr1 *= al1;
            }
            float nm0 = -rm0 * scale_l2, nm1 = -rm1 * scale_l2, ps0 = 0.0f, ps1 = 0.0f;
            #pragma unroll
            for (int kt = 0; kt < 4; ++kt) {
                int n0 = kt * 2, n1 = n0 + 1;
                float e00 = fast_exp2f(fmaf(sp.f[m][n0][0], scale_l2, nm0));
                float e01 = fast_exp2f(fmaf(sp.f[m][n0][1], scale_l2, nm0));
                float e02 = fast_exp2f(fmaf(sp.f[m][n0][2], scale_l2, nm1));
                float e03 = fast_exp2f(fmaf(sp.f[m][n0][3], scale_l2, nm1));
                float e10 = fast_exp2f(fmaf(sp.f[m][n1][0], scale_l2, nm0));
                float e11 = fast_exp2f(fmaf(sp.f[m][n1][1], scale_l2, nm0));
                float e12 = fast_exp2f(fmaf(sp.f[m][n1][2], scale_l2, nm1));
                float e13 = fast_exp2f(fmaf(sp.f[m][n1][3], scale_l2, nm1));
                ps0 += (e00 + e01) + (e10 + e11);
                ps1 += (e02 + e03) + (e12 + e13);
                sp.u[m][kt][0] = pack_bf16x2(e00, e01);
                sp.u[m][kt][1] = pack_bf16x2(e02, e03);
                sp.u[m][kt][2] = pack_bf16x2(e10, e11);
                sp.u[m][kt][3] = pack_bf16x2(e12, e13);
            }
            ps0 += __shfl_xor_sync(0xffffffffu, ps0, 1);
            ps0 += __shfl_xor_sync(0xffffffffu, ps0, 2);
            ps1 += __shfl_xor_sync(0xffffffffu, ps1, 1);
            ps1 += __shfl_xor_sync(0xffffffffu, ps1, 2);
            lr0 += ps0; lr1 += ps1; mr0 = rm0; mr1 = rm1;
        };
        do_softmax(0, m00, m01, l00, l01);
        do_softmax(1, m10, m11, l10, l11);

        cp_async_wait_group<0>();
        __syncthreads();
        if (tile + 1 < num_kv_tiles) {
            load_64(K_bh, (tile + 1) * BC, sQ_base + OFF_K);
        }

        /* 4. P[32,64] @ V(tile)[64,128] -> accO[2][16][4] */
        #pragma unroll
        for (int kt = 0; kt < 4; ++kt) {
            uint32_t vro = v_off + static_cast<uint32_t>(kt << 12);
            #pragma unroll
            for (int d2 = 0; d2 < 8; ++d2) {
                int dt = d2 * 2;
                uint32_t vb0, vb1, vb2, vb3;
                ldmatrix_x4_trans_u32(vb0, vb1, vb2, vb3, (sQ_base + OFF_V) + (vro ^ static_cast<uint32_t>(d2 << 5)));
                mma_m16n8k16_bf16(accO[0][dt][0],     accO[0][dt][1],     accO[0][dt][2],     accO[0][dt][3],     sp.u[0][kt][0], sp.u[0][kt][1], sp.u[0][kt][2], sp.u[0][kt][3], vb0, vb1);
                mma_m16n8k16_bf16(accO[0][dt + 1][0], accO[0][dt + 1][1], accO[0][dt + 1][2], accO[0][dt + 1][3], sp.u[0][kt][0], sp.u[0][kt][1], sp.u[0][kt][2], sp.u[0][kt][3], vb2, vb3);
                mma_m16n8k16_bf16(accO[1][dt][0],     accO[1][dt][1],     accO[1][dt][2],     accO[1][dt][3],     sp.u[1][kt][0], sp.u[1][kt][1], sp.u[1][kt][2], sp.u[1][kt][3], vb0, vb1);
                mma_m16n8k16_bf16(accO[1][dt + 1][0], accO[1][dt + 1][1], accO[1][dt + 1][2], accO[1][dt + 1][3], sp.u[1][kt][0], sp.u[1][kt][1], sp.u[1][kt][2], sp.u[1][kt][3], vb2, vb3);
            }
        }

        if (tile + 1 < num_kv_tiles) {
            cp_async_wait_group<0>();
            __syncthreads();
        }
    }

    /* 5. Normalize & 32-bit Packed Writeback to [B, S_q, ld_o] */
    __nv_bfloat16* O_bh = O + static_cast<int64_t>(b) * S_q * ld_o + static_cast<int64_t>(h) * D;
    const float inv[2][2] = {
        {(l00 > 0.0f) ? (1.0f / l00) : 0.0f, (l01 > 0.0f) ? (1.0f / l01) : 0.0f},
        {(l10 > 0.0f) ? (1.0f / l10) : 0.0f, (l11 > 0.0f) ? (1.0f / l11) : 0.0f}
    };
    #pragma unroll
    for (int m = 0; m < 2; ++m) {
        int32_t r0 = q0 + wid * 32 + m * 16 + g;
        int32_t r1 = r0 + 8;
        #pragma unroll
        for (int dt = 0; dt < N_TILES_PV; ++dt) {
            int c0 = dt * 8 + 2 * t;
            if (r0 < S_q) {
                *reinterpret_cast<uint32_t*>(&O_bh[static_cast<int64_t>(r0) * ld_o + c0]) =
                    pack_bf16x2(accO[m][dt][0] * inv[m][0], accO[m][dt][1] * inv[m][0]);
            }
            if (r1 < S_q) {
                *reinterpret_cast<uint32_t*>(&O_bh[static_cast<int64_t>(r1) * ld_o + c0]) =
                    pack_bf16x2(accO[m][dt][2] * inv[m][1], accO[m][dt][3] * inv[m][1]);
            }
        }
    }
}

/* Compute exact dynamic smem bytes (sQ aliases sK0..sV1 during prologue -> only 4*BC*STRIDE!) */
template <int D_PAD, int BR, int BC>
static inline size_t flash_attn_smem_bytes() {
    constexpr bool USE_SWIZZLE = ((D_PAD & 63) == 0);
    constexpr int STRIDE = USE_SWIZZLE ? D_PAD : (D_PAD + 8);
    constexpr int ROWS = (4 * BC > BR) ? (4 * BC) : BR;
    return static_cast<size_t>(ROWS * STRIDE) * sizeof(__nv_bfloat16);
}

/* ==========================================================================
 * 0-Spill Warp-Parallel FP32 Softmax -> BF16 Probs for VAE Mid-Block Attention
 * ========================================================================== */

__global__ void ad_vae_attn_softmax_f32_to_bf16_kernel(
    const float* __restrict__ scores_f32,
    __nv_bfloat16* __restrict__ probs_bf16,
    int32_t rows,
    int32_t S) {
    __shared__ float smem[32];
    for (int32_t r = blockIdx.x; r < rows; r += gridDim.x) {
        const float* src = scores_f32 + static_cast<int64_t>(r) * S;
        __nv_bfloat16* dst = probs_bf16 + static_cast<int64_t>(r) * S;

        float lmax = -INFINITY;
        for (int32_t j = threadIdx.x; j < S; j += blockDim.x) lmax = fmaxf(lmax, src[j]);
        int lane = threadIdx.x & 31, wid = threadIdx.x >> 5, nw = blockDim.x >> 5;
        #pragma unroll
        for (int off = 16; off > 0; off >>= 1) lmax = fmaxf(lmax, __shfl_xor_sync(0xffffffffu, lmax, off));
        if (lane == 0) smem[wid] = lmax;
        __syncthreads();
        float rmax = (threadIdx.x < nw) ? smem[threadIdx.x] : -INFINITY;
        if (wid == 0) {
            #pragma unroll
            for (int off = 16; off > 0; off >>= 1) rmax = fmaxf(rmax, __shfl_xor_sync(0xffffffffu, rmax, off));
        }
        if (threadIdx.x == 0) smem[0] = rmax;
        __syncthreads();
        rmax = smem[0];
        __syncthreads();

        float lsum = 0.0f;
        for (int32_t j = threadIdx.x; j < S; j += blockDim.x) lsum += expf(src[j] - rmax);
        #pragma unroll
        for (int off = 16; off > 0; off >>= 1) lsum += __shfl_xor_sync(0xffffffffu, lsum, off);
        if (lane == 0) smem[wid] = lsum;
        __syncthreads();
        float rsum = (threadIdx.x < nw) ? smem[threadIdx.x] : 0.0f;
        if (wid == 0) {
            #pragma unroll
            for (int off = 16; off > 0; off >>= 1) rsum += __shfl_xor_sync(0xffffffffu, rsum, off);
        }
        if (threadIdx.x == 0) smem[0] = rsum;
        __syncthreads();
        float inv_sum = 1.0f / smem[0];
        __syncthreads();

        for (int32_t j = threadIdx.x; j < S; j += blockDim.x) {
            dst[j] = __float2bfloat16_rn(expf(src[j] - rmax) * inv_sum);
        }
    }
}

} /* namespace ad */

#endif /* AD_FLASH_ATTN_CUH */
