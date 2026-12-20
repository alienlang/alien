/* Hopper sm_90a 3-WG Warp-Specialized Persistent Grouped & Dense GEMM (<= 350 lines).
 *
 * 4-stage SMEM ring buffer (192 KB) + double-buffered SWIZZLE_128B TMA 2D Store
 * epilogue (32 KB) + dynamic M/N-major L2 swizzle + O(tiles_per_cta + G) monotonic
 * group cursor + clamped device offsets[0..G] matching CPU reference.
 * Supports both dynamic grouped offsets[0..G] and offsets==nullptr dense G==1 mode
 * with device scale_a / scale_b pointers. Zero PTX register spills.
 */
#ifndef ALIEN_ML_HOPPER_GROUPED_GEMM_CUH
#define ALIEN_ML_HOPPER_GROUPED_GEMM_CUH

#include "hopper_grouped_epilogue.cuh"

namespace alien_hopper {

static constexpr int GG_STAGES     = 4;
static constexpr int GG_A_WG_B     = 64 * 128;   /* 8,192 B */
static constexpr int GG_A_B        = 128 * 128;  /* 16,384 B */
static constexpr int GG_B_H_B      = 128 * 128;  /* 16,384 B */
static constexpr int GG_B_B        = 256 * 128;  /* 32,768 B */
static constexpr int GG_STG_B      = GG_A_B + GG_B_B; /* 49,152 B */
static constexpr int GG_SMEM_BYTES = GG_STAGES * GG_STG_B + 2 * GG_EPI_WG_B + 1024; /* 230,400 B */

#if defined(__CUDA_ARCH__) && defined(__CUDA_ARCH_FEAT_SM90_ALL)

/* Clamps device offsets[g..g+1] into [0, total_M] with ms <= me (matches ffi_wgmma_clamp_range). */
__device__ __forceinline__ void gg_clamp_range(const int32_t *offs, int g, int total_M, int &ms, int &me) {
    int32_t rs = offs[g];
    int32_t re = offs[g + 1];
    if (rs < 0) rs = 0;
    if (re < rs) re = rs;
    if (rs > total_M) rs = total_M;
    if (re > total_M) re = total_M;
    ms = (int)rs;
    me = (int)re;
}

struct GgTileCursor {
    int g;
    int64_t acc;
};

/* O(1) amortized monotonic tile decoder: advances cur forward across strictly increasing tile_idx.
 * All tile arithmetic stays in int64_t before rounding so INT_MAX dimensions never overflow. */
template <int GROUP_SIZE>
__device__ __forceinline__ bool gg_decode_tile_cursor(
    int64_t tile_idx, int G, int total_M, int64_t n_tiles, const int32_t *offs_ptr, bool swz_n_major,
    GgTileCursor &cur, int &out_g, int &out_m0, int &out_mend, int &out_n0
) {
    while (cur.g < G) {
        int ms, me;
        gg_clamp_range(offs_ptr, cur.g, total_M, ms, me);
        int64_t gm = (int64_t)me - (int64_t)ms;
        if (gm <= 0) { ++cur.g; continue; }
        int64_t m_units = (gm + 127) >> 7;
        int64_t g_tiles = m_units * n_tiles;
        if (tile_idx < cur.acc + g_tiles) {
            int64_t loc = tile_idx - cur.acc;
            int64_t mu, nt;
            if (!swz_n_major) {
                int64_t panel_tiles = (int64_t)GROUP_SIZE * n_tiles;
                int64_t panel = loc / panel_tiles;
                int64_t in_panel = loc - panel * panel_tiles;
                int64_t m_base = panel * (int64_t)GROUP_SIZE;
                int64_t m_rem = m_units - m_base;
                int64_t cur_swz = (m_rem < (int64_t)GROUP_SIZE) ? m_rem : (int64_t)GROUP_SIZE;
                nt = in_panel / cur_swz;
                mu = m_base + (in_panel - nt * cur_swz);
            } else {
                int64_t panel_tiles = (int64_t)GROUP_SIZE * m_units;
                int64_t panel = loc / panel_tiles;
                int64_t in_panel = loc - panel * panel_tiles;
                int64_t n_base = panel * (int64_t)GROUP_SIZE;
                int64_t n_rem = n_tiles - n_base;
                int64_t cur_swz = (n_rem < (int64_t)GROUP_SIZE) ? n_rem : (int64_t)GROUP_SIZE;
                mu = in_panel / cur_swz;
                nt = n_base + (in_panel - mu * cur_swz);
            }
            out_g = cur.g;
            out_m0 = (int)((int64_t)ms + mu * 128);
            out_mend = me;
            out_n0 = (int)(nt * 256);
            return true;
        }
        cur.acc += g_tiles;
        ++cur.g;
    }
    return false;
}

template <bool IS_FP8, int FIRST_SCALE_D>
__device__ __forceinline__ void gg_issue_wgmma_stage(float acc[128], uint64_t da0, uint64_t db0) {
    wgmma_fence();
    if constexpr (IS_FP8) {
        wgmma_m64n256k32_e4m3<FIRST_SCALE_D>(acc, da0, db0);
        wgmma_m64n256k32_e4m3<1>(acc, da0 + 2ULL, db0 + 2ULL);
        wgmma_m64n256k32_e4m3<1>(acc, da0 + 4ULL, db0 + 4ULL);
        wgmma_m64n256k32_e4m3<1>(acc, da0 + 6ULL, db0 + 6ULL);
    } else {
        wgmma_m64n256k16_bf16<FIRST_SCALE_D>(acc, da0, db0);
        wgmma_m64n256k16_bf16<1>(acc, da0 + 2ULL, db0 + 2ULL);
        wgmma_m64n256k16_bf16<1>(acc, da0 + 4ULL, db0 + 4ULL);
        wgmma_m64n256k16_bf16<1>(acc, da0 + 6ULL, db0 + 6ULL);
    }
    wgmma_commit();
}

template <bool IS_FP8, int GROUP_SIZE>
__device__ __forceinline__ void gg_kernel_body(
    const CUtensorMap *tmap_x, const CUtensorMap *tmap_w, const CUtensorMap *tmap_out,
    const int32_t *__restrict__ offsets, const void *__restrict__ bias,
    const float *__restrict__ alpha_g, void *__restrict__ out,
    int G, int total_M, int K, int N,
    float ab_scale, float out_inv_scale, int ep, int bias_is_f32, int flags
) {
    constexpr int BK = IS_FP8 ? 128 : 64;
    extern __shared__ __align__(1024) uint8_t smem[];
    uint8_t  *sm_pipe    = smem;
    uint8_t  *sm_epi0    = smem + GG_STAGES * GG_STG_B;
    uint8_t  *sm_epi1    = sm_epi0 + GG_EPI_WG_B;
    uint64_t *mbar_full  = (uint64_t *)(sm_epi1 + GG_EPI_WG_B);
    uint64_t *mbar_empty = mbar_full + GG_STAGES;
    int32_t  *s_offs     = (int32_t *)(mbar_empty + GG_STAGES);

    const int tid = (int)threadIdx.x;
    const int wg  = tid >> 7;
    const int wgt = tid & 127;
    const int64_t n_tiles = ((int64_t)N + 255) >> 8;
    const int64_t k_tiles = ((int64_t)K + (int64_t)BK - 1) / (int64_t)BK;
    const bool swz_n_major = (flags & 2) != 0;

    if (offsets) {
        if (tid <= G && tid < 129) s_offs[tid] = offsets[tid];
    } else {
        if (tid == 0) s_offs[0] = 0;
        if (tid == 1) s_offs[1] = total_M;
    }
    if (tid == 0) {
        #pragma unroll
        for (int s = 0; s < GG_STAGES; ++s) {
            mbar_init(&mbar_full[s], 1u);
            mbar_init(&mbar_empty[s], 2u);
        }
        mbar_fence_init();
    }
    __syncthreads();

    if (k_tiles <= 0 || total_M <= 0 || N <= 0 || G <= 0) return;

    const int32_t *offs_ptr = (!offsets || G < 128) ? s_offs : offsets;
    int max_me_seen = 0;
    bool has_overlap = false;
    int64_t total_tiles = 0;
    for (int g = 0; g < G; ++g) {
        int ms, me;
        gg_clamp_range(offs_ptr, g, total_M, ms, me);
        int64_t gm = (int64_t)me - (int64_t)ms;
        if (gm > 0) {
            if (ms < max_me_seen) has_overlap = true;
            if (me > max_me_seen) max_me_seen = me;
            total_tiles += ((gm + 127) >> 7) * n_tiles;
        }
    }
    if (total_tiles <= 0) return;
    /* If decreasing device offsets create overlapping non-empty group ranges, serialize on CTA 0
     * in ascending group order so output matches CPU overwrite semantics deterministically. */
    if (has_overlap && blockIdx.x != 0) return;
    const int64_t cta_start   = has_overlap ? 0 : (int64_t)blockIdx.x;
    const int64_t grid_stride = has_overlap ? 1 : (int64_t)gridDim.x;

    if (wg == 2) {
        setmaxnreg_dec<40>();
        if (wgt == 0) {
            int stg = 0, issued = 0;
            uint32_t ph = 1u;
            GgTileCursor cur = {0, 0};
            for (int64_t t_idx = cta_start; t_idx < total_tiles; t_idx += grid_stride) {
                int g, m0, mend, n0;
                if (!gg_decode_tile_cursor<GROUP_SIZE>(
                        t_idx, G, total_M, n_tiles, offs_ptr, swz_n_major, cur, g, m0, mend, n0))
                    break;
                for (int64_t kt = 0; kt < k_tiles; ++kt) {
                    if (issued >= GG_STAGES) mbar_wait(&mbar_empty[stg], ph);
                    uint8_t *dst_a  = sm_pipe + stg * GG_STG_B;
                    uint8_t *dst_b0 = dst_a + GG_A_B;
                    uint8_t *dst_b1 = dst_b0 + GG_B_H_B;
                    int k0 = (int)(kt * (int64_t)BK);
                    mbar_expect_tx(&mbar_full[stg], (uint32_t)GG_STG_B);
                    tma_load_2d(tmap_x, dst_a, &mbar_full[stg], k0, m0);
                    tma_load_3d(tmap_w, dst_b0, &mbar_full[stg], k0, n0, g);
                    tma_load_3d(tmap_w, dst_b1, &mbar_full[stg], k0, n0 + 128, g);
                    if (issued < GG_STAGES) ++issued;
                    if (++stg == GG_STAGES) { stg = 0; ph ^= 1u; }
                }
            }
        }
        return;
    }

    setmaxnreg_inc<232>();
    const int warp = wgt >> 5;
    const int lane = wgt & 31;
    const int r0_local = warp * 16 + (lane >> 2);
    const int r1_local = r0_local + 8;
    const int c_sub    = (lane & 3) * 2;
    uint8_t *my_epi_base = (wg == 0) ? sm_epi0 : sm_epi1;
    const uint32_t wg_bar_id = (wg == 0) ? 3u : 4u;
    const uint32_t base_a_u32 = smem_u32(sm_pipe + wg * GG_A_WG_B);
    const uint32_t base_b_u32 = smem_u32(sm_pipe + GG_A_B);

    int stg = 0, epi_groups_issued = 0;
    uint32_t ph = 0u;
    GgTileCursor cur = {0, 0};

    for (int64_t t_idx = cta_start; t_idx < total_tiles; t_idx += grid_stride) {
        int g, m0, mend, n0;
        if (!gg_decode_tile_cursor<GROUP_SIZE>(
                t_idx, G, total_M, n_tiles, offs_ptr, swz_n_major, cur, g, m0, mend, n0))
            break;

        float acc[128];
        mbar_wait(&mbar_full[stg], ph);
        uint64_t da0 = make_desc_sw128(base_a_u32 + (uint32_t)(stg * GG_STG_B));
        uint64_t db0 = make_desc_sw128(base_b_u32 + (uint32_t)(stg * GG_STG_B));
        gg_issue_wgmma_stage<IS_FP8, 0>(acc, da0, db0);
        int prev_stg = stg;
        if (++stg == GG_STAGES) { stg = 0; ph ^= 1u; }

        for (int64_t kt = 1; kt < k_tiles; ++kt) {
            mbar_wait(&mbar_full[stg], ph);
            uint64_t da = make_desc_sw128(base_a_u32 + (uint32_t)(stg * GG_STG_B));
            uint64_t db = make_desc_sw128(base_b_u32 + (uint32_t)(stg * GG_STG_B));
            gg_issue_wgmma_stage<IS_FP8, 1>(acc, da, db);
            wgmma_wait<1>();
            if (wgt == 0) mbar_arrive(&mbar_empty[prev_stg]);
            prev_stg = stg;
            if (++stg == GG_STAGES) { stg = 0; ph ^= 1u; }
        }
        wgmma_wait<0>();
        if (wgt == 0) mbar_arrive(&mbar_empty[prev_stg]);

        if (m0 < mend) {
            float ag = ab_scale;
            if (!offsets) {
                if (bias)    ag *= *(const float *)bias;
                if (alpha_g) ag *= *(const float *)alpha_g;
            } else if (alpha_g) {
                ag = alpha_g[g];
            }
            const void *ep_bias = offsets ? bias : nullptr;
            const int out_dt = (flags >> 2) & 3;
            int64_t my_m0 = (int64_t)m0 + (int64_t)(wg * 64);
            if (!has_overlap && out_dt == 0 && (flags & 1) && ep == 0 && !ep_bias &&
                my_m0 + 64 <= (int64_t)mend && (int64_t)n0 + 256 <= (int64_t)N) {
                gg_store_tma_epilogue(tmap_out, my_epi_base, acc, (int)my_m0, n0, ag, out_inv_scale,
                                      wgt, r0_local, r1_local, c_sub, wg_bar_id, epi_groups_issued);
            } else {
                gg_store_slow_epilogue(out, ep_bias, acc, g, my_m0, mend, n0, N, ag, out_inv_scale,
                                       ep, bias_is_f32, out_dt, r0_local, r1_local, c_sub);
            }
        }
        if (has_overlap) {
            __threadfence();
            bar_sync_id(1u, 256u);
        }
    }

    if (epi_groups_issued > 0 && wgt == 0) tma_store_wait<0>();
}

#endif /* __CUDA_ARCH_FEAT_SM90_ALL */

extern "C" __global__ void __launch_bounds__(384, 1)
alien_hopper_ggemm_bf16_c1(
    const __grid_constant__ CUtensorMap tmap_x, const __grid_constant__ CUtensorMap tmap_w,
    const __grid_constant__ CUtensorMap tmap_out, const int32_t *offsets, const void *bias,
    const float *alpha_g, void *out, int G, int total_M, int K, int N,
    float ab_scale, float out_inv_scale, int ep, int bias_is_f32, int flags) {
#if defined(__CUDA_ARCH__) && defined(__CUDA_ARCH_FEAT_SM90_ALL)
    gg_kernel_body<false, 8>(&tmap_x, &tmap_w, &tmap_out, offsets, bias, alpha_g, out,
                             G, total_M, K, N, ab_scale, out_inv_scale, ep, bias_is_f32, flags);
#endif
}

extern "C" __global__ void __launch_bounds__(384, 1)
alien_hopper_ggemm_fp8_c1(
    const __grid_constant__ CUtensorMap tmap_x, const __grid_constant__ CUtensorMap tmap_w,
    const __grid_constant__ CUtensorMap tmap_out, const int32_t *offsets, const void *bias,
    const float *alpha_g, void *out, int G, int total_M, int K, int N,
    float ab_scale, float out_inv_scale, int ep, int bias_is_f32, int flags) {
#if defined(__CUDA_ARCH__) && defined(__CUDA_ARCH_FEAT_SM90_ALL)
    gg_kernel_body<true, 8>(&tmap_x, &tmap_w, &tmap_out, offsets, bias, alpha_g, out,
                            G, total_M, K, N, ab_scale, out_inv_scale, ep, bias_is_f32, flags);
#endif
}

} // namespace alien_hopper
#endif /* ALIEN_ML_HOPPER_GROUPED_GEMM_CUH */
