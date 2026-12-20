/*
 * Alien-ML Hopper H100 (sm_90a) Flash-Decode Stage-2 Split-K Reducer
 *
 * Combines Split-K normalized partial outputs part_o[B, Hq, S, 128] and
 * separate (m, l) float2 statistics part_lse[B, Hq, S, 2] without LSE
 * cancellation at large logits (e.g. logit=2^27) and without unnormalized
 * accumulator overflow on large finite V.
 *
 * Caller contract: S in [1, 256], validated fail-closed in C-ABI.
 */
#ifndef ALIEN_H100_FLASH_DECODE_REDUCE_CUH
#define ALIEN_H100_FLASH_DECODE_REDUCE_CUH

#include "h100_tma_common.cuh"

static constexpr int H100_FD_MAX_SPLITS = 256;

__device__ __forceinline__ void h100_veltkamp_split(double x, double &h, double &l) {
    double c = 134217729.0 * x;
    h = c - (c - x);
    l = x - h;
}

__device__ __forceinline__ float h100_next_f32_up(float f) {
    if (f == 0.0f) return __uint_as_float(1u);
    uint32_t u = __float_as_uint(f);
    return __uint_as_float((f > 0.0f) ? (u + 1u) : (u - 1u));
}

__device__ __forceinline__ float h100_next_f32_dn(float f) {
    if (f == 0.0f) return __uint_as_float(0x80000001u);
    uint32_t u = __float_as_uint(f);
    return __uint_as_float((f > 0.0f) ? (u - 1u) : (u + 1u));
}

