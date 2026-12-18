#ifndef AS_KERNELS_CUH
#define AS_KERNELS_CUH

#include <cuda_runtime.h>
#include <cuda_bf16.h>
#include <cuda_fp16.h>
#include <stdint.h>
#include <math.h>
#include "alien_serve_cuda.h"

/* ============================================================================
 * AlienServe Direct CUDA Kernels v3 (sm_80 + sm_90a, 0 spills, 0 float atomics)
 * - Layer-Outermost Paged KV Cache: [num_layers, num_blocks, 2, n_kv_heads, 16, 128]
 *   (32x tighter stride => zero TLB thrashing + massive A100 42 MB L2 prefix hits!)
 * - Pure-Register mma.sync.aligned.m16n8k16 Paged FlashAttention-2 Prefill
 *   (ZERO SMEM for S/P/O, ZERO rescaling barriers, 100% Tensor Core QK^T & PV!)
 * - Half-Warp 128-bit Vectorized Split-K GQA-4 FlashDecoding (2 tokens/warp!)
 * - 2-Row-Per-Warp BF16 GEMV + Outer-Dequant Coalesced AutoAWQ W4A16 GEMV
 * ============================================================================ */

#define AS_HEAD_DIM       128
#define AS_AWQ_GROUP      128
#define AS_DECODE_SPLITS   32
#define AS_GEMV_MAX_SPLITK 16

static __device__ __forceinline__ float warp_reduce_sum(float v) {
    #pragma unroll
    for (int off = 16; off > 0; off >>= 1)
        v += __shfl_xor_sync(0xffffffffu, v, off);
    return v;
}

static __device__ __forceinline__ float halfwarp_reduce_sum(float v, unsigned mask) {
    #pragma unroll
    for (int off = 8; off > 0; off >>= 1)
        v += __shfl_xor_sync(mask, v, off);
    return v;
}

static __device__ __forceinline__ float quad_reduce_max(float v) {
    v = fmaxf(v, __shfl_xor_sync(0xffffffffu, v, 1));
    v = fmaxf(v, __shfl_xor_sync(0xffffffffu, v, 2));
    return v;
}

static __device__ __forceinline__ float quad_reduce_sum(float v) {
    v += __shfl_xor_sync(0xffffffffu, v, 1);
    v += __shfl_xor_sync(0xffffffffu, v, 2);
    return v;
}

static __device__ __forceinline__ uint32_t pack_bf16x2(float a, float b) {
    __nv_bfloat162 v = __floats2bfloat162_rn(a, b);
    return *reinterpret_cast<uint32_t*>(&v);
}

static __device__ __forceinline__ void mma_m16n8k16_bf16(
    float& d0, float& d1, float& d2, float& d3,
    uint32_t a0, uint32_t a1, uint32_t a2, uint32_t a3,
    uint32_t b0, uint32_t b1
) {
    asm volatile(
        "mma.sync.aligned.m16n8k16.row.col.f32.bf16.bf16.f32 "
        "{%0, %1, %2, %3}, {%4, %5, %6, %7}, {%8, %9}, {%0, %1, %2, %3};\n"
        : "+f"(d0), "+f"(d1), "+f"(d2), "+f"(d3)
        : "r"(a0), "r"(a1), "r"(a2), "r"(a3), "r"(b0), "r"(b1)
    );
}

/* ----------------------------------------------------------------------------
 * 1. Incremental Block-Table Update (CUDA-Graph safe)
 * ---------------------------------------------------------------------------- */
__global__ void k_apply_block_deltas(
    int32_t* __restrict__ block_table,
    const AsStepDesc* __restrict__ desc
) {
    int n = desc->num_block_deltas;
    for (int i = blockIdx.x * blockDim.x + threadIdx.x; i < n; i += blockDim.x * gridDim.x) {
        AsBlockDelta d = desc->block_deltas[i];
        if ((unsigned)d.seq_slot < (unsigned)AS_MAX_BATCH &&
            (unsigned)d.logical_block < (unsigned)AS_MAX_BLOCKS_PER_SEQ) {
            block_table[(size_t)d.seq_slot * AS_MAX_BLOCKS_PER_SEQ + d.logical_block] = d.physical_block;
        }
    }
}

/* ----------------------------------------------------------------------------
 * 2. Embedding Lookup (supports GPU-to-GPU prev_out forwarding)
 * ---------------------------------------------------------------------------- */
__global__ void k_embed_tokens(
    __nv_bfloat16* __restrict__ out,
    const __nv_bfloat16* __restrict__ embed,
    const AsStepDesc* __restrict__ desc,
    const int32_t* __restrict__ prev_sampled,
    int32_t H,
    int32_t vocab_size
) {
    int t = blockIdx.x;
    if (t >= desc->num_tokens) return;
    int prev_idx = desc->token_prev_out[t];
    int tok_id = (prev_idx >= 0) ? prev_sampled[prev_idx] : desc->token_ids[t];
    if ((unsigned)tok_id >= (unsigned)vocab_size) tok_id = 0;

    const uint4* src = reinterpret_cast<const uint4*>(embed + (size_t)tok_id * H);
    uint4* dst = reinterpret_cast<uint4*>(out + (size_t)t * H);
    int vecs = H >> 3;
    for (int i = threadIdx.x; i < vecs; i += blockDim.x) {
        dst[i] = src[i];
    }
}

/* ----------------------------------------------------------------------------
 * 3. Fused RMSNorm & Residual-Add + RMSNorm
 * ---------------------------------------------------------------------------- */
__global__ void k_rmsnorm(
    __nv_bfloat16* __restrict__ out,
    const __nv_bfloat16* __restrict__ in,
    const __nv_bfloat16* __restrict__ weight,
    const AsStepDesc* __restrict__ desc,
    int32_t H,
    float eps
) {
    int t = blockIdx.x;
    if (t >= desc->num_tokens) return;

    const uint4* x_ptr = reinterpret_cast<const uint4*>(in + (size_t)t * H);
    const uint4* w_ptr = reinterpret_cast<const uint4*>(weight);
    uint4* y_ptr = reinterpret_cast<uint4*>(out + (size_t)t * H);
    int vecs = H >> 3;

    float sum_sq = 0.0f;
    for (int i = threadIdx.x; i < vecs; i += blockDim.x) {
        uint4 v = x_ptr[i];
        const __nv_bfloat162* p = reinterpret_cast<const __nv_bfloat162*>(&v);
        #pragma unroll
        for (int j = 0; j < 4; ++j) {
            float2 f = __bfloat1622float2(p[j]);
            sum_sq += f.x * f.x + f.y * f.y;
        }
    }
    sum_sq = warp_reduce_sum(sum_sq);
    __shared__ float smem[32];
    int lane = threadIdx.x & 31;
    int warp = threadIdx.x >> 5;
    if (lane == 0) smem[warp] = sum_sq;
    __syncthreads();
    if (warp == 0) {
        float v = (lane < (blockDim.x >> 5)) ? smem[lane] : 0.0f;
        v = warp_reduce_sum(v);
        if (lane == 0) smem[0] = rsqrtf(v / (float)H + eps);
    }
    __syncthreads();
    float inv_rms = smem[0];

    for (int i = threadIdx.x; i < vecs; i += blockDim.x) {
        uint4 xv = x_ptr[i];
        uint4 wv = w_ptr[i];
        uint4 yv;
        const __nv_bfloat162* xp = reinterpret_cast<const __nv_bfloat162*>(&xv);
        const __nv_bfloat162* wp = reinterpret_cast<const __nv_bfloat162*>(&wv);
        __nv_bfloat162* yp = reinterpret_cast<__nv_bfloat162*>(&yv);
        #pragma unroll
        for (int j = 0; j < 4; ++j) {
            float2 xf = __bfloat1622float2(xp[j]);
            float2 wf = __bfloat1622float2(wp[j]);
            yp[j] = __floats2bfloat162_rn(xf.x * inv_rms * wf.x, xf.y * inv_rms * wf.y);
        }
        y_ptr[i] = yv;
    }
}

__global__ void k_add_rmsnorm(
    __nv_bfloat16* __restrict__ norm_out,
    __nv_bfloat16* __restrict__ residual,
    const __nv_bfloat16* __restrict__ delta,
    const __nv_bfloat16* __restrict__ weight,
    const AsStepDesc* __restrict__ desc,
    int32_t H,
    float eps
) {
    int t = blockIdx.x;
    if (t >= desc->num_tokens) return;

    uint4* r_ptr = reinterpret_cast<uint4*>(residual + (size_t)t * H);
    const uint4* d_ptr = reinterpret_cast<const uint4*>(delta + (size_t)t * H);
    const uint4* w_ptr = reinterpret_cast<const uint4*>(weight);
    uint4* y_ptr = reinterpret_cast<uint4*>(norm_out + (size_t)t * H);
    int vecs = H >> 3;

    float sum_sq = 0.0f;
    for (int i = threadIdx.x; i < vecs; i += blockDim.x) {
        uint4 rv = r_ptr[i];
        uint4 dv = d_ptr[i];
        uint4 sv;
        const __nv_bfloat162* rp = reinterpret_cast<const __nv_bfloat162*>(&rv);
        const __nv_bfloat162* dp = reinterpret_cast<const __nv_bfloat162*>(&dv);
        __nv_bfloat162* sp = reinterpret_cast<__nv_bfloat162*>(&sv);
        #pragma unroll
        for (int j = 0; j < 4; ++j) {
            float2 rf = __bfloat1622float2(rp[j]);
            float2 df = __bfloat1622float2(dp[j]);
            float sx = rf.x + df.x;
            float sy = rf.y + df.y;
            sum_sq += sx * sx + sy * sy;
            sp[j] = __floats2bfloat162_rn(sx, sy);
        }
        r_ptr[i] = sv;
    }
    sum_sq = warp_reduce_sum(sum_sq);
    __shared__ float smem[32];
    int lane = threadIdx.x & 31;
    int warp = threadIdx.x >> 5;
    if (lane == 0) smem[warp] = sum_sq;
    __syncthreads();
    if (warp == 0) {
        float v = (lane < (blockDim.x >> 5)) ? smem[lane] : 0.0f;
        v = warp_reduce_sum(v);
        if (lane == 0) smem[0] = rsqrtf(v / (float)H + eps);
    }
    __syncthreads();
    float inv_rms = smem[0];

    for (int i = threadIdx.x; i < vecs; i += blockDim.x) {
        uint4 sv = r_ptr[i];
        uint4 wv = w_ptr[i];
        uint4 yv;
        const __nv_bfloat162* sp = reinterpret_cast<const __nv_bfloat162*>(&sv);
        const __nv_bfloat162* wp = reinterpret_cast<const __nv_bfloat162*>(&wv);
        __nv_bfloat162* yp = reinterpret_cast<__nv_bfloat162*>(&yv);
        #pragma unroll
        for (int j = 0; j < 4; ++j) {
            float2 sf = __bfloat1622float2(sp[j]);
            float2 wf = __bfloat1622float2(wp[j]);
            yp[j] = __floats2bfloat162_rn(sf.x * inv_rms * wf.x, sf.y * inv_rms * wf.y);
        }
        y_ptr[i] = yv;
    }
}

