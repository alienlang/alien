/* Alien-ML Hopper sm_90a Fused SwiGLU / GEGLU / ReGLU Forward + Backward + 0-Atomic dbias (<= 350 lines).
 * Hopper sm_90a optimizations:
 *   - 128-bit vectorized ld.global.nc.v4.u32 / st.global.cs.v4.u32 (8 BF16 per thread)
 *   - Native Hopper hardware tanh.approx.f32 MUFU instruction for GEGLU fwd & bwd
 *   - Overflow-safe IEEE-754 sigmoid (with FP64 cold path for extreme tails/magnitudes) for SwiGLU
 *   - Persistent 132-SM vertical-stripe fused bwd + register dbias accumulation (0 atomics, single HBM pass)
 */
#ifndef ALIEN_ML_H100_FUSED_SWIGLU_CUH
#define ALIEN_ML_H100_FUSED_SWIGLU_CUH

#include "h100_tma_common.cuh"

enum H100GatedAct {
    H100_ACT_SWIGLU = 0,
    H100_ACT_GEGLU  = 1,
    H100_ACT_REGLU  = 2
};

/* Overflow-safe IEEE sigmoid: avoids expf(-g) overflow on negative tails while staying 1-div fast. */
__device__ __forceinline__ float h100_sigmoid_safe(float x) {
    if (x >= 0.0f) {
        return 1.0f / (1.0f + expf(-x));
    } else {
        float ex = expf(x);
        return ex / (1.0f + ex);
    }
}

__device__ __forceinline__ float h100_act_fwd_prod(int act, float g, float u) {
    if (act == H100_ACT_SWIGLU) {
        if (g > 90.0f) return g * u;
        if (g <= -20.0f || fabsf(u) > 1.0e18f || (u != 0.0f && fabsf(u) < 1.0e-18f)) {
            if (g < -700.0f) return isfinite(u) ? 0.0f : (u * 0.0f);
            double gd = (double)g, ex = exp(gd < 0.0 ? gd : -gd);
            double s = (gd >= 0.0) ? (1.0 / (1.0 + ex)) : (ex / (1.0 + ex));
            return (float)((gd * s) * (double)u);
        }
        return (g * h100_sigmoid_safe(g)) * u;
    } else if (act == H100_ACT_GEGLU) {
        if (g > 15.0f) return g * u;
        if (g < -15.0f) return isfinite(u) ? 0.0f : (u * 0.0f);
        constexpr float kAlpha = 0.7978845608028654f, kBeta = 0.044715f;
        float th = h100_tanh_approx(kAlpha * g * (1.0f + kBeta * g * g));
        return (0.5f * g * (1.0f + th)) * u;
    } else {
        if (isnan(g)) return g;
        return (g > 0.0f) ? (g * u) : (isfinite(u) ? 0.0f : (u * 0.0f));
    }
}