/* Exact rational-equivalent banded FP64 dot over D=128: exact 0.5-ULP IEEE-754 float32 rounding (zero double-rounding)! */
template <typename Loader>
__device__ __forceinline__ float h100_exact_banded_dot_f64(Loader load_prod, double post_scale) {
    double bad_acc = 0.0;
    bool has_nonfinite = false;
    int max_e = -10000, min_e = 10000;
    for (int d = 0; d < 128; ++d) {
        double p = load_prod(d);
        if (!isfinite(p)) { bad_acc += p; has_nonfinite = true; }
        else if (p != 0.0) {
            int e = ilogb(p);
            if (e > max_e) max_e = e;
            if (e < min_e) min_e = e;
        }
    }
    if (has_nonfinite) return (float)(bad_acc * post_scale);
    if (max_e < min_e) return (float)(0.0 * post_scale);
    auto fdiv24 = [](int x) -> int { return (x >= 0) ? (x / 24) : ((x - 23) / 24); };
    int k_hi = fdiv24(max_e), k_lo = fdiv24(min_e);
    double hi = 0.0, lo = 0.0;
    for (int k = k_hi; k >= k_lo; --k) {
        int b_lo = k * 24, b_hi = b_lo + 24;
        double bs = 0.0;
        for (int d = 0; d < 128; ++d) {
            double p = load_prod(d);
            if (p != 0.0) { int e = ilogb(p); if (e >= b_lo && e < b_hi) bs += p; }
        }
        if (bs != 0.0) {
            double s = hi + bs, v = s - hi, err = (hi - (s - v)) + (bs - v);
            lo += err; double s2 = s + lo; lo = lo - (s2 - s); hi = s2;
        }
    }
    if (hi == 0.0 && lo == 0.0) return (float)(0.0 * post_scale);
    /* Propagate exact sign of non-zero dot * (+/-Inf, NaN, or 0). */
    if (!isfinite(post_scale) || post_scale == 0.0) return (float)(hi * post_scale);

    double p_hi = hi * post_scale;
    double p_lo = fma(hi, post_scale, -p_hi) + lo * post_scale;
    double r_hi = p_hi + p_lo;
    int ps_e = ilogb(post_scale);

    /* Exact sign oracle for Delta(M) = sum_k TwoProd(bs_k, post_scale) - M via Veltkamp splits & bounded 5-band window! */
    auto delta_sign = [&](double M) -> int {
        int emax = -10000, emin = 10000;
        auto upd_e = [&](double t) {
            if (t != 0.0) { int e = ilogb(t); if (e > emax) emax = e; if (e < emin) emin = e; }
        };
        upd_e(-M);
        for (int k = k_hi; k >= k_lo; --k) {
            int b_lo = k * 24, b_hi = b_lo + 24;
            double bs = 0.0;
            for (int d = 0; d < 128; ++d) {
                double p = load_prod(d);
                if (p != 0.0) { int e = ilogb(p); if (e >= b_lo && e < b_hi) bs += p; }
            }
            if (bs != 0.0) {
                double t1 = bs * post_scale, t2 = fma(bs, post_scale, -t1);
                double h1, l1, h2, l2;
                h100_veltkamp_split(t1, h1, l1); upd_e(h1); upd_e(l1);
                if (t2 != 0.0) { h100_veltkamp_split(t2, h2, l2); upd_e(h2); upd_e(l2); }
            }
        }
        if (emax < emin) return 0;
        int bhi = (emax >= 0) ? (emax / 18) : ((emax - 17) / 18);
        int blo = (emin >= 0) ? (emin / 18) : ((emin - 17) / 18);
        double carry = 0.0;
        for (int b = bhi; b >= blo; --b) {
            int e0 = b * 18, e1 = e0 + 18;
            double sb = 0.0;
            auto acc_t = [&](double t) { if (t != 0.0) { int e = ilogb(t); if (e >= e0 && e < e1) sb += t; } };
            acc_t(-M);
            /* Every split term from band k lies in [24k+ps_e-68, 24k+ps_e+33] -> at most 5 source bands overlap [e0, e0+18)! */
            int ks_lo = fdiv24(e0 - ps_e - 33);
            int ks_hi = fdiv24(e0 - ps_e + 85);
            if (ks_lo < k_lo) ks_lo = k_lo;
            if (ks_hi > k_hi) ks_hi = k_hi;
            for (int k = ks_hi; k >= ks_lo; --k) {
                int b_lo = k * 24, b_hi = b_lo + 24;
                double bs = 0.0;
                for (int d = 0; d < 128; ++d) {
                    double p = load_prod(d);
                    if (p != 0.0) { int e = ilogb(p); if (e >= b_lo && e < b_hi) bs += p; }
                }
                if (bs != 0.0) {
                    double t1 = bs * post_scale, t2 = fma(bs, post_scale, -t1);
                    double h1, l1, h2, l2;
                    h100_veltkamp_split(t1, h1, l1); acc_t(h1); acc_t(l1);
                    if (t2 != 0.0) { h100_veltkamp_split(t2, h2, l2); acc_t(h2); acc_t(l2); }
                }
            }
            carry += sb;
            if (fabs(carry) >= ldexp(1.0, e0 + 8)) return (carry > 0.0) ? 1 : -1;
        }
        return (carry > 0.0) ? 1 : ((carry < 0.0) ? -1 : 0);
    };

    const float kFltMax = __uint_as_float(0x7F7FFFFFu);
    const double kOvfMid = ldexp(33554431.0, 103); /* Exact 2^128 - 2^103 midpoint between FLT_MAX and +Inf. */
    if (r_hi >= kOvfMid)  return (delta_sign(kOvfMid) >= 0)  ? INFINITY  : kFltMax;
    if (r_hi <= -kOvfMid) return (delta_sign(-kOvfMid) <= 0) ? -INFINITY : -kFltMax;
    float f = (float)r_hi;
    if (r_hi >= (double)f) {
        if (f == kFltMax) return (delta_sign(kOvfMid) >= 0) ? INFINITY : kFltMax;
        float f_up = h100_next_f32_up(f);
        int sgn = delta_sign(0.5 * ((double)f + (double)f_up));
        if (sgn > 0) return f_up;
        if (sgn < 0) return f;
        return (__float_as_uint(f) & 1u) ? f_up : f;
    } else {
        if (f == -kFltMax) return (delta_sign(-kOvfMid) <= 0) ? -INFINITY : -kFltMax;
        float f_dn = h100_next_f32_dn(f);
        int sgn = delta_sign(0.5 * ((double)f + (double)f_dn));
        if (sgn < 0) return f_dn;
        if (sgn > 0) return f;
        return (__float_as_uint(f) & 1u) ? f_dn : f;
    }
}

template <bool IS_FP16>
__device__ __noinline__ float h100_exact_qk_dot_dense_f64(
    const uint16_t *__restrict__ q_head, const uint16_t *__restrict__ k_tok, float scale) {
    auto ld = [=](int d) -> double {
        float qv = IS_FP16 ? __half2float(*reinterpret_cast<const __half *>(q_head + d))
                           : __bfloat162float(*reinterpret_cast<const __nv_bfloat16 *>(q_head + d));
        float kv = IS_FP16 ? __half2float(*reinterpret_cast<const __half *>(k_tok + d))
                           : __bfloat162float(*reinterpret_cast<const __nv_bfloat16 *>(k_tok + d));
        return (double)qv * (double)kv;
    };
    return h100_exact_banded_dot_f64(ld, (double)scale);
}