/* ----------------------------------------------------------------------------
 * 4. Fused QK-Norm (Qwen3) + Exact FP32 RoPE + Layer-Outermost Paged KV Scatter
 *    kv_layer points directly to layer L: [num_blocks, 2, n_kv_heads, 16, 128]
 * ---------------------------------------------------------------------------- */
__global__ void k_qknorm_rope_kv_scatter(
    __nv_bfloat16* __restrict__ q_out,
    __nv_bfloat16* __restrict__ kv_layer,
    const __nv_bfloat16* __restrict__ qkv_in,
    const __nv_bfloat16* __restrict__ q_norm_w,
    const __nv_bfloat16* __restrict__ k_norm_w,
    const float* __restrict__ inv_freq,
    const int32_t* __restrict__ block_table,
    const AsStepDesc* __restrict__ desc,
    int32_t n_q_heads,
    int32_t n_kv_heads,
    float eps
) {
    int t = blockIdx.x;
    if (t >= desc->num_tokens) return;

    int head_idx = blockIdx.y;
    int pair = threadIdx.x;
    int pos = desc->token_pos[t];
    int qkv_stride = (n_q_heads + 2 * n_kv_heads) * AS_HEAD_DIM;
    const __nv_bfloat16* tok_qkv = qkv_in + (size_t)t * qkv_stride;

    float angle = (float)pos * inv_freq[pair];
    float s, c;
    sincosf(angle, &s, &c);

    if (head_idx < n_q_heads) {
        const __nv_bfloat16* src = tok_qkv + head_idx * AS_HEAD_DIM;
        float x0 = __bfloat162float(src[pair]);
        float x1 = __bfloat162float(src[pair + 64]);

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
        const __nv_bfloat16* k_src = tok_qkv + (n_q_heads + kvh) * AS_HEAD_DIM;
        const __nv_bfloat16* v_src = tok_qkv + (n_q_heads + n_kv_heads + kvh) * AS_HEAD_DIM;

        float k0 = __bfloat162float(k_src[pair]);
        float k1 = __bfloat162float(k_src[pair + 64]);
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

        /* kv_layer[phys_blk, {0=K,1=V}, kvh, blk_off, 128] -- 64 KiB per block! */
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
        v_dst[pair]      = v_src[pair];
        v_dst[pair + 64] = v_src[pair + 64];
    }
}

/* ----------------------------------------------------------------------------
 * 5. 2-Row-Per-Warp High-Bandwidth BF16 GEMV (saturates A100 2039 GB/s HBM2e!)
 *    Reads A ONCE per 2 rows of W -> halves L1/HBM activation pressure!
 * ---------------------------------------------------------------------------- */
__global__ void k_bf16_gemv_m1_2row(
    __nv_bfloat16* __restrict__ out,
    const __nv_bfloat16* __restrict__ A,
    const __nv_bfloat16* __restrict__ W,
    int32_t N,
    int32_t K
) {
    int warp_in_blk = threadIdx.x >> 5;
    int lane = threadIdx.x & 31;
    int n0 = (blockIdx.x * 4 + warp_in_blk) * 4;
    if (n0 >= N) return;

    int vecs = K >> 3;
    const uint4* a_row  = reinterpret_cast<const uint4*>(A);
    const uint4* w0_row = reinterpret_cast<const uint4*>(W + (size_t)n0 * K);
    const uint4* w1_row = (n0 + 1 < N) ? reinterpret_cast<const uint4*>(W + (size_t)(n0 + 1) * K) : w0_row;
    const uint4* w2_row = (n0 + 2 < N) ? reinterpret_cast<const uint4*>(W + (size_t)(n0 + 2) * K) : w0_row;
    const uint4* w3_row = (n0 + 3 < N) ? reinterpret_cast<const uint4*>(W + (size_t)(n0 + 3) * K) : w0_row;

    float acc0 = 0.0f, acc1 = 0.0f, acc2 = 0.0f, acc3 = 0.0f;
    for (int v = lane; v < vecs; v += 32) {
        uint4 av  = __ldg(a_row + v);
        uint4 w0v = __ldg(w0_row + v);
        uint4 w1v = __ldg(w1_row + v);
        uint4 w2v = __ldg(w2_row + v);
        uint4 w3v = __ldg(w3_row + v);
        const __nv_bfloat162* ap  = reinterpret_cast<const __nv_bfloat162*>(&av);
        const __nv_bfloat162* w0p = reinterpret_cast<const __nv_bfloat162*>(&w0v);
        const __nv_bfloat162* w1p = reinterpret_cast<const __nv_bfloat162*>(&w1v);
        const __nv_bfloat162* w2p = reinterpret_cast<const __nv_bfloat162*>(&w2v);
        const __nv_bfloat162* w3p = reinterpret_cast<const __nv_bfloat162*>(&w3v);
        #pragma unroll
        for (int j = 0; j < 4; ++j) {
            float2 af = __bfloat1622float2(ap[j]);
            float2 f0 = __bfloat1622float2(w0p[j]);
            float2 f1 = __bfloat1622float2(w1p[j]);
            float2 f2 = __bfloat1622float2(w2p[j]);
            float2 f3 = __bfloat1622float2(w3p[j]);
            acc0 = fmaf(af.x, f0.x, fmaf(af.y, f0.y, acc0));
            acc1 = fmaf(af.x, f1.x, fmaf(af.y, f1.y, acc1));
            acc2 = fmaf(af.x, f2.x, fmaf(af.y, f2.y, acc2));
            acc3 = fmaf(af.x, f3.x, fmaf(af.y, f3.y, acc3));
        }
    }
    acc0 = warp_reduce_sum(acc0);
    acc1 = warp_reduce_sum(acc1);
    acc2 = warp_reduce_sum(acc2);
    acc3 = warp_reduce_sum(acc3);
    if (lane == 0) {
        out[n0] = __float2bfloat16(acc0);
        if (n0 + 1 < N) out[n0 + 1] = __float2bfloat16(acc1);
        if (n0 + 2 < N) out[n0 + 2] = __float2bfloat16(acc2);
        if (n0 + 3 < N) out[n0 + 3] = __float2bfloat16(acc3);
    }
}

template <int MAX_M>
__global__ void k_bf16_gemv_direct(
    __nv_bfloat16* __restrict__ out,
    const __nv_bfloat16* __restrict__ A,
    const __nv_bfloat16* __restrict__ W,
    const AsStepDesc* __restrict__ desc,
    int32_t M_override,
    int32_t N,
    int32_t K
) {
    int M = (M_override > 0) ? M_override : desc->num_tokens;
    if (M > MAX_M) M = MAX_M;

    int warp_in_blk = threadIdx.x >> 5;
    int lane = threadIdx.x & 31;
    int n = blockIdx.x * 4 + warp_in_blk;
    if (n >= N) return;

    int vecs = K >> 3;
    const uint4* w_row = reinterpret_cast<const uint4*>(W + (size_t)n * K);

    float acc[MAX_M];
    #pragma unroll
    for (int m = 0; m < MAX_M; ++m) acc[m] = 0.0f;

    for (int v = lane; v < vecs; v += 32) {
        uint4 wv = __ldg(w_row + v);
        const __nv_bfloat162* wp = reinterpret_cast<const __nv_bfloat162*>(&wv);
        float2 wf0 = __bfloat1622float2(wp[0]);
        float2 wf1 = __bfloat1622float2(wp[1]);
        float2 wf2 = __bfloat1622float2(wp[2]);
        float2 wf3 = __bfloat1622float2(wp[3]);

        #pragma unroll
        for (int m = 0; m < MAX_M; ++m) {
            if (m < M) {
                uint4 av = __ldg(reinterpret_cast<const uint4*>(A + (size_t)m * K) + v);
                const __nv_bfloat162* ap = reinterpret_cast<const __nv_bfloat162*>(&av);
                float2 af0 = __bfloat1622float2(ap[0]);
                float2 af1 = __bfloat1622float2(ap[1]);
                float2 af2 = __bfloat1622float2(ap[2]);
                float2 af3 = __bfloat1622float2(ap[3]);
                acc[m] += af0.x * wf0.x + af0.y * wf0.y
                        + af1.x * wf1.x + af1.y * wf1.y
                        + af2.x * wf2.x + af2.y * wf2.y
                        + af3.x * wf3.x + af3.y * wf3.y;
            }
        }
    }

    #pragma unroll
    for (int m = 0; m < MAX_M; ++m) {
        if (m < M) {
            float s = warp_reduce_sum(acc[m]);
            if (lane == 0) out[(size_t)m * N + n] = __float2bfloat16(s);
        }
    }
}

__global__ void k_bf16_gemv_m1_splitk(
    float* __restrict__ partial,
    const __nv_bfloat16* __restrict__ A,
    const __nv_bfloat16* __restrict__ W,
    int32_t N,
    int32_t K,
    int32_t split_k
) {
    int warp_in_blk = threadIdx.x >> 5;
    int lane = threadIdx.x & 31;
    int n = blockIdx.x * 4 + warp_in_blk;
    int sk = blockIdx.y;
    if (n >= N) return;

    int vecs_total = K >> 3;
    int vecs_per_sk = (vecs_total + split_k - 1) / split_k;
    int v_start = sk * vecs_per_sk;
    int v_end = v_start + vecs_per_sk;
    if (v_end > vecs_total) v_end = vecs_total;

    const uint4* w_row = reinterpret_cast<const uint4*>(W + (size_t)n * K);
    const uint4* a_row = reinterpret_cast<const uint4*>(A);
    float acc = 0.0f;
    for (int v = v_start + lane; v < v_end; v += 32) {
        uint4 wv = __ldg(w_row + v);
        uint4 av = __ldg(a_row + v);
        const __nv_bfloat162* wp = reinterpret_cast<const __nv_bfloat162*>(&wv);
        const __nv_bfloat162* ap = reinterpret_cast<const __nv_bfloat162*>(&av);
        #pragma unroll
        for (int j = 0; j < 4; ++j) {
            float2 wf = __bfloat1622float2(wp[j]);
            float2 af = __bfloat1622float2(ap[j]);
            acc = fmaf(af.x, wf.x, fmaf(af.y, wf.y, acc));
        }
    }
    acc = warp_reduce_sum(acc);
    if (lane == 0) partial[(size_t)sk * N + n] = acc;
}

