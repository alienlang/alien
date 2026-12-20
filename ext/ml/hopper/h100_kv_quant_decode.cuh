/* Alien-ML Hopper sm_90a Quantized KV-Cache Flash-Decode (INT8 & HW FP8-E4M3FN) (<= 350 lines).
 * Hopper sm_90a optimizations & numerical guarantees:
 *   - 2-warp CTA (64 threads, cooperative D-split 64+64, ~6.2 KB SMEM -> high occupancy across 132 SMs).
 *   - ONLY 2x LDG.128 for K + 2x LDG.128 for V per 16-token page (HALF the HBM3 traffic of BF16).
 *   - Native BF16 Tensor Core mma.m16n8k16: Q stays native BF16 (ZERO BF16->FP16 narrowing),
 *     every INT8 (-127..127) & FP8-E4M3 (-448..448) value is bit-exact in BF16, and P preserves
 *     full 8-bit FP32 exponent (zero underflow at score gaps >= 20).
 *   - Online-normalized running mean o_acc prevents large-V overflow; separate (m, l) avoids LSE cancellation.
 *   - Invalid physical pages masked to -INFINITY; out-of-range context_lens (<0 or >max_blocks*16) write NaN.
 */
#ifndef ALIEN_ML_H100_KV_QUANT_DECODE_CUH
#define ALIEN_ML_H100_KV_QUANT_DECODE_CUH

#include "h100_kv_quant_write.cuh"
#include "h100_flash_decode.cuh"

__device__ __forceinline__ uint32_t h100_e4m3x2_to_bf16x2(uint16_t e) {
    uint32_t h = h100_cvt_e4m3x2_to_f16x2(e);
    float2 f = __half22float2(*reinterpret_cast<const __half2 *>(&h));
    __nv_bfloat162 b = __floats2bfloat162_rn(f.x, f.y);
    return *reinterpret_cast<const uint32_t *>(&b);
}

__device__ __forceinline__ void h100_i8x4_to_bf16x4(uint32_t q, uint32_t &b01, uint32_t &b23) {
    float f0 = (float)(int8_t)(q & 0xFFu);
    float f1 = (float)(int8_t)((q >> 8) & 0xFFu);
    float f2 = (float)(int8_t)((q >> 16) & 0xFFu);
    float f3 = (float)(int8_t)((q >> 24) & 0xFFu);
    __nv_bfloat162 p0 = __floats2bfloat162_rn(f0, f1);
    __nv_bfloat162 p1 = __floats2bfloat162_rn(f2, f3);
    b01 = *reinterpret_cast<const uint32_t *>(&p0);
    b23 = *reinterpret_cast<const uint32_t *>(&p1);
}

template <bool IS_FP8>
__device__ __forceinline__ void h100_u4_q8_to_bf16x16(uint4 q, uint4 &out_a, uint4 &out_b) {
    if constexpr (IS_FP8) {
        out_a.x = h100_e4m3x2_to_bf16x2((uint16_t)(q.x & 0xFFFFu));
        out_a.y = h100_e4m3x2_to_bf16x2((uint16_t)(q.x >> 16));
        out_a.z = h100_e4m3x2_to_bf16x2((uint16_t)(q.y & 0xFFFFu));
        out_a.w = h100_e4m3x2_to_bf16x2((uint16_t)(q.y >> 16));
        out_b.x = h100_e4m3x2_to_bf16x2((uint16_t)(q.z & 0xFFFFu));
        out_b.y = h100_e4m3x2_to_bf16x2((uint16_t)(q.z >> 16));
        out_b.z = h100_e4m3x2_to_bf16x2((uint16_t)(q.w & 0xFFFFu));
        out_b.w = h100_e4m3x2_to_bf16x2((uint16_t)(q.w >> 16));
    } else {
        h100_i8x4_to_bf16x4(q.x, out_a.x, out_a.y);
        h100_i8x4_to_bf16x4(q.y, out_a.z, out_a.w);
        h100_i8x4_to_bf16x4(q.z, out_b.x, out_b.y);
        h100_i8x4_to_bf16x4(q.w, out_b.z, out_b.w);
    }
}

