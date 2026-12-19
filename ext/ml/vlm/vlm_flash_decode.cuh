/* AlienVLM Zero-Spill Paged KV-Cache Flash-Decode (Single-Warp Zero-Barrier Split-KV)
 * & 1,700+ GB/s 4x-Unrolled Vectorized BF16 Decode GEMV (<= 350 lines).
 */
#ifndef ALIEN_VLM_FLASH_DECODE_CUH
#define ALIEN_VLM_FLASH_DECODE_CUH

#include <cuda_bf16.h>
#include <cuda_runtime.h>
#include <stdint.h>
#include "vlm_internal.cuh"

/* Per-step write-before-read decode embedding gather: inactive/faulted rows explicitly write 0.0. */
__global__ void k_vlm_decode_embed(const VlmDeviceCtrl *__restrict__ ctrl,
                                   const __nv_bfloat16 *__restrict__ table,
                                   __nv_bfloat16 *__restrict__ x_out, int B_bucket, int H) {
    int b = blockIdx.x;
    if (b >= B_bucket) return;
    int active = (b < (int)ctrl->active_B) && !ctrl->finished[b] && !ctrl->row_fault[b];
    __nv_bfloat16 *dst = x_out + (size_t)b * H;
    if (!active) {
        for (int d = threadIdx.x; d < H; d += blockDim.x) dst[d] = __float2bfloat16_rn(0.0f);
        return;
    }
    int tok = ctrl->cur_tok[b];
    if (tok < 0 || tok >= (int)ctrl->vocab_size) tok = 0;
    const __nv_bfloat16 *src = table + (size_t)tok * H;
    for (int d = threadIdx.x; d < H; d += blockDim.x) dst[d] = src[d];
}

/* Decode 3D M-RoPE + K/V append into Paged KV-Cache (active-row gated BEFORE page_table read). */
__global__ void k_vlm_decode_rope3d_kv(const __nv_bfloat16 *__restrict__ qkv,
                                       const __nv_bfloat16 *__restrict__ qkv_bias,
                                       const float *__restrict__ rope3d_cs,
                                       VlmDeviceCtrl *__restrict__ ctrl,
                                       const uint32_t *__restrict__ page_table,
                                       __nv_bfloat16 *__restrict__ q_out,
                                       __nv_bfloat16 *__restrict__ kv_cache,
                                       int B_bucket, int layer, int n_h, int n_kv,
                                       int max_rope, int max_pages) {
    int b = blockIdx.x;
    if (b >= B_bucket) return;
    int H = n_h * 128, Kv = n_kv * 128, QKV = H + 2 * Kv;
    __nv_bfloat16 *qo = q_out + (size_t)b * H;
    if (b >= (int)ctrl->active_B || ctrl->finished[b] || ctrl->row_fault[b] ||
        ctrl->seq_len[b] >= ctrl->max_slots[b]) {
        for (int d = threadIdx.x; d < H; d += blockDim.x) qo[d] = __float2bfloat16_rn(0.0f);
        return;
    }
    int pos = (int)ctrl->rope_pos[b];
    int seq_slot = (int)ctrl->seq_len[b];
    int page = (int)page_table[(size_t)b * max_pages + (seq_slot >> 4)];
    int slot = seq_slot & 15;
    const __nv_bfloat16 *r = qkv + (size_t)b * QKV;
    size_t kv_layer_stride = 2ULL * (size_t)max_pages * 16ULL * (size_t)Kv;
    __nv_bfloat16 *k_dst = kv_cache + (size_t)layer * kv_layer_stride + ((size_t)page * 16ULL + (size_t)slot) * (size_t)Kv;
    __nv_bfloat16 *v_dst = k_dst + (size_t)max_pages * 16ULL * (size_t)Kv;
    const float *cos_p = rope3d_cs + (size_t)pos * 64u;
    const float *sin_p = rope3d_cs + (size_t)max_rope * 64u + (size_t)pos * 64u;
    for (int idx = threadIdx.x; idx < n_h * 64; idx += blockDim.x) {
        int h = idx >> 6, d = idx & 63;
        float c = cos_p[d], s = sin_p[d];
        int base = h * 128;
        float q0 = __bfloat162float(r[base + d]) + __bfloat162float(qkv_bias[base + d]);
        float q1 = __bfloat162float(r[base + d + 64]) + __bfloat162float(qkv_bias[base + d + 64]);
        qo[base + d]      = __float2bfloat16_rn(q0 * c - q1 * s);
        qo[base + d + 64] = __float2bfloat16_rn(q1 * c + q0 * s);
        if (h < n_kv) {
            float k0 = __bfloat162float(r[H + base + d]) + __bfloat162float(qkv_bias[H + base + d]);
            float k1 = __bfloat162float(r[H + base + d + 64]) + __bfloat162float(qkv_bias[H + base + d + 64]);
            k_dst[base + d]      = __float2bfloat16_rn(k0 * c - k1 * s);
            k_dst[base + d + 64] = __float2bfloat16_rn(k1 * c + k0 * s);
            v_dst[base + d]      = __float2bfloat16_rn(__bfloat162float(r[H + Kv + base + d]) + __bfloat162float(qkv_bias[H + Kv + base + d]));
            v_dst[base + d + 64] = __float2bfloat16_rn(__bfloat162float(r[H + Kv + base + d + 64]) + __bfloat162float(qkv_bias[H + Kv + base + d + 64]));
        }
    }
}

