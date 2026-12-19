/* Alien-ML Hopper sm_90a Hardware-Accelerated Paged KV-Cache Quantizing Writer (<= 350 lines).
 * Uses native sm_90a cvt.rn.satfinite.e4m3x2.f32 for FP8-E4M3FN and symmetric INT8 per-token FP32 scales.
 * Contract: page_size == 16, D == 128; non-negative slot_mapping entries must be unique within a call
 * and < (int64_t)num_pages * 16 (negative slots are skipped; out-of-range slots are safely skipped).
 */
#ifndef ALIEN_ML_H100_KV_QUANT_WRITE_CUH
#define ALIEN_ML_H100_KV_QUANT_WRITE_CUH

#include "h100_tma_common.cuh"

template <bool IS_FP8>
__global__ void __launch_bounds__(256)
k_h100_kvq_write_paged(const __nv_bfloat16 *__restrict__ k_new,
                       const __nv_bfloat16 *__restrict__ v_new,
                       uint8_t *__restrict__ k_cache,
                       uint8_t *__restrict__ v_cache,
                       float *__restrict__ k_scales,
                       float *__restrict__ v_scales,
                       const int32_t *__restrict__ slot_mapping,
                       int n_tok, int Hkv, int page_size, int num_pages) {
    constexpr int D = 128;
    int warp = threadIdx.x >> 5;
    int lane = threadIdx.x & 31;
    int64_t pair_id = (int64_t)blockIdx.x * 8 + warp;
    int64_t total_pairs = (int64_t)n_tok * Hkv;
    if (pair_id >= total_pairs) return;
    int tok = (int)(pair_id / Hkv);
    int hkv = (int)(pair_id - (int64_t)tok * Hkv);
    int slot = slot_mapping[tok];
    int64_t cap = (int64_t)num_pages * page_size;
    if (slot < 0 || (int64_t)slot >= cap) return;
    int blk = slot / page_size;
    int off = slot - blk * page_size;

    const __nv_bfloat162 *kp = reinterpret_cast<const __nv_bfloat162 *>(k_new + pair_id * D);
    const __nv_bfloat162 *vp = reinterpret_cast<const __nv_bfloat162 *>(v_new + pair_id * D);
    float2 kf0 = __bfloat1622float2(kp[lane * 2 + 0]);
    float2 kf1 = __bfloat1622float2(kp[lane * 2 + 1]);
    float2 vf0 = __bfloat1622float2(vp[lane * 2 + 0]);
    float2 vf1 = __bfloat1622float2(vp[lane * 2 + 1]);

    float ka = h100_fmax_nan(h100_fmax_nan(fabsf(kf0.x), fabsf(kf0.y)),
                             h100_fmax_nan(fabsf(kf1.x), fabsf(kf1.y)));
    float va = h100_fmax_nan(h100_fmax_nan(fabsf(vf0.x), fabsf(vf0.y)),
                             h100_fmax_nan(fabsf(vf1.x), fabsf(vf1.y)));
    #pragma unroll
    for (int o = 16; o > 0; o >>= 1) {
        ka = h100_fmax_nan(ka, __shfl_xor_sync(0xFFFFFFFFu, ka, o));
        va = h100_fmax_nan(va, __shfl_xor_sync(0xFFFFFFFFu, va, o));
    }
    constexpr float QMAX = IS_FP8 ? 448.0f : 127.0f;
    float ks = isnan(ka) ? NAN : fmaxf(ka / QMAX, 1.0e-30f);
    float vs = isnan(va) ? NAN : fmaxf(va / QMAX, 1.0e-30f);
    float iks = (isnan(ks) || isinf(ks)) ? 0.0f : (1.0f / ks);
    float ivs = (isnan(vs) || isinf(vs)) ? 0.0f : (1.0f / vs);

    int64_t sc_idx = ((int64_t)blk * Hkv + hkv) * page_size + off;
    if (lane == 0) {
        k_scales[sc_idx] = ks;
        v_scales[sc_idx] = vs;
    }

    uint32_t kq, vq;
    if constexpr (IS_FP8) {
        uint16_t k0 = h100_cvt_f32x2_to_e4m3x2(kf0.x * iks, kf0.y * iks);
        uint16_t k1 = h100_cvt_f32x2_to_e4m3x2(kf1.x * iks, kf1.y * iks);
        uint16_t v0 = h100_cvt_f32x2_to_e4m3x2(vf0.x * ivs, vf0.y * ivs);
        uint16_t v1 = h100_cvt_f32x2_to_e4m3x2(vf1.x * ivs, vf1.y * ivs);
        kq = (uint32_t)k0 | ((uint32_t)k1 << 16);
        vq = (uint32_t)v0 | ((uint32_t)v1 << 16);
    } else {
        auto q8 = [](float x) -> uint8_t {
            if (isnan(x)) return 0u;
            int r = __float2int_rn(fminf(fmaxf(x, -127.0f), 127.0f));
            return (uint8_t)(int8_t)r;
        };
        kq = (uint32_t)q8(kf0.x * iks) | ((uint32_t)q8(kf0.y * iks) << 8) |
             ((uint32_t)q8(kf1.x * iks) << 16) | ((uint32_t)q8(kf1.y * iks) << 24);
        vq = (uint32_t)q8(vf0.x * ivs) | ((uint32_t)q8(vf0.y * ivs) << 8) |
             ((uint32_t)q8(vf1.x * ivs) << 16) | ((uint32_t)q8(vf1.y * ivs) << 24);
    }
    int64_t kv_off = sc_idx * D + lane * 4;
    *reinterpret_cast<uint32_t *>(k_cache + kv_off) = kq;
    *reinterpret_cast<uint32_t *>(v_cache + kv_off) = vq;
}

#endif /* ALIEN_ML_H100_KV_QUANT_WRITE_CUH */
