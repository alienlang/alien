/* Alien-ML Hopper sm_90a Fused QKV Split + QK-RMSNorm + Half-Split RoPE + HND Transpose (<= 350 lines).
 * Hopper sm_90a optimizations:
 *   - 8 threads/head (D=128) or 16 threads/head (D=256): each thread holds paired (x0[8], x1[8])
 *     via 128-bit uint4 loads -> ZERO cross-thread shuffle for RoPE, 3/4-step shfl_xor RMSNorm (0 SMEM barriers!)
 *   - Head-first token-tiled grid (32 consecutive tokens of the same head per CTA) -> 100% contiguous
 *     128B HBM3 streaming bursts on HND output writes (fixes strided-write bottleneck!)
 *   - Zero-atomic deterministic 132-SM SMEM-reduced dw_q / dw_k backward fused with dqkv
 */
#ifndef ALIEN_ML_H100_FUSED_QKV_ROPE_CUH
#define ALIEN_ML_H100_FUSED_QKV_ROPE_CUH

#include "h100_tma_common.cuh"

/* Forward kernel: D=128 (TPH=8, 32 tokens/CTA) or D=256 (TPH=16, 16 tokens/CTA). */
template <int D, bool HAS_QKN, bool SAVE_RSTD>
__global__ void __launch_bounds__(256)
k_h100_fused_qkv_rope_fwd_bf16(const __nv_bfloat16 *__restrict__ qkv,
                               const float *__restrict__ cos_tab,
                               const float *__restrict__ sin_tab,
                               const __nv_bfloat16 *__restrict__ wq,
                               const __nv_bfloat16 *__restrict__ wk,
                               __nv_bfloat16 *__restrict__ q_out,
                               __nv_bfloat16 *__restrict__ k_out,
                               __nv_bfloat16 *__restrict__ v_out,
                               float *__restrict__ q_rstd,
                               float *__restrict__ k_rstd,
                               int n_tok, int hq, int hkv) {
    constexpr int D2 = D / 2, TPH = D2 / 8, TOK_PER_CTA = 256 / TPH;
    int64_t h_glob = blockIdx.y;
    int64_t htot = (int64_t)hq + 2LL * (int64_t)hkv;
    if (h_glob >= htot) return;
    int tok = blockIdx.x * TOK_PER_CTA + (threadIdx.x / TPH), lane_in_h = threadIdx.x & (TPH - 1);

    __shared__ float sm_w[D];
    bool is_q = (h_glob < hq);
    bool is_k = (!is_q && h_glob < hq + hkv);
    if constexpr (HAS_QKN) {
        if (is_q || is_k) {
            const __nv_bfloat16 *wp = is_q ? wq : wk;
            if (threadIdx.x < D) sm_w[threadIdx.x] = __bfloat162float(wp[threadIdx.x]);
        }
        __syncthreads();
    }
    bool valid = (tok < n_tok);
    int c0 = lane_in_h * 8;
    int c1 = c0 + D2;
    int64_t in_base = ((int64_t)tok * htot + h_glob) * D;
    uint4 v0 = valid ? h100_ld_nc_v4(qkv + in_base + c0) : make_uint4(0,0,0,0);
    uint4 v1 = valid ? h100_ld_nc_v4(qkv + in_base + c1) : make_uint4(0,0,0,0);

    if (!is_q && !is_k) {
        if (valid) {
            int hv = h_glob - hq - hkv;
            int64_t out_base = ((int64_t)hv * n_tok + tok) * D;
            h100_st_cs_v4(v_out + out_base + c0, v0);
            h100_st_cs_v4(v_out + out_base + c1, v1);
        }
        return;
    }

    const __nv_bfloat162 *p0 = reinterpret_cast<const __nv_bfloat162 *>(&v0);
    const __nv_bfloat162 *p1 = reinterpret_cast<const __nv_bfloat162 *>(&v1);
    float x0[8], x1[8];
    float ma = 0.0f;
    #pragma unroll
    for (int j = 0; j < 4; ++j) {
        float2 a = __bfloat1622float2(p0[j]), b = __bfloat1622float2(p1[j]);
        x0[2*j] = a.x; x0[2*j + 1] = a.y; x1[2*j] = b.x; x1[2*j + 1] = b.y;
        if constexpr (HAS_QKN) {
            ma = h100_fmax_nan(ma, h100_fmax_nan(fabsf(a.x), fabsf(a.y)));
            ma = h100_fmax_nan(ma, h100_fmax_nan(fabsf(b.x), fabsf(b.y)));
        }
    }
    if constexpr (HAS_QKN) {
        #pragma unroll
        for (int off = TPH / 2; off > 0; off >>= 1)
            ma = h100_fmax_nan(ma, __shfl_xor_sync(0xFFFFFFFFu, ma, off, TPH));
        /* Rescale large finite vectors (e.g. BF16 2^64) so sum-of-squares never overflows FP32. */
        bool rescale = (!isnan(ma) && !isinf(ma) && ma > 1.0e16f);
        float inv_s = rescale ? (1.0f / ma) : 1.0f;
        float ss = 0.0f;
        #pragma unroll
        for (int j = 0; j < 8; ++j) {
            float a = x0[j] * inv_s, b = x1[j] * inv_s;
            ss += a * a + b * b;
        }
        #pragma unroll
        for (int off = TPH / 2; off > 0; off >>= 1) ss += __shfl_xor_sync(0xFFFFFFFFu, ss, off, TPH);
        float eps_s = rescale ? (1.0e-6f * inv_s * inv_s) : 1.0e-6f;
        float rstd = rsqrtf(ss * (1.0f / (float)D) + eps_s) * inv_s;
        if constexpr (SAVE_RSTD) {
            if (valid && lane_in_h == 0) {
                if (is_q) q_rstd[h_glob * n_tok + tok] = rstd;
                else      k_rstd[(h_glob - hq) * n_tok + tok] = rstd;
            }
        }
        /* Keep RMSNorm -> weight -> RoPE in FP32 with zero intermediate BF16 cast (matches bwd). */
        #pragma unroll
        for (int j = 0; j < 8; ++j) {
            x0[j] = (x0[j] * rstd) * sm_w[c0 + j];
            x1[j] = (x1[j] * rstd) * sm_w[c1 + j];
        }
    }

    if (!valid) return;

    int64_t cs_base = (int64_t)tok * D2 + c0;
    float4 c_a = reinterpret_cast<const float4 *>(cos_tab + cs_base)[0];
    float4 c_b = reinterpret_cast<const float4 *>(cos_tab + cs_base)[1];
    float4 s_a = reinterpret_cast<const float4 *>(sin_tab + cs_base)[0];
    float4 s_b = reinterpret_cast<const float4 *>(sin_tab + cs_base)[1];
    float cv[8] = { c_a.x, c_a.y, c_a.z, c_a.w, c_b.x, c_b.y, c_b.z, c_b.w };
    float sv[8] = { s_a.x, s_a.y, s_a.z, s_a.w, s_b.x, s_b.y, s_b.z, s_b.w };

    uint4 o0, o1;
    __nv_bfloat162 *op0 = reinterpret_cast<__nv_bfloat162 *>(&o0);
    __nv_bfloat162 *op1 = reinterpret_cast<__nv_bfloat162 *>(&o1);
    #pragma unroll
    for (int j = 0; j < 4; ++j) {
        float y0a = x0[2*j]*cv[2*j] - x1[2*j]*sv[2*j];
        float y0b = x0[2*j+1]*cv[2*j+1] - x1[2*j+1]*sv[2*j+1];
        float y1a = x0[2*j]*sv[2*j] + x1[2*j]*cv[2*j];
        float y1b = x0[2*j+1]*sv[2*j+1] + x1[2*j+1]*cv[2*j+1];
        op0[j] = __floats2bfloat162_rn(y0a, y0b);
        op1[j] = __floats2bfloat162_rn(y1a, y1b);
    }

    __nv_bfloat16 *dst = is_q ? q_out : k_out;
    int h_local = is_q ? h_glob : (h_glob - hq);
    int64_t out_base = ((int64_t)h_local * n_tok + tok) * D;
    h100_st_cs_v4(dst + out_base + c0, o0);
    h100_st_cs_v4(dst + out_base + c1, o1);
}

