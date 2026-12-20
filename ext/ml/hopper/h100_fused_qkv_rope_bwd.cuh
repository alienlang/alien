/* Alien-ML Hopper sm_90a Fused QKV + QK-RMSNorm + Half-Split RoPE Backward + 0-Atomic dw (<= 350 lines).
 * Included by h100_fused_qkv_rope.cuh.
 * Numerical contract: fused FP32 recomputed RMSNorm backward (no intermediate BF16 cast rounding between
 * norm and RoPE, matching standard fused FlashAttention / TransformerEngine backward semantics).
 */
#ifndef ALIEN_ML_H100_FUSED_QKV_ROPE_BWD_CUH
#define ALIEN_ML_H100_FUSED_QKV_ROPE_BWD_CUH

#include "h100_tma_common.cuh"

template <int D, bool HAS_QKN>
__global__ void __launch_bounds__(256)
k_h100_fused_qkv_rope_bwd_bf16(const __nv_bfloat16 *__restrict__ qkv,
                               const float *__restrict__ cos_tab,
                               const float *__restrict__ sin_tab,
                               const __nv_bfloat16 *__restrict__ wq,
                               const __nv_bfloat16 *__restrict__ wk,
                               const float *__restrict__ q_rstd,
                               const float *__restrict__ k_rstd,
                               const __nv_bfloat16 *__restrict__ dq,
                               const __nv_bfloat16 *__restrict__ dk,
                               const __nv_bfloat16 *__restrict__ dv,
                               __nv_bfloat16 *__restrict__ dqkv,
                               float *__restrict__ dw_part,
                               int n_tok, int hq, int hkv, int stripes_per_head) {
    constexpr int D2 = D / 2;
    constexpr int TPH = D2 / 8;
    constexpr int TOK_PER_STEP = 256 / TPH;

    int h_glob = blockIdx.y;
    int64_t htot = (int64_t)hq + 2LL * (int64_t)hkv;
    if ((int64_t)h_glob >= htot) return;
    int64_t stripe = blockIdx.x;
    int64_t tok_per_stripe = (((int64_t)n_tok + stripes_per_head - 1LL) / stripes_per_head + TOK_PER_STEP - 1LL) & ~((int64_t)TOK_PER_STEP - 1LL);
    int64_t t_start = stripe * tok_per_stripe;
    int64_t t_end = t_start + tok_per_stripe;
    if (t_end > (int64_t)n_tok) t_end = (int64_t)n_tok;

    int local_tok = threadIdx.x / TPH;
    int lane_in_h = threadIdx.x & (TPH - 1);
    int c0 = lane_in_h * 8;
    int c1 = c0 + D2;

    bool is_q = (h_glob < hq);
    bool is_k = (!is_q && h_glob < hq + hkv);

    if (!is_q && !is_k) {
        int hv = h_glob - hq - hkv;
        for (int64_t tb = t_start; tb < t_end; tb += TOK_PER_STEP) {
            int64_t tok = tb + local_tok;
            if (tok < t_end) {
                int64_t g_off = ((int64_t)hv * n_tok + tok) * D;
                int64_t o_off = (tok * htot + h_glob) * D;
                uint4 g0 = h100_ld_nc_v4(dv + g_off + c0);
                uint4 g1 = h100_ld_nc_v4(dv + g_off + c1);
                h100_st_cs_v4(dqkv + o_off + c0, g0);
                h100_st_cs_v4(dqkv + o_off + c1, g1);
            }
        }
        return;
    }

    __shared__ float sm_w[D];
    __shared__ float sm_dw[TOK_PER_STEP * D];
    float dw0[8] = {0,0,0,0,0,0,0,0};
    float dw1[8] = {0,0,0,0,0,0,0,0};

    if constexpr (HAS_QKN) {
        const __nv_bfloat16 *wp = is_q ? wq : wk;
        if (threadIdx.x < D) sm_w[threadIdx.x] = __bfloat162float(wp[threadIdx.x]);
        __syncthreads();
    }

    const __nv_bfloat16 *dg_src = is_q ? dq : dk;
    const float *rstd_src = is_q ? q_rstd : k_rstd;
    int h_local = is_q ? h_glob : (h_glob - hq);

    for (int64_t tb = t_start; tb < t_end; tb += TOK_PER_STEP) {
        int64_t tok = tb + local_tok;
        bool valid = (tok < t_end);
        int64_t g_off = ((int64_t)h_local * n_tok + tok) * D;
        int64_t o_off = (tok * htot + h_glob) * D;
        uint4 g0v = valid ? h100_ld_nc_v4(dg_src + g_off + c0) : make_uint4(0,0,0,0);
        uint4 g1v = valid ? h100_ld_nc_v4(dg_src + g_off + c1) : make_uint4(0,0,0,0);
        int64_t cs_base = (int64_t)tok * D2 + c0;
        float4 c_a = valid ? reinterpret_cast<const float4 *>(cos_tab + cs_base)[0] : make_float4(0,0,0,0);
        float4 c_b = valid ? reinterpret_cast<const float4 *>(cos_tab + cs_base)[1] : make_float4(0,0,0,0);
        float4 s_a = valid ? reinterpret_cast<const float4 *>(sin_tab + cs_base)[0] : make_float4(0,0,0,0);
        float4 s_b = valid ? reinterpret_cast<const float4 *>(sin_tab + cs_base)[1] : make_float4(0,0,0,0);
        float cv[8] = { c_a.x, c_a.y, c_a.z, c_a.w, c_b.x, c_b.y, c_b.z, c_b.w };
        float sv[8] = { s_a.x, s_a.y, s_a.z, s_a.w, s_b.x, s_b.y, s_b.z, s_b.w };

        const __nv_bfloat162 *gp0 = reinterpret_cast<const __nv_bfloat162 *>(&g0v);
        const __nv_bfloat162 *gp1 = reinterpret_cast<const __nv_bfloat162 *>(&g1v);
        float dy0[8], dy1[8];
        #pragma unroll
        for (int j = 0; j < 4; ++j) {
            float2 a = __bfloat1622float2(gp0[j]);
            float2 b = __bfloat1622float2(gp1[j]);
            dy0[2*j]   = a.x*cv[2*j]   + b.x*sv[2*j];
            dy0[2*j+1] = a.y*cv[2*j+1] + b.y*sv[2*j+1];
            dy1[2*j]   = -a.x*sv[2*j]   + b.x*cv[2*j];
            dy1[2*j+1] = -a.y*sv[2*j+1] + b.y*cv[2*j+1];
        }

        if constexpr (HAS_QKN) {
            uint4 x0v = valid ? h100_ld_nc_v4(qkv + o_off + c0) : make_uint4(0,0,0,0);
            uint4 x1v = valid ? h100_ld_nc_v4(qkv + o_off + c1) : make_uint4(0,0,0,0);
            const __nv_bfloat162 *xp0 = reinterpret_cast<const __nv_bfloat162 *>(&x0v);
            const __nv_bfloat162 *xp1 = reinterpret_cast<const __nv_bfloat162 *>(&x1v);
            float rstd = valid ? rstd_src[(int64_t)h_local * n_tok + tok] : 0.0f;
            float x0[8], x1[8];
            bool lane_f64 = false;
            #pragma unroll
            for (int j = 0; j < 4; ++j) {
                float2 a = __bfloat1622float2(xp0[j]);
                float2 b = __bfloat1622float2(xp1[j]);
                x0[2*j] = a.x; x0[2*j+1] = a.y;
                x1[2*j] = b.x; x1[2*j+1] = b.y;
            }
            #pragma unroll
            for (int j = 0; j < 8; ++j) {
                float w0 = sm_w[c0 + j], w1 = sm_w[c1 + j];
                if (!isfinite(dy0[j]) || !isfinite(dy1[j]) ||
                    fabsf(dy0[j]) > 1.0e16f || fabsf(dy1[j]) > 1.0e16f ||
                    fabsf(w0) > 1.0e16f || fabsf(w1) > 1.0e16f ||
                    fabsf(dy0[j] * w0) > 1.0e16f || fabsf(dy1[j] * w1) > 1.0e16f) {
                    lane_f64 = true;
                }
            }
            /* Warp-uniform dispatch before forming dy*w or issuing shuffles: 100% compliant with 0xFFFFFFFFu mask! */
            if (__any_sync(0xFFFFFFFFu, lane_f64)) {
                double dot_d = 0.0, rstd_d = (double)rstd, u0d[8], u1d[8];
                #pragma unroll
                for (int j = 0; j < 4; ++j) {
                    float2 a = __bfloat1622float2(gp0[j]), b = __bfloat1622float2(gp1[j]);
                    int k0 = 2 * j, k1 = k0 + 1;
                    double d0a =  (double)a.x * (double)cv[k0] + (double)b.x * (double)sv[k0];
                    double d0b =  (double)a.y * (double)cv[k1] + (double)b.y * (double)sv[k1];
                    double d1a = -(double)a.x * (double)sv[k0] + (double)b.x * (double)cv[k0];
                    double d1b = -(double)a.y * (double)sv[k1] + (double)b.y * (double)cv[k1];
                    double n0a = (double)x0[k0] * rstd_d, n0b = (double)x0[k1] * rstd_d;
                    double n1a = (double)x1[k0] * rstd_d, n1b = (double)x1[k1] * rstd_d;
                    if (valid) {
                        dw0[k0] += (float)(d0a * n0a); dw0[k1] += (float)(d0b * n0b);
                        dw1[k0] += (float)(d1a * n1a); dw1[k1] += (float)(d1b * n1b);
                    }
                    u0d[k0] = d0a * (double)sm_w[c0 + k0]; u0d[k1] = d0b * (double)sm_w[c0 + k1];
                    u1d[k0] = d1a * (double)sm_w[c1 + k0]; u1d[k1] = d1b * (double)sm_w[c1 + k1];
                    dot_d += u0d[k0] * n0a + u0d[k1] * n0b + u1d[k0] * n1a + u1d[k1] * n1b;
                }
                #pragma unroll
                for (int off = TPH / 2; off > 0; off >>= 1) {
                    unsigned int lo = __double2loint(dot_d), hi = __double2hiint(dot_d);
                    lo = __shfl_xor_sync(0xFFFFFFFFu, lo, off, TPH);
                    hi = __shfl_xor_sync(0xFFFFFFFFu, hi, off, TPH);
                    dot_d += __hiloint2double(hi, lo);
                }
                double coeff_d = dot_d * (1.0 / (double)D);
                #pragma unroll
                for (int j = 0; j < 8; ++j) {
                    dy0[j] = (float)((u0d[j] - ((double)x0[j] * rstd_d) * coeff_d) * rstd_d);
                    dy1[j] = (float)((u1d[j] - ((double)x1[j] * rstd_d) * coeff_d) * rstd_d);
                }
            } else {
                float dot = 0.0f, u0[8], u1[8];
                #pragma unroll
                for (int j = 0; j < 8; ++j) {
                    float nx0 = x0[j] * rstd, nx1 = x1[j] * rstd;
                    if (valid) { dw0[j] += dy0[j] * nx0; dw1[j] += dy1[j] * nx1; }
                    u0[j] = dy0[j] * sm_w[c0 + j];
                    u1[j] = dy1[j] * sm_w[c1 + j];
                    dot += u0[j] * nx0 + u1[j] * nx1;
                }
                #pragma unroll
                for (int off = TPH / 2; off > 0; off >>= 1)
                    dot += __shfl_xor_sync(0xFFFFFFFFu, dot, off, TPH);
                float coeff = dot * (1.0f / (float)D);
                #pragma unroll
                for (int j = 0; j < 8; ++j) {
                    dy0[j] = (u0[j] - (x0[j] * rstd) * coeff) * rstd;
                    dy1[j] = (u1[j] - (x1[j] * rstd) * coeff) * rstd;
                }
            }
        }

        if (valid) {
            uint4 d0v, d1v;
            __nv_bfloat162 *dp0 = reinterpret_cast<__nv_bfloat162 *>(&d0v);
            __nv_bfloat162 *dp1 = reinterpret_cast<__nv_bfloat162 *>(&d1v);
            #pragma unroll
            for (int j = 0; j < 4; ++j) {
                dp0[j] = __floats2bfloat162_rn(dy0[2*j], dy0[2*j+1]);
                dp1[j] = __floats2bfloat162_rn(dy1[2*j], dy1[2*j+1]);
            }
            h100_st_cs_v4(dqkv + o_off + c0, d0v);
            h100_st_cs_v4(dqkv + o_off + c1, d1v);
        }
    }

    if constexpr (HAS_QKN) {
        #pragma unroll
        for (int j = 0; j < 8; ++j) {
            sm_dw[local_tok * D + c0 + j] = dw0[j];
            sm_dw[local_tok * D + c1 + j] = dw1[j];
        }
        __syncthreads();
        if (threadIdx.x < D) {
            float sum = 0.0f;
            for (int r = 0; r < TOK_PER_STEP; ++r) sum += sm_dw[r * D + threadIdx.x];
            int part_row = h_glob * stripes_per_head + stripe;
            dw_part[(int64_t)part_row * D + threadIdx.x] = sum;
        }
    }
}

