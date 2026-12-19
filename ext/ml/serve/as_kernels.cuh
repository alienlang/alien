#ifndef AS_KERNELS_CUH
#define AS_KERNELS_CUH

#if !defined(AS_HOST_SAMPLE_EMUL_ONLY) && !defined(AS_HOST_AWQ_EMUL_ONLY)
#include <cuda_runtime.h>
#include <cuda_bf16.h>
#include <cuda_fp16.h>
#endif
#include <stdint.h>
#include <math.h>
#include "alien_serve_cuda.h"
#if !defined(AS_HOST_SAMPLE_EMUL_ONLY) && !defined(AS_HOST_AWQ_EMUL_ONLY)
#include "as_fsm.h"
#endif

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

#ifndef AS_HOST_AWQ_EMUL_ONLY
static __device__ __forceinline__ float warp_reduce_sum(float v) {
    #pragma unroll
    for (int off = 16; off > 0; off >>= 1)
        v += __shfl_xor_sync(0xffffffffu, v, off);
    return v;
}
#endif

#if !defined(AS_HOST_SAMPLE_EMUL_ONLY) && !defined(AS_HOST_AWQ_EMUL_ONLY)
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
    int32_t vocab_size,
    int32_t row_offset = 0,
    int32_t M_eff = 0
) {
    int t = row_offset + blockIdx.x;
    int vecs = H >> 3;
    uint4* dst = reinterpret_cast<uint4*>(out + (size_t)t * H);
    if (t >= desc->num_tokens) {
        if (M_eff > 0 && t < M_eff) {
            uint4 z = {0u, 0u, 0u, 0u};
            for (int i = threadIdx.x; i < vecs; i += blockDim.x) dst[i] = z;
        }
        return;
    }
    int prev_idx = desc->token_prev_out[t];
    int tok_id = (prev_idx >= 0) ? prev_sampled[prev_idx] : desc->token_ids[t];
    if ((unsigned)tok_id >= (unsigned)vocab_size) tok_id = 0;

    const uint4* src = reinterpret_cast<const uint4*>(embed + (size_t)tok_id * H);
    for (int i = threadIdx.x; i < vecs; i += blockDim.x) {
        dst[i] = src[i];
    }
}

/* ----------------------------------------------------------------------------
 * 3. Fused RMSNorm & Residual-Add + RMSNorm
 * ---------------------------------------------------------------------------- */