template <bool IS_FP8>
__device__ __noinline__ float h100_exact_qk_dot_q8_f64(
    const __nv_bfloat16 *__restrict__ q_head, const uint8_t *__restrict__ k_tok, float ks, float scale) {
    auto ld = [=](int d) -> double {
        float qv = __bfloat162float(q_head[d]);
        float kv = IS_FP8 ? (float)(*reinterpret_cast<const __nv_fp8_e4m3 *>(k_tok + d))
                          : (float)(*reinterpret_cast<const int8_t *>(k_tok + d));
        return (double)qv * (double)kv;
    };
    return h100_exact_banded_dot_f64(ld, (double)ks * (double)scale);
}

template <bool IS_FP16>
__device__ __forceinline__ uint32_t h100_pack2_from_f32(float a, float b) {
#if !defined(ALIEN_H100_MOCK_CUDA_RUNTIME_H)
    uint32_t out;
    if constexpr (IS_FP16) asm("cvt.rn.f16x2.f32 %0, %2, %1;" : "=r"(out) : "f"(a), "f"(b));
    else asm("cvt.rn.bf16x2.f32 %0, %2, %1;" : "=r"(out) : "f"(a), "f"(b));
    return out;
#else
    if constexpr (IS_FP16) { __half2 h = __floats2half2_rn(a, b); return *reinterpret_cast<const uint32_t *>(&h); }
    __nv_bfloat162 v = __floats2bfloat162_rn(a, b);
    return *reinterpret_cast<const uint32_t *>(&v);
#endif
}

template <bool IS_FP16>
__device__ __forceinline__ void h100_mma_m16n8k16_f32(
    float &d0, float &d1, float &d2, float &d3,
    uint32_t a0, uint32_t a1, uint32_t a2, uint32_t a3,
    uint32_t b0, uint32_t b1) {
#if !defined(ALIEN_H100_MOCK_CUDA_RUNTIME_H)
    if constexpr (IS_FP16) {
        asm volatile(
            "mma.sync.aligned.m16n8k16.row.col.f32.f16.f16.f32 "
            "{%0,%1,%2,%3}, {%4,%5,%6,%7}, {%8,%9}, {%0,%1,%2,%3};\n"
            : "+f"(d0), "+f"(d1), "+f"(d2), "+f"(d3)
            : "r"(a0), "r"(a1), "r"(a2), "r"(a3), "r"(b0), "r"(b1));
    } else {
        asm volatile(
            "mma.sync.aligned.m16n8k16.row.col.f32.bf16.bf16.f32 "
            "{%0,%1,%2,%3}, {%4,%5,%6,%7}, {%8,%9}, {%0,%1,%2,%3};\n"
            : "+f"(d0), "+f"(d1), "+f"(d2), "+f"(d3)
            : "r"(a0), "r"(a1), "r"(a2), "r"(a3), "r"(b0), "r"(b1));
    }
#else
    h100_host_emu_mma_m16n8k16_f32<IS_FP16>(d0, d1, d2, d3, a0, a1, a2, a3, b0, b1);
#endif
}

