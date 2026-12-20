/* Hopper sm_90a 3-WG Warp-Specialized Ping-Pong Persistent FA3 FP8 E4M3 (D=128, BC=128, <= 350 lines).
 *
 * Double-buffered P registers (p_a/p_b unrolled-by-2) + fused dual-issue ex2/e4m3x2 Softmax
 * overlapped with P@V + zero-bubble bar_arrive + 4-stage K/V_T + 2-stage V_raw + 2xQ double-buf
 * + 128-thread WG2 zero-bank-conflict diagonal-XOR V-transpose + 3D TMA Store O.
 */
#ifndef ALIEN_ML_HOPPER_FA3_FP8_CUH
#define ALIEN_ML_HOPPER_FA3_FP8_CUH

#include "hopper_fa3_ops.cuh"

namespace alien_hopper {

struct Fa3Fp8Layout {
    static constexpr int BC       = 128;
    static constexpr int N_STG    = 4;
    static constexpr int Q_WG_B   = 8192;
    static constexpr int Q_TILE_B = 16384;
    static constexpr int K_SLAB_B = 8192;
    static constexpr int KV_B     = 16384;
    static constexpr int EPI_WG_B = 16384;
    static constexpr int Q_OFF    = 0;
    static constexpr int K_OFF    = 2 * Q_TILE_B;
    static constexpr int V_OFF    = K_OFF + N_STG * KV_B;
    static constexpr int VR_OFF   = V_OFF + N_STG * KV_B;
    static constexpr int EPI_OFF  = VR_OFF + 2 * KV_B;
    static constexpr int MBAR_OFF = EPI_OFF + 2 * EPI_WG_B;
    static constexpr int SMEM_B   = MBAR_OFF + 1024;
};

#if defined(__CUDA_ARCH__) && defined(__CUDA_ARCH_FEAT_SM90_ALL)

__device__ __forceinline__ void fa3_fp8_v_transpose(uint8_t *sm_vr, uint8_t *sm_vt, int wgt) {
    const uint32_t dglo = (uint32_t)(wgt & 15);
    const uint32_t pair = (uint32_t)((wgt >> 4) & 1);
    const uint32_t w    = (uint32_t)(wgt >> 5);
    const uint32_t d    = ((pair << 4) | dglo) << 2;
    uint8_t *vr_base = sm_vr + pair * 8192u + dglo * 4u;
    uint8_t *vt_base = sm_vt + d * 64u;
    const uint32_t swe = (dglo & 1u) << 1;
    const uint32_t swo = swe | 1u;

    #pragma unroll
    for (int kh = 0; kh < 2; ++kh) {
        const uint32_t vt_kh = (uint32_t)(kh * 8192);
        const uint32_t vr_kh = (uint32_t)(kh * 4096);
        #pragma unroll
        for (int j = 0; j < 4; ++j) {
            uint32_t blk = ((w << 2) + (uint32_t)j) ^ dglo;
            uint32_t c16 = blk >> 2;
            uint32_t sub = blk & 3u;
            uint8_t *src = vr_base + (c16 << 10) + (sub << 7) + vr_kh;
            uint32_t v0 = *(const uint32_t *)(src + 0);
            uint32_t v1 = *(const uint32_t *)(src + 64);
            uint32_t v2 = *(const uint32_t *)(src + 512);
            uint32_t v3 = *(const uint32_t *)(src + 576);
            uint32_t p0 = __byte_perm(v0, v1, 0x5140u);
            uint32_t p1 = __byte_perm(v2, v3, 0x5140u);
            uint32_t p2 = __byte_perm(v0, v1, 0x7362u);
            uint32_t p3 = __byte_perm(v2, v3, 0x7362u);
            uint32_t sub4 = sub << 2;
            uint8_t *dst_e = vt_base + ((swe ^ c16) << 4) + sub4 + vt_kh;
            uint8_t *dst_o = vt_base + ((swo ^ c16) << 4) + sub4 + vt_kh;
            *(uint32_t *)(dst_e + 0)   = __byte_perm(p0, p1, 0x5410u);
            *(uint32_t *)(dst_e + 64)  = __byte_perm(p0, p1, 0x7632u);
            *(uint32_t *)(dst_o + 128) = __byte_perm(p2, p3, 0x5410u);
            *(uint32_t *)(dst_o + 192) = __byte_perm(p2, p3, 0x7632u);
        }
    }
}

__device__ __forceinline__ void fa3_issue_qk_fp8(float s[64], uint64_t dq0, uint64_t dk0) {
    constexpr uint64_t Q_SL_SH = 4096ULL >> 4;
    constexpr uint64_t K_SL_SH = 8192ULL >> 4;
    wgmma_fence();
    wgmma_m64n128k32_e4m3_ss<0>(s, dq0,               dk0);
    wgmma_m64n128k32_e4m3_ss<1>(s, dq0 + 2ULL,        dk0 + 2ULL);
    wgmma_m64n128k32_e4m3_ss<1>(s, dq0 + Q_SL_SH,     dk0 + K_SL_SH);
    wgmma_m64n128k32_e4m3_ss<1>(s, dq0 + Q_SL_SH + 2, dk0 + K_SL_SH + 2);
    wgmma_commit();
}

template <int FIRST_SCALE_D>
__device__ __forceinline__ void fa3_issue_pv_fp8(float o[64], const uint32_t p[16], uint64_t dv0) {
    constexpr uint64_t VT_H_SH = 8192ULL >> 4;
    wgmma_fence();
    wgmma_m64n128k32_e4m3_rs<FIRST_SCALE_D>(o, p[0],  p[1],  p[2],  p[3],  dv0);
    wgmma_m64n128k32_e4m3_rs<1>(            o, p[4],  p[5],  p[6],  p[7],  dv0 + 2ULL);
    wgmma_m64n128k32_e4m3_rs<1>(            o, p[8],  p[9],  p[10], p[11], dv0 + VT_H_SH);
    wgmma_m64n128k32_e4m3_rs<1>(            o, p[12], p[13], p[14], p[15], dv0 + VT_H_SH + 2ULL);
    wgmma_commit();
}

__device__ __forceinline__ void fa3_fp8_kernel_body(
    const CUtensorMap *tmap_q, const CUtensorMap *tmap_k,
    const CUtensorMap *tmap_v, const CUtensorMap *tmap_o,
    __nv_bfloat16 *o_ptr, float *lse_ptr,
    int B, int S_q, int S_k, int H, int H_kv, float eff_scale, float out_scale, int causal_i, int use_tma_o
) {
    using L = Fa3Fp8Layout;
    extern __shared__ __align__(1024) uint8_t smem[];
    uint64_t *mb_qf  = (uint64_t *)(smem + L::MBAR_OFF);
    uint64_t *mb_qe  = mb_qf + 4;
    uint64_t *mb_kf  = mb_qe + 4;
    uint64_t *mb_vf  = mb_kf + L::N_STG;
    uint64_t *mb_ke  = mb_vf + L::N_STG;
    uint64_t *mb_ve  = mb_ke + L::N_STG;
    uint64_t *mb_vrf = mb_ve + L::N_STG;
    uint64_t *mb_vre = mb_vrf + 2;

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
        for (int i = 0; i < 4; ++i) { mbar_init(&mb_qf[i], 1u); mbar_init(&mb_qe[i], 1u); }
        #pragma unroll
        for (int s = 0; s < L::N_STG; ++s) {
            mbar_init(&mb_kf[s], 1u); mbar_init(&mb_vf[s], 128u);
            mbar_init(&mb_ke[s], 2u); mbar_init(&mb_ve[s], 2u);
        }
        mbar_init(&mb_vrf[0], 1u); mbar_init(&mb_vrf[1], 1u);
        mbar_init(&mb_vre[0], 128u); mbar_init(&mb_vre[1], 128u);
        mbar_fence_init();
    }
    __syncthreads();

