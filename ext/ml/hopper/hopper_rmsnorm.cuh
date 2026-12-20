/* Hopper (sm_90a) Vectorized 128-Bit Streaming Residual+RMSNorm Kernel.
 *
 * Computes for each row m in [0, M):
 *   s[col] = (float)x[m, col] + (float)r[m, col]
 *   xsum[m, col] = bf16(s[col])  (when xsum != nullptr)
 *   inv_rms = rsqrt(mean(s^2) + eps)
 *   y[m, col] = bf16(s[col] * inv_rms * (float)w[col])  (unrounded FP32 s[col])
 *
 * Optimizations:
 *   - 512-thread (16-warp) CTA for D=8192 (register-resident unrounded FP32 s[16])
 *   - sm_90a L1::evict_first.L2::256B streaming loads + st.global.cs streaming stores
 *     so x/r/xsum/y never evict shared w[D] from L1/L2
 *   - Single-barrier block reduction (all warps reduce warp sums in parallel)
 *   - Zero register spills verified by ptxas -v on sm_90a
 */
#ifndef ALIEN_ML_HOPPER_RMSNORM_CUH
#define ALIEN_ML_HOPPER_RMSNORM_CUH

#include <cuda_bf16.h>
#include <stdint.h>

namespace alien_hopper {

__device__ __forceinline__ uint4 rms_ld_stream_v4(const uint4 *p) {
    uint4 v;
#if defined(__CUDA_ARCH__) && __CUDA_ARCH__ >= 900
    asm volatile("ld.global.L1::evict_first.L2::256B.v4.u32 {%0,%1,%2,%3}, [%4];\n"
                 : "=r"(v.x), "=r"(v.y), "=r"(v.z), "=r"(v.w)
                 : "l"(p));
#else
    asm volatile("ld.global.cs.v4.u32 {%0,%1,%2,%3}, [%4];\n"
                 : "=r"(v.x), "=r"(v.y), "=r"(v.z), "=r"(v.w)
                 : "l"(p));
#endif
    return v;
}

__device__ __forceinline__ uint4 rms_ld_weight_v4(const uint4 *p) {
    uint4 v;
    asm volatile("ld.global.nc.v4.u32 {%0,%1,%2,%3}, [%4];\n"
                 : "=r"(v.x), "=r"(v.y), "=r"(v.z), "=r"(v.w)
                 : "l"(p));
    return v;
}

__device__ __forceinline__ void rms_st_stream_v4(uint4 *p, uint4 v) {
    asm volatile("st.global.cs.v4.u32 [%0], {%1,%2,%3,%4};\n"
                 :: "l"(p), "r"(v.x), "r"(v.y), "r"(v.z), "r"(v.w));
}

__device__ __forceinline__ float rms_add_bf16x2_f32(uint32_t ax, uint32_t ar, float &s0, float &s1, uint32_t &out_bf16x2) {
    __nv_bfloat162 bx = *reinterpret_cast<const __nv_bfloat162 *>(&ax);
    __nv_bfloat162 br = *reinterpret_cast<const __nv_bfloat162 *>(&ar);
    float2 fx = __bfloat1622float2(bx);
    float2 fr = __bfloat1622float2(br);
    s0 = fx.x + fr.x;
    s1 = fx.y + fr.y;
    __nv_bfloat162 bs = __float22bfloat162_rn(make_float2(s0, s1));
    out_bf16x2 = *reinterpret_cast<uint32_t *>(&bs);
    return s0 * s0 + s1 * s1;
}

__device__ __forceinline__ uint32_t rms_norm_f32_bf16x2(float s0, float s1, uint32_t w_packed, float inv_rms) {
    __nv_bfloat162 bw = *reinterpret_cast<const __nv_bfloat162 *>(&w_packed);
    float2 fw = __bfloat1622float2(bw);
    __nv_bfloat162 bo = __float22bfloat162_rn(make_float2(s0 * inv_rms * fw.x, s1 * inv_rms * fw.y));
    return *reinterpret_cast<uint32_t *>(&bo);
}

/* Single-barrier block reduction: every warp reduces all NW warp sums in parallel. */
template <int NW>
__device__ __forceinline__ float rms_block_reduce_1sync(float ssq, float *sm, int tid) {
    #pragma unroll
    for (int sh = 16; sh > 0; sh >>= 1) {
        ssq += __shfl_xor_sync(0xffffffffu, ssq, sh);
    }
    int lane = tid & 31;
    int warp = tid >> 5;
    if (lane == 0) sm[warp] = ssq;
    __syncthreads();
    float v = (lane < NW) ? sm[lane] : 0.0f;
    #pragma unroll
    for (int sh = NW / 2; sh > 0; sh >>= 1) {
        v += __shfl_xor_sync(0xffffffffu, v, sh);
    }
    return __shfl_sync(0xffffffffu, v, 0);
}

/* Specialized branchless path for D == 8192 BF16 with non-null xsum: 512T, 1 barrier, unrounded FP32 sum.
 * Only w is __restrict__ because xsum/y may alias x or r in documented in-place invocations. */
extern "C" __global__ void __launch_bounds__(512, 2)
alien_hopper_res_rmsnorm_bf16_d8192(
    const uint4 *x,
    const uint4 *r,
    const uint4 *__restrict__ w,
    uint4 *xsum,
    uint4 *y,
    int M,
    float eps,
    float invD
) {
    __shared__ float sm[16];
    int row = (int)blockIdx.x;
    if (row >= M) return;
    int t = (int)threadIdx.x;
    size_t row_base = (size_t)row * 1024u;

    uint4 w0 = rms_ld_weight_v4(w + t);
    uint4 w1 = rms_ld_weight_v4(w + t + 512);

    float s0[8], s1[8];
    float ssq = 0.0f;
    {
        uint4 xv = rms_ld_stream_v4(x + row_base + t);
        uint4 rv = rms_ld_stream_v4(r + row_base + t);
        uint4 sv0;
        ssq += rms_add_bf16x2_f32(xv.x, rv.x, s0[0], s0[1], sv0.x);
        ssq += rms_add_bf16x2_f32(xv.y, rv.y, s0[2], s0[3], sv0.y);
        ssq += rms_add_bf16x2_f32(xv.z, rv.z, s0[4], s0[5], sv0.z);
        ssq += rms_add_bf16x2_f32(xv.w, rv.w, s0[6], s0[7], sv0.w);
        rms_st_stream_v4(xsum + row_base + t, sv0);
    }
    {
        uint4 xv = rms_ld_stream_v4(x + row_base + t + 512);
        uint4 rv = rms_ld_stream_v4(r + row_base + t + 512);
        uint4 sv1;
        ssq += rms_add_bf16x2_f32(xv.x, rv.x, s1[0], s1[1], sv1.x);
        ssq += rms_add_bf16x2_f32(xv.y, rv.y, s1[2], s1[3], sv1.y);
        ssq += rms_add_bf16x2_f32(xv.z, rv.z, s1[4], s1[5], sv1.z);
        ssq += rms_add_bf16x2_f32(xv.w, rv.w, s1[6], s1[7], sv1.w);
        rms_st_stream_v4(xsum + row_base + t + 512, sv1);
    }

    float total = rms_block_reduce_1sync<16>(ssq, sm, t);
    float inv = rsqrtf(total * invD + eps);

    uint4 y0, y1;
    y0.x = rms_norm_f32_bf16x2(s0[0], s0[1], w0.x, inv);
    y0.y = rms_norm_f32_bf16x2(s0[2], s0[3], w0.y, inv);
    y0.z = rms_norm_f32_bf16x2(s0[4], s0[5], w0.z, inv);
    y0.w = rms_norm_f32_bf16x2(s0[6], s0[7], w0.w, inv);
    rms_st_stream_v4(y + row_base + t, y0);

    y1.x = rms_norm_f32_bf16x2(s1[0], s1[1], w1.x, inv);
    y1.y = rms_norm_f32_bf16x2(s1[2], s1[3], w1.y, inv);
    y1.z = rms_norm_f32_bf16x2(s1[4], s1[5], w1.z, inv);
    y1.w = rms_norm_f32_bf16x2(s1[6], s1[7], w1.w, inv);
    rms_st_stream_v4(y + row_base + t + 512, y1);
}

/* General path for 16B-aligned BF16 D <= 8192 (or xsum == nullptr): 256T, unrounded FP32 sum.
 * Only w is __restrict__ because xsum/y may alias x or r in documented in-place invocations. */
extern "C" __global__ void __launch_bounds__(256, 2)
alien_hopper_res_rmsnorm_bf16_gen(
    const uint4 *x,
    const uint4 *r,
    const uint4 *__restrict__ w,
    uint4 *xsum,
    uint4 *y,
    int M,
    int width,
    float eps,
    float invD
) {
    __shared__ float sm[8];
    int row = (int)blockIdx.x;
    if (row >= M) return;
    int t = (int)threadIdx.x;
    size_t row_base = (size_t)row * (size_t)width;

    float sf[4][8];
    float ssq = 0.0f;
    #pragma unroll
    for (int k = 0; k < 4; ++k) {
        int col = t + k * 256;
        if (col < width) {
            uint4 xv = rms_ld_stream_v4(x + row_base + col);
            uint4 rv = rms_ld_stream_v4(r + row_base + col);
            uint4 sv;
            ssq += rms_add_bf16x2_f32(xv.x, rv.x, sf[k][0], sf[k][1], sv.x);
            ssq += rms_add_bf16x2_f32(xv.y, rv.y, sf[k][2], sf[k][3], sv.y);
            ssq += rms_add_bf16x2_f32(xv.z, rv.z, sf[k][4], sf[k][5], sv.z);
            ssq += rms_add_bf16x2_f32(xv.w, rv.w, sf[k][6], sf[k][7], sv.w);
            if (xsum) rms_st_stream_v4(xsum + row_base + col, sv);
        }
    }

    float total = rms_block_reduce_1sync<8>(ssq, sm, t);
    float inv = rsqrtf(total * invD + eps);

    #pragma unroll
    for (int k = 0; k < 4; ++k) {
        int col = t + k * 256;
        if (col < width) {
            uint4 wv = rms_ld_weight_v4(w + col);
            uint4 yv;
            yv.x = rms_norm_f32_bf16x2(sf[k][0], sf[k][1], wv.x, inv);
            yv.y = rms_norm_f32_bf16x2(sf[k][2], sf[k][3], wv.y, inv);
            yv.z = rms_norm_f32_bf16x2(sf[k][4], sf[k][5], wv.z, inv);
            yv.w = rms_norm_f32_bf16x2(sf[k][6], sf[k][7], wv.w, inv);
            rms_st_stream_v4(y + row_base + col, yv);
        }
    }
}

} // namespace alien_hopper
#endif /* ALIEN_ML_HOPPER_RMSNORM_CUH */