#ifndef ALIEN_H100_CPU_EMUL_TU
static inline cudaError_t h100_launch_qkv_rope_fwd(
    const __nv_bfloat16 *qkv, const float *cos_tab, const float *sin_tab,
    const __nv_bfloat16 *wq, const __nv_bfloat16 *wk,
    __nv_bfloat16 *q_out, __nv_bfloat16 *k_out, __nv_bfloat16 *v_out,
    float *q_rstd, float *k_rstd,
    int n_tok, int hq, int hkv, int D, bool has_qkn, bool save_rstd, cudaStream_t stream) {
    if (n_tok == 0) return cudaSuccess;
    if (D != 128 && D != 256) return cudaErrorInvalidValue;
    int64_t htot = (int64_t)hq + 2LL * (int64_t)hkv;
    if (htot <= 0 || htot > 65535) return cudaErrorInvalidValue;
    int tok_per_cta = (D == 256) ? 16 : 32;
    int64_t x_blks = ((int64_t)n_tok + tok_per_cta - 1) / tok_per_cta;
    if (x_blks > 2147483647LL) return cudaErrorInvalidValue;
    dim3 grid((unsigned)x_blks, (unsigned)htot);
    if (D == 128) {
        if (has_qkn && save_rstd) k_h100_fused_qkv_rope_fwd_bf16<128, true, true><<<grid, 256, 0, stream>>>(qkv, cos_tab, sin_tab, wq, wk, q_out, k_out, v_out, q_rstd, k_rstd, n_tok, hq, hkv);
        else if (has_qkn)         k_h100_fused_qkv_rope_fwd_bf16<128, true, false><<<grid, 256, 0, stream>>>(qkv, cos_tab, sin_tab, wq, wk, q_out, k_out, v_out, q_rstd, k_rstd, n_tok, hq, hkv);
        else                      k_h100_fused_qkv_rope_fwd_bf16<128, false, false><<<grid, 256, 0, stream>>>(qkv, cos_tab, sin_tab, wq, wk, q_out, k_out, v_out, q_rstd, k_rstd, n_tok, hq, hkv);
    } else {
        if (has_qkn && save_rstd) k_h100_fused_qkv_rope_fwd_bf16<256, true, true><<<grid, 256, 0, stream>>>(qkv, cos_tab, sin_tab, wq, wk, q_out, k_out, v_out, q_rstd, k_rstd, n_tok, hq, hkv);
        else if (has_qkn)         k_h100_fused_qkv_rope_fwd_bf16<256, true, false><<<grid, 256, 0, stream>>>(qkv, cos_tab, sin_tab, wq, wk, q_out, k_out, v_out, q_rstd, k_rstd, n_tok, hq, hkv);
        else                      k_h100_fused_qkv_rope_fwd_bf16<256, false, false><<<grid, 256, 0, stream>>>(qkv, cos_tab, sin_tab, wq, wk, q_out, k_out, v_out, q_rstd, k_rstd, n_tok, hq, hkv);
    }
    return cudaGetLastError();
}
#endif

#include "h100_fused_qkv_rope_bwd.cuh"

#endif /* ALIEN_ML_H100_FUSED_QKV_ROPE_CUH */