template <bool IS_FP16>
__global__ void __launch_bounds__(128)
k_h100_flash_decode_reduce(
    const float *__restrict__ part_o,   /* [B, Hq, S, 128] normalized per-split mean */
    const float *__restrict__ part_lse, /* [B, Hq, S, 2] (m_s, l_s) pairs */
    uint16_t *__restrict__ O,           /* [B, Hq, 128] bf16/fp16 */
    int B, int Hq, int S)
{
    int hq_id = blockIdx.x;
    int b_id = blockIdx.y;
    if (b_id >= B || hq_id >= Hq) return;
    int64_t bh = (int64_t)b_id * (int64_t)Hq + (int64_t)hq_id;
    int tid = threadIdx.x;
    int lane = tid & 31;
    int wid = tid >> 5;
    int64_t lse_base = bh * (int64_t)S * 2LL;
    int64_t po_base = bh * (int64_t)S * 128LL;

    __shared__ float sm_w[H100_FD_MAX_SPLITS];
    __shared__ float sm_acc[4][128];
    __shared__ float sm_m_warp[4];
    __shared__ float sm_s_warp[4];
    __shared__ int sm_has_nan;

    if (tid == 0) sm_has_nan = 0;
    __syncthreads();

    /* Step 1: exact global max m_global across splits, tracking NaN / +Inf */
    float m_loc = -INFINITY;
    int loc_nan = 0;
    for (int s = tid; s < S; s += 128) {
        float ms = part_lse[lse_base + 2 * s + 0];
        float ls = part_lse[lse_base + 2 * s + 1];
        if (isnan(ms) || isnan(ls) || isinf(ls) || (isinf(ms) && ms > 0.0f)) {
            loc_nan = 1;
        } else if (ls > 0.0f) {
            m_loc = h100_fmax_nan(m_loc, ms);
        }
    }
    if (loc_nan) atomicOr(&sm_has_nan, 1);
    #pragma unroll
    for (int off = 16; off > 0; off >>= 1)
        m_loc = h100_fmax_nan(m_loc, __shfl_xor_sync(0xffffffff, m_loc, off));
    if (lane == 0) sm_m_warp[wid] = m_loc;
    __syncthreads();

    if (wid == 0 && lane == 0) {
        float v0 = h100_fmax_nan(sm_m_warp[0], sm_m_warp[1]);
        float v1 = h100_fmax_nan(sm_m_warp[2], sm_m_warp[3]);
        sm_m_warp[0] = h100_fmax_nan(v0, v1);
    }
    __syncthreads();
    float m_global = sm_m_warp[0];

    if (sm_has_nan || isnan(m_global) || (isinf(m_global) && m_global > 0.0f)) {
        uint16_t qnan = IS_FP16
            ? __half_as_ushort(__float2half_rn(NAN))
            : __bfloat16_as_ushort(__float2bfloat16_rn(NAN));
        O[(int64_t)bh * 128 + tid] = qnan;
        return;
    }

    if (m_global == -INFINITY) {
        O[(int64_t)bh * 128 + tid] = 0;
        return;
    }

    /* Step 2: compute exact split weights w_s = l_s * expf(m_s - m_global) */
    float sum_loc = 0.0f;
    for (int s = tid; s < S; s += 128) {
        float ms = part_lse[lse_base + 2 * s + 0];
        float ls = part_lse[lse_base + 2 * s + 1];
        float w = (ls > 0.0f && ms > -INFINITY) ? (ls * expf(ms - m_global)) : 0.0f;
        sm_w[s] = w;
        sum_loc += w;
    }
    #pragma unroll
    for (int off = 16; off > 0; off >>= 1)
        sum_loc += __shfl_xor_sync(0xffffffff, sum_loc, off);
    if (lane == 0) sm_s_warp[wid] = sum_loc;
    __syncthreads();

    if (wid == 0 && lane == 0) {
        sm_s_warp[0] = sm_s_warp[0] + sm_s_warp[1] + sm_s_warp[2] + sm_s_warp[3];
    }
    __syncthreads();

    float sum_w = sm_s_warp[0];
    if (isnan(sum_w) || isinf(sum_w)) {
        uint16_t qnan = IS_FP16
            ? __half_as_ushort(__float2half_rn(NAN))
            : __bfloat16_as_ushort(__float2bfloat16_rn(NAN));
        O[(int64_t)bh * 128 + tid] = qnan;
        return;
    }
    float inv_sum = (sum_w > 0.0f) ? (1.0f / sum_w) : 0.0f;

    /* Step 3: normalize weights so sum(w_s * inv_sum) == 1 -> bounded convex mean */
    for (int s = tid; s < S; s += 128) {
        sm_w[s] *= inv_sum;
    }
    __syncthreads();

    /* Step 4: 4-warp parallel reduction across splits S for all 128 dims */
    float a0 = 0.0f, a1 = 0.0f, a2 = 0.0f, a3 = 0.0f;
    int d0 = lane * 4;
    for (int s = wid; s < S; s += 4) {
        float w = sm_w[s];
        if (w != 0.0f) {
            float4 v = *reinterpret_cast<const float4 *>(&part_o[po_base + (int64_t)s * 128 + d0]);
            a0 += w * v.x;
            a1 += w * v.y;
            a2 += w * v.z;
            a3 += w * v.w;
        }
    }
    sm_acc[wid][d0 + 0] = a0;
    sm_acc[wid][d0 + 1] = a1;
    sm_acc[wid][d0 + 2] = a2;
    sm_acc[wid][d0 + 3] = a3;
    __syncthreads();

    float val = sm_acc[0][tid] + sm_acc[1][tid] + sm_acc[2][tid] + sm_acc[3][tid];
    uint16_t out_u16;
    if constexpr (IS_FP16) {
        out_u16 = __half_as_ushort(__float2half_rn(val));
    } else {
        out_u16 = __bfloat16_as_ushort(__float2bfloat16_rn(val));
    }
    O[(int64_t)bh * 128 + tid] = out_u16;
}

#endif /* ALIEN_H100_FLASH_DECODE_REDUCE_CUH */