    if (wg == 2) {
        setmaxnreg_dec<56>();
        int q_g = 0, kv_g = 0, tr_g = 0;

        auto issue_one_kv = [&](int hkv, int k_row) {
            int ks = kv_g & 3;
            if (kv_g >= 4) mbar_wait(&mb_ke[ks], (uint32_t)(((kv_g - 4) >> 2) & 1));
            uint8_t *dk = smem + L::K_OFF + ks * L::KV_B;
            mbar_expect_tx(&mb_kf[ks], L::KV_B);
            tma_load_3d(tmap_k, dk,               &mb_kf[ks], 0,  hkv, k_row);
            tma_load_3d(tmap_k, dk + L::K_SLAB_B, &mb_kf[ks], 64, hkv, k_row);

            int vs = kv_g & 1;
            if (kv_g >= 2) mbar_wait(&mb_vre[vs], (uint32_t)(((kv_g - 2) >> 1) & 1));
            uint8_t *dvr = smem + L::VR_OFF + vs * L::KV_B;
            mbar_expect_tx(&mb_vrf[vs], L::KV_B);
            tma_load_3d(tmap_v, dvr,        &mb_vrf[vs], 0,  hkv, k_row);
            tma_load_3d(tmap_v, dvr + 8192, &mb_vrf[vs], 64, hkv, k_row);
            ++kv_g;
        };

        for (int widx = (int)blockIdx.x; widx < nwork; widx += grid) {
            int b, h, hkv, qt;
            fa3_decode_work(widx, nwork, grid, B, H, H_kv, G, nqt, causal, b, h, hkv, qt);
            int q0 = qt * 128;
            int kmax = causal ? min(S_k, q0 + 128) : S_k;
            int ntiles = (kmax + 127) >> 7;
            if (ntiles <= 0) continue;

            if (wgt == 0) {
                int qsl = q_g & 1;
                int qs0 = qsl * 2, qs1 = qs0 + 1;
                if (q_g >= 2) {
                    uint32_t qph = (uint32_t)(((q_g - 2) >> 1) & 1);
                    mbar_wait(&mb_qe[qs0], qph); mbar_wait(&mb_qe[qs1], qph);
                }
                uint8_t *dq0 = smem + L::Q_OFF + qsl * L::Q_TILE_B;
                uint8_t *dq1 = dq0 + L::Q_WG_B;
                mbar_expect_tx(&mb_qf[qs0], L::Q_WG_B);
                tma_load_3d(tmap_q, dq0,        &mb_qf[qs0], 0,  h, b * S_q + q0);
                tma_load_3d(tmap_q, dq0 + 4096, &mb_qf[qs0], 64, h, b * S_q + q0);
                mbar_expect_tx(&mb_qf[qs1], L::Q_WG_B);
                tma_load_3d(tmap_q, dq1,        &mb_qf[qs1], 0,  h, b * S_q + q0 + 64);
                tma_load_3d(tmap_q, dq1 + 4096, &mb_qf[qs1], 64, h, b * S_q + q0 + 64);
                ++q_g;
                issue_one_kv(hkv, b * S_k);
            }

            for (int kt = 0; kt < ntiles; ++kt) {
                if (wgt == 0 && kt + 1 < ntiles) issue_one_kv(hkv, b * S_k + (kt + 1) * 128);
                int tv = tr_g & 1, ts = tr_g & 3;
                mbar_wait(&mb_vrf[tv], (uint32_t)((tr_g >> 1) & 1));
                if (tr_g >= 4) mbar_wait(&mb_ve[ts], (uint32_t)(((tr_g - 4) >> 2) & 1));
                fa3_fp8_v_transpose(smem + L::VR_OFF + tv * L::KV_B, smem + L::V_OFF + ts * L::KV_B, wgt);
                mbar_arrive(&mb_vre[tv]);
                fence_proxy_async();
                mbar_arrive(&mb_vf[ts]);
                ++tr_g;
            }
        }
        return;
    }

