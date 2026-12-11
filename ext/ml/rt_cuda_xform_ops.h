#ifndef ALIEN_ML_RT_CUDA_XFORM_OPS_H
#define ALIEN_ML_RT_CUDA_XFORM_OPS_H

#include "rt_common.h"

/* -------------------------------------------------------------------------
 * Built-in PTX 7.0 Fused Transformer Kernel Pack (sm_80 / sm_90, 0 spills)
 *
 * Every verb is stream-ordered on st->cu.stream, allocation-free and CUDA-Graph capturable
 * (warm up once before CGRAPH_BEGIN so the module is loaded outside capture).
 * Float tensors may be f32 or bf16 independently (math is f32); index tensors i32 or i64.
 * Pointer tokens are "<handle>" or "<handle>+<element offset>"; "0" means absent (optional).
 * Every access is bounds-checked against the slot; int shape arguments are capped at 2^30.
 * Exact elementwise aliases are supported, for example SOFTMAX y=x, XENT dlogits=logits,
 * BIAS_ACT y=x, CAST dst=src, and ROPE out_g=in_g with matching layout and stride.
 * Shifted writes and aliases with shared inputs (such as biases and optimizer state) are rejected.
 * XFORM_GEMM requires an output view disjoint from both input views.
 *
 *   XFORM_RMSNORM_FWD x w y inv_rms M D eps
 *   XFORM_RESIDUAL_RMSNORM_FWD x r rbias w xsum y inv_rms M D eps
 *       s = x + r + rbias[col]; xsum = s; y = s * rsqrt(mean(s^2) + eps) * w; inv_rms[row]
 *   XFORM_LAYERNORM_FWD x r rbias w b xsum y M D eps          (mean-centred, + b)
 *   XFORM_RMSNORM_BWD dy x w inv_rms dres dx dx2 dw M D accum_dw
 *       dx = inv*(w*dy - xh*mean(w*dy*xh)) + dres (dx2 = copy in a 2nd dtype); dw (+)= sum dy*xh
 *   XFORM_SOFTMAX_FWD x y R C scale causal Sq kv_len kv_add  (online max+sum, warp per row)
 *       valid j < L (L = C or *kv_len + kv_add); causal: j <= row % Sq + L - Sq
 *       NaN in the support propagates; a +Inf maximum retains the existing
 *       IEEE NaN result from +Inf - +Inf (not an extended one-hot definition).
 *   XFORM_SOFTMAX_BWD y dy dx R C scale                       dx = scale*y*(dy - sum(dy*y))
 *   XFORM_XENT_FWD_BWD logits targets loss dlogits N V ignore_index grad_scale
 *       one kernel: online log-sum-exp, loss[0] = mean NLL over non-ignored rows,
 *       dlogits = grad_scale*(softmax - onehot)/n_valid (0 on ignored rows; may alias logits)
 *   XFORM_BIAS_ACT x bias res y M N act     y = act(x + bias) + res; act 0 id,1 gelu,2 gelu-tanh,3 silu,4 relu
 *   XFORM_GELU_FWD x bias y M N approx      XFORM_GELU_BWD x bias dy dx dbias M N approx accum
 *   XFORM_ACT_BWD x bias dy dx dbias M N act accum
 *   XFORM_SWIGLU_FWD gate up y M F ld_in    y = silu(gate)*up (gate/up rows strided by ld_in)
 *   XFORM_SWIGLU_BWD gate up dy dgate dup M F ld_in ld_out
 *   XFORM_ROPE_FWD|BWD in0 in1 in2 out0 out1 out2 cos sin B S H Dh n_rot in_layout in_ld
 *                      out_layout out_ld pos_ptr pos_off
 *       NeoX RoPE fused with head-layout permutes (0 = BSHD token-major w/ stride ld, 1 = BHSD);
 *       up to 3 groups (q,k,v), groups < n_rot rotate; pos = s + pos_off + *pos_ptr
 *   XFORM_KV_APPEND qkv bias q_out kcache vcache cos sin pos_ptr B S H Hkv Dh max_seq ld rope
 *       in-place KV-cache append at GPU-resident position (+ fused qkv bias, RoPE, GQA)
 *   XFORM_DECODE_ATTN q kcache vcache out pos_ptr B S H Hkv Dh max_seq scale
 *       fused causal attention over the cache for decode (S = 1) and prefill (S > 1)
 *   XFORM_ATTN_FWD q k v o lse B H S Dh scale causal
 *   XFORM_ATTN_BWD q k v o do lse dsum dq dk dv B H S Dh scale causal
 *       fused flash-style training attention (head_dim 32): q/k/v/dq/dk/dv BHSD, o/do token-major
 *       [B,S,H*Dh] (no permute kernels), lse/dsum f32 [B*H*S]; replaces 2 BMM + softmax + permute (fwd)
 *       and 4 BMM + softmax_bwd + permute (bwd)
 *   XFORM_EMBED_FWD table ids pos_table out N D S ids_ld pos_ptr [V P]
 *   XFORM_EMBED_BWD dout ids dtable N D S ids_ld accum [V]
 *       V / P = table rows (omitted or 0: rows left in the slot after the offset)
 *   XFORM_POS_ADVANCE pos inc | XFORM_POS_SET pos value     GPU-resident decode position
 *   XFORM_OPT_BEGIN state lr b1 b2 | XFORM_GRAD_SUMSQ grad n state
 *   XFORM_ADAMW param grad m v shadow n state lr b1 b2 eps wd max_norm
 *       graph-safe AdamW (PyTorch foreach order) + clip_grad_norm + optional bf16 shadow copy
 *   XFORM_CAST src dst n | XFORM_ZERO dst n | XFORM_ARGMAX logits ids N V ids_ld pos_ptr wr_off
 *   XFORM_GEMM A B C batch M N K ta tb lda ldb ldc sA sB sC alpha beta
 *       row-major GEMM with offsets, strides and alpha/beta: matching f32/f16/bf16 or bf16 -> f32
 *   CUDA_BF16_GEMV x w y M N K             packed x[M,K] @ w[N,K]^T, M <= 8
 *       Single-row PTX, or shared cuBLAS for multiple rows when available.
 *   CUDA_RMS_NORM_RESIDUAL x r rbias w xsum y inv_rms M D eps   alias of XFORM_RESIDUAL_RMSNORM_FWD
 *   CUDA_BF16_GATE_UP_SWIGLU gate up y M F ld_in                alias of XFORM_SWIGLU_FWD
 *
 * Except for the hand-written fast kernel, RT_CUDA_XFORM_PTX is generated from the CUDA C reference in the
 * `#if 0` block (nvcc 12.8 -arch=sm_80 -ptx -O3, ".version" pinned to 7.0; verified with
 * ptxas -arch=sm_80 -v and -arch=sm_90 -v: 0 bytes spill stores/loads for every entry).
 * ------------------------------------------------------------------------- */

/* CUDA C reference source of RT_CUDA_XFORM_PTX (device-only build: the toolkit on the build host
 * ships no CUDA runtime headers, so a small shim cuda_runtime.h, reproduced after the source,
 * supplies launch built-ins, warp/atomic intrinsics as inline PTX, and libdevice math).

// Alien-ML fused Transformer kernel pack (CUDA C reference source for RT_CUDA_XFORM_PTX).
// All kernels: extern "C", no dynamic allocation, no host sync, CUDA-Graph capturable.
// Float tensors carry a runtime dtype bit (0 = f32, 1 = bf16); index tensors (0 = i32, 1 = i64).
// Math is always f32. Regenerate: nvcc -arch=sm_80 -ptx -O3 xform_ops.cu, then pin ".version 7.0".

#define XF_INF __int_as_float(0x7f800000)
#define XF_NAN __int_as_float(0x7fffffff)

typedef long long i64;

__device__ __forceinline__ float bf2f(unsigned short u) { return __uint_as_float(((unsigned)u) << 16); }
__device__ __forceinline__ unsigned short f2bf(float x) {
    unsigned short r;
    asm("cvt.rn.bf16.f32 %0, %1;" : "=h"(r) : "f"(x));
    return r;
}
__device__ __forceinline__ float ldf(const void *p, i64 i, int bf) {
    return bf ? bf2f(((const unsigned short *)p)[i]) : ((const float *)p)[i];
}
__device__ __forceinline__ void stf(void *p, i64 i, int bf, float v) {
    if (bf) ((unsigned short *)p)[i] = f2bf(v);
    else ((float *)p)[i] = v;
}
__device__ __forceinline__ i64 ldi(const void *p, i64 i, int is64) {
    return is64 ? ((const i64 *)p)[i] : (i64)((const int *)p)[i];
}
__device__ __forceinline__ int dtb(int dt, int bit) { return (dt >> bit) & 1; }

__device__ __forceinline__ float warp_sum(float v) {
#pragma unroll
    for (int o = 16; o > 0; o >>= 1) v += __shfl_xor_sync(0xffffffffu, v, o);
    return v;
}
// NaN-propagating maximum (unlike max.f32 / IEEE maxNum, which drops NaN).
__device__ __forceinline__ float fmax_nan(float a, float b) {
    float r;
    asm("max.NaN.f32 %0, %1, %2;" : "=f"(r) : "f"(a), "f"(b));
    return r;
}
__device__ __forceinline__ float warp_max(float v) {
#pragma unroll
    for (int o = 16; o > 0; o >>= 1) v = fmax_nan(v, __shfl_xor_sync(0xffffffffu, v, o));
    return v;
}

// Sum over the blockDim.x threads that share threadIdx.y (one "row group").
// Every thread of the block must call it the same number of times (contains __syncthreads
// when blockDim.x > 32). sh must hold blockDim.y * 32 floats.
__device__ __forceinline__ float row_sum(float v, float *sh) {
    v = warp_sum(v);
    if (blockDim.x == 32) return v;
    int lane = threadIdx.x & 31, w = threadIdx.x >> 5, nw = blockDim.x >> 5;
    float *rs = sh + threadIdx.y * 32;
    __syncthreads();
    if (lane == 0) rs[w] = v;
    __syncthreads();
    float t = (lane < nw) ? rs[lane] : 0.f;
    return warp_sum(t);
}

// Whole-block (1-D) reductions; sh must hold 32 floats. All threads must call.
__device__ __forceinline__ float block_sum(float v, float *sh) {
    v = warp_sum(v);
    int lane = threadIdx.x & 31, w = threadIdx.x >> 5, nw = (blockDim.x + 31) >> 5;
    __syncthreads();
    if (lane == 0) sh[w] = v;
    __syncthreads();
    float t = (lane < nw) ? sh[lane] : 0.f;
    return warp_sum(t);
}
__device__ __forceinline__ float block_max(float v, float *sh) {
    v = warp_max(v);
    int lane = threadIdx.x & 31, w = threadIdx.x >> 5, nw = (blockDim.x + 31) >> 5;
    __syncthreads();
    if (lane == 0) sh[w] = v;
    __syncthreads();
    float t = (lane < nw) ? sh[lane] : -XF_INF;
    return warp_max(t);
}

// Merge two online-softmax partial states (m, s): s is the sum of exp(x - m).
__device__ __forceinline__ void osm_merge(float &m, float &s, float m2, float s2) {
    float mn = fmax_nan(m, m2);
    float a = (m == -XF_INF) ? 0.f : s * expf(m - mn);
    float b = (m2 == -XF_INF) ? 0.f : s2 * expf(m2 - mn);
    m = mn;
    s = a + b;
}
__device__ __forceinline__ void osm_add(float &m, float &s, float v) {
    if (v == -XF_INF) return;
    if (v != v) { m = v; s = v; return; }
    if (v > m) { s = s * expf(m - v) + 1.f; m = v; }
    else s += expf(v - m);
}
__device__ __forceinline__ void warp_osm(float &m, float &s) {
#pragma unroll
    for (int o = 16; o > 0; o >>= 1) {
        float m2 = __shfl_xor_sync(0xffffffffu, m, o);
        float s2 = __shfl_xor_sync(0xffffffffu, s, o);
        osm_merge(m, s, m2, s2);
    }
}

// ---------------------------------------------------------------------------
// 1. Fused (residual-add +) RMSNorm / LayerNorm forward.
//    s = x (+ r) (+ rbias[col]);  xsum = s;  y = norm(s) * w (+ b);  inv_out[row] = 1/rms (or rstd)
//    Block = (TPR, RPB): TPR threads per row, each owning cols tx + k*TPR (k < 8) => D <= 8*TPR.
//    dt bits: 0 x, 1 r, 2 rbias, 3 w, 4 b, 5 xsum, 6 y.
// ---------------------------------------------------------------------------
extern "C" __global__ void alien_xf_norm_fwd(const void *x, const void *r, const void *rbias,
                                             const void *w, const void *b, void *xsum, void *y,
                                             float *inv_out, int M, int D, float eps, int dt, int ln) {
    __shared__ float sh[32 * 32];
    int row = blockIdx.x * blockDim.y + threadIdx.y;
    bool valid = row < M;
    i64 base = (i64)row * D;
    float v[8], wv[8], bv[8];
    float s1 = 0.f;
#pragma unroll
    for (int k = 0; k < 8; ++k) {
        int j = threadIdx.x + k * blockDim.x;
        float t = 0.f;
        wv[k] = 1.f;
        bv[k] = 0.f;
        if (valid && j < D) {
            t = ldf(x, base + j, dtb(dt, 0));
            if (r) t += ldf(r, base + j, dtb(dt, 1));
            if (rbias) t += ldf(rbias, j, dtb(dt, 2));
            if (xsum) stf(xsum, base + j, dtb(dt, 5), t);
            if (w) wv[k] = ldf(w, j, dtb(dt, 3));  // prefetched ahead of the reductions
            if (b) bv[k] = ldf(b, j, dtb(dt, 4));
        }
        v[k] = t;
        s1 += t;
    }
    float mean = 0.f;
    if (ln) mean = row_sum(s1, sh) / (float)D;
    float ss = 0.f;
#pragma unroll
    for (int k = 0; k < 8; ++k) {
        int j = threadIdx.x + k * blockDim.x;
        if (valid && j < D) { float c = v[k] - mean; ss += c * c; }
    }
    float tot = row_sum(ss, sh);
    float inv = rsqrtf(tot / (float)D + eps);
    if (valid && inv_out && threadIdx.x == 0) inv_out[row] = inv;
#pragma unroll
    for (int k = 0; k < 8; ++k) {
        int j = threadIdx.x + k * blockDim.x;
        if (valid && j < D) {
            float o = (v[k] - mean) * inv;
            if (w) o = o * wv[k];
            if (b) o = o + bv[k];
            stf(y, base + j, dtb(dt, 6), o);
        }
    }
}

// ---------------------------------------------------------------------------
// 2. RMSNorm backward (+ fused residual-grad add, + dGamma block reduction).
//    xh = x*inv; g = dy*w; dx = inv*(g - xh*mean(g*xh)) + dres; dx2 = dx (second dtype copy)
//    dw[j] += sum_rows dy*xh  (block-reduced in smem, one atomic per block per column)
//    Grid-stride over row groups; dt bits: 0 dy, 1 x, 2 w, 3 dres, 4 dx, 5 dx2.
// ---------------------------------------------------------------------------
extern "C" __global__ void alien_xf_rmsnorm_bwd(const void *dy, const void *x, const void *w,
                                                const float *inv, const void *dres, void *dx,
                                                void *dx2, float *dw, int M, int D, int dt) {
    __shared__ float sh[32 * 32];
    extern __shared__ float dsh[];  // [blockDim.y][8*blockDim.x] dGamma partials
    float acc[8];
#pragma unroll
    for (int k = 0; k < 8; ++k) acc[k] = 0.f;
    for (int row0 = blockIdx.x * blockDim.y; row0 < M; row0 += gridDim.x * blockDim.y) {
        int row = row0 + threadIdx.y;
        bool valid = row < M;
        i64 base = (i64)row * D;
        float ir = valid ? inv[row] : 0.f;
        float g[8], xh[8];
        float dot = 0.f;
#pragma unroll
        for (int k = 0; k < 8; ++k) {
            int j = threadIdx.x + k * blockDim.x;
            g[k] = 0.f;
            xh[k] = 0.f;
            if (valid && j < D) {
                float xv = ldf(x, base + j, dtb(dt, 1)) * ir;
                float dyv = ldf(dy, base + j, dtb(dt, 0));
                float gw = w ? dyv * ldf(w, j, dtb(dt, 2)) : dyv;
                acc[k] += dyv * xv;
                g[k] = gw;
                xh[k] = xv;
                dot += gw * xv;
            }
        }
        float mdot = row_sum(dot, sh) / (float)D;
#pragma unroll
        for (int k = 0; k < 8; ++k) {
            int j = threadIdx.x + k * blockDim.x;
            if (valid && j < D) {
                float o = ir * (g[k] - xh[k] * mdot);
                if (dres) o += ldf(dres, base + j, dtb(dt, 3));
                stf(dx, base + j, dtb(dt, 4), o);
                if (dx2) stf(dx2, base + j, dtb(dt, 5), o);
            }
        }
    }
    if (dw) {
        int span = 8 * blockDim.x;
#pragma unroll
        for (int k = 0; k < 8; ++k) dsh[threadIdx.y * span + threadIdx.x + k * blockDim.x] = acc[k];
        __syncthreads();
        if (threadIdx.y == 0) {
#pragma unroll
            for (int k = 0; k < 8; ++k) {
                int j = threadIdx.x + k * blockDim.x;
                if (j < D) {
                    float t = 0.f;
                    for (int yy = 0; yy < (int)blockDim.y; ++yy) t += dsh[yy * span + threadIdx.x + k * blockDim.x];
                    atomicAdd(dw + j, t);
                }
            }
        }
    }
}

// ---------------------------------------------------------------------------
// 3. Online softmax forward (warp per row): y = softmax(x*scale) with optional causal / length mask.
//    Valid cols j < L where L = C, or *kv_len + kv_add (clamped to [0, C]) when kv_len != 0.
//    causal: additionally j <= (row % Sq) + (L - Sq). Fully-masked rows produce zeros.
//    dt bits: 0 x, 1 y. y may alias x.
// ---------------------------------------------------------------------------
extern "C" __global__ void alien_xf_softmax_fwd(const void *x, void *y, i64 R, int C, float scale,
                                                int causal, int Sq, const int *kv_len, int kv_add, int dt) {
    i64 row = ((i64)blockIdx.x * blockDim.x + threadIdx.x) >> 5;
    int lane = threadIdx.x & 31;
    if (row >= R) return;
    int L = C;
    if (kv_len) { L = *kv_len + kv_add; L = L < 0 ? 0 : (L > C ? C : L); }
    int lim = L;
    if (causal) {
        int c = (int)(row % (i64)Sq) + (L - Sq) + 1;
        lim = c < lim ? c : lim;
        lim = lim < 0 ? 0 : lim;
    }
    i64 base = row * (i64)C;
    int bx = dtb(dt, 0), by = dtb(dt, 1);
    float m = -XF_INF, s = 0.f;
#pragma unroll 1
    for (int j = lane; j < lim; j += 32) osm_add(m, s, ldf(x, base + j, bx) * scale);
    warp_osm(m, s);
#pragma unroll 1
    for (int j = lane; j < C; j += 32) {
        float o = 0.f;
        if (j < lim && m != -XF_INF) {
            float v = ldf(x, base + j, bx) * scale;
            o = expf(v - m) / s;
        }
        stf(y, base + j, by, o);
    }
}

// 4. Softmax backward (warp per row): dx = scale * y * (dy - sum(dy*y)). dx may alias dy.
//    dt bits: 0 y, 1 dy, 2 dx.
extern "C" __global__ void alien_xf_softmax_bwd(const void *y, const void *dy, void *dx, i64 R, int C,
                                                float scale, int dt) {
    i64 row = ((i64)blockIdx.x * blockDim.x + threadIdx.x) >> 5;
    int lane = threadIdx.x & 31;
    if (row >= R) return;
    i64 base = row * (i64)C;
    float dot = 0.f;
#pragma unroll 2
    for (int j = lane; j < C; j += 32) dot += ldf(y, base + j, dtb(dt, 0)) * ldf(dy, base + j, dtb(dt, 1));
    dot = warp_sum(dot);
#pragma unroll 2
    for (int j = lane; j < C; j += 32) {
        float yv = ldf(y, base + j, dtb(dt, 0));
        float g = ldf(dy, base + j, dtb(dt, 1));
        stf(dx, base + j, dtb(dt, 2), scale * (yv * (g - dot)));
    }
}

// ---------------------------------------------------------------------------
// 5. Fused cross-entropy forward + backward (persistent blocks, block per row).
//    loss[0] += (lse - x[t]) / n_valid  (caller zeroes loss);  dlogits = gscale*(softmax - onehot)/n_valid
//    Rows with t == ignore get zero gradient and no loss. Out-of-range targets poison loss with NaN.
//    n_valid == 0 -> loss = NaN (PyTorch mean-over-empty semantics), dlogits = 0.
//    dt bits: 0 logits, 1 targets(i64), 2 dlogits. dlogits may alias logits or be null.
// ---------------------------------------------------------------------------
extern "C" __global__ void alien_xf_xent_fwd_bwd(const void *logits, const void *tgt, float *loss,
                                                 void *dlogits, int N, int V, i64 ignore, float gscale, int dt) {
    __shared__ float sh[32];
    __shared__ float shm[32];
    __shared__ float shs[32];
    int bl = dtb(dt, 0), ti = dtb(dt, 1), bd = dtb(dt, 2);
    float cnt = 0.f;
#pragma unroll 4
    for (int i = threadIdx.x; i < N; i += blockDim.x) cnt += (ldi(tgt, i, ti) != ignore) ? 1.f : 0.f;
    cnt = block_sum(cnt, sh);
    float inv_n = cnt > 0.f ? 1.f / cnt : 0.f;
    if (cnt == 0.f) {
        if (blockIdx.x == 0 && threadIdx.x == 0) *loss = XF_NAN;
    }
    int lane = threadIdx.x & 31, wid = threadIdx.x >> 5, nw = (blockDim.x + 31) >> 5;
    for (int row = blockIdx.x; row < N; row += gridDim.x) {
        i64 t = ldi(tgt, row, ti);
        bool ign = (t == ignore);
        bool bad = !ign && (t < 0 || t >= (i64)V);
        i64 base = (i64)row * V;
        float m = -XF_INF, s = 0.f;
#pragma unroll 1
        for (int j = threadIdx.x; j < V; j += blockDim.x) osm_add(m, s, ldf(logits, base + j, bl));
        warp_osm(m, s);
        __syncthreads();
        if (lane == 0) { shm[wid] = m; shs[wid] = s; }
        __syncthreads();
        m = (lane < nw) ? shm[lane] : -XF_INF;
        s = (lane < nw) ? shs[lane] : 0.f;
        warp_osm(m, s);
        if (threadIdx.x == 0 && !ign && cnt > 0.f) {
            float xt = bad ? XF_NAN : ldf(logits, base + t, bl);
            float lse = m + logf(s);
            atomicAdd(loss, (lse - xt) * inv_n);
        }
        __syncthreads();  // target logit read before any in-place dlogits write
        if (dlogits) {
            float sc = inv_n * gscale;
#pragma unroll 1
            for (int j = threadIdx.x; j < V; j += blockDim.x) {
                float g = 0.f;
                if (!ign && !bad) {
                    float p = expf(ldf(logits, base + j, bl) - m) / s;
                    g = (p - ((i64)j == t ? 1.f : 0.f)) * sc;
                } else if (bad) {
                    g = XF_NAN;
                }
                stf(dlogits, base + j, bd, g);
            }
        }
    }
}

// ---------------------------------------------------------------------------
// 6. Activations. act: 0 identity, 1 GELU(erf), 2 GELU(tanh), 3 SiLU, 4 ReLU.
// ---------------------------------------------------------------------------
__device__ __forceinline__ float act_fwd(float v, int act) {
    if (act == 1) return v * 0.5f * (1.f + erff(v * 0.70710678118654752f));
    if (act == 2) {
        const float kBeta = 0.7978845608028654f, kKappa = 0.044715f;
        float x_cube = v * v * v;
        float inner = kBeta * (v + kKappa * x_cube);
        return 0.5f * v * (1.f + tanhf(inner));
    }
    if (act == 3) return v / (1.f + expf(-v));
    if (act == 4) return v > 0.f ? v : 0.f;
    return v;
}
__device__ __forceinline__ float act_bwd(float v, int act) {  // d act / d v
    if (act == 1) {
        const float kAlpha = 0.3989422804014327f;  // 1/sqrt(2*pi)
        float cdf = 0.5f * (1.f + erff(v * 0.70710678118654752f));
        float pdf = expf(-0.5f * v * v) * kAlpha;
        return cdf + v * pdf;
    }
    if (act == 2) {
        const float kBeta = 0.7978845608028654f, kKappa = 0.044715f;
        float x_sq = v * v;
        float x_cube = x_sq * v;
        float inner = kBeta * (v + kKappa * x_cube);
        float th = tanhf(inner);
        float left = 0.5f * v;
        float right = 1.f + th;
        float left_d = 0.5f * right;
        float tanh_d = 1.f - th * th;
        float inner_d = kBeta * (1.f + 3.f * kKappa * x_sq);
        float right_d = left * tanh_d * inner_d;
        return left_d + right_d;
    }
    if (act == 3) {
        float sg = 1.f / (1.f + expf(-v));
        return sg * (1.f + v * (1.f - sg));
    }
    if (act == 4) return v > 0.f ? 1.f : 0.f;
    return 1.f;
}

// y = act(x + bias[col]) + res.  Grid: x over column blocks, y strides rows. dt bits: 0 x, 1 bias, 2 res, 3 y.
extern "C" __global__ void alien_xf_bias_act(const void *x, const void *bias, const void *res, void *y,
                                             int M, int N, int act, int dt) {
    int col = blockIdx.x * blockDim.x + threadIdx.x;
    if (col >= N) return;
    float bv = bias ? ldf(bias, col, dtb(dt, 1)) : 0.f;
    for (int row = blockIdx.y; row < M; row += gridDim.y) {
        i64 i = (i64)row * N + col;
        float v = act_fwd(ldf(x, i, dtb(dt, 0)) + bv, act);
        if (res) v += ldf(res, i, dtb(dt, 2));
        stf(y, i, dtb(dt, 3), v);
    }
}

// dx = dy * act'(x + bias); dbias[col] += sum_rows dx. dt bits: 0 x, 1 bias, 2 dy, 3 dx.
extern "C" __global__ void alien_xf_act_bwd(const void *x, const void *bias, const void *dy, void *dx,
                                            float *dbias, int M, int N, int act, int dt) {
    int col = blockIdx.x * blockDim.x + threadIdx.x;
    if (col >= N) return;
    float bv = bias ? ldf(bias, col, dtb(dt, 1)) : 0.f;
    float acc = 0.f;
    for (int row = blockIdx.y; row < M; row += gridDim.y) {
        i64 i = (i64)row * N + col;
        float g = ldf(dy, i, dtb(dt, 2)) * act_bwd(ldf(x, i, dtb(dt, 0)) + bv, act);
        acc += g;
        if (dx) stf(dx, i, dtb(dt, 3), g);
    }
    if (dbias) atomicAdd(dbias + col, acc);
}

// ---------------------------------------------------------------------------
// 7. SwiGLU: y[i,j] = silu(gate[i*ld+j]) * up[i*ld+j].  dt bits: 0 gate, 1 up, 2 y.
// ---------------------------------------------------------------------------
extern "C" __global__ void alien_xf_swiglu_fwd(const void *gate, const void *up, void *y, int M, int F,
                                               int ld_in, int dt) {
    int col = blockIdx.x * blockDim.x + threadIdx.x;
    if (col >= F) return;
    for (int row = blockIdx.y; row < M; row += gridDim.y) {
        i64 ii = (i64)row * ld_in + col;
        float g = ldf(gate, ii, dtb(dt, 0));
        float u = ldf(up, ii, dtb(dt, 1));
        float sl = g / (1.f + expf(-g));
        stf(y, (i64)row * F + col, dtb(dt, 2), sl * u);
    }
}

// dgate = dy*up*silu'(g), dup = dy*silu(g). dt bits: 0 gate, 1 up, 2 dy, 3 dgate, 4 dup.
extern "C" __global__ void alien_xf_swiglu_bwd(const void *gate, const void *up, const void *dy,
                                               void *dgate, void *dup, int M, int F, int ld_in,
                                               int ld_out, int dt) {
    int col = blockIdx.x * blockDim.x + threadIdx.x;
    if (col >= F) return;
    for (int row = blockIdx.y; row < M; row += gridDim.y) {
        i64 ii = (i64)row * ld_in + col;
        i64 io = (i64)row * ld_out + col;
        float g = ldf(gate, ii, dtb(dt, 0));
        float u = ldf(up, ii, dtb(dt, 1));
        float d = ldf(dy, (i64)row * F + col, dtb(dt, 2));
        float sg = 1.f / (1.f + expf(-g));
        float sl = g / (1.f + expf(-g));
        float dsl = d * u;
        stf(dgate, io, dtb(dt, 3), dsl * sg * (1.f + g * (1.f - sg)));
        stf(dup, io, dtb(dt, 4), d * sl);
    }
}

// ---------------------------------------------------------------------------
// 8. Generic head-layout permute + NeoX RoPE (fwd sign=+1, bwd sign=-1), up to 3 groups (blockIdx.y).
//    Layout 0 (BSHD token-major): (b,s,h,i) -> (b*S+s)*ld + h*Dh + i.  Layout 1 (BHSD): ((b*H+h)*S+s)*Dh + i.
//    Group g rotates iff g < n_rot; pos = s + pos_off + (*pos_ptr). cos/sin: [P, Dh/2] f32.
//    dt bits: 0 in, 1 out.
// ---------------------------------------------------------------------------
extern "C" __global__ void alien_xf_rope(const void *in0, const void *in1, const void *in2, void *out0,
                                         void *out1, void *out2, const float *cos_t, const float *sin_t,
                                         int B, int S, int H, int Dh, int n_rot, int in_layout, int in_ld,
                                         int out_layout, int out_ld, const int *pos_ptr, int pos_off,
                                         int P, float sign, int dt) {
    int g = blockIdx.y;
    const void *in = g == 0 ? in0 : (g == 1 ? in1 : in2);
    void *out = g == 0 ? out0 : (g == 1 ? out1 : out2);
    if (!in || !out) return;
    int half = Dh >> 1;
    i64 total = (i64)B * S * H * half;
    i64 e = (i64)blockIdx.x * blockDim.x + threadIdx.x;
    if (e >= total) return;
    int i = (int)(e % half);
    i64 t = e / half;
    int h = (int)(t % H);
    t /= H;
    int s = (int)(t % S);
    int b = (int)(t / S);
    i64 ii = in_layout == 0 ? ((i64)b * S + s) * in_ld + (i64)h * Dh + i : (((i64)b * H + h) * S + s) * Dh + i;
    i64 oi = out_layout == 0 ? ((i64)b * S + s) * out_ld + (i64)h * Dh + i : (((i64)b * H + h) * S + s) * Dh + i;
    float x1 = ldf(in, ii, dtb(dt, 0));
    float x2 = ldf(in, ii + half, dtb(dt, 0));
    float o1 = x1, o2 = x2;
    if (g < n_rot) {
        int pos = s + pos_off + (pos_ptr ? *pos_ptr : 0);
        if (pos >= 0 && pos < P) {
            float c = cos_t[(i64)pos * half + i];
            float sn = sin_t[(i64)pos * half + i] * sign;
            o1 = x1 * c - x2 * sn;
            o2 = x1 * sn + x2 * c;
        } else {
            o1 = XF_NAN;
            o2 = XF_NAN;
        }
    }
    stf(out, oi, dtb(dt, 1), o1);
    stf(out, oi + half, dtb(dt, 1), o2);
}

// ---------------------------------------------------------------------------
// 9. KV-cache append at GPU-resident position (+ optional fused qkv bias and RoPE on q/k).
//    qkv row (b,s) at (b*S+s)*ld: q heads [0,H), k heads [H,H+Hkv), v heads [H+Hkv,H+2Hkv) (Dh each).
//    p = *pos_ptr + s; q_out token-major [B,S,H,Dh]; k/v -> cache[((b*Hkv+hk)*max_seq + p)*Dh + i].
//    Positions p >= max_seq are dropped. dt bits: 0 qkv, 1 bias, 2 q_out, 3 kcache, 4 vcache.
// ---------------------------------------------------------------------------
extern "C" __global__ void alien_xf_kv_append(const void *qkv, const void *bias, void *q_out, void *kc,
                                              void *vc, const float *cos_t, const float *sin_t,
                                              const int *pos_ptr, int B, int S, int H, int Hkv, int Dh,
                                              int max_seq, int ld, int rope, int P, int dt) {
    int half = Dh >> 1;
    int NH = H + 2 * Hkv;
    i64 total = (i64)B * S * NH * half;
    i64 e = (i64)blockIdx.x * blockDim.x + threadIdx.x;
    if (e >= total) return;
    int i = (int)(e % half);
    i64 t = e / half;
    int hh = (int)(t % NH);
    t /= NH;
    int s = (int)(t % S);
    int b = (int)(t / S);
    int col = hh * Dh + i;
    i64 ri = ((i64)b * S + s) * ld;
    float x1 = ldf(qkv, ri + col, dtb(dt, 0));
    float x2 = ldf(qkv, ri + col + half, dtb(dt, 0));
    if (bias) { x1 += ldf(bias, col, dtb(dt, 1)); x2 += ldf(bias, col + half, dtb(dt, 1)); }
    int p = (pos_ptr ? *pos_ptr : 0) + s;
    if (rope && hh < H + Hkv) {
        if (p >= 0 && p < P) {
            float c = cos_t[(i64)p * half + i];
            float sn = sin_t[(i64)p * half + i];
            float o1 = x1 * c - x2 * sn;
            float o2 = x1 * sn + x2 * c;
            x1 = o1;
            x2 = o2;
        } else {
            x1 = XF_NAN;
            x2 = XF_NAN;
        }
    }
    if (hh < H) {
        i64 qi = ((i64)b * S + s) * ((i64)H * Dh) + (i64)hh * Dh + i;
        stf(q_out, qi, dtb(dt, 2), x1);
        stf(q_out, qi + half, dtb(dt, 2), x2);
    } else if (p >= 0 && p < max_seq) {
        bool isk = hh < H + Hkv;
        int hk = isk ? hh - H : hh - H - Hkv;
        i64 ci = (((i64)b * Hkv + hk) * max_seq + p) * Dh + i;
        stf(isk ? kc : vc, ci, dtb(dt, isk ? 3 : 4), x1);
        stf(isk ? kc : vc, ci + half, dtb(dt, isk ? 3 : 4), x2);
    }
}

// ---------------------------------------------------------------------------
// 10. Fused causal KV-cache attention (decode + prefill), block per (b, s, h), GQA aware.
//     Query (b,s,h) at absolute position p = *pos_ptr + s attends keys [0, min(p+1, max_seq)).
//     out[(b*S+s)*H*Dh + h*Dh + i] = sum_j softmax(scale*q.k_j) v_j.
//     Dynamic smem: (max_seq + max(Dh, blockDim) + 32) floats. TPK = threads per key (pow2 <= 32),
//     EPT = ceil(Dh/TPK) <= 8. dt bits: 0 q, 1 kcache, 2 vcache, 3 out.
// ---------------------------------------------------------------------------
extern "C" __global__ void alien_xf_decode_attn(const void *q, const void *kc, const void *vc, void *out,
                                                const int *pos_ptr, int B, int S, int H, int Hkv, int Dh,
                                                int max_seq, float scale, int TPK, int dt) {
    extern __shared__ float sm[];
    float *sc = sm;                                   // [max_seq]
    float *red = sm + max_seq;                        // [32]
    float *part = sm + max_seq + 32;                  // [max(Dh, blockDim)]
    int bid = blockIdx.x;
    int h = bid % H;
    int t = bid / H;
    int s = t % S;
    int b = t / S;
    int p = (pos_ptr ? *pos_ptr : 0) + s;
    int L = p + 1;
    L = L > max_seq ? max_seq : L;
    L = L < 0 ? 0 : L;
    int hk = h / (H / Hkv);
    i64 qb = ((i64)b * S + s) * ((i64)H * Dh) + (i64)h * Dh;
    i64 cb = ((i64)b * Hkv + hk) * (i64)max_seq * Dh;
    int lin = threadIdx.x % TPK, grp = threadIdx.x / TPK, ngrp = blockDim.x / TPK;
    float qr[8];
#pragma unroll
    for (int e = 0; e < 8; ++e) {
        int i = lin + e * TPK;
        qr[e] = (i < Dh) ? ldf(q, qb + i, dtb(dt, 0)) : 0.f;
    }
    for (int j0 = 0; j0 < L; j0 += ngrp) {  // uniform trip count: every lane reaches the shuffles
        int j = j0 + grp;
        bool ok = j < L;
        float d = 0.f;
#pragma unroll
        for (int e = 0; e < 8; ++e) {
            int i = lin + e * TPK;
            if (ok && i < Dh) d += qr[e] * ldf(kc, cb + (i64)j * Dh + i, dtb(dt, 1));
        }
        for (int o = TPK >> 1; o > 0; o >>= 1) d += __shfl_xor_sync(0xffffffffu, d, o);
        if (ok && lin == 0) sc[j] = d * scale;
    }
    __syncthreads();
    float mx = -XF_INF;
#pragma unroll 1
    for (int j = threadIdx.x; j < L; j += blockDim.x) mx = fmax_nan(mx, sc[j]);
    mx = block_max(mx, red);
    float sum = 0.f;
#pragma unroll 1
    for (int j = threadIdx.x; j < L; j += blockDim.x) {
        // Keep an excluded score distinct from an active exponential underflow.
        float ev = (sc[j] == -XF_INF) ? -0.f : expf(sc[j] - mx);
        sc[j] = ev;
        sum += ev;
    }
    sum = block_sum(sum, red);  // contains __syncthreads: sc[] fully written afterwards
    int NP = (int)blockDim.x / Dh;
    NP = NP < 1 ? 1 : NP;
    float inv = (L > 0 && mx != -XF_INF) ? 1.f / sum : 0.f;
    for (int c = threadIdx.x; c < Dh * NP; c += blockDim.x) {
        int i = c % Dh, pr = c / Dh;
        float a = 0.f;
        if (mx != -XF_INF) {
#pragma unroll 4
            for (int j = pr; j < L; j += NP) {
                float ev = sc[j];
                if (__float_as_uint(ev) != 0x80000000u)
                    a += ev * ldf(vc, cb + (i64)j * Dh + i, dtb(dt, 2));
            }
        }
        part[c] = a;
    }
    __syncthreads();
    for (int i = threadIdx.x; i < Dh; i += blockDim.x) {
        float a = 0.f;
        for (int pr = 0; pr < NP; ++pr) a += part[pr * Dh + i];
        stf(out, qb + i, dtb(dt, 3), a * inv);
    }
}

// ---------------------------------------------------------------------------
// 11. Embedding gather (+ positional table) at an optional GPU-resident position.
//     n in [0,N): b = n / S, s = n % S, base = *pos_ptr (or 0); tok = ids[b*ids_ld + base + s] (T = ids extent);
//     out[n*D + j] = table[tok*D + j] + pos_table[(base + s)*D + j]. Out-of-range index/tok/pos -> NaN.
//     dt bits: 0 table, 1 ids(i64), 2 pos_table, 3 out.
// ---------------------------------------------------------------------------
extern "C" __global__ void alien_xf_embed_fwd(const void *table, const void *ids, const void *pos_table,
                                              void *out, int N, int D, int S, int ids_ld, int V, int P,
                                              i64 T, const int *pos_ptr, int dt) {
    int j = blockIdx.x * blockDim.x + threadIdx.x;
    if (j >= D) return;
    int base = pos_ptr ? *pos_ptr : 0;
    for (int n = blockIdx.y; n < N; n += gridDim.y) {
        int b = n / S, s = n % S;
        i64 ti = (i64)b * ids_ld + base + s;
        i64 tok = (ti >= 0 && ti < T) ? ldi(ids, ti, dtb(dt, 1)) : -1;
        float v;
        if (tok < 0 || tok >= V) v = XF_NAN;
        else v = ldf(table, tok * D + j, dtb(dt, 0));
        if (pos_table) {
            int pp = base + s;
            v += (pp >= 0 && pp < P) ? ldf(pos_table, (i64)pp * D + j, dtb(dt, 2)) : XF_NAN;
        }
        stf(out, (i64)n * D + j, dtb(dt, 3), v);
    }
}

// dtable[ids[n]] += dout[n] (atomic scatter, f32 dtable). dt bits: 0 dout, 1 ids(i64).
extern "C" __global__ void alien_xf_embed_bwd(const void *dout, const void *ids, float *dtable, int N, int D,
                                              int S, int ids_ld, int V, int dt) {
    int j = blockIdx.x * blockDim.x + threadIdx.x;
    if (j >= D) return;
    for (int n = blockIdx.y; n < N; n += gridDim.y) {
        int b = n / S, s = n % S;
        i64 tok = ldi(ids, (i64)b * ids_ld + s, dtb(dt, 1));
        if (tok >= 0 && tok < V) atomicAdd(dtable + tok * D + j, ldf(dout, (i64)n * D + j, dtb(dt, 0)));
    }
}

// 12. GPU-resident position counter advance (1 thread).
extern "C" __global__ void alien_xf_pos_advance(int *pos, int inc) {
    if (threadIdx.x == 0 && blockIdx.x == 0) *pos += inc;
}

// ---------------------------------------------------------------------------
// 13. Graph-safe optimizer: state f32[8] = {t, sumsq(grad), lr/(1-b1^t), sqrt(1-b2^t), f64 b1^t, f64 b2^t}.
// ---------------------------------------------------------------------------
extern "C" __global__ void alien_xf_opt_begin(float *state, double lr, double b1, double b2) {
    if (threadIdx.x == 0 && blockIdx.x == 0) {
        float t = state[0] + 1.f;
        double *pw = (double *)(state + 4);  // running beta powers (f64) in state[4..7]
        double p1 = (t == 1.f) ? b1 : pw[0] * b1;
        double p2 = (t == 1.f) ? b2 : pw[1] * b2;
        pw[0] = p1;
        pw[1] = p2;
        state[0] = t;
        state[1] = 0.f;
        state[2] = (float)(lr / (1.0 - p1));
        state[3] = (float)sqrt(1.0 - p2);
    }
}

struct __align__(16) xf4 { float x, y, z, w; };

__device__ __forceinline__ bool xf_al16(const void *a) { return (((unsigned long long)a) & 15ull) == 0ull; }

extern "C" __global__ void alien_xf_grad_sumsq(const float *g, i64 n, float *state) {
    __shared__ float sh[32];
    float a = 0.f;
    i64 tid = (i64)blockIdx.x * blockDim.x + threadIdx.x, stride = (i64)gridDim.x * blockDim.x;
    i64 head = 0;
    if (xf_al16(g)) {
        head = n & ~3ll;
        for (i64 i = tid; i < (n >> 2); i += stride) {
            xf4 v = ((const xf4 *)g)[i];
            a += v.x * v.x + v.y * v.y + v.z * v.z + v.w * v.w;
        }
    }
    for (i64 i = head + tid; i < n; i += stride) {
        float v = g[i];
        a += v * v;
    }
    a = block_sum(a, sh);
    if (threadIdx.x == 0) atomicAdd(state + 1, a);
}

// One AdamW element update (PyTorch foreach op order).
__device__ __forceinline__ float adamw_one(float pi, float gi, float &mi, float &vi, float decay, float one_m_b1,
                                           float b2, float one_m_b2, float eps, float step_size, float bc2s) {
    pi = pi * decay;
    mi = mi + one_m_b1 * (gi - mi);
    vi = vi * b2;
    vi = vi + (one_m_b2 * gi) * gi;
    float denom = sqrtf(vi) / bc2s + eps;
    return pi + (-step_size) * (mi / denom);
}

// PyTorch AdamW (foreach) order: p *= decay; m = lerp(m, g, 1-b1); v = v*b2 + (1-b2)*g*g;
// p -= step_size * m / (sqrt(v)/sqrt(bc2) + eps). g *= clip = min(1, max_norm/(||g|| + 1e-6)) if max_norm > 0.
// Optional bf16 shadow copy of the updated parameters. 16-byte aligned buffers take a float4 path.
extern "C" __global__ void alien_xf_adamw(float *p, const float *g, float *m, float *v, unsigned short *shadow,
                                          i64 n, const float *state, float decay, float one_m_b1, float b2,
                                          float one_m_b2, float eps, float max_norm) {
    float clip = 1.f;
    if (max_norm > 0.f) {
        float c = max_norm / (sqrtf(state[1]) + 1e-6f);
        asm("min.NaN.f32 %0, %1, 0f3F800000;" : "=f"(clip) : "f"(c));
    }
    float step_size = state[2];
    float bc2s = state[3];
    i64 tid = (i64)blockIdx.x * blockDim.x + threadIdx.x, stride = (i64)gridDim.x * blockDim.x;
    i64 head = 0;
    if (xf_al16(p) && xf_al16(g) && xf_al16(m) && xf_al16(v) &&
        (!shadow || (((unsigned long long)shadow) & 7ull) == 0ull)) {
        head = n & ~3ll;
        for (i64 i = tid; i < (n >> 2); i += stride) {
            xf4 P = ((xf4 *)p)[i], G = ((const xf4 *)g)[i], Mv = ((xf4 *)m)[i], Vv = ((xf4 *)v)[i];
            P.x = adamw_one(P.x, G.x * clip, Mv.x, Vv.x, decay, one_m_b1, b2, one_m_b2, eps, step_size, bc2s);
            P.y = adamw_one(P.y, G.y * clip, Mv.y, Vv.y, decay, one_m_b1, b2, one_m_b2, eps, step_size, bc2s);
            P.z = adamw_one(P.z, G.z * clip, Mv.z, Vv.z, decay, one_m_b1, b2, one_m_b2, eps, step_size, bc2s);
            P.w = adamw_one(P.w, G.w * clip, Mv.w, Vv.w, decay, one_m_b1, b2, one_m_b2, eps, step_size, bc2s);
            ((xf4 *)p)[i] = P;
            ((xf4 *)m)[i] = Mv;
            ((xf4 *)v)[i] = Vv;
            if (shadow) {
                unsigned lo = (unsigned)f2bf(P.x) | ((unsigned)f2bf(P.y) << 16);
                unsigned hi = (unsigned)f2bf(P.z) | ((unsigned)f2bf(P.w) << 16);
                ((unsigned long long *)shadow)[i] = (unsigned long long)lo | ((unsigned long long)hi << 32);
            }
        }
    }
    for (i64 i = head + tid; i < n; i += stride) {
        float mi = m[i], vi = v[i];
        float pi = adamw_one(p[i], g[i] * clip, mi, vi, decay, one_m_b1, b2, one_m_b2, eps, step_size, bc2s);
        p[i] = pi;
        m[i] = mi;
        v[i] = vi;
        if (shadow) shadow[i] = f2bf(pi);
    }
}

// 14. dtype cast / copy (f32 <-> bf16). dt bits: 0 src, 1 dst.
extern "C" __global__ void alien_xf_cast(const void *src, void *dst, i64 n, int dt) {
    for (i64 i = (i64)blockIdx.x * blockDim.x + threadIdx.x; i < n; i += (i64)gridDim.x * blockDim.x)
        stf(dst, i, dtb(dt, 1), ldf(src, i, dtb(dt, 0)));
}

// 15. Greedy argmax over [N, V] rows (block per row, first max wins) -> ids[b*ids_ld + *pos_ptr + wr_off].
//     Row n maps to sequence b = n; NaN-first like torch.argmax. dt bits: 0 logits, 1 ids(i64).
// torch.argmax order: NaN beats everything (first NaN wins), else larger value, ties -> lower index.
__device__ __forceinline__ bool am_better(float v, int i, float bv, int bi) {
    bool vn = v != v, bn = bv != bv;
    if (vn != bn) return vn;
    if (vn) return i < bi;
    return v > bv || (v == bv && i < bi);
}

extern "C" __global__ void alien_xf_argmax(const void *logits, void *ids, int N, int V, int ids_ld,
                                           const int *pos_ptr, int wr_off, int T, int dt) {
    __shared__ float shv[32];
    __shared__ int shi[32];
    int n = blockIdx.x;
    if (n >= N) return;
    i64 base = (i64)n * V;
    float bv = -XF_INF;
    int bi = 0x7fffffff;
#pragma unroll 1
    for (int j = threadIdx.x; j < V; j += blockDim.x) {
        float v = ldf(logits, base + j, dtb(dt, 0));
        if (am_better(v, j, bv, bi)) { bv = v; bi = j; }
    }
#pragma unroll
    for (int o = 16; o > 0; o >>= 1) {
        float v2 = __shfl_xor_sync(0xffffffffu, bv, o);
        int i2 = __shfl_xor_sync(0xffffffffu, bi, o);
        if (am_better(v2, i2, bv, bi)) { bv = v2; bi = i2; }
    }
    int lane = threadIdx.x & 31, wid = threadIdx.x >> 5, nw = (blockDim.x + 31) >> 5;
    if (lane == 0) { shv[wid] = bv; shi[wid] = bi; }
    __syncthreads();
    if (wid == 0) {
        bv = lane < nw ? shv[lane] : -XF_INF;
        bi = lane < nw ? shi[lane] : 0x7fffffff;
#pragma unroll
        for (int o = 16; o > 0; o >>= 1) {
            float v2 = __shfl_xor_sync(0xffffffffu, bv, o);
            int i2 = __shfl_xor_sync(0xffffffffu, bi, o);
            if (am_better(v2, i2, bv, bi)) { bv = v2; bi = i2; }
        }
        if (lane == 0) {
            int w = (pos_ptr ? *pos_ptr : 0) + wr_off;
            if (bi == 0x7fffffff) bi = 0;
            if (w >= 0 && w < T) {
                i64 o = (i64)n * ids_ld + w;
                if (dtb(dt, 1)) ((i64 *)ids)[o] = bi;
                else ((int *)ids)[o] = bi;
            }
        }
    }
}

// ---------------------------------------------------------------------------
// 16. Fused causal attention for training (flash-style, f32 math), head_dim 32.
//     q/k/v: BHSD [B,H,S,32]; o / do: token-major [B,S,H*32] (merged layout, no permute kernels);
//     lse [B*H*S] f32 saved by the forward. Block = 256 threads = 32 rows x 8 lanes: the 8 lanes of
//     a row split the key (or query) range and merge their partial online-softmax / gradient state
//     with warp shuffles. grid = (ceil(S/32), B*H). K/V (or Q/dO) tiles of 64 rows are staged in
//     padded shared memory; per-row global I/O is staged through shared tiles so dtype-generic
//     loads stay out of the unrolled register code. dt bits: 0 q, 1 k, 2 v, 3 o, 4 do, 5 dq, 6 dk, 7 dv.
// ---------------------------------------------------------------------------
#define XF_ADH 32
#define XF_APAD (XF_ADH + 4)  // 144-byte rows: 16B-aligned for LDS.128, conflict-free across 8 rows
struct __align__(16) xa4 { float x, y, z, w; };
#define XF_AROWS 32
#define XF_ALANES 8
#define XF_AKT 64

// Stages rows [r0, r0+NR) of a BHSD head (base hb) or token-major view into a padded smem tile.
// All global loads of a thread are issued before any shared store (blockDim.x == 256), so the
// staging cost is one memory latency rather than NR*32/256 serialized ones.
template <int NR>
__device__ __forceinline__ void attn_stage(float *t, const void *src, i64 hb, int r0, int S, int tok, int b,
                                           int h, int H, int bf) {
    constexpr int PER = NR * XF_ADH / 256;
    float tmp[PER];
#pragma unroll
    for (int k = 0; k < PER; ++k) {
        int e = threadIdx.x + k * 256;
        int r = e / XF_ADH, c = e % XF_ADH, rr = r0 + r;
        float val = 0.f;
        if (rr < S) {
            i64 off = tok ? ((i64)b * S + rr) * ((i64)H * XF_ADH) + (i64)h * XF_ADH + c : hb + (i64)rr * XF_ADH + c;
            val = ldf(src, off, bf);
        }
        tmp[k] = val;
    }
#pragma unroll
    for (int k = 0; k < PER; ++k) {
        int e = threadIdx.x + k * 256;
        t[(e / XF_ADH) * XF_APAD + e % XF_ADH] = tmp[k];
    }
}

// Writes a padded smem tile back to rows [r0, r0+nrows) (BHSD or token-major).
__device__ __noinline__ void attn_unstage(const float *t, void *dst, i64 hb, int r0, int nrows, int S, int tok,
                                          int b, int h, int H, int bf) {
    for (int e = threadIdx.x; e < nrows * XF_ADH; e += blockDim.x) {
        int r = e / XF_ADH, c = e % XF_ADH, rr = r0 + r;
        if (rr < S) {
            i64 off = tok ? ((i64)b * S + rr) * ((i64)H * XF_ADH) + (i64)h * XF_ADH + c : hb + (i64)rr * XF_ADH + c;
            stf(dst, off, bf, t[r * XF_APAD + c]);
        }
    }
}


// 32-wide dot product of a register vector with a 16B-aligned shared row (8 x LDS.128, 4 FMA chains).
__device__ __forceinline__ float dot32(const float *a, const float *b) {
    const xa4 *b4 = (const xa4 *)b;
    float c0 = 0.f, c1 = 0.f, c2 = 0.f, c3 = 0.f;
#pragma unroll
    for (int d4 = 0; d4 < XF_ADH / 4; ++d4) {
        xa4 v = b4[d4];
        c0 += a[4 * d4] * v.x;
        c1 += a[4 * d4 + 1] * v.y;
        c2 += a[4 * d4 + 2] * v.z;
        c3 += a[4 * d4 + 3] * v.w;
    }
    return (c0 + c1) + (c2 + c3);
}

// acc = acc * c + p * row  (row is a 16B-aligned shared row).
__device__ __forceinline__ void axpby32(float *acc, float c, float p, const float *b) {
    const xa4 *b4 = (const xa4 *)b;
#pragma unroll
    for (int d4 = 0; d4 < XF_ADH / 4; ++d4) {
        xa4 v = b4[d4];
        acc[4 * d4] = acc[4 * d4] * c + p * v.x;
        acc[4 * d4 + 1] = acc[4 * d4 + 1] * c + p * v.y;
        acc[4 * d4 + 2] = acc[4 * d4 + 2] * c + p * v.z;
        acc[4 * d4 + 3] = acc[4 * d4 + 3] * c + p * v.w;
    }
}

// acc += p * row.
__device__ __forceinline__ void axpy32(float *acc, float p, const float *b) {
    const xa4 *b4 = (const xa4 *)b;
#pragma unroll
    for (int d4 = 0; d4 < XF_ADH / 4; ++d4) {
        xa4 v = b4[d4];
        acc[4 * d4] += p * v.x;
        acc[4 * d4 + 1] += p * v.y;
        acc[4 * d4 + 2] += p * v.z;
        acc[4 * d4 + 3] += p * v.w;
    }
}

// Sums a 32-wide register vector across the 8 lanes of a row group (lanes are adjacent).
__device__ __forceinline__ void lanes_sum(float *a) {
#pragma unroll
    for (int o = 1; o < XF_ALANES; o <<= 1) {
#pragma unroll
        for (int d = 0; d < XF_ADH; ++d) a[d] += __shfl_xor_sync(0xffffffffu, a[d], o);
    }
}

extern "C" __global__ void alien_xf_attn_fwd(const void *q, const void *k, const void *v, void *o, float *lse,
                                             int H, int S, float scale, int causal, int dt) {
    __shared__ __align__(16) float ks[XF_AKT * XF_APAD];
    __shared__ __align__(16) float vs[XF_AKT * XF_APAD];
    __shared__ __align__(16) float rs[XF_AROWS * XF_APAD];
    int bh = blockIdx.y, b = bh / H, h = bh % H, r0 = blockIdx.x * XF_AROWS;
    int rl = threadIdx.x / XF_ALANES, sub = threadIdx.x % XF_ALANES;
    int i = r0 + rl;
    bool valid = i < S;
    i64 hb = (i64)bh * S * XF_ADH;
    attn_stage<XF_AROWS>(rs, q, hb, r0, S, 0, b, h, H, dtb(dt, 0));
    __syncthreads();
    float qr[XF_ADH], acc[XF_ADH];
#pragma unroll
    for (int d = 0; d < XF_ADH; ++d) {
        qr[d] = rs[rl * XF_APAD + d];
        acc[d] = 0.f;
    }
    float m = -XF_INF, l = 0.f;
    int kend = causal ? (r0 + XF_AROWS < S ? r0 + XF_AROWS : S) : S;
    for (int k0 = 0; k0 < kend; k0 += XF_AKT) {
        __syncthreads();
        attn_stage<XF_AKT>(ks, k, hb, k0, S, 0, b, h, H, dtb(dt, 1));
        attn_stage<XF_AKT>(vs, v, hb, k0, S, 0, b, h, H, dtb(dt, 2));
        __syncthreads();
        int lim = S - k0;
        if (causal && i + 1 - k0 < lim) lim = i + 1 - k0;
        if (lim > XF_AKT) lim = XF_AKT;
        if (!valid) lim = 0;
#pragma unroll 1
        for (int jj = sub; jj < lim; jj += XF_ALANES) {
            float sc = dot32(qr, ks + jj * XF_APAD) * scale;
            if (sc == -XF_INF) continue;
            float mn = fmax_nan(m, sc);
            float corr = expf(m - mn);
            float p = expf(sc - mn);
            l = l * corr + p;
            axpby32(acc, corr, p, vs + jj * XF_APAD);
            m = mn;
        }
    }
#pragma unroll
    for (int off = 1; off < XF_ALANES; off <<= 1) {
        float m2 = __shfl_xor_sync(0xffffffffu, m, off);
        float l2 = __shfl_xor_sync(0xffffffffu, l, off);
        float mn = fmax_nan(m, m2);
        float c1 = (m == -XF_INF) ? 0.f : expf(m - mn);
        float c2 = (m2 == -XF_INF) ? 0.f : expf(m2 - mn);
        l = l * c1 + l2 * c2;
#pragma unroll
        for (int d = 0; d < XF_ADH; ++d) {
            float a2 = __shfl_xor_sync(0xffffffffu, acc[d], off);
            acc[d] = acc[d] * c1 + a2 * c2;
        }
        m = mn;
    }
    __syncthreads();
    float inv = (valid && l != 0.f) ? 1.f / l : 0.f;
#pragma unroll
    for (int d = 0; d < XF_ADH; ++d)
        if ((d / (XF_ADH / XF_ALANES)) == sub) rs[rl * XF_APAD + d] = acc[d] * inv;
    if (valid && sub == 0) lse[(i64)bh * S + i] = m + logf(l);
    __syncthreads();
    attn_unstage(rs, o, hb, r0, XF_AROWS, S, 1, b, h, H, dtb(dt, 3));
}

// dq (+ D = rowsum(do*o) into dsum): 8 lanes per query row split the keys, partial dq summed by shuffles.
extern "C" __global__ void alien_xf_attn_bwd_dq(const void *q, const void *k, const void *v, const void *o,
                                                const void *dO, const float *lse, float *dsum, void *dq,
                                                int H, int S, float scale, int causal, int dt) {
    __shared__ __align__(16) float ks[XF_AKT * XF_APAD];
    __shared__ __align__(16) float vs[XF_AKT * XF_APAD];
    __shared__ __align__(16) float rs[XF_AROWS * XF_APAD];
    int bh = blockIdx.y, b = bh / H, h = bh % H, r0 = blockIdx.x * XF_AROWS;
    int rl = threadIdx.x / XF_ALANES, sub = threadIdx.x % XF_ALANES;
    int i = r0 + rl;
    bool valid = i < S;
    i64 hb = (i64)bh * S * XF_ADH;
    float qr[XF_ADH], gr[XF_ADH], acc[XF_ADH];
    float D = 0.f;
    attn_stage<XF_AROWS>(rs, dO, hb, r0, S, 1, b, h, H, dtb(dt, 4));
    attn_stage<XF_AROWS>(ks, o, hb, r0, S, 1, b, h, H, dtb(dt, 3));
    attn_stage<XF_AROWS>(vs, q, hb, r0, S, 0, b, h, H, dtb(dt, 0));
    __syncthreads();
#pragma unroll
    for (int d = 0; d < XF_ADH; ++d) {
        gr[d] = rs[rl * XF_APAD + d];
        D += gr[d] * ks[rl * XF_APAD + d];
        qr[d] = vs[rl * XF_APAD + d];
        acc[d] = 0.f;
    }
    float L = valid ? lse[(i64)bh * S + i] : 0.f;
    if (valid && sub == 0) dsum[(i64)bh * S + i] = D;
    int kend = causal ? (r0 + XF_AROWS < S ? r0 + XF_AROWS : S) : S;
    for (int k0 = 0; k0 < kend; k0 += XF_AKT) {
        __syncthreads();
        attn_stage<XF_AKT>(ks, k, hb, k0, S, 0, b, h, H, dtb(dt, 1));
        attn_stage<XF_AKT>(vs, v, hb, k0, S, 0, b, h, H, dtb(dt, 2));
        __syncthreads();
        int lim = S - k0;
        if (causal && i + 1 - k0 < lim) lim = i + 1 - k0;
        if (lim > XF_AKT) lim = XF_AKT;
        if (!valid) lim = 0;
#pragma unroll 1
        for (int jj = sub; jj < lim; jj += XF_ALANES) {
            const float *kr = ks + jj * XF_APAD;
            // Match forward support, without evaluating a zero-weight product.
            if (L == -XF_INF) continue;
            float sc = dot32(qr, kr) * scale;
            if (sc == -XF_INF) continue;
            float p = expf(sc - L);
            float ds = p * (dot32(gr, vs + jj * XF_APAD) - D);
            axpy32(acc, ds, kr);
        }
    }
    lanes_sum(acc);
    __syncthreads();
#pragma unroll
    for (int d = 0; d < XF_ADH; ++d)
        if ((d / (XF_ADH / XF_ALANES)) == sub) rs[rl * XF_APAD + d] = acc[d] * scale;
    __syncthreads();
    attn_unstage(rs, dq, hb, r0, XF_AROWS, S, 0, b, h, H, dtb(dt, 5));
}

// dk, dv: 8 lanes per key row split the queries (needs dsum from alien_xf_attn_bwd_dq).
extern "C" __global__ void alien_xf_attn_bwd_dkdv(const void *q, const void *k, const void *v, const void *dO,
                                                  const float *lse, const float *dsum, void *dk, void *dv,
                                                  int H, int S, float scale, int causal, int dt) {
    __shared__ __align__(16) float qs[XF_AKT * XF_APAD];
    __shared__ __align__(16) float gs[XF_AKT * XF_APAD];
    __shared__ float ls[XF_AKT];
    __shared__ float dsm[XF_AKT];
    int bh = blockIdx.y, b = bh / H, h = bh % H, r0 = blockIdx.x * XF_AROWS;
    int rl = threadIdx.x / XF_ALANES, sub = threadIdx.x % XF_ALANES;
    int j = r0 + rl;
    bool valid = j < S;
    i64 hb = (i64)bh * S * XF_ADH;
    float kr[XF_ADH], vr[XF_ADH], dka[XF_ADH], dva[XF_ADH];
    attn_stage<XF_AROWS>(qs, k, hb, r0, S, 0, b, h, H, dtb(dt, 1));
    attn_stage<XF_AROWS>(gs, v, hb, r0, S, 0, b, h, H, dtb(dt, 2));
    __syncthreads();
#pragma unroll
    for (int d = 0; d < XF_ADH; ++d) {
        kr[d] = qs[rl * XF_APAD + d];
        vr[d] = gs[rl * XF_APAD + d];
        dka[d] = 0.f;
        dva[d] = 0.f;
    }
    int qstart = causal ? (r0 / XF_AKT) * XF_AKT : 0;
    for (int q0 = qstart; q0 < S; q0 += XF_AKT) {
        __syncthreads();
        attn_stage<XF_AKT>(qs, q, hb, q0, S, 0, b, h, H, dtb(dt, 0));
        attn_stage<XF_AKT>(gs, dO, hb, q0, S, 1, b, h, H, dtb(dt, 4));
        for (int e = threadIdx.x; e < XF_AKT; e += blockDim.x) {
            int ii = q0 + e;
            ls[e] = ii < S ? lse[(i64)bh * S + ii] : 0.f;
            dsm[e] = ii < S ? dsum[(i64)bh * S + ii] : 0.f;
        }
        __syncthreads();
        int lo = (causal && j > q0) ? j - q0 : 0;
        int hi = S - q0;
        if (hi > XF_AKT) hi = XF_AKT;
        if (!valid) hi = 0;
        // lanes take queries lo + sub, lo + sub + 8, ...
#pragma unroll 1
        for (int ii = lo + sub; ii < hi; ii += XF_ALANES) {
            const float *qrow = qs + ii * XF_APAD;
            const float *grow = gs + ii * XF_APAD;
            float li = ls[ii];
            if (li == -XF_INF) continue;
            float sc = dot32(kr, qrow) * scale;
            if (sc == -XF_INF) continue;
            float p = expf(sc - li);
            float ds = p * (dot32(vr, grow) - dsm[ii]);
            axpy32(dva, p, grow);
            axpy32(dka, ds, qrow);
        }
    }
    lanes_sum(dka);
    lanes_sum(dva);
    __syncthreads();
#pragma unroll
    for (int d = 0; d < XF_ADH; ++d) {
        if ((d / (XF_ADH / XF_ALANES)) == sub) {
            qs[rl * XF_APAD + d] = dka[d] * scale;
            gs[rl * XF_APAD + d] = dva[d];
        }
    }
    __syncthreads();
    attn_unstage(qs, dk, hb, r0, XF_AROWS, S, 0, b, h, H, dtb(dt, 6));
    attn_unstage(gs, dv, hb, r0, XF_AROWS, S, 0, b, h, H, dtb(dt, 7));
}

// ---------------------------------------------------------------------------
// 8b. bf16 fast path of alien_xf_rope (in and out bf16, Dh/2 % 8 == 0, 16-byte aligned rows): one CTA per token
//     (blockIdx.x = b*S + s, blockIdx.y = group), each thread rotates 8 consecutive pairs with 16-byte loads and stores
//     and no 64-bit index division. Per element it evaluates the same expressions as alien_xf_rope (same PTX
//     mul / sub / fma pattern, so the same code generation): o1 = x1*c - x2*sn, o2 = x1*sn + x2*c, sn = sin*sign, NaN
//     outside [0, P).
struct __align__(16) xf_u4 { unsigned int x, y, z, w; };
struct __align__(16) xf_f4 { float x, y, z, w; };
extern "C" __global__ void alien_xf_rope_bf16_v8(const void *in0, const void *in1, const void *in2, void *out0,
                                                 void *out1, void *out2, const float *cos_t, const float *sin_t,
                                                 int S, int H, int Dh, int n_rot, int in_layout, int in_ld,
                                                 int out_layout, int out_ld, const int *pos_ptr, int pos_off, int P,
                                                 float sign) {
    const int g = blockIdx.y;
    const unsigned short *in = (const unsigned short *)(g == 0 ? in0 : (g == 1 ? in1 : in2));
    unsigned short *out = (unsigned short *)(g == 0 ? out0 : (g == 1 ? out1 : out2));
    if (!in || !out) return;
    const int half = Dh >> 1, nv = half >> 3, tok = blockIdx.x, b = tok / S, s = tok - b * S;
    const int pos = s + pos_off + (pos_ptr ? *pos_ptr : 0);
    const bool rot = g < n_rot, pok = pos >= 0 && pos < P;
    for (int v = threadIdx.x; v < H * nv; v += blockDim.x) {
        const int h = v / nv, i = (v - h * nv) * 8;
        const i64 ii = in_layout == 0 ? (i64)tok * in_ld + (i64)h * Dh + i : (((i64)b * H + h) * S + s) * Dh + i;
        const i64 oi = out_layout == 0 ? (i64)tok * out_ld + (i64)h * Dh + i : (((i64)b * H + h) * S + s) * Dh + i;
        xf_u4 a = *(const xf_u4 *)(in + ii), c2 = *(const xf_u4 *)(in + ii + half);
        if (rot) {
            unsigned int *pa = (unsigned int *)&a, *pb = (unsigned int *)&c2;
            float cs[8], sn[8];
            if (pok) {
                const xf_f4 *cp = (const xf_f4 *)(cos_t + (i64)pos * half + i);
                const xf_f4 *sp = (const xf_f4 *)(sin_t + (i64)pos * half + i);
                const xf_f4 c0 = cp[0], c1 = cp[1], s0 = sp[0], s1 = sp[1];
                cs[0] = c0.x; cs[1] = c0.y; cs[2] = c0.z; cs[3] = c0.w; cs[4] = c1.x; cs[5] = c1.y; cs[6] = c1.z; cs[7] = c1.w;
                sn[0] = s0.x; sn[1] = s0.y; sn[2] = s0.z; sn[3] = s0.w; sn[4] = s1.x; sn[5] = s1.y; sn[6] = s1.z; sn[7] = s1.w;
            }
#pragma unroll
            for (int k = 0; k < 4; ++k) {
                float o1[2], o2[2];
#pragma unroll
                for (int e = 0; e < 2; ++e) {
                    const float x1 = bf2f((unsigned short)(pa[k] >> (16 * e)));
                    const float x2 = bf2f((unsigned short)(pb[k] >> (16 * e)));
                    if (pok) {
                        const float c = cs[2 * k + e], sv = sn[2 * k + e] * sign;
                        o1[e] = x1 * c - x2 * sv;
                        o2[e] = x1 * sv + x2 * c;
                    } else {
                        o1[e] = XF_NAN;
                        o2[e] = XF_NAN;
                    }
                }
                pa[k] = (unsigned int)f2bf(o1[0]) | ((unsigned int)f2bf(o1[1]) << 16);
                pb[k] = (unsigned int)f2bf(o2[0]) | ((unsigned int)f2bf(o2[1]) << 16);
            }
        }
        *(xf_u4 *)(out + oi) = a;
        *(xf_u4 *)(out + oi + half) = c2;
    }
}

---- shim cuda_runtime.h ----
// Minimal device-only shim replacing the (absent) CUDA runtime headers for nvcc -ptx.
// Provides launch built-ins, a few warp/atomic intrinsics via inline PTX, and libdevice math.
#pragma once
#define __CUDA_INCLUDE_COMPILER_INTERNAL_HEADERS__
#include "crt/host_defines.h"
struct __xf_u3 { unsigned x, y, z; };
#define __XF_SREG3(fn, reg) \
    static __device__ __forceinline__ __xf_u3 fn() { \
        __xf_u3 r; \
        asm("mov.u32 %0, %%" reg ".x;" : "=r"(r.x)); \
        asm("mov.u32 %0, %%" reg ".y;" : "=r"(r.y)); \
        asm("mov.u32 %0, %%" reg ".z;" : "=r"(r.z)); \
        return r; \
    }
__XF_SREG3(__xf_tid, "tid")
__XF_SREG3(__xf_ctaid, "ctaid")
__XF_SREG3(__xf_ntid, "ntid")
__XF_SREG3(__xf_nctaid, "nctaid")
#define threadIdx (__xf_tid())
#define blockIdx (__xf_ctaid())
#define blockDim (__xf_ntid())
#define gridDim (__xf_nctaid())
extern "C" {
__device__ float __nv_expf(float);
__device__ float __nv_erff(float);
__device__ float __nv_tanhf(float);
__device__ float __nv_logf(float);
__device__ float __nv_rsqrtf(float);
__device__ float __nv_sqrtf(float);
__device__ float __nv_fmaxf(float, float);
__device__ double __nv_pow(double, double);
__device__ double __nv_sqrt(double);
}
static __device__ __forceinline__ float __xf_expf(float x) { return __nv_expf(x); }
static __device__ __forceinline__ float __xf_erff(float x) { return __nv_erff(x); }
static __device__ __forceinline__ float __xf_tanhf(float x) { return __nv_tanhf(x); }
static __device__ __forceinline__ float __xf_logf(float x) { return __nv_logf(x); }
static __device__ __forceinline__ float __xf_rsqrtf(float x) { return __nv_rsqrtf(x); }
static __device__ __forceinline__ float __xf_sqrtf(float x) { return __nv_sqrtf(x); }
static __device__ __forceinline__ float __xf_fmaxf(float a, float b) { return __nv_fmaxf(a, b); }
static __device__ __forceinline__ double __xf_pow(double a, double b) { return __nv_pow(a, b); }
static __device__ __forceinline__ double __xf_sqrt(double a) { return __nv_sqrt(a); }
static __device__ __forceinline__ float __xf_int_as_float(int x) { float r; asm("mov.b32 %0, %1;" : "=f"(r) : "r"(x)); return r; }
static __device__ __forceinline__ float __xf_uint_as_float(unsigned x) { float r; asm("mov.b32 %0, %1;" : "=f"(r) : "r"(x)); return r; }
static __device__ __forceinline__ void __xf_syncthreads() { asm volatile("bar.sync 0;" ::: "memory"); }
static __device__ __forceinline__ float __xf_shfl_xor_sync(unsigned mask, float v, int lm) {
    float r; asm volatile("shfl.sync.bfly.b32 %0, %1, %2, 31, %3;" : "=f"(r) : "f"(v), "r"(lm), "r"(mask)); return r;
}
static __device__ __forceinline__ int __xf_shfl_xor_sync(unsigned mask, int v, int lm) {
    int r; asm volatile("shfl.sync.bfly.b32 %0, %1, %2, 31, %3;" : "=r"(r) : "r"(v), "r"(lm), "r"(mask)); return r;
}
static __device__ __forceinline__ float __xf_atomicAdd(float *p, float v) {
    float old; asm volatile("atom.add.f32 %0, [%1], %2;" : "=f"(old) : "l"(p), "f"(v) : "memory"); return old;
}

#define expf __xf_expf
#define erff __xf_erff
#define tanhf __xf_tanhf
#define logf __xf_logf
#define rsqrtf __xf_rsqrtf
#define sqrtf __xf_sqrtf
#define fmaxf __xf_fmaxf
#define pow __xf_pow
#define sqrt __xf_sqrt
#define __int_as_float __xf_int_as_float
#define __uint_as_float __xf_uint_as_float
#define __syncthreads __xf_syncthreads
#define __shfl_xor_sync __xf_shfl_xor_sync
#define atomicAdd __xf_atomicAdd
*/

#include "rt_cuda_bf16_gemv.h"

/* Vectorized training hot-path kernels (XF_HOT_PTX), appended to RT_CUDA_XFORM_PTX and resolved by name
 * (rt_xf_launch_hot). Generated with nvcc 12.8 -arch=sm_80 -ptx -O3 -I<shim dir> from the source below
 * (same shim cuda_runtime.h as above), ".version" pinned to 7.0 with the module header dropped; ptxas 12.8
 * and 13.3 report 0 bytes stack and spill on sm_80 and sm_90. RoPE and SwiGLU backward emit the same PTX
 * floating-point operation sequence as their generic kernels (agreement within JIT FMA-contraction rounding).

// Alien-ML XFORM training hot-path kernels (vectorized, 32-bit index math).
// Regenerate: nvcc -arch=sm_80 -ptx -O3 xf_hot.cu, then pin ".version 7.0" and append the entries
// (without the module header) to RT_CUDA_XFORM_PTX. RoPE and SwiGLU backward evaluate the same
// expressions as their generic kernels (agreement within FMA-contraction rounding, at most 1 ulp).

typedef long long i64;
struct __align__(8) h_u2 { unsigned x, y; };
extern "C" __device__ float __nv_fmaf(float, float, float);
struct __align__(16) h_f4 { float x, y, z, w; };

__device__ __forceinline__ float h_bf2f(unsigned short u) { return __uint_as_float(((unsigned)u) << 16); }
__device__ __forceinline__ unsigned short h_f2bf(float x) {
    unsigned short r;
    asm("cvt.rn.bf16.f32 %0, %1;" : "=h"(r) : "f"(x));
    return r;
}

// Loads 4 consecutive elements (f32: one 16-byte load, bf16: one 8-byte load).
__device__ __forceinline__ void h_ld4(const void *p, i64 i, int bf, float (&v)[4]) {
    if (bf) {
        h_u2 u = *reinterpret_cast<const h_u2 *>(static_cast<const unsigned short *>(p) + i);
        v[0] = __uint_as_float(u.x << 16);
        v[1] = __uint_as_float(u.x & 0xffff0000u);
        v[2] = __uint_as_float(u.y << 16);
        v[3] = __uint_as_float(u.y & 0xffff0000u);
    } else {
        h_f4 f = *reinterpret_cast<const h_f4 *>(static_cast<const float *>(p) + i);
        v[0] = f.x; v[1] = f.y; v[2] = f.z; v[3] = f.w;
    }
}

__device__ __forceinline__ void h_st4(void *p, i64 i, int bf, const float (&v)[4]) {
    if (bf) {
        h_u2 u;
        u.x = (unsigned)h_f2bf(v[0]) | ((unsigned)h_f2bf(v[1]) << 16);
        u.y = (unsigned)h_f2bf(v[2]) | ((unsigned)h_f2bf(v[3]) << 16);
        *reinterpret_cast<h_u2 *>(static_cast<unsigned short *>(p) + i) = u;
    } else {
        h_f4 f = {v[0], v[1], v[2], v[3]};
        *reinterpret_cast<h_f4 *>(static_cast<float *>(p) + i) = f;
    }
}

// NeoX RoPE + head-layout permute, 4 rotation pairs per thread (alien_xf_rope with Dh % 8 == 0,
// 4-element aligned views and fewer than 2^31 quads). Same arguments as alien_xf_rope.
extern "C" __global__ void alien_xf_rope_v4(const void *in0, const void *in1, const void *in2, void *out0,
                                            void *out1, void *out2, const float *cos_t, const float *sin_t,
                                            int B, int S, int H, int Dh, int n_rot, int in_layout, int in_ld,
                                            int out_layout, int out_ld, const int *pos_ptr, int pos_off,
                                            int P, float sign, int dt) {
    int g = blockIdx.y;
    const void *in = g == 0 ? in0 : (g == 1 ? in1 : in2);
    void *out = g == 0 ? out0 : (g == 1 ? out1 : out2);
    if (!in || !out) return;
    unsigned half = (unsigned)Dh >> 1, quads = half >> 2;
    unsigned total = (unsigned)B * (unsigned)S * (unsigned)H * quads;
    unsigned e = blockIdx.x * blockDim.x + threadIdx.x;
    if (e >= total) return;
    unsigned i = (e % quads) << 2;
    unsigned t = e / quads;
    unsigned h = t % (unsigned)H;
    unsigned tok = t / (unsigned)H;
    unsigned s = tok % (unsigned)S;
    unsigned b = tok / (unsigned)S;
    i64 ii = in_layout == 0 ? (i64)tok * in_ld + (i64)h * Dh + i : ((i64)(b * H + h) * S + s) * Dh + i;
    i64 oi = out_layout == 0 ? (i64)tok * out_ld + (i64)h * Dh + i : ((i64)(b * H + h) * S + s) * Dh + i;
    float x1[4], x2[4], o1[4], o2[4];
    h_ld4(in, ii, dt & 1, x1);
    h_ld4(in, ii + half, dt & 1, x2);
    if (g < n_rot) {
        int pos = (int)s + pos_off + (pos_ptr ? *pos_ptr : 0);
        if (pos >= 0 && pos < P) {
            h_f4 c4 = *reinterpret_cast<const h_f4 *>(cos_t + (i64)pos * half + i);
            h_f4 s4 = *reinterpret_cast<const h_f4 *>(sin_t + (i64)pos * half + i);
            float c[4] = {c4.x, c4.y, c4.z, c4.w}, sn[4] = {s4.x, s4.y, s4.z, s4.w};
#pragma unroll
            for (int k = 0; k < 4; ++k) {
                float snk = sn[k] * sign;
                o1[k] = x1[k] * c[k] - x2[k] * snk;
                o2[k] = __nv_fmaf(x2[k], c[k], x1[k] * snk);  // the generic kernel's contraction
            }
        } else {
#pragma unroll
            for (int k = 0; k < 4; ++k) o1[k] = o2[k] = __int_as_float(0x7fffffff);
        }
    } else {
#pragma unroll
        for (int k = 0; k < 4; ++k) { o1[k] = x1[k]; o2[k] = x2[k]; }
    }
    h_st4(out, oi, (dt >> 1) & 1, o1);
    h_st4(out, oi + half, (dt >> 1) & 1, o2);
}

// SwiGLU backward, 4 columns per thread (alien_xf_swiglu_bwd with F, ld_in, ld_out % 4 == 0 and
// 4-element aligned views). dt bits: 0 gate, 1 up, 2 dy, 3 dgate, 4 dup.
extern "C" __global__ void alien_xf_swiglu_bwd_v4(const void *gate, const void *up, const void *dy,
                                                  void *dgate, void *dup, int M, int F, int ld_in,
                                                  int ld_out, int dt) {
    unsigned qf = (unsigned)F >> 2;
    unsigned e = blockIdx.x * blockDim.x + threadIdx.x;
    if (e >= (unsigned)M * qf) return;
    unsigned row = e / qf, col = (e % qf) << 2;
    i64 ii = (i64)row * ld_in + col, io = (i64)row * ld_out + col;
    float g[4], u[4], d[4], dg[4], du[4];
    h_ld4(gate, ii, dt & 1, g);
    h_ld4(up, ii, (dt >> 1) & 1, u);
    h_ld4(dy, (i64)row * F + col, (dt >> 2) & 1, d);
#pragma unroll
    for (int k = 0; k < 4; ++k) {
        float sg = 1.f / (1.f + expf(-g[k]));
        float sl = g[k] / (1.f + expf(-g[k]));
        float dsl = d[k] * u[k];
        dg[k] = dsl * sg * (1.f + g[k] * (1.f - sg));
        du[k] = d[k] * sl;
    }
    h_st4(dgate, io, (dt >> 3) & 1, dg);
    h_st4(dup, io, (dt >> 4) & 1, du);
}

// Sum over the whole (1-D) block; sh holds 32 floats. Every thread must call it.
__device__ __forceinline__ float h_block_sum(float v, float *sh) {
#pragma unroll
    for (int o = 16; o > 0; o >>= 1) v += __shfl_xor_sync(0xffffffffu, v, o);
    int lane = threadIdx.x & 31, w = threadIdx.x >> 5, nw = (blockDim.x + 31) >> 5;
    if (nw == 1) return v;
    if (lane == 0) sh[w] = v;
    __syncthreads();
    float t = lane < nw ? sh[lane] : 0.f;
#pragma unroll
    for (int o = 16; o > 0; o >>= 1) t += __shfl_xor_sync(0xffffffffu, t, o);
    return t;
}

// RMSNorm backward input gradient, one row per block and 4 columns per thread (D % 4 == 0 and
// 4-element aligned views): xh = x*inv; g = dy*w; dx = inv*(g - xh*mean(g*xh)) + dres; dx2 = dx.
// dt bits: 0 dy, 1 x, 2 w, 3 dres, 4 dx, 5 dx2. The weight gradient is alien_xf_rmsnorm_dw_v4.
extern "C" __global__ void alien_xf_rmsnorm_dx_v4(const void *dy, const void *x, const void *w,
                                                  const float *inv, const void *dres, void *dx,
                                                  void *dx2, int M, int D, int dt) {
    __shared__ float sh[32];
    int row = blockIdx.x;
    int j = threadIdx.x << 2;
    bool on = j < D;
    i64 base = (i64)row * D + j;
    float ir = inv[row];
    float g[4] = {0.f, 0.f, 0.f, 0.f}, xh[4] = {0.f, 0.f, 0.f, 0.f};
    float dot = 0.f;
    if (on) {
        float dv[4], xv[4], wv[4] = {1.f, 1.f, 1.f, 1.f};
        h_ld4(dy, base, dt & 1, dv);
        h_ld4(x, base, (dt >> 1) & 1, xv);
        if (w) h_ld4(w, j, (dt >> 2) & 1, wv);
#pragma unroll
        for (int k = 0; k < 4; ++k) {
            xh[k] = xv[k] * ir;
            g[k] = w ? dv[k] * wv[k] : dv[k];
            dot += g[k] * xh[k];
        }
    }
    float mdot = h_block_sum(dot, sh) / (float)D;
    if (!on) return;
    float o[4];
#pragma unroll
    for (int k = 0; k < 4; ++k) o[k] = ir * (g[k] - xh[k] * mdot);
    if (dres) {
        float r[4];
        h_ld4(dres, base, (dt >> 3) & 1, r);
#pragma unroll
        for (int k = 0; k < 4; ++k) o[k] += r[k];
    }
    h_st4(dx, base, (dt >> 4) & 1, o);
    if (dx2) h_st4(dx2, base, (dt >> 5) & 1, o);
}

// RMSNorm weight gradient dw[j] += sum_rows dy*(x*inv), 4 columns per thread. Block (32, 8): the 8
// row lanes of a block stride over a slice of rows, reduce in shared memory, then add atomically.
// dt bits: 0 dy, 1 x.
extern "C" __global__ void alien_xf_rmsnorm_dw_v4(const void *dy, const void *x, const float *inv,
                                                  float *dw, int M, int D, int rows_per_block, int dt) {
    __shared__ float part[8][32 * 4 + 4];
    int j = (blockIdx.x * 32 + threadIdx.x) << 2;
    int r0 = blockIdx.y * rows_per_block;
    int r1 = M < r0 + rows_per_block ? M : r0 + rows_per_block;
    float acc[4] = {0.f, 0.f, 0.f, 0.f};
    if (j < D) {
        for (int r = r0 + threadIdx.y; r < r1; r += 8) {
            float dv[4], xv[4];
            i64 base = (i64)r * D + j;
            h_ld4(dy, base, dt & 1, dv);
            h_ld4(x, base, (dt >> 1) & 1, xv);
            float ir = inv[r];
#pragma unroll
            for (int k = 0; k < 4; ++k) acc[k] += dv[k] * (xv[k] * ir);
        }
    }
#pragma unroll
    for (int k = 0; k < 4; ++k) part[threadIdx.y][threadIdx.x * 4 + k] = acc[k];
    __syncthreads();
    if (threadIdx.y == 0 && j < D) {
#pragma unroll
        for (int k = 0; k < 4; ++k) {
            float t = part[0][threadIdx.x * 4 + k];
#pragma unroll
            for (int yy = 1; yy < 8; ++yy) t += part[yy][threadIdx.x * 4 + k];
            atomicAdd(dw + j + k, t);
        }
    }
}

// SwiGLU forward, 4 columns per thread (alien_xf_swiglu_fwd with F % 4 == 0, ld_in % 4 == 0 and 4-element
// aligned views): y = silu(gate) * up. dt bits: 0 gate, 1 up, 2 y.
extern "C" __global__ void alien_xf_swiglu_fwd_v4(const void *gate, const void *up, void *y, int M, int F,
                                                  int ld_in, int dt) {
    unsigned qf = (unsigned)F >> 2;
    unsigned e = blockIdx.x * blockDim.x + threadIdx.x;
    if (e >= (unsigned)M * qf) return;
    unsigned row = e / qf, col = (e % qf) << 2;
    i64 ii = (i64)row * ld_in + col;
    float g[4], u[4], o[4];
    h_ld4(gate, ii, dt & 1, g);
    h_ld4(up, ii, (dt >> 1) & 1, u);
#pragma unroll
    for (int k = 0; k < 4; ++k) {
        float sl = g[k] / (1.f + expf(-g[k]));
        o[k] = sl * u[k];
    }
    h_st4(y, (i64)row * F + col, (dt >> 2) & 1, o);
}

// Fused (residual-add +) RMSNorm / LayerNorm forward, one row per block and 4 columns per thread
// (alien_xf_norm_fwd with D % 4 == 0 and 4-element aligned views; same arguments and dt bits).
extern "C" __global__ void alien_xf_norm_fwd_v4(const void *x, const void *r, const void *rbias,
                                                const void *w, const void *b, void *xsum, void *y,
                                                float *inv_out, int M, int D, float eps, int dt, int ln) {
    __shared__ float sh[32];
    int row = blockIdx.x;
    int j = threadIdx.x << 2;
    bool on = j < D;
    i64 base = (i64)row * D + j;
    float v[4] = {0.f, 0.f, 0.f, 0.f};
    float s1 = 0.f;
    if (on) {
        h_ld4(x, base, dt & 1, v);
        if (r) {
            float t[4];
            h_ld4(r, base, (dt >> 1) & 1, t);
#pragma unroll
            for (int k = 0; k < 4; ++k) v[k] += t[k];
        }
        if (rbias) {
            float t[4];
            h_ld4(rbias, j, (dt >> 2) & 1, t);
#pragma unroll
            for (int k = 0; k < 4; ++k) v[k] += t[k];
        }
        if (xsum) h_st4(xsum, base, (dt >> 5) & 1, v);
#pragma unroll
        for (int k = 0; k < 4; ++k) s1 += v[k];
    }
    float mean = 0.f;
    if (ln) {
        mean = h_block_sum(s1, sh) / (float)D;
        __syncthreads();
    }
    float ss = 0.f;
    if (on) {
#pragma unroll
        for (int k = 0; k < 4; ++k) { float c = v[k] - mean; ss += c * c; }
    }
    float tot = h_block_sum(ss, sh);
    float inv = rsqrtf(tot / (float)D + eps);
    if (inv_out && threadIdx.x == 0) inv_out[row] = inv;
    if (!on) return;
    float wv[4] = {1.f, 1.f, 1.f, 1.f}, bv[4] = {0.f, 0.f, 0.f, 0.f}, o[4];
    if (w) h_ld4(w, j, (dt >> 3) & 1, wv);
    if (b) h_ld4(b, j, (dt >> 4) & 1, bv);
#pragma unroll
    for (int k = 0; k < 4; ++k) {
        o[k] = (v[k] - mean) * inv;
        if (w) o[k] = o[k] * wv[k];
        if (b) o[k] = o[k] + bv[k];
    }
    h_st4(y, base, (dt >> 6) & 1, o);
}

// Fused (residual-add +) RMSNorm / LayerNorm forward, 8 columns per thread.
// Handles D up to 8192 (1024 threads * 8 elements). Same args as norm_fwd_v4.
extern "C" __global__ void alien_xf_norm_fwd_v8(const void *x, const void *r, const void *rbias,
                                                const void *w, const void *b, void *xsum, void *y,
                                                float *inv_out, int M, int D, float eps, int dt, int ln) {
    __shared__ float sh[32];
    int row = blockIdx.x;
    int j0 = threadIdx.x << 3;
    bool on = j0 < D;
    i64 base = (i64)row * D + j0;
    float va[4] = {0,0,0,0}, vb[4] = {0,0,0,0};
    float s1 = 0.f;
    if (on) {
        h_ld4(x, base, dt & 1, va);
        h_ld4(x, base + 4, dt & 1, vb);
        if (r) {
            float t[4];
            h_ld4(r, base, (dt >> 1) & 1, t);
#pragma unroll
            for (int k = 0; k < 4; ++k) va[k] += t[k];
            h_ld4(r, base + 4, (dt >> 1) & 1, t);
#pragma unroll
            for (int k = 0; k < 4; ++k) vb[k] += t[k];
        }
        if (rbias) {
            float t[4];
            h_ld4(rbias, j0, (dt >> 2) & 1, t);
#pragma unroll
            for (int k = 0; k < 4; ++k) va[k] += t[k];
            h_ld4(rbias, j0 + 4, (dt >> 2) & 1, t);
#pragma unroll
            for (int k = 0; k < 4; ++k) vb[k] += t[k];
        }
        if (xsum) {
            h_st4(xsum, base, (dt >> 5) & 1, va);
            h_st4(xsum, base + 4, (dt >> 5) & 1, vb);
        }
#pragma unroll
        for (int k = 0; k < 4; ++k) s1 += va[k] + vb[k];
    }
    float mean = 0.f;
    if (ln) {
        mean = h_block_sum(s1, sh) / (float)D;
        __syncthreads();
    }
    float ss = 0.f;
    if (on) {
#pragma unroll
        for (int k = 0; k < 4; ++k) {
            float ca = va[k] - mean, cb = vb[k] - mean;
            ss += ca * ca + cb * cb;
        }
    }
    float tot = h_block_sum(ss, sh);
    float inv = rsqrtf(tot / (float)D + eps);
    if (inv_out && threadIdx.x == 0) inv_out[row] = inv;
    if (!on) return;
    float wa[4] = {1,1,1,1}, wb[4] = {1,1,1,1}, ba[4] = {0,0,0,0}, bb[4] = {0,0,0,0}, oa[4], ob[4];
    if (w) { h_ld4(w, j0, (dt >> 3) & 1, wa); h_ld4(w, j0 + 4, (dt >> 3) & 1, wb); }
    if (b) { h_ld4(b, j0, (dt >> 4) & 1, ba); h_ld4(b, j0 + 4, (dt >> 4) & 1, bb); }
#pragma unroll
    for (int k = 0; k < 4; ++k) {
        oa[k] = (va[k] - mean) * inv;
        ob[k] = (vb[k] - mean) * inv;
        if (w) { oa[k] *= wa[k]; ob[k] *= wb[k]; }
        if (b) { oa[k] += ba[k]; ob[k] += bb[k]; }
    }
    h_st4(y, base, (dt >> 6) & 1, oa);
    h_st4(y, base + 4, (dt >> 6) & 1, ob);
}

// RMSNorm backward dx, 8 elements per thread.
extern "C" __global__ void alien_xf_rmsnorm_dx_v8(const void *dy, const void *x, const void *w,
                                                   const float *inv, const void *dres, void *dx,
                                                   void *dx2, int M, int D, int dt) {
    __shared__ float sh[32];
    int row = blockIdx.x;
    if (row >= M) return;
    int j0 = threadIdx.x << 3;
    bool on = j0 < D;
    i64 base = (i64)row * D + j0;
    float iv = inv[row];
    float dya[4]={0,0,0,0}, dyb[4]={0,0,0,0};
    float xa[4]={0,0,0,0}, xb[4]={0,0,0,0};
    float wa[4]={1,1,1,1}, wb[4]={1,1,1,1};
    float dot = 0.f;
    if (on) {
        h_ld4(dy, base, dt & 1, dya);
        h_ld4(dy, base + 4, dt & 1, dyb);
        h_ld4(x, base, (dt >> 1) & 1, xa);
        h_ld4(x, base + 4, (dt >> 1) & 1, xb);
        if (w) { h_ld4(w, j0, (dt >> 2) & 1, wa); h_ld4(w, j0 + 4, (dt >> 2) & 1, wb); }
#pragma unroll
        for (int k = 0; k < 4; ++k) {
            float ga = dya[k] * wa[k], gb = dyb[k] * wb[k];
            float xha = xa[k] * iv, xhb = xb[k] * iv;
            dot += ga * xha + gb * xhb;
        }
    }
    float mean_dot = h_block_sum(dot, sh) / (float)D;
    if (!on) return;
    float oa[4], ob[4];
#pragma unroll
    for (int k = 0; k < 4; ++k) {
        float ga = dya[k] * wa[k], gb = dyb[k] * wb[k];
        float xha = xa[k] * iv, xhb = xb[k] * iv;
        oa[k] = iv * (ga - xha * mean_dot);
        ob[k] = iv * (gb - xhb * mean_dot);
    }
    if (dres) {
        float ra[4], rb[4];
        h_ld4(dres, base, (dt >> 3) & 1, ra);
        h_ld4(dres, base + 4, (dt >> 3) & 1, rb);
#pragma unroll
        for (int k = 0; k < 4; ++k) { oa[k] += ra[k]; ob[k] += rb[k]; }
    }
    h_st4(dx, base, (dt >> 4) & 1, oa);
    h_st4(dx, base + 4, (dt >> 4) & 1, ob);
    if (dx2) {
        h_st4(dx2, base, (dt >> 5) & 1, oa);
        h_st4(dx2, base + 4, (dt >> 5) & 1, ob);
    }
}

// RMSNorm backward dw, 8 elements per thread. No early return before __syncthreads.
extern "C" __global__ void alien_xf_rmsnorm_dw_v8(const void *dy, const void *x, const float *inv,
                                                   float *dw, int M, int D, int rows, int dt) {
    __shared__ float part[8][260]; // +4 padding avoids 4-way bank conflicts
    int col0 = (blockIdx.x * 32 + threadIdx.x) << 3;
    float acc[8] = {0,0,0,0,0,0,0,0};
    if (col0 < D) {
        int row0 = blockIdx.y * rows, row_end = row0 + rows;
        if (row_end > M) row_end = M;
        for (int r = row0 + (int)threadIdx.y; r < row_end; r += (int)blockDim.y) {
            i64 base = (i64)r * D + col0;
            float iv = inv[r], dv[4], xv[4];
            h_ld4(dy, base, dt & 1, dv);
            h_ld4(x, base, (dt >> 1) & 1, xv);
#pragma unroll
            for (int k = 0; k < 4; ++k) acc[k] += dv[k] * xv[k] * iv;
            h_ld4(dy, base + 4, dt & 1, dv);
            h_ld4(x, base + 4, (dt >> 1) & 1, xv);
#pragma unroll
            for (int k = 0; k < 4; ++k) acc[4 + k] += dv[k] * xv[k] * iv;
        }
    }
#pragma unroll
    for (int k = 0; k < 8; ++k) part[threadIdx.y][threadIdx.x * 8 + k] = acc[k];
    __syncthreads();
    if (threadIdx.y == 0 && col0 < D) {
        float t[8];
#pragma unroll
        for (int k = 0; k < 8; ++k) t[k] = part[0][threadIdx.x * 8 + k];
        for (int yy = 1; yy < 8; ++yy)
            for (int k = 0; k < 8; ++k) t[k] += part[yy][threadIdx.x * 8 + k];
        for (int k = 0; k < 8; ++k) atomicAdd(dw + col0 + k, t[k]);
    }
}
*/

#define XF_HOT_PTX \
    ".visible .entry alien_xf_rope_v4(\n" \
    " .param .u64 alien_xf_rope_v4_param_0,\n" \
    " .param .u64 alien_xf_rope_v4_param_1,\n" \
    " .param .u64 alien_xf_rope_v4_param_2,\n" \
    " .param .u64 alien_xf_rope_v4_param_3,\n" \
    " .param .u64 alien_xf_rope_v4_param_4,\n" \
    " .param .u64 alien_xf_rope_v4_param_5,\n" \
    " .param .u64 alien_xf_rope_v4_param_6,\n" \
    " .param .u64 alien_xf_rope_v4_param_7,\n" \
    " .param .u32 alien_xf_rope_v4_param_8,\n" \
    " .param .u32 alien_xf_rope_v4_param_9,\n" \
    " .param .u32 alien_xf_rope_v4_param_10,\n" \
    " .param .u32 alien_xf_rope_v4_param_11,\n" \
    " .param .u32 alien_xf_rope_v4_param_12,\n" \
    " .param .u32 alien_xf_rope_v4_param_13,\n" \
    " .param .u32 alien_xf_rope_v4_param_14,\n" \
    " .param .u32 alien_xf_rope_v4_param_15,\n" \
    " .param .u32 alien_xf_rope_v4_param_16,\n" \
    " .param .u64 alien_xf_rope_v4_param_17,\n" \
    " .param .u32 alien_xf_rope_v4_param_18,\n" \
    " .param .u32 alien_xf_rope_v4_param_19,\n" \
    " .param .f32 alien_xf_rope_v4_param_20,\n" \
    " .param .u32 alien_xf_rope_v4_param_21\n" \
    ")\n" \
    "{\n" \
    " .reg .pred  %p<20>;\n" \
    " .reg .b16  %rs<9>;\n" \
    " .reg .f32  %f<122>;\n" \
    " .reg .b32  %r<76>;\n" \
    " .reg .b64  %rd<87>;\n" \
    " ld.param.u64  %rd83, [alien_xf_rope_v4_param_0];\n" \
    " ld.param.u64  %rd17, [alien_xf_rope_v4_param_1];\n" \
    " ld.param.u64  %rd18, [alien_xf_rope_v4_param_2];\n" \
    " ld.param.u64  %rd84, [alien_xf_rope_v4_param_3];\n" \
    " ld.param.u64  %rd20, [alien_xf_rope_v4_param_4];\n" \
    " ld.param.u64  %rd21, [alien_xf_rope_v4_param_5];\n" \
    " ld.param.u64  %rd22, [alien_xf_rope_v4_param_6];\n" \
    " ld.param.u64  %rd23, [alien_xf_rope_v4_param_7];\n" \
    " ld.param.u32  %r14, [alien_xf_rope_v4_param_8];\n" \
    " ld.param.u32  %r15, [alien_xf_rope_v4_param_9];\n" \
    " ld.param.u32  %r16, [alien_xf_rope_v4_param_10];\n" \
    " ld.param.u32  %r17, [alien_xf_rope_v4_param_11];\n" \
    " ld.param.u32  %r18, [alien_xf_rope_v4_param_12];\n" \
    " ld.param.u32  %r19, [alien_xf_rope_v4_param_13];\n" \
    " ld.param.u32  %r20, [alien_xf_rope_v4_param_14];\n" \
    " ld.param.u32  %r21, [alien_xf_rope_v4_param_15];\n" \
    " ld.param.u32  %r22, [alien_xf_rope_v4_param_16];\n" \
    " ld.param.u64  %rd24, [alien_xf_rope_v4_param_17];\n" \
    " ld.param.u32  %r23, [alien_xf_rope_v4_param_18];\n" \
    " ld.param.u32  %r24, [alien_xf_rope_v4_param_19];\n" \
    " ld.param.f32  %f45, [alien_xf_rope_v4_param_20];\n" \
    " ld.param.u32  %r25, [alien_xf_rope_v4_param_21];\n" \
    " mov.u32 %r27, %ctaid.y;\n" \
    " setp.eq.s32  %p1, %r27, 0;\n" \
    " @%p1 bra  $L__BB0_2;\n" \
    " setp.eq.s32  %p2, %r27, 1;\n" \
    " selp.b64  %rd83, %rd17, %rd18, %p2;\n" \
    "$L__BB0_2:\n" \
    " cvta.to.global.u64  %rd3, %rd83;\n" \
    " @%p1 bra  $L__BB0_4;\n" \
    " setp.eq.s32  %p4, %r27, 1;\n" \
    " selp.b64  %rd84, %rd20, %rd21, %p4;\n" \
    "$L__BB0_4:\n" \
    " cvta.to.global.u64  %rd6, %rd84;\n" \
    " setp.eq.s64  %p5, %rd84, 0;\n" \
    " setp.eq.s64  %p6, %rd83, 0;\n" \
    " or.pred   %p7, %p6, %p5;\n" \
    " @%p7 bra  $L__BB0_30;\n" \
    " mul.lo.s32  %r38, %r15, %r14;\n" \
    " mul.lo.s32  %r39, %r38, %r16;\n" \
    " shr.u32  %r2, %r17, 3;\n" \
    " mul.lo.s32  %r40, %r39, %r2;\n" \
    " mov.u32 %r29, %ctaid.x;\n" \
    " mov.u32 %r32, %ntid.x;\n" \
    " mov.u32 %r35, %tid.x;\n" \
    " mad.lo.s32  %r3, %r32, %r29, %r35;\n" \
    " setp.ge.u32  %p8, %r3, %r40;\n" \
    " @%p8 bra  $L__BB0_30;\n" \
    " div.u32  %r41, %r3, %r2;\n" \
    " mul.lo.s32  %r42, %r41, %r2;\n" \
    " sub.s32  %r43, %r3, %r42;\n" \
    " shl.b32  %r4, %r43, 2;\n" \
    " div.u32  %r6, %r41, %r16;\n" \
    " mul.lo.s32  %r44, %r6, %r16;\n" \
    " sub.s32  %r5, %r41, %r44;\n" \
    " div.u32  %r8, %r6, %r15;\n" \
    " mul.lo.s32  %r45, %r8, %r15;\n" \
    " sub.s32  %r7, %r6, %r45;\n" \
    " setp.eq.s32  %p9, %r19, 0;\n" \
    " @%p9 bra  $L__BB0_8;\n" \
    " mad.lo.s32  %r46, %r8, %r16, %r5;\n" \
    " cvt.u64.u32  %rd25, %r46;\n" \
    " cvt.s64.s32  %rd26, %r15;\n" \
    " mul.lo.s64  %rd27, %rd25, %rd26;\n" \
    " cvt.u64.u32  %rd28, %r7;\n" \
    " add.s64  %rd29, %rd27, %rd28;\n" \
    " cvt.s64.s32  %rd30, %r17;\n" \
    " mul.lo.s64  %rd31, %rd29, %rd30;\n" \
    " cvt.u64.u32  %rd32, %r4;\n" \
    " add.s64  %rd85, %rd31, %rd32;\n" \
    " bra.uni  $L__BB0_9;\n" \
    "$L__BB0_8:\n" \
    " cvt.u64.u32  %rd33, %r6;\n" \
    " cvt.s64.s32  %rd34, %r20;\n" \
    " mul.lo.s64  %rd35, %rd33, %rd34;\n" \
    " cvt.s64.s32  %rd36, %r17;\n" \
    " cvt.u64.u32  %rd37, %r5;\n" \
    " mul.lo.s64  %rd38, %rd37, %rd36;\n" \
    " cvt.u64.u32  %rd39, %r4;\n" \
    " add.s64  %rd40, %rd38, %rd39;\n" \
    " add.s64  %rd85, %rd40, %rd35;\n" \
    "$L__BB0_9:\n" \
    " setp.eq.s32  %p10, %r21, 0;\n" \
    " @%p10 bra  $L__BB0_11;\n" \
    " mad.lo.s32  %r47, %r8, %r16, %r5;\n" \
    " cvt.u64.u32  %rd41, %r47;\n" \
    " cvt.s64.s32  %rd42, %r15;\n" \
    " mul.lo.s64  %rd43, %rd41, %rd42;\n" \
    " cvt.u64.u32  %rd44, %r7;\n" \
    " add.s64  %rd45, %rd43, %rd44;\n" \
    " cvt.s64.s32  %rd46, %r17;\n" \
    " mul.lo.s64  %rd47, %rd45, %rd46;\n" \
    " cvt.u64.u32  %rd48, %r4;\n" \
    " add.s64  %rd86, %rd47, %rd48;\n" \
    " bra.uni  $L__BB0_12;\n" \
    "$L__BB0_11:\n" \
    " cvt.u64.u32  %rd49, %r6;\n" \
    " cvt.s64.s32  %rd50, %r22;\n" \
    " mul.lo.s64  %rd51, %rd49, %rd50;\n" \
    " cvt.s64.s32  %rd52, %r17;\n" \
    " cvt.u64.u32  %rd53, %r5;\n" \
    " mul.lo.s64  %rd54, %rd53, %rd52;\n" \
    " cvt.u64.u32  %rd55, %r4;\n" \
    " add.s64  %rd56, %rd54, %rd55;\n" \
    " add.s64  %rd86, %rd56, %rd51;\n" \
    "$L__BB0_12:\n" \
    " and.b32   %r9, %r25, 1;\n" \
    " setp.eq.s32  %p11, %r9, 0;\n" \
    " @%p11 bra  $L__BB0_14;\n" \
    " bra.uni  $L__BB0_13;\n" \
    "$L__BB0_14:\n" \
    " shl.b64  %rd59, %rd85, 2;\n" \
    " add.s64  %rd60, %rd3, %rd59;\n" \
    " ld.global.v4.f32  {%f117, %f116, %f115, %f114}, [%rd60];\n" \
    " bra.uni  $L__BB0_15;\n" \
    "$L__BB0_13:\n" \
    " shl.b64  %rd57, %rd85, 1;\n" \
    " add.s64  %rd58, %rd3, %rd57;\n" \
    " ld.global.v2.u32  {%r52, %r53}, [%rd58];\n" \
    " shl.b32  %r48, %r52, 16;\n" \
    " mov.b32 %f117, %r48;\n" \
    " and.b32   %r49, %r52, -65536;\n" \
    " mov.b32 %f116, %r49;\n" \
    " shl.b32  %r50, %r53, 16;\n" \
    " mov.b32 %f115, %r50;\n" \
    " and.b32   %r51, %r53, -65536;\n" \
    " mov.b32 %f114, %r51;\n" \
    "$L__BB0_15:\n" \
    " shr.u32  %r56, %r17, 1;\n" \
    " cvt.u64.u32  %rd13, %r56;\n" \
    " add.s64  %rd14, %rd85, %rd13;\n" \
    " @%p11 bra  $L__BB0_17;\n" \
    " bra.uni  $L__BB0_16;\n" \
    "$L__BB0_17:\n" \
    " shl.b64  %rd63, %rd14, 2;\n" \
    " add.s64  %rd64, %rd3, %rd63;\n" \
    " ld.global.v4.f32  {%f121, %f120, %f119, %f118}, [%rd64];\n" \
    " bra.uni  $L__BB0_18;\n" \
    "$L__BB0_16:\n" \
    " shl.b64  %rd61, %rd14, 1;\n" \
    " add.s64  %rd62, %rd3, %rd61;\n" \
    " ld.global.v2.u32  {%r61, %r62}, [%rd62];\n" \
    " shl.b32  %r57, %r61, 16;\n" \
    " mov.b32 %f121, %r57;\n" \
    " and.b32   %r58, %r61, -65536;\n" \
    " mov.b32 %f120, %r58;\n" \
    " shl.b32  %r59, %r62, 16;\n" \
    " mov.b32 %f119, %r59;\n" \
    " and.b32   %r60, %r62, -65536;\n" \
    " mov.b32 %f118, %r60;\n" \
    "$L__BB0_18:\n" \
    " setp.ge.s32  %p13, %r27, %r18;\n" \
    " @%p13 bra  $L__BB0_24;\n" \
    " setp.eq.s64  %p14, %rd24, 0;\n" \
    " mov.u32  %r75, 0;\n" \
    " @%p14 bra  $L__BB0_21;\n" \
    " cvta.to.global.u64  %rd65, %rd24;\n" \
    " ld.global.u32  %r75, [%rd65];\n" \
    "$L__BB0_21:\n" \
    " add.s32  %r66, %r7, %r23;\n" \
    " add.s32  %r12, %r66, %r75;\n" \
    " setp.gt.s32  %p15, %r12, -1;\n" \
    " setp.lt.s32  %p16, %r12, %r24;\n" \
    " and.pred   %p17, %p15, %p16;\n" \
    " @%p17 bra  $L__BB0_23;\n" \
    " bra.uni  $L__BB0_22;\n" \
    "$L__BB0_23:\n" \
    " cvt.s64.s32  %rd66, %r12;\n" \
    " mul.lo.s64  %rd67, %rd66, %rd13;\n" \
    " cvt.u64.u32  %rd68, %r4;\n" \
    " add.s64  %rd69, %rd67, %rd68;\n" \
    " cvta.to.global.u64  %rd70, %rd22;\n" \
    " shl.b64  %rd71, %rd69, 2;\n" \
    " add.s64  %rd72, %rd70, %rd71;\n" \
    " ld.global.v4.f32  {%f66, %f67, %f68, %f69}, [%rd72];\n" \
    " cvta.to.global.u64  %rd73, %rd23;\n" \
    " add.s64  %rd74, %rd73, %rd71;\n" \
    " ld.global.v4.f32  {%f74, %f75, %f76, %f77}, [%rd74];\n" \
    " mul.f32  %f82, %f74, %f45;\n" \
    " mul.f32  %f83, %f117, %f66;\n" \
    " mul.f32  %f84, %f82, %f121;\n" \
    " sub.f32  %f29, %f83, %f84;\n" \
    " mul.f32  %f85, %f82, %f117;\n" \
    " fma.rn.f32  %f121, %f121, %f66, %f85;\n" \
    " mul.f32  %f86, %f75, %f45;\n" \
    " mul.f32  %f87, %f116, %f67;\n" \
    " mul.f32  %f88, %f86, %f120;\n" \
    " sub.f32  %f31, %f87, %f88;\n" \
    " mul.f32  %f89, %f86, %f116;\n" \
    " fma.rn.f32  %f120, %f120, %f67, %f89;\n" \
    " mul.f32  %f90, %f76, %f45;\n" \
    " mul.f32  %f91, %f115, %f68;\n" \
    " mul.f32  %f92, %f90, %f119;\n" \
    " sub.f32  %f33, %f91, %f92;\n" \
    " mul.f32  %f93, %f90, %f115;\n" \
    " fma.rn.f32  %f119, %f119, %f68, %f93;\n" \
    " mul.f32  %f94, %f77, %f45;\n" \
    " mul.f32  %f95, %f114, %f69;\n" \
    " mul.f32  %f96, %f94, %f118;\n" \
    " sub.f32  %f35, %f95, %f96;\n" \
    " mul.f32  %f97, %f94, %f114;\n" \
    " fma.rn.f32  %f118, %f118, %f69, %f97;\n" \
    " mov.f32  %f114, %f35;\n" \
    " mov.f32  %f115, %f33;\n" \
    " mov.f32  %f116, %f31;\n" \
    " mov.f32  %f117, %f29;\n" \
    " bra.uni  $L__BB0_24;\n" \
    "$L__BB0_22:\n" \
    " mov.u32  %r70, 2147483647;\n" \
    " mov.b32 %f117, %r70;\n" \
    " mov.b32 %f116, %r70;\n" \
    " mov.b32 %f115, %r70;\n" \
    " mov.b32 %f114, %r70;\n" \
    " mov.f32  %f118, %f114;\n" \
    " mov.f32  %f119, %f115;\n" \
    " mov.f32  %f120, %f116;\n" \
    " mov.f32  %f121, %f117;\n" \
    "$L__BB0_24:\n" \
    " and.b32   %r13, %r25, 2;\n" \
    " setp.eq.s32  %p18, %r13, 0;\n" \
    " @%p18 bra  $L__BB0_26;\n" \
    " bra.uni  $L__BB0_25;\n" \
    "$L__BB0_26:\n" \
    " shl.b64  %rd77, %rd86, 2;\n" \
    " add.s64  %rd78, %rd6, %rd77;\n" \
    " st.global.v4.f32  [%rd78], {%f117, %f116, %f115, %f114};\n" \
    " bra.uni  $L__BB0_27;\n" \
    "$L__BB0_25:\n" \
    " cvt.rn.bf16.f32 %rs1, %f117;\n" \
    " cvt.rn.bf16.f32 %rs2, %f116;\n" \
    " cvt.rn.bf16.f32 %rs3, %f115;\n" \
    " cvt.rn.bf16.f32 %rs4, %f114;\n" \
    " shl.b64  %rd75, %rd86, 1;\n" \
    " add.s64  %rd76, %rd6, %rd75;\n" \
    " mov.b32  %r71, {%rs3, %rs4};\n" \
    " mov.b32  %r72, {%rs1, %rs2};\n" \
    " st.global.v2.u32  [%rd76], {%r72, %r71};\n" \
    "$L__BB0_27:\n" \
    " add.s64  %rd15, %rd86, %rd13;\n" \
    " @%p18 bra  $L__BB0_29;\n" \
    " bra.uni  $L__BB0_28;\n" \
    "$L__BB0_29:\n" \
    " shl.b64  %rd81, %rd15, 2;\n" \
    " add.s64  %rd82, %rd6, %rd81;\n" \
    " st.global.v4.f32  [%rd82], {%f121, %f120, %f119, %f118};\n" \
    " bra.uni  $L__BB0_30;\n" \
    "$L__BB0_28:\n" \
    " cvt.rn.bf16.f32 %rs5, %f121;\n" \
    " cvt.rn.bf16.f32 %rs6, %f120;\n" \
    " cvt.rn.bf16.f32 %rs7, %f119;\n" \
    " cvt.rn.bf16.f32 %rs8, %f118;\n" \
    " shl.b64  %rd79, %rd15, 1;\n" \
    " add.s64  %rd80, %rd6, %rd79;\n" \
    " mov.b32  %r73, {%rs7, %rs8};\n" \
    " mov.b32  %r74, {%rs5, %rs6};\n" \
    " st.global.v2.u32  [%rd80], {%r74, %r73};\n" \
    "$L__BB0_30:\n" \
    " ret;\n" \
    "}\n" \
    ".visible .entry alien_xf_swiglu_bwd_v4(\n" \
    " .param .u64 alien_xf_swiglu_bwd_v4_param_0,\n" \
    " .param .u64 alien_xf_swiglu_bwd_v4_param_1,\n" \
    " .param .u64 alien_xf_swiglu_bwd_v4_param_2,\n" \
    " .param .u64 alien_xf_swiglu_bwd_v4_param_3,\n" \
    " .param .u64 alien_xf_swiglu_bwd_v4_param_4,\n" \
    " .param .u32 alien_xf_swiglu_bwd_v4_param_5,\n" \
    " .param .u32 alien_xf_swiglu_bwd_v4_param_6,\n" \
    " .param .u32 alien_xf_swiglu_bwd_v4_param_7,\n" \
    " .param .u32 alien_xf_swiglu_bwd_v4_param_8,\n" \
    " .param .u32 alien_xf_swiglu_bwd_v4_param_9\n" \
    ")\n" \
    "{\n" \
    " .reg .pred  %p<10>;\n" \
    " .reg .b16  %rs<9>;\n" \
    " .reg .f32  %f<164>;\n" \
    " .reg .b32  %r<63>;\n" \
    " .reg .b64  %rd<42>;\n" \
    " ld.param.u64  %rd11, [alien_xf_swiglu_bwd_v4_param_0];\n" \
    " ld.param.u64  %rd12, [alien_xf_swiglu_bwd_v4_param_1];\n" \
    " ld.param.u64  %rd13, [alien_xf_swiglu_bwd_v4_param_2];\n" \
    " ld.param.u64  %rd14, [alien_xf_swiglu_bwd_v4_param_3];\n" \
    " ld.param.u64  %rd15, [alien_xf_swiglu_bwd_v4_param_4];\n" \
    " ld.param.u32  %r16, [alien_xf_swiglu_bwd_v4_param_5];\n" \
    " ld.param.u32  %r3, [alien_xf_swiglu_bwd_v4_param_6];\n" \
    " ld.param.u32  %r4, [alien_xf_swiglu_bwd_v4_param_7];\n" \
    " ld.param.u32  %r5, [alien_xf_swiglu_bwd_v4_param_8];\n" \
    " ld.param.u32  %r6, [alien_xf_swiglu_bwd_v4_param_9];\n" \
    " cvta.to.global.u64  %rd1, %rd15;\n" \
    " cvta.to.global.u64  %rd2, %rd14;\n" \
    " cvta.to.global.u64  %rd3, %rd13;\n" \
    " cvta.to.global.u64  %rd4, %rd12;\n" \
    " cvta.to.global.u64  %rd5, %rd11;\n" \
    " mov.u32 %r7, %ctaid.x;\n" \
    " mov.u32 %r10, %ntid.x;\n" \
    " mov.u32 %r13, %tid.x;\n" \
    " mad.lo.s32  %r1, %r10, %r7, %r13;\n" \
    " shr.u32  %r2, %r3, 2;\n" \
    " mul.lo.s32  %r17, %r2, %r16;\n" \
    " setp.ge.u32  %p1, %r1, %r17;\n" \
    " @%p1 bra  $L__BB1_16;\n" \
    " div.u32  %r18, %r1, %r2;\n" \
    " mul.lo.s32  %r19, %r18, %r2;\n" \
    " sub.s32  %r20, %r1, %r19;\n" \
    " shl.b32  %r21, %r20, 2;\n" \
    " cvt.u64.u32  %rd6, %r18;\n" \
    " cvt.s64.s32  %rd16, %r4;\n" \
    " mul.lo.s64  %rd17, %rd6, %rd16;\n" \
    " cvt.u64.u32  %rd7, %r21;\n" \
    " add.s64  %rd8, %rd17, %rd7;\n" \
    " cvt.s64.s32  %rd18, %r5;\n" \
    " mul.lo.s64  %rd19, %rd6, %rd18;\n" \
    " add.s64  %rd9, %rd19, %rd7;\n" \
    " and.b32   %r22, %r6, 1;\n" \
    " setp.eq.b32  %p2, %r22, 1;\n" \
    " mov.pred  %p3, 0;\n" \
    " xor.pred   %p4, %p2, %p3;\n" \
    " not.pred  %p5, %p4;\n" \
    " @%p5 bra  $L__BB1_3;\n" \
    " bra.uni  $L__BB1_2;\n" \
    "$L__BB1_3:\n" \
    " shl.b64  %rd22, %rd8, 2;\n" \
    " add.s64  %rd23, %rd5, %rd22;\n" \
    " ld.global.v4.f32  {%f152, %f153, %f154, %f155}, [%rd23];\n" \
    " bra.uni  $L__BB1_4;\n" \
    "$L__BB1_2:\n" \
    " shl.b64  %rd20, %rd8, 1;\n" \
    " add.s64  %rd21, %rd5, %rd20;\n" \
    " ld.global.v2.u32  {%r27, %r28}, [%rd21];\n" \
    " shl.b32  %r23, %r27, 16;\n" \
    " mov.b32 %f152, %r23;\n" \
    " and.b32   %r24, %r27, -65536;\n" \
    " mov.b32 %f153, %r24;\n" \
    " shl.b32  %r25, %r28, 16;\n" \
    " mov.b32 %f154, %r25;\n" \
    " and.b32   %r26, %r28, -65536;\n" \
    " mov.b32 %f155, %r26;\n" \
    "$L__BB1_4:\n" \
    " and.b32   %r31, %r6, 2;\n" \
    " setp.eq.s32  %p6, %r31, 0;\n" \
    " @%p6 bra  $L__BB1_6;\n" \
    " bra.uni  $L__BB1_5;\n" \
    "$L__BB1_6:\n" \
    " shl.b64  %rd26, %rd8, 2;\n" \
    " add.s64  %rd27, %rd4, %rd26;\n" \
    " ld.global.v4.f32  {%f156, %f157, %f158, %f159}, [%rd27];\n" \
    " bra.uni  $L__BB1_7;\n" \
    "$L__BB1_5:\n" \
    " shl.b64  %rd24, %rd8, 1;\n" \
    " add.s64  %rd25, %rd4, %rd24;\n" \
    " ld.global.v2.u32  {%r36, %r37}, [%rd25];\n" \
    " shl.b32  %r32, %r36, 16;\n" \
    " mov.b32 %f156, %r32;\n" \
    " and.b32   %r33, %r36, -65536;\n" \
    " mov.b32 %f157, %r33;\n" \
    " shl.b32  %r34, %r37, 16;\n" \
    " mov.b32 %f158, %r34;\n" \
    " and.b32   %r35, %r37, -65536;\n" \
    " mov.b32 %f159, %r35;\n" \
    "$L__BB1_7:\n" \
    " cvt.s64.s32  %rd28, %r3;\n" \
    " mul.lo.s64  %rd29, %rd6, %rd28;\n" \
    " add.s64  %rd10, %rd29, %rd7;\n" \
    " and.b32   %r40, %r6, 4;\n" \
    " setp.eq.s32  %p7, %r40, 0;\n" \
    " @%p7 bra  $L__BB1_9;\n" \
    " bra.uni  $L__BB1_8;\n" \
    "$L__BB1_9:\n" \
    " shl.b64  %rd32, %rd10, 2;\n" \
    " add.s64  %rd33, %rd3, %rd32;\n" \
    " ld.global.v4.f32  {%f163, %f162, %f161, %f160}, [%rd33];\n" \
    " bra.uni  $L__BB1_10;\n" \
    "$L__BB1_8:\n" \
    " shl.b64  %rd30, %rd10, 1;\n" \
    " add.s64  %rd31, %rd3, %rd30;\n" \
    " ld.global.v2.u32  {%r45, %r46}, [%rd31];\n" \
    " shl.b32  %r41, %r45, 16;\n" \
    " mov.b32 %f163, %r41;\n" \
    " and.b32   %r42, %r45, -65536;\n" \
    " mov.b32 %f162, %r42;\n" \
    " shl.b32  %r43, %r46, 16;\n" \
    " mov.b32 %f161, %r43;\n" \
    " and.b32   %r44, %r46, -65536;\n" \
    " mov.b32 %f160, %r44;\n" \
    "$L__BB1_10:\n" \
    " neg.f32  %f69, %f152;\n" \
    " mov.f32  %f70, 0f3F000000;\n" \
    " mov.f32  %f71, 0f3BBB989D;\n" \
    " fma.rn.f32  %f72, %f69, %f71, %f70;\n" \
    " cvt.sat.f32.f32  %f73, %f72;\n" \
    " mov.f32  %f74, 0f4B400001;\n" \
    " mov.f32  %f75, 0f437C0000;\n" \
    " fma.rm.f32  %f76, %f73, %f75, %f74;\n" \
    " add.f32  %f77, %f76, 0fCB40007F;\n" \
    " neg.f32  %f78, %f77;\n" \
    " mov.f32  %f79, 0f3FB8AA3B;\n" \
    " fma.rn.f32  %f80, %f69, %f79, %f78;\n" \
    " mov.f32  %f81, 0f32A57060;\n" \
    " fma.rn.f32  %f82, %f69, %f81, %f80;\n" \
    " mov.b32  %r49, %f76;\n" \
    " shl.b32  %r50, %r49, 23;\n" \
    " mov.b32  %f83, %r50;\n" \
    " ex2.approx.ftz.f32  %f84, %f82;\n" \
    " fma.rn.f32  %f85, %f84, %f83, 0f3F800000;\n" \
    " mov.f32  %f86, 0f3F800000;\n" \
    " rcp.rn.f32  %f87, %f85;\n" \
    " div.rn.f32  %f88, %f152, %f85;\n" \
    " mul.f32  %f89, %f163, %f156;\n" \
    " mul.f32  %f90, %f87, %f89;\n" \
    " sub.f32  %f91, %f86, %f87;\n" \
    " fma.rn.f32  %f92, %f91, %f152, 0f3F800000;\n" \
    " mul.f32  %f37, %f90, %f92;\n" \
    " mul.f32  %f38, %f88, %f163;\n" \
    " neg.f32  %f93, %f153;\n" \
    " fma.rn.f32  %f94, %f93, %f71, %f70;\n" \
    " cvt.sat.f32.f32  %f95, %f94;\n" \
    " fma.rm.f32  %f96, %f95, %f75, %f74;\n" \
    " add.f32  %f97, %f96, 0fCB40007F;\n" \
    " neg.f32  %f98, %f97;\n" \
    " fma.rn.f32  %f99, %f93, %f79, %f98;\n" \
    " fma.rn.f32  %f100, %f93, %f81, %f99;\n" \
    " mov.b32  %r51, %f96;\n" \
    " shl.b32  %r52, %r51, 23;\n" \
    " mov.b32  %f101, %r52;\n" \
    " ex2.approx.ftz.f32  %f102, %f100;\n" \
    " fma.rn.f32  %f103, %f102, %f101, 0f3F800000;\n" \
    " rcp.rn.f32  %f104, %f103;\n" \
    " div.rn.f32  %f105, %f153, %f103;\n" \
    " mul.f32  %f106, %f162, %f157;\n" \
    " mul.f32  %f107, %f104, %f106;\n" \
    " sub.f32  %f108, %f86, %f104;\n" \
    " fma.rn.f32  %f109, %f108, %f153, 0f3F800000;\n" \
    " mul.f32  %f39, %f107, %f109;\n" \
    " mul.f32  %f40, %f105, %f162;\n" \
    " neg.f32  %f110, %f154;\n" \
    " fma.rn.f32  %f111, %f110, %f71, %f70;\n" \
    " cvt.sat.f32.f32  %f112, %f111;\n" \
    " fma.rm.f32  %f113, %f112, %f75, %f74;\n" \
    " add.f32  %f114, %f113, 0fCB40007F;\n" \
    " neg.f32  %f115, %f114;\n" \
    " fma.rn.f32  %f116, %f110, %f79, %f115;\n" \
    " fma.rn.f32  %f117, %f110, %f81, %f116;\n" \
    " mov.b32  %r53, %f113;\n" \
    " shl.b32  %r54, %r53, 23;\n" \
    " mov.b32  %f118, %r54;\n" \
    " ex2.approx.ftz.f32  %f119, %f117;\n" \
    " fma.rn.f32  %f120, %f119, %f118, 0f3F800000;\n" \
    " rcp.rn.f32  %f121, %f120;\n" \
    " div.rn.f32  %f122, %f154, %f120;\n" \
    " mul.f32  %f123, %f161, %f158;\n" \
    " mul.f32  %f124, %f121, %f123;\n" \
    " sub.f32  %f125, %f86, %f121;\n" \
    " fma.rn.f32  %f126, %f125, %f154, 0f3F800000;\n" \
    " mul.f32  %f41, %f124, %f126;\n" \
    " mul.f32  %f42, %f122, %f161;\n" \
    " neg.f32  %f127, %f155;\n" \
    " fma.rn.f32  %f128, %f127, %f71, %f70;\n" \
    " cvt.sat.f32.f32  %f129, %f128;\n" \
    " fma.rm.f32  %f130, %f129, %f75, %f74;\n" \
    " add.f32  %f131, %f130, 0fCB40007F;\n" \
    " neg.f32  %f132, %f131;\n" \
    " fma.rn.f32  %f133, %f127, %f79, %f132;\n" \
    " fma.rn.f32  %f134, %f127, %f81, %f133;\n" \
    " mov.b32  %r55, %f130;\n" \
    " shl.b32  %r56, %r55, 23;\n" \
    " mov.b32  %f135, %r56;\n" \
    " ex2.approx.ftz.f32  %f136, %f134;\n" \
    " fma.rn.f32  %f137, %f136, %f135, 0f3F800000;\n" \
    " rcp.rn.f32  %f138, %f137;\n" \
    " div.rn.f32  %f139, %f155, %f137;\n" \
    " mul.f32  %f140, %f160, %f159;\n" \
    " mul.f32  %f141, %f138, %f140;\n" \
    " sub.f32  %f142, %f86, %f138;\n" \
    " fma.rn.f32  %f143, %f142, %f155, 0f3F800000;\n" \
    " mul.f32  %f43, %f141, %f143;\n" \
    " mul.f32  %f44, %f139, %f160;\n" \
    " and.b32   %r57, %r6, 8;\n" \
    " setp.eq.s32  %p8, %r57, 0;\n" \
    " @%p8 bra  $L__BB1_12;\n" \
    " bra.uni  $L__BB1_11;\n" \
    "$L__BB1_12:\n" \
    " shl.b64  %rd36, %rd9, 2;\n" \
    " add.s64  %rd37, %rd2, %rd36;\n" \
    " st.global.v4.f32  [%rd37], {%f37, %f39, %f41, %f43};\n" \
    " bra.uni  $L__BB1_13;\n" \
    "$L__BB1_11:\n" \
    " cvt.rn.bf16.f32 %rs1, %f37;\n" \
    " cvt.rn.bf16.f32 %rs2, %f39;\n" \
    " cvt.rn.bf16.f32 %rs3, %f41;\n" \
    " cvt.rn.bf16.f32 %rs4, %f43;\n" \
    " shl.b64  %rd34, %rd9, 1;\n" \
    " add.s64  %rd35, %rd2, %rd34;\n" \
    " mov.b32  %r58, {%rs3, %rs4};\n" \
    " mov.b32  %r59, {%rs1, %rs2};\n" \
    " st.global.v2.u32  [%rd35], {%r59, %r58};\n" \
    "$L__BB1_13:\n" \
    " and.b32   %r60, %r6, 16;\n" \
    " setp.eq.s32  %p9, %r60, 0;\n" \
    " @%p9 bra  $L__BB1_15;\n" \
    " bra.uni  $L__BB1_14;\n" \
    "$L__BB1_15:\n" \
    " shl.b64  %rd40, %rd9, 2;\n" \
    " add.s64  %rd41, %rd1, %rd40;\n" \
    " st.global.v4.f32  [%rd41], {%f38, %f40, %f42, %f44};\n" \
    " bra.uni  $L__BB1_16;\n" \
    "$L__BB1_14:\n" \
    " cvt.rn.bf16.f32 %rs5, %f38;\n" \
    " cvt.rn.bf16.f32 %rs6, %f40;\n" \
    " cvt.rn.bf16.f32 %rs7, %f42;\n" \
    " cvt.rn.bf16.f32 %rs8, %f44;\n" \
    " shl.b64  %rd38, %rd9, 1;\n" \
    " add.s64  %rd39, %rd1, %rd38;\n" \
    " mov.b32  %r61, {%rs7, %rs8};\n" \
    " mov.b32  %r62, {%rs5, %rs6};\n" \
    " st.global.v2.u32  [%rd39], {%r62, %r61};\n" \
    "$L__BB1_16:\n" \
    " ret;\n" \
    "}\n" \
    ".visible .entry alien_xf_rmsnorm_dx_v4(\n" \
    " .param .u64 alien_xf_rmsnorm_dx_v4_param_0,\n" \
    " .param .u64 alien_xf_rmsnorm_dx_v4_param_1,\n" \
    " .param .u64 alien_xf_rmsnorm_dx_v4_param_2,\n" \
    " .param .u64 alien_xf_rmsnorm_dx_v4_param_3,\n" \
    " .param .u64 alien_xf_rmsnorm_dx_v4_param_4,\n" \
    " .param .u64 alien_xf_rmsnorm_dx_v4_param_5,\n" \
    " .param .u64 alien_xf_rmsnorm_dx_v4_param_6,\n" \
    " .param .u32 alien_xf_rmsnorm_dx_v4_param_7,\n" \
    " .param .u32 alien_xf_rmsnorm_dx_v4_param_8,\n" \
    " .param .u32 alien_xf_rmsnorm_dx_v4_param_9\n" \
    ")\n" \
    "{\n" \
    " .reg .pred  %p<18>;\n" \
    " .reg .b16  %rs<9>;\n" \
    " .reg .f32  %f<207>;\n" \
    " .reg .b32  %r<93>;\n" \
    " .reg .b64  %rd<44>;\n" \
    " .shared .align 4 .b8 _ZZ22alien_xf_rmsnorm_dx_v4E2sh[128];\n" \
    " ld.param.u64  %rd12, [alien_xf_rmsnorm_dx_v4_param_0];\n" \
    " ld.param.u64  %rd13, [alien_xf_rmsnorm_dx_v4_param_1];\n" \
    " ld.param.u64  %rd9, [alien_xf_rmsnorm_dx_v4_param_2];\n" \
    " ld.param.u64  %rd14, [alien_xf_rmsnorm_dx_v4_param_3];\n" \
    " ld.param.u64  %rd10, [alien_xf_rmsnorm_dx_v4_param_4];\n" \
    " ld.param.u64  %rd15, [alien_xf_rmsnorm_dx_v4_param_5];\n" \
    " ld.param.u64  %rd11, [alien_xf_rmsnorm_dx_v4_param_6];\n" \
    " ld.param.u32  %r4, [alien_xf_rmsnorm_dx_v4_param_8];\n" \
    " ld.param.u32  %r5, [alien_xf_rmsnorm_dx_v4_param_9];\n" \
    " cvta.to.global.u64  %rd1, %rd11;\n" \
    " cvta.to.global.u64  %rd2, %rd15;\n" \
    " cvta.to.global.u64  %rd3, %rd10;\n" \
    " cvta.to.global.u64  %rd4, %rd9;\n" \
    " cvta.to.global.u64  %rd5, %rd13;\n" \
    " cvta.to.global.u64  %rd6, %rd12;\n" \
    " mov.u32 %r6, %ctaid.x;\n" \
    " mov.u32 %r9, %tid.x;\n" \
    " shl.b32  %r12, %r9, 2;\n" \
    " setp.ge.s32  %p1, %r12, %r4;\n" \
    " mul.wide.s32  %rd16, %r6, %r4;\n" \
    " cvt.s64.s32  %rd7, %r12;\n" \
    " add.s64  %rd8, %rd16, %rd7;\n" \
    " cvta.to.global.u64  %rd17, %rd14;\n" \
    " mul.wide.s32  %rd18, %r6, 4;\n" \
    " add.s64  %rd19, %rd17, %rd18;\n" \
    " ld.global.f32  %f1, [%rd19];\n" \
    " mov.f32  %f188, 0f00000000;\n" \
    " mov.f32  %f189, %f188;\n" \
    " mov.f32  %f190, %f188;\n" \
    " mov.f32  %f191, %f188;\n" \
    " mov.f32  %f192, %f188;\n" \
    " mov.f32  %f193, %f188;\n" \
    " mov.f32  %f194, %f188;\n" \
    " mov.f32  %f195, %f188;\n" \
    " mov.f32  %f196, %f188;\n" \
    " @%p1 bra  $L__BB2_13;\n" \
    " and.b32   %r13, %r5, 1;\n" \
    " setp.eq.b32  %p2, %r13, 1;\n" \
    " mov.pred  %p3, 0;\n" \
    " xor.pred   %p4, %p2, %p3;\n" \
    " not.pred  %p5, %p4;\n" \
    " @%p5 bra  $L__BB2_3;\n" \
    " bra.uni  $L__BB2_2;\n" \
    "$L__BB2_3:\n" \
    " shl.b64  %rd22, %rd8, 2;\n" \
    " add.s64  %rd23, %rd6, %rd22;\n" \
    " ld.global.v4.f32  {%f191, %f190, %f189, %f188}, [%rd23];\n" \
    " bra.uni  $L__BB2_4;\n" \
    "$L__BB2_2:\n" \
    " shl.b64  %rd20, %rd8, 1;\n" \
    " add.s64  %rd21, %rd6, %rd20;\n" \
    " ld.global.v2.u32  {%r18, %r19}, [%rd21];\n" \
    " shl.b32  %r14, %r18, 16;\n" \
    " mov.b32 %f191, %r14;\n" \
    " and.b32   %r15, %r18, -65536;\n" \
    " mov.b32 %f190, %r15;\n" \
    " shl.b32  %r16, %r19, 16;\n" \
    " mov.b32 %f189, %r16;\n" \
    " and.b32   %r17, %r19, -65536;\n" \
    " mov.b32 %f188, %r17;\n" \
    "$L__BB2_4:\n" \
    " and.b32   %r22, %r5, 2;\n" \
    " setp.eq.s32  %p6, %r22, 0;\n" \
    " @%p6 bra  $L__BB2_6;\n" \
    " bra.uni  $L__BB2_5;\n" \
    "$L__BB2_6:\n" \
    " shl.b64  %rd26, %rd8, 2;\n" \
    " add.s64  %rd27, %rd5, %rd26;\n" \
    " ld.global.v4.f32  {%f183, %f182, %f181, %f180}, [%rd27];\n" \
    " bra.uni  $L__BB2_7;\n" \
    "$L__BB2_5:\n" \
    " shl.b64  %rd24, %rd8, 1;\n" \
    " add.s64  %rd25, %rd5, %rd24;\n" \
    " ld.global.v2.u32  {%r27, %r28}, [%rd25];\n" \
    " shl.b32  %r23, %r27, 16;\n" \
    " mov.b32 %f183, %r23;\n" \
    " and.b32   %r24, %r27, -65536;\n" \
    " mov.b32 %f182, %r24;\n" \
    " shl.b32  %r25, %r28, 16;\n" \
    " mov.b32 %f181, %r25;\n" \
    " and.b32   %r26, %r28, -65536;\n" \
    " mov.b32 %f180, %r26;\n" \
    "$L__BB2_7:\n" \
    " setp.eq.s64  %p7, %rd9, 0;\n" \
    " @%p7 bra  $L__BB2_12;\n" \
    " and.b32   %r31, %r5, 4;\n" \
    " setp.eq.s32  %p8, %r31, 0;\n" \
    " @%p8 bra  $L__BB2_10;\n" \
    " bra.uni  $L__BB2_9;\n" \
    "$L__BB2_10:\n" \
    " shl.b64  %rd30, %rd7, 2;\n" \
    " add.s64  %rd31, %rd4, %rd30;\n" \
    " ld.global.v4.f32  {%f187, %f186, %f185, %f184}, [%rd31];\n" \
    " bra.uni  $L__BB2_11;\n" \
    "$L__BB2_12:\n" \
    " mul.f32  %f195, %f1, %f183;\n" \
    " fma.rn.f32  %f126, %f191, %f195, 0f00000000;\n" \
    " mul.f32  %f194, %f1, %f182;\n" \
    " fma.rn.f32  %f127, %f190, %f194, %f126;\n" \
    " mul.f32  %f193, %f1, %f181;\n" \
    " fma.rn.f32  %f128, %f189, %f193, %f127;\n" \
    " mul.f32  %f192, %f1, %f180;\n" \
    " fma.rn.f32  %f196, %f188, %f192, %f128;\n" \
    " bra.uni  $L__BB2_13;\n" \
    "$L__BB2_9:\n" \
    " shl.b64  %rd28, %rd7, 1;\n" \
    " add.s64  %rd29, %rd4, %rd28;\n" \
    " ld.global.v2.u32  {%r36, %r37}, [%rd29];\n" \
    " shl.b32  %r32, %r36, 16;\n" \
    " mov.b32 %f187, %r32;\n" \
    " and.b32   %r33, %r36, -65536;\n" \
    " mov.b32 %f186, %r33;\n" \
    " shl.b32  %r34, %r37, 16;\n" \
    " mov.b32 %f185, %r34;\n" \
    " and.b32   %r35, %r37, -65536;\n" \
    " mov.b32 %f184, %r35;\n" \
    "$L__BB2_11:\n" \
    " mul.f32  %f191, %f191, %f187;\n" \
    " mul.f32  %f195, %f1, %f183;\n" \
    " fma.rn.f32  %f123, %f191, %f195, 0f00000000;\n" \
    " mul.f32  %f190, %f190, %f186;\n" \
    " mul.f32  %f194, %f1, %f182;\n" \
    " fma.rn.f32  %f124, %f190, %f194, %f123;\n" \
    " mul.f32  %f189, %f189, %f185;\n" \
    " mul.f32  %f193, %f1, %f181;\n" \
    " fma.rn.f32  %f125, %f189, %f193, %f124;\n" \
    " mul.f32  %f188, %f188, %f184;\n" \
    " mul.f32  %f192, %f1, %f180;\n" \
    " fma.rn.f32  %f196, %f188, %f192, %f125;\n" \
    "$L__BB2_13:\n" \
    " mov.u32  %r40, 16;\n" \
    " mov.u32  %r49, -1;\n" \
    " shfl.sync.bfly.b32 %f129, %f196, %r40, 31, %r49;\n" \
    " add.f32  %f132, %f196, %f129;\n" \
    " mov.u32  %r42, 8;\n" \
    " shfl.sync.bfly.b32 %f131, %f132, %r42, 31, %r49;\n" \
    " add.f32  %f134, %f132, %f131;\n" \
    " mov.u32  %r44, 4;\n" \
    " shfl.sync.bfly.b32 %f133, %f134, %r44, 31, %r49;\n" \
    " add.f32  %f136, %f134, %f133;\n" \
    " mov.u32  %r46, 2;\n" \
    " shfl.sync.bfly.b32 %f135, %f136, %r46, 31, %r49;\n" \
    " add.f32  %f138, %f136, %f135;\n" \
    " mov.u32  %r48, 1;\n" \
    " shfl.sync.bfly.b32 %f137, %f138, %r48, 31, %r49;\n" \
    " add.f32  %f198, %f138, %f137;\n" \
    " mov.u32 %r50, %tid.x;\n" \
    " and.b32   %r1, %r50, 31;\n" \
    " mov.u32 %r53, %tid.x;\n" \
    " mov.u32 %r56, %ntid.x;\n" \
    " add.s32  %r59, %r56, 31;\n" \
    " shr.u32  %r3, %r59, 5;\n" \
    " setp.eq.s32  %p9, %r3, 1;\n" \
    " @%p9 bra  $L__BB2_19;\n" \
    " setp.ne.s32  %p10, %r1, 0;\n" \
    " @%p10 bra  $L__BB2_16;\n" \
    " shr.u32  %r60, %r53, 3;\n" \
    " and.b32   %r61, %r60, 536870908;\n" \
    " mov.u32  %r62, _ZZ22alien_xf_rmsnorm_dx_v4E2sh;\n" \
    " add.s32  %r63, %r62, %r61;\n" \
    " st.shared.f32  [%r63], %f198;\n" \
    "$L__BB2_16:\n" \
    " bar.sync 0;\n" \
    " setp.ge.u32  %p11, %r1, %r3;\n" \
    " mov.f32  %f197, 0f00000000;\n" \
    " @%p11 bra  $L__BB2_18;\n" \
    " shl.b32  %r64, %r1, 2;\n" \
    " mov.u32  %r65, _ZZ22alien_xf_rmsnorm_dx_v4E2sh;\n" \
    " add.s32  %r66, %r65, %r64;\n" \
    " ld.shared.f32  %f197, [%r66];\n" \
    "$L__BB2_18:\n" \
    " mov.u32  %r67, 16;\n" \
    " mov.u32  %r76, -1;\n" \
    " shfl.sync.bfly.b32 %f140, %f197, %r67, 31, %r76;\n" \
    " add.f32  %f143, %f197, %f140;\n" \
    " mov.u32  %r69, 8;\n" \
    " shfl.sync.bfly.b32 %f142, %f143, %r69, 31, %r76;\n" \
    " add.f32  %f145, %f143, %f142;\n" \
    " mov.u32  %r71, 4;\n" \
    " shfl.sync.bfly.b32 %f144, %f145, %r71, 31, %r76;\n" \
    " add.f32  %f147, %f145, %f144;\n" \
    " mov.u32  %r73, 2;\n" \
    " shfl.sync.bfly.b32 %f146, %f147, %r73, 31, %r76;\n" \
    " add.f32  %f149, %f147, %f146;\n" \
    " mov.u32  %r75, 1;\n" \
    " shfl.sync.bfly.b32 %f148, %f149, %r75, 31, %r76;\n" \
    " add.f32  %f198, %f149, %f148;\n" \
    "$L__BB2_19:\n" \
    " cvt.u32.u64  %r77, %rd7;\n" \
    " setp.ge.s32  %p12, %r77, %r4;\n" \
    " @%p12 bra  $L__BB2_32;\n" \
    " cvt.rn.f32.s32  %f150, %r4;\n" \
    " div.rn.f32  %f151, %f198, %f150;\n" \
    " mul.f32  %f152, %f151, %f195;\n" \
    " sub.f32  %f153, %f191, %f152;\n" \
    " mul.f32  %f206, %f1, %f153;\n" \
    " mul.f32  %f154, %f151, %f194;\n" \
    " sub.f32  %f155, %f190, %f154;\n" \
    " mul.f32  %f205, %f1, %f155;\n" \
    " mul.f32  %f156, %f151, %f193;\n" \
    " sub.f32  %f157, %f189, %f156;\n" \
    " mul.f32  %f204, %f1, %f157;\n" \
    " mul.f32  %f158, %f151, %f192;\n" \
    " sub.f32  %f159, %f188, %f158;\n" \
    " mul.f32  %f203, %f1, %f159;\n" \
    " setp.eq.s64  %p13, %rd10, 0;\n" \
    " @%p13 bra  $L__BB2_25;\n" \
    " and.b32   %r78, %r5, 8;\n" \
    " setp.eq.s32  %p14, %r78, 0;\n" \
    " @%p14 bra  $L__BB2_23;\n" \
    " bra.uni  $L__BB2_22;\n" \
    "$L__BB2_23:\n" \
    " shl.b64  %rd34, %rd8, 2;\n" \
    " add.s64  %rd35, %rd3, %rd34;\n" \
    " ld.global.v4.f32  {%f202, %f201, %f200, %f199}, [%rd35];\n" \
    " bra.uni  $L__BB2_24;\n" \
    "$L__BB2_22:\n" \
    " shl.b64  %rd32, %rd8, 1;\n" \
    " add.s64  %rd33, %rd3, %rd32;\n" \
    " ld.global.v2.u32  {%r83, %r84}, [%rd33];\n" \
    " shl.b32  %r79, %r83, 16;\n" \
    " mov.b32 %f202, %r79;\n" \
    " and.b32   %r80, %r83, -65536;\n" \
    " mov.b32 %f201, %r80;\n" \
    " shl.b32  %r81, %r84, 16;\n" \
    " mov.b32 %f200, %r81;\n" \
    " and.b32   %r82, %r84, -65536;\n" \
    " mov.b32 %f199, %r82;\n" \
    "$L__BB2_24:\n" \
    " add.f32  %f206, %f202, %f206;\n" \
    " add.f32  %f205, %f201, %f205;\n" \
    " add.f32  %f204, %f200, %f204;\n" \
    " add.f32  %f203, %f199, %f203;\n" \
    "$L__BB2_25:\n" \
    " and.b32   %r87, %r5, 16;\n" \
    " setp.eq.s32  %p15, %r87, 0;\n" \
    " @%p15 bra  $L__BB2_27;\n" \
    " bra.uni  $L__BB2_26;\n" \
    "$L__BB2_27:\n" \
    " shl.b64  %rd38, %rd8, 2;\n" \
    " add.s64  %rd39, %rd2, %rd38;\n" \
    " st.global.v4.f32  [%rd39], {%f206, %f205, %f204, %f203};\n" \
    " bra.uni  $L__BB2_28;\n" \
    "$L__BB2_26:\n" \
    " cvt.rn.bf16.f32 %rs1, %f206;\n" \
    " cvt.rn.bf16.f32 %rs2, %f205;\n" \
    " cvt.rn.bf16.f32 %rs3, %f204;\n" \
    " cvt.rn.bf16.f32 %rs4, %f203;\n" \
    " shl.b64  %rd36, %rd8, 1;\n" \
    " add.s64  %rd37, %rd2, %rd36;\n" \
    " mov.b32  %r88, {%rs3, %rs4};\n" \
    " mov.b32  %r89, {%rs1, %rs2};\n" \
    " st.global.v2.u32  [%rd37], {%r89, %r88};\n" \
    "$L__BB2_28:\n" \
    " setp.eq.s64  %p16, %rd11, 0;\n" \
    " @%p16 bra  $L__BB2_32;\n" \
    " and.b32   %r90, %r5, 32;\n" \
    " setp.eq.s32  %p17, %r90, 0;\n" \
    " @%p17 bra  $L__BB2_31;\n" \
    " bra.uni  $L__BB2_30;\n" \
    "$L__BB2_31:\n" \
    " shl.b64  %rd42, %rd8, 2;\n" \
    " add.s64  %rd43, %rd1, %rd42;\n" \
    " st.global.v4.f32  [%rd43], {%f206, %f205, %f204, %f203};\n" \
    " bra.uni  $L__BB2_32;\n" \
    "$L__BB2_30:\n" \
    " cvt.rn.bf16.f32 %rs5, %f206;\n" \
    " cvt.rn.bf16.f32 %rs6, %f205;\n" \
    " cvt.rn.bf16.f32 %rs7, %f204;\n" \
    " cvt.rn.bf16.f32 %rs8, %f203;\n" \
    " shl.b64  %rd40, %rd8, 1;\n" \
    " add.s64  %rd41, %rd1, %rd40;\n" \
    " mov.b32  %r91, {%rs7, %rs8};\n" \
    " mov.b32  %r92, {%rs5, %rs6};\n" \
    " st.global.v2.u32  [%rd41], {%r92, %r91};\n" \
    "$L__BB2_32:\n" \
    " ret;\n" \
    "}\n" \
    ".visible .entry alien_xf_rmsnorm_dw_v4(\n" \
    " .param .u64 alien_xf_rmsnorm_dw_v4_param_0,\n" \
    " .param .u64 alien_xf_rmsnorm_dw_v4_param_1,\n" \
    " .param .u64 alien_xf_rmsnorm_dw_v4_param_2,\n" \
    " .param .u64 alien_xf_rmsnorm_dw_v4_param_3,\n" \
    " .param .u32 alien_xf_rmsnorm_dw_v4_param_4,\n" \
    " .param .u32 alien_xf_rmsnorm_dw_v4_param_5,\n" \
    " .param .u32 alien_xf_rmsnorm_dw_v4_param_6,\n" \
    " .param .u32 alien_xf_rmsnorm_dw_v4_param_7\n" \
    ")\n" \
    "{\n" \
    " .reg .pred  %p<28>;\n" \
    " .reg .f32  %f<576>;\n" \
    " .reg .b32  %r<430>;\n" \
    " .reg .b64  %rd<193>;\n" \
    " .shared .align 4 .b8 _ZZ22alien_xf_rmsnorm_dw_v4E4part[4224];\n" \
    " ld.param.u64  %rd66, [alien_xf_rmsnorm_dw_v4_param_0];\n" \
    " ld.param.u64  %rd67, [alien_xf_rmsnorm_dw_v4_param_1];\n" \
    " ld.param.u64  %rd68, [alien_xf_rmsnorm_dw_v4_param_2];\n" \
    " ld.param.u64  %rd65, [alien_xf_rmsnorm_dw_v4_param_3];\n" \
    " ld.param.u32  %r32, [alien_xf_rmsnorm_dw_v4_param_4];\n" \
    " ld.param.u32  %r21, [alien_xf_rmsnorm_dw_v4_param_5];\n" \
    " ld.param.u32  %r33, [alien_xf_rmsnorm_dw_v4_param_6];\n" \
    " ld.param.u32  %r22, [alien_xf_rmsnorm_dw_v4_param_7];\n" \
    " cvta.to.global.u64  %rd1, %rd68;\n" \
    " cvta.to.global.u64  %rd2, %rd67;\n" \
    " cvta.to.global.u64  %rd3, %rd66;\n" \
    " mov.u32 %r23, %ctaid.x;\n" \
    " shl.b32  %r34, %r23, 5;\n" \
    " mov.u32 %r26, %tid.x;\n" \
    " add.s32  %r35, %r26, %r34;\n" \
    " shl.b32  %r1, %r35, 2;\n" \
    " mov.u32 %r30, %ctaid.y;\n" \
    " mul.lo.s32  %r2, %r30, %r33;\n" \
    " add.s32  %r36, %r2, %r33;\n" \
    " min.s32  %r3, %r36, %r32;\n" \
    " setp.ge.s32  %p1, %r1, %r21;\n" \
    " mov.f32  %f572, 0f00000000;\n" \
    " mov.f32  %f573, 0f00000000;\n" \
    " mov.f32  %f574, 0f00000000;\n" \
    " mov.f32  %f575, 0f00000000;\n" \
    " @%p1 bra  $L__BB3_37;\n" \
    " mov.u32 %r38, %tid.y;\n" \
    " add.s32  %r425, %r38, %r2;\n" \
    " setp.ge.s32  %p2, %r425, %r3;\n" \
    " @%p2 bra  $L__BB3_37;\n" \
    " cvt.s64.s32  %rd4, %r21;\n" \
    " cvt.s64.s32  %rd5, %r1;\n" \
    " and.b32   %r40, %r22, 1;\n" \
    " setp.eq.b32  %p3, %r40, 1;\n" \
    " mov.pred  %p4, 0;\n" \
    " xor.pred   %p5, %p3, %p4;\n" \
    " not.pred  %p6, %p5;\n" \
    " and.b32   %r6, %r22, 2;\n" \
    " mov.u32  %r41, -2;\n" \
    " sub.s32  %r42, %r41, %r2;\n" \
    " sub.s32  %r43, %r42, %r38;\n" \
    " not.b32  %r44, %r3;\n" \
    " sub.s32  %r7, %r43, %r44;\n" \
    " shr.u32  %r45, %r7, 3;\n" \
    " add.s32  %r46, %r45, 1;\n" \
    " and.b32   %r424, %r46, 3;\n" \
    " @%p6 bra  $L__BB3_16;\n" \
    " bra.uni  $L__BB3_3;\n" \
    "$L__BB3_16:\n" \
    " setp.eq.s32  %p16, %r424, 0;\n" \
    " mov.f32  %f572, 0f00000000;\n" \
    " mov.f32  %f573, %f572;\n" \
    " mov.f32  %f574, %f572;\n" \
    " mov.f32  %f575, %f572;\n" \
    " @%p16 bra  $L__BB3_22;\n" \
    " cvt.s64.s32  %rd189, %r425;\n" \
    " mul.wide.s32  %rd130, %r425, 4;\n" \
    " add.s64  %rd190, %rd1, %rd130;\n" \
    " mov.f32  %f572, 0f00000000;\n" \
    "$L__BB3_18:\n" \
    " .pragma \"nounroll\";\n" \
    " mul.lo.s64  %rd131, %rd189, %rd4;\n" \
    " add.s64  %rd52, %rd131, %rd5;\n" \
    " shl.b64  %rd132, %rd52, 2;\n" \
    " add.s64  %rd133, %rd3, %rd132;\n" \
    " ld.global.v4.f32  {%f363, %f364, %f365, %f366}, [%rd133];\n" \
    " setp.eq.s32  %p17, %r6, 0;\n" \
    " @%p17 bra  $L__BB3_20;\n" \
    " bra.uni  $L__BB3_19;\n" \
    "$L__BB3_20:\n" \
    " add.s64  %rd137, %rd2, %rd132;\n" \
    " ld.global.v4.f32  {%f547, %f546, %f545, %f544}, [%rd137];\n" \
    " bra.uni  $L__BB3_21;\n" \
    "$L__BB3_19:\n" \
    " shl.b64  %rd134, %rd52, 1;\n" \
    " add.s64  %rd135, %rd2, %rd134;\n" \
    " ld.global.v2.u32  {%r179, %r180}, [%rd135];\n" \
    " shl.b32  %r175, %r179, 16;\n" \
    " mov.b32 %f547, %r175;\n" \
    " and.b32   %r176, %r179, -65536;\n" \
    " mov.b32 %f546, %r176;\n" \
    " shl.b32  %r177, %r180, 16;\n" \
    " mov.b32 %f545, %r177;\n" \
    " and.b32   %r178, %r180, -65536;\n" \
    " mov.b32 %f544, %r178;\n" \
    "$L__BB3_21:\n" \
    " ld.global.f32  %f375, [%rd190];\n" \
    " mul.f32  %f376, %f375, %f547;\n" \
    " fma.rn.f32  %f575, %f363, %f376, %f575;\n" \
    " mul.f32  %f377, %f375, %f546;\n" \
    " fma.rn.f32  %f574, %f364, %f377, %f574;\n" \
    " mul.f32  %f378, %f375, %f545;\n" \
    " fma.rn.f32  %f573, %f365, %f378, %f573;\n" \
    " mul.f32  %f379, %f375, %f544;\n" \
    " fma.rn.f32  %f572, %f366, %f379, %f572;\n" \
    " add.s64  %rd189, %rd189, 8;\n" \
    " cvt.u32.u64  %r425, %rd189;\n" \
    " add.s64  %rd190, %rd190, 32;\n" \
    " add.s32  %r424, %r424, -1;\n" \
    " setp.ne.s32  %p18, %r424, 0;\n" \
    " @%p18 bra  $L__BB3_18;\n" \
    "$L__BB3_22:\n" \
    " setp.lt.u32  %p19, %r7, 24;\n" \
    " @%p19 bra  $L__BB3_37;\n" \
    " cvt.s64.s32  %rd191, %r425;\n" \
    " mul.wide.s32  %rd138, %r425, 4;\n" \
    " add.s64  %rd192, %rd1, %rd138;\n" \
    "$L__BB3_24:\n" \
    " mul.lo.s64  %rd139, %rd191, %rd4;\n" \
    " add.s64  %rd59, %rd139, %rd5;\n" \
    " shl.b64  %rd140, %rd59, 2;\n" \
    " add.s64  %rd141, %rd3, %rd140;\n" \
    " ld.global.v4.f32  {%f380, %f381, %f382, %f383}, [%rd141];\n" \
    " setp.eq.s32  %p20, %r6, 0;\n" \
    " @%p20 bra  $L__BB3_26;\n" \
    " bra.uni  $L__BB3_25;\n" \
    "$L__BB3_26:\n" \
    " add.s64  %rd145, %rd2, %rd140;\n" \
    " ld.global.v4.f32  {%f559, %f558, %f557, %f556}, [%rd145];\n" \
    " bra.uni  $L__BB3_27;\n" \
    "$L__BB3_25:\n" \
    " shl.b64  %rd142, %rd59, 1;\n" \
    " add.s64  %rd143, %rd2, %rd142;\n" \
    " ld.global.v2.u32  {%r187, %r188}, [%rd143];\n" \
    " shl.b32  %r183, %r187, 16;\n" \
    " mov.b32 %f559, %r183;\n" \
    " and.b32   %r184, %r187, -65536;\n" \
    " mov.b32 %f558, %r184;\n" \
    " shl.b32  %r185, %r188, 16;\n" \
    " mov.b32 %f557, %r185;\n" \
    " and.b32   %r186, %r188, -65536;\n" \
    " mov.b32 %f556, %r186;\n" \
    "$L__BB3_27:\n" \
    " ld.global.f32  %f392, [%rd192];\n" \
    " mul.f32  %f393, %f392, %f559;\n" \
    " fma.rn.f32  %f89, %f380, %f393, %f575;\n" \
    " mul.f32  %f394, %f392, %f558;\n" \
    " fma.rn.f32  %f90, %f381, %f394, %f574;\n" \
    " mul.f32  %f395, %f392, %f557;\n" \
    " fma.rn.f32  %f91, %f382, %f395, %f573;\n" \
    " mul.f32  %f396, %f392, %f556;\n" \
    " fma.rn.f32  %f92, %f383, %f396, %f572;\n" \
    " add.s64  %rd146, %rd191, 8;\n" \
    " mul.lo.s64  %rd147, %rd146, %rd4;\n" \
    " add.s64  %rd60, %rd147, %rd5;\n" \
    " shl.b64  %rd148, %rd60, 2;\n" \
    " add.s64  %rd149, %rd3, %rd148;\n" \
    " ld.global.v4.f32  {%f397, %f398, %f399, %f400}, [%rd149];\n" \
    " @%p20 bra  $L__BB3_29;\n" \
    " bra.uni  $L__BB3_28;\n" \
    "$L__BB3_29:\n" \
    " add.s64  %rd153, %rd2, %rd148;\n" \
    " ld.global.v4.f32  {%f563, %f562, %f561, %f560}, [%rd153];\n" \
    " bra.uni  $L__BB3_30;\n" \
    "$L__BB3_28:\n" \
    " shl.b64  %rd150, %rd60, 1;\n" \
    " add.s64  %rd151, %rd2, %rd150;\n" \
    " ld.global.v2.u32  {%r195, %r196}, [%rd151];\n" \
    " shl.b32  %r191, %r195, 16;\n" \
    " mov.b32 %f563, %r191;\n" \
    " and.b32   %r192, %r195, -65536;\n" \
    " mov.b32 %f562, %r192;\n" \
    " shl.b32  %r193, %r196, 16;\n" \
    " mov.b32 %f561, %r193;\n" \
    " and.b32   %r194, %r196, -65536;\n" \
    " mov.b32 %f560, %r194;\n" \
    "$L__BB3_30:\n" \
    " ld.global.f32  %f409, [%rd192+32];\n" \
    " mul.f32  %f410, %f409, %f563;\n" \
    " fma.rn.f32  %f109, %f397, %f410, %f89;\n" \
    " mul.f32  %f411, %f409, %f562;\n" \
    " fma.rn.f32  %f110, %f398, %f411, %f90;\n" \
    " mul.f32  %f412, %f409, %f561;\n" \
    " fma.rn.f32  %f111, %f399, %f412, %f91;\n" \
    " mul.f32  %f413, %f409, %f560;\n" \
    " fma.rn.f32  %f112, %f400, %f413, %f92;\n" \
    " add.s64  %rd154, %rd191, 16;\n" \
    " mul.lo.s64  %rd155, %rd154, %rd4;\n" \
    " add.s64  %rd61, %rd155, %rd5;\n" \
    " shl.b64  %rd156, %rd61, 2;\n" \
    " add.s64  %rd157, %rd3, %rd156;\n" \
    " ld.global.v4.f32  {%f414, %f415, %f416, %f417}, [%rd157];\n" \
    " @%p20 bra  $L__BB3_32;\n" \
    " bra.uni  $L__BB3_31;\n" \
    "$L__BB3_32:\n" \
    " add.s64  %rd161, %rd2, %rd156;\n" \
    " ld.global.v4.f32  {%f567, %f566, %f565, %f564}, [%rd161];\n" \
    " bra.uni  $L__BB3_33;\n" \
    "$L__BB3_31:\n" \
    " shl.b64  %rd158, %rd61, 1;\n" \
    " add.s64  %rd159, %rd2, %rd158;\n" \
    " ld.global.v2.u32  {%r203, %r204}, [%rd159];\n" \
    " shl.b32  %r199, %r203, 16;\n" \
    " mov.b32 %f567, %r199;\n" \
    " and.b32   %r200, %r203, -65536;\n" \
    " mov.b32 %f566, %r200;\n" \
    " shl.b32  %r201, %r204, 16;\n" \
    " mov.b32 %f565, %r201;\n" \
    " and.b32   %r202, %r204, -65536;\n" \
    " mov.b32 %f564, %r202;\n" \
    "$L__BB3_33:\n" \
    " ld.global.f32  %f426, [%rd192+64];\n" \
    " mul.f32  %f427, %f426, %f567;\n" \
    " fma.rn.f32  %f129, %f414, %f427, %f109;\n" \
    " mul.f32  %f428, %f426, %f566;\n" \
    " fma.rn.f32  %f130, %f415, %f428, %f110;\n" \
    " mul.f32  %f429, %f426, %f565;\n" \
    " fma.rn.f32  %f131, %f416, %f429, %f111;\n" \
    " mul.f32  %f430, %f426, %f564;\n" \
    " fma.rn.f32  %f132, %f417, %f430, %f112;\n" \
    " add.s64  %rd162, %rd191, 24;\n" \
    " mul.lo.s64  %rd163, %rd162, %rd4;\n" \
    " add.s64  %rd62, %rd163, %rd5;\n" \
    " shl.b64  %rd164, %rd62, 2;\n" \
    " add.s64  %rd165, %rd3, %rd164;\n" \
    " ld.global.v4.f32  {%f431, %f432, %f433, %f434}, [%rd165];\n" \
    " @%p20 bra  $L__BB3_35;\n" \
    " bra.uni  $L__BB3_34;\n" \
    "$L__BB3_35:\n" \
    " add.s64  %rd169, %rd2, %rd164;\n" \
    " ld.global.v4.f32  {%f571, %f570, %f569, %f568}, [%rd169];\n" \
    " bra.uni  $L__BB3_36;\n" \
    "$L__BB3_34:\n" \
    " shl.b64  %rd166, %rd62, 1;\n" \
    " add.s64  %rd167, %rd2, %rd166;\n" \
    " ld.global.v2.u32  {%r211, %r212}, [%rd167];\n" \
    " shl.b32  %r207, %r211, 16;\n" \
    " mov.b32 %f571, %r207;\n" \
    " and.b32   %r208, %r211, -65536;\n" \
    " mov.b32 %f570, %r208;\n" \
    " shl.b32  %r209, %r212, 16;\n" \
    " mov.b32 %f569, %r209;\n" \
    " and.b32   %r210, %r212, -65536;\n" \
    " mov.b32 %f568, %r210;\n" \
    "$L__BB3_36:\n" \
    " add.s64  %rd63, %rd192, 128;\n" \
    " ld.global.f32  %f443, [%rd192+96];\n" \
    " mul.f32  %f444, %f443, %f571;\n" \
    " fma.rn.f32  %f575, %f431, %f444, %f129;\n" \
    " mul.f32  %f445, %f443, %f570;\n" \
    " fma.rn.f32  %f574, %f432, %f445, %f130;\n" \
    " mul.f32  %f446, %f443, %f569;\n" \
    " fma.rn.f32  %f573, %f433, %f446, %f131;\n" \
    " mul.f32  %f447, %f443, %f568;\n" \
    " fma.rn.f32  %f572, %f434, %f447, %f132;\n" \
    " add.s64  %rd191, %rd191, 32;\n" \
    " cvt.u32.u64  %r215, %rd191;\n" \
    " setp.lt.s32  %p24, %r215, %r3;\n" \
    " mov.u64  %rd192, %rd63;\n" \
    " @%p24 bra  $L__BB3_24;\n" \
    " bra.uni  $L__BB3_37;\n" \
    "$L__BB3_3:\n" \
    " setp.eq.s32  %p7, %r6, 0;\n" \
    " @%p7 bra  $L__BB3_10;\n" \
    " bra.uni  $L__BB3_4;\n" \
    "$L__BB3_10:\n" \
    " setp.eq.s32  %p12, %r424, 0;\n" \
    " mov.f32  %f572, 0f00000000;\n" \
    " mov.f32  %f573, %f572;\n" \
    " mov.f32  %f574, %f572;\n" \
    " mov.f32  %f575, %f572;\n" \
    " @%p12 bra  $L__BB3_13;\n" \
    " cvt.s64.s32  %rd182, %r425;\n" \
    " mul.wide.s32  %rd97, %r425, 4;\n" \
    " add.s64  %rd183, %rd1, %rd97;\n" \
    " mov.f32  %f572, 0f00000000;\n" \
    "$L__BB3_12:\n" \
    " .pragma \"nounroll\";\n" \
    " mul.lo.s64  %rd98, %rd182, %rd4;\n" \
    " add.s64  %rd99, %rd98, %rd5;\n" \
    " shl.b64  %rd100, %rd99, 1;\n" \
    " add.s64  %rd101, %rd3, %rd100;\n" \
    " ld.global.v2.u32  {%r135, %r136}, [%rd101];\n" \
    " shl.b32  %r131, %r135, 16;\n" \
    " mov.b32 %f258, %r131;\n" \
    " and.b32   %r132, %r135, -65536;\n" \
    " mov.b32 %f259, %r132;\n" \
    " shl.b32  %r133, %r136, 16;\n" \
    " mov.b32 %f260, %r133;\n" \
    " and.b32   %r134, %r136, -65536;\n" \
    " mov.b32 %f261, %r134;\n" \
    " shl.b64  %rd102, %rd99, 2;\n" \
    " add.s64  %rd103, %rd2, %rd102;\n" \
    " ld.global.v4.f32  {%f262, %f263, %f264, %f265}, [%rd103];\n" \
    " ld.global.f32  %f270, [%rd183];\n" \
    " mul.f32  %f271, %f270, %f262;\n" \
    " fma.rn.f32  %f575, %f258, %f271, %f575;\n" \
    " mul.f32  %f272, %f270, %f263;\n" \
    " fma.rn.f32  %f574, %f259, %f272, %f574;\n" \
    " mul.f32  %f273, %f270, %f264;\n" \
    " fma.rn.f32  %f573, %f260, %f273, %f573;\n" \
    " mul.f32  %f274, %f270, %f265;\n" \
    " fma.rn.f32  %f572, %f261, %f274, %f572;\n" \
    " add.s64  %rd182, %rd182, 8;\n" \
    " cvt.u32.u64  %r425, %rd182;\n" \
    " add.s64  %rd183, %rd183, 32;\n" \
    " add.s32  %r424, %r424, -1;\n" \
    " setp.ne.s32  %p13, %r424, 0;\n" \
    " @%p13 bra  $L__BB3_12;\n" \
    "$L__BB3_13:\n" \
    " setp.lt.u32  %p14, %r7, 24;\n" \
    " @%p14 bra  $L__BB3_37;\n" \
    " add.s32  %r139, %r425, 24;\n" \
    " cvt.s64.s32  %rd188, %r139;\n" \
    " add.s32  %r140, %r425, 16;\n" \
    " cvt.s64.s32  %rd187, %r140;\n" \
    " add.s32  %r141, %r425, 8;\n" \
    " cvt.s64.s32  %rd186, %r141;\n" \
    " cvt.s64.s32  %rd185, %r425;\n" \
    " mul.wide.s32  %rd104, %r425, 4;\n" \
    " add.s64  %rd105, %rd1, %rd104;\n" \
    " add.s64  %rd184, %rd105, 64;\n" \
    "$L__BB3_15:\n" \
    " mul.lo.s64  %rd106, %rd185, %rd4;\n" \
    " add.s64  %rd107, %rd106, %rd5;\n" \
    " shl.b64  %rd108, %rd107, 1;\n" \
    " add.s64  %rd109, %rd3, %rd108;\n" \
    " ld.global.v2.u32  {%r158, %r159}, [%rd109];\n" \
    " shl.b32  %r142, %r158, 16;\n" \
    " mov.b32 %f275, %r142;\n" \
    " and.b32   %r143, %r158, -65536;\n" \
    " mov.b32 %f276, %r143;\n" \
    " shl.b32  %r144, %r159, 16;\n" \
    " mov.b32 %f277, %r144;\n" \
    " and.b32   %r145, %r159, -65536;\n" \
    " mov.b32 %f278, %r145;\n" \
    " shl.b64  %rd110, %rd107, 2;\n" \
    " add.s64  %rd111, %rd2, %rd110;\n" \
    " ld.global.v4.f32  {%f291, %f292, %f293, %f294}, [%rd111];\n" \
    " ld.global.f32  %f299, [%rd184+-64];\n" \
    " mul.f32  %f300, %f299, %f291;\n" \
    " fma.rn.f32  %f301, %f275, %f300, %f575;\n" \
    " mul.f32  %f302, %f299, %f292;\n" \
    " fma.rn.f32  %f303, %f276, %f302, %f574;\n" \
    " mul.f32  %f304, %f299, %f293;\n" \
    " fma.rn.f32  %f305, %f277, %f304, %f573;\n" \
    " mul.f32  %f306, %f299, %f294;\n" \
    " fma.rn.f32  %f307, %f278, %f306, %f572;\n" \
    " mul.lo.s64  %rd112, %rd186, %rd4;\n" \
    " add.s64  %rd113, %rd112, %rd5;\n" \
    " shl.b64  %rd114, %rd113, 1;\n" \
    " add.s64  %rd115, %rd3, %rd114;\n" \
    " ld.global.v2.u32  {%r162, %r163}, [%rd115];\n" \
    " shl.b32  %r146, %r162, 16;\n" \
    " mov.b32 %f279, %r146;\n" \
    " and.b32   %r147, %r162, -65536;\n" \
    " mov.b32 %f280, %r147;\n" \
    " shl.b32  %r148, %r163, 16;\n" \
    " mov.b32 %f281, %r148;\n" \
    " and.b32   %r149, %r163, -65536;\n" \
    " mov.b32 %f282, %r149;\n" \
    " shl.b64  %rd116, %rd113, 2;\n" \
    " add.s64  %rd117, %rd2, %rd116;\n" \
    " ld.global.v4.f32  {%f308, %f309, %f310, %f311}, [%rd117];\n" \
    " ld.global.f32  %f316, [%rd184+-32];\n" \
    " mul.f32  %f317, %f316, %f308;\n" \
    " fma.rn.f32  %f318, %f279, %f317, %f301;\n" \
    " mul.f32  %f319, %f316, %f309;\n" \
    " fma.rn.f32  %f320, %f280, %f319, %f303;\n" \
    " mul.f32  %f321, %f316, %f310;\n" \
    " fma.rn.f32  %f322, %f281, %f321, %f305;\n" \
    " mul.f32  %f323, %f316, %f311;\n" \
    " fma.rn.f32  %f324, %f282, %f323, %f307;\n" \
    " mul.lo.s64  %rd118, %rd187, %rd4;\n" \
    " add.s64  %rd119, %rd118, %rd5;\n" \
    " shl.b64  %rd120, %rd119, 1;\n" \
    " add.s64  %rd121, %rd3, %rd120;\n" \
    " ld.global.v2.u32  {%r166, %r167}, [%rd121];\n" \
    " shl.b32  %r150, %r166, 16;\n" \
    " mov.b32 %f283, %r150;\n" \
    " and.b32   %r151, %r166, -65536;\n" \
    " mov.b32 %f284, %r151;\n" \
    " shl.b32  %r152, %r167, 16;\n" \
    " mov.b32 %f285, %r152;\n" \
    " and.b32   %r153, %r167, -65536;\n" \
    " mov.b32 %f286, %r153;\n" \
    " shl.b64  %rd122, %rd119, 2;\n" \
    " add.s64  %rd123, %rd2, %rd122;\n" \
    " ld.global.v4.f32  {%f325, %f326, %f327, %f328}, [%rd123];\n" \
    " ld.global.f32  %f333, [%rd184];\n" \
    " mul.f32  %f334, %f333, %f325;\n" \
    " fma.rn.f32  %f335, %f283, %f334, %f318;\n" \
    " mul.f32  %f336, %f333, %f326;\n" \
    " fma.rn.f32  %f337, %f284, %f336, %f320;\n" \
    " mul.f32  %f338, %f333, %f327;\n" \
    " fma.rn.f32  %f339, %f285, %f338, %f322;\n" \
    " mul.f32  %f340, %f333, %f328;\n" \
    " fma.rn.f32  %f341, %f286, %f340, %f324;\n" \
    " mul.lo.s64  %rd124, %rd188, %rd4;\n" \
    " add.s64  %rd125, %rd124, %rd5;\n" \
    " shl.b64  %rd126, %rd125, 1;\n" \
    " add.s64  %rd127, %rd3, %rd126;\n" \
    " ld.global.v2.u32  {%r170, %r171}, [%rd127];\n" \
    " shl.b32  %r154, %r170, 16;\n" \
    " mov.b32 %f287, %r154;\n" \
    " and.b32   %r155, %r170, -65536;\n" \
    " mov.b32 %f288, %r155;\n" \
    " shl.b32  %r156, %r171, 16;\n" \
    " mov.b32 %f289, %r156;\n" \
    " and.b32   %r157, %r171, -65536;\n" \
    " mov.b32 %f290, %r157;\n" \
    " shl.b64  %rd128, %rd125, 2;\n" \
    " add.s64  %rd129, %rd2, %rd128;\n" \
    " ld.global.v4.f32  {%f342, %f343, %f344, %f345}, [%rd129];\n" \
    " ld.global.f32  %f350, [%rd184+32];\n" \
    " mul.f32  %f351, %f350, %f342;\n" \
    " fma.rn.f32  %f575, %f287, %f351, %f335;\n" \
    " mul.f32  %f352, %f350, %f343;\n" \
    " fma.rn.f32  %f574, %f288, %f352, %f337;\n" \
    " mul.f32  %f353, %f350, %f344;\n" \
    " fma.rn.f32  %f573, %f289, %f353, %f339;\n" \
    " mul.f32  %f354, %f350, %f345;\n" \
    " fma.rn.f32  %f572, %f290, %f354, %f341;\n" \
    " add.s64  %rd185, %rd185, 32;\n" \
    " cvt.u32.u64  %r174, %rd185;\n" \
    " add.s64  %rd188, %rd188, 32;\n" \
    " add.s64  %rd187, %rd187, 32;\n" \
    " add.s64  %rd186, %rd186, 32;\n" \
    " add.s64  %rd184, %rd184, 128;\n" \
    " setp.lt.s32  %p15, %r174, %r3;\n" \
    " @%p15 bra  $L__BB3_15;\n" \
    " bra.uni  $L__BB3_37;\n" \
    "$L__BB3_4:\n" \
    " setp.eq.s32  %p8, %r424, 0;\n" \
    " mov.f32  %f572, 0f00000000;\n" \
    " mov.f32  %f573, %f572;\n" \
    " mov.f32  %f574, %f572;\n" \
    " mov.f32  %f575, %f572;\n" \
    " @%p8 bra  $L__BB3_7;\n" \
    " cvt.s64.s32  %rd175, %r425;\n" \
    " mul.wide.s32  %rd69, %r425, 4;\n" \
    " add.s64  %rd176, %rd1, %rd69;\n" \
    " mov.f32  %f572, 0f00000000;\n" \
    "$L__BB3_6:\n" \
    " .pragma \"nounroll\";\n" \
    " mul.lo.s64  %rd70, %rd175, %rd4;\n" \
    " add.s64  %rd71, %rd70, %rd5;\n" \
    " shl.b64  %rd72, %rd71, 1;\n" \
    " add.s64  %rd73, %rd3, %rd72;\n" \
    " ld.global.v2.u32  {%r55, %r56}, [%rd73];\n" \
    " shl.b32  %r47, %r55, 16;\n" \
    " mov.b32 %f173, %r47;\n" \
    " and.b32   %r48, %r55, -65536;\n" \
    " mov.b32 %f174, %r48;\n" \
    " shl.b32  %r49, %r56, 16;\n" \
    " mov.b32 %f175, %r49;\n" \
    " and.b32   %r50, %r56, -65536;\n" \
    " mov.b32 %f176, %r50;\n" \
    " add.s64  %rd74, %rd2, %rd72;\n" \
    " ld.global.v2.u32  {%r59, %r60}, [%rd74];\n" \
    " shl.b32  %r51, %r59, 16;\n" \
    " mov.b32 %f177, %r51;\n" \
    " and.b32   %r52, %r59, -65536;\n" \
    " mov.b32 %f178, %r52;\n" \
    " shl.b32  %r53, %r60, 16;\n" \
    " mov.b32 %f179, %r53;\n" \
    " and.b32   %r54, %r60, -65536;\n" \
    " mov.b32 %f180, %r54;\n" \
    " ld.global.f32  %f181, [%rd176];\n" \
    " mul.f32  %f182, %f181, %f177;\n" \
    " fma.rn.f32  %f575, %f173, %f182, %f575;\n" \
    " mul.f32  %f183, %f181, %f178;\n" \
    " fma.rn.f32  %f574, %f174, %f183, %f574;\n" \
    " mul.f32  %f184, %f181, %f179;\n" \
    " fma.rn.f32  %f573, %f175, %f184, %f573;\n" \
    " mul.f32  %f185, %f181, %f180;\n" \
    " fma.rn.f32  %f572, %f176, %f185, %f572;\n" \
    " add.s64  %rd175, %rd175, 8;\n" \
    " cvt.u32.u64  %r425, %rd175;\n" \
    " add.s64  %rd176, %rd176, 32;\n" \
    " add.s32  %r424, %r424, -1;\n" \
    " setp.ne.s32  %p9, %r424, 0;\n" \
    " @%p9 bra  $L__BB3_6;\n" \
    "$L__BB3_7:\n" \
    " setp.lt.u32  %p10, %r7, 24;\n" \
    " @%p10 bra  $L__BB3_37;\n" \
    " add.s32  %r63, %r425, 24;\n" \
    " cvt.s64.s32  %rd181, %r63;\n" \
    " add.s32  %r64, %r425, 16;\n" \
    " cvt.s64.s32  %rd180, %r64;\n" \
    " add.s32  %r65, %r425, 8;\n" \
    " cvt.s64.s32  %rd178, %r65;\n" \
    " cvt.s64.s32  %rd179, %r425;\n" \
    " mul.wide.s32  %rd75, %r425, 4;\n" \
    " add.s64  %rd76, %rd1, %rd75;\n" \
    " add.s64  %rd177, %rd76, 64;\n" \
    "$L__BB3_9:\n" \
    " mul.lo.s64  %rd77, %rd179, %rd4;\n" \
    " add.s64  %rd78, %rd77, %rd5;\n" \
    " shl.b64  %rd79, %rd78, 1;\n" \
    " add.s64  %rd80, %rd3, %rd79;\n" \
    " ld.global.v2.u32  {%r98, %r99}, [%rd80];\n" \
    " shl.b32  %r66, %r98, 16;\n" \
    " mov.b32 %f186, %r66;\n" \
    " and.b32   %r67, %r98, -65536;\n" \
    " mov.b32 %f187, %r67;\n" \
    " shl.b32  %r68, %r99, 16;\n" \
    " mov.b32 %f188, %r68;\n" \
    " and.b32   %r69, %r99, -65536;\n" \
    " mov.b32 %f189, %r69;\n" \
    " add.s64  %rd81, %rd2, %rd79;\n" \
    " ld.global.v2.u32  {%r102, %r103}, [%rd81];\n" \
    " shl.b32  %r70, %r102, 16;\n" \
    " mov.b32 %f190, %r70;\n" \
    " and.b32   %r71, %r102, -65536;\n" \
    " mov.b32 %f191, %r71;\n" \
    " shl.b32  %r72, %r103, 16;\n" \
    " mov.b32 %f192, %r72;\n" \
    " and.b32   %r73, %r103, -65536;\n" \
    " mov.b32 %f193, %r73;\n" \
    " ld.global.f32  %f218, [%rd177+-64];\n" \
    " mul.f32  %f219, %f218, %f190;\n" \
    " fma.rn.f32  %f220, %f186, %f219, %f575;\n" \
    " mul.f32  %f221, %f218, %f191;\n" \
    " fma.rn.f32  %f222, %f187, %f221, %f574;\n" \
    " mul.f32  %f223, %f218, %f192;\n" \
    " fma.rn.f32  %f224, %f188, %f223, %f573;\n" \
    " mul.f32  %f225, %f218, %f193;\n" \
    " fma.rn.f32  %f226, %f189, %f225, %f572;\n" \
    " mul.lo.s64  %rd82, %rd178, %rd4;\n" \
    " add.s64  %rd83, %rd82, %rd5;\n" \
    " shl.b64  %rd84, %rd83, 1;\n" \
    " add.s64  %rd85, %rd3, %rd84;\n" \
    " ld.global.v2.u32  {%r106, %r107}, [%rd85];\n" \
    " shl.b32  %r74, %r106, 16;\n" \
    " mov.b32 %f194, %r74;\n" \
    " and.b32   %r75, %r106, -65536;\n" \
    " mov.b32 %f195, %r75;\n" \
    " shl.b32  %r76, %r107, 16;\n" \
    " mov.b32 %f196, %r76;\n" \
    " and.b32   %r77, %r107, -65536;\n" \
    " mov.b32 %f197, %r77;\n" \
    " add.s64  %rd86, %rd2, %rd84;\n" \
    " ld.global.v2.u32  {%r110, %r111}, [%rd86];\n" \
    " shl.b32  %r78, %r110, 16;\n" \
    " mov.b32 %f198, %r78;\n" \
    " and.b32   %r79, %r110, -65536;\n" \
    " mov.b32 %f199, %r79;\n" \
    " shl.b32  %r80, %r111, 16;\n" \
    " mov.b32 %f200, %r80;\n" \
    " and.b32   %r81, %r111, -65536;\n" \
    " mov.b32 %f201, %r81;\n" \
    " ld.global.f32  %f227, [%rd177+-32];\n" \
    " mul.f32  %f228, %f227, %f198;\n" \
    " fma.rn.f32  %f229, %f194, %f228, %f220;\n" \
    " mul.f32  %f230, %f227, %f199;\n" \
    " fma.rn.f32  %f231, %f195, %f230, %f222;\n" \
    " mul.f32  %f232, %f227, %f200;\n" \
    " fma.rn.f32  %f233, %f196, %f232, %f224;\n" \
    " mul.f32  %f234, %f227, %f201;\n" \
    " fma.rn.f32  %f235, %f197, %f234, %f226;\n" \
    " mul.lo.s64  %rd87, %rd180, %rd4;\n" \
    " add.s64  %rd88, %rd87, %rd5;\n" \
    " shl.b64  %rd89, %rd88, 1;\n" \
    " add.s64  %rd90, %rd3, %rd89;\n" \
    " ld.global.v2.u32  {%r114, %r115}, [%rd90];\n" \
    " shl.b32  %r82, %r114, 16;\n" \
    " mov.b32 %f202, %r82;\n" \
    " and.b32   %r83, %r114, -65536;\n" \
    " mov.b32 %f203, %r83;\n" \
    " shl.b32  %r84, %r115, 16;\n" \
    " mov.b32 %f204, %r84;\n" \
    " and.b32   %r85, %r115, -65536;\n" \
    " mov.b32 %f205, %r85;\n" \
    " add.s64  %rd91, %rd2, %rd89;\n" \
    " ld.global.v2.u32  {%r118, %r119}, [%rd91];\n" \
    " shl.b32  %r86, %r118, 16;\n" \
    " mov.b32 %f206, %r86;\n" \
    " and.b32   %r87, %r118, -65536;\n" \
    " mov.b32 %f207, %r87;\n" \
    " shl.b32  %r88, %r119, 16;\n" \
    " mov.b32 %f208, %r88;\n" \
    " and.b32   %r89, %r119, -65536;\n" \
    " mov.b32 %f209, %r89;\n" \
    " ld.global.f32  %f236, [%rd177];\n" \
    " mul.f32  %f237, %f236, %f206;\n" \
    " fma.rn.f32  %f238, %f202, %f237, %f229;\n" \
    " mul.f32  %f239, %f236, %f207;\n" \
    " fma.rn.f32  %f240, %f203, %f239, %f231;\n" \
    " mul.f32  %f241, %f236, %f208;\n" \
    " fma.rn.f32  %f242, %f204, %f241, %f233;\n" \
    " mul.f32  %f243, %f236, %f209;\n" \
    " fma.rn.f32  %f244, %f205, %f243, %f235;\n" \
    " mul.lo.s64  %rd92, %rd181, %rd4;\n" \
    " add.s64  %rd93, %rd92, %rd5;\n" \
    " shl.b64  %rd94, %rd93, 1;\n" \
    " add.s64  %rd95, %rd3, %rd94;\n" \
    " ld.global.v2.u32  {%r122, %r123}, [%rd95];\n" \
    " shl.b32  %r90, %r122, 16;\n" \
    " mov.b32 %f210, %r90;\n" \
    " and.b32   %r91, %r122, -65536;\n" \
    " mov.b32 %f211, %r91;\n" \
    " shl.b32  %r92, %r123, 16;\n" \
    " mov.b32 %f212, %r92;\n" \
    " and.b32   %r93, %r123, -65536;\n" \
    " mov.b32 %f213, %r93;\n" \
    " add.s64  %rd96, %rd2, %rd94;\n" \
    " ld.global.v2.u32  {%r126, %r127}, [%rd96];\n" \
    " shl.b32  %r94, %r126, 16;\n" \
    " mov.b32 %f214, %r94;\n" \
    " and.b32   %r95, %r126, -65536;\n" \
    " mov.b32 %f215, %r95;\n" \
    " shl.b32  %r96, %r127, 16;\n" \
    " mov.b32 %f216, %r96;\n" \
    " and.b32   %r97, %r127, -65536;\n" \
    " mov.b32 %f217, %r97;\n" \
    " ld.global.f32  %f245, [%rd177+32];\n" \
    " mul.f32  %f246, %f245, %f214;\n" \
    " fma.rn.f32  %f575, %f210, %f246, %f238;\n" \
    " mul.f32  %f247, %f245, %f215;\n" \
    " fma.rn.f32  %f574, %f211, %f247, %f240;\n" \
    " mul.f32  %f248, %f245, %f216;\n" \
    " fma.rn.f32  %f573, %f212, %f248, %f242;\n" \
    " mul.f32  %f249, %f245, %f217;\n" \
    " fma.rn.f32  %f572, %f213, %f249, %f244;\n" \
    " add.s64  %rd179, %rd179, 32;\n" \
    " cvt.u32.u64  %r130, %rd179;\n" \
    " add.s64  %rd181, %rd181, 32;\n" \
    " add.s64  %rd180, %rd180, 32;\n" \
    " add.s64  %rd178, %rd178, 32;\n" \
    " add.s64  %rd177, %rd177, 128;\n" \
    " setp.lt.s32  %p11, %r130, %r3;\n" \
    " @%p11 bra  $L__BB3_9;\n" \
    "$L__BB3_37:\n" \
    " mov.u32 %r217, %tid.y;\n" \
    " mov.u32 %r219, %tid.x;\n" \
    " mov.u32  %r243, _ZZ22alien_xf_rmsnorm_dw_v4E4part;\n" \
    " mad.lo.s32  %r244, %r217, 528, %r243;\n" \
    " shl.b32  %r245, %r219, 4;\n" \
    " add.s32  %r246, %r244, %r245;\n" \
    " st.shared.f32  [%r246], %f575;\n" \
    " mov.u32 %r223, %tid.y;\n" \
    " mov.u32 %r225, %tid.x;\n" \
    " mad.lo.s32  %r247, %r223, 528, %r243;\n" \
    " shl.b32  %r248, %r225, 4;\n" \
    " add.s32  %r249, %r247, %r248;\n" \
    " st.shared.f32  [%r249+4], %f574;\n" \
    " mov.u32 %r229, %tid.y;\n" \
    " mov.u32 %r231, %tid.x;\n" \
    " mad.lo.s32  %r250, %r229, 528, %r243;\n" \
    " shl.b32  %r251, %r231, 4;\n" \
    " add.s32  %r252, %r250, %r251;\n" \
    " st.shared.f32  [%r252+8], %f573;\n" \
    " mov.u32 %r235, %tid.y;\n" \
    " mov.u32 %r237, %tid.x;\n" \
    " mad.lo.s32  %r253, %r235, 528, %r243;\n" \
    " shl.b32  %r254, %r237, 4;\n" \
    " add.s32  %r255, %r253, %r254;\n" \
    " st.shared.f32  [%r255+12], %f572;\n" \
    " bar.sync 0;\n" \
    " mov.u32 %r241, %tid.y;\n" \
    " setp.ne.s32  %p25, %r241, 0;\n" \
    " or.pred   %p27, %p1, %p25;\n" \
    " @%p27 bra  $L__BB3_39;\n" \
    " mov.u32 %r256, %tid.x;\n" \
    " shl.b32  %r352, %r256, 4;\n" \
    " add.s32  %r354, %r243, %r352;\n" \
    " ld.shared.f32  %f456, [%r354];\n" \
    " mov.u32 %r259, %tid.x;\n" \
    " shl.b32  %r355, %r259, 4;\n" \
    " add.s32  %r356, %r243, 528;\n" \
    " add.s32  %r357, %r356, %r355;\n" \
    " ld.shared.f32  %f457, [%r357];\n" \
    " add.f32  %f458, %f456, %f457;\n" \
    " mov.u32 %r262, %tid.x;\n" \
    " shl.b32  %r358, %r262, 4;\n" \
    " add.s32  %r359, %r243, 1056;\n" \
    " add.s32  %r360, %r359, %r358;\n" \
    " ld.shared.f32  %f459, [%r360];\n" \
    " add.f32  %f460, %f458, %f459;\n" \
    " mov.u32 %r265, %tid.x;\n" \
    " shl.b32  %r361, %r265, 4;\n" \
    " add.s32  %r362, %r243, 1584;\n" \
    " add.s32  %r363, %r362, %r361;\n" \
    " ld.shared.f32  %f461, [%r363];\n" \
    " add.f32  %f462, %f460, %f461;\n" \
    " mov.u32 %r268, %tid.x;\n" \
    " shl.b32  %r364, %r268, 4;\n" \
    " add.s32  %r365, %r243, 2112;\n" \
    " add.s32  %r366, %r365, %r364;\n" \
    " ld.shared.f32  %f463, [%r366];\n" \
    " add.f32  %f464, %f462, %f463;\n" \
    " mov.u32 %r271, %tid.x;\n" \
    " shl.b32  %r367, %r271, 4;\n" \
    " add.s32  %r368, %r243, 2640;\n" \
    " add.s32  %r369, %r368, %r367;\n" \
    " ld.shared.f32  %f465, [%r369];\n" \
    " add.f32  %f466, %f464, %f465;\n" \
    " mov.u32 %r274, %tid.x;\n" \
    " shl.b32  %r370, %r274, 4;\n" \
    " add.s32  %r371, %r243, 3168;\n" \
    " add.s32  %r372, %r371, %r370;\n" \
    " ld.shared.f32  %f467, [%r372];\n" \
    " add.f32  %f468, %f466, %f467;\n" \
    " mov.u32 %r277, %tid.x;\n" \
    " shl.b32  %r373, %r277, 4;\n" \
    " add.s32  %r374, %r243, 3696;\n" \
    " add.s32  %r375, %r374, %r373;\n" \
    " ld.shared.f32  %f469, [%r375];\n" \
    " add.f32  %f449, %f468, %f469;\n" \
    " mul.wide.s32  %rd174, %r1, 4;\n" \
    " add.s64  %rd170, %rd65, %rd174;\n" \
    " atom.add.f32 %f448, [%rd170], %f449;\n" \
    " mov.u32 %r280, %tid.x;\n" \
    " shl.b32  %r376, %r280, 4;\n" \
    " add.s32  %r377, %r243, %r376;\n" \
    " ld.shared.f32  %f470, [%r377+4];\n" \
    " mov.u32 %r283, %tid.x;\n" \
    " shl.b32  %r378, %r283, 4;\n" \
    " add.s32  %r379, %r356, %r378;\n" \
    " ld.shared.f32  %f471, [%r379+4];\n" \
    " add.f32  %f472, %f470, %f471;\n" \
    " mov.u32 %r286, %tid.x;\n" \
    " shl.b32  %r380, %r286, 4;\n" \
    " add.s32  %r381, %r359, %r380;\n" \
    " ld.shared.f32  %f473, [%r381+4];\n" \
    " add.f32  %f474, %f472, %f473;\n" \
    " mov.u32 %r289, %tid.x;\n" \
    " shl.b32  %r382, %r289, 4;\n" \
    " add.s32  %r383, %r362, %r382;\n" \
    " ld.shared.f32  %f475, [%r383+4];\n" \
    " add.f32  %f476, %f474, %f475;\n" \
    " mov.u32 %r292, %tid.x;\n" \
    " shl.b32  %r384, %r292, 4;\n" \
    " add.s32  %r385, %r365, %r384;\n" \
    " ld.shared.f32  %f477, [%r385+4];\n" \
    " add.f32  %f478, %f476, %f477;\n" \
    " mov.u32 %r295, %tid.x;\n" \
    " shl.b32  %r386, %r295, 4;\n" \
    " add.s32  %r387, %r368, %r386;\n" \
    " ld.shared.f32  %f479, [%r387+4];\n" \
    " add.f32  %f480, %f478, %f479;\n" \
    " mov.u32 %r298, %tid.x;\n" \
    " shl.b32  %r388, %r298, 4;\n" \
    " add.s32  %r389, %r371, %r388;\n" \
    " ld.shared.f32  %f481, [%r389+4];\n" \
    " add.f32  %f482, %f480, %f481;\n" \
    " mov.u32 %r301, %tid.x;\n" \
    " shl.b32  %r390, %r301, 4;\n" \
    " add.s32  %r391, %r374, %r390;\n" \
    " ld.shared.f32  %f483, [%r391+4];\n" \
    " add.f32  %f451, %f482, %f483;\n" \
    " add.s64  %rd171, %rd170, 4;\n" \
    " atom.add.f32 %f450, [%rd171], %f451;\n" \
    " mov.u32 %r304, %tid.x;\n" \
    " shl.b32  %r392, %r304, 4;\n" \
    " add.s32  %r393, %r243, %r392;\n" \
    " ld.shared.f32  %f484, [%r393+8];\n" \
    " mov.u32 %r307, %tid.x;\n" \
    " shl.b32  %r394, %r307, 4;\n" \
    " add.s32  %r395, %r356, %r394;\n" \
    " ld.shared.f32  %f485, [%r395+8];\n" \
    " add.f32  %f486, %f484, %f485;\n" \
    " mov.u32 %r310, %tid.x;\n" \
    " shl.b32  %r396, %r310, 4;\n" \
    " add.s32  %r397, %r359, %r396;\n" \
    " ld.shared.f32  %f487, [%r397+8];\n" \
    " add.f32  %f488, %f486, %f487;\n" \
    " mov.u32 %r313, %tid.x;\n" \
    " shl.b32  %r398, %r313, 4;\n" \
    " add.s32  %r399, %r362, %r398;\n" \
    " ld.shared.f32  %f489, [%r399+8];\n" \
    " add.f32  %f490, %f488, %f489;\n" \
    " mov.u32 %r316, %tid.x;\n" \
    " shl.b32  %r400, %r316, 4;\n" \
    " add.s32  %r401, %r365, %r400;\n" \
    " ld.shared.f32  %f491, [%r401+8];\n" \
    " add.f32  %f492, %f490, %f491;\n" \
    " mov.u32 %r319, %tid.x;\n" \
    " shl.b32  %r402, %r319, 4;\n" \
    " add.s32  %r403, %r368, %r402;\n" \
    " ld.shared.f32  %f493, [%r403+8];\n" \
    " add.f32  %f494, %f492, %f493;\n" \
    " mov.u32 %r322, %tid.x;\n" \
    " shl.b32  %r404, %r322, 4;\n" \
    " add.s32  %r405, %r371, %r404;\n" \
    " ld.shared.f32  %f495, [%r405+8];\n" \
    " add.f32  %f496, %f494, %f495;\n" \
    " mov.u32 %r325, %tid.x;\n" \
    " shl.b32  %r406, %r325, 4;\n" \
    " add.s32  %r407, %r374, %r406;\n" \
    " ld.shared.f32  %f497, [%r407+8];\n" \
    " add.f32  %f453, %f496, %f497;\n" \
    " add.s64  %rd172, %rd170, 8;\n" \
    " atom.add.f32 %f452, [%rd172], %f453;\n" \
    " mov.u32 %r328, %tid.x;\n" \
    " shl.b32  %r408, %r328, 4;\n" \
    " add.s32  %r409, %r243, %r408;\n" \
    " ld.shared.f32  %f498, [%r409+12];\n" \
    " mov.u32 %r331, %tid.x;\n" \
    " shl.b32  %r410, %r331, 4;\n" \
    " add.s32  %r411, %r356, %r410;\n" \
    " ld.shared.f32  %f499, [%r411+12];\n" \
    " add.f32  %f500, %f498, %f499;\n" \
    " mov.u32 %r334, %tid.x;\n" \
    " shl.b32  %r412, %r334, 4;\n" \
    " add.s32  %r413, %r359, %r412;\n" \
    " ld.shared.f32  %f501, [%r413+12];\n" \
    " add.f32  %f502, %f500, %f501;\n" \
    " mov.u32 %r337, %tid.x;\n" \
    " shl.b32  %r414, %r337, 4;\n" \
    " add.s32  %r415, %r362, %r414;\n" \
    " ld.shared.f32  %f503, [%r415+12];\n" \
    " add.f32  %f504, %f502, %f503;\n" \
    " mov.u32 %r340, %tid.x;\n" \
    " shl.b32  %r416, %r340, 4;\n" \
    " add.s32  %r417, %r365, %r416;\n" \
    " ld.shared.f32  %f505, [%r417+12];\n" \
    " add.f32  %f506, %f504, %f505;\n" \
    " mov.u32 %r343, %tid.x;\n" \
    " shl.b32  %r418, %r343, 4;\n" \
    " add.s32  %r419, %r368, %r418;\n" \
    " ld.shared.f32  %f507, [%r419+12];\n" \
    " add.f32  %f508, %f506, %f507;\n" \
    " mov.u32 %r346, %tid.x;\n" \
    " shl.b32  %r420, %r346, 4;\n" \
    " add.s32  %r421, %r371, %r420;\n" \
    " ld.shared.f32  %f509, [%r421+12];\n" \
    " add.f32  %f510, %f508, %f509;\n" \
    " mov.u32 %r349, %tid.x;\n" \
    " shl.b32  %r422, %r349, 4;\n" \
    " add.s32  %r423, %r374, %r422;\n" \
    " ld.shared.f32  %f511, [%r423+12];\n" \
    " add.f32  %f455, %f510, %f511;\n" \
    " add.s64  %rd173, %rd170, 12;\n" \
    " atom.add.f32 %f454, [%rd173], %f455;\n" \
    "$L__BB3_39:\n" \
    " ret;\n" \
    "}\n" \
    ".visible .entry alien_xf_swiglu_fwd_v4(\n" \
    " .param .u64 alien_xf_swiglu_fwd_v4_param_0,\n" \
    " .param .u64 alien_xf_swiglu_fwd_v4_param_1,\n" \
    " .param .u64 alien_xf_swiglu_fwd_v4_param_2,\n" \
    " .param .u32 alien_xf_swiglu_fwd_v4_param_3,\n" \
    " .param .u32 alien_xf_swiglu_fwd_v4_param_4,\n" \
    " .param .u32 alien_xf_swiglu_fwd_v4_param_5,\n" \
    " .param .u32 alien_xf_swiglu_fwd_v4_param_6\n" \
    ")\n" \
    "{\n" \
    " .reg .pred  %p<8>;\n" \
    " .reg .b16  %rs<5>;\n" \
    " .reg .f32  %f<111>;\n" \
    " .reg .b32  %r<50>;\n" \
    " .reg .b64  %rd<27>;\n" \
    " ld.param.u64  %rd8, [alien_xf_swiglu_fwd_v4_param_0];\n" \
    " ld.param.u64  %rd9, [alien_xf_swiglu_fwd_v4_param_1];\n" \
    " ld.param.u64  %rd10, [alien_xf_swiglu_fwd_v4_param_2];\n" \
    " ld.param.u32  %r15, [alien_xf_swiglu_fwd_v4_param_3];\n" \
    " ld.param.u32  %r3, [alien_xf_swiglu_fwd_v4_param_4];\n" \
    " ld.param.u32  %r4, [alien_xf_swiglu_fwd_v4_param_5];\n" \
    " ld.param.u32  %r5, [alien_xf_swiglu_fwd_v4_param_6];\n" \
    " cvta.to.global.u64  %rd1, %rd10;\n" \
    " cvta.to.global.u64  %rd2, %rd9;\n" \
    " cvta.to.global.u64  %rd3, %rd8;\n" \
    " mov.u32 %r6, %ctaid.x;\n" \
    " mov.u32 %r9, %ntid.x;\n" \
    " mov.u32 %r12, %tid.x;\n" \
    " mad.lo.s32  %r1, %r9, %r6, %r12;\n" \
    " shr.u32  %r2, %r3, 2;\n" \
    " mul.lo.s32  %r16, %r2, %r15;\n" \
    " setp.ge.u32  %p1, %r1, %r16;\n" \
    " @%p1 bra  $L__BB4_10;\n" \
    " div.u32  %r17, %r1, %r2;\n" \
    " mul.lo.s32  %r18, %r17, %r2;\n" \
    " sub.s32  %r19, %r1, %r18;\n" \
    " shl.b32  %r20, %r19, 2;\n" \
    " cvt.u64.u32  %rd4, %r17;\n" \
    " cvt.s64.s32  %rd11, %r4;\n" \
    " mul.lo.s64  %rd12, %rd4, %rd11;\n" \
    " cvt.u64.u32  %rd5, %r20;\n" \
    " add.s64  %rd6, %rd12, %rd5;\n" \
    " and.b32   %r21, %r5, 1;\n" \
    " setp.eq.b32  %p2, %r21, 1;\n" \
    " mov.pred  %p3, 0;\n" \
    " xor.pred   %p4, %p2, %p3;\n" \
    " not.pred  %p5, %p4;\n" \
    " @%p5 bra  $L__BB4_3;\n" \
    " bra.uni  $L__BB4_2;\n" \
    "$L__BB4_3:\n" \
    " shl.b64  %rd15, %rd6, 2;\n" \
    " add.s64  %rd16, %rd3, %rd15;\n" \
    " ld.global.v4.f32  {%f103, %f104, %f105, %f106}, [%rd16];\n" \
    " bra.uni  $L__BB4_4;\n" \
    "$L__BB4_2:\n" \
    " shl.b64  %rd13, %rd6, 1;\n" \
    " add.s64  %rd14, %rd3, %rd13;\n" \
    " ld.global.v2.u32  {%r26, %r27}, [%rd14];\n" \
    " shl.b32  %r22, %r26, 16;\n" \
    " mov.b32 %f103, %r22;\n" \
    " and.b32   %r23, %r26, -65536;\n" \
    " mov.b32 %f104, %r23;\n" \
    " shl.b32  %r24, %r27, 16;\n" \
    " mov.b32 %f105, %r24;\n" \
    " and.b32   %r25, %r27, -65536;\n" \
    " mov.b32 %f106, %r25;\n" \
    "$L__BB4_4:\n" \
    " and.b32   %r30, %r5, 2;\n" \
    " setp.eq.s32  %p6, %r30, 0;\n" \
    " @%p6 bra  $L__BB4_6;\n" \
    " bra.uni  $L__BB4_5;\n" \
    "$L__BB4_6:\n" \
    " shl.b64  %rd19, %rd6, 2;\n" \
    " add.s64  %rd20, %rd2, %rd19;\n" \
    " ld.global.v4.f32  {%f110, %f109, %f108, %f107}, [%rd20];\n" \
    " bra.uni  $L__BB4_7;\n" \
    "$L__BB4_5:\n" \
    " shl.b64  %rd17, %rd6, 1;\n" \
    " add.s64  %rd18, %rd2, %rd17;\n" \
    " ld.global.v2.u32  {%r35, %r36}, [%rd18];\n" \
    " shl.b32  %r31, %r35, 16;\n" \
    " mov.b32 %f110, %r31;\n" \
    " and.b32   %r32, %r35, -65536;\n" \
    " mov.b32 %f109, %r32;\n" \
    " shl.b32  %r33, %r36, 16;\n" \
    " mov.b32 %f108, %r33;\n" \
    " and.b32   %r34, %r36, -65536;\n" \
    " mov.b32 %f107, %r34;\n" \
    "$L__BB4_7:\n" \
    " neg.f32  %f45, %f103;\n" \
    " mov.f32  %f46, 0f3F000000;\n" \
    " mov.f32  %f47, 0f3BBB989D;\n" \
    " fma.rn.f32  %f48, %f45, %f47, %f46;\n" \
    " cvt.sat.f32.f32  %f49, %f48;\n" \
    " mov.f32  %f50, 0f4B400001;\n" \
    " mov.f32  %f51, 0f437C0000;\n" \
    " fma.rm.f32  %f52, %f49, %f51, %f50;\n" \
    " add.f32  %f53, %f52, 0fCB40007F;\n" \
    " neg.f32  %f54, %f53;\n" \
    " mov.f32  %f55, 0f3FB8AA3B;\n" \
    " fma.rn.f32  %f56, %f45, %f55, %f54;\n" \
    " mov.f32  %f57, 0f32A57060;\n" \
    " fma.rn.f32  %f58, %f45, %f57, %f56;\n" \
    " mov.b32  %r39, %f52;\n" \
    " shl.b32  %r40, %r39, 23;\n" \
    " mov.b32  %f59, %r40;\n" \
    " ex2.approx.ftz.f32  %f60, %f58;\n" \
    " fma.rn.f32  %f61, %f60, %f59, 0f3F800000;\n" \
    " div.rn.f32  %f62, %f103, %f61;\n" \
    " mul.f32  %f25, %f110, %f62;\n" \
    " neg.f32  %f63, %f104;\n" \
    " fma.rn.f32  %f64, %f63, %f47, %f46;\n" \
    " cvt.sat.f32.f32  %f65, %f64;\n" \
    " fma.rm.f32  %f66, %f65, %f51, %f50;\n" \
    " add.f32  %f67, %f66, 0fCB40007F;\n" \
    " neg.f32  %f68, %f67;\n" \
    " fma.rn.f32  %f69, %f63, %f55, %f68;\n" \
    " fma.rn.f32  %f70, %f63, %f57, %f69;\n" \
    " mov.b32  %r41, %f66;\n" \
    " shl.b32  %r42, %r41, 23;\n" \
    " mov.b32  %f71, %r42;\n" \
    " ex2.approx.ftz.f32  %f72, %f70;\n" \
    " fma.rn.f32  %f73, %f72, %f71, 0f3F800000;\n" \
    " div.rn.f32  %f74, %f104, %f73;\n" \
    " mul.f32  %f26, %f109, %f74;\n" \
    " neg.f32  %f75, %f105;\n" \
    " fma.rn.f32  %f76, %f75, %f47, %f46;\n" \
    " cvt.sat.f32.f32  %f77, %f76;\n" \
    " fma.rm.f32  %f78, %f77, %f51, %f50;\n" \
    " add.f32  %f79, %f78, 0fCB40007F;\n" \
    " neg.f32  %f80, %f79;\n" \
    " fma.rn.f32  %f81, %f75, %f55, %f80;\n" \
    " fma.rn.f32  %f82, %f75, %f57, %f81;\n" \
    " mov.b32  %r43, %f78;\n" \
    " shl.b32  %r44, %r43, 23;\n" \
    " mov.b32  %f83, %r44;\n" \
    " ex2.approx.ftz.f32  %f84, %f82;\n" \
    " fma.rn.f32  %f85, %f84, %f83, 0f3F800000;\n" \
    " div.rn.f32  %f86, %f105, %f85;\n" \
    " mul.f32  %f27, %f108, %f86;\n" \
    " neg.f32  %f87, %f106;\n" \
    " fma.rn.f32  %f88, %f87, %f47, %f46;\n" \
    " cvt.sat.f32.f32  %f89, %f88;\n" \
    " fma.rm.f32  %f90, %f89, %f51, %f50;\n" \
    " add.f32  %f91, %f90, 0fCB40007F;\n" \
    " neg.f32  %f92, %f91;\n" \
    " fma.rn.f32  %f93, %f87, %f55, %f92;\n" \
    " fma.rn.f32  %f94, %f87, %f57, %f93;\n" \
    " mov.b32  %r45, %f90;\n" \
    " shl.b32  %r46, %r45, 23;\n" \
    " mov.b32  %f95, %r46;\n" \
    " ex2.approx.ftz.f32  %f96, %f94;\n" \
    " fma.rn.f32  %f97, %f96, %f95, 0f3F800000;\n" \
    " div.rn.f32  %f98, %f106, %f97;\n" \
    " mul.f32  %f28, %f107, %f98;\n" \
    " cvt.s64.s32  %rd21, %r3;\n" \
    " mul.lo.s64  %rd22, %rd4, %rd21;\n" \
    " add.s64  %rd7, %rd22, %rd5;\n" \
    " and.b32   %r47, %r5, 4;\n" \
    " setp.eq.s32  %p7, %r47, 0;\n" \
    " @%p7 bra  $L__BB4_9;\n" \
    " bra.uni  $L__BB4_8;\n" \
    "$L__BB4_9:\n" \
    " shl.b64  %rd25, %rd7, 2;\n" \
    " add.s64  %rd26, %rd1, %rd25;\n" \
    " st.global.v4.f32  [%rd26], {%f25, %f26, %f27, %f28};\n" \
    " bra.uni  $L__BB4_10;\n" \
    "$L__BB4_8:\n" \
    " cvt.rn.bf16.f32 %rs1, %f25;\n" \
    " cvt.rn.bf16.f32 %rs2, %f26;\n" \
    " cvt.rn.bf16.f32 %rs3, %f27;\n" \
    " cvt.rn.bf16.f32 %rs4, %f28;\n" \
    " shl.b64  %rd23, %rd7, 1;\n" \
    " add.s64  %rd24, %rd1, %rd23;\n" \
    " mov.b32  %r48, {%rs3, %rs4};\n" \
    " mov.b32  %r49, {%rs1, %rs2};\n" \
    " st.global.v2.u32  [%rd24], {%r49, %r48};\n" \
    "$L__BB4_10:\n" \
    " ret;\n" \
    "}\n" \
    ".visible .entry alien_xf_norm_fwd_v4(\n" \
    " .param .u64 alien_xf_norm_fwd_v4_param_0,\n" \
    " .param .u64 alien_xf_norm_fwd_v4_param_1,\n" \
    " .param .u64 alien_xf_norm_fwd_v4_param_2,\n" \
    " .param .u64 alien_xf_norm_fwd_v4_param_3,\n" \
    " .param .u64 alien_xf_norm_fwd_v4_param_4,\n" \
    " .param .u64 alien_xf_norm_fwd_v4_param_5,\n" \
    " .param .u64 alien_xf_norm_fwd_v4_param_6,\n" \
    " .param .u64 alien_xf_norm_fwd_v4_param_7,\n" \
    " .param .u32 alien_xf_norm_fwd_v4_param_8,\n" \
    " .param .u32 alien_xf_norm_fwd_v4_param_9,\n" \
    " .param .f32 alien_xf_norm_fwd_v4_param_10,\n" \
    " .param .u32 alien_xf_norm_fwd_v4_param_11,\n" \
    " .param .u32 alien_xf_norm_fwd_v4_param_12\n" \
    ")\n" \
    "{\n" \
    " .reg .pred  %p<31>;\n" \
    " .reg .b16  %rs<9>;\n" \
    " .reg .f32  %f<298>;\n" \
    " .reg .b32  %r<147>;\n" \
    " .reg .b64  %rd<51>;\n" \
    " .shared .align 4 .b8 _ZZ20alien_xf_norm_fwd_v4E2sh[128];\n" \
    " ld.param.u64  %rd17, [alien_xf_norm_fwd_v4_param_0];\n" \
    " ld.param.u64  %rd11, [alien_xf_norm_fwd_v4_param_1];\n" \
    " ld.param.u64  %rd12, [alien_xf_norm_fwd_v4_param_2];\n" \
    " ld.param.u64  %rd13, [alien_xf_norm_fwd_v4_param_3];\n" \
    " ld.param.u64  %rd14, [alien_xf_norm_fwd_v4_param_4];\n" \
    " ld.param.u64  %rd15, [alien_xf_norm_fwd_v4_param_5];\n" \
    " ld.param.u64  %rd18, [alien_xf_norm_fwd_v4_param_6];\n" \
    " ld.param.u64  %rd16, [alien_xf_norm_fwd_v4_param_7];\n" \
    " ld.param.u32  %r7, [alien_xf_norm_fwd_v4_param_9];\n" \
    " ld.param.f32  %f114, [alien_xf_norm_fwd_v4_param_10];\n" \
    " ld.param.u32  %r8, [alien_xf_norm_fwd_v4_param_11];\n" \
    " ld.param.u32  %r9, [alien_xf_norm_fwd_v4_param_12];\n" \
    " cvta.to.global.u64  %rd1, %rd18;\n" \
    " cvta.to.global.u64  %rd2, %rd14;\n" \
    " cvta.to.global.u64  %rd3, %rd13;\n" \
    " cvta.to.global.u64  %rd4, %rd15;\n" \
    " cvta.to.global.u64  %rd5, %rd12;\n" \
    " cvta.to.global.u64  %rd6, %rd11;\n" \
    " cvta.to.global.u64  %rd7, %rd17;\n" \
    " mov.u32 %r10, %ctaid.x;\n" \
    " mov.u32 %r13, %tid.x;\n" \
    " shl.b32  %r16, %r13, 2;\n" \
    " setp.ge.s32  %p1, %r16, %r7;\n" \
    " cvt.s64.s32  %rd8, %r10;\n" \
    " mul.wide.s32  %rd19, %r10, %r7;\n" \
    " cvt.s64.s32  %rd9, %r16;\n" \
    " add.s64  %rd10, %rd19, %rd9;\n" \
    " mov.f32  %f65, 0f00000000;\n" \
    " mov.f32  %f263, %f65;\n" \
    " mov.f32  %f264, %f65;\n" \
    " mov.f32  %f265, %f65;\n" \
    " mov.f32  %f266, %f65;\n" \
    " mov.f32  %f279, %f65;\n" \
    " @%p1 bra  $L__BB5_19;\n" \
    " and.b32   %r17, %r8, 1;\n" \
    " setp.eq.b32  %p2, %r17, 1;\n" \
    " mov.pred  %p3, 0;\n" \
    " xor.pred   %p4, %p2, %p3;\n" \
    " not.pred  %p5, %p4;\n" \
    " @%p5 bra  $L__BB5_3;\n" \
    " bra.uni  $L__BB5_2;\n" \
    "$L__BB5_3:\n" \
    " shl.b64  %rd22, %rd10, 2;\n" \
    " add.s64  %rd23, %rd7, %rd22;\n" \
    " ld.global.v4.f32  {%f266, %f265, %f264, %f263}, [%rd23];\n" \
    " bra.uni  $L__BB5_4;\n" \
    "$L__BB5_2:\n" \
    " shl.b64  %rd20, %rd10, 1;\n" \
    " add.s64  %rd21, %rd7, %rd20;\n" \
    " ld.global.v2.u32  {%r22, %r23}, [%rd21];\n" \
    " shl.b32  %r18, %r22, 16;\n" \
    " mov.b32 %f266, %r18;\n" \
    " and.b32   %r19, %r22, -65536;\n" \
    " mov.b32 %f265, %r19;\n" \
    " shl.b32  %r20, %r23, 16;\n" \
    " mov.b32 %f264, %r20;\n" \
    " and.b32   %r21, %r23, -65536;\n" \
    " mov.b32 %f263, %r21;\n" \
    "$L__BB5_4:\n" \
    " setp.eq.s64  %p6, %rd11, 0;\n" \
    " @%p6 bra  $L__BB5_9;\n" \
    " and.b32   %r26, %r8, 2;\n" \
    " setp.eq.s32  %p7, %r26, 0;\n" \
    " @%p7 bra  $L__BB5_7;\n" \
    " bra.uni  $L__BB5_6;\n" \
    "$L__BB5_7:\n" \
    " shl.b64  %rd26, %rd10, 2;\n" \
    " add.s64  %rd27, %rd6, %rd26;\n" \
    " ld.global.v4.f32  {%f262, %f261, %f260, %f259}, [%rd27];\n" \
    " bra.uni  $L__BB5_8;\n" \
    "$L__BB5_6:\n" \
    " shl.b64  %rd24, %rd10, 1;\n" \
    " add.s64  %rd25, %rd6, %rd24;\n" \
    " ld.global.v2.u32  {%r31, %r32}, [%rd25];\n" \
    " shl.b32  %r27, %r31, 16;\n" \
    " mov.b32 %f262, %r27;\n" \
    " and.b32   %r28, %r31, -65536;\n" \
    " mov.b32 %f261, %r28;\n" \
    " shl.b32  %r29, %r32, 16;\n" \
    " mov.b32 %f260, %r29;\n" \
    " and.b32   %r30, %r32, -65536;\n" \
    " mov.b32 %f259, %r30;\n" \
    "$L__BB5_8:\n" \
    " add.f32  %f266, %f262, %f266;\n" \
    " add.f32  %f265, %f261, %f265;\n" \
    " add.f32  %f264, %f260, %f264;\n" \
    " add.f32  %f263, %f259, %f263;\n" \
    "$L__BB5_9:\n" \
    " setp.eq.s64  %p8, %rd12, 0;\n" \
    " @%p8 bra  $L__BB5_14;\n" \
    " and.b32   %r35, %r8, 4;\n" \
    " setp.eq.s32  %p9, %r35, 0;\n" \
    " @%p9 bra  $L__BB5_12;\n" \
    " bra.uni  $L__BB5_11;\n" \
    "$L__BB5_12:\n" \
    " shl.b64  %rd30, %rd9, 2;\n" \
    " add.s64  %rd31, %rd5, %rd30;\n" \
    " ld.global.v4.f32  {%f270, %f269, %f268, %f267}, [%rd31];\n" \
    " bra.uni  $L__BB5_13;\n" \
    "$L__BB5_11:\n" \
    " shl.b64  %rd28, %rd9, 1;\n" \
    " add.s64  %rd29, %rd5, %rd28;\n" \
    " ld.global.v2.u32  {%r40, %r41}, [%rd29];\n" \
    " shl.b32  %r36, %r40, 16;\n" \
    " mov.b32 %f270, %r36;\n" \
    " and.b32   %r37, %r40, -65536;\n" \
    " mov.b32 %f269, %r37;\n" \
    " shl.b32  %r38, %r41, 16;\n" \
    " mov.b32 %f268, %r38;\n" \
    " and.b32   %r39, %r41, -65536;\n" \
    " mov.b32 %f267, %r39;\n" \
    "$L__BB5_13:\n" \
    " add.f32  %f266, %f270, %f266;\n" \
    " add.f32  %f265, %f269, %f265;\n" \
    " add.f32  %f264, %f268, %f264;\n" \
    " add.f32  %f263, %f267, %f263;\n" \
    "$L__BB5_14:\n" \
    " setp.eq.s64  %p10, %rd15, 0;\n" \
    " @%p10 bra  $L__BB5_18;\n" \
    " and.b32   %r44, %r8, 32;\n" \
    " setp.eq.s32  %p11, %r44, 0;\n" \
    " @%p11 bra  $L__BB5_17;\n" \
    " bra.uni  $L__BB5_16;\n" \
    "$L__BB5_17:\n" \
    " shl.b64  %rd34, %rd10, 2;\n" \
    " add.s64  %rd35, %rd4, %rd34;\n" \
    " st.global.v4.f32  [%rd35], {%f266, %f265, %f264, %f263};\n" \
    " bra.uni  $L__BB5_18;\n" \
    "$L__BB5_16:\n" \
    " cvt.rn.bf16.f32 %rs1, %f266;\n" \
    " cvt.rn.bf16.f32 %rs2, %f265;\n" \
    " cvt.rn.bf16.f32 %rs3, %f264;\n" \
    " cvt.rn.bf16.f32 %rs4, %f263;\n" \
    " shl.b64  %rd32, %rd10, 1;\n" \
    " add.s64  %rd33, %rd4, %rd32;\n" \
    " mov.b32  %r45, {%rs3, %rs4};\n" \
    " mov.b32  %r46, {%rs1, %rs2};\n" \
    " st.global.v2.u32  [%rd33], {%r46, %r45};\n" \
    "$L__BB5_18:\n" \
    " add.f32  %f148, %f266, 0f00000000;\n" \
    " add.f32  %f149, %f148, %f265;\n" \
    " add.f32  %f150, %f149, %f264;\n" \
    " add.f32  %f279, %f150, %f263;\n" \
    "$L__BB5_19:\n" \
    " setp.eq.s32  %p12, %r9, 0;\n" \
    " @%p12 bra  $L__BB5_27;\n" \
    " mov.u32  %r47, 16;\n" \
    " mov.u32  %r56, -1;\n" \
    " shfl.sync.bfly.b32 %f152, %f279, %r47, 31, %r56;\n" \
    " add.f32  %f155, %f279, %f152;\n" \
    " mov.u32  %r49, 8;\n" \
    " shfl.sync.bfly.b32 %f154, %f155, %r49, 31, %r56;\n" \
    " add.f32  %f157, %f155, %f154;\n" \
    " mov.u32  %r51, 4;\n" \
    " shfl.sync.bfly.b32 %f156, %f157, %r51, 31, %r56;\n" \
    " add.f32  %f159, %f157, %f156;\n" \
    " mov.u32  %r53, 2;\n" \
    " shfl.sync.bfly.b32 %f158, %f159, %r53, 31, %r56;\n" \
    " add.f32  %f161, %f159, %f158;\n" \
    " mov.u32  %r55, 1;\n" \
    " shfl.sync.bfly.b32 %f160, %f161, %r55, 31, %r56;\n" \
    " add.f32  %f281, %f161, %f160;\n" \
    " mov.u32 %r57, %tid.x;\n" \
    " and.b32   %r1, %r57, 31;\n" \
    " mov.u32 %r60, %tid.x;\n" \
    " mov.u32 %r63, %ntid.x;\n" \
    " add.s32  %r66, %r63, 31;\n" \
    " shr.u32  %r3, %r66, 5;\n" \
    " setp.eq.s32  %p13, %r3, 1;\n" \
    " @%p13 bra  $L__BB5_26;\n" \
    " setp.ne.s32  %p14, %r1, 0;\n" \
    " @%p14 bra  $L__BB5_23;\n" \
    " shr.u32  %r67, %r60, 3;\n" \
    " and.b32   %r68, %r67, 536870908;\n" \
    " mov.u32  %r69, _ZZ20alien_xf_norm_fwd_v4E2sh;\n" \
    " add.s32  %r70, %r69, %r68;\n" \
    " st.shared.f32  [%r70], %f281;\n" \
    "$L__BB5_23:\n" \
    " bar.sync 0;\n" \
    " setp.ge.u32  %p15, %r1, %r3;\n" \
    " mov.f32  %f280, 0f00000000;\n" \
    " @%p15 bra  $L__BB5_25;\n" \
    " shl.b32  %r71, %r1, 2;\n" \
    " mov.u32  %r72, _ZZ20alien_xf_norm_fwd_v4E2sh;\n" \
    " add.s32  %r73, %r72, %r71;\n" \
    " ld.shared.f32  %f280, [%r73];\n" \
    "$L__BB5_25:\n" \
    " mov.u32  %r74, 16;\n" \
    " mov.u32  %r83, -1;\n" \
    " shfl.sync.bfly.b32 %f163, %f280, %r74, 31, %r83;\n" \
    " add.f32  %f166, %f280, %f163;\n" \
    " mov.u32  %r76, 8;\n" \
    " shfl.sync.bfly.b32 %f165, %f166, %r76, 31, %r83;\n" \
    " add.f32  %f168, %f166, %f165;\n" \
    " mov.u32  %r78, 4;\n" \
    " shfl.sync.bfly.b32 %f167, %f168, %r78, 31, %r83;\n" \
    " add.f32  %f170, %f168, %f167;\n" \
    " mov.u32  %r80, 2;\n" \
    " shfl.sync.bfly.b32 %f169, %f170, %r80, 31, %r83;\n" \
    " add.f32  %f172, %f170, %f169;\n" \
    " mov.u32  %r82, 1;\n" \
    " shfl.sync.bfly.b32 %f171, %f172, %r82, 31, %r83;\n" \
    " add.f32  %f281, %f172, %f171;\n" \
    "$L__BB5_26:\n" \
    " cvt.rn.f32.s32  %f173, %r7;\n" \
    " div.rn.f32  %f65, %f281, %f173;\n" \
    " bar.sync 0;\n" \
    "$L__BB5_27:\n" \
    " cvt.u32.u64  %r84, %rd9;\n" \
    " setp.ge.s32  %p16, %r84, %r7;\n" \
    " mov.f32  %f283, 0f00000000;\n" \
    " @%p16 bra  $L__BB5_29;\n" \
    " sub.f32  %f175, %f266, %f65;\n" \
    " fma.rn.f32  %f176, %f175, %f175, 0f00000000;\n" \
    " sub.f32  %f177, %f265, %f65;\n" \
    " fma.rn.f32  %f178, %f177, %f177, %f176;\n" \
    " sub.f32  %f179, %f264, %f65;\n" \
    " fma.rn.f32  %f180, %f179, %f179, %f178;\n" \
    " sub.f32  %f181, %f263, %f65;\n" \
    " fma.rn.f32  %f283, %f181, %f181, %f180;\n" \
    "$L__BB5_29:\n" \
    " mov.u32  %r85, 16;\n" \
    " mov.u32  %r94, -1;\n" \
    " shfl.sync.bfly.b32 %f182, %f283, %r85, 31, %r94;\n" \
    " add.f32  %f185, %f283, %f182;\n" \
    " mov.u32  %r87, 8;\n" \
    " shfl.sync.bfly.b32 %f184, %f185, %r87, 31, %r94;\n" \
    " add.f32  %f187, %f185, %f184;\n" \
    " mov.u32  %r89, 4;\n" \
    " shfl.sync.bfly.b32 %f186, %f187, %r89, 31, %r94;\n" \
    " add.f32  %f189, %f187, %f186;\n" \
    " mov.u32  %r91, 2;\n" \
    " shfl.sync.bfly.b32 %f188, %f189, %r91, 31, %r94;\n" \
    " add.f32  %f191, %f189, %f188;\n" \
    " mov.u32  %r93, 1;\n" \
    " shfl.sync.bfly.b32 %f190, %f191, %r93, 31, %r94;\n" \
    " add.f32  %f285, %f191, %f190;\n" \
    " mov.u32 %r95, %tid.x;\n" \
    " and.b32   %r4, %r95, 31;\n" \
    " mov.u32 %r98, %tid.x;\n" \
    " mov.u32 %r101, %ntid.x;\n" \
    " add.s32  %r104, %r101, 31;\n" \
    " shr.u32  %r6, %r104, 5;\n" \
    " setp.eq.s32  %p17, %r6, 1;\n" \
    " @%p17 bra  $L__BB5_35;\n" \
    " setp.ne.s32  %p18, %r4, 0;\n" \
    " @%p18 bra  $L__BB5_32;\n" \
    " shr.u32  %r105, %r98, 3;\n" \
    " and.b32   %r106, %r105, 536870908;\n" \
    " mov.u32  %r107, _ZZ20alien_xf_norm_fwd_v4E2sh;\n" \
    " add.s32  %r108, %r107, %r106;\n" \
    " st.shared.f32  [%r108], %f285;\n" \
    "$L__BB5_32:\n" \
    " bar.sync 0;\n" \
    " setp.ge.u32  %p19, %r4, %r6;\n" \
    " mov.f32  %f284, 0f00000000;\n" \
    " @%p19 bra  $L__BB5_34;\n" \
    " shl.b32  %r109, %r4, 2;\n" \
    " mov.u32  %r110, _ZZ20alien_xf_norm_fwd_v4E2sh;\n" \
    " add.s32  %r111, %r110, %r109;\n" \
    " ld.shared.f32  %f284, [%r111];\n" \
    "$L__BB5_34:\n" \
    " mov.u32  %r112, 16;\n" \
    " mov.u32  %r121, -1;\n" \
    " shfl.sync.bfly.b32 %f193, %f284, %r112, 31, %r121;\n" \
    " add.f32  %f196, %f284, %f193;\n" \
    " mov.u32  %r114, 8;\n" \
    " shfl.sync.bfly.b32 %f195, %f196, %r114, 31, %r121;\n" \
    " add.f32  %f198, %f196, %f195;\n" \
    " mov.u32  %r116, 4;\n" \
    " shfl.sync.bfly.b32 %f197, %f198, %r116, 31, %r121;\n" \
    " add.f32  %f200, %f198, %f197;\n" \
    " mov.u32  %r118, 2;\n" \
    " shfl.sync.bfly.b32 %f199, %f200, %r118, 31, %r121;\n" \
    " add.f32  %f202, %f200, %f199;\n" \
    " mov.u32  %r120, 1;\n" \
    " shfl.sync.bfly.b32 %f201, %f202, %r120, 31, %r121;\n" \
    " add.f32  %f285, %f202, %f201;\n" \
    "$L__BB5_35:\n" \
    " cvt.rn.f32.s32  %f203, %r7;\n" \
    " div.rn.f32  %f204, %f285, %f203;\n" \
    " add.f32  %f205, %f204, %f114;\n" \
    " rsqrt.approx.f32  %f73, %f205;\n" \
    " setp.eq.s64  %p20, %rd16, 0;\n" \
    " @%p20 bra  $L__BB5_38;\n" \
    " mov.u32 %r122, %tid.x;\n" \
    " setp.ne.s32  %p21, %r122, 0;\n" \
    " @%p21 bra  $L__BB5_38;\n" \
    " cvta.to.global.u64  %rd36, %rd16;\n" \
    " shl.b64  %rd37, %rd8, 2;\n" \
    " add.s64  %rd38, %rd36, %rd37;\n" \
    " st.global.f32  [%rd38], %f73;\n" \
    "$L__BB5_38:\n" \
    " @%p16 bra  $L__BB5_55;\n" \
    " setp.eq.s64  %p23, %rd13, 0;\n" \
    " mov.f32  %f286, 0f3F800000;\n" \
    " mov.f32  %f287, %f286;\n" \
    " mov.f32  %f288, %f286;\n" \
    " mov.f32  %f289, %f286;\n" \
    " @%p23 bra  $L__BB5_43;\n" \
    " and.b32   %r126, %r8, 8;\n" \
    " setp.eq.s32  %p24, %r126, 0;\n" \
    " @%p24 bra  $L__BB5_42;\n" \
    " bra.uni  $L__BB5_41;\n" \
    "$L__BB5_42:\n" \
    " shl.b64  %rd41, %rd9, 2;\n" \
    " add.s64  %rd42, %rd3, %rd41;\n" \
    " ld.global.v4.f32  {%f289, %f288, %f287, %f286}, [%rd42];\n" \
    " bra.uni  $L__BB5_43;\n" \
    "$L__BB5_41:\n" \
    " shl.b64  %rd39, %rd9, 1;\n" \
    " add.s64  %rd40, %rd3, %rd39;\n" \
    " ld.global.v2.u32  {%r131, %r132}, [%rd40];\n" \
    " shl.b32  %r127, %r131, 16;\n" \
    " mov.b32 %f289, %r127;\n" \
    " and.b32   %r128, %r131, -65536;\n" \
    " mov.b32 %f288, %r128;\n" \
    " shl.b32  %r129, %r132, 16;\n" \
    " mov.b32 %f287, %r129;\n" \
    " and.b32   %r130, %r132, -65536;\n" \
    " mov.b32 %f286, %r130;\n" \
    "$L__BB5_43:\n" \
    " setp.eq.s64  %p25, %rd14, 0;\n" \
    " mov.f32  %f290, 0f00000000;\n" \
    " mov.f32  %f291, %f290;\n" \
    " mov.f32  %f292, %f290;\n" \
    " mov.f32  %f293, %f290;\n" \
    " @%p25 bra  $L__BB5_47;\n" \
    " and.b32   %r135, %r8, 16;\n" \
    " setp.eq.s32  %p26, %r135, 0;\n" \
    " @%p26 bra  $L__BB5_46;\n" \
    " bra.uni  $L__BB5_45;\n" \
    "$L__BB5_46:\n" \
    " shl.b64  %rd45, %rd9, 2;\n" \
    " add.s64  %rd46, %rd2, %rd45;\n" \
    " ld.global.v4.f32  {%f293, %f292, %f291, %f290}, [%rd46];\n" \
    " bra.uni  $L__BB5_47;\n" \
    "$L__BB5_45:\n" \
    " shl.b64  %rd43, %rd9, 1;\n" \
    " add.s64  %rd44, %rd2, %rd43;\n" \
    " ld.global.v2.u32  {%r140, %r141}, [%rd44];\n" \
    " shl.b32  %r136, %r140, 16;\n" \
    " mov.b32 %f293, %r136;\n" \
    " and.b32   %r137, %r140, -65536;\n" \
    " mov.b32 %f292, %r137;\n" \
    " shl.b32  %r138, %r141, 16;\n" \
    " mov.b32 %f291, %r138;\n" \
    " and.b32   %r139, %r141, -65536;\n" \
    " mov.b32 %f290, %r139;\n" \
    "$L__BB5_47:\n" \
    " sub.f32  %f230, %f266, %f65;\n" \
    " mul.f32  %f297, %f73, %f230;\n" \
    " @%p23 bra  $L__BB5_49;\n" \
    " mul.f32  %f231, %f297, %f289;\n" \
    " add.f32  %f232, %f231, %f293;\n" \
    " selp.f32  %f297, %f231, %f232, %p25;\n" \
    " sub.f32  %f233, %f265, %f65;\n" \
    " mul.f32  %f234, %f73, %f233;\n" \
    " mul.f32  %f235, %f234, %f288;\n" \
    " add.f32  %f236, %f235, %f292;\n" \
    " selp.f32  %f296, %f235, %f236, %p25;\n" \
    " sub.f32  %f237, %f264, %f65;\n" \
    " mul.f32  %f238, %f73, %f237;\n" \
    " mul.f32  %f239, %f238, %f287;\n" \
    " add.f32  %f240, %f239, %f291;\n" \
    " selp.f32  %f295, %f239, %f240, %p25;\n" \
    " sub.f32  %f241, %f263, %f65;\n" \
    " mul.f32  %f242, %f73, %f241;\n" \
    " mul.f32  %f243, %f242, %f286;\n" \
    " add.f32  %f244, %f243, %f290;\n" \
    " selp.f32  %f294, %f243, %f244, %p25;\n" \
    " bra.uni  $L__BB5_52;\n" \
    "$L__BB5_49:\n" \
    " @%p25 bra  $L__BB5_51;\n" \
    " add.f32  %f297, %f297, %f293;\n" \
    " sub.f32  %f245, %f265, %f65;\n" \
    " fma.rn.f32  %f296, %f73, %f245, %f292;\n" \
    " sub.f32  %f246, %f264, %f65;\n" \
    " fma.rn.f32  %f295, %f73, %f246, %f291;\n" \
    " sub.f32  %f247, %f263, %f65;\n" \
    " fma.rn.f32  %f294, %f73, %f247, %f290;\n" \
    " bra.uni  $L__BB5_52;\n" \
    "$L__BB5_51:\n" \
    " sub.f32  %f248, %f265, %f65;\n" \
    " mul.f32  %f296, %f73, %f248;\n" \
    " sub.f32  %f249, %f264, %f65;\n" \
    " mul.f32  %f295, %f73, %f249;\n" \
    " sub.f32  %f250, %f263, %f65;\n" \
    " mul.f32  %f294, %f73, %f250;\n" \
    "$L__BB5_52:\n" \
    " and.b32   %r144, %r8, 64;\n" \
    " setp.eq.s32  %p30, %r144, 0;\n" \
    " @%p30 bra  $L__BB5_54;\n" \
    " bra.uni  $L__BB5_53;\n" \
    "$L__BB5_54:\n" \
    " shl.b64  %rd49, %rd10, 2;\n" \
    " add.s64  %rd50, %rd1, %rd49;\n" \
    " st.global.v4.f32  [%rd50], {%f297, %f296, %f295, %f294};\n" \
    " bra.uni  $L__BB5_55;\n" \
    "$L__BB5_53:\n" \
    " cvt.rn.bf16.f32 %rs5, %f297;\n" \
    " cvt.rn.bf16.f32 %rs6, %f296;\n" \
    " cvt.rn.bf16.f32 %rs7, %f295;\n" \
    " cvt.rn.bf16.f32 %rs8, %f294;\n" \
    " shl.b64  %rd47, %rd10, 1;\n" \
    " add.s64  %rd48, %rd1, %rd47;\n" \
    " mov.b32  %r145, {%rs7, %rs8};\n" \
    " mov.b32  %r146, {%rs5, %rs6};\n" \
    " st.global.v2.u32  [%rd48], {%r146, %r145};\n" \
    "$L__BB5_55:\n" \
    " ret;\n" \
    "}\n"



/* Vectorized v8 training kernels (8 elements per thread, 4-element aligned views) for D up to 8192.
 * Generated with nvcc 12.8 -arch=sm_80 -ptx -O3; ptxas 12.8 and 13.0 report
 * 0 bytes stack and spill on sm_80 and sm_90. */
#define XF_V8_PTX \
    ".visible .entry alien_xf_norm_fwd_v8(\n" \
    "  .param .u64 alien_xf_norm_fwd_v8_param_0,\n" \
    "  .param .u64 alien_xf_norm_fwd_v8_param_1,\n" \
    "  .param .u64 alien_xf_norm_fwd_v8_param_2,\n" \
    "  .param .u64 alien_xf_norm_fwd_v8_param_3,\n" \
    "  .param .u64 alien_xf_norm_fwd_v8_param_4,\n" \
    "  .param .u64 alien_xf_norm_fwd_v8_param_5,\n" \
    "  .param .u64 alien_xf_norm_fwd_v8_param_6,\n" \
    "  .param .u64 alien_xf_norm_fwd_v8_param_7,\n" \
    "  .param .u32 alien_xf_norm_fwd_v8_param_8,\n" \
    "  .param .u32 alien_xf_norm_fwd_v8_param_9,\n" \
    "  .param .f32 alien_xf_norm_fwd_v8_param_10,\n" \
    "  .param .u32 alien_xf_norm_fwd_v8_param_11,\n" \
    "  .param .u32 alien_xf_norm_fwd_v8_param_12\n" \
    ")\n" \
    "{\n" \
    "  .reg .pred   %p<33>;\n" \
    "  .reg .b16   %rs<17>;\n" \
    "  .reg .f32   %f<539>;\n" \
    "  .reg .b32   %r<191>;\n" \
    "  .reg .b64   %rd<51>;\n" \
    "  // demoted variable\n" \
    "  .shared .align 4 .b8 _ZZ20alien_xf_norm_fwd_v8E2sh[128];\n" \
    "\n" \
    "  ld.param.u64   %rd18, [alien_xf_norm_fwd_v8_param_0];\n" \
    "  ld.param.u64   %rd19, [alien_xf_norm_fwd_v8_param_1];\n" \
    "  ld.param.u64   %rd20, [alien_xf_norm_fwd_v8_param_2];\n" \
    "  ld.param.u64   %rd21, [alien_xf_norm_fwd_v8_param_3];\n" \
    "  ld.param.u64   %rd22, [alien_xf_norm_fwd_v8_param_4];\n" \
    "  ld.param.u64   %rd23, [alien_xf_norm_fwd_v8_param_5];\n" \
    "  ld.param.u64   %rd24, [alien_xf_norm_fwd_v8_param_6];\n" \
    "  ld.param.u64   %rd25, [alien_xf_norm_fwd_v8_param_7];\n" \
    "  ld.param.u32   %r12, [alien_xf_norm_fwd_v8_param_9];\n" \
    "  ld.param.f32   %f217, [alien_xf_norm_fwd_v8_param_10];\n" \
    "  ld.param.u32   %r13, [alien_xf_norm_fwd_v8_param_11];\n" \
    "  ld.param.u32   %r14, [alien_xf_norm_fwd_v8_param_12];\n" \
    "  // begin inline asm\n" \
    "  mov.u32 %r15, %ctaid.x;\n" \
    "  // end inline asm\n" \
    "  // begin inline asm\n" \
    "  mov.u32 %r18, %tid.x;\n" \
    "  // end inline asm\n" \
    "  shl.b32   %r21, %r18, 3;\n" \
    "  setp.ge.s32   %p1, %r21, %r12;\n" \
    "  cvt.s64.s32   %rd1, %r15;\n" \
    "  mul.wide.s32   %rd26, %r15, %r12;\n" \
    "  cvt.s64.s32   %rd2, %r21;\n" \
    "  add.s64   %rd3, %rd26, %rd2;\n" \
    "  mov.f32   %f119, 0f00000000;\n" \
    "  mov.f32   %f470, %f119;\n" \
    "  mov.f32   %f471, %f119;\n" \
    "  mov.f32   %f472, %f119;\n" \
    "  mov.f32   %f473, %f119;\n" \
    "  mov.f32   %f474, %f119;\n" \
    "  mov.f32   %f475, %f119;\n" \
    "  mov.f32   %f476, %f119;\n" \
    "  mov.f32   %f477, %f119;\n" \
    "  mov.f32   %f502, %f119;\n" \
    "  @%p1 bra   $L__BB0_31;\n" \
    "\n" \
    "  cvta.to.global.u64   %rd27, %rd18;\n" \
    "  and.b32    %r1, %r13, 1;\n" \
    "  setp.eq.s32   %p2, %r1, 0;\n" \
    "  shl.b64   %rd28, %rd3, 1;\n" \
    "  add.s64   %rd4, %rd27, %rd28;\n" \
    "  shl.b64   %rd29, %rd3, 2;\n" \
    "  add.s64   %rd5, %rd27, %rd29;\n" \
    "  @%p2 bra   $L__BB0_3;\n" \
    "  bra.uni   $L__BB0_2;\n" \
    "\n" \
    "$L__BB0_3:\n" \
    "  ld.global.v4.f32   {%f473, %f472, %f471, %f470}, [%rd5];\n" \
    "  bra.uni   $L__BB0_4;\n" \
    "\n" \
    "$L__BB0_2:\n" \
    "  ld.global.v2.u32   {%r26, %r27}, [%rd4];\n" \
    "  shl.b32   %r22, %r26, 16;\n" \
    "  // begin inline asm\n" \
    "  mov.b32 %f473, %r22;\n" \
    "  // end inline asm\n" \
    "  and.b32    %r23, %r26, -65536;\n" \
    "  // begin inline asm\n" \
    "  mov.b32 %f472, %r23;\n" \
    "  // end inline asm\n" \
    "  shl.b32   %r24, %r27, 16;\n" \
    "  // begin inline asm\n" \
    "  mov.b32 %f471, %r24;\n" \
    "  // end inline asm\n" \
    "  and.b32    %r25, %r27, -65536;\n" \
    "  // begin inline asm\n" \
    "  mov.b32 %f470, %r25;\n" \
    "  // end inline asm\n" \
    "\n" \
    "$L__BB0_4:\n" \
    "  @%p2 bra   $L__BB0_6;\n" \
    "  bra.uni   $L__BB0_5;\n" \
    "\n" \
    "$L__BB0_6:\n" \
    "  ld.global.v4.f32   {%f477, %f476, %f475, %f474}, [%rd5+16];\n" \
    "  bra.uni   $L__BB0_7;\n" \
    "\n" \
    "$L__BB0_5:\n" \
    "  ld.global.v2.u32   {%r34, %r35}, [%rd4+8];\n" \
    "  shl.b32   %r30, %r34, 16;\n" \
    "  // begin inline asm\n" \
    "  mov.b32 %f477, %r30;\n" \
    "  // end inline asm\n" \
    "  and.b32    %r31, %r34, -65536;\n" \
    "  // begin inline asm\n" \
    "  mov.b32 %f476, %r31;\n" \
    "  // end inline asm\n" \
    "  shl.b32   %r32, %r35, 16;\n" \
    "  // begin inline asm\n" \
    "  mov.b32 %f475, %r32;\n" \
    "  // end inline asm\n" \
    "  and.b32    %r33, %r35, -65536;\n" \
    "  // begin inline asm\n" \
    "  mov.b32 %f474, %r33;\n" \
    "  // end inline asm\n" \
    "\n" \
    "$L__BB0_7:\n" \
    "  setp.eq.s64   %p4, %rd19, 0;\n" \
    "  @%p4 bra   $L__BB0_15;\n" \
    "\n" \
    "  cvta.to.global.u64   %rd30, %rd19;\n" \
    "  and.b32    %r2, %r13, 2;\n" \
    "  setp.eq.s32   %p5, %r2, 0;\n" \
    "  add.s64   %rd6, %rd30, %rd28;\n" \
    "  add.s64   %rd7, %rd30, %rd29;\n" \
    "  @%p5 bra   $L__BB0_10;\n" \
    "  bra.uni   $L__BB0_9;\n" \
    "\n" \
    "$L__BB0_10:\n" \
    "  ld.global.v4.f32   {%f465, %f464, %f463, %f462}, [%rd7];\n" \
    "  bra.uni   $L__BB0_11;\n" \
    "\n" \
    "$L__BB0_9:\n" \
    "  ld.global.v2.u32   {%r42, %r43}, [%rd6];\n" \
    "  shl.b32   %r38, %r42, 16;\n" \
    "  // begin inline asm\n" \
    "  mov.b32 %f465, %r38;\n" \
    "  // end inline asm\n" \
    "  and.b32    %r39, %r42, -65536;\n" \
    "  // begin inline asm\n" \
    "  mov.b32 %f464, %r39;\n" \
    "  // end inline asm\n" \
    "  shl.b32   %r40, %r43, 16;\n" \
    "  // begin inline asm\n" \
    "  mov.b32 %f463, %r40;\n" \
    "  // end inline asm\n" \
    "  and.b32    %r41, %r43, -65536;\n" \
    "  // begin inline asm\n" \
    "  mov.b32 %f462, %r41;\n" \
    "  // end inline asm\n" \
    "\n" \
    "$L__BB0_11:\n" \
    "  add.f32   %f473, %f465, %f473;\n" \
    "  add.f32   %f472, %f464, %f472;\n" \
    "  add.f32   %f471, %f463, %f471;\n" \
    "  add.f32   %f470, %f462, %f470;\n" \
    "  @%p5 bra   $L__BB0_13;\n" \
    "  bra.uni   $L__BB0_12;\n" \
    "\n" \
    "$L__BB0_13:\n" \
    "  ld.global.v4.f32   {%f469, %f468, %f467, %f466}, [%rd7+16];\n" \
    "  bra.uni   $L__BB0_14;\n" \
    "\n" \
    "$L__BB0_12:\n" \
    "  ld.global.v2.u32   {%r50, %r51}, [%rd6+8];\n" \
    "  shl.b32   %r46, %r50, 16;\n" \
    "  // begin inline asm\n" \
    "  mov.b32 %f469, %r46;\n" \
    "  // end inline asm\n" \
    "  and.b32    %r47, %r50, -65536;\n" \
    "  // begin inline asm\n" \
    "  mov.b32 %f468, %r47;\n" \
    "  // end inline asm\n" \
    "  shl.b32   %r48, %r51, 16;\n" \
    "  // begin inline asm\n" \
    "  mov.b32 %f467, %r48;\n" \
    "  // end inline asm\n" \
    "  and.b32    %r49, %r51, -65536;\n" \
    "  // begin inline asm\n" \
    "  mov.b32 %f466, %r49;\n" \
    "  // end inline asm\n" \
    "\n" \
    "$L__BB0_14:\n" \
    "  add.f32   %f477, %f469, %f477;\n" \
    "  add.f32   %f476, %f468, %f476;\n" \
    "  add.f32   %f475, %f467, %f475;\n" \
    "  add.f32   %f474, %f466, %f474;\n" \
    "\n" \
    "$L__BB0_15:\n" \
    "  setp.eq.s64   %p7, %rd20, 0;\n" \
    "  @%p7 bra   $L__BB0_23;\n" \
    "\n" \
    "  cvta.to.global.u64   %rd33, %rd20;\n" \
    "  and.b32    %r3, %r13, 4;\n" \
    "  setp.eq.s32   %p8, %r3, 0;\n" \
    "  shl.b64   %rd34, %rd2, 1;\n" \
    "  add.s64   %rd8, %rd33, %rd34;\n" \
    "  shl.b64   %rd35, %rd2, 2;\n" \
    "  add.s64   %rd9, %rd33, %rd35;\n" \
    "  @%p8 bra   $L__BB0_18;\n" \
    "  bra.uni   $L__BB0_17;\n" \
    "\n" \
    "$L__BB0_18:\n" \
    "  ld.global.v4.f32   {%f481, %f480, %f479, %f478}, [%rd9];\n" \
    "  bra.uni   $L__BB0_19;\n" \
    "\n" \
    "$L__BB0_17:\n" \
    "  ld.global.v2.u32   {%r58, %r59}, [%rd8];\n" \
    "  shl.b32   %r54, %r58, 16;\n" \
    "  // begin inline asm\n" \
    "  mov.b32 %f481, %r54;\n" \
    "  // end inline asm\n" \
    "  and.b32    %r55, %r58, -65536;\n" \
    "  // begin inline asm\n" \
    "  mov.b32 %f480, %r55;\n" \
    "  // end inline asm\n" \
    "  shl.b32   %r56, %r59, 16;\n" \
    "  // begin inline asm\n" \
    "  mov.b32 %f479, %r56;\n" \
    "  // end inline asm\n" \
    "  and.b32    %r57, %r59, -65536;\n" \
    "  // begin inline asm\n" \
    "  mov.b32 %f478, %r57;\n" \
    "  // end inline asm\n" \
    "\n" \
    "$L__BB0_19:\n" \
    "  add.f32   %f473, %f481, %f473;\n" \
    "  add.f32   %f472, %f480, %f472;\n" \
    "  add.f32   %f471, %f479, %f471;\n" \
    "  add.f32   %f470, %f478, %f470;\n" \
    "  @%p8 bra   $L__BB0_21;\n" \
    "  bra.uni   $L__BB0_20;\n" \
    "\n" \
    "$L__BB0_21:\n" \
    "  ld.global.v4.f32   {%f485, %f484, %f483, %f482}, [%rd9+16];\n" \
    "  bra.uni   $L__BB0_22;\n" \
    "\n" \
    "$L__BB0_20:\n" \
    "  ld.global.v2.u32   {%r66, %r67}, [%rd8+8];\n" \
    "  shl.b32   %r62, %r66, 16;\n" \
    "  // begin inline asm\n" \
    "  mov.b32 %f485, %r62;\n" \
    "  // end inline asm\n" \
    "  and.b32    %r63, %r66, -65536;\n" \
    "  // begin inline asm\n" \
    "  mov.b32 %f484, %r63;\n" \
    "  // end inline asm\n" \
    "  shl.b32   %r64, %r67, 16;\n" \
    "  // begin inline asm\n" \
    "  mov.b32 %f483, %r64;\n" \
    "  // end inline asm\n" \
    "  and.b32    %r65, %r67, -65536;\n" \
    "  // begin inline asm\n" \
    "  mov.b32 %f482, %r65;\n" \
    "  // end inline asm\n" \
    "\n" \
    "$L__BB0_22:\n" \
    "  add.f32   %f477, %f485, %f477;\n" \
    "  add.f32   %f476, %f484, %f476;\n" \
    "  add.f32   %f475, %f483, %f475;\n" \
    "  add.f32   %f474, %f482, %f474;\n" \
    "\n" \
    "$L__BB0_23:\n" \
    "  setp.eq.s64   %p10, %rd23, 0;\n" \
    "  @%p10 bra   $L__BB0_30;\n" \
    "\n" \
    "  cvta.to.global.u64   %rd36, %rd23;\n" \
    "  and.b32    %r4, %r13, 32;\n" \
    "  setp.eq.s32   %p11, %r4, 0;\n" \
    "  add.s64   %rd10, %rd36, %rd28;\n" \
    "  add.s64   %rd11, %rd36, %rd29;\n" \
    "  @%p11 bra   $L__BB0_26;\n" \
    "  bra.uni   $L__BB0_25;\n" \
    "\n" \
    "$L__BB0_26:\n" \
    "  st.global.v4.f32   [%rd11], {%f473, %f472, %f471, %f470};\n" \
    "  bra.uni   $L__BB0_27;\n" \
    "\n" \
    "$L__BB0_25:\n" \
    "  // begin inline asm\n" \
    "  cvt.rn.bf16.f32 %rs1, %f473;\n" \
    "  // end inline asm\n" \
    "  // begin inline asm\n" \
    "  cvt.rn.bf16.f32 %rs2, %f472;\n" \
    "  // end inline asm\n" \
    "  // begin inline asm\n" \
    "  cvt.rn.bf16.f32 %rs3, %f471;\n" \
    "  // end inline asm\n" \
    "  // begin inline asm\n" \
    "  cvt.rn.bf16.f32 %rs4, %f470;\n" \
    "  // end inline asm\n" \
    "  mov.b32   %r70, {%rs3, %rs4};\n" \
    "  mov.b32   %r71, {%rs1, %rs2};\n" \
    "  st.global.v2.u32   [%rd10], {%r71, %r70};\n" \
    "\n" \
    "$L__BB0_27:\n" \
    "  @%p11 bra   $L__BB0_29;\n" \
    "  bra.uni   $L__BB0_28;\n" \
    "\n" \
    "$L__BB0_29:\n" \
    "  st.global.v4.f32   [%rd11+16], {%f477, %f476, %f475, %f474};\n" \
    "  bra.uni   $L__BB0_30;\n" \
    "\n" \
    "$L__BB0_28:\n" \
    "  // begin inline asm\n" \
    "  cvt.rn.bf16.f32 %rs5, %f477;\n" \
    "  // end inline asm\n" \
    "  // begin inline asm\n" \
    "  cvt.rn.bf16.f32 %rs6, %f476;\n" \
    "  // end inline asm\n" \
    "  // begin inline asm\n" \
    "  cvt.rn.bf16.f32 %rs7, %f475;\n" \
    "  // end inline asm\n" \
    "  // begin inline asm\n" \
    "  cvt.rn.bf16.f32 %rs8, %f474;\n" \
    "  // end inline asm\n" \
    "  mov.b32   %r72, {%rs7, %rs8};\n" \
    "  mov.b32   %r73, {%rs5, %rs6};\n" \
    "  st.global.v2.u32   [%rd10+8], {%r73, %r72};\n" \
    "\n" \
    "$L__BB0_30:\n" \
    "  add.f32   %f283, %f473, %f477;\n" \
    "  add.f32   %f284, %f283, 0f00000000;\n" \
    "  add.f32   %f285, %f472, %f476;\n" \
    "  add.f32   %f286, %f284, %f285;\n" \
    "  add.f32   %f287, %f471, %f475;\n" \
    "  add.f32   %f288, %f286, %f287;\n" \
    "  add.f32   %f289, %f470, %f474;\n" \
    "  add.f32   %f502, %f288, %f289;\n" \
    "\n" \
    "$L__BB0_31:\n" \
    "  setp.eq.s32   %p13, %r14, 0;\n" \
    "  @%p13 bra   $L__BB0_37;\n" \
    "\n" \
    "  // begin inline asm\n" \
    "  mov.u32 %r74, %tid.x;\n" \
    "  // end inline asm\n" \
    "  // begin inline asm\n" \
    "  mov.u32 %r77, %tid.x;\n" \
    "  // end inline asm\n" \
    "  mov.u32   %r80, 16;\n" \
    "  mov.u32   %r89, -1;\n" \
    "  // begin inline asm\n" \
    "  shfl.sync.bfly.b32 %f291, %f502, %r80, 31, %r89;\n" \
    "  // end inline asm\n" \
    "  add.f32   %f294, %f502, %f291;\n" \
    "  mov.u32   %r82, 8;\n" \
    "  // begin inline asm\n" \
    "  shfl.sync.bfly.b32 %f293, %f294, %r82, 31, %r89;\n" \
    "  // end inline asm\n" \
    "  add.f32   %f296, %f294, %f293;\n" \
    "  mov.u32   %r84, 4;\n" \
    "  // begin inline asm\n" \
    "  shfl.sync.bfly.b32 %f295, %f296, %r84, 31, %r89;\n" \
    "  // end inline asm\n" \
    "  add.f32   %f298, %f296, %f295;\n" \
    "  mov.u32   %r86, 2;\n" \
    "  // begin inline asm\n" \
    "  shfl.sync.bfly.b32 %f297, %f298, %r86, 31, %r89;\n" \
    "  // end inline asm\n" \
    "  add.f32   %f300, %f298, %f297;\n" \
    "  mov.u32   %r88, 1;\n" \
    "  // begin inline asm\n" \
    "  shfl.sync.bfly.b32 %f299, %f300, %r88, 31, %r89;\n" \
    "  // end inline asm\n" \
    "  add.f32   %f115, %f300, %f299;\n" \
    "  and.b32    %r6, %r74, 31;\n" \
    "  setp.ne.s32   %p14, %r6, 0;\n" \
    "  @%p14 bra   $L__BB0_34;\n" \
    "\n" \
    "  shr.u32   %r90, %r77, 3;\n" \
    "  and.b32    %r91, %r90, 536870908;\n" \
    "  mov.u32   %r92, _ZZ20alien_xf_norm_fwd_v8E2sh;\n" \
    "  add.s32   %r93, %r92, %r91;\n" \
    "  st.shared.f32   [%r93], %f115;\n" \
    "\n" \
    "$L__BB0_34:\n" \
    "  // begin inline asm\n" \
    "  bar.sync 0;\n" \
    "  // end inline asm\n" \
    "  // begin inline asm\n" \
    "  mov.u32 %r94, %ntid.x;\n" \
    "  // end inline asm\n" \
    "  add.s32   %r97, %r94, 31;\n" \
    "  shr.u32   %r98, %r97, 5;\n" \
    "  setp.ge.u32   %p15, %r6, %r98;\n" \
    "  mov.f32   %f503, 0f00000000;\n" \
    "  @%p15 bra   $L__BB0_36;\n" \
    "\n" \
    "  shl.b32   %r99, %r6, 2;\n" \
    "  mov.u32   %r100, _ZZ20alien_xf_norm_fwd_v8E2sh;\n" \
    "  add.s32   %r101, %r100, %r99;\n" \
    "  ld.shared.f32   %f503, [%r101];\n" \
    "\n" \
    "$L__BB0_36:\n" \
    "  mov.u32   %r102, 16;\n" \
    "  mov.u32   %r111, -1;\n" \
    "  // begin inline asm\n" \
    "  shfl.sync.bfly.b32 %f302, %f503, %r102, 31, %r111;\n" \
    "  // end inline asm\n" \
    "  add.f32   %f305, %f503, %f302;\n" \
    "  mov.u32   %r104, 8;\n" \
    "  // begin inline asm\n" \
    "  shfl.sync.bfly.b32 %f304, %f305, %r104, 31, %r111;\n" \
    "  // end inline asm\n" \
    "  add.f32   %f307, %f305, %f304;\n" \
    "  mov.u32   %r106, 4;\n" \
    "  // begin inline asm\n" \
    "  shfl.sync.bfly.b32 %f306, %f307, %r106, 31, %r111;\n" \
    "  // end inline asm\n" \
    "  add.f32   %f309, %f307, %f306;\n" \
    "  mov.u32   %r108, 2;\n" \
    "  // begin inline asm\n" \
    "  shfl.sync.bfly.b32 %f308, %f309, %r108, 31, %r111;\n" \
    "  // end inline asm\n" \
    "  add.f32   %f311, %f309, %f308;\n" \
    "  mov.u32   %r110, 1;\n" \
    "  // begin inline asm\n" \
    "  shfl.sync.bfly.b32 %f310, %f311, %r110, 31, %r111;\n" \
    "  // end inline asm\n" \
    "  add.f32   %f312, %f311, %f310;\n" \
    "  cvt.rn.f32.s32   %f313, %r12;\n" \
    "  div.rn.f32   %f119, %f312, %f313;\n" \
    "  // begin inline asm\n" \
    "  bar.sync 0;\n" \
    "  // end inline asm\n" \
    "\n" \
    "$L__BB0_37:\n" \
    "  cvt.u32.u64   %r112, %rd2;\n" \
    "  setp.ge.s32   %p16, %r112, %r12;\n" \
    "  mov.f32   %f505, 0f00000000;\n" \
    "  @%p16 bra   $L__BB0_39;\n" \
    "\n" \
    "  sub.f32   %f315, %f473, %f119;\n" \
    "  sub.f32   %f316, %f477, %f119;\n" \
    "  mul.f32   %f317, %f316, %f316;\n" \
    "  fma.rn.f32   %f318, %f315, %f315, %f317;\n" \
    "  add.f32   %f319, %f318, 0f00000000;\n" \
    "  sub.f32   %f320, %f472, %f119;\n" \
    "  sub.f32   %f321, %f476, %f119;\n" \
    "  mul.f32   %f322, %f321, %f321;\n" \
    "  fma.rn.f32   %f323, %f320, %f320, %f322;\n" \
    "  add.f32   %f324, %f319, %f323;\n" \
    "  sub.f32   %f325, %f471, %f119;\n" \
    "  sub.f32   %f326, %f475, %f119;\n" \
    "  mul.f32   %f327, %f326, %f326;\n" \
    "  fma.rn.f32   %f328, %f325, %f325, %f327;\n" \
    "  add.f32   %f329, %f324, %f328;\n" \
    "  sub.f32   %f330, %f470, %f119;\n" \
    "  sub.f32   %f331, %f474, %f119;\n" \
    "  mul.f32   %f332, %f331, %f331;\n" \
    "  fma.rn.f32   %f333, %f330, %f330, %f332;\n" \
    "  add.f32   %f505, %f329, %f333;\n" \
    "\n" \
    "$L__BB0_39:\n" \
    "  // begin inline asm\n" \
    "  mov.u32 %r113, %tid.x;\n" \
    "  // end inline asm\n" \
    "  // begin inline asm\n" \
    "  mov.u32 %r116, %tid.x;\n" \
    "  // end inline asm\n" \
    "  mov.u32   %r119, 16;\n" \
    "  mov.u32   %r128, -1;\n" \
    "  // begin inline asm\n" \
    "  shfl.sync.bfly.b32 %f334, %f505, %r119, 31, %r128;\n" \
    "  // end inline asm\n" \
    "  add.f32   %f337, %f505, %f334;\n" \
    "  mov.u32   %r121, 8;\n" \
    "  // begin inline asm\n" \
    "  shfl.sync.bfly.b32 %f336, %f337, %r121, 31, %r128;\n" \
    "  // end inline asm\n" \
    "  add.f32   %f339, %f337, %f336;\n" \
    "  mov.u32   %r123, 4;\n" \
    "  // begin inline asm\n" \
    "  shfl.sync.bfly.b32 %f338, %f339, %r123, 31, %r128;\n" \
    "  // end inline asm\n" \
    "  add.f32   %f341, %f339, %f338;\n" \
    "  mov.u32   %r125, 2;\n" \
    "  // begin inline asm\n" \
    "  shfl.sync.bfly.b32 %f340, %f341, %r125, 31, %r128;\n" \
    "  // end inline asm\n" \
    "  add.f32   %f343, %f341, %f340;\n" \
    "  mov.u32   %r127, 1;\n" \
    "  // begin inline asm\n" \
    "  shfl.sync.bfly.b32 %f342, %f343, %r127, 31, %r128;\n" \
    "  // end inline asm\n" \
    "  and.b32    %r8, %r113, 31;\n" \
    "  setp.ne.s32   %p17, %r8, 0;\n" \
    "  @%p17 bra   $L__BB0_41;\n" \
    "\n" \
    "  shr.u32   %r129, %r116, 3;\n" \
    "  and.b32    %r130, %r129, 536870908;\n" \
    "  mov.u32   %r131, _ZZ20alien_xf_norm_fwd_v8E2sh;\n" \
    "  add.s32   %r132, %r131, %r130;\n" \
    "  add.f32   %f344, %f343, %f342;\n" \
    "  st.shared.f32   [%r132], %f344;\n" \
    "\n" \
    "$L__BB0_41:\n" \
    "  // begin inline asm\n" \
    "  bar.sync 0;\n" \
    "  // end inline asm\n" \
    "  // begin inline asm\n" \
    "  mov.u32 %r133, %ntid.x;\n" \
    "  // end inline asm\n" \
    "  add.s32   %r136, %r133, 31;\n" \
    "  shr.u32   %r137, %r136, 5;\n" \
    "  setp.ge.u32   %p18, %r8, %r137;\n" \
    "  mov.f32   %f506, 0f00000000;\n" \
    "  @%p18 bra   $L__BB0_43;\n" \
    "\n" \
    "  shl.b32   %r138, %r8, 2;\n" \
    "  mov.u32   %r139, _ZZ20alien_xf_norm_fwd_v8E2sh;\n" \
    "  add.s32   %r140, %r139, %r138;\n" \
    "  ld.shared.f32   %f506, [%r140];\n" \
    "\n" \
    "$L__BB0_43:\n" \
    "  mov.u32   %r141, 16;\n" \
    "  mov.u32   %r150, -1;\n" \
    "  // begin inline asm\n" \
    "  shfl.sync.bfly.b32 %f346, %f506, %r141, 31, %r150;\n" \
    "  // end inline asm\n" \
    "  add.f32   %f349, %f506, %f346;\n" \
    "  mov.u32   %r143, 8;\n" \
    "  // begin inline asm\n" \
    "  shfl.sync.bfly.b32 %f348, %f349, %r143, 31, %r150;\n" \
    "  // end inline asm\n" \
    "  add.f32   %f351, %f349, %f348;\n" \
    "  mov.u32   %r145, 4;\n" \
    "  // begin inline asm\n" \
    "  shfl.sync.bfly.b32 %f350, %f351, %r145, 31, %r150;\n" \
    "  // end inline asm\n" \
    "  add.f32   %f353, %f351, %f350;\n" \
    "  mov.u32   %r147, 2;\n" \
    "  // begin inline asm\n" \
    "  shfl.sync.bfly.b32 %f352, %f353, %r147, 31, %r150;\n" \
    "  // end inline asm\n" \
    "  add.f32   %f355, %f353, %f352;\n" \
    "  mov.u32   %r149, 1;\n" \
    "  // begin inline asm\n" \
    "  shfl.sync.bfly.b32 %f354, %f355, %r149, 31, %r150;\n" \
    "  // end inline asm\n" \
    "  add.f32   %f356, %f355, %f354;\n" \
    "  cvt.rn.f32.s32   %f357, %r12;\n" \
    "  div.rn.f32   %f358, %f356, %f357;\n" \
    "  add.f32   %f359, %f358, %f217;\n" \
    "  rsqrt.approx.f32   %f126, %f359;\n" \
    "  setp.eq.s64   %p19, %rd25, 0;\n" \
    "  @%p19 bra   $L__BB0_46;\n" \
    "\n" \
    "  // begin inline asm\n" \
    "  mov.u32 %r151, %tid.x;\n" \
    "  // end inline asm\n" \
    "  setp.ne.s32   %p20, %r151, 0;\n" \
    "  @%p20 bra   $L__BB0_46;\n" \
    "\n" \
    "  cvta.to.global.u64   %rd39, %rd25;\n" \
    "  shl.b64   %rd40, %rd1, 2;\n" \
    "  add.s64   %rd41, %rd39, %rd40;\n" \
    "  st.global.f32   [%rd41], %f126;\n" \
    "\n" \
    "$L__BB0_46:\n" \
    "  @%p16 bra   $L__BB0_73;\n" \
    "\n" \
    "  setp.eq.s64   %p22, %rd21, 0;\n" \
    "  mov.f32   %f511, 0f3F800000;\n" \
    "  mov.f32   %f512, %f511;\n" \
    "  mov.f32   %f513, %f511;\n" \
    "  mov.f32   %f514, %f511;\n" \
    "  mov.f32   %f515, %f511;\n" \
    "  mov.f32   %f516, %f511;\n" \
    "  mov.f32   %f517, %f511;\n" \
    "  mov.f32   %f518, %f511;\n" \
    "  @%p22 bra   $L__BB0_54;\n" \
    "\n" \
    "  cvta.to.global.u64   %rd42, %rd21;\n" \
    "  and.b32    %r9, %r13, 8;\n" \
    "  setp.eq.s32   %p23, %r9, 0;\n" \
    "  shl.b64   %rd43, %rd2, 1;\n" \
    "  add.s64   %rd12, %rd42, %rd43;\n" \
    "  shl.b64   %rd44, %rd2, 2;\n" \
    "  add.s64   %rd13, %rd42, %rd44;\n" \
    "  @%p23 bra   $L__BB0_50;\n" \
    "  bra.uni   $L__BB0_49;\n" \
    "\n" \
    "$L__BB0_50:\n" \
    "  ld.global.v4.f32   {%f514, %f513, %f512, %f511}, [%rd13];\n" \
    "  bra.uni   $L__BB0_51;\n" \
    "\n" \
    "$L__BB0_49:\n" \
    "  ld.global.v2.u32   {%r159, %r160}, [%rd12];\n" \
    "  shl.b32   %r155, %r159, 16;\n" \
    "  // begin inline asm\n" \
    "  mov.b32 %f514, %r155;\n" \
    "  // end inline asm\n" \
    "  and.b32    %r156, %r159, -65536;\n" \
    "  // begin inline asm\n" \
    "  mov.b32 %f513, %r156;\n" \
    "  // end inline asm\n" \
    "  shl.b32   %r157, %r160, 16;\n" \
    "  // begin inline asm\n" \
    "  mov.b32 %f512, %r157;\n" \
    "  // end inline asm\n" \
    "  and.b32    %r158, %r160, -65536;\n" \
    "  // begin inline asm\n" \
    "  mov.b32 %f511, %r158;\n" \
    "  // end inline asm\n" \
    "\n" \
    "$L__BB0_51:\n" \
    "  @%p23 bra   $L__BB0_53;\n" \
    "  bra.uni   $L__BB0_52;\n" \
    "\n" \
    "$L__BB0_53:\n" \
    "  ld.global.v4.f32   {%f518, %f517, %f516, %f515}, [%rd13+16];\n" \
    "  bra.uni   $L__BB0_54;\n" \
    "\n" \
    "$L__BB0_52:\n" \
    "  ld.global.v2.u32   {%r167, %r168}, [%rd12+8];\n" \
    "  shl.b32   %r163, %r167, 16;\n" \
    "  // begin inline asm\n" \
    "  mov.b32 %f518, %r163;\n" \
    "  // end inline asm\n" \
    "  and.b32    %r164, %r167, -65536;\n" \
    "  // begin inline asm\n" \
    "  mov.b32 %f517, %r164;\n" \
    "  // end inline asm\n" \
    "  shl.b32   %r165, %r168, 16;\n" \
    "  // begin inline asm\n" \
    "  mov.b32 %f516, %r165;\n" \
    "  // end inline asm\n" \
    "  and.b32    %r166, %r168, -65536;\n" \
    "  // begin inline asm\n" \
    "  mov.b32 %f515, %r166;\n" \
    "  // end inline asm\n" \
    "\n" \
    "$L__BB0_54:\n" \
    "  setp.eq.s64   %p25, %rd22, 0;\n" \
    "  mov.f32   %f523, 0f00000000;\n" \
    "  mov.f32   %f524, %f523;\n" \
    "  mov.f32   %f525, %f523;\n" \
    "  mov.f32   %f526, %f523;\n" \
    "  mov.f32   %f527, %f523;\n" \
    "  mov.f32   %f528, %f523;\n" \
    "  mov.f32   %f529, %f523;\n" \
    "  mov.f32   %f530, %f523;\n" \
    "  @%p25 bra   $L__BB0_61;\n" \
    "\n" \
    "  cvta.to.global.u64   %rd45, %rd22;\n" \
    "  and.b32    %r10, %r13, 16;\n" \
    "  setp.eq.s32   %p26, %r10, 0;\n" \
    "  shl.b64   %rd46, %rd2, 1;\n" \
    "  add.s64   %rd14, %rd45, %rd46;\n" \
    "  shl.b64   %rd47, %rd2, 2;\n" \
    "  add.s64   %rd15, %rd45, %rd47;\n" \
    "  @%p26 bra   $L__BB0_57;\n" \
    "  bra.uni   $L__BB0_56;\n" \
    "\n" \
    "$L__BB0_57:\n" \
    "  ld.global.v4.f32   {%f526, %f525, %f524, %f523}, [%rd15];\n" \
    "  bra.uni   $L__BB0_58;\n" \
    "\n" \
    "$L__BB0_56:\n" \
    "  ld.global.v2.u32   {%r175, %r176}, [%rd14];\n" \
    "  shl.b32   %r171, %r175, 16;\n" \
    "  // begin inline asm\n" \
    "  mov.b32 %f526, %r171;\n" \
    "  // end inline asm\n" \
    "  and.b32    %r172, %r175, -65536;\n" \
    "  // begin inline asm\n" \
    "  mov.b32 %f525, %r172;\n" \
    "  // end inline asm\n" \
    "  shl.b32   %r173, %r176, 16;\n" \
    "  // begin inline asm\n" \
    "  mov.b32 %f524, %r173;\n" \
    "  // end inline asm\n" \
    "  and.b32    %r174, %r176, -65536;\n" \
    "  // begin inline asm\n" \
    "  mov.b32 %f523, %r174;\n" \
    "  // end inline asm\n" \
    "\n" \
    "$L__BB0_58:\n" \
    "  @%p26 bra   $L__BB0_60;\n" \
    "  bra.uni   $L__BB0_59;\n" \
    "\n" \
    "$L__BB0_60:\n" \
    "  ld.global.v4.f32   {%f530, %f529, %f528, %f527}, [%rd15+16];\n" \
    "  bra.uni   $L__BB0_61;\n" \
    "\n" \
    "$L__BB0_59:\n" \
    "  ld.global.v2.u32   {%r183, %r184}, [%rd14+8];\n" \
    "  shl.b32   %r179, %r183, 16;\n" \
    "  // begin inline asm\n" \
    "  mov.b32 %f530, %r179;\n" \
    "  // end inline asm\n" \
    "  and.b32    %r180, %r183, -65536;\n" \
    "  // begin inline asm\n" \
    "  mov.b32 %f529, %r180;\n" \
    "  // end inline asm\n" \
    "  shl.b32   %r181, %r184, 16;\n" \
    "  // begin inline asm\n" \
    "  mov.b32 %f528, %r181;\n" \
    "  // end inline asm\n" \
    "  and.b32    %r182, %r184, -65536;\n" \
    "  // begin inline asm\n" \
    "  mov.b32 %f527, %r182;\n" \
    "  // end inline asm\n" \
    "\n" \
    "$L__BB0_61:\n" \
    "  sub.f32   %f408, %f473, %f119;\n" \
    "  mul.f32   %f534, %f126, %f408;\n" \
    "  sub.f32   %f409, %f477, %f119;\n" \
    "  mul.f32   %f538, %f126, %f409;\n" \
    "  @%p22 bra   $L__BB0_64;\n" \
    "\n" \
    "  mul.f32   %f410, %f514, %f534;\n" \
    "  add.f32   %f411, %f526, %f410;\n" \
    "  mul.f32   %f412, %f518, %f538;\n" \
    "  add.f32   %f413, %f530, %f412;\n" \
    "  selp.f32   %f534, %f410, %f411, %p25;\n" \
    "  selp.f32   %f538, %f412, %f413, %p25;\n" \
    "  sub.f32   %f414, %f472, %f119;\n" \
    "  mul.f32   %f415, %f126, %f414;\n" \
    "  sub.f32   %f416, %f476, %f119;\n" \
    "  mul.f32   %f417, %f126, %f416;\n" \
    "  mul.f32   %f418, %f513, %f415;\n" \
    "  mul.f32   %f419, %f517, %f417;\n" \
    "  add.f32   %f420, %f525, %f418;\n" \
    "  add.f32   %f421, %f529, %f419;\n" \
    "  selp.f32   %f533, %f418, %f420, %p25;\n" \
    "  selp.f32   %f537, %f419, %f421, %p25;\n" \
    "  sub.f32   %f422, %f471, %f119;\n" \
    "  mul.f32   %f423, %f126, %f422;\n" \
    "  sub.f32   %f424, %f475, %f119;\n" \
    "  mul.f32   %f425, %f126, %f424;\n" \
    "  mul.f32   %f426, %f512, %f423;\n" \
    "  mul.f32   %f427, %f516, %f425;\n" \
    "  add.f32   %f428, %f524, %f426;\n" \
    "  add.f32   %f429, %f528, %f427;\n" \
    "  selp.f32   %f532, %f426, %f428, %p25;\n" \
    "  selp.f32   %f536, %f427, %f429, %p25;\n" \
    "  sub.f32   %f430, %f470, %f119;\n" \
    "  mul.f32   %f431, %f126, %f430;\n" \
    "  sub.f32   %f432, %f474, %f119;\n" \
    "  mul.f32   %f433, %f126, %f432;\n" \
    "  mul.f32   %f531, %f511, %f431;\n" \
    "  mul.f32   %f535, %f515, %f433;\n" \
    "  @%p25 bra   $L__BB0_67;\n" \
    "\n" \
    "  add.f32   %f531, %f523, %f531;\n" \
    "  add.f32   %f535, %f527, %f535;\n" \
    "  bra.uni   $L__BB0_67;\n" \
    "\n" \
    "$L__BB0_64:\n" \
    "  @%p25 bra   $L__BB0_66;\n" \
    "\n" \
    "  add.f32   %f534, %f526, %f534;\n" \
    "  add.f32   %f538, %f530, %f538;\n" \
    "  sub.f32   %f434, %f472, %f119;\n" \
    "  sub.f32   %f435, %f476, %f119;\n" \
    "  fma.rn.f32   %f533, %f126, %f434, %f525;\n" \
    "  fma.rn.f32   %f537, %f126, %f435, %f529;\n" \
    "  sub.f32   %f436, %f471, %f119;\n" \
    "  sub.f32   %f437, %f475, %f119;\n" \
    "  fma.rn.f32   %f532, %f126, %f436, %f524;\n" \
    "  fma.rn.f32   %f536, %f126, %f437, %f528;\n" \
    "  sub.f32   %f438, %f470, %f119;\n" \
    "  sub.f32   %f439, %f474, %f119;\n" \
    "  fma.rn.f32   %f531, %f126, %f438, %f523;\n" \
    "  fma.rn.f32   %f535, %f126, %f439, %f527;\n" \
    "  bra.uni   $L__BB0_67;\n" \
    "\n" \
    "$L__BB0_66:\n" \
    "  sub.f32   %f440, %f472, %f119;\n" \
    "  mul.f32   %f533, %f126, %f440;\n" \
    "  sub.f32   %f441, %f476, %f119;\n" \
    "  mul.f32   %f537, %f126, %f441;\n" \
    "  sub.f32   %f442, %f471, %f119;\n" \
    "  mul.f32   %f532, %f126, %f442;\n" \
    "  sub.f32   %f443, %f475, %f119;\n" \
    "  mul.f32   %f536, %f126, %f443;\n" \
    "  sub.f32   %f444, %f470, %f119;\n" \
    "  mul.f32   %f531, %f126, %f444;\n" \
    "  sub.f32   %f445, %f474, %f119;\n" \
    "  mul.f32   %f535, %f126, %f445;\n" \
    "\n" \
    "$L__BB0_67:\n" \
    "  cvta.to.global.u64   %rd48, %rd24;\n" \
    "  and.b32    %r11, %r13, 64;\n" \
    "  setp.eq.s32   %p31, %r11, 0;\n" \
    "  shl.b64   %rd49, %rd3, 1;\n" \
    "  add.s64   %rd16, %rd48, %rd49;\n" \
    "  shl.b64   %rd50, %rd3, 2;\n" \
    "  add.s64   %rd17, %rd48, %rd50;\n" \
    "  @%p31 bra   $L__BB0_69;\n" \
    "  bra.uni   $L__BB0_68;\n" \
    "\n" \
    "$L__BB0_69:\n" \
    "  st.global.v4.f32   [%rd17], {%f534, %f533, %f532, %f531};\n" \
    "  bra.uni   $L__BB0_70;\n" \
    "\n" \
    "$L__BB0_68:\n" \
    "  // begin inline asm\n" \
    "  cvt.rn.bf16.f32 %rs9, %f534;\n" \
    "  // end inline asm\n" \
    "  // begin inline asm\n" \
    "  cvt.rn.bf16.f32 %rs10, %f533;\n" \
    "  // end inline asm\n" \
    "  // begin inline asm\n" \
    "  cvt.rn.bf16.f32 %rs11, %f532;\n" \
    "  // end inline asm\n" \
    "  // begin inline asm\n" \
    "  cvt.rn.bf16.f32 %rs12, %f531;\n" \
    "  // end inline asm\n" \
    "  mov.b32   %r187, {%rs11, %rs12};\n" \
    "  mov.b32   %r188, {%rs9, %rs10};\n" \
    "  st.global.v2.u32   [%rd16], {%r188, %r187};\n" \
    "\n" \
    "$L__BB0_70:\n" \
    "  @%p31 bra   $L__BB0_72;\n" \
    "  bra.uni   $L__BB0_71;\n" \
    "\n" \
    "$L__BB0_72:\n" \
    "  st.global.v4.f32   [%rd17+16], {%f538, %f537, %f536, %f535};\n" \
    "  bra.uni   $L__BB0_73;\n" \
    "\n" \
    "$L__BB0_71:\n" \
    "  // begin inline asm\n" \
    "  cvt.rn.bf16.f32 %rs13, %f538;\n" \
    "  // end inline asm\n" \
    "  // begin inline asm\n" \
    "  cvt.rn.bf16.f32 %rs14, %f537;\n" \
    "  // end inline asm\n" \
    "  // begin inline asm\n" \
    "  cvt.rn.bf16.f32 %rs15, %f536;\n" \
    "  // end inline asm\n" \
    "  // begin inline asm\n" \
    "  cvt.rn.bf16.f32 %rs16, %f535;\n" \
    "  // end inline asm\n" \
    "  mov.b32   %r189, {%rs15, %rs16};\n" \
    "  mov.b32   %r190, {%rs13, %rs14};\n" \
    "  st.global.v2.u32   [%rd16+8], {%r190, %r189};\n" \
    "\n" \
    "$L__BB0_73:\n" \
    "  ret;\n" \
    "\n" \
    "}\n" \
    "  // .globl  alien_xf_rmsnorm_dx_v8\n" \
    ".visible .entry alien_xf_rmsnorm_dx_v8(\n" \
    "  .param .u64 alien_xf_rmsnorm_dx_v8_param_0,\n" \
    "  .param .u64 alien_xf_rmsnorm_dx_v8_param_1,\n" \
    "  .param .u64 alien_xf_rmsnorm_dx_v8_param_2,\n" \
    "  .param .u64 alien_xf_rmsnorm_dx_v8_param_3,\n" \
    "  .param .u64 alien_xf_rmsnorm_dx_v8_param_4,\n" \
    "  .param .u64 alien_xf_rmsnorm_dx_v8_param_5,\n" \
    "  .param .u64 alien_xf_rmsnorm_dx_v8_param_6,\n" \
    "  .param .u32 alien_xf_rmsnorm_dx_v8_param_7,\n" \
    "  .param .u32 alien_xf_rmsnorm_dx_v8_param_8,\n" \
    "  .param .u32 alien_xf_rmsnorm_dx_v8_param_9\n" \
    ")\n" \
    "{\n" \
    "  .reg .pred   %p<20>;\n" \
    "  .reg .b16   %rs<17>;\n" \
    "  .reg .f32   %f<425>;\n" \
    "  .reg .b32   %r<131>;\n" \
    "  .reg .b64   %rd<44>;\n" \
    "  // demoted variable\n" \
    "  .shared .align 4 .b8 _ZZ22alien_xf_rmsnorm_dx_v8E2sh[128];\n" \
    "\n" \
    "  ld.param.u64   %rd14, [alien_xf_rmsnorm_dx_v8_param_0];\n" \
    "  ld.param.u64   %rd20, [alien_xf_rmsnorm_dx_v8_param_1];\n" \
    "  ld.param.u64   %rd15, [alien_xf_rmsnorm_dx_v8_param_2];\n" \
    "  ld.param.u64   %rd16, [alien_xf_rmsnorm_dx_v8_param_3];\n" \
    "  ld.param.u64   %rd17, [alien_xf_rmsnorm_dx_v8_param_4];\n" \
    "  ld.param.u64   %rd18, [alien_xf_rmsnorm_dx_v8_param_5];\n" \
    "  ld.param.u64   %rd19, [alien_xf_rmsnorm_dx_v8_param_6];\n" \
    "  ld.param.u32   %r14, [alien_xf_rmsnorm_dx_v8_param_7];\n" \
    "  ld.param.u32   %r9, [alien_xf_rmsnorm_dx_v8_param_8];\n" \
    "  ld.param.u32   %r10, [alien_xf_rmsnorm_dx_v8_param_9];\n" \
    "  cvta.to.global.u64   %rd1, %rd20;\n" \
    "  // begin inline asm\n" \
    "  mov.u32 %r11, %ctaid.x;\n" \
    "  // end inline asm\n" \
    "  setp.ge.s32   %p1, %r11, %r14;\n" \
    "  @%p1 bra   $L__BB1_45;\n" \
    "\n" \
    "  cvta.to.global.u64   %rd21, %rd16;\n" \
    "  // begin inline asm\n" \
    "  mov.u32 %r15, %tid.x;\n" \
    "  // end inline asm\n" \
    "  shl.b32   %r18, %r15, 3;\n" \
    "  setp.ge.s32   %p2, %r18, %r9;\n" \
    "  mul.wide.s32   %rd22, %r11, %r9;\n" \
    "  cvt.s64.s32   %rd2, %r18;\n" \
    "  add.s64   %rd3, %rd22, %rd2;\n" \
    "  mul.wide.s32   %rd23, %r11, 4;\n" \
    "  add.s64   %rd24, %rd21, %rd23;\n" \
    "  ld.global.f32   %f1, [%rd24];\n" \
    "  mov.f32   %f383, 0f00000000;\n" \
    "  mov.f32   %f375, 0f3F800000;\n" \
    "  mov.f32   %f384, %f383;\n" \
    "  mov.f32   %f385, %f383;\n" \
    "  mov.f32   %f386, %f383;\n" \
    "  mov.f32   %f387, %f383;\n" \
    "  mov.f32   %f388, %f383;\n" \
    "  mov.f32   %f389, %f383;\n" \
    "  mov.f32   %f390, %f383;\n" \
    "  mov.f32   %f391, %f383;\n" \
    "  mov.f32   %f392, %f383;\n" \
    "  mov.f32   %f393, %f383;\n" \
    "  mov.f32   %f394, %f383;\n" \
    "  mov.f32   %f395, %f383;\n" \
    "  mov.f32   %f396, %f383;\n" \
    "  mov.f32   %f397, %f383;\n" \
    "  mov.f32   %f398, %f383;\n" \
    "  mov.f32   %f376, %f375;\n" \
    "  mov.f32   %f377, %f375;\n" \
    "  mov.f32   %f378, %f375;\n" \
    "  mov.f32   %f379, %f375;\n" \
    "  mov.f32   %f380, %f375;\n" \
    "  mov.f32   %f381, %f375;\n" \
    "  mov.f32   %f382, %f375;\n" \
    "  mov.f32   %f407, %f383;\n" \
    "  @%p2 bra   $L__BB1_19;\n" \
    "\n" \
    "  cvta.to.global.u64   %rd25, %rd14;\n" \
    "  and.b32    %r2, %r10, 1;\n" \
    "  setp.eq.s32   %p3, %r2, 0;\n" \
    "  shl.b64   %rd26, %rd3, 1;\n" \
    "  add.s64   %rd4, %rd25, %rd26;\n" \
    "  shl.b64   %rd27, %rd3, 2;\n" \
    "  add.s64   %rd5, %rd25, %rd27;\n" \
    "  @%p3 bra   $L__BB1_4;\n" \
    "  bra.uni   $L__BB1_3;\n" \
    "\n" \
    "$L__BB1_4:\n" \
    "  ld.global.v4.f32   {%f386, %f385, %f384, %f383}, [%rd5];\n" \
    "  bra.uni   $L__BB1_5;\n" \
    "\n" \
    "$L__BB1_3:\n" \
    "  ld.global.v2.u32   {%r23, %r24}, [%rd4];\n" \
    "  shl.b32   %r19, %r23, 16;\n" \
    "  // begin inline asm\n" \
    "  mov.b32 %f386, %r19;\n" \
    "  // end inline asm\n" \
    "  and.b32    %r20, %r23, -65536;\n" \
    "  // begin inline asm\n" \
    "  mov.b32 %f385, %r20;\n" \
    "  // end inline asm\n" \
    "  shl.b32   %r21, %r24, 16;\n" \
    "  // begin inline asm\n" \
    "  mov.b32 %f384, %r21;\n" \
    "  // end inline asm\n" \
    "  and.b32    %r22, %r24, -65536;\n" \
    "  // begin inline asm\n" \
    "  mov.b32 %f383, %r22;\n" \
    "  // end inline asm\n" \
    "\n" \
    "$L__BB1_5:\n" \
    "  @%p3 bra   $L__BB1_7;\n" \
    "  bra.uni   $L__BB1_6;\n" \
    "\n" \
    "$L__BB1_7:\n" \
    "  ld.global.v4.f32   {%f390, %f389, %f388, %f387}, [%rd5+16];\n" \
    "  bra.uni   $L__BB1_8;\n" \
    "\n" \
    "$L__BB1_6:\n" \
    "  ld.global.v2.u32   {%r31, %r32}, [%rd4+8];\n" \
    "  shl.b32   %r27, %r31, 16;\n" \
    "  // begin inline asm\n" \
    "  mov.b32 %f390, %r27;\n" \
    "  // end inline asm\n" \
    "  and.b32    %r28, %r31, -65536;\n" \
    "  // begin inline asm\n" \
    "  mov.b32 %f389, %r28;\n" \
    "  // end inline asm\n" \
    "  shl.b32   %r29, %r32, 16;\n" \
    "  // begin inline asm\n" \
    "  mov.b32 %f388, %r29;\n" \
    "  // end inline asm\n" \
    "  and.b32    %r30, %r32, -65536;\n" \
    "  // begin inline asm\n" \
    "  mov.b32 %f387, %r30;\n" \
    "  // end inline asm\n" \
    "\n" \
    "$L__BB1_8:\n" \
    "  and.b32    %r35, %r10, 2;\n" \
    "  setp.eq.s32   %p5, %r35, 0;\n" \
    "  @%p5 bra   $L__BB1_10;\n" \
    "  bra.uni   $L__BB1_9;\n" \
    "\n" \
    "$L__BB1_10:\n" \
    "  add.s64   %rd31, %rd1, %rd27;\n" \
    "  ld.global.v4.f32   {%f394, %f393, %f392, %f391}, [%rd31];\n" \
    "  ld.global.v4.f32   {%f398, %f397, %f396, %f395}, [%rd31+16];\n" \
    "  bra.uni   $L__BB1_11;\n" \
    "\n" \
    "$L__BB1_9:\n" \
    "  add.s64   %rd29, %rd1, %rd26;\n" \
    "  ld.global.v2.u32   {%r44, %r45}, [%rd29];\n" \
    "  shl.b32   %r36, %r44, 16;\n" \
    "  // begin inline asm\n" \
    "  mov.b32 %f394, %r36;\n" \
    "  // end inline asm\n" \
    "  and.b32    %r37, %r44, -65536;\n" \
    "  // begin inline asm\n" \
    "  mov.b32 %f393, %r37;\n" \
    "  // end inline asm\n" \
    "  shl.b32   %r38, %r45, 16;\n" \
    "  // begin inline asm\n" \
    "  mov.b32 %f392, %r38;\n" \
    "  // end inline asm\n" \
    "  and.b32    %r39, %r45, -65536;\n" \
    "  // begin inline asm\n" \
    "  mov.b32 %f391, %r39;\n" \
    "  // end inline asm\n" \
    "  ld.global.v2.u32   {%r48, %r49}, [%rd29+8];\n" \
    "  shl.b32   %r40, %r48, 16;\n" \
    "  // begin inline asm\n" \
    "  mov.b32 %f398, %r40;\n" \
    "  // end inline asm\n" \
    "  and.b32    %r41, %r48, -65536;\n" \
    "  // begin inline asm\n" \
    "  mov.b32 %f397, %r41;\n" \
    "  // end inline asm\n" \
    "  shl.b32   %r42, %r49, 16;\n" \
    "  // begin inline asm\n" \
    "  mov.b32 %f396, %r42;\n" \
    "  // end inline asm\n" \
    "  and.b32    %r43, %r49, -65536;\n" \
    "  // begin inline asm\n" \
    "  mov.b32 %f395, %r43;\n" \
    "  // end inline asm\n" \
    "\n" \
    "$L__BB1_11:\n" \
    "  setp.eq.s64   %p6, %rd15, 0;\n" \
    "  mov.f32   %f375, 0f3F800000;\n" \
    "  mov.f32   %f376, %f375;\n" \
    "  mov.f32   %f377, %f375;\n" \
    "  mov.f32   %f378, %f375;\n" \
    "  mov.f32   %f379, %f375;\n" \
    "  mov.f32   %f380, %f375;\n" \
    "  mov.f32   %f381, %f375;\n" \
    "  mov.f32   %f382, %f375;\n" \
    "  @%p6 bra   $L__BB1_18;\n" \
    "\n" \
    "  cvta.to.global.u64   %rd32, %rd15;\n" \
    "  and.b32    %r3, %r10, 4;\n" \
    "  setp.eq.s32   %p7, %r3, 0;\n" \
    "  shl.b64   %rd33, %rd2, 1;\n" \
    "  add.s64   %rd6, %rd32, %rd33;\n" \
    "  shl.b64   %rd34, %rd2, 2;\n" \
    "  add.s64   %rd7, %rd32, %rd34;\n" \
    "  @%p7 bra   $L__BB1_14;\n" \
    "  bra.uni   $L__BB1_13;\n" \
    "\n" \
    "$L__BB1_14:\n" \
    "  ld.global.v4.f32   {%f378, %f377, %f376, %f375}, [%rd7];\n" \
    "  bra.uni   $L__BB1_15;\n" \
    "\n" \
    "$L__BB1_13:\n" \
    "  ld.global.v2.u32   {%r56, %r57}, [%rd6];\n" \
    "  shl.b32   %r52, %r56, 16;\n" \
    "  // begin inline asm\n" \
    "  mov.b32 %f378, %r52;\n" \
    "  // end inline asm\n" \
    "  and.b32    %r53, %r56, -65536;\n" \
    "  // begin inline asm\n" \
    "  mov.b32 %f377, %r53;\n" \
    "  // end inline asm\n" \
    "  shl.b32   %r54, %r57, 16;\n" \
    "  // begin inline asm\n" \
    "  mov.b32 %f376, %r54;\n" \
    "  // end inline asm\n" \
    "  and.b32    %r55, %r57, -65536;\n" \
    "  // begin inline asm\n" \
    "  mov.b32 %f375, %r55;\n" \
    "  // end inline asm\n" \
    "\n" \
    "$L__BB1_15:\n" \
    "  @%p7 bra   $L__BB1_17;\n" \
    "  bra.uni   $L__BB1_16;\n" \
    "\n" \
    "$L__BB1_17:\n" \
    "  ld.global.v4.f32   {%f382, %f381, %f380, %f379}, [%rd7+16];\n" \
    "  bra.uni   $L__BB1_18;\n" \
    "\n" \
    "$L__BB1_16:\n" \
    "  ld.global.v2.u32   {%r64, %r65}, [%rd6+8];\n" \
    "  shl.b32   %r60, %r64, 16;\n" \
    "  // begin inline asm\n" \
    "  mov.b32 %f382, %r60;\n" \
    "  // end inline asm\n" \
    "  and.b32    %r61, %r64, -65536;\n" \
    "  // begin inline asm\n" \
    "  mov.b32 %f381, %r61;\n" \
    "  // end inline asm\n" \
    "  shl.b32   %r62, %r65, 16;\n" \
    "  // begin inline asm\n" \
    "  mov.b32 %f380, %r62;\n" \
    "  // end inline asm\n" \
    "  and.b32    %r63, %r65, -65536;\n" \
    "  // begin inline asm\n" \
    "  mov.b32 %f379, %r63;\n" \
    "  // end inline asm\n" \
    "\n" \
    "$L__BB1_18:\n" \
    "  mul.f32   %f239, %f1, %f394;\n" \
    "  mul.f32   %f240, %f386, %f378;\n" \
    "  mul.f32   %f241, %f1, %f398;\n" \
    "  mul.f32   %f242, %f390, %f382;\n" \
    "  mul.f32   %f243, %f242, %f241;\n" \
    "  fma.rn.f32   %f244, %f240, %f239, %f243;\n" \
    "  add.f32   %f245, %f244, 0f00000000;\n" \
    "  mul.f32   %f246, %f1, %f393;\n" \
    "  mul.f32   %f247, %f385, %f377;\n" \
    "  mul.f32   %f248, %f1, %f397;\n" \
    "  mul.f32   %f249, %f389, %f381;\n" \
    "  mul.f32   %f250, %f249, %f248;\n" \
    "  fma.rn.f32   %f251, %f247, %f246, %f250;\n" \
    "  add.f32   %f252, %f245, %f251;\n" \
    "  mul.f32   %f253, %f1, %f392;\n" \
    "  mul.f32   %f254, %f384, %f376;\n" \
    "  mul.f32   %f255, %f1, %f396;\n" \
    "  mul.f32   %f256, %f388, %f380;\n" \
    "  mul.f32   %f257, %f256, %f255;\n" \
    "  fma.rn.f32   %f258, %f254, %f253, %f257;\n" \
    "  add.f32   %f259, %f252, %f258;\n" \
    "  mul.f32   %f260, %f1, %f391;\n" \
    "  mul.f32   %f261, %f383, %f375;\n" \
    "  mul.f32   %f262, %f1, %f395;\n" \
    "  mul.f32   %f263, %f387, %f379;\n" \
    "  mul.f32   %f264, %f263, %f262;\n" \
    "  fma.rn.f32   %f265, %f261, %f260, %f264;\n" \
    "  add.f32   %f407, %f259, %f265;\n" \
    "\n" \
    "$L__BB1_19:\n" \
    "  // begin inline asm\n" \
    "  mov.u32 %r68, %tid.x;\n" \
    "  // end inline asm\n" \
    "  // begin inline asm\n" \
    "  mov.u32 %r71, %tid.x;\n" \
    "  // end inline asm\n" \
    "  mov.u32   %r74, 16;\n" \
    "  mov.u32   %r83, -1;\n" \
    "  // begin inline asm\n" \
    "  shfl.sync.bfly.b32 %f266, %f407, %r74, 31, %r83;\n" \
    "  // end inline asm\n" \
    "  add.f32   %f269, %f407, %f266;\n" \
    "  mov.u32   %r76, 8;\n" \
    "  // begin inline asm\n" \
    "  shfl.sync.bfly.b32 %f268, %f269, %r76, 31, %r83;\n" \
    "  // end inline asm\n" \
    "  add.f32   %f271, %f269, %f268;\n" \
    "  mov.u32   %r78, 4;\n" \
    "  // begin inline asm\n" \
    "  shfl.sync.bfly.b32 %f270, %f271, %r78, 31, %r83;\n" \
    "  // end inline asm\n" \
    "  add.f32   %f273, %f271, %f270;\n" \
    "  mov.u32   %r80, 2;\n" \
    "  // begin inline asm\n" \
    "  shfl.sync.bfly.b32 %f272, %f273, %r80, 31, %r83;\n" \
    "  // end inline asm\n" \
    "  add.f32   %f275, %f273, %f272;\n" \
    "  mov.u32   %r82, 1;\n" \
    "  // begin inline asm\n" \
    "  shfl.sync.bfly.b32 %f274, %f275, %r82, 31, %r83;\n" \
    "  // end inline asm\n" \
    "  and.b32    %r5, %r68, 31;\n" \
    "  setp.ne.s32   %p9, %r5, 0;\n" \
    "  @%p9 bra   $L__BB1_21;\n" \
    "\n" \
    "  shr.u32   %r84, %r71, 3;\n" \
    "  and.b32    %r85, %r84, 536870908;\n" \
    "  mov.u32   %r86, _ZZ22alien_xf_rmsnorm_dx_v8E2sh;\n" \
    "  add.s32   %r87, %r86, %r85;\n" \
    "  add.f32   %f276, %f275, %f274;\n" \
    "  st.shared.f32   [%r87], %f276;\n" \
    "\n" \
    "$L__BB1_21:\n" \
    "  // begin inline asm\n" \
    "  bar.sync 0;\n" \
    "  // end inline asm\n" \
    "  // begin inline asm\n" \
    "  mov.u32 %r88, %ntid.x;\n" \
    "  // end inline asm\n" \
    "  add.s32   %r91, %r88, 31;\n" \
    "  shr.u32   %r92, %r91, 5;\n" \
    "  setp.ge.u32   %p10, %r5, %r92;\n" \
    "  mov.f32   %f408, 0f00000000;\n" \
    "  @%p10 bra   $L__BB1_23;\n" \
    "\n" \
    "  shl.b32   %r93, %r5, 2;\n" \
    "  mov.u32   %r94, _ZZ22alien_xf_rmsnorm_dx_v8E2sh;\n" \
    "  add.s32   %r95, %r94, %r93;\n" \
    "  ld.shared.f32   %f408, [%r95];\n" \
    "\n" \
    "$L__BB1_23:\n" \
    "  cvt.u32.u64   %r106, %rd2;\n" \
    "  setp.ge.s32   %p11, %r106, %r9;\n" \
    "  mov.u32   %r96, 16;\n" \
    "  mov.u32   %r105, -1;\n" \
    "  // begin inline asm\n" \
    "  shfl.sync.bfly.b32 %f278, %f408, %r96, 31, %r105;\n" \
    "  // end inline asm\n" \
    "  add.f32   %f281, %f408, %f278;\n" \
    "  mov.u32   %r98, 8;\n" \
    "  // begin inline asm\n" \
    "  shfl.sync.bfly.b32 %f280, %f281, %r98, 31, %r105;\n" \
    "  // end inline asm\n" \
    "  add.f32   %f283, %f281, %f280;\n" \
    "  mov.u32   %r100, 4;\n" \
    "  // begin inline asm\n" \
    "  shfl.sync.bfly.b32 %f282, %f283, %r100, 31, %r105;\n" \
    "  // end inline asm\n" \
    "  add.f32   %f285, %f283, %f282;\n" \
    "  mov.u32   %r102, 2;\n" \
    "  // begin inline asm\n" \
    "  shfl.sync.bfly.b32 %f284, %f285, %r102, 31, %r105;\n" \
    "  // end inline asm\n" \
    "  add.f32   %f287, %f285, %f284;\n" \
    "  mov.u32   %r104, 1;\n" \
    "  // begin inline asm\n" \
    "  shfl.sync.bfly.b32 %f286, %f287, %r104, 31, %r105;\n" \
    "  // end inline asm\n" \
    "  @%p11 bra   $L__BB1_45;\n" \
    "\n" \
    "  cvt.rn.f32.s32   %f288, %r9;\n" \
    "  add.f32   %f289, %f287, %f286;\n" \
    "  div.rn.f32   %f290, %f289, %f288;\n" \
    "  mul.f32   %f291, %f386, %f378;\n" \
    "  mul.f32   %f292, %f1, %f394;\n" \
    "  mul.f32   %f293, %f290, %f292;\n" \
    "  sub.f32   %f294, %f291, %f293;\n" \
    "  mul.f32   %f420, %f1, %f294;\n" \
    "  mul.f32   %f295, %f1, %f398;\n" \
    "  mul.f32   %f296, %f290, %f295;\n" \
    "  mul.f32   %f297, %f390, %f382;\n" \
    "  sub.f32   %f298, %f297, %f296;\n" \
    "  mul.f32   %f424, %f1, %f298;\n" \
    "  mul.f32   %f299, %f1, %f393;\n" \
    "  mul.f32   %f300, %f290, %f299;\n" \
    "  mul.f32   %f301, %f385, %f377;\n" \
    "  sub.f32   %f302, %f301, %f300;\n" \
    "  mul.f32   %f419, %f1, %f302;\n" \
    "  mul.f32   %f303, %f1, %f397;\n" \
    "  mul.f32   %f304, %f290, %f303;\n" \
    "  mul.f32   %f305, %f389, %f381;\n" \
    "  sub.f32   %f306, %f305, %f304;\n" \
    "  mul.f32   %f423, %f1, %f306;\n" \
    "  mul.f32   %f307, %f1, %f392;\n" \
    "  mul.f32   %f308, %f290, %f307;\n" \
    "  mul.f32   %f309, %f384, %f376;\n" \
    "  sub.f32   %f310, %f309, %f308;\n" \
    "  mul.f32   %f418, %f1, %f310;\n" \
    "  mul.f32   %f311, %f1, %f396;\n" \
    "  mul.f32   %f312, %f290, %f311;\n" \
    "  mul.f32   %f313, %f388, %f380;\n" \
    "  sub.f32   %f314, %f313, %f312;\n" \
    "  mul.f32   %f422, %f1, %f314;\n" \
    "  mul.f32   %f315, %f1, %f391;\n" \
    "  mul.f32   %f316, %f290, %f315;\n" \
    "  mul.f32   %f317, %f383, %f375;\n" \
    "  sub.f32   %f318, %f317, %f316;\n" \
    "  mul.f32   %f417, %f1, %f318;\n" \
    "  mul.f32   %f319, %f1, %f395;\n" \
    "  mul.f32   %f320, %f290, %f319;\n" \
    "  mul.f32   %f321, %f387, %f379;\n" \
    "  sub.f32   %f322, %f321, %f320;\n" \
    "  mul.f32   %f421, %f1, %f322;\n" \
    "  setp.eq.s64   %p12, %rd17, 0;\n" \
    "  @%p12 bra   $L__BB1_32;\n" \
    "\n" \
    "  cvta.to.global.u64   %rd35, %rd17;\n" \
    "  and.b32    %r6, %r10, 8;\n" \
    "  setp.eq.s32   %p13, %r6, 0;\n" \
    "  shl.b64   %rd36, %rd3, 1;\n" \
    "  add.s64   %rd8, %rd35, %rd36;\n" \
    "  shl.b64   %rd37, %rd3, 2;\n" \
    "  add.s64   %rd9, %rd35, %rd37;\n" \
    "  @%p13 bra   $L__BB1_27;\n" \
    "  bra.uni   $L__BB1_26;\n" \
    "\n" \
    "$L__BB1_27:\n" \
    "  ld.global.v4.f32   {%f412, %f411, %f410, %f409}, [%rd9];\n" \
    "  bra.uni   $L__BB1_28;\n" \
    "\n" \
    "$L__BB1_26:\n" \
    "  ld.global.v2.u32   {%r111, %r112}, [%rd8];\n" \
    "  shl.b32   %r107, %r111, 16;\n" \
    "  // begin inline asm\n" \
    "  mov.b32 %f412, %r107;\n" \
    "  // end inline asm\n" \
    "  and.b32    %r108, %r111, -65536;\n" \
    "  // begin inline asm\n" \
    "  mov.b32 %f411, %r108;\n" \
    "  // end inline asm\n" \
    "  shl.b32   %r109, %r112, 16;\n" \
    "  // begin inline asm\n" \
    "  mov.b32 %f410, %r109;\n" \
    "  // end inline asm\n" \
    "  and.b32    %r110, %r112, -65536;\n" \
    "  // begin inline asm\n" \
    "  mov.b32 %f409, %r110;\n" \
    "  // end inline asm\n" \
    "\n" \
    "$L__BB1_28:\n" \
    "  @%p13 bra   $L__BB1_30;\n" \
    "  bra.uni   $L__BB1_29;\n" \
    "\n" \
    "$L__BB1_30:\n" \
    "  ld.global.v4.f32   {%f416, %f415, %f414, %f413}, [%rd9+16];\n" \
    "  bra.uni   $L__BB1_31;\n" \
    "\n" \
    "$L__BB1_29:\n" \
    "  ld.global.v2.u32   {%r119, %r120}, [%rd8+8];\n" \
    "  shl.b32   %r115, %r119, 16;\n" \
    "  // begin inline asm\n" \
    "  mov.b32 %f416, %r115;\n" \
    "  // end inline asm\n" \
    "  and.b32    %r116, %r119, -65536;\n" \
    "  // begin inline asm\n" \
    "  mov.b32 %f415, %r116;\n" \
    "  // end inline asm\n" \
    "  shl.b32   %r117, %r120, 16;\n" \
    "  // begin inline asm\n" \
    "  mov.b32 %f414, %r117;\n" \
    "  // end inline asm\n" \
    "  and.b32    %r118, %r120, -65536;\n" \
    "  // begin inline asm\n" \
    "  mov.b32 %f413, %r118;\n" \
    "  // end inline asm\n" \
    "\n" \
    "$L__BB1_31:\n" \
    "  add.f32   %f420, %f412, %f420;\n" \
    "  add.f32   %f424, %f416, %f424;\n" \
    "  add.f32   %f419, %f411, %f419;\n" \
    "  add.f32   %f423, %f415, %f423;\n" \
    "  add.f32   %f418, %f410, %f418;\n" \
    "  add.f32   %f422, %f414, %f422;\n" \
    "  add.f32   %f417, %f409, %f417;\n" \
    "  add.f32   %f421, %f413, %f421;\n" \
    "\n" \
    "$L__BB1_32:\n" \
    "  cvta.to.global.u64   %rd38, %rd18;\n" \
    "  and.b32    %r7, %r10, 16;\n" \
    "  setp.eq.s32   %p15, %r7, 0;\n" \
    "  shl.b64   %rd39, %rd3, 1;\n" \
    "  add.s64   %rd10, %rd38, %rd39;\n" \
    "  shl.b64   %rd40, %rd3, 2;\n" \
    "  add.s64   %rd11, %rd38, %rd40;\n" \
    "  @%p15 bra   $L__BB1_34;\n" \
    "  bra.uni   $L__BB1_33;\n" \
    "\n" \
    "$L__BB1_34:\n" \
    "  st.global.v4.f32   [%rd11], {%f420, %f419, %f418, %f417};\n" \
    "  bra.uni   $L__BB1_35;\n" \
    "\n" \
    "$L__BB1_33:\n" \
    "  // begin inline asm\n" \
    "  cvt.rn.bf16.f32 %rs1, %f420;\n" \
    "  // end inline asm\n" \
    "  // begin inline asm\n" \
    "  cvt.rn.bf16.f32 %rs2, %f419;\n" \
    "  // end inline asm\n" \
    "  // begin inline asm\n" \
    "  cvt.rn.bf16.f32 %rs3, %f418;\n" \
    "  // end inline asm\n" \
    "  // begin inline asm\n" \
    "  cvt.rn.bf16.f32 %rs4, %f417;\n" \
    "  // end inline asm\n" \
    "  mov.b32   %r123, {%rs3, %rs4};\n" \
    "  mov.b32   %r124, {%rs1, %rs2};\n" \
    "  st.global.v2.u32   [%rd10], {%r124, %r123};\n" \
    "\n" \
    "$L__BB1_35:\n" \
    "  @%p15 bra   $L__BB1_37;\n" \
    "  bra.uni   $L__BB1_36;\n" \
    "\n" \
    "$L__BB1_37:\n" \
    "  st.global.v4.f32   [%rd11+16], {%f424, %f423, %f422, %f421};\n" \
    "  bra.uni   $L__BB1_38;\n" \
    "\n" \
    "$L__BB1_36:\n" \
    "  // begin inline asm\n" \
    "  cvt.rn.bf16.f32 %rs5, %f424;\n" \
    "  // end inline asm\n" \
    "  // begin inline asm\n" \
    "  cvt.rn.bf16.f32 %rs6, %f423;\n" \
    "  // end inline asm\n" \
    "  // begin inline asm\n" \
    "  cvt.rn.bf16.f32 %rs7, %f422;\n" \
    "  // end inline asm\n" \
    "  // begin inline asm\n" \
    "  cvt.rn.bf16.f32 %rs8, %f421;\n" \
    "  // end inline asm\n" \
    "  mov.b32   %r125, {%rs7, %rs8};\n" \
    "  mov.b32   %r126, {%rs5, %rs6};\n" \
    "  st.global.v2.u32   [%rd10+8], {%r126, %r125};\n" \
    "\n" \
    "$L__BB1_38:\n" \
    "  setp.eq.s64   %p17, %rd19, 0;\n" \
    "  @%p17 bra   $L__BB1_45;\n" \
    "\n" \
    "  cvta.to.global.u64   %rd41, %rd19;\n" \
    "  and.b32    %r8, %r10, 32;\n" \
    "  setp.eq.s32   %p18, %r8, 0;\n" \
    "  add.s64   %rd12, %rd41, %rd39;\n" \
    "  add.s64   %rd13, %rd41, %rd40;\n" \
    "  @%p18 bra   $L__BB1_41;\n" \
    "  bra.uni   $L__BB1_40;\n" \
    "\n" \
    "$L__BB1_41:\n" \
    "  st.global.v4.f32   [%rd13], {%f420, %f419, %f418, %f417};\n" \
    "  bra.uni   $L__BB1_42;\n" \
    "\n" \
    "$L__BB1_40:\n" \
    "  // begin inline asm\n" \
    "  cvt.rn.bf16.f32 %rs9, %f420;\n" \
    "  // end inline asm\n" \
    "  // begin inline asm\n" \
    "  cvt.rn.bf16.f32 %rs10, %f419;\n" \
    "  // end inline asm\n" \
    "  // begin inline asm\n" \
    "  cvt.rn.bf16.f32 %rs11, %f418;\n" \
    "  // end inline asm\n" \
    "  // begin inline asm\n" \
    "  cvt.rn.bf16.f32 %rs12, %f417;\n" \
    "  // end inline asm\n" \
    "  mov.b32   %r127, {%rs11, %rs12};\n" \
    "  mov.b32   %r128, {%rs9, %rs10};\n" \
    "  st.global.v2.u32   [%rd12], {%r128, %r127};\n" \
    "\n" \
    "$L__BB1_42:\n" \
    "  @%p18 bra   $L__BB1_44;\n" \
    "  bra.uni   $L__BB1_43;\n" \
    "\n" \
    "$L__BB1_44:\n" \
    "  st.global.v4.f32   [%rd13+16], {%f424, %f423, %f422, %f421};\n" \
    "  bra.uni   $L__BB1_45;\n" \
    "\n" \
    "$L__BB1_43:\n" \
    "  // begin inline asm\n" \
    "  cvt.rn.bf16.f32 %rs13, %f424;\n" \
    "  // end inline asm\n" \
    "  // begin inline asm\n" \
    "  cvt.rn.bf16.f32 %rs14, %f423;\n" \
    "  // end inline asm\n" \
    "  // begin inline asm\n" \
    "  cvt.rn.bf16.f32 %rs15, %f422;\n" \
    "  // end inline asm\n" \
    "  // begin inline asm\n" \
    "  cvt.rn.bf16.f32 %rs16, %f421;\n" \
    "  // end inline asm\n" \
    "  mov.b32   %r129, {%rs15, %rs16};\n" \
    "  mov.b32   %r130, {%rs13, %rs14};\n" \
    "  st.global.v2.u32   [%rd12+8], {%r130, %r129};\n" \
    "\n" \
    "$L__BB1_45:\n" \
    "  ret;\n" \
    "\n" \
    "}\n" \
    "  // .globl  alien_xf_rmsnorm_dw_v8\n" \
    ".visible .entry alien_xf_rmsnorm_dw_v8(\n" \
    "  .param .u64 alien_xf_rmsnorm_dw_v8_param_0,\n" \
    "  .param .u64 alien_xf_rmsnorm_dw_v8_param_1,\n" \
    "  .param .u64 alien_xf_rmsnorm_dw_v8_param_2,\n" \
    "  .param .u64 alien_xf_rmsnorm_dw_v8_param_3,\n" \
    "  .param .u32 alien_xf_rmsnorm_dw_v8_param_4,\n" \
    "  .param .u32 alien_xf_rmsnorm_dw_v8_param_5,\n" \
    "  .param .u32 alien_xf_rmsnorm_dw_v8_param_6,\n" \
    "  .param .u32 alien_xf_rmsnorm_dw_v8_param_7\n" \
    ")\n" \
    "{\n" \
    "  .reg .pred   %p<17>;\n" \
    "  .reg .f32   %f<323>;\n" \
    "  .reg .b32   %r<291>;\n" \
    "  .reg .b64   %rd<39>;\n" \
    "  // demoted variable\n" \
    "  .shared .align 4 .b8 _ZZ22alien_xf_rmsnorm_dw_v8E4part[8320];\n" \
    "\n" \
    "  ld.param.u64   %rd13, [alien_xf_rmsnorm_dw_v8_param_0];\n" \
    "  ld.param.u64   %rd14, [alien_xf_rmsnorm_dw_v8_param_1];\n" \
    "  ld.param.u64   %rd15, [alien_xf_rmsnorm_dw_v8_param_2];\n" \
    "  ld.param.u64   %rd12, [alien_xf_rmsnorm_dw_v8_param_3];\n" \
    "  ld.param.u32   %r13, [alien_xf_rmsnorm_dw_v8_param_4];\n" \
    "  ld.param.u32   %r14, [alien_xf_rmsnorm_dw_v8_param_5];\n" \
    "  ld.param.u32   %r15, [alien_xf_rmsnorm_dw_v8_param_6];\n" \
    "  ld.param.u32   %r16, [alien_xf_rmsnorm_dw_v8_param_7];\n" \
    "  cvta.to.global.u64   %rd1, %rd14;\n" \
    "  cvta.to.global.u64   %rd2, %rd13;\n" \
    "  cvta.to.global.u64   %rd3, %rd15;\n" \
    "  // begin inline asm\n" \
    "  mov.u32 %r17, %ctaid.x;\n" \
    "  // end inline asm\n" \
    "  shl.b32   %r23, %r17, 5;\n" \
    "  // begin inline asm\n" \
    "  mov.u32 %r20, %tid.x;\n" \
    "  // end inline asm\n" \
    "  add.s32   %r24, %r20, %r23;\n" \
    "  shl.b32   %r1, %r24, 3;\n" \
    "  setp.ge.s32   %p1, %r1, %r14;\n" \
    "  mov.f32   %f307, 0f00000000;\n" \
    "  mov.f32   %f308, 0f00000000;\n" \
    "  mov.f32   %f309, 0f00000000;\n" \
    "  mov.f32   %f310, 0f00000000;\n" \
    "  mov.f32   %f311, 0f00000000;\n" \
    "  mov.f32   %f312, 0f00000000;\n" \
    "  mov.f32   %f313, 0f00000000;\n" \
    "  mov.f32   %f314, 0f00000000;\n" \
    "  @%p1 bra   $L__BB2_19;\n" \
    "\n" \
    "  // begin inline asm\n" \
    "  mov.u32 %r26, %ctaid.y;\n" \
    "  // end inline asm\n" \
    "  mul.lo.s32   %r31, %r26, %r15;\n" \
    "  add.s32   %r32, %r31, %r15;\n" \
    "  min.s32   %r2, %r32, %r13;\n" \
    "  // begin inline asm\n" \
    "  mov.u32 %r29, %tid.y;\n" \
    "  // end inline asm\n" \
    "  add.s32   %r287, %r29, %r31;\n" \
    "  setp.ge.s32   %p2, %r287, %r2;\n" \
    "  @%p2 bra   $L__BB2_19;\n" \
    "\n" \
    "  cvt.s64.s32   %rd4, %r14;\n" \
    "  cvt.s64.s32   %rd5, %r1;\n" \
    "  and.b32    %r33, %r16, 1;\n" \
    "  setp.eq.b32   %p3, %r33, 1;\n" \
    "  mov.pred   %p4, 0;\n" \
    "  xor.pred    %p5, %p3, %p4;\n" \
    "  not.pred   %p6, %p5;\n" \
    "  and.b32    %r4, %r16, 2;\n" \
    "  mov.f32   %f307, 0f00000000;\n" \
    "  @%p6 bra   $L__BB2_11;\n" \
    "  bra.uni   $L__BB2_3;\n" \
    "\n" \
    "$L__BB2_11:\n" \
    "  // begin inline asm\n" \
    "  mov.u32 %r86, %ntid.y;\n" \
    "  // end inline asm\n" \
    "  mov.f32   %f308, %f307;\n" \
    "  mov.f32   %f309, %f307;\n" \
    "  mov.f32   %f310, %f307;\n" \
    "  mov.f32   %f311, %f307;\n" \
    "  mov.f32   %f312, %f307;\n" \
    "  mov.f32   %f313, %f307;\n" \
    "  mov.f32   %f314, %f307;\n" \
    "\n" \
    "$L__BB2_12:\n" \
    "  cvt.s64.s32   %rd23, %r287;\n" \
    "  mul.lo.s64   %rd24, %rd23, %rd4;\n" \
    "  add.s64   %rd25, %rd24, %rd5;\n" \
    "  mul.wide.s32   %rd26, %r287, 4;\n" \
    "  add.s64   %rd27, %rd3, %rd26;\n" \
    "  ld.global.f32   %f58, [%rd27];\n" \
    "  shl.b64   %rd28, %rd25, 2;\n" \
    "  add.s64   %rd9, %rd2, %rd28;\n" \
    "  ld.global.v4.f32   {%f203, %f204, %f205, %f206}, [%rd9];\n" \
    "  shl.b64   %rd29, %rd25, 1;\n" \
    "  add.s64   %rd10, %rd1, %rd29;\n" \
    "  add.s64   %rd11, %rd1, %rd28;\n" \
    "  setp.eq.s32   %p10, %r4, 0;\n" \
    "  @%p10 bra   $L__BB2_14;\n" \
    "  bra.uni   $L__BB2_13;\n" \
    "\n" \
    "$L__BB2_14:\n" \
    "  ld.global.v4.f32   {%f302, %f301, %f300, %f299}, [%rd11];\n" \
    "  bra.uni   $L__BB2_15;\n" \
    "\n" \
    "$L__BB2_13:\n" \
    "  ld.global.v2.u32   {%r73, %r74}, [%rd10];\n" \
    "  shl.b32   %r69, %r73, 16;\n" \
    "  // begin inline asm\n" \
    "  mov.b32 %f302, %r69;\n" \
    "  // end inline asm\n" \
    "  and.b32    %r70, %r73, -65536;\n" \
    "  // begin inline asm\n" \
    "  mov.b32 %f301, %r70;\n" \
    "  // end inline asm\n" \
    "  shl.b32   %r71, %r74, 16;\n" \
    "  // begin inline asm\n" \
    "  mov.b32 %f300, %r71;\n" \
    "  // end inline asm\n" \
    "  and.b32    %r72, %r74, -65536;\n" \
    "  // begin inline asm\n" \
    "  mov.b32 %f299, %r72;\n" \
    "  // end inline asm\n" \
    "\n" \
    "$L__BB2_15:\n" \
    "  mul.f32   %f215, %f203, %f302;\n" \
    "  fma.rn.f32   %f314, %f58, %f215, %f314;\n" \
    "  mul.f32   %f216, %f204, %f301;\n" \
    "  fma.rn.f32   %f313, %f58, %f216, %f313;\n" \
    "  mul.f32   %f217, %f205, %f300;\n" \
    "  fma.rn.f32   %f312, %f58, %f217, %f312;\n" \
    "  mul.f32   %f218, %f206, %f299;\n" \
    "  fma.rn.f32   %f311, %f58, %f218, %f311;\n" \
    "  ld.global.v4.f32   {%f219, %f220, %f221, %f222}, [%rd9+16];\n" \
    "  @%p10 bra   $L__BB2_17;\n" \
    "  bra.uni   $L__BB2_16;\n" \
    "\n" \
    "$L__BB2_17:\n" \
    "  ld.global.v4.f32   {%f306, %f305, %f304, %f303}, [%rd11+16];\n" \
    "  bra.uni   $L__BB2_18;\n" \
    "\n" \
    "$L__BB2_16:\n" \
    "  ld.global.v2.u32   {%r81, %r82}, [%rd10+8];\n" \
    "  shl.b32   %r77, %r81, 16;\n" \
    "  // begin inline asm\n" \
    "  mov.b32 %f306, %r77;\n" \
    "  // end inline asm\n" \
    "  and.b32    %r78, %r81, -65536;\n" \
    "  // begin inline asm\n" \
    "  mov.b32 %f305, %r78;\n" \
    "  // end inline asm\n" \
    "  shl.b32   %r79, %r82, 16;\n" \
    "  // begin inline asm\n" \
    "  mov.b32 %f304, %r79;\n" \
    "  // end inline asm\n" \
    "  and.b32    %r80, %r82, -65536;\n" \
    "  // begin inline asm\n" \
    "  mov.b32 %f303, %r80;\n" \
    "  // end inline asm\n" \
    "\n" \
    "$L__BB2_18:\n" \
    "  mul.f32   %f231, %f219, %f306;\n" \
    "  fma.rn.f32   %f310, %f58, %f231, %f310;\n" \
    "  mul.f32   %f232, %f220, %f305;\n" \
    "  fma.rn.f32   %f309, %f58, %f232, %f309;\n" \
    "  mul.f32   %f233, %f221, %f304;\n" \
    "  fma.rn.f32   %f308, %f58, %f233, %f308;\n" \
    "  mul.f32   %f234, %f222, %f303;\n" \
    "  fma.rn.f32   %f307, %f58, %f234, %f307;\n" \
    "  add.s32   %r287, %r86, %r287;\n" \
    "  setp.lt.s32   %p12, %r287, %r2;\n" \
    "  @%p12 bra   $L__BB2_12;\n" \
    "  bra.uni   $L__BB2_19;\n" \
    "\n" \
    "$L__BB2_3:\n" \
    "  // begin inline asm\n" \
    "  mov.u32 %r67, %ntid.y;\n" \
    "  // end inline asm\n" \
    "  mov.f32   %f308, %f307;\n" \
    "  mov.f32   %f309, %f307;\n" \
    "  mov.f32   %f310, %f307;\n" \
    "  mov.f32   %f311, %f307;\n" \
    "  mov.f32   %f312, %f307;\n" \
    "  mov.f32   %f313, %f307;\n" \
    "  mov.f32   %f314, %f307;\n" \
    "\n" \
    "$L__BB2_4:\n" \
    "  cvt.s64.s32   %rd16, %r287;\n" \
    "  mul.lo.s64   %rd17, %rd16, %rd4;\n" \
    "  add.s64   %rd18, %rd17, %rd5;\n" \
    "  mul.wide.s32   %rd19, %r287, 4;\n" \
    "  add.s64   %rd20, %rd3, %rd19;\n" \
    "  ld.global.f32   %f9, [%rd20];\n" \
    "  shl.b64   %rd21, %rd18, 1;\n" \
    "  add.s64   %rd6, %rd2, %rd21;\n" \
    "  ld.global.v2.u32   {%r38, %r39}, [%rd6];\n" \
    "  shl.b32   %r34, %r38, 16;\n" \
    "  // begin inline asm\n" \
    "  mov.b32 %f163, %r34;\n" \
    "  // end inline asm\n" \
    "  and.b32    %r35, %r38, -65536;\n" \
    "  // begin inline asm\n" \
    "  mov.b32 %f164, %r35;\n" \
    "  // end inline asm\n" \
    "  shl.b32   %r36, %r39, 16;\n" \
    "  // begin inline asm\n" \
    "  mov.b32 %f165, %r36;\n" \
    "  // end inline asm\n" \
    "  and.b32    %r37, %r39, -65536;\n" \
    "  // begin inline asm\n" \
    "  mov.b32 %f166, %r37;\n" \
    "  // end inline asm\n" \
    "  add.s64   %rd7, %rd1, %rd21;\n" \
    "  shl.b64   %rd22, %rd18, 2;\n" \
    "  add.s64   %rd8, %rd1, %rd22;\n" \
    "  setp.eq.s32   %p7, %r4, 0;\n" \
    "  @%p7 bra   $L__BB2_6;\n" \
    "  bra.uni   $L__BB2_5;\n" \
    "\n" \
    "$L__BB2_6:\n" \
    "  ld.global.v4.f32   {%f286, %f285, %f284, %f283}, [%rd8];\n" \
    "  bra.uni   $L__BB2_7;\n" \
    "\n" \
    "$L__BB2_5:\n" \
    "  ld.global.v2.u32   {%r46, %r47}, [%rd7];\n" \
    "  shl.b32   %r42, %r46, 16;\n" \
    "  // begin inline asm\n" \
    "  mov.b32 %f286, %r42;\n" \
    "  // end inline asm\n" \
    "  and.b32    %r43, %r46, -65536;\n" \
    "  // begin inline asm\n" \
    "  mov.b32 %f285, %r43;\n" \
    "  // end inline asm\n" \
    "  shl.b32   %r44, %r47, 16;\n" \
    "  // begin inline asm\n" \
    "  mov.b32 %f284, %r44;\n" \
    "  // end inline asm\n" \
    "  and.b32    %r45, %r47, -65536;\n" \
    "  // begin inline asm\n" \
    "  mov.b32 %f283, %r45;\n" \
    "  // end inline asm\n" \
    "\n" \
    "$L__BB2_7:\n" \
    "  mul.f32   %f179, %f163, %f286;\n" \
    "  fma.rn.f32   %f314, %f9, %f179, %f314;\n" \
    "  mul.f32   %f180, %f164, %f285;\n" \
    "  fma.rn.f32   %f313, %f9, %f180, %f313;\n" \
    "  mul.f32   %f181, %f165, %f284;\n" \
    "  fma.rn.f32   %f312, %f9, %f181, %f312;\n" \
    "  mul.f32   %f182, %f166, %f283;\n" \
    "  fma.rn.f32   %f311, %f9, %f182, %f311;\n" \
    "  ld.global.v2.u32   {%r54, %r55}, [%rd6+8];\n" \
    "  shl.b32   %r50, %r54, 16;\n" \
    "  // begin inline asm\n" \
    "  mov.b32 %f175, %r50;\n" \
    "  // end inline asm\n" \
    "  and.b32    %r51, %r54, -65536;\n" \
    "  // begin inline asm\n" \
    "  mov.b32 %f176, %r51;\n" \
    "  // end inline asm\n" \
    "  shl.b32   %r52, %r55, 16;\n" \
    "  // begin inline asm\n" \
    "  mov.b32 %f177, %r52;\n" \
    "  // end inline asm\n" \
    "  and.b32    %r53, %r55, -65536;\n" \
    "  // begin inline asm\n" \
    "  mov.b32 %f178, %r53;\n" \
    "  // end inline asm\n" \
    "  @%p7 bra   $L__BB2_9;\n" \
    "  bra.uni   $L__BB2_8;\n" \
    "\n" \
    "$L__BB2_9:\n" \
    "  ld.global.v4.f32   {%f290, %f289, %f288, %f287}, [%rd8+16];\n" \
    "  bra.uni   $L__BB2_10;\n" \
    "\n" \
    "$L__BB2_8:\n" \
    "  ld.global.v2.u32   {%r62, %r63}, [%rd7+8];\n" \
    "  shl.b32   %r58, %r62, 16;\n" \
    "  // begin inline asm\n" \
    "  mov.b32 %f290, %r58;\n" \
    "  // end inline asm\n" \
    "  and.b32    %r59, %r62, -65536;\n" \
    "  // begin inline asm\n" \
    "  mov.b32 %f289, %r59;\n" \
    "  // end inline asm\n" \
    "  shl.b32   %r60, %r63, 16;\n" \
    "  // begin inline asm\n" \
    "  mov.b32 %f288, %r60;\n" \
    "  // end inline asm\n" \
    "  and.b32    %r61, %r63, -65536;\n" \
    "  // begin inline asm\n" \
    "  mov.b32 %f287, %r61;\n" \
    "  // end inline asm\n" \
    "\n" \
    "$L__BB2_10:\n" \
    "  mul.f32   %f191, %f175, %f290;\n" \
    "  fma.rn.f32   %f310, %f9, %f191, %f310;\n" \
    "  mul.f32   %f192, %f176, %f289;\n" \
    "  fma.rn.f32   %f309, %f9, %f192, %f309;\n" \
    "  mul.f32   %f193, %f177, %f288;\n" \
    "  fma.rn.f32   %f308, %f9, %f193, %f308;\n" \
    "  mul.f32   %f194, %f178, %f287;\n" \
    "  fma.rn.f32   %f307, %f9, %f194, %f307;\n" \
    "  add.s32   %r287, %r67, %r287;\n" \
    "  setp.lt.s32   %p9, %r287, %r2;\n" \
    "  @%p9 bra   $L__BB2_4;\n" \
    "\n" \
    "$L__BB2_19:\n" \
    "  // begin inline asm\n" \
    "  mov.u32 %r89, %tid.y;\n" \
    "  // end inline asm\n" \
    "  // begin inline asm\n" \
    "  mov.u32 %r91, %tid.x;\n" \
    "  // end inline asm\n" \
    "  mov.u32   %r139, _ZZ22alien_xf_rmsnorm_dw_v8E4part;\n" \
    "  mad.lo.s32   %r140, %r89, 1040, %r139;\n" \
    "  shl.b32   %r141, %r91, 5;\n" \
    "  add.s32   %r142, %r140, %r141;\n" \
    "  st.shared.f32   [%r142], %f314;\n" \
    "  // begin inline asm\n" \
    "  mov.u32 %r95, %tid.y;\n" \
    "  // end inline asm\n" \
    "  // begin inline asm\n" \
    "  mov.u32 %r97, %tid.x;\n" \
    "  // end inline asm\n" \
    "  mad.lo.s32   %r143, %r95, 1040, %r139;\n" \
    "  shl.b32   %r144, %r97, 5;\n" \
    "  add.s32   %r145, %r143, %r144;\n" \
    "  st.shared.f32   [%r145+4], %f313;\n" \
    "  // begin inline asm\n" \
    "  mov.u32 %r101, %tid.y;\n" \
    "  // end inline asm\n" \
    "  // begin inline asm\n" \
    "  mov.u32 %r103, %tid.x;\n" \
    "  // end inline asm\n" \
    "  mad.lo.s32   %r146, %r101, 1040, %r139;\n" \
    "  shl.b32   %r147, %r103, 5;\n" \
    "  add.s32   %r148, %r146, %r147;\n" \
    "  st.shared.f32   [%r148+8], %f312;\n" \
    "  // begin inline asm\n" \
    "  mov.u32 %r107, %tid.y;\n" \
    "  // end inline asm\n" \
    "  // begin inline asm\n" \
    "  mov.u32 %r109, %tid.x;\n" \
    "  // end inline asm\n" \
    "  mad.lo.s32   %r149, %r107, 1040, %r139;\n" \
    "  shl.b32   %r150, %r109, 5;\n" \
    "  add.s32   %r151, %r149, %r150;\n" \
    "  st.shared.f32   [%r151+12], %f311;\n" \
    "  // begin inline asm\n" \
    "  mov.u32 %r113, %tid.y;\n" \
    "  // end inline asm\n" \
    "  // begin inline asm\n" \
    "  mov.u32 %r115, %tid.x;\n" \
    "  // end inline asm\n" \
    "  mad.lo.s32   %r152, %r113, 1040, %r139;\n" \
    "  shl.b32   %r153, %r115, 5;\n" \
    "  add.s32   %r154, %r152, %r153;\n" \
    "  st.shared.f32   [%r154+16], %f310;\n" \
    "  // begin inline asm\n" \
    "  mov.u32 %r119, %tid.y;\n" \
    "  // end inline asm\n" \
    "  // begin inline asm\n" \
    "  mov.u32 %r121, %tid.x;\n" \
    "  // end inline asm\n" \
    "  mad.lo.s32   %r155, %r119, 1040, %r139;\n" \
    "  shl.b32   %r156, %r121, 5;\n" \
    "  add.s32   %r157, %r155, %r156;\n" \
    "  st.shared.f32   [%r157+20], %f309;\n" \
    "  // begin inline asm\n" \
    "  mov.u32 %r125, %tid.y;\n" \
    "  // end inline asm\n" \
    "  // begin inline asm\n" \
    "  mov.u32 %r127, %tid.x;\n" \
    "  // end inline asm\n" \
    "  mad.lo.s32   %r158, %r125, 1040, %r139;\n" \
    "  shl.b32   %r159, %r127, 5;\n" \
    "  add.s32   %r160, %r158, %r159;\n" \
    "  st.shared.f32   [%r160+24], %f308;\n" \
    "  // begin inline asm\n" \
    "  mov.u32 %r131, %tid.y;\n" \
    "  // end inline asm\n" \
    "  // begin inline asm\n" \
    "  mov.u32 %r133, %tid.x;\n" \
    "  // end inline asm\n" \
    "  mad.lo.s32   %r161, %r131, 1040, %r139;\n" \
    "  shl.b32   %r162, %r133, 5;\n" \
    "  add.s32   %r163, %r161, %r162;\n" \
    "  st.shared.f32   [%r163+28], %f307;\n" \
    "  bar.sync   0;\n" \
    "  // begin inline asm\n" \
    "  mov.u32 %r137, %tid.y;\n" \
    "  // end inline asm\n" \
    "  setp.ne.s32   %p13, %r137, 0;\n" \
    "  or.pred    %p15, %p1, %p13;\n" \
    "  @%p15 bra   $L__BB2_24;\n" \
    "\n" \
    "  // begin inline asm\n" \
    "  mov.u32 %r164, %tid.x;\n" \
    "  // end inline asm\n" \
    "  shl.b32   %r190, %r164, 5;\n" \
    "  add.s32   %r192, %r139, %r190;\n" \
    "  ld.shared.f32   %f322, [%r192];\n" \
    "  // begin inline asm\n" \
    "  mov.u32 %r167, %tid.x;\n" \
    "  // end inline asm\n" \
    "  shl.b32   %r193, %r167, 5;\n" \
    "  add.s32   %r194, %r139, %r193;\n" \
    "  ld.shared.f32   %f321, [%r194+4];\n" \
    "  // begin inline asm\n" \
    "  mov.u32 %r170, %tid.x;\n" \
    "  // end inline asm\n" \
    "  shl.b32   %r195, %r170, 5;\n" \
    "  add.s32   %r196, %r139, %r195;\n" \
    "  ld.shared.f32   %f320, [%r196+8];\n" \
    "  // begin inline asm\n" \
    "  mov.u32 %r173, %tid.x;\n" \
    "  // end inline asm\n" \
    "  shl.b32   %r197, %r173, 5;\n" \
    "  add.s32   %r198, %r139, %r197;\n" \
    "  ld.shared.f32   %f319, [%r198+12];\n" \
    "  // begin inline asm\n" \
    "  mov.u32 %r176, %tid.x;\n" \
    "  // end inline asm\n" \
    "  shl.b32   %r199, %r176, 5;\n" \
    "  add.s32   %r200, %r139, %r199;\n" \
    "  ld.shared.f32   %f318, [%r200+16];\n" \
    "  // begin inline asm\n" \
    "  mov.u32 %r179, %tid.x;\n" \
    "  // end inline asm\n" \
    "  shl.b32   %r201, %r179, 5;\n" \
    "  add.s32   %r202, %r139, %r201;\n" \
    "  ld.shared.f32   %f317, [%r202+20];\n" \
    "  // begin inline asm\n" \
    "  mov.u32 %r182, %tid.x;\n" \
    "  // end inline asm\n" \
    "  shl.b32   %r203, %r182, 5;\n" \
    "  add.s32   %r204, %r139, %r203;\n" \
    "  ld.shared.f32   %f316, [%r204+24];\n" \
    "  // begin inline asm\n" \
    "  mov.u32 %r185, %tid.x;\n" \
    "  // end inline asm\n" \
    "  shl.b32   %r205, %r185, 5;\n" \
    "  add.s32   %r206, %r139, %r205;\n" \
    "  ld.shared.f32   %f315, [%r206+28];\n" \
    "  add.s32   %r290, %r139, 1056;\n" \
    "  mov.u32   %r289, 1056;\n" \
    "  bra.uni   $L__BB2_21;\n" \
    "\n" \
    "$L__BB2_22:\n" \
    "  ld.shared.f32   %f243, [%r232+1024];\n" \
    "  add.f32   %f322, %f243, %f123;\n" \
    "  ld.shared.f32   %f244, [%r232+1028];\n" \
    "  add.f32   %f321, %f244, %f124;\n" \
    "  ld.shared.f32   %f245, [%r232+1032];\n" \
    "  add.f32   %f320, %f245, %f125;\n" \
    "  ld.shared.f32   %f246, [%r232+1036];\n" \
    "  add.f32   %f319, %f246, %f126;\n" \
    "  ld.shared.f32   %f247, [%r232+1040];\n" \
    "  add.f32   %f318, %f247, %f127;\n" \
    "  ld.shared.f32   %f248, [%r232+1044];\n" \
    "  add.f32   %f317, %f248, %f128;\n" \
    "  ld.shared.f32   %f249, [%r232+1048];\n" \
    "  add.f32   %f316, %f249, %f129;\n" \
    "  ld.shared.f32   %f250, [%r232+1052];\n" \
    "  add.f32   %f315, %f250, %f130;\n" \
    "  add.s32   %r290, %r290, 2080;\n" \
    "  add.s32   %r289, %r289, 2080;\n" \
    "\n" \
    "$L__BB2_21:\n" \
    "  add.s32   %r232, %r290, %r190;\n" \
    "  ld.shared.f32   %f235, [%r232+-16];\n" \
    "  add.f32   %f123, %f235, %f322;\n" \
    "  ld.shared.f32   %f236, [%r232+-12];\n" \
    "  add.f32   %f124, %f236, %f321;\n" \
    "  ld.shared.f32   %f237, [%r232+-8];\n" \
    "  add.f32   %f125, %f237, %f320;\n" \
    "  ld.shared.f32   %f238, [%r232+-4];\n" \
    "  add.f32   %f126, %f238, %f319;\n" \
    "  ld.shared.f32   %f239, [%r232];\n" \
    "  add.f32   %f127, %f239, %f318;\n" \
    "  ld.shared.f32   %f240, [%r232+4];\n" \
    "  add.f32   %f128, %f240, %f317;\n" \
    "  ld.shared.f32   %f241, [%r232+8];\n" \
    "  add.f32   %f129, %f241, %f316;\n" \
    "  ld.shared.f32   %f242, [%r232+12];\n" \
    "  add.f32   %f130, %f242, %f315;\n" \
    "  setp.eq.s32   %p16, %r289, 7296;\n" \
    "  @%p16 bra   $L__BB2_23;\n" \
    "  bra.uni   $L__BB2_22;\n" \
    "\n" \
    "$L__BB2_23:\n" \
    "  mul.wide.s32   %rd38, %r1, 4;\n" \
    "  add.s64   %rd30, %rd12, %rd38;\n" \
    "  // begin inline asm\n" \
    "  atom.add.f32 %f251, [%rd30], %f123;\n" \
    "  // end inline asm\n" \
    "  add.s64   %rd31, %rd30, 4;\n" \
    "  // begin inline asm\n" \
    "  atom.add.f32 %f253, [%rd31], %f124;\n" \
    "  // end inline asm\n" \
    "  add.s64   %rd32, %rd30, 8;\n" \
    "  // begin inline asm\n" \
    "  atom.add.f32 %f255, [%rd32], %f125;\n" \
    "  // end inline asm\n" \
    "  add.s64   %rd33, %rd30, 12;\n" \
    "  // begin inline asm\n" \
    "  atom.add.f32 %f257, [%rd33], %f126;\n" \
    "  // end inline asm\n" \
    "  add.s64   %rd34, %rd30, 16;\n" \
    "  // begin inline asm\n" \
    "  atom.add.f32 %f259, [%rd34], %f127;\n" \
    "  // end inline asm\n" \
    "  add.s64   %rd35, %rd30, 20;\n" \
    "  // begin inline asm\n" \
    "  atom.add.f32 %f261, [%rd35], %f128;\n" \
    "  // end inline asm\n" \
    "  add.s64   %rd36, %rd30, 24;\n" \
    "  // begin inline asm\n" \
    "  atom.add.f32 %f263, [%rd36], %f129;\n" \
    "  // end inline asm\n" \
    "  add.s64   %rd37, %rd30, 28;\n" \
    "  // begin inline asm\n" \
    "  atom.add.f32 %f265, [%rd37], %f130;\n" \
    "  // end inline asm\n" \
    "\n" \
    "$L__BB2_24:\n" \
    "  ret;\n" \
    "\n" \
    "}\n"
static const char RT_CUDA_XFORM_PTX[] =
    ".version 7.0\n"
    ".target sm_80\n"
    ".address_size 64\n"
    ".extern .shared .align 16 .b8 dsh[];\n"
    ".extern .shared .align 16 .b8 sm[];\n"
    ".func _Z12attn_unstagePKfPvxiiiiiiii(\n"
    "  .param .b64 _Z12attn_unstagePKfPvxiiiiiiii_param_0,\n"
    "  .param .b64 _Z12attn_unstagePKfPvxiiiiiiii_param_1,\n"
    "  .param .b64 _Z12attn_unstagePKfPvxiiiiiiii_param_2,\n"
    "  .param .b32 _Z12attn_unstagePKfPvxiiiiiiii_param_3,\n"
    "  .param .b32 _Z12attn_unstagePKfPvxiiiiiiii_param_4,\n"
    "  .param .b32 _Z12attn_unstagePKfPvxiiiiiiii_param_5,\n"
    "  .param .b32 _Z12attn_unstagePKfPvxiiiiiiii_param_6,\n"
    "  .param .b32 _Z12attn_unstagePKfPvxiiiiiiii_param_7,\n"
    "  .param .b32 _Z12attn_unstagePKfPvxiiiiiiii_param_8,\n"
    "  .param .b32 _Z12attn_unstagePKfPvxiiiiiiii_param_9\n"
    ")\n"
    "{\n"
    "  .reg .pred   %p<7>;\n"
    "  .reg .b16   %rs<2>;\n"
    "  .reg .f32   %f<3>;\n"
    "  .reg .b32   %r<32>;\n"
    "  .reg .b64   %rd<21>;\n"
    "  ld.param.u64   %rd6, [_Z12attn_unstagePKfPvxiiiiiiii_param_0];\n"
    "  ld.param.u64   %rd8, [_Z12attn_unstagePKfPvxiiiiiiii_param_1];\n"
    "  ld.param.u64   %rd7, [_Z12attn_unstagePKfPvxiiiiiiii_param_2];\n"
    "  ld.param.u32   %r7, [_Z12attn_unstagePKfPvxiiiiiiii_param_3];\n"
    "  ld.param.u32   %r8, [_Z12attn_unstagePKfPvxiiiiiiii_param_4];\n"
    "  ld.param.u32   %r9, [_Z12attn_unstagePKfPvxiiiiiiii_param_5];\n"
    "  ld.param.u32   %r10, [_Z12attn_unstagePKfPvxiiiiiiii_param_6];\n"
    "  ld.param.u32   %r11, [_Z12attn_unstagePKfPvxiiiiiiii_param_7];\n"
    "  ld.param.u32   %r12, [_Z12attn_unstagePKfPvxiiiiiiii_param_8];\n"
    "  ld.param.u32   %r13, [_Z12attn_unstagePKfPvxiiiiiiii_param_9];\n"
    "  cvta.to.global.u64   %rd1, %rd8;\n"
    "  mov.u32 %r31, %tid.x;\n"
    "  setp.gt.s32   %p1, %r31, 1023;\n"
    "  @%p1 bra   $L__BB0_7;\n"
    "  setp.eq.s32   %p2, %r9, 0;\n"
    "  mul.wide.s32   %rd2, %r10, %r8;\n"
    "  mul.wide.s32   %rd3, %r12, 32;\n"
    "  mul.wide.s32   %rd9, %r11, 32;\n"
    "  selp.b64   %rd4, %rd7, %rd9, %p2;\n"
    "  { .reg .b64 %tmp;\n"
    "    cvta.to.shared.u64   %tmp, %rd6;\n"
    "    cvt.u32.u64   %r2, %tmp; }\n"
    "  mov.u32 %r28, %ntid.x;\n"
    "$L__BB0_2:\n"
    "  shr.s32   %r17, %r31, 31;\n"
    "  shr.u32   %r18, %r17, 27;\n"
    "  add.s32   %r19, %r31, %r18;\n"
    "  shr.s32   %r4, %r19, 5;\n"
    "  add.s32   %r5, %r4, %r7;\n"
    "  setp.ge.s32   %p3, %r5, %r8;\n"
    "  @%p3 bra   $L__BB0_6;\n"
    "  and.b32    %r23, %r19, -32;\n"
    "  sub.s32   %r24, %r31, %r23;\n"
    "  setp.eq.s32   %p4, %r13, 0;\n"
    "  cvt.s64.s32   %rd10, %r5;\n"
    "  mul.wide.s32   %rd11, %r5, 32;\n"
    "  add.s64   %rd12, %rd2, %rd10;\n"
    "  mul.lo.s64   %rd13, %rd3, %rd12;\n"
    "  selp.b64   %rd14, %rd11, %rd13, %p2;\n"
    "  cvt.s64.s32   %rd15, %r24;\n"
    "  add.s64   %rd16, %rd14, %rd15;\n"
    "  add.s64   %rd5, %rd16, %rd4;\n"
    "  mad.lo.s32   %r25, %r4, 36, %r24;\n"
    "  shl.b32   %r26, %r25, 2;\n"
    "  add.s32   %r27, %r2, %r26;\n"
    "  ld.shared.f32   %f1, [%r27];\n"
    "  @%p4 bra   $L__BB0_5;\n"
    "  cvt.rn.bf16.f32 %rs1, %f1;\n"
    "  shl.b64   %rd17, %rd5, 1;\n"
    "  add.s64   %rd18, %rd1, %rd17;\n"
    "  st.global.u16   [%rd18], %rs1;\n"
    "  bra.uni   $L__BB0_6;\n"
    "$L__BB0_5:\n"
    "  shl.b64   %rd19, %rd5, 2;\n"
    "  add.s64   %rd20, %rd1, %rd19;\n"
    "  st.global.f32   [%rd20], %f1;\n"
    "$L__BB0_6:\n"
    "  add.s32   %r31, %r28, %r31;\n"
    "  setp.lt.s32   %p6, %r31, 1024;\n"
    "  @%p6 bra   $L__BB0_2;\n"
    "$L__BB0_7:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry alien_xf_norm_fwd(\n"
    "  .param .u64 alien_xf_norm_fwd_param_0,\n"
    "  .param .u64 alien_xf_norm_fwd_param_1,\n"
    "  .param .u64 alien_xf_norm_fwd_param_2,\n"
    "  .param .u64 alien_xf_norm_fwd_param_3,\n"
    "  .param .u64 alien_xf_norm_fwd_param_4,\n"
    "  .param .u64 alien_xf_norm_fwd_param_5,\n"
    "  .param .u64 alien_xf_norm_fwd_param_6,\n"
    "  .param .u64 alien_xf_norm_fwd_param_7,\n"
    "  .param .u32 alien_xf_norm_fwd_param_8,\n"
    "  .param .u32 alien_xf_norm_fwd_param_9,\n"
    "  .param .f32 alien_xf_norm_fwd_param_10,\n"
    "  .param .u32 alien_xf_norm_fwd_param_11,\n"
    "  .param .u32 alien_xf_norm_fwd_param_12\n"
    ")\n"
    "{\n"
    "  .reg .pred   %p<183>;\n"
    "  .reg .b16   %rs<25>;\n"
    "  .reg .f32   %f<534>;\n"
    "  .reg .b32   %r<526>;\n"
    "  .reg .b64   %rd<342>;\n"
    "  .shared .align 4 .b8 _ZZ17alien_xf_norm_fwdE2sh[4096];\n"
    "  ld.param.u64   %rd48, [alien_xf_norm_fwd_param_0];\n"
    "  ld.param.u64   %rd42, [alien_xf_norm_fwd_param_1];\n"
    "  ld.param.u64   %rd43, [alien_xf_norm_fwd_param_2];\n"
    "  ld.param.u64   %rd44, [alien_xf_norm_fwd_param_3];\n"
    "  ld.param.u64   %rd45, [alien_xf_norm_fwd_param_4];\n"
    "  ld.param.u64   %rd46, [alien_xf_norm_fwd_param_5];\n"
    "  ld.param.u64   %rd49, [alien_xf_norm_fwd_param_6];\n"
    "  ld.param.u32   %r40, [alien_xf_norm_fwd_param_8];\n"
    "  ld.param.u32   %r41, [alien_xf_norm_fwd_param_9];\n"
    "  ld.param.u32   %r42, [alien_xf_norm_fwd_param_11];\n"
    "  cvta.to.global.u64   %rd1, %rd45;\n"
    "  cvta.to.global.u64   %rd2, %rd44;\n"
    "  cvta.to.global.u64   %rd3, %rd46;\n"
    "  cvta.to.global.u64   %rd4, %rd43;\n"
    "  cvta.to.global.u64   %rd5, %rd42;\n"
    "  cvta.to.global.u64   %rd6, %rd48;\n"
    "  cvta.to.global.u64   %rd7, %rd49;\n"
    "  mov.u32 %r44, %ctaid.x;\n"
    "  mov.u32 %r48, %ntid.y;\n"
    "  mov.u32 %r51, %tid.y;\n"
    "  mad.lo.s32   %r59, %r48, %r44, %r51;\n"
    "  setp.ge.s32   %p1, %r59, %r40;\n"
    "  cvt.s64.s32   %rd8, %r59;\n"
    "  mul.wide.s32   %rd9, %r59, %r41;\n"
    "  and.b32    %r1, %r42, 1;\n"
    "  and.b32    %r2, %r42, 2;\n"
    "  and.b32    %r3, %r42, 4;\n"
    "  and.b32    %r4, %r42, 32;\n"
    "  and.b32    %r5, %r42, 8;\n"
    "  and.b32    %r6, %r42, 16;\n"
    "  mov.u32 %r53, %tid.x;\n"
    "  setp.ge.s32   %p2, %r53, %r41;\n"
    "  mov.f32   %f463, 0f00000000;\n"
    "  mov.f32   %f462, 0f3F800000;\n"
    "  or.pred    %p3, %p1, %p2;\n"
    "  mov.f32   %f458, %f463;\n"
    "  @%p3 bra   $L__BB1_26;\n"
    "  setp.eq.s32   %p4, %r1, 0;\n"
    "  cvt.s64.s32   %rd10, %r53;\n"
    "  add.s64   %rd11, %rd9, %rd10;\n"
    "  @%p4 bra   $L__BB1_3;\n"
    "  bra.uni   $L__BB1_2;\n"
    "$L__BB1_3:\n"
    "  shl.b64   %rd52, %rd11, 2;\n"
    "  add.s64   %rd53, %rd6, %rd52;\n"
    "  ld.global.f32   %f458, [%rd53];\n"
    "  bra.uni   $L__BB1_4;\n"
    "$L__BB1_2:\n"
    "  shl.b64   %rd50, %rd11, 1;\n"
    "  add.s64   %rd51, %rd6, %rd50;\n"
    "  ld.global.u16   %r61, [%rd51];\n"
    "  shl.b32   %r60, %r61, 16;\n"
    "  mov.b32 %f458, %r60;\n"
    "$L__BB1_4:\n"
    "  setp.eq.s64   %p5, %rd42, 0;\n"
    "  @%p5 bra   $L__BB1_9;\n"
    "  setp.eq.s32   %p6, %r2, 0;\n"
    "  @%p6 bra   $L__BB1_7;\n"
    "  bra.uni   $L__BB1_6;\n"
    "$L__BB1_7:\n"
    "  shl.b64   %rd56, %rd11, 2;\n"
    "  add.s64   %rd57, %rd5, %rd56;\n"
    "  ld.global.f32   %f457, [%rd57];\n"
    "  bra.uni   $L__BB1_8;\n"
    "$L__BB1_6:\n"
    "  shl.b64   %rd54, %rd11, 1;\n"
    "  add.s64   %rd55, %rd5, %rd54;\n"
    "  ld.global.u16   %r63, [%rd55];\n"
    "  shl.b32   %r62, %r63, 16;\n"
    "  mov.b32 %f457, %r62;\n"
    "$L__BB1_8:\n"
    "  add.f32   %f458, %f458, %f457;\n"
    "$L__BB1_9:\n"
    "  ld.param.u64   %rd333, [alien_xf_norm_fwd_param_2];\n"
    "  setp.eq.s64   %p7, %rd333, 0;\n"
    "  @%p7 bra   $L__BB1_14;\n"
    "  setp.eq.s32   %p8, %r3, 0;\n"
    "  @%p8 bra   $L__BB1_12;\n"
    "  bra.uni   $L__BB1_11;\n"
    "$L__BB1_12:\n"
    "  shl.b64   %rd60, %rd10, 2;\n"
    "  add.s64   %rd61, %rd4, %rd60;\n"
    "  ld.global.f32   %f459, [%rd61];\n"
    "  bra.uni   $L__BB1_13;\n"
    "$L__BB1_11:\n"
    "  shl.b64   %rd58, %rd10, 1;\n"
    "  add.s64   %rd59, %rd4, %rd58;\n"
    "  ld.global.u16   %r65, [%rd59];\n"
    "  shl.b32   %r64, %r65, 16;\n"
    "  mov.b32 %f459, %r64;\n"
    "$L__BB1_13:\n"
    "  add.f32   %f458, %f458, %f459;\n"
    "$L__BB1_14:\n"
    "  setp.eq.s64   %p9, %rd46, 0;\n"
    "  @%p9 bra   $L__BB1_18;\n"
    "  setp.eq.s32   %p10, %r4, 0;\n"
    "  @%p10 bra   $L__BB1_17;\n"
    "  bra.uni   $L__BB1_16;\n"
    "$L__BB1_17:\n"
    "  shl.b64   %rd64, %rd11, 2;\n"
    "  add.s64   %rd65, %rd3, %rd64;\n"
    "  st.global.f32   [%rd65], %f458;\n"
    "  bra.uni   $L__BB1_18;\n"
    "$L__BB1_16:\n"
    "  cvt.rn.bf16.f32 %rs1, %f458;\n"
    "  shl.b64   %rd62, %rd11, 1;\n"
    "  add.s64   %rd63, %rd3, %rd62;\n"
    "  st.global.u16   [%rd63], %rs1;\n"
    "$L__BB1_18:\n"
    "  setp.eq.s64   %p11, %rd44, 0;\n"
    "  mov.f32   %f462, 0f3F800000;\n"
    "  @%p11 bra   $L__BB1_22;\n"
    "  setp.eq.s32   %p12, %r5, 0;\n"
    "  @%p12 bra   $L__BB1_21;\n"
    "  bra.uni   $L__BB1_20;\n"
    "$L__BB1_21:\n"
    "  shl.b64   %rd68, %rd10, 2;\n"
    "  add.s64   %rd69, %rd2, %rd68;\n"
    "  ld.global.f32   %f462, [%rd69];\n"
    "  bra.uni   $L__BB1_22;\n"
    "$L__BB1_20:\n"
    "  shl.b64   %rd66, %rd10, 1;\n"
    "  add.s64   %rd67, %rd2, %rd66;\n"
    "  ld.global.u16   %r67, [%rd67];\n"
    "  shl.b32   %r66, %r67, 16;\n"
    "  mov.b32 %f462, %r66;\n"
    "$L__BB1_22:\n"
    "  mov.f32   %f463, 0f00000000;\n"
    "  setp.eq.s64   %p13, %rd45, 0;\n"
    "  @%p13 bra   $L__BB1_26;\n"
    "  setp.eq.s32   %p14, %r6, 0;\n"
    "  @%p14 bra   $L__BB1_25;\n"
    "  bra.uni   $L__BB1_24;\n"
    "$L__BB1_25:\n"
    "  shl.b64   %rd72, %rd10, 2;\n"
    "  add.s64   %rd73, %rd1, %rd72;\n"
    "  ld.global.f32   %f463, [%rd73];\n"
    "  bra.uni   $L__BB1_26;\n"
    "$L__BB1_24:\n"
    "  shl.b64   %rd70, %rd10, 1;\n"
    "  add.s64   %rd71, %rd1, %rd70;\n"
    "  ld.global.u16   %r69, [%rd71];\n"
    "  shl.b32   %r68, %r69, 16;\n"
    "  mov.b32 %f463, %r68;\n"
    "$L__BB1_26:\n"
    "  mov.f32   %f471, 0f3F800000;\n"
    "  ld.param.u32   %r525, [alien_xf_norm_fwd_param_8];\n"
    "  mov.f32   %f472, 0f00000000;\n"
    "  cvt.u32.u64   %r76, %rd8;\n"
    "  setp.ge.s32   %p15, %r76, %r525;\n"
    "  mov.u32 %r70, %tid.x;\n"
    "  mov.u32 %r73, %ntid.x;\n"
    "  add.s32   %r8, %r73, %r70;\n"
    "  setp.ge.s32   %p16, %r8, %r41;\n"
    "  or.pred    %p17, %p15, %p16;\n"
    "  mov.f32   %f467, %f472;\n"
    "  @%p17 bra   $L__BB1_52;\n"
    "  setp.eq.s32   %p18, %r1, 0;\n"
    "  cvt.s64.s32   %rd12, %r8;\n"
    "  add.s64   %rd13, %rd9, %rd12;\n"
    "  @%p18 bra   $L__BB1_29;\n"
    "  bra.uni   $L__BB1_28;\n"
    "$L__BB1_29:\n"
    "  shl.b64   %rd76, %rd13, 2;\n"
    "  add.s64   %rd77, %rd6, %rd76;\n"
    "  ld.global.f32   %f467, [%rd77];\n"
    "  bra.uni   $L__BB1_30;\n"
    "$L__BB1_28:\n"
    "  shl.b64   %rd74, %rd13, 1;\n"
    "  add.s64   %rd75, %rd6, %rd74;\n"
    "  ld.global.u16   %r78, [%rd75];\n"
    "  shl.b32   %r77, %r78, 16;\n"
    "  mov.b32 %f467, %r77;\n"
    "$L__BB1_30:\n"
    "  setp.eq.s64   %p19, %rd42, 0;\n"
    "  @%p19 bra   $L__BB1_35;\n"
    "  setp.eq.s32   %p20, %r2, 0;\n"
    "  @%p20 bra   $L__BB1_33;\n"
    "  bra.uni   $L__BB1_32;\n"
    "$L__BB1_33:\n"
    "  shl.b64   %rd80, %rd13, 2;\n"
    "  add.s64   %rd81, %rd5, %rd80;\n"
    "  ld.global.f32   %f466, [%rd81];\n"
    "  bra.uni   $L__BB1_34;\n"
    "$L__BB1_32:\n"
    "  shl.b64   %rd78, %rd13, 1;\n"
    "  add.s64   %rd79, %rd5, %rd78;\n"
    "  ld.global.u16   %r80, [%rd79];\n"
    "  shl.b32   %r79, %r80, 16;\n"
    "  mov.b32 %f466, %r79;\n"
    "$L__BB1_34:\n"
    "  add.f32   %f467, %f467, %f466;\n"
    "$L__BB1_35:\n"
    "  ld.param.u64   %rd336, [alien_xf_norm_fwd_param_2];\n"
    "  setp.eq.s64   %p21, %rd336, 0;\n"
    "  @%p21 bra   $L__BB1_40;\n"
    "  setp.eq.s32   %p22, %r3, 0;\n"
    "  @%p22 bra   $L__BB1_38;\n"
    "  bra.uni   $L__BB1_37;\n"
    "$L__BB1_38:\n"
    "  shl.b64   %rd84, %rd12, 2;\n"
    "  add.s64   %rd85, %rd4, %rd84;\n"
    "  ld.global.f32   %f468, [%rd85];\n"
    "  bra.uni   $L__BB1_39;\n"
    "$L__BB1_37:\n"
    "  shl.b64   %rd82, %rd12, 1;\n"
    "  add.s64   %rd83, %rd4, %rd82;\n"
    "  ld.global.u16   %r82, [%rd83];\n"
    "  shl.b32   %r81, %r82, 16;\n"
    "  mov.b32 %f468, %r81;\n"
    "$L__BB1_39:\n"
    "  add.f32   %f467, %f467, %f468;\n"
    "$L__BB1_40:\n"
    "  ld.param.u64   %rd340, [alien_xf_norm_fwd_param_5];\n"
    "  setp.eq.s64   %p23, %rd340, 0;\n"
    "  @%p23 bra   $L__BB1_44;\n"
    "  setp.eq.s32   %p24, %r4, 0;\n"
    "  @%p24 bra   $L__BB1_43;\n"
    "  bra.uni   $L__BB1_42;\n"
    "$L__BB1_43:\n"
    "  shl.b64   %rd88, %rd13, 2;\n"
    "  add.s64   %rd89, %rd3, %rd88;\n"
    "  st.global.f32   [%rd89], %f467;\n"
    "  bra.uni   $L__BB1_44;\n"
    "$L__BB1_42:\n"
    "  cvt.rn.bf16.f32 %rs2, %f467;\n"
    "  shl.b64   %rd86, %rd13, 1;\n"
    "  add.s64   %rd87, %rd3, %rd86;\n"
    "  st.global.u16   [%rd87], %rs2;\n"
    "$L__BB1_44:\n"
    "  setp.eq.s64   %p25, %rd44, 0;\n"
    "  mov.f32   %f471, 0f3F800000;\n"
    "  @%p25 bra   $L__BB1_48;\n"
    "  setp.eq.s32   %p26, %r5, 0;\n"
    "  @%p26 bra   $L__BB1_47;\n"
    "  bra.uni   $L__BB1_46;\n"
    "$L__BB1_47:\n"
    "  shl.b64   %rd92, %rd12, 2;\n"
    "  add.s64   %rd93, %rd2, %rd92;\n"
    "  ld.global.f32   %f471, [%rd93];\n"
    "  bra.uni   $L__BB1_48;\n"
    "$L__BB1_46:\n"
    "  shl.b64   %rd90, %rd12, 1;\n"
    "  add.s64   %rd91, %rd2, %rd90;\n"
    "  ld.global.u16   %r84, [%rd91];\n"
    "  shl.b32   %r83, %r84, 16;\n"
    "  mov.b32 %f471, %r83;\n"
    "$L__BB1_48:\n"
    "  mov.f32   %f472, 0f00000000;\n"
    "  setp.eq.s64   %p27, %rd45, 0;\n"
    "  @%p27 bra   $L__BB1_52;\n"
    "  setp.eq.s32   %p28, %r6, 0;\n"
    "  @%p28 bra   $L__BB1_51;\n"
    "  bra.uni   $L__BB1_50;\n"
    "$L__BB1_51:\n"
    "  shl.b64   %rd96, %rd12, 2;\n"
    "  add.s64   %rd97, %rd1, %rd96;\n"
    "  ld.global.f32   %f472, [%rd97];\n"
    "  bra.uni   $L__BB1_52;\n"
    "$L__BB1_50:\n"
    "  shl.b64   %rd94, %rd12, 1;\n"
    "  add.s64   %rd95, %rd1, %rd94;\n"
    "  ld.global.u16   %r86, [%rd95];\n"
    "  shl.b32   %r85, %r86, 16;\n"
    "  mov.b32 %f472, %r85;\n"
    "$L__BB1_52:\n"
    "  mov.u32 %r87, %tid.x;\n"
    "  mov.u32 %r90, %ntid.x;\n"
    "  shl.b32   %r94, %r90, 1;\n"
    "  add.s32   %r9, %r94, %r87;\n"
    "  setp.ge.s32   %p30, %r9, %r41;\n"
    "  mov.f32   %f481, 0f00000000;\n"
    "  mov.f32   %f480, 0f3F800000;\n"
    "  or.pred    %p31, %p15, %p30;\n"
    "  mov.f32   %f476, %f481;\n"
    "  @%p31 bra   $L__BB1_78;\n"
    "  setp.eq.s32   %p32, %r1, 0;\n"
    "  cvt.s64.s32   %rd14, %r9;\n"
    "  add.s64   %rd15, %rd9, %rd14;\n"
    "  @%p32 bra   $L__BB1_55;\n"
    "  bra.uni   $L__BB1_54;\n"
    "$L__BB1_55:\n"
    "  shl.b64   %rd100, %rd15, 2;\n"
    "  add.s64   %rd101, %rd6, %rd100;\n"
    "  ld.global.f32   %f476, [%rd101];\n"
    "  bra.uni   $L__BB1_56;\n"
    "$L__BB1_54:\n"
    "  shl.b64   %rd98, %rd15, 1;\n"
    "  add.s64   %rd99, %rd6, %rd98;\n"
    "  ld.global.u16   %r96, [%rd99];\n"
    "  shl.b32   %r95, %r96, 16;\n"
    "  mov.b32 %f476, %r95;\n"
    "$L__BB1_56:\n"
    "  setp.eq.s64   %p33, %rd42, 0;\n"
    "  @%p33 bra   $L__BB1_61;\n"
    "  setp.eq.s32   %p34, %r2, 0;\n"
    "  @%p34 bra   $L__BB1_59;\n"
    "  bra.uni   $L__BB1_58;\n"
    "$L__BB1_59:\n"
    "  shl.b64   %rd104, %rd15, 2;\n"
    "  add.s64   %rd105, %rd5, %rd104;\n"
    "  ld.global.f32   %f475, [%rd105];\n"
    "  bra.uni   $L__BB1_60;\n"
    "$L__BB1_58:\n"
    "  shl.b64   %rd102, %rd15, 1;\n"
    "  add.s64   %rd103, %rd5, %rd102;\n"
    "  ld.global.u16   %r98, [%rd103];\n"
    "  shl.b32   %r97, %r98, 16;\n"
    "  mov.b32 %f475, %r97;\n"
    "$L__BB1_60:\n"
    "  add.f32   %f476, %f476, %f475;\n"
    "$L__BB1_61:\n"
    "  ld.param.u64   %rd335, [alien_xf_norm_fwd_param_2];\n"
    "  setp.eq.s64   %p35, %rd335, 0;\n"
    "  @%p35 bra   $L__BB1_66;\n"
    "  setp.eq.s32   %p36, %r3, 0;\n"
    "  @%p36 bra   $L__BB1_64;\n"
    "  bra.uni   $L__BB1_63;\n"
    "$L__BB1_64:\n"
    "  shl.b64   %rd108, %rd14, 2;\n"
    "  add.s64   %rd109, %rd4, %rd108;\n"
    "  ld.global.f32   %f477, [%rd109];\n"
    "  bra.uni   $L__BB1_65;\n"
    "$L__BB1_63:\n"
    "  shl.b64   %rd106, %rd14, 1;\n"
    "  add.s64   %rd107, %rd4, %rd106;\n"
    "  ld.global.u16   %r100, [%rd107];\n"
    "  shl.b32   %r99, %r100, 16;\n"
    "  mov.b32 %f477, %r99;\n"
    "$L__BB1_65:\n"
    "  add.f32   %f476, %f476, %f477;\n"
    "$L__BB1_66:\n"
    "  ld.param.u64   %rd341, [alien_xf_norm_fwd_param_5];\n"
    "  setp.eq.s64   %p37, %rd341, 0;\n"
    "  @%p37 bra   $L__BB1_70;\n"
    "  setp.eq.s32   %p38, %r4, 0;\n"
    "  @%p38 bra   $L__BB1_69;\n"
    "  bra.uni   $L__BB1_68;\n"
    "$L__BB1_69:\n"
    "  shl.b64   %rd112, %rd15, 2;\n"
    "  add.s64   %rd113, %rd3, %rd112;\n"
    "  st.global.f32   [%rd113], %f476;\n"
    "  bra.uni   $L__BB1_70;\n"
    "$L__BB1_68:\n"
    "  cvt.rn.bf16.f32 %rs3, %f476;\n"
    "  shl.b64   %rd110, %rd15, 1;\n"
    "  add.s64   %rd111, %rd3, %rd110;\n"
    "  st.global.u16   [%rd111], %rs3;\n"
    "$L__BB1_70:\n"
    "  setp.eq.s64   %p39, %rd44, 0;\n"
    "  mov.f32   %f480, 0f3F800000;\n"
    "  @%p39 bra   $L__BB1_74;\n"
    "  setp.eq.s32   %p40, %r5, 0;\n"
    "  @%p40 bra   $L__BB1_73;\n"
    "  bra.uni   $L__BB1_72;\n"
    "$L__BB1_73:\n"
    "  shl.b64   %rd116, %rd14, 2;\n"
    "  add.s64   %rd117, %rd2, %rd116;\n"
    "  ld.global.f32   %f480, [%rd117];\n"
    "  bra.uni   $L__BB1_74;\n"
    "$L__BB1_72:\n"
    "  shl.b64   %rd114, %rd14, 1;\n"
    "  add.s64   %rd115, %rd2, %rd114;\n"
    "  ld.global.u16   %r102, [%rd115];\n"
    "  shl.b32   %r101, %r102, 16;\n"
    "  mov.b32 %f480, %r101;\n"
    "$L__BB1_74:\n"
    "  mov.f32   %f481, 0f00000000;\n"
    "  setp.eq.s64   %p41, %rd45, 0;\n"
    "  @%p41 bra   $L__BB1_78;\n"
    "  setp.eq.s32   %p42, %r6, 0;\n"
    "  @%p42 bra   $L__BB1_77;\n"
    "  bra.uni   $L__BB1_76;\n"
    "$L__BB1_77:\n"
    "  shl.b64   %rd120, %rd14, 2;\n"
    "  add.s64   %rd121, %rd1, %rd120;\n"
    "  ld.global.f32   %f481, [%rd121];\n"
    "  bra.uni   $L__BB1_78;\n"
    "$L__BB1_76:\n"
    "  shl.b64   %rd118, %rd14, 1;\n"
    "  add.s64   %rd119, %rd1, %rd118;\n"
    "  ld.global.u16   %r104, [%rd119];\n"
    "  shl.b32   %r103, %r104, 16;\n"
    "  mov.b32 %f481, %r103;\n"
    "$L__BB1_78:\n"
    "  mov.f32   %f489, 0f3F800000;\n"
    "  mov.f32   %f490, 0f00000000;\n"
    "  mov.u32 %r105, %tid.x;\n"
    "  mov.u32 %r108, %ntid.x;\n"
    "  mad.lo.s32   %r10, %r108, 3, %r105;\n"
    "  setp.ge.s32   %p44, %r10, %r41;\n"
    "  or.pred    %p45, %p15, %p44;\n"
    "  mov.f32   %f485, %f490;\n"
    "  @%p45 bra   $L__BB1_104;\n"
    "  setp.eq.s32   %p46, %r1, 0;\n"
    "  cvt.s64.s32   %rd16, %r10;\n"
    "  add.s64   %rd17, %rd9, %rd16;\n"
    "  @%p46 bra   $L__BB1_81;\n"
    "  bra.uni   $L__BB1_80;\n"
    "$L__BB1_81:\n"
    "  shl.b64   %rd124, %rd17, 2;\n"
    "  add.s64   %rd125, %rd6, %rd124;\n"
    "  ld.global.f32   %f485, [%rd125];\n"
    "  bra.uni   $L__BB1_82;\n"
    "$L__BB1_80:\n"
    "  shl.b64   %rd122, %rd17, 1;\n"
    "  add.s64   %rd123, %rd6, %rd122;\n"
    "  ld.global.u16   %r113, [%rd123];\n"
    "  shl.b32   %r112, %r113, 16;\n"
    "  mov.b32 %f485, %r112;\n"
    "$L__BB1_82:\n"
    "  setp.eq.s64   %p47, %rd42, 0;\n"
    "  @%p47 bra   $L__BB1_87;\n"
    "  setp.eq.s32   %p48, %r2, 0;\n"
    "  @%p48 bra   $L__BB1_85;\n"
    "  bra.uni   $L__BB1_84;\n"
    "$L__BB1_85:\n"
    "  shl.b64   %rd128, %rd17, 2;\n"
    "  add.s64   %rd129, %rd5, %rd128;\n"
    "  ld.global.f32   %f484, [%rd129];\n"
    "  bra.uni   $L__BB1_86;\n"
    "$L__BB1_84:\n"
    "  shl.b64   %rd126, %rd17, 1;\n"
    "  add.s64   %rd127, %rd5, %rd126;\n"
    "  ld.global.u16   %r115, [%rd127];\n"
    "  shl.b32   %r114, %r115, 16;\n"
    "  mov.b32 %f484, %r114;\n"
    "$L__BB1_86:\n"
    "  add.f32   %f485, %f485, %f484;\n"
    "$L__BB1_87:\n"
    "  ld.param.u64   %rd334, [alien_xf_norm_fwd_param_2];\n"
    "  setp.eq.s64   %p49, %rd334, 0;\n"
    "  @%p49 bra   $L__BB1_92;\n"
    "  setp.eq.s32   %p50, %r3, 0;\n"
    "  @%p50 bra   $L__BB1_90;\n"
    "  bra.uni   $L__BB1_89;\n"
    "$L__BB1_90:\n"
    "  shl.b64   %rd132, %rd16, 2;\n"
    "  add.s64   %rd133, %rd4, %rd132;\n"
    "  ld.global.f32   %f486, [%rd133];\n"
    "  bra.uni   $L__BB1_91;\n"
    "$L__BB1_89:\n"
    "  shl.b64   %rd130, %rd16, 1;\n"
    "  add.s64   %rd131, %rd4, %rd130;\n"
    "  ld.global.u16   %r117, [%rd131];\n"
    "  shl.b32   %r116, %r117, 16;\n"
    "  mov.b32 %f486, %r116;\n"
    "$L__BB1_91:\n"
    "  add.f32   %f485, %f485, %f486;\n"
    "$L__BB1_92:\n"
    "  ld.param.u64   %rd337, [alien_xf_norm_fwd_param_5];\n"
    "  setp.eq.s64   %p51, %rd337, 0;\n"
    "  @%p51 bra   $L__BB1_96;\n"
    "  setp.eq.s32   %p52, %r4, 0;\n"
    "  @%p52 bra   $L__BB1_95;\n"
    "  bra.uni   $L__BB1_94;\n"
    "$L__BB1_95:\n"
    "  shl.b64   %rd136, %rd17, 2;\n"
    "  add.s64   %rd137, %rd3, %rd136;\n"
    "  st.global.f32   [%rd137], %f485;\n"
    "  bra.uni   $L__BB1_96;\n"
    "$L__BB1_94:\n"
    "  cvt.rn.bf16.f32 %rs4, %f485;\n"
    "  shl.b64   %rd134, %rd17, 1;\n"
    "  add.s64   %rd135, %rd3, %rd134;\n"
    "  st.global.u16   [%rd135], %rs4;\n"
    "$L__BB1_96:\n"
    "  setp.eq.s64   %p53, %rd44, 0;\n"
    "  mov.f32   %f489, 0f3F800000;\n"
    "  @%p53 bra   $L__BB1_100;\n"
    "  setp.eq.s32   %p54, %r5, 0;\n"
    "  @%p54 bra   $L__BB1_99;\n"
    "  bra.uni   $L__BB1_98;\n"
    "$L__BB1_99:\n"
    "  shl.b64   %rd140, %rd16, 2;\n"
    "  add.s64   %rd141, %rd2, %rd140;\n"
    "  ld.global.f32   %f489, [%rd141];\n"
    "  bra.uni   $L__BB1_100;\n"
    "$L__BB1_98:\n"
    "  shl.b64   %rd138, %rd16, 1;\n"
    "  add.s64   %rd139, %rd2, %rd138;\n"
    "  ld.global.u16   %r119, [%rd139];\n"
    "  shl.b32   %r118, %r119, 16;\n"
    "  mov.b32 %f489, %r118;\n"
    "$L__BB1_100:\n"
    "  mov.f32   %f490, 0f00000000;\n"
    "  setp.eq.s64   %p55, %rd45, 0;\n"
    "  @%p55 bra   $L__BB1_104;\n"
    "  setp.eq.s32   %p56, %r6, 0;\n"
    "  @%p56 bra   $L__BB1_103;\n"
    "  bra.uni   $L__BB1_102;\n"
    "$L__BB1_103:\n"
    "  shl.b64   %rd144, %rd16, 2;\n"
    "  add.s64   %rd145, %rd1, %rd144;\n"
    "  ld.global.f32   %f490, [%rd145];\n"
    "  bra.uni   $L__BB1_104;\n"
    "$L__BB1_102:\n"
    "  shl.b64   %rd142, %rd16, 1;\n"
    "  add.s64   %rd143, %rd1, %rd142;\n"
    "  ld.global.u16   %r121, [%rd143];\n"
    "  shl.b32   %r120, %r121, 16;\n"
    "  mov.b32 %f490, %r120;\n"
    "$L__BB1_104:\n"
    "  mov.u32 %r122, %tid.x;\n"
    "  mov.u32 %r125, %ntid.x;\n"
    "  shl.b32   %r129, %r125, 2;\n"
    "  add.s32   %r11, %r129, %r122;\n"
    "  setp.ge.s32   %p58, %r11, %r41;\n"
    "  mov.f32   %f499, 0f00000000;\n"
    "  mov.f32   %f498, 0f3F800000;\n"
    "  or.pred    %p59, %p15, %p58;\n"
    "  mov.f32   %f494, %f499;\n"
    "  @%p59 bra   $L__BB1_130;\n"
    "  setp.eq.s32   %p60, %r1, 0;\n"
    "  cvt.s64.s32   %rd18, %r11;\n"
    "  add.s64   %rd19, %rd9, %rd18;\n"
    "  @%p60 bra   $L__BB1_107;\n"
    "  bra.uni   $L__BB1_106;\n"
    "$L__BB1_107:\n"
    "  shl.b64   %rd148, %rd19, 2;\n"
    "  add.s64   %rd149, %rd6, %rd148;\n"
    "  ld.global.f32   %f494, [%rd149];\n"
    "  bra.uni   $L__BB1_108;\n"
    "$L__BB1_106:\n"
    "  shl.b64   %rd146, %rd19, 1;\n"
    "  add.s64   %rd147, %rd6, %rd146;\n"
    "  ld.global.u16   %r131, [%rd147];\n"
    "  shl.b32   %r130, %r131, 16;\n"
    "  mov.b32 %f494, %r130;\n"
    "$L__BB1_108:\n"
    "  setp.eq.s64   %p61, %rd42, 0;\n"
    "  @%p61 bra   $L__BB1_113;\n"
    "  setp.eq.s32   %p62, %r2, 0;\n"
    "  @%p62 bra   $L__BB1_111;\n"
    "  bra.uni   $L__BB1_110;\n"
    "$L__BB1_111:\n"
    "  shl.b64   %rd152, %rd19, 2;\n"
    "  add.s64   %rd153, %rd5, %rd152;\n"
    "  ld.global.f32   %f493, [%rd153];\n"
    "  bra.uni   $L__BB1_112;\n"
    "$L__BB1_110:\n"
    "  shl.b64   %rd150, %rd19, 1;\n"
    "  add.s64   %rd151, %rd5, %rd150;\n"
    "  ld.global.u16   %r133, [%rd151];\n"
    "  shl.b32   %r132, %r133, 16;\n"
    "  mov.b32 %f493, %r132;\n"
    "$L__BB1_112:\n"
    "  add.f32   %f494, %f494, %f493;\n"
    "$L__BB1_113:\n"
    "  ld.param.u64   %rd321, [alien_xf_norm_fwd_param_2];\n"
    "  setp.eq.s64   %p63, %rd321, 0;\n"
    "  @%p63 bra   $L__BB1_118;\n"
    "  setp.eq.s32   %p64, %r3, 0;\n"
    "  @%p64 bra   $L__BB1_116;\n"
    "  bra.uni   $L__BB1_115;\n"
    "$L__BB1_116:\n"
    "  shl.b64   %rd156, %rd18, 2;\n"
    "  add.s64   %rd157, %rd4, %rd156;\n"
    "  ld.global.f32   %f495, [%rd157];\n"
    "  bra.uni   $L__BB1_117;\n"
    "$L__BB1_115:\n"
    "  shl.b64   %rd154, %rd18, 1;\n"
    "  add.s64   %rd155, %rd4, %rd154;\n"
    "  ld.global.u16   %r135, [%rd155];\n"
    "  shl.b32   %r134, %r135, 16;\n"
    "  mov.b32 %f495, %r134;\n"
    "$L__BB1_117:\n"
    "  add.f32   %f494, %f494, %f495;\n"
    "$L__BB1_118:\n"
    "  ld.param.u64   %rd322, [alien_xf_norm_fwd_param_5];\n"
    "  setp.eq.s64   %p65, %rd322, 0;\n"
    "  @%p65 bra   $L__BB1_122;\n"
    "  setp.eq.s32   %p66, %r4, 0;\n"
    "  @%p66 bra   $L__BB1_121;\n"
    "  bra.uni   $L__BB1_120;\n"
    "$L__BB1_121:\n"
    "  shl.b64   %rd160, %rd19, 2;\n"
    "  add.s64   %rd161, %rd3, %rd160;\n"
    "  st.global.f32   [%rd161], %f494;\n"
    "  bra.uni   $L__BB1_122;\n"
    "$L__BB1_120:\n"
    "  cvt.rn.bf16.f32 %rs5, %f494;\n"
    "  shl.b64   %rd158, %rd19, 1;\n"
    "  add.s64   %rd159, %rd3, %rd158;\n"
    "  st.global.u16   [%rd159], %rs5;\n"
    "$L__BB1_122:\n"
    "  setp.eq.s64   %p67, %rd44, 0;\n"
    "  mov.f32   %f498, 0f3F800000;\n"
    "  @%p67 bra   $L__BB1_126;\n"
    "  setp.eq.s32   %p68, %r5, 0;\n"
    "  @%p68 bra   $L__BB1_125;\n"
    "  bra.uni   $L__BB1_124;\n"
    "$L__BB1_125:\n"
    "  shl.b64   %rd164, %rd18, 2;\n"
    "  add.s64   %rd165, %rd2, %rd164;\n"
    "  ld.global.f32   %f498, [%rd165];\n"
    "  bra.uni   $L__BB1_126;\n"
    "$L__BB1_124:\n"
    "  shl.b64   %rd162, %rd18, 1;\n"
    "  add.s64   %rd163, %rd2, %rd162;\n"
    "  ld.global.u16   %r137, [%rd163];\n"
    "  shl.b32   %r136, %r137, 16;\n"
    "  mov.b32 %f498, %r136;\n"
    "$L__BB1_126:\n"
    "  mov.f32   %f499, 0f00000000;\n"
    "  setp.eq.s64   %p69, %rd45, 0;\n"
    "  @%p69 bra   $L__BB1_130;\n"
    "  setp.eq.s32   %p70, %r6, 0;\n"
    "  @%p70 bra   $L__BB1_129;\n"
    "  bra.uni   $L__BB1_128;\n"
    "$L__BB1_129:\n"
    "  shl.b64   %rd168, %rd18, 2;\n"
    "  add.s64   %rd169, %rd1, %rd168;\n"
    "  ld.global.f32   %f499, [%rd169];\n"
    "  bra.uni   $L__BB1_130;\n"
    "$L__BB1_128:\n"
    "  shl.b64   %rd166, %rd18, 1;\n"
    "  add.s64   %rd167, %rd1, %rd166;\n"
    "  ld.global.u16   %r139, [%rd167];\n"
    "  shl.b32   %r138, %r139, 16;\n"
    "  mov.b32 %f499, %r138;\n"
    "$L__BB1_130:\n"
    "  mov.f32   %f507, 0f3F800000;\n"
    "  mov.f32   %f508, 0f00000000;\n"
    "  mov.u32 %r140, %tid.x;\n"
    "  mov.u32 %r143, %ntid.x;\n"
    "  mad.lo.s32   %r12, %r143, 5, %r140;\n"
    "  setp.ge.s32   %p72, %r12, %r41;\n"
    "  or.pred    %p73, %p15, %p72;\n"
    "  mov.f32   %f503, %f508;\n"
    "  @%p73 bra   $L__BB1_156;\n"
    "  setp.eq.s32   %p74, %r1, 0;\n"
    "  cvt.s64.s32   %rd20, %r12;\n"
    "  add.s64   %rd21, %rd9, %rd20;\n"
    "  @%p74 bra   $L__BB1_133;\n"
    "  bra.uni   $L__BB1_132;\n"
    "$L__BB1_133:\n"
    "  shl.b64   %rd172, %rd21, 2;\n"
    "  add.s64   %rd173, %rd6, %rd172;\n"
    "  ld.global.f32   %f503, [%rd173];\n"
    "  bra.uni   $L__BB1_134;\n"
    "$L__BB1_132:\n"
    "  shl.b64   %rd170, %rd21, 1;\n"
    "  add.s64   %rd171, %rd6, %rd170;\n"
    "  ld.global.u16   %r148, [%rd171];\n"
    "  shl.b32   %r147, %r148, 16;\n"
    "  mov.b32 %f503, %r147;\n"
    "$L__BB1_134:\n"
    "  setp.eq.s64   %p75, %rd42, 0;\n"
    "  @%p75 bra   $L__BB1_139;\n"
    "  setp.eq.s32   %p76, %r2, 0;\n"
    "  @%p76 bra   $L__BB1_137;\n"
    "  bra.uni   $L__BB1_136;\n"
    "$L__BB1_137:\n"
    "  shl.b64   %rd176, %rd21, 2;\n"
    "  add.s64   %rd177, %rd5, %rd176;\n"
    "  ld.global.f32   %f502, [%rd177];\n"
    "  bra.uni   $L__BB1_138;\n"
    "$L__BB1_136:\n"
    "  shl.b64   %rd174, %rd21, 1;\n"
    "  add.s64   %rd175, %rd5, %rd174;\n"
    "  ld.global.u16   %r150, [%rd175];\n"
    "  shl.b32   %r149, %r150, 16;\n"
    "  mov.b32 %f502, %r149;\n"
    "$L__BB1_138:\n"
    "  add.f32   %f503, %f503, %f502;\n"
    "$L__BB1_139:\n"
    "  ld.param.u64   %rd327, [alien_xf_norm_fwd_param_2];\n"
    "  setp.eq.s64   %p77, %rd327, 0;\n"
    "  @%p77 bra   $L__BB1_144;\n"
    "  setp.eq.s32   %p78, %r3, 0;\n"
    "  @%p78 bra   $L__BB1_142;\n"
    "  bra.uni   $L__BB1_141;\n"
    "$L__BB1_142:\n"
    "  shl.b64   %rd180, %rd20, 2;\n"
    "  add.s64   %rd181, %rd4, %rd180;\n"
    "  ld.global.f32   %f504, [%rd181];\n"
    "  bra.uni   $L__BB1_143;\n"
    "$L__BB1_141:\n"
    "  shl.b64   %rd178, %rd20, 1;\n"
    "  add.s64   %rd179, %rd4, %rd178;\n"
    "  ld.global.u16   %r152, [%rd179];\n"
    "  shl.b32   %r151, %r152, 16;\n"
    "  mov.b32 %f504, %r151;\n"
    "$L__BB1_143:\n"
    "  add.f32   %f503, %f503, %f504;\n"
    "$L__BB1_144:\n"
    "  ld.param.u64   %rd328, [alien_xf_norm_fwd_param_5];\n"
    "  setp.eq.s64   %p79, %rd328, 0;\n"
    "  @%p79 bra   $L__BB1_148;\n"
    "  setp.eq.s32   %p80, %r4, 0;\n"
    "  @%p80 bra   $L__BB1_147;\n"
    "  bra.uni   $L__BB1_146;\n"
    "$L__BB1_147:\n"
    "  shl.b64   %rd184, %rd21, 2;\n"
    "  add.s64   %rd185, %rd3, %rd184;\n"
    "  st.global.f32   [%rd185], %f503;\n"
    "  bra.uni   $L__BB1_148;\n"
    "$L__BB1_146:\n"
    "  cvt.rn.bf16.f32 %rs6, %f503;\n"
    "  shl.b64   %rd182, %rd21, 1;\n"
    "  add.s64   %rd183, %rd3, %rd182;\n"
    "  st.global.u16   [%rd183], %rs6;\n"
    "$L__BB1_148:\n"
    "  setp.eq.s64   %p81, %rd44, 0;\n"
    "  mov.f32   %f507, 0f3F800000;\n"
    "  @%p81 bra   $L__BB1_152;\n"
    "  setp.eq.s32   %p82, %r5, 0;\n"
    "  @%p82 bra   $L__BB1_151;\n"
    "  bra.uni   $L__BB1_150;\n"
    "$L__BB1_151:\n"
    "  shl.b64   %rd188, %rd20, 2;\n"
    "  add.s64   %rd189, %rd2, %rd188;\n"
    "  ld.global.f32   %f507, [%rd189];\n"
    "  bra.uni   $L__BB1_152;\n"
    "$L__BB1_150:\n"
    "  shl.b64   %rd186, %rd20, 1;\n"
    "  add.s64   %rd187, %rd2, %rd186;\n"
    "  ld.global.u16   %r154, [%rd187];\n"
    "  shl.b32   %r153, %r154, 16;\n"
    "  mov.b32 %f507, %r153;\n"
    "$L__BB1_152:\n"
    "  mov.f32   %f508, 0f00000000;\n"
    "  setp.eq.s64   %p83, %rd45, 0;\n"
    "  @%p83 bra   $L__BB1_156;\n"
    "  setp.eq.s32   %p84, %r6, 0;\n"
    "  @%p84 bra   $L__BB1_155;\n"
    "  bra.uni   $L__BB1_154;\n"
    "$L__BB1_155:\n"
    "  cvta.to.global.u64   %rd339, %rd45;\n"
    "  shl.b64   %rd192, %rd20, 2;\n"
    "  add.s64   %rd193, %rd339, %rd192;\n"
    "  ld.global.f32   %f508, [%rd193];\n"
    "  bra.uni   $L__BB1_156;\n"
    "$L__BB1_154:\n"
    "  cvta.to.global.u64   %rd338, %rd45;\n"
    "  shl.b64   %rd190, %rd20, 1;\n"
    "  add.s64   %rd191, %rd338, %rd190;\n"
    "  ld.global.u16   %r156, [%rd191];\n"
    "  shl.b32   %r155, %r156, 16;\n"
    "  mov.b32 %f508, %r155;\n"
    "$L__BB1_156:\n"
    "  mov.u32 %r157, %tid.x;\n"
    "  mov.u32 %r160, %ntid.x;\n"
    "  mad.lo.s32   %r13, %r160, 6, %r157;\n"
    "  setp.ge.s32   %p86, %r13, %r41;\n"
    "  mov.f32   %f517, 0f00000000;\n"
    "  mov.f32   %f516, 0f3F800000;\n"
    "  or.pred    %p87, %p15, %p86;\n"
    "  mov.f32   %f512, %f517;\n"
    "  @%p87 bra   $L__BB1_182;\n"
    "  setp.eq.s32   %p88, %r1, 0;\n"
    "  cvt.s64.s32   %rd22, %r13;\n"
    "  add.s64   %rd23, %rd9, %rd22;\n"
    "  @%p88 bra   $L__BB1_159;\n"
    "  bra.uni   $L__BB1_158;\n"
    "$L__BB1_159:\n"
    "  shl.b64   %rd196, %rd23, 2;\n"
    "  add.s64   %rd197, %rd6, %rd196;\n"
    "  ld.global.f32   %f512, [%rd197];\n"
    "  bra.uni   $L__BB1_160;\n"
    "$L__BB1_158:\n"
    "  shl.b64   %rd194, %rd23, 1;\n"
    "  add.s64   %rd195, %rd6, %rd194;\n"
    "  ld.global.u16   %r165, [%rd195];\n"
    "  shl.b32   %r164, %r165, 16;\n"
    "  mov.b32 %f512, %r164;\n"
    "$L__BB1_160:\n"
    "  setp.eq.s64   %p89, %rd42, 0;\n"
    "  @%p89 bra   $L__BB1_165;\n"
    "  setp.eq.s32   %p90, %r2, 0;\n"
    "  @%p90 bra   $L__BB1_163;\n"
    "  bra.uni   $L__BB1_162;\n"
    "$L__BB1_163:\n"
    "  shl.b64   %rd200, %rd23, 2;\n"
    "  add.s64   %rd201, %rd5, %rd200;\n"
    "  ld.global.f32   %f511, [%rd201];\n"
    "  bra.uni   $L__BB1_164;\n"
    "$L__BB1_162:\n"
    "  shl.b64   %rd198, %rd23, 1;\n"
    "  add.s64   %rd199, %rd5, %rd198;\n"
    "  ld.global.u16   %r167, [%rd199];\n"
    "  shl.b32   %r166, %r167, 16;\n"
    "  mov.b32 %f511, %r166;\n"
    "$L__BB1_164:\n"
    "  add.f32   %f512, %f512, %f511;\n"
    "$L__BB1_165:\n"
    "  ld.param.u64   %rd325, [alien_xf_norm_fwd_param_2];\n"
    "  setp.eq.s64   %p91, %rd325, 0;\n"
    "  @%p91 bra   $L__BB1_170;\n"
    "  setp.eq.s32   %p92, %r3, 0;\n"
    "  @%p92 bra   $L__BB1_168;\n"
    "  bra.uni   $L__BB1_167;\n"
    "$L__BB1_168:\n"
    "  shl.b64   %rd204, %rd22, 2;\n"
    "  add.s64   %rd205, %rd4, %rd204;\n"
    "  ld.global.f32   %f513, [%rd205];\n"
    "  bra.uni   $L__BB1_169;\n"
    "$L__BB1_167:\n"
    "  shl.b64   %rd202, %rd22, 1;\n"
    "  add.s64   %rd203, %rd4, %rd202;\n"
    "  ld.global.u16   %r169, [%rd203];\n"
    "  shl.b32   %r168, %r169, 16;\n"
    "  mov.b32 %f513, %r168;\n"
    "$L__BB1_169:\n"
    "  add.f32   %f512, %f512, %f513;\n"
    "$L__BB1_170:\n"
    "  ld.param.u64   %rd326, [alien_xf_norm_fwd_param_5];\n"
    "  setp.eq.s64   %p93, %rd326, 0;\n"
    "  @%p93 bra   $L__BB1_174;\n"
    "  setp.eq.s32   %p94, %r4, 0;\n"
    "  @%p94 bra   $L__BB1_173;\n"
    "  bra.uni   $L__BB1_172;\n"
    "$L__BB1_173:\n"
    "  shl.b64   %rd208, %rd23, 2;\n"
    "  add.s64   %rd209, %rd3, %rd208;\n"
    "  st.global.f32   [%rd209], %f512;\n"
    "  bra.uni   $L__BB1_174;\n"
    "$L__BB1_172:\n"
    "  cvt.rn.bf16.f32 %rs7, %f512;\n"
    "  shl.b64   %rd206, %rd23, 1;\n"
    "  add.s64   %rd207, %rd3, %rd206;\n"
    "  st.global.u16   [%rd207], %rs7;\n"
    "$L__BB1_174:\n"
    "  setp.eq.s64   %p95, %rd44, 0;\n"
    "  mov.f32   %f516, 0f3F800000;\n"
    "  @%p95 bra   $L__BB1_178;\n"
    "  setp.eq.s32   %p96, %r5, 0;\n"
    "  @%p96 bra   $L__BB1_177;\n"
    "  bra.uni   $L__BB1_176;\n"
    "$L__BB1_177:\n"
    "  shl.b64   %rd212, %rd22, 2;\n"
    "  add.s64   %rd213, %rd2, %rd212;\n"
    "  ld.global.f32   %f516, [%rd213];\n"
    "  bra.uni   $L__BB1_178;\n"
    "$L__BB1_176:\n"
    "  shl.b64   %rd210, %rd22, 1;\n"
    "  add.s64   %rd211, %rd2, %rd210;\n"
    "  ld.global.u16   %r171, [%rd211];\n"
    "  shl.b32   %r170, %r171, 16;\n"
    "  mov.b32 %f516, %r170;\n"
    "$L__BB1_178:\n"
    "  mov.f32   %f517, 0f00000000;\n"
    "  setp.eq.s64   %p97, %rd45, 0;\n"
    "  @%p97 bra   $L__BB1_182;\n"
    "  setp.eq.s32   %p98, %r6, 0;\n"
    "  @%p98 bra   $L__BB1_181;\n"
    "  bra.uni   $L__BB1_180;\n"
    "$L__BB1_181:\n"
    "  cvta.to.global.u64   %rd330, %rd45;\n"
    "  shl.b64   %rd216, %rd22, 2;\n"
    "  add.s64   %rd217, %rd330, %rd216;\n"
    "  ld.global.f32   %f517, [%rd217];\n"
    "  bra.uni   $L__BB1_182;\n"
    "$L__BB1_180:\n"
    "  cvta.to.global.u64   %rd329, %rd45;\n"
    "  shl.b64   %rd214, %rd22, 1;\n"
    "  add.s64   %rd215, %rd329, %rd214;\n"
    "  ld.global.u16   %r173, [%rd215];\n"
    "  shl.b32   %r172, %r173, 16;\n"
    "  mov.b32 %f517, %r172;\n"
    "$L__BB1_182:\n"
    "  mov.f32   %f525, 0f3F800000;\n"
    "  mov.f32   %f526, 0f00000000;\n"
    "  mov.u32 %r174, %tid.x;\n"
    "  mov.u32 %r177, %ntid.x;\n"
    "  mad.lo.s32   %r14, %r177, 7, %r174;\n"
    "  setp.ge.s32   %p100, %r14, %r41;\n"
    "  or.pred    %p101, %p15, %p100;\n"
    "  mov.f32   %f521, %f526;\n"
    "  @%p101 bra   $L__BB1_208;\n"
    "  setp.eq.s32   %p102, %r1, 0;\n"
    "  cvt.s64.s32   %rd24, %r14;\n"
    "  add.s64   %rd25, %rd9, %rd24;\n"
    "  @%p102 bra   $L__BB1_185;\n"
    "  bra.uni   $L__BB1_184;\n"
    "$L__BB1_185:\n"
    "  shl.b64   %rd220, %rd25, 2;\n"
    "  add.s64   %rd221, %rd6, %rd220;\n"
    "  ld.global.f32   %f521, [%rd221];\n"
    "  bra.uni   $L__BB1_186;\n"
    "$L__BB1_184:\n"
    "  shl.b64   %rd218, %rd25, 1;\n"
    "  add.s64   %rd219, %rd6, %rd218;\n"
    "  ld.global.u16   %r182, [%rd219];\n"
    "  shl.b32   %r181, %r182, 16;\n"
    "  mov.b32 %f521, %r181;\n"
    "$L__BB1_186:\n"
    "  setp.eq.s64   %p103, %rd42, 0;\n"
    "  @%p103 bra   $L__BB1_191;\n"
    "  setp.eq.s32   %p104, %r2, 0;\n"
    "  @%p104 bra   $L__BB1_189;\n"
    "  bra.uni   $L__BB1_188;\n"
    "$L__BB1_189:\n"
    "  shl.b64   %rd224, %rd25, 2;\n"
    "  add.s64   %rd225, %rd5, %rd224;\n"
    "  ld.global.f32   %f520, [%rd225];\n"
    "  bra.uni   $L__BB1_190;\n"
    "$L__BB1_188:\n"
    "  shl.b64   %rd222, %rd25, 1;\n"
    "  add.s64   %rd223, %rd5, %rd222;\n"
    "  ld.global.u16   %r184, [%rd223];\n"
    "  shl.b32   %r183, %r184, 16;\n"
    "  mov.b32 %f520, %r183;\n"
    "$L__BB1_190:\n"
    "  add.f32   %f521, %f521, %f520;\n"
    "$L__BB1_191:\n"
    "  ld.param.u64   %rd323, [alien_xf_norm_fwd_param_2];\n"
    "  setp.eq.s64   %p105, %rd323, 0;\n"
    "  @%p105 bra   $L__BB1_196;\n"
    "  setp.eq.s32   %p106, %r3, 0;\n"
    "  @%p106 bra   $L__BB1_194;\n"
    "  bra.uni   $L__BB1_193;\n"
    "$L__BB1_194:\n"
    "  shl.b64   %rd228, %rd24, 2;\n"
    "  add.s64   %rd229, %rd4, %rd228;\n"
    "  ld.global.f32   %f522, [%rd229];\n"
    "  bra.uni   $L__BB1_195;\n"
    "$L__BB1_193:\n"
    "  shl.b64   %rd226, %rd24, 1;\n"
    "  add.s64   %rd227, %rd4, %rd226;\n"
    "  ld.global.u16   %r186, [%rd227];\n"
    "  shl.b32   %r185, %r186, 16;\n"
    "  mov.b32 %f522, %r185;\n"
    "$L__BB1_195:\n"
    "  add.f32   %f521, %f521, %f522;\n"
    "$L__BB1_196:\n"
    "  ld.param.u64   %rd324, [alien_xf_norm_fwd_param_5];\n"
    "  setp.eq.s64   %p107, %rd324, 0;\n"
    "  @%p107 bra   $L__BB1_200;\n"
    "  setp.eq.s32   %p108, %r4, 0;\n"
    "  @%p108 bra   $L__BB1_199;\n"
    "  bra.uni   $L__BB1_198;\n"
    "$L__BB1_199:\n"
    "  shl.b64   %rd232, %rd25, 2;\n"
    "  add.s64   %rd233, %rd3, %rd232;\n"
    "  st.global.f32   [%rd233], %f521;\n"
    "  bra.uni   $L__BB1_200;\n"
    "$L__BB1_198:\n"
    "  cvt.rn.bf16.f32 %rs8, %f521;\n"
    "  shl.b64   %rd230, %rd25, 1;\n"
    "  add.s64   %rd231, %rd3, %rd230;\n"
    "  st.global.u16   [%rd231], %rs8;\n"
    "$L__BB1_200:\n"
    "  setp.eq.s64   %p109, %rd44, 0;\n"
    "  mov.f32   %f525, 0f3F800000;\n"
    "  @%p109 bra   $L__BB1_204;\n"
    "  setp.eq.s32   %p110, %r5, 0;\n"
    "  @%p110 bra   $L__BB1_203;\n"
    "  bra.uni   $L__BB1_202;\n"
    "$L__BB1_203:\n"
    "  shl.b64   %rd236, %rd24, 2;\n"
    "  add.s64   %rd237, %rd2, %rd236;\n"
    "  ld.global.f32   %f525, [%rd237];\n"
    "  bra.uni   $L__BB1_204;\n"
    "$L__BB1_202:\n"
    "  shl.b64   %rd234, %rd24, 1;\n"
    "  add.s64   %rd235, %rd2, %rd234;\n"
    "  ld.global.u16   %r188, [%rd235];\n"
    "  shl.b32   %r187, %r188, 16;\n"
    "  mov.b32 %f525, %r187;\n"
    "$L__BB1_204:\n"
    "  mov.f32   %f526, 0f00000000;\n"
    "  setp.eq.s64   %p111, %rd45, 0;\n"
    "  @%p111 bra   $L__BB1_208;\n"
    "  setp.eq.s32   %p112, %r6, 0;\n"
    "  @%p112 bra   $L__BB1_207;\n"
    "  bra.uni   $L__BB1_206;\n"
    "$L__BB1_207:\n"
    "  cvta.to.global.u64   %rd332, %rd45;\n"
    "  shl.b64   %rd240, %rd24, 2;\n"
    "  add.s64   %rd241, %rd332, %rd240;\n"
    "  ld.global.f32   %f526, [%rd241];\n"
    "  bra.uni   $L__BB1_208;\n"
    "$L__BB1_206:\n"
    "  cvta.to.global.u64   %rd331, %rd45;\n"
    "  shl.b64   %rd238, %rd24, 1;\n"
    "  add.s64   %rd239, %rd331, %rd238;\n"
    "  ld.global.u16   %r190, [%rd239];\n"
    "  shl.b32   %r189, %r190, 16;\n"
    "  mov.b32 %f526, %r189;\n"
    "$L__BB1_208:\n"
    "  ld.param.u32   %r522, [alien_xf_norm_fwd_param_12];\n"
    "  setp.eq.s32   %p113, %r522, 0;\n"
    "  mov.f32   %f530, 0f00000000;\n"
    "  @%p113 bra   $L__BB1_216;\n"
    "  add.f32   %f300, %f458, 0f00000000;\n"
    "  add.f32   %f301, %f300, %f467;\n"
    "  add.f32   %f302, %f301, %f476;\n"
    "  add.f32   %f303, %f302, %f485;\n"
    "  add.f32   %f304, %f303, %f494;\n"
    "  add.f32   %f305, %f304, %f503;\n"
    "  add.f32   %f306, %f305, %f512;\n"
    "  add.f32   %f291, %f306, %f521;\n"
    "  mov.u32   %r191, 16;\n"
    "  mov.u32   %r200, -1;\n"
    "  shfl.sync.bfly.b32 %f290, %f291, %r191, 31, %r200;\n"
    "  add.f32   %f293, %f291, %f290;\n"
    "  mov.u32   %r193, 8;\n"
    "  shfl.sync.bfly.b32 %f292, %f293, %r193, 31, %r200;\n"
    "  add.f32   %f295, %f293, %f292;\n"
    "  mov.u32   %r195, 4;\n"
    "  shfl.sync.bfly.b32 %f294, %f295, %r195, 31, %r200;\n"
    "  add.f32   %f297, %f295, %f294;\n"
    "  mov.u32   %r197, 2;\n"
    "  shfl.sync.bfly.b32 %f296, %f297, %r197, 31, %r200;\n"
    "  add.f32   %f299, %f297, %f296;\n"
    "  mov.u32   %r199, 1;\n"
    "  shfl.sync.bfly.b32 %f298, %f299, %r199, 31, %r200;\n"
    "  add.f32   %f529, %f299, %f298;\n"
    "  mov.u32 %r201, %ntid.x;\n"
    "  setp.eq.s32   %p114, %r201, 32;\n"
    "  @%p114 bra   $L__BB1_215;\n"
    "  mov.u32 %r204, %tid.x;\n"
    "  and.b32    %r15, %r204, 31;\n"
    "  mov.u32 %r207, %tid.x;\n"
    "  mov.u32 %r210, %ntid.x;\n"
    "  mov.u32 %r214, %tid.y;\n"
    "  shl.b32   %r18, %r214, 5;\n"
    "  bar.sync 0;\n"
    "  setp.ne.s32   %p115, %r15, 0;\n"
    "  @%p115 bra   $L__BB1_212;\n"
    "  shr.u32   %r216, %r207, 5;\n"
    "  add.s32   %r217, %r18, %r216;\n"
    "  shl.b32   %r218, %r217, 2;\n"
    "  mov.u32   %r219, _ZZ17alien_xf_norm_fwdE2sh;\n"
    "  add.s32   %r220, %r219, %r218;\n"
    "  st.shared.f32   [%r220], %f529;\n"
    "$L__BB1_212:\n"
    "  bar.sync 0;\n"
    "  shr.u32   %r221, %r210, 5;\n"
    "  setp.ge.u32   %p116, %r15, %r221;\n"
    "  mov.f32   %f528, 0f00000000;\n"
    "  @%p116 bra   $L__BB1_214;\n"
    "  add.s32   %r222, %r18, %r15;\n"
    "  shl.b32   %r223, %r222, 2;\n"
    "  mov.u32   %r224, _ZZ17alien_xf_norm_fwdE2sh;\n"
    "  add.s32   %r225, %r224, %r223;\n"
    "  ld.shared.f32   %f528, [%r225];\n"
    "$L__BB1_214:\n"
    "  mov.u32   %r226, 16;\n"
    "  mov.u32   %r235, -1;\n"
    "  shfl.sync.bfly.b32 %f308, %f528, %r226, 31, %r235;\n"
    "  add.f32   %f311, %f528, %f308;\n"
    "  mov.u32   %r228, 8;\n"
    "  shfl.sync.bfly.b32 %f310, %f311, %r228, 31, %r235;\n"
    "  add.f32   %f313, %f311, %f310;\n"
    "  mov.u32   %r230, 4;\n"
    "  shfl.sync.bfly.b32 %f312, %f313, %r230, 31, %r235;\n"
    "  add.f32   %f315, %f313, %f312;\n"
    "  mov.u32   %r232, 2;\n"
    "  shfl.sync.bfly.b32 %f314, %f315, %r232, 31, %r235;\n"
    "  add.f32   %f317, %f315, %f314;\n"
    "  mov.u32   %r234, 1;\n"
    "  shfl.sync.bfly.b32 %f316, %f317, %r234, 31, %r235;\n"
    "  add.f32   %f529, %f317, %f316;\n"
    "$L__BB1_215:\n"
    "  cvt.rn.f32.s32   %f318, %r41;\n"
    "  div.rn.f32   %f530, %f529, %f318;\n"
    "$L__BB1_216:\n"
    "  ld.param.u32   %r523, [alien_xf_norm_fwd_param_8];\n"
    "  setp.lt.s32   %p117, %r76, %r523;\n"
    "  mov.u32 %r236, %tid.x;\n"
    "  @%p117 bra   $L__BB1_218;\n"
    "  bra.uni   $L__BB1_217;\n"
    "$L__BB1_218:\n"
    "  setp.lt.s32   %p118, %r236, %r41;\n"
    "  sub.f32   %f320, %f458, %f530;\n"
    "  fma.rn.f32   %f321, %f320, %f320, 0f00000000;\n"
    "  selp.f32   %f322, %f321, 0f00000000, %p118;\n"
    "  mov.u32 %r285, %tid.x;\n"
    "  mov.u32 %r288, %ntid.x;\n"
    "  add.s32   %r327, %r288, %r285;\n"
    "  setp.lt.s32   %p119, %r327, %r41;\n"
    "  sub.f32   %f323, %f467, %f530;\n"
    "  fma.rn.f32   %f324, %f323, %f323, %f322;\n"
    "  selp.f32   %f325, %f324, %f322, %p119;\n"
    "  mov.u32 %r291, %tid.x;\n"
    "  mov.u32 %r294, %ntid.x;\n"
    "  shl.b32   %r328, %r294, 1;\n"
    "  add.s32   %r329, %r328, %r291;\n"
    "  setp.lt.s32   %p120, %r329, %r41;\n"
    "  sub.f32   %f326, %f476, %f530;\n"
    "  fma.rn.f32   %f327, %f326, %f326, %f325;\n"
    "  selp.f32   %f328, %f327, %f325, %p120;\n"
    "  mov.u32 %r297, %tid.x;\n"
    "  mov.u32 %r300, %ntid.x;\n"
    "  mad.lo.s32   %r330, %r300, 3, %r297;\n"
    "  setp.lt.s32   %p121, %r330, %r41;\n"
    "  sub.f32   %f329, %f485, %f530;\n"
    "  fma.rn.f32   %f330, %f329, %f329, %f328;\n"
    "  selp.f32   %f331, %f330, %f328, %p121;\n"
    "  mov.u32 %r303, %tid.x;\n"
    "  mov.u32 %r306, %ntid.x;\n"
    "  shl.b32   %r331, %r306, 2;\n"
    "  add.s32   %r332, %r331, %r303;\n"
    "  setp.lt.s32   %p122, %r332, %r41;\n"
    "  sub.f32   %f332, %f494, %f530;\n"
    "  fma.rn.f32   %f333, %f332, %f332, %f331;\n"
    "  selp.f32   %f334, %f333, %f331, %p122;\n"
    "  mov.u32 %r309, %tid.x;\n"
    "  mov.u32 %r312, %ntid.x;\n"
    "  mad.lo.s32   %r333, %r312, 5, %r309;\n"
    "  setp.lt.s32   %p123, %r333, %r41;\n"
    "  sub.f32   %f335, %f503, %f530;\n"
    "  fma.rn.f32   %f336, %f335, %f335, %f334;\n"
    "  selp.f32   %f337, %f336, %f334, %p123;\n"
    "  mov.u32 %r315, %tid.x;\n"
    "  mov.u32 %r318, %ntid.x;\n"
    "  mad.lo.s32   %r334, %r318, 6, %r315;\n"
    "  setp.lt.s32   %p124, %r334, %r41;\n"
    "  sub.f32   %f338, %f512, %f530;\n"
    "  fma.rn.f32   %f339, %f338, %f338, %f337;\n"
    "  selp.f32   %f340, %f339, %f337, %p124;\n"
    "  mov.u32 %r321, %tid.x;\n"
    "  mov.u32 %r324, %ntid.x;\n"
    "  mad.lo.s32   %r335, %r324, 7, %r321;\n"
    "  setp.lt.s32   %p125, %r335, %r41;\n"
    "  sub.f32   %f341, %f521, %f530;\n"
    "  fma.rn.f32   %f342, %f341, %f341, %f340;\n"
    "  selp.f32   %f531, %f342, %f340, %p125;\n"
    "  bra.uni   $L__BB1_219;\n"
    "$L__BB1_217:\n"
    "  mov.f32   %f531, 0f00000000;\n"
    "$L__BB1_219:\n"
    "  mov.u32   %r336, 16;\n"
    "  mov.u32   %r345, -1;\n"
    "  shfl.sync.bfly.b32 %f343, %f531, %r336, 31, %r345;\n"
    "  add.f32   %f346, %f531, %f343;\n"
    "  mov.u32   %r338, 8;\n"
    "  shfl.sync.bfly.b32 %f345, %f346, %r338, 31, %r345;\n"
    "  add.f32   %f348, %f346, %f345;\n"
    "  mov.u32   %r340, 4;\n"
    "  shfl.sync.bfly.b32 %f347, %f348, %r340, 31, %r345;\n"
    "  add.f32   %f350, %f348, %f347;\n"
    "  mov.u32   %r342, 2;\n"
    "  shfl.sync.bfly.b32 %f349, %f350, %r342, 31, %r345;\n"
    "  add.f32   %f352, %f350, %f349;\n"
    "  mov.u32   %r344, 1;\n"
    "  shfl.sync.bfly.b32 %f351, %f352, %r344, 31, %r345;\n"
    "  add.f32   %f533, %f352, %f351;\n"
    "  mov.u32 %r346, %ntid.x;\n"
    "  setp.eq.s32   %p126, %r346, 32;\n"
    "  @%p126 bra   $L__BB1_225;\n"
    "  mov.u32 %r349, %tid.x;\n"
    "  and.b32    %r20, %r349, 31;\n"
    "  mov.u32 %r352, %tid.x;\n"
    "  mov.u32 %r355, %ntid.x;\n"
    "  mov.u32 %r359, %tid.y;\n"
    "  shl.b32   %r23, %r359, 5;\n"
    "  bar.sync 0;\n"
    "  setp.ne.s32   %p127, %r20, 0;\n"
    "  @%p127 bra   $L__BB1_222;\n"
    "  shr.u32   %r361, %r352, 5;\n"
    "  add.s32   %r362, %r23, %r361;\n"
    "  shl.b32   %r363, %r362, 2;\n"
    "  mov.u32   %r364, _ZZ17alien_xf_norm_fwdE2sh;\n"
    "  add.s32   %r365, %r364, %r363;\n"
    "  st.shared.f32   [%r365], %f533;\n"
    "$L__BB1_222:\n"
    "  bar.sync 0;\n"
    "  shr.u32   %r366, %r355, 5;\n"
    "  setp.ge.u32   %p128, %r20, %r366;\n"
    "  mov.f32   %f532, 0f00000000;\n"
    "  @%p128 bra   $L__BB1_224;\n"
    "  add.s32   %r367, %r23, %r20;\n"
    "  shl.b32   %r368, %r367, 2;\n"
    "  mov.u32   %r369, _ZZ17alien_xf_norm_fwdE2sh;\n"
    "  add.s32   %r370, %r369, %r368;\n"
    "  ld.shared.f32   %f532, [%r370];\n"
    "$L__BB1_224:\n"
    "  mov.u32   %r371, 16;\n"
    "  mov.u32   %r380, -1;\n"
    "  shfl.sync.bfly.b32 %f354, %f532, %r371, 31, %r380;\n"
    "  add.f32   %f357, %f532, %f354;\n"
    "  mov.u32   %r373, 8;\n"
    "  shfl.sync.bfly.b32 %f356, %f357, %r373, 31, %r380;\n"
    "  add.f32   %f359, %f357, %f356;\n"
    "  mov.u32   %r375, 4;\n"
    "  shfl.sync.bfly.b32 %f358, %f359, %r375, 31, %r380;\n"
    "  add.f32   %f361, %f359, %f358;\n"
    "  mov.u32   %r377, 2;\n"
    "  shfl.sync.bfly.b32 %f360, %f361, %r377, 31, %r380;\n"
    "  add.f32   %f363, %f361, %f360;\n"
    "  mov.u32   %r379, 1;\n"
    "  shfl.sync.bfly.b32 %f362, %f363, %r379, 31, %r380;\n"
    "  add.f32   %f533, %f363, %f362;\n"
    "$L__BB1_225:\n"
    "  ld.param.u64   %rd319, [alien_xf_norm_fwd_param_7];\n"
    "  ld.param.f32   %f441, [alien_xf_norm_fwd_param_10];\n"
    "  cvt.rn.f32.s32   %f364, %r41;\n"
    "  div.rn.f32   %f365, %f533, %f364;\n"
    "  add.f32   %f366, %f365, %f441;\n"
    "  rsqrt.approx.f32   %f183, %f366;\n"
    "  setp.eq.s64   %p130, %rd319, 0;\n"
    "  or.pred    %p131, %p130, %p15;\n"
    "  @%p131 bra   $L__BB1_228;\n"
    "  mov.u32 %r382, %tid.x;\n"
    "  setp.ne.s32   %p132, %r382, 0;\n"
    "  @%p132 bra   $L__BB1_228;\n"
    "  ld.param.u64   %rd320, [alien_xf_norm_fwd_param_7];\n"
    "  cvta.to.global.u64   %rd242, %rd320;\n"
    "  shl.b64   %rd243, %rd8, 2;\n"
    "  add.s64   %rd244, %rd242, %rd243;\n"
    "  st.global.f32   [%rd244], %f183;\n"
    "$L__BB1_228:\n"
    "  ld.param.u32   %r524, [alien_xf_norm_fwd_param_11];\n"
    "  and.b32    %r24, %r524, 64;\n"
    "  mov.u32 %r385, %tid.x;\n"
    "  @%p117 bra   $L__BB1_229;\n"
    "  bra.uni   $L__BB1_294;\n"
    "$L__BB1_229:\n"
    "  setp.eq.s64   %p134, %rd44, 0;\n"
    "  cvt.s64.s32   %rd245, %r385;\n"
    "  add.s64   %rd246, %rd9, %rd245;\n"
    "  shl.b64   %rd247, %rd246, 1;\n"
    "  add.s64   %rd26, %rd7, %rd247;\n"
    "  shl.b64   %rd248, %rd246, 2;\n"
    "  add.s64   %rd27, %rd7, %rd248;\n"
    "  @%p134 bra   $L__BB1_262;\n"
    "  setp.ge.s32   %p135, %r385, %r41;\n"
    "  @%p135 bra   $L__BB1_234;\n"
    "  setp.eq.s32   %p136, %r24, 0;\n"
    "  sub.f32   %f367, %f458, %f530;\n"
    "  mul.f32   %f368, %f183, %f367;\n"
    "  mul.f32   %f369, %f368, %f462;\n"
    "  add.f32   %f370, %f369, %f463;\n"
    "  setp.eq.s64   %p137, %rd45, 0;\n"
    "  selp.f32   %f184, %f369, %f370, %p137;\n"
    "  @%p136 bra   $L__BB1_233;\n"
    "  bra.uni   $L__BB1_232;\n"
    "$L__BB1_233:\n"
    "  st.global.f32   [%rd27], %f184;\n"
    "  bra.uni   $L__BB1_234;\n"
    "$L__BB1_262:\n"
    "  setp.ge.s32   %p159, %r385, %r41;\n"
    "  @%p159 bra   $L__BB1_266;\n"
    "  setp.eq.s32   %p160, %r24, 0;\n"
    "  sub.f32   %f407, %f458, %f530;\n"
    "  mul.f32   %f408, %f183, %f407;\n"
    "  add.f32   %f409, %f408, %f463;\n"
    "  setp.eq.s64   %p161, %rd45, 0;\n"
    "  selp.f32   %f192, %f408, %f409, %p161;\n"
    "  @%p160 bra   $L__BB1_265;\n"
    "  bra.uni   $L__BB1_264;\n"
    "$L__BB1_265:\n"
    "  st.global.f32   [%rd27], %f192;\n"
    "  bra.uni   $L__BB1_266;\n"
    "$L__BB1_232:\n"
    "  cvt.rn.bf16.f32 %rs9, %f184;\n"
    "  st.global.u16   [%rd26], %rs9;\n"
    "$L__BB1_234:\n"
    "  mov.u32 %r434, %tid.x;\n"
    "  mov.u32 %r437, %ntid.x;\n"
    "  add.s32   %r26, %r437, %r434;\n"
    "  setp.ge.s32   %p138, %r26, %r41;\n"
    "  @%p138 bra   $L__BB1_238;\n"
    "  setp.eq.s32   %p139, %r24, 0;\n"
    "  sub.f32   %f372, %f467, %f530;\n"
    "  mul.f32   %f373, %f183, %f372;\n"
    "  mul.f32   %f374, %f373, %f471;\n"
    "  add.f32   %f375, %f374, %f472;\n"
    "  setp.eq.s64   %p140, %rd45, 0;\n"
    "  selp.f32   %f185, %f374, %f375, %p140;\n"
    "  cvt.s64.s32   %rd249, %r26;\n"
    "  add.s64   %rd28, %rd9, %rd249;\n"
    "  @%p139 bra   $L__BB1_237;\n"
    "  bra.uni   $L__BB1_236;\n"
    "$L__BB1_237:\n"
    "  shl.b64   %rd252, %rd28, 2;\n"
    "  add.s64   %rd253, %rd7, %rd252;\n"
    "  st.global.f32   [%rd253], %f185;\n"
    "  bra.uni   $L__BB1_238;\n"
    "$L__BB1_236:\n"
    "  cvt.rn.bf16.f32 %rs10, %f185;\n"
    "  shl.b64   %rd250, %rd28, 1;\n"
    "  add.s64   %rd251, %rd7, %rd250;\n"
    "  st.global.u16   [%rd251], %rs10;\n"
    "$L__BB1_238:\n"
    "  mov.u32 %r440, %tid.x;\n"
    "  mov.u32 %r443, %ntid.x;\n"
    "  shl.b32   %r446, %r443, 1;\n"
    "  add.s32   %r27, %r446, %r440;\n"
    "  setp.ge.s32   %p141, %r27, %r41;\n"
    "  @%p141 bra   $L__BB1_242;\n"
    "  setp.eq.s32   %p142, %r24, 0;\n"
    "  sub.f32   %f377, %f476, %f530;\n"
    "  mul.f32   %f378, %f183, %f377;\n"
    "  mul.f32   %f379, %f378, %f480;\n"
    "  add.f32   %f380, %f379, %f481;\n"
    "  setp.eq.s64   %p143, %rd45, 0;\n"
    "  selp.f32   %f186, %f379, %f380, %p143;\n"
    "  cvt.s64.s32   %rd254, %r27;\n"
    "  add.s64   %rd29, %rd9, %rd254;\n"
    "  @%p142 bra   $L__BB1_241;\n"
    "  bra.uni   $L__BB1_240;\n"
    "$L__BB1_241:\n"
    "  shl.b64   %rd257, %rd29, 2;\n"
    "  add.s64   %rd258, %rd7, %rd257;\n"
    "  st.global.f32   [%rd258], %f186;\n"
    "  bra.uni   $L__BB1_242;\n"
    "$L__BB1_240:\n"
    "  cvt.rn.bf16.f32 %rs11, %f186;\n"
    "  shl.b64   %rd255, %rd29, 1;\n"
    "  add.s64   %rd256, %rd7, %rd255;\n"
    "  st.global.u16   [%rd256], %rs11;\n"
    "$L__BB1_242:\n"
    "  mov.u32 %r447, %tid.x;\n"
    "  mov.u32 %r450, %ntid.x;\n"
    "  mad.lo.s32   %r28, %r450, 3, %r447;\n"
    "  setp.ge.s32   %p144, %r28, %r41;\n"
    "  @%p144 bra   $L__BB1_246;\n"
    "  setp.eq.s32   %p145, %r24, 0;\n"
    "  sub.f32   %f382, %f485, %f530;\n"
    "  mul.f32   %f383, %f183, %f382;\n"
    "  mul.f32   %f384, %f383, %f489;\n"
    "  add.f32   %f385, %f384, %f490;\n"
    "  setp.eq.s64   %p146, %rd45, 0;\n"
    "  selp.f32   %f187, %f384, %f385, %p146;\n"
    "  cvt.s64.s32   %rd259, %r28;\n"
    "  add.s64   %rd30, %rd9, %rd259;\n"
    "  @%p145 bra   $L__BB1_245;\n"
    "  bra.uni   $L__BB1_244;\n"
    "$L__BB1_245:\n"
    "  shl.b64   %rd262, %rd30, 2;\n"
    "  add.s64   %rd263, %rd7, %rd262;\n"
    "  st.global.f32   [%rd263], %f187;\n"
    "  bra.uni   $L__BB1_246;\n"
    "$L__BB1_244:\n"
    "  cvt.rn.bf16.f32 %rs12, %f187;\n"
    "  shl.b64   %rd260, %rd30, 1;\n"
    "  add.s64   %rd261, %rd7, %rd260;\n"
    "  st.global.u16   [%rd261], %rs12;\n"
    "$L__BB1_246:\n"
    "  mov.u32 %r453, %tid.x;\n"
    "  mov.u32 %r456, %ntid.x;\n"
    "  shl.b32   %r459, %r456, 2;\n"
    "  add.s32   %r29, %r459, %r453;\n"
    "  setp.ge.s32   %p147, %r29, %r41;\n"
    "  @%p147 bra   $L__BB1_250;\n"
    "  setp.eq.s32   %p148, %r24, 0;\n"
    "  sub.f32   %f387, %f494, %f530;\n"
    "  mul.f32   %f388, %f183, %f387;\n"
    "  mul.f32   %f389, %f388, %f498;\n"
    "  add.f32   %f390, %f389, %f499;\n"
    "  setp.eq.s64   %p149, %rd45, 0;\n"
    "  selp.f32   %f188, %f389, %f390, %p149;\n"
    "  cvt.s64.s32   %rd264, %r29;\n"
    "  add.s64   %rd31, %rd9, %rd264;\n"
    "  @%p148 bra   $L__BB1_249;\n"
    "  bra.uni   $L__BB1_248;\n"
    "$L__BB1_249:\n"
    "  shl.b64   %rd267, %rd31, 2;\n"
    "  add.s64   %rd268, %rd7, %rd267;\n"
    "  st.global.f32   [%rd268], %f188;\n"
    "  bra.uni   $L__BB1_250;\n"
    "$L__BB1_248:\n"
    "  cvt.rn.bf16.f32 %rs13, %f188;\n"
    "  shl.b64   %rd265, %rd31, 1;\n"
    "  add.s64   %rd266, %rd7, %rd265;\n"
    "  st.global.u16   [%rd266], %rs13;\n"
    "$L__BB1_250:\n"
    "  mov.u32 %r460, %tid.x;\n"
    "  mov.u32 %r463, %ntid.x;\n"
    "  mad.lo.s32   %r30, %r463, 5, %r460;\n"
    "  setp.ge.s32   %p150, %r30, %r41;\n"
    "  @%p150 bra   $L__BB1_254;\n"
    "  setp.eq.s32   %p151, %r24, 0;\n"
    "  sub.f32   %f392, %f503, %f530;\n"
    "  mul.f32   %f393, %f183, %f392;\n"
    "  mul.f32   %f394, %f393, %f507;\n"
    "  add.f32   %f395, %f394, %f508;\n"
    "  setp.eq.s64   %p152, %rd45, 0;\n"
    "  selp.f32   %f189, %f394, %f395, %p152;\n"
    "  cvt.s64.s32   %rd269, %r30;\n"
    "  add.s64   %rd32, %rd9, %rd269;\n"
    "  @%p151 bra   $L__BB1_253;\n"
    "  bra.uni   $L__BB1_252;\n"
    "$L__BB1_253:\n"
    "  shl.b64   %rd272, %rd32, 2;\n"
    "  add.s64   %rd273, %rd7, %rd272;\n"
    "  st.global.f32   [%rd273], %f189;\n"
    "  bra.uni   $L__BB1_254;\n"
    "$L__BB1_252:\n"
    "  cvt.rn.bf16.f32 %rs14, %f189;\n"
    "  shl.b64   %rd270, %rd32, 1;\n"
    "  add.s64   %rd271, %rd7, %rd270;\n"
    "  st.global.u16   [%rd271], %rs14;\n"
    "$L__BB1_254:\n"
    "  mov.u32 %r466, %tid.x;\n"
    "  mov.u32 %r469, %ntid.x;\n"
    "  mad.lo.s32   %r31, %r469, 6, %r466;\n"
    "  setp.ge.s32   %p153, %r31, %r41;\n"
    "  @%p153 bra   $L__BB1_258;\n"
    "  setp.eq.s32   %p154, %r24, 0;\n"
    "  sub.f32   %f397, %f512, %f530;\n"
    "  mul.f32   %f398, %f183, %f397;\n"
    "  mul.f32   %f399, %f398, %f516;\n"
    "  add.f32   %f400, %f399, %f517;\n"
    "  setp.eq.s64   %p155, %rd45, 0;\n"
    "  selp.f32   %f190, %f399, %f400, %p155;\n"
    "  cvt.s64.s32   %rd274, %r31;\n"
    "  add.s64   %rd33, %rd9, %rd274;\n"
    "  @%p154 bra   $L__BB1_257;\n"
    "  bra.uni   $L__BB1_256;\n"
    "$L__BB1_257:\n"
    "  shl.b64   %rd277, %rd33, 2;\n"
    "  add.s64   %rd278, %rd7, %rd277;\n"
    "  st.global.f32   [%rd278], %f190;\n"
    "  bra.uni   $L__BB1_258;\n"
    "$L__BB1_256:\n"
    "  cvt.rn.bf16.f32 %rs15, %f190;\n"
    "  shl.b64   %rd275, %rd33, 1;\n"
    "  add.s64   %rd276, %rd7, %rd275;\n"
    "  st.global.u16   [%rd276], %rs15;\n"
    "$L__BB1_258:\n"
    "  mov.u32 %r472, %tid.x;\n"
    "  mov.u32 %r475, %ntid.x;\n"
    "  mad.lo.s32   %r32, %r475, 7, %r472;\n"
    "  setp.ge.s32   %p156, %r32, %r41;\n"
    "  @%p156 bra   $L__BB1_294;\n"
    "  setp.eq.s32   %p157, %r24, 0;\n"
    "  sub.f32   %f402, %f521, %f530;\n"
    "  mul.f32   %f403, %f183, %f402;\n"
    "  mul.f32   %f404, %f403, %f525;\n"
    "  add.f32   %f405, %f404, %f526;\n"
    "  setp.eq.s64   %p158, %rd45, 0;\n"
    "  selp.f32   %f191, %f404, %f405, %p158;\n"
    "  cvt.s64.s32   %rd279, %r32;\n"
    "  add.s64   %rd34, %rd9, %rd279;\n"
    "  @%p157 bra   $L__BB1_261;\n"
    "  bra.uni   $L__BB1_260;\n"
    "$L__BB1_261:\n"
    "  shl.b64   %rd282, %rd34, 2;\n"
    "  add.s64   %rd283, %rd7, %rd282;\n"
    "  st.global.f32   [%rd283], %f191;\n"
    "  bra.uni   $L__BB1_294;\n"
    "$L__BB1_260:\n"
    "  cvt.rn.bf16.f32 %rs16, %f191;\n"
    "  shl.b64   %rd280, %rd34, 1;\n"
    "  add.s64   %rd281, %rd7, %rd280;\n"
    "  st.global.u16   [%rd281], %rs16;\n"
    "  bra.uni   $L__BB1_294;\n"
    "$L__BB1_264:\n"
    "  cvt.rn.bf16.f32 %rs17, %f192;\n"
    "  st.global.u16   [%rd26], %rs17;\n"
    "$L__BB1_266:\n"
    "  mov.u32 %r478, %tid.x;\n"
    "  mov.u32 %r481, %ntid.x;\n"
    "  add.s32   %r33, %r481, %r478;\n"
    "  setp.ge.s32   %p162, %r33, %r41;\n"
    "  @%p162 bra   $L__BB1_270;\n"
    "  setp.eq.s32   %p163, %r24, 0;\n"
    "  sub.f32   %f411, %f467, %f530;\n"
    "  mul.f32   %f412, %f183, %f411;\n"
    "  add.f32   %f413, %f412, %f472;\n"
    "  setp.eq.s64   %p164, %rd45, 0;\n"
    "  selp.f32   %f193, %f412, %f413, %p164;\n"
    "  cvt.s64.s32   %rd284, %r33;\n"
    "  add.s64   %rd35, %rd9, %rd284;\n"
    "  @%p163 bra   $L__BB1_269;\n"
    "  bra.uni   $L__BB1_268;\n"
    "$L__BB1_269:\n"
    "  shl.b64   %rd287, %rd35, 2;\n"
    "  add.s64   %rd288, %rd7, %rd287;\n"
    "  st.global.f32   [%rd288], %f193;\n"
    "  bra.uni   $L__BB1_270;\n"
    "$L__BB1_268:\n"
    "  cvt.rn.bf16.f32 %rs18, %f193;\n"
    "  shl.b64   %rd285, %rd35, 1;\n"
    "  add.s64   %rd286, %rd7, %rd285;\n"
    "  st.global.u16   [%rd286], %rs18;\n"
    "$L__BB1_270:\n"
    "  mov.u32 %r484, %tid.x;\n"
    "  mov.u32 %r487, %ntid.x;\n"
    "  shl.b32   %r490, %r487, 1;\n"
    "  add.s32   %r34, %r490, %r484;\n"
    "  setp.ge.s32   %p165, %r34, %r41;\n"
    "  @%p165 bra   $L__BB1_274;\n"
    "  setp.eq.s32   %p166, %r24, 0;\n"
    "  sub.f32   %f415, %f476, %f530;\n"
    "  mul.f32   %f416, %f183, %f415;\n"
    "  add.f32   %f417, %f416, %f481;\n"
    "  setp.eq.s64   %p167, %rd45, 0;\n"
    "  selp.f32   %f194, %f416, %f417, %p167;\n"
    "  cvt.s64.s32   %rd289, %r34;\n"
    "  add.s64   %rd36, %rd9, %rd289;\n"
    "  @%p166 bra   $L__BB1_273;\n"
    "  bra.uni   $L__BB1_272;\n"
    "$L__BB1_273:\n"
    "  shl.b64   %rd292, %rd36, 2;\n"
    "  add.s64   %rd293, %rd7, %rd292;\n"
    "  st.global.f32   [%rd293], %f194;\n"
    "  bra.uni   $L__BB1_274;\n"
    "$L__BB1_272:\n"
    "  cvt.rn.bf16.f32 %rs19, %f194;\n"
    "  shl.b64   %rd290, %rd36, 1;\n"
    "  add.s64   %rd291, %rd7, %rd290;\n"
    "  st.global.u16   [%rd291], %rs19;\n"
    "$L__BB1_274:\n"
    "  mov.u32 %r491, %tid.x;\n"
    "  mov.u32 %r494, %ntid.x;\n"
    "  mad.lo.s32   %r35, %r494, 3, %r491;\n"
    "  setp.ge.s32   %p168, %r35, %r41;\n"
    "  @%p168 bra   $L__BB1_278;\n"
    "  setp.eq.s32   %p169, %r24, 0;\n"
    "  sub.f32   %f419, %f485, %f530;\n"
    "  mul.f32   %f420, %f183, %f419;\n"
    "  add.f32   %f421, %f420, %f490;\n"
    "  setp.eq.s64   %p170, %rd45, 0;\n"
    "  selp.f32   %f195, %f420, %f421, %p170;\n"
    "  cvt.s64.s32   %rd294, %r35;\n"
    "  add.s64   %rd37, %rd9, %rd294;\n"
    "  @%p169 bra   $L__BB1_277;\n"
    "  bra.uni   $L__BB1_276;\n"
    "$L__BB1_277:\n"
    "  shl.b64   %rd297, %rd37, 2;\n"
    "  add.s64   %rd298, %rd7, %rd297;\n"
    "  st.global.f32   [%rd298], %f195;\n"
    "  bra.uni   $L__BB1_278;\n"
    "$L__BB1_276:\n"
    "  cvt.rn.bf16.f32 %rs20, %f195;\n"
    "  shl.b64   %rd295, %rd37, 1;\n"
    "  add.s64   %rd296, %rd7, %rd295;\n"
    "  st.global.u16   [%rd296], %rs20;\n"
    "$L__BB1_278:\n"
    "  mov.u32 %r497, %tid.x;\n"
    "  mov.u32 %r500, %ntid.x;\n"
    "  shl.b32   %r503, %r500, 2;\n"
    "  add.s32   %r36, %r503, %r497;\n"
    "  setp.ge.s32   %p171, %r36, %r41;\n"
    "  @%p171 bra   $L__BB1_282;\n"
    "  setp.eq.s32   %p172, %r24, 0;\n"
    "  sub.f32   %f423, %f494, %f530;\n"
    "  mul.f32   %f424, %f183, %f423;\n"
    "  add.f32   %f425, %f424, %f499;\n"
    "  setp.eq.s64   %p173, %rd45, 0;\n"
    "  selp.f32   %f196, %f424, %f425, %p173;\n"
    "  cvt.s64.s32   %rd299, %r36;\n"
    "  add.s64   %rd38, %rd9, %rd299;\n"
    "  @%p172 bra   $L__BB1_281;\n"
    "  bra.uni   $L__BB1_280;\n"
    "$L__BB1_281:\n"
    "  shl.b64   %rd302, %rd38, 2;\n"
    "  add.s64   %rd303, %rd7, %rd302;\n"
    "  st.global.f32   [%rd303], %f196;\n"
    "  bra.uni   $L__BB1_282;\n"
    "$L__BB1_280:\n"
    "  cvt.rn.bf16.f32 %rs21, %f196;\n"
    "  shl.b64   %rd300, %rd38, 1;\n"
    "  add.s64   %rd301, %rd7, %rd300;\n"
    "  st.global.u16   [%rd301], %rs21;\n"
    "$L__BB1_282:\n"
    "  mov.u32 %r504, %tid.x;\n"
    "  mov.u32 %r507, %ntid.x;\n"
    "  mad.lo.s32   %r37, %r507, 5, %r504;\n"
    "  setp.ge.s32   %p174, %r37, %r41;\n"
    "  @%p174 bra   $L__BB1_286;\n"
    "  setp.eq.s32   %p175, %r24, 0;\n"
    "  sub.f32   %f427, %f503, %f530;\n"
    "  mul.f32   %f428, %f183, %f427;\n"
    "  add.f32   %f429, %f428, %f508;\n"
    "  setp.eq.s64   %p176, %rd45, 0;\n"
    "  selp.f32   %f197, %f428, %f429, %p176;\n"
    "  cvt.s64.s32   %rd304, %r37;\n"
    "  add.s64   %rd39, %rd9, %rd304;\n"
    "  @%p175 bra   $L__BB1_285;\n"
    "  bra.uni   $L__BB1_284;\n"
    "$L__BB1_285:\n"
    "  shl.b64   %rd307, %rd39, 2;\n"
    "  add.s64   %rd308, %rd7, %rd307;\n"
    "  st.global.f32   [%rd308], %f197;\n"
    "  bra.uni   $L__BB1_286;\n"
    "$L__BB1_284:\n"
    "  cvt.rn.bf16.f32 %rs22, %f197;\n"
    "  shl.b64   %rd305, %rd39, 1;\n"
    "  add.s64   %rd306, %rd7, %rd305;\n"
    "  st.global.u16   [%rd306], %rs22;\n"
    "$L__BB1_286:\n"
    "  mov.u32 %r510, %tid.x;\n"
    "  mov.u32 %r513, %ntid.x;\n"
    "  mad.lo.s32   %r38, %r513, 6, %r510;\n"
    "  setp.ge.s32   %p177, %r38, %r41;\n"
    "  @%p177 bra   $L__BB1_290;\n"
    "  setp.eq.s32   %p178, %r24, 0;\n"
    "  sub.f32   %f431, %f512, %f530;\n"
    "  mul.f32   %f432, %f183, %f431;\n"
    "  add.f32   %f433, %f432, %f517;\n"
    "  setp.eq.s64   %p179, %rd45, 0;\n"
    "  selp.f32   %f198, %f432, %f433, %p179;\n"
    "  cvt.s64.s32   %rd309, %r38;\n"
    "  add.s64   %rd40, %rd9, %rd309;\n"
    "  @%p178 bra   $L__BB1_289;\n"
    "  bra.uni   $L__BB1_288;\n"
    "$L__BB1_289:\n"
    "  shl.b64   %rd312, %rd40, 2;\n"
    "  add.s64   %rd313, %rd7, %rd312;\n"
    "  st.global.f32   [%rd313], %f198;\n"
    "  bra.uni   $L__BB1_290;\n"
    "$L__BB1_288:\n"
    "  cvt.rn.bf16.f32 %rs23, %f198;\n"
    "  shl.b64   %rd310, %rd40, 1;\n"
    "  add.s64   %rd311, %rd7, %rd310;\n"
    "  st.global.u16   [%rd311], %rs23;\n"
    "$L__BB1_290:\n"
    "  mov.u32 %r516, %tid.x;\n"
    "  mov.u32 %r519, %ntid.x;\n"
    "  mad.lo.s32   %r39, %r519, 7, %r516;\n"
    "  setp.ge.s32   %p180, %r39, %r41;\n"
    "  @%p180 bra   $L__BB1_294;\n"
    "  setp.eq.s32   %p181, %r24, 0;\n"
    "  sub.f32   %f435, %f521, %f530;\n"
    "  mul.f32   %f436, %f183, %f435;\n"
    "  add.f32   %f437, %f436, %f526;\n"
    "  setp.eq.s64   %p182, %rd45, 0;\n"
    "  selp.f32   %f199, %f436, %f437, %p182;\n"
    "  cvt.s64.s32   %rd314, %r39;\n"
    "  add.s64   %rd41, %rd9, %rd314;\n"
    "  @%p181 bra   $L__BB1_293;\n"
    "  bra.uni   $L__BB1_292;\n"
    "$L__BB1_293:\n"
    "  shl.b64   %rd317, %rd41, 2;\n"
    "  add.s64   %rd318, %rd7, %rd317;\n"
    "  st.global.f32   [%rd318], %f199;\n"
    "  bra.uni   $L__BB1_294;\n"
    "$L__BB1_292:\n"
    "  cvt.rn.bf16.f32 %rs24, %f199;\n"
    "  shl.b64   %rd315, %rd41, 1;\n"
    "  add.s64   %rd316, %rd7, %rd315;\n"
    "  st.global.u16   [%rd316], %rs24;\n"
    "$L__BB1_294:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry alien_xf_rmsnorm_bwd(\n"
    "  .param .u64 alien_xf_rmsnorm_bwd_param_0,\n"
    "  .param .u64 alien_xf_rmsnorm_bwd_param_1,\n"
    "  .param .u64 alien_xf_rmsnorm_bwd_param_2,\n"
    "  .param .u64 alien_xf_rmsnorm_bwd_param_3,\n"
    "  .param .u64 alien_xf_rmsnorm_bwd_param_4,\n"
    "  .param .u64 alien_xf_rmsnorm_bwd_param_5,\n"
    "  .param .u64 alien_xf_rmsnorm_bwd_param_6,\n"
    "  .param .u64 alien_xf_rmsnorm_bwd_param_7,\n"
    "  .param .u32 alien_xf_rmsnorm_bwd_param_8,\n"
    "  .param .u32 alien_xf_rmsnorm_bwd_param_9,\n"
    "  .param .u32 alien_xf_rmsnorm_bwd_param_10\n"
    ")\n"
    "{\n"
    "  .reg .pred   %p<124>;\n"
    "  .reg .b16   %rs<17>;\n"
    "  .reg .f32   %f<584>;\n"
    "  .reg .b32   %r<692>;\n"
    "  .reg .b64   %rd<263>;\n"
    "  .shared .align 4 .b8 _ZZ20alien_xf_rmsnorm_bwdE2sh[4096];\n"
    "  ld.param.u64   %rd40, [alien_xf_rmsnorm_bwd_param_0];\n"
    "  ld.param.u64   %rd41, [alien_xf_rmsnorm_bwd_param_1];\n"
    "  ld.param.u64   %rd35, [alien_xf_rmsnorm_bwd_param_2];\n"
    "  ld.param.u64   %rd36, [alien_xf_rmsnorm_bwd_param_3];\n"
    "  ld.param.u64   %rd37, [alien_xf_rmsnorm_bwd_param_4];\n"
    "  ld.param.u64   %rd42, [alien_xf_rmsnorm_bwd_param_5];\n"
    "  ld.param.u64   %rd38, [alien_xf_rmsnorm_bwd_param_6];\n"
    "  ld.param.u64   %rd39, [alien_xf_rmsnorm_bwd_param_7];\n"
    "  ld.param.u32   %r55, [alien_xf_rmsnorm_bwd_param_8];\n"
    "  ld.param.u32   %r56, [alien_xf_rmsnorm_bwd_param_9];\n"
    "  ld.param.u32   %r57, [alien_xf_rmsnorm_bwd_param_10];\n"
    "  cvta.to.global.u64   %rd1, %rd40;\n"
    "  cvta.to.global.u64   %rd2, %rd38;\n"
    "  cvta.to.global.u64   %rd3, %rd37;\n"
    "  cvta.to.global.u64   %rd4, %rd35;\n"
    "  cvta.to.global.u64   %rd5, %rd41;\n"
    "  cvta.to.global.u64   %rd6, %rd42;\n"
    "  mov.u32 %r58, %ctaid.x;\n"
    "  mov.u32 %r62, %ntid.y;\n"
    "  mul.lo.s32   %r683, %r62, %r58;\n"
    "  setp.ge.s32   %p1, %r683, %r55;\n"
    "  mov.f32   %f560, 0f00000000;\n"
    "  mov.f32   %f561, %f560;\n"
    "  mov.f32   %f562, %f560;\n"
    "  mov.f32   %f563, %f560;\n"
    "  mov.f32   %f564, %f560;\n"
    "  mov.f32   %f565, %f560;\n"
    "  mov.f32   %f566, %f560;\n"
    "  mov.f32   %f567, %f560;\n"
    "  @%p1 bra   $L__BB2_222;\n"
    "  cvt.s64.s32   %rd7, %r56;\n"
    "  and.b32    %r2, %r57, 2;\n"
    "  and.b32    %r3, %r57, 1;\n"
    "  and.b32    %r4, %r57, 4;\n"
    "  and.b32    %r5, %r57, 8;\n"
    "  and.b32    %r6, %r57, 16;\n"
    "  and.b32    %r7, %r57, 32;\n"
    "  cvta.to.global.u64   %rd8, %rd36;\n"
    "  mov.f32   %f560, 0f00000000;\n"
    "  mov.u32 %r65, %tid.y;\n"
    "  mov.u32 %r68, %tid.x;\n"
    "  mov.u32 %r126, %ntid.x;\n"
    "  add.s32   %r10, %r126, %r68;\n"
    "  mov.u32 %r363, %nctaid.x;\n"
    "  mov.u32 %r367, %ntid.y;\n"
    "$L__BB2_2:\n"
    "  mov.f32   %f456, 0f00000000;\n"
    "  add.s32   %r67, %r65, %r683;\n"
    "  setp.ge.s32   %p2, %r67, %r55;\n"
    "  cvt.s64.s32   %rd9, %r67;\n"
    "  mul.lo.s64   %rd10, %rd9, %rd7;\n"
    "  @%p2 bra   $L__BB2_4;\n"
    "  shl.b64   %rd43, %rd9, 2;\n"
    "  add.s64   %rd44, %rd8, %rd43;\n"
    "  ld.global.f32   %f456, [%rd44];\n"
    "$L__BB2_4:\n"
    "  add.s32   %r678, %r65, %r683;\n"
    "  cvt.s64.s32   %rd262, %r678;\n"
    "  cvt.u32.u64   %r74, %rd262;\n"
    "  setp.lt.s32   %p3, %r74, %r55;\n"
    "  mov.f32   %f525, 0f00000000;\n"
    "  mov.f32   %f533, 0f00000000;\n"
    "  @%p3 bra   $L__BB2_6;\n"
    "  bra.uni   $L__BB2_5;\n"
    "$L__BB2_6:\n"
    "  setp.ge.s32   %p4, %r68, %r56;\n"
    "  mov.f32   %f531, 0f00000000;\n"
    "  mov.f32   %f532, %f531;\n"
    "  mov.f32   %f540, %f531;\n"
    "  mov.f32   %f472, %f531;\n"
    "  @%p4 bra   $L__BB2_19;\n"
    "  setp.eq.s32   %p5, %r2, 0;\n"
    "  cvt.s64.s32   %rd11, %r68;\n"
    "  add.s64   %rd12, %rd10, %rd11;\n"
    "  @%p5 bra   $L__BB2_9;\n"
    "  bra.uni   $L__BB2_8;\n"
    "$L__BB2_9:\n"
    "  shl.b64   %rd47, %rd12, 2;\n"
    "  add.s64   %rd48, %rd5, %rd47;\n"
    "  ld.global.f32   %f457, [%rd48];\n"
    "  bra.uni   $L__BB2_10;\n"
    "$L__BB2_5:\n"
    "  mov.f32   %f526, 0f00000000;\n"
    "  mov.f32   %f527, %f526;\n"
    "  mov.f32   %f528, %f526;\n"
    "  mov.f32   %f529, %f526;\n"
    "  mov.f32   %f530, %f526;\n"
    "  mov.f32   %f531, %f526;\n"
    "  mov.f32   %f532, %f526;\n"
    "  mov.f32   %f534, %f526;\n"
    "  mov.f32   %f535, %f526;\n"
    "  mov.f32   %f536, %f526;\n"
    "  mov.f32   %f537, %f526;\n"
    "  mov.f32   %f538, %f526;\n"
    "  mov.f32   %f539, %f526;\n"
    "  mov.f32   %f540, %f526;\n"
    "  mov.f32   %f472, %f526;\n"
    "  bra.uni   $L__BB2_110;\n"
    "$L__BB2_8:\n"
    "  shl.b64   %rd45, %rd12, 1;\n"
    "  add.s64   %rd46, %rd5, %rd45;\n"
    "  ld.global.u16   %r118, [%rd46];\n"
    "  shl.b32   %r117, %r118, 16;\n"
    "  mov.b32 %f457, %r117;\n"
    "$L__BB2_10:\n"
    "  mul.f32   %f540, %f456, %f457;\n"
    "  setp.eq.s32   %p6, %r3, 0;\n"
    "  @%p6 bra   $L__BB2_12;\n"
    "  bra.uni   $L__BB2_11;\n"
    "$L__BB2_12:\n"
    "  shl.b64   %rd51, %rd12, 2;\n"
    "  add.s64   %rd52, %rd1, %rd51;\n"
    "  ld.global.f32   %f458, [%rd52];\n"
    "  bra.uni   $L__BB2_13;\n"
    "$L__BB2_11:\n"
    "  shl.b64   %rd49, %rd12, 1;\n"
    "  add.s64   %rd50, %rd1, %rd49;\n"
    "  ld.global.u16   %r120, [%rd50];\n"
    "  shl.b32   %r119, %r120, 16;\n"
    "  mov.b32 %f458, %r119;\n"
    "$L__BB2_13:\n"
    "  setp.eq.s64   %p7, %rd35, 0;\n"
    "  mov.f32   %f532, %f458;\n"
    "  @%p7 bra   $L__BB2_18;\n"
    "  setp.eq.s32   %p8, %r4, 0;\n"
    "  @%p8 bra   $L__BB2_16;\n"
    "  bra.uni   $L__BB2_15;\n"
    "$L__BB2_16:\n"
    "  shl.b64   %rd55, %rd11, 2;\n"
    "  add.s64   %rd56, %rd4, %rd55;\n"
    "  ld.global.f32   %f459, [%rd56];\n"
    "  bra.uni   $L__BB2_17;\n"
    "$L__BB2_15:\n"
    "  shl.b64   %rd53, %rd11, 1;\n"
    "  add.s64   %rd54, %rd4, %rd53;\n"
    "  ld.global.u16   %r122, [%rd54];\n"
    "  shl.b32   %r121, %r122, 16;\n"
    "  mov.b32 %f459, %r121;\n"
    "$L__BB2_17:\n"
    "  mul.f32   %f532, %f458, %f459;\n"
    "$L__BB2_18:\n"
    "  fma.rn.f32   %f567, %f540, %f458, %f567;\n"
    "  fma.rn.f32   %f472, %f540, %f532, 0f00000000;\n"
    "$L__BB2_19:\n"
    "  setp.ge.s32   %p9, %r10, %r56;\n"
    "  mov.f32   %f539, %f531;\n"
    "  @%p9 bra   $L__BB2_32;\n"
    "  setp.eq.s32   %p10, %r2, 0;\n"
    "  cvt.s64.s32   %rd13, %r10;\n"
    "  add.s64   %rd14, %rd10, %rd13;\n"
    "  @%p10 bra   $L__BB2_22;\n"
    "  bra.uni   $L__BB2_21;\n"
    "$L__BB2_22:\n"
    "  shl.b64   %rd59, %rd14, 2;\n"
    "  add.s64   %rd60, %rd5, %rd59;\n"
    "  ld.global.f32   %f465, [%rd60];\n"
    "  bra.uni   $L__BB2_23;\n"
    "$L__BB2_21:\n"
    "  shl.b64   %rd57, %rd14, 1;\n"
    "  add.s64   %rd58, %rd5, %rd57;\n"
    "  ld.global.u16   %r130, [%rd58];\n"
    "  shl.b32   %r129, %r130, 16;\n"
    "  mov.b32 %f465, %r129;\n"
    "$L__BB2_23:\n"
    "  mul.f32   %f539, %f456, %f465;\n"
    "  setp.eq.s32   %p11, %r3, 0;\n"
    "  @%p11 bra   $L__BB2_25;\n"
    "  bra.uni   $L__BB2_24;\n"
    "$L__BB2_25:\n"
    "  shl.b64   %rd63, %rd14, 2;\n"
    "  add.s64   %rd64, %rd1, %rd63;\n"
    "  ld.global.f32   %f466, [%rd64];\n"
    "  bra.uni   $L__BB2_26;\n"
    "$L__BB2_24:\n"
    "  shl.b64   %rd61, %rd14, 1;\n"
    "  add.s64   %rd62, %rd1, %rd61;\n"
    "  ld.global.u16   %r132, [%rd62];\n"
    "  shl.b32   %r131, %r132, 16;\n"
    "  mov.b32 %f466, %r131;\n"
    "$L__BB2_26:\n"
    "  setp.eq.s64   %p12, %rd35, 0;\n"
    "  mov.f32   %f531, %f466;\n"
    "  @%p12 bra   $L__BB2_31;\n"
    "  setp.eq.s32   %p13, %r4, 0;\n"
    "  @%p13 bra   $L__BB2_29;\n"
    "  bra.uni   $L__BB2_28;\n"
    "$L__BB2_29:\n"
    "  shl.b64   %rd67, %rd13, 2;\n"
    "  add.s64   %rd68, %rd4, %rd67;\n"
    "  ld.global.f32   %f467, [%rd68];\n"
    "  bra.uni   $L__BB2_30;\n"
    "$L__BB2_28:\n"
    "  shl.b64   %rd65, %rd13, 1;\n"
    "  add.s64   %rd66, %rd4, %rd65;\n"
    "  ld.global.u16   %r134, [%rd66];\n"
    "  shl.b32   %r133, %r134, 16;\n"
    "  mov.b32 %f467, %r133;\n"
    "$L__BB2_30:\n"
    "  mul.f32   %f531, %f466, %f467;\n"
    "$L__BB2_31:\n"
    "  fma.rn.f32   %f566, %f539, %f466, %f566;\n"
    "  fma.rn.f32   %f472, %f539, %f531, %f472;\n"
    "$L__BB2_32:\n"
    "  shl.b32   %r141, %r126, 1;\n"
    "  add.s32   %r11, %r141, %r68;\n"
    "  setp.ge.s32   %p14, %r11, %r56;\n"
    "  mov.f32   %f529, 0f00000000;\n"
    "  mov.f32   %f530, %f529;\n"
    "  mov.f32   %f538, %f529;\n"
    "  @%p14 bra   $L__BB2_45;\n"
    "  setp.eq.s32   %p15, %r2, 0;\n"
    "  cvt.s64.s32   %rd15, %r11;\n"
    "  add.s64   %rd16, %rd10, %rd15;\n"
    "  @%p15 bra   $L__BB2_35;\n"
    "  bra.uni   $L__BB2_34;\n"
    "$L__BB2_35:\n"
    "  shl.b64   %rd71, %rd16, 2;\n"
    "  add.s64   %rd72, %rd5, %rd71;\n"
    "  ld.global.f32   %f473, [%rd72];\n"
    "  bra.uni   $L__BB2_36;\n"
    "$L__BB2_34:\n"
    "  shl.b64   %rd69, %rd16, 1;\n"
    "  add.s64   %rd70, %rd5, %rd69;\n"
    "  ld.global.u16   %r143, [%rd70];\n"
    "  shl.b32   %r142, %r143, 16;\n"
    "  mov.b32 %f473, %r142;\n"
    "$L__BB2_36:\n"
    "  mul.f32   %f538, %f456, %f473;\n"
    "  setp.eq.s32   %p16, %r3, 0;\n"
    "  @%p16 bra   $L__BB2_38;\n"
    "  bra.uni   $L__BB2_37;\n"
    "$L__BB2_38:\n"
    "  shl.b64   %rd75, %rd16, 2;\n"
    "  add.s64   %rd76, %rd1, %rd75;\n"
    "  ld.global.f32   %f474, [%rd76];\n"
    "  bra.uni   $L__BB2_39;\n"
    "$L__BB2_37:\n"
    "  shl.b64   %rd73, %rd16, 1;\n"
    "  add.s64   %rd74, %rd1, %rd73;\n"
    "  ld.global.u16   %r145, [%rd74];\n"
    "  shl.b32   %r144, %r145, 16;\n"
    "  mov.b32 %f474, %r144;\n"
    "$L__BB2_39:\n"
    "  setp.eq.s64   %p17, %rd35, 0;\n"
    "  mov.f32   %f530, %f474;\n"
    "  @%p17 bra   $L__BB2_44;\n"
    "  setp.eq.s32   %p18, %r4, 0;\n"
    "  @%p18 bra   $L__BB2_42;\n"
    "  bra.uni   $L__BB2_41;\n"
    "$L__BB2_42:\n"
    "  shl.b64   %rd79, %rd15, 2;\n"
    "  add.s64   %rd80, %rd4, %rd79;\n"
    "  ld.global.f32   %f475, [%rd80];\n"
    "  bra.uni   $L__BB2_43;\n"
    "$L__BB2_41:\n"
    "  shl.b64   %rd77, %rd15, 1;\n"
    "  add.s64   %rd78, %rd4, %rd77;\n"
    "  ld.global.u16   %r147, [%rd78];\n"
    "  shl.b32   %r146, %r147, 16;\n"
    "  mov.b32 %f475, %r146;\n"
    "$L__BB2_43:\n"
    "  mul.f32   %f530, %f474, %f475;\n"
    "$L__BB2_44:\n"
    "  fma.rn.f32   %f565, %f538, %f474, %f565;\n"
    "  fma.rn.f32   %f472, %f538, %f530, %f472;\n"
    "$L__BB2_45:\n"
    "  mad.lo.s32   %r12, %r126, 3, %r68;\n"
    "  setp.ge.s32   %p19, %r12, %r56;\n"
    "  mov.f32   %f537, %f529;\n"
    "  @%p19 bra   $L__BB2_58;\n"
    "  setp.eq.s32   %p20, %r2, 0;\n"
    "  cvt.s64.s32   %rd17, %r12;\n"
    "  add.s64   %rd18, %rd10, %rd17;\n"
    "  @%p20 bra   $L__BB2_48;\n"
    "  bra.uni   $L__BB2_47;\n"
    "$L__BB2_48:\n"
    "  shl.b64   %rd83, %rd18, 2;\n"
    "  add.s64   %rd84, %rd5, %rd83;\n"
    "  ld.global.f32   %f481, [%rd84];\n"
    "  bra.uni   $L__BB2_49;\n"
    "$L__BB2_47:\n"
    "  shl.b64   %rd81, %rd18, 1;\n"
    "  add.s64   %rd82, %rd5, %rd81;\n"
    "  ld.global.u16   %r155, [%rd82];\n"
    "  shl.b32   %r154, %r155, 16;\n"
    "  mov.b32 %f481, %r154;\n"
    "$L__BB2_49:\n"
    "  mul.f32   %f537, %f456, %f481;\n"
    "  setp.eq.s32   %p21, %r3, 0;\n"
    "  @%p21 bra   $L__BB2_51;\n"
    "  bra.uni   $L__BB2_50;\n"
    "$L__BB2_51:\n"
    "  shl.b64   %rd87, %rd18, 2;\n"
    "  add.s64   %rd88, %rd1, %rd87;\n"
    "  ld.global.f32   %f482, [%rd88];\n"
    "  bra.uni   $L__BB2_52;\n"
    "$L__BB2_50:\n"
    "  shl.b64   %rd85, %rd18, 1;\n"
    "  add.s64   %rd86, %rd1, %rd85;\n"
    "  ld.global.u16   %r157, [%rd86];\n"
    "  shl.b32   %r156, %r157, 16;\n"
    "  mov.b32 %f482, %r156;\n"
    "$L__BB2_52:\n"
    "  setp.eq.s64   %p22, %rd35, 0;\n"
    "  mov.f32   %f529, %f482;\n"
    "  @%p22 bra   $L__BB2_57;\n"
    "  setp.eq.s32   %p23, %r4, 0;\n"
    "  @%p23 bra   $L__BB2_55;\n"
    "  bra.uni   $L__BB2_54;\n"
    "$L__BB2_55:\n"
    "  shl.b64   %rd91, %rd17, 2;\n"
    "  add.s64   %rd92, %rd4, %rd91;\n"
    "  ld.global.f32   %f483, [%rd92];\n"
    "  bra.uni   $L__BB2_56;\n"
    "$L__BB2_54:\n"
    "  shl.b64   %rd89, %rd17, 1;\n"
    "  add.s64   %rd90, %rd4, %rd89;\n"
    "  ld.global.u16   %r159, [%rd90];\n"
    "  shl.b32   %r158, %r159, 16;\n"
    "  mov.b32 %f483, %r158;\n"
    "$L__BB2_56:\n"
    "  mul.f32   %f529, %f482, %f483;\n"
    "$L__BB2_57:\n"
    "  fma.rn.f32   %f564, %f537, %f482, %f564;\n"
    "  fma.rn.f32   %f472, %f537, %f529, %f472;\n"
    "$L__BB2_58:\n"
    "  shl.b32   %r166, %r126, 2;\n"
    "  add.s32   %r13, %r166, %r68;\n"
    "  setp.ge.s32   %p24, %r13, %r56;\n"
    "  mov.f32   %f527, 0f00000000;\n"
    "  mov.f32   %f528, %f527;\n"
    "  mov.f32   %f536, %f527;\n"
    "  @%p24 bra   $L__BB2_71;\n"
    "  setp.eq.s32   %p25, %r2, 0;\n"
    "  cvt.s64.s32   %rd19, %r13;\n"
    "  add.s64   %rd20, %rd10, %rd19;\n"
    "  @%p25 bra   $L__BB2_61;\n"
    "  bra.uni   $L__BB2_60;\n"
    "$L__BB2_61:\n"
    "  shl.b64   %rd95, %rd20, 2;\n"
    "  add.s64   %rd96, %rd5, %rd95;\n"
    "  ld.global.f32   %f489, [%rd96];\n"
    "  bra.uni   $L__BB2_62;\n"
    "$L__BB2_60:\n"
    "  shl.b64   %rd93, %rd20, 1;\n"
    "  add.s64   %rd94, %rd5, %rd93;\n"
    "  ld.global.u16   %r168, [%rd94];\n"
    "  shl.b32   %r167, %r168, 16;\n"
    "  mov.b32 %f489, %r167;\n"
    "$L__BB2_62:\n"
    "  mul.f32   %f536, %f456, %f489;\n"
    "  setp.eq.s32   %p26, %r3, 0;\n"
    "  @%p26 bra   $L__BB2_64;\n"
    "  bra.uni   $L__BB2_63;\n"
    "$L__BB2_64:\n"
    "  shl.b64   %rd99, %rd20, 2;\n"
    "  add.s64   %rd100, %rd1, %rd99;\n"
    "  ld.global.f32   %f490, [%rd100];\n"
    "  bra.uni   $L__BB2_65;\n"
    "$L__BB2_63:\n"
    "  shl.b64   %rd97, %rd20, 1;\n"
    "  add.s64   %rd98, %rd1, %rd97;\n"
    "  ld.global.u16   %r170, [%rd98];\n"
    "  shl.b32   %r169, %r170, 16;\n"
    "  mov.b32 %f490, %r169;\n"
    "$L__BB2_65:\n"
    "  setp.eq.s64   %p27, %rd35, 0;\n"
    "  mov.f32   %f528, %f490;\n"
    "  @%p27 bra   $L__BB2_70;\n"
    "  setp.eq.s32   %p28, %r4, 0;\n"
    "  @%p28 bra   $L__BB2_68;\n"
    "  bra.uni   $L__BB2_67;\n"
    "$L__BB2_68:\n"
    "  shl.b64   %rd103, %rd19, 2;\n"
    "  add.s64   %rd104, %rd4, %rd103;\n"
    "  ld.global.f32   %f491, [%rd104];\n"
    "  bra.uni   $L__BB2_69;\n"
    "$L__BB2_67:\n"
    "  shl.b64   %rd101, %rd19, 1;\n"
    "  add.s64   %rd102, %rd4, %rd101;\n"
    "  ld.global.u16   %r172, [%rd102];\n"
    "  shl.b32   %r171, %r172, 16;\n"
    "  mov.b32 %f491, %r171;\n"
    "$L__BB2_69:\n"
    "  mul.f32   %f528, %f490, %f491;\n"
    "$L__BB2_70:\n"
    "  fma.rn.f32   %f563, %f536, %f490, %f563;\n"
    "  fma.rn.f32   %f472, %f536, %f528, %f472;\n"
    "$L__BB2_71:\n"
    "  mad.lo.s32   %r14, %r126, 5, %r68;\n"
    "  setp.ge.s32   %p29, %r14, %r56;\n"
    "  mov.f32   %f535, %f527;\n"
    "  @%p29 bra   $L__BB2_84;\n"
    "  setp.eq.s32   %p30, %r2, 0;\n"
    "  cvt.s64.s32   %rd21, %r14;\n"
    "  add.s64   %rd22, %rd10, %rd21;\n"
    "  @%p30 bra   $L__BB2_74;\n"
    "  bra.uni   $L__BB2_73;\n"
    "$L__BB2_74:\n"
    "  shl.b64   %rd107, %rd22, 2;\n"
    "  add.s64   %rd108, %rd5, %rd107;\n"
    "  ld.global.f32   %f497, [%rd108];\n"
    "  bra.uni   $L__BB2_75;\n"
    "$L__BB2_73:\n"
    "  shl.b64   %rd105, %rd22, 1;\n"
    "  add.s64   %rd106, %rd5, %rd105;\n"
    "  ld.global.u16   %r180, [%rd106];\n"
    "  shl.b32   %r179, %r180, 16;\n"
    "  mov.b32 %f497, %r179;\n"
    "$L__BB2_75:\n"
    "  setp.eq.s32   %p31, %r3, 0;\n"
    "  @%p31 bra   $L__BB2_77;\n"
    "  bra.uni   $L__BB2_76;\n"
    "$L__BB2_77:\n"
    "  shl.b64   %rd111, %rd22, 2;\n"
    "  add.s64   %rd112, %rd1, %rd111;\n"
    "  ld.global.f32   %f498, [%rd112];\n"
    "  bra.uni   $L__BB2_78;\n"
    "$L__BB2_76:\n"
    "  shl.b64   %rd109, %rd22, 1;\n"
    "  add.s64   %rd110, %rd1, %rd109;\n"
    "  ld.global.u16   %r182, [%rd110];\n"
    "  shl.b32   %r181, %r182, 16;\n"
    "  mov.b32 %f498, %r181;\n"
    "$L__BB2_78:\n"
    "  setp.eq.s64   %p32, %rd35, 0;\n"
    "  mov.f32   %f527, %f498;\n"
    "  @%p32 bra   $L__BB2_83;\n"
    "  setp.eq.s32   %p33, %r4, 0;\n"
    "  @%p33 bra   $L__BB2_81;\n"
    "  bra.uni   $L__BB2_80;\n"
    "$L__BB2_81:\n"
    "  shl.b64   %rd115, %rd21, 2;\n"
    "  add.s64   %rd116, %rd4, %rd115;\n"
    "  ld.global.f32   %f499, [%rd116];\n"
    "  bra.uni   $L__BB2_82;\n"
    "$L__BB2_80:\n"
    "  shl.b64   %rd113, %rd21, 1;\n"
    "  add.s64   %rd114, %rd4, %rd113;\n"
    "  ld.global.u16   %r184, [%rd114];\n"
    "  shl.b32   %r183, %r184, 16;\n"
    "  mov.b32 %f499, %r183;\n"
    "$L__BB2_82:\n"
    "  mul.f32   %f527, %f498, %f499;\n"
    "$L__BB2_83:\n"
    "  mul.f32   %f535, %f456, %f497;\n"
    "  fma.rn.f32   %f562, %f535, %f498, %f562;\n"
    "  fma.rn.f32   %f472, %f535, %f527, %f472;\n"
    "$L__BB2_84:\n"
    "  mad.lo.s32   %r15, %r126, 6, %r68;\n"
    "  setp.ge.s32   %p34, %r15, %r56;\n"
    "  mov.f32   %f526, 0f00000000;\n"
    "  mov.f32   %f534, %f526;\n"
    "  @%p34 bra   $L__BB2_97;\n"
    "  setp.eq.s32   %p35, %r2, 0;\n"
    "  cvt.s64.s32   %rd23, %r15;\n"
    "  add.s64   %rd24, %rd10, %rd23;\n"
    "  @%p35 bra   $L__BB2_87;\n"
    "  bra.uni   $L__BB2_86;\n"
    "$L__BB2_87:\n"
    "  shl.b64   %rd119, %rd24, 2;\n"
    "  add.s64   %rd120, %rd5, %rd119;\n"
    "  ld.global.f32   %f505, [%rd120];\n"
    "  bra.uni   $L__BB2_88;\n"
    "$L__BB2_86:\n"
    "  shl.b64   %rd117, %rd24, 1;\n"
    "  add.s64   %rd118, %rd5, %rd117;\n"
    "  ld.global.u16   %r192, [%rd118];\n"
    "  shl.b32   %r191, %r192, 16;\n"
    "  mov.b32 %f505, %r191;\n"
    "$L__BB2_88:\n"
    "  setp.eq.s32   %p36, %r3, 0;\n"
    "  @%p36 bra   $L__BB2_90;\n"
    "  bra.uni   $L__BB2_89;\n"
    "$L__BB2_90:\n"
    "  shl.b64   %rd123, %rd24, 2;\n"
    "  add.s64   %rd124, %rd1, %rd123;\n"
    "  ld.global.f32   %f506, [%rd124];\n"
    "  bra.uni   $L__BB2_91;\n"
    "$L__BB2_89:\n"
    "  shl.b64   %rd121, %rd24, 1;\n"
    "  add.s64   %rd122, %rd1, %rd121;\n"
    "  ld.global.u16   %r194, [%rd122];\n"
    "  shl.b32   %r193, %r194, 16;\n"
    "  mov.b32 %f506, %r193;\n"
    "$L__BB2_91:\n"
    "  setp.eq.s64   %p37, %rd35, 0;\n"
    "  mov.f32   %f526, %f506;\n"
    "  @%p37 bra   $L__BB2_96;\n"
    "  setp.eq.s32   %p38, %r4, 0;\n"
    "  @%p38 bra   $L__BB2_94;\n"
    "  bra.uni   $L__BB2_93;\n"
    "$L__BB2_94:\n"
    "  shl.b64   %rd127, %rd23, 2;\n"
    "  add.s64   %rd128, %rd4, %rd127;\n"
    "  ld.global.f32   %f507, [%rd128];\n"
    "  bra.uni   $L__BB2_95;\n"
    "$L__BB2_93:\n"
    "  shl.b64   %rd125, %rd23, 1;\n"
    "  add.s64   %rd126, %rd4, %rd125;\n"
    "  ld.global.u16   %r196, [%rd126];\n"
    "  shl.b32   %r195, %r196, 16;\n"
    "  mov.b32 %f507, %r195;\n"
    "$L__BB2_95:\n"
    "  mul.f32   %f526, %f506, %f507;\n"
    "$L__BB2_96:\n"
    "  mul.f32   %f534, %f456, %f505;\n"
    "  fma.rn.f32   %f561, %f534, %f506, %f561;\n"
    "  fma.rn.f32   %f472, %f534, %f526, %f472;\n"
    "$L__BB2_97:\n"
    "  mov.f32   %f533, 0f00000000;\n"
    "  mov.f32   %f525, 0f00000000;\n"
    "  mad.lo.s32   %r16, %r126, 7, %r68;\n"
    "  setp.ge.s32   %p39, %r16, %r56;\n"
    "  @%p39 bra   $L__BB2_110;\n"
    "  setp.eq.s32   %p40, %r2, 0;\n"
    "  cvt.s64.s32   %rd25, %r16;\n"
    "  add.s64   %rd26, %rd10, %rd25;\n"
    "  @%p40 bra   $L__BB2_100;\n"
    "  bra.uni   $L__BB2_99;\n"
    "$L__BB2_100:\n"
    "  shl.b64   %rd131, %rd26, 2;\n"
    "  add.s64   %rd132, %rd5, %rd131;\n"
    "  ld.global.f32   %f513, [%rd132];\n"
    "  bra.uni   $L__BB2_101;\n"
    "$L__BB2_99:\n"
    "  shl.b64   %rd129, %rd26, 1;\n"
    "  add.s64   %rd130, %rd5, %rd129;\n"
    "  ld.global.u16   %r204, [%rd130];\n"
    "  shl.b32   %r203, %r204, 16;\n"
    "  mov.b32 %f513, %r203;\n"
    "$L__BB2_101:\n"
    "  setp.eq.s32   %p41, %r3, 0;\n"
    "  @%p41 bra   $L__BB2_103;\n"
    "  bra.uni   $L__BB2_102;\n"
    "$L__BB2_103:\n"
    "  shl.b64   %rd135, %rd26, 2;\n"
    "  add.s64   %rd136, %rd1, %rd135;\n"
    "  ld.global.f32   %f514, [%rd136];\n"
    "  bra.uni   $L__BB2_104;\n"
    "$L__BB2_102:\n"
    "  shl.b64   %rd133, %rd26, 1;\n"
    "  add.s64   %rd134, %rd1, %rd133;\n"
    "  ld.global.u16   %r206, [%rd134];\n"
    "  shl.b32   %r205, %r206, 16;\n"
    "  mov.b32 %f514, %r205;\n"
    "$L__BB2_104:\n"
    "  setp.eq.s64   %p42, %rd35, 0;\n"
    "  mov.f32   %f525, %f514;\n"
    "  @%p42 bra   $L__BB2_109;\n"
    "  setp.eq.s32   %p43, %r4, 0;\n"
    "  @%p43 bra   $L__BB2_107;\n"
    "  bra.uni   $L__BB2_106;\n"
    "$L__BB2_107:\n"
    "  shl.b64   %rd139, %rd25, 2;\n"
    "  add.s64   %rd140, %rd4, %rd139;\n"
    "  ld.global.f32   %f515, [%rd140];\n"
    "  bra.uni   $L__BB2_108;\n"
    "$L__BB2_106:\n"
    "  shl.b64   %rd137, %rd25, 1;\n"
    "  add.s64   %rd138, %rd4, %rd137;\n"
    "  ld.global.u16   %r208, [%rd138];\n"
    "  shl.b32   %r207, %r208, 16;\n"
    "  mov.b32 %f515, %r207;\n"
    "$L__BB2_108:\n"
    "  mul.f32   %f525, %f514, %f515;\n"
    "$L__BB2_109:\n"
    "  mul.f32   %f533, %f456, %f513;\n"
    "  fma.rn.f32   %f560, %f533, %f514, %f560;\n"
    "  fma.rn.f32   %f472, %f533, %f525, %f472;\n"
    "$L__BB2_110:\n"
    "  mov.u32   %r209, 16;\n"
    "  mov.u32   %r218, -1;\n"
    "  shfl.sync.bfly.b32 %f338, %f472, %r209, 31, %r218;\n"
    "  add.f32   %f341, %f472, %f338;\n"
    "  mov.u32   %r211, 8;\n"
    "  shfl.sync.bfly.b32 %f340, %f341, %r211, 31, %r218;\n"
    "  add.f32   %f343, %f341, %f340;\n"
    "  mov.u32   %r213, 4;\n"
    "  shfl.sync.bfly.b32 %f342, %f343, %r213, 31, %r218;\n"
    "  add.f32   %f345, %f343, %f342;\n"
    "  mov.u32   %r215, 2;\n"
    "  shfl.sync.bfly.b32 %f344, %f345, %r215, 31, %r218;\n"
    "  add.f32   %f347, %f345, %f344;\n"
    "  mov.u32   %r217, 1;\n"
    "  shfl.sync.bfly.b32 %f346, %f347, %r217, 31, %r218;\n"
    "  add.f32   %f543, %f347, %f346;\n"
    "  setp.eq.s32   %p44, %r126, 32;\n"
    "  @%p44 bra   $L__BB2_116;\n"
    "  and.b32    %r17, %r68, 31;\n"
    "  bar.sync 0;\n"
    "  setp.ne.s32   %p45, %r17, 0;\n"
    "  @%p45 bra   $L__BB2_113;\n"
    "  shl.b32   %r682, %r65, 5;\n"
    "  shr.u32   %r234, %r68, 5;\n"
    "  add.s32   %r235, %r682, %r234;\n"
    "  shl.b32   %r236, %r235, 2;\n"
    "  mov.u32   %r237, _ZZ20alien_xf_rmsnorm_bwdE2sh;\n"
    "  add.s32   %r238, %r237, %r236;\n"
    "  st.shared.f32   [%r238], %f543;\n"
    "$L__BB2_113:\n"
    "  and.b32    %r679, %r68, 31;\n"
    "  bar.sync 0;\n"
    "  shr.u32   %r239, %r126, 5;\n"
    "  setp.ge.u32   %p46, %r679, %r239;\n"
    "  mov.f32   %f542, 0f00000000;\n"
    "  @%p46 bra   $L__BB2_115;\n"
    "  and.b32    %r681, %r68, 31;\n"
    "  shl.b32   %r680, %r65, 5;\n"
    "  add.s32   %r240, %r680, %r681;\n"
    "  shl.b32   %r241, %r240, 2;\n"
    "  mov.u32   %r242, _ZZ20alien_xf_rmsnorm_bwdE2sh;\n"
    "  add.s32   %r243, %r242, %r241;\n"
    "  ld.shared.f32   %f542, [%r243];\n"
    "$L__BB2_115:\n"
    "  mov.u32   %r244, 16;\n"
    "  mov.u32   %r253, -1;\n"
    "  shfl.sync.bfly.b32 %f349, %f542, %r244, 31, %r253;\n"
    "  add.f32   %f352, %f542, %f349;\n"
    "  mov.u32   %r246, 8;\n"
    "  shfl.sync.bfly.b32 %f351, %f352, %r246, 31, %r253;\n"
    "  add.f32   %f354, %f352, %f351;\n"
    "  mov.u32   %r248, 4;\n"
    "  shfl.sync.bfly.b32 %f353, %f354, %r248, 31, %r253;\n"
    "  add.f32   %f356, %f354, %f353;\n"
    "  mov.u32   %r250, 2;\n"
    "  shfl.sync.bfly.b32 %f355, %f356, %r250, 31, %r253;\n"
    "  add.f32   %f358, %f356, %f355;\n"
    "  mov.u32   %r252, 1;\n"
    "  shfl.sync.bfly.b32 %f357, %f358, %r252, 31, %r253;\n"
    "  add.f32   %f543, %f358, %f357;\n"
    "$L__BB2_116:\n"
    "  add.s32   %r677, %r65, %r683;\n"
    "  cvt.s64.s32   %rd261, %r677;\n"
    "  cvt.u32.u64   %r676, %rd261;\n"
    "  setp.lt.s32   %p123, %r676, %r55;\n"
    "  cvt.rn.f32.s32   %f441, %r56;\n"
    "  div.rn.f32   %f182, %f543, %f441;\n"
    "  @%p123 bra   $L__BB2_117;\n"
    "  bra.uni   $L__BB2_221;\n"
    "$L__BB2_117:\n"
    "  setp.ge.s32   %p48, %r68, %r56;\n"
    "  @%p48 bra   $L__BB2_130;\n"
    "  setp.eq.s64   %p49, %rd37, 0;\n"
    "  mul.f32   %f359, %f182, %f540;\n"
    "  sub.f32   %f360, %f532, %f359;\n"
    "  mul.f32   %f545, %f456, %f360;\n"
    "  cvt.s64.s32   %rd141, %r68;\n"
    "  add.s64   %rd27, %rd10, %rd141;\n"
    "  @%p49 bra   $L__BB2_123;\n"
    "  setp.eq.s32   %p50, %r5, 0;\n"
    "  @%p50 bra   $L__BB2_121;\n"
    "  bra.uni   $L__BB2_120;\n"
    "$L__BB2_121:\n"
    "  shl.b64   %rd144, %rd27, 2;\n"
    "  add.s64   %rd145, %rd3, %rd144;\n"
    "  ld.global.f32   %f544, [%rd145];\n"
    "  bra.uni   $L__BB2_122;\n"
    "$L__BB2_120:\n"
    "  shl.b64   %rd142, %rd27, 1;\n"
    "  add.s64   %rd143, %rd3, %rd142;\n"
    "  ld.global.u16   %r304, [%rd143];\n"
    "  shl.b32   %r303, %r304, 16;\n"
    "  mov.b32 %f544, %r303;\n"
    "$L__BB2_122:\n"
    "  add.f32   %f545, %f545, %f544;\n"
    "$L__BB2_123:\n"
    "  setp.eq.s32   %p51, %r6, 0;\n"
    "  @%p51 bra   $L__BB2_125;\n"
    "  bra.uni   $L__BB2_124;\n"
    "$L__BB2_125:\n"
    "  shl.b64   %rd148, %rd27, 2;\n"
    "  add.s64   %rd149, %rd6, %rd148;\n"
    "  st.global.f32   [%rd149], %f545;\n"
    "  bra.uni   $L__BB2_126;\n"
    "$L__BB2_124:\n"
    "  cvt.rn.bf16.f32 %rs1, %f545;\n"
    "  shl.b64   %rd146, %rd27, 1;\n"
    "  add.s64   %rd147, %rd6, %rd146;\n"
    "  st.global.u16   [%rd147], %rs1;\n"
    "$L__BB2_126:\n"
    "  setp.eq.s64   %p52, %rd38, 0;\n"
    "  @%p52 bra   $L__BB2_130;\n"
    "  setp.eq.s32   %p53, %r7, 0;\n"
    "  @%p53 bra   $L__BB2_129;\n"
    "  bra.uni   $L__BB2_128;\n"
    "$L__BB2_129:\n"
    "  shl.b64   %rd152, %rd27, 2;\n"
    "  add.s64   %rd153, %rd2, %rd152;\n"
    "  st.global.f32   [%rd153], %f545;\n"
    "  bra.uni   $L__BB2_130;\n"
    "$L__BB2_128:\n"
    "  cvt.rn.bf16.f32 %rs2, %f545;\n"
    "  shl.b64   %rd150, %rd27, 1;\n"
    "  add.s64   %rd151, %rd2, %rd150;\n"
    "  st.global.u16   [%rd151], %rs2;\n"
    "$L__BB2_130:\n"
    "  setp.ge.s32   %p54, %r10, %r56;\n"
    "  @%p54 bra   $L__BB2_143;\n"
    "  setp.eq.s64   %p55, %rd37, 0;\n"
    "  mul.f32   %f364, %f182, %f539;\n"
    "  sub.f32   %f365, %f531, %f364;\n"
    "  mul.f32   %f547, %f456, %f365;\n"
    "  cvt.s64.s32   %rd154, %r10;\n"
    "  add.s64   %rd28, %rd10, %rd154;\n"
    "  @%p55 bra   $L__BB2_136;\n"
    "  setp.eq.s32   %p56, %r5, 0;\n"
    "  @%p56 bra   $L__BB2_134;\n"
    "  bra.uni   $L__BB2_133;\n"
    "$L__BB2_134:\n"
    "  shl.b64   %rd157, %rd28, 2;\n"
    "  add.s64   %rd158, %rd3, %rd157;\n"
    "  ld.global.f32   %f546, [%rd158];\n"
    "  bra.uni   $L__BB2_135;\n"
    "$L__BB2_133:\n"
    "  shl.b64   %rd155, %rd28, 1;\n"
    "  add.s64   %rd156, %rd3, %rd155;\n"
    "  ld.global.u16   %r312, [%rd156];\n"
    "  shl.b32   %r311, %r312, 16;\n"
    "  mov.b32 %f546, %r311;\n"
    "$L__BB2_135:\n"
    "  add.f32   %f547, %f547, %f546;\n"
    "$L__BB2_136:\n"
    "  setp.eq.s32   %p57, %r6, 0;\n"
    "  @%p57 bra   $L__BB2_138;\n"
    "  bra.uni   $L__BB2_137;\n"
    "$L__BB2_138:\n"
    "  shl.b64   %rd161, %rd28, 2;\n"
    "  add.s64   %rd162, %rd6, %rd161;\n"
    "  st.global.f32   [%rd162], %f547;\n"
    "  bra.uni   $L__BB2_139;\n"
    "$L__BB2_137:\n"
    "  cvt.rn.bf16.f32 %rs3, %f547;\n"
    "  shl.b64   %rd159, %rd28, 1;\n"
    "  add.s64   %rd160, %rd6, %rd159;\n"
    "  st.global.u16   [%rd160], %rs3;\n"
    "$L__BB2_139:\n"
    "  setp.eq.s64   %p58, %rd38, 0;\n"
    "  @%p58 bra   $L__BB2_143;\n"
    "  setp.eq.s32   %p59, %r7, 0;\n"
    "  @%p59 bra   $L__BB2_142;\n"
    "  bra.uni   $L__BB2_141;\n"
    "$L__BB2_142:\n"
    "  shl.b64   %rd165, %rd28, 2;\n"
    "  add.s64   %rd166, %rd2, %rd165;\n"
    "  st.global.f32   [%rd166], %f547;\n"
    "  bra.uni   $L__BB2_143;\n"
    "$L__BB2_141:\n"
    "  cvt.rn.bf16.f32 %rs4, %f547;\n"
    "  shl.b64   %rd163, %rd28, 1;\n"
    "  add.s64   %rd164, %rd2, %rd163;\n"
    "  st.global.u16   [%rd164], %rs4;\n"
    "$L__BB2_143:\n"
    "  shl.b32   %r319, %r126, 1;\n"
    "  add.s32   %r23, %r319, %r68;\n"
    "  setp.ge.s32   %p60, %r23, %r56;\n"
    "  @%p60 bra   $L__BB2_156;\n"
    "  setp.eq.s64   %p61, %rd37, 0;\n"
    "  mul.f32   %f369, %f182, %f538;\n"
    "  sub.f32   %f370, %f530, %f369;\n"
    "  mul.f32   %f549, %f456, %f370;\n"
    "  cvt.s64.s32   %rd167, %r23;\n"
    "  add.s64   %rd29, %rd10, %rd167;\n"
    "  @%p61 bra   $L__BB2_149;\n"
    "  setp.eq.s32   %p62, %r5, 0;\n"
    "  @%p62 bra   $L__BB2_147;\n"
    "  bra.uni   $L__BB2_146;\n"
    "$L__BB2_147:\n"
    "  shl.b64   %rd170, %rd29, 2;\n"
    "  add.s64   %rd171, %rd3, %rd170;\n"
    "  ld.global.f32   %f548, [%rd171];\n"
    "  bra.uni   $L__BB2_148;\n"
    "$L__BB2_146:\n"
    "  shl.b64   %rd168, %rd29, 1;\n"
    "  add.s64   %rd169, %rd3, %rd168;\n"
    "  ld.global.u16   %r321, [%rd169];\n"
    "  shl.b32   %r320, %r321, 16;\n"
    "  mov.b32 %f548, %r320;\n"
    "$L__BB2_148:\n"
    "  add.f32   %f549, %f549, %f548;\n"
    "$L__BB2_149:\n"
    "  setp.eq.s32   %p63, %r6, 0;\n"
    "  @%p63 bra   $L__BB2_151;\n"
    "  bra.uni   $L__BB2_150;\n"
    "$L__BB2_151:\n"
    "  shl.b64   %rd174, %rd29, 2;\n"
    "  add.s64   %rd175, %rd6, %rd174;\n"
    "  st.global.f32   [%rd175], %f549;\n"
    "  bra.uni   $L__BB2_152;\n"
    "$L__BB2_150:\n"
    "  cvt.rn.bf16.f32 %rs5, %f549;\n"
    "  shl.b64   %rd172, %rd29, 1;\n"
    "  add.s64   %rd173, %rd6, %rd172;\n"
    "  st.global.u16   [%rd173], %rs5;\n"
    "$L__BB2_152:\n"
    "  setp.eq.s64   %p64, %rd38, 0;\n"
    "  @%p64 bra   $L__BB2_156;\n"
    "  setp.eq.s32   %p65, %r7, 0;\n"
    "  @%p65 bra   $L__BB2_155;\n"
    "  bra.uni   $L__BB2_154;\n"
    "$L__BB2_155:\n"
    "  shl.b64   %rd178, %rd29, 2;\n"
    "  add.s64   %rd179, %rd2, %rd178;\n"
    "  st.global.f32   [%rd179], %f549;\n"
    "  bra.uni   $L__BB2_156;\n"
    "$L__BB2_154:\n"
    "  cvt.rn.bf16.f32 %rs6, %f549;\n"
    "  shl.b64   %rd176, %rd29, 1;\n"
    "  add.s64   %rd177, %rd2, %rd176;\n"
    "  st.global.u16   [%rd177], %rs6;\n"
    "$L__BB2_156:\n"
    "  mad.lo.s32   %r24, %r126, 3, %r68;\n"
    "  setp.ge.s32   %p66, %r24, %r56;\n"
    "  @%p66 bra   $L__BB2_169;\n"
    "  setp.eq.s64   %p67, %rd37, 0;\n"
    "  mul.f32   %f374, %f182, %f537;\n"
    "  sub.f32   %f375, %f529, %f374;\n"
    "  mul.f32   %f551, %f456, %f375;\n"
    "  cvt.s64.s32   %rd180, %r24;\n"
    "  add.s64   %rd30, %rd10, %rd180;\n"
    "  @%p67 bra   $L__BB2_162;\n"
    "  setp.eq.s32   %p68, %r5, 0;\n"
    "  @%p68 bra   $L__BB2_160;\n"
    "  bra.uni   $L__BB2_159;\n"
    "$L__BB2_160:\n"
    "  shl.b64   %rd183, %rd30, 2;\n"
    "  add.s64   %rd184, %rd3, %rd183;\n"
    "  ld.global.f32   %f550, [%rd184];\n"
    "  bra.uni   $L__BB2_161;\n"
    "$L__BB2_159:\n"
    "  shl.b64   %rd181, %rd30, 1;\n"
    "  add.s64   %rd182, %rd3, %rd181;\n"
    "  ld.global.u16   %r329, [%rd182];\n"
    "  shl.b32   %r328, %r329, 16;\n"
    "  mov.b32 %f550, %r328;\n"
    "$L__BB2_161:\n"
    "  add.f32   %f551, %f551, %f550;\n"
    "$L__BB2_162:\n"
    "  setp.eq.s32   %p69, %r6, 0;\n"
    "  @%p69 bra   $L__BB2_164;\n"
    "  bra.uni   $L__BB2_163;\n"
    "$L__BB2_164:\n"
    "  shl.b64   %rd187, %rd30, 2;\n"
    "  add.s64   %rd188, %rd6, %rd187;\n"
    "  st.global.f32   [%rd188], %f551;\n"
    "  bra.uni   $L__BB2_165;\n"
    "$L__BB2_163:\n"
    "  cvt.rn.bf16.f32 %rs7, %f551;\n"
    "  shl.b64   %rd185, %rd30, 1;\n"
    "  add.s64   %rd186, %rd6, %rd185;\n"
    "  st.global.u16   [%rd186], %rs7;\n"
    "$L__BB2_165:\n"
    "  setp.eq.s64   %p70, %rd38, 0;\n"
    "  @%p70 bra   $L__BB2_169;\n"
    "  setp.eq.s32   %p71, %r7, 0;\n"
    "  @%p71 bra   $L__BB2_168;\n"
    "  bra.uni   $L__BB2_167;\n"
    "$L__BB2_168:\n"
    "  shl.b64   %rd191, %rd30, 2;\n"
    "  add.s64   %rd192, %rd2, %rd191;\n"
    "  st.global.f32   [%rd192], %f551;\n"
    "  bra.uni   $L__BB2_169;\n"
    "$L__BB2_167:\n"
    "  cvt.rn.bf16.f32 %rs8, %f551;\n"
    "  shl.b64   %rd189, %rd30, 1;\n"
    "  add.s64   %rd190, %rd2, %rd189;\n"
    "  st.global.u16   [%rd190], %rs8;\n"
    "$L__BB2_169:\n"
    "  shl.b32   %r336, %r126, 2;\n"
    "  add.s32   %r25, %r336, %r68;\n"
    "  setp.ge.s32   %p72, %r25, %r56;\n"
    "  @%p72 bra   $L__BB2_182;\n"
    "  setp.eq.s64   %p73, %rd37, 0;\n"
    "  mul.f32   %f379, %f182, %f536;\n"
    "  sub.f32   %f380, %f528, %f379;\n"
    "  mul.f32   %f553, %f456, %f380;\n"
    "  cvt.s64.s32   %rd193, %r25;\n"
    "  add.s64   %rd31, %rd10, %rd193;\n"
    "  @%p73 bra   $L__BB2_175;\n"
    "  setp.eq.s32   %p74, %r5, 0;\n"
    "  @%p74 bra   $L__BB2_173;\n"
    "  bra.uni   $L__BB2_172;\n"
    "$L__BB2_173:\n"
    "  shl.b64   %rd196, %rd31, 2;\n"
    "  add.s64   %rd197, %rd3, %rd196;\n"
    "  ld.global.f32   %f552, [%rd197];\n"
    "  bra.uni   $L__BB2_174;\n"
    "$L__BB2_172:\n"
    "  shl.b64   %rd194, %rd31, 1;\n"
    "  add.s64   %rd195, %rd3, %rd194;\n"
    "  ld.global.u16   %r338, [%rd195];\n"
    "  shl.b32   %r337, %r338, 16;\n"
    "  mov.b32 %f552, %r337;\n"
    "$L__BB2_174:\n"
    "  add.f32   %f553, %f553, %f552;\n"
    "$L__BB2_175:\n"
    "  setp.eq.s32   %p75, %r6, 0;\n"
    "  @%p75 bra   $L__BB2_177;\n"
    "  bra.uni   $L__BB2_176;\n"
    "$L__BB2_177:\n"
    "  shl.b64   %rd200, %rd31, 2;\n"
    "  add.s64   %rd201, %rd6, %rd200;\n"
    "  st.global.f32   [%rd201], %f553;\n"
    "  bra.uni   $L__BB2_178;\n"
    "$L__BB2_176:\n"
    "  cvt.rn.bf16.f32 %rs9, %f553;\n"
    "  shl.b64   %rd198, %rd31, 1;\n"
    "  add.s64   %rd199, %rd6, %rd198;\n"
    "  st.global.u16   [%rd199], %rs9;\n"
    "$L__BB2_178:\n"
    "  setp.eq.s64   %p76, %rd38, 0;\n"
    "  @%p76 bra   $L__BB2_182;\n"
    "  setp.eq.s32   %p77, %r7, 0;\n"
    "  @%p77 bra   $L__BB2_181;\n"
    "  bra.uni   $L__BB2_180;\n"
    "$L__BB2_181:\n"
    "  shl.b64   %rd204, %rd31, 2;\n"
    "  add.s64   %rd205, %rd2, %rd204;\n"
    "  st.global.f32   [%rd205], %f553;\n"
    "  bra.uni   $L__BB2_182;\n"
    "$L__BB2_180:\n"
    "  cvt.rn.bf16.f32 %rs10, %f553;\n"
    "  shl.b64   %rd202, %rd31, 1;\n"
    "  add.s64   %rd203, %rd2, %rd202;\n"
    "  st.global.u16   [%rd203], %rs10;\n"
    "$L__BB2_182:\n"
    "  mad.lo.s32   %r26, %r126, 5, %r68;\n"
    "  setp.ge.s32   %p78, %r26, %r56;\n"
    "  @%p78 bra   $L__BB2_195;\n"
    "  setp.eq.s64   %p79, %rd37, 0;\n"
    "  mul.f32   %f384, %f182, %f535;\n"
    "  sub.f32   %f385, %f527, %f384;\n"
    "  mul.f32   %f555, %f456, %f385;\n"
    "  cvt.s64.s32   %rd206, %r26;\n"
    "  add.s64   %rd32, %rd10, %rd206;\n"
    "  @%p79 bra   $L__BB2_188;\n"
    "  setp.eq.s32   %p80, %r5, 0;\n"
    "  @%p80 bra   $L__BB2_186;\n"
    "  bra.uni   $L__BB2_185;\n"
    "$L__BB2_186:\n"
    "  shl.b64   %rd209, %rd32, 2;\n"
    "  add.s64   %rd210, %rd3, %rd209;\n"
    "  ld.global.f32   %f554, [%rd210];\n"
    "  bra.uni   $L__BB2_187;\n"
    "$L__BB2_185:\n"
    "  shl.b64   %rd207, %rd32, 1;\n"
    "  add.s64   %rd208, %rd3, %rd207;\n"
    "  ld.global.u16   %r346, [%rd208];\n"
    "  shl.b32   %r345, %r346, 16;\n"
    "  mov.b32 %f554, %r345;\n"
    "$L__BB2_187:\n"
    "  add.f32   %f555, %f555, %f554;\n"
    "$L__BB2_188:\n"
    "  setp.eq.s32   %p81, %r6, 0;\n"
    "  @%p81 bra   $L__BB2_190;\n"
    "  bra.uni   $L__BB2_189;\n"
    "$L__BB2_190:\n"
    "  shl.b64   %rd213, %rd32, 2;\n"
    "  add.s64   %rd214, %rd6, %rd213;\n"
    "  st.global.f32   [%rd214], %f555;\n"
    "  bra.uni   $L__BB2_191;\n"
    "$L__BB2_189:\n"
    "  cvt.rn.bf16.f32 %rs11, %f555;\n"
    "  shl.b64   %rd211, %rd32, 1;\n"
    "  add.s64   %rd212, %rd6, %rd211;\n"
    "  st.global.u16   [%rd212], %rs11;\n"
    "$L__BB2_191:\n"
    "  setp.eq.s64   %p82, %rd38, 0;\n"
    "  @%p82 bra   $L__BB2_195;\n"
    "  setp.eq.s32   %p83, %r7, 0;\n"
    "  @%p83 bra   $L__BB2_194;\n"
    "  bra.uni   $L__BB2_193;\n"
    "$L__BB2_194:\n"
    "  shl.b64   %rd217, %rd32, 2;\n"
    "  add.s64   %rd218, %rd2, %rd217;\n"
    "  st.global.f32   [%rd218], %f555;\n"
    "  bra.uni   $L__BB2_195;\n"
    "$L__BB2_193:\n"
    "  cvt.rn.bf16.f32 %rs12, %f555;\n"
    "  shl.b64   %rd215, %rd32, 1;\n"
    "  add.s64   %rd216, %rd2, %rd215;\n"
    "  st.global.u16   [%rd216], %rs12;\n"
    "$L__BB2_195:\n"
    "  mad.lo.s32   %r27, %r126, 6, %r68;\n"
    "  setp.ge.s32   %p84, %r27, %r56;\n"
    "  @%p84 bra   $L__BB2_208;\n"
    "  setp.eq.s64   %p85, %rd37, 0;\n"
    "  mul.f32   %f389, %f182, %f534;\n"
    "  sub.f32   %f390, %f526, %f389;\n"
    "  mul.f32   %f557, %f456, %f390;\n"
    "  cvt.s64.s32   %rd219, %r27;\n"
    "  add.s64   %rd33, %rd10, %rd219;\n"
    "  @%p85 bra   $L__BB2_201;\n"
    "  setp.eq.s32   %p86, %r5, 0;\n"
    "  @%p86 bra   $L__BB2_199;\n"
    "  bra.uni   $L__BB2_198;\n"
    "$L__BB2_199:\n"
    "  shl.b64   %rd222, %rd33, 2;\n"
    "  add.s64   %rd223, %rd3, %rd222;\n"
    "  ld.global.f32   %f556, [%rd223];\n"
    "  bra.uni   $L__BB2_200;\n"
    "$L__BB2_198:\n"
    "  shl.b64   %rd220, %rd33, 1;\n"
    "  add.s64   %rd221, %rd3, %rd220;\n"
    "  ld.global.u16   %r354, [%rd221];\n"
    "  shl.b32   %r353, %r354, 16;\n"
    "  mov.b32 %f556, %r353;\n"
    "$L__BB2_200:\n"
    "  add.f32   %f557, %f557, %f556;\n"
    "$L__BB2_201:\n"
    "  setp.eq.s32   %p87, %r6, 0;\n"
    "  @%p87 bra   $L__BB2_203;\n"
    "  bra.uni   $L__BB2_202;\n"
    "$L__BB2_203:\n"
    "  shl.b64   %rd226, %rd33, 2;\n"
    "  add.s64   %rd227, %rd6, %rd226;\n"
    "  st.global.f32   [%rd227], %f557;\n"
    "  bra.uni   $L__BB2_204;\n"
    "$L__BB2_202:\n"
    "  cvt.rn.bf16.f32 %rs13, %f557;\n"
    "  shl.b64   %rd224, %rd33, 1;\n"
    "  add.s64   %rd225, %rd6, %rd224;\n"
    "  st.global.u16   [%rd225], %rs13;\n"
    "$L__BB2_204:\n"
    "  setp.eq.s64   %p88, %rd38, 0;\n"
    "  @%p88 bra   $L__BB2_208;\n"
    "  setp.eq.s32   %p89, %r7, 0;\n"
    "  @%p89 bra   $L__BB2_207;\n"
    "  bra.uni   $L__BB2_206;\n"
    "$L__BB2_207:\n"
    "  shl.b64   %rd230, %rd33, 2;\n"
    "  add.s64   %rd231, %rd2, %rd230;\n"
    "  st.global.f32   [%rd231], %f557;\n"
    "  bra.uni   $L__BB2_208;\n"
    "$L__BB2_206:\n"
    "  cvt.rn.bf16.f32 %rs14, %f557;\n"
    "  shl.b64   %rd228, %rd33, 1;\n"
    "  add.s64   %rd229, %rd2, %rd228;\n"
    "  st.global.u16   [%rd229], %rs14;\n"
    "$L__BB2_208:\n"
    "  mad.lo.s32   %r28, %r126, 7, %r68;\n"
    "  setp.ge.s32   %p90, %r28, %r56;\n"
    "  @%p90 bra   $L__BB2_221;\n"
    "  setp.eq.s64   %p91, %rd37, 0;\n"
    "  mul.f32   %f394, %f182, %f533;\n"
    "  sub.f32   %f395, %f525, %f394;\n"
    "  mul.f32   %f559, %f456, %f395;\n"
    "  cvt.s64.s32   %rd232, %r28;\n"
    "  add.s64   %rd34, %rd10, %rd232;\n"
    "  @%p91 bra   $L__BB2_214;\n"
    "  setp.eq.s32   %p92, %r5, 0;\n"
    "  @%p92 bra   $L__BB2_212;\n"
    "  bra.uni   $L__BB2_211;\n"
    "$L__BB2_212:\n"
    "  shl.b64   %rd235, %rd34, 2;\n"
    "  add.s64   %rd236, %rd3, %rd235;\n"
    "  ld.global.f32   %f558, [%rd236];\n"
    "  bra.uni   $L__BB2_213;\n"
    "$L__BB2_211:\n"
    "  shl.b64   %rd233, %rd34, 1;\n"
    "  add.s64   %rd234, %rd3, %rd233;\n"
    "  ld.global.u16   %r362, [%rd234];\n"
    "  shl.b32   %r361, %r362, 16;\n"
    "  mov.b32 %f558, %r361;\n"
    "$L__BB2_213:\n"
    "  add.f32   %f559, %f559, %f558;\n"
    "$L__BB2_214:\n"
    "  setp.eq.s32   %p93, %r6, 0;\n"
    "  @%p93 bra   $L__BB2_216;\n"
    "  bra.uni   $L__BB2_215;\n"
    "$L__BB2_216:\n"
    "  shl.b64   %rd239, %rd34, 2;\n"
    "  add.s64   %rd240, %rd6, %rd239;\n"
    "  st.global.f32   [%rd240], %f559;\n"
    "  bra.uni   $L__BB2_217;\n"
    "$L__BB2_215:\n"
    "  cvt.rn.bf16.f32 %rs15, %f559;\n"
    "  shl.b64   %rd237, %rd34, 1;\n"
    "  add.s64   %rd238, %rd6, %rd237;\n"
    "  st.global.u16   [%rd238], %rs15;\n"
    "$L__BB2_217:\n"
    "  setp.eq.s64   %p94, %rd38, 0;\n"
    "  @%p94 bra   $L__BB2_221;\n"
    "  setp.eq.s32   %p95, %r7, 0;\n"
    "  @%p95 bra   $L__BB2_220;\n"
    "  bra.uni   $L__BB2_219;\n"
    "$L__BB2_220:\n"
    "  shl.b64   %rd243, %rd34, 2;\n"
    "  add.s64   %rd244, %rd2, %rd243;\n"
    "  st.global.f32   [%rd244], %f559;\n"
    "  bra.uni   $L__BB2_221;\n"
    "$L__BB2_219:\n"
    "  cvt.rn.bf16.f32 %rs16, %f559;\n"
    "  shl.b64   %rd241, %rd34, 1;\n"
    "  add.s64   %rd242, %rd2, %rd241;\n"
    "  st.global.u16   [%rd242], %rs16;\n"
    "$L__BB2_221:\n"
    "  mad.lo.s32   %r683, %r367, %r363, %r683;\n"
    "  setp.lt.s32   %p96, %r683, %r55;\n"
    "  @%p96 bra   $L__BB2_2;\n"
    "$L__BB2_222:\n"
    "  setp.eq.s64   %p97, %rd39, 0;\n"
    "  @%p97 bra   $L__BB2_264;\n"
    "  mov.u32 %r369, %ntid.x;\n"
    "  shl.b32   %r30, %r369, 3;\n"
    "  mov.u32 %r373, %tid.y;\n"
    "  mov.u32 %r375, %tid.x;\n"
    "  mad.lo.s32   %r447, %r373, %r30, %r375;\n"
    "  shl.b32   %r448, %r447, 2;\n"
    "  mov.u32   %r449, dsh;\n"
    "  add.s32   %r450, %r449, %r448;\n"
    "  st.shared.f32   [%r450], %f567;\n"
    "  mov.u32 %r382, %tid.y;\n"
    "  mov.u32 %r384, %tid.x;\n"
    "  mad.lo.s32   %r451, %r382, %r30, %r384;\n"
    "  mov.u32 %r387, %ntid.x;\n"
    "  add.s32   %r452, %r451, %r387;\n"
    "  shl.b32   %r453, %r452, 2;\n"
    "  add.s32   %r454, %r449, %r453;\n"
    "  st.shared.f32   [%r454], %f566;\n"
    "  mov.u32 %r391, %tid.y;\n"
    "  mov.u32 %r393, %tid.x;\n"
    "  mad.lo.s32   %r455, %r391, %r30, %r393;\n"
    "  mov.u32 %r396, %ntid.x;\n"
    "  shl.b32   %r456, %r396, 1;\n"
    "  add.s32   %r457, %r455, %r456;\n"
    "  shl.b32   %r458, %r457, 2;\n"
    "  add.s32   %r459, %r449, %r458;\n"
    "  st.shared.f32   [%r459], %f565;\n"
    "  mov.u32 %r400, %tid.y;\n"
    "  mov.u32 %r402, %tid.x;\n"
    "  mad.lo.s32   %r460, %r400, %r30, %r402;\n"
    "  mov.u32 %r405, %ntid.x;\n"
    "  mad.lo.s32   %r461, %r405, 3, %r460;\n"
    "  shl.b32   %r462, %r461, 2;\n"
    "  add.s32   %r463, %r449, %r462;\n"
    "  st.shared.f32   [%r463], %f564;\n"
    "  mov.u32 %r409, %tid.y;\n"
    "  mov.u32 %r411, %tid.x;\n"
    "  mad.lo.s32   %r464, %r409, %r30, %r411;\n"
    "  mov.u32 %r414, %ntid.x;\n"
    "  shl.b32   %r465, %r414, 2;\n"
    "  add.s32   %r466, %r464, %r465;\n"
    "  shl.b32   %r467, %r466, 2;\n"
    "  add.s32   %r468, %r449, %r467;\n"
    "  st.shared.f32   [%r468], %f563;\n"
    "  mov.u32 %r418, %tid.y;\n"
    "  mov.u32 %r420, %tid.x;\n"
    "  mad.lo.s32   %r469, %r418, %r30, %r420;\n"
    "  mov.u32 %r423, %ntid.x;\n"
    "  mad.lo.s32   %r470, %r423, 5, %r469;\n"
    "  shl.b32   %r471, %r470, 2;\n"
    "  add.s32   %r472, %r449, %r471;\n"
    "  st.shared.f32   [%r472], %f562;\n"
    "  mov.u32 %r427, %tid.y;\n"
    "  mov.u32 %r429, %tid.x;\n"
    "  mad.lo.s32   %r473, %r427, %r30, %r429;\n"
    "  mov.u32 %r432, %ntid.x;\n"
    "  mad.lo.s32   %r474, %r432, 6, %r473;\n"
    "  shl.b32   %r475, %r474, 2;\n"
    "  add.s32   %r476, %r449, %r475;\n"
    "  st.shared.f32   [%r476], %f561;\n"
    "  mov.u32 %r436, %tid.y;\n"
    "  mov.u32 %r438, %tid.x;\n"
    "  mad.lo.s32   %r477, %r436, %r30, %r438;\n"
    "  mov.u32 %r441, %ntid.x;\n"
    "  mad.lo.s32   %r478, %r441, 7, %r477;\n"
    "  shl.b32   %r479, %r478, 2;\n"
    "  add.s32   %r480, %r449, %r479;\n"
    "  st.shared.f32   [%r480], %f560;\n"
    "  bar.sync 0;\n"
    "  mov.u32 %r445, %tid.y;\n"
    "  setp.ne.s32   %p98, %r445, 0;\n"
    "  @%p98 bra   $L__BB2_264;\n"
    "  mov.u32 %r481, %tid.x;\n"
    "  setp.ge.s32   %p99, %r481, %r56;\n"
    "  @%p99 bra   $L__BB2_229;\n"
    "  mov.u32 %r488, %ntid.y;\n"
    "  setp.lt.s32   %p100, %r488, 1;\n"
    "  mov.f32   %f569, 0f00000000;\n"
    "  @%p100 bra   $L__BB2_228;\n"
    "  mov.f32   %f569, 0f00000000;\n"
    "  mov.u32   %r684, 0;\n"
    "  mov.u32 %r491, %tid.x;\n"
    "  mov.u32 %r498, %ntid.y;\n"
    "$L__BB2_227:\n"
    "  mad.lo.s32   %r500, %r684, %r30, %r491;\n"
    "  shl.b32   %r501, %r500, 2;\n"
    "  add.s32   %r503, %r449, %r501;\n"
    "  ld.shared.f32   %f401, [%r503];\n"
    "  add.f32   %f569, %f569, %f401;\n"
    "  add.s32   %r684, %r684, 1;\n"
    "  setp.lt.s32   %p101, %r684, %r498;\n"
    "  @%p101 bra   $L__BB2_227;\n"
    "$L__BB2_228:\n"
    "  mul.wide.s32   %rd246, %r481, 4;\n"
    "  add.s64   %rd245, %rd39, %rd246;\n"
    "  atom.add.f32 %f402, [%rd245], %f569;\n"
    "$L__BB2_229:\n"
    "  mov.u32 %r504, %tid.x;\n"
    "  mov.u32 %r507, %ntid.x;\n"
    "  add.s32   %r34, %r507, %r504;\n"
    "  setp.ge.s32   %p102, %r34, %r56;\n"
    "  @%p102 bra   $L__BB2_234;\n"
    "  mov.u32 %r511, %ntid.y;\n"
    "  setp.lt.s32   %p103, %r511, 1;\n"
    "  mov.f32   %f571, 0f00000000;\n"
    "  @%p103 bra   $L__BB2_233;\n"
    "  mov.f32   %f571, 0f00000000;\n"
    "  mov.u32   %r685, 0;\n"
    "  mov.u32 %r514, %tid.x;\n"
    "  mov.u32 %r517, %ntid.x;\n"
    "  mov.u32 %r521, %ntid.y;\n"
    "$L__BB2_232:\n"
    "  mad.lo.s32   %r523, %r685, %r30, %r514;\n"
    "  add.s32   %r524, %r523, %r517;\n"
    "  shl.b32   %r525, %r524, 2;\n"
    "  add.s32   %r527, %r449, %r525;\n"
    "  ld.shared.f32   %f406, [%r527];\n"
    "  add.f32   %f571, %f571, %f406;\n"
    "  add.s32   %r685, %r685, 1;\n"
    "  setp.lt.s32   %p104, %r685, %r521;\n"
    "  @%p104 bra   $L__BB2_232;\n"
    "$L__BB2_233:\n"
    "  mul.wide.s32   %rd248, %r34, 4;\n"
    "  add.s64   %rd247, %rd39, %rd248;\n"
    "  atom.add.f32 %f407, [%rd247], %f571;\n"
    "$L__BB2_234:\n"
    "  mov.u32 %r528, %tid.x;\n"
    "  mov.u32 %r531, %ntid.x;\n"
    "  shl.b32   %r534, %r531, 1;\n"
    "  add.s32   %r37, %r534, %r528;\n"
    "  setp.ge.s32   %p105, %r37, %r56;\n"
    "  @%p105 bra   $L__BB2_239;\n"
    "  mov.u32 %r536, %ntid.y;\n"
    "  setp.lt.s32   %p106, %r536, 1;\n"
    "  mov.f32   %f573, 0f00000000;\n"
    "  @%p106 bra   $L__BB2_238;\n"
    "  mov.f32   %f573, 0f00000000;\n"
    "  mov.u32   %r686, 0;\n"
    "  mov.u32 %r539, %tid.x;\n"
    "  mov.u32 %r542, %ntid.x;\n"
    "  shl.b32   %r549, %r542, 1;\n"
    "  mov.u32 %r546, %ntid.y;\n"
    "$L__BB2_237:\n"
    "  mad.lo.s32   %r548, %r686, %r30, %r539;\n"
    "  add.s32   %r550, %r548, %r549;\n"
    "  shl.b32   %r551, %r550, 2;\n"
    "  add.s32   %r553, %r449, %r551;\n"
    "  ld.shared.f32   %f411, [%r553];\n"
    "  add.f32   %f573, %f573, %f411;\n"
    "  add.s32   %r686, %r686, 1;\n"
    "  setp.lt.s32   %p107, %r686, %r546;\n"
    "  @%p107 bra   $L__BB2_237;\n"
    "$L__BB2_238:\n"
    "  mul.wide.s32   %rd250, %r37, 4;\n"
    "  add.s64   %rd249, %rd39, %rd250;\n"
    "  atom.add.f32 %f412, [%rd249], %f573;\n"
    "$L__BB2_239:\n"
    "  mov.u32 %r554, %tid.x;\n"
    "  mov.u32 %r557, %ntid.x;\n"
    "  mad.lo.s32   %r40, %r557, 3, %r554;\n"
    "  setp.ge.s32   %p108, %r40, %r56;\n"
    "  @%p108 bra   $L__BB2_244;\n"
    "  mov.u32 %r561, %ntid.y;\n"
    "  setp.lt.s32   %p109, %r561, 1;\n"
    "  mov.f32   %f575, 0f00000000;\n"
    "  @%p109 bra   $L__BB2_243;\n"
    "  mov.f32   %f575, 0f00000000;\n"
    "  mov.u32   %r687, 0;\n"
    "  mov.u32 %r564, %tid.x;\n"
    "  mov.u32 %r567, %ntid.x;\n"
    "  mov.u32 %r571, %ntid.y;\n"
    "$L__BB2_242:\n"
    "  mad.lo.s32   %r573, %r687, %r30, %r564;\n"
    "  mad.lo.s32   %r574, %r567, 3, %r573;\n"
    "  shl.b32   %r575, %r574, 2;\n"
    "  add.s32   %r577, %r449, %r575;\n"
    "  ld.shared.f32   %f416, [%r577];\n"
    "  add.f32   %f575, %f575, %f416;\n"
    "  add.s32   %r687, %r687, 1;\n"
    "  setp.lt.s32   %p110, %r687, %r571;\n"
    "  @%p110 bra   $L__BB2_242;\n"
    "$L__BB2_243:\n"
    "  mul.wide.s32   %rd252, %r40, 4;\n"
    "  add.s64   %rd251, %rd39, %rd252;\n"
    "  atom.add.f32 %f417, [%rd251], %f575;\n"
    "$L__BB2_244:\n"
    "  mov.u32 %r578, %tid.x;\n"
    "  mov.u32 %r581, %ntid.x;\n"
    "  shl.b32   %r584, %r581, 2;\n"
    "  add.s32   %r43, %r584, %r578;\n"
    "  setp.ge.s32   %p111, %r43, %r56;\n"
    "  @%p111 bra   $L__BB2_249;\n"
    "  mov.u32 %r586, %ntid.y;\n"
    "  setp.lt.s32   %p112, %r586, 1;\n"
    "  mov.f32   %f577, 0f00000000;\n"
    "  @%p112 bra   $L__BB2_248;\n"
    "  mov.f32   %f577, 0f00000000;\n"
    "  mov.u32   %r688, 0;\n"
    "  mov.u32 %r589, %tid.x;\n"
    "  mov.u32 %r592, %ntid.x;\n"
    "  shl.b32   %r599, %r592, 2;\n"
    "  mov.u32 %r596, %ntid.y;\n"
    "$L__BB2_247:\n"
    "  mad.lo.s32   %r598, %r688, %r30, %r589;\n"
    "  add.s32   %r600, %r598, %r599;\n"
    "  shl.b32   %r601, %r600, 2;\n"
    "  add.s32   %r603, %r449, %r601;\n"
    "  ld.shared.f32   %f421, [%r603];\n"
    "  add.f32   %f577, %f577, %f421;\n"
    "  add.s32   %r688, %r688, 1;\n"
    "  setp.lt.s32   %p113, %r688, %r596;\n"
    "  @%p113 bra   $L__BB2_247;\n"
    "$L__BB2_248:\n"
    "  mul.wide.s32   %rd254, %r43, 4;\n"
    "  add.s64   %rd253, %rd39, %rd254;\n"
    "  atom.add.f32 %f422, [%rd253], %f577;\n"
    "$L__BB2_249:\n"
    "  mov.u32 %r604, %tid.x;\n"
    "  mov.u32 %r607, %ntid.x;\n"
    "  mad.lo.s32   %r46, %r607, 5, %r604;\n"
    "  setp.ge.s32   %p114, %r46, %r56;\n"
    "  @%p114 bra   $L__BB2_254;\n"
    "  mov.u32 %r611, %ntid.y;\n"
    "  setp.lt.s32   %p115, %r611, 1;\n"
    "  mov.f32   %f579, 0f00000000;\n"
    "  @%p115 bra   $L__BB2_253;\n"
    "  mov.f32   %f579, 0f00000000;\n"
    "  mov.u32   %r689, 0;\n"
    "  mov.u32 %r614, %tid.x;\n"
    "  mov.u32 %r617, %ntid.x;\n"
    "  mov.u32 %r621, %ntid.y;\n"
    "$L__BB2_252:\n"
    "  mad.lo.s32   %r623, %r689, %r30, %r614;\n"
    "  mad.lo.s32   %r624, %r617, 5, %r623;\n"
    "  shl.b32   %r625, %r624, 2;\n"
    "  add.s32   %r627, %r449, %r625;\n"
    "  ld.shared.f32   %f426, [%r627];\n"
    "  add.f32   %f579, %f579, %f426;\n"
    "  add.s32   %r689, %r689, 1;\n"
    "  setp.lt.s32   %p116, %r689, %r621;\n"
    "  @%p116 bra   $L__BB2_252;\n"
    "$L__BB2_253:\n"
    "  mul.wide.s32   %rd256, %r46, 4;\n"
    "  add.s64   %rd255, %rd39, %rd256;\n"
    "  atom.add.f32 %f427, [%rd255], %f579;\n"
    "$L__BB2_254:\n"
    "  mov.u32 %r628, %tid.x;\n"
    "  mov.u32 %r631, %ntid.x;\n"
    "  mad.lo.s32   %r49, %r631, 6, %r628;\n"
    "  setp.ge.s32   %p117, %r49, %r56;\n"
    "  @%p117 bra   $L__BB2_259;\n"
    "  mov.u32 %r635, %ntid.y;\n"
    "  setp.lt.s32   %p118, %r635, 1;\n"
    "  mov.f32   %f581, 0f00000000;\n"
    "  @%p118 bra   $L__BB2_258;\n"
    "  mov.f32   %f581, 0f00000000;\n"
    "  mov.u32   %r690, 0;\n"
    "  mov.u32 %r638, %tid.x;\n"
    "  mov.u32 %r641, %ntid.x;\n"
    "  mov.u32 %r645, %ntid.y;\n"
    "$L__BB2_257:\n"
    "  mad.lo.s32   %r647, %r690, %r30, %r638;\n"
    "  mad.lo.s32   %r648, %r641, 6, %r647;\n"
    "  shl.b32   %r649, %r648, 2;\n"
    "  add.s32   %r651, %r449, %r649;\n"
    "  ld.shared.f32   %f431, [%r651];\n"
    "  add.f32   %f581, %f581, %f431;\n"
    "  add.s32   %r690, %r690, 1;\n"
    "  setp.lt.s32   %p119, %r690, %r645;\n"
    "  @%p119 bra   $L__BB2_257;\n"
    "$L__BB2_258:\n"
    "  mul.wide.s32   %rd258, %r49, 4;\n"
    "  add.s64   %rd257, %rd39, %rd258;\n"
    "  atom.add.f32 %f432, [%rd257], %f581;\n"
    "$L__BB2_259:\n"
    "  mov.u32 %r652, %tid.x;\n"
    "  mov.u32 %r655, %ntid.x;\n"
    "  mad.lo.s32   %r52, %r655, 7, %r652;\n"
    "  setp.ge.s32   %p120, %r52, %r56;\n"
    "  @%p120 bra   $L__BB2_264;\n"
    "  mov.u32 %r659, %ntid.y;\n"
    "  setp.lt.s32   %p121, %r659, 1;\n"
    "  mov.f32   %f583, 0f00000000;\n"
    "  @%p121 bra   $L__BB2_263;\n"
    "  mov.f32   %f583, 0f00000000;\n"
    "  mov.u32   %r691, 0;\n"
    "  mov.u32 %r662, %tid.x;\n"
    "  mov.u32 %r665, %ntid.x;\n"
    "  mov.u32 %r669, %ntid.y;\n"
    "$L__BB2_262:\n"
    "  mad.lo.s32   %r671, %r691, %r30, %r662;\n"
    "  mad.lo.s32   %r672, %r665, 7, %r671;\n"
    "  shl.b32   %r673, %r672, 2;\n"
    "  add.s32   %r675, %r449, %r673;\n"
    "  ld.shared.f32   %f436, [%r675];\n"
    "  add.f32   %f583, %f583, %f436;\n"
    "  add.s32   %r691, %r691, 1;\n"
    "  setp.lt.s32   %p122, %r691, %r669;\n"
    "  @%p122 bra   $L__BB2_262;\n"
    "$L__BB2_263:\n"
    "  mul.wide.s32   %rd260, %r52, 4;\n"
    "  add.s64   %rd259, %rd39, %rd260;\n"
    "  atom.add.f32 %f437, [%rd259], %f583;\n"
    "$L__BB2_264:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry alien_xf_softmax_fwd(\n"
    "  .param .u64 alien_xf_softmax_fwd_param_0,\n"
    "  .param .u64 alien_xf_softmax_fwd_param_1,\n"
    "  .param .u64 alien_xf_softmax_fwd_param_2,\n"
    "  .param .u32 alien_xf_softmax_fwd_param_3,\n"
    "  .param .f32 alien_xf_softmax_fwd_param_4,\n"
    "  .param .u32 alien_xf_softmax_fwd_param_5,\n"
    "  .param .u32 alien_xf_softmax_fwd_param_6,\n"
    "  .param .u64 alien_xf_softmax_fwd_param_7,\n"
    "  .param .u32 alien_xf_softmax_fwd_param_8,\n"
    "  .param .u32 alien_xf_softmax_fwd_param_9\n"
    ")\n"
    "{\n"
    "  .reg .pred   %p<62>;\n"
    "  .reg .b16   %rs<3>;\n"
    "  .reg .f32   %f<441>;\n"
    "  .reg .b32   %r<126>;\n"
    "  .reg .b64   %rd<92>;\n"
    "  ld.param.u64   %rd40, [alien_xf_softmax_fwd_param_0];\n"
    "  ld.param.u64   %rd41, [alien_xf_softmax_fwd_param_1];\n"
    "  ld.param.u64   %rd42, [alien_xf_softmax_fwd_param_2];\n"
    "  ld.param.u32   %r25, [alien_xf_softmax_fwd_param_3];\n"
    "  ld.param.f32   %f60, [alien_xf_softmax_fwd_param_4];\n"
    "  ld.param.u32   %r26, [alien_xf_softmax_fwd_param_5];\n"
    "  ld.param.u32   %r27, [alien_xf_softmax_fwd_param_6];\n"
    "  ld.param.u64   %rd39, [alien_xf_softmax_fwd_param_7];\n"
    "  ld.param.u32   %r28, [alien_xf_softmax_fwd_param_8];\n"
    "  ld.param.u32   %r29, [alien_xf_softmax_fwd_param_9];\n"
    "  cvta.to.global.u64   %rd1, %rd41;\n"
    "  cvta.to.global.u64   %rd2, %rd40;\n"
    "  mov.u32   %r30, %ctaid.x;\n"
    "  mov.u32   %r31, %ntid.x;\n"
    "  mul.wide.u32   %rd43, %r30, %r31;\n"
    "  mov.u32   %r1, %tid.x;\n"
    "  cvt.u64.u32   %rd44, %r1;\n"
    "  add.s64   %rd45, %rd43, %rd44;\n"
    "  shr.u64   %rd3, %rd45, 5;\n"
    "  and.b32    %r2, %r1, 31;\n"
    "  setp.ge.s64   %p6, %rd3, %rd42;\n"
    "  @%p6 bra   $L__BB2_64;\n"
    "  setp.eq.s64   %p7, %rd39, 0;\n"
    "  mov.u32   %r119, %r25;\n"
    "  @%p7 bra   $L__BB2_3;\n"
    "  cvta.to.global.u64   %rd46, %rd39;\n"
    "  ld.global.u32   %r32, [%rd46];\n"
    "  add.s32   %r33, %r32, %r28;\n"
    "  setp.lt.s32   %p8, %r33, 0;\n"
    "  min.s32   %r34, %r33, %r25;\n"
    "  selp.b32   %r119, 0, %r34, %p8;\n"
    "$L__BB2_3:\n"
    "  setp.eq.s32   %p9, %r26, 0;\n"
    "  @%p9 bra   $L__BB2_8;\n"
    "  cvt.s64.s32   %rd4, %r27;\n"
    "  or.b64    %rd47, %rd3, %rd4;\n"
    "  and.b64    %rd48, %rd47, -4294967296;\n"
    "  setp.eq.s64   %p10, %rd48, 0;\n"
    "  @%p10 bra   $L__BB2_6;\n"
    "  rem.s64   %rd81, %rd3, %rd4;\n"
    "  bra.uni   $L__BB2_7;\n"
    "$L__BB2_6:\n"
    "  cvt.u32.u64   %r35, %rd4;\n"
    "  cvt.u32.u64   %r36, %rd3;\n"
    "  rem.u32   %r37, %r36, %r35;\n"
    "  cvt.u64.u32   %rd81, %r37;\n"
    "$L__BB2_7:\n"
    "  mov.u32   %r38, 1;\n"
    "  sub.s32   %r39, %r38, %r27;\n"
    "  add.s32   %r40, %r39, %r119;\n"
    "  cvt.u32.u64   %r41, %rd81;\n"
    "  add.s32   %r42, %r40, %r41;\n"
    "  min.s32   %r43, %r42, %r119;\n"
    "  max.s32   %r119, %r43, 0;\n"
    "$L__BB2_8:\n"
    "  cvt.s64.s32   %rd8, %r25;\n"
    "  and.b32    %r7, %r29, 2;\n"
    "  setp.ge.s32   %p11, %r2, %r119;\n"
    "  mov.f32   %f427, 0f00000000;\n"
    "  mov.f32   %f419, 0fFF800000;\n"
    "  mov.f32   %f420, %f427;\n"
    "  @%p11 bra   $L__BB2_24;\n"
    "  and.b32    %r44, %r29, 1;\n"
    "  setp.eq.b32   %p12, %r44, 1;\n"
    "  mov.pred   %p13, 0;\n"
    "  xor.pred    %p14, %p12, %p13;\n"
    "  not.pred   %p15, %p14;\n"
    "  @%p15 bra   $L__BB2_17;\n"
    "  bra.uni   $L__BB2_10;\n"
    "$L__BB2_17:\n"
    "  mul.lo.s64   %rd54, %rd3, %rd8;\n"
    "  and.b64    %rd56, %rd44, 31;\n"
    "  add.s64   %rd57, %rd54, %rd56;\n"
    "  shl.b64   %rd58, %rd57, 2;\n"
    "  add.s64   %rd83, %rd2, %rd58;\n"
    "  mov.f32   %f419, 0fFF800000;\n"
    "  mov.f32   %f420, 0f00000000;\n"
    "  mov.u32   %r121, %r2;\n"
    "  bra.uni   $L__BB2_18;\n"
    "$L__BB2_19:\n"
    "  setp.nan.f32   %p21, %f10, %f10;\n"
    "  mov.f32   %f419, %f10;\n"
    "  mov.f32   %f420, %f10;\n"
    "  @%p21 bra   $L__BB2_23;\n"
    "  setp.lt.f32   %p22, %f9, %f10;\n"
    "  @%p22 bra   $L__BB2_22;\n"
    "  bra.uni   $L__BB2_21;\n"
    "$L__BB2_22:\n"
    "  sub.f32   %f118, %f9, %f10;\n"
    "  mov.f32   %f119, 0f3F000000;\n"
    "  mov.f32   %f120, 0f3BBB989D;\n"
    "  fma.rn.f32   %f121, %f118, %f120, %f119;\n"
    "  cvt.sat.f32.f32   %f122, %f121;\n"
    "  mov.f32   %f123, 0f4B400001;\n"
    "  mov.f32   %f124, 0f437C0000;\n"
    "  fma.rm.f32   %f125, %f122, %f124, %f123;\n"
    "  add.f32   %f126, %f125, 0fCB40007F;\n"
    "  neg.f32   %f127, %f126;\n"
    "  mov.f32   %f128, 0f3FB8AA3B;\n"
    "  fma.rn.f32   %f129, %f118, %f128, %f127;\n"
    "  mov.f32   %f130, 0f32A57060;\n"
    "  fma.rn.f32   %f131, %f118, %f130, %f129;\n"
    "  mov.b32   %r53, %f125;\n"
    "  shl.b32   %r54, %r53, 23;\n"
    "  mov.b32   %f132, %r54;\n"
    "  ex2.approx.ftz.f32   %f133, %f131;\n"
    "  mul.f32   %f134, %f133, %f132;\n"
    "  fma.rn.f32   %f420, %f8, %f134, 0f3F800000;\n"
    "  mov.f32   %f419, %f10;\n"
    "  bra.uni   $L__BB2_23;\n"
    "$L__BB2_21:\n"
    "  sub.f32   %f102, %f10, %f9;\n"
    "  mov.f32   %f103, 0f3F000000;\n"
    "  mov.f32   %f104, 0f3BBB989D;\n"
    "  fma.rn.f32   %f105, %f102, %f104, %f103;\n"
    "  cvt.sat.f32.f32   %f106, %f105;\n"
    "  mov.f32   %f107, 0f4B400001;\n"
    "  mov.f32   %f108, 0f437C0000;\n"
    "  fma.rm.f32   %f109, %f106, %f108, %f107;\n"
    "  add.f32   %f110, %f109, 0fCB40007F;\n"
    "  neg.f32   %f111, %f110;\n"
    "  mov.f32   %f112, 0f3FB8AA3B;\n"
    "  fma.rn.f32   %f113, %f102, %f112, %f111;\n"
    "  mov.f32   %f114, 0f32A57060;\n"
    "  fma.rn.f32   %f115, %f102, %f114, %f113;\n"
    "  mov.b32   %r51, %f109;\n"
    "  shl.b32   %r52, %r51, 23;\n"
    "  mov.b32   %f116, %r52;\n"
    "  ex2.approx.ftz.f32   %f117, %f115;\n"
    "  fma.rn.f32   %f420, %f117, %f116, %f8;\n"
    "  mov.f32   %f419, %f9;\n"
    "  bra.uni   $L__BB2_23;\n"
    "$L__BB2_18:\n"
    "  .pragma \"nounroll\";\n"
    "  mov.f32   %f9, %f419;\n"
    "  mov.f32   %f8, %f420;\n"
    "  ld.global.f32   %f101, [%rd83];\n"
    "  mul.f32   %f10, %f101, %f60;\n"
    "  setp.eq.f32   %p20, %f10, 0fFF800000;\n"
    "  @%p20 bra   $L__BB2_23;\n"
    "  bra.uni   $L__BB2_19;\n"
    "$L__BB2_23:\n"
    "  add.s64   %rd83, %rd83, 128;\n"
    "  add.s32   %r121, %r121, 32;\n"
    "  setp.lt.s32   %p23, %r121, %r119;\n"
    "  @%p23 bra   $L__BB2_18;\n"
    "  bra.uni   $L__BB2_24;\n"
    "$L__BB2_10:\n"
    "  mul.lo.s64   %rd49, %rd3, %rd8;\n"
    "  and.b64    %rd51, %rd44, 31;\n"
    "  add.s64   %rd52, %rd49, %rd51;\n"
    "  shl.b64   %rd53, %rd52, 1;\n"
    "  add.s64   %rd82, %rd2, %rd53;\n"
    "  mov.f32   %f419, 0fFF800000;\n"
    "  mov.f32   %f420, 0f00000000;\n"
    "  mov.u32   %r120, %r2;\n"
    "  bra.uni   $L__BB2_11;\n"
    "$L__BB2_12:\n"
    "  setp.nan.f32   %p17, %f3, %f3;\n"
    "  mov.f32   %f419, %f3;\n"
    "  mov.f32   %f420, %f3;\n"
    "  @%p17 bra   $L__BB2_16;\n"
    "  setp.lt.f32   %p18, %f2, %f3;\n"
    "  @%p18 bra   $L__BB2_15;\n"
    "  bra.uni   $L__BB2_14;\n"
    "$L__BB2_15:\n"
    "  sub.f32   %f82, %f2, %f3;\n"
    "  mov.f32   %f83, 0f3F000000;\n"
    "  mov.f32   %f84, 0f3BBB989D;\n"
    "  fma.rn.f32   %f85, %f82, %f84, %f83;\n"
    "  cvt.sat.f32.f32   %f86, %f85;\n"
    "  mov.f32   %f87, 0f4B400001;\n"
    "  mov.f32   %f88, 0f437C0000;\n"
    "  fma.rm.f32   %f89, %f86, %f88, %f87;\n"
    "  add.f32   %f90, %f89, 0fCB40007F;\n"
    "  neg.f32   %f91, %f90;\n"
    "  mov.f32   %f92, 0f3FB8AA3B;\n"
    "  fma.rn.f32   %f93, %f82, %f92, %f91;\n"
    "  mov.f32   %f94, 0f32A57060;\n"
    "  fma.rn.f32   %f95, %f82, %f94, %f93;\n"
    "  mov.b32   %r49, %f89;\n"
    "  shl.b32   %r50, %r49, 23;\n"
    "  mov.b32   %f96, %r50;\n"
    "  ex2.approx.ftz.f32   %f97, %f95;\n"
    "  mul.f32   %f98, %f97, %f96;\n"
    "  fma.rn.f32   %f420, %f1, %f98, 0f3F800000;\n"
    "  mov.f32   %f419, %f3;\n"
    "  bra.uni   $L__BB2_16;\n"
    "$L__BB2_14:\n"
    "  sub.f32   %f66, %f3, %f2;\n"
    "  mov.f32   %f67, 0f3F000000;\n"
    "  mov.f32   %f68, 0f3BBB989D;\n"
    "  fma.rn.f32   %f69, %f66, %f68, %f67;\n"
    "  cvt.sat.f32.f32   %f70, %f69;\n"
    "  mov.f32   %f71, 0f4B400001;\n"
    "  mov.f32   %f72, 0f437C0000;\n"
    "  fma.rm.f32   %f73, %f70, %f72, %f71;\n"
    "  add.f32   %f74, %f73, 0fCB40007F;\n"
    "  neg.f32   %f75, %f74;\n"
    "  mov.f32   %f76, 0f3FB8AA3B;\n"
    "  fma.rn.f32   %f77, %f66, %f76, %f75;\n"
    "  mov.f32   %f78, 0f32A57060;\n"
    "  fma.rn.f32   %f79, %f66, %f78, %f77;\n"
    "  mov.b32   %r47, %f73;\n"
    "  shl.b32   %r48, %r47, 23;\n"
    "  mov.b32   %f80, %r48;\n"
    "  ex2.approx.ftz.f32   %f81, %f79;\n"
    "  fma.rn.f32   %f420, %f81, %f80, %f1;\n"
    "  mov.f32   %f419, %f2;\n"
    "  bra.uni   $L__BB2_16;\n"
    "$L__BB2_11:\n"
    "  .pragma \"nounroll\";\n"
    "  mov.f32   %f2, %f419;\n"
    "  mov.f32   %f1, %f420;\n"
    "  ld.global.u16   %r45, [%rd82];\n"
    "  shl.b32   %r46, %r45, 16;\n"
    "  mov.b32   %f65, %r46;\n"
    "  mul.f32   %f3, %f65, %f60;\n"
    "  setp.eq.f32   %p16, %f3, 0fFF800000;\n"
    "  @%p16 bra   $L__BB2_16;\n"
    "  bra.uni   $L__BB2_12;\n"
    "$L__BB2_16:\n"
    "  add.s64   %rd82, %rd82, 64;\n"
    "  add.s32   %r120, %r120, 32;\n"
    "  setp.lt.s32   %p19, %r120, %r119;\n"
    "  @%p19 bra   $L__BB2_11;\n"
    "$L__BB2_24:\n"
    "  mov.b32   %r55, %f419;\n"
    "  mov.u32   %r56, 31;\n"
    "  mov.u32   %r57, 16;\n"
    "  mov.u32   %r58, -1;\n"
    "  shfl.sync.bfly.b32   %r59|%p24, %r55, %r57, %r56, %r58;\n"
    "  mov.b32   %f137, %r59;\n"
    "  mov.b32   %r60, %f420;\n"
    "  shfl.sync.bfly.b32   %r12|%p1, %r60, %r57, %r56, %r58;\n"
    "  max.NaN.f32 %f135, %f419, %f137;\n"
    "  setp.eq.f32   %p25, %f419, 0fFF800000;\n"
    "  @%p25 bra   $L__BB2_26;\n"
    "  sub.f32   %f139, %f419, %f135;\n"
    "  mov.f32   %f140, 0f3F000000;\n"
    "  mov.f32   %f141, 0f3BBB989D;\n"
    "  fma.rn.f32   %f142, %f139, %f141, %f140;\n"
    "  cvt.sat.f32.f32   %f143, %f142;\n"
    "  mov.f32   %f144, 0f4B400001;\n"
    "  mov.f32   %f145, 0f437C0000;\n"
    "  fma.rm.f32   %f146, %f143, %f145, %f144;\n"
    "  add.f32   %f147, %f146, 0fCB40007F;\n"
    "  neg.f32   %f148, %f147;\n"
    "  mov.f32   %f149, 0f3FB8AA3B;\n"
    "  fma.rn.f32   %f150, %f139, %f149, %f148;\n"
    "  mov.f32   %f151, 0f32A57060;\n"
    "  fma.rn.f32   %f152, %f139, %f151, %f150;\n"
    "  mov.b32   %r61, %f146;\n"
    "  shl.b32   %r62, %r61, 23;\n"
    "  mov.b32   %f153, %r62;\n"
    "  ex2.approx.ftz.f32   %f154, %f152;\n"
    "  mul.f32   %f155, %f154, %f153;\n"
    "  mul.f32   %f427, %f420, %f155;\n"
    "$L__BB2_26:\n"
    "  setp.eq.f32   %p26, %f137, 0fFF800000;\n"
    "  mov.f32   %f429, 0f00000000;\n"
    "  mov.f32   %f428, %f429;\n"
    "  @%p26 bra   $L__BB2_28;\n"
    "  sub.f32   %f157, %f137, %f135;\n"
    "  mov.f32   %f158, 0f3F000000;\n"
    "  mov.f32   %f159, 0f3BBB989D;\n"
    "  fma.rn.f32   %f160, %f157, %f159, %f158;\n"
    "  cvt.sat.f32.f32   %f161, %f160;\n"
    "  mov.f32   %f162, 0f4B400001;\n"
    "  mov.f32   %f163, 0f437C0000;\n"
    "  fma.rm.f32   %f164, %f161, %f163, %f162;\n"
    "  add.f32   %f165, %f164, 0fCB40007F;\n"
    "  neg.f32   %f166, %f165;\n"
    "  mov.f32   %f167, 0f3FB8AA3B;\n"
    "  fma.rn.f32   %f168, %f157, %f167, %f166;\n"
    "  mov.f32   %f169, 0f32A57060;\n"
    "  fma.rn.f32   %f170, %f157, %f169, %f168;\n"
    "  mov.b32   %r63, %f164;\n"
    "  shl.b32   %r64, %r63, 23;\n"
    "  mov.b32   %f171, %r64;\n"
    "  ex2.approx.ftz.f32   %f172, %f170;\n"
    "  mul.f32   %f173, %f172, %f171;\n"
    "  mov.b32   %f174, %r12;\n"
    "  mul.f32   %f428, %f173, %f174;\n"
    "$L__BB2_28:\n"
    "  mov.b32   %r65, %f135;\n"
    "  mov.u32   %r66, 31;\n"
    "  mov.u32   %r67, 8;\n"
    "  mov.u32   %r68, -1;\n"
    "  shfl.sync.bfly.b32   %r69|%p27, %r65, %r67, %r66, %r68;\n"
    "  mov.b32   %f177, %r69;\n"
    "  add.f32   %f24, %f427, %f428;\n"
    "  mov.b32   %r70, %f24;\n"
    "  shfl.sync.bfly.b32   %r13|%p2, %r70, %r67, %r66, %r68;\n"
    "  max.NaN.f32 %f175, %f135, %f177;\n"
    "  setp.eq.f32   %p28, %f135, 0fFF800000;\n"
    "  @%p28 bra   $L__BB2_30;\n"
    "  sub.f32   %f179, %f135, %f175;\n"
    "  mov.f32   %f180, 0f3F000000;\n"
    "  mov.f32   %f181, 0f3BBB989D;\n"
    "  fma.rn.f32   %f182, %f179, %f181, %f180;\n"
    "  cvt.sat.f32.f32   %f183, %f182;\n"
    "  mov.f32   %f184, 0f4B400001;\n"
    "  mov.f32   %f185, 0f437C0000;\n"
    "  fma.rm.f32   %f186, %f183, %f185, %f184;\n"
    "  add.f32   %f187, %f186, 0fCB40007F;\n"
    "  neg.f32   %f188, %f187;\n"
    "  mov.f32   %f189, 0f3FB8AA3B;\n"
    "  fma.rn.f32   %f190, %f179, %f189, %f188;\n"
    "  mov.f32   %f191, 0f32A57060;\n"
    "  fma.rn.f32   %f192, %f179, %f191, %f190;\n"
    "  mov.b32   %r71, %f186;\n"
    "  shl.b32   %r72, %r71, 23;\n"
    "  mov.b32   %f193, %r72;\n"
    "  ex2.approx.ftz.f32   %f194, %f192;\n"
    "  mul.f32   %f195, %f194, %f193;\n"
    "  mul.f32   %f429, %f24, %f195;\n"
    "$L__BB2_30:\n"
    "  setp.eq.f32   %p29, %f177, 0fFF800000;\n"
    "  mov.f32   %f431, 0f00000000;\n"
    "  mov.f32   %f430, %f431;\n"
    "  @%p29 bra   $L__BB2_32;\n"
    "  sub.f32   %f197, %f177, %f175;\n"
    "  mov.f32   %f198, 0f3F000000;\n"
    "  mov.f32   %f199, 0f3BBB989D;\n"
    "  fma.rn.f32   %f200, %f197, %f199, %f198;\n"
    "  cvt.sat.f32.f32   %f201, %f200;\n"
    "  mov.f32   %f202, 0f4B400001;\n"
    "  mov.f32   %f203, 0f437C0000;\n"
    "  fma.rm.f32   %f204, %f201, %f203, %f202;\n"
    "  add.f32   %f205, %f204, 0fCB40007F;\n"
    "  neg.f32   %f206, %f205;\n"
    "  mov.f32   %f207, 0f3FB8AA3B;\n"
    "  fma.rn.f32   %f208, %f197, %f207, %f206;\n"
    "  mov.f32   %f209, 0f32A57060;\n"
    "  fma.rn.f32   %f210, %f197, %f209, %f208;\n"
    "  mov.b32   %r73, %f204;\n"
    "  shl.b32   %r74, %r73, 23;\n"
    "  mov.b32   %f211, %r74;\n"
    "  ex2.approx.ftz.f32   %f212, %f210;\n"
    "  mul.f32   %f213, %f212, %f211;\n"
    "  mov.b32   %f214, %r13;\n"
    "  mul.f32   %f430, %f213, %f214;\n"
    "$L__BB2_32:\n"
    "  mov.b32   %r75, %f175;\n"
    "  mov.u32   %r76, 31;\n"
    "  mov.u32   %r77, 4;\n"
    "  mov.u32   %r78, -1;\n"
    "  shfl.sync.bfly.b32   %r79|%p30, %r75, %r77, %r76, %r78;\n"
    "  mov.b32   %f217, %r79;\n"
    "  add.f32   %f31, %f429, %f430;\n"
    "  mov.b32   %r80, %f31;\n"
    "  shfl.sync.bfly.b32   %r14|%p3, %r80, %r77, %r76, %r78;\n"
    "  max.NaN.f32 %f215, %f175, %f217;\n"
    "  setp.eq.f32   %p31, %f175, 0fFF800000;\n"
    "  @%p31 bra   $L__BB2_34;\n"
    "  sub.f32   %f219, %f175, %f215;\n"
    "  mov.f32   %f220, 0f3F000000;\n"
    "  mov.f32   %f221, 0f3BBB989D;\n"
    "  fma.rn.f32   %f222, %f219, %f221, %f220;\n"
    "  cvt.sat.f32.f32   %f223, %f222;\n"
    "  mov.f32   %f224, 0f4B400001;\n"
    "  mov.f32   %f225, 0f437C0000;\n"
    "  fma.rm.f32   %f226, %f223, %f225, %f224;\n"
    "  add.f32   %f227, %f226, 0fCB40007F;\n"
    "  neg.f32   %f228, %f227;\n"
    "  mov.f32   %f229, 0f3FB8AA3B;\n"
    "  fma.rn.f32   %f230, %f219, %f229, %f228;\n"
    "  mov.f32   %f231, 0f32A57060;\n"
    "  fma.rn.f32   %f232, %f219, %f231, %f230;\n"
    "  mov.b32   %r81, %f226;\n"
    "  shl.b32   %r82, %r81, 23;\n"
    "  mov.b32   %f233, %r82;\n"
    "  ex2.approx.ftz.f32   %f234, %f232;\n"
    "  mul.f32   %f235, %f234, %f233;\n"
    "  mul.f32   %f431, %f31, %f235;\n"
    "$L__BB2_34:\n"
    "  setp.eq.f32   %p32, %f217, 0fFF800000;\n"
    "  mov.f32   %f433, 0f00000000;\n"
    "  mov.f32   %f432, %f433;\n"
    "  @%p32 bra   $L__BB2_36;\n"
    "  sub.f32   %f237, %f217, %f215;\n"
    "  mov.f32   %f238, 0f3F000000;\n"
    "  mov.f32   %f239, 0f3BBB989D;\n"
    "  fma.rn.f32   %f240, %f237, %f239, %f238;\n"
    "  cvt.sat.f32.f32   %f241, %f240;\n"
    "  mov.f32   %f242, 0f4B400001;\n"
    "  mov.f32   %f243, 0f437C0000;\n"
    "  fma.rm.f32   %f244, %f241, %f243, %f242;\n"
    "  add.f32   %f245, %f244, 0fCB40007F;\n"
    "  neg.f32   %f246, %f245;\n"
    "  mov.f32   %f247, 0f3FB8AA3B;\n"
    "  fma.rn.f32   %f248, %f237, %f247, %f246;\n"
    "  mov.f32   %f249, 0f32A57060;\n"
    "  fma.rn.f32   %f250, %f237, %f249, %f248;\n"
    "  mov.b32   %r83, %f244;\n"
    "  shl.b32   %r84, %r83, 23;\n"
    "  mov.b32   %f251, %r84;\n"
    "  ex2.approx.ftz.f32   %f252, %f250;\n"
    "  mul.f32   %f253, %f252, %f251;\n"
    "  mov.b32   %f254, %r14;\n"
    "  mul.f32   %f432, %f253, %f254;\n"
    "$L__BB2_36:\n"
    "  mov.b32   %r85, %f215;\n"
    "  mov.u32   %r86, 31;\n"
    "  mov.u32   %r87, 2;\n"
    "  mov.u32   %r88, -1;\n"
    "  shfl.sync.bfly.b32   %r89|%p33, %r85, %r87, %r86, %r88;\n"
    "  mov.b32   %f257, %r89;\n"
    "  add.f32   %f38, %f431, %f432;\n"
    "  mov.b32   %r90, %f38;\n"
    "  shfl.sync.bfly.b32   %r15|%p4, %r90, %r87, %r86, %r88;\n"
    "  max.NaN.f32 %f255, %f215, %f257;\n"
    "  setp.eq.f32   %p34, %f215, 0fFF800000;\n"
    "  @%p34 bra   $L__BB2_38;\n"
    "  sub.f32   %f259, %f215, %f255;\n"
    "  mov.f32   %f260, 0f3F000000;\n"
    "  mov.f32   %f261, 0f3BBB989D;\n"
    "  fma.rn.f32   %f262, %f259, %f261, %f260;\n"
    "  cvt.sat.f32.f32   %f263, %f262;\n"
    "  mov.f32   %f264, 0f4B400001;\n"
    "  mov.f32   %f265, 0f437C0000;\n"
    "  fma.rm.f32   %f266, %f263, %f265, %f264;\n"
    "  add.f32   %f267, %f266, 0fCB40007F;\n"
    "  neg.f32   %f268, %f267;\n"
    "  mov.f32   %f269, 0f3FB8AA3B;\n"
    "  fma.rn.f32   %f270, %f259, %f269, %f268;\n"
    "  mov.f32   %f271, 0f32A57060;\n"
    "  fma.rn.f32   %f272, %f259, %f271, %f270;\n"
    "  mov.b32   %r91, %f266;\n"
    "  shl.b32   %r92, %r91, 23;\n"
    "  mov.b32   %f273, %r92;\n"
    "  ex2.approx.ftz.f32   %f274, %f272;\n"
    "  mul.f32   %f275, %f274, %f273;\n"
    "  mul.f32   %f433, %f38, %f275;\n"
    "$L__BB2_38:\n"
    "  setp.eq.f32   %p35, %f257, 0fFF800000;\n"
    "  mov.f32   %f435, 0f00000000;\n"
    "  mov.f32   %f434, %f435;\n"
    "  @%p35 bra   $L__BB2_40;\n"
    "  sub.f32   %f277, %f257, %f255;\n"
    "  mov.f32   %f278, 0f3F000000;\n"
    "  mov.f32   %f279, 0f3BBB989D;\n"
    "  fma.rn.f32   %f280, %f277, %f279, %f278;\n"
    "  cvt.sat.f32.f32   %f281, %f280;\n"
    "  mov.f32   %f282, 0f4B400001;\n"
    "  mov.f32   %f283, 0f437C0000;\n"
    "  fma.rm.f32   %f284, %f281, %f283, %f282;\n"
    "  add.f32   %f285, %f284, 0fCB40007F;\n"
    "  neg.f32   %f286, %f285;\n"
    "  mov.f32   %f287, 0f3FB8AA3B;\n"
    "  fma.rn.f32   %f288, %f277, %f287, %f286;\n"
    "  mov.f32   %f289, 0f32A57060;\n"
    "  fma.rn.f32   %f290, %f277, %f289, %f288;\n"
    "  mov.b32   %r93, %f284;\n"
    "  shl.b32   %r94, %r93, 23;\n"
    "  mov.b32   %f291, %r94;\n"
    "  ex2.approx.ftz.f32   %f292, %f290;\n"
    "  mul.f32   %f293, %f292, %f291;\n"
    "  mov.b32   %f294, %r15;\n"
    "  mul.f32   %f434, %f293, %f294;\n"
    "$L__BB2_40:\n"
    "  mov.b32   %r95, %f255;\n"
    "  mov.u32   %r96, 31;\n"
    "  mov.u32   %r97, 1;\n"
    "  mov.u32   %r98, -1;\n"
    "  shfl.sync.bfly.b32   %r99|%p36, %r95, %r97, %r96, %r98;\n"
    "  mov.b32   %f297, %r99;\n"
    "  add.f32   %f45, %f433, %f434;\n"
    "  mov.b32   %r100, %f45;\n"
    "  shfl.sync.bfly.b32   %r16|%p5, %r100, %r97, %r96, %r98;\n"
    "  max.NaN.f32 %f295, %f255, %f297;\n"
    "  setp.eq.f32   %p37, %f255, 0fFF800000;\n"
    "  @%p37 bra   $L__BB2_42;\n"
    "  sub.f32   %f299, %f255, %f295;\n"
    "  mov.f32   %f300, 0f3F000000;\n"
    "  mov.f32   %f301, 0f3BBB989D;\n"
    "  fma.rn.f32   %f302, %f299, %f301, %f300;\n"
    "  cvt.sat.f32.f32   %f303, %f302;\n"
    "  mov.f32   %f304, 0f4B400001;\n"
    "  mov.f32   %f305, 0f437C0000;\n"
    "  fma.rm.f32   %f306, %f303, %f305, %f304;\n"
    "  add.f32   %f307, %f306, 0fCB40007F;\n"
    "  neg.f32   %f308, %f307;\n"
    "  mov.f32   %f309, 0f3FB8AA3B;\n"
    "  fma.rn.f32   %f310, %f299, %f309, %f308;\n"
    "  mov.f32   %f311, 0f32A57060;\n"
    "  fma.rn.f32   %f312, %f299, %f311, %f310;\n"
    "  mov.b32   %r101, %f306;\n"
    "  shl.b32   %r102, %r101, 23;\n"
    "  mov.b32   %f313, %r102;\n"
    "  ex2.approx.ftz.f32   %f314, %f312;\n"
    "  mul.f32   %f315, %f314, %f313;\n"
    "  mul.f32   %f435, %f45, %f315;\n"
    "$L__BB2_42:\n"
    "  setp.eq.f32   %p38, %f297, 0fFF800000;\n"
    "  mov.f32   %f436, 0f00000000;\n"
    "  @%p38 bra   $L__BB2_44;\n"
    "  sub.f32   %f317, %f297, %f295;\n"
    "  mov.f32   %f318, 0f3F000000;\n"
    "  mov.f32   %f319, 0f3BBB989D;\n"
    "  fma.rn.f32   %f320, %f317, %f319, %f318;\n"
    "  cvt.sat.f32.f32   %f321, %f320;\n"
    "  mov.f32   %f322, 0f4B400001;\n"
    "  mov.f32   %f323, 0f437C0000;\n"
    "  fma.rm.f32   %f324, %f321, %f323, %f322;\n"
    "  add.f32   %f325, %f324, 0fCB40007F;\n"
    "  neg.f32   %f326, %f325;\n"
    "  mov.f32   %f327, 0f3FB8AA3B;\n"
    "  fma.rn.f32   %f328, %f317, %f327, %f326;\n"
    "  mov.f32   %f329, 0f32A57060;\n"
    "  fma.rn.f32   %f330, %f317, %f329, %f328;\n"
    "  mov.b32   %r103, %f324;\n"
    "  shl.b32   %r104, %r103, 23;\n"
    "  mov.b32   %f331, %r104;\n"
    "  ex2.approx.ftz.f32   %f332, %f330;\n"
    "  mul.f32   %f333, %f332, %f331;\n"
    "  mov.b32   %f334, %r16;\n"
    "  mul.f32   %f436, %f333, %f334;\n"
    "$L__BB2_44:\n"
    "  add.f32   %f51, %f435, %f436;\n"
    "  setp.ge.s32   %p39, %r2, %r25;\n"
    "  @%p39 bra   $L__BB2_64;\n"
    "  and.b32    %r105, %r29, 1;\n"
    "  setp.eq.b32   %p40, %r105, 1;\n"
    "  mov.pred   %p41, 0;\n"
    "  xor.pred    %p42, %p40, %p41;\n"
    "  not.pred   %p43, %p42;\n"
    "  @%p43 bra   $L__BB2_55;\n"
    "  bra.uni   $L__BB2_46;\n"
    "$L__BB2_55:\n"
    "  setp.eq.s32   %p53, %r7, 0;\n"
    "  @%p53 bra   $L__BB2_60;\n"
    "  bra.uni   $L__BB2_56;\n"
    "$L__BB2_60:\n"
    "  mul.lo.s64   %rd76, %rd3, %rd8;\n"
    "  and.b64    %rd78, %rd44, 31;\n"
    "  add.s64   %rd79, %rd76, %rd78;\n"
    "  shl.b64   %rd80, %rd79, 2;\n"
    "  add.s64   %rd91, %rd1, %rd80;\n"
    "  add.s64   %rd90, %rd2, %rd80;\n"
    "$L__BB2_61:\n"
    "  .pragma \"nounroll\";\n"
    "  setp.ge.s32   %p58, %r2, %r119;\n"
    "  setp.eq.f32   %p59, %f295, 0fFF800000;\n"
    "  mov.f32   %f440, 0f00000000;\n"
    "  or.pred    %p60, %p59, %p58;\n"
    "  @%p60 bra   $L__BB2_63;\n"
    "  ld.global.f32   %f398, [%rd90];\n"
    "  mul.f32   %f399, %f398, %f60;\n"
    "  sub.f32   %f400, %f399, %f295;\n"
    "  mov.f32   %f401, 0f3F000000;\n"
    "  mov.f32   %f402, 0f3BBB989D;\n"
    "  fma.rn.f32   %f403, %f400, %f402, %f401;\n"
    "  cvt.sat.f32.f32   %f404, %f403;\n"
    "  mov.f32   %f405, 0f4B400001;\n"
    "  mov.f32   %f406, 0f437C0000;\n"
    "  fma.rm.f32   %f407, %f404, %f406, %f405;\n"
    "  add.f32   %f408, %f407, 0fCB40007F;\n"
    "  neg.f32   %f409, %f408;\n"
    "  mov.f32   %f410, 0f3FB8AA3B;\n"
    "  fma.rn.f32   %f411, %f400, %f410, %f409;\n"
    "  mov.f32   %f412, 0f32A57060;\n"
    "  fma.rn.f32   %f413, %f400, %f412, %f411;\n"
    "  mov.b32   %r116, %f407;\n"
    "  shl.b32   %r117, %r116, 23;\n"
    "  mov.b32   %f414, %r117;\n"
    "  ex2.approx.ftz.f32   %f415, %f413;\n"
    "  mul.f32   %f416, %f415, %f414;\n"
    "  div.rn.f32   %f440, %f416, %f51;\n"
    "$L__BB2_63:\n"
    "  st.global.f32   [%rd91], %f440;\n"
    "  add.s64   %rd91, %rd91, 128;\n"
    "  add.s64   %rd90, %rd90, 128;\n"
    "  add.s32   %r2, %r2, 32;\n"
    "  setp.lt.s32   %p61, %r2, %r25;\n"
    "  @%p61 bra   $L__BB2_61;\n"
    "  bra.uni   $L__BB2_64;\n"
    "$L__BB2_46:\n"
    "  setp.eq.s32   %p44, %r7, 0;\n"
    "  @%p44 bra   $L__BB2_51;\n"
    "  bra.uni   $L__BB2_47;\n"
    "$L__BB2_51:\n"
    "  mul.lo.s64   %rd64, %rd3, %rd8;\n"
    "  and.b64    %rd66, %rd44, 31;\n"
    "  add.s64   %rd67, %rd64, %rd66;\n"
    "  shl.b64   %rd68, %rd67, 2;\n"
    "  add.s64   %rd87, %rd1, %rd68;\n"
    "  shl.b64   %rd69, %rd67, 1;\n"
    "  add.s64   %rd86, %rd2, %rd69;\n"
    "$L__BB2_52:\n"
    "  .pragma \"nounroll\";\n"
    "  setp.ge.s32   %p49, %r2, %r119;\n"
    "  setp.eq.f32   %p50, %f295, 0fFF800000;\n"
    "  mov.f32   %f438, 0f00000000;\n"
    "  or.pred    %p51, %p50, %p49;\n"
    "  @%p51 bra   $L__BB2_54;\n"
    "  ld.global.u16   %r110, [%rd86];\n"
    "  shl.b32   %r111, %r110, 16;\n"
    "  mov.b32   %f357, %r111;\n"
    "  mul.f32   %f358, %f357, %f60;\n"
    "  sub.f32   %f359, %f358, %f295;\n"
    "  mov.f32   %f360, 0f3F000000;\n"
    "  mov.f32   %f361, 0f3BBB989D;\n"
    "  fma.rn.f32   %f362, %f359, %f361, %f360;\n"
    "  cvt.sat.f32.f32   %f363, %f362;\n"
    "  mov.f32   %f364, 0f4B400001;\n"
    "  mov.f32   %f365, 0f437C0000;\n"
    "  fma.rm.f32   %f366, %f363, %f365, %f364;\n"
    "  add.f32   %f367, %f366, 0fCB40007F;\n"
    "  neg.f32   %f368, %f367;\n"
    "  mov.f32   %f369, 0f3FB8AA3B;\n"
    "  fma.rn.f32   %f370, %f359, %f369, %f368;\n"
    "  mov.f32   %f371, 0f32A57060;\n"
    "  fma.rn.f32   %f372, %f359, %f371, %f370;\n"
    "  mov.b32   %r112, %f366;\n"
    "  shl.b32   %r113, %r112, 23;\n"
    "  mov.b32   %f373, %r113;\n"
    "  ex2.approx.ftz.f32   %f374, %f372;\n"
    "  mul.f32   %f375, %f374, %f373;\n"
    "  div.rn.f32   %f438, %f375, %f51;\n"
    "$L__BB2_54:\n"
    "  st.global.f32   [%rd87], %f438;\n"
    "  add.s64   %rd87, %rd87, 128;\n"
    "  add.s64   %rd86, %rd86, 64;\n"
    "  add.s32   %r2, %r2, 32;\n"
    "  setp.lt.s32   %p52, %r2, %r25;\n"
    "  @%p52 bra   $L__BB2_52;\n"
    "  bra.uni   $L__BB2_64;\n"
    "$L__BB2_56:\n"
    "  mul.lo.s64   %rd70, %rd3, %rd8;\n"
    "  and.b64    %rd72, %rd44, 31;\n"
    "  add.s64   %rd73, %rd70, %rd72;\n"
    "  shl.b64   %rd74, %rd73, 1;\n"
    "  add.s64   %rd89, %rd1, %rd74;\n"
    "  shl.b64   %rd75, %rd73, 2;\n"
    "  add.s64   %rd88, %rd2, %rd75;\n"
    "$L__BB2_57:\n"
    "  .pragma \"nounroll\";\n"
    "  setp.ge.s32   %p54, %r2, %r119;\n"
    "  setp.eq.f32   %p55, %f295, 0fFF800000;\n"
    "  mov.f32   %f439, 0f00000000;\n"
    "  or.pred    %p56, %p55, %p54;\n"
    "  @%p56 bra   $L__BB2_59;\n"
    "  ld.global.f32   %f377, [%rd88];\n"
    "  mul.f32   %f378, %f377, %f60;\n"
    "  sub.f32   %f379, %f378, %f295;\n"
    "  mov.f32   %f380, 0f3F000000;\n"
    "  mov.f32   %f381, 0f3BBB989D;\n"
    "  fma.rn.f32   %f382, %f379, %f381, %f380;\n"
    "  cvt.sat.f32.f32   %f383, %f382;\n"
    "  mov.f32   %f384, 0f4B400001;\n"
    "  mov.f32   %f385, 0f437C0000;\n"
    "  fma.rm.f32   %f386, %f383, %f385, %f384;\n"
    "  add.f32   %f387, %f386, 0fCB40007F;\n"
    "  neg.f32   %f388, %f387;\n"
    "  mov.f32   %f389, 0f3FB8AA3B;\n"
    "  fma.rn.f32   %f390, %f379, %f389, %f388;\n"
    "  mov.f32   %f391, 0f32A57060;\n"
    "  fma.rn.f32   %f392, %f379, %f391, %f390;\n"
    "  mov.b32   %r114, %f386;\n"
    "  shl.b32   %r115, %r114, 23;\n"
    "  mov.b32   %f393, %r115;\n"
    "  ex2.approx.ftz.f32   %f394, %f392;\n"
    "  mul.f32   %f395, %f394, %f393;\n"
    "  div.rn.f32   %f439, %f395, %f51;\n"
    "$L__BB2_59:\n"
    "  cvt.rn.bf16.f32 %rs2, %f439;\n"
    "  st.global.u16   [%rd89], %rs2;\n"
    "  add.s64   %rd89, %rd89, 64;\n"
    "  add.s64   %rd88, %rd88, 128;\n"
    "  add.s32   %r2, %r2, 32;\n"
    "  setp.lt.s32   %p57, %r2, %r25;\n"
    "  @%p57 bra   $L__BB2_57;\n"
    "  bra.uni   $L__BB2_64;\n"
    "$L__BB2_47:\n"
    "  mul.lo.s64   %rd59, %rd3, %rd8;\n"
    "  and.b64    %rd61, %rd44, 31;\n"
    "  add.s64   %rd62, %rd59, %rd61;\n"
    "  shl.b64   %rd63, %rd62, 1;\n"
    "  add.s64   %rd85, %rd1, %rd63;\n"
    "  add.s64   %rd84, %rd2, %rd63;\n"
    "$L__BB2_48:\n"
    "  .pragma \"nounroll\";\n"
    "  setp.ge.s32   %p45, %r2, %r119;\n"
    "  setp.eq.f32   %p46, %f295, 0fFF800000;\n"
    "  mov.f32   %f437, 0f00000000;\n"
    "  or.pred    %p47, %p46, %p45;\n"
    "  @%p47 bra   $L__BB2_50;\n"
    "  ld.global.u16   %r106, [%rd84];\n"
    "  shl.b32   %r107, %r106, 16;\n"
    "  mov.b32   %f336, %r107;\n"
    "  mul.f32   %f337, %f336, %f60;\n"
    "  sub.f32   %f338, %f337, %f295;\n"
    "  mov.f32   %f339, 0f3F000000;\n"
    "  mov.f32   %f340, 0f3BBB989D;\n"
    "  fma.rn.f32   %f341, %f338, %f340, %f339;\n"
    "  cvt.sat.f32.f32   %f342, %f341;\n"
    "  mov.f32   %f343, 0f4B400001;\n"
    "  mov.f32   %f344, 0f437C0000;\n"
    "  fma.rm.f32   %f345, %f342, %f344, %f343;\n"
    "  add.f32   %f346, %f345, 0fCB40007F;\n"
    "  neg.f32   %f347, %f346;\n"
    "  mov.f32   %f348, 0f3FB8AA3B;\n"
    "  fma.rn.f32   %f349, %f338, %f348, %f347;\n"
    "  mov.f32   %f350, 0f32A57060;\n"
    "  fma.rn.f32   %f351, %f338, %f350, %f349;\n"
    "  mov.b32   %r108, %f345;\n"
    "  shl.b32   %r109, %r108, 23;\n"
    "  mov.b32   %f352, %r109;\n"
    "  ex2.approx.ftz.f32   %f353, %f351;\n"
    "  mul.f32   %f354, %f353, %f352;\n"
    "  div.rn.f32   %f437, %f354, %f51;\n"
    "$L__BB2_50:\n"
    "  cvt.rn.bf16.f32 %rs1, %f437;\n"
    "  st.global.u16   [%rd85], %rs1;\n"
    "  add.s64   %rd85, %rd85, 64;\n"
    "  add.s64   %rd84, %rd84, 64;\n"
    "  add.s32   %r2, %r2, 32;\n"
    "  setp.lt.s32   %p48, %r2, %r25;\n"
    "  @%p48 bra   $L__BB2_48;\n"
    "$L__BB2_64:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry alien_xf_softmax_bwd(\n"
    "  .param .u64 alien_xf_softmax_bwd_param_0,\n"
    "  .param .u64 alien_xf_softmax_bwd_param_1,\n"
    "  .param .u64 alien_xf_softmax_bwd_param_2,\n"
    "  .param .u64 alien_xf_softmax_bwd_param_3,\n"
    "  .param .u32 alien_xf_softmax_bwd_param_4,\n"
    "  .param .f32 alien_xf_softmax_bwd_param_5,\n"
    "  .param .u32 alien_xf_softmax_bwd_param_6\n"
    ")\n"
    "{\n"
    "  .reg .pred   %p<53>;\n"
    "  .reg .b16   %rs<13>;\n"
    "  .reg .f32   %f<168>;\n"
    "  .reg .b32   %r<173>;\n"
    "  .reg .b64   %rd<213>;\n"
    "  ld.param.u64   %rd100, [alien_xf_softmax_bwd_param_0];\n"
    "  ld.param.u64   %rd101, [alien_xf_softmax_bwd_param_1];\n"
    "  ld.param.u64   %rd102, [alien_xf_softmax_bwd_param_2];\n"
    "  ld.param.u64   %rd103, [alien_xf_softmax_bwd_param_3];\n"
    "  ld.param.u32   %r42, [alien_xf_softmax_bwd_param_4];\n"
    "  ld.param.f32   %f32, [alien_xf_softmax_bwd_param_5];\n"
    "  ld.param.u32   %r43, [alien_xf_softmax_bwd_param_6];\n"
    "  mov.u32 %r44, %ctaid.x;\n"
    "  mov.u32 %r47, %ntid.x;\n"
    "  mul.wide.u32   %rd104, %r47, %r44;\n"
    "  mov.u32 %r50, %tid.x;\n"
    "  cvt.u64.u32   %rd105, %r50;\n"
    "  add.s64   %rd106, %rd104, %rd105;\n"
    "  shr.u64   %rd1, %rd106, 5;\n"
    "  mov.u32 %r53, %tid.x;\n"
    "  and.b32    %r1, %r53, 31;\n"
    "  setp.ge.s64   %p1, %rd1, %rd103;\n"
    "  @%p1 bra   $L__BB4_82;\n"
    "  cvta.to.global.u64   %rd107, %rd101;\n"
    "  cvta.to.global.u64   %rd108, %rd100;\n"
    "  cvt.s64.s32   %rd109, %r42;\n"
    "  mul.lo.s64   %rd2, %rd1, %rd109;\n"
    "  cvt.u64.u32   %rd110, %r1;\n"
    "  add.s64   %rd5, %rd2, %rd110;\n"
    "  shl.b64   %rd111, %rd5, 1;\n"
    "  add.s64   %rd3, %rd108, %rd111;\n"
    "  add.s64   %rd4, %rd107, %rd111;\n"
    "  shl.b64   %rd112, %rd5, 2;\n"
    "  add.s64   %rd6, %rd107, %rd112;\n"
    "  add.s64   %rd7, %rd108, %rd112;\n"
    "  setp.ge.s32   %p2, %r1, %r42;\n"
    "  mov.f32   %f167, 0f00000000;\n"
    "  @%p2 bra   $L__BB4_25;\n"
    "  and.b32    %r56, %r43, 1;\n"
    "  setp.eq.b32   %p3, %r56, 1;\n"
    "  mov.pred   %p4, 0;\n"
    "  xor.pred    %p5, %p3, %p4;\n"
    "  not.pred   %p6, %p5;\n"
    "  not.b32   %r57, %r1;\n"
    "  add.s32   %r2, %r57, %r42;\n"
    "  @%p6 bra   $L__BB4_14;\n"
    "  bra.uni   $L__BB4_3;\n"
    "$L__BB4_14:\n"
    "  and.b32    %r81, %r43, 2;\n"
    "  setp.eq.s32   %p14, %r81, 0;\n"
    "  @%p14 bra   $L__BB4_20;\n"
    "  bra.uni   $L__BB4_15;\n"
    "$L__BB4_20:\n"
    "  and.b32    %r90, %r2, 32;\n"
    "  setp.ne.s32   %p18, %r90, 0;\n"
    "  mov.f32   %f167, 0f00000000;\n"
    "  mov.u32   %r162, %r1;\n"
    "  @%p18 bra   $L__BB4_22;\n"
    "  ld.global.f32   %f63, [%rd7];\n"
    "  ld.global.f32   %f64, [%rd6];\n"
    "  fma.rn.f32   %f167, %f63, %f64, 0f00000000;\n"
    "  or.b32    %r162, %r1, 32;\n"
    "$L__BB4_22:\n"
    "  and.b32    %r91, %r2, -32;\n"
    "  setp.eq.s32   %p19, %r91, 0;\n"
    "  @%p19 bra   $L__BB4_25;\n"
    "  cvt.u64.u32   %rd135, %r162;\n"
    "  add.s64   %rd136, %rd2, %rd135;\n"
    "  shl.b64   %rd137, %rd136, 2;\n"
    "  add.s64   %rd138, %rd137, 128;\n"
    "  add.s64   %rd194, %rd107, %rd138;\n"
    "  add.s64   %rd193, %rd108, %rd138;\n"
    "$L__BB4_24:\n"
    "  .pragma \"nounroll\";\n"
    "  ld.global.f32   %f65, [%rd194+-128];\n"
    "  ld.global.f32   %f66, [%rd193+-128];\n"
    "  fma.rn.f32   %f67, %f66, %f65, %f167;\n"
    "  ld.global.f32   %f68, [%rd194];\n"
    "  ld.global.f32   %f69, [%rd193];\n"
    "  fma.rn.f32   %f167, %f69, %f68, %f67;\n"
    "  add.s64   %rd194, %rd194, 256;\n"
    "  add.s64   %rd193, %rd193, 256;\n"
    "  add.s32   %r162, %r162, 64;\n"
    "  setp.lt.s32   %p20, %r162, %r42;\n"
    "  @%p20 bra   $L__BB4_24;\n"
    "  bra.uni   $L__BB4_25;\n"
    "$L__BB4_3:\n"
    "  and.b32    %r58, %r43, 2;\n"
    "  setp.eq.s32   %p7, %r58, 0;\n"
    "  @%p7 bra   $L__BB4_9;\n"
    "  bra.uni   $L__BB4_4;\n"
    "$L__BB4_9:\n"
    "  and.b32    %r73, %r2, 32;\n"
    "  setp.ne.s32   %p11, %r73, 0;\n"
    "  mov.f32   %f167, 0f00000000;\n"
    "  mov.u32   %r158, %r1;\n"
    "  @%p11 bra   $L__BB4_11;\n"
    "  ld.global.u16   %r75, [%rd3];\n"
    "  shl.b32   %r74, %r75, 16;\n"
    "  mov.b32 %f45, %r74;\n"
    "  ld.global.f32   %f46, [%rd6];\n"
    "  fma.rn.f32   %f167, %f45, %f46, 0f00000000;\n"
    "  or.b32    %r158, %r1, 32;\n"
    "$L__BB4_11:\n"
    "  and.b32    %r76, %r2, -32;\n"
    "  setp.eq.s32   %p12, %r76, 0;\n"
    "  @%p12 bra   $L__BB4_25;\n"
    "  cvt.u64.u32   %rd119, %r158;\n"
    "  add.s64   %rd120, %rd2, %rd119;\n"
    "  shl.b64   %rd121, %rd120, 2;\n"
    "  add.s64   %rd123, %rd107, %rd121;\n"
    "  add.s64   %rd190, %rd123, 128;\n"
    "  shl.b64   %rd124, %rd120, 1;\n"
    "  add.s64   %rd126, %rd108, %rd124;\n"
    "  add.s64   %rd189, %rd126, 64;\n"
    "$L__BB4_13:\n"
    "  .pragma \"nounroll\";\n"
    "  ld.global.u16   %r79, [%rd189+-64];\n"
    "  shl.b32   %r77, %r79, 16;\n"
    "  mov.b32 %f47, %r77;\n"
    "  ld.global.f32   %f49, [%rd190+-128];\n"
    "  fma.rn.f32   %f50, %f47, %f49, %f167;\n"
    "  ld.global.u16   %r80, [%rd189];\n"
    "  shl.b32   %r78, %r80, 16;\n"
    "  mov.b32 %f48, %r78;\n"
    "  ld.global.f32   %f51, [%rd190];\n"
    "  fma.rn.f32   %f167, %f48, %f51, %f50;\n"
    "  add.s64   %rd190, %rd190, 256;\n"
    "  add.s64   %rd189, %rd189, 128;\n"
    "  add.s32   %r158, %r158, 64;\n"
    "  setp.lt.s32   %p13, %r158, %r42;\n"
    "  @%p13 bra   $L__BB4_13;\n"
    "  bra.uni   $L__BB4_25;\n"
    "$L__BB4_15:\n"
    "  and.b32    %r82, %r2, 32;\n"
    "  setp.ne.s32   %p15, %r82, 0;\n"
    "  mov.f32   %f167, 0f00000000;\n"
    "  mov.u32   %r160, %r1;\n"
    "  @%p15 bra   $L__BB4_17;\n"
    "  ld.global.f32   %f55, [%rd7];\n"
    "  ld.global.u16   %r84, [%rd4];\n"
    "  shl.b32   %r83, %r84, 16;\n"
    "  mov.b32 %f54, %r83;\n"
    "  fma.rn.f32   %f167, %f55, %f54, 0f00000000;\n"
    "  or.b32    %r160, %r1, 32;\n"
    "$L__BB4_17:\n"
    "  and.b32    %r85, %r2, -32;\n"
    "  setp.eq.s32   %p16, %r85, 0;\n"
    "  @%p16 bra   $L__BB4_25;\n"
    "  cvt.u64.u32   %rd127, %r160;\n"
    "  add.s64   %rd128, %rd2, %rd127;\n"
    "  shl.b64   %rd129, %rd128, 1;\n"
    "  add.s64   %rd131, %rd107, %rd129;\n"
    "  add.s64   %rd192, %rd131, 64;\n"
    "  shl.b64   %rd132, %rd128, 2;\n"
    "  add.s64   %rd134, %rd108, %rd132;\n"
    "  add.s64   %rd191, %rd134, 128;\n"
    "$L__BB4_19:\n"
    "  .pragma \"nounroll\";\n"
    "  ld.global.f32   %f58, [%rd191+-128];\n"
    "  ld.global.u16   %r88, [%rd192+-64];\n"
    "  shl.b32   %r86, %r88, 16;\n"
    "  mov.b32 %f56, %r86;\n"
    "  fma.rn.f32   %f59, %f58, %f56, %f167;\n"
    "  ld.global.f32   %f60, [%rd191];\n"
    "  ld.global.u16   %r89, [%rd192];\n"
    "  shl.b32   %r87, %r89, 16;\n"
    "  mov.b32 %f57, %r87;\n"
    "  fma.rn.f32   %f167, %f60, %f57, %f59;\n"
    "  add.s64   %rd192, %rd192, 128;\n"
    "  add.s64   %rd191, %rd191, 256;\n"
    "  add.s32   %r160, %r160, 64;\n"
    "  setp.lt.s32   %p17, %r160, %r42;\n"
    "  @%p17 bra   $L__BB4_19;\n"
    "  bra.uni   $L__BB4_25;\n"
    "$L__BB4_4:\n"
    "  and.b32    %r59, %r2, 32;\n"
    "  setp.ne.s32   %p8, %r59, 0;\n"
    "  mov.f32   %f167, 0f00000000;\n"
    "  mov.u32   %r156, %r1;\n"
    "  @%p8 bra   $L__BB4_6;\n"
    "  ld.global.u16   %r62, [%rd3];\n"
    "  shl.b32   %r60, %r62, 16;\n"
    "  mov.b32 %f36, %r60;\n"
    "  ld.global.u16   %r63, [%rd4];\n"
    "  shl.b32   %r61, %r63, 16;\n"
    "  mov.b32 %f37, %r61;\n"
    "  fma.rn.f32   %f167, %f36, %f37, 0f00000000;\n"
    "  or.b32    %r156, %r1, 32;\n"
    "$L__BB4_6:\n"
    "  and.b32    %r64, %r2, -32;\n"
    "  setp.eq.s32   %p9, %r64, 0;\n"
    "  @%p9 bra   $L__BB4_25;\n"
    "  cvt.u64.u32   %rd113, %r156;\n"
    "  add.s64   %rd114, %rd2, %rd113;\n"
    "  shl.b64   %rd115, %rd114, 1;\n"
    "  add.s64   %rd116, %rd115, 64;\n"
    "  add.s64   %rd188, %rd107, %rd116;\n"
    "  add.s64   %rd187, %rd108, %rd116;\n"
    "$L__BB4_8:\n"
    "  .pragma \"nounroll\";\n"
    "  ld.global.u16   %r69, [%rd187+-64];\n"
    "  shl.b32   %r65, %r69, 16;\n"
    "  mov.b32 %f38, %r65;\n"
    "  ld.global.u16   %r70, [%rd188+-64];\n"
    "  shl.b32   %r66, %r70, 16;\n"
    "  mov.b32 %f39, %r66;\n"
    "  fma.rn.f32   %f42, %f38, %f39, %f167;\n"
    "  ld.global.u16   %r71, [%rd187];\n"
    "  shl.b32   %r67, %r71, 16;\n"
    "  mov.b32 %f40, %r67;\n"
    "  ld.global.u16   %r72, [%rd188];\n"
    "  shl.b32   %r68, %r72, 16;\n"
    "  mov.b32 %f41, %r68;\n"
    "  fma.rn.f32   %f167, %f40, %f41, %f42;\n"
    "  add.s64   %rd188, %rd188, 128;\n"
    "  add.s64   %rd187, %rd187, 128;\n"
    "  add.s32   %r156, %r156, 64;\n"
    "  setp.lt.s32   %p10, %r156, %r42;\n"
    "  @%p10 bra   $L__BB4_8;\n"
    "$L__BB4_25:\n"
    "  mov.u32   %r92, 16;\n"
    "  mov.u32   %r101, -1;\n"
    "  shfl.sync.bfly.b32 %f70, %f167, %r92, 31, %r101;\n"
    "  add.f32   %f73, %f167, %f70;\n"
    "  mov.u32   %r94, 8;\n"
    "  shfl.sync.bfly.b32 %f72, %f73, %r94, 31, %r101;\n"
    "  add.f32   %f75, %f73, %f72;\n"
    "  mov.u32   %r96, 4;\n"
    "  shfl.sync.bfly.b32 %f74, %f75, %r96, 31, %r101;\n"
    "  add.f32   %f77, %f75, %f74;\n"
    "  mov.u32   %r98, 2;\n"
    "  shfl.sync.bfly.b32 %f76, %f77, %r98, 31, %r101;\n"
    "  add.f32   %f79, %f77, %f76;\n"
    "  mov.u32   %r100, 1;\n"
    "  shfl.sync.bfly.b32 %f78, %f79, %r100, 31, %r101;\n"
    "  add.f32   %f22, %f79, %f78;\n"
    "  @%p2 bra   $L__BB4_82;\n"
    "  and.b32    %r102, %r43, 1;\n"
    "  setp.eq.b32   %p22, %r102, 1;\n"
    "  mov.pred   %p23, 0;\n"
    "  xor.pred    %p24, %p22, %p23;\n"
    "  not.pred   %p25, %p24;\n"
    "  and.b32    %r19, %r43, 2;\n"
    "  not.b32   %r103, %r1;\n"
    "  add.s32   %r20, %r103, %r42;\n"
    "  and.b32    %r21, %r20, 32;\n"
    "  cvta.to.global.u64   %rd141, %rd102;\n"
    "  add.s64   %rd32, %rd141, %rd111;\n"
    "  add.s64   %rd33, %rd141, %rd112;\n"
    "  @%p25 bra   $L__BB4_53;\n"
    "  bra.uni   $L__BB4_27;\n"
    "$L__BB4_53:\n"
    "  setp.eq.s32   %p40, %r19, 0;\n"
    "  @%p40 bra   $L__BB4_68;\n"
    "  bra.uni   $L__BB4_54;\n"
    "$L__BB4_68:\n"
    "  setp.ne.s32   %p47, %r21, 0;\n"
    "  @%p47 bra   $L__BB4_73;\n"
    "  and.b32    %r151, %r43, 4;\n"
    "  setp.eq.s32   %p48, %r151, 0;\n"
    "  ld.global.f32   %f140, [%rd6];\n"
    "  sub.f32   %f141, %f140, %f22;\n"
    "  ld.global.f32   %f142, [%rd7];\n"
    "  mul.f32   %f143, %f142, %f141;\n"
    "  mul.f32   %f29, %f143, %f32;\n"
    "  @%p48 bra   $L__BB4_71;\n"
    "  bra.uni   $L__BB4_70;\n"
    "$L__BB4_71:\n"
    "  st.global.f32   [%rd33], %f29;\n"
    "  bra.uni   $L__BB4_72;\n"
    "$L__BB4_27:\n"
    "  setp.eq.s32   %p26, %r19, 0;\n"
    "  @%p26 bra   $L__BB4_39;\n"
    "  bra.uni   $L__BB4_28;\n"
    "$L__BB4_39:\n"
    "  setp.ne.s32   %p34, %r21, 0;\n"
    "  @%p34 bra   $L__BB4_44;\n"
    "  and.b32    %r132, %r43, 4;\n"
    "  setp.eq.s32   %p35, %r132, 0;\n"
    "  ld.global.u16   %r133, [%rd3];\n"
    "  shl.b32   %r131, %r133, 16;\n"
    "  mov.b32 %f110, %r131;\n"
    "  ld.global.f32   %f111, [%rd6];\n"
    "  sub.f32   %f112, %f111, %f22;\n"
    "  mul.f32   %f113, %f110, %f112;\n"
    "  mul.f32   %f23, %f113, %f32;\n"
    "  @%p35 bra   $L__BB4_42;\n"
    "  bra.uni   $L__BB4_41;\n"
    "$L__BB4_42:\n"
    "  st.global.f32   [%rd33], %f23;\n"
    "  bra.uni   $L__BB4_43;\n"
    "$L__BB4_54:\n"
    "  setp.ne.s32   %p41, %r21, 0;\n"
    "  @%p41 bra   $L__BB4_59;\n"
    "  and.b32    %r142, %r43, 4;\n"
    "  setp.eq.s32   %p42, %r142, 0;\n"
    "  ld.global.f32   %f126, [%rd7];\n"
    "  ld.global.u16   %r143, [%rd4];\n"
    "  shl.b32   %r141, %r143, 16;\n"
    "  mov.b32 %f125, %r141;\n"
    "  sub.f32   %f127, %f125, %f22;\n"
    "  mul.f32   %f128, %f126, %f127;\n"
    "  mul.f32   %f26, %f128, %f32;\n"
    "  @%p42 bra   $L__BB4_57;\n"
    "  bra.uni   $L__BB4_56;\n"
    "$L__BB4_57:\n"
    "  st.global.f32   [%rd33], %f26;\n"
    "  bra.uni   $L__BB4_58;\n"
    "$L__BB4_28:\n"
    "  and.b32    %r104, %r43, 4;\n"
    "  setp.eq.s32   %p27, %r104, 0;\n"
    "  @%p27 bra   $L__BB4_34;\n"
    "  bra.uni   $L__BB4_29;\n"
    "$L__BB4_34:\n"
    "  setp.ne.s32   %p31, %r21, 0;\n"
    "  @%p31 bra   $L__BB4_36;\n"
    "  ld.global.u16   %r120, [%rd3];\n"
    "  shl.b32   %r118, %r120, 16;\n"
    "  mov.b32 %f95, %r118;\n"
    "  ld.global.u16   %r121, [%rd4];\n"
    "  shl.b32   %r119, %r121, 16;\n"
    "  mov.b32 %f96, %r119;\n"
    "  sub.f32   %f97, %f96, %f22;\n"
    "  mul.f32   %f98, %f95, %f97;\n"
    "  mul.f32   %f99, %f98, %f32;\n"
    "  st.global.f32   [%rd33], %f99;\n"
    "  or.b32    %r1, %r1, 32;\n"
    "$L__BB4_36:\n"
    "  and.b32    %r122, %r20, -32;\n"
    "  setp.eq.s32   %p32, %r122, 0;\n"
    "  @%p32 bra   $L__BB4_82;\n"
    "  cvt.u64.u32   %rd151, %r1;\n"
    "  add.s64   %rd152, %rd2, %rd151;\n"
    "  shl.b64   %rd153, %rd152, 2;\n"
    "  add.s64   %rd155, %rd141, %rd153;\n"
    "  add.s64   %rd200, %rd155, 128;\n"
    "  shl.b64   %rd156, %rd152, 1;\n"
    "  add.s64   %rd157, %rd156, 64;\n"
    "  add.s64   %rd199, %rd107, %rd157;\n"
    "  add.s64   %rd198, %rd108, %rd157;\n"
    "$L__BB4_38:\n"
    "  .pragma \"nounroll\";\n"
    "  ld.global.u16   %r127, [%rd198+-64];\n"
    "  shl.b32   %r123, %r127, 16;\n"
    "  mov.b32 %f100, %r123;\n"
    "  ld.global.u16   %r128, [%rd199+-64];\n"
    "  shl.b32   %r124, %r128, 16;\n"
    "  mov.b32 %f101, %r124;\n"
    "  sub.f32   %f104, %f101, %f22;\n"
    "  mul.f32   %f105, %f100, %f104;\n"
    "  mul.f32   %f106, %f105, %f32;\n"
    "  st.global.f32   [%rd200+-128], %f106;\n"
    "  ld.global.u16   %r129, [%rd198];\n"
    "  shl.b32   %r125, %r129, 16;\n"
    "  mov.b32 %f102, %r125;\n"
    "  ld.global.u16   %r130, [%rd199];\n"
    "  shl.b32   %r126, %r130, 16;\n"
    "  mov.b32 %f103, %r126;\n"
    "  sub.f32   %f107, %f103, %f22;\n"
    "  mul.f32   %f108, %f102, %f107;\n"
    "  mul.f32   %f109, %f108, %f32;\n"
    "  st.global.f32   [%rd200], %f109;\n"
    "  add.s64   %rd200, %rd200, 256;\n"
    "  add.s64   %rd199, %rd199, 128;\n"
    "  add.s64   %rd198, %rd198, 128;\n"
    "  add.s32   %r1, %r1, 64;\n"
    "  setp.lt.s32   %p33, %r1, %r42;\n"
    "  @%p33 bra   $L__BB4_38;\n"
    "  bra.uni   $L__BB4_82;\n"
    "$L__BB4_29:\n"
    "  setp.ne.s32   %p28, %r21, 0;\n"
    "  @%p28 bra   $L__BB4_31;\n"
    "  ld.global.u16   %r107, [%rd3];\n"
    "  shl.b32   %r105, %r107, 16;\n"
    "  mov.b32 %f80, %r105;\n"
    "  ld.global.u16   %r108, [%rd4];\n"
    "  shl.b32   %r106, %r108, 16;\n"
    "  mov.b32 %f81, %r106;\n"
    "  sub.f32   %f83, %f81, %f22;\n"
    "  mul.f32   %f84, %f80, %f83;\n"
    "  mul.f32   %f82, %f84, %f32;\n"
    "  cvt.rn.bf16.f32 %rs1, %f82;\n"
    "  st.global.u16   [%rd32], %rs1;\n"
    "  or.b32    %r1, %r1, 32;\n"
    "$L__BB4_31:\n"
    "  and.b32    %r109, %r20, -32;\n"
    "  setp.eq.s32   %p29, %r109, 0;\n"
    "  @%p29 bra   $L__BB4_82;\n"
    "  cvt.u64.u32   %rd144, %r1;\n"
    "  add.s64   %rd145, %rd2, %rd144;\n"
    "  shl.b64   %rd146, %rd145, 1;\n"
    "  add.s64   %rd147, %rd146, 64;\n"
    "  add.s64   %rd197, %rd141, %rd147;\n"
    "  add.s64   %rd196, %rd107, %rd147;\n"
    "  add.s64   %rd195, %rd108, %rd147;\n"
    "$L__BB4_33:\n"
    "  .pragma \"nounroll\";\n"
    "  ld.global.u16   %r114, [%rd195+-64];\n"
    "  shl.b32   %r110, %r114, 16;\n"
    "  mov.b32 %f85, %r110;\n"
    "  ld.global.u16   %r115, [%rd196+-64];\n"
    "  shl.b32   %r111, %r115, 16;\n"
    "  mov.b32 %f86, %r111;\n"
    "  sub.f32   %f91, %f86, %f22;\n"
    "  mul.f32   %f92, %f85, %f91;\n"
    "  mul.f32   %f87, %f92, %f32;\n"
    "  cvt.rn.bf16.f32 %rs2, %f87;\n"
    "  st.global.u16   [%rd197+-64], %rs2;\n"
    "  ld.global.u16   %r116, [%rd195];\n"
    "  shl.b32   %r112, %r116, 16;\n"
    "  mov.b32 %f88, %r112;\n"
    "  ld.global.u16   %r117, [%rd196];\n"
    "  shl.b32   %r113, %r117, 16;\n"
    "  mov.b32 %f89, %r113;\n"
    "  sub.f32   %f93, %f89, %f22;\n"
    "  mul.f32   %f94, %f88, %f93;\n"
    "  mul.f32   %f90, %f94, %f32;\n"
    "  cvt.rn.bf16.f32 %rs3, %f90;\n"
    "  st.global.u16   [%rd197], %rs3;\n"
    "  add.s64   %rd197, %rd197, 128;\n"
    "  add.s64   %rd196, %rd196, 128;\n"
    "  add.s64   %rd195, %rd195, 128;\n"
    "  add.s32   %r1, %r1, 64;\n"
    "  setp.lt.s32   %p30, %r1, %r42;\n"
    "  @%p30 bra   $L__BB4_33;\n"
    "  bra.uni   $L__BB4_82;\n"
    "$L__BB4_70:\n"
    "  cvt.rn.bf16.f32 %rs10, %f29;\n"
    "  st.global.u16   [%rd32], %rs10;\n"
    "$L__BB4_72:\n"
    "  or.b32    %r1, %r1, 32;\n"
    "$L__BB4_73:\n"
    "  and.b32    %r152, %r20, -32;\n"
    "  setp.eq.s32   %p49, %r152, 0;\n"
    "  @%p49 bra   $L__BB4_82;\n"
    "  cvt.u64.u32   %rd178, %r1;\n"
    "  add.s64   %rd179, %rd2, %rd178;\n"
    "  shl.b64   %rd180, %rd179, 2;\n"
    "  add.s64   %rd181, %rd180, 128;\n"
    "  add.s64   %rd212, %rd141, %rd181;\n"
    "  shl.b64   %rd183, %rd179, 1;\n"
    "  add.s64   %rd184, %rd141, %rd183;\n"
    "  add.s64   %rd211, %rd184, 64;\n"
    "  add.s64   %rd210, %rd107, %rd181;\n"
    "  add.s64   %rd209, %rd108, %rd181;\n"
    "  and.b32    %r153, %r43, 4;\n"
    "$L__BB4_75:\n"
    "  .pragma \"nounroll\";\n"
    "  setp.eq.s32   %p50, %r153, 0;\n"
    "  add.s64   %rd92, %rd209, -128;\n"
    "  add.s64   %rd93, %rd210, -128;\n"
    "  ld.global.f32   %f145, [%rd210+-128];\n"
    "  sub.f32   %f146, %f145, %f22;\n"
    "  ld.global.f32   %f147, [%rd209+-128];\n"
    "  mul.f32   %f148, %f147, %f146;\n"
    "  mul.f32   %f30, %f148, %f32;\n"
    "  add.s64   %rd94, %rd211, -64;\n"
    "  add.s64   %rd95, %rd212, -128;\n"
    "  @%p50 bra   $L__BB4_77;\n"
    "  bra.uni   $L__BB4_76;\n"
    "$L__BB4_77:\n"
    "  st.global.f32   [%rd95], %f30;\n"
    "  bra.uni   $L__BB4_78;\n"
    "$L__BB4_76:\n"
    "  cvt.rn.bf16.f32 %rs11, %f30;\n"
    "  st.global.u16   [%rd94], %rs11;\n"
    "$L__BB4_78:\n"
    "  ld.global.f32   %f150, [%rd93+128];\n"
    "  sub.f32   %f151, %f150, %f22;\n"
    "  ld.global.f32   %f152, [%rd92+128];\n"
    "  mul.f32   %f153, %f152, %f151;\n"
    "  mul.f32   %f31, %f153, %f32;\n"
    "  @%p50 bra   $L__BB4_80;\n"
    "  bra.uni   $L__BB4_79;\n"
    "$L__BB4_80:\n"
    "  st.global.f32   [%rd95+128], %f31;\n"
    "  bra.uni   $L__BB4_81;\n"
    "$L__BB4_79:\n"
    "  cvt.rn.bf16.f32 %rs12, %f31;\n"
    "  st.global.u16   [%rd94+64], %rs12;\n"
    "$L__BB4_81:\n"
    "  add.s32   %r1, %r1, 64;\n"
    "  add.s64   %rd212, %rd212, 256;\n"
    "  add.s64   %rd211, %rd211, 128;\n"
    "  add.s64   %rd210, %rd210, 256;\n"
    "  add.s64   %rd209, %rd209, 256;\n"
    "  setp.lt.s32   %p52, %r1, %r42;\n"
    "  @%p52 bra   $L__BB4_75;\n"
    "  bra.uni   $L__BB4_82;\n"
    "$L__BB4_41:\n"
    "  cvt.rn.bf16.f32 %rs4, %f23;\n"
    "  st.global.u16   [%rd32], %rs4;\n"
    "$L__BB4_43:\n"
    "  or.b32    %r1, %r1, 32;\n"
    "$L__BB4_44:\n"
    "  and.b32    %r134, %r20, -32;\n"
    "  setp.eq.s32   %p36, %r134, 0;\n"
    "  @%p36 bra   $L__BB4_82;\n"
    "  cvt.u64.u32   %rd160, %r1;\n"
    "  add.s64   %rd161, %rd2, %rd160;\n"
    "  shl.b64   %rd162, %rd161, 2;\n"
    "  add.s64   %rd163, %rd162, 128;\n"
    "  add.s64   %rd204, %rd141, %rd163;\n"
    "  shl.b64   %rd165, %rd161, 1;\n"
    "  add.s64   %rd166, %rd165, 64;\n"
    "  add.s64   %rd203, %rd141, %rd166;\n"
    "  add.s64   %rd202, %rd107, %rd163;\n"
    "  add.s64   %rd201, %rd108, %rd166;\n"
    "  and.b32    %r136, %r43, 4;\n"
    "$L__BB4_46:\n"
    "  .pragma \"nounroll\";\n"
    "  setp.eq.s32   %p37, %r136, 0;\n"
    "  add.s64   %rd60, %rd201, -64;\n"
    "  ld.global.u16   %r137, [%rd201+-64];\n"
    "  shl.b32   %r135, %r137, 16;\n"
    "  mov.b32 %f115, %r135;\n"
    "  add.s64   %rd61, %rd202, -128;\n"
    "  ld.global.f32   %f116, [%rd202+-128];\n"
    "  sub.f32   %f117, %f116, %f22;\n"
    "  mul.f32   %f118, %f115, %f117;\n"
    "  mul.f32   %f24, %f118, %f32;\n"
    "  add.s64   %rd62, %rd203, -64;\n"
    "  add.s64   %rd63, %rd204, -128;\n"
    "  @%p37 bra   $L__BB4_48;\n"
    "  bra.uni   $L__BB4_47;\n"
    "$L__BB4_48:\n"
    "  st.global.f32   [%rd63], %f24;\n"
    "  bra.uni   $L__BB4_49;\n"
    "$L__BB4_47:\n"
    "  cvt.rn.bf16.f32 %rs5, %f24;\n"
    "  st.global.u16   [%rd62], %rs5;\n"
    "$L__BB4_49:\n"
    "  ld.global.u16   %r140, [%rd60+64];\n"
    "  shl.b32   %r138, %r140, 16;\n"
    "  mov.b32 %f120, %r138;\n"
    "  ld.global.f32   %f121, [%rd61+128];\n"
    "  sub.f32   %f122, %f121, %f22;\n"
    "  mul.f32   %f123, %f120, %f122;\n"
    "  mul.f32   %f25, %f123, %f32;\n"
    "  @%p37 bra   $L__BB4_51;\n"
    "  bra.uni   $L__BB4_50;\n"
    "$L__BB4_51:\n"
    "  st.global.f32   [%rd63+128], %f25;\n"
    "  bra.uni   $L__BB4_52;\n"
    "$L__BB4_50:\n"
    "  cvt.rn.bf16.f32 %rs6, %f25;\n"
    "  st.global.u16   [%rd62+64], %rs6;\n"
    "$L__BB4_52:\n"
    "  add.s32   %r1, %r1, 64;\n"
    "  add.s64   %rd204, %rd204, 256;\n"
    "  add.s64   %rd203, %rd203, 128;\n"
    "  add.s64   %rd202, %rd202, 256;\n"
    "  add.s64   %rd201, %rd201, 128;\n"
    "  setp.lt.s32   %p39, %r1, %r42;\n"
    "  @%p39 bra   $L__BB4_46;\n"
    "  bra.uni   $L__BB4_82;\n"
    "$L__BB4_56:\n"
    "  cvt.rn.bf16.f32 %rs7, %f26;\n"
    "  st.global.u16   [%rd32], %rs7;\n"
    "$L__BB4_58:\n"
    "  or.b32    %r1, %r1, 32;\n"
    "$L__BB4_59:\n"
    "  and.b32    %r144, %r20, -32;\n"
    "  setp.eq.s32   %p43, %r144, 0;\n"
    "  @%p43 bra   $L__BB4_82;\n"
    "  cvt.u64.u32   %rd169, %r1;\n"
    "  add.s64   %rd170, %rd2, %rd169;\n"
    "  shl.b64   %rd171, %rd170, 2;\n"
    "  add.s64   %rd172, %rd171, 128;\n"
    "  add.s64   %rd208, %rd141, %rd172;\n"
    "  shl.b64   %rd174, %rd170, 1;\n"
    "  add.s64   %rd175, %rd174, 64;\n"
    "  add.s64   %rd207, %rd141, %rd175;\n"
    "  add.s64   %rd206, %rd107, %rd175;\n"
    "  add.s64   %rd205, %rd108, %rd172;\n"
    "  and.b32    %r146, %r43, 4;\n"
    "$L__BB4_61:\n"
    "  .pragma \"nounroll\";\n"
    "  setp.eq.s32   %p44, %r146, 0;\n"
    "  add.s64   %rd76, %rd205, -128;\n"
    "  ld.global.f32   %f131, [%rd205+-128];\n"
    "  add.s64   %rd77, %rd206, -64;\n"
    "  ld.global.u16   %r147, [%rd206+-64];\n"
    "  shl.b32   %r145, %r147, 16;\n"
    "  mov.b32 %f130, %r145;\n"
    "  sub.f32   %f132, %f130, %f22;\n"
    "  mul.f32   %f133, %f131, %f132;\n"
    "  mul.f32   %f27, %f133, %f32;\n"
    "  add.s64   %rd78, %rd207, -64;\n"
    "  add.s64   %rd79, %rd208, -128;\n"
    "  @%p44 bra   $L__BB4_63;\n"
    "  bra.uni   $L__BB4_62;\n"
    "$L__BB4_63:\n"
    "  st.global.f32   [%rd79], %f27;\n"
    "  bra.uni   $L__BB4_64;\n"
    "$L__BB4_62:\n"
    "  cvt.rn.bf16.f32 %rs8, %f27;\n"
    "  st.global.u16   [%rd78], %rs8;\n"
    "$L__BB4_64:\n"
    "  ld.global.f32   %f136, [%rd76+128];\n"
    "  ld.global.u16   %r150, [%rd77+64];\n"
    "  shl.b32   %r148, %r150, 16;\n"
    "  mov.b32 %f135, %r148;\n"
    "  sub.f32   %f137, %f135, %f22;\n"
    "  mul.f32   %f138, %f136, %f137;\n"
    "  mul.f32   %f28, %f138, %f32;\n"
    "  @%p44 bra   $L__BB4_66;\n"
    "  bra.uni   $L__BB4_65;\n"
    "$L__BB4_66:\n"
    "  st.global.f32   [%rd79+128], %f28;\n"
    "  bra.uni   $L__BB4_67;\n"
    "$L__BB4_65:\n"
    "  cvt.rn.bf16.f32 %rs9, %f28;\n"
    "  st.global.u16   [%rd78+64], %rs9;\n"
    "$L__BB4_67:\n"
    "  add.s32   %r1, %r1, 64;\n"
    "  add.s64   %rd208, %rd208, 256;\n"
    "  add.s64   %rd207, %rd207, 128;\n"
    "  add.s64   %rd206, %rd206, 128;\n"
    "  add.s64   %rd205, %rd205, 256;\n"
    "  setp.lt.s32   %p46, %r1, %r42;\n"
    "  @%p46 bra   $L__BB4_61;\n"
    "$L__BB4_82:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry alien_xf_xent_fwd_bwd(\n"
    "  .param .u64 alien_xf_xent_fwd_bwd_param_0,\n"
    "  .param .u64 alien_xf_xent_fwd_bwd_param_1,\n"
    "  .param .u64 alien_xf_xent_fwd_bwd_param_2,\n"
    "  .param .u64 alien_xf_xent_fwd_bwd_param_3,\n"
    "  .param .u32 alien_xf_xent_fwd_bwd_param_4,\n"
    "  .param .u32 alien_xf_xent_fwd_bwd_param_5,\n"
    "  .param .u64 alien_xf_xent_fwd_bwd_param_6,\n"
    "  .param .f32 alien_xf_xent_fwd_bwd_param_7,\n"
    "  .param .u32 alien_xf_xent_fwd_bwd_param_8\n"
    ")\n"
    "{\n"
    "  .reg .pred   %p<121>;\n"
    "  .reg .b16   %rs<4>;\n"
    "  .reg .f32   %f<743>;\n"
    "  .reg .b32   %r<222>;\n"
    "  .reg .b64   %rd<93>;\n"
    "  .shared .align 4 .b8 _ZZ21alien_xf_xent_fwd_bwdE2sh[128];\n"
    "  .shared .align 4 .b8 _ZZ21alien_xf_xent_fwd_bwdE3shm[128];\n"
    "  .shared .align 4 .b8 _ZZ21alien_xf_xent_fwd_bwdE3shs[128];\n"
    "  ld.param.u64   %rd28, [alien_xf_xent_fwd_bwd_param_0];\n"
    "  ld.param.u64   %rd29, [alien_xf_xent_fwd_bwd_param_1];\n"
    "  ld.param.u64   %rd30, [alien_xf_xent_fwd_bwd_param_2];\n"
    "  ld.param.u64   %rd26, [alien_xf_xent_fwd_bwd_param_3];\n"
    "  ld.param.u32   %r45, [alien_xf_xent_fwd_bwd_param_4];\n"
    "  ld.param.u32   %r46, [alien_xf_xent_fwd_bwd_param_5];\n"
    "  ld.param.u64   %rd27, [alien_xf_xent_fwd_bwd_param_6];\n"
    "  ld.param.f32   %f119, [alien_xf_xent_fwd_bwd_param_7];\n"
    "  ld.param.u32   %r47, [alien_xf_xent_fwd_bwd_param_8];\n"
    "  cvta.to.global.u64   %rd1, %rd26;\n"
    "  cvta.to.global.u64   %rd2, %rd28;\n"
    "  cvta.to.global.u64   %rd3, %rd29;\n"
    "  cvta.to.global.u64   %rd4, %rd30;\n"
    "  and.b32    %r1, %r47, 1;\n"
    "  shr.u32   %r48, %r47, 1;\n"
    "  and.b32    %r2, %r48, 1;\n"
    "  and.b32    %r3, %r47, 4;\n"
    "  mov.u32   %r4, %tid.x;\n"
    "  setp.lt.s32   %p14, %r4, %r45;\n"
    "  @%p14 bra   $L__BB4_2;\n"
    "  bra.uni   $L__BB4_1;\n"
    "$L__BB4_2:\n"
    "  setp.eq.s32   %p15, %r2, 0;\n"
    "  mov.u32   %r5, %ntid.x;\n"
    "  @%p15 bra   $L__BB4_8;\n"
    "  bra.uni   $L__BB4_3;\n"
    "$L__BB4_8:\n"
    "  mul.wide.s32   %rd9, %r5, 4;\n"
    "  mov.f32   %f706, 0f00000000;\n"
    "  mov.u32   %r214, %r4;\n"
    "$L__BB4_9:\n"
    "  .pragma \"nounroll\";\n"
    "  mul.wide.s32   %rd37, %r214, 4;\n"
    "  add.s64   %rd10, %rd3, %rd37;\n"
    "  ld.global.s32   %rd38, [%rd10];\n"
    "  setp.eq.s64   %p24, %rd38, %rd27;\n"
    "  selp.f32   %f127, 0f00000000, 0f3F800000, %p24;\n"
    "  add.f32   %f706, %f706, %f127;\n"
    "  add.s32   %r12, %r214, %r5;\n"
    "  setp.ge.s32   %p25, %r12, %r45;\n"
    "  @%p25 bra   $L__BB4_13;\n"
    "  add.s64   %rd11, %rd10, %rd9;\n"
    "  ld.global.s32   %rd39, [%rd11];\n"
    "  setp.eq.s64   %p26, %rd39, %rd27;\n"
    "  selp.f32   %f128, 0f00000000, 0f3F800000, %p26;\n"
    "  add.f32   %f706, %f706, %f128;\n"
    "  add.s32   %r13, %r12, %r5;\n"
    "  setp.ge.s32   %p27, %r13, %r45;\n"
    "  @%p27 bra   $L__BB4_13;\n"
    "  add.s64   %rd12, %rd11, %rd9;\n"
    "  ld.global.s32   %rd40, [%rd12];\n"
    "  setp.eq.s64   %p28, %rd40, %rd27;\n"
    "  selp.f32   %f129, 0f00000000, 0f3F800000, %p28;\n"
    "  add.f32   %f706, %f706, %f129;\n"
    "  add.s32   %r14, %r13, %r5;\n"
    "  setp.ge.s32   %p29, %r14, %r45;\n"
    "  @%p29 bra   $L__BB4_13;\n"
    "  add.s64   %rd41, %rd12, %rd9;\n"
    "  ld.global.s32   %rd42, [%rd41];\n"
    "  setp.eq.s64   %p30, %rd42, %rd27;\n"
    "  selp.f32   %f130, 0f00000000, 0f3F800000, %p30;\n"
    "  add.f32   %f706, %f706, %f130;\n"
    "  add.s32   %r214, %r14, %r5;\n"
    "  setp.lt.s32   %p31, %r214, %r45;\n"
    "  @%p31 bra   $L__BB4_9;\n"
    "  bra.uni   $L__BB4_13;\n"
    "$L__BB4_1:\n"
    "  mov.f32   %f706, 0f00000000;\n"
    "$L__BB4_13:\n"
    "  mov.b32   %r49, %f706;\n"
    "  mov.u32   %r50, 31;\n"
    "  mov.u32   %r51, 16;\n"
    "  mov.u32   %r52, -1;\n"
    "  shfl.sync.bfly.b32   %r53|%p32, %r49, %r51, %r50, %r52;\n"
    "  mov.b32   %f131, %r53;\n"
    "  add.f32   %f132, %f706, %f131;\n"
    "  mov.b32   %r54, %f132;\n"
    "  mov.u32   %r55, 8;\n"
    "  shfl.sync.bfly.b32   %r56|%p33, %r54, %r55, %r50, %r52;\n"
    "  mov.b32   %f133, %r56;\n"
    "  add.f32   %f134, %f132, %f133;\n"
    "  mov.b32   %r57, %f134;\n"
    "  mov.u32   %r58, 4;\n"
    "  shfl.sync.bfly.b32   %r59|%p34, %r57, %r58, %r50, %r52;\n"
    "  mov.b32   %f135, %r59;\n"
    "  add.f32   %f136, %f134, %f135;\n"
    "  mov.b32   %r60, %f136;\n"
    "  mov.u32   %r61, 2;\n"
    "  shfl.sync.bfly.b32   %r62|%p35, %r60, %r61, %r50, %r52;\n"
    "  mov.b32   %f137, %r62;\n"
    "  add.f32   %f138, %f136, %f137;\n"
    "  mov.b32   %r63, %f138;\n"
    "  mov.u32   %r64, 1;\n"
    "  shfl.sync.bfly.b32   %r65|%p36, %r63, %r64, %r50, %r52;\n"
    "  mov.b32   %f139, %r65;\n"
    "  add.f32   %f12, %f138, %f139;\n"
    "  mov.u32   %r16, %ntid.x;\n"
    "  add.s32   %r66, %r16, 31;\n"
    "  shr.u32   %r17, %r66, 5;\n"
    "  bar.sync   0;\n"
    "  and.b32    %r18, %r4, 31;\n"
    "  setp.ne.s32   %p37, %r18, 0;\n"
    "  @%p37 bra   $L__BB4_15;\n"
    "  shr.u32   %r67, %r4, 5;\n"
    "  mul.wide.u32   %rd43, %r67, 4;\n"
    "  mov.u64   %rd44, _ZZ21alien_xf_xent_fwd_bwdE2sh;\n"
    "  add.s64   %rd45, %rd44, %rd43;\n"
    "  st.shared.f32   [%rd45], %f12;\n"
    "$L__BB4_15:\n"
    "  bar.sync   0;\n"
    "  setp.ge.u32   %p38, %r18, %r17;\n"
    "  mov.f32   %f708, 0f00000000;\n"
    "  mov.f32   %f707, %f708;\n"
    "  @%p38 bra   $L__BB4_17;\n"
    "  mul.wide.u32   %rd46, %r18, 4;\n"
    "  mov.u64   %rd47, _ZZ21alien_xf_xent_fwd_bwdE2sh;\n"
    "  add.s64   %rd48, %rd47, %rd46;\n"
    "  ld.shared.f32   %f707, [%rd48];\n"
    "$L__BB4_17:\n"
    "  mov.b32   %r68, %f707;\n"
    "  mov.u32   %r69, 31;\n"
    "  mov.u32   %r70, 16;\n"
    "  mov.u32   %r71, -1;\n"
    "  shfl.sync.bfly.b32   %r72|%p39, %r68, %r70, %r69, %r71;\n"
    "  mov.b32   %f142, %r72;\n"
    "  add.f32   %f143, %f707, %f142;\n"
    "  mov.b32   %r73, %f143;\n"
    "  mov.u32   %r74, 8;\n"
    "  shfl.sync.bfly.b32   %r75|%p40, %r73, %r74, %r69, %r71;\n"
    "  mov.b32   %f144, %r75;\n"
    "  add.f32   %f145, %f143, %f144;\n"
    "  mov.b32   %r76, %f145;\n"
    "  mov.u32   %r77, 4;\n"
    "  shfl.sync.bfly.b32   %r78|%p41, %r76, %r77, %r69, %r71;\n"
    "  mov.b32   %f146, %r78;\n"
    "  add.f32   %f147, %f145, %f146;\n"
    "  mov.b32   %r79, %f147;\n"
    "  mov.u32   %r80, 2;\n"
    "  shfl.sync.bfly.b32   %r81|%p42, %r79, %r80, %r69, %r71;\n"
    "  mov.b32   %f148, %r81;\n"
    "  add.f32   %f149, %f147, %f148;\n"
    "  mov.b32   %r82, %f149;\n"
    "  mov.u32   %r83, 1;\n"
    "  shfl.sync.bfly.b32   %r84|%p43, %r82, %r83, %r69, %r71;\n"
    "  mov.b32   %f150, %r84;\n"
    "  add.f32   %f15, %f149, %f150;\n"
    "  setp.leu.f32   %p44, %f15, 0f00000000;\n"
    "  @%p44 bra   $L__BB4_19;\n"
    "  rcp.rn.f32   %f708, %f15;\n"
    "$L__BB4_19:\n"
    "  mov.u32   %r215, %ctaid.x;\n"
    "  or.b32    %r85, %r215, %r4;\n"
    "  setp.ne.s32   %p45, %r85, 0;\n"
    "  setp.neu.f32   %p46, %f15, 0f00000000;\n"
    "  or.pred    %p47, %p45, %p46;\n"
    "  @%p47 bra   $L__BB4_21;\n"
    "  mov.u32   %r86, 2147483647;\n"
    "  st.global.u32   [%rd4], %r86;\n"
    "$L__BB4_21:\n"
    "  setp.ge.s32   %p48, %r215, %r45;\n"
    "  @%p48 bra   $L__BB4_115;\n"
    "  shr.u32   %r87, %r4, 5;\n"
    "  cvt.s64.s32   %rd13, %r46;\n"
    "  mul.wide.u32   %rd49, %r87, 4;\n"
    "  mov.u64   %rd50, _ZZ21alien_xf_xent_fwd_bwdE3shm;\n"
    "  add.s64   %rd14, %rd50, %rd49;\n"
    "  mov.u64   %rd51, _ZZ21alien_xf_xent_fwd_bwdE3shs;\n"
    "  add.s64   %rd15, %rd51, %rd49;\n"
    "  mul.wide.u32   %rd52, %r18, 4;\n"
    "  add.s64   %rd16, %rd50, %rd52;\n"
    "  add.s64   %rd17, %rd51, %rd52;\n"
    "  mul.f32   %f18, %f708, %f119;\n"
    "  setp.ge.s32   %p49, %r4, %r46;\n"
    "  setp.eq.s64   %p50, %rd26, 0;\n"
    "  or.pred    %p1, %p50, %p49;\n"
    "  bra.uni   $L__BB4_23;\n"
    "$L__BB4_97:\n"
    "  or.pred    %p108, %p53, %p120;\n"
    "  selp.f32   %f116, 0f7FFFFFFF, 0f00000000, %p120;\n"
    "  @%p108 bra   $L__BB4_109;\n"
    "  bra.uni   $L__BB4_98;\n"
    "$L__BB4_109:\n"
    "  setp.eq.s32   %p116, %r3, 0;\n"
    "  @%p116 bra   $L__BB4_112;\n"
    "  bra.uni   $L__BB4_110;\n"
    "$L__BB4_112:\n"
    "  mov.u32   %r221, %r4;\n"
    "$L__BB4_113:\n"
    "  .pragma \"nounroll\";\n"
    "  cvt.s64.s32   %rd87, %r221;\n"
    "  add.s64   %rd88, %rd22, %rd87;\n"
    "  shl.b64   %rd89, %rd88, 2;\n"
    "  add.s64   %rd90, %rd1, %rd89;\n"
    "  st.global.f32   [%rd90], %f116;\n"
    "  add.s32   %r221, %r221, %r16;\n"
    "  setp.lt.s32   %p118, %r221, %r46;\n"
    "  @%p118 bra   $L__BB4_113;\n"
    "  bra.uni   $L__BB4_114;\n"
    "$L__BB4_98:\n"
    "  setp.eq.s32   %p109, %r1, 0;\n"
    "  @%p109 bra   $L__BB4_104;\n"
    "  bra.uni   $L__BB4_99;\n"
    "$L__BB4_104:\n"
    "  mov.u32   %r219, %r4;\n"
    "$L__BB4_105:\n"
    "  .pragma \"nounroll\";\n"
    "  cvt.s64.s32   %rd76, %r219;\n"
    "  add.s64   %rd25, %rd22, %rd76;\n"
    "  shl.b64   %rd77, %rd25, 2;\n"
    "  add.s64   %rd78, %rd2, %rd77;\n"
    "  ld.global.f32   %f681, [%rd78];\n"
    "  sub.f32   %f682, %f681, %f585;\n"
    "  mov.f32   %f683, 0f3F000000;\n"
    "  mov.f32   %f684, 0f3BBB989D;\n"
    "  fma.rn.f32   %f685, %f682, %f684, %f683;\n"
    "  cvt.sat.f32.f32   %f686, %f685;\n"
    "  mov.f32   %f687, 0f4B400001;\n"
    "  mov.f32   %f688, 0f437C0000;\n"
    "  fma.rm.f32   %f689, %f686, %f688, %f687;\n"
    "  add.f32   %f690, %f689, 0fCB40007F;\n"
    "  neg.f32   %f691, %f690;\n"
    "  mov.f32   %f692, 0f3FB8AA3B;\n"
    "  fma.rn.f32   %f693, %f682, %f692, %f691;\n"
    "  mov.f32   %f694, 0f32A57060;\n"
    "  fma.rn.f32   %f695, %f682, %f694, %f693;\n"
    "  mov.b32   %r208, %f689;\n"
    "  shl.b32   %r209, %r208, 23;\n"
    "  mov.b32   %f696, %r209;\n"
    "  ex2.approx.ftz.f32   %f697, %f695;\n"
    "  mul.f32   %f698, %f697, %f696;\n"
    "  div.rn.f32   %f699, %f698, %f108;\n"
    "  setp.eq.s64   %p113, %rd92, %rd76;\n"
    "  selp.f32   %f700, 0f3F800000, 0f00000000, %p113;\n"
    "  sub.f32   %f701, %f699, %f700;\n"
    "  mul.f32   %f118, %f18, %f701;\n"
    "  setp.eq.s32   %p114, %r3, 0;\n"
    "  @%p114 bra   $L__BB4_107;\n"
    "  bra.uni   $L__BB4_106;\n"
    "$L__BB4_107:\n"
    "  add.s64   %rd82, %rd1, %rd77;\n"
    "  st.global.f32   [%rd82], %f118;\n"
    "  bra.uni   $L__BB4_108;\n"
    "$L__BB4_106:\n"
    "  cvt.rn.bf16.f32 %rs2, %f118;\n"
    "  shl.b64   %rd79, %rd25, 1;\n"
    "  add.s64   %rd80, %rd1, %rd79;\n"
    "  st.global.u16   [%rd80], %rs2;\n"
    "$L__BB4_108:\n"
    "  add.s32   %r219, %r219, %r16;\n"
    "  setp.lt.s32   %p115, %r219, %r46;\n"
    "  @%p115 bra   $L__BB4_105;\n"
    "  bra.uni   $L__BB4_114;\n"
    "$L__BB4_110:\n"
    "  mov.u32   %r220, %r4;\n"
    "$L__BB4_111:\n"
    "  .pragma \"nounroll\";\n"
    "  cvt.s64.s32   %rd83, %r220;\n"
    "  add.s64   %rd84, %rd22, %rd83;\n"
    "  cvt.rn.bf16.f32 %rs3, %f116;\n"
    "  shl.b64   %rd85, %rd84, 1;\n"
    "  add.s64   %rd86, %rd1, %rd85;\n"
    "  st.global.u16   [%rd86], %rs3;\n"
    "  add.s32   %r220, %r220, %r16;\n"
    "  setp.lt.s32   %p117, %r220, %r46;\n"
    "  @%p117 bra   $L__BB4_111;\n"
    "  bra.uni   $L__BB4_114;\n"
    "$L__BB4_99:\n"
    "  mov.u32   %r218, %r4;\n"
    "$L__BB4_100:\n"
    "  .pragma \"nounroll\";\n"
    "  cvt.s64.s32   %rd69, %r218;\n"
    "  add.s64   %rd24, %rd22, %rd69;\n"
    "  shl.b64   %rd70, %rd24, 1;\n"
    "  add.s64   %rd71, %rd2, %rd70;\n"
    "  ld.global.u16   %r204, [%rd71];\n"
    "  shl.b32   %r205, %r204, 16;\n"
    "  mov.b32   %f659, %r205;\n"
    "  sub.f32   %f660, %f659, %f585;\n"
    "  mov.f32   %f661, 0f3F000000;\n"
    "  mov.f32   %f662, 0f3BBB989D;\n"
    "  fma.rn.f32   %f663, %f660, %f662, %f661;\n"
    "  cvt.sat.f32.f32   %f664, %f663;\n"
    "  mov.f32   %f665, 0f4B400001;\n"
    "  mov.f32   %f666, 0f437C0000;\n"
    "  fma.rm.f32   %f667, %f664, %f666, %f665;\n"
    "  add.f32   %f668, %f667, 0fCB40007F;\n"
    "  neg.f32   %f669, %f668;\n"
    "  mov.f32   %f670, 0f3FB8AA3B;\n"
    "  fma.rn.f32   %f671, %f660, %f670, %f669;\n"
    "  mov.f32   %f672, 0f32A57060;\n"
    "  fma.rn.f32   %f673, %f660, %f672, %f671;\n"
    "  mov.b32   %r206, %f667;\n"
    "  shl.b32   %r207, %r206, 23;\n"
    "  mov.b32   %f674, %r207;\n"
    "  ex2.approx.ftz.f32   %f675, %f673;\n"
    "  mul.f32   %f676, %f675, %f674;\n"
    "  div.rn.f32   %f677, %f676, %f108;\n"
    "  setp.eq.s64   %p110, %rd92, %rd69;\n"
    "  selp.f32   %f678, 0f3F800000, 0f00000000, %p110;\n"
    "  sub.f32   %f679, %f677, %f678;\n"
    "  mul.f32   %f117, %f18, %f679;\n"
    "  setp.eq.s32   %p111, %r3, 0;\n"
    "  @%p111 bra   $L__BB4_102;\n"
    "  bra.uni   $L__BB4_101;\n"
    "$L__BB4_102:\n"
    "  shl.b64   %rd74, %rd24, 2;\n"
    "  add.s64   %rd75, %rd1, %rd74;\n"
    "  st.global.f32   [%rd75], %f117;\n"
    "  bra.uni   $L__BB4_103;\n"
    "$L__BB4_101:\n"
    "  cvt.rn.bf16.f32 %rs1, %f117;\n"
    "  add.s64   %rd73, %rd1, %rd70;\n"
    "  st.global.u16   [%rd73], %rs1;\n"
    "$L__BB4_103:\n"
    "  add.s32   %r218, %r218, %r16;\n"
    "  setp.lt.s32   %p112, %r218, %r46;\n"
    "  @%p112 bra   $L__BB4_100;\n"
    "  bra.uni   $L__BB4_114;\n"
    "$L__BB4_23:\n"
    "  cvt.s64.s32   %rd18, %r215;\n"
    "  setp.eq.s32   %p51, %r2, 0;\n"
    "  @%p51 bra   $L__BB4_25;\n"
    "  bra.uni   $L__BB4_24;\n"
    "$L__BB4_25:\n"
    "  shl.b64   %rd55, %rd18, 2;\n"
    "  add.s64   %rd56, %rd3, %rd55;\n"
    "  ld.global.s32   %rd92, [%rd56];\n"
    "  bra.uni   $L__BB4_26;\n"
    "$L__BB4_24:\n"
    "  shl.b64   %rd53, %rd18, 3;\n"
    "  add.s64   %rd54, %rd3, %rd53;\n"
    "  ld.global.u64   %rd92, [%rd54];\n"
    "$L__BB4_26:\n"
    "  ld.param.u64   %rd91, [alien_xf_xent_fwd_bwd_param_6];\n"
    "  setp.eq.s64   %p53, %rd92, %rd91;\n"
    "  mov.pred   %p120, 0;\n"
    "  @%p53 bra   $L__BB4_28;\n"
    "  setp.lt.s64   %p54, %rd92, 0;\n"
    "  setp.ge.s64   %p55, %rd92, %rd13;\n"
    "  or.pred    %p120, %p54, %p55;\n"
    "$L__BB4_28:\n"
    "  mul.lo.s64   %rd22, %rd18, %rd13;\n"
    "  mov.f32   %f719, 0f00000000;\n"
    "  mov.f32   %f711, 0fFF800000;\n"
    "  mov.f32   %f712, %f719;\n"
    "  @%p49 bra   $L__BB4_44;\n"
    "  mov.f32   %f711, 0fFF800000;\n"
    "  mov.f32   %f712, 0f00000000;\n"
    "  setp.eq.s32   %p57, %r1, 0;\n"
    "  @%p57 bra   $L__BB4_37;\n"
    "  bra.uni   $L__BB4_30;\n"
    "$L__BB4_37:\n"
    "  mov.u32   %r217, %r4;\n"
    "  bra.uni   $L__BB4_38;\n"
    "$L__BB4_39:\n"
    "  setp.nan.f32   %p63, %f28, %f28;\n"
    "  mov.f32   %f711, %f28;\n"
    "  mov.f32   %f712, %f28;\n"
    "  @%p63 bra   $L__BB4_43;\n"
    "  setp.lt.f32   %p64, %f27, %f28;\n"
    "  @%p64 bra   $L__BB4_42;\n"
    "  bra.uni   $L__BB4_41;\n"
    "$L__BB4_42:\n"
    "  sub.f32   %f206, %f27, %f28;\n"
    "  mov.f32   %f207, 0f3F000000;\n"
    "  mov.f32   %f208, 0f3BBB989D;\n"
    "  fma.rn.f32   %f209, %f206, %f208, %f207;\n"
    "  cvt.sat.f32.f32   %f210, %f209;\n"
    "  mov.f32   %f211, 0f4B400001;\n"
    "  mov.f32   %f212, 0f437C0000;\n"
    "  fma.rm.f32   %f213, %f210, %f212, %f211;\n"
    "  add.f32   %f214, %f213, 0fCB40007F;\n"
    "  neg.f32   %f215, %f214;\n"
    "  mov.f32   %f216, 0f3FB8AA3B;\n"
    "  fma.rn.f32   %f217, %f206, %f216, %f215;\n"
    "  mov.f32   %f218, 0f32A57060;\n"
    "  fma.rn.f32   %f219, %f206, %f218, %f217;\n"
    "  mov.b32   %r96, %f213;\n"
    "  shl.b32   %r97, %r96, 23;\n"
    "  mov.b32   %f220, %r97;\n"
    "  ex2.approx.ftz.f32   %f221, %f219;\n"
    "  mul.f32   %f222, %f221, %f220;\n"
    "  fma.rn.f32   %f712, %f26, %f222, 0f3F800000;\n"
    "  mov.f32   %f711, %f28;\n"
    "  bra.uni   $L__BB4_43;\n"
    "$L__BB4_41:\n"
    "  sub.f32   %f190, %f28, %f27;\n"
    "  mov.f32   %f191, 0f3F000000;\n"
    "  mov.f32   %f192, 0f3BBB989D;\n"
    "  fma.rn.f32   %f193, %f190, %f192, %f191;\n"
    "  cvt.sat.f32.f32   %f194, %f193;\n"
    "  mov.f32   %f195, 0f4B400001;\n"
    "  mov.f32   %f196, 0f437C0000;\n"
    "  fma.rm.f32   %f197, %f194, %f196, %f195;\n"
    "  add.f32   %f198, %f197, 0fCB40007F;\n"
    "  neg.f32   %f199, %f198;\n"
    "  mov.f32   %f200, 0f3FB8AA3B;\n"
    "  fma.rn.f32   %f201, %f190, %f200, %f199;\n"
    "  mov.f32   %f202, 0f32A57060;\n"
    "  fma.rn.f32   %f203, %f190, %f202, %f201;\n"
    "  mov.b32   %r94, %f197;\n"
    "  shl.b32   %r95, %r94, 23;\n"
    "  mov.b32   %f204, %r95;\n"
    "  ex2.approx.ftz.f32   %f205, %f203;\n"
    "  fma.rn.f32   %f712, %f205, %f204, %f26;\n"
    "  mov.f32   %f711, %f27;\n"
    "  bra.uni   $L__BB4_43;\n"
    "$L__BB4_38:\n"
    "  .pragma \"nounroll\";\n"
    "  mov.f32   %f27, %f711;\n"
    "  mov.f32   %f26, %f712;\n"
    "  cvt.s64.s32   %rd61, %r217;\n"
    "  add.s64   %rd62, %rd22, %rd61;\n"
    "  shl.b64   %rd63, %rd62, 2;\n"
    "  add.s64   %rd64, %rd2, %rd63;\n"
    "  ld.global.f32   %f28, [%rd64];\n"
    "  setp.eq.f32   %p62, %f28, 0fFF800000;\n"
    "  @%p62 bra   $L__BB4_43;\n"
    "  bra.uni   $L__BB4_39;\n"
    "$L__BB4_43:\n"
    "  add.s32   %r217, %r217, %r16;\n"
    "  setp.lt.s32   %p65, %r217, %r46;\n"
    "  @%p65 bra   $L__BB4_38;\n"
    "  bra.uni   $L__BB4_44;\n"
    "$L__BB4_30:\n"
    "  mov.u32   %r216, %r4;\n"
    "  bra.uni   $L__BB4_31;\n"
    "$L__BB4_32:\n"
    "  setp.nan.f32   %p59, %f21, %f21;\n"
    "  mov.f32   %f711, %f21;\n"
    "  mov.f32   %f712, %f21;\n"
    "  @%p59 bra   $L__BB4_36;\n"
    "  setp.lt.f32   %p60, %f20, %f21;\n"
    "  @%p60 bra   $L__BB4_35;\n"
    "  bra.uni   $L__BB4_34;\n"
    "$L__BB4_35:\n"
    "  sub.f32   %f171, %f20, %f21;\n"
    "  mov.f32   %f172, 0f3F000000;\n"
    "  mov.f32   %f173, 0f3BBB989D;\n"
    "  fma.rn.f32   %f174, %f171, %f173, %f172;\n"
    "  cvt.sat.f32.f32   %f175, %f174;\n"
    "  mov.f32   %f176, 0f4B400001;\n"
    "  mov.f32   %f177, 0f437C0000;\n"
    "  fma.rm.f32   %f178, %f175, %f177, %f176;\n"
    "  add.f32   %f179, %f178, 0fCB40007F;\n"
    "  neg.f32   %f180, %f179;\n"
    "  mov.f32   %f181, 0f3FB8AA3B;\n"
    "  fma.rn.f32   %f182, %f171, %f181, %f180;\n"
    "  mov.f32   %f183, 0f32A57060;\n"
    "  fma.rn.f32   %f184, %f171, %f183, %f182;\n"
    "  mov.b32   %r92, %f178;\n"
    "  shl.b32   %r93, %r92, 23;\n"
    "  mov.b32   %f185, %r93;\n"
    "  ex2.approx.ftz.f32   %f186, %f184;\n"
    "  mul.f32   %f187, %f186, %f185;\n"
    "  fma.rn.f32   %f712, %f19, %f187, 0f3F800000;\n"
    "  mov.f32   %f711, %f21;\n"
    "  bra.uni   $L__BB4_36;\n"
    "$L__BB4_34:\n"
    "  sub.f32   %f155, %f21, %f20;\n"
    "  mov.f32   %f156, 0f3F000000;\n"
    "  mov.f32   %f157, 0f3BBB989D;\n"
    "  fma.rn.f32   %f158, %f155, %f157, %f156;\n"
    "  cvt.sat.f32.f32   %f159, %f158;\n"
    "  mov.f32   %f160, 0f4B400001;\n"
    "  mov.f32   %f161, 0f437C0000;\n"
    "  fma.rm.f32   %f162, %f159, %f161, %f160;\n"
    "  add.f32   %f163, %f162, 0fCB40007F;\n"
    "  neg.f32   %f164, %f163;\n"
    "  mov.f32   %f165, 0f3FB8AA3B;\n"
    "  fma.rn.f32   %f166, %f155, %f165, %f164;\n"
    "  mov.f32   %f167, 0f32A57060;\n"
    "  fma.rn.f32   %f168, %f155, %f167, %f166;\n"
    "  mov.b32   %r90, %f162;\n"
    "  shl.b32   %r91, %r90, 23;\n"
    "  mov.b32   %f169, %r91;\n"
    "  ex2.approx.ftz.f32   %f170, %f168;\n"
    "  fma.rn.f32   %f712, %f170, %f169, %f19;\n"
    "  mov.f32   %f711, %f20;\n"
    "  bra.uni   $L__BB4_36;\n"
    "$L__BB4_31:\n"
    "  .pragma \"nounroll\";\n"
    "  mov.f32   %f20, %f711;\n"
    "  mov.f32   %f19, %f712;\n"
    "  cvt.s64.s32   %rd57, %r216;\n"
    "  add.s64   %rd58, %rd22, %rd57;\n"
    "  shl.b64   %rd59, %rd58, 1;\n"
    "  add.s64   %rd60, %rd2, %rd59;\n"
    "  ld.global.u16   %r88, [%rd60];\n"
    "  shl.b32   %r89, %r88, 16;\n"
    "  mov.b32   %f21, %r89;\n"
    "  setp.eq.f32   %p58, %f21, 0fFF800000;\n"
    "  @%p58 bra   $L__BB4_36;\n"
    "  bra.uni   $L__BB4_32;\n"
    "$L__BB4_36:\n"
    "  add.s32   %r216, %r216, %r16;\n"
    "  setp.lt.s32   %p61, %r216, %r46;\n"
    "  @%p61 bra   $L__BB4_31;\n"
    "$L__BB4_44:\n"
    "  mov.b32   %r98, %f711;\n"
    "  mov.u32   %r99, 31;\n"
    "  mov.u32   %r100, 16;\n"
    "  mov.u32   %r101, -1;\n"
    "  shfl.sync.bfly.b32   %r102|%p66, %r98, %r100, %r99, %r101;\n"
    "  mov.b32   %f225, %r102;\n"
    "  mov.b32   %r103, %f712;\n"
    "  shfl.sync.bfly.b32   %r26|%p4, %r103, %r100, %r99, %r101;\n"
    "  max.NaN.f32 %f223, %f711, %f225;\n"
    "  setp.eq.f32   %p67, %f711, 0fFF800000;\n"
    "  @%p67 bra   $L__BB4_46;\n"
    "  sub.f32   %f227, %f711, %f223;\n"
    "  mov.f32   %f228, 0f3F000000;\n"
    "  mov.f32   %f229, 0f3BBB989D;\n"
    "  fma.rn.f32   %f230, %f227, %f229, %f228;\n"
    "  cvt.sat.f32.f32   %f231, %f230;\n"
    "  mov.f32   %f232, 0f4B400001;\n"
    "  mov.f32   %f233, 0f437C0000;\n"
    "  fma.rm.f32   %f234, %f231, %f233, %f232;\n"
    "  add.f32   %f235, %f234, 0fCB40007F;\n"
    "  neg.f32   %f236, %f235;\n"
    "  mov.f32   %f237, 0f3FB8AA3B;\n"
    "  fma.rn.f32   %f238, %f227, %f237, %f236;\n"
    "  mov.f32   %f239, 0f32A57060;\n"
    "  fma.rn.f32   %f240, %f227, %f239, %f238;\n"
    "  mov.b32   %r104, %f234;\n"
    "  shl.b32   %r105, %r104, 23;\n"
    "  mov.b32   %f241, %r105;\n"
    "  ex2.approx.ftz.f32   %f242, %f240;\n"
    "  mul.f32   %f243, %f242, %f241;\n"
    "  mul.f32   %f719, %f712, %f243;\n"
    "$L__BB4_46:\n"
    "  setp.eq.f32   %p68, %f225, 0fFF800000;\n"
    "  mov.f32   %f721, 0f00000000;\n"
    "  mov.f32   %f720, %f721;\n"
    "  @%p68 bra   $L__BB4_48;\n"
    "  sub.f32   %f245, %f225, %f223;\n"
    "  mov.f32   %f246, 0f3F000000;\n"
    "  mov.f32   %f247, 0f3BBB989D;\n"
    "  fma.rn.f32   %f248, %f245, %f247, %f246;\n"
    "  cvt.sat.f32.f32   %f249, %f248;\n"
    "  mov.f32   %f250, 0f4B400001;\n"
    "  mov.f32   %f251, 0f437C0000;\n"
    "  fma.rm.f32   %f252, %f249, %f251, %f250;\n"
    "  add.f32   %f253, %f252, 0fCB40007F;\n"
    "  neg.f32   %f254, %f253;\n"
    "  mov.f32   %f255, 0f3FB8AA3B;\n"
    "  fma.rn.f32   %f256, %f245, %f255, %f254;\n"
    "  mov.f32   %f257, 0f32A57060;\n"
    "  fma.rn.f32   %f258, %f245, %f257, %f256;\n"
    "  mov.b32   %r106, %f252;\n"
    "  shl.b32   %r107, %r106, 23;\n"
    "  mov.b32   %f259, %r107;\n"
    "  ex2.approx.ftz.f32   %f260, %f258;\n"
    "  mul.f32   %f261, %f260, %f259;\n"
    "  mov.b32   %f262, %r26;\n"
    "  mul.f32   %f720, %f261, %f262;\n"
    "$L__BB4_48:\n"
    "  mov.b32   %r108, %f223;\n"
    "  mov.u32   %r109, 31;\n"
    "  mov.u32   %r110, 8;\n"
    "  mov.u32   %r111, -1;\n"
    "  shfl.sync.bfly.b32   %r112|%p69, %r108, %r110, %r109, %r111;\n"
    "  mov.b32   %f265, %r112;\n"
    "  add.f32   %f42, %f719, %f720;\n"
    "  mov.b32   %r113, %f42;\n"
    "  shfl.sync.bfly.b32   %r27|%p5, %r113, %r110, %r109, %r111;\n"
    "  max.NaN.f32 %f263, %f223, %f265;\n"
    "  setp.eq.f32   %p70, %f223, 0fFF800000;\n"
    "  @%p70 bra   $L__BB4_50;\n"
    "  sub.f32   %f267, %f223, %f263;\n"
    "  mov.f32   %f268, 0f3F000000;\n"
    "  mov.f32   %f269, 0f3BBB989D;\n"
    "  fma.rn.f32   %f270, %f267, %f269, %f268;\n"
    "  cvt.sat.f32.f32   %f271, %f270;\n"
    "  mov.f32   %f272, 0f4B400001;\n"
    "  mov.f32   %f273, 0f437C0000;\n"
    "  fma.rm.f32   %f274, %f271, %f273, %f272;\n"
    "  add.f32   %f275, %f274, 0fCB40007F;\n"
    "  neg.f32   %f276, %f275;\n"
    "  mov.f32   %f277, 0f3FB8AA3B;\n"
    "  fma.rn.f32   %f278, %f267, %f277, %f276;\n"
    "  mov.f32   %f279, 0f32A57060;\n"
    "  fma.rn.f32   %f280, %f267, %f279, %f278;\n"
    "  mov.b32   %r114, %f274;\n"
    "  shl.b32   %r115, %r114, 23;\n"
    "  mov.b32   %f281, %r115;\n"
    "  ex2.approx.ftz.f32   %f282, %f280;\n"
    "  mul.f32   %f283, %f282, %f281;\n"
    "  mul.f32   %f721, %f42, %f283;\n"
    "$L__BB4_50:\n"
    "  setp.eq.f32   %p71, %f265, 0fFF800000;\n"
    "  mov.f32   %f723, 0f00000000;\n"
    "  mov.f32   %f722, %f723;\n"
    "  @%p71 bra   $L__BB4_52;\n"
    "  sub.f32   %f285, %f265, %f263;\n"
    "  mov.f32   %f286, 0f3F000000;\n"
    "  mov.f32   %f287, 0f3BBB989D;\n"
    "  fma.rn.f32   %f288, %f285, %f287, %f286;\n"
    "  cvt.sat.f32.f32   %f289, %f288;\n"
    "  mov.f32   %f290, 0f4B400001;\n"
    "  mov.f32   %f291, 0f437C0000;\n"
    "  fma.rm.f32   %f292, %f289, %f291, %f290;\n"
    "  add.f32   %f293, %f292, 0fCB40007F;\n"
    "  neg.f32   %f294, %f293;\n"
    "  mov.f32   %f295, 0f3FB8AA3B;\n"
    "  fma.rn.f32   %f296, %f285, %f295, %f294;\n"
    "  mov.f32   %f297, 0f32A57060;\n"
    "  fma.rn.f32   %f298, %f285, %f297, %f296;\n"
    "  mov.b32   %r116, %f292;\n"
    "  shl.b32   %r117, %r116, 23;\n"
    "  mov.b32   %f299, %r117;\n"
    "  ex2.approx.ftz.f32   %f300, %f298;\n"
    "  mul.f32   %f301, %f300, %f299;\n"
    "  mov.b32   %f302, %r27;\n"
    "  mul.f32   %f722, %f301, %f302;\n"
    "$L__BB4_52:\n"
    "  mov.b32   %r118, %f263;\n"
    "  mov.u32   %r119, 31;\n"
    "  mov.u32   %r120, 4;\n"
    "  mov.u32   %r121, -1;\n"
    "  shfl.sync.bfly.b32   %r122|%p72, %r118, %r120, %r119, %r121;\n"
    "  mov.b32   %f305, %r122;\n"
    "  add.f32   %f49, %f721, %f722;\n"
    "  mov.b32   %r123, %f49;\n"
    "  shfl.sync.bfly.b32   %r28|%p6, %r123, %r120, %r119, %r121;\n"
    "  max.NaN.f32 %f303, %f263, %f305;\n"
    "  setp.eq.f32   %p73, %f263, 0fFF800000;\n"
    "  @%p73 bra   $L__BB4_54;\n"
    "  sub.f32   %f307, %f263, %f303;\n"
    "  mov.f32   %f308, 0f3F000000;\n"
    "  mov.f32   %f309, 0f3BBB989D;\n"
    "  fma.rn.f32   %f310, %f307, %f309, %f308;\n"
    "  cvt.sat.f32.f32   %f311, %f310;\n"
    "  mov.f32   %f312, 0f4B400001;\n"
    "  mov.f32   %f313, 0f437C0000;\n"
    "  fma.rm.f32   %f314, %f311, %f313, %f312;\n"
    "  add.f32   %f315, %f314, 0fCB40007F;\n"
    "  neg.f32   %f316, %f315;\n"
    "  mov.f32   %f317, 0f3FB8AA3B;\n"
    "  fma.rn.f32   %f318, %f307, %f317, %f316;\n"
    "  mov.f32   %f319, 0f32A57060;\n"
    "  fma.rn.f32   %f320, %f307, %f319, %f318;\n"
    "  mov.b32   %r124, %f314;\n"
    "  shl.b32   %r125, %r124, 23;\n"
    "  mov.b32   %f321, %r125;\n"
    "  ex2.approx.ftz.f32   %f322, %f320;\n"
    "  mul.f32   %f323, %f322, %f321;\n"
    "  mul.f32   %f723, %f49, %f323;\n"
    "$L__BB4_54:\n"
    "  setp.eq.f32   %p74, %f305, 0fFF800000;\n"
    "  mov.f32   %f725, 0f00000000;\n"
    "  mov.f32   %f724, %f725;\n"
    "  @%p74 bra   $L__BB4_56;\n"
    "  sub.f32   %f325, %f305, %f303;\n"
    "  mov.f32   %f326, 0f3F000000;\n"
    "  mov.f32   %f327, 0f3BBB989D;\n"
    "  fma.rn.f32   %f328, %f325, %f327, %f326;\n"
    "  cvt.sat.f32.f32   %f329, %f328;\n"
    "  mov.f32   %f330, 0f4B400001;\n"
    "  mov.f32   %f331, 0f437C0000;\n"
    "  fma.rm.f32   %f332, %f329, %f331, %f330;\n"
    "  add.f32   %f333, %f332, 0fCB40007F;\n"
    "  neg.f32   %f334, %f333;\n"
    "  mov.f32   %f335, 0f3FB8AA3B;\n"
    "  fma.rn.f32   %f336, %f325, %f335, %f334;\n"
    "  mov.f32   %f337, 0f32A57060;\n"
    "  fma.rn.f32   %f338, %f325, %f337, %f336;\n"
    "  mov.b32   %r126, %f332;\n"
    "  shl.b32   %r127, %r126, 23;\n"
    "  mov.b32   %f339, %r127;\n"
    "  ex2.approx.ftz.f32   %f340, %f338;\n"
    "  mul.f32   %f341, %f340, %f339;\n"
    "  mov.b32   %f342, %r28;\n"
    "  mul.f32   %f724, %f341, %f342;\n"
    "$L__BB4_56:\n"
    "  mov.b32   %r128, %f303;\n"
    "  mov.u32   %r129, 31;\n"
    "  mov.u32   %r130, 2;\n"
    "  mov.u32   %r131, -1;\n"
    "  shfl.sync.bfly.b32   %r132|%p75, %r128, %r130, %r129, %r131;\n"
    "  mov.b32   %f345, %r132;\n"
    "  add.f32   %f56, %f723, %f724;\n"
    "  mov.b32   %r133, %f56;\n"
    "  shfl.sync.bfly.b32   %r29|%p7, %r133, %r130, %r129, %r131;\n"
    "  max.NaN.f32 %f343, %f303, %f345;\n"
    "  setp.eq.f32   %p76, %f303, 0fFF800000;\n"
    "  @%p76 bra   $L__BB4_58;\n"
    "  sub.f32   %f347, %f303, %f343;\n"
    "  mov.f32   %f348, 0f3F000000;\n"
    "  mov.f32   %f349, 0f3BBB989D;\n"
    "  fma.rn.f32   %f350, %f347, %f349, %f348;\n"
    "  cvt.sat.f32.f32   %f351, %f350;\n"
    "  mov.f32   %f352, 0f4B400001;\n"
    "  mov.f32   %f353, 0f437C0000;\n"
    "  fma.rm.f32   %f354, %f351, %f353, %f352;\n"
    "  add.f32   %f355, %f354, 0fCB40007F;\n"
    "  neg.f32   %f356, %f355;\n"
    "  mov.f32   %f357, 0f3FB8AA3B;\n"
    "  fma.rn.f32   %f358, %f347, %f357, %f356;\n"
    "  mov.f32   %f359, 0f32A57060;\n"
    "  fma.rn.f32   %f360, %f347, %f359, %f358;\n"
    "  mov.b32   %r134, %f354;\n"
    "  shl.b32   %r135, %r134, 23;\n"
    "  mov.b32   %f361, %r135;\n"
    "  ex2.approx.ftz.f32   %f362, %f360;\n"
    "  mul.f32   %f363, %f362, %f361;\n"
    "  mul.f32   %f725, %f56, %f363;\n"
    "$L__BB4_58:\n"
    "  setp.eq.f32   %p77, %f345, 0fFF800000;\n"
    "  mov.f32   %f727, 0f00000000;\n"
    "  mov.f32   %f726, %f727;\n"
    "  @%p77 bra   $L__BB4_60;\n"
    "  sub.f32   %f365, %f345, %f343;\n"
    "  mov.f32   %f366, 0f3F000000;\n"
    "  mov.f32   %f367, 0f3BBB989D;\n"
    "  fma.rn.f32   %f368, %f365, %f367, %f366;\n"
    "  cvt.sat.f32.f32   %f369, %f368;\n"
    "  mov.f32   %f370, 0f4B400001;\n"
    "  mov.f32   %f371, 0f437C0000;\n"
    "  fma.rm.f32   %f372, %f369, %f371, %f370;\n"
    "  add.f32   %f373, %f372, 0fCB40007F;\n"
    "  neg.f32   %f374, %f373;\n"
    "  mov.f32   %f375, 0f3FB8AA3B;\n"
    "  fma.rn.f32   %f376, %f365, %f375, %f374;\n"
    "  mov.f32   %f377, 0f32A57060;\n"
    "  fma.rn.f32   %f378, %f365, %f377, %f376;\n"
    "  mov.b32   %r136, %f372;\n"
    "  shl.b32   %r137, %r136, 23;\n"
    "  mov.b32   %f379, %r137;\n"
    "  ex2.approx.ftz.f32   %f380, %f378;\n"
    "  mul.f32   %f381, %f380, %f379;\n"
    "  mov.b32   %f382, %r29;\n"
    "  mul.f32   %f726, %f381, %f382;\n"
    "$L__BB4_60:\n"
    "  mov.b32   %r138, %f343;\n"
    "  mov.u32   %r139, 31;\n"
    "  mov.u32   %r140, 1;\n"
    "  mov.u32   %r141, -1;\n"
    "  shfl.sync.bfly.b32   %r142|%p78, %r138, %r140, %r139, %r141;\n"
    "  mov.b32   %f385, %r142;\n"
    "  add.f32   %f63, %f725, %f726;\n"
    "  mov.b32   %r143, %f63;\n"
    "  shfl.sync.bfly.b32   %r30|%p8, %r143, %r140, %r139, %r141;\n"
    "  max.NaN.f32 %f383, %f343, %f385;\n"
    "  setp.eq.f32   %p79, %f343, 0fFF800000;\n"
    "  @%p79 bra   $L__BB4_62;\n"
    "  sub.f32   %f387, %f343, %f383;\n"
    "  mov.f32   %f388, 0f3F000000;\n"
    "  mov.f32   %f389, 0f3BBB989D;\n"
    "  fma.rn.f32   %f390, %f387, %f389, %f388;\n"
    "  cvt.sat.f32.f32   %f391, %f390;\n"
    "  mov.f32   %f392, 0f4B400001;\n"
    "  mov.f32   %f393, 0f437C0000;\n"
    "  fma.rm.f32   %f394, %f391, %f393, %f392;\n"
    "  add.f32   %f395, %f394, 0fCB40007F;\n"
    "  neg.f32   %f396, %f395;\n"
    "  mov.f32   %f397, 0f3FB8AA3B;\n"
    "  fma.rn.f32   %f398, %f387, %f397, %f396;\n"
    "  mov.f32   %f399, 0f32A57060;\n"
    "  fma.rn.f32   %f400, %f387, %f399, %f398;\n"
    "  mov.b32   %r144, %f394;\n"
    "  shl.b32   %r145, %r144, 23;\n"
    "  mov.b32   %f401, %r145;\n"
    "  ex2.approx.ftz.f32   %f402, %f400;\n"
    "  mul.f32   %f403, %f402, %f401;\n"
    "  mul.f32   %f727, %f63, %f403;\n"
    "$L__BB4_62:\n"
    "  setp.eq.f32   %p80, %f385, 0fFF800000;\n"
    "  mov.f32   %f728, 0f00000000;\n"
    "  @%p80 bra   $L__BB4_64;\n"
    "  sub.f32   %f405, %f385, %f383;\n"
    "  mov.f32   %f406, 0f3F000000;\n"
    "  mov.f32   %f407, 0f3BBB989D;\n"
    "  fma.rn.f32   %f408, %f405, %f407, %f406;\n"
    "  cvt.sat.f32.f32   %f409, %f408;\n"
    "  mov.f32   %f410, 0f4B400001;\n"
    "  mov.f32   %f411, 0f437C0000;\n"
    "  fma.rm.f32   %f412, %f409, %f411, %f410;\n"
    "  add.f32   %f413, %f412, 0fCB40007F;\n"
    "  neg.f32   %f414, %f413;\n"
    "  mov.f32   %f415, 0f3FB8AA3B;\n"
    "  fma.rn.f32   %f416, %f405, %f415, %f414;\n"
    "  mov.f32   %f417, 0f32A57060;\n"
    "  fma.rn.f32   %f418, %f405, %f417, %f416;\n"
    "  mov.b32   %r146, %f412;\n"
    "  shl.b32   %r147, %r146, 23;\n"
    "  mov.b32   %f419, %r147;\n"
    "  ex2.approx.ftz.f32   %f420, %f418;\n"
    "  mul.f32   %f421, %f420, %f419;\n"
    "  mov.b32   %f422, %r30;\n"
    "  mul.f32   %f728, %f421, %f422;\n"
    "$L__BB4_64:\n"
    "  add.f32   %f69, %f727, %f728;\n"
    "  bar.sync   0;\n"
    "  @%p37 bra   $L__BB4_66;\n"
    "  st.shared.f32   [%rd14], %f383;\n"
    "  st.shared.f32   [%rd15], %f69;\n"
    "$L__BB4_66:\n"
    "  bar.sync   0;\n"
    "  mov.f32   %f731, 0f00000000;\n"
    "  mov.f32   %f729, 0fFF800000;\n"
    "  mov.f32   %f730, %f731;\n"
    "  @%p38 bra   $L__BB4_68;\n"
    "  ld.shared.f32   %f729, [%rd16];\n"
    "  ld.shared.f32   %f730, [%rd17];\n"
    "$L__BB4_68:\n"
    "  mov.b32   %r148, %f729;\n"
    "  mov.u32   %r149, 31;\n"
    "  mov.u32   %r150, 16;\n"
    "  mov.u32   %r151, -1;\n"
    "  shfl.sync.bfly.b32   %r152|%p83, %r148, %r150, %r149, %r151;\n"
    "  mov.b32   %f427, %r152;\n"
    "  mov.b32   %r153, %f730;\n"
    "  shfl.sync.bfly.b32   %r31|%p9, %r153, %r150, %r149, %r151;\n"
    "  max.NaN.f32 %f425, %f729, %f427;\n"
    "  setp.eq.f32   %p84, %f729, 0fFF800000;\n"
    "  @%p84 bra   $L__BB4_70;\n"
    "  sub.f32   %f429, %f729, %f425;\n"
    "  mov.f32   %f430, 0f3F000000;\n"
    "  mov.f32   %f431, 0f3BBB989D;\n"
    "  fma.rn.f32   %f432, %f429, %f431, %f430;\n"
    "  cvt.sat.f32.f32   %f433, %f432;\n"
    "  mov.f32   %f434, 0f4B400001;\n"
    "  mov.f32   %f435, 0f437C0000;\n"
    "  fma.rm.f32   %f436, %f433, %f435, %f434;\n"
    "  add.f32   %f437, %f436, 0fCB40007F;\n"
    "  neg.f32   %f438, %f437;\n"
    "  mov.f32   %f439, 0f3FB8AA3B;\n"
    "  fma.rn.f32   %f440, %f429, %f439, %f438;\n"
    "  mov.f32   %f441, 0f32A57060;\n"
    "  fma.rn.f32   %f442, %f429, %f441, %f440;\n"
    "  mov.b32   %r154, %f436;\n"
    "  shl.b32   %r155, %r154, 23;\n"
    "  mov.b32   %f443, %r155;\n"
    "  ex2.approx.ftz.f32   %f444, %f442;\n"
    "  mul.f32   %f445, %f444, %f443;\n"
    "  mul.f32   %f731, %f730, %f445;\n"
    "$L__BB4_70:\n"
    "  setp.eq.f32   %p85, %f427, 0fFF800000;\n"
    "  mov.f32   %f733, 0f00000000;\n"
    "  mov.f32   %f732, %f733;\n"
    "  @%p85 bra   $L__BB4_72;\n"
    "  sub.f32   %f447, %f427, %f425;\n"
    "  mov.f32   %f448, 0f3F000000;\n"
    "  mov.f32   %f449, 0f3BBB989D;\n"
    "  fma.rn.f32   %f450, %f447, %f449, %f448;\n"
    "  cvt.sat.f32.f32   %f451, %f450;\n"
    "  mov.f32   %f452, 0f4B400001;\n"
    "  mov.f32   %f453, 0f437C0000;\n"
    "  fma.rm.f32   %f454, %f451, %f453, %f452;\n"
    "  add.f32   %f455, %f454, 0fCB40007F;\n"
    "  neg.f32   %f456, %f455;\n"
    "  mov.f32   %f457, 0f3FB8AA3B;\n"
    "  fma.rn.f32   %f458, %f447, %f457, %f456;\n"
    "  mov.f32   %f459, 0f32A57060;\n"
    "  fma.rn.f32   %f460, %f447, %f459, %f458;\n"
    "  mov.b32   %r156, %f454;\n"
    "  shl.b32   %r157, %r156, 23;\n"
    "  mov.b32   %f461, %r157;\n"
    "  ex2.approx.ftz.f32   %f462, %f460;\n"
    "  mul.f32   %f463, %f462, %f461;\n"
    "  mov.b32   %f464, %r31;\n"
    "  mul.f32   %f732, %f463, %f464;\n"
    "$L__BB4_72:\n"
    "  mov.b32   %r158, %f425;\n"
    "  mov.u32   %r159, 31;\n"
    "  mov.u32   %r160, 8;\n"
    "  mov.u32   %r161, -1;\n"
    "  shfl.sync.bfly.b32   %r162|%p86, %r158, %r160, %r159, %r161;\n"
    "  mov.b32   %f467, %r162;\n"
    "  add.f32   %f81, %f731, %f732;\n"
    "  mov.b32   %r163, %f81;\n"
    "  shfl.sync.bfly.b32   %r32|%p10, %r163, %r160, %r159, %r161;\n"
    "  max.NaN.f32 %f465, %f425, %f467;\n"
    "  setp.eq.f32   %p87, %f425, 0fFF800000;\n"
    "  @%p87 bra   $L__BB4_74;\n"
    "  sub.f32   %f469, %f425, %f465;\n"
    "  mov.f32   %f470, 0f3F000000;\n"
    "  mov.f32   %f471, 0f3BBB989D;\n"
    "  fma.rn.f32   %f472, %f469, %f471, %f470;\n"
    "  cvt.sat.f32.f32   %f473, %f472;\n"
    "  mov.f32   %f474, 0f4B400001;\n"
    "  mov.f32   %f475, 0f437C0000;\n"
    "  fma.rm.f32   %f476, %f473, %f475, %f474;\n"
    "  add.f32   %f477, %f476, 0fCB40007F;\n"
    "  neg.f32   %f478, %f477;\n"
    "  mov.f32   %f479, 0f3FB8AA3B;\n"
    "  fma.rn.f32   %f480, %f469, %f479, %f478;\n"
    "  mov.f32   %f481, 0f32A57060;\n"
    "  fma.rn.f32   %f482, %f469, %f481, %f480;\n"
    "  mov.b32   %r164, %f476;\n"
    "  shl.b32   %r165, %r164, 23;\n"
    "  mov.b32   %f483, %r165;\n"
    "  ex2.approx.ftz.f32   %f484, %f482;\n"
    "  mul.f32   %f485, %f484, %f483;\n"
    "  mul.f32   %f733, %f81, %f485;\n"
    "$L__BB4_74:\n"
    "  setp.eq.f32   %p88, %f467, 0fFF800000;\n"
    "  mov.f32   %f735, 0f00000000;\n"
    "  mov.f32   %f734, %f735;\n"
    "  @%p88 bra   $L__BB4_76;\n"
    "  sub.f32   %f487, %f467, %f465;\n"
    "  mov.f32   %f488, 0f3F000000;\n"
    "  mov.f32   %f489, 0f3BBB989D;\n"
    "  fma.rn.f32   %f490, %f487, %f489, %f488;\n"
    "  cvt.sat.f32.f32   %f491, %f490;\n"
    "  mov.f32   %f492, 0f4B400001;\n"
    "  mov.f32   %f493, 0f437C0000;\n"
    "  fma.rm.f32   %f494, %f491, %f493, %f492;\n"
    "  add.f32   %f495, %f494, 0fCB40007F;\n"
    "  neg.f32   %f496, %f495;\n"
    "  mov.f32   %f497, 0f3FB8AA3B;\n"
    "  fma.rn.f32   %f498, %f487, %f497, %f496;\n"
    "  mov.f32   %f499, 0f32A57060;\n"
    "  fma.rn.f32   %f500, %f487, %f499, %f498;\n"
    "  mov.b32   %r166, %f494;\n"
    "  shl.b32   %r167, %r166, 23;\n"
    "  mov.b32   %f501, %r167;\n"
    "  ex2.approx.ftz.f32   %f502, %f500;\n"
    "  mul.f32   %f503, %f502, %f501;\n"
    "  mov.b32   %f504, %r32;\n"
    "  mul.f32   %f734, %f503, %f504;\n"
    "$L__BB4_76:\n"
    "  mov.b32   %r168, %f465;\n"
    "  mov.u32   %r169, 31;\n"
    "  mov.u32   %r170, 4;\n"
    "  mov.u32   %r171, -1;\n"
    "  shfl.sync.bfly.b32   %r172|%p89, %r168, %r170, %r169, %r171;\n"
    "  mov.b32   %f507, %r172;\n"
    "  add.f32   %f88, %f733, %f734;\n"
    "  mov.b32   %r173, %f88;\n"
    "  shfl.sync.bfly.b32   %r33|%p11, %r173, %r170, %r169, %r171;\n"
    "  max.NaN.f32 %f505, %f465, %f507;\n"
    "  setp.eq.f32   %p90, %f465, 0fFF800000;\n"
    "  @%p90 bra   $L__BB4_78;\n"
    "  sub.f32   %f509, %f465, %f505;\n"
    "  mov.f32   %f510, 0f3F000000;\n"
    "  mov.f32   %f511, 0f3BBB989D;\n"
    "  fma.rn.f32   %f512, %f509, %f511, %f510;\n"
    "  cvt.sat.f32.f32   %f513, %f512;\n"
    "  mov.f32   %f514, 0f4B400001;\n"
    "  mov.f32   %f515, 0f437C0000;\n"
    "  fma.rm.f32   %f516, %f513, %f515, %f514;\n"
    "  add.f32   %f517, %f516, 0fCB40007F;\n"
    "  neg.f32   %f518, %f517;\n"
    "  mov.f32   %f519, 0f3FB8AA3B;\n"
    "  fma.rn.f32   %f520, %f509, %f519, %f518;\n"
    "  mov.f32   %f521, 0f32A57060;\n"
    "  fma.rn.f32   %f522, %f509, %f521, %f520;\n"
    "  mov.b32   %r174, %f516;\n"
    "  shl.b32   %r175, %r174, 23;\n"
    "  mov.b32   %f523, %r175;\n"
    "  ex2.approx.ftz.f32   %f524, %f522;\n"
    "  mul.f32   %f525, %f524, %f523;\n"
    "  mul.f32   %f735, %f88, %f525;\n"
    "$L__BB4_78:\n"
    "  setp.eq.f32   %p91, %f507, 0fFF800000;\n"
    "  mov.f32   %f737, 0f00000000;\n"
    "  mov.f32   %f736, %f737;\n"
    "  @%p91 bra   $L__BB4_80;\n"
    "  sub.f32   %f527, %f507, %f505;\n"
    "  mov.f32   %f528, 0f3F000000;\n"
    "  mov.f32   %f529, 0f3BBB989D;\n"
    "  fma.rn.f32   %f530, %f527, %f529, %f528;\n"
    "  cvt.sat.f32.f32   %f531, %f530;\n"
    "  mov.f32   %f532, 0f4B400001;\n"
    "  mov.f32   %f533, 0f437C0000;\n"
    "  fma.rm.f32   %f534, %f531, %f533, %f532;\n"
    "  add.f32   %f535, %f534, 0fCB40007F;\n"
    "  neg.f32   %f536, %f535;\n"
    "  mov.f32   %f537, 0f3FB8AA3B;\n"
    "  fma.rn.f32   %f538, %f527, %f537, %f536;\n"
    "  mov.f32   %f539, 0f32A57060;\n"
    "  fma.rn.f32   %f540, %f527, %f539, %f538;\n"
    "  mov.b32   %r176, %f534;\n"
    "  shl.b32   %r177, %r176, 23;\n"
    "  mov.b32   %f541, %r177;\n"
    "  ex2.approx.ftz.f32   %f542, %f540;\n"
    "  mul.f32   %f543, %f542, %f541;\n"
    "  mov.b32   %f544, %r33;\n"
    "  mul.f32   %f736, %f543, %f544;\n"
    "$L__BB4_80:\n"
    "  mov.b32   %r178, %f505;\n"
    "  mov.u32   %r179, 31;\n"
    "  mov.u32   %r180, 2;\n"
    "  mov.u32   %r181, -1;\n"
    "  shfl.sync.bfly.b32   %r182|%p92, %r178, %r180, %r179, %r181;\n"
    "  mov.b32   %f547, %r182;\n"
    "  add.f32   %f95, %f735, %f736;\n"
    "  mov.b32   %r183, %f95;\n"
    "  shfl.sync.bfly.b32   %r34|%p12, %r183, %r180, %r179, %r181;\n"
    "  max.NaN.f32 %f545, %f505, %f547;\n"
    "  setp.eq.f32   %p93, %f505, 0fFF800000;\n"
    "  @%p93 bra   $L__BB4_82;\n"
    "  sub.f32   %f549, %f505, %f545;\n"
    "  mov.f32   %f550, 0f3F000000;\n"
    "  mov.f32   %f551, 0f3BBB989D;\n"
    "  fma.rn.f32   %f552, %f549, %f551, %f550;\n"
    "  cvt.sat.f32.f32   %f553, %f552;\n"
    "  mov.f32   %f554, 0f4B400001;\n"
    "  mov.f32   %f555, 0f437C0000;\n"
    "  fma.rm.f32   %f556, %f553, %f555, %f554;\n"
    "  add.f32   %f557, %f556, 0fCB40007F;\n"
    "  neg.f32   %f558, %f557;\n"
    "  mov.f32   %f559, 0f3FB8AA3B;\n"
    "  fma.rn.f32   %f560, %f549, %f559, %f558;\n"
    "  mov.f32   %f561, 0f32A57060;\n"
    "  fma.rn.f32   %f562, %f549, %f561, %f560;\n"
    "  mov.b32   %r184, %f556;\n"
    "  shl.b32   %r185, %r184, 23;\n"
    "  mov.b32   %f563, %r185;\n"
    "  ex2.approx.ftz.f32   %f564, %f562;\n"
    "  mul.f32   %f565, %f564, %f563;\n"
    "  mul.f32   %f737, %f95, %f565;\n"
    "$L__BB4_82:\n"
    "  setp.eq.f32   %p94, %f547, 0fFF800000;\n"
    "  mov.f32   %f739, 0f00000000;\n"
    "  mov.f32   %f738, %f739;\n"
    "  @%p94 bra   $L__BB4_84;\n"
    "  sub.f32   %f567, %f547, %f545;\n"
    "  mov.f32   %f568, 0f3F000000;\n"
    "  mov.f32   %f569, 0f3BBB989D;\n"
    "  fma.rn.f32   %f570, %f567, %f569, %f568;\n"
    "  cvt.sat.f32.f32   %f571, %f570;\n"
    "  mov.f32   %f572, 0f4B400001;\n"
    "  mov.f32   %f573, 0f437C0000;\n"
    "  fma.rm.f32   %f574, %f571, %f573, %f572;\n"
    "  add.f32   %f575, %f574, 0fCB40007F;\n"
    "  neg.f32   %f576, %f575;\n"
    "  mov.f32   %f577, 0f3FB8AA3B;\n"
    "  fma.rn.f32   %f578, %f567, %f577, %f576;\n"
    "  mov.f32   %f579, 0f32A57060;\n"
    "  fma.rn.f32   %f580, %f567, %f579, %f578;\n"
    "  mov.b32   %r186, %f574;\n"
    "  shl.b32   %r187, %r186, 23;\n"
    "  mov.b32   %f581, %r187;\n"
    "  ex2.approx.ftz.f32   %f582, %f580;\n"
    "  mul.f32   %f583, %f582, %f581;\n"
    "  mov.b32   %f584, %r34;\n"
    "  mul.f32   %f738, %f583, %f584;\n"
    "$L__BB4_84:\n"
    "  mov.b32   %r188, %f545;\n"
    "  mov.u32   %r189, 31;\n"
    "  mov.u32   %r190, 1;\n"
    "  mov.u32   %r191, -1;\n"
    "  shfl.sync.bfly.b32   %r192|%p95, %r188, %r190, %r189, %r191;\n"
    "  mov.b32   %f587, %r192;\n"
    "  add.f32   %f102, %f737, %f738;\n"
    "  mov.b32   %r193, %f102;\n"
    "  shfl.sync.bfly.b32   %r35|%p13, %r193, %r190, %r189, %r191;\n"
    "  max.NaN.f32 %f585, %f545, %f587;\n"
    "  setp.eq.f32   %p96, %f545, 0fFF800000;\n"
    "  @%p96 bra   $L__BB4_86;\n"
    "  sub.f32   %f589, %f545, %f585;\n"
    "  mov.f32   %f590, 0f3F000000;\n"
    "  mov.f32   %f591, 0f3BBB989D;\n"
    "  fma.rn.f32   %f592, %f589, %f591, %f590;\n"
    "  cvt.sat.f32.f32   %f593, %f592;\n"
    "  mov.f32   %f594, 0f4B400001;\n"
    "  mov.f32   %f595, 0f437C0000;\n"
    "  fma.rm.f32   %f596, %f593, %f595, %f594;\n"
    "  add.f32   %f597, %f596, 0fCB40007F;\n"
    "  neg.f32   %f598, %f597;\n"
    "  mov.f32   %f599, 0f3FB8AA3B;\n"
    "  fma.rn.f32   %f600, %f589, %f599, %f598;\n"
    "  mov.f32   %f601, 0f32A57060;\n"
    "  fma.rn.f32   %f602, %f589, %f601, %f600;\n"
    "  mov.b32   %r194, %f596;\n"
    "  shl.b32   %r195, %r194, 23;\n"
    "  mov.b32   %f603, %r195;\n"
    "  ex2.approx.ftz.f32   %f604, %f602;\n"
    "  mul.f32   %f605, %f604, %f603;\n"
    "  mul.f32   %f739, %f102, %f605;\n"
    "$L__BB4_86:\n"
    "  setp.eq.f32   %p97, %f587, 0fFF800000;\n"
    "  mov.f32   %f740, 0f00000000;\n"
    "  @%p97 bra   $L__BB4_88;\n"
    "  sub.f32   %f607, %f587, %f585;\n"
    "  mov.f32   %f608, 0f3F000000;\n"
    "  mov.f32   %f609, 0f3BBB989D;\n"
    "  fma.rn.f32   %f610, %f607, %f609, %f608;\n"
    "  cvt.sat.f32.f32   %f611, %f610;\n"
    "  mov.f32   %f612, 0f4B400001;\n"
    "  mov.f32   %f613, 0f437C0000;\n"
    "  fma.rm.f32   %f614, %f611, %f613, %f612;\n"
    "  add.f32   %f615, %f614, 0fCB40007F;\n"
    "  neg.f32   %f616, %f615;\n"
    "  mov.f32   %f617, 0f3FB8AA3B;\n"
    "  fma.rn.f32   %f618, %f607, %f617, %f616;\n"
    "  mov.f32   %f619, 0f32A57060;\n"
    "  fma.rn.f32   %f620, %f607, %f619, %f618;\n"
    "  mov.b32   %r196, %f614;\n"
    "  shl.b32   %r197, %r196, 23;\n"
    "  mov.b32   %f621, %r197;\n"
    "  ex2.approx.ftz.f32   %f622, %f620;\n"
    "  mul.f32   %f623, %f622, %f621;\n"
    "  mov.b32   %f624, %r35;\n"
    "  mul.f32   %f740, %f623, %f624;\n"
    "$L__BB4_88:\n"
    "  add.f32   %f108, %f739, %f740;\n"
    "  setp.ne.s32   %p99, %r4, 0;\n"
    "  or.pred    %p100, %p99, %p53;\n"
    "  or.pred    %p102, %p44, %p100;\n"
    "  @%p102 bra   $L__BB4_96;\n"
    "  mov.f32   %f741, 0f7FFFFFFF;\n"
    "  @%p120 bra   $L__BB4_93;\n"
    "  setp.eq.s32   %p103, %r1, 0;\n"
    "  add.s64   %rd23, %rd92, %rd22;\n"
    "  @%p103 bra   $L__BB4_92;\n"
    "  bra.uni   $L__BB4_91;\n"
    "$L__BB4_92:\n"
    "  shl.b64   %rd67, %rd23, 2;\n"
    "  add.s64   %rd68, %rd2, %rd67;\n"
    "  ld.global.f32   %f741, [%rd68];\n"
    "  bra.uni   $L__BB4_93;\n"
    "$L__BB4_91:\n"
    "  shl.b64   %rd65, %rd23, 1;\n"
    "  add.s64   %rd66, %rd2, %rd65;\n"
    "  ld.global.u16   %r198, [%rd66];\n"
    "  shl.b32   %r199, %r198, 16;\n"
    "  mov.b32   %f741, %r199;\n"
    "$L__BB4_93:\n"
    "  mul.f32   %f626, %f108, 0f4B000000;\n"
    "  setp.lt.f32   %p104, %f108, 0f00800000;\n"
    "  selp.f32   %f112, %f626, %f108, %p104;\n"
    "  selp.f32   %f627, 0fC1B80000, 0f00000000, %p104;\n"
    "  mov.b32   %r200, %f112;\n"
    "  add.s32   %r201, %r200, -1059760811;\n"
    "  and.b32    %r202, %r201, -8388608;\n"
    "  sub.s32   %r203, %r200, %r202;\n"
    "  mov.b32   %f628, %r203;\n"
    "  cvt.rn.f32.s32   %f629, %r202;\n"
    "  mov.f32   %f630, 0f34000000;\n"
    "  fma.rn.f32   %f631, %f629, %f630, %f627;\n"
    "  add.f32   %f632, %f628, 0fBF800000;\n"
    "  mov.f32   %f633, 0f3E1039F6;\n"
    "  mov.f32   %f634, 0fBE055027;\n"
    "  fma.rn.f32   %f635, %f634, %f632, %f633;\n"
    "  mov.f32   %f636, 0fBDF8CDCC;\n"
    "  fma.rn.f32   %f637, %f635, %f632, %f636;\n"
    "  mov.f32   %f638, 0f3E0F2955;\n"
    "  fma.rn.f32   %f639, %f637, %f632, %f638;\n"
    "  mov.f32   %f640, 0fBE2AD8B9;\n"
    "  fma.rn.f32   %f641, %f639, %f632, %f640;\n"
    "  mov.f32   %f642, 0f3E4CED0B;\n"
    "  fma.rn.f32   %f643, %f641, %f632, %f642;\n"
    "  mov.f32   %f644, 0fBE7FFF22;\n"
    "  fma.rn.f32   %f645, %f643, %f632, %f644;\n"
    "  mov.f32   %f646, 0f3EAAAA78;\n"
    "  fma.rn.f32   %f647, %f645, %f632, %f646;\n"
    "  mov.f32   %f648, 0fBF000000;\n"
    "  fma.rn.f32   %f649, %f647, %f632, %f648;\n"
    "  mul.f32   %f650, %f632, %f649;\n"
    "  fma.rn.f32   %f651, %f650, %f632, %f632;\n"
    "  mov.f32   %f652, 0f3F317218;\n"
    "  fma.rn.f32   %f742, %f631, %f652, %f651;\n"
    "  setp.lt.u32   %p105, %r200, 2139095040;\n"
    "  @%p105 bra   $L__BB4_95;\n"
    "  mov.f32   %f653, 0f7F800000;\n"
    "  fma.rn.f32   %f742, %f112, %f653, %f653;\n"
    "$L__BB4_95:\n"
    "  setp.eq.f32   %p106, %f112, 0f00000000;\n"
    "  selp.f32   %f654, 0fFF800000, %f742, %p106;\n"
    "  add.f32   %f655, %f585, %f654;\n"
    "  sub.f32   %f656, %f655, %f741;\n"
    "  mul.f32   %f657, %f708, %f656;\n"
    "  atom.global.add.f32   %f658, [%rd4], %f657;\n"
    "$L__BB4_96:\n"
    "  bar.sync   0;\n"
    "  @%p1 bra   $L__BB4_114;\n"
    "  bra.uni   $L__BB4_97;\n"
    "$L__BB4_114:\n"
    "  mov.u32   %r212, %nctaid.x;\n"
    "  ld.param.u32   %r211, [alien_xf_xent_fwd_bwd_param_4];\n"
    "  cvt.u32.u64   %r210, %rd18;\n"
    "  add.s32   %r215, %r210, %r212;\n"
    "  setp.lt.s32   %p119, %r215, %r211;\n"
    "  @%p119 bra   $L__BB4_23;\n"
    "$L__BB4_115:\n"
    "  ret;\n"
    "$L__BB4_3:\n"
    "  mul.wide.s32   %rd5, %r5, 8;\n"
    "  mov.f32   %f706, 0f00000000;\n"
    "  mov.u32   %r213, %r4;\n"
    "$L__BB4_4:\n"
    "  .pragma \"nounroll\";\n"
    "  mul.wide.s32   %rd31, %r213, 8;\n"
    "  add.s64   %rd6, %rd3, %rd31;\n"
    "  ld.global.u64   %rd32, [%rd6];\n"
    "  setp.eq.s64   %p16, %rd32, %rd27;\n"
    "  selp.f32   %f122, 0f00000000, 0f3F800000, %p16;\n"
    "  add.f32   %f706, %f706, %f122;\n"
    "  add.s32   %r7, %r213, %r5;\n"
    "  setp.ge.s32   %p17, %r7, %r45;\n"
    "  @%p17 bra   $L__BB4_13;\n"
    "  add.s64   %rd7, %rd6, %rd5;\n"
    "  ld.global.u64   %rd33, [%rd7];\n"
    "  setp.eq.s64   %p18, %rd33, %rd27;\n"
    "  selp.f32   %f123, 0f00000000, 0f3F800000, %p18;\n"
    "  add.f32   %f706, %f706, %f123;\n"
    "  add.s32   %r8, %r7, %r5;\n"
    "  setp.ge.s32   %p19, %r8, %r45;\n"
    "  @%p19 bra   $L__BB4_13;\n"
    "  add.s64   %rd8, %rd7, %rd5;\n"
    "  ld.global.u64   %rd34, [%rd8];\n"
    "  setp.eq.s64   %p20, %rd34, %rd27;\n"
    "  selp.f32   %f124, 0f00000000, 0f3F800000, %p20;\n"
    "  add.f32   %f706, %f706, %f124;\n"
    "  add.s32   %r9, %r8, %r5;\n"
    "  setp.ge.s32   %p21, %r9, %r45;\n"
    "  @%p21 bra   $L__BB4_13;\n"
    "  add.s64   %rd35, %rd8, %rd5;\n"
    "  ld.global.u64   %rd36, [%rd35];\n"
    "  setp.eq.s64   %p22, %rd36, %rd27;\n"
    "  selp.f32   %f125, 0f00000000, 0f3F800000, %p22;\n"
    "  add.f32   %f706, %f706, %f125;\n"
    "  add.s32   %r213, %r9, %r5;\n"
    "  setp.lt.s32   %p23, %r213, %r45;\n"
    "  @%p23 bra   $L__BB4_4;\n"
    "  bra.uni   $L__BB4_13;\n"
    "}\n"
    ".visible .entry alien_xf_bias_act(\n"
    "  .param .u64 alien_xf_bias_act_param_0,\n"
    "  .param .u64 alien_xf_bias_act_param_1,\n"
    "  .param .u64 alien_xf_bias_act_param_2,\n"
    "  .param .u64 alien_xf_bias_act_param_3,\n"
    "  .param .u32 alien_xf_bias_act_param_4,\n"
    "  .param .u32 alien_xf_bias_act_param_5,\n"
    "  .param .u32 alien_xf_bias_act_param_6,\n"
    "  .param .u32 alien_xf_bias_act_param_7\n"
    ")\n"
    "{\n"
    "  .reg .pred   %p<35>;\n"
    "  .reg .b16   %rs<3>;\n"
    "  .reg .f32   %f<187>;\n"
    "  .reg .b32   %r<63>;\n"
    "  .reg .b64   %rd<42>;\n"
    "  ld.param.u64   %rd12, [alien_xf_bias_act_param_0];\n"
    "  ld.param.u64   %rd10, [alien_xf_bias_act_param_1];\n"
    "  ld.param.u64   %rd11, [alien_xf_bias_act_param_2];\n"
    "  ld.param.u64   %rd13, [alien_xf_bias_act_param_3];\n"
    "  ld.param.u32   %r9, [alien_xf_bias_act_param_4];\n"
    "  ld.param.u32   %r10, [alien_xf_bias_act_param_5];\n"
    "  ld.param.u32   %r11, [alien_xf_bias_act_param_6];\n"
    "  ld.param.u32   %r12, [alien_xf_bias_act_param_7];\n"
    "  cvta.to.global.u64   %rd1, %rd13;\n"
    "  cvta.to.global.u64   %rd2, %rd11;\n"
    "  cvta.to.global.u64   %rd3, %rd12;\n"
    "  cvta.to.global.u64   %rd4, %rd10;\n"
    "  mov.u32 %r13, %ctaid.x;\n"
    "  mov.u32 %r16, %ntid.x;\n"
    "  mov.u32 %r19, %tid.x;\n"
    "  mad.lo.s32   %r1, %r16, %r13, %r19;\n"
    "  setp.ge.s32   %p1, %r1, %r10;\n"
    "  @%p1 bra   $L__BB6_49;\n"
    "  setp.eq.s64   %p2, %rd10, 0;\n"
    "  mov.f32   %f178, 0f00000000;\n"
    "  @%p2 bra   $L__BB6_5;\n"
    "  cvt.s64.s32   %rd5, %r1;\n"
    "  and.b32    %r22, %r12, 2;\n"
    "  setp.eq.s32   %p3, %r22, 0;\n"
    "  @%p3 bra   $L__BB6_4;\n"
    "  bra.uni   $L__BB6_3;\n"
    "$L__BB6_4:\n"
    "  shl.b64   %rd16, %rd5, 2;\n"
    "  add.s64   %rd17, %rd4, %rd16;\n"
    "  ld.global.f32   %f178, [%rd17];\n"
    "  bra.uni   $L__BB6_5;\n"
    "$L__BB6_3:\n"
    "  shl.b64   %rd14, %rd5, 1;\n"
    "  add.s64   %rd15, %rd4, %rd14;\n"
    "  ld.global.u16   %r24, [%rd15];\n"
    "  shl.b32   %r23, %r24, 16;\n"
    "  mov.b32 %f178, %r23;\n"
    "$L__BB6_5:\n"
    "  mov.u32 %r61, %ctaid.y;\n"
    "  setp.ge.s32   %p4, %r61, %r9;\n"
    "  @%p4 bra   $L__BB6_49;\n"
    "  cvt.s64.s32   %rd6, %r10;\n"
    "  cvt.s64.s32   %rd7, %r1;\n"
    "  and.b32    %r28, %r12, 1;\n"
    "  setp.eq.b32   %p5, %r28, 1;\n"
    "  mov.pred   %p6, 0;\n"
    "  xor.pred    %p7, %p5, %p6;\n"
    "  not.pred   %p8, %p7;\n"
    "  and.b32    %r3, %r12, 8;\n"
    "  and.b32    %r4, %r12, 4;\n"
    "  @%p8 bra   $L__BB6_28;\n"
    "  bra.uni   $L__BB6_7;\n"
    "$L__BB6_28:\n"
    "  mov.u32 %r59, %nctaid.y;\n"
    "$L__BB6_29:\n"
    "  cvt.s64.s32   %rd30, %r61;\n"
    "  mul.lo.s64   %rd31, %rd30, %rd6;\n"
    "  add.s64   %rd9, %rd31, %rd7;\n"
    "  shl.b64   %rd32, %rd9, 2;\n"
    "  add.s64   %rd33, %rd3, %rd32;\n"
    "  ld.global.f32   %f107, [%rd33];\n"
    "  add.f32   %f184, %f178, %f107;\n"
    "  setp.gt.s32   %p22, %r11, 2;\n"
    "  @%p22 bra   $L__BB6_33;\n"
    "  setp.eq.s32   %p25, %r11, 1;\n"
    "  @%p25 bra   $L__BB6_37;\n"
    "  setp.eq.s32   %p26, %r11, 2;\n"
    "  @%p26 bra   $L__BB6_32;\n"
    "  bra.uni   $L__BB6_40;\n"
    "$L__BB6_32:\n"
    "  mul.f32   %f125, %f184, %f184;\n"
    "  mul.f32   %f126, %f184, %f125;\n"
    "  fma.rn.f32   %f127, %f126, 0f3D372713, %f184;\n"
    "  mul.f32   %f128, %f127, 0f3F4C422A;\n"
    "  abs.f32   %f129, %f128;\n"
    "  mul.f32   %f130, %f129, 0f4038AA3B;\n"
    "  ex2.approx.ftz.f32   %f131, %f130;\n"
    "  add.f32   %f132, %f131, 0f3F800000;\n"
    "  mov.f32   %f133, 0f3F800000;\n"
    "  rcp.approx.ftz.f32   %f134, %f132;\n"
    "  mov.f32   %f135, 0fC0000000;\n"
    "  fma.rn.f32   %f136, %f134, %f135, %f133;\n"
    "  setp.ge.f32   %p27, %f129, 0f41102CB4;\n"
    "  selp.f32   %f137, 0f3F800000, %f136, %p27;\n"
    "  mov.b32   %r48, %f137;\n"
    "  mov.b32   %r49, %f128;\n"
    "  and.b32    %r50, %r49, -2147483648;\n"
    "  or.b32    %r51, %r50, %r48;\n"
    "  mov.b32   %f138, %r51;\n"
    "  mul.f32   %f139, %f128, %f128;\n"
    "  mov.f32   %f140, 0fBD563CAE;\n"
    "  mov.f32   %f141, 0f3C80F082;\n"
    "  fma.rn.f32   %f142, %f141, %f139, %f140;\n"
    "  mov.f32   %f143, 0f3E085941;\n"
    "  fma.rn.f32   %f144, %f142, %f139, %f143;\n"
    "  mov.f32   %f145, 0fBEAAA9ED;\n"
    "  fma.rn.f32   %f146, %f144, %f139, %f145;\n"
    "  mov.f32   %f147, 0f00000000;\n"
    "  fma.rn.f32   %f148, %f146, %f139, %f147;\n"
    "  fma.rn.f32   %f149, %f148, %f128, %f128;\n"
    "  setp.ge.f32   %p28, %f129, 0f3F19999A;\n"
    "  selp.f32   %f150, %f138, %f149, %p28;\n"
    "  add.f32   %f151, %f150, 0f3F800000;\n"
    "  mul.f32   %f152, %f184, 0f3F000000;\n"
    "  mul.f32   %f184, %f152, %f151;\n"
    "  bra.uni   $L__BB6_40;\n"
    "$L__BB6_33:\n"
    "  setp.eq.s32   %p23, %r11, 3;\n"
    "  @%p23 bra   $L__BB6_36;\n"
    "  setp.ne.s32   %p24, %r11, 4;\n"
    "  @%p24 bra   $L__BB6_40;\n"
    "  max.f32   %f184, %f184, 0f00000000;\n"
    "  bra.uni   $L__BB6_40;\n"
    "$L__BB6_37:\n"
    "  mul.f32   %f23, %f184, 0f3F3504F3;\n"
    "  abs.f32   %f153, %f23;\n"
    "  setp.ltu.f32   %p29, %f153, 0f3F8060FE;\n"
    "  setp.ge.f32   %p30, %f153, 0f3F8060FE;\n"
    "  mul.f32   %f154, %f23, %f23;\n"
    "  selp.f32   %f155, %f153, %f154, %p30;\n"
    "  selp.f32   %f156, 0f38EB4C3A, 0f38B1E96A, %p30;\n"
    "  selp.f32   %f157, 0fBAAE005B, 0fBA574D20, %p30;\n"
    "  fma.rn.f32   %f158, %f156, %f155, %f157;\n"
    "  selp.f32   %f159, 0f3C09919F, 0f3BAAD5EA, %p30;\n"
    "  fma.rn.f32   %f160, %f158, %f155, %f159;\n"
    "  selp.f32   %f161, 0fBD24D99A, 0fBCDC1BE7, %p30;\n"
    "  fma.rn.f32   %f162, %f160, %f155, %f161;\n"
    "  selp.f32   %f163, 0f3E235519, 0f3DE718AF, %p30;\n"
    "  fma.rn.f32   %f164, %f162, %f155, %f163;\n"
    "  selp.f32   %f165, 0f3F69B4F9, 0fBEC093AC, %p30;\n"
    "  fma.rn.f32   %f166, %f164, %f155, %f165;\n"
    "  selp.f32   %f167, 0f3F210A14, 0f3E0375D3, %p30;\n"
    "  fma.rn.f32   %f168, %f166, %f155, %f167;\n"
    "  neg.f32   %f169, %f153;\n"
    "  selp.f32   %f170, %f169, %f23, %p30;\n"
    "  fma.rn.f32   %f183, %f168, %f170, %f170;\n"
    "  @%p29 bra   $L__BB6_39;\n"
    "  ex2.approx.ftz.f32   %f171, %f183;\n"
    "  mov.f32   %f172, 0f3F800000;\n"
    "  sub.f32   %f173, %f172, %f171;\n"
    "  mov.b32   %r52, %f173;\n"
    "  mov.b32   %r53, %f23;\n"
    "  and.b32    %r54, %r53, -2147483648;\n"
    "  or.b32    %r55, %r54, %r52;\n"
    "  mov.b32   %f183, %r55;\n"
    "$L__BB6_39:\n"
    "  add.f32   %f174, %f183, 0f3F800000;\n"
    "  mul.f32   %f175, %f184, 0f3F000000;\n"
    "  mul.f32   %f184, %f175, %f174;\n"
    "  bra.uni   $L__BB6_40;\n"
    "$L__BB6_36:\n"
    "  neg.f32   %f108, %f184;\n"
    "  mov.f32   %f109, 0f3F000000;\n"
    "  mov.f32   %f110, 0f3BBB989D;\n"
    "  fma.rn.f32   %f111, %f108, %f110, %f109;\n"
    "  cvt.sat.f32.f32   %f112, %f111;\n"
    "  mov.f32   %f113, 0f4B400001;\n"
    "  mov.f32   %f114, 0f437C0000;\n"
    "  fma.rm.f32   %f115, %f112, %f114, %f113;\n"
    "  add.f32   %f116, %f115, 0fCB40007F;\n"
    "  neg.f32   %f117, %f116;\n"
    "  mov.f32   %f118, 0f3FB8AA3B;\n"
    "  fma.rn.f32   %f119, %f108, %f118, %f117;\n"
    "  mov.f32   %f120, 0f32A57060;\n"
    "  fma.rn.f32   %f121, %f108, %f120, %f119;\n"
    "  mov.b32   %r46, %f115;\n"
    "  shl.b32   %r47, %r46, 23;\n"
    "  mov.b32   %f122, %r47;\n"
    "  ex2.approx.ftz.f32   %f123, %f121;\n"
    "  fma.rn.f32   %f124, %f123, %f122, 0f3F800000;\n"
    "  div.rn.f32   %f184, %f184, %f124;\n"
    "$L__BB6_40:\n"
    "  setp.eq.s64   %p31, %rd11, 0;\n"
    "  @%p31 bra   $L__BB6_45;\n"
    "  setp.eq.s32   %p32, %r4, 0;\n"
    "  @%p32 bra   $L__BB6_43;\n"
    "  bra.uni   $L__BB6_42;\n"
    "$L__BB6_43:\n"
    "  add.s64   %rd37, %rd2, %rd32;\n"
    "  ld.global.f32   %f185, [%rd37];\n"
    "  bra.uni   $L__BB6_44;\n"
    "$L__BB6_42:\n"
    "  shl.b64   %rd34, %rd9, 1;\n"
    "  add.s64   %rd35, %rd2, %rd34;\n"
    "  ld.global.u16   %r57, [%rd35];\n"
    "  shl.b32   %r56, %r57, 16;\n"
    "  mov.b32 %f185, %r56;\n"
    "$L__BB6_44:\n"
    "  add.f32   %f184, %f184, %f185;\n"
    "$L__BB6_45:\n"
    "  setp.eq.s32   %p33, %r3, 0;\n"
    "  @%p33 bra   $L__BB6_47;\n"
    "  bra.uni   $L__BB6_46;\n"
    "$L__BB6_47:\n"
    "  add.s64   %rd41, %rd1, %rd32;\n"
    "  st.global.f32   [%rd41], %f184;\n"
    "  bra.uni   $L__BB6_48;\n"
    "$L__BB6_46:\n"
    "  cvt.rn.bf16.f32 %rs2, %f184;\n"
    "  shl.b64   %rd38, %rd9, 1;\n"
    "  add.s64   %rd39, %rd1, %rd38;\n"
    "  st.global.u16   [%rd39], %rs2;\n"
    "$L__BB6_48:\n"
    "  add.s32   %r61, %r59, %r61;\n"
    "  setp.lt.s32   %p34, %r61, %r9;\n"
    "  @%p34 bra   $L__BB6_29;\n"
    "  bra.uni   $L__BB6_49;\n"
    "$L__BB6_7:\n"
    "  mov.u32 %r44, %nctaid.y;\n"
    "$L__BB6_8:\n"
    "  cvt.s64.s32   %rd18, %r61;\n"
    "  mul.lo.s64   %rd19, %rd18, %rd6;\n"
    "  add.s64   %rd8, %rd19, %rd7;\n"
    "  shl.b64   %rd20, %rd8, 1;\n"
    "  add.s64   %rd21, %rd3, %rd20;\n"
    "  ld.global.u16   %r30, [%rd21];\n"
    "  shl.b32   %r29, %r30, 16;\n"
    "  mov.b32 %f36, %r29;\n"
    "  add.f32   %f180, %f178, %f36;\n"
    "  setp.gt.s32   %p9, %r11, 2;\n"
    "  @%p9 bra   $L__BB6_12;\n"
    "  setp.eq.s32   %p12, %r11, 1;\n"
    "  @%p12 bra   $L__BB6_16;\n"
    "  setp.eq.s32   %p13, %r11, 2;\n"
    "  @%p13 bra   $L__BB6_11;\n"
    "  bra.uni   $L__BB6_19;\n"
    "$L__BB6_11:\n"
    "  mul.f32   %f54, %f180, %f180;\n"
    "  mul.f32   %f55, %f180, %f54;\n"
    "  fma.rn.f32   %f56, %f55, 0f3D372713, %f180;\n"
    "  mul.f32   %f57, %f56, 0f3F4C422A;\n"
    "  abs.f32   %f58, %f57;\n"
    "  mul.f32   %f59, %f58, 0f4038AA3B;\n"
    "  ex2.approx.ftz.f32   %f60, %f59;\n"
    "  add.f32   %f61, %f60, 0f3F800000;\n"
    "  mov.f32   %f62, 0f3F800000;\n"
    "  rcp.approx.ftz.f32   %f63, %f61;\n"
    "  mov.f32   %f64, 0fC0000000;\n"
    "  fma.rn.f32   %f65, %f63, %f64, %f62;\n"
    "  setp.ge.f32   %p14, %f58, 0f41102CB4;\n"
    "  selp.f32   %f66, 0f3F800000, %f65, %p14;\n"
    "  mov.b32   %r33, %f66;\n"
    "  mov.b32   %r34, %f57;\n"
    "  and.b32    %r35, %r34, -2147483648;\n"
    "  or.b32    %r36, %r35, %r33;\n"
    "  mov.b32   %f67, %r36;\n"
    "  mul.f32   %f68, %f57, %f57;\n"
    "  mov.f32   %f69, 0fBD563CAE;\n"
    "  mov.f32   %f70, 0f3C80F082;\n"
    "  fma.rn.f32   %f71, %f70, %f68, %f69;\n"
    "  mov.f32   %f72, 0f3E085941;\n"
    "  fma.rn.f32   %f73, %f71, %f68, %f72;\n"
    "  mov.f32   %f74, 0fBEAAA9ED;\n"
    "  fma.rn.f32   %f75, %f73, %f68, %f74;\n"
    "  mov.f32   %f76, 0f00000000;\n"
    "  fma.rn.f32   %f77, %f75, %f68, %f76;\n"
    "  fma.rn.f32   %f78, %f77, %f57, %f57;\n"
    "  setp.ge.f32   %p15, %f58, 0f3F19999A;\n"
    "  selp.f32   %f79, %f67, %f78, %p15;\n"
    "  add.f32   %f80, %f79, 0f3F800000;\n"
    "  mul.f32   %f81, %f180, 0f3F000000;\n"
    "  mul.f32   %f180, %f81, %f80;\n"
    "  bra.uni   $L__BB6_19;\n"
    "$L__BB6_12:\n"
    "  setp.eq.s32   %p10, %r11, 3;\n"
    "  @%p10 bra   $L__BB6_15;\n"
    "  setp.ne.s32   %p11, %r11, 4;\n"
    "  @%p11 bra   $L__BB6_19;\n"
    "  max.f32   %f180, %f180, 0f00000000;\n"
    "  bra.uni   $L__BB6_19;\n"
    "$L__BB6_16:\n"
    "  mul.f32   %f8, %f180, 0f3F3504F3;\n"
    "  abs.f32   %f82, %f8;\n"
    "  setp.ltu.f32   %p16, %f82, 0f3F8060FE;\n"
    "  setp.ge.f32   %p17, %f82, 0f3F8060FE;\n"
    "  mul.f32   %f83, %f8, %f8;\n"
    "  selp.f32   %f84, %f82, %f83, %p17;\n"
    "  selp.f32   %f85, 0f38EB4C3A, 0f38B1E96A, %p17;\n"
    "  selp.f32   %f86, 0fBAAE005B, 0fBA574D20, %p17;\n"
    "  fma.rn.f32   %f87, %f85, %f84, %f86;\n"
    "  selp.f32   %f88, 0f3C09919F, 0f3BAAD5EA, %p17;\n"
    "  fma.rn.f32   %f89, %f87, %f84, %f88;\n"
    "  selp.f32   %f90, 0fBD24D99A, 0fBCDC1BE7, %p17;\n"
    "  fma.rn.f32   %f91, %f89, %f84, %f90;\n"
    "  selp.f32   %f92, 0f3E235519, 0f3DE718AF, %p17;\n"
    "  fma.rn.f32   %f93, %f91, %f84, %f92;\n"
    "  selp.f32   %f94, 0f3F69B4F9, 0fBEC093AC, %p17;\n"
    "  fma.rn.f32   %f95, %f93, %f84, %f94;\n"
    "  selp.f32   %f96, 0f3F210A14, 0f3E0375D3, %p17;\n"
    "  fma.rn.f32   %f97, %f95, %f84, %f96;\n"
    "  neg.f32   %f98, %f82;\n"
    "  selp.f32   %f99, %f98, %f8, %p17;\n"
    "  fma.rn.f32   %f179, %f97, %f99, %f99;\n"
    "  @%p16 bra   $L__BB6_18;\n"
    "  ex2.approx.ftz.f32   %f100, %f179;\n"
    "  mov.f32   %f101, 0f3F800000;\n"
    "  sub.f32   %f102, %f101, %f100;\n"
    "  mov.b32   %r37, %f102;\n"
    "  mov.b32   %r38, %f8;\n"
    "  and.b32    %r39, %r38, -2147483648;\n"
    "  or.b32    %r40, %r39, %r37;\n"
    "  mov.b32   %f179, %r40;\n"
    "$L__BB6_18:\n"
    "  add.f32   %f103, %f179, 0f3F800000;\n"
    "  mul.f32   %f104, %f180, 0f3F000000;\n"
    "  mul.f32   %f180, %f104, %f103;\n"
    "  bra.uni   $L__BB6_19;\n"
    "$L__BB6_15:\n"
    "  neg.f32   %f37, %f180;\n"
    "  mov.f32   %f38, 0f3F000000;\n"
    "  mov.f32   %f39, 0f3BBB989D;\n"
    "  fma.rn.f32   %f40, %f37, %f39, %f38;\n"
    "  cvt.sat.f32.f32   %f41, %f40;\n"
    "  mov.f32   %f42, 0f4B400001;\n"
    "  mov.f32   %f43, 0f437C0000;\n"
    "  fma.rm.f32   %f44, %f41, %f43, %f42;\n"
    "  add.f32   %f45, %f44, 0fCB40007F;\n"
    "  neg.f32   %f46, %f45;\n"
    "  mov.f32   %f47, 0f3FB8AA3B;\n"
    "  fma.rn.f32   %f48, %f37, %f47, %f46;\n"
    "  mov.f32   %f49, 0f32A57060;\n"
    "  fma.rn.f32   %f50, %f37, %f49, %f48;\n"
    "  mov.b32   %r31, %f44;\n"
    "  shl.b32   %r32, %r31, 23;\n"
    "  mov.b32   %f51, %r32;\n"
    "  ex2.approx.ftz.f32   %f52, %f50;\n"
    "  fma.rn.f32   %f53, %f52, %f51, 0f3F800000;\n"
    "  div.rn.f32   %f180, %f180, %f53;\n"
    "$L__BB6_19:\n"
    "  setp.eq.s64   %p18, %rd11, 0;\n"
    "  @%p18 bra   $L__BB6_24;\n"
    "  setp.eq.s32   %p19, %r4, 0;\n"
    "  @%p19 bra   $L__BB6_22;\n"
    "  bra.uni   $L__BB6_21;\n"
    "$L__BB6_22:\n"
    "  shl.b64   %rd24, %rd8, 2;\n"
    "  add.s64   %rd25, %rd2, %rd24;\n"
    "  ld.global.f32   %f181, [%rd25];\n"
    "  bra.uni   $L__BB6_23;\n"
    "$L__BB6_21:\n"
    "  add.s64   %rd23, %rd2, %rd20;\n"
    "  ld.global.u16   %r42, [%rd23];\n"
    "  shl.b32   %r41, %r42, 16;\n"
    "  mov.b32 %f181, %r41;\n"
    "$L__BB6_23:\n"
    "  add.f32   %f180, %f180, %f181;\n"
    "$L__BB6_24:\n"
    "  setp.eq.s32   %p20, %r3, 0;\n"
    "  @%p20 bra   $L__BB6_26;\n"
    "  bra.uni   $L__BB6_25;\n"
    "$L__BB6_26:\n"
    "  shl.b64   %rd28, %rd8, 2;\n"
    "  add.s64   %rd29, %rd1, %rd28;\n"
    "  st.global.f32   [%rd29], %f180;\n"
    "  bra.uni   $L__BB6_27;\n"
    "$L__BB6_25:\n"
    "  cvt.rn.bf16.f32 %rs1, %f180;\n"
    "  add.s64   %rd27, %rd1, %rd20;\n"
    "  st.global.u16   [%rd27], %rs1;\n"
    "$L__BB6_27:\n"
    "  add.s32   %r61, %r44, %r61;\n"
    "  setp.lt.s32   %p21, %r61, %r9;\n"
    "  @%p21 bra   $L__BB6_8;\n"
    "$L__BB6_49:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry alien_xf_act_bwd(\n"
    "  .param .u64 alien_xf_act_bwd_param_0,\n"
    "  .param .u64 alien_xf_act_bwd_param_1,\n"
    "  .param .u64 alien_xf_act_bwd_param_2,\n"
    "  .param .u64 alien_xf_act_bwd_param_3,\n"
    "  .param .u64 alien_xf_act_bwd_param_4,\n"
    "  .param .u32 alien_xf_act_bwd_param_5,\n"
    "  .param .u32 alien_xf_act_bwd_param_6,\n"
    "  .param .u32 alien_xf_act_bwd_param_7,\n"
    "  .param .u32 alien_xf_act_bwd_param_8\n"
    ")\n"
    "{\n"
    "  .reg .pred   %p<21>;\n"
    "  .reg .b16   %rs<2>;\n"
    "  .reg .f32   %f<138>;\n"
    "  .reg .b32   %r<47>;\n"
    "  .reg .b64   %rd<34>;\n"
    "  ld.param.u64   %rd12, [alien_xf_act_bwd_param_0];\n"
    "  ld.param.u64   %rd9, [alien_xf_act_bwd_param_1];\n"
    "  ld.param.u64   %rd13, [alien_xf_act_bwd_param_2];\n"
    "  ld.param.u64   %rd10, [alien_xf_act_bwd_param_3];\n"
    "  ld.param.u64   %rd11, [alien_xf_act_bwd_param_4];\n"
    "  ld.param.u32   %r8, [alien_xf_act_bwd_param_5];\n"
    "  ld.param.u32   %r9, [alien_xf_act_bwd_param_6];\n"
    "  ld.param.u32   %r10, [alien_xf_act_bwd_param_7];\n"
    "  ld.param.u32   %r11, [alien_xf_act_bwd_param_8];\n"
    "  cvta.to.global.u64   %rd1, %rd10;\n"
    "  cvta.to.global.u64   %rd2, %rd12;\n"
    "  cvta.to.global.u64   %rd3, %rd13;\n"
    "  cvta.to.global.u64   %rd4, %rd9;\n"
    "  mov.u32 %r12, %ctaid.x;\n"
    "  mov.u32 %r15, %ntid.x;\n"
    "  mov.u32 %r18, %tid.x;\n"
    "  mad.lo.s32   %r1, %r15, %r12, %r18;\n"
    "  setp.ge.s32   %p1, %r1, %r9;\n"
    "  @%p1 bra   $L__BB7_31;\n"
    "  setp.eq.s64   %p2, %rd9, 0;\n"
    "  mov.f32   %f137, 0f00000000;\n"
    "  mov.f32   %f131, %f137;\n"
    "  @%p2 bra   $L__BB7_5;\n"
    "  cvt.s64.s32   %rd5, %r1;\n"
    "  and.b32    %r21, %r11, 2;\n"
    "  setp.eq.s32   %p3, %r21, 0;\n"
    "  @%p3 bra   $L__BB7_4;\n"
    "  bra.uni   $L__BB7_3;\n"
    "$L__BB7_4:\n"
    "  shl.b64   %rd16, %rd5, 2;\n"
    "  add.s64   %rd17, %rd4, %rd16;\n"
    "  ld.global.f32   %f131, [%rd17];\n"
    "  bra.uni   $L__BB7_5;\n"
    "$L__BB7_3:\n"
    "  shl.b64   %rd14, %rd5, 1;\n"
    "  add.s64   %rd15, %rd4, %rd14;\n"
    "  ld.global.u16   %r23, [%rd15];\n"
    "  shl.b32   %r22, %r23, 16;\n"
    "  mov.b32 %f131, %r22;\n"
    "$L__BB7_5:\n"
    "  mov.u32 %r46, %ctaid.y;\n"
    "  setp.ge.s32   %p4, %r46, %r8;\n"
    "  @%p4 bra   $L__BB7_29;\n"
    "  cvt.s64.s32   %rd6, %r9;\n"
    "  cvt.s64.s32   %rd7, %r1;\n"
    "  and.b32    %r3, %r11, 4;\n"
    "  and.b32    %r4, %r11, 1;\n"
    "  and.b32    %r5, %r11, 8;\n"
    "  mov.f32   %f137, 0f00000000;\n"
    "  mov.u32 %r44, %nctaid.y;\n"
    "$L__BB7_7:\n"
    "  cvt.s64.s32   %rd18, %r46;\n"
    "  mul.lo.s64   %rd19, %rd18, %rd6;\n"
    "  add.s64   %rd8, %rd19, %rd7;\n"
    "  setp.eq.s32   %p5, %r3, 0;\n"
    "  @%p5 bra   $L__BB7_9;\n"
    "  bra.uni   $L__BB7_8;\n"
    "$L__BB7_9:\n"
    "  shl.b64   %rd22, %rd8, 2;\n"
    "  add.s64   %rd23, %rd3, %rd22;\n"
    "  ld.global.f32   %f133, [%rd23];\n"
    "  bra.uni   $L__BB7_10;\n"
    "$L__BB7_8:\n"
    "  shl.b64   %rd20, %rd8, 1;\n"
    "  add.s64   %rd21, %rd3, %rd20;\n"
    "  ld.global.u16   %r28, [%rd21];\n"
    "  shl.b32   %r27, %r28, 16;\n"
    "  mov.b32 %f133, %r27;\n"
    "$L__BB7_10:\n"
    "  setp.eq.s32   %p6, %r4, 0;\n"
    "  @%p6 bra   $L__BB7_12;\n"
    "  bra.uni   $L__BB7_11;\n"
    "$L__BB7_12:\n"
    "  shl.b64   %rd26, %rd8, 2;\n"
    "  add.s64   %rd27, %rd2, %rd26;\n"
    "  ld.global.f32   %f134, [%rd27];\n"
    "  bra.uni   $L__BB7_13;\n"
    "$L__BB7_11:\n"
    "  shl.b64   %rd24, %rd8, 1;\n"
    "  add.s64   %rd25, %rd2, %rd24;\n"
    "  ld.global.u16   %r30, [%rd25];\n"
    "  shl.b32   %r29, %r30, 16;\n"
    "  mov.b32 %f134, %r29;\n"
    "$L__BB7_13:\n"
    "  add.f32   %f11, %f131, %f134;\n"
    "  mov.f32   %f136, 0f3F800000;\n"
    "  setp.gt.s32   %p7, %r10, 2;\n"
    "  @%p7 bra   $L__BB7_17;\n"
    "  setp.eq.s32   %p10, %r10, 1;\n"
    "  @%p10 bra   $L__BB7_21;\n"
    "  setp.eq.s32   %p11, %r10, 2;\n"
    "  @%p11 bra   $L__BB7_16;\n"
    "  bra.uni   $L__BB7_24;\n"
    "$L__BB7_16:\n"
    "  mul.f32   %f52, %f11, %f11;\n"
    "  mul.f32   %f53, %f11, %f52;\n"
    "  fma.rn.f32   %f54, %f53, 0f3D372713, %f11;\n"
    "  mul.f32   %f55, %f54, 0f3F4C422A;\n"
    "  abs.f32   %f56, %f55;\n"
    "  mul.f32   %f57, %f56, 0f4038AA3B;\n"
    "  ex2.approx.ftz.f32   %f58, %f57;\n"
    "  add.f32   %f59, %f58, 0f3F800000;\n"
    "  mov.f32   %f60, 0f3F800000;\n"
    "  rcp.approx.ftz.f32   %f61, %f59;\n"
    "  mov.f32   %f62, 0fC0000000;\n"
    "  fma.rn.f32   %f63, %f61, %f62, %f60;\n"
    "  setp.ge.f32   %p13, %f56, 0f41102CB4;\n"
    "  selp.f32   %f64, 0f3F800000, %f63, %p13;\n"
    "  mov.b32   %r33, %f64;\n"
    "  mov.b32   %r34, %f55;\n"
    "  and.b32    %r35, %r34, -2147483648;\n"
    "  or.b32    %r36, %r35, %r33;\n"
    "  mov.b32   %f65, %r36;\n"
    "  mul.f32   %f66, %f55, %f55;\n"
    "  mov.f32   %f67, 0fBD563CAE;\n"
    "  mov.f32   %f68, 0f3C80F082;\n"
    "  fma.rn.f32   %f69, %f68, %f66, %f67;\n"
    "  mov.f32   %f70, 0f3E085941;\n"
    "  fma.rn.f32   %f71, %f69, %f66, %f70;\n"
    "  mov.f32   %f72, 0fBEAAA9ED;\n"
    "  fma.rn.f32   %f73, %f71, %f66, %f72;\n"
    "  mov.f32   %f74, 0f00000000;\n"
    "  fma.rn.f32   %f75, %f73, %f66, %f74;\n"
    "  fma.rn.f32   %f76, %f75, %f55, %f55;\n"
    "  setp.ge.f32   %p14, %f56, 0f3F19999A;\n"
    "  selp.f32   %f77, %f65, %f76, %p14;\n"
    "  add.f32   %f78, %f77, 0f3F800000;\n"
    "  mul.f32   %f79, %f77, %f77;\n"
    "  sub.f32   %f80, %f60, %f79;\n"
    "  fma.rn.f32   %f81, %f52, 0f3E095D4E, 0f3F800000;\n"
    "  mul.f32   %f82, %f81, 0f3F4C422A;\n"
    "  mul.f32   %f83, %f11, 0f3F000000;\n"
    "  mul.f32   %f84, %f83, %f80;\n"
    "  mul.f32   %f85, %f82, %f84;\n"
    "  fma.rn.f32   %f136, %f78, 0f3F000000, %f85;\n"
    "  bra.uni   $L__BB7_24;\n"
    "$L__BB7_17:\n"
    "  setp.eq.s32   %p8, %r10, 3;\n"
    "  @%p8 bra   $L__BB7_20;\n"
    "  setp.ne.s32   %p9, %r10, 4;\n"
    "  @%p9 bra   $L__BB7_24;\n"
    "  setp.gt.f32   %p12, %f11, 0f00000000;\n"
    "  selp.f32   %f136, 0f3F800000, 0f00000000, %p12;\n"
    "  bra.uni   $L__BB7_24;\n"
    "$L__BB7_21:\n"
    "  mul.f32   %f15, %f11, 0f3F3504F3;\n"
    "  abs.f32   %f86, %f15;\n"
    "  setp.ltu.f32   %p15, %f86, 0f3F8060FE;\n"
    "  setp.ge.f32   %p16, %f86, 0f3F8060FE;\n"
    "  mul.f32   %f87, %f15, %f15;\n"
    "  selp.f32   %f88, %f86, %f87, %p16;\n"
    "  selp.f32   %f89, 0f38EB4C3A, 0f38B1E96A, %p16;\n"
    "  selp.f32   %f90, 0fBAAE005B, 0fBA574D20, %p16;\n"
    "  fma.rn.f32   %f91, %f89, %f88, %f90;\n"
    "  selp.f32   %f92, 0f3C09919F, 0f3BAAD5EA, %p16;\n"
    "  fma.rn.f32   %f93, %f91, %f88, %f92;\n"
    "  selp.f32   %f94, 0fBD24D99A, 0fBCDC1BE7, %p16;\n"
    "  fma.rn.f32   %f95, %f93, %f88, %f94;\n"
    "  selp.f32   %f96, 0f3E235519, 0f3DE718AF, %p16;\n"
    "  fma.rn.f32   %f97, %f95, %f88, %f96;\n"
    "  selp.f32   %f98, 0f3F69B4F9, 0fBEC093AC, %p16;\n"
    "  fma.rn.f32   %f99, %f97, %f88, %f98;\n"
    "  selp.f32   %f100, 0f3F210A14, 0f3E0375D3, %p16;\n"
    "  fma.rn.f32   %f101, %f99, %f88, %f100;\n"
    "  neg.f32   %f102, %f86;\n"
    "  selp.f32   %f103, %f102, %f15, %p16;\n"
    "  fma.rn.f32   %f135, %f101, %f103, %f103;\n"
    "  @%p15 bra   $L__BB7_23;\n"
    "  ex2.approx.ftz.f32   %f104, %f135;\n"
    "  mov.f32   %f105, 0f3F800000;\n"
    "  sub.f32   %f106, %f105, %f104;\n"
    "  mov.b32   %r37, %f106;\n"
    "  mov.b32   %r38, %f15;\n"
    "  and.b32    %r39, %r38, -2147483648;\n"
    "  or.b32    %r40, %r39, %r37;\n"
    "  mov.b32   %f135, %r40;\n"
    "$L__BB7_23:\n"
    "  add.f32   %f107, %f135, 0f3F800000;\n"
    "  mov.f32   %f108, 0f3F000000;\n"
    "  mul.f32   %f109, %f11, 0fBF000000;\n"
    "  mul.f32   %f110, %f11, %f109;\n"
    "  mov.f32   %f111, 0f3BBB989D;\n"
    "  fma.rn.f32   %f112, %f110, %f111, %f108;\n"
    "  cvt.sat.f32.f32   %f113, %f112;\n"
    "  mov.f32   %f114, 0f4B400001;\n"
    "  mov.f32   %f115, 0f437C0000;\n"
    "  fma.rm.f32   %f116, %f113, %f115, %f114;\n"
    "  add.f32   %f117, %f116, 0fCB40007F;\n"
    "  neg.f32   %f118, %f117;\n"
    "  mov.f32   %f119, 0f3FB8AA3B;\n"
    "  fma.rn.f32   %f120, %f110, %f119, %f118;\n"
    "  mov.f32   %f121, 0f32A57060;\n"
    "  fma.rn.f32   %f122, %f110, %f121, %f120;\n"
    "  mov.b32   %r41, %f116;\n"
    "  shl.b32   %r42, %r41, 23;\n"
    "  mov.b32   %f123, %r42;\n"
    "  ex2.approx.ftz.f32   %f124, %f122;\n"
    "  mul.f32   %f125, %f124, %f123;\n"
    "  mul.f32   %f126, %f125, 0f3ECC422A;\n"
    "  mul.f32   %f127, %f11, %f126;\n"
    "  fma.rn.f32   %f136, %f107, 0f3F000000, %f127;\n"
    "  bra.uni   $L__BB7_24;\n"
    "$L__BB7_20:\n"
    "  neg.f32   %f31, %f11;\n"
    "  mov.f32   %f32, 0f3F000000;\n"
    "  mov.f32   %f33, 0f3BBB989D;\n"
    "  fma.rn.f32   %f34, %f31, %f33, %f32;\n"
    "  cvt.sat.f32.f32   %f35, %f34;\n"
    "  mov.f32   %f36, 0f4B400001;\n"
    "  mov.f32   %f37, 0f437C0000;\n"
    "  fma.rm.f32   %f38, %f35, %f37, %f36;\n"
    "  add.f32   %f39, %f38, 0fCB40007F;\n"
    "  neg.f32   %f40, %f39;\n"
    "  mov.f32   %f41, 0f3FB8AA3B;\n"
    "  fma.rn.f32   %f42, %f31, %f41, %f40;\n"
    "  mov.f32   %f43, 0f32A57060;\n"
    "  fma.rn.f32   %f44, %f31, %f43, %f42;\n"
    "  mov.b32   %r31, %f38;\n"
    "  shl.b32   %r32, %r31, 23;\n"
    "  mov.b32   %f45, %r32;\n"
    "  ex2.approx.ftz.f32   %f46, %f44;\n"
    "  fma.rn.f32   %f47, %f46, %f45, 0f3F800000;\n"
    "  mov.f32   %f48, 0f3F800000;\n"
    "  rcp.rn.f32   %f49, %f47;\n"
    "  sub.f32   %f50, %f48, %f49;\n"
    "  fma.rn.f32   %f51, %f11, %f50, 0f3F800000;\n"
    "  mul.f32   %f136, %f49, %f51;\n"
    "$L__BB7_24:\n"
    "  mul.f32   %f21, %f133, %f136;\n"
    "  add.f32   %f137, %f137, %f21;\n"
    "  setp.eq.s64   %p17, %rd10, 0;\n"
    "  @%p17 bra   $L__BB7_28;\n"
    "  setp.eq.s32   %p18, %r5, 0;\n"
    "  @%p18 bra   $L__BB7_27;\n"
    "  bra.uni   $L__BB7_26;\n"
    "$L__BB7_27:\n"
    "  shl.b64   %rd30, %rd8, 2;\n"
    "  add.s64   %rd31, %rd1, %rd30;\n"
    "  st.global.f32   [%rd31], %f21;\n"
    "  bra.uni   $L__BB7_28;\n"
    "$L__BB7_26:\n"
    "  cvt.rn.bf16.f32 %rs1, %f21;\n"
    "  shl.b64   %rd28, %rd8, 1;\n"
    "  add.s64   %rd29, %rd1, %rd28;\n"
    "  st.global.u16   [%rd29], %rs1;\n"
    "$L__BB7_28:\n"
    "  add.s32   %r46, %r44, %r46;\n"
    "  setp.lt.s32   %p19, %r46, %r8;\n"
    "  @%p19 bra   $L__BB7_7;\n"
    "$L__BB7_29:\n"
    "  setp.eq.s64   %p20, %rd11, 0;\n"
    "  @%p20 bra   $L__BB7_31;\n"
    "  mul.wide.s32   %rd33, %r1, 4;\n"
    "  add.s64   %rd32, %rd11, %rd33;\n"
    "  atom.add.f32 %f129, [%rd32], %f137;\n"
    "$L__BB7_31:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry alien_xf_swiglu_fwd(\n"
    "  .param .u64 alien_xf_swiglu_fwd_param_0,\n"
    "  .param .u64 alien_xf_swiglu_fwd_param_1,\n"
    "  .param .u64 alien_xf_swiglu_fwd_param_2,\n"
    "  .param .u32 alien_xf_swiglu_fwd_param_3,\n"
    "  .param .u32 alien_xf_swiglu_fwd_param_4,\n"
    "  .param .u32 alien_xf_swiglu_fwd_param_5,\n"
    "  .param .u32 alien_xf_swiglu_fwd_param_6\n"
    ")\n"
    "{\n"
    "  .reg .pred   %p<15>;\n"
    "  .reg .b16   %rs<4>;\n"
    "  .reg .f32   %f<71>;\n"
    "  .reg .b32   %r<56>;\n"
    "  .reg .b64   %rd<51>;\n"
    "  ld.param.u64   %rd10, [alien_xf_swiglu_fwd_param_0];\n"
    "  ld.param.u64   %rd11, [alien_xf_swiglu_fwd_param_1];\n"
    "  ld.param.u64   %rd12, [alien_xf_swiglu_fwd_param_2];\n"
    "  ld.param.u32   %r10, [alien_xf_swiglu_fwd_param_3];\n"
    "  ld.param.u32   %r11, [alien_xf_swiglu_fwd_param_4];\n"
    "  ld.param.u32   %r12, [alien_xf_swiglu_fwd_param_5];\n"
    "  ld.param.u32   %r13, [alien_xf_swiglu_fwd_param_6];\n"
    "  cvta.to.global.u64   %rd1, %rd12;\n"
    "  cvta.to.global.u64   %rd2, %rd11;\n"
    "  mov.u32 %r14, %ctaid.x;\n"
    "  mov.u32 %r17, %ntid.x;\n"
    "  mov.u32 %r20, %tid.x;\n"
    "  mad.lo.s32   %r1, %r17, %r14, %r20;\n"
    "  setp.ge.s32   %p1, %r1, %r11;\n"
    "  @%p1 bra   $L__BB8_22;\n"
    "  mov.u32 %r53, %ctaid.y;\n"
    "  setp.ge.s32   %p2, %r53, %r10;\n"
    "  @%p2 bra   $L__BB8_22;\n"
    "  cvt.s64.s32   %rd3, %r1;\n"
    "  and.b32    %r26, %r13, 1;\n"
    "  setp.eq.b32   %p3, %r26, 1;\n"
    "  mov.pred   %p4, 0;\n"
    "  xor.pred    %p5, %p3, %p4;\n"
    "  not.pred   %p6, %p5;\n"
    "  cvt.s64.s32   %rd4, %r11;\n"
    "  and.b32    %r3, %r13, 4;\n"
    "  @%p6 bra   $L__BB8_14;\n"
    "  bra.uni   $L__BB8_3;\n"
    "$L__BB8_14:\n"
    "  cvta.to.global.u64   %rd38, %rd10;\n"
    "  mov.u32 %r50, %nctaid.y;\n"
    "$L__BB8_15:\n"
    "  and.b32    %r44, %r13, 2;\n"
    "  setp.eq.s32   %p12, %r44, 0;\n"
    "  cvt.s64.s32   %rd7, %r53;\n"
    "  mul.wide.s32   %rd39, %r53, %r12;\n"
    "  add.s64   %rd8, %rd39, %rd3;\n"
    "  shl.b64   %rd40, %rd8, 2;\n"
    "  add.s64   %rd41, %rd38, %rd40;\n"
    "  ld.global.f32   %f3, [%rd41];\n"
    "  @%p12 bra   $L__BB8_17;\n"
    "  bra.uni   $L__BB8_16;\n"
    "$L__BB8_17:\n"
    "  add.s64   %rd45, %rd2, %rd40;\n"
    "  ld.global.f32   %f70, [%rd45];\n"
    "  bra.uni   $L__BB8_18;\n"
    "$L__BB8_16:\n"
    "  shl.b64   %rd42, %rd8, 1;\n"
    "  add.s64   %rd43, %rd2, %rd42;\n"
    "  ld.global.u16   %r46, [%rd43];\n"
    "  shl.b32   %r45, %r46, 16;\n"
    "  mov.b32 %f70, %r45;\n"
    "$L__BB8_18:\n"
    "  neg.f32   %f51, %f3;\n"
    "  mov.f32   %f52, 0f3F000000;\n"
    "  mov.f32   %f53, 0f3BBB989D;\n"
    "  fma.rn.f32   %f54, %f51, %f53, %f52;\n"
    "  cvt.sat.f32.f32   %f55, %f54;\n"
    "  mov.f32   %f56, 0f4B400001;\n"
    "  mov.f32   %f57, 0f437C0000;\n"
    "  fma.rm.f32   %f58, %f55, %f57, %f56;\n"
    "  add.f32   %f59, %f58, 0fCB40007F;\n"
    "  neg.f32   %f60, %f59;\n"
    "  mov.f32   %f61, 0f3FB8AA3B;\n"
    "  fma.rn.f32   %f62, %f51, %f61, %f60;\n"
    "  mov.f32   %f63, 0f32A57060;\n"
    "  fma.rn.f32   %f64, %f51, %f63, %f62;\n"
    "  mov.b32   %r47, %f58;\n"
    "  shl.b32   %r48, %r47, 23;\n"
    "  mov.b32   %f65, %r48;\n"
    "  ex2.approx.ftz.f32   %f66, %f64;\n"
    "  fma.rn.f32   %f67, %f66, %f65, 0f3F800000;\n"
    "  div.rn.f32   %f68, %f3, %f67;\n"
    "  mul.lo.s64   %rd46, %rd7, %rd4;\n"
    "  add.s64   %rd9, %rd46, %rd3;\n"
    "  mul.f32   %f7, %f70, %f68;\n"
    "  setp.eq.s32   %p13, %r3, 0;\n"
    "  @%p13 bra   $L__BB8_20;\n"
    "  bra.uni   $L__BB8_19;\n"
    "$L__BB8_20:\n"
    "  shl.b64   %rd49, %rd9, 2;\n"
    "  add.s64   %rd50, %rd1, %rd49;\n"
    "  st.global.f32   [%rd50], %f7;\n"
    "  bra.uni   $L__BB8_21;\n"
    "$L__BB8_19:\n"
    "  cvt.rn.bf16.f32 %rs3, %f7;\n"
    "  shl.b64   %rd47, %rd9, 1;\n"
    "  add.s64   %rd48, %rd1, %rd47;\n"
    "  st.global.u16   [%rd48], %rs3;\n"
    "$L__BB8_21:\n"
    "  cvt.u32.u64   %r52, %rd7;\n"
    "  add.s32   %r53, %r50, %r52;\n"
    "  setp.lt.s32   %p14, %r53, %r10;\n"
    "  @%p14 bra   $L__BB8_15;\n"
    "  bra.uni   $L__BB8_22;\n"
    "$L__BB8_3:\n"
    "  and.b32    %r27, %r13, 2;\n"
    "  setp.eq.s32   %p7, %r27, 0;\n"
    "  @%p7 bra   $L__BB8_9;\n"
    "  bra.uni   $L__BB8_4;\n"
    "$L__BB8_9:\n"
    "  cvta.to.global.u64   %rd25, %rd10;\n"
    "  mov.u32 %r42, %nctaid.y;\n"
    "$L__BB8_10:\n"
    "  cvt.s64.s32   %rd26, %r53;\n"
    "  mul.wide.s32   %rd27, %r53, %r12;\n"
    "  add.s64   %rd28, %rd27, %rd3;\n"
    "  shl.b64   %rd29, %rd28, 1;\n"
    "  add.s64   %rd30, %rd25, %rd29;\n"
    "  ld.global.u16   %r38, [%rd30];\n"
    "  shl.b32   %r37, %r38, 16;\n"
    "  mov.b32 %f29, %r37;\n"
    "  shl.b64   %rd31, %rd28, 2;\n"
    "  add.s64   %rd32, %rd2, %rd31;\n"
    "  neg.f32   %f30, %f29;\n"
    "  mov.f32   %f31, 0f3F000000;\n"
    "  mov.f32   %f32, 0f3BBB989D;\n"
    "  fma.rn.f32   %f33, %f30, %f32, %f31;\n"
    "  cvt.sat.f32.f32   %f34, %f33;\n"
    "  mov.f32   %f35, 0f4B400001;\n"
    "  mov.f32   %f36, 0f437C0000;\n"
    "  fma.rm.f32   %f37, %f34, %f36, %f35;\n"
    "  add.f32   %f38, %f37, 0fCB40007F;\n"
    "  neg.f32   %f39, %f38;\n"
    "  mov.f32   %f40, 0f3FB8AA3B;\n"
    "  fma.rn.f32   %f41, %f30, %f40, %f39;\n"
    "  mov.f32   %f42, 0f32A57060;\n"
    "  fma.rn.f32   %f43, %f30, %f42, %f41;\n"
    "  mov.b32   %r39, %f37;\n"
    "  shl.b32   %r40, %r39, 23;\n"
    "  mov.b32   %f44, %r40;\n"
    "  ex2.approx.ftz.f32   %f45, %f43;\n"
    "  fma.rn.f32   %f46, %f45, %f44, 0f3F800000;\n"
    "  div.rn.f32   %f47, %f29, %f46;\n"
    "  mul.lo.s64   %rd33, %rd26, %rd4;\n"
    "  add.s64   %rd6, %rd33, %rd3;\n"
    "  ld.global.f32   %f48, [%rd32];\n"
    "  mul.f32   %f2, %f48, %f47;\n"
    "  setp.eq.s32   %p10, %r3, 0;\n"
    "  @%p10 bra   $L__BB8_12;\n"
    "  bra.uni   $L__BB8_11;\n"
    "$L__BB8_12:\n"
    "  shl.b64   %rd36, %rd6, 2;\n"
    "  add.s64   %rd37, %rd1, %rd36;\n"
    "  st.global.f32   [%rd37], %f2;\n"
    "  bra.uni   $L__BB8_13;\n"
    "$L__BB8_11:\n"
    "  cvt.rn.bf16.f32 %rs2, %f2;\n"
    "  shl.b64   %rd34, %rd6, 1;\n"
    "  add.s64   %rd35, %rd1, %rd34;\n"
    "  st.global.u16   [%rd35], %rs2;\n"
    "$L__BB8_13:\n"
    "  add.s32   %r53, %r42, %r53;\n"
    "  setp.lt.s32   %p11, %r53, %r10;\n"
    "  @%p11 bra   $L__BB8_10;\n"
    "  bra.uni   $L__BB8_22;\n"
    "$L__BB8_4:\n"
    "  cvta.to.global.u64   %rd13, %rd10;\n"
    "  mov.u32 %r35, %nctaid.y;\n"
    "$L__BB8_5:\n"
    "  cvt.s64.s32   %rd14, %r53;\n"
    "  mul.wide.s32   %rd15, %r53, %r12;\n"
    "  add.s64   %rd16, %rd15, %rd3;\n"
    "  shl.b64   %rd17, %rd16, 1;\n"
    "  add.s64   %rd18, %rd13, %rd17;\n"
    "  ld.global.u16   %r30, [%rd18];\n"
    "  shl.b32   %r28, %r30, 16;\n"
    "  mov.b32 %f8, %r28;\n"
    "  add.s64   %rd19, %rd2, %rd17;\n"
    "  ld.global.u16   %r31, [%rd19];\n"
    "  shl.b32   %r29, %r31, 16;\n"
    "  mov.b32 %f9, %r29;\n"
    "  neg.f32   %f10, %f8;\n"
    "  mov.f32   %f11, 0f3F000000;\n"
    "  mov.f32   %f12, 0f3BBB989D;\n"
    "  fma.rn.f32   %f13, %f10, %f12, %f11;\n"
    "  cvt.sat.f32.f32   %f14, %f13;\n"
    "  mov.f32   %f15, 0f4B400001;\n"
    "  mov.f32   %f16, 0f437C0000;\n"
    "  fma.rm.f32   %f17, %f14, %f16, %f15;\n"
    "  add.f32   %f18, %f17, 0fCB40007F;\n"
    "  neg.f32   %f19, %f18;\n"
    "  mov.f32   %f20, 0f3FB8AA3B;\n"
    "  fma.rn.f32   %f21, %f10, %f20, %f19;\n"
    "  mov.f32   %f22, 0f32A57060;\n"
    "  fma.rn.f32   %f23, %f10, %f22, %f21;\n"
    "  mov.b32   %r32, %f17;\n"
    "  shl.b32   %r33, %r32, 23;\n"
    "  mov.b32   %f24, %r33;\n"
    "  ex2.approx.ftz.f32   %f25, %f23;\n"
    "  fma.rn.f32   %f26, %f25, %f24, 0f3F800000;\n"
    "  div.rn.f32   %f27, %f8, %f26;\n"
    "  mul.lo.s64   %rd20, %rd14, %rd4;\n"
    "  add.s64   %rd5, %rd20, %rd3;\n"
    "  mul.f32   %f1, %f9, %f27;\n"
    "  setp.eq.s32   %p8, %r3, 0;\n"
    "  @%p8 bra   $L__BB8_7;\n"
    "  bra.uni   $L__BB8_6;\n"
    "$L__BB8_7:\n"
    "  shl.b64   %rd23, %rd5, 2;\n"
    "  add.s64   %rd24, %rd1, %rd23;\n"
    "  st.global.f32   [%rd24], %f1;\n"
    "  bra.uni   $L__BB8_8;\n"
    "$L__BB8_6:\n"
    "  cvt.rn.bf16.f32 %rs1, %f1;\n"
    "  shl.b64   %rd21, %rd5, 1;\n"
    "  add.s64   %rd22, %rd1, %rd21;\n"
    "  st.global.u16   [%rd22], %rs1;\n"
    "$L__BB8_8:\n"
    "  add.s32   %r53, %r35, %r53;\n"
    "  setp.lt.s32   %p9, %r53, %r10;\n"
    "  @%p9 bra   $L__BB8_5;\n"
    "$L__BB8_22:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry alien_xf_swiglu_bwd(\n"
    "  .param .u64 alien_xf_swiglu_bwd_param_0,\n"
    "  .param .u64 alien_xf_swiglu_bwd_param_1,\n"
    "  .param .u64 alien_xf_swiglu_bwd_param_2,\n"
    "  .param .u64 alien_xf_swiglu_bwd_param_3,\n"
    "  .param .u64 alien_xf_swiglu_bwd_param_4,\n"
    "  .param .u32 alien_xf_swiglu_bwd_param_5,\n"
    "  .param .u32 alien_xf_swiglu_bwd_param_6,\n"
    "  .param .u32 alien_xf_swiglu_bwd_param_7,\n"
    "  .param .u32 alien_xf_swiglu_bwd_param_8,\n"
    "  .param .u32 alien_xf_swiglu_bwd_param_9\n"
    ")\n"
    "{\n"
    "  .reg .pred   %p<17>;\n"
    "  .reg .b16   %rs<5>;\n"
    "  .reg .f32   %f<80>;\n"
    "  .reg .b32   %r<53>;\n"
    "  .reg .b64   %rd<65>;\n"
    "  ld.param.u64   %rd18, [alien_xf_swiglu_bwd_param_0];\n"
    "  ld.param.u64   %rd19, [alien_xf_swiglu_bwd_param_1];\n"
    "  ld.param.u64   %rd20, [alien_xf_swiglu_bwd_param_2];\n"
    "  ld.param.u64   %rd21, [alien_xf_swiglu_bwd_param_3];\n"
    "  ld.param.u64   %rd22, [alien_xf_swiglu_bwd_param_4];\n"
    "  ld.param.u32   %r11, [alien_xf_swiglu_bwd_param_5];\n"
    "  ld.param.u32   %r12, [alien_xf_swiglu_bwd_param_6];\n"
    "  ld.param.u32   %r13, [alien_xf_swiglu_bwd_param_7];\n"
    "  ld.param.u32   %r14, [alien_xf_swiglu_bwd_param_8];\n"
    "  ld.param.u32   %r15, [alien_xf_swiglu_bwd_param_9];\n"
    "  cvta.to.global.u64   %rd1, %rd22;\n"
    "  cvta.to.global.u64   %rd2, %rd21;\n"
    "  cvta.to.global.u64   %rd3, %rd20;\n"
    "  cvta.to.global.u64   %rd4, %rd19;\n"
    "  cvta.to.global.u64   %rd5, %rd18;\n"
    "  mov.u32 %r16, %ctaid.x;\n"
    "  mov.u32 %r19, %ntid.x;\n"
    "  mov.u32 %r22, %tid.x;\n"
    "  mad.lo.s32   %r1, %r19, %r16, %r22;\n"
    "  setp.ge.s32   %p1, %r1, %r12;\n"
    "  @%p1 bra   $L__BB9_31;\n"
    "  mov.u32 %r51, %ctaid.y;\n"
    "  setp.ge.s32   %p2, %r51, %r11;\n"
    "  @%p2 bra   $L__BB9_31;\n"
    "  cvt.s64.s32   %rd6, %r13;\n"
    "  cvt.s64.s32   %rd7, %r1;\n"
    "  cvt.s64.s32   %rd8, %r14;\n"
    "  and.b32    %r28, %r15, 1;\n"
    "  setp.eq.b32   %p3, %r28, 1;\n"
    "  mov.pred   %p4, 0;\n"
    "  xor.pred    %p5, %p3, %p4;\n"
    "  not.pred   %p6, %p5;\n"
    "  and.b32    %r3, %r15, 2;\n"
    "  cvt.s64.s32   %rd9, %r12;\n"
    "  and.b32    %r4, %r15, 4;\n"
    "  and.b32    %r5, %r15, 8;\n"
    "  and.b32    %r6, %r15, 16;\n"
    "  @%p6 bra   $L__BB9_17;\n"
    "  bra.uni   $L__BB9_3;\n"
    "$L__BB9_17:\n"
    "  mov.u32 %r48, %nctaid.y;\n"
    "$L__BB9_18:\n"
    "  cvt.s64.s32   %rd14, %r51;\n"
    "  mul.lo.s64   %rd44, %rd14, %rd6;\n"
    "  add.s64   %rd15, %rd44, %rd7;\n"
    "  mul.lo.s64   %rd45, %rd14, %rd8;\n"
    "  add.s64   %rd16, %rd45, %rd7;\n"
    "  shl.b64   %rd46, %rd15, 2;\n"
    "  add.s64   %rd47, %rd5, %rd46;\n"
    "  ld.global.f32   %f11, [%rd47];\n"
    "  setp.eq.s32   %p12, %r3, 0;\n"
    "  @%p12 bra   $L__BB9_20;\n"
    "  bra.uni   $L__BB9_19;\n"
    "$L__BB9_20:\n"
    "  add.s64   %rd51, %rd4, %rd46;\n"
    "  ld.global.f32   %f78, [%rd51];\n"
    "  bra.uni   $L__BB9_21;\n"
    "$L__BB9_19:\n"
    "  shl.b64   %rd48, %rd15, 1;\n"
    "  add.s64   %rd49, %rd4, %rd48;\n"
    "  ld.global.u16   %r42, [%rd49];\n"
    "  shl.b32   %r41, %r42, 16;\n"
    "  mov.b32 %f78, %r41;\n"
    "$L__BB9_21:\n"
    "  mul.lo.s64   %rd52, %rd14, %rd9;\n"
    "  add.s64   %rd17, %rd52, %rd7;\n"
    "  setp.eq.s32   %p13, %r4, 0;\n"
    "  @%p13 bra   $L__BB9_23;\n"
    "  bra.uni   $L__BB9_22;\n"
    "$L__BB9_23:\n"
    "  shl.b64   %rd55, %rd17, 2;\n"
    "  add.s64   %rd56, %rd3, %rd55;\n"
    "  ld.global.f32   %f79, [%rd56];\n"
    "  bra.uni   $L__BB9_24;\n"
    "$L__BB9_22:\n"
    "  shl.b64   %rd53, %rd17, 1;\n"
    "  add.s64   %rd54, %rd3, %rd53;\n"
    "  ld.global.u16   %r44, [%rd54];\n"
    "  shl.b32   %r43, %r44, 16;\n"
    "  mov.b32 %f79, %r43;\n"
    "$L__BB9_24:\n"
    "  neg.f32   %f51, %f11;\n"
    "  mov.f32   %f52, 0f3F000000;\n"
    "  mov.f32   %f53, 0f3BBB989D;\n"
    "  fma.rn.f32   %f54, %f51, %f53, %f52;\n"
    "  cvt.sat.f32.f32   %f55, %f54;\n"
    "  mov.f32   %f56, 0f4B400001;\n"
    "  mov.f32   %f57, 0f437C0000;\n"
    "  fma.rm.f32   %f58, %f55, %f57, %f56;\n"
    "  add.f32   %f59, %f58, 0fCB40007F;\n"
    "  neg.f32   %f60, %f59;\n"
    "  mov.f32   %f61, 0f3FB8AA3B;\n"
    "  fma.rn.f32   %f62, %f51, %f61, %f60;\n"
    "  mov.f32   %f63, 0f32A57060;\n"
    "  fma.rn.f32   %f64, %f51, %f63, %f62;\n"
    "  mov.b32   %r45, %f58;\n"
    "  shl.b32   %r46, %r45, 23;\n"
    "  mov.b32   %f65, %r46;\n"
    "  ex2.approx.ftz.f32   %f66, %f64;\n"
    "  fma.rn.f32   %f67, %f66, %f65, 0f3F800000;\n"
    "  mov.f32   %f68, 0f3F800000;\n"
    "  rcp.rn.f32   %f69, %f67;\n"
    "  div.rn.f32   %f18, %f11, %f67;\n"
    "  mul.f32   %f70, %f78, %f79;\n"
    "  mul.f32   %f71, %f70, %f69;\n"
    "  sub.f32   %f72, %f68, %f69;\n"
    "  fma.rn.f32   %f73, %f11, %f72, 0f3F800000;\n"
    "  mul.f32   %f19, %f71, %f73;\n"
    "  setp.eq.s32   %p14, %r5, 0;\n"
    "  @%p14 bra   $L__BB9_26;\n"
    "  bra.uni   $L__BB9_25;\n"
    "$L__BB9_26:\n"
    "  shl.b64   %rd59, %rd16, 2;\n"
    "  add.s64   %rd60, %rd2, %rd59;\n"
    "  st.global.f32   [%rd60], %f19;\n"
    "  bra.uni   $L__BB9_27;\n"
    "$L__BB9_25:\n"
    "  cvt.rn.bf16.f32 %rs3, %f19;\n"
    "  shl.b64   %rd57, %rd16, 1;\n"
    "  add.s64   %rd58, %rd2, %rd57;\n"
    "  st.global.u16   [%rd58], %rs3;\n"
    "$L__BB9_27:\n"
    "  setp.eq.s32   %p15, %r6, 0;\n"
    "  mul.f32   %f20, %f79, %f18;\n"
    "  @%p15 bra   $L__BB9_29;\n"
    "  bra.uni   $L__BB9_28;\n"
    "$L__BB9_29:\n"
    "  shl.b64   %rd63, %rd16, 2;\n"
    "  add.s64   %rd64, %rd1, %rd63;\n"
    "  st.global.f32   [%rd64], %f20;\n"
    "  bra.uni   $L__BB9_30;\n"
    "$L__BB9_28:\n"
    "  cvt.rn.bf16.f32 %rs4, %f20;\n"
    "  shl.b64   %rd61, %rd16, 1;\n"
    "  add.s64   %rd62, %rd1, %rd61;\n"
    "  st.global.u16   [%rd62], %rs4;\n"
    "$L__BB9_30:\n"
    "  cvt.u32.u64   %r50, %rd14;\n"
    "  add.s32   %r51, %r48, %r50;\n"
    "  setp.lt.s32   %p16, %r51, %r11;\n"
    "  @%p16 bra   $L__BB9_18;\n"
    "  bra.uni   $L__BB9_31;\n"
    "$L__BB9_3:\n"
    "  mov.u32 %r38, %nctaid.y;\n"
    "$L__BB9_4:\n"
    "  cvt.s64.s32   %rd10, %r51;\n"
    "  mul.lo.s64   %rd23, %rd10, %rd6;\n"
    "  add.s64   %rd11, %rd23, %rd7;\n"
    "  mul.lo.s64   %rd24, %rd10, %rd8;\n"
    "  add.s64   %rd12, %rd24, %rd7;\n"
    "  shl.b64   %rd25, %rd11, 1;\n"
    "  add.s64   %rd26, %rd5, %rd25;\n"
    "  ld.global.u16   %r30, [%rd26];\n"
    "  shl.b32   %r29, %r30, 16;\n"
    "  mov.b32 %f21, %r29;\n"
    "  setp.eq.s32   %p7, %r3, 0;\n"
    "  @%p7 bra   $L__BB9_6;\n"
    "  bra.uni   $L__BB9_5;\n"
    "$L__BB9_6:\n"
    "  shl.b64   %rd29, %rd11, 2;\n"
    "  add.s64   %rd30, %rd4, %rd29;\n"
    "  ld.global.f32   %f76, [%rd30];\n"
    "  bra.uni   $L__BB9_7;\n"
    "$L__BB9_5:\n"
    "  add.s64   %rd28, %rd4, %rd25;\n"
    "  ld.global.u16   %r32, [%rd28];\n"
    "  shl.b32   %r31, %r32, 16;\n"
    "  mov.b32 %f76, %r31;\n"
    "$L__BB9_7:\n"
    "  mul.lo.s64   %rd31, %rd10, %rd9;\n"
    "  add.s64   %rd13, %rd31, %rd7;\n"
    "  setp.eq.s32   %p8, %r4, 0;\n"
    "  @%p8 bra   $L__BB9_9;\n"
    "  bra.uni   $L__BB9_8;\n"
    "$L__BB9_9:\n"
    "  shl.b64   %rd34, %rd13, 2;\n"
    "  add.s64   %rd35, %rd3, %rd34;\n"
    "  ld.global.f32   %f77, [%rd35];\n"
    "  bra.uni   $L__BB9_10;\n"
    "$L__BB9_8:\n"
    "  shl.b64   %rd32, %rd13, 1;\n"
    "  add.s64   %rd33, %rd3, %rd32;\n"
    "  ld.global.u16   %r34, [%rd33];\n"
    "  shl.b32   %r33, %r34, 16;\n"
    "  mov.b32 %f77, %r33;\n"
    "$L__BB9_10:\n"
    "  neg.f32   %f24, %f21;\n"
    "  mov.f32   %f25, 0f3F000000;\n"
    "  mov.f32   %f26, 0f3BBB989D;\n"
    "  fma.rn.f32   %f27, %f24, %f26, %f25;\n"
    "  cvt.sat.f32.f32   %f28, %f27;\n"
    "  mov.f32   %f29, 0f4B400001;\n"
    "  mov.f32   %f30, 0f437C0000;\n"
    "  fma.rm.f32   %f31, %f28, %f30, %f29;\n"
    "  add.f32   %f32, %f31, 0fCB40007F;\n"
    "  neg.f32   %f33, %f32;\n"
    "  mov.f32   %f34, 0f3FB8AA3B;\n"
    "  fma.rn.f32   %f35, %f24, %f34, %f33;\n"
    "  mov.f32   %f36, 0f32A57060;\n"
    "  fma.rn.f32   %f37, %f24, %f36, %f35;\n"
    "  mov.b32   %r35, %f31;\n"
    "  shl.b32   %r36, %r35, 23;\n"
    "  mov.b32   %f38, %r36;\n"
    "  ex2.approx.ftz.f32   %f39, %f37;\n"
    "  fma.rn.f32   %f40, %f39, %f38, 0f3F800000;\n"
    "  mov.f32   %f41, 0f3F800000;\n"
    "  rcp.rn.f32   %f42, %f40;\n"
    "  div.rn.f32   %f8, %f21, %f40;\n"
    "  mul.f32   %f43, %f76, %f77;\n"
    "  mul.f32   %f44, %f43, %f42;\n"
    "  sub.f32   %f45, %f41, %f42;\n"
    "  fma.rn.f32   %f46, %f21, %f45, 0f3F800000;\n"
    "  mul.f32   %f9, %f44, %f46;\n"
    "  setp.eq.s32   %p9, %r5, 0;\n"
    "  @%p9 bra   $L__BB9_12;\n"
    "  bra.uni   $L__BB9_11;\n"
    "$L__BB9_12:\n"
    "  shl.b64   %rd38, %rd12, 2;\n"
    "  add.s64   %rd39, %rd2, %rd38;\n"
    "  st.global.f32   [%rd39], %f9;\n"
    "  bra.uni   $L__BB9_13;\n"
    "$L__BB9_11:\n"
    "  cvt.rn.bf16.f32 %rs1, %f9;\n"
    "  shl.b64   %rd36, %rd12, 1;\n"
    "  add.s64   %rd37, %rd2, %rd36;\n"
    "  st.global.u16   [%rd37], %rs1;\n"
    "$L__BB9_13:\n"
    "  setp.eq.s32   %p10, %r6, 0;\n"
    "  mul.f32   %f10, %f77, %f8;\n"
    "  @%p10 bra   $L__BB9_15;\n"
    "  bra.uni   $L__BB9_14;\n"
    "$L__BB9_15:\n"
    "  shl.b64   %rd42, %rd12, 2;\n"
    "  add.s64   %rd43, %rd1, %rd42;\n"
    "  st.global.f32   [%rd43], %f10;\n"
    "  bra.uni   $L__BB9_16;\n"
    "$L__BB9_14:\n"
    "  cvt.rn.bf16.f32 %rs2, %f10;\n"
    "  shl.b64   %rd40, %rd12, 1;\n"
    "  add.s64   %rd41, %rd1, %rd40;\n"
    "  st.global.u16   [%rd41], %rs2;\n"
    "$L__BB9_16:\n"
    "  cvt.u32.u64   %r40, %rd10;\n"
    "  add.s32   %r51, %r38, %r40;\n"
    "  setp.lt.s32   %p11, %r51, %r11;\n"
    "  @%p11 bra   $L__BB9_4;\n"
    "$L__BB9_31:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry alien_xf_rope(\n"
    "  .param .u64 alien_xf_rope_param_0,\n"
    "  .param .u64 alien_xf_rope_param_1,\n"
    "  .param .u64 alien_xf_rope_param_2,\n"
    "  .param .u64 alien_xf_rope_param_3,\n"
    "  .param .u64 alien_xf_rope_param_4,\n"
    "  .param .u64 alien_xf_rope_param_5,\n"
    "  .param .u64 alien_xf_rope_param_6,\n"
    "  .param .u64 alien_xf_rope_param_7,\n"
    "  .param .u32 alien_xf_rope_param_8,\n"
    "  .param .u32 alien_xf_rope_param_9,\n"
    "  .param .u32 alien_xf_rope_param_10,\n"
    "  .param .u32 alien_xf_rope_param_11,\n"
    "  .param .u32 alien_xf_rope_param_12,\n"
    "  .param .u32 alien_xf_rope_param_13,\n"
    "  .param .u32 alien_xf_rope_param_14,\n"
    "  .param .u32 alien_xf_rope_param_15,\n"
    "  .param .u32 alien_xf_rope_param_16,\n"
    "  .param .u64 alien_xf_rope_param_17,\n"
    "  .param .u32 alien_xf_rope_param_18,\n"
    "  .param .u32 alien_xf_rope_param_19,\n"
    "  .param .f32 alien_xf_rope_param_20,\n"
    "  .param .u32 alien_xf_rope_param_21\n"
    ")\n"
    "{\n"
    "  .reg .pred   %p<23>;\n"
    "  .reg .b16   %rs<3>;\n"
    "  .reg .f32   %f<30>;\n"
    "  .reg .b32   %r<57>;\n"
    "  .reg .b64   %rd<135>;\n"
    "  ld.param.u64   %rd125, [alien_xf_rope_param_0];\n"
    "  ld.param.u64   %rd39, [alien_xf_rope_param_1];\n"
    "  ld.param.u64   %rd40, [alien_xf_rope_param_2];\n"
    "  ld.param.u64   %rd126, [alien_xf_rope_param_3];\n"
    "  ld.param.u64   %rd42, [alien_xf_rope_param_4];\n"
    "  ld.param.u64   %rd43, [alien_xf_rope_param_5];\n"
    "  ld.param.u64   %rd44, [alien_xf_rope_param_6];\n"
    "  ld.param.u64   %rd45, [alien_xf_rope_param_7];\n"
    "  ld.param.u32   %r7, [alien_xf_rope_param_8];\n"
    "  ld.param.u32   %r8, [alien_xf_rope_param_9];\n"
    "  ld.param.u32   %r9, [alien_xf_rope_param_10];\n"
    "  ld.param.u32   %r10, [alien_xf_rope_param_11];\n"
    "  ld.param.u32   %r11, [alien_xf_rope_param_12];\n"
    "  ld.param.u32   %r12, [alien_xf_rope_param_13];\n"
    "  ld.param.u32   %r13, [alien_xf_rope_param_14];\n"
    "  ld.param.u32   %r14, [alien_xf_rope_param_15];\n"
    "  ld.param.u32   %r15, [alien_xf_rope_param_16];\n"
    "  ld.param.u64   %rd46, [alien_xf_rope_param_17];\n"
    "  ld.param.u32   %r16, [alien_xf_rope_param_18];\n"
    "  ld.param.u32   %r17, [alien_xf_rope_param_19];\n"
    "  ld.param.f32   %f13, [alien_xf_rope_param_20];\n"
    "  ld.param.u32   %r18, [alien_xf_rope_param_21];\n"
    "  mov.u32 %r20, %ctaid.y;\n"
    "  setp.eq.s32   %p1, %r20, 0;\n"
    "  @%p1 bra   $L__BB10_2;\n"
    "  setp.eq.s32   %p2, %r20, 1;\n"
    "  selp.b64   %rd125, %rd39, %rd40, %p2;\n"
    "$L__BB10_2:\n"
    "  cvta.to.global.u64   %rd3, %rd125;\n"
    "  @%p1 bra   $L__BB10_4;\n"
    "  setp.eq.s32   %p4, %r20, 1;\n"
    "  selp.b64   %rd126, %rd42, %rd43, %p4;\n"
    "$L__BB10_4:\n"
    "  cvta.to.global.u64   %rd6, %rd126;\n"
    "  setp.eq.s64   %p5, %rd126, 0;\n"
    "  setp.eq.s64   %p6, %rd125, 0;\n"
    "  or.pred    %p7, %p6, %p5;\n"
    "  @%p7 bra   $L__BB10_39;\n"
    "  shr.s32   %r31, %r10, 1;\n"
    "  cvt.s64.s32   %rd7, %r8;\n"
    "  mul.wide.s32   %rd47, %r8, %r7;\n"
    "  cvt.s64.s32   %rd8, %r9;\n"
    "  mul.lo.s64   %rd48, %rd47, %rd8;\n"
    "  cvt.s64.s32   %rd9, %r31;\n"
    "  mul.lo.s64   %rd49, %rd48, %rd9;\n"
    "  mov.u32 %r22, %ctaid.x;\n"
    "  mov.u32 %r25, %ntid.x;\n"
    "  mul.wide.u32   %rd50, %r25, %r22;\n"
    "  mov.u32 %r28, %tid.x;\n"
    "  cvt.u64.u32   %rd51, %r28;\n"
    "  add.s64   %rd10, %rd50, %rd51;\n"
    "  setp.ge.s64   %p8, %rd10, %rd49;\n"
    "  @%p8 bra   $L__BB10_39;\n"
    "  or.b64    %rd52, %rd10, %rd9;\n"
    "  and.b64    %rd53, %rd52, -4294967296;\n"
    "  setp.eq.s64   %p9, %rd53, 0;\n"
    "  @%p9 bra   $L__BB10_8;\n"
    "  div.s64   %rd127, %rd10, %rd9;\n"
    "  mul.lo.s64   %rd54, %rd127, %rd9;\n"
    "  sub.s64   %rd128, %rd10, %rd54;\n"
    "  bra.uni   $L__BB10_9;\n"
    "$L__BB10_8:\n"
    "  cvt.u32.u64   %r32, %rd9;\n"
    "  cvt.u32.u64   %r33, %rd10;\n"
    "  div.u32   %r34, %r33, %r32;\n"
    "  mul.lo.s32   %r35, %r34, %r32;\n"
    "  sub.s32   %r36, %r33, %r35;\n"
    "  cvt.u64.u32   %rd127, %r34;\n"
    "  cvt.u64.u32   %rd128, %r36;\n"
    "$L__BB10_9:\n"
    "  or.b64    %rd55, %rd127, %rd8;\n"
    "  and.b64    %rd56, %rd55, -4294967296;\n"
    "  setp.eq.s64   %p10, %rd56, 0;\n"
    "  @%p10 bra   $L__BB10_11;\n"
    "  div.s64   %rd129, %rd127, %rd8;\n"
    "  mul.lo.s64   %rd57, %rd129, %rd8;\n"
    "  sub.s64   %rd130, %rd127, %rd57;\n"
    "  bra.uni   $L__BB10_12;\n"
    "$L__BB10_11:\n"
    "  cvt.u32.u64   %r37, %rd8;\n"
    "  cvt.u32.u64   %r38, %rd127;\n"
    "  div.u32   %r39, %r38, %r37;\n"
    "  mul.lo.s32   %r40, %r39, %r37;\n"
    "  sub.s32   %r41, %r38, %r40;\n"
    "  cvt.u64.u32   %rd129, %r39;\n"
    "  cvt.u64.u32   %rd130, %r41;\n"
    "$L__BB10_12:\n"
    "  or.b64    %rd58, %rd129, %rd7;\n"
    "  and.b64    %rd59, %rd58, -4294967296;\n"
    "  setp.eq.s64   %p11, %rd59, 0;\n"
    "  @%p11 bra   $L__BB10_14;\n"
    "  div.s64   %rd131, %rd129, %rd7;\n"
    "  mul.lo.s64   %rd60, %rd131, %rd7;\n"
    "  sub.s64   %rd132, %rd129, %rd60;\n"
    "  bra.uni   $L__BB10_15;\n"
    "$L__BB10_14:\n"
    "  cvt.u32.u64   %r42, %rd7;\n"
    "  cvt.u32.u64   %r43, %rd129;\n"
    "  div.u32   %r44, %r43, %r42;\n"
    "  mul.lo.s32   %r45, %r44, %r42;\n"
    "  sub.s32   %r46, %r43, %r45;\n"
    "  cvt.u64.u32   %rd131, %r44;\n"
    "  cvt.u64.u32   %rd132, %r46;\n"
    "$L__BB10_15:\n"
    "  cvt.s64.s32   %rd29, %rd131;\n"
    "  setp.eq.s32   %p12, %r12, 0;\n"
    "  @%p12 bra   $L__BB10_17;\n"
    "  mul.lo.s64   %rd61, %rd29, %rd8;\n"
    "  cvt.s64.s32   %rd62, %rd130;\n"
    "  add.s64   %rd63, %rd61, %rd62;\n"
    "  mul.lo.s64   %rd64, %rd63, %rd7;\n"
    "  cvt.s64.s32   %rd65, %rd132;\n"
    "  add.s64   %rd66, %rd64, %rd65;\n"
    "  cvt.s64.s32   %rd67, %r10;\n"
    "  mul.lo.s64   %rd68, %rd66, %rd67;\n"
    "  cvt.s64.s32   %rd69, %rd128;\n"
    "  add.s64   %rd133, %rd68, %rd69;\n"
    "  bra.uni   $L__BB10_18;\n"
    "$L__BB10_17:\n"
    "  mul.lo.s64   %rd70, %rd29, %rd7;\n"
    "  cvt.s64.s32   %rd71, %rd132;\n"
    "  add.s64   %rd72, %rd70, %rd71;\n"
    "  cvt.s64.s32   %rd73, %r13;\n"
    "  mul.lo.s64   %rd74, %rd72, %rd73;\n"
    "  cvt.s64.s32   %rd75, %rd130;\n"
    "  cvt.s64.s32   %rd76, %r10;\n"
    "  mul.lo.s64   %rd77, %rd75, %rd76;\n"
    "  cvt.s64.s32   %rd78, %rd128;\n"
    "  add.s64   %rd79, %rd77, %rd78;\n"
    "  add.s64   %rd133, %rd79, %rd74;\n"
    "$L__BB10_18:\n"
    "  setp.eq.s32   %p13, %r14, 0;\n"
    "  @%p13 bra   $L__BB10_20;\n"
    "  mul.lo.s64   %rd80, %rd29, %rd8;\n"
    "  cvt.s64.s32   %rd81, %rd130;\n"
    "  add.s64   %rd82, %rd80, %rd81;\n"
    "  mul.lo.s64   %rd83, %rd82, %rd7;\n"
    "  cvt.s64.s32   %rd84, %rd132;\n"
    "  add.s64   %rd85, %rd83, %rd84;\n"
    "  cvt.s64.s32   %rd86, %r10;\n"
    "  mul.lo.s64   %rd87, %rd85, %rd86;\n"
    "  cvt.s64.s32   %rd88, %rd128;\n"
    "  add.s64   %rd134, %rd87, %rd88;\n"
    "  bra.uni   $L__BB10_21;\n"
    "$L__BB10_20:\n"
    "  mul.lo.s64   %rd89, %rd29, %rd7;\n"
    "  cvt.s64.s32   %rd90, %rd132;\n"
    "  add.s64   %rd91, %rd89, %rd90;\n"
    "  cvt.s64.s32   %rd92, %r15;\n"
    "  mul.lo.s64   %rd93, %rd91, %rd92;\n"
    "  cvt.s64.s32   %rd94, %rd130;\n"
    "  cvt.s64.s32   %rd95, %r10;\n"
    "  mul.lo.s64   %rd96, %rd94, %rd95;\n"
    "  cvt.s64.s32   %rd97, %rd128;\n"
    "  add.s64   %rd98, %rd96, %rd97;\n"
    "  add.s64   %rd134, %rd98, %rd93;\n"
    "$L__BB10_21:\n"
    "  and.b32    %r2, %r18, 1;\n"
    "  setp.eq.s32   %p14, %r2, 0;\n"
    "  @%p14 bra   $L__BB10_23;\n"
    "  bra.uni   $L__BB10_22;\n"
    "$L__BB10_23:\n"
    "  shl.b64   %rd101, %rd133, 2;\n"
    "  add.s64   %rd102, %rd3, %rd101;\n"
    "  ld.global.f32   %f28, [%rd102];\n"
    "  bra.uni   $L__BB10_24;\n"
    "$L__BB10_22:\n"
    "  shl.b64   %rd99, %rd133, 1;\n"
    "  add.s64   %rd100, %rd3, %rd99;\n"
    "  ld.global.u16   %r48, [%rd100];\n"
    "  shl.b32   %r47, %r48, 16;\n"
    "  mov.b32 %f28, %r47;\n"
    "$L__BB10_24:\n"
    "  add.s64   %rd36, %rd133, %rd9;\n"
    "  @%p14 bra   $L__BB10_26;\n"
    "  bra.uni   $L__BB10_25;\n"
    "$L__BB10_26:\n"
    "  shl.b64   %rd105, %rd36, 2;\n"
    "  add.s64   %rd106, %rd3, %rd105;\n"
    "  ld.global.f32   %f29, [%rd106];\n"
    "  bra.uni   $L__BB10_27;\n"
    "$L__BB10_25:\n"
    "  shl.b64   %rd103, %rd36, 1;\n"
    "  add.s64   %rd104, %rd3, %rd103;\n"
    "  ld.global.u16   %r50, [%rd104];\n"
    "  shl.b32   %r49, %r50, 16;\n"
    "  mov.b32 %f29, %r49;\n"
    "$L__BB10_27:\n"
    "  setp.ge.s32   %p16, %r20, %r11;\n"
    "  @%p16 bra   $L__BB10_33;\n"
    "  setp.eq.s64   %p17, %rd46, 0;\n"
    "  mov.u32   %r56, 0;\n"
    "  @%p17 bra   $L__BB10_30;\n"
    "  cvta.to.global.u64   %rd107, %rd46;\n"
    "  ld.global.u32   %r56, [%rd107];\n"
    "$L__BB10_30:\n"
    "  cvt.u32.u64   %r52, %rd132;\n"
    "  add.s32   %r53, %r52, %r16;\n"
    "  add.s32   %r5, %r53, %r56;\n"
    "  setp.gt.s32   %p18, %r5, -1;\n"
    "  setp.lt.s32   %p19, %r5, %r17;\n"
    "  and.pred    %p20, %p18, %p19;\n"
    "  @%p20 bra   $L__BB10_32;\n"
    "  bra.uni   $L__BB10_31;\n"
    "$L__BB10_32:\n"
    "  cvt.s64.s32   %rd108, %r5;\n"
    "  mul.lo.s64   %rd109, %rd108, %rd9;\n"
    "  cvt.s64.s32   %rd110, %rd128;\n"
    "  add.s64   %rd111, %rd109, %rd110;\n"
    "  cvta.to.global.u64   %rd112, %rd44;\n"
    "  shl.b64   %rd113, %rd111, 2;\n"
    "  add.s64   %rd114, %rd112, %rd113;\n"
    "  cvta.to.global.u64   %rd115, %rd45;\n"
    "  add.s64   %rd116, %rd115, %rd113;\n"
    "  ld.global.f32   %f18, [%rd116];\n"
    "  mul.f32   %f19, %f18, %f13;\n"
    "  ld.global.f32   %f20, [%rd114];\n"
    "  mul.f32   %f21, %f28, %f20;\n"
    "  mul.f32   %f22, %f29, %f19;\n"
    "  sub.f32   %f9, %f21, %f22;\n"
    "  mul.f32   %f23, %f28, %f19;\n"
    "  fma.rn.f32   %f29, %f29, %f20, %f23;\n"
    "  mov.f32   %f28, %f9;\n"
    "  bra.uni   $L__BB10_33;\n"
    "$L__BB10_31:\n"
    "  mov.u32   %r55, 2147483647;\n"
    "  mov.b32 %f28, %r55;\n"
    "  mov.b32 %f29, %r55;\n"
    "$L__BB10_33:\n"
    "  and.b32    %r6, %r18, 2;\n"
    "  setp.eq.s32   %p21, %r6, 0;\n"
    "  @%p21 bra   $L__BB10_35;\n"
    "  bra.uni   $L__BB10_34;\n"
    "$L__BB10_35:\n"
    "  shl.b64   %rd119, %rd134, 2;\n"
    "  add.s64   %rd120, %rd6, %rd119;\n"
    "  st.global.f32   [%rd120], %f28;\n"
    "  bra.uni   $L__BB10_36;\n"
    "$L__BB10_34:\n"
    "  cvt.rn.bf16.f32 %rs1, %f28;\n"
    "  shl.b64   %rd117, %rd134, 1;\n"
    "  add.s64   %rd118, %rd6, %rd117;\n"
    "  st.global.u16   [%rd118], %rs1;\n"
    "$L__BB10_36:\n"
    "  add.s64   %rd37, %rd134, %rd9;\n"
    "  @%p21 bra   $L__BB10_38;\n"
    "  bra.uni   $L__BB10_37;\n"
    "$L__BB10_38:\n"
    "  shl.b64   %rd123, %rd37, 2;\n"
    "  add.s64   %rd124, %rd6, %rd123;\n"
    "  st.global.f32   [%rd124], %f29;\n"
    "  bra.uni   $L__BB10_39;\n"
    "$L__BB10_37:\n"
    "  cvt.rn.bf16.f32 %rs2, %f29;\n"
    "  shl.b64   %rd121, %rd37, 1;\n"
    "  add.s64   %rd122, %rd6, %rd121;\n"
    "  st.global.u16   [%rd122], %rs2;\n"
    "$L__BB10_39:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry alien_xf_kv_append(\n"
    "  .param .u64 alien_xf_kv_append_param_0,\n"
    "  .param .u64 alien_xf_kv_append_param_1,\n"
    "  .param .u64 alien_xf_kv_append_param_2,\n"
    "  .param .u64 alien_xf_kv_append_param_3,\n"
    "  .param .u64 alien_xf_kv_append_param_4,\n"
    "  .param .u64 alien_xf_kv_append_param_5,\n"
    "  .param .u64 alien_xf_kv_append_param_6,\n"
    "  .param .u64 alien_xf_kv_append_param_7,\n"
    "  .param .u32 alien_xf_kv_append_param_8,\n"
    "  .param .u32 alien_xf_kv_append_param_9,\n"
    "  .param .u32 alien_xf_kv_append_param_10,\n"
    "  .param .u32 alien_xf_kv_append_param_11,\n"
    "  .param .u32 alien_xf_kv_append_param_12,\n"
    "  .param .u32 alien_xf_kv_append_param_13,\n"
    "  .param .u32 alien_xf_kv_append_param_14,\n"
    "  .param .u32 alien_xf_kv_append_param_15,\n"
    "  .param .u32 alien_xf_kv_append_param_16,\n"
    "  .param .u32 alien_xf_kv_append_param_17\n"
    ")\n"
    "{\n"
    "  .reg .pred   %p<26>;\n"
    "  .reg .b16   %rs<5>;\n"
    "  .reg .f32   %f<46>;\n"
    "  .reg .b32   %r<70>;\n"
    "  .reg .b64   %rd<130>;\n"
    "  ld.param.u64   %rd43, [alien_xf_kv_append_param_0];\n"
    "  ld.param.u64   %rd37, [alien_xf_kv_append_param_1];\n"
    "  ld.param.u64   %rd44, [alien_xf_kv_append_param_2];\n"
    "  ld.param.u64   %rd38, [alien_xf_kv_append_param_3];\n"
    "  ld.param.u64   %rd39, [alien_xf_kv_append_param_4];\n"
    "  ld.param.u64   %rd40, [alien_xf_kv_append_param_5];\n"
    "  ld.param.u64   %rd41, [alien_xf_kv_append_param_6];\n"
    "  ld.param.u64   %rd42, [alien_xf_kv_append_param_7];\n"
    "  ld.param.u32   %r27, [alien_xf_kv_append_param_8];\n"
    "  ld.param.u32   %r28, [alien_xf_kv_append_param_9];\n"
    "  ld.param.u32   %r10, [alien_xf_kv_append_param_10];\n"
    "  ld.param.u32   %r11, [alien_xf_kv_append_param_11];\n"
    "  ld.param.u32   %r12, [alien_xf_kv_append_param_12];\n"
    "  ld.param.u32   %r13, [alien_xf_kv_append_param_13];\n"
    "  ld.param.u32   %r14, [alien_xf_kv_append_param_14];\n"
    "  ld.param.u32   %r15, [alien_xf_kv_append_param_15];\n"
    "  ld.param.u32   %r16, [alien_xf_kv_append_param_16];\n"
    "  ld.param.u32   %r17, [alien_xf_kv_append_param_17];\n"
    "  cvta.to.global.u64   %rd1, %rd44;\n"
    "  cvta.to.global.u64   %rd2, %rd37;\n"
    "  cvta.to.global.u64   %rd3, %rd43;\n"
    "  shl.b32   %r29, %r11, 1;\n"
    "  add.s32   %r30, %r29, %r10;\n"
    "  cvt.s64.s32   %rd4, %r28;\n"
    "  mul.wide.s32   %rd45, %r28, %r27;\n"
    "  cvt.s64.s32   %rd5, %r30;\n"
    "  mul.lo.s64   %rd46, %rd45, %rd5;\n"
    "  shr.s32   %r31, %r12, 1;\n"
    "  cvt.s64.s32   %rd6, %r31;\n"
    "  mul.lo.s64   %rd47, %rd46, %rd6;\n"
    "  mov.u32 %r18, %ctaid.x;\n"
    "  mov.u32 %r21, %ntid.x;\n"
    "  mul.wide.u32   %rd48, %r21, %r18;\n"
    "  mov.u32 %r24, %tid.x;\n"
    "  cvt.u64.u32   %rd49, %r24;\n"
    "  add.s64   %rd7, %rd48, %rd49;\n"
    "  setp.ge.s64   %p1, %rd7, %rd47;\n"
    "  @%p1 bra   $L__BB11_44;\n"
    "  or.b64    %rd50, %rd7, %rd6;\n"
    "  and.b64    %rd51, %rd50, -4294967296;\n"
    "  setp.eq.s64   %p2, %rd51, 0;\n"
    "  @%p2 bra   $L__BB11_3;\n"
    "  div.s64   %rd124, %rd7, %rd6;\n"
    "  mul.lo.s64   %rd52, %rd124, %rd6;\n"
    "  sub.s64   %rd125, %rd7, %rd52;\n"
    "  bra.uni   $L__BB11_4;\n"
    "$L__BB11_3:\n"
    "  cvt.u32.u64   %r32, %rd6;\n"
    "  cvt.u32.u64   %r33, %rd7;\n"
    "  div.u32   %r34, %r33, %r32;\n"
    "  mul.lo.s32   %r35, %r34, %r32;\n"
    "  sub.s32   %r36, %r33, %r35;\n"
    "  cvt.u64.u32   %rd124, %r34;\n"
    "  cvt.u64.u32   %rd125, %r36;\n"
    "$L__BB11_4:\n"
    "  or.b64    %rd53, %rd124, %rd5;\n"
    "  and.b64    %rd54, %rd53, -4294967296;\n"
    "  setp.eq.s64   %p3, %rd54, 0;\n"
    "  @%p3 bra   $L__BB11_6;\n"
    "  div.s64   %rd126, %rd124, %rd5;\n"
    "  mul.lo.s64   %rd55, %rd126, %rd5;\n"
    "  sub.s64   %rd127, %rd124, %rd55;\n"
    "  bra.uni   $L__BB11_7;\n"
    "$L__BB11_6:\n"
    "  cvt.u32.u64   %r37, %rd5;\n"
    "  cvt.u32.u64   %r38, %rd124;\n"
    "  div.u32   %r39, %r38, %r37;\n"
    "  mul.lo.s32   %r40, %r39, %r37;\n"
    "  sub.s32   %r41, %r38, %r40;\n"
    "  cvt.u64.u32   %rd126, %r39;\n"
    "  cvt.u64.u32   %rd127, %r41;\n"
    "$L__BB11_7:\n"
    "  cvt.u32.u64   %r1, %rd127;\n"
    "  or.b64    %rd56, %rd126, %rd4;\n"
    "  and.b64    %rd57, %rd56, -4294967296;\n"
    "  setp.eq.s64   %p4, %rd57, 0;\n"
    "  @%p4 bra   $L__BB11_9;\n"
    "  div.s64   %rd128, %rd126, %rd4;\n"
    "  mul.lo.s64   %rd58, %rd128, %rd4;\n"
    "  sub.s64   %rd129, %rd126, %rd58;\n"
    "  bra.uni   $L__BB11_10;\n"
    "$L__BB11_9:\n"
    "  cvt.u32.u64   %r42, %rd4;\n"
    "  cvt.u32.u64   %r43, %rd126;\n"
    "  div.u32   %r44, %r43, %r42;\n"
    "  mul.lo.s32   %r45, %r44, %r42;\n"
    "  sub.s32   %r46, %r43, %r45;\n"
    "  cvt.u64.u32   %rd128, %r44;\n"
    "  cvt.u64.u32   %rd129, %r46;\n"
    "$L__BB11_10:\n"
    "  cvt.u32.u64   %r47, %rd125;\n"
    "  mad.lo.s32   %r48, %r1, %r12, %r47;\n"
    "  cvt.s64.s32   %rd26, %rd128;\n"
    "  mul.lo.s64   %rd59, %rd26, %rd4;\n"
    "  cvt.s64.s32   %rd60, %rd129;\n"
    "  add.s64   %rd27, %rd59, %rd60;\n"
    "  cvt.s64.s32   %rd61, %r14;\n"
    "  mul.lo.s64   %rd62, %rd27, %rd61;\n"
    "  cvt.s64.s32   %rd28, %r48;\n"
    "  add.s64   %rd29, %rd62, %rd28;\n"
    "  and.b32    %r2, %r17, 1;\n"
    "  setp.eq.s32   %p5, %r2, 0;\n"
    "  @%p5 bra   $L__BB11_12;\n"
    "  bra.uni   $L__BB11_11;\n"
    "$L__BB11_12:\n"
    "  shl.b64   %rd65, %rd29, 2;\n"
    "  add.s64   %rd66, %rd3, %rd65;\n"
    "  ld.global.f32   %f21, [%rd66];\n"
    "  bra.uni   $L__BB11_13;\n"
    "$L__BB11_11:\n"
    "  shl.b64   %rd63, %rd29, 1;\n"
    "  add.s64   %rd64, %rd3, %rd63;\n"
    "  ld.global.u16   %r50, [%rd64];\n"
    "  shl.b32   %r49, %r50, 16;\n"
    "  mov.b32 %f21, %r49;\n"
    "$L__BB11_13:\n"
    "  add.s64   %rd30, %rd29, %rd6;\n"
    "  @%p5 bra   $L__BB11_15;\n"
    "  bra.uni   $L__BB11_14;\n"
    "$L__BB11_15:\n"
    "  shl.b64   %rd69, %rd30, 2;\n"
    "  add.s64   %rd70, %rd3, %rd69;\n"
    "  ld.global.f32   %f22, [%rd70];\n"
    "  bra.uni   $L__BB11_16;\n"
    "$L__BB11_14:\n"
    "  shl.b64   %rd67, %rd30, 1;\n"
    "  add.s64   %rd68, %rd3, %rd67;\n"
    "  ld.global.u16   %r52, [%rd68];\n"
    "  shl.b32   %r51, %r52, 16;\n"
    "  mov.b32 %f22, %r51;\n"
    "$L__BB11_16:\n"
    "  setp.eq.s64   %p7, %rd37, 0;\n"
    "  @%p7 bra   $L__BB11_24;\n"
    "  and.b32    %r3, %r17, 2;\n"
    "  setp.eq.s32   %p8, %r3, 0;\n"
    "  @%p8 bra   $L__BB11_19;\n"
    "  bra.uni   $L__BB11_18;\n"
    "$L__BB11_19:\n"
    "  shl.b64   %rd73, %rd28, 2;\n"
    "  add.s64   %rd74, %rd2, %rd73;\n"
    "  ld.global.f32   %f40, [%rd74];\n"
    "  bra.uni   $L__BB11_20;\n"
    "$L__BB11_18:\n"
    "  shl.b64   %rd71, %rd28, 1;\n"
    "  add.s64   %rd72, %rd2, %rd71;\n"
    "  ld.global.u16   %r54, [%rd72];\n"
    "  shl.b32   %r53, %r54, 16;\n"
    "  mov.b32 %f40, %r53;\n"
    "$L__BB11_20:\n"
    "  add.f32   %f21, %f21, %f40;\n"
    "  cvt.u32.u64   %r55, %rd6;\n"
    "  cvt.u32.u64   %r56, %rd28;\n"
    "  add.s32   %r57, %r56, %r55;\n"
    "  cvt.s64.s32   %rd31, %r57;\n"
    "  @%p8 bra   $L__BB11_22;\n"
    "  bra.uni   $L__BB11_21;\n"
    "$L__BB11_22:\n"
    "  shl.b64   %rd77, %rd31, 2;\n"
    "  add.s64   %rd78, %rd2, %rd77;\n"
    "  ld.global.f32   %f41, [%rd78];\n"
    "  bra.uni   $L__BB11_23;\n"
    "$L__BB11_21:\n"
    "  shl.b64   %rd75, %rd31, 1;\n"
    "  add.s64   %rd76, %rd2, %rd75;\n"
    "  ld.global.u16   %r59, [%rd76];\n"
    "  shl.b32   %r58, %r59, 16;\n"
    "  mov.b32 %f41, %r58;\n"
    "$L__BB11_23:\n"
    "  add.f32   %f22, %f22, %f41;\n"
    "$L__BB11_24:\n"
    "  setp.eq.s64   %p10, %rd42, 0;\n"
    "  mov.u32   %r69, 0;\n"
    "  @%p10 bra   $L__BB11_26;\n"
    "  cvta.to.global.u64   %rd79, %rd42;\n"
    "  ld.global.u32   %r69, [%rd79];\n"
    "$L__BB11_26:\n"
    "  cvt.u32.u64   %r61, %rd129;\n"
    "  add.s32   %r6, %r69, %r61;\n"
    "  add.s32   %r7, %r11, %r10;\n"
    "  setp.le.s32   %p11, %r7, %r1;\n"
    "  setp.eq.s32   %p12, %r15, 0;\n"
    "  or.pred    %p13, %p12, %p11;\n"
    "  @%p13 bra   $L__BB11_30;\n"
    "  setp.gt.s32   %p14, %r6, -1;\n"
    "  setp.lt.s32   %p15, %r6, %r16;\n"
    "  and.pred    %p16, %p14, %p15;\n"
    "  @%p16 bra   $L__BB11_29;\n"
    "  bra.uni   $L__BB11_28;\n"
    "$L__BB11_29:\n"
    "  cvt.s64.s32   %rd80, %r6;\n"
    "  mul.lo.s64   %rd81, %rd80, %rd6;\n"
    "  cvt.s64.s32   %rd82, %rd125;\n"
    "  add.s64   %rd83, %rd81, %rd82;\n"
    "  cvta.to.global.u64   %rd84, %rd40;\n"
    "  shl.b64   %rd85, %rd83, 2;\n"
    "  add.s64   %rd86, %rd84, %rd85;\n"
    "  cvta.to.global.u64   %rd87, %rd41;\n"
    "  add.s64   %rd88, %rd87, %rd85;\n"
    "  ld.global.f32   %f29, [%rd86];\n"
    "  mul.f32   %f30, %f21, %f29;\n"
    "  ld.global.f32   %f31, [%rd88];\n"
    "  mul.f32   %f32, %f22, %f31;\n"
    "  sub.f32   %f19, %f30, %f32;\n"
    "  mul.f32   %f33, %f21, %f31;\n"
    "  fma.rn.f32   %f22, %f22, %f29, %f33;\n"
    "  mov.f32   %f21, %f19;\n"
    "  bra.uni   $L__BB11_30;\n"
    "$L__BB11_28:\n"
    "  mov.u32   %r63, 2147483647;\n"
    "  mov.b32 %f21, %r63;\n"
    "  mov.b32 %f22, %r63;\n"
    "$L__BB11_30:\n"
    "  setp.lt.s32   %p17, %r1, %r10;\n"
    "  @%p17 bra   $L__BB11_38;\n"
    "  bra.uni   $L__BB11_31;\n"
    "$L__BB11_38:\n"
    "  cvt.s64.s32   %rd109, %r10;\n"
    "  mul.lo.s64   %rd110, %rd27, %rd109;\n"
    "  cvt.s64.s32   %rd111, %rd127;\n"
    "  cvt.s64.s32   %rd112, %rd125;\n"
    "  add.s64   %rd113, %rd110, %rd111;\n"
    "  cvt.s64.s32   %rd114, %r12;\n"
    "  mul.lo.s64   %rd115, %rd113, %rd114;\n"
    "  add.s64   %rd35, %rd115, %rd112;\n"
    "  and.b32    %r9, %r17, 4;\n"
    "  setp.eq.s32   %p24, %r9, 0;\n"
    "  @%p24 bra   $L__BB11_40;\n"
    "  bra.uni   $L__BB11_39;\n"
    "$L__BB11_40:\n"
    "  shl.b64   %rd118, %rd35, 2;\n"
    "  add.s64   %rd119, %rd1, %rd118;\n"
    "  st.global.f32   [%rd119], %f21;\n"
    "  bra.uni   $L__BB11_41;\n"
    "$L__BB11_31:\n"
    "  setp.lt.s32   %p18, %r6, 0;\n"
    "  setp.ge.s32   %p19, %r6, %r13;\n"
    "  or.pred    %p20, %p18, %p19;\n"
    "  @%p20 bra   $L__BB11_44;\n"
    "  setp.gt.s32   %p21, %r7, %r1;\n"
    "  neg.s32   %r64, %r11;\n"
    "  selp.b32   %r65, 0, %r64, %p21;\n"
    "  sub.s32   %r66, %r1, %r10;\n"
    "  add.s32   %r67, %r66, %r65;\n"
    "  cvt.s64.s32   %rd89, %r11;\n"
    "  mul.lo.s64   %rd90, %rd26, %rd89;\n"
    "  cvt.s64.s32   %rd91, %r67;\n"
    "  add.s64   %rd92, %rd90, %rd91;\n"
    "  cvt.s64.s32   %rd93, %r13;\n"
    "  mul.lo.s64   %rd94, %rd92, %rd93;\n"
    "  cvt.s64.s32   %rd95, %r6;\n"
    "  add.s64   %rd96, %rd94, %rd95;\n"
    "  cvt.s64.s32   %rd97, %r12;\n"
    "  mul.lo.s64   %rd98, %rd96, %rd97;\n"
    "  cvt.s64.s32   %rd99, %rd125;\n"
    "  add.s64   %rd32, %rd98, %rd99;\n"
    "  selp.b64   %rd100, %rd38, %rd39, %p21;\n"
    "  cvta.to.global.u64   %rd33, %rd100;\n"
    "  selp.b32   %r68, 8, 16, %p21;\n"
    "  and.b32    %r8, %r68, %r17;\n"
    "  setp.eq.s32   %p22, %r8, 0;\n"
    "  @%p22 bra   $L__BB11_34;\n"
    "  cvt.rn.bf16.f32 %rs1, %f21;\n"
    "  shl.b64   %rd101, %rd32, 1;\n"
    "  add.s64   %rd102, %rd33, %rd101;\n"
    "  st.global.u16   [%rd102], %rs1;\n"
    "  bra.uni   $L__BB11_35;\n"
    "$L__BB11_39:\n"
    "  cvt.rn.bf16.f32 %rs3, %f21;\n"
    "  shl.b64   %rd116, %rd35, 1;\n"
    "  add.s64   %rd117, %rd1, %rd116;\n"
    "  st.global.u16   [%rd117], %rs3;\n"
    "$L__BB11_41:\n"
    "  add.s64   %rd36, %rd35, %rd6;\n"
    "  @%p24 bra   $L__BB11_43;\n"
    "  bra.uni   $L__BB11_42;\n"
    "$L__BB11_43:\n"
    "  shl.b64   %rd122, %rd36, 2;\n"
    "  add.s64   %rd123, %rd1, %rd122;\n"
    "  st.global.f32   [%rd123], %f22;\n"
    "  bra.uni   $L__BB11_44;\n"
    "$L__BB11_42:\n"
    "  cvt.rn.bf16.f32 %rs4, %f22;\n"
    "  shl.b64   %rd120, %rd36, 1;\n"
    "  add.s64   %rd121, %rd1, %rd120;\n"
    "  st.global.u16   [%rd121], %rs4;\n"
    "  bra.uni   $L__BB11_44;\n"
    "$L__BB11_34:\n"
    "  shl.b64   %rd103, %rd32, 2;\n"
    "  add.s64   %rd104, %rd33, %rd103;\n"
    "  st.global.f32   [%rd104], %f21;\n"
    "$L__BB11_35:\n"
    "  add.s64   %rd34, %rd32, %rd6;\n"
    "  @%p22 bra   $L__BB11_37;\n"
    "  cvt.rn.bf16.f32 %rs2, %f22;\n"
    "  shl.b64   %rd105, %rd34, 1;\n"
    "  add.s64   %rd106, %rd33, %rd105;\n"
    "  st.global.u16   [%rd106], %rs2;\n"
    "  bra.uni   $L__BB11_44;\n"
    "$L__BB11_37:\n"
    "  shl.b64   %rd107, %rd34, 2;\n"
    "  add.s64   %rd108, %rd33, %rd107;\n"
    "  st.global.f32   [%rd108], %f22;\n"
    "$L__BB11_44:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry alien_xf_decode_attn(\n"
    ".param .u64 alien_xf_decode_attn_param_0,\n"
    ".param .u64 alien_xf_decode_attn_param_1,\n"
    ".param .u64 alien_xf_decode_attn_param_2,\n"
    ".param .u64 alien_xf_decode_attn_param_3,\n"
    ".param .u64 alien_xf_decode_attn_param_4,\n"
    ".param .u32 alien_xf_decode_attn_param_5,\n"
    ".param .u32 alien_xf_decode_attn_param_6,\n"
    ".param .u32 alien_xf_decode_attn_param_7,\n"
    ".param .u32 alien_xf_decode_attn_param_8,\n"
    ".param .u32 alien_xf_decode_attn_param_9,\n"
    ".param .u32 alien_xf_decode_attn_param_10,\n"
    ".param .f32 alien_xf_decode_attn_param_11,\n"
    ".param .u32 alien_xf_decode_attn_param_12,\n"
    ".param .u32 alien_xf_decode_attn_param_13\n"
    ")\n"
    "{\n"
    ".reg .pred \t%p<165>;\n"
    ".reg .b16 \t%rs<3>;\n"
    ".reg .f32 \t%f<383>;\n"
    ".reg .b32 \t%r<338>;\n"
    ".reg .b64 \t%rd<338>;\n"
    "  ld.param.u64 \t%rd55, [alien_xf_decode_attn_param_0];\n"
    "  ld.param.u64 \t%rd56, [alien_xf_decode_attn_param_1];\n"
    "  ld.param.u64 \t%rd57, [alien_xf_decode_attn_param_2];\n"
    "  ld.param.u64 \t%rd58, [alien_xf_decode_attn_param_3];\n"
    "  ld.param.u64 \t%rd54, [alien_xf_decode_attn_param_4];\n"
    "  ld.param.u32 \t%r79, [alien_xf_decode_attn_param_6];\n"
    "  ld.param.u32 \t%r80, [alien_xf_decode_attn_param_7];\n"
    "  ld.param.u32 \t%r81, [alien_xf_decode_attn_param_8];\n"
    "  ld.param.u32 \t%r82, [alien_xf_decode_attn_param_9];\n"
    "  ld.param.u32 \t%r83, [alien_xf_decode_attn_param_10];\n"
    "  ld.param.f32 \t%f156, [alien_xf_decode_attn_param_11];\n"
    "  ld.param.u32 \t%r84, [alien_xf_decode_attn_param_12];\n"
    "  ld.param.u32 \t%r85, [alien_xf_decode_attn_param_13];\n"
    "  cvta.to.global.u64 \t%rd1, %rd55;\n"
    "  cvta.to.global.u64 \t%rd2, %rd56;\n"
    "  cvta.to.global.u64 \t%rd3, %rd57;\n"
    "  cvta.to.global.u64 \t%rd4, %rd58;\n"
    "  cvt.s64.s32 \t%rd5, %r83;\n"
    "  add.s64 \t%rd6, %rd5, 32;\n"
    "  setp.eq.s64 \t%p1, %rd54, 0;\n"
    "  mov.u32 \t%r319, 0;\n"
    "  @%p1 bra \t$L__BB11_2;\n"
    "  cvta.to.global.u64 \t%rd59, %rd54;\n"
    "  ld.global.u32 \t%r319, [%rd59];\n"
    "$L__BB11_2:\n"
    "  mov.u32 \t%r87, %ctaid.x;\n"
    "  div.s32 \t%r88, %r87, %r80;\n"
    "  mul.lo.s32 \t%r89, %r88, %r80;\n"
    "  sub.s32 \t%r90, %r87, %r89;\n"
    "  div.s32 \t%r91, %r88, %r79;\n"
    "  mul.lo.s32 \t%r92, %r91, %r79;\n"
    "  sub.s32 \t%r93, %r88, %r92;\n"
    "  add.s32 \t%r94, %r93, %r319;\n"
    "  add.s32 \t%r95, %r94, 1;\n"
    "  min.s32 \t%r3, %r95, %r83;\n"
    "  max.s32 \t%r4, %r3, 0;\n"
    "  div.s32 \t%r96, %r80, %r81;\n"
    "  div.s32 \t%r97, %r90, %r96;\n"
    "  mul.wide.s32 \t%rd60, %r91, %r79;\n"
    "  cvt.s64.s32 \t%rd61, %r93;\n"
    "  add.s64 \t%rd62, %rd60, %rd61;\n"
    "  cvt.s64.s32 \t%rd63, %r80;\n"
    "  mul.lo.s64 \t%rd64, %rd62, %rd63;\n"
    "  cvt.s64.s32 \t%rd65, %r90;\n"
    "  add.s64 \t%rd66, %rd64, %rd65;\n"
    "  cvt.s64.s32 \t%rd7, %r82;\n"
    "  mul.lo.s64 \t%rd8, %rd66, %rd7;\n"
    "  mul.wide.s32 \t%rd67, %r91, %r81;\n"
    "  cvt.s64.s32 \t%rd68, %r97;\n"
    "  add.s64 \t%rd69, %rd67, %rd68;\n"
    "  mul.lo.s64 \t%rd70, %rd5, %rd7;\n"
    "  mul.lo.s64 \t%rd9, %rd70, %rd69;\n"
    "  mov.u32 \t%r332, %tid.x;\n"
    "  div.u32 \t%r7, %r332, %r84;\n"
    "  mul.lo.s32 \t%r98, %r7, %r84;\n"
    "  sub.s32 \t%r6, %r332, %r98;\n"
    "  mov.u32 \t%r8, %ntid.x;\n"
    "  div.u32 \t%r9, %r8, %r84;\n"
    "  and.b32  \t%r99, %r85, 1;\n"
    "  setp.eq.b32 \t%p2, %r99, 1;\n"
    "  mov.pred \t%p3, 0;\n"
    "  xor.pred  \t%p4, %p2, %p3;\n"
    "  not.pred \t%p5, %p4;\n"
    "  @%p5 bra \t$L__BB11_19;\n"
    "  bra.uni \t$L__BB11_3;\n"
    "$L__BB11_19:\n"
    "  setp.ge.s32 \t%p14, %r6, %r82;\n"
    "  mov.f32 \t%f327, 0f00000000;\n"
    "  mov.f32 \t%f328, %f327;\n"
    "  @%p14 bra \t$L__BB11_21;\n"
    "  cvt.s64.s32 \t%rd103, %r6;\n"
    "  add.s64 \t%rd104, %rd8, %rd103;\n"
    "  shl.b64 \t%rd105, %rd104, 2;\n"
    "  add.s64 \t%rd106, %rd1, %rd105;\n"
    "  ld.global.f32 \t%f328, [%rd106];\n"
    "$L__BB11_21:\n"
    "  add.s32 \t%r17, %r6, %r84;\n"
    "  setp.ge.s32 \t%p15, %r17, %r82;\n"
    "  @%p15 bra \t$L__BB11_23;\n"
    "  cvt.s64.s32 \t%rd107, %r17;\n"
    "  add.s64 \t%rd108, %rd8, %rd107;\n"
    "  shl.b64 \t%rd109, %rd108, 2;\n"
    "  add.s64 \t%rd110, %rd1, %rd109;\n"
    "  ld.global.f32 \t%f327, [%rd110];\n"
    "$L__BB11_23:\n"
    "  add.s32 \t%r18, %r17, %r84;\n"
    "  setp.ge.s32 \t%p16, %r18, %r82;\n"
    "  mov.f32 \t%f325, 0f00000000;\n"
    "  mov.f32 \t%f326, %f325;\n"
    "  @%p16 bra \t$L__BB11_25;\n"
    "  cvt.s64.s32 \t%rd111, %r18;\n"
    "  add.s64 \t%rd112, %rd8, %rd111;\n"
    "  shl.b64 \t%rd113, %rd112, 2;\n"
    "  add.s64 \t%rd114, %rd1, %rd113;\n"
    "  ld.global.f32 \t%f326, [%rd114];\n"
    "$L__BB11_25:\n"
    "  add.s32 \t%r19, %r18, %r84;\n"
    "  setp.ge.s32 \t%p17, %r19, %r82;\n"
    "  @%p17 bra \t$L__BB11_27;\n"
    "  cvt.s64.s32 \t%rd115, %r19;\n"
    "  add.s64 \t%rd116, %rd8, %rd115;\n"
    "  shl.b64 \t%rd117, %rd116, 2;\n"
    "  add.s64 \t%rd118, %rd1, %rd117;\n"
    "  ld.global.f32 \t%f325, [%rd118];\n"
    "$L__BB11_27:\n"
    "  add.s32 \t%r20, %r19, %r84;\n"
    "  setp.ge.s32 \t%p18, %r20, %r82;\n"
    "  mov.f32 \t%f323, 0f00000000;\n"
    "  mov.f32 \t%f324, %f323;\n"
    "  @%p18 bra \t$L__BB11_29;\n"
    "  cvt.s64.s32 \t%rd119, %r20;\n"
    "  add.s64 \t%rd120, %rd8, %rd119;\n"
    "  shl.b64 \t%rd121, %rd120, 2;\n"
    "  add.s64 \t%rd122, %rd1, %rd121;\n"
    "  ld.global.f32 \t%f324, [%rd122];\n"
    "$L__BB11_29:\n"
    "  add.s32 \t%r21, %r20, %r84;\n"
    "  setp.ge.s32 \t%p19, %r21, %r82;\n"
    "  @%p19 bra \t$L__BB11_31;\n"
    "  cvt.s64.s32 \t%rd123, %r21;\n"
    "  add.s64 \t%rd124, %rd8, %rd123;\n"
    "  shl.b64 \t%rd125, %rd124, 2;\n"
    "  add.s64 \t%rd126, %rd1, %rd125;\n"
    "  ld.global.f32 \t%f323, [%rd126];\n"
    "$L__BB11_31:\n"
    "  add.s32 \t%r22, %r21, %r84;\n"
    "  setp.ge.s32 \t%p20, %r22, %r82;\n"
    "  mov.f32 \t%f321, 0f00000000;\n"
    "  mov.f32 \t%f322, %f321;\n"
    "  @%p20 bra \t$L__BB11_33;\n"
    "  cvt.s64.s32 \t%rd127, %r22;\n"
    "  add.s64 \t%rd128, %rd8, %rd127;\n"
    "  shl.b64 \t%rd129, %rd128, 2;\n"
    "  add.s64 \t%rd130, %rd1, %rd129;\n"
    "  ld.global.f32 \t%f322, [%rd130];\n"
    "$L__BB11_33:\n"
    "  add.s32 \t%r23, %r22, %r84;\n"
    "  setp.ge.s32 \t%p21, %r23, %r82;\n"
    "  @%p21 bra \t$L__BB11_35;\n"
    "  cvt.s64.s32 \t%rd131, %r23;\n"
    "  add.s64 \t%rd132, %rd8, %rd131;\n"
    "  shl.b64 \t%rd133, %rd132, 2;\n"
    "  add.s64 \t%rd134, %rd1, %rd133;\n"
    "  ld.global.f32 \t%f321, [%rd134];\n"
    "  bra.uni \t$L__BB11_35;\n"
    "$L__BB11_3:\n"
    "  setp.ge.s32 \t%p6, %r6, %r82;\n"
    "  mov.f32 \t%f327, 0f00000000;\n"
    "  mov.f32 \t%f328, %f327;\n"
    "  @%p6 bra \t$L__BB11_5;\n"
    "  cvt.s64.s32 \t%rd71, %r6;\n"
    "  add.s64 \t%rd72, %rd8, %rd71;\n"
    "  shl.b64 \t%rd73, %rd72, 1;\n"
    "  add.s64 \t%rd74, %rd1, %rd73;\n"
    "  ld.global.u16 \t%r100, [%rd74];\n"
    "  shl.b32 \t%r101, %r100, 16;\n"
    "  mov.b32 \t%f328, %r101;\n"
    "$L__BB11_5:\n"
    "  add.s32 \t%r10, %r6, %r84;\n"
    "  setp.ge.s32 \t%p7, %r10, %r82;\n"
    "  @%p7 bra \t$L__BB11_7;\n"
    "  cvt.s64.s32 \t%rd75, %r10;\n"
    "  add.s64 \t%rd76, %rd8, %rd75;\n"
    "  shl.b64 \t%rd77, %rd76, 1;\n"
    "  add.s64 \t%rd78, %rd1, %rd77;\n"
    "  ld.global.u16 \t%r102, [%rd78];\n"
    "  shl.b32 \t%r103, %r102, 16;\n"
    "  mov.b32 \t%f327, %r103;\n"
    "$L__BB11_7:\n"
    "  add.s32 \t%r11, %r10, %r84;\n"
    "  setp.ge.s32 \t%p8, %r11, %r82;\n"
    "  mov.f32 \t%f325, 0f00000000;\n"
    "  mov.f32 \t%f326, %f325;\n"
    "  @%p8 bra \t$L__BB11_9;\n"
    "  cvt.s64.s32 \t%rd79, %r11;\n"
    "  add.s64 \t%rd80, %rd8, %rd79;\n"
    "  shl.b64 \t%rd81, %rd80, 1;\n"
    "  add.s64 \t%rd82, %rd1, %rd81;\n"
    "  ld.global.u16 \t%r104, [%rd82];\n"
    "  shl.b32 \t%r105, %r104, 16;\n"
    "  mov.b32 \t%f326, %r105;\n"
    "$L__BB11_9:\n"
    "  add.s32 \t%r12, %r11, %r84;\n"
    "  setp.ge.s32 \t%p9, %r12, %r82;\n"
    "  @%p9 bra \t$L__BB11_11;\n"
    "  cvt.s64.s32 \t%rd83, %r12;\n"
    "  add.s64 \t%rd84, %rd8, %rd83;\n"
    "  shl.b64 \t%rd85, %rd84, 1;\n"
    "  add.s64 \t%rd86, %rd1, %rd85;\n"
    "  ld.global.u16 \t%r106, [%rd86];\n"
    "  shl.b32 \t%r107, %r106, 16;\n"
    "  mov.b32 \t%f325, %r107;\n"
    "$L__BB11_11:\n"
    "  add.s32 \t%r13, %r12, %r84;\n"
    "  setp.ge.s32 \t%p10, %r13, %r82;\n"
    "  mov.f32 \t%f323, 0f00000000;\n"
    "  mov.f32 \t%f324, %f323;\n"
    "  @%p10 bra \t$L__BB11_13;\n"
    "  cvt.s64.s32 \t%rd87, %r13;\n"
    "  add.s64 \t%rd88, %rd8, %rd87;\n"
    "  shl.b64 \t%rd89, %rd88, 1;\n"
    "  add.s64 \t%rd90, %rd1, %rd89;\n"
    "  ld.global.u16 \t%r108, [%rd90];\n"
    "  shl.b32 \t%r109, %r108, 16;\n"
    "  mov.b32 \t%f324, %r109;\n"
    "$L__BB11_13:\n"
    "  add.s32 \t%r14, %r13, %r84;\n"
    "  setp.ge.s32 \t%p11, %r14, %r82;\n"
    "  @%p11 bra \t$L__BB11_15;\n"
    "  cvt.s64.s32 \t%rd91, %r14;\n"
    "  add.s64 \t%rd92, %rd8, %rd91;\n"
    "  shl.b64 \t%rd93, %rd92, 1;\n"
    "  add.s64 \t%rd94, %rd1, %rd93;\n"
    "  ld.global.u16 \t%r110, [%rd94];\n"
    "  shl.b32 \t%r111, %r110, 16;\n"
    "  mov.b32 \t%f323, %r111;\n"
    "$L__BB11_15:\n"
    "  add.s32 \t%r15, %r14, %r84;\n"
    "  setp.ge.s32 \t%p12, %r15, %r82;\n"
    "  mov.f32 \t%f321, 0f00000000;\n"
    "  mov.f32 \t%f322, %f321;\n"
    "  @%p12 bra \t$L__BB11_17;\n"
    "  cvt.s64.s32 \t%rd95, %r15;\n"
    "  add.s64 \t%rd96, %rd8, %rd95;\n"
    "  shl.b64 \t%rd97, %rd96, 1;\n"
    "  add.s64 \t%rd98, %rd1, %rd97;\n"
    "  ld.global.u16 \t%r112, [%rd98];\n"
    "  shl.b32 \t%r113, %r112, 16;\n"
    "  mov.b32 \t%f322, %r113;\n"
    "$L__BB11_17:\n"
    "  add.s32 \t%r16, %r15, %r84;\n"
    "  setp.ge.s32 \t%p13, %r16, %r82;\n"
    "  @%p13 bra \t$L__BB11_35;\n"
    "  cvt.s64.s32 \t%rd99, %r16;\n"
    "  add.s64 \t%rd100, %rd8, %rd99;\n"
    "  shl.b64 \t%rd101, %rd100, 1;\n"
    "  add.s64 \t%rd102, %rd1, %rd101;\n"
    "  ld.global.u16 \t%r114, [%rd102];\n"
    "  shl.b32 \t%r115, %r114, 16;\n"
    "  mov.b32 \t%f321, %r115;\n"
    "$L__BB11_35:\n"
    "  setp.lt.s32 \t%p22, %r3, 1;\n"
    "  @%p22 bra \t$L__BB11_83;\n"
    "  and.b32  \t%r116, %r85, 2;\n"
    "  setp.eq.s32 \t%p23, %r116, 0;\n"
    "  cvt.s64.s32 \t%rd10, %r6;\n"
    "  add.s32 \t%r117, %r6, %r84;\n"
    "  cvt.s64.s32 \t%rd11, %r117;\n"
    "  add.s32 \t%r118, %r117, %r84;\n"
    "  cvt.s64.s32 \t%rd12, %r118;\n"
    "  add.s32 \t%r119, %r118, %r84;\n"
    "  cvt.s64.s32 \t%rd13, %r119;\n"
    "  add.s32 \t%r120, %r119, %r84;\n"
    "  cvt.s64.s32 \t%rd14, %r120;\n"
    "  add.s32 \t%r121, %r120, %r84;\n"
    "  cvt.s64.s32 \t%rd15, %r121;\n"
    "  add.s32 \t%r122, %r121, %r84;\n"
    "  cvt.s64.s32 \t%rd16, %r122;\n"
    "  add.s32 \t%r123, %r122, %r84;\n"
    "  cvt.s64.s32 \t%rd17, %r123;\n"
    "  @%p23 bra \t$L__BB11_60;\n"
    "  bra.uni \t$L__BB11_37;\n"
    "$L__BB11_60:\n"
    "  mov.u32 \t%r322, 0;\n"
    "$L__BB11_61:\n"
    "  add.s32 \t%r162, %r322, %r7;\n"
    "  setp.ge.s32 \t%p55, %r162, %r4;\n"
    "  cvt.s64.s32 \t%rd20, %r162;\n"
    "  mul.lo.s64 \t%rd163, %rd20, %rd7;\n"
    "  add.s64 \t%rd21, %rd163, %rd9;\n"
    "  setp.ge.s32 \t%p56, %r6, %r82;\n"
    "  mov.f32 \t%f340, 0f00000000;\n"
    "  or.pred  \t%p57, %p55, %p56;\n"
    "  @%p57 bra \t$L__BB11_63;\n"
    "  add.s64 \t%rd164, %rd21, %rd10;\n"
    "  shl.b64 \t%rd165, %rd164, 2;\n"
    "  add.s64 \t%rd166, %rd2, %rd165;\n"
    "  ld.global.f32 \t%f185, [%rd166];\n"
    "  fma.rn.f32 \t%f340, %f328, %f185, 0f00000000;\n"
    "$L__BB11_63:\n"
    "  add.s32 \t%r317, %r322, %r7;\n"
    "  cvt.s64.s32 \t%rd336, %r317;\n"
    "  cvt.u32.u64 \t%r163, %rd336;\n"
    "  setp.ge.s32 \t%p58, %r163, %r4;\n"
    "  cvt.u32.u64 \t%r164, %rd11;\n"
    "  setp.ge.s32 \t%p59, %r164, %r82;\n"
    "  or.pred  \t%p60, %p58, %p59;\n"
    "  @%p60 bra \t$L__BB11_65;\n"
    "  add.s64 \t%rd167, %rd21, %rd11;\n"
    "  shl.b64 \t%rd168, %rd167, 2;\n"
    "  add.s64 \t%rd169, %rd2, %rd168;\n"
    "  ld.global.f32 \t%f186, [%rd169];\n"
    "  fma.rn.f32 \t%f340, %f327, %f186, %f340;\n"
    "$L__BB11_65:\n"
    "  cvt.u32.u64 \t%r166, %rd12;\n"
    "  setp.ge.s32 \t%p62, %r166, %r82;\n"
    "  or.pred  \t%p63, %p58, %p62;\n"
    "  @%p63 bra \t$L__BB11_67;\n"
    "  add.s64 \t%rd170, %rd21, %rd12;\n"
    "  shl.b64 \t%rd171, %rd170, 2;\n"
    "  add.s64 \t%rd172, %rd2, %rd171;\n"
    "  ld.global.f32 \t%f187, [%rd172];\n"
    "  fma.rn.f32 \t%f340, %f326, %f187, %f340;\n"
    "$L__BB11_67:\n"
    "  cvt.u32.u64 \t%r168, %rd13;\n"
    "  setp.ge.s32 \t%p65, %r168, %r82;\n"
    "  or.pred  \t%p66, %p58, %p65;\n"
    "  @%p66 bra \t$L__BB11_69;\n"
    "  add.s64 \t%rd173, %rd21, %rd13;\n"
    "  shl.b64 \t%rd174, %rd173, 2;\n"
    "  add.s64 \t%rd175, %rd2, %rd174;\n"
    "  ld.global.f32 \t%f188, [%rd175];\n"
    "  fma.rn.f32 \t%f340, %f325, %f188, %f340;\n"
    "$L__BB11_69:\n"
    "  cvt.u32.u64 \t%r170, %rd14;\n"
    "  setp.ge.s32 \t%p68, %r170, %r82;\n"
    "  or.pred  \t%p69, %p58, %p68;\n"
    "  @%p69 bra \t$L__BB11_71;\n"
    "  add.s64 \t%rd176, %rd21, %rd14;\n"
    "  shl.b64 \t%rd177, %rd176, 2;\n"
    "  add.s64 \t%rd178, %rd2, %rd177;\n"
    "  ld.global.f32 \t%f189, [%rd178];\n"
    "  fma.rn.f32 \t%f340, %f324, %f189, %f340;\n"
    "$L__BB11_71:\n"
    "  cvt.u32.u64 \t%r172, %rd15;\n"
    "  setp.ge.s32 \t%p71, %r172, %r82;\n"
    "  or.pred  \t%p72, %p58, %p71;\n"
    "  @%p72 bra \t$L__BB11_73;\n"
    "  add.s64 \t%rd179, %rd21, %rd15;\n"
    "  shl.b64 \t%rd180, %rd179, 2;\n"
    "  add.s64 \t%rd181, %rd2, %rd180;\n"
    "  ld.global.f32 \t%f190, [%rd181];\n"
    "  fma.rn.f32 \t%f340, %f323, %f190, %f340;\n"
    "$L__BB11_73:\n"
    "  cvt.u32.u64 \t%r174, %rd16;\n"
    "  setp.ge.s32 \t%p74, %r174, %r82;\n"
    "  or.pred  \t%p75, %p58, %p74;\n"
    "  @%p75 bra \t$L__BB11_75;\n"
    "  add.s64 \t%rd182, %rd21, %rd16;\n"
    "  shl.b64 \t%rd183, %rd182, 2;\n"
    "  add.s64 \t%rd184, %rd2, %rd183;\n"
    "  ld.global.f32 \t%f191, [%rd184];\n"
    "  fma.rn.f32 \t%f340, %f322, %f191, %f340;\n"
    "$L__BB11_75:\n"
    "  cvt.u32.u64 \t%r176, %rd17;\n"
    "  setp.ge.s32 \t%p77, %r176, %r82;\n"
    "  or.pred  \t%p78, %p58, %p77;\n"
    "  @%p78 bra \t$L__BB11_77;\n"
    "  add.s64 \t%rd185, %rd21, %rd17;\n"
    "  shl.b64 \t%rd186, %rd185, 2;\n"
    "  add.s64 \t%rd187, %rd2, %rd186;\n"
    "  ld.global.f32 \t%f192, [%rd187];\n"
    "  fma.rn.f32 \t%f340, %f321, %f192, %f340;\n"
    "$L__BB11_77:\n"
    "  setp.lt.s32 \t%p79, %r84, 2;\n"
    "  @%p79 bra \t$L__BB11_80;\n"
    "  mov.u32 \t%r323, %r84;\n"
    "$L__BB11_79:\n"
    "  mov.b32 \t%r177, %f340;\n"
    "  shr.s32 \t%r30, %r323, 1;\n"
    "  mov.u32 \t%r178, 31;\n"
    "  mov.u32 \t%r179, -1;\n"
    "  shfl.sync.bfly.b32 \t%r180|%p80, %r177, %r30, %r178, %r179;\n"
    "  mov.b32 \t%f193, %r180;\n"
    "  add.f32 \t%f340, %f340, %f193;\n"
    "  setp.gt.s32 \t%p81, %r323, 3;\n"
    "  mov.u32 \t%r323, %r30;\n"
    "  @%p81 bra \t$L__BB11_79;\n"
    "$L__BB11_80:\n"
    "  setp.ne.s32 \t%p83, %r6, 0;\n"
    "  or.pred  \t%p84, %p83, %p58;\n"
    "  @%p84 bra \t$L__BB11_82;\n"
    "  add.s32 \t%r318, %r322, %r7;\n"
    "  cvt.s64.s32 \t%rd337, %r318;\n"
    "  mul.f32 \t%f194, %f340, %f156;\n"
    "  shl.b64 \t%rd188, %rd337, 2;\n"
    "  mov.u64 \t%rd189, sm;\n"
    "  add.s64 \t%rd190, %rd189, %rd188;\n"
    "  st.shared.f32 \t[%rd190], %f194;\n"
    "$L__BB11_82:\n"
    "  add.s32 \t%r322, %r322, %r9;\n"
    "  setp.lt.s32 \t%p85, %r322, %r4;\n"
    "  @%p85 bra \t$L__BB11_61;\n"
    "  bra.uni \t$L__BB11_83;\n"
    "$L__BB11_37:\n"
    "  mov.u32 \t%r320, 0;\n"
    "$L__BB11_38:\n"
    "  add.s32 \t%r125, %r320, %r7;\n"
    "  setp.ge.s32 \t%p24, %r125, %r4;\n"
    "  cvt.s64.s32 \t%rd18, %r125;\n"
    "  mul.lo.s64 \t%rd135, %rd18, %rd7;\n"
    "  add.s64 \t%rd19, %rd135, %rd9;\n"
    "  setp.ge.s32 \t%p25, %r6, %r82;\n"
    "  mov.f32 \t%f330, 0f00000000;\n"
    "  or.pred  \t%p26, %p24, %p25;\n"
    "  @%p26 bra \t$L__BB11_40;\n"
    "  add.s64 \t%rd136, %rd19, %rd10;\n"
    "  shl.b64 \t%rd137, %rd136, 1;\n"
    "  add.s64 \t%rd138, %rd2, %rd137;\n"
    "  ld.global.u16 \t%r126, [%rd138];\n"
    "  shl.b32 \t%r127, %r126, 16;\n"
    "  mov.b32 \t%f174, %r127;\n"
    "  fma.rn.f32 \t%f330, %f328, %f174, 0f00000000;\n"
    "$L__BB11_40:\n"
    "  add.s32 \t%r315, %r320, %r7;\n"
    "  cvt.s64.s32 \t%rd334, %r315;\n"
    "  cvt.u32.u64 \t%r128, %rd334;\n"
    "  setp.ge.s32 \t%p27, %r128, %r4;\n"
    "  cvt.u32.u64 \t%r129, %rd11;\n"
    "  setp.ge.s32 \t%p28, %r129, %r82;\n"
    "  or.pred  \t%p29, %p27, %p28;\n"
    "  @%p29 bra \t$L__BB11_42;\n"
    "  add.s64 \t%rd139, %rd19, %rd11;\n"
    "  shl.b64 \t%rd140, %rd139, 1;\n"
    "  add.s64 \t%rd141, %rd2, %rd140;\n"
    "  ld.global.u16 \t%r130, [%rd141];\n"
    "  shl.b32 \t%r131, %r130, 16;\n"
    "  mov.b32 \t%f175, %r131;\n"
    "  fma.rn.f32 \t%f330, %f327, %f175, %f330;\n"
    "$L__BB11_42:\n"
    "  cvt.u32.u64 \t%r133, %rd12;\n"
    "  setp.ge.s32 \t%p31, %r133, %r82;\n"
    "  or.pred  \t%p32, %p27, %p31;\n"
    "  @%p32 bra \t$L__BB11_44;\n"
    "  add.s64 \t%rd142, %rd19, %rd12;\n"
    "  shl.b64 \t%rd143, %rd142, 1;\n"
    "  add.s64 \t%rd144, %rd2, %rd143;\n"
    "  ld.global.u16 \t%r134, [%rd144];\n"
    "  shl.b32 \t%r135, %r134, 16;\n"
    "  mov.b32 \t%f176, %r135;\n"
    "  fma.rn.f32 \t%f330, %f326, %f176, %f330;\n"
    "$L__BB11_44:\n"
    "  cvt.u32.u64 \t%r137, %rd13;\n"
    "  setp.ge.s32 \t%p34, %r137, %r82;\n"
    "  or.pred  \t%p35, %p27, %p34;\n"
    "  @%p35 bra \t$L__BB11_46;\n"
    "  add.s64 \t%rd145, %rd19, %rd13;\n"
    "  shl.b64 \t%rd146, %rd145, 1;\n"
    "  add.s64 \t%rd147, %rd2, %rd146;\n"
    "  ld.global.u16 \t%r138, [%rd147];\n"
    "  shl.b32 \t%r139, %r138, 16;\n"
    "  mov.b32 \t%f177, %r139;\n"
    "  fma.rn.f32 \t%f330, %f325, %f177, %f330;\n"
    "$L__BB11_46:\n"
    "  cvt.u32.u64 \t%r141, %rd14;\n"
    "  setp.ge.s32 \t%p37, %r141, %r82;\n"
    "  or.pred  \t%p38, %p27, %p37;\n"
    "  @%p38 bra \t$L__BB11_48;\n"
    "  add.s64 \t%rd148, %rd19, %rd14;\n"
    "  shl.b64 \t%rd149, %rd148, 1;\n"
    "  add.s64 \t%rd150, %rd2, %rd149;\n"
    "  ld.global.u16 \t%r142, [%rd150];\n"
    "  shl.b32 \t%r143, %r142, 16;\n"
    "  mov.b32 \t%f178, %r143;\n"
    "  fma.rn.f32 \t%f330, %f324, %f178, %f330;\n"
    "$L__BB11_48:\n"
    "  cvt.u32.u64 \t%r145, %rd15;\n"
    "  setp.ge.s32 \t%p40, %r145, %r82;\n"
    "  or.pred  \t%p41, %p27, %p40;\n"
    "  @%p41 bra \t$L__BB11_50;\n"
    "  add.s64 \t%rd151, %rd19, %rd15;\n"
    "  shl.b64 \t%rd152, %rd151, 1;\n"
    "  add.s64 \t%rd153, %rd2, %rd152;\n"
    "  ld.global.u16 \t%r146, [%rd153];\n"
    "  shl.b32 \t%r147, %r146, 16;\n"
    "  mov.b32 \t%f179, %r147;\n"
    "  fma.rn.f32 \t%f330, %f323, %f179, %f330;\n"
    "$L__BB11_50:\n"
    "  cvt.u32.u64 \t%r149, %rd16;\n"
    "  setp.ge.s32 \t%p43, %r149, %r82;\n"
    "  or.pred  \t%p44, %p27, %p43;\n"
    "  @%p44 bra \t$L__BB11_52;\n"
    "  add.s64 \t%rd154, %rd19, %rd16;\n"
    "  shl.b64 \t%rd155, %rd154, 1;\n"
    "  add.s64 \t%rd156, %rd2, %rd155;\n"
    "  ld.global.u16 \t%r150, [%rd156];\n"
    "  shl.b32 \t%r151, %r150, 16;\n"
    "  mov.b32 \t%f180, %r151;\n"
    "  fma.rn.f32 \t%f330, %f322, %f180, %f330;\n"
    "$L__BB11_52:\n"
    "  cvt.u32.u64 \t%r153, %rd17;\n"
    "  setp.ge.s32 \t%p46, %r153, %r82;\n"
    "  or.pred  \t%p47, %p27, %p46;\n"
    "  @%p47 bra \t$L__BB11_54;\n"
    "  add.s64 \t%rd157, %rd19, %rd17;\n"
    "  shl.b64 \t%rd158, %rd157, 1;\n"
    "  add.s64 \t%rd159, %rd2, %rd158;\n"
    "  ld.global.u16 \t%r154, [%rd159];\n"
    "  shl.b32 \t%r155, %r154, 16;\n"
    "  mov.b32 \t%f181, %r155;\n"
    "  fma.rn.f32 \t%f330, %f321, %f181, %f330;\n"
    "$L__BB11_54:\n"
    "  setp.lt.s32 \t%p48, %r84, 2;\n"
    "  @%p48 bra \t$L__BB11_57;\n"
    "  mov.u32 \t%r321, %r84;\n"
    "$L__BB11_56:\n"
    "  mov.b32 \t%r156, %f330;\n"
    "  shr.s32 \t%r26, %r321, 1;\n"
    "  mov.u32 \t%r157, 31;\n"
    "  mov.u32 \t%r158, -1;\n"
    "  shfl.sync.bfly.b32 \t%r159|%p49, %r156, %r26, %r157, %r158;\n"
    "  mov.b32 \t%f182, %r159;\n"
    "  add.f32 \t%f330, %f330, %f182;\n"
    "  setp.gt.s32 \t%p50, %r321, 3;\n"
    "  mov.u32 \t%r321, %r26;\n"
    "  @%p50 bra \t$L__BB11_56;\n"
    "$L__BB11_57:\n"
    "  setp.ne.s32 \t%p52, %r6, 0;\n"
    "  or.pred  \t%p53, %p52, %p27;\n"
    "  @%p53 bra \t$L__BB11_59;\n"
    "  add.s32 \t%r316, %r320, %r7;\n"
    "  cvt.s64.s32 \t%rd335, %r316;\n"
    "  mul.f32 \t%f183, %f330, %f156;\n"
    "  shl.b64 \t%rd160, %rd335, 2;\n"
    "  mov.u64 \t%rd161, sm;\n"
    "  add.s64 \t%rd162, %rd161, %rd160;\n"
    "  st.shared.f32 \t[%rd162], %f183;\n"
    "$L__BB11_59:\n"
    "  add.s32 \t%r320, %r320, %r9;\n"
    "  setp.lt.s32 \t%p54, %r320, %r4;\n"
    "  @%p54 bra \t$L__BB11_38;\n"
    "$L__BB11_83:\n"
    "  bar.sync \t0;\n"
    "  setp.ge.s32 \t%p86, %r332, %r4;\n"
    "  mov.f32 \t%f350, 0fFF800000;\n"
    "  @%p86 bra \t$L__BB11_86;\n"
    "  mov.f32 \t%f350, 0fFF800000;\n"
    "  mov.u64 \t%rd192, sm;\n"
    "  mov.u32 \t%r324, %r332;\n"
    "$L__BB11_85:\n"
    ".pragma \"nounroll\";\n"
    "  mul.wide.s32 \t%rd191, %r324, 4;\n"
    "  add.s64 \t%rd193, %rd192, %rd191;\n"
    "  ld.shared.f32 \t%f199, [%rd193];\n"
    "  max.NaN.f32 %f350, %f350, %f199;\n"
    "  add.s32 \t%r324, %r324, %r8;\n"
    "  setp.lt.s32 \t%p87, %r324, %r4;\n"
    "  @%p87 bra \t$L__BB11_85;\n"
    "$L__BB11_86:\n"
    "  mov.b32 \t%r182, %f350;\n"
    "  mov.u32 \t%r183, 31;\n"
    "  mov.u32 \t%r184, 16;\n"
    "  mov.u32 \t%r185, -1;\n"
    "  shfl.sync.bfly.b32 \t%r186|%p88, %r182, %r184, %r183, %r185;\n"
    "  mov.b32 \t%f202, %r186;\n"
    "  max.NaN.f32 %f200, %f350, %f202;\n"
    "  mov.b32 \t%r187, %f200;\n"
    "  mov.u32 \t%r188, 8;\n"
    "  shfl.sync.bfly.b32 \t%r189|%p89, %r187, %r188, %r183, %r185;\n"
    "  mov.b32 \t%f205, %r189;\n"
    "  max.NaN.f32 %f203, %f200, %f205;\n"
    "  mov.b32 \t%r190, %f203;\n"
    "  mov.u32 \t%r191, 4;\n"
    "  shfl.sync.bfly.b32 \t%r192|%p90, %r190, %r191, %r183, %r185;\n"
    "  mov.b32 \t%f208, %r192;\n"
    "  max.NaN.f32 %f206, %f203, %f208;\n"
    "  mov.b32 \t%r193, %f206;\n"
    "  mov.u32 \t%r194, 2;\n"
    "  shfl.sync.bfly.b32 \t%r195|%p91, %r193, %r194, %r183, %r185;\n"
    "  mov.b32 \t%f211, %r195;\n"
    "  max.NaN.f32 %f209, %f206, %f211;\n"
    "  mov.b32 \t%r196, %f209;\n"
    "  mov.u32 \t%r197, 1;\n"
    "  shfl.sync.bfly.b32 \t%r198|%p92, %r196, %r197, %r183, %r185;\n"
    "  mov.b32 \t%f214, %r198;\n"
    "  max.NaN.f32 %f212, %f209, %f214;\n"
    "  add.s32 \t%r199, %r8, 31;\n"
    "  shr.u32 \t%r34, %r199, 5;\n"
    "  bar.sync \t0;\n"
    "  and.b32  \t%r35, %r332, 31;\n"
    "  setp.ne.s32 \t%p93, %r35, 0;\n"
    "  shr.u32 \t%r200, %r332, 5;\n"
    "  cvt.u64.u32 \t%rd194, %r200;\n"
    "  add.s64 \t%rd195, %rd5, %rd194;\n"
    "  shl.b64 \t%rd196, %rd195, 2;\n"
    "  mov.u64 \t%rd197, sm;\n"
    "  add.s64 \t%rd22, %rd197, %rd196;\n"
    "  @%p93 bra \t$L__BB11_88;\n"
    "  st.shared.f32 \t[%rd22], %f212;\n"
    "$L__BB11_88:\n"
    "  bar.sync \t0;\n"
    "  cvt.u64.u32 \t%rd198, %r35;\n"
    "  add.s64 \t%rd199, %rd5, %rd198;\n"
    "  shl.b64 \t%rd200, %rd199, 2;\n"
    "  add.s64 \t%rd23, %rd197, %rd200;\n"
    "  setp.ge.u32 \t%p94, %r35, %r34;\n"
    "  mov.f32 \t%f351, 0fFF800000;\n"
    "  @%p94 bra \t$L__BB11_90;\n"
    "  ld.shared.f32 \t%f351, [%rd23];\n"
    "$L__BB11_90:\n"
    "  mov.b32 \t%r201, %f351;\n"
    "  mov.u32 \t%r202, 31;\n"
    "  mov.u32 \t%r203, 16;\n"
    "  mov.u32 \t%r204, -1;\n"
    "  shfl.sync.bfly.b32 \t%r205|%p95, %r201, %r203, %r202, %r204;\n"
    "  mov.b32 \t%f218, %r205;\n"
    "  max.NaN.f32 %f216, %f351, %f218;\n"
    "  mov.b32 \t%r206, %f216;\n"
    "  mov.u32 \t%r207, 8;\n"
    "  shfl.sync.bfly.b32 \t%r208|%p96, %r206, %r207, %r202, %r204;\n"
    "  mov.b32 \t%f221, %r208;\n"
    "  max.NaN.f32 %f219, %f216, %f221;\n"
    "  mov.b32 \t%r209, %f219;\n"
    "  mov.u32 \t%r210, 4;\n"
    "  shfl.sync.bfly.b32 \t%r211|%p97, %r209, %r210, %r202, %r204;\n"
    "  mov.b32 \t%f224, %r211;\n"
    "  max.NaN.f32 %f222, %f219, %f224;\n"
    "  mov.b32 \t%r212, %f222;\n"
    "  mov.u32 \t%r213, 2;\n"
    "  shfl.sync.bfly.b32 \t%r214|%p98, %r212, %r213, %r202, %r204;\n"
    "  mov.b32 \t%f227, %r214;\n"
    "  max.NaN.f32 %f225, %f222, %f227;\n"
    "  mov.b32 \t%r215, %f225;\n"
    "  mov.u32 \t%r216, 1;\n"
    "  shfl.sync.bfly.b32 \t%r217|%p99, %r215, %r216, %r202, %r204;\n"
    "  mov.b32 \t%f230, %r217;\n"
    "  max.NaN.f32 %f228, %f225, %f230;\n"
    "  mov.f32 \t%f354, 0f00000000;\n"
    "  @%p86 bra \t$L__BB11_95;\n"
    "  mov.f32 \t%f354, 0f00000000;\n"
    "  mov.u32 \t%r325, %r332;\n"
    "$L__BB11_92:\n"
    ".pragma \"nounroll\";\n"
    "  mul.wide.s32 \t%rd202, %r325, 4;\n"
    "  add.s64 \t%rd24, %rd197, %rd202;\n"
    "  ld.shared.f32 \t%f85, [%rd24];\n"
    "  setp.eq.f32 \t%p101, %f85, 0fFF800000;\n"
    "  mov.f32 \t%f353, 0f80000000;\n"
    "  @%p101 bra \t$L__BB11_94;\n"
    "  sub.f32 \t%f234, %f85, %f228;\n"
    "  mov.f32 \t%f235, 0f3F000000;\n"
    "  mov.f32 \t%f236, 0f3BBB989D;\n"
    "  fma.rn.f32 \t%f237, %f234, %f236, %f235;\n"
    "  cvt.sat.f32.f32 \t%f238, %f237;\n"
    "  mov.f32 \t%f239, 0f4B400001;\n"
    "  mov.f32 \t%f240, 0f437C0000;\n"
    "  fma.rm.f32 \t%f241, %f238, %f240, %f239;\n"
    "  add.f32 \t%f242, %f241, 0fCB40007F;\n"
    "  neg.f32 \t%f243, %f242;\n"
    "  mov.f32 \t%f244, 0f3FB8AA3B;\n"
    "  fma.rn.f32 \t%f245, %f234, %f244, %f243;\n"
    "  mov.f32 \t%f246, 0f32A57060;\n"
    "  fma.rn.f32 \t%f247, %f234, %f246, %f245;\n"
    "  mov.b32 \t%r218, %f241;\n"
    "  shl.b32 \t%r219, %r218, 23;\n"
    "  mov.b32 \t%f248, %r219;\n"
    "  ex2.approx.ftz.f32 \t%f249, %f247;\n"
    "  mul.f32 \t%f353, %f249, %f248;\n"
    "$L__BB11_94:\n"
    "  st.shared.f32 \t[%rd24], %f353;\n"
    "  add.f32 \t%f354, %f354, %f353;\n"
    "  add.s32 \t%r325, %r325, %r8;\n"
    "  setp.lt.s32 \t%p102, %r325, %r4;\n"
    "  @%p102 bra \t$L__BB11_92;\n"
    "$L__BB11_95:\n"
    "  mov.b32 \t%r220, %f354;\n"
    "  shfl.sync.bfly.b32 \t%r224|%p103, %r220, %r203, %r202, %r204;\n"
    "  mov.b32 \t%f250, %r224;\n"
    "  add.f32 \t%f251, %f354, %f250;\n"
    "  mov.b32 \t%r225, %f251;\n"
    "  shfl.sync.bfly.b32 \t%r227|%p104, %r225, %r207, %r202, %r204;\n"
    "  mov.b32 \t%f252, %r227;\n"
    "  add.f32 \t%f253, %f251, %f252;\n"
    "  mov.b32 \t%r228, %f253;\n"
    "  shfl.sync.bfly.b32 \t%r230|%p105, %r228, %r210, %r202, %r204;\n"
    "  mov.b32 \t%f254, %r230;\n"
    "  add.f32 \t%f255, %f253, %f254;\n"
    "  mov.b32 \t%r231, %f255;\n"
    "  shfl.sync.bfly.b32 \t%r233|%p106, %r231, %r213, %r202, %r204;\n"
    "  mov.b32 \t%f256, %r233;\n"
    "  add.f32 \t%f257, %f255, %f256;\n"
    "  mov.b32 \t%r234, %f257;\n"
    "  shfl.sync.bfly.b32 \t%r236|%p107, %r234, %r216, %r202, %r204;\n"
    "  mov.b32 \t%f258, %r236;\n"
    "  add.f32 \t%f90, %f257, %f258;\n"
    "  bar.sync \t0;\n"
    "  @%p93 bra \t$L__BB11_97;\n"
    "  st.shared.f32 \t[%rd22], %f90;\n"
    "$L__BB11_97:\n"
    "  bar.sync \t0;\n"
    "  mov.f32 \t%f356, 0f00000000;\n"
    "  mov.f32 \t%f355, %f356;\n"
    "  @%p94 bra \t$L__BB11_99;\n"
    "  ld.shared.f32 \t%f355, [%rd23];\n"
    "$L__BB11_99:\n"
    "  ld.param.u32 \t%r312, [alien_xf_decode_attn_param_10];\n"
    "  add.s32 \t%r311, %r94, 1;\n"
    "  min.s32 \t%r310, %r311, %r312;\n"
    "  setp.lt.s32 \t%p164, %r310, 1;\n"
    "  mov.b32 \t%r237, %f355;\n"
    "  mov.u32 \t%r238, 31;\n"
    "  mov.u32 \t%r239, 16;\n"
    "  mov.u32 \t%r240, -1;\n"
    "  shfl.sync.bfly.b32 \t%r241|%p110, %r237, %r239, %r238, %r240;\n"
    "  mov.b32 \t%f261, %r241;\n"
    "  add.f32 \t%f262, %f355, %f261;\n"
    "  mov.b32 \t%r242, %f262;\n"
    "  mov.u32 \t%r243, 8;\n"
    "  shfl.sync.bfly.b32 \t%r244|%p111, %r242, %r243, %r238, %r240;\n"
    "  mov.b32 \t%f263, %r244;\n"
    "  add.f32 \t%f264, %f262, %f263;\n"
    "  mov.b32 \t%r245, %f264;\n"
    "  mov.u32 \t%r246, 4;\n"
    "  shfl.sync.bfly.b32 \t%r247|%p112, %r245, %r246, %r238, %r240;\n"
    "  mov.b32 \t%f265, %r247;\n"
    "  add.f32 \t%f266, %f264, %f265;\n"
    "  mov.b32 \t%r248, %f266;\n"
    "  mov.u32 \t%r249, 2;\n"
    "  shfl.sync.bfly.b32 \t%r250|%p113, %r248, %r249, %r238, %r240;\n"
    "  mov.b32 \t%f267, %r250;\n"
    "  add.f32 \t%f268, %f266, %f267;\n"
    "  mov.b32 \t%r251, %f268;\n"
    "  mov.u32 \t%r252, 1;\n"
    "  shfl.sync.bfly.b32 \t%r253|%p114, %r251, %r252, %r238, %r240;\n"
    "  mov.b32 \t%f269, %r253;\n"
    "  add.f32 \t%f93, %f268, %f269;\n"
    "  div.s32 \t%r254, %r8, %r82;\n"
    "  max.s32 \t%r38, %r254, 1;\n"
    "  setp.eq.f32 \t%p115, %f228, 0fFF800000;\n"
    "  or.pred  \t%p117, %p164, %p115;\n"
    "  @%p117 bra \t$L__BB11_101;\n"
    "  rcp.rn.f32 \t%f356, %f93;\n"
    "$L__BB11_101:\n"
    "  mul.lo.s32 \t%r39, %r38, %r82;\n"
    "  setp.ge.s32 \t%p118, %r332, %r39;\n"
    "  @%p118 bra \t$L__BB11_149;\n"
    "  ld.param.u32 \t%r314, [alien_xf_decode_attn_param_13];\n"
    "  and.b32  \t%r255, %r314, 4;\n"
    "  setp.eq.s32 \t%p119, %r255, 0;\n"
    "  @%p119 bra \t$L__BB11_126;\n"
    "  bra.uni \t$L__BB11_103;\n"
    "$L__BB11_126:\n"
    "  mul.wide.u32 \t%rd38, %r38, 4;\n"
    "  cvt.s64.s32 \t%rd42, %r38;\n"
    "  shl.b64 \t%rd261, %rd42, 2;\n"
    "  mov.u32 \t%r329, %r332;\n"
    "$L__BB11_127:\n"
    "  div.s32 \t%r330, %r329, %r82;\n"
    "  setp.ge.s32 \t%p136, %r330, %r4;\n"
    "  mov.f32 \t%f374, 0f00000000;\n"
    "  or.pred  \t%p138, %p115, %p136;\n"
    "  @%p138 bra \t$L__BB11_148;\n"
    "  rem.s32 \t%r288, %r329, %r82;\n"
    "  cvt.s64.s32 \t%rd248, %r288;\n"
    "  add.s64 \t%rd39, %rd9, %rd248;\n"
    "  not.b32 \t%r289, %r330;\n"
    "  add.s32 \t%r290, %r4, %r289;\n"
    "  div.u32 \t%r53, %r290, %r38;\n"
    "  add.s32 \t%r291, %r53, 1;\n"
    "  and.b32  \t%r54, %r291, 3;\n"
    "  setp.eq.s32 \t%p139, %r54, 0;\n"
    "  mov.f32 \t%f374, 0f00000000;\n"
    "  @%p139 bra \t$L__BB11_138;\n"
    "  cvt.s64.s32 \t%rd40, %r330;\n"
    "  mul.wide.s32 \t%rd249, %r330, 4;\n"
    "  add.s64 \t%rd41, %rd197, %rd249;\n"
    "  ld.shared.f32 \t%f121, [%rd41];\n"
    "  mov.b32 \t%r292, %f121;\n"
    "  setp.eq.s32 \t%p140, %r292, -2147483648;\n"
    "  mov.f32 \t%f374, 0f00000000;\n"
    "  @%p140 bra \t$L__BB11_131;\n"
    "  mul.lo.s64 \t%rd251, %rd40, %rd7;\n"
    "  add.s64 \t%rd252, %rd39, %rd251;\n"
    "  shl.b64 \t%rd253, %rd252, 2;\n"
    "  add.s64 \t%rd254, %rd3, %rd253;\n"
    "  ld.global.f32 \t%f285, [%rd254];\n"
    "  fma.rn.f32 \t%f374, %f121, %f285, 0f00000000;\n"
    "$L__BB11_131:\n"
    "  add.s32 \t%r330, %r330, %r38;\n"
    "  setp.eq.s32 \t%p141, %r54, 1;\n"
    "  @%p141 bra \t$L__BB11_138;\n"
    "  mul.wide.s32 \t%rd255, %r38, 4;\n"
    "  add.s64 \t%rd43, %rd41, %rd255;\n"
    "  ld.shared.f32 \t%f124, [%rd43];\n"
    "  mov.b32 \t%r293, %f124;\n"
    "  setp.eq.s32 \t%p142, %r293, -2147483648;\n"
    "  @%p142 bra \t$L__BB11_134;\n"
    "  cvt.s64.s32 \t%rd256, %r330;\n"
    "  mul.lo.s64 \t%rd257, %rd256, %rd7;\n"
    "  add.s64 \t%rd258, %rd39, %rd257;\n"
    "  shl.b64 \t%rd259, %rd258, 2;\n"
    "  add.s64 \t%rd260, %rd3, %rd259;\n"
    "  ld.global.f32 \t%f286, [%rd260];\n"
    "  fma.rn.f32 \t%f374, %f124, %f286, %f374;\n"
    "$L__BB11_134:\n"
    "  add.s32 \t%r330, %r330, %r38;\n"
    "  setp.eq.s32 \t%p143, %r54, 2;\n"
    "  @%p143 bra \t$L__BB11_138;\n"
    "  add.s64 \t%rd262, %rd43, %rd261;\n"
    "  ld.shared.f32 \t%f127, [%rd262];\n"
    "  mov.b32 \t%r294, %f127;\n"
    "  setp.eq.s32 \t%p144, %r294, -2147483648;\n"
    "  @%p144 bra \t$L__BB11_137;\n"
    "  cvt.s64.s32 \t%rd263, %r330;\n"
    "  mul.lo.s64 \t%rd264, %rd263, %rd7;\n"
    "  add.s64 \t%rd265, %rd39, %rd264;\n"
    "  shl.b64 \t%rd266, %rd265, 2;\n"
    "  add.s64 \t%rd267, %rd3, %rd266;\n"
    "  ld.global.f32 \t%f287, [%rd267];\n"
    "  fma.rn.f32 \t%f374, %f127, %f287, %f374;\n"
    "$L__BB11_137:\n"
    "  add.s32 \t%r330, %r330, %r38;\n"
    "$L__BB11_138:\n"
    "  setp.lt.u32 \t%p145, %r53, 3;\n"
    "  @%p145 bra \t$L__BB11_148;\n"
    "$L__BB11_139:\n"
    ".pragma \"nounroll\";\n"
    "  cvt.s64.s32 \t%rd44, %r330;\n"
    "  mul.wide.s32 \t%rd268, %r330, 4;\n"
    "  add.s64 \t%rd45, %rd197, %rd268;\n"
    "  ld.shared.f32 \t%f133, [%rd45];\n"
    "  mov.b32 \t%r295, %f133;\n"
    "  setp.eq.s32 \t%p146, %r295, -2147483648;\n"
    "  @%p146 bra \t$L__BB11_141;\n"
    "  mul.lo.s64 \t%rd270, %rd44, %rd7;\n"
    "  add.s64 \t%rd271, %rd39, %rd270;\n"
    "  shl.b64 \t%rd272, %rd271, 2;\n"
    "  add.s64 \t%rd273, %rd3, %rd272;\n"
    "  ld.global.f32 \t%f288, [%rd273];\n"
    "  fma.rn.f32 \t%f374, %f133, %f288, %f374;\n"
    "$L__BB11_141:\n"
    "  cvt.u32.u64 \t%r296, %rd44;\n"
    "  add.s32 \t%r297, %r296, %r38;\n"
    "  cvt.s64.s32 \t%rd46, %r297;\n"
    "  add.s64 \t%rd47, %rd45, %rd38;\n"
    "  ld.shared.f32 \t%f136, [%rd47];\n"
    "  mov.b32 \t%r298, %f136;\n"
    "  setp.eq.s32 \t%p147, %r298, -2147483648;\n"
    "  @%p147 bra \t$L__BB11_143;\n"
    "  mul.lo.s64 \t%rd274, %rd46, %rd7;\n"
    "  add.s64 \t%rd275, %rd39, %rd274;\n"
    "  shl.b64 \t%rd276, %rd275, 2;\n"
    "  add.s64 \t%rd277, %rd3, %rd276;\n"
    "  ld.global.f32 \t%f289, [%rd277];\n"
    "  fma.rn.f32 \t%f374, %f136, %f289, %f374;\n"
    "$L__BB11_143:\n"
    "  cvt.u32.u64 \t%r299, %rd46;\n"
    "  add.s32 \t%r300, %r299, %r38;\n"
    "  cvt.s64.s32 \t%rd48, %r300;\n"
    "  add.s64 \t%rd49, %rd47, %rd38;\n"
    "  ld.shared.f32 \t%f139, [%rd49];\n"
    "  mov.b32 \t%r301, %f139;\n"
    "  setp.eq.s32 \t%p148, %r301, -2147483648;\n"
    "  @%p148 bra \t$L__BB11_145;\n"
    "  mul.lo.s64 \t%rd278, %rd48, %rd7;\n"
    "  add.s64 \t%rd279, %rd39, %rd278;\n"
    "  shl.b64 \t%rd280, %rd279, 2;\n"
    "  add.s64 \t%rd281, %rd3, %rd280;\n"
    "  ld.global.f32 \t%f290, [%rd281];\n"
    "  fma.rn.f32 \t%f374, %f139, %f290, %f374;\n"
    "$L__BB11_145:\n"
    "  cvt.u32.u64 \t%r302, %rd48;\n"
    "  add.s32 \t%r303, %r302, %r38;\n"
    "  cvt.s64.s32 \t%rd50, %r303;\n"
    "  add.s64 \t%rd282, %rd49, %rd38;\n"
    "  ld.shared.f32 \t%f142, [%rd282];\n"
    "  mov.b32 \t%r304, %f142;\n"
    "  setp.eq.s32 \t%p149, %r304, -2147483648;\n"
    "  @%p149 bra \t$L__BB11_147;\n"
    "  mul.lo.s64 \t%rd283, %rd50, %rd7;\n"
    "  add.s64 \t%rd284, %rd39, %rd283;\n"
    "  shl.b64 \t%rd285, %rd284, 2;\n"
    "  add.s64 \t%rd286, %rd3, %rd285;\n"
    "  ld.global.f32 \t%f291, [%rd286];\n"
    "  fma.rn.f32 \t%f374, %f142, %f291, %f374;\n"
    "$L__BB11_147:\n"
    "  cvt.u32.u64 \t%r305, %rd50;\n"
    "  add.s32 \t%r330, %r305, %r38;\n"
    "  setp.lt.s32 \t%p150, %r330, %r4;\n"
    "  @%p150 bra \t$L__BB11_139;\n"
    "$L__BB11_148:\n"
    "  cvt.s64.s32 \t%rd287, %r329;\n"
    "  add.s64 \t%rd288, %rd6, %rd287;\n"
    "  shl.b64 \t%rd289, %rd288, 2;\n"
    "  add.s64 \t%rd291, %rd197, %rd289;\n"
    "  st.shared.f32 \t[%rd291], %f374;\n"
    "  add.s32 \t%r329, %r329, %r8;\n"
    "  setp.lt.s32 \t%p151, %r329, %r39;\n"
    "  @%p151 bra \t$L__BB11_127;\n"
    "  bra.uni \t$L__BB11_149;\n"
    "$L__BB11_103:\n"
    "  mul.wide.u32 \t%rd25, %r38, 4;\n"
    "  cvt.s64.s32 \t%rd29, %r38;\n"
    "  shl.b64 \t%rd217, %rd29, 2;\n"
    "  mov.u32 \t%r326, %r332;\n"
    "$L__BB11_104:\n"
    "  div.s32 \t%r327, %r326, %r82;\n"
    "  setp.ge.s32 \t%p120, %r327, %r4;\n"
    "  mov.f32 \t%f363, 0f00000000;\n"
    "  or.pred  \t%p122, %p115, %p120;\n"
    "  @%p122 bra \t$L__BB11_125;\n"
    "  rem.s32 \t%r256, %r326, %r82;\n"
    "  cvt.s64.s32 \t%rd204, %r256;\n"
    "  add.s64 \t%rd26, %rd9, %rd204;\n"
    "  not.b32 \t%r257, %r327;\n"
    "  add.s32 \t%r258, %r4, %r257;\n"
    "  div.u32 \t%r42, %r258, %r38;\n"
    "  add.s32 \t%r259, %r42, 1;\n"
    "  and.b32  \t%r43, %r259, 3;\n"
    "  setp.eq.s32 \t%p123, %r43, 0;\n"
    "  mov.f32 \t%f363, 0f00000000;\n"
    "  @%p123 bra \t$L__BB11_115;\n"
    "  cvt.s64.s32 \t%rd27, %r327;\n"
    "  mul.wide.s32 \t%rd205, %r327, 4;\n"
    "  add.s64 \t%rd28, %rd197, %rd205;\n"
    "  ld.shared.f32 \t%f96, [%rd28];\n"
    "  mov.b32 \t%r260, %f96;\n"
    "  setp.eq.s32 \t%p124, %r260, -2147483648;\n"
    "  mov.f32 \t%f363, 0f00000000;\n"
    "  @%p124 bra \t$L__BB11_108;\n"
    "  mul.lo.s64 \t%rd207, %rd27, %rd7;\n"
    "  add.s64 \t%rd208, %rd26, %rd207;\n"
    "  shl.b64 \t%rd209, %rd208, 1;\n"
    "  add.s64 \t%rd210, %rd3, %rd209;\n"
    "  ld.global.u16 \t%r261, [%rd210];\n"
    "  shl.b32 \t%r262, %r261, 16;\n"
    "  mov.b32 \t%f274, %r262;\n"
    "  fma.rn.f32 \t%f363, %f96, %f274, 0f00000000;\n"
    "$L__BB11_108:\n"
    "  add.s32 \t%r327, %r327, %r38;\n"
    "  setp.eq.s32 \t%p125, %r43, 1;\n"
    "  @%p125 bra \t$L__BB11_115;\n"
    "  mul.wide.s32 \t%rd211, %r38, 4;\n"
    "  add.s64 \t%rd30, %rd28, %rd211;\n"
    "  ld.shared.f32 \t%f99, [%rd30];\n"
    "  mov.b32 \t%r263, %f99;\n"
    "  setp.eq.s32 \t%p126, %r263, -2147483648;\n"
    "  @%p126 bra \t$L__BB11_111;\n"
    "  cvt.s64.s32 \t%rd212, %r327;\n"
    "  mul.lo.s64 \t%rd213, %rd212, %rd7;\n"
    "  add.s64 \t%rd214, %rd26, %rd213;\n"
    "  shl.b64 \t%rd215, %rd214, 1;\n"
    "  add.s64 \t%rd216, %rd3, %rd215;\n"
    "  ld.global.u16 \t%r264, [%rd216];\n"
    "  shl.b32 \t%r265, %r264, 16;\n"
    "  mov.b32 \t%f275, %r265;\n"
    "  fma.rn.f32 \t%f363, %f99, %f275, %f363;\n"
    "$L__BB11_111:\n"
    "  add.s32 \t%r327, %r327, %r38;\n"
    "  setp.eq.s32 \t%p127, %r43, 2;\n"
    "  @%p127 bra \t$L__BB11_115;\n"
    "  add.s64 \t%rd218, %rd30, %rd217;\n"
    "  ld.shared.f32 \t%f102, [%rd218];\n"
    "  mov.b32 \t%r266, %f102;\n"
    "  setp.eq.s32 \t%p128, %r266, -2147483648;\n"
    "  @%p128 bra \t$L__BB11_114;\n"
    "  cvt.s64.s32 \t%rd219, %r327;\n"
    "  mul.lo.s64 \t%rd220, %rd219, %rd7;\n"
    "  add.s64 \t%rd221, %rd26, %rd220;\n"
    "  shl.b64 \t%rd222, %rd221, 1;\n"
    "  add.s64 \t%rd223, %rd3, %rd222;\n"
    "  ld.global.u16 \t%r267, [%rd223];\n"
    "  shl.b32 \t%r268, %r267, 16;\n"
    "  mov.b32 \t%f276, %r268;\n"
    "  fma.rn.f32 \t%f363, %f102, %f276, %f363;\n"
    "$L__BB11_114:\n"
    "  add.s32 \t%r327, %r327, %r38;\n"
    "$L__BB11_115:\n"
    "  setp.lt.u32 \t%p129, %r42, 3;\n"
    "  @%p129 bra \t$L__BB11_125;\n"
    "$L__BB11_116:\n"
    ".pragma \"nounroll\";\n"
    "  cvt.s64.s32 \t%rd31, %r327;\n"
    "  mul.wide.s32 \t%rd224, %r327, 4;\n"
    "  add.s64 \t%rd32, %rd197, %rd224;\n"
    "  ld.shared.f32 \t%f108, [%rd32];\n"
    "  mov.b32 \t%r269, %f108;\n"
    "  setp.eq.s32 \t%p130, %r269, -2147483648;\n"
    "  @%p130 bra \t$L__BB11_118;\n"
    "  mul.lo.s64 \t%rd226, %rd31, %rd7;\n"
    "  add.s64 \t%rd227, %rd26, %rd226;\n"
    "  shl.b64 \t%rd228, %rd227, 1;\n"
    "  add.s64 \t%rd229, %rd3, %rd228;\n"
    "  ld.global.u16 \t%r270, [%rd229];\n"
    "  shl.b32 \t%r271, %r270, 16;\n"
    "  mov.b32 \t%f277, %r271;\n"
    "  fma.rn.f32 \t%f363, %f108, %f277, %f363;\n"
    "$L__BB11_118:\n"
    "  cvt.u32.u64 \t%r272, %rd31;\n"
    "  add.s32 \t%r273, %r272, %r38;\n"
    "  cvt.s64.s32 \t%rd33, %r273;\n"
    "  add.s64 \t%rd34, %rd32, %rd25;\n"
    "  ld.shared.f32 \t%f111, [%rd34];\n"
    "  mov.b32 \t%r274, %f111;\n"
    "  setp.eq.s32 \t%p131, %r274, -2147483648;\n"
    "  @%p131 bra \t$L__BB11_120;\n"
    "  mul.lo.s64 \t%rd230, %rd33, %rd7;\n"
    "  add.s64 \t%rd231, %rd26, %rd230;\n"
    "  shl.b64 \t%rd232, %rd231, 1;\n"
    "  add.s64 \t%rd233, %rd3, %rd232;\n"
    "  ld.global.u16 \t%r275, [%rd233];\n"
    "  shl.b32 \t%r276, %r275, 16;\n"
    "  mov.b32 \t%f278, %r276;\n"
    "  fma.rn.f32 \t%f363, %f111, %f278, %f363;\n"
    "$L__BB11_120:\n"
    "  cvt.u32.u64 \t%r277, %rd33;\n"
    "  add.s32 \t%r278, %r277, %r38;\n"
    "  cvt.s64.s32 \t%rd35, %r278;\n"
    "  add.s64 \t%rd36, %rd34, %rd25;\n"
    "  ld.shared.f32 \t%f114, [%rd36];\n"
    "  mov.b32 \t%r279, %f114;\n"
    "  setp.eq.s32 \t%p132, %r279, -2147483648;\n"
    "  @%p132 bra \t$L__BB11_122;\n"
    "  mul.lo.s64 \t%rd234, %rd35, %rd7;\n"
    "  add.s64 \t%rd235, %rd26, %rd234;\n"
    "  shl.b64 \t%rd236, %rd235, 1;\n"
    "  add.s64 \t%rd237, %rd3, %rd236;\n"
    "  ld.global.u16 \t%r280, [%rd237];\n"
    "  shl.b32 \t%r281, %r280, 16;\n"
    "  mov.b32 \t%f279, %r281;\n"
    "  fma.rn.f32 \t%f363, %f114, %f279, %f363;\n"
    "$L__BB11_122:\n"
    "  cvt.u32.u64 \t%r282, %rd35;\n"
    "  add.s32 \t%r283, %r282, %r38;\n"
    "  cvt.s64.s32 \t%rd37, %r283;\n"
    "  add.s64 \t%rd238, %rd36, %rd25;\n"
    "  ld.shared.f32 \t%f117, [%rd238];\n"
    "  mov.b32 \t%r284, %f117;\n"
    "  setp.eq.s32 \t%p133, %r284, -2147483648;\n"
    "  @%p133 bra \t$L__BB11_124;\n"
    "  mul.lo.s64 \t%rd239, %rd37, %rd7;\n"
    "  add.s64 \t%rd240, %rd26, %rd239;\n"
    "  shl.b64 \t%rd241, %rd240, 1;\n"
    "  add.s64 \t%rd242, %rd3, %rd241;\n"
    "  ld.global.u16 \t%r285, [%rd242];\n"
    "  shl.b32 \t%r286, %r285, 16;\n"
    "  mov.b32 \t%f280, %r286;\n"
    "  fma.rn.f32 \t%f363, %f117, %f280, %f363;\n"
    "$L__BB11_124:\n"
    "  cvt.u32.u64 \t%r287, %rd37;\n"
    "  add.s32 \t%r327, %r287, %r38;\n"
    "  setp.lt.s32 \t%p134, %r327, %r4;\n"
    "  @%p134 bra \t$L__BB11_116;\n"
    "$L__BB11_125:\n"
    "  cvt.s64.s32 \t%rd243, %r326;\n"
    "  add.s64 \t%rd244, %rd6, %rd243;\n"
    "  shl.b64 \t%rd245, %rd244, 2;\n"
    "  add.s64 \t%rd247, %rd197, %rd245;\n"
    "  st.shared.f32 \t[%rd247], %f363;\n"
    "  add.s32 \t%r326, %r326, %r8;\n"
    "  setp.lt.s32 \t%p135, %r326, %r39;\n"
    "  @%p135 bra \t$L__BB11_104;\n"
    "$L__BB11_149:\n"
    "  bar.sync \t0;\n"
    "  setp.ge.s32 \t%p152, %r332, %r82;\n"
    "  @%p152 bra \t$L__BB11_167;\n"
    "  ld.param.u32 \t%r313, [alien_xf_decode_attn_param_13];\n"
    "  setp.gt.s32 \t%p153, %r38, 0;\n"
    "  and.b32  \t%r62, %r313, 8;\n"
    "  @%p153 bra \t$L__BB11_155;\n"
    "  bra.uni \t$L__BB11_151;\n"
    "$L__BB11_155:\n"
    "  add.s32 \t%r67, %r38, -1;\n"
    "  and.b32  \t%r68, %r38, 3;\n"
    "  sub.s32 \t%r69, %r38, %r68;\n"
    "  shl.b64 \t%rd51, %rd7, 2;\n"
    "  add.s64 \t%rd52, %rd51, 128;\n"
    "$L__BB11_156:\n"
    "  setp.lt.u32 \t%p157, %r67, 3;\n"
    "  mov.f32 \t%f382, 0f00000000;\n"
    "  mov.u32 \t%r337, 0;\n"
    "  @%p157 bra \t$L__BB11_159;\n"
    "  mov.f32 \t%f382, 0f00000000;\n"
    "  mov.u32 \t%r337, 0;\n"
    "  mov.u32 \t%r336, %r69;\n"
    "$L__BB11_158:\n"
    "  mad.lo.s32 \t%r308, %r337, %r82, %r332;\n"
    "  cvt.s64.s32 \t%rd300, %r308;\n"
    "  add.s64 \t%rd301, %rd5, %rd300;\n"
    "  add.s64 \t%rd302, %rd6, %rd300;\n"
    "  shl.b64 \t%rd303, %rd301, 2;\n"
    "  add.s64 \t%rd305, %rd197, %rd303;\n"
    "  shl.b64 \t%rd306, %rd302, 2;\n"
    "  add.s64 \t%rd307, %rd197, %rd306;\n"
    "  ld.shared.f32 \t%f296, [%rd305+128];\n"
    "  add.f32 \t%f297, %f382, %f296;\n"
    "  add.s64 \t%rd308, %rd307, %rd51;\n"
    "  add.s64 \t%rd309, %rd308, -128;\n"
    "  add.s64 \t%rd310, %rd305, %rd51;\n"
    "  ld.shared.f32 \t%f298, [%rd310+128];\n"
    "  add.f32 \t%f299, %f297, %f298;\n"
    "  add.s64 \t%rd311, %rd309, %rd51;\n"
    "  add.s64 \t%rd312, %rd309, %rd52;\n"
    "  ld.shared.f32 \t%f300, [%rd312];\n"
    "  add.f32 \t%f301, %f299, %f300;\n"
    "  add.s64 \t%rd313, %rd311, %rd52;\n"
    "  ld.shared.f32 \t%f302, [%rd313];\n"
    "  add.f32 \t%f382, %f301, %f302;\n"
    "  add.s32 \t%r337, %r337, 4;\n"
    "  add.s32 \t%r336, %r336, -4;\n"
    "  setp.ne.s32 \t%p158, %r336, 0;\n"
    "  @%p158 bra \t$L__BB11_158;\n"
    "$L__BB11_159:\n"
    "  setp.eq.s32 \t%p159, %r68, 0;\n"
    "  @%p159 bra \t$L__BB11_163;\n"
    "  setp.eq.s32 \t%p160, %r68, 1;\n"
    "  mad.lo.s32 \t%r76, %r337, %r82, %r332;\n"
    "  cvt.s64.s32 \t%rd314, %r76;\n"
    "  add.s64 \t%rd315, %rd6, %rd314;\n"
    "  shl.b64 \t%rd316, %rd315, 2;\n"
    "  add.s64 \t%rd318, %rd197, %rd316;\n"
    "  ld.shared.f32 \t%f303, [%rd318];\n"
    "  add.f32 \t%f382, %f382, %f303;\n"
    "  @%p160 bra \t$L__BB11_163;\n"
    "  setp.eq.s32 \t%p161, %r68, 2;\n"
    "  add.s32 \t%r77, %r76, %r82;\n"
    "  cvt.s64.s32 \t%rd319, %r77;\n"
    "  add.s64 \t%rd320, %rd6, %rd319;\n"
    "  shl.b64 \t%rd321, %rd320, 2;\n"
    "  add.s64 \t%rd323, %rd197, %rd321;\n"
    "  ld.shared.f32 \t%f304, [%rd323];\n"
    "  add.f32 \t%f382, %f382, %f304;\n"
    "  @%p161 bra \t$L__BB11_163;\n"
    "  add.s32 \t%r309, %r77, %r82;\n"
    "  cvt.s64.s32 \t%rd324, %r309;\n"
    "  add.s64 \t%rd325, %rd6, %rd324;\n"
    "  shl.b64 \t%rd326, %rd325, 2;\n"
    "  add.s64 \t%rd328, %rd197, %rd326;\n"
    "  ld.shared.f32 \t%f305, [%rd328];\n"
    "  add.f32 \t%f382, %f382, %f305;\n"
    "$L__BB11_163:\n"
    "  cvt.s64.s32 \t%rd329, %r332;\n"
    "  add.s64 \t%rd53, %rd8, %rd329;\n"
    "  mul.f32 \t%f155, %f356, %f382;\n"
    "  setp.eq.s32 \t%p162, %r62, 0;\n"
    "  @%p162 bra \t$L__BB11_165;\n"
    "  bra.uni \t$L__BB11_164;\n"
    "$L__BB11_165:\n"
    "  shl.b64 \t%rd332, %rd53, 2;\n"
    "  add.s64 \t%rd333, %rd4, %rd332;\n"
    "  st.global.f32 \t[%rd333], %f155;\n"
    "  bra.uni \t$L__BB11_166;\n"
    "$L__BB11_164:\n"
    "  cvt.rn.bf16.f32 %rs2, %f155;\n"
    "  shl.b64 \t%rd330, %rd53, 1;\n"
    "  add.s64 \t%rd331, %rd4, %rd330;\n"
    "  st.global.u16 \t[%rd331], %rs2;\n"
    "$L__BB11_166:\n"
    "  add.s32 \t%r332, %r332, %r8;\n"
    "  setp.lt.s32 \t%p163, %r332, %r82;\n"
    "  @%p163 bra \t$L__BB11_156;\n"
    "  bra.uni \t$L__BB11_167;\n"
    "$L__BB11_151:\n"
    "  setp.eq.s32 \t%p154, %r62, 0;\n"
    "  mul.f32 \t%f146, %f356, 0f00000000;\n"
    "  @%p154 bra \t$L__BB11_154;\n"
    "  bra.uni \t$L__BB11_152;\n"
    "$L__BB11_154:\n"
    "  cvt.s64.s32 \t%rd296, %r332;\n"
    "  add.s64 \t%rd297, %rd8, %rd296;\n"
    "  shl.b64 \t%rd298, %rd297, 2;\n"
    "  add.s64 \t%rd299, %rd4, %rd298;\n"
    "  st.global.f32 \t[%rd299], %f146;\n"
    "  add.s32 \t%r332, %r332, %r8;\n"
    "  setp.lt.s32 \t%p156, %r332, %r82;\n"
    "  @%p156 bra \t$L__BB11_154;\n"
    "  bra.uni \t$L__BB11_167;\n"
    "$L__BB11_152:\n"
    "  cvt.rn.bf16.f32 %rs1, %f146;\n"
    "$L__BB11_153:\n"
    "  cvt.s64.s32 \t%rd292, %r332;\n"
    "  add.s64 \t%rd293, %rd8, %rd292;\n"
    "  shl.b64 \t%rd294, %rd293, 1;\n"
    "  add.s64 \t%rd295, %rd4, %rd294;\n"
    "  st.global.u16 \t[%rd295], %rs1;\n"
    "  add.s32 \t%r332, %r332, %r8;\n"
    "  setp.lt.s32 \t%p155, %r332, %r82;\n"
    "  @%p155 bra \t$L__BB11_153;\n"
    "$L__BB11_167:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry alien_xf_embed_fwd(\n"
    "  .param .u64 alien_xf_embed_fwd_param_0,\n"
    "  .param .u64 alien_xf_embed_fwd_param_1,\n"
    "  .param .u64 alien_xf_embed_fwd_param_2,\n"
    "  .param .u64 alien_xf_embed_fwd_param_3,\n"
    "  .param .u32 alien_xf_embed_fwd_param_4,\n"
    "  .param .u32 alien_xf_embed_fwd_param_5,\n"
    "  .param .u32 alien_xf_embed_fwd_param_6,\n"
    "  .param .u32 alien_xf_embed_fwd_param_7,\n"
    "  .param .u32 alien_xf_embed_fwd_param_8,\n"
    "  .param .u32 alien_xf_embed_fwd_param_9,\n"
    "  .param .u64 alien_xf_embed_fwd_param_10,\n"
    "  .param .u64 alien_xf_embed_fwd_param_11,\n"
    "  .param .u32 alien_xf_embed_fwd_param_12\n"
    ")\n"
    "{\n"
    "  .reg .pred   %p<33>;\n"
    "  .reg .b16   %rs<3>;\n"
    "  .reg .f32   %f<37>;\n"
    "  .reg .b32   %r<63>;\n"
    "  .reg .b64   %rd<80>;\n"
    "  ld.param.u64   %rd25, [alien_xf_embed_fwd_param_0];\n"
    "  ld.param.u64   %rd21, [alien_xf_embed_fwd_param_1];\n"
    "  ld.param.u64   %rd22, [alien_xf_embed_fwd_param_2];\n"
    "  ld.param.u64   %rd26, [alien_xf_embed_fwd_param_3];\n"
    "  ld.param.u32   %r15, [alien_xf_embed_fwd_param_4];\n"
    "  ld.param.u32   %r16, [alien_xf_embed_fwd_param_5];\n"
    "  ld.param.u32   %r17, [alien_xf_embed_fwd_param_6];\n"
    "  ld.param.u32   %r18, [alien_xf_embed_fwd_param_7];\n"
    "  ld.param.u32   %r19, [alien_xf_embed_fwd_param_8];\n"
    "  ld.param.u32   %r20, [alien_xf_embed_fwd_param_9];\n"
    "  ld.param.u64   %rd23, [alien_xf_embed_fwd_param_10];\n"
    "  ld.param.u64   %rd24, [alien_xf_embed_fwd_param_11];\n"
    "  ld.param.u32   %r21, [alien_xf_embed_fwd_param_12];\n"
    "  cvta.to.global.u64   %rd1, %rd26;\n"
    "  cvta.to.global.u64   %rd2, %rd22;\n"
    "  cvta.to.global.u64   %rd3, %rd25;\n"
    "  mov.u32 %r22, %ctaid.x;\n"
    "  mov.u32 %r25, %ntid.x;\n"
    "  mov.u32 %r28, %tid.x;\n"
    "  mad.lo.s32   %r1, %r25, %r22, %r28;\n"
    "  setp.ge.s32   %p1, %r1, %r16;\n"
    "  @%p1 bra   $L__BB13_43;\n"
    "  setp.eq.s64   %p2, %rd24, 0;\n"
    "  mov.u32   %r60, 0;\n"
    "  @%p2 bra   $L__BB13_3;\n"
    "  cvta.to.global.u64   %rd27, %rd24;\n"
    "  ld.global.u32   %r60, [%rd27];\n"
    "$L__BB13_3:\n"
    "  mov.u32 %r61, %ctaid.y;\n"
    "  setp.ge.s32   %p3, %r61, %r15;\n"
    "  @%p3 bra   $L__BB13_43;\n"
    "  cvt.s64.s32   %rd4, %r18;\n"
    "  cvt.s64.s32   %rd5, %r60;\n"
    "  and.b32    %r35, %r21, 2;\n"
    "  setp.eq.s32   %p4, %r35, 0;\n"
    "  cvt.s64.s32   %rd6, %r19;\n"
    "  cvt.s64.s32   %rd7, %r16;\n"
    "  cvt.s64.s32   %rd8, %r1;\n"
    "  and.b32    %r5, %r21, 1;\n"
    "  and.b32    %r6, %r21, 8;\n"
    "  @%p4 bra   $L__BB13_24;\n"
    "  bra.uni   $L__BB13_5;\n"
    "$L__BB13_24:\n"
    "  mov.u32 %r58, %nctaid.y;\n"
    "$L__BB13_25:\n"
    "  div.s32   %r48, %r61, %r17;\n"
    "  cvt.s64.s32   %rd54, %r48;\n"
    "  mul.lo.s64   %rd55, %rd54, %rd4;\n"
    "  add.s64   %rd56, %rd55, %rd5;\n"
    "  mul.lo.s32   %r49, %r48, %r17;\n"
    "  sub.s32   %r12, %r61, %r49;\n"
    "  cvt.s64.s32   %rd57, %r12;\n"
    "  add.s64   %rd15, %rd56, %rd57;\n"
    "  setp.lt.s64   %p19, %rd15, 0;\n"
    "  mov.u64   %rd79, -1;\n"
    "  setp.ge.s64   %p20, %rd15, %rd23;\n"
    "  or.pred    %p21, %p19, %p20;\n"
    "  @%p21 bra   $L__BB13_27;\n"
    "  cvta.to.global.u64   %rd58, %rd21;\n"
    "  shl.b64   %rd59, %rd15, 2;\n"
    "  add.s64   %rd60, %rd58, %rd59;\n"
    "  ld.global.s32   %rd79, [%rd60];\n"
    "$L__BB13_27:\n"
    "  setp.ge.s64   %p22, %rd79, %rd6;\n"
    "  setp.lt.s64   %p23, %rd79, 0;\n"
    "  or.pred    %p24, %p23, %p22;\n"
    "  @%p24 bra   $L__BB13_31;\n"
    "  bra.uni   $L__BB13_28;\n"
    "$L__BB13_31:\n"
    "  mov.u32   %r52, 2147483647;\n"
    "  mov.b32 %f34, %r52;\n"
    "  bra.uni   $L__BB13_32;\n"
    "$L__BB13_28:\n"
    "  setp.eq.s32   %p25, %r5, 0;\n"
    "  mul.lo.s64   %rd61, %rd79, %rd7;\n"
    "  add.s64   %rd18, %rd61, %rd8;\n"
    "  @%p25 bra   $L__BB13_30;\n"
    "  bra.uni   $L__BB13_29;\n"
    "$L__BB13_30:\n"
    "  shl.b64   %rd64, %rd18, 2;\n"
    "  add.s64   %rd65, %rd3, %rd64;\n"
    "  ld.global.f32   %f34, [%rd65];\n"
    "  bra.uni   $L__BB13_32;\n"
    "$L__BB13_29:\n"
    "  shl.b64   %rd62, %rd18, 1;\n"
    "  add.s64   %rd63, %rd3, %rd62;\n"
    "  ld.global.u16   %r51, [%rd63];\n"
    "  shl.b32   %r50, %r51, 16;\n"
    "  mov.b32 %f34, %r50;\n"
    "$L__BB13_32:\n"
    "  setp.eq.s64   %p26, %rd22, 0;\n"
    "  @%p26 bra   $L__BB13_39;\n"
    "  add.s32   %r13, %r12, %r60;\n"
    "  setp.gt.s32   %p27, %r13, -1;\n"
    "  setp.lt.s32   %p28, %r13, %r20;\n"
    "  and.pred    %p29, %p27, %p28;\n"
    "  @%p29 bra   $L__BB13_35;\n"
    "  bra.uni   $L__BB13_34;\n"
    "$L__BB13_35:\n"
    "  and.b32    %r54, %r21, 4;\n"
    "  setp.eq.s32   %p30, %r54, 0;\n"
    "  cvt.s64.s32   %rd66, %r13;\n"
    "  mul.lo.s64   %rd67, %rd66, %rd7;\n"
    "  add.s64   %rd19, %rd67, %rd8;\n"
    "  @%p30 bra   $L__BB13_37;\n"
    "  bra.uni   $L__BB13_36;\n"
    "$L__BB13_37:\n"
    "  shl.b64   %rd70, %rd19, 2;\n"
    "  add.s64   %rd71, %rd2, %rd70;\n"
    "  ld.global.f32   %f35, [%rd71];\n"
    "  bra.uni   $L__BB13_38;\n"
    "$L__BB13_34:\n"
    "  mov.u32   %r53, 2147483647;\n"
    "  mov.b32 %f35, %r53;\n"
    "  bra.uni   $L__BB13_38;\n"
    "$L__BB13_36:\n"
    "  shl.b64   %rd68, %rd19, 1;\n"
    "  add.s64   %rd69, %rd2, %rd68;\n"
    "  ld.global.u16   %r56, [%rd69];\n"
    "  shl.b32   %r55, %r56, 16;\n"
    "  mov.b32 %f35, %r55;\n"
    "$L__BB13_38:\n"
    "  add.f32   %f34, %f34, %f35;\n"
    "$L__BB13_39:\n"
    "  cvt.s64.s32   %rd72, %r61;\n"
    "  mul.lo.s64   %rd73, %rd72, %rd7;\n"
    "  add.s64   %rd20, %rd73, %rd8;\n"
    "  setp.eq.s32   %p31, %r6, 0;\n"
    "  @%p31 bra   $L__BB13_41;\n"
    "  bra.uni   $L__BB13_40;\n"
    "$L__BB13_41:\n"
    "  shl.b64   %rd76, %rd20, 2;\n"
    "  add.s64   %rd77, %rd1, %rd76;\n"
    "  st.global.f32   [%rd77], %f34;\n"
    "  bra.uni   $L__BB13_42;\n"
    "$L__BB13_40:\n"
    "  cvt.rn.bf16.f32 %rs2, %f34;\n"
    "  shl.b64   %rd74, %rd20, 1;\n"
    "  add.s64   %rd75, %rd1, %rd74;\n"
    "  st.global.u16   [%rd75], %rs2;\n"
    "$L__BB13_42:\n"
    "  add.s32   %r61, %r58, %r61;\n"
    "  setp.lt.s32   %p32, %r61, %r15;\n"
    "  @%p32 bra   $L__BB13_25;\n"
    "  bra.uni   $L__BB13_43;\n"
    "$L__BB13_5:\n"
    "  mov.u32 %r46, %nctaid.y;\n"
    "$L__BB13_6:\n"
    "  div.s32   %r36, %r61, %r17;\n"
    "  cvt.s64.s32   %rd29, %r36;\n"
    "  mul.lo.s64   %rd30, %rd29, %rd4;\n"
    "  add.s64   %rd31, %rd30, %rd5;\n"
    "  mul.lo.s32   %r37, %r36, %r17;\n"
    "  sub.s32   %r8, %r61, %r37;\n"
    "  cvt.s64.s32   %rd32, %r8;\n"
    "  add.s64   %rd9, %rd31, %rd32;\n"
    "  setp.lt.s64   %p5, %rd9, 0;\n"
    "  mov.u64   %rd78, -1;\n"
    "  setp.ge.s64   %p6, %rd9, %rd23;\n"
    "  or.pred    %p7, %p5, %p6;\n"
    "  @%p7 bra   $L__BB13_8;\n"
    "  cvta.to.global.u64   %rd33, %rd21;\n"
    "  shl.b64   %rd34, %rd9, 3;\n"
    "  add.s64   %rd35, %rd33, %rd34;\n"
    "  ld.global.u64   %rd78, [%rd35];\n"
    "$L__BB13_8:\n"
    "  setp.ge.s64   %p8, %rd78, %rd6;\n"
    "  setp.lt.s64   %p9, %rd78, 0;\n"
    "  or.pred    %p10, %p9, %p8;\n"
    "  @%p10 bra   $L__BB13_12;\n"
    "  bra.uni   $L__BB13_9;\n"
    "$L__BB13_12:\n"
    "  mov.u32   %r40, 2147483647;\n"
    "  mov.b32 %f31, %r40;\n"
    "  bra.uni   $L__BB13_13;\n"
    "$L__BB13_9:\n"
    "  setp.eq.s32   %p11, %r5, 0;\n"
    "  mul.lo.s64   %rd36, %rd78, %rd7;\n"
    "  add.s64   %rd12, %rd36, %rd8;\n"
    "  @%p11 bra   $L__BB13_11;\n"
    "  bra.uni   $L__BB13_10;\n"
    "$L__BB13_11:\n"
    "  shl.b64   %rd39, %rd12, 2;\n"
    "  add.s64   %rd40, %rd3, %rd39;\n"
    "  ld.global.f32   %f31, [%rd40];\n"
    "  bra.uni   $L__BB13_13;\n"
    "$L__BB13_10:\n"
    "  shl.b64   %rd37, %rd12, 1;\n"
    "  add.s64   %rd38, %rd3, %rd37;\n"
    "  ld.global.u16   %r39, [%rd38];\n"
    "  shl.b32   %r38, %r39, 16;\n"
    "  mov.b32 %f31, %r38;\n"
    "$L__BB13_13:\n"
    "  setp.eq.s64   %p12, %rd22, 0;\n"
    "  @%p12 bra   $L__BB13_20;\n"
    "  add.s32   %r9, %r8, %r60;\n"
    "  setp.gt.s32   %p13, %r9, -1;\n"
    "  setp.lt.s32   %p14, %r9, %r20;\n"
    "  and.pred    %p15, %p13, %p14;\n"
    "  @%p15 bra   $L__BB13_16;\n"
    "  bra.uni   $L__BB13_15;\n"
    "$L__BB13_16:\n"
    "  and.b32    %r42, %r21, 4;\n"
    "  setp.eq.s32   %p16, %r42, 0;\n"
    "  cvt.s64.s32   %rd41, %r9;\n"
    "  mul.lo.s64   %rd42, %rd41, %rd7;\n"
    "  add.s64   %rd13, %rd42, %rd8;\n"
    "  @%p16 bra   $L__BB13_18;\n"
    "  bra.uni   $L__BB13_17;\n"
    "$L__BB13_18:\n"
    "  shl.b64   %rd45, %rd13, 2;\n"
    "  add.s64   %rd46, %rd2, %rd45;\n"
    "  ld.global.f32   %f32, [%rd46];\n"
    "  bra.uni   $L__BB13_19;\n"
    "$L__BB13_15:\n"
    "  mov.u32   %r41, 2147483647;\n"
    "  mov.b32 %f32, %r41;\n"
    "  bra.uni   $L__BB13_19;\n"
    "$L__BB13_17:\n"
    "  shl.b64   %rd43, %rd13, 1;\n"
    "  add.s64   %rd44, %rd2, %rd43;\n"
    "  ld.global.u16   %r44, [%rd44];\n"
    "  shl.b32   %r43, %r44, 16;\n"
    "  mov.b32 %f32, %r43;\n"
    "$L__BB13_19:\n"
    "  add.f32   %f31, %f31, %f32;\n"
    "$L__BB13_20:\n"
    "  cvt.s64.s32   %rd47, %r61;\n"
    "  mul.lo.s64   %rd48, %rd47, %rd7;\n"
    "  add.s64   %rd14, %rd48, %rd8;\n"
    "  setp.eq.s32   %p17, %r6, 0;\n"
    "  @%p17 bra   $L__BB13_22;\n"
    "  bra.uni   $L__BB13_21;\n"
    "$L__BB13_22:\n"
    "  shl.b64   %rd51, %rd14, 2;\n"
    "  add.s64   %rd52, %rd1, %rd51;\n"
    "  st.global.f32   [%rd52], %f31;\n"
    "  bra.uni   $L__BB13_23;\n"
    "$L__BB13_21:\n"
    "  cvt.rn.bf16.f32 %rs1, %f31;\n"
    "  shl.b64   %rd49, %rd14, 1;\n"
    "  add.s64   %rd50, %rd1, %rd49;\n"
    "  st.global.u16   [%rd50], %rs1;\n"
    "$L__BB13_23:\n"
    "  add.s32   %r61, %r46, %r61;\n"
    "  setp.lt.s32   %p18, %r61, %r15;\n"
    "  @%p18 bra   $L__BB13_6;\n"
    "$L__BB13_43:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry alien_xf_embed_bwd(\n"
    "  .param .u64 alien_xf_embed_bwd_param_0,\n"
    "  .param .u64 alien_xf_embed_bwd_param_1,\n"
    "  .param .u64 alien_xf_embed_bwd_param_2,\n"
    "  .param .u32 alien_xf_embed_bwd_param_3,\n"
    "  .param .u32 alien_xf_embed_bwd_param_4,\n"
    "  .param .u32 alien_xf_embed_bwd_param_5,\n"
    "  .param .u32 alien_xf_embed_bwd_param_6,\n"
    "  .param .u32 alien_xf_embed_bwd_param_7,\n"
    "  .param .u32 alien_xf_embed_bwd_param_8\n"
    ")\n"
    "{\n"
    "  .reg .pred   %p<9>;\n"
    "  .reg .f32   %f<8>;\n"
    "  .reg .b32   %r<34>;\n"
    "  .reg .b64   %rd<34>;\n"
    "  ld.param.u64   %rd14, [alien_xf_embed_bwd_param_0];\n"
    "  ld.param.u64   %rd15, [alien_xf_embed_bwd_param_1];\n"
    "  ld.param.u64   %rd13, [alien_xf_embed_bwd_param_2];\n"
    "  ld.param.u32   %r7, [alien_xf_embed_bwd_param_3];\n"
    "  ld.param.u32   %r8, [alien_xf_embed_bwd_param_4];\n"
    "  ld.param.u32   %r9, [alien_xf_embed_bwd_param_5];\n"
    "  ld.param.u32   %r10, [alien_xf_embed_bwd_param_6];\n"
    "  ld.param.u32   %r11, [alien_xf_embed_bwd_param_7];\n"
    "  ld.param.u32   %r12, [alien_xf_embed_bwd_param_8];\n"
    "  cvta.to.global.u64   %rd1, %rd14;\n"
    "  cvta.to.global.u64   %rd2, %rd15;\n"
    "  mov.u32 %r13, %ctaid.x;\n"
    "  mov.u32 %r16, %ntid.x;\n"
    "  mov.u32 %r19, %tid.x;\n"
    "  mad.lo.s32   %r1, %r16, %r13, %r19;\n"
    "  setp.ge.s32   %p1, %r1, %r8;\n"
    "  @%p1 bra   $L__BB14_12;\n"
    "  mov.u32 %r33, %ctaid.y;\n"
    "  setp.ge.s32   %p2, %r33, %r7;\n"
    "  @%p2 bra   $L__BB14_12;\n"
    "  cvt.s64.s32   %rd3, %r10;\n"
    "  and.b32    %r3, %r12, 2;\n"
    "  cvt.s64.s32   %rd4, %r11;\n"
    "  cvt.s64.s32   %rd5, %r8;\n"
    "  cvt.s64.s32   %rd6, %r1;\n"
    "  and.b32    %r4, %r12, 1;\n"
    "  mov.u32 %r31, %nctaid.y;\n"
    "$L__BB14_3:\n"
    "  div.s32   %r25, %r33, %r9;\n"
    "  cvt.s64.s32   %rd16, %r25;\n"
    "  mul.lo.s64   %rd17, %rd16, %rd3;\n"
    "  mul.lo.s32   %r26, %r25, %r9;\n"
    "  sub.s32   %r27, %r33, %r26;\n"
    "  cvt.s64.s32   %rd18, %r27;\n"
    "  add.s64   %rd7, %rd17, %rd18;\n"
    "  setp.eq.s32   %p3, %r3, 0;\n"
    "  @%p3 bra   $L__BB14_5;\n"
    "  bra.uni   $L__BB14_4;\n"
    "$L__BB14_5:\n"
    "  shl.b64   %rd21, %rd7, 2;\n"
    "  add.s64   %rd22, %rd2, %rd21;\n"
    "  ld.global.s32   %rd33, [%rd22];\n"
    "  bra.uni   $L__BB14_6;\n"
    "$L__BB14_4:\n"
    "  shl.b64   %rd19, %rd7, 3;\n"
    "  add.s64   %rd20, %rd2, %rd19;\n"
    "  ld.global.u64   %rd33, [%rd20];\n"
    "$L__BB14_6:\n"
    "  setp.ge.s64   %p4, %rd33, %rd4;\n"
    "  setp.lt.s64   %p5, %rd33, 0;\n"
    "  or.pred    %p6, %p5, %p4;\n"
    "  @%p6 bra   $L__BB14_11;\n"
    "  setp.eq.s32   %p7, %r4, 0;\n"
    "  mul.lo.s64   %rd23, %rd33, %rd5;\n"
    "  add.s64   %rd24, %rd23, %rd6;\n"
    "  shl.b64   %rd25, %rd24, 2;\n"
    "  add.s64   %rd11, %rd13, %rd25;\n"
    "  cvt.s64.s32   %rd26, %r33;\n"
    "  mul.lo.s64   %rd27, %rd26, %rd5;\n"
    "  add.s64   %rd12, %rd27, %rd6;\n"
    "  @%p7 bra   $L__BB14_9;\n"
    "  bra.uni   $L__BB14_8;\n"
    "$L__BB14_9:\n"
    "  shl.b64   %rd30, %rd12, 2;\n"
    "  add.s64   %rd31, %rd1, %rd30;\n"
    "  ld.global.f32   %f7, [%rd31];\n"
    "  bra.uni   $L__BB14_10;\n"
    "$L__BB14_8:\n"
    "  shl.b64   %rd28, %rd12, 1;\n"
    "  add.s64   %rd29, %rd1, %rd28;\n"
    "  ld.global.u16   %r29, [%rd29];\n"
    "  shl.b32   %r28, %r29, 16;\n"
    "  mov.b32 %f7, %r28;\n"
    "$L__BB14_10:\n"
    "  atom.add.f32 %f5, [%rd11], %f7;\n"
    "$L__BB14_11:\n"
    "  add.s32   %r33, %r31, %r33;\n"
    "  setp.lt.s32   %p8, %r33, %r7;\n"
    "  @%p8 bra   $L__BB14_3;\n"
    "$L__BB14_12:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry alien_xf_pos_advance(\n"
    "  .param .u64 alien_xf_pos_advance_param_0,\n"
    "  .param .u32 alien_xf_pos_advance_param_1\n"
    ")\n"
    "{\n"
    "  .reg .pred   %p<3>;\n"
    "  .reg .b32   %r<10>;\n"
    "  .reg .b64   %rd<3>;\n"
    "  ld.param.u64   %rd1, [alien_xf_pos_advance_param_0];\n"
    "  ld.param.u32   %r1, [alien_xf_pos_advance_param_1];\n"
    "  mov.u32 %r2, %tid.x;\n"
    "  setp.ne.s32   %p1, %r2, 0;\n"
    "  @%p1 bra   $L__BB15_3;\n"
    "  mov.u32 %r5, %ctaid.x;\n"
    "  setp.ne.s32   %p2, %r5, 0;\n"
    "  @%p2 bra   $L__BB15_3;\n"
    "  cvta.to.global.u64   %rd2, %rd1;\n"
    "  ld.global.u32   %r8, [%rd2];\n"
    "  add.s32   %r9, %r8, %r1;\n"
    "  st.global.u32   [%rd2], %r9;\n"
    "$L__BB15_3:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry alien_xf_opt_begin(\n"
    "  .param .u64 alien_xf_opt_begin_param_0,\n"
    "  .param .f64 alien_xf_opt_begin_param_1,\n"
    "  .param .f64 alien_xf_opt_begin_param_2,\n"
    "  .param .f64 alien_xf_opt_begin_param_3\n"
    ")\n"
    "{\n"
    "  .reg .pred   %p<4>;\n"
    "  .reg .f32   %f<5>;\n"
    "  .reg .b32   %r<8>;\n"
    "  .reg .f64   %fd<17>;\n"
    "  .reg .b64   %rd<3>;\n"
    "  ld.param.u64   %rd2, [alien_xf_opt_begin_param_0];\n"
    "  ld.param.f64   %fd5, [alien_xf_opt_begin_param_1];\n"
    "  ld.param.f64   %fd15, [alien_xf_opt_begin_param_2];\n"
    "  ld.param.f64   %fd16, [alien_xf_opt_begin_param_3];\n"
    "  cvta.to.global.u64   %rd1, %rd2;\n"
    "  mov.u32 %r1, %tid.x;\n"
    "  setp.ne.s32   %p1, %r1, 0;\n"
    "  @%p1 bra   $L__BB16_5;\n"
    "  mov.u32 %r4, %ctaid.x;\n"
    "  setp.ne.s32   %p2, %r4, 0;\n"
    "  @%p2 bra   $L__BB16_5;\n"
    "  ld.global.f32   %f2, [%rd1];\n"
    "  add.f32   %f1, %f2, 0f3F800000;\n"
    "  setp.eq.f32   %p3, %f1, 0f3F800000;\n"
    "  @%p3 bra   $L__BB16_4;\n"
    "  ld.global.f64   %fd8, [%rd1+16];\n"
    "  mul.f64   %fd15, %fd8, %fd15;\n"
    "  ld.global.f64   %fd9, [%rd1+24];\n"
    "  mul.f64   %fd16, %fd9, %fd16;\n"
    "$L__BB16_4:\n"
    "  st.global.f64   [%rd1+16], %fd15;\n"
    "  st.global.f64   [%rd1+24], %fd16;\n"
    "  st.global.f32   [%rd1], %f1;\n"
    "  mov.u32   %r7, 0;\n"
    "  st.global.u32   [%rd1+4], %r7;\n"
    "  mov.f64   %fd10, 0d3FF0000000000000;\n"
    "  sub.f64   %fd11, %fd10, %fd15;\n"
    "  div.rn.f64   %fd12, %fd5, %fd11;\n"
    "  cvt.rn.f32.f64   %f3, %fd12;\n"
    "  st.global.f32   [%rd1+8], %f3;\n"
    "  sub.f64   %fd13, %fd10, %fd16;\n"
    "  sqrt.rn.f64   %fd14, %fd13;\n"
    "  cvt.rn.f32.f64   %f4, %fd14;\n"
    "  st.global.f32   [%rd1+12], %f4;\n"
    "$L__BB16_5:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry alien_xf_grad_sumsq(\n"
    "  .param .u64 alien_xf_grad_sumsq_param_0,\n"
    "  .param .u64 alien_xf_grad_sumsq_param_1,\n"
    "  .param .u64 alien_xf_grad_sumsq_param_2\n"
    ")\n"
    "{\n"
    "  .reg .pred   %p<17>;\n"
    "  .reg .f32   %f<131>;\n"
    "  .reg .b32   %r<66>;\n"
    "  .reg .b64   %rd<89>;\n"
    "  .shared .align 4 .b8 _ZZ19alien_xf_grad_sumsqE2sh[128];\n"
    "  ld.param.u64   %rd43, [alien_xf_grad_sumsq_param_0];\n"
    "  ld.param.u64   %rd40, [alien_xf_grad_sumsq_param_1];\n"
    "  ld.param.u64   %rd41, [alien_xf_grad_sumsq_param_2];\n"
    "  cvta.to.global.u64   %rd1, %rd43;\n"
    "  mov.u32 %r4, %ctaid.x;\n"
    "  mov.u32 %r7, %ntid.x;\n"
    "  mul.wide.u32   %rd44, %r7, %r4;\n"
    "  mov.u32 %r10, %tid.x;\n"
    "  cvt.u64.u32   %rd45, %r10;\n"
    "  add.s64   %rd2, %rd44, %rd45;\n"
    "  mov.u32 %r13, %nctaid.x;\n"
    "  mov.u32 %r16, %ntid.x;\n"
    "  mul.wide.u32   %rd3, %r16, %r13;\n"
    "  and.b64    %rd46, %rd43, 15;\n"
    "  setp.ne.s64   %p1, %rd46, 0;\n"
    "  mov.u64   %rd82, 0;\n"
    "  mov.f32   %f124, 0f00000000;\n"
    "  @%p1 bra   $L__BB17_11;\n"
    "  and.b64    %rd82, %rd40, -4;\n"
    "  shr.s64   %rd5, %rd40, 2;\n"
    "  setp.ge.s64   %p2, %rd2, %rd5;\n"
    "  @%p2 bra   $L__BB17_11;\n"
    "  not.b64   %rd47, %rd2;\n"
    "  add.s64   %rd6, %rd5, %rd47;\n"
    "  or.b64    %rd48, %rd6, %rd3;\n"
    "  and.b64    %rd49, %rd48, -4294967296;\n"
    "  setp.eq.s64   %p3, %rd49, 0;\n"
    "  @%p3 bra   $L__BB17_4;\n"
    "  div.u64   %rd76, %rd6, %rd3;\n"
    "  bra.uni   $L__BB17_5;\n"
    "$L__BB17_4:\n"
    "  cvt.u32.u64   %r19, %rd3;\n"
    "  cvt.u32.u64   %r20, %rd6;\n"
    "  div.u32   %r21, %r20, %r19;\n"
    "  cvt.u64.u32   %rd76, %r21;\n"
    "$L__BB17_5:\n"
    "  add.s64   %rd50, %rd76, 1;\n"
    "  and.b64    %rd79, %rd50, 3;\n"
    "  setp.eq.s64   %p4, %rd79, 0;\n"
    "  mov.f32   %f124, 0f00000000;\n"
    "  mov.u64   %rd80, %rd2;\n"
    "  @%p4 bra   $L__BB17_8;\n"
    "  shl.b64   %rd51, %rd2, 4;\n"
    "  add.s64   %rd77, %rd1, %rd51;\n"
    "  shl.b64   %rd12, %rd3, 4;\n"
    "  mov.f32   %f124, 0f00000000;\n"
    "  mov.u64   %rd80, %rd2;\n"
    "$L__BB17_7:\n"
    "  .pragma \"nounroll\";\n"
    "  ld.global.v4.f32   {%f24, %f25, %f26, %f27}, [%rd77];\n"
    "  mul.f32   %f32, %f25, %f25;\n"
    "  fma.rn.f32   %f33, %f24, %f24, %f32;\n"
    "  fma.rn.f32   %f34, %f26, %f26, %f33;\n"
    "  fma.rn.f32   %f35, %f27, %f27, %f34;\n"
    "  add.f32   %f124, %f124, %f35;\n"
    "  add.s64   %rd80, %rd80, %rd3;\n"
    "  add.s64   %rd77, %rd77, %rd12;\n"
    "  add.s64   %rd79, %rd79, -1;\n"
    "  setp.ne.s64   %p5, %rd79, 0;\n"
    "  @%p5 bra   $L__BB17_7;\n"
    "$L__BB17_8:\n"
    "  setp.lt.u64   %p6, %rd76, 3;\n"
    "  @%p6 bra   $L__BB17_11;\n"
    "  shl.b64   %rd54, %rd3, 4;\n"
    "$L__BB17_10:\n"
    "  shl.b64   %rd52, %rd80, 4;\n"
    "  add.s64   %rd53, %rd1, %rd52;\n"
    "  ld.global.v4.f32   {%f36, %f37, %f38, %f39}, [%rd53];\n"
    "  mul.f32   %f44, %f37, %f37;\n"
    "  fma.rn.f32   %f45, %f36, %f36, %f44;\n"
    "  fma.rn.f32   %f46, %f38, %f38, %f45;\n"
    "  fma.rn.f32   %f47, %f39, %f39, %f46;\n"
    "  add.f32   %f48, %f124, %f47;\n"
    "  add.s64   %rd55, %rd53, %rd54;\n"
    "  ld.global.v4.f32   {%f49, %f50, %f51, %f52}, [%rd55];\n"
    "  mul.f32   %f57, %f50, %f50;\n"
    "  fma.rn.f32   %f58, %f49, %f49, %f57;\n"
    "  fma.rn.f32   %f59, %f51, %f51, %f58;\n"
    "  fma.rn.f32   %f60, %f52, %f52, %f59;\n"
    "  add.f32   %f61, %f48, %f60;\n"
    "  add.s64   %rd56, %rd80, %rd3;\n"
    "  add.s64   %rd57, %rd56, %rd3;\n"
    "  add.s64   %rd58, %rd55, %rd54;\n"
    "  ld.global.v4.f32   {%f62, %f63, %f64, %f65}, [%rd58];\n"
    "  mul.f32   %f70, %f63, %f63;\n"
    "  fma.rn.f32   %f71, %f62, %f62, %f70;\n"
    "  fma.rn.f32   %f72, %f64, %f64, %f71;\n"
    "  fma.rn.f32   %f73, %f65, %f65, %f72;\n"
    "  add.f32   %f74, %f61, %f73;\n"
    "  add.s64   %rd59, %rd57, %rd3;\n"
    "  add.s64   %rd60, %rd58, %rd54;\n"
    "  ld.global.v4.f32   {%f75, %f76, %f77, %f78}, [%rd60];\n"
    "  mul.f32   %f83, %f76, %f76;\n"
    "  fma.rn.f32   %f84, %f75, %f75, %f83;\n"
    "  fma.rn.f32   %f85, %f77, %f77, %f84;\n"
    "  fma.rn.f32   %f86, %f78, %f78, %f85;\n"
    "  add.f32   %f124, %f74, %f86;\n"
    "  add.s64   %rd80, %rd59, %rd3;\n"
    "  setp.lt.s64   %p7, %rd80, %rd5;\n"
    "  @%p7 bra   $L__BB17_10;\n"
    "$L__BB17_11:\n"
    "  add.s64   %rd87, %rd82, %rd2;\n"
    "  setp.ge.s64   %p8, %rd87, %rd40;\n"
    "  @%p8 bra   $L__BB17_21;\n"
    "  not.b64   %rd61, %rd87;\n"
    "  add.s64   %rd24, %rd61, %rd40;\n"
    "  or.b64    %rd62, %rd24, %rd3;\n"
    "  and.b64    %rd63, %rd62, -4294967296;\n"
    "  setp.eq.s64   %p9, %rd63, 0;\n"
    "  @%p9 bra   $L__BB17_14;\n"
    "  div.u64   %rd83, %rd24, %rd3;\n"
    "  bra.uni   $L__BB17_15;\n"
    "$L__BB17_14:\n"
    "  cvt.u32.u64   %r22, %rd3;\n"
    "  cvt.u32.u64   %r23, %rd24;\n"
    "  div.u32   %r24, %r23, %r22;\n"
    "  cvt.u64.u32   %rd83, %r24;\n"
    "$L__BB17_15:\n"
    "  add.s64   %rd64, %rd83, 1;\n"
    "  and.b64    %rd86, %rd64, 3;\n"
    "  setp.eq.s64   %p10, %rd86, 0;\n"
    "  @%p10 bra   $L__BB17_18;\n"
    "  shl.b64   %rd65, %rd87, 2;\n"
    "  add.s64   %rd84, %rd1, %rd65;\n"
    "  shl.b64   %rd30, %rd3, 2;\n"
    "$L__BB17_17:\n"
    "  .pragma \"nounroll\";\n"
    "  ld.global.f32   %f88, [%rd84];\n"
    "  fma.rn.f32   %f124, %f88, %f88, %f124;\n"
    "  add.s64   %rd87, %rd87, %rd3;\n"
    "  add.s64   %rd84, %rd84, %rd30;\n"
    "  add.s64   %rd86, %rd86, -1;\n"
    "  setp.ne.s64   %p11, %rd86, 0;\n"
    "  @%p11 bra   $L__BB17_17;\n"
    "$L__BB17_18:\n"
    "  setp.lt.u64   %p12, %rd83, 3;\n"
    "  @%p12 bra   $L__BB17_21;\n"
    "  shl.b64   %rd68, %rd3, 2;\n"
    "$L__BB17_20:\n"
    "  shl.b64   %rd66, %rd87, 2;\n"
    "  add.s64   %rd67, %rd1, %rd66;\n"
    "  ld.global.f32   %f89, [%rd67];\n"
    "  fma.rn.f32   %f90, %f89, %f89, %f124;\n"
    "  add.s64   %rd69, %rd67, %rd68;\n"
    "  ld.global.f32   %f91, [%rd69];\n"
    "  fma.rn.f32   %f92, %f91, %f91, %f90;\n"
    "  add.s64   %rd70, %rd87, %rd3;\n"
    "  add.s64   %rd71, %rd70, %rd3;\n"
    "  add.s64   %rd72, %rd69, %rd68;\n"
    "  ld.global.f32   %f93, [%rd72];\n"
    "  fma.rn.f32   %f94, %f93, %f93, %f92;\n"
    "  add.s64   %rd73, %rd71, %rd3;\n"
    "  add.s64   %rd74, %rd72, %rd68;\n"
    "  ld.global.f32   %f95, [%rd74];\n"
    "  fma.rn.f32   %f124, %f95, %f95, %f94;\n"
    "  add.s64   %rd87, %rd73, %rd3;\n"
    "  setp.lt.s64   %p13, %rd87, %rd40;\n"
    "  @%p13 bra   $L__BB17_20;\n"
    "$L__BB17_21:\n"
    "  mov.u32   %r25, 16;\n"
    "  mov.u32   %r34, -1;\n"
    "  shfl.sync.bfly.b32 %f96, %f124, %r25, 31, %r34;\n"
    "  add.f32   %f99, %f124, %f96;\n"
    "  mov.u32   %r27, 8;\n"
    "  shfl.sync.bfly.b32 %f98, %f99, %r27, 31, %r34;\n"
    "  add.f32   %f101, %f99, %f98;\n"
    "  mov.u32   %r29, 4;\n"
    "  shfl.sync.bfly.b32 %f100, %f101, %r29, 31, %r34;\n"
    "  add.f32   %f103, %f101, %f100;\n"
    "  mov.u32   %r31, 2;\n"
    "  shfl.sync.bfly.b32 %f102, %f103, %r31, 31, %r34;\n"
    "  add.f32   %f105, %f103, %f102;\n"
    "  mov.u32   %r33, 1;\n"
    "  shfl.sync.bfly.b32 %f104, %f105, %r33, 31, %r34;\n"
    "  add.f32   %f15, %f105, %f104;\n"
    "  mov.u32 %r35, %tid.x;\n"
    "  and.b32    %r1, %r35, 31;\n"
    "  mov.u32 %r38, %tid.x;\n"
    "  mov.u32 %r41, %ntid.x;\n"
    "  bar.sync 0;\n"
    "  setp.ne.s32   %p14, %r1, 0;\n"
    "  @%p14 bra   $L__BB17_23;\n"
    "  shr.u32   %r44, %r38, 3;\n"
    "  and.b32    %r45, %r44, 536870908;\n"
    "  mov.u32   %r46, _ZZ19alien_xf_grad_sumsqE2sh;\n"
    "  add.s32   %r47, %r46, %r45;\n"
    "  st.shared.f32   [%r47], %f15;\n"
    "$L__BB17_23:\n"
    "  bar.sync 0;\n"
    "  add.s32   %r48, %r41, 31;\n"
    "  shr.u32   %r49, %r48, 5;\n"
    "  setp.ge.u32   %p15, %r1, %r49;\n"
    "  mov.f32   %f130, 0f00000000;\n"
    "  @%p15 bra   $L__BB17_25;\n"
    "  shl.b32   %r50, %r1, 2;\n"
    "  mov.u32   %r51, _ZZ19alien_xf_grad_sumsqE2sh;\n"
    "  add.s32   %r52, %r51, %r50;\n"
    "  ld.shared.f32   %f130, [%r52];\n"
    "$L__BB17_25:\n"
    "  mov.u32   %r53, 16;\n"
    "  mov.u32   %r62, -1;\n"
    "  shfl.sync.bfly.b32 %f107, %f130, %r53, 31, %r62;\n"
    "  add.f32   %f110, %f130, %f107;\n"
    "  mov.u32   %r55, 8;\n"
    "  shfl.sync.bfly.b32 %f109, %f110, %r55, 31, %r62;\n"
    "  add.f32   %f112, %f110, %f109;\n"
    "  mov.u32   %r57, 4;\n"
    "  shfl.sync.bfly.b32 %f111, %f112, %r57, 31, %r62;\n"
    "  add.f32   %f114, %f112, %f111;\n"
    "  mov.u32   %r59, 2;\n"
    "  shfl.sync.bfly.b32 %f113, %f114, %r59, 31, %r62;\n"
    "  add.f32   %f116, %f114, %f113;\n"
    "  mov.u32   %r61, 1;\n"
    "  shfl.sync.bfly.b32 %f115, %f116, %r61, 31, %r62;\n"
    "  add.f32   %f18, %f116, %f115;\n"
    "  mov.u32 %r63, %tid.x;\n"
    "  setp.ne.s32   %p16, %r63, 0;\n"
    "  @%p16 bra   $L__BB17_27;\n"
    "  add.s64   %rd75, %rd41, 4;\n"
    "  atom.add.f32 %f117, [%rd75], %f18;\n"
    "$L__BB17_27:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry alien_xf_adamw(\n"
    "  .param .u64 alien_xf_adamw_param_0,\n"
    "  .param .u64 alien_xf_adamw_param_1,\n"
    "  .param .u64 alien_xf_adamw_param_2,\n"
    "  .param .u64 alien_xf_adamw_param_3,\n"
    "  .param .u64 alien_xf_adamw_param_4,\n"
    "  .param .u64 alien_xf_adamw_param_5,\n"
    "  .param .u64 alien_xf_adamw_param_6,\n"
    "  .param .f32 alien_xf_adamw_param_7,\n"
    "  .param .f32 alien_xf_adamw_param_8,\n"
    "  .param .f32 alien_xf_adamw_param_9,\n"
    "  .param .f32 alien_xf_adamw_param_10,\n"
    "  .param .f32 alien_xf_adamw_param_11,\n"
    "  .param .f32 alien_xf_adamw_param_12\n"
    ")\n"
    "{\n"
    "  .reg .pred   %p<19>;\n"
    "  .reg .b16   %rs<6>;\n"
    "  .reg .f32   %f<207>;\n"
    "  .reg .b32   %r<19>;\n"
    "  .reg .b64   %rd<120>;\n"
    "  ld.param.u64   %rd42, [alien_xf_adamw_param_0];\n"
    "  ld.param.u64   %rd43, [alien_xf_adamw_param_1];\n"
    "  ld.param.u64   %rd44, [alien_xf_adamw_param_2];\n"
    "  ld.param.u64   %rd45, [alien_xf_adamw_param_3];\n"
    "  ld.param.u64   %rd46, [alien_xf_adamw_param_4];\n"
    "  ld.param.u64   %rd47, [alien_xf_adamw_param_5];\n"
    "  ld.param.u64   %rd48, [alien_xf_adamw_param_6];\n"
    "  ld.param.f32   %f9, [alien_xf_adamw_param_7];\n"
    "  ld.param.f32   %f10, [alien_xf_adamw_param_8];\n"
    "  ld.param.f32   %f11, [alien_xf_adamw_param_9];\n"
    "  ld.param.f32   %f12, [alien_xf_adamw_param_10];\n"
    "  ld.param.f32   %f13, [alien_xf_adamw_param_11];\n"
    "  ld.param.f32   %f14, [alien_xf_adamw_param_12];\n"
    "  cvta.to.global.u64   %rd1, %rd46;\n"
    "  cvta.to.global.u64   %rd2, %rd45;\n"
    "  cvta.to.global.u64   %rd3, %rd44;\n"
    "  cvta.to.global.u64   %rd4, %rd43;\n"
    "  cvta.to.global.u64   %rd5, %rd42;\n"
    "  cvta.to.global.u64   %rd6, %rd48;\n"
    "  setp.leu.f32   %p1, %f14, 0f00000000;\n"
    "  mov.f32   %f206, 0f3F800000;\n"
    "  @%p1 bra   $L__BB18_2;\n"
    "  ld.global.f32   %f16, [%rd6+4];\n"
    "  sqrt.rn.f32   %f17, %f16;\n"
    "  add.f32   %f18, %f17, 0f358637BD;\n"
    "  div.rn.f32   %f19, %f14, %f18;\n"
    "  min.NaN.f32   %f206, %f19, 0f3F800000;\n"
    "$L__BB18_2:\n"
    "  ld.global.f32   %f3, [%rd6+8];\n"
    "  mov.u64   %rd109, 0;\n"
    "  ld.global.f32   %f4, [%rd6+12];\n"
    "  mov.u32 %r1, %ctaid.x;\n"
    "  mov.u32 %r4, %ntid.x;\n"
    "  mul.wide.u32   %rd50, %r4, %r1;\n"
    "  mov.u32 %r7, %tid.x;\n"
    "  cvt.u64.u32   %rd51, %r7;\n"
    "  add.s64   %rd7, %rd50, %rd51;\n"
    "  mov.u32 %r10, %nctaid.x;\n"
    "  mov.u32 %r13, %ntid.x;\n"
    "  mul.wide.u32   %rd8, %r13, %r10;\n"
    "  and.b64    %rd52, %rd42, 15;\n"
    "  setp.ne.s64   %p2, %rd52, 0;\n"
    "  @%p2 bra   $L__BB18_13;\n"
    "  and.b64    %rd54, %rd43, 15;\n"
    "  setp.ne.s64   %p3, %rd54, 0;\n"
    "  @%p3 bra   $L__BB18_13;\n"
    "  and.b64    %rd56, %rd44, 15;\n"
    "  setp.ne.s64   %p4, %rd56, 0;\n"
    "  @%p4 bra   $L__BB18_13;\n"
    "  and.b64    %rd58, %rd45, 15;\n"
    "  setp.ne.s64   %p5, %rd58, 0;\n"
    "  @%p5 bra   $L__BB18_13;\n"
    "  bra.uni   $L__BB18_6;\n"
    "$L__BB18_13:\n"
    "  add.s64   %rd118, %rd109, %rd7;\n"
    "  setp.ge.s64   %p11, %rd118, %rd47;\n"
    "  @%p11 bra   $L__BB18_25;\n"
    "  setp.eq.s64   %p12, %rd46, 0;\n"
    "  @%p12 bra   $L__BB18_16;\n"
    "$L__BB18_15:\n"
    "  shl.b64   %rd75, %rd118, 2;\n"
    "  add.s64   %rd76, %rd4, %rd75;\n"
    "  ld.global.f32   %f105, [%rd76];\n"
    "  mul.f32   %f106, %f206, %f105;\n"
    "  add.s64   %rd77, %rd5, %rd75;\n"
    "  ld.global.f32   %f107, [%rd77];\n"
    "  mul.f32   %f108, %f107, %f9;\n"
    "  add.s64   %rd78, %rd3, %rd75;\n"
    "  ld.global.f32   %f109, [%rd78];\n"
    "  sub.f32   %f110, %f106, %f109;\n"
    "  fma.rn.f32   %f111, %f110, %f10, %f109;\n"
    "  add.s64   %rd79, %rd2, %rd75;\n"
    "  ld.global.f32   %f112, [%rd79];\n"
    "  mul.f32   %f113, %f106, %f12;\n"
    "  mul.f32   %f114, %f106, %f113;\n"
    "  fma.rn.f32   %f115, %f112, %f11, %f114;\n"
    "  sqrt.rn.f32   %f116, %f115;\n"
    "  div.rn.f32   %f117, %f116, %f4;\n"
    "  add.f32   %f118, %f117, %f13;\n"
    "  div.rn.f32   %f119, %f111, %f118;\n"
    "  mul.f32   %f120, %f3, %f119;\n"
    "  sub.f32   %f104, %f108, %f120;\n"
    "  st.global.f32   [%rd77], %f104;\n"
    "  st.global.f32   [%rd78], %f111;\n"
    "  st.global.f32   [%rd79], %f115;\n"
    "  cvt.rn.bf16.f32 %rs5, %f104;\n"
    "  shl.b64   %rd80, %rd118, 1;\n"
    "  add.s64   %rd81, %rd1, %rd80;\n"
    "  st.global.u16   [%rd81], %rs5;\n"
    "  add.s64   %rd118, %rd118, %rd8;\n"
    "  setp.lt.s64   %p13, %rd118, %rd47;\n"
    "  @%p13 bra   $L__BB18_15;\n"
    "  bra.uni   $L__BB18_25;\n"
    "$L__BB18_16:\n"
    "  not.b64   %rd82, %rd118;\n"
    "  add.s64   %rd17, %rd82, %rd47;\n"
    "  or.b64    %rd83, %rd17, %rd8;\n"
    "  and.b64    %rd84, %rd83, -4294967296;\n"
    "  setp.eq.s64   %p14, %rd84, 0;\n"
    "  @%p14 bra   $L__BB18_18;\n"
    "  div.u64   %rd111, %rd17, %rd8;\n"
    "  bra.uni   $L__BB18_19;\n"
    "$L__BB18_18:\n"
    "  cvt.u32.u64   %r16, %rd8;\n"
    "  cvt.u32.u64   %r17, %rd17;\n"
    "  div.u32   %r18, %r17, %r16;\n"
    "  cvt.u64.u32   %rd111, %r18;\n"
    "$L__BB18_19:\n"
    "  add.s64   %rd85, %rd111, 1;\n"
    "  and.b64    %rd117, %rd85, 3;\n"
    "  setp.eq.s64   %p15, %rd117, 0;\n"
    "  @%p15 bra   $L__BB18_22;\n"
    "  shl.b64   %rd86, %rd118, 2;\n"
    "  add.s64   %rd115, %rd4, %rd86;\n"
    "  shl.b64   %rd23, %rd8, 2;\n"
    "  add.s64   %rd114, %rd5, %rd86;\n"
    "  add.s64   %rd113, %rd2, %rd86;\n"
    "  add.s64   %rd112, %rd3, %rd86;\n"
    "$L__BB18_21:\n"
    "  .pragma \"nounroll\";\n"
    "  ld.global.f32   %f121, [%rd115];\n"
    "  mul.f32   %f122, %f206, %f121;\n"
    "  ld.global.f32   %f123, [%rd114];\n"
    "  mul.f32   %f124, %f123, %f9;\n"
    "  ld.global.f32   %f125, [%rd112];\n"
    "  sub.f32   %f126, %f122, %f125;\n"
    "  fma.rn.f32   %f127, %f126, %f10, %f125;\n"
    "  ld.global.f32   %f128, [%rd113];\n"
    "  mul.f32   %f129, %f122, %f12;\n"
    "  mul.f32   %f130, %f122, %f129;\n"
    "  fma.rn.f32   %f131, %f128, %f11, %f130;\n"
    "  sqrt.rn.f32   %f132, %f131;\n"
    "  div.rn.f32   %f133, %f132, %f4;\n"
    "  add.f32   %f134, %f133, %f13;\n"
    "  div.rn.f32   %f135, %f127, %f134;\n"
    "  mul.f32   %f136, %f3, %f135;\n"
    "  sub.f32   %f137, %f124, %f136;\n"
    "  st.global.f32   [%rd114], %f137;\n"
    "  st.global.f32   [%rd112], %f127;\n"
    "  st.global.f32   [%rd113], %f131;\n"
    "  add.s64   %rd118, %rd118, %rd8;\n"
    "  add.s64   %rd115, %rd115, %rd23;\n"
    "  add.s64   %rd114, %rd114, %rd23;\n"
    "  add.s64   %rd113, %rd113, %rd23;\n"
    "  add.s64   %rd112, %rd112, %rd23;\n"
    "  add.s64   %rd117, %rd117, -1;\n"
    "  setp.ne.s64   %p16, %rd117, 0;\n"
    "  @%p16 bra   $L__BB18_21;\n"
    "$L__BB18_22:\n"
    "  setp.lt.u64   %p17, %rd111, 3;\n"
    "  @%p17 bra   $L__BB18_25;\n"
    "  shl.b64   %rd92, %rd8, 2;\n"
    "$L__BB18_24:\n"
    "  shl.b64   %rd87, %rd118, 2;\n"
    "  add.s64   %rd88, %rd4, %rd87;\n"
    "  ld.global.f32   %f138, [%rd88];\n"
    "  mul.f32   %f139, %f206, %f138;\n"
    "  add.s64   %rd89, %rd5, %rd87;\n"
    "  ld.global.f32   %f140, [%rd89];\n"
    "  mul.f32   %f141, %f140, %f9;\n"
    "  add.s64   %rd90, %rd3, %rd87;\n"
    "  ld.global.f32   %f142, [%rd90];\n"
    "  sub.f32   %f143, %f139, %f142;\n"
    "  fma.rn.f32   %f144, %f143, %f10, %f142;\n"
    "  add.s64   %rd91, %rd2, %rd87;\n"
    "  ld.global.f32   %f145, [%rd91];\n"
    "  mul.f32   %f146, %f139, %f12;\n"
    "  mul.f32   %f147, %f139, %f146;\n"
    "  fma.rn.f32   %f148, %f145, %f11, %f147;\n"
    "  sqrt.rn.f32   %f149, %f148;\n"
    "  div.rn.f32   %f150, %f149, %f4;\n"
    "  add.f32   %f151, %f150, %f13;\n"
    "  div.rn.f32   %f152, %f144, %f151;\n"
    "  mul.f32   %f153, %f3, %f152;\n"
    "  sub.f32   %f154, %f141, %f153;\n"
    "  st.global.f32   [%rd89], %f154;\n"
    "  st.global.f32   [%rd90], %f144;\n"
    "  st.global.f32   [%rd91], %f148;\n"
    "  add.s64   %rd93, %rd90, %rd92;\n"
    "  add.s64   %rd94, %rd91, %rd92;\n"
    "  add.s64   %rd95, %rd89, %rd92;\n"
    "  add.s64   %rd96, %rd88, %rd92;\n"
    "  ld.global.f32   %f155, [%rd96];\n"
    "  mul.f32   %f156, %f206, %f155;\n"
    "  ld.global.f32   %f157, [%rd95];\n"
    "  mul.f32   %f158, %f157, %f9;\n"
    "  ld.global.f32   %f159, [%rd93];\n"
    "  sub.f32   %f160, %f156, %f159;\n"
    "  fma.rn.f32   %f161, %f160, %f10, %f159;\n"
    "  ld.global.f32   %f162, [%rd94];\n"
    "  mul.f32   %f163, %f156, %f12;\n"
    "  mul.f32   %f164, %f156, %f163;\n"
    "  fma.rn.f32   %f165, %f162, %f11, %f164;\n"
    "  sqrt.rn.f32   %f166, %f165;\n"
    "  div.rn.f32   %f167, %f166, %f4;\n"
    "  add.f32   %f168, %f167, %f13;\n"
    "  div.rn.f32   %f169, %f161, %f168;\n"
    "  mul.f32   %f170, %f3, %f169;\n"
    "  sub.f32   %f171, %f158, %f170;\n"
    "  st.global.f32   [%rd95], %f171;\n"
    "  st.global.f32   [%rd93], %f161;\n"
    "  st.global.f32   [%rd94], %f165;\n"
    "  add.s64   %rd97, %rd118, %rd8;\n"
    "  add.s64   %rd98, %rd97, %rd8;\n"
    "  add.s64   %rd99, %rd93, %rd92;\n"
    "  add.s64   %rd100, %rd94, %rd92;\n"
    "  add.s64   %rd101, %rd95, %rd92;\n"
    "  add.s64   %rd102, %rd96, %rd92;\n"
    "  ld.global.f32   %f172, [%rd102];\n"
    "  mul.f32   %f173, %f206, %f172;\n"
    "  ld.global.f32   %f174, [%rd101];\n"
    "  mul.f32   %f175, %f174, %f9;\n"
    "  ld.global.f32   %f176, [%rd99];\n"
    "  sub.f32   %f177, %f173, %f176;\n"
    "  fma.rn.f32   %f178, %f177, %f10, %f176;\n"
    "  ld.global.f32   %f179, [%rd100];\n"
    "  mul.f32   %f180, %f173, %f12;\n"
    "  mul.f32   %f181, %f173, %f180;\n"
    "  fma.rn.f32   %f182, %f179, %f11, %f181;\n"
    "  sqrt.rn.f32   %f183, %f182;\n"
    "  div.rn.f32   %f184, %f183, %f4;\n"
    "  add.f32   %f185, %f184, %f13;\n"
    "  div.rn.f32   %f186, %f178, %f185;\n"
    "  mul.f32   %f187, %f3, %f186;\n"
    "  sub.f32   %f188, %f175, %f187;\n"
    "  st.global.f32   [%rd101], %f188;\n"
    "  st.global.f32   [%rd99], %f178;\n"
    "  st.global.f32   [%rd100], %f182;\n"
    "  add.s64   %rd103, %rd98, %rd8;\n"
    "  add.s64   %rd104, %rd99, %rd92;\n"
    "  add.s64   %rd105, %rd100, %rd92;\n"
    "  add.s64   %rd106, %rd101, %rd92;\n"
    "  add.s64   %rd107, %rd102, %rd92;\n"
    "  ld.global.f32   %f189, [%rd107];\n"
    "  mul.f32   %f190, %f206, %f189;\n"
    "  ld.global.f32   %f191, [%rd106];\n"
    "  mul.f32   %f192, %f191, %f9;\n"
    "  ld.global.f32   %f193, [%rd104];\n"
    "  sub.f32   %f194, %f190, %f193;\n"
    "  fma.rn.f32   %f195, %f194, %f10, %f193;\n"
    "  ld.global.f32   %f196, [%rd105];\n"
    "  mul.f32   %f197, %f190, %f12;\n"
    "  mul.f32   %f198, %f190, %f197;\n"
    "  fma.rn.f32   %f199, %f196, %f11, %f198;\n"
    "  sqrt.rn.f32   %f200, %f199;\n"
    "  div.rn.f32   %f201, %f200, %f4;\n"
    "  add.f32   %f202, %f201, %f13;\n"
    "  div.rn.f32   %f203, %f195, %f202;\n"
    "  mul.f32   %f204, %f3, %f203;\n"
    "  sub.f32   %f205, %f192, %f204;\n"
    "  st.global.f32   [%rd106], %f205;\n"
    "  st.global.f32   [%rd104], %f195;\n"
    "  st.global.f32   [%rd105], %f199;\n"
    "  add.s64   %rd118, %rd103, %rd8;\n"
    "  setp.lt.s64   %p18, %rd118, %rd47;\n"
    "  @%p18 bra   $L__BB18_24;\n"
    "$L__BB18_25:\n"
    "  ret;\n"
    "$L__BB18_6:\n"
    "  setp.eq.s64   %p6, %rd46, 0;\n"
    "  @%p6 bra   $L__BB18_8;\n"
    "  and.b64    %rd60, %rd46, 7;\n"
    "  setp.ne.s64   %p7, %rd60, 0;\n"
    "  @%p7 bra   $L__BB18_13;\n"
    "$L__BB18_8:\n"
    "  and.b64    %rd109, %rd47, -4;\n"
    "  shr.s64   %rd10, %rd47, 2;\n"
    "  setp.ge.s64   %p8, %rd7, %rd10;\n"
    "  @%p8 bra   $L__BB18_13;\n"
    "  mov.u64   %rd108, %rd7;\n"
    "$L__BB18_10:\n"
    "  shl.b64   %rd61, %rd108, 4;\n"
    "  add.s64   %rd62, %rd5, %rd61;\n"
    "  ld.global.v4.f32   {%f20, %f21, %f22, %f23}, [%rd62];\n"
    "  add.s64   %rd63, %rd4, %rd61;\n"
    "  ld.global.v4.f32   {%f28, %f29, %f30, %f31}, [%rd63];\n"
    "  add.s64   %rd64, %rd3, %rd61;\n"
    "  ld.global.v4.f32   {%f36, %f37, %f38, %f39}, [%rd64];\n"
    "  add.s64   %rd65, %rd2, %rd61;\n"
    "  ld.global.v4.f32   {%f44, %f45, %f46, %f47}, [%rd65];\n"
    "  mul.f32   %f52, %f206, %f28;\n"
    "  mul.f32   %f53, %f20, %f9;\n"
    "  sub.f32   %f54, %f52, %f36;\n"
    "  mul.f32   %f55, %f52, %f12;\n"
    "  mul.f32   %f56, %f52, %f55;\n"
    "  fma.rn.f32   %f57, %f44, %f11, %f56;\n"
    "  sqrt.rn.f32   %f58, %f57;\n"
    "  div.rn.f32   %f59, %f58, %f4;\n"
    "  add.f32   %f60, %f59, %f13;\n"
    "  fma.rn.f32   %f61, %f54, %f10, %f36;\n"
    "  div.rn.f32   %f62, %f61, %f60;\n"
    "  mul.f32   %f63, %f3, %f62;\n"
    "  sub.f32   %f5, %f53, %f63;\n"
    "  mul.f32   %f64, %f206, %f29;\n"
    "  mul.f32   %f65, %f21, %f9;\n"
    "  sub.f32   %f66, %f64, %f37;\n"
    "  mul.f32   %f67, %f64, %f12;\n"
    "  mul.f32   %f68, %f64, %f67;\n"
    "  fma.rn.f32   %f69, %f45, %f11, %f68;\n"
    "  sqrt.rn.f32   %f70, %f69;\n"
    "  div.rn.f32   %f71, %f70, %f4;\n"
    "  add.f32   %f72, %f71, %f13;\n"
    "  fma.rn.f32   %f73, %f66, %f10, %f37;\n"
    "  div.rn.f32   %f74, %f73, %f72;\n"
    "  mul.f32   %f75, %f3, %f74;\n"
    "  sub.f32   %f6, %f65, %f75;\n"
    "  mul.f32   %f76, %f206, %f30;\n"
    "  mul.f32   %f77, %f22, %f9;\n"
    "  sub.f32   %f78, %f76, %f38;\n"
    "  mul.f32   %f79, %f76, %f12;\n"
    "  mul.f32   %f80, %f76, %f79;\n"
    "  fma.rn.f32   %f81, %f46, %f11, %f80;\n"
    "  sqrt.rn.f32   %f82, %f81;\n"
    "  div.rn.f32   %f83, %f82, %f4;\n"
    "  add.f32   %f84, %f83, %f13;\n"
    "  fma.rn.f32   %f85, %f78, %f10, %f38;\n"
    "  div.rn.f32   %f86, %f85, %f84;\n"
    "  mul.f32   %f87, %f3, %f86;\n"
    "  sub.f32   %f7, %f77, %f87;\n"
    "  mul.f32   %f88, %f206, %f31;\n"
    "  mul.f32   %f89, %f23, %f9;\n"
    "  sub.f32   %f90, %f88, %f39;\n"
    "  mul.f32   %f91, %f88, %f12;\n"
    "  mul.f32   %f92, %f88, %f91;\n"
    "  fma.rn.f32   %f93, %f47, %f11, %f92;\n"
    "  sqrt.rn.f32   %f94, %f93;\n"
    "  div.rn.f32   %f95, %f94, %f4;\n"
    "  add.f32   %f96, %f95, %f13;\n"
    "  fma.rn.f32   %f97, %f90, %f10, %f39;\n"
    "  div.rn.f32   %f98, %f97, %f96;\n"
    "  mul.f32   %f99, %f3, %f98;\n"
    "  sub.f32   %f8, %f89, %f99;\n"
    "  st.global.v4.f32   [%rd62], {%f5, %f6, %f7, %f8};\n"
    "  st.global.v4.f32   [%rd64], {%f61, %f73, %f85, %f97};\n"
    "  st.global.v4.f32   [%rd65], {%f57, %f69, %f81, %f93};\n"
    "  @%p6 bra   $L__BB18_12;\n"
    "  cvt.rn.bf16.f32 %rs1, %f5;\n"
    "  cvt.u64.u16   %rd66, %rs1;\n"
    "  cvt.rn.bf16.f32 %rs2, %f6;\n"
    "  cvt.u64.u16   %rd67, %rs2;\n"
    "  bfi.b64   %rd68, %rd67, %rd66, 16, 16;\n"
    "  cvt.rn.bf16.f32 %rs3, %f7;\n"
    "  cvt.u64.u16   %rd69, %rs3;\n"
    "  cvt.rn.bf16.f32 %rs4, %f8;\n"
    "  cvt.u64.u16   %rd70, %rs4;\n"
    "  bfi.b64   %rd71, %rd70, %rd69, 16, 48;\n"
    "  bfi.b64   %rd72, %rd71, %rd68, 32, 32;\n"
    "  shl.b64   %rd73, %rd108, 3;\n"
    "  add.s64   %rd74, %rd1, %rd73;\n"
    "  st.global.u64   [%rd74], %rd72;\n"
    "$L__BB18_12:\n"
    "  add.s64   %rd108, %rd108, %rd8;\n"
    "  setp.lt.s64   %p10, %rd108, %rd10;\n"
    "  @%p10 bra   $L__BB18_10;\n"
    "  bra.uni   $L__BB18_13;\n"
    "}\n"
    ".visible .entry alien_xf_cast(\n"
    "  .param .u64 alien_xf_cast_param_0,\n"
    "  .param .u64 alien_xf_cast_param_1,\n"
    "  .param .u64 alien_xf_cast_param_2,\n"
    "  .param .u32 alien_xf_cast_param_3\n"
    ")\n"
    "{\n"
    "  .reg .pred   %p<12>;\n"
    "  .reg .b16   %rs<3>;\n"
    "  .reg .f32   %f<6>;\n"
    "  .reg .b32   %r<41>;\n"
    "  .reg .b64   %rd<39>;\n"
    "  ld.param.u64   %rd13, [alien_xf_cast_param_0];\n"
    "  ld.param.u64   %rd14, [alien_xf_cast_param_1];\n"
    "  ld.param.u64   %rd12, [alien_xf_cast_param_2];\n"
    "  ld.param.u32   %r2, [alien_xf_cast_param_3];\n"
    "  cvta.to.global.u64   %rd1, %rd14;\n"
    "  cvta.to.global.u64   %rd2, %rd13;\n"
    "  mov.u32 %r3, %ctaid.x;\n"
    "  mov.u32 %r6, %ntid.x;\n"
    "  mul.wide.u32   %rd15, %r6, %r3;\n"
    "  mov.u32 %r9, %tid.x;\n"
    "  cvt.u64.u32   %rd16, %r9;\n"
    "  add.s64   %rd3, %rd15, %rd16;\n"
    "  setp.ge.s64   %p1, %rd3, %rd12;\n"
    "  @%p1 bra   $L__BB19_12;\n"
    "  and.b32    %r1, %r2, 2;\n"
    "  and.b32    %r12, %r2, 1;\n"
    "  setp.eq.b32   %p2, %r12, 1;\n"
    "  mov.pred   %p3, 0;\n"
    "  xor.pred    %p4, %p2, %p3;\n"
    "  not.pred   %p5, %p4;\n"
    "  @%p5 bra   $L__BB19_7;\n"
    "  bra.uni   $L__BB19_2;\n"
    "$L__BB19_7:\n"
    "  setp.eq.s32   %p9, %r1, 0;\n"
    "  @%p9 bra   $L__BB19_10;\n"
    "  bra.uni   $L__BB19_8;\n"
    "$L__BB19_10:\n"
    "  mov.u32 %r35, %nctaid.x;\n"
    "  mov.u32 %r38, %ntid.x;\n"
    "  mul.wide.u32   %rd34, %r38, %r35;\n"
    "$L__BB19_11:\n"
    "  shl.b64   %rd31, %rd3, 2;\n"
    "  add.s64   %rd32, %rd2, %rd31;\n"
    "  ld.global.f32   %f5, [%rd32];\n"
    "  add.s64   %rd33, %rd1, %rd31;\n"
    "  st.global.f32   [%rd33], %f5;\n"
    "  add.s64   %rd3, %rd34, %rd3;\n"
    "  setp.lt.s64   %p11, %rd3, %rd12;\n"
    "  @%p11 bra   $L__BB19_11;\n"
    "  bra.uni   $L__BB19_12;\n"
    "$L__BB19_2:\n"
    "  setp.eq.s32   %p6, %r1, 0;\n"
    "  @%p6 bra   $L__BB19_5;\n"
    "  bra.uni   $L__BB19_3;\n"
    "$L__BB19_5:\n"
    "  mov.u32 %r22, %nctaid.x;\n"
    "  mov.u32 %r25, %ntid.x;\n"
    "  mul.wide.u32   %rd25, %r25, %r22;\n"
    "$L__BB19_6:\n"
    "  shl.b64   %rd21, %rd3, 1;\n"
    "  add.s64   %rd22, %rd2, %rd21;\n"
    "  ld.global.u16   %r28, [%rd22];\n"
    "  shl.b32   %r21, %r28, 16;\n"
    "  mov.b32 %f3, %r21;\n"
    "  shl.b64   %rd23, %rd3, 2;\n"
    "  add.s64   %rd24, %rd1, %rd23;\n"
    "  st.global.f32   [%rd24], %f3;\n"
    "  add.s64   %rd3, %rd25, %rd3;\n"
    "  setp.lt.s64   %p8, %rd3, %rd12;\n"
    "  @%p8 bra   $L__BB19_6;\n"
    "  bra.uni   $L__BB19_12;\n"
    "$L__BB19_8:\n"
    "  mov.u32 %r29, %nctaid.x;\n"
    "  mov.u32 %r32, %ntid.x;\n"
    "  mul.wide.u32   %rd30, %r32, %r29;\n"
    "$L__BB19_9:\n"
    "  shl.b64   %rd26, %rd3, 2;\n"
    "  add.s64   %rd27, %rd2, %rd26;\n"
    "  ld.global.f32   %f4, [%rd27];\n"
    "  cvt.rn.bf16.f32 %rs2, %f4;\n"
    "  shl.b64   %rd28, %rd3, 1;\n"
    "  add.s64   %rd29, %rd1, %rd28;\n"
    "  st.global.u16   [%rd29], %rs2;\n"
    "  add.s64   %rd3, %rd30, %rd3;\n"
    "  setp.lt.s64   %p10, %rd3, %rd12;\n"
    "  @%p10 bra   $L__BB19_9;\n"
    "  bra.uni   $L__BB19_12;\n"
    "$L__BB19_3:\n"
    "  mov.u32 %r14, %nctaid.x;\n"
    "  mov.u32 %r17, %ntid.x;\n"
    "  mul.wide.u32   %rd20, %r17, %r14;\n"
    "$L__BB19_4:\n"
    "  shl.b64   %rd17, %rd3, 1;\n"
    "  add.s64   %rd18, %rd2, %rd17;\n"
    "  ld.global.u16   %r20, [%rd18];\n"
    "  shl.b32   %r13, %r20, 16;\n"
    "  mov.b32 %f1, %r13;\n"
    "  cvt.rn.bf16.f32 %rs1, %f1;\n"
    "  add.s64   %rd19, %rd1, %rd17;\n"
    "  st.global.u16   [%rd19], %rs1;\n"
    "  add.s64   %rd3, %rd20, %rd3;\n"
    "  setp.lt.s64   %p7, %rd3, %rd12;\n"
    "  @%p7 bra   $L__BB19_4;\n"
    "$L__BB19_12:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry alien_xf_argmax(\n"
    "  .param .u64 alien_xf_argmax_param_0,\n"
    "  .param .u64 alien_xf_argmax_param_1,\n"
    "  .param .u32 alien_xf_argmax_param_2,\n"
    "  .param .u32 alien_xf_argmax_param_3,\n"
    "  .param .u32 alien_xf_argmax_param_4,\n"
    "  .param .u64 alien_xf_argmax_param_5,\n"
    "  .param .u32 alien_xf_argmax_param_6,\n"
    "  .param .u32 alien_xf_argmax_param_7,\n"
    "  .param .u32 alien_xf_argmax_param_8\n"
    ")\n"
    "{\n"
    "  .reg .pred   %p<163>;\n"
    "  .reg .f32   %f<58>;\n"
    "  .reg .b32   %r<158>;\n"
    "  .reg .b64   %rd<26>;\n"
    "  .shared .align 4 .b8 _ZZ15alien_xf_argmaxE3shv[128];\n"
    "  .shared .align 4 .b8 _ZZ15alien_xf_argmaxE3shi[128];\n"
    "  ld.param.u64   %rd7, [alien_xf_argmax_param_0];\n"
    "  ld.param.u64   %rd8, [alien_xf_argmax_param_1];\n"
    "  ld.param.u32   %r49, [alien_xf_argmax_param_2];\n"
    "  ld.param.u32   %r41, [alien_xf_argmax_param_3];\n"
    "  ld.param.u32   %r42, [alien_xf_argmax_param_4];\n"
    "  ld.param.u64   %rd6, [alien_xf_argmax_param_5];\n"
    "  ld.param.u32   %r43, [alien_xf_argmax_param_6];\n"
    "  ld.param.u32   %r44, [alien_xf_argmax_param_7];\n"
    "  ld.param.u32   %r45, [alien_xf_argmax_param_8];\n"
    "  cvta.to.global.u64   %rd1, %rd7;\n"
    "  cvta.to.global.u64   %rd2, %rd8;\n"
    "  mov.u32 %r46, %ctaid.x;\n"
    "  setp.ge.s32   %p49, %r46, %r49;\n"
    "  @%p49 bra   $L__BB20_68;\n"
    "  cvt.s64.s32   %rd3, %r46;\n"
    "  mul.wide.s32   %rd4, %r46, %r41;\n"
    "  mov.u32   %r50, 2139095040;\n"
    "  mov.b32 %f31, %r50;\n"
    "  neg.f32   %f56, %f31;\n"
    "  mov.u32 %r151, %tid.x;\n"
    "  setp.ge.s32   %p50, %r151, %r41;\n"
    "  mov.u32   %r155, 2147483647;\n"
    "  @%p50 bra   $L__BB20_15;\n"
    "  and.b32    %r55, %r45, 1;\n"
    "  setp.eq.b32   %p51, %r55, 1;\n"
    "  mov.pred   %p52, 0;\n"
    "  xor.pred    %p53, %p51, %p52;\n"
    "  mov.u32   %r155, 2147483647;\n"
    "  not.pred   %p54, %p53;\n"
    "  @%p54 bra   $L__BB20_9;\n"
    "  bra.uni   $L__BB20_3;\n"
    "$L__BB20_9:\n"
    "  mov.u32 %r63, %ntid.x;\n"
    "$L__BB20_10:\n"
    "  .pragma \"nounroll\";\n"
    "  cvt.s64.s32   %rd13, %r151;\n"
    "  add.s64   %rd14, %rd4, %rd13;\n"
    "  shl.b64   %rd15, %rd14, 2;\n"
    "  add.s64   %rd16, %rd1, %rd15;\n"
    "  ld.global.f32   %f6, [%rd16];\n"
    "  setp.nan.f32   %p152, %f6, %f6;\n"
    "  setp.nan.f32   %p63, %f56, %f56;\n"
    "  xor.pred    %p64, %p63, %p152;\n"
    "  @%p64 bra   $L__BB20_14;\n"
    "  setp.nan.f32   %p65, %f6, %f6;\n"
    "  @%p65 bra   $L__BB20_13;\n"
    "  setp.gt.f32   %p66, %f6, %f56;\n"
    "  setp.lt.s32   %p67, %r151, %r155;\n"
    "  setp.eq.f32   %p68, %f6, %f56;\n"
    "  and.pred    %p69, %p67, %p68;\n"
    "  or.pred    %p152, %p66, %p69;\n"
    "  bra.uni   $L__BB20_14;\n"
    "$L__BB20_13:\n"
    "  setp.lt.s32   %p152, %r151, %r155;\n"
    "$L__BB20_14:\n"
    "  selp.f32   %f56, %f6, %f56, %p152;\n"
    "  selp.b32   %r155, %r151, %r155, %p152;\n"
    "  add.s32   %r151, %r63, %r151;\n"
    "  setp.lt.s32   %p70, %r151, %r41;\n"
    "  @%p70 bra   $L__BB20_10;\n"
    "  bra.uni   $L__BB20_15;\n"
    "$L__BB20_3:\n"
    "  mov.u32 %r59, %ntid.x;\n"
    "$L__BB20_4:\n"
    "  .pragma \"nounroll\";\n"
    "  cvt.s64.s32   %rd9, %r151;\n"
    "  add.s64   %rd10, %rd4, %rd9;\n"
    "  shl.b64   %rd11, %rd10, 1;\n"
    "  add.s64   %rd12, %rd1, %rd11;\n"
    "  ld.global.u16   %r58, [%rd12];\n"
    "  shl.b32   %r57, %r58, 16;\n"
    "  mov.b32 %f32, %r57;\n"
    "  setp.nan.f32   %p151, %f32, %f32;\n"
    "  setp.nan.f32   %p55, %f56, %f56;\n"
    "  xor.pred    %p56, %p55, %p151;\n"
    "  @%p56 bra   $L__BB20_8;\n"
    "  setp.nan.f32   %p57, %f32, %f32;\n"
    "  @%p57 bra   $L__BB20_7;\n"
    "  setp.gt.f32   %p58, %f32, %f56;\n"
    "  setp.lt.s32   %p59, %r151, %r155;\n"
    "  setp.eq.f32   %p60, %f32, %f56;\n"
    "  and.pred    %p61, %p59, %p60;\n"
    "  or.pred    %p151, %p58, %p61;\n"
    "  bra.uni   $L__BB20_8;\n"
    "$L__BB20_7:\n"
    "  setp.lt.s32   %p151, %r151, %r155;\n"
    "$L__BB20_8:\n"
    "  selp.f32   %f56, %f32, %f56, %p151;\n"
    "  selp.b32   %r155, %r151, %r155, %p151;\n"
    "  add.s32   %r151, %r59, %r151;\n"
    "  setp.lt.s32   %p62, %r151, %r41;\n"
    "  @%p62 bra   $L__BB20_4;\n"
    "$L__BB20_15:\n"
    "  mov.u32   %r70, 16;\n"
    "  mov.u32   %r71, -1;\n"
    "  shfl.sync.bfly.b32 %f33, %f56, %r70, 31, %r71;\n"
    "  shfl.sync.bfly.b32 %r68, %r155, %r70, 31, %r71;\n"
    "  setp.nan.f32   %p153, %f33, %f33;\n"
    "  setp.nan.f32   %p71, %f56, %f56;\n"
    "  xor.pred    %p72, %p71, %p153;\n"
    "  @%p72 bra   $L__BB20_19;\n"
    "  setp.nan.f32   %p73, %f33, %f33;\n"
    "  @%p73 bra   $L__BB20_18;\n"
    "  setp.gt.f32   %p74, %f33, %f56;\n"
    "  setp.lt.s32   %p75, %r68, %r155;\n"
    "  setp.eq.f32   %p76, %f33, %f56;\n"
    "  and.pred    %p77, %p76, %p75;\n"
    "  or.pred    %p153, %p74, %p77;\n"
    "  bra.uni   $L__BB20_19;\n"
    "$L__BB20_18:\n"
    "  setp.lt.s32   %p153, %r68, %r155;\n"
    "$L__BB20_19:\n"
    "  selp.f32   %f36, %f33, %f56, %p153;\n"
    "  mov.u32   %r76, 8;\n"
    "  shfl.sync.bfly.b32 %f35, %f36, %r76, 31, %r71;\n"
    "  selp.b32   %r75, %r68, %r155, %p153;\n"
    "  shfl.sync.bfly.b32 %r74, %r75, %r76, 31, %r71;\n"
    "  setp.nan.f32   %p154, %f35, %f35;\n"
    "  setp.nan.f32   %p78, %f36, %f36;\n"
    "  xor.pred    %p79, %p78, %p154;\n"
    "  @%p79 bra   $L__BB20_23;\n"
    "  setp.nan.f32   %p80, %f35, %f35;\n"
    "  @%p80 bra   $L__BB20_22;\n"
    "  setp.gt.f32   %p81, %f35, %f36;\n"
    "  setp.lt.s32   %p82, %r74, %r75;\n"
    "  setp.eq.f32   %p83, %f35, %f36;\n"
    "  and.pred    %p84, %p83, %p82;\n"
    "  or.pred    %p154, %p81, %p84;\n"
    "  bra.uni   $L__BB20_23;\n"
    "$L__BB20_22:\n"
    "  setp.lt.s32   %p154, %r74, %r75;\n"
    "$L__BB20_23:\n"
    "  selp.f32   %f38, %f35, %f36, %p154;\n"
    "  mov.u32   %r82, 4;\n"
    "  mov.u32   %r83, -1;\n"
    "  shfl.sync.bfly.b32 %f37, %f38, %r82, 31, %r83;\n"
    "  selp.b32   %r81, %r74, %r75, %p154;\n"
    "  shfl.sync.bfly.b32 %r80, %r81, %r82, 31, %r83;\n"
    "  setp.nan.f32   %p155, %f37, %f37;\n"
    "  setp.nan.f32   %p85, %f38, %f38;\n"
    "  xor.pred    %p86, %p85, %p155;\n"
    "  @%p86 bra   $L__BB20_27;\n"
    "  setp.nan.f32   %p87, %f37, %f37;\n"
    "  @%p87 bra   $L__BB20_26;\n"
    "  setp.gt.f32   %p88, %f37, %f38;\n"
    "  setp.lt.s32   %p89, %r80, %r81;\n"
    "  setp.eq.f32   %p90, %f37, %f38;\n"
    "  and.pred    %p91, %p90, %p89;\n"
    "  or.pred    %p155, %p88, %p91;\n"
    "  bra.uni   $L__BB20_27;\n"
    "$L__BB20_26:\n"
    "  setp.lt.s32   %p155, %r80, %r81;\n"
    "$L__BB20_27:\n"
    "  selp.f32   %f40, %f37, %f38, %p155;\n"
    "  mov.u32   %r88, 2;\n"
    "  shfl.sync.bfly.b32 %f39, %f40, %r88, 31, %r83;\n"
    "  selp.b32   %r87, %r80, %r81, %p155;\n"
    "  shfl.sync.bfly.b32 %r86, %r87, %r88, 31, %r83;\n"
    "  setp.nan.f32   %p156, %f39, %f39;\n"
    "  setp.nan.f32   %p92, %f40, %f40;\n"
    "  xor.pred    %p93, %p92, %p156;\n"
    "  @%p93 bra   $L__BB20_31;\n"
    "  setp.nan.f32   %p94, %f39, %f39;\n"
    "  @%p94 bra   $L__BB20_30;\n"
    "  setp.gt.f32   %p95, %f39, %f40;\n"
    "  setp.lt.s32   %p96, %r86, %r87;\n"
    "  setp.eq.f32   %p97, %f39, %f40;\n"
    "  and.pred    %p98, %p97, %p96;\n"
    "  or.pred    %p156, %p95, %p98;\n"
    "  bra.uni   $L__BB20_31;\n"
    "$L__BB20_30:\n"
    "  setp.lt.s32   %p156, %r86, %r87;\n"
    "$L__BB20_31:\n"
    "  selp.f32   %f42, %f39, %f40, %p156;\n"
    "  mov.u32   %r94, 1;\n"
    "  mov.u32   %r95, -1;\n"
    "  shfl.sync.bfly.b32 %f41, %f42, %r94, 31, %r95;\n"
    "  selp.b32   %r93, %r86, %r87, %p156;\n"
    "  shfl.sync.bfly.b32 %r92, %r93, %r94, 31, %r95;\n"
    "  setp.nan.f32   %p157, %f41, %f41;\n"
    "  setp.nan.f32   %p99, %f42, %f42;\n"
    "  xor.pred    %p100, %p99, %p157;\n"
    "  @%p100 bra   $L__BB20_35;\n"
    "  setp.nan.f32   %p101, %f41, %f41;\n"
    "  @%p101 bra   $L__BB20_34;\n"
    "  setp.gt.f32   %p102, %f41, %f42;\n"
    "  setp.lt.s32   %p103, %r92, %r93;\n"
    "  setp.eq.f32   %p104, %f41, %f42;\n"
    "  and.pred    %p105, %p104, %p103;\n"
    "  or.pred    %p157, %p102, %p105;\n"
    "  bra.uni   $L__BB20_35;\n"
    "$L__BB20_34:\n"
    "  setp.lt.s32   %p157, %r92, %r93;\n"
    "$L__BB20_35:\n"
    "  selp.f32   %f18, %f41, %f42, %p157;\n"
    "  selp.b32   %r21, %r92, %r93, %p157;\n"
    "  mov.u32 %r96, %tid.x;\n"
    "  and.b32    %r22, %r96, 31;\n"
    "  mov.u32 %r99, %tid.x;\n"
    "  shr.u32   %r23, %r99, 5;\n"
    "  mov.u32 %r102, %ntid.x;\n"
    "  setp.ne.s32   %p106, %r22, 0;\n"
    "  @%p106 bra   $L__BB20_37;\n"
    "  shl.b32   %r105, %r23, 2;\n"
    "  mov.u32   %r106, _ZZ15alien_xf_argmaxE3shv;\n"
    "  add.s32   %r107, %r106, %r105;\n"
    "  st.shared.f32   [%r107], %f18;\n"
    "  mov.u32   %r108, _ZZ15alien_xf_argmaxE3shi;\n"
    "  add.s32   %r109, %r108, %r105;\n"
    "  st.shared.u32   [%r109], %r21;\n"
    "$L__BB20_37:\n"
    "  bar.sync 0;\n"
    "  setp.ne.s32   %p107, %r23, 0;\n"
    "  @%p107 bra   $L__BB20_68;\n"
    "  add.s32   %r110, %r102, 31;\n"
    "  shr.u32   %r111, %r110, 5;\n"
    "  setp.lt.u32   %p108, %r22, %r111;\n"
    "  @%p108 bra   $L__BB20_40;\n"
    "  bra.uni   $L__BB20_39;\n"
    "$L__BB20_40:\n"
    "  shl.b32   %r114, %r22, 2;\n"
    "  mov.u32   %r115, _ZZ15alien_xf_argmaxE3shv;\n"
    "  add.s32   %r116, %r115, %r114;\n"
    "  ld.shared.f32   %f57, [%r116];\n"
    "  mov.u32   %r117, _ZZ15alien_xf_argmaxE3shi;\n"
    "  add.s32   %r118, %r117, %r114;\n"
    "  ld.shared.u32   %r156, [%r118];\n"
    "  bra.uni   $L__BB20_41;\n"
    "$L__BB20_39:\n"
    "  mov.u32   %r112, 2139095040;\n"
    "  mov.b32 %f43, %r112;\n"
    "  neg.f32   %f57, %f43;\n"
    "  mov.u32   %r156, 2147483647;\n"
    "$L__BB20_41:\n"
    "  mov.u32   %r123, 16;\n"
    "  mov.u32   %r124, -1;\n"
    "  shfl.sync.bfly.b32 %f44, %f57, %r123, 31, %r124;\n"
    "  shfl.sync.bfly.b32 %r121, %r156, %r123, 31, %r124;\n"
    "  setp.nan.f32   %p158, %f44, %f44;\n"
    "  setp.nan.f32   %p109, %f57, %f57;\n"
    "  xor.pred    %p110, %p109, %p158;\n"
    "  @%p110 bra   $L__BB20_45;\n"
    "  setp.nan.f32   %p111, %f44, %f44;\n"
    "  @%p111 bra   $L__BB20_44;\n"
    "  setp.gt.f32   %p112, %f44, %f57;\n"
    "  setp.lt.s32   %p113, %r121, %r156;\n"
    "  setp.eq.f32   %p114, %f44, %f57;\n"
    "  and.pred    %p115, %p114, %p113;\n"
    "  or.pred    %p158, %p112, %p115;\n"
    "  bra.uni   $L__BB20_45;\n"
    "$L__BB20_44:\n"
    "  setp.lt.s32   %p158, %r121, %r156;\n"
    "$L__BB20_45:\n"
    "  selp.f32   %f47, %f44, %f57, %p158;\n"
    "  mov.u32   %r129, 8;\n"
    "  shfl.sync.bfly.b32 %f46, %f47, %r129, 31, %r124;\n"
    "  selp.b32   %r128, %r121, %r156, %p158;\n"
    "  shfl.sync.bfly.b32 %r127, %r128, %r129, 31, %r124;\n"
    "  setp.nan.f32   %p159, %f46, %f46;\n"
    "  setp.nan.f32   %p116, %f47, %f47;\n"
    "  xor.pred    %p117, %p116, %p159;\n"
    "  @%p117 bra   $L__BB20_49;\n"
    "  setp.nan.f32   %p118, %f46, %f46;\n"
    "  @%p118 bra   $L__BB20_48;\n"
    "  setp.gt.f32   %p119, %f46, %f47;\n"
    "  setp.lt.s32   %p120, %r127, %r128;\n"
    "  setp.eq.f32   %p121, %f46, %f47;\n"
    "  and.pred    %p122, %p121, %p120;\n"
    "  or.pred    %p159, %p119, %p122;\n"
    "  bra.uni   $L__BB20_49;\n"
    "$L__BB20_48:\n"
    "  setp.lt.s32   %p159, %r127, %r128;\n"
    "$L__BB20_49:\n"
    "  selp.f32   %f49, %f46, %f47, %p159;\n"
    "  mov.u32   %r135, 4;\n"
    "  mov.u32   %r136, -1;\n"
    "  shfl.sync.bfly.b32 %f48, %f49, %r135, 31, %r136;\n"
    "  selp.b32   %r134, %r127, %r128, %p159;\n"
    "  shfl.sync.bfly.b32 %r133, %r134, %r135, 31, %r136;\n"
    "  setp.nan.f32   %p160, %f48, %f48;\n"
    "  setp.nan.f32   %p123, %f49, %f49;\n"
    "  xor.pred    %p124, %p123, %p160;\n"
    "  @%p124 bra   $L__BB20_53;\n"
    "  setp.nan.f32   %p125, %f48, %f48;\n"
    "  @%p125 bra   $L__BB20_52;\n"
    "  setp.gt.f32   %p126, %f48, %f49;\n"
    "  setp.lt.s32   %p127, %r133, %r134;\n"
    "  setp.eq.f32   %p128, %f48, %f49;\n"
    "  and.pred    %p129, %p128, %p127;\n"
    "  or.pred    %p160, %p126, %p129;\n"
    "  bra.uni   $L__BB20_53;\n"
    "$L__BB20_52:\n"
    "  setp.lt.s32   %p160, %r133, %r134;\n"
    "$L__BB20_53:\n"
    "  selp.f32   %f51, %f48, %f49, %p160;\n"
    "  mov.u32   %r141, 2;\n"
    "  shfl.sync.bfly.b32 %f50, %f51, %r141, 31, %r136;\n"
    "  selp.b32   %r140, %r133, %r134, %p160;\n"
    "  shfl.sync.bfly.b32 %r139, %r140, %r141, 31, %r136;\n"
    "  setp.nan.f32   %p161, %f50, %f50;\n"
    "  setp.nan.f32   %p130, %f51, %f51;\n"
    "  xor.pred    %p131, %p130, %p161;\n"
    "  @%p131 bra   $L__BB20_57;\n"
    "  setp.nan.f32   %p132, %f50, %f50;\n"
    "  @%p132 bra   $L__BB20_56;\n"
    "  setp.gt.f32   %p133, %f50, %f51;\n"
    "  setp.lt.s32   %p134, %r139, %r140;\n"
    "  setp.eq.f32   %p135, %f50, %f51;\n"
    "  and.pred    %p136, %p135, %p134;\n"
    "  or.pred    %p161, %p133, %p136;\n"
    "  bra.uni   $L__BB20_57;\n"
    "$L__BB20_56:\n"
    "  setp.lt.s32   %p161, %r139, %r140;\n"
    "$L__BB20_57:\n"
    "  selp.f32   %f53, %f50, %f51, %p161;\n"
    "  mov.u32   %r147, 1;\n"
    "  mov.u32   %r148, -1;\n"
    "  shfl.sync.bfly.b32 %f52, %f53, %r147, 31, %r148;\n"
    "  selp.b32   %r146, %r139, %r140, %p161;\n"
    "  shfl.sync.bfly.b32 %r145, %r146, %r147, 31, %r148;\n"
    "  setp.nan.f32   %p162, %f52, %f52;\n"
    "  setp.nan.f32   %p137, %f53, %f53;\n"
    "  xor.pred    %p138, %p137, %p162;\n"
    "  @%p138 bra   $L__BB20_61;\n"
    "  setp.nan.f32   %p139, %f52, %f52;\n"
    "  @%p139 bra   $L__BB20_60;\n"
    "  setp.gt.f32   %p140, %f52, %f53;\n"
    "  setp.lt.s32   %p141, %r145, %r146;\n"
    "  setp.eq.f32   %p142, %f52, %f53;\n"
    "  and.pred    %p143, %p142, %p141;\n"
    "  or.pred    %p162, %p140, %p143;\n"
    "  bra.uni   $L__BB20_61;\n"
    "$L__BB20_60:\n"
    "  setp.lt.s32   %p162, %r145, %r146;\n"
    "$L__BB20_61:\n"
    "  selp.b32   %r36, %r145, %r146, %p162;\n"
    "  @%p106 bra   $L__BB20_68;\n"
    "  setp.eq.s64   %p145, %rd6, 0;\n"
    "  mov.u32   %r157, 0;\n"
    "  @%p145 bra   $L__BB20_64;\n"
    "  cvta.to.global.u64   %rd17, %rd6;\n"
    "  ld.global.u32   %r157, [%rd17];\n"
    "$L__BB20_64:\n"
    "  setp.eq.s32   %p146, %r36, 2147483647;\n"
    "  selp.b32   %r39, 0, %r36, %p146;\n"
    "  add.s32   %r40, %r157, %r43;\n"
    "  setp.lt.s32   %p147, %r40, 0;\n"
    "  setp.ge.s32   %p148, %r40, %r44;\n"
    "  or.pred    %p149, %p147, %p148;\n"
    "  @%p149 bra   $L__BB20_68;\n"
    "  cvt.s64.s32   %rd18, %r42;\n"
    "  mul.lo.s64   %rd19, %rd3, %rd18;\n"
    "  cvt.s64.s32   %rd20, %r40;\n"
    "  add.s64   %rd5, %rd19, %rd20;\n"
    "  and.b32    %r150, %r45, 2;\n"
    "  setp.eq.s32   %p150, %r150, 0;\n"
    "  @%p150 bra   $L__BB20_67;\n"
    "  bra.uni   $L__BB20_66;\n"
    "$L__BB20_67:\n"
    "  shl.b64   %rd24, %rd5, 2;\n"
    "  add.s64   %rd25, %rd2, %rd24;\n"
    "  st.global.u32   [%rd25], %r39;\n"
    "  bra.uni   $L__BB20_68;\n"
    "$L__BB20_66:\n"
    "  cvt.s64.s32   %rd21, %r39;\n"
    "  shl.b64   %rd22, %rd5, 3;\n"
    "  add.s64   %rd23, %rd2, %rd22;\n"
    "  st.global.u64   [%rd23], %rd21;\n"
    "$L__BB20_68:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry alien_xf_attn_fwd(\n"
    "  .param .u64 alien_xf_attn_fwd_param_0,\n"
    "  .param .u64 alien_xf_attn_fwd_param_1,\n"
    "  .param .u64 alien_xf_attn_fwd_param_2,\n"
    "  .param .u64 alien_xf_attn_fwd_param_3,\n"
    "  .param .u64 alien_xf_attn_fwd_param_4,\n"
    "  .param .u32 alien_xf_attn_fwd_param_5,\n"
    "  .param .u32 alien_xf_attn_fwd_param_6,\n"
    "  .param .f32 alien_xf_attn_fwd_param_7,\n"
    "  .param .u32 alien_xf_attn_fwd_param_8,\n"
    "  .param .u32 alien_xf_attn_fwd_param_9\n"
    ")\n"
    "{\n"
    "  .reg .pred   %p<187>;\n"
    "  .reg .f32   %f<1460>;\n"
    "  .reg .b32   %r<570>;\n"
    "  .reg .b64   %rd<364>;\n"
    "  .shared .align 16 .b8 _ZZ17alien_xf_attn_fwdE2ks[9216];\n"
    "  .shared .align 16 .b8 _ZZ17alien_xf_attn_fwdE2vs[9216];\n"
    "  .shared .align 16 .b8 _ZZ17alien_xf_attn_fwdE2rs[4608];\n"
    "  ld.param.u64   %rd12, [alien_xf_attn_fwd_param_0];\n"
    "  ld.param.u64   %rd13, [alien_xf_attn_fwd_param_1];\n"
    "  ld.param.u64   %rd14, [alien_xf_attn_fwd_param_2];\n"
    "  ld.param.u32   %r77, [alien_xf_attn_fwd_param_6];\n"
    "  ld.param.u32   %r78, [alien_xf_attn_fwd_param_8];\n"
    "  ld.param.u32   %r79, [alien_xf_attn_fwd_param_9];\n"
    "  cvta.to.global.u64   %rd1, %rd12;\n"
    "  cvta.to.global.u64   %rd2, %rd13;\n"
    "  cvta.to.global.u64   %rd3, %rd14;\n"
    "  mov.u32   %r1, %ctaid.y;\n"
    "  mov.u32   %r80, %ctaid.x;\n"
    "  shl.b32   %r2, %r80, 5;\n"
    "  mov.u32   %r3, %tid.x;\n"
    "  shr.u32   %r4, %r3, 3;\n"
    "  and.b32    %r5, %r3, 7;\n"
    "  mul.wide.s32   %rd15, %r77, %r1;\n"
    "  shl.b64   %rd4, %rd15, 5;\n"
    "  and.b32    %r81, %r79, 1;\n"
    "  setp.eq.b32   %p4, %r81, 1;\n"
    "  mov.pred   %p5, 0;\n"
    "  xor.pred    %p6, %p4, %p5;\n"
    "  not.pred   %p7, %p6;\n"
    "  shr.s32   %r82, %r3, 31;\n"
    "  shr.u32   %r83, %r82, 27;\n"
    "  add.s32   %r84, %r3, %r83;\n"
    "  shr.s32   %r6, %r84, 5;\n"
    "  add.s32   %r7, %r6, %r2;\n"
    "  @%p7 bra   $L__BB21_9;\n"
    "  bra.uni   $L__BB21_1;\n"
    "$L__BB21_9:\n"
    "  setp.ge.s32   %p12, %r7, %r77;\n"
    "  mov.f32   %f1235, 0f00000000;\n"
    "  mov.f32   %f1234, %f1235;\n"
    "  @%p12 bra   $L__BB21_11;\n"
    "  mul.wide.s32   %rd40, %r7, 32;\n"
    "  and.b32    %r128, %r84, -32;\n"
    "  sub.s32   %r129, %r3, %r128;\n"
    "  cvt.s64.s32   %rd41, %r129;\n"
    "  add.s64   %rd42, %rd4, %rd41;\n"
    "  add.s64   %rd43, %rd42, %rd40;\n"
    "  shl.b64   %rd44, %rd43, 2;\n"
    "  add.s64   %rd45, %rd1, %rd44;\n"
    "  ld.global.f32   %f1234, [%rd45];\n"
    "$L__BB21_11:\n"
    "  add.s32   %r14, %r3, 256;\n"
    "  shr.s32   %r130, %r14, 31;\n"
    "  shr.u32   %r131, %r130, 27;\n"
    "  add.s32   %r132, %r14, %r131;\n"
    "  shr.s32   %r133, %r132, 5;\n"
    "  add.s32   %r15, %r133, %r2;\n"
    "  setp.ge.s32   %p13, %r15, %r77;\n"
    "  @%p13 bra   $L__BB21_13;\n"
    "  mul.wide.s32   %rd46, %r15, 32;\n"
    "  and.b32    %r137, %r132, -32;\n"
    "  sub.s32   %r138, %r14, %r137;\n"
    "  cvt.s64.s32   %rd47, %r138;\n"
    "  add.s64   %rd48, %rd4, %rd47;\n"
    "  add.s64   %rd49, %rd48, %rd46;\n"
    "  shl.b64   %rd50, %rd49, 2;\n"
    "  add.s64   %rd51, %rd1, %rd50;\n"
    "  ld.global.f32   %f1235, [%rd51];\n"
    "$L__BB21_13:\n"
    "  add.s32   %r16, %r3, 512;\n"
    "  shr.s32   %r139, %r16, 31;\n"
    "  shr.u32   %r140, %r139, 27;\n"
    "  add.s32   %r141, %r16, %r140;\n"
    "  shr.s32   %r142, %r141, 5;\n"
    "  add.s32   %r17, %r142, %r2;\n"
    "  setp.ge.s32   %p14, %r17, %r77;\n"
    "  mov.f32   %f1237, 0f00000000;\n"
    "  mov.f32   %f1236, %f1237;\n"
    "  @%p14 bra   $L__BB21_15;\n"
    "  mul.wide.s32   %rd52, %r17, 32;\n"
    "  and.b32    %r146, %r141, -32;\n"
    "  sub.s32   %r147, %r16, %r146;\n"
    "  cvt.s64.s32   %rd53, %r147;\n"
    "  add.s64   %rd54, %rd4, %rd53;\n"
    "  add.s64   %rd55, %rd54, %rd52;\n"
    "  shl.b64   %rd56, %rd55, 2;\n"
    "  add.s64   %rd57, %rd1, %rd56;\n"
    "  ld.global.f32   %f1236, [%rd57];\n"
    "$L__BB21_15:\n"
    "  add.s32   %r18, %r3, 768;\n"
    "  shr.s32   %r148, %r18, 31;\n"
    "  shr.u32   %r149, %r148, 27;\n"
    "  add.s32   %r150, %r18, %r149;\n"
    "  shr.s32   %r151, %r150, 5;\n"
    "  add.s32   %r19, %r151, %r2;\n"
    "  setp.ge.s32   %p15, %r19, %r77;\n"
    "  @%p15 bra   $L__BB21_17;\n"
    "  mul.wide.s32   %rd58, %r19, 32;\n"
    "  and.b32    %r155, %r150, -32;\n"
    "  sub.s32   %r156, %r18, %r155;\n"
    "  cvt.s64.s32   %rd59, %r156;\n"
    "  add.s64   %rd60, %rd4, %rd59;\n"
    "  add.s64   %rd61, %rd60, %rd58;\n"
    "  shl.b64   %rd62, %rd61, 2;\n"
    "  add.s64   %rd63, %rd1, %rd62;\n"
    "  ld.global.f32   %f1237, [%rd63];\n"
    "  bra.uni   $L__BB21_17;\n"
    "$L__BB21_1:\n"
    "  setp.ge.s32   %p8, %r7, %r77;\n"
    "  mov.f32   %f1235, 0f00000000;\n"
    "  mov.f32   %f1234, %f1235;\n"
    "  @%p8 bra   $L__BB21_3;\n"
    "  mul.wide.s32   %rd16, %r7, 32;\n"
    "  and.b32    %r88, %r84, -32;\n"
    "  sub.s32   %r89, %r3, %r88;\n"
    "  cvt.s64.s32   %rd17, %r89;\n"
    "  add.s64   %rd18, %rd4, %rd17;\n"
    "  add.s64   %rd19, %rd18, %rd16;\n"
    "  shl.b64   %rd20, %rd19, 1;\n"
    "  add.s64   %rd21, %rd1, %rd20;\n"
    "  ld.global.u16   %r90, [%rd21];\n"
    "  shl.b32   %r91, %r90, 16;\n"
    "  mov.b32   %f1234, %r91;\n"
    "$L__BB21_3:\n"
    "  add.s32   %r8, %r3, 256;\n"
    "  shr.s32   %r92, %r8, 31;\n"
    "  shr.u32   %r93, %r92, 27;\n"
    "  add.s32   %r94, %r8, %r93;\n"
    "  shr.s32   %r95, %r94, 5;\n"
    "  add.s32   %r9, %r95, %r2;\n"
    "  setp.ge.s32   %p9, %r9, %r77;\n"
    "  @%p9 bra   $L__BB21_5;\n"
    "  mul.wide.s32   %rd22, %r9, 32;\n"
    "  and.b32    %r99, %r94, -32;\n"
    "  sub.s32   %r100, %r8, %r99;\n"
    "  cvt.s64.s32   %rd23, %r100;\n"
    "  add.s64   %rd24, %rd4, %rd23;\n"
    "  add.s64   %rd25, %rd24, %rd22;\n"
    "  shl.b64   %rd26, %rd25, 1;\n"
    "  add.s64   %rd27, %rd1, %rd26;\n"
    "  ld.global.u16   %r101, [%rd27];\n"
    "  shl.b32   %r102, %r101, 16;\n"
    "  mov.b32   %f1235, %r102;\n"
    "$L__BB21_5:\n"
    "  add.s32   %r10, %r3, 512;\n"
    "  shr.s32   %r103, %r10, 31;\n"
    "  shr.u32   %r104, %r103, 27;\n"
    "  add.s32   %r105, %r10, %r104;\n"
    "  shr.s32   %r106, %r105, 5;\n"
    "  add.s32   %r11, %r106, %r2;\n"
    "  setp.ge.s32   %p10, %r11, %r77;\n"
    "  mov.f32   %f1237, 0f00000000;\n"
    "  mov.f32   %f1236, %f1237;\n"
    "  @%p10 bra   $L__BB21_7;\n"
    "  mul.wide.s32   %rd28, %r11, 32;\n"
    "  and.b32    %r110, %r105, -32;\n"
    "  sub.s32   %r111, %r10, %r110;\n"
    "  cvt.s64.s32   %rd29, %r111;\n"
    "  add.s64   %rd30, %rd4, %rd29;\n"
    "  add.s64   %rd31, %rd30, %rd28;\n"
    "  shl.b64   %rd32, %rd31, 1;\n"
    "  add.s64   %rd33, %rd1, %rd32;\n"
    "  ld.global.u16   %r112, [%rd33];\n"
    "  shl.b32   %r113, %r112, 16;\n"
    "  mov.b32   %f1236, %r113;\n"
    "$L__BB21_7:\n"
    "  add.s32   %r12, %r3, 768;\n"
    "  shr.s32   %r114, %r12, 31;\n"
    "  shr.u32   %r115, %r114, 27;\n"
    "  add.s32   %r116, %r12, %r115;\n"
    "  shr.s32   %r117, %r116, 5;\n"
    "  add.s32   %r13, %r117, %r2;\n"
    "  setp.ge.s32   %p11, %r13, %r77;\n"
    "  @%p11 bra   $L__BB21_17;\n"
    "  mul.wide.s32   %rd34, %r13, 32;\n"
    "  and.b32    %r121, %r116, -32;\n"
    "  sub.s32   %r122, %r12, %r121;\n"
    "  cvt.s64.s32   %rd35, %r122;\n"
    "  add.s64   %rd36, %rd4, %rd35;\n"
    "  add.s64   %rd37, %rd36, %rd34;\n"
    "  shl.b64   %rd38, %rd37, 1;\n"
    "  add.s64   %rd39, %rd1, %rd38;\n"
    "  ld.global.u16   %r123, [%rd39];\n"
    "  shl.b32   %r124, %r123, 16;\n"
    "  mov.b32   %f1237, %r124;\n"
    "$L__BB21_17:\n"
    "  add.s32   %r157, %r3, 256;\n"
    "  shr.s32   %r158, %r157, 31;\n"
    "  shr.u32   %r159, %r158, 27;\n"
    "  add.s32   %r160, %r157, %r159;\n"
    "  shr.s32   %r20, %r160, 5;\n"
    "  add.s32   %r161, %r3, 512;\n"
    "  shr.s32   %r162, %r161, 31;\n"
    "  shr.u32   %r163, %r162, 27;\n"
    "  add.s32   %r164, %r161, %r163;\n"
    "  shr.s32   %r21, %r164, 5;\n"
    "  add.s32   %r165, %r3, 768;\n"
    "  shr.s32   %r166, %r165, 31;\n"
    "  shr.u32   %r167, %r166, 27;\n"
    "  add.s32   %r168, %r165, %r167;\n"
    "  shr.s32   %r22, %r168, 5;\n"
    "  and.b32    %r172, %r84, -32;\n"
    "  sub.s32   %r23, %r3, %r172;\n"
    "  mad.lo.s32   %r24, %r6, 36, %r23;\n"
    "  mul.wide.s32   %rd64, %r24, 4;\n"
    "  mov.u64   %rd65, _ZZ17alien_xf_attn_fwdE2rs;\n"
    "  add.s64   %rd66, %rd65, %rd64;\n"
    "  st.shared.f32   [%rd66], %f1234;\n"
    "  and.b32    %r173, %r160, -32;\n"
    "  sub.s32   %r25, %r157, %r173;\n"
    "  mad.lo.s32   %r26, %r20, 36, %r25;\n"
    "  mul.wide.s32   %rd67, %r26, 4;\n"
    "  add.s64   %rd68, %rd65, %rd67;\n"
    "  st.shared.f32   [%rd68], %f1235;\n"
    "  and.b32    %r174, %r164, -32;\n"
    "  sub.s32   %r27, %r161, %r174;\n"
    "  mad.lo.s32   %r28, %r21, 36, %r27;\n"
    "  mul.wide.s32   %rd69, %r28, 4;\n"
    "  add.s64   %rd70, %rd65, %rd69;\n"
    "  st.shared.f32   [%rd70], %f1236;\n"
    "  and.b32    %r175, %r168, -32;\n"
    "  sub.s32   %r29, %r165, %r175;\n"
    "  mad.lo.s32   %r30, %r22, 36, %r29;\n"
    "  mul.wide.s32   %rd71, %r30, 4;\n"
    "  add.s64   %rd72, %rd65, %rd71;\n"
    "  st.shared.f32   [%rd72], %f1237;\n"
    "  bar.sync   0;\n"
    "  add.s32   %r176, %r2, 32;\n"
    "  setp.lt.s32   %p16, %r176, %r77;\n"
    "  setp.ne.s32   %p17, %r78, 0;\n"
    "  and.pred    %p18, %p16, %p17;\n"
    "  selp.b32   %r177, %r176, %r77, %p18;\n"
    "  setp.lt.s32   %p19, %r177, 1;\n"
    "  mov.f32   %f1350, 0f00000000;\n"
    "  mov.f32   %f1382, 0fFF800000;\n"
    "  mov.f32   %f1351, %f1350;\n"
    "  mov.f32   %f1352, %f1350;\n"
    "  mov.f32   %f1353, %f1350;\n"
    "  mov.f32   %f1354, %f1350;\n"
    "  mov.f32   %f1355, %f1350;\n"
    "  mov.f32   %f1356, %f1350;\n"
    "  mov.f32   %f1357, %f1350;\n"
    "  mov.f32   %f1358, %f1350;\n"
    "  mov.f32   %f1359, %f1350;\n"
    "  mov.f32   %f1360, %f1350;\n"
    "  mov.f32   %f1361, %f1350;\n"
    "  mov.f32   %f1362, %f1350;\n"
    "  mov.f32   %f1363, %f1350;\n"
    "  mov.f32   %f1364, %f1350;\n"
    "  mov.f32   %f1365, %f1350;\n"
    "  mov.f32   %f1366, %f1350;\n"
    "  mov.f32   %f1367, %f1350;\n"
    "  mov.f32   %f1368, %f1350;\n"
    "  mov.f32   %f1369, %f1350;\n"
    "  mov.f32   %f1370, %f1350;\n"
    "  mov.f32   %f1371, %f1350;\n"
    "  mov.f32   %f1372, %f1350;\n"
    "  mov.f32   %f1373, %f1350;\n"
    "  mov.f32   %f1374, %f1350;\n"
    "  mov.f32   %f1375, %f1350;\n"
    "  mov.f32   %f1376, %f1350;\n"
    "  mov.f32   %f1377, %f1350;\n"
    "  mov.f32   %f1378, %f1350;\n"
    "  mov.f32   %f1379, %f1350;\n"
    "  mov.f32   %f1380, %f1350;\n"
    "  mov.f32   %f1381, %f1350;\n"
    "  mov.f32   %f1383, %f1350;\n"
    "  @%p19 bra   $L__BB21_91;\n"
    "  mul.lo.s32   %r179, %r4, 36;\n"
    "  mul.wide.s32   %rd73, %r179, 4;\n"
    "  add.s64   %rd75, %rd65, %rd73;\n"
    "  ld.shared.v4.f32   {%f564, %f565, %f566, %f567}, [%rd75];\n"
    "  ld.shared.v4.f32   {%f568, %f569, %f570, %f571}, [%rd75+16];\n"
    "  ld.shared.v4.f32   {%f572, %f573, %f574, %f575}, [%rd75+32];\n"
    "  ld.shared.v4.f32   {%f576, %f577, %f578, %f579}, [%rd75+48];\n"
    "  ld.shared.v4.f32   {%f580, %f581, %f582, %f583}, [%rd75+64];\n"
    "  ld.shared.v4.f32   {%f584, %f585, %f586, %f587}, [%rd75+80];\n"
    "  ld.shared.v4.f32   {%f588, %f589, %f590, %f591}, [%rd75+96];\n"
    "  ld.shared.v4.f32   {%f592, %f593, %f594, %f595}, [%rd75+112];\n"
    "  add.s32   %r180, %r3, 1024;\n"
    "  shr.s32   %r181, %r180, 31;\n"
    "  shr.u32   %r182, %r181, 27;\n"
    "  add.s32   %r183, %r180, %r182;\n"
    "  shr.s32   %r31, %r183, 5;\n"
    "  add.s32   %r184, %r3, 1280;\n"
    "  shr.s32   %r185, %r184, 31;\n"
    "  shr.u32   %r186, %r185, 27;\n"
    "  add.s32   %r187, %r184, %r186;\n"
    "  shr.s32   %r32, %r187, 5;\n"
    "  add.s32   %r188, %r3, 1536;\n"
    "  shr.s32   %r189, %r188, 31;\n"
    "  shr.u32   %r190, %r189, 27;\n"
    "  add.s32   %r191, %r188, %r190;\n"
    "  shr.s32   %r33, %r191, 5;\n"
    "  add.s32   %r192, %r3, 1792;\n"
    "  shr.s32   %r193, %r192, 31;\n"
    "  shr.u32   %r194, %r193, 27;\n"
    "  add.s32   %r195, %r192, %r194;\n"
    "  shr.s32   %r34, %r195, 5;\n"
    "  and.b32    %r196, %r183, -32;\n"
    "  sub.s32   %r35, %r180, %r196;\n"
    "  and.b32    %r197, %r187, -32;\n"
    "  sub.s32   %r36, %r184, %r197;\n"
    "  and.b32    %r198, %r191, -32;\n"
    "  sub.s32   %r37, %r188, %r198;\n"
    "  and.b32    %r199, %r195, -32;\n"
    "  sub.s32   %r38, %r192, %r199;\n"
    "  cvt.s64.s32   %rd76, %r23;\n"
    "  add.s64   %rd5, %rd4, %rd76;\n"
    "  cvt.s64.s32   %rd77, %r25;\n"
    "  add.s64   %rd6, %rd4, %rd77;\n"
    "  cvt.s64.s32   %rd78, %r27;\n"
    "  add.s64   %rd7, %rd4, %rd78;\n"
    "  cvt.s64.s32   %rd79, %r29;\n"
    "  add.s64   %rd8, %rd4, %rd79;\n"
    "  mov.f32   %f1382, 0fFF800000;\n"
    "  mov.f32   %f1350, 0f00000000;\n"
    "  mov.u32   %r568, 0;\n"
    "$L__BB21_19:\n"
    "  and.b32    %r200, %r79, 2;\n"
    "  setp.eq.s32   %p20, %r200, 0;\n"
    "  bar.sync   0;\n"
    "  @%p20 bra   $L__BB21_36;\n"
    "  bra.uni   $L__BB21_20;\n"
    "$L__BB21_36:\n"
    "  add.s32   %r223, %r6, %r568;\n"
    "  setp.ge.s32   %p29, %r223, %r77;\n"
    "  mov.f32   %f1287, 0f00000000;\n"
    "  mov.f32   %f1286, %f1287;\n"
    "  @%p29 bra   $L__BB21_38;\n"
    "  mul.wide.s32   %rd128, %r223, 32;\n"
    "  add.s64   %rd129, %rd5, %rd128;\n"
    "  shl.b64   %rd130, %rd129, 2;\n"
    "  add.s64   %rd131, %rd2, %rd130;\n"
    "  ld.global.f32   %f1286, [%rd131];\n"
    "$L__BB21_38:\n"
    "  add.s32   %r47, %r20, %r568;\n"
    "  setp.ge.s32   %p30, %r47, %r77;\n"
    "  @%p30 bra   $L__BB21_40;\n"
    "  mul.wide.s32   %rd132, %r47, 32;\n"
    "  add.s64   %rd133, %rd6, %rd132;\n"
    "  shl.b64   %rd134, %rd133, 2;\n"
    "  add.s64   %rd135, %rd2, %rd134;\n"
    "  ld.global.f32   %f1287, [%rd135];\n"
    "$L__BB21_40:\n"
    "  add.s32   %r48, %r21, %r568;\n"
    "  setp.ge.s32   %p31, %r48, %r77;\n"
    "  mov.f32   %f1289, 0f00000000;\n"
    "  mov.f32   %f1288, %f1289;\n"
    "  @%p31 bra   $L__BB21_42;\n"
    "  mul.wide.s32   %rd136, %r48, 32;\n"
    "  add.s64   %rd137, %rd7, %rd136;\n"
    "  shl.b64   %rd138, %rd137, 2;\n"
    "  add.s64   %rd139, %rd2, %rd138;\n"
    "  ld.global.f32   %f1288, [%rd139];\n"
    "$L__BB21_42:\n"
    "  add.s32   %r49, %r22, %r568;\n"
    "  setp.ge.s32   %p32, %r49, %r77;\n"
    "  @%p32 bra   $L__BB21_44;\n"
    "  mul.wide.s32   %rd140, %r49, 32;\n"
    "  add.s64   %rd141, %rd8, %rd140;\n"
    "  shl.b64   %rd142, %rd141, 2;\n"
    "  add.s64   %rd143, %rd2, %rd142;\n"
    "  ld.global.f32   %f1289, [%rd143];\n"
    "$L__BB21_44:\n"
    "  add.s32   %r50, %r31, %r568;\n"
    "  setp.ge.s32   %p33, %r50, %r77;\n"
    "  mov.f32   %f1291, 0f00000000;\n"
    "  mov.f32   %f1290, %f1291;\n"
    "  @%p33 bra   $L__BB21_46;\n"
    "  mul.wide.s32   %rd144, %r50, 32;\n"
    "  cvt.s64.s32   %rd147, %r35;\n"
    "  add.s64   %rd148, %rd4, %rd147;\n"
    "  add.s64   %rd149, %rd148, %rd144;\n"
    "  shl.b64   %rd150, %rd149, 2;\n"
    "  add.s64   %rd151, %rd2, %rd150;\n"
    "  ld.global.f32   %f1290, [%rd151];\n"
    "$L__BB21_46:\n"
    "  add.s32   %r51, %r32, %r568;\n"
    "  setp.ge.s32   %p34, %r51, %r77;\n"
    "  @%p34 bra   $L__BB21_48;\n"
    "  mul.wide.s32   %rd152, %r51, 32;\n"
    "  cvt.s64.s32   %rd155, %r36;\n"
    "  add.s64   %rd156, %rd4, %rd155;\n"
    "  add.s64   %rd157, %rd156, %rd152;\n"
    "  shl.b64   %rd158, %rd157, 2;\n"
    "  add.s64   %rd159, %rd2, %rd158;\n"
    "  ld.global.f32   %f1291, [%rd159];\n"
    "$L__BB21_48:\n"
    "  add.s32   %r52, %r33, %r568;\n"
    "  setp.ge.s32   %p35, %r52, %r77;\n"
    "  mov.f32   %f1293, 0f00000000;\n"
    "  mov.f32   %f1292, %f1293;\n"
    "  @%p35 bra   $L__BB21_50;\n"
    "  mul.wide.s32   %rd160, %r52, 32;\n"
    "  cvt.s64.s32   %rd163, %r37;\n"
    "  add.s64   %rd164, %rd4, %rd163;\n"
    "  add.s64   %rd165, %rd164, %rd160;\n"
    "  shl.b64   %rd166, %rd165, 2;\n"
    "  add.s64   %rd167, %rd2, %rd166;\n"
    "  ld.global.f32   %f1292, [%rd167];\n"
    "$L__BB21_50:\n"
    "  add.s32   %r53, %r34, %r568;\n"
    "  setp.ge.s32   %p36, %r53, %r77;\n"
    "  @%p36 bra   $L__BB21_52;\n"
    "  mul.wide.s32   %rd168, %r53, 32;\n"
    "  cvt.s64.s32   %rd171, %r38;\n"
    "  add.s64   %rd172, %rd4, %rd171;\n"
    "  add.s64   %rd173, %rd172, %rd168;\n"
    "  shl.b64   %rd174, %rd173, 2;\n"
    "  add.s64   %rd175, %rd2, %rd174;\n"
    "  ld.global.f32   %f1293, [%rd175];\n"
    "  bra.uni   $L__BB21_52;\n"
    "$L__BB21_20:\n"
    "  add.s32   %r201, %r6, %r568;\n"
    "  setp.ge.s32   %p21, %r201, %r77;\n"
    "  mov.f32   %f1287, 0f00000000;\n"
    "  mov.f32   %f1286, %f1287;\n"
    "  @%p21 bra   $L__BB21_22;\n"
    "  mul.wide.s32   %rd80, %r201, 32;\n"
    "  add.s64   %rd81, %rd5, %rd80;\n"
    "  shl.b64   %rd82, %rd81, 1;\n"
    "  add.s64   %rd83, %rd2, %rd82;\n"
    "  ld.global.u16   %r203, [%rd83];\n"
    "  shl.b32   %r204, %r203, 16;\n"
    "  mov.b32   %f1286, %r204;\n"
    "$L__BB21_22:\n"
    "  add.s32   %r40, %r20, %r568;\n"
    "  setp.ge.s32   %p22, %r40, %r77;\n"
    "  @%p22 bra   $L__BB21_24;\n"
    "  mul.wide.s32   %rd84, %r40, 32;\n"
    "  add.s64   %rd85, %rd6, %rd84;\n"
    "  shl.b64   %rd86, %rd85, 1;\n"
    "  add.s64   %rd87, %rd2, %rd86;\n"
    "  ld.global.u16   %r205, [%rd87];\n"
    "  shl.b32   %r206, %r205, 16;\n"
    "  mov.b32   %f1287, %r206;\n"
    "$L__BB21_24:\n"
    "  add.s32   %r41, %r21, %r568;\n"
    "  setp.ge.s32   %p23, %r41, %r77;\n"
    "  mov.f32   %f1289, 0f00000000;\n"
    "  mov.f32   %f1288, %f1289;\n"
    "  @%p23 bra   $L__BB21_26;\n"
    "  mul.wide.s32   %rd88, %r41, 32;\n"
    "  add.s64   %rd89, %rd7, %rd88;\n"
    "  shl.b64   %rd90, %rd89, 1;\n"
    "  add.s64   %rd91, %rd2, %rd90;\n"
    "  ld.global.u16   %r207, [%rd91];\n"
    "  shl.b32   %r208, %r207, 16;\n"
    "  mov.b32   %f1288, %r208;\n"
    "$L__BB21_26:\n"
    "  add.s32   %r42, %r22, %r568;\n"
    "  setp.ge.s32   %p24, %r42, %r77;\n"
    "  @%p24 bra   $L__BB21_28;\n"
    "  mul.wide.s32   %rd92, %r42, 32;\n"
    "  add.s64   %rd93, %rd8, %rd92;\n"
    "  shl.b64   %rd94, %rd93, 1;\n"
    "  add.s64   %rd95, %rd2, %rd94;\n"
    "  ld.global.u16   %r209, [%rd95];\n"
    "  shl.b32   %r210, %r209, 16;\n"
    "  mov.b32   %f1289, %r210;\n"
    "$L__BB21_28:\n"
    "  add.s32   %r43, %r31, %r568;\n"
    "  setp.ge.s32   %p25, %r43, %r77;\n"
    "  mov.f32   %f1291, 0f00000000;\n"
    "  mov.f32   %f1290, %f1291;\n"
    "  @%p25 bra   $L__BB21_30;\n"
    "  mul.wide.s32   %rd96, %r43, 32;\n"
    "  cvt.s64.s32   %rd99, %r35;\n"
    "  add.s64   %rd100, %rd4, %rd99;\n"
    "  add.s64   %rd101, %rd100, %rd96;\n"
    "  shl.b64   %rd102, %rd101, 1;\n"
    "  add.s64   %rd103, %rd2, %rd102;\n"
    "  ld.global.u16   %r212, [%rd103];\n"
    "  shl.b32   %r213, %r212, 16;\n"
    "  mov.b32   %f1290, %r213;\n"
    "$L__BB21_30:\n"
    "  add.s32   %r44, %r32, %r568;\n"
    "  setp.ge.s32   %p26, %r44, %r77;\n"
    "  @%p26 bra   $L__BB21_32;\n"
    "  mul.wide.s32   %rd104, %r44, 32;\n"
    "  cvt.s64.s32   %rd107, %r36;\n"
    "  add.s64   %rd108, %rd4, %rd107;\n"
    "  add.s64   %rd109, %rd108, %rd104;\n"
    "  shl.b64   %rd110, %rd109, 1;\n"
    "  add.s64   %rd111, %rd2, %rd110;\n"
    "  ld.global.u16   %r215, [%rd111];\n"
    "  shl.b32   %r216, %r215, 16;\n"
    "  mov.b32   %f1291, %r216;\n"
    "$L__BB21_32:\n"
    "  add.s32   %r45, %r33, %r568;\n"
    "  setp.ge.s32   %p27, %r45, %r77;\n"
    "  mov.f32   %f1293, 0f00000000;\n"
    "  mov.f32   %f1292, %f1293;\n"
    "  @%p27 bra   $L__BB21_34;\n"
    "  mul.wide.s32   %rd112, %r45, 32;\n"
    "  cvt.s64.s32   %rd115, %r37;\n"
    "  add.s64   %rd116, %rd4, %rd115;\n"
    "  add.s64   %rd117, %rd116, %rd112;\n"
    "  shl.b64   %rd118, %rd117, 1;\n"
    "  add.s64   %rd119, %rd2, %rd118;\n"
    "  ld.global.u16   %r218, [%rd119];\n"
    "  shl.b32   %r219, %r218, 16;\n"
    "  mov.b32   %f1292, %r219;\n"
    "$L__BB21_34:\n"
    "  add.s32   %r46, %r34, %r568;\n"
    "  setp.ge.s32   %p28, %r46, %r77;\n"
    "  @%p28 bra   $L__BB21_52;\n"
    "  mul.wide.s32   %rd120, %r46, 32;\n"
    "  cvt.s64.s32   %rd123, %r38;\n"
    "  add.s64   %rd124, %rd4, %rd123;\n"
    "  add.s64   %rd125, %rd124, %rd120;\n"
    "  shl.b64   %rd126, %rd125, 1;\n"
    "  add.s64   %rd127, %rd2, %rd126;\n"
    "  ld.global.u16   %r221, [%rd127];\n"
    "  shl.b32   %r222, %r221, 16;\n"
    "  mov.b32   %f1293, %r222;\n"
    "$L__BB21_52:\n"
    "  and.b32    %r229, %r79, 4;\n"
    "  setp.eq.s32   %p37, %r229, 0;\n"
    "  mov.u64   %rd177, _ZZ17alien_xf_attn_fwdE2ks;\n"
    "  add.s64   %rd178, %rd177, %rd64;\n"
    "  st.shared.f32   [%rd178], %f1286;\n"
    "  add.s64   %rd180, %rd177, %rd67;\n"
    "  st.shared.f32   [%rd180], %f1287;\n"
    "  add.s64   %rd182, %rd177, %rd69;\n"
    "  st.shared.f32   [%rd182], %f1288;\n"
    "  add.s64   %rd184, %rd177, %rd71;\n"
    "  st.shared.f32   [%rd184], %f1289;\n"
    "  mad.lo.s32   %r230, %r31, 36, %r35;\n"
    "  mul.wide.s32   %rd185, %r230, 4;\n"
    "  add.s64   %rd186, %rd177, %rd185;\n"
    "  st.shared.f32   [%rd186], %f1290;\n"
    "  mad.lo.s32   %r231, %r32, 36, %r36;\n"
    "  mul.wide.s32   %rd187, %r231, 4;\n"
    "  add.s64   %rd188, %rd177, %rd187;\n"
    "  st.shared.f32   [%rd188], %f1291;\n"
    "  mad.lo.s32   %r232, %r33, 36, %r37;\n"
    "  mul.wide.s32   %rd189, %r232, 4;\n"
    "  add.s64   %rd190, %rd177, %rd189;\n"
    "  st.shared.f32   [%rd190], %f1292;\n"
    "  mad.lo.s32   %r233, %r34, 36, %r38;\n"
    "  mul.wide.s32   %rd191, %r233, 4;\n"
    "  add.s64   %rd192, %rd177, %rd191;\n"
    "  st.shared.f32   [%rd192], %f1293;\n"
    "  @%p37 bra   $L__BB21_69;\n"
    "  bra.uni   $L__BB21_53;\n"
    "$L__BB21_69:\n"
    "  add.s32   %r256, %r6, %r568;\n"
    "  setp.ge.s32   %p46, %r256, %r77;\n"
    "  mov.f32   %f1309, 0f00000000;\n"
    "  mov.f32   %f1308, %f1309;\n"
    "  @%p46 bra   $L__BB21_71;\n"
    "  mul.wide.s32   %rd241, %r256, 32;\n"
    "  add.s64   %rd242, %rd5, %rd241;\n"
    "  shl.b64   %rd243, %rd242, 2;\n"
    "  add.s64   %rd244, %rd3, %rd243;\n"
    "  ld.global.f32   %f1308, [%rd244];\n"
    "$L__BB21_71:\n"
    "  add.s32   %r61, %r20, %r568;\n"
    "  setp.ge.s32   %p47, %r61, %r77;\n"
    "  @%p47 bra   $L__BB21_73;\n"
    "  mul.wide.s32   %rd245, %r61, 32;\n"
    "  add.s64   %rd246, %rd6, %rd245;\n"
    "  shl.b64   %rd247, %rd246, 2;\n"
    "  add.s64   %rd248, %rd3, %rd247;\n"
    "  ld.global.f32   %f1309, [%rd248];\n"
    "$L__BB21_73:\n"
    "  add.s32   %r62, %r21, %r568;\n"
    "  setp.ge.s32   %p48, %r62, %r77;\n"
    "  mov.f32   %f1311, 0f00000000;\n"
    "  mov.f32   %f1310, %f1311;\n"
    "  @%p48 bra   $L__BB21_75;\n"
    "  mul.wide.s32   %rd249, %r62, 32;\n"
    "  add.s64   %rd250, %rd7, %rd249;\n"
    "  shl.b64   %rd251, %rd250, 2;\n"
    "  add.s64   %rd252, %rd3, %rd251;\n"
    "  ld.global.f32   %f1310, [%rd252];\n"
    "$L__BB21_75:\n"
    "  add.s32   %r63, %r22, %r568;\n"
    "  setp.ge.s32   %p49, %r63, %r77;\n"
    "  @%p49 bra   $L__BB21_77;\n"
    "  mul.wide.s32   %rd253, %r63, 32;\n"
    "  add.s64   %rd254, %rd8, %rd253;\n"
    "  shl.b64   %rd255, %rd254, 2;\n"
    "  add.s64   %rd256, %rd3, %rd255;\n"
    "  ld.global.f32   %f1311, [%rd256];\n"
    "$L__BB21_77:\n"
    "  add.s32   %r64, %r31, %r568;\n"
    "  setp.ge.s32   %p50, %r64, %r77;\n"
    "  mov.f32   %f1313, 0f00000000;\n"
    "  mov.f32   %f1312, %f1313;\n"
    "  @%p50 bra   $L__BB21_79;\n"
    "  mul.wide.s32   %rd257, %r64, 32;\n"
    "  cvt.s64.s32   %rd260, %r35;\n"
    "  add.s64   %rd261, %rd4, %rd260;\n"
    "  add.s64   %rd262, %rd261, %rd257;\n"
    "  shl.b64   %rd263, %rd262, 2;\n"
    "  add.s64   %rd264, %rd3, %rd263;\n"
    "  ld.global.f32   %f1312, [%rd264];\n"
    "$L__BB21_79:\n"
    "  add.s32   %r65, %r32, %r568;\n"
    "  setp.ge.s32   %p51, %r65, %r77;\n"
    "  @%p51 bra   $L__BB21_81;\n"
    "  mul.wide.s32   %rd265, %r65, 32;\n"
    "  cvt.s64.s32   %rd268, %r36;\n"
    "  add.s64   %rd269, %rd4, %rd268;\n"
    "  add.s64   %rd270, %rd269, %rd265;\n"
    "  shl.b64   %rd271, %rd270, 2;\n"
    "  add.s64   %rd272, %rd3, %rd271;\n"
    "  ld.global.f32   %f1313, [%rd272];\n"
    "$L__BB21_81:\n"
    "  add.s32   %r66, %r33, %r568;\n"
    "  setp.ge.s32   %p52, %r66, %r77;\n"
    "  mov.f32   %f1315, 0f00000000;\n"
    "  mov.f32   %f1314, %f1315;\n"
    "  @%p52 bra   $L__BB21_83;\n"
    "  mul.wide.s32   %rd273, %r66, 32;\n"
    "  cvt.s64.s32   %rd276, %r37;\n"
    "  add.s64   %rd277, %rd4, %rd276;\n"
    "  add.s64   %rd278, %rd277, %rd273;\n"
    "  shl.b64   %rd279, %rd278, 2;\n"
    "  add.s64   %rd280, %rd3, %rd279;\n"
    "  ld.global.f32   %f1314, [%rd280];\n"
    "$L__BB21_83:\n"
    "  add.s32   %r67, %r34, %r568;\n"
    "  setp.ge.s32   %p53, %r67, %r77;\n"
    "  @%p53 bra   $L__BB21_85;\n"
    "  mul.wide.s32   %rd281, %r67, 32;\n"
    "  cvt.s64.s32   %rd284, %r38;\n"
    "  add.s64   %rd285, %rd4, %rd284;\n"
    "  add.s64   %rd286, %rd285, %rd281;\n"
    "  shl.b64   %rd287, %rd286, 2;\n"
    "  add.s64   %rd288, %rd3, %rd287;\n"
    "  ld.global.f32   %f1315, [%rd288];\n"
    "  bra.uni   $L__BB21_85;\n"
    "$L__BB21_53:\n"
    "  add.s32   %r234, %r6, %r568;\n"
    "  setp.ge.s32   %p38, %r234, %r77;\n"
    "  mov.f32   %f1309, 0f00000000;\n"
    "  mov.f32   %f1308, %f1309;\n"
    "  @%p38 bra   $L__BB21_55;\n"
    "  mul.wide.s32   %rd193, %r234, 32;\n"
    "  add.s64   %rd194, %rd5, %rd193;\n"
    "  shl.b64   %rd195, %rd194, 1;\n"
    "  add.s64   %rd196, %rd3, %rd195;\n"
    "  ld.global.u16   %r236, [%rd196];\n"
    "  shl.b32   %r237, %r236, 16;\n"
    "  mov.b32   %f1308, %r237;\n"
    "$L__BB21_55:\n"
    "  add.s32   %r54, %r20, %r568;\n"
    "  setp.ge.s32   %p39, %r54, %r77;\n"
    "  @%p39 bra   $L__BB21_57;\n"
    "  mul.wide.s32   %rd197, %r54, 32;\n"
    "  add.s64   %rd198, %rd6, %rd197;\n"
    "  shl.b64   %rd199, %rd198, 1;\n"
    "  add.s64   %rd200, %rd3, %rd199;\n"
    "  ld.global.u16   %r238, [%rd200];\n"
    "  shl.b32   %r239, %r238, 16;\n"
    "  mov.b32   %f1309, %r239;\n"
    "$L__BB21_57:\n"
    "  add.s32   %r55, %r21, %r568;\n"
    "  setp.ge.s32   %p40, %r55, %r77;\n"
    "  mov.f32   %f1311, 0f00000000;\n"
    "  mov.f32   %f1310, %f1311;\n"
    "  @%p40 bra   $L__BB21_59;\n"
    "  mul.wide.s32   %rd201, %r55, 32;\n"
    "  add.s64   %rd202, %rd7, %rd201;\n"
    "  shl.b64   %rd203, %rd202, 1;\n"
    "  add.s64   %rd204, %rd3, %rd203;\n"
    "  ld.global.u16   %r240, [%rd204];\n"
    "  shl.b32   %r241, %r240, 16;\n"
    "  mov.b32   %f1310, %r241;\n"
    "$L__BB21_59:\n"
    "  add.s32   %r56, %r22, %r568;\n"
    "  setp.ge.s32   %p41, %r56, %r77;\n"
    "  @%p41 bra   $L__BB21_61;\n"
    "  mul.wide.s32   %rd205, %r56, 32;\n"
    "  add.s64   %rd206, %rd8, %rd205;\n"
    "  shl.b64   %rd207, %rd206, 1;\n"
    "  add.s64   %rd208, %rd3, %rd207;\n"
    "  ld.global.u16   %r242, [%rd208];\n"
    "  shl.b32   %r243, %r242, 16;\n"
    "  mov.b32   %f1311, %r243;\n"
    "$L__BB21_61:\n"
    "  add.s32   %r57, %r31, %r568;\n"
    "  setp.ge.s32   %p42, %r57, %r77;\n"
    "  mov.f32   %f1313, 0f00000000;\n"
    "  mov.f32   %f1312, %f1313;\n"
    "  @%p42 bra   $L__BB21_63;\n"
    "  mul.wide.s32   %rd209, %r57, 32;\n"
    "  cvt.s64.s32   %rd212, %r35;\n"
    "  add.s64   %rd213, %rd4, %rd212;\n"
    "  add.s64   %rd214, %rd213, %rd209;\n"
    "  shl.b64   %rd215, %rd214, 1;\n"
    "  add.s64   %rd216, %rd3, %rd215;\n"
    "  ld.global.u16   %r245, [%rd216];\n"
    "  shl.b32   %r246, %r245, 16;\n"
    "  mov.b32   %f1312, %r246;\n"
    "$L__BB21_63:\n"
    "  add.s32   %r58, %r32, %r568;\n"
    "  setp.ge.s32   %p43, %r58, %r77;\n"
    "  @%p43 bra   $L__BB21_65;\n"
    "  mul.wide.s32   %rd217, %r58, 32;\n"
    "  cvt.s64.s32   %rd220, %r36;\n"
    "  add.s64   %rd221, %rd4, %rd220;\n"
    "  add.s64   %rd222, %rd221, %rd217;\n"
    "  shl.b64   %rd223, %rd222, 1;\n"
    "  add.s64   %rd224, %rd3, %rd223;\n"
    "  ld.global.u16   %r248, [%rd224];\n"
    "  shl.b32   %r249, %r248, 16;\n"
    "  mov.b32   %f1313, %r249;\n"
    "$L__BB21_65:\n"
    "  add.s32   %r59, %r33, %r568;\n"
    "  setp.ge.s32   %p44, %r59, %r77;\n"
    "  mov.f32   %f1315, 0f00000000;\n"
    "  mov.f32   %f1314, %f1315;\n"
    "  @%p44 bra   $L__BB21_67;\n"
    "  mul.wide.s32   %rd225, %r59, 32;\n"
    "  cvt.s64.s32   %rd228, %r37;\n"
    "  add.s64   %rd229, %rd4, %rd228;\n"
    "  add.s64   %rd230, %rd229, %rd225;\n"
    "  shl.b64   %rd231, %rd230, 1;\n"
    "  add.s64   %rd232, %rd3, %rd231;\n"
    "  ld.global.u16   %r251, [%rd232];\n"
    "  shl.b32   %r252, %r251, 16;\n"
    "  mov.b32   %f1314, %r252;\n"
    "$L__BB21_67:\n"
    "  add.s32   %r60, %r34, %r568;\n"
    "  setp.ge.s32   %p45, %r60, %r77;\n"
    "  @%p45 bra   $L__BB21_85;\n"
    "  mul.wide.s32   %rd233, %r60, 32;\n"
    "  cvt.s64.s32   %rd236, %r38;\n"
    "  add.s64   %rd237, %rd4, %rd236;\n"
    "  add.s64   %rd238, %rd237, %rd233;\n"
    "  shl.b64   %rd239, %rd238, 1;\n"
    "  add.s64   %rd240, %rd3, %rd239;\n"
    "  ld.global.u16   %r254, [%rd240];\n"
    "  shl.b32   %r255, %r254, 16;\n"
    "  mov.b32   %f1315, %r255;\n"
    "$L__BB21_85:\n"
    "  mad.lo.s32   %r567, %r34, 36, %r38;\n"
    "  mul.wide.s32   %rd362, %r567, 4;\n"
    "  mad.lo.s32   %r566, %r33, 36, %r37;\n"
    "  mul.wide.s32   %rd352, %r566, 4;\n"
    "  mad.lo.s32   %r565, %r32, 36, %r36;\n"
    "  mul.wide.s32   %rd351, %r565, 4;\n"
    "  mad.lo.s32   %r561, %r31, 36, %r35;\n"
    "  mul.wide.s32   %rd346, %r561, 4;\n"
    "  add.s32   %r265, %r2, %r4;\n"
    "  setp.lt.s32   %p54, %r265, %r77;\n"
    "  mov.u64   %rd290, _ZZ17alien_xf_attn_fwdE2vs;\n"
    "  add.s64   %rd291, %rd290, %rd64;\n"
    "  st.shared.f32   [%rd291], %f1308;\n"
    "  add.s64   %rd293, %rd290, %rd67;\n"
    "  st.shared.f32   [%rd293], %f1309;\n"
    "  add.s64   %rd295, %rd290, %rd69;\n"
    "  st.shared.f32   [%rd295], %f1310;\n"
    "  add.s64   %rd297, %rd290, %rd71;\n"
    "  st.shared.f32   [%rd297], %f1311;\n"
    "  add.s64   %rd299, %rd290, %rd346;\n"
    "  st.shared.f32   [%rd299], %f1312;\n"
    "  add.s64   %rd301, %rd290, %rd351;\n"
    "  st.shared.f32   [%rd301], %f1313;\n"
    "  add.s64   %rd303, %rd290, %rd352;\n"
    "  st.shared.f32   [%rd303], %f1314;\n"
    "  add.s64   %rd305, %rd290, %rd362;\n"
    "  st.shared.f32   [%rd305], %f1315;\n"
    "  bar.sync   0;\n"
    "  add.s32   %r270, %r265, 1;\n"
    "  sub.s32   %r271, %r270, %r568;\n"
    "  sub.s32   %r272, %r77, %r568;\n"
    "  setp.lt.s32   %p55, %r271, %r272;\n"
    "  and.pred    %p57, %p17, %p55;\n"
    "  selp.b32   %r273, %r271, %r272, %p57;\n"
    "  min.s32   %r274, %r273, 64;\n"
    "  selp.b32   %r69, %r274, 0, %p54;\n"
    "  setp.ge.s32   %p58, %r5, %r69;\n"
    "  @%p58 bra   $L__BB21_90;\n"
    "  mov.u32   %r569, %r5;\n"
    "$L__BB21_87:\n"
    "  .pragma \"nounroll\";\n"
    "  ld.param.f32   %f1227, [alien_xf_attn_fwd_param_7];\n"
    "  mov.u64   %rd350, _ZZ17alien_xf_attn_fwdE2ks;\n"
    "  mul.lo.s32   %r275, %r569, 36;\n"
    "  cvt.s64.s32   %rd9, %r275;\n"
    "  mul.wide.s32   %rd306, %r275, 4;\n"
    "  add.s64   %rd308, %rd350, %rd306;\n"
    "  ld.shared.v4.f32   {%f628, %f629, %f630, %f631}, [%rd308];\n"
    "  fma.rn.f32   %f636, %f564, %f628, 0f00000000;\n"
    "  fma.rn.f32   %f637, %f629, %f565, 0f00000000;\n"
    "  fma.rn.f32   %f638, %f630, %f566, 0f00000000;\n"
    "  fma.rn.f32   %f639, %f631, %f567, 0f00000000;\n"
    "  ld.shared.v4.f32   {%f640, %f641, %f642, %f643}, [%rd308+16];\n"
    "  fma.rn.f32   %f648, %f568, %f640, %f636;\n"
    "  fma.rn.f32   %f649, %f641, %f569, %f637;\n"
    "  fma.rn.f32   %f650, %f642, %f570, %f638;\n"
    "  fma.rn.f32   %f651, %f643, %f571, %f639;\n"
    "  ld.shared.v4.f32   {%f652, %f653, %f654, %f655}, [%rd308+32];\n"
    "  fma.rn.f32   %f660, %f572, %f652, %f648;\n"
    "  fma.rn.f32   %f661, %f653, %f573, %f649;\n"
    "  fma.rn.f32   %f662, %f654, %f574, %f650;\n"
    "  fma.rn.f32   %f663, %f655, %f575, %f651;\n"
    "  ld.shared.v4.f32   {%f664, %f665, %f666, %f667}, [%rd308+48];\n"
    "  fma.rn.f32   %f672, %f576, %f664, %f660;\n"
    "  fma.rn.f32   %f673, %f665, %f577, %f661;\n"
    "  fma.rn.f32   %f674, %f666, %f578, %f662;\n"
    "  fma.rn.f32   %f675, %f667, %f579, %f663;\n"
    "  ld.shared.v4.f32   {%f676, %f677, %f678, %f679}, [%rd308+64];\n"
    "  fma.rn.f32   %f684, %f580, %f676, %f672;\n"
    "  fma.rn.f32   %f685, %f677, %f581, %f673;\n"
    "  fma.rn.f32   %f686, %f678, %f582, %f674;\n"
    "  fma.rn.f32   %f687, %f679, %f583, %f675;\n"
    "  ld.shared.v4.f32   {%f688, %f689, %f690, %f691}, [%rd308+80];\n"
    "  fma.rn.f32   %f696, %f584, %f688, %f684;\n"
    "  fma.rn.f32   %f697, %f689, %f585, %f685;\n"
    "  fma.rn.f32   %f698, %f690, %f586, %f686;\n"
    "  fma.rn.f32   %f699, %f691, %f587, %f687;\n"
    "  ld.shared.v4.f32   {%f700, %f701, %f702, %f703}, [%rd308+96];\n"
    "  fma.rn.f32   %f708, %f588, %f700, %f696;\n"
    "  fma.rn.f32   %f709, %f701, %f589, %f697;\n"
    "  fma.rn.f32   %f710, %f702, %f590, %f698;\n"
    "  fma.rn.f32   %f711, %f703, %f591, %f699;\n"
    "  ld.shared.v4.f32   {%f712, %f713, %f714, %f715}, [%rd308+112];\n"
    "  fma.rn.f32   %f720, %f592, %f712, %f708;\n"
    "  fma.rn.f32   %f721, %f713, %f593, %f709;\n"
    "  fma.rn.f32   %f722, %f714, %f594, %f710;\n"
    "  fma.rn.f32   %f723, %f715, %f595, %f711;\n"
    "  add.f32   %f724, %f720, %f721;\n"
    "  add.f32   %f725, %f722, %f723;\n"
    "  add.f32   %f726, %f724, %f725;\n"
    "  mul.f32   %f227, %f726, %f1227;\n"
    "  setp.eq.f32   %p59, %f227, 0fFF800000;\n"
    "  @%p59 bra   $L__BB21_89;\n"
    "  mov.u64   %rd363, _ZZ17alien_xf_attn_fwdE2vs;\n"
    "  max.NaN.f32 %f727, %f1382, %f227;\n"
    "  sub.f32   %f730, %f1382, %f727;\n"
    "  mov.f32   %f731, 0f3F000000;\n"
    "  mov.f32   %f732, 0f3BBB989D;\n"
    "  fma.rn.f32   %f733, %f730, %f732, %f731;\n"
    "  cvt.sat.f32.f32   %f734, %f733;\n"
    "  mov.f32   %f735, 0f4B400001;\n"
    "  mov.f32   %f736, 0f437C0000;\n"
    "  fma.rm.f32   %f737, %f734, %f736, %f735;\n"
    "  add.f32   %f738, %f737, 0fCB40007F;\n"
    "  neg.f32   %f739, %f738;\n"
    "  mov.f32   %f740, 0f3FB8AA3B;\n"
    "  fma.rn.f32   %f741, %f730, %f740, %f739;\n"
    "  mov.f32   %f742, 0f32A57060;\n"
    "  fma.rn.f32   %f743, %f730, %f742, %f741;\n"
    "  mov.b32   %r276, %f737;\n"
    "  shl.b32   %r277, %r276, 23;\n"
    "  mov.b32   %f744, %r277;\n"
    "  ex2.approx.ftz.f32   %f745, %f743;\n"
    "  mul.f32   %f746, %f745, %f744;\n"
    "  sub.f32   %f747, %f227, %f727;\n"
    "  fma.rn.f32   %f748, %f747, %f732, %f731;\n"
    "  cvt.sat.f32.f32   %f749, %f748;\n"
    "  fma.rm.f32   %f750, %f749, %f736, %f735;\n"
    "  add.f32   %f751, %f750, 0fCB40007F;\n"
    "  neg.f32   %f752, %f751;\n"
    "  fma.rn.f32   %f753, %f747, %f740, %f752;\n"
    "  fma.rn.f32   %f754, %f747, %f742, %f753;\n"
    "  mov.b32   %r278, %f750;\n"
    "  shl.b32   %r279, %r278, 23;\n"
    "  mov.b32   %f755, %r279;\n"
    "  ex2.approx.ftz.f32   %f756, %f754;\n"
    "  mul.f32   %f757, %f756, %f755;\n"
    "  shl.b64   %rd309, %rd9, 2;\n"
    "  add.s64   %rd311, %rd363, %rd309;\n"
    "  ld.shared.v4.f32   {%f758, %f759, %f760, %f761}, [%rd311];\n"
    "  mul.f32   %f766, %f757, %f758;\n"
    "  fma.rn.f32   %f1381, %f746, %f1381, %f766;\n"
    "  mul.f32   %f767, %f746, %f1380;\n"
    "  fma.rn.f32   %f1380, %f757, %f759, %f767;\n"
    "  mul.f32   %f768, %f746, %f1379;\n"
    "  fma.rn.f32   %f1379, %f757, %f760, %f768;\n"
    "  mul.f32   %f769, %f746, %f1378;\n"
    "  fma.rn.f32   %f1378, %f757, %f761, %f769;\n"
    "  ld.shared.v4.f32   {%f770, %f771, %f772, %f773}, [%rd311+16];\n"
    "  mul.f32   %f778, %f757, %f770;\n"
    "  fma.rn.f32   %f1377, %f746, %f1377, %f778;\n"
    "  mul.f32   %f779, %f746, %f1376;\n"
    "  fma.rn.f32   %f1376, %f757, %f771, %f779;\n"
    "  mul.f32   %f780, %f746, %f1375;\n"
    "  fma.rn.f32   %f1375, %f757, %f772, %f780;\n"
    "  mul.f32   %f781, %f746, %f1374;\n"
    "  fma.rn.f32   %f1374, %f757, %f773, %f781;\n"
    "  ld.shared.v4.f32   {%f782, %f783, %f784, %f785}, [%rd311+32];\n"
    "  mul.f32   %f790, %f757, %f782;\n"
    "  fma.rn.f32   %f1373, %f746, %f1373, %f790;\n"
    "  mul.f32   %f791, %f746, %f1372;\n"
    "  fma.rn.f32   %f1372, %f757, %f783, %f791;\n"
    "  mul.f32   %f792, %f746, %f1371;\n"
    "  fma.rn.f32   %f1371, %f757, %f784, %f792;\n"
    "  mul.f32   %f793, %f746, %f1370;\n"
    "  fma.rn.f32   %f1370, %f757, %f785, %f793;\n"
    "  ld.shared.v4.f32   {%f794, %f795, %f796, %f797}, [%rd311+48];\n"
    "  mul.f32   %f802, %f757, %f794;\n"
    "  fma.rn.f32   %f1369, %f746, %f1369, %f802;\n"
    "  mul.f32   %f803, %f746, %f1368;\n"
    "  fma.rn.f32   %f1368, %f757, %f795, %f803;\n"
    "  mul.f32   %f804, %f746, %f1367;\n"
    "  fma.rn.f32   %f1367, %f757, %f796, %f804;\n"
    "  mul.f32   %f805, %f746, %f1366;\n"
    "  fma.rn.f32   %f1366, %f757, %f797, %f805;\n"
    "  ld.shared.v4.f32   {%f806, %f807, %f808, %f809}, [%rd311+64];\n"
    "  mul.f32   %f814, %f757, %f806;\n"
    "  fma.rn.f32   %f1365, %f746, %f1365, %f814;\n"
    "  mul.f32   %f815, %f746, %f1364;\n"
    "  fma.rn.f32   %f1364, %f757, %f807, %f815;\n"
    "  mul.f32   %f816, %f746, %f1363;\n"
    "  fma.rn.f32   %f1363, %f757, %f808, %f816;\n"
    "  mul.f32   %f817, %f746, %f1362;\n"
    "  fma.rn.f32   %f1362, %f757, %f809, %f817;\n"
    "  ld.shared.v4.f32   {%f818, %f819, %f820, %f821}, [%rd311+80];\n"
    "  mul.f32   %f826, %f757, %f818;\n"
    "  fma.rn.f32   %f1361, %f746, %f1361, %f826;\n"
    "  mul.f32   %f827, %f746, %f1360;\n"
    "  fma.rn.f32   %f1360, %f757, %f819, %f827;\n"
    "  mul.f32   %f828, %f746, %f1359;\n"
    "  fma.rn.f32   %f1359, %f757, %f820, %f828;\n"
    "  mul.f32   %f829, %f746, %f1358;\n"
    "  fma.rn.f32   %f1358, %f757, %f821, %f829;\n"
    "  ld.shared.v4.f32   {%f830, %f831, %f832, %f833}, [%rd311+96];\n"
    "  mul.f32   %f838, %f757, %f830;\n"
    "  fma.rn.f32   %f1357, %f746, %f1357, %f838;\n"
    "  mul.f32   %f839, %f746, %f1356;\n"
    "  fma.rn.f32   %f1356, %f757, %f831, %f839;\n"
    "  mul.f32   %f840, %f746, %f1355;\n"
    "  fma.rn.f32   %f1355, %f757, %f832, %f840;\n"
    "  mul.f32   %f841, %f746, %f1354;\n"
    "  fma.rn.f32   %f1354, %f757, %f833, %f841;\n"
    "  ld.shared.v4.f32   {%f842, %f843, %f844, %f845}, [%rd311+112];\n"
    "  mul.f32   %f850, %f757, %f842;\n"
    "  fma.rn.f32   %f1353, %f746, %f1353, %f850;\n"
    "  mul.f32   %f851, %f746, %f1352;\n"
    "  fma.rn.f32   %f1352, %f757, %f843, %f851;\n"
    "  mul.f32   %f852, %f746, %f1351;\n"
    "  fma.rn.f32   %f1351, %f757, %f844, %f852;\n"
    "  mul.f32   %f853, %f746, %f1350;\n"
    "  fma.rn.f32   %f1350, %f757, %f845, %f853;\n"
    "  fma.rn.f32   %f1383, %f1383, %f746, %f757;\n"
    "  mov.f32   %f1382, %f727;\n"
    "$L__BB21_89:\n"
    "  add.s32   %r569, %r569, 8;\n"
    "  setp.lt.s32   %p60, %r569, %r69;\n"
    "  @%p60 bra   $L__BB21_87;\n"
    "$L__BB21_90:\n"
    "  add.s32   %r568, %r568, 64;\n"
    "  setp.lt.s32   %p64, %r568, %r177;\n"
    "  @%p64 bra   $L__BB21_19;\n"
    "$L__BB21_91:\n"
    "  mov.f32   %f1452, 0f00000000;\n"
    "  mov.b32   %r282, %f1382;\n"
    "  mov.u32   %r283, 31;\n"
    "  mov.u32   %r284, 1;\n"
    "  mov.u32   %r285, -1;\n"
    "  shfl.sync.bfly.b32   %r286|%p65, %r282, %r284, %r283, %r285;\n"
    "  mov.b32   %f856, %r286;\n"
    "  mov.b32   %r287, %f1383;\n"
    "  shfl.sync.bfly.b32   %r73|%p1, %r287, %r284, %r283, %r285;\n"
    "  max.NaN.f32 %f854, %f1382, %f856;\n"
    "  setp.eq.f32   %p66, %f1382, 0fFF800000;\n"
    "  @%p66 bra   $L__BB21_93;\n"
    "  sub.f32   %f858, %f1382, %f854;\n"
    "  mov.f32   %f859, 0f3F000000;\n"
    "  mov.f32   %f860, 0f3BBB989D;\n"
    "  fma.rn.f32   %f861, %f858, %f860, %f859;\n"
    "  cvt.sat.f32.f32   %f862, %f861;\n"
    "  mov.f32   %f863, 0f4B400001;\n"
    "  mov.f32   %f864, 0f437C0000;\n"
    "  fma.rm.f32   %f865, %f862, %f864, %f863;\n"
    "  add.f32   %f866, %f865, 0fCB40007F;\n"
    "  neg.f32   %f867, %f866;\n"
    "  mov.f32   %f868, 0f3FB8AA3B;\n"
    "  fma.rn.f32   %f869, %f858, %f868, %f867;\n"
    "  mov.f32   %f870, 0f32A57060;\n"
    "  fma.rn.f32   %f871, %f858, %f870, %f869;\n"
    "  mov.b32   %r288, %f865;\n"
    "  shl.b32   %r289, %r288, 23;\n"
    "  mov.b32   %f872, %r289;\n"
    "  ex2.approx.ftz.f32   %f873, %f871;\n"
    "  mul.f32   %f1452, %f873, %f872;\n"
    "$L__BB21_93:\n"
    "  setp.eq.f32   %p67, %f856, 0fFF800000;\n"
    "  mov.f32   %f1454, 0f00000000;\n"
    "  mov.f32   %f1453, %f1454;\n"
    "  @%p67 bra   $L__BB21_95;\n"
    "  sub.f32   %f875, %f856, %f854;\n"
    "  mov.f32   %f876, 0f3F000000;\n"
    "  mov.f32   %f877, 0f3BBB989D;\n"
    "  fma.rn.f32   %f878, %f875, %f877, %f876;\n"
    "  cvt.sat.f32.f32   %f879, %f878;\n"
    "  mov.f32   %f880, 0f4B400001;\n"
    "  mov.f32   %f881, 0f437C0000;\n"
    "  fma.rm.f32   %f882, %f879, %f881, %f880;\n"
    "  add.f32   %f883, %f882, 0fCB40007F;\n"
    "  neg.f32   %f884, %f883;\n"
    "  mov.f32   %f885, 0f3FB8AA3B;\n"
    "  fma.rn.f32   %f886, %f875, %f885, %f884;\n"
    "  mov.f32   %f887, 0f32A57060;\n"
    "  fma.rn.f32   %f888, %f875, %f887, %f886;\n"
    "  mov.b32   %r290, %f882;\n"
    "  shl.b32   %r291, %r290, 23;\n"
    "  mov.b32   %f889, %r291;\n"
    "  ex2.approx.ftz.f32   %f890, %f888;\n"
    "  mul.f32   %f1453, %f890, %f889;\n"
    "$L__BB21_95:\n"
    "  mov.b32   %r292, %f1381;\n"
    "  mov.u32   %r293, 31;\n"
    "  mov.u32   %r294, 1;\n"
    "  mov.u32   %r295, -1;\n"
    "  shfl.sync.bfly.b32   %r296|%p68, %r292, %r294, %r293, %r295;\n"
    "  mov.b32   %f895, %r296;\n"
    "  mul.f32   %f896, %f1453, %f895;\n"
    "  fma.rn.f32   %f370, %f1452, %f1381, %f896;\n"
    "  mov.b32   %r297, %f1380;\n"
    "  shfl.sync.bfly.b32   %r298|%p69, %r297, %r294, %r293, %r295;\n"
    "  mov.b32   %f897, %r298;\n"
    "  mul.f32   %f898, %f1453, %f897;\n"
    "  fma.rn.f32   %f371, %f1452, %f1380, %f898;\n"
    "  mov.b32   %r299, %f1379;\n"
    "  shfl.sync.bfly.b32   %r300|%p70, %r299, %r294, %r293, %r295;\n"
    "  mov.b32   %f899, %r300;\n"
    "  mul.f32   %f900, %f1453, %f899;\n"
    "  fma.rn.f32   %f372, %f1452, %f1379, %f900;\n"
    "  mov.b32   %r301, %f1378;\n"
    "  shfl.sync.bfly.b32   %r302|%p71, %r301, %r294, %r293, %r295;\n"
    "  mov.b32   %f901, %r302;\n"
    "  mul.f32   %f902, %f1453, %f901;\n"
    "  fma.rn.f32   %f373, %f1452, %f1378, %f902;\n"
    "  mov.b32   %r303, %f1377;\n"
    "  shfl.sync.bfly.b32   %r304|%p72, %r303, %r294, %r293, %r295;\n"
    "  mov.b32   %f903, %r304;\n"
    "  mul.f32   %f904, %f1453, %f903;\n"
    "  fma.rn.f32   %f374, %f1452, %f1377, %f904;\n"
    "  mov.b32   %r305, %f1376;\n"
    "  shfl.sync.bfly.b32   %r306|%p73, %r305, %r294, %r293, %r295;\n"
    "  mov.b32   %f905, %r306;\n"
    "  mul.f32   %f906, %f1453, %f905;\n"
    "  fma.rn.f32   %f375, %f1452, %f1376, %f906;\n"
    "  mov.b32   %r307, %f1375;\n"
    "  shfl.sync.bfly.b32   %r308|%p74, %r307, %r294, %r293, %r295;\n"
    "  mov.b32   %f907, %r308;\n"
    "  mul.f32   %f908, %f1453, %f907;\n"
    "  fma.rn.f32   %f376, %f1452, %f1375, %f908;\n"
    "  mov.b32   %r309, %f1374;\n"
    "  shfl.sync.bfly.b32   %r310|%p75, %r309, %r294, %r293, %r295;\n"
    "  mov.b32   %f909, %r310;\n"
    "  mul.f32   %f910, %f1453, %f909;\n"
    "  fma.rn.f32   %f377, %f1452, %f1374, %f910;\n"
    "  mov.b32   %r311, %f1373;\n"
    "  shfl.sync.bfly.b32   %r312|%p76, %r311, %r294, %r293, %r295;\n"
    "  mov.b32   %f911, %r312;\n"
    "  mul.f32   %f912, %f1453, %f911;\n"
    "  fma.rn.f32   %f378, %f1452, %f1373, %f912;\n"
    "  mov.b32   %r313, %f1372;\n"
    "  shfl.sync.bfly.b32   %r314|%p77, %r313, %r294, %r293, %r295;\n"
    "  mov.b32   %f913, %r314;\n"
    "  mul.f32   %f914, %f1453, %f913;\n"
    "  fma.rn.f32   %f379, %f1452, %f1372, %f914;\n"
    "  mov.b32   %r315, %f1371;\n"
    "  shfl.sync.bfly.b32   %r316|%p78, %r315, %r294, %r293, %r295;\n"
    "  mov.b32   %f915, %r316;\n"
    "  mul.f32   %f916, %f1453, %f915;\n"
    "  fma.rn.f32   %f380, %f1452, %f1371, %f916;\n"
    "  mov.b32   %r317, %f1370;\n"
    "  shfl.sync.bfly.b32   %r318|%p79, %r317, %r294, %r293, %r295;\n"
    "  mov.b32   %f917, %r318;\n"
    "  mul.f32   %f918, %f1453, %f917;\n"
    "  fma.rn.f32   %f381, %f1452, %f1370, %f918;\n"
    "  mov.b32   %r319, %f1369;\n"
    "  shfl.sync.bfly.b32   %r320|%p80, %r319, %r294, %r293, %r295;\n"
    "  mov.b32   %f919, %r320;\n"
    "  mul.f32   %f920, %f1453, %f919;\n"
    "  fma.rn.f32   %f382, %f1452, %f1369, %f920;\n"
    "  mov.b32   %r321, %f1368;\n"
    "  shfl.sync.bfly.b32   %r322|%p81, %r321, %r294, %r293, %r295;\n"
    "  mov.b32   %f921, %r322;\n"
    "  mul.f32   %f922, %f1453, %f921;\n"
    "  fma.rn.f32   %f383, %f1452, %f1368, %f922;\n"
    "  mov.b32   %r323, %f1367;\n"
    "  shfl.sync.bfly.b32   %r324|%p82, %r323, %r294, %r293, %r295;\n"
    "  mov.b32   %f923, %r324;\n"
    "  mul.f32   %f924, %f1453, %f923;\n"
    "  fma.rn.f32   %f384, %f1452, %f1367, %f924;\n"
    "  mov.b32   %r325, %f1366;\n"
    "  shfl.sync.bfly.b32   %r326|%p83, %r325, %r294, %r293, %r295;\n"
    "  mov.b32   %f925, %r326;\n"
    "  mul.f32   %f926, %f1453, %f925;\n"
    "  fma.rn.f32   %f385, %f1452, %f1366, %f926;\n"
    "  mov.b32   %r327, %f1365;\n"
    "  shfl.sync.bfly.b32   %r328|%p84, %r327, %r294, %r293, %r295;\n"
    "  mov.b32   %f927, %r328;\n"
    "  mul.f32   %f928, %f1453, %f927;\n"
    "  fma.rn.f32   %f386, %f1452, %f1365, %f928;\n"
    "  mov.b32   %r329, %f1364;\n"
    "  shfl.sync.bfly.b32   %r330|%p85, %r329, %r294, %r293, %r295;\n"
    "  mov.b32   %f929, %r330;\n"
    "  mul.f32   %f930, %f1453, %f929;\n"
    "  fma.rn.f32   %f387, %f1452, %f1364, %f930;\n"
    "  mov.b32   %r331, %f1363;\n"
    "  shfl.sync.bfly.b32   %r332|%p86, %r331, %r294, %r293, %r295;\n"
    "  mov.b32   %f931, %r332;\n"
    "  mul.f32   %f932, %f1453, %f931;\n"
    "  fma.rn.f32   %f388, %f1452, %f1363, %f932;\n"
    "  mov.b32   %r333, %f1362;\n"
    "  shfl.sync.bfly.b32   %r334|%p87, %r333, %r294, %r293, %r295;\n"
    "  mov.b32   %f933, %r334;\n"
    "  mul.f32   %f934, %f1453, %f933;\n"
    "  fma.rn.f32   %f389, %f1452, %f1362, %f934;\n"
    "  mov.b32   %r335, %f1361;\n"
    "  shfl.sync.bfly.b32   %r336|%p88, %r335, %r294, %r293, %r295;\n"
    "  mov.b32   %f935, %r336;\n"
    "  mul.f32   %f936, %f1453, %f935;\n"
    "  fma.rn.f32   %f390, %f1452, %f1361, %f936;\n"
    "  mov.b32   %r337, %f1360;\n"
    "  shfl.sync.bfly.b32   %r338|%p89, %r337, %r294, %r293, %r295;\n"
    "  mov.b32   %f937, %r338;\n"
    "  mul.f32   %f938, %f1453, %f937;\n"
    "  fma.rn.f32   %f391, %f1452, %f1360, %f938;\n"
    "  mov.b32   %r339, %f1359;\n"
    "  shfl.sync.bfly.b32   %r340|%p90, %r339, %r294, %r293, %r295;\n"
    "  mov.b32   %f939, %r340;\n"
    "  mul.f32   %f940, %f1453, %f939;\n"
    "  fma.rn.f32   %f392, %f1452, %f1359, %f940;\n"
    "  mov.b32   %r341, %f1358;\n"
    "  shfl.sync.bfly.b32   %r342|%p91, %r341, %r294, %r293, %r295;\n"
    "  mov.b32   %f941, %r342;\n"
    "  mul.f32   %f942, %f1453, %f941;\n"
    "  fma.rn.f32   %f393, %f1452, %f1358, %f942;\n"
    "  mov.b32   %r343, %f1357;\n"
    "  shfl.sync.bfly.b32   %r344|%p92, %r343, %r294, %r293, %r295;\n"
    "  mov.b32   %f943, %r344;\n"
    "  mul.f32   %f944, %f1453, %f943;\n"
    "  fma.rn.f32   %f394, %f1452, %f1357, %f944;\n"
    "  mov.b32   %r345, %f1356;\n"
    "  shfl.sync.bfly.b32   %r346|%p93, %r345, %r294, %r293, %r295;\n"
    "  mov.b32   %f945, %r346;\n"
    "  mul.f32   %f946, %f1453, %f945;\n"
    "  fma.rn.f32   %f395, %f1452, %f1356, %f946;\n"
    "  mov.b32   %r347, %f1355;\n"
    "  shfl.sync.bfly.b32   %r348|%p94, %r347, %r294, %r293, %r295;\n"
    "  mov.b32   %f947, %r348;\n"
    "  mul.f32   %f948, %f1453, %f947;\n"
    "  fma.rn.f32   %f396, %f1452, %f1355, %f948;\n"
    "  mov.b32   %r349, %f1354;\n"
    "  shfl.sync.bfly.b32   %r350|%p95, %r349, %r294, %r293, %r295;\n"
    "  mov.b32   %f949, %r350;\n"
    "  mul.f32   %f950, %f1453, %f949;\n"
    "  fma.rn.f32   %f397, %f1452, %f1354, %f950;\n"
    "  mov.b32   %r351, %f1353;\n"
    "  shfl.sync.bfly.b32   %r352|%p96, %r351, %r294, %r293, %r295;\n"
    "  mov.b32   %f951, %r352;\n"
    "  mul.f32   %f952, %f1453, %f951;\n"
    "  fma.rn.f32   %f398, %f1452, %f1353, %f952;\n"
    "  mov.b32   %r353, %f1352;\n"
    "  shfl.sync.bfly.b32   %r354|%p97, %r353, %r294, %r293, %r295;\n"
    "  mov.b32   %f953, %r354;\n"
    "  mul.f32   %f954, %f1453, %f953;\n"
    "  fma.rn.f32   %f399, %f1452, %f1352, %f954;\n"
    "  mov.b32   %r355, %f1351;\n"
    "  shfl.sync.bfly.b32   %r356|%p98, %r355, %r294, %r293, %r295;\n"
    "  mov.b32   %f955, %r356;\n"
    "  mul.f32   %f956, %f1453, %f955;\n"
    "  fma.rn.f32   %f400, %f1452, %f1351, %f956;\n"
    "  mov.b32   %r357, %f1350;\n"
    "  shfl.sync.bfly.b32   %r358|%p99, %r357, %r294, %r293, %r295;\n"
    "  mov.b32   %f957, %r358;\n"
    "  mul.f32   %f958, %f1453, %f957;\n"
    "  fma.rn.f32   %f401, %f1452, %f1350, %f958;\n"
    "  mov.b32   %f959, %r73;\n"
    "  mul.f32   %f960, %f1453, %f959;\n"
    "  fma.rn.f32   %f402, %f1383, %f1452, %f960;\n"
    "  mov.b32   %r359, %f854;\n"
    "  mov.u32   %r360, 2;\n"
    "  shfl.sync.bfly.b32   %r361|%p100, %r359, %r360, %r293, %r295;\n"
    "  mov.b32   %f893, %r361;\n"
    "  mov.b32   %r362, %f402;\n"
    "  shfl.sync.bfly.b32   %r74|%p2, %r362, %r360, %r293, %r295;\n"
    "  max.NaN.f32 %f891, %f854, %f893;\n"
    "  setp.eq.f32   %p101, %f854, 0fFF800000;\n"
    "  @%p101 bra   $L__BB21_97;\n"
    "  sub.f32   %f961, %f854, %f891;\n"
    "  mov.f32   %f962, 0f3F000000;\n"
    "  mov.f32   %f963, 0f3BBB989D;\n"
    "  fma.rn.f32   %f964, %f961, %f963, %f962;\n"
    "  cvt.sat.f32.f32   %f965, %f964;\n"
    "  mov.f32   %f966, 0f4B400001;\n"
    "  mov.f32   %f967, 0f437C0000;\n"
    "  fma.rm.f32   %f968, %f965, %f967, %f966;\n"
    "  add.f32   %f969, %f968, 0fCB40007F;\n"
    "  neg.f32   %f970, %f969;\n"
    "  mov.f32   %f971, 0f3FB8AA3B;\n"
    "  fma.rn.f32   %f972, %f961, %f971, %f970;\n"
    "  mov.f32   %f973, 0f32A57060;\n"
    "  fma.rn.f32   %f974, %f961, %f973, %f972;\n"
    "  mov.b32   %r363, %f968;\n"
    "  shl.b32   %r364, %r363, 23;\n"
    "  mov.b32   %f975, %r364;\n"
    "  ex2.approx.ftz.f32   %f976, %f974;\n"
    "  mul.f32   %f1454, %f976, %f975;\n"
    "$L__BB21_97:\n"
    "  setp.eq.f32   %p102, %f893, 0fFF800000;\n"
    "  mov.f32   %f1456, 0f00000000;\n"
    "  mov.f32   %f1455, %f1456;\n"
    "  @%p102 bra   $L__BB21_99;\n"
    "  sub.f32   %f978, %f893, %f891;\n"
    "  mov.f32   %f979, 0f3F000000;\n"
    "  mov.f32   %f980, 0f3BBB989D;\n"
    "  fma.rn.f32   %f981, %f978, %f980, %f979;\n"
    "  cvt.sat.f32.f32   %f982, %f981;\n"
    "  mov.f32   %f983, 0f4B400001;\n"
    "  mov.f32   %f984, 0f437C0000;\n"
    "  fma.rm.f32   %f985, %f982, %f984, %f983;\n"
    "  add.f32   %f986, %f985, 0fCB40007F;\n"
    "  neg.f32   %f987, %f986;\n"
    "  mov.f32   %f988, 0f3FB8AA3B;\n"
    "  fma.rn.f32   %f989, %f978, %f988, %f987;\n"
    "  mov.f32   %f990, 0f32A57060;\n"
    "  fma.rn.f32   %f991, %f978, %f990, %f989;\n"
    "  mov.b32   %r365, %f985;\n"
    "  shl.b32   %r366, %r365, 23;\n"
    "  mov.b32   %f992, %r366;\n"
    "  ex2.approx.ftz.f32   %f993, %f991;\n"
    "  mul.f32   %f1455, %f993, %f992;\n"
    "$L__BB21_99:\n"
    "  mov.b32   %r367, %f370;\n"
    "  mov.u32   %r368, 31;\n"
    "  mov.u32   %r369, 2;\n"
    "  mov.u32   %r370, -1;\n"
    "  shfl.sync.bfly.b32   %r371|%p103, %r367, %r369, %r368, %r370;\n"
    "  mov.b32   %f998, %r371;\n"
    "  mul.f32   %f999, %f1455, %f998;\n"
    "  fma.rn.f32   %f409, %f1454, %f370, %f999;\n"
    "  mov.b32   %r372, %f371;\n"
    "  shfl.sync.bfly.b32   %r373|%p104, %r372, %r369, %r368, %r370;\n"
    "  mov.b32   %f1000, %r373;\n"
    "  mul.f32   %f1001, %f1455, %f1000;\n"
    "  fma.rn.f32   %f410, %f1454, %f371, %f1001;\n"
    "  mov.b32   %r374, %f372;\n"
    "  shfl.sync.bfly.b32   %r375|%p105, %r374, %r369, %r368, %r370;\n"
    "  mov.b32   %f1002, %r375;\n"
    "  mul.f32   %f1003, %f1455, %f1002;\n"
    "  fma.rn.f32   %f411, %f1454, %f372, %f1003;\n"
    "  mov.b32   %r376, %f373;\n"
    "  shfl.sync.bfly.b32   %r377|%p106, %r376, %r369, %r368, %r370;\n"
    "  mov.b32   %f1004, %r377;\n"
    "  mul.f32   %f1005, %f1455, %f1004;\n"
    "  fma.rn.f32   %f412, %f1454, %f373, %f1005;\n"
    "  mov.b32   %r378, %f374;\n"
    "  shfl.sync.bfly.b32   %r379|%p107, %r378, %r369, %r368, %r370;\n"
    "  mov.b32   %f1006, %r379;\n"
    "  mul.f32   %f1007, %f1455, %f1006;\n"
    "  fma.rn.f32   %f413, %f1454, %f374, %f1007;\n"
    "  mov.b32   %r380, %f375;\n"
    "  shfl.sync.bfly.b32   %r381|%p108, %r380, %r369, %r368, %r370;\n"
    "  mov.b32   %f1008, %r381;\n"
    "  mul.f32   %f1009, %f1455, %f1008;\n"
    "  fma.rn.f32   %f414, %f1454, %f375, %f1009;\n"
    "  mov.b32   %r382, %f376;\n"
    "  shfl.sync.bfly.b32   %r383|%p109, %r382, %r369, %r368, %r370;\n"
    "  mov.b32   %f1010, %r383;\n"
    "  mul.f32   %f1011, %f1455, %f1010;\n"
    "  fma.rn.f32   %f415, %f1454, %f376, %f1011;\n"
    "  mov.b32   %r384, %f377;\n"
    "  shfl.sync.bfly.b32   %r385|%p110, %r384, %r369, %r368, %r370;\n"
    "  mov.b32   %f1012, %r385;\n"
    "  mul.f32   %f1013, %f1455, %f1012;\n"
    "  fma.rn.f32   %f416, %f1454, %f377, %f1013;\n"
    "  mov.b32   %r386, %f378;\n"
    "  shfl.sync.bfly.b32   %r387|%p111, %r386, %r369, %r368, %r370;\n"
    "  mov.b32   %f1014, %r387;\n"
    "  mul.f32   %f1015, %f1455, %f1014;\n"
    "  fma.rn.f32   %f417, %f1454, %f378, %f1015;\n"
    "  mov.b32   %r388, %f379;\n"
    "  shfl.sync.bfly.b32   %r389|%p112, %r388, %r369, %r368, %r370;\n"
    "  mov.b32   %f1016, %r389;\n"
    "  mul.f32   %f1017, %f1455, %f1016;\n"
    "  fma.rn.f32   %f418, %f1454, %f379, %f1017;\n"
    "  mov.b32   %r390, %f380;\n"
    "  shfl.sync.bfly.b32   %r391|%p113, %r390, %r369, %r368, %r370;\n"
    "  mov.b32   %f1018, %r391;\n"
    "  mul.f32   %f1019, %f1455, %f1018;\n"
    "  fma.rn.f32   %f419, %f1454, %f380, %f1019;\n"
    "  mov.b32   %r392, %f381;\n"
    "  shfl.sync.bfly.b32   %r393|%p114, %r392, %r369, %r368, %r370;\n"
    "  mov.b32   %f1020, %r393;\n"
    "  mul.f32   %f1021, %f1455, %f1020;\n"
    "  fma.rn.f32   %f420, %f1454, %f381, %f1021;\n"
    "  mov.b32   %r394, %f382;\n"
    "  shfl.sync.bfly.b32   %r395|%p115, %r394, %r369, %r368, %r370;\n"
    "  mov.b32   %f1022, %r395;\n"
    "  mul.f32   %f1023, %f1455, %f1022;\n"
    "  fma.rn.f32   %f421, %f1454, %f382, %f1023;\n"
    "  mov.b32   %r396, %f383;\n"
    "  shfl.sync.bfly.b32   %r397|%p116, %r396, %r369, %r368, %r370;\n"
    "  mov.b32   %f1024, %r397;\n"
    "  mul.f32   %f1025, %f1455, %f1024;\n"
    "  fma.rn.f32   %f422, %f1454, %f383, %f1025;\n"
    "  mov.b32   %r398, %f384;\n"
    "  shfl.sync.bfly.b32   %r399|%p117, %r398, %r369, %r368, %r370;\n"
    "  mov.b32   %f1026, %r399;\n"
    "  mul.f32   %f1027, %f1455, %f1026;\n"
    "  fma.rn.f32   %f423, %f1454, %f384, %f1027;\n"
    "  mov.b32   %r400, %f385;\n"
    "  shfl.sync.bfly.b32   %r401|%p118, %r400, %r369, %r368, %r370;\n"
    "  mov.b32   %f1028, %r401;\n"
    "  mul.f32   %f1029, %f1455, %f1028;\n"
    "  fma.rn.f32   %f424, %f1454, %f385, %f1029;\n"
    "  mov.b32   %r402, %f386;\n"
    "  shfl.sync.bfly.b32   %r403|%p119, %r402, %r369, %r368, %r370;\n"
    "  mov.b32   %f1030, %r403;\n"
    "  mul.f32   %f1031, %f1455, %f1030;\n"
    "  fma.rn.f32   %f425, %f1454, %f386, %f1031;\n"
    "  mov.b32   %r404, %f387;\n"
    "  shfl.sync.bfly.b32   %r405|%p120, %r404, %r369, %r368, %r370;\n"
    "  mov.b32   %f1032, %r405;\n"
    "  mul.f32   %f1033, %f1455, %f1032;\n"
    "  fma.rn.f32   %f426, %f1454, %f387, %f1033;\n"
    "  mov.b32   %r406, %f388;\n"
    "  shfl.sync.bfly.b32   %r407|%p121, %r406, %r369, %r368, %r370;\n"
    "  mov.b32   %f1034, %r407;\n"
    "  mul.f32   %f1035, %f1455, %f1034;\n"
    "  fma.rn.f32   %f427, %f1454, %f388, %f1035;\n"
    "  mov.b32   %r408, %f389;\n"
    "  shfl.sync.bfly.b32   %r409|%p122, %r408, %r369, %r368, %r370;\n"
    "  mov.b32   %f1036, %r409;\n"
    "  mul.f32   %f1037, %f1455, %f1036;\n"
    "  fma.rn.f32   %f428, %f1454, %f389, %f1037;\n"
    "  mov.b32   %r410, %f390;\n"
    "  shfl.sync.bfly.b32   %r411|%p123, %r410, %r369, %r368, %r370;\n"
    "  mov.b32   %f1038, %r411;\n"
    "  mul.f32   %f1039, %f1455, %f1038;\n"
    "  fma.rn.f32   %f429, %f1454, %f390, %f1039;\n"
    "  mov.b32   %r412, %f391;\n"
    "  shfl.sync.bfly.b32   %r413|%p124, %r412, %r369, %r368, %r370;\n"
    "  mov.b32   %f1040, %r413;\n"
    "  mul.f32   %f1041, %f1455, %f1040;\n"
    "  fma.rn.f32   %f430, %f1454, %f391, %f1041;\n"
    "  mov.b32   %r414, %f392;\n"
    "  shfl.sync.bfly.b32   %r415|%p125, %r414, %r369, %r368, %r370;\n"
    "  mov.b32   %f1042, %r415;\n"
    "  mul.f32   %f1043, %f1455, %f1042;\n"
    "  fma.rn.f32   %f431, %f1454, %f392, %f1043;\n"
    "  mov.b32   %r416, %f393;\n"
    "  shfl.sync.bfly.b32   %r417|%p126, %r416, %r369, %r368, %r370;\n"
    "  mov.b32   %f1044, %r417;\n"
    "  mul.f32   %f1045, %f1455, %f1044;\n"
    "  fma.rn.f32   %f432, %f1454, %f393, %f1045;\n"
    "  mov.b32   %r418, %f394;\n"
    "  shfl.sync.bfly.b32   %r419|%p127, %r418, %r369, %r368, %r370;\n"
    "  mov.b32   %f1046, %r419;\n"
    "  mul.f32   %f1047, %f1455, %f1046;\n"
    "  fma.rn.f32   %f433, %f1454, %f394, %f1047;\n"
    "  mov.b32   %r420, %f395;\n"
    "  shfl.sync.bfly.b32   %r421|%p128, %r420, %r369, %r368, %r370;\n"
    "  mov.b32   %f1048, %r421;\n"
    "  mul.f32   %f1049, %f1455, %f1048;\n"
    "  fma.rn.f32   %f434, %f1454, %f395, %f1049;\n"
    "  mov.b32   %r422, %f396;\n"
    "  shfl.sync.bfly.b32   %r423|%p129, %r422, %r369, %r368, %r370;\n"
    "  mov.b32   %f1050, %r423;\n"
    "  mul.f32   %f1051, %f1455, %f1050;\n"
    "  fma.rn.f32   %f435, %f1454, %f396, %f1051;\n"
    "  mov.b32   %r424, %f397;\n"
    "  shfl.sync.bfly.b32   %r425|%p130, %r424, %r369, %r368, %r370;\n"
    "  mov.b32   %f1052, %r425;\n"
    "  mul.f32   %f1053, %f1455, %f1052;\n"
    "  fma.rn.f32   %f436, %f1454, %f397, %f1053;\n"
    "  mov.b32   %r426, %f398;\n"
    "  shfl.sync.bfly.b32   %r427|%p131, %r426, %r369, %r368, %r370;\n"
    "  mov.b32   %f1054, %r427;\n"
    "  mul.f32   %f1055, %f1455, %f1054;\n"
    "  fma.rn.f32   %f437, %f1454, %f398, %f1055;\n"
    "  mov.b32   %r428, %f399;\n"
    "  shfl.sync.bfly.b32   %r429|%p132, %r428, %r369, %r368, %r370;\n"
    "  mov.b32   %f1056, %r429;\n"
    "  mul.f32   %f1057, %f1455, %f1056;\n"
    "  fma.rn.f32   %f438, %f1454, %f399, %f1057;\n"
    "  mov.b32   %r430, %f400;\n"
    "  shfl.sync.bfly.b32   %r431|%p133, %r430, %r369, %r368, %r370;\n"
    "  mov.b32   %f1058, %r431;\n"
    "  mul.f32   %f1059, %f1455, %f1058;\n"
    "  fma.rn.f32   %f439, %f1454, %f400, %f1059;\n"
    "  mov.b32   %r432, %f401;\n"
    "  shfl.sync.bfly.b32   %r433|%p134, %r432, %r369, %r368, %r370;\n"
    "  mov.b32   %f1060, %r433;\n"
    "  mul.f32   %f1061, %f1455, %f1060;\n"
    "  fma.rn.f32   %f440, %f1454, %f401, %f1061;\n"
    "  mov.b32   %f1062, %r74;\n"
    "  mul.f32   %f1063, %f1455, %f1062;\n"
    "  fma.rn.f32   %f441, %f402, %f1454, %f1063;\n"
    "  mov.b32   %r434, %f891;\n"
    "  mov.u32   %r435, 4;\n"
    "  shfl.sync.bfly.b32   %r436|%p135, %r434, %r435, %r368, %r370;\n"
    "  mov.b32   %f996, %r436;\n"
    "  mov.b32   %r437, %f441;\n"
    "  shfl.sync.bfly.b32   %r75|%p3, %r437, %r435, %r368, %r370;\n"
    "  max.NaN.f32 %f994, %f891, %f996;\n"
    "  setp.eq.f32   %p136, %f891, 0fFF800000;\n"
    "  @%p136 bra   $L__BB21_101;\n"
    "  sub.f32   %f1064, %f891, %f994;\n"
    "  mov.f32   %f1065, 0f3F000000;\n"
    "  mov.f32   %f1066, 0f3BBB989D;\n"
    "  fma.rn.f32   %f1067, %f1064, %f1066, %f1065;\n"
    "  cvt.sat.f32.f32   %f1068, %f1067;\n"
    "  mov.f32   %f1069, 0f4B400001;\n"
    "  mov.f32   %f1070, 0f437C0000;\n"
    "  fma.rm.f32   %f1071, %f1068, %f1070, %f1069;\n"
    "  add.f32   %f1072, %f1071, 0fCB40007F;\n"
    "  neg.f32   %f1073, %f1072;\n"
    "  mov.f32   %f1074, 0f3FB8AA3B;\n"
    "  fma.rn.f32   %f1075, %f1064, %f1074, %f1073;\n"
    "  mov.f32   %f1076, 0f32A57060;\n"
    "  fma.rn.f32   %f1077, %f1064, %f1076, %f1075;\n"
    "  mov.b32   %r438, %f1071;\n"
    "  shl.b32   %r439, %r438, 23;\n"
    "  mov.b32   %f1078, %r439;\n"
    "  ex2.approx.ftz.f32   %f1079, %f1077;\n"
    "  mul.f32   %f1456, %f1079, %f1078;\n"
    "$L__BB21_101:\n"
    "  setp.eq.f32   %p137, %f996, 0fFF800000;\n"
    "  mov.f32   %f1458, 0f00000000;\n"
    "  mov.f32   %f1457, %f1458;\n"
    "  @%p137 bra   $L__BB21_103;\n"
    "  sub.f32   %f1081, %f996, %f994;\n"
    "  mov.f32   %f1082, 0f3F000000;\n"
    "  mov.f32   %f1083, 0f3BBB989D;\n"
    "  fma.rn.f32   %f1084, %f1081, %f1083, %f1082;\n"
    "  cvt.sat.f32.f32   %f1085, %f1084;\n"
    "  mov.f32   %f1086, 0f4B400001;\n"
    "  mov.f32   %f1087, 0f437C0000;\n"
    "  fma.rm.f32   %f1088, %f1085, %f1087, %f1086;\n"
    "  add.f32   %f1089, %f1088, 0fCB40007F;\n"
    "  neg.f32   %f1090, %f1089;\n"
    "  mov.f32   %f1091, 0f3FB8AA3B;\n"
    "  fma.rn.f32   %f1092, %f1081, %f1091, %f1090;\n"
    "  mov.f32   %f1093, 0f32A57060;\n"
    "  fma.rn.f32   %f1094, %f1081, %f1093, %f1092;\n"
    "  mov.b32   %r440, %f1088;\n"
    "  shl.b32   %r441, %r440, 23;\n"
    "  mov.b32   %f1095, %r441;\n"
    "  ex2.approx.ftz.f32   %f1096, %f1094;\n"
    "  mul.f32   %f1457, %f1096, %f1095;\n"
    "$L__BB21_103:\n"
    "  add.s32   %r446, %r2, %r4;\n"
    "  setp.ge.s32   %p138, %r446, %r77;\n"
    "  mov.b32   %r447, %f409;\n"
    "  mov.u32   %r448, 31;\n"
    "  mov.u32   %r449, 4;\n"
    "  mov.u32   %r450, -1;\n"
    "  shfl.sync.bfly.b32   %r451|%p139, %r447, %r449, %r448, %r450;\n"
    "  mov.b32   %f1098, %r451;\n"
    "  mul.f32   %f1099, %f1457, %f1098;\n"
    "  fma.rn.f32   %f448, %f1456, %f409, %f1099;\n"
    "  mov.b32   %r452, %f410;\n"
    "  shfl.sync.bfly.b32   %r453|%p140, %r452, %r449, %r448, %r450;\n"
    "  mov.b32   %f1100, %r453;\n"
    "  mul.f32   %f1101, %f1457, %f1100;\n"
    "  fma.rn.f32   %f449, %f1456, %f410, %f1101;\n"
    "  mov.b32   %r454, %f411;\n"
    "  shfl.sync.bfly.b32   %r455|%p141, %r454, %r449, %r448, %r450;\n"
    "  mov.b32   %f1102, %r455;\n"
    "  mul.f32   %f1103, %f1457, %f1102;\n"
    "  fma.rn.f32   %f450, %f1456, %f411, %f1103;\n"
    "  mov.b32   %r456, %f412;\n"
    "  shfl.sync.bfly.b32   %r457|%p142, %r456, %r449, %r448, %r450;\n"
    "  mov.b32   %f1104, %r457;\n"
    "  mul.f32   %f1105, %f1457, %f1104;\n"
    "  fma.rn.f32   %f451, %f1456, %f412, %f1105;\n"
    "  mov.b32   %r458, %f413;\n"
    "  shfl.sync.bfly.b32   %r459|%p143, %r458, %r449, %r448, %r450;\n"
    "  mov.b32   %f1106, %r459;\n"
    "  mul.f32   %f1107, %f1457, %f1106;\n"
    "  fma.rn.f32   %f452, %f1456, %f413, %f1107;\n"
    "  mov.b32   %r460, %f414;\n"
    "  shfl.sync.bfly.b32   %r461|%p144, %r460, %r449, %r448, %r450;\n"
    "  mov.b32   %f1108, %r461;\n"
    "  mul.f32   %f1109, %f1457, %f1108;\n"
    "  fma.rn.f32   %f453, %f1456, %f414, %f1109;\n"
    "  mov.b32   %r462, %f415;\n"
    "  shfl.sync.bfly.b32   %r463|%p145, %r462, %r449, %r448, %r450;\n"
    "  mov.b32   %f1110, %r463;\n"
    "  mul.f32   %f1111, %f1457, %f1110;\n"
    "  fma.rn.f32   %f454, %f1456, %f415, %f1111;\n"
    "  mov.b32   %r464, %f416;\n"
    "  shfl.sync.bfly.b32   %r465|%p146, %r464, %r449, %r448, %r450;\n"
    "  mov.b32   %f1112, %r465;\n"
    "  mul.f32   %f1113, %f1457, %f1112;\n"
    "  fma.rn.f32   %f455, %f1456, %f416, %f1113;\n"
    "  mov.b32   %r466, %f417;\n"
    "  shfl.sync.bfly.b32   %r467|%p147, %r466, %r449, %r448, %r450;\n"
    "  mov.b32   %f1114, %r467;\n"
    "  mul.f32   %f1115, %f1457, %f1114;\n"
    "  fma.rn.f32   %f456, %f1456, %f417, %f1115;\n"
    "  mov.b32   %r468, %f418;\n"
    "  shfl.sync.bfly.b32   %r469|%p148, %r468, %r449, %r448, %r450;\n"
    "  mov.b32   %f1116, %r469;\n"
    "  mul.f32   %f1117, %f1457, %f1116;\n"
    "  fma.rn.f32   %f457, %f1456, %f418, %f1117;\n"
    "  mov.b32   %r470, %f419;\n"
    "  shfl.sync.bfly.b32   %r471|%p149, %r470, %r449, %r448, %r450;\n"
    "  mov.b32   %f1118, %r471;\n"
    "  mul.f32   %f1119, %f1457, %f1118;\n"
    "  fma.rn.f32   %f458, %f1456, %f419, %f1119;\n"
    "  mov.b32   %r472, %f420;\n"
    "  shfl.sync.bfly.b32   %r473|%p150, %r472, %r449, %r448, %r450;\n"
    "  mov.b32   %f1120, %r473;\n"
    "  mul.f32   %f1121, %f1457, %f1120;\n"
    "  fma.rn.f32   %f459, %f1456, %f420, %f1121;\n"
    "  mov.b32   %r474, %f421;\n"
    "  shfl.sync.bfly.b32   %r475|%p151, %r474, %r449, %r448, %r450;\n"
    "  mov.b32   %f1122, %r475;\n"
    "  mul.f32   %f1123, %f1457, %f1122;\n"
    "  fma.rn.f32   %f460, %f1456, %f421, %f1123;\n"
    "  mov.b32   %r476, %f422;\n"
    "  shfl.sync.bfly.b32   %r477|%p152, %r476, %r449, %r448, %r450;\n"
    "  mov.b32   %f1124, %r477;\n"
    "  mul.f32   %f1125, %f1457, %f1124;\n"
    "  fma.rn.f32   %f461, %f1456, %f422, %f1125;\n"
    "  mov.b32   %r478, %f423;\n"
    "  shfl.sync.bfly.b32   %r479|%p153, %r478, %r449, %r448, %r450;\n"
    "  mov.b32   %f1126, %r479;\n"
    "  mul.f32   %f1127, %f1457, %f1126;\n"
    "  fma.rn.f32   %f462, %f1456, %f423, %f1127;\n"
    "  mov.b32   %r480, %f424;\n"
    "  shfl.sync.bfly.b32   %r481|%p154, %r480, %r449, %r448, %r450;\n"
    "  mov.b32   %f1128, %r481;\n"
    "  mul.f32   %f1129, %f1457, %f1128;\n"
    "  fma.rn.f32   %f463, %f1456, %f424, %f1129;\n"
    "  mov.b32   %r482, %f425;\n"
    "  shfl.sync.bfly.b32   %r483|%p155, %r482, %r449, %r448, %r450;\n"
    "  mov.b32   %f1130, %r483;\n"
    "  mul.f32   %f1131, %f1457, %f1130;\n"
    "  fma.rn.f32   %f464, %f1456, %f425, %f1131;\n"
    "  mov.b32   %r484, %f426;\n"
    "  shfl.sync.bfly.b32   %r485|%p156, %r484, %r449, %r448, %r450;\n"
    "  mov.b32   %f1132, %r485;\n"
    "  mul.f32   %f1133, %f1457, %f1132;\n"
    "  fma.rn.f32   %f465, %f1456, %f426, %f1133;\n"
    "  mov.b32   %r486, %f427;\n"
    "  shfl.sync.bfly.b32   %r487|%p157, %r486, %r449, %r448, %r450;\n"
    "  mov.b32   %f1134, %r487;\n"
    "  mul.f32   %f1135, %f1457, %f1134;\n"
    "  fma.rn.f32   %f466, %f1456, %f427, %f1135;\n"
    "  mov.b32   %r488, %f428;\n"
    "  shfl.sync.bfly.b32   %r489|%p158, %r488, %r449, %r448, %r450;\n"
    "  mov.b32   %f1136, %r489;\n"
    "  mul.f32   %f1137, %f1457, %f1136;\n"
    "  fma.rn.f32   %f467, %f1456, %f428, %f1137;\n"
    "  mov.b32   %r490, %f429;\n"
    "  shfl.sync.bfly.b32   %r491|%p159, %r490, %r449, %r448, %r450;\n"
    "  mov.b32   %f1138, %r491;\n"
    "  mul.f32   %f1139, %f1457, %f1138;\n"
    "  fma.rn.f32   %f468, %f1456, %f429, %f1139;\n"
    "  mov.b32   %r492, %f430;\n"
    "  shfl.sync.bfly.b32   %r493|%p160, %r492, %r449, %r448, %r450;\n"
    "  mov.b32   %f1140, %r493;\n"
    "  mul.f32   %f1141, %f1457, %f1140;\n"
    "  fma.rn.f32   %f469, %f1456, %f430, %f1141;\n"
    "  mov.b32   %r494, %f431;\n"
    "  shfl.sync.bfly.b32   %r495|%p161, %r494, %r449, %r448, %r450;\n"
    "  mov.b32   %f1142, %r495;\n"
    "  mul.f32   %f1143, %f1457, %f1142;\n"
    "  fma.rn.f32   %f470, %f1456, %f431, %f1143;\n"
    "  mov.b32   %r496, %f432;\n"
    "  shfl.sync.bfly.b32   %r497|%p162, %r496, %r449, %r448, %r450;\n"
    "  mov.b32   %f1144, %r497;\n"
    "  mul.f32   %f1145, %f1457, %f1144;\n"
    "  fma.rn.f32   %f471, %f1456, %f432, %f1145;\n"
    "  mov.b32   %r498, %f433;\n"
    "  shfl.sync.bfly.b32   %r499|%p163, %r498, %r449, %r448, %r450;\n"
    "  mov.b32   %f1146, %r499;\n"
    "  mul.f32   %f1147, %f1457, %f1146;\n"
    "  fma.rn.f32   %f472, %f1456, %f433, %f1147;\n"
    "  mov.b32   %r500, %f434;\n"
    "  shfl.sync.bfly.b32   %r501|%p164, %r500, %r449, %r448, %r450;\n"
    "  mov.b32   %f1148, %r501;\n"
    "  mul.f32   %f1149, %f1457, %f1148;\n"
    "  fma.rn.f32   %f473, %f1456, %f434, %f1149;\n"
    "  mov.b32   %r502, %f435;\n"
    "  shfl.sync.bfly.b32   %r503|%p165, %r502, %r449, %r448, %r450;\n"
    "  mov.b32   %f1150, %r503;\n"
    "  mul.f32   %f1151, %f1457, %f1150;\n"
    "  fma.rn.f32   %f474, %f1456, %f435, %f1151;\n"
    "  mov.b32   %r504, %f436;\n"
    "  shfl.sync.bfly.b32   %r505|%p166, %r504, %r449, %r448, %r450;\n"
    "  mov.b32   %f1152, %r505;\n"
    "  mul.f32   %f1153, %f1457, %f1152;\n"
    "  fma.rn.f32   %f475, %f1456, %f436, %f1153;\n"
    "  mov.b32   %r506, %f437;\n"
    "  shfl.sync.bfly.b32   %r507|%p167, %r506, %r449, %r448, %r450;\n"
    "  mov.b32   %f1154, %r507;\n"
    "  mul.f32   %f1155, %f1457, %f1154;\n"
    "  fma.rn.f32   %f476, %f1456, %f437, %f1155;\n"
    "  mov.b32   %r508, %f438;\n"
    "  shfl.sync.bfly.b32   %r509|%p168, %r508, %r449, %r448, %r450;\n"
    "  mov.b32   %f1156, %r509;\n"
    "  mul.f32   %f1157, %f1457, %f1156;\n"
    "  fma.rn.f32   %f477, %f1456, %f438, %f1157;\n"
    "  mov.b32   %r510, %f439;\n"
    "  shfl.sync.bfly.b32   %r511|%p169, %r510, %r449, %r448, %r450;\n"
    "  mov.b32   %f1158, %r511;\n"
    "  mul.f32   %f1159, %f1457, %f1158;\n"
    "  fma.rn.f32   %f478, %f1456, %f439, %f1159;\n"
    "  mov.b32   %r512, %f440;\n"
    "  shfl.sync.bfly.b32   %r513|%p170, %r512, %r449, %r448, %r450;\n"
    "  mov.b32   %f1160, %r513;\n"
    "  mul.f32   %f1161, %f1457, %f1160;\n"
    "  fma.rn.f32   %f479, %f1456, %f440, %f1161;\n"
    "  mov.b32   %f1162, %r75;\n"
    "  mul.f32   %f1163, %f1457, %f1162;\n"
    "  fma.rn.f32   %f480, %f441, %f1456, %f1163;\n"
    "  bar.sync   0;\n"
    "  setp.eq.f32   %p171, %f480, 0f00000000;\n"
    "  or.pred    %p172, %p138, %p171;\n"
    "  @%p172 bra   $L__BB21_105;\n"
    "  rcp.rn.f32   %f1458, %f480;\n"
    "$L__BB21_105:\n"
    "  setp.ne.s32   %p173, %r5, 0;\n"
    "  @%p173 bra   $L__BB21_107;\n"
    "  mov.u64   %rd361, _ZZ17alien_xf_attn_fwdE2rs;\n"
    "  mul.f32   %f1164, %f1458, %f451;\n"
    "  mul.f32   %f1165, %f1458, %f450;\n"
    "  mul.f32   %f1166, %f1458, %f449;\n"
    "  mul.f32   %f1167, %f1458, %f448;\n"
    "  mul.lo.s32   %r516, %r4, 36;\n"
    "  mul.wide.s32   %rd312, %r516, 4;\n"
    "  add.s64   %rd314, %rd361, %rd312;\n"
    "  st.shared.v4.f32   [%rd314], {%f1167, %f1166, %f1165, %f1164};\n"
    "$L__BB21_107:\n"
    "  setp.ne.s32   %p174, %r5, 1;\n"
    "  @%p174 bra   $L__BB21_109;\n"
    "  mov.u64   %rd360, _ZZ17alien_xf_attn_fwdE2rs;\n"
    "  mul.f32   %f1168, %f1458, %f455;\n"
    "  mul.f32   %f1169, %f1458, %f454;\n"
    "  mul.f32   %f1170, %f1458, %f453;\n"
    "  mul.f32   %f1171, %f1458, %f452;\n"
    "  mul.lo.s32   %r519, %r4, 36;\n"
    "  mul.wide.s32   %rd315, %r519, 4;\n"
    "  add.s64   %rd317, %rd360, %rd315;\n"
    "  st.shared.v4.f32   [%rd317+16], {%f1171, %f1170, %f1169, %f1168};\n"
    "$L__BB21_109:\n"
    "  setp.ne.s32   %p175, %r5, 2;\n"
    "  @%p175 bra   $L__BB21_111;\n"
    "  mov.u64   %rd359, _ZZ17alien_xf_attn_fwdE2rs;\n"
    "  mul.f32   %f1172, %f1458, %f459;\n"
    "  mul.f32   %f1173, %f1458, %f458;\n"
    "  mul.f32   %f1174, %f1458, %f457;\n"
    "  mul.f32   %f1175, %f1458, %f456;\n"
    "  mul.lo.s32   %r522, %r4, 36;\n"
    "  mul.wide.s32   %rd318, %r522, 4;\n"
    "  add.s64   %rd320, %rd359, %rd318;\n"
    "  st.shared.v4.f32   [%rd320+32], {%f1175, %f1174, %f1173, %f1172};\n"
    "$L__BB21_111:\n"
    "  setp.ne.s32   %p176, %r5, 3;\n"
    "  @%p176 bra   $L__BB21_113;\n"
    "  mov.u64   %rd358, _ZZ17alien_xf_attn_fwdE2rs;\n"
    "  mul.f32   %f1176, %f1458, %f463;\n"
    "  mul.f32   %f1177, %f1458, %f462;\n"
    "  mul.f32   %f1178, %f1458, %f461;\n"
    "  mul.f32   %f1179, %f1458, %f460;\n"
    "  mul.lo.s32   %r525, %r4, 36;\n"
    "  mul.wide.s32   %rd321, %r525, 4;\n"
    "  add.s64   %rd323, %rd358, %rd321;\n"
    "  st.shared.v4.f32   [%rd323+48], {%f1179, %f1178, %f1177, %f1176};\n"
    "$L__BB21_113:\n"
    "  setp.ne.s32   %p177, %r5, 4;\n"
    "  @%p177 bra   $L__BB21_115;\n"
    "  mov.u64   %rd357, _ZZ17alien_xf_attn_fwdE2rs;\n"
    "  mul.f32   %f1180, %f1458, %f467;\n"
    "  mul.f32   %f1181, %f1458, %f466;\n"
    "  mul.f32   %f1182, %f1458, %f465;\n"
    "  mul.f32   %f1183, %f1458, %f464;\n"
    "  mul.lo.s32   %r528, %r4, 36;\n"
    "  mul.wide.s32   %rd324, %r528, 4;\n"
    "  add.s64   %rd326, %rd357, %rd324;\n"
    "  st.shared.v4.f32   [%rd326+64], {%f1183, %f1182, %f1181, %f1180};\n"
    "$L__BB21_115:\n"
    "  setp.ne.s32   %p178, %r5, 5;\n"
    "  @%p178 bra   $L__BB21_117;\n"
    "  mov.u64   %rd356, _ZZ17alien_xf_attn_fwdE2rs;\n"
    "  mul.f32   %f1184, %f1458, %f471;\n"
    "  mul.f32   %f1185, %f1458, %f470;\n"
    "  mul.f32   %f1186, %f1458, %f469;\n"
    "  mul.f32   %f1187, %f1458, %f468;\n"
    "  mul.lo.s32   %r531, %r4, 36;\n"
    "  mul.wide.s32   %rd327, %r531, 4;\n"
    "  add.s64   %rd329, %rd356, %rd327;\n"
    "  st.shared.v4.f32   [%rd329+80], {%f1187, %f1186, %f1185, %f1184};\n"
    "$L__BB21_117:\n"
    "  setp.ne.s32   %p179, %r5, 6;\n"
    "  @%p179 bra   $L__BB21_119;\n"
    "  mov.u64   %rd355, _ZZ17alien_xf_attn_fwdE2rs;\n"
    "  mul.f32   %f1188, %f1458, %f475;\n"
    "  mul.f32   %f1189, %f1458, %f474;\n"
    "  mul.f32   %f1190, %f1458, %f473;\n"
    "  mul.f32   %f1191, %f1458, %f472;\n"
    "  mul.lo.s32   %r534, %r4, 36;\n"
    "  mul.wide.s32   %rd330, %r534, 4;\n"
    "  add.s64   %rd332, %rd355, %rd330;\n"
    "  st.shared.v4.f32   [%rd332+96], {%f1191, %f1190, %f1189, %f1188};\n"
    "$L__BB21_119:\n"
    "  setp.ne.s32   %p180, %r5, 7;\n"
    "  @%p180 bra   $L__BB21_121;\n"
    "  mov.u64   %rd354, _ZZ17alien_xf_attn_fwdE2rs;\n"
    "  mul.f32   %f1192, %f1458, %f479;\n"
    "  mul.f32   %f1193, %f1458, %f478;\n"
    "  mul.f32   %f1194, %f1458, %f477;\n"
    "  mul.f32   %f1195, %f1458, %f476;\n"
    "  mul.lo.s32   %r537, %r4, 36;\n"
    "  mul.wide.s32   %rd333, %r537, 4;\n"
    "  add.s64   %rd335, %rd354, %rd333;\n"
    "  st.shared.v4.f32   [%rd335+112], {%f1195, %f1194, %f1193, %f1192};\n"
    "$L__BB21_121:\n"
    "  or.pred    %p183, %p173, %p138;\n"
    "  @%p183 bra   $L__BB21_125;\n"
    "  setp.lt.f32   %p184, %f480, 0f00800000;\n"
    "  mul.f32   %f1196, %f480, 0f4B000000;\n"
    "  selp.f32   %f483, %f1196, %f480, %p184;\n"
    "  selp.f32   %f1197, 0fC1B80000, 0f00000000, %p184;\n"
    "  mov.b32   %r543, %f483;\n"
    "  add.s32   %r544, %r543, -1059760811;\n"
    "  and.b32    %r545, %r544, -8388608;\n"
    "  sub.s32   %r546, %r543, %r545;\n"
    "  mov.b32   %f1198, %r546;\n"
    "  cvt.rn.f32.s32   %f1199, %r545;\n"
    "  mov.f32   %f1200, 0f34000000;\n"
    "  fma.rn.f32   %f1201, %f1199, %f1200, %f1197;\n"
    "  add.f32   %f1202, %f1198, 0fBF800000;\n"
    "  mov.f32   %f1203, 0f3E1039F6;\n"
    "  mov.f32   %f1204, 0fBE055027;\n"
    "  fma.rn.f32   %f1205, %f1204, %f1202, %f1203;\n"
    "  mov.f32   %f1206, 0fBDF8CDCC;\n"
    "  fma.rn.f32   %f1207, %f1205, %f1202, %f1206;\n"
    "  mov.f32   %f1208, 0f3E0F2955;\n"
    "  fma.rn.f32   %f1209, %f1207, %f1202, %f1208;\n"
    "  mov.f32   %f1210, 0fBE2AD8B9;\n"
    "  fma.rn.f32   %f1211, %f1209, %f1202, %f1210;\n"
    "  mov.f32   %f1212, 0f3E4CED0B;\n"
    "  fma.rn.f32   %f1213, %f1211, %f1202, %f1212;\n"
    "  mov.f32   %f1214, 0fBE7FFF22;\n"
    "  fma.rn.f32   %f1215, %f1213, %f1202, %f1214;\n"
    "  mov.f32   %f1216, 0f3EAAAA78;\n"
    "  fma.rn.f32   %f1217, %f1215, %f1202, %f1216;\n"
    "  mov.f32   %f1218, 0fBF000000;\n"
    "  fma.rn.f32   %f1219, %f1217, %f1202, %f1218;\n"
    "  mul.f32   %f1220, %f1202, %f1219;\n"
    "  fma.rn.f32   %f1221, %f1220, %f1202, %f1202;\n"
    "  mov.f32   %f1222, 0f3F317218;\n"
    "  fma.rn.f32   %f1459, %f1201, %f1222, %f1221;\n"
    "  setp.lt.u32   %p185, %r543, 2139095040;\n"
    "  @%p185 bra   $L__BB21_124;\n"
    "  mov.f32   %f1223, 0f7F800000;\n"
    "  fma.rn.f32   %f1459, %f483, %f1223, %f1223;\n"
    "$L__BB21_124:\n"
    "  ld.param.u64   %rd349, [alien_xf_attn_fwd_param_4];\n"
    "  mov.u32   %r564, %ctaid.y;\n"
    "  mul.wide.s32   %rd348, %r77, %r564;\n"
    "  setp.eq.f32   %p186, %f483, 0f00000000;\n"
    "  selp.f32   %f1224, 0fFF800000, %f1459, %p186;\n"
    "  add.f32   %f1225, %f994, %f1224;\n"
    "  cvt.s64.s32   %rd336, %r446;\n"
    "  add.s64   %rd338, %rd348, %rd336;\n"
    "  cvta.to.global.u64   %rd339, %rd349;\n"
    "  shl.b64   %rd340, %rd338, 2;\n"
    "  add.s64   %rd341, %rd339, %rd340;\n"
    "  st.global.f32   [%rd341], %f1225;\n"
    "$L__BB21_125:\n"
    "  mov.u64   %rd353, _ZZ17alien_xf_attn_fwdE2rs;\n"
    "  ld.param.u64   %rd347, [alien_xf_attn_fwd_param_3];\n"
    "  ld.param.u32   %r563, [alien_xf_attn_fwd_param_5];\n"
    "  mov.u32   %r562, %ctaid.y;\n"
    "  bar.sync   0;\n"
    "  shr.u32   %r553, %r79, 3;\n"
    "  and.b32    %r554, %r553, 1;\n"
    "  div.s32   %r558, %r562, %r563;\n"
    "  mul.lo.s32   %r559, %r558, %r563;\n"
    "  sub.s32   %r560, %r562, %r559;\n"
    "  cvta.shared.u64   %rd345, %rd353;\n"
    "  {\n"
    "  .reg .b32 temp_param_reg;\n"
    "  .param .b64 param0;\n"
    "  st.param.b64   [param0+0], %rd345;\n"
    "  .param .b64 param1;\n"
    "  st.param.b64   [param1+0], %rd347;\n"
    "  .param .b64 param2;\n"
    "  st.param.b64   [param2+0], %rd4;\n"
    "  .param .b32 param3;\n"
    "  st.param.b32   [param3+0], %r2;\n"
    "  .param .b32 param4;\n"
    "  st.param.b32   [param4+0], %r77;\n"
    "  .param .b32 param5;\n"
    "  st.param.b32   [param5+0], 1;\n"
    "  .param .b32 param6;\n"
    "  st.param.b32   [param6+0], %r558;\n"
    "  .param .b32 param7;\n"
    "  st.param.b32   [param7+0], %r560;\n"
    "  .param .b32 param8;\n"
    "  st.param.b32   [param8+0], %r563;\n"
    "  .param .b32 param9;\n"
    "  st.param.b32   [param9+0], %r554;\n"
    "  call.uni \n"
    "  _Z12attn_unstagePKfPvxiiiiiiii, \n"
    "  (\n"
    "  param0, \n"
    "  param1, \n"
    "  param2, \n"
    "  param3, \n"
    "  param4, \n"
    "  param5, \n"
    "  param6, \n"
    "  param7, \n"
    "  param8, \n"
    "  param9\n"
    "  );\n"
    "  }\n"
    "  ret;\n"
    "}\n"
    ".visible .entry alien_xf_attn_bwd_dq(\n"
    ".param .u64 alien_xf_attn_bwd_dq_param_0,\n"
    ".param .u64 alien_xf_attn_bwd_dq_param_1,\n"
    ".param .u64 alien_xf_attn_bwd_dq_param_2,\n"
    ".param .u64 alien_xf_attn_bwd_dq_param_3,\n"
    ".param .u64 alien_xf_attn_bwd_dq_param_4,\n"
    ".param .u64 alien_xf_attn_bwd_dq_param_5,\n"
    ".param .u64 alien_xf_attn_bwd_dq_param_6,\n"
    ".param .u64 alien_xf_attn_bwd_dq_param_7,\n"
    ".param .u32 alien_xf_attn_bwd_dq_param_8,\n"
    ".param .u32 alien_xf_attn_bwd_dq_param_9,\n"
    ".param .f32 alien_xf_attn_bwd_dq_param_10,\n"
    ".param .u32 alien_xf_attn_bwd_dq_param_11,\n"
    ".param .u32 alien_xf_attn_bwd_dq_param_12\n"
    ")\n"
    "{\n"
    ".reg .pred \t%p<190>;\n"
    ".reg .f32 \t%f<1348>;\n"
    ".reg .b32 \t%r<591>;\n"
    ".reg .b64 \t%rd<538>;\n"
    ".shared .align 16 .b8 _ZZ20alien_xf_attn_bwd_dqE2ks[9216];\n"
    ".shared .align 16 .b8 _ZZ20alien_xf_attn_bwd_dqE2vs[9216];\n"
    ".shared .align 16 .b8 _ZZ20alien_xf_attn_bwd_dqE2rs[4608];\n"
    "  ld.param.u64 \t%rd22, [alien_xf_attn_bwd_dq_param_0];\n"
    "  ld.param.u64 \t%rd23, [alien_xf_attn_bwd_dq_param_1];\n"
    "  ld.param.u64 \t%rd24, [alien_xf_attn_bwd_dq_param_2];\n"
    "  ld.param.u64 \t%rd25, [alien_xf_attn_bwd_dq_param_3];\n"
    "  ld.param.u64 \t%rd26, [alien_xf_attn_bwd_dq_param_4];\n"
    "  ld.param.u64 \t%rd19, [alien_xf_attn_bwd_dq_param_5];\n"
    "  ld.param.u64 \t%rd20, [alien_xf_attn_bwd_dq_param_6];\n"
    "  ld.param.u32 \t%r84, [alien_xf_attn_bwd_dq_param_8];\n"
    "  ld.param.u32 \t%r85, [alien_xf_attn_bwd_dq_param_9];\n"
    "  ld.param.f32 \t%f455, [alien_xf_attn_bwd_dq_param_10];\n"
    "  ld.param.u32 \t%r86, [alien_xf_attn_bwd_dq_param_11];\n"
    "  ld.param.u32 \t%r87, [alien_xf_attn_bwd_dq_param_12];\n"
    "  cvta.to.global.u64 \t%rd1, %rd26;\n"
    "  cvta.to.global.u64 \t%rd2, %rd25;\n"
    "  cvta.to.global.u64 \t%rd3, %rd22;\n"
    "  cvta.to.global.u64 \t%rd4, %rd23;\n"
    "  cvta.to.global.u64 \t%rd5, %rd24;\n"
    "  mov.u32 \t%r88, %ctaid.y;\n"
    "  div.s32 \t%r1, %r88, %r84;\n"
    "  mul.lo.s32 \t%r89, %r1, %r84;\n"
    "  sub.s32 \t%r90, %r88, %r89;\n"
    "  mov.u32 \t%r91, %ctaid.x;\n"
    "  shl.b32 \t%r2, %r91, 5;\n"
    "  mov.u32 \t%r3, %tid.x;\n"
    "  mul.wide.s32 \t%rd27, %r85, %r88;\n"
    "  shl.b64 \t%rd6, %rd27, 5;\n"
    "  mul.wide.s32 \t%rd7, %r1, %r85;\n"
    "  cvt.s64.s32 \t%rd8, %r84;\n"
    "  cvt.s64.s32 \t%rd9, %r90;\n"
    "  and.b32  \t%r92, %r87, 16;\n"
    "  setp.eq.s32 \t%p1, %r92, 0;\n"
    "  shr.s32 \t%r93, %r3, 31;\n"
    "  shr.u32 \t%r94, %r93, 27;\n"
    "  add.s32 \t%r95, %r3, %r94;\n"
    "  shr.s32 \t%r4, %r95, 5;\n"
    "  add.s32 \t%r5, %r4, %r2;\n"
    "  @%p1 bra \t$L__BB22_9;\n"
    "  bra.uni \t$L__BB22_1;\n"
    "$L__BB22_9:\n"
    "  setp.ge.s32 \t%p6, %r5, %r85;\n"
    "  mov.f32 \t%f1120, 0f00000000;\n"
    "  mov.f32 \t%f1119, %f1120;\n"
    "  @%p6 bra \t$L__BB22_11;\n"
    "  cvt.s64.s32 \t%rd64, %r5;\n"
    "  add.s64 \t%rd65, %rd7, %rd64;\n"
    "  mul.lo.s64 \t%rd66, %rd65, %rd8;\n"
    "  and.b32  \t%r139, %r95, -32;\n"
    "  sub.s32 \t%r140, %r3, %r139;\n"
    "  cvt.s64.s32 \t%rd67, %r140;\n"
    "  add.s64 \t%rd68, %rd66, %rd9;\n"
    "  shl.b64 \t%rd69, %rd68, 5;\n"
    "  add.s64 \t%rd70, %rd69, %rd67;\n"
    "  shl.b64 \t%rd71, %rd70, 2;\n"
    "  add.s64 \t%rd72, %rd1, %rd71;\n"
    "  ld.global.f32 \t%f1119, [%rd72];\n"
    "$L__BB22_11:\n"
    "  add.s32 \t%r12, %r3, 256;\n"
    "  shr.s32 \t%r141, %r12, 31;\n"
    "  shr.u32 \t%r142, %r141, 27;\n"
    "  add.s32 \t%r143, %r12, %r142;\n"
    "  shr.s32 \t%r144, %r143, 5;\n"
    "  add.s32 \t%r13, %r144, %r2;\n"
    "  setp.ge.s32 \t%p7, %r13, %r85;\n"
    "  @%p7 bra \t$L__BB22_13;\n"
    "  cvt.s64.s32 \t%rd73, %r13;\n"
    "  add.s64 \t%rd74, %rd7, %rd73;\n"
    "  mul.lo.s64 \t%rd75, %rd74, %rd8;\n"
    "  and.b32  \t%r148, %r143, -32;\n"
    "  sub.s32 \t%r149, %r12, %r148;\n"
    "  cvt.s64.s32 \t%rd76, %r149;\n"
    "  add.s64 \t%rd77, %rd75, %rd9;\n"
    "  shl.b64 \t%rd78, %rd77, 5;\n"
    "  add.s64 \t%rd79, %rd78, %rd76;\n"
    "  shl.b64 \t%rd80, %rd79, 2;\n"
    "  add.s64 \t%rd81, %rd1, %rd80;\n"
    "  ld.global.f32 \t%f1120, [%rd81];\n"
    "$L__BB22_13:\n"
    "  add.s32 \t%r14, %r3, 512;\n"
    "  shr.s32 \t%r150, %r14, 31;\n"
    "  shr.u32 \t%r151, %r150, 27;\n"
    "  add.s32 \t%r152, %r14, %r151;\n"
    "  shr.s32 \t%r153, %r152, 5;\n"
    "  add.s32 \t%r15, %r153, %r2;\n"
    "  setp.ge.s32 \t%p8, %r15, %r85;\n"
    "  mov.f32 \t%f1122, 0f00000000;\n"
    "  mov.f32 \t%f1121, %f1122;\n"
    "  @%p8 bra \t$L__BB22_15;\n"
    "  cvt.s64.s32 \t%rd82, %r15;\n"
    "  add.s64 \t%rd83, %rd7, %rd82;\n"
    "  mul.lo.s64 \t%rd84, %rd83, %rd8;\n"
    "  and.b32  \t%r157, %r152, -32;\n"
    "  sub.s32 \t%r158, %r14, %r157;\n"
    "  cvt.s64.s32 \t%rd85, %r158;\n"
    "  add.s64 \t%rd86, %rd84, %rd9;\n"
    "  shl.b64 \t%rd87, %rd86, 5;\n"
    "  add.s64 \t%rd88, %rd87, %rd85;\n"
    "  shl.b64 \t%rd89, %rd88, 2;\n"
    "  add.s64 \t%rd90, %rd1, %rd89;\n"
    "  ld.global.f32 \t%f1121, [%rd90];\n"
    "$L__BB22_15:\n"
    "  add.s32 \t%r16, %r3, 768;\n"
    "  shr.s32 \t%r159, %r16, 31;\n"
    "  shr.u32 \t%r160, %r159, 27;\n"
    "  add.s32 \t%r161, %r16, %r160;\n"
    "  shr.s32 \t%r162, %r161, 5;\n"
    "  add.s32 \t%r17, %r162, %r2;\n"
    "  setp.ge.s32 \t%p9, %r17, %r85;\n"
    "  @%p9 bra \t$L__BB22_17;\n"
    "  cvt.s64.s32 \t%rd91, %r17;\n"
    "  add.s64 \t%rd92, %rd7, %rd91;\n"
    "  mul.lo.s64 \t%rd93, %rd92, %rd8;\n"
    "  and.b32  \t%r166, %r161, -32;\n"
    "  sub.s32 \t%r167, %r16, %r166;\n"
    "  cvt.s64.s32 \t%rd94, %r167;\n"
    "  add.s64 \t%rd95, %rd93, %rd9;\n"
    "  shl.b64 \t%rd96, %rd95, 5;\n"
    "  add.s64 \t%rd97, %rd96, %rd94;\n"
    "  shl.b64 \t%rd98, %rd97, 2;\n"
    "  add.s64 \t%rd99, %rd1, %rd98;\n"
    "  ld.global.f32 \t%f1122, [%rd99];\n"
    "  bra.uni \t$L__BB22_17;\n"
    "$L__BB22_1:\n"
    "  setp.ge.s32 \t%p2, %r5, %r85;\n"
    "  mov.f32 \t%f1120, 0f00000000;\n"
    "  mov.f32 \t%f1119, %f1120;\n"
    "  @%p2 bra \t$L__BB22_3;\n"
    "  cvt.s64.s32 \t%rd28, %r5;\n"
    "  add.s64 \t%rd29, %rd7, %rd28;\n"
    "  mul.lo.s64 \t%rd30, %rd29, %rd8;\n"
    "  and.b32  \t%r99, %r95, -32;\n"
    "  sub.s32 \t%r100, %r3, %r99;\n"
    "  cvt.s64.s32 \t%rd31, %r100;\n"
    "  add.s64 \t%rd32, %rd30, %rd9;\n"
    "  shl.b64 \t%rd33, %rd32, 5;\n"
    "  add.s64 \t%rd34, %rd33, %rd31;\n"
    "  shl.b64 \t%rd35, %rd34, 1;\n"
    "  add.s64 \t%rd36, %rd1, %rd35;\n"
    "  ld.global.u16 \t%r101, [%rd36];\n"
    "  shl.b32 \t%r102, %r101, 16;\n"
    "  mov.b32 \t%f1119, %r102;\n"
    "$L__BB22_3:\n"
    "  add.s32 \t%r6, %r3, 256;\n"
    "  shr.s32 \t%r103, %r6, 31;\n"
    "  shr.u32 \t%r104, %r103, 27;\n"
    "  add.s32 \t%r105, %r6, %r104;\n"
    "  shr.s32 \t%r106, %r105, 5;\n"
    "  add.s32 \t%r7, %r106, %r2;\n"
    "  setp.ge.s32 \t%p3, %r7, %r85;\n"
    "  @%p3 bra \t$L__BB22_5;\n"
    "  cvt.s64.s32 \t%rd37, %r7;\n"
    "  add.s64 \t%rd38, %rd7, %rd37;\n"
    "  mul.lo.s64 \t%rd39, %rd38, %rd8;\n"
    "  and.b32  \t%r110, %r105, -32;\n"
    "  sub.s32 \t%r111, %r6, %r110;\n"
    "  cvt.s64.s32 \t%rd40, %r111;\n"
    "  add.s64 \t%rd41, %rd39, %rd9;\n"
    "  shl.b64 \t%rd42, %rd41, 5;\n"
    "  add.s64 \t%rd43, %rd42, %rd40;\n"
    "  shl.b64 \t%rd44, %rd43, 1;\n"
    "  add.s64 \t%rd45, %rd1, %rd44;\n"
    "  ld.global.u16 \t%r112, [%rd45];\n"
    "  shl.b32 \t%r113, %r112, 16;\n"
    "  mov.b32 \t%f1120, %r113;\n"
    "$L__BB22_5:\n"
    "  add.s32 \t%r8, %r3, 512;\n"
    "  shr.s32 \t%r114, %r8, 31;\n"
    "  shr.u32 \t%r115, %r114, 27;\n"
    "  add.s32 \t%r116, %r8, %r115;\n"
    "  shr.s32 \t%r117, %r116, 5;\n"
    "  add.s32 \t%r9, %r117, %r2;\n"
    "  setp.ge.s32 \t%p4, %r9, %r85;\n"
    "  mov.f32 \t%f1122, 0f00000000;\n"
    "  mov.f32 \t%f1121, %f1122;\n"
    "  @%p4 bra \t$L__BB22_7;\n"
    "  cvt.s64.s32 \t%rd46, %r9;\n"
    "  add.s64 \t%rd47, %rd7, %rd46;\n"
    "  mul.lo.s64 \t%rd48, %rd47, %rd8;\n"
    "  and.b32  \t%r121, %r116, -32;\n"
    "  sub.s32 \t%r122, %r8, %r121;\n"
    "  cvt.s64.s32 \t%rd49, %r122;\n"
    "  add.s64 \t%rd50, %rd48, %rd9;\n"
    "  shl.b64 \t%rd51, %rd50, 5;\n"
    "  add.s64 \t%rd52, %rd51, %rd49;\n"
    "  shl.b64 \t%rd53, %rd52, 1;\n"
    "  add.s64 \t%rd54, %rd1, %rd53;\n"
    "  ld.global.u16 \t%r123, [%rd54];\n"
    "  shl.b32 \t%r124, %r123, 16;\n"
    "  mov.b32 \t%f1121, %r124;\n"
    "$L__BB22_7:\n"
    "  add.s32 \t%r10, %r3, 768;\n"
    "  shr.s32 \t%r125, %r10, 31;\n"
    "  shr.u32 \t%r126, %r125, 27;\n"
    "  add.s32 \t%r127, %r10, %r126;\n"
    "  shr.s32 \t%r128, %r127, 5;\n"
    "  add.s32 \t%r11, %r128, %r2;\n"
    "  setp.ge.s32 \t%p5, %r11, %r85;\n"
    "  @%p5 bra \t$L__BB22_17;\n"
    "  cvt.s64.s32 \t%rd55, %r11;\n"
    "  add.s64 \t%rd56, %rd7, %rd55;\n"
    "  mul.lo.s64 \t%rd57, %rd56, %rd8;\n"
    "  and.b32  \t%r132, %r127, -32;\n"
    "  sub.s32 \t%r133, %r10, %r132;\n"
    "  cvt.s64.s32 \t%rd58, %r133;\n"
    "  add.s64 \t%rd59, %rd57, %rd9;\n"
    "  shl.b64 \t%rd60, %rd59, 5;\n"
    "  add.s64 \t%rd61, %rd60, %rd58;\n"
    "  shl.b64 \t%rd62, %rd61, 1;\n"
    "  add.s64 \t%rd63, %rd1, %rd62;\n"
    "  ld.global.u16 \t%r134, [%rd63];\n"
    "  shl.b32 \t%r135, %r134, 16;\n"
    "  mov.b32 \t%f1122, %r135;\n"
    "$L__BB22_17:\n"
    "  add.s32 \t%r168, %r3, 256;\n"
    "  shr.s32 \t%r169, %r168, 31;\n"
    "  shr.u32 \t%r170, %r169, 27;\n"
    "  add.s32 \t%r171, %r168, %r170;\n"
    "  shr.s32 \t%r18, %r171, 5;\n"
    "  add.s32 \t%r172, %r3, 512;\n"
    "  shr.s32 \t%r173, %r172, 31;\n"
    "  shr.u32 \t%r174, %r173, 27;\n"
    "  add.s32 \t%r175, %r172, %r174;\n"
    "  shr.s32 \t%r19, %r175, 5;\n"
    "  add.s32 \t%r176, %r3, 768;\n"
    "  shr.s32 \t%r177, %r176, 31;\n"
    "  shr.u32 \t%r178, %r177, 27;\n"
    "  add.s32 \t%r179, %r176, %r178;\n"
    "  shr.s32 \t%r20, %r179, 5;\n"
    "  and.b32  \t%r183, %r95, -32;\n"
    "  sub.s32 \t%r21, %r3, %r183;\n"
    "  mad.lo.s32 \t%r22, %r4, 36, %r21;\n"
    "  cvt.s64.s32 \t%rd10, %r22;\n"
    "  mul.wide.s32 \t%rd100, %r22, 4;\n"
    "  mov.u64 \t%rd101, _ZZ20alien_xf_attn_bwd_dqE2rs;\n"
    "  add.s64 \t%rd102, %rd101, %rd100;\n"
    "  st.shared.f32 \t[%rd102], %f1119;\n"
    "  and.b32  \t%r184, %r171, -32;\n"
    "  sub.s32 \t%r23, %r168, %r184;\n"
    "  mad.lo.s32 \t%r24, %r18, 36, %r23;\n"
    "  cvt.s64.s32 \t%rd11, %r24;\n"
    "  mul.wide.s32 \t%rd103, %r24, 4;\n"
    "  add.s64 \t%rd104, %rd101, %rd103;\n"
    "  st.shared.f32 \t[%rd104], %f1120;\n"
    "  and.b32  \t%r185, %r175, -32;\n"
    "  sub.s32 \t%r25, %r172, %r185;\n"
    "  mad.lo.s32 \t%r26, %r19, 36, %r25;\n"
    "  cvt.s64.s32 \t%rd12, %r26;\n"
    "  mul.wide.s32 \t%rd105, %r26, 4;\n"
    "  add.s64 \t%rd106, %rd101, %rd105;\n"
    "  st.shared.f32 \t[%rd106], %f1121;\n"
    "  and.b32  \t%r186, %r179, -32;\n"
    "  sub.s32 \t%r27, %r176, %r186;\n"
    "  mad.lo.s32 \t%r28, %r20, 36, %r27;\n"
    "  cvt.s64.s32 \t%rd13, %r28;\n"
    "  mul.wide.s32 \t%rd107, %r28, 4;\n"
    "  add.s64 \t%rd108, %rd101, %rd107;\n"
    "  st.shared.f32 \t[%rd108], %f1122;\n"
    "  and.b32  \t%r187, %r87, 8;\n"
    "  setp.eq.s32 \t%p10, %r187, 0;\n"
    "  @%p10 bra \t$L__BB22_26;\n"
    "  bra.uni \t$L__BB22_18;\n"
    "$L__BB22_26:\n"
    "  setp.ge.s32 \t%p15, %r5, %r85;\n"
    "  mov.f32 \t%f1130, 0f00000000;\n"
    "  mov.f32 \t%f1129, %f1130;\n"
    "  @%p15 bra \t$L__BB22_28;\n"
    "  cvt.s64.s32 \t%rd145, %r5;\n"
    "  add.s64 \t%rd146, %rd7, %rd145;\n"
    "  mul.lo.s64 \t%rd147, %rd146, %rd8;\n"
    "  add.s64 \t%rd148, %rd147, %rd9;\n"
    "  shl.b64 \t%rd149, %rd148, 5;\n"
    "  cvt.s64.s32 \t%rd150, %r21;\n"
    "  add.s64 \t%rd151, %rd149, %rd150;\n"
    "  shl.b64 \t%rd152, %rd151, 2;\n"
    "  add.s64 \t%rd153, %rd2, %rd152;\n"
    "  ld.global.f32 \t%f1129, [%rd153];\n"
    "$L__BB22_28:\n"
    "  add.s32 \t%r32, %r18, %r2;\n"
    "  setp.ge.s32 \t%p16, %r32, %r85;\n"
    "  @%p16 bra \t$L__BB22_30;\n"
    "  cvt.s64.s32 \t%rd154, %r32;\n"
    "  add.s64 \t%rd155, %rd7, %rd154;\n"
    "  mul.lo.s64 \t%rd156, %rd155, %rd8;\n"
    "  add.s64 \t%rd157, %rd156, %rd9;\n"
    "  shl.b64 \t%rd158, %rd157, 5;\n"
    "  cvt.s64.s32 \t%rd159, %r23;\n"
    "  add.s64 \t%rd160, %rd158, %rd159;\n"
    "  shl.b64 \t%rd161, %rd160, 2;\n"
    "  add.s64 \t%rd162, %rd2, %rd161;\n"
    "  ld.global.f32 \t%f1130, [%rd162];\n"
    "$L__BB22_30:\n"
    "  add.s32 \t%r33, %r19, %r2;\n"
    "  setp.ge.s32 \t%p17, %r33, %r85;\n"
    "  mov.f32 \t%f1132, 0f00000000;\n"
    "  mov.f32 \t%f1131, %f1132;\n"
    "  @%p17 bra \t$L__BB22_32;\n"
    "  cvt.s64.s32 \t%rd163, %r33;\n"
    "  add.s64 \t%rd164, %rd7, %rd163;\n"
    "  mul.lo.s64 \t%rd165, %rd164, %rd8;\n"
    "  add.s64 \t%rd166, %rd165, %rd9;\n"
    "  shl.b64 \t%rd167, %rd166, 5;\n"
    "  cvt.s64.s32 \t%rd168, %r25;\n"
    "  add.s64 \t%rd169, %rd167, %rd168;\n"
    "  shl.b64 \t%rd170, %rd169, 2;\n"
    "  add.s64 \t%rd171, %rd2, %rd170;\n"
    "  ld.global.f32 \t%f1131, [%rd171];\n"
    "$L__BB22_32:\n"
    "  add.s32 \t%r34, %r20, %r2;\n"
    "  setp.ge.s32 \t%p18, %r34, %r85;\n"
    "  @%p18 bra \t$L__BB22_34;\n"
    "  cvt.s64.s32 \t%rd172, %r34;\n"
    "  add.s64 \t%rd173, %rd7, %rd172;\n"
    "  mul.lo.s64 \t%rd174, %rd173, %rd8;\n"
    "  add.s64 \t%rd175, %rd174, %rd9;\n"
    "  shl.b64 \t%rd176, %rd175, 5;\n"
    "  cvt.s64.s32 \t%rd177, %r27;\n"
    "  add.s64 \t%rd178, %rd176, %rd177;\n"
    "  shl.b64 \t%rd179, %rd178, 2;\n"
    "  add.s64 \t%rd180, %rd2, %rd179;\n"
    "  ld.global.f32 \t%f1132, [%rd180];\n"
    "  bra.uni \t$L__BB22_34;\n"
    "$L__BB22_18:\n"
    "  setp.ge.s32 \t%p11, %r5, %r85;\n"
    "  mov.f32 \t%f1130, 0f00000000;\n"
    "  mov.f32 \t%f1129, %f1130;\n"
    "  @%p11 bra \t$L__BB22_20;\n"
    "  cvt.s64.s32 \t%rd109, %r5;\n"
    "  add.s64 \t%rd110, %rd7, %rd109;\n"
    "  mul.lo.s64 \t%rd111, %rd110, %rd8;\n"
    "  add.s64 \t%rd112, %rd111, %rd9;\n"
    "  shl.b64 \t%rd113, %rd112, 5;\n"
    "  cvt.s64.s32 \t%rd114, %r21;\n"
    "  add.s64 \t%rd115, %rd113, %rd114;\n"
    "  shl.b64 \t%rd116, %rd115, 1;\n"
    "  add.s64 \t%rd117, %rd2, %rd116;\n"
    "  ld.global.u16 \t%r188, [%rd117];\n"
    "  shl.b32 \t%r189, %r188, 16;\n"
    "  mov.b32 \t%f1129, %r189;\n"
    "$L__BB22_20:\n"
    "  add.s32 \t%r29, %r18, %r2;\n"
    "  setp.ge.s32 \t%p12, %r29, %r85;\n"
    "  @%p12 bra \t$L__BB22_22;\n"
    "  cvt.s64.s32 \t%rd118, %r29;\n"
    "  add.s64 \t%rd119, %rd7, %rd118;\n"
    "  mul.lo.s64 \t%rd120, %rd119, %rd8;\n"
    "  add.s64 \t%rd121, %rd120, %rd9;\n"
    "  shl.b64 \t%rd122, %rd121, 5;\n"
    "  cvt.s64.s32 \t%rd123, %r23;\n"
    "  add.s64 \t%rd124, %rd122, %rd123;\n"
    "  shl.b64 \t%rd125, %rd124, 1;\n"
    "  add.s64 \t%rd126, %rd2, %rd125;\n"
    "  ld.global.u16 \t%r190, [%rd126];\n"
    "  shl.b32 \t%r191, %r190, 16;\n"
    "  mov.b32 \t%f1130, %r191;\n"
    "$L__BB22_22:\n"
    "  add.s32 \t%r30, %r19, %r2;\n"
    "  setp.ge.s32 \t%p13, %r30, %r85;\n"
    "  mov.f32 \t%f1132, 0f00000000;\n"
    "  mov.f32 \t%f1131, %f1132;\n"
    "  @%p13 bra \t$L__BB22_24;\n"
    "  cvt.s64.s32 \t%rd127, %r30;\n"
    "  add.s64 \t%rd128, %rd7, %rd127;\n"
    "  mul.lo.s64 \t%rd129, %rd128, %rd8;\n"
    "  add.s64 \t%rd130, %rd129, %rd9;\n"
    "  shl.b64 \t%rd131, %rd130, 5;\n"
    "  cvt.s64.s32 \t%rd132, %r25;\n"
    "  add.s64 \t%rd133, %rd131, %rd132;\n"
    "  shl.b64 \t%rd134, %rd133, 1;\n"
    "  add.s64 \t%rd135, %rd2, %rd134;\n"
    "  ld.global.u16 \t%r192, [%rd135];\n"
    "  shl.b32 \t%r193, %r192, 16;\n"
    "  mov.b32 \t%f1131, %r193;\n"
    "$L__BB22_24:\n"
    "  add.s32 \t%r31, %r20, %r2;\n"
    "  setp.ge.s32 \t%p14, %r31, %r85;\n"
    "  @%p14 bra \t$L__BB22_34;\n"
    "  cvt.s64.s32 \t%rd136, %r31;\n"
    "  add.s64 \t%rd137, %rd7, %rd136;\n"
    "  mul.lo.s64 \t%rd138, %rd137, %rd8;\n"
    "  add.s64 \t%rd139, %rd138, %rd9;\n"
    "  shl.b64 \t%rd140, %rd139, 5;\n"
    "  cvt.s64.s32 \t%rd141, %r27;\n"
    "  add.s64 \t%rd142, %rd140, %rd141;\n"
    "  shl.b64 \t%rd143, %rd142, 1;\n"
    "  add.s64 \t%rd144, %rd2, %rd143;\n"
    "  ld.global.u16 \t%r194, [%rd144];\n"
    "  shl.b32 \t%r195, %r194, 16;\n"
    "  mov.b32 \t%f1132, %r195;\n"
    "$L__BB22_34:\n"
    "  shl.b64 \t%rd181, %rd10, 2;\n"
    "  mov.u64 \t%rd182, _ZZ20alien_xf_attn_bwd_dqE2ks;\n"
    "  add.s64 \t%rd183, %rd182, %rd181;\n"
    "  st.shared.f32 \t[%rd183], %f1129;\n"
    "  shl.b64 \t%rd184, %rd11, 2;\n"
    "  add.s64 \t%rd185, %rd182, %rd184;\n"
    "  st.shared.f32 \t[%rd185], %f1130;\n"
    "  shl.b64 \t%rd186, %rd12, 2;\n"
    "  add.s64 \t%rd187, %rd182, %rd186;\n"
    "  st.shared.f32 \t[%rd187], %f1131;\n"
    "  shl.b64 \t%rd188, %rd13, 2;\n"
    "  add.s64 \t%rd189, %rd182, %rd188;\n"
    "  st.shared.f32 \t[%rd189], %f1132;\n"
    "  and.b32  \t%r196, %r87, 1;\n"
    "  setp.eq.b32 \t%p19, %r196, 1;\n"
    "  mov.pred \t%p20, 0;\n"
    "  xor.pred  \t%p21, %p19, %p20;\n"
    "  not.pred \t%p22, %p21;\n"
    "  @%p22 bra \t$L__BB22_43;\n"
    "  bra.uni \t$L__BB22_35;\n"
    "$L__BB22_43:\n"
    "  setp.ge.s32 \t%p27, %r5, %r85;\n"
    "  mov.f32 \t%f1140, 0f00000000;\n"
    "  mov.f32 \t%f1139, %f1140;\n"
    "  @%p27 bra \t$L__BB22_45;\n"
    "  mul.wide.s32 \t%rd214, %r5, 32;\n"
    "  cvt.s64.s32 \t%rd215, %r21;\n"
    "  add.s64 \t%rd216, %rd6, %rd215;\n"
    "  add.s64 \t%rd217, %rd216, %rd214;\n"
    "  shl.b64 \t%rd218, %rd217, 2;\n"
    "  add.s64 \t%rd219, %rd3, %rd218;\n"
    "  ld.global.f32 \t%f1139, [%rd219];\n"
    "$L__BB22_45:\n"
    "  add.s32 \t%r38, %r18, %r2;\n"
    "  setp.ge.s32 \t%p28, %r38, %r85;\n"
    "  @%p28 bra \t$L__BB22_47;\n"
    "  mul.wide.s32 \t%rd220, %r38, 32;\n"
    "  cvt.s64.s32 \t%rd221, %r23;\n"
    "  add.s64 \t%rd222, %rd6, %rd221;\n"
    "  add.s64 \t%rd223, %rd222, %rd220;\n"
    "  shl.b64 \t%rd224, %rd223, 2;\n"
    "  add.s64 \t%rd225, %rd3, %rd224;\n"
    "  ld.global.f32 \t%f1140, [%rd225];\n"
    "$L__BB22_47:\n"
    "  add.s32 \t%r39, %r19, %r2;\n"
    "  setp.ge.s32 \t%p29, %r39, %r85;\n"
    "  mov.f32 \t%f1142, 0f00000000;\n"
    "  mov.f32 \t%f1141, %f1142;\n"
    "  @%p29 bra \t$L__BB22_49;\n"
    "  mul.wide.s32 \t%rd226, %r39, 32;\n"
    "  cvt.s64.s32 \t%rd227, %r25;\n"
    "  add.s64 \t%rd228, %rd6, %rd227;\n"
    "  add.s64 \t%rd229, %rd228, %rd226;\n"
    "  shl.b64 \t%rd230, %rd229, 2;\n"
    "  add.s64 \t%rd231, %rd3, %rd230;\n"
    "  ld.global.f32 \t%f1141, [%rd231];\n"
    "$L__BB22_49:\n"
    "  add.s32 \t%r40, %r20, %r2;\n"
    "  setp.ge.s32 \t%p30, %r40, %r85;\n"
    "  @%p30 bra \t$L__BB22_51;\n"
    "  mul.wide.s32 \t%rd232, %r40, 32;\n"
    "  cvt.s64.s32 \t%rd233, %r27;\n"
    "  add.s64 \t%rd234, %rd6, %rd233;\n"
    "  add.s64 \t%rd235, %rd234, %rd232;\n"
    "  shl.b64 \t%rd236, %rd235, 2;\n"
    "  add.s64 \t%rd237, %rd3, %rd236;\n"
    "  ld.global.f32 \t%f1142, [%rd237];\n"
    "  bra.uni \t$L__BB22_51;\n"
    "$L__BB22_35:\n"
    "  setp.ge.s32 \t%p23, %r5, %r85;\n"
    "  mov.f32 \t%f1140, 0f00000000;\n"
    "  mov.f32 \t%f1139, %f1140;\n"
    "  @%p23 bra \t$L__BB22_37;\n"
    "  mul.wide.s32 \t%rd190, %r5, 32;\n"
    "  cvt.s64.s32 \t%rd191, %r21;\n"
    "  add.s64 \t%rd192, %rd6, %rd191;\n"
    "  add.s64 \t%rd193, %rd192, %rd190;\n"
    "  shl.b64 \t%rd194, %rd193, 1;\n"
    "  add.s64 \t%rd195, %rd3, %rd194;\n"
    "  ld.global.u16 \t%r197, [%rd195];\n"
    "  shl.b32 \t%r198, %r197, 16;\n"
    "  mov.b32 \t%f1139, %r198;\n"
    "$L__BB22_37:\n"
    "  add.s32 \t%r35, %r18, %r2;\n"
    "  setp.ge.s32 \t%p24, %r35, %r85;\n"
    "  @%p24 bra \t$L__BB22_39;\n"
    "  mul.wide.s32 \t%rd196, %r35, 32;\n"
    "  cvt.s64.s32 \t%rd197, %r23;\n"
    "  add.s64 \t%rd198, %rd6, %rd197;\n"
    "  add.s64 \t%rd199, %rd198, %rd196;\n"
    "  shl.b64 \t%rd200, %rd199, 1;\n"
    "  add.s64 \t%rd201, %rd3, %rd200;\n"
    "  ld.global.u16 \t%r199, [%rd201];\n"
    "  shl.b32 \t%r200, %r199, 16;\n"
    "  mov.b32 \t%f1140, %r200;\n"
    "$L__BB22_39:\n"
    "  add.s32 \t%r36, %r19, %r2;\n"
    "  setp.ge.s32 \t%p25, %r36, %r85;\n"
    "  mov.f32 \t%f1142, 0f00000000;\n"
    "  mov.f32 \t%f1141, %f1142;\n"
    "  @%p25 bra \t$L__BB22_41;\n"
    "  mul.wide.s32 \t%rd202, %r36, 32;\n"
    "  cvt.s64.s32 \t%rd203, %r25;\n"
    "  add.s64 \t%rd204, %rd6, %rd203;\n"
    "  add.s64 \t%rd205, %rd204, %rd202;\n"
    "  shl.b64 \t%rd206, %rd205, 1;\n"
    "  add.s64 \t%rd207, %rd3, %rd206;\n"
    "  ld.global.u16 \t%r201, [%rd207];\n"
    "  shl.b32 \t%r202, %r201, 16;\n"
    "  mov.b32 \t%f1141, %r202;\n"
    "$L__BB22_41:\n"
    "  add.s32 \t%r37, %r20, %r2;\n"
    "  setp.ge.s32 \t%p26, %r37, %r85;\n"
    "  @%p26 bra \t$L__BB22_51;\n"
    "  mul.wide.s32 \t%rd208, %r37, 32;\n"
    "  cvt.s64.s32 \t%rd209, %r27;\n"
    "  add.s64 \t%rd210, %rd6, %rd209;\n"
    "  add.s64 \t%rd211, %rd210, %rd208;\n"
    "  shl.b64 \t%rd212, %rd211, 1;\n"
    "  add.s64 \t%rd213, %rd3, %rd212;\n"
    "  ld.global.u16 \t%r203, [%rd213];\n"
    "  shl.b32 \t%r204, %r203, 16;\n"
    "  mov.b32 \t%f1142, %r204;\n"
    "$L__BB22_51:\n"
    "  shr.u32 \t%r205, %r3, 3;\n"
    "  mov.u64 \t%rd239, _ZZ20alien_xf_attn_bwd_dqE2vs;\n"
    "  add.s64 \t%rd240, %rd239, %rd181;\n"
    "  st.shared.f32 \t[%rd240], %f1139;\n"
    "  add.s64 \t%rd242, %rd239, %rd184;\n"
    "  st.shared.f32 \t[%rd242], %f1140;\n"
    "  add.s64 \t%rd244, %rd239, %rd186;\n"
    "  st.shared.f32 \t[%rd244], %f1141;\n"
    "  add.s64 \t%rd246, %rd239, %rd188;\n"
    "  st.shared.f32 \t[%rd246], %f1142;\n"
    "  bar.sync \t0;\n"
    "  mul.lo.s32 \t%r206, %r205, 36;\n"
    "  mul.wide.s32 \t%rd247, %r206, 4;\n"
    "  add.s64 \t%rd249, %rd101, %rd247;\n"
    "  ld.shared.v4.f32 \t{%f481, %f482, %f483, %f484}, [%rd249];\n"
    "  add.s64 \t%rd251, %rd182, %rd247;\n"
    "  ld.shared.v4.f32 \t{%f485, %f486, %f487, %f488}, [%rd251];\n"
    "  fma.rn.f32 \t%f493, %f481, %f485, 0f00000000;\n"
    "  mov.f32 \t%f1143, 0f00000000;\n"
    "  add.s64 \t%rd252, %rd239, %rd247;\n"
    "  ld.shared.v4.f32 \t{%f494, %f495, %f496, %f497}, [%rd252];\n"
    "  fma.rn.f32 \t%f498, %f482, %f486, %f493;\n"
    "  fma.rn.f32 \t%f499, %f483, %f487, %f498;\n"
    "  fma.rn.f32 \t%f500, %f484, %f488, %f499;\n"
    "  ld.shared.v4.f32 \t{%f501, %f502, %f503, %f504}, [%rd249+16];\n"
    "  ld.shared.v4.f32 \t{%f505, %f506, %f507, %f508}, [%rd251+16];\n"
    "  fma.rn.f32 \t%f513, %f501, %f505, %f500;\n"
    "  ld.shared.v4.f32 \t{%f514, %f515, %f516, %f517}, [%rd252+16];\n"
    "  fma.rn.f32 \t%f518, %f502, %f506, %f513;\n"
    "  fma.rn.f32 \t%f519, %f503, %f507, %f518;\n"
    "  fma.rn.f32 \t%f520, %f504, %f508, %f519;\n"
    "  ld.shared.v4.f32 \t{%f521, %f522, %f523, %f524}, [%rd249+32];\n"
    "  ld.shared.v4.f32 \t{%f525, %f526, %f527, %f528}, [%rd251+32];\n"
    "  fma.rn.f32 \t%f533, %f521, %f525, %f520;\n"
    "  ld.shared.v4.f32 \t{%f534, %f535, %f536, %f537}, [%rd252+32];\n"
    "  fma.rn.f32 \t%f538, %f522, %f526, %f533;\n"
    "  fma.rn.f32 \t%f539, %f523, %f527, %f538;\n"
    "  fma.rn.f32 \t%f540, %f524, %f528, %f539;\n"
    "  ld.shared.v4.f32 \t{%f541, %f542, %f543, %f544}, [%rd249+48];\n"
    "  ld.shared.v4.f32 \t{%f545, %f546, %f547, %f548}, [%rd251+48];\n"
    "  fma.rn.f32 \t%f553, %f541, %f545, %f540;\n"
    "  ld.shared.v4.f32 \t{%f554, %f555, %f556, %f557}, [%rd252+48];\n"
    "  fma.rn.f32 \t%f558, %f542, %f546, %f553;\n"
    "  fma.rn.f32 \t%f559, %f543, %f547, %f558;\n"
    "  fma.rn.f32 \t%f560, %f544, %f548, %f559;\n"
    "  ld.shared.v4.f32 \t{%f561, %f562, %f563, %f564}, [%rd249+64];\n"
    "  ld.shared.v4.f32 \t{%f565, %f566, %f567, %f568}, [%rd251+64];\n"
    "  fma.rn.f32 \t%f573, %f561, %f565, %f560;\n"
    "  ld.shared.v4.f32 \t{%f574, %f575, %f576, %f577}, [%rd252+64];\n"
    "  fma.rn.f32 \t%f578, %f562, %f566, %f573;\n"
    "  fma.rn.f32 \t%f579, %f563, %f567, %f578;\n"
    "  fma.rn.f32 \t%f580, %f564, %f568, %f579;\n"
    "  ld.shared.v4.f32 \t{%f581, %f582, %f583, %f584}, [%rd249+80];\n"
    "  ld.shared.v4.f32 \t{%f585, %f586, %f587, %f588}, [%rd251+80];\n"
    "  fma.rn.f32 \t%f593, %f581, %f585, %f580;\n"
    "  ld.shared.v4.f32 \t{%f594, %f595, %f596, %f597}, [%rd252+80];\n"
    "  fma.rn.f32 \t%f598, %f582, %f586, %f593;\n"
    "  fma.rn.f32 \t%f599, %f583, %f587, %f598;\n"
    "  fma.rn.f32 \t%f600, %f584, %f588, %f599;\n"
    "  ld.shared.v4.f32 \t{%f601, %f602, %f603, %f604}, [%rd249+96];\n"
    "  ld.shared.v4.f32 \t{%f605, %f606, %f607, %f608}, [%rd251+96];\n"
    "  fma.rn.f32 \t%f613, %f601, %f605, %f600;\n"
    "  ld.shared.v4.f32 \t{%f614, %f615, %f616, %f617}, [%rd252+96];\n"
    "  fma.rn.f32 \t%f618, %f602, %f606, %f613;\n"
    "  fma.rn.f32 \t%f619, %f603, %f607, %f618;\n"
    "  fma.rn.f32 \t%f620, %f604, %f608, %f619;\n"
    "  ld.shared.v4.f32 \t{%f621, %f622, %f623, %f624}, [%rd249+112];\n"
    "  ld.shared.v4.f32 \t{%f625, %f626, %f627, %f628}, [%rd251+112];\n"
    "  fma.rn.f32 \t%f633, %f621, %f625, %f620;\n"
    "  ld.shared.v4.f32 \t{%f634, %f635, %f636, %f637}, [%rd252+112];\n"
    "  fma.rn.f32 \t%f638, %f622, %f626, %f633;\n"
    "  fma.rn.f32 \t%f639, %f623, %f627, %f638;\n"
    "  fma.rn.f32 \t%f119, %f624, %f628, %f639;\n"
    "  add.s32 \t%r207, %r2, %r205;\n"
    "  setp.ge.s32 \t%p31, %r207, %r85;\n"
    "  @%p31 bra \t$L__BB22_53;\n"
    "  cvt.s64.s32 \t%rd253, %r207;\n"
    "  add.s64 \t%rd255, %rd27, %rd253;\n"
    "  cvta.to.global.u64 \t%rd256, %rd19;\n"
    "  shl.b64 \t%rd257, %rd255, 2;\n"
    "  add.s64 \t%rd258, %rd256, %rd257;\n"
    "  ld.global.f32 \t%f1143, [%rd258];\n"
    "$L__BB22_53:\n"
    "  and.b32  \t%r219, %r3, 7;\n"
    "  setp.ne.s32 \t%p33, %r219, 0;\n"
    "  or.pred  \t%p34, %p33, %p31;\n"
    "  @%p34 bra \t$L__BB22_55;\n"
    "  cvt.s64.s32 \t%rd259, %r207;\n"
    "  add.s64 \t%rd261, %rd27, %rd259;\n"
    "  cvta.to.global.u64 \t%rd262, %rd20;\n"
    "  shl.b64 \t%rd263, %rd261, 2;\n"
    "  add.s64 \t%rd264, %rd262, %rd263;\n"
    "  st.global.f32 \t[%rd264], %f119;\n"
    "$L__BB22_55:\n"
    "  setp.ne.s32 \t%p35, %r86, 0;\n"
    "  add.s32 \t%r228, %r2, 32;\n"
    "  setp.lt.s32 \t%p36, %r228, %r85;\n"
    "  and.pred  \t%p37, %p36, %p35;\n"
    "  selp.b32 \t%r229, %r228, %r85, %p37;\n"
    "  setp.lt.s32 \t%p38, %r229, 1;\n"
    "  mov.f32 \t%f1252, 0f00000000;\n"
    "  mov.f32 \t%f1253, %f1252;\n"
    "  mov.f32 \t%f1254, %f1252;\n"
    "  mov.f32 \t%f1255, %f1252;\n"
    "  mov.f32 \t%f1256, %f1252;\n"
    "  mov.f32 \t%f1257, %f1252;\n"
    "  mov.f32 \t%f1258, %f1252;\n"
    "  mov.f32 \t%f1259, %f1252;\n"
    "  mov.f32 \t%f1260, %f1252;\n"
    "  mov.f32 \t%f1261, %f1252;\n"
    "  mov.f32 \t%f1262, %f1252;\n"
    "  mov.f32 \t%f1263, %f1252;\n"
    "  mov.f32 \t%f1264, %f1252;\n"
    "  mov.f32 \t%f1265, %f1252;\n"
    "  mov.f32 \t%f1266, %f1252;\n"
    "  mov.f32 \t%f1267, %f1252;\n"
    "  mov.f32 \t%f1268, %f1252;\n"
    "  mov.f32 \t%f1269, %f1252;\n"
    "  mov.f32 \t%f1270, %f1252;\n"
    "  mov.f32 \t%f1271, %f1252;\n"
    "  mov.f32 \t%f1272, %f1252;\n"
    "  mov.f32 \t%f1273, %f1252;\n"
    "  mov.f32 \t%f1274, %f1252;\n"
    "  mov.f32 \t%f1275, %f1252;\n"
    "  mov.f32 \t%f1276, %f1252;\n"
    "  mov.f32 \t%f1277, %f1252;\n"
    "  mov.f32 \t%f1278, %f1252;\n"
    "  mov.f32 \t%f1279, %f1252;\n"
    "  mov.f32 \t%f1280, %f1252;\n"
    "  mov.f32 \t%f1281, %f1252;\n"
    "  mov.f32 \t%f1282, %f1252;\n"
    "  mov.f32 \t%f1283, %f1252;\n"
    "  @%p38 bra \t$L__BB22_130;\n"
    "  add.s32 \t%r232, %r3, 1024;\n"
    "  shr.s32 \t%r233, %r232, 31;\n"
    "  shr.u32 \t%r234, %r233, 27;\n"
    "  add.s32 \t%r235, %r232, %r234;\n"
    "  shr.s32 \t%r41, %r235, 5;\n"
    "  add.s32 \t%r236, %r3, 1280;\n"
    "  shr.s32 \t%r237, %r236, 31;\n"
    "  shr.u32 \t%r238, %r237, 27;\n"
    "  add.s32 \t%r239, %r236, %r238;\n"
    "  shr.s32 \t%r42, %r239, 5;\n"
    "  add.s32 \t%r240, %r3, 1536;\n"
    "  shr.s32 \t%r241, %r240, 31;\n"
    "  shr.u32 \t%r242, %r241, 27;\n"
    "  add.s32 \t%r243, %r240, %r242;\n"
    "  shr.s32 \t%r43, %r243, 5;\n"
    "  add.s32 \t%r244, %r3, 1792;\n"
    "  shr.s32 \t%r245, %r244, 31;\n"
    "  shr.u32 \t%r246, %r245, 27;\n"
    "  add.s32 \t%r247, %r244, %r246;\n"
    "  shr.s32 \t%r44, %r247, 5;\n"
    "  and.b32  \t%r248, %r235, -32;\n"
    "  sub.s32 \t%r45, %r232, %r248;\n"
    "  and.b32  \t%r249, %r239, -32;\n"
    "  sub.s32 \t%r46, %r236, %r249;\n"
    "  and.b32  \t%r250, %r243, -32;\n"
    "  sub.s32 \t%r47, %r240, %r250;\n"
    "  and.b32  \t%r251, %r247, -32;\n"
    "  sub.s32 \t%r48, %r244, %r251;\n"
    "  cvt.s64.s32 \t%rd267, %r21;\n"
    "  add.s64 \t%rd14, %rd6, %rd267;\n"
    "  cvt.s64.s32 \t%rd268, %r23;\n"
    "  add.s64 \t%rd15, %rd6, %rd268;\n"
    "  cvt.s64.s32 \t%rd269, %r25;\n"
    "  add.s64 \t%rd16, %rd6, %rd269;\n"
    "  cvt.s64.s32 \t%rd270, %r27;\n"
    "  add.s64 \t%rd17, %rd6, %rd270;\n"
    "  mov.u32 \t%r589, 0;\n"
    "  mov.f32 \t%f1252, 0f00000000;\n"
    "$L__BB22_57:\n"
    "  and.b32  \t%r253, %r87, 2;\n"
    "  setp.eq.s32 \t%p39, %r253, 0;\n"
    "  bar.sync \t0;\n"
    "  @%p39 bra \t$L__BB22_74;\n"
    "  bra.uni \t$L__BB22_58;\n"
    "$L__BB22_74:\n"
    "  add.s32 \t%r276, %r4, %r589;\n"
    "  setp.ge.s32 \t%p48, %r276, %r85;\n"
    "  mov.f32 \t%f1191, 0f00000000;\n"
    "  mov.f32 \t%f1190, %f1191;\n"
    "  @%p48 bra \t$L__BB22_76;\n"
    "  mul.wide.s32 \t%rd319, %r276, 32;\n"
    "  add.s64 \t%rd320, %rd14, %rd319;\n"
    "  shl.b64 \t%rd321, %rd320, 2;\n"
    "  add.s64 \t%rd322, %rd4, %rd321;\n"
    "  ld.global.f32 \t%f1190, [%rd322];\n"
    "$L__BB22_76:\n"
    "  add.s32 \t%r57, %r18, %r589;\n"
    "  setp.ge.s32 \t%p49, %r57, %r85;\n"
    "  @%p49 bra \t$L__BB22_78;\n"
    "  mul.wide.s32 \t%rd323, %r57, 32;\n"
    "  add.s64 \t%rd324, %rd15, %rd323;\n"
    "  shl.b64 \t%rd325, %rd324, 2;\n"
    "  add.s64 \t%rd326, %rd4, %rd325;\n"
    "  ld.global.f32 \t%f1191, [%rd326];\n"
    "$L__BB22_78:\n"
    "  add.s32 \t%r58, %r19, %r589;\n"
    "  setp.ge.s32 \t%p50, %r58, %r85;\n"
    "  mov.f32 \t%f1193, 0f00000000;\n"
    "  mov.f32 \t%f1192, %f1193;\n"
    "  @%p50 bra \t$L__BB22_80;\n"
    "  mul.wide.s32 \t%rd327, %r58, 32;\n"
    "  add.s64 \t%rd328, %rd16, %rd327;\n"
    "  shl.b64 \t%rd329, %rd328, 2;\n"
    "  add.s64 \t%rd330, %rd4, %rd329;\n"
    "  ld.global.f32 \t%f1192, [%rd330];\n"
    "$L__BB22_80:\n"
    "  add.s32 \t%r59, %r20, %r589;\n"
    "  setp.ge.s32 \t%p51, %r59, %r85;\n"
    "  @%p51 bra \t$L__BB22_82;\n"
    "  mul.wide.s32 \t%rd331, %r59, 32;\n"
    "  add.s64 \t%rd332, %rd17, %rd331;\n"
    "  shl.b64 \t%rd333, %rd332, 2;\n"
    "  add.s64 \t%rd334, %rd4, %rd333;\n"
    "  ld.global.f32 \t%f1193, [%rd334];\n"
    "$L__BB22_82:\n"
    "  add.s32 \t%r60, %r41, %r589;\n"
    "  setp.ge.s32 \t%p52, %r60, %r85;\n"
    "  mov.f32 \t%f1195, 0f00000000;\n"
    "  mov.f32 \t%f1194, %f1195;\n"
    "  @%p52 bra \t$L__BB22_84;\n"
    "  mul.wide.s32 \t%rd335, %r60, 32;\n"
    "  cvt.s64.s32 \t%rd338, %r45;\n"
    "  add.s64 \t%rd339, %rd6, %rd338;\n"
    "  add.s64 \t%rd340, %rd339, %rd335;\n"
    "  shl.b64 \t%rd341, %rd340, 2;\n"
    "  add.s64 \t%rd342, %rd4, %rd341;\n"
    "  ld.global.f32 \t%f1194, [%rd342];\n"
    "$L__BB22_84:\n"
    "  add.s32 \t%r61, %r42, %r589;\n"
    "  setp.ge.s32 \t%p53, %r61, %r85;\n"
    "  @%p53 bra \t$L__BB22_86;\n"
    "  mul.wide.s32 \t%rd343, %r61, 32;\n"
    "  cvt.s64.s32 \t%rd346, %r46;\n"
    "  add.s64 \t%rd347, %rd6, %rd346;\n"
    "  add.s64 \t%rd348, %rd347, %rd343;\n"
    "  shl.b64 \t%rd349, %rd348, 2;\n"
    "  add.s64 \t%rd350, %rd4, %rd349;\n"
    "  ld.global.f32 \t%f1195, [%rd350];\n"
    "$L__BB22_86:\n"
    "  add.s32 \t%r62, %r43, %r589;\n"
    "  setp.ge.s32 \t%p54, %r62, %r85;\n"
    "  mov.f32 \t%f1197, 0f00000000;\n"
    "  mov.f32 \t%f1196, %f1197;\n"
    "  @%p54 bra \t$L__BB22_88;\n"
    "  mul.wide.s32 \t%rd351, %r62, 32;\n"
    "  cvt.s64.s32 \t%rd354, %r47;\n"
    "  add.s64 \t%rd355, %rd6, %rd354;\n"
    "  add.s64 \t%rd356, %rd355, %rd351;\n"
    "  shl.b64 \t%rd357, %rd356, 2;\n"
    "  add.s64 \t%rd358, %rd4, %rd357;\n"
    "  ld.global.f32 \t%f1196, [%rd358];\n"
    "$L__BB22_88:\n"
    "  add.s32 \t%r63, %r44, %r589;\n"
    "  setp.ge.s32 \t%p55, %r63, %r85;\n"
    "  @%p55 bra \t$L__BB22_90;\n"
    "  mul.wide.s32 \t%rd359, %r63, 32;\n"
    "  cvt.s64.s32 \t%rd362, %r48;\n"
    "  add.s64 \t%rd363, %rd6, %rd362;\n"
    "  add.s64 \t%rd364, %rd363, %rd359;\n"
    "  shl.b64 \t%rd365, %rd364, 2;\n"
    "  add.s64 \t%rd366, %rd4, %rd365;\n"
    "  ld.global.f32 \t%f1197, [%rd366];\n"
    "  bra.uni \t$L__BB22_90;\n"
    "$L__BB22_58:\n"
    "  add.s32 \t%r254, %r4, %r589;\n"
    "  setp.ge.s32 \t%p40, %r254, %r85;\n"
    "  mov.f32 \t%f1191, 0f00000000;\n"
    "  mov.f32 \t%f1190, %f1191;\n"
    "  @%p40 bra \t$L__BB22_60;\n"
    "  mul.wide.s32 \t%rd271, %r254, 32;\n"
    "  add.s64 \t%rd272, %rd14, %rd271;\n"
    "  shl.b64 \t%rd273, %rd272, 1;\n"
    "  add.s64 \t%rd274, %rd4, %rd273;\n"
    "  ld.global.u16 \t%r256, [%rd274];\n"
    "  shl.b32 \t%r257, %r256, 16;\n"
    "  mov.b32 \t%f1190, %r257;\n"
    "$L__BB22_60:\n"
    "  add.s32 \t%r50, %r18, %r589;\n"
    "  setp.ge.s32 \t%p41, %r50, %r85;\n"
    "  @%p41 bra \t$L__BB22_62;\n"
    "  mul.wide.s32 \t%rd275, %r50, 32;\n"
    "  add.s64 \t%rd276, %rd15, %rd275;\n"
    "  shl.b64 \t%rd277, %rd276, 1;\n"
    "  add.s64 \t%rd278, %rd4, %rd277;\n"
    "  ld.global.u16 \t%r258, [%rd278];\n"
    "  shl.b32 \t%r259, %r258, 16;\n"
    "  mov.b32 \t%f1191, %r259;\n"
    "$L__BB22_62:\n"
    "  add.s32 \t%r51, %r19, %r589;\n"
    "  setp.ge.s32 \t%p42, %r51, %r85;\n"
    "  mov.f32 \t%f1193, 0f00000000;\n"
    "  mov.f32 \t%f1192, %f1193;\n"
    "  @%p42 bra \t$L__BB22_64;\n"
    "  mul.wide.s32 \t%rd279, %r51, 32;\n"
    "  add.s64 \t%rd280, %rd16, %rd279;\n"
    "  shl.b64 \t%rd281, %rd280, 1;\n"
    "  add.s64 \t%rd282, %rd4, %rd281;\n"
    "  ld.global.u16 \t%r260, [%rd282];\n"
    "  shl.b32 \t%r261, %r260, 16;\n"
    "  mov.b32 \t%f1192, %r261;\n"
    "$L__BB22_64:\n"
    "  add.s32 \t%r52, %r20, %r589;\n"
    "  setp.ge.s32 \t%p43, %r52, %r85;\n"
    "  @%p43 bra \t$L__BB22_66;\n"
    "  mul.wide.s32 \t%rd283, %r52, 32;\n"
    "  add.s64 \t%rd284, %rd17, %rd283;\n"
    "  shl.b64 \t%rd285, %rd284, 1;\n"
    "  add.s64 \t%rd286, %rd4, %rd285;\n"
    "  ld.global.u16 \t%r262, [%rd286];\n"
    "  shl.b32 \t%r263, %r262, 16;\n"
    "  mov.b32 \t%f1193, %r263;\n"
    "$L__BB22_66:\n"
    "  add.s32 \t%r53, %r41, %r589;\n"
    "  setp.ge.s32 \t%p44, %r53, %r85;\n"
    "  mov.f32 \t%f1195, 0f00000000;\n"
    "  mov.f32 \t%f1194, %f1195;\n"
    "  @%p44 bra \t$L__BB22_68;\n"
    "  mul.wide.s32 \t%rd287, %r53, 32;\n"
    "  cvt.s64.s32 \t%rd290, %r45;\n"
    "  add.s64 \t%rd291, %rd6, %rd290;\n"
    "  add.s64 \t%rd292, %rd291, %rd287;\n"
    "  shl.b64 \t%rd293, %rd292, 1;\n"
    "  add.s64 \t%rd294, %rd4, %rd293;\n"
    "  ld.global.u16 \t%r265, [%rd294];\n"
    "  shl.b32 \t%r266, %r265, 16;\n"
    "  mov.b32 \t%f1194, %r266;\n"
    "$L__BB22_68:\n"
    "  add.s32 \t%r54, %r42, %r589;\n"
    "  setp.ge.s32 \t%p45, %r54, %r85;\n"
    "  @%p45 bra \t$L__BB22_70;\n"
    "  mul.wide.s32 \t%rd295, %r54, 32;\n"
    "  cvt.s64.s32 \t%rd298, %r46;\n"
    "  add.s64 \t%rd299, %rd6, %rd298;\n"
    "  add.s64 \t%rd300, %rd299, %rd295;\n"
    "  shl.b64 \t%rd301, %rd300, 1;\n"
    "  add.s64 \t%rd302, %rd4, %rd301;\n"
    "  ld.global.u16 \t%r268, [%rd302];\n"
    "  shl.b32 \t%r269, %r268, 16;\n"
    "  mov.b32 \t%f1195, %r269;\n"
    "$L__BB22_70:\n"
    "  add.s32 \t%r55, %r43, %r589;\n"
    "  setp.ge.s32 \t%p46, %r55, %r85;\n"
    "  mov.f32 \t%f1197, 0f00000000;\n"
    "  mov.f32 \t%f1196, %f1197;\n"
    "  @%p46 bra \t$L__BB22_72;\n"
    "  mul.wide.s32 \t%rd303, %r55, 32;\n"
    "  cvt.s64.s32 \t%rd306, %r47;\n"
    "  add.s64 \t%rd307, %rd6, %rd306;\n"
    "  add.s64 \t%rd308, %rd307, %rd303;\n"
    "  shl.b64 \t%rd309, %rd308, 1;\n"
    "  add.s64 \t%rd310, %rd4, %rd309;\n"
    "  ld.global.u16 \t%r271, [%rd310];\n"
    "  shl.b32 \t%r272, %r271, 16;\n"
    "  mov.b32 \t%f1196, %r272;\n"
    "$L__BB22_72:\n"
    "  add.s32 \t%r56, %r44, %r589;\n"
    "  setp.ge.s32 \t%p47, %r56, %r85;\n"
    "  @%p47 bra \t$L__BB22_90;\n"
    "  mul.wide.s32 \t%rd311, %r56, 32;\n"
    "  cvt.s64.s32 \t%rd314, %r48;\n"
    "  add.s64 \t%rd315, %rd6, %rd314;\n"
    "  add.s64 \t%rd316, %rd315, %rd311;\n"
    "  shl.b64 \t%rd317, %rd316, 1;\n"
    "  add.s64 \t%rd318, %rd4, %rd317;\n"
    "  ld.global.u16 \t%r274, [%rd318];\n"
    "  shl.b32 \t%r275, %r274, 16;\n"
    "  mov.b32 \t%f1197, %r275;\n"
    "$L__BB22_90:\n"
    "  and.b32  \t%r282, %r87, 4;\n"
    "  setp.eq.s32 \t%p56, %r282, 0;\n"
    "  add.s64 \t%rd369, %rd182, %rd100;\n"
    "  st.shared.f32 \t[%rd369], %f1190;\n"
    "  add.s64 \t%rd371, %rd182, %rd103;\n"
    "  st.shared.f32 \t[%rd371], %f1191;\n"
    "  add.s64 \t%rd373, %rd182, %rd105;\n"
    "  st.shared.f32 \t[%rd373], %f1192;\n"
    "  add.s64 \t%rd375, %rd182, %rd107;\n"
    "  st.shared.f32 \t[%rd375], %f1193;\n"
    "  mad.lo.s32 \t%r283, %r41, 36, %r45;\n"
    "  mul.wide.s32 \t%rd376, %r283, 4;\n"
    "  add.s64 \t%rd377, %rd182, %rd376;\n"
    "  st.shared.f32 \t[%rd377], %f1194;\n"
    "  mad.lo.s32 \t%r284, %r42, 36, %r46;\n"
    "  mul.wide.s32 \t%rd378, %r284, 4;\n"
    "  add.s64 \t%rd379, %rd182, %rd378;\n"
    "  st.shared.f32 \t[%rd379], %f1195;\n"
    "  mad.lo.s32 \t%r285, %r43, 36, %r47;\n"
    "  mul.wide.s32 \t%rd380, %r285, 4;\n"
    "  add.s64 \t%rd381, %rd182, %rd380;\n"
    "  st.shared.f32 \t[%rd381], %f1196;\n"
    "  mad.lo.s32 \t%r286, %r44, 36, %r48;\n"
    "  mul.wide.s32 \t%rd382, %r286, 4;\n"
    "  add.s64 \t%rd383, %rd182, %rd382;\n"
    "  st.shared.f32 \t[%rd383], %f1197;\n"
    "  @%p56 bra \t$L__BB22_107;\n"
    "  bra.uni \t$L__BB22_91;\n"
    "$L__BB22_107:\n"
    "  add.s32 \t%r309, %r4, %r589;\n"
    "  setp.ge.s32 \t%p65, %r309, %r85;\n"
    "  mov.f32 \t%f1213, 0f00000000;\n"
    "  mov.f32 \t%f1212, %f1213;\n"
    "  @%p65 bra \t$L__BB22_109;\n"
    "  mul.wide.s32 \t%rd432, %r309, 32;\n"
    "  add.s64 \t%rd433, %rd14, %rd432;\n"
    "  shl.b64 \t%rd434, %rd433, 2;\n"
    "  add.s64 \t%rd435, %rd5, %rd434;\n"
    "  ld.global.f32 \t%f1212, [%rd435];\n"
    "$L__BB22_109:\n"
    "  add.s32 \t%r71, %r18, %r589;\n"
    "  setp.ge.s32 \t%p66, %r71, %r85;\n"
    "  @%p66 bra \t$L__BB22_111;\n"
    "  mul.wide.s32 \t%rd436, %r71, 32;\n"
    "  add.s64 \t%rd437, %rd15, %rd436;\n"
    "  shl.b64 \t%rd438, %rd437, 2;\n"
    "  add.s64 \t%rd439, %rd5, %rd438;\n"
    "  ld.global.f32 \t%f1213, [%rd439];\n"
    "$L__BB22_111:\n"
    "  add.s32 \t%r72, %r19, %r589;\n"
    "  setp.ge.s32 \t%p67, %r72, %r85;\n"
    "  mov.f32 \t%f1215, 0f00000000;\n"
    "  mov.f32 \t%f1214, %f1215;\n"
    "  @%p67 bra \t$L__BB22_113;\n"
    "  mul.wide.s32 \t%rd440, %r72, 32;\n"
    "  add.s64 \t%rd441, %rd16, %rd440;\n"
    "  shl.b64 \t%rd442, %rd441, 2;\n"
    "  add.s64 \t%rd443, %rd5, %rd442;\n"
    "  ld.global.f32 \t%f1214, [%rd443];\n"
    "$L__BB22_113:\n"
    "  add.s32 \t%r73, %r20, %r589;\n"
    "  setp.ge.s32 \t%p68, %r73, %r85;\n"
    "  @%p68 bra \t$L__BB22_115;\n"
    "  mul.wide.s32 \t%rd444, %r73, 32;\n"
    "  add.s64 \t%rd445, %rd17, %rd444;\n"
    "  shl.b64 \t%rd446, %rd445, 2;\n"
    "  add.s64 \t%rd447, %rd5, %rd446;\n"
    "  ld.global.f32 \t%f1215, [%rd447];\n"
    "$L__BB22_115:\n"
    "  add.s32 \t%r74, %r41, %r589;\n"
    "  setp.ge.s32 \t%p69, %r74, %r85;\n"
    "  mov.f32 \t%f1217, 0f00000000;\n"
    "  mov.f32 \t%f1216, %f1217;\n"
    "  @%p69 bra \t$L__BB22_117;\n"
    "  mul.wide.s32 \t%rd448, %r74, 32;\n"
    "  cvt.s64.s32 \t%rd451, %r45;\n"
    "  add.s64 \t%rd452, %rd6, %rd451;\n"
    "  add.s64 \t%rd453, %rd452, %rd448;\n"
    "  shl.b64 \t%rd454, %rd453, 2;\n"
    "  add.s64 \t%rd455, %rd5, %rd454;\n"
    "  ld.global.f32 \t%f1216, [%rd455];\n"
    "$L__BB22_117:\n"
    "  add.s32 \t%r75, %r42, %r589;\n"
    "  setp.ge.s32 \t%p70, %r75, %r85;\n"
    "  @%p70 bra \t$L__BB22_119;\n"
    "  mul.wide.s32 \t%rd456, %r75, 32;\n"
    "  cvt.s64.s32 \t%rd459, %r46;\n"
    "  add.s64 \t%rd460, %rd6, %rd459;\n"
    "  add.s64 \t%rd461, %rd460, %rd456;\n"
    "  shl.b64 \t%rd462, %rd461, 2;\n"
    "  add.s64 \t%rd463, %rd5, %rd462;\n"
    "  ld.global.f32 \t%f1217, [%rd463];\n"
    "$L__BB22_119:\n"
    "  add.s32 \t%r76, %r43, %r589;\n"
    "  setp.ge.s32 \t%p71, %r76, %r85;\n"
    "  mov.f32 \t%f1219, 0f00000000;\n"
    "  mov.f32 \t%f1218, %f1219;\n"
    "  @%p71 bra \t$L__BB22_121;\n"
    "  mul.wide.s32 \t%rd464, %r76, 32;\n"
    "  cvt.s64.s32 \t%rd467, %r47;\n"
    "  add.s64 \t%rd468, %rd6, %rd467;\n"
    "  add.s64 \t%rd469, %rd468, %rd464;\n"
    "  shl.b64 \t%rd470, %rd469, 2;\n"
    "  add.s64 \t%rd471, %rd5, %rd470;\n"
    "  ld.global.f32 \t%f1218, [%rd471];\n"
    "$L__BB22_121:\n"
    "  add.s32 \t%r77, %r44, %r589;\n"
    "  setp.ge.s32 \t%p72, %r77, %r85;\n"
    "  @%p72 bra \t$L__BB22_123;\n"
    "  mul.wide.s32 \t%rd472, %r77, 32;\n"
    "  cvt.s64.s32 \t%rd475, %r48;\n"
    "  add.s64 \t%rd476, %rd6, %rd475;\n"
    "  add.s64 \t%rd477, %rd476, %rd472;\n"
    "  shl.b64 \t%rd478, %rd477, 2;\n"
    "  add.s64 \t%rd479, %rd5, %rd478;\n"
    "  ld.global.f32 \t%f1219, [%rd479];\n"
    "  bra.uni \t$L__BB22_123;\n"
    "$L__BB22_91:\n"
    "  add.s32 \t%r287, %r4, %r589;\n"
    "  setp.ge.s32 \t%p57, %r287, %r85;\n"
    "  mov.f32 \t%f1213, 0f00000000;\n"
    "  mov.f32 \t%f1212, %f1213;\n"
    "  @%p57 bra \t$L__BB22_93;\n"
    "  mul.wide.s32 \t%rd384, %r287, 32;\n"
    "  add.s64 \t%rd385, %rd14, %rd384;\n"
    "  shl.b64 \t%rd386, %rd385, 1;\n"
    "  add.s64 \t%rd387, %rd5, %rd386;\n"
    "  ld.global.u16 \t%r289, [%rd387];\n"
    "  shl.b32 \t%r290, %r289, 16;\n"
    "  mov.b32 \t%f1212, %r290;\n"
    "$L__BB22_93:\n"
    "  add.s32 \t%r64, %r18, %r589;\n"
    "  setp.ge.s32 \t%p58, %r64, %r85;\n"
    "  @%p58 bra \t$L__BB22_95;\n"
    "  mul.wide.s32 \t%rd388, %r64, 32;\n"
    "  add.s64 \t%rd389, %rd15, %rd388;\n"
    "  shl.b64 \t%rd390, %rd389, 1;\n"
    "  add.s64 \t%rd391, %rd5, %rd390;\n"
    "  ld.global.u16 \t%r291, [%rd391];\n"
    "  shl.b32 \t%r292, %r291, 16;\n"
    "  mov.b32 \t%f1213, %r292;\n"
    "$L__BB22_95:\n"
    "  add.s32 \t%r65, %r19, %r589;\n"
    "  setp.ge.s32 \t%p59, %r65, %r85;\n"
    "  mov.f32 \t%f1215, 0f00000000;\n"
    "  mov.f32 \t%f1214, %f1215;\n"
    "  @%p59 bra \t$L__BB22_97;\n"
    "  mul.wide.s32 \t%rd392, %r65, 32;\n"
    "  add.s64 \t%rd393, %rd16, %rd392;\n"
    "  shl.b64 \t%rd394, %rd393, 1;\n"
    "  add.s64 \t%rd395, %rd5, %rd394;\n"
    "  ld.global.u16 \t%r293, [%rd395];\n"
    "  shl.b32 \t%r294, %r293, 16;\n"
    "  mov.b32 \t%f1214, %r294;\n"
    "$L__BB22_97:\n"
    "  add.s32 \t%r66, %r20, %r589;\n"
    "  setp.ge.s32 \t%p60, %r66, %r85;\n"
    "  @%p60 bra \t$L__BB22_99;\n"
    "  mul.wide.s32 \t%rd396, %r66, 32;\n"
    "  add.s64 \t%rd397, %rd17, %rd396;\n"
    "  shl.b64 \t%rd398, %rd397, 1;\n"
    "  add.s64 \t%rd399, %rd5, %rd398;\n"
    "  ld.global.u16 \t%r295, [%rd399];\n"
    "  shl.b32 \t%r296, %r295, 16;\n"
    "  mov.b32 \t%f1215, %r296;\n"
    "$L__BB22_99:\n"
    "  add.s32 \t%r67, %r41, %r589;\n"
    "  setp.ge.s32 \t%p61, %r67, %r85;\n"
    "  mov.f32 \t%f1217, 0f00000000;\n"
    "  mov.f32 \t%f1216, %f1217;\n"
    "  @%p61 bra \t$L__BB22_101;\n"
    "  mul.wide.s32 \t%rd400, %r67, 32;\n"
    "  cvt.s64.s32 \t%rd403, %r45;\n"
    "  add.s64 \t%rd404, %rd6, %rd403;\n"
    "  add.s64 \t%rd405, %rd404, %rd400;\n"
    "  shl.b64 \t%rd406, %rd405, 1;\n"
    "  add.s64 \t%rd407, %rd5, %rd406;\n"
    "  ld.global.u16 \t%r298, [%rd407];\n"
    "  shl.b32 \t%r299, %r298, 16;\n"
    "  mov.b32 \t%f1216, %r299;\n"
    "$L__BB22_101:\n"
    "  add.s32 \t%r68, %r42, %r589;\n"
    "  setp.ge.s32 \t%p62, %r68, %r85;\n"
    "  @%p62 bra \t$L__BB22_103;\n"
    "  mul.wide.s32 \t%rd408, %r68, 32;\n"
    "  cvt.s64.s32 \t%rd411, %r46;\n"
    "  add.s64 \t%rd412, %rd6, %rd411;\n"
    "  add.s64 \t%rd413, %rd412, %rd408;\n"
    "  shl.b64 \t%rd414, %rd413, 1;\n"
    "  add.s64 \t%rd415, %rd5, %rd414;\n"
    "  ld.global.u16 \t%r301, [%rd415];\n"
    "  shl.b32 \t%r302, %r301, 16;\n"
    "  mov.b32 \t%f1217, %r302;\n"
    "$L__BB22_103:\n"
    "  add.s32 \t%r69, %r43, %r589;\n"
    "  setp.ge.s32 \t%p63, %r69, %r85;\n"
    "  mov.f32 \t%f1219, 0f00000000;\n"
    "  mov.f32 \t%f1218, %f1219;\n"
    "  @%p63 bra \t$L__BB22_105;\n"
    "  mul.wide.s32 \t%rd416, %r69, 32;\n"
    "  cvt.s64.s32 \t%rd419, %r47;\n"
    "  add.s64 \t%rd420, %rd6, %rd419;\n"
    "  add.s64 \t%rd421, %rd420, %rd416;\n"
    "  shl.b64 \t%rd422, %rd421, 1;\n"
    "  add.s64 \t%rd423, %rd5, %rd422;\n"
    "  ld.global.u16 \t%r304, [%rd423];\n"
    "  shl.b32 \t%r305, %r304, 16;\n"
    "  mov.b32 \t%f1218, %r305;\n"
    "$L__BB22_105:\n"
    "  add.s32 \t%r70, %r44, %r589;\n"
    "  setp.ge.s32 \t%p64, %r70, %r85;\n"
    "  @%p64 bra \t$L__BB22_123;\n"
    "  mul.wide.s32 \t%rd424, %r70, 32;\n"
    "  cvt.s64.s32 \t%rd427, %r48;\n"
    "  add.s64 \t%rd428, %rd6, %rd427;\n"
    "  add.s64 \t%rd429, %rd428, %rd424;\n"
    "  shl.b64 \t%rd430, %rd429, 1;\n"
    "  add.s64 \t%rd431, %rd5, %rd430;\n"
    "  ld.global.u16 \t%r307, [%rd431];\n"
    "  shl.b32 \t%r308, %r307, 16;\n"
    "  mov.b32 \t%f1219, %r308;\n"
    "$L__BB22_123:\n"
    "  mad.lo.s32 \t%r588, %r44, 36, %r48;\n"
    "  mul.wide.s32 \t%rd537, %r588, 4;\n"
    "  mad.lo.s32 \t%r587, %r43, 36, %r47;\n"
    "  mul.wide.s32 \t%rd536, %r587, 4;\n"
    "  mad.lo.s32 \t%r586, %r42, 36, %r46;\n"
    "  mul.wide.s32 \t%rd535, %r586, 4;\n"
    "  mad.lo.s32 \t%r585, %r41, 36, %r45;\n"
    "  mul.wide.s32 \t%rd534, %r585, 4;\n"
    "  setp.lt.s32 \t%p73, %r207, %r85;\n"
    "  add.s64 \t%rd482, %rd239, %rd100;\n"
    "  st.shared.f32 \t[%rd482], %f1212;\n"
    "  add.s64 \t%rd484, %rd239, %rd103;\n"
    "  st.shared.f32 \t[%rd484], %f1213;\n"
    "  add.s64 \t%rd486, %rd239, %rd105;\n"
    "  st.shared.f32 \t[%rd486], %f1214;\n"
    "  add.s64 \t%rd488, %rd239, %rd107;\n"
    "  st.shared.f32 \t[%rd488], %f1215;\n"
    "  add.s64 \t%rd490, %rd239, %rd534;\n"
    "  st.shared.f32 \t[%rd490], %f1216;\n"
    "  add.s64 \t%rd492, %rd239, %rd535;\n"
    "  st.shared.f32 \t[%rd492], %f1217;\n"
    "  add.s64 \t%rd494, %rd239, %rd536;\n"
    "  st.shared.f32 \t[%rd494], %f1218;\n"
    "  add.s64 \t%rd496, %rd239, %rd537;\n"
    "  st.shared.f32 \t[%rd496], %f1219;\n"
    "  bar.sync \t0;\n"
    "  add.s32 \t%r323, %r207, 1;\n"
    "  sub.s32 \t%r324, %r323, %r589;\n"
    "  sub.s32 \t%r325, %r85, %r589;\n"
    "  setp.lt.s32 \t%p74, %r324, %r325;\n"
    "  and.pred  \t%p76, %p35, %p74;\n"
    "  selp.b32 \t%r326, %r324, %r325, %p76;\n"
    "  min.s32 \t%r327, %r326, 64;\n"
    "  selp.b32 \t%r79, %r327, 0, %p73;\n"
    "  setp.ge.s32 \t%p77, %r219, %r79;\n"
    "  @%p77 bra \t$L__BB22_129;\n"
    "  mov.u32 \t%r590, %r219;\n"
    "$L__BB22_125:\n"
    ".pragma \"nounroll\";\n"
    "  mul.lo.s32 \t%r330, %r590, 36;\n"
    "  cvt.s64.s32 \t%rd18, %r330;\n"
    "  setp.eq.f32 \t%p78, %f1143, 0fFF800000;\n"
    "  @%p78 bra \t$L__BB22_128;\n"
    "  shl.b64 \t%rd497, %rd18, 2;\n"
    "  add.s64 \t%rd499, %rd182, %rd497;\n"
    "  ld.shared.v4.f32 \t{%f736, %f737, %f738, %f739}, [%rd499];\n"
    "  fma.rn.f32 \t%f740, %f494, %f736, 0f00000000;\n"
    "  fma.rn.f32 \t%f741, %f737, %f495, 0f00000000;\n"
    "  fma.rn.f32 \t%f742, %f738, %f496, 0f00000000;\n"
    "  fma.rn.f32 \t%f743, %f739, %f497, 0f00000000;\n"
    "  ld.shared.v4.f32 \t{%f744, %f745, %f746, %f747}, [%rd499+16];\n"
    "  fma.rn.f32 \t%f748, %f514, %f744, %f740;\n"
    "  fma.rn.f32 \t%f749, %f745, %f515, %f741;\n"
    "  fma.rn.f32 \t%f750, %f746, %f516, %f742;\n"
    "  fma.rn.f32 \t%f751, %f747, %f517, %f743;\n"
    "  ld.shared.v4.f32 \t{%f752, %f753, %f754, %f755}, [%rd499+32];\n"
    "  fma.rn.f32 \t%f756, %f534, %f752, %f748;\n"
    "  fma.rn.f32 \t%f757, %f753, %f535, %f749;\n"
    "  fma.rn.f32 \t%f758, %f754, %f536, %f750;\n"
    "  fma.rn.f32 \t%f759, %f755, %f537, %f751;\n"
    "  ld.shared.v4.f32 \t{%f760, %f761, %f762, %f763}, [%rd499+48];\n"
    "  fma.rn.f32 \t%f764, %f554, %f760, %f756;\n"
    "  fma.rn.f32 \t%f765, %f761, %f555, %f757;\n"
    "  fma.rn.f32 \t%f766, %f762, %f556, %f758;\n"
    "  fma.rn.f32 \t%f767, %f763, %f557, %f759;\n"
    "  ld.shared.v4.f32 \t{%f768, %f769, %f770, %f771}, [%rd499+64];\n"
    "  fma.rn.f32 \t%f772, %f574, %f768, %f764;\n"
    "  fma.rn.f32 \t%f773, %f769, %f575, %f765;\n"
    "  fma.rn.f32 \t%f774, %f770, %f576, %f766;\n"
    "  fma.rn.f32 \t%f775, %f771, %f577, %f767;\n"
    "  ld.shared.v4.f32 \t{%f776, %f777, %f778, %f779}, [%rd499+80];\n"
    "  fma.rn.f32 \t%f780, %f594, %f776, %f772;\n"
    "  fma.rn.f32 \t%f781, %f777, %f595, %f773;\n"
    "  fma.rn.f32 \t%f782, %f778, %f596, %f774;\n"
    "  fma.rn.f32 \t%f783, %f779, %f597, %f775;\n"
    "  ld.shared.v4.f32 \t{%f784, %f785, %f786, %f787}, [%rd499+96];\n"
    "  fma.rn.f32 \t%f788, %f614, %f784, %f780;\n"
    "  fma.rn.f32 \t%f789, %f785, %f615, %f781;\n"
    "  fma.rn.f32 \t%f790, %f786, %f616, %f782;\n"
    "  fma.rn.f32 \t%f791, %f787, %f617, %f783;\n"
    "  ld.shared.v4.f32 \t{%f792, %f793, %f794, %f795}, [%rd499+112];\n"
    "  fma.rn.f32 \t%f796, %f634, %f792, %f788;\n"
    "  fma.rn.f32 \t%f797, %f793, %f635, %f789;\n"
    "  fma.rn.f32 \t%f798, %f794, %f636, %f790;\n"
    "  fma.rn.f32 \t%f799, %f795, %f637, %f791;\n"
    "  add.f32 \t%f800, %f796, %f797;\n"
    "  add.f32 \t%f801, %f798, %f799;\n"
    "  add.f32 \t%f802, %f800, %f801;\n"
    "  mul.f32 \t%f294, %f802, %f455;\n"
    "  setp.eq.f32 \t%p79, %f294, 0fFF800000;\n"
    "  @%p79 bra \t$L__BB22_128;\n"
    "  sub.f32 \t%f803, %f294, %f1143;\n"
    "  mov.f32 \t%f804, 0f3F000000;\n"
    "  mov.f32 \t%f805, 0f3BBB989D;\n"
    "  fma.rn.f32 \t%f806, %f803, %f805, %f804;\n"
    "  cvt.sat.f32.f32 \t%f807, %f806;\n"
    "  mov.f32 \t%f808, 0f4B400001;\n"
    "  mov.f32 \t%f809, 0f437C0000;\n"
    "  fma.rm.f32 \t%f810, %f807, %f809, %f808;\n"
    "  add.f32 \t%f811, %f810, 0fCB40007F;\n"
    "  neg.f32 \t%f812, %f811;\n"
    "  mov.f32 \t%f813, 0f3FB8AA3B;\n"
    "  fma.rn.f32 \t%f814, %f803, %f813, %f812;\n"
    "  mov.f32 \t%f815, 0f32A57060;\n"
    "  fma.rn.f32 \t%f816, %f803, %f815, %f814;\n"
    "  ex2.approx.ftz.f32 \t%f817, %f816;\n"
    "  mov.b32 \t%r331, %f810;\n"
    "  shl.b32 \t%r332, %r331, 23;\n"
    "  mov.b32 \t%f818, %r332;\n"
    "  add.s64 \t%rd502, %rd239, %rd497;\n"
    "  ld.shared.v4.f32 \t{%f819, %f820, %f821, %f822}, [%rd502];\n"
    "  fma.rn.f32 \t%f827, %f481, %f819, 0f00000000;\n"
    "  fma.rn.f32 \t%f828, %f820, %f482, 0f00000000;\n"
    "  fma.rn.f32 \t%f829, %f821, %f483, 0f00000000;\n"
    "  fma.rn.f32 \t%f830, %f822, %f484, 0f00000000;\n"
    "  ld.shared.v4.f32 \t{%f831, %f832, %f833, %f834}, [%rd502+16];\n"
    "  fma.rn.f32 \t%f839, %f501, %f831, %f827;\n"
    "  fma.rn.f32 \t%f840, %f832, %f502, %f828;\n"
    "  fma.rn.f32 \t%f841, %f833, %f503, %f829;\n"
    "  fma.rn.f32 \t%f842, %f834, %f504, %f830;\n"
    "  ld.shared.v4.f32 \t{%f843, %f844, %f845, %f846}, [%rd502+32];\n"
    "  fma.rn.f32 \t%f851, %f521, %f843, %f839;\n"
    "  fma.rn.f32 \t%f852, %f844, %f522, %f840;\n"
    "  fma.rn.f32 \t%f853, %f845, %f523, %f841;\n"
    "  fma.rn.f32 \t%f854, %f846, %f524, %f842;\n"
    "  ld.shared.v4.f32 \t{%f855, %f856, %f857, %f858}, [%rd502+48];\n"
    "  fma.rn.f32 \t%f863, %f541, %f855, %f851;\n"
    "  fma.rn.f32 \t%f864, %f856, %f542, %f852;\n"
    "  fma.rn.f32 \t%f865, %f857, %f543, %f853;\n"
    "  fma.rn.f32 \t%f866, %f858, %f544, %f854;\n"
    "  ld.shared.v4.f32 \t{%f867, %f868, %f869, %f870}, [%rd502+64];\n"
    "  fma.rn.f32 \t%f875, %f561, %f867, %f863;\n"
    "  fma.rn.f32 \t%f876, %f868, %f562, %f864;\n"
    "  fma.rn.f32 \t%f877, %f869, %f563, %f865;\n"
    "  fma.rn.f32 \t%f878, %f870, %f564, %f866;\n"
    "  ld.shared.v4.f32 \t{%f879, %f880, %f881, %f882}, [%rd502+80];\n"
    "  fma.rn.f32 \t%f887, %f581, %f879, %f875;\n"
    "  fma.rn.f32 \t%f888, %f880, %f582, %f876;\n"
    "  fma.rn.f32 \t%f889, %f881, %f583, %f877;\n"
    "  fma.rn.f32 \t%f890, %f882, %f584, %f878;\n"
    "  ld.shared.v4.f32 \t{%f891, %f892, %f893, %f894}, [%rd502+96];\n"
    "  fma.rn.f32 \t%f899, %f601, %f891, %f887;\n"
    "  fma.rn.f32 \t%f900, %f892, %f602, %f888;\n"
    "  fma.rn.f32 \t%f901, %f893, %f603, %f889;\n"
    "  fma.rn.f32 \t%f902, %f894, %f604, %f890;\n"
    "  ld.shared.v4.f32 \t{%f903, %f904, %f905, %f906}, [%rd502+112];\n"
    "  fma.rn.f32 \t%f911, %f621, %f903, %f899;\n"
    "  fma.rn.f32 \t%f912, %f904, %f622, %f900;\n"
    "  fma.rn.f32 \t%f913, %f905, %f623, %f901;\n"
    "  fma.rn.f32 \t%f914, %f906, %f624, %f902;\n"
    "  mul.f32 \t%f915, %f817, %f818;\n"
    "  add.f32 \t%f916, %f911, %f912;\n"
    "  add.f32 \t%f917, %f913, %f914;\n"
    "  add.f32 \t%f918, %f916, %f917;\n"
    "  sub.f32 \t%f919, %f918, %f119;\n"
    "  mul.f32 \t%f920, %f915, %f919;\n"
    "  fma.rn.f32 \t%f1283, %f920, %f736, %f1283;\n"
    "  fma.rn.f32 \t%f1282, %f920, %f737, %f1282;\n"
    "  fma.rn.f32 \t%f1281, %f920, %f738, %f1281;\n"
    "  fma.rn.f32 \t%f1280, %f920, %f739, %f1280;\n"
    "  fma.rn.f32 \t%f1279, %f920, %f744, %f1279;\n"
    "  fma.rn.f32 \t%f1278, %f920, %f745, %f1278;\n"
    "  fma.rn.f32 \t%f1277, %f920, %f746, %f1277;\n"
    "  fma.rn.f32 \t%f1276, %f920, %f747, %f1276;\n"
    "  fma.rn.f32 \t%f1275, %f920, %f752, %f1275;\n"
    "  fma.rn.f32 \t%f1274, %f920, %f753, %f1274;\n"
    "  fma.rn.f32 \t%f1273, %f920, %f754, %f1273;\n"
    "  fma.rn.f32 \t%f1272, %f920, %f755, %f1272;\n"
    "  fma.rn.f32 \t%f1271, %f920, %f760, %f1271;\n"
    "  fma.rn.f32 \t%f1270, %f920, %f761, %f1270;\n"
    "  fma.rn.f32 \t%f1269, %f920, %f762, %f1269;\n"
    "  fma.rn.f32 \t%f1268, %f920, %f763, %f1268;\n"
    "  fma.rn.f32 \t%f1267, %f920, %f768, %f1267;\n"
    "  fma.rn.f32 \t%f1266, %f920, %f769, %f1266;\n"
    "  fma.rn.f32 \t%f1265, %f920, %f770, %f1265;\n"
    "  fma.rn.f32 \t%f1264, %f920, %f771, %f1264;\n"
    "  fma.rn.f32 \t%f1263, %f920, %f776, %f1263;\n"
    "  fma.rn.f32 \t%f1262, %f920, %f777, %f1262;\n"
    "  fma.rn.f32 \t%f1261, %f920, %f778, %f1261;\n"
    "  fma.rn.f32 \t%f1260, %f920, %f779, %f1260;\n"
    "  fma.rn.f32 \t%f1259, %f920, %f784, %f1259;\n"
    "  fma.rn.f32 \t%f1258, %f920, %f785, %f1258;\n"
    "  fma.rn.f32 \t%f1257, %f920, %f786, %f1257;\n"
    "  fma.rn.f32 \t%f1256, %f920, %f787, %f1256;\n"
    "  fma.rn.f32 \t%f1255, %f920, %f792, %f1255;\n"
    "  fma.rn.f32 \t%f1254, %f920, %f793, %f1254;\n"
    "  fma.rn.f32 \t%f1253, %f920, %f794, %f1253;\n"
    "  fma.rn.f32 \t%f1252, %f920, %f795, %f1252;\n"
    "$L__BB22_128:\n"
    "  add.s32 \t%r590, %r590, 8;\n"
    "  setp.lt.s32 \t%p80, %r590, %r79;\n"
    "  @%p80 bra \t$L__BB22_125;\n"
    "$L__BB22_129:\n"
    "  add.s32 \t%r589, %r589, 64;\n"
    "  setp.lt.s32 \t%p84, %r589, %r229;\n"
    "  @%p84 bra \t$L__BB22_57;\n"
    "$L__BB22_130:\n"
    "  setp.ne.s32 \t%p189, %r219, 0;\n"
    "  mov.b32 \t%r337, %f1283;\n"
    "  mov.u32 \t%r338, 31;\n"
    "  mov.u32 \t%r339, 1;\n"
    "  mov.u32 \t%r340, -1;\n"
    "  shfl.sync.bfly.b32 \t%r341|%p86, %r337, %r339, %r338, %r340;\n"
    "  mov.b32 \t%f921, %r341;\n"
    "  add.f32 \t%f922, %f1283, %f921;\n"
    "  mov.b32 \t%r342, %f1282;\n"
    "  shfl.sync.bfly.b32 \t%r343|%p87, %r342, %r339, %r338, %r340;\n"
    "  mov.b32 \t%f923, %r343;\n"
    "  add.f32 \t%f924, %f1282, %f923;\n"
    "  mov.b32 \t%r344, %f1281;\n"
    "  shfl.sync.bfly.b32 \t%r345|%p88, %r344, %r339, %r338, %r340;\n"
    "  mov.b32 \t%f925, %r345;\n"
    "  add.f32 \t%f926, %f1281, %f925;\n"
    "  mov.b32 \t%r346, %f1280;\n"
    "  shfl.sync.bfly.b32 \t%r347|%p89, %r346, %r339, %r338, %r340;\n"
    "  mov.b32 \t%f927, %r347;\n"
    "  add.f32 \t%f928, %f1280, %f927;\n"
    "  mov.b32 \t%r348, %f1279;\n"
    "  shfl.sync.bfly.b32 \t%r349|%p90, %r348, %r339, %r338, %r340;\n"
    "  mov.b32 \t%f929, %r349;\n"
    "  add.f32 \t%f930, %f1279, %f929;\n"
    "  mov.b32 \t%r350, %f1278;\n"
    "  shfl.sync.bfly.b32 \t%r351|%p91, %r350, %r339, %r338, %r340;\n"
    "  mov.b32 \t%f931, %r351;\n"
    "  add.f32 \t%f932, %f1278, %f931;\n"
    "  mov.b32 \t%r352, %f1277;\n"
    "  shfl.sync.bfly.b32 \t%r353|%p92, %r352, %r339, %r338, %r340;\n"
    "  mov.b32 \t%f933, %r353;\n"
    "  add.f32 \t%f934, %f1277, %f933;\n"
    "  mov.b32 \t%r354, %f1276;\n"
    "  shfl.sync.bfly.b32 \t%r355|%p93, %r354, %r339, %r338, %r340;\n"
    "  mov.b32 \t%f935, %r355;\n"
    "  add.f32 \t%f936, %f1276, %f935;\n"
    "  mov.b32 \t%r356, %f1275;\n"
    "  shfl.sync.bfly.b32 \t%r357|%p94, %r356, %r339, %r338, %r340;\n"
    "  mov.b32 \t%f937, %r357;\n"
    "  add.f32 \t%f938, %f1275, %f937;\n"
    "  mov.b32 \t%r358, %f1274;\n"
    "  shfl.sync.bfly.b32 \t%r359|%p95, %r358, %r339, %r338, %r340;\n"
    "  mov.b32 \t%f939, %r359;\n"
    "  add.f32 \t%f940, %f1274, %f939;\n"
    "  mov.b32 \t%r360, %f1273;\n"
    "  shfl.sync.bfly.b32 \t%r361|%p96, %r360, %r339, %r338, %r340;\n"
    "  mov.b32 \t%f941, %r361;\n"
    "  add.f32 \t%f942, %f1273, %f941;\n"
    "  mov.b32 \t%r362, %f1272;\n"
    "  shfl.sync.bfly.b32 \t%r363|%p97, %r362, %r339, %r338, %r340;\n"
    "  mov.b32 \t%f943, %r363;\n"
    "  add.f32 \t%f944, %f1272, %f943;\n"
    "  mov.b32 \t%r364, %f1271;\n"
    "  shfl.sync.bfly.b32 \t%r365|%p98, %r364, %r339, %r338, %r340;\n"
    "  mov.b32 \t%f945, %r365;\n"
    "  add.f32 \t%f946, %f1271, %f945;\n"
    "  mov.b32 \t%r366, %f1270;\n"
    "  shfl.sync.bfly.b32 \t%r367|%p99, %r366, %r339, %r338, %r340;\n"
    "  mov.b32 \t%f947, %r367;\n"
    "  add.f32 \t%f948, %f1270, %f947;\n"
    "  mov.b32 \t%r368, %f1269;\n"
    "  shfl.sync.bfly.b32 \t%r369|%p100, %r368, %r339, %r338, %r340;\n"
    "  mov.b32 \t%f949, %r369;\n"
    "  add.f32 \t%f950, %f1269, %f949;\n"
    "  mov.b32 \t%r370, %f1268;\n"
    "  shfl.sync.bfly.b32 \t%r371|%p101, %r370, %r339, %r338, %r340;\n"
    "  mov.b32 \t%f951, %r371;\n"
    "  add.f32 \t%f952, %f1268, %f951;\n"
    "  mov.b32 \t%r372, %f1267;\n"
    "  shfl.sync.bfly.b32 \t%r373|%p102, %r372, %r339, %r338, %r340;\n"
    "  mov.b32 \t%f953, %r373;\n"
    "  add.f32 \t%f954, %f1267, %f953;\n"
    "  mov.b32 \t%r374, %f1266;\n"
    "  shfl.sync.bfly.b32 \t%r375|%p103, %r374, %r339, %r338, %r340;\n"
    "  mov.b32 \t%f955, %r375;\n"
    "  add.f32 \t%f956, %f1266, %f955;\n"
    "  mov.b32 \t%r376, %f1265;\n"
    "  shfl.sync.bfly.b32 \t%r377|%p104, %r376, %r339, %r338, %r340;\n"
    "  mov.b32 \t%f957, %r377;\n"
    "  add.f32 \t%f958, %f1265, %f957;\n"
    "  mov.b32 \t%r378, %f1264;\n"
    "  shfl.sync.bfly.b32 \t%r379|%p105, %r378, %r339, %r338, %r340;\n"
    "  mov.b32 \t%f959, %r379;\n"
    "  add.f32 \t%f960, %f1264, %f959;\n"
    "  mov.b32 \t%r380, %f1263;\n"
    "  shfl.sync.bfly.b32 \t%r381|%p106, %r380, %r339, %r338, %r340;\n"
    "  mov.b32 \t%f961, %r381;\n"
    "  add.f32 \t%f962, %f1263, %f961;\n"
    "  mov.b32 \t%r382, %f1262;\n"
    "  shfl.sync.bfly.b32 \t%r383|%p107, %r382, %r339, %r338, %r340;\n"
    "  mov.b32 \t%f963, %r383;\n"
    "  add.f32 \t%f964, %f1262, %f963;\n"
    "  mov.b32 \t%r384, %f1261;\n"
    "  shfl.sync.bfly.b32 \t%r385|%p108, %r384, %r339, %r338, %r340;\n"
    "  mov.b32 \t%f965, %r385;\n"
    "  add.f32 \t%f966, %f1261, %f965;\n"
    "  mov.b32 \t%r386, %f1260;\n"
    "  shfl.sync.bfly.b32 \t%r387|%p109, %r386, %r339, %r338, %r340;\n"
    "  mov.b32 \t%f967, %r387;\n"
    "  add.f32 \t%f968, %f1260, %f967;\n"
    "  mov.b32 \t%r388, %f1259;\n"
    "  shfl.sync.bfly.b32 \t%r389|%p110, %r388, %r339, %r338, %r340;\n"
    "  mov.b32 \t%f969, %r389;\n"
    "  add.f32 \t%f970, %f1259, %f969;\n"
    "  mov.b32 \t%r390, %f1258;\n"
    "  shfl.sync.bfly.b32 \t%r391|%p111, %r390, %r339, %r338, %r340;\n"
    "  mov.b32 \t%f971, %r391;\n"
    "  add.f32 \t%f972, %f1258, %f971;\n"
    "  mov.b32 \t%r392, %f1257;\n"
    "  shfl.sync.bfly.b32 \t%r393|%p112, %r392, %r339, %r338, %r340;\n"
    "  mov.b32 \t%f973, %r393;\n"
    "  add.f32 \t%f974, %f1257, %f973;\n"
    "  mov.b32 \t%r394, %f1256;\n"
    "  shfl.sync.bfly.b32 \t%r395|%p113, %r394, %r339, %r338, %r340;\n"
    "  mov.b32 \t%f975, %r395;\n"
    "  add.f32 \t%f976, %f1256, %f975;\n"
    "  mov.b32 \t%r396, %f1255;\n"
    "  shfl.sync.bfly.b32 \t%r397|%p114, %r396, %r339, %r338, %r340;\n"
    "  mov.b32 \t%f977, %r397;\n"
    "  add.f32 \t%f978, %f1255, %f977;\n"
    "  mov.b32 \t%r398, %f1254;\n"
    "  shfl.sync.bfly.b32 \t%r399|%p115, %r398, %r339, %r338, %r340;\n"
    "  mov.b32 \t%f979, %r399;\n"
    "  add.f32 \t%f980, %f1254, %f979;\n"
    "  mov.b32 \t%r400, %f1253;\n"
    "  shfl.sync.bfly.b32 \t%r401|%p116, %r400, %r339, %r338, %r340;\n"
    "  mov.b32 \t%f981, %r401;\n"
    "  add.f32 \t%f982, %f1253, %f981;\n"
    "  mov.b32 \t%r402, %f1252;\n"
    "  shfl.sync.bfly.b32 \t%r403|%p117, %r402, %r339, %r338, %r340;\n"
    "  mov.b32 \t%f983, %r403;\n"
    "  add.f32 \t%f984, %f1252, %f983;\n"
    "  mov.b32 \t%r404, %f922;\n"
    "  mov.u32 \t%r405, 2;\n"
    "  shfl.sync.bfly.b32 \t%r406|%p118, %r404, %r405, %r338, %r340;\n"
    "  mov.b32 \t%f985, %r406;\n"
    "  add.f32 \t%f986, %f922, %f985;\n"
    "  mov.b32 \t%r407, %f924;\n"
    "  shfl.sync.bfly.b32 \t%r408|%p119, %r407, %r405, %r338, %r340;\n"
    "  mov.b32 \t%f987, %r408;\n"
    "  add.f32 \t%f988, %f924, %f987;\n"
    "  mov.b32 \t%r409, %f926;\n"
    "  shfl.sync.bfly.b32 \t%r410|%p120, %r409, %r405, %r338, %r340;\n"
    "  mov.b32 \t%f989, %r410;\n"
    "  add.f32 \t%f990, %f926, %f989;\n"
    "  mov.b32 \t%r411, %f928;\n"
    "  shfl.sync.bfly.b32 \t%r412|%p121, %r411, %r405, %r338, %r340;\n"
    "  mov.b32 \t%f991, %r412;\n"
    "  add.f32 \t%f992, %f928, %f991;\n"
    "  mov.b32 \t%r413, %f930;\n"
    "  shfl.sync.bfly.b32 \t%r414|%p122, %r413, %r405, %r338, %r340;\n"
    "  mov.b32 \t%f993, %r414;\n"
    "  add.f32 \t%f994, %f930, %f993;\n"
    "  mov.b32 \t%r415, %f932;\n"
    "  shfl.sync.bfly.b32 \t%r416|%p123, %r415, %r405, %r338, %r340;\n"
    "  mov.b32 \t%f995, %r416;\n"
    "  add.f32 \t%f996, %f932, %f995;\n"
    "  mov.b32 \t%r417, %f934;\n"
    "  shfl.sync.bfly.b32 \t%r418|%p124, %r417, %r405, %r338, %r340;\n"
    "  mov.b32 \t%f997, %r418;\n"
    "  add.f32 \t%f998, %f934, %f997;\n"
    "  mov.b32 \t%r419, %f936;\n"
    "  shfl.sync.bfly.b32 \t%r420|%p125, %r419, %r405, %r338, %r340;\n"
    "  mov.b32 \t%f999, %r420;\n"
    "  add.f32 \t%f1000, %f936, %f999;\n"
    "  mov.b32 \t%r421, %f938;\n"
    "  shfl.sync.bfly.b32 \t%r422|%p126, %r421, %r405, %r338, %r340;\n"
    "  mov.b32 \t%f1001, %r422;\n"
    "  add.f32 \t%f1002, %f938, %f1001;\n"
    "  mov.b32 \t%r423, %f940;\n"
    "  shfl.sync.bfly.b32 \t%r424|%p127, %r423, %r405, %r338, %r340;\n"
    "  mov.b32 \t%f1003, %r424;\n"
    "  add.f32 \t%f1004, %f940, %f1003;\n"
    "  mov.b32 \t%r425, %f942;\n"
    "  shfl.sync.bfly.b32 \t%r426|%p128, %r425, %r405, %r338, %r340;\n"
    "  mov.b32 \t%f1005, %r426;\n"
    "  add.f32 \t%f1006, %f942, %f1005;\n"
    "  mov.b32 \t%r427, %f944;\n"
    "  shfl.sync.bfly.b32 \t%r428|%p129, %r427, %r405, %r338, %r340;\n"
    "  mov.b32 \t%f1007, %r428;\n"
    "  add.f32 \t%f1008, %f944, %f1007;\n"
    "  mov.b32 \t%r429, %f946;\n"
    "  shfl.sync.bfly.b32 \t%r430|%p130, %r429, %r405, %r338, %r340;\n"
    "  mov.b32 \t%f1009, %r430;\n"
    "  add.f32 \t%f1010, %f946, %f1009;\n"
    "  mov.b32 \t%r431, %f948;\n"
    "  shfl.sync.bfly.b32 \t%r432|%p131, %r431, %r405, %r338, %r340;\n"
    "  mov.b32 \t%f1011, %r432;\n"
    "  add.f32 \t%f1012, %f948, %f1011;\n"
    "  mov.b32 \t%r433, %f950;\n"
    "  shfl.sync.bfly.b32 \t%r434|%p132, %r433, %r405, %r338, %r340;\n"
    "  mov.b32 \t%f1013, %r434;\n"
    "  add.f32 \t%f1014, %f950, %f1013;\n"
    "  mov.b32 \t%r435, %f952;\n"
    "  shfl.sync.bfly.b32 \t%r436|%p133, %r435, %r405, %r338, %r340;\n"
    "  mov.b32 \t%f1015, %r436;\n"
    "  add.f32 \t%f1016, %f952, %f1015;\n"
    "  mov.b32 \t%r437, %f954;\n"
    "  shfl.sync.bfly.b32 \t%r438|%p134, %r437, %r405, %r338, %r340;\n"
    "  mov.b32 \t%f1017, %r438;\n"
    "  add.f32 \t%f1018, %f954, %f1017;\n"
    "  mov.b32 \t%r439, %f956;\n"
    "  shfl.sync.bfly.b32 \t%r440|%p135, %r439, %r405, %r338, %r340;\n"
    "  mov.b32 \t%f1019, %r440;\n"
    "  add.f32 \t%f1020, %f956, %f1019;\n"
    "  mov.b32 \t%r441, %f958;\n"
    "  shfl.sync.bfly.b32 \t%r442|%p136, %r441, %r405, %r338, %r340;\n"
    "  mov.b32 \t%f1021, %r442;\n"
    "  add.f32 \t%f1022, %f958, %f1021;\n"
    "  mov.b32 \t%r443, %f960;\n"
    "  shfl.sync.bfly.b32 \t%r444|%p137, %r443, %r405, %r338, %r340;\n"
    "  mov.b32 \t%f1023, %r444;\n"
    "  add.f32 \t%f1024, %f960, %f1023;\n"
    "  mov.b32 \t%r445, %f962;\n"
    "  shfl.sync.bfly.b32 \t%r446|%p138, %r445, %r405, %r338, %r340;\n"
    "  mov.b32 \t%f1025, %r446;\n"
    "  add.f32 \t%f1026, %f962, %f1025;\n"
    "  mov.b32 \t%r447, %f964;\n"
    "  shfl.sync.bfly.b32 \t%r448|%p139, %r447, %r405, %r338, %r340;\n"
    "  mov.b32 \t%f1027, %r448;\n"
    "  add.f32 \t%f1028, %f964, %f1027;\n"
    "  mov.b32 \t%r449, %f966;\n"
    "  shfl.sync.bfly.b32 \t%r450|%p140, %r449, %r405, %r338, %r340;\n"
    "  mov.b32 \t%f1029, %r450;\n"
    "  add.f32 \t%f1030, %f966, %f1029;\n"
    "  mov.b32 \t%r451, %f968;\n"
    "  shfl.sync.bfly.b32 \t%r452|%p141, %r451, %r405, %r338, %r340;\n"
    "  mov.b32 \t%f1031, %r452;\n"
    "  add.f32 \t%f1032, %f968, %f1031;\n"
    "  mov.b32 \t%r453, %f970;\n"
    "  shfl.sync.bfly.b32 \t%r454|%p142, %r453, %r405, %r338, %r340;\n"
    "  mov.b32 \t%f1033, %r454;\n"
    "  add.f32 \t%f1034, %f970, %f1033;\n"
    "  mov.b32 \t%r455, %f972;\n"
    "  shfl.sync.bfly.b32 \t%r456|%p143, %r455, %r405, %r338, %r340;\n"
    "  mov.b32 \t%f1035, %r456;\n"
    "  add.f32 \t%f1036, %f972, %f1035;\n"
    "  mov.b32 \t%r457, %f974;\n"
    "  shfl.sync.bfly.b32 \t%r458|%p144, %r457, %r405, %r338, %r340;\n"
    "  mov.b32 \t%f1037, %r458;\n"
    "  add.f32 \t%f1038, %f974, %f1037;\n"
    "  mov.b32 \t%r459, %f976;\n"
    "  shfl.sync.bfly.b32 \t%r460|%p145, %r459, %r405, %r338, %r340;\n"
    "  mov.b32 \t%f1039, %r460;\n"
    "  add.f32 \t%f1040, %f976, %f1039;\n"
    "  mov.b32 \t%r461, %f978;\n"
    "  shfl.sync.bfly.b32 \t%r462|%p146, %r461, %r405, %r338, %r340;\n"
    "  mov.b32 \t%f1041, %r462;\n"
    "  add.f32 \t%f1042, %f978, %f1041;\n"
    "  mov.b32 \t%r463, %f980;\n"
    "  shfl.sync.bfly.b32 \t%r464|%p147, %r463, %r405, %r338, %r340;\n"
    "  mov.b32 \t%f1043, %r464;\n"
    "  add.f32 \t%f1044, %f980, %f1043;\n"
    "  mov.b32 \t%r465, %f982;\n"
    "  shfl.sync.bfly.b32 \t%r466|%p148, %r465, %r405, %r338, %r340;\n"
    "  mov.b32 \t%f1045, %r466;\n"
    "  add.f32 \t%f1046, %f982, %f1045;\n"
    "  mov.b32 \t%r467, %f984;\n"
    "  shfl.sync.bfly.b32 \t%r468|%p149, %r467, %r405, %r338, %r340;\n"
    "  mov.b32 \t%f1047, %r468;\n"
    "  add.f32 \t%f1048, %f984, %f1047;\n"
    "  mov.b32 \t%r469, %f986;\n"
    "  mov.u32 \t%r470, 4;\n"
    "  shfl.sync.bfly.b32 \t%r471|%p150, %r469, %r470, %r338, %r340;\n"
    "  mov.b32 \t%f1049, %r471;\n"
    "  add.f32 \t%f423, %f986, %f1049;\n"
    "  mov.b32 \t%r472, %f988;\n"
    "  shfl.sync.bfly.b32 \t%r473|%p151, %r472, %r470, %r338, %r340;\n"
    "  mov.b32 \t%f1050, %r473;\n"
    "  add.f32 \t%f424, %f988, %f1050;\n"
    "  mov.b32 \t%r474, %f990;\n"
    "  shfl.sync.bfly.b32 \t%r475|%p152, %r474, %r470, %r338, %r340;\n"
    "  mov.b32 \t%f1051, %r475;\n"
    "  add.f32 \t%f425, %f990, %f1051;\n"
    "  mov.b32 \t%r476, %f992;\n"
    "  shfl.sync.bfly.b32 \t%r477|%p153, %r476, %r470, %r338, %r340;\n"
    "  mov.b32 \t%f1052, %r477;\n"
    "  add.f32 \t%f426, %f992, %f1052;\n"
    "  mov.b32 \t%r478, %f994;\n"
    "  shfl.sync.bfly.b32 \t%r479|%p154, %r478, %r470, %r338, %r340;\n"
    "  mov.b32 \t%f1053, %r479;\n"
    "  add.f32 \t%f427, %f994, %f1053;\n"
    "  mov.b32 \t%r480, %f996;\n"
    "  shfl.sync.bfly.b32 \t%r481|%p155, %r480, %r470, %r338, %r340;\n"
    "  mov.b32 \t%f1054, %r481;\n"
    "  add.f32 \t%f428, %f996, %f1054;\n"
    "  mov.b32 \t%r482, %f998;\n"
    "  shfl.sync.bfly.b32 \t%r483|%p156, %r482, %r470, %r338, %r340;\n"
    "  mov.b32 \t%f1055, %r483;\n"
    "  add.f32 \t%f429, %f998, %f1055;\n"
    "  mov.b32 \t%r484, %f1000;\n"
    "  shfl.sync.bfly.b32 \t%r485|%p157, %r484, %r470, %r338, %r340;\n"
    "  mov.b32 \t%f1056, %r485;\n"
    "  add.f32 \t%f430, %f1000, %f1056;\n"
    "  mov.b32 \t%r486, %f1002;\n"
    "  shfl.sync.bfly.b32 \t%r487|%p158, %r486, %r470, %r338, %r340;\n"
    "  mov.b32 \t%f1057, %r487;\n"
    "  add.f32 \t%f431, %f1002, %f1057;\n"
    "  mov.b32 \t%r488, %f1004;\n"
    "  shfl.sync.bfly.b32 \t%r489|%p159, %r488, %r470, %r338, %r340;\n"
    "  mov.b32 \t%f1058, %r489;\n"
    "  add.f32 \t%f432, %f1004, %f1058;\n"
    "  mov.b32 \t%r490, %f1006;\n"
    "  shfl.sync.bfly.b32 \t%r491|%p160, %r490, %r470, %r338, %r340;\n"
    "  mov.b32 \t%f1059, %r491;\n"
    "  add.f32 \t%f433, %f1006, %f1059;\n"
    "  mov.b32 \t%r492, %f1008;\n"
    "  shfl.sync.bfly.b32 \t%r493|%p161, %r492, %r470, %r338, %r340;\n"
    "  mov.b32 \t%f1060, %r493;\n"
    "  add.f32 \t%f434, %f1008, %f1060;\n"
    "  mov.b32 \t%r494, %f1010;\n"
    "  shfl.sync.bfly.b32 \t%r495|%p162, %r494, %r470, %r338, %r340;\n"
    "  mov.b32 \t%f1061, %r495;\n"
    "  add.f32 \t%f435, %f1010, %f1061;\n"
    "  mov.b32 \t%r496, %f1012;\n"
    "  shfl.sync.bfly.b32 \t%r497|%p163, %r496, %r470, %r338, %r340;\n"
    "  mov.b32 \t%f1062, %r497;\n"
    "  add.f32 \t%f436, %f1012, %f1062;\n"
    "  mov.b32 \t%r498, %f1014;\n"
    "  shfl.sync.bfly.b32 \t%r499|%p164, %r498, %r470, %r338, %r340;\n"
    "  mov.b32 \t%f1063, %r499;\n"
    "  add.f32 \t%f437, %f1014, %f1063;\n"
    "  mov.b32 \t%r500, %f1016;\n"
    "  shfl.sync.bfly.b32 \t%r501|%p165, %r500, %r470, %r338, %r340;\n"
    "  mov.b32 \t%f1064, %r501;\n"
    "  add.f32 \t%f438, %f1016, %f1064;\n"
    "  mov.b32 \t%r502, %f1018;\n"
    "  shfl.sync.bfly.b32 \t%r503|%p166, %r502, %r470, %r338, %r340;\n"
    "  mov.b32 \t%f1065, %r503;\n"
    "  add.f32 \t%f439, %f1018, %f1065;\n"
    "  mov.b32 \t%r504, %f1020;\n"
    "  shfl.sync.bfly.b32 \t%r505|%p167, %r504, %r470, %r338, %r340;\n"
    "  mov.b32 \t%f1066, %r505;\n"
    "  add.f32 \t%f440, %f1020, %f1066;\n"
    "  mov.b32 \t%r506, %f1022;\n"
    "  shfl.sync.bfly.b32 \t%r507|%p168, %r506, %r470, %r338, %r340;\n"
    "  mov.b32 \t%f1067, %r507;\n"
    "  add.f32 \t%f441, %f1022, %f1067;\n"
    "  mov.b32 \t%r508, %f1024;\n"
    "  shfl.sync.bfly.b32 \t%r509|%p169, %r508, %r470, %r338, %r340;\n"
    "  mov.b32 \t%f1068, %r509;\n"
    "  add.f32 \t%f442, %f1024, %f1068;\n"
    "  mov.b32 \t%r510, %f1026;\n"
    "  shfl.sync.bfly.b32 \t%r511|%p170, %r510, %r470, %r338, %r340;\n"
    "  mov.b32 \t%f1069, %r511;\n"
    "  add.f32 \t%f443, %f1026, %f1069;\n"
    "  mov.b32 \t%r512, %f1028;\n"
    "  shfl.sync.bfly.b32 \t%r513|%p171, %r512, %r470, %r338, %r340;\n"
    "  mov.b32 \t%f1070, %r513;\n"
    "  add.f32 \t%f444, %f1028, %f1070;\n"
    "  mov.b32 \t%r514, %f1030;\n"
    "  shfl.sync.bfly.b32 \t%r515|%p172, %r514, %r470, %r338, %r340;\n"
    "  mov.b32 \t%f1071, %r515;\n"
    "  add.f32 \t%f445, %f1030, %f1071;\n"
    "  mov.b32 \t%r516, %f1032;\n"
    "  shfl.sync.bfly.b32 \t%r517|%p173, %r516, %r470, %r338, %r340;\n"
    "  mov.b32 \t%f1072, %r517;\n"
    "  add.f32 \t%f446, %f1032, %f1072;\n"
    "  mov.b32 \t%r518, %f1034;\n"
    "  shfl.sync.bfly.b32 \t%r519|%p174, %r518, %r470, %r338, %r340;\n"
    "  mov.b32 \t%f1073, %r519;\n"
    "  add.f32 \t%f447, %f1034, %f1073;\n"
    "  mov.b32 \t%r520, %f1036;\n"
    "  shfl.sync.bfly.b32 \t%r521|%p175, %r520, %r470, %r338, %r340;\n"
    "  mov.b32 \t%f1074, %r521;\n"
    "  add.f32 \t%f448, %f1036, %f1074;\n"
    "  mov.b32 \t%r522, %f1038;\n"
    "  shfl.sync.bfly.b32 \t%r523|%p176, %r522, %r470, %r338, %r340;\n"
    "  mov.b32 \t%f1075, %r523;\n"
    "  add.f32 \t%f449, %f1038, %f1075;\n"
    "  mov.b32 \t%r524, %f1040;\n"
    "  shfl.sync.bfly.b32 \t%r525|%p177, %r524, %r470, %r338, %r340;\n"
    "  mov.b32 \t%f1076, %r525;\n"
    "  add.f32 \t%f450, %f1040, %f1076;\n"
    "  mov.b32 \t%r526, %f1042;\n"
    "  shfl.sync.bfly.b32 \t%r527|%p178, %r526, %r470, %r338, %r340;\n"
    "  mov.b32 \t%f1077, %r527;\n"
    "  add.f32 \t%f451, %f1042, %f1077;\n"
    "  mov.b32 \t%r528, %f1044;\n"
    "  shfl.sync.bfly.b32 \t%r529|%p179, %r528, %r470, %r338, %r340;\n"
    "  mov.b32 \t%f1078, %r529;\n"
    "  add.f32 \t%f452, %f1044, %f1078;\n"
    "  mov.b32 \t%r530, %f1046;\n"
    "  shfl.sync.bfly.b32 \t%r531|%p180, %r530, %r470, %r338, %r340;\n"
    "  mov.b32 \t%f1079, %r531;\n"
    "  add.f32 \t%f453, %f1046, %f1079;\n"
    "  mov.b32 \t%r532, %f1048;\n"
    "  shfl.sync.bfly.b32 \t%r533|%p181, %r532, %r470, %r338, %r340;\n"
    "  mov.b32 \t%f1080, %r533;\n"
    "  add.f32 \t%f454, %f1048, %f1080;\n"
    "  bar.sync \t0;\n"
    "  @%p189 bra \t$L__BB22_132;\n"
    "  mul.f32 \t%f1081, %f426, %f455;\n"
    "  mul.f32 \t%f1082, %f425, %f455;\n"
    "  mul.f32 \t%f1083, %f424, %f455;\n"
    "  mul.f32 \t%f1084, %f423, %f455;\n"
    "  st.shared.v4.f32 \t[%rd249], {%f1084, %f1083, %f1082, %f1081};\n"
    "$L__BB22_132:\n"
    "  setp.ne.s32 \t%p182, %r219, 1;\n"
    "  @%p182 bra \t$L__BB22_134;\n"
    "  mul.f32 \t%f1085, %f430, %f455;\n"
    "  mul.f32 \t%f1086, %f429, %f455;\n"
    "  mul.f32 \t%f1087, %f428, %f455;\n"
    "  mul.f32 \t%f1088, %f427, %f455;\n"
    "  st.shared.v4.f32 \t[%rd249+16], {%f1088, %f1087, %f1086, %f1085};\n"
    "$L__BB22_134:\n"
    "  setp.ne.s32 \t%p183, %r219, 2;\n"
    "  @%p183 bra \t$L__BB22_136;\n"
    "  mul.f32 \t%f1089, %f434, %f455;\n"
    "  mul.f32 \t%f1090, %f433, %f455;\n"
    "  mul.f32 \t%f1091, %f432, %f455;\n"
    "  mul.f32 \t%f1092, %f431, %f455;\n"
    "  st.shared.v4.f32 \t[%rd249+32], {%f1092, %f1091, %f1090, %f1089};\n"
    "$L__BB22_136:\n"
    "  setp.ne.s32 \t%p184, %r219, 3;\n"
    "  @%p184 bra \t$L__BB22_138;\n"
    "  mul.f32 \t%f1093, %f438, %f455;\n"
    "  mul.f32 \t%f1094, %f437, %f455;\n"
    "  mul.f32 \t%f1095, %f436, %f455;\n"
    "  mul.f32 \t%f1096, %f435, %f455;\n"
    "  st.shared.v4.f32 \t[%rd249+48], {%f1096, %f1095, %f1094, %f1093};\n"
    "$L__BB22_138:\n"
    "  setp.ne.s32 \t%p185, %r219, 4;\n"
    "  @%p185 bra \t$L__BB22_140;\n"
    "  mul.f32 \t%f1097, %f442, %f455;\n"
    "  mul.f32 \t%f1098, %f441, %f455;\n"
    "  mul.f32 \t%f1099, %f440, %f455;\n"
    "  mul.f32 \t%f1100, %f439, %f455;\n"
    "  st.shared.v4.f32 \t[%rd249+64], {%f1100, %f1099, %f1098, %f1097};\n"
    "$L__BB22_140:\n"
    "  setp.ne.s32 \t%p186, %r219, 5;\n"
    "  @%p186 bra \t$L__BB22_142;\n"
    "  mul.f32 \t%f1101, %f446, %f455;\n"
    "  mul.f32 \t%f1102, %f445, %f455;\n"
    "  mul.f32 \t%f1103, %f444, %f455;\n"
    "  mul.f32 \t%f1104, %f443, %f455;\n"
    "  st.shared.v4.f32 \t[%rd249+80], {%f1104, %f1103, %f1102, %f1101};\n"
    "$L__BB22_142:\n"
    "  setp.ne.s32 \t%p187, %r219, 6;\n"
    "  @%p187 bra \t$L__BB22_144;\n"
    "  mul.f32 \t%f1105, %f450, %f455;\n"
    "  mul.f32 \t%f1106, %f449, %f455;\n"
    "  mul.f32 \t%f1107, %f448, %f455;\n"
    "  mul.f32 \t%f1108, %f447, %f455;\n"
    "  st.shared.v4.f32 \t[%rd249+96], {%f1108, %f1107, %f1106, %f1105};\n"
    "$L__BB22_144:\n"
    "  setp.ne.s32 \t%p188, %r219, 7;\n"
    "  @%p188 bra \t$L__BB22_146;\n"
    "  mul.f32 \t%f1109, %f454, %f455;\n"
    "  mul.f32 \t%f1110, %f453, %f455;\n"
    "  mul.f32 \t%f1111, %f452, %f455;\n"
    "  mul.f32 \t%f1112, %f451, %f455;\n"
    "  st.shared.v4.f32 \t[%rd249+112], {%f1112, %f1111, %f1110, %f1109};\n"
    "$L__BB22_146:\n"
    "  mov.u32 \t%r584, %ctaid.x;\n"
    "  shl.b32 \t%r583, %r584, 5;\n"
    "  ld.param.u32 \t%r582, [alien_xf_attn_bwd_dq_param_8];\n"
    "  ld.param.u64 \t%rd533, [alien_xf_attn_bwd_dq_param_7];\n"
    "  mov.u64 \t%rd532, _ZZ20alien_xf_attn_bwd_dqE2rs;\n"
    "  ld.param.u32 \t%r581, [alien_xf_attn_bwd_dq_param_8];\n"
    "  mul.lo.s32 \t%r580, %r1, %r581;\n"
    "  mov.u32 \t%r579, %ctaid.y;\n"
    "  sub.s32 \t%r578, %r579, %r580;\n"
    "  cvt.s64.s32 \t%rd531, %r578;\n"
    "  cvt.u32.u64 \t%r572, %rd531;\n"
    "  bar.sync \t0;\n"
    "  shr.u32 \t%r573, %r87, 5;\n"
    "  and.b32  \t%r574, %r573, 1;\n"
    "  cvta.shared.u64 \t%rd530, %rd532;\n"
    "{\n"
    ".reg .b32 temp_param_reg;\n"
    ".param .b64 param0;\n"
    "  st.param.b64 \t[param0+0], %rd530;\n"
    ".param .b64 param1;\n"
    "  st.param.b64 \t[param1+0], %rd533;\n"
    ".param .b64 param2;\n"
    "  st.param.b64 \t[param2+0], %rd6;\n"
    ".param .b32 param3;\n"
    "  st.param.b32 \t[param3+0], %r583;\n"
    ".param .b32 param4;\n"
    "  st.param.b32 \t[param4+0], %r85;\n"
    ".param .b32 param5;\n"
    "  st.param.b32 \t[param5+0], 0;\n"
    ".param .b32 param6;\n"
    "  st.param.b32 \t[param6+0], %r1;\n"
    ".param .b32 param7;\n"
    "  st.param.b32 \t[param7+0], %r572;\n"
    ".param .b32 param8;\n"
    "  st.param.b32 \t[param8+0], %r581;\n"
    ".param .b32 param9;\n"
    "  st.param.b32 \t[param9+0], %r574;\n"
    "  call.uni\n"
    "  _Z12attn_unstagePKfPvxiiiiiiii,\n"
    "  (\n"
    "  param0,\n"
    "  param1,\n"
    "  param2,\n"
    "  param3,\n"
    "  param4,\n"
    "  param5,\n"
    "  param6,\n"
    "  param7,\n"
    "  param8,\n"
    "  param9\n"
    ");\n"
    "}\n"
    "  ret;\n"
    "}\n"
    ".visible .entry alien_xf_attn_bwd_dkdv(\n"
    ".param .u64 alien_xf_attn_bwd_dkdv_param_0,\n"
    ".param .u64 alien_xf_attn_bwd_dkdv_param_1,\n"
    ".param .u64 alien_xf_attn_bwd_dkdv_param_2,\n"
    ".param .u64 alien_xf_attn_bwd_dkdv_param_3,\n"
    ".param .u64 alien_xf_attn_bwd_dkdv_param_4,\n"
    ".param .u64 alien_xf_attn_bwd_dkdv_param_5,\n"
    ".param .u64 alien_xf_attn_bwd_dkdv_param_6,\n"
    ".param .u64 alien_xf_attn_bwd_dkdv_param_7,\n"
    ".param .u32 alien_xf_attn_bwd_dkdv_param_8,\n"
    ".param .u32 alien_xf_attn_bwd_dkdv_param_9,\n"
    ".param .f32 alien_xf_attn_bwd_dkdv_param_10,\n"
    ".param .u32 alien_xf_attn_bwd_dkdv_param_11,\n"
    ".param .u32 alien_xf_attn_bwd_dkdv_param_12\n"
    ")\n"
    "{\n"
    ".reg .pred \t%p<272>;\n"
    ".reg .f32 \t%f<1830>;\n"
    ".reg .b32 \t%r<752>;\n"
    ".reg .b64 \t%rd<486>;\n"
    ".shared .align 16 .b8 _ZZ22alien_xf_attn_bwd_dkdvE2qs[9216];\n"
    ".shared .align 16 .b8 _ZZ22alien_xf_attn_bwd_dkdvE2gs[9216];\n"
    ".shared .align 4 .b8 _ZZ22alien_xf_attn_bwd_dkdvE2ls[256];\n"
    ".shared .align 4 .b8 _ZZ22alien_xf_attn_bwd_dkdvE3dsm[256];\n"
    "  ld.param.u64 \t%rd37, [alien_xf_attn_bwd_dkdv_param_0];\n"
    "  ld.param.u64 \t%rd38, [alien_xf_attn_bwd_dkdv_param_1];\n"
    "  ld.param.u64 \t%rd39, [alien_xf_attn_bwd_dkdv_param_2];\n"
    "  ld.param.u64 \t%rd40, [alien_xf_attn_bwd_dkdv_param_3];\n"
    "  ld.param.u64 \t%rd33, [alien_xf_attn_bwd_dkdv_param_4];\n"
    "  ld.param.u64 \t%rd34, [alien_xf_attn_bwd_dkdv_param_5];\n"
    "  ld.param.u32 \t%r82, [alien_xf_attn_bwd_dkdv_param_8];\n"
    "  ld.param.u32 \t%r83, [alien_xf_attn_bwd_dkdv_param_9];\n"
    "  ld.param.f32 \t%f663, [alien_xf_attn_bwd_dkdv_param_10];\n"
    "  ld.param.u32 \t%r84, [alien_xf_attn_bwd_dkdv_param_11];\n"
    "  ld.param.u32 \t%r85, [alien_xf_attn_bwd_dkdv_param_12];\n"
    "  cvta.to.global.u64 \t%rd1, %rd38;\n"
    "  cvta.to.global.u64 \t%rd2, %rd39;\n"
    "  cvta.to.global.u64 \t%rd3, %rd37;\n"
    "  cvta.to.global.u64 \t%rd4, %rd40;\n"
    "  mov.u32 \t%r86, %ctaid.y;\n"
    "  div.s32 \t%r1, %r86, %r82;\n"
    "  mul.lo.s32 \t%r87, %r1, %r82;\n"
    "  sub.s32 \t%r2, %r86, %r87;\n"
    "  mov.u32 \t%r88, %ctaid.x;\n"
    "  shl.b32 \t%r3, %r88, 5;\n"
    "  mov.u32 \t%r4, %tid.x;\n"
    "  cvt.s64.s32 \t%rd5, %r83;\n"
    "  mul.wide.s32 \t%rd41, %r83, %r86;\n"
    "  shl.b64 \t%rd6, %rd41, 5;\n"
    "  and.b32  \t%r89, %r85, 2;\n"
    "  setp.eq.s32 \t%p1, %r89, 0;\n"
    "  shr.s32 \t%r90, %r4, 31;\n"
    "  shr.u32 \t%r91, %r90, 27;\n"
    "  add.s32 \t%r92, %r4, %r91;\n"
    "  shr.s32 \t%r5, %r92, 5;\n"
    "  add.s32 \t%r6, %r5, %r3;\n"
    "  @%p1 bra \t$L__BB23_9;\n"
    "  bra.uni \t$L__BB23_1;\n"
    "$L__BB23_9:\n"
    "  setp.ge.s32 \t%p6, %r6, %r83;\n"
    "  mov.f32 \t%f1451, 0f00000000;\n"
    "  mov.f32 \t%f1450, %f1451;\n"
    "  @%p6 bra \t$L__BB23_11;\n"
    "  mul.wide.s32 \t%rd66, %r6, 32;\n"
    "  and.b32  \t%r136, %r92, -32;\n"
    "  sub.s32 \t%r137, %r4, %r136;\n"
    "  cvt.s64.s32 \t%rd67, %r137;\n"
    "  add.s64 \t%rd68, %rd6, %rd67;\n"
    "  add.s64 \t%rd69, %rd68, %rd66;\n"
    "  shl.b64 \t%rd70, %rd69, 2;\n"
    "  add.s64 \t%rd71, %rd1, %rd70;\n"
    "  ld.global.f32 \t%f1450, [%rd71];\n"
    "$L__BB23_11:\n"
    "  add.s32 \t%r13, %r4, 256;\n"
    "  shr.s32 \t%r138, %r13, 31;\n"
    "  shr.u32 \t%r139, %r138, 27;\n"
    "  add.s32 \t%r140, %r13, %r139;\n"
    "  shr.s32 \t%r141, %r140, 5;\n"
    "  add.s32 \t%r14, %r141, %r3;\n"
    "  setp.ge.s32 \t%p7, %r14, %r83;\n"
    "  @%p7 bra \t$L__BB23_13;\n"
    "  mul.wide.s32 \t%rd72, %r14, 32;\n"
    "  and.b32  \t%r145, %r140, -32;\n"
    "  sub.s32 \t%r146, %r13, %r145;\n"
    "  cvt.s64.s32 \t%rd73, %r146;\n"
    "  add.s64 \t%rd74, %rd6, %rd73;\n"
    "  add.s64 \t%rd75, %rd74, %rd72;\n"
    "  shl.b64 \t%rd76, %rd75, 2;\n"
    "  add.s64 \t%rd77, %rd1, %rd76;\n"
    "  ld.global.f32 \t%f1451, [%rd77];\n"
    "$L__BB23_13:\n"
    "  add.s32 \t%r15, %r4, 512;\n"
    "  shr.s32 \t%r147, %r15, 31;\n"
    "  shr.u32 \t%r148, %r147, 27;\n"
    "  add.s32 \t%r149, %r15, %r148;\n"
    "  shr.s32 \t%r150, %r149, 5;\n"
    "  add.s32 \t%r16, %r150, %r3;\n"
    "  setp.ge.s32 \t%p8, %r16, %r83;\n"
    "  mov.f32 \t%f1453, 0f00000000;\n"
    "  mov.f32 \t%f1452, %f1453;\n"
    "  @%p8 bra \t$L__BB23_15;\n"
    "  mul.wide.s32 \t%rd78, %r16, 32;\n"
    "  and.b32  \t%r154, %r149, -32;\n"
    "  sub.s32 \t%r155, %r15, %r154;\n"
    "  cvt.s64.s32 \t%rd79, %r155;\n"
    "  add.s64 \t%rd80, %rd6, %rd79;\n"
    "  add.s64 \t%rd81, %rd80, %rd78;\n"
    "  shl.b64 \t%rd82, %rd81, 2;\n"
    "  add.s64 \t%rd83, %rd1, %rd82;\n"
    "  ld.global.f32 \t%f1452, [%rd83];\n"
    "$L__BB23_15:\n"
    "  add.s32 \t%r17, %r4, 768;\n"
    "  shr.s32 \t%r156, %r17, 31;\n"
    "  shr.u32 \t%r157, %r156, 27;\n"
    "  add.s32 \t%r158, %r17, %r157;\n"
    "  shr.s32 \t%r159, %r158, 5;\n"
    "  add.s32 \t%r18, %r159, %r3;\n"
    "  setp.ge.s32 \t%p9, %r18, %r83;\n"
    "  @%p9 bra \t$L__BB23_17;\n"
    "  mul.wide.s32 \t%rd84, %r18, 32;\n"
    "  and.b32  \t%r163, %r158, -32;\n"
    "  sub.s32 \t%r164, %r17, %r163;\n"
    "  cvt.s64.s32 \t%rd85, %r164;\n"
    "  add.s64 \t%rd86, %rd6, %rd85;\n"
    "  add.s64 \t%rd87, %rd86, %rd84;\n"
    "  shl.b64 \t%rd88, %rd87, 2;\n"
    "  add.s64 \t%rd89, %rd1, %rd88;\n"
    "  ld.global.f32 \t%f1453, [%rd89];\n"
    "  bra.uni \t$L__BB23_17;\n"
    "$L__BB23_1:\n"
    "  setp.ge.s32 \t%p2, %r6, %r83;\n"
    "  mov.f32 \t%f1451, 0f00000000;\n"
    "  mov.f32 \t%f1450, %f1451;\n"
    "  @%p2 bra \t$L__BB23_3;\n"
    "  mul.wide.s32 \t%rd42, %r6, 32;\n"
    "  and.b32  \t%r96, %r92, -32;\n"
    "  sub.s32 \t%r97, %r4, %r96;\n"
    "  cvt.s64.s32 \t%rd43, %r97;\n"
    "  add.s64 \t%rd44, %rd6, %rd43;\n"
    "  add.s64 \t%rd45, %rd44, %rd42;\n"
    "  shl.b64 \t%rd46, %rd45, 1;\n"
    "  add.s64 \t%rd47, %rd1, %rd46;\n"
    "  ld.global.u16 \t%r98, [%rd47];\n"
    "  shl.b32 \t%r99, %r98, 16;\n"
    "  mov.b32 \t%f1450, %r99;\n"
    "$L__BB23_3:\n"
    "  add.s32 \t%r7, %r4, 256;\n"
    "  shr.s32 \t%r100, %r7, 31;\n"
    "  shr.u32 \t%r101, %r100, 27;\n"
    "  add.s32 \t%r102, %r7, %r101;\n"
    "  shr.s32 \t%r103, %r102, 5;\n"
    "  add.s32 \t%r8, %r103, %r3;\n"
    "  setp.ge.s32 \t%p3, %r8, %r83;\n"
    "  @%p3 bra \t$L__BB23_5;\n"
    "  mul.wide.s32 \t%rd48, %r8, 32;\n"
    "  and.b32  \t%r107, %r102, -32;\n"
    "  sub.s32 \t%r108, %r7, %r107;\n"
    "  cvt.s64.s32 \t%rd49, %r108;\n"
    "  add.s64 \t%rd50, %rd6, %rd49;\n"
    "  add.s64 \t%rd51, %rd50, %rd48;\n"
    "  shl.b64 \t%rd52, %rd51, 1;\n"
    "  add.s64 \t%rd53, %rd1, %rd52;\n"
    "  ld.global.u16 \t%r109, [%rd53];\n"
    "  shl.b32 \t%r110, %r109, 16;\n"
    "  mov.b32 \t%f1451, %r110;\n"
    "$L__BB23_5:\n"
    "  add.s32 \t%r9, %r4, 512;\n"
    "  shr.s32 \t%r111, %r9, 31;\n"
    "  shr.u32 \t%r112, %r111, 27;\n"
    "  add.s32 \t%r113, %r9, %r112;\n"
    "  shr.s32 \t%r114, %r113, 5;\n"
    "  add.s32 \t%r10, %r114, %r3;\n"
    "  setp.ge.s32 \t%p4, %r10, %r83;\n"
    "  mov.f32 \t%f1453, 0f00000000;\n"
    "  mov.f32 \t%f1452, %f1453;\n"
    "  @%p4 bra \t$L__BB23_7;\n"
    "  mul.wide.s32 \t%rd54, %r10, 32;\n"
    "  and.b32  \t%r118, %r113, -32;\n"
    "  sub.s32 \t%r119, %r9, %r118;\n"
    "  cvt.s64.s32 \t%rd55, %r119;\n"
    "  add.s64 \t%rd56, %rd6, %rd55;\n"
    "  add.s64 \t%rd57, %rd56, %rd54;\n"
    "  shl.b64 \t%rd58, %rd57, 1;\n"
    "  add.s64 \t%rd59, %rd1, %rd58;\n"
    "  ld.global.u16 \t%r120, [%rd59];\n"
    "  shl.b32 \t%r121, %r120, 16;\n"
    "  mov.b32 \t%f1452, %r121;\n"
    "$L__BB23_7:\n"
    "  add.s32 \t%r11, %r4, 768;\n"
    "  shr.s32 \t%r122, %r11, 31;\n"
    "  shr.u32 \t%r123, %r122, 27;\n"
    "  add.s32 \t%r124, %r11, %r123;\n"
    "  shr.s32 \t%r125, %r124, 5;\n"
    "  add.s32 \t%r12, %r125, %r3;\n"
    "  setp.ge.s32 \t%p5, %r12, %r83;\n"
    "  @%p5 bra \t$L__BB23_17;\n"
    "  mul.wide.s32 \t%rd60, %r12, 32;\n"
    "  and.b32  \t%r129, %r124, -32;\n"
    "  sub.s32 \t%r130, %r11, %r129;\n"
    "  cvt.s64.s32 \t%rd61, %r130;\n"
    "  add.s64 \t%rd62, %rd6, %rd61;\n"
    "  add.s64 \t%rd63, %rd62, %rd60;\n"
    "  shl.b64 \t%rd64, %rd63, 1;\n"
    "  add.s64 \t%rd65, %rd1, %rd64;\n"
    "  ld.global.u16 \t%r131, [%rd65];\n"
    "  shl.b32 \t%r132, %r131, 16;\n"
    "  mov.b32 \t%f1453, %r132;\n"
    "$L__BB23_17:\n"
    "  add.s32 \t%r165, %r4, 256;\n"
    "  shr.s32 \t%r166, %r165, 31;\n"
    "  shr.u32 \t%r167, %r166, 27;\n"
    "  add.s32 \t%r168, %r165, %r167;\n"
    "  shr.s32 \t%r19, %r168, 5;\n"
    "  add.s32 \t%r169, %r4, 512;\n"
    "  shr.s32 \t%r170, %r169, 31;\n"
    "  shr.u32 \t%r171, %r170, 27;\n"
    "  add.s32 \t%r172, %r169, %r171;\n"
    "  shr.s32 \t%r20, %r172, 5;\n"
    "  add.s32 \t%r173, %r4, 768;\n"
    "  shr.s32 \t%r174, %r173, 31;\n"
    "  shr.u32 \t%r175, %r174, 27;\n"
    "  add.s32 \t%r176, %r173, %r175;\n"
    "  shr.s32 \t%r21, %r176, 5;\n"
    "  and.b32  \t%r180, %r92, -32;\n"
    "  sub.s32 \t%r22, %r4, %r180;\n"
    "  mad.lo.s32 \t%r181, %r5, 36, %r22;\n"
    "  cvt.s64.s32 \t%rd7, %r181;\n"
    "  mul.wide.s32 \t%rd90, %r181, 4;\n"
    "  mov.u64 \t%rd91, _ZZ22alien_xf_attn_bwd_dkdvE2qs;\n"
    "  add.s64 \t%rd8, %rd91, %rd90;\n"
    "  st.shared.f32 \t[%rd8], %f1450;\n"
    "  and.b32  \t%r182, %r168, -32;\n"
    "  sub.s32 \t%r23, %r165, %r182;\n"
    "  mad.lo.s32 \t%r183, %r19, 36, %r23;\n"
    "  cvt.s64.s32 \t%rd9, %r183;\n"
    "  mul.wide.s32 \t%rd92, %r183, 4;\n"
    "  add.s64 \t%rd10, %rd91, %rd92;\n"
    "  st.shared.f32 \t[%rd10], %f1451;\n"
    "  and.b32  \t%r184, %r172, -32;\n"
    "  sub.s32 \t%r24, %r169, %r184;\n"
    "  mad.lo.s32 \t%r185, %r20, 36, %r24;\n"
    "  cvt.s64.s32 \t%rd11, %r185;\n"
    "  mul.wide.s32 \t%rd93, %r185, 4;\n"
    "  add.s64 \t%rd12, %rd91, %rd93;\n"
    "  st.shared.f32 \t[%rd12], %f1452;\n"
    "  and.b32  \t%r186, %r176, -32;\n"
    "  sub.s32 \t%r25, %r173, %r186;\n"
    "  mad.lo.s32 \t%r187, %r21, 36, %r25;\n"
    "  cvt.s64.s32 \t%rd13, %r187;\n"
    "  mul.wide.s32 \t%rd94, %r187, 4;\n"
    "  add.s64 \t%rd14, %rd91, %rd94;\n"
    "  st.shared.f32 \t[%rd14], %f1453;\n"
    "  and.b32  \t%r188, %r85, 4;\n"
    "  setp.eq.s32 \t%p10, %r188, 0;\n"
    "  @%p10 bra \t$L__BB23_26;\n"
    "  bra.uni \t$L__BB23_18;\n"
    "$L__BB23_26:\n"
    "  setp.ge.s32 \t%p15, %r6, %r83;\n"
    "  mov.f32 \t%f1461, 0f00000000;\n"
    "  mov.f32 \t%f1460, %f1461;\n"
    "  @%p15 bra \t$L__BB23_28;\n"
    "  mul.wide.s32 \t%rd119, %r6, 32;\n"
    "  cvt.s64.s32 \t%rd120, %r22;\n"
    "  add.s64 \t%rd121, %rd6, %rd120;\n"
    "  add.s64 \t%rd122, %rd121, %rd119;\n"
    "  shl.b64 \t%rd123, %rd122, 2;\n"
    "  add.s64 \t%rd124, %rd2, %rd123;\n"
    "  ld.global.f32 \t%f1460, [%rd124];\n"
    "$L__BB23_28:\n"
    "  add.s32 \t%r29, %r19, %r3;\n"
    "  setp.ge.s32 \t%p16, %r29, %r83;\n"
    "  @%p16 bra \t$L__BB23_30;\n"
    "  mul.wide.s32 \t%rd125, %r29, 32;\n"
    "  cvt.s64.s32 \t%rd126, %r23;\n"
    "  add.s64 \t%rd127, %rd6, %rd126;\n"
    "  add.s64 \t%rd128, %rd127, %rd125;\n"
    "  shl.b64 \t%rd129, %rd128, 2;\n"
    "  add.s64 \t%rd130, %rd2, %rd129;\n"
    "  ld.global.f32 \t%f1461, [%rd130];\n"
    "$L__BB23_30:\n"
    "  add.s32 \t%r30, %r20, %r3;\n"
    "  setp.ge.s32 \t%p17, %r30, %r83;\n"
    "  mov.f32 \t%f1463, 0f00000000;\n"
    "  mov.f32 \t%f1462, %f1463;\n"
    "  @%p17 bra \t$L__BB23_32;\n"
    "  mul.wide.s32 \t%rd131, %r30, 32;\n"
    "  cvt.s64.s32 \t%rd132, %r24;\n"
    "  add.s64 \t%rd133, %rd6, %rd132;\n"
    "  add.s64 \t%rd134, %rd133, %rd131;\n"
    "  shl.b64 \t%rd135, %rd134, 2;\n"
    "  add.s64 \t%rd136, %rd2, %rd135;\n"
    "  ld.global.f32 \t%f1462, [%rd136];\n"
    "$L__BB23_32:\n"
    "  add.s32 \t%r31, %r21, %r3;\n"
    "  setp.ge.s32 \t%p18, %r31, %r83;\n"
    "  @%p18 bra \t$L__BB23_34;\n"
    "  mul.wide.s32 \t%rd137, %r31, 32;\n"
    "  cvt.s64.s32 \t%rd138, %r25;\n"
    "  add.s64 \t%rd139, %rd6, %rd138;\n"
    "  add.s64 \t%rd140, %rd139, %rd137;\n"
    "  shl.b64 \t%rd141, %rd140, 2;\n"
    "  add.s64 \t%rd142, %rd2, %rd141;\n"
    "  ld.global.f32 \t%f1463, [%rd142];\n"
    "  bra.uni \t$L__BB23_34;\n"
    "$L__BB23_18:\n"
    "  setp.ge.s32 \t%p11, %r6, %r83;\n"
    "  mov.f32 \t%f1461, 0f00000000;\n"
    "  mov.f32 \t%f1460, %f1461;\n"
    "  @%p11 bra \t$L__BB23_20;\n"
    "  mul.wide.s32 \t%rd95, %r6, 32;\n"
    "  cvt.s64.s32 \t%rd96, %r22;\n"
    "  add.s64 \t%rd97, %rd6, %rd96;\n"
    "  add.s64 \t%rd98, %rd97, %rd95;\n"
    "  shl.b64 \t%rd99, %rd98, 1;\n"
    "  add.s64 \t%rd100, %rd2, %rd99;\n"
    "  ld.global.u16 \t%r189, [%rd100];\n"
    "  shl.b32 \t%r190, %r189, 16;\n"
    "  mov.b32 \t%f1460, %r190;\n"
    "$L__BB23_20:\n"
    "  add.s32 \t%r26, %r19, %r3;\n"
    "  setp.ge.s32 \t%p12, %r26, %r83;\n"
    "  @%p12 bra \t$L__BB23_22;\n"
    "  mul.wide.s32 \t%rd101, %r26, 32;\n"
    "  cvt.s64.s32 \t%rd102, %r23;\n"
    "  add.s64 \t%rd103, %rd6, %rd102;\n"
    "  add.s64 \t%rd104, %rd103, %rd101;\n"
    "  shl.b64 \t%rd105, %rd104, 1;\n"
    "  add.s64 \t%rd106, %rd2, %rd105;\n"
    "  ld.global.u16 \t%r191, [%rd106];\n"
    "  shl.b32 \t%r192, %r191, 16;\n"
    "  mov.b32 \t%f1461, %r192;\n"
    "$L__BB23_22:\n"
    "  add.s32 \t%r27, %r20, %r3;\n"
    "  setp.ge.s32 \t%p13, %r27, %r83;\n"
    "  mov.f32 \t%f1463, 0f00000000;\n"
    "  mov.f32 \t%f1462, %f1463;\n"
    "  @%p13 bra \t$L__BB23_24;\n"
    "  mul.wide.s32 \t%rd107, %r27, 32;\n"
    "  cvt.s64.s32 \t%rd108, %r24;\n"
    "  add.s64 \t%rd109, %rd6, %rd108;\n"
    "  add.s64 \t%rd110, %rd109, %rd107;\n"
    "  shl.b64 \t%rd111, %rd110, 1;\n"
    "  add.s64 \t%rd112, %rd2, %rd111;\n"
    "  ld.global.u16 \t%r193, [%rd112];\n"
    "  shl.b32 \t%r194, %r193, 16;\n"
    "  mov.b32 \t%f1462, %r194;\n"
    "$L__BB23_24:\n"
    "  add.s32 \t%r28, %r21, %r3;\n"
    "  setp.ge.s32 \t%p14, %r28, %r83;\n"
    "  @%p14 bra \t$L__BB23_34;\n"
    "  mul.wide.s32 \t%rd113, %r28, 32;\n"
    "  cvt.s64.s32 \t%rd114, %r25;\n"
    "  add.s64 \t%rd115, %rd6, %rd114;\n"
    "  add.s64 \t%rd116, %rd115, %rd113;\n"
    "  shl.b64 \t%rd117, %rd116, 1;\n"
    "  add.s64 \t%rd118, %rd2, %rd117;\n"
    "  ld.global.u16 \t%r195, [%rd118];\n"
    "  shl.b32 \t%r196, %r195, 16;\n"
    "  mov.b32 \t%f1463, %r196;\n"
    "$L__BB23_34:\n"
    "  shl.b64 \t%rd143, %rd7, 2;\n"
    "  mov.u64 \t%rd144, _ZZ22alien_xf_attn_bwd_dkdvE2gs;\n"
    "  add.s64 \t%rd15, %rd144, %rd143;\n"
    "  st.shared.f32 \t[%rd15], %f1460;\n"
    "  shl.b64 \t%rd145, %rd9, 2;\n"
    "  add.s64 \t%rd16, %rd144, %rd145;\n"
    "  st.shared.f32 \t[%rd16], %f1461;\n"
    "  shl.b64 \t%rd146, %rd11, 2;\n"
    "  add.s64 \t%rd17, %rd144, %rd146;\n"
    "  st.shared.f32 \t[%rd17], %f1462;\n"
    "  shl.b64 \t%rd147, %rd13, 2;\n"
    "  add.s64 \t%rd18, %rd144, %rd147;\n"
    "  st.shared.f32 \t[%rd18], %f1463;\n"
    "  bar.sync \t0;\n"
    "  shr.u32 \t%r198, %r4, 3;\n"
    "  mul.lo.s32 \t%r199, %r198, 36;\n"
    "  mul.wide.s32 \t%rd148, %r199, 4;\n"
    "  add.s64 \t%rd150, %rd91, %rd148;\n"
    "  ld.shared.v4.f32 \t{%f680, %f681, %f682, %f683}, [%rd150];\n"
    "  add.s64 \t%rd151, %rd144, %rd148;\n"
    "  ld.shared.v4.f32 \t{%f684, %f685, %f686, %f687}, [%rd151];\n"
    "  ld.shared.v4.f32 \t{%f688, %f689, %f690, %f691}, [%rd150+16];\n"
    "  ld.shared.v4.f32 \t{%f692, %f693, %f694, %f695}, [%rd151+16];\n"
    "  ld.shared.v4.f32 \t{%f696, %f697, %f698, %f699}, [%rd150+32];\n"
    "  ld.shared.v4.f32 \t{%f700, %f701, %f702, %f703}, [%rd151+32];\n"
    "  ld.shared.v4.f32 \t{%f704, %f705, %f706, %f707}, [%rd150+48];\n"
    "  ld.shared.v4.f32 \t{%f708, %f709, %f710, %f711}, [%rd151+48];\n"
    "  ld.shared.v4.f32 \t{%f712, %f713, %f714, %f715}, [%rd150+64];\n"
    "  ld.shared.v4.f32 \t{%f716, %f717, %f718, %f719}, [%rd151+64];\n"
    "  ld.shared.v4.f32 \t{%f720, %f721, %f722, %f723}, [%rd150+80];\n"
    "  ld.shared.v4.f32 \t{%f724, %f725, %f726, %f727}, [%rd151+80];\n"
    "  ld.shared.v4.f32 \t{%f728, %f729, %f730, %f731}, [%rd150+96];\n"
    "  ld.shared.v4.f32 \t{%f732, %f733, %f734, %f735}, [%rd151+96];\n"
    "  ld.shared.v4.f32 \t{%f736, %f737, %f738, %f739}, [%rd150+112];\n"
    "  ld.shared.v4.f32 \t{%f740, %f741, %f742, %f743}, [%rd151+112];\n"
    "  setp.eq.s32 \t%p19, %r84, 0;\n"
    "  mov.u32 \t%r749, 0;\n"
    "  @%p19 bra \t$L__BB23_36;\n"
    "  shr.s32 \t%r200, %r3, 31;\n"
    "  shr.u32 \t%r201, %r200, 26;\n"
    "  add.s32 \t%r202, %r3, %r201;\n"
    "  and.b32  \t%r749, %r202, -64;\n"
    "$L__BB23_36:\n"
    "  setp.ge.s32 \t%p20, %r749, %r83;\n"
    "  mov.f32 \t%f1638, 0f00000000;\n"
    "  mov.f32 \t%f1639, %f1638;\n"
    "  mov.f32 \t%f1640, %f1638;\n"
    "  mov.f32 \t%f1641, %f1638;\n"
    "  mov.f32 \t%f1642, %f1638;\n"
    "  mov.f32 \t%f1643, %f1638;\n"
    "  mov.f32 \t%f1644, %f1638;\n"
    "  mov.f32 \t%f1645, %f1638;\n"
    "  mov.f32 \t%f1646, %f1638;\n"
    "  mov.f32 \t%f1647, %f1638;\n"
    "  mov.f32 \t%f1648, %f1638;\n"
    "  mov.f32 \t%f1649, %f1638;\n"
    "  mov.f32 \t%f1650, %f1638;\n"
    "  mov.f32 \t%f1651, %f1638;\n"
    "  mov.f32 \t%f1652, %f1638;\n"
    "  mov.f32 \t%f1653, %f1638;\n"
    "  mov.f32 \t%f1654, %f1638;\n"
    "  mov.f32 \t%f1655, %f1638;\n"
    "  mov.f32 \t%f1656, %f1638;\n"
    "  mov.f32 \t%f1657, %f1638;\n"
    "  mov.f32 \t%f1658, %f1638;\n"
    "  mov.f32 \t%f1659, %f1638;\n"
    "  mov.f32 \t%f1660, %f1638;\n"
    "  mov.f32 \t%f1661, %f1638;\n"
    "  mov.f32 \t%f1662, %f1638;\n"
    "  mov.f32 \t%f1663, %f1638;\n"
    "  mov.f32 \t%f1664, %f1638;\n"
    "  mov.f32 \t%f1665, %f1638;\n"
    "  mov.f32 \t%f1666, %f1638;\n"
    "  mov.f32 \t%f1667, %f1638;\n"
    "  mov.f32 \t%f1668, %f1638;\n"
    "  mov.f32 \t%f1669, %f1638;\n"
    "  mov.f32 \t%f1670, %f1638;\n"
    "  mov.f32 \t%f1671, %f1638;\n"
    "  mov.f32 \t%f1672, %f1638;\n"
    "  mov.f32 \t%f1673, %f1638;\n"
    "  mov.f32 \t%f1674, %f1638;\n"
    "  mov.f32 \t%f1675, %f1638;\n"
    "  mov.f32 \t%f1676, %f1638;\n"
    "  mov.f32 \t%f1677, %f1638;\n"
    "  mov.f32 \t%f1678, %f1638;\n"
    "  mov.f32 \t%f1679, %f1638;\n"
    "  mov.f32 \t%f1680, %f1638;\n"
    "  mov.f32 \t%f1681, %f1638;\n"
    "  mov.f32 \t%f1682, %f1638;\n"
    "  mov.f32 \t%f1683, %f1638;\n"
    "  mov.f32 \t%f1684, %f1638;\n"
    "  mov.f32 \t%f1685, %f1638;\n"
    "  mov.f32 \t%f1686, %f1638;\n"
    "  mov.f32 \t%f1687, %f1638;\n"
    "  mov.f32 \t%f1688, %f1638;\n"
    "  mov.f32 \t%f1689, %f1638;\n"
    "  mov.f32 \t%f1690, %f1638;\n"
    "  mov.f32 \t%f1691, %f1638;\n"
    "  mov.f32 \t%f1692, %f1638;\n"
    "  mov.f32 \t%f1693, %f1638;\n"
    "  mov.f32 \t%f1694, %f1638;\n"
    "  mov.f32 \t%f1695, %f1638;\n"
    "  mov.f32 \t%f1696, %f1638;\n"
    "  mov.f32 \t%f1697, %f1638;\n"
    "  mov.f32 \t%f1698, %f1638;\n"
    "  mov.f32 \t%f1699, %f1638;\n"
    "  mov.f32 \t%f1700, %f1638;\n"
    "  mov.f32 \t%f1701, %f1638;\n"
    "  @%p20 bra \t$L__BB23_117;\n"
    "  cvt.s64.s32 \t%rd152, %r1;\n"
    "  mul.lo.s64 \t%rd19, %rd152, %rd5;\n"
    "  cvt.s64.s32 \t%rd20, %r82;\n"
    "  cvt.s64.s32 \t%rd21, %r2;\n"
    "  add.s32 \t%r203, %r4, 1024;\n"
    "  shr.s32 \t%r204, %r203, 31;\n"
    "  shr.u32 \t%r205, %r204, 27;\n"
    "  add.s32 \t%r206, %r203, %r205;\n"
    "  shr.s32 \t%r34, %r206, 5;\n"
    "  add.s32 \t%r207, %r4, 1280;\n"
    "  shr.s32 \t%r208, %r207, 31;\n"
    "  shr.u32 \t%r209, %r208, 27;\n"
    "  add.s32 \t%r210, %r207, %r209;\n"
    "  shr.s32 \t%r35, %r210, 5;\n"
    "  add.s32 \t%r211, %r4, 1536;\n"
    "  shr.s32 \t%r212, %r211, 31;\n"
    "  shr.u32 \t%r213, %r212, 27;\n"
    "  add.s32 \t%r214, %r211, %r213;\n"
    "  shr.s32 \t%r36, %r214, 5;\n"
    "  add.s32 \t%r215, %r4, 1792;\n"
    "  shr.s32 \t%r216, %r215, 31;\n"
    "  shr.u32 \t%r217, %r216, 27;\n"
    "  add.s32 \t%r218, %r215, %r217;\n"
    "  shr.s32 \t%r37, %r218, 5;\n"
    "  and.b32  \t%r219, %r206, -32;\n"
    "  sub.s32 \t%r38, %r203, %r219;\n"
    "  and.b32  \t%r220, %r210, -32;\n"
    "  sub.s32 \t%r39, %r207, %r220;\n"
    "  and.b32  \t%r221, %r214, -32;\n"
    "  sub.s32 \t%r40, %r211, %r221;\n"
    "  and.b32  \t%r222, %r218, -32;\n"
    "  sub.s32 \t%r41, %r215, %r222;\n"
    "  cvt.s64.s32 \t%rd22, %r22;\n"
    "  add.s64 \t%rd23, %rd6, %rd22;\n"
    "  cvt.s64.s32 \t%rd24, %r23;\n"
    "  add.s64 \t%rd25, %rd6, %rd24;\n"
    "  cvt.s64.s32 \t%rd26, %r24;\n"
    "  add.s64 \t%rd27, %rd6, %rd26;\n"
    "  cvt.s64.s32 \t%rd28, %r25;\n"
    "  add.s64 \t%rd29, %rd6, %rd28;\n"
    "  mov.f32 \t%f1638, 0f00000000;\n"
    "  cvta.to.global.u64 \t%rd406, %rd33;\n"
    "  cvta.to.global.u64 \t%rd415, %rd34;\n"
    "$L__BB23_38:\n"
    "  and.b32  \t%r223, %r85, 1;\n"
    "  setp.eq.b32 \t%p21, %r223, 1;\n"
    "  mov.pred \t%p22, 0;\n"
    "  xor.pred  \t%p23, %p21, %p22;\n"
    "  not.pred \t%p24, %p23;\n"
    "  bar.sync \t0;\n"
    "  @%p24 bra \t$L__BB23_55;\n"
    "  bra.uni \t$L__BB23_39;\n"
    "$L__BB23_55:\n"
    "  add.s32 \t%r246, %r5, %r749;\n"
    "  setp.ge.s32 \t%p33, %r246, %r83;\n"
    "  mov.f32 \t%f1543, 0f00000000;\n"
    "  mov.f32 \t%f1542, %f1543;\n"
    "  @%p33 bra \t$L__BB23_57;\n"
    "  mul.wide.s32 \t%rd201, %r246, 32;\n"
    "  add.s64 \t%rd202, %rd23, %rd201;\n"
    "  shl.b64 \t%rd203, %rd202, 2;\n"
    "  add.s64 \t%rd204, %rd3, %rd203;\n"
    "  ld.global.f32 \t%f1542, [%rd204];\n"
    "$L__BB23_57:\n"
    "  add.s32 \t%r50, %r19, %r749;\n"
    "  setp.ge.s32 \t%p34, %r50, %r83;\n"
    "  @%p34 bra \t$L__BB23_59;\n"
    "  mul.wide.s32 \t%rd205, %r50, 32;\n"
    "  add.s64 \t%rd206, %rd25, %rd205;\n"
    "  shl.b64 \t%rd207, %rd206, 2;\n"
    "  add.s64 \t%rd208, %rd3, %rd207;\n"
    "  ld.global.f32 \t%f1543, [%rd208];\n"
    "$L__BB23_59:\n"
    "  add.s32 \t%r51, %r20, %r749;\n"
    "  setp.ge.s32 \t%p35, %r51, %r83;\n"
    "  mov.f32 \t%f1545, 0f00000000;\n"
    "  mov.f32 \t%f1544, %f1545;\n"
    "  @%p35 bra \t$L__BB23_61;\n"
    "  mul.wide.s32 \t%rd209, %r51, 32;\n"
    "  add.s64 \t%rd210, %rd27, %rd209;\n"
    "  shl.b64 \t%rd211, %rd210, 2;\n"
    "  add.s64 \t%rd212, %rd3, %rd211;\n"
    "  ld.global.f32 \t%f1544, [%rd212];\n"
    "$L__BB23_61:\n"
    "  add.s32 \t%r52, %r21, %r749;\n"
    "  setp.ge.s32 \t%p36, %r52, %r83;\n"
    "  @%p36 bra \t$L__BB23_63;\n"
    "  mul.wide.s32 \t%rd213, %r52, 32;\n"
    "  add.s64 \t%rd214, %rd29, %rd213;\n"
    "  shl.b64 \t%rd215, %rd214, 2;\n"
    "  add.s64 \t%rd216, %rd3, %rd215;\n"
    "  ld.global.f32 \t%f1545, [%rd216];\n"
    "$L__BB23_63:\n"
    "  add.s32 \t%r53, %r34, %r749;\n"
    "  setp.ge.s32 \t%p37, %r53, %r83;\n"
    "  mov.f32 \t%f1547, 0f00000000;\n"
    "  mov.f32 \t%f1546, %f1547;\n"
    "  @%p37 bra \t$L__BB23_65;\n"
    "  mul.wide.s32 \t%rd217, %r53, 32;\n"
    "  cvt.s64.s32 \t%rd220, %r38;\n"
    "  add.s64 \t%rd221, %rd6, %rd220;\n"
    "  add.s64 \t%rd222, %rd221, %rd217;\n"
    "  shl.b64 \t%rd223, %rd222, 2;\n"
    "  add.s64 \t%rd224, %rd3, %rd223;\n"
    "  ld.global.f32 \t%f1546, [%rd224];\n"
    "$L__BB23_65:\n"
    "  add.s32 \t%r54, %r35, %r749;\n"
    "  setp.ge.s32 \t%p38, %r54, %r83;\n"
    "  @%p38 bra \t$L__BB23_67;\n"
    "  mul.wide.s32 \t%rd225, %r54, 32;\n"
    "  cvt.s64.s32 \t%rd228, %r39;\n"
    "  add.s64 \t%rd229, %rd6, %rd228;\n"
    "  add.s64 \t%rd230, %rd229, %rd225;\n"
    "  shl.b64 \t%rd231, %rd230, 2;\n"
    "  add.s64 \t%rd232, %rd3, %rd231;\n"
    "  ld.global.f32 \t%f1547, [%rd232];\n"
    "$L__BB23_67:\n"
    "  add.s32 \t%r55, %r36, %r749;\n"
    "  setp.ge.s32 \t%p39, %r55, %r83;\n"
    "  mov.f32 \t%f1549, 0f00000000;\n"
    "  mov.f32 \t%f1548, %f1549;\n"
    "  @%p39 bra \t$L__BB23_69;\n"
    "  mul.wide.s32 \t%rd233, %r55, 32;\n"
    "  cvt.s64.s32 \t%rd236, %r40;\n"
    "  add.s64 \t%rd237, %rd6, %rd236;\n"
    "  add.s64 \t%rd238, %rd237, %rd233;\n"
    "  shl.b64 \t%rd239, %rd238, 2;\n"
    "  add.s64 \t%rd240, %rd3, %rd239;\n"
    "  ld.global.f32 \t%f1548, [%rd240];\n"
    "$L__BB23_69:\n"
    "  add.s32 \t%r56, %r37, %r749;\n"
    "  setp.ge.s32 \t%p40, %r56, %r83;\n"
    "  @%p40 bra \t$L__BB23_71;\n"
    "  mul.wide.s32 \t%rd241, %r56, 32;\n"
    "  cvt.s64.s32 \t%rd244, %r41;\n"
    "  add.s64 \t%rd245, %rd6, %rd244;\n"
    "  add.s64 \t%rd246, %rd245, %rd241;\n"
    "  shl.b64 \t%rd247, %rd246, 2;\n"
    "  add.s64 \t%rd248, %rd3, %rd247;\n"
    "  ld.global.f32 \t%f1549, [%rd248];\n"
    "  bra.uni \t$L__BB23_71;\n"
    "$L__BB23_39:\n"
    "  add.s32 \t%r224, %r5, %r749;\n"
    "  setp.ge.s32 \t%p25, %r224, %r83;\n"
    "  mov.f32 \t%f1543, 0f00000000;\n"
    "  mov.f32 \t%f1542, %f1543;\n"
    "  @%p25 bra \t$L__BB23_41;\n"
    "  mul.wide.s32 \t%rd153, %r224, 32;\n"
    "  add.s64 \t%rd154, %rd23, %rd153;\n"
    "  shl.b64 \t%rd155, %rd154, 1;\n"
    "  add.s64 \t%rd156, %rd3, %rd155;\n"
    "  ld.global.u16 \t%r226, [%rd156];\n"
    "  shl.b32 \t%r227, %r226, 16;\n"
    "  mov.b32 \t%f1542, %r227;\n"
    "$L__BB23_41:\n"
    "  add.s32 \t%r43, %r19, %r749;\n"
    "  setp.ge.s32 \t%p26, %r43, %r83;\n"
    "  @%p26 bra \t$L__BB23_43;\n"
    "  mul.wide.s32 \t%rd157, %r43, 32;\n"
    "  add.s64 \t%rd158, %rd25, %rd157;\n"
    "  shl.b64 \t%rd159, %rd158, 1;\n"
    "  add.s64 \t%rd160, %rd3, %rd159;\n"
    "  ld.global.u16 \t%r228, [%rd160];\n"
    "  shl.b32 \t%r229, %r228, 16;\n"
    "  mov.b32 \t%f1543, %r229;\n"
    "$L__BB23_43:\n"
    "  add.s32 \t%r44, %r20, %r749;\n"
    "  setp.ge.s32 \t%p27, %r44, %r83;\n"
    "  mov.f32 \t%f1545, 0f00000000;\n"
    "  mov.f32 \t%f1544, %f1545;\n"
    "  @%p27 bra \t$L__BB23_45;\n"
    "  mul.wide.s32 \t%rd161, %r44, 32;\n"
    "  add.s64 \t%rd162, %rd27, %rd161;\n"
    "  shl.b64 \t%rd163, %rd162, 1;\n"
    "  add.s64 \t%rd164, %rd3, %rd163;\n"
    "  ld.global.u16 \t%r230, [%rd164];\n"
    "  shl.b32 \t%r231, %r230, 16;\n"
    "  mov.b32 \t%f1544, %r231;\n"
    "$L__BB23_45:\n"
    "  add.s32 \t%r45, %r21, %r749;\n"
    "  setp.ge.s32 \t%p28, %r45, %r83;\n"
    "  @%p28 bra \t$L__BB23_47;\n"
    "  mul.wide.s32 \t%rd165, %r45, 32;\n"
    "  add.s64 \t%rd166, %rd29, %rd165;\n"
    "  shl.b64 \t%rd167, %rd166, 1;\n"
    "  add.s64 \t%rd168, %rd3, %rd167;\n"
    "  ld.global.u16 \t%r232, [%rd168];\n"
    "  shl.b32 \t%r233, %r232, 16;\n"
    "  mov.b32 \t%f1545, %r233;\n"
    "$L__BB23_47:\n"
    "  add.s32 \t%r46, %r34, %r749;\n"
    "  setp.ge.s32 \t%p29, %r46, %r83;\n"
    "  mov.f32 \t%f1547, 0f00000000;\n"
    "  mov.f32 \t%f1546, %f1547;\n"
    "  @%p29 bra \t$L__BB23_49;\n"
    "  mul.wide.s32 \t%rd169, %r46, 32;\n"
    "  cvt.s64.s32 \t%rd172, %r38;\n"
    "  add.s64 \t%rd173, %rd6, %rd172;\n"
    "  add.s64 \t%rd174, %rd173, %rd169;\n"
    "  shl.b64 \t%rd175, %rd174, 1;\n"
    "  add.s64 \t%rd176, %rd3, %rd175;\n"
    "  ld.global.u16 \t%r235, [%rd176];\n"
    "  shl.b32 \t%r236, %r235, 16;\n"
    "  mov.b32 \t%f1546, %r236;\n"
    "$L__BB23_49:\n"
    "  add.s32 \t%r47, %r35, %r749;\n"
    "  setp.ge.s32 \t%p30, %r47, %r83;\n"
    "  @%p30 bra \t$L__BB23_51;\n"
    "  mul.wide.s32 \t%rd177, %r47, 32;\n"
    "  cvt.s64.s32 \t%rd180, %r39;\n"
    "  add.s64 \t%rd181, %rd6, %rd180;\n"
    "  add.s64 \t%rd182, %rd181, %rd177;\n"
    "  shl.b64 \t%rd183, %rd182, 1;\n"
    "  add.s64 \t%rd184, %rd3, %rd183;\n"
    "  ld.global.u16 \t%r238, [%rd184];\n"
    "  shl.b32 \t%r239, %r238, 16;\n"
    "  mov.b32 \t%f1547, %r239;\n"
    "$L__BB23_51:\n"
    "  add.s32 \t%r48, %r36, %r749;\n"
    "  setp.ge.s32 \t%p31, %r48, %r83;\n"
    "  mov.f32 \t%f1549, 0f00000000;\n"
    "  mov.f32 \t%f1548, %f1549;\n"
    "  @%p31 bra \t$L__BB23_53;\n"
    "  mul.wide.s32 \t%rd185, %r48, 32;\n"
    "  cvt.s64.s32 \t%rd188, %r40;\n"
    "  add.s64 \t%rd189, %rd6, %rd188;\n"
    "  add.s64 \t%rd190, %rd189, %rd185;\n"
    "  shl.b64 \t%rd191, %rd190, 1;\n"
    "  add.s64 \t%rd192, %rd3, %rd191;\n"
    "  ld.global.u16 \t%r241, [%rd192];\n"
    "  shl.b32 \t%r242, %r241, 16;\n"
    "  mov.b32 \t%f1548, %r242;\n"
    "$L__BB23_53:\n"
    "  add.s32 \t%r49, %r37, %r749;\n"
    "  setp.ge.s32 \t%p32, %r49, %r83;\n"
    "  @%p32 bra \t$L__BB23_71;\n"
    "  mul.wide.s32 \t%rd193, %r49, 32;\n"
    "  cvt.s64.s32 \t%rd196, %r41;\n"
    "  add.s64 \t%rd197, %rd6, %rd196;\n"
    "  add.s64 \t%rd198, %rd197, %rd193;\n"
    "  shl.b64 \t%rd199, %rd198, 1;\n"
    "  add.s64 \t%rd200, %rd3, %rd199;\n"
    "  ld.global.u16 \t%r244, [%rd200];\n"
    "  shl.b32 \t%r245, %r244, 16;\n"
    "  mov.b32 \t%f1549, %r245;\n"
    "$L__BB23_71:\n"
    "  and.b32  \t%r252, %r85, 16;\n"
    "  setp.eq.s32 \t%p41, %r252, 0;\n"
    "  st.shared.f32 \t[%rd8], %f1542;\n"
    "  st.shared.f32 \t[%rd10], %f1543;\n"
    "  st.shared.f32 \t[%rd12], %f1544;\n"
    "  st.shared.f32 \t[%rd14], %f1545;\n"
    "  mad.lo.s32 \t%r253, %r34, 36, %r38;\n"
    "  mul.wide.s32 \t%rd249, %r253, 4;\n"
    "  add.s64 \t%rd251, %rd91, %rd249;\n"
    "  st.shared.f32 \t[%rd251], %f1546;\n"
    "  mad.lo.s32 \t%r254, %r35, 36, %r39;\n"
    "  mul.wide.s32 \t%rd252, %r254, 4;\n"
    "  add.s64 \t%rd253, %rd91, %rd252;\n"
    "  st.shared.f32 \t[%rd253], %f1547;\n"
    "  mad.lo.s32 \t%r255, %r36, 36, %r40;\n"
    "  mul.wide.s32 \t%rd254, %r255, 4;\n"
    "  add.s64 \t%rd255, %rd91, %rd254;\n"
    "  st.shared.f32 \t[%rd255], %f1548;\n"
    "  mad.lo.s32 \t%r256, %r37, 36, %r41;\n"
    "  mul.wide.s32 \t%rd256, %r256, 4;\n"
    "  add.s64 \t%rd257, %rd91, %rd256;\n"
    "  st.shared.f32 \t[%rd257], %f1549;\n"
    "  @%p41 bra \t$L__BB23_88;\n"
    "  bra.uni \t$L__BB23_72;\n"
    "$L__BB23_88:\n"
    "  add.s32 \t%r275, %r5, %r749;\n"
    "  setp.ge.s32 \t%p50, %r275, %r83;\n"
    "  mov.f32 \t%f1565, 0f00000000;\n"
    "  mov.f32 \t%f1564, %f1565;\n"
    "  @%p50 bra \t$L__BB23_90;\n"
    "  cvt.s64.s32 \t%rd326, %r275;\n"
    "  add.s64 \t%rd327, %rd19, %rd326;\n"
    "  mul.lo.s64 \t%rd328, %rd327, %rd20;\n"
    "  add.s64 \t%rd329, %rd328, %rd21;\n"
    "  shl.b64 \t%rd330, %rd329, 5;\n"
    "  add.s64 \t%rd331, %rd330, %rd22;\n"
    "  shl.b64 \t%rd332, %rd331, 2;\n"
    "  add.s64 \t%rd333, %rd4, %rd332;\n"
    "  ld.global.f32 \t%f1564, [%rd333];\n"
    "$L__BB23_90:\n"
    "  add.s32 \t%r64, %r19, %r749;\n"
    "  setp.ge.s32 \t%p51, %r64, %r83;\n"
    "  @%p51 bra \t$L__BB23_92;\n"
    "  cvt.s64.s32 \t%rd334, %r64;\n"
    "  add.s64 \t%rd335, %rd19, %rd334;\n"
    "  mul.lo.s64 \t%rd336, %rd335, %rd20;\n"
    "  add.s64 \t%rd337, %rd336, %rd21;\n"
    "  shl.b64 \t%rd338, %rd337, 5;\n"
    "  add.s64 \t%rd339, %rd338, %rd24;\n"
    "  shl.b64 \t%rd340, %rd339, 2;\n"
    "  add.s64 \t%rd341, %rd4, %rd340;\n"
    "  ld.global.f32 \t%f1565, [%rd341];\n"
    "$L__BB23_92:\n"
    "  add.s32 \t%r65, %r20, %r749;\n"
    "  setp.ge.s32 \t%p52, %r65, %r83;\n"
    "  mov.f32 \t%f1567, 0f00000000;\n"
    "  mov.f32 \t%f1566, %f1567;\n"
    "  @%p52 bra \t$L__BB23_94;\n"
    "  cvt.s64.s32 \t%rd342, %r65;\n"
    "  add.s64 \t%rd343, %rd19, %rd342;\n"
    "  mul.lo.s64 \t%rd344, %rd343, %rd20;\n"
    "  add.s64 \t%rd345, %rd344, %rd21;\n"
    "  shl.b64 \t%rd346, %rd345, 5;\n"
    "  add.s64 \t%rd347, %rd346, %rd26;\n"
    "  shl.b64 \t%rd348, %rd347, 2;\n"
    "  add.s64 \t%rd349, %rd4, %rd348;\n"
    "  ld.global.f32 \t%f1566, [%rd349];\n"
    "$L__BB23_94:\n"
    "  add.s32 \t%r66, %r21, %r749;\n"
    "  setp.ge.s32 \t%p53, %r66, %r83;\n"
    "  @%p53 bra \t$L__BB23_96;\n"
    "  cvt.s64.s32 \t%rd350, %r66;\n"
    "  add.s64 \t%rd351, %rd19, %rd350;\n"
    "  mul.lo.s64 \t%rd352, %rd351, %rd20;\n"
    "  add.s64 \t%rd353, %rd352, %rd21;\n"
    "  shl.b64 \t%rd354, %rd353, 5;\n"
    "  add.s64 \t%rd355, %rd354, %rd28;\n"
    "  shl.b64 \t%rd356, %rd355, 2;\n"
    "  add.s64 \t%rd357, %rd4, %rd356;\n"
    "  ld.global.f32 \t%f1567, [%rd357];\n"
    "$L__BB23_96:\n"
    "  add.s32 \t%r67, %r34, %r749;\n"
    "  setp.ge.s32 \t%p54, %r67, %r83;\n"
    "  mov.f32 \t%f1569, 0f00000000;\n"
    "  mov.f32 \t%f1568, %f1569;\n"
    "  @%p54 bra \t$L__BB23_98;\n"
    "  cvt.s64.s32 \t%rd358, %r67;\n"
    "  add.s64 \t%rd359, %rd19, %rd358;\n"
    "  mul.lo.s64 \t%rd360, %rd359, %rd20;\n"
    "  add.s64 \t%rd361, %rd360, %rd21;\n"
    "  shl.b64 \t%rd362, %rd361, 5;\n"
    "  cvt.s64.s32 \t%rd363, %r38;\n"
    "  add.s64 \t%rd364, %rd362, %rd363;\n"
    "  shl.b64 \t%rd365, %rd364, 2;\n"
    "  add.s64 \t%rd366, %rd4, %rd365;\n"
    "  ld.global.f32 \t%f1568, [%rd366];\n"
    "$L__BB23_98:\n"
    "  add.s32 \t%r68, %r35, %r749;\n"
    "  setp.ge.s32 \t%p55, %r68, %r83;\n"
    "  @%p55 bra \t$L__BB23_100;\n"
    "  cvt.s64.s32 \t%rd367, %r68;\n"
    "  add.s64 \t%rd368, %rd19, %rd367;\n"
    "  mul.lo.s64 \t%rd369, %rd368, %rd20;\n"
    "  add.s64 \t%rd370, %rd369, %rd21;\n"
    "  shl.b64 \t%rd371, %rd370, 5;\n"
    "  cvt.s64.s32 \t%rd372, %r39;\n"
    "  add.s64 \t%rd373, %rd371, %rd372;\n"
    "  shl.b64 \t%rd374, %rd373, 2;\n"
    "  add.s64 \t%rd375, %rd4, %rd374;\n"
    "  ld.global.f32 \t%f1569, [%rd375];\n"
    "$L__BB23_100:\n"
    "  add.s32 \t%r69, %r36, %r749;\n"
    "  setp.ge.s32 \t%p56, %r69, %r83;\n"
    "  mov.f32 \t%f1571, 0f00000000;\n"
    "  mov.f32 \t%f1570, %f1571;\n"
    "  @%p56 bra \t$L__BB23_102;\n"
    "  cvt.s64.s32 \t%rd376, %r69;\n"
    "  add.s64 \t%rd377, %rd19, %rd376;\n"
    "  mul.lo.s64 \t%rd378, %rd377, %rd20;\n"
    "  add.s64 \t%rd379, %rd378, %rd21;\n"
    "  shl.b64 \t%rd380, %rd379, 5;\n"
    "  cvt.s64.s32 \t%rd381, %r40;\n"
    "  add.s64 \t%rd382, %rd380, %rd381;\n"
    "  shl.b64 \t%rd383, %rd382, 2;\n"
    "  add.s64 \t%rd384, %rd4, %rd383;\n"
    "  ld.global.f32 \t%f1570, [%rd384];\n"
    "$L__BB23_102:\n"
    "  add.s32 \t%r70, %r37, %r749;\n"
    "  setp.ge.s32 \t%p57, %r70, %r83;\n"
    "  @%p57 bra \t$L__BB23_104;\n"
    "  cvt.s64.s32 \t%rd385, %r70;\n"
    "  add.s64 \t%rd386, %rd19, %rd385;\n"
    "  mul.lo.s64 \t%rd387, %rd386, %rd20;\n"
    "  add.s64 \t%rd388, %rd387, %rd21;\n"
    "  shl.b64 \t%rd389, %rd388, 5;\n"
    "  cvt.s64.s32 \t%rd390, %r41;\n"
    "  add.s64 \t%rd391, %rd389, %rd390;\n"
    "  shl.b64 \t%rd392, %rd391, 2;\n"
    "  add.s64 \t%rd393, %rd4, %rd392;\n"
    "  ld.global.f32 \t%f1571, [%rd393];\n"
    "  bra.uni \t$L__BB23_104;\n"
    "$L__BB23_72:\n"
    "  add.s32 \t%r257, %r5, %r749;\n"
    "  setp.ge.s32 \t%p42, %r257, %r83;\n"
    "  mov.f32 \t%f1565, 0f00000000;\n"
    "  mov.f32 \t%f1564, %f1565;\n"
    "  @%p42 bra \t$L__BB23_74;\n"
    "  cvt.s64.s32 \t%rd258, %r257;\n"
    "  add.s64 \t%rd259, %rd19, %rd258;\n"
    "  mul.lo.s64 \t%rd260, %rd259, %rd20;\n"
    "  add.s64 \t%rd261, %rd260, %rd21;\n"
    "  shl.b64 \t%rd262, %rd261, 5;\n"
    "  add.s64 \t%rd263, %rd262, %rd22;\n"
    "  shl.b64 \t%rd264, %rd263, 1;\n"
    "  add.s64 \t%rd265, %rd4, %rd264;\n"
    "  ld.global.u16 \t%r259, [%rd265];\n"
    "  shl.b32 \t%r260, %r259, 16;\n"
    "  mov.b32 \t%f1564, %r260;\n"
    "$L__BB23_74:\n"
    "  add.s32 \t%r57, %r19, %r749;\n"
    "  setp.ge.s32 \t%p43, %r57, %r83;\n"
    "  @%p43 bra \t$L__BB23_76;\n"
    "  cvt.s64.s32 \t%rd266, %r57;\n"
    "  add.s64 \t%rd267, %rd19, %rd266;\n"
    "  mul.lo.s64 \t%rd268, %rd267, %rd20;\n"
    "  add.s64 \t%rd269, %rd268, %rd21;\n"
    "  shl.b64 \t%rd270, %rd269, 5;\n"
    "  add.s64 \t%rd271, %rd270, %rd24;\n"
    "  shl.b64 \t%rd272, %rd271, 1;\n"
    "  add.s64 \t%rd273, %rd4, %rd272;\n"
    "  ld.global.u16 \t%r261, [%rd273];\n"
    "  shl.b32 \t%r262, %r261, 16;\n"
    "  mov.b32 \t%f1565, %r262;\n"
    "$L__BB23_76:\n"
    "  add.s32 \t%r58, %r20, %r749;\n"
    "  setp.ge.s32 \t%p44, %r58, %r83;\n"
    "  mov.f32 \t%f1567, 0f00000000;\n"
    "  mov.f32 \t%f1566, %f1567;\n"
    "  @%p44 bra \t$L__BB23_78;\n"
    "  cvt.s64.s32 \t%rd274, %r58;\n"
    "  add.s64 \t%rd275, %rd19, %rd274;\n"
    "  mul.lo.s64 \t%rd276, %rd275, %rd20;\n"
    "  add.s64 \t%rd277, %rd276, %rd21;\n"
    "  shl.b64 \t%rd278, %rd277, 5;\n"
    "  add.s64 \t%rd279, %rd278, %rd26;\n"
    "  shl.b64 \t%rd280, %rd279, 1;\n"
    "  add.s64 \t%rd281, %rd4, %rd280;\n"
    "  ld.global.u16 \t%r263, [%rd281];\n"
    "  shl.b32 \t%r264, %r263, 16;\n"
    "  mov.b32 \t%f1566, %r264;\n"
    "$L__BB23_78:\n"
    "  add.s32 \t%r59, %r21, %r749;\n"
    "  setp.ge.s32 \t%p45, %r59, %r83;\n"
    "  @%p45 bra \t$L__BB23_80;\n"
    "  cvt.s64.s32 \t%rd282, %r59;\n"
    "  add.s64 \t%rd283, %rd19, %rd282;\n"
    "  mul.lo.s64 \t%rd284, %rd283, %rd20;\n"
    "  add.s64 \t%rd285, %rd284, %rd21;\n"
    "  shl.b64 \t%rd286, %rd285, 5;\n"
    "  add.s64 \t%rd287, %rd286, %rd28;\n"
    "  shl.b64 \t%rd288, %rd287, 1;\n"
    "  add.s64 \t%rd289, %rd4, %rd288;\n"
    "  ld.global.u16 \t%r265, [%rd289];\n"
    "  shl.b32 \t%r266, %r265, 16;\n"
    "  mov.b32 \t%f1567, %r266;\n"
    "$L__BB23_80:\n"
    "  add.s32 \t%r60, %r34, %r749;\n"
    "  setp.ge.s32 \t%p46, %r60, %r83;\n"
    "  mov.f32 \t%f1569, 0f00000000;\n"
    "  mov.f32 \t%f1568, %f1569;\n"
    "  @%p46 bra \t$L__BB23_82;\n"
    "  cvt.s64.s32 \t%rd290, %r60;\n"
    "  add.s64 \t%rd291, %rd19, %rd290;\n"
    "  mul.lo.s64 \t%rd292, %rd291, %rd20;\n"
    "  add.s64 \t%rd293, %rd292, %rd21;\n"
    "  shl.b64 \t%rd294, %rd293, 5;\n"
    "  cvt.s64.s32 \t%rd295, %r38;\n"
    "  add.s64 \t%rd296, %rd294, %rd295;\n"
    "  shl.b64 \t%rd297, %rd296, 1;\n"
    "  add.s64 \t%rd298, %rd4, %rd297;\n"
    "  ld.global.u16 \t%r267, [%rd298];\n"
    "  shl.b32 \t%r268, %r267, 16;\n"
    "  mov.b32 \t%f1568, %r268;\n"
    "$L__BB23_82:\n"
    "  add.s32 \t%r61, %r35, %r749;\n"
    "  setp.ge.s32 \t%p47, %r61, %r83;\n"
    "  @%p47 bra \t$L__BB23_84;\n"
    "  cvt.s64.s32 \t%rd299, %r61;\n"
    "  add.s64 \t%rd300, %rd19, %rd299;\n"
    "  mul.lo.s64 \t%rd301, %rd300, %rd20;\n"
    "  add.s64 \t%rd302, %rd301, %rd21;\n"
    "  shl.b64 \t%rd303, %rd302, 5;\n"
    "  cvt.s64.s32 \t%rd304, %r39;\n"
    "  add.s64 \t%rd305, %rd303, %rd304;\n"
    "  shl.b64 \t%rd306, %rd305, 1;\n"
    "  add.s64 \t%rd307, %rd4, %rd306;\n"
    "  ld.global.u16 \t%r269, [%rd307];\n"
    "  shl.b32 \t%r270, %r269, 16;\n"
    "  mov.b32 \t%f1569, %r270;\n"
    "$L__BB23_84:\n"
    "  add.s32 \t%r62, %r36, %r749;\n"
    "  setp.ge.s32 \t%p48, %r62, %r83;\n"
    "  mov.f32 \t%f1571, 0f00000000;\n"
    "  mov.f32 \t%f1570, %f1571;\n"
    "  @%p48 bra \t$L__BB23_86;\n"
    "  cvt.s64.s32 \t%rd308, %r62;\n"
    "  add.s64 \t%rd309, %rd19, %rd308;\n"
    "  mul.lo.s64 \t%rd310, %rd309, %rd20;\n"
    "  add.s64 \t%rd311, %rd310, %rd21;\n"
    "  shl.b64 \t%rd312, %rd311, 5;\n"
    "  cvt.s64.s32 \t%rd313, %r40;\n"
    "  add.s64 \t%rd314, %rd312, %rd313;\n"
    "  shl.b64 \t%rd315, %rd314, 1;\n"
    "  add.s64 \t%rd316, %rd4, %rd315;\n"
    "  ld.global.u16 \t%r271, [%rd316];\n"
    "  shl.b32 \t%r272, %r271, 16;\n"
    "  mov.b32 \t%f1570, %r272;\n"
    "$L__BB23_86:\n"
    "  add.s32 \t%r63, %r37, %r749;\n"
    "  setp.ge.s32 \t%p49, %r63, %r83;\n"
    "  @%p49 bra \t$L__BB23_104;\n"
    "  cvt.s64.s32 \t%rd317, %r63;\n"
    "  add.s64 \t%rd318, %rd19, %rd317;\n"
    "  mul.lo.s64 \t%rd319, %rd318, %rd20;\n"
    "  add.s64 \t%rd320, %rd319, %rd21;\n"
    "  shl.b64 \t%rd321, %rd320, 5;\n"
    "  cvt.s64.s32 \t%rd322, %r41;\n"
    "  add.s64 \t%rd323, %rd321, %rd322;\n"
    "  shl.b64 \t%rd324, %rd323, 1;\n"
    "  add.s64 \t%rd325, %rd4, %rd324;\n"
    "  ld.global.u16 \t%r273, [%rd325];\n"
    "  shl.b32 \t%r274, %r273, 16;\n"
    "  mov.b32 \t%f1571, %r274;\n"
    "$L__BB23_104:\n"
    "  mad.lo.s32 \t%r735, %r37, 36, %r41;\n"
    "  mul.wide.s32 \t%rd482, %r735, 4;\n"
    "  mad.lo.s32 \t%r734, %r36, 36, %r40;\n"
    "  mul.wide.s32 \t%rd481, %r734, 4;\n"
    "  mad.lo.s32 \t%r733, %r35, 36, %r39;\n"
    "  mul.wide.s32 \t%rd480, %r733, 4;\n"
    "  mad.lo.s32 \t%r732, %r34, 36, %r38;\n"
    "  mul.wide.s32 \t%rd479, %r732, 4;\n"
    "  setp.gt.s32 \t%p58, %r4, 63;\n"
    "  st.shared.f32 \t[%rd15], %f1564;\n"
    "  st.shared.f32 \t[%rd16], %f1565;\n"
    "  st.shared.f32 \t[%rd17], %f1566;\n"
    "  st.shared.f32 \t[%rd18], %f1567;\n"
    "  add.s64 \t%rd396, %rd144, %rd479;\n"
    "  st.shared.f32 \t[%rd396], %f1568;\n"
    "  add.s64 \t%rd398, %rd144, %rd480;\n"
    "  st.shared.f32 \t[%rd398], %f1569;\n"
    "  add.s64 \t%rd400, %rd144, %rd481;\n"
    "  st.shared.f32 \t[%rd400], %f1570;\n"
    "  add.s64 \t%rd402, %rd144, %rd482;\n"
    "  st.shared.f32 \t[%rd402], %f1571;\n"
    "  @%p58 bra \t$L__BB23_111;\n"
    "  mov.u32 \t%r750, %r4;\n"
    "$L__BB23_106:\n"
    "  add.s32 \t%r75, %r750, %r749;\n"
    "  setp.ge.s32 \t%p59, %r75, %r83;\n"
    "  mov.f32 \t%f1573, 0f00000000;\n"
    "  mov.f32 \t%f1572, %f1573;\n"
    "  @%p59 bra \t$L__BB23_108;\n"
    "  add.s32 \t%r743, %r750, %r749;\n"
    "  cvt.s64.s32 \t%rd403, %r743;\n"
    "  add.s64 \t%rd405, %rd41, %rd403;\n"
    "  shl.b64 \t%rd407, %rd405, 2;\n"
    "  add.s64 \t%rd408, %rd406, %rd407;\n"
    "  ld.global.f32 \t%f1572, [%rd408];\n"
    "$L__BB23_108:\n"
    "  mul.wide.s32 \t%rd409, %r750, 4;\n"
    "  mov.u64 \t%rd410, _ZZ22alien_xf_attn_bwd_dkdvE2ls;\n"
    "  add.s64 \t%rd411, %rd410, %rd409;\n"
    "  st.shared.f32 \t[%rd411], %f1572;\n"
    "  @%p59 bra \t$L__BB23_110;\n"
    "  add.s32 \t%r742, %r750, %r749;\n"
    "  cvt.s64.s32 \t%rd412, %r742;\n"
    "  add.s64 \t%rd414, %rd41, %rd412;\n"
    "  shl.b64 \t%rd416, %rd414, 2;\n"
    "  add.s64 \t%rd417, %rd415, %rd416;\n"
    "  ld.global.f32 \t%f1573, [%rd417];\n"
    "$L__BB23_110:\n"
    "  cvt.s64.s32 \t%rd485, %r750;\n"
    "  mov.u32 \t%r741, %ntid.x;\n"
    "  shl.b64 \t%rd418, %rd485, 2;\n"
    "  mov.u64 \t%rd419, _ZZ22alien_xf_attn_bwd_dkdvE3dsm;\n"
    "  add.s64 \t%rd420, %rd419, %rd418;\n"
    "  st.shared.f32 \t[%rd420], %f1573;\n"
    "  add.s32 \t%r750, %r750, %r741;\n"
    "  setp.lt.s32 \t%p61, %r750, 64;\n"
    "  @%p61 bra \t$L__BB23_106;\n"
    "$L__BB23_111:\n"
    "  ld.param.u32 \t%r736, [alien_xf_attn_bwd_dkdv_param_11];\n"
    "  setp.ne.s32 \t%p62, %r736, 0;\n"
    "  add.s32 \t%r286, %r3, %r198;\n"
    "  setp.lt.s32 \t%p63, %r286, %r83;\n"
    "  bar.sync \t0;\n"
    "  setp.gt.s32 \t%p64, %r286, %r749;\n"
    "  and.pred  \t%p65, %p62, %p64;\n"
    "  sub.s32 \t%r287, %r286, %r749;\n"
    "  selp.b32 \t%r288, %r287, 0, %p65;\n"
    "  sub.s32 \t%r289, %r83, %r749;\n"
    "  min.s32 \t%r290, %r289, 64;\n"
    "  selp.b32 \t%r77, %r290, 0, %p63;\n"
    "  and.b32  \t%r291, %r4, 7;\n"
    "  add.s32 \t%r751, %r288, %r291;\n"
    "  setp.ge.s32 \t%p66, %r751, %r77;\n"
    "  @%p66 bra \t$L__BB23_116;\n"
    "$L__BB23_112:\n"
    ".pragma \"nounroll\";\n"
    "  cvt.s64.s32 \t%rd31, %r751;\n"
    "  mul.wide.s32 \t%rd421, %r751, 4;\n"
    "  mov.u64 \t%rd422, _ZZ22alien_xf_attn_bwd_dkdvE2ls;\n"
    "  add.s64 \t%rd423, %rd422, %rd421;\n"
    "  ld.shared.f32 \t%f309, [%rd423];\n"
    "  setp.eq.f32 \t%p67, %f309, 0fFF800000;\n"
    "  @%p67 bra \t$L__BB23_115;\n"
    "  mul.lo.s32 \t%r292, %r751, 36;\n"
    "  cvt.s64.s32 \t%rd32, %r292;\n"
    "  mul.wide.s32 \t%rd424, %r292, 4;\n"
    "  add.s64 \t%rd426, %rd91, %rd424;\n"
    "  ld.shared.v4.f32 \t{%f906, %f907, %f908, %f909}, [%rd426];\n"
    "  fma.rn.f32 \t%f910, %f680, %f906, 0f00000000;\n"
    "  fma.rn.f32 \t%f911, %f907, %f681, 0f00000000;\n"
    "  fma.rn.f32 \t%f912, %f908, %f682, 0f00000000;\n"
    "  fma.rn.f32 \t%f913, %f909, %f683, 0f00000000;\n"
    "  ld.shared.v4.f32 \t{%f914, %f915, %f916, %f917}, [%rd426+16];\n"
    "  fma.rn.f32 \t%f918, %f688, %f914, %f910;\n"
    "  fma.rn.f32 \t%f919, %f915, %f689, %f911;\n"
    "  fma.rn.f32 \t%f920, %f916, %f690, %f912;\n"
    "  fma.rn.f32 \t%f921, %f917, %f691, %f913;\n"
    "  ld.shared.v4.f32 \t{%f922, %f923, %f924, %f925}, [%rd426+32];\n"
    "  fma.rn.f32 \t%f926, %f696, %f922, %f918;\n"
    "  fma.rn.f32 \t%f927, %f923, %f697, %f919;\n"
    "  fma.rn.f32 \t%f928, %f924, %f698, %f920;\n"
    "  fma.rn.f32 \t%f929, %f925, %f699, %f921;\n"
    "  ld.shared.v4.f32 \t{%f930, %f931, %f932, %f933}, [%rd426+48];\n"
    "  fma.rn.f32 \t%f934, %f704, %f930, %f926;\n"
    "  fma.rn.f32 \t%f935, %f931, %f705, %f927;\n"
    "  fma.rn.f32 \t%f936, %f932, %f706, %f928;\n"
    "  fma.rn.f32 \t%f937, %f933, %f707, %f929;\n"
    "  ld.shared.v4.f32 \t{%f938, %f939, %f940, %f941}, [%rd426+64];\n"
    "  fma.rn.f32 \t%f942, %f712, %f938, %f934;\n"
    "  fma.rn.f32 \t%f943, %f939, %f713, %f935;\n"
    "  fma.rn.f32 \t%f944, %f940, %f714, %f936;\n"
    "  fma.rn.f32 \t%f945, %f941, %f715, %f937;\n"
    "  ld.shared.v4.f32 \t{%f946, %f947, %f948, %f949}, [%rd426+80];\n"
    "  fma.rn.f32 \t%f950, %f720, %f946, %f942;\n"
    "  fma.rn.f32 \t%f951, %f947, %f721, %f943;\n"
    "  fma.rn.f32 \t%f952, %f948, %f722, %f944;\n"
    "  fma.rn.f32 \t%f953, %f949, %f723, %f945;\n"
    "  ld.shared.v4.f32 \t{%f954, %f955, %f956, %f957}, [%rd426+96];\n"
    "  fma.rn.f32 \t%f958, %f728, %f954, %f950;\n"
    "  fma.rn.f32 \t%f959, %f955, %f729, %f951;\n"
    "  fma.rn.f32 \t%f960, %f956, %f730, %f952;\n"
    "  fma.rn.f32 \t%f961, %f957, %f731, %f953;\n"
    "  ld.shared.v4.f32 \t{%f962, %f963, %f964, %f965}, [%rd426+112];\n"
    "  fma.rn.f32 \t%f966, %f736, %f962, %f958;\n"
    "  fma.rn.f32 \t%f967, %f963, %f737, %f959;\n"
    "  fma.rn.f32 \t%f968, %f964, %f738, %f960;\n"
    "  fma.rn.f32 \t%f969, %f965, %f739, %f961;\n"
    "  add.f32 \t%f970, %f966, %f967;\n"
    "  add.f32 \t%f971, %f968, %f969;\n"
    "  add.f32 \t%f972, %f970, %f971;\n"
    "  mul.f32 \t%f342, %f972, %f663;\n"
    "  setp.eq.f32 \t%p68, %f342, 0fFF800000;\n"
    "  @%p68 bra \t$L__BB23_115;\n"
    "  sub.f32 \t%f973, %f342, %f309;\n"
    "  mov.f32 \t%f974, 0f3F000000;\n"
    "  mov.f32 \t%f975, 0f3BBB989D;\n"
    "  fma.rn.f32 \t%f976, %f973, %f975, %f974;\n"
    "  cvt.sat.f32.f32 \t%f977, %f976;\n"
    "  mov.f32 \t%f978, 0f4B400001;\n"
    "  mov.f32 \t%f979, 0f437C0000;\n"
    "  fma.rm.f32 \t%f980, %f977, %f979, %f978;\n"
    "  add.f32 \t%f981, %f980, 0fCB40007F;\n"
    "  neg.f32 \t%f982, %f981;\n"
    "  mov.f32 \t%f983, 0f3FB8AA3B;\n"
    "  fma.rn.f32 \t%f984, %f973, %f983, %f982;\n"
    "  mov.f32 \t%f985, 0f32A57060;\n"
    "  fma.rn.f32 \t%f986, %f973, %f985, %f984;\n"
    "  ex2.approx.ftz.f32 \t%f987, %f986;\n"
    "  mov.b32 \t%r293, %f980;\n"
    "  shl.b32 \t%r294, %r293, 23;\n"
    "  mov.b32 \t%f988, %r294;\n"
    "  shl.b64 \t%rd427, %rd32, 2;\n"
    "  add.s64 \t%rd429, %rd144, %rd427;\n"
    "  ld.shared.v4.f32 \t{%f989, %f990, %f991, %f992}, [%rd429];\n"
    "  fma.rn.f32 \t%f997, %f684, %f989, 0f00000000;\n"
    "  fma.rn.f32 \t%f998, %f990, %f685, 0f00000000;\n"
    "  fma.rn.f32 \t%f999, %f991, %f686, 0f00000000;\n"
    "  fma.rn.f32 \t%f1000, %f992, %f687, 0f00000000;\n"
    "  ld.shared.v4.f32 \t{%f1001, %f1002, %f1003, %f1004}, [%rd429+16];\n"
    "  fma.rn.f32 \t%f1009, %f692, %f1001, %f997;\n"
    "  fma.rn.f32 \t%f1010, %f1002, %f693, %f998;\n"
    "  fma.rn.f32 \t%f1011, %f1003, %f694, %f999;\n"
    "  fma.rn.f32 \t%f1012, %f1004, %f695, %f1000;\n"
    "  ld.shared.v4.f32 \t{%f1013, %f1014, %f1015, %f1016}, [%rd429+32];\n"
    "  fma.rn.f32 \t%f1021, %f700, %f1013, %f1009;\n"
    "  fma.rn.f32 \t%f1022, %f1014, %f701, %f1010;\n"
    "  fma.rn.f32 \t%f1023, %f1015, %f702, %f1011;\n"
    "  fma.rn.f32 \t%f1024, %f1016, %f703, %f1012;\n"
    "  ld.shared.v4.f32 \t{%f1025, %f1026, %f1027, %f1028}, [%rd429+48];\n"
    "  fma.rn.f32 \t%f1033, %f708, %f1025, %f1021;\n"
    "  fma.rn.f32 \t%f1034, %f1026, %f709, %f1022;\n"
    "  fma.rn.f32 \t%f1035, %f1027, %f710, %f1023;\n"
    "  fma.rn.f32 \t%f1036, %f1028, %f711, %f1024;\n"
    "  ld.shared.v4.f32 \t{%f1037, %f1038, %f1039, %f1040}, [%rd429+64];\n"
    "  fma.rn.f32 \t%f1045, %f716, %f1037, %f1033;\n"
    "  fma.rn.f32 \t%f1046, %f1038, %f717, %f1034;\n"
    "  fma.rn.f32 \t%f1047, %f1039, %f718, %f1035;\n"
    "  fma.rn.f32 \t%f1048, %f1040, %f719, %f1036;\n"
    "  ld.shared.v4.f32 \t{%f1049, %f1050, %f1051, %f1052}, [%rd429+80];\n"
    "  fma.rn.f32 \t%f1057, %f724, %f1049, %f1045;\n"
    "  fma.rn.f32 \t%f1058, %f1050, %f725, %f1046;\n"
    "  fma.rn.f32 \t%f1059, %f1051, %f726, %f1047;\n"
    "  fma.rn.f32 \t%f1060, %f1052, %f727, %f1048;\n"
    "  ld.shared.v4.f32 \t{%f1061, %f1062, %f1063, %f1064}, [%rd429+96];\n"
    "  fma.rn.f32 \t%f1069, %f732, %f1061, %f1057;\n"
    "  fma.rn.f32 \t%f1070, %f1062, %f733, %f1058;\n"
    "  fma.rn.f32 \t%f1071, %f1063, %f734, %f1059;\n"
    "  fma.rn.f32 \t%f1072, %f1064, %f735, %f1060;\n"
    "  ld.shared.v4.f32 \t{%f1073, %f1074, %f1075, %f1076}, [%rd429+112];\n"
    "  fma.rn.f32 \t%f1081, %f740, %f1073, %f1069;\n"
    "  fma.rn.f32 \t%f1082, %f1074, %f741, %f1070;\n"
    "  fma.rn.f32 \t%f1083, %f1075, %f742, %f1071;\n"
    "  fma.rn.f32 \t%f1084, %f1076, %f743, %f1072;\n"
    "  mul.f32 \t%f1085, %f987, %f988;\n"
    "  add.f32 \t%f1086, %f1081, %f1082;\n"
    "  add.f32 \t%f1087, %f1083, %f1084;\n"
    "  add.f32 \t%f1088, %f1086, %f1087;\n"
    "  shl.b64 \t%rd430, %rd31, 2;\n"
    "  mov.u64 \t%rd431, _ZZ22alien_xf_attn_bwd_dkdvE3dsm;\n"
    "  add.s64 \t%rd432, %rd431, %rd430;\n"
    "  ld.shared.f32 \t%f1089, [%rd432];\n"
    "  sub.f32 \t%f1090, %f1088, %f1089;\n"
    "  fma.rn.f32 \t%f1701, %f1085, %f989, %f1701;\n"
    "  fma.rn.f32 \t%f1700, %f1085, %f990, %f1700;\n"
    "  fma.rn.f32 \t%f1699, %f1085, %f991, %f1699;\n"
    "  fma.rn.f32 \t%f1698, %f1085, %f992, %f1698;\n"
    "  fma.rn.f32 \t%f1697, %f1085, %f1001, %f1697;\n"
    "  fma.rn.f32 \t%f1696, %f1085, %f1002, %f1696;\n"
    "  fma.rn.f32 \t%f1695, %f1085, %f1003, %f1695;\n"
    "  fma.rn.f32 \t%f1694, %f1085, %f1004, %f1694;\n"
    "  fma.rn.f32 \t%f1693, %f1085, %f1013, %f1693;\n"
    "  fma.rn.f32 \t%f1692, %f1085, %f1014, %f1692;\n"
    "  fma.rn.f32 \t%f1691, %f1085, %f1015, %f1691;\n"
    "  fma.rn.f32 \t%f1690, %f1085, %f1016, %f1690;\n"
    "  fma.rn.f32 \t%f1689, %f1085, %f1025, %f1689;\n"
    "  fma.rn.f32 \t%f1688, %f1085, %f1026, %f1688;\n"
    "  fma.rn.f32 \t%f1687, %f1085, %f1027, %f1687;\n"
    "  fma.rn.f32 \t%f1686, %f1085, %f1028, %f1686;\n"
    "  fma.rn.f32 \t%f1685, %f1085, %f1037, %f1685;\n"
    "  fma.rn.f32 \t%f1684, %f1085, %f1038, %f1684;\n"
    "  fma.rn.f32 \t%f1683, %f1085, %f1039, %f1683;\n"
    "  fma.rn.f32 \t%f1682, %f1085, %f1040, %f1682;\n"
    "  fma.rn.f32 \t%f1681, %f1085, %f1049, %f1681;\n"
    "  fma.rn.f32 \t%f1680, %f1085, %f1050, %f1680;\n"
    "  fma.rn.f32 \t%f1679, %f1085, %f1051, %f1679;\n"
    "  fma.rn.f32 \t%f1678, %f1085, %f1052, %f1678;\n"
    "  fma.rn.f32 \t%f1677, %f1085, %f1061, %f1677;\n"
    "  fma.rn.f32 \t%f1676, %f1085, %f1062, %f1676;\n"
    "  fma.rn.f32 \t%f1675, %f1085, %f1063, %f1675;\n"
    "  fma.rn.f32 \t%f1674, %f1085, %f1064, %f1674;\n"
    "  fma.rn.f32 \t%f1673, %f1085, %f1073, %f1673;\n"
    "  fma.rn.f32 \t%f1672, %f1085, %f1074, %f1672;\n"
    "  fma.rn.f32 \t%f1671, %f1085, %f1075, %f1671;\n"
    "  fma.rn.f32 \t%f1670, %f1085, %f1076, %f1670;\n"
    "  mul.f32 \t%f1091, %f1085, %f1090;\n"
    "  fma.rn.f32 \t%f1669, %f1091, %f906, %f1669;\n"
    "  fma.rn.f32 \t%f1668, %f1091, %f907, %f1668;\n"
    "  fma.rn.f32 \t%f1667, %f1091, %f908, %f1667;\n"
    "  fma.rn.f32 \t%f1666, %f1091, %f909, %f1666;\n"
    "  fma.rn.f32 \t%f1665, %f1091, %f914, %f1665;\n"
    "  fma.rn.f32 \t%f1664, %f1091, %f915, %f1664;\n"
    "  fma.rn.f32 \t%f1663, %f1091, %f916, %f1663;\n"
    "  fma.rn.f32 \t%f1662, %f1091, %f917, %f1662;\n"
    "  fma.rn.f32 \t%f1661, %f1091, %f922, %f1661;\n"
    "  fma.rn.f32 \t%f1660, %f1091, %f923, %f1660;\n"
    "  fma.rn.f32 \t%f1659, %f1091, %f924, %f1659;\n"
    "  fma.rn.f32 \t%f1658, %f1091, %f925, %f1658;\n"
    "  fma.rn.f32 \t%f1657, %f1091, %f930, %f1657;\n"
    "  fma.rn.f32 \t%f1656, %f1091, %f931, %f1656;\n"
    "  fma.rn.f32 \t%f1655, %f1091, %f932, %f1655;\n"
    "  fma.rn.f32 \t%f1654, %f1091, %f933, %f1654;\n"
    "  fma.rn.f32 \t%f1653, %f1091, %f938, %f1653;\n"
    "  fma.rn.f32 \t%f1652, %f1091, %f939, %f1652;\n"
    "  fma.rn.f32 \t%f1651, %f1091, %f940, %f1651;\n"
    "  fma.rn.f32 \t%f1650, %f1091, %f941, %f1650;\n"
    "  fma.rn.f32 \t%f1649, %f1091, %f946, %f1649;\n"
    "  fma.rn.f32 \t%f1648, %f1091, %f947, %f1648;\n"
    "  fma.rn.f32 \t%f1647, %f1091, %f948, %f1647;\n"
    "  fma.rn.f32 \t%f1646, %f1091, %f949, %f1646;\n"
    "  fma.rn.f32 \t%f1645, %f1091, %f954, %f1645;\n"
    "  fma.rn.f32 \t%f1644, %f1091, %f955, %f1644;\n"
    "  fma.rn.f32 \t%f1643, %f1091, %f956, %f1643;\n"
    "  fma.rn.f32 \t%f1642, %f1091, %f957, %f1642;\n"
    "  fma.rn.f32 \t%f1641, %f1091, %f962, %f1641;\n"
    "  fma.rn.f32 \t%f1640, %f1091, %f963, %f1640;\n"
    "  fma.rn.f32 \t%f1639, %f1091, %f964, %f1639;\n"
    "  fma.rn.f32 \t%f1638, %f1091, %f965, %f1638;\n"
    "$L__BB23_115:\n"
    "  sub.s32 \t%r747, %r83, %r749;\n"
    "  add.s32 \t%r746, %r3, %r198;\n"
    "  setp.lt.s32 \t%p271, %r746, %r83;\n"
    "  min.s32 \t%r745, %r747, 64;\n"
    "  selp.b32 \t%r744, %r745, 0, %p271;\n"
    "  cvt.u32.u64 \t%r295, %rd31;\n"
    "  add.s32 \t%r751, %r295, 8;\n"
    "  setp.lt.s32 \t%p69, %r751, %r744;\n"
    "  @%p69 bra \t$L__BB23_112;\n"
    "$L__BB23_116:\n"
    "  add.s32 \t%r749, %r749, 64;\n"
    "  setp.lt.s32 \t%p70, %r749, %r83;\n"
    "  @%p70 bra \t$L__BB23_38;\n"
    "$L__BB23_117:\n"
    "  mov.b32 \t%r296, %f1669;\n"
    "  mov.u32 \t%r297, 31;\n"
    "  mov.u32 \t%r298, 1;\n"
    "  mov.u32 \t%r299, -1;\n"
    "  shfl.sync.bfly.b32 \t%r300|%p71, %r296, %r298, %r297, %r299;\n"
    "  mov.b32 \t%f1092, %r300;\n"
    "  add.f32 \t%f1093, %f1669, %f1092;\n"
    "  mov.b32 \t%r301, %f1668;\n"
    "  shfl.sync.bfly.b32 \t%r302|%p72, %r301, %r298, %r297, %r299;\n"
    "  mov.b32 \t%f1094, %r302;\n"
    "  add.f32 \t%f1095, %f1668, %f1094;\n"
    "  mov.b32 \t%r303, %f1667;\n"
    "  shfl.sync.bfly.b32 \t%r304|%p73, %r303, %r298, %r297, %r299;\n"
    "  mov.b32 \t%f1096, %r304;\n"
    "  add.f32 \t%f1097, %f1667, %f1096;\n"
    "  mov.b32 \t%r305, %f1666;\n"
    "  shfl.sync.bfly.b32 \t%r306|%p74, %r305, %r298, %r297, %r299;\n"
    "  mov.b32 \t%f1098, %r306;\n"
    "  add.f32 \t%f1099, %f1666, %f1098;\n"
    "  mov.b32 \t%r307, %f1665;\n"
    "  shfl.sync.bfly.b32 \t%r308|%p75, %r307, %r298, %r297, %r299;\n"
    "  mov.b32 \t%f1100, %r308;\n"
    "  add.f32 \t%f1101, %f1665, %f1100;\n"
    "  mov.b32 \t%r309, %f1664;\n"
    "  shfl.sync.bfly.b32 \t%r310|%p76, %r309, %r298, %r297, %r299;\n"
    "  mov.b32 \t%f1102, %r310;\n"
    "  add.f32 \t%f1103, %f1664, %f1102;\n"
    "  mov.b32 \t%r311, %f1663;\n"
    "  shfl.sync.bfly.b32 \t%r312|%p77, %r311, %r298, %r297, %r299;\n"
    "  mov.b32 \t%f1104, %r312;\n"
    "  add.f32 \t%f1105, %f1663, %f1104;\n"
    "  mov.b32 \t%r313, %f1662;\n"
    "  shfl.sync.bfly.b32 \t%r314|%p78, %r313, %r298, %r297, %r299;\n"
    "  mov.b32 \t%f1106, %r314;\n"
    "  add.f32 \t%f1107, %f1662, %f1106;\n"
    "  mov.b32 \t%r315, %f1661;\n"
    "  shfl.sync.bfly.b32 \t%r316|%p79, %r315, %r298, %r297, %r299;\n"
    "  mov.b32 \t%f1108, %r316;\n"
    "  add.f32 \t%f1109, %f1661, %f1108;\n"
    "  mov.b32 \t%r317, %f1660;\n"
    "  shfl.sync.bfly.b32 \t%r318|%p80, %r317, %r298, %r297, %r299;\n"
    "  mov.b32 \t%f1110, %r318;\n"
    "  add.f32 \t%f1111, %f1660, %f1110;\n"
    "  mov.b32 \t%r319, %f1659;\n"
    "  shfl.sync.bfly.b32 \t%r320|%p81, %r319, %r298, %r297, %r299;\n"
    "  mov.b32 \t%f1112, %r320;\n"
    "  add.f32 \t%f1113, %f1659, %f1112;\n"
    "  mov.b32 \t%r321, %f1658;\n"
    "  shfl.sync.bfly.b32 \t%r322|%p82, %r321, %r298, %r297, %r299;\n"
    "  mov.b32 \t%f1114, %r322;\n"
    "  add.f32 \t%f1115, %f1658, %f1114;\n"
    "  mov.b32 \t%r323, %f1657;\n"
    "  shfl.sync.bfly.b32 \t%r324|%p83, %r323, %r298, %r297, %r299;\n"
    "  mov.b32 \t%f1116, %r324;\n"
    "  add.f32 \t%f1117, %f1657, %f1116;\n"
    "  mov.b32 \t%r325, %f1656;\n"
    "  shfl.sync.bfly.b32 \t%r326|%p84, %r325, %r298, %r297, %r299;\n"
    "  mov.b32 \t%f1118, %r326;\n"
    "  add.f32 \t%f1119, %f1656, %f1118;\n"
    "  mov.b32 \t%r327, %f1655;\n"
    "  shfl.sync.bfly.b32 \t%r328|%p85, %r327, %r298, %r297, %r299;\n"
    "  mov.b32 \t%f1120, %r328;\n"
    "  add.f32 \t%f1121, %f1655, %f1120;\n"
    "  mov.b32 \t%r329, %f1654;\n"
    "  shfl.sync.bfly.b32 \t%r330|%p86, %r329, %r298, %r297, %r299;\n"
    "  mov.b32 \t%f1122, %r330;\n"
    "  add.f32 \t%f1123, %f1654, %f1122;\n"
    "  mov.b32 \t%r331, %f1653;\n"
    "  shfl.sync.bfly.b32 \t%r332|%p87, %r331, %r298, %r297, %r299;\n"
    "  mov.b32 \t%f1124, %r332;\n"
    "  add.f32 \t%f1125, %f1653, %f1124;\n"
    "  mov.b32 \t%r333, %f1652;\n"
    "  shfl.sync.bfly.b32 \t%r334|%p88, %r333, %r298, %r297, %r299;\n"
    "  mov.b32 \t%f1126, %r334;\n"
    "  add.f32 \t%f1127, %f1652, %f1126;\n"
    "  mov.b32 \t%r335, %f1651;\n"
    "  shfl.sync.bfly.b32 \t%r336|%p89, %r335, %r298, %r297, %r299;\n"
    "  mov.b32 \t%f1128, %r336;\n"
    "  add.f32 \t%f1129, %f1651, %f1128;\n"
    "  mov.b32 \t%r337, %f1650;\n"
    "  shfl.sync.bfly.b32 \t%r338|%p90, %r337, %r298, %r297, %r299;\n"
    "  mov.b32 \t%f1130, %r338;\n"
    "  add.f32 \t%f1131, %f1650, %f1130;\n"
    "  mov.b32 \t%r339, %f1649;\n"
    "  shfl.sync.bfly.b32 \t%r340|%p91, %r339, %r298, %r297, %r299;\n"
    "  mov.b32 \t%f1132, %r340;\n"
    "  add.f32 \t%f1133, %f1649, %f1132;\n"
    "  mov.b32 \t%r341, %f1648;\n"
    "  shfl.sync.bfly.b32 \t%r342|%p92, %r341, %r298, %r297, %r299;\n"
    "  mov.b32 \t%f1134, %r342;\n"
    "  add.f32 \t%f1135, %f1648, %f1134;\n"
    "  mov.b32 \t%r343, %f1647;\n"
    "  shfl.sync.bfly.b32 \t%r344|%p93, %r343, %r298, %r297, %r299;\n"
    "  mov.b32 \t%f1136, %r344;\n"
    "  add.f32 \t%f1137, %f1647, %f1136;\n"
    "  mov.b32 \t%r345, %f1646;\n"
    "  shfl.sync.bfly.b32 \t%r346|%p94, %r345, %r298, %r297, %r299;\n"
    "  mov.b32 \t%f1138, %r346;\n"
    "  add.f32 \t%f1139, %f1646, %f1138;\n"
    "  mov.b32 \t%r347, %f1645;\n"
    "  shfl.sync.bfly.b32 \t%r348|%p95, %r347, %r298, %r297, %r299;\n"
    "  mov.b32 \t%f1140, %r348;\n"
    "  add.f32 \t%f1141, %f1645, %f1140;\n"
    "  mov.b32 \t%r349, %f1644;\n"
    "  shfl.sync.bfly.b32 \t%r350|%p96, %r349, %r298, %r297, %r299;\n"
    "  mov.b32 \t%f1142, %r350;\n"
    "  add.f32 \t%f1143, %f1644, %f1142;\n"
    "  mov.b32 \t%r351, %f1643;\n"
    "  shfl.sync.bfly.b32 \t%r352|%p97, %r351, %r298, %r297, %r299;\n"
    "  mov.b32 \t%f1144, %r352;\n"
    "  add.f32 \t%f1145, %f1643, %f1144;\n"
    "  mov.b32 \t%r353, %f1642;\n"
    "  shfl.sync.bfly.b32 \t%r354|%p98, %r353, %r298, %r297, %r299;\n"
    "  mov.b32 \t%f1146, %r354;\n"
    "  add.f32 \t%f1147, %f1642, %f1146;\n"
    "  mov.b32 \t%r355, %f1641;\n"
    "  shfl.sync.bfly.b32 \t%r356|%p99, %r355, %r298, %r297, %r299;\n"
    "  mov.b32 \t%f1148, %r356;\n"
    "  add.f32 \t%f1149, %f1641, %f1148;\n"
    "  mov.b32 \t%r357, %f1640;\n"
    "  shfl.sync.bfly.b32 \t%r358|%p100, %r357, %r298, %r297, %r299;\n"
    "  mov.b32 \t%f1150, %r358;\n"
    "  add.f32 \t%f1151, %f1640, %f1150;\n"
    "  mov.b32 \t%r359, %f1639;\n"
    "  shfl.sync.bfly.b32 \t%r360|%p101, %r359, %r298, %r297, %r299;\n"
    "  mov.b32 \t%f1152, %r360;\n"
    "  add.f32 \t%f1153, %f1639, %f1152;\n"
    "  mov.b32 \t%r361, %f1638;\n"
    "  shfl.sync.bfly.b32 \t%r362|%p102, %r361, %r298, %r297, %r299;\n"
    "  mov.b32 \t%f1154, %r362;\n"
    "  add.f32 \t%f1155, %f1638, %f1154;\n"
    "  mov.b32 \t%r363, %f1093;\n"
    "  mov.u32 \t%r364, 2;\n"
    "  shfl.sync.bfly.b32 \t%r365|%p103, %r363, %r364, %r297, %r299;\n"
    "  mov.b32 \t%f1156, %r365;\n"
    "  add.f32 \t%f1157, %f1093, %f1156;\n"
    "  mov.b32 \t%r366, %f1095;\n"
    "  shfl.sync.bfly.b32 \t%r367|%p104, %r366, %r364, %r297, %r299;\n"
    "  mov.b32 \t%f1158, %r367;\n"
    "  add.f32 \t%f1159, %f1095, %f1158;\n"
    "  mov.b32 \t%r368, %f1097;\n"
    "  shfl.sync.bfly.b32 \t%r369|%p105, %r368, %r364, %r297, %r299;\n"
    "  mov.b32 \t%f1160, %r369;\n"
    "  add.f32 \t%f1161, %f1097, %f1160;\n"
    "  mov.b32 \t%r370, %f1099;\n"
    "  shfl.sync.bfly.b32 \t%r371|%p106, %r370, %r364, %r297, %r299;\n"
    "  mov.b32 \t%f1162, %r371;\n"
    "  add.f32 \t%f1163, %f1099, %f1162;\n"
    "  mov.b32 \t%r372, %f1101;\n"
    "  shfl.sync.bfly.b32 \t%r373|%p107, %r372, %r364, %r297, %r299;\n"
    "  mov.b32 \t%f1164, %r373;\n"
    "  add.f32 \t%f1165, %f1101, %f1164;\n"
    "  mov.b32 \t%r374, %f1103;\n"
    "  shfl.sync.bfly.b32 \t%r375|%p108, %r374, %r364, %r297, %r299;\n"
    "  mov.b32 \t%f1166, %r375;\n"
    "  add.f32 \t%f1167, %f1103, %f1166;\n"
    "  mov.b32 \t%r376, %f1105;\n"
    "  shfl.sync.bfly.b32 \t%r377|%p109, %r376, %r364, %r297, %r299;\n"
    "  mov.b32 \t%f1168, %r377;\n"
    "  add.f32 \t%f1169, %f1105, %f1168;\n"
    "  mov.b32 \t%r378, %f1107;\n"
    "  shfl.sync.bfly.b32 \t%r379|%p110, %r378, %r364, %r297, %r299;\n"
    "  mov.b32 \t%f1170, %r379;\n"
    "  add.f32 \t%f1171, %f1107, %f1170;\n"
    "  mov.b32 \t%r380, %f1109;\n"
    "  shfl.sync.bfly.b32 \t%r381|%p111, %r380, %r364, %r297, %r299;\n"
    "  mov.b32 \t%f1172, %r381;\n"
    "  add.f32 \t%f1173, %f1109, %f1172;\n"
    "  mov.b32 \t%r382, %f1111;\n"
    "  shfl.sync.bfly.b32 \t%r383|%p112, %r382, %r364, %r297, %r299;\n"
    "  mov.b32 \t%f1174, %r383;\n"
    "  add.f32 \t%f1175, %f1111, %f1174;\n"
    "  mov.b32 \t%r384, %f1113;\n"
    "  shfl.sync.bfly.b32 \t%r385|%p113, %r384, %r364, %r297, %r299;\n"
    "  mov.b32 \t%f1176, %r385;\n"
    "  add.f32 \t%f1177, %f1113, %f1176;\n"
    "  mov.b32 \t%r386, %f1115;\n"
    "  shfl.sync.bfly.b32 \t%r387|%p114, %r386, %r364, %r297, %r299;\n"
    "  mov.b32 \t%f1178, %r387;\n"
    "  add.f32 \t%f1179, %f1115, %f1178;\n"
    "  mov.b32 \t%r388, %f1117;\n"
    "  shfl.sync.bfly.b32 \t%r389|%p115, %r388, %r364, %r297, %r299;\n"
    "  mov.b32 \t%f1180, %r389;\n"
    "  add.f32 \t%f1181, %f1117, %f1180;\n"
    "  mov.b32 \t%r390, %f1119;\n"
    "  shfl.sync.bfly.b32 \t%r391|%p116, %r390, %r364, %r297, %r299;\n"
    "  mov.b32 \t%f1182, %r391;\n"
    "  add.f32 \t%f1183, %f1119, %f1182;\n"
    "  mov.b32 \t%r392, %f1121;\n"
    "  shfl.sync.bfly.b32 \t%r393|%p117, %r392, %r364, %r297, %r299;\n"
    "  mov.b32 \t%f1184, %r393;\n"
    "  add.f32 \t%f1185, %f1121, %f1184;\n"
    "  mov.b32 \t%r394, %f1123;\n"
    "  shfl.sync.bfly.b32 \t%r395|%p118, %r394, %r364, %r297, %r299;\n"
    "  mov.b32 \t%f1186, %r395;\n"
    "  add.f32 \t%f1187, %f1123, %f1186;\n"
    "  mov.b32 \t%r396, %f1125;\n"
    "  shfl.sync.bfly.b32 \t%r397|%p119, %r396, %r364, %r297, %r299;\n"
    "  mov.b32 \t%f1188, %r397;\n"
    "  add.f32 \t%f1189, %f1125, %f1188;\n"
    "  mov.b32 \t%r398, %f1127;\n"
    "  shfl.sync.bfly.b32 \t%r399|%p120, %r398, %r364, %r297, %r299;\n"
    "  mov.b32 \t%f1190, %r399;\n"
    "  add.f32 \t%f1191, %f1127, %f1190;\n"
    "  mov.b32 \t%r400, %f1129;\n"
    "  shfl.sync.bfly.b32 \t%r401|%p121, %r400, %r364, %r297, %r299;\n"
    "  mov.b32 \t%f1192, %r401;\n"
    "  add.f32 \t%f1193, %f1129, %f1192;\n"
    "  mov.b32 \t%r402, %f1131;\n"
    "  shfl.sync.bfly.b32 \t%r403|%p122, %r402, %r364, %r297, %r299;\n"
    "  mov.b32 \t%f1194, %r403;\n"
    "  add.f32 \t%f1195, %f1131, %f1194;\n"
    "  mov.b32 \t%r404, %f1133;\n"
    "  shfl.sync.bfly.b32 \t%r405|%p123, %r404, %r364, %r297, %r299;\n"
    "  mov.b32 \t%f1196, %r405;\n"
    "  add.f32 \t%f1197, %f1133, %f1196;\n"
    "  mov.b32 \t%r406, %f1135;\n"
    "  shfl.sync.bfly.b32 \t%r407|%p124, %r406, %r364, %r297, %r299;\n"
    "  mov.b32 \t%f1198, %r407;\n"
    "  add.f32 \t%f1199, %f1135, %f1198;\n"
    "  mov.b32 \t%r408, %f1137;\n"
    "  shfl.sync.bfly.b32 \t%r409|%p125, %r408, %r364, %r297, %r299;\n"
    "  mov.b32 \t%f1200, %r409;\n"
    "  add.f32 \t%f1201, %f1137, %f1200;\n"
    "  mov.b32 \t%r410, %f1139;\n"
    "  shfl.sync.bfly.b32 \t%r411|%p126, %r410, %r364, %r297, %r299;\n"
    "  mov.b32 \t%f1202, %r411;\n"
    "  add.f32 \t%f1203, %f1139, %f1202;\n"
    "  mov.b32 \t%r412, %f1141;\n"
    "  shfl.sync.bfly.b32 \t%r413|%p127, %r412, %r364, %r297, %r299;\n"
    "  mov.b32 \t%f1204, %r413;\n"
    "  add.f32 \t%f1205, %f1141, %f1204;\n"
    "  mov.b32 \t%r414, %f1143;\n"
    "  shfl.sync.bfly.b32 \t%r415|%p128, %r414, %r364, %r297, %r299;\n"
    "  mov.b32 \t%f1206, %r415;\n"
    "  add.f32 \t%f1207, %f1143, %f1206;\n"
    "  mov.b32 \t%r416, %f1145;\n"
    "  shfl.sync.bfly.b32 \t%r417|%p129, %r416, %r364, %r297, %r299;\n"
    "  mov.b32 \t%f1208, %r417;\n"
    "  add.f32 \t%f1209, %f1145, %f1208;\n"
    "  mov.b32 \t%r418, %f1147;\n"
    "  shfl.sync.bfly.b32 \t%r419|%p130, %r418, %r364, %r297, %r299;\n"
    "  mov.b32 \t%f1210, %r419;\n"
    "  add.f32 \t%f1211, %f1147, %f1210;\n"
    "  mov.b32 \t%r420, %f1149;\n"
    "  shfl.sync.bfly.b32 \t%r421|%p131, %r420, %r364, %r297, %r299;\n"
    "  mov.b32 \t%f1212, %r421;\n"
    "  add.f32 \t%f1213, %f1149, %f1212;\n"
    "  mov.b32 \t%r422, %f1151;\n"
    "  shfl.sync.bfly.b32 \t%r423|%p132, %r422, %r364, %r297, %r299;\n"
    "  mov.b32 \t%f1214, %r423;\n"
    "  add.f32 \t%f1215, %f1151, %f1214;\n"
    "  mov.b32 \t%r424, %f1153;\n"
    "  shfl.sync.bfly.b32 \t%r425|%p133, %r424, %r364, %r297, %r299;\n"
    "  mov.b32 \t%f1216, %r425;\n"
    "  add.f32 \t%f1217, %f1153, %f1216;\n"
    "  mov.b32 \t%r426, %f1155;\n"
    "  shfl.sync.bfly.b32 \t%r427|%p134, %r426, %r364, %r297, %r299;\n"
    "  mov.b32 \t%f1218, %r427;\n"
    "  add.f32 \t%f1219, %f1155, %f1218;\n"
    "  mov.b32 \t%r428, %f1157;\n"
    "  mov.u32 \t%r429, 4;\n"
    "  shfl.sync.bfly.b32 \t%r430|%p135, %r428, %r429, %r297, %r299;\n"
    "  mov.b32 \t%f1220, %r430;\n"
    "  add.f32 \t%f599, %f1157, %f1220;\n"
    "  mov.b32 \t%r431, %f1159;\n"
    "  shfl.sync.bfly.b32 \t%r432|%p136, %r431, %r429, %r297, %r299;\n"
    "  mov.b32 \t%f1221, %r432;\n"
    "  add.f32 \t%f600, %f1159, %f1221;\n"
    "  mov.b32 \t%r433, %f1161;\n"
    "  shfl.sync.bfly.b32 \t%r434|%p137, %r433, %r429, %r297, %r299;\n"
    "  mov.b32 \t%f1222, %r434;\n"
    "  add.f32 \t%f601, %f1161, %f1222;\n"
    "  mov.b32 \t%r435, %f1163;\n"
    "  shfl.sync.bfly.b32 \t%r436|%p138, %r435, %r429, %r297, %r299;\n"
    "  mov.b32 \t%f1223, %r436;\n"
    "  add.f32 \t%f602, %f1163, %f1223;\n"
    "  mov.b32 \t%r437, %f1165;\n"
    "  shfl.sync.bfly.b32 \t%r438|%p139, %r437, %r429, %r297, %r299;\n"
    "  mov.b32 \t%f1224, %r438;\n"
    "  add.f32 \t%f603, %f1165, %f1224;\n"
    "  mov.b32 \t%r439, %f1167;\n"
    "  shfl.sync.bfly.b32 \t%r440|%p140, %r439, %r429, %r297, %r299;\n"
    "  mov.b32 \t%f1225, %r440;\n"
    "  add.f32 \t%f604, %f1167, %f1225;\n"
    "  mov.b32 \t%r441, %f1169;\n"
    "  shfl.sync.bfly.b32 \t%r442|%p141, %r441, %r429, %r297, %r299;\n"
    "  mov.b32 \t%f1226, %r442;\n"
    "  add.f32 \t%f605, %f1169, %f1226;\n"
    "  mov.b32 \t%r443, %f1171;\n"
    "  shfl.sync.bfly.b32 \t%r444|%p142, %r443, %r429, %r297, %r299;\n"
    "  mov.b32 \t%f1227, %r444;\n"
    "  add.f32 \t%f606, %f1171, %f1227;\n"
    "  mov.b32 \t%r445, %f1173;\n"
    "  shfl.sync.bfly.b32 \t%r446|%p143, %r445, %r429, %r297, %r299;\n"
    "  mov.b32 \t%f1228, %r446;\n"
    "  add.f32 \t%f607, %f1173, %f1228;\n"
    "  mov.b32 \t%r447, %f1175;\n"
    "  shfl.sync.bfly.b32 \t%r448|%p144, %r447, %r429, %r297, %r299;\n"
    "  mov.b32 \t%f1229, %r448;\n"
    "  add.f32 \t%f608, %f1175, %f1229;\n"
    "  mov.b32 \t%r449, %f1177;\n"
    "  shfl.sync.bfly.b32 \t%r450|%p145, %r449, %r429, %r297, %r299;\n"
    "  mov.b32 \t%f1230, %r450;\n"
    "  add.f32 \t%f609, %f1177, %f1230;\n"
    "  mov.b32 \t%r451, %f1179;\n"
    "  shfl.sync.bfly.b32 \t%r452|%p146, %r451, %r429, %r297, %r299;\n"
    "  mov.b32 \t%f1231, %r452;\n"
    "  add.f32 \t%f610, %f1179, %f1231;\n"
    "  mov.b32 \t%r453, %f1181;\n"
    "  shfl.sync.bfly.b32 \t%r454|%p147, %r453, %r429, %r297, %r299;\n"
    "  mov.b32 \t%f1232, %r454;\n"
    "  add.f32 \t%f611, %f1181, %f1232;\n"
    "  mov.b32 \t%r455, %f1183;\n"
    "  shfl.sync.bfly.b32 \t%r456|%p148, %r455, %r429, %r297, %r299;\n"
    "  mov.b32 \t%f1233, %r456;\n"
    "  add.f32 \t%f612, %f1183, %f1233;\n"
    "  mov.b32 \t%r457, %f1185;\n"
    "  shfl.sync.bfly.b32 \t%r458|%p149, %r457, %r429, %r297, %r299;\n"
    "  mov.b32 \t%f1234, %r458;\n"
    "  add.f32 \t%f613, %f1185, %f1234;\n"
    "  mov.b32 \t%r459, %f1187;\n"
    "  shfl.sync.bfly.b32 \t%r460|%p150, %r459, %r429, %r297, %r299;\n"
    "  mov.b32 \t%f1235, %r460;\n"
    "  add.f32 \t%f614, %f1187, %f1235;\n"
    "  mov.b32 \t%r461, %f1189;\n"
    "  shfl.sync.bfly.b32 \t%r462|%p151, %r461, %r429, %r297, %r299;\n"
    "  mov.b32 \t%f1236, %r462;\n"
    "  add.f32 \t%f615, %f1189, %f1236;\n"
    "  mov.b32 \t%r463, %f1191;\n"
    "  shfl.sync.bfly.b32 \t%r464|%p152, %r463, %r429, %r297, %r299;\n"
    "  mov.b32 \t%f1237, %r464;\n"
    "  add.f32 \t%f616, %f1191, %f1237;\n"
    "  mov.b32 \t%r465, %f1193;\n"
    "  shfl.sync.bfly.b32 \t%r466|%p153, %r465, %r429, %r297, %r299;\n"
    "  mov.b32 \t%f1238, %r466;\n"
    "  add.f32 \t%f617, %f1193, %f1238;\n"
    "  mov.b32 \t%r467, %f1195;\n"
    "  shfl.sync.bfly.b32 \t%r468|%p154, %r467, %r429, %r297, %r299;\n"
    "  mov.b32 \t%f1239, %r468;\n"
    "  add.f32 \t%f618, %f1195, %f1239;\n"
    "  mov.b32 \t%r469, %f1197;\n"
    "  shfl.sync.bfly.b32 \t%r470|%p155, %r469, %r429, %r297, %r299;\n"
    "  mov.b32 \t%f1240, %r470;\n"
    "  add.f32 \t%f619, %f1197, %f1240;\n"
    "  mov.b32 \t%r471, %f1199;\n"
    "  shfl.sync.bfly.b32 \t%r472|%p156, %r471, %r429, %r297, %r299;\n"
    "  mov.b32 \t%f1241, %r472;\n"
    "  add.f32 \t%f620, %f1199, %f1241;\n"
    "  mov.b32 \t%r473, %f1201;\n"
    "  shfl.sync.bfly.b32 \t%r474|%p157, %r473, %r429, %r297, %r299;\n"
    "  mov.b32 \t%f1242, %r474;\n"
    "  add.f32 \t%f621, %f1201, %f1242;\n"
    "  mov.b32 \t%r475, %f1203;\n"
    "  shfl.sync.bfly.b32 \t%r476|%p158, %r475, %r429, %r297, %r299;\n"
    "  mov.b32 \t%f1243, %r476;\n"
    "  add.f32 \t%f622, %f1203, %f1243;\n"
    "  mov.b32 \t%r477, %f1205;\n"
    "  shfl.sync.bfly.b32 \t%r478|%p159, %r477, %r429, %r297, %r299;\n"
    "  mov.b32 \t%f1244, %r478;\n"
    "  add.f32 \t%f623, %f1205, %f1244;\n"
    "  mov.b32 \t%r479, %f1207;\n"
    "  shfl.sync.bfly.b32 \t%r480|%p160, %r479, %r429, %r297, %r299;\n"
    "  mov.b32 \t%f1245, %r480;\n"
    "  add.f32 \t%f624, %f1207, %f1245;\n"
    "  mov.b32 \t%r481, %f1209;\n"
    "  shfl.sync.bfly.b32 \t%r482|%p161, %r481, %r429, %r297, %r299;\n"
    "  mov.b32 \t%f1246, %r482;\n"
    "  add.f32 \t%f625, %f1209, %f1246;\n"
    "  mov.b32 \t%r483, %f1211;\n"
    "  shfl.sync.bfly.b32 \t%r484|%p162, %r483, %r429, %r297, %r299;\n"
    "  mov.b32 \t%f1247, %r484;\n"
    "  add.f32 \t%f626, %f1211, %f1247;\n"
    "  mov.b32 \t%r485, %f1213;\n"
    "  shfl.sync.bfly.b32 \t%r486|%p163, %r485, %r429, %r297, %r299;\n"
    "  mov.b32 \t%f1248, %r486;\n"
    "  add.f32 \t%f627, %f1213, %f1248;\n"
    "  mov.b32 \t%r487, %f1215;\n"
    "  shfl.sync.bfly.b32 \t%r488|%p164, %r487, %r429, %r297, %r299;\n"
    "  mov.b32 \t%f1249, %r488;\n"
    "  add.f32 \t%f628, %f1215, %f1249;\n"
    "  mov.b32 \t%r489, %f1217;\n"
    "  shfl.sync.bfly.b32 \t%r490|%p165, %r489, %r429, %r297, %r299;\n"
    "  mov.b32 \t%f1250, %r490;\n"
    "  add.f32 \t%f629, %f1217, %f1250;\n"
    "  mov.b32 \t%r491, %f1219;\n"
    "  shfl.sync.bfly.b32 \t%r492|%p166, %r491, %r429, %r297, %r299;\n"
    "  mov.b32 \t%f1251, %r492;\n"
    "  add.f32 \t%f630, %f1219, %f1251;\n"
    "  mov.b32 \t%r493, %f1701;\n"
    "  shfl.sync.bfly.b32 \t%r494|%p167, %r493, %r298, %r297, %r299;\n"
    "  mov.b32 \t%f1252, %r494;\n"
    "  add.f32 \t%f1253, %f1701, %f1252;\n"
    "  mov.b32 \t%r495, %f1700;\n"
    "  shfl.sync.bfly.b32 \t%r496|%p168, %r495, %r298, %r297, %r299;\n"
    "  mov.b32 \t%f1254, %r496;\n"
    "  add.f32 \t%f1255, %f1700, %f1254;\n"
    "  mov.b32 \t%r497, %f1699;\n"
    "  shfl.sync.bfly.b32 \t%r498|%p169, %r497, %r298, %r297, %r299;\n"
    "  mov.b32 \t%f1256, %r498;\n"
    "  add.f32 \t%f1257, %f1699, %f1256;\n"
    "  mov.b32 \t%r499, %f1698;\n"
    "  shfl.sync.bfly.b32 \t%r500|%p170, %r499, %r298, %r297, %r299;\n"
    "  mov.b32 \t%f1258, %r500;\n"
    "  add.f32 \t%f1259, %f1698, %f1258;\n"
    "  mov.b32 \t%r501, %f1697;\n"
    "  shfl.sync.bfly.b32 \t%r502|%p171, %r501, %r298, %r297, %r299;\n"
    "  mov.b32 \t%f1260, %r502;\n"
    "  add.f32 \t%f1261, %f1697, %f1260;\n"
    "  mov.b32 \t%r503, %f1696;\n"
    "  shfl.sync.bfly.b32 \t%r504|%p172, %r503, %r298, %r297, %r299;\n"
    "  mov.b32 \t%f1262, %r504;\n"
    "  add.f32 \t%f1263, %f1696, %f1262;\n"
    "  mov.b32 \t%r505, %f1695;\n"
    "  shfl.sync.bfly.b32 \t%r506|%p173, %r505, %r298, %r297, %r299;\n"
    "  mov.b32 \t%f1264, %r506;\n"
    "  add.f32 \t%f1265, %f1695, %f1264;\n"
    "  mov.b32 \t%r507, %f1694;\n"
    "  shfl.sync.bfly.b32 \t%r508|%p174, %r507, %r298, %r297, %r299;\n"
    "  mov.b32 \t%f1266, %r508;\n"
    "  add.f32 \t%f1267, %f1694, %f1266;\n"
    "  mov.b32 \t%r509, %f1693;\n"
    "  shfl.sync.bfly.b32 \t%r510|%p175, %r509, %r298, %r297, %r299;\n"
    "  mov.b32 \t%f1268, %r510;\n"
    "  add.f32 \t%f1269, %f1693, %f1268;\n"
    "  mov.b32 \t%r511, %f1692;\n"
    "  shfl.sync.bfly.b32 \t%r512|%p176, %r511, %r298, %r297, %r299;\n"
    "  mov.b32 \t%f1270, %r512;\n"
    "  add.f32 \t%f1271, %f1692, %f1270;\n"
    "  mov.b32 \t%r513, %f1691;\n"
    "  shfl.sync.bfly.b32 \t%r514|%p177, %r513, %r298, %r297, %r299;\n"
    "  mov.b32 \t%f1272, %r514;\n"
    "  add.f32 \t%f1273, %f1691, %f1272;\n"
    "  mov.b32 \t%r515, %f1690;\n"
    "  shfl.sync.bfly.b32 \t%r516|%p178, %r515, %r298, %r297, %r299;\n"
    "  mov.b32 \t%f1274, %r516;\n"
    "  add.f32 \t%f1275, %f1690, %f1274;\n"
    "  mov.b32 \t%r517, %f1689;\n"
    "  shfl.sync.bfly.b32 \t%r518|%p179, %r517, %r298, %r297, %r299;\n"
    "  mov.b32 \t%f1276, %r518;\n"
    "  add.f32 \t%f1277, %f1689, %f1276;\n"
    "  mov.b32 \t%r519, %f1688;\n"
    "  shfl.sync.bfly.b32 \t%r520|%p180, %r519, %r298, %r297, %r299;\n"
    "  mov.b32 \t%f1278, %r520;\n"
    "  add.f32 \t%f1279, %f1688, %f1278;\n"
    "  mov.b32 \t%r521, %f1687;\n"
    "  shfl.sync.bfly.b32 \t%r522|%p181, %r521, %r298, %r297, %r299;\n"
    "  mov.b32 \t%f1280, %r522;\n"
    "  add.f32 \t%f1281, %f1687, %f1280;\n"
    "  mov.b32 \t%r523, %f1686;\n"
    "  shfl.sync.bfly.b32 \t%r524|%p182, %r523, %r298, %r297, %r299;\n"
    "  mov.b32 \t%f1282, %r524;\n"
    "  add.f32 \t%f1283, %f1686, %f1282;\n"
    "  mov.b32 \t%r525, %f1685;\n"
    "  shfl.sync.bfly.b32 \t%r526|%p183, %r525, %r298, %r297, %r299;\n"
    "  mov.b32 \t%f1284, %r526;\n"
    "  add.f32 \t%f1285, %f1685, %f1284;\n"
    "  mov.b32 \t%r527, %f1684;\n"
    "  shfl.sync.bfly.b32 \t%r528|%p184, %r527, %r298, %r297, %r299;\n"
    "  mov.b32 \t%f1286, %r528;\n"
    "  add.f32 \t%f1287, %f1684, %f1286;\n"
    "  mov.b32 \t%r529, %f1683;\n"
    "  shfl.sync.bfly.b32 \t%r530|%p185, %r529, %r298, %r297, %r299;\n"
    "  mov.b32 \t%f1288, %r530;\n"
    "  add.f32 \t%f1289, %f1683, %f1288;\n"
    "  mov.b32 \t%r531, %f1682;\n"
    "  shfl.sync.bfly.b32 \t%r532|%p186, %r531, %r298, %r297, %r299;\n"
    "  mov.b32 \t%f1290, %r532;\n"
    "  add.f32 \t%f1291, %f1682, %f1290;\n"
    "  mov.b32 \t%r533, %f1681;\n"
    "  shfl.sync.bfly.b32 \t%r534|%p187, %r533, %r298, %r297, %r299;\n"
    "  mov.b32 \t%f1292, %r534;\n"
    "  add.f32 \t%f1293, %f1681, %f1292;\n"
    "  mov.b32 \t%r535, %f1680;\n"
    "  shfl.sync.bfly.b32 \t%r536|%p188, %r535, %r298, %r297, %r299;\n"
    "  mov.b32 \t%f1294, %r536;\n"
    "  add.f32 \t%f1295, %f1680, %f1294;\n"
    "  mov.b32 \t%r537, %f1679;\n"
    "  shfl.sync.bfly.b32 \t%r538|%p189, %r537, %r298, %r297, %r299;\n"
    "  mov.b32 \t%f1296, %r538;\n"
    "  add.f32 \t%f1297, %f1679, %f1296;\n"
    "  mov.b32 \t%r539, %f1678;\n"
    "  shfl.sync.bfly.b32 \t%r540|%p190, %r539, %r298, %r297, %r299;\n"
    "  mov.b32 \t%f1298, %r540;\n"
    "  add.f32 \t%f1299, %f1678, %f1298;\n"
    "  mov.b32 \t%r541, %f1677;\n"
    "  shfl.sync.bfly.b32 \t%r542|%p191, %r541, %r298, %r297, %r299;\n"
    "  mov.b32 \t%f1300, %r542;\n"
    "  add.f32 \t%f1301, %f1677, %f1300;\n"
    "  mov.b32 \t%r543, %f1676;\n"
    "  shfl.sync.bfly.b32 \t%r544|%p192, %r543, %r298, %r297, %r299;\n"
    "  mov.b32 \t%f1302, %r544;\n"
    "  add.f32 \t%f1303, %f1676, %f1302;\n"
    "  mov.b32 \t%r545, %f1675;\n"
    "  shfl.sync.bfly.b32 \t%r546|%p193, %r545, %r298, %r297, %r299;\n"
    "  mov.b32 \t%f1304, %r546;\n"
    "  add.f32 \t%f1305, %f1675, %f1304;\n"
    "  mov.b32 \t%r547, %f1674;\n"
    "  shfl.sync.bfly.b32 \t%r548|%p194, %r547, %r298, %r297, %r299;\n"
    "  mov.b32 \t%f1306, %r548;\n"
    "  add.f32 \t%f1307, %f1674, %f1306;\n"
    "  mov.b32 \t%r549, %f1673;\n"
    "  shfl.sync.bfly.b32 \t%r550|%p195, %r549, %r298, %r297, %r299;\n"
    "  mov.b32 \t%f1308, %r550;\n"
    "  add.f32 \t%f1309, %f1673, %f1308;\n"
    "  mov.b32 \t%r551, %f1672;\n"
    "  shfl.sync.bfly.b32 \t%r552|%p196, %r551, %r298, %r297, %r299;\n"
    "  mov.b32 \t%f1310, %r552;\n"
    "  add.f32 \t%f1311, %f1672, %f1310;\n"
    "  mov.b32 \t%r553, %f1671;\n"
    "  shfl.sync.bfly.b32 \t%r554|%p197, %r553, %r298, %r297, %r299;\n"
    "  mov.b32 \t%f1312, %r554;\n"
    "  add.f32 \t%f1313, %f1671, %f1312;\n"
    "  mov.b32 \t%r555, %f1670;\n"
    "  shfl.sync.bfly.b32 \t%r556|%p198, %r555, %r298, %r297, %r299;\n"
    "  mov.b32 \t%f1314, %r556;\n"
    "  add.f32 \t%f1315, %f1670, %f1314;\n"
    "  mov.b32 \t%r557, %f1253;\n"
    "  shfl.sync.bfly.b32 \t%r558|%p199, %r557, %r364, %r297, %r299;\n"
    "  mov.b32 \t%f1316, %r558;\n"
    "  add.f32 \t%f1317, %f1253, %f1316;\n"
    "  mov.b32 \t%r559, %f1255;\n"
    "  shfl.sync.bfly.b32 \t%r560|%p200, %r559, %r364, %r297, %r299;\n"
    "  mov.b32 \t%f1318, %r560;\n"
    "  add.f32 \t%f1319, %f1255, %f1318;\n"
    "  mov.b32 \t%r561, %f1257;\n"
    "  shfl.sync.bfly.b32 \t%r562|%p201, %r561, %r364, %r297, %r299;\n"
    "  mov.b32 \t%f1320, %r562;\n"
    "  add.f32 \t%f1321, %f1257, %f1320;\n"
    "  mov.b32 \t%r563, %f1259;\n"
    "  shfl.sync.bfly.b32 \t%r564|%p202, %r563, %r364, %r297, %r299;\n"
    "  mov.b32 \t%f1322, %r564;\n"
    "  add.f32 \t%f1323, %f1259, %f1322;\n"
    "  mov.b32 \t%r565, %f1261;\n"
    "  shfl.sync.bfly.b32 \t%r566|%p203, %r565, %r364, %r297, %r299;\n"
    "  mov.b32 \t%f1324, %r566;\n"
    "  add.f32 \t%f1325, %f1261, %f1324;\n"
    "  mov.b32 \t%r567, %f1263;\n"
    "  shfl.sync.bfly.b32 \t%r568|%p204, %r567, %r364, %r297, %r299;\n"
    "  mov.b32 \t%f1326, %r568;\n"
    "  add.f32 \t%f1327, %f1263, %f1326;\n"
    "  mov.b32 \t%r569, %f1265;\n"
    "  shfl.sync.bfly.b32 \t%r570|%p205, %r569, %r364, %r297, %r299;\n"
    "  mov.b32 \t%f1328, %r570;\n"
    "  add.f32 \t%f1329, %f1265, %f1328;\n"
    "  mov.b32 \t%r571, %f1267;\n"
    "  shfl.sync.bfly.b32 \t%r572|%p206, %r571, %r364, %r297, %r299;\n"
    "  mov.b32 \t%f1330, %r572;\n"
    "  add.f32 \t%f1331, %f1267, %f1330;\n"
    "  mov.b32 \t%r573, %f1269;\n"
    "  shfl.sync.bfly.b32 \t%r574|%p207, %r573, %r364, %r297, %r299;\n"
    "  mov.b32 \t%f1332, %r574;\n"
    "  add.f32 \t%f1333, %f1269, %f1332;\n"
    "  mov.b32 \t%r575, %f1271;\n"
    "  shfl.sync.bfly.b32 \t%r576|%p208, %r575, %r364, %r297, %r299;\n"
    "  mov.b32 \t%f1334, %r576;\n"
    "  add.f32 \t%f1335, %f1271, %f1334;\n"
    "  mov.b32 \t%r577, %f1273;\n"
    "  shfl.sync.bfly.b32 \t%r578|%p209, %r577, %r364, %r297, %r299;\n"
    "  mov.b32 \t%f1336, %r578;\n"
    "  add.f32 \t%f1337, %f1273, %f1336;\n"
    "  mov.b32 \t%r579, %f1275;\n"
    "  shfl.sync.bfly.b32 \t%r580|%p210, %r579, %r364, %r297, %r299;\n"
    "  mov.b32 \t%f1338, %r580;\n"
    "  add.f32 \t%f1339, %f1275, %f1338;\n"
    "  mov.b32 \t%r581, %f1277;\n"
    "  shfl.sync.bfly.b32 \t%r582|%p211, %r581, %r364, %r297, %r299;\n"
    "  mov.b32 \t%f1340, %r582;\n"
    "  add.f32 \t%f1341, %f1277, %f1340;\n"
    "  mov.b32 \t%r583, %f1279;\n"
    "  shfl.sync.bfly.b32 \t%r584|%p212, %r583, %r364, %r297, %r299;\n"
    "  mov.b32 \t%f1342, %r584;\n"
    "  add.f32 \t%f1343, %f1279, %f1342;\n"
    "  mov.b32 \t%r585, %f1281;\n"
    "  shfl.sync.bfly.b32 \t%r586|%p213, %r585, %r364, %r297, %r299;\n"
    "  mov.b32 \t%f1344, %r586;\n"
    "  add.f32 \t%f1345, %f1281, %f1344;\n"
    "  mov.b32 \t%r587, %f1283;\n"
    "  shfl.sync.bfly.b32 \t%r588|%p214, %r587, %r364, %r297, %r299;\n"
    "  mov.b32 \t%f1346, %r588;\n"
    "  add.f32 \t%f1347, %f1283, %f1346;\n"
    "  mov.b32 \t%r589, %f1285;\n"
    "  shfl.sync.bfly.b32 \t%r590|%p215, %r589, %r364, %r297, %r299;\n"
    "  mov.b32 \t%f1348, %r590;\n"
    "  add.f32 \t%f1349, %f1285, %f1348;\n"
    "  mov.b32 \t%r591, %f1287;\n"
    "  shfl.sync.bfly.b32 \t%r592|%p216, %r591, %r364, %r297, %r299;\n"
    "  mov.b32 \t%f1350, %r592;\n"
    "  add.f32 \t%f1351, %f1287, %f1350;\n"
    "  mov.b32 \t%r593, %f1289;\n"
    "  shfl.sync.bfly.b32 \t%r594|%p217, %r593, %r364, %r297, %r299;\n"
    "  mov.b32 \t%f1352, %r594;\n"
    "  add.f32 \t%f1353, %f1289, %f1352;\n"
    "  mov.b32 \t%r595, %f1291;\n"
    "  shfl.sync.bfly.b32 \t%r596|%p218, %r595, %r364, %r297, %r299;\n"
    "  mov.b32 \t%f1354, %r596;\n"
    "  add.f32 \t%f1355, %f1291, %f1354;\n"
    "  mov.b32 \t%r597, %f1293;\n"
    "  shfl.sync.bfly.b32 \t%r598|%p219, %r597, %r364, %r297, %r299;\n"
    "  mov.b32 \t%f1356, %r598;\n"
    "  add.f32 \t%f1357, %f1293, %f1356;\n"
    "  mov.b32 \t%r599, %f1295;\n"
    "  shfl.sync.bfly.b32 \t%r600|%p220, %r599, %r364, %r297, %r299;\n"
    "  mov.b32 \t%f1358, %r600;\n"
    "  add.f32 \t%f1359, %f1295, %f1358;\n"
    "  mov.b32 \t%r601, %f1297;\n"
    "  shfl.sync.bfly.b32 \t%r602|%p221, %r601, %r364, %r297, %r299;\n"
    "  mov.b32 \t%f1360, %r602;\n"
    "  add.f32 \t%f1361, %f1297, %f1360;\n"
    "  mov.b32 \t%r603, %f1299;\n"
    "  shfl.sync.bfly.b32 \t%r604|%p222, %r603, %r364, %r297, %r299;\n"
    "  mov.b32 \t%f1362, %r604;\n"
    "  add.f32 \t%f1363, %f1299, %f1362;\n"
    "  mov.b32 \t%r605, %f1301;\n"
    "  shfl.sync.bfly.b32 \t%r606|%p223, %r605, %r364, %r297, %r299;\n"
    "  mov.b32 \t%f1364, %r606;\n"
    "  add.f32 \t%f1365, %f1301, %f1364;\n"
    "  mov.b32 \t%r607, %f1303;\n"
    "  shfl.sync.bfly.b32 \t%r608|%p224, %r607, %r364, %r297, %r299;\n"
    "  mov.b32 \t%f1366, %r608;\n"
    "  add.f32 \t%f1367, %f1303, %f1366;\n"
    "  mov.b32 \t%r609, %f1305;\n"
    "  shfl.sync.bfly.b32 \t%r610|%p225, %r609, %r364, %r297, %r299;\n"
    "  mov.b32 \t%f1368, %r610;\n"
    "  add.f32 \t%f1369, %f1305, %f1368;\n"
    "  mov.b32 \t%r611, %f1307;\n"
    "  shfl.sync.bfly.b32 \t%r612|%p226, %r611, %r364, %r297, %r299;\n"
    "  mov.b32 \t%f1370, %r612;\n"
    "  add.f32 \t%f1371, %f1307, %f1370;\n"
    "  mov.b32 \t%r613, %f1309;\n"
    "  shfl.sync.bfly.b32 \t%r614|%p227, %r613, %r364, %r297, %r299;\n"
    "  mov.b32 \t%f1372, %r614;\n"
    "  add.f32 \t%f1373, %f1309, %f1372;\n"
    "  mov.b32 \t%r615, %f1311;\n"
    "  shfl.sync.bfly.b32 \t%r616|%p228, %r615, %r364, %r297, %r299;\n"
    "  mov.b32 \t%f1374, %r616;\n"
    "  add.f32 \t%f1375, %f1311, %f1374;\n"
    "  mov.b32 \t%r617, %f1313;\n"
    "  shfl.sync.bfly.b32 \t%r618|%p229, %r617, %r364, %r297, %r299;\n"
    "  mov.b32 \t%f1376, %r618;\n"
    "  add.f32 \t%f1377, %f1313, %f1376;\n"
    "  mov.b32 \t%r619, %f1315;\n"
    "  shfl.sync.bfly.b32 \t%r620|%p230, %r619, %r364, %r297, %r299;\n"
    "  mov.b32 \t%f1378, %r620;\n"
    "  add.f32 \t%f1379, %f1315, %f1378;\n"
    "  mov.b32 \t%r621, %f1317;\n"
    "  shfl.sync.bfly.b32 \t%r622|%p231, %r621, %r429, %r297, %r299;\n"
    "  mov.b32 \t%f1380, %r622;\n"
    "  add.f32 \t%f631, %f1317, %f1380;\n"
    "  mov.b32 \t%r623, %f1319;\n"
    "  shfl.sync.bfly.b32 \t%r624|%p232, %r623, %r429, %r297, %r299;\n"
    "  mov.b32 \t%f1381, %r624;\n"
    "  add.f32 \t%f632, %f1319, %f1381;\n"
    "  mov.b32 \t%r625, %f1321;\n"
    "  shfl.sync.bfly.b32 \t%r626|%p233, %r625, %r429, %r297, %r299;\n"
    "  mov.b32 \t%f1382, %r626;\n"
    "  add.f32 \t%f633, %f1321, %f1382;\n"
    "  mov.b32 \t%r627, %f1323;\n"
    "  shfl.sync.bfly.b32 \t%r628|%p234, %r627, %r429, %r297, %r299;\n"
    "  mov.b32 \t%f1383, %r628;\n"
    "  add.f32 \t%f634, %f1323, %f1383;\n"
    "  mov.b32 \t%r629, %f1325;\n"
    "  shfl.sync.bfly.b32 \t%r630|%p235, %r629, %r429, %r297, %r299;\n"
    "  mov.b32 \t%f1384, %r630;\n"
    "  add.f32 \t%f635, %f1325, %f1384;\n"
    "  mov.b32 \t%r631, %f1327;\n"
    "  shfl.sync.bfly.b32 \t%r632|%p236, %r631, %r429, %r297, %r299;\n"
    "  mov.b32 \t%f1385, %r632;\n"
    "  add.f32 \t%f636, %f1327, %f1385;\n"
    "  mov.b32 \t%r633, %f1329;\n"
    "  shfl.sync.bfly.b32 \t%r634|%p237, %r633, %r429, %r297, %r299;\n"
    "  mov.b32 \t%f1386, %r634;\n"
    "  add.f32 \t%f637, %f1329, %f1386;\n"
    "  mov.b32 \t%r635, %f1331;\n"
    "  shfl.sync.bfly.b32 \t%r636|%p238, %r635, %r429, %r297, %r299;\n"
    "  mov.b32 \t%f1387, %r636;\n"
    "  add.f32 \t%f638, %f1331, %f1387;\n"
    "  mov.b32 \t%r637, %f1333;\n"
    "  shfl.sync.bfly.b32 \t%r638|%p239, %r637, %r429, %r297, %r299;\n"
    "  mov.b32 \t%f1388, %r638;\n"
    "  add.f32 \t%f639, %f1333, %f1388;\n"
    "  mov.b32 \t%r639, %f1335;\n"
    "  shfl.sync.bfly.b32 \t%r640|%p240, %r639, %r429, %r297, %r299;\n"
    "  mov.b32 \t%f1389, %r640;\n"
    "  add.f32 \t%f640, %f1335, %f1389;\n"
    "  mov.b32 \t%r641, %f1337;\n"
    "  shfl.sync.bfly.b32 \t%r642|%p241, %r641, %r429, %r297, %r299;\n"
    "  mov.b32 \t%f1390, %r642;\n"
    "  add.f32 \t%f641, %f1337, %f1390;\n"
    "  mov.b32 \t%r643, %f1339;\n"
    "  shfl.sync.bfly.b32 \t%r644|%p242, %r643, %r429, %r297, %r299;\n"
    "  mov.b32 \t%f1391, %r644;\n"
    "  add.f32 \t%f642, %f1339, %f1391;\n"
    "  mov.b32 \t%r645, %f1341;\n"
    "  shfl.sync.bfly.b32 \t%r646|%p243, %r645, %r429, %r297, %r299;\n"
    "  mov.b32 \t%f1392, %r646;\n"
    "  add.f32 \t%f643, %f1341, %f1392;\n"
    "  mov.b32 \t%r647, %f1343;\n"
    "  shfl.sync.bfly.b32 \t%r648|%p244, %r647, %r429, %r297, %r299;\n"
    "  mov.b32 \t%f1393, %r648;\n"
    "  add.f32 \t%f644, %f1343, %f1393;\n"
    "  mov.b32 \t%r649, %f1345;\n"
    "  shfl.sync.bfly.b32 \t%r650|%p245, %r649, %r429, %r297, %r299;\n"
    "  mov.b32 \t%f1394, %r650;\n"
    "  add.f32 \t%f645, %f1345, %f1394;\n"
    "  mov.b32 \t%r651, %f1347;\n"
    "  shfl.sync.bfly.b32 \t%r652|%p246, %r651, %r429, %r297, %r299;\n"
    "  mov.b32 \t%f1395, %r652;\n"
    "  add.f32 \t%f646, %f1347, %f1395;\n"
    "  mov.b32 \t%r653, %f1349;\n"
    "  shfl.sync.bfly.b32 \t%r654|%p247, %r653, %r429, %r297, %r299;\n"
    "  mov.b32 \t%f1396, %r654;\n"
    "  add.f32 \t%f647, %f1349, %f1396;\n"
    "  mov.b32 \t%r655, %f1351;\n"
    "  shfl.sync.bfly.b32 \t%r656|%p248, %r655, %r429, %r297, %r299;\n"
    "  mov.b32 \t%f1397, %r656;\n"
    "  add.f32 \t%f648, %f1351, %f1397;\n"
    "  mov.b32 \t%r657, %f1353;\n"
    "  shfl.sync.bfly.b32 \t%r658|%p249, %r657, %r429, %r297, %r299;\n"
    "  mov.b32 \t%f1398, %r658;\n"
    "  add.f32 \t%f649, %f1353, %f1398;\n"
    "  mov.b32 \t%r659, %f1355;\n"
    "  shfl.sync.bfly.b32 \t%r660|%p250, %r659, %r429, %r297, %r299;\n"
    "  mov.b32 \t%f1399, %r660;\n"
    "  add.f32 \t%f650, %f1355, %f1399;\n"
    "  mov.b32 \t%r661, %f1357;\n"
    "  shfl.sync.bfly.b32 \t%r662|%p251, %r661, %r429, %r297, %r299;\n"
    "  mov.b32 \t%f1400, %r662;\n"
    "  add.f32 \t%f651, %f1357, %f1400;\n"
    "  mov.b32 \t%r663, %f1359;\n"
    "  shfl.sync.bfly.b32 \t%r664|%p252, %r663, %r429, %r297, %r299;\n"
    "  mov.b32 \t%f1401, %r664;\n"
    "  add.f32 \t%f652, %f1359, %f1401;\n"
    "  mov.b32 \t%r665, %f1361;\n"
    "  shfl.sync.bfly.b32 \t%r666|%p253, %r665, %r429, %r297, %r299;\n"
    "  mov.b32 \t%f1402, %r666;\n"
    "  add.f32 \t%f653, %f1361, %f1402;\n"
    "  mov.b32 \t%r667, %f1363;\n"
    "  shfl.sync.bfly.b32 \t%r668|%p254, %r667, %r429, %r297, %r299;\n"
    "  mov.b32 \t%f1403, %r668;\n"
    "  add.f32 \t%f654, %f1363, %f1403;\n"
    "  mov.b32 \t%r669, %f1365;\n"
    "  shfl.sync.bfly.b32 \t%r670|%p255, %r669, %r429, %r297, %r299;\n"
    "  mov.b32 \t%f1404, %r670;\n"
    "  add.f32 \t%f655, %f1365, %f1404;\n"
    "  mov.b32 \t%r671, %f1367;\n"
    "  shfl.sync.bfly.b32 \t%r672|%p256, %r671, %r429, %r297, %r299;\n"
    "  mov.b32 \t%f1405, %r672;\n"
    "  add.f32 \t%f656, %f1367, %f1405;\n"
    "  mov.b32 \t%r673, %f1369;\n"
    "  shfl.sync.bfly.b32 \t%r674|%p257, %r673, %r429, %r297, %r299;\n"
    "  mov.b32 \t%f1406, %r674;\n"
    "  add.f32 \t%f657, %f1369, %f1406;\n"
    "  mov.b32 \t%r675, %f1371;\n"
    "  shfl.sync.bfly.b32 \t%r676|%p258, %r675, %r429, %r297, %r299;\n"
    "  mov.b32 \t%f1407, %r676;\n"
    "  add.f32 \t%f658, %f1371, %f1407;\n"
    "  mov.b32 \t%r677, %f1373;\n"
    "  shfl.sync.bfly.b32 \t%r678|%p259, %r677, %r429, %r297, %r299;\n"
    "  mov.b32 \t%f1408, %r678;\n"
    "  add.f32 \t%f659, %f1373, %f1408;\n"
    "  mov.b32 \t%r679, %f1375;\n"
    "  shfl.sync.bfly.b32 \t%r680|%p260, %r679, %r429, %r297, %r299;\n"
    "  mov.b32 \t%f1409, %r680;\n"
    "  add.f32 \t%f660, %f1375, %f1409;\n"
    "  mov.b32 \t%r681, %f1377;\n"
    "  shfl.sync.bfly.b32 \t%r682|%p261, %r681, %r429, %r297, %r299;\n"
    "  mov.b32 \t%f1410, %r682;\n"
    "  add.f32 \t%f661, %f1377, %f1410;\n"
    "  mov.b32 \t%r683, %f1379;\n"
    "  shfl.sync.bfly.b32 \t%r684|%p262, %r683, %r429, %r297, %r299;\n"
    "  mov.b32 \t%f1411, %r684;\n"
    "  add.f32 \t%f662, %f1379, %f1411;\n"
    "  bar.sync \t0;\n"
    "  and.b32  \t%r686, %r4, 7;\n"
    "  setp.ne.s32 \t%p263, %r686, 0;\n"
    "  @%p263 bra \t$L__BB23_119;\n"
    "  mul.f32 \t%f1412, %f602, %f663;\n"
    "  mul.f32 \t%f1413, %f601, %f663;\n"
    "  mul.f32 \t%f1414, %f600, %f663;\n"
    "  mul.f32 \t%f1415, %f599, %f663;\n"
    "  st.shared.v4.f32 \t[%rd150], {%f1415, %f1414, %f1413, %f1412};\n"
    "  st.shared.v4.f32 \t[%rd151], {%f631, %f632, %f633, %f634};\n"
    "$L__BB23_119:\n"
    "  setp.ne.s32 \t%p264, %r686, 1;\n"
    "  @%p264 bra \t$L__BB23_121;\n"
    "  mul.f32 \t%f1416, %f606, %f663;\n"
    "  mul.f32 \t%f1417, %f605, %f663;\n"
    "  mul.f32 \t%f1418, %f604, %f663;\n"
    "  mul.f32 \t%f1419, %f603, %f663;\n"
    "  st.shared.v4.f32 \t[%rd150+16], {%f1419, %f1418, %f1417, %f1416};\n"
    "  st.shared.v4.f32 \t[%rd151+16], {%f635, %f636, %f637, %f638};\n"
    "$L__BB23_121:\n"
    "  setp.ne.s32 \t%p265, %r686, 2;\n"
    "  @%p265 bra \t$L__BB23_123;\n"
    "  mul.f32 \t%f1420, %f610, %f663;\n"
    "  mul.f32 \t%f1421, %f609, %f663;\n"
    "  mul.f32 \t%f1422, %f608, %f663;\n"
    "  mul.f32 \t%f1423, %f607, %f663;\n"
    "  st.shared.v4.f32 \t[%rd150+32], {%f1423, %f1422, %f1421, %f1420};\n"
    "  st.shared.v4.f32 \t[%rd151+32], {%f639, %f640, %f641, %f642};\n"
    "$L__BB23_123:\n"
    "  setp.ne.s32 \t%p266, %r686, 3;\n"
    "  @%p266 bra \t$L__BB23_125;\n"
    "  mul.f32 \t%f1424, %f614, %f663;\n"
    "  mul.f32 \t%f1425, %f613, %f663;\n"
    "  mul.f32 \t%f1426, %f612, %f663;\n"
    "  mul.f32 \t%f1427, %f611, %f663;\n"
    "  st.shared.v4.f32 \t[%rd150+48], {%f1427, %f1426, %f1425, %f1424};\n"
    "  st.shared.v4.f32 \t[%rd151+48], {%f643, %f644, %f645, %f646};\n"
    "$L__BB23_125:\n"
    "  setp.ne.s32 \t%p267, %r686, 4;\n"
    "  @%p267 bra \t$L__BB23_127;\n"
    "  mul.f32 \t%f1428, %f618, %f663;\n"
    "  mul.f32 \t%f1429, %f617, %f663;\n"
    "  mul.f32 \t%f1430, %f616, %f663;\n"
    "  mul.f32 \t%f1431, %f615, %f663;\n"
    "  st.shared.v4.f32 \t[%rd150+64], {%f1431, %f1430, %f1429, %f1428};\n"
    "  st.shared.v4.f32 \t[%rd151+64], {%f647, %f648, %f649, %f650};\n"
    "$L__BB23_127:\n"
    "  setp.ne.s32 \t%p268, %r686, 5;\n"
    "  @%p268 bra \t$L__BB23_129;\n"
    "  mul.f32 \t%f1432, %f622, %f663;\n"
    "  mul.f32 \t%f1433, %f621, %f663;\n"
    "  mul.f32 \t%f1434, %f620, %f663;\n"
    "  mul.f32 \t%f1435, %f619, %f663;\n"
    "  st.shared.v4.f32 \t[%rd150+80], {%f1435, %f1434, %f1433, %f1432};\n"
    "  st.shared.v4.f32 \t[%rd151+80], {%f651, %f652, %f653, %f654};\n"
    "$L__BB23_129:\n"
    "  setp.ne.s32 \t%p269, %r686, 6;\n"
    "  @%p269 bra \t$L__BB23_131;\n"
    "  mul.f32 \t%f1436, %f626, %f663;\n"
    "  mul.f32 \t%f1437, %f625, %f663;\n"
    "  mul.f32 \t%f1438, %f624, %f663;\n"
    "  mul.f32 \t%f1439, %f623, %f663;\n"
    "  st.shared.v4.f32 \t[%rd150+96], {%f1439, %f1438, %f1437, %f1436};\n"
    "  st.shared.v4.f32 \t[%rd151+96], {%f655, %f656, %f657, %f658};\n"
    "$L__BB23_131:\n"
    "  setp.ne.s32 \t%p270, %r686, 7;\n"
    "  @%p270 bra \t$L__BB23_133;\n"
    "  mul.f32 \t%f1440, %f630, %f663;\n"
    "  mul.f32 \t%f1441, %f629, %f663;\n"
    "  mul.f32 \t%f1442, %f628, %f663;\n"
    "  mul.f32 \t%f1443, %f627, %f663;\n"
    "  st.shared.v4.f32 \t[%rd150+112], {%f1443, %f1442, %f1441, %f1440};\n"
    "  st.shared.v4.f32 \t[%rd151+112], {%f659, %f660, %f661, %f662};\n"
    "$L__BB23_133:\n"
    "  ld.param.u32 \t%r740, [alien_xf_attn_bwd_dkdv_param_8];\n"
    "  ld.param.u64 \t%rd484, [alien_xf_attn_bwd_dkdv_param_7];\n"
    "  ld.param.u64 \t%rd483, [alien_xf_attn_bwd_dkdv_param_6];\n"
    "  mul.lo.s32 \t%r739, %r1, %r740;\n"
    "  mov.u32 \t%r738, %ctaid.y;\n"
    "  sub.s32 \t%r737, %r738, %r739;\n"
    "  bar.sync \t0;\n"
    "  shr.u32 \t%r725, %r85, 6;\n"
    "  and.b32  \t%r726, %r725, 1;\n"
    "  cvta.shared.u64 \t%rd476, %rd91;\n"
    "{\n"
    ".reg .b32 temp_param_reg;\n"
    ".param .b64 param0;\n"
    "  st.param.b64 \t[param0+0], %rd476;\n"
    ".param .b64 param1;\n"
    "  st.param.b64 \t[param1+0], %rd483;\n"
    ".param .b64 param2;\n"
    "  st.param.b64 \t[param2+0], %rd6;\n"
    ".param .b32 param3;\n"
    "  st.param.b32 \t[param3+0], %r3;\n"
    ".param .b32 param4;\n"
    "  st.param.b32 \t[param4+0], %r83;\n"
    ".param .b32 param5;\n"
    "  st.param.b32 \t[param5+0], 0;\n"
    ".param .b32 param6;\n"
    "  st.param.b32 \t[param6+0], %r1;\n"
    ".param .b32 param7;\n"
    "  st.param.b32 \t[param7+0], %r737;\n"
    ".param .b32 param8;\n"
    "  st.param.b32 \t[param8+0], %r740;\n"
    ".param .b32 param9;\n"
    "  st.param.b32 \t[param9+0], %r726;\n"
    "  call.uni\n"
    "  _Z12attn_unstagePKfPvxiiiiiiii,\n"
    "  (\n"
    "  param0,\n"
    "  param1,\n"
    "  param2,\n"
    "  param3,\n"
    "  param4,\n"
    "  param5,\n"
    "  param6,\n"
    "  param7,\n"
    "  param8,\n"
    "  param9\n"
    ");\n"
    "}\n"
    "  shr.u32 \t%r730, %r85, 7;\n"
    "  and.b32  \t%r731, %r730, 1;\n"
    "  cvta.shared.u64 \t%rd478, %rd144;\n"
    "{\n"
    ".reg .b32 temp_param_reg;\n"
    ".param .b64 param0;\n"
    "  st.param.b64 \t[param0+0], %rd478;\n"
    ".param .b64 param1;\n"
    "  st.param.b64 \t[param1+0], %rd484;\n"
    ".param .b64 param2;\n"
    "  st.param.b64 \t[param2+0], %rd6;\n"
    ".param .b32 param3;\n"
    "  st.param.b32 \t[param3+0], %r3;\n"
    ".param .b32 param4;\n"
    "  st.param.b32 \t[param4+0], %r83;\n"
    ".param .b32 param5;\n"
    "  st.param.b32 \t[param5+0], 0;\n"
    ".param .b32 param6;\n"
    "  st.param.b32 \t[param6+0], %r1;\n"
    ".param .b32 param7;\n"
    "  st.param.b32 \t[param7+0], %r737;\n"
    ".param .b32 param8;\n"
    "  st.param.b32 \t[param8+0], %r740;\n"
    ".param .b32 param9;\n"
    "  st.param.b32 \t[param9+0], %r731;\n"
    "  call.uni\n"
    "  _Z12attn_unstagePKfPvxiiiiiiii,\n"
    "  (\n"
    "  param0,\n"
    "  param1,\n"
    "  param2,\n"
    "  param3,\n"
    "  param4,\n"
    "  param5,\n"
    "  param6,\n"
    "  param7,\n"
    "  param8,\n"
    "  param9\n"
    ");\n"
    "}\n"
    "  ret;\n"
    "}\n"
    ".visible .entry alien_xf_rope_bf16_v8(\n"
    "  .param .u64 alien_xf_rope_bf16_v8_param_0,\n"
    "  .param .u64 alien_xf_rope_bf16_v8_param_1,\n"
    "  .param .u64 alien_xf_rope_bf16_v8_param_2,\n"
    "  .param .u64 alien_xf_rope_bf16_v8_param_3,\n"
    "  .param .u64 alien_xf_rope_bf16_v8_param_4,\n"
    "  .param .u64 alien_xf_rope_bf16_v8_param_5,\n"
    "  .param .u64 alien_xf_rope_bf16_v8_param_6,\n"
    "  .param .u64 alien_xf_rope_bf16_v8_param_7,\n"
    "  .param .u32 alien_xf_rope_bf16_v8_param_8,\n"
    "  .param .u32 alien_xf_rope_bf16_v8_param_9,\n"
    "  .param .u32 alien_xf_rope_bf16_v8_param_10,\n"
    "  .param .u32 alien_xf_rope_bf16_v8_param_11,\n"
    "  .param .u32 alien_xf_rope_bf16_v8_param_12,\n"
    "  .param .u32 alien_xf_rope_bf16_v8_param_13,\n"
    "  .param .u32 alien_xf_rope_bf16_v8_param_14,\n"
    "  .param .u32 alien_xf_rope_bf16_v8_param_15,\n"
    "  .param .u64 alien_xf_rope_bf16_v8_param_16,\n"
    "  .param .u32 alien_xf_rope_bf16_v8_param_17,\n"
    "  .param .u32 alien_xf_rope_bf16_v8_param_18,\n"
    "  .param .f32 alien_xf_rope_bf16_v8_param_19\n"
    ")\n"
    "{\n"
    "  .reg .pred   %p<17>;\n"
    "  .reg .b16   %rs<33>;\n"
    "  .reg .f32   %f<146>;\n"
    "  .reg .b32   %r<141>;\n"
    "  .reg .b64   %rd<67>;\n"
    "  ld.param.u64   %rd63, [alien_xf_rope_bf16_v8_param_0];\n"
    "  ld.param.u64   %rd25, [alien_xf_rope_bf16_v8_param_1];\n"
    "  ld.param.u64   %rd26, [alien_xf_rope_bf16_v8_param_2];\n"
    "  ld.param.u64   %rd64, [alien_xf_rope_bf16_v8_param_3];\n"
    "  ld.param.u64   %rd28, [alien_xf_rope_bf16_v8_param_4];\n"
    "  ld.param.u64   %rd29, [alien_xf_rope_bf16_v8_param_5];\n"
    "  ld.param.u64   %rd30, [alien_xf_rope_bf16_v8_param_6];\n"
    "  ld.param.u64   %rd31, [alien_xf_rope_bf16_v8_param_7];\n"
    "  ld.param.u32   %r43, [alien_xf_rope_bf16_v8_param_8];\n"
    "  ld.param.u32   %r44, [alien_xf_rope_bf16_v8_param_9];\n"
    "  ld.param.u32   %r45, [alien_xf_rope_bf16_v8_param_10];\n"
    "  ld.param.u32   %r46, [alien_xf_rope_bf16_v8_param_11];\n"
    "  ld.param.u32   %r47, [alien_xf_rope_bf16_v8_param_12];\n"
    "  ld.param.u32   %r48, [alien_xf_rope_bf16_v8_param_13];\n"
    "  ld.param.u32   %r49, [alien_xf_rope_bf16_v8_param_14];\n"
    "  ld.param.u32   %r50, [alien_xf_rope_bf16_v8_param_15];\n"
    "  ld.param.u64   %rd32, [alien_xf_rope_bf16_v8_param_16];\n"
    "  ld.param.u32   %r51, [alien_xf_rope_bf16_v8_param_17];\n"
    "  ld.param.u32   %r52, [alien_xf_rope_bf16_v8_param_18];\n"
    "  ld.param.f32   %f1, [alien_xf_rope_bf16_v8_param_19];\n"
    "  mov.u32 %r54, %ctaid.y;\n"
    "  setp.eq.s32   %p2, %r54, 0;\n"
    "  @%p2 bra   $L__BB26_2;\n"
    "  setp.eq.s32   %p3, %r54, 1;\n"
    "  selp.b64   %rd63, %rd25, %rd26, %p3;\n"
    "$L__BB26_2:\n"
    "  @%p2 bra   $L__BB26_4;\n"
    "  setp.eq.s32   %p5, %r54, 1;\n"
    "  selp.b64   %rd64, %rd28, %rd29, %p5;\n"
    "$L__BB26_4:\n"
    "  setp.eq.s64   %p6, %rd64, 0;\n"
    "  setp.eq.s64   %p7, %rd63, 0;\n"
    "  or.pred    %p8, %p7, %p6;\n"
    "  @%p8 bra   $L__BB26_20;\n"
    "  shr.s32   %r2, %r45, 4;\n"
    "  mov.u32 %r56, %ctaid.x;\n"
    "  setp.eq.s64   %p9, %rd32, 0;\n"
    "  mov.u32   %r131, 0;\n"
    "  @%p9 bra   $L__BB26_7;\n"
    "  cvta.to.global.u64   %rd33, %rd32;\n"
    "  ld.global.u32   %r131, [%rd33];\n"
    "$L__BB26_7:\n"
    "  mov.u32 %r132, %tid.x;\n"
    "  mul.lo.s32   %r7, %r2, %r44;\n"
    "  setp.ge.s32   %p10, %r132, %r7;\n"
    "  @%p10 bra   $L__BB26_20;\n"
    "  div.s32   %r63, %r56, %r43;\n"
    "  mul.lo.s32   %r64, %r63, %r43;\n"
    "  sub.s32   %r65, %r56, %r64;\n"
    "  add.s32   %r66, %r65, %r51;\n"
    "  add.s32   %r67, %r66, %r131;\n"
    "  mul.wide.s32   %rd5, %r56, %r48;\n"
    "  cvt.s64.s32   %rd6, %r45;\n"
    "  mul.wide.s32   %rd7, %r63, %r44;\n"
    "  cvt.s64.s32   %rd8, %r43;\n"
    "  cvt.s64.s32   %rd9, %r65;\n"
    "  mul.wide.s32   %rd10, %r56, %r50;\n"
    "  shr.s32   %r68, %r45, 1;\n"
    "  cvt.s64.s32   %rd11, %r68;\n"
    "  mul.wide.s32   %rd12, %r67, %r68;\n"
    "  cvta.to.global.u64   %rd13, %rd63;\n"
    "  cvta.to.global.u64   %rd14, %rd30;\n"
    "  cvta.to.global.u64   %rd15, %rd31;\n"
    "  cvta.to.global.u64   %rd16, %rd64;\n"
    "  setp.lt.s32   %p11, %r67, %r52;\n"
    "  setp.gt.s32   %p12, %r67, -1;\n"
    "  and.pred    %p1, %p12, %p11;\n"
    "  mov.u32 %r128, %ntid.x;\n"
    "$L__BB26_9:\n"
    "  div.s32   %r69, %r132, %r2;\n"
    "  mul.lo.s32   %r70, %r69, %r2;\n"
    "  sub.s32   %r71, %r132, %r70;\n"
    "  shl.b32   %r9, %r71, 3;\n"
    "  cvt.s64.s32   %rd17, %r69;\n"
    "  setp.eq.s32   %p13, %r47, 0;\n"
    "  @%p13 bra   $L__BB26_11;\n"
    "  add.s64   %rd34, %rd7, %rd17;\n"
    "  mul.lo.s64   %rd35, %rd34, %rd8;\n"
    "  add.s64   %rd36, %rd35, %rd9;\n"
    "  mul.lo.s64   %rd37, %rd36, %rd6;\n"
    "  cvt.s64.s32   %rd38, %r9;\n"
    "  add.s64   %rd65, %rd37, %rd38;\n"
    "  bra.uni   $L__BB26_12;\n"
    "$L__BB26_11:\n"
    "  mul.lo.s64   %rd39, %rd17, %rd6;\n"
    "  add.s64   %rd40, %rd39, %rd5;\n"
    "  cvt.s64.s32   %rd41, %r9;\n"
    "  add.s64   %rd65, %rd40, %rd41;\n"
    "$L__BB26_12:\n"
    "  setp.eq.s32   %p14, %r49, 0;\n"
    "  @%p14 bra   $L__BB26_14;\n"
    "  add.s64   %rd42, %rd7, %rd17;\n"
    "  mul.lo.s64   %rd43, %rd42, %rd8;\n"
    "  add.s64   %rd44, %rd43, %rd9;\n"
    "  mul.lo.s64   %rd45, %rd44, %rd6;\n"
    "  cvt.s64.s32   %rd46, %r9;\n"
    "  add.s64   %rd66, %rd45, %rd46;\n"
    "  bra.uni   $L__BB26_15;\n"
    "$L__BB26_14:\n"
    "  mul.lo.s64   %rd47, %rd17, %rd6;\n"
    "  add.s64   %rd48, %rd47, %rd10;\n"
    "  cvt.s64.s32   %rd49, %r9;\n"
    "  add.s64   %rd66, %rd48, %rd49;\n"
    "$L__BB26_15:\n"
    "  shl.b64   %rd50, %rd65, 1;\n"
    "  add.s64   %rd51, %rd13, %rd50;\n"
    "  ld.global.v4.u32   {%r137, %r138, %r139, %r140}, [%rd51];\n"
    "  shl.b64   %rd52, %rd11, 1;\n"
    "  add.s64   %rd53, %rd51, %rd52;\n"
    "  ld.global.v4.u32   {%r133, %r134, %r135, %r136}, [%rd53];\n"
    "  setp.ge.s32   %p15, %r54, %r46;\n"
    "  @%p15 bra   $L__BB26_19;\n"
    "  @%p1 bra   $L__BB26_18;\n"
    "  bra.uni   $L__BB26_17;\n"
    "$L__BB26_18:\n"
    "  cvt.s64.s32   %rd54, %r9;\n"
    "  add.s64   %rd55, %rd12, %rd54;\n"
    "  shl.b64   %rd56, %rd55, 2;\n"
    "  add.s64   %rd57, %rd14, %rd56;\n"
    "  add.s64   %rd58, %rd15, %rd56;\n"
    "  ld.global.v4.f32   {%f82, %f83, %f84, %f85}, [%rd57];\n"
    "  ld.global.v4.f32   {%f90, %f91, %f92, %f93}, [%rd57+16];\n"
    "  ld.global.v4.f32   {%f98, %f99, %f100, %f101}, [%rd58];\n"
    "  ld.global.v4.f32   {%f106, %f107, %f108, %f109}, [%rd58+16];\n"
    "  shl.b32   %r112, %r137, 16;\n"
    "  mov.b32 %f50, %r112;\n"
    "  shl.b32   %r113, %r133, 16;\n"
    "  mov.b32 %f51, %r113;\n"
    "  mul.f32   %f114, %f98, %f1;\n"
    "  mul.f32   %f115, %f50, %f82;\n"
    "  mul.f32   %f116, %f51, %f114;\n"
    "  sub.f32   %f54, %f115, %f116;\n"
    "  mul.f32   %f117, %f50, %f114;\n"
    "  fma.rn.f32   %f56, %f51, %f82, %f117;\n"
    "  and.b32    %r114, %r137, -65536;\n"
    "  mov.b32 %f52, %r114;\n"
    "  and.b32    %r115, %r133, -65536;\n"
    "  mov.b32 %f53, %r115;\n"
    "  mul.f32   %f118, %f99, %f1;\n"
    "  mul.f32   %f119, %f52, %f83;\n"
    "  mul.f32   %f120, %f53, %f118;\n"
    "  sub.f32   %f55, %f119, %f120;\n"
    "  mul.f32   %f121, %f52, %f118;\n"
    "  fma.rn.f32   %f57, %f53, %f83, %f121;\n"
    "  cvt.rn.bf16.f32 %rs17, %f54;\n"
    "  cvt.rn.bf16.f32 %rs18, %f55;\n"
    "  mov.b32   %r137, {%rs17, %rs18};\n"
    "  cvt.rn.bf16.f32 %rs19, %f56;\n"
    "  cvt.rn.bf16.f32 %rs20, %f57;\n"
    "  mov.b32   %r133, {%rs19, %rs20};\n"
    "  shl.b32   %r116, %r138, 16;\n"
    "  mov.b32 %f58, %r116;\n"
    "  shl.b32   %r117, %r134, 16;\n"
    "  mov.b32 %f59, %r117;\n"
    "  mul.f32   %f122, %f100, %f1;\n"
    "  mul.f32   %f123, %f58, %f84;\n"
    "  mul.f32   %f124, %f59, %f122;\n"
    "  sub.f32   %f62, %f123, %f124;\n"
    "  mul.f32   %f125, %f58, %f122;\n"
    "  fma.rn.f32   %f64, %f59, %f84, %f125;\n"
    "  and.b32    %r118, %r138, -65536;\n"
    "  mov.b32 %f60, %r118;\n"
    "  and.b32    %r119, %r134, -65536;\n"
    "  mov.b32 %f61, %r119;\n"
    "  mul.f32   %f126, %f101, %f1;\n"
    "  mul.f32   %f127, %f60, %f85;\n"
    "  mul.f32   %f128, %f61, %f126;\n"
    "  sub.f32   %f63, %f127, %f128;\n"
    "  mul.f32   %f129, %f60, %f126;\n"
    "  fma.rn.f32   %f65, %f61, %f85, %f129;\n"
    "  cvt.rn.bf16.f32 %rs21, %f62;\n"
    "  cvt.rn.bf16.f32 %rs22, %f63;\n"
    "  mov.b32   %r138, {%rs21, %rs22};\n"
    "  cvt.rn.bf16.f32 %rs23, %f64;\n"
    "  cvt.rn.bf16.f32 %rs24, %f65;\n"
    "  mov.b32   %r134, {%rs23, %rs24};\n"
    "  shl.b32   %r120, %r139, 16;\n"
    "  mov.b32 %f66, %r120;\n"
    "  shl.b32   %r121, %r135, 16;\n"
    "  mov.b32 %f67, %r121;\n"
    "  mul.f32   %f130, %f106, %f1;\n"
    "  mul.f32   %f131, %f66, %f90;\n"
    "  mul.f32   %f132, %f67, %f130;\n"
    "  sub.f32   %f70, %f131, %f132;\n"
    "  mul.f32   %f133, %f66, %f130;\n"
    "  fma.rn.f32   %f72, %f67, %f90, %f133;\n"
    "  and.b32    %r122, %r139, -65536;\n"
    "  mov.b32 %f68, %r122;\n"
    "  and.b32    %r123, %r135, -65536;\n"
    "  mov.b32 %f69, %r123;\n"
    "  mul.f32   %f134, %f107, %f1;\n"
    "  mul.f32   %f135, %f68, %f91;\n"
    "  mul.f32   %f136, %f69, %f134;\n"
    "  sub.f32   %f71, %f135, %f136;\n"
    "  mul.f32   %f137, %f68, %f134;\n"
    "  fma.rn.f32   %f73, %f69, %f91, %f137;\n"
    "  cvt.rn.bf16.f32 %rs25, %f70;\n"
    "  cvt.rn.bf16.f32 %rs26, %f71;\n"
    "  mov.b32   %r139, {%rs25, %rs26};\n"
    "  cvt.rn.bf16.f32 %rs27, %f72;\n"
    "  cvt.rn.bf16.f32 %rs28, %f73;\n"
    "  mov.b32   %r135, {%rs27, %rs28};\n"
    "  shl.b32   %r124, %r140, 16;\n"
    "  mov.b32 %f74, %r124;\n"
    "  shl.b32   %r125, %r136, 16;\n"
    "  mov.b32 %f75, %r125;\n"
    "  mul.f32   %f138, %f108, %f1;\n"
    "  mul.f32   %f139, %f74, %f92;\n"
    "  mul.f32   %f140, %f75, %f138;\n"
    "  sub.f32   %f78, %f139, %f140;\n"
    "  mul.f32   %f141, %f74, %f138;\n"
    "  fma.rn.f32   %f80, %f75, %f92, %f141;\n"
    "  and.b32    %r126, %r140, -65536;\n"
    "  mov.b32 %f76, %r126;\n"
    "  and.b32    %r127, %r136, -65536;\n"
    "  mov.b32 %f77, %r127;\n"
    "  mul.f32   %f142, %f109, %f1;\n"
    "  mul.f32   %f143, %f76, %f93;\n"
    "  mul.f32   %f144, %f77, %f142;\n"
    "  sub.f32   %f79, %f143, %f144;\n"
    "  mul.f32   %f145, %f76, %f142;\n"
    "  fma.rn.f32   %f81, %f77, %f93, %f145;\n"
    "  cvt.rn.bf16.f32 %rs29, %f78;\n"
    "  cvt.rn.bf16.f32 %rs30, %f79;\n"
    "  mov.b32   %r140, {%rs29, %rs30};\n"
    "  cvt.rn.bf16.f32 %rs31, %f80;\n"
    "  cvt.rn.bf16.f32 %rs32, %f81;\n"
    "  mov.b32   %r136, {%rs31, %rs32};\n"
    "  bra.uni   $L__BB26_19;\n"
    "$L__BB26_17:\n"
    "  mov.u32   %r111, 2147483647;\n"
    "  mov.b32 %f4, %r111;\n"
    "  mov.b32 %f5, %r111;\n"
    "  mov.b32 %f8, %r111;\n"
    "  mov.b32 %f9, %r111;\n"
    "  cvt.rn.bf16.f32 %rs1, %f4;\n"
    "  cvt.rn.bf16.f32 %rs2, %f8;\n"
    "  mov.b32   %r137, {%rs1, %rs2};\n"
    "  cvt.rn.bf16.f32 %rs3, %f5;\n"
    "  cvt.rn.bf16.f32 %rs4, %f9;\n"
    "  mov.b32   %r133, {%rs3, %rs4};\n"
    "  mov.b32 %f16, %r111;\n"
    "  mov.b32 %f17, %r111;\n"
    "  mov.b32 %f20, %r111;\n"
    "  mov.b32 %f21, %r111;\n"
    "  cvt.rn.bf16.f32 %rs5, %f16;\n"
    "  cvt.rn.bf16.f32 %rs6, %f20;\n"
    "  mov.b32   %r138, {%rs5, %rs6};\n"
    "  cvt.rn.bf16.f32 %rs7, %f17;\n"
    "  cvt.rn.bf16.f32 %rs8, %f21;\n"
    "  mov.b32   %r134, {%rs7, %rs8};\n"
    "  mov.b32 %f28, %r111;\n"
    "  mov.b32 %f29, %r111;\n"
    "  mov.b32 %f32, %r111;\n"
    "  mov.b32 %f33, %r111;\n"
    "  cvt.rn.bf16.f32 %rs9, %f28;\n"
    "  cvt.rn.bf16.f32 %rs10, %f32;\n"
    "  mov.b32   %r139, {%rs9, %rs10};\n"
    "  cvt.rn.bf16.f32 %rs11, %f29;\n"
    "  cvt.rn.bf16.f32 %rs12, %f33;\n"
    "  mov.b32   %r135, {%rs11, %rs12};\n"
    "  mov.b32 %f40, %r111;\n"
    "  mov.b32 %f41, %r111;\n"
    "  mov.b32 %f44, %r111;\n"
    "  mov.b32 %f45, %r111;\n"
    "  cvt.rn.bf16.f32 %rs13, %f40;\n"
    "  cvt.rn.bf16.f32 %rs14, %f44;\n"
    "  mov.b32   %r140, {%rs13, %rs14};\n"
    "  cvt.rn.bf16.f32 %rs15, %f41;\n"
    "  cvt.rn.bf16.f32 %rs16, %f45;\n"
    "  mov.b32   %r136, {%rs15, %rs16};\n"
    "$L__BB26_19:\n"
    "  shl.b64   %rd59, %rd66, 1;\n"
    "  add.s64   %rd60, %rd16, %rd59;\n"
    "  st.global.v4.u32   [%rd60], {%r137, %r138, %r139, %r140};\n"
    "  add.s64   %rd62, %rd60, %rd52;\n"
    "  st.global.v4.u32   [%rd62], {%r133, %r134, %r135, %r136};\n"
    "  add.s32   %r132, %r128, %r132;\n"
    "  setp.lt.s32   %p16, %r132, %r7;\n"
    "  @%p16 bra   $L__BB26_9;\n"
    "$L__BB26_20:\n"
    "  ret;\n"
    "}\n"
    XF_FAST_PTX
    XF_HOT_PTX
    XF_V8_PTX;

#undef XF_V8_PTX
#undef XF_HOT_PTX
#undef XF_FAST_PTX
#undef XF_FAST_SWI_PTX
#undef XF_SWI_ELEM
#undef XF_FAST_NORM_PTX
#undef XF_NORM_UNROLL8
#undef XF_NORM_UNROLL4
#undef XF_NORM_MUL
#undef XF_NORM_SQ
#undef XF_FAST_VEC
#undef XF_FAST_PACK
#undef XF_FAST_BF_UNPACK_ALL
#undef XF_FAST_BF_UNPACK
#undef XF_FAST_MMA_PTX
#undef XF_MMA_VEC_LOOP
#undef XF_MMA_LDMATRIX
#undef XF_MMA_STAGE
#undef XF_GEMV_MMA_STORE
#undef XF_MMA_DOT
#undef XF_FAST_GEMV_PTX
#undef XF_GEMV_FMA
#undef XF_FAST_WARP_SUM
#undef XF_FAST_SHFL_ADD

/* -------------------------------------------------------------------------
 * Module loading
 * ------------------------------------------------------------------------- */

enum {
    XF_FN_NORM_FWD = 0,
    XF_FN_RMSNORM_BWD,
    XF_FN_SOFTMAX_FWD,
    XF_FN_SOFTMAX_BWD,
    XF_FN_XENT,
    XF_FN_BIAS_ACT,
    XF_FN_ACT_BWD,
    XF_FN_SWIGLU_FWD,
    XF_FN_SWIGLU_BWD,
    XF_FN_ROPE,
    XF_FN_KV_APPEND,
    XF_FN_DECODE_ATTN,
    XF_FN_EMBED_FWD,
    XF_FN_EMBED_BWD,
    XF_FN_POS_ADVANCE,
    XF_FN_OPT_BEGIN,
    XF_FN_GRAD_SUMSQ,
    XF_FN_ADAMW,
    XF_FN_CAST,
    XF_FN_ARGMAX,
    XF_FN_ATTN_FWD,
    XF_FN_ATTN_BWD_DQ,
    XF_FN_ATTN_BWD_DKDV,
    XF_FN_FAST,
    XF_FN_ROPE_BF16_V8,
    XF_FN_COUNT
};

static const char *const RT_XF_FN_NAMES[XF_FN_COUNT] = {
    "alien_xf_norm_fwd",    "alien_xf_rmsnorm_bwd", "alien_xf_softmax_fwd", "alien_xf_softmax_bwd",
    "alien_xf_xent_fwd_bwd", "alien_xf_bias_act",   "alien_xf_act_bwd",     "alien_xf_swiglu_fwd",
    "alien_xf_swiglu_bwd",  "alien_xf_rope",        "alien_xf_kv_append",   "alien_xf_decode_attn",
    "alien_xf_embed_fwd",   "alien_xf_embed_bwd",   "alien_xf_pos_advance", "alien_xf_opt_begin",
    "alien_xf_grad_sumsq",  "alien_xf_adamw",       "alien_xf_cast",        "alien_xf_argmax",
    "alien_xf_attn_fwd",    "alien_xf_attn_bwd_dq", "alien_xf_attn_bwd_dkdv", "alien_xf_fast",
    "alien_xf_rope_bf16_v8",
};

typedef char rt_xf_fn_table_fits[(XF_FN_COUNT <= RT_XFORM_MAX_FNS) ? 1 : -1];

/* Vectorized training kernels of XF_HOT_PTX. The fixed xform_fn table has no free slots, so their handles
 * live here, filled whenever rt_cuda_ensure_xform_mod loads the module (one RtState per daemon process). */
enum { XF_HOT_ROPE, XF_HOT_SWIGLU_BWD, XF_HOT_SWIGLU_FWD, XF_HOT_RMS_DX, XF_HOT_RMS_DW, XF_HOT_NORM_FWD,
       XF_HOT_NORM_FWD_V8, XF_HOT_RMS_DX_V8, XF_HOT_RMS_DW_V8, XF_HOT_COUNT };
static const char *const RT_XF_HOT_NAMES[XF_HOT_COUNT] = {
    "alien_xf_rope_v4", "alien_xf_swiglu_bwd_v4", "alien_xf_swiglu_fwd_v4", "alien_xf_rmsnorm_dx_v4",
    "alien_xf_rmsnorm_dw_v4", "alien_xf_norm_fwd_v4",
    "alien_xf_norm_fwd_v8", "alien_xf_rmsnorm_dx_v8", "alien_xf_rmsnorm_dw_v8"};
static struct { CUmodule mod; CUfunction fn[XF_HOT_COUNT]; } rt_xf_hot_cache;

/* Upper bound for every int shape argument: kernels use 32-bit counters advanced by grid strides,
 * so dims stay <= 2^30 to keep `i + stride` from wrapping (element counts are int64). */
#define XF_MAX_DIM (1 << 30)

#define XF_ERR(code, ...)                                                   \
    do {                                                                    \
        if (errcode) snprintf(errcode, 64, "%s", (code));                   \
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, __VA_ARGS__);      \
    } while (0)

/* Only permanent module/JIT incompatibilities suppress future load attempts. */
static bool rt_xf_ptx_permanently_unavailable(CUresult r) {
    enum { NO_BINARY_FOR_GPU = 209, INVALID_PTX = 218, JIT_NOT_FOUND = 221,
           UNSUPPORTED_PTX_VERSION = 222, JIT_DISABLED = 223 };
    return r == NO_BINARY_FOR_GPU || r == INVALID_PTX || r == JIT_NOT_FOUND ||
           r == UNSUPPORTED_PTX_VERSION || r == JIT_DISABLED;
}

static bool rt_cuda_ensure_xform_mod(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.xform_mod) return true;
    if (!st->is_cuda || !st->cu.loaded) {
        XF_ERR("ERR_NO_CUDA", "CUDA not initialized");
        return false;
    }
    /* This field is otherwise zero before loading and positive after loading. */
    if (st->cu.xform_sm_count < 0) {
        XF_ERR("ERR_CUDA", "XFORM PTX unavailable (cached CUDA error %d)", -st->cu.xform_sm_count);
        return false;
    }
    if (st->cu.is_capturing) {
        /* cuModuleLoadDataEx is not legal inside THREAD_LOCAL stream capture. */
        XF_ERR("ERR_INVALID_ARG", "XFORM kernels not loaded yet: run any XFORM verb once before CGRAPH_BEGIN");
        return false;
    }
    CUmodule mod = NULL;
    CUresult r = st->cu.cuModuleLoadDataEx(&mod, RT_CUDA_XFORM_PTX, 0, NULL, NULL);
    if (r != CUDA_SUCCESS || !mod) {
        if (rt_xf_ptx_permanently_unavailable(r)) st->cu.xform_sm_count = -r;
        XF_ERR("ERR_CUDA", "cuModuleLoadDataEx(xform) failed: %d", r);
        return false;
    }
    for (int i = 0; i < XF_FN_COUNT; ++i) {
        if (st->cu.cuModuleGetFunction(&st->cu.xform_fn[i], mod, RT_XF_FN_NAMES[i]) != CUDA_SUCCESS) {
            st->cu.cuModuleUnload(mod);
            XF_ERR("ERR_CUDA", "cuModuleGetFunction(%s) failed", RT_XF_FN_NAMES[i]);
            return false;
        }
    }
    rt_xf_hot_cache.mod = NULL;
    for (int i = 0; i < XF_HOT_COUNT; ++i) {
        if (st->cu.cuModuleGetFunction(&rt_xf_hot_cache.fn[i], mod, RT_XF_HOT_NAMES[i]) != CUDA_SUCCESS) {
            st->cu.cuModuleUnload(mod);
            XF_ERR("ERR_CUDA", "cuModuleGetFunction(%s) failed", RT_XF_HOT_NAMES[i]);
            return false;
        }
    }
    rt_xf_hot_cache.mod = mod;
    int sms = 0;
    /* 16 == CU_DEVICE_ATTRIBUTE_MULTIPROCESSOR_COUNT */
    if (!st->cu.cuDeviceGetAttribute || st->cu.cuDeviceGetAttribute(&sms, 16, st->cu.dev) != CUDA_SUCCESS ||
        sms <= 0) {
        sms = 108;
    }
    st->cu.xform_sm_count = sms;
    st->cu.xform_mod = mod;
    return true;
}

/* -------------------------------------------------------------------------
 * Argument parsing: pointer tokens are "<handle>" or "<handle>+<elem_offset>"; "0" = absent.
 * ------------------------------------------------------------------------- */

typedef struct {
    bool present;
    RtSlot *slot;
    CUdeviceptr ptr;
    int64_t avail; /* elements from ptr to the end of the slot */
    RtDtype dt;
} XfArg;

enum { XF_F32 = 1, XF_BF16 = 2, XF_I32 = 4, XF_I64 = 8, XF_F16 = 16,
       XF_FLOAT = XF_F32 | XF_BF16, XF_IDX = XF_I32 | XF_I64 };

static bool rt_xf_arg(RtState *st, const char *tok, XfArg *a, char *errcode, char *errbuf, size_t errsz) {
    memset(a, 0, sizeof(*a));
    if (!tok || strcmp(tok, "0") == 0) return true;
    char hbuf[32];
    const char *plus = strchr(tok, '+');
    size_t hl = plus ? (size_t)(plus - tok) : strlen(tok);
    if (hl == 0 || hl >= sizeof(hbuf)) {
        XF_ERR("ERR_PARSE", "bad tensor token '%s'", tok);
        return false;
    }
    memcpy(hbuf, tok, hl);
    hbuf[hl] = '\0';
    uint64_t h = 0;
    int64_t off = 0;
    if (!rt_parse_u64(hbuf, &h) || (plus && (!rt_parse_i64(plus + 1, &off) || off < 0))) {
        XF_ERR("ERR_PARSE", "bad tensor token '%s'", tok);
        return false;
    }
    RtSlot *s = rt_lookup_handle(st, h);
    if (!s || !s->is_cuda || !s->dev_ptr) {
        XF_ERR("ERR_INVALID_ARG", "tensor '%s' is not a live CUDA slot", tok);
        return false;
    }
    if (off > s->numel) {
        XF_ERR("ERR_INVALID_ARG", "offset %" PRId64 " beyond slot numel %" PRId64, off, s->numel);
        return false;
    }
    a->present = true;
    a->slot = s;
    a->dt = s->dtype;
    a->avail = s->numel - off;
    a->ptr = s->dev_ptr + (CUdeviceptr)((uint64_t)off * (uint64_t)rt_dtype_size(s->dtype));
    return true;
}

static int rt_xf_dtmask(RtDtype dt) {
    switch (dt) {
        case DT_F32: return XF_F32;
        case DT_BF16: return XF_BF16;
        case DT_F16: return XF_F16;
        case DT_I32: return XF_I32;
        case DT_I64: return XF_I64;
        default: return 0;
    }
}

/* Validates presence (if required), dtype class, and that at least `need` elements are addressable. */
static bool rt_xf_need(const XfArg *a, bool required, int allowed, int64_t need, const char *name,
                       char *errcode, char *errbuf, size_t errsz) {
    if (!a->present) {
        if (!required) return true;
        XF_ERR("ERR_INVALID_ARG", "%s: missing required tensor", name);
        return false;
    }
    if (!(rt_xf_dtmask(a->dt) & allowed)) {
        XF_ERR("ERR_DTYPE", "%s: unsupported dtype %d", name, (int)a->dt);
        return false;
    }
    if (need < 0 || a->avail < need) {
        XF_ERR("ERR_INVALID_ARG", "%s: needs %" PRId64 " elements, slot has %" PRId64, name, need, a->avail);
        return false;
    }
    return true;
}

/* True iff the byte ranges [a, a+na*es_a) and [b, b+nb*es_b) of two present tensors overlap in memory. */
static bool rt_xf_overlaps(const XfArg *a, int64_t na, const XfArg *b, int64_t nb) {
    if (!a->present || !b->present || na <= 0 || nb <= 0) return false;
    uint64_t ab = (uint64_t)na * (uint64_t)rt_dtype_size(a->dt);
    uint64_t bb = (uint64_t)nb * (uint64_t)rt_dtype_size(b->dt);
    uint64_t a0 = (uint64_t)a->ptr, b0 = (uint64_t)b->ptr;
    return (a0 <= b0) ? ((b0 - a0) < ab) : ((a0 - b0) < bb);
}

/* Equal-stride rectangular views can share a backing allocation without sharing any elements.
 * Test both neighboring row alignments, but only for row deltas that actually exist. */
static bool rt_xf_strided_overlap(const XfArg *a, const XfArg *b, int64_t ld, int64_t w, int64_t T) {
    if (!a->present || !b->present || w <= 0 || T <= 0) return false;
    size_t esa = rt_dtype_size(a->dt);
    uint64_t delta = a->ptr < b->ptr ? (uint64_t)(b->ptr - a->ptr) : (uint64_t)(a->ptr - b->ptr);
    if (a->dt != b->dt || (delta % esa) != 0) {
        int64_t span = (T - 1) * ld + w;
        return rt_xf_overlaps(a, span, b, span);
    }
    uint64_t diff = delta / esa;
    uint64_t rows = diff / (uint64_t)ld;
    int64_t rem = (int64_t)(diff % (uint64_t)ld);
    return (rows < (uint64_t)T && rem < w) || (rows + 1 < (uint64_t)T && ld - rem < w);
}

/* Elementwise and row-local kernels can overwrite an input only with an exact same-width view. */
static bool rt_xf_check_exact_alias(const char *verb, const XfArg *out, int64_t n,
                                    const XfArg *in, int64_t ni, bool exact_allowed,
                                    char *errcode, char *errbuf, size_t errsz) {
    if (!rt_xf_overlaps(out, n, in, ni) ||
        (exact_allowed && out->ptr == in->ptr && n == ni &&
         rt_dtype_size(out->dt) == rt_dtype_size(in->dt))) return true;
    XF_ERR("ERR_INVALID_ARG", "%s: incompatible output/input overlap", verb);
    return false;
}

/* Rejects any overlap between output i (extent no[i]) and the other listed tensors (outputs and inputs)
 * for verbs whose kernels are not alias-safe. */
static bool rt_xf_check_disjoint(const char *verb, const XfArg *const *outs, const int64_t *no, int nouts,
                                 const XfArg *const *ins, const int64_t *ni, int nins,
                                 char *errcode, char *errbuf, size_t errsz) {
    for (int i = 0; i < nouts; ++i) {
        for (int j = i + 1; j < nouts; ++j) {
            if (rt_xf_overlaps(outs[i], no[i], outs[j], no[j])) {
                XF_ERR("ERR_INVALID_ARG", "%s: output tensors %d and %d overlap", verb, i, j);
                return false;
            }
        }
        for (int j = 0; j < nins; ++j) {
            if (rt_xf_overlaps(outs[i], no[i], ins[j], ni[j])) {
                XF_ERR("ERR_INVALID_ARG", "%s: output %d overlaps input %d (not alias-safe)", verb, i, j);
                return false;
            }
        }
    }
    return true;
}

/* Dtype bit for kernel flags: f32/i32 -> 0, bf16/i64 -> 1 (absent -> 0). */
static int rt_xf_bit(const XfArg *a, int bit) {
    if (!a->present) return 0;
    return (a->dt == DT_BF16 || a->dt == DT_I64) ? (1 << bit) : 0;
}

static CUdeviceptr rt_xf_p(const XfArg *a) { return a->present ? a->ptr : (CUdeviceptr)0; }

static bool rt_xf_int(const char *s, int lo, int hi, int *out) {
    int v = 0;
    if (!rt_parse_int(s, &v) || v < lo || v > hi) return false;
    *out = v;
    return true;
}

static bool rt_xf_f64(const char *s, double *out) {
    if (!s || !*s) return false;
    char *end = NULL;
    errno = 0;
    double v = strtod(s, &end);
    if (!end || *end != '\0' || errno == ERANGE || !isfinite(v)) return false;
    *out = v;
    return true;
}

/* Overflow-checked a*b (and a*b*c) in int64. */
static bool rt_xf_mul(int64_t a, int64_t b, int64_t *out) { return !__builtin_mul_overflow(a, b, out); }

static bool rt_xf_launch(RtState *st, int fn, unsigned gx, unsigned gy, unsigned bx, unsigned by,
                         unsigned smem, void **params, const char *name,
                         char *errcode, char *errbuf, size_t errsz) {
    if (gx == 0 || gy == 0) return true;
    CUresult r = st->cu.cuLaunchKernel(st->cu.xform_fn[fn], gx, gy, 1u, bx, by, 1u, smem, st->cu.stream,
                                       params, NULL);
    if (r != CUDA_SUCCESS) {
        rt_cgraph_mark_failed(st);
        XF_ERR("ERR_CUDA", "%s launch failed: %d", name, r);
        return false;
    }
    st->cuda_launches++;
    return true;
}

/* Launch one of the vectorized training kernels of XF_HOT_PTX (handles cached at module load). Every caller
 * has already loaded the module. */
static bool rt_xf_launch_hot(RtState *st, int hot, unsigned gx, unsigned gy, unsigned bx,
                             unsigned by, void **params, const char *verb,
                             char *errcode, char *errbuf, size_t errsz) {
    CUfunction fn = rt_xf_hot_cache.mod == st->cu.xform_mod ? rt_xf_hot_cache.fn[hot] : NULL;
    if (!fn) {
        rt_cgraph_mark_failed(st);
        XF_ERR("ERR_CUDA", "%s: vectorized kernel %s not loaded", verb, RT_XF_HOT_NAMES[hot]);
        return false;
    }
    if (gx == 0 || gy == 0) return true;
    CUresult r = st->cu.cuLaunchKernel(fn, gx, gy, 1u, bx, by, 1u, 0u, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) {
        rt_cgraph_mark_failed(st);
        XF_ERR("ERR_CUDA", "%s launch failed: %d", verb, r);
        return false;
    }
    st->cuda_launches++;
    return true;
}

/* True when an absent tensor or a view whose start is aligned to 4 elements (one vector access). */
static bool rt_xf_al4(const XfArg *a) {
    return !a->present || (a->ptr % (4u * (uint64_t)rt_dtype_size(a->dt))) == 0;
}

/* Launch a warmed, scratch-free fast kernel on the currently selected stream. */
static bool rt_xf_fast(RtState *st, CUdeviceptr p0, CUdeviceptr p1, CUdeviceptr p2, CUdeviceptr p3, CUdeviceptr p4,
                       unsigned a, unsigned b, unsigned c, float eps, float scale, unsigned mode,
                       unsigned gx, unsigned gy, unsigned bx, const char *name,
                       char *errcode, char *errbuf, size_t errsz) {
    if (!rt_cuda_ensure_xform_mod(st, errcode, errbuf, errsz)) return false;
    void *params[] = {&p0, &p1, &p2, &p3, &p4, &a, &b, &c, &eps, &scale, &mode};
    return rt_xf_launch(st, XF_FN_FAST, gx, gy, bx, 1u, 0u, params, name, errcode, errbuf, errsz);
}

/* CUDA_BF16_GEMV x w y M N K, with packed weights [N,K] and FP32 accumulation. */
static bool rt_xf_bf16_gemv(RtState *st, const XfArg *a, unsigned m, unsigned n, unsigned k,
                             char *errcode, char *errbuf, size_t errsz) {
    CUdeviceptr align = a[0].ptr | a[1].ptr;
    unsigned mode = XF_FAST_GEMV_SCALAR, cols = 4u, gy = m;
    if (m > 1u && k % 16u == 0 && (align & 3u) == 0) {
        mode = k % 32u == 0 && (align & 15u) == 0 ? XF_FAST_GEMV_MMA_VEC : XF_FAST_GEMV_MMA;
        cols = 16u;
        gy = 1u;
    } else if (k % 8u == 0 && (align & 15u) == 0) {
        mode = XF_FAST_GEMV_VEC;
    }
    return rt_xf_fast(st, a[0].ptr, a[1].ptr, a[2].ptr, 0, 0, n, k, m, 0.0f, 0.0f, mode,
                       (n + cols - 1u) / cols, gy, 128u, "CUDA_BF16_GEMV", errcode, errbuf, errsz);
}

static bool rt_xf_memset0(RtState *st, const XfArg *a, int64_t n, char *errcode, char *errbuf, size_t errsz) {
    if (!a->present || n <= 0) return true;
    size_t es = rt_dtype_size(a->dt);
    CUresult r;
    if (es == 4 && st->cu.cuMemsetD32Async) {
        r = st->cu.cuMemsetD32Async(a->ptr, 0u, (size_t)n, st->cu.stream);
    } else if (es == 2 && st->cu.cuMemsetD16Async) {
        r = st->cu.cuMemsetD16Async(a->ptr, 0u, (size_t)n, st->cu.stream);
    } else if (st->cu.cuMemsetD8Async) {
        r = st->cu.cuMemsetD8Async(a->ptr, 0u, (size_t)n * es, st->cu.stream);
    } else {
        rt_cgraph_mark_failed(st);
        XF_ERR("ERR_CUDA", "async memset unavailable");
        return false;
    }
    if (r != CUDA_SUCCESS) {
        rt_cgraph_mark_failed(st);
        XF_ERR("ERR_CUDA", "async memset failed: %d", r);
        return false;
    }
    return true;
}

/* After a partial write, discard a captured graph or poison the eager session. */
static bool rt_xf_launch_after_write(RtState *st, bool ok, bool prior_write) {
    if (!ok && prior_write) {
        if (st->cu.is_capturing) rt_cgraph_mark_failed(st);
        else st->poisoned = true;
    }
    return ok;
}

/* Row/thread geometry for the norm kernels: TPR threads per row (multiple of 32), <= 8 cols per thread.
 * Few rows (decode, M <= 64): ~2 cols per thread so a lone row is spread over more warps. */
static bool rt_xf_norm_geom(int D, int M, unsigned *tpr, unsigned *rpb) {
    int t = (D + 7) / 8;
    if (M <= 64) {
        int t2 = (D + 1) / 2;
        t = t2 > 1024 ? 1024 : t2;
        if (t < (D + 7) / 8) t = (D + 7) / 8;
    }
    t = ((t + 31) / 32) * 32;
    if (t < 32) t = 32;
    if (t > 1024 || D > 8 * t) return false;
    int r = 256 / t;
    if (r < 1) r = 1;
    if (r > 32) r = 32;
    *tpr = (unsigned)t;
    *rpb = (unsigned)r;
    return true;
}

/* Parses the first n pointer tokens (toks[3..3+n)) into A[0..n); remaining entries stay absent. */
#define XF_PARSE_ARGS(n)                                                                  \
    XfArg A[8];                                                                           \
    memset(A, 0, sizeof(A));                                                              \
    for (int ai = 0; ai < (n) && ai < 8; ++ai)                                            \
        if (!rt_xf_arg(st, toks[3 + ai], &A[ai], errcode, errbuf, errsz)) return false;

/* -------------------------------------------------------------------------
 * Kernel wrappers (each returns false with errcode/errbuf filled on error)
 * ------------------------------------------------------------------------- */

/* kind: 0 = RMSNORM_FWD, 1 = RESIDUAL_RMSNORM_FWD, 2 = LAYERNORM_FWD.
 * CUDA_RMS_NORM_RESIDUAL is an alias of kind 1 (pass x for xsum to update in place). */
/* Forward declaration for wide BF16 RMSNorm (D > 8192, rt_cublaslt_fp4.h). */
static bool rt_fp4_rmsnorm_wide_bf16(RtState *st, CUdeviceptr px, CUdeviceptr pr, CUdeviceptr pw,
                                     CUdeviceptr pxs, CUdeviceptr py, int M, int D, float eps,
                                     char *errcode, char *errbuf, size_t errsz);

static bool rt_xf_norm_fwd(RtState *st, int kind, char **toks, int ntoks,
                           char *errcode, char *errbuf, size_t errsz) {
    int np = kind == 0 ? 4 : 7; /* pointer args */
    if (ntoks != 3 + np + 3) {
        XF_ERR("ERR_PARSE", "norm fwd expects %d args", np + 3);
        return false;
    }
    XF_PARSE_ARGS(np)
    XfArg x, r = {0}, rb = {0}, w, b = {0}, xs = {0}, y, inv = {0};
    if (kind == 0) {
        x = A[0]; w = A[1]; y = A[2]; inv = A[3];
    } else if (kind == 1) {
        x = A[0]; r = A[1]; rb = A[2]; w = A[3]; xs = A[4]; y = A[5]; inv = A[6];
    } else {
        x = A[0]; r = A[1]; rb = A[2]; w = A[3]; b = A[4]; xs = A[5]; y = A[6];
    }
    int M = 0, D = 0;
    double eps = 0.0;
    if (!rt_xf_int(toks[3 + np], 1, XF_MAX_DIM, &M) || !rt_xf_int(toks[4 + np], 1, XF_MAX_DIM, &D) ||
        !rt_xf_f64(toks[5 + np], &eps) || !(eps >= 0.0)) {
        XF_ERR("ERR_PARSE", "norm fwd: bad M/D/eps");
        return false;
    }
    if (!isfinite((float)eps)) {
        XF_ERR("ERR_INVALID_ARG", "norm fwd: eps must stay finite as f32 (every path passes (float)eps)");
        return false;
    }
    int64_t MD = 0;
    unsigned tpr = 0, rpb = 0;
    bool wide_rms = (kind != 2 && D > 8192 && D <= 65536 && (D & 7) == 0);
    if (!rt_xf_mul(M, D, &MD) || (!wide_rms && !rt_xf_norm_geom(D, M, &tpr, &rpb))) {
        XF_ERR("ERR_INVALID_ARG", "norm fwd: unsupported shape M=%d D=%d (D <= 8192)", M, D);
        return false;
    }
    if (!rt_xf_need(&x, true, XF_FLOAT, MD, "x", errcode, errbuf, errsz) ||
        !rt_xf_need(&r, false, XF_FLOAT, MD, "r", errcode, errbuf, errsz) ||
        !rt_xf_need(&rb, false, XF_FLOAT, D, "rbias", errcode, errbuf, errsz) ||
        !rt_xf_need(&w, false, XF_FLOAT, D, "w", errcode, errbuf, errsz) ||
        !rt_xf_need(&b, false, XF_FLOAT, D, "b", errcode, errbuf, errsz) ||
        !rt_xf_need(&xs, false, XF_FLOAT, MD, "xsum", errcode, errbuf, errsz) ||
        !rt_xf_need(&y, true, XF_FLOAT, MD, "y", errcode, errbuf, errsz) ||
        !rt_xf_need(&inv, false, XF_F32, M, "inv_rms", errcode, errbuf, errsz))
        return false;
    const XfArg *args[] = {&x, &r, &rb, &w, &b, &xs, &y, &inv};
    const int64_t sizes[] = {MD, MD, D, D, D, MD, MD, M};
    for (int i = 5; i < 8; ++i) {
        for (int j = 0; j < i; ++j) {
            if (!rt_xf_check_exact_alias("XFORM_NORM_FWD", args[i], sizes[i], args[j], sizes[j],
                                         i < 7 && j < 2, errcode, errbuf, errsz)) return false;
        }
    }
    if (wide_rms) {
        if (x.dt != DT_BF16 || y.dt != DT_BF16 || rb.present || inv.present ||
            (r.present && r.dt != DT_BF16) || (w.present && w.dt != DT_BF16) ||
            (xs.present && xs.dt != DT_BF16) ||
            ((x.ptr | rt_xf_p(&r) | rt_xf_p(&w) | rt_xf_p(&xs) | y.ptr) & 15u) != 0) {
            XF_ERR("ERR_INVALID_ARG", "norm fwd: D > 8192 requires 16B-aligned bf16 RMSNorm without bias/inv");
            return false;
        }
        return rt_fp4_rmsnorm_wide_bf16(st, x.ptr, rt_xf_p(&r), rt_xf_p(&w), rt_xf_p(&xs), y.ptr,
                                        M, D, (float)eps, errcode, errbuf, errsz);
    }
    unsigned pack = x.dt == DT_BF16 ? 8u : 4u;
    unsigned width = (unsigned)D / pack;
    if (kind == 1 && r.present && !rb.present && w.present && !inv.present && r.dt == x.dt &&
        w.dt == x.dt && y.dt == x.dt && (!xs.present || xs.dt == x.dt) && (unsigned)D % pack == 0 &&
        width <= 1024u && ((x.ptr | r.ptr | w.ptr | y.ptr | rt_xf_p(&xs)) & 15u) == 0) {
        unsigned mode = x.dt == DT_BF16 ? XF_FAST_NORM_BF16 : XF_FAST_NORM_F32;
        return rt_xf_fast(st, x.ptr, r.ptr, w.ptr, y.ptr, rt_xf_p(&xs), width, 0, 0,
                           (float)eps, 1.0f / (float)D, mode, (unsigned)M, 1u, (width + 31u) & ~31u,
                           "CUDA_RMS_NORM_RESIDUAL", errcode, errbuf, errsz);
    }
    if (!rt_cuda_ensure_xform_mod(st, errcode, errbuf, errsz)) return false;
    int dt = rt_xf_bit(&x, 0) | rt_xf_bit(&r, 1) | rt_xf_bit(&rb, 2) | rt_xf_bit(&w, 3) | rt_xf_bit(&b, 4) |
             rt_xf_bit(&xs, 5) | rt_xf_bit(&y, 6);
    int ln = kind == 2 ? 1 : 0;
    float feps = (float)eps;
    CUdeviceptr px = rt_xf_p(&x), pr = rt_xf_p(&r), prb = rt_xf_p(&rb), pw = rt_xf_p(&w), pb = rt_xf_p(&b),
                pxs = rt_xf_p(&xs), py = rt_xf_p(&y), pinv = rt_xf_p(&inv);
    void *params[13] = {&px, &pr, &prb, &pw, &pb, &pxs, &py, &pinv, &M, &D, &feps, &dt, &ln};
    /* Training-sized row counts: one block per row, vectorized columns per thread. */
    bool al4 = true;
    for (int i = 0; i < 7; ++i) al4 = al4 && rt_xf_al4(args[i]);
    /* v8 path: 8 elements per thread, handles D up to 8192 (D/8 <= 1024 threads). */
    if (al4 && D % 8 == 0 && D / 8 <= 1024 && D / 4 > 1024)
        return rt_xf_launch_hot(st, XF_HOT_NORM_FWD_V8, (unsigned)M, 1u, (unsigned)((D / 8 + 31) / 32 * 32),
                                1u, params, "XFORM_NORM_FWD", errcode, errbuf, errsz);
    /* v4 path: 4 elements per thread, handles D up to 4096 (D/4 <= 1024 threads). */
    if (al4 && M >= 256 && D % 4 == 0 && D / 4 <= 1024)
        return rt_xf_launch_hot(st, XF_HOT_NORM_FWD, (unsigned)M, 1u, (unsigned)((D / 4 + 31) / 32 * 32),
                                1u, params, "XFORM_NORM_FWD", errcode, errbuf, errsz);
    unsigned gx = (unsigned)(((int64_t)M + rpb - 1) / rpb);
    return rt_xf_launch(st, XF_FN_NORM_FWD, gx, 1u, tpr, rpb, 0u, params, "XFORM_NORM_FWD",
                        errcode, errbuf, errsz);
}

/* Vectorized RMSNorm backward (D % 4 == 0, 4-element aligned views): the weight gradient pass runs
 * first because dx / dx2 may exactly alias dy or x, then one block per row writes dx (+ dres, dx2).
 * p holds dy x w inv dres dx dx2 dw; dt uses the XFORM_RMSNORM_BWD bit layout. */
static bool rt_xf_rmsnorm_bwd_v4(RtState *st, CUdeviceptr *p, int M, int D, int dt, bool zeroed,
                                 char *errcode, char *errbuf, size_t errsz) {
    const char *verb = "XFORM_RMSNORM_BWD";
    if (p[7]) {
        int col_blocks = (D + 127) / 128;
        int64_t want = (4 * (int64_t)st->cu.xform_sm_count + col_blocks - 1) / col_blocks;
        int64_t max_splits = ((int64_t)M + 7) / 8;
        int64_t splits = want < 1 ? 1 : (want > max_splits ? max_splits : want);
        int rows = (int)(((int64_t)M + splits - 1) / splits);
        unsigned gy = (unsigned)(((int64_t)M + rows - 1) / rows);
        int dwdt = dt & 3;
        void *dw_params[8] = {&p[0], &p[1], &p[3], &p[7], &M, &D, &rows, &dwdt};
        if (!rt_xf_launch_hot(st, XF_HOT_RMS_DW, (unsigned)col_blocks, gy, 32u, 8u, dw_params,
                              verb, errcode, errbuf, errsz))
            return rt_xf_launch_after_write(st, false, zeroed);
    }
    unsigned threads = (unsigned)((D / 4 + 31) / 32 * 32);
    void *params[10] = {&p[0], &p[1], &p[2], &p[3], &p[4], &p[5], &p[6], &M, &D, &dt};
    bool ok = rt_xf_launch_hot(st, XF_HOT_RMS_DX, (unsigned)M, 1u, threads, 1u, params, verb,
                               errcode, errbuf, errsz);
    return rt_xf_launch_after_write(st, ok, zeroed || p[7]);
}

/* Vectorized RMSNorm backward v8 (D % 8 == 0, D/8 <= 1024, 4-element aligned views). */
static bool rt_xf_rmsnorm_bwd_v8(RtState *st, CUdeviceptr *p, int M, int D, int dt, bool zeroed,
                                 char *errcode, char *errbuf, size_t errsz) {
    const char *verb = "XFORM_RMSNORM_BWD";
    if (p[7]) {
        int col_blocks = (D + 255) / 256;
        int64_t want = (4 * (int64_t)st->cu.xform_sm_count + col_blocks - 1) / col_blocks;
        int64_t max_splits = ((int64_t)M + 7) / 8;
        int64_t splits = want < 1 ? 1 : (want > max_splits ? max_splits : want);
        int rows = (int)(((int64_t)M + splits - 1) / splits);
        unsigned gy = (unsigned)(((int64_t)M + rows - 1) / rows);
        int dwdt = dt & 3;
        void *dw_params[8] = {&p[0], &p[1], &p[3], &p[7], &M, &D, &rows, &dwdt};
        if (!rt_xf_launch_hot(st, XF_HOT_RMS_DW_V8, (unsigned)col_blocks, gy, 32u, 8u, dw_params,
                              verb, errcode, errbuf, errsz))
            return rt_xf_launch_after_write(st, false, zeroed);
    }
    unsigned threads = (unsigned)((D / 8 + 31) / 32 * 32);
    void *params[10] = {&p[0], &p[1], &p[2], &p[3], &p[4], &p[5], &p[6], &M, &D, &dt};
    bool ok = rt_xf_launch_hot(st, XF_HOT_RMS_DX_V8, (unsigned)M, 1u, threads, 1u, params, verb,
                               errcode, errbuf, errsz);
    return rt_xf_launch_after_write(st, ok, zeroed || p[7]);
}

/* XFORM_RMSNORM_BWD dy x w inv_rms dres dx dx2 dw M D accum_dw */
static bool rt_xf_rmsnorm_bwd(RtState *st, char **toks, int ntoks, char *errcode, char *errbuf, size_t errsz) {
    if (ntoks != 3 + 11) {
        XF_ERR("ERR_PARSE", "XFORM_RMSNORM_BWD expects 11 args");
        return false;
    }
    XF_PARSE_ARGS(8)
    int M = 0, D = 0, accum = 0;
    if (!rt_xf_int(toks[11], 1, XF_MAX_DIM, &M) || !rt_xf_int(toks[12], 1, XF_MAX_DIM, &D) ||
        !rt_xf_int(toks[13], 0, 1, &accum)) {
        XF_ERR("ERR_PARSE", "XFORM_RMSNORM_BWD: bad M/D/accum");
        return false;
    }
    int64_t MD = 0;
    unsigned tpr = 0, rpb = 0;
    if (!rt_xf_mul(M, D, &MD) || !rt_xf_norm_geom(D, 1 << 30, &tpr, &rpb)) {
        XF_ERR("ERR_INVALID_ARG", "XFORM_RMSNORM_BWD: unsupported shape M=%d D=%d (D <= 8192)", M, D);
        return false;
    }
    if (!rt_xf_need(&A[0], true, XF_FLOAT, MD, "dy", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[1], true, XF_FLOAT, MD, "x", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[2], false, XF_FLOAT, D, "w", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[3], true, XF_F32, M, "inv_rms", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[4], false, XF_FLOAT, MD, "dres", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[5], true, XF_FLOAT, MD, "dx", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[6], false, XF_FLOAT, MD, "dx2", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[7], false, XF_F32, D, "dw", errcode, errbuf, errsz))
        return false;
    const char *verb = "XFORM_RMSNORM_BWD";
    if (A[7].present && !A[2].present) {
        XF_ERR("ERR_INVALID_ARG", "XFORM_RMSNORM_BWD: dw requires w");
        return false;
    }
    const int64_t sizes[] = {MD, MD, D, M, MD, MD, MD, D};
    for (int i = 5; i < 8; ++i) {
        for (int j = 0; j < i; ++j) {
            bool exact = i < 7 && (j == 0 || j == 1 || j == 4 || j == 5);
            if (!rt_xf_check_exact_alias(verb, &A[i], sizes[i], &A[j], sizes[j], exact,
                                         errcode, errbuf, errsz)) return false;
        }
    }
    if (!rt_cuda_ensure_xform_mod(st, errcode, errbuf, errsz)) return false;
    bool zeroed = A[7].present && !accum;
    if (zeroed && !rt_xf_memset0(st, &A[7], D, errcode, errbuf, errsz)) return false;
    int dt = rt_xf_bit(&A[0], 0) | rt_xf_bit(&A[1], 1) | rt_xf_bit(&A[2], 2) | rt_xf_bit(&A[4], 3) |
             rt_xf_bit(&A[5], 4) | rt_xf_bit(&A[6], 5);
    CUdeviceptr p[8];
    for (int i = 0; i < 8; ++i) p[i] = rt_xf_p(&A[i]);
    bool al4 = true;
    for (int i = 0; i < 7; ++i) al4 = al4 && (i == 3 || rt_xf_al4(&A[i]));  /* inv_rms is read per row */
    /* v8 path: 8 elements per thread, handles D up to 8192 (D/8 <= 1024 threads). */
    if (al4 && D % 8 == 0 && D / 8 <= 1024 && D / 4 > 1024)
        return rt_xf_rmsnorm_bwd_v8(st, p, M, D, dt, zeroed, errcode, errbuf, errsz);
    /* v4 path: 4 elements per thread, handles D up to 4096. */
    if (al4 && D % 4 == 0 && D / 4 <= 1024)
        return rt_xf_rmsnorm_bwd_v4(st, p, M, D, dt, zeroed, errcode, errbuf, errsz);
    void *params[11] = {&p[0], &p[1], &p[2], &p[3], &p[4], &p[5], &p[6], &p[7], &M, &D, &dt};
    int64_t groups = ((int64_t)M + rpb - 1) / rpb;
    int64_t cap = 2 * (int64_t)st->cu.xform_sm_count;
    unsigned gx = (unsigned)(groups < cap ? groups : cap);
    unsigned smem = A[7].present ? rpb * 8u * tpr * 4u : 0u;
    bool ok = rt_xf_launch(st, XF_FN_RMSNORM_BWD, gx, 1u, tpr, rpb, smem, params, verb,
                           errcode, errbuf, errsz);
    return rt_xf_launch_after_write(st, ok, zeroed);
}

/* XFORM_SOFTMAX_FWD x y R C scale causal Sq kv_len kv_add */
static bool rt_xf_softmax_fwd(RtState *st, char **toks, int ntoks, char *errcode, char *errbuf, size_t errsz) {
    if (ntoks != 3 + 9) {
        XF_ERR("ERR_PARSE", "XFORM_SOFTMAX_FWD expects 9 args");
        return false;
    }
    XfArg x, y, kl;
    if (!rt_xf_arg(st, toks[3], &x, errcode, errbuf, errsz) || !rt_xf_arg(st, toks[4], &y, errcode, errbuf, errsz) ||
        !rt_xf_arg(st, toks[10], &kl, errcode, errbuf, errsz))
        return false;
    int64_t R = 0, RC = 0;
    int C = 0, causal = 0, Sq = 1, kv_add = 0;
    double scale = 1.0;
    if (!rt_parse_i64(toks[5], &R) || R <= 0 || !rt_xf_int(toks[6], 1, XF_MAX_DIM, &C) ||
        !rt_xf_f64(toks[7], &scale) || !isfinite((float)scale) || !rt_xf_int(toks[8], 0, 1, &causal) ||
        !rt_xf_int(toks[9], 1, XF_MAX_DIM, &Sq) || !rt_xf_int(toks[11], -1000000000, 1000000000, &kv_add)) {
        XF_ERR("ERR_PARSE", "XFORM_SOFTMAX_FWD: bad R/C/scale/causal/Sq/kv_add");
        return false;
    }
    if (!rt_xf_mul(R, C, &RC) || R > ((int64_t)INT_MAX * 8)) {
        XF_ERR("ERR_INVALID_ARG", "XFORM_SOFTMAX_FWD: shape overflow");
        return false;
    }
    if (!rt_xf_need(&x, true, XF_FLOAT, RC, "x", errcode, errbuf, errsz) ||
        !rt_xf_need(&y, true, XF_FLOAT, RC, "y", errcode, errbuf, errsz) ||
        !rt_xf_need(&kl, false, XF_I32, 1, "kv_len", errcode, errbuf, errsz) ||
        !rt_xf_check_exact_alias("XFORM_SOFTMAX_FWD", &y, RC, &x, RC, true, errcode, errbuf, errsz))
        return false;
    if (!rt_cuda_ensure_xform_mod(st, errcode, errbuf, errsz)) return false;
    int dt = rt_xf_bit(&x, 0) | rt_xf_bit(&y, 1);
    float fs = (float)scale;
    CUdeviceptr px = x.ptr, py = y.ptr, pk = rt_xf_p(&kl);
    void *params[10] = {&px, &py, &R, &C, &fs, &causal, &Sq, &pk, &kv_add, &dt};
    unsigned gx = (unsigned)((R + 7) / 8);
    return rt_xf_launch(st, XF_FN_SOFTMAX_FWD, gx, 1u, 256u, 1u, 0u, params, "XFORM_SOFTMAX_FWD",
                        errcode, errbuf, errsz);
}

/* XFORM_SOFTMAX_BWD y dy dx R C scale */
static bool rt_xf_softmax_bwd(RtState *st, char **toks, int ntoks, char *errcode, char *errbuf, size_t errsz) {
    if (ntoks != 3 + 6) {
        XF_ERR("ERR_PARSE", "XFORM_SOFTMAX_BWD expects 6 args");
        return false;
    }
    XF_PARSE_ARGS(3)
    int64_t R = 0, RC = 0;
    int C = 0;
    double scale = 1.0;
    if (!rt_parse_i64(toks[6], &R) || R <= 0 || !rt_xf_int(toks[7], 1, XF_MAX_DIM, &C) ||
        !rt_xf_f64(toks[8], &scale) || !isfinite((float)scale)) {
        XF_ERR("ERR_PARSE", "XFORM_SOFTMAX_BWD: bad R/C/scale");
        return false;
    }
    if (!rt_xf_mul(R, C, &RC) || R > ((int64_t)INT_MAX * 8)) {
        XF_ERR("ERR_INVALID_ARG", "XFORM_SOFTMAX_BWD: shape overflow");
        return false;
    }
    if (!rt_xf_need(&A[0], true, XF_FLOAT, RC, "y", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[1], true, XF_FLOAT, RC, "dy", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[2], true, XF_FLOAT, RC, "dx", errcode, errbuf, errsz) ||
        !rt_xf_check_exact_alias("XFORM_SOFTMAX_BWD", &A[2], RC, &A[0], RC, true, errcode, errbuf, errsz) ||
        !rt_xf_check_exact_alias("XFORM_SOFTMAX_BWD", &A[2], RC, &A[1], RC, true, errcode, errbuf, errsz))
        return false;
    if (!rt_cuda_ensure_xform_mod(st, errcode, errbuf, errsz)) return false;
    int dt = rt_xf_bit(&A[0], 0) | rt_xf_bit(&A[1], 1) | rt_xf_bit(&A[2], 2);
    float fs = (float)scale;
    CUdeviceptr p0 = A[0].ptr, p1 = A[1].ptr, p2 = A[2].ptr;
    void *params[7] = {&p0, &p1, &p2, &R, &C, &fs, &dt};
    unsigned gx = (unsigned)((R + 7) / 8);
    return rt_xf_launch(st, XF_FN_SOFTMAX_BWD, gx, 1u, 256u, 1u, 0u, params, "XFORM_SOFTMAX_BWD",
                        errcode, errbuf, errsz);
}

/* XFORM_XENT_FWD_BWD logits targets loss dlogits N V ignore_index grad_scale */
static bool rt_xf_xent(RtState *st, char **toks, int ntoks, char *errcode, char *errbuf, size_t errsz) {
    if (ntoks != 3 + 8) {
        XF_ERR("ERR_PARSE", "XFORM_XENT_FWD_BWD expects 8 args");
        return false;
    }
    XF_PARSE_ARGS(4)
    int N = 0, V = 0;
    int64_t ignore = -100, NV = 0;
    double gs = 1.0;
    if (!rt_xf_int(toks[7], 1, XF_MAX_DIM, &N) || !rt_xf_int(toks[8], 1, XF_MAX_DIM, &V) ||
        !rt_parse_i64(toks[9], &ignore) || !rt_xf_f64(toks[10], &gs) || !isfinite((float)gs) || !rt_xf_mul(N, V, &NV)) {
        XF_ERR("ERR_PARSE", "XFORM_XENT_FWD_BWD: bad N/V/ignore_index/grad_scale");
        return false;
    }
    if (!rt_xf_need(&A[0], true, XF_FLOAT, NV, "logits", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[1], true, XF_IDX, N, "targets", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[2], true, XF_F32, 1, "loss", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[3], false, XF_FLOAT, NV, "dlogits", errcode, errbuf, errsz))
        return false;
    const char *verb = "XFORM_XENT_FWD_BWD";
    if (!rt_xf_check_exact_alias(verb, &A[2], 1, &A[0], NV, false, errcode, errbuf, errsz) ||
        !rt_xf_check_exact_alias(verb, &A[2], 1, &A[3], NV, false, errcode, errbuf, errsz) ||
        !rt_xf_check_exact_alias(verb, &A[3], NV, &A[0], NV, true, errcode, errbuf, errsz) ||
        !rt_cuda_ensure_xform_mod(st, errcode, errbuf, errsz) ||
        !rt_xf_memset0(st, &A[2], 1, errcode, errbuf, errsz)) return false;
    int dt = rt_xf_bit(&A[0], 0) | rt_xf_bit(&A[1], 1) | rt_xf_bit(&A[3], 2);
    float fgs = (float)gs;
    CUdeviceptr p0 = A[0].ptr, p1 = A[1].ptr, p2 = A[2].ptr, p3 = rt_xf_p(&A[3]);
    void *params[9] = {&p0, &p1, &p2, &p3, &N, &V, &ignore, &fgs, &dt};
    int cap = 4 * st->cu.xform_sm_count;
    unsigned gx = (unsigned)(N < cap ? N : cap);
    bool ok = rt_xf_launch(st, XF_FN_XENT, gx, 1u, 256u, 1u, 0u, params, verb, errcode, errbuf, errsz);
    return rt_xf_launch_after_write(st, ok, true);
}

/* Column-strip elementwise grid: 128 threads over columns, rows strided over grid.y. */
static void rt_xf_ew_grid(RtState *st, int M, int N, unsigned *gx, unsigned *gy) {
    unsigned x = (unsigned)(((int64_t)N + 127) / 128);
    int64_t want = (8 * (int64_t)st->cu.xform_sm_count * 4 + x - 1) / x;
    if (want < 1) want = 1;
    if (want > M) want = M;
    if (want > 65535) want = 65535;
    *gx = x;
    *gy = (unsigned)want;
}

/* XFORM_BIAS_ACT x bias res y M N act | XFORM_GELU_FWD x bias y M N approx */
static bool rt_xf_bias_act(RtState *st, bool gelu_alias, char **toks, int ntoks,
                           char *errcode, char *errbuf, size_t errsz) {
    int np = gelu_alias ? 3 : 4;
    if (ntoks != 3 + np + 3) {
        XF_ERR("ERR_PARSE", "%s expects %d args", gelu_alias ? "XFORM_GELU_FWD" : "XFORM_BIAS_ACT", np + 3);
        return false;
    }
    XF_PARSE_ARGS(np)
    XfArg x = A[0], bias = A[1], res = {0}, y;
    if (gelu_alias) y = A[2];
    else { res = A[2]; y = A[3]; }
    int M = 0, N = 0, act = 0;
    int64_t MN = 0;
    if (!rt_xf_int(toks[3 + np], 1, XF_MAX_DIM, &M) || !rt_xf_int(toks[4 + np], 1, XF_MAX_DIM, &N) ||
        !rt_xf_int(toks[5 + np], 0, gelu_alias ? 1 : 4, &act) || !rt_xf_mul(M, N, &MN)) {
        XF_ERR("ERR_PARSE", "bias/act: bad M/N/act");
        return false;
    }
    if (gelu_alias) act = act ? 2 : 1;
    if (!rt_xf_need(&x, true, XF_FLOAT, MN, "x", errcode, errbuf, errsz) ||
        !rt_xf_need(&bias, false, XF_FLOAT, N, "bias", errcode, errbuf, errsz) ||
        !rt_xf_need(&res, false, XF_FLOAT, MN, "res", errcode, errbuf, errsz) ||
        !rt_xf_need(&y, true, XF_FLOAT, MN, "y", errcode, errbuf, errsz))
        return false;
    const char *verb = "XFORM_BIAS_ACT";
    if (!rt_xf_check_exact_alias(verb, &y, MN, &x, MN, true, errcode, errbuf, errsz) ||
        !rt_xf_check_exact_alias(verb, &y, MN, &res, MN, true, errcode, errbuf, errsz) ||
        !rt_xf_check_exact_alias(verb, &y, MN, &bias, N, false, errcode, errbuf, errsz) ||
        !rt_cuda_ensure_xform_mod(st, errcode, errbuf, errsz)) return false;
    int dt = rt_xf_bit(&x, 0) | rt_xf_bit(&bias, 1) | rt_xf_bit(&res, 2) | rt_xf_bit(&y, 3);
    CUdeviceptr p0 = x.ptr, p1 = rt_xf_p(&bias), p2 = rt_xf_p(&res), p3 = y.ptr;
    void *params[8] = {&p0, &p1, &p2, &p3, &M, &N, &act, &dt};
    unsigned gx, gy;
    rt_xf_ew_grid(st, M, N, &gx, &gy);
    return rt_xf_launch(st, XF_FN_BIAS_ACT, gx, gy, 128u, 1u, 0u, params, "XFORM_BIAS_ACT",
                        errcode, errbuf, errsz);
}

/* XFORM_ACT_BWD x bias dy dx dbias M N act accum | XFORM_GELU_BWD ... approx accum */
static bool rt_xf_act_bwd(RtState *st, bool gelu_alias, char **toks, int ntoks,
                          char *errcode, char *errbuf, size_t errsz) {
    if (ntoks != 3 + 9) {
        XF_ERR("ERR_PARSE", "%s expects 9 args", gelu_alias ? "XFORM_GELU_BWD" : "XFORM_ACT_BWD");
        return false;
    }
    XF_PARSE_ARGS(5)
    int M = 0, N = 0, act = 0, accum = 0;
    int64_t MN = 0;
    if (!rt_xf_int(toks[8], 1, XF_MAX_DIM, &M) || !rt_xf_int(toks[9], 1, XF_MAX_DIM, &N) ||
        !rt_xf_int(toks[10], 0, gelu_alias ? 1 : 4, &act) || !rt_xf_int(toks[11], 0, 1, &accum) ||
        !rt_xf_mul(M, N, &MN)) {
        XF_ERR("ERR_PARSE", "act bwd: bad M/N/act/accum");
        return false;
    }
    if (gelu_alias) act = act ? 2 : 1;
    if (!rt_xf_need(&A[0], true, XF_FLOAT, MN, "x", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[1], false, XF_FLOAT, N, "bias", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[2], true, XF_FLOAT, MN, "dy", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[3], false, XF_FLOAT, MN, "dx", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[4], false, XF_F32, N, "dbias", errcode, errbuf, errsz))
        return false;
    const char *verb = "XFORM_ACT_BWD";
    const int64_t sizes[] = {MN, N, MN, MN, N};
    for (int i = 3; i < 5; ++i) {
        for (int j = 0; j < i; ++j) {
            if (!rt_xf_check_exact_alias(verb, &A[i], sizes[i], &A[j], sizes[j], i == 3 && j != 1,
                                         errcode, errbuf, errsz)) return false;
        }
    }
    if (!rt_cuda_ensure_xform_mod(st, errcode, errbuf, errsz)) return false;
    bool zeroed = A[4].present && !accum;
    if (zeroed && !rt_xf_memset0(st, &A[4], N, errcode, errbuf, errsz)) return false;
    int dt = rt_xf_bit(&A[0], 0) | rt_xf_bit(&A[1], 1) | rt_xf_bit(&A[2], 2) | rt_xf_bit(&A[3], 3);
    CUdeviceptr p0 = A[0].ptr, p1 = rt_xf_p(&A[1]), p2 = A[2].ptr, p3 = rt_xf_p(&A[3]), p4 = rt_xf_p(&A[4]);
    void *params[9] = {&p0, &p1, &p2, &p3, &p4, &M, &N, &act, &dt};
    unsigned gx, gy;
    rt_xf_ew_grid(st, M, N, &gx, &gy);
    bool ok = rt_xf_launch(st, XF_FN_ACT_BWD, gx, gy, 128u, 1u, 0u, params, verb, errcode, errbuf, errsz);
    return rt_xf_launch_after_write(st, ok, zeroed);
}

/* Elements spanned by a [M, F] view with row stride ld. */
static bool rt_xf_strided_extent(int M, int F, int ld, int64_t *out) {
    int64_t a = 0;
    if (ld < F || !rt_xf_mul((int64_t)M - 1, ld, &a) || __builtin_add_overflow(a, (int64_t)F, out)) return false;
    return true;
}

/* XFORM_SWIGLU_FWD gate up y M F ld_in */
static bool rt_xf_swiglu_fwd(RtState *st, char **toks, int ntoks, char *errcode, char *errbuf, size_t errsz) {
    if (ntoks != 3 + 6) {
        XF_ERR("ERR_PARSE", "XFORM_SWIGLU_FWD expects 6 args");
        return false;
    }
    XF_PARSE_ARGS(3)
    int M = 0, F = 0, ld = 0;
    int64_t ext = 0, MF = 0;
    if (!rt_xf_int(toks[6], 1, XF_MAX_DIM, &M) || !rt_xf_int(toks[7], 1, XF_MAX_DIM, &F) ||
        !rt_xf_int(toks[8], 1, XF_MAX_DIM, &ld) || !rt_xf_strided_extent(M, F, ld, &ext) || !rt_xf_mul(M, F, &MF)) {
        XF_ERR("ERR_PARSE", "XFORM_SWIGLU_FWD: bad M/F/ld");
        return false;
    }
    if (!rt_xf_need(&A[0], true, XF_FLOAT, ext, "gate", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[1], true, XF_FLOAT, ext, "up", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[2], true, XF_FLOAT, MF, "y", errcode, errbuf, errsz))
        return false;
    /* y may only alias gate or up exactly with ld_in == F (each thread reads then writes one element). */
    for (int i = 0; i < 2; ++i) {
        if (rt_xf_overlaps(&A[2], MF, &A[i], ext) && !(A[2].ptr == A[i].ptr && ld == F && A[2].dt == A[i].dt)) {
            XF_ERR("ERR_INVALID_ARG", "XFORM_SWIGLU_FWD: y overlaps %s with a different layout", i ? "up" : "gate");
            return false;
        }
    }
    unsigned tiles = ((unsigned)F + 1023u) / 1024u;
    uint64_t grid = (uint64_t)M * tiles;
    if (A[0].dt == DT_BF16 && A[1].dt == DT_BF16 && A[2].dt == DT_BF16 &&
        (F | ld) % 8 == 0 && ((A[0].ptr | A[1].ptr | A[2].ptr) & 15u) == 0 && grid <= INT_MAX) {
        return rt_xf_fast(st, A[0].ptr, A[1].ptr, A[2].ptr, 0, 0, (unsigned)F / 8u, (unsigned)ld / 8u, tiles,
                           0.0f, 0.0f, XF_FAST_SWIGLU, (unsigned)grid, 1u, 128u,
                           "CUDA_BF16_GATE_UP_SWIGLU", errcode, errbuf, errsz);
    }
    if (!rt_cuda_ensure_xform_mod(st, errcode, errbuf, errsz)) return false;
    int dt = rt_xf_bit(&A[0], 0) | rt_xf_bit(&A[1], 1) | rt_xf_bit(&A[2], 2);
    CUdeviceptr p0 = A[0].ptr, p1 = A[1].ptr, p2 = A[2].ptr;
    void *params[7] = {&p0, &p1, &p2, &M, &F, &ld, &dt};
    /* Four columns per thread; an exact y alias of gate or up (ld_in == F) stays read-before-write. */
    uint64_t quads = (uint64_t)MF / 4u;
    if (F % 4 == 0 && ld % 4 == 0 && quads < (1ull << 31) && rt_xf_al4(&A[0]) && rt_xf_al4(&A[1]) &&
        rt_xf_al4(&A[2]))
        return rt_xf_launch_hot(st, XF_HOT_SWIGLU_FWD, (unsigned)((quads + 255u) / 256u), 1u, 256u, 1u,
                                params, "XFORM_SWIGLU_FWD", errcode, errbuf, errsz);
    unsigned gx, gy;
    rt_xf_ew_grid(st, M, F, &gx, &gy);
    return rt_xf_launch(st, XF_FN_SWIGLU_FWD, gx, gy, 128u, 1u, 0u, params, "XFORM_SWIGLU_FWD",
                        errcode, errbuf, errsz);
}

/* XFORM_SWIGLU_BWD gate up dy dgate dup M F ld_in ld_out */
static bool rt_xf_swiglu_bwd(RtState *st, char **toks, int ntoks, char *errcode, char *errbuf, size_t errsz) {
    if (ntoks != 3 + 9) {
        XF_ERR("ERR_PARSE", "XFORM_SWIGLU_BWD expects 9 args");
        return false;
    }
    XF_PARSE_ARGS(5)
    int M = 0, F = 0, ldi = 0, ldo = 0;
    int64_t exi = 0, exo = 0, MF = 0;
    if (!rt_xf_int(toks[8], 1, XF_MAX_DIM, &M) || !rt_xf_int(toks[9], 1, XF_MAX_DIM, &F) ||
        !rt_xf_int(toks[10], 1, XF_MAX_DIM, &ldi) || !rt_xf_int(toks[11], 1, XF_MAX_DIM, &ldo) ||
        !rt_xf_strided_extent(M, F, ldi, &exi) || !rt_xf_strided_extent(M, F, ldo, &exo) || !rt_xf_mul(M, F, &MF)) {
        XF_ERR("ERR_PARSE", "XFORM_SWIGLU_BWD: bad M/F/ld");
        return false;
    }
    if (!rt_xf_need(&A[0], true, XF_FLOAT, exi, "gate", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[1], true, XF_FLOAT, exi, "up", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[2], true, XF_FLOAT, MF, "dy", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[3], true, XF_FLOAT, exo, "dgate", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[4], true, XF_FLOAT, exo, "dup", errcode, errbuf, errsz))
        return false;
    const int widths[] = {ldi, ldi, F, ldo, ldo};
    const int64_t sizes[] = {exi, exi, MF, exo, exo};
    for (int i = 3; i < 5; ++i) {
        for (int j = 0; j < i; ++j) {
            bool same_stride = ldo == widths[j];
            bool hit = same_stride ? rt_xf_strided_overlap(&A[i], &A[j], ldo, F, M)
                                   : rt_xf_overlaps(&A[i], sizes[i], &A[j], sizes[j]);
            if (hit && !(j < 3 && same_stride && A[i].ptr == A[j].ptr)) {
                XF_ERR("ERR_INVALID_ARG", "XFORM_SWIGLU_BWD: incompatible output overlap");
                return false;
            }
        }
    }
    if (!rt_cuda_ensure_xform_mod(st, errcode, errbuf, errsz)) return false;
    int dt = rt_xf_bit(&A[0], 0) | rt_xf_bit(&A[1], 1) | rt_xf_bit(&A[2], 2) | rt_xf_bit(&A[3], 3) |
             rt_xf_bit(&A[4], 4);
    CUdeviceptr p0 = A[0].ptr, p1 = A[1].ptr, p2 = A[2].ptr, p3 = A[3].ptr, p4 = A[4].ptr;
    void *params[10] = {&p0, &p1, &p2, &p3, &p4, &M, &F, &ldi, &ldo, &dt};
    /* Four columns per thread: each thread reads all of its inputs before writing, so the exact
     * same-stride aliases accepted above stay safe. */
    uint64_t quads = (uint64_t)MF / 4u;
    bool vec = F % 4 == 0 && ldi % 4 == 0 && ldo % 4 == 0 && quads < (1ull << 31);
    for (int i = 0; i < 5; ++i) vec = vec && rt_xf_al4(&A[i]);
    if (vec)
        return rt_xf_launch_hot(st, XF_HOT_SWIGLU_BWD, (unsigned)((quads + 255u) / 256u), 1u, 256u, 1u,
                                params, "XFORM_SWIGLU_BWD", errcode, errbuf, errsz);
    unsigned gx, gy;
    rt_xf_ew_grid(st, M, F, &gx, &gy);
    return rt_xf_launch(st, XF_FN_SWIGLU_BWD, gx, gy, 128u, 1u, 0u, params, "XFORM_SWIGLU_BWD",
                        errcode, errbuf, errsz);
}

/* Elements spanned by a head-layout view (layout 0 = BSHD with token stride ld, 1 = BHSD packed). */
static bool rt_xf_head_extent(int layout, int B, int S, int H, int Dh, int ld, int64_t *out) {
    int64_t hd = 0, tokens = 0, a = 0;
    if (!rt_xf_mul(H, Dh, &hd) || !rt_xf_mul(B, S, &tokens)) return false;
    if (layout == 0) {
        if (ld < hd || !rt_xf_mul(tokens - 1, ld, &a) || __builtin_add_overflow(a, hd, out)) return false;
        return true;
    }
    return rt_xf_mul(tokens, hd, out);
}

/* XFORM_ROPE_FWD|BWD in0 in1 in2 out0 out1 out2 cos sin B S H Dh n_rot in_layout in_ld out_layout out_ld
 *                    pos_ptr pos_off */
static bool rt_xf_rope(RtState *st, bool bwd, char **toks, int ntoks, char *errcode, char *errbuf, size_t errsz) {
    if (ntoks != 3 + 19) {
        XF_ERR("ERR_PARSE", "XFORM_ROPE_FWD/BWD expects 19 args");
        return false;
    }
    XF_PARSE_ARGS(8)
    XfArg pos;
    if (!rt_xf_arg(st, toks[20], &pos, errcode, errbuf, errsz)) return false;
    int B = 0, S = 0, H = 0, Dh = 0, n_rot = 0, il = 0, ild = 0, ol = 0, old = 0, pos_off = 0;
    if (!rt_xf_int(toks[11], 1, XF_MAX_DIM, &B) || !rt_xf_int(toks[12], 1, XF_MAX_DIM, &S) ||
        !rt_xf_int(toks[13], 1, XF_MAX_DIM, &H) || !rt_xf_int(toks[14], 2, 65536, &Dh) || (Dh & 1) ||
        !rt_xf_int(toks[15], 0, 3, &n_rot) || !rt_xf_int(toks[16], 0, 1, &il) ||
        !rt_xf_int(toks[17], 0, XF_MAX_DIM, &ild) || !rt_xf_int(toks[18], 0, 1, &ol) ||
        !rt_xf_int(toks[19], 0, XF_MAX_DIM, &old) || !rt_xf_int(toks[21], -1000000000, 1000000000, &pos_off)) {
        XF_ERR("ERR_PARSE", "XFORM_ROPE: bad B/S/H/Dh/n_rot/layout/ld/pos_off (Dh even)");
        return false;
    }
    int64_t ein = 0, eout = 0, total = 0;
    int half = Dh / 2;
    if (!rt_xf_head_extent(il, B, S, H, Dh, ild, &ein) || !rt_xf_head_extent(ol, B, S, H, Dh, old, &eout) ||
        !rt_xf_mul((int64_t)B * S, (int64_t)H * half, &total) || total > (int64_t)INT_MAX * 256) {
        XF_ERR("ERR_INVALID_ARG", "XFORM_ROPE: bad layout extents (BSHD needs ld >= H*Dh)");
        return false;
    }
    int ngroups = 0;
    for (int g = 0; g < 3; ++g) {
        if (A[g].present != A[3 + g].present) {
            XF_ERR("ERR_INVALID_ARG", "XFORM_ROPE: group %d needs both in and out", g);
            return false;
        }
        if (!rt_xf_need(&A[g], false, XF_FLOAT, ein, "rope in", errcode, errbuf, errsz) ||
            !rt_xf_need(&A[3 + g], false, XF_FLOAT, eout, "rope out", errcode, errbuf, errsz))
            return false;
        if (A[g].present) {
            ngroups = g + 1;
            if (A[g].dt != A[0].dt || A[3 + g].dt != A[3].dt) {
                XF_ERR("ERR_DTYPE", "XFORM_ROPE: all groups must share in/out dtypes");
                return false;
            }
        }
    }
    if (ngroups == 0 || !A[0].present) {
        XF_ERR("ERR_INVALID_ARG", "XFORM_ROPE: group 0 required");
        return false;
    }
    int P = 0;
    bool need_tab = n_rot > 0;
    if (need_tab) {
        if (!rt_xf_need(&A[6], true, XF_F32, half, "cos", errcode, errbuf, errsz) ||
            !rt_xf_need(&A[7], true, XF_F32, half, "sin", errcode, errbuf, errsz))
            return false;
        int64_t pc = A[6].avail / half, ps = A[7].avail / half;
        int64_t pp = pc < ps ? pc : ps;
        P = (int)(pp > INT_MAX ? INT_MAX : pp);
        if (!pos.present && ((int64_t)pos_off < 0 || (int64_t)pos_off + S > P)) {
            XF_ERR("ERR_INVALID_ARG", "XFORM_ROPE: positions [%d, %d) exceed cos/sin table rows %d",
                   pos_off, pos_off + S, P);
            return false;
        }
    }
    if (!rt_xf_need(&pos, false, XF_I32, 1, "pos_ptr", errcode, errbuf, errsz)) return false;
    /* Outputs must be disjoint from every other tensor; out_g may equal in_g exactly (in-place rotation)
     * only when both views share one layout/stride, since each thread then reads and writes its own pair. */
    for (int g = 0; g < 3; ++g) {
        if (!A[3 + g].present) continue;
        for (int h = 0; h < 8; ++h) {
            if (h == 3 + g) continue;
            int64_t eh = h < 3 ? ein : (h < 6 ? eout : A[h].avail);
            bool strided = ol == 0 && ((h >= 3 && h < 6) || (h < 3 && il == 0 && ild == old));
            bool hit = strided ? rt_xf_strided_overlap(&A[3 + g], &A[h], old, (int64_t)H * Dh, (int64_t)B * S)
                               : rt_xf_overlaps(&A[3 + g], eout, &A[h], eh);
            if (!hit) continue;
            bool inplace = (h == g) && A[3 + g].ptr == A[g].ptr && il == ol && (il == 1 || ild == old) &&
                           rt_dtype_size(A[3 + g].dt) == rt_dtype_size(A[g].dt);
            if (!inplace) {
                XF_ERR("ERR_INVALID_ARG", "XFORM_ROPE: out%d overlaps tensor %d (only exact same-layout in-place is safe)",
                       g, h);
                return false;
            }
        }
        if (rt_xf_overlaps(&A[3 + g], eout, &pos, 1)) {
            XF_ERR("ERR_INVALID_ARG", "XFORM_ROPE: out%d overlaps pos_ptr", g);
            return false;
        }
    }
    if (!rt_cuda_ensure_xform_mod(st, errcode, errbuf, errsz)) return false;
    int dt = rt_xf_bit(&A[0], 0) | rt_xf_bit(&A[3], 1);
    float sign = bwd ? -1.0f : 1.0f;
    CUdeviceptr p[8];
    for (int i = 0; i < 8; ++i) p[i] = rt_xf_p(&A[i]);
    CUdeviceptr pp = rt_xf_p(&pos);
    /* bf16 -> bf16 with 8-pair vectors that stay 16-byte aligned: the vectorized per-token kernel (same bits). */
    bool v8 = dt == 3 && (half & 7) == 0 && (int64_t)B * S <= INT_MAX && (int64_t)H * (half >> 3) <= INT_MAX &&
              (il == 1 || (ild & 7) == 0) && (ol == 1 || (old & 7) == 0) && (!need_tab || ((p[6] | p[7]) & 15u) == 0u);
    for (int g = 0; g < 3 && v8; ++g)
        if (A[g].present && ((p[g] | p[3 + g]) & 15u)) v8 = false;
    if (v8) {
        void *pv[20] = {&p[0], &p[1], &p[2], &p[3], &p[4], &p[5], &p[6], &p[7], &S, &H, &Dh,
                        &n_rot, &il, &ild, &ol, &old, &pp, &pos_off, &P, &sign};
        return rt_xf_launch(st, XF_FN_ROPE_BF16_V8, (unsigned)((int64_t)B * S), (unsigned)ngroups, 128u, 1u, 0u, pv,
                            "XFORM_ROPE", errcode, errbuf, errsz);
    }
    void *params[24] = {&p[0], &p[1], &p[2], &p[3], &p[4], &p[5], &p[6], &p[7], &B, &S, &H, &Dh,
                        &n_rot, &il, &ild, &ol, &old, &pp, &pos_off, &P, &sign, &dt};
    /* Four rotation pairs per thread with the same per-element PTX operations as the scalar kernel. */
    bool vec = Dh % 8 == 0 && total / 4 < (1ll << 31) && (il == 1 || ild % 4 == 0) && (ol == 1 || old % 4 == 0);
    for (int i = 0; i < 8; ++i) vec = vec && rt_xf_al4(&A[i]);
    if (vec)
        return rt_xf_launch_hot(st, XF_HOT_ROPE, (unsigned)((total / 4 + 255) / 256), (unsigned)ngroups,
                                256u, 1u, params, "XFORM_ROPE", errcode, errbuf, errsz);
    unsigned gx = (unsigned)((total + 255) / 256);
    return rt_xf_launch(st, XF_FN_ROPE, gx, (unsigned)ngroups, 256u, 1u, 0u, params, "XFORM_ROPE",
                        errcode, errbuf, errsz);
}

/* XFORM_KV_APPEND qkv bias q_out kcache vcache cos sin pos_ptr B S H Hkv Dh max_seq ld rope */
static bool rt_xf_kv_append(RtState *st, char **toks, int ntoks, char *errcode, char *errbuf, size_t errsz) {
    if (ntoks != 3 + 16) {
        XF_ERR("ERR_PARSE", "XFORM_KV_APPEND expects 16 args");
        return false;
    }
    XF_PARSE_ARGS(8)
    int B = 0, S = 0, H = 0, Hkv = 0, Dh = 0, max_seq = 0, ld = 0, rope = 0;
    if (!rt_xf_int(toks[11], 1, XF_MAX_DIM, &B) || !rt_xf_int(toks[12], 1, XF_MAX_DIM, &S) ||
        !rt_xf_int(toks[13], 1, 65536, &H) || !rt_xf_int(toks[14], 1, 65536, &Hkv) ||
        !rt_xf_int(toks[15], 2, 65536, &Dh) || (Dh & 1) || !rt_xf_int(toks[16], 1, XF_MAX_DIM, &max_seq) ||
        !rt_xf_int(toks[17], 1, XF_MAX_DIM, &ld) || !rt_xf_int(toks[18], 0, 1, &rope) || (H % Hkv) != 0) {
        XF_ERR("ERR_PARSE", "XFORM_KV_APPEND: bad B/S/H/Hkv/Dh/max_seq/ld/rope (H %% Hkv == 0, Dh even)");
        return false;
    }
    int64_t cols = (int64_t)(H + 2 * Hkv) * Dh, ext = 0, qn = 0, cn = 0, total = 0;
    if ((int64_t)B * S > INT_MAX || cols > ld || !rt_xf_strided_extent(B * S, (int)cols, ld, &ext) ||
        !rt_xf_mul((int64_t)B * S, (int64_t)H * Dh, &qn) ||
        !rt_xf_mul((int64_t)B * Hkv, (int64_t)max_seq * Dh, &cn) ||
        !rt_xf_mul((int64_t)B * S, (int64_t)(H + 2 * Hkv) * (Dh / 2), &total)) {
        XF_ERR("ERR_INVALID_ARG", "XFORM_KV_APPEND: bad extents (ld >= (H+2*Hkv)*Dh)");
        return false;
    }
    if (!rt_xf_need(&A[0], true, XF_FLOAT, ext, "qkv", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[1], false, XF_FLOAT, cols, "qkv_bias", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[2], true, XF_FLOAT, qn, "q_out", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[3], true, XF_FLOAT, cn, "kcache", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[4], true, XF_FLOAT, cn, "vcache", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[7], false, XF_I32, 1, "pos_ptr", errcode, errbuf, errsz))
        return false;
    int P = 0;
    if (rope) {
        int half = Dh / 2;
        if (!rt_xf_need(&A[5], true, XF_F32, half, "cos", errcode, errbuf, errsz) ||
            !rt_xf_need(&A[6], true, XF_F32, half, "sin", errcode, errbuf, errsz))
            return false;
        int64_t pc = A[5].avail / half, ps = A[6].avail / half;
        int64_t pp = pc < ps ? pc : ps;
        P = (int)(pp > INT_MAX ? INT_MAX : pp);
    }
    {
        const XfArg *outs[3] = {&A[2], &A[3], &A[4]}, *ins[5] = {&A[0], &A[1], &A[5], &A[6], &A[7]};
        int64_t no[3] = {qn, cn, cn}, ni[5] = {ext, cols, A[5].avail, A[6].avail, 1};
        if (!rt_xf_check_disjoint("XFORM_KV_APPEND", outs, no, 3, ins, ni, 5, errcode, errbuf, errsz)) return false;
    }
    if (!rt_cuda_ensure_xform_mod(st, errcode, errbuf, errsz)) return false;
    int dt = rt_xf_bit(&A[0], 0) | rt_xf_bit(&A[1], 1) | rt_xf_bit(&A[2], 2) | rt_xf_bit(&A[3], 3) |
             rt_xf_bit(&A[4], 4);
    CUdeviceptr p[8];
    for (int i = 0; i < 8; ++i) p[i] = rt_xf_p(&A[i]);
    void *params[18] = {&p[0], &p[1], &p[2], &p[3], &p[4], &p[5], &p[6], &p[7], &B, &S, &H, &Hkv, &Dh,
                        &max_seq, &ld, &rope, &P, &dt};
    unsigned gx = (unsigned)((total + 255) / 256);
    return rt_xf_launch(st, XF_FN_KV_APPEND, gx, 1u, 256u, 1u, 0u, params, "XFORM_KV_APPEND",
                        errcode, errbuf, errsz);
}

/* XFORM_DECODE_ATTN q kcache vcache out pos_ptr B S H Hkv Dh max_seq scale */
static bool rt_xf_decode_attn(RtState *st, char **toks, int ntoks, char *errcode, char *errbuf, size_t errsz) {
    if (ntoks != 3 + 12) {
        XF_ERR("ERR_PARSE", "XFORM_DECODE_ATTN expects 12 args");
        return false;
    }
    XF_PARSE_ARGS(5)
    int B = 0, S = 0, H = 0, Hkv = 0, Dh = 0, max_seq = 0;
    double scale = 1.0;
    if (!rt_xf_int(toks[8], 1, XF_MAX_DIM, &B) || !rt_xf_int(toks[9], 1, XF_MAX_DIM, &S) ||
        !rt_xf_int(toks[10], 1, 65536, &H) || !rt_xf_int(toks[11], 1, 65536, &Hkv) ||
        !rt_xf_int(toks[12], 1, 256, &Dh) || !rt_xf_int(toks[13], 1, 8192, &max_seq) ||
        !rt_xf_f64(toks[14], &scale) || !isfinite((float)scale) || (H % Hkv) != 0) {
        XF_ERR("ERR_PARSE", "XFORM_DECODE_ATTN: bad B/S/H/Hkv/Dh/max_seq/scale (Dh <= 256, max_seq <= 8192)");
        return false;
    }
    int64_t blocks = 0, qn = 0, cn = 0;
    if (!rt_xf_mul((int64_t)B * S, H, &blocks) || blocks > INT_MAX ||
        !rt_xf_mul((int64_t)B * S, (int64_t)H * Dh, &qn) ||
        !rt_xf_mul((int64_t)B * Hkv, (int64_t)max_seq * Dh, &cn)) {
        XF_ERR("ERR_INVALID_ARG", "XFORM_DECODE_ATTN: shape overflow");
        return false;
    }
    if (!rt_xf_need(&A[0], true, XF_FLOAT, qn, "q", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[1], true, XF_FLOAT, cn, "kcache", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[2], true, XF_FLOAT, cn, "vcache", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[3], true, XF_FLOAT, qn, "out", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[4], false, XF_I32, 1, "pos_ptr", errcode, errbuf, errsz))
        return false;
    const char *verb = "XFORM_DECODE_ATTN";
    if (!rt_xf_check_exact_alias(verb, &A[3], qn, &A[0], qn, true, errcode, errbuf, errsz) ||
        !rt_xf_check_exact_alias(verb, &A[3], qn, &A[1], cn, false, errcode, errbuf, errsz) ||
        !rt_xf_check_exact_alias(verb, &A[3], qn, &A[2], cn, false, errcode, errbuf, errsz) ||
        !rt_cuda_ensure_xform_mod(st, errcode, errbuf, errsz)) return false;
    int tpk = 32;
    if (Dh < 32) {
        tpk = 1;
        while (tpk < Dh) tpk <<= 1;
    }
    unsigned bx = 128u;
    unsigned smem = (unsigned)(max_seq + 32 + (Dh > (int)bx ? Dh : (int)bx)) * 4u;
    int dt = rt_xf_bit(&A[0], 0) | rt_xf_bit(&A[1], 1) | rt_xf_bit(&A[2], 2) | rt_xf_bit(&A[3], 3);
    float fs = (float)scale;
    CUdeviceptr p0 = A[0].ptr, p1 = A[1].ptr, p2 = A[2].ptr, p3 = A[3].ptr, p4 = rt_xf_p(&A[4]);
    void *params[14] = {&p0, &p1, &p2, &p3, &p4, &B, &S, &H, &Hkv, &Dh, &max_seq, &fs, &tpk, &dt};
    return rt_xf_launch(st, XF_FN_DECODE_ATTN, (unsigned)blocks, 1u, bx, 1u, smem, params,
                        "XFORM_DECODE_ATTN", errcode, errbuf, errsz);
}

/* XFORM_EMBED_FWD table ids pos_table out N D S ids_ld pos_ptr [V P]
 * V / P = table / pos_table rows (0 or omitted: rows remaining in the slot after the offset). */
static bool rt_xf_embed_fwd(RtState *st, char **toks, int ntoks, char *errcode, char *errbuf, size_t errsz) {
    if (ntoks != 3 + 9 && ntoks != 3 + 11) {
        XF_ERR("ERR_PARSE", "XFORM_EMBED_FWD expects 9 or 11 args");
        return false;
    }
    int Vx = 0, Px = 0;
    if (ntoks == 3 + 11 && (!rt_xf_int(toks[12], 0, XF_MAX_DIM, &Vx) || !rt_xf_int(toks[13], 0, XF_MAX_DIM, &Px))) {
        XF_ERR("ERR_PARSE", "XFORM_EMBED_FWD: bad V/P");
        return false;
    }
    XF_PARSE_ARGS(4)
    XfArg pos;
    if (!rt_xf_arg(st, toks[11], &pos, errcode, errbuf, errsz)) return false;
    int N = 0, D = 0, S = 0, ids_ld = 0;
    int64_t ND = 0;
    if (!rt_xf_int(toks[7], 1, XF_MAX_DIM, &N) || !rt_xf_int(toks[8], 1, XF_MAX_DIM, &D) ||
        !rt_xf_int(toks[9], 1, XF_MAX_DIM, &S) || !rt_xf_int(toks[10], 1, XF_MAX_DIM, &ids_ld) || (N % S) != 0 ||
        !rt_xf_mul(N, D, &ND)) {
        XF_ERR("ERR_PARSE", "XFORM_EMBED_FWD: bad N/D/S/ids_ld (N %% S == 0)");
        return false;
    }
    if (!rt_xf_need(&A[0], true, XF_FLOAT, D, "table", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[1], true, XF_IDX, 1, "ids", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[2], false, XF_FLOAT, D, "pos_table", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[3], true, XF_FLOAT, ND, "out", errcode, errbuf, errsz) ||
        !rt_xf_need(&pos, false, XF_I32, 1, "pos_ptr", errcode, errbuf, errsz))
        return false;
    int64_t vv = A[0].avail / D, pp = A[2].present ? A[2].avail / D : 0;
    if ((Vx > 0 && Vx > vv) || (Px > 0 && Px > pp)) {
        XF_ERR("ERR_INVALID_ARG", "XFORM_EMBED_FWD: V/P exceed the table slots");
        return false;
    }
    if (Vx > 0) vv = Vx;
    if (Px > 0) pp = Px;
    int V = (int)(vv > XF_MAX_DIM ? XF_MAX_DIM : vv), P = (int)(pp > XF_MAX_DIM ? XF_MAX_DIM : pp);
    int64_t T = A[1].avail;
    {
        const XfArg *outs[1] = {&A[3]}, *ins[3] = {&A[0], &A[1], &A[2]};
        int64_t no[1] = {ND}, ni[3] = {(int64_t)V * D, T, (int64_t)P * D};
        if (!rt_xf_check_disjoint("XFORM_EMBED_FWD", outs, no, 1, ins, ni, 3, errcode, errbuf, errsz)) return false;
    }
    if (!rt_cuda_ensure_xform_mod(st, errcode, errbuf, errsz)) return false;
    int dt = rt_xf_bit(&A[0], 0) | rt_xf_bit(&A[1], 1) | rt_xf_bit(&A[2], 2) | rt_xf_bit(&A[3], 3);
    CUdeviceptr p0 = A[0].ptr, p1 = A[1].ptr, p2 = rt_xf_p(&A[2]), p3 = A[3].ptr, p4 = rt_xf_p(&pos);
    void *params[13] = {&p0, &p1, &p2, &p3, &N, &D, &S, &ids_ld, &V, &P, &T, &p4, &dt};
    unsigned gx = (unsigned)(((int64_t)D + 127) / 128);
    unsigned gy = (unsigned)(N < 65535 ? N : 65535);
    return rt_xf_launch(st, XF_FN_EMBED_FWD, gx, gy, 128u, 1u, 0u, params, "XFORM_EMBED_FWD",
                        errcode, errbuf, errsz);
}

/* XFORM_EMBED_BWD dout ids dtable N D S ids_ld accum [V]
 * V = dtable rows (0 or omitted: rows remaining in the slot; accum 0 zeroes exactly V*D elements). */
static bool rt_xf_embed_bwd(RtState *st, char **toks, int ntoks, char *errcode, char *errbuf, size_t errsz) {
    if (ntoks != 3 + 8 && ntoks != 3 + 9) {
        XF_ERR("ERR_PARSE", "XFORM_EMBED_BWD expects 8 or 9 args");
        return false;
    }
    int Vx = 0;
    if (ntoks == 3 + 9 && !rt_xf_int(toks[11], 0, XF_MAX_DIM, &Vx)) {
        XF_ERR("ERR_PARSE", "XFORM_EMBED_BWD: bad V");
        return false;
    }
    XF_PARSE_ARGS(3)
    int N = 0, D = 0, S = 0, ids_ld = 0, accum = 0;
    int64_t ND = 0, ids_ext = 0;
    if (!rt_xf_int(toks[6], 1, XF_MAX_DIM, &N) || !rt_xf_int(toks[7], 1, XF_MAX_DIM, &D) ||
        !rt_xf_int(toks[8], 1, XF_MAX_DIM, &S) || !rt_xf_int(toks[9], 1, XF_MAX_DIM, &ids_ld) ||
        !rt_xf_int(toks[10], 0, 1, &accum) || (N % S) != 0 || !rt_xf_mul(N, D, &ND) ||
        !rt_xf_strided_extent(N / S, S, ids_ld, &ids_ext)) {
        XF_ERR("ERR_PARSE", "XFORM_EMBED_BWD: bad N/D/S/ids_ld/accum");
        return false;
    }
    if (!rt_xf_need(&A[0], true, XF_FLOAT, ND, "dout", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[1], true, XF_IDX, ids_ext, "ids", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[2], true, XF_F32, D, "dtable", errcode, errbuf, errsz))
        return false;
    int64_t vv = A[2].avail / D;
    if (Vx > 0 && Vx > vv) {
        XF_ERR("ERR_INVALID_ARG", "XFORM_EMBED_BWD: V exceeds the dtable slot");
        return false;
    }
    if (Vx > 0) vv = Vx;
    int V = (int)(vv > XF_MAX_DIM ? XF_MAX_DIM : vv);
    {
        const XfArg *outs[1] = {&A[2]}, *ins[2] = {&A[0], &A[1]};
        int64_t no[1] = {(int64_t)V * D}, ni[2] = {ND, ids_ext};
        if (!rt_xf_check_disjoint("XFORM_EMBED_BWD", outs, no, 1, ins, ni, 2, errcode, errbuf, errsz)) return false;
    }
    if (!rt_cuda_ensure_xform_mod(st, errcode, errbuf, errsz)) return false;
    if (!accum && !rt_xf_memset0(st, &A[2], (int64_t)V * D, errcode, errbuf, errsz)) return false;
    int dt = rt_xf_bit(&A[0], 0) | rt_xf_bit(&A[1], 1);
    CUdeviceptr p0 = A[0].ptr, p1 = A[1].ptr, p2 = A[2].ptr;
    void *params[9] = {&p0, &p1, &p2, &N, &D, &S, &ids_ld, &V, &dt};
    unsigned gx = (unsigned)(((int64_t)D + 127) / 128);
    unsigned gy = (unsigned)(N < 65535 ? N : 65535);
    bool ok = rt_xf_launch(st, XF_FN_EMBED_BWD, gx, gy, 128u, 1u, 0u, params, "XFORM_EMBED_BWD",
                           errcode, errbuf, errsz);
    return rt_xf_launch_after_write(st, ok, !accum);
}

/* XFORM_POS_ADVANCE pos inc | XFORM_POS_SET pos value (graph-capturable memset) */
static bool rt_xf_pos(RtState *st, bool set, char **toks, int ntoks, char *errcode, char *errbuf, size_t errsz) {
    if (ntoks != 5) {
        XF_ERR("ERR_PARSE", "%s expects 2 args", set ? "XFORM_POS_SET" : "XFORM_POS_ADVANCE");
        return false;
    }
    XfArg pos;
    int v = 0;
    if (!rt_xf_arg(st, toks[3], &pos, errcode, errbuf, errsz)) return false;
    if (!rt_xf_int(toks[4], set ? 0 : -1000000000, 1000000000, &v)) {
        XF_ERR("ERR_PARSE", "pos: bad value");
        return false;
    }
    if (!rt_xf_need(&pos, true, XF_I32, 1, "pos", errcode, errbuf, errsz)) return false;
    if (!rt_cuda_ensure_xform_mod(st, errcode, errbuf, errsz)) return false;
    if (set) {
        if (!st->cu.cuMemsetD32Async ||
            st->cu.cuMemsetD32Async(pos.ptr, (unsigned int)v, 1, st->cu.stream) != CUDA_SUCCESS) {
            rt_cgraph_mark_failed(st);
            XF_ERR("ERR_CUDA", "XFORM_POS_SET memset failed");
            return false;
        }
        return true;
    }
    CUdeviceptr p0 = pos.ptr;
    void *params[2] = {&p0, &v};
    return rt_xf_launch(st, XF_FN_POS_ADVANCE, 1u, 1u, 32u, 1u, 0u, params, "XFORM_POS_ADVANCE",
                        errcode, errbuf, errsz);
}

/* Optimizer state must be >= 8 f32 elements at an 8-byte aligned address (holds two f64 powers). */
static bool rt_xf_need_state(const XfArg *s, char *errcode, char *errbuf, size_t errsz) {
    if (!rt_xf_need(s, true, XF_F32, 8, "state", errcode, errbuf, errsz)) return false;
    if ((s->ptr & 7u) != 0) {
        XF_ERR("ERR_INVALID_ARG", "optimizer state must be 8-byte aligned (even element offset)");
        return false;
    }
    return true;
}

/* XFORM_OPT_BEGIN state lr b1 b2 */
static bool rt_xf_opt_begin(RtState *st, char **toks, int ntoks, char *errcode, char *errbuf, size_t errsz) {
    if (ntoks != 3 + 4) {
        XF_ERR("ERR_PARSE", "XFORM_OPT_BEGIN expects 4 args");
        return false;
    }
    XfArg s;
    double lr = 0, b1 = 0, b2 = 0;
    if (!rt_xf_arg(st, toks[3], &s, errcode, errbuf, errsz)) return false;
    if (!rt_xf_f64(toks[4], &lr) || !rt_xf_f64(toks[5], &b1) || !rt_xf_f64(toks[6], &b2) ||
        !(lr >= 0.0) || !(b1 >= 0.0 && b1 < 1.0) || !(b2 >= 0.0 && b2 < 1.0)) {
        XF_ERR("ERR_PARSE", "XFORM_OPT_BEGIN: bad lr/b1/b2 (lr >= 0, 0 <= beta < 1)");
        return false;
    }
    if (!rt_xf_need_state(&s, errcode, errbuf, errsz)) return false;
    if (!rt_cuda_ensure_xform_mod(st, errcode, errbuf, errsz)) return false;
    CUdeviceptr p0 = s.ptr;
    void *params[4] = {&p0, &lr, &b1, &b2};
    return rt_xf_launch(st, XF_FN_OPT_BEGIN, 1u, 1u, 32u, 1u, 0u, params, "XFORM_OPT_BEGIN",
                        errcode, errbuf, errsz);
}

/* XFORM_GRAD_SUMSQ grad n state */
static bool rt_xf_grad_sumsq(RtState *st, char **toks, int ntoks, char *errcode, char *errbuf, size_t errsz) {
    if (ntoks != 3 + 3) {
        XF_ERR("ERR_PARSE", "XFORM_GRAD_SUMSQ expects 3 args");
        return false;
    }
    XfArg g, s;
    int64_t n = 0;
    if (!rt_xf_arg(st, toks[3], &g, errcode, errbuf, errsz) || !rt_xf_arg(st, toks[5], &s, errcode, errbuf, errsz))
        return false;
    if (!rt_parse_i64(toks[4], &n) || n < 0) {
        XF_ERR("ERR_PARSE", "XFORM_GRAD_SUMSQ: bad n");
        return false;
    }
    if (!rt_xf_need(&g, true, XF_F32, n, "grad", errcode, errbuf, errsz) ||
        !rt_xf_need_state(&s, errcode, errbuf, errsz) ||
        !rt_xf_check_exact_alias("XFORM_GRAD_SUMSQ", &s, 8, &g, n, false, errcode, errbuf, errsz) ||
        !rt_cuda_ensure_xform_mod(st, errcode, errbuf, errsz)) return false;
    CUdeviceptr p0 = g.ptr, p1 = s.ptr;
    void *params[3] = {&p0, &n, &p1};
    int64_t want = (n + 255) / 256, cap = 2 * (int64_t)st->cu.xform_sm_count;
    unsigned gx = (unsigned)(want < cap ? (want < 1 ? 1 : want) : cap);
    return rt_xf_launch(st, XF_FN_GRAD_SUMSQ, gx, 1u, 256u, 1u, 0u, params, "XFORM_GRAD_SUMSQ",
                        errcode, errbuf, errsz);
}

/* XFORM_ADAMW param grad m v shadow n state lr b1 b2 eps wd max_norm */
static bool rt_xf_adamw(RtState *st, char **toks, int ntoks, char *errcode, char *errbuf, size_t errsz) {
    if (ntoks != 3 + 13) {
        XF_ERR("ERR_PARSE", "XFORM_ADAMW expects 13 args");
        return false;
    }
    XF_PARSE_ARGS(5)
    XfArg s;
    if (!rt_xf_arg(st, toks[9], &s, errcode, errbuf, errsz)) return false;
    int64_t n = 0;
    double lr = 0, b1 = 0, b2 = 0, eps = 0, wd = 0, mn = 0;
    if (!rt_parse_i64(toks[8], &n) || n < 0 || !rt_xf_f64(toks[10], &lr) || !rt_xf_f64(toks[11], &b1) ||
        !rt_xf_f64(toks[12], &b2) || !rt_xf_f64(toks[13], &eps) || !rt_xf_f64(toks[14], &wd) ||
        !rt_xf_f64(toks[15], &mn) || !(lr >= 0.0) || !(b1 >= 0.0 && b1 < 1.0) || !(b2 >= 0.0 && b2 < 1.0) ||
        !(eps >= 0.0) || !(wd >= 0.0) || !(mn >= 0.0) ||
        !isfinite((float)(1.0 - lr * wd)) || !isfinite((float)eps) || !isfinite((float)mn)) {
        XF_ERR("ERR_PARSE", "XFORM_ADAMW: bad n/lr/b1/b2/eps/wd/max_norm");
        return false;
    }
    if (!rt_xf_need(&A[0], true, XF_F32, n, "param", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[1], true, XF_F32, n, "grad", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[2], true, XF_F32, n, "m", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[3], true, XF_F32, n, "v", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[4], false, XF_BF16, n, "shadow", errcode, errbuf, errsz) ||
        !rt_xf_need_state(&s, errcode, errbuf, errsz))
        return false;
    const char *verb = "XFORM_ADAMW";
    const XfArg *outs[] = {&A[0], &A[2], &A[3], &A[4]};
    for (int i = 0; i < 4; ++i) {
        if (!rt_xf_check_exact_alias(verb, outs[i], n, &s, 8, false, errcode, errbuf, errsz) ||
            !rt_xf_check_exact_alias(verb, outs[i], n, &A[1], n, true, errcode, errbuf, errsz)) return false;
        for (int j = 0; j < i; ++j) {
            if (!rt_xf_check_exact_alias(verb, outs[i], n, outs[j], n, false,
                                         errcode, errbuf, errsz)) return false;
        }
    }
    if (!rt_cuda_ensure_xform_mod(st, errcode, errbuf, errsz)) return false;
    float decay = (float)(1.0 - lr * wd), omb1 = (float)(1.0 - b1), fb2 = (float)b2, omb2 = (float)(1.0 - b2),
          feps = (float)eps, fmn = (float)mn;
    CUdeviceptr p0 = A[0].ptr, p1 = A[1].ptr, p2 = A[2].ptr, p3 = A[3].ptr, p4 = rt_xf_p(&A[4]), p5 = s.ptr;
    void *params[13] = {&p0, &p1, &p2, &p3, &p4, &n, &p5, &decay, &omb1, &fb2, &omb2, &feps, &fmn};
    int64_t want = (n + 255) / 256, cap = 8 * (int64_t)st->cu.xform_sm_count;
    unsigned gx = (unsigned)(want < cap ? (want < 1 ? 1 : want) : cap);
    return rt_xf_launch(st, XF_FN_ADAMW, gx, 1u, 256u, 1u, 0u, params, "XFORM_ADAMW", errcode, errbuf, errsz);
}

/* XFORM_CAST src dst n */
static bool rt_xf_cast(RtState *st, char **toks, int ntoks, char *errcode, char *errbuf, size_t errsz) {
    if (ntoks != 3 + 3) {
        XF_ERR("ERR_PARSE", "XFORM_CAST expects 3 args");
        return false;
    }
    XfArg a, b;
    int64_t n = 0;
    if (!rt_xf_arg(st, toks[3], &a, errcode, errbuf, errsz) || !rt_xf_arg(st, toks[4], &b, errcode, errbuf, errsz))
        return false;
    if (!rt_parse_i64(toks[5], &n) || n < 0) {
        XF_ERR("ERR_PARSE", "XFORM_CAST: bad n");
        return false;
    }
    if (!rt_xf_need(&a, true, XF_FLOAT, n, "src", errcode, errbuf, errsz) ||
        !rt_xf_need(&b, true, XF_FLOAT, n, "dst", errcode, errbuf, errsz) ||
        !rt_xf_check_exact_alias("XFORM_CAST", &b, n, &a, n, true, errcode, errbuf, errsz) ||
        !rt_cuda_ensure_xform_mod(st, errcode, errbuf, errsz)) return false;
    int dt = rt_xf_bit(&a, 0) | rt_xf_bit(&b, 1);
    CUdeviceptr p0 = a.ptr, p1 = b.ptr;
    void *params[4] = {&p0, &p1, &n, &dt};
    int64_t want = (n + 255) / 256, cap = 8 * (int64_t)st->cu.xform_sm_count;
    unsigned gx = (unsigned)(want < cap ? want : cap);
    return rt_xf_launch(st, XF_FN_CAST, gx, 1u, 256u, 1u, 0u, params, "XFORM_CAST", errcode, errbuf, errsz);
}

/* XFORM_ARGMAX logits ids N V ids_ld pos_ptr wr_off */
static bool rt_xf_argmax(RtState *st, char **toks, int ntoks, char *errcode, char *errbuf, size_t errsz) {
    if (ntoks != 3 + 7) {
        XF_ERR("ERR_PARSE", "XFORM_ARGMAX expects 7 args");
        return false;
    }
    XfArg lg, ids, pos;
    if (!rt_xf_arg(st, toks[3], &lg, errcode, errbuf, errsz) || !rt_xf_arg(st, toks[4], &ids, errcode, errbuf, errsz) ||
        !rt_xf_arg(st, toks[8], &pos, errcode, errbuf, errsz))
        return false;
    int N = 0, V = 0, ids_ld = 0, wr_off = 0;
    int64_t NV = 0, ext = 0;
    if (!rt_xf_int(toks[5], 1, XF_MAX_DIM, &N) || !rt_xf_int(toks[6], 1, XF_MAX_DIM, &V) ||
        !rt_xf_int(toks[7], 1, XF_MAX_DIM, &ids_ld) || !rt_xf_int(toks[9], -1000000000, 1000000000, &wr_off) ||
        !rt_xf_mul(N, V, &NV) || !rt_xf_strided_extent(N, ids_ld, ids_ld, &ext)) {
        XF_ERR("ERR_PARSE", "XFORM_ARGMAX: bad N/V/ids_ld/wr_off");
        return false;
    }
    if (!rt_xf_need(&lg, true, XF_FLOAT, NV, "logits", errcode, errbuf, errsz) ||
        !rt_xf_need(&ids, true, XF_IDX, ext, "ids", errcode, errbuf, errsz) ||
        !rt_xf_need(&pos, false, XF_I32, 1, "pos_ptr", errcode, errbuf, errsz) ||
        !rt_xf_check_exact_alias("XFORM_ARGMAX", &ids, ext, &pos, 1, false, errcode, errbuf, errsz) ||
        !rt_xf_check_exact_alias("XFORM_ARGMAX", &ids, ext, &lg, NV, false, errcode, errbuf, errsz) ||
        !rt_cuda_ensure_xform_mod(st, errcode, errbuf, errsz)) return false;
    int dt = rt_xf_bit(&lg, 0) | rt_xf_bit(&ids, 1);
    int T = ids_ld;
    CUdeviceptr p0 = lg.ptr, p1 = ids.ptr, p2 = rt_xf_p(&pos);
    int sk = rt_sk_argmax(st, p0, lg.dt == DT_BF16, p1, ids.dt == DT_I64, N, V, ids_ld, p2, wr_off, T,
                          errcode, errbuf, errsz); /* two-pass multi-block (rt_cuda_skinny_gemm.h) */
    if (sk != 0) return sk > 0;
    void *params[9] = {&p0, &p1, &N, &V, &ids_ld, &p2, &wr_off, &T, &dt};
    return rt_xf_launch(st, XF_FN_ARGMAX, (unsigned)N, 1u, 256u, 1u, 0u, params, "XFORM_ARGMAX",
                        errcode, errbuf, errsz);
}

/* XFORM_ZERO ptr n (graph-capturable async memset of n elements) */
static bool rt_xf_zero(RtState *st, char **toks, int ntoks, char *errcode, char *errbuf, size_t errsz) {
    if (ntoks != 5) {
        XF_ERR("ERR_PARSE", "XFORM_ZERO expects 2 args");
        return false;
    }
    XfArg a;
    int64_t n = 0;
    if (!rt_xf_arg(st, toks[3], &a, errcode, errbuf, errsz)) return false;
    if (!rt_parse_i64(toks[4], &n) || n < 0) {
        XF_ERR("ERR_PARSE", "XFORM_ZERO: bad n");
        return false;
    }
    if (!rt_xf_need(&a, true, XF_FLOAT | XF_IDX, n, "dst", errcode, errbuf, errsz)) return false;
    if (!rt_xf_memset0(st, &a, n, errcode, errbuf, errsz)) return false;
    if (!st->cu.is_capturing && a.slot) {
        rt_emb_hist_reset_handle(st, rt_slot_handle(st, a.slot), false);
    }
    return true;
}

/* Shared shape parsing/validation for the fused training attention verbs (head_dim 32).
 * BHSD tensors (q, k, v, dq, dk, dv) and token-major tensors (o, do) all hold B*H*S*32 elements. */
static bool rt_xf_attn_shape(char **toks, int at, int *B, int *H, int *S, float *scale, int *causal,
                             int64_t *n, int64_t *rows, char *errcode, char *errbuf, size_t errsz) {
    int Dh = 0;
    double sc = 1.0;
    if (!rt_xf_int(toks[at], 1, XF_MAX_DIM, B) || !rt_xf_int(toks[at + 1], 1, 65535, H) ||
        !rt_xf_int(toks[at + 2], 1, XF_MAX_DIM, S) || !rt_xf_int(toks[at + 3], 1, 4096, &Dh) ||
        !rt_xf_f64(toks[at + 4], &sc) || !isfinite((float)sc) || !rt_xf_int(toks[at + 5], 0, 1, causal)) {
        XF_ERR("ERR_PARSE", "attn: bad B/H/S/Dh/scale/causal");
        return false;
    }
    if (Dh != 32) {
        XF_ERR("ERR_INVALID_ARG", "attn: fused training attention supports head_dim 32 (got %d)", Dh);
        return false;
    }
    if ((int64_t)(*B) * (*H) > 65535 || !rt_xf_mul((int64_t)(*B) * (*H), *S, rows) || !rt_xf_mul(*rows, 32, n) ||
        ((int64_t)(*S) + 31) / 32 > (int64_t)65535 * 1024) {
        XF_ERR("ERR_INVALID_ARG", "attn: shape overflow (B*H <= 65535)");
        return false;
    }
    *scale = (float)sc;
    return true;
}

/* XFORM_ATTN_FWD q k v o lse B H S Dh scale causal */
static bool rt_xf_attn_fwd(RtState *st, char **toks, int ntoks, char *errcode, char *errbuf, size_t errsz) {
    if (ntoks != 3 + 11) {
        XF_ERR("ERR_PARSE", "XFORM_ATTN_FWD expects 11 args");
        return false;
    }
    XF_PARSE_ARGS(5)
    int B = 0, H = 0, S = 0, causal = 0;
    float scale = 1.0f;
    int64_t n = 0, rows = 0;
    if (!rt_xf_attn_shape(toks, 8, &B, &H, &S, &scale, &causal, &n, &rows, errcode, errbuf, errsz)) return false;
    if (!rt_xf_need(&A[0], true, XF_FLOAT, n, "q", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[1], true, XF_FLOAT, n, "k", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[2], true, XF_FLOAT, n, "v", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[3], true, XF_FLOAT, n, "o", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[4], true, XF_F32, rows, "lse", errcode, errbuf, errsz))
        return false;
    {
        const XfArg *outs[2] = {&A[3], &A[4]}, *ins[3] = {&A[0], &A[1], &A[2]};
        int64_t no[2] = {n, rows}, ni[3] = {n, n, n};
        if (!rt_xf_check_disjoint("XFORM_ATTN_FWD", outs, no, 2, ins, ni, 3, errcode, errbuf, errsz)) return false;
    }
    if (!rt_cuda_ensure_xform_mod(st, errcode, errbuf, errsz)) return false;
    int dt = rt_xf_bit(&A[0], 0) | rt_xf_bit(&A[1], 1) | rt_xf_bit(&A[2], 2) | rt_xf_bit(&A[3], 3);
    CUdeviceptr p0 = A[0].ptr, p1 = A[1].ptr, p2 = A[2].ptr, p3 = A[3].ptr, p4 = A[4].ptr;
    void *params[10] = {&p0, &p1, &p2, &p3, &p4, &H, &S, &scale, &causal, &dt};
    return rt_xf_launch(st, XF_FN_ATTN_FWD, (unsigned)(((int64_t)S + 31) / 32), (unsigned)(B * H), 256u, 1u, 0u, params,
                        "XFORM_ATTN_FWD", errcode, errbuf, errsz);
}

/* XFORM_ATTN_BWD q k v o do lse dsum dq dk dv B H S Dh scale causal (dsum: f32 [B*H*S] workspace) */
static bool rt_xf_attn_bwd(RtState *st, char **toks, int ntoks, char *errcode, char *errbuf, size_t errsz) {
    if (ntoks != 3 + 16) {
        XF_ERR("ERR_PARSE", "XFORM_ATTN_BWD expects 16 args");
        return false;
    }
    XfArg A[10];
    for (int ai = 0; ai < 10; ++ai)
        if (!rt_xf_arg(st, toks[3 + ai], &A[ai], errcode, errbuf, errsz)) return false;
    int B = 0, H = 0, S = 0, causal = 0;
    float scale = 1.0f;
    int64_t n = 0, rows = 0;
    if (!rt_xf_attn_shape(toks, 13, &B, &H, &S, &scale, &causal, &n, &rows, errcode, errbuf, errsz)) return false;
    static const char *const names[10] = {"q", "k", "v", "o", "do", "lse", "dsum", "dq", "dk", "dv"};
    for (int i = 0; i < 10; ++i) {
        bool stat = (i == 5 || i == 6);
        if (!rt_xf_need(&A[i], true, stat ? XF_F32 : XF_FLOAT, stat ? rows : n, names[i], errcode, errbuf, errsz))
            return false;
    }
    {
        const XfArg *outs[4] = {&A[7], &A[8], &A[9], &A[6]};
        const XfArg *ins[6] = {&A[0], &A[1], &A[2], &A[3], &A[4], &A[5]};
        int64_t no[4] = {n, n, n, rows}, ni[6] = {n, n, n, n, n, rows};
        if (!rt_xf_check_disjoint("XFORM_ATTN_BWD", outs, no, 4, ins, ni, 6, errcode, errbuf, errsz)) return false;
    }
    if (!rt_cuda_ensure_xform_mod(st, errcode, errbuf, errsz)) return false;
    int dt = rt_xf_bit(&A[0], 0) | rt_xf_bit(&A[1], 1) | rt_xf_bit(&A[2], 2) | rt_xf_bit(&A[3], 3) |
             rt_xf_bit(&A[4], 4) | rt_xf_bit(&A[7], 5) | rt_xf_bit(&A[8], 6) | rt_xf_bit(&A[9], 7);
    CUdeviceptr p[10];
    for (int i = 0; i < 10; ++i) p[i] = A[i].ptr;
    unsigned gx = (unsigned)(((int64_t)S + 31) / 32), gy = (unsigned)(B * H);
    void *pq[14] = {&p[0], &p[1], &p[2], &p[3], &p[4], &p[5], &p[6], &p[7], &H, &S, &scale, &causal, &dt};
    if (!rt_xf_launch(st, XF_FN_ATTN_BWD_DQ, gx, gy, 256u, 1u, 0u, pq, "XFORM_ATTN_BWD(dq)", errcode, errbuf, errsz))
        return false;
    void *pk[13] = {&p[0], &p[1], &p[2], &p[4], &p[5], &p[6], &p[8], &p[9], &H, &S, &scale, &causal, &dt};
    bool ok = rt_xf_launch(st, XF_FN_ATTN_BWD_DKDV, gx, gy, 256u, 1u, 0u, pk, "XFORM_ATTN_BWD(dkdv)",
                           errcode, errbuf, errsz);
    return rt_xf_launch_after_write(st, ok, true);
}

/* Matrix extent for a row-major [rows, cols] view with leading dimension ld. */
static bool rt_xf_mat_extent(int64_t rows, int64_t cols, int64_t ld, int64_t *out) {
    int64_t a = 0;
    if (rows <= 0 || cols <= 0 || ld < cols || !rt_xf_mul(rows - 1, ld, &a) || __builtin_add_overflow(a, cols, out))
        return false;
    return true;
}

static bool rt_xf_batch_extent(int64_t batch, int64_t stride, int64_t one, int64_t *out) {
    int64_t a = 0;
    if (stride < 0 || !rt_xf_mul(batch - 1, stride, &a) || __builtin_add_overflow(a, one, out)) return false;
    return true;
}

/* View metadata for the packed GEMM entry point. The parent slot owns storage. */
static RtSlot rt_xf_gemm_slot(const XfArg *arg) {
    return (RtSlot){.dtype = arg->dt, .numel = arg->avail, .is_cuda = true, .dev_ptr = arg->ptr,
                    .nbytes = (size_t)arg->avail * rt_dtype_size(arg->dt)};
}

/* Use the existing XFORM math policy (no TF32, fast BF16 heuristics) for both cuBLAS paths. */
static bool rt_xf_cublas_default_math(RtState *st) {
    return st->cublas.cublasSetMathMode &&
           st->cublas.cublasSetMathMode(st->cublas.handle, CUBLAS_DEFAULT_MATH) == CUBLAS_STATUS_SUCCESS;
}

static bool rt_xf_cublas_restore_math(RtState *st, bool changed,
                                      char *errcode, char *errbuf, size_t errsz) {
    if (!changed || st->cublas.cublasSetMathMode(st->cublas.handle, CUBLAS_PEDANTIC_MATH) == CUBLAS_STATUS_SUCCESS)
        return true;
    /* The session-wide handle state is no longer trustworthy, even under capture. */
    st->poisoned = true;
    rt_cgraph_mark_failed(st);
    XF_ERR("ERR_CUDA", "failed to restore CUBLAS_PEDANTIC_MATH after XFORM GEMM");
    return false;
}

static bool rt_xf_gemm_packed(RtState *st, const XfArg *a, int64_t m, int64_t n, int64_t k, bool ta, bool tb,
                              char *errcode, char *errbuf, size_t errsz) {
    RtSlot x = rt_xf_gemm_slot(&a[0]), w = rt_xf_gemm_slot(&a[1]), y = rt_xf_gemm_slot(&a[2]);
    bool changed = rt_xf_cublas_default_math(st);
    bool ok = rt_cublas_gemm(st, &x, &w, &y, m, n, k, ta, tb, errbuf, errsz);
    if (!rt_xf_cublas_restore_math(st, changed, errcode, errbuf, errsz)) return false;
    if (!ok) {
        if (errcode) snprintf(errcode, 64, "%s", "ERR_CUDA");
        rt_cgraph_mark_failed(st);
    }
    return ok;
}

static bool rt_xf_gemv_verb(RtState *st, char **toks, int ntoks,
                            char *errcode, char *errbuf, size_t errsz) {
    if (ntoks != 9) {
        XF_ERR("ERR_PARSE", "CUDA_BF16_GEMV expects x w y M N K");
        return false;
    }
    XF_PARSE_ARGS(3)
    int m = 0, n = 0, k = 0;
    if (!rt_xf_int(toks[6], 1, 8, &m) || !rt_xf_int(toks[7], 1, INT_MAX, &n) ||
        !rt_xf_int(toks[8], 1, INT_MAX, &k)) {
        XF_ERR("ERR_PARSE", "CUDA_BF16_GEMV: bad M/N/K");
        return false;
    }
    int64_t nx = (int64_t)m * k, nw = (int64_t)n * k, ny = (int64_t)m * n;
    if (!rt_xf_need(&A[0], true, XF_BF16, nx, "x", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[1], true, XF_BF16, nw, "w", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[2], true, XF_BF16, ny, "y", errcode, errbuf, errsz) ||
        !rt_xf_check_exact_alias("CUDA_BF16_GEMV", &A[2], ny, &A[0], nx, false, errcode, errbuf, errsz) ||
        !rt_xf_check_exact_alias("CUDA_BF16_GEMV", &A[2], ny, &A[1], nw, false, errcode, errbuf, errsz)) return false;
    int sk = m > 1 ? rt_sk_gemm(st, DT_BF16, DT_BF16, A[0].ptr, A[1].ptr, A[2].ptr, m, n, k, errcode, errbuf, errsz) : 0;
    if (sk != 0) return sk > 0;
    if (m > 1 && st->cublas.loaded)
        return rt_xf_gemm_packed(st, A, m, n, k, false, true, errcode, errbuf, errsz);
    return rt_xf_bf16_gemv(st, A, (unsigned)m, (unsigned)n, (unsigned)k, errcode, errbuf, errsz);
}

/* XFORM_GEMM A B C batch M N K ta tb lda ldb ldc sA sB sC alpha beta
 * Row-major C[z] = alpha * op(A[z]) @ op(B[z]) + beta * C[z]; ld/stride -1 = packed default.
 * Dtypes: f32 or f16 matching, or bf16 inputs with bf16/f32 output. */
static bool rt_xf_gemm(RtState *st, char **toks, int ntoks, char *errcode, char *errbuf, size_t errsz) {
    if (ntoks != 3 + 17) {
        XF_ERR("ERR_PARSE", "XFORM_GEMM expects 17 args");
        return false;
    }
    XF_PARSE_ARGS(3)
    int64_t v[12];
    for (int i = 0; i < 12; ++i) {
        if (!rt_parse_i64(toks[6 + i], &v[i])) {
            XF_ERR("ERR_PARSE", "XFORM_GEMM: bad integer arg %d", i + 4);
            return false;
        }
    }
    double alpha = 1.0, beta = 0.0;
    if (!rt_xf_f64(toks[18], &alpha) || !rt_xf_f64(toks[19], &beta) ||
        !isfinite((float)alpha) || !isfinite((float)beta)) {
        XF_ERR("ERR_PARSE", "XFORM_GEMM: bad alpha/beta");
        return false;
    }
    int64_t batch = v[0], M = v[1], N = v[2], K = v[3];
    bool ta = v[4] != 0, tb = v[5] != 0;
    if (batch < 1 || M < 1 || N < 1 || K < 1 || batch > INT_MAX || M > INT_MAX || N > INT_MAX || K > INT_MAX) {
        XF_ERR("ERR_INVALID_ARG", "XFORM_GEMM: dims must be in [1, INT_MAX]");
        return false;
    }
    int64_t ar = ta ? K : M, ac = ta ? M : K, br = tb ? N : K, bc = tb ? K : N;
    int64_t lda = v[6] < 0 ? ac : v[6], ldb = v[7] < 0 ? bc : v[7], ldc = v[8] < 0 ? N : v[8];
    int64_t eA1 = 0, eB1 = 0, eC1 = 0, eA = 0, eB = 0, eC = 0;
    if (lda > INT_MAX || ldb > INT_MAX || ldc > INT_MAX || !rt_xf_mat_extent(ar, ac, lda, &eA1) ||
        !rt_xf_mat_extent(br, bc, ldb, &eB1) || !rt_xf_mat_extent(M, N, ldc, &eC1)) {
        XF_ERR("ERR_INVALID_ARG", "XFORM_GEMM: bad leading dimensions");
        return false;
    }
    int64_t sA = v[9] < 0 ? eA1 : v[9], sB = v[10] < 0 ? eB1 : v[10], sC = v[11] < 0 ? eC1 : v[11];
    if (batch > 1 && sC < eC1) {
        XF_ERR("ERR_INVALID_ARG", "XFORM_GEMM: C batch stride overlaps");
        return false;
    }
    if (!rt_xf_batch_extent(batch, sA, eA1, &eA) || !rt_xf_batch_extent(batch, sB, eB1, &eB) ||
        !rt_xf_batch_extent(batch, sC, eC1, &eC)) {
        XF_ERR("ERR_INVALID_ARG", "XFORM_GEMM: bad batch strides");
        return false;
    }
    int fl = XF_F32 | XF_BF16 | XF_F16;
    if (!rt_xf_need(&A[0], true, fl, eA, "A", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[1], true, fl, eB, "B", errcode, errbuf, errsz) ||
        !rt_xf_need(&A[2], true, fl, eC, "C", errcode, errbuf, errsz))
        return false;
    RtDtype dab = A[0].dt, dc = A[2].dt;
    if (A[1].dt != dab || (dc != dab && !(dab == DT_BF16 && dc == DT_F32))) {
        XF_ERR("ERR_DTYPE", "XFORM_GEMM: requires matching f32/f16/bf16 or bf16xbf16->f32");
        return false;
    }
    if (!rt_xf_check_exact_alias("XFORM_GEMM", &A[2], eC, &A[0], eA, false, errcode, errbuf, errsz) ||
        !rt_xf_check_exact_alias("XFORM_GEMM", &A[2], eC, &A[1], eB, false, errcode, errbuf, errsz)) return false;
    bool packed = batch == 1 && lda == ac && ldb == bc && ldc == N && alpha == 1.0 && beta == 0.0;
    bool bf16_decode = M <= 8 && !ta && tb && dab == DT_BF16 && dc == DT_BF16;
    /* Skinny-M (1..64) strict FP32 NN/NT, (2..8) BF16 tensor-core, and prefill plans: rt_cuda_skinny_gemm.h. */
    int sk = 0;
    if (batch == 1 && dab == DT_F32 && dc == DT_F32 && !ta && M <= 64) {
        sk = rt_sk_gemm_f32(st, A[0].ptr, A[1].ptr, A[2].ptr, (int)M, (int)N, (int)K, tb, (int)lda, (int)ldb,
                            (int)ldc, (float)alpha, (float)beta, true, errcode, errbuf, errsz);
    }
    /* On Blackwell (sm_100+), native cuBLASLt 13+ tcgen05 beats legacy sm_80 skinny/prefill PTX for M >= 2 BF16. */
    bool is_blackwell_bf16 = (dab == DT_BF16 && dc == DT_BF16 && M >= 2 &&
                              st->sm_arch[0] == 's' && st->sm_arch[1] == 'm' && st->sm_arch[2] == '_' &&
                              strtoul(st->sm_arch + 3, NULL, 10) >= 100u);
    if (sk == 0 && packed && !ta && tb && !is_blackwell_bf16) {
        if (M <= 8)
            sk = rt_sk_gemm(st, dab, dc, A[0].ptr, A[1].ptr, A[2].ptr, (int)M, (int)N, (int)K, errcode, errbuf, errsz);
        else if (M > 8 && dab == dc)
            sk = rt_sk_prefill(st, dab, A[0].ptr, A[1].ptr, A[2].ptr, (int)M, (int)N, (int)K,
                               A[1].ptr == A[1].slot->dev_ptr ? (int)(A[1].slot - st->slots) : 0,
                               errcode, errbuf, errsz);
    }
    if (sk != 0) return sk > 0;
    /* cuBLAS wins on measured multi-row decode shapes. Also keep the library
     * path if this device cannot load the PTX or a cold graph is capturing. */
    if (packed && bf16_decode && M == 1 && rt_cuda_ensure_xform_mod(st, NULL, NULL, 0)) {
        return rt_xf_bf16_gemv(st, A, (unsigned)M, (unsigned)N, (unsigned)K, errcode, errbuf, errsz);
    }
    if (!st->cublas.loaded) {
        XF_ERR("ERR_NO_CUBLAS", "cuBLAS not initialized");
        return false;
    }
    if (packed && dab == dc && (M > 8 || bf16_decode))
        return rt_xf_gemm_packed(st, A, M, N, K, ta, tb, errcode, errbuf, errsz);
    /* Row-major -> column-major: C^T = op(B)^T op(A)^T */
    cublasOperation_t opB = tb ? CUBLAS_OP_T : CUBLAS_OP_N, opA = ta ? CUBLAS_OP_T : CUBLAS_OP_N;
    int m = (int)N, n = (int)M, k = (int)K;
    cublasStatus_t status;
    bool mm = rt_xf_cublas_default_math(st);
    float fa = (float)alpha, fb = (float)beta;
    if (dab == DT_F32) {
        const float *pA = (const float *)(uintptr_t)A[0].ptr, *pB = (const float *)(uintptr_t)A[1].ptr;
        float *pC = (float *)(uintptr_t)A[2].ptr;
        if (st->tf32 && !st->cu.is_mock && batch == 1 && st->cublas.cublasGemmEx)
            status = st->cublas.cublasGemmEx(st->cublas.handle, opB, opA, m, n, k, &fa, pB, CUDA_R_32F, (int)ldb,
                                             pA, CUDA_R_32F, (int)lda, &fb, pC, CUDA_R_32F, (int)ldc,
                                             CUBLAS_COMPUTE_32F_FAST_TF32, CUBLAS_GEMM_DEFAULT_TENSOR_OP);
        else if (st->tf32 && !st->cu.is_mock && batch > 1 && st->cublas.cublasGemmStridedBatchedEx)
            status = st->cublas.cublasGemmStridedBatchedEx(st->cublas.handle, opB, opA, m, n, k, &fa, pB, CUDA_R_32F,
                                                           (int)ldb, sB, pA, CUDA_R_32F, (int)lda, sA, &fb, pC,
                                                           CUDA_R_32F, (int)ldc, sC, (int)batch,
                                                           CUBLAS_COMPUTE_32F_FAST_TF32,
                                                           CUBLAS_GEMM_DEFAULT_TENSOR_OP);
        else if (batch == 1)
            status = st->cublas.cublasSgemm_v2(st->cublas.handle, opB, opA, m, n, k, &fa, pB, (int)ldb, pA,
                                               (int)lda, &fb, pC, (int)ldc);
        else if (st->cublas.cublasSgemmStridedBatched)
            status = st->cublas.cublasSgemmStridedBatched(st->cublas.handle, opB, opA, m, n, k, &fa, pB, (int)ldb,
                                                          sB, pA, (int)lda, sA, &fb, pC, (int)ldc, sC, (int)batch);
        else
            status = (cublasStatus_t)15; /* CUBLAS_STATUS_NOT_SUPPORTED */
    } else {
        cudaDataType_t tab = dab == DT_F16 ? CUDA_R_16F : CUDA_R_16BF;
        cudaDataType_t tc = dc == DT_F32 ? CUDA_R_32F : tab;
        const void *pA = (const void *)(uintptr_t)A[0].ptr, *pB = (const void *)(uintptr_t)A[1].ptr;
        void *pC = (void *)(uintptr_t)A[2].ptr;
        if (batch == 1 && st->cublas.cublasGemmEx)
            status = st->cublas.cublasGemmEx(st->cublas.handle, opB, opA, m, n, k, &fa, pB, tab, (int)ldb, pA, tab,
                                             (int)lda, &fb, pC, tc, (int)ldc, CUBLAS_COMPUTE_32F,
                                             CUBLAS_GEMM_DEFAULT_TENSOR_OP);
        else if (st->cublas.cublasGemmStridedBatchedEx)
            status = st->cublas.cublasGemmStridedBatchedEx(st->cublas.handle, opB, opA, m, n, k, &fa, pB, tab,
                                                           (int)ldb, sB, pA, tab, (int)lda, sA, &fb, pC, tc,
                                                           (int)ldc, sC, (int)batch, CUBLAS_COMPUTE_32F,
                                                           CUBLAS_GEMM_DEFAULT_TENSOR_OP);
        else
            status = (cublasStatus_t)15; /* CUBLAS_STATUS_NOT_SUPPORTED */
    }
    if (!rt_xf_cublas_restore_math(st, mm, errcode, errbuf, errsz)) return false;
    if (status != CUBLAS_STATUS_SUCCESS) {
        rt_cgraph_mark_failed(st);
        XF_ERR("ERR_CUDA", "XFORM_GEMM cuBLAS failed: status=%d", (int)status);
        return false;
    }
    st->cublas_calls++;
    return true;
}

/* -------------------------------------------------------------------------
 * Dispatcher. Returns 1 = handled OK, -1 = handled with error, 0 = not an XFORM verb.
 * ------------------------------------------------------------------------- */
static int rt_cuda_xform_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                      char *payload, size_t payload_sz,
                                      char *errcode, char *errbuf, size_t errsz) {
    const char *v;
    if (strncmp(verb, "XFORM_", 6) == 0) v = verb + 6;
    else if (strcmp(verb, "CUDA_BF16_GEMV") == 0) v = "BF16_GEMV";
    else if (strcmp(verb, "CUDA_RMS_NORM_RESIDUAL") == 0) v = "RESIDUAL_RMSNORM_FWD";
    else if (strcmp(verb, "CUDA_BF16_GATE_UP_SWIGLU") == 0) v = "SWIGLU_FWD";
    else return 0;
    if (payload && payload_sz > 0) payload[0] = '\0';
    bool ok;
    if (strcmp(v, "BF16_GEMV") == 0) ok = rt_xf_gemv_verb(st, toks, ntoks, errcode, errbuf, errsz);
    else if (strcmp(v, "RMSNORM_FWD") == 0) ok = rt_xf_norm_fwd(st, 0, toks, ntoks, errcode, errbuf, errsz);
    else if (strcmp(v, "RESIDUAL_RMSNORM_FWD") == 0) ok = rt_xf_norm_fwd(st, 1, toks, ntoks, errcode, errbuf, errsz);
    else if (strcmp(v, "LAYERNORM_FWD") == 0) ok = rt_xf_norm_fwd(st, 2, toks, ntoks, errcode, errbuf, errsz);
    else if (strcmp(v, "RMSNORM_BWD") == 0) ok = rt_xf_rmsnorm_bwd(st, toks, ntoks, errcode, errbuf, errsz);
    else if (strcmp(v, "SOFTMAX_FWD") == 0) ok = rt_xf_softmax_fwd(st, toks, ntoks, errcode, errbuf, errsz);
    else if (strcmp(v, "SOFTMAX_BWD") == 0) ok = rt_xf_softmax_bwd(st, toks, ntoks, errcode, errbuf, errsz);
    else if (strcmp(v, "XENT_FWD_BWD") == 0) ok = rt_xf_xent(st, toks, ntoks, errcode, errbuf, errsz);
    else if (strcmp(v, "BIAS_ACT") == 0) ok = rt_xf_bias_act(st, false, toks, ntoks, errcode, errbuf, errsz);
    else if (strcmp(v, "GELU_FWD") == 0) ok = rt_xf_bias_act(st, true, toks, ntoks, errcode, errbuf, errsz);
    else if (strcmp(v, "ACT_BWD") == 0) ok = rt_xf_act_bwd(st, false, toks, ntoks, errcode, errbuf, errsz);
    else if (strcmp(v, "GELU_BWD") == 0) ok = rt_xf_act_bwd(st, true, toks, ntoks, errcode, errbuf, errsz);
    else if (strcmp(v, "SWIGLU_FWD") == 0) ok = rt_xf_swiglu_fwd(st, toks, ntoks, errcode, errbuf, errsz);
    else if (strcmp(v, "SWIGLU_BWD") == 0) ok = rt_xf_swiglu_bwd(st, toks, ntoks, errcode, errbuf, errsz);
    else if (strcmp(v, "ROPE_FWD") == 0) ok = rt_xf_rope(st, false, toks, ntoks, errcode, errbuf, errsz);
    else if (strcmp(v, "ROPE_BWD") == 0) ok = rt_xf_rope(st, true, toks, ntoks, errcode, errbuf, errsz);
    else if (strcmp(v, "KV_APPEND") == 0) ok = rt_xf_kv_append(st, toks, ntoks, errcode, errbuf, errsz);
    else if (strcmp(v, "DECODE_ATTN") == 0) ok = rt_xf_decode_attn(st, toks, ntoks, errcode, errbuf, errsz);
    else if (strcmp(v, "EMBED_FWD") == 0) ok = rt_xf_embed_fwd(st, toks, ntoks, errcode, errbuf, errsz);
    else if (strcmp(v, "EMBED_BWD") == 0) ok = rt_xf_embed_bwd(st, toks, ntoks, errcode, errbuf, errsz);
    else if (strcmp(v, "POS_ADVANCE") == 0) ok = rt_xf_pos(st, false, toks, ntoks, errcode, errbuf, errsz);
    else if (strcmp(v, "POS_SET") == 0) ok = rt_xf_pos(st, true, toks, ntoks, errcode, errbuf, errsz);
    else if (strcmp(v, "OPT_BEGIN") == 0) ok = rt_xf_opt_begin(st, toks, ntoks, errcode, errbuf, errsz);
    else if (strcmp(v, "GRAD_SUMSQ") == 0) ok = rt_xf_grad_sumsq(st, toks, ntoks, errcode, errbuf, errsz);
    else if (strcmp(v, "ADAMW") == 0) ok = rt_xf_adamw(st, toks, ntoks, errcode, errbuf, errsz);
    else if (strcmp(v, "CAST") == 0) ok = rt_xf_cast(st, toks, ntoks, errcode, errbuf, errsz);
    else if (strcmp(v, "ARGMAX") == 0) ok = rt_xf_argmax(st, toks, ntoks, errcode, errbuf, errsz);
    else if (strcmp(v, "ZERO") == 0) ok = rt_xf_zero(st, toks, ntoks, errcode, errbuf, errsz);
    else if (strcmp(v, "GEMM") == 0) ok = rt_xf_gemm(st, toks, ntoks, errcode, errbuf, errsz);
    else if (strcmp(v, "ATTN_FWD") == 0) ok = rt_xf_attn_fwd(st, toks, ntoks, errcode, errbuf, errsz);
    else if (strcmp(v, "ATTN_BWD") == 0) ok = rt_xf_attn_bwd(st, toks, ntoks, errcode, errbuf, errsz);
    else return 0;
    return ok ? 1 : -1;
}

#undef XF_PARSE_ARGS
#undef XF_ERR

#endif /* ALIEN_ML_RT_CUDA_XFORM_OPS_H */