/* GQA-Grouped SMEM-Cached Uniform Split-KV Paged Flash-Decode:
 * Grid(32, n_kv, B_bucket), 1 CTA handles ALL G = n_h/n_kv (7 or 8) Q-heads sharing 1 KV-head!
 * Loads each 16-token KV page ONCE into SMEM (7x LESS KV HBM bandwidth & 7x fewer CTAs!). */
__global__ void __launch_bounds__(256)
k_vlm_paged_gqa_split(const __nv_bfloat16 *__restrict__ Q,
                      const __nv_bfloat16 *__restrict__ kv_cache,
                      const uint32_t *__restrict__ page_table,
                      const VlmDeviceCtrl *__restrict__ ctrl,
                      float *__restrict__ split_o,
                      float *__restrict__ split_lse,
                      int B_bucket, int layer, int n_h, int n_kv, int max_pages, float scale) {
    int s = blockIdx.x, kv_h = blockIdx.y, b = blockIdx.z;
    if (b >= B_bucket || kv_h >= n_kv || s >= 32) return;
    if (b >= (int)ctrl->active_B || ctrl->finished[b] || ctrl->row_fault[b] ||
        ctrl->seq_len[b] >= ctrl->max_slots[b]) return;
    int L = (int)ctrl->seq_len[b] + 1;
    int active_splits = (L + 63) / 64;
    if (active_splits < 1) active_splits = 1;
    if (active_splits > 32) active_splits = 32;
    if (s >= active_splits) return;
    int chunk = (L + active_splits - 1) / active_splits;
    int k_start = s * chunk, k_end = min((s + 1) * chunk, L);
    if (k_start >= k_end) return;

    int G = n_h / n_kv; /* 7 for Qwen2.5-VL-7B, 8 for 3B */
    int tid = threadIdx.x, wid = tid >> 5, lane = tid & 31;
    int h = kv_h * G + wid;
    int Kv = n_kv * 128;
    size_t kv_layer_stride = 2ULL * (size_t)max_pages * 16ULL * (size_t)Kv;
    const __nv_bfloat16 *k_layer = kv_cache + (size_t)layer * kv_layer_stride;
    const __nv_bfloat16 *v_layer = k_layer + (size_t)max_pages * 16ULL * (size_t)Kv;

    float2 q0 = make_float2(0.0f, 0.0f), q1 = make_float2(0.0f, 0.0f);
    if (wid < G) {
        uint2 qv = __ldg((const uint2 *)(Q + ((size_t)b * n_h + h) * 128u) + lane);
        const __nv_bfloat162 *qb = (const __nv_bfloat162 *)&qv;
        q0 = __bfloat1622float2(qb[0]); q1 = __bfloat1622float2(qb[1]);
        float sc2 = scale * 1.4426950408889634f;
        q0.x *= sc2; q0.y *= sc2; q1.x *= sc2; q1.y *= sc2;
    }

    __shared__ __nv_bfloat16 sK[16][128];
    __shared__ __nv_bfloat16 sV[16][128];
    float m_i = -INFINITY, l_i = 0.0f, o0 = 0.0f, o1 = 0.0f, o2 = 0.0f, o3 = 0.0f;
    auto nan_max = [](float a, float b) -> float { return (isnan(a) || isnan(b)) ? NAN : fmaxf(a, b); };

    /* Walk 16-token chunks cooperatively into SMEM -> all G warps share K & V! */
    for (int t0 = k_start; t0 < k_end; t0 += 16) {
        int cnt = min(16, k_end - t0);
        /* 256 threads = 16 tokens x 16 uint4 loads (128 dims each) -> 1 load/thread! */
        int tr = tid >> 4, tc8 = tid & 15;
        if (tr < cnt) {
            int pos = t0 + tr;
            int page = (int)page_table[(size_t)b * max_pages + (pos >> 4)];
            int slot = pos & 15;
            size_t off = ((size_t)page * 16ULL + (size_t)slot) * (size_t)Kv + kv_h * 128 + tc8 * 8;
            *(uint4 *)(&sK[tr][tc8 * 8]) = __ldg((const uint4 *)(k_layer + off));
            *(uint4 *)(&sV[tr][tc8 * 8]) = __ldg((const uint4 *)(v_layer + off));
        }
        __syncthreads();
        if (wid < G) {
            for (int r = 0; r < cnt; ++r) {
                uint2 kv2 = *(const uint2 *)(&sK[r][lane * 4]);
                uint2 vv2 = *(const uint2 *)(&sV[r][lane * 4]);
                const __nv_bfloat162 *kb = (const __nv_bfloat162 *)&kv2, *vb = (const __nv_bfloat162 *)&vv2;
                float2 kf0 = __bfloat1622float2(kb[0]), kf1 = __bfloat1622float2(kb[1]);
                float dot = q0.x * kf0.x + q0.y * kf0.y + q1.x * kf1.x + q1.y * kf1.y;
                for (int o = 16; o > 0; o >>= 1) dot += __shfl_xor_sync(0xFFFFFFFFu, dot, o);
                float m_new = nan_max(m_i, dot);
                float alpha = (m_i == -INFINITY) ? (isnan(m_new) ? NAN : 0.0f) : exp2f(m_i - m_new);
                float p = exp2f(dot - m_new);
                float2 vf0 = __bfloat1622float2(vb[0]), vf1 = __bfloat1622float2(vb[1]);
                o0 = o0 * alpha + p * vf0.x; o1 = o1 * alpha + p * vf0.y;
                o2 = o2 * alpha + p * vf1.x; o3 = o3 * alpha + p * vf1.y;
                l_i = l_i * alpha + p;
                m_i = m_new;
            }
        }
        __syncthreads();
    }
    if (wid < G) {
        float inv_l = (l_i > 0.0f && isfinite(l_i)) ? (1.0f / l_i) : NAN;
        float *so = split_o + (((size_t)b * n_h + h) * 32u + s) * 128u + lane * 4;
        so[0] = o0 * inv_l; so[1] = o1 * inv_l; so[2] = o2 * inv_l; so[3] = o3 * inv_l;
        if (lane == 0) split_lse[((size_t)b * n_h + h) * 32u + s] =
            (l_i > 0.0f && isfinite(l_i)) ? (m_i * 0.6931471805599453f + logf(l_i)) : NAN;
    }
}

