#ifndef ALIEN_SERVE_FUSED_EPILOGUE_CUH
#define ALIEN_SERVE_FUSED_EPILOGUE_CUH

#include <stdint.h>
#include <cuda_runtime.h>
#include <cuda_fp16.h>
#include <cuda_bf16.h>
#include "alien_serve_cuda.h"

/* ============================================================================
 * Zero-Atomic Fused Split-K Epilogues for AWQ Marlin Decode/Mixed Steps
 *
 * Eliminates up to 127/128 k_marlin_splitk_reduce launches + intermediate HBM
 * writes (d_qkv, d_proj_out, d_gate_up) per decode step by fusing deterministic
 * FP32 split-K reduction directly into:
 *   1. k_splitk_reduce_add_rmsnorm     (bit-for-bit identical to splitk_reduce + add_rmsnorm)
 *   2. k_splitk_reduce_silu_f16        (bit-for-bit identical to splitk_reduce + silu_mul)
 *   3. k_splitk_reduce_rope_kv_scatter (bit-for-bit identical to splitk_reduce + rope_kv_scatter)
 * ============================================================================ */

__global__ void k_splitk_reduce_add_rmsnorm(
    __nv_bfloat16* __restrict__ hidden,
    __nv_bfloat16* __restrict__ norm_out,
    __half* __restrict__ norm_out_f16,
    const float* __restrict__ partial,
    const __nv_bfloat16* __restrict__ weight,
    const AsStepDesc* __restrict__ desc,
    int32_t M_bucket, int32_t H, int32_t split_k, float eps
) {
    int row = blockIdx.x;
    if (row >= desc->num_tokens) return;
    int tid = threadIdx.x;
    int vecs = H >> 3; /* 8 elements = 1 uint4 = 2 float4 = 4 bf162, matching k_add_rmsnorm! */
    size_t sk_stride = (size_t)M_bucket * (size_t)H;
    const float* p_row = partial + (size_t)row * H;
    uint4* r_ptr = reinterpret_cast<uint4*>(hidden + (size_t)row * H);
    const uint4* w_ptr = reinterpret_cast<const uint4*>(weight);
    uint4* y_ptr = reinterpret_cast<uint4*>(norm_out + (size_t)row * H);
    uint4* h_ptr = norm_out_f16 ? reinterpret_cast<uint4*>(norm_out_f16 + (size_t)row * H) : nullptr;

    auto reduce_u4_bf16 = [&](int vec_idx) -> uint4 {
        float s0 = 0.0f, s1 = 0.0f, s2 = 0.0f, s3 = 0.0f;
        float s4 = 0.0f, s5 = 0.0f, s6 = 0.0f, s7 = 0.0f;
        const float* pk = p_row + ((size_t)vec_idx << 3);
        for (int sk = 0; sk < split_k; ++sk) {
            const float* ps = pk + (size_t)sk * sk_stride;
            float4 p0 = *reinterpret_cast<const float4*>(ps);
            float4 p1 = *reinterpret_cast<const float4*>(ps + 4);
            s0 += p0.x; s1 += p0.y; s2 += p0.z; s3 += p0.w;
            s4 += p1.x; s5 += p1.y; s6 += p1.z; s7 += p1.w;
        }
        uint4 dv;
        __nv_bfloat162* dp = reinterpret_cast<__nv_bfloat162*>(&dv);
        dp[0] = __floats2bfloat162_rn(s0, s1);
        dp[1] = __floats2bfloat162_rn(s2, s3);
        dp[2] = __floats2bfloat162_rn(s4, s5);
        dp[3] = __floats2bfloat162_rn(s6, s7);
        return dv;
    };

    /* Exact same 256-thread pairwise accumulation & 8-warp tree as k_add_rmsnorm (0 spills, 0 stack frame!) */
    float sum_sq = 0.0f;
    uint4 sv_reg[2];
    if (vecs <= 512) {
        #pragma unroll
        for (int k = 0; k < 2; ++k) {
            int i = tid + k * 256;
            if (i < vecs) {
                uint4 rv = r_ptr[i], dv = reduce_u4_bf16(i), sv;
                const __nv_bfloat162* rp = reinterpret_cast<const __nv_bfloat162*>(&rv);
                const __nv_bfloat162* dp = reinterpret_cast<const __nv_bfloat162*>(&dv);
                __nv_bfloat162* sp = reinterpret_cast<__nv_bfloat162*>(&sv);
                #pragma unroll
                for (int j = 0; j < 4; ++j) {
                    float2 rf = __bfloat1622float2(rp[j]);
                    float2 df = __bfloat1622float2(dp[j]);
                    float sx = rf.x + df.x, sy = rf.y + df.y;
                    sum_sq += sx * sx + sy * sy;
                    sp[j] = __floats2bfloat162_rn(sx, sy);
                }
                r_ptr[i] = sv;
                sv_reg[k] = sv;
            }
        }
    } else {
        for (int i = tid; i < vecs; i += blockDim.x) {
            uint4 rv = r_ptr[i], dv = reduce_u4_bf16(i), sv;
            const __nv_bfloat162* rp = reinterpret_cast<const __nv_bfloat162*>(&rv);
            const __nv_bfloat162* dp = reinterpret_cast<const __nv_bfloat162*>(&dv);
            __nv_bfloat162* sp = reinterpret_cast<__nv_bfloat162*>(&sv);
            #pragma unroll
            for (int j = 0; j < 4; ++j) {
                float2 rf = __bfloat1622float2(rp[j]);
                float2 df = __bfloat1622float2(dp[j]);
                float sx = rf.x + df.x, sy = rf.y + df.y;
                sum_sq += sx * sx + sy * sy;
                sp[j] = __floats2bfloat162_rn(sx, sy);
            }
            r_ptr[i] = sv;
        }
    }
    sum_sq = warp_reduce_sum(sum_sq);
    __shared__ float smem[32];
    int lane = tid & 31, wid = tid >> 5;
    if (lane == 0) smem[wid] = sum_sq;
    __syncthreads();
    float total = (tid < (int)(blockDim.x >> 5)) ? smem[lane] : 0.0f;
    if (wid == 0) {
        total = warp_reduce_sum(total);
        if (lane == 0) smem[0] = rsqrtf(total / (float)H + eps);
    }
    __syncthreads();
    float inv = smem[0];

    auto write_norm = [&](int i, uint4 sv) {
        uint4 wv = w_ptr[i], yv;
        const __nv_bfloat162* sp = reinterpret_cast<const __nv_bfloat162*>(&sv);
        const __nv_bfloat162* wp = reinterpret_cast<const __nv_bfloat162*>(&wv);
        if (h_ptr) {
            __half2* hp = reinterpret_cast<__half2*>(&yv);
            #pragma unroll
            for (int j = 0; j < 4; ++j) {
                float2 sf = __bfloat1622float2(sp[j]), wf = __bfloat1622float2(wp[j]);
                hp[j] = __floats2half2_rn(sf.x * inv * wf.x, sf.y * inv * wf.y);
            }
            h_ptr[i] = yv;
        } else {
            __nv_bfloat162* yp = reinterpret_cast<__nv_bfloat162*>(&yv);
            #pragma unroll
            for (int j = 0; j < 4; ++j) {
                float2 sf = __bfloat1622float2(sp[j]), wf = __bfloat1622float2(wp[j]);
                yp[j] = __floats2bfloat162_rn(sf.x * inv * wf.x, sf.y * inv * wf.y);
            }
            y_ptr[i] = yv;
        }
    };
    if (vecs <= 512) {
        #pragma unroll
        for (int k = 0; k < 2; ++k) {
            int i = tid + k * 256;
            if (i < vecs) write_norm(i, sv_reg[k]);
        }
    } else {
        for (int i = tid; i < vecs; i += blockDim.x) write_norm(i, r_ptr[i]);
    }
}