/* Coalesced 2D multilevel tree reduction (32 rows/CTA, 32-wide coalesced d-tiles) -> strict O(log n_rows) span! */
__global__ void __launch_bounds__(512)
k_h100_qkv_rope_dw_tree_step(const float *__restrict__ src,
                             float *__restrict__ dst_f32,
                             __nv_bfloat16 *__restrict__ dst_bf16,
                             int64_t n_rows, int D) {
    int tx = threadIdx.x;  /* 0..31 coalesced along D */
    int ty = threadIdx.y;  /* 0..15 row lane */
    int d = (int)blockIdx.x * 32 + tx;
    /* Note: launcher enforces D in {128, 256} (exact multiples of 32), so no thread diverges before __syncthreads(). */
    bool d_valid = (d < D);
    int64_t r0 = (int64_t)blockIdx.y * 32LL + ty;
    int64_t r1 = r0 + 16LL;
    float v = (d_valid && r0 < n_rows) ? src[r0 * D + d] : 0.0f;
    if (d_valid && r1 < n_rows) v += src[r1 * D + d];
    __shared__ float sm[16][32];
    sm[ty][tx] = v;
    __syncthreads();
    if (ty < 8) sm[ty][tx] += sm[ty + 8][tx];
    __syncthreads();
    if (ty < 4) sm[ty][tx] += sm[ty + 4][tx];
    __syncthreads();
    if (ty < 2) sm[ty][tx] += sm[ty + 2][tx];
    __syncthreads();
    if (ty == 0 && d_valid) {
        float res = sm[0][tx] + sm[1][tx];
        if (dst_bf16 != nullptr) dst_bf16[d] = __float2bfloat16_rn(res);
        else                     dst_f32[(int64_t)blockIdx.y * D + d] = res;
    }
}