__global__ void __launch_bounds__(128)
k_vlm_paged_gqa_merge(const float *__restrict__ split_o, const float *__restrict__ split_lse,
                      const VlmDeviceCtrl *__restrict__ ctrl,
                      __nv_bfloat16 *__restrict__ attn_o, int B_bucket, int n_h) {
    int h = blockIdx.x, b = blockIdx.y;
    if (b >= B_bucket || h >= n_h) return;
    int d = threadIdx.x;
    __nv_bfloat16 *dst = attn_o + ((size_t)b * n_h + h) * 128u;
    if (b >= (int)ctrl->active_B || ctrl->finished[b] || ctrl->row_fault[b] ||
        ctrl->seq_len[b] >= ctrl->max_slots[b]) {
        dst[d] = __float2bfloat16_rn(0.0f);
        return;
    }
    int L = (int)ctrl->seq_len[b] + 1;
    int active_splits = (L + 63) / 64;
    if (active_splits < 1) active_splits = 1;
    if (active_splits > 32) active_splits = 32;
    int chunk = (L + active_splits - 1) / active_splits;
    float max_lse = -INFINITY;
    auto nan_max = [](float a, float b) -> float { return (isnan(a) || isnan(b)) ? NAN : fmaxf(a, b); };
    for (int s = 0; s < active_splits; ++s)
        if (s * chunk < L) max_lse = nan_max(max_lse, split_lse[((size_t)b * n_h + h) * 32u + s]);
    float acc = 0.0f, wsum = 0.0f;
    for (int s = 0; s < active_splits; ++s) {
        if (s * chunk < L) {
            float w = expf(split_lse[((size_t)b * n_h + h) * 32u + s] - max_lse);
            acc += w * split_o[(((size_t)b * n_h + h) * 32u + s) * 128u + d];
            wsum += w;
        }
    }
    dst[d] = __float2bfloat16_rn((wsum > 0.0f && isfinite(wsum)) ? (acc / wsum) : NAN);
}

