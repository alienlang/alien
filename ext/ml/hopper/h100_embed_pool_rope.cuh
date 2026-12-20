/*
 * Alien-ML Hopper (sm_90a) Ragged FP64 Pool + L2 Norm & Fused Dh=64 QKV+RoPE
 *
 *   - k_h100_embed_pool_l2norm_bf16: Fail-closed total_tok bounds guard, exact FP64 mean-pool
 *     accumulation without FP32 staging truncation (2^-133 / 2^18 -> 1.0f), and zero-row
 *     eps == 0.0f guard (outputs 0.0f, never NaN).
 *   - k_h100_qkv_rope_d64_bf16: 64-bit indexed fused QKV split + RoPE for head_dim = 64.
 */
#ifndef ALIEN_H100_EMBED_POOL_ROPE_CUH
#define ALIEN_H100_EMBED_POOL_ROPE_CUH

#include "h100_tma_common.cuh"

__device__ __forceinline__ void h100_cp_async_16b_zero(void *smem_ptr, const void *gmem_ptr, bool pred) {
    uint32_t smem_addr = static_cast<uint32_t>(__cvta_generic_to_shared(smem_ptr));
    if (pred) {
        asm volatile("cp.async.cg.shared.global.L2::128B [%0], [%1], 16;\n"
                     :: "r"(smem_addr), "l"(gmem_ptr) : "memory");
    } else {
        asm volatile("st.shared.v4.u32 [%0], {0,0,0,0};\n" :: "r"(smem_addr) : "memory");
    }
}

__device__ __forceinline__ uint32_t h100_smem_ld_u32(const uint16_t *p) {
    uint32_t u; memcpy(&u, p, 4); return u;
}

__device__ __forceinline__ bool h100_u32_bf16x2_has_nonfin(uint32_t u) {
    return ((u & 0x7F80u) == 0x7F80u) || (((u >> 16) & 0x7F80u) == 0x7F80u);
}

/* Outlined exact IEEE-754 FP64 row attention for adversarial non-finite/overflow/subnormal rows. */
template <int D, bool IS_CAUSAL>
__device__ __noinline__ void h100_embed_varlen_exact_row_f64(
    const uint16_t *__restrict__ Q,
    const uint16_t *__restrict__ K,
    const uint16_t *__restrict__ V,
    uint16_t *__restrict__ O,
    int s0, int seq_len, int q_rel, int hq, int hkv, int Hq,
    int64_t q_stride_t, int64_t k_stride_t, int64_t v_stride_t,
    float scale) {

    const int lane = (int)threadIdx.x & 31;
    const int kv_end = IS_CAUSAL ? (q_rel + 1) : seq_len;
    const uint16_t *q_ptr = Q + (int64_t)(s0 + q_rel) * q_stride_t + (int64_t)hq * D;

    double q_f[D / 32];
    #pragma unroll
    for (int i = 0; i < D / 32; ++i) {
        __nv_bfloat16 b; uint16_t raw = __ldg(q_ptr + lane + i * 32); memcpy(&b, &raw, 2);
        q_f[i] = (double)__bfloat162float(b);
    }

    double o_f[D / 32];
    #pragma unroll
    for (int i = 0; i < D / 32; ++i) o_f[i] = 0.0;
    double m_d = -INFINITY;
    double l_d = 0.0;

    for (int t = 0; t < kv_end; ++t) {
        const uint16_t *k_ptr = K + (int64_t)(s0 + t) * k_stride_t + (int64_t)hkv * D;
        const uint16_t *v_ptr = V + (int64_t)(s0 + t) * v_stride_t + (int64_t)hkv * D;
        double dot = 0.0;
        #pragma unroll
        for (int i = 0; i < D / 32; ++i) {
            __nv_bfloat16 bk; uint16_t rk = __ldg(k_ptr + lane + i * 32); memcpy(&bk, &rk, 2);
            dot += q_f[i] * (double)__bfloat162float(bk);
        }
        #pragma unroll
        for (int off = 16; off > 0; off >>= 1) {
            unsigned int lo = __double2loint(dot), hi = __double2hiint(dot);
            dot += __hiloint2double(__shfl_xor_sync(0xFFFFFFFFu, hi, off), __shfl_xor_sync(0xFFFFFFFFu, lo, off));
        }
        double s = dot * (double)scale;
        double nm = (isnan(s) || isnan(m_d)) ? (double)NAN : ((s > m_d) ? s : m_d);
        double alpha = (l_d == 0.0 || (m_d == -INFINITY && nm == -INFINITY)) ? 0.0 : exp(m_d - nm);
        double p     = (s == -INFINITY && nm == -INFINITY) ? 0.0 : exp(s - nm);
        double nl    = l_d * alpha + p;
        double w_old = (nl > 0.0) ? ((l_d * alpha) / nl) : 0.0;
        double w_new = (nl > 0.0) ? (p / nl) : ((s == -INFINITY && nm == -INFINITY) ? 0.0 : (double)NAN);
        #pragma unroll
        for (int i = 0; i < D / 32; ++i) {
            __nv_bfloat16 bv; uint16_t rv = __ldg(v_ptr + lane + i * 32); memcpy(&bv, &rv, 2);
            double vf = (double)__bfloat162float(bv);
            o_f[i] = ((t == 0) ? 0.0 : (o_f[i] * w_old)) + w_new * vf;
        }
        m_d = nm; l_d = nl;
    }

    bool all_zero_l = (l_d == 0.0 || isnan(l_d));
    uint16_t *o_ptr = O + (int64_t)(s0 + q_rel) * Hq * D + (int64_t)hq * D;
    #pragma unroll
    for (int i = 0; i < D / 32; ++i) {
        __nv_bfloat16 ob = __float2bfloat16_rn(all_zero_l ? NAN : (float)o_f[i]);
        uint16_t raw = 0; memcpy(&raw, &ob, 2);
        o_ptr[lane + i * 32] = raw;
    }
}