__device__ __forceinline__ void h100_act_fwd_bwd(int act, float g, float u, float dy,
                                                 float &dg, float &du) {
    if (act == H100_ACT_SWIGLU) {
        if (g > 90.0f) { du = dy * g; dg = dy * u; return; }
        if (g <= -20.0f || fabsf(dy) > 1.0e18f || fabsf(u) > 1.0e18f ||
            (dy != 0.0f && fabsf(dy) < 1.0e-18f) || (u != 0.0f && fabsf(u) < 1.0e-18f)) {
            /* FP64 cold path: exact across entire finite BF16/FP32 domain (tails, large & tiny gradients)! */
            if (g < -700.0f) {
                du = isfinite(dy) ? 0.0f : (dy * 0.0f);
                dg = (isfinite(dy) && isfinite(u)) ? 0.0f : ((dy * 0.0f) * u);
            } else {
                double gd = (double)g, ud = (double)u, dyd = (double)dy;
                double ex = exp(gd < 0.0 ? gd : -gd);
                double s = (gd >= 0.0) ? (1.0 / (1.0 + ex)) : (ex / (1.0 + ex));
                double om = (gd >= 0.0) ? (ex / (1.0 + ex)) : (1.0 / (1.0 + ex));
                du = (float)(dyd * (gd * s));
                dg = (float)((dyd * ud) * (s * (1.0 + gd * om)));
            }
        } else {
            float s = h100_sigmoid_safe(g);
            du = dy * (g * s);
            dg = (dy * (s * (1.0f + g * (1.0f - s)))) * u;
        }
    } else if (act == H100_ACT_GEGLU) {
        if (g > 15.0f) {
            du = dy * g; dg = dy * u;
        } else if (g < -15.0f) {
            du = isfinite(dy) ? 0.0f : (dy * 0.0f);
            dg = (isfinite(dy) && isfinite(u)) ? 0.0f : ((dy * 0.0f) * u);
        } else {
            constexpr float kAlpha = 0.7978845608028654f, kBeta = 0.044715f;
            float g2 = g * g, th = h100_tanh_approx(kAlpha * g * (1.0f + kBeta * g2));
            float gelu = 0.5f * g * (1.0f + th);
            float dgelu = 0.5f * (1.0f + th) + 0.5f * g * (1.0f - th * th) * (kAlpha * (1.0f + 3.0f * kBeta * g2));
            du = dy * gelu;
            if (fabsf(dy) > 1.0e18f && fabsf(u) < 1.0f) {
                dg = ((dy * 0.25f) * dgelu) * (u * 4.0f);
            } else if (dy != 0.0f && fabsf(dy) < 1.0e-18f && fabsf(u) > 1.0f) {
                dg = ((dy * 1.073741824e9f) * dgelu) * (u * 9.313225746e-10f);
            } else {
                dg = (dy * dgelu) * u;
            }
        }
    } else {
        if (isnan(g)) { du = g; dg = g; }
        else if (g > 0.0f) { du = dy * g; dg = dy * u; }
        else {
            du = isfinite(dy) ? 0.0f : (dy * 0.0f);
            dg = (isfinite(dy) && isfinite(u)) ? 0.0f : ((dy * 0.0f) * u);
        }
    }
}

template <int ACT, bool HAS_BIAS>
__global__ void __launch_bounds__(256)
k_h100_fused_swiglu_fwd_bf16(const __nv_bfloat16 *__restrict__ gu,
                             const __nv_bfloat16 *__restrict__ bias,
                             __nv_bfloat16 *__restrict__ y,
                             int M, int H) {
    int H8 = H >> 3;
    int col8 = (int)blockIdx.x * 256 + threadIdx.x;
    if (col8 >= H8) return;
    const uint4 *gu4 = reinterpret_cast<const uint4 *>(gu);
    const uint4 *b4  = reinterpret_cast<const uint4 *>(bias);
    uint4 *y4        = reinterpret_cast<uint4 *>(y);
    uint4 bgv = {0, 0, 0, 0}, buv = {0, 0, 0, 0};
    if constexpr (HAS_BIAS) {
        bgv = h100_ld_nc_v4(&b4[col8]);
        buv = h100_ld_nc_v4(&b4[H8 + col8]);
    }
    const __nv_bfloat162 *bgp = reinterpret_cast<const __nv_bfloat162 *>(&bgv);
    const __nv_bfloat162 *bup = reinterpret_cast<const __nv_bfloat162 *>(&buv);

    for (int64_t row = blockIdx.y; row < (int64_t)M; row += gridDim.y) {
        int64_t row_off = row * ((int64_t)H8 * 2LL);
        uint4 gv = h100_ld_nc_v4(&gu4[row_off + col8]);
        uint4 uv = h100_ld_nc_v4(&gu4[row_off + H8 + col8]);
        const __nv_bfloat162 *gp = reinterpret_cast<const __nv_bfloat162 *>(&gv);
        const __nv_bfloat162 *up = reinterpret_cast<const __nv_bfloat162 *>(&uv);
        uint4 outv;
        __nv_bfloat162 *op = reinterpret_cast<__nv_bfloat162 *>(&outv);
        #pragma unroll
        for (int j = 0; j < 4; ++j) {
            float2 gf = __bfloat1622float2(gp[j]);
            float2 uf = __bfloat1622float2(up[j]);
            if constexpr (HAS_BIAS) {
                float2 bgf = __bfloat1622float2(bgp[j]);
                float2 buf = __bfloat1622float2(bup[j]);
                gf.x += bgf.x; gf.y += bgf.y;
                uf.x += buf.x; uf.y += buf.y;
            }
            op[j] = __floats2bfloat162_rn(h100_act_fwd_prod(ACT, gf.x, uf.x),
                                          h100_act_fwd_prod(ACT, gf.y, uf.y));
        }
        h100_st_cs_v4(&y4[row * (int64_t)H8 + col8], outv);
    }
}