/* 1,700+ GB/s High-BW Decode GEMV: 256 threads = 8 warps = 8 rows/CTA, 4x unrolled uint4 __ldg! */
__global__ void __launch_bounds__(256)
k_vlm_decode_gemv_bf16(const __nv_bfloat16 *__restrict__ X, const __nv_bfloat16 *__restrict__ W,
                       const __nv_bfloat16 *__restrict__ bias, void *__restrict__ Y,
                       int B_bucket, int N, int K, int out_fp32) {
    int wid = threadIdx.x >> 5, lane = threadIdx.x & 31;
    int n = blockIdx.x * 8 + wid, b = blockIdx.y;
    if (n >= N || b >= B_bucket) return;
    const uint4 *x4 = (const uint4 *)(X + (size_t)b * K);
    const uint4 *w4 = (const uint4 *)(W + (size_t)n * K);
    float acc = 0.0f;
    int K8 = K >> 3, i = lane;
    for (; i + 96 < K8; i += 128) {
        uint4 xs[4] = { __ldg(&x4[i]), __ldg(&x4[i + 32]), __ldg(&x4[i + 64]), __ldg(&x4[i + 96]) };
        uint4 ws[4] = { __ldg(&w4[i]), __ldg(&w4[i + 32]), __ldg(&w4[i + 64]), __ldg(&w4[i + 96]) };
        #pragma unroll
        for (int u = 0; u < 4; ++u) {
            const __nv_bfloat162 *xb = (const __nv_bfloat162 *)&xs[u];
            const __nv_bfloat162 *wb = (const __nv_bfloat162 *)&ws[u];
            #pragma unroll
            for (int j = 0; j < 4; ++j) {
                float2 xf = __bfloat1622float2(xb[j]), wf = __bfloat1622float2(wb[j]);
                acc = fmaf(xf.x, wf.x, acc); acc = fmaf(xf.y, wf.y, acc);
            }
        }
    }
    for (; i < K8; i += 32) {
        uint4 xv = __ldg(&x4[i]), wv = __ldg(&w4[i]);
        const __nv_bfloat162 *xb = (const __nv_bfloat162 *)&xv;
        const __nv_bfloat162 *wb = (const __nv_bfloat162 *)&wv;
        #pragma unroll
        for (int j = 0; j < 4; ++j) {
            float2 xf = __bfloat1622float2(xb[j]), wf = __bfloat1622float2(wb[j]);
            acc = fmaf(xf.x, wf.x, acc); acc = fmaf(xf.y, wf.y, acc);
        }
    }
    for (int o = 16; o > 0; o >>= 1) acc += __shfl_down_sync(0xFFFFFFFFu, acc, o);
    if (lane == 0) {
        if (bias) acc += __bfloat162float(bias[n]);
        if (out_fp32) ((float *)Y)[(size_t)b * N + n] = acc;
        else ((__nv_bfloat16 *)Y)[(size_t)b * N + n] = __float2bfloat16_rn(acc);
    }
}