/* Outlined per-row masked m16n8k16 MMA for rare causal diagonal tiles containing non-finite V.
 * Executes the exact same HW m16n8k16 instruction in the exact same kt order as the fast path,
 * replacing only future V[k > qr] with +0.0 so earlier causal rows are bit-identical. */
template <int STRIDE>
__device__ __noinline__ float4 h100_embed_masked_mma_16(
    float4 acc, uint32_t p0, uint32_t p1, uint32_t p2, uint32_t p3,
    const uint16_t (*sm_v_tile)[STRIDE], int k0, int ks, int wq0, int gr, int dc) {
    int ks_k0 = ks + k0;
    for (int r = 0; r < 16; ++r) {
        int ql = wq0 + r;
        float t0 = acc.x, t1 = acc.y, t2 = acc.z, t3 = acc.w;
        uint32_t b0 = (uint32_t)((ks_k0     <= ql) ? sm_v_tile[k0    ][dc] : 0u) |
                      ((uint32_t)((ks_k0 + 1 <= ql) ? sm_v_tile[k0 + 1][dc] : 0u) << 16);
        uint32_t b1 = (uint32_t)((ks_k0 + 8 <= ql) ? sm_v_tile[k0 + 8][dc] : 0u) |
                      ((uint32_t)((ks_k0 + 9 <= ql) ? sm_v_tile[k0 + 9][dc] : 0u) << 16);
        h100_mma_m16n8k16_f32<false>(t0, t1, t2, t3, p0, p1, p2, p3, b0, b1);
        if (gr == r)          { acc.x = t0; acc.y = t1; }
        else if (gr + 8 == r) { acc.z = t2; acc.w = t3; }
    }
    return acc;
}

/* O(B) single-CTA validation pre-kernel for packed cu_seqlens (writes *d_bad = 0 or 1).
 * Enforces exact packed coverage: cu_seqlens[0] == 0, cu_seqlens[B] == total_tok,
 * monotonic non-decreasing spans, and (max_seqlen <= 0 || seq_len <= max_seqlen). */
__global__ void __launch_bounds__(256, 4)
k_h100_embed_validate_cu(
    const int32_t *__restrict__ cu_seqlens,
    int B, int total_tok, int max_seqlen,
    int *__restrict__ d_bad) {

    const int tid = (int)threadIdx.x;
    bool bad_local = false;
    if (tid == 0) {
        if (__ldg(cu_seqlens) != 0 || __ldg(cu_seqlens + B) != total_tok) bad_local = true;
    }
    for (int64_t i = tid; i < (int64_t)B; i += 256) {
        int64_t c0 = (int64_t)__ldg(cu_seqlens + i);
        int64_t c1 = (int64_t)__ldg(cu_seqlens + i + 1);
        int64_t sl = c1 - c0;
        if (c0 < 0 || c1 < c0 || c1 > (int64_t)total_tok) bad_local = true;
        if (max_seqlen > 0 && sl > (int64_t)max_seqlen) bad_local = true;
    }
    int bad = __syncthreads_or(bad_local) ? 1 : 0;
    if (tid == 0) *d_bad = bad;
}

