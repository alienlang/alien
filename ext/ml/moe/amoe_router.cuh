/* AlienMoE -- Deterministic Top-K Router (Softmax and DeepSeek-V3 Sigmoid+Bias
 * Group-Limited Top-K) + FP64 m40 auxiliary load-balance loss reduction.
 * Uses shared-memory warp tables (0 stack frame, 0 spills) and exact 32-lane tree.
 */
#ifndef AMOE_ROUTER_CUH
#define AMOE_ROUTER_CUH

#include "amoe_common.cuh"
#include "alien_moe_cuda.h"

#define AMOE_ROUTER_WARPS_PER_CTA 4

__device__ __forceinline__ float amoe_load_logit(const void *ptr, int32_t idx, int32_t is_bf16) {
    if (is_bf16) return amoe_bf16_bits_to_f32(static_cast<const uint16_t *>(ptr)[idx]);
    return static_cast<const float *>(ptr)[idx];
}

__device__ __forceinline__ uint64_t amoe_warp_max_u64(uint64_t v) {
    #pragma unroll
    for (int off = 16; off >= 1; off >>= 1) {
        uint64_t o = __shfl_xor_sync(0xffffffffu, v, off);
        if (o > v) v = o;
    }
    return v;
}

__device__ __forceinline__ int amoe_is_nan_f32(float x) {
    return (amoe_f32_to_bits(x) & 0x7fffffffu) > 0x7f800000u;
}

__device__ __forceinline__ int amoe_is_inf_f32(float x) {
    return (amoe_f32_to_bits(x) & 0x7fffffffu) == 0x7f800000u;
}

__device__ __forceinline__ int amoe_is_finite_f32(float x) {
    return (amoe_f32_to_bits(x) & 0x7fffffffu) < 0x7f800000u;
}

__device__ __forceinline__ float amoe_canon_nan(float x) {
    return amoe_is_nan_f32(x) ? amoe_bits_to_f32(AMOE_QNAN_BITS) : x;
}