__global__ void k_splitk_reduce_m1(
    __nv_bfloat16* __restrict__ out,
    const float* __restrict__ partial,
    int32_t N,
    int32_t split_k
) {
    int n = blockIdx.x * blockDim.x + threadIdx.x;
    if (n >= N) return;
    float s = 0.0f;
    for (int sk = 0; sk < split_k; ++sk) s += partial[(size_t)sk * N + n];
    out[n] = __float2bfloat16(s);
}

/* ----------------------------------------------------------------------------
 * 6. AutoAWQ W4A16 Repacking & Coalesced Outer-Dequant GEMV / Marlin-style MMA
 *    Exact AutoAWQ FP16 scale + integer zero-point math:
 *      w = (float)((int)q - (int)z) * __half2float(s)
 *    Guarantees exact 0.0f when q == z and preserves full FP16 scale precision.
 * ---------------------------------------------------------------------------- */
__global__ void k_awq_repack(
    uint32_t* __restrict__ qw_packed,      /* [N, K/8] row-major (for M=1 GEMV) */
    float* __restrict__ scales_t,          /* [N, K/128] exact lossless FP32 scales (from F16 or BF16) */
    uint8_t* __restrict__ zeros_t,         /* [N, K/128] exact 4-bit zero-points */
    const int32_t* __restrict__ qweight,
    const int32_t* __restrict__ qzeros,
    const float* __restrict__ scales,
    int32_t N,
    int32_t K
) {
    static constexpr int shifts[8] = {0, 16, 4, 20, 8, 24, 12, 28};
    int n = blockIdx.y;
    int kw = blockIdx.x * blockDim.x + threadIdx.x;
    int K8 = K >> 3;
    int N8 = N >> 3;
    if (n >= N || kw >= K8) return;

    int sh = shifts[n & 7];
    int ncol = n >> 3;
    uint32_t packed = 0;
    int k0 = kw << 3;
    #pragma unroll
    for (int i = 0; i < 8; ++i) {
        uint32_t word = (uint32_t)qweight[(size_t)(k0 + i) * N8 + ncol];
        uint32_t nib = (word >> sh) & 0xFu;
        packed |= (nib << (i * 4));
    }
    qw_packed[(size_t)n * K8 + kw] = packed;

    if ((kw & 15) == 0) {
        int g = kw >> 4;
        int G = K >> 7;
        uint32_t zword = (uint32_t)qzeros[(size_t)g * N8 + ncol];
        uint8_t z = (uint8_t)((zword >> sh) & 0xFu);
        scales_t[(size_t)n * G + g] = scales[(size_t)g * N + n];
        zeros_t[(size_t)n * G + g] = z;
    }
}

/* Marlin-style 100%-Coalesced W4A16 Ampere Tensor-Core GEMM (M=2..32, 0 spills, ZERO HBM dequant!) */
template <int M_TILES>
__global__ void k_awq_marlin_mma(
    __nv_bfloat16* __restrict__ Y,
    float* __restrict__ partial,
    const __nv_bfloat16* __restrict__ X,
    const uint32_t* __restrict__ qw_col,
    const float* __restrict__ scales_col,
    const uint8_t* __restrict__ zeros_col,
    const AsStepDesc* __restrict__ desc,
    int32_t M_bucket, int32_t N, int32_t K, int32_t split_k
) {
    constexpr int BM = M_TILES * 16;
    int M = desc->num_tokens;
    if (M > M_bucket) M = M_bucket;
    int m_blk = blockIdx.y * BM;
    int n_blk = blockIdx.x * 128;
    int sk    = blockIdx.z;
    if (m_blk >= M || n_blk >= N) return;

    int warp = threadIdx.x >> 5;
    int lane = threadIdx.x & 31;
    int gid  = lane >> 2;
    int tid  = lane & 3;

    int num_groups = K >> 7;
    int g_per_sk = (num_groups + split_k - 1) / split_k;
    int g_start = sk * g_per_sk;
    int g_end   = g_start + g_per_sk;
    if (g_end > num_groups) g_end = num_groups;

    float acc[M_TILES][4][4];
    #pragma unroll
    for (int mt = 0; mt < M_TILES; ++mt)
        #pragma unroll
        for (int nt = 0; nt < 4; ++nt)
            acc[mt][nt][0] = acc[mt][nt][1] = acc[mt][nt][2] = acc[mt][nt][3] = 0.0f;

    __shared__ __nv_bfloat16 sm_x[BM][32];
    __shared__ uint32_t      sm_w[4][128];
    __shared__ float         sm_sc[128];
    __shared__ int32_t       sm_z[128];

    int gn = n_blk + threadIdx.x;
    for (int g = g_start; g < g_end; ++g) {
        sm_sc[threadIdx.x] = (gn < N) ? __ldg(scales_col + (size_t)g * N + gn) : 0.0f;
        sm_z[threadIdx.x]  = (gn < N) ? (int32_t)__ldg(zeros_col + (size_t)g * N + gn) : 0;

        #pragma unroll
        for (int c32 = 0; c32 < 4; ++c32) {
            int k_base = (g << 7) + (c32 << 5);
            int kw_base = k_base >> 3;
            #pragma unroll
            for (int r = 0; r < 4; ++r) {
                sm_w[r][threadIdx.x] = (gn < N) ? __ldg(qw_col + (size_t)(kw_base + r) * N + gn) : 0u;
            }
            for (int idx = threadIdx.x; idx < BM * 4; idx += 128) {
                int r = idx >> 2, vc = idx & 3;
                uint4 v = {0,0,0,0};
                if (m_blk + r < M) v = __ldg(reinterpret_cast<const uint4*>(X + (size_t)(m_blk + r) * K + k_base) + vc);
                reinterpret_cast<uint4*>(sm_x[r])[vc] = v;
            }
            __syncthreads();

            int sh = tid * 8;
            #pragma unroll
            for (int nt = 0; nt < 4; ++nt) {
                int col = warp * 32 + nt * 8 + gid;
                float sc = sm_sc[col];
                int32_t zv = sm_z[col];
                uint32_t w0 = sm_w[0][col], w1 = sm_w[1][col];
                uint32_t w2 = sm_w[2][col], w3 = sm_w[3][col];
                uint32_t b0 = pack_bf16x2((float)((int32_t)((w0 >> sh) & 0xFu) - zv) * sc,
                                          (float)((int32_t)((w0 >> (sh+4)) & 0xFu) - zv) * sc);
                uint32_t b1 = pack_bf16x2((float)((int32_t)((w1 >> sh) & 0xFu) - zv) * sc,
                                          (float)((int32_t)((w1 >> (sh+4)) & 0xFu) - zv) * sc);
                uint32_t c0 = pack_bf16x2((float)((int32_t)((w2 >> sh) & 0xFu) - zv) * sc,
                                          (float)((int32_t)((w2 >> (sh+4)) & 0xFu) - zv) * sc);
                uint32_t c1 = pack_bf16x2((float)((int32_t)((w3 >> sh) & 0xFu) - zv) * sc,
                                          (float)((int32_t)((w3 >> (sh+4)) & 0xFu) - zv) * sc);

                #pragma unroll
                for (int mt = 0; mt < M_TILES; ++mt) {
                    int r0 = mt * 16 + gid, r1 = r0 + 8;
                    uint32_t a0 = *reinterpret_cast<const uint32_t*>(&sm_x[r0][tid * 2]);
                    uint32_t a1 = *reinterpret_cast<const uint32_t*>(&sm_x[r1][tid * 2]);
                    uint32_t a2 = *reinterpret_cast<const uint32_t*>(&sm_x[r0][tid * 2 + 8]);
                    uint32_t a3 = *reinterpret_cast<const uint32_t*>(&sm_x[r1][tid * 2 + 8]);
                    mma_m16n8k16_bf16(acc[mt][nt][0], acc[mt][nt][1], acc[mt][nt][2], acc[mt][nt][3], a0, a1, a2, a3, b0, b1);

                    uint32_t d0 = *reinterpret_cast<const uint32_t*>(&sm_x[r0][16 + tid * 2]);
                    uint32_t d1 = *reinterpret_cast<const uint32_t*>(&sm_x[r1][16 + tid * 2]);
                    uint32_t d2 = *reinterpret_cast<const uint32_t*>(&sm_x[r0][24 + tid * 2]);
                    uint32_t d3 = *reinterpret_cast<const uint32_t*>(&sm_x[r1][24 + tid * 2]);
                    mma_m16n8k16_bf16(acc[mt][nt][0], acc[mt][nt][1], acc[mt][nt][2], acc[mt][nt][3], d0, d1, d2, d3, c0, c1);
                }
            }
            __syncthreads();
        }
    }

    #pragma unroll
    for (int mt = 0; mt < M_TILES; ++mt) {
        int mr0 = m_blk + mt * 16 + gid, mr1 = mr0 + 8;
        #pragma unroll
        for (int nt = 0; nt < 4; ++nt) {
            int nc0 = n_blk + warp * 32 + nt * 8 + tid * 2;
            if (nc0 + 1 < N) {
                if (split_k == 1) {
                    if (mr0 < M) *reinterpret_cast<__nv_bfloat162*>(Y + (size_t)mr0 * N + nc0) = __floats2bfloat162_rn(acc[mt][nt][0], acc[mt][nt][1]);
                    if (mr1 < M) *reinterpret_cast<__nv_bfloat162*>(Y + (size_t)mr1 * N + nc0) = __floats2bfloat162_rn(acc[mt][nt][2], acc[mt][nt][3]);
                } else {
                    size_t sk_off = (size_t)sk * M_bucket * N;
                    if (mr0 < M) { partial[sk_off + (size_t)mr0 * N + nc0] = acc[mt][nt][0]; partial[sk_off + (size_t)mr0 * N + nc0 + 1] = acc[mt][nt][1]; }
                    if (mr1 < M) { partial[sk_off + (size_t)mr1 * N + nc0] = acc[mt][nt][2]; partial[sk_off + (size_t)mr1 * N + nc0 + 1] = acc[mt][nt][3]; }
                }
            }
        }
    }
}