__global__ void __launch_bounds__(256, 4)
k_h100_embed_pool_l2norm_bf16(
    const uint16_t *__restrict__ H,
    const int32_t *__restrict__ cu_seqlens,
    const int *__restrict__ d_bad,
    uint16_t *__restrict__ Y,
    int B, int D, int total_tok, int pool_mode, float eps) {

    const int b = (int)blockIdx.x;
    if (b >= B) return;
    const int tid  = (int)threadIdx.x;
    const int lane = tid & 31;
    const int warp = tid >> 5;
    (void)total_tok;

    uint16_t *ob = Y + (int64_t)b * D;
    bool bad_cu = false;
    if (d_bad != nullptr) {
        bad_cu = (__ldg(d_bad) != 0);
    } else {
        bool bl = (tid == 0) && (__ldg(cu_seqlens) != 0 || __ldg(cu_seqlens + B) != total_tok);
        for (int i = tid; i < B; i += 256) {
            int64_t c0 = (int64_t)__ldg(cu_seqlens + i);
            int64_t c1 = (int64_t)__ldg(cu_seqlens + i + 1);
            if (c0 < 0 || c1 < c0 || c1 > (int64_t)total_tok) bl = true;
        }
        bad_cu = (__syncthreads_or(bl) != 0);
    }
    if (bad_cu) {
        for (int64_t d = tid; d < D; d += 256) ob[d] = 0x7FC0u; /* BF16 qNaN */
        return;
    }

    const int64_t s0 = (int64_t)__ldg(cu_seqlens + b);
    const int64_t s1 = (int64_t)__ldg(cu_seqlens + b + 1);
    const int64_t seq_len = s1 - s0;
    if (seq_len == 0) {
        for (int64_t d = tid; d < D; d += 256) ob[d] = 0;
        return;
    }

    double sq = 0.0;
    __shared__ __align__(16) double sm_mean[4096];
    const bool fits_smem = (D <= 4096);

    if (pool_mode == 1) {
        double inv_len = 1.0 / (double)seq_len;
        for (int64_t d = tid; d < D; d += 256) {
            double s = 0.0;
            for (int t = 0; t < seq_len; ++t) {
                __nv_bfloat16 bv;
                uint16_t raw = __ldg(H + (int64_t)(s0 + t) * D + d);
                memcpy(&bv, &raw, 2);
                s += (double)__bfloat162float(bv);
            }
            double mv = s * inv_len;
            if (fits_smem) sm_mean[d] = mv;
            sq += mv * mv;
        }
    } else {
        int tok = (pool_mode == 0) ? (s1 - 1) : s0;
        const uint16_t *row = H + (int64_t)tok * D;
        for (int64_t d = tid; d < D; d += 256) {
            __nv_bfloat16 bv;
            uint16_t raw = __ldg(row + d);
            memcpy(&bv, &raw, 2);
            double v = (double)__bfloat162float(bv);
            if (fits_smem) sm_mean[d] = v;
            sq += v * v;
        }
    }

    #pragma unroll
    for (int off = 16; off > 0; off >>= 1) {
        unsigned int lo = __double2loint(sq), hi = __double2hiint(sq);
        sq += __hiloint2double(__shfl_xor_sync(0xFFFFFFFFu, hi, off), __shfl_xor_sync(0xFFFFFFFFu, lo, off));
    }
    __shared__ double sm_sq[8];
    if (lane == 0) sm_sq[warp] = sq;
    __syncthreads();

    if (tid == 0) {
        double tot = 0.0;
        for (int w = 0; w < 8; ++w) tot += sm_sq[w];
        double norm  = sqrt(tot);
        double denom = (isnan(norm) || norm > (double)eps) ? norm : (double)eps;
        sm_sq[0] = (denom == 0.0) ? 0.0 : (1.0 / denom);
    }
    __syncthreads();
    double inv_n = sm_sq[0];

    if (fits_smem) {
        for (int64_t d = tid; d < D; d += 256) {
            double mv = sm_mean[d];
            double out_d = (inv_n == 0.0 && !isnan(mv) && !isinf(mv)) ? 0.0 : (mv * inv_n);
            __nv_bfloat16 b = __float2bfloat16_rn((float)out_d);
            uint16_t raw = 0; memcpy(&raw, &b, 2);
            ob[d] = raw;
        }
    } else if (pool_mode == 1) {
        double inv_len = 1.0 / (double)seq_len;
        for (int64_t d = tid; d < D; d += 256) {
            double s = 0.0;
            for (int t = 0; t < seq_len; ++t) {
                __nv_bfloat16 bv;
                uint16_t raw = __ldg(H + (int64_t)(s0 + t) * D + d);
                memcpy(&bv, &raw, 2);
                s += (double)__bfloat162float(bv);
            }
            double mv = s * inv_len;
            double out_d = (inv_n == 0.0 && !isnan(mv) && !isinf(mv)) ? 0.0 : (mv * inv_n);
            __nv_bfloat16 b = __float2bfloat16_rn((float)out_d);
            uint16_t raw = 0; memcpy(&raw, &b, 2);
            ob[d] = raw;
        }
    } else {
        int tok = (pool_mode == 0) ? (s1 - 1) : s0;
        const uint16_t *row = H + (int64_t)tok * D;
        for (int64_t d = tid; d < D; d += 256) {
            __nv_bfloat16 bv;
            uint16_t raw = __ldg(row + d);
            memcpy(&bv, &raw, 2);
            double v = (double)__bfloat162float(bv);
            double out_d = (inv_n == 0.0 && !isnan(v) && !isinf(v)) ? 0.0 : (v * inv_n);
            __nv_bfloat16 b = __float2bfloat16_rn((float)out_d);
            uint16_t out_raw = 0; memcpy(&out_raw, &b, 2);
            ob[d] = out_raw;
        }
    }
}