/* 1 warp per token; dynamic smem sized strictly to E for 100% SM occupancy. */
__global__ void amoe_router_topk_kernel(
    const void *__restrict__ logits,
    const float *__restrict__ router_bias,
    int32_t *__restrict__ out_topk_idx,
    float *__restrict__ out_topk_w,
    int32_t B, int32_t E, int32_t K,
    int32_t logits_is_bf16, int32_t router_mode,
    int32_t renorm, int32_t n_group, int32_t topk_group,
    float routed_scaling_factor, float norm_eps) {

    extern __shared__ uint64_t smem_u64[];
    int32_t E_pad = (E + 1) & ~1; /* even for 8B uint64_t alignment */
    uint64_t *s_k_all = smem_u64;
    float    *s_x_all = reinterpret_cast<float *>(s_k_all + (size_t)AMOE_ROUTER_WARPS_PER_CTA * E_pad);
    float    *s_s_all = s_x_all + (size_t)AMOE_ROUTER_WARPS_PER_CTA * E_pad;
    float    *s_g_all = s_s_all + (size_t)AMOE_ROUTER_WARPS_PER_CTA * E_pad;
    __shared__ uint64_t s_gk[AMOE_ROUTER_WARPS_PER_CTA][16];
    __shared__ int32_t  s_sel_i[AMOE_ROUTER_WARPS_PER_CTA][16];
    __shared__ float    s_sel_v[AMOE_ROUTER_WARPS_PER_CTA][16];

    int32_t w = (int32_t)(threadIdx.x >> 5);
    int32_t lane = (int32_t)(threadIdx.x & 31);
    int32_t t = (int32_t)blockIdx.x * AMOE_ROUTER_WARPS_PER_CTA + w;
    if (t >= B) return;

    const int32_t base = t * E;
    float *xw = s_x_all + (size_t)w * E_pad;
    float *sw = s_s_all + (size_t)w * E_pad;
    float *gw = s_g_all + (size_t)w * E_pad;
    uint64_t *kw = s_k_all + (size_t)w * E_pad;

    int local_nan = 0;
    float local_max = amoe_bits_to_f32(0xff800000u);
    for (int32_t j = lane; j < E; j += 32) {
        float x = amoe_load_logit(logits, base + j, logits_is_bf16);
        xw[j] = x;
        if (amoe_is_nan_f32(x)) local_nan = 1;
        if (!amoe_is_nan_f32(x) && x > local_max) local_max = x;
    }

    int any_nan = (__ballot_sync(0xffffffffu, local_nan != 0) != 0u);
    if (router_mode == AMOE_ROUTER_SOFTMAX) {
        #pragma unroll
        for (int off = 16; off >= 1; off >>= 1) {
            float o = __shfl_xor_sync(0xffffffffu, local_max, off);
            if (o > local_max) local_max = o;
        }
        int row_nan = any_nan || (amoe_f32_to_bits(local_max) == 0xff800000u);
        int max_is_inf = amoe_is_inf_f32(local_max);
        float lane_exp_sum = 0.0f;
        for (int32_t j = lane; j < E; j += 32) {
            float x = xw[j];
            float er = row_nan ? amoe_bits_to_f32(AMOE_QNAN_BITS)
                               : (max_is_inf ? ((x == local_max) ? 1.0f : 0.0f)
                                             : amoe_expf_det(amoe_fadd_rn(x, -local_max)));
            sw[j] = er;
            lane_exp_sum = amoe_fadd_rn(lane_exp_sum, er);
            kw[j] = amoe_rank_key_u64(x, (uint32_t)j);
        }
        float all_sum = amoe_warp_sum_det(lane_exp_sum);
        __syncwarp(0xffffffffu);

        float sel_sum = 0.0f;
        for (int32_t k = 0; k < K; ++k) {
            uint64_t best = 0ull;
            int32_t best_j = -1;
            for (int32_t j = lane; j < E; j += 32) {
                uint64_t kv = kw[j];
                if (kv > best) { best = kv; best_j = j; }
            }
            uint64_t gbest = amoe_warp_max_u64(best);
            int32_t win_e = (int32_t)(0xFFFFFFFFu - (uint32_t)(gbest & 0xFFFFFFFFull));
            if (best_j >= 0 && best == gbest) kw[best_j] = 0ull;
            __syncwarp(0xffffffffu);
            if (lane == 0) {
                float wer = sw[win_e];
                s_sel_i[w][k] = win_e;
                s_sel_v[w][k] = wer;
                sel_sum = amoe_fadd_rn(sel_sum, wer);
            }
        }
        if (lane == 0) {
            float denom = renorm ? sel_sum : all_sum;
            for (int32_t k = 0; k < K; ++k) {
                out_topk_idx[t * K + k] = s_sel_i[w][k];
                float val = row_nan ? amoe_bits_to_f32(AMOE_QNAN_BITS)
                                    : amoe_fmul_rn(amoe_fdiv_rn(s_sel_v[w][k], denom), routed_scaling_factor);
                out_topk_w[t * K + k] = amoe_canon_nan(val);
            }
        }
        return;
    }

    int local_nonfin = local_nan;
    for (int32_t j = lane; j < E; j += 32) {
        float s = amoe_fdiv_rn(1.0f, amoe_fadd_rn(1.0f, amoe_expf_det(-xw[j])));
        float b = router_bias ? router_bias[j] : 0.0f;
        if (router_bias && !amoe_is_finite_f32(b)) local_nonfin = 1;
        float g = amoe_fadd_rn(s, b);
        sw[j] = s;
        gw[j] = g;
        kw[j] = amoe_rank_key_u64(g, (uint32_t)j);
    }
    int any_nonfin = (__ballot_sync(0xffffffffu, local_nonfin != 0) != 0u);
    __syncwarp(0xffffffffu);

    if (n_group >= 2) {
        int32_t gsz = E / n_group;
        for (int32_t gr = 0; gr < n_group; ++gr) {
            int32_t g_lo = gr * gsz, g_hi = g_lo + gsz;
            uint64_t b1 = 0ull, b2 = 0ull;
            for (int32_t j = g_lo + lane; j < g_hi; j += 32) {
                uint64_t kv = kw[j];
                if (kv > b1) { b2 = b1; b1 = kv; }
                else if (kv > b2) { b2 = kv; }
            }
            uint64_t gb1 = amoe_warp_max_u64(b1);
            uint64_t cand2 = (b1 == gb1) ? b2 : b1;
            uint64_t gb2 = amoe_warp_max_u64(cand2);
            if (lane == 0) {
                int32_t e1 = (int32_t)(0xFFFFFFFFu - (uint32_t)(gb1 & 0xFFFFFFFFull));
                int32_t e2 = (int32_t)(0xFFFFFFFFu - (uint32_t)(gb2 & 0xFFFFFFFFull));
                float gsum = amoe_fadd_rn(gw[e1], gw[e2]);
                if (amoe_is_nan_f32(gsum)) any_nonfin = 1;
                s_gk[w][gr] = amoe_rank_key_u64(gsum, (uint32_t)gr);
            }
        }
        any_nonfin = __shfl_sync(0xffffffffu, any_nonfin, 0);
        uint32_t keep_mask = 0u;
        if (lane == 0) {
            for (int32_t tg = 0; tg < topk_group; ++tg) {
                uint64_t best_g = 0ull;
                int32_t best_gr = 0;
                for (int32_t gr = 0; gr < n_group; ++gr) {
                    if (s_gk[w][gr] > best_g) { best_g = s_gk[w][gr]; best_gr = gr; }
                }
                keep_mask |= (1u << best_gr);
                s_gk[w][best_gr] = 0ull;
            }
        }
        keep_mask = __shfl_sync(0xffffffffu, keep_mask, 0);
        for (int32_t j = lane; j < E; j += 32) {
            if (((keep_mask >> (j / gsz)) & 1u) == 0u) kw[j] = 0ull;
        }
        __syncwarp(0xffffffffu);
    }

    float sel_sum = 0.0f;
    for (int32_t k = 0; k < K; ++k) {
        uint64_t best = 0ull;
        int32_t best_j = -1;
        for (int32_t j = lane; j < E; j += 32) {
            uint64_t kv = kw[j];
            if (kv > best) { best = kv; best_j = j; }
        }
        uint64_t gbest = amoe_warp_max_u64(best);
        int32_t win_e = (int32_t)(0xFFFFFFFFu - (uint32_t)(gbest & 0xFFFFFFFFull));
        if (best_j >= 0 && best == gbest) kw[best_j] = 0ull;
        __syncwarp(0xffffffffu);
        if (lane == 0) {
            float ws = sw[win_e];
            s_sel_i[w][k] = win_e;
            s_sel_v[w][k] = ws;
            sel_sum = amoe_fadd_rn(sel_sum, ws);
        }
    }

    if (lane == 0) {
        float denom = amoe_fadd_rn(sel_sum, norm_eps);
        for (int32_t k = 0; k < K; ++k) {
            out_topk_idx[t * K + k] = s_sel_i[w][k];
            float base_w = renorm ? amoe_fdiv_rn(s_sel_v[w][k], denom) : s_sel_v[w][k];
            float val = any_nonfin ? amoe_bits_to_f32(AMOE_QNAN_BITS)
                                   : amoe_fmul_rn(base_w, routed_scaling_factor);
            out_topk_w[t * K + k] = amoe_canon_nan(val);
        }
    }
}