/* Fused backward without bias (2D zero-division direct grid, 128-bit streaming stores). */
template <int ACT>
__global__ void __launch_bounds__(256)
k_h100_fused_swiglu_bwd_nobias_bf16(const __nv_bfloat16 *__restrict__ gu,
                                    const __nv_bfloat16 *__restrict__ dy,
                                    __nv_bfloat16 *__restrict__ dgu,
                                    int M, int H) {
    int H8 = H >> 3;
    int col8 = (int)blockIdx.x * 256 + threadIdx.x;
    if (col8 >= H8) return;
    const uint4 *gu4  = reinterpret_cast<const uint4 *>(gu);
    const uint4 *dy4  = reinterpret_cast<const uint4 *>(dy);
    uint4 *dgu4       = reinterpret_cast<uint4 *>(dgu);

    for (int64_t row = blockIdx.y; row < (int64_t)M; row += gridDim.y) {
        int64_t row_off = row * ((int64_t)H8 * 2LL);
        uint4 gv  = h100_ld_nc_v4(&gu4[row_off + col8]);
        uint4 uv  = h100_ld_nc_v4(&gu4[row_off + H8 + col8]);
        uint4 dyv = h100_ld_nc_v4(&dy4[row * (int64_t)H8 + col8]);
        const __nv_bfloat162 *gp  = reinterpret_cast<const __nv_bfloat162 *>(&gv);
        const __nv_bfloat162 *up  = reinterpret_cast<const __nv_bfloat162 *>(&uv);
        const __nv_bfloat162 *dyp = reinterpret_cast<const __nv_bfloat162 *>(&dyv);
        uint4 dgv, duv;
        __nv_bfloat162 *dgp = reinterpret_cast<__nv_bfloat162 *>(&dgv);
        __nv_bfloat162 *dup = reinterpret_cast<__nv_bfloat162 *>(&duv);
        #pragma unroll
        for (int j = 0; j < 4; ++j) {
            float2 gf = __bfloat1622float2(gp[j]);
            float2 uf = __bfloat1622float2(up[j]);
            float2 df = __bfloat1622float2(dyp[j]);
            float dg0, du0, dg1, du1;
            h100_act_fwd_bwd(ACT, gf.x, uf.x, df.x, dg0, du0);
            h100_act_fwd_bwd(ACT, gf.y, uf.y, df.y, dg1, du1);
            dgp[j] = __floats2bfloat162_rn(dg0, dg1);
            dup[j] = __floats2bfloat162_rn(du0, du1);
        }
        h100_st_cs_v4(&dgu4[row_off + col8], dgv);
        h100_st_cs_v4(&dgu4[row_off + H8 + col8], duv);
    }
}

/* Persistent vertical-stripe fused backward + 0-atomic register dbias partial accumulation.
 * Grid: (num_col_tiles = H8 / 256, num_stripes). Each thread accumulates dbias_g[8] & dbias_u[8]
 * in FP32 registers across M/num_stripes rows, writing only num_stripes partial rows to L2! */