__global__ void k_splitk_reduce_silu_f16(
    __nv_bfloat16* __restrict__ out,
    __half* __restrict__ out_f16,
    const float* __restrict__ partial,
    const AsStepDesc* __restrict__ desc,
    int32_t M_bucket, int32_t ffn, int32_t split_k
) {
    int row = blockIdx.y;
    if (row >= desc->num_tokens) return;
    int col = (blockIdx.x * blockDim.x + threadIdx.x) << 2;
    if (col + 3 >= ffn) return;
    int32_t ffn2 = ffn << 1;
    size_t sk_stride = (size_t)M_bucket * (size_t)ffn2;
    const float* g_base = partial + (size_t)row * ffn2 + col;
    const float* u_base = g_base + ffn;
    float g0 = 0.0f, g1 = 0.0f, g2 = 0.0f, g3 = 0.0f;
    float u0 = 0.0f, u1 = 0.0f, u2 = 0.0f, u3 = 0.0f;
    for (int sk = 0; sk < split_k; ++sk) {
        size_t off = (size_t)sk * sk_stride;
        float4 gv = *reinterpret_cast<const float4*>(g_base + off);
        float4 uv = *reinterpret_cast<const float4*>(u_base + off);
        g0 += gv.x; g1 += gv.y; g2 += gv.z; g3 += gv.w;
        u0 += uv.x; u1 += uv.y; u2 += uv.z; u3 += uv.w;
    }
    /* Match unfused k_marlin_splitk_reduce -> BF16 -> k_silu_mul expression bit-for-bit! */
    float2 ga = __bfloat1622float2(__floats2bfloat162_rn(g0, g1));
    float2 gb = __bfloat1622float2(__floats2bfloat162_rn(g2, g3));
    float2 ua = __bfloat1622float2(__floats2bfloat162_rn(u0, u1));
    float2 ub = __bfloat1622float2(__floats2bfloat162_rn(u2, u3));
    float y0 = __fdividef(ga.x, 1.0f + __expf(-ga.x)) * ua.x;
    float y1 = __fdividef(ga.y, 1.0f + __expf(-ga.y)) * ua.y;
    float y2 = __fdividef(gb.x, 1.0f + __expf(-gb.x)) * ub.x;
    float y3 = __fdividef(gb.y, 1.0f + __expf(-gb.y)) * ub.y;
    if (out_f16) {
        __half2* dst = reinterpret_cast<__half2*>(out_f16 + (size_t)row * ffn + col);
        dst[0] = __floats2half2_rn(y0, y1);
        dst[1] = __floats2half2_rn(y2, y3);
    } else {
        __nv_bfloat162* dst = reinterpret_cast<__nv_bfloat162*>(out + (size_t)row * ffn + col);
        dst[0] = __floats2bfloat162_rn(y0, y1);
        dst[1] = __floats2bfloat162_rn(y2, y3);
    }
}