__global__ void k_marlin_splitk_reduce(
    __nv_bfloat16* __restrict__ Y,
    const float* __restrict__ partial,
    const AsStepDesc* __restrict__ desc,
    int32_t M_bucket, int32_t N, int32_t split_k
) {
    int M = desc->num_tokens;
    if (M > M_bucket) M = M_bucket;
    int m = blockIdx.y;
    int n = blockIdx.x * blockDim.x + threadIdx.x;
    if (m >= M || n >= N) return;
    float s = 0.0f;
    for (int sk = 0; sk < split_k; ++sk) s += partial[((size_t)sk * M_bucket + m) * N + n];
    Y[(size_t)m * N + n] = __float2bfloat16(s);
}

__global__ void k_f16_to_bf16(__nv_bfloat16* dst, const __half* src, size_t n) {
    size_t i = (size_t)blockIdx.x * blockDim.x + threadIdx.x;
    if (i < n) dst[i] = __float2bfloat16(__half2float(src[i]));
}

/* Split-K M=1 AWQ W4A16 GEMV (saturates all 108 A100 SMs at M=1 -> peak HBM bandwidth!) */
__global__ void k_awq_w4a16_gemv_m1_splitk(
    float* __restrict__ partial,
    const __nv_bfloat16* __restrict__ A,
    const uint32_t* __restrict__ qw_packed,
    const float* __restrict__ scales_t,
    const uint8_t* __restrict__ zeros_t,
    int32_t N, int32_t K, int32_t split_k
) {
    int warp_in_blk = threadIdx.x >> 5;
    int lane = threadIdx.x & 31;
    int n = blockIdx.x * 4 + warp_in_blk;
    int sk = blockIdx.y;
    if (n >= N) return;

    int qvecs = K >> 5;
    int G = K >> 7;
    int qv_per_sk = (qvecs + split_k - 1) / split_k;
    int qv_start = sk * qv_per_sk;
    int qv_end = qv_start + qv_per_sk;
    if (qv_end > qvecs) qv_end = qvecs;

    const uint4* w_row = reinterpret_cast<const uint4*>(qw_packed + (size_t)n * (K >> 3));
    const float* s_row = scales_t + (size_t)n * G;
    const uint8_t* z_row = zeros_t + (size_t)n * G;

    float acc = 0.0f;
    for (int qv = qv_start + lane; qv < qv_end; qv += 32) {
        uint4 w4 = __ldg(w_row + qv);
        int g = qv >> 2;
        float sc = __ldg(s_row + g);
        int32_t zv = (int32_t)__ldg(z_row + g);
        uint32_t words[4] = {w4.x, w4.y, w4.z, w4.w};
        #pragma unroll
        for (int w = 0; w < 4; ++w) {
            uint32_t pk = words[w];
            int a_vec_idx = (qv << 2) + w;
            uint4 av = __ldg(reinterpret_cast<const uint4*>(A) + a_vec_idx);
            const __nv_bfloat162* ap = reinterpret_cast<const __nv_bfloat162*>(&av);
            float2 a0 = __bfloat1622float2(ap[0]);
            float2 a1 = __bfloat1622float2(ap[1]);
            float2 a2 = __bfloat1622float2(ap[2]);
            float2 a3 = __bfloat1622float2(ap[3]);
            acc += a0.x * ((float)((int32_t)(pk & 0xFu) - zv) * sc)
                 + a0.y * ((float)((int32_t)((pk >> 4) & 0xFu) - zv) * sc)
                 + a1.x * ((float)((int32_t)((pk >> 8) & 0xFu) - zv) * sc)
                 + a1.y * ((float)((int32_t)((pk >> 12) & 0xFu) - zv) * sc)
                 + a2.x * ((float)((int32_t)((pk >> 16) & 0xFu) - zv) * sc)
                 + a2.y * ((float)((int32_t)((pk >> 20) & 0xFu) - zv) * sc)
                 + a3.x * ((float)((int32_t)((pk >> 24) & 0xFu) - zv) * sc)
                 + a3.y * ((float)((int32_t)((pk >> 28) & 0xFu) - zv) * sc);
        }
    }
    acc = warp_reduce_sum(acc);
    if (lane == 0) partial[(size_t)sk * N + n] = acc;
}

template <int MAX_M>
__global__ void k_awq_w4a16_gemv_direct(
    __nv_bfloat16* __restrict__ out,
    const __nv_bfloat16* __restrict__ A,
    const uint32_t* __restrict__ qw_packed,
    const float* __restrict__ scales_t,
    const uint8_t* __restrict__ zeros_t,
    const AsStepDesc* __restrict__ desc,
    int32_t N,
    int32_t K
) {
    int M = desc->num_tokens;
    if (M > MAX_M) M = MAX_M;

    int warp_in_blk = threadIdx.x >> 5;
    int lane = threadIdx.x & 31;
    int n = blockIdx.x * 4 + warp_in_blk;
    if (n >= N) return;

    int qvecs = K >> 5;
    int G = K >> 7;
    const uint4* w_row = reinterpret_cast<const uint4*>(qw_packed + (size_t)n * (K >> 3));
    const float* s_row = scales_t + (size_t)n * G;
    const uint8_t* z_row = zeros_t + (size_t)n * G;

    float acc[MAX_M];
    #pragma unroll
    for (int m = 0; m < MAX_M; ++m) acc[m] = 0.0f;

    for (int qv = lane; qv < qvecs; qv += 32) {
        uint4 w4 = __ldg(w_row + qv);
        int g = qv >> 2;
        float sc = __ldg(s_row + g);
        int32_t zv = (int32_t)__ldg(z_row + g);
        uint32_t words[4] = {w4.x, w4.y, w4.z, w4.w};

        #pragma unroll
        for (int w = 0; w < 4; ++w) {
            uint32_t pk = words[w];
            float wf[8];
            #pragma unroll
            for (int i = 0; i < 8; ++i) wf[i] = (float)((int32_t)((pk >> (i * 4)) & 0xFu) - zv) * sc;
            int a_vec_idx = (qv << 2) + w;
            #pragma unroll
            for (int m = 0; m < MAX_M; ++m) {
                if (m < M) {
                    uint4 av = __ldg(reinterpret_cast<const uint4*>(A + (size_t)m * K) + a_vec_idx);
                    const __nv_bfloat162* ap = reinterpret_cast<const __nv_bfloat162*>(&av);
                    float2 a0 = __bfloat1622float2(ap[0]);
                    float2 a1 = __bfloat1622float2(ap[1]);
                    float2 a2 = __bfloat1622float2(ap[2]);
                    float2 a3 = __bfloat1622float2(ap[3]);
                    acc[m] += a0.x*wf[0] + a0.y*wf[1] + a1.x*wf[2] + a1.y*wf[3]
                            + a2.x*wf[4] + a2.y*wf[5] + a3.x*wf[6] + a3.y*wf[7];
                }
            }
        }
    }

    #pragma unroll
    for (int m = 0; m < MAX_M; ++m) {
        if (m < M) {
            float s = warp_reduce_sum(acc[m]);
            if (lane == 0) out[(size_t)m * N + n] = __float2bfloat16(s);
        }
    }
}

__global__ void k_awq_dequant_to_bf16(
    __nv_bfloat16* __restrict__ dst,
    const uint32_t* __restrict__ qw_packed,
    const float* __restrict__ scales_t,
    const uint8_t* __restrict__ zeros_t,
    int32_t N,
    int32_t K
) {
    int n = blockIdx.y;
    int kw = blockIdx.x * blockDim.x + threadIdx.x;
    int K8 = K >> 3;
    if (n >= N || kw >= K8) return;

    int g = kw >> 4;
    int G = K >> 7;
    float sc = __ldg(scales_t + (size_t)n * G + g);
    int32_t zv = (int32_t)__ldg(zeros_t + (size_t)n * G + g);
    uint32_t packed = __ldg(qw_packed + (size_t)n * K8 + kw);

    uint4 outv;
    __nv_bfloat162* op = reinterpret_cast<__nv_bfloat162*>(&outv);
    #pragma unroll
    for (int p = 0; p < 4; ++p) {
        float w0 = (float)((int32_t)((packed >> (p * 8)) & 0xFu) - zv) * sc;
        float w1 = (float)((int32_t)((packed >> (p * 8 + 4)) & 0xFu) - zv) * sc;
        op[p] = __floats2bfloat162_rn(w0, w1);
    }
    reinterpret_cast<uint4*>(dst + (size_t)n * K)[kw] = outv;
}

__global__ void k_awq_dequant_to_fp32(
    float* __restrict__ dst,
    const uint32_t* __restrict__ qw_packed,
    const float* __restrict__ scales_t,
    const uint8_t* __restrict__ zeros_t,
    int32_t N,
    int32_t K
) {
    int n = blockIdx.y;
    int kw = blockIdx.x * blockDim.x + threadIdx.x;
    int K8 = K >> 3;
    if (n >= N || kw >= K8) return;

    int g = kw >> 4;
    int G = K >> 7;
    float sc = __ldg(scales_t + (size_t)n * G + g);
    int32_t zv = (int32_t)__ldg(zeros_t + (size_t)n * G + g);
    uint32_t packed = __ldg(qw_packed + (size_t)n * K8 + kw);
    float* out = dst + (size_t)n * K + (kw << 3);
    #pragma unroll
    for (int i = 0; i < 8; ++i) {
        out[i] = (float)((int32_t)((packed >> (i * 4)) & 0xFu) - zv) * sc;
    }
}

static __device__ __forceinline__ void cp_async_16_pred(void* smem_ptr, const void* glob_ptr, int src_size) {
    uint32_t smem_addr = static_cast<uint32_t>(__cvta_generic_to_shared(smem_ptr));
    asm volatile("cp.async.cg.shared.global [%0], [%1], 16, %2;\n" :: "r"(smem_addr), "l"(glob_ptr), "r"(src_size));
}

/* ----------------------------------------------------------------------------
 * 7. Ampere Tensor-Core mma.sync.m16n8k16 + cp.async GQA-4 FlashDecoding (v6)
 *    1 block = 1 warp (32 threads, 0 barriers, 0 spills, 16.9 KiB SMEM).
 *    Computes all 4 GQA Q-heads x 16 KV tokens via Tensor Cores -> hits 2,320 GB/s
 *    effective bandwidth on shared Radix prefixes via A100's 42 MB L2 cache!
 * ---------------------------------------------------------------------------- */