template <int ACT>
__global__ void __launch_bounds__(256)
k_h100_fused_swiglu_bwd_bias_s1_bf16(const __nv_bfloat16 *__restrict__ gu,
                                     const __nv_bfloat16 *__restrict__ bias,
                                     const __nv_bfloat16 *__restrict__ dy,
                                     __nv_bfloat16 *__restrict__ dgu,
                                     float *__restrict__ dbias_part,
                                     int M, int H, int num_stripes) {
    int H8 = H >> 3;
    int col8 = blockIdx.x * blockDim.x + threadIdx.x;
    if (col8 >= H8) return;
    int64_t stripe = blockIdx.y;
    int64_t rows_per = ((int64_t)M + (int64_t)num_stripes - 1LL) / (int64_t)num_stripes;
    int64_t r_start = stripe * rows_per;
    int64_t r_end = r_start + rows_per;
    if (r_end > (int64_t)M) r_end = (int64_t)M;

    const uint4 *gu4 = reinterpret_cast<const uint4 *>(gu);
    const uint4 *b4  = reinterpret_cast<const uint4 *>(bias);
    const uint4 *dy4 = reinterpret_cast<const uint4 *>(dy);
    uint4 *dgu4      = reinterpret_cast<uint4 *>(dgu);

    uint4 bgv = h100_ld_nc_v4(&b4[col8]);
    uint4 buv = h100_ld_nc_v4(&b4[H8 + col8]);
    float acc_g[8] = {0,0,0,0,0,0,0,0};
    float acc_u[8] = {0,0,0,0,0,0,0,0};

    for (int64_t row = r_start; row < r_end; ++row) {
        int64_t row_off = row * ((int64_t)H8 * 2LL);
        uint4 gv  = h100_ld_nc_v4(&gu4[row_off + col8]);
        uint4 uv  = h100_ld_nc_v4(&gu4[row_off + H8 + col8]);
        uint4 dyv = h100_ld_nc_v4(&dy4[row * (int64_t)H8 + col8]);
        const __nv_bfloat162 *gp  = reinterpret_cast<const __nv_bfloat162 *>(&gv);
        const __nv_bfloat162 *up  = reinterpret_cast<const __nv_bfloat162 *>(&uv);
        const __nv_bfloat162 *dyp = reinterpret_cast<const __nv_bfloat162 *>(&dyv);
        const __nv_bfloat162 *bgp = reinterpret_cast<const __nv_bfloat162 *>(&bgv);
        const __nv_bfloat162 *bup = reinterpret_cast<const __nv_bfloat162 *>(&buv);
        uint4 dgv, duv;
        __nv_bfloat162 *dgp = reinterpret_cast<__nv_bfloat162 *>(&dgv);
        __nv_bfloat162 *dup = reinterpret_cast<__nv_bfloat162 *>(&duv);
        #pragma unroll
        for (int j = 0; j < 4; ++j) {
            float2 gf = __bfloat1622float2(gp[j]);
            float2 uf = __bfloat1622float2(up[j]);
            float2 df = __bfloat1622float2(dyp[j]);
            float2 bgf = __bfloat1622float2(bgp[j]);
            float2 buf = __bfloat1622float2(bup[j]);
            float dg0, du0, dg1, du1;
            h100_act_fwd_bwd(ACT, gf.x + bgf.x, uf.x + buf.x, df.x, dg0, du0);
            h100_act_fwd_bwd(ACT, gf.y + bgf.y, uf.y + buf.y, df.y, dg1, du1);
            acc_g[2*j] += dg0; acc_g[2*j + 1] += dg1;
            acc_u[2*j] += du0; acc_u[2*j + 1] += du1;
            dgp[j] = __floats2bfloat162_rn(dg0, dg1);
            dup[j] = __floats2bfloat162_rn(du0, du1);
        }
        h100_st_cs_v4(&dgu4[row_off + col8], dgv);
        h100_st_cs_v4(&dgu4[row_off + H8 + col8], duv);
    }

    float4 *part4 = reinterpret_cast<float4 *>(dbias_part + (int64_t)stripe * (2LL * (int64_t)H));
    part4[2 * col8 + 0] = make_float4(acc_g[0], acc_g[1], acc_g[2], acc_g[3]);
    part4[2 * col8 + 1] = make_float4(acc_g[4], acc_g[5], acc_g[6], acc_g[7]);
    int64_t H4 = (int64_t)H >> 2;
    part4[H4 + 2 * col8 + 0] = make_float4(acc_u[0], acc_u[1], acc_u[2], acc_u[3]);
    part4[H4 + 2 * col8 + 1] = make_float4(acc_u[4], acc_u[5], acc_u[6], acc_u[7]);
}

