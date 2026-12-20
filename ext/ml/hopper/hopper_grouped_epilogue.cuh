/* Hopper sm_90a Grouped GEMM Async TMA 2D Store & General Epilogue (<= 350 lines). */
#ifndef ALIEN_ML_HOPPER_GROUPED_EPILOGUE_CUH
#define ALIEN_ML_HOPPER_GROUPED_EPILOGUE_CUH

#include "hopper_tma_wgmma.cuh"

namespace alien_hopper {

static constexpr int GG_EPI_CHUNK_B = 64 * 128;           /* 8,192 B = 64x64 BF16 */
static constexpr int GG_EPI_WG_B    = 2 * GG_EPI_CHUNK_B; /* 16,384 B double-buf per WG */

#if defined(__CUDA_ARCH__) && defined(__CUDA_ARCH_FEAT_SM90_ALL)

__device__ __forceinline__ float gg_apply_act(float v, int ep) {
    if (ep == 1) return (v > 0.0f || isnan(v)) ? v : 0.0f;
    if (ep == 2) return v / (1.0f + expf(-v));
    if (ep == 3) {
        float x3 = v * v * v;
        return 0.5f * v * (1.0f + tanhf(0.7978845608f * (v + 0.044715f * x3)));
    }
    return v;
}

/* Double-buffered 64x64 BF16 SWIZZLE_128B TMA 2D Store Epilogue (tma_store_wait<1> -> overlapped). */
__device__ __forceinline__ void gg_store_tma_epilogue(
    const CUtensorMap *tmap_out,
    uint8_t *my_epi_base,
    const float acc[128],
    int my_m0, int n0, float ag, float out_inv_scale,
    int wgt, int r0_local, int r1_local, int c_sub,
    uint32_t wg_bar_id, int &epi_groups_issued
) {
    const int swz_r0 = r0_local & 7;
    const int swz_r1 = r1_local & 7;
    const bool unit_ag = (ag == 1.0f);
    const bool unit_ois = (out_inv_scale == 1.0f);
    #pragma unroll
    for (int p = 0; p < 4; ++p) {
        int buf_id = epi_groups_issued & 1;
        if (epi_groups_issued >= 2) {
            if (wgt == 0) tma_store_wait<1>();
            bar_sync_id(wg_bar_id, 128u);
        }
        uint8_t *ebuf = my_epi_base + buf_id * GG_EPI_CHUNK_B;
        #pragma unroll
        for (int nt_loc = 0; nt_loc < 8; ++nt_loc) {
            int nt = p * 8 + nt_loc;
            int cb = nt_loc * 16 + c_sub * 2;
            int off0 = r0_local * 128 + (((cb >> 4) ^ swz_r0) << 4) + (cb & 15);
            int off1 = r1_local * 128 + (((cb >> 4) ^ swz_r1) << 4) + (cb & 15);
            float a0 = acc[4 * nt], a1 = acc[4 * nt + 1], a2 = acc[4 * nt + 2], a3 = acc[4 * nt + 3];
            if (!unit_ag)  { a0 *= ag; a1 *= ag; a2 *= ag; a3 *= ag; }
            if (!unit_ois) { a0 *= out_inv_scale; a1 *= out_inv_scale; a2 *= out_inv_scale; a3 *= out_inv_scale; }
            __nv_bfloat162 b0 = __float22bfloat162_rn(make_float2(a0, a1));
            __nv_bfloat162 b1 = __float22bfloat162_rn(make_float2(a2, a3));
            *(uint32_t *)(ebuf + off0) = *reinterpret_cast<uint32_t *>(&b0);
            *(uint32_t *)(ebuf + off1) = *reinterpret_cast<uint32_t *>(&b1);
        }
        fence_proxy_async();
        bar_sync_id(wg_bar_id, 128u);
        if (wgt == 0) {
            tma_store_2d(tmap_out, ebuf, n0 + p * 64, my_m0);
            tma_store_commit();
        }
        ++epi_groups_issued;
    }
}

__device__ __forceinline__ void gg_store_pair(
    void *__restrict__ out, int out_dt, size_t idx, float v0, float v1, bool vc1
) {
    if (out_dt == 0) {
        __nv_bfloat16 *ob = (__nv_bfloat16 *)out;
        ob[idx] = __float2bfloat16(v0);
        if (vc1) ob[idx + 1] = __float2bfloat16(v1);
    } else if (out_dt == 1) {
        float *of = (float *)out;
        of[idx] = v0;
        if (vc1) of[idx + 1] = v1;
    } else {
        uint16_t pk;
        asm("cvt.rn.satfinite.e4m3x2.f32 %0, %1, %2;" : "=h"(pk) : "f"(v1), "f"(v0));
        uint8_t *o8 = (uint8_t *)out;
        o8[idx] = (uint8_t)(pk & 0xffu);
        if (vc1) o8[idx + 1] = (uint8_t)(pk >> 8);
    }
}

__device__ __forceinline__ void gg_store_slow_epilogue(
    void *__restrict__ out,
    const void *__restrict__ bias,
    const float acc[128],
    int g, int64_t my_m0, int mend, int n0, int N,
    float ag, float out_inv_scale, int ep, int bias_is_f32, int out_dt,
    int r0_local, int r1_local, int c_sub
) {
    int64_t mr0 = my_m0 + (int64_t)r0_local;
    int64_t mr1 = my_m0 + (int64_t)r1_local;
    bool vr0 = (mr0 >= 0 && mr0 < (int64_t)mend);
    bool vr1 = (mr1 >= 0 && mr1 < (int64_t)mend);
    if (!vr0 && !vr1) return;
    #pragma unroll
    for (int nt = 0; nt < 32; ++nt) {
        int64_t col = (int64_t)n0 + (int64_t)(nt * 8 + c_sub);
        if (col >= (int64_t)N) continue;
        bool vc1 = (col + 1 < (int64_t)N);
        float b0 = 0.0f, b1 = 0.0f;
        if (bias) {
            size_t bi = (size_t)g * (size_t)N + (size_t)col;
            if (bias_is_f32) {
                const float *bf = (const float *)bias;
                b0 = bf[bi]; if (vc1) b1 = bf[bi + 1];
            } else {
                const __nv_bfloat16 *bb = (const __nv_bfloat16 *)bias;
                b0 = __bfloat162float(bb[bi]); if (vc1) b1 = __bfloat162float(bb[bi + 1]);
            }
        }
        if (vr0) {
            float v0 = gg_apply_act(acc[4 * nt] * ag + b0, ep) * out_inv_scale;
            float v1 = vc1 ? (gg_apply_act(acc[4 * nt + 1] * ag + b1, ep) * out_inv_scale) : 0.0f;
            gg_store_pair(out, out_dt, (size_t)mr0 * (size_t)N + (size_t)col, v0, v1, vc1);
        }
        if (vr1) {
            float v0 = gg_apply_act(acc[4 * nt + 2] * ag + b0, ep) * out_inv_scale;
            float v1 = vc1 ? (gg_apply_act(acc[4 * nt + 3] * ag + b1, ep) * out_inv_scale) : 0.0f;
            gg_store_pair(out, out_dt, (size_t)mr1 * (size_t)N + (size_t)col, v0, v1, vc1);
        }
    }
}

#endif /* __CUDA_ARCH_FEAT_SM90_ALL */

} // namespace alien_hopper
#endif /* ALIEN_ML_HOPPER_GROUPED_EPILOGUE_CUH */