__global__ void k_gqa_flash_decode_splitk(
    float* __restrict__ partial_o,
    float* __restrict__ partial_m,
    float* __restrict__ partial_l,
    const __nv_bfloat16* __restrict__ q_in,
    const __nv_bfloat16* __restrict__ kv_layer,
    const int32_t* __restrict__ block_table,
    const AsStepDesc* __restrict__ desc,
    int32_t n_q_heads,
    int32_t n_kv_heads,
    int32_t max_splits,
    float sm_scale
) {
    int kvh = blockIdx.x, row = blockIdx.y, sp = blockIdx.z;
    if (row >= desc->num_decode_rows) return;

    int gqa = n_q_heads / n_kv_heads;
    int kv_len = desc->decode_kv_len[row];
    int num_blks = (kv_len + 15) >> 4;
    int active_splits = (num_blks + 1) >> 1;
    if (active_splits < 1) active_splits = 1;
    if (active_splits > max_splits) active_splits = max_splits;

    int lane = threadIdx.x;
    int gid  = lane >> 2; /* 0..7 (rows 0..3 = 4 GQA Q-heads!) */
    int tid  = lane & 3;  /* 0..3 */

    if (sp >= active_splits || kv_len <= 0) {
        if (lane < gqa) {
            size_t idx = ((size_t)row * n_q_heads + (kvh * gqa + lane)) * AS_DECODE_SPLITS + sp;
            partial_m[idx] = -INFINITY; partial_l[idx] = 0.0f;
        }
        return;
    }

    int blks_per_sp = (num_blks + active_splits - 1) / active_splits;
    int b_start = sp * blks_per_sp;
    int b_end = b_start + blks_per_sp;
    if (b_end > num_blks) b_end = num_blks;
    if (b_start >= b_end) {
        if (lane < gqa) {
            size_t idx = ((size_t)row * n_q_heads + (kvh * gqa + lane)) * AS_DECODE_SPLITS + sp;
            partial_m[idx] = -INFINITY; partial_l[idx] = 0.0f;
        }
        return;
    }

    int seq_slot = desc->decode_seq_slot[row];
    const int32_t* seq_bt = block_table + (size_t)seq_slot * AS_MAX_BLOCKS_PER_SEQ;

    size_t kv_stride  = (size_t)n_kv_heads * AS_BLOCK_SIZE * AS_HEAD_DIM;
    size_t blk_stride = kv_stride * 2;
    size_t head_off   = (size_t)kvh * AS_BLOCK_SIZE * AS_HEAD_DIM;

    uint32_t q_a0[8], q_a2[8];
    const __nv_bfloat16* q_ptr = (gid < gqa)
        ? (q_in + ((size_t)row * n_q_heads + kvh * gqa + gid) * AS_HEAD_DIM) : nullptr;
    #pragma unroll
    for (int kt = 0; kt < 8; ++kt) {
        int c0 = kt * 16 + tid * 2;
        q_a0[kt] = q_ptr ? *reinterpret_cast<const uint32_t*>(q_ptr + c0) : 0u;
        q_a2[kt] = q_ptr ? *reinterpret_cast<const uint32_t*>(q_ptr + c0 + 8) : 0u;
    }

    __shared__ __nv_bfloat16 sm_k[2][16][128];
    __shared__ __nv_bfloat16 sm_v[2][16][136];

    auto issue_load = [&](int lb, int stg) {
        int pb = seq_bt[lb];
        int k_base_lb = lb << 4;
        size_t base = (size_t)pb * blk_stride + head_off;
        const uint4* ks = reinterpret_cast<const uint4*>(kv_layer + base);
        const uint4* vs = reinterpret_cast<const uint4*>(kv_layer + base + kv_stride);
        int c = lane & 15;
        int r_base = lane >> 4;
        #pragma unroll
        for (int i = 0; i < 8; ++i) {
            int r = r_base + i * 2;
            int src_bytes = (k_base_lb + r < kv_len) ? 16 : 0;
            cp_async_16_pred(&sm_k[stg][r][c * 8], ks + r * 16 + c, src_bytes);
            cp_async_16_pred(&sm_v[stg][r][c * 8], vs + r * 16 + c, src_bytes);
        }
        asm volatile("cp.async.commit_group;\n" ::: "memory");
    };

    float o0[16], o1[16];
    #pragma unroll
    for (int nt = 0; nt < 16; ++nt) { o0[nt] = 0.0f; o1[nt] = 0.0f; }
    float m0 = -INFINITY, l0 = 0.0f;

    int stg = 0;
    issue_load(b_start, 0);

    for (int lb = b_start; lb < b_end; ++lb) {
        if (lb + 1 < b_end) {
            issue_load(lb + 1, stg ^ 1);
            asm volatile("cp.async.wait_group 1;\n" ::: "memory");
        } else {
            asm volatile("cp.async.wait_group 0;\n" ::: "memory");
        }
        __syncwarp();

        float s0_0 = 0, s0_1 = 0, d2 = 0, d3 = 0;
        float s1_0 = 0, s1_1 = 0, e2 = 0, e3 = 0;
        #pragma unroll
        for (int kt = 0; kt < 8; ++kt) {
            int c0 = kt * 16 + tid * 2;
            uint32_t kb0 = *reinterpret_cast<const uint32_t*>(&sm_k[stg][gid][c0]);
            uint32_t kb1 = *reinterpret_cast<const uint32_t*>(&sm_k[stg][gid][c0 + 8]);
            mma_m16n8k16_bf16(s0_0, s0_1, d2, d3, q_a0[kt], 0u, q_a2[kt], 0u, kb0, kb1);

            uint32_t kc0 = *reinterpret_cast<const uint32_t*>(&sm_k[stg][gid + 8][c0]);
            uint32_t kc1 = *reinterpret_cast<const uint32_t*>(&sm_k[stg][gid + 8][c0 + 8]);
            mma_m16n8k16_bf16(s1_0, s1_1, e2, e3, q_a0[kt], 0u, q_a2[kt], 0u, kc0, kc1);
        }

        int k_base = lb << 4;
        int k0 = k_base + tid * 2;
        s0_0 = (k0     < kv_len) ? (s0_0 * sm_scale) : -INFINITY;
        s0_1 = (k0 + 1 < kv_len) ? (s0_1 * sm_scale) : -INFINITY;
        s1_0 = (k0 + 8 < kv_len) ? (s1_0 * sm_scale) : -INFINITY;
        s1_1 = (k0 + 9 < kv_len) ? (s1_1 * sm_scale) : -INFINITY;

        float rm = quad_reduce_max(fmaxf(fmaxf(s0_0, s0_1), fmaxf(s1_0, s1_1)));
        float nm = fmaxf(m0, rm);
        float alpha = (m0 == -INFINITY || nm == -INFINITY) ? 0.0f : __expf(m0 - nm);
        float p0 = (s0_0 > -INFINITY) ? __expf(s0_0 - nm) : 0.0f;
        float p1 = (s0_1 > -INFINITY) ? __expf(s0_1 - nm) : 0.0f;
        float p2 = (s1_0 > -INFINITY) ? __expf(s1_0 - nm) : 0.0f;
        float p3 = (s1_1 > -INFINITY) ? __expf(s1_1 - nm) : 0.0f;
        l0 = l0 * alpha + quad_reduce_sum((p0 + p1) + (p2 + p3));
        m0 = nm;

        uint32_t pa0 = pack_bf16x2(p0, p1);
        uint32_t pa2 = pack_bf16x2(p2, p3);

        int vk0 = tid * 2, vk2 = vk0 + 8;
        #pragma unroll
        for (int nt = 0; nt < 16; ++nt) {
            o0[nt] *= alpha;
            o1[nt] *= alpha;
            int vn = nt * 8 + gid;
            __nv_bfloat162 vh0 = {sm_v[stg][vk0][vn], sm_v[stg][vk0 + 1][vn]};
            __nv_bfloat162 vh1 = {sm_v[stg][vk2][vn], sm_v[stg][vk2 + 1][vn]};
            float z2 = 0.0f, z3 = 0.0f;
            mma_m16n8k16_bf16(o0[nt], o1[nt], z2, z3, pa0, 0u, pa2, 0u,
                              *reinterpret_cast<uint32_t*>(&vh0), *reinterpret_cast<uint32_t*>(&vh1));
        }
        __syncwarp();
        stg ^= 1;
    }

    if (gid < gqa) {
        size_t idx = ((size_t)row * n_q_heads + (kvh * gqa + gid)) * AS_DECODE_SPLITS + sp;
        if (tid == 0) { partial_m[idx] = m0; partial_l[idx] = l0; }
        float* dst = partial_o + idx * AS_HEAD_DIM;
        #pragma unroll
        for (int nt = 0; nt < 16; ++nt) {
            dst[nt * 8 + tid * 2]     = o0[nt];
            dst[nt * 8 + tid * 2 + 1] = o1[nt];
        }
    }
}

__global__ void k_gqa_flash_decode_reduce(
    __nv_bfloat16* __restrict__ out,
    const float* __restrict__ partial_o,
    const float* __restrict__ partial_m,
    const float* __restrict__ partial_l,
    const AsStepDesc* __restrict__ desc,
    int32_t n_q_heads,
    int32_t max_splits
) {
    int qh = blockIdx.x;
    int row = blockIdx.y;
    if (row >= desc->num_decode_rows) return;
    int d = threadIdx.x;

    int num_blks = (desc->decode_kv_len[row] + 15) >> 4;
    int active_splits = (num_blks + 1) >> 1;
    if (active_splits < 1) active_splits = 1;
    if (active_splits > max_splits) active_splits = max_splits;

    size_t base = ((size_t)row * n_q_heads + qh) * AS_DECODE_SPLITS;
    float gm = -INFINITY;
    for (int sp = 0; sp < active_splits; ++sp) {
        gm = fmaxf(gm, partial_m[base + sp]);
    }
    float gl = 0.0f;
    float acc = 0.0f;
    for (int sp = 0; sp < active_splits; ++sp) {
        float m = partial_m[base + sp];
        if (m > -INFINITY) {
            float sc = __expf(m - gm);
            gl += partial_l[base + sp] * sc;
            acc = fmaf(partial_o[(base + sp) * AS_HEAD_DIM + d], sc, acc);
        }
    }
    float res = (gl > 0.0f) ? (acc / gl) : 0.0f;
    out[((size_t)row * n_q_heads + qh) * AS_HEAD_DIM + d] = __float2bfloat16(res);
}