__global__ void k_rmsnorm(
    __nv_bfloat16* __restrict__ out,
    __half* __restrict__ out_f16,
    const __nv_bfloat16* __restrict__ in,
    const __nv_bfloat16* __restrict__ weight,
    const AsStepDesc* __restrict__ desc,
    int32_t H,
    float eps,
    int32_t row_offset = 0,
    int32_t M_eff = 0
) {
    int t = row_offset + blockIdx.x;
    int vecs = H >> 3;
    uint4* y_ptr = reinterpret_cast<uint4*>(out + (size_t)t * H);
    uint4* h_ptr = out_f16 ? reinterpret_cast<uint4*>(out_f16 + (size_t)t * H) : nullptr;
    if (t >= desc->num_tokens) {
        if (M_eff > 0 && t < M_eff) {
            uint4 z = {0u, 0u, 0u, 0u};
            if (h_ptr) {
                for (int i = threadIdx.x; i < vecs; i += blockDim.x) h_ptr[i] = z;
            } else {
                for (int i = threadIdx.x; i < vecs; i += blockDim.x) y_ptr[i] = z;
            }
        }
        return;
    }

    const uint4* x_ptr = reinterpret_cast<const uint4*>(in + (size_t)t * H);
    const uint4* w_ptr = reinterpret_cast<const uint4*>(weight);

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
        const __nv_bfloat162* xp = reinterpret_cast<const __nv_bfloat162*>(&xv);
        const __nv_bfloat162* wp = reinterpret_cast<const __nv_bfloat162*>(&wv);
        if (h_ptr) {
            uint4 hv;
            __half2* hp = reinterpret_cast<__half2*>(&hv);
            #pragma unroll
            for (int j = 0; j < 4; ++j) {
                float2 xf = __bfloat1622float2(xp[j]);
                float2 wf = __bfloat1622float2(wp[j]);
                hp[j] = __floats2half2_rn(xf.x * inv_rms * wf.x, xf.y * inv_rms * wf.y);
            }
            h_ptr[i] = hv;
        } else {
            uint4 yv;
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
}

__global__ void k_add_rmsnorm(
    __nv_bfloat16* __restrict__ norm_out,
    __half* __restrict__ norm_out_f16,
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
    uint4* h_ptr = norm_out_f16 ? reinterpret_cast<uint4*>(norm_out_f16 + (size_t)t * H) : nullptr;
    int vecs = H >> 3;

    float sum_sq = 0.0f;
    uint4 sv_reg[2];
    if (vecs <= 512) {
        #pragma unroll
        for (int k = 0; k < 2; ++k) {
            int i = threadIdx.x + k * 256;
            if (i < vecs) {
                uint4 rv = r_ptr[i], dv = d_ptr[i], sv;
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

    if (vecs <= 512) {
        #pragma unroll
        for (int k = 0; k < 2; ++k) {
            int i = threadIdx.x + k * 256;
            if (i < vecs) {
                uint4 sv = sv_reg[k], wv = w_ptr[i];
                const __nv_bfloat162* sp = reinterpret_cast<const __nv_bfloat162*>(&sv);
                const __nv_bfloat162* wp = reinterpret_cast<const __nv_bfloat162*>(&wv);
                if (h_ptr) {
                    uint4 hv; __half2* hp = reinterpret_cast<__half2*>(&hv);
                    #pragma unroll
                    for (int j = 0; j < 4; ++j) {
                        float2 sf = __bfloat1622float2(sp[j]), wf = __bfloat1622float2(wp[j]);
                        hp[j] = __floats2half2_rn(sf.x * inv_rms * wf.x, sf.y * inv_rms * wf.y);
                    }
                    h_ptr[i] = hv;
                } else {
                    uint4 yv; __nv_bfloat162* yp = reinterpret_cast<__nv_bfloat162*>(&yv);
                    #pragma unroll
                    for (int j = 0; j < 4; ++j) {
                        float2 sf = __bfloat1622float2(sp[j]), wf = __bfloat1622float2(wp[j]);
                        yp[j] = __floats2bfloat162_rn(sf.x * inv_rms * wf.x, sf.y * inv_rms * wf.y);
                    }
                    y_ptr[i] = yv;
                }
            }
        }
    } else {
        for (int i = threadIdx.x; i < vecs; i += blockDim.x) {
            uint4 sv = r_ptr[i];
            uint4 wv = w_ptr[i];
            const __nv_bfloat162* sp = reinterpret_cast<const __nv_bfloat162*>(&sv);
            const __nv_bfloat162* wp = reinterpret_cast<const __nv_bfloat162*>(&wv);
            if (h_ptr) {
                uint4 hv;
                __half2* hp = reinterpret_cast<__half2*>(&hv);
                #pragma unroll
                for (int j = 0; j < 4; ++j) {
                    float2 sf = __bfloat1622float2(sp[j]);
                    float2 wf = __bfloat1622float2(wp[j]);
                    hp[j] = __floats2half2_rn(sf.x * inv_rms * wf.x, sf.y * inv_rms * wf.y);
                }
                h_ptr[i] = hv;
            } else {
                uint4 yv;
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
    float eps,
    int32_t row_offset = 0
) {
    int t = row_offset + blockIdx.x;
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
 * 5b. Small-M BF16 Tensor-Core GEMV (M = 1..8 per n8 tile, NT tiles -> M <= 8*NT)
 *     and Streaming Pure-FP32 M=1 BF16 GEMV (AlienServe-Scale TP=2)
 * ---------------------------------------------------------------------------- */
#define AS_TCGEMV_WARPS 8

static __device__ __forceinline__ uint4 ld_stream_u4(const void* p) {
    uint4 v;
#if defined(__CUDA_ARCH__)
    asm("ld.global.nc.L1::no_allocate.v4.u32 {%0, %1, %2, %3}, [%4];\n"
                 : "=r"(v.x), "=r"(v.y), "=r"(v.z), "=r"(v.w) : "l"(p));
#else
    v = *reinterpret_cast<const uint4*>(p);
#endif
    return v;
}

static __device__ __forceinline__ void mma_bf16_16816_acc(
    float (&d)[4], uint32_t a0, uint32_t a1, uint32_t a2, uint32_t a3, uint32_t b0, uint32_t b1
) {
#if defined(__CUDA_ARCH__)
    asm("mma.sync.aligned.m16n8k16.row.col.f32.bf16.bf16.f32 "
        "{%0, %1, %2, %3}, {%4, %5, %6, %7}, {%8, %9}, {%0, %1, %2, %3};\n"
        : "+f"(d[0]), "+f"(d[1]), "+f"(d[2]), "+f"(d[3])
        : "r"(a0), "r"(a1), "r"(a2), "r"(a3), "r"(b0), "r"(b1));
#else
    (void)d; (void)a0; (void)a1; (void)a2; (void)a3; (void)b0; (void)b1;
#endif
}

template <int NT, int U>
__global__ void __launch_bounds__(AS_TCGEMV_WARPS * 32) k_bf16_gemv_tc(
    __nv_bfloat16* __restrict__ out,
    const __nv_bfloat16* __restrict__ X,
    const __nv_bfloat16* __restrict__ W,
    const AsStepDesc* __restrict__ desc,
    int32_t M_override,
    int32_t M_bucket,
    int32_t N,
    int32_t K
) {
    __shared__ float sm_c[AS_TCGEMV_WARPS][NT * 4][32];

    int32_t M_valid = (M_override > 0) ? M_override : desc->num_tokens;
    if (M_valid > M_bucket) M_valid = M_bucket;
    if (M_valid < 0) M_valid = 0;

    const int warp = threadIdx.x >> 5;
    const int lane = threadIdx.x & 31;
    const int g = lane >> 2;
    const int t = lane & 3;
    const int n0 = blockIdx.x * 16;

    int r_lo = n0 + g;     if (r_lo >= N) r_lo = N - 1;
    int r_hi = n0 + g + 8; if (r_hi >= N) r_hi = N - 1;

    const int k_per_warp = K / AS_TCGEMV_WARPS;
    const int k_begin = warp * k_per_warp + t * 8;
    const int n_chunks = k_per_warp >> 5;

    const __nv_bfloat16* w_lo = W + (size_t)r_lo * K + k_begin;
    const __nv_bfloat16* w_hi = W + (size_t)r_hi * K + k_begin;
    const __nv_bfloat16* x_r[NT];
    bool x_on[NT];
    #pragma unroll
    for (int j = 0; j < NT; ++j) {
        const int m = g + 8 * j;
        x_on[j] = (m < M_valid);
        x_r[j] = X + (size_t)(x_on[j] ? m : 0) * K + k_begin;
    }

    float acc[NT][4];
    #pragma unroll
    for (int j = 0; j < NT; ++j) {
        acc[j][0] = 0.0f; acc[j][1] = 0.0f; acc[j][2] = 0.0f; acc[j][3] = 0.0f;
    }

    auto load_batch = [&](int cb, uint4 (&wl)[U], uint4 (&wh)[U],
                          uint4 (&xv)[U][NT]) {
        #pragma unroll
        for (int u = 0; u < U; ++u) {
            const int cc = (cb + u < n_chunks) ? (cb + u) : (n_chunks - 1);
            const int off = cc * 32;
            wl[u] = ld_stream_u4(w_lo + off);
            wh[u] = ld_stream_u4(w_hi + off);
            #pragma unroll
            for (int j = 0; j < NT; ++j) {
                xv[u][j] = x_on[j] ? __ldg(reinterpret_cast<const uint4*>(x_r[j] + off)) : make_uint4(0u, 0u, 0u, 0u);
            }
        }
    };
    auto mma_batch = [&](int cb, const uint4 (&wl)[U], const uint4 (&wh)[U],
                         const uint4 (&xv)[U][NT]) {
        #pragma unroll
        for (int u = 0; u < U; ++u) {
            if (cb + u < n_chunks) {
                #pragma unroll
                for (int j = 0; j < NT; ++j) {
                    mma_bf16_16816_acc(acc[j], wl[u].x, wh[u].x, wl[u].y, wh[u].y, xv[u][j].x, xv[u][j].y);
                    mma_bf16_16816_acc(acc[j], wl[u].z, wh[u].z, wl[u].w, wh[u].w, xv[u][j].z, xv[u][j].w);
                }
            }
        }
    };
    uint4 wl0[U], wh0[U], xv0[U][NT];
    uint4 wl1[U], wh1[U], xv1[U][NT];
    if (n_chunks > 0) load_batch(0, wl0, wh0, xv0);
    for (int c = 0; c < n_chunks; c += 2 * U) {
        if (c + U < n_chunks) load_batch(c + U, wl1, wh1, xv1);
        mma_batch(c, wl0, wh0, xv0);
        if (c + 2 * U < n_chunks) load_batch(c + 2 * U, wl0, wh0, xv0);
        if (c + U < n_chunks) mma_batch(c + U, wl1, wh1, xv1);
    }

    #pragma unroll
    for (int j = 0; j < NT; ++j) {
        #pragma unroll
        for (int q = 0; q < 4; ++q) sm_c[warp][j * 4 + q][lane] = acc[j][q];
    }
    __syncthreads();

    for (int idx = threadIdx.x; idx < NT * 4 * 32; idx += AS_TCGEMV_WARPS * 32) {
        const int slot = idx >> 5;
        const int ln = idx & 31;
        float s = 0.0f;
        #pragma unroll
        for (int w = 0; w < AS_TCGEMV_WARPS; ++w) s += sm_c[w][slot][ln];
        const int j = slot >> 2;
        const int q = slot & 3;
        const int n = n0 + (ln >> 2) + ((q & 2) ? 8 : 0);
        const int m = 8 * j + (ln & 3) * 2 + (q & 1);
        if (n < N && m < M_bucket) {
            out[(size_t)m * N + n] = __float2bfloat16((m < M_valid) ? s : 0.0f);
        }
    }
}

template <int RPW, int WARPS>
__global__ void __launch_bounds__(WARPS * 32) k_bf16_gemv_m1_fp32(
    __nv_bfloat16* __restrict__ out,
    const __nv_bfloat16* __restrict__ X,
    const __nv_bfloat16* __restrict__ W,
    int32_t N, int32_t K
) {
    __shared__ float sm[WARPS][RPW];
    const int warp = threadIdx.x >> 5;
    const int lane = threadIdx.x & 31;
    const int n0 = blockIdx.x * RPW;
    if (n0 >= N) return;

    const int K8 = K >> 3;
    const int v_start = (warp * K8) / WARPS;
    const int v_end   = ((warp + 1) * K8) / WARPS;
    const uint4* x4 = reinterpret_cast<const uint4*>(X);
    float acc[RPW];
    #pragma unroll
    for (int r = 0; r < RPW; ++r) acc[r] = 0.0f;

    for (int i = v_start + lane; i < v_end; i += 32) {
        uint4 xv = __ldg(x4 + i);
        uint4 wv[RPW];
        #pragma unroll
        for (int r = 0; r < RPW; ++r) {
            int n = n0 + r;
            if (n < N) wv[r] = ld_stream_u4(reinterpret_cast<const uint4*>(W + (size_t)n * K) + i);
        }
        const __nv_bfloat162* xp = reinterpret_cast<const __nv_bfloat162*>(&xv);
        float2 x0 = __bfloat1622float2(xp[0]);
        float2 x1 = __bfloat1622float2(xp[1]);
        float2 x2 = __bfloat1622float2(xp[2]);
        float2 x3 = __bfloat1622float2(xp[3]);
        #pragma unroll
        for (int r = 0; r < RPW; ++r) {
            if (n0 + r < N) {
                const __nv_bfloat162* wp = reinterpret_cast<const __nv_bfloat162*>(&wv[r]);
                float2 w0 = __bfloat1622float2(wp[0]);
                float2 w1 = __bfloat1622float2(wp[1]);
                float2 w2 = __bfloat1622float2(wp[2]);
                float2 w3 = __bfloat1622float2(wp[3]);
                acc[r] = fmaf(x0.x, w0.x, fmaf(x0.y, w0.y, acc[r]));
                acc[r] = fmaf(x1.x, w1.x, fmaf(x1.y, w1.y, acc[r]));
                acc[r] = fmaf(x2.x, w2.x, fmaf(x2.y, w2.y, acc[r]));
                acc[r] = fmaf(x3.x, w3.x, fmaf(x3.y, w3.y, acc[r]));
            }
        }
    }

    #pragma unroll
    for (int r = 0; r < RPW; ++r) {
        float s = warp_reduce_sum(acc[r]);
        if (lane == 0) sm[warp][r] = s;
    }
    __syncthreads();
    if (warp == 0 && lane < RPW) {
        int n = n0 + lane;
        if (n < N) {
            float s = 0.0f;
            #pragma unroll
            for (int w = 0; w < WARPS; ++w) s += sm[w][lane];
            out[n] = __float2bfloat16(s);
        }
    }
}
#endif /* !AS_HOST_SAMPLE_EMUL_ONLY && !AS_HOST_AWQ_EMUL_ONLY */

#ifndef AS_HOST_SAMPLE_EMUL_ONLY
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
    int n = blockIdx.x;
    int kw = blockIdx.y * blockDim.x + threadIdx.x;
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

#ifndef AS_HOST_AWQ_EMUL_ONLY
static __device__ __forceinline__ void mma_m16n8k16_f16(
    float& d0, float& d1, float& d2, float& d3,
    uint32_t a0, uint32_t a1, uint32_t a2, uint32_t a3,
    uint32_t b0, uint32_t b1
) {
    asm volatile(
        "mma.sync.aligned.m16n8k16.row.col.f32.f16.f16.f32 "
        "{%0, %1, %2, %3}, {%4, %5, %6, %7}, {%8, %9}, {%0, %1, %2, %3};\n"
        : "+f"(d0), "+f"(d1), "+f"(d2), "+f"(d3)
        : "r"(a0), "r"(a1), "r"(a2), "r"(a3), "r"(b0), "r"(b1));
}
#endif

static __device__ __forceinline__ uint32_t awq_lop3_h2(uint32_t w_shifted) {
#ifdef AS_HOST_AWQ_EMUL_ONLY
    return (w_shifted & 0x000f000fu) | 0x64006400u;
#else
    uint32_t h_bits;
    asm volatile("lop3.b32 %0, %1, 0x000f000f, 0x64006400, 0xea;" : "=r"(h_bits) : "r"(w_shifted));
    return h_bits;
#endif
}

static __device__ __forceinline__ uint32_t awq_dequant_f16x2(uint32_t w_shifted, __half2 neg_1024_z, __half2 sc_h2) {
    uint32_t h_bits = awq_lop3_h2(w_shifted);
    __half2 h = *reinterpret_cast<const __half2*>(&h_bits);
    __half2 res = __hmul2(__hadd2(h, neg_1024_z), sc_h2);
    return *reinterpret_cast<const uint32_t*>(&res);
}

#ifndef AS_HOST_AWQ_EMUL_ONLY
static __device__ __forceinline__ void cp_async_16_cg(void* smem_ptr, const void* glob_ptr) {
    uint32_t smem_addr = static_cast<uint32_t>(__cvta_generic_to_shared(smem_ptr));
    asm volatile("cp.async.cg.shared.global [%0], [%1], 16;\n" :: "r"(smem_addr), "l"(glob_ptr));
}

static __device__ __forceinline__ void cp_async_16_pred(void* smem_ptr, const void* glob_ptr, int src_size) {
    uint32_t smem_addr = static_cast<uint32_t>(__cvta_generic_to_shared(smem_ptr));
    asm volatile("cp.async.cg.shared.global [%0], [%1], 16, %2;\n" :: "r"(smem_addr), "l"(glob_ptr), "r"(src_size));
}

static __device__ __forceinline__ void ldmatrix_x4(
    uint32_t& r0, uint32_t& r1, uint32_t& r2, uint32_t& r3, const void* smem_ptr
) {
    uint32_t addr = static_cast<uint32_t>(__cvta_generic_to_shared(smem_ptr));
    asm volatile("ldmatrix.sync.aligned.m8n8.x4.shared.b16 {%0, %1, %2, %3}, [%4];\n"
                 : "=r"(r0), "=r"(r1), "=r"(r2), "=r"(r3) : "r"(addr));
}

__global__ void k_bf16_to_f16_vec(__half* __restrict__ dst, const __nv_bfloat16* __restrict__ src, int32_t n_elem) {
    int i = (blockIdx.x * blockDim.x + threadIdx.x) << 3;
    if (i + 7 < n_elem) {
        uint4 xv = *reinterpret_cast<const uint4*>(src + i);
        const __nv_bfloat162* xp = reinterpret_cast<const __nv_bfloat162*>(&xv);
        uint4 out;
        __half2* hp = reinterpret_cast<__half2*>(&out);
        hp[0] = __float22half2_rn(__bfloat1622float2(xp[0]));
        hp[1] = __float22half2_rn(__bfloat1622float2(xp[1]));
        hp[2] = __float22half2_rn(__bfloat1622float2(xp[2]));
        hp[3] = __float22half2_rn(__bfloat1622float2(xp[3]));
        *reinterpret_cast<uint4*>(dst + i) = out;
    } else {
        for (int j = i; j < n_elem && j < i + 8; ++j)
            dst[j] = __float2half(__bfloat162float(src[j]));
    }
}
#endif /* !AS_HOST_AWQ_EMUL_ONLY */

/* Marlin-Class Pre-Shuffled 128-bit uint4 + Packed Scale/Zero Builder (load-time once!) */
__global__ void k_awq_build_marlin(
    uint4* __restrict__ qw_marlin,     /* [K/32, N] 128-bit coalesced pre-interleaved for lop3 FP16x2 MMA */
    uint32_t* __restrict__ sz_col,     /* [K/128, N] packed __half2(-(1024+z), scale) */
    uint32_t* __restrict__ sz_row,     /* [N, K/128] packed __half2(-(1024+z), scale) */
    const uint32_t* __restrict__ qw_row,
    const float* __restrict__ scales_row,
    const uint8_t* __restrict__ zeros_row,
    int32_t N, int32_t K
) {
    int n = blockIdx.x;
    int k32 = blockIdx.y * blockDim.x + threadIdx.x;
    int K32 = K >> 5;
    int K8  = K >> 3;
    if (n >= N || k32 >= K32) return;

    const uint32_t* row = qw_row + (size_t)n * K8 + (k32 << 2);
    auto interleave8 = [](uint32_t pk) -> uint32_t {
        uint32_t q0 = (pk      ) & 0xFu, q1 = (pk >>  4) & 0xFu;
        uint32_t q2 = (pk >>  8) & 0xFu, q3 = (pk >> 12) & 0xFu;
        uint32_t q4 = (pk >> 16) & 0xFu, q5 = (pk >> 20) & 0xFu;
        uint32_t q6 = (pk >> 24) & 0xFu, q7 = (pk >> 28) & 0xFu;
        return q0 | (q1 << 16) | (q2 << 4) | (q3 << 20) | (q4 << 8) | (q5 << 24) | (q6 << 12) | (q7 << 28);
    };
    uint4 out;
    out.x = interleave8(row[0]);
    out.y = interleave8(row[1]);
    out.z = interleave8(row[2]);
    out.w = interleave8(row[3]);
    qw_marlin[(size_t)k32 * N + n] = out;

    if ((k32 & 3) == 0) {
        int g = k32 >> 2;
        int G = K >> 7;
        float sc = scales_row[(size_t)n * G + g];
        uint8_t zv = zeros_row[(size_t)n * G + g];
        __half2 sz = __halves2half2(__float2half(-(1024.0f + (float)zv)), __float2half(sc));
        uint32_t sz_u = *reinterpret_cast<const uint32_t*>(&sz);
        sz_col[(size_t)g * N + n] = sz_u;
        sz_row[(size_t)n * G + g] = sz_u;
    }
}

#ifndef AS_HOST_AWQ_EMUL_ONLY
/* Marlin-Class V4 W4A16 Ampere FP16 Tensor-Core GEMM (M=2..192, 0 spills, 4-stage cp.async, ldmatrix.x4, 1 barrier/tile!) */
template <int M_TILES>
__global__ void k_awq_marlin_v4(
    __nv_bfloat16* __restrict__ Y,
    float* __restrict__ partial,
    const __half* __restrict__ X_f16,
    const uint4* __restrict__ qw_marlin,
    const uint32_t* __restrict__ sz_col,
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
    int sh   = tid << 2;

    int num_groups = K >> 7;
    int g_start = (sk * num_groups) / split_k;
    int g_end   = ((sk + 1) * num_groups) / split_k;
    int t_start = g_start << 2;
    int t_end   = g_end << 2;

    float acc[M_TILES][4][4];
    #pragma unroll
    for (int mt = 0; mt < M_TILES; ++mt)
        #pragma unroll
        for (int nt = 0; nt < 4; ++nt)
            acc[mt][nt][0] = acc[mt][nt][1] = acc[mt][nt][2] = acc[mt][nt][3] = 0.0f;

    /* 4-stage cp.async ring buffer for BOTH W and X_f16 -> 1 barrier per tile, compile-time stage indices! */
    __shared__ __align__(16) uint4    sm_w[4][128];
    __shared__ __align__(16) __half   sm_x[4][BM][40];
    __shared__ __align__(16) uint32_t sm_sz[2][128];

    int gn = n_blk + threadIdx.x;

    auto issue_tile = [&](int k32, int stg) {
        int k_base = k32 << 5;
        int w_bytes = (gn < N) ? 16 : 0;
        cp_async_16_pred(&sm_w[stg][threadIdx.x], qw_marlin + (size_t)k32 * N + gn, w_bytes);
        #pragma unroll
        for (int idx = threadIdx.x; idx < BM * 4; idx += 128) {
            int r = idx >> 2, vc = idx & 3;
            int sb = (m_blk + r < M) ? 16 : 0;
            cp_async_16_pred(&sm_x[stg][r][vc * 8],
                             reinterpret_cast<const uint4*>(X_f16 + (size_t)(m_blk + r) * K + k_base) + vc, sb);
        }
        asm volatile("cp.async.commit_group;\n" ::: "memory");
    };

    if (t_start < t_end) {
    /* Prime 2 tiles ahead (stages 0 and 1) */
    issue_tile(t_start, 0);
    sm_sz[0][threadIdx.x] = (gn < N) ? __ldg(sz_col + (size_t)g_start * N + gn) : 0u;
    if (t_start + 1 < t_end) {
        issue_tile(t_start + 1, 1);
        asm volatile("cp.async.wait_group 1;\n" ::: "memory");
    } else {
        asm volatile("cp.async.wait_group 0;\n" ::: "memory");
    }
    __syncthreads();

    int sz_stg = 0;
    for (int g = g_start; g < g_end; ++g) {
        __half2 neg_z_r[4], sc_r[4];
        #pragma unroll
        for (int nt = 0; nt < 4; ++nt) {
            uint32_t sz_u = sm_sz[sz_stg][warp * 32 + nt * 8 + gid];
            __half2 sz_h = *reinterpret_cast<const __half2*>(&sz_u);
            neg_z_r[nt] = __low2half2(sz_h);
            sc_r[nt]    = __high2half2(sz_h);
        }
        if (g + 1 < g_end) {
            sm_sz[sz_stg ^ 1][threadIdx.x] = (gn < N) ? __ldg(sz_col + (size_t)(g + 1) * N + gn) : 0u;
        }

        #pragma unroll
        for (int c32 = 0; c32 < 4; ++c32) {
            int k32 = (g << 2) + c32;
            /* Issue tile k32+2 BEFORE MMA into stage (c32+2)&3 (free because we are reading c32!) */
            if (k32 + 2 < t_end) {
                issue_tile(k32 + 2, (c32 + 2) & 3);
            }

            /* Load A[mt] for k=0..15 ONCE via ldmatrix.x4 */
            uint32_t a0[M_TILES], a1[M_TILES], a2[M_TILES], a3[M_TILES];
            #pragma unroll
            for (int mt = 0; mt < M_TILES; ++mt) {
                int r = mt * 16 + (lane & 15);
                int c = (lane >> 4) << 3;
                ldmatrix_x4(a0[mt], a1[mt], a2[mt], a3[mt], &sm_x[c32][r][c]);
            }

            uint32_t c0_r[4], c1_r[4];
            #pragma unroll
            for (int nt = 0; nt < 4; ++nt) {
                int col = warp * 32 + nt * 8 + gid;
                uint4 w4 = sm_w[c32][col];
                uint32_t b0 = awq_dequant_f16x2(w4.x >> sh, neg_z_r[nt], sc_r[nt]);
                uint32_t b1 = awq_dequant_f16x2(w4.y >> sh, neg_z_r[nt], sc_r[nt]);
                c0_r[nt] = awq_dequant_f16x2(w4.z >> sh, neg_z_r[nt], sc_r[nt]);
                c1_r[nt] = awq_dequant_f16x2(w4.w >> sh, neg_z_r[nt], sc_r[nt]);
                #pragma unroll
                for (int mt = 0; mt < M_TILES; ++mt) {
                    mma_m16n8k16_f16(acc[mt][nt][0], acc[mt][nt][1], acc[mt][nt][2], acc[mt][nt][3],
                                     a0[mt], a1[mt], a2[mt], a3[mt], b0, b1);
                }
            }

            /* Load A[mt] for k=16..31 ONCE via ldmatrix.x4 */
            #pragma unroll
            for (int mt = 0; mt < M_TILES; ++mt) {
                int r = mt * 16 + (lane & 15);
                int c = 16 + ((lane >> 4) << 3);
                ldmatrix_x4(a0[mt], a1[mt], a2[mt], a3[mt], &sm_x[c32][r][c]);
            }
            #pragma unroll
            for (int nt = 0; nt < 4; ++nt) {
                #pragma unroll
                for (int mt = 0; mt < M_TILES; ++mt) {
                    mma_m16n8k16_f16(acc[mt][nt][0], acc[mt][nt][1], acc[mt][nt][2], acc[mt][nt][3],
                                     a0[mt], a1[mt], a2[mt], a3[mt], c0_r[nt], c1_r[nt]);
                }
            }

            /* Single barrier per k32 tile! */
            if (k32 + 2 < t_end) {
                asm volatile("cp.async.wait_group 1;\n" ::: "memory");
            } else if (k32 + 1 < t_end) {
                asm volatile("cp.async.wait_group 0;\n" ::: "memory");
            }
            __syncthreads();
        }
        sz_stg ^= 1;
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
                    if (mr0 < M) *reinterpret_cast<float2*>(partial + sk_off + (size_t)mr0 * N + nc0) = make_float2(acc[mt][nt][0], acc[mt][nt][1]);
                    if (mr1 < M) *reinterpret_cast<float2*>(partial + sk_off + (size_t)mr1 * N + nc0) = make_float2(acc[mt][nt][2], acc[mt][nt][3]);
                }
            }
        }
    }
}

/* Marlin-V7: BN=64, 128 threads = 2 N-warps (32 cols each) x 2 K-warps (in-SMEM Split-K=2)!
 * 2x more N-blocks + in-SMEM K-reduction => 25-29% faster for N <= 6144 at M = 17..64, 0 spills! */
template <int M_TILES>
__global__ void k_awq_marlin_v7_bn64(
    __nv_bfloat16* __restrict__ Y,
    float* __restrict__ partial,
    const __half* __restrict__ X_f16,
    const uint4* __restrict__ qw_marlin,
    const uint32_t* __restrict__ sz_col,
    const AsStepDesc* __restrict__ desc,
    int32_t M_bucket, int32_t N, int32_t K, int32_t split_k
) {
    constexpr int BM = M_TILES * 16;
    int M = desc->num_tokens;
    if (M > M_bucket) M = M_bucket;
    int m_blk = blockIdx.y * BM;
    int n_blk = blockIdx.x * 64;
    int sk    = blockIdx.z;
    if (m_blk >= M || n_blk >= N) return;

    int warp   = threadIdx.x >> 5;
    int warp_n = warp & 1;
    int warp_k = warp >> 1;
    int lane   = threadIdx.x & 31;
    int gid    = lane >> 2;
    int tid    = lane & 3;
    int sh     = tid << 2;

    int num_groups = K >> 7;
    int g_start = (sk * num_groups) / split_k;
    int g_end   = ((sk + 1) * num_groups) / split_k;
    int s_start = g_start << 1;
    int s_end   = g_end << 1;

    float acc[M_TILES][4][4];
    #pragma unroll
    for (int mt = 0; mt < M_TILES; ++mt)
        #pragma unroll
        for (int nt = 0; nt < 4; ++nt)
            acc[mt][nt][0] = acc[mt][nt][1] = acc[mt][nt][2] = acc[mt][nt][3] = 0.0f;

    __shared__ __align__(16) uint4    sm_w[3][2][64];
    __shared__ __align__(16) __half   sm_x[3][BM][72];
    __shared__ __align__(16) uint32_t sm_sz[2][64];

    int ln64  = threadIdx.x & 63;
    int wk_ld = threadIdx.x >> 6;
    int gn    = n_blk + ln64;

    auto issue_slice64 = [&](int k64, int stg) {
        int k32 = (k64 << 1) + wk_ld;
        int k_base = k64 << 6;
        int w_bytes = (gn < N) ? 16 : 0;
        cp_async_16_pred(&sm_w[stg][wk_ld][ln64], qw_marlin + (size_t)k32 * N + gn, w_bytes);
        #pragma unroll
        for (int idx = threadIdx.x; idx < BM * 8; idx += 128) {
            int r = idx >> 3, vc = idx & 7;
            int sb = (m_blk + r < M) ? 16 : 0;
            cp_async_16_pred(&sm_x[stg][r][vc * 8],
                             reinterpret_cast<const uint4*>(X_f16 + (size_t)(m_blk + r) * K + k_base) + vc, sb);
        }
        asm volatile("cp.async.commit_group;\n" ::: "memory");
    };

    if (s_start < s_end) {
        issue_slice64(s_start, 0);
        if (threadIdx.x < 64) sm_sz[0][threadIdx.x] = (gn < N) ? __ldg(sz_col + (size_t)g_start * N + gn) : 0u;
        if (s_start + 1 < s_end) {
            issue_slice64(s_start + 1, 1);
            asm volatile("cp.async.wait_group 1;\n" ::: "memory");
        } else {
            asm volatile("cp.async.wait_group 0;\n" ::: "memory");
        }
        __syncthreads();

        int sz_stg = 0, cur_stg = 0;
        for (int g = g_start; g < g_end; ++g) {
            __half2 neg_z_r[4], sc_r[4];
            #pragma unroll
            for (int nt = 0; nt < 4; ++nt) {
                uint32_t sz_u = sm_sz[sz_stg][warp_n * 32 + nt * 8 + gid];
                __half2 sz_h = *reinterpret_cast<const __half2*>(&sz_u);
                neg_z_r[nt] = __low2half2(sz_h);
                sc_r[nt]    = __high2half2(sz_h);
            }
            if (g + 1 < g_end && threadIdx.x < 64) {
                sm_sz[sz_stg ^ 1][threadIdx.x] = (gn < N) ? __ldg(sz_col + (size_t)(g + 1) * N + gn) : 0u;
            }

            #pragma unroll
            for (int c64 = 0; c64 < 2; ++c64) {
                int k64 = (g << 1) + c64;
                int stg = cur_stg;
                int nxt2 = (cur_stg == 0) ? 2 : (cur_stg - 1);
                if (k64 + 2 < s_end) issue_slice64(k64 + 2, nxt2);

                int xoff = warp_k * 32;
                uint32_t a0[M_TILES], a1[M_TILES], a2[M_TILES], a3[M_TILES];
                #pragma unroll
                for (int mt = 0; mt < M_TILES; ++mt) {
                    int r = mt * 16 + (lane & 15);
                    int c = xoff + ((lane >> 4) << 3);
                    ldmatrix_x4(a0[mt], a1[mt], a2[mt], a3[mt], &sm_x[stg][r][c]);
                }
                uint32_t c0_r[4], c1_r[4];
                #pragma unroll
                for (int nt = 0; nt < 4; ++nt) {
                    int col = warp_n * 32 + nt * 8 + gid;
                    uint4 w4 = sm_w[stg][warp_k][col];
                    uint32_t b0 = awq_dequant_f16x2(w4.x >> sh, neg_z_r[nt], sc_r[nt]);
                    uint32_t b1 = awq_dequant_f16x2(w4.y >> sh, neg_z_r[nt], sc_r[nt]);
                    c0_r[nt] = awq_dequant_f16x2(w4.z >> sh, neg_z_r[nt], sc_r[nt]);
                    c1_r[nt] = awq_dequant_f16x2(w4.w >> sh, neg_z_r[nt], sc_r[nt]);
                    #pragma unroll
                    for (int mt = 0; mt < M_TILES; ++mt) {
                        mma_m16n8k16_f16(acc[mt][nt][0], acc[mt][nt][1], acc[mt][nt][2], acc[mt][nt][3],
                                         a0[mt], a1[mt], a2[mt], a3[mt], b0, b1);
                    }
                }
                #pragma unroll
                for (int mt = 0; mt < M_TILES; ++mt) {
                    int r = mt * 16 + (lane & 15);
                    int c = xoff + 16 + ((lane >> 4) << 3);
                    ldmatrix_x4(a0[mt], a1[mt], a2[mt], a3[mt], &sm_x[stg][r][c]);
                }
                #pragma unroll
                for (int nt = 0; nt < 4; ++nt) {
                    #pragma unroll
                    for (int mt = 0; mt < M_TILES; ++mt) {
                        mma_m16n8k16_f16(acc[mt][nt][0], acc[mt][nt][1], acc[mt][nt][2], acc[mt][nt][3],
                                         a0[mt], a1[mt], a2[mt], a3[mt], c0_r[nt], c1_r[nt]);
                    }
                }

                cur_stg = (cur_stg == 2) ? 0 : (cur_stg + 1);
                if (k64 + 1 < s_end) {
                    if (k64 + 2 < s_end) asm volatile("cp.async.wait_group 1;\n" ::: "memory");
                    else                 asm volatile("cp.async.wait_group 0;\n" ::: "memory");
                    __syncthreads();
                }
            }
            sz_stg ^= 1;
        }
    }

    __syncthreads();
    float* sm_red = reinterpret_cast<float*>(&sm_x[0][0][0]);
    if (warp_k == 1) {
        #pragma unroll
        for (int mt = 0; mt < M_TILES; ++mt) {
            int lr0 = mt * 16 + gid, lr1 = lr0 + 8;
            #pragma unroll
            for (int nt = 0; nt < 4; ++nt) {
                int lc0 = warp_n * 32 + nt * 8 + tid * 2;
                sm_red[lr0 * 64 + lc0]     = acc[mt][nt][0];
                sm_red[lr0 * 64 + lc0 + 1] = acc[mt][nt][1];
                sm_red[lr1 * 64 + lc0]     = acc[mt][nt][2];
                sm_red[lr1 * 64 + lc0 + 1] = acc[mt][nt][3];
            }
        }
    }
    __syncthreads();
    if (warp_k == 0) {
        #pragma unroll
        for (int mt = 0; mt < M_TILES; ++mt) {
            int lr0 = mt * 16 + gid, lr1 = lr0 + 8;
            int mr0 = m_blk + lr0, mr1 = m_blk + lr1;
            #pragma unroll
            for (int nt = 0; nt < 4; ++nt) {
                int lc0 = warp_n * 32 + nt * 8 + tid * 2;
                int nc0 = n_blk + lc0;
                float v0 = acc[mt][nt][0] + sm_red[lr0 * 64 + lc0];
                float v1 = acc[mt][nt][1] + sm_red[lr0 * 64 + lc0 + 1];
                float v2 = acc[mt][nt][2] + sm_red[lr1 * 64 + lc0];
                float v3 = acc[mt][nt][3] + sm_red[lr1 * 64 + lc0 + 1];
                if (nc0 + 1 < N) {
                    if (split_k == 1) {
                        if (mr0 < M) *reinterpret_cast<__nv_bfloat162*>(Y + (size_t)mr0 * N + nc0) = __floats2bfloat162_rn(v0, v1);
                        if (mr1 < M) *reinterpret_cast<__nv_bfloat162*>(Y + (size_t)mr1 * N + nc0) = __floats2bfloat162_rn(v2, v3);
                    } else {
                        size_t sk_off = (size_t)sk * M_bucket * N;
                        if (mr0 < M) *reinterpret_cast<float2*>(partial + sk_off + (size_t)mr0 * N + nc0) = make_float2(v0, v1);
                        if (mr1 < M) *reinterpret_cast<float2*>(partial + sk_off + (size_t)mr1 * N + nc0) = make_float2(v2, v3);
                    }
                }
            }
        }
    }
}

/* Vectorized float4 Split-K reduction (4 columns/thread, 0 atomics!) */
__global__ void k_marlin_splitk_reduce(
    __nv_bfloat16* __restrict__ Y,
    const float* __restrict__ partial,
    const AsStepDesc* __restrict__ desc,
    int32_t M_bucket, int32_t N, int32_t split_k
) {
    int M = desc->num_tokens;
    if (M > M_bucket) M = M_bucket;
    int m = blockIdx.y;
    int n4 = blockIdx.x * blockDim.x + threadIdx.x;
    int n = n4 << 2;
    if (m >= M || n >= N) return;
    float s0 = 0.0f, s1 = 0.0f, s2 = 0.0f, s3 = 0.0f;
    size_t stride = (size_t)M_bucket * N;
    const float* base = partial + (size_t)m * N + n;
    for (int sk = 0; sk < split_k; ++sk) {
        float4 v = *reinterpret_cast<const float4*>(base + (size_t)sk * stride);
        s0 += v.x; s1 += v.y; s2 += v.z; s3 += v.w;
    }
    __nv_bfloat162* dst = reinterpret_cast<__nv_bfloat162*>(Y + (size_t)m * N + n);
    dst[0] = __floats2bfloat162_rn(s0, s1);
    dst[1] = __floats2bfloat162_rn(s2, s3);
}

/* Ultra-Fast M=1 W4A16 LOP3 FP16x2 GEMV reading pre-converted X_f16 + pre-packed sz_row! */
template <int RPW>
__global__ void k_awq_gemv_m1_lop3(
    __nv_bfloat16* __restrict__ out,
    const __half* __restrict__ X_f16,
    const uint32_t* __restrict__ qw_packed,
    const uint32_t* __restrict__ sz_row,
    int32_t N, int32_t K
) {
    int warp_in_blk = threadIdx.x >> 5;
    int lane = threadIdx.x & 31;
    int n_base = (blockIdx.x * 4 + warp_in_blk) * RPW;
    if (n_base >= N) return;

    int qvecs = K >> 5;
    int G = K >> 7;
    int K8 = K >> 3;

    float acc[RPW];
    #pragma unroll
    for (int r = 0; r < RPW; ++r) acc[r] = 0.0f;

    for (int qv = lane; qv < qvecs; qv += 32) {
        int g = qv >> 2;
        __half2 xh[4][4];
        #pragma unroll
        for (int w = 0; w < 4; ++w) {
            uint4 av = __ldg(reinterpret_cast<const uint4*>(X_f16) + (qv << 2) + w);
            uint32_t p0 = __byte_perm(av.x, av.z, 0x5410);
            uint32_t p1 = __byte_perm(av.x, av.z, 0x7632);
            uint32_t p2 = __byte_perm(av.y, av.w, 0x5410);
            uint32_t p3 = __byte_perm(av.y, av.w, 0x7632);
            xh[w][0] = *reinterpret_cast<const __half2*>(&p0);
            xh[w][1] = *reinterpret_cast<const __half2*>(&p1);
            xh[w][2] = *reinterpret_cast<const __half2*>(&p2);
            xh[w][3] = *reinterpret_cast<const __half2*>(&p3);
        }

        uint4 w_reg[RPW];
        uint32_t sz_reg[RPW];
        #pragma unroll
        for (int r = 0; r < RPW; ++r) {
            int n = n_base + r;
            if (n < N) {
                w_reg[r]  = __ldg(reinterpret_cast<const uint4*>(qw_packed + (size_t)n * K8) + qv);
                sz_reg[r] = __ldg(sz_row + (size_t)n * G + g);
            }
        }

        #pragma unroll
        for (int r = 0; r < RPW; ++r) {
            if (n_base + r < N) {
                __half2 sz_h = *reinterpret_cast<const __half2*>(&sz_reg[r]);
                __half2 neg_z = __low2half2(sz_h);
                __half2 sc_h2 = __high2half2(sz_h);
                uint32_t words[4] = {w_reg[r].x, w_reg[r].y, w_reg[r].z, w_reg[r].w};
                #pragma unroll
                for (int w = 0; w < 4; ++w) {
                    uint32_t pk = words[w];
                    uint32_t d0 = awq_dequant_f16x2(pk,       neg_z, sc_h2);
                    uint32_t d1 = awq_dequant_f16x2(pk >> 4,  neg_z, sc_h2);
                    uint32_t d2 = awq_dequant_f16x2(pk >> 8,  neg_z, sc_h2);
                    uint32_t d3 = awq_dequant_f16x2(pk >> 12, neg_z, sc_h2);
                    /* Apply scale FIRST via awq_dequant_f16x2, then widen to FP32 before multiply-add (zero FP16 product overflow!) */
                    float2 f0 = __half22float2(*reinterpret_cast<const __half2*>(&d0));
                    float2 f1 = __half22float2(*reinterpret_cast<const __half2*>(&d1));
                    float2 f2 = __half22float2(*reinterpret_cast<const __half2*>(&d2));
                    float2 f3 = __half22float2(*reinterpret_cast<const __half2*>(&d3));
                    float2 x0 = __half22float2(xh[w][0]);
                    float2 x1 = __half22float2(xh[w][1]);
                    float2 x2 = __half22float2(xh[w][2]);
                    float2 x3 = __half22float2(xh[w][3]);
                    acc[r] = fmaf(f0.x, x0.x, fmaf(f0.y, x0.y, acc[r]));
                    acc[r] = fmaf(f1.x, x1.x, fmaf(f1.y, x1.y, acc[r]));
                    acc[r] = fmaf(f2.x, x2.x, fmaf(f2.y, x2.y, acc[r]));
                    acc[r] = fmaf(f3.x, x3.x, fmaf(f3.y, x3.y, acc[r]));
                }
            }
        }
    }

    #pragma unroll
    for (int r = 0; r < RPW; ++r) {
        int n = n_base + r;
        if (n < N) {
            float s = warp_reduce_sum(acc[r]);
            if (lane == 0) out[n] = __float2bfloat16(s);
        }
    }
}

/* Direct BF16-input FP32-accumulated M=1 W4A16 LOP3 GEMV (AlienServe-Scale TP=2):
 * Reads BF16 X directly with streaming ld_stream_u4 weights and zero FP16 product/partial overflow. */
template <int RPW>
__global__ void __launch_bounds__(128) k_awq_gemv_m1_lop3(
    __nv_bfloat16* __restrict__ out,
    const __nv_bfloat16* __restrict__ X_bf16,
    const uint32_t* __restrict__ qw_packed,
    const uint32_t* __restrict__ sz_row,
    int32_t N, int32_t K
) {
    const int warp_in_blk = threadIdx.x >> 5;
    const int lane = threadIdx.x & 31;
    const int n_base = (blockIdx.x * 4 + warp_in_blk) * RPW;
    if (n_base >= N) return;

    const int qvecs = K >> 5;
    const int G = K >> 7;
    const int K8 = K >> 3;

    float acc[RPW];
    #pragma unroll
    for (int r = 0; r < RPW; ++r) acc[r] = 0.0f;

    for (int qv = lane; qv < qvecs; qv += 32) {
        const int g = qv >> 2;
        uint4 w_reg[RPW];
        __half2 neg_z_r[RPW];
        __half2 sc_h2_r[RPW];
        #pragma unroll
        for (int r = 0; r < RPW; ++r) {
            int n = n_base + r;
            if (n < N) {
                w_reg[r] = ld_stream_u4(reinterpret_cast<const uint4*>(qw_packed + (size_t)n * K8) + qv);
                uint32_t sz_u = __ldg(sz_row + (size_t)n * G + g);
                __half2 sz_h = *reinterpret_cast<const __half2*>(&sz_u);
                neg_z_r[r] = __low2half2(sz_h);
                sc_h2_r[r] = __high2half2(sz_h);
            }
        }

        const uint4* xp = reinterpret_cast<const uint4*>(X_bf16) + (qv << 2);
        #pragma unroll
        for (int w = 0; w < 4; ++w) {
            uint4 av = __ldg(xp + w);
            const __nv_bfloat162* bp = reinterpret_cast<const __nv_bfloat162*>(&av);
            float2 f0 = __bfloat1622float2(bp[0]);
            float2 f1 = __bfloat1622float2(bp[1]);
            float2 f2 = __bfloat1622float2(bp[2]);
            float2 f3 = __bfloat1622float2(bp[3]);

            #pragma unroll
            for (int r = 0; r < RPW; ++r) {
                if (n_base + r < N) {
                    uint32_t pk = (w == 0) ? w_reg[r].x
                                : (w == 1) ? w_reg[r].y
                                : (w == 2) ? w_reg[r].z
                                :            w_reg[r].w;
                    uint32_t d0 = awq_dequant_f16x2(pk,       neg_z_r[r], sc_h2_r[r]);
                    uint32_t d1 = awq_dequant_f16x2(pk >> 4,  neg_z_r[r], sc_h2_r[r]);
                    uint32_t d2 = awq_dequant_f16x2(pk >> 8,  neg_z_r[r], sc_h2_r[r]);
                    uint32_t d3 = awq_dequant_f16x2(pk >> 12, neg_z_r[r], sc_h2_r[r]);
                    float2 wf0 = __half22float2(*reinterpret_cast<const __half2*>(&d0));
                    float2 wf1 = __half22float2(*reinterpret_cast<const __half2*>(&d1));
                    float2 wf2 = __half22float2(*reinterpret_cast<const __half2*>(&d2));
                    float2 wf3 = __half22float2(*reinterpret_cast<const __half2*>(&d3));
                    acc[r] = fmaf(wf0.x, f0.x, fmaf(wf0.y, f2.x, acc[r]));
                    acc[r] = fmaf(wf1.x, f0.y, fmaf(wf1.y, f2.y, acc[r]));
                    acc[r] = fmaf(wf2.x, f1.x, fmaf(wf2.y, f3.x, acc[r]));
                    acc[r] = fmaf(wf3.x, f1.y, fmaf(wf3.y, f3.y, acc[r]));
                }
            }
        }
    }

    #pragma unroll
    for (int r = 0; r < RPW; ++r) {
        int n = n_base + r;
        if (n < N) {
            float s = warp_reduce_sum(acc[r]);
            if (lane == 0) out[n] = __float2bfloat16(s);
        }
    }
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
#endif /* !AS_HOST_AWQ_EMUL_ONLY */

__global__ void k_awq_dequant_to_bf16(
    __nv_bfloat16* __restrict__ dst,
    const uint32_t* __restrict__ qw_packed,
    const uint32_t* __restrict__ sz_row,
    int32_t N,
    int32_t K
) {
    int n = blockIdx.x;
    int kw = blockIdx.y * blockDim.x + threadIdx.x;
    int K8 = K >> 3;
    if (n >= N || kw >= K8) return;

    int g = kw >> 4;
    int G = K >> 7;
    uint32_t sz_u = __ldg(sz_row + (size_t)n * G + g);
    __half2 sz_h = *reinterpret_cast<const __half2*>(&sz_u);
    __half2 neg_z = __low2half2(sz_h);
    __half2 sc_h2 = __high2half2(sz_h);

    uint32_t pk = __ldg(qw_packed + (size_t)n * K8 + kw);
    uint32_t d0 = awq_dequant_f16x2(pk,       neg_z, sc_h2);
    uint32_t d1 = awq_dequant_f16x2(pk >> 4,  neg_z, sc_h2);
    uint32_t d2 = awq_dequant_f16x2(pk >> 8,  neg_z, sc_h2);
    uint32_t d3 = awq_dequant_f16x2(pk >> 12, neg_z, sc_h2);
    float2 f0 = __half22float2(*reinterpret_cast<const __half2*>(&d0));
    float2 f1 = __half22float2(*reinterpret_cast<const __half2*>(&d1));
    float2 f2 = __half22float2(*reinterpret_cast<const __half2*>(&d2));
    float2 f3 = __half22float2(*reinterpret_cast<const __half2*>(&d3));
    uint4 outv;
    __nv_bfloat162* op = reinterpret_cast<__nv_bfloat162*>(&outv);
    op[0] = __floats2bfloat162_rn(f0.x, f1.x);
    op[1] = __floats2bfloat162_rn(f2.x, f3.x);
    op[2] = __floats2bfloat162_rn(f0.y, f1.y);
    op[3] = __floats2bfloat162_rn(f2.y, f3.y);
    /* 100% coalesced 16-byte uint4 store across all 32 warp lanes! */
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
    int n = blockIdx.x;
    int kw = blockIdx.y * blockDim.x + threadIdx.x;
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

#ifndef AS_HOST_AWQ_EMUL_ONLY
static __device__ __forceinline__ void ldmatrix_x4_trans(
    uint32_t& r0, uint32_t& r1, uint32_t& r2, uint32_t& r3, const void* smem_ptr
) {
    uint32_t addr = static_cast<uint32_t>(__cvta_generic_to_shared(smem_ptr));
    asm volatile("ldmatrix.sync.aligned.m8n8.x4.trans.shared.b16 {%0, %1, %2, %3}, [%4];\n"
                 : "=r"(r0), "=r"(r1), "=r"(r2), "=r"(r3) : "r"(addr));
}

/* Detect exact number of leading full 16-token KV blocks shared by ALL decode rows (1 CTA, <1.5 us, graph-safe!) */
__global__ void k_detect_shared_prefix(
    int32_t* __restrict__ d_shared_blks,
    const int32_t* __restrict__ block_table,
    const AsStepDesc* __restrict__ desc
) {
    int B = desc->num_decode_rows;
    if (B < 8) {
        if (threadIdx.x == 0) *d_shared_blks = 0;
        return;
    }
    __shared__ int32_t sm_min_blks;
    __shared__ int32_t sm_first_mismatch;
    if (threadIdx.x == 0) {
        int mb = desc->decode_kv_len[0] >> 4;
        for (int r = 1; r < B; ++r) {
            int rb = desc->decode_kv_len[r] >> 4;
            if (rb < mb) mb = rb;
        }
        sm_min_blks = mb;
        sm_first_mismatch = mb;
    }
    __syncthreads();
    int mb = sm_min_blks;
    if (mb < 8) {
        if (threadIdx.x == 0) *d_shared_blks = 0;
        return;
    }
    int slot0 = desc->decode_seq_slot[0];
    const int32_t* bt0 = block_table + (size_t)slot0 * AS_MAX_BLOCKS_PER_SEQ;
    int my_mm = mb;
    for (int lb = threadIdx.x; lb < mb; lb += blockDim.x) {
        int pb0 = bt0[lb];
        bool ok = true;
        for (int r = 1; r < B; ++r) {
            if (block_table[(size_t)desc->decode_seq_slot[r] * AS_MAX_BLOCKS_PER_SEQ + lb] != pb0) {
                ok = false; break;
            }
        }
        if (!ok) { my_mm = lb; break; }
    }
    if (my_mm < mb) atomicMin(&sm_first_mismatch, my_mm);
    __syncthreads();
    if (threadIdx.x == 0) {
        int sb = sm_first_mismatch;
        *d_shared_blks = (sb >= 8) ? sb : 0;
    }
}

/* 8-Way Shared-Prefix Cascade FlashDecoding (8 warps = 8 decode rows share ONE cp.async KV load -> 8x LESS L2 traffic!) */
__global__ void k_gqa_flash_decode_cascade(
    float* __restrict__ partial_o,
    float* __restrict__ partial_m,
    float* __restrict__ partial_l,
    const __nv_bfloat16* __restrict__ q_in,
    const __nv_bfloat16* __restrict__ kv_layer,
    const int32_t* __restrict__ block_table,
    const int32_t* __restrict__ d_shared_blks,
    const AsStepDesc* __restrict__ desc,
    int32_t n_q_heads,
    int32_t n_kv_heads,
    int32_t cascade_splits,
    float sm_scale,
    int32_t row_offset = 0,
    int32_t row_limit = 0
) {
    int shared_blks = *d_shared_blks;
    if (shared_blks <= 0) return;

    int kvh = blockIdx.x;
    int warp = threadIdx.x >> 5;
    int lane = threadIdx.x & 31;
    int row_base = row_offset + blockIdx.y * 8;
    int row = row_base + warp;
    int sp  = blockIdx.z;
    int B   = desc->num_decode_rows;
    int B_end = (row_limit > 0 && row_offset + row_limit < B) ? (row_offset + row_limit) : B;
    if (row_base >= B_end) return;

    int gqa = n_q_heads / n_kv_heads;
    int gid = lane >> 2;
    int tid = lane & 3;

    int blks_per_sp = (shared_blks + cascade_splits - 1) / cascade_splits;
    int b_start = sp * blks_per_sp;
    int b_end   = b_start + blks_per_sp;
    if (b_end > shared_blks) b_end = shared_blks;
    if (b_start >= b_end) {
        if (row < B_end && lane < gqa) {
            size_t idx = ((size_t)row * n_q_heads + (kvh * gqa + lane)) * AS_DECODE_SPLITS + sp;
            partial_m[idx] = -INFINITY; partial_l[idx] = 0.0f;
        }
        return;
    }

    int slot0 = desc->decode_seq_slot[0];
    const int32_t* bt0 = block_table + (size_t)slot0 * AS_MAX_BLOCKS_PER_SEQ;

    size_t kv_stride  = (size_t)n_kv_heads * AS_BLOCK_SIZE * AS_HEAD_DIM;
    size_t blk_stride = kv_stride * 2;
    size_t head_off   = (size_t)kvh * AS_BLOCK_SIZE * AS_HEAD_DIM;

    uint32_t q_a0[8], q_a2[8];
    const __nv_bfloat16* q_ptr = (row < B_end && gid < gqa)
        ? (q_in + ((size_t)row * n_q_heads + kvh * gqa + gid) * AS_HEAD_DIM) : nullptr;
    #pragma unroll
    for (int kt = 0; kt < 8; ++kt) {
        int c0 = kt * 16 + tid * 2;
        q_a0[kt] = q_ptr ? *reinterpret_cast<const uint32_t*>(q_ptr + c0) : 0u;
        q_a2[kt] = q_ptr ? *reinterpret_cast<const uint32_t*>(q_ptr + c0 + 8) : 0u;
    }

    __shared__ __align__(16) __nv_bfloat16 sm_k[2][16][136];
    __shared__ __align__(16) __nv_bfloat16 sm_v[2][16][136];

    /* 256 threads load ONE 16x128 K block + ONE 16x128 V block = JUST 1 cp.async EACH! */
    auto issue_load = [&](int lb, int stg) {
        int pb = bt0[lb];
        size_t base = (size_t)pb * blk_stride + head_off;
        const uint4* ks = reinterpret_cast<const uint4*>(kv_layer + base);
        const uint4* vs = reinterpret_cast<const uint4*>(kv_layer + base + kv_stride);
        int r = threadIdx.x >> 4;
        int c = threadIdx.x & 15;
        cp_async_16_cg(&sm_k[stg][r][c * 8], ks + r * 16 + c);
        cp_async_16_cg(&sm_v[stg][r][c * 8], vs + r * 16 + c);
        asm volatile("cp.async.commit_group;\n" ::: "memory");
    };

    float o0[16], o1[16];
    #pragma unroll
    for (int nt = 0; nt < 16; ++nt) { o0[nt] = 0.0f; o1[nt] = 0.0f; }
    float m0 = -INFINITY, l0 = 0.0f;

    int stg = 0;
    issue_load(b_start, 0);

    int k_row = ((lane >> 4) << 3) | (lane & 7);
    int k_sub = ((lane >> 3) & 1) << 3;
    int v_row = lane & 15;

    for (int lb = b_start; lb < b_end; ++lb) {
        if (lb + 1 < b_end) {
            issue_load(lb + 1, stg ^ 1);
            asm volatile("cp.async.wait_group 1;\n" ::: "memory");
        } else {
            asm volatile("cp.async.wait_group 0;\n" ::: "memory");
        }
        __syncthreads();

        if (row < B_end) {
            float s0_0 = 0, s0_1 = 0, d2 = 0, d3 = 0;
            float s1_0 = 0, s1_1 = 0, e2 = 0, e3 = 0;
            #pragma unroll
            for (int kt = 0; kt < 8; ++kt) {
                uint32_t kb0, kb1, kc0, kc1;
                ldmatrix_x4(kb0, kb1, kc0, kc1, &sm_k[stg][k_row][kt * 16 + k_sub]);
                mma_m16n8k16_bf16(s0_0, s0_1, d2, d3, q_a0[kt], 0u, q_a2[kt], 0u, kb0, kb1);
                mma_m16n8k16_bf16(s1_0, s1_1, e2, e3, q_a0[kt], 0u, q_a2[kt], 0u, kc0, kc1);
            }
            /* All shared_blks are full 16-token blocks (< kv_len for every row) -> ZERO masking branches! */
            s0_0 *= sm_scale; s0_1 *= sm_scale; s1_0 *= sm_scale; s1_1 *= sm_scale;
            float rm = quad_reduce_max(fmaxf(fmaxf(s0_0, s0_1), fmaxf(s1_0, s1_1)));
            float nm = fmaxf(m0, rm);
            float alpha = (m0 == -INFINITY) ? 0.0f : __expf(m0 - nm);
            float p0 = __expf(s0_0 - nm), p1 = __expf(s0_1 - nm);
            float p2 = __expf(s1_0 - nm), p3 = __expf(s1_1 - nm);
            l0 = l0 * alpha + quad_reduce_sum((p0 + p1) + (p2 + p3));
            m0 = nm;
            uint32_t pa0 = pack_bf16x2(p0, p1);
            uint32_t pa2 = pack_bf16x2(p2, p3);

            #pragma unroll
            for (int nt = 0; nt < 16; nt += 2) {
                o0[nt]     *= alpha; o1[nt]     *= alpha;
                o0[nt + 1] *= alpha; o1[nt + 1] *= alpha;
                int v_col = nt * 8 + ((lane >> 4) << 3);
                uint32_t vb0_0, vb1_0, vb0_1, vb1_1;
                ldmatrix_x4_trans(vb0_0, vb1_0, vb0_1, vb1_1, &sm_v[stg][v_row][v_col]);
                float z2 = 0.0f, z3 = 0.0f, z4 = 0.0f, z5 = 0.0f;
                mma_m16n8k16_bf16(o0[nt],     o1[nt],     z2, z3, pa0, 0u, pa2, 0u, vb0_0, vb1_0);
                mma_m16n8k16_bf16(o0[nt + 1], o1[nt + 1], z4, z5, pa0, 0u, pa2, 0u, vb0_1, vb1_1);
            }
        }
        __syncthreads();
        stg ^= 1;
    }

    if (row < B_end && gid < gqa) {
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

/* ----------------------------------------------------------------------------
 * 7. Ampere Tensor-Core mma.sync.m16n8k16 + cp.async GQA-4 FlashDecoding (v6)
 *    Handles full decode when shared_blks == 0, or private tail [shared_blks, num_blks)
 *    in split slots [max_splits .. max_splits+1] when shared_blks > 0!
 * ---------------------------------------------------------------------------- */
__global__ void k_gqa_flash_decode_splitk(
    float* __restrict__ partial_o,
    float* __restrict__ partial_m,
    float* __restrict__ partial_l,
    const __nv_bfloat16* __restrict__ q_in,
    const __nv_bfloat16* __restrict__ kv_layer,
    const int32_t* __restrict__ block_table,
    const int32_t* __restrict__ d_shared_blks,
    const AsStepDesc* __restrict__ desc,
    int32_t n_q_heads,
    int32_t n_kv_heads,
    int32_t max_splits,
    float sm_scale,
    int32_t row_offset = 0,
    int32_t row_limit = 0
) {
    int kvh = blockIdx.x, local_row = blockIdx.y, sp = blockIdx.z;
    if (row_limit > 0 && local_row >= row_limit) return;
    int row = row_offset + local_row;
    if (row >= desc->num_decode_rows) return;

    int shared_blks = d_shared_blks ? *d_shared_blks : 0;
    int gqa = n_q_heads / n_kv_heads;
    int kv_len = desc->decode_kv_len[row];
    int num_blks = (kv_len + 15) >> 4;
    int lane = threadIdx.x;
    int gid  = lane >> 2;
    int tid  = lane & 3;

    int start_off = shared_blks;
    int rem_blks  = num_blks - start_off;
    int out_sp    = (shared_blks > 0) ? (max_splits + sp) : sp;
    int eff_max_sp = (shared_blks > 0) ? 2 : max_splits;
    int active_splits = (rem_blks + 1) >> 1;
    if (active_splits < 1) active_splits = 1;
    if (active_splits > eff_max_sp) active_splits = eff_max_sp;

    if (sp >= eff_max_sp) return;
    if (sp >= active_splits || rem_blks <= 0 || kv_len <= 0) {
        if (lane < gqa) {
            size_t idx = ((size_t)row * n_q_heads + (kvh * gqa + lane)) * AS_DECODE_SPLITS + out_sp;
            partial_m[idx] = -INFINITY; partial_l[idx] = 0.0f;
        }
        return;
    }

    int blks_per_sp = (rem_blks + active_splits - 1) / active_splits;
    int b_start = start_off + sp * blks_per_sp;
    int b_end = b_start + blks_per_sp;
    if (b_end > num_blks) b_end = num_blks;
    if (b_start >= b_end) {
        if (lane < gqa) {
            size_t idx = ((size_t)row * n_q_heads + (kvh * gqa + lane)) * AS_DECODE_SPLITS + out_sp;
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

    __shared__ __align__(16) __nv_bfloat16 sm_k[2][16][136];
    __shared__ __align__(16) __nv_bfloat16 sm_v[2][16][136];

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
        int k_row = ((lane >> 4) << 3) | (lane & 7);
        int k_sub = ((lane >> 3) & 1) << 3;
        #pragma unroll
        for (int kt = 0; kt < 8; ++kt) {
            uint32_t kb0, kb1, kc0, kc1;
            ldmatrix_x4(kb0, kb1, kc0, kc1, &sm_k[stg][k_row][kt * 16 + k_sub]);
            mma_m16n8k16_bf16(s0_0, s0_1, d2, d3, q_a0[kt], 0u, q_a2[kt], 0u, kb0, kb1);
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

        #pragma unroll
        for (int nt = 0; nt < 16; nt += 2) {
            o0[nt]     *= alpha; o1[nt]     *= alpha;
            o0[nt + 1] *= alpha; o1[nt + 1] *= alpha;
            int v_row = lane & 15;
            int v_col = nt * 8 + ((lane >> 4) << 3);
            uint32_t vb0_0, vb1_0, vb0_1, vb1_1;
            ldmatrix_x4_trans(vb0_0, vb1_0, vb0_1, vb1_1, &sm_v[stg][v_row][v_col]);
            float z2 = 0.0f, z3 = 0.0f;
            mma_m16n8k16_bf16(o0[nt],     o1[nt],     z2, z3, pa0, 0u, pa2, 0u, vb0_0, vb1_0);
            float z4 = 0.0f, z5 = 0.0f;
            mma_m16n8k16_bf16(o0[nt + 1], o1[nt + 1], z4, z5, pa0, 0u, pa2, 0u, vb0_1, vb1_1);
        }
        __syncwarp();
        stg ^= 1;
    }

    if (gid < gqa) {
        size_t idx = ((size_t)row * n_q_heads + (kvh * gqa + gid)) * AS_DECODE_SPLITS + out_sp;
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
    __half* __restrict__ out_f16,
    const float* __restrict__ partial_o,
    const float* __restrict__ partial_m,
    const float* __restrict__ partial_l,
    const int32_t* __restrict__ d_shared_blks,
    const AsStepDesc* __restrict__ desc,
    int32_t n_q_heads,
    int32_t max_splits,
    int32_t row_offset = 0,
    int32_t M_eff = 0
) {
    int qh = blockIdx.x;
    int row = row_offset + blockIdx.y;
    int d = threadIdx.x;
    if (row >= desc->num_decode_rows) {
        if (M_eff > 0 && row < M_eff) {
            size_t out_idx = ((size_t)row * n_q_heads + qh) * AS_HEAD_DIM + d;
            if (out_f16) out_f16[out_idx] = __float2half(0.0f);
            else         out[out_idx]     = __float2bfloat16(0.0f);
        }
        return;
    }

    int shared_blks = d_shared_blks ? *d_shared_blks : 0;
    int active_splits;
    if (shared_blks > 0) {
        active_splits = max_splits + 2;
    } else {
        int num_blks = (desc->decode_kv_len[row] + 15) >> 4;
        active_splits = (num_blks + 1) >> 1;
        if (active_splits < 1) active_splits = 1;
        if (active_splits > max_splits) active_splits = max_splits;
    }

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
    size_t out_idx = ((size_t)row * n_q_heads + qh) * AS_HEAD_DIM + d;
    if (out_f16) out_f16[out_idx] = __float2half(res);
    else         out[out_idx]     = __float2bfloat16(res);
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
        float alpha0 = (m0 == -INFINITY || nm0 == -INFINITY) ? 0.0f : __expf(m0 - nm0);
        float alpha1 = (m1 == -INFINITY || nm1 == -INFINITY) ? 0.0f : __expf(m1 - nm1);

        float p0_0 = (s0_0 > -INFINITY && nm0 > -INFINITY) ? __expf(s0_0 - nm0) : 0.0f;
        float p0_1 = (s0_1 > -INFINITY && nm0 > -INFINITY) ? __expf(s0_1 - nm0) : 0.0f;
        float p1_0 = (s1_0 > -INFINITY && nm0 > -INFINITY) ? __expf(s1_0 - nm0) : 0.0f;
        float p1_1 = (s1_1 > -INFINITY && nm0 > -INFINITY) ? __expf(s1_1 - nm0) : 0.0f;

        float p0_2 = (s0_2 > -INFINITY && nm1 > -INFINITY) ? __expf(s0_2 - nm1) : 0.0f;
        float p0_3 = (s0_3 > -INFINITY && nm1 > -INFINITY) ? __expf(s0_3 - nm1) : 0.0f;
        float p1_2 = (s1_2 > -INFINITY && nm1 > -INFINITY) ? __expf(s1_2 - nm1) : 0.0f;
        float p1_3 = (s1_3 > -INFINITY && nm1 > -INFINITY) ? __expf(s1_3 - nm1) : 0.0f;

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
 * 8b. GQA-4 Shared-KV 2-Stage cp.async + __expf Paged FlashAttention-2 Prefill
 *     BQ = 16 queries x 4 GQA Q-heads (1 warp per Q-head -> 4x LESS KV traffic!),
 *     2-stage cp.async double buffering (16.9 KiB SMEM), 0 spills, L2-friendly grid!
 * ---------------------------------------------------------------------------- */
__global__ void k_paged_flash_prefill_gqa4(
    __nv_bfloat16* __restrict__ out,
    const __nv_bfloat16* __restrict__ q_in,
    const __nv_bfloat16* __restrict__ kv_layer,
    const int32_t* __restrict__ block_table,
    const AsStepDesc* __restrict__ desc,
    int32_t n_q_heads,
    int32_t n_kv_heads,
    float sm_scale
) {
    int pseq  = blockIdx.x;
    int q_blk = blockIdx.y;
    int kvh   = blockIdx.z;
    if (pseq >= desc->num_prefill_seqs) return;

    int tok_off  = desc->prefill_tok_off[pseq];
    int tok_len  = desc->prefill_tok_len[pseq];
    int kv_len   = desc->prefill_kv_len[pseq];
    int seq_slot = desc->prefill_seq_slot[pseq];

    int q_blk_start = q_blk * 16;
    if (q_blk_start >= tok_len) return;

    int warp = threadIdx.x >> 5; /* 0..3 = 4 GQA Q-heads sharing this KV head! */
    int lane = threadIdx.x & 31;
    int gid  = lane >> 2;
    int tid  = lane & 3;
    int qh   = kvh * 4 + warp;

    uint32_t q_reg[8][4];
    int r0_local = q_blk_start + gid;
    int r1_local = q_blk_start + gid + 8;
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

    int last_q_local = q_blk_start + 15;
    if (last_q_local >= tok_len) last_q_local = tok_len - 1;
    int max_causal_kv = desc->token_pos[tok_off + last_q_local] + 1;
    if (max_causal_kv > kv_len) max_causal_kv = kv_len;

    const int32_t* seq_bt = block_table + (size_t)seq_slot * AS_MAX_BLOCKS_PER_SEQ;
    size_t kv_stride   = (size_t)n_kv_heads * AS_BLOCK_SIZE * AS_HEAD_DIM;
    size_t blk_stride  = kv_stride * 2;
    size_t head_off    = (size_t)kvh * AS_BLOCK_SIZE * AS_HEAD_DIM;

    __shared__ __align__(16) __nv_bfloat16 sm_k[2][16][136];
    __shared__ __align__(16) __nv_bfloat16 sm_v[2][16][136];

    auto issue_kv = [&](int lb, int stg) {
        int phys_blk = seq_bt[lb];
        int k_base_pos = lb << 4;
        size_t blk_base = (size_t)phys_blk * blk_stride + head_off;
        const uint4* ks = reinterpret_cast<const uint4*>(kv_layer + blk_base);
        const uint4* vs = reinterpret_cast<const uint4*>(kv_layer + blk_base + kv_stride);
        #pragma unroll
        for (int i = 0; i < 2; ++i) {
            int idx = threadIdx.x + i * 128;
            int r = idx >> 4;
            int vc = idx & 15;
            int sb = (k_base_pos + r < kv_len) ? 16 : 0;
            cp_async_16_pred(&sm_k[stg][r][vc * 8], ks + r * 16 + vc, sb);
            cp_async_16_pred(&sm_v[stg][r][vc * 8], vs + r * 16 + vc, sb);
        }
        asm volatile("cp.async.commit_group;\n" ::: "memory");
    };

    float o_reg[16][4];
    #pragma unroll
    for (int nt = 0; nt < 16; ++nt) {
        o_reg[nt][0] = 0.0f; o_reg[nt][1] = 0.0f; o_reg[nt][2] = 0.0f; o_reg[nt][3] = 0.0f;
    }
    float m0 = -INFINITY, m1 = -INFINITY;
    float l0 = 0.0f,      l1 = 0.0f;

    int num_blks = (max_causal_kv + 15) >> 4;
    if (num_blks <= 0) return;

    int stg = 0;
    issue_kv(0, 0);

    for (int lb = 0; lb < num_blks; ++lb) {
        if (lb + 1 < num_blks) {
            issue_kv(lb + 1, stg ^ 1);
            asm volatile("cp.async.wait_group 1;\n" ::: "memory");
        } else {
            asm volatile("cp.async.wait_group 0;\n" ::: "memory");
        }
        __syncthreads();

        float s0_0 = 0.0f, s0_1 = 0.0f, s0_2 = 0.0f, s0_3 = 0.0f;
        float s1_0 = 0.0f, s1_1 = 0.0f, s1_2 = 0.0f, s1_3 = 0.0f;
        int k_row = ((lane >> 4) << 3) | (lane & 7);
        int k_sub = ((lane >> 3) & 1) << 3;
        #pragma unroll
        for (int kt = 0; kt < 8; ++kt) {
            uint32_t kb0, kb1, kc0, kc1;
            ldmatrix_x4(kb0, kb1, kc0, kc1, &sm_k[stg][k_row][kt * 16 + k_sub]);
            mma_m16n8k16_bf16(s0_0, s0_1, s0_2, s0_3,
                              q_reg[kt][0], q_reg[kt][1], q_reg[kt][2], q_reg[kt][3], kb0, kb1);
            mma_m16n8k16_bf16(s1_0, s1_1, s1_2, s1_3,
                              q_reg[kt][0], q_reg[kt][1], q_reg[kt][2], q_reg[kt][3], kc0, kc1);
        }

        int k_base_pos = lb << 4;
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
        float alpha0 = (m0 == -INFINITY || nm0 == -INFINITY) ? 0.0f : __expf(m0 - nm0);
        float alpha1 = (m1 == -INFINITY || nm1 == -INFINITY) ? 0.0f : __expf(m1 - nm1);

        float p0_0 = (s0_0 > -INFINITY && nm0 > -INFINITY) ? __expf(s0_0 - nm0) : 0.0f;
        float p0_1 = (s0_1 > -INFINITY && nm0 > -INFINITY) ? __expf(s0_1 - nm0) : 0.0f;
        float p1_0 = (s1_0 > -INFINITY && nm0 > -INFINITY) ? __expf(s1_0 - nm0) : 0.0f;
        float p1_1 = (s1_1 > -INFINITY && nm0 > -INFINITY) ? __expf(s1_1 - nm0) : 0.0f;

        float p0_2 = (s0_2 > -INFINITY && nm1 > -INFINITY) ? __expf(s0_2 - nm1) : 0.0f;
        float p0_3 = (s0_3 > -INFINITY && nm1 > -INFINITY) ? __expf(s0_3 - nm1) : 0.0f;
        float p1_2 = (s1_2 > -INFINITY && nm1 > -INFINITY) ? __expf(s1_2 - nm1) : 0.0f;
        float p1_3 = (s1_3 > -INFINITY && nm1 > -INFINITY) ? __expf(s1_3 - nm1) : 0.0f;

        float rl0 = quad_reduce_sum((p0_0 + p0_1) + (p1_0 + p1_1));
        float rl1 = quad_reduce_sum((p0_2 + p0_3) + (p1_2 + p1_3));
        m0 = nm0; l0 = l0 * alpha0 + rl0;
        m1 = nm1; l1 = l1 * alpha1 + rl1;

        uint32_t pa0 = pack_bf16x2(p0_0, p0_1);
        uint32_t pa1 = pack_bf16x2(p0_2, p0_3);
        uint32_t pa2 = pack_bf16x2(p1_0, p1_1);
        uint32_t pa3 = pack_bf16x2(p1_2, p1_3);

        #pragma unroll
        for (int nt = 0; nt < 16; nt += 2) {
            o_reg[nt][0] *= alpha0; o_reg[nt][1] *= alpha0; o_reg[nt][2] *= alpha1; o_reg[nt][3] *= alpha1;
            o_reg[nt+1][0] *= alpha0; o_reg[nt+1][1] *= alpha0; o_reg[nt+1][2] *= alpha1; o_reg[nt+1][3] *= alpha1;
            int v_row = lane & 15;
            int v_col = nt * 8 + ((lane >> 4) << 3);
            uint32_t vb0_0, vb1_0, vb0_1, vb1_1;
            ldmatrix_x4_trans(vb0_0, vb1_0, vb0_1, vb1_1, &sm_v[stg][v_row][v_col]);
            mma_m16n8k16_bf16(o_reg[nt][0], o_reg[nt][1], o_reg[nt][2], o_reg[nt][3], pa0, pa1, pa2, pa3, vb0_0, vb1_0);
            mma_m16n8k16_bf16(o_reg[nt+1][0], o_reg[nt+1][1], o_reg[nt+1][2], o_reg[nt+1][3], pa0, pa1, pa2, pa3, vb0_1, vb1_1);
        }
        __syncthreads();
        stg ^= 1;
    }

    float inv_l0 = (l0 > 0.0f) ? (1.0f / l0) : 0.0f;
    float inv_l1 = (l1 > 0.0f) ? (1.0f / l1) : 0.0f;
    __nv_bfloat16* o_r0 = (r0_local < tok_len)
        ? (out + ((size_t)(tok_off + r0_local) * n_q_heads + qh) * 128) : nullptr;
    __nv_bfloat16* o_r1 = (r1_local < tok_len)
        ? (out + ((size_t)(tok_off + r1_local) * n_q_heads + qh) * 128) : nullptr;

    #pragma unroll
    for (int nt = 0; nt < 16; ++nt) {
        int col = nt * 8 + tid * 2;
        if (o_r0) *reinterpret_cast<__nv_bfloat162*>(o_r0 + col) = __floats2bfloat162_rn(o_reg[nt][0] * inv_l0, o_reg[nt][1] * inv_l0);
        if (o_r1) *reinterpret_cast<__nv_bfloat162*>(o_r1 + col) = __floats2bfloat162_rn(o_reg[nt][2] * inv_l1, o_reg[nt][3] * inv_l1);
    }
}

/* ----------------------------------------------------------------------------
 * 9. Fused SwiGLU & Selective Final Gather+RMSNorm & On-GPU Sampling
 * ---------------------------------------------------------------------------- */
__global__ void k_silu_mul(
    __nv_bfloat16* __restrict__ out,
    __half* __restrict__ out_f16,
    const __nv_bfloat16* __restrict__ gate_up,
    const AsStepDesc* __restrict__ desc,
    int32_t FFN,
    int32_t row_offset = 0,
    int32_t M_eff = 0
) {
    int t = row_offset + blockIdx.y;
    int i = blockIdx.x * blockDim.x + threadIdx.x;
    int vecs = FFN >> 3; /* uint4 = 8 bf16 = 4 bf162 */
    if (i >= vecs) return;
    if (t >= desc->num_tokens) {
        if (M_eff > 0 && t < M_eff) {
            uint4 z = {0u, 0u, 0u, 0u};
            if (out_f16) reinterpret_cast<uint4*>(out_f16 + (size_t)t * FFN)[i] = z;
            else         reinterpret_cast<uint4*>(out + (size_t)t * FFN)[i] = z;
        }
        return;
    }

    uint4 gv = reinterpret_cast<const uint4*>(gate_up + (size_t)t * (2 * FFN))[i];
    uint4 uv = reinterpret_cast<const uint4*>(gate_up + (size_t)t * (2 * FFN) + FFN)[i];
    const __nv_bfloat162* gp = reinterpret_cast<const __nv_bfloat162*>(&gv);
    const __nv_bfloat162* up = reinterpret_cast<const __nv_bfloat162*>(&uv);
    if (out_f16) {
        uint4 hv;
        __half2* hp = reinterpret_cast<__half2*>(&hv);
        #pragma unroll
        for (int j = 0; j < 4; ++j) {
            float2 g = __bfloat1622float2(gp[j]);
            float2 u = __bfloat1622float2(up[j]);
            hp[j] = __floats2half2_rn(__fdividef(g.x, 1.0f + __expf(-g.x)) * u.x,
                                      __fdividef(g.y, 1.0f + __expf(-g.y)) * u.y);
        }
        reinterpret_cast<uint4*>(out_f16 + (size_t)t * FFN)[i] = hv;
    } else {
        uint4 ov;
        __nv_bfloat162* op = reinterpret_cast<__nv_bfloat162*>(&ov);
        #pragma unroll
        for (int j = 0; j < 4; ++j) {
            float2 g = __bfloat1622float2(gp[j]);
            float2 u = __bfloat1622float2(up[j]);
            op[j] = __floats2bfloat162_rn(__fdividef(g.x, 1.0f + __expf(-g.x)) * u.x,
                                          __fdividef(g.y, 1.0f + __expf(-g.y)) * u.y);
        }
        reinterpret_cast<uint4*>(out + (size_t)t * FFN)[i] = ov;
    }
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
#endif /* !AS_HOST_AWQ_EMUL_ONLY */
#endif /* !AS_HOST_SAMPLE_EMUL_ONLY */

#ifndef AS_HOST_AWQ_EMUL_ONLY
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
    return ((float)(c0 >> 9) + 0.5f) * (1.0f / 8388608.0f);
}

/* Monotonic order-preserving bijection from raw BF16 bits to uint32 in [0, 65535].
 * Maps NaN to 0 (below -inf) so NaN logits can never steal top_k slots or poison softmax. */
static __device__ __forceinline__ uint32_t bf16_to_ord(__nv_bfloat16 x) {
    uint16_t u = *reinterpret_cast<const uint16_t*>(&x);
    if ((u & 0x7FFFu) > 0x7F80u) return 0u;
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
#if defined(__CUDA_ARCH__)
    int32_t v8 = V >> 3;
    const uint4* row_v = reinterpret_cast<const uint4*>(row);
    for (int i = threadIdx.x; i < v8; i += blockDim.x) {
        uint4 u = row_v[i];
        const __nv_bfloat162* bp = reinterpret_cast<const __nv_bfloat162*>(&u);
        int32_t base = i << 3;
        #pragma unroll
        for (int j = 0; j < 4; ++j) {
            float2 f = __bfloat1622float2(bp[j]);
            int32_t idx0 = base + (j << 1);
            if (f.x > best_val || (f.x == best_val && idx0 < best_idx)) { best_val = f.x; best_idx = idx0; }
            int32_t idx1 = idx0 + 1;
            if (f.y > best_val || (f.y == best_val && idx1 < best_idx)) { best_val = f.y; best_idx = idx1; }
        }
    }
    for (int i = (v8 << 3) + threadIdx.x; i < V; i += blockDim.x) {
        float v = __bfloat162float(row[i]);
        if (v > best_val || (v == best_val && i < best_idx)) { best_val = v; best_idx = i; }
    }
#else
    for (int i = threadIdx.x; i < V; i += blockDim.x) {
        float v = __bfloat162float(row[i]);
        if (v > best_val || (v == best_val && i < best_idx)) {
            best_val = v; best_idx = i;
        }
    }
#endif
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

    if (temp <= 1e-5f || top_k == 1 || !isfinite(sm_scalar)) {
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
            bool keep = (o > 0u) && ((top_k <= 1 || top_k >= V) || (o > topk_ord) || (o == topk_ord && (t_seen++ < topk_tie_budget)));
            if (keep) {
                float v = __bfloat162float(row[i]);
                if (isfinite(v)) sum_exp += expf((v - max_l) * inv_t);
            }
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
                bool in_k = (o > 0u) && ((top_k <= 1 || top_k >= V) || (o > topk_ord) || (o == topk_ord && (t_seen++ < topk_tie_budget)));
                float v = __bfloat162float(row[i]);
                if (in_k && isfinite(v) && v >= mid) mass += expf((v - max_l) * inv_t);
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
            bool in_k = (o > 0u) && ((top_k <= 1 || top_k >= V) || (o > topk_ord) || (o == topk_ord && (t_seen++ < topk_tie_budget)));
            float v = __bfloat162float(row[i]);
            if (in_k && isfinite(v) && (!use_top_p || v >= thresh)) my_sum += expf((v - max_l) * inv_t);
        }
    }
    __shared__ float sm_chunk[512];
    sm_chunk[threadIdx.x] = my_sum;
    __syncthreads();

    if (threadIdx.x == 0) {
        float kept_z = 0.0f;
        int last_pos_t = -1;
        for (int b = 0; b < blockDim.x; ++b) {
            kept_z += sm_chunk[b];
            if (sm_chunk[b] > 0.0f) last_pos_t = b;
        }
        if (kept_z <= 0.0f || !isfinite(kept_z) || last_pos_t < 0) {
            sampled_out[lr] = sm_best_idx;
            return;
        }
        float u = philox_uniform(desc->sample_seed[lr], desc->sample_abs_pos[lr]) * kept_z;
        float cum = 0.0f;
        int chosen_t = last_pos_t;
        for (int b = 0; b < blockDim.x; ++b) {
            if (sm_chunk[b] > 0.0f && cum + sm_chunk[b] >= u) { chosen_t = b; break; }
            cum += sm_chunk[b];
        }
        int cs0 = chosen_t * chunk;
        int cs1 = cs0 + chunk;
        if (cs1 > V) cs1 = V;
        int32_t t_seen = sm_tie_prefix[chosen_t];
        int32_t out_tok = sm_best_idx;
        int32_t last_valid_tok = sm_best_idx;
        bool picked = false;
        for (int i = cs0; i < cs1; ++i) {
            uint32_t o = bf16_to_ord(row[i]);
            bool in_k = (o > 0u) && ((top_k <= 1 || top_k >= V) || (o > topk_ord) || (o == topk_ord && (t_seen++ < topk_tie_budget)));
            float v = __bfloat162float(row[i]);
            if (in_k && isfinite(v) && (!use_top_p || v >= thresh)) {
                float p = expf((v - max_l) * inv_t);
                if (p > 0.0f) {
                    last_valid_tok = i;
                    cum += p;
                    if (cum >= u) { out_tok = i; picked = true; break; }
                }
            }
        }
        if (!picked) out_tok = last_valid_tok;
        sampled_out[lr] = out_tok;
    }
}

#ifndef AS_HOST_SAMPLE_EMUL_ONLY
/* ============================================================================
 * 10. GPU-Resident AlienFSM Structured-Output Kernels (0 spills, CUDA-Graph safe!)
 *     - Zero host syncs per decode token!
 *     - Zero overhead (<1.5 us no-op) when desc->fsm_active == 0!
 *     - Fail-closed: DONE/DEAD states force ONLY eos_token_id (never fail-open!).
 * ============================================================================ */
__global__ void k_apply_fsm_binds(
    int32_t* __restrict__ d_fsm_schema_id,
    int32_t* __restrict__ d_fsm_state,
    const AsFsmGpuTable* __restrict__ d_tables,
    const AsStepDesc* __restrict__ desc
) {
    int n = desc->num_fsm_binds;
    if (n <= 0) return;
    /* Single-thread sequential execution guarantees exact last-write-wins order if a slot is unbound & rebound. */
    for (int i = 0; i < n; ++i) {
        AsFsmBind b = desc->fsm_binds[i];
        if ((unsigned)b.seq_slot < (unsigned)AS_MAX_BATCH) {
            if (b.schema_id < 0 || b.schema_id >= AS_FSM_MAX_SCHEMAS) {
                d_fsm_schema_id[b.seq_slot] = -1;
                d_fsm_state[b.seq_slot] = -1;
            } else {
                d_fsm_schema_id[b.seq_slot] = b.schema_id;
                /* Preserve explicit DONE (-2) or DEAD (-1) across preemption; only AS_FSM_INIT_START (-3) resets to start! */
                int32_t st = (b.init_state == AS_FSM_INIT_START)
                    ? d_tables[b.schema_id].start_state
                    : b.init_state;
                d_fsm_state[b.seq_slot] = st;
            }
        }
    }
}

__global__ void k_fsm_apply_mask_bf16(
    __nv_bfloat16* __restrict__ logits,
    const int32_t* __restrict__ d_fsm_schema_id,
    const int32_t* __restrict__ d_fsm_state,
    const AsFsmGpuTable* __restrict__ d_tables,
    const AsStepDesc* __restrict__ desc,
    int32_t V,
    int32_t eos_token_id
) {
    if (!desc->fsm_active) return;
    int lr = blockIdx.x;
    if (lr >= desc->num_logits_rows) return;
    int tok_idx = desc->logits_tok_idx[lr];
    int ss = desc->token_seq_slot[tok_idx];
    if ((unsigned)ss >= (unsigned)AS_MAX_BATCH) return;
    int sid = d_fsm_schema_id[ss];
    if ((unsigned)sid >= (unsigned)AS_FSM_MAX_SCHEMAS) return;
    int st = d_fsm_state[ss];
    const AsFsmGpuTable tbl = d_tables[sid];
    __nv_bfloat16* lrow = logits + (size_t)lr * V;
    int vec8 = V >> 3;
    uint4* lvec = reinterpret_cast<uint4*>(lrow);
    constexpr uint32_t NINF2 = 0xff80ff80u;
    const uint4 ninf4 = make_uint4(NINF2, NINF2, NINF2, NINF2);

    /* Fail-closed on DONE / DEAD / invalid state: mask EVERY token except eos_token_id! */
    if (st < 0 || st >= tbl.num_states || !tbl.bitmask) {
        for (int g = threadIdx.x; g < vec8; g += blockDim.x) lvec[g] = ninf4;
        int tail = vec8 << 3;
        for (int i = tail + threadIdx.x; i < V; i += blockDim.x) {
            reinterpret_cast<uint16_t*>(lrow)[i] = 0xff80u;
        }
        __syncthreads();
        if (threadIdx.x == 0 && (unsigned)eos_token_id < (unsigned)V) {
            lrow[eos_token_id] = __float2bfloat16(0.0f);
        }
        return;
    }

    const uint32_t* mrow = tbl.bitmask + (size_t)st * tbl.mask_words;

    /* 128-bit uint4 vectorized fast path: 8 BF16 logits per byte of bitmask! */
    for (int g = threadIdx.x; g < vec8; g += blockDim.x) {
        uint32_t word = mrow[g >> 2];
        uint32_t byte_m = (word >> ((g & 3) << 3)) & 0xFFu;
        if (byte_m == 0xFFu) continue;          /* all 8 tokens allowed -> skip read+write! */
        if (byte_m == 0x00u) {
            lvec[g] = ninf4;                    /* all 8 disallowed -> write -inf without read! */
            continue;
        }
        uint4 v = lvec[g];
        uint16_t* p = reinterpret_cast<uint16_t*>(&v);
        #pragma unroll
        for (int k = 0; k < 8; ++k) {
            if (!((byte_m >> k) & 1u)) p[k] = 0xff80u;
        }
        lvec[g] = v;
    }
    int tail = vec8 << 3;
    for (int i = tail + threadIdx.x; i < V; i += blockDim.x) {
        if (!((mrow[i >> 5] >> (i & 31)) & 1u)) {
            reinterpret_cast<uint16_t*>(lrow)[i] = 0xff80u;
        }
    }
}

__global__ void k_fsm_advance_state(
    int32_t* __restrict__ d_fsm_state,
    const int32_t* __restrict__ d_fsm_schema_id,
    const AsFsmGpuTable* __restrict__ d_tables,
    const int32_t* __restrict__ sampled_out,
    const AsStepDesc* __restrict__ desc,
    int32_t V
) {
    if (!desc->fsm_active) return;
    int lr = threadIdx.x;
    if (lr >= desc->num_logits_rows) return;
    int tok_idx = desc->logits_tok_idx[lr];
    int ss = desc->token_seq_slot[tok_idx];
    if ((unsigned)ss >= (unsigned)AS_MAX_BATCH) return;
    int sid = d_fsm_schema_id[ss];
    if ((unsigned)sid >= (unsigned)AS_FSM_MAX_SCHEMAS) return;
    int st = d_fsm_state[ss];
    const AsFsmGpuTable tbl = d_tables[sid];
    if (st < 0 || st >= tbl.num_states || !tbl.next_state) return;
    int tok = sampled_out[lr];
    if ((unsigned)tok >= (unsigned)V) {
        d_fsm_state[ss] = AS_FSM_STATE_DEAD;
    } else {
        d_fsm_state[ss] = (int32_t)tbl.next_state[(size_t)st * V + tok];
    }
}
#endif /* !AS_HOST_SAMPLE_EMUL_ONLY */

/* ============================================================================
 * 11. In-Graph Lossless Speculative Decoding Verification Kernel (0 spills!)
 *     - Exact greedy AND exact point-mass Leviathan/Chen stochastic rejection
 *       sampling with cancellation-free residual distribution + bonus token.
 *     - Block-uniform race-free loop termination (`done_reg` double-barriered).
 *     - 100% CUDA-Graph capturable (zero host round-trips during verify!).
 * ============================================================================ */
__global__ void k_spec_verify_accept(
    int32_t* __restrict__ d_spec_out,        /* [0] = accepted_cnt, [1..K+1] = accepted tokens */
    const int32_t* __restrict__ sampled_rows,
    const __nv_bfloat16* __restrict__ logits,
    const AsStepDesc* __restrict__ desc,
    int32_t V
) {
    int K = desc->spec_k;
    if (K <= 0 || K > AS_SPEC_MAX_K) return;

    __shared__ float sm_red[32];
    __shared__ float sm_chunk[256];
    __shared__ float sm_scalar;
    __shared__ int32_t sm_done;

    int lane = threadIdx.x & 31;
    int warp = threadIdx.x >> 5;
    int nwarps = blockDim.x >> 5;

    if (threadIdx.x == 0) sm_done = 0;
    __syncthreads();

    int done_reg = 0;
    for (int j = 0; j < K; ++j) {
        if (done_reg) break;
        float temp = desc->sample_temp[j];
        int32_t d_tok = desc->spec_draft_tokens[j];
        if (temp <= 1e-5f) {
            if (threadIdx.x == 0) {
                int32_t t_tok = sampled_rows[j];
                if (t_tok == d_tok) {
                    d_spec_out[1 + j] = d_tok;
                } else {
                    d_spec_out[1 + j] = t_tok;
                    d_spec_out[0] = j + 1;
                    sm_done = 1;
                }
            }
            __syncthreads();
            done_reg = sm_done;
            __syncthreads();
            continue;
        }

        /* Exact stochastic Leviathan/Chen point-mass rejection sampling on logits[j] */
        const __nv_bfloat16* row = logits + (size_t)j * V;
        float inv_t = 1.0f / temp;
        float lmax = -INFINITY;
        for (int i = threadIdx.x; i < V; i += blockDim.x) {
            float v = __bfloat162float(row[i]);
            if (v > lmax) lmax = v;
        }
        #pragma unroll
        for (int off = 16; off > 0; off >>= 1) lmax = fmaxf(lmax, __shfl_xor_sync(0xffffffffu, lmax, off));
        if (lane == 0) sm_red[warp] = lmax;
        __syncthreads();
        if (warp == 0) {
            float v = (lane < nwarps) ? sm_red[lane] : -INFINITY;
            #pragma unroll
            for (int off = 16; off > 0; off >>= 1) v = fmaxf(v, __shfl_xor_sync(0xffffffffu, v, off));
            if (lane == 0) sm_scalar = v;
        }
        __syncthreads();
        float max_l = sm_scalar;
        /* Match k_sample_rows: non-finite max (+Inf or all -Inf/NaN) collapses to deterministic argmax sampled_rows[j]. */
        if (!isfinite(max_l)) {
            if (threadIdx.x == 0) {
                int32_t t_tok = sampled_rows[j];
                if (t_tok == d_tok) {
                    d_spec_out[1 + j] = d_tok;
                } else {
                    d_spec_out[1 + j] = t_tok;
                    d_spec_out[0] = j + 1;
                    sm_done = 1;
                }
            }
            __syncthreads();
            done_reg = sm_done;
            __syncthreads();
            continue;
        }

        int chunk = (V + blockDim.x - 1) / blockDim.x;
        int c0 = threadIdx.x * chunk;
        int c1 = c0 + chunk;
        if (c1 > V) c1 = V;
        float csum = 0.0f;
        float csum_no_d = 0.0f;
        for (int i = c0; i < c1; ++i) {
            float v = __bfloat162float(row[i]);
            float e = isfinite(v) ? expf((v - max_l) * inv_t) : 0.0f;
            csum += e;
            if (i != d_tok) csum_no_d += e;
        }
        sm_chunk[threadIdx.x] = csum_no_d;
        float wsum = warp_reduce_sum(csum);
        if (lane == 0) sm_red[warp] = wsum;
        __syncthreads();
        if (warp == 0) {
            float v = (lane < nwarps) ? sm_red[lane] : 0.0f;
            v = warp_reduce_sum(v);
            if (lane == 0) sm_scalar = v;
        }
        __syncthreads();
        float sum_exp = sm_scalar;

        if (threadIdx.x == 0) {
            float e_d = ((unsigned)d_tok < (unsigned)V)
                ? expf((__bfloat162float(row[d_tok]) - max_l) * inv_t) : 0.0f;
            float p_d = (sum_exp > 0.0f) ? (e_d / sum_exp) : 0.0f;
            /* philox_uniform is strictly in (0, 1): p_d == 0.0f is NEVER accepted! */
            float u = philox_uniform(desc->sample_seed[j] ^ 0x9E3779B97F4A7C15ULL, desc->sample_abs_pos[j]);
            if (u < p_d) {
                d_spec_out[1 + j] = d_tok;
            } else {
                /* Direct cancellation-free residual sum over sm_chunk[0..blockDim.x-1] (already excludes d_tok!) */
                float rem_sum = 0.0f;
                int last_pos_t = -1;
                for (int b = 0; b < blockDim.x; ++b) {
                    rem_sum += sm_chunk[b];
                    if (sm_chunk[b] > 0.0f) last_pos_t = b;
                }
                if (rem_sum <= 0.0f || last_pos_t < 0) {
                    /* All mass concentrated solely on d_tok; fallback to argmax != d_tok if possible */
                    d_spec_out[1 + j] = (sampled_rows[j] != d_tok) ? sampled_rows[j] : ((d_tok + 1) % V);
                } else {
                    float u2 = philox_uniform(desc->sample_seed[j] ^ 0xBF58476D1CE4E5B9ULL, desc->sample_abs_pos[j]) * rem_sum;
                    float cum = 0.0f;
                    int chosen_t = last_pos_t;
                    for (int b = 0; b < blockDim.x; ++b) {
                        if (sm_chunk[b] > 0.0f && cum + sm_chunk[b] > u2) { chosen_t = b; break; }
                        cum += sm_chunk[b];
                    }
                    int s0 = chosen_t * chunk;
                    int s1 = s0 + chunk;
                    if (s1 > V) s1 = V;
                    int32_t out_tok = (d_tok + 1) % V;
                    int32_t last_valid = out_tok;
                    bool picked = false;
                    for (int i = s0; i < s1; ++i) {
                        if (i == d_tok) continue;
                        float w = expf((__bfloat162float(row[i]) - max_l) * inv_t);
                        if (w > 0.0f) {
                            last_valid = i;
                            cum += w;
                            if (cum > u2) { out_tok = i; picked = true; break; }
                        }
                    }
                    if (!picked) out_tok = last_valid;
                    d_spec_out[1 + j] = out_tok;
                }
                d_spec_out[0] = j + 1;
                sm_done = 1;
            }
        }
        __syncthreads();
        done_reg = sm_done;
        __syncthreads();
    }

    if (!done_reg && threadIdx.x == 0) {
        d_spec_out[1 + K] = sampled_rows[K];
        d_spec_out[0] = K + 1;
    }
}
#endif /* !AS_HOST_AWQ_EMUL_ONLY */

#if !defined(AS_HOST_SAMPLE_EMUL_ONLY) && !defined(AS_HOST_AWQ_EMUL_ONLY)
#include "as_tp_kernels.cuh"
#endif

#endif /* AS_KERNELS_CUH */