__global__ void k_splitk_reduce_rope_kv_scatter(
    __nv_bfloat16* __restrict__ q_out,
    __nv_bfloat16* __restrict__ kv_layer,
    const float* __restrict__ partial,
    const __nv_bfloat16* __restrict__ q_norm_w,
    const __nv_bfloat16* __restrict__ k_norm_w,
    const float* __restrict__ inv_freq,
    const int32_t* __restrict__ block_table,
    const AsStepDesc* __restrict__ desc,
    int32_t M_bucket, int32_t n_q_heads, int32_t n_kv_heads,
    int32_t split_k, float eps
) {
    int t = blockIdx.x;
    if (t >= desc->num_tokens) return;
    int head_idx = blockIdx.y;
    int pair = threadIdx.x;
    int pos = desc->token_pos[t];
    int32_t qkv_stride = (n_q_heads + 2 * n_kv_heads) * AS_HEAD_DIM;
    size_t sk_stride = (size_t)M_bucket * (size_t)qkv_stride;
    const float* tok_p = partial + (size_t)t * qkv_stride;

    float angle = (float)pos * inv_freq[pair];
    float s, c;
    sincosf(angle, &s, &c);

    if (head_idx < n_q_heads) {
        const float* src = tok_p + head_idx * AS_HEAD_DIM;
        float x0 = 0.0f, x1 = 0.0f;
        for (int sk = 0; sk < split_k; ++sk) {
            size_t so = (size_t)sk * sk_stride;
            x0 += src[so + pair];
            x1 += src[so + pair + 64];
        }
        /* Match unfused k_marlin_splitk_reduce -> BF16 -> k_qknorm_rope_kv_scatter bit-for-bit! */
        x0 = __bfloat162float(__float2bfloat16(x0));
        x1 = __bfloat162float(__float2bfloat16(x1));
        if (q_norm_w != nullptr) {
            float ss = warp_reduce_sum(x0 * x0 + x1 * x1);
            __shared__ float wsum[2];
            if ((pair & 31) == 0) wsum[pair >> 5] = ss;
            __syncthreads();
            float inv_rms = rsqrtf((wsum[0] + wsum[1]) / 128.0f + eps);
            x0 = x0 * inv_rms * __bfloat162float(q_norm_w[pair]);
            x1 = x1 * inv_rms * __bfloat162float(q_norm_w[pair + 64]);
        }
        __nv_bfloat16* dst = q_out + ((size_t)t * n_q_heads + head_idx) * AS_HEAD_DIM;
        dst[pair]      = __float2bfloat16(x0 * c - x1 * s);
        dst[pair + 64] = __float2bfloat16(x1 * c + x0 * s);
    } else {
        int kvh = head_idx - n_q_heads;
        const float* k_src = tok_p + (n_q_heads + kvh) * AS_HEAD_DIM;
        const float* v_src = tok_p + (n_q_heads + n_kv_heads + kvh) * AS_HEAD_DIM;
        float k0 = 0.0f, k1 = 0.0f, v0 = 0.0f, v1 = 0.0f;
        for (int sk = 0; sk < split_k; ++sk) {
            size_t so = (size_t)sk * sk_stride;
            k0 += k_src[so + pair];
            k1 += k_src[so + pair + 64];
            v0 += v_src[so + pair];
            v1 += v_src[so + pair + 64];
        }
        k0 = __bfloat162float(__float2bfloat16(k0));
        k1 = __bfloat162float(__float2bfloat16(k1));
        if (k_norm_w != nullptr) {
            float ss = warp_reduce_sum(k0 * k0 + k1 * k1);
            __shared__ float wsum[2];
            if ((pair & 31) == 0) wsum[pair >> 5] = ss;
            __syncthreads();
            float inv_rms = rsqrtf((wsum[0] + wsum[1]) / 128.0f + eps);
            k0 = k0 * inv_rms * __bfloat162float(k_norm_w[pair]);
            k1 = k1 * inv_rms * __bfloat162float(k_norm_w[pair + 64]);
        }
        int seq_slot = desc->token_seq_slot[t];
        int phys_blk = block_table[(size_t)seq_slot * AS_MAX_BLOCKS_PER_SEQ + (pos >> 4)];
        size_t kv_stride   = (size_t)n_kv_heads * AS_BLOCK_SIZE * AS_HEAD_DIM;
        size_t blk_stride  = kv_stride * 2;
        size_t head_stride = (size_t)AS_BLOCK_SIZE * AS_HEAD_DIM;
        size_t base = (size_t)phys_blk * blk_stride +
                      (size_t)kvh * head_stride +
                      (size_t)(pos & 15) * AS_HEAD_DIM;
        __nv_bfloat16* k_dst = kv_layer + base;
        __nv_bfloat16* v_dst = kv_layer + base + kv_stride;
        k_dst[pair]      = __float2bfloat16(k0 * c - k1 * s);
        k_dst[pair + 64] = __float2bfloat16(k1 * c + k0 * s);
        v_dst[pair]      = __float2bfloat16(v0);
        v_dst[pair + 64] = __float2bfloat16(v1);
    }
}

#endif /* ALIEN_SERVE_FUSED_EPILOGUE_CUH */