template <bool IS_FP8>
__global__ void __launch_bounds__(64, 8)
k_h100_kvq_decode_tc2w_splitk(
    const __nv_bfloat16 *__restrict__ Q,
    const uint8_t *__restrict__ K_cache,
    const uint8_t *__restrict__ V_cache,
    const float *__restrict__ K_scales,
    const float *__restrict__ V_scales,
    const int32_t *__restrict__ block_table,
    const int32_t *__restrict__ context_lens,
    float *__restrict__ part_o,
    float *__restrict__ part_lse,
    int B, int Hq, int Hkv, int max_blocks, int num_pages, int S, float scale) {

    constexpr int D = 128;
    constexpr int PAGE = 16;

    int s_id = blockIdx.x;
    int hkv  = blockIdx.y;
    int b_id = blockIdx.z;
    if (b_id >= B || hkv >= Hkv || s_id >= S) return;

    int gqa = Hq / Hkv;
    int hq_base = hkv * gqa;
    int64_t raw_tkv = (int64_t)context_lens[b_id];
    int64_t max_tkv = (int64_t)max_blocks * PAGE;

    int tid  = threadIdx.x;
    int warp = tid >> 5;
    int lane = tid & 31;
    int grp  = lane >> 2;
    int tig  = lane & 3;
    int d_base = warp * 64;
    int d_load = d_base + tig * 16;

    /* Fail loud with NaN on corrupt device context_lens (< 0 or > max_blocks * 16). */
    if (raw_tkv < 0 || raw_tkv > max_tkv) {
        if (grp < gqa && warp == 0 && tig == 0) {
            int64_t lidx = (((int64_t)b_id * Hq + (hq_base + grp)) * S + s_id) * 2;
            part_lse[lidx + 0] = NAN;
            part_lse[lidx + 1] = NAN;
        }
        return;
    }

    int64_t Tkv = raw_tkv;
    if (Tkv == 0) {
        if (grp < gqa && warp == 0 && tig == 0) {
            int64_t lidx = (((int64_t)b_id * Hq + (hq_base + grp)) * S + s_id) * 2;
            part_lse[lidx + 0] = -INFINITY;
            part_lse[lidx + 1] = 0.0f;
        }
        return;
    }

    int64_t tok_per_split = (((Tkv + S - 1) / S) + PAGE - 1) & ~(int64_t)(PAGE - 1);
    int64_t t_start = (int64_t)s_id * tok_per_split;
    int64_t t_end   = (t_start + tok_per_split < Tkv) ? (t_start + tok_per_split) : Tkv;

    if (t_start >= t_end) {
        if (grp < gqa && warp == 0 && tig == 0) {
            int64_t lidx = (((int64_t)b_id * Hq + (hq_base + grp)) * S + s_id) * 2;
            part_lse[lidx + 0] = -INFINITY;
            part_lse[lidx + 1] = 0.0f;
        }
        return;
    }

    /* Total SMEM: 2 KB sm_qk + 4 KB warp-private sm_v + ~140 B per-token scales = ~6.2 KB/CTA. */
    __shared__ __align__(128) float sm_qk[2][2][8][16];
    __shared__ __align__(128) uint8_t sm_v[2][16][128];
    __shared__ float sm_ks[2][16];
    __shared__ float sm_vs[2][16];
    __shared__ float sm_vs_max[2];

    /* Load native BF16 Q ONCE unmodified (0-ULP mantissa preservation; exact FP64 fallback handles any extreme tile). */
    const __nv_bfloat16 *q_head = (grp < gqa) ? (Q + ((int64_t)b_id * Hq + (hq_base + grp)) * D) : nullptr;
    uint4 qa = {0,0,0,0}, qb = {0,0,0,0};
    if (q_head != nullptr) {
        qa = h100_ld_nc_v4(q_head + d_load);
        qb = h100_ld_nc_v4(q_head + d_load + 8);
    }

    const int32_t *bt_row = block_table + (int64_t)b_id * max_blocks;

    int sw_c0 = (tig * 2) ^ grp;
    int sw_c1 = (tig * 2 + 1) ^ grp;
    int lm_sub = lane >> 3;
    int lm_r   = ((lm_sub & 1) << 3) | (lane & 7);
    int lm_r7  = lm_r & 7;
    int lm_hi  = lm_sub >> 1;

    float m_st = -INFINITY;
    float l_st = 0.0f;
    float o_acc[8][2] = {{0,0},{0,0},{0,0},{0,0},{0,0},{0,0},{0,0},{0,0}};
    int buf = 0;

    /* Software-pipelined prefetch of page 0 K/V loads with physical bounds guard. */
    int64_t p_idx_cur = t_start >> 4;
    int phys_cur  = (p_idx_cur < max_blocks) ? bt_row[p_idx_cur] : -1;
    bool valid_cur = ((unsigned)phys_cur < (unsigned)num_pages);
    int64_t pb_cur = valid_cur ? (((int64_t)phys_cur * Hkv + hkv) * PAGE) : 0;
    uint4 kq0 = (valid_cur && t_start + grp < t_end)     ? h100_ld_nc_v4(K_cache + (pb_cur + grp) * D + d_load)     : make_uint4(0,0,0,0);
    uint4 kq1 = (valid_cur && t_start + 8 + grp < t_end) ? h100_ld_nc_v4(K_cache + (pb_cur + 8 + grp) * D + d_load) : make_uint4(0,0,0,0);
    uint4 vq0 = (valid_cur && t_start + grp < t_end)     ? h100_ld_nc_v4(V_cache + (pb_cur + grp) * D + d_load)     : make_uint4(0,0,0,0);
    uint4 vq1 = (valid_cur && t_start + 8 + grp < t_end) ? h100_ld_nc_v4(V_cache + (pb_cur + 8 + grp) * D + d_load) : make_uint4(0,0,0,0);

    for (int64_t t_base = t_start; t_base < t_end; t_base += PAGE) {
        bool page_valid = valid_cur;
        int64_t pb_tile = pb_cur;
        if (tid < 16) {
            int64_t tk = t_base + tid;
            float ks_v = (page_valid && tk < t_end) ? __ldg(K_scales + pb_cur + tid) : 0.0f;
            float vs_v = (page_valid && tk < t_end) ? __ldg(V_scales + pb_cur + tid) : 0.0f;
            sm_ks[buf][tid] = ks_v;
            sm_vs[buf][tid] = vs_v;
            float vm = fabsf(vs_v);
            #pragma unroll
            for (int o = 8; o > 0; o >>= 1) vm = h100_fmax_nan(vm, __shfl_xor_sync(0x0000FFFFu, vm, o, 16));
            if (tid == 0) sm_vs_max[buf] = vm;
        }

        uint4 k0a, k0b, k1a, k1b;
        h100_u4_q8_to_bf16x16<IS_FP8>(kq0, k0a, k0b);
        h100_u4_q8_to_bf16x16<IS_FP8>(kq1, k1a, k1b);

        uint4 v0a, v0b, v1a, v1b;
        h100_u4_q8_to_bf16x16<IS_FP8>(vq0, v0a, v0b);
        h100_u4_q8_to_bf16x16<IS_FP8>(vq1, v1a, v1b);

        /* Prefetch NEXT page's K & V so HBM3 fetch overlaps with QK^T + barrier + softmax + PV. */
        int64_t t_next = t_base + PAGE;
        if (t_next < t_end) {
            int64_t p_idx_n = t_next >> 4;
            int phys_n = (p_idx_n < max_blocks) ? bt_row[p_idx_n] : -1;
            valid_cur = ((unsigned)phys_n < (unsigned)num_pages);
            pb_cur = valid_cur ? (((int64_t)phys_n * Hkv + hkv) * PAGE) : 0;
            kq0 = (valid_cur && t_next + grp < t_end)     ? h100_ld_nc_v4(K_cache + (pb_cur + grp) * D + d_load)     : make_uint4(0,0,0,0);
            kq1 = (valid_cur && t_next + 8 + grp < t_end) ? h100_ld_nc_v4(K_cache + (pb_cur + 8 + grp) * D + d_load) : make_uint4(0,0,0,0);
            vq0 = (valid_cur && t_next + grp < t_end)     ? h100_ld_nc_v4(V_cache + (pb_cur + grp) * D + d_load)     : make_uint4(0,0,0,0);
            vq1 = (valid_cur && t_next + 8 + grp < t_end) ? h100_ld_nc_v4(V_cache + (pb_cur + 8 + grp) * D + d_load) : make_uint4(0,0,0,0);
        }

        float c0 = 0.0f, c1 = 0.0f, d2 = 0.0f, d3 = 0.0f;
        h100_mma_m16n8k16_f32<false>(c0, c1, d2, d3, qa.x, 0u, qa.y, 0u, k0a.x, k0a.y);
        h100_mma_m16n8k16_f32<false>(c0, c1, d2, d3, qa.z, 0u, qa.w, 0u, k0a.z, k0a.w);
        h100_mma_m16n8k16_f32<false>(c0, c1, d2, d3, qb.x, 0u, qb.y, 0u, k0b.x, k0b.y);
        h100_mma_m16n8k16_f32<false>(c0, c1, d2, d3, qb.z, 0u, qb.w, 0u, k0b.z, k0b.w);

        float e0 = 0.0f, e1 = 0.0f;
        d2 = 0.0f; d3 = 0.0f;
        h100_mma_m16n8k16_f32<false>(e0, e1, d2, d3, qa.x, 0u, qa.y, 0u, k1a.x, k1a.y);
        h100_mma_m16n8k16_f32<false>(e0, e1, d2, d3, qa.z, 0u, qa.w, 0u, k1a.z, k1a.w);
        h100_mma_m16n8k16_f32<false>(e0, e1, d2, d3, qb.x, 0u, qb.y, 0u, k1b.x, k1b.y);
        h100_mma_m16n8k16_f32<false>(e0, e1, d2, d3, qb.z, 0u, qb.w, 0u, k1b.z, k1b.w);

        sm_qk[buf][warp][grp][tig * 2 + 0]     = c0;
        sm_qk[buf][warp][grp][tig * 2 + 1]     = c1;
        sm_qk[buf][warp][grp][8 + tig * 2 + 0] = e0;
        sm_qk[buf][warp][grp][8 + tig * 2 + 1] = e1;

        *reinterpret_cast<uint4 *>(&sm_v[warp][grp][sw_c0 * 16])     = v0a;
        *reinterpret_cast<uint4 *>(&sm_v[warp][grp][sw_c1 * 16])     = v0b;
        *reinterpret_cast<uint4 *>(&sm_v[warp][grp + 8][sw_c0 * 16]) = v1a;
        *reinterpret_cast<uint4 *>(&sm_v[warp][grp + 8][sw_c1 * 16]) = v1b;

        __syncthreads();

        /* Online softmax: (a) hot FP32 path; (b) widened FP64 combine when MMA partials a,b are finite & |ks|,|scale|<=1e20;
         * (c) exact cancellation-safe banded FP64 recomputation from Q,K when a or b is nonfinite or |ks|>1e20 or |scale|>1e20. */
        auto scale_kd = [&](float a, float b, float ks, int idx) -> float {
            float ab = a + b, ab_ks = ab * ks, r = ab_ks * scale;
            double ks_sc = (double)ks * (double)scale;
            bool sc_ok = isfinite(ks_sc) && fabs(ks_sc) <= 1.0e20 && fabsf(ks) <= 1.0e20f && fabsf(scale) <= 1.0e20f;
            if (isfinite(ab) && isfinite(ab_ks) && isfinite(r) && sc_ok) return r;
            if (isfinite(a) && isfinite(b) && sc_ok) return (float)((((double)a + (double)b) * (double)ks) * (double)scale);
            return (q_head != nullptr) ? h100_exact_qk_dot_q8_f64<IS_FP8>(q_head, K_cache + (pb_tile + idx) * D, ks, scale) : 0.0f;
        };
        int i0 = tig * 2, i1 = i0 + 1, i2 = 8 + i0, i3 = 8 + i1;
        float s0 = (page_valid && t_base + i0 < t_end) ? scale_kd(sm_qk[buf][0][grp][i0], sm_qk[buf][1][grp][i0], sm_ks[buf][i0], i0) : -INFINITY;
        float s1 = (page_valid && t_base + i1 < t_end) ? scale_kd(sm_qk[buf][0][grp][i1], sm_qk[buf][1][grp][i1], sm_ks[buf][i1], i1) : -INFINITY;
        float s2 = (page_valid && t_base + i2 < t_end) ? scale_kd(sm_qk[buf][0][grp][i2], sm_qk[buf][1][grp][i2], sm_ks[buf][i2], i2) : -INFINITY;
        float s3 = (page_valid && t_base + i3 < t_end) ? scale_kd(sm_qk[buf][0][grp][i3], sm_qk[buf][1][grp][i3], sm_ks[buf][i3], i3) : -INFINITY;

        float mt = h100_fmax_nan(h100_fmax_nan(s0, s1), h100_fmax_nan(s2, s3));
        mt = h100_fmax_nan(mt, __shfl_xor_sync(0xFFFFFFFFu, mt, 1, 4));
        mt = h100_fmax_nan(mt, __shfl_xor_sync(0xFFFFFFFFu, mt, 2, 4));

        float m_new = h100_fmax_nan(m_st, mt);
        float alpha = (m_st == -INFINITY) ? 0.0f : expf(m_st - m_new);
        float p0 = (s0 == -INFINITY) ? 0.0f : expf(s0 - m_new);
        float p1 = (s1 == -INFINITY) ? 0.0f : expf(s1 - m_new);
        float p2 = (s2 == -INFINITY) ? 0.0f : expf(s2 - m_new);
        float p3 = (s3 == -INFINITY) ? 0.0f : expf(s3 - m_new);
        float lt = (p0 + p1) + (p2 + p3);
        lt += __shfl_xor_sync(0xFFFFFFFFu, lt, 1, 4);
        lt += __shfl_xor_sync(0xFFFFFFFFu, lt, 2, 4);

        /* Online-normalized running mean: |o_acc| <= max|V| prevents large-V overflow! */
        float l_scaled = l_st * alpha;
        float l_new = l_scaled + lt;
        float inv_l = (l_new > 0.0f) ? (1.0f / l_new) : 0.0f;
        float keep = l_scaled * inv_l;
        #pragma unroll
        for (int nc = 0; nc < 8; ++nc) { o_acc[nc][0] *= keep; o_acc[nc][1] *= keep; }
        m_st = m_new;
        l_st = l_new;

        float vs_max = sm_vs_max[buf];
        if (!isfinite(vs_max)) { m_st = NAN; l_st = NAN; }
        bool norm_vm = (vs_max >= 1.0e-30f && isfinite(vs_max));
        float inv_vm = norm_vm ? ((0.5f * inv_l) / vs_max) : 0.0f;
        auto sv = [&](float v) -> float {
            return norm_vm ? (v * inv_vm) : ((vs_max > 0.0f && isfinite(vs_max)) ? ((v / vs_max) * (0.5f * inv_l)) : 0.0f);
        };
        uint32_t pa0 = h100_pack2_from_f32<false>(p0 * sv(sm_vs[buf][i0]), p1 * sv(sm_vs[buf][i1]));
        uint32_t pa2 = h100_pack2_from_f32<false>(p2 * sv(sm_vs[buf][i2]), p3 * sv(sm_vs[buf][i3]));
        float2 b0 = __bfloat1622float2(*reinterpret_cast<const __nv_bfloat162 *>(&pa0));
        float2 b2 = __bfloat1622float2(*reinterpret_cast<const __nv_bfloat162 *>(&pa2));
        float wt = (fabsf(b0.x) + fabsf(b0.y)) + (fabsf(b2.x) + fabsf(b2.y));
        wt += __shfl_xor_sync(0xFFFFFFFFu, wt, 1, 4);
        wt += __shfl_xor_sync(0xFFFFFFFFu, wt, 2, 4);
        float tw = keep + 2.0f * wt, fix = (tw > 1.0f) ? (1.0f / tw) : 1.0f, fix2 = 2.0f * fix;
        bool huge_vm = (vs_max > 1.0e38f);
        float v_post = huge_vm ? vs_max : (fix2 * vs_max);
        #pragma unroll
        for (int pair = 0; pair < 4; ++pair) {
            int cc = ((pair << 1) | lm_hi) ^ lm_r7;
            uint32_t vb0, vb1, vb2, vb3;
            h100_ldmatrix_x4_trans(vb0, vb1, vb2, vb3, &sm_v[warp][lm_r][cc * 16]);
            float t0 = 0.0f, t1 = 0.0f, t2 = 0.0f, t3 = 0.0f, z2 = 0.0f, z3 = 0.0f;
            h100_mma_m16n8k16_f32<false>(t0, t1, z2, z3, pa0, 0u, pa2, 0u, vb0, vb1);
            h100_mma_m16n8k16_f32<false>(t2, t3, z2, z3, pa0, 0u, pa2, 0u, vb2, vb3);
            auto av = [&](float &a, float t) { a = a * fix + (huge_vm ? ((t * fix2) * vs_max) : (t * v_post)); };
            av(o_acc[2 * pair][0], t0); av(o_acc[2 * pair][1], t1);
            av(o_acc[2 * pair + 1][0], t2); av(o_acc[2 * pair + 1][1], t3);
        }
        __syncwarp();
        buf ^= 1;
    }

    if (grp < gqa) {
        int hq = hq_base + grp;
        bool bad = isnan(m_st) || isnan(l_st) || (isinf(m_st) && m_st > 0.0f);
        if (warp == 0 && tig == 0) {
            int64_t lidx = (((int64_t)b_id * Hq + hq) * S + s_id) * 2;
            part_lse[lidx + 0] = bad ? NAN : ((l_st > 0.0f) ? m_st : -INFINITY);
            part_lse[lidx + 1] = bad ? NAN : l_st;
        }
        int64_t po = (((int64_t)b_id * Hq + hq) * S + s_id) * D + d_base;
        #pragma unroll
        for (int nc = 0; nc < 8; ++nc)
            *reinterpret_cast<float2 *>(part_o + po + nc * 8 + tig * 2) =
                bad ? make_float2(NAN, NAN) : make_float2(o_acc[nc][0], o_acc[nc][1]);
    }
}