/* 8 warps (256 th) per 32-token block (4 tokens/warp -> 8x faster, 0 stack). */
__global__ void amoe_aux_loss_part_kernel(
    const void *__restrict__ logits,
    const float *__restrict__ router_bias,
    double *__restrict__ aux_part_p,
    int32_t B, int32_t E, int32_t logits_is_bf16,
    int32_t router_mode, float norm_eps) {
    extern __shared__ double smem_aux[];
    int32_t E_pad = (E + 1) & ~1;
    int32_t w = (int32_t)(threadIdx.x >> 5);
    int32_t lane = (int32_t)(threadIdx.x & 31);
    double *s_acc = smem_aux + (size_t)w * E_pad;
    float  *s_x   = reinterpret_cast<float *>(smem_aux + 8ull * (size_t)E_pad) + (size_t)w * E_pad;
    float  *s_s   = reinterpret_cast<float *>(smem_aux + 8ull * (size_t)E_pad) + (8ull + (size_t)w) * E_pad;
    int32_t blk = (int32_t)blockIdx.x;
    int32_t t0 = (blk << 5) + (w << 2);
    int32_t t1 = (t0 + 4 < B) ? (t0 + 4) : B;

    for (int32_t j = lane; j < E; j += 32) s_acc[j] = 0.0;
    for (int32_t t = t0; t < t1; ++t) {
        const int32_t base = t * E;
        int local_nan = 0;
        float local_max = amoe_bits_to_f32(0xff800000u);
        for (int32_t j = lane; j < E; j += 32) {
            float x = amoe_load_logit(logits, base + j, logits_is_bf16);
            s_x[j] = x;
            if (amoe_is_nan_f32(x)) local_nan = 1;
            if (!amoe_is_nan_f32(x) && x > local_max) local_max = x;
        }
        int any_nan = (__ballot_sync(0xffffffffu, local_nan != 0) != 0u);
        if (router_mode == AMOE_ROUTER_SOFTMAX) {
            #pragma unroll
            for (int off = 16; off >= 1; off >>= 1) {
                float o = __shfl_xor_sync(0xffffffffu, local_max, off);
                if (o > local_max) local_max = o;
            }
            int row_nan = any_nan || (amoe_f32_to_bits(local_max) == 0xff800000u);
            int max_is_inf = amoe_is_inf_f32(local_max);
            float lane_sum = 0.0f;
            for (int32_t j = lane; j < E; j += 32) {
                float x = s_x[j];
                float er = row_nan ? amoe_bits_to_f32(AMOE_QNAN_BITS)
                                   : (max_is_inf ? ((x == local_max) ? 1.0f : 0.0f)
                                                 : amoe_expf_det(amoe_fadd_rn(x, -local_max)));
                s_s[j] = er;
                lane_sum = amoe_fadd_rn(lane_sum, er);
            }
            float all_sum = amoe_warp_sum_det(lane_sum);
            for (int32_t j = lane; j < E; j += 32) {
                float p = row_nan ? amoe_bits_to_f32(AMOE_QNAN_BITS) : amoe_fdiv_rn(s_s[j], all_sum);
                s_acc[j] += (double)p;
            }
        } else {
            int local_nf = local_nan;
            float lane_sum = 0.0f;
            for (int32_t j = lane; j < E; j += 32) {
                float s = amoe_fdiv_rn(1.0f, amoe_fadd_rn(1.0f, amoe_expf_det(-s_x[j])));
                if (router_bias && !amoe_is_finite_f32(router_bias[j])) local_nf = 1;
                s_s[j] = s;
                lane_sum = amoe_fadd_rn(lane_sum, s);
            }
            int any_nf = (__ballot_sync(0xffffffffu, local_nf != 0) != 0u);
            float all_sum = amoe_fadd_rn(amoe_warp_sum_det(lane_sum), norm_eps);
            for (int32_t j = lane; j < E; j += 32) {
                float p = any_nf ? amoe_bits_to_f32(AMOE_QNAN_BITS) : amoe_fdiv_rn(s_s[j], all_sum);
                s_acc[j] += (double)p;
            }
        }
    }
    __syncthreads();
    double *dst = aux_part_p + (size_t)blk * E;
    for (int32_t j = (int32_t)threadIdx.x; j < E; j += 256) {
        double tot = 0.0;
        #pragma unroll
        for (int ww = 0; ww < 8; ++ww) tot += smem_aux[(size_t)ww * E_pad + j];
        dst[j] = tot;
    }
}

__global__ void amoe_aux_loss_finalize_kernel(
    const double *__restrict__ aux_part_p,
    const int32_t *__restrict__ counts,
    float *__restrict__ out_aux_loss,
    int32_t B, int32_t E, int32_t K, int32_t num_blks, float aux_alpha) {
    __shared__ double sm[512];
    int32_t e = (int32_t)threadIdx.x;
    double val = 0.0;
    if (e < E) {
        double sum_p = 0.0;
        for (int32_t b = 0; b < num_blks; ++b) sum_p += aux_part_p[(size_t)b * E + e];
        double f_e = (double)counts[e] / (double)((int64_t)B * (int64_t)K);
        double p_e = sum_p / (double)B;
        val = f_e * p_e;
    }
    sm[e] = val;
    __syncthreads();
    for (int stride = 256; stride >= 1; stride >>= 1) {
        if (e < stride) sm[e] += sm[e + stride];
        __syncthreads();
    }
    if (e == 0) {
        double res = (double)aux_alpha * (double)E * sm[0];
        *out_aux_loss = amoe_canon_nan((float)res);
    }
}

#endif /* AMOE_ROUTER_CUH */
