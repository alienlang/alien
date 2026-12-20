/* Hopper sm_90a 3-WG Warp-Specialized Ping-Pong Persistent FA3 BF16 (D=128, BC=128, <= 350 lines).
 *
 * Double-buffered P registers (p_a/p_b unrolled-by-2) + fused dual-issue ex2/cvt Softmax
 * overlapped with P@V + zero-bubble bar_arrive + O rescale overlapped with Q@K^T +
 * 1-thread/WG mbarrier arrival + reverse-causal snake scheduler + 3D TMA Store epilogue.
 */
#ifndef ALIEN_ML_HOPPER_FA3_BF16_CUH
#define ALIEN_ML_HOPPER_FA3_BF16_CUH

#include "hopper_fa3_ops.cuh"

namespace alien_hopper {

template <int N_STG_, int Q_BUFS_>
struct Fa3Bf16Layout {
    static constexpr int BC       = 128;
    static constexpr int N_STG    = N_STG_;
    static constexpr int Q_BUFS   = Q_BUFS_;
    static constexpr int Q_WG_B   = 16384;
    static constexpr int Q_TILE_B = 32768;
    static constexpr int K_SLAB_B = 16384;
    static constexpr int KV_B     = 32768;
    static constexpr int EPI_WG_B = 16384;
    static constexpr bool SHARE_QO = (Q_BUFS == 1);
    static constexpr int Q_OFF    = 0;
    static constexpr int K_OFF    = Q_BUFS * Q_TILE_B;
    static constexpr int V_OFF    = K_OFF + N_STG * KV_B;
    static constexpr int EPI_OFF  = SHARE_QO ? Q_OFF : (V_OFF + N_STG * KV_B);
    static constexpr int MBAR_OFF = SHARE_QO ? (V_OFF + N_STG * KV_B) : (EPI_OFF + 2 * EPI_WG_B);
    static constexpr int SMEM_B   = MBAR_OFF + 1024;
};

#if defined(__CUDA_ARCH__) && defined(__CUDA_ARCH_FEAT_SM90_ALL)

__device__ __forceinline__ void fa3_issue_qk_bf16_128(float s[64], uint64_t dq0, uint64_t dk0) {
    constexpr uint64_t Q_SL_SH = 8192ULL >> 4;
    constexpr uint64_t K_SL_SH = 16384ULL >> 4;
    wgmma_fence();
    #pragma unroll
    for (int sl = 0; sl < 2; ++sl) {
        uint64_t dqa = dq0 + (uint64_t)sl * Q_SL_SH;
        uint64_t dkb = dk0 + (uint64_t)sl * K_SL_SH;
        #pragma unroll
        for (int ks = 0; ks < 4; ++ks) {
            if (sl == 0 && ks == 0) wgmma_m64n128k16_bf16_ss<0>(s, dqa, dkb);
            else                    wgmma_m64n128k16_bf16_ss<1>(s, dqa + (uint64_t)(ks * 2), dkb + (uint64_t)(ks * 2));
        }
    }
    wgmma_commit();
}

template <int FIRST_SCALE_D>
__device__ __forceinline__ void fa3_issue_pv_bf16_128(float o[64], const uint32_t p[32], uint64_t dv0) {
    wgmma_fence();
    #pragma unroll
    for (int ks = 0; ks < 8; ++ks) {
        uint64_t db = dv0 + (uint64_t)(ks * 128);
        if (ks == 0) wgmma_m64n128k16_bf16_rs_tb1<FIRST_SCALE_D>(o, p[0], p[1], p[2], p[3], db);
        else         wgmma_m64n128k16_bf16_rs_tb1<1>(o, p[ks * 4], p[ks * 4 + 1], p[ks * 4 + 2], p[ks * 4 + 3], db);
    }
    wgmma_commit();
}

template <int N_STG, int Q_BUFS>
__device__ __forceinline__ void fa3_bf16_kernel_body(
    const CUtensorMap *tmap_q, const CUtensorMap *tmap_k,
    const CUtensorMap *tmap_v, const CUtensorMap *tmap_o,
    __nv_bfloat16 *o_ptr, float *lse_ptr, float *norm_ptr,
    int B, int S_q, int S_k, int H, int H_kv, float eff_scale, int causal_i, int use_tma_o
) {
    using L = Fa3Bf16Layout<N_STG, Q_BUFS>;
    extern __shared__ __align__(1024) uint8_t smem[];
    uint64_t *mb_qf = (uint64_t *)(smem + L::MBAR_OFF);
    uint64_t *mb_qe = mb_qf + (2 * Q_BUFS);
    uint64_t *mb_kf = mb_qe + (2 * Q_BUFS);
    uint64_t *mb_vf = mb_kf + N_STG;
    uint64_t *mb_ke = mb_vf + N_STG;
    uint64_t *mb_ve = mb_ke + N_STG;

    const int tid = (int)threadIdx.x;
    const int wg  = tid >> 7;
    const int wgt = tid & 127;
    const int grid = (int)gridDim.x;
    const int G = H / H_kv;
    const int nqt = (S_q + 127) >> 7;
    const int nwork = B * H * nqt;
    const bool causal = (causal_i != 0);

    if (tid == 0) {
        #pragma unroll
        for (int i = 0; i < 2 * Q_BUFS; ++i) { mbar_init(&mb_qf[i], 1u); mbar_init(&mb_qe[i], 1u); }
        #pragma unroll
        for (int s = 0; s < N_STG; ++s) {
            mbar_init(&mb_kf[s], 1u); mbar_init(&mb_vf[s], 1u);
            mbar_init(&mb_ke[s], 2u); mbar_init(&mb_ve[s], 2u);
        }
        mbar_fence_init();
    }
    __syncthreads();

    if (wg == 2) {
        setmaxnreg_dec<40>();
        if (wgt != 0) return;
        int q_slot = 0, q_issued = 0, stg = 0, kv_issued = 0;
        uint32_t q_ph = 0u, kv_ph = 0u;

        for (int widx = (int)blockIdx.x; widx < nwork; widx += grid) {
            int b, h, hkv, qt;
            fa3_decode_work(widx, nwork, grid, B, H, H_kv, G, nqt, causal, b, h, hkv, qt);
            int q0 = qt * 128;
            int kmax = causal ? min(S_k, q0 + 128) : S_k;
            int ntiles = (kmax + 127) >> 7;
            if (ntiles <= 0) continue;

            int qs0 = q_slot * 2, qs1 = qs0 + 1;
            if (q_issued >= Q_BUFS) { mbar_wait(&mb_qe[qs0], q_ph); mbar_wait(&mb_qe[qs1], q_ph); }
            uint8_t *dq0 = smem + L::Q_OFF + q_slot * L::Q_TILE_B;
            uint8_t *dq1 = dq0 + L::Q_WG_B;
            mbar_expect_tx(&mb_qf[qs0], L::Q_WG_B);
            tma_load_3d(tmap_q, dq0,        &mb_qf[qs0], 0,  h, b * S_q + q0);
            tma_load_3d(tmap_q, dq0 + 8192, &mb_qf[qs0], 64, h, b * S_q + q0);
            mbar_expect_tx(&mb_qf[qs1], L::Q_WG_B);
            tma_load_3d(tmap_q, dq1,        &mb_qf[qs1], 0,  h, b * S_q + q0 + 64);
            tma_load_3d(tmap_q, dq1 + 8192, &mb_qf[qs1], 64, h, b * S_q + q0 + 64);
            ++q_issued;
            if constexpr (Q_BUFS == 2) {
                q_slot ^= 1;
                if (q_slot == 0 && q_issued > 2) q_ph ^= 1u;
            } else {
                if (q_issued > 1) q_ph ^= 1u;
            }

            int k_base = b * S_k;
            for (int kt = 0; kt < ntiles; ++kt) {
                if (kv_issued >= N_STG) mbar_wait(&mb_ke[stg], kv_ph);
                uint8_t *dk = smem + L::K_OFF + stg * L::KV_B;
                mbar_expect_tx(&mb_kf[stg], L::KV_B);
                tma_load_3d(tmap_k, dk,               &mb_kf[stg], 0,  hkv, k_base + kt * 128);
                tma_load_3d(tmap_k, dk + L::K_SLAB_B, &mb_kf[stg], 64, hkv, k_base + kt * 128);

                if (kv_issued >= N_STG) mbar_wait(&mb_ve[stg], kv_ph);
                uint8_t *dv = smem + L::V_OFF + stg * L::KV_B;
                mbar_expect_tx(&mb_vf[stg], L::KV_B);
                tma_load_3d(tmap_v, dv,               &mb_vf[stg], 0,  hkv, k_base + kt * 128);
                tma_load_3d(tmap_v, dv + L::K_SLAB_B, &mb_vf[stg], 64, hkv, k_base + kt * 128);

                ++kv_issued;
                if (++stg == N_STG) { stg = 0; if (kv_issued > N_STG) kv_ph ^= 1u; }
            }
        }
        return;
    }

    setmaxnreg_inc<232>();
    const int warp = wgt >> 5;
    const int lane = wgt & 31;
    const int r0 = warp * 16 + (lane >> 2);
    const int r1 = r0 + 8;
    const int c_sub = (lane & 3) * 2;
    const float scl2e = eff_scale * 1.44269504089f;
    const uint32_t wg_bar_id = (wg == 0) ? 3u : 4u;
    uint8_t *my_epi = smem + L::EPI_OFF + wg * L::EPI_WG_B;

    int q_slot = 0, stg = 0, epi_issued = 0;
    uint32_t q_ph = 0u, kv_ph = 0u;
    bool has_run = false;

    for (int widx = (int)blockIdx.x; widx < nwork; widx += grid) {
        int b, h, hkv, qt;
        fa3_decode_work(widx, nwork, grid, B, H, H_kv, G, nqt, causal, b, h, hkv, qt);
        int q0 = qt * 128;
        int q_wg = q0 + wg * 64;
        int kmax = causal ? min(S_k, q0 + 128) : S_k;
        int ntiles = (kmax + 127) >> 7;
        if (ntiles <= 0) continue;

        int elim0 = causal ? min(S_k, q_wg + r0 + 1) : S_k;
        int elim1 = causal ? min(S_k, q_wg + r1 + 1) : S_k;

        int qs = q_slot * 2 + wg;
        if (wg == 0 && has_run) bar_sync_id(1u, 256u);
        has_run = true;

        mbar_wait(&mb_qf[qs], q_ph);
        uint64_t dq_my = make_desc_sw128(smem_u32(smem + L::Q_OFF + q_slot * L::Q_TILE_B + wg * L::Q_WG_B));

        float m0 = -INFINITY, m1 = -INFINITY, l0 = 0.0f, l1 = 0.0f;
        float o[64];
        #pragma unroll
        for (int i = 0; i < 64; ++i) o[i] = 0.0f;

        if (wg == 1) bar_sync_id(2u, 256u);

        mbar_wait(&mb_kf[stg], kv_ph);
        float s[64];
        uint32_t p_a[32], p_b[32];
        fa3_issue_qk_bf16_128(s, dq_my, make_desc_sw128(smem_u32(smem + L::K_OFF + stg * L::KV_B)));
        wgmma_wait<0>();
        if (wgt == 0) mbar_arrive(&mb_ke[stg]);
        if (wg == 0) bar_arrive_id(2u, 256u); else bar_arrive_id(1u, 256u);

        float al0 = 1.0f, al1 = 1.0f;
        fa3_softmax_and_pack_128<false>(s, m0, m1, l0, l1, al0, al1, scl2e, 0, S_k, elim0, elim1, c_sub, causal, true, p_a);
        int v_stg = stg;
        uint32_t v_ph = kv_ph;
        if (++stg == N_STG) { stg = 0; kv_ph ^= 1u; }

        auto step_bf16 = [&](int kt, const uint32_t pv_src[32], uint32_t pk_dst[32]) {
            if (wg == 0) bar_sync_id(1u, 256u); else bar_sync_id(2u, 256u);
            mbar_wait(&mb_kf[stg], kv_ph);
            fa3_issue_qk_bf16_128(s, dq_my, make_desc_sw128(smem_u32(smem + L::K_OFF + stg * L::KV_B)));
            if (kt > 1) fa3_rescale_o(o, al0, al1);
            mbar_wait(&mb_vf[v_stg], v_ph);
            uint64_t dv = make_desc_v_bf16(smem_u32(smem + L::V_OFF + v_stg * L::KV_B), L::K_SLAB_B);
            if (kt == 1) fa3_issue_pv_bf16_128<0>(o, pv_src, dv);
            else         fa3_issue_pv_bf16_128<1>(o, pv_src, dv);
            if (wg == 0) bar_arrive_id(2u, 256u); else bar_arrive_id(1u, 256u);
            wgmma_wait<1>();
            if (wgt == 0) mbar_arrive(&mb_ke[stg]);
            fa3_softmax_and_pack_128<false>(s, m0, m1, l0, l1, al0, al1, scl2e, kt * 128, S_k, elim0, elim1, c_sub, causal, false, pk_dst);
            wgmma_wait<0>();
            if (wgt == 0) mbar_arrive(&mb_ve[v_stg]);
            v_stg = stg; v_ph = kv_ph;
            if (++stg == N_STG) { stg = 0; kv_ph ^= 1u; }
        };

        int kt = 1;
        bool last_in_a = true;
        while (kt < ntiles) {
            step_bf16(kt, p_a, p_b);
            last_in_a = false;
            ++kt;
            if (kt >= ntiles) break;
            step_bf16(kt, p_b, p_a);
            last_in_a = true;
            ++kt;
        }

        if constexpr (!L::SHARE_QO) {
            if (wgt == 0) mbar_arrive(&mb_qe[qs]);
            q_slot ^= 1;
            if (q_slot == 0) q_ph ^= 1u;
        }

        if (wg == 0) bar_sync_id(1u, 256u); else bar_sync_id(2u, 256u);
        if (ntiles > 1) fa3_rescale_o(o, al0, al1);
        mbar_wait(&mb_vf[v_stg], v_ph);
        uint64_t dv_last = make_desc_v_bf16(smem_u32(smem + L::V_OFF + v_stg * L::KV_B), L::K_SLAB_B);
        if (last_in_a) {
            if (ntiles == 1) fa3_issue_pv_bf16_128<0>(o, p_a, dv_last);
            else             fa3_issue_pv_bf16_128<1>(o, p_a, dv_last);
        } else {
            fa3_issue_pv_bf16_128<1>(o, p_b, dv_last);
        }
        if (wg == 0) bar_arrive_id(2u, 256u); else bar_arrive_id(1u, 256u);
        wgmma_wait<0>();
        if (wgt == 0) mbar_arrive(&mb_ve[v_stg]);

        fa3_store_o_tma(tmap_o, my_epi, o, m0, m1, l0, l1, lse_ptr, norm_ptr, o_ptr,
                        b, h, B, H, S_q, q_wg, wgt, r0, r1, c_sub, wg_bar_id, epi_issued,
                        (use_tma_o & 1) != 0, eff_scale, (use_tma_o & 2) != 0);

        if constexpr (L::SHARE_QO) {
            if (epi_issued > 0 && wgt == 0) tma_store_wait<0>();
            if (wgt == 0) mbar_arrive(&mb_qe[qs]);
            q_ph ^= 1u;
        }
    }

    if (epi_issued > 0 && wgt == 0) tma_store_wait<0>();
}

#endif /* __CUDA_ARCH_FEAT_SM90_ALL */

extern "C" __global__ void __launch_bounds__(384, 1)
alien_hopper_fa3_bf16_s2q2(
    const __grid_constant__ CUtensorMap tmap_q, const __grid_constant__ CUtensorMap tmap_k,
    const __grid_constant__ CUtensorMap tmap_v, const __grid_constant__ CUtensorMap tmap_o,
    __nv_bfloat16 *o_ptr, float *lse_ptr, float *norm_ptr,
    int B, int S_q, int S_k, int H, int H_kv, float eff_scale, int causal, int use_tma_o) {
#if defined(__CUDA_ARCH__) && defined(__CUDA_ARCH_FEAT_SM90_ALL)
    fa3_bf16_kernel_body<2, 2>(&tmap_q, &tmap_k, &tmap_v, &tmap_o, o_ptr, lse_ptr, norm_ptr,
                               B, S_q, S_k, H, H_kv, eff_scale, causal, use_tma_o);
#endif
}

} // namespace alien_hopper
#endif /* ALIEN_ML_HOPPER_FA3_BF16_CUH */