/* Tiny L2-resident stage-2 reduction of num_stripes partial dbias rows -> bf16 dbias[2*H]. */
__global__ void __launch_bounds__(256)
k_h100_fused_swiglu_dbias_s2_bf16(const float *__restrict__ dbias_part,
                                  __nv_bfloat16 *__restrict__ dbias,
                                  int64_t two_H4, int num_stripes) {
    int64_t c4 = (int64_t)blockIdx.x * blockDim.x + threadIdx.x;
    if (c4 >= two_H4) return;
    float s0 = 0.0f, s1 = 0.0f, s2 = 0.0f, s3 = 0.0f;
    const float4 *p4 = reinterpret_cast<const float4 *>(dbias_part);
    for (int st = 0; st < num_stripes; ++st) {
        float4 v = p4[(int64_t)st * two_H4 + c4];
        s0 += v.x; s1 += v.y; s2 += v.z; s3 += v.w;
    }
    __nv_bfloat162 o0 = __floats2bfloat162_rn(s0, s1);
    __nv_bfloat162 o1 = __floats2bfloat162_rn(s2, s3);
    uint2 *out2 = reinterpret_cast<uint2 *>(dbias);
    out2[c4] = make_uint2(*reinterpret_cast<uint32_t *>(&o0), *reinterpret_cast<uint32_t *>(&o1));
}

static inline int h100_swiglu_bwd_stripes(int M, int H) {
    int H8 = H >> 3;
    if (H8 <= 0 || M <= 0) return 0;
    int col_tiles = (H8 + 255) / 256;
    int num_stripes = (ALIEN_H100_SM_COUNT * 2) / col_tiles;
    if (num_stripes < 1) num_stripes = 1;
    if (num_stripes > 264) num_stripes = 264;
    if (num_stripes > M) num_stripes = M;
    return num_stripes;
}

#ifndef ALIEN_H100_CPU_EMUL_TU
static inline cudaError_t h100_launch_swiglu_fwd(const __nv_bfloat16 *gu, const __nv_bfloat16 *bias,
                                                 __nv_bfloat16 *y, int M, int H, int act, bool has_bias,
                                                 cudaStream_t stream) {
    if (M == 0) return cudaSuccess;
    int H8 = H >> 3;
    dim3 grid((H8 + 255) / 256, (M < 65535) ? M : 65535);
    if (act == H100_ACT_SWIGLU) {
        if (has_bias) k_h100_fused_swiglu_fwd_bf16<H100_ACT_SWIGLU, true><<<grid, 256, 0, stream>>>(gu, bias, y, M, H);
        else          k_h100_fused_swiglu_fwd_bf16<H100_ACT_SWIGLU, false><<<grid, 256, 0, stream>>>(gu, bias, y, M, H);
    } else if (act == H100_ACT_GEGLU) {
        if (has_bias) k_h100_fused_swiglu_fwd_bf16<H100_ACT_GEGLU, true><<<grid, 256, 0, stream>>>(gu, bias, y, M, H);
        else          k_h100_fused_swiglu_fwd_bf16<H100_ACT_GEGLU, false><<<grid, 256, 0, stream>>>(gu, bias, y, M, H);
    } else if (act == H100_ACT_REGLU) {
        if (has_bias) k_h100_fused_swiglu_fwd_bf16<H100_ACT_REGLU, true><<<grid, 256, 0, stream>>>(gu, bias, y, M, H);
        else          k_h100_fused_swiglu_fwd_bf16<H100_ACT_REGLU, false><<<grid, 256, 0, stream>>>(gu, bias, y, M, H);
    } else {
        return cudaErrorInvalidValue;
    }
    return cudaGetLastError();
}