static inline int h100_pick_kvq_splits(int B, int Hkv, int Tkv) {
    int64_t base = (int64_t)B * Hkv;
    int max_s = (Tkv / 128 > 1) ? (Tkv / 128) : 1;
    if (max_s > 64) max_s = 64;
    int s = 1;
    while (s * 2 <= max_s && base * s * 2 <= (int64_t)ALIEN_H100_SM_COUNT * 8) s *= 2;
    return s;
}

#ifndef ALIEN_H100_CPU_EMUL_TU
static inline cudaError_t h100_launch_kvq_decode(
    const __nv_bfloat16 *Q, const uint8_t *K_cache, const uint8_t *V_cache,
    const float *K_scales, const float *V_scales,
    const int32_t *block_table, const int32_t *context_lens,
    __nv_bfloat16 *O, float *part_o, float *part_lse,
    int B, int Hq, int Hkv, int max_blocks, int num_pages, int S, float scale, bool is_fp8, cudaStream_t stream) {
    dim3 grid(S, Hkv, B);
    if (is_fp8) {
        k_h100_kvq_decode_tc2w_splitk<true><<<grid, 64, 0, stream>>>(
            Q, K_cache, V_cache, K_scales, V_scales, block_table, context_lens,
            part_o, part_lse, B, Hq, Hkv, max_blocks, num_pages, S, scale);
    } else {
        k_h100_kvq_decode_tc2w_splitk<false><<<grid, 64, 0, stream>>>(
            Q, K_cache, V_cache, K_scales, V_scales, block_table, context_lens,
            part_o, part_lse, B, Hq, Hkv, max_blocks, num_pages, S, scale);
    }
    cudaError_t err = cudaGetLastError();
    if (err != cudaSuccess) return err;
    k_h100_flash_decode_reduce<false><<<dim3(Hq, B), 128, 0, stream>>>(part_o, part_lse, (uint16_t *)O, B, Hq, S);
    return cudaGetLastError();
}
#endif

#endif /* ALIEN_ML_H100_KV_QUANT_DECODE_CUH */