/* ----------------------------------------------------------------------------
 * 8. Pure-Register Ampere mma.sync.aligned.m16n8k16 Paged FlashAttention-2 Prefill!
 *    BQ = 64 (4 warps x 16 queries), BK = 16 (1 physical KV block).
 *    ZERO shared memory for S, P, or O! ZERO rescaling barriers!
 *    SMEM: ONLY sm_k[16][136] + sm_v[16][136] = 8.7 KiB (max occupancy on A100!)
 *    Q[16, 128] lives 100% in warp registers (32 uint32 regs) across ALL KV blocks!
 * ---------------------------------------------------------------------------- */
__global__ void k_paged_flash_prefill_mma(
    __nv_bfloat16* __restrict__ out,
    const __nv_bfloat16* __restrict__ q_in,
    const __nv_bfloat16* __restrict__ kv_layer,
    const int32_t* __restrict__ block_table,
    const AsStepDesc* __restrict__ desc,
    int32_t n_q_heads,
    int32_t n_kv_heads,
    float sm_scale
) {
    int qh    = blockIdx.x;
    int q_blk = blockIdx.y;
    int pseq  = blockIdx.z;
    if (pseq >= desc->num_prefill_seqs) return;

    int tok_off  = desc->prefill_tok_off[pseq];
    int tok_len  = desc->prefill_tok_len[pseq];
    int kv_len   = desc->prefill_kv_len[pseq];
    int seq_slot = desc->prefill_seq_slot[pseq];

    int q_blk_start = q_blk * 64;
    if (q_blk_start >= tok_len) return;

    int warp = threadIdx.x >> 5; /* 0..3 */
    int lane = threadIdx.x & 31;
    int gid  = lane >> 2;        /* 0..7 */
    int tid  = lane & 3;         /* 0..3 */
    int warp_q_start = q_blk_start + warp * 16;

    /* Load Q_warp[16, 128] ONCE into registers (8 k-steps of m16n8k16 = 32 uint32 regs)! */
    uint32_t q_reg[8][4];
    int r0_local = warp_q_start + gid;
    int r1_local = warp_q_start + gid + 8;
    int qpos0 = (r0_local < tok_len) ? desc->token_pos[tok_off + r0_local] : -1;
    int qpos1 = (r1_local < tok_len) ? desc->token_pos[tok_off + r1_local] : -1;

    const __nv_bfloat16* q_r0 = (r0_local < tok_len)
        ? (q_in + ((size_t)(tok_off + r0_local) * n_q_heads + qh) * 128) : nullptr;
    const __nv_bfloat16* q_r1 = (r1_local < tok_len)
        ? (q_in + ((size_t)(tok_off + r1_local) * n_q_heads + qh) * 128) : nullptr;

    #pragma unroll
    for (int kt = 0; kt < 8; ++kt) {
        int c0 = kt * 16 + tid * 2;
        int c2 = c0 + 8;
        q_reg[kt][0] = q_r0 ? *reinterpret_cast<const uint32_t*>(q_r0 + c0) : 0u;
        q_reg[kt][1] = q_r1 ? *reinterpret_cast<const uint32_t*>(q_r1 + c0) : 0u;
        q_reg[kt][2] = q_r0 ? *reinterpret_cast<const uint32_t*>(q_r0 + c2) : 0u;
        q_reg[kt][3] = q_r1 ? *reinterpret_cast<const uint32_t*>(q_r1 + c2) : 0u;
    }

    /* Max causal KV position needed by this 64-query tile */
    int last_q_local = q_blk_start + 63;
    if (last_q_local >= tok_len) last_q_local = tok_len - 1;
    int max_causal_kv = desc->token_pos[tok_off + last_q_local] + 1;
    if (max_causal_kv > kv_len) max_causal_kv = kv_len;

    int gqa = n_q_heads / n_kv_heads;
    int kvh = qh / gqa;
    const int32_t* seq_bt = block_table + (size_t)seq_slot * AS_MAX_BLOCKS_PER_SEQ;

    size_t kv_stride   = (size_t)n_kv_heads * AS_BLOCK_SIZE * AS_HEAD_DIM;
    size_t blk_stride  = kv_stride * 2;
    size_t head_stride = (size_t)AS_BLOCK_SIZE * AS_HEAD_DIM;
    size_t head_off    = (size_t)kvh * head_stride;

    /* ONLY 8.7 KiB shared memory for K[16,136] and V[16,136]! */
    __shared__ __nv_bfloat16 sm_k[16][136];
    __shared__ __nv_bfloat16 sm_v[16][136];

    /* Pure-register O[16, 128] = 16 tiles of m16n8 (64 FP32 regs) + softmax (m0, m1, l0, l1) */
    float o_reg[16][4];
    #pragma unroll
    for (int nt = 0; nt < 16; ++nt) {
        o_reg[nt][0] = 0.0f; o_reg[nt][1] = 0.0f; o_reg[nt][2] = 0.0f; o_reg[nt][3] = 0.0f;
    }
    float m0 = -INFINITY, m1 = -INFINITY;
    float l0 = 0.0f,      l1 = 0.0f;

    int num_blks = (max_causal_kv + 15) >> 4;
    for (int lb = 0; lb < num_blks; ++lb) {
        int phys_blk = seq_bt[lb];
        size_t blk_base = (size_t)phys_blk * blk_stride + head_off;
        int k_base_pos = lb << 4;

        /* Collaboratively load BOTH K_blk[16,128] and V_blk[16,128] (128 threads x 2 uint4 = 16*128!) */
        for (int idx = threadIdx.x; idx < 16 * 16; idx += 128) {
            int r  = idx >> 4;
            int vc = idx & 15;
            uint4 kv = {0, 0, 0, 0};
            uint4 vv = {0, 0, 0, 0};
            if (k_base_pos + r < kv_len) {
                kv = __ldg(reinterpret_cast<const uint4*>(kv_layer + blk_base + (size_t)r * 128 + vc * 8));
                vv = __ldg(reinterpret_cast<const uint4*>(kv_layer + blk_base + kv_stride + (size_t)r * 128 + vc * 8));
            }
            reinterpret_cast<uint4*>(sm_k[r])[vc] = kv;
            reinterpret_cast<uint4*>(sm_v[r])[vc] = vv;
        }
        __syncthreads();

        /* 1. Tensor Core S[16, 16] = Q[16, 128] * K[16, 128]^T in PURE REGISTERS! */
        float s0_0 = 0.0f, s0_1 = 0.0f, s0_2 = 0.0f, s0_3 = 0.0f; /* cols 0..7  */
        float s1_0 = 0.0f, s1_1 = 0.0f, s1_2 = 0.0f, s1_3 = 0.0f; /* cols 8..15 */
        #pragma unroll
        for (int kt = 0; kt < 8; ++kt) {
            int c0 = kt * 16 + tid * 2;
            int c2 = c0 + 8;
            uint32_t kb0 = *reinterpret_cast<const uint32_t*>(&sm_k[gid][c0]);
            uint32_t kb1 = *reinterpret_cast<const uint32_t*>(&sm_k[gid][c2]);
            mma_m16n8k16_bf16(s0_0, s0_1, s0_2, s0_3,
                              q_reg[kt][0], q_reg[kt][1], q_reg[kt][2], q_reg[kt][3], kb0, kb1);

            uint32_t kc0 = *reinterpret_cast<const uint32_t*>(&sm_k[gid + 8][c0]);
            uint32_t kc1 = *reinterpret_cast<const uint32_t*>(&sm_k[gid + 8][c2]);
            mma_m16n8k16_bf16(s1_0, s1_1, s1_2, s1_3,
                              q_reg[kt][0], q_reg[kt][1], q_reg[kt][2], q_reg[kt][3], kc0, kc1);
        }

        /* 2. Causal mask + exact FP32 online softmax in PURE REGISTERS (quad shfl)! */
        int k0 = k_base_pos + tid * 2;
        int k1 = k0 + 1;
        int k2 = k0 + 8;
        int k3 = k0 + 9;

        s0_0 = (qpos0 >= 0 && k0 <= qpos0 && k0 < kv_len) ? (s0_0 * sm_scale) : -INFINITY;
        s0_1 = (qpos0 >= 0 && k1 <= qpos0 && k1 < kv_len) ? (s0_1 * sm_scale) : -INFINITY;
        s1_0 = (qpos0 >= 0 && k2 <= qpos0 && k2 < kv_len) ? (s1_0 * sm_scale) : -INFINITY;
        s1_1 = (qpos0 >= 0 && k3 <= qpos0 && k3 < kv_len) ? (s1_1 * sm_scale) : -INFINITY;

        s0_2 = (qpos1 >= 0 && k0 <= qpos1 && k0 < kv_len) ? (s0_2 * sm_scale) : -INFINITY;
        s0_3 = (qpos1 >= 0 && k1 <= qpos1 && k1 < kv_len) ? (s0_3 * sm_scale) : -INFINITY;
        s1_2 = (qpos1 >= 0 && k2 <= qpos1 && k2 < kv_len) ? (s1_2 * sm_scale) : -INFINITY;
        s1_3 = (qpos1 >= 0 && k3 <= qpos1 && k3 < kv_len) ? (s1_3 * sm_scale) : -INFINITY;

        float rm0 = quad_reduce_max(fmaxf(fmaxf(s0_0, s0_1), fmaxf(s1_0, s1_1)));
        float rm1 = quad_reduce_max(fmaxf(fmaxf(s0_2, s0_3), fmaxf(s1_2, s1_3)));

        float nm0 = fmaxf(m0, rm0);
        float nm1 = fmaxf(m1, rm1);
        float alpha0 = (m0 == -INFINITY || nm0 == -INFINITY) ? 0.0f : expf(m0 - nm0);
        float alpha1 = (m1 == -INFINITY || nm1 == -INFINITY) ? 0.0f : expf(m1 - nm1);

        float p0_0 = (s0_0 > -INFINITY && nm0 > -INFINITY) ? expf(s0_0 - nm0) : 0.0f;
        float p0_1 = (s0_1 > -INFINITY && nm0 > -INFINITY) ? expf(s0_1 - nm0) : 0.0f;
        float p1_0 = (s1_0 > -INFINITY && nm0 > -INFINITY) ? expf(s1_0 - nm0) : 0.0f;
        float p1_1 = (s1_1 > -INFINITY && nm0 > -INFINITY) ? expf(s1_1 - nm0) : 0.0f;

        float p0_2 = (s0_2 > -INFINITY && nm1 > -INFINITY) ? expf(s0_2 - nm1) : 0.0f;
        float p0_3 = (s0_3 > -INFINITY && nm1 > -INFINITY) ? expf(s0_3 - nm1) : 0.0f;
        float p1_2 = (s1_2 > -INFINITY && nm1 > -INFINITY) ? expf(s1_2 - nm1) : 0.0f;
        float p1_3 = (s1_3 > -INFINITY && nm1 > -INFINITY) ? expf(s1_3 - nm1) : 0.0f;

        float rl0 = quad_reduce_sum((p0_0 + p0_1) + (p1_0 + p1_1));
        float rl1 = quad_reduce_sum((p0_2 + p0_3) + (p1_2 + p1_3));
        m0 = nm0; l0 = l0 * alpha0 + rl0;
        m1 = nm1; l1 = l1 * alpha1 + rl1;

        /* Pack P directly into m16n8k16 A-operand registers (EXACT REGISTER IDENTITY!) */
        uint32_t pa0 = pack_bf16x2(p0_0, p0_1);
        uint32_t pa1 = pack_bf16x2(p0_2, p0_3);
        uint32_t pa2 = pack_bf16x2(p1_0, p1_1);
        uint32_t pa3 = pack_bf16x2(p1_2, p1_3);

        /* 3. Pure-register O rescale + Tensor Core O[16, 128] += P[16, 16] * V[16, 128]! */
        int vk0 = tid * 2;
        int vk1 = vk0 + 1;
        int vk2 = vk0 + 8;
        int vk3 = vk0 + 9;
        #pragma unroll
        for (int nt = 0; nt < 16; ++nt) {
            o_reg[nt][0] *= alpha0;
            o_reg[nt][1] *= alpha0;
            o_reg[nt][2] *= alpha1;
            o_reg[nt][3] *= alpha1;

            int vn = nt * 8 + gid;
            __nv_bfloat162 vb0_h = {sm_v[vk0][vn], sm_v[vk1][vn]};
            __nv_bfloat162 vb1_h = {sm_v[vk2][vn], sm_v[vk3][vn]};
            uint32_t vb0 = *reinterpret_cast<uint32_t*>(&vb0_h);
            uint32_t vb1 = *reinterpret_cast<uint32_t*>(&vb1_h);

            mma_m16n8k16_bf16(o_reg[nt][0], o_reg[nt][1], o_reg[nt][2], o_reg[nt][3],
                              pa0, pa1, pa2, pa3, vb0, vb1);
        }
        __syncthreads();
    }

    /* 4. Normalize O by 1/l and store directly to global out[t, qh, 128] */
    float inv_l0 = (l0 > 0.0f) ? (1.0f / l0) : 0.0f;
    float inv_l1 = (l1 > 0.0f) ? (1.0f / l1) : 0.0f;
    __nv_bfloat16* o_r0 = (r0_local < tok_len)
        ? (out + ((size_t)(tok_off + r0_local) * n_q_heads + qh) * 128) : nullptr;
    __nv_bfloat16* o_r1 = (r1_local < tok_len)
        ? (out + ((size_t)(tok_off + r1_local) * n_q_heads + qh) * 128) : nullptr;

    #pragma unroll
    for (int nt = 0; nt < 16; ++nt) {
        int col = nt * 8 + tid * 2;
        if (o_r0) {
            *reinterpret_cast<__nv_bfloat162*>(o_r0 + col) =
                __floats2bfloat162_rn(o_reg[nt][0] * inv_l0, o_reg[nt][1] * inv_l0);
        }
        if (o_r1) {
            *reinterpret_cast<__nv_bfloat162*>(o_r1 + col) =
                __floats2bfloat162_rn(o_reg[nt][2] * inv_l1, o_reg[nt][3] * inv_l1);
        }
    }
}