    setmaxnreg_inc<224>();
    const float scl2e = eff_scale * 1.44269504089f;
    int q_g = 0, kv_g = 0, epi_issued = 0;
    bool has_run = false;

    for (int widx = (int)blockIdx.x; widx < nwork; widx += grid) {
        int b, h, hkv, qt;
        fa3_decode_work(widx, nwork, grid, B, H, H_kv, G, nqt, causal, b, h, hkv, qt);
        int q0 = qt * 128;
        int q_wg = q0 + wg * 64;
        int kmax = causal ? min(S_k, q0 + 128) : S_k;
        int ntiles = (kmax + 127) >> 7;
        if (ntiles <= 0) continue;

        int r0_k = ((wgt >> 5) * 16) + ((wgt & 31) >> 2);
        int elim0 = causal ? min(S_k, q_wg + r0_k + 1) : S_k;
        int elim1 = causal ? min(S_k, q_wg + r0_k + 9) : S_k;

        int qsl = q_g & 1, qs = qsl * 2 + wg;
        if (wg == 0 && has_run) bar_sync_id(1u, 256u);
        has_run = true;

        mbar_wait(&mb_qf[qs], (uint32_t)((q_g >> 1) & 1));
        uint64_t dq_my = make_desc_sw64(smem_u32(smem + L::Q_OFF + qsl * L::Q_TILE_B + wg * L::Q_WG_B));

        float m0 = -INFINITY, m1 = -INFINITY, l0 = 0.0f, l1 = 0.0f;
        float o[64];
        #pragma unroll
        for (int i = 0; i < 64; ++i) o[i] = 0.0f;

        if (wg == 1) bar_sync_id(2u, 256u);

        int ks0 = kv_g & 3;
        mbar_wait(&mb_kf[ks0], (uint32_t)((kv_g >> 2) & 1));
        float s[64];
        uint32_t p_a[16], p_b[16];
        fa3_issue_qk_fp8(s, dq_my, make_desc_sw64(smem_u32(smem + L::K_OFF + ks0 * L::KV_B)));
        wgmma_wait<0>();
        if (wgt == 0) mbar_arrive(&mb_ke[ks0]);
        if (wg == 0) bar_arrive_id(2u, 256u); else bar_arrive_id(1u, 256u);

        float al0 = 1.0f, al1 = 1.0f;
        fa3_softmax_and_pack_128<true>(s, m0, m1, l0, l1, al0, al1, scl2e, 0, S_k, elim0, elim1, (wgt & 3) << 1, causal, true, p_a);
        int prev_kv = kv_g++;

        auto step_fp8 = [&](int kt, const uint32_t pv_src[16], uint32_t pk_dst[16]) {
            if (wg == 0) bar_sync_id(1u, 256u); else bar_sync_id(2u, 256u);
            int ks = kv_g & 3, vs = prev_kv & 3;
            mbar_wait(&mb_kf[ks], (uint32_t)((kv_g >> 2) & 1));
            fa3_issue_qk_fp8(s, dq_my, make_desc_sw64(smem_u32(smem + L::K_OFF + ks * L::KV_B)));
            mbar_wait(&mb_vf[vs], (uint32_t)((prev_kv >> 2) & 1));
            uint64_t dv = make_desc_sw64(smem_u32(smem + L::V_OFF + vs * L::KV_B));
            if (kt == 1) fa3_issue_pv_fp8<0>(o, pv_src, dv);
            else         fa3_issue_pv_fp8<1>(o, pv_src, dv);
            if (wg == 0) bar_arrive_id(2u, 256u); else bar_arrive_id(1u, 256u);
            wgmma_wait<1>();
            if (wgt == 0) mbar_arrive(&mb_ke[ks]);
            fa3_softmax_and_pack_128<true>(s, m0, m1, l0, l1, al0, al1, scl2e, kt * 128, S_k, elim0, elim1, (wgt & 3) << 1, causal, false, pk_dst);
            wgmma_wait<0>();
            if (wgt == 0) mbar_arrive(&mb_ve[vs]);
            fa3_rescale_o(o, al0, al1);
            prev_kv = kv_g++;
        };

        int kt = 1;
        bool last_in_a = true;
        while (kt < ntiles) {
            step_fp8(kt, p_a, p_b);
            last_in_a = false;
            ++kt;
            if (kt >= ntiles) break;
            step_fp8(kt, p_b, p_a);
            last_in_a = true;
            ++kt;
        }

        if (wgt == 0) mbar_arrive(&mb_qe[qs]);
        ++q_g;

        if (wg == 0) bar_sync_id(1u, 256u); else bar_sync_id(2u, 256u);
        int vs_last = prev_kv & 3;
        mbar_wait(&mb_vf[vs_last], (uint32_t)((prev_kv >> 2) & 1));
        uint64_t dv_last = make_desc_sw64(smem_u32(smem + L::V_OFF + vs_last * L::KV_B));
        if (last_in_a) {
            if (ntiles == 1) fa3_issue_pv_fp8<0>(o, p_a, dv_last);
            else             fa3_issue_pv_fp8<1>(o, p_a, dv_last);
        } else {
            fa3_issue_pv_fp8<1>(o, p_b, dv_last);
        }
        if (wg == 0) bar_arrive_id(2u, 256u); else bar_arrive_id(1u, 256u);
        wgmma_wait<0>();
        if (wgt == 0) mbar_arrive(&mb_ve[vs_last]);

        fa3_store_o_tma(tmap_o, smem + L::EPI_OFF + wg * L::EPI_WG_B, o, m0, m1, l0, l1, lse_ptr, nullptr, o_ptr,
                        b, h, B, H, S_q, q_wg, wgt, r0_k, r0_k + 8, (wgt & 3) << 1, (wg == 0) ? 3u : 4u, epi_issued,
                        (use_tma_o & 1) != 0, eff_scale, (use_tma_o & 2) != 0, out_scale, true);
    }

    if (epi_issued > 0 && wgt == 0) tma_store_wait<0>();
}

#endif /* __CUDA_ARCH_FEAT_SM90_ALL */

extern "C" __global__ void __launch_bounds__(384, 1)
alien_hopper_fa3_fp8_bc128(
    const __grid_constant__ CUtensorMap tmap_q, const __grid_constant__ CUtensorMap tmap_k,
    const __grid_constant__ CUtensorMap tmap_v, const __grid_constant__ CUtensorMap tmap_o,
    __nv_bfloat16 *o_ptr, float *lse_ptr,
    int B, int S_q, int S_k, int H, int H_kv, float eff_scale, float out_scale, int causal, int use_tma_o) {
#if defined(__CUDA_ARCH__) && defined(__CUDA_ARCH_FEAT_SM90_ALL)
    fa3_fp8_kernel_body(&tmap_q, &tmap_k, &tmap_v, &tmap_o, o_ptr, lse_ptr,
                        B, S_q, S_k, H, H_kv, eff_scale, out_scale, causal, use_tma_o);
#endif
}

} // namespace alien_hopper
#endif /* ALIEN_ML_HOPPER_FA3_FP8_CUH */