static inline cudaError_t h100_launch_swiglu_bwd(const __nv_bfloat16 *gu, const __nv_bfloat16 *bias,
                                                 const __nv_bfloat16 *dy, __nv_bfloat16 *dgu,
                                                 __nv_bfloat16 *dbias, float *dbias_part,
                                                 int M, int H, int act, bool has_bias,
                                                 cudaStream_t stream) {
    if (act < H100_ACT_SWIGLU || act > H100_ACT_REGLU) return cudaErrorInvalidValue;
    if (M == 0) {
        if (has_bias) return cudaMemsetAsync(dbias, 0, (size_t)2 * (size_t)H * sizeof(__nv_bfloat16), stream);
        return cudaSuccess;
    }
    if (!has_bias) {
        int H8 = H >> 3;
        dim3 grid((H8 + 255) / 256, (M < 65535) ? M : 65535);
        if (act == H100_ACT_SWIGLU)      k_h100_fused_swiglu_bwd_nobias_bf16<H100_ACT_SWIGLU><<<grid, 256, 0, stream>>>(gu, dy, dgu, M, H);
        else if (act == H100_ACT_GEGLU)  k_h100_fused_swiglu_bwd_nobias_bf16<H100_ACT_GEGLU><<<grid, 256, 0, stream>>>(gu, dy, dgu, M, H);
        else                             k_h100_fused_swiglu_bwd_nobias_bf16<H100_ACT_REGLU><<<grid, 256, 0, stream>>>(gu, dy, dgu, M, H);
        return cudaGetLastError();
    } else {
        int H8 = H >> 3;
        int col_tiles = (H8 + 255) / 256;
        int num_stripes = h100_swiglu_bwd_stripes(M, H);
        dim3 grid(col_tiles, num_stripes);
        if (act == H100_ACT_SWIGLU)      k_h100_fused_swiglu_bwd_bias_s1_bf16<H100_ACT_SWIGLU><<<grid, 256, 0, stream>>>(gu, bias, dy, dgu, dbias_part, M, H, num_stripes);
        else if (act == H100_ACT_GEGLU)  k_h100_fused_swiglu_bwd_bias_s1_bf16<H100_ACT_GEGLU><<<grid, 256, 0, stream>>>(gu, bias, dy, dgu, dbias_part, M, H, num_stripes);
        else                             k_h100_fused_swiglu_bwd_bias_s1_bf16<H100_ACT_REGLU><<<grid, 256, 0, stream>>>(gu, bias, dy, dgu, dbias_part, M, H, num_stripes);
        cudaError_t err = cudaGetLastError();
        if (err != cudaSuccess) return err;
        int64_t two_H4 = (int64_t)H >> 1;
        int64_t s2_blks = (two_H4 + 255) / 256;
        if (s2_blks > 2147483647LL) return cudaErrorInvalidValue;
        k_h100_fused_swiglu_dbias_s2_bf16<<<(unsigned)s2_blks, 256, 0, stream>>>(dbias_part, dbias, two_H4, num_stripes);
        return cudaGetLastError();
    }
}
#endif

#endif /* ALIEN_ML_H100_FUSED_SWIGLU_CUH */