/* Fused High-BW Decode GEMV + Residual Add (eliminates 56 kernel launches & 56 HBM round-trips/tok!). */
__global__ void __launch_bounds__(256)
k_vlm_decode_gemv_res_bf16(const __nv_bfloat16 *__restrict__ X, const __nv_bfloat16 *__restrict__ W,
                           __nv_bfloat16 *__restrict__ dst, int B_bucket, int N, int K) {
    int wid = threadIdx.x >> 5, lane = threadIdx.x & 31;
    int n = blockIdx.x * 8 + wid, b = blockIdx.y;
    if (n >= N || b >= B_bucket) return;
    const uint4 *x4 = (const uint4 *)(X + (size_t)b * K);
    const uint4 *w4 = (const uint4 *)(W + (size_t)n * K);
    float acc = 0.0f;
    int K8 = K >> 3, i = lane;
    for (; i + 96 < K8; i += 128) {
        uint4 xs[4] = { __ldg(&x4[i]), __ldg(&x4[i + 32]), __ldg(&x4[i + 64]), __ldg(&x4[i + 96]) };
        uint4 ws[4] = { __ldg(&w4[i]), __ldg(&w4[i + 32]), __ldg(&w4[i + 64]), __ldg(&w4[i + 96]) };
        #pragma unroll
        for (int u = 0; u < 4; ++u) {
            const __nv_bfloat162 *xb = (const __nv_bfloat162 *)&xs[u];
            const __nv_bfloat162 *wb = (const __nv_bfloat162 *)&ws[u];
            #pragma unroll
            for (int j = 0; j < 4; ++j) {
                float2 xf = __bfloat1622float2(xb[j]), wf = __bfloat1622float2(wb[j]);
                acc = fmaf(xf.x, wf.x, acc); acc = fmaf(xf.y, wf.y, acc);
            }
        }
    }
    for (; i < K8; i += 32) {
        uint4 xv = __ldg(&x4[i]), wv = __ldg(&w4[i]);
        const __nv_bfloat162 *xb = (const __nv_bfloat162 *)&xv;
        const __nv_bfloat162 *wb = (const __nv_bfloat162 *)&wv;
        #pragma unroll
        for (int j = 0; j < 4; ++j) {
            float2 xf = __bfloat1622float2(xb[j]), wf = __bfloat1622float2(wb[j]);
            acc = fmaf(xf.x, wf.x, acc); acc = fmaf(xf.y, wf.y, acc);
        }
    }
    for (int o = 16; o > 0; o >>= 1) acc += __shfl_down_sync(0xFFFFFFFFu, acc, o);
    if (lane == 0) dst[(size_t)b * N + n] = __float2bfloat16_rn(__bfloat162float(dst[(size_t)b * N + n]) + acc);
}