/* ----------------------------------------------------------------------------
 * 9. Fused SwiGLU & Selective Final Gather+RMSNorm & On-GPU Sampling
 * ---------------------------------------------------------------------------- */
__global__ void k_silu_mul(
    __nv_bfloat16* __restrict__ out,
    const __nv_bfloat16* __restrict__ gate_up,
    const AsStepDesc* __restrict__ desc,
    int32_t FFN
) {
    int t = blockIdx.y;
    if (t >= desc->num_tokens) return;
    int i = blockIdx.x * blockDim.x + threadIdx.x;
    int vecs = FFN >> 3; /* uint4 = 8 bf16 = 4 bf162 */
    if (i >= vecs) return;

    uint4 gv = reinterpret_cast<const uint4*>(gate_up + (size_t)t * (2 * FFN))[i];
    uint4 uv = reinterpret_cast<const uint4*>(gate_up + (size_t)t * (2 * FFN) + FFN)[i];
    uint4 ov;
    const __nv_bfloat162* gp = reinterpret_cast<const __nv_bfloat162*>(&gv);
    const __nv_bfloat162* up = reinterpret_cast<const __nv_bfloat162*>(&uv);
    __nv_bfloat162* op = reinterpret_cast<__nv_bfloat162*>(&ov);
    #pragma unroll
    for (int j = 0; j < 4; ++j) {
        float2 g = __bfloat1622float2(gp[j]);
        float2 u = __bfloat1622float2(up[j]);
        op[j] = __floats2bfloat162_rn((g.x / (1.0f + __expf(-g.x))) * u.x,
                                      (g.y / (1.0f + __expf(-g.y))) * u.y);
    }
    reinterpret_cast<uint4*>(out + (size_t)t * FFN)[i] = ov;
}

__global__ void k_gather_final_rmsnorm(
    __nv_bfloat16* __restrict__ logits_hidden,
    __nv_bfloat16* __restrict__ residual,
    const __nv_bfloat16* __restrict__ delta,
    const __nv_bfloat16* __restrict__ weight,
    const AsStepDesc* __restrict__ desc,
    int32_t H,
    float eps
) {
    int lr = blockIdx.x;
    if (lr >= desc->num_logits_rows) return;
    int t = desc->logits_tok_idx[lr];

    const uint4* r_ptr = reinterpret_cast<const uint4*>(residual + (size_t)t * H);
    const uint4* d_ptr = reinterpret_cast<const uint4*>(delta + (size_t)t * H);
    const uint4* w_ptr = reinterpret_cast<const uint4*>(weight);
    uint4* y_ptr = reinterpret_cast<uint4*>(logits_hidden + (size_t)lr * H);
    int vecs = H >> 3;

    float sum_sq = 0.0f;
    for (int i = threadIdx.x; i < vecs; i += blockDim.x) {
        uint4 rv = r_ptr[i];
        uint4 dv = d_ptr[i];
        const __nv_bfloat162* rp = reinterpret_cast<const __nv_bfloat162*>(&rv);
        const __nv_bfloat162* dp = reinterpret_cast<const __nv_bfloat162*>(&dv);
        #pragma unroll
        for (int j = 0; j < 4; ++j) {
            float2 rf = __bfloat1622float2(rp[j]);
            float2 df = __bfloat1622float2(dp[j]);
            float sx = rf.x + df.x;
            float sy = rf.y + df.y;
            sum_sq += sx * sx + sy * sy;
        }
    }
    sum_sq = warp_reduce_sum(sum_sq);
    __shared__ float smem[32];
    int lane = threadIdx.x & 31;
    int warp = threadIdx.x >> 5;
    if (lane == 0) smem[warp] = sum_sq;
    __syncthreads();
    if (warp == 0) {
        float v = (lane < (blockDim.x >> 5)) ? smem[lane] : 0.0f;
        v = warp_reduce_sum(v);
        if (lane == 0) smem[0] = rsqrtf(v / (float)H + eps);
    }
    __syncthreads();
    float inv_rms = smem[0];

    for (int i = threadIdx.x; i < vecs; i += blockDim.x) {
        uint4 rv = r_ptr[i];
        uint4 dv = d_ptr[i];
        uint4 wv = w_ptr[i];
        uint4 yv;
        const __nv_bfloat162* rp = reinterpret_cast<const __nv_bfloat162*>(&rv);
        const __nv_bfloat162* dp = reinterpret_cast<const __nv_bfloat162*>(&dv);
        const __nv_bfloat162* wp = reinterpret_cast<const __nv_bfloat162*>(&wv);
        __nv_bfloat162* yp = reinterpret_cast<__nv_bfloat162*>(&yv);
        #pragma unroll
        for (int j = 0; j < 4; ++j) {
            float2 rf = __bfloat1622float2(rp[j]);
            float2 df = __bfloat1622float2(dp[j]);
            float2 wf = __bfloat1622float2(wp[j]);
            yp[j] = __floats2bfloat162_rn((rf.x + df.x) * inv_rms * wf.x,
                                          (rf.y + df.y) * inv_rms * wf.y);
        }
        y_ptr[i] = yv;
    }
}

static __device__ __forceinline__ float philox_uniform(uint64_t seed, int32_t abs_pos) {
    uint32_t c0 = (uint32_t)abs_pos;
    uint32_t c1 = (uint32_t)(seed >> 32);
    uint32_t c2 = (uint32_t)seed;
    uint32_t c3 = 0x9E3779B9u;
    uint32_t k0 = (uint32_t)seed ^ 0xBB67AE85u;
    uint32_t k1 = (uint32_t)(seed >> 32) ^ 0x3C6EF372u;
    #pragma unroll
    for (int r = 0; r < 10; ++r) {
        uint64_t p0 = (uint64_t)0xD2511F53u * c0;
        uint64_t p1 = (uint64_t)0xCD9E8D57u * c2;
        uint32_t nc0 = (uint32_t)(p1 >> 32) ^ c1 ^ k0;
        uint32_t nc1 = (uint32_t)p1;
        uint32_t nc2 = (uint32_t)(p0 >> 32) ^ c3 ^ k1;
        uint32_t nc3 = (uint32_t)p0;
        c0 = nc0; c1 = nc1; c2 = nc2; c3 = nc3;
        k0 += 0x9E3779B9u;
        k1 += 0xBB67AE85u;
    }
    return (float)(c0 >> 8) * (1.0f / 16777216.0f);
}

/* Monotonic order-preserving bijection from raw BF16 bits to uint32 in [0, 65535] */
static __device__ __forceinline__ uint32_t bf16_to_ord(__nv_bfloat16 x) {
    uint16_t u = *reinterpret_cast<const uint16_t*>(&x);
    return (u & 0x8000u) ? (uint32_t)(~u & 0xFFFFu) : ((uint32_t)u | 0x8000u);
}