static inline int h100_qkv_rope_bwd_stripes(int hq, int hkv) {
    int64_t htot = (int64_t)hq + 2LL * (int64_t)hkv;
    if (htot <= 0 || htot > 65535) return 0;
    int64_t stripes = ((int64_t)ALIEN_H100_SM_COUNT * 6 + htot - 1) / htot;
    if (stripes < 4) stripes = 4;
    if (stripes > 32) stripes = 32;
    return (int)stripes;
}

static inline int64_t h100_qkv_rope_bwd_tree_scratch_rows(int64_t n_rows) {
    int64_t extra = 0;
    while (n_rows > 32) {
        n_rows = (n_rows + 31) / 32;
        extra += n_rows;
    }
    return extra;
}

#ifndef ALIEN_H100_CPU_EMUL_TU
static inline cudaError_t h100_run_dw_tree_reduce(const float *src, float *scratch,
                                                  __nv_bfloat16 *dst_bf16,
                                                  int64_t n_rows, int D, cudaStream_t stream) {
    dim3 blk(32u, 16u);
    const float *cur = src;
    float *sc = scratch;
    while (n_rows > 32) {
        int64_t next_rows = (n_rows + 31) / 32;
        dim3 grd((unsigned)((D + 31) / 32), (unsigned)next_rows);
        k_h100_qkv_rope_dw_tree_step<<<grd, blk, 0, stream>>>(cur, sc, nullptr, n_rows, D);
        cudaError_t err = cudaGetLastError();
        if (err != cudaSuccess) return err;
        cur = sc;
        sc += next_rows * D;
        n_rows = next_rows;
    }
    dim3 grd_fin((unsigned)((D + 31) / 32), 1u);
    k_h100_qkv_rope_dw_tree_step<<<grd_fin, blk, 0, stream>>>(cur, nullptr, dst_bf16, n_rows, D);
    return cudaGetLastError();
}