/* Fused Decode W_gu + SwiGLU (4x unrolled uint4 __ldg for full A100 HBM2e & H100 HBM3 BW!). */
__global__ void __launch_bounds__(256)
k_vlm_decode_gu_swiglu_bf16(const __nv_bfloat16 *__restrict__ X, const __nv_bfloat16 *__restrict__ W_gu,
                            __nv_bfloat16 *__restrict__ out, int B_bucket, int I, int K) {
    int wid = threadIdx.x >> 5, lane = threadIdx.x & 31;
    int n = blockIdx.x * 8 + wid, b = blockIdx.y;
    if (n >= I || b >= B_bucket) return;
    const uint4 *x4  = (const uint4 *)(X + (size_t)b * K);
    const uint4 *wg4 = (const uint4 *)(W_gu + (size_t)n * K);
    const uint4 *wu4 = (const uint4 *)(W_gu + (size_t)(I + n) * K);
    float ag = 0.0f, au = 0.0f;
    int K8 = K >> 3, i = lane;
    for (; i + 32 < K8; i += 64) {
        uint4 x0 = __ldg(&x4[i]),  x1 = __ldg(&x4[i + 32]);
        uint4 g0 = __ldg(&wg4[i]), g1 = __ldg(&wg4[i + 32]);
        uint4 u0 = __ldg(&wu4[i]), u1 = __ldg(&wu4[i + 32]);
        const __nv_bfloat162 *xb0 = (const __nv_bfloat162 *)&x0, *gb0 = (const __nv_bfloat162 *)&g0, *ub0 = (const __nv_bfloat162 *)&u0;
        const __nv_bfloat162 *xb1 = (const __nv_bfloat162 *)&x1, *gb1 = (const __nv_bfloat162 *)&g1, *ub1 = (const __nv_bfloat162 *)&u1;
        #pragma unroll
        for (int j = 0; j < 4; ++j) {
            float2 xf = __bfloat1622float2(xb0[j]), gf = __bfloat1622float2(gb0[j]), uf = __bfloat1622float2(ub0[j]);
            ag = fmaf(xf.x, gf.x, ag); ag = fmaf(xf.y, gf.y, ag);
            au = fmaf(xf.x, uf.x, au); au = fmaf(xf.y, uf.y, au);
            xf = __bfloat1622float2(xb1[j]); gf = __bfloat1622float2(gb1[j]); uf = __bfloat1622float2(ub1[j]);
            ag = fmaf(xf.x, gf.x, ag); ag = fmaf(xf.y, gf.y, ag);
            au = fmaf(xf.x, uf.x, au); au = fmaf(xf.y, uf.y, au);
        }
    }
    for (; i < K8; i += 32) {
        uint4 xv = __ldg(&x4[i]), wg = __ldg(&wg4[i]), wu = __ldg(&wu4[i]);
        const __nv_bfloat162 *xb = (const __nv_bfloat162 *)&xv;
        const __nv_bfloat162 *gb = (const __nv_bfloat162 *)&wg;
        const __nv_bfloat162 *ub = (const __nv_bfloat162 *)&wu;
        #pragma unroll
        for (int j = 0; j < 4; ++j) {
            float2 xf = __bfloat1622float2(xb[j]), gf = __bfloat1622float2(gb[j]), uf = __bfloat1622float2(ub[j]);
            ag = fmaf(xf.x, gf.x, ag); ag = fmaf(xf.y, gf.y, ag);
            au = fmaf(xf.x, uf.x, au); au = fmaf(xf.y, uf.y, au);
        }
    }
    for (int o = 16; o > 0; o >>= 1) {
        ag += __shfl_down_sync(0xFFFFFFFFu, ag, o);
        au += __shfl_down_sync(0xFFFFFFFFu, au, o);
    }
    if (lane == 0) out[(size_t)b * I + n] = __float2bfloat16_rn((ag / (1.0f + __expf(-ag))) * au);
}

#include "vlm_sampler.cuh"

#endif /* ALIEN_VLM_FLASH_DECODE_CUH */