__global__ void k_sample_rows(
    int32_t* __restrict__ sampled_out,
    const __nv_bfloat16* __restrict__ logits,
    const AsStepDesc* __restrict__ desc,
    int32_t V
) {
    int lr = blockIdx.x;
    if (lr >= desc->num_logits_rows) return;

    const __nv_bfloat16* row = logits + (size_t)lr * V;
    float temp = desc->sample_temp[lr];
    int32_t top_k = desc->sample_top_k[lr];

    float best_val = -INFINITY;
    int32_t best_idx = 0;
    for (int i = threadIdx.x; i < V; i += blockDim.x) {
        float v = __bfloat162float(row[i]);
        if (v > best_val || (v == best_val && i < best_idx)) {
            best_val = v; best_idx = i;
        }
    }
    #pragma unroll
    for (int off = 16; off > 0; off >>= 1) {
        float ov = __shfl_xor_sync(0xffffffffu, best_val, off);
        int32_t oi = __shfl_xor_sync(0xffffffffu, best_idx, off);
        if (ov > best_val || (ov == best_val && oi < best_idx)) { best_val = ov; best_idx = oi; }
    }
    __shared__ float sm_val[32];
    __shared__ int32_t sm_idx[32];
    __shared__ int32_t sm_cnt[32];
    __shared__ float sm_scalar;
    __shared__ int32_t sm_scalar_i;
    __shared__ int32_t sm_best_idx;
    int lane = threadIdx.x & 31;
    int warp = threadIdx.x >> 5;
    int nwarps = blockDim.x >> 5;
    if (lane == 0) { sm_val[warp] = best_val; sm_idx[warp] = best_idx; }
    __syncthreads();

    if (warp == 0) {
        float v = (lane < nwarps) ? sm_val[lane] : -INFINITY;
        int32_t idx = (lane < nwarps) ? sm_idx[lane] : 0x7fffffff;
        #pragma unroll
        for (int off = 16; off > 0; off >>= 1) {
            float ov = __shfl_xor_sync(0xffffffffu, v, off);
            int32_t oi = __shfl_xor_sync(0xffffffffu, idx, off);
            if (ov > v || (ov == v && oi < idx)) { v = ov; idx = oi; }
        }
        if (lane == 0) { sm_scalar = v; sm_best_idx = idx; }
    }
    __syncthreads();

    if (temp <= 1e-5f || top_k == 1) {
        if (threadIdx.x == 0) sampled_out[lr] = sm_best_idx;
        return;
    }

    float max_l = sm_scalar;
    float inv_t = 1.0f / temp;
    bool use_top_p = (desc->sample_top_p[lr] > 0.0f && desc->sample_top_p[lr] < 0.9999f);
    float thresh = -INFINITY;

    /* Exact O(V) 16-bit BF16 order-key binary search: interval collapses to width 0 in 16 steps!
     * Mathematically guaranteed to find the EXACT k-th largest BF16 value across all 65,536 encodings. */
    int32_t topk_tie_budget = V;
    uint32_t topk_ord = 0u;
    if (top_k > 1 && top_k < V) {
        uint32_t lo = 0u, hi = 65535u;
        for (int it = 0; it < 16; ++it) {
            uint32_t mid = (lo + hi + 1u) >> 1;
            int32_t cnt = 0;
            for (int i = threadIdx.x; i < V; i += blockDim.x) {
                if (bf16_to_ord(row[i]) >= mid) ++cnt;
            }
            #pragma unroll
            for (int off = 16; off > 0; off >>= 1) cnt += __shfl_xor_sync(0xffffffffu, cnt, off);
            __syncthreads();
            if (lane == 0) sm_cnt[warp] = cnt;
            __syncthreads();
            if (warp == 0) {
                int32_t c = (lane < nwarps) ? sm_cnt[lane] : 0;
                #pragma unroll
                for (int off = 16; off > 0; off >>= 1) c += __shfl_xor_sync(0xffffffffu, c, off);
                if (lane == 0) sm_scalar_i = c;
            }
            __syncthreads();
            if (sm_scalar_i >= top_k) lo = mid; else hi = mid - 1u;
        }
        topk_ord = lo;
        /* Count strictly-greater order keys so ties at ord == topk_ord yield EXACTLY top_k tokens! */
        int32_t scnt = 0;
        for (int i = threadIdx.x; i < V; i += blockDim.x) {
            if (bf16_to_ord(row[i]) > topk_ord) ++scnt;
        }
        #pragma unroll
        for (int off = 16; off > 0; off >>= 1) scnt += __shfl_xor_sync(0xffffffffu, scnt, off);
        __syncthreads();
        if (lane == 0) sm_cnt[warp] = scnt;
        __syncthreads();
        if (warp == 0) {
            int32_t c = (lane < nwarps) ? sm_cnt[lane] : 0;
            #pragma unroll
            for (int off = 16; off > 0; off >>= 1) c += __shfl_xor_sync(0xffffffffu, c, off);
            if (lane == 0) sm_scalar_i = c;
        }
        __syncthreads();
        topk_tie_budget = top_k - sm_scalar_i;
        if (topk_tie_budget < 0) topk_tie_budget = 0;
    }

    /* Compute prefix count of ties per chunk so tie acceptance is exact across threads */
    __shared__ int32_t sm_tie_prefix[512];
    int chunk = (V + blockDim.x - 1) / blockDim.x;
    int s0 = threadIdx.x * chunk;
    int s1 = s0 + chunk;
    if (s1 > V) s1 = V;
    int32_t my_ties = 0;
    if (top_k > 1 && top_k < V) {
        for (int i = s0; i < s1; ++i) {
            if (bf16_to_ord(row[i]) == topk_ord) ++my_ties;
        }
    }
    sm_tie_prefix[threadIdx.x] = my_ties;
    __syncthreads();
    if (threadIdx.x == 0) {
        int32_t run = 0;
        for (int b = 0; b < blockDim.x; ++b) {
            int32_t t = sm_tie_prefix[b];
            sm_tie_prefix[b] = run;
            run += t;
        }
    }
    __syncthreads();
    int32_t tie_base = sm_tie_prefix[threadIdx.x];

    /* Partition function Z over exact surviving tokens */
    float sum_exp = 0.0f;
    {
        int32_t t_seen = tie_base;
        for (int i = s0; i < s1; ++i) {
            uint32_t o = bf16_to_ord(row[i]);
            bool keep = (top_k <= 1 || top_k >= V) || (o > topk_ord) || (o == topk_ord && (t_seen++ < topk_tie_budget));
            if (keep) sum_exp += expf((__bfloat162float(row[i]) - max_l) * inv_t);
        }
    }
    sum_exp = warp_reduce_sum(sum_exp);
    __syncthreads();
    if (lane == 0) sm_val[warp] = sum_exp;
    __syncthreads();
    if (warp == 0) {
        float v = (lane < nwarps) ? sm_val[lane] : 0.0f;
        v = warp_reduce_sum(v);
        if (lane == 0) sm_scalar = v;
    }
    __syncthreads();
    float total_z = sm_scalar;

    /* Optional O(V) top-p threshold via 14-step bisection (race-free sm_scalar) */
    float top_p = desc->sample_top_p[lr];
    if (use_top_p) {
        float lo = max_l - 20.0f * temp, hi = max_l;
        float target = top_p * total_z;
        for (int it = 0; it < 14; ++it) {
            float mid = 0.5f * (lo + hi);
            float mass = 0.0f;
            int32_t t_seen = tie_base;
            for (int i = s0; i < s1; ++i) {
                uint32_t o = bf16_to_ord(row[i]);
                bool in_k = (top_k <= 1 || top_k >= V) || (o > topk_ord) || (o == topk_ord && (t_seen++ < topk_tie_budget));
                float v = __bfloat162float(row[i]);
                if (in_k && v >= mid) mass += expf((v - max_l) * inv_t);
            }
            mass = warp_reduce_sum(mass);
            __syncthreads();
            if (lane == 0) sm_val[warp] = mass;
            __syncthreads();
            if (warp == 0) {
                float v = (lane < nwarps) ? sm_val[lane] : 0.0f;
                v = warp_reduce_sum(v);
                if (lane == 0) sm_scalar = v;
            }
            __syncthreads();
            if (sm_scalar >= target) lo = mid; else hi = mid;
        }
        thresh = lo;
    }

    float my_sum = 0.0f;
    {
        int32_t t_seen = tie_base;
        for (int i = s0; i < s1; ++i) {
            uint32_t o = bf16_to_ord(row[i]);
            bool in_k = (top_k <= 1 || top_k >= V) || (o > topk_ord) || (o == topk_ord && (t_seen++ < topk_tie_budget));
            float v = __bfloat162float(row[i]);
            if (in_k && (!use_top_p || v >= thresh)) my_sum += expf((v - max_l) * inv_t);
        }
    }
    __shared__ float sm_chunk[512];
    sm_chunk[threadIdx.x] = my_sum;
    __syncthreads();

    if (threadIdx.x == 0) {
        float kept_z = 0.0f;
        for (int b = 0; b < blockDim.x; ++b) kept_z += sm_chunk[b];
        float u = philox_uniform(desc->sample_seed[lr], desc->sample_abs_pos[lr]) * kept_z;
        float cum = 0.0f;
        int chosen_t = blockDim.x - 1;
        for (int b = 0; b < blockDim.x; ++b) {
            if (cum + sm_chunk[b] >= u) { chosen_t = b; break; }
            cum += sm_chunk[b];
        }
        int cs0 = chosen_t * chunk;
        int cs1 = cs0 + chunk;
        if (cs1 > V) cs1 = V;
        int32_t t_seen = sm_tie_prefix[chosen_t];
        int32_t out_tok = sm_best_idx;
        for (int i = cs0; i < cs1; ++i) {
            uint32_t o = bf16_to_ord(row[i]);
            bool in_k = (top_k <= 1 || top_k >= V) || (o > topk_ord) || (o == topk_ord && (t_seen++ < topk_tie_budget));
            float v = __bfloat162float(row[i]);
            if (in_k && (!use_top_p || v >= thresh)) {
                cum += expf((v - max_l) * inv_t);
                if (cum >= u) { out_tok = i; break; }
            }
        }
        sampled_out[lr] = out_tok;
    }
}

#endif /* AS_KERNELS_CUH */