static inline cudaError_t h100_launch_qkv_rope_bwd(
    const __nv_bfloat16 *qkv, const float *cos_tab, const float *sin_tab,
    const __nv_bfloat16 *wq, const __nv_bfloat16 *wk,
    const float *q_rstd, const float *k_rstd,
    const __nv_bfloat16 *dq, const __nv_bfloat16 *dk, const __nv_bfloat16 *dv,
    __nv_bfloat16 *dqkv, __nv_bfloat16 *dw_q, __nv_bfloat16 *dw_k, float *dw_part,
    int n_tok, int hq, int hkv, int D, bool has_qkn, cudaStream_t stream) {
    if (D != 128 && D != 256) return cudaErrorInvalidValue;
    if (n_tok == 0) {
        if (has_qkn) {
            cudaError_t e0 = cudaMemsetAsync(dw_q, 0, (size_t)D * sizeof(__nv_bfloat16), stream);
            if (e0 != cudaSuccess) return e0;
            return cudaMemsetAsync(dw_k, 0, (size_t)D * sizeof(__nv_bfloat16), stream);
        }
        return cudaSuccess;
    }
    int64_t htot = (int64_t)hq + 2LL * (int64_t)hkv;
    if (htot <= 0 || htot > 65535) return cudaErrorInvalidValue;
    int stripes = h100_qkv_rope_bwd_stripes(hq, hkv);
    dim3 grid((unsigned)stripes, (unsigned)htot);
    if (D == 128) {
        if (has_qkn) k_h100_fused_qkv_rope_bwd_bf16<128, true><<<grid, 256, 0, stream>>>(qkv, cos_tab, sin_tab, wq, wk, q_rstd, k_rstd, dq, dk, dv, dqkv, dw_part, n_tok, hq, hkv, stripes);
        else         k_h100_fused_qkv_rope_bwd_bf16<128, false><<<grid, 256, 0, stream>>>(qkv, cos_tab, sin_tab, wq, wk, q_rstd, k_rstd, dq, dk, dv, dqkv, dw_part, n_tok, hq, hkv, stripes);
    } else {
        if (has_qkn) k_h100_fused_qkv_rope_bwd_bf16<256, true><<<grid, 256, 0, stream>>>(qkv, cos_tab, sin_tab, wq, wk, q_rstd, k_rstd, dq, dk, dv, dqkv, dw_part, n_tok, hq, hkv, stripes);
        else         k_h100_fused_qkv_rope_bwd_bf16<256, false><<<grid, 256, 0, stream>>>(qkv, cos_tab, sin_tab, wq, wk, q_rstd, k_rstd, dq, dk, dv, dqkv, dw_part, n_tok, hq, hkv, stripes);
    }
    cudaError_t err = cudaGetLastError();
    if (err != cudaSuccess) return err;
    if (has_qkn) {
        int64_t n_q = (int64_t)hq * stripes;
        int64_t n_k = (int64_t)hkv * stripes;
        float *scratch = dw_part + (n_q + n_k) * D;
        err = h100_run_dw_tree_reduce(dw_part, scratch, dw_q, n_q, D, stream);
        if (err != cudaSuccess) return err;
        err = h100_run_dw_tree_reduce(dw_part + n_q * D, scratch, dw_k, n_k, D, stream);
    }
    return err;
}
#endif

#endif /* ALIEN_ML_H100_FUSED_QKV_ROPE_BWD_CUH */