/* Fused RoPE + Q/K/V split for head_dim = 64 (Llama-3 1B), full 64-bit indexing. */
__global__ void __launch_bounds__(256, 4)
k_h100_qkv_rope_d64_bf16(
    const uint16_t *__restrict__ QKV,
    const float *__restrict__ cos_tab,
    const float *__restrict__ sin_tab,
    const int32_t *__restrict__ pos_ids,
    uint16_t *__restrict__ Q_out,
    uint16_t *__restrict__ K_out,
    uint16_t *__restrict__ V_out,
    int n_tok, int Hq, int Hkv, int max_pos) {

    const int tok = (int)blockIdx.x;
    if (tok >= n_tok) return;
    const int64_t tot_h = (int64_t)Hq + 2ll * (int64_t)Hkv;
    const int64_t n_pairs = tot_h * 32ll;
    const int pos = __ldg(pos_ids + tok);
    const bool valid_pos = ((unsigned)pos < (unsigned)max_pos);
    const float *cp = valid_pos ? (cos_tab + (int64_t)pos * 32ll) : nullptr;
    const float *sp = valid_pos ? (sin_tab + (int64_t)pos * 32ll) : nullptr;
    const uint16_t *src = QKV + (int64_t)tok * (tot_h * 64ll);

    for (int64_t idx = (int64_t)threadIdx.x; idx < n_pairs; idx += 256) {
        int64_t h = idx >> 5;
        int i = (int)(idx & 31);
        uint16_t r0 = __ldg(src + h * 64ll + i), r1 = __ldg(src + h * 64ll + 32 + i);
        if (h < (int64_t)Hq + Hkv) {
            __nv_bfloat16 b0, b1; memcpy(&b0, &r0, 2); memcpy(&b1, &r1, 2);
            float x0 = __bfloat162float(b0), x1 = __bfloat162float(b1);
            float c = valid_pos ? __ldg(cp + i) : NAN, s = valid_pos ? __ldg(sp + i) : NAN;
            __nv_bfloat16 o0 = __float2bfloat16_rn(x0 * c - x1 * s), o1 = __float2bfloat16_rn(x1 * c + x0 * s);
            uint16_t u0 = 0, u1 = 0; memcpy(&u0, &o0, 2); memcpy(&u1, &o1, 2);
            uint16_t *dst = (h < Hq) ? (Q_out + ((int64_t)tok * Hq + h) * 64ll)
                                     : (K_out + ((int64_t)tok * Hkv + (h - Hq)) * 64ll);
            dst[i] = u0; dst[32 + i] = u1;
        } else {
            uint16_t *dst = V_out + ((int64_t)tok * Hkv + (h - Hq - Hkv)) * 64ll;
            dst[i] = r0; dst[32 + i] = r1;
        }
    }
}

#endif /* ALIEN_H100_EMBED_POOL_ROPE_CUH */
